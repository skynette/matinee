import Foundation
import Observation

@MainActor @Observable
public final class PlayerModel {
    public enum Sheet: String, Identifiable {
        case speed, tracks
        public var id: String { rawValue }
    }
    public let engine: any PlaybackEngine
    public private(set) var snapshot: PlaybackSnapshot
    public private(set) var controls = true
    public private(set) var dragPosition: Double?
    public private(set) var seekAmount = 0
    public private(set) var countdown: Int?
    public private(set) var offerNext = false
    public private(set) var spinner = false
    public var position: Double { dragPosition ?? snapshot.position }
    public var sheet: Sheet? { didSet { showControls() } }
    private enum SubtitleImport { case idle, dismissingTracks, choosing }
    private var subtitleImport = SubtitleImport.idle
    public var isPickingSubtitle: Bool { subtitleImport == .choosing }

    public func requestSubtitleFile() {
        guard !closed, sheet == .tracks, subtitleImport == .idle else { return }
        subtitleImport = .dismissingTracks
        sheet = nil
    }

    public func sheetDidDismiss() {
        guard !closed, subtitleImport == .dismissingTracks else { return }
        subtitleImport = .choosing
    }

    public func completeSubtitlePick(_ url: URL?) {
        guard !closed, isPickingSubtitle else { return }
        subtitleImport = .idle
        if let url { engine.addSubtitle(url) }
        showControls()
    }

    public var voiceOver = false { didSet { showControls() } }
    private let settings: AppSettings
    private let hasNext: Bool
    private let sleep: @Sendable (Duration) async throws -> Void
    private let save: (Double, Double, Bool) -> Void
    private let next: () -> Void
    private var cancelled = false
    private var closed = false
    private var hideTask: Task<Void, Never>?
    private var saveTask: Task<Void, Never>?
    private var seekTask: Task<Void, Never>?
    private var countdownTask: Task<Void, Never>?
    private var bufferTask: Task<Void, Never>?

    public init(engine: any PlaybackEngine, settings: AppSettings, hasNext: Bool,
                sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
                save: @escaping (Double, Double, Bool) -> Void, next: @escaping () -> Void) {
        self.engine = engine
        self.settings = settings
        self.hasNext = hasNext
        self.sleep = sleep
        self.save = save
        self.next = next
        snapshot = engine.snapshot
    }

    public func start(at time: Double) {
        guard !closed else { return }
        engine.onChange = { [weak self] value in self?.update(value) }
        engine.setSubtitleScale(settings.subtitleScale)
        engine.load(startAt: time, autoplay: true)
        update(engine.snapshot)
        showControls()
        saveTask = Task { [weak self, sleep] in
            while !Task.isCancelled {
                do { try await sleep(.seconds(5)) } catch { return }
                guard let self, !closed else { return }
                if snapshot.state == .playing { persist() }
            }
        }
    }

    private func update(_ value: PlaybackSnapshot) {
        guard !closed else { return }
        let changed = snapshot.state != value.state
        snapshot = value
        if changed {
            showControls()
            if value.state == .paused || value.state == .ended { persist() }
        }
        if value.state == .opening || value.state == .buffering {
            if bufferTask == nil { bufferTask = after(.milliseconds(400)) { $0.spinner = true } }
        } else {
            bufferTask?.cancel()
            bufferTask = nil
            spinner = false
        }
        let ended = value.state == .ended
        let should = NextEpisodeRule.shouldOffer(position: value.position, duration: value.duration, ended: ended)
        if hasNext, !cancelled, should, ended || (settings.autoPlayNext && value.state == .playing) {
            offerNext = true
            if settings.autoPlayNext && countdown == nil {
                countdown = 8
                tick()
            }
        } else {
            offerNext = false
            countdownTask?.cancel()
            countdown = nil
        }
    }

    private func after(_ duration: Duration, _ action: @escaping @MainActor (PlayerModel) -> Void) -> Task<Void, Never> {
        Task { [weak self, sleep] in
            do { try await sleep(duration) } catch { return }
            if let self, !Task.isCancelled, !closed { action(self) }
        }
    }

    private func tick() {
        countdownTask = after(.seconds(1)) { model in
            guard let remaining = model.countdown else { return }
            if remaining <= 1 { model.advance() }
            else {
                model.countdown = remaining - 1
                model.tick()
            }
        }
    }

    public func advance() {
        guard !closed else { return }
        watchCredits()
        next()
    }

    public func watchCredits() {
        countdownTask?.cancel()
        cancelled = true
        countdown = nil
        offerNext = false
    }

    public func persist() {
        guard !closed else { return }
        if snapshot.duration > 0 && (snapshot.position > 0 || snapshot.state == .ended) {
            save(snapshot.position, snapshot.duration, snapshot.state == .ended)
        }
    }

    public func toggleControls() {
        if controls && snapshot.state == .playing && !voiceOver && sheet == nil && subtitleImport == .idle { controls = false }
        else { showControls() }
    }

    public func showControls() {
        guard !closed else { return }
        hideTask?.cancel()
        controls = true
        if snapshot.state == .playing && sheet == nil && subtitleImport == .idle && !voiceOver && dragPosition == nil {
            hideTask = after(.seconds(3)) { $0.controls = false }
        }
    }

    public func togglePlayback() {
        guard !closed else { return }
        if snapshot.state == .playing { engine.pause(); persist() }
        else {
            if snapshot.state == .ended { seek(to: 0) }
            engine.play()
        }
        showControls()
    }

    public func drag(to value: Double) {
        dragPosition = min(snapshot.duration, max(0, value))
        showControls()
    }

    public func release() {
        guard let value = dragPosition else { return }
        dragPosition = nil
        seek(to: value)
    }

    public func seek(to value: Double) {
        guard !closed else { return }
        let target = min(snapshot.duration, max(0, value))
        snapshot.position = target
        engine.seek(to: target)
        save(target, snapshot.duration, false)
        showControls()
    }

    public func skip(_ seconds: Int) {
        guard !closed else { return }
        seekAmount = seekAmount.signum() == seconds.signum() ? seekAmount + seconds : seconds
        seek(to: position + Double(seconds))
        seekTask?.cancel()
        seekTask = after(.milliseconds(800)) { $0.seekAmount = 0 }
    }

    public func background() {
        guard !closed else { return }
        persist()
        if !snapshot.inPictureInPicture {
            if offerNext { watchCredits() }
            engine.pause()
        }
    }

    public func close() {
        guard !closed else { return }
        persist()
        closed = true
        subtitleImport = .idle
        for task in [saveTask, hideTask, seekTask, countdownTask, bufferTask] { task?.cancel() }
        engine.onChange = nil
        engine.close()
    }
}
