import Foundation

public struct WatchRecord: Codable, Sendable, Equatable {
    public var video: VideoID
    public var position: Double
    public var duration: Double
    public var updated: Date
    public var finished: Bool
}

public struct WatchHistory: Codable, Sendable, Equatable {
    public private(set) var records: [VideoID: WatchRecord] = [:]
    public init() {}

    public mutating func note(_ id: VideoID, position: Double, duration: Double, at: Date, reachedEnd: Bool = false) {
        guard duration.isFinite, duration > 0, position.isFinite else { return }
        let finished = reachedEnd || position >= duration * 0.95
        guard finished || position >= min(30, duration * 0.05) else {
            records[id] = nil
            return
        }
        records[id] = WatchRecord(video: id, position: min(duration, max(0, position)), duration: duration,
                                  updated: at, finished: finished)
    }

    public mutating func markWatched(_ id: VideoID, at: Date) {
        let length = records[id]?.duration ?? 1
        note(id, position: length, duration: length, at: at)
    }

    public mutating func markUnwatched(_ id: VideoID) { records[id] = nil }

    public func fraction(_ id: VideoID) -> Double {
        guard let record = records[id], record.duration > 0 else { return 0 }
        return record.finished ? 1 : min(1, max(0, record.position / record.duration))
    }

    public func startPosition(_ id: VideoID) -> Double {
        guard let record = records[id], !record.finished else { return 0 }
        return max(0, record.position - 3)
    }
}

public enum PlayAction: Equatable, Sendable {
    case play(VideoID), resume(VideoID), again(VideoID)
    public var video: VideoID {
        switch self {
        case .play(let id), .resume(let id), .again(let id): id
        }
    }
}

public struct ContinueItem: Identifiable, Sendable, Equatable {
    public var id: TitleID { title.id }
    public var title: Title
    public var episode: Episode?
    public var video: VideoID
    public var fraction: Double
    public var secondsLeft: Double?
}

public enum UpNext {
    private static func sequence(_ title: Title) -> [MediaFile] {
        if case .show(let seasons) = title.content, seasons.contains(where: { $0.number != 0 }) {
            return seasons.filter { $0.number != 0 }.flatMap { $0.episodes.map(\.file) }
        }
        return title.files
    }

    public static func action(for title: Title, history: WatchHistory) -> PlayAction? {
        let files = sequence(title)
        guard let first = files.first else { return nil }
        let started = files.compactMap { history.records[$0.id] }.filter { !$0.finished }
        if let latest = started.max(by: { $0.updated < $1.updated }) { return .resume(latest.video) }
        if let last = files.lastIndex(where: { history.records[$0.id]?.finished == true }) {
            return last + 1 < files.count ? .play(files[last + 1].id) : .again(first.id)
        }
        return .play(first.id)
    }

    public static func next(after id: VideoID, in title: Title) -> Episode? {
        let episodes = title.episodes
        guard let i = episodes.firstIndex(where: { $0.id == id }), i + 1 < episodes.count else { return nil }
        let next = episodes[i + 1]
        return next.season == 0 && episodes[i].season != 0 ? nil : next
    }

    public static func continueWatching(_ library: Library, history: WatchHistory, limit: Int = 20) -> [ContinueItem] {
        var items: [(Date, ContinueItem)] = []
        for title in library.titles {
            if case .clip = title.content { continue }
            guard let date = sequence(title).compactMap({ history.records[$0.id]?.updated }).max(),
                  let action = action(for: title, history: history) else { continue }
            if case .again = action { continue }
            let id = action.video
            let episode = title.episodes.first { $0.id == id }
            let seconds = history.records[id].map { $0.duration - $0.position } ?? episode?.file.duration
            items.append((date, ContinueItem(title: title, episode: episode, video: id,
                                             fraction: history.fraction(id), secondsLeft: seconds)))
        }
        return items.sorted { $0.0 > $1.0 }.prefix(max(0, min(20, limit))).map(\.1)
    }
}
