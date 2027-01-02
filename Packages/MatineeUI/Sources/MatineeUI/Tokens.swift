import SwiftUI

extension Color {
    init(rgb: Int) {
        self.init(red: Double((rgb >> 16) & 255) / 255, green: Double((rgb >> 8) & 255) / 255,
                  blue: Double(rgb & 255) / 255)
    }
    static let ink = Color(rgb: 0x0B0B0E)
    static let surface = Color(rgb: 0x17171C)
    static let raised = Color(rgb: 0x24242B)
    static let paper = Color(rgb: 0xF5F3EE)
    static let soft = Color(rgb: 0xA9A7A1)
    static let amber = Color(rgb: 0xFFB224)
    static let onAmber = Color(rgb: 0x1A1204)
    static let danger = Color(rgb: 0xFF6B5E)
}

enum TypeScale {
    static let hero = Font.largeTitle.weight(.heavy)
    static let heading = Font.title3.bold()
    static let card = Font.subheadline.weight(.semibold)
    static let body = Font.subheadline
    static let small = Font.footnote
}

struct MatineeMark: View {
    var body: some View {
        Image("MatineeMark", bundle: .module)
            .renderingMode(.original)
            .resizable()
            .aspectRatio(1, contentMode: .fit)
            .accessibilityHidden(true)
    }
}
