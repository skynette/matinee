import XCTest

final class PlaybackTests: XCTestCase {
    @MainActor private func launch(voiceOver: Bool = false, largeCaptions: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-fixtures", "-fresh"]
        if voiceOver { app.launchArguments.append("-voice-over") }
        if largeCaptions { app.launchArguments.append("-large-captions") }
        app.launch()
        XCTAssertTrue(app.staticTexts["hero.title"].waitForExistence(timeout: 20))
        return app
    }

    @MainActor private func start(_ app: XCUIApplication) {
        app.buttons["Play"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 12))
    }

    @MainActor private func showControls(_ app: XCUIApplication) {
        if !app.buttons["Close"].exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.33)).tap()
        }
    }

    @MainActor private func seek(_ app: XCUIApplication, seconds: CGFloat) {
        showControls(app)
        let bar = app.descendants(matching: .any)["scrubber"]
        XCTAssertTrue(bar.waitForExistence(timeout: 4))
        bar.coordinate(withNormalizedOffset: CGVector(dx: seconds / 30, dy: 0.5)).tap()
    }

    @MainActor func testTrackSelection() {
        let app = launch(voiceOver: true)
        start(app)
        showControls(app)
        app.buttons["Pause"].tap()
        app.buttons["Audio & subtitles"].tap()
        let japanese = app.buttons["Japanese"]
        XCTAssertTrue(japanese.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(identifier: "English").count, 2)
        japanese.tap()
        XCTAssertTrue(japanese.isSelected)
        let subtitles = app.buttons.matching(identifier: "English").element(boundBy: 1)
        subtitles.tap()
        XCTAssertTrue(subtitles.isSelected)
        attachScreenshot("fixture-tracks")
        app.buttons["Done"].tap()
        seek(app, seconds: 12)
        app.buttons["player.play"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5))
        sleep(2)
        attachScreenshot("fixture-subtitle-two")
        showControls(app)
        app.buttons["Pause"].tap()
        app.buttons["Audio & subtitles"].tap()
        XCTAssertTrue(japanese.waitForExistence(timeout: 5))
        XCTAssertTrue(japanese.isSelected)
        XCTAssertTrue(subtitles.isSelected)
        app.buttons["Done"].tap()
        seek(app, seconds: 8)
        app.buttons["player.play"].tap()
        sleep(5)
        attachScreenshot("fixture-subtitle-through-cue")
    }

    @MainActor func testNextEpisode() {
        let app = launch(voiceOver: true)
        start(app)
        seek(app, seconds: 25)
        XCTAssertTrue(app.buttons["Watch credits"].waitForExistence(timeout: 12))
        attachScreenshot("fixture-next")
        XCTAssertTrue(app.buttons["Watch credits"].waitForNonExistence(timeout: 12))
        sleep(2)
        showControls(app)
        let next = app.staticTexts["player.title"]
        XCTAssertTrue(next.waitForExistence(timeout: 6))
        XCTAssertTrue(next.label.contains("S1 E2"), next.label)
        XCTAssertTrue(app.buttons["Pause"].exists)
        attachScreenshot("fixture-episode-two")
    }

    @MainActor func testExternalSubtitle() {
        let app = launch(voiceOver: true)
        app.buttons["Movies"].tap()
        start(app)
        showControls(app)
        app.buttons["Audio & subtitles"].tap()
        XCTAssertTrue(app.buttons["English"].waitForExistence(timeout: 6))
        let english = app.buttons["English"]
        english.tap()
        let selection = expectation(for: NSPredicate(format: "selected == true"), evaluatedWith: english)
        wait(for: [selection], timeout: 5)
        XCTAssertTrue(english.isSelected)
        attachScreenshot("external-subtitle")
    }

    @MainActor func testBrokenReel() {
        let app = launch()
        app.tabBars.buttons["Search"].tap()
        XCTAssertTrue(app.buttons["search.Broken Reel"].waitForExistence(timeout: 8))
        app.buttons["search.Broken Reel"].tap()
        XCTAssertTrue(app.buttons["details.play"].waitForExistence(timeout: 8))
        app.buttons["details.play"].tap()
        XCTAssertTrue(app.staticTexts["Matinee can't play this file."].waitForExistence(timeout: 12))
        attachScreenshot("broken")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.staticTexts["details.title"].waitForExistence(timeout: 6))
    }

    @MainActor func testResumeAfterTermination() {
        let app = launch(voiceOver: true)
        start(app)
        seek(app, seconds: 12)
        sleep(6)
        showControls(app)
        let time = app.staticTexts["elapsed"]
        let previous = Int(time.label.suffix(2)) ?? 0
        XCTAssertGreaterThanOrEqual(previous, 12)
        app.terminate()
        app.launchArguments = ["-fixtures", "-voice-over"]
        app.launch()
        let card = app.buttons["continue.Night Harbor"]
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        attachScreenshot("resume")
        card.tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 12))
        sleep(1)
        showControls(app)
        XCTAssertTrue(time.waitForExistence(timeout: 5))
        let resumed = Int(time.label.suffix(2)) ?? 0
        XCTAssertGreaterThan(resumed, 0)
        XCTAssertLessThanOrEqual(abs(resumed - previous), 9)
    }
}

extension PlaybackTests {
    @MainActor func testPlaybackClockAtOneAndAHalfSpeed() throws {
        let app = launch(voiceOver: true)
        app.buttons["Movies"].tap()
        start(app)
        app.buttons["Speed"].tap()
        app.buttons["rate.1.5"].tap()
        let clock = app.staticTexts["elapsed"]
        XCTAssertTrue(clock.waitForExistence(timeout: 5))
        let before = try XCTUnwrap(Int(clock.label.suffix(2)))
        let startTime = ProcessInfo.processInfo.systemUptime
        sleep(7)
        let after = try XCTUnwrap(Int(clock.label.suffix(2)))
        let elapsed = ProcessInfo.processInfo.systemUptime - startTime
        XCTAssertEqual(Double(after - before) / elapsed, 1.5, accuracy: 0.28)
        app.buttons["Speed"].tap()
        XCTAssertTrue(app.buttons["rate.1.5"].waitForExistence(timeout: 5))
        attachScreenshot("speed-measured")
        XCTAssertTrue(app.buttons["rate.1.5"].isSelected)
        app.buttons["rate.1.0"].tap()
        XCTAssertTrue(app.buttons["Speed"].waitForExistence(timeout: 5))
    }
}

extension PlaybackTests {
    @MainActor func testCaptionSizingWithOrdinaryControls() {
        var heights: [CGFloat] = []
        for large in [false, true] {
            let app = launch(largeCaptions: large)
            start(app)
            showControls(app)
            app.buttons["Pause"].tap()
            app.buttons["Audio & subtitles"].tap()
            let subtitle = app.buttons.matching(identifier: "English").element(boundBy: 1)
            XCTAssertTrue(subtitle.waitForExistence(timeout: 5))
            subtitle.tap()
            app.buttons["Done"].tap()
            seek(app, seconds: 12)
            let caption = app.staticTexts["player.caption"]
            XCTAssertTrue(caption.waitForExistence(timeout: 8))
            XCTAssertEqual(caption.label, "Fixture subtitle two")
            let bar = app.descendants(matching: .any)["scrubber"]
            XCTAssertLessThan(caption.frame.maxY, bar.frame.minY)
            heights.append(caption.frame.height)
            attachScreenshot(large ? "cue-large" : "cue-medium")
            app.terminate()
        }
        XCTAssertGreaterThan(heights[1], heights[0])
    }
}
