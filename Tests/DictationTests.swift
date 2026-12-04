import XCTest

final class DictationTests: XCTestCase {
    func testInformationIncludesOfflineDocumentsAndSupport() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["appInformation"].tap()
        XCTAssertTrue(app.navigationBars["About MSpeech"].exists)
        XCTAssertTrue(app.buttons["Copy Email Address"].exists)
        XCTAssertTrue(app.buttons["supportEmail"].exists || app.links["supportEmail"].exists)
        XCTAssertTrue(app.buttons["supportIssues"].exists || app.links["supportIssues"].exists)
        app.buttons["privacyPolicy"].tap()
        let policy = app.textViews["document-PRIVACY"]
        XCTAssertTrue(policy.waitForExistence(timeout: 5))
        let policyText = policy.value as? String ?? policy.label
        XCTAssertTrue(policyText.hasPrefix("MSpeech Privacy Policy"))
        XCTAssertFalse(policyText.contains("ကိုယ်ရေး"))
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
        let keyboard = app.buttons["keyboardSession"]
        XCTAssertTrue(keyboard.isHittable)
        XCTAssertEqual(keyboard.label, "MBoard တွင် အသံဖြင့် စာရိုက်ရန်")
        XCTAssertGreaterThan(keyboard.frame.midY, record.frame.maxY)
        XCTAssertFalse(app.buttons["sample"].exists)
        XCTAssertFalse(app.switches["rawSpacing"].exists)
    }
}
