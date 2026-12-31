import CryptoKit
import ImageIO
import UIKit
import os

actor ImageCache {
    private let memory = NSCache<NSString, UIImage>()
    private let directory = URL.cachesDirectory.appending(path: "Artwork")
    private let limit = 500_000_000
    private var bytes: Int?
    init() { memory.totalCostLimit = 64_000_000 }

    private func path(_ key: String) -> URL {
        let hash = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appending(path: hash)
    }

    func get(_ key: String, width: Int) -> CGImage? {
        if let image = memory.object(forKey: key as NSString) { return image.cgImage }
        let url = path(key)
        guard let data = try? Data(contentsOf: url), let image = decode(data, width: width) else { return nil }
        remember(image, key: key)
        do { try FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path) }
        catch { Logger().debug("Unable to update cached artwork date") }
        return image
    }

    func decode(_ data: Data, width: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let settings: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceShouldCacheImmediately: true,
                                        kCGImageSourceThumbnailMaxPixelSize: width]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, settings as CFDictionary)
    }

    private func remember(_ image: CGImage, key: String) {
        memory.setObject(UIImage(cgImage: image), forKey: key as NSString, cost: image.bytesPerRow * image.height)
    }

    func put(_ image: CGImage, key: String) {
        remember(image, key: key)
        guard let data = UIImage(cgImage: image).jpegData(compressionQuality: 0.86) else { return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let destination = path(key)
            try data.write(to: destination, options: .atomic)
            if let bytes { self.bytes = bytes + data.count }
            if bytes == nil || (bytes ?? 0) > limit { try trim() }
        } catch { Logger().notice("Artwork will only be kept in memory") }
    }

    private func trim() throws {
        let manager = FileManager.default
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]
        let urls = try manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys))
        let entries = try urls.map { url in
            let values = try url.resourceValues(forKeys: keys)
            return (url, values.fileSize ?? 0, values.contentModificationDate ?? Date.distantPast)
        }
        var total = entries.reduce(0) { $0 + $1.1 }
        for (url, size, _) in entries.sorted(by: { $0.2 < $1.2 }) {
            if total <= limit { break }
            try manager.removeItem(at: url)
            total -= size
        }
        bytes = total
    }

    func clear() throws {
        memory.removeAllObjects()
        if FileManager.default.fileExists(atPath: directory.path) { try FileManager.default.removeItem(at: directory) }
        bytes = 0
    }
}
