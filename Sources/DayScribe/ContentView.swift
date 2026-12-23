import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var model: DayScribeModel
    @State private var showingImporter = false
    @State private var showingSettings = false
    @State private var searchText = ""

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            if let recording = model.selectedRecording {
                RecordingDetailView(recording: recording, searchText: $searchText)
            } else {
                ContentUnavailableView("No recordings yet", systemImage: "waveform",
                                       description: Text("Import an audio file to create your first daily record."))
            }
        }
        .navigationTitle("DayScribe")
        .toolbar {
            ToolbarItemGroup {
                Button { showingImporter = true } label: {
                    Label("Import audio", systemImage: "plus")
                }
                .help("Import M4A, WAV, MP3, AAC or another supported audio file")
                Button { showingSettings = true } label: {
                    Label("Settings", systemImage: "gearshape")
                }
            }
        }
        .fileImporter(
            isPresented: $showingImporter,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                Task { await model.importFiles(urls) }
            case .failure(let error):
                model.errorMessage = error.localizedDescription
            }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView().environmentObject(model)
        }
        .alert("DayScribe", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "An unexpected error occurred.")
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("LIBRARY").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Text("\(model.recordings.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            List(selection: $model.selectedRecordingID) {
                ForEach(model.recordings) { recording in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(recording.title).font(.headline).lineLimit(2)
                        HStack(spacing: 6) {
                            Text(recording.importedAt.formatted(date: .abbreviated, time: .omitted))
                            Text("·")
                            Text(recording.duration > 0 ? Timecode.string(from: recording.duration) : "Duration unknown")
                        }
                        .font(.caption2).foregroundStyle(.secondary)
                        Label(recording.status.label, systemImage: statusIcon(recording.status))
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 5)
                    .tag(recording.id)
                    .contextMenu {
                        Button("Remove from library", role: .destructive) { model.remove(recording) }
                    }
                }
            }
            .listStyle(.sidebar)
            Divider()
            Text(model.statusMessage)
                .font(.caption).foregroundStyle(.secondary)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
            if model.isBusy { ProgressView().controlSize(.small) }
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .frame(minWidth: 235, idealWidth: 270)
    }

    private func statusIcon(_ status: RecordingStatus) -> String {
        switch status {
        case .imported: "tray"
        case .transcribing: "waveform"
        case .transcribed: "text.alignleft"
        case .summarising: "sparkles"
        case .complete: "checkmark.circle"
        case .failed: "exclamationmark.triangle"
        }
    }
}

private enum DetailTab: String, CaseIterable {
    case summary = "Summary"
    case transcript = "Transcript"
}

private struct RecordingDetailView: View {
    @EnvironmentObject private var model: DayScribeModel
    let recording: Recording
    @Binding var searchText: String
    @State private var tab: DetailTab = .summary

    private var visibleSegments: [TranscriptSegment] {
        guard !searchText.isEmpty else { return recording.transcript }
        return recording.transcript.filter { $0.text.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HStack(spacing: 12) {
                Picker("View", selection: $tab) {
                    ForEach(DetailTab.allCases, id: \.self) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 220)
                if tab == .transcript {
                    TextField("Search transcript", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 260)
                }
                Spacer()
                Menu {
                    ForEach(ExportFormat.allCases) { format in
                        Button("Export \(format.rawValue)") { model.exportSelected(as: format) }
                    }
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .disabled(recording.transcript.isEmpty)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            Divider()
            Group {
                if tab == .summary {
                    summaryPane
                } else {
                    transcriptPane
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            audioBar
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(recording.title).font(.title2.bold())
                    Text("Imported \(recording.importedAt.formatted(date: .long, time: .shortened)) · \(Timecode.string(from: recording.duration))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if let language = recording.transcriptLanguage {
                    Text(language.uppercased())
                        .font(.caption.monospaced())
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(.quaternary, in: Capsule())
                }
            }
            HStack(spacing: 10) {
                Button {
                    Task { await model.transcribeSelected() }
                } label: {
                    Label(recording.transcript.isEmpty ? "Transcribe on this Mac" : "Re-transcribe",
                          systemImage: "waveform")
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.isBusy)

                Button {
                    Task { await model.summariseSelected() }
                } label: {
                    Label("Generate daily summary", systemImage: "sparkles")
                }
                .buttonStyle(.bordered)
                .disabled(model.isBusy || recording.transcript.isEmpty)

                Spacer()
                Text(recording.status.label).font(.caption).foregroundStyle(.secondary)
            }
            if model.isBusy { ProgressView().controlSize(.small) }
            if let error = recording.lastError, !error.isEmpty {
                Text(error).font(.caption).foregroundStyle(.orange).lineLimit(2)
            }
        }
        .padding(22)
    }

    private var summaryPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let summary = recording.summaryMarkdown, !summary.isEmpty {
                    Text(.init(summary))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 18)
                } else {
                    ContentUnavailableView(
                        "Your daily summary will appear here",
                        systemImage: "text.book.closed",
                        description: Text(recording.transcript.isEmpty
                            ? "First transcribe the recording locally. Then generate an evidence-linked summary."
                            : "Generate a summary from the timestamped transcript. Only transcript text is sent to the configured cloud model.")
                    )
                    .frame(minHeight: 360)
                }
            }
            .padding(.horizontal, 30)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private var transcriptPane: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(visibleSegments) { segment in
                    HStack(alignment: .top, spacing: 14) {
                        Button(segment.timestamp) {
                            model.playback.seek(to: segment.start, url: model.audioURL(for: recording))
                        }
                        .font(.caption.monospacedDigit())
                        .buttonStyle(.plain)
                        .foregroundStyle(.tint)
                        .frame(width: 76, alignment: .leading)
                        Text(segment.text)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 11)
                    Divider().padding(.leading, 22)
                }
                if visibleSegments.isEmpty {
                    ContentUnavailableView("No matching transcript", systemImage: "magnifyingglass")
                        .padding(.top, 80)
                }
            }
            .frame(maxWidth: 1_000)
            .frame(maxWidth: .infinity)
        }
    }

    private var audioBar: some View {
        HStack(spacing: 14) {
            Button {
                model.playback.toggle(url: model.audioURL(for: recording))
            } label: {
                Image(systemName: model.playback.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 34, height: 34)
                    .background(.quaternary, in: Circle())
            }
            .buttonStyle(.plain)
            Text("Original audio stays on this Mac").font(.caption).foregroundStyle(.secondary)
            Spacer()
            if !recording.transcript.isEmpty {
                Text("\(recording.transcript.count.formatted()) segments")
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
    }
}
