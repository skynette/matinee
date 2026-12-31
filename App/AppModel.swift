import MatineeCore
import MatineeUI
import SwiftUI
import UIKit
import os

struct LocalArtwork: ArtworkProviding {
    func image(for request: ArtworkRequest) async -> Image? { nil }
}

@MainActor final class AppModel {
    let model = LibraryModel()
    let store: JSONStore
    let artwork = LocalArtwork()
    private var folders: [SourceID: URL] = [:]
    private var languages: [TitleID: AppSettings] = [:]
    private var progressWrite: Task<Void, Never>?

    init() {
        let directory = URL.applicationSupportDirectory.appending(path: "Library")
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fixtures") {
            store = JSONStore(directory: directory.appending(path: "Tests"))
            return
        }
        #endif
        store = JSONStore(directory: directory)
    }

    func start() async {
        model.history = await store.load("progress.json", default: WatchHistory())
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-fixtures") {
            if args.contains("-fresh") { model.history = WatchHistory() }
            do {
                let (root, library) = try await Self.fixtures()
                let id = SourceID(raw: "fixtures")
                folders[id] = root
                model.sources = [.init(id: id, name: "Fixtures", count: 4, state: .available)]
                model.library = library
            } catch { model.notice = .message("Couldn't load the test clips. Reinstall the debug build.") }
        }
        #endif
    }

    #if DEBUG
    private nonisolated static func fixtures() async throws -> (URL, Library) {
        let root = try await FixtureFiles.directory()
        let names = try FileManager.default.contentsOfDirectory(atPath: root.path)
        let id = SourceID(raw: "fixtures")
        let files = try names.compactMap { name -> MediaFile? in
            let url = root.appending(path: name)
            let size = Int64(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)
            guard VideoFileFilter.isVideo(name: name, size: size) else { return nil }
            return MediaFile(source: id, relativePath: name, size: size,
                             added: Date(timeIntervalSince1970: name.hasPrefix("Night") ? 3 : name.hasPrefix("The") ? 2 : 1),
                             subtitlePaths: SubtitleMatcher.match(video: name, candidates: names))
        }
        return (root, LibraryBuilder.build(files: files))
    }
    #endif

    var actions: LibraryActions {
        var result = LibraryActions()
        result.play = { [self] id, start in
            model.playing = PlayRequest(id, fromStart: start)
        }
        result.progress = { [self] id, time, duration, ended in
            model.history.note(id, position: time, duration: duration, at: Date(), reachedEnd: ended)
            writeProgress()
        }
        result.markWatched = { [self] id in
            model.history.markWatched(id, at: Date())
            writeProgress()
        }
        result.markUnwatched = { [self] id in
            model.history.markUnwatched(id)
            writeProgress()
        }
        return result
    }

    private func writeProgress() {
        let previous = progressWrite
        progressWrite = Task { [store, model, history = model.history] in
            await previous?.value
            do { try await store.save("progress.json", history) }
            catch { model.notice = .message("Couldn't save progress. Free up space and try again.") }
        }
    }

    var player: PlayerHost {
        PlayerHost(makeEngine: makeEngine, makeSurface: { engine in
            if let engine = engine as? VLCEngine { return AnyView(VLCSurface(engine: engine)) }
            if let engine = engine as? SystemEngine { return AnyView(SystemSurface(engine: engine)) }
            return AnyView(Color.black)
        }, brightness: Binding(get: { UIScreen.main.brightness }, set: { UIScreen.main.brightness = $0 }),
        pickSubtitle: { nil }, setLandscape: { landscape in
            let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
            scene?.requestGeometryUpdate(.iOS(interfaceOrientations: landscape ? .landscape : .portrait)) { _ in
                Logger().notice("Rotation is unavailable")
            }
        }, haptic: { _ in UIImpactFeedbackGenerator(style: .light).impactOccurred() })
    }

    private func makeEngine(_ id: VideoID) async throws -> any PlaybackEngine {
        guard let (title, episode) = model.library.locate(id),
              let file = episode?.file ?? title.files.first else { throw PlaybackFailure.missing }
        let settings = languages[title.id] ?? model.settings
        let label = title.name + (episode.map { " · " + $0.code } ?? "")
        guard let folder = folders[file.source] else { throw PlaybackFailure.missing }
        let url = folder.appending(path: file.relativePath)
        guard FileManager.default.fileExists(atPath: url.path) else { throw PlaybackFailure.missing }
        let engine = VLCEngine()
        engine.audioSession = try AudioSession(engine: engine, title: label, image: nil)
        engine.configure(url: url, subtitles: file.subtitlePaths.map { folder.appending(path: $0) },
                         settings: settings, release: {})
        engine.selection = { [weak self] subtitle, value in
            guard let self, episode != nil else { return }
            var current = languages[title.id] ?? model.settings
            if subtitle { current.subtitleLanguage = value } else { current.audioLanguage = value }
            languages[title.id] = current
        }
        return engine
    }
}
