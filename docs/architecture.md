# Architecture

Updated 22 December 2026. This describes the iPhone app. The Android version follows the same design but has only the live Sorani model and 213 of the 214 commands. The rules for calls, Help, answers and reminders below are the same there, and tests compare them with the iPhone. Search Google opens the browser there ([android/](../android/README.md)).

The app turns Kurdish speech into text on the phone. There is no server. The voice never leaves the phone.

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
  G -->|Help, call or reminder| H[Ask, wait for «بەڵێ»]
  G -->|Question, torch or brightness| I[Answer or do it]
```

1. **Record.** [`Microphone.swift`](../ios/EveryKurdishVoice/Microphone.swift) captures 16 kHz mono sound and stops after 3 seconds of quiet.
2. **Skip silence.** [`SilenceGate.swift`](../ios/EveryKurdishVoice/SilenceGate.swift) keeps recordings without speech away from Whisper, which invents words for silence.
3. **Recognise.** One of the models below writes the text.
4. **Clean.** [`KurdishText.swift`](../ios/EveryKurdishVoice/KurdishText.swift) lets only Kurdish letters through and turns Arabic ي / ك into Kurdish ی / ک.
5. **Repair numbers.** [`SpokenTime.swift`](../ios/EveryKurdishVoice/SpokenTime.swift) repairs a misheard "remind me" and clock words such as "half" and "quarter", and matches a misheard number after «سەعات» or before «خولەک» to the nearest one in reminders and timers. It never rewrites a sentence that asks for help. If two fit, the app asks. It can't notice when the model writes another real number, so the app always reads the time back.
6. **Route.** The sentence goes to the first part of the app that knows it ([order](#who-gets-the-sentence)). [`CommandMatcher.swift`](../ios/EveryKurdishVoice/CommandMatcher.swift) allows misheard letters, like keyboard autocorrect; when it isn't sure, the app shows the closest commands as buttons. It works well for the app's own command sentences, but in everyday wordings the right command runs first time for only 15–39% of written test sentences, depending on the dialect: 32% overall, up from 14% ([results](../.scratch/voice-commands/benchmark/results.md#now-214-commands-new-wordings-and-the-help-fix)).

## Who gets the sentence

`handle` in `EveryKurdishVoiceApp.swift` asks in this order. [`Routing.swift`](../ios/EveryKurdishVoice/Routing.swift) holds the rules.

1. **Help.** A cry for help is checked before everything else and drops any other open question.
2. **"Switch language?"**, if the app has just asked it.
3. **The [214 voice commands](../.scratch/voice-commands/spec.md).** While a call or reminder question is open, only a clear new command gets past it.
4. **Calls**, then **reminders**, then **quick answers**. Reminder sentences and questions such as prayer times skip calls.
5. **Plain text.** If it sounded like a request, the app points to "What can I say?". It also offers **Search Google**: only after a tap does it open Google's results inside the app ([`GoogleSearch.swift`](../ios/EveryKurdishVoice/GoogleSearch.swift)), and the words then go to Google.

**Confirmed or corrected text.** «ئەمە ڕاستە» (this is correct) and «باشە، بیکە» (OK, do it, in the edit sheet) send the text on the screen through the same order as a new request. `ReviewedText` in `Routing.swift` decides whether there is anything to do.

- Open questions are dropped first, so a corrected «بەڵێ» answers nothing, and corrected Help asks again.
- Text that already ran doesn't run again: the app repeats its reply. The button shows only while it has something to do.
- If the misheard text already changed something, such as a note or a timer, that stays. The app says what it did before the correction and carries out the new text.
- Text the app understands as typed is never repaired (`Routing.asWritten`), and it never leads to "Switch language?".
- The corrected text replaces the misheard History entry.

**The Help rule.** Help always asks before it calls the emergency contact, or 112 if none is set. A yes places the call, and so does a second clear cry for help while the question is open. This is the only call without a yes. Any other cry, or a word of danger, keeps the question open and asks again. Known gap: a cry for help in the same sentence as "remind me" only sets a reminder.

**A word is not a request** (since 22 December 2026). One call, Help or clock word somewhere in a sentence used to be enough.

- **A call** needs a call word and either a request verb close behind it («پەیوەندی بە X بکە», "bike") or a person after «بە», «بۆ» or "ji", in case the verb was misheard. "Mum said call Dad", "I called him", "don't call" and «تەلەفۆنەکەم» (my phone) are not calls.
- **WhatsApp** is a call only when someone is to be called. Otherwise the command opens the app.
- **Help** still asks when in doubt. It stays quiet only when the words clearly mean something else: a helper, help given to or by someone else, refused help, housework, or one mention in long speech about others.
- **A fixed answer** needs a question («چەندە», «کەی»), or the word almost alone («کاتی بانگ»).
- **A reminder** gives way when a command clearly fits and a question follows at once ("remind me what is on my list").

**What counts as yes.** At most four words, starting with a yes word, with nothing unrelated. Any "no" wins. Questions end after 60 seconds.

## Which screen shows

`MainScreen` in `DesignA.swift` picks one screen: home, listening, the text, a question, done, a tapped reminder or a message. `ScreenFrame` draws them all the same way: Help at the top, one big button in a fixed place, one smaller choice under it. After a change, `TapGate` ignores taps for half a second, except on Help.

## Reminders that reach the person

Reminders are normal iPhone notifications. When one is set, and when the app opens, the app reads the phone's settings and warns if permission, banners or sound are off, or if the Scheduled Summary would hold it back. The sound may play while «برادەر» listens. A tapped reminder has its own screen (`Reminders.tapped`), which waits for an open question or a recording. The app can't see Focus or silent mode. [Every known risk](../.scratch/reminders/delivery.md).

## Listening for «برادەر»

- It starts with the Action Button or a Control (iOS 18 or later) and goes on with the phone locked. [`WakeWord.swift`](../ios/EveryKurdishVoice/WakeWord.swift) looks for the word after every piece of live text, so a TV doesn't have to stop first.
- A command ends after 3 seconds of quiet, after 4 seconds without new words in a noisy room, or 12 seconds after «برادەر».
- While a yes/no question is open, «بەڵێ», «ئەرێ», "erê", "belê" or a no counts without «برادەر», if it is said alone. «باشە», «تەواو» and "ok" don't.
- The app doesn't listen to itself: it is deaf while it speaks and just after.
- After a tap on Speak, listening starts again by itself once the app is open and free.
- A locked iPhone can't place a call. The app asks to unlock first, and the question waits.

More: [design and limits](../.scratch/wake-word/README.md).

## Speech models

The live model is the default for Sorani. If it isn't on the phone, the app uses OmniASR, which writes after Stop. OmniASR loads only when it is needed. A model picked by hand in Settings is remembered until a dialect is chosen.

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

## Planned store release

**Decided 22 December 2026, not built yet.** The store download is 200 MB at most. Setup then downloads only the model for the chosen dialect from our own server.

| Part | Now | Planned |
|---|---|---|
| App | 185 MB (Release build, 22 December), Hawrami model inside | 200 MB at most, on both stores |
| Models | All copied to `Documents` by hand | One downloaded during setup, others when chosen |
| Everything installed | About 1.3 GB | The app plus one model: Sorani 69 MB, Kurmanji or Southern 181 MB |
| Internet | Never | Only to download a model |

- **What the server does:** it sends model files. It never receives speech, text or personal data.
- **What the app must do:** ask before a large download on mobile data, continue after a break, check the SHA-256 before using a file, and say clearly when it fails. Help must work before any model is there.
- **Still open:** where the server runs (the project spends no money), whether Hawrami stays inside the app (without it, the app is about 45 MB), whether OmniASR (647 MB) is offered at all, and the licence of the live Sorani model, which must allow sharing before we host it.
- [Privacy](privacy.md) must change when this is built, because the phone will then contact a server.

## Choices worth knowing

- **Two streams race for the first word.** A streaming model can only write at the end of each 160 ms step. A second stream starts half a step later, and the one that writes first is kept. Together with a decoder setting, this cut the first word from 439 to 394 ms ([measurements](../engine/evals/asr/results/2026-12-14-first-word.md)).
- **Dialect detection compares models.** For the first three sentences, four models hear the same audio. Each is scored on its confidence against its usual level, plus how many of its words are in that dialect's word list. The app asks before it switches. On clips never used to design the rule it was right 93% of the time for Sorani, 100% for Kurmanji, 77% for Southern and 93% for Hawrami (30 clips each, [details](../.scratch/dialect/README.md)). Treat it as experimental.
- **Calls, messages and reminders need a yes.** Deleting does too, and so does «دەرمانەکەم خوارد» (I took my medicine), unless the person says «ئێستا» (now) or «تازە» (just now). Help said twice is the one exception. For a message, the person also taps Send. The torch and brightness don't, because they are harmless and easy to undo.
- **No language model writes answers.** Replies come from fixed rules, so the app can't make up facts.

## Where things are stored

| What | Where on the phone |
|---|---|
| Models you copy in | The app's `Documents` folder |
| History of what was said, last 500 entries | `Application Support/history.json`, excluded from iCloud backup |
| Notes, lists, health notes, home, timers | `Application Support/commands.json`, excluded from iCloud backup |
| Family, emergency contact, name | `Application Support/family.json`, excluded from iCloud backup |
| Reminders | iPhone notifications |
| Recordings | A temporary file, deleted after it is turned into text |

The three `.json` files share one set of rules (`PrivateFile` in `History.swift`): encrypted until the first unlock after a restart, a damaged file is kept aside and never overwritten, and a failed save is said and shown. `PersonalData.deleteAll` in the same file deletes everything about the person.

More: [Privacy](privacy.md).

## Main code files

| File | What it does |
|---|---|
| `EveryKurdishVoiceApp.swift` | App start, main screens, recording and recognition flow |
| `DesignA.swift`, `Theme.swift` | The main screens, which one shows (`MainScreen`), colours and text sizes |
| `StreamingTranscriber.swift`, `LiveModel.swift` | Live Sorani |
| `HawramiTranscriber.swift` | All three Whisper models, despite its name |
| `OmniASRTranscriber.swift`, `OmniASRBridge.mm` | Meta OmniASR |
| `DialectDetector.swift`, `LanguageSettings.swift` | Dialect detection and language choice |
| `Routing.swift` | Who gets the sentence |
| `History.swift` | History, private files and "Delete all my data" |
| `Calling.swift`, `Reminders.swift`, `Assistant.swift` | Calls, reminders and quick answers |
| `SpokenTime.swift` | Misheard "remind me", clock words and numbers in reminders and timers |
| `GoogleSearch.swift` | Google's results after a tap |
| `FamilyPhotos.swift` | The family photos on the home screen |
| `VoiceCommandCatalog.swift`, `CommandMatcher.swift` | The 214 voice commands in every dialect, and finding the one that was meant |
| `VoiceCommands.swift`, `VoiceCommandScreens.swift` | What each command does, the camera and the dial pad |
| `WakeWord.swift`, `WakeListener.swift`, `ListenIntent.swift` | «برادەر», Lock Screen and Action Button |
