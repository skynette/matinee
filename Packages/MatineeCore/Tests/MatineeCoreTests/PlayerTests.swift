import Foundation
import Testing
@testable import MatineeCore

@Test func offerNextEpisode() {
    #expect(!NextEpisodeRule.shouldOffer(position: 3579, duration: 3600, ended: false))
    #expect(NextEpisodeRule.shouldOffer(position: 3581, duration: 3600, ended: false))
    #expect(!NextEpisodeRule.shouldOffer(position: 299, duration: 300, ended: false))
    #expect(NextEpisodeRule.shouldOffer(position: 300, duration: 300, ended: true))
    #expect(!NextEpisodeRule.shouldOffer(position: 0, duration: 0, ended: false))
    #expect(NextEpisodeRule.shouldOffer(position: 0, duration: 0, ended: true))
}

@MainActor private final class FakeEngine: PlaybackEngine {
    var snapshot = PlaybackSnapshot(state: .playing, duration: 300)
    var onChange: (@MainActor (PlaybackSnapshot) -> Void)?
    var seeks: [Double] = []
    func seek(to time: Double) { seeks.append(time) }
    func load(startAt: Double, autoplay: Bool) {}
    func play() {}
    var pauses = 0
    func pause() { pauses += 1 }
    func setRate(_ value: Float) {}
    func selectAudio(_ id: String) {}
    func selectSubtitle(_ id: String?) {}
    var imported: [URL] = []
    func addSubtitle(_ url: URL) { imported.append(url) }
    func setFill(_ value: Bool) {}
    func setVolume(_ value: Double) {}
    func setSubtitleScale(_ value: Float) {}
    func startPictureInPicture() {}
    func close() {}
}

@Test @MainActor func playerInteraction() async {
    let engine = FakeEngine()
    var saved: [Double] = []
    let model = PlayerModel(engine: engine, settings: AppSettings(), hasNext: true,
                            sleep: { _ in try await Task.sleep(for: .milliseconds(10)) },
                            save: { position, _, _ in saved.append(position) }, next: {})
    model.start(at: 0)
    model.drag(to: 11)
    model.drag(to: 45)
    engine.snapshot.position = 20
    engine.onChange?(engine.snapshot)
    #expect(model.position == 45)
    #expect(engine.seeks.isEmpty)
    model.release()
    #expect(engine.seeks == [45])
    #expect(saved.last == 45)
    model.skip(10)
    model.skip(10)
    #expect(model.seekAmount == 20)
    #expect(engine.seeks.last == 65)
    model.sheet = .tracks
    try? await Task.sleep(for: .milliseconds(30))
    #expect(model.controls)
    model.sheet = nil
    try? await Task.sleep(for: .milliseconds(30))
    #expect(!model.controls)
    engine.snapshot.state = .ended
    engine.onChange?(engine.snapshot)
    #expect(model.countdown == 8)
    model.watchCredits()
    #expect(!model.offerNext)
    model.close()
}

@Test @MainActor func backgroundPlaybackAndClose() {
    let engine = FakeEngine()
    engine.snapshot.position = 97
    var lastSaved: Double?
    var advanced = 0
    let model = PlayerModel(engine: engine, settings: AppSettings(), hasNext: true,
                            save: { value, _, _ in lastSaved = value }, next: { advanced += 1 })
    model.start(at: 0)
    model.voiceOver = true
    model.toggleControls()
    #expect(model.controls)
    engine.snapshot.inPictureInPicture = true
    engine.onChange?(engine.snapshot)
    model.background()
    #expect(lastSaved == 97)
    #expect(engine.pauses == 0)
    engine.snapshot.inPictureInPicture = false
    engine.snapshot.position = 300
    engine.snapshot.state = .ended
    engine.onChange?(engine.snapshot)
    #expect(model.countdown == 8)
    model.background()
    #expect(model.countdown == nil)
    #expect(engine.pauses == 1)
    model.close()
    model.advance()
    model.seek(to: 156)
    #expect(advanced == 0)
    #expect(engine.seeks.isEmpty)
    #expect(lastSaved == 300)
    #expect(engine.onChange == nil)
}

@Test @MainActor func subtitlePickerWaitsForDismissalAndAllowsRetry() {
    let engine = FakeEngine()
    let model = PlayerModel(engine: engine, settings: AppSettings(), hasNext: false,
                            save: { _,_,_ in }, next: {})
    model.start(at: 0)
    model.sheet = .tracks
    model.sheet = nil
    model.sheetDidDismiss()
    #expect(!model.isPickingSubtitle)

    let subtitle = URL(fileURLWithPath: "/Captions.en.srt")
    for attempt in 1...3 {
        model.sheet = .tracks
        model.requestSubtitleFile()
        #expect(model.sheet == nil)
        #expect(!model.isPickingSubtitle)
        model.sheetDidDismiss()
        #expect(model.isPickingSubtitle)
        model.toggleControls()
        #expect(model.controls)
        if attempt == 3 { model.close() }
        model.completeSubtitlePick(attempt == 1 ? nil : subtitle)
        model.completeSubtitlePick(subtitle)
        #expect(!model.isPickingSubtitle)
        #expect(engine.imported.count == (attempt == 1 ? 0 : 1))
    }
    #expect(engine.imported == [subtitle])
}
