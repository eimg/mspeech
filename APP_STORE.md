# MSpeech App Store information

**0.6.0 (13) · December 18, 2026** is the unreleased source candidate for iPhone and iPad. It includes the long-note and system voice changes made after the December 17 export. No build has been uploaded, submitted for review or released for 0.6.0.

On December 17, App Store Connect listed MSpeech 0.5.0 (11) and MBoard 0.5.0 (30) as available. The archived MBoard build 30 includes both **Dictate with MBoard** and **Translate with MBoard**. Users migrating from older MSpeech actions can follow MBoard → Help & Info and then check Back Tap.

| Field | Value |
| --- | --- |
| App Store name | MSpeech - Burmese Voice Typing |
| Home Screen name | MSpeech |
| App Store Connect | [MSpeech in App Store Connect](https://appstoreconnect.apple.com/apps/6842864203/distribution/ios/version/inflight) |
| Apple ID / SKU | 6842864203 / com.eimg.burmesespeech |
| Release candidate | 0.6.0 (13), iPhone and iPad app only |
| Last verified store version | 0.5.0 (11) on December 17 |
| Subtitle | Offline Burmese dictation |
| Category | Utilities |
| Price | Free |
| Keywords | Myanmar,voice,speech to text,transcription,notes,read aloud,translation |
| Privacy policy URL | https://github.com/eimg/mspeech/blob/main/PRIVACY.md |
| Support URL | https://github.com/eimg/mspeech/blob/main/SUPPORT.md |
| Support email | eimg@fairwayweb.com |

## Maintaining the public links

The public [mspeech repository](https://github.com/eimg/mspeech) hosts the app source, support documents, privacy policy, credits and issue tracker. The app bundles the privacy policy from this repository. When the policy changes, update the document here and rebuild the app.

## Description for 0.6.0

Turn spoken Burmese into text on your iPhone or iPad. Recognition works offline from the first launch. Tap the microphone for a quick note and pause to finish. For a longer conversation, tap ∞ to keep listening through pauses, screen lock and app switches. Pause and resume when you need to, then tap Stop to save the note in history.

Browse notes by date, search within a long note and edit a paragraph or the whole transcript. On a wide iPad, select a note on the left and work with it on the right. Copy or share the version you choose. Tap the waveform to replay your recording. With an optional speech model installed, you can compare another transcription of a saved recording.

Read Burmese and English aloud offline. Type or paste text, choose a voice and adjust the speed. One Nara voice is included and three more are available to download. Listen to other languages and supported translations with installed Apple voices. Apple voices are for playback only.

Save a reading from Read Aloud, a transcript or an English translation. Keep MSpeech open while it prepares an M4A file. Open Saved Audio to listen again or share the file. You can also share the original microphone recording from the note menu.

Translate saved notes offline with an optional 266 MB download. The installed English model uses 424 MB. On iOS 18 or later, choose another supported language to translate from the English result. Apple Translation may need an additional download. Review important details such as names, dates and numbers.

MSpeech works without an account or keyboard. If you also use MBoard, the two apps can reuse downloaded voices and the English model. Each app keeps its own notes.

## What’s New in 0.6.0

- Listen to text and translated notes with installed Apple voices. Tap the voice name in Read Aloud to switch between Automatic, System Voices and Nara voices.
- Long-note previews skip blank lines and leave the original transcript intact.
- Save readings of Burmese notes, English translations or pasted text. Play them again or share M4A files from Saved Audio.
- Replay your original recording, jump to a paragraph or share the recording from the note menu. Recordings stay on your device until deleted. Choose a shorter retention period or turn off saving in Menu → Original Recordings.
- Browse history and read the selected note side by side on a wide iPad.
- Tap Stop to save a continuous note in history. Open Details to search, edit or translate it. Tap the translate icon with the back arrow to return to the original.
- The optional English translation download is now 266 MB. Existing installations keep working.

## App Review notes for 0.6.0

In Read Aloud, choose System Voices and an installed language. Play a matching passage and change speed. Save Audio is available with Nara voices. Choose Htet Myat for the export check below.

Tap the speaker button on the main screen. Enter “မင်္ဂလာပါ။ Hello.” and tap Save Audio (the down arrow beside Play). Open Menu → Saved Audio and keep the app in the foreground. When the reading shows Ready, play it or open its menu and choose Share Audio. This works without microphone access. Saved readings are independent of note history. To delete them, use Clear Saved Audio in the library menu.

Tap the microphone, allow access and say “မင်္ဂလာပါ” (mingalaba, “hello”). Pause for about two seconds. The note appears in history. Tap the waveform to listen or the translation icon to download the optional English model. In the note menu, Share sends text and Share Original Recording sends the microphone audio. On a wide iPad, save two notes to see the two-pane history.

To test background audio, tap ∞, speak, lock the screen or switch apps, then continue speaking. Return to MSpeech and tap the red Stop button. The saved note appears at the top of history. Tap Details to open it. Background microphone access supports this user-started continuous recording. Quick dictation ends on backgrounding. Read Aloud stops when the app goes into the background.

No account, keyboard or shortcut setup is required. The app has no Live Activity extension. Speech recognition and reading work offline without extra downloads.

## Screenshots

The screenshots show a fictional Burmese note with its saved English translation, dark-mode history, the optional models, Read Aloud and Saved Audio. Wide iPad history uses two panes. The included recognizer is Freococo and the included reading voice is Htet Myat.

| App Store Connect display | Files | Size |
| --- | --- | --- |
| iPhone with Dynamic Island | [iPhone screenshots](AppStore/Screenshots/iPhone/) | 1320 × 2868 |
| 13-inch iPad | [iPad screenshots](AppStore/Screenshots/iPad/) | 2064 × 2752 |

For a clean Saved Audio library, use fresh simulators. To capture the images, set `TEST_RUNNER_MSPEECH_STORE_APPEARANCE=light` or `dark` and run `BurmeseSpeechUITests/DictationTests/testCaptureAppStoreScreenshots` on an iPhone Pro Max and a 13-inch iPad simulator. Set the simulator appearance to match and override the status bar to 9:41 with a full battery before capture. Export the named PNG attachments with `xcresulttool export attachments`. Screenshot fixtures exist only in Debug simulator builds.

## App privacy

Speech recognition, reading and translation run on the device. MSpeech temporarily stores pending audio and text in protected app storage excluded from backups. It deletes processed queue files after transcription. By default, MSpeech keeps a separate original recording on the device, outside backups, until deleted. Menu → Original Recordings offers Off and automatic removal after 7 or 30 days. Saved text and translations may be backed up. Saving a reading keeps a separate copy of the full text, voice name, speed, date and generated file in protected private storage outside backups. Delete these copies in Saved Audio. Sharing a file uses the system share sheet. Optional recognition models come from Hugging Face. New English downloads and optional voices come from GitHub. iOS manages Apple language downloads.

The bundled privacy manifest declares no tracking or collected data. Confirm the **Data Not Collected** answer in App Store Connect against the [privacy policy](PRIVACY.md) before submission. The app declares no non-exempt encryption.

## Superseded December 17 verification for 0.6.0 (13)

Keep the earlier archive and matching symbols in `releases/MSpeech-0.6.0-13.xcarchive`. **Do not upload the December 17 `releases/MSpeech-0.6.0-13.ipa`.** Its checksum and validation below predate the latest changes.

- Apple’s `altool --validate-app` reported no errors. The IPA is 149,216,574 bytes. Its SHA-256 is `3701e092c9d72ce6e2799796a247719322a9d2346e91b70bbb0d416c6e62b704`.
- Both signatures passed verification. The archive, distribution binary and debug symbols share the same UUID. The export has debugging disabled, the shared App Group, background audio and no app extension or App Intents metadata. Model and voice files, license notices, privacy policy and privacy manifest matched the repository.
- Installed the development-signed Release app from the archive over 0.5.0 (11) on a paired iPhone 15 Plus. Verified version 0.6.0 (13) and successful launch.
- The public privacy and support documents matched the local copies. GitHub’s published sizes and SHA-256 digests for both English translation files matched the app’s expected values.
- On the iPhone simulator, 58 unit tests passed with no failures. Four optional tests were skipped for the English reference translations, background transfer and the Nara and Raj downloads.
- Light and dark screenshot tests passed on iPhone 18 Pro Max and 13-inch iPad Pro simulators. Verified the dimensions and opacity of all ten PNGs. The light-mode test saved a reading and waited for the audio to become ready on both devices.

## Before submitting 0.6.0

- Test the microphone, airplane mode, pauses, screen lock, app switches, call interruptions and audio route changes on a physical iPhone. Verify that paused speech is absent and that relaunch recovers completed sections without duplicating a note.
- Check paragraph edits, translation language downloads, offline playback, headphone removal and microphone handoff. Pause a model download, relaunch, resume and cancel. Verify shared English and voice installations with the updated MBoard.
- After device testing, archive and export the updated source to a distinct location, verify the new checksum, signatures, resources and symbols, and repeat Apple validation. Record the new results before upload.
- Once authorized, upload the IPA, wait for processing and select build 13 for MSpeech 0.6.0. Add the description, release notes, reviewer instructions and screenshots. Confirm privacy answers and release settings before submission.

## Previous builds

### 0.5.1 (12) · Superseded local candidate

The archive and symbols are in `releases/MSpeech-0.5.1-12.xcarchive`. No upload, submission or release was made for build 12.

The local App Store distribution export is `releases/MSpeech-0.5.1-12.ipa` (SHA-256 `fbd009e936aabcae5a536783e4dba957d2855b2f58ef693570a68a560cdf3839`). The signature, version, entitlements and matching debug symbols were checked. The simulator run passed 46 unit tests and five selected UI tests. Four optional tests were skipped.

### 0.5.0 (11) · Previous release

#### Local verification · December 16, 2026

The unsigned iOS Release build passed. The bundle reports 0.5.0 (11), includes the audio background mode and matches the repository privacy policy and pinned Freococo and Htet Myat checksums. It contains no app extension or App Intents metadata.

Across iOS 27.2 simulator runs, 76 distinct tests passed. An initial run stalled waiting for a menu animation. Clear History and the remaining tests passed on rerun. Screenshot capture passed on iPhone 18 Pro Max and 13-inch iPad Pro. Six opt-in cases were skipped covering the English reference and background transfer fixtures, Raj and Nara downloads, the temporary Raj installation and shared Shoon playback. Physical microphone and installed Apple language checks remain open.

#### Signed candidate · December 16, 2026

The local archive and distribution IPA were built from [cdada51](https://github.com/eimg/mspeech/commit/cdada5109b875c93fa7fbf77b3ec3e287cc0a209). Both signatures passed verification. The exported app has the shared App Group, debugging disabled, matching debug symbols, background audio, verified model and voice files, license notices and the bundled privacy policy. Apple’s `altool --validate-app` reported no errors.

- Archive and debug symbols are in `releases/MSpeech-0.5.0-11.xcarchive`.
- The distribution package is `releases/MSpeech-0.5.0-11.ipa` (148,933,342 bytes).
- IPA SHA-256 is `f47396f93f44a72a37a12e8dd09bafd0a469ab61f075ce0e770f1259e16730a0`.

### 0.4.1 (10) · December 11, 2026

Build 10 added pause and resume for model downloads and protected shared installations during removal. The archive predates the saved-note download prompt fix and removal of MSpeech’s keyboard guides, actions and Live Activity.

The 74 distinct simulator tests that passed covered pause across relaunch, English background transfer, model verification and sharing, Raj and Nara recognition, the 11 English reference translations and the 90-sentence shortcut draft. English and Raj transfers used local mirrors. Nara used the pinned remote download. The two live microphone tests and screenshot capture were outside that run.

### App Store Connect · 0.4.1 (9) · December 10, 2026

Apple validated and processed build 9. It was attached to the 0.4.1 draft with release after approval enabled. The signed archive and IPA are stored locally under `releases/MSpeech-0.4.1-9.*`. The app and extension versions, distribution signatures, shared App Group and embedded speech model were verified.

### Local verification · December 10, 2026

Debug checks covered the standalone recorder, a simulated keyboard reply with the installed English model, missing-model guidance, default languages, saved versions, cancellation and the dictation shortcut. The iPad simulator ran without MBoard and matched all 11 local reference translations. The signed Debug app and Live Activity extension both report 0.4.0 (7). The screenshot tests also passed on iPhone 18 Pro Max and 13-inch iPad Pro simulators.

### Withdrawn 0.4.0 submission · December 10, 2026

Apple validated and processed 0.4.0 (8). The app and Live Activity extension share the version and build number. The distribution signature and App Group were checked. The signed IPA and archive are under `releases/MSpeech-0.4.0-8.*` locally.

Build 8 replaces build 7 with a transparent recorder inset. Simulator tests checked live drafts, large text and scrolling the last note above the microphone. The draft reached Ready for Review with build 8, updated description, release notes, reviewer instructions and three verified screenshots per display. The maintainer withdrew the submission before review to prepare 0.4.1.

### Preparation review — December 8, 2026

- Release archive built with Xcode 27.2 / iOS 27.2 SDK. The app and Live Activity extension use version 0.3.0 (6), and the device build is installed on the maintainer’s iPhone.
- Simulator suite: 8 UI tests and 28 speech/state tests passed with no failures. Three opt-in cases were skipped: live installed-shortcut integration and the two optional remote model downloads. These skips do not verify those flows.
- Fresh iPhone and iPad screenshots capture the current menu and optional model screen. The screenshot capture is repeatable through the opt-in UI test.
- Distribution export succeeded using the existing App Store Connect API signing credentials. The initial account-only CLI export failed because Xcode has no signed-in account/local distribution identity; the established API/cloud signing path works. Preserve that path for future releases.
- Fresh physical speech, airplane-mode dictation and multi-app/lock/Back Tap checks remain manual release checks. Simulator inference and state tests do not establish physical audio behavior.

- Apple `altool --validate-app` accepted the signed distribution IPA with no errors. Version 0.3.0 was Ready for Distribution when the 0.4.0 draft was created.

- Signed distribution artifacts are saved locally under `releases/MSpeech-0.3.0-6.xcarchive` and `releases/MSpeech-0.3.0-6.ipa` (ignored by Git).
