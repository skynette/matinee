import MatineeCore
import SwiftUI

public struct DemoRoot: View {
    @State private var model: LibraryModel
    public init(empty: Bool = false) {
        _model = State(initialValue: empty ? LibraryModel() : DemoLibrary.make())
    }

    public var body: some View {
        RootView(model: model, actions: actions, artwork: DemoArtwork())
    }

    private var actions: LibraryActions {
        var value = LibraryActions()
        value.addFolder = { model = DemoLibrary.make() }
        value.usePhotos = value.addFolder
        value.markWatched = { model.history.markWatched($0, at: Date()) }
        value.markUnwatched = { model.history.markUnwatched($0) }
        return value
    }
}
