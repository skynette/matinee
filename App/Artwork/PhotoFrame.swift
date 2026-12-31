@preconcurrency import AVFoundation
@preconcurrency import Photos
import UIKit
import os

/// One request per visible clip. Prefer a local time-based frame and avoid
/// downloading the full video just to populate a library card.
actor PhotoFrame {
    // PhotoKit delivers an AVAsset on its own queue. The callback transfers
    // this immutable pair once. Only the frame actor ever reads the video.
    private struct FrameInput: @unchecked Sendable {
        let video: AVAsset?
        let asset: PHAsset
    }

    private var pending: CheckedContinuation<CGImage?, Never>?
    private var request: PHImageRequestID?
    private var worker: Task<Void, Never>?
    private var deadline: Task<Void, Never>?

    func capture(_ identifier: String, width: Int) async -> CGImage? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil).firstObject,
              !Task.isCancelled else { return nil }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                pending = continuation
                deadline = Task {
                    do { try await Task.sleep(for: .seconds(15)) } catch { return }
                    finish(nil)
                }
                let options = PHVideoRequestOptions()
                options.isNetworkAccessAllowed = false
                request = PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { @Sendable video, _, _ in
                    let input = FrameInput(video: video, asset: asset)
                    Task { await self.extract(input, width: width) }
                }
            }
        } onCancel: { Task { await self.finish(nil) } }
    }

    private func extract(_ input: FrameInput, width: Int) {
        guard pending != nil else { return }
        let asset = input.asset
        if let video = input.video {
            worker = Task {
                let generator = AVAssetImageGenerator(asset: video)
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: width, height: width)
                for position in [0.3, 0.5] {
                    guard !Task.isCancelled else { return }
                    let time = CMTime(seconds: asset.duration * position, preferredTimescale: 600)
                    do {
                        let (frame, _) = try await generator.image(at: time)
                        if !ArtworkPipeline.isBlack(frame) { finish(frame); return }
                    } catch {
                        Logger().debug("Using Photos preview for unavailable frame")
                        break
                    }
                }
                poster(asset, width: width)
            }
        } else { poster(asset, width: width) }
    }

    private func poster(_ asset: PHAsset, width: Int) {
        guard pending != nil else { return }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        request = PHImageManager.default().requestImage(for: asset,
            targetSize: CGSize(width: width, height: width), contentMode: .aspectFit,
            options: options) { @Sendable image, _ in
                let result = image?.cgImage
                Task { await self.finish(result) }
            }
    }

    private func finish(_ result: CGImage?) {
        guard let pending else { return }
        self.pending = nil
        deadline?.cancel()
        worker?.cancel()
        if let request, result == nil { PHImageManager.default().cancelImageRequest(request) }
        pending.resume(returning: result)
    }
}
