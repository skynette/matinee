import Testing
@testable import MatineeCore

@Test func rescan() {
    var old = file("Harbor.mkv", date: 1)
    old.duration = 500
    let new = file("Harbor.mkv", size: 900_000, date: 50)
    let removed = file("Gone.mp4")
    var other = file("Park.mov")
    other.source = SourceID(raw: "card")
    let diff = ScanDiff.merge(old: [old, removed, other], new: [new], unavailable: [other.source])
    #expect(diff.count == 2)
    #expect(diff.first { $0.id == old.id }?.added == old.added)
    #expect(diff.first { $0.id == old.id }?.duration == 500)
    #expect(diff.first { $0.id == old.id }?.size == new.size)
    #expect(!diff.contains { $0.id == removed.id })
    #expect(diff.first { $0.id == other.id }?.availability == .sourceMissing)
    #expect(ScanDiff.merge(old: diff, new: [other], unavailable: []) == [other])
}

@Test func folderFeedbackReflectsWhatWasRead() {
    #expect(FolderReport.displayName(raw: "File Provider Storage", localized: "On My iPhone") == "On My iPhone")
    #expect(FolderReport.displayName(raw: "File Provider Storage", localized: nil) == "Files location")
    #expect(FolderReport.displayName(raw: "Films", localized: nil) == "Films")
    var report = FolderReport()
    #expect(report.state(videos: 0, provider: false) == .empty)
    #expect(report.state(videos: 0, provider: true) == .providerLocation)
    report.otherFiles = 3
    #expect(report.state(videos: 0, provider: false) == .noMatches)
    #expect(report.state(videos: 1, provider: true) == .available)
    report.skippedItems = 1
    #expect(report.state(videos: 1, provider: false) == .partial)
    #expect(report.state(videos: 0, provider: true) == .partial)
}

@Test func pickerAndScannerAgreeOnSubtitleTypes() {
    #expect(Set(VideoFileFilter.subtitleExtensions) == ["srt","vtt","ass","ssa","sub"])
    for ext in VideoFileFilter.subtitleExtensions {
        #expect(VideoFileFilter.isSubtitle(name: "Caption.\(ext.uppercased())"))
    }
    #expect(!VideoFileFilter.isSubtitle(name: "Clip.mkv"))
}

@Test func scanFeedbackOnHome() {
    #expect(SourceSummary.State.empty.folderNotice("Films") == .empty("Films"))
    #expect(SourceSummary.State.available.folderNotice("Films") == nil)
    #expect(SourceSummary.State.providerLocation.folderNotice("Files location") == .scanIssue("Files location", .providerLocation))
    #expect(SourceSummary.State.partial.folderNotice("Shows") == .scanIssue("Shows", .partial))
}
