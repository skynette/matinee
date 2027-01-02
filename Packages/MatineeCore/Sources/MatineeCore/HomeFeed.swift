public enum HomeFilter: Sendable { case all, shows, movies }

public enum HomeRow: Sendable, Equatable, Identifiable {
    case continueWatching([ContinueItem]), recentlyAdded([Title]), shows([Title])
    case movies([Title]), genre(String, [Title]), clips([Title])

    public var id: String {
        switch self {
        case .continueWatching: "Continue Watching"
        case .recentlyAdded: "Recently added"
        case .shows: "Shows"
        case .movies: "Movies"
        case .genre(let name, _): name
        case .clips: "Your videos"
        }
    }

    public var titles: [Title] {
        switch self {
        case .continueWatching(let items): items.map(\.title)
        case .recentlyAdded(let titles), .shows(let titles), .movies(let titles),
             .genre(_, let titles), .clips(let titles): titles
        }
    }
}

public struct HomeFeed: Sendable, Equatable {
    public var hero: Title?
    public var rows: [HomeRow]

    public static func make(library: Library, history: WatchHistory, filter: HomeFilter = .all) -> HomeFeed {
        var shows = [Title](), movies = [Title](), clips = [Title](), recent = [Title]()
        var genres: [String: [Title]] = [:]
        for title in library.titles.sorted(by: { $0.added > $1.added }) {
            switch title.content {
            case .movie where filter != .shows: movies.append(title)
            case .show where filter != .movies: shows.append(title)
            case .clip where filter == .all:
                clips.append(title)
                continue
            default: continue
            }
            recent.append(title)
            for genre in title.genres { genres[genre, default: []].append(title) }
        }
        var rows = [HomeRow]()
        let watching = UpNext.continueWatching(Library(titles: recent), history: history)
        if !watching.isEmpty { rows.append(.continueWatching(watching)) }
        if !recent.isEmpty { rows.append(.recentlyAdded(Array(recent.prefix(20)))) }
        if !shows.isEmpty { rows.append(.shows(shows)) }
        if !movies.isEmpty { rows.append(.movies(movies)) }
        for key in genres.keys.sorted() {
            if let titles = genres[key], titles.count >= 4 { rows.append(.genre(key, titles)) }
        }
        if !clips.isEmpty { rows.append(.clips(clips)) }
        return HomeFeed(hero: watching.first?.title ?? recent.first, rows: rows)
    }
}
