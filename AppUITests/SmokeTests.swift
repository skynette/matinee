import XCTest

extension XCTestCase {
    @MainActor
    func attachScreenshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

final class SmokeTests: XCTestCase {
    @MainActor
    func testVideoPlays() {
        let app = XCUIApplication()
        app.launchArguments = ["-smoke"]
        app.launch()
        let time = app.staticTexts["smoke.time"]
        XCTAssertTrue(time.waitForExistence(timeout: 20))
        let moved = expectation(for: NSPredicate { _, _ in
            (Int(time.label) ?? 0) >= 3
        }, evaluatedWith: nil)
        wait(for: [moved], timeout: 30)
        attachScreenshot("smoke-playing")
    }
}
