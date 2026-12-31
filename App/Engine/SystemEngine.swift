@preconcurrency import AVFoundation
import AVKit
import MatineeCore
import Observation
import os

@MainActor @Observable final class CaptionOverlay {
    var text: String?
    var scale: Float = 1
}

@MainActor final class SystemEngine: NSObject, PlaybackEngine, AVPictureInPictureControllerDelegate {
    let captions = CaptionOverlay()
    private var sidecars: [String: SubtitleCues] = [:]
    private var reading: Task<Void, Never>?
    private var closed = false
    let player: AVPlayer
    private let item: AVPlayerItem
    private var pip: AVPictureInPictureController?
    private weak var layer: AVPlayerLayer?
    private var groups: [AVMediaCharacteristic: AVMediaSelectionGroup] = [:]
    private var observation: Task<Void, Never>?
    private var tracks: Task<Void, Never>?
    private var ended: NSObjectProtocol?
    private var settings: AppSettings
    var audioSession: AudioSession?
    var subtitleError: (() -> Void)?
    var snapshot = PlaybackSnapshot() {
        didSet {
            guard snapshot != oldValue else { return }
            onChange?(snapshot)
            audioSession?.update(snapshot)
        }
    }
    var onChange: (@MainActor (PlaybackSnapshot) -> Void)?

    init(item: AVPlayerItem, settings: AppSettings) {
        self.item = item
        self.settings = settings
        player = AVPlayer(playerItem: item)
    }

    func attach(_ layer: AVPlayerLayer) {
        self.layer = layer
        layer.player = player
        if AVPictureInPictureController.isPictureInPictureSupported() {
            pip = AVPictureInPictureController(playerLayer: layer)
            pip?.delegate = self
        }
    }

