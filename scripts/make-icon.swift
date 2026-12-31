import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum IconError: Error { case drawing, writing }

let size = 1024
guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { throw IconError.drawing }
let ink = CGColor(red: 11/255, green: 11/255, blue: 14/255, alpha: 1)
context.setFillColor(ink)
context.fill(CGRect(x: 0, y: 0, width: size, height: size))
context.move(to: CGPoint(x: 136, y: 418))
context.addLine(to: CGPoint(x: 888, y: 166))
context.addLine(to: CGPoint(x: 888, y: 858))
context.addLine(to: CGPoint(x: 136, y: 606))
context.closePath()
context.move(to: CGPoint(x: 463, y: 362))
context.addLine(to: CGPoint(x: 726, y: 512))
context.addLine(to: CGPoint(x: 463, y: 662))
context.closePath()
context.setFillColor(CGColor(red: 1, green: 178/255, blue: 36/255, alpha: 1))
context.fillPath(using: .evenOdd)
let url = URL(fileURLWithPath: "App/Assets.xcassets/AppIcon.appiconset/Icon.png")
guard let image = context.makeImage(),
      let writer = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
else { throw IconError.writing }
CGImageDestinationAddImage(writer, image, nil)
guard CGImageDestinationFinalize(writer) else { throw IconError.writing }
