import XCTest

final class PlayerTests: XCTestCase {
    @MainActor private func openPlayer(_ options: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"] + options
        app.launch()
        XCUIDevice.shared.orientation = .landscapeLeft
        let play = app.buttons["Play"]
        if !play.isHittable { app.swipeUp() }
        play.tap()
        addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = .portrait }
        return app
    }

    @MainActor func testControls() {
        let app = openPlayer()
        let close = app.buttons["Close"]
        if !close.exists { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.33)).tap() }
        XCTAssertTrue(close.waitForExistence(timeout: 5), "Controls visible on tap")
        attachScreenshot("player-controls")
        XCTAssertTrue(close.waitForNonExistence(timeout: 6))
        attachScreenshot("player-hidden")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.33)).tap()
        app.buttons["Audio & subtitles"].tap()
        XCTAssertTrue(app.buttons["Japanese"].waitForExistence(timeout: 5))
        attachScreenshot("player-tracks")
    }

    @MainActor func testAutoPlay() {
        let app = openPlayer(["-ending"])
        XCTAssertTrue(app.buttons["Watch credits"].waitForExistence(timeout: 5))
        attachScreenshot("next-episode")
        app.buttons["Watch credits"].tap()
        XCTAssertFalse(app.buttons["Watch credits"].exists)
    }

    @MainActor func testUnreadable() {
        let app = openPlayer(["-fail"])
        XCTAssertTrue(app.staticTexts["Matinee can't play this file."].waitForExistence(timeout: 6))
        attachScreenshot("player-error")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.staticTexts["hero.title"].waitForExistence(timeout: 5))
    }
}
