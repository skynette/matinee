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

struct Beam: View {
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            Path { p in
                p.move(to: CGPoint(x: 0, y: h * 0.36))
                p.addLine(to: CGPoint(x: w, y: 0))
                p.addLine(to: CGPoint(x: w, y: h))
                p.addLine(to: CGPoint(x: 0, y: h * 0.64))
                p.closeSubpath()
                p.move(to: CGPoint(x: w * 0.45, y: h * 0.29))
                p.addLine(to: CGPoint(x: w * 0.8, y: h * 0.5))
                p.addLine(to: CGPoint(x: w * 0.45, y: h * 0.71))
                p.closeSubpath()
            }.fill(Color.amber, style: FillStyle(eoFill: true))
        }.aspectRatio(1.15, contentMode: .fit).accessibilityHidden(true)
    }
}
