# Every Kurdish Voice

**Private iPhone preview · 0.1.0 (1) · 13 December 2026**

The app transcribes up to 29 seconds of Kurdish speech on the phone. Choose a variety before recording. The transcript appears after recording ends. Dialect detection, live partial text and spoken replies are outside this preview.

## Demonstrate the app without using a microphone

1. On the prepared phone, open **Every Kurdish Voice** and select **Hawrami**.
2. Open **…** in the top bar and choose **Transcribe comparison sample**. Both sample menu items contain Hawrami speech. The app uses whichever model is selected.
3. The previously observed output is **سەعات دوانزە خەریکە تەمامیۊ**. This is a saved example of model output, not a human reference.
4. Tap **×** and **Clear transcript** to return to the picker. The sample remains available.

For voluntary dictation, tap **Start recording**, allow microphone access and tap **Stop recording** after speaking. **Record again** clears the previous result. Use **Copy** or **Share** first if you want to keep it. Review names and numbers before use.

## Install from the private folder

This folder contains source and local models. An authorized developer must sign the app. Judge access and the permitted distribution route are still open. This snapshot has not had an independent clean install.

1. Work from a copy. In `Source`, keep `ios/EveryKurdishVoice.xcodeproj` beside `EveryKurdishVoice`. The latter includes `LocalAssets`, which Git normally ignores. It contains both runtimes, headers, notices, a bundled Hawrami model and a sample. A checkout alone can omit those files.
2. Open the project in Xcode. Select the **EveryKurdishVoice** target, the authorized development team and a provisioned bundle identifier. The original development setup used Xcode 27.2, automatic signing and a physical iPhone 17 Pro Max on iOS 27.2.1. The project deployment target is iOS 16.4. Older devices remain unverified.
3. Choose the connected physical iPhone as the destination. Install the signed build without benchmark launch arguments. Keep the existing working app and its data intact when preparing another installation.
4. In **Files → On My iPhone → Every Kurdish Voice**, copy the **contents** of the supplied `Documents` folder. Keep the two weights at the top level and both Sorani files together in the subfolder shown below. Close and reopen the app after changing weights.

| Picker option | File inside the app's Documents folder | Bytes |
| --- | --- | ---: |
| Hawrami | Included in app resources | 147,951,482 |
| Sorani | `OmniASR-CTC/model.onnx` | 627,717 |
| Sorani | `OmniASR-CTC/model.onnx.data` | 677,832,896 |
| Kurmanji (Badini, Bakur) | `kurmanji-q5_1.bin` | 190,085,504 |
| Southern Kurdish | `southern-q5_1.bin` | 190,085,504 |

The four external files take **1,058,631,621 bytes** in addition to the app. The two Whisper Small files have identical sizes. Preserve their names and use the supplied `SHA256SUMS` inventory to distinguish them. A missing model message usually means a file is incomplete, misnamed or one folder too deep. The older `OmniASR` folder is unused.

## Privacy and limits

The app requests microphone permission for recording. It processes speech locally and attempts to remove the temporary WAV when work ends. A crash or force quit can interrupt cleanup. Clearing a transcript does not remove copies already sent to the clipboard or other apps. Debug sample launches can print public transcripts to the console. Do not include private speech in diagnostic logs.

[Measured results](Results.md) · [Model sources and notices](Notices.md)
