# Results

Numbers from 14–16 December 2026; this page was corrected on 22 December (the frozen `entry-v1` copy is unchanged). Accuracy ran on the M1 Mac with the same models and decoding as the app; speed ran on the owner's **iPhone 17 Pro Max (iOS 27.2.1)**. Lower is better. Sources: [challenge card](../../engine/evals/asr/results/2026-12-14-challenge.md), [Sorani fine-tune](../../engine/evals/asr/results/2026-12-14-sorani-finetune.md), [Hawrami errors](../../engine/evals/asr/results/2026-12-14-hawrami-errors.md), [older voices](../../engine/evals/asr/results/2026-12-14-older-voices.md) and [iPhone latency](../../engine/evals/asr/results/2026-12-14-latency-iphone.md).

**Nobody has measured real spoken commands.** Every number here comes from recorded sentences or stories, not from people asking the app for something.

## Accuracy (character error rate, CER)

| Variety | Model in the app | Test set | CER |
|---|---|---|---:|
| Sorani, live, **160 ms** (the one in the app) | Amin-khattab Zipformer2, fine-tuned on FLEURS ckb train, INT8 | FLEURS ckb test, all 922 clips | **12.69%** |
| Sorani, live, 320 ms (not in the app) | The original model, INT8 | same | **12.22%** (12.03% after our fine-tune) |
| Kurmanji, read sentences | Whisper Small Kurmanji, Q5_1 | FLEURS-Kobani test, 100 clips, 20 speakers | **13.2%** |
| Kurmanji, unseen speaker | same | WOWA Muş folk tale, 207 utterances, 1 speaker (CC BY 4.0) | **22.8%** |
| Kurmanji, 30 new speakers | same | WOWA Ankara, natural speech, 33.9 minutes (CC BY 4.0) | **23.9%** |
| Southern Kurdish | Whisper Small ME, Q5_1 | DOLMA Laki test, 60 clips, **effectively 2 speakers** | **13.7%** |
| Hawrami | Whisper Base Hawrami | hawrami_speech test, 100 clips, 17 speakers | **19.1%** |
| Hawrami, older speakers | same | Hewramî corpus, 20 short clips, 4 speakers, three of them aged about 75–85 | **37%** |

