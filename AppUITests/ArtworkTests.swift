import XCTest

final class ArtworkTests: XCTestCase {
    @MainActor func testLocalArtwork() {
        let app = XCUIApplication()
        app.launchArguments = ["-fixtures", "-fresh"]
        app.launch()
        XCTAssertTrue(app.staticTexts["hero.title"].waitForExistence(timeout: 15))
        let deadline = Date().addingTimeInterval(20)
        var found = false
        repeat {
            let shot = XCUIScreen.main.screenshot()
            if let frame = shot.image.cgImage {
                var data = [UInt8](repeating: 0, count: 64 * 64 * 4)
                data.withUnsafeMutableBytes { buffer in
                    let context = CGContext(data: buffer.baseAddress, width: 64, height: 64, bitsPerComponent: 8,
                                            bytesPerRow: 256, space: CGColorSpaceCreateDeviceRGB(),
                                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                    context?.draw(frame, in: CGRect(x: 0, y: 0, width: 64, height: 64))
                }
                let offsets = stride(from: 0, to: data.count, by: 4)
                let green = offsets.filter { data[$0] < 70 && data[$0+1] > 180 && data[$0+2] < 70 }
                let red = offsets.filter { data[$0] > 180 && data[$0+1] < 70 && data[$0+2] < 70 }
                found = green.count >= 4 && red.count >= 4
            }
            if !found { sleep(1) }
        } while !found && Date() < deadline
        attachScreenshot("local-artwork")
        XCTAssertTrue(found, "Expected red and green bars from the local fixture frame")
    }
}
