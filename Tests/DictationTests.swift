import XCTest

final class DictationTests: XCTestCase {
    /// Opt-in asset capture; simulator appearance and status bar are set by the caller.
    func testCaptureAppStoreScreenshots() throws {
        let appearance = ProcessInfo.processInfo.environment["MSPEECH_STORE_APPEARANCE"]
        try XCTSkipUnless(appearance == "light" || appearance == "dark", "App Store asset capture only")
        let app = XCUIApplication()
        let date = ISO8601DateFormatter().date(from: "2026-12-08T03:10:00Z")!
        let phrases = [
            "ဒီနေ့ စာကြည့်တိုက်မှာ စာအုပ်အသစ်တစ်အုပ် ဖတ်ခဲ့တယ်။",
            "မနက်ဖြန် မနက်ကိုးနာရီမှာ တွေ့ကြမယ်။",
            "ဈေးသွားရင် သစ်သီးနဲ့ ဟင်းသီးဟင်းရွက် ဝယ်ခဲ့ပါ။",
            "မင်္ဂလာပါ။ ဒီနေ့ နေကောင်းလား။"
        ]
        let entries: [[String: Any]] = phrases.enumerated().map { index, text in
            ["id": UUID().uuidString, "text": text,
             "created": date.addingTimeInterval(-Double(index) * 86_400).timeIntervalSinceReferenceDate]
        }
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = String(
            decoding: try JSONSerialization.data(withJSONObject: entries), as: UTF8.self)
        app.launch()
        XCTAssertTrue(app.buttons["appMenu"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts[phrases[0]].exists)
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        capture(appearance == "dark" ? "02-dark" : "01-light")
        if appearance == "light" {
            app.buttons["appMenu"].tap()
            app.buttons["speechModels"].tap()
            XCTAssertTrue(app.navigationBars["Speech Models"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["download-Raj"].isHittable)
            capture("03-speech-models")
        }
    }

    func testBackTapGuideAtAccessibilityTextSize() throws {
        guard #available(iOS 18, *), UIDevice.current.userInterfaceIdiom == .phone else {
            throw XCTSkip("Back Tap dictation requires an iPhone with iOS 18 or later.")
        }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        app.buttons["appMenu"].tap()
        app.buttons["appInformation"].tap()
        let guide = app.buttons["backTapGuide"]
        for _ in 0..<20 where !guide.isHittable { app.swipeUp() }
        guide.tap()
        XCTAssertTrue(app.navigationBars["MBoard တွင် အသုံးပြုရန်"].waitForExistence(timeout: 5))
        let detail = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "MBoard ကီးဘုတ် ဖွင့်ထားချိန်တွင်")).firstMatch
        for _ in 0..<24 where !detail.isHittable { app.swipeUp() }
        XCTAssertTrue(detail.isHittable)
        XCTAssertTrue(detail.label.hasSuffix("ပြန်ပိတ်နိုင်ပါသည်။"))
        XCTAssertFalse(app.staticTexts["ဆက်ပြောရန်နှင့် မိုက်ပိတ်ရန်"].exists)
        for _ in 0..<12 where detail.frame.maxY > app.frame.maxY { app.swipeUp() }
        XCTAssertLessThanOrEqual(detail.frame.maxY, app.frame.maxY)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Burmese guide at accessibility text size"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    func testMenuOpensSpeechModels() {
        let app = XCUIApplication()
        app.launch()
        let menu = app.buttons["appMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        XCTAssertEqual(menu.label, "Menu")
        menu.tap()
        XCTAssertTrue(app.buttons["speechModels"].exists)
        XCTAssertTrue(app.buttons["appInformation"].exists)
        XCTAssertEqual(app.buttons["appInformation"].label, "App Information")
        XCTAssertTrue(app.buttons["clearHistory"].exists)
        let menuImage = XCTAttachment(screenshot: app.screenshot())
        menuImage.name = "Home menu"
        menuImage.lifetime = .keepAlways
        add(menuImage)
        app.buttons["speechModels"].tap()
        XCTAssertTrue(app.navigationBars["Speech Models"].waitForExistence(timeout: 5))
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
        app.buttons["closeSpeechModels"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
    }

    func testInformationIncludesOfflineDocumentsAndSupport() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["appMenu"].tap()
        app.buttons["appInformation"].tap()
        XCTAssertTrue(app.navigationBars["MSpeech"].exists)
        func scrollTo(_ element: XCUIElement) {
            for _ in 0..<12 {
                if element.exists && element.isHittable { break }
                app.swipeUp(velocity: .slow)
            }
            XCTAssertTrue(element.isHittable)
        }
        let list = app.collectionViews["informationList"]
        XCTAssertFalse(app.staticTexts["Using MBoard"].exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "getMBoard").firstMatch.exists)
        let guide = app.buttons["backTapGuide"]
        scrollTo(guide)
        XCTAssertEqual(guide.label, "MBoard တွင် အသုံးပြုရန်")
        guide.tap()
        let bar = app.navigationBars["MBoard တွင် အသုံးပြုရန်"]
        XCTAssertTrue(bar.waitForExistence(timeout: 4))
        let download = app.descendants(matching: .any).matching(identifier: "getMBoard").firstMatch
        XCTAssertTrue(download.isHittable)
        XCTAssertEqual(download.label, "MBoard ရယူရန်")
        let guideImage = XCTAttachment(screenshot: app.screenshot())
        guideImage.name = "MBoard guide and download group"
        guideImage.lifetime = .keepAlways
        add(guideImage)
        if #available(iOS 18, *), UIDevice.current.userInterfaceIdiom == .phone {
            for heading in ["MBoard နှင့် ပူးတွဲအသုံးပြုရန်", "Shortcut ထည့်ပါ", "Back Tap Setting ထည့်ပါ", "အသုံးပြုနိုင်ပါပြီ"] {
                scrollTo(app.staticTexts[heading])
            }
        }
        bar.buttons.firstMatch.tap()
        scrollTo(app.buttons["Copy Email Address"])
        XCTAssertTrue(app.buttons["supportEmail"].exists || app.links["supportEmail"].exists)
        XCTAssertTrue(app.buttons["supportIssues"].exists || app.links["supportIssues"].exists)
        scrollTo(app.staticTexts["Anyone can read a GitHub issue."])
        let version = list.descendants(matching: .any).matching(identifier: "appVersion").firstMatch
        scrollTo(version)
        XCTAssertLessThan(app.buttons["credits"].frame.midY, version.frame.midY)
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

    #if DEBUG && targetEnvironment(simulator)
    // The debug simulator app stores this fixture in its own temporary directory.
    private func launchCalendarHistory(days: Int) throws -> XCUIApplication {
        let calendar = Calendar(identifier: .gregorian)
        let newest = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 1, hour: 12)))
        var entries = [[String: Any]]()
        for offset in 0..<days {
            let day = try XCTUnwrap(calendar.date(byAdding: .day, value: -offset, to: newest))
            for row in 0..<(offset == 0 ? 1 : 8) {
                entries.append(["id": UUID().uuidString, "text": "မှတ်တမ်း \(offset) · \(row)",
                                "created": day.addingTimeInterval(Double(-row * 60)).timeIntervalSinceReferenceDate])
            }
        }
        let app = XCUIApplication()
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = String(decoding: try JSONSerialization.data(withJSONObject: entries), as: UTF8.self)
        app.launch()
        return app
    }

    func testMenuClearHistoryRequiresConfirmation() throws {
        let app = try launchCalendarHistory(days: 1)
        let menu = app.buttons["appMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        menu.tap()
        XCTAssertTrue(app.buttons["clearHistory"].isEnabled)
        app.buttons["clearHistory"].tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 3))
        app.buttons["Cancel"].tap()
        menu.tap()
        XCTAssertTrue(app.buttons["clearHistory"].isEnabled)
        app.buttons["clearHistory"].tap()
        let confirm = app.buttons["Clear History"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        confirm.tap()
        menu.tap()
        XCTAssertFalse(app.buttons["clearHistory"].isEnabled)
    }

    func testCalendarHiddenBeforeSevenDistinctDays() throws {
        let app = try launchCalendarHistory(days: 6)
        XCTAssertTrue(app.buttons["record"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["historyCalendar"].exists)
    }

    func testJumpToSavedDay() throws {
        let app = try launchCalendarHistory(days: 7)
        let button = app.buttons["historyCalendar"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.tap()
        let sheet = app.navigationBars["ရက်စွဲ ရွေးရန်"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 4))
        for weekday in ["နွေ", "လာ", "ဂါ", "ဟူး", "ကြာ", "သော", "နေ"] {
            XCTAssertTrue(app.staticTexts[weekday].isHittable)
        }
        let previous = app.buttons["previousHistoryMonth"]
        XCTAssertTrue(previous.isEnabled)
        previous.tap()
        let available = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'calendarDay-' AND enabled == true"))
        XCTAssertEqual(available.count, 6)
        let selected = available.element(boundBy: available.count / 2)
        let id = selected.identifier
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Burmese calendar"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        selected.tap()
        let header = app.descendants(matching: .any)[id.replacingOccurrences(of: "calendarDay-", with: "historyDay-")]
        let reached = NSPredicate(format: "hittable == true")
        expectation(for: reached, evaluatedWith: header)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.buttons["record"].isHittable)
        let pinnedDate = XCTAttachment(screenshot: app.screenshot())
        pinnedDate.name = "Pinned transcript date"
        pinnedDate.lifetime = .keepAlways
        add(pinnedDate)
        button.tap()
        XCTAssertTrue(app.buttons[id].isHittable, "Calendar should reopen on the visible month.")
    }
    #endif

    #if targetEnvironment(simulator)
    func testCancelRajDownloadRestoresDownloadButton() throws {
        let app = XCUIApplication()
        app.launch()
        app.buttons["appMenu"].tap()
        app.buttons["speechModels"].tap()
        let download = app.buttons["download-Raj"]
        let cancel = app.buttons["cancel-Raj"]
        try XCTSkipUnless(download.exists || cancel.exists, "Requires an uninstalled model or pending download")
        if download.exists { download.tap() }
        XCTAssertTrue(cancel.waitForExistence(timeout: 4))
        cancel.tap()
        XCTAssertTrue(download.waitForExistence(timeout: 5))
        XCTAssertFalse(cancel.exists)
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
        XCTAssertFalse(app.buttons["keyboardSession"].exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "getMBoard").firstMatch.exists)
        XCTAssertFalse(app.buttons["sample"].exists)
        XCTAssertFalse(app.switches["rawSpacing"].exists)
    }
}
