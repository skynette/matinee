import MatineeCore
import SwiftUI

struct HomeView: View {
    let model: LibraryModel
    let actions: LibraryActions
    let artwork: any ArtworkProviding
    let namespace: Namespace.ID
    let select: (DetailTarget) -> Void
    @State private var filter = HomeFilter.all
    @State private var scrolled = false
    @State private var appeared = false
    @ReducedMotion var reduced: Bool
    @Environment(\.dynamicTypeSize) var type

    var body: some View {
        let feed = HomeFeed.make(library: model.library, history: model.history, filter: filter)
        GeometryReader { geo in
            ScrollView {
                LazyVStack(spacing: 28) {
                    if let title = feed.hero {
                        HeroView(title: title, height: (geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)*0.62,
                                 artwork: artwork) {
                            if let action = UpNext.action(for: title, history: model.history) {
                                actions.play(action.video, false)
                            }
                        } details: { select(DetailTarget(id: title.id, row: "hero")) }
                        .matchedTransitionSource(id: DetailTarget(id: title.id, row: "hero"), in: namespace)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared || reduced ? 0 : 12)
                        .animation(reduced ? Motion.fade : .easeOut(duration: 0.35), value: appeared)
                    } else {
                        Color.clear.frame(height: geo.safeAreaInsets.top + 60)
                    }
                    if let notice = model.notice { NoticeBar(notice: notice, actions: actions) }
                    ForEach(Array(feed.rows.enumerated()), id: \.element.id) { i, row in
                        TitleRow(row: row, width: geo.size.width, artwork: artwork, namespace: namespace, actions: actions)
                            .opacity(appeared ? 1 : 0)
                            .offset(y: appeared || reduced ? 0 : 12)
                            .animation(reduced ? Motion.fade : .easeOut(duration: 0.35).delay(0.06 * Double(i + 1)), value: appeared)
                    }
                    if feed.rows.isEmpty && model.notice == nil {
                        Text(model.isScanning ? "Looking for videos…" : "No titles here yet.").foregroundStyle(Color.soft)
                    }
                }.padding(.bottom, 24)
            }
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y > 32 } action: { _, next in scrolled = next }
            .refreshable { await actions.rescan() }
            .clipped().padding(.bottom, 1).ignoresSafeArea(edges: .top)
            .overlay(alignment: .top) {
                HStack(spacing: 8) {
                    Beam().frame(width: 32, height: 28)
                    if !type.isAccessibilitySize { Text(Brand.name).font(TypeScale.heading) }
                    Spacer(minLength: 0)
                    Chip(name: "Shows", selected: filter == .shows) { toggle(.shows) }
                    Chip(name: "Movies", selected: filter == .movies) { toggle(.movies) }
                }
                .padding(.horizontal, 16).padding(.vertical, 4)
                .background(Color.ink.opacity(scrolled ? 1 : 0).ignoresSafeArea(edges: .top))
                .animation(Motion.fade, value: scrolled)
            }
        }.onAppear { appeared = true }
    }

    private func toggle(_ choice: HomeFilter) {
        withAnimation(Motion.fade) { filter = filter == choice ? .all : choice }
    }
}
