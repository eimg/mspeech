import XCTest

final class DictationTests: XCTestCase {
    func testInformationIncludesOfflineDocumentsAndSupport() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["appInformation"].tap()
        XCTAssertTrue(app.buttons["supportEmail"].exists || app.links["supportEmail"].exists)
        XCTAssertTrue(app.buttons["supportIssues"].exists || app.links["supportIssues"].exists)
        app.buttons["privacyPolicy"].tap()
        XCTAssertTrue(app.textViews["document-PRIVACY"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["credits"].tap()
        app.buttons["Apache License 2.0"].tap()
        XCTAssertTrue(app.textViews["document-Model-LICENSE"].waitForExistence(timeout: 5))
    }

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
