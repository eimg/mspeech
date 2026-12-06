# MSpeech App Store information

| Field | Value |
| --- | --- |
| App Store name | MSpeech - Burmese Voice Typing |
| Home Screen name | MSpeech |
| App Store Connect | [MSpeech in App Store Connect](https://appstoreconnect.apple.com/apps/6842864203/distribution/ios/version/inflight) |
| Apple ID / SKU | 6842864203 / com.eimg.burmesespeech |
| Submitted for App Review | 0.1.1 |
| Current Xcode version and build | 0.2 (3) |
| Subtitle | Offline Burmese dictation |
| Category | Utilities |
| Price | Free |
| Keywords | Myanmar,voice,speech to text,transcription,notes,keyboard |
| Privacy policy URL | https://github.com/eimg/mspeech/blob/main/PRIVACY.md |
| Support URL | https://github.com/eimg/mspeech/blob/main/SUPPORT.md |
| Support email | eimg@fairwayweb.com |

The listing and review notes below describe the current 0.2 source. The local 0.2 (3) archive created on December 6 predates the history calendar, the shortcut’s keyboard readiness check, and the multichannel microphone and haptics updates. Create a fresh archive from the intended revision before using these notes for an upload.

## Maintaining the public links

The public [mspeech repository](https://github.com/eimg/mspeech) hosts the app source, support documents, privacy policy, credits and issue tracker. The app bundles the privacy policy from this repository. When the policy changes, update the document here and rebuild the app.

## Description for 0.2

Speak a short phrase in Burmese and MSpeech turns it into text on your iPhone or iPad. Tap the microphone and pause when you finish. Recognition works offline, even on the first launch. Copy a result into another app or revisit it in your history, grouped by day. Delete individual transcripts whenever you like.

For a second opinion on a phrase, download Nara SAR or Raj-0.6B from the Info screen. Compare their wording with the live transcript and choose which version to copy. With the MBoard keyboard, you can also dictate directly into a text field.

## What’s New in 0.2

Compare versions of a Burmese phrase with two optional on-device speech models, Nara SAR and Raj-0.6B. MSpeech remembers which version you selected for each phrase. Once you have transcripts on seven different days, use the calendar to jump to a saved date. On iOS 18 or later, Dictate with MBoard releases the microphone after one phrase. Dictation picks up speech on multichannel microphones, and MBoard can give haptic feedback during a voice session.

## Screenshots

Upload the three portrait PNGs in each folder in filename order. The light screenshot shows fictional Burmese transcript history, the dark screenshot shows the recorder, and the last screenshot shows the enabled MBoard session. The third image captures the in-app banner after tapping the MBoard button.

| App Store Connect display | Files | Size |
| --- | --- | --- |
| Large iPhone with Dynamic Island | [iPhone screenshots](AppStore/Screenshots/iPhone/) | 1320 × 2868 |
| 13-inch iPad | [iPad screenshots](AppStore/Screenshots/iPad/) | 2064 × 2752 |

## App privacy

MSpeech 0.2 processes dictation on the device. It collects no audio, transcripts, identifiers, usage analytics or tracking data for the developer. Users can choose to contact support outside the app. Use the public policy to review the answers in App Store Connect for the build being submitted.

For this version, the App Privacy answer is **Data Not Collected**. The app uses iOS file protection and declares that it uses no non-exempt encryption. The model, vocabulary, runtime notices and privacy policy ship in the app.

## App Review notes for 0.2

MSpeech is a free dictation tool for Burmese speakers who want to write messages or notes by voice, including without internet access. Features are the same in every region. There are no accounts, purchases, or public posts.

Open MSpeech, tap the large microphone, allow microphone access, and say “မင်္ဂလာပါ” (mingalaba, “hello”). Pause for two seconds. The transcript appears in history. Tap its copy icon to paste it elsewhere. No sample file or companion app is needed.

Optional keyboard dictation (screenshot 3) uses MBoard 0.2.0 or later. Add MBoard in iOS Keyboard settings and allow Full Access. In MSpeech, tap “MBoard တွင် အသံဖြင့် စာရိုက်ရန်”. In a text field, switch to MBoard, tap its microphone, speak, and pause to insert the text. Background audio keeps the microphone available during this user-started session. Audio between phrases is discarded. Close the banner to end the session, or it ends after two idle minutes.

To test the separate Dictate with MBoard shortcut on iOS 18 or later, use a paired MBoard 0.2.1 build, grant MSpeech microphone access and enable Live Activities. Focus a text field with the MBoard typing keyboard visible before triggering the shortcut. If the keyboard cannot confirm the cursor was ready, the microphone stays off. Pause, tap the keyboard waveform, or run the same shortcut again while speaking to finish. The microphone and Live Activity end after one phrase or six seconds without speech. MBoard inserts the phrase at the original cursor. If you move the cursor during dictation, tap “စာထည့်ရန်” to insert the pending text.

Freococo handles live dictation offline from the first launch. Tap the Info button in the upper right to find Speech models. Download Nara SAR (450 MB) or Raj-0.6B (847 MB) from Hugging Face and turn on Enable model. Return to the recorder, dictate a new phrase, then open its ••• menu and choose the downloaded model. Reopen the menu to switch between saved transcripts. The chosen wording stays selected when you reopen the app. All recognition runs on the device. Model and runtime credits and licenses are available in the app and at https://github.com/eimg/mspeech/blob/main/THIRD_PARTY_NOTICES.md.

## Companion availability

On December 5, 2026, App Store Connect listed MBoard 0.2.0 as Ready for Sale. This version includes the integrated keyboard microphone. Standalone MSpeech dictation also works without MBoard.
