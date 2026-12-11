# Developing MSpeech

## Build and test

Run the MSpeech UI tests with and without MBoard installed. The home screen offers the standalone recorder and a menu with View Models, App Information and Clear History. Clearing history requires confirmation. On iPhones running iOS 18 or later, App Information opens separate Back Tap guides for Double Tap dictation and Triple Tap translation. Each guide has a separate MBoard download link. Other devices keep the “MBoard တွင် အသုံးပြုရန်” guide with shortcut translation on iOS 18 or later. During a shortcut session, the home screen shows a session banner with a Stop control.

Run the four `DictationTests/testRecorder…` cases to check the top notification, its four-second timeout, microphone permission and Settings at larger text sizes, and retrying an unsaved note. Keep the active Back Tap banner and its Stop button accessible above the notification.

Keep the build number fixed during local development. Assign a new build number when preparing the next upload to App Store Connect.

Building SentencePiece and the Raj runtime requires CMake and Ninja. The asset script builds the pinned llama.cpp libraries for arm64 iOS devices and arm64 simulators. Run simulator tests on an Apple silicon Mac. Only Freococo speech recognition weights are bundled. All optional downloads use the URLs and checksums in App/ModelAssets.swift. Nara SAR runs with the existing ONNX Runtime and its native CTC beam decoder.

On a fresh checkout, run `./Scripts/prepare-assets.sh` on a Mac to restore the pinned model and runtime. Open **BurmeseSpeech.xcodeproj**, select the **BurmeseSpeech** scheme and run on an iPhone or simulator. For a physical device, select your development team under **Signing & Capabilities**. The app uses the bundle ID `com.eimg.burmesespeech`.

For the test target, run `./Scripts/prepare-assets.sh --tests` to fetch the upstream test clip. Choose **Product → Test** on an iPhone simulator running iOS 17 or later. Calendar UI tests seed local history in Debug. For a Release simulator test run, pass `-configuration Release ENABLE_TESTABILITY=YES` to `xcodebuild test` so the test bundle can import the app. The test bundle contains the upstream sample clip for verifying pause detection, inference, and text persistence. On a phone, test a normal pause, manual stop, microphone permission and dictation in airplane mode.

To run the Nara SAR and Raj download and recognition tests, set `TEST_RUNNER_MSPEECH_TEST_MODEL_DOWNLOAD=1` for the simulator test run. Together the two model packs download about 1.3 GB.

## Translate with MBoard checks

Keep `App/TranslationBridge.swift` and `App/TranslationDraft.swift` byte-identical to their counterparts in MBoard’s `Core` directory. On a simulator with the English pack installed, run `SpeechTests/SpeechTests/testTranslateWithMBoardUsesInstalledModel` and `testLongTranslateWithMBoardUsesInstalledModel` with `TEST_RUNNER_MSPEECH_TEST_ENGLISH_INSTALLED=1`. This invokes the shortcut with a simulated keyboard reply and real offline inference. Compare every line of the short result, including the blank line. On device, repeat with a downloaded Apple language and check the same line breaks. Also test setup failures, interrupted requests, defaults and saved-note changes. On iPhone, check both updated 0.4.1 apps with Full Access, dictation stopped, airplane mode, selection refusal, a short draft and a draft with 2,000 Burmese syllables within 32 KiB. The simulator test sends 90 sentences totaling more than 2,000 Swift characters. Verify Add Below preserves the original and leaves a blank line. In both previews check Close, Copy with blank lines, Replace, Undo, missing languages and a changed caret. Check that Add Below stays available when the editor shows only part of the original and Replace is disabled.

## English translation checks

The English pack uses the original BF16 files directly. The native decoder reads mapped weights in tiles, uses SentencePiece, and keeps decoder attention state only for the current request. It runs on the optional inference actor. The main recorder does not load translation files. MBoard’s direct keyboard workflow reads the same verified pack independently. Keep `App/TranslationModel.swift` identical to MBoard’s `Core/TranslationModel.swift`. Run `testSharedEnglishMigrationAndReuse` to check migration, reuse and removal. Results are keyed by target, model revision and a digest of the exact displayed text inside each saved note.

