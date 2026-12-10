# MSpeech support

MSpeech turns short Burmese speech into text on your iPhone or iPad, including in airplane mode. Tap the microphone, speak, and pause for about 1.7 seconds. To delete a transcript, open its ellipsis menu, tap Delete, and confirm. To remove all saved transcripts in the current source, open **Menu → Clear History** and confirm. Optional models are under **Menu → View Models**; support and the MBoard guide are under **Menu → App Information**.

The current MBoard source has an embedded recognizer for direct keyboard dictation. Enable its voice-typing switch in the MBoard app, grant MBoard Microphone permission and enable Full Access. This requires no MSpeech installation. [MBoard setup](https://github.com/eimg/mboard#dictate-directly-in-the-keyboard)

For continuous dictation with the current MSpeech source, use **Dictate with MBoard**. Earlier MSpeech builds also provide an in-app session button compatible with MBoard 0.2.0 or later; use those builds’ instructions for that workflow.

In MSpeech 0.2.2, the **Dictate with MBoard** shortcut on iOS 18 or later requires MBoard 0.2.2 or later and Live Activities enabled. If Back Tap stopped recording after you updated MSpeech, check your MBoard version. MBoard 0.2.0 or 0.2.1 can still use the session button in earlier MSpeech builds; update MBoard for the shortcut workflow in the current source. If the shortcut closes without recording, grant microphone access in MSpeech, focus a text field and bring up the MBoard typing keyboard before trying again. Pause for insertion, then speak again when the text appears. Tap the keyboard waveform to finish a phrase early, or trigger the shortcut again to close the microphone. Two idle minutes also end the session. If you moved the cursor, tap **စာထည့်ရန်** in MBoard to insert the pending text.

For [Translate with MBoard](README.md#translate-with-mboard), use version 0.4.0 or later of both apps. Finish dictation and enable Full Access for MBoard. Check **Menu → Default Translation Language** for missing downloads. Download English from **Menu → View Models**. For other keyboard targets, use iOS 26 or later and translate a note to install the language pair first. When reporting a problem, include the app, language, selection or cursor position and error message. Use sample text.

**Private support** — [eimg@fairwayweb.com](mailto:eimg@fairwayweb.com)

**Public bug reports and feature requests** — [Open an MSpeech issue](https://github.com/eimg/mspeech/issues/new) or [browse existing issues](https://github.com/eimg/mspeech/issues).

For a bug report, include the MSpeech version and build from the in-app information screen, your device model, iOS or iPadOS version, and the steps to reproduce it. For MBoard issues, include its version, whether you used direct keyboard dictation or the MSpeech shortcut, permission states and any cursor changes before insertion. Use invented Burmese phrases for examples. Anyone can read a public issue.

For microphone access, open Settings → Privacy & Security → Microphone and enable MSpeech. For questions about recordings or saved text, see the [privacy policy](PRIVACY.md).
