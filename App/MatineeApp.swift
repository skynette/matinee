import UIKit
import MatineeUI
import SwiftUI

@main
struct MatineeApp: App {
    var body: some Scene {
        WindowGroup {
            ZStack {
                Color("Ink").ignoresSafeArea()
                Text(Brand.name).font(.largeTitle.bold())
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-smoke") {
                    SmokePlayer()
                } else if ProcessInfo.processInfo.arguments.contains("-demo-compact") {
                    DemoRoot().frame(width: 375, height: 667).clipped()
                } else if ProcessInfo.processInfo.arguments.contains("-demo") {
                    DemoRoot(fail: ProcessInfo.processInfo.arguments.contains("-fail"),
                             ending: ProcessInfo.processInfo.arguments.contains("-ending"))
                } else if ProcessInfo.processInfo.arguments.contains("-demo-empty") {
                    DemoRoot(empty: true)
                }
                #endif
            }
        }
    }
}

#if DEBUG
private struct SmokePlayer: View {
    @State private var engine = VLCEngine()
    @State private var failed = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            SmokeSurface(engine: engine)
                .ignoresSafeArea()
            Text(String(engine.seconds))
                .monospacedDigit()
                .padding(12)
                .background(.black.opacity(0.7), in: Capsule())
                .accessibilityIdentifier("smoke.time")
                .padding()
        }
        .task {
            do {
                let url = try await Self.copyFixture()
                try engine.open(url)
            } catch {
                failed = true
            }
        }
        .onDisappear { engine.close() }
        .alert("\(Brand.name) can't play this file.", isPresented: $failed) {
            Button("Close") { engine.close() }
        }
    }

    private nonisolated static func copyFixture() async throws -> URL {
        let manager = FileManager.default
        guard let bundle = Bundle.main.url(forResource: "Fixtures", withExtension: nil) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let documents = try manager.url(for: .documentDirectory, in: .userDomainMask,
                                        appropriateFor: nil, create: true)
        let directory = documents.appending(path: "Fixtures", directoryHint: .isDirectory)
        if !manager.fileExists(atPath: directory.path) {
            try manager.copyItem(at: bundle, to: directory)
        }
        let files = try manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        guard let episode = files.first(where: {
            $0.lastPathComponent.hasPrefix("Night.Harbor.S01E01.") && $0.pathExtension == "mkv"
        }) else { throw CocoaError(.fileNoSuchFile) }
        return episode
    }
}

private struct SmokeSurface: UIViewControllerRepresentable {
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
#endif
