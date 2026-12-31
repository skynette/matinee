import SwiftUI

/// Layered landscape prints, drawn at the card's aspect ratio.
struct DemoScene: View {
    let index: Int
    private static let palettes = [
        [0x071327, 0x2D6884, 0xEAA98E], [0x291D3D, 0xA54D61, 0xFFCBA3],
        [0x512A3D, 0xC45B42, 0xF6CC96], [0x163D43, 0x68966A, 0xFFDB95],
        [0x180E37, 0x623485, 0xFA7D85], [0x053B4F, 0x2BAAA6, 0xC0EEE2],
        [0x1B1B38, 0x7075B6, 0xF7A889], [0x302122, 0xAA6641, 0xF9D2B8],
        [0x200F31, 0x762B55, 0xF05E68], [0x06375D, 0x449BC1, 0xE7C8AD],
        [0x132E30, 0x38766E, 0xB7D4BF]
    ]

    var body: some View {
        let colors = Self.palettes[index % Self.palettes.count].map(Color.init(rgb:))
        Canvas { context, size in
            let w = size.width, h = size.height
            let unit = min(w, h)
            let night = colors[0]
            let cream = Color(rgb: 0xFFF3DF)
            func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w, y: y * h) }
            func random(_ n: Int) -> Double {
                let value = sin(Double(n + index * 97) * 41.71) * 12472.32
                return value - floor(value)
            }
            func polygon(_ points: [CGPoint], _ color: Color) {
                var p = Path()
                p.addLines(points)
                p.closeSubpath()
                context.fill(p, with: .color(color))
            }
            func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ color: Color) {
                context.fill(Path(CGRect(x: x*w, y: y*h, width: width*w, height: height*h)), with: .color(color))
            }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: colors), startPoint: .zero, endPoint: point(0, 0.58)))
            for i in 0..<80 {
                let r = 0.3 + random(i) * 1.3
                context.fill(Path(ellipseIn: CGRect(x: random(2*i)*w, y: random(3*i)*h*0.42, width: r, height: r)),
                             with: .color(cream.opacity(0.48)))
            }
            let center = point(index == 0 ? 0.33 : 0.24 + random(7)*0.54, 0.32 + random(6)*0.1)
            let r = unit * (index == 0 ? 0.105 : 0.09 + random(2)*0.16)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                Gradient(colors: [cream.opacity(0.46), .clear]), center: center, startRadius: r, endRadius: r*2.4))
            context.fill(Path(ellipseIn: CGRect(x: center.x-r, y: center.y-r, width: r*2, height: r*2)),
                         with: .color(cream.opacity(0.94)))
            for i in 0..<3 {
                var ridge = [point(0, 0.7)]
                for j in 0...80 {
                    let x = Double(j)/80
                    let phase = Double(index + i)*1.7
                    let y = 0.43 + Double(i)*0.05 + sin(x*8 + phase)*0.053 + sin(x*18 + phase)*0.023
                    ridge.append(point(x, y + 0.014*random(j+i)))
                }
                ridge.append(point(1, 0.7))
                polygon(ridge, night.opacity(0.3 + 0.19*Double(i)))
            }
            let water = Path(CGRect(x: 0, y: h*0.57, width: w, height: h*0.43))
            context.fill(water, with: .linearGradient(Gradient(colors: [colors[1], night, .ink]),
                                                     startPoint: point(0, 0.57), endPoint: point(0, 0.93)))
            for i in 0..<140 {
                let x = random(i+22)
                let y = 0.57 + random(i*11)*0.3
                let reflected = abs(x - center.x/w) < 0.09
                rect(x, y, random(i)*0.08, 0.002, (reflected ? cream : night).opacity(random(i+4)*0.52))
            }
            if index % 4 == 0 {
                polygon([point(0.45,0.585), point(0.68,0.52), point(0.78,0.535), point(1,0.49),
                         point(1,0.59)], night)
                polygon([point(0.655,0.55), point(0.677,0.38), point(0.721,0.38), point(0.742,0.55)], night)
                rect(0.665,0.354,0.068,0.038,night)
                rect(0.67,0.362,0.058,0.018,cream)
                polygon([point(0.65,0.355),point(0.7,0.321),point(0.75,0.355)],night)
                polygon([point(0.68,0.36),point(0,0.27),point(0,0.436),point(0.68,0.38)],cream.opacity(0.18))
                rect(0.695,0.444,0.012,0.018,cream)
            } else if index % 3 == 1 {
                for j in 0...36 {
                    let x = Double(j)/36
                    let y = 0.55 - random(j)*0.17
                    rect(x,y,0.032,0.58-y,night)
                    for k in 0..<5 where random(j*k) > 0.4 {
                        rect(x+0.007,y+0.012*Double(k),0.008,0.005,cream.opacity(0.68))
                    }
                }
            } else {
                for j in 0...32 {
                    let x = Double(j)/32
                    let y = 0.56 - random(j)*0.21
                    polygon([point(x-0.05,0.6),point(x,y),point(x+0.06,0.6)],night.opacity(0.95))
                }
            }
            for j in 0..<6 {
                let x = random(j+9)*0.48+0.11, y = 0.2 + random(j+10)*0.23
                polygon([point(x-0.023,y-0.01),point(x,y-0.003),point(x+0.021,y-0.014),point(x,y+0.004)],night)
            }
        }
    }
}
