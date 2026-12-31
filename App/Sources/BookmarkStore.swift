import Foundation
import MatineeCore

struct SavedSource: Codable, Identifiable, Sendable {
    let id: SourceID
    var name: String
    var bookmark: Data?
    static let photos = SavedSource(id: SourceID(raw: "photos"), name: "Photos")
    var isPhotos: Bool { id == Self.photos.id }
    var fixture: Bool { id.raw == "fixtures" }

    mutating func resolve() throws -> URL {
        guard let bookmark else { throw CocoaError(.fileNoSuchFile) }
        var stale = false
        let url = try URL(resolvingBookmarkData: bookmark, options: [.withoutUI],
                          relativeTo: nil, bookmarkDataIsStale: &stale)
        if stale {
            let scope = FolderAccess(url)
            self.bookmark = try scope.bookmark()
        }
        return url
    }
}

/// Retain one lease on the picked folder for the lifetime of each operation.
final class FolderAccess: Sendable {
    let url: URL
    private let scoped: Bool
    init(_ url: URL) {
        self.url = url
        scoped = url.startAccessingSecurityScopedResource()
    }
    func bookmark() throws -> Data {
        try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
    }
    deinit { if scoped { url.stopAccessingSecurityScopedResource() } }
}
