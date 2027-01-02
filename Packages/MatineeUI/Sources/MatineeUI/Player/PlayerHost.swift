import MatineeCore
import SwiftUI

public enum Haptic { case seek, fit }

@MainActor public struct PlayerHost {
    public let makeEngine: (VideoID) async throws -> any PlaybackEngine
    public let makeSurface: (any PlaybackEngine) -> AnyView
    public let brightness: Binding<Double>
    public typealias SubtitlePicker = @MainActor (@escaping @MainActor (URL?) -> Void) -> AnyView
    public let subtitlePicker: SubtitlePicker?
    public let setLandscape: (Bool) -> Void
    public let haptic: (Haptic) -> Void

    public init(makeEngine: @escaping (VideoID) async throws -> any PlaybackEngine,
                makeSurface: @escaping (any PlaybackEngine) -> AnyView,
                brightness: Binding<Double>, subtitlePicker: SubtitlePicker?,
                setLandscape: @escaping (Bool) -> Void, haptic: @escaping (Haptic) -> Void) {
        self.makeEngine = makeEngine
        self.makeSurface = makeSurface
        self.brightness = brightness
        self.subtitlePicker = subtitlePicker
        self.setLandscape = setLandscape
        self.haptic = haptic
    }
}

public struct PlayRequest: Identifiable, Equatable {
    public let id: VideoID
    public let fromStart: Bool
    public init(_ id: VideoID, fromStart: Bool) {
        self.id = id
        self.fromStart = fromStart
    }
}

extension View {
    @ViewBuilder func playerCover<Content: View>(presented: Binding<Bool>, @ViewBuilder content: @escaping () -> Content) -> some View {
        #if os(iOS)
        self.fullScreenCover(isPresented: presented, content: content)
        #else
        self.sheet(isPresented: presented, content: content)
        #endif
    }
}

struct PlayerContainer: View {
    let library: LibraryModel
    let actions: LibraryActions
    let host: PlayerHost
    let request: PlayRequest
    @State private var model: PlayerModel?
    @State private var failure: PlaybackFailure?
    @State private var initialBrightness: Double?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let model, let (title, episode) = library.library.locate(request.id) {
                PlayerView(model: model, title: title, episode: episode, host: host, close: dismiss,
                           rescan: { Task { await actions.rescan() } })
            } else if let failure {
                FailureView(error: failure, close: dismiss, next: nil, rescan: { Task { await actions.rescan() } })
            } else {
                VStack(spacing: 16) {
                    if let progress = library.download {
                        ProgressView(value: progress).frame(maxWidth: 240)
                        Text("Downloading from iCloud…")
                    }
                    Button("Cancel", action: dismiss).frame(minHeight: 44)
                }
            }
        }
        .foregroundStyle(Color.paper).tint(.paper).preferredColorScheme(.dark)
        .alert(library.playbackNotice ?? "", isPresented: Binding(get: { library.playbackNotice != nil },
            set: { if !$0 { library.playbackNotice = nil } })) {
            Button("OK") { library.playbackNotice = nil }
        }
        .task { await start() }
        .onChange(of: phase) { _, state in
            if state == .background { model?.background() }
        }
        .onChange(of: model?.snapshot.portrait) { _, portrait in
            if let portrait { host.setLandscape(!portrait) }
        }
        .task(id: model != nil) {
            guard let model else { return }
            // The initial geometry request can precede the full screen presentation.
            do { try await Task.sleep(for: .milliseconds(700)) } catch { return }
            if library.playing?.id == request.id { host.setLandscape(!model.snapshot.portrait) }
        }
        .onDisappear {
            model?.close()
            if let initialBrightness { host.brightness.wrappedValue = initialBrightness }
            if model != nil, library.playing == nil { host.setLandscape(false) }
        }
    }

    private func dismiss() {
        model?.close()
        library.playing = nil
    }

    private func start() async {
        guard let (title, _) = library.library.locate(request.id) else { failure = .missing; return }
        let next = UpNext.next(after: request.id, in: title)
        initialBrightness = host.brightness.wrappedValue
        do {
            let engine = try await host.makeEngine(request.id)
            guard !Task.isCancelled else { engine.close(); return }
            let id = request.id
            let progress = actions.progress
            let play = actions.play
            let player = PlayerModel(engine: engine, settings: library.settings, hasNext: next != nil) {
                progress(id, $0, $1, $2)
            } next: {
                if let next { play(next.id, false) }
            }
            model = player
            player.start(at: request.fromStart ? 0 : library.history.startPosition(id))
        } catch let error as PlaybackFailure { failure = error }
        catch { if !Task.isCancelled { failure = .unreadable } }
    }
}
