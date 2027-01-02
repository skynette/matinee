import XCTest

final class ReconnectTests: XCTestCase {
    @MainActor func testProgressSurvivesMissingSource() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-fixtures", "-fresh", "-voice-over"]
        app.launch()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 15))
        app.buttons["Play"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 12))
        sleep(6)
        if !app.buttons["Close"].exists { app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.32)).tap() }
        app.buttons["Close"].tap()
        let card = app.buttons["continue.Night Harbor"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        let label = card.label
        app.terminate()
        app.launchArguments = ["-fixtures", "-fixtures-missing", "-voice-over"]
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

extension ReconnectTests {
    @MainActor func testMissingVideoAfterScan() {
        let app = XCUIApplication()
        app.launchArguments = ["-fixtures", "-fresh", "-deleted"]
        app.launch()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 15))
        app.buttons["Play"].tap()
        XCTAssertTrue(app.staticTexts["This video isn't there any more."].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Close"].exists)
        attachScreenshot("missing-file")
        app.buttons["Rescan"].tap()
        XCTAssertTrue(app.buttons["Rescan"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["hero.title"].waitForExistence(timeout: 8))
    }

    @MainActor func testEmptyFolder() {
        let app = XCUIApplication()
        app.launchArguments = ["-fixtures", "-fresh", "-empty-folder"]
        app.launch()
        XCTAssertTrue(app.staticTexts["No videos in 'Fixtures'."].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Choose another folder"].isHittable)
        attachScreenshot("empty-folder")
    }
}

extension ReconnectTests {
    @MainActor func testEmptyProviderLocation() {
        let app = XCUIApplication()
        app.launchArguments = ["-fixtures", "-fresh", "-empty-provider"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Files location"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Choose another folder"].isHittable)
        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.staticTexts["0 videos"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Files location"].exists)
        XCTAssertFalse(app.staticTexts["Available"].exists)
        XCTAssertTrue(app.buttons["Choose another folder"].isHittable)
        attachScreenshot("provider-location")
    }
}
