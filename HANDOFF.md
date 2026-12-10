# MSpeech recorder and offline translation

## 0.4.0 source checkpoint · December 10, 2026

The standalone recorder, saved-note translation and **Translate with MBoard** are implemented. The notes below describe the original December 9 plan. See [current behavior](README.md#translate-with-mboard), [verification](CONTRIBUTING.md#translate-with-mboard-checks) and [remaining release checks](APP_STORE.md#before-submission) for the 0.4.0 pair.

## Historical handoff

December 9, 2026 · MSpeech `d48a164` · MBoard `03b57e4`

Work in standalone MSpeech first. Bring over improvements from MBoard’s MSpeech tab where they make sense, verify the recorder, then add offline translation of Burmese transcripts. Keep the two changes independently reviewable. Leave MBoard and its keyboard unchanged in this pass.

## Recorder pass · December 9

Standalone now uses a native leading MSpeech heading and trailing calendar/menu, a 64-point microphone with two rings for history and live drafts, a visible waveform at silence, and a bottom fade on iOS 26+. The empty recorder keeps its larger microphone. The support address has an inline copy action and the iPhone Back Tap guide highlights the Shortcuts add button. Share, Copy and the transcript view use the same selected text, including for older notes. The version picker appears when another saved version exists.

The calendar, pause threshold, 20-second limit, interruption and background handling already matched the relevant Lite behavior. Standalone retains its shortcut banner and Stop action, legacy keyboard compatibility, Live Activity, bundled recognizer, optional downloads, latest-audio retranscription and saved model choices. There is no tab bar or dependency on the keyboard bundle. MBoard and the build number are unchanged.

Verification on iOS 27.2 simulators passed with MBoard 0.3.0 on iPhone 17 (40 passed, 3 skipped) and without MBoard on iPad mini (39 passed, 5 skipped). The iPhone run included the shortcut and Live Activity test with a simulated keyboard reply. The iPad run also included a separate check of the saved alternative before switching versions. Inspected screenshots of both share previews. Debug fixtures exercise live and busy layouts, while the recognition tests use the bundled audio sample. Physical-device Back Tap, actual VoiceOver playback, pre-iOS 26 rendering and the opt-in model downloads still need separate verification. Store screenshots were not regenerated.

## English translation pass · December 9

On `codex/offline-english-translation`, tap EN below a saved note to show or hide its English translation inline. The app uses the selected transcript, including older alternatives, and offers a 424 MB download on first use. See [English translation checks](CONTRIBUTING.md#english-translation-checks) for the comparison and test setup.

The iPhone 17 simulator suite without MBoard had 44 passes, 5 skips and no failures. Two focused tests then passed with real weights, including Copy and Share on an older Raj transcript. The tests staged the files locally and exercised verification and offline inference. Next, check a full in-app download, interruption and retry, offline relaunch, latency and memory on a physical iPhone. Japanese and Thai still need evaluation with fluent speakers.

## 1. Compare the recording experience

Read [CONTRIBUTING.md](CONTRIBUTING.md) and [MBoard’s product spec](../mboard/PROJECT_SPEC.md#mspeech-lite-voice-notes). Check both current branches for changes since the snapshots above. Review MBoard’s history starting at `70681c7`, especially `72142b1` for the microphone and `031bdd6` for the Lite split. Compare [the standalone screen](App/BurmeseSpeechApp.swift) with [MBoard’s voice notes](../mboard/VoiceNotes/VoiceNotesView.swift) and [its UI tests](../mboard/UITests/VoiceNotesTests.swift).

- **Recorder.** Standalone still uses a capsule with history. MBoard keeps the large empty-state mic and uses a 64-point circular mic with two rings for history and live drafts. Adapt the ready, waveform, stop and busy states together. Check Burmese VoiceOver labels, draft spacing, compact layouts and the iOS 26 scroll fade. Account for standalone’s session banner and lack of a tab bar.
- **Transcript actions.** MBoard offers Share for the displayed text. Add the equivalent alongside standalone’s Copy, version selection and Delete. Verify it shares the selected version, including on older notes.
- **Navigation and help.** Compare header alignment, calendar and menu placement, scroll behavior, support email copying and the illustrated Back Tap steps in both apps’ `App/AppInformation.swift`. Carry over useful changes while keeping standalone setup instructions accurate.
- **Recording behavior.** Compare recording, interruption, backgrounding, history and calendar handling. Preserve standalone’s bundled offline recognition, optional Nara SAR and Raj downloads, latest-audio retranscription, saved versions, Live Activity and Dictate with MBoard. Lite deliberately omits some of these. Its model lives inside the keyboard bundle, which standalone cannot assume is present.

Run the standalone simulator suite with and without MBoard. Check empty, recording, busy and history states on phone and iPad, including large text, dark mode, calendar navigation and confirmed clearing. Record what changed and which differences remain intentional before starting translation.

## 2. Translate saved Burmese speech offline

Start with Burmese speech → reviewed Burmese transcript → English, Japanese or Thai text. Use the existing recognizer. The translator only needs text, so old notes should work even after relaunch when the audio is gone.

### Evaluate models before choosing downloads

- [Freococo MyanmarTranslator 210M Pro](https://huggingface.co/freococo/MyanmarTranslator-210M-Pro) is the English baseline. The Apache 2.0 release has custom PyTorch weights and a SentencePiece tokenizer. Validate export and quantization against the original before estimating shipping size. It does not cover Japanese or Thai.
- [SMaLL-100](https://huggingface.co/alirezamsh/small100) supports direct translation from Burmese to all three targets. A [community ONNX export](https://huggingface.co/casawolice/small100-onnx) lists an approximately 609 MB INT8 package and a Swift reference example. Verify tokenizer parity for Burmese, runtime compatibility, artifact provenance and redistribution terms. The download size does not establish peak memory or iOS performance.

Compare both on the same conversational Burmese examples for English. Review Japanese and Thai outputs with fluent speakers. Include informal speech, mixed English, names, prices, dates, negation, polite requests and imperfect transcripts. Compare clean text with actual recognition output to isolate errors. Measure download and installed size, cold and warm latency and peak memory. Report untested languages or device limits explicitly. Prefer one multilingual download if English quality is comparable. Offer only directions that prove useful.

### First usable workflow

1. Add Translate to each saved note’s menu. Let the user select a target, see the source and result together, change languages, and copy or share just the translation. Keep the original and its selected speech model intact.
2. Reuse [model download management](App/ModelAssets.swift) where practical. Make translation packs optional, show size before download, verify pinned checksums and support retry and removal. Keep first-launch dictation working offline. Send no audio or transcript to a server.
3. Tie results to the note, source version or exact text, and target language. Discard stale completions after switching versions or targets, deleting a note or clearing history. Avoid retaining extra audio. Keep recording responsive during inference.
4. Test with saved fixtures, failed or interrupted downloads, missing packs, rapid changes, deletion and offline use after relaunch. Update user guidance, privacy disclosures and third-party notices to match the implementation. Follow the existing build-number policy.

Leave translated speech playback, recognition of other spoken languages, two-way conversation and keyboard delivery for later. The first milestone is a reliable translation that a Burmese speaker can review and share from MSpeech.
