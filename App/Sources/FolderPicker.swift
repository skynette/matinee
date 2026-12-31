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

/// The SwiftUI sheet owns the controller, including swipe-to-dismiss.
/// No global presenter, pending continuation or guessed animation duration.
struct DocumentPicker: UIViewControllerRepresentable {
    enum Kind { case folder, subtitle }
    let kind: Kind
    let complete: @MainActor (URL?) -> Void

    @MainActor final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private var completion: (@MainActor (URL?) -> Void)?
        init(_ action: @escaping @MainActor (URL?) -> Void) { completion = action }

        private func finish(_ url: URL?) {
            let action = completion
            completion = nil
            action?(url)
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            finish(urls.first)
        }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { finish(nil) }
    }

    func makeCoordinator() -> Coordinator { Coordinator(complete) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let types: [UTType]
        switch kind {
        case .folder: types = [.folder]
        case .subtitle:
            types = VideoFileFilter.subtitleExtensions.compactMap { UTType(filenameExtension: $0) }
        }
        // Keep folders in place. Imported captions must outlive the picker's access grant.
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: kind == .subtitle)
        picker.delegate = context.coordinator
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-picker-fixtures") {
            picker.directoryURL = URL.documentsDirectory.appending(path: "Fixtures", directoryHint: .isDirectory)
        }
        #endif
        return picker
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}
}
