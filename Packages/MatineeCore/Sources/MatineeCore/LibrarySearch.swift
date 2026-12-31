import Foundation

public enum LibrarySearch {
    public static func find(_ query: String, in library: Library) -> [Title] {
        let needle = FilenameParser.normalise(query)
        let found = library.titles.compactMap { title -> (Int, String, Title)? in
            let key = FilenameParser.normalise(title.name)
            if needle.isEmpty || key.hasPrefix(needle) { return (0, key, title) }
            if key.contains(needle) || title.episodes.contains(where: {
                FilenameParser.normalise($0.title ?? "").contains(needle)
            }) { return (1, key, title) }
            return nil
        }
        return found.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.map(\.2)
    }
}
