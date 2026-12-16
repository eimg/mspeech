# MSpeech App Store information

**Next release** · MSpeech remains a standalone app for voice notes and larger language tasks. Both keyboard actions have moved to MBoard. Release the MBoard update first. Direct existing shortcut users to MBoard → Help & Info to replace their MSpeech actions and check Back Tap. Earlier release notes below describe the versions submitted at that time.

| Field | Value |
| --- | --- |
| App Store name | MSpeech - Burmese Voice Typing |
| Home Screen name | MSpeech |
| App Store Connect | [MSpeech in App Store Connect](https://appstoreconnect.apple.com/apps/6842864203/distribution/ios/version/inflight) |
| Apple ID / SKU | 6842864203 / com.eimg.burmesespeech |
| Release candidate | 0.4.1 (10), app and Live Activity extension |
| Last processed build | 0.4.1 (9), attached to the draft on December 10 |
| Subtitle | Offline Burmese dictation |
| Category | Utilities |
| Price | Free |
| Keywords | Myanmar,voice,speech to text,transcription,notes,keyboard,translation |
| Privacy policy URL | https://github.com/eimg/mspeech/blob/main/PRIVACY.md |
| Support URL | https://github.com/eimg/mspeech/blob/main/SUPPORT.md |
| Support email | eimg@fairwayweb.com |

## Maintaining the public links

The public [mspeech repository](https://github.com/eimg/mspeech) hosts the app source, support documents, privacy policy, credits and issue tracker. The app bundles the privacy policy from this repository. When the policy changes, update the document here and rebuild the app.

## Release candidate · 0.4.1 (10) · December 11, 2026

Build 10 adds pause and resume for model downloads, longer drafts with line breaks in **Translate with MBoard**, and a second check for installed Apple languages. It also protects a shared model installed while an older download removal prompt is open.

The original build 10 archive predates the saved-note download prompt fix and removal of the duplicate keyboard translation guide from App Information. Keep the two iPhone Back Tap guides in MSpeech. The keyboard guide lives in MBoard under Translation and Help & Info.

The 74 distinct simulator tests that passed covered pause across relaunch, English background transfer, model verification and sharing, Raj and Nara recognition, the 11 English reference translations and the 90-sentence shortcut draft. English and Raj transfers used local mirrors. Nara used the pinned remote download. The two live microphone tests and the screenshot capture were outside this run.

**Hold for the maintainer’s final device test and approval.** Test MSpeech 0.4.1 (10) with MBoard 0.4.1 (27) including the keyboard memory and app-switching fixes. The MBoard toolbar stress run did not exercise the physical Back Tap shortcuts. Check Double Tap dictation and Triple Tap translation, including after switching apps and leaving the keyboard idle. Confirm the shared English model works in both apps.

After approval, create a fresh archive from the tested source. Verify the signatures, versions, App Group, privacy policy and bundled Freococo model. Complete the physical checks below, update the release notes, export and validate the distribution IPA, then upload build 10 and select it in place of build 9.

## App Store Connect · 0.4.1 · December 10, 2026

Apple validated and processed build 9. It was attached to the 0.4.1 draft with release after approval enabled. Submission remains with the maintainer. The signed archive and IPA are stored locally under `releases/MSpeech-0.4.1-9.*`. The app and extension versions, distribution signatures, shared App Group and embedded speech model were verified.

## Shared translation model in 0.4.1

MSpeech and MBoard can reuse the same verified Burmese-to-English model download.

For reviewer instructions, distinguish the **Translate with MBoard** shortcut from the new MBoard toolbar button. The shortcut needs Full Access and iOS 26 or later for non-English targets. The toolbar works without running MSpeech or enabling Full Access and supports Apple language packs from iOS 18. To verify reuse, open updated MSpeech with a verified English download, then check **MBoard → Translation** for **Ready offline**. Confirm both apps explain that removing the shared model affects both.

## Description for 0.4.1

Speak a short phrase in Burmese and MSpeech turns it into text on your iPhone or iPad. Tap the microphone and pause to finish. Recognition works offline from the first launch. Browse notes by date, compare saved versions and copy or share the text you choose.

Tap Translate on a saved note to see English beneath the Burmese text. Download the optional 424 MB model once, then translate offline. Copy the translation separately or expand a long note to read both versions together.

On iOS 18 or later, tap the language above the result to choose another supported language. Apple Translation works from the English result and may need an additional language download. Check important details such as names and numbers.

If you also use the MBoard keyboard, both apps can use the same English model. Download it in either app. In MBoard 0.4.1, tap Translate beside the microphone to review a translation before replacing what you typed. The keyboard works independently of your MSpeech notes.

For continuous Burmese dictation into other apps, use the optional Dictate with MBoard shortcut on iOS 18 or later. This requires MBoard with Full Access, microphone permission and Live Activities.

## What’s New in 0.4.1

Translate a saved Burmese note into English offline and copy the result. On iOS 18 or later, you can choose more languages and set a default.

Use the same English model in MSpeech and MBoard 0.4.1. One download lets you translate notes here and text directly on the MBoard keyboard.

Expand longer notes to read the original and translation together.

Pause and resume model downloads in View Models. With both apps updated, Translate with MBoard supports longer drafts and keeps your line breaks.

## Screenshots

The 0.4.1 screenshots show a sample Burmese note with its English translation, dark-mode history and the shared English model in View Models. The simulator uses a saved translation fixture. Only Freococo speech recognition is bundled.

| App Store Connect display | Files | Size |
| --- | --- | --- |
| iPhone with Dynamic Island | [iPhone screenshots](AppStore/Screenshots/iPhone/) | 1320 × 2868 |
| 13-inch iPad | [iPad screenshots](AppStore/Screenshots/iPad/) | 2064 × 2752 |

The capture is opt-in: set `TEST_RUNNER_MSPEECH_STORE_APPEARANCE=light` or `dark` and run `BurmeseSpeechUITests/DictationTests/testCaptureAppStoreScreenshots` on an iPhone Pro Max and a 13-inch iPad simulator. Set the simulator appearance to match and override the status bar to 9:41 with a full battery before capture. Export the named PNG attachments with `xcresulttool export attachments`. Screenshot fixtures exist only in Debug simulator builds.

## App privacy

MSpeech 0.4.1 processes speech and translations on the device. Optional model downloads contact Hugging Face and its delivery service. iOS manages Apple languages. It collects no audio, transcripts, identifiers, usage analytics or tracking data for the developer. Users can choose to contact support outside the app. Use the public policy to review the answers in App Store Connect for the build being submitted.

Recheck the previous **Data Not Collected** answer against the current privacy policy and distribution build. The app uses iOS file protection and declares that it uses no non-exempt encryption. The model, vocabulary, runtime notices and privacy policy ship in the app.

## App Review notes for 0.4.1

To test note translation, tap the microphone, allow access and say “မင်္ဂလာပါ” (mingalaba, “hello”). Pause to save the note. Tap Translate beside Copy and confirm the 424 MB English model download. The translation appears below the note and works offline after setup.

No account or keyboard is required. MBoard 0.4.1 can reuse the model download. Notes and recordings stay separate.

## Local verification · December 10, 2026

Debug checks covered the standalone recorder, a simulated keyboard reply with the installed English model, missing-model guidance, default languages, saved versions, cancellation and the dictation shortcut. The iPad simulator ran without MBoard and matched all 11 local reference translations. The signed Debug app and Live Activity extension both report 0.4.0 (7). The screenshot tests also passed on iPhone 18 Pro Max and 13-inch iPad Pro simulators.

## Withdrawn 0.4.0 submission · December 10, 2026

Apple validated and processed 0.4.0 (8). The app and Live Activity extension share the version and build number. The distribution signature and App Group were checked. The signed IPA and archive are under `releases/MSpeech-0.4.0-8.*` locally.

Build 8 replaces build 7 with a transparent recorder inset. Simulator tests checked live drafts, large text and scrolling the last note above the microphone. The draft reached Ready for Review with build 8, updated description, release notes, reviewer instructions and three verified screenshots per display. The maintainer withdrew the submission before review to prepare 0.4.1.

## Physical device checks

- On a physical iPhone, pause a model download, relaunch, resume and cancel. Verify offline use after a completed download and test recovery from interruptions.
- Test Back Tap with installed and missing languages. Check selection refusal, long drafts and blank lines in several apps with both updated builds.

## Preparation review — December 8, 2026

- Release archive built with Xcode 27.2 / iOS 27.2 SDK. The app and Live Activity extension use version 0.3.0 (6), and the device build is installed on the maintainer’s iPhone.
- Simulator suite: 8 UI tests and 28 speech/state tests passed with no failures. Three opt-in cases were skipped: live installed-shortcut integration and the two optional remote model downloads. These skips do not verify those flows.
- Fresh iPhone and iPad screenshots capture the current menu and optional model screen. The screenshot capture is repeatable through the opt-in UI test.
- Distribution export succeeded using the existing App Store Connect API signing credentials. The initial account-only CLI export failed because Xcode has no signed-in account/local distribution identity; the established API/cloud signing path works. Preserve that path for future releases.
- Fresh physical speech, airplane-mode dictation and multi-app/lock/Back Tap checks remain manual release checks. Simulator inference and state tests do not establish physical audio behavior.

- Apple `altool --validate-app` accepted the signed distribution IPA with no errors. Version 0.3.0 was Ready for Distribution when the 0.4.0 draft was created.

- Signed distribution artifacts are saved locally under `releases/MSpeech-0.3.0-6.xcarchive` and `releases/MSpeech-0.3.0-6.ipa` (ignored by Git).
