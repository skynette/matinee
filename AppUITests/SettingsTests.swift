import XCTest

final class SettingsTests: XCTestCase {
    @MainActor func testSettings() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"]
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Remove Movies"].waitForExistence(timeout: 10))
        attachScreenshot("settings")
        app.swipeUp()
        app.buttons["About"].tap()
        XCTAssertTrue(app.staticTexts["This product uses the TMDB API but is not endorsed or certified by TMDB."].waitForExistence(timeout: 6))
        attachScreenshot("about")
    }

    @MainActor func testRemoveKeepsFiles() {
        let app = XCUIApplication()
        app.launchArguments = ["-fixtures", "-fresh"]
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        app.buttons["Remove Fixtures"].tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.staticTexts["Your videos stay where they are."].exists)
        attachScreenshot("remove-source")
        alert.buttons["Remove"].tap()
        XCTAssertTrue(app.buttons["Choose a folder"].waitForExistence(timeout: 6))
        app.terminate()
        app.launchArguments = ["-fixtures", "-require-existing"]
        app.launch()
        XCTAssertTrue(app.staticTexts["hero.title"].waitForExistence(timeout: 10))
    }
}
