import MatineeCore
import MatineeUI
@preconcurrency import Photos
import SwiftUI
import UIKit
import os

actor ArtworkPipeline: ArtworkProviding {
    private struct Source {
        let remote: URL?
        let file: MediaFile
        let folder: URL?
        let width: Int
    }
    private let cache = ImageCache()
    private var sources: [ArtworkRequest: Source] = [:]
    private var running = 0
    private var paused = false
    private var grabs: [UUID: Task<CGImage?, Never>] = [:]

    func update(_ library: Library, folders: [SourceID: URL]) {
        var result: [ArtworkRequest: Source] = [:]
        for title in library.titles {
            guard let file = title.files.first else { continue }
            let folder = folders[file.source]
            result[.poster(title.id)] = Source(remote: title.poster, file: file, folder: folder, width: 750)
            result[.backdrop(title.id)] = Source(remote: title.backdrop, file: file, folder: folder, width: 1280)
            for episode in title.episodes {
                result[.still(episode.id)] = Source(remote: episode.still, file: episode.file,
                                                   folder: folders[episode.file.source], width: 480)
            }
        }
        sources = result
    }

    func setPaused(_ value: Bool) {
        paused = value
        if value { for task in grabs.values { task.cancel() } }
    }

    func cachedCover(for id: TitleID) async -> UIImage? {
        guard let source = sources[.poster(id)] else { return nil }
        let key = source.remote?.absoluteString ?? "\(source.file.id.raw)-\(source.file.size)-\(source.width)"
        return await cache.get(key, width: source.width).map { UIImage(cgImage: $0) }
    }

    func clear() async throws { try await cache.clear() }

    func image(for request: ArtworkRequest) async -> Image? {
        guard let source = sources[request], !Task.isCancelled else { return nil }
        let key = source.remote?.absoluteString ?? "\(source.file.id.raw)-\(source.file.size)-\(source.width)"
        var output = await cache.get(key, width: source.width)
        if output == nil {
            if let remote = source.remote {
                do {
                    let (data, response) = try await URLSession.shared.data(from: remote)
                    if (response as? HTTPURLResponse)?.statusCode == 200 {
                        output = await cache.decode(data, width: source.width)
                    }
                } catch { Logger().debug("Artwork request unavailable, trying a frame") }
            }
            if output == nil, source.file.availability == .here {
                output = await frame(source)
            }
            if let output, !Task.isCancelled { await cache.put(output, key: key) }
        }
        guard let output, !Task.isCancelled else { return nil }
        return Image(decorative: output, scale: 1)
    }

    private func frame(_ source: Source) async -> CGImage? {
        while running >= 2 || paused {
            do { try await Task.sleep(for: .milliseconds(80)) } catch { return nil }
        }
        guard !Task.isCancelled else { return nil }
        running += 1
        let token = UUID()
        defer { running -= 1; grabs[token] = nil }
        let work = Task<CGImage?, Never> {
            if source.file.origin == .photos { return await photo(source) }
            guard let folder = source.folder else { return nil }
            let lease = FolderAccess(folder)
            defer { withExtendedLifetime(lease) {} }
            let url = folder.appending(path: source.file.relativePath)
            for time: Float in [0.3, 0.5] {
                guard !Task.isCancelled else { return nil }
                let capture = await VLCThumbnailer()
                guard let image = await capture.frame(url: url, position: time, width: source.width) else { return nil }
                if !isBlack(image) { return image }
            }
            return nil
        }
        grabs[token] = work
        return await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }
    }

    private func photo(_ source: Source) async -> CGImage? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [source.file.relativePath], options: nil).firstObject else {
            return nil
        }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImage(for: asset,
                targetSize: CGSize(width: source.width, height: source.width), contentMode: .aspectFit,
                options: options) { image, _ in continuation.resume(returning: image?.cgImage) }
        }
    }

    private func isBlack(_ image: CGImage) -> Bool {
        var pixels = [UInt8](repeating: 0, count: 144)
        return pixels.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(data: bytes.baseAddress, width: 16, height: 9, bitsPerComponent: 8,
                                          bytesPerRow: 16, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: 16, height: 9))
            return bytes.reduce(0) { $0 + Int($1) } < 144 * 10
        }
    }
}
