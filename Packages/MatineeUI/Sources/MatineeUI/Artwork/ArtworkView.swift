import MatineeCore
import SwiftUI

public protocol ArtworkProviding: Sendable {
    func image(for request: ArtworkRequest) async -> Image?
}

public enum ArtworkRequest: Hashable, Sendable {
    case poster(TitleID), backdrop(TitleID), still(VideoID)
}

extension EnvironmentValues {
    @Entry var artworkRevision = 0
}

struct ArtworkView: View {
    private struct LoadID: Hashable {
        let request: ArtworkRequest
        let revision: Int
    }
    @Environment(\.artworkRevision) private var revision
    let title: Title
    let request: ArtworkRequest
    let provider: any ArtworkProviding
    var overlayTitle = false
    @State private var image: Image?
    @ReducedMotion private var reduced: Bool

    var body: some View {
        let seed = title.name.utf8.reduce(17) { ($0 &* 31 &+ Int($1)) & 65535 }
        let hue = Double(seed % 360) / 360
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [Color(hue: hue, saturation: 0.56, brightness: 0.66),
                                        Color(hue: (hue + 0.17).truncatingRemainder(dividingBy: 1),
                                              saturation: 0.8, brightness: 0.15)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                if provider is DemoArtwork {
                    DemoScene(index: DemoLibrary.names.firstIndex(of: title.name) ?? seed % 14)
                } else if let image {
                    image.resizable().scaledToFill().transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .overlay(alignment: .bottomLeading) {
                if overlayTitle && (provider is DemoArtwork || title.poster == nil || image == nil) {
                    ZStack(alignment: .bottomLeading) {
                        LinearGradient(colors: [.clear, .clear, .black.opacity(0.92)],
                                       startPoint: .top, endPoint: .bottom)
                        Text(title.name).font(TypeScale.card.weight(.heavy))
                            .multilineTextAlignment(.leading).lineLimit(3)
                            .foregroundStyle(Color.paper).padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.surface)
                    }
                }
            }
        }
        .task(id: LoadID(request: request, revision: revision)) {
            let next = await provider.image(for: request)
            if !Task.isCancelled {
                withAnimation(reduced ? Motion.fade : .easeIn(duration: 0.25)) { image = next }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
