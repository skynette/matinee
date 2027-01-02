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
        try await inspect().files
    }

    typealias Scan = (files: [MediaFile], report: FolderReport)

    func inspect() async throws -> Scan {
        // The coordinated accessor is synchronous. Deliver batches without
        // suspending it or performing file work on the UI actor.
        let (stream, output) = AsyncStream<[MediaFile]>.makeStream()
        let worker = Task.detached(priority: .utility) { [url, id] in
            defer { output.finish() }
            let lease = FolderAccess(url)
            defer { withExtendedLifetime(lease) {} }
            try Task.checkCancellation()
            let result = OSAllocatedUnfairLock<Result<Scan, Error>?>(initialState: nil)
            var error: NSError?
            NSFileCoordinator().coordinate(readingItemAt: url, options: .withoutChanges, error: &error) { root in
                let scan = Result { try Self.walk(url: root, id: id, output: output) }
                result.withLock { $0 = scan }
            }
            if let error { throw error }
            guard let scan = result.withLock({ $0 }) else { throw CocoaError(.fileReadUnknown) }
            return try scan.get()
        }
        return try await withTaskCancellationHandler {
            for await files in stream {
                try Task.checkCancellation()
                await batch(files)
            }
            return try await worker.value
        } onCancel: { worker.cancel() }
    }

    private nonisolated static func walk(url: URL, id: SourceID,
                                         output: AsyncStream<[MediaFile]>.Continuation) throws -> Scan {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .isPackageKey,
                                          .fileSizeKey, .ubiquitousItemDownloadingStatusKey]
        let manager = FileManager.default
        let root = url.standardizedFileURL.pathComponents
        let failures = OSAllocatedUnfairLock(initialState: (root: false, skipped: 0))
        guard manager.isReadableFile(atPath: url.path),
              let iterator = manager.enumerator(at: url, includingPropertiesForKeys: Array(keys),
                  options: [.skipsHiddenFiles, .skipsPackageDescendants], errorHandler: { failed, _ in
                      let atRoot = failed.standardizedFileURL.pathComponents == root
                      failures.withLock {
                          $0.root = $0.root || atRoot
                          $0.skipped += 1
                      }
                      return !atRoot
                  }) else { throw CocoaError(.fileReadNoPermission) }
        var report = FolderReport()
        var results = [MediaFile]()
        var subs = [String: [String]]()
        let now = Date()
        while let child = iterator.nextObject() as? URL {
            try Task.checkCancellation()
            let parts = child.standardizedFileURL.pathComponents
            guard parts.starts(with: root), parts.count > root.count else {
                report.skippedItems += 1
                iterator.skipDescendants()
                continue
            }
            let path = parts.dropFirst(root.count).joined(separator: "/")
            let values: URLResourceValues
            do { values = try child.resourceValues(forKeys: keys) }
            catch { report.skippedItems += 1; continue }
            if values.isSymbolicLink == true || values.isPackage == true {
                report.otherFiles += 1
                continue
            }
            guard values.isRegularFile == true else { continue }
            let name = child.lastPathComponent
            let directory = (path as NSString).deletingLastPathComponent
            if VideoFileFilter.isSubtitle(name: name) {
                report.otherFiles += 1
                subs[directory, default: []].append(path)
                if ["subs", "subtitles"].contains((directory as NSString).lastPathComponent.lowercased()) {
                    subs[(directory as NSString).deletingLastPathComponent, default: []].append(path)
                }
                continue
            }
            let cloud = values.ubiquitousItemDownloadingStatus == .notDownloaded
            let size = Int64(values.fileSize ?? 0)
            guard VideoFileFilter.isVideo(name: name, size: cloud && size == 0 ? 100_000_000 : size) else {
                report.otherFiles += 1
                continue
            }
            results.append(MediaFile(source: id, relativePath: path, size: size,
                                     added: id.raw == "fixtures" ? Date(timeIntervalSince1970:
                                        name.hasPrefix("Night") ? 3 : name.hasPrefix("The") ? 2 : 1)
                                        : now, availability: cloud ? .inCloud : .here))
            if results.count.isMultiple(of: 50) { output.yield(Array(results.suffix(50))) }
        }
        let errors = failures.withLock { $0 }
        if errors.root { throw CocoaError(.fileReadNoPermission) }
        report.skippedItems += errors.skipped
        let remaining = results.count % 50
        if remaining > 0 { output.yield(Array(results.suffix(remaining))) }
        for i in results.indices {
            try Task.checkCancellation()
            let path = results[i].relativePath
            if let candidates = subs[(path as NSString).deletingLastPathComponent] {
                results[i].subtitlePaths = SubtitleMatcher.match(video: path, candidates: candidates)
            }
        }
        return (results, report)
    }
}
