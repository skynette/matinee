import MatineeCore
import SwiftUI

public struct RootView: View {
    let model: LibraryModel
    let actions: LibraryActions
    let artwork: any ArtworkProviding
    public init(model: LibraryModel, actions: LibraryActions, artwork: any ArtworkProviding) {
        self.model = model
        self.actions = actions
        self.artwork = artwork
    }

    public var body: some View {
        ZStack {
            Color.ink.ignoresSafeArea()
            if model.sources.isEmpty && model.library.titles.isEmpty {
                WelcomeView(model: model, actions: actions)
            } else {
                HomeView(model: model, actions: actions, artwork: artwork) { _ in }
            }
        }
        .foregroundStyle(Color.paper).tint(.paper).preferredColorScheme(.dark)
    }
}
