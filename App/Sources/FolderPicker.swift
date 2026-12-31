import UIKit
import UniformTypeIdentifiers

@MainActor final class FolderPicker: NSObject, UIDocumentPickerDelegate {
    private var pending: CheckedContinuation<URL?, Never>?

    static var presenter: UIViewController? {
        var current = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController
        while let next = current?.presentedViewController { current = next }
        return current
    }

    func pick(subtitle: Bool = false) async -> URL? {
        guard pending == nil else { return nil }
        if subtitle {
            do { try await Task.sleep(for: .milliseconds(450)) } catch { return nil }
        }
        guard let presenter = Self.presenter else { return nil }
        let types = ["srt", "vtt", "ass", "ssa", "sub"].compactMap { UTType(filenameExtension: $0) }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: subtitle ? types : [.folder],
                                                    asCopy: subtitle)
        picker.delegate = self
        return await withCheckedContinuation { result in
            pending = result
            presenter.present(picker, animated: true)
        }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        finish(urls.first)
    }
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { finish(nil) }
    private func finish(_ url: URL?) {
        pending?.resume(returning: url)
        pending = nil
    }
}
