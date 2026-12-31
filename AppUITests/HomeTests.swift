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
        let videos = app.staticTexts["Your videos"]
        for _ in 0..<6 where !videos.isHittable { app.swipeUp() }
        XCTAssertTrue(videos.isHittable)
        attachScreenshot("home-clips")
    }

    @MainActor func testCompactLayout() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo-compact"]
        app.launch()
        XCTAssertTrue(app.buttons["Details"].waitForExistence(timeout: 10))
        attachScreenshot("home-compact")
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
