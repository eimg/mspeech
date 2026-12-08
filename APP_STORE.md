# MSpeech App Store information

| Field | Value |
| --- | --- |
| App Store name | MSpeech - Burmese Voice Typing |
| Home Screen name | MSpeech |
| App Store Connect | [MSpeech in App Store Connect](https://appstoreconnect.apple.com/apps/6842864203/distribution/ios/version/inflight) |
| Apple ID / SKU | 6842864203 / com.eimg.burmesespeech |
| Current App Store release | 0.2.2 (5), verified December 8, 2026 |
| Prepared for submission | 0.3.0 (6) |
| Subtitle | Offline Burmese dictation |
| Category | Utilities |
| Price | Free |
| Keywords | Myanmar,voice,speech to text,transcription,notes,keyboard |
| Privacy policy URL | https://github.com/eimg/mspeech/blob/main/PRIVACY.md |
| Support URL | https://github.com/eimg/mspeech/blob/main/SUPPORT.md |
| Support email | eimg@fairwayweb.com |

## Maintaining the public links

The public [mspeech repository](https://github.com/eimg/mspeech) hosts the app source, support documents, privacy policy, credits and issue tracker. The app bundles the privacy policy from this repository. When the policy changes, update the document here and rebuild the app.

## Release scope

MSpeech 0.3.0 moves Speech Models, App Information and Clear History into the home screen menu. The MBoard guide is under **Menu → App Information → MBoard တွင် အသုံးပြုရန်**. Companion sessions start with **Dictate with MBoard** and continue across phrases until explicitly stopped or idle for two minutes. The earlier in-app session-start button is removed. MBoard 0.3.0 also adds an independent embedded recognizer with its own Microphone permission; it does not require MSpeech.

## Description for 0.3.0

Speak a short phrase in Burmese and MSpeech turns it into text on your iPhone or iPad. Tap the microphone and pause when you finish. Recognition works offline, even on the first launch. Copy a result into another app or revisit it in your history, grouped by day. Delete individual transcripts whenever you like.

For a second opinion on a phrase, download Nara SAR or Raj-0.6B from Menu → Speech Models. Compare their wording with the live transcript and choose which version to copy. With the MBoard keyboard, you can also dictate directly into a text field.

## What’s New in 0.3.0

Find Speech Models, App Information and Clear History in the new home screen menu. Use Dictate with MBoard to keep a Back Tap dictation session open across several phrases: pause to insert each phrase and trigger the shortcut again to stop. The updated MBoard guide explains setup, and matching MBoard builds coordinate microphone use with the keyboard’s own dictation.

## Screenshots

Upload the three portrait PNGs in each folder in filename order, replacing the existing assets for the new version. They show fictional Burmese transcript history in light and dark appearances, followed by Speech Models. All images are captured from the 0.3.0 UI; the earlier Info button and in-app MBoard start button are no longer shown. The model screen shows that Nara and Raj require optional downloads; only Freococo is bundled.

| App Store Connect display | Files | Size |
| --- | --- | --- |
| iPhone with Dynamic Island | [iPhone screenshots](AppStore/Screenshots/iPhone/) | 1320 × 2868 |
| 13-inch iPad | [iPad screenshots](AppStore/Screenshots/iPad/) | 2064 × 2752 |

The capture is opt-in: set `TEST_RUNNER_MSPEECH_STORE_APPEARANCE=light` or `dark` and run `BurmeseSpeechUITests/DictationTests/testCaptureAppStoreScreenshots` on an iPhone Pro Max and a 13-inch iPad simulator. Set the simulator appearance to match and override the status bar to 9:41 with a full battery before capture. Export the named PNG attachments with `xcresulttool export attachments`. Screenshot fixtures exist only in Debug simulator builds.

## App privacy

MSpeech 0.3.0 processes dictation on the device. It collects no audio, transcripts, identifiers, usage analytics or tracking data for the developer. Users can choose to contact support outside the app. Use the public policy to review the answers in App Store Connect for the build being submitted.

For this version, the App Privacy answer is **Data Not Collected**. The app uses iOS file protection and declares that it uses no non-exempt encryption. The model, vocabulary, runtime notices and privacy policy ship in the app.

## App Review notes for 0.3.0

MSpeech is a free dictation tool for Burmese speakers who want to write messages or notes by voice, including without internet access. Features are the same in every region. There are no accounts, purchases, or public posts.

Open MSpeech, tap the large microphone, allow microphone access, and say “မင်္ဂလာပါ” (mingalaba, “hello”). Pause for two seconds. The transcript appears in history. Tap its copy icon to paste it elsewhere. No sample file or companion app is needed.

Optional companion keyboard dictation uses Dictate with MBoard on iOS 18 or later with MBoard 0.2.2 or later. Add MBoard in iOS Keyboard settings and allow Full Access. The current source has no in-app session-start button. Background audio keeps the microphone available during a user-started shortcut session. Audio between phrases is discarded. Stop the session from MSpeech’s banner or trigger the shortcut again; it also ends after two idle minutes.

To test the separate Dictate with MBoard shortcut on iOS 18 or later, install MBoard 0.2.2 or later, grant MSpeech microphone access and enable Live Activities. Focus a text field with the MBoard typing keyboard visible before triggering the shortcut. If the keyboard cannot confirm the cursor was ready, the microphone stays off. Pause to insert a phrase, then speak again after the text appears. Run the shortcut again to close the microphone and Live Activity. The session also ends after two idle minutes. MBoard inserts the phrase at the original cursor. If you move the cursor during dictation, tap “စာထည့်ရန်” to insert the pending text.

Freococo handles live dictation offline from the first launch. Open Menu → Speech Models. Download Nara SAR (450 MB) or Raj-0.6B (847 MB) from Hugging Face and turn on Enable model. Return to the recorder, dictate a new phrase, then open its ••• menu and choose the downloaded model. Reopen the menu to switch between saved transcripts. The chosen wording stays selected when you reopen the app. All recognition runs on the device. Model and runtime credits and licenses are available in the app and at https://github.com/eimg/mspeech/blob/main/THIRD_PARTY_NOTICES.md.

## Companion availability and review preparation

App Store Connect showed MSpeech 0.2.2 (5) and MBoard 0.2.2 (22) as Ready for Distribution on December 8, 2026. Reviewers can use MBoard 0.2.2 for the shortcut; full microphone-startup reservation protection requires the matching 0.3.0 pair. Standalone MSpeech dictation works without MBoard. Submit each build with its own notes and do not describe MBoard’s direct capture as an MSpeech feature.

The 0.3.0 draft stages the description, What’s New, review notes and refreshed screenshot sets. Build 0.3.0 (6) is uploaded, processed as VALID and selected in the unsubmitted draft. Recheck Data Not Collected, export compliance, current age-rating questions and reviewer contact details in App Store Connect. The upload and draft preparation do not submit the app for review.

## Preparation review — December 8, 2026

- Release archive built with Xcode 27.2 / iOS 27.2 SDK. The app and Live Activity extension use version 0.3.0 (6), and the device build is installed on the maintainer’s iPhone.
- Simulator suite: 8 UI tests and 28 speech/state tests passed with no failures. Three opt-in cases were skipped: live installed-shortcut integration and the two optional remote model downloads. These skips do not verify those flows.
- Fresh iPhone and iPad screenshots capture the current menu and optional model screen. The screenshot capture is repeatable through the opt-in UI test.
- Distribution export succeeded using the existing App Store Connect API signing credentials. The initial account-only CLI export failed because Xcode has no signed-in account/local distribution identity; the established API/cloud signing path works. Preserve that path for future releases.
- Fresh physical speech, airplane-mode dictation and multi-app/lock/Back Tap checks remain manual release checks. Simulator inference and state tests do not establish physical audio behavior.

- Apple `altool --validate-app` accepted the signed distribution IPA with no errors. The 0.3.0 App Store Connect draft has the description, What’s New and reviewer notes staged; it has not been submitted.

- Signed distribution artifacts are saved locally under `releases/MSpeech-0.3.0-6.xcarchive` and `releases/MSpeech-0.3.0-6.ipa` (ignored by Git).
