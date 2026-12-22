# Wake word «برادەر» with the phone locked · 14 December 2026

The owner requires the app to work with the phone locked, and to wake on «برادەر» ("Bradar").

## Since 22 December 2026 (finish-app issue 06)

- `WakeGate` gets the model's text after every decoded chunk (`heard`), so a TV or a fan no longer keeps «برادەر» waiting for silence. One request per «برادەر».
- A command ends after 3 s of quiet; in a noisy room after 4 s without a new word (the model writes up to 1 s late); with a TV that never stops, 12 s after «برادەر».
- Without «برادەر» a model pass ends after 20 s. The next pass starts 2 s earlier, so a wake word on the cut is whole.
- While a yes/no question is open, `CallMatcher.roomAnswer` takes a strict yes or no without «برادەر», if it is all that was said, starts after a short quiet, and is followed by 3 s of quiet. «ئا», «ها», «هە», «ئێ», "ê", «ئەرێ بۆ», «باشە», «تەواو» and "ok" still need «برادەر». So does everything else: Help said again, «١١٢», names.
- The app is deaf while it speaks and 0.4 s after, and to anything said before the question was asked.
- After a tap on Speak, listening starts again by itself when the sentence and the reply are done and the app is open.
- The microphone restarts when a Bluetooth headset comes or goes. The Lock Screen shows «ئێستا گوێ ناگرم» during a phone call, and "Understood" only after something was understood.

Known limits: loud talk on a TV gets into the command. «برادەر یارمەتی» still opens the Help question, but a yes, or Help again, may be drowned: use the buttons. A TV that says only «بەڵێ», then nothing for 3 s, while a question is open counts as a yes.

The sections below are the first design, from 14 December.

## What iOS allows

