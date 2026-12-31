import MatineeCore
import SwiftUI

struct HeroView: View {
    let title: Title
    let height: CGFloat
    let artwork: any ArtworkProviding
    let play: () -> Void
    let details: () -> Void
    @Environment(\.accessibilityReduceMotion) var reduced
    @Environment(\.dynamicTypeSize) var type

    var body: some View {
        VStack(spacing: 12) {
            Spacer(minLength: height * 0.5)
            Text(title.name).font(TypeScale.hero).multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader).accessibilityIdentifier("hero.title")
            if !title.facts.isEmpty {
                Text(title.facts.replacingOccurrences(of: "  ·  ", with: type.isAccessibilitySize ? "  " : "  ·  "))
                    .font(TypeScale.body).foregroundStyle(Color.paper).multilineTextAlignment(.center)
            }
            let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
            layout {
                MainButton(title: "Play", action: play)
                MainButton(title: "Details", icon: "info.circle", secondary: true, action: details)
            }.padding(.top, 4)
        }
        .padding(.horizontal, 16).frame(minHeight: height)
        .background {
            GeometryReader { geo in
                let distance = geo.frame(in: .scrollView).minY
                ArtworkView(title: title, request: .backdrop(title.id), provider: artwork)
                    .offset(y: reduced ? 0 : -distance * 0.15)
                    .overlay {
                        LinearGradient(stops: [.init(color: .black.opacity(0.55), location: 0),
                                               .init(color: .clear, location: 0.27),
                                               .init(color: .clear, location: 0.48),
                                               .init(color: .ink.opacity(0.82), location: 0.73),
                                               .init(color: .ink, location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                    }
            }.clipped()
        }
    }
}
