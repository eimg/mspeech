# Developing MSpeech

## Build and test

To verify both MBoard buttons, run the MSpeech UI tests on a simulator without MBoard using `TEST_RUNNER_MSPEECH_EXPECT_MBOARD=absent` in the environment of `xcodebuild test`. Install a compatible MBoard on the same simulator and rerun with `TEST_RUNNER_MSPEECH_EXPECT_MBOARD=installed`. The main screen should switch from the download link to dictation. The Info screen offers the download link in both cases.

Keep the build number fixed during local development. Assign a new build number when preparing the next upload to App Store Connect.

Building the Raj runtime requires CMake and Ninja. The asset script builds the pinned llama.cpp libraries for iOS and the simulator. Only Freococo weights are bundled. Both optional downloads use the URLs and checksums in App/ModelAssets.swift. Nara SAR runs with the existing ONNX Runtime and its native CTC beam decoder.

On a fresh checkout, run `./Scripts/prepare-assets.sh` on a Mac to restore the pinned model and runtime. Open **BurmeseSpeech.xcodeproj**, select the **BurmeseSpeech** scheme and run on an iPhone or simulator. For a physical device, select your development team under **Signing & Capabilities**. The app uses the bundle ID `com.eimg.burmesespeech`.

For the test target, run `./Scripts/prepare-assets.sh --tests` to fetch the upstream test clip. Choose **Product → Test** on an iPhone simulator running iOS 17 or later. The test bundle contains the upstream sample clip for verifying pause detection, inference, and text persistence. On a phone, test a normal pause, manual stop, microphone permission and dictation in airplane mode.

## Components

- [Freococo Burmese ASR](https://huggingface.co/freococo/myanmar_asr/tree/e40d48e354f6ee1b8e15e4fc513cfba7d624e80a) and [ONNX export](https://huggingface.co/thura2/freococo-myanmar-asr-onnx/tree/e5041e673745d9fcd62872710820c22d8ccb9307). The app downsamples mono input to 16 kHz and joins the recognized Burmese syllables.
- [Microsoft ONNX Runtime 1.24.2](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.2). The model and runtime ship with the app. See Resources for licenses and third-party notices.

## Testing with MBoard

On a paired iPhone simulator with MSpeech microphone access granted and Live Activities enabled, set `TEST_RUNNER_MSPEECH_TEST_SHORTCUT=1` for `xcodebuild test`. The shortcut integration test invokes the installed action, finishes the phrase with a second invocation, checks that the Live Activity ends, and starts a fresh session. On a physical iPhone, also check Double Back Tap from a text field, pause-to-finish, and audio playback after the microphone closes.

Keep the mspeech and mboard checkouts side by side. Sign the app and Live Activity extension with the same team as MBoard and provision the dedicated App Group `group.com.eimg.mboard.dictation` for both apps and the keyboard. On a physical iPhone, test starting from a closed app, audio interruptions, locking the device, and insertion in Messages. When the handoff changes, update both user guides and test the corresponding app versions together. [App Store listing and screenshots](APP_STORE.md)
