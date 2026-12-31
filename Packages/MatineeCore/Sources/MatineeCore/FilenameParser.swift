import Foundation

public struct ParsedName: Equatable, Sendable, Codable {
    public enum Kind: String, Sendable, Codable { case movie, episode }
    public var kind: Kind
    public var title: String
    public var year: Int?
    public var season: Int?
    public var episodes: ClosedRange<Int>?
    public var episodeTitle: String?
}

public enum FilenameParser {
    private static let quality = Set("""
    480p 576p 720p 1080p 2160p 4k uhd hdr hdr10 dv bluray brrip bdrip web web-dl webrip hdtv dvdrip x264 x265 h264 h265 hevc avc av1 10bit aac ac3 eac3 ddp dts truehd atmos proper repack remux extended
    """.split(separator: " ").map(String.init))
    private static let edges = CharacterSet(charactersIn: " -–—.[]()_").union(.whitespacesAndNewlines)

    public static func normalise(_ title: String) -> String {
        let words = title.folding(options: [.caseInsensitive, .diacriticInsensitive],
                                  locale: Locale(identifier: "en_US_POSIX"))
            .split { !$0.isLetter && !$0.isNumber }
        return words.dropFirst(words.first == "the" && words.count > 1 ? 1 : 0).joined(separator: " ")
    }

    private static func clean(_ name: String) -> String {
        name.replacingOccurrences(of: "_ ", with: ": ")
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: ".", with: " ")
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    public static func parse(relativePath: String) -> ParsedName {
        let path = relativePath.split(separator: "/").map(String.init)
        let file = path.last ?? ""
        let raw = (file as NSString).deletingPathExtension
        let stem = clean(raw)
        let styled = raw.contains(".") || raw.contains("_")
        func display(_ value: String) -> String {
            let text = value.trimmingCharacters(in: edges)
            if styled, text.contains(" "), text == text.lowercased() || text == text.uppercased() {
                return text.capitalized
            }
            return text
        }
        var base = stem
        var season: Int?
        var episodes: ClosedRange<Int>?
        var detail: String?
        let markers = [
            #/(?i)\bS([0-9]{1,3})E([0-9]{1,4})(?:-?E([0-9]{1,4}))?\b/#,
            #/(?i)\b([0-9]{1,3})x([0-9]{1,4})(?:-?x([0-9]{1,4}))?\b/#
        ]
        for regex in markers {
            if let match = stem.firstMatch(of: regex),
               let s = Int(match.1), let start = Int(match.2) {
                season = s
                episodes = start...max(start, match.3.flatMap { Int($0) } ?? start)
                base = String(stem[..<match.range.lowerBound])
                detail = String(stem[match.range.upperBound...])
                break
            }
        }
        if season == nil, path.count >= 3,
           let folder = clean(path[path.count - 2]).wholeMatch(of: #/(?i)Season ([0-9]{1,3})/#),
           let episode = stem.prefixMatch(of: #/(?i)(?:Episode )?([0-9]{1,4})\b/#),
           let number = Int(episode.1) {
            base = clean(path[path.count - 3])
            season = Int(folder.1)
            episodes = number...number
            detail = String(stem[episode.range.upperBound...])
        }
        func beforeQuality(_ text: String) -> String {
            for part in text.split(omittingEmptySubsequences: true, whereSeparator: { !$0.isLetter && !$0.isNumber }) {
                if quality.contains(part.lowercased()) { return String(text[..<part.startIndex]) }
            }
            return text
        }
        base = beforeQuality(base)
        var year: Int?
        var end = base.endIndex
        for match in base.matches(of: #/\b(?:19|20)[0-9]{2}\b/#) {
            let index = match.range.lowerBound
            guard !base[..<index].trimmingCharacters(in: edges).isEmpty else { continue }
            end = min(end, index)
            year = Int(match.0)
        }
        let title = display(String(base[..<end]))
        let subtitle = detail.map { display(beforeQuality($0)) } ?? ""
        if title.isEmpty {
            let fallback = display(stem)
            return ParsedName(kind: .movie, title: fallback.isEmpty ? "Untitled" : fallback)
        }
        return ParsedName(kind: season == nil ? .movie : .episode, title: title, year: year,
                          season: season, episodes: episodes, episodeTitle: subtitle.isEmpty ? nil : subtitle)
    }
}
