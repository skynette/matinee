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
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Color.soft).accessibilityHidden(true)
                ZStack(alignment: .leading) {
                    if query.isEmpty {
                        Text("Search").font(.body).foregroundStyle(Color.soft)
                            .accessibilityHidden(true).allowsHitTesting(false)
                    }
                    TextField("", text: $query)
                        .textFieldStyle(.plain).font(.body).submitLabel(.search)
                        .frame(minHeight: 44)
                        .accessibilityLabel("Search titles and episodes")
                        .accessibilityIdentifier("search.query")
                }
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44).contentShape(Rectangle())
                    }.accessibilityLabel("Clear search").accessibilityIdentifier("search.clear")
                }
            }.frame(minHeight: 48).padding(.horizontal, 12)
                .background(Color.surface, in: RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal, 16)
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
            }.scrollDismissesKeyboard(.immediately)
        }.padding(.bottom, 1).background(Color.ink).navigationTitle("Search")
    }
}
