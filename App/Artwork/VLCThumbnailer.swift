import CoreGraphics
import Foundation
import VLCKit

@MainActor final class VLCThumbnailer: NSObject, VLCMediaThumbnailerDelegate {
    private var active: VLCMediaThumbnailer?
    private var waiting: CheckedContinuation<CGImage?, Never>?
    private var deadline: Task<Void, Never>?

    func frame(url: URL, position: Float, width: Int) async -> CGImage? {
        guard let media = VLCMedia(url: url), !Task.isCancelled else { return nil }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                waiting = continuation
                let request = VLCMediaThumbnailer(media: media, andDelegate: self)
                active = request
                request.snapshotPosition = position
                request.thumbnailWidth = CGFloat(width)
                request.thumbnailHeight = CGFloat(width) * 9 / 16
                request.fetchThumbnail()
                deadline = Task { [weak self] in
                    do { try await Task.sleep(for: .seconds(15)) } catch { return }
                    self?.finish(nil)
                }
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.finish(nil) }
        }
    }

    nonisolated func mediaThumbnailerDidTimeOut(_ mediaThumbnailer: VLCMediaThumbnailer) {
        Task { @MainActor [weak self] in self?.finish(nil) }
    }

    nonisolated func mediaThumbnailer(_ mediaThumbnailer: VLCMediaThumbnailer, didFinishThumbnail thumbnail: CGImage) {
        Task { @MainActor [weak self] in self?.finish(thumbnail) }
    }

    private func finish(_ image: CGImage?) {
        deadline?.cancel()
        active?.delegate = nil
        if image == nil { active?.cancel() }
        active = nil
        waiting?.resume(returning: image)
        waiting = nil
    }
}
