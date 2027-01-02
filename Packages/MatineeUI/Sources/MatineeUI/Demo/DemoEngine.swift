import MatineeCore
import SwiftUI

@MainActor final class DemoEngine: PlaybackEngine {
    var snapshot: PlaybackSnapshot {
        didSet { onChange?(snapshot) }
    }
    var onChange: (@MainActor (PlaybackSnapshot) -> Void)?
    private var timer: Task<Void, Never>?
    let scene: Int
    private let failure: Bool
    private let ending: Bool

    init(scene: Int, duration: Double, failure: Bool, ending: Bool) {
        self.ending = ending
        self.scene = scene
        self.failure = failure
        snapshot = PlaybackSnapshot(duration: duration)
        snapshot.audio = [PlaybackTrack(id: "en", name: "English"), PlaybackTrack(id: "ja", name: "Japanese")]
        snapshot.subtitles = [PlaybackTrack(id: "en", name: "English")]
        snapshot.selectedAudio = "en"
    }

    func load(startAt: Double, autoplay: Bool) {
        if failure { snapshot.state = .failed(.unreadable); return }
        snapshot.position = ending ? snapshot.duration - 16 : startAt
        if autoplay { play() } else { pause() }
        timer = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
                guard let self else { return }
                if snapshot.state == .playing {
                    snapshot.position = min(snapshot.duration, snapshot.position + Double(snapshot.rate)/4)
                    if snapshot.position == snapshot.duration { snapshot.state = .ended }
                }
            }
        }
    }
    func play() { snapshot.state = .playing }
    func pause() { snapshot.state = .paused }
    func seek(to time: Double) { snapshot.position = time }
    func setRate(_ value: Float) { snapshot.rate = value }
    func selectAudio(_ id: String) { snapshot.selectedAudio = id }
    func selectSubtitle(_ id: String?) { snapshot.selectedSubtitle = id }
    func addSubtitle(_ url: URL) {
        snapshot.subtitles.append(PlaybackTrack(id: url.lastPathComponent, name: url.lastPathComponent))
        selectSubtitle(url.lastPathComponent)
    }
    func setFill(_ fill: Bool) {}
    func setVolume(_ value: Double) {}
    func setSubtitleScale(_ value: Float) {}
    func startPictureInPicture() {}
    func close() { timer?.cancel() }
}
