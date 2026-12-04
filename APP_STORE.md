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

MSpeech works offline without an account or companion app. Tap the microphone, allow access, say “မင်္ဂလာပါ” (mingalaba, “hello”), then pause for two seconds. The Burmese transcript appears on screen.

The keyboard microphone in screenshot 3 requires MBoard 0.2.0 or later with Full Access. The current App Store version is 0.1.5. During a user-started keyboard session, background audio keeps the microphone available while the user dictates in another app. MSpeech discards audio between phrases and releases the microphone when the user closes the session or after two idle minutes.

## Companion availability

On December 4, 2026, the U.S. App Store offered MBoard 0.1.5. That release supports pasting a transcript copied from MSpeech. The integrated keyboard microphone is present in the MBoard 0.2.0 development source. Verify that a compatible MBoard build is available to App Review before presenting the integrated keyboard workflow as publicly available. The standalone recording steps above work with the system keyboard.
