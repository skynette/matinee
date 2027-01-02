import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
#endif

// One 700-unit drawing for the transparent in-app mark and the opaque iOS icon.
// Run from the repository root. Use --svg for a scalable copy of the full icon.
enum Segment {
    case move(Int, Int), line(Int, Int), curve(Int, Int, Int, Int, Int, Int), close

    var svg: String {
        switch self {
        case let .move(x, y): "M\(x) \(y)"
        case let .line(x, y): "L\(x) \(y)"
        case let .curve(a, b, c, d, x, y): "C\(a) \(b) \(c) \(d) \(x) \(y)"
        case .close: "Z"
        }
    }
}

let sun: [Segment] = [
    .move(27, 484), .curve(10, 443, 0, 398, 0, 350),
    .curve(0, 157, 157, 0, 350, 0), .curve(543, 0, 700, 157, 700, 350),
    .curve(700, 398, 690, 443, 673, 484), .close,
    // Play is a rounded counter. The triangle sits optically above the horizon.
    .move(256, 158), .curve(256, 123, 283, 107, 316, 126), .line(526, 245),
    .curve(560, 264, 560, 294, 526, 313), .line(316, 432),
    .curve(283, 451, 256, 435, 256, 400), .close,
    .move(46, 524), .line(654, 524), .curve(640, 548, 624, 570, 605, 590),
    .line(95, 590), .curve(76, 570, 60, 548, 46, 524), .close,
    .move(140, 630), .line(560, 630), .curve(502, 674, 429, 700, 350, 700),
    .curve(271, 700, 198, 674, 140, 630), .close
]

typealias Stop = (percent: Int, rgb: Int)
let light: [Stop] = [(0, 0xFFEFAB), (33, 0xFFBD33), (62, 0xFF8820), (82, 0xFF5536), (100, 0xFA304E)]
let sky: [Stop] = [(0, 0x23141A), (52, 0x2C1821), (87, 0x0D0D16), (100, 0x0B0B12)]
func stops(_ colors: [Stop]) -> String {
    colors.map {
        let hex = String(format: "%06X", $0.rgb)
        return ##"<stop offset="\##($0.percent)%" stop-color="#\##(hex)"/>"##
    }.joined()
}

let gradient = #"<linearGradient id="sun" gradientUnits="userSpaceOnUse" x1="271" y1="-2" x2="400" y2="700">\#(stops(light))</linearGradient>"#
let path = #"<path fill="url(#sun)" fill-rule="evenodd" d="\#(sun.map(\.svg).joined(separator: " "))"/>"#
let mark = """
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 700 700" width="700" height="700">
  <defs>\(gradient)</defs>
  \(path)
</svg>

"""
let assets = "Packages/MatineeUI/Sources/MatineeUI/Resources/Brand.xcassets/MatineeMark.imageset"
try mark.write(toFile: assets + "/MatineeMark.svg", atomically: true, encoding: .utf8)

if CommandLine.arguments.contains("--svg") {
    let icon = """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">
      <defs>\(gradient)
        <radialGradient id="sky" gradientUnits="userSpaceOnUse" cx="512" cy="550" r="710">\(stops(sky))</radialGradient>
      </defs>
      <rect width="1024" height="1024" fill="url(#sky)"/>
      <g transform="translate(141 143) scale(1.06)">\(path)</g>
    </svg>

    """
    FileHandle.standardOutput.write(Data(icon.utf8))
    exit(0)
}

#if canImport(CoreGraphics)
enum IconError: Error { case drawing, writing }
guard let space = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                              space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
else { throw IconError.drawing }
func makeGradient(_ colors: [Stop], space: CGColorSpace) throws -> CGGradient {
    let values = colors.flatMap { stop -> [CGFloat] in
        [16, 8, 0].map { CGFloat((stop.rgb >> $0) & 255) / 255 } + [1]
    }
    let positions = colors.map { CGFloat($0.percent) / 100 }
    guard let result = CGGradient(colorSpace: space, colorComponents: values,
                                  locations: positions, count: colors.count) else { throw IconError.drawing }
    return result
}
context.translateBy(x: 0, y: 1024)
context.scaleBy(x: 1, y: -1)
let center = CGPoint(x: 512, y: 550)
context.drawRadialGradient(try makeGradient(sky, space: space), startCenter: center, startRadius: 0,
                           endCenter: center, endRadius: 710, options: [.drawsAfterEndLocation])
context.translateBy(x: 141, y: 143)
context.scaleBy(x: 1.06, y: 1.06)
for element in sun {
    switch element {
    case let .move(x, y): context.move(to: CGPoint(x: x, y: y))
    case let .line(x, y): context.addLine(to: CGPoint(x: x, y: y))
    case let .curve(a, b, c, d, x, y):
        context.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
    case .close: context.closePath()
    }
}
context.clip(using: .evenOdd)
context.drawLinearGradient(try makeGradient(light, space: space), start: CGPoint(x: 271, y: -2),
                           end: CGPoint(x: 400, y: 700), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
let url = URL(fileURLWithPath: "App/Assets.xcassets/AppIcon.appiconset/Icon.png")
guard let image = context.makeImage(),
      let writer = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
else { throw IconError.writing }
CGImageDestinationAddImage(writer, image, nil)
guard CGImageDestinationFinalize(writer) else { throw IconError.writing }
#else
throw CocoaError(.featureUnsupported)
#endif
