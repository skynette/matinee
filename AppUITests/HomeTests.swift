import XCTest

final class HomeTests: XCTestCase {
    @MainActor func testHome() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"]
        app.launch()
        XCTAssertTrue(app.staticTexts["hero.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["continue.Night Harbor"].waitForExistence(timeout: 5))
        attachScreenshot("home")
        app.buttons["Movies"].tap()
        XCTAssertEqual(app.staticTexts["hero.title"].label, "The Long Field")
        app.buttons["Movies"].tap()
        app.swipeUp()
        attachScreenshot("home-rows")
        app.swipeUp()
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Your videos"].exists)
        attachScreenshot("home-clips")
    }

    @MainActor func testWelcome() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo-empty"]
        app.launch()
        let choose = app.buttons["Choose a folder"]
        XCTAssertTrue(choose.waitForExistence(timeout: 10))
        attachScreenshot("welcome")
        choose.tap()
        XCTAssertTrue(app.staticTexts["hero.title"].waitForExistence(timeout: 5))
    }

    @MainActor func testHomeLargeType() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        app.launch()
        XCTAssertTrue(app.staticTexts["hero.title"].waitForExistence(timeout: 10))
        attachScreenshot("home-large")
    }
}
