import AVFoundation
import Foundation

@MainActor
final class LibraryStore {
    let rootURL: URL
    private let libraryURL: URL
    private let recordingsURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        rootURL = appSupport.appendingPathComponent("DayScribe", isDirectory: true)
        libraryURL = rootURL.appendingPathComponent("library.json")
        recordingsURL = rootURL.appendingPathComponent("Recordings", isDirectory: true)
        try? FileManager.default.createDirectory(at: recordingsURL, withIntermediateDirectories: true)
    }

    func audioURL(for recording: Recording) -> URL {
        recordingsURL.appendingPathComponent(recording.fileName)
    }

    func load() -> [Recording] {
        guard let data = try? Data(contentsOf: libraryURL) else { return [] }
        do {
            return try JSONDecoder.dayScribe.decode([Recording].self, from: data)
                .sorted { $0.importedAt > $1.importedAt }
        } catch {
            return []
        }
    }

    func save(_ recordings: [Recording]) throws {
        try FileManager.default.createDirectory(at: recordingsURL, withIntermediateDirectories: true)
        let data = try JSONEncoder.dayScribe.encode(recordings)
        try data.write(to: libraryURL, options: .atomic)
    }

    func importAudio(from source: URL) async throws -> Recording {
        let hasAccess = source.startAccessingSecurityScopedResource()
        defer { if hasAccess { source.stopAccessingSecurityScopedResource() } }

        let ext = source.pathExtension.isEmpty ? "audio" : source.pathExtension.lowercased()
        let destinationName = "\(UUID().uuidString).\(ext)"
        let destination = recordingsURL.appendingPathComponent(destinationName)
        try FileManager.default.copyItem(at: source, to: destination)

        let asset = AVURLAsset(url: destination)
        let duration: Double
        do {
            let loadedDuration = try await asset.load(.duration)
            let seconds = CMTimeGetSeconds(loadedDuration)
            duration = seconds.isFinite ? max(0, seconds) : 0
        } catch {
            duration = 0
        }

        let name = source.deletingPathExtension().lastPathComponent
        return Recording(
            title: name.isEmpty ? "Untitled recording" : name,
            fileName: destinationName,
            importedAt: Date(),
            duration: duration
        )
    }
}

extension JSONEncoder {
    static var dayScribe: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

extension JSONDecoder {
    static var dayScribe: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
