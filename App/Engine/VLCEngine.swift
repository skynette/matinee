import MatineeCore
import Observation
import UIKit
import VLCKit

@MainActor @Observable
final class VLCEngine: NSObject, VLCMediaPlayerDelegate {
    private let player = VLCMediaPlayer()
    private var started = false
    private(set) var seconds = 0

    func open(_ url: URL) throws {
        guard let media = VLCMedia(url: url) else { throw CocoaError(.fileReadCorruptFile) }
        player.media = media
        playWhenReady()
    }

    func attach(_ surface: UIView) {
        guard !started, !surface.bounds.isEmpty else { return }
        player.drawable = surface
        playWhenReady()
    }

    private func playWhenReady() {
        guard !started, player.media != nil, player.drawable != nil else { return }
        started = true
        player.delegate = self
        player.timeChangeUpdateInterval = 0.25
        player.play()
    }

    nonisolated func mediaPlayerTimeChanged(_ notification: Notification) {
        Task { @MainActor [weak self] in
            guard let self, started else { return }
            seconds = PlaybackTime.elapsedSeconds(milliseconds: Int64(player.time.intValue))
        }
    }

    func close() {
        started = false
        player.delegate = nil
        player.stop()
        player.drawable = nil
        player.media = nil
    }
}
