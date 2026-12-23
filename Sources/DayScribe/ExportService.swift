import AppKit
import Foundation

enum ExportFormat: String, CaseIterable, Identifiable {
    case markdown = "Markdown"
    case text = "Plain text"
    case srt = "SubRip subtitles"

    var id: String { rawValue }
    var fileExtension: String {
        switch self {
        case .markdown: "md"
        case .text: "txt"
        case .srt: "srt"
        }
    }
}

enum ExportService {
    static func export(recording: Recording, format: ExportFormat) throws {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(recording.title).\(format.fileExtension)"
        panel.allowedFileTypes = [format.fileExtension]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let destination = panel.url else { return }
        try content(for: recording, format: format).write(to: destination, atomically: true, encoding: .utf8)
    }

    static func content(for recording: Recording, format: ExportFormat) -> String {
        switch format {
        case .srt:
            return recording.transcript.enumerated().map { index, segment in
                "\(index + 1)\n\(Timecode.srt(segment.start)) --> \(Timecode.srt(max(segment.end, segment.start + 0.1)))\n\(segment.text)"
            }.joined(separator: "\n\n")
        case .text:
            let summary = recording.summaryMarkdown.map { "SUMMARY\n\n\($0)\n\n" } ?? ""
            return "\(recording.title)\n\(summary)TRANSCRIPT\n\n\(recording.transcriptText)\n"
        case .markdown:
            let summary = recording.summaryMarkdown ?? "_No AI summary has been generated yet._"
            return "# \(recording.title)\n\nImported: \(recording.importedAt.formatted(date: .long, time: .shortened))\n\nDuration: \(Timecode.string(from: recording.duration))\n\n## Daily Summary\n\n\(summary)\n\n## Full Transcript\n\n\(recording.transcript.map { "**[\($0.timestamp)]** \($0.text)" }.joined(separator: "\n\n"))\n"
        }
    }
}
