import MatineeCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

@MainActor @Observable final class FolderPicker {
    struct Request: Identifiable {
        let id = UUID()
        let reconnect: SourceID?
    }

    var request: Request?

    func open(reconnecting id: SourceID? = nil) {
        guard request == nil else { return }
        request = Request(reconnect: id)
    }

    static var presenter: UIViewController? {
        var current = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController
        while let next = current?.presentedViewController { current = next }
        return current
    }
}

/// Attach a presenter to the requesting screen only for the duration of a pick.
/// The picker dismisses itself. A SwiftUI sheet binding can be reset before the
/// picker delegate hands back the URL, so only delegate events finish a request.
struct DocumentPicker: UIViewControllerRepresentable {
    enum Kind { case folder, subtitle }
    let kind: Kind
    let complete: @MainActor (URL?) -> Void

    final class Presenter: UIViewController, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
        var picker: UIDocumentPickerViewController?
        var completion: (@MainActor (URL?) -> Void)?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let picker else { return }
            self.picker = nil
            picker.delegate = self
            picker.presentationController?.delegate = self
            present(picker, animated: true)
        }

        private func finish(_ url: URL?) {
            let action = completion
            completion = nil
            action?(url)
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            finish(urls.first)
        }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { finish(nil) }
        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) { finish(nil) }
    }

    func makeUIViewController(context: Context) -> Presenter {
        let types: [UTType]
        switch kind {
        case .folder: types = [.folder]
        case .subtitle:
            types = VideoFileFilter.subtitleExtensions.compactMap { UTType(filenameExtension: $0) }
        }
        // Keep folders in place. Copy the selected sidecar into our sandbox.
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: kind == .subtitle)
        #if DEBUG
        if kind == .subtitle && ProcessInfo.processInfo.arguments.contains("-picker-fixtures") {
            picker.directoryURL = URL.documentsDirectory.appending(path: "Fixtures", directoryHint: .isDirectory)
        }
        #endif
        let presenter = Presenter()
        presenter.picker = picker
        presenter.completion = complete
        return presenter
    }

    func updateUIViewController(_ controller: Presenter, context: Context) {}
}
