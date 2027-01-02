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
    // Compile once per process, including for large directory scans.
    private static let markers = [
        #"(?i)\bS([0-9]{1,3})E([0-9]{1,4})(?:-?E([0-9]{1,4}))?\b"#,
        #"(?i)\b([0-9]{1,3})x([0-9]{1,4})(?:-?x([0-9]{1,4}))?\b"#
    ].map { pattern in
        do { return try NSRegularExpression(pattern: pattern) }
        catch { preconditionFailure("Invalid episode expression: \(error)") }
    }

    private static let quality = Set("""
    480p 576p 720p 1080p 2160p 4k uhd hdr hdr10 dv bluray brrip bdrip web web-dl webrip hdtv dvdrip x264 x265 h264 h265 hevc avc av1 10bit aac ac3 eac3 ddp dts truehd atmos proper repack remux extended
    """.split(separator: " ").map(String.init))
    private static let edges = CharacterSet(charactersIn: " -–—.[]()_").union(.whitespacesAndNewlines)

    public static func normalise(_ title: String) -> String {
        let words = title.folding(options: [.caseInsensitive, .diacriticInsensitive],
                                  locale: Locale(identifier: "en_US_POSIX"))
            .split { !$0.isLetter && !$0.isNumber }
        if words.isEmpty { return title.trimmingCharacters(in: .whitespacesAndNewlines) }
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
        let range = NSRange(stem.startIndex..., in: stem)
        for regex in markers {
            guard let match = regex.firstMatch(in: stem, range: range),
                  let span = Range(match.range, in: stem) else { continue }
            func number(_ group: Int) -> Int? {
                Range(match.range(at: group), in: stem).flatMap { Int(stem[$0]) }
            }
            guard let s = number(1), let start = number(2) else { continue }
            season = s
            episodes = start...max(start, number(3) ?? start)
            base = String(stem[..<span.lowerBound])
            detail = String(stem[span.upperBound...])
            break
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
        for part in base.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
            guard part.utf8.count == 4, let number = Int(part), (1900...2099).contains(number) else { continue }
            let index = part.startIndex
            guard !base[..<index].trimmingCharacters(in: edges).isEmpty else { continue }
            end = min(end, index)
            year = number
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
