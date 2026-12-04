# MSpeech (Burmese Speech)

A standalone iOS 16+ app for offline Burmese dictation using freococo’s speech recognizer. **MSpeech** is the project folder and **Burmese Speech** is the name on the device. The app has its own bundle ID, `com.eimg.burmesespeech`, and is intended for an independent App Store release.

## Develop alongside MBoard

Keep the `MSpeech` and `mboard` checkouts side by side. MSpeech owns audio capture, the bundled recognition model, and transcript output. MBoard owns the keyboard and its setup guidance. Today the handoff is manual: tap **Copy** in Burmese Speech and paste into the destination field. Each app works independently. When the handoff changes, update both READMEs and test the corresponding app versions together. [MBoard project and build instructions](https://github.com/eimg/mboard#build-from-source)

## Build

On a fresh checkout, run `./Scripts/prepare-assets.sh` on a Mac to restore the pinned model and runtime. The existing maintainer checkout already contains both. Open **BurmeseSpeech.xcodeproj** in Xcode, select the **BurmeseSpeech** scheme and run on an iPhone or simulator. For a physical device, select your development team under **Signing & Capabilities**. All recognition assets ship inside the app.

## On-device test

Tap **Try sample recording** to transcribe the upstream 3-second clip, even in airplane mode. Tap **Record**, allow microphone access, speak one phrase, then tap **Stop**. Capture ends automatically after 20 seconds. The app replaces the previous transcript on success. **Show raw syllables** reveals model tokens, while the default display joins them. **Copy** copies the displayed variant. The reported time covers local recognition and includes model loading on the first run.

Try several short everyday phrases, a person or township name, a number and a sentence with an English word. Compare the intended message with both views. The model produces Burmese syllables. Phrase spacing, punctuation and English spelling are outside this prototype. Recordings stay on the device. The microphone file is removed after transcription or on the next launch after an unexpected exit. Transcripts are held in memory.

## Components

- [Freococo model](https://huggingface.co/freococo/myanmar_asr/tree/e40d48e354f6ee1b8e15e4fc513cfba7d624e80a) and sample audio.
- [ONNX export and vocabulary](https://huggingface.co/thura2/freococo-myanmar-asr-onnx/tree/e5041e673745d9fcd62872710820c22d8ccb9307), Apache-2.0. The ONNX graph accepts 16 kHz mono float32 PCM and returns frame IDs. The decoder collapses adjacent repeats before dropping CTC blanks.
- The local XCFramework and C++ headers come from [Microsoft.ML.OnnxRuntime 1.24.2](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.2). The iOS XCFramework is inside the package at `runtimes/ios/native/onnxruntime.xcframework.zip`. See Resources for bundled licenses and third-party notices.
- Run **Product → Test** on an iPhone simulator with iOS 17 or later to verify inference through the sample button and both spacing modes.
