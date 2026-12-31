import SwiftUI

enum Motion {
    static let fade = Animation.easeInOut(duration: 0.2)
    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.86)
}

struct CardPress: ButtonStyle {
    @ReducedMotion private var reduced: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduced ? 0.96 : 1)
            .opacity(configuration.isPressed && reduced ? 0.72 : 1)
            .animation(reduced ? Motion.fade : configuration.isPressed ? .easeOut(duration: 0.12) : Motion.spring,
                       value: configuration.isPressed)
    }
}

@propertyWrapper
struct ReducedMotion: DynamicProperty {
    @Environment(\.accessibilityReduceMotion) private var system
    var wrappedValue: Bool {
        #if DEBUG
        system || ProcessInfo.processInfo.arguments.contains("-reduce-motion")
        #else
        system
        #endif
    }
}
