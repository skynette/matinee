import Foundation
import MatineeCore

struct SavedSource: Codable, Identifiable, Sendable {
    let id: SourceID
    var name: String
    var bookmark: Data?
    static let photos = SavedSource(id: SourceID(raw: "photos"), name: "Photos")
    var isPhotos: Bool { id == Self.photos.id }
    var fixture: Bool { id.raw == "fixtures" }

    private static func displayName(_ url: URL) -> String {
        let localized = try? url.resourceValues(forKeys: [.localizedNameKey]).localizedName
        return FolderReport.displayName(raw: url.lastPathComponent, localized: localized)
    }

    static func picked(_ url: URL, reconnect: SourceID?) async throws -> Self {
        let lease = FolderAccess(url)
        return Self(id: reconnect ?? SourceID(raw: UUID().uuidString),
                    name: displayName(url), bookmark: try lease.bookmark())
    }

    func resolve() async throws -> (Self, URL) {
        var renewed = self
        guard let bookmark else { throw CocoaError(.fileNoSuchFile) }
        var stale = false
        let url = try URL(resolvingBookmarkData: bookmark, options: [.withoutUI],
                          relativeTo: nil, bookmarkDataIsStale: &stale)
        let scope = FolderAccess(url)
        defer { withExtendedLifetime(scope) {} }
        renewed.name = Self.displayName(url)
        if stale { renewed.bookmark = try scope.bookmark() }
        return (renewed, url)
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
