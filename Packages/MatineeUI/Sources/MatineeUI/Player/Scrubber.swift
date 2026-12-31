import MatineeCore
import SwiftUI

struct Scrubber: View {
    let model: PlayerModel

    private func clock(_ value: Double) -> String {
        let n = max(0, Int(value))
        let prefix = n >= 3600 ? "\(n/3600):" : ""
        return prefix + String(format: "%02d:%02d", n/60%60, n%60)
    }

    var body: some View {
        let duration = max(1, model.snapshot.duration)
        let fraction = min(1, max(0, model.position / duration))
        HStack(spacing: 12) {
            Text(clock(model.position)).accessibilityIdentifier("elapsed")
            GeometryReader { geo in
                let x = geo.size.width * fraction
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.4)).frame(height: 4)
                    Capsule().fill(Color.amber).frame(width: x, height: 4)
                    Circle().fill(Color.paper).frame(width: 14).offset(x: x - 7)
                    if model.dragPosition != nil {
                        Text(clock(model.position)).padding(8).background(Color.raised, in: Capsule())
                            .fixedSize().offset(x: max(0, min(x - 32, geo.size.width - 76)), y: -36)
                    }
                }.frame(height: 44).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged {
                        model.drag(to: duration * $0.location.x / max(1, geo.size.width))
                    }.onEnded { _ in model.release() })
            }.frame(height: 44)
                .accessibilityElement(children: .ignore).accessibilityLabel("Playback position")
                .accessibilityIdentifier("scrubber").accessibilityValue(clock(model.position))
                .accessibilityAdjustableAction { direction in
                    model.skip(direction == .increment ? 10 : -10)
                }
            Text("−" + clock(duration - model.position))
        }.font(TypeScale.small.monospacedDigit())
            .padding(.horizontal, 8)
            .background(Color.ink, in: RoundedRectangle(cornerRadius: 10))
    }
}
