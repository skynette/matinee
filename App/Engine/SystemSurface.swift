import AVFoundation
import SwiftUI
import UIKit

struct SystemSurface: View {
    let engine: SystemEngine
    var body: some View {
        SystemVideoLayer(engine: engine).overlay(alignment: .bottom) {
            if let text = engine.captions.text {
                Text(text).font(.title3).foregroundStyle(.white).multilineTextAlignment(.center)
                    .padding(6).background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 4))
                    .scaleEffect(CGFloat(engine.captions.scale))
                    .padding(.horizontal, 36).padding(.bottom, 52)
            }
        }
    }
}

private struct SystemVideoLayer: UIViewRepresentable {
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
