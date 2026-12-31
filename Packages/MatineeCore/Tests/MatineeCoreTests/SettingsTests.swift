import Testing
@testable import MatineeCore

@Test func defaultPlaybackSettings() {
    let settings = AppSettings()
    #expect(settings.autoPlayNext)
    #expect(settings.subtitleLanguage.isEmpty)
    #expect(settings.audioLanguage.isEmpty)
    #expect(settings.subtitleScale == 1)
}
