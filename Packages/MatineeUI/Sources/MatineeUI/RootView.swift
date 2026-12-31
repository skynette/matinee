import MatineeCore
import SwiftUI

public struct RootView: View {
    let model: LibraryModel
    let actions: LibraryActions
    let artwork: any ArtworkProviding
    @Namespace private var namespace
    @State private var homePath: [DetailTarget] = []
    @Environment(\.accessibilityReduceMotion) private var reduced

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
                TabView {
                    Tab("Home", systemImage: "house") {
                        NavigationStack(path: $homePath) {
                            HomeView(model: model, actions: actions, artwork: artwork, namespace: namespace) {
                                homePath.append($0)
                            }.background(Color.ink)
                                .navigationDestination(for: DetailTarget.self) { details($0) }
                        }
                    }
                    Tab("Search", systemImage: "magnifyingglass") {
                        NavigationStack {
                            SearchView(library: model.library, artwork: artwork, actions: actions, namespace: namespace)
                                .navigationDestination(for: DetailTarget.self) { details($0) }
                        }
                    }
                }
            }
        }
        .foregroundStyle(Color.paper).tint(.paper).preferredColorScheme(.dark)
    }

    @ViewBuilder private func details(_ target: DetailTarget) -> some View {
        if let title = model.library.title(target.id) {
            let page = DetailsView(title: title, model: model, actions: actions, artwork: artwork)
            #if os(iOS)
            if reduced { page } else { page.navigationTransition(.zoom(sourceID: target, in: namespace)) }
            #else
            page
            #endif
        } else {
            Text("This video isn't there any more.")
        }
    }
}
