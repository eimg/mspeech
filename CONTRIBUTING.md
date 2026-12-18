# Developing MSpeech

## Build and test

Choose checks by risk. Follow [the test guidelines](AGENTS.md#keeping-tests-focused) when adding or retiring coverage.

- **Routine** — Run the affected speech tests. For a recorder smoke check, use the command below after preparing the fixtures. Set `device` to a disposable iPhone simulator UDID.
- **Feature changes** — Add the relevant UI flow, such as microphone permission at large text, retrying an unsaved note or confirming discard. Use the integration steps below when changing models, sharing or playback.
- **Release** — Run both targets, then verify standalone launch without MBoard and shared resources with MBoard installed. Check support, privacy and credits, the absence of keyboard guides and shortcuts, and that the app embeds no Live Activity extension. Run downloads, device checks and store captures separately.

```sh
xcodebuild test -scheme BurmeseSpeech -destination "id=$device" -parallel-testing-enabled NO \
  -only-testing:SpeechTests/SpeechTests/testPhraseEndsOnPauseAndSavesOnlyTextAcrossLaunches \
  -only-testing:SpeechTests/SpeechTests/testJournalReplaySkipsCommittedAudioAndRemovesTemporaryFiles \
  -only-testing:BurmeseSpeechUITests/DictationTests/testContinuousRecorderAndUnifiedHistory
```

The 0.6.0 candidate uses build 13. Keep the build number fixed during local development. Update the app and UI test target together in Debug and Release when preparing a new build.

Building SentencePiece and the Raj runtime requires CMake and Ninja. The asset script builds the pinned llama.cpp libraries for arm64 iOS devices and arm64 simulators. Run simulator tests on an Apple silicon Mac. The app bundles Freococo for recognition and Htet Myat for reading. Optional recognition and translation downloads use the URLs and checksums in App/ModelAssets.swift. Nara SAR runs with the existing ONNX Runtime and its native CTC beam decoder.

On a fresh checkout, [prepare the Read Aloud assets](#read-aloud), then run `./Scripts/prepare-assets.sh` on a Mac to restore the pinned model and runtime. Open **BurmeseSpeech.xcodeproj**, select the **BurmeseSpeech** scheme and run on an iPhone or simulator. For a physical device, select your development team under **Signing & Capabilities**. The app uses the bundle ID `com.eimg.burmesespeech`.

For the test target, run `./Scripts/prepare-assets.sh --tests` to fetch the upstream test clip. Choose **Product → Test** on an iPhone simulator running iOS 17 or later. Recorder UI tests seed local history in Debug. For a Release simulator test run, pass `-configuration Release ENABLE_TESTABILITY=YES` to `xcodebuild test` so the test bundle can import the app. The test bundle contains the upstream sample clip for verifying pause detection, inference, and text persistence. On a phone, test a normal pause, manual stop, microphone permission and dictation in airplane mode.

To run the Nara SAR and Raj download and recognition tests, set `TEST_RUNNER_MSPEECH_TEST_MODEL_DOWNLOAD=1` for the simulator test run. Together the two model packs download about 1.3 GB.

## Continuous recording and recovery

Quick dictation ends after about 1.7 seconds of silence or on backgrounding. Continuous recording starts with ∞, stays active in the background and skips paused time. Both modes use the bundled Freococo recognizer. At a forced 16-second cut, adjacent windows overlap by 0.8 seconds and each retains half of the overlap for decoding. The optional second pass uses the latest short, single-section quick dictation in memory or a retained original recording.

The audio callback sends completed sections to a bounded stream. A separate writer stores queued sections in the app’s private, backup-excluded `PendingSpeech` directory. Commit the note and section number to `progress.json` before removing a processed section. Save to `transcripts.json` before clearing the journal. Keep the journal out of the shared App Group.

Original audio is kept until deleted unless the user chooses Off or timed retention. When enabled, an independent bounded stream writes mono AAC to the private, backup-excluded `Recordings` directory. Preserve the active microphone timeline before silence trimming. Map each recognition section back to it using elapsed frames minus overlapping context. A crash can recover text without the original recording.

- Run `SpeechTests` for boundary samples, long silence, pause and resume, interruption, replay, damaged checkpoints and cleanup. A relaunch after history was written must never duplicate the note.
- Run `testContinuousRecorderAndUnifiedHistory` for the recorder and **Continuous Notes Only** filter. Run `testLongNoteEditingAndPlayback` and `testLongNoteLanguageSwitchAndSearch` for the reader.
- On a phone, test screen lock and app switching, incoming calls, changes of input device and recovery after an unexpected exit. Verify that stopping saves one note, paused speech is excluded, processed queue files are removed, original audio plays by default and is absent for new notes after choosing Off and quick dictation still ends in the background.

## Read Aloud

Run `SpeechTests/SpeechTests/testReaderCountsWrittenUnitsAndRejectsOversizedBytes` for script routing and reader limits. On a simulator with Japanese speech installed, `BurmeseSpeechUITests/DictationTests/testPinnedLanguageAppliesToNewTranslationsAfterRelaunch` verifies the saved result offers playback without English export. Check language overrides, speed changes, Stop and missing voices in Read Aloud.

Use the [MBoard voice preparation steps](https://github.com/eimg/mboard/blob/main/CONTRIBUTING.md#prepare-read-aloud) in the adjacent `../mboard` checkout. If that checkout already builds, the generated Htet Myat pack is ready. For a different location, point `MBOARD_VOICE_PACK` at the prepared `android/app/src/main/assets/nara/pack` directory. Run `./Scripts/prepare-assets.sh` in MSpeech. It checks and copies the pinned files into the ignored `Resources/nara/pack` directory. Xcode verifies them before bundling. The installed app is self-contained.

Keep the voice catalog, samples and local WebKit scripts aligned with MBoard. Both apps verify optional archives against the bundled catalog and publish the five data files under `Library/Application Support/voices-v1` in the dedicated dictation App Group. Each app manages its own downloads and voice preference. The updated MBoard app migrates complete installations at launch. The keyboard can read the original location until migration succeeds. MSpeech has no access to MBoard’s preferences group.

On a disposable simulator, install Shoon in MBoard, open the updated MBoard app and run `testReaderReusesMBoardVoice` with `TEST_RUNNER_MSPEECH_TEST_SHOON_INSTALLED=1`. The test selects Shoon, plays a mixed-language passage and restores Htet Myat. Also check the reverse direction, removal, interrupted downloads, microphone handoff, headphone removal and offline playback on a phone.

Run SpeechPreviewTests for silent preparation, WebKit termination, interrupted rendering, speed and damaged output. Test Save Audio from a reader, transcript and English translation. Check that clearing history keeps saved readings and that clearing Saved Audio keeps notes. On a wide iPad run testWideHistorySelectsAndReadsTheLiveNote, then resize to a narrow window and try accessibility text sizes.

## English translation checks

New English downloads use MBoard’s GitHub release `translation-v1`. Verify both files, expand `model.q10` to the BF16 layout in a private staging file, check the expanded digest and validate the native decoder before publishing the ready marker. The expanded digest differs from the original BF16 digest. Preserve completed packs and continue legacy background tasks using their original assets. The native decoder reads mapped weights in tiles, uses SentencePiece, and keeps decoder attention state only for the current request. It runs on the optional inference actor. Long sources are translated in sections of up to 100 written units. Keep the actor occupied for the entire model lifetime to prevent overlapping model loads. The main recorder does not load translation files. MBoard’s direct keyboard workflow reads the same verified pack independently. Keep the shared directory, revision and checksums aligned with MBoard’s `Core/TranslationModel.swift`. Run `testSharedEnglishMigrationAndReuse` to check migration, reuse and removal. Results are keyed by target, model revision and a digest of the exact displayed text inside each saved note.

For a local comparison use Python 3.12 with torch 2.9.1, transformers 4.57.6, safetensors, sentencepiece, numpy, soundfile and onnxruntime. Run `./Scripts/prepare-assets.sh --tests` first. Keep all evaluation weights and outputs outside the checkout.

- From [Freococo](https://huggingface.co/freococo/MyanmarTranslator-210M-Pro/tree/a54829110fb5e663fadd427c13270fde8636060c) put `model.safetensors`, `tokenizer.model`, `configuration_myanmartranslator.py` and `modeling_myanmartranslator.py` together in `$PRO`. Run `python Scripts/evaluate-translation.py freococo "$PRO" > "$PRO/reference.jsonl"`. The script verifies the two reference modules by hash before importing them.
- From [SMaLL-100 ONNX](https://huggingface.co/casawolice/small100-onnx/tree/5c2c73ac70bee9c58f5a7ac5e84a36bee25db8ee) put `vocab.json`, `sentencepiece.bpe.model`, `onnx/encoder_model.onnx` and `onnx/decoder_model_merged.onnx` together in `$SMALL` without subdirectories. Run `python Scripts/evaluate-translation.py small100 "$SMALL"`. This is an evaluation candidate only.
- Set `TEST_RUNNER_MSPEECH_TEST_TRANSLATION_DIRECTORY="$PRO"` when running `SpeechTests/SpeechTests/testEnglishReferenceTranslations` on a simulator. It verifies pending files, reopens the model offline and compares the native output with every line of the reference results. On a simulator with the English pack already installed, set `TEST_RUNNER_MSPEECH_TEST_ENGLISH_INSTALLED=1` to verify that the **Translate** button expands and collapses the result inline for the selected note. The regular UI suite also covers an older saved alternative without a pack.

Run `testPausedDownloadRestoresWithoutStartingAndRechecksPendingFile` for paused download recovery and validation. To test a real background transfer, serve `tokenizer.model` and `model.q10` from the GitHub pack from a local HTTP server and set `TEST_RUNNER_MSPEECH_TEST_ENGLISH_MIRROR` to its base URL for `testPauseAndResumeEnglishBackgroundTransfer`. Throttle the transfer so the test can pause it after 5 MB. It uses a temporary directory and leaves the shared pack intact. With Raj absent and `TEST_RUNNER_MSPEECH_TEST_MODEL_DOWNLOAD=1`, `testCancelRajDownloadRestoresDownloadButton` checks progress, pause across relaunch, resume and cancel.

Use `TEST_RUNNER_MSPEECH_TEST_BF16` with the local mirror test to point at an original 424 MB installation. The test logs the original and reconstructed translations for the ten evaluation phrases and the example recording. Compare the meaning of any differences before changing packs.

Run `testFreococoCandidateOnExample` with `TEST_RUNNER_MSPEECH_TEST_ASR_CANDIDATE` pointing to MBoard’s `Dictation/Assets/freococo.ort` to compare the two graphs using MSpeech’s runtime. This single clip only checks compatibility. Use MBoard’s `Scripts/evaluate-dictation.py` with a representative held-out corpus before changing the default recognizer.

### Apple Translation checks

On iOS 18 or later, tap the result language and switch between English, Japanese, Thai and Korean. Check that both Chinese scripts stay under More Languages after selection. Choose French from More Languages and check that it appears in the main menu after relaunch. Simulator tests use a sample language list and saved translations for menu selection and persistence. Run `testCancelledNotePackWaitsForRetry` to simulate a cancelled language download and confirm hiding and showing the result leaves Retry available. On a physical iPhone, select a missing language in a saved note. Dismiss the system prompt without downloading. Check that the sheet stays closed until you tap Retry. Also check a successful download, offline translation of a new note, switching languages while a request is running, and returning to English after removing the app’s model. Compare the results with the Burmese source, particularly names, numbers and negation.

### First English evaluation · December 2026

On 11 inputs including one bundled speech recognition result, the iOS implementation matched Freococo’s greedy reference text each time. Freococo preserved the 9 am meeting time and the Yangon to Mandalay route that SMaLL-100 lost. Freococo also mistranslated 25,000 kyats as 2,000. Always review the meaning separately from reference parity.

On December 17, 2026, the iOS 27.2 simulator downloaded the 266,060,051-byte pack from a local mirror, paused, resumed, installed it and reopened it offline. All 11 native translations matched the original BF16 installation exactly, including the incorrect kyat amount above. The smaller Freococo graph produced the same transcript as the original on the bundled speech clip. The original recognizer remains the default pending broader accuracy testing.

The installed translation model and tokenizer total 424,023,615 bytes. On the iPhone 17 simulator the first translation took 0.18 seconds after loading, subsequent translations took 0.14–0.38 seconds and the whole test host peaked at 722 MB resident memory. Repeat on physical devices before drawing conclusions about phone performance.

## Components

- [Freococo Burmese ASR](https://huggingface.co/freococo/myanmar_asr/tree/e40d48e354f6ee1b8e15e4fc513cfba7d624e80a) and [ONNX export](https://huggingface.co/thura2/freococo-myanmar-asr-onnx/tree/e5041e673745d9fcd62872710820c22d8ccb9307). The app downsamples mono input to 16 kHz and joins the recognized Burmese syllables.
- [Microsoft ONNX Runtime 1.24.2](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.2). The model and runtime ship with the app. See Resources for licenses and third-party notices.

## Prepare release screenshots

[App Store preparation](APP_STORE.md) lists the current version, reviewer notes and screenshot sizes. Run the opt-in `BurmeseSpeechUITests/DictationTests/testCaptureAppStoreScreenshots` with `TEST_RUNNER_MSPEECH_STORE_APPEARANCE=light` or `dark`, matching the simulator appearance and overriding the status bar to 9:41. It uses the existing Debug simulator history fixture and never seeds physical-device history. Export the named PNG attachments, inspect them and replace the matching assets under `AppStore/Screenshots`. Check that the images show the speaker, microphone and continuous recording buttons. Keep any notes used for the screenshots fictional.
