# MSpeech App Store information

| Field | Value |
| --- | --- |
| App Store name | MSpeech - Burmese Voice Typing |
| Home Screen name | MSpeech |
| App Store Connect | [MSpeech draft](https://appstoreconnect.apple.com/apps/6842864203/distribution/ios/version/inflight) |
| Apple ID / SKU | 6842864203 / com.eimg.burmesespeech |
| Version and build | 0.1 (2) |
| Subtitle | Offline Burmese dictation |
| Category | Productivity |
| Price | Free |
| Keywords | Myanmar,voice,speech to text,transcription,notes,keyboard |
| Privacy policy URL | https://github.com/eimg/MSpeech/blob/main/PRIVACY.md |
| Support URL | https://github.com/eimg/MSpeech/blob/main/SUPPORT.md |
| Support email | eimg@fairwayweb.com |

## Maintaining the public links

The public eimg/MSpeech repository hosts support documents, privacy, credits and the issue tracker. Publish policy or support updates there alongside the corresponding local changes. Keep the public privacy text identical to the copy bundled in the app. The private iOS source repository is eimg/MSpeech-iOS.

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

MSpeech works on first launch, including in airplane mode. No sign-in or companion app is required. Tap the large microphone, allow microphone access and say “မင်္ဂလာပါ” (hello). Pause for about two seconds. The recognized text appears in history. Tap the copy icon to paste the text into Notes. Open the ellipsis menu to delete the entry. The information button opens the offline privacy policy, licenses and support contacts.

On a device without a compatible MBoard installation, the “MBoard ရယူရန်” button below the recorder opens MBoard’s App Store listing. Standalone dictation remains available. With MBoard 0.2.0 or later installed, enable Full Access for MBoard and select it in a text field. Open MSpeech, tap “MBoard တွင် အသံဖြင့် စာရိုက်ရန်” below the recorder, then return to the text field and tap the keyboard microphone. A pause finishes the phrase. Keyboard phrases stay out of MSpeech history.

MSpeech uses the background audio mode to keep the microphone available while you return to that text field. Between phrases, it discards microphone input. Tap the close button in the blue session banner to release the microphone immediately. The session also ends after two idle minutes.

## Companion availability

On December 4, 2026, the U.S. App Store offered MBoard 0.1.5. That release supports pasting a transcript copied from MSpeech. The integrated keyboard microphone is present in the MBoard 0.2.0 development source. Verify that a compatible MBoard build is available to App Review before presenting the integrated keyboard workflow as publicly available. The standalone recording steps above work with the system keyboard.
