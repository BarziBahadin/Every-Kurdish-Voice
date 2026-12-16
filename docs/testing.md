# Testing and troubleshooting

## Test a change

Run everything from the repository root. App and speed tests run on a real iPhone, never on a simulator, and use Kurdish speech only.

| Check | Command |
|---|---|
| Reminders | `.scratch/reminders/run-tests.sh` |
| History | `.scratch/history/run-tests.sh` |
| Language choice | `.scratch/language/run-tests.sh` |
| Kurdish letters only | `.scratch/kurdish-only/run-tests.sh` |
| Live model files | `.scratch/live-model/run-tests.sh` |
| Scoring | `cd engine/evals/asr && python3 -m unittest test_score` |
| Android logic | `cd android && ./gradlew :core:test` |
| Entry build has no voice or GPL code | `zsh .scratch/entry-build/check.sh` |

Reproduce a published score:

```bash
cd engine && python3 evals/asr/score.py evals/asr/results/kurmanji-ankara-2026-12-15/outputs.json --check 23.90% 61.50%
```

How to measure accuracy and speed: [evaluation guide](../engine/evals/asr/README.md).

## Fix a problem

| Problem | Try this |
|---|---|
| The app says a speech model is missing | Copy everything **inside** the downloaded `Documents` folder into the app's folder, not the folder itself. Then reopen the app. |
| A model won't load | Check the download: run `shasum -a 256 -c CHECKSUMS.txt` in the downloaded folder. |
| Xcode can't find a framework or a model | `LocalAssets` must be at `ios/EveryKurdishVoice/LocalAssets`. |
| Xcode reports a signing error | Choose your own team in Signing & Capabilities. You may also need your own bundle identifier. |
| No words appear while speaking | Live text is Sorani only. Other dialects show text after Stop. |
| The text is in the wrong dialect | Choose the dialect in Settings and turn off "Switch to the speaker's dialect". |
| It stops too early | Turn off "Stop by itself when the speaker is quiet", or run **Voice level setup** in a quiet room. |
| It never stops by itself | Background noise may be too loud. Tap the button, then run **Voice level setup**. |
| A call doesn't find the person | Link the family word to a contact in Settings, and allow Contacts for the app in iPhone Settings. |
| A reminder makes no sound | Allow notifications for the app and check Focus or silent mode. |

## Not tested yet

- A real tap on the Lock Screen Stop button. The code behind it passes its check on the iPhone.
- The wake word with the phone locked, and the Action Button.
- Any iPhone other than the 17 Pro Max, and any Android phone.
- People over 60 using the app.
