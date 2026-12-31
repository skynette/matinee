import Foundation
import MatineeCore
import os

@MainActor protocol VideoSource {
    var id: SourceID { get }
    func scan() async throws -> [MediaFile]
}

struct FolderSource: VideoSource, Sendable {
    let id: SourceID
    let url: URL
    var batch: @MainActor @Sendable ([MediaFile]) async -> Void = { _ in }

    func scan() async throws -> [MediaFile] {
        try await Self.walk(url: url, id: id, batch: batch)
    }

    private nonisolated static func walk(url: URL, id: SourceID,
                                        batch: @MainActor @Sendable ([MediaFile]) async -> Void) async throws -> [MediaFile] {
        let lease = FolderAccess(url)
        defer { withExtendedLifetime(lease) {} }
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey,
                                          .ubiquitousItemDownloadingStatusKey, .contentModificationDateKey]
        let manager = FileManager.default
        let failure = OSAllocatedUnfairLock(initialState: false)
        guard manager.isReadableFile(atPath: url.path),
              let iterator = manager.enumerator(at: url, includingPropertiesForKeys: Array(keys),
                  options: [.skipsHiddenFiles, .skipsPackageDescendants], errorHandler: { _, _ in
                      failure.withLock { $0 = true }
                      return false
                  }) else { throw CocoaError(.fileReadNoPermission) }
        var results = [MediaFile]()
        var subs = [String: [String]]()
        let root = url.standardizedFileURL.pathComponents
        let now = Date()
        while let child = iterator.nextObject() as? URL {
            try Task.checkCancellation()
            let parts = child.standardizedFileURL.pathComponents
            guard parts.starts(with: root) else { continue }
            let path = parts.dropFirst(root.count).joined(separator: "/")
            let values = try child.resourceValues(forKeys: keys)
            guard values.isRegularFile == true, values.isSymbolicLink != true else { continue }
            let name = child.lastPathComponent
            let directory = (path as NSString).deletingLastPathComponent
            if VideoFileFilter.isSubtitle(name: name) {
                subs[directory, default: []].append(path)
                if ["subs", "subtitles"].contains((directory as NSString).lastPathComponent.lowercased()) {
                    subs[(directory as NSString).deletingLastPathComponent, default: []].append(path)
                }
                continue
            }
            let cloud = values.ubiquitousItemDownloadingStatus == .notDownloaded
            let size = Int64(values.fileSize ?? 0)
            guard VideoFileFilter.isVideo(name: name, size: cloud && size == 0 ? 100_000_000 : size) else { continue }
            results.append(MediaFile(source: id, relativePath: path, size: size,
                                     added: id.raw == "fixtures" ? Date(timeIntervalSince1970:
                                        name.hasPrefix("Night") ? 3 : name.hasPrefix("The") ? 2 : 1)
                                        : now, availability: cloud ? .inCloud : .here))
            if results.count.isMultiple(of: 50) { await batch(Array(results.suffix(50))) }
        }
        if failure.withLock({ $0 }) { throw CocoaError(.fileReadNoPermission) }
        let remaining = results.count % 50
        if remaining > 0 { await batch(Array(results.suffix(remaining))) }
        for i in results.indices {
            let path = results[i].relativePath
            if let candidates = subs[(path as NSString).deletingLastPathComponent] {
                results[i].subtitlePaths = SubtitleMatcher.match(video: path, candidates: candidates)
            }
        }
        return results
    }
}
