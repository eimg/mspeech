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
        captureNote(app, "Speech menu")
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
        let menuImage = XCTAttachment(screenshot: app.screenshot())
        menuImage.name = "Home menu"
        menuImage.lifetime = .keepAlways
        add(menuImage)
        XCTAssertTrue(app.buttons["closeSpeechMenu"].exists)
        app.buttons["models"].tap()
        let bar = app.navigationBars["Models"]
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        bar.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["closeSpeechMenu"].waitForExistence(timeout: 5))
        app.buttons["models"].tap()
        XCTAssertTrue(app.navigationBars["Models"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Raj-0.6B"].isHittable)
        XCTAssertTrue(app.staticTexts["Recommended"].isHittable)
        XCTAssertTrue(app.staticTexts["847.4 MB"].isHittable)
        for id in ["download-Raj", "download-Nara"] {
            let button = app.buttons[id]
            XCTAssertTrue(button.isHittable)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44)
        }
        XCTAssertTrue(app.staticTexts["Nara SAR"].isHittable)
        XCTAssertTrue(app.staticTexts["Freococo"].isHittable)
        let card = XCTAttachment(screenshot: app.screenshot())
        card.name = "Speech models"
        card.lifetime = .keepAlways
        add(card)
        app.buttons["closeModels"].tap()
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
        for identifier in ["backTapGuide", "backTapTranslationGuide", "mboardGuide", "toolbarTranslationGuide"] {
            XCTAssertFalse(app.buttons[identifier].exists)
        }
        let copy = app.buttons["copySupportEmail"]
        scrollTo(copy)
        XCTAssertEqual(copy.label, "Copy Email Address")
        copy.tap()
        XCTAssertEqual(copy.label, "Email Address Copied")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == 'Copy Email Address'"))
            .firstMatch.waitForExistence(timeout: 5))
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
        XCTAssertTrue(policyText.contains("Shared English model"))
        XCTAssertFalse(policyText.contains("Dictate with MBoard"))
        XCTAssertFalse(policyText.contains("ကိုယ်ရေး"))
        app.navigationBars["Privacy Policy"].buttons.firstMatch.tap()
        app.buttons["credits"].tap()
        app.buttons["Apache License 2.0"].tap()
        XCTAssertTrue(app.textViews["document-Model-LICENSE"].waitForExistence(timeout: 5))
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

    func testEditSelectedVersionAndCancel() throws {
        let app = try noteApp(["id": UUID().uuidString, "created": 1, "text": "Original", "refinedText": "Second"])
        app.buttons["transcriptActions"].tap()
        app.buttons["Edit"].tap()
        let editor = app.textViews["editTranscript"]
        XCTAssertEqual(editor.value as? String, "Second")
        XCTAssertFalse(app.buttons["Save"].isEnabled)
        editor.typeText("1")
        let edited = try XCTUnwrap(editor.value as? String)
        app.buttons["Cancel"].tap()
        app.buttons["Keep Editing"].tap()
        app.buttons["Save"].tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 4))
        XCTAssertEqual(app.staticTexts["transcript"].label, edited)
        app.buttons["transcriptModel"].tap()
        app.buttons["Freococo"].tap()
        XCTAssertEqual(app.staticTexts["transcript"].label, "Original")
    }

    func testReaderMenuAndSwipeBackToEmptyRecorder() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 0)
        let reader = app.buttons["openReadAloud"]
        XCTAssertTrue(reader.waitForExistence(timeout: 8))
        XCTAssertEqual(reader.label, "အသံထွက်ဖတ်ရန်")
        reader.tap()
        XCTAssertTrue(app.textViews["readerText"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["record"].exists)
        app.buttons["appMenu"].tap()
        let voices = app.buttons["manageReadingVoices"]
        XCTAssertTrue(voices.waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["clearHistory"].exists)
        voices.tap()
        app.buttons["closeReaderVoices"].tap()
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        edge.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)))
        XCTAssertTrue(app.buttons["record"].waitForExistence(timeout: 4))
        XCTAssertTrue(reader.isHittable)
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
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "MSpeech reader"
        shot.lifetime = .keepAlways
        add(shot)
        play.tap()
        XCTAssertTrue(app.buttons["readerStop"].waitForExistence(timeout: 5))
        let preparing = XCTAttachment(screenshot: app.screenshot())
        preparing.name = "Reader preparing"
        preparing.lifetime = .keepAlways
        add(preparing)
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

    func testNotePlaybackAndCachedTranslation() throws {
        let source = "မင်္ဂလာပါ။ ဒီနေ့ ရုံးမသွားဘူး။"
        let digest = Data(SHA256.hash(data: Data(source.utf8))).base64EncodedString()
        let app = try noteApp(["id": UUID().uuidString, "created": 1, "text": source,
                               "translations": ["en/a54829110fb5e663fadd427c13270fde8636060c/\(digest)": "Hello. I won't go to work today."]])
        app.buttons["readNote"].tap()
        XCTAssertTrue(app.buttons["pauseNote"].waitForExistence(timeout: 5))
        let preparing = XCTAttachment(screenshot: app.screenshot())
        preparing.name = "Note preparing"
        preparing.lifetime = .keepAlways
        add(preparing)
        app.buttons["pauseNote"].tap()
        XCTAssertEqual(app.staticTexts["noteSpeechStatus"].label, "Paused")
        app.buttons["toggleTranslation"].tap()
        app.buttons["readTranslation"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == 'အသံထွက်ဖတ်နေသည်'"))
            .firstMatch.waitForExistence(timeout: 40))
        app.buttons["toggleTranslation"].tap()
        XCTAssertTrue(app.buttons["stopNote"].waitForNonExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["transcript"].label, source)
    }

    func testRecorderToastOverHistory() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 2, liveDraft: "စမ်းသပ်ချက်")
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 8))
        let original = record.frame
        record.tap()
        XCTAssertTrue(app.staticTexts["liveTranscript"].waitForExistence(timeout: 5))
        record.tap()
        let toast = app.staticTexts["recorderNotice"]
        XCTAssertTrue(toast.waitForExistence(timeout: 2))
        XCTAssertTrue(toast.label.contains("စကားသံ မကြားရပါ"))
        XCTAssertGreaterThan(toast.frame.minY, app.navigationBars.firstMatch.frame.maxY)
        XCTAssertLessThan(toast.frame.maxY, app.frame.midY)
        XCTAssertEqual(record.frame, original)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "No speech over history"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertTrue(toast.waitForNonExistence(timeout: 6))
        XCTAssertEqual(record.frame, original)
    }

    func testRecorderPermissionToast() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 0, recorderError: "permission")
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 8))
        let original = record.frame
        record.tap()
        let settings = app.buttons["recorderSettings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 3))
        XCTAssertLessThan(settings.frame.maxY, original.minY)
        XCTAssertEqual(record.frame, original)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Microphone permission"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertFalse(settings.waitForNonExistence(timeout: 5))
        app.buttons["dismissRecorderNotice"].tap()
        XCTAssertTrue(settings.waitForNonExistence(timeout: 2))
        XCTAssertEqual(record.frame, original)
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
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Permission with large text"
        shot.lifetime = .keepAlways
        add(shot)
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

    func testHistoryScrollsPastMicrophone() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 3)
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 8))
        let header = app.navigationBars.firstMatch.descendants(matching: .any)["speechHeader"].firstMatch
        XCTAssertTrue(header.exists)
        let initialHeader = header.frame
        let position = record.frame
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Centered history controls"
        shot.lifetime = .keepAlways
        add(shot)

        let last = app.staticTexts["မှတ်တမ်း 2 · 7"]
        for _ in 0..<8 {
            if last.isHittable && last.frame.maxY < record.frame.minY { break }
            app.swipeUp()
        }
        XCTAssertTrue(last.isHittable)
        XCTAssertLessThan(last.frame.maxY, record.frame.minY)
        XCTAssertEqual(header.frame, initialHeader)
        let scrolled = XCTAttachment(screenshot: app.screenshot())
        scrolled.name = "MSpeech scrolled header"
        scrolled.lifetime = .keepAlways
        add(scrolled)
        XCTAssertEqual(record.frame, position)
        XCTAssertTrue(record.isHittable)
    }

    func testCircularRecordingControlAndLiveDraft() throws {
        continueAfterFailure = false
        let text = "မင်္ဂလာပါ။ ဒီနေ့ ရာသီဥတု သာယာပါတယ်။"
        let app = try launchCalendarHistory(days: 1, liveDraft: text)
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 8))
        let idle = record.frame
        XCTAssertEqual(idle.width, idle.height, accuracy: 1)
        let infinite = app.buttons["continuousRecord"]
        let reader = app.buttons["openReadAloud"]
        XCTAssertEqual(idle.width, 96, accuracy: 1)
        XCTAssertEqual(infinite.frame.width, 48, accuracy: 1)
        XCTAssertEqual(reader.frame.size, infinite.frame.size)
        XCTAssertEqual(reader.frame.midY, idle.midY, accuracy: 1)
        XCTAssertEqual(infinite.frame.midY, idle.midY, accuracy: 1)
        XCTAssertLessThan(reader.frame.maxX, idle.minX)
        XCTAssertLessThan(idle.maxX, infinite.frame.minX)
        XCTAssertEqual(reader.frame.union(infinite.frame).midX, idle.midX, accuracy: 1)
        XCTAssertEqual(idle.midX, app.frame.midX, accuracy: 2)
        XCTAssertEqual(infinite.label, "ဆက်တိုက် မှတ်ရန်")
        XCTAssertEqual(record.label, "တို့ပြီး ပြောပါ")
        record.tap()
        let draft = app.staticTexts["liveTranscript"]
        XCTAssertTrue(draft.waitForExistence(timeout: 5))
        XCTAssertEqual(draft.label, text)
        XCTAssertEqual(record.label, "အသံသွင်းခြင်း ရပ်ရန်")
        XCTAssertFalse(app.buttons["appMenu"].exists)
        XCTAssertFalse(app.buttons["openReadAloud"].exists)
        XCTAssertFalse(app.segmentedControls.firstMatch.exists)
        XCTAssertFalse(infinite.exists)
        XCTAssertEqual(record.frame.midX, app.frame.midX, accuracy: 2)
        XCTAssertGreaterThanOrEqual(draft.frame.minY - app.navigationBars.firstMatch.frame.maxY, 20)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Live draft and waveform"
        shot.lifetime = .keepAlways
        add(shot)
        record.tap()
        XCTAssertTrue(draft.waitForNonExistence(timeout: 5))
        XCTAssertEqual(record.label, "တို့ပြီး ပြောပါ")
    }

    func testHistoryRecordingControlAtAccessibilitySize() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 1, largeText: true)
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 8))
        XCTAssertTrue(record.isHittable)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(record.frame))
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Accessibility layout"
        shot.lifetime = .keepAlways
        add(shot)
        app.buttons["appMenu"].tap()
        let info = app.buttons["appInformation"]
        for _ in 0..<5 where !info.exists || !info.isHittable { app.swipeUp() }
        XCTAssertTrue(info.isHittable)
        info.tap()
        for identifier in ["backTapGuide", "backTapTranslationGuide", "mboardGuide", "toolbarTranslationGuide"] {
            XCTAssertFalse(app.buttons[identifier].exists)
        }
        let copy = app.buttons["copySupportEmail"]
        for _ in 0..<5 where !copy.isHittable { app.swipeUp() }
        XCTAssertTrue(copy.isHittable)
        let email = app.descendants(matching: .any)["supportEmail"].firstMatch
        XCTAssertTrue(email.isHittable)
        XCTAssertLessThan(email.frame.height, 200)
        XCTAssertLessThanOrEqual(email.frame.maxX, copy.frame.minX)
        let support = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        support.name = "Accessibility layout email"
        support.lifetime = .keepAlways
        add(support)
    }

    func testEmptyRecorderAndLandscapeStop() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 0, liveDraft: "မင်္ဂလာပါ")
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 8))
        XCTAssertEqual(record.frame.width, 132, accuracy: 1)
        let continuous = app.buttons["continuousRecord"]
        let reader = app.buttons["openReadAloud"]
        XCTAssertEqual(continuous.frame.width, 52, accuracy: 1)
        XCTAssertEqual(reader.frame.size, continuous.frame.size)
        XCTAssertEqual(reader.frame.midX, record.frame.midX, accuracy: 1)
        XCTAssertLessThan(reader.frame.maxY, record.frame.minY)
        XCTAssertEqual(continuous.frame.midX, record.frame.midX, accuracy: 1)
        XCTAssertLessThan(record.frame.maxY, continuous.frame.minY)
        XCTAssertEqual(record.frame.midX, app.windows.firstMatch.frame.midX, accuracy: 2)
        XCTAssertEqual(record.frame.midY, reader.frame.union(continuous.frame).midY, accuracy: 1)
        XCTAssertFalse(app.staticTexts["တို့ပြီး ပြောပါ"].exists)
        XCTAssertFalse(app.segmentedControls.firstMatch.exists)
        XCTAssertTrue(app.buttons["openReadAloud"].isHittable)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Empty recorder"
        shot.lifetime = .keepAlways
        add(shot)

        record.tap()
        XCTAssertTrue(app.staticTexts["liveTranscript"].waitForExistence(timeout: 5))
        let original = XCUIDevice.shared.orientation
        addTeardownBlock { XCUIDevice.shared.orientation = original }
        XCUIDevice.shared.orientation = .landscapeLeft
        let landscape = NSPredicate { _, _ in app.frame.width > app.frame.height }
        expectation(for: landscape, evaluatedWith: app)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(record.isHittable)
        XCTAssertEqual(record.frame.width, 96, accuracy: 1)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(record.frame))
        let landscapeShot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        landscapeShot.name = "Landscape stop"
        landscapeShot.lifetime = .keepAlways
        add(landscapeShot)
        record.tap()
        XCTAssertTrue(app.staticTexts["liveTranscript"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(record.label, "တို့ပြီး ပြောပါ")
    }

    func testBusyDraftKeepsControlsDisabled() {
        let app = XCUIApplication()
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = "[]"
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIBING"] = "မင်္ဂလာပါ"
        app.launch()
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 5))
        XCTAssertEqual(record.label, "စာပြောင်းနေသည်…")
        XCTAssertFalse(record.isEnabled)
        XCTAssertFalse(app.buttons["appMenu"].exists)
        XCTAssertFalse(app.buttons["openReadAloud"].exists)
        XCTAssertEqual(record.frame.width, 96, accuracy: 1)
        XCTAssertTrue(app.staticTexts["liveTranscript"].isHittable)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Busy draft"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testTranslationModelManagement() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["appMenu"].tap()
        app.buttons["models"].tap()
        XCTAssertTrue(app.navigationBars["Models"].waitForExistence(timeout: 5))
        let title = app.staticTexts["Burmese → English"]
        if !title.isHittable { app.swipeUp() }
        XCTAssertTrue(title.isHittable)
        XCTAssertTrue(app.links["freococo/MyanmarTranslator-210M-Pro"].exists)
        XCTAssertFalse(app.staticTexts["Available offline"].exists)
        let options = app.buttons["options-English"]
        let remove = app.buttons["remove-English"]
        XCTAssertFalse(remove.exists)
        if options.exists {
            XCTAssertGreaterThanOrEqual(options.frame.height, 44)
            options.tap()
            XCTAssertFalse(app.buttons["Model Details"].exists)
            XCTAssertFalse(app.buttons["toggle-English"].exists)
            XCTAssertTrue(remove.waitForExistence(timeout: 3))
            remove.tap()
            XCTAssertTrue(app.alerts.buttons["Remove"].waitForExistence(timeout: 3))
            app.alerts.buttons["Cancel"].tap()
            XCTAssertTrue(options.isHittable)
            #if targetEnvironment(simulator)
            if ProcessInfo.processInfo.environment["MSPEECH_TEST_REMOVE_ENGLISH_FIXTURE"] == "1" {
                options.tap()
                remove.tap()
                app.alerts.buttons["Remove"].tap()
                XCTAssertTrue(app.buttons["download-English"].waitForExistence(timeout: 3))
            }
            #endif
        } else if app.buttons["download-English"].exists {
            XCTAssertTrue(app.buttons["download-English"].isHittable)
            XCTAssertGreaterThanOrEqual(app.buttons["download-English"].frame.height, 44)
        }
        let card = XCTAttachment(screenshot: app.screenshot())
        card.name = "Translation models"
        card.lifetime = .keepAlways
        add(card)
        app.buttons["closeModels"].tap()
        XCTAssertTrue(app.buttons["record"].isHittable)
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
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Inline English"
        shot.lifetime = .keepAlways
        add(shot)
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

    func testLongTranscriptExpandsWithoutTranslation() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let source = String(repeating: "မနက်ဖြန် မနက်ကိုးနာရီမှာ တွေ့ကြမယ်။ ", count: 12) + "ပြီးပါပြီ။"
        let digest = Data(SHA256.hash(data: Data(source.utf8))).base64EncodedString()
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = """
        [{"id":"\(UUID())","created":90000,"text":"\(source)","translations":{
        "en/a54829110fb5e663fadd427c13270fde8636060c/\(digest)":"We will meet tomorrow at 9 am."}}]
        """
        app.launch()
        let expand = app.buttons["expandTranscript"]
        XCTAssertTrue(expand.waitForExistence(timeout: 5))
        let height = app.staticTexts["transcript"].frame.height
        expand.tap()
        let full = app.staticTexts["fullTranscript"]
        XCTAssertTrue(full.waitForExistence(timeout: 3))
        XCTAssertEqual(full.label, source)
        XCTAssertGreaterThan(full.frame.height, height)
        XCTAssertFalse(app.staticTexts["fullTranslation"].exists)
        XCTAssertTrue(app.buttons["toggleFullTranslation"].isHittable)
        app.buttons["copyFullTranscript"].tap()
        XCTAssertEqual(app.buttons["copyFullTranscript"].label, "Copied")
        XCTAssertLessThan(app.buttons["closeTranscript"].frame.maxX, app.buttons["toggleFullTranslation"].frame.minX)
        app.buttons["toggleFullTranslation"].tap()
        let translated = app.staticTexts["fullTranslation"]
        XCTAssertTrue(translated.waitForExistence(timeout: 3))
        XCTAssertTrue(translated.isHittable)
        app.buttons["closeTranscript"].tap()
        XCTAssertTrue(app.staticTexts["translationResult"].waitForExistence(timeout: 3))
        XCTAssertTrue(expand.waitForExistence(timeout: 3))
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
        app.buttons["translationLanguage"].tap()
        app.buttons["English"].tap()
        XCTAssertEqual(result.label, "Hello")
        app.terminate()
        app.launch()
        toggle.tap()
        XCTAssertEqual(result.label, "こんにちは")
    }

    func testLongTranslationExpandsAndSharesLanguageSelection() throws {
        guard #available(iOS 18, *) else { throw XCTSkip("Language picker requires iOS 18") }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["MSPEECH_UI_TEST_LANGUAGES"] = "ja,th,zh-Hans,ko,fr,de"
        let suffix = "a54829110fb5e663fadd427c13270fde8636060c/aQH2BtbShUjHvywLvCsLC9Z/i+QmU9PP8y2irIy6PAs="
        let translation = String(repeating: "こんにちは。", count: 28) + "お元気ですか。"
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = """
        [{"id":"\(UUID())","created":90000,"text":"မင်္ဂလာပါ","translations":{
        "en/\(suffix)":"Hello","ja/apple-v1/\(suffix)":"\(translation)"}}]
        """
        app.launch()
        let expand = app.buttons["expandTranscript"]
        app.buttons["toggleTranslation"].tap()
        let result = app.staticTexts["translationResult"]
        XCTAssertTrue(result.waitForExistence(timeout: 3))
        XCTAssertFalse(expand.exists)
        app.buttons["translationLanguage"].tap()
        app.buttons["Japanese · 日本語"].tap()
        XCTAssertTrue(expand.waitForExistence(timeout: 3))
        let height = result.frame.height
        expand.tap()
        let full = app.staticTexts["fullTranslation"]
        XCTAssertTrue(full.waitForExistence(timeout: 3))
        XCTAssertEqual(full.label, translation)
        XCTAssertGreaterThan(full.frame.height, height)
        app.buttons["fullTranslationLanguage"].tap()
        XCTAssertTrue(app.buttons["Korean · 한국어"].exists)
        XCTAssertTrue(app.buttons["More Languages"].exists)
        app.buttons["English"].tap()
        XCTAssertEqual(full.label, "Hello")
        app.buttons["closeTranscript"].tap()
        XCTAssertTrue(result.waitForExistence(timeout: 3))
        XCTAssertEqual(result.label, "Hello")
        XCTAssertFalse(expand.exists)
    }

    func testSavedTranslationCanBeCopiedAndCollapsed() {
        continueAfterFailure = false
        let app = XCUIApplication()
        // Pinned English pack revision and SHA-256 of the source text.
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = """
        [{"id":"\(UUID())","created":90000,"text":"မင်္ဂလာပါ","translations":{"en/a54829110fb5e663fadd427c13270fde8636060c/aQH2BtbShUjHvywLvCsLC9Z/i+QmU9PP8y2irIy6PAs=":"Hello"}}]
        """
        app.launch()
        let toggle = app.buttons["toggleTranslation"]
        toggle.tap()
        let result = app.staticTexts["translationResult"]
        XCTAssertTrue(result.waitForExistence(timeout: 3))
        XCTAssertEqual(result.label, "Hello")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Saved translation"
        shot.lifetime = .keepAlways
        add(shot)
        let copy = app.buttons["copyTranslation"]
        copy.tap()
        XCTAssertEqual(copy.label, "Copied")
        app.buttons["closeTranslation"].tap()
        XCTAssertFalse(result.exists)
        XCTAssertEqual(app.staticTexts["transcript"].label, "မင်္ဂလာပါ")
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

    func testTranslationLanguagePickerAndRememberedTarget() throws {
        guard #available(iOS 18, *) else { throw XCTSkip("Apple Translation requires iOS 18") }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["MSPEECH_UI_TEST_LANGUAGES"] = "ja,th,zh-Hans,zh-Hant,ko,fr,de"
        let suffix = "a54829110fb5e663fadd427c13270fde8636060c/aQH2BtbShUjHvywLvCsLC9Z/i+QmU9PP8y2irIy6PAs="
        app.launchEnvironment["MSPEECH_UI_TEST_TRANSCRIPTS"] = """
        [{"id":"\(UUID())","created":90000,"text":"မင်္ဂလာပါ","translations":{
        "en/\(suffix)":"Hello","ja/apple-v1/\(suffix)":"こんにちは",
        "th/apple-v1/\(suffix)":"สวัสดี","zh-Hans/apple-v1/\(suffix)":"简体",
        "zh-Hant/apple-v1/\(suffix)":"繁體",
        "ko/apple-v1/\(suffix)":"안녕하세요","fr/apple-v1/\(suffix)":"Bonjour"}}]
        """
        app.launch()
        let toggle = app.buttons["toggleTranslation"]
        let language = app.buttons["translationLanguage"]
        let result = app.staticTexts["translationResult"]
        toggle.tap()
        XCTAssertTrue(language.waitForExistence(timeout: 5))
        for (title, expected) in [("Japanese · 日本語", "こんにちは"), ("Thai · ไทย", "สวัสดี"),
                                  ("Korean · 한국어", "안녕하세요")] {
            language.tap()
            if expected == "こんにちは" {
                let menu = XCTAttachment(screenshot: app.screenshot())
                menu.name = "Translation languages"
                menu.lifetime = .keepAlways
                add(menu)
            }
            app.buttons[title].tap()
            XCTAssertEqual(result.label, expected)
            XCTAssertFalse(app.buttons["download-English"].exists)
            XCTAssertTrue(app.buttons["copyTranslation"].isHittable)
        }
        for (title, expected) in [("Simplified Chinese · 简体中文", "简体"), ("Traditional Chinese · 繁體中文", "繁體")] {
            language.tap()
            XCTAssertFalse(app.buttons["Simplified Chinese · 简体中文"].exists)
            XCTAssertFalse(app.buttons["Traditional Chinese · 繁體中文"].exists)
            app.buttons["More Languages"].tap()
            app.buttons[title].tap()
            XCTAssertEqual(result.label, expected)
        }
        language.tap()
        app.buttons["More Languages"].tap()
        XCTAssertTrue(app.buttons["Traditional Chinese · 繁體中文"].exists)
        app.buttons["French · français"].tap()
        XCTAssertEqual(result.label, "Bonjour")
        toggle.tap()
        app.terminate()
        app.launch()
        toggle.tap()
        XCTAssertTrue(result.waitForExistence(timeout: 4))
        XCTAssertEqual(result.label, "Bonjour")
        language.tap()
        XCTAssertTrue(app.buttons["French · français"].exists)
        XCTAssertTrue(app.buttons["Korean · 한국어"].exists)
        app.buttons["English"].tap()
        XCTAssertEqual(result.label, "Hello")
    }

    func testShareUsesSavedAlternativeOfOlderNote() {
        checkOlderNoteShare(switchToOriginal: false)
    }

    func testShareUsesSelectedVersionOfOlderNote() {
        checkOlderNoteShare(switchToOriginal: true)
    }

    private func checkOlderNoteShare(switchToOriginal: Bool) {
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
        if switchToOriginal {
            app.buttons.matching(identifier: "transcriptModel").element(boundBy: 1).tap()
            app.buttons["Freococo"].tap()
        }
        let expected = switchToOriginal ? "Original phrase" : "Saved version"
        XCTAssertEqual(transcript.label, expected)
        actions.tap()
        app.buttons["Share Text"].tap()
        // Exclude the transcript row, which can remain accessible behind the iPad popover.
        let preview = NSPredicate(format: "label CONTAINS %@ AND identifier != %@", expected, "transcript")
        XCTAssertTrue(app.descendants(matching: .any).matching(preview).firstMatch.waitForExistence(timeout: 8))
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Share " + expected
        shot.lifetime = .keepAlways
        add(shot)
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

    func testCalendarAtAccessibilitySizeRestoresRecorderOnClose() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 7, largeText: true)
        let record = app.buttons["record"]
        XCTAssertTrue(record.waitForExistence(timeout: 8))
        let original = record.frame
        app.buttons["historyCalendar"].tap()
        let close = app.buttons["closeHistoryCalendar"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertEqual(close.label, "ပိတ်ရန်")
        if UIDevice.current.userInterfaceIdiom == .phone {
            XCTAssertLessThan(close.frame.midY, app.frame.height * 0.25)
        }
        app.buttons["previousHistoryMonth"].tap()
        let days = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'calendarDay-'"))
        XCTAssertEqual(days.count, 6)
        XCTAssertGreaterThan(days.firstMatch.frame.width, 200)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Calendar at accessibility size"
        shot.lifetime = .keepAlways
        add(shot)
        close.tap()
        XCTAssertTrue(record.waitForExistence(timeout: 5))
        XCTAssertTrue(record.isHittable)
        XCTAssertEqual(record.frame, original)

        app.buttons["historyCalendar"].tap()
        app.buttons["previousHistoryMonth"].tap()
        let target = days.firstMatch
        let dayID = target.identifier.replacingOccurrences(of: "calendarDay-", with: "historyDay-")
        target.tap()
        XCTAssertTrue(app.descendants(matching: .any)[dayID].waitForExistence(timeout: 5))
        XCTAssertTrue(record.isHittable)
    }

    func testJumpToSavedDay() throws {
        let app = try launchCalendarHistory(days: 7)
        let button = app.buttons["historyCalendar"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        let bar = app.navigationBars.firstMatch
        let brand = bar.descendants(matching: .any)["speechHeader"].firstMatch
        XCTAssertLessThan(brand.frame.maxX, button.frame.minX)
        XCTAssertFalse(bar.buttons["openReadAloud"].exists)
        XCTAssertLessThan(button.frame.midX, bar.buttons["appMenu"].frame.midX)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "History toolbar"
        shot.lifetime = .keepAlways
        add(shot)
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
    func testSpeechModelMenuWithTemporaryRajDownload() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MSPEECH_TEST_REMOVE_RAJ_FIXTURE"] == "1",
                          "Requires a disposable Raj download in the simulator")
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        app.buttons["appMenu"].tap()
        app.buttons["models"].tap()
        let retry = app.buttons["Retry Download"]
        if retry.exists { retry.tap() }
        let options = app.buttons["options-Raj"]
        XCTAssertTrue(options.waitForExistence(timeout: 45))
        XCTAssertFalse(app.switches["Enabled"].exists)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Installed models"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertFalse(app.staticTexts["Disabled"].exists)
        options.tap()
        XCTAssertTrue(app.buttons["remove-Raj"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["toggle-Raj"].exists)
        XCTAssertFalse(app.buttons["Disable Model"].exists)
        XCTAssertFalse(app.buttons["Enable Model"].exists)
        app.buttons["remove-Raj"].tap()
        app.alerts.buttons["Remove"].tap()
        XCTAssertTrue(app.buttons["download-Raj"].waitForExistence(timeout: 3))
    }

    func testCancelRajDownloadRestoresDownloadButton() throws {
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
        let paused = XCTAttachment(screenshot: app.screenshot())
        paused.name = "Paused model download"
        paused.lifetime = .keepAlways
        add(paused)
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

    func testLaunchOffersBurmeseMicrophone() {
        let app = XCUIApplication()
        app.launch()
        let header = app.descendants(matching: .any)["speechHeader"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 10))
        XCTAssertEqual(header.label, "MSpeech")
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

#if DEBUG && targetEnvironment(simulator)
extension DictationTests {
    private func captureNote(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testLongNoteEditingAndPlayback() throws {
        let text = "Opening paragraph.\n\n  \n" + String(repeating: "မင်္ဂလာပါ။ ", count: 550)
        let app = try noteApp(["id": UUID().uuidString, "text": text, "created": 90000, "duration": 210, "continuous": true])
        let expand = app.buttons["expandTranscript"]
        XCTAssertTrue(expand.waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["transcript"].label.hasPrefix("Opening paragraph.\nမင်္ဂလာပါ။"))
        captureNote(app, "Long note excerpt")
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
        captureNote(app, "Note details")
        translate.tap()
        let line = app.staticTexts["longParagraph-1"]
        XCTAssertTrue(app.buttons["readTranslation"].firstMatch.waitForExistence(timeout: 4))
        XCTAssertEqual(line.label, "Library")
        XCTAssertFalse(app.segmentedControls.firstMatch.exists)
        captureNote(app, "Translated note")
        let language = app.buttons["fullTranslationLanguage"]
        XCTAssertFalse(app.buttons["readerModel"].exists)
        XCTAssertEqual(translate.label, "Return to original transcript")
        XCTAssertEqual(translate.frame.midX, originalFrame.midX, accuracy: 1)
        XCTAssertEqual(translate.frame.midY, originalFrame.midY, accuracy: 1)
        if #available(iOS 18, *) {
            language.tap()
            XCTAssertFalse(app.buttons["မြန်မာ (Original)"].exists)
            captureNote(app, "Note language menu")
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
        captureNote(app, "Note search")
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

    func testFocusedRecorderScrollBackAndReturnToLive() throws {
        continueAfterFailure = false
        let app = try launchCalendarHistory(days: 7, liveDraft: String(repeating: "မနက်ဖြန် မနက် ကိုးနာရီမှာ တွေ့ကြမယ်။\n", count: 70))
        let continuous = app.buttons["continuousRecord"]
        XCTAssertTrue(continuous.waitForExistence(timeout: 8))
        continuous.tap()
        let scroll = app.scrollViews["liveScroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["appMenu"].exists)
        XCTAssertFalse(app.buttons["openReadAloud"].exists)
        XCTAssertFalse(app.buttons["historyCalendar"].exists)
        XCTAssertFalse(app.segmentedControls.firstMatch.exists)
        XCTAssertFalse(app.buttons["transcriptActions"].firstMatch.exists)
        let jump = app.buttons["returnToLive"]
        XCTAssertFalse(jump.exists)
        scroll.swipeDown()
        XCTAssertTrue(jump.waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["pauseRecording"].isHittable)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Review during continuous recording"
        shot.lifetime = .keepAlways
        add(shot)
        jump.tap()
        XCTAssertTrue(jump.waitForNonExistence(timeout: 3))
        XCTAssertEqual(app.buttons["record"].frame.midY, app.buttons["pauseRecording"].frame.midY, accuracy: 2)
        app.buttons["record"].tap()
        XCTAssertTrue(app.buttons["expandTranscript"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["closeTranscript"].exists)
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
        XCTAssertEqual(pause.frame.size, stop.frame.size)
        let checkpoint = app.staticTexts["checkpointStatus"]
        XCTAssertTrue(checkpoint.waitForExistence(timeout: 3))
        XCTAssertGreaterThan(checkpoint.frame.minY, stop.frame.maxY + 10)
        captureNote(app, "Continuous recording")
        pause.tap()
        XCTAssertEqual(pause.label, "ဆက်မှတ်ရန်")
        XCTAssertEqual(pause.frame.size, stop.frame.size)
        captureNote(app, "Paused recording")
        pause.tap()
        app.buttons["record"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["noteSaved"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["closeTranscript"].exists)
        XCTAssertTrue(app.buttons["transcriptModel"].firstMatch.exists)
        captureNote(app, "Saved continuous note")
        app.buttons["expandTranscript"].firstMatch.tap()
        XCTAssertEqual(app.buttons["closeTranscript"].label, "Done")
        let paragraph = app.staticTexts["longParagraph-1"]
        XCTAssertTrue(paragraph.waitForExistence(timeout: 5))
        XCTAssertEqual(paragraph.label, "ရန်ကုန်မှာ စနေနေ့ မနက် ကိုးနာရီ စပါမယ်။")
        XCTAssertTrue(app.buttons["readNote"].firstMatch.isHittable)
        captureNote(app, "Long note reader")
        app.buttons["copyFullTranscript"].tap()
        XCTAssertEqual(app.buttons["copyFullTranscript"].label, "Copied")
        app.buttons["closeTranscript"].tap()
        XCTAssertTrue(app.buttons["expandTranscript"].waitForExistence(timeout: 4))
        XCTAssertEqual(app.staticTexts["transcript"].firstMatch.label, text.replacingOccurrences(of: "\n\n", with: "\n"))
        captureNote(app, "Long note history")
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
        captureNote(app, "Quick note and translation")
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

    func testContinuousModelSelectionInHistoryAndDetails() throws {
        let app = try noteApp(["id": UUID().uuidString, "created": 1, "continuous": true, "duration": 66,
                               "text": "First version", "refinedText": "Other version"])
        let menu = app.buttons["transcriptModel"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 6))
        XCTAssertEqual(menu.value as? String, "Raj-0.6B")
        menu.tap()
        app.buttons["Freococo"].tap()
        XCTAssertEqual(app.staticTexts["transcript"].label, "First version")
        app.buttons["expandTranscript"].tap()
        let reader = app.buttons["readerModel"]
        XCTAssertTrue(reader.waitForExistence(timeout: 5))
        XCTAssertEqual(reader.value as? String, "Freococo")
        reader.tap()
        app.buttons["Raj-0.6B"].tap()
        XCTAssertEqual(app.staticTexts["longParagraph-0"].label, "Other version")
        reader.tap()
        app.buttons["manageTranscriptModels"].tap()
        XCTAssertTrue(app.navigationBars["Models"].waitForExistence(timeout: 4))
        app.buttons["closeModels"].tap()
        app.buttons["closeTranscript"].tap()
        XCTAssertEqual(app.staticTexts["transcript"].label, "Other version")
        XCTAssertFalse(app.descendants(matching: .any)["noteSaved"].firstMatch.exists)
    }

    func testOriginalPlaybackFromHistoryCard() throws {
        let app = try recordedNote(continuous: true)
        app.buttons["playOriginal"].tap()
        let pause = app.buttons["pauseOriginal"]
        XCTAssertTrue(pause.waitForExistence(timeout: 3))
        pause.tap()
        XCTAssertFalse(app.buttons["closeTranscript"].exists)
        captureNote(app, "Continuous note playback in history")
        app.buttons["stopOriginal"].tap()
        XCTAssertFalse(pause.exists)
    }

    func testOriginalPlaybackSearchAndEdit() throws {
        let app = try recordedNote(continuous: true)
        app.buttons["expandTranscript"].tap()
        XCTAssertTrue(app.buttons["editLongNote"].waitForExistence(timeout: 5))
        captureNote(app, "Recorded note details")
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
        captureNote(app, "Playback from search")
        app.buttons["closeNoteSearch"].tap()
        app.buttons["editLongNote"].tap()
        let play = app.buttons["Play Original"]
        XCTAssertTrue(play.waitForExistence(timeout: 4))
        XCTAssertGreaterThanOrEqual(play.frame.height, 43.99)
        XCTAssertTrue(play.isHittable)
        captureNote(app, "Editor Play Original")
        play.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 3))
        pause.tap()
        captureNote(app, "Editor playback")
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
        captureNote(app, "Recording retention")
        app.descendants(matching: .any)["Off"].firstMatch.tap()
        app.buttons["closeRecordings"].tap()
        app.buttons["playOriginal"].tap()
        let pause = app.buttons["pauseOriginal"]
        XCTAssertTrue(pause.waitForExistence(timeout: 3))
        pause.tap()
        captureNote(app, "Original note")
        app.buttons["transcriptActions"].tap()
        XCTAssertTrue(app.buttons["Delete Recording…"].waitForExistence(timeout: 3))
        captureNote(app, "Note menu")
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
