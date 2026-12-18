# MSpeech

<img src="docs/images/mspeech.svg" alt="MSpeech app icon" width="80" height="80">

MSpeech turns spoken Burmese (မြန်မာ) into text on your iPhone or iPad. Dictate a phrase or take a continuous note, then edit, read, translate or share the text. Recognition works offline from the first launch, and your transcript history stays on your device.

The **MSpeech 0.6.0 release candidate (build 13)** requires iOS or iPadOS 16 or later. No account or keyboard is required.

<p>
  <a href="AppStore/Screenshots/iPhone/02-dark.png"><img src="AppStore/Screenshots/iPhone/02-dark.png" width="30%" alt="MSpeech recorder in dark mode on iPhone"></a>
  <a href="AppStore/Screenshots/iPhone/01-light.png"><img src="AppStore/Screenshots/iPhone/01-light.png" width="30%" alt="Burmese transcript with a saved English translation on iPhone"></a>
  <a href="AppStore/Screenshots/iPhone/03-speech-models.png"><img src="AppStore/Screenshots/iPhone/03-speech-models.png" width="30%" alt="Speech and English translation models in MSpeech on iPhone"></a>
</p>

<details>
<summary>iPad screenshots</summary>

<p>
  <a href="AppStore/Screenshots/iPad/02-dark.png"><img src="AppStore/Screenshots/iPad/02-dark.png" width="31%" alt="MSpeech recorder in dark mode on iPad"></a>
  <a href="AppStore/Screenshots/iPad/01-light.png"><img src="AppStore/Screenshots/iPad/01-light.png" width="31%" alt="Burmese transcript with a saved English translation on iPad"></a>
  <a href="AppStore/Screenshots/iPad/03-speech-models.png"><img src="AppStore/Screenshots/iPad/03-speech-models.png" width="31%" alt="Speech and English translation models in MSpeech on iPad"></a>
</p>
</details>

## Find commands

Tap **…** in the header to open Menu. From Voice Notes you can open Saved Audio, manage voices, models and translation preferences, and change recording storage. Read Aloud has a shorter menu with Saved Audio, Manage Voices and App Information. Back returns to Menu. Close dismisses the sheet.

Each note has its own **…** menu. Edit and Share Text come first, followed by audio actions. Delete Recording keeps the text. Delete Note removes the entire note and its recording.

## Dictate a phrase

1. Open MSpeech and tap the large microphone. Allow microphone access the first time.
2. Speak in Burmese. Text appears as you talk. Pause for about two seconds or tap the waveform to finish.
3. MSpeech saves the Freococo transcript in your history. Tap Copy to use it elsewhere. After your first note, tap the microphone in the centered bottom row to start your next phrase.

Open **Menu → View Models** to download **Nara SAR** (449.8 MB) or **Raj-0.6B** (847.4 MB). Tap the model name below a quick or long note to choose a downloaded model or switch between saved versions. MSpeech remembers your choice for each phrase. Copy uses the text on screen. **••• → Share Text** opens the system share sheet with just the displayed text, including for older notes. If an optional speech model is installed when you finish, MSpeech keeps that phrase’s audio in memory until you start another recording, delete the phrase, remove all optional speech models, or exit the app.

Quick dictation keeps listening past 20 seconds while you speak. Switching apps or locking the screen ends quick dictation. Your latest phrase appears first, with earlier phrases grouped by day. Once you have transcripts on seven different days, tap the calendar beside the menu and choose a dotted date to jump to its first transcript. Open a phrase’s menu to delete it. To delete all saved notes, including notes hidden by the filter, open **Menu → Clear History** and confirm.

On a wide iPad with two or more notes, select a note on the left and read or manage it on the right. Each side scrolls independently. Narrow windows and accessibility text sizes use one column.

Choose **••• → Edit** to correct the displayed version. Save keeps the original date and other versions. Translations follow the exact text that was translated.

## Take a continuous note

