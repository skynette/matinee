import MatineeCore
import SwiftUI

struct SearchView: View {
    let library: Library
    let artwork: any ArtworkProviding
    let actions: LibraryActions
    let namespace: Namespace.ID
    @State private var query = ""
    @Environment(\.dynamicTypeSize) var type
    var body: some View {
        let results = LibrarySearch.find(query, in: library)
        ScrollView {
            if results.isEmpty {
                Text("Nothing called '\(query)' in your library.")
                    .font(TypeScale.body).multilineTextAlignment(.center).padding(24)
                    .accessibilityIdentifier("search.empty")
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: type.isAccessibilitySize ? 172 : 104),
                                             spacing: 10)], spacing: 12) {
                    ForEach(results) { title in
                        PosterLink(title: title, row: "search", artwork: artwork, actions: actions, namespace: namespace)
                    }
                }.padding(.horizontal, 16)
            }
        }.clipped().background(Color.ink).navigationTitle("Search")
            .searchable(text: $query, prompt: Text("Search").foregroundColor(.soft))
    }
}
