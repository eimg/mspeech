import XCTest

final class DictationTests: XCTestCase {
    func testInformationIncludesOfflineDocumentsAndSupport() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["appInformation"].tap()
        XCTAssertTrue(app.navigationBars["MSpeech"].exists)
        XCTAssertTrue(app.staticTexts["aungzaythant/Raj-0.6B"].isHittable)
        XCTAssertTrue(app.staticTexts["Recommended"].isHittable)
        XCTAssertTrue(app.staticTexts["847.4 MB"].isHittable)
        XCTAssertTrue(app.buttons["download-Raj"].isHittable)
        XCTAssertTrue(app.staticTexts["YeeNyunn/nara-sar"].isHittable)
        XCTAssertTrue(app.staticTexts["freococo/myanmar_asr"].isHittable)
        let card = XCTAttachment(screenshot: app.screenshot())
        card.name = "Speech models"
        card.lifetime = .keepAlways
        add(card)
        app.swipeUp()
        let download = app.descendants(matching: .any).matching(identifier: "getMBoard").firstMatch
        XCTAssertEqual(download.label, "MBoard ရယူရန်")
        if !app.buttons["supportIssues"].exists && !app.links["supportIssues"].exists { app.swipeUp() }
        XCTAssertTrue(app.buttons["Copy Email Address"].exists)
        XCTAssertTrue(app.buttons["supportEmail"].exists || app.links["supportEmail"].exists)
        XCTAssertTrue(app.buttons["supportIssues"].exists || app.links["supportIssues"].exists)
        app.swipeDown()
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

    #if targetEnvironment(simulator)
    func testCancelRajDownloadRestoresDownloadButton() throws {
        let app = XCUIApplication()
        app.launch()
        app.buttons["appInformation"].tap()
        let download = app.buttons["download-Raj"]
        let cancel = app.buttons["cancel-Raj"]
        if download.exists { download.tap() }
        try XCTSkipUnless(cancel.waitForExistence(timeout: 4), "Requires an uninstalled model or pending download")
        cancel.tap()
        XCTAssertTrue(download.waitForExistence(timeout: 5))
        XCTAssertFalse(app.switches["Enable model"].exists)
    }
    #endif

    func testLaunchOffersBurmeseMicrophone() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["MSpeech"].waitForExistence(timeout: 10))
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 10))
        XCTAssertEqual(record.label, "တို့ပြီး ပြောပါ")
        XCTAssertTrue(record.isEnabled)
        let keyboard = app.buttons["keyboardSession"]
        let download = app.descendants(matching: .any).matching(identifier: "getMBoard").firstMatch
        XCTAssertNotEqual(keyboard.exists, download.exists)
        if let expected = ProcessInfo.processInfo.environment["MSPEECH_EXPECT_MBOARD"] {
            XCTAssertTrue(["installed", "absent"].contains(expected), "Expected installed or absent.")
            XCTAssertEqual(keyboard.exists, expected == "installed", "Unexpected MBoard detection result.")
        }
        let action = keyboard.exists ? keyboard : download
        XCTAssertTrue(action.isHittable)
        XCTAssertEqual(action.label, keyboard.exists ? "MBoard တွင် အသံဖြင့် စာရိုက်ရန်" : "MBoard ရယူရန်")
        XCTAssertGreaterThan(action.frame.midY, record.frame.maxY)
        XCTAssertFalse(app.buttons["sample"].exists)
        XCTAssertFalse(app.switches["rawSpacing"].exists)
    }
}
