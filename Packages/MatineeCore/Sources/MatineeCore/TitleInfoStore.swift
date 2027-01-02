import Foundation

public actor TitleInfoStore {
    private struct Entry: Codable, Sendable {
        let date: Date
        let value: TitleInfo?
    }
    private let store: JSONStore
    private let now: @Sendable () -> Date
    public private(set) var badKey = false
    public private(set) var cacheWriteFailed = false

    public init(store: JSONStore, now: @escaping @Sendable () -> Date = { Date() }) {
        self.store = store
        self.now = now
    }

    public func info(for titles: [Title], using client: TMDBClient?) -> AsyncStream<(TitleID, TitleInfo)> {
        let (stream, output) = AsyncStream<(TitleID, TitleInfo)>.makeStream()
        let task = Task { await populate(titles, client: client, output: output) }
        output.onTermination = { _ in task.cancel() }
        return stream
    }

    private func populate(_ titles: [Title], client: TMDBClient?,
                          output: AsyncStream<(TitleID, TitleInfo)>.Continuation) async {
        defer { output.finish() }
        badKey = false
        var cache = await store.load("titles.json", default: [TitleID: Entry]())
        let date = now()
        var pending: [Title] = []
        for title in titles {
            if case .clip = title.content { continue }
            if let entry = cache[title.id], date.timeIntervalSince(entry.date) < (entry.value == nil ? 3 : 30) * 86400 {
                if let value = entry.value { output.yield((title.id, value)) }
            } else { pending.append(title) }
        }
        guard let client, !pending.isEmpty else { return }
        var changed = false
        await withTaskGroup(of: (TitleID, Result<TitleInfo?, Error>).self) { group in
            var queue = pending.makeIterator()
            func schedule(_ title: Title) {
                group.addTask {
                    do {
                        let value: TitleInfo?
                        switch title.content {
                        case .show(let seasons):
                            value = try await client.show(title: title.name, year: title.year, seasons: Set(seasons.map(\.number)))
                        case .movie:
                            value = try await client.movie(title: title.name, year: title.year)
                        case .clip: value = nil
                        }
                        return (title.id, .success(value))
                    } catch { return (title.id, .failure(error)) }
                }
            }
            for _ in 0..<4 { if let title = queue.next() { schedule(title) } }
            while let (id, result) = await group.next() {
                guard !Task.isCancelled else { group.cancelAll(); return }
                switch result {
                case .success(let info):
                    cache[id] = Entry(date: date, value: info)
                    changed = true
                    if let info { output.yield((id, info)) }
                case .failure(TMDBError.badKey):
                    badKey = true
                    group.cancelAll()
                    return
                case .failure:
                    // Transient errors are not misses. Keep any prior artwork while offline.
                    if let previous = cache[id]?.value { output.yield((id, previous)) }
                }
                if let next = queue.next() { schedule(next) }
            }
        }
        if changed && !Task.isCancelled {
            do {
                try await store.save("titles.json", cache)
                cacheWriteFailed = false
            } catch { cacheWriteFailed = true }
        }
    }
}
