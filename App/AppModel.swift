import AVFoundation
import MatineeCore
import MatineeUI
import SwiftUI
import UIKit
import os

@MainActor final class AppModel {
    let model = LibraryModel()
    let store: JSONStore
    let artwork = ArtworkPipeline()
    var generation = 0
    var scanLengths: Task<Void, Never>?
    let picker = FolderPicker()
    let photos = PhotosSource()
    var sources = [SavedSource]()
    var files = [MediaFile]()
    var partialFiles = [MediaFile]()
    var info = [TitleID: TitleInfo]()
    var pendingScan = false
    var reconnected = false
    var client: TMDBClient?
    var metadataTask: Task<Void, Never>?
    lazy var titleStore = TitleInfoStore(store: store)
    var folders: [SourceID: URL] = [:]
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

    var actions: LibraryActions {
        var result = LibraryActions()
        configureSources(&result)
        configureSettings(&result)
        result.clearImages = { [self] in
            Task {
                do {
                    try await artwork.clear()
                    model.artworkRevision += 1
                } catch { model.notice = .message("Couldn’t clear the cache. Try again.") }
            }
        }
        result.play = { [self] id, start in
            if let (title, episode) = model.library.locate(id),
               let file = episode?.file ?? title.files.first, file.availability == .sourceMissing {
                Task { await self.pick(file.source) }
                return
            }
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
        subtitlePicker: { AnyView(DocumentPicker(kind: .subtitle, complete: $0)) }, setLandscape: { landscape in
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
        let image = await artwork.cachedCover(for: title.id)
        let label = title.name + (episode.map { " · " + $0.code } ?? "")
        defer { model.download = nil }
        let progress: @MainActor @Sendable (Double) -> Void = { [weak self] value in
            if self?.model.playing?.id == id { self?.model.download = value }
        }
        func systemEngine(_ item: AVPlayerItem) throws -> SystemEngine {
            let engine = SystemEngine(item: item, settings: settings)
            engine.audioSession = try AudioSession(engine: engine, title: label, image: image)
            engine.subtitleError = { [weak self] in self?.model.playbackNotice = "Couldn’t read this subtitle. Choose a UTF-8 text file." }
            return engine
        }
        if file.origin == .photos {
            let item = try await photos.playerItem(file.relativePath, progress: progress)
            try Task.checkCancellation()
            return try systemEngine(item)
        }
        guard let folder = folders[file.source] else { throw PlaybackFailure.missing }
        var url = folder.appending(path: file.relativePath)
        #if DEBUG
        if file.source.raw == "fixtures", ProcessInfo.processInfo.arguments.contains("-deleted") {
            url = folder.appending(path: "Missing.mkv")
        }
        // Exercise the Photos player and its subtitle importer without a Photos grant.
        if file.source.raw == "fixtures", url.pathExtension == "mp4",
           ProcessInfo.processInfo.arguments.contains("-system-fixture") {
            return try systemEngine(AVPlayerItem(url: url))
        }
        #endif
        let lease = FolderAccess(folder)
        try await CloudDownload.prepare(file, at: url, progress: progress)
        try Task.checkCancellation()
        let engine = VLCEngine()
        engine.audioSession = try AudioSession(engine: engine, title: label, image: image)
        engine.configure(url: url, subtitles: file.subtitlePaths.map { folder.appending(path: $0) },
                         settings: settings, release: { withExtendedLifetime(lease) {} })
        engine.subtitleError = { [weak self] in self?.model.playbackNotice = "Couldn’t load subtitles. Choose another file." }
        engine.selection = { [weak self] subtitle, value in
            guard let self, episode != nil else { return }
            var current = languages[title.id] ?? model.settings
            if subtitle { current.subtitleLanguage = value } else { current.audioLanguage = value }
            languages[title.id] = current
        }
        return engine
    }
}
