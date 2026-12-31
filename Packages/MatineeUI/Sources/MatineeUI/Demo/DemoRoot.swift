import MatineeCore
import SwiftUI

public struct DemoRoot: View {
    @State private var model: LibraryModel
    private let fail: Bool
    private let ending: Bool
    @State private var brightness = 0.5
    public init(empty: Bool = false, fail: Bool = false, ending: Bool = false) {
        self.fail = fail
        self.ending = ending
        _model = State(initialValue: empty ? LibraryModel() : DemoLibrary.make())
    }

    public var body: some View {
        RootView(model: model, actions: actions, artwork: DemoArtwork(), player: player)
    }

    private var player: PlayerHost {
        PlayerHost(makeEngine: { id in
            guard let (title, episode) = model.library.locate(id) else { throw PlaybackFailure.missing }
            let duration = episode?.file.duration ?? title.files.first?.duration ?? 300
            return DemoEngine(scene: DemoLibrary.names.firstIndex(of: title.name) ?? 0, duration: duration, failure: fail, ending: ending)
        }, makeSurface: { engine in
            AnyView(DemoScene(index: (engine as? DemoEngine)?.scene ?? 0))
        }, brightness: $brightness, pickSubtitle: { nil }, setLandscape: { _ in }, haptic: { _ in })
    }

    private var actions: LibraryActions {
        var value = LibraryActions()
        value.addFolder = { model = DemoLibrary.make() }
        value.usePhotos = value.addFolder
        value.markWatched = { model.history.markWatched($0, at: Date()) }
        value.markUnwatched = { model.history.markUnwatched($0) }
        value.play = { id, start in
            model.playing = PlayRequest(id, fromStart: start)
        }
        value.progress = { id, position, duration, end in
            model.history.note(id, position: position, duration: duration, at: Date(), reachedEnd: end)
        }
        value.saveSettings = { model.settings = $0 }
        value.removeSource = { id in
            model.sources.removeAll { $0.id == id }
            model.library.titles.removeAll { $0.files.first?.source == id }
        }
        value.checkTMDBKey = { _ in model.keyCheck = .offline; return .offline }
        return value
    }
}
