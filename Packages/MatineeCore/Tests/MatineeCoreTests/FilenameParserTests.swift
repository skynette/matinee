import Testing
@testable import MatineeCore

private struct NameCase: Sendable {
    let path: String
    let result: ParsedName

    init(_ path: String, _ title: String, _ year: Int? = nil, season: Int? = nil,
         episodes: ClosedRange<Int>? = nil, subtitle: String? = nil) {
        self.path = path
        result = ParsedName(kind: season == nil ? .movie : .episode, title: title,
                            year: year, season: season, episodes: episodes, episodeTitle: subtitle)
    }
}

@Test(arguments: [
    NameCase("Night.Harbor.S01E22.720p.BluRay.x265.10Bit-GRP.mkv", "Night Harbor", season: 1, episodes: 22...22),
    NameCase("Night.Harbor.S01E02.The.Lamp.Pt.2.720p.WEB.x265-GRP.mkv", "Night Harbor", season: 1, episodes: 2...2, subtitle: "The Lamp Pt 2"),
    NameCase("Unit.9.Deep.Files.S03E05.Simple.720p.WEB-DL.x264-GRP.mkv", "Unit 9 Deep Files", season: 3, episodes: 5...5, subtitle: "Simple"),
    NameCase("Harbor_ Legacy of Tides-S2E6-480P.mp4", "Harbor: Legacy of Tides", season: 2, episodes: 6...6),
    NameCase("Night Harbor 1x03.avi", "Night Harbor", season: 1, episodes: 3...3),
    NameCase("Night.Harbor.S01E01E02.mkv", "Night Harbor", season: 1, episodes: 1...2),
    NameCase("Night.Harbor.S01E01-E02.mkv", "Night Harbor", season: 1, episodes: 1...2),
    NameCase("Night Harbor/Season 2/04 - Slack Water.mkv", "Night Harbor", season: 2, episodes: 4...4, subtitle: "Slack Water"),
    NameCase("Night Harbor/Season 2/Episode 5.mkv", "Night Harbor", season: 2, episodes: 5...5),
    NameCase("The.Long.Field.2024.1080p.WEB-DL.x264.mp4", "The Long Field", 2024),
    NameCase("The Long Field (2024) [1080p].mkv", "The Long Field", 2024),
    NameCase("1931.2019.1080p.mkv", "1931", 2019),
    NameCase("2031.mkv", "2031"),
    NameCase("Harbor_ Age of Tides-720P.mkv", "Harbor: Age of Tides"),
    NameCase("holiday clip.mov", "holiday clip"),
    NameCase("GLASS.1972.2025.4K.mkv", "GLASS", 2025),
    NameCase("night.harbor.2024.S03E10.mkv", "Night Harbor", 2024, season: 3, episodes: 10...10)
])
private func readsName(_ item: NameCase) {
    #expect(FilenameParser.parse(relativePath: item.path) == item.result)
}

@Test func equivalentTitles() {
    #expect(FilenameParser.normalise("The Night-Harbor") == FilenameParser.normalise("night harbor"))
    #expect(FilenameParser.normalise("Café Nord") == FilenameParser.normalise("cafe nord"))
    #expect(FilenameParser.normalise("Unit 9") != FilenameParser.normalise("Unit 8"))
}

@Test(arguments: ["", ".mkv", "....mkv", String(repeating: "a", count: 300), "🍋.mkv", "بحر.mkv", "さくら.mov"])
func alwaysHasTitle(_ path: String) {
    #expect(!FilenameParser.parse(relativePath: path).title.isEmpty)
}
