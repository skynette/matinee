import AVFoundation
import SwiftUI
import UIKit

struct SystemSurface: UIViewRepresentable {
    let engine: SystemEngine
    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
    }
    func makeUIView(context: Context) -> Surface {
        let surface = Surface()
        if let layer = surface.layer as? AVPlayerLayer { engine.attach(layer) }
        return surface
    }
    func updateUIView(_ view: Surface, context: Context) {}
}
