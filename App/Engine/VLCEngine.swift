import MatineeCore
import Observation
import UIKit
@preconcurrency import VLCKit
import AVKit
import os

@MainActor @Observable
final class VLCEngine: NSObject, PlaybackEngine, VLCMediaPlayerDelegate {
    private let player = VLCMediaPlayer()
    private var drawable: VideoDrawable?
    private var url: URL?
    private var external: [URL] = []
    private var started = false
    private var opened = false
    private var closed = false
    private var resumeAt = 0.0
    private var autoplay = true
    private var timeout: Task<Void, Never>?
    private var restoreScope: (() -> Void)?
    private var settings = AppSettings()
    private var choseAudio = false
    private var choseText = false
    private var importTask: Task<Void, Never>?
    private var importedNames: [String: String] = [:]
    private(set) var scale: Float = 1
    private var cueRead: Task<Void, Never>?
    private(set) var recoveredCue: MatroskaCue?
    var selection: ((Bool, String) -> Void)?
    var audioSession: AudioSession?
    var onChange: (@MainActor (PlaybackSnapshot) -> Void)?
    private(set) var snapshot = PlaybackSnapshot() {
        didSet {
            guard oldValue != snapshot else { return }
            onChange?(snapshot)
            audioSession?.update(snapshot)
            if oldValue.state != snapshot.state || oldValue.duration != snapshot.duration {
                drawable?.invalidatePlaybackState()
            }
        }
    }
    var seconds: Int { PlaybackTime.elapsedSeconds(milliseconds: Int64(snapshot.position * 1000)) }

    func configure(url: URL, subtitles: [URL], settings: AppSettings, release: @escaping () -> Void) {
        self.url = url
        external = subtitles
        self.settings = settings
        restoreScope = release
    }

    func load(startAt: Double, autoplay: Bool) {
        resumeAt = startAt
        self.autoplay = autoplay
        guard let url else { snapshot.state = .failed(.missing); return }
        do { try open(url) }
        catch { snapshot.state = .failed(.unreadable) }
    }

