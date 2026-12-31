import Testing
@testable import MatineeCore

@Test func textTracksForPhotos() {
    let cues = SubtitleCues("""
    1
    00:00:02,000 --> 00:00:04,050
    <i>Across</i>
    the bay

    2
    00:00:04,050 --> 00:00:06,300
    At dawn
    """)
    #expect(cues.text(at: 1.999) == nil)
    #expect(cues.text(at: 2) == "Across\nthe bay")
    #expect(cues.text(at: 4.05) == "At dawn")
    #expect(cues.text(at: 6.3) == nil)
    #expect(SubtitleCues("WEBVTT\r\n\r\n01:04.020 --> 01:10.000 align:center\r\nReady").text(at: 65) == "Ready")
    #expect(SubtitleCues("Dialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,{\\i1}Port, now\\NGo").text(at: 1) == "Port, now\nGo")
    #expect(SubtitleCues("00:00:01.00,00:00:03.00\nOne[br]Two").text(at: 2) == "One\nTwo")
    #expect(SubtitleCues("unreadable text").isEmpty)
    #expect(SubtitleCues("00:00:01,100 --> 00:00:01,000\nInvalid").isEmpty)
}
