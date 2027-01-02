import Foundation

public enum LibraryBuilder {
    private struct Item {
        let file: MediaFile
        let name: ParsedName
        var id: TitleID {
            if file.origin == .photos { return TitleID(raw: "clip:" + file.id.raw) }
            let prefix = name.kind == .movie ? "movie:" : "show:"
            return TitleID(raw: prefix + FilenameParser.normalise(name.title) + (name.year.map { ":\($0)" } ?? ""))
        }
    }

    public static func build(files: [MediaFile], info: [TitleID: TitleInfo] = [:]) -> Library {
        let items = files.map { file in
            let name = file.origin == .photos
                ? ParsedName(kind: .movie, title: file.added.formatted(date: .abbreviated, time: .omitted))
                : FilenameParser.parse(relativePath: file.relativePath)
            return Item(file: file, name: name)
        }
        let groups = Dictionary(grouping: items, by: \.id)
        let titles = groups.compactMap { id, group -> Title? in
            guard let first = group.first else { return nil }
            let details = info[id] ?? TitleInfo()
            let content: Title.Content
            if first.file.origin == .photos {
                content = .clip(first.file)
            } else if first.name.kind == .movie {
                content = .movie(largest(group) ?? first.file)
            } else {
                let seasons = Dictionary(grouping: group) { $0.name.season ?? 0 }
                let sorted = seasons.keys.sorted { ($0 == 0 ? Int.max : $0) < ($1 == 0 ? Int.max : $1) }
                content = .show(sorted.map { number in
                    let copies = Dictionary(grouping: seasons[number] ?? []) { $0.name.episodes ?? 0...0 }
                    let episodes = copies.compactMap { range, items -> Episode? in
                        guard let file = largest(items) else { return nil }
                        let metadata = details.seasons[number]?[range.lowerBound]
                        return Episode(file: file, season: number, numbers: range,
                                       title: metadata?.title ?? items.first?.name.episodeTitle,
                                       overview: metadata?.overview, still: metadata?.still)
                    }.sorted { $0.numbers.lowerBound < $1.numbers.lowerBound }
                    return Season(number: number, episodes: episodes)
                })
            }
            return Title(id: id, name: first.name.title, year: first.name.year, content: content,
                         overview: details.overview, genres: details.genres, poster: details.poster,
                         backdrop: details.backdrop, added: group.map(\.file.added).max() ?? first.file.added)
        }
        return Library(titles: titles.sorted { $0.added == $1.added ? $0.id.raw < $1.id.raw : $0.added > $1.added })
    }

    private static func largest(_ items: [Item]) -> MediaFile? {
        items.max {
            $0.file.size == $1.file.size ? $0.file.id.raw > $1.file.id.raw : $0.file.size < $1.file.size
        }?.file
    }
}
