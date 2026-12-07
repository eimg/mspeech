import XCTest

final class DictationTests: XCTestCase {
    func testBackTapGuideAtAccessibilityTextSize() throws {
        guard #available(iOS 18, *), UIDevice.current.userInterfaceIdiom == .phone else {
            throw XCTSkip("Back Tap dictation requires an iPhone with iOS 18 or later.")
        }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        app.buttons["appInformation"].tap()
        let guide = app.buttons["backTapGuide"]
        for _ in 0..<20 where !guide.isHittable { app.swipeUp() }
        guide.tap()
        XCTAssertTrue(app.navigationBars["အသံဖြင့် အမြန်စာရေးရန်"].waitForExistence(timeout: 5))
        let detail = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Settings → Accessibility")).firstMatch
        for _ in 0..<24 where !detail.isHittable { app.swipeUp() }
        XCTAssertTrue(detail.isHittable)
        XCTAssertTrue(detail.label.hasSuffix("ထည့်ပေးပါမည်။"))
        for _ in 0..<12 where detail.frame.maxY > app.frame.maxY { app.swipeUp() }
        XCTAssertLessThanOrEqual(detail.frame.maxY, app.frame.maxY)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Burmese guide at accessibility text size"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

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
        func scrollTo(_ element: XCUIElement) {
            for _ in 0..<12 {
                if element.exists && element.isHittable { break }
                app.swipeUp(velocity: .slow)
            }
            XCTAssertTrue(element.isHittable)
        }
        let list = app.collectionViews["informationList"]
        let download = list.descendants(matching: .any).matching(identifier: "getMBoard").firstMatch
        scrollTo(download)
        XCTAssertEqual(download.label, "MBoard ရယူရန်")
        if #available(iOS 18, *), UIDevice.current.userInterfaceIdiom == .phone {
            let guide = app.buttons["backTapGuide"]
            scrollTo(guide)
            XCTAssertGreaterThanOrEqual(guide.frame.minY, download.frame.maxY)
            guide.tap()
            let bar = app.navigationBars["အသံဖြင့် အမြန်စာရေးရန်"]
            XCTAssertTrue(bar.waitForExistence(timeout: 4))
            let guideImage = XCTAttachment(screenshot: app.screenshot())
            guideImage.name = "MSpeech Burmese Back Tap guide"
            guideImage.lifetime = .keepAlways
            add(guideImage)
            for heading in ["အကြိုပြင်ဆင်ခြင်း", "Shortcut ပြင်ဆင်ခြင်း", "အသံဖြင့် အမြန်ရေးရန်"] {
                scrollTo(app.staticTexts[heading])
            }
            bar.buttons.firstMatch.tap()
        }
        scrollTo(app.buttons["Copy Email Address"])
        XCTAssertTrue(app.buttons["supportEmail"].exists || app.links["supportEmail"].exists)
        XCTAssertTrue(app.buttons["supportIssues"].exists || app.links["supportIssues"].exists)
        let version = list.descendants(matching: .any).matching(identifier: "appVersion").firstMatch
        scrollTo(version)
        XCTAssertLessThan(app.buttons["clearHistory"].frame.midY, app.buttons["privacyPolicy"].frame.midY)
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
        app.buttons["appInformation"].tap()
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

    func testStopButtonEndsMBoardSession() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MSPEECH_TEST_SHORTCUT"] == "1",
                          "Requires MBoard and microphone permission.")
        for category in ["UICTContentSizeCategoryL", "UICTContentSizeCategoryAccessibilityXL"] {
            let app = XCUIApplication()
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", category]
            app.launch()
            let start = app.buttons["keyboardSession"]
            XCTAssertTrue(start.waitForExistence(timeout: 5))
            start.tap()
            let stop = app.buttons["endKeyboardSession"]
            XCTAssertTrue(stop.waitForExistence(timeout: 5))
            XCTAssertEqual(stop.label, "မိုက်ပိတ်ရန်")
            XCTAssertTrue(app.frame.contains(stop.frame))
            XCTAssertGreaterThanOrEqual(stop.frame.height, 44)
            XCTAssertTrue(stop.isHittable)
            let screenshot = XCTAttachment(screenshot: app.screenshot())
            screenshot.name = "MBoard session banner (\(category))"
            screenshot.lifetime = .keepAlways
            add(screenshot)
            stop.tap()
            XCTAssertTrue(start.waitForExistence(timeout: 5))
            XCTAssertFalse(stop.exists)
        }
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
