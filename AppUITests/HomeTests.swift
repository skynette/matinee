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
        // Welcome is otherwise monochrome. Detect missing package resources
        // and accidental template tinting without relying on screen coordinates.
        let image = XCUIScreen.main.screenshot().image.cgImage
        var pixels = [UInt8](repeating: 0, count: 160 * 320 * 4)
        pixels.withUnsafeMutableBytes { bytes in
            if let image, let context = CGContext(data: bytes.baseAddress, width: 160, height: 320,
                    bitsPerComponent: 8, bytesPerRow: 640, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
                context.draw(image, in: CGRect(x: 0, y: 0, width: 160, height: 320))
            }
        }
        let indices = stride(from: 0, to: pixels.count, by: 4)
        XCTAssertTrue(indices.contains { pixels[$0] > 220 && pixels[$0+1] > 150 && pixels[$0+2] < 115 }, "Golden sun")
        XCTAssertTrue(indices.contains { pixels[$0] > 215 && pixels[$0+1] < 120 && pixels[$0+2] < 115 }, "Coral reflections")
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
