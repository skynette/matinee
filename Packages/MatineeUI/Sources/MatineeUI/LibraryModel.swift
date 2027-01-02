import MatineeCore
import SwiftUI

@MainActor @Observable
public final class LibraryModel {
    public var library: Library
    public var history: WatchHistory
    public var settings = AppSettings()
    public var sources: [SourceSummary] = []
    public var isScanning = false
    public var notice: Notice?
    public var hasKey = false
    public var keyCheck: KeyCheck?
    public var playing: PlayRequest?
    public var playbackNotice: String?
    public var download: Double?
    public var artworkRevision = 0
    public init(library: Library = Library(), history: WatchHistory = WatchHistory()) {
        self.library = library
        self.history = history
    }
}

@MainActor
public struct LibraryActions {
    public var progress: (VideoID, Double, Double, Bool) -> Void = { _, _, _, _ in }
    public var addFolder: () -> Void = {}
    public var usePhotos: () -> Void = {}
    public var choosePhotos: () -> Void = {}
    public var rescan: () async -> Void = {}
    public var removeSource: (SourceID) -> Void = { _ in }
    public var reconnect: (SourceID) -> Void = { _ in }
    public var play: (VideoID, Bool) -> Void = { _, _ in }
    public var markWatched: (VideoID) -> Void = { _ in }
    public var markUnwatched: (VideoID) -> Void = { _ in }
    public var checkTMDBKey: (String) async -> KeyCheck = { _ in .offline }
    public var saveSettings: (AppSettings) -> Void = { _ in }
    public var removeKey: () -> Void = {}
    public var clearImages: () -> Void = {}
    public var openSettings: () -> Void = {}
    public init() {}
}
