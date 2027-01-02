public struct AppSettings: Codable, Sendable, Equatable {
    public var autoPlayNext = true
    public var subtitleLanguage = ""
    public var audioLanguage = ""
    public var subtitleScale: Float = 1
    public init() {}
}

public struct SourceSummary: Identifiable, Sendable, Equatable {
    public enum State: Sendable { case available, missing, denied, limited, scanning, empty, noMatches, providerLocation, partial }
    public var id: SourceID
    public var name: String
    public var count: Int
    public var state: State
    public init(id: SourceID, name: String, count: Int, state: State) {
        self.id = id
        self.name = name
        self.count = count
        self.state = state
    }
}

public enum Notice: Sendable, Equatable {
    case scanIssue(String, SourceSummary.State)
    case unavailable(SourceID, String), empty(String), photosOff, duplicate, message(String)
}

public enum KeyCheck: Sendable, Equatable { case valid, badKey, offline }
