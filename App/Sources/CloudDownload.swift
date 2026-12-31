import Foundation
import MatineeCore

enum CloudDownload {
    static func prepare(_ file: MediaFile, at url: URL,
                        progress: @escaping @MainActor @Sendable (Double) -> Void) async throws {
        let manager = FileManager.default
        if file.availability == .inCloud {
            do {
                try manager.startDownloadingUbiquitousItem(at: url)
                let start = ContinuousClock.now
                while true {
                    try Task.checkCancellation()
                    let values = try url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey,
                                                                    .ubiquitousItemDownloadingErrorKey])
                    if values.ubiquitousItemDownloadingStatus != .notDownloaded { break }
                    if values.ubiquitousItemDownloadingError != nil || start.duration(to: .now) > .seconds(600) {
                        throw PlaybackFailure.notDownloaded
                    }
                    let item = NSMetadataItem(url: url)
                    let percent = item?.value(forAttribute: NSMetadataUbiquitousItemPercentDownloadedKey) as? Double
                    await progress((percent ?? 0) / 100)
                    try await Task.sleep(for: .milliseconds(400))
                }
            } catch is CancellationError { throw CancellationError() }
            catch { throw PlaybackFailure.notDownloaded }
        }
        guard manager.fileExists(atPath: url.path) else { throw PlaybackFailure.missing }
    }
}
