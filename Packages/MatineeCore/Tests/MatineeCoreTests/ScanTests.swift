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