- **Hardest: natural Kurmanji.** On 30 new speakers telling stories it makes 23.9% character errors, against 13.2% on read sentences ([details](../../engine/evals/asr/results/2026-12-15-kurmanji-ankara.md)). Fine-tuning on 24 hours of Common Voice made it worse (26.1%), so the app keeps the earlier model ([details](../../engine/evals/asr/results/2026-12-16-kurmanji-finetune.md)).
- **Hawrami's scoring rule:** Hawrami vowels are spelled in several ways, so this row uses its own rule ([`normalise.py`](../../engine/evals/asr/hawrami/normalise.py), level B): spellings of the same vowel count as equal. With the rule used for the other dialects the score is 23.1%. A wider search (beam 5) gives 18.4%, but the app doesn't use it.
- **Older speakers:** 37% on the older clips, against about 18% on 20 clips of younger speakers (17.9% when first scored, 17.4% with today's scorer). Both count Hawrami spelling variants as equal. The older clips are village recordings and the younger ones clean reading, so age isn't the only difference. No native speaker checked our transcripts.
- **Sorani 160 ms against 320 ms** (same scorer, 922 clips): the app's model makes 12.69% character and 40.91% word errors. The original 320 ms model makes 12.22% and 40.46%, so we gave up a little accuracy for a faster first word. Our fine-tuned 320 ms model makes 12.03% and 38.35%. An older page may say 12.50% and 12.31% for the two 320 ms models: that was before the scorer treated Arabic ك/ي as Kurdish ک/ی. A 2.2-hour fine-tune at 160 ms on Kaggle (15 Dec) brought no gain.
- **Sorani fine-tune:** a small but real gain on 922 clips that were never used to pick models. FLEURS gives no speaker IDs, so the training and test speakers may overlap a little.
- **Southern Kurdish:** effectively 2 speakers (58 of 60 clips), and they speak Laki, one branch of Southern Kurdish. They are not in the Southern training data, but the model does not publish all its sources. On 4 speakers it did train on, it scores 13.0%.
- **None of these sets is fully independent.** The Kurmanji model does not publish its training data, and FLEURS-Kobani uses many of the same speakers for training and test.

## Speed on the iPhone (live Sorani)

20 FLEURS test clips played into the app at real-time pace, 2 threads, one run for 320 ms, two for 160 ms. Sources: [320 ms](../../engine/evals/asr/results/2026-12-14-latency-iphone.md), [160 ms](../../engine/evals/asr/results/2026-12-14-first-word.md).

| Measure | 320 ms model | 160 ms model | Target |
|---|---:|---:|---|
| First word on screen after speech starts (median) | **569 ms** ❌ | **394 ms** ❌ (p95 1851 ms; 333 ms on clips with a quiet start) | ≤ 300 ms |
| Final text after the audio ends (median) | **38 ms** ✅ | **53 ms** ✅ | ≤ 800 ms |
| Processing speed (real-time factor) | **0.11** ✅ | **0.19** ✅ | ≤ 0.3 |
| Peak memory | 177 MB | 180 MB | — |

- **The first word is still slow.** 160 ms chunks cut the median from 569 to 439 ms, and a decoder fix (14 Dec night) to 394 ms (333 ms when the clip starts quiet; CER on 922 clips 12.86 → 12.69%). The model itself needs about 300 ms (encoder right context + one chunk), so ≤300 ms needs retraining with a delay penalty. 4 of 20 clips met all the targets. The worst clip took 2091 ms; the slowest clips open with noise before the speaker starts, which inflates their times.
- In real use the app waits for **3 seconds of quiet** before finishing, because older speakers pause. That was the owner's choice.
- **Southern Kurdish misses the target:** its final text takes 1,125 ms (median, 73 clips), against 800 ms. Kurmanji takes 786 ms (20 clips). Hawrami has not been timed on the phone.

## Features tested

- **Design:** a deep teal and gold interface, built for older eyes: large type, extra line spacing for Kurdish in Arabic script, and every text and icon colour pair checked against WCAG AA contrast (74 checks).
- **Kurdish-only output:** the app never shows other languages' letters. The Automatic mode's model (Meta OmniASR) is multilingual and once wrote Cyrillic on unclear speech, so its 177 Cyrillic tokens and every other script are blocked while decoding, and every path is checked again before text is shown. iPhone: 20 clips, 0 non-Kurdish characters. Latin letters are allowed because Kurmanji uses them, and since 22 December they are blocked too when Sorani, Southern or Hawrami is chosen (Mac tests only; in `entry-v1` this model can still mix them into Sorani text).

- **Owner's voice test on the iPhone, 14 Dec: 5 of 5 passed.** Family setup, tap-to-call with confirmation, a spoken call confirmed by voice, a spoken reminder confirmed with «بەڵێ» (it fired), and the spoken time and torch.
- **Reminders:** 127 Kurdish checks pass on the Mac (Sorani, Kurmanji, Badini): times, days, repeats, "for 7 days", duplicates, listing and cancelling. On the phone, typed sentences produced a real notification.
- **Calling:** 130 Kurdish checks pass on the Mac (family words, nicknames, yes/no, emergency number).
- **Wake word «برادەر» (Mac):** 6 of 6 wake sentences woke, 0 of 4 non-wake sentences did, and there were 0 false wakes in 20 FLEURS clips. The test used a synthetic voice.

## What doesn't work yet

- **Live text is Sorani only.** Other varieties show text after you stop. No public streaming model exists for them, and we didn't train one. Live text became the default for Sorani on 22 December; it passed a first phone run the same day. In `entry-v1` it must be chosen in Settings.
- **The first word is slow:** 394 ms median (was 439) on the iPhone with the 160 ms model (569 ms with 320 ms), against a 300 ms target. The live microphone path hasn't been timed with a person speaking, only with played-in clips.
- **The live Sorani model has no licence** from its developer (see [LICENSES.md](LICENSES.md)).
- **Automatic dialect detection is experimental.** Badini comes out in Latin letters, because it shares the Kurmanji model.
- **The wake word with the phone locked and the Action Button** haven't been tested on the phone.
- **No spoken replies in this entry:** the Kurdish voices we found are non-commercial, so they're left out. Replies are shown as text.
- **No open-ended answers:** the answer model was removed (owner's choice). Quick answers only: time, date, prayer times, battery, simple sums, torch and screen brightness.
- **Older voices get about twice the errors** (37%, above). Nobody over 60 has tried the app for us.
- **Real spoken commands are not measured.** We don't know how often the right command runs when people speak. In a test of today's app with written sentences (22 December, not `entry-v1`), it ran first time for 32% of everyday wordings, 15–39% by dialect ([details](../../.scratch/voice-commands/benchmark/results.md#now-214-commands-new-wordings-and-the-help-fix)).
- **The Help, call and reminder bugs** found on 22 December are fixed in the iPhone code and pass the Mac tests, but only refusing a call has been checked on an iPhone. One gap is left: a cry for help in the same sentence as "remind me" only sets a reminder. The bugs are still in `entry-v1`: [audit](../audit-2026-12-22.md#fix-status).
- **Kurmanji, Badini, Southern and Hawrami interface text and replies** haven't been checked by native speakers.
- **Two kinds of reminder can't be set by voice alone:** "three times a day" without saying the times, and "every two days". The app doesn't guess: it opens the editor. iOS allows at most 64 waiting notifications; the app says so when there is no room.
