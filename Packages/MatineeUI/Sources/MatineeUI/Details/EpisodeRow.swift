import MatineeCore
import SwiftUI

struct WatchMenu: View {
    let video: VideoID
    let actions: LibraryActions
    var body: some View {
        Button("Mark as watched") { actions.markWatched(video) }
        Button("Mark as unwatched") { actions.markUnwatched(video) }
        Button("Play from the beginning") { actions.play(video, true) }
    }
}

struct EpisodeRow: View {
    let title: Title
    let episode: Episode
    let history: WatchHistory
    let artwork: any ArtworkProviding
    let actions: LibraryActions
    @Environment(\.dynamicTypeSize) var type

    var body: some View {
        let watched = history.records[episode.id]?.finished == true
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) :
            AnyLayout(HStackLayout(spacing: 12))
        HStack(alignment: .top, spacing: 4) {
            playButton(layout: layout, watched: watched)
            Menu {
                WatchMenu(video: episode.id, actions: actions)
            } label: {
                Image(systemName: "ellipsis").font(.headline)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("More actions for \(episode.code)")
            .accessibilityIdentifier("episode.actions.\(episode.code)")
        }
    }

    private func playButton(layout: AnyLayout, watched: Bool) -> some View {
        Button { actions.play(episode.id, false) } label: {
            VStack(alignment: .leading, spacing: 8) {
                layout {
                    ArtworkView(title: title, request: .still(episode.id), provider: artwork)
                        .aspectRatio(16/9, contentMode: .fit)
                        .frame(width: type.isAccessibilitySize ? nil : 120)
                        .overlay { Image(systemName: "play.circle.fill").font(.title2).shadow(radius: 4) }
                        .overlay(alignment: .topTrailing) {
                            if watched {
                                Image(systemName: "checkmark.circle.fill")
                                    .background(.black.opacity(0.8), in: Circle()).padding(4)
                            }
                        }
                        .overlay(alignment: .bottom) { ProgressBar(fraction: history.fraction(episode.id)) }
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .availability(episode.file.availability)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(episode.numbers.lowerBound). \(episode.title ?? episode.code)").font(TypeScale.card)
                        if let duration = episode.file.duration {
                            Text("\(Int(ceil(duration/60))) min").font(TypeScale.body).foregroundStyle(Color.paper).background(Color.ink)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                if let overview = episode.overview {
                    Text(overview).font(TypeScale.body).foregroundStyle(Color.paper).lineLimit(type > .large ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }.multilineTextAlignment(.leading).contentShape(Rectangle())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel([episode.code, episode.title, episode.file.duration.map { "\(Int(ceil($0 / 60))) min" },
                             episode.overview].compactMap { $0 }.joined(separator: ", "))
        .accessibilityIdentifier("episode.\(episode.code)")
        .accessibilityValue(watched ? "Watched" : "Unwatched")
        .buttonStyle(CardPress())
        .contextMenu { WatchMenu(video: episode.id, actions: actions) }
    }
}
