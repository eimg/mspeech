# MSpeech App Store information

| Field | Value |
| --- | --- |
| App Store name | MSpeech - Burmese Voice Typing |
| Home Screen name | MSpeech |
| App Store Connect | [MSpeech in App Store Connect](https://appstoreconnect.apple.com/apps/6842864203/distribution/ios/version/inflight) |
| Apple ID / SKU | 6842864203 / com.eimg.burmesespeech |
| Previous preparation | 0.3.0 (6), historical notes below |
| Source checkpoint | 0.4.0 (7), app and Live Activity extension |
| Subtitle | Offline Burmese dictation |
| Category | Utilities |
| Price | Free |
| Keywords | Myanmar,voice,speech to text,transcription,notes,keyboard |
| Privacy policy URL | https://github.com/eimg/mspeech/blob/main/PRIVACY.md |
| Support URL | https://github.com/eimg/mspeech/blob/main/SUPPORT.md |
| Support email | eimg@fairwayweb.com |

## Maintaining the public links

The public [mspeech repository](https://github.com/eimg/mspeech) hosts the app source, support documents, privacy policy, credits and issue tracker. The app bundles the privacy policy from this repository. When the policy changes, update the document here and rebuild the app.

## Description for 0.4.0

Speak a short phrase in Burmese and MSpeech turns it into text on your iPhone or iPad. Tap the microphone and pause to finish. Recognition works offline from the first launch. Browse notes by date, compare saved versions and copy or share the text you choose.

Translate a saved note into English on the device with an optional 424 MB download. On iOS 18 or later, Apple Translation can take the English result into other supported languages after a language download. Review important details such as names and numbers.

With the separate MBoard keyboard, dictate into a text field or review a translation before replacing the original text. Keyboard translation requires MBoard 0.4.0, Full Access and iOS 18 or later for English. Other keyboard targets require installed Apple languages and iOS 26 or later.

## What’s New in 0.4.0

- Translate saved Burmese notes offline, choose a default language and copy the result.
- Review a translated passage or short draft with the Translate with MBoard shortcut.
- Expand longer notes, share the displayed transcript and manage optional downloads in View Models.

## Screenshots

The existing sets show 0.3.0. Refresh them before submission with sample notes, translation and View Models. Only Freococo speech recognition is bundled.

| App Store Connect display | Files | Size |
| --- | --- | --- |
| iPhone with Dynamic Island | [iPhone screenshots](AppStore/Screenshots/iPhone/) | 1320 × 2868 |
| 13-inch iPad | [iPad screenshots](AppStore/Screenshots/iPad/) | 2064 × 2752 |

The capture is opt-in: set `TEST_RUNNER_MSPEECH_STORE_APPEARANCE=light` or `dark` and run `BurmeseSpeechUITests/DictationTests/testCaptureAppStoreScreenshots` on an iPhone Pro Max and a 13-inch iPad simulator. Set the simulator appearance to match and override the status bar to 9:41 with a full battery before capture. Export the named PNG attachments with `xcresulttool export attachments`. Screenshot fixtures exist only in Debug simulator builds.

## App privacy

MSpeech 0.4.0 processes speech and translations on the device. Optional model downloads contact Hugging Face and its delivery service. iOS manages Apple languages. It collects no audio, transcripts, identifiers, usage analytics or tracking data for the developer. Users can choose to contact support outside the app. Use the public policy to review the answers in App Store Connect for the build being submitted.

Recheck the previous **Data Not Collected** answer against the current privacy policy and distribution build. The app uses iOS file protection and declares that it uses no non-exempt encryption. The model, vocabulary, runtime notices and privacy policy ship in the app.

## App Review notes for 0.4.0

MSpeech is a free, offline Burmese dictation app. There are no accounts, purchases, or public posts, and features are identical in all regions.

Standalone dictation: Open MSpeech, tap the microphone, grant Microphone permission, and say “မင်္ဂလာပါ” (mingalaba, “hello”). Pause for two seconds to transcribe and save to history, then tap Copy to paste elsewhere. No companion app is needed.

Optional speech models: Freococo works offline on first launch. Open Menu → View Models to download Nara SAR (450 MB) or Raj-0.6B (847 MB) from Hugging Face and enable it. Dictate a phrase, open its ••• menu, and select the model to compare transcripts locally on device. Licenses are in the app and at https://github.com/eimg/mspeech/blob/main/THIRD_PARTY_NOTICES.md.

Optional MBoard companion (iOS 18+): Install MBoard (0.2.2+), enable Allow Full Access, grant MSpeech Microphone permission, and enable Live Activities. With MBoard visible in a focused text field, trigger the “Dictate with MBoard” shortcut. Background audio keeps the mic active during the user-started session (audio between phrases is discarded). Pause to insert each phrase; run the shortcut again or tap Stop in MSpeech’s banner to end (also ends after 2 idle minutes).

Optional translation works without a companion. In Menu → View Models download the English model, then tap Translate on a saved Burmese note. Tap the language to change it on iOS 18 or later. Apple may prompt for language downloads. Menu → Default Translation Language shows offline readiness.

Keyboard translation requires the matching MBoard 0.4.0 keyboard, Full Access and iOS 18 or later. Finish dictation, choose English in MSpeech, assign Translate with MBoard to Back Tap on iPhone and focus the MBoard practice field. Select “မင်္ဂလာပါ” or leave the cursor in the short draft. Trigger the shortcut. Review the translation and tap အစားထိုးပါ, then Undo. Translation requires neither Live Activities nor microphone access.

## Local verification · December 10, 2026

Debug checks covered the standalone recorder, a simulated keyboard reply with the installed English model, missing-model guidance, default languages, saved versions, cancellation and the dictation shortcut. The iPad simulator ran without MBoard and matched all 11 local reference translations. The signed Debug app and Live Activity extension both report 0.4.0 (7). These checks did not produce a distribution archive.

## Before submission

- Check the previous 0.3.0 draft and build selection in App Store Connect. Verify each companion’s availability before mentioning its features in public metadata. Neither app requires the other for standalone recording.
- Test downloads, cancellation, relaunch offline, Back Tap with installed and missing languages, and recovery from interruptions on a physical iPhone. Check selected and whole drafts in several apps.
- Verify versions, entitlements, privacy manifests, licenses, export compliance, age ratings, review contact, screenshots and the signed distribution build. No 0.4.0 upload or submission is implied by this source checkpoint.

## Preparation review — December 8, 2026

- Release archive built with Xcode 27.2 / iOS 27.2 SDK. The app and Live Activity extension use version 0.3.0 (6), and the device build is installed on the maintainer’s iPhone.
- Simulator suite: 8 UI tests and 28 speech/state tests passed with no failures. Three opt-in cases were skipped: live installed-shortcut integration and the two optional remote model downloads. These skips do not verify those flows.
- Fresh iPhone and iPad screenshots capture the current menu and optional model screen. The screenshot capture is repeatable through the opt-in UI test.
- Distribution export succeeded using the existing App Store Connect API signing credentials. The initial account-only CLI export failed because Xcode has no signed-in account/local distribution identity; the established API/cloud signing path works. Preserve that path for future releases.
- Fresh physical speech, airplane-mode dictation and multi-app/lock/Back Tap checks remain manual release checks. Simulator inference and state tests do not establish physical audio behavior.

- Apple `altool --validate-app` accepted the signed distribution IPA with no errors. The 0.3.0 App Store Connect draft has the description, What’s New and reviewer notes staged; it has not been submitted.

- Signed distribution artifacts are saved locally under `releases/MSpeech-0.3.0-6.xcarchive` and `releases/MSpeech-0.3.0-6.ipa` (ignored by Git).
