import Foundation
import Testing
@testable import MatineeCore

func file(_ name: String, size: Int64 = 1_000_000, date: Double = 1, photo: Bool = false) -> MediaFile {
    MediaFile(source: SourceID(raw: photo ? "photos" : "disk"), origin: photo ? .photos : .folder,
              relativePath: name, size: size, added: Date(timeIntervalSince1970: date))
}

@Test func buildsLibrary() throws {
    let files = [
        file("Night.Harbor.S01E02.mkv", date: 3), file("night harbor 1x01.avi", size: 400_000_000),
        file("The Night Harbor S02E01.mkv"), file("Night Harbor S00E01.mkv"),
        file("Night.Harbor.S01E01.mkv", size: 1_200_000_000),
        file("Night.Harbor.S01E01.mov", photo: true),
        file("Field.1990.mkv"), file("Field.2024.mkv"), file("Field.1990.mp4", size: 100_000),
        file("Night.Harbor.1990.S01E01.mp4"), file("Night.Harbor.2020.S01E01.mp4")
    ]
    let library = LibraryBuilder.build(files: files, info: [:])
    #expect(library.titles.count == 6)
    let title = try #require(library.title(.init(raw: "show:night harbor")))
    #expect(title.added == files[0].added)
    guard case .show(let seasons) = title.content else { Issue.record("Expected series"); return }
    #expect(seasons.map(\.number) == [1, 2, 0])
    #expect(seasons[0].episodes.map(\.numbers.lowerBound) == [1, 2])
    #expect(seasons[0].episodes.first?.file == files[4])
    #expect(library.locate(files[6].id)?.0.name == "Field")
    #expect(library.locate(files[8].id) == nil)
    guard case .clip = library.locate(files[5].id)?.0.content else { Issue.record("Expected clip"); return }
}

@Test func buildsFiveThousandFiles() {
    let files = (1...5000).map { file("Harbor.\($0 / 50).S01E\($0 % 50).720p.mkv") }
    let time = ContinuousClock().measure {
        let library = LibraryBuilder.build(files: files, info: [:])
        #expect(library.titles.count == 101)
    }
    #expect(time < .seconds(1))
}

@Test func subtitles() {
    let a = ["A.en.srt", "A-English.srt", "Subs/A.srt", "Subtitles/A.ass", "A-eng.vtt"]
    #expect(SubtitleMatcher.match(video: "A.mkv", candidates: a + ["Other/A.srt", "B.srt", "A.txt"]) == a)
    let b = ["Night Harbor S1E6.srt", "Night.Harbor.S01E07.srt", "Else/Night Harbor S1E6.srt"]
    #expect(SubtitleMatcher.match(video: "Night.Harbor.S01E06.720p.mkv", candidates: b) == [b[0]])
    #expect(SubtitleMatcher.match(video: "A/Field.2020.mkv", candidates: [
        "A/Field.2021.srt", "A/Field.en.srt", "A/Subs/Field.2020.ssa"
    ]) == ["A/Field.en.srt", "A/Subs/Field.2020.ssa"])
}

@Test func filtering() {
    #expect(VideoFileFilter.isVideo(name: "Movie.MKV", size: 500_000))
    #expect(!VideoFileFilter.isVideo(name: ".movie.mkv", size: 500_000))
    #expect(!VideoFileFilter.isVideo(name: "movie.mkv", size: 10_000))
    #expect(!VideoFileFilter.isVideo(name: "movie.sample.mkv", size: 40_000_000))
    #expect(VideoFileFilter.isVideo(name: "Sample Size.2020.mkv", size: 900_000_000))
    #expect(VideoFileFilter.isVideo(name: "Resampled.mkv", size: 60_000))
}

@Test func symbolOnlyTitlesStayDistinct() {
    let films = [file("🌙.mov"), file("☀️.mkv"), file("🌙.mp4", size: 80_000)]
    let library = LibraryBuilder.build(files: films)
    #expect(library.titles.count == 2)
    #expect(library.locate(films[0].id)?.0.name == "🌙")
    #expect(library.locate(films[1].id)?.0.name == "☀️")
}
