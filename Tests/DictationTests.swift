import CryptoKit
import XCTest

final class DictationTests: XCTestCase {
    /// Opt-in asset capture; simulator appearance and status bar are set by the caller.
    func testCaptureAppStoreScreenshots() throws {
        let appearance = ProcessInfo.processInfo.environment["MSPEECH_STORE_APPEARANCE"]
        try XCTSkipUnless(appearance == "light" || appearance == "dark", "App Store asset capture only")
        continueAfterFailure = false
        let app = XCUIApplication()
        let date = ISO8601DateFormatter().date(from: "2026-12-08T03:10:00Z")!
        let phrases = [
            "ဒီနေ့ စာကြည့်တိုက်မှာ စာအုပ်အသစ်တစ်အုပ် ဖတ်ခဲ့တယ်။",
            "မနက်ဖြန် မနက်ကိုးနာရီမှာ တွေ့ကြမယ်။",
            "ဈေးသွားရင် သစ်သီးနဲ့ ဟင်းသီးဟင်းရွက် ဝယ်ခဲ့ပါ။",
            "မင်္ဂလာပါ။"
        ]
        // Keep sample text clear of the floating microphone on iPhone.
        let phoneCount = appearance == "light" ? 2 : 3
        let visible = phrases.prefix(UIDevice.current.userInterfaceIdiom == .pad ? 4 : phoneCount)
        var entries: [[String: Any]] = visible.enumerated().map { index, text in
            ["id": UUID().uuidString, "text": text,
             "created": date.addingTimeInterval(-Double(index) * 86_400).timeIntervalSinceReferenceDate]
        }
        let digest = Data(SHA256.hash(data: Data(phrases[0].utf8))).base64EncodedString()
        entries[0]["translations"] = [
            "en/a54829110fb5e663fadd427c13270fde8636060c/\(digest)": "I read a new book at the library today."
        ]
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
        if appearance == "light" {
            app.buttons.matching(identifier: "toggleTranslation").firstMatch.tap()
            let translation = app.staticTexts[UIDevice.current.userInterfaceIdiom == .pad ? "fullTranslation" : "translationResult"].firstMatch
            XCTAssertTrue(translation.waitForExistence(timeout: 5))
            XCTAssertEqual(translation.label, "I read a new book at the library today.")
        }
        capture(appearance == "dark" ? "02-dark" : "01-light")
        if appearance == "light" {
            app.buttons["appMenu"].tap()
            app.buttons["models"].tap()
            XCTAssertTrue(app.navigationBars["Models"].waitForExistence(timeout: 5))
            let english = app.staticTexts["Burmese → English"]
            if UIDevice.current.userInterfaceIdiom == .pad {
                // A full swipe hides the Raj heading above the sheet's toolbar.
                let models = app.collectionViews["modelsList"]
                let start = models.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                let end = models.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.38))
                start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.5)
                XCTAssertTrue(app.staticTexts["Raj-0.6B"].isHittable)
            } else if !english.isHittable {
                app.swipeUp()
            }
            XCTAssertTrue(english.isHittable)
            capture("03-speech-models")
            app.buttons["closeModels"].tap()
            app.buttons.matching(identifier: "စာကို ကူးယူရန်").firstMatch.tap()
            app.buttons["openReadAloud"].tap()
            let paste = app.buttons["readerPaste"]
            XCTAssertTrue(paste.wait(for: \.isEnabled, toEqual: true, timeout: 10))
            paste.tap()
            let pasted = NSPredicate(format: "value == %@", phrases[0])
            XCTAssertTrue(app.textViews.matching(pasted).firstMatch.waitForExistence(timeout: 10))
            capture("04-read-aloud")
            app.buttons["saveAudio"].tap()
            app.buttons["appMenu"].tap()
            app.buttons["openSavedAudio"].tap()
            XCTAssertTrue(app.staticTexts.matching(identifier: "savedAudioReady").firstMatch.waitForExistence(timeout: 70))
            capture("05-saved-audio")
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    func testMenuSavedAudioVoiceNavigation() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 0)
        let menu = app.buttons["appMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 8))
        menu.tap()
        XCTAssertTrue(app.buttons["openSavedAudio"].waitForExistence(timeout: 4))
        app.buttons["openSavedAudio"].tap()
        app.buttons["savedAudioOptions"].tap()
        app.buttons["Manage Voices"].tap()
        XCTAssertTrue(app.buttons["select-htet-myat"].waitForExistence(timeout: 5))
        app.buttons["closeSavedVoices"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        XCTAssertTrue(menu.isHittable)
    }
    #endif

    func testMenuOpensModels() {
        let app = XCUIApplication()
        app.launch()
        let menu = app.buttons["appMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        XCTAssertEqual(menu.label, "Menu")
        menu.tap()
        XCTAssertEqual(app.buttons["models"].label, "View Models")
        XCTAssertTrue(app.buttons["appInformation"].exists)
        XCTAssertEqual(app.buttons["appInformation"].label, "App Information")
        XCTAssertTrue(app.buttons["clearHistory"].exists)
        XCTAssertTrue(app.buttons["closeSpeechMenu"].exists)
        app.buttons["models"].tap()
        let bar = app.navigationBars["Models"]
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        bar.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["closeSpeechMenu"].waitForExistence(timeout: 5))
        app.buttons["models"].tap()
        XCTAssertTrue(app.navigationBars["Models"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Raj-0.6B"].isHittable)
        for id in ["download-Raj", "download-Nara"] {
            let button = app.buttons[id]
            XCTAssertTrue(button.isHittable)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44)
        }
        XCTAssertTrue(app.staticTexts["Nara SAR"].isHittable)
        XCTAssertTrue(app.staticTexts["Freococo"].isHittable)
        app.buttons["closeModels"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
    }

    #if DEBUG && targetEnvironment(simulator)
    // The debug simulator app stores this fixture in its own temporary directory.
    private func launchCalendarHistory(days: Int, largeText: Bool = false, liveDraft: String? = nil, recorderError: String? = nil) throws -> XCUIApplication {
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
        app.launchEnvironment["MSPEECH_UI_TEST_LIVE_DRAFT"] = liveDraft
        app.launchEnvironment["MSPEECH_UI_TEST_RECORDER_ERROR"] = recorderError
        if largeText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        }
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = String(decoding: try JSONSerialization.data(withJSONObject: entries), as: UTF8.self)
        app.launch()
        return app
    }

    private func noteApp(_ note: [String: Any]) throws -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        let data = try JSONSerialization.data(withJSONObject: [note])
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = String(decoding: data, as: UTF8.self)
        app.launch()
        return app
    }

    func testReaderReusesMBoardVoice() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MSPEECH_TEST_SHOON_INSTALLED"] == "1")
        let source = "မင်္ဂလာပါ။ Hello world. Please read this message aloud."
        let app = try noteApp(["id": UUID().uuidString, "created": 1, "text": source])
        app.buttons["appMenu"].tap()
        app.buttons["manageReadingVoices"].tap()
        XCTAssertFalse(app.buttons["download-shoon"].exists)
        app.buttons["select-shoon"].tap()
        app.buttons["closeReaderVoices"].tap()
        app.buttons["စာကို ကူးယူရန်"].tap()
        app.buttons["openReadAloud"].tap()
        XCTAssertTrue(app.buttons["readerVoice"].label.contains("Shoon"))
        app.buttons["readerPaste"].tap()
        app.buttons["readerPlay"].tap()
        XCTAssertTrue(app.staticTexts["အသံထွက်ဖတ်နေသည်"].waitForExistence(timeout: 40))
        app.buttons["readerStop"].tap()
        app.buttons["readerVoice"].tap()
        app.buttons["Htet Myat"].tap()
        XCTAssertEqual(app.textViews["readerText"].value as? String, source)
    }

    func testReaderPastePauseUndoAndBackNavigation() throws {
        let source = "မင်္ဂလာပါ။ Hello world. Please read this message aloud."
        let app = try noteApp(["id": UUID().uuidString, "created": 1, "text": source])
        app.buttons["စာကို ကူးယူရန်"].tap()
        let reader = app.buttons["openReadAloud"]
        XCTAssertTrue(reader.isHittable)
        XCTAssertEqual(reader.frame.midY, app.buttons["record"].frame.midY, accuracy: 1)
        reader.tap()
        let play = app.buttons["readerPlay"]
        XCTAssertTrue(play.waitForExistence(timeout: 4))
        XCTAssertEqual(play.label, "အသံထွက်ဖတ်ပါ")
        XCTAssertGreaterThanOrEqual(play.frame.height, 44)
        XCTAssertFalse(play.isEnabled)
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        app.buttons["readerPaste"].tap()
        let field = app.textViews["readerText"]
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        XCTAssertEqual(field.value as? String, source)
        play.tap()
        XCTAssertTrue(app.buttons["readerStop"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == 'Pause'")).firstMatch.waitForExistence(timeout: 40))
        XCTAssertTrue(app.staticTexts["အသံထွက်ဖတ်နေသည်"].exists)
        play.tap()
        XCTAssertEqual(play.label, "Resume")
        app.buttons["readerStop"].tap()
        let clear = app.buttons["readerClear"]
        clear.tap()
        XCTAssertFalse(play.isEnabled)
        clear.tap()
        XCTAssertEqual(field.value as? String, source)
        play.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(reader.waitForExistence(timeout: 4))
        XCTAssertEqual(app.staticTexts["transcript"].label, source)
        reader.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["readerStop"].exists)
        XCTAssertEqual(field.value as? String, source)
    }

    func testRecorderPermissionAtAccessibilitySizeOpensSettings() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 1, largeText: true, recorderError: "permission")
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 8))
        record.tap()
        let settings = app.buttons["recorderSettings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 3))
        XCTAssertTrue(settings.isHittable)
        XCTAssertTrue(app.buttons["dismissRecorderNotice"].isHittable)
        settings.tap()
        XCTAssertTrue(XCUIApplication(bundleIdentifier: "com.apple.Preferences").wait(for: .runningForeground, timeout: 8))
        app.activate()
    }

    func testRecorderDiscardRequiresConfirmationAndKeepsSavedNotes() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 1, liveDraft: "မင်္ဂလာပါ။", recorderError: "checkpoint")
        let menu = app.buttons["appMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 8))
        let damaged = app.buttons["Discard Unfinished Recording…"]
        for action in ["Cancel", "Discard"] {
            menu.tap()
            XCTAssertTrue(damaged.waitForExistence(timeout: 3))
            damaged.tap()
            let button = app.alerts.buttons[action]
            XCTAssertTrue(button.waitForExistence(timeout: 3))
            button.tap()
        }
        XCTAssertEqual(app.staticTexts["transcript"].firstMatch.label, "မှတ်တမ်း 0 · 0")
        app.buttons["record"].tap()
        XCTAssertTrue(app.staticTexts["liveTranscript"].waitForExistence(timeout: 4))
        app.buttons["record"].tap()
    }

    func testRecorderUnsavedNoteRecovery() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 1, recorderError: "unsaved")
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 8))
        record.tap()
        let retry = app.buttons["retrySaveTranscript"]
        XCTAssertTrue(retry.waitForExistence(timeout: 4))
        XCTAssertFalse(record.isEnabled)
        XCTAssertLessThan(retry.frame.maxY, record.frame.minY)
        retry.tap()
        XCTAssertTrue(retry.waitForNonExistence(timeout: 3))
        XCTAssertTrue(record.isEnabled)
        XCTAssertEqual(app.staticTexts["transcript"].firstMatch.label, "မင်္ဂလာပါ။")
    }

    func testHistoryRecordingControlAtAccessibilitySize() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 1, largeText: true)
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 8))
        XCTAssertTrue(record.isHittable)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(record.frame))
        app.buttons["appMenu"].tap()
        let info = app.buttons["appInformation"]
        for _ in 0..<5 where !info.exists || !info.isHittable { app.swipeUp() }
        XCTAssertTrue(info.isHittable)
        info.tap()
        for identifier in ["backTapGuide", "backTapTranslationGuide", "mboardGuide", "toolbarTranslationGuide"] {
            XCTAssertFalse(app.buttons[identifier].exists)
        }
    }

    func testOlderNoteOffersOfflineEnglishTranslation() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = """
        [{"id":"\(UUID())","created":90000,"text":"New note"},
         {"id":"\(UUID())","created":1,"text":"Original","refinedText":"မနက်ဖြန် မနက်ကိုးနာရီမှာ တွေ့ကြမယ်။"}]
        """
        app.launch()
        let buttons = app.buttons.matching(identifier: "toggleTranslation")
        let older = buttons.element(boundBy: 1)
        XCTAssertTrue(older.waitForExistence(timeout: 5))
        let source = app.staticTexts.matching(identifier: "transcript").element(boundBy: 1)
        let sourceText = source.label
        XCTAssertEqual(sourceText, "မနက်ဖြန် မနက်ကိုးနာရီမှာ တွေ့ကြမယ်။")
        let result = app.staticTexts["translationResult"]
        let download = app.buttons["download-English"]
        XCTAssertFalse(result.exists)
        older.tap()
        if ProcessInfo.processInfo.environment["MSPEECH_TEST_ENGLISH_INSTALLED"] == "1" {
            if app.buttons["Retry Download"].exists { app.buttons["Retry Download"].tap() }
            XCTAssertTrue(result.waitForExistence(timeout: 45))
            XCTAssertEqual(result.label, "We will meet tomorrow at 9 am.")
            XCTAssertGreaterThan(result.frame.minY, source.frame.maxY)
            XCTAssertFalse(app.buttons["shareTranslation"].exists)
            XCTAssertTrue(app.buttons["copyTranslation"].exists)
        } else if download.waitForExistence(timeout: 3) {
            XCTAssertFalse(result.exists)
            XCTAssertTrue(download.label.contains("266"))
            XCTAssertTrue(app.staticTexts["Translate to English"].exists)
        } else {
            XCTAssertTrue(result.waitForExistence(timeout: 45))
        }
        if app.buttons["Not Now"].exists {
            app.buttons["Not Now"].tap()
        } else {
            XCTAssertEqual(buttons.element(boundBy: 0).label, "Show English translation")
            XCTAssertEqual(older.label, "Hide English translation")
            older.tap()
        }
        XCTAssertFalse(result.exists)
        XCTAssertFalse(download.exists)
        XCTAssertEqual(source.label, sourceText)
        XCTAssertEqual(older.label, "Show English translation")
    }

    func testPinnedLanguageAppliesToNewTranslationsAfterRelaunch() throws {
        guard #available(iOS 18, *) else { throw XCTSkip("Language picker requires iOS 18") }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["MSPEECH_UI_TEST_LANGUAGES"] = "ja,th"
        app.launchEnvironment["MSPEECH_UI_TEST_INSTALLED_LANGUAGES"] = "ja"
        let suffix = "a54829110fb5e663fadd427c13270fde8636060c/aQH2BtbShUjHvywLvCsLC9Z/i+QmU9PP8y2irIy6PAs="
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = """
        [{"id":"\(UUID())","created":90000,"text":"မင်္ဂလာပါ","translations":{
        "en/\(suffix)":"Hello","ja/apple-v1/\(suffix)":"こんにちは"}}]
        """
        app.launch()
        func setDefault(_ name: String) {
            app.buttons["appMenu"].tap()
            app.buttons["Default Translation Language"].tap()
            XCTAssertTrue(app.buttons["Japanese · 日本語"].waitForExistence(timeout: 5))
            if #available(iOS 26, *) {
                XCTAssertEqual(app.buttons["Thai · ไทย"].value as? String, "Apple language download required")
                let japanese = app.buttons["Japanese · 日本語"].value as? String
                XCTAssertTrue(japanese == "Ready offline" || japanese == "Apple languages installed · English model required")
            }
            app.buttons[name].tap()
        }
        setDefault("Japanese · 日本語")
        defer { setDefault("Last Used") }
        let toggle = app.buttons["toggleTranslation"]
        let result = app.staticTexts["translationResult"]
        toggle.tap()
        XCTAssertEqual(result.label, "こんにちは")
        XCTAssertTrue(app.buttons["readTranslation"].exists)
        XCTAssertFalse(app.buttons["saveEnglishAudio"].exists)
        app.buttons["translationLanguage"].tap()
        app.buttons["English"].tap()
        XCTAssertEqual(result.label, "Hello")
        app.terminate()
        app.launch()
        toggle.tap()
        XCTAssertEqual(result.label, "こんにちは")
    }

    func testCancelledNotePackWaitsForRetry() throws {
        guard #available(iOS 18, *) else { throw XCTSkip("Apple Translation requires iOS 18") }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-defaultTranslationLanguage", "ja"]
        app.launchEnvironment["MSPEECH_UI_TEST_CANCEL_PACK"] = "1"
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = """
        [{"id":"\(UUID())","created":90000,"text":"မင်္ဂလာပါ","translations":{"en/a54829110fb5e663fadd427c13270fde8636060c/aQH2BtbShUjHvywLvCsLC9Z/i+QmU9PP8y2irIy6PAs=":"Hello"}}]
        """
        app.launch()
        let toggle = app.buttons["toggleTranslation"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 6))
        toggle.tap()
        let retry = app.buttons["retryTranslation"]
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["ဘာသာပြန်ခြင်း ဆက်မလုပ်ခဲ့ပါ"].exists)
        toggle.tap()
        XCTAssertTrue(retry.waitForNonExistence(timeout: 3))
        toggle.tap()
        XCTAssertTrue(retry.waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["translationResult"].exists)
        retry.tap()
        let result = app.staticTexts["translationResult"]
        XCTAssertTrue(result.waitForExistence(timeout: 4))
        XCTAssertEqual(result.label, "こんにちは")
        XCTAssertEqual(app.staticTexts["transcript"].label, "မင်္ဂလာပါ")
    }

    func testShareUsesSelectedVersionOfOlderNote() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = """
        [{"id":"\(UUID())","created":90000,"text":"Newest note"},
         {"id":"\(UUID())","created":1,"text":"Original phrase","refinedText":"Saved version"}]
        """
        app.launch()
        let actions = app.buttons.matching(identifier: "transcriptActions").element(boundBy: 1)
        let transcript = app.staticTexts.matching(identifier: "transcript").element(boundBy: 1)
        XCTAssertEqual(transcript.label, "Saved version")
        app.buttons.matching(identifier: "transcriptModel").element(boundBy: 1).tap()
        app.buttons["Freococo"].tap()
        let expected = "Original phrase"
        XCTAssertEqual(transcript.label, expected)
        actions.tap()
        app.buttons["Share Text"].tap()
        // Exclude the transcript row, which can remain accessible behind the iPad popover.
        let preview = NSPredicate(format: "label CONTAINS %@ AND identifier != %@", expected, "transcript")
        XCTAssertTrue(app.descendants(matching: .any).matching(preview).firstMatch.waitForExistence(timeout: 8))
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

    #endif

    #if targetEnvironment(simulator)
    func testCancelRajDownloadRestoresDownloadButton() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MSPEECH_TEST_MODEL_DOWNLOAD"] == "1",
                          "Requires a disposable simulator and a live download")
        continueAfterFailure = false
        let app = XCUIApplication()
        func openModels() {
            app.launch()
            let menu = app.buttons["appMenu"]
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: menu)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
            menu.tap()
            app.buttons["models"].tap()
            XCTAssertTrue(app.navigationBars["Models"].waitForExistence(timeout: 5))
        }
        openModels()
        let download = app.buttons["download-Raj"]
        let cancel = app.buttons["cancel-Raj"]
        try XCTSkipUnless(download.exists, "Requires an uninstalled model without an existing download")
        download.tap()
        defer { if cancel.exists && cancel.isHittable { cancel.tap() } }
        let pause = app.buttons["pause-Raj"]
        XCTAssertTrue(pause.waitForExistence(timeout: 4))
        pause.tap()
        let resume = app.buttons["resume-Raj"]
        XCTAssertTrue(resume.waitForExistence(timeout: 4))
        let progress = app.staticTexts["progress-Raj"]
        XCTAssertTrue(progress.label.contains("MB"))
        XCTAssertTrue(progress.label.contains("%"))
        app.terminate()
        openModels()
        XCTAssertTrue(resume.waitForExistence(timeout: 4))
        resume.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 4))
        XCTAssertTrue(cancel.waitForExistence(timeout: 4))
        cancel.tap()
        XCTAssertTrue(download.waitForExistence(timeout: 5))
        XCTAssertFalse(cancel.exists)
    }
    #endif
}

