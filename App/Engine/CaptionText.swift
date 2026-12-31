import SwiftUI

/// Use the final font size during layout so large captions wrap inside the
/// video surface. A drawing transform would also enlarge the surrounding box.
struct CaptionText: View {
    let text: String
    let scale: Float
    @ScaledMetric(relativeTo: .title3) private var size: CGFloat = 20

    var body: some View {
        Text(text).font(.system(size: size * CGFloat(scale), weight: .medium))
            .foregroundStyle(.white).multilineTextAlignment(.center)
            .padding(6).background(.black.opacity(0.82), in: RoundedRectangle(cornerRadius: 4))
            .padding(.horizontal, 24).padding(.bottom, 12)
            .accessibilityIdentifier("player.caption")
    }
}
