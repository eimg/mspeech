# MSpeech

<img src="docs/images/mspeech.svg" alt="MSpeech app icon" width="80" height="80">

MSpeech turns spoken Burmese (မြန်မာ) into text on your iPhone or iPad. Dictate a phrase, then copy it into a message or note. Recognition works offline from the first launch, and your transcript history stays on your device.

Requires iOS or iPadOS 16 or later. You can use MSpeech on its own or dictate directly into a text field with its companion keyboard, [MBoard](https://github.com/eimg/mboard).

This guide covers the MSpeech 0.4.1 release candidate (build 10). MBoard 0.4.1 can translate directly on the keyboard using the same English model as MSpeech. The continuous dictation shortcut remains compatible with MBoard 0.2.2 or later.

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

## Dictate a phrase

1. Open MSpeech and tap the large microphone. Allow microphone access the first time.
2. Speak in Burmese. Text appears as you talk. Pause for about two seconds or tap the waveform to finish.
3. MSpeech saves the Freococo transcript in your history. Tap Copy to use it elsewhere. With history, the smaller circular microphone at the bottom starts your next phrase.

Open **Menu → View Models** to download **Nara SAR** (449.8 MB) or **Raj-0.6B** (847.4 MB). After a new standalone dictation, open the latest transcript’s **•••** menu and choose a downloaded model to run. Reopen the menu to run another model or switch between saved versions. MSpeech remembers your choice for each phrase. Copy uses the text on screen. **••• → Share** opens the system share sheet with just the displayed text, including for older notes. If an optional speech model is installed when you finish, MSpeech keeps that phrase’s audio in memory until you start another standalone recording, delete the phrase, remove all optional speech models, or exit the app. MBoard uses Freococo.

You can record up to 20 seconds at a time. Your latest phrase appears first, with earlier phrases grouped by day. Once you have transcripts on seven different days, tap the calendar beside the menu and choose a dotted date to jump to its first transcript. Open a phrase’s menu to delete it. To delete everything, open **Menu → Clear History** and confirm.

## Translate a saved note

Tap **Translate** beside Copy on a saved note. If the shared English model is missing, confirm the 424 MB download. English appears beneath the Burmese text by default, with its own Copy button. Tap **Translate** again to hide it. MSpeech translates the selected version on your device, even for older notes without audio. The note’s **Copy** and **Share** actions still use the selected Burmese transcript.

History shows up to five lines each of the transcript and translation. If either is longer, tap **Expand** to read both in one sheet. You can also translate directly in the sheet. Copy and Share always use the full text.

On iOS 18 or later, tap the language above the result to choose English, Japanese, Thai or Korean. **More Languages** lists other languages your device supports from English. Simplified Chinese and Traditional Chinese both stay under **More Languages**, even when selected. With **Default Translation Language → Last Used**, the last language you successfully translated into becomes the default for new translations. Each open card keeps its own selection. MSpeech reuses the English result and passes it to Apple Translation on the device. iOS may ask to download languages on first use. If you dismiss the prompt, tap **ပြန်လုပ်ကြည့်မည်** on the note to try again. Once installed, the languages work offline. Check names, numbers and dates carefully because errors in English can carry through.

Each note remembers its translations by language and source text. Switching between Freococo, Nara SAR and Raj leaves each version intact. Open **Menu → View Models** to download the English model. Tap a repository name to open its Hugging Face page. Use **••• → Remove Model** to free up storage. Saved translations remain available after model removal. Deleting the note also deletes its translations.

Model downloads continue in the background. The progress bar shows downloaded MB and percent. Tap **Pause** to stop temporarily, **Resume Download** to continue or **Cancel Download** to discard the partial download. If iOS no longer has the partial file, MSpeech may need to restart that file. MSpeech verifies each file before making the model available.

## Voice typing with MBoard

The current MBoard source includes its own embedded Burmese recognizer. For quick dictation, enable **ကီးဘုတ်တွင် အသံဖြင့် စာရေးရန်** in the MBoard app, grant **MBoard** Microphone permission, enable its **Allow Full Access**, then tap the keyboard microphone. This workflow needs no MSpeech installation or model download. See [direct keyboard dictation](https://github.com/eimg/mboard#dictate-directly-in-the-keyboard).

MSpeech’s **Dictate with MBoard** shortcut provides continuous dictation using **MSpeech’s** Microphone permission and bundled Freococo model. Existing shortcuts keep working. On a supported iPhone, open **Menu → App Information → Back Tap အသုံးပြု၍ အသံဖြင့်စာရေးနည်း** for the in-app guide.

1. Allow microphone access in MSpeech, enable Live Activities, and enable **Allow Full Access** for MBoard. Back Tap requires an iPhone running iOS 18 or later and MBoard 0.2.2 or later.
2. In Shortcuts, add **MSpeech → Dictate with MBoard**. Assign it under **Settings → Accessibility → Touch → Back Tap → Double Tap**.
3. Open MBoard in your text field and double-back-tap. Speak when the keyboard shows **နားထောင်နေသည်…**. Pause to insert each phrase, then continue speaking.
4. Double-back-tap again to finish and close the microphone. The session also closes after two idle minutes. You can also stop an active shortcut session from MSpeech’s banner.

Finish any recording in MBoard before starting Back Tap. If the keyboard cannot confirm an eligible cursor, or its built-in recognizer is busy, the shortcut keeps MSpeech’s microphone off. While a companion session or unclaimed transcript exists, MBoard’s microphone controls that workflow. If you typed, moved the cursor or reopened the keyboard, tap **စာထည့်ရန်** to insert the pending phrase at an eligible cursor with no selection. Keyboard phrases stay out of MSpeech history.

Earlier MSpeech builds also offer **MBoard တွင် အသံဖြင့် စာရိုက်ရန်** to start a session in the app with MBoard 0.2.0 or later. The current source uses the shortcut for companion sessions. [MBoard companion guide](https://github.com/eimg/mboard#companion-dictation-with-mspeech)

## Translate directly in the keyboard

In an updated MBoard keyboard, leave the cursor at the end of your draft without selecting text, then tap **Translate** beside the microphone. This works without Full Access, a shortcut or a running MSpeech app. See **MBoard → Translation → ကီးဘုတ်တွင် ဘာသာပြန်ခြင်း** for the Burmese guide.

The toolbar and shortcut use the same preview in updated MBoard.

- **အောက်မှာထည့်ပါ** (Add Below) keeps your draft and inserts the translation after a blank line.
- **အစားထိုးပါ** (Replace) is disabled when the editor cannot show the entire original at once. If Undo appears after replacement, use it before typing or moving the cursor.
- **Copy** at the top right copies the complete translation, including blank lines, and keeps the preview open. Tap **×** at the top left to close it without editing your draft.

Open updated MSpeech once to share an existing verified English model with MBoard. Check **MBoard → Translation** for **Ready offline** before downloading the 424 MB model. Removing the shared model affects both apps. The shared download contains model files only. Each app keeps its own notes, recordings and translation history.

On iOS 18 or later, tap the language above the preview and confirm any missing Apple language download. The toolbar remembers its own last successful target. The MSpeech language setting below applies to notes and the shortcut.

## Translate with MBoard

Use MBoard and standalone MSpeech 0.4.0 or later. Check the English model (424 MB) under **MSpeech → Menu → View Models** and turn on **Allow Full Access** for MBoard. Translation works without microphone permission or Live Activities.

1. In Shortcuts, save **MSpeech → Translate with MBoard**. On a supported iPhone, assign it to **Settings → Accessibility → Touch → Back Tap → Triple Tap**. See **Menu → App Information → Back Tap နှင့် ဘာသာပြန်စနစ်အသုံးပြုနည်း** for the in-app guide.
2. Finish any dictation session. With MBoard visible, leave the cursor at the end of the draft without selecting text. The updated pair accepts up to 2,000 written units (32 KiB). A Burmese syllable counts once, including its stacked letters and marks. Other text counts by grapheme, including spaces and punctuation. Earlier versions may limit the shortcut to 240 characters. If the editor hides part of the draft, try a shorter excerpt in a separate field.
3. Run the shortcut and [review the translation in MBoard](#translate-directly-in-the-keyboard). You can copy it, add it below the original, replace the original when enabled, or close the preview. The shortcut preserves typed line breaks and blank lines in every target language. It translates lines separately, so check meaning across lines. Some apps restrict input length or hide the result, which can prevent verification and Undo.

**MSpeech → Menu → Default Translation Language** applies to the shortcut and new note translations. Last Used starts with English and follows the last successful language choice in a note. Pick a named language to keep it pinned. The shortcut requires iOS 18 or later for English and iOS 26 or later for other installed Apple languages. To download them, translate a saved note into that language in MSpeech. The keyboard shows progress and short Burmese recovery messages in the suggestion strip.

## Support and privacy

- [Support and contact](SUPPORT.md)
- [Privacy policy · ကိုယ်ရေးအချက်အလက် မူဝါဒ](PRIVACY.md)
- [Report an issue](https://github.com/eimg/mspeech/issues)
- [Building and testing MSpeech](CONTRIBUTING.md)
- [MIT license for MSpeech’s original code and documentation](LICENSE) and [third-party credits and licenses](THIRD_PARTY_NOTICES.md)
