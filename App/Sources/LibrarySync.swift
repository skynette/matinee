import MatineeCore
import MatineeUI
import Photos
import PhotosUI
import SwiftUI
import UIKit

extension AppModel {
    func loadLibrary() async {
        model.history = await store.load("progress.json", default: WatchHistory())
        model.settings = await store.load("settings.json", default: AppSettings())
        sources = await store.load("sources.json", default: [SavedSource]())
        files = await store.load("library-cache.json", default: [MediaFile]())
        // Do not briefly expose cached clips after access was revoked or restricted.
        if photos.status != .authorized { files.removeAll { $0.origin == .photos } }
        let warning = await store.lastError
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-fixtures") {
            sources = [SavedSource(id: SourceID(raw: "fixtures"), name: "Fixtures")]
            if args.contains("-fresh") {
                model.history = WatchHistory()
                model.settings = AppSettings()
                if args.contains("-large-captions") { model.settings.subtitleScale = 1.4 }
                files = []
            }
        }
        #endif
        readKey()
        photos.changed = { [weak self] in Task { await self?.rescan() } }
        model.sources = sources.map { .init(id: $0.id, name: $0.name, count: 0, state: .scanning) }
        if !files.isEmpty { await publish(files, refreshImages: true) }
        await rescan()
        if let warning { model.notice = .message(warning) }
    }

    nonisolated static func build(_ files: [MediaFile], _ info: [TitleID: TitleInfo]) async -> Library {
        LibraryBuilder.build(files: files, info: info)
    }

    func rescan() async {
        guard !model.isScanning else { pendingScan = true; return }
        model.isScanning = true
        repeat {
            pendingScan = false
            await scanSources()
        } while pendingScan
        model.isScanning = false
    }

    private func scanSources() async {
        scanLengths?.cancel()
        for i in model.sources.indices { model.sources[i].state = .scanning }
        model.notice = nil
        var incoming: [MediaFile] = []
        var unavailable = Set<SourceID>()
        var summaries: [SourceSummary] = []
        var freshFolders = [SourceID: URL]()
        let known = Set(files.map(\.id))
        partialFiles = []
        for var source in sources {
            let id = source.id
            var state = SourceSummary.State.available
            var count = 0
            do {
                let scanned: [MediaFile]
                if source.isPhotos {
                    scanned = try await photos.scan()
                    if photos.status == .limited { state = .limited }
                } else {
                    let root: URL
                    #if DEBUG
                    if source.fixture {
                        root = try await FixtureFiles.directory()
                        if FolderReport.isProviderLocation(root.lastPathComponent) {
                            source.name = FolderReport.displayName(raw: root.lastPathComponent, localized: nil)
                        }
                        if ProcessInfo.processInfo.arguments.contains("-fixtures-missing"), !files.isEmpty, !reconnected {
                            throw CocoaError(.fileReadNoPermission)
                        }
                    } else { (source, root) = try await source.resolve() }
                    #else
                    (source, root) = try await source.resolve()
                    #endif
                    if let index = sources.firstIndex(where: { $0.id == id }), !pendingScan { sources[index] = source }
                    freshFolders[id] = root
                    folders[id] = root
                    let scan = try await FolderSource(id: id, url: root) { [weak self] batch in
                        guard let self else { return }
                        partialFiles.append(contentsOf: batch.filter { !known.contains($0.id) })
                        guard !partialFiles.isEmpty, !pendingScan else { return }
                        // Let the first batch play immediately, then coalesce larger rescans.
                        if partialFiles.count <= 50 || partialFiles.count.isMultiple(of: 500) {
                            await publish(files + partialFiles, refreshImages: true)
                        }
                    }.inspect()
                    scanned = scan.files
                    state = scan.report.state(videos: scanned.count, provider: FolderReport.isProviderLocation(root.lastPathComponent))
                    if state == .partial {
                        // Preserve any cached items that couldn't be enumerated during this pass.
                        unavailable.insert(id)
                    }
                    if state == .empty { model.notice = .empty(source.name) }
                    else if state != .available { model.notice = .scanIssue(id, source.name, state) }
                }
                count = scanned.count
                incoming += scanned
            } catch {
                if source.isPhotos {
                    state = .denied
                    model.notice = .photosOff
                } else {
                    state = .missing
                    unavailable.insert(id)
                    count = files.filter { $0.source == id }.count
                    model.notice = .unavailable(id, source.name)
                }
            }
            summaries.append(SourceSummary(id: id, name: source.name, count: count, state: state))
        }
        if pendingScan { return }
        folders = freshFolders
        files = ScanDiff.merge(old: files, new: incoming, unavailable: unavailable)
        partialFiles = []
        model.sources = summaries
        await publish(files, refreshImages: true)
        await persistSources()
        await enrich()
        probeLengths()
    }

    func persistSources() async {
        do {
            try await store.save("sources.json", sources)
            try await store.save("library-cache.json", files)
        } catch { model.notice = .message("Couldn’t save the library. Check free space and rescan.") }
    }

    func pick(_ reconnect: SourceID? = nil) async {
        #if DEBUG
        if reconnect?.raw == "fixtures" {
            reconnected = true
            await rescan()
            return
        }
        #endif
        picker.open(reconnecting: reconnect)
    }

    func acceptFolder(_ url: URL, reconnect: SourceID?) async {
        do {
            let path = url.standardizedFileURL.pathComponents
            for (id, folder) in folders where id != reconnect {
                let other = folder.standardizedFileURL.pathComponents
                // A provider root with no results must not block a more specific grant.
                if path.count > other.count, path.starts(with: other),
                   model.sources.contains(where: { $0.id == id && $0.count == 0 && $0.state != .scanning }) {
                    continue
                }
                if path.starts(with: other) || other.starts(with: path) { model.notice = .duplicate; return }
            }
            let source = try await SavedSource.picked(url, reconnect: reconnect)
            if let position = sources.firstIndex(where: { $0.id == reconnect }) { sources[position] = source }
            else { sources.append(source) }
            await rescan()
        } catch { model.notice = .message("Couldn’t remember this folder. Choose it again.") }
    }

    func usePhotos() async {
        _ = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        if !sources.contains(where: \.isPhotos) { sources.append(.photos) }
        await rescan()
    }

    func configureSources(_ result: inout LibraryActions) {
        result.addFolder = { Task { await self.pick() } }
        result.reconnect = { id in Task { await self.pick(id) } }
        result.rescan = { await self.rescan() }
        result.usePhotos = { Task { await self.usePhotos() } }
        result.choosePhotos = {
            if let controller = FolderPicker.presenter {
                PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: controller)
            }
        }
        result.openSettings = {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        }
        result.removeSource = { [self] id in
            if id == SavedSource.photos.id { photos.stop() }
            sources.removeAll { $0.id == id }
            Task { await self.rescan() }
        }
    }
}