| Want | Allowed? | Source |
| --- | --- | --- |
| Our own wake word with the app not running, like "Hey Siri" | **No.** Only Siri listens with no app running. Siri has no Kurdish. | Platform rule |
| Keep listening after the screen locks, if listening started while the app was open | **Yes**, with `UIBackgroundModes` `audio`, which is already in Info.plist. The app keeps running while it records. When recording stops, iOS suspends the app. | [Forum](https://developer.apple.com/forums/thread/106415), [forum](https://developer.apple.com/forums/thread/739647) |
| Start the microphone from the background or the Lock Screen | **Only through an `AudioRecordingIntent`** (iOS 18+): Action Button, Control Center or Lock Screen control, Shortcuts. Apple's doc says the app "must start a Live Activity when you begin the audio recording and keep it active", otherwise "the audio recording stops". | [AudioRecordingIntent](https://developer.apple.com/documentation/AppIntents/AudioRecordingIntent), read from Apple's doc data on 14 Dec |
| Hide that we are listening | **No.** The orange microphone dot always shows, and so does the Live Activity. | Platform rule |
| Keep listening through a phone call, Siri or another app's audio | **No.** These interrupt the audio session. Restart when the interruption ends. | AVAudioSession |
| App Store | Risk: reviewers reject `audio` background mode without a clear audio feature. Always-on listening for an assistant needs a clear explanation. | [Forum](https://developer.apple.com/forums/thread/91872) |

## Chosen design

1. **Start:** a family member sets the **Action Button** (iPhone 15 Pro and later; the owner's 17 Pro Max has one) to "گوێ بگرە" once. One press, even when the phone is locked, runs `StartListeningIntent`. That starts the Live Activity and the microphone. The in-app button does the same with the app open.
2. **Keep listening while locked:** use the `audio` background mode that is already set. Restart after interruptions (calls, Siri).
3. **Wake word:** a cheap energy gate (`WakeGate`) passes sound to the live Sorani model only while someone is speaking, with 0.6 s kept from before the sound started. `WakeWord.command(in:)` checks every live text update for «برادەر», and everything after it is the command (calling, reminders, answers).
4. **Stop:** "گوێ مەگرە" from the Action Button or the Live Activity, or the app's button.

Rejected:

- **A dedicated keyword-spotting model**, like sherpa-onnx KWS. No Kurdish model exists, and we don't train.
- **Running the model on all audio.** It costs about 3× the CPU of gating in the Mac test, and far more over a real day, which is mostly quiet.
- **Siri phrases.** Siri has no Kurdish.

## Measured on the Mac

Script: [`wake_check.py`](wake_check.py), results in [`mac-result.json`](mac-result.json). Sorani speech came from the Vekol Sorani voice, already on the Mac from agent 5: both speakers, 5 sentences. There was no download and no recorded person. Live model: INT8, 320 ms streaming, greedy, as on the phone.

- **The live model hears «برادەر»:** 6 of 6 wake sentences woke, and 0 of 4 non-wake sentences did. That includes «برادەرەکەم دوێنێ هاتە ماڵمان» ("my friend came yesterday"), which must not wake.
- **False wakes on real speech:** 0 in the 20 FLEURS Sorani clips.
- **Time to wake:** 0.9–1.6 s after speech starts. The rule "wait for the next word" adds about 0.3–0.6 s, but without it «برادەرەکەم» woke falsely: live text showed «برادەر» before «ەکەم» arrived.
- **CPU, Python on M1, 2 threads:** one FLEURS clip with 10 s of quiet before and after (29 s, 69% quiet).

  | Setup | CPU s per audio s |
  | --- | ---: |
  | Model always on | 0.10–0.38 (three runs) |
  | Energy gate + model only on speech | 0.03–0.12 |
  | Gate alone (Python) | 0.0007–0.0025 |
  | Gate alone (Swift, `-O`) | 2 ms per 60 s ≈ 0.00004 |

  Absolute numbers swing with other work on the Mac; the ~3× saving from gating held in every run. CPU use falls with the share of quiet time. A day of listening is mostly quiet, so the model rarely runs. On the iPhone the model alone measured 0.12× real time (live-sorani replay).
- **Battery: not measured.** The Mac can't stand in for the phone's battery. iPhone test plan, when the manager allows it: lock the phone with listening on for 60 minutes in a quiet room, then 60 minutes with Kurdish speech playing. Read the battery % before and after, and MetricKit CPU time.

Swift self-check (texts, 20 FLEURS predictions, and a pretend room and model for noise, cuts, pauses and open questions):

```bash
swiftc ios/EveryKurdishVoice/{WakeWord,KurdishText,Calling}.swift .scratch/wake-word/main.swift -o /tmp/wake-check && /tmp/wake-check
```

## Files (new only)

- [`EveryKurdishVoice/WakeWord.swift`](../../ios/EveryKurdishVoice/WakeWord.swift): `WakeWord` (text matcher) and `WakeGate` (energy gate). Foundation only.
- [`EveryKurdishVoice/ListenIntent.swift`](../../ios/EveryKurdishVoice/ListenIntent.swift): `StartListeningIntent`, `StopListeningIntent` (`AudioRecordingIntent`, iOS 18+, run while locked), `ListeningShortcuts`, `ListeningActivity` (Live Activity data), and `Listening.shared` hooks. Type-checks for iOS 16.4.

## Hook-up the integrator needs

1. Add both files to the app target.
2. `Info.plist`: `NSSupportsLiveActivities` = YES. `audio` background mode is already there.
3. **A widget extension target** (new): the Live Activity's Lock Screen view, using `ListeningActivity`, plus a `ControlWidget` button (iOS 18) running `StartListeningIntent`/`StopListeningIntent` for Control Center and the Lock Screen. Without it the Live Activity has no view.
4. App launch: set `Listening.shared.start` to start the microphone with the audio session category `.playAndRecord` (active before going to background). Feed 16 kHz blocks through a `WakeGate`. Each open segment runs one `StreamingTranscriber.run`. In `onText`, call `WakeWord.command(in:)`. When it returns a command, pass it to the end of the segment and send that to `calling.receive` / `reminders.receive`. When `segmentEnded`, finish the stream and check once more with `final: true`. Set `Listening.shared.stop` to stop it.
5. Observe `AVAudioSession.interruptionNotification`, and restart on `.ended`.

## Not done / risks

- The changes of 22 December have not run on an iPhone. The Action Button and locked behaviour are untested.
- The wake check used a synthetic voice. Real older speakers, noise and distance are unknown.
- The gate threshold (0.01 RMS) is a guess. Use the app's calibrated `SpeechWindow` threshold.
- Possible iOS limit: one unconfirmed forum report says iOS 26.5 stops background recording after about 50 s. The locked iPhone test must run for more than a minute.
