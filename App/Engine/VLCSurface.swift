import SwiftUI
import UIKit

struct VLCSurface: View {
    let engine: VLCEngine

    var body: some View {
        VideoSurface(engine: engine)
            .overlay(alignment: .bottom) {
                if let cue = engine.recoveredCue {
                    Text(cue.text).font(.title3.weight(.medium))
                        .foregroundStyle(.white).multilineTextAlignment(.center)
                        .padding(6).background(.black.opacity(0.82), in: RoundedRectangle(cornerRadius: 4))
                        .scaleEffect(CGFloat(engine.scale))
                        .padding(.horizontal, 24).padding(.bottom, 12)
                }
            }
    }
}

private struct VideoSurface: UIViewControllerRepresentable {
    let engine: VLCEngine

    func makeUIViewController(context: Context) -> SurfaceController {
        let controller = SurfaceController()
        controller.engine = engine
        return controller
    }

    func updateUIViewController(_ controller: SurfaceController, context: Context) {}

    final class SurfaceController: UIViewController {
        var engine: VLCEngine?

        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .black
        }

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            if view.window != nil, !view.bounds.isEmpty {
                engine?.attach(view)
            }
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            engine?.attach(view)
        }
    }
}
