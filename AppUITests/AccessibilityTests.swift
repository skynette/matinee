import XCTest

final class AccessibilityTests: XCTestCase {
    @MainActor func testScreensWithReduceMotion() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-reduce-motion"]
        app.launch()
        XCTAssertTrue(app.buttons["Details"].waitForExistence(timeout: 15))
        try app.performAccessibilityAudit()
        app.buttons["Details"].tap()
        XCTAssertTrue(app.buttons["details.play"].waitForExistence(timeout: 8))
        try app.performAccessibilityAudit()
        app.buttons["details.play"].tap()
        let pause = app.buttons["Pause"]
        if !pause.waitForExistence(timeout: 2) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.34)).tap()
        }
        pause.tap()
        try app.performAccessibilityAudit()
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["details.play"].waitForExistence(timeout: 8))
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(app.tabBars.buttons["Search"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Search"].tap()
        XCTAssertTrue(app.textFields["search.query"].waitForExistence(timeout: 6))
        try app.performAccessibilityAudit()
        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Remove Movies"].waitForExistence(timeout: 6))
        try app.performAccessibilityAudit()
        attachScreenshot("settings-reduce-motion")
    }
}
