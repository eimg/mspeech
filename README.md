# MSpeech

<img src="docs/images/mspeech.svg" alt="MSpeech app icon" width="80" height="80">

MSpeech turns spoken Burmese (မြန်မာ) into text on your iPhone or iPad. Dictate a phrase, then copy it into a message or note. Recognition works offline from the first launch, and your transcript history stays on your device.

Requires iOS or iPadOS 16 or later. You can use MSpeech on its own or dictate directly into a text field with its companion keyboard, [MBoard](https://github.com/eimg/mboard).

The current App Store release is MSpeech 0.2 (build 3). This guide covers the 0.2.1 release candidate (build 4).

<p>
  <a href="AppStore/Screenshots/iPhone/02-dark.png"><img src="AppStore/Screenshots/iPhone/02-dark.png" width="30%" alt="MSpeech recorder in dark mode on iPhone"></a>
  <a href="AppStore/Screenshots/iPhone/01-light.png"><img src="AppStore/Screenshots/iPhone/01-light.png" width="30%" alt="Burmese transcript history in light mode on iPhone"></a>
  <a href="AppStore/Screenshots/iPhone/03-mboard-enabled.png"><img src="AppStore/Screenshots/iPhone/03-mboard-enabled.png" width="30%" alt="MBoard dictation enabled in MSpeech on iPhone"></a>
</p>

<details>
<summary>iPad screenshots</summary>

<p>
  <a href="AppStore/Screenshots/iPad/02-dark.png"><img src="AppStore/Screenshots/iPad/02-dark.png" width="31%" alt="MSpeech recorder in dark mode on iPad"></a>
  <a href="AppStore/Screenshots/iPad/01-light.png"><img src="AppStore/Screenshots/iPad/01-light.png" width="31%" alt="Burmese transcript history in light mode on iPad"></a>
  <a href="AppStore/Screenshots/iPad/03-mboard-enabled.png"><img src="AppStore/Screenshots/iPad/03-mboard-enabled.png" width="31%" alt="MBoard dictation enabled in MSpeech on iPad"></a>
</p>
</details>

## Dictate a phrase

1. Open MSpeech and tap the large microphone. Allow microphone access the first time.
2. Speak in Burmese. Text appears as you talk. Pause for about two seconds or tap the waveform to finish.
3. MSpeech saves the Freococo transcript in your history. Tap Copy to use it elsewhere.

Open **Info → Speech models** to download and enable **Nara SAR** (449.8 MB) or **Raj-0.6B** (847.4 MB). After a new standalone dictation, open the latest transcript’s **•••** menu and choose an enabled model to run. Reopen the menu to run another model or switch between saved versions. MSpeech remembers your choice for each phrase. Copy uses the text on screen. If an optional model is enabled when you finish, MSpeech keeps that phrase’s audio in memory until you start another standalone recording, delete the phrase, disable all optional models, or exit the app. MBoard uses Freococo.

You can record up to 20 seconds at a time. Your latest phrase appears first, with earlier phrases grouped by day. Once you have transcripts on seven different days, tap the calendar beside Info and choose a dotted date to jump to its first transcript. Open a phrase’s menu to delete it. To delete everything, open **Info → Clear History** and confirm.

## Voice typing with MBoard

With MBoard 0.2.0 or later, you can speak directly into a message or note. If MSpeech shows **MBoard ရယူရန်** below the recorder, tap it to open MBoard’s App Store page. With MBoard 0.1.5, use Copy and Paste to move a phrase from MSpeech into your message.

1. In **Settings → General → Keyboard → Keyboards**, add **MBoard**, then open its entry and turn on **Allow Full Access**.
2. In MSpeech, tap **MBoard တွင် အသံဖြင့် စာရိုက်ရန်** below the recorder.
3. Return to your text field, select **MBoard** with the globe key, and tap the keyboard microphone. Speak, then pause to insert the phrase.

Keyboard phrases stay out of MSpeech history. Tap **မိုက်ပိတ်ရန်** in the MSpeech banner to turn off the microphone. The session also ends after two idle minutes. [MBoard keyboard guide](https://github.com/eimg/mboard#enable-mboard)

In MSpeech 0.2.1, **Dictate with MBoard** records one phrase and requires iOS 18 or later and MBoard 0.2.2 or later. Allow microphone access in MSpeech first and turn on Live Activities. With the shortcut assigned to Double Back Tap, focus a text field with the MBoard typing keyboard visible, then double-back-tap. Start speaking when you feel the ready vibration, and pause to finish. If haptics are off, start speaking when MBoard shows **နားထောင်နေသည်…** on the keyboard. If MBoard cannot confirm the cursor was ready at the time of the press, the shortcut indicator may appear briefly, then close. The microphone stays off. Double-back-tap again while speaking to finish early. MSpeech releases the microphone when the phrase finishes or when it hears no speech for six seconds. MBoard inserts the text at the original cursor. If you moved the cursor or reopened the keyboard during the phrase, tap **စာထည့်ရန်** to insert the pending text. If you use MBoard 0.2.0 or 0.2.1, follow the steps above to start a session in MSpeech and dictate with the keyboard microphone.

## Support and privacy

- [Support and contact](SUPPORT.md)
- [Privacy policy · ကိုယ်ရေးအချက်အလက် မူဝါဒ](PRIVACY.md)
- [Report an issue](https://github.com/eimg/mspeech/issues)
- [Building and testing MSpeech](CONTRIBUTING.md)
- [MIT license for MSpeech’s original code and documentation](LICENSE) and [third-party credits and licenses](THIRD_PARTY_NOTICES.md)
