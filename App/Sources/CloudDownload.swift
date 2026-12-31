import Foundation
import MatineeCore

@MainActor private final class DownloadProgress {
    let query = NSMetadataQuery()

    init(_ url: URL) {
        query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope,
                              NSMetadataQueryAccessibleUbiquitousExternalDocumentsScope]
        query.predicate = NSPredicate(format: "%K == %@", NSMetadataItemURLKey, url as NSURL)
        query.start()
    }

    func fraction() -> Double {
        guard query.resultCount > 0,
              let item = query.result(at: 0) as? NSMetadataItem,
              let value = item.value(forAttribute: NSMetadataUbiquitousItemPercentDownloadedKey) as? NSNumber
        else { return 0 }
        return value.doubleValue / 100
    }

    func stop() { query.stop() }
}

enum CloudDownload {
    static func prepare(_ file: MediaFile, at url: URL,
                        progress: @escaping @MainActor @Sendable (Double) -> Void) async throws {
        let manager = FileManager.default
        if file.availability == .inCloud {
            do {
                try manager.startDownloadingUbiquitousItem(at: url)
                let monitor = await DownloadProgress(url)
                defer { Task { @MainActor in monitor.stop() } }
                var url = url
                let start = ContinuousClock.now
                while true {
                    try Task.checkCancellation()
                    url.removeAllCachedResourceValues()
                    let values = try url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey,
                                                                    .ubiquitousItemDownloadingErrorKey])
                    if values.ubiquitousItemDownloadingStatus != .notDownloaded { break }
                    if values.ubiquitousItemDownloadingError != nil || start.duration(to: .now) > .seconds(600) {
                        throw PlaybackFailure.notDownloaded
                    }
                    await progress(monitor.fraction())
                    try await Task.sleep(for: .milliseconds(400))
                }
            } catch is CancellationError { throw CancellationError() }
            catch { throw PlaybackFailure.notDownloaded }
        }
        guard manager.fileExists(atPath: url.path) else { throw PlaybackFailure.missing }
    }
}