Tap **∞** below the microphone on the empty screen or to its right in history. Silence leaves the microphone open. Recording continues while the screen is locked or another app is visible. Use Pause to leave a conversation out of the note, then Resume to continue. The timer counts active recording time. Scroll back through the live transcript to review earlier speech. New text continues to arrive without moving your place. Tap the down arrow to follow the latest words again. Tap the red stop button to finish.

After Stop, MSpeech finishes transcribing and returns you to history. A green checkmark confirms the note was saved. Tap **Details** when you want to open the reader. Tap the magnifying glass at the bottom to search the paragraphs. Tap the pencil to edit, or press and hold a paragraph to edit or copy it. Tap the translation icon at the bottom left to view the translation. Tap the language name to switch languages. Tap the blue translation icon with the back chevron to return to your selected transcript. **Details** always opens on that transcript and remembers the translation language for next time. Copy and Share in the reader use the displayed language. Tap the waveform for the original recording. Text-only notes and English translations have a speaker instead. Tap **Done** to return to history.

When you have a continuous note, **Menu → Continuous Notes Only** filters your history. Tap the × above the list to show all notes again.

Continuous and longer dictation use Freococo in short sections. Recognition may need to catch up when you stop. MSpeech checkpoints completed text and temporarily stores queued audio on the device, then removes processed sections from the queue. If the app closes unexpectedly, reopen it to recover checkpointed sections. Speech that has not yet reached a checkpoint or the audio queue may be lost. A call or a microphone route change can end recording. Check any incomplete passages before sharing. See [recording and recovery](SUPPORT.md#recording-and-recovery) if a note is missing or fails to save.

## Replay the original recording

MSpeech keeps new recordings **Until I delete them** by default. Choose **Menu → Original Recordings → Off** to keep only text, or select **7 days** or **30 days** for automatic removal. Changes apply to future notes. The audio stays on this device, outside backups, and uses roughly 15 MB per hour. Recording pauses are excluded. An unexpected exit may leave only recoverable text.

Tap the waveform in history or in **Details** to hear the original voice. Drag the slider to seek, pause or change speed. In a long note, tap a paragraph or a search result to listen from that paragraph. The current paragraph is highlighted. Changing the number of paragraphs disables these links. The editor also lets you listen while correcting text.

**••• → Delete Recording** removes audio while keeping text. **Menu → Original Recordings → Delete All Recordings** does this for every saved note. Deleting a note or clearing history deletes the associated audio. Tap the model name on any saved note in history or in a long note’s **Details** to select a saved transcript or run a downloaded speech model. A new transcription needs the recording. Saved versions remain available after audio deletion. Copy and Share use only the displayed text. Choose **••• → Share Original Recording** to share the microphone audio, including any background sounds.

## Read Aloud

English translations play with an installed Apple English voice when available, preferring US English. Nara handles fallback and English audio exports.

Tap the speaker button **အသံထွက်ဖတ်ရန်** to type or paste Burmese, English or both. It sits above the microphone on the empty screen and to its left in history. Tap **အသံထွက်ဖတ်ပါ** to listen offline. Pause, resume, stop or choose 0.8×, 1× or 1.2×. Clear offers Undo. Tap Back or swipe back to return to your notes. Playback stops and your draft stays in memory, outside history.

Quick and long notes use the original recording when available. If the recording is missing or playback fails, tap the speaker to hear the selected text. Translations have their own speaker when a matching voice is installed. The type-or-paste editor accepts up to 2,000 written units and 32 KiB. Playback needs no microphone permission or translation download.

Tap the voice name for **Automatic** or **System Voices**. Thai, Chinese, Japanese, Korean and other languages can use installed Apple voices. Choose a language manually for ambiguous text. One voice reads the entire passage. Manage Apple voices in Settings → Accessibility. System voices are playback-only. Save Audio uses the installed Nara voices.

Htet Myat is included. Tap the voice name or **Menu → Manage Voices** to preview voices and select one. Shoon, Thazin and Ko Banyar are about 58 MB each. Updated MBoard and MSpeech automatically reuse installed voices and keep separate selections. Removing a shared voice affects both apps.

## Save and share a reading

Tap **Save Audio** in Read Aloud before, during or after playback. A checkmark confirms that MSpeech saved the entire text, selected voice and speed. The reader prepares the first sentence silently and waits for Play. Open **Manage Voices → စာကို နားထောင်နည်း** for the Burmese guide.

Choose **••• → Save as Audio** on a note or **Save English Audio** under an English translation. In a long note’s **Details**, use the Audio menu for the displayed transcript or English translation. Choose an installed voice and speed. Long notes are read in sections.

Open **Menu → Saved Audio**. Keep MSpeech open while the reading moves from **Waiting** to **Preparing** to **Ready**. Tap Play or Share Audio to prioritize a reading. Share Audio sends the M4A at the saved speed. Share Text sends only the text. Saved Audio stays private to MSpeech and survives note edits, recording expiry and Clear History. Delete individual items or clear the library from Saved Audio.

## Translate a saved note

Tap the translation icon beside the model name on a quick note or in **Details** on a long note. If the shared English model is missing, confirm the 266 MB GitHub download. The installed model uses 424 MB. Existing installations are reused. On short notes, English appears beneath the Burmese text by default, with its own Copy button. Tap **×** in the translation header to hide just the translation. MSpeech translates the selected version on your device, even for older notes without audio. In history, **Copy** and **Share** use the selected Burmese transcript. In the long-note reader, they use the displayed language.

History previews skip blank lines and show up to seven lines for long notes or five for short notes and translations. The original text keeps its formatting. For a short note that overflows, tap **Expand** to read both in one sheet. For any continuous note or a quick dictation longer than 20 seconds, tap **Details** to open the reader. You can also translate directly in the sheet. Copy and Share always use the full text.

On iOS 18 or later, tap the language above the result to choose English, Japanese, Thai or Korean. **More Languages** lists other languages your device supports from English. The long-note reader groups saved translations near the top of the language menu. Simplified Chinese and Traditional Chinese both stay under **More Languages**, even when selected. With **Default Translation Language → Last Used**, the last language you successfully translated into becomes the default for new translations. Each open card keeps its own selection. MSpeech reuses the English result and passes it to Apple Translation on the device. iOS may ask to download languages on first use. If you dismiss the prompt, tap **ပြန်လုပ်ကြည့်မည်** on the note to try again. Once installed, the languages work offline. Check names, numbers and dates carefully because errors in English can carry through.

Each note remembers its translations by language and source text. If a result fails to save, tap **Retry Save** to keep it without translating again. Switching between Freococo, Nara SAR and Raj leaves each version intact. Open **Menu → View Models** to download the English model. Tap a repository name to open its Hugging Face page. Use **••• → Remove Model** to free up storage. Saved translations remain available after model removal. Deleting the note also deletes its translations.

Model downloads continue in the background. The progress bar shows downloaded MB and percent. Tap **Pause** to stop temporarily, **Resume Download** to continue or **Cancel Download** to discard the partial download. If iOS no longer has the partial file, MSpeech may need to restart that file. MSpeech verifies each file before making the model available.

## Existing MBoard shortcuts

**Dictate with MBoard** and **Translate with MBoard** have moved to [MBoard](https://github.com/eimg/mboard#update-an-existing-shortcut). If you used either action, update MBoard and open **Help & Info** for instructions on replacing the MSpeech action in your saved shortcut. Your MSpeech notes and model downloads stay in place.

## Support and privacy

- [Support and contact](SUPPORT.md)
- [Privacy policy · ကိုယ်ရေးအချက်အလက် မူဝါဒ](PRIVACY.md)
- [Report an issue](https://github.com/eimg/mspeech/issues)
- [Building and testing MSpeech](CONTRIBUTING.md)
- [MIT license for MSpeech’s original code and documentation](LICENSE) and [third-party credits and licenses](THIRD_PARTY_NOTICES.md)
