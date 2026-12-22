# Every Kurdish Voice · Work Breakdown Structure (WBS)

Updated 22 Dec 2026, following PMI/PMBOK practice. This is the list of work done and left. What to do next is in the [roadmap](roadmap.md); when the two differ, the roadmap wins.
Status: ✅ done · 🟡 in progress · ⬜ to do · 🔴 blocked · 👤 needs the owner · 🗑️ removed
By milestone: see "WBS by milestone" below.
Owner codes: **O** = owner (Barzy) · **PM** = manager agent · **LT** = live-text lead · **AB** = app builder · **UI** = UI agent · **DS** = data agent (calling) · **QA** = scoring agent (spoken-replies) · **AN** = Android agent

## Project charter (one paragraph)

**Goal:** an offline iPhone app (Android later) that shows Kurdish speech as live text for older speakers of all 4 varieties (Sorani, Kurmanji, Southern, Hawrami), plus simple voice help.
**Success criteria (challenge):**
- first word ≤ 300 ms;
- final text ≤ 800 ms;
- RTF ≤ 0.3;
- 0 internet;
- allowed licences only (not met: the live Sorani model has no licence);
- low CER on the weakest variety.

**Constraints:** no money; free Kaggle only; an M1 Mac with 8 GB; the owner's iPhone only; tests use Kurdish audio only.

## Milestones

| ID | Milestone | Status |
| --- | --- | --- |
| M6 | Finish the app: fix everything in the [audit](audit-2026-12-22.md) that code can fix | 🟡 **current focus** |
| M0 | App works on the iPhone (owner 5/5 test) | ✅ |
| M2 | Fast Sorani model live on the iPhone (≤ 300 ms) | 🟡 paused: works at 394 ms, on another developer's unlicensed base model |
| M3 | All 4 varieties live, with a score for each | 🟡 only Sorani is live. Scores: Sorani 12.7%, Kurmanji 23.9% (30 new speakers), Southern 13.7% (effectively 2 speakers), Hawrami 19.1% (37% for older speakers) |
| M4 | Assistant final rehearsal passes | 🟡 |
| M5 | Android on a real phone | 🟡 first short trial on an Android 10 phone passed (22 Dec): screens open, live Sorani works. The newest calls, Help and reminder rules and a full phone check are open |

## WBS

### 1.0 Project management
- 1.1 Plan and roadmap: ✅ PM
- 1.2 Decisions log (`brain/decisions.md`): 🟡 PM, ongoing
- 1.3 Agent coordination and daily updates: 🟡 PM, ongoing
- 1.4 Risk register (see below): 🟡 PM
- 1.5 Push to GitHub: 👤 **O**, when the owner says done

### 2.0 Competition entry · 🗑️ removed by the owner (14 Dec). Finished parts are kept: judge docs, the Entry build without GPL, the licence disclaimer and the freeze script.

### 3.0 Live speech engine, core (→ M2 now, then M3)
- 3.1 Today's models
  - 3.1.1 Live Sorani (Amin-khattab, 320 ms), CER 12.22% with today's scorer: ✅ The live model is the default for Sorani since 22 Dec (8.2)
  - 3.1.2 Whisper for Kurmanji, Southern and Hawrami (after speech ends): ✅
  - 3.1.3 No made-up text in silence: ✅
  - 3.1.4 Kaggle fine-tune run 1: ✅ LT, 12.03% CER (was 12.22%), today's scorer; replaced on the phone by the 160 ms version
- 3.2 Our own fast model (160 ms)
  - 3.2.1 Plan and data list: ✅ LT, DS
  - 3.2.2 Downloads approved (no Common Voice): ✅ O
  - 3.2.3 Mac smoke test: ✅ LT
  - 3.2.4 ~~Train the 20M desh2608 160 ms model on Kaggle (`ekv-live160`)~~: 🗑️ cancelled by the owner (14 Dec); a better approach is being chosen
  - 3.2.5 Convert to INT8 ONNX: ✅ LT, the fine-tuned Sorani model re-exported at 160 ms: 12.69% CER, 40.91% WER on 922 FLEURS clips with the app's decoder (12.86% / 40.38% plain greedy; 320 ms: 12.03% / 38.35%)
  - 3.2.6 Put it in the app: ✅ AB, `model.json` drop-in plus a partial every chunk
  - 3.2.6b Non-model delay cut: ✅ AB, model warm at launch, 10 ms mic buffer. The late first word comes from the model itself (up to 2 s of empty output)
  - 3.2.7 iPhone speed test: ✅ AB, first word 439 → 394 ms median ❌, final 53 ms ✅, RTF 0.19 ✅, 180 MB
  - 3.2.8 Fine-tune at 160 ms (`ekv-sorani-160`): ✅ LT, finished 15 Dec, no gain; model unchanged. Retraining with a delay penalty: ⬜