    func open(_ url: URL) throws {
        guard !closed, let media = VLCMedia(url: url) else { throw CocoaError(.fileReadCorruptFile) }
        media.addOption(":no-sub-autodetect-file")
        player.media = media
        snapshot.state = .opening
        timeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(9)) } catch { return }
            guard let self, !opened, !closed else { return }
            snapshot.state = .failed(.unreadable)
        }
        playWhenReady()
    }

    func attach(_ surface: UIView) {
        guard !closed, !started, !surface.bounds.isEmpty else { return }
        if AVPictureInPictureController.isPictureInPictureSupported() {
            let bridge = VideoDrawable(surface: surface, player: player)
            bridge.onState = { [weak self] available, active in
                Task { @MainActor in
                    guard let self, !self.closed else { return }
                    self.snapshot.canPictureInPicture = available
                    self.snapshot.inPictureInPicture = active
                }
            }
            drawable = bridge
            player.drawable = bridge
        } else { player.drawable = surface }
        playWhenReady()
    }

    private func playWhenReady() {
        guard !started, !closed, player.media != nil, player.drawable != nil else { return }
        started = true
        player.delegate = self
        player.timeChangeUpdateInterval = 0.25
        player.play()
    }

    nonisolated func mediaPlayerStateChanged(_ newState: VLCMediaPlayerState) {
        Task { @MainActor [weak self] in self?.stateChanged(newState) }
    }

    private func stateChanged(_ state: VLCMediaPlayerState) {
        guard !closed else { return }
        if case .failed = snapshot.state { return }
        switch state {
        case .playing:
            if !opened {
                opened = true
                timeout?.cancel()
                for file in external { add(file, enforce: false) }
                setSubtitleScale(scale)
                refreshTracks()
                if resumeAt > 0 { seek(to: resumeAt) }
                if !autoplay { player.pause() }
            }
            snapshot.state = .playing
            refresh()
        case .paused: snapshot.state = .paused
        case .opening: snapshot.state = .opening
        case .error: snapshot.state = .failed(.unreadable)
        case .stopped:
            let length = snapshot.duration
            snapshot.state = opened && length > 0 && length - snapshot.position <= max(2, length * 0.02)
                ? .ended : .failed(.unreadable)
        default: break
        }
    }

    nonisolated func mediaPlayerLengthChanged(_ length: Int64) {
        Task { @MainActor [weak self] in
            if length > 0, self?.closed == false { self?.snapshot.duration = Double(length) / 1000 }
        }
    }

    nonisolated func mediaPlayerBufferingChanged(_ progress: Float) {
        Task { @MainActor [weak self] in
            guard let self, !closed, opened else { return }
            if progress < 1, snapshot.state == .playing { snapshot.state = .buffering }
            if progress >= 1, snapshot.state == .buffering { snapshot.state = .playing }
        }
    }

    nonisolated func mediaPlayerTimeChanged(_ notification: Notification) {
        Task { @MainActor [weak self] in self?.refresh() }
    }

    private func refresh() {
        guard !closed, started, snapshot.state == .playing || snapshot.state == .paused || snapshot.state == .buffering else { return }
        let milliseconds = player.time.value?.int64Value ?? -1
        if milliseconds >= 0 { snapshot.position = Double(milliseconds) / 1000 }
        if let length = player.media?.length.value?.int64Value, length > 0 { snapshot.duration = Double(length)/1000 }
        if let recoveredCue, snapshot.position >= recoveredCue.end { self.recoveredCue = nil }
        let size = player.videoSize
        if size.width > 0 { snapshot.portrait = size.height > size.width }
        refreshTracks()
    }

    private func refreshTracks() {
        func tracks(_ values: [VLCMediaPlayer.Track], _ kind: PlaybackTrack.Kind) -> [PlaybackTrack] {
            values.enumerated().map { offset, track in
                PlaybackTrack.media(id: track.trackId, language: track.language,
                                    description: track.trackDescription, name: track.trackName,
                                    kind: kind, number: offset + 1)
            }
        }
        func matching(_ tracks: [PlaybackTrack], _ language: String) -> String? {
            tracks.first { $0.matches(language: language) }?.id
        }
        let audio = player.audioTracks
        let text = player.textTracks
        var value = snapshot
        value.audio = tracks(audio, .audio)
        value.subtitles = tracks(text, .subtitle).map { track in
            guard let name = importedNames[track.id] else { return track }
            return PlaybackTrack(id: track.id, name: name, language: track.language)
        }
        value.selectedAudio = audio.first(where: \.isSelected)?.trackId
        value.selectedSubtitle = text.first(where: \.isSelected)?.trackId
        snapshot = value
        if !choseAudio, let id = matching(value.audio, settings.audioLanguage) {
            choseAudio = true
            audio.first { $0.trackId == id }?.isSelectedExclusively = true
        }
        if !choseText && !text.isEmpty {
            if settings.subtitleLanguage.isEmpty {
                choseText = true
                player.deselectAllTextTracks()
            } else if let id = matching(value.subtitles, settings.subtitleLanguage) {
                choseText = true
                if let track = text.first(where: { $0.trackId == id }) { track.isSelectedExclusively = true }
            }
        }
    }

    func play() {
        if snapshot.state == .ended { opened = false; resumeAt = 0 }
        player.play()
    }
    func pause() { player.pause() }
    func seek(to value: Double) {
        player.time = VLCTime(number: NSNumber(value: Int64(value * 1000)))
        snapshot.position = value
        recoverSubtitle(at: value)
    }

    private func recoverSubtitle(at time: Double) {
        cueRead?.cancel()
        recoveredCue = nil
        guard let url, url.pathExtension.lowercased() == "mkv",
              let id = snapshot.selectedSubtitle,
              let index = snapshot.subtitles.firstIndex(where: { $0.id == id }) else { return }
        let release = restoreScope
        cueRead = Task { [weak self] in
            defer { withExtendedLifetime(release) {} }
            do {
                let cue = try await Self.readCue(url, index: index, time: time)
                guard let self, !Task.isCancelled, !closed, snapshot.selectedSubtitle == id,
                      let cue, snapshot.position < cue.end else { return }
                recoveredCue = cue
            } catch {
                if !Task.isCancelled { Logger().debug("Subtitle index unavailable. Using native subtitles.") }
            }
        }
    }

    private nonisolated static func readCue(_ url: URL, index: Int, time: Double) async throws -> MatroskaCue? {
        try MatroskaCue.skipped(in: url, subtitle: index, at: time)
    }

    func setRate(_ value: Float) {
        snapshot.rate = value
        player.rate = value
    }

    nonisolated func mediaPlayerRateChanged(_ rate: Float) {
        // The synchronous getter can still return the previous rate after a change.
        Task { @MainActor [weak self] in
            guard let self, !closed, rate > 0 else { return }
            snapshot.rate = rate
        }
    }

    func selectAudio(_ id: String) {
        choseAudio = true
        player.audioTracks.first { $0.trackId == id }?.isSelectedExclusively = true
        snapshot.selectedAudio = id
        if let track = snapshot.audio.first(where: { $0.id == id }) { selection?(false, track.language ?? track.name) }
    }
    func selectSubtitle(_ id: String?) {
        importTask?.cancel()
        choseText = true
        cueRead?.cancel()
        recoveredCue = nil
        if let id, let track = player.textTracks.first(where: { $0.trackId == id }) {
            track.isSelectedExclusively = true
        }
        else { player.deselectAllTextTracks() }
        snapshot.selectedSubtitle = id
        recoverSubtitle(at: snapshot.position)
        let track = snapshot.subtitles.first { $0.id == id }
        selection?(true, track?.language ?? track?.name ?? "")
    }
    func addSubtitle(_ url: URL) {
        guard !closed else { return }
        cueRead?.cancel()
        recoveredCue = nil
        choseText = true
        importTask?.cancel()
        let previous = Set(player.textTracks.map(\.trackId))
        guard add(url, enforce: true) else { return }
        // Adding a slave queues a request. While paused there may be no clock
        // callbacks to refresh the list. Confirm the new track and selection.
        importTask = Task { [weak self] in
            var requested: String?
            for _ in 0..<60 {
                do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                guard let self, !closed, !Task.isCancelled else { return }
                guard let track = player.textTracks.first(where: { !previous.contains($0.trackId) }) else { continue }
                importedNames[track.trackId] = url.lastPathComponent
                if !track.isSelected, requested != track.trackId {
                    track.isSelectedExclusively = true
                    requested = track.trackId
                }
                refreshTracks()
                if snapshot.selectedSubtitle == track.trackId { return }
            }
            self?.subtitleError?()
        }
    }

    @discardableResult
    private func add(_ url: URL, enforce: Bool) -> Bool {
        guard player.addPlaybackSlave(url, type: .subtitle, enforce: enforce) == 0 else {
            Logger().error("Could not attach the selected subtitle")
            subtitleError?()
            return false
        }
        return true
    }
    var subtitleError: (() -> Void)?
    func setFill(_ fill: Bool) { player.videoFitMode = fill ? .larger : .smaller }
    func setVolume(_ value: Double) { player.audio?.volume = Int32(value * 100) }
    func setSubtitleScale(_ value: Float) {
        scale = value
        if opened { player.currentSubTitleFontScale = value }
    }
    func startPictureInPicture() { drawable?.startPictureInPicture() }

    func close() {
        guard !closed else { return }
        closed = true
        importTask?.cancel()
        cueRead?.cancel()
        timeout?.cancel()
        audioSession?.close()
        drawable?.stopPictureInPicture()
        drawable = nil
        player.delegate = nil
        player.stop()
        player.drawable = nil
        player.media = nil
        restoreScope?()
        restoreScope = nil
    }
}
