import Foundation
import WhisperKit

@MainActor
final class TranscriptionService {
    static let shared = TranscriptionService()
    static let modelName = "large-v3-v20240930_626MB"
    private var whisperKit: WhisperKit?

    private init() {}

    func transcribe(fileURL: URL) async throws -> (segments: [TranscriptSegment], language: String?) {
        if whisperKit == nil {
            let config = WhisperKitConfig(model: Self.modelName)
            whisperKit = try await WhisperKit(config)
        }
        guard let whisperKit else {
            throw NSError(domain: "DayScribe.Transcription", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "The local transcription engine could not be initialised."])
        }

        // Incremental loading streams the audio from disk in bounded-memory chunks.
        let inputOptions = AudioInputOptions(audioLoadingMode: .incremental)
        let results = try await whisperKit.transcribe(
            audioPath: fileURL.path,
            audioInputOptions: inputOptions
        )

        let segments = results.flatMap { result in
            result.segments.map { segment in
                TranscriptSegment(
                    start: Double(segment.start),
                    end: Double(segment.end),
                    text: segment.text.trimmingCharacters(in: .whitespacesAndNewlines),
                    language: result.language
                )
            }
        }
        .filter { !$0.text.isEmpty }
        .sorted { $0.start < $1.start }

        return (segments, results.first?.language)
    }
}
