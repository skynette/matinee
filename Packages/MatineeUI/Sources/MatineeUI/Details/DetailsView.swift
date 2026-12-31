import MatineeCore
import SwiftUI

struct DetailTarget: Hashable {
    let id: TitleID
    let row: String
}

struct DetailsView: View {
    let title: Title
    let model: LibraryModel
    let actions: LibraryActions
    let artwork: any ArtworkProviding
    @State private var season: Int?
    @State private var expanded = false
    @Environment(\.dynamicTypeSize) private var type
    @ReducedMotion private var reduced: Bool

    private func label(_ action: PlayAction) -> String {
        let code = title.episodes.first { $0.id == action.video }.map { " " + $0.code } ?? ""
        switch action {
        case .again: return "Watch again"
        case .play: return "Play" + code
        case .resume: return "Resume" + code
        }
    }

    var body: some View {
        let action = UpNext.action(for: title, history: model.history)
        ScrollView {
            VStack(spacing: 0) {
                GeometryReader { geo in
                    let stretch = reduced ? 0 : max(0, geo.frame(in: .scrollView).minY)
                    ArtworkView(title: title, request: .backdrop(title.id), provider: artwork)
                        .frame(height: geo.size.height + stretch)
                        .overlay { LinearGradient(colors: [.black.opacity(0.45), .clear, .clear, .ink],
                                                  startPoint: .top, endPoint: .bottom) }
                        .offset(y: -stretch)
                }.aspectRatio(1.23, contentMode: .fit)
                VStack(alignment: .leading, spacing: 12) {
                    Text(title.name).font(TypeScale.hero).accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("details.title")
                    if !title.facts.isEmpty {
                        Text(title.facts).font(TypeScale.body).foregroundStyle(Color.soft)
                    }
                    if let action {
                        MainButton(title: label(action)) { actions.play(action.video, false) }
                            .accessibilityIdentifier("details.play")
                            .contextMenu { WatchMenu(video: action.video, actions: actions) }
                    }
                    if let overview = title.overview, !overview.isEmpty {
                        Button { withAnimation(reduced ? Motion.fade : Motion.spring) { expanded.toggle() } } label: {
                            Text(overview).font(TypeScale.body).lineLimit(expanded || type > .large ? nil : 3)
                                .fixedSize(horizontal: false, vertical: true)
                                .multilineTextAlignment(.leading).frame(minHeight: 44)
                        }.buttonStyle(.plain).accessibilityHint(expanded ? "Collapse description" : "Expand description")
                    }
                    if case .show(let seasons) = title.content {
                        let fallback = title.episodes.first { $0.id == action?.video }?.season ?? seasons.first?.number ?? 1
                        SeasonMenu(seasons: seasons, selection: Binding(get: { season ?? fallback }, set: { season = $0 }))
                        if let selected = seasons.first(where: { $0.number == (season ?? fallback) }) {
                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(selected.episodes) { episode in
                                    EpisodeRow(title: title, episode: episode, history: model.history,
                                               artwork: artwork, actions: actions)
                                }
                            }
                        }
                    }
                }.padding(.horizontal, 16).padding(.bottom, 32)
            }
        }.ignoresSafeArea(edges: .vertical).background(Color.ink)
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        #endif
    }
}
