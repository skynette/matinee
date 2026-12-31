import UIKit
import MatineeUI
import SwiftUI

@main
struct MatineeApp: App {
    @State private var app = AppModel()
    @Environment(\.scenePhase) private var phase
    @State private var background: Date?
    @State private var loaded = false
    private var library: some View {
        @Bindable var picker = app.picker
        return RootView(model: app.model, actions: app.actions, artwork: app.artwork, player: app.player)
            .overlay {
                if picker.request != nil {
                    ProgressView("Opening Files…").padding(20).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .sheet(item: $picker.request) { request in
                DocumentPicker(kind: .folder) { url in
                    guard picker.request?.id == request.id else { return }
                    picker.request = nil
                    if let url { Task { await app.acceptFolder(url, reconnect: request.reconnect) } }
                }
            }
            .task {
                guard !loaded else { return }
                loaded = true
                await app.loadLibrary()
            }
            .onChange(of: app.model.playing) { _, request in
                Task {
                    await app.artwork.setPaused(request != nil)
                    if request == nil { app.model.artworkRevision += 1 }
                }
            }
            .onChange(of: phase) { _, value in
                if value == .background { background = Date() }
                if value == .active, let start = background {
                    background = nil
                    if Date().timeIntervalSince(start) > 60 || app.sources.contains(where: \.isPhotos) {
                        Task { await app.rescan() }
                    }
                }
            }
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                Color("Ink").ignoresSafeArea()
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
                } else { library }
                #else
                library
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
            VLCSurface(engine: engine)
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
        let directory = try await FixtureFiles.directory()
        let manager = FileManager.default
        let files = try manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        guard let episode = files.first(where: {
            $0.lastPathComponent.hasPrefix("Night.Harbor.S01E01.") && $0.pathExtension == "mkv"
        }) else { throw CocoaError(.fileNoSuchFile) }
        return episode
    }
}

enum FixtureFiles {
    static func directory() async throws -> URL {
        let manager = FileManager.default
        guard let bundle = Bundle.main.url(forResource: "Fixtures", withExtension: nil) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let documents = try manager.url(for: .documentDirectory, in: .userDomainMask,
                                        appropriateFor: nil, create: true)
        let provider = ProcessInfo.processInfo.arguments.contains("-empty-provider")
        if provider || ProcessInfo.processInfo.arguments.contains("-empty-folder") {
            let empty = documents.appending(path: provider ? "File Provider Storage" : "Empty", directoryHint: .isDirectory)
            try manager.createDirectory(at: empty, withIntermediateDirectories: true)
            return empty
        }
        let directory = documents.appending(path: "Fixtures", directoryHint: .isDirectory)
        if !manager.fileExists(atPath: directory.path) {
            if ProcessInfo.processInfo.arguments.contains("-require-existing") { throw CocoaError(.fileNoSuchFile) }
            try manager.copyItem(at: bundle, to: directory)
        }
        return directory
    }
}
#endif