    func load(startAt: Double, autoplay: Bool) {
        snapshot.state = .opening
        ended = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification,
                                                        object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in if self?.closed == false { self?.snapshot.state = .ended } }
        }
        if startAt > 0 { seek(to: startAt) }
        if autoplay { play() }
        tracks = Task { [weak self] in
            for kind in [AVMediaCharacteristic.audible, .legible] {
                guard let self, !Task.isCancelled else { return }
                do {
                    if let group = try await item.asset.loadMediaSelectionGroup(for: kind) {
                        guard !Task.isCancelled else { return }
                        groups[kind] = group
                        let options = group.options.enumerated().map {
                            PlaybackTrack.media(id: String($0.offset), language: $0.element.extendedLanguageTag,
                                                description: $0.element.displayName, name: $0.element.displayName,
                                                kind: kind == .audible ? .audio : .subtitle, number: $0.offset + 1)
                        }
                        let target = kind == .audible ? settings.audioLanguage : settings.subtitleLanguage
                        let match = options.first { $0.matches(language: target) }
                        if kind == .audible {
                            snapshot.audio = options
                            if let match { selectAudio(match.id) }
                            else if let selected = item.currentMediaSelection.selectedMediaOption(in: group),
                                    let i = group.options.firstIndex(of: selected) { snapshot.selectedAudio = String(i) }
                        } else {
                            snapshot.subtitles = options + snapshot.subtitles.filter { sidecars[$0.id] != nil }
                            if snapshot.selectedSubtitle == nil { selectSubtitle(match?.id) }
                        }
                    }
                } catch { Logger().error("Cannot load track options") }
            }
        }
        observation = Task { [weak self] in
            let start = ContinuousClock.now
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
                guard let self else { return }
                if item.status == .failed || (item.status == .unknown && start.duration(to: .now) > .seconds(9)) {
                    snapshot.state = .failed(.unreadable)
                    return
                }
                if item.duration.seconds.isFinite { snapshot.duration = item.duration.seconds }
                snapshot.canPictureInPicture = pip?.isPictureInPicturePossible == true
                let size = item.presentationSize
                if size.width > 0 { snapshot.portrait = size.height > size.width }
                let time = item.currentTime().seconds
                if time.isFinite { snapshot.position = max(0, time) }
                updateCaptions()
                if snapshot.state != .ended {
                    switch player.timeControlStatus {
                    case .playing: snapshot.state = .playing
                    case .paused: snapshot.state = .paused
                    default: snapshot.state = .buffering
                    }
                }
            }
        }
    }

    func play() { snapshot.state = .playing; player.playImmediately(atRate: snapshot.rate) }
    func pause() { player.pause(); snapshot.state = .paused }
    func seek(to time: Double) {
        player.seek(to: CMTime(seconds: time, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        snapshot.position = time
    }
    func setRate(_ value: Float) {
        snapshot.rate = value
        if player.rate != 0 { player.rate = value }
    }
    private func select(_ id: String?, in kind: AVMediaCharacteristic) {
        guard let group = groups[kind] else { return }
        let option = id.flatMap(Int.init).flatMap { group.options.indices.contains($0) ? group.options[$0] : nil }
        item.select(option, in: group)
    }
    func selectAudio(_ id: String) { select(id, in: .audible); snapshot.selectedAudio = id }
    func selectSubtitle(_ id: String?) {
        select(id, in: .legible)
        snapshot.selectedSubtitle = id
        updateCaptions()
    }

    private func updateCaptions() {
        let value = snapshot.selectedSubtitle.flatMap { sidecars[$0]?.text(at: snapshot.position) }
        if captions.text != value { captions.text = value }
    }

    private nonisolated static func loadSubtitles(_ url: URL) async throws -> SubtitleCues {
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= 8_000_000 else { throw CocoaError(.fileReadTooLarge) }
        let cues = SubtitleCues(try String(contentsOf: url, encoding: .utf8))
        guard !cues.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        return cues
    }

    func addSubtitle(_ url: URL) {
        guard !closed else { return }
        reading?.cancel()
        reading = Task { [weak self] in
            do {
                let cues = try await Self.loadSubtitles(url)
                guard let self, !Task.isCancelled else { return }
                let id = UUID().uuidString
                sidecars[id] = cues
                snapshot.subtitles.append(PlaybackTrack(id: id, name: url.lastPathComponent))
                selectSubtitle(id)
            } catch { if !Task.isCancelled { self?.subtitleError?() } }
        }
    }
    func setFill(_ fill: Bool) { layer?.videoGravity = fill ? .resizeAspectFill : .resizeAspect }
    func setVolume(_ value: Double) { player.volume = Float(value) }
    func setSubtitleScale(_ value: Float) {
        captions.scale = value
        if let style = AVTextStyleRule(textMarkupAttributes: [kCMTextMarkupAttribute_RelativeFontSize as String: value * 100]) {
            item.textStyleRules = [style]
        }
    }
    func startPictureInPicture() { pip?.startPictureInPicture() }
    private nonisolated func reportPictureInPicture(_ active: Bool) {
        Task { @MainActor [weak self] in
            guard let self, !closed else { return }
            snapshot.inPictureInPicture = active
        }
    }

    nonisolated func pictureInPictureControllerWillStartPictureInPicture(_ controller: AVPictureInPictureController) {
        reportPictureInPicture(true)
    }
    nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ controller: AVPictureInPictureController) {
        reportPictureInPicture(false)
    }
    nonisolated func pictureInPictureController(_ controller: AVPictureInPictureController,
                                                failedToStartPictureInPictureWithError error: Error) {
        reportPictureInPicture(false)
        Logger().notice("Unable to start Picture in Picture")
    }
    func close() {
        guard !closed else { return }
        closed = true
        reading?.cancel()
        pip?.stopPictureInPicture()
        pip?.delegate = nil
        pip = nil
        observation?.cancel()
        tracks?.cancel()
        if let ended { NotificationCenter.default.removeObserver(ended) }
        player.pause()
        layer?.player = nil
        player.replaceCurrentItem(with: nil)
        audioSession?.close()
    }
}
