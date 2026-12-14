# Results

Numbers from 14 December 2026. Accuracy ran on the M1 Mac with the same models and decoding as the app; speed ran on the owner's **iPhone 17 Pro Max (iOS 27.2.1)**. Lower is better. Sources: [challenge card](../../engine/evals/asr/results/2026-12-14-challenge.md), [Sorani fine-tune](../../engine/evals/asr/results/2026-12-14-sorani-finetune.md), [Hawrami errors](../../engine/evals/asr/results/2026-12-14-hawrami-errors.md) and [iPhone latency](../../engine/evals/asr/results/2026-12-14-latency-iphone.md).

## Accuracy (character error rate, CER)

| Variety | Model in the app | Test set | CER |
|---|---|---|---:|
| Sorani, live | Amin-khattab Zipformer2, **fine-tuned** on FLEURS ckb train, INT8, 320 ms | FLEURS ckb test, all 922 clips | **12.31%** (was 12.50%) |
| **Sorani, live, 160 ms** | _our own 160 ms model: to be filled in tonight_ | _TBD_ | _TBD_ |
| Kurmanji | Whisper Small Kurmanji, Q5_1 | FLEURS-Kobani test, 100 clips, 20 speakers | **13.2%** |
| Southern Kurdish | Whisper Small ME, Q5_1 | DOLMA Laki test, 60 clips, **speakers unseen in training** | **13.7%** |
| Hawrami | Whisper Base Hawrami | hawrami_speech test, 100 clips, 17 speakers | **18.4%** |

- **Weakest variety: Hawrami.** Its 18.4% uses the documented normalisation ([`normalise.py`](../../engine/evals/asr/hawrami/normalise.py)): Arabic ك and invisible marks are folded, and the test set's sukun spelling of Hawrami vowels is matched to the model's. Without it the score is 24.8%. The 18.4% also uses beam 5; the app decodes greedily, which gives **19.1%**.
- **Sorani fine-tune:** a small but real gain on 922 clips that were never used to pick models. FLEURS gives no speaker IDs, so the training and test speakers may overlap a little.
- **Southern on unseen speakers:** 13.7%, against 13.0% on speakers the model trained on, so training overlap hardly inflated the number. The set is small (effectively 2 speakers).
- **None of these sets is fully independent,** and Kurmanji's model doesn't publish its training data.

## Speed on the iPhone (live Sorani)

20 FLEURS test clips played into the app at real-time pace, with the 320 ms model.

| Measure | Result | Target |
|---|---:|---|
| First word on screen after speech starts (median) | **569 ms** ❌ | ≤ 300 ms |
| Final text after the audio ends (median) | **38 ms** ✅ | ≤ 800 ms |
| Processing speed (real-time factor) | **0.11** ✅ | ≤ 0.3 |
| Peak memory | 177 MB | — |

- **The first word is slow** because the model reads speech in 320 ms chunks and often returns nothing for the first chunks. Our own 160 ms model is the fix (row above, to be filled in tonight).
- In real use the app waits for **3 seconds of quiet** before finishing, because older speakers pause. That was the owner's choice.

## Features tested

- **Design:** a deep teal and gold interface, built for older eyes: large type, extra line spacing for Kurdish in Arabic script, and every text and icon colour pair checked against WCAG AA contrast (74 checks).
- **Kurdish-only output:** the app never shows other languages' letters. The Automatic mode's model (Meta OmniASR) is multilingual and once wrote Cyrillic on unclear speech, so its 177 Cyrillic tokens and every other script are blocked while decoding, and every path is checked again before text is shown. iPhone: 20 clips, 0 non-Kurdish characters.

- **Owner's voice test on the iPhone, 14 Dec: 5 of 5 passed.** Family setup, tap-to-call with confirmation, a spoken call confirmed by voice, a spoken reminder confirmed with «بەڵێ» (it fired), and the spoken time and torch.
- **Reminders:** 127 Kurdish checks pass on the Mac (Sorani, Kurmanji, Badini): times, days, repeats, "for 7 days", duplicates, listing and cancelling. On the phone, typed sentences produced a real notification.
- **Calling:** 130 Kurdish checks pass on the Mac (family words, nicknames, yes/no, emergency number).
- **Wake word «برادەر» (Mac):** 6 of 6 wake sentences woke, 0 of 4 non-wake sentences did, and there were 0 false wakes in 20 FLEURS clips. The test used a synthetic voice.

## What doesn't work yet

- **Live text is Sorani only.** Other varieties show text after you stop. No public streaming model exists for them, and we didn't train one.
- **The first word is slow:** 569 ms on the iPhone, against a 300 ms target. The live microphone path hasn't been timed with a person speaking, only with played-in clips.
- **The live Sorani model has no licence** from its developer (see [LICENSES.md](LICENSES.md)).
- **Automatic dialect detection is experimental.** Badini comes out in Latin letters, because it shares the Kurmanji model.
- **The wake word with the phone locked and the Action Button** haven't been tested on the phone.
- **No spoken replies in this entry:** the Kurdish voices we found are non-commercial, so they're left out. Replies are shown as text.
- **No open-ended answers:** the answer model was removed (owner's choice). Quick answers only: time, date, prayer times, battery, simple sums, torch and screen brightness.
- **Older voices aren't measured yet.** Public recordings of speakers over 60 (Hawrami) are downloaded but not scored, and their transcripts use linguists' spelling.
- **Kurmanji, Badini, Southern and Hawrami interface text and replies** haven't been checked by native speakers.
- **Reminders don't handle** "three times a day" or "every two days", and iOS allows at most 64 waiting notifications.
