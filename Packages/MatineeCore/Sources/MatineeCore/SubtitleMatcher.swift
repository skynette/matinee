import Foundation

public enum SubtitleMatcher {
    public static func match(video: String, candidates: [String]) -> [String] {
        let directory = (video as NSString).deletingLastPathComponent
        let stem = ((video as NSString).lastPathComponent as NSString).deletingPathExtension.lowercased()
        let parsed = FilenameParser.parse(relativePath: video)
        let title = FilenameParser.normalise(parsed.title)
        return candidates.filter { path in
            let parent = (path as NSString).deletingLastPathComponent
            let leaf = (path as NSString).lastPathComponent
            guard VideoFileFilter.isSubtitle(name: leaf), parent == directory ||
                    ((parent as NSString).deletingLastPathComponent == directory &&
                     ["subs", "subtitles"].contains((parent as NSString).lastPathComponent.lowercased())) else { return false }
            let name = (leaf as NSString).deletingPathExtension
            let stripped = name.replacing(#/(?i)[.-](?:[a-z]{2,3}|english|french|spanish|japanese|german)$/#, with: "")
            if name.lowercased() == stem || stripped.lowercased() == stem { return true }
            let other = FilenameParser.parse(relativePath: (directory as NSString).appendingPathComponent(stripped + ".srt"))
            guard parsed.kind == other.kind, title == FilenameParser.normalise(other.title) else { return false }
            if let year = parsed.year, let otherYear = other.year, year != otherYear { return false }
            return parsed.season == other.season && parsed.episodes == other.episodes
        }
    }
}
