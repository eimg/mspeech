# MSpeech support

MSpeech turns short Burmese speech into text on your iPhone or iPad, including in airplane mode. Tap the microphone, speak, and pause for about 1.7 seconds. To delete a transcript, open its ellipsis menu, tap Delete, and confirm. To remove all saved transcripts in the current source, open **Menu → Clear History** and confirm. Optional models are under **Menu → View Models**; support and the MBoard guide are under **Menu → App Information**.

The current MBoard source has an embedded recognizer for direct keyboard dictation. Enable its voice-typing switch in the MBoard app, grant MBoard Microphone permission and enable Full Access. This requires no MSpeech installation. [MBoard setup](https://github.com/eimg/mboard#dictate-directly-in-the-keyboard)

For continuous dictation with the current MSpeech source, use **Dictate with MBoard**. Earlier MSpeech builds also provide an in-app session button compatible with MBoard 0.2.0 or later; use those builds’ instructions for that workflow.

In MSpeech 0.2.2, the **Dictate with MBoard** shortcut on iOS 18 or later requires MBoard 0.2.2 or later and Live Activities enabled. If Back Tap stopped recording after you updated MSpeech, check your MBoard version. MBoard 0.2.0 or 0.2.1 can still use the session button in earlier MSpeech builds; update MBoard for the shortcut workflow in the current source. If the shortcut closes without recording, grant microphone access in MSpeech, focus a text field and bring up the MBoard typing keyboard before trying again. Pause for insertion, then speak again when the text appears. Tap the keyboard waveform to finish a phrase early, or trigger the shortcut again to close the microphone. Two idle minutes also end the session. If you moved the cursor, tap **စာထည့်ရန်** in MBoard to insert the pending text.

For [Translate on the MBoard toolbar](README.md#translate-directly-in-the-keyboard), open updated MSpeech once to share any existing English download. Check **MBoard → Translation** for **Ready offline**. The toolbar works without Full Access or a running MSpeech app. On iOS 18 or later, choose a language in the preview and confirm any missing Apple language download. If memory is low, tap **Try Again**, switch to English or put a shorter draft in a separate field.

For the [Translate with MBoard shortcut](README.md#translate-with-mboard), use both 0.4.0 apps or later, finish dictation and enable Full Access for MBoard. Leave the cursor at the end without selecting text. With both updates, the shortcut accepts up to 2,000 written units or 32 KiB, whichever comes first. Stacked Burmese letters and marks count with their syllable. If a draft contains many lines or short sentences, try a smaller excerpt. The shortcut can translate up to 128 sections per request, and blank lines do not count. Check **Menu → View Models** for English and **Menu → Default Translation Language** for the shortcut target. The shortcut requires iOS 18 or later for English. For other targets, use iOS 26 or later and translate a note to install the language pair first.

If **Replace** is disabled, the editor could not show MBoard the whole original at once. Use **Add Below** to keep the original or tap **Copy** to copy the full translation. Tap **×** to close the preview without editing your draft.

For a paused MSpeech model download, open **Menu → View Models** and tap **Resume Download**. **Cancel Download** discards the partial download. If an Apple language download was cancelled, retry the translation in a saved note and follow the system prompt.

When reporting a translation problem, include the method, host app, language, selection or cursor position and error message. Use sample text.

**Private support** — [eimg@fairwayweb.com](mailto:eimg@fairwayweb.com)

**Public bug reports and feature requests** — [Open an MSpeech issue](https://github.com/eimg/mspeech/issues/new) or [browse existing issues](https://github.com/eimg/mspeech/issues).

For a bug report, include the MSpeech version and build from the in-app information screen, your device model, iOS or iPadOS version, and the steps to reproduce it. For MBoard issues, include its version, whether you used direct keyboard dictation or the MSpeech shortcut, permission states and any cursor changes before insertion. Use invented Burmese phrases for examples. Anyone can read a public issue.

For microphone access, open Settings → Privacy & Security → Microphone and enable MSpeech. For questions about recordings or saved text, see the [privacy policy](PRIVACY.md).
