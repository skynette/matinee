import MatineeCore
import SwiftUI

struct PosterCard: View {
    let title: Title
    let artwork: any ArtworkProviding
    var body: some View {
        ArtworkView(title: title, request: .poster(title.id), provider: artwork, overlayTitle: true)
            .aspectRatio(2/3, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(alignment: .topTrailing) {
                if title.files.first?.availability == .inCloud {
                    Image(systemName: "icloud").padding(8).background(.black.opacity(0.6), in: Circle()).padding(4)
                }
            }
            .opacity(title.files.first?.availability == .sourceMissing ? 0.45 : 1)
    }
}

struct WideCard: View {
    let item: ContinueItem
    let artwork: any ArtworkProviding

    var subtitle: String {
        let left = item.secondsLeft.map { "\(Int(ceil($0/60))) min left" }
        return [item.episode?.code, left].compactMap { $0 }.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ArtworkView(title: item.title, request: .backdrop(item.id), provider: artwork)
                .aspectRatio(16/9, contentMode: .fit)
                .overlay {
                    Image(systemName: "play.fill").font(.headline).padding(12)
                        .background(.black.opacity(0.58), in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.65)))
                }
                .overlay(alignment: .bottom) { ProgressBar(fraction: item.fraction) }
                .clipShape(RoundedRectangle(cornerRadius: 10)).padding(.bottom, 4)
            Text(item.title.name).font(TypeScale.card)
            Text(subtitle).font(TypeScale.small).foregroundStyle(Color.soft)
        }.multilineTextAlignment(.leading)
    }
}

struct TitleRow: View {
    @Environment(\.dynamicTypeSize) private var type
    let row: HomeRow
    let width: CGFloat
    let artwork: any ArtworkProviding
    let namespace: Namespace.ID
    let actions: LibraryActions
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(row.id).font(TypeScale.heading).accessibilityAddTraits(.isHeader).padding(.leading, 16)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 10) {
                    if case .continueWatching(let items) = row {
                        ForEach(items) { item in
                            Button { actions.play(item.video, false) } label: {
                                WideCard(item: item, artwork: artwork).frame(width: width * (type.isAccessibilitySize ? 0.76 : 0.56))
                            }.accessibilityIdentifier("continue.\(item.title.name)")
                        }
                    } else {
                        ForEach(row.titles) { title in
                            PosterLink(title: title, row: row.id, artwork: artwork, actions: actions, namespace: namespace)
                                .frame(width: width * (type.isAccessibilitySize ? 0.60 : 0.32))
                        }
                    }
                }.buttonStyle(CardPress()).padding(.horizontal, 16)
            }.scrollIndicators(.hidden)
        }
    }
}

struct PosterLink: View {
    let title: Title
    let row: String
    let artwork: any ArtworkProviding
    let actions: LibraryActions
    let namespace: Namespace.ID
    var body: some View {
        let route = DetailTarget(id: title.id, row: row)
        NavigationLink(value: route) {
            PosterCard(title: title, artwork: artwork)
                .matchedTransitionSource(id: route, in: namespace)
        }.buttonStyle(CardPress())
            .accessibilityLabel(title.name)
            .accessibilityIdentifier("\(row).\(title.name)")
            .contextMenu {
                if case .movie(let file) = title.content { WatchMenu(video: file.id, actions: actions) }
            }
    }
}
