import Foundation
import Testing
@testable import MatineeCore

@Test func seekAcrossSubtitleKeyframe() throws {
    var directory = URL(fileURLWithPath: #filePath)
    for _ in 0..<5 { directory.deleteLastPathComponent() }
    let fixtures = try FileManager.default.contentsOfDirectory(at: directory.appending(path: "Fixtures"),
                                                               includingPropertiesForKeys: nil)
    let episode = try #require(fixtures.first { $0.lastPathComponent.hasPrefix("Night.Harbor.S01E01.") })
    let cue = try #require(try MatroskaCue.skipped(in: episode, subtitle: 0, at: 12))
    #expect(cue.text == "Fixture subtitle two")
    #expect(cue.end == 20)
    #expect(try MatroskaCue.skipped(in: episode, subtitle: 0, at: 4) == nil)
    #expect(try MatroskaCue.skipped(in: episode, subtitle: 1, at: 12) == nil)
    #expect(try MatroskaCue.skipped(in: episode, subtitle: 0, at: 20) == nil)
    let broken = try #require(fixtures.first { $0.lastPathComponent.hasPrefix("Broken.") })
    #expect(try MatroskaCue.skipped(in: broken, subtitle: 0, at: 10) == nil)
}
