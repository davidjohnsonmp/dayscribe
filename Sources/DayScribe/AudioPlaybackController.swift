import AVFoundation
import Combine
import Foundation

@MainActor
final class AudioPlaybackController: ObservableObject {
    @Published private(set) var isPlaying = false
    private var player: AVPlayer?
    private var loadedURL: URL?

    func toggle(url: URL) {
        prepare(url: url)
        guard let player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
    }

    func seek(to seconds: Double, url: URL) {
        prepare(url: url)
        player?.seek(to: CMTime(seconds: max(0, seconds), preferredTimescale: 600))
    }

    func stop() {
        player?.pause()
        player = nil
        loadedURL = nil
        isPlaying = false
    }

    private func prepare(url: URL) {
        guard loadedURL != url else { return }
        player?.pause()
        player = AVPlayer(url: url)
        loadedURL = url
        isPlaying = false
    }
}