- 3.3 All 4 varieties
  - 3.3.1 Add Kurmanji, Southern and Hawrami data: ⬜ LT
  - 3.3.2 Extra datasets: 👤 **O**. KOSAR (about 300 h, owner: HF terms plus HF_TOKEN in Kaggle), Zainab (29 h, owner: download and upload), #12 email the authors. The notebook is ready, with both off
  - 3.3.3 More Southern audio: ✅ DS searched; no more open audio (7.8 h). Only route: #12 email the authors (👤)
  - 3.3.4 Dialect detection in the app: ✅ DS (iPhone check pending)
  - 3.3.5 Hawrami error analysis: ✅ DS, 24.8% → 19.1% CER with its own spelling rule (18.4% with beam 5, which the app doesn't use). The rest needs Hawrami training
- 3.4 Measurement
  - 3.4.1 Challenge score sheet: ✅ QA. CER on 100 clips each: Sorani 10.35, Kurmanji 13.23, Southern 13.03, Hawrami 23.11 (weakest; 19.1 with its own spelling rule)
  - 3.4.2 Speed bench on Mac and iPhone: ✅ AB
  - 3.4.3 Older-voice test (37% vs 18%): ✅ QA
  - 3.4.4 Unseen-speaker sets: 🟡 QA. Southern 13.7% (effectively 2 speakers); Kurmanji 23.9% on 30 WOWA Ankara speakers and 22.8% on 1 Muş narrator (spontaneous, Mac), so Kurmanji is the weakest on new speakers

### 4.0 iPhone app
- 4.1 Core screens, right-to-left, Kurdish wording: ✅
- 4.2 Russian text bug: ✅ AB, CTC mask plus a Kurdish-only check on every path (iOS and Android); 20 clips, 0 non-Kurdish characters on the iPhone
- 4.3 New design
  - 4.3.1 Styles (A, v3, v4, v5): ✅ UI
  - 4.3.2 Owner pick: ✅ **v5 deep teal + gold**
  - 4.3.3 Build, review, install: ✅ UI → AB (74 Mac checks, WCAG AA); on the phone
  - 4.3.4 Install the latest version: ✅ Release build `d2ea066`, 22 Dec
  - 4.3.5 Calmer look with one fixed main button (owner pick, 22 Dec): ✅ UI, iPhone code; phone check in 8.9
- 4.4 Action Button with the phone locked
  - 4.4.1 Fix (shortcut registration, setup guide): ✅
  - 4.4.2 Owner test: 👤 **O**
- 4.5 History, family, emergency tile, WhatsApp switch: ✅

### 5.0 Assistant (→ M4)
- 5.1 Reminders by voice: ✅ (owner test passed)
- 5.2 Calling with confirmation: ✅ (owner test passed)
- 5.3 Fixed answers (time, date, torch…): ✅ (owner test passed)
- 5.4 Spoken replies (Sorani and Kurmanji voices): 🟡 the library and voices are only in the `spoken-replies-b2cdef` worktree, not in `main`
- 5.6 214 voice commands on iOS, 213 on Android: ✅ built (100 on 17 Dec, 114 on 22 Dec); accuracy with real speakers not measured
- 5.7 Voice commands in people's own words: 🟡 [measured](../.scratch/voice-commands/benchmark/results.md) on 22 Dec with written sentences: 15–39% right (32% overall, up from 14% that morning), against 94–99% for the app's own sentences
- 5.5 Final 12-step rehearsal with a second tester: 👤 **O**

### 6.0 Android
- 6.1 Native Kotlin code, Design A, Kurdish-only check: ✅ AN. 576 logic tests: 574 pass, 1 is skipped, 1 fails on purpose until 8.8 is done
- 6.2 Update to the teal design: ✅ AN (teal + gold orb, user profile; APK builds). The new design, sliders and new icon followed on 22 Dec
- 6.3 Test on a real Android phone: 🟡 first short trial done (22 Dec); the [15-minute list](testing.md#check-on-an-android-phone) needs a phone again

### 8.0 Finish the app (→ M6)
Briefs and rules: [spec](../.scratch/finish-app/spec.md). ✅ here means the iPhone code is done, its Mac tests pass and the app builds. On 22 December live words, the first 100 commands and Stop passed on the phone in an earlier build, and a person checked a timer, both sliders and refusing a call in the newest one. The rest of the phone check is 8.9.
- 8.1 [Safe Help and calls](../.scratch/finish-app/issues/01-safe-help-and-calls.md): ✅
- 8.2 [Right speech model](../.scratch/finish-app/issues/02-right-speech-model.md), live text by default for Sorani: ✅
- 8.3 [Reminders](../.scratch/finish-app/issues/03-reminders.md): ✅
- 8.4 [Documents and CI](../.scratch/finish-app/issues/04-documents-and-ci.md): ✅
- 8.5 [Easier to use](../.scratch/finish-app/issues/05-easier-to-use.md): ✅
- 8.6 [«برادەر»](../.scratch/finish-app/issues/06-wake-word.md): ✅
- 8.7 [Privacy and storage](../.scratch/finish-app/issues/07-privacy-and-storage.md): ✅
- 8.8 [Android](../.scratch/finish-app/issues/08-android.md): 🟡 all but the newest calls, Help and reminder rules
- 8.10 [Reminder delivery](../.scratch/reminders/delivery.md): warn when the phone would hide, mute or delay a reminder, sound while «برادەر» listens, show the tapped one: ✅
- 8.11 Act on text the person corrects or confirms: ✅
- 8.12 Misheard clock times and numbers: ✅ nearest number, or the app asks
- 8.13 Seven fixes from the review of 8.10 to 8.12 and the new look: ✅
- 8.14 Sliders for text and button size, new icon, family reset, Search Google after a tap: ✅ sliders checked on the iPhone
- 8.15 "Did you mean?" and four small command faults: 🟡 written, not tested, not in `main`
- 8.9 Measure on the phone ([list](testing.md#check-on-the-iphone)): 30 real commands, wake-word battery, peak memory, a locked call to a normal number: 👤 **O**

### 7.0 Closing
- 7.1 Set iPhone Auto-Lock back: 👤 **O**
- 7.2 Move the training scripts into `engine/`: ✅ LT (engine/training/)
- 7.3 Lessons learned in `brain/`: ⬜ PM

## WBS by milestone

The same work packages, grouped under the milestone each one delivers. IDs match the WBS above.

---

### M0 · App works on the iPhone ✅

| ID | Work package | Owner | Status |
| --- | --- | --- | --- |
| 3.1.1 | Live Sorani model (Amin-khattab, 12.22% CER) | LT | ✅ |
| 3.1.2 | Whisper for Kurmanji, Southern and Hawrami | LT | ✅ |
| 3.1.3 | No made-up text in silence | LT | ✅ |
| 4.1 | Core screens, RTL, Kurdish wording | UI | ✅ |
| 4.2 | Russian bug fixed (Kurdish-only check on every path) | AB | ✅ |
| 4.3 | Teal + gold design built and installed | UI, AB | ✅ |
| 4.5 | History, family, emergency tile, WhatsApp switch | AB | ✅ |
| 4.6 | User profile (gender → wife/husband), first-run + Settings | AB | ✅ |
| 4.7 | App icon F3 "Three waves" (owner pick; replaced on 22 Dec, 8.14) | UI | ✅ |
| — | Owner phone test 5/5 | O | ✅ |

**Exit:** owner test passed. **Done.**

---

### M2 · Fast Sorani model live on the iPhone 🟡 (paused)

**Exit criteria:** first word ≤ 300 ms (median), final ≤ 800 ms, RTF ≤ 0.3 on the owner's iPhone; Sorani CER no worse than the original model (12.22%; now 12.69%); Apache/CC licence.

| ID | Work package | Owner | Status | Needs |
| --- | --- | --- | --- | --- |
| 3.1.4 | Fine-tune the 320 ms model (12.03% CER) | LT | ✅ | — |
| 3.2.1 | Plan and data list ([core model](archive/core-model.md)) | LT, DS | ✅ | — |
| 3.2.2 | Downloads 1–7 approved | O | ✅ | — |
| 3.2.3 | Mac smoke test (train → ONNX → INT8) | LT | ✅ | — |
| 3.2.4 | Side experiment: 20M 160 ms Zipformer (`ekv-live160`): failed, loss NaN from epoch 1, CER 100% after 11 epochs | LT | 🔴 | not on the critical path |
| 3.2.5 | Fine-tuned model at 160 ms, INT8, scored on 922 clips: 12.69% CER, 40.91% WER with the app's decoder (320 ms: 12.03% / 38.35%) | LT, QA | ✅ | — |
| 3.2.6 | App ready: `model.json` drop-in, partial every chunk | AB | ✅ | — |
| 3.2.6b | Non-model delay cut (warm load, 10 ms mic) | AB | ✅ | phone check |
| 3.2.7 | iPhone bench, 160 ms: first word 439 → 394 ms after fix (333 ms quiet-start clips) ❌; 300 needs retraining (delay penalty), final 53 ms ✅, RTF 0.19 ✅, 180 MB | AB | 🟡 | first word misses 300 ms |
| 3.2.8 | 160 ms fine-tune on Kaggle (`ekv-sorani-160`) finished 15 Dec: no gain (dev CER 11.97% before and after epoch 1, best epoch 0). Keep the current 160 ms model | LT | ✅ | no change to the app |
| 3.3.2a | More Sorani: KOSAR (about 300 h) | O → LT | 👤 | HF terms plus HF_TOKEN in Kaggle |
| 3.3.2b | More Sorani: Zainab (29 h) | O → LT | 👤 | download and upload to Kaggle |
| 3.4.1 | Challenge score sheet | QA | ✅ | — |

**Fallback if CER is too high:** switch the base to the 66M Zipformer2 (the research note was never committed).
**Critical path:** a fine-tune with a delay penalty (free compute) → score → 3.2.7 iPhone re-bench → **M2**

---

### M3 · All 4 varieties live, with a score for each 🟡

**Exit criteria:** live text for Sorani, Kurmanji, Southern and Hawrami from one engine; a CER for each on unseen speakers; the weakest variety improved; automatic dialect detection on the phone.

| ID | Work package | Owner | Status | Needs |
| --- | --- | --- | --- | --- |
| 3.3.1 | Add Kurmanji, Southern and Hawrami data to training | LT | ⬜ | M2 recipe |
| 3.3.3 | Southern audio search (no more open data; 7.8 h) | DS | ✅ | — |
| 3.3.3b | Email the authors for Southern data (#12) | O | 👤 | owner yes |
| 3.3.4 | Dialect detection in the app | DS | ✅ | phone check |
| 3.3.5 | Hawrami error analysis (24.8 → 19.1%) | DS | ✅ | — |
| 3.3.6 | Hawrami training to cut the real error (about 17–19 points) | LT | ⬜ | 3.3.1 |
| 3.4.4 | Honest test sets for every variety (unseen speakers) | QA | 🟡 | Southern ✅ 13.7%; Kurmanji ✅ 23.9% CER on 30 WOWA Ankara speakers (13.2% on read sentences), [results](../engine/evals/asr/results/2026-12-15-kurmanji-ankara.md); Sorani, Hawrami ⬜ |
| 3.4.5 | Fold ك and invisible marks in score.py for all varieties | QA | ✅ | — |

**Critical path:** M2 → 3.3.1 → 3.3.6 → 3.4.4 → **M3**

---

### M4 · Assistant final rehearsal passes 🟡

**Exit criteria:** the 12-step rehearsal passes with a second tester, on the phone, offline.

| ID | Work package | Owner | Status | Needs |
| --- | --- | --- | --- | --- |
| 5.1 | Reminders by voice | — | ✅ | — |
| 5.2 | Calling with confirmation | — | ✅ | — |
| 5.3 | Fixed answers (time, date, torch…) | — | ✅ | — |
| 5.4 | Spoken replies | — | 🟡 | bring the library and voices into `main` |
| 5.7 | Voice commands in people's own words (15–39% right) | — | 🟡 | more wordings, a native speaker's check |
| 4.4.2 | Action Button with the phone locked: owner test | O | 👤 | — |
| 5.5 | 12-step rehearsal with a second tester | O | 👤 | a tester |
| E2 | Older voices: fewer errors on long pauses | LT | ⬜ | — |

---

### M5 · Android on a real phone 🟡

**Exit criteria:** the APK runs on an Android phone, offline, with the same results as iOS.

| ID | Work package | Owner | Status | Needs |
| --- | --- | --- | --- | --- |
| 6.1 | Native Kotlin code, 576 logic tests, Kurdish-only check | AN | ✅ | 1 test fails on purpose until 8.8 is done |
| 6.2 | Teal design, icon, user profile | AN | ✅ | — |
| 6.3 | Test on a real Android phone | AN | 🟡 first trial done | an Android phone |

## Critical path

**Now:** 5.7 everyday wordings and 8.9 measure on the phone, with 8.8 Android alongside → **M6**

**After that:** 3.2.8 delay penalty → **M2** → 3.3.1 4 varieties → **M3**


## Risk register (top 5)

| Risk | Likelihood | Impact | Response |
| --- | --- | --- | --- |
| The 160 ms model still misses 300 ms | Medium | High | Delay penalty; smaller chunks; show partial words sooner |
| Southern has too little data (7.8 h) | High | High | Transfer from Sorani; email the authors (#12); state the limits honestly |
| Too little Sorani data for 160 ms to beat 12.22% (LT: about a 10% chance) | High | High | KOSAR and Zainab (👤 owner); fall back to the 66M Zipformer2 base |
| The free Kaggle quota runs out | Medium | Medium | Short runs; checkpoints; one run at a time |
| Licence of the live Sorani model | Medium | High | Replace it with our own model (M2) |
| The Mac's memory or disk runs out | Medium | Medium | Max 2 heavy jobs; ≥ 15 GB free; clean caches |
