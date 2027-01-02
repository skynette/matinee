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

extension DetailTests {
    @MainActor func testClearSearchWhileEditing() {
        continueAfterFailure = false
        let app = demo()
        app.tabBars.buttons["Search"].tap()
        let field = app.textFields["search.query"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        for term in ["marbles", "Windward"] {
            field.tap()
            field.typeText(term)
            if term == "marbles" {
                XCTAssertTrue(app.staticTexts["search.empty"].waitForExistence(timeout: 5))
            } else {
                XCTAssertTrue(app.buttons["search.Night Harbor"].waitForExistence(timeout: 5))
            }
            let clear = app.buttons["search.clear"]
            clear.tap()
            XCTAssertTrue(clear.waitForNonExistence(timeout: 5))
            XCTAssertTrue(app.buttons["search.Brightwater"].waitForExistence(timeout: 5))
            XCTAssertEqual(field.value as? String ?? "", "")
            XCTAssertFalse(app.staticTexts["search.empty"].exists)
            attachScreenshot("cleared-\(term)")
        }
    }

    @MainActor func testSeasonAndVisibleEpisodeMenu() {
        continueAfterFailure = false
        let app = demo()
        app.buttons["Details"].tap()
        let season = app.buttons["season"]
        XCTAssertTrue(season.waitForExistence(timeout: 8))
        season.tap()
        app.buttons["Season 2"].tap()
        let episode = app.buttons["episode.S2 E1"]
        XCTAssertTrue(episode.waitForExistence(timeout: 5))
        XCTAssertTrue(episode.label.contains("Crossing"))
        let menu = app.buttons["episode.actions.S2 E1"]
        XCTAssertGreaterThanOrEqual(menu.frame.width, 44)
        menu.tap()
        app.buttons["Mark as watched"].tap()
        XCTAssertEqual(episode.value as? String, "Watched")
        attachScreenshot("second-season-watched")
        menu.tap()
        app.buttons["Mark as unwatched"].tap()
        XCTAssertEqual(episode.value as? String, "Unwatched")
        season.tap()
        app.buttons["Season 1"].tap()
        XCTAssertTrue(app.buttons["episode.S1 E1"].waitForExistence(timeout: 5))
    }
}
