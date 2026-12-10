# MSpeech

<img src="docs/images/mspeech.svg" alt="MSpeech app icon" width="80" height="80">

MSpeech turns spoken Burmese (မြန်မာ) into text on your iPhone or iPad. Dictate a phrase, then copy it into a message or note. Recognition works offline from the first launch, and your transcript history stays on your device.

Requires iOS or iPadOS 16 or later. You can use MSpeech on its own or dictate directly into a text field with its companion keyboard, [MBoard](https://github.com/eimg/mboard).

The current App Store release is MSpeech 0.2.2 (build 5). This guide covers MSpeech 0.3.0 (build 6), prepared for submission alongside MBoard 0.3.0. MBoard’s embedded keyboard dictation is new in that release; its shortcut integration remains available with MBoard 0.2.2 or later.

<p>
  <a href="AppStore/Screenshots/iPhone/02-dark.png"><img src="AppStore/Screenshots/iPhone/02-dark.png" width="30%" alt="MSpeech recorder in dark mode on iPhone"></a>
  <a href="AppStore/Screenshots/iPhone/01-light.png"><img src="AppStore/Screenshots/iPhone/01-light.png" width="30%" alt="Burmese transcript history in light mode on iPhone"></a>
  <a href="AppStore/Screenshots/iPhone/03-speech-models.png"><img src="AppStore/Screenshots/iPhone/03-speech-models.png" width="30%" alt="Optional offline speech models in MSpeech on iPhone"></a>
</p>

<details>
<summary>iPad screenshots</summary>

<p>
  <a href="AppStore/Screenshots/iPad/02-dark.png"><img src="AppStore/Screenshots/iPad/02-dark.png" width="31%" alt="MSpeech recorder in dark mode on iPad"></a>
  <a href="AppStore/Screenshots/iPad/01-light.png"><img src="AppStore/Screenshots/iPad/01-light.png" width="31%" alt="Burmese transcript history in light mode on iPad"></a>
  <a href="AppStore/Screenshots/iPad/03-speech-models.png"><img src="AppStore/Screenshots/iPad/03-speech-models.png" width="31%" alt="Optional offline speech models in MSpeech on iPad"></a>
</p>
</details>

## Dictate a phrase

1. Open MSpeech and tap the large microphone. Allow microphone access the first time.
2. Speak in Burmese. Text appears as you talk. Pause for about two seconds or tap the waveform to finish.
3. MSpeech saves the Freococo transcript in your history. Tap Copy to use it elsewhere. With history, the smaller circular microphone at the bottom starts your next phrase.

Open **Menu → View Models** to download **Nara SAR** (449.8 MB) or **Raj-0.6B** (847.4 MB). After a new standalone dictation, open the latest transcript’s **•••** menu and choose a downloaded model to run. Reopen the menu to run another model or switch between saved versions. MSpeech remembers your choice for each phrase. Copy uses the text on screen. In the development build, **••• → Share** opens the system share sheet with just the displayed text, including for older notes. If an optional speech model is installed when you finish, MSpeech keeps that phrase’s audio in memory until you start another standalone recording, delete the phrase, remove all optional speech models, or exit the app. MBoard uses Freococo.

You can record up to 20 seconds at a time. Your latest phrase appears first, with earlier phrases grouped by day. Once you have transcripts on seven different days, tap the calendar beside the menu and choose a dotted date to jump to its first transcript. Open a phrase’s menu to delete it. To delete everything, open **Menu → Clear History** and confirm.

## Translate a saved note (development build)

Tap **Translate** beside Copy on a saved note. The first time, confirm the 424 MB download. English appears beneath the Burmese text by default, with its own Copy button. Tap **Translate** again to hide it. MSpeech translates the selected version on your device, even for older notes without audio. The note’s **Copy** and **Share** actions still use the selected Burmese transcript.

History shows up to five lines each of the transcript and translation. If either is longer, tap **Expand** to read both in one sheet. You can also translate directly in the sheet. Copy and Share always use the full text.

On iOS 18 or later, tap the language above the result to choose English, Japanese, Thai or Korean. **More Languages** lists other languages your device supports from English. Simplified Chinese and Traditional Chinese both stay under **More Languages**, even when selected. With **Default Translation Language → Last Used**, the last language you successfully translated into becomes the default for new translations. Each open card keeps its own selection. MSpeech reuses the English result and passes it to Apple Translation on the device. iOS may ask to download languages on first use. Once installed, the languages work offline. Check names, numbers and dates carefully because errors in English can carry through.

Each note remembers its translations by language and source text. Switching between Freococo, Nara SAR and Raj leaves each version intact. Open **Menu → View Models** to download the English model. Tap a repository name to open its Hugging Face page. Use **••• → Remove Model** to free up storage. Saved translations remain available after model removal. Deleting the note also deletes its translations.

## Voice typing with MBoard

The current MBoard source includes its own embedded Burmese recognizer. For quick dictation, enable **ကီးဘုတ်တွင် အသံဖြင့် စာရေးရန်** in the MBoard app, grant **MBoard** Microphone permission, enable its **Allow Full Access**, then tap the keyboard microphone. This workflow needs no MSpeech installation or model download. See [direct keyboard dictation](https://github.com/eimg/mboard#dictate-directly-in-the-keyboard).

MSpeech’s **Dictate with MBoard** shortcut provides continuous dictation using **MSpeech’s** Microphone permission and bundled Freococo model. Existing shortcuts keep working. Open **Menu → App Information → MBoard တွင် အသုံးပြုရန်** for the in-app guide.

1. Allow microphone access in MSpeech, enable Live Activities, and enable **Allow Full Access** for MBoard. Back Tap requires an iPhone running iOS 18 or later and MBoard 0.2.2 or later.
2. In Shortcuts, add **MSpeech → Dictate with MBoard**. Assign it under **Settings → Accessibility → Touch → Back Tap → Double Tap**.
3. Open MBoard in your text field and double-back-tap. Speak when the keyboard shows **နားထောင်နေသည်…**. Pause to insert each phrase, then continue speaking.
4. Double-back-tap again to finish and close the microphone. The session also closes after two idle minutes. You can also stop an active shortcut session from MSpeech’s banner.

Finish any recording in MBoard before starting Back Tap. If the keyboard cannot confirm an eligible cursor, or its built-in recognizer is busy, the shortcut keeps MSpeech’s microphone off. While a companion session or unclaimed transcript exists, MBoard’s microphone controls that workflow. If you typed, moved the cursor or reopened the keyboard, tap **စာထည့်ရန်** to insert the pending phrase at an eligible cursor with no selection. Keyboard phrases stay out of MSpeech history.

Earlier MSpeech builds also offer **MBoard တွင် အသံဖြင့် စာရိုက်ရန်** to start a session in the app with MBoard 0.2.0 or later. The current source uses the shortcut for companion sessions. [MBoard companion guide](https://github.com/eimg/mboard#companion-dictation-with-mspeech)

## Translate with MBoard (development build)

Download the English pack in **More → View Models**, enable MBoard Full Access, then assign **MSpeech → Translate with MBoard** to Back Tap. Select Burmese text to translate just that passage, or leave the caret in a short draft to translate the whole field. The limit is 240 characters and 4 KB. If the host shows only part of the field, select the passage explicitly. Review the result and tap **အစားထိုးပါ** (Replace). Undo restores the original text. Choose **Menu → Default Translation Language** in MSpeech. Last Used follows the most recent successful note language and starts with English. A named default stays pinned. English uses the MSpeech model on iOS 18 or later. Other keyboard targets require iOS 26 or later and the corresponding Apple languages installed on the device. Translate a note into that language in MSpeech to download them. The language list shows which targets are ready offline and which downloads are needed. MBoard displays Burmese progress and error messages in the suggestion strip. An error clears after four seconds or when you resume typing.

## Support and privacy

- [Support and contact](SUPPORT.md)
- [Privacy policy · ကိုယ်ရေးအချက်အလက် မူဝါဒ](PRIVACY.md)
- [Report an issue](https://github.com/eimg/mspeech/issues)
- [Building and testing MSpeech](CONTRIBUTING.md)
- [MIT license for MSpeech’s original code and documentation](LICENSE) and [third-party credits and licenses](THIRD_PARTY_NOTICES.md)
