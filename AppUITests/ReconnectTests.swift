import XCTest

final class ReconnectTests: XCTestCase {
    @MainActor func testProgressSurvivesMissingSource() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-fixtures", "-fresh"]
        app.launch()
        app.buttons["Play"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 12))
        sleep(6)
        if !app.buttons["Close"].exists { app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.32)).tap() }
        app.buttons["Close"].tap()
        let card = app.buttons["continue.Night Harbor"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        let label = card.label
        app.terminate()
        app.launchArguments = ["-fixtures", "-fixtures-missing"]
        app.launch()
        let reconnect = app.buttons["Reconnect"]
        XCTAssertTrue(reconnect.waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Can't open 'Fixtures'."].exists)
        XCTAssertEqual(card.label, label)
        attachScreenshot("missing-folder")
        reconnect.tap()
        XCTAssertTrue(reconnect.waitForNonExistence(timeout: 10))
        XCTAssertEqual(card.label, label)
        card.tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 12))
    }
}
