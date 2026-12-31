import Foundation
import Testing
@testable import MatineeCore

@Test func thresholds() {
    var history = WatchHistory()
    let id = VideoID(raw: "film")
    let now = Date()
    history.note(id, position: 29, duration: 3600, at: now)
    #expect(history.fraction(id) == 0)
    history.note(id, position: 30, duration: 3600, at: now)
    #expect(history.fraction(id) > 0)
    history.note(id, position: 10, duration: 200, at: now)
    #expect(history.fraction(id) == 0.05)
    history.note(id, position: 190, duration: 200, at: now)
    #expect(history.records[id]?.finished == true)
    #expect(history.startPosition(id) == 0)
    history.note(id, position: 1, duration: 10, at: now)
    #expect(history.startPosition(id) == 0)
    history.note(id, position: 100, duration: 3600, at: now)
    for bad in [0, Double.nan] { history.note(id, position: 30, duration: bad, at: now) }
    #expect(history.startPosition(id) == 97)
}

@Test func episodesAndContinueWatching() throws {
    let files = ["S01E01","S01E02","S01E03","S01E04","S02E01","S00E01"].map { file("Harbor.\($0).mkv") }
    let library = LibraryBuilder.build(files: files)
    let show = try #require(library.titles.first)
    var history = WatchHistory()
    let now = Date()
    #expect(UpNext.action(for: show, history: history) == .play(files[0].id))
    for i in 0...1 { history.note(files[i].id, position: 60, duration: 300, at: now.addingTimeInterval(Double(i))) }
    #expect(UpNext.continueWatching(library, history: history).map(\.video) == [files[1].id])
    for i in 0...2 { history.markWatched(files[i].id, at: now) }
    #expect(UpNext.action(for: show, history: history) == .play(files[3].id))
    history.markWatched(files[3].id, at: now)
    #expect(UpNext.action(for: show, history: history) == .play(files[4].id))
    #expect(UpNext.next(after: files[4].id, in: show) == nil)
    history.markWatched(files[4].id, at: now)
    #expect(UpNext.action(for: show, history: history) == .again(files[0].id))
    #expect(UpNext.continueWatching(library, history: history).isEmpty)
}

@Test func persistence() async throws {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    var history = WatchHistory()
    history.note(.init(raw: "test"), position: 60, duration: 300, at: Date())
    try await JSONStore(directory: dir).save("progress.json", history)
    let store = JSONStore(directory: dir)
    #expect(await store.load("progress.json", default: WatchHistory()) == history)
    try Data("bad".utf8).write(to: dir.appending(path: "progress.json"))
    #expect(await store.load("progress.json", default: WatchHistory()) == WatchHistory())
    #expect(FileManager.default.fileExists(atPath: dir.appending(path: "progress.json.corrupt").path))
    try FileManager.default.removeItem(at: dir)
}

@Test func homeRows() {
    #expect(HomeFeed.make(library: Library(), history: WatchHistory()).rows.isEmpty)
    for count in 3...4 {
        var library = LibraryBuilder.build(files: (1...count).map { file("Field \($0).mkv") })
        for i in library.titles.indices { library.titles[i].genres = ["Drama"] }
        let feed = HomeFeed.make(library: library, history: WatchHistory())
        #expect(feed.rows.count == (count == 3 ? 2 : 3))
        #expect(feed.hero == library.titles.first)
    }
}
