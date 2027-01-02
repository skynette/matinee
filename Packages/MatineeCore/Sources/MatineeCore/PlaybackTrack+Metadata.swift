import Foundation

extension PlaybackTrack {
    public enum Kind: String { case audio = "Audio", subtitle = "Subtitle" }

    // The container's language, track title and player-generated label are
    // independent. In particular "und" can coexist with an informative title.
    public static func media(id: String, language: String?, description: String?, name: String,
                             kind: Kind, number: Int, locale: Locale = .current) -> Self {
        let code = language.flatMap(languageCode)
        let label = code.flatMap { locale.localizedString(forLanguageCode: $0) }
        let title = [description, name].compactMap { value -> String? in
            guard let value else { return nil }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            let words = trimmed.lowercased().split { !$0.isLetter && !$0.isNumber }
            let placeholders = ["unknown", "language", "und", "undetermined", "undefined",
                                "track", "audio", "subtitle", "subtitles", "text", "none"]
            guard words.contains(where: { !placeholders.contains(String($0)) && Int($0) == nil }) else { return nil }
            return trimmed
        }.first
        let display: String
        if let label, let code, label.lowercased() != code {
            // Retain useful qualifiers such as SDH or commentary.
            if let title, title == description, title.localizedCaseInsensitiveContains(label) { display = title }
            else if let title, description != nil, title == description { display = "\(label) · \(title)" }
            else { display = label }
        } else {
            display = title ?? "\(kind.rawValue) track \(number)"
        }
        return Self(id: id, name: display, language: code)
    }

    private static func languageCode(_ value: String) -> String? {
        let raw = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let code = Locale.Language(identifier: raw).languageCode?.identifier.lowercased(),
              (2...3).contains(code.count), code.allSatisfy(\.isLetter),
              !["und", "zxx", "mul", "mis"].contains(code) else { return nil }
        return code
    }

    public func matches(language preference: String, locale: Locale = .current) -> Bool {
        guard !preference.isEmpty else { return false }
        if name.caseInsensitiveCompare(preference) == .orderedSame { return true }
        guard let code = Self.languageCode(preference) else { return false }
        if let language, let actual = Self.languageCode(language) { return actual == code }
        // A two-letter code is not a substring search. "en" occurs in "French".
        let words = name.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
        return [locale, Locale(identifier: "en")].contains { locale in
            guard let label = locale.localizedString(forLanguageCode: code) else { return false }
            return words.contains(label.lowercased())
        }
    }
}
