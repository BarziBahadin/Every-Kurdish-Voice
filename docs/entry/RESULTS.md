# Results

All numbers come from the owner's **iPhone 17 Pro Max (iOS 27.2.1)** unless marked "Mac", measured on 13–14 December 2026. Sources: [engine/evals/asr/results/2026-12-14-baseline.md](../../engine/evals/asr/results/2026-12-14-baseline.md), [.scratch/live-sorani/README.md](../../.scratch/live-sorani/README.md) and [docs/regional-benchmark.md](../regional-benchmark.md). Lower error is better.

**Read with care:** none of these test sets is independent. The Sorani clips were also used to choose the model, the Southern Kurdish speakers are in that model's training data, and the sets are small.

## Accuracy

| Variety | Model on the phone | Clips | Character error | Word error | Time per clip |
|---|---|---:|---:|---:|---:|
| Sorani, after Stop | Meta OmniASR CTC 300M, FP16 | 20 FLEURS | 8.51% | 47.20% | 2.1 s median |
| Sorani, live | Amin-khattab Zipformer2, INT8 (Mac score) | 20 FLEURS (same clips) | 10.65% | 36.98% | live, 0.12× real time |
| Kurmanji (Kobani) | Whisper Small, Q5_1 | 20 | 18.89% | 54.48% | 0.9 s median |
| Badini | same Kurmanji model | 13 | 0.73% | 4.40% | 1.0 s |
| Bakur | same Kurmanji model | 20 | 0.56% | 1.96% | 0.9 s |
| Southern Kurdish | Whisper Small ME, Q5_1 | 73 | 14.07% | 43.70% | 1.1 s median |
| Hawrami | Whisper Base (Mac only) | 10 | 6.30% | 37.68% | — |

- **The two Sorani models win on different measures:** live gets fewer whole words wrong (37% vs 47%), and the after-Stop model gets fewer characters wrong (8.5% vs 10.7%).
- **Badini and Bakur look too good:** these are Common Voice sentences, and the Kurmanji model may have been trained on Common Voice. Treat them as a sanity check, not a forecast.
- **Weakest variety:** Kurmanji (Kobani), 18.89% character error.

## Live Sorani speed (iPhone)

Three FLEURS clips (6.8 s, 10.2 s and 16.0 s) were played into the app at real-time pace. Two runs gave identical text.

| Measure | Result | Target |
|---|---|---|
| Final text after the audio ends | 42–47 ms | ≤ 800 ms |
| Processing speed | 0.117–0.120× real time | ≤ 0.3× |
| Peak memory | 225–227 MB | — |
| Live text vs whole-file decoding | identical; no gaps, repeats or drops in 76 updates | — |

In real use the app waits for **3 seconds of quiet** before finishing, because older speakers pause, so final text lands about 3 s after the last word. That trade was the owner's choice.

## Features tested

- **Owner's voice test on the iPhone, 14 Dec: 5 of 5 passed.** Family setup, tap-to-call with confirmation, a spoken call confirmed by voice, a spoken reminder confirmed with «بەڵێ» (it fired), and the spoken time and torch.
- **Reminders:** 127 Kurdish checks pass on the Mac (Sorani, Kurmanji, Badini): times, days, repeats, "for 7 days", duplicates, listing and cancelling. On the phone, typed sentences produced a real notification.
- **Calling:** 130 Kurdish checks pass on the Mac (family words, nicknames, yes/no, emergency number).
- **Wake word «برادەر» (Mac):** 6 of 6 wake sentences woke, 0 of 4 non-wake sentences did, and there were 0 false wakes in 20 FLEURS clips. The test used a synthetic voice.

## What doesn't work yet

- **Live text is Sorani only.** Other varieties show text after you stop. No public streaming model exists for them, and we didn't train one.
- **First-word latency isn't measured** against a reference, and the live microphone path hasn't been timed with a person speaking.
- **The live Sorani model has no licence** from its developer (see [LICENSES.md](LICENSES.md)).
- **Automatic dialect detection is experimental.** Badini comes out in Latin letters, because it shares the Kurmanji model.
- **The wake word with the phone locked and the Action Button** haven't been tested on the phone.
- **No spoken replies in this entry:** the Kurdish voices we found are non-commercial, so they're left out. Replies are shown as text.
- **No open-ended answers:** the answer model was removed (owner's choice). Quick answers only: time, date, prayer times, battery, simple sums, torch and screen brightness.
- **Older voices aren't measured yet.** Public recordings of speakers over 60 (Hawrami) are downloaded but not scored, and their transcripts use linguists' spelling.
- **Kurmanji, Badini, Southern and Hawrami interface text and replies** haven't been checked by native speakers.
- **Reminders don't handle** "three times a day" or "every two days", and iOS allows at most 64 waiting notifications.
