# MSpeech

MSpeech is an offline Burmese dictation app for iOS 16 and later. Its Home Screen name is **MSpeech**. Tap the microphone and speak. A Burmese draft appears a syllable at a time as you talk and can revise earlier syllables as the model hears more. After about 1.7 seconds of quiet, MSpeech stops listening and recognizes the full phrase for the saved result. Speaking again during a shorter pause resets the timer. While listening, a blue waveform above the microphone follows your voice beside a gently pulsing red dot. Reduce Motion gives you a steady indicator. You can also tap Stop. The app transcribes one phrase at a time, up to 20 seconds.

Each successful transcript is saved automatically on this device. The latest result appears in larger type with its date and time. Earlier results are grouped by local calendar date below it, newest first. Tap the copy icon to use the text elsewhere. To delete an entry, open its ellipsis menu and tap Delete. To remove all saved transcripts, open Info, tap Clear History, and confirm. The microphone audio stays in memory during recognition. Only text, its date and its identifier are written to the app’s history.

MSpeech saves the Burmese result first. If Apple’s on-device English recognition is ready, it checks the same in-memory audio for short English terms and phrases. When timing and confidence support a match, **English Mix** offers an alternative while keeping the surrounding Burmese. **မြန်မာမူရင်း** restores the original, and Copy uses the selected version. Open **Info → English Mix** to check availability, install Apple’s English model, or grant speech permission on older systems. Burmese works independently. Previously saved audio is unavailable for reanalysis.

## Develop alongside MBoard

Keep the `MSpeech` and `mboard` checkouts side by side. MSpeech owns recording, recognition and transcript history. MBoard owns the keyboard and its setup guidance. Enable Full Access for MBoard, choose **Start MBoard session** in MSpeech, allow the microphone and return to the destination field. Tap the keyboard mic to dictate. The draft appears in the suggestion strip and a pause or Stop inserts the finished phrase. End the session in MSpeech or let it expire after two idle minutes. Older keyboards can still use Copy and Paste. Keyboard phrases are temporary and stay out of MSpeech history.

On iOS 18+, **Dictate with MBoard** is also available in Shortcuts for use with the Action button or a Run Shortcut control. Set up microphone permission in MSpeech first and enable Live Activities. On device, sign the app and Live Activity extension with the same team as MBoard and provision the dedicated App Group `group.com.eimg.mboard.dictation` for the two apps and the keyboard. Test starting from a closed app, audio interruptions, locking the device, and insertion in Messages on a physical iPhone. Each app works independently and has its own release cycle. When the handoff changes, update both READMEs and test the corresponding app versions together. [MBoard project](https://github.com/eimg/mboard)

## Build and test

Keep the build number fixed during local development. Assign a new build number when preparing the next upload to App Store Connect.

On a fresh checkout, run `./Scripts/prepare-assets.sh` on a Mac to restore the pinned model and runtime. Open **BurmeseSpeech.xcodeproj**, select the **BurmeseSpeech** scheme and run on an iPhone or simulator. For a physical device, select your development team under **Signing & Capabilities**. The app uses the bundle ID `com.eimg.burmesespeech`.

For the test target, run `./Scripts/prepare-assets.sh --tests` to fetch the upstream test clip. Choose **Product → Test** on an iPhone simulator running iOS 17 or later. The test bundle contains the upstream sample clip for verifying pause detection, inference, and text persistence. On a phone, test a normal pause, manual stop, microphone permission and dictation in airplane mode.

## Components

- [Freococo Burmese ASR](https://huggingface.co/freococo/myanmar_asr/tree/e40d48e354f6ee1b8e15e4fc513cfba7d624e80a) and [ONNX export](https://huggingface.co/thura2/freococo-myanmar-asr-onnx/tree/e5041e673745d9fcd62872710820c22d8ccb9307). The app downsamples mono input to 16 kHz and joins the recognized Burmese syllables.
- [Microsoft ONNX Runtime 1.24.2](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.2). The model and runtime ship with the app. See Resources for licenses and third-party notices.

## Privacy, support and credits

The information button in MSpeech opens an English information screen with the offline English edition of the [privacy policy](PRIVACY.md), [credits and licenses](THIRD_PARTY_NOTICES.md), and [support contacts](SUPPORT.md). [App Store listing information](APP_STORE.md) includes the public support and privacy URLs.
