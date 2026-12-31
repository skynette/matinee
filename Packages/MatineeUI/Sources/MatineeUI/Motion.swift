import SwiftUI

enum Motion {
    static let fade = Animation.easeInOut(duration: 0.2)
    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.86)
}

struct CardPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduced
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduced ? 0.96 : 1)
            .opacity(configuration.isPressed && reduced ? 0.72 : 1)
            .animation(reduced ? Motion.fade : configuration.isPressed ? .easeOut(duration: 0.12) : Motion.spring,
                       value: configuration.isPressed)
    }
}
