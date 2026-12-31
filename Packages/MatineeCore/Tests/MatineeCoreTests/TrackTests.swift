import Foundation
import Testing
@testable import MatineeCore

@Test func trackLabelsAndLanguageSelection() {
    let locale = Locale(identifier: "en_US")
    func track(_ language: String?, _ description: String?, _ name: String, _ number: Int = 1) -> PlaybackTrack {
        PlaybackTrack.media(id: "id", language: language, description: description, name: name,
                            kind: .subtitle, number: number, locale: locale)
    }
    let english = track("und", "English (SDH)", "Unknown language")
    #expect(english.name == "English (SDH)")
    #expect(english.matches(language: "en", locale: locale))
    #expect(!english.matches(language: "es", locale: locale))
    #expect(track("und", nil, "English").name == "English")
    #expect(track("eng", nil, "Track 1").name == "English")
    #expect(track("EN-us", nil, "Text").name == "English")
    #expect(track("jpn", nil, "Track 2").matches(language: "ja", locale: locale))
    #expect(track("und", nil, "Unknown language", 2).name == "Subtitle track 2")
    #expect(track(nil, nil, "Track 3 - [Undetermined]", 3).name == "Subtitle track 3")
    #expect(track("und", "French", "Track 2").name == "French")
    #expect(!track(nil, nil, "Commentary for scene ten").matches(language: "en", locale: locale))
    #expect(!track(nil, nil, "Main").matches(language: "", locale: locale))
    #expect(PlaybackTrack.media(id: "7", language: nil, description: nil, name: "",
                                kind: .audio, number: 1, locale: locale).name == "Audio track 1")
}

@Test func knownLanguageWithGeneratedTrackName() {
    let track = PlaybackTrack.media(id: "T", language: "eng", description: nil, name: "Track 1 - [English]",
                                    kind: .subtitle, number: 1, locale: Locale(identifier: "en"))
    #expect(track.name == "English")
    #expect(PlaybackTrack(id: "j", name: "Japanese", language: "ja-JP").matches(language: "jpn"))
    #expect(!PlaybackTrack(id: "a", name: "French").matches(language: "en"))
}
