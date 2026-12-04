import XCTest

final class DictationTests: XCTestCase {
    func testLaunchOffersBurmeseMicrophone() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["MSpeech"].waitForExistence(timeout: 10))
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 10))
        XCTAssertEqual(record.label, "တို့ပြီး ပြောပါ")
        XCTAssertTrue(record.isEnabled)
        XCTAssertFalse(app.buttons["sample"].exists)
        XCTAssertFalse(app.switches["rawSpacing"].exists)
    }
}
