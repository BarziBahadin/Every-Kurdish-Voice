# Architecture

Updated 16 December 2026. This describes the iPhone app. The Android version follows the same design but has only the live Sorani model ([android/](../android/README.md)).

The app turns Kurdish speech into text on the phone. There is no server.

## From voice to text

```mermaid
flowchart LR
  A[Microphone<br>16 kHz mono] --> B{Which dialect?}
  B -->|Sorani| C[Live model<br>words while speaking]
  B -->|Kurmanji, Southern, Hawrami| D[Whisper model<br>after Stop]
  C --> E[Kurdish letters only]
  D --> E
  E --> F[Text on screen]
  F --> G{A request?}
  G -->|Call or reminder| H[Ask, wait for «بەڵێ»]
  G -->|Question, torch or brightness| I[Answer or do it]
```

1. **Record.** [`Microphone.swift`](../ios/EveryKurdishVoice/Microphone.swift) captures 16 kHz mono sound and stops after 3 seconds of quiet.
2. **Skip silence.** [`SilenceGate.swift`](../ios/EveryKurdishVoice/SilenceGate.swift) keeps recordings without speech away from Whisper, which invents words for silence.
3. **Recognise.** One of the models below writes the text.
4. **Clean.** [`KurdishText.swift`](../ios/EveryKurdishVoice/KurdishText.swift) lets only Kurdish letters through and turns Arabic ي / ك into Kurdish ی / ک.
5. **Route.** [`Routing.swift`](../ios/EveryKurdishVoice/Routing.swift) first asks the [100 fixed voice commands](../.scratch/voice-commands/spec.md), then checks whether the sentence is a call, a reminder or a question the app knows. [`CommandMatcher.swift`](../ios/EveryKurdishVoice/CommandMatcher.swift) allows misheard letters, like keyboard autocorrect; when it isn't sure, the app shows the closest commands as buttons.

## Speech models

| Use | Model | Runtime | Size |
|---|---|---|---:|
| Sorani, live | Zipformer2 streaming, our fine-tune, INT8, 160 ms steps | sherpa-onnx | 69 MB |
| Sorani after Stop, and Automatic mode | Meta OmniASR CTC | ONNX Runtime | 647 MB |
| Kurmanji and Badini | Whisper Small, Q5_1 | whisper.cpp | 181 MB |
| Southern Kurdish | Whisper Small, Q5_1 | whisper.cpp | 181 MB |
| Hawrami | Whisper Base | whisper.cpp | 141 MB |

Sources and licences: [LICENSES.md](entry/LICENSES.md).

**Changing the live model is a file swap.** The folder `Documents/streaming` holds four model files and a `model.json` that names them ([`LiveModel.swift`](../ios/EveryKurdishVoice/LiveModel.swift)):

```json
{"name": "my-model", "encoder": "encoder.onnx", "decoder": "decoder.onnx", "joiner": "joiner.onnx", "tokens": "tokens.txt", "chunkMs": 160}
```

If `model.json` is invalid, the app uses the original Sorani files when they are still in the folder.

## Choices worth knowing

- **Two streams race for the first word.** A streaming model can only write at the end of each 160 ms step. A second stream starts half a step later, and the one that writes first is kept. Together with a decoder setting, this cut the first word from 439 to 394 ms ([measurements](../engine/evals/asr/results/2026-12-14-first-word.md)).
- **Dialect detection compares models.** For the first three sentences, four models hear the same audio. Each is scored on its confidence against its usual level, plus how many of its words are in that dialect's word list. The app asks before it switches. On clips never used to design the rule it was right 93% of the time for Sorani, 100% for Kurmanji, 77% for Southern and 93% for Hawrami (30 clips each, [details](../.scratch/dialect/README.md)). Treat it as experimental.
- **Calls, messages and reminders need a yes.** Deleting does too. For a message, the person also taps Send. The torch and brightness don't, because they are harmless and easy to undo.
- **No language model writes answers.** Replies come from fixed rules, so the app can't make up facts.

## Where things are stored

| What | Where on the phone |
|---|---|
| Models you copy in | The app's `Documents` folder |
| History of what was said, last 500 entries | `Application Support/history.json`, excluded from iCloud backup |
| Notes, lists, health notes, home, timers | `Application Support/commands.json`, excluded from iCloud backup |
| Recordings | A temporary file, deleted after it is turned into text |

More: [Privacy](privacy.md).

## Main code files

| File | What it does |
|---|---|
| `EveryKurdishVoiceApp.swift` | App start, main screens, recording and recognition flow |
| `DesignA.swift`, `Theme.swift` | Screen parts, colours and text sizes |
| `StreamingTranscriber.swift`, `LiveModel.swift` | Live Sorani |
| `HawramiTranscriber.swift` | All three Whisper models, despite its name |
| `OmniASRTranscriber.swift`, `OmniASRBridge.mm` | Meta OmniASR |
| `DialectDetector.swift`, `LanguageSettings.swift` | Dialect detection and language choice |
| `Calling.swift`, `Reminders.swift`, `Assistant.swift` | Calls, reminders and quick answers |
| `VoiceCommandCatalog.swift`, `CommandMatcher.swift` | The 100 voice commands in every dialect, and finding the one that was meant |
| `VoiceCommands.swift`, `VoiceCommandScreens.swift` | What each command does, the camera and the dial pad |
| `WakeWord.swift`, `WakeListener.swift`, `ListenIntent.swift` | «برادەر», Lock Screen and Action Button |
