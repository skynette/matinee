import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import MatineeCore

private actor FakeHTTP: HTTPFetching {
    var requests = [URLRequest]()
    var codes: [Int]
    var inFlight = 0
    var peak = 0
    init(_ codes: [Int] = []) { self.codes = codes }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        let code = codes.isEmpty ? 200 : codes.removeFirst()
        inFlight += 1
        defer { inFlight -= 1 }
        peak = max(inFlight, peak)
        try await Task.sleep(for: .milliseconds(5))
        let url = try #require(request.url)
        let file = url.path.contains("/search/") ? "search" : "details"
        let data = try Data(contentsOf: #require(Bundle.module.url(forResource: file, withExtension: "json")))
        return (data, try #require(HTTPURLResponse(url: url, statusCode: code, httpVersion: nil,
                                                 headerFields: ["Retry-After":"1"])))
    }
}

@Test func authAndMatch() async throws {
    let http = FakeHTTP()
    let client = TMDBClient(key: "eyJ.fixture", http: http)
    let info = try await client.movie(title: "Field", year: 2024)
    #expect(info?.genres == ["Drama"])
    let requests = await http.requests
    #expect(requests.last?.url?.path == "/3/movie/4")
    #expect(requests.allSatisfy {
        $0.value(forHTTPHeaderField: "Authorization") == "Bearer eyJ.fixture" &&
        $0.url?.absoluteString.contains("eyJ") == false
    })
    #expect(try await client.movie(title: "Fields", year: 2024) == nil)
    #expect(try await client.movie(title: "Field", year: 2020) == nil)
    try await TMDBClient(key: "fixture", http: http).check()
    #expect(await http.requests.last?.url?.query == "api_key=fixture")
}

@Test func retryAndReject() async throws {
    let http = FakeHTTP([429, 200, 401])
    let client = TMDBClient(key: "fixture", http: http)
    let start = ContinuousClock.now
    try await client.check()
    #expect(start.duration(to: .now) >= .seconds(1))
    #expect(await http.requests.count == 2)
    await #expect(throws: TMDBError.badKey) { try await client.check() }
    await #expect(throws: TMDBError.badKey) { try await client.check() }
    #expect(await http.requests.count == 3)
}

@Test func lookupLimitAndPrivacy() async throws {
    let files = (1...30).map { file("Harbor.\($0).1080p.mkv") } + [file("Private.mov", photo: true)]
    let http = FakeHTTP()
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let store = TitleInfoStore(store: JSONStore(directory: dir))
    for await _ in await store.info(for: LibraryBuilder.build(files: files).titles,
                                    using: TMDBClient(key: "fixture", http: http)) {}
    let requests = await http.requests
    #expect(requests.count == 30)
    #expect(await http.peak <= 4)
    #expect(requests.allSatisfy { request in
        let value = request.url?.absoluteString ?? ""
        return !value.contains("mkv") && !value.contains("1080p") && !value.contains("Private")
    })
    try FileManager.default.removeItem(at: dir)
}

@Test func cacheDates() async throws {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let http = FakeHTTP()
    let client = TMDBClient(key: "fixture", http: http)
    let titles = LibraryBuilder.build(files: [file("Field.2024.mp4"), file("Lake.mkv")]).titles
    for (days, count) in [(0,3), (2,3), (4,4), (29,5), (31,7)] {
        let store = TitleInfoStore(store: JSONStore(directory: dir), now: { Date(timeIntervalSince1970: Double(days * 86400)) })
        var hits = 0
        for await _ in await store.info(for: titles, using: client) { hits += 1 }
        #expect(hits == 1)
        #expect(await http.requests.count == count)
    }
    try FileManager.default.removeItem(at: dir)
}
