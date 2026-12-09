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

Open **Menu → Speech Models** to download and enable **Nara SAR** (449.8 MB) or **Raj-0.6B** (847.4 MB). After a new standalone dictation, open the latest transcript’s **•••** menu and choose an enabled model to run. Reopen the menu to run another model or switch between saved versions. MSpeech remembers your choice for each phrase. Copy uses the text on screen. In the development build, **••• → Share** opens the system share sheet with just the displayed text, including for older notes. If an optional model is enabled when you finish, MSpeech keeps that phrase’s audio in memory until you start another standalone recording, delete the phrase, disable all optional models, or exit the app. MBoard uses Freococo.

You can record up to 20 seconds at a time. Your latest phrase appears first, with earlier phrases grouped by day. Once you have transcripts on seven different days, tap the calendar beside the menu and choose a dotted date to jump to its first transcript. Open a phrase’s menu to delete it. To delete everything, open **Menu → Clear History** and confirm.

## Translate a saved note into English (development build)

Open a saved note’s **••• → Translate**. The first time, tap **Download English Model** (424 MB). When the download finishes, MSpeech translates the displayed Burmese text on your device. You can use older notes without their audio. Check names, dates, numbers and meaning against the original before using the result. **Copy** and **Share** in this sheet use only the English text.

Each note remembers its translations by source text. Switching between Freococo, Nara SAR and Raj leaves each version intact. **Menu → Translation Models** lets you download or remove the model. Saved translations remain available after model removal. Deleting the note also deletes its translations.

## Voice typing with MBoard

The current MBoard source includes its own embedded Burmese recognizer. For quick dictation, enable **ကီးဘုတ်တွင် အသံဖြင့် စာရေးရန်** in the MBoard app, grant **MBoard** Microphone permission, enable its **Allow Full Access**, then tap the keyboard microphone. This workflow needs no MSpeech installation or model download. See [direct keyboard dictation](https://github.com/eimg/mboard#dictate-directly-in-the-keyboard).

MSpeech’s **Dictate with MBoard** shortcut provides continuous dictation using **MSpeech’s** Microphone permission and bundled Freococo model. Existing shortcuts keep working. Open **Menu → App Information → MBoard တွင် အသုံးပြုရန်** for the in-app guide.

1. Allow microphone access in MSpeech, enable Live Activities, and enable **Allow Full Access** for MBoard. Back Tap requires an iPhone running iOS 18 or later and MBoard 0.2.2 or later.
2. In Shortcuts, add **MSpeech → Dictate with MBoard**. Assign it under **Settings → Accessibility → Touch → Back Tap → Double Tap**.
3. Open MBoard in your text field and double-back-tap. Speak when the keyboard shows **နားထောင်နေသည်…**. Pause to insert each phrase, then continue speaking.
4. Double-back-tap again to finish and close the microphone. The session also closes after two idle minutes. You can also stop an active shortcut session from MSpeech’s banner.

Finish any recording in MBoard before starting Back Tap. If the keyboard cannot confirm an eligible cursor, or its built-in recognizer is busy, the shortcut keeps MSpeech’s microphone off. While a companion session or unclaimed transcript exists, MBoard’s microphone controls that workflow. If you typed, moved the cursor or reopened the keyboard, tap **စာထည့်ရန်** to insert the pending phrase at an eligible cursor with no selection. Keyboard phrases stay out of MSpeech history.

Earlier MSpeech builds also offer **MBoard တွင် အသံဖြင့် စာရိုက်ရန်** to start a session in the app with MBoard 0.2.0 or later. The current source uses the shortcut for companion sessions. [MBoard companion guide](https://github.com/eimg/mboard#companion-dictation-with-mspeech)

## Support and privacy

- [Support and contact](SUPPORT.md)
- [Privacy policy · ကိုယ်ရေးအချက်အလက် မူဝါဒ](PRIVACY.md)
- [Report an issue](https://github.com/eimg/mspeech/issues)
- [Building and testing MSpeech](CONTRIBUTING.md)
- [MIT license for MSpeech’s original code and documentation](LICENSE) and [third-party credits and licenses](THIRD_PARTY_NOTICES.md)
