import Foundation

/// Local, plain-text sidecars for Photos player items, which have no file URL.
public struct SubtitleCues: Sendable {
    private struct Cue: Sendable {
        let start, end: Double
        let text: String
    }
    private let cues: [Cue]
    public var isEmpty: Bool { cues.isEmpty }

    public init(_ source: String) {
        let lines = source.replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        var parsed: [Cue] = []
        func append(_ from: String, _ to: String, _ value: String) {
            guard let start = Self.seconds(from), let end = Self.seconds(to), end > start else { return }
            let text = value.replacing(#/<[^>]*>|\{\\[^}]*\}/#, with: "")
                .replacingOccurrences(of: "\\N", with: "\n")
                .replacingOccurrences(of: "[br]", with: "\n")
            if !text.isEmpty { parsed.append(Cue(start: start, end: end, text: text)) }
        }
        var index = 0
        while index < lines.count {
            let line = lines[index]
            index += 1
            if line.hasPrefix("Dialogue:") {
                let fields = line.split(separator: ",", maxSplits: 9, omittingEmptySubsequences: false).map(String.init)
                if fields.count == 10 { append(fields[1], fields[2], fields[9]) }
                continue
            }
            let separator = line.contains("-->") ? "-->" : ","
            let parts = line.components(separatedBy: separator)
            guard parts.count == 2, Self.seconds(parts[0]) != nil, Self.seconds(parts[1]) != nil else { continue }
            let start = index
            while index < lines.count && !lines[index].isEmpty { index += 1 }
            append(parts[0], parts[1], lines[start..<index].joined(separator: "\n"))
        }
        cues = parsed.sorted { $0.start < $1.start }
    }

    private static func seconds(_ stamp: String) -> Double? {
        guard let time = stamp.split(whereSeparator: \.isWhitespace).first else { return nil }
        let parts = time.replacingOccurrences(of: ",", with: ".").split(separator: ":")
        guard (2...3).contains(parts.count) else { return nil }
        var total = 0.0
        for part in parts {
            guard let value = Double(part), value.isFinite, value >= 0 else { return nil }
            total = total * 60 + value
        }
        return total.isFinite ? total : nil
    }

    public func text(at position: Double) -> String? {
        var low = 0
        var high = cues.count
        while low < high {
            let mid = low + (high - low) / 2
            if cues[mid].start <= position { low = mid + 1 }
            else { high = mid }
        }
        guard low > 0, position < cues[low - 1].end else { return nil }
        return cues[low - 1].text
    }
}
