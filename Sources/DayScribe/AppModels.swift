import Foundation

struct TranscriptSegment: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var start: Double
    var end: Double
    var text: String
    var language: String?
    var timestamp: String { Timecode.string(from: start) }
}

enum RecordingStatus: String, Codable {
    case imported, transcribing, transcribed, summarising, complete, failed

    var label: String {
        switch self {
        case .imported: "Ready to transcribe"
        case .transcribing: "Transcribing locally"
        case .transcribed: "Transcript ready"
        case .summarising: "Summarising"
        case .complete: "Summary ready"
        case .failed: "Needs attention"
        }
    }
}

struct Recording: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var fileName: String
    var importedAt: Date
    var duration: Double
    var status: RecordingStatus = .imported
    var transcript: [TranscriptSegment] = []
    var transcriptLanguage: String?
    var summaryMarkdown: String?
    var lastError: String?

    var transcriptText: String {
        transcript.map { "[\($0.timestamp)] \($0.text)" }.joined(separator: "\n")
    }
}

enum Timecode {
    static func string(from seconds: Double) -> String {
        let safe = max(0, Int(seconds.rounded(.down)))
        return String(format: "%02d:%02d:%02d", safe / 3_600, (safe % 3_600) / 60, safe % 60)
    }

    static func srt(_ seconds: Double) -> String {
        let milliseconds = max(0, Int((seconds * 1_000).rounded()))
        return String(format: "%02d:%02d:%02d,%03d",
                      milliseconds / 3_600_000,
                      (milliseconds % 3_600_000) / 60_000,
                      (milliseconds % 60_000) / 1_000,
                      milliseconds % 1_000)
    }
}

enum TranscriptChunker {
    static func chunks(_ segments: [TranscriptSegment], characterLimit: Int = 16_000) -> [[TranscriptSegment]] {
        guard !segments.isEmpty else { return [] }
        let limit = max(1_000, characterLimit)
        var output: [[TranscriptSegment]] = []
        var current: [TranscriptSegment] = []
        var count = 0
        for segment in segments {
            let cost = segment.text.count + 18
            if !current.isEmpty && count + cost > limit {
                output.append(current)
                current = []
                count = 0
            }
            current.append(segment)
            count += cost
        }
        if !current.isEmpty { output.append(current) }
        return output
    }
}