For a local comparison use Python 3.12 with torch 2.9.1, transformers 4.57.6, safetensors, sentencepiece, numpy, soundfile and onnxruntime. Run `./Scripts/prepare-assets.sh --tests` first. Keep all evaluation weights and outputs outside the checkout.

- From [Freococo](https://huggingface.co/freococo/MyanmarTranslator-210M-Pro/tree/a54829110fb5e663fadd427c13270fde8636060c) put `model.safetensors`, `tokenizer.model`, `configuration_myanmartranslator.py` and `modeling_myanmartranslator.py` together in `$PRO`. Run `python Scripts/evaluate-translation.py freococo "$PRO" > "$PRO/reference.jsonl"`. The script verifies the two reference modules by hash before importing them.
- From [SMaLL-100 ONNX](https://huggingface.co/casawolice/small100-onnx/tree/5c2c73ac70bee9c58f5a7ac5e84a36bee25db8ee) put `vocab.json`, `sentencepiece.bpe.model`, `onnx/encoder_model.onnx` and `onnx/decoder_model_merged.onnx` together in `$SMALL` without subdirectories. Run `python Scripts/evaluate-translation.py small100 "$SMALL"`. This is an evaluation candidate only.
- Set `TEST_RUNNER_MSPEECH_TEST_TRANSLATION_DIRECTORY="$PRO"` when running `SpeechTests/SpeechTests/testEnglishReferenceTranslations` on a simulator. It verifies pending files, reopens the model offline and compares the native output with every line of the reference results. On a simulator with the English pack already installed, set `TEST_RUNNER_MSPEECH_TEST_ENGLISH_INSTALLED=1` to verify that the **Translate** button expands and collapses the result inline for the selected note. The regular UI suite also covers an older saved alternative without a pack.

Run `testPausedDownloadRestoresWithoutStartingAndRechecksPendingFile` for paused recovery and validation. To test a real background transfer, serve the two pinned English assets from a local HTTP server and set `TEST_RUNNER_MSPEECH_TEST_ENGLISH_MIRROR` to its base URL for `testPauseAndResumeEnglishBackgroundTransfer`. Throttle the transfer so the test can pause it after 5 MB. It uses a temporary directory and leaves the shared pack intact. With Raj absent, `testCancelRajDownloadRestoresDownloadButton` checks progress, pause across relaunch, resume and cancel.

### Apple Translation checks

On iOS 18 or later, tap the result language and switch between English, Japanese, Thai and Korean. Check that both Chinese scripts stay under More Languages after selection. Choose French from More Languages and check that it appears in the main menu after relaunch. Simulator tests use a sample language list and saved translations for menu selection and persistence. Run `testCancelledNotePackWaitsForRetry` to simulate a cancelled language download and confirm hiding and showing the result leaves Retry available. On a physical iPhone, select a missing language in a saved note. Dismiss the system prompt without downloading. Check that the sheet stays closed until you tap Retry. Also check a successful download, offline translation of a new note, switching languages while a request is running, and returning to English after removing the app’s model. Compare the results with the Burmese source, particularly names, numbers and negation.

### First English evaluation · December 2026

On 11 inputs including one bundled speech recognition result, the iOS implementation matched Freococo’s greedy reference text each time. Freococo preserved the 9 am meeting time and the Yangon to Mandalay route that SMaLL-100 lost. Freococo also mistranslated 25,000 kyats as 2,000. Always review the meaning separately from reference parity.

The model and tokenizer total 424,023,615 bytes. On the iPhone 17 simulator the first translation took 0.18 seconds after loading, subsequent translations took 0.14–0.38 seconds and the whole test host peaked at 722 MB resident memory. Repeat on physical devices before drawing conclusions about phone performance.

## Components

- [Freococo Burmese ASR](https://huggingface.co/freococo/myanmar_asr/tree/e40d48e354f6ee1b8e15e4fc513cfba7d624e80a) and [ONNX export](https://huggingface.co/thura2/freococo-myanmar-asr-onnx/tree/e5041e673745d9fcd62872710820c22d8ccb9307). The app downsamples mono input to 16 kHz and joins the recognized Burmese syllables.
- [Microsoft ONNX Runtime 1.24.2](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.2). The model and runtime ship with the app. See Resources for licenses and third-party notices.

## Testing with MBoard

On an iPhone simulator running iOS 18 or later with MBoard installed, MSpeech microphone access granted and Live Activities enabled, set `TEST_RUNNER_MSPEECH_TEST_SHORTCUT=1` for `xcodebuild test`. The test invokes the intent directly. It checks that a missing keyboard shows a brief hint with the microphone off, then simulates a ready keyboard, ends the phrase with a second invocation and checks that another session can start.

On a physical iPhone running iOS 18 or later, grant MSpeech microphone access, enable Live Activities, and allow Full Access for MBoard. Assign **Dictate with MBoard** to Double Back Tap. Open a note in Notes and start each shortcut test with the microphone off.

- With MBoard 0.2.2 or later, speak and pause twice. Verify that both phrases appear in order. Double-back-tap to close the mic and verify audio playback resumes. Hide the keyboard and try again. The mic should stay off.
- With the updated MBoard, start local dictation and trigger Back Tap during startup, recording and transcription. The local phrase should finish without MSpeech opening its microphone. With a shortcut session active, the keyboard mic should control that session. Test near-simultaneous taps and failed startup as well.

### Microphone ownership and reservations

MSpeech’s initial `shortcut-check` can include an optional `reservationExpires` date, five seconds after the request. The current MBoard source keeps its idle/caret/permission guards, calls `confirmShortcut(readySince:reservingMicrophone: true)`, and checks `shortcutReservation()` before accepting a local mic tap. Confirmation writes a request-specific reservation before the existing UUID acknowledgment. MBoard also reserves for legacy requests that lack an expiry field. While reserved, show the starting state. A published MSpeech session then owns the toolbar. Release or expiry returns it to the normal state.

MSpeech validates a granted reservation immediately before activating audio and releases it after publishing the session or on failure/cancellation. Existing MBoard versions can still return the original acknowledgment. Full startup overlap protection requires the matching MBoard integration; older released keyboards only provide the legacy readiness check. Keep MSpeech’s `App/DictationBridge.swift` and MBoard’s `Core/DictationBridge.swift` protocol behavior synchronized. Run MBoard’s `testShortcutReservationBlocksLocalStartAndRecovers` with the simulator App Group paths documented in its contributing guide, alongside MSpeech’s reservation and shortcut tests. MBoard’s built-in recognition uses its own bundled quantized model and its own microphone permission; MSpeech’s optional Nara and Raj models do not participate in keyboard dictation.

Keep the mspeech and mboard checkouts side by side. Sign the app and Live Activity extension with the same team as MBoard and provision the dedicated App Group `group.com.eimg.mboard.dictation` for both apps and the keyboard. On a physical iPhone, test starting from a closed app, audio interruptions, locking the device, and insertion in Messages. When the handoff changes, update both user guides and test the corresponding app versions together. [App Store listing and screenshots](APP_STORE.md)

## Prepare release screenshots

[App Store preparation](APP_STORE.md) lists the current version, reviewer notes and screenshot sizes. Run the opt-in `BurmeseSpeechUITests/DictationTests/testCaptureAppStoreScreenshots` with `TEST_RUNNER_MSPEECH_STORE_APPEARANCE=light` or `dark`, matching the simulator appearance and overriding the status bar to 9:41. It uses the existing Debug simulator history fixture and never seeds physical-device history. Export the named PNG attachments, inspect them and replace the matching assets under `AppStore/Screenshots`. Keep the app and Live Activity extension version/build numbers identical.
