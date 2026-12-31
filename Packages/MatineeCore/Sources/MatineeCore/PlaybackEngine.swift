import Foundation

public struct PlaybackTrack: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let language: String?
    public init(id: String, name: String, language: String? = nil) {
        self.id = id
        self.name = name
        self.language = language
    }
}

public enum PlaybackState: Sendable, Equatable {
    case idle, opening, buffering, playing, paused, ended, failed(PlaybackFailure)
}

public enum PlaybackFailure: Error, Sendable, Equatable { case missing, unreadable, notDownloaded }

public struct PlaybackSnapshot: Sendable, Equatable {
    public var state: PlaybackState
    public var position: Double
    public var duration: Double
    public var rate: Float = 1
    public var audio: [PlaybackTrack] = []
    public var selectedAudio: String?
    public var subtitles: [PlaybackTrack] = []
    public var selectedSubtitle: String?
    public var canPictureInPicture = false
    public var inPictureInPicture = false
    public var portrait = false
    public init(state: PlaybackState = .idle, position: Double = 0, duration: Double = 0) {
        self.state = state
        self.position = position
        self.duration = duration
    }
}

@MainActor public protocol PlaybackEngine: AnyObject {
    var snapshot: PlaybackSnapshot { get }
    var onChange: (@MainActor (PlaybackSnapshot) -> Void)? { get set }
    func load(startAt: Double, autoplay: Bool)
    func play()
    func pause()
    func seek(to: Double)
    func setRate(_ value: Float)
    func selectAudio(_ id: String)
    func selectSubtitle(_ id: String?)
    func addSubtitle(_ url: URL)
    func setFill(_ fill: Bool)
    func setVolume(_ value: Double)
    func setSubtitleScale(_ value: Float)
    func startPictureInPicture()
    func close()
}
