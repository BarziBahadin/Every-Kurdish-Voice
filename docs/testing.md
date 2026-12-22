# Testing and troubleshooting

## Test a change

Run everything from the repository root. App and speed tests run on a real iPhone, never on a simulator, and use Kurdish speech only.

Run every Mac test at once. It needs only Xcode: no phone, models or audio. It takes several minutes. `.github/mac-tests.sh 1/3` runs only the first of three parts.

```bash
.github/mac-tests.sh
```

GitHub is set up to run the same script on every push to `main` and every pull request, with the scoring and Android logic tests ([ci.yml](../.github/workflows/ci.yml)). 

- **It is free.** Standard runners cost nothing for public repositories, and `xcode-27` is one of them ([GitHub's list](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)). It has macOS 27 and Xcode 27 ([what is on it](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md)).
- **It doesn't build the whole app,** because the runtimes and models in `LocalAssets` aren't in Git. Build the app on the Mac before a push.
- **Android fails on purpose** when the iPhone's command code has changed and Android hasn't followed: `IosParityTest`. Port the change, then refresh the export ([how](../android/README.md#voice-commands-stay-the-same-as-on-ios)). It passes now.
- **One known gap is printed, not counted as a failure:** a cry for help beside "remind me" only sets a reminder.

Or run one:

| Check | Command |
|---|---|
| Reminders, and whether they reach the person | `.scratch/reminders/run-tests.sh` |
| History | `.scratch/history/run-tests.sh` |
| Language choice | `.scratch/language/run-tests.sh` |
| Kurdish letters only | `.scratch/kurdish-only/run-tests.sh` |
| Live model files | `.scratch/live-model/run-tests.sh` |
| Voice commands: what each does | `.scratch/voice-commands/actions/run-tests.sh` |
| Voice commands: the word lists | `.scratch/voice-commands/catalog/run-tests.sh` |
| Voice commands: misheard letters | `.scratch/voice-commands/matcher/run-tests.sh` |
| What the iPhone really heard: commands, reminders, timers, misheard numbers | `.scratch/voice-commands/real/run-tests.sh` |
| How often people's own words reach the right command (a [benchmark](../.scratch/voice-commands/benchmark/README.md), not pass or fail) | `python3 .scratch/voice-commands/benchmark/bench.py` |
| Which code gets which sentence | `.scratch/voice-commands/routing/run-tests.sh` |
| How numbers and times are read aloud | `.scratch/tts/tests/run.sh` |
| Pictures of the main screens, to look at | `.scratch/ui-v2/render-screens.sh` |
| Pictures of Settings, family, reminders, History and the other screens, to look at | `.scratch/ui-v3/render-other-screens.sh` |
| Dialect detection on saved model outputs | The command is at the top of `.scratch/dialect/tests/main.swift` |
| Timing maths | `zsh engine/evals/asr/latency/run-tests.sh` |
| Silence detection | `zsh engine/evals/asr/vad/run-tests.sh` |
| Freezing a version | `zsh engine/tools/freeze-entry.test.sh` |
| Calls, quick answers, wake word, dialect question, text direction, routing, family photos, design | The command is at the top of `main.swift` in `.scratch/`: `calling`, `assistant/tests`, `wake-word`, `dialect/wiring`, `rtl`, `simple-ui/routing`, `ui-polish`, `ui-v2/check` |
| Scoring | `cd engine/evals/asr && python3 -m unittest test_score test_challenge` |
| Noise maker for the noise test (needs numpy) | `cd engine/evals/asr/robustness && python3 -m unittest test_degrade` |
| Mac studio | `node --test --test-concurrency=1 web/*.test.mjs`, with its server running |
| Android logic | `cd android && ./gradlew :core:test` |
| Entry build has no voice or GPL code (needs `LocalAssets`) | `zsh .scratch/entry-build/check.sh` |
| Lock Screen Stop button (needs the iPhone) | `zsh .scratch/simple-ui/stop-check.sh <build folder>` |

## Check on the iPhone

A first run on 22 December 2026, before the new design (Debug build, iPhone 17 Pro Max, iOS 27.2.1, one run each) passed:

| Test | Result |
|---|---|
| `--live-replay`, 3 public Sorani clips | Passed, 0.19–0.20× real time, no lost audio, 193 MB peak |
| `--command-test` | 100 of 100 commands matched, slowest 0.19 s |
| `--stop-check` | The microphone is off after Stop, also while the model loads |

Later that day a person checked the new design on the same phone (Release build `d2ea066`): a timer, both size sliders, and refusing a call.

The three tests above check the app from the inside, not with a person speaking. Replies were silent, because this build has no spoken voice. Still to check:

- [ ] **Fresh start:** close the app fully, open it and speak Sorani. Words appear while you speak.
- [ ] **The new design:** every main screen in light, dark and the largest text. Help is always at the top, and the big button stays in its place.
- [ ] **Reminders reach the person:** the [five steps](../.scratch/reminders/delivery.md#phone-test), such as a reminder that rings while «برادەر» listens.
- [ ] **A misheard hour:** say «سەعات دوازدە بیرم بخەرەوە…» a few times. The app reads back 12, or asks.
- [ ] **Peak memory** with Sorani, then after changing dialect and with Automatic mode.
- [ ] **«برادەر» with a TV on:** the app answers, and the TV doesn't answer its questions.
- [ ] **A phone call during a spoken reply:** the app stops, then listens again after the call.
- [ ] **Correct the text:** say something the app mishears, tap Edit, fix it and tap «باشە، بیکە». The app does it or asks, on screen and by voice. Try a call, a reminder without a time (its editor must open) and plain dictation with «ئەمە ڕاستە», also at the largest text size and with VoiceOver.
- [ ] **Bluetooth:** connect and disconnect a headset while the app listens.
- [ ] **Locked phone:** the Action Button, the Stop button, what the app [refuses](user-guide.md#on-a-locked-phone), and a call that waits for unlocking. **Use a normal number for the call test, never 112.**
- [ ] **Delete all my data:** no reminder, timer or wake-up alarm rings afterwards.
- [ ] **Battery** before and after an hour of waiting for «برادەر».

Never test Help with 112. Set an emergency contact who knows about the test, and answer «نەخێر» when you only test the question.

## Check on an Android phone

About 15 minutes. Use a debug build with the speech library inside ([android/README.md](../android/README.md)), the interface in Sorani, and no finger on the glass while a script runs: a real finger cancels a sent tap.

**On a borrowed phone:** switch off «برادەر» listening before you start, before you wait and at the end. Uninstall the app before the phone goes back. Never leave background listening on in a phone that isn't ours. `start` closes the app by force, which also stops its reminders, so don't run it on a phone someone relies on.

```bash
cd android
adb=~/.local/android-sdk/platform-tools/adb
$adb install -r app/build/outputs/apk/debug/app-debug.apk   # models: see android/README.md
tools/phone-check.sh start
tools/phone-check.sh taps          # with Home open
OUT=~/Desktop tools/phone-check.sh shot home-1.0
```

- [ ] **Start times** (`start`): the first screen, the load of the speech model, and the time until it is ready, three times each. Say whether it is a debug or a release build.
- [ ] **Speak during the load:** a person who agrees taps «قسە بکە» at once after a cold start and speaks. The first words must be in the text, even though it appears late.
- [ ] **Ignored tap** (`taps`): 10 of 10 say "opened". Then once more with a reminder waiting, so that its card shows on Home.
- [ ] **Sizes:** set both sliders by hand, then take pictures of Home, a question, Settings and History:

| Buttons | Text | Must be true |
|---|---|---|
| Very small (0.7) | −2 | Buttons clearly smaller; Help and the family names not smaller |
| Normal (1) | 0 | As designed |
| Largest (1.5) | +6 | Help and Speak fully visible, the rest scrolls, no word cut |
| Very small (0.7) | +6 | Words still fit their buttons |
| Largest (1.5) | −2 | Nothing overlaps |

- [ ] **Text slider:** after letting go, Settings is still open and the slider is where the finger was.
- [ ] **TalkBack:** each slider says its name and value; one swipe is one step.
- [ ] **Last:** «برادەر» off, and on a borrowed phone `$adb uninstall org.everykurdishvoice.app`.

**Measured so far** on an Android 10 phone (arm64, 6 GB), debug build, 22 December 2026, with a 6.8 s public Sorani clip, while the phone was also busy with other things:

| Threads | Loading the model | Writing down the clip |
|---|---|---|
| 2 (3 runs) | 11.6, 12.4 and 16.3 s | 3.4 s |
| 4 (3 runs) | 11.6, 12.0 and 12.5 s | 3.9–4.3 s |

So it stays at 2.

## Reproduce a published score

```bash
cd engine && python3 evals/asr/score.py evals/asr/results/kurmanji-ankara-2026-12-15/outputs.json --check 23.90% 61.50%
```

Running a model on audio again needs public recordings that were deleted from the Mac on 17 December 2026. Scoring saved transcripts still works.

How to measure accuracy and speed: [evaluation guide](../engine/evals/asr/README.md).

## Fix a problem

| Problem | Try this |
|---|---|
| The app says a speech model is missing | Copy everything **inside** the downloaded `Documents` folder into the app's folder, not the folder itself. Then reopen the app. |
| A model won't load | Check the download: run `shasum -a 256 -c CHECKSUMS.txt` in the downloaded folder. |
| Xcode can't find a framework or a model | `LocalAssets` must be at `ios/EveryKurdishVoice/LocalAssets`. |
| Xcode reports a signing error | Choose your own team and [change the bundle ID](../ios/README.md#sign-it-with-your-own-team). |
| No words appear while speaking | Live text is Sorani only. Check that Sorani is chosen in Settings and that the `streaming` folder was copied to the phone; without it the app writes after Stop. Other dialects always show text after Stop. |
| The text is in the wrong dialect | Choose the dialect in Settings and turn off "Switch to the speaker's dialect". |
| It stops too early | Turn off "Stop by itself when the speaker is quiet", or run **Voice level setup** in a quiet room. |
| It never stops by itself | Background noise may be too loud. Tap the button, then run **Voice level setup**. |
| A call doesn't find the person | Link the family word to a contact in Settings, and allow Contacts for the app in iPhone Settings. |
| A reminder makes no sound | Open the app: it says if notifications, banners or sound are off, and **Open Settings** goes there. It can't see silent mode or Focus, so check those yourself. |
| The app stops opening after a week | A free Apple account signs it for 7 days. Install a fresh build over it. Don't delete the app: that deletes the reminders. |
| The app doesn't understand a request | Use a sentence from **What can I say?**. The app knows those well, but only 15–39% of other wordings ([results](../.scratch/voice-commands/benchmark/results.md)). Or tap **Edit**, fix the text and tap **OK, do it**. |

## Not tested yet

- A real tap on the Lock Screen Stop button. The code behind it passes its check on the iPhone.
- Every open box in [Check on the iPhone](#check-on-the-iphone).
- Any iPhone other than the 17 Pro Max, and a full check on an Android phone: [what is left](#check-on-an-android-phone).
- People over 60 using the app.
- Real spoken commands: how often the right one runs. With written everyday wordings it is only 15–39% ([results](../.scratch/voice-commands/benchmark/results.md)).
