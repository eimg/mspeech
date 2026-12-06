# MSpeech App Store information

| Field | Value |
| --- | --- |
| App Store name | MSpeech - Burmese Voice Typing |
| Home Screen name | MSpeech |
| App Store Connect | [MSpeech draft](https://appstoreconnect.apple.com/apps/6842864203/distribution/ios/version/inflight) |
| Apple ID / SKU | 6842864203 / com.eimg.burmesespeech |
| Version and build | 0.1 (2) |
| Subtitle | Offline Burmese dictation |
| Category | Utilities |
| Price | Free |
| Keywords | Myanmar,voice,speech to text,transcription,notes,keyboard |
| Privacy policy URL | https://github.com/eimg/mspeech/blob/main/PRIVACY.md |
| Support URL | https://github.com/eimg/mspeech/blob/main/SUPPORT.md |
| Support email | eimg@fairwayweb.com |

## Maintaining the public links

The public [mspeech repository](https://github.com/eimg/mspeech) hosts the app source, support documents, privacy policy, credits and issue tracker. The app bundles the privacy policy from this repository. When the policy changes, update the document here and rebuild the app.

## Description

Speak a short phrase in Burmese and MSpeech turns it into text on your iPhone or iPad. Tap the microphone and pause when you finish. Recognition works offline, even on the first launch. Copy a result into another app or revisit it in your history, grouped by day. Delete individual transcripts whenever you like.

## Screenshots

Upload the three portrait PNGs in each folder in filename order. The light screenshot shows fictional Burmese transcript history, the dark screenshot shows the recorder, and the last screenshot shows the enabled MBoard session. The third image captures the in-app banner after tapping the MBoard button.

| App Store Connect display | Files | Size |
| --- | --- | --- |
| Large iPhone with Dynamic Island | [iPhone screenshots](AppStore/Screenshots/iPhone/) | 1320 × 2868 |
| 13-inch iPad | [iPad screenshots](AppStore/Screenshots/iPad/) | 2064 × 2752 |

## App privacy

The shipping app processes dictation on the device. It collects no audio, transcripts, identifiers, usage analytics or tracking data for the developer. Users can choose to contact support outside the app. Use the public policy to review the answers in App Store Connect for the build being submitted.

For this version, the App Privacy answer is **Data Not Collected**. The app uses iOS file protection and declares that it uses no non-exempt encryption. The model, vocabulary, runtime notices and privacy policy ship in the app.

## Notes for App Review

The attached iPhone recording (MSpeech-0.1-build-2-iPhone-dictation.mp4) shows a Burmese phrase being dictated, saved in history, and copied.

MSpeech is a free dictation tool for Burmese speakers who want to write messages or notes by voice, including without internet access. Features are the same in every region. There are no accounts, purchases, or public posts.

Open MSpeech, tap the large microphone, allow microphone access, and say “မင်္ဂလာပါ” (mingalaba, “hello”). Pause for two seconds. The transcript appears in history. Tap its copy icon to paste it elsewhere. No sample file or companion app is needed.

Optional keyboard dictation (screenshot 3) uses MBoard 0.2.0 or later. Add MBoard in iOS Keyboard settings and allow Full Access. In MSpeech, tap “MBoard တွင် အသံဖြင့် စာရိုက်ရန်”. In a text field, switch to MBoard, tap its microphone, speak, and pause to insert the text. Background audio keeps the microphone available during this user-started session. Audio between phrases is discarded. Close the banner to end the session, or it ends after two idle minutes.

On iOS 18 or later, the separate Dictate with MBoard shortcut records a single phrase for the active keyboard. Pause, tap the keyboard waveform, or run the same shortcut again while speaking to finish. The microphone and Live Activity end after the phrase. Starting the shortcut without speaking also releases the microphone.

Freococo handles live dictation offline from the first launch. The MSpeech screen offers optional Nara SAR (450 MB) and Raj-0.6B (847 MB) model files from Hugging Face. All inference runtimes ship in the app. No external service receives audio or transcripts. Enable either or both, then open the ••• menu on a new standalone dictation to run a model or switch between saved transcripts. Model and runtime credits and licenses are available in the app and at https://github.com/eimg/mspeech/blob/main/THIRD_PARTY_NOTICES.md. MSpeech provides general-purpose dictation.

## Companion availability

On December 5, 2026, App Store Connect listed MBoard 0.2.0 as Ready for Sale. This version includes the integrated keyboard microphone. Standalone MSpeech dictation also works without MBoard.
