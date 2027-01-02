import XCTest

/// Drive the actual Files UI. The system-player fixture supplies an AVPlayerItem
/// locally so the same user flow runs without Photos access on a clean simulator.
final class ImportTests: XCTestCase {
    @MainActor private func start(system: Bool) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-fixtures", "-fresh", "-picker-fixtures"]
        if system { app.launchArguments.append("-system-fixture") }
        app.launch()
        XCTAssertTrue(app.staticTexts["hero.title"].waitForExistence(timeout: 15))
        if system { app.buttons["Movies"].tap() }
        app.buttons["Play"].tap()
        let pause = app.buttons["Pause"]
        let play = app.buttons["player.play"]
        for _ in 0..<3 {
            if !pause.waitForExistence(timeout: 2) {
                app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.32)).tap()
            }
            if pause.waitForExistence(timeout: 3) { pause.tap() }
            if play.waitForExistence(timeout: 2) { break }
        }
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        let scrubber = app.descendants(matching: .any)["scrubber"]
        let seconds: CGFloat = system ? 12 : 8
        scrubber.coordinate(withNormalizedOffset: .init(dx: seconds / 30, dy: 0.5)).tap()
        return app
    }

    @MainActor private func openFiles(_ app: XCUIApplication) {
        let tracks = app.buttons["Audio & subtitles"]
        XCTAssertTrue(tracks.waitForExistence(timeout: 8))
        tracks.tap()
        let add = app.buttons["Add a subtitle file…"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        XCTAssertTrue(add.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 12), "Files should appear after closing the tracks sheet")
    }

    @MainActor private func importSRT(_ app: XCUIApplication, name: String) {
        openFiles(app)
        let caption = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH[c] 'The.Long.Field' AND label CONTAINS[c] '.en'")).firstMatch
        XCTAssertTrue(caption.waitForExistence(timeout: 10), "Expected the English sidecar in the fixture directory")
        attachScreenshot("\(name)-files")
        caption.tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.buttons["player.play"].waitForExistence(timeout: 8))
    }

    @MainActor func testCancelAndImportInSystemPlayer() {
        let app = start(system: true)
        openFiles(app)
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForNonExistence(timeout: 8))
        importSRT(app, name: "system")
        let caption = app.staticTexts["player.caption"]
        XCTAssertTrue(caption.waitForExistence(timeout: 8))
        XCTAssertEqual(caption.label, "Fixture subtitle two")
        let scrubber = app.descendants(matching: .any)["scrubber"]
        XCTAssertLessThan(caption.frame.maxY, scrubber.frame.minY)
        attachScreenshot("system-sidecar-paused")
    }

    @MainActor func testImportDuringMKV() {
        let app = start(system: false)
        importSRT(app, name: "mkv")
        app.buttons["player.play"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 4))
        sleep(5)
        if !app.buttons["Pause"].exists {
            app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.32)).tap()
        }
        app.buttons["Pause"].tap()
        attachScreenshot("mkv-sidecar-paused")
        app.buttons["Audio & subtitles"].tap()
        XCTAssertTrue(app.buttons["Off"].waitForExistence(timeout: 5))
        attachScreenshot("imported-tracks")
        XCTAssertFalse(app.buttons["Off"].isSelected)
        let imported = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] 'The.Long.Field' AND label ENDSWITH[c] '.srt'")).firstMatch
        XCTAssertTrue(imported.waitForExistence(timeout: 5))
        XCTAssertTrue(imported.isSelected)
        XCTAssertEqual(app.buttons.matching(identifier: "English").count, 2)
        // The original English subtitle is still available alongside the import.
        XCTAssertGreaterThanOrEqual(app.buttons.allElementsBoundByIndex.filter { $0.isSelected }.count, 2)
    }

    @MainActor func testFolderPickerCanReopenAfterCancellation() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-fixtures", "-fresh", "-picker-fixtures"]
        app.launch()
        XCTAssertTrue(app.staticTexts["hero.title"].waitForExistence(timeout: 15))
        app.tabBars.buttons["Settings"].tap()
        for _ in 0..<2 {
            let choose = app.buttons["Choose a folder"]
            XCTAssertTrue(choose.waitForExistence(timeout: 8))
            XCTAssertGreaterThanOrEqual(choose.frame.height, 44)
            choose.tap()
            let cancel = app.buttons["Cancel"]
            let back = app.buttons["BackButton"]
            let files = app.buttons["Browse"]
            XCTAssertTrue(files.waitForExistence(timeout: 12))
            attachScreenshot("folder-picker")
            // Inside a folder, Files uses Back in the place of Cancel.
            for _ in 0..<5 where !cancel.exists && back.exists { back.tap() }
            XCTAssertTrue(cancel.waitForExistence(timeout: 8))
            cancel.tap()
            XCTAssertTrue(cancel.waitForNonExistence(timeout: 8))
            XCTAssertTrue(files.waitForNonExistence(timeout: 8))
        }
        XCTAssertTrue(app.buttons["Remove Fixtures"].exists)
    }
}
