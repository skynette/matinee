@preconcurrency import Photos
import AVFoundation
import MatineeCore

@MainActor final class PhotosSource: NSObject, VideoSource, PHPhotoLibraryChangeObserver {
    let id = SavedSource.photos.id
    var changed: (() -> Void)?
    private var observing = false
    var status: PHAuthorizationStatus { PHPhotoLibrary.authorizationStatus(for: .readWrite) }
    private var request: PHImageRequestID?

    func scan() async throws -> [MediaFile] {
        guard status == .authorized || status == .limited else { throw CocoaError(.fileReadNoPermission) }
        if !observing {
            PHPhotoLibrary.shared().register(self)
            observing = true
        }
        return await Self.videos()
    }

    private nonisolated static func videos() async -> [MediaFile] {
        let assets = PHAsset.fetchAssets(with: .video, options: nil)
        return (0..<assets.count).map { i in
            let asset = assets.object(at: i)
            return MediaFile(source: SavedSource.photos.id, origin: .photos, relativePath: asset.localIdentifier,
                             size: 0, added: asset.creationDate ?? .distantPast, duration: asset.duration)
        }
    }

    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor [weak self] in self?.changed?() }
    }

    func stop() {
        if observing { PHPhotoLibrary.shared().unregisterChangeObserver(self) }
        observing = false
    }

    func playerItem(_ identifier: String, progress: @escaping @MainActor @Sendable (Double) -> Void) async throws -> AVPlayerItem {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil).firstObject else {
            throw PlaybackFailure.missing
        }
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.progressHandler = { @Sendable value, _, _, _ in Task { @MainActor in progress(value) } }
        defer { request = nil }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                request = PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { @Sendable item, _ in
                    if let item { continuation.resume(returning: item) }
                    else { continuation.resume(throwing: PlaybackFailure.notDownloaded) }
                }
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                if let id = self?.request { PHImageManager.default().cancelImageRequest(id) }
            }
        }
    }
}
