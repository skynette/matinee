import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public protocol HTTPFetching: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

public enum TMDBError: Error, Equatable { case badKey, offline, unexpected(Int) }

private actor Requests {
    let key: String
    let http: any HTTPFetching
    var rejected = false
    var active = 0
    var waiting = [CheckedContinuation<Void, Never>]()

    init(key: String, http: any HTTPFetching) {
        self.key = key
        self.http = http
    }

    func fetch(_ path: String, query: [URLQueryItem]) async throws -> Data {
        if active == 4 {
            await withCheckedContinuation { waiting.append($0) }
        } else {
            active += 1
        }
        defer {
            if waiting.isEmpty { active -= 1 } else { waiting.removeFirst().resume() }
        }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.themoviedb.org"
        components.path = "/3/" + path
        let bearer = key.hasPrefix("eyJ")
        let items = bearer ? query : query + [URLQueryItem(name: "api_key", value: key)]
        if !items.isEmpty { components.queryItems = items }
        guard let url = components.url else { throw TMDBError.unexpected(0) }
        var request = URLRequest(url: url)
        if bearer { request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization") }
        for attempt in 0...1 {
            try Task.checkCancellation()
            guard !rejected else { throw TMDBError.badKey }
            let result: (Data, HTTPURLResponse)
            do { result = try await http.data(for: request) }
            catch { throw TMDBError.offline }
            let (data, response) = result
            switch response.statusCode {
            case 200..<300: return data
            case 401:
                rejected = true
                throw TMDBError.badKey
            case 429 where attempt == 0:
                let delay = Int(response.value(forHTTPHeaderField: "Retry-After") ?? "") ?? 1
                try await Task.sleep(for: .seconds(max(0, delay)))
            default: throw TMDBError.unexpected(response.statusCode)
            }
        }
        throw TMDBError.unexpected(429)
    }
}

public struct TMDBClient: Sendable {
    private let requests: Requests
    public init(key: String, http: any HTTPFetching) { requests = Requests(key: key, http: http) }

    public func check() async throws { _ = try await requests.fetch("configuration", query: []) }

    public func movie(title: String, year: Int?) async throws -> TitleInfo? {
        try await lookup("movie", title, year, [])
    }

    public func show(title: String, year: Int?, seasons: Set<Int>) async throws -> TitleInfo? {
        try await lookup("tv", title, year, seasons)
    }

    private struct Response: Decodable {
        struct Result: Decodable {
            let id: Int
            let title, name, releaseDate, firstAirDate: String?
            let popularity: Double?
        }
        struct Genre: Decodable { let name: String }
        struct Entry: Decodable {
            let episodeNumber: Int
            let name, overview, stillPath: String?
        }
        let results: [Result]?
        let genres: [Genre]?
        let overview, posterPath, backdropPath: String?
        let episodes: [Entry]?
    }

    private func get(_ path: String, _ query: [URLQueryItem] = []) async throws -> Response {
        let data = try await requests.fetch(path, query: query)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(Response.self, from: data)
    }

    private func lookup(_ kind: String, _ title: String, _ year: Int?, _ seasons: Set<Int>) async throws -> TitleInfo? {
        var query = [URLQueryItem(name: "query", value: title)]
        if let year {
            query.append(URLQueryItem(name: kind == "tv" ? "first_air_date_year" : "year", value: String(year)))
        }
        let search = try await get("search/" + kind, query)
        let normal = FilenameParser.normalise(title)
        let matches = (search.results ?? []).filter { item in
            guard FilenameParser.normalise(item.title ?? item.name ?? "") == normal else { return false }
            guard let year else { return true }
            guard let date = item.releaseDate ?? item.firstAirDate, let value = Int(date.prefix(4)) else { return false }
            return abs(value - year) <= 1
        }
        guard let best = matches.max(by: { ($0.popularity ?? 0) < ($1.popularity ?? 0) }) else { return nil }
        let path = "\(kind)/\(best.id)"
        let details = try await get(path)
        func image(_ path: String?, width: Int) -> URL? {
            path.flatMap { URL(string: "https://image.tmdb.org/t/p/w\(width)" + $0) }
        }
        var result = TitleInfo(overview: details.overview, genres: details.genres?.map(\.name) ?? [],
                               poster: image(details.posterPath, width: 500),
                               backdrop: image(details.backdropPath, width: 1280))
        for season in seasons.sorted() {
            let part = try await get("\(path)/season/\(season)")
            for entry in part.episodes ?? [] {
                result.seasons[season, default: [:]][entry.episodeNumber] =
                    EpisodeInfo(title: entry.name, overview: entry.overview, still: image(entry.stillPath, width: 300))
            }
        }
        return result
    }
}
