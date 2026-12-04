import XCTest

final class DictationTests: XCTestCase {
    func testBundledBurmeseRecording() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["sample"].tap()
        let transcript = app.staticTexts["transcript"]
        XCTAssertTrue(transcript.waitForExistence(timeout: 60))
        let joined = transcript.label
        XCTAssertTrue(joined.utf8.starts(with: "စစ်ကောင်စီအတွက်လေယာဉ်".utf8), joined)
        app.switches["rawSpacing"].switches.firstMatch.tap()
        let raw = transcript.label
        XCTAssertTrue(raw.utf8.starts(with: "စစ် ကောင် စီ အ တွက် လေ ယာဉ်".utf8), raw)
        XCTAssertTrue(app.buttons["record"].isEnabled)
    }
}
