# MSpeech App Store information

## Changes since the local candidate

The development build adds **Saved Audio** for offline M4A export, explicit original recording sharing and a two-pane history on wide iPads. Saved readings contain text, voice, speed, date and generated audio in private, backup-excluded storage. Removing notes leaves saved readings intact. New English downloads come from GitHub and use 266 MB in transit and 424 MB installed. Check the new controls, screenshots, privacy disclosures and release metadata before preparing a new candidate.

## Archived candidate

**0.5.1 (12) · December 17, 2026** is the local release candidate. It replaces the 0.5.0 (11) package. The earlier Apple validation applies only to build 11. No upload, submission or release has been made for build 12.

**Release MBoard 0.5.1 first.** On December 16, App Store Connect showed MBoard 0.4.2 (28) available. The replacement actions are in [MBoard 0.5.1](https://github.com/eimg/mboard/blob/main/CHANGELOG.md). Existing shortcut users need to replace their MSpeech actions in Shortcuts using MBoard → Help & Info. Check Back Tap after migration.

| Field | Value |
| --- | --- |
| App Store name | MSpeech - Burmese Voice Typing |
| Home Screen name | MSpeech |
| App Store Connect | [MSpeech in App Store Connect](https://appstoreconnect.apple.com/apps/6842864203/distribution/ios/version/inflight) |
| Apple ID / SKU | 6842864203 / com.eimg.burmesespeech |
| Release candidate | 0.5.1 (12), iPhone and iPad app only |
| Available on the App Store | 0.4.1 (10), verified December 16 |
| Subtitle | Offline Burmese dictation |
| Category | Utilities |
| Price | Free |
| Keywords | Myanmar,voice,speech to text,transcription,notes,read aloud,translation |
| Privacy policy URL | https://github.com/eimg/mspeech/blob/main/PRIVACY.md |
| Support URL | https://github.com/eimg/mspeech/blob/main/SUPPORT.md |
| Support email | eimg@fairwayweb.com |

## Maintaining the public links

The public [mspeech repository](https://github.com/eimg/mspeech) hosts the app source, support documents, privacy policy, credits and issue tracker. The app bundles the privacy policy from this repository. When the policy changes, update the document here and rebuild the app.

## Description for 0.5.1

Turn spoken Burmese into text on your iPhone or iPad. Recognition works offline from the first launch. Tap the microphone for a quick note and pause to finish. For a longer conversation, tap ∞ to keep listening through pauses, screen lock and app switches. Pause and resume when you need to, then tap Stop to save the note in history.

Browse notes by date, search within a long note and edit a paragraph or the whole transcript. Copy or share the version you choose. Tap the waveform to replay your recording. With an optional speech model installed, you can compare another transcription of a saved recording.

For notes without recordings, use Read Aloud. English translations also have a speaker button. You can also type or paste Burmese and English into Read Aloud. One voice is included and three more are available to download.

Download the optional 424 MB English model to translate saved notes offline. On iOS 18 or later, choose another supported language to translate from the English result. Apple Translation may need an additional download. Review important details such as names, dates and numbers.

MSpeech works without an account or keyboard. If you also use MBoard, the two apps can reuse downloaded voices and the English model. Each app keeps its own notes.

## What’s New in 0.5.1

- Tap ∞ for continuous notes. Pause, resume and scroll back while you record. Quick dictation can also continue beyond 20 seconds.
- Stop to save a continuous note in history. Tap a paragraph to hear the recording from there. Use Details to search, edit or translate. The translate icon with a back arrow returns to the original.
- Original recordings stay on your device until you delete them. Choose Off or a shorter retention period in Menu → Original Recordings.
- Read Burmese and English aloud offline with adjustable playback speed.
- Correct a saved transcript without changing its date or other versions.
- Dictate with MBoard and Translate with MBoard have moved to MBoard. Update MBoard and open Help & Info to replace the old actions in your shortcuts.

## App Review notes for 0.5.1

Tap the microphone, allow access and say “မင်္ဂလာပါ” (mingalaba, “hello”). Pause for about two seconds. The note appears in history. Tap the waveform to listen or the translation icon to download the optional English model.

To test background audio, tap ∞, speak, lock the screen or switch apps, then continue speaking. Return to MSpeech and tap the red Stop button. The saved note appears at the top of history. Tap Details to open it. Background microphone access supports this user-started continuous recording. Quick dictation ends on backgrounding. Read Aloud stops when the app goes into the background.

No account, keyboard or shortcut setup is required. The app has no Live Activity extension. Speech recognition and reading work offline without extra downloads.

## Screenshots

The 0.5.0 screenshots show a sample Burmese note with its English translation, dark-mode history and the shared English model in View Models. The simulator uses a saved translation fixture. Freococo is the included recognizer. Read Aloud includes Htet Myat.

| App Store Connect display | Files | Size |
| --- | --- | --- |
| iPhone with Dynamic Island | [iPhone screenshots](AppStore/Screenshots/iPhone/) | 1320 × 2868 |
| 13-inch iPad | [iPad screenshots](AppStore/Screenshots/iPad/) | 2064 × 2752 |

To capture the images, set `TEST_RUNNER_MSPEECH_STORE_APPEARANCE=light` or `dark` and run `BurmeseSpeechUITests/DictationTests/testCaptureAppStoreScreenshots` on an iPhone Pro Max and a 13-inch iPad simulator. Set the simulator appearance to match and override the status bar to 9:41 with a full battery before capture. Export the named PNG attachments with `xcresulttool export attachments`. Screenshot fixtures exist only in Debug simulator builds.

## App privacy

Speech recognition, reading and translation run on the device. MSpeech temporarily stores pending audio and text in protected app storage excluded from backups. It deletes processed queue files after transcription. By default, MSpeech keeps a separate original recording on the device, outside backups, until deleted. Menu → Original Recordings offers Off and automatic removal after 7 or 30 days. Saved text and translations may be backed up. Optional models come from Hugging Face and optional voices from GitHub. iOS manages Apple language downloads.

Recheck the previous **Data Not Collected** answer against the [privacy policy](PRIVACY.md) and the distribution build. The app declares no non-exempt encryption.

## Local candidate · December 17, 2026

Keep the signed archive and symbols in `releases/MSpeech-0.5.1-12.xcarchive`. Use only a local distribution export from this archive for final validation. Do not reuse the 0.5.0 IPA.

The local App Store distribution export is `releases/MSpeech-0.5.1-12.ipa` (SHA-256 `fbd009e936aabcae5a536783e4dba957d2855b2f58ef693570a68a560cdf3839`). The signature, version, entitlements and matching debug symbols were checked. The simulator run passed 46 unit tests and five selected UI tests. Four optional tests were skipped.

## Before submitting 0.5.1

- Test the microphone, airplane mode, pauses, screen lock, app switches, call interruptions and audio route changes on a physical iPhone. Verify that paused speech is absent and that relaunch recovers completed sections without duplicating a note.
- Check paragraph edits, translation language downloads, offline playback, headphone removal and microphone handoff. Pause a model download, relaunch, resume and cancel. Verify shared English and voice installations with the updated MBoard.
- After device testing and maintainer approval, confirm the tested code and bundled files still match the signed candidate. Rebuild and revalidate if any changed. Verify the distribution signature and checksum, then run Apple validation before upload.
- Confirm MBoard 0.5.1 is available. Upload the approved IPA, wait for processing and select build 12 for MSpeech 0.5.1. Use the description, release notes, reviewer instructions and six screenshots after checking them against the new controls. Confirm privacy answers and release settings before submission.

## Previous builds

### 0.5.0 (11) · Superseded local candidate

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
