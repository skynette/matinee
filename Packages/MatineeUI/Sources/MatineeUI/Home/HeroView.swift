import MatineeCore
import SwiftUI

struct HeroView: View {
    let title: Title
    let height: CGFloat
    let artwork: any ArtworkProviding
    let play: () -> Void
    let details: () -> Void
    @ReducedMotion var reduced: Bool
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
                let frame = title.backdrop == nil && !(artwork is DemoArtwork)
                let panel = min(geo.size.height, geo.size.width * 0.625)
                ArtworkView(title: title, request: .backdrop(title.id), provider: artwork)
                    .frame(height: frame ? panel : geo.size.height)
                    .mask {
                        if frame {
                            LinearGradient(stops: [.init(color: .clear, location: 0),
                                                   .init(color: .black, location: 0.18),
                                                   .init(color: .black, location: 0.7),
                                                   .init(color: .clear, location: 1)],
                                           startPoint: .top, endPoint: .bottom)
                        } else { Color.black }
                    }
                    .frame(height: geo.size.height, alignment: .top)
                    .offset(y: frame ? max(0, (geo.size.height - panel) * 0.35) : 0)
                    .opacity(title.files.first?.availability == .sourceMissing ? 0.45 : 1)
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
