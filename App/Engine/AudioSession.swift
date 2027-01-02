import AVFoundation
import MatineeCore
import MediaPlayer
import UIKit
import os

@MainActor final class AudioSession {
    private weak var engine: (any PlaybackEngine)?
    private let title: String
    private let artwork: MPMediaItemArtwork?
    private var registrations: [(MPRemoteCommand, Any)] = []
    private var observers: [NSObjectProtocol] = []
    private var closed = false
    private var lastSecond = -1
    private var lastState: PlaybackState = .idle

    init(engine: any PlaybackEngine, title: String, image: UIImage?) throws {
        self.engine = engine
        self.title = title
        artwork = image.map { image in MPMediaItemArtwork(boundsSize: image.size) { @Sendable _ in image } }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .moviePlayback)
        try session.setActive(true)
        let center = MPRemoteCommandCenter.shared()
        center.skipForwardCommand.preferredIntervals = [10]
        center.skipBackwardCommand.preferredIntervals = [10]
        bind(center.playCommand) { $0.play() }
        bind(center.pauseCommand) { $0.pause() }
        bind(center.skipForwardCommand) { $0.seek(to: min($0.snapshot.position + 10, $0.snapshot.duration)) }
        bind(center.skipBackwardCommand) { $0.seek(to: max(0, $0.snapshot.position - 10)) }
        let notifications = NotificationCenter.default
        observers.append(notifications.addObserver(forName: AVAudioSession.interruptionNotification,
                                                    object: session, queue: .main) { [weak self] note in
            if let value = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
               value == AVAudioSession.InterruptionType.began.rawValue {
                Task { @MainActor in self?.engine?.pause() }
            }
        })
        observers.append(notifications.addObserver(forName: AVAudioSession.routeChangeNotification,
                                                    object: session, queue: .main) { [weak self] note in
            if let value = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
               value == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                Task { @MainActor in self?.engine?.pause() }
            }
        })
    }

    private func bind(_ command: MPRemoteCommand, action: @escaping @MainActor @Sendable (any PlaybackEngine) -> Void) {
        let token = command.addTarget { @Sendable [weak self] _ in
            Task { @MainActor in
                if let engine = self?.engine { action(engine) }
            }
            return .success
        }
        registrations.append((command, token))
    }

    func update(_ state: PlaybackSnapshot) {
        guard !closed, Int(state.position) != lastSecond || state.state != lastState else { return }
        lastState = state.state
        lastSecond = Int(state.position)
        UIApplication.shared.isIdleTimerDisabled = state.state == .playing
        var info: [String: Any] = [MPMediaItemPropertyTitle: title,
                                   MPNowPlayingInfoPropertyElapsedPlaybackTime: state.position,
                                   MPMediaItemPropertyPlaybackDuration: state.duration,
                                   MPNowPlayingInfoPropertyPlaybackRate: state.state == .playing ? state.rate : 0]
        info[MPMediaItemPropertyArtwork] = artwork
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    func close() {
        guard !closed else { return }
        closed = true
        engine = nil
        for (command, token) in registrations { command.removeTarget(token) }
        registrations.removeAll()
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
        observers.removeAll()
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        UIApplication.shared.isIdleTimerDisabled = false
        do { try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        catch { Logger().error("Unable to deactivate playback audio") }
    }
}
