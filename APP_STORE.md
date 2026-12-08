# MSpeech App Store information

| Field | Value |
| --- | --- |
| App Store name | MSpeech - Burmese Voice Typing |
| Home Screen name | MSpeech |
| App Store Connect | [MSpeech in App Store Connect](https://appstoreconnect.apple.com/apps/6842864203/distribution/ios/version/inflight) |
| Apple ID / SKU | 6842864203 / com.eimg.burmesespeech |
| Current App Store release | 0.2 (3) |
| Prepared for submission | 0.2.2 (5) |
| Subtitle | Offline Burmese dictation |
| Category | Utilities |
| Price | Free |
| Keywords | Myanmar,voice,speech to text,transcription,notes,keyboard |
| Privacy policy URL | https://github.com/eimg/mspeech/blob/main/PRIVACY.md |
| Support URL | https://github.com/eimg/mspeech/blob/main/SUPPORT.md |
| Support email | eimg@fairwayweb.com |

## Maintaining the public links

The public [mspeech repository](https://github.com/eimg/mspeech) hosts the app source, support documents, privacy policy, credits and issue tracker. The app bundles the privacy policy from this repository. When the policy changes, update the document here and rebuild the app.

## Current source changes to verify before submission

The current source moves Speech Models, App Information and Clear History to the home screen menu. The MBoard guide is under **Menu → App Information → MBoard တွင် အသုံးပြုရန်**. Companion sessions now start with **Dictate with MBoard**; the home screen no longer offers the earlier session-start button. MBoard’s embedded recognizer is an unreleased, independent workflow with its own Microphone permission and bundled quantized model. Validate the matching app builds before submitting these instructions.

## Description for 0.2.2

Speak a short phrase in Burmese and MSpeech turns it into text on your iPhone or iPad. Tap the microphone and pause when you finish. Recognition works offline, even on the first launch. Copy a result into another app or revisit it in your history, grouped by day. Delete individual transcripts whenever you like.

For a second opinion on a phrase, download Nara SAR or Raj-0.6B from Menu → Speech Models. Compare their wording with the live transcript and choose which version to copy. With the MBoard keyboard, you can also dictate directly into a text field.

## What’s New in 0.2.2

Once you have transcripts on seven different days, use the calendar to jump to a saved date. Dictation now picks up speech on multichannel microphones, and MBoard can give haptic feedback during a voice session. Dictate several phrases into the same text field with one Back Tap session. Pause to insert each phrase, speak again when the text appears, and double-back-tap to turn off the microphone. On iPhone with iOS 18 or later, open Menu → App Information → MBoard တွင် အသုံးပြုရန် for a Burmese guide to setting up Back Tap with MBoard 0.2.2 or later. Earlier MSpeech builds also support in-app sessions with older MBoard versions.

## Screenshots

Upload the three portrait PNGs in each folder in filename order. The light screenshot shows fictional Burmese transcript history, the dark screenshot shows the recorder, and the last screenshot shows the enabled MBoard session. The existing third image captures the earlier in-app session button workflow. Recapture it from an active Dictate with MBoard shortcut session before submitting the current UI; verify that the other images match the new menu as well.

| App Store Connect display | Files | Size |
| --- | --- | --- |
| Large iPhone with Dynamic Island | [iPhone screenshots](AppStore/Screenshots/iPhone/) | 1320 × 2868 |
| 13-inch iPad | [iPad screenshots](AppStore/Screenshots/iPad/) | 2064 × 2752 |

## App privacy

MSpeech 0.2.2 processes dictation on the device. It collects no audio, transcripts, identifiers, usage analytics or tracking data for the developer. Users can choose to contact support outside the app. Use the public policy to review the answers in App Store Connect for the build being submitted.

For this version, the App Privacy answer is **Data Not Collected**. The app uses iOS file protection and declares that it uses no non-exempt encryption. The model, vocabulary, runtime notices and privacy policy ship in the app.

## App Review notes for 0.2.2

MSpeech is a free dictation tool for Burmese speakers who want to write messages or notes by voice, including without internet access. Features are the same in every region. There are no accounts, purchases, or public posts.

Open MSpeech, tap the large microphone, allow microphone access, and say “မင်္ဂလာပါ” (mingalaba, “hello”). Pause for two seconds. The transcript appears in history. Tap its copy icon to paste it elsewhere. No sample file or companion app is needed.

Optional companion keyboard dictation uses Dictate with MBoard on iOS 18 or later with MBoard 0.2.2 or later. Add MBoard in iOS Keyboard settings and allow Full Access. The current source has no in-app session-start button. Background audio keeps the microphone available during a user-started shortcut session. Audio between phrases is discarded. Stop the session from MSpeech’s banner or trigger the shortcut again; it also ends after two idle minutes. The existing third screenshot needs refreshing for this flow.

To test the separate Dictate with MBoard shortcut on iOS 18 or later, install MBoard 0.2.2 or later, grant MSpeech microphone access and enable Live Activities. Focus a text field with the MBoard typing keyboard visible before triggering the shortcut. If the keyboard cannot confirm the cursor was ready, the microphone stays off. Pause to insert a phrase, then speak again after the text appears. Run the shortcut again to close the microphone and Live Activity. The session also ends after two idle minutes. MBoard inserts the phrase at the original cursor. If you move the cursor during dictation, tap “စာထည့်ရန်” to insert the pending text.

Freococo handles live dictation offline from the first launch. Open Menu → Speech Models. Download Nara SAR (450 MB) or Raj-0.6B (847 MB) from Hugging Face and turn on Enable model. Return to the recorder, dictate a new phrase, then open its ••• menu and choose the downloaded model. Reopen the menu to switch between saved transcripts. The chosen wording stays selected when you reopen the app. All recognition runs on the device. Model and runtime credits and licenses are available in the app and at https://github.com/eimg/mspeech/blob/main/THIRD_PARTY_NOTICES.md.

## Companion availability

On December 7, 2026, App Store Connect listed MBoard 0.2.1 as Ready for Sale. That keyboard supports the in-app session button in earlier MSpeech builds. The current MSpeech source uses the shortcut workflow and requires MBoard 0.2.2 or later for companion dictation. Before submitting, confirm reviewers can install MBoard 0.2.2 or later for the shortcut test. Standalone MSpeech dictation works without MBoard.