#if DEBUG && targetEnvironment(simulator)
extension DictationTests {
    func testLongNoteEditingAndPlayback() throws {
        let text = "Opening paragraph.\n\n  \n" + String(repeating: "မင်္ဂလာပါ။ ", count: 550)
        let app = try noteApp(["id": UUID().uuidString, "text": text, "created": 90000, "duration": 210, "continuous": true])
        let expand = app.buttons["expandTranscript"]
        XCTAssertTrue(expand.waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["transcript"].label.hasPrefix("Opening paragraph.\nမင်္ဂလာပါ။"))
        expand.tap()
        let line = app.staticTexts["longParagraph-0"]
        XCTAssertTrue(line.waitForExistence(timeout: 4))
        line.press(forDuration: 1)
        let edit = app.buttons["Edit paragraph"]
        XCTAssertTrue(edit.waitForExistence(timeout: 3))
        edit.tap()
        let editor = app.textViews["editTranscript"]
        XCTAssertTrue(editor.waitForExistence(timeout: 4))
        XCTAssertEqual(editor.value as? String, "Opening paragraph.")
        editor.typeText("1")
        let edited = try XCTUnwrap(editor.value as? String)
        app.buttons["Save"].tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 4))
        XCTAssertEqual(line.label, edited)
        app.buttons["readNote"].firstMatch.tap()
        XCTAssertTrue(app.buttons["pauseNote"].firstMatch.waitForExistence(timeout: 6))
        app.buttons["stopNote"].firstMatch.tap()
        XCTAssertTrue(app.buttons["pauseNote"].firstMatch.waitForNonExistence(timeout: 3))
    }

    func testLongNoteLanguageSwitchAndSearch() throws {
        let text = "မင်္ဂလာပါ။\n\nစာကြည့်တိုက်"
        let digest = Data(SHA256.hash(data: Data(text.utf8))).base64EncodedString()
        let suffix = "a54829110fb5e663fadd427c13270fde8636060c/\(digest)"
        let app = try noteApp(["id": UUID().uuidString, "text": text, "created": 90000,
                              "duration": 91, "continuous": true,
                              "translations": ["en/\(suffix)": "Hello.\n\nLibrary",
                                               "fr/apple-v1/\(suffix)": "Bonjour.\n\nBibliothèque"]])
        let open = app.buttons["expandTranscript"]
        XCTAssertTrue(open.waitForExistence(timeout: 6))
        XCTAssertTrue(open.label.contains("Details"))
        XCTAssertFalse(app.buttons["toggleTranslation"].exists)
        XCTAssertFalse(app.buttons["readNote"].exists)
        let cardBottom = open.frame.maxY
        open.tap()
        let translate = app.buttons["toggleFullTranslation"]
        XCTAssertTrue(translate.waitForExistence(timeout: 5))
        XCTAssertEqual(translate.label, "Show English translation")
        let originalFrame = translate.frame
        XCTAssertEqual(originalFrame.width, 44, accuracy: 0.01)
        XCTAssertEqual(originalFrame.height, 44, accuracy: 0.01)
        translate.tap()
        let line = app.staticTexts["longParagraph-1"]
        XCTAssertTrue(app.buttons["readTranslation"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertEqual(line.label, "Library")
        XCTAssertFalse(app.segmentedControls.firstMatch.exists)
        let language = app.buttons["fullTranslationLanguage"]
        XCTAssertFalse(app.buttons["readerModel"].exists)
        XCTAssertEqual(translate.label, "Return to original transcript")
        XCTAssertEqual(translate.frame.midX, originalFrame.midX, accuracy: 1)
        XCTAssertEqual(translate.frame.midY, originalFrame.midY, accuracy: 1)
        if #available(iOS 18, *) {
            language.tap()
            XCTAssertFalse(app.buttons["မြန်မာ (Original)"].exists)
            app.buttons["French · français"].tap()
            XCTAssertEqual(line.label, "Bibliothèque")
        }
        translate.tap()
        XCTAssertTrue(app.buttons["readerModel"].waitForExistence(timeout: 3))
        XCTAssertTrue(language.waitForNonExistence(timeout: 3))
        XCTAssertEqual(line.label, "စာကြည့်တိုက်")
        translate.tap()
        if #available(iOS 18, *) {
            XCTAssertEqual(line.label, "Bibliothèque")
            language.tap()
            app.buttons["English"].tap()
        }
        XCTAssertEqual(line.label, "Library")
        let search = app.textFields["noteSearchText"]
        XCTAssertFalse(search.exists)
        app.buttons["searchNote"].tap()
        XCTAssertTrue(search.waitForExistence(timeout: 4))
        search.typeText("Library")
        XCTAssertFalse(app.staticTexts["longParagraph-0"].exists)
        XCTAssertTrue(line.exists)
        app.buttons["closeNoteSearch"].tap()
        XCTAssertFalse(search.exists)
        XCTAssertTrue(app.staticTexts["longParagraph-0"].waitForExistence(timeout: 3))
        XCTAssertEqual(line.label, "Library")
        app.buttons["closeTranscript"].tap()
        XCTAssertTrue(open.waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["translationResult"].exists)
        XCTAssertFalse(app.buttons["readTranslation"].exists)
        XCTAssertEqual(open.frame.maxY, cardBottom, accuracy: 1)
        open.tap()
        XCTAssertTrue(line.waitForExistence(timeout: 4))
        XCTAssertEqual(line.label, "စာကြည့်တိုက်")
        XCTAssertTrue(app.buttons["readerModel"].exists)
        translate.tap()
        XCTAssertEqual(line.label, "Library")
    }

    func testContinuousRecorderAndUnifiedHistory() throws {
        continueAfterFailure = false
        let text = "လာမယ့်လမှာ သင်တန်းဖွင့်ပါမယ်။\n\nရန်ကုန်မှာ စနေနေ့ မနက် ကိုးနာရီ စပါမယ်။"
        let app = try launchCalendarHistory(days: 1, liveDraft: text)
        let continuous = app.buttons["continuousRecord"]
        XCTAssertTrue(continuous.waitForExistence(timeout: 6))
        continuous.tap()
        let pause = app.buttons["pauseRecording"]
        XCTAssertTrue(pause.waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["elapsedTime"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["speechHeader"].firstMatch.exists)
        let stop = app.buttons["record"]
        XCTAssertTrue(pause.isHittable && stop.isHittable)
        let checkpoint = app.staticTexts["checkpointStatus"]
        XCTAssertTrue(checkpoint.waitForExistence(timeout: 3))
        pause.tap()
        XCTAssertEqual(pause.label, "ဆက်မှတ်ရန်")
        XCTAssertTrue(pause.isHittable && stop.isHittable)
        pause.tap()
        app.buttons["record"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["noteSaved"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["closeTranscript"].exists)
        XCTAssertTrue(app.buttons["transcriptModel"].firstMatch.exists)
        app.buttons["expandTranscript"].firstMatch.tap()
        XCTAssertEqual(app.buttons["closeTranscript"].label, "Done")
        let paragraph = app.staticTexts["longParagraph-1"]
        XCTAssertTrue(paragraph.waitForExistence(timeout: 5))
        XCTAssertEqual(paragraph.label, "ရန်ကုန်မှာ စနေနေ့ မနက် ကိုးနာရီ စပါမယ်။")
        XCTAssertTrue(app.buttons["readNote"].firstMatch.isHittable)
        app.buttons["copyFullTranscript"].tap()
        XCTAssertEqual(app.buttons["copyFullTranscript"].label, "Copied")
        app.buttons["closeTranscript"].tap()
        XCTAssertTrue(app.buttons["expandTranscript"].waitForExistence(timeout: 4))
        XCTAssertEqual(app.staticTexts["transcript"].firstMatch.label, text.replacingOccurrences(of: "\n\n", with: "\n"))
        app.buttons["appMenu"].tap()
        let filter = app.descendants(matching: .any)["filterContinuous"].firstMatch
        XCTAssertEqual(filter.label, "Continuous Notes Only")
        filter.tap()
        XCTAssertTrue(app.buttons["showAllNotes"].waitForExistence(timeout: 3))
        app.buttons["showAllNotes"].tap()
        app.buttons["expandTranscript"].firstMatch.tap()
        XCTAssertTrue(paragraph.waitForExistence(timeout: 3))
        app.buttons["closeTranscript"].tap()
        XCTAssertTrue(continuous.waitForExistence(timeout: 4))
        app.buttons["record"].tap()
        XCTAssertTrue(app.staticTexts["liveTranscript"].waitForExistence(timeout: 4))
        XCTAssertFalse(continuous.exists)
        XCTAssertFalse(pause.exists)
        app.buttons["record"].tap()
        XCTAssertTrue(continuous.waitForExistence(timeout: 4))
    }
}
#endif

#if DEBUG && targetEnvironment(simulator)
extension DictationTests {
    private func recordedNote(continuous: Bool) throws -> XCUIApplication {
        // Leave enough of the 4.65-second clip after seeking for XCTest to locate and tap Pause.
        let sections: [[String: Any]] = [
            ["start": 0, "end": 0.5, "paragraph": true],
            ["start": 0.5, "end": 4.65, "paragraph": true]
        ]
        return try noteApp(["id": UUID().uuidString, "created": 1, "text": "First paragraph\n\nSecond paragraph",
                            "duration": 4.65, "continuous": continuous, "recording": ["sections": sections]])
    }

    func testQuickModelChangesPreserveInlineTranslations() throws {
        func key(_ text: String) -> String {
            "en/a54829110fb5e663fadd427c13270fde8636060c/" + Data(SHA256.hash(data: Data(text.utf8))).base64EncodedString()
        }
        let first = "မင်္ဂလာပါ"
        let second = "နေကောင်းလား"
        let app = try noteApp(["id": UUID().uuidString, "created": 1, "text": first, "refinedText": second,
                               "translations": [key(first): "Hello", key(second): "How are you?"]])
        let model = app.buttons["transcriptModel"]
        let toggle = app.buttons["toggleTranslation"]
        XCTAssertTrue(model.waitForExistence(timeout: 6))
        XCTAssertEqual(model.value as? String, "Raj-0.6B")
        XCTAssertEqual(model.frame.midY, toggle.frame.midY, accuracy: 2)
        XCTAssertEqual(toggle.label, "Show English translation")
        XCTAssertEqual(toggle.frame.width, 44, accuracy: 0.01)
        XCTAssertEqual(toggle.frame.height, 44, accuracy: 0.01)
        toggle.tap()
        let translation = app.staticTexts["translationResult"]
        XCTAssertEqual(translation.label, "How are you?")
        XCTAssertEqual(toggle.label, "Hide English translation")
        model.tap()
        app.buttons["Freococo"].tap()
        XCTAssertEqual(translation.label, "Hello")
        XCTAssertEqual(app.staticTexts["transcript"].label, first)
        model.tap()
        app.buttons["Raj-0.6B"].tap()
        XCTAssertEqual(translation.label, "How are you?")
        app.buttons["closeTranslation"].tap()
        XCTAssertFalse(translation.exists)
        XCTAssertEqual(app.staticTexts["transcript"].label, second)
    }

    func testOriginalPlaybackSearchAndEdit() throws {
        let app = try recordedNote(continuous: true)
        app.buttons["expandTranscript"].tap()
        XCTAssertTrue(app.buttons["editLongNote"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["readNote"].exists)
        let waveform = app.buttons["playFullOriginal"]
        XCTAssertTrue(waveform.wait(for: \.isHittable, toEqual: true, timeout: 4))
        waveform.tap()
        XCTAssertTrue(app.buttons["stopOriginal"].waitForExistence(timeout: 3))
        app.buttons["stopOriginal"].tap()
        app.buttons["searchNote"].tap()
        let field = app.textFields["noteSearchText"]
        field.tap()
        field.typeText("Second")
        let line = app.descendants(matching: .any)["longParagraph-1"].firstMatch
        line.tap()
        let pause = app.buttons["pauseOriginal"]
        XCTAssertTrue(pause.waitForExistence(timeout: 3))
        pause.tap()
        XCTAssertTrue(line.isSelected)
        app.buttons["closeNoteSearch"].tap()
        app.buttons["editLongNote"].tap()
        let play = app.buttons["Play Original"]
        XCTAssertTrue(play.waitForExistence(timeout: 4))
        XCTAssertGreaterThanOrEqual(play.frame.height, 43.99)
        XCTAssertTrue(play.isHittable)
        play.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 3))
        pause.tap()
        app.buttons["stopOriginal"].tap()
        XCTAssertTrue(play.waitForExistence(timeout: 3))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(waveform.waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["readNote"].exists)
        waveform.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 3))
        app.buttons["stopOriginal"].tap()
    }

    func testOriginalRecordingSettingsAndDeletion() throws {
        let app = try recordedNote(continuous: false)
        app.buttons["appMenu"].tap()
        app.buttons["originalRecordings"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["7 days"].firstMatch.waitForExistence(timeout: 4))
        app.descendants(matching: .any)["7 days"].firstMatch.tap()
        app.descendants(matching: .any)["Off"].firstMatch.tap()
        app.buttons["closeRecordings"].tap()
        app.buttons["playOriginal"].tap()
        let pause = app.buttons["pauseOriginal"]
        XCTAssertTrue(pause.waitForExistence(timeout: 3))
        pause.tap()
        app.buttons["transcriptActions"].tap()
        XCTAssertTrue(app.buttons["Delete Recording…"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Share Text"].exists)
        XCTAssertTrue(app.buttons["Save as Audio"].exists)
        XCTAssertTrue(app.buttons["Share Original Recording"].exists)
        XCTAssertTrue(app.buttons["Delete Note…"].exists)
        let order = ["Edit", "Share Text", "Save as Audio", "Share Original Recording", "Delete Recording…", "Delete Note…"]
        for (first, next) in zip(order, order.dropFirst()) {
            XCTAssertLessThan(app.buttons[first].frame.midY, app.buttons[next].frame.midY)
        }
        XCTAssertFalse(app.buttons["Read Aloud"].exists)
        app.buttons["Delete Recording…"].tap()
        app.alerts.buttons["Delete Recording"].tap()
        XCTAssertTrue(app.buttons["readNote"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["playOriginal"].exists)
        XCTAssertFalse(pause.exists)
        XCTAssertTrue(app.staticTexts["transcript"].label.contains("First paragraph"))
    }
}
#endif

extension DictationTests {
    func testWideHistorySelectsAndReadsTheLiveNote() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 3)
        let summaries = app.buttons.matching(identifier: "noteSummary")
        let first = summaries.element(boundBy: 0)
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        let text = app.staticTexts["transcript"]
        XCTAssertLessThan(first.frame.maxX, text.frame.minX)
        XCTAssertEqual(text.label, "မှတ်တမ်း 0 · 0")
        summaries.element(boundBy: 1).tap()
        XCTAssertEqual(text.label, "မှတ်တမ်း 1 · 0")
        XCTAssertTrue(app.buttons["transcriptModel"].isHittable)
        app.buttons["transcriptActions"].tap()
        app.buttons["Delete Note…"].tap()
        app.alerts.buttons["Delete"].tap()
        XCTAssertEqual(text.label, "မှတ်တမ်း 0 · 0")
    }

    func testReaderSavesAndReplaysAudio() throws {
        let app = try noteApp(["id": UUID().uuidString, "created": 1, "text": "Hello, welcome to MSpeech."])
        app.buttons["စာကို ကူးယူရန်"].tap()
        app.buttons["openReadAloud"].tap()
        XCTAssertFalse(app.buttons["saveAudio"].isEnabled)
        app.buttons["readerPaste"].tap()
        app.buttons["saveAudio"].tap()
        XCTAssertEqual(app.buttons["saveAudio"].label, "Saved")
        XCTAssertFalse(app.buttons["readerStop"].exists)
        app.buttons["appMenu"].tap()
        app.buttons["openSavedAudio"].tap()
        let ready = app.staticTexts.matching(identifier: "savedAudioReady").firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: 45))
        app.buttons.matching(identifier: "playSavedAudio").firstMatch.tap()
        XCTAssertTrue(app.buttons["pauseOriginal"].waitForExistence(timeout: 5))
        app.buttons["stopOriginal"].tap()
        app.buttons.matching(identifier: "savedAudioMenu").firstMatch.tap()
        app.buttons["Share Audio"].tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 6)
                      || app.buttons["Save to Files"].exists)
    }

    func testSaveLongNoteWithOriginalRecording() throws {
        let app = try recordedNote(continuous: true)
        app.buttons["expandTranscript"].tap()
        app.buttons["noteAudioMenu"].tap()
        XCTAssertTrue(app.buttons["Share Original Recording"].exists)
        app.buttons["saveNoteAudio"].tap()
        app.buttons["confirmSaveAudio"].tap()
        app.buttons["closeTranscript"].tap()
        app.buttons["appMenu"].tap()
        app.buttons["openSavedAudio"].tap()
        XCTAssertTrue(app.buttons.matching(identifier: "playSavedAudio").firstMatch.waitForExistence(timeout: 5))
    }
}
