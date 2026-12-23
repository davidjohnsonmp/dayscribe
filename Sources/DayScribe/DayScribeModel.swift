import Foundation
import SwiftUI

@MainActor
final class DayScribeModel: ObservableObject {
    @Published private(set) var recordings: [Recording]
    @Published var selectedRecordingID: UUID?
    @Published var isBusy = false
    @Published var statusMessage = "Import an audio recording to begin."
    @Published var errorMessage: String?
    @Published var summaryModel = UserDefaults.standard.string(forKey: "summaryModel") ?? "gpt-6.3-astra" {
        didSet { UserDefaults.standard.set(summaryModel, forKey: "summaryModel") }
    }
    @Published var summaryProgress = ""

    let playback = AudioPlaybackController()
    private let library = LibraryStore()
    private let summarizer = OpenAISummarizer()

    init() {
        recordings = library.load()
        selectedRecordingID = recordings.first?.id
    }

    var selectedRecording: Recording? {
        guard let selectedRecordingID else { return nil }
        return recordings.first { $0.id == selectedRecordingID }
    }

    func importFiles(_ urls: [URL]) async {
        guard !urls.isEmpty else { return }
        isBusy = true
        defer { isBusy = false }
        for url in urls {
            do {
                let recording = try await library.importAudio(from: url)
                recordings.insert(recording, at: 0)
                selectedRecordingID = recording.id
                try persist()
            } catch {
                errorMessage = "Could not import \(url.lastPathComponent): \(error.localizedDescription)"
            }
        }
        statusMessage = "\(urls.count) file(s) imported. Audio remains on this Mac."
    }

    func transcribeSelected() async {
        guard let recording = selectedRecording, !isBusy else { return }
        let sourceURL = library.audioURL(for: recording)
        guard FileManager.default.fileExists(atPath: sourceURL.path) else {
            errorMessage = "The original audio file could not be found in the DayScribe library."
            return
        }

        isBusy = true
        defer { isBusy = false }
        var working = recording
        working.status = .transcribing
        working.lastError = nil
        replace(working)
        statusMessage = "Loading the multilingual on-device model. The first run downloads the model (approximately 626 MB)."

        do {
            let result = try await TranscriptionService.shared.transcribe(fileURL: sourceURL)
            guard var updated = recording(withID: recording.id) else { return }
            updated.transcript = result.segments
            updated.transcriptLanguage = result.language
            updated.status = .transcribed
            updated.lastError = nil
            replace(updated)
            statusMessage = "Transcription complete: \(result.segments.count.formatted()) timestamped segments."
        } catch {
            guard var updated = recording(withID: recording.id) else { return }
            updated.status = .failed
            updated.lastError = error.localizedDescription
            replace(updated)
            errorMessage = "Transcription failed: \(error.localizedDescription)"
        }
    }

    func summariseSelected() async {
        guard let recording = selectedRecording, !isBusy else { return }
        guard !recording.transcript.isEmpty else {
            errorMessage = "Transcribe this recording before generating its summary."
            return
        }
        guard let key = KeychainStore.load(), !key.isEmpty else {
            errorMessage = "Add your OpenAI API key in Settings first."
            return
        }

        isBusy = true
        defer { isBusy = false }
        var working = recording
        working.status = .summarising
        working.lastError = nil
        replace(working)

        do {
            let markdown = try await summarizer.summarise(
                segments: recording.transcript,
                apiKey: key,
                model: summaryModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "gpt-6.3-astra" : summaryModel
            ) { [weak self] message in
                self?.summaryProgress = message
                self?.statusMessage = message
            }
            guard var updated = recording(withID: recording.id) else { return }
            updated.summaryMarkdown = markdown
            updated.status = .complete
            updated.lastError = nil
            replace(updated)
            summaryProgress = ""
            statusMessage = "Daily summary generated. The audio file was not uploaded; transcript text was sent for summarisation."
        } catch {
            guard var updated = recording(withID: recording.id) else { return }
            updated.status = .transcribed
            updated.lastError = error.localizedDescription
            replace(updated)
            summaryProgress = ""
            errorMessage = "Summary generation failed: \(error.localizedDescription)"
        }
    }

    func saveAPIKey(_ key: String) throws { try KeychainStore.save(key) }

    func exportSelected(as format: ExportFormat) {
        guard let recording = selectedRecording else { return }
        do {
            try ExportService.export(recording: recording, format: format)
        } catch {
            errorMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    func remove(_ recording: Recording) {
        recordings.removeAll { $0.id == recording.id }
        if selectedRecordingID == recording.id { selectedRecordingID = recordings.first?.id }
        try? FileManager.default.removeItem(at: library.audioURL(for: recording))
        do { try persist() } catch { errorMessage = error.localizedDescription }
    }

    func audioURL(for recording: Recording) -> URL { library.audioURL(for: recording) }

    private func recording(withID id: UUID) -> Recording? {
        recordings.first { $0.id == id }
    }

    private func replace(_ recording: Recording) {
        guard let index = recordings.firstIndex(where: { $0.id == recording.id }) else { return }
        recordings[index] = recording
        do { try persist() } catch { errorMessage = "Could not save the library: \(error.localizedDescription)" }
    }

    private func persist() throws { try library.save(recordings) }
}
