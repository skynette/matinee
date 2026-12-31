import XCTest

final class DetailTests: XCTestCase {
    @MainActor private func demo() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"]
        app.launch()
        return app
    }

    @MainActor func testShowDetails() {
        let app = demo()
        app.buttons["Details"].tap()
        let play = app.buttons["details.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 8))
        XCTAssertEqual(play.label, "Resume S1 E4")
        attachScreenshot("show-details")
        let episode = app.buttons["episode.S1 E4"]
        for _ in 0..<3 where !episode.exists || !episode.isHittable { app.swipeUp() }
        XCTAssertTrue(episode.waitForExistence(timeout: 5))
        episode.press(forDuration: 1)
        app.buttons["Mark as watched"].tap()
        XCTAssertEqual(episode.value as? String, "Watched")
        attachScreenshot("episode-watched")
        // A downward swipe at the top dismisses the zoomed detail page.
        if !play.isHittable { app.swipeDown() }
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        XCTAssertEqual(play.label, "Play S1 E5")
    }

    @MainActor func testMovieDetails() {
        let app = demo()
        app.buttons["Movies"].tap()
        app.buttons["Details"].tap()
        XCTAssertTrue(app.staticTexts["details.title"].waitForExistence(timeout: 8))
        XCTAssertEqual(app.staticTexts["details.title"].label, "The Long Field")
        attachScreenshot("movie-details")
    }

    @MainActor func testSearchNoResult() {
        let app = demo()
        app.tabBars.buttons["Search"].tap()
        let field = app.textFields["search.query"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        attachScreenshot("search")
        field.tap()
        field.typeText("marbles")
        XCTAssertTrue(app.staticTexts["search.empty"].waitForExistence(timeout: 5))
        attachScreenshot("search-empty")
    }
}
