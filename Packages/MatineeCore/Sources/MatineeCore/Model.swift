import Foundation

public struct SourceID: Hashable, Codable, Sendable {
    public var raw: String
    public init(raw: String) { self.raw = raw }
}
public struct VideoID: Hashable, Codable, Sendable {
    public var raw: String
    public init(raw: String) { self.raw = raw }
}
public struct TitleID: Hashable, Codable, Sendable {
    public var raw: String
    public init(raw: String) { self.raw = raw }
}

public struct MediaFile: Codable, Sendable, Equatable, Identifiable {
    public enum Origin: String, Codable, Sendable { case folder, photos }
    public enum Availability: String, Codable, Sendable { case here, inCloud, sourceMissing }
    public var id: VideoID { VideoID(raw: "\(source.raw)/\(relativePath)") }
    public var source: SourceID
    public var origin: Origin
    public var relativePath: String
    public var size: Int64
    public var added: Date
    public var duration: Double?
    public var availability: Availability
    public var subtitlePaths: [String]

    public init(source: SourceID, origin: Origin = .folder, relativePath: String,
                size: Int64, added: Date, duration: Double? = nil,
                availability: Availability = .here, subtitlePaths: [String] = []) {
        self.source = source
        self.origin = origin
        self.relativePath = relativePath
        self.size = size
        self.added = added
        self.duration = duration
        self.availability = availability
        self.subtitlePaths = subtitlePaths
    }
}

public struct EpisodeInfo: Sendable, Equatable, Codable {
    public var title: String?
    public var overview: String?
    public var still: URL?
    public init(title: String? = nil, overview: String? = nil, still: URL? = nil) {
        self.title = title
        self.overview = overview
        self.still = still
    }
}

public struct TitleInfo: Sendable, Equatable, Codable {
    public var overview: String?
    public var genres: [String]
    public var poster: URL?
    public var backdrop: URL?
    public var seasons: [Int: [Int: EpisodeInfo]]
    public init(overview: String? = nil, genres: [String] = [], poster: URL? = nil,
                backdrop: URL? = nil, seasons: [Int: [Int: EpisodeInfo]] = [:]) {
        self.overview = overview
        self.genres = genres
        self.poster = poster
        self.backdrop = backdrop
        self.seasons = seasons
    }
}

public struct Episode: Identifiable, Sendable, Equatable {
    public var id: VideoID { file.id }
    public var file: MediaFile
    public var season: Int
    public var numbers: ClosedRange<Int>
    public var title: String?
    public var overview: String?
    public var still: URL?
    public var code: String { "S\(season) E\(numbers.lowerBound)" + (numbers.count > 1 ? "–\(numbers.upperBound)" : "") }
}

public struct Season: Identifiable, Sendable, Equatable {
    public var id: Int { number }
    public var number: Int
    public var episodes: [Episode]
    public var label: String { number == 0 ? "Specials" : "Season \(number)" }
}

public struct Title: Identifiable, Sendable, Equatable {
    public enum Content: Sendable, Equatable { case movie(MediaFile), show([Season]), clip(MediaFile) }
    public var id: TitleID
    public var name: String
    public var year: Int?
    public var content: Content
    public var overview: String?
    public var genres: [String]
    public var poster: URL?
    public var backdrop: URL?
    public var added: Date

    public var episodes: [Episode] {
        if case .show(let seasons) = content { return seasons.flatMap(\.episodes) }
        return []
    }
    public var files: [MediaFile] {
        switch content {
        case .show: episodes.map(\.file)
        case .movie(let file), .clip(let file): [file]
        }
    }
}

public struct Library: Sendable, Equatable {
    public var titles: [Title]
    public init(titles: [Title] = []) { self.titles = titles }
    public func title(_ id: TitleID) -> Title? { titles.first { $0.id == id } }
    public func locate(_ id: VideoID) -> (Title, Episode?)? {
        for title in titles {
            switch title.content {
            case .show(let seasons):
                for season in seasons {
                    if let match = season.episodes.first(where: { $0.id == id }) { return (title, match) }
                }
            case .movie(let file), .clip(let file):
                if file.id == id { return (title, nil) }
            }
        }
        return nil
    }
}
