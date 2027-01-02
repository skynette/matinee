import MatineeCore
import Testing

@Test func playbackShowsWholeElapsedSeconds() {
    #expect(PlaybackTime.elapsedSeconds(milliseconds: -1_000) == 0)
    #expect(PlaybackTime.elapsedSeconds(milliseconds: 2_999) == 2)
    #expect(PlaybackTime.elapsedSeconds(milliseconds: 3_000) == 3)
}
