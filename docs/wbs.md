# Every Kurdish Voice · Work Breakdown Structure (WBS)

Updated 14 Dec 2026 (evening), following PMI/PMBOK practice. This file combines `roadmap.md` (the plan) and its task list (the tasks).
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
- allowed licences only;
- low CER on the weakest variety.

**Constraints:** no money; free Kaggle only; an M1 Mac with 8 GB; the owner's iPhone only; tests use Kurdish audio only.

## Milestones

| ID | Milestone | Status |
| --- | --- | --- |
| M0 | App works on the iPhone (owner 5/5 test) | ✅ |
| M2 | Our own fast Sorani model live on the iPhone (≤ 300 ms) | 🟡 **current focus** |
| M3 | All 4 varieties live, with a score for each | 🟡 honest scores: Sorani 12.7%, Kurmanji 22.8% (unseen), Southern 13.7%, Hawrami 18.4% |
| M4 | Assistant final rehearsal passes | 🟡 |
| M5 | Android on a real phone | 🔴 code up to date with iOS (teal, F3 icon, profile); needs an Android phone |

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
  - 3.1.1 Live Sorani (Amin-khattab), CER 12.5%: ✅
  - 3.1.2 Whisper for Kurmanji, Southern and Hawrami (after speech ends): ✅
  - 3.1.3 No made-up text in silence: ✅
  - 3.1.4 Kaggle fine-tune run 1: ✅ LT, 12.31% CER (was 12.50%); on the phone as a model.json drop-in
- 3.2 Our own fast model (160 ms)
  - 3.2.1 Plan and data list: ✅ LT, DS
  - 3.2.2 Downloads approved (no Common Voice): ✅ O
  - 3.2.3 Mac smoke test: ✅ LT
  - 3.2.4 ~~Train the 20M desh2608 160 ms model on Kaggle (`ekv-live160`)~~: 🗑️ cancelled by the owner (14 Dec); a better approach is being chosen
  - 3.2.5 Convert to INT8 ONNX: ✅ LT, the fine-tuned Sorani model re-exported at 160 ms: 12.86% CER, 40.38% WER on 922 FLEURS clips (320 ms, same scorer: 12.03% / 38.35%)
  - 3.2.6 Put it in the app: ✅ AB, `model.json` drop-in plus a partial every chunk (the model itself still to come)
  - 3.2.6b Non-model delay cut: ✅ AB, model warm at launch, 10 ms mic buffer (iPhone check pending). The late first word comes from the model itself (up to 2 s of empty output)
  - 3.2.7 iPhone speed test: 🟡 AB, run 1 (14 Dec): first word 439 ms median (p95 1940) ❌, final 54 ms ✅, RTF 0.186 ✅, 181 MB
  - 3.2.8 Tune the delay setting and retrain if too slow: 🟡 LT, 2.2 h fine-tune at 160 ms on Kaggle (`ekv-sorani-160`) queued to recover accuracy; result pending
- 3.3 All 4 varieties
  - 3.3.1 Add Kurmanji, Southern and Hawrami data: ⬜ LT
  - 3.3.2 Extra datasets: 👤 **O**. KOSAR (about 300 h, owner: HF terms plus HF_TOKEN in Kaggle), Zainab (29 h, owner: download and upload), #12 email the authors. The notebook is ready, with both off
  - 3.3.3 More Southern audio: ✅ DS searched; no more open audio (7.8 h). Only route: #12 email the authors (👤)
  - 3.3.4 Dialect detection in the app: ✅ DS (iPhone check pending)
  - 3.3.5 Hawrami error analysis: ✅ DS, 24.8% → 18.4% CER (spelling and encoding fold, beam 5). The rest needs Hawrami training
- 3.4 Measurement
  - 3.4.1 Challenge score sheet: ✅ QA. CER: Sorani 10.7, Kurmanji 13.2, Southern 13.7 (unseen speakers), Hawrami 18.4 (weakest). First word ❌ 569 ms median on the iPhone
  - 3.4.2 Speed bench on Mac and iPhone: ✅ AB
  - 3.4.3 Older-voice test (37% vs 18%): ✅ QA
  - 3.4.4 Unseen-speaker sets: 🟡 QA. Southern 13.7%; Kurmanji 22.8% (1 WOWA Muş narrator, spontaneous, Mac), so Kurmanji may be the weakest on honest data

### 4.0 iPhone app
- 4.1 Core screens, right-to-left, Kurdish wording: ✅
- 4.2 Russian text bug: ✅ AB, CTC mask plus a Kurdish-only check on every path (iOS and Android); 20 clips, 0 non-Kurdish characters on the iPhone
- 4.3 New design
  - 4.3.1 Styles (A, v3, v4, v5): ✅ UI
  - 4.3.2 Owner pick: ✅ **v5 deep teal + gold**
  - 4.3.3 Build, review, install: ✅ UI → AB (74 Mac checks, WCAG AA); on the phone
  - 4.3.4 Install the latest main (a5e991f): 👤 plug the phone in
- 4.4 Action Button with the phone locked
  - 4.4.1 Fix (shortcut registration, setup guide): ✅
  - 4.4.2 Owner test: 👤 **O**
- 4.5 History, family, emergency tile, WhatsApp switch: ✅

### 5.0 Assistant (→ M4)
- 5.1 Reminders by voice: ✅ (owner test passed)
- 5.2 Calling with confirmation: ✅ (owner test passed)
- 5.3 Fixed answers (time, date, torch…): ✅ (owner test passed)
- 5.4 Spoken replies (Sorani and Kurmanji voices): ✅ personal build only
- 5.5 Final 12-step rehearsal with a second tester: 👤 **O**

### 6.0 Android
- 6.1 Native Kotlin code, Design A, 370 tests, Kurdish-only check: ✅ AN (paused)
- 6.2 Update to the teal design: ✅ AN (teal + gold orb, F3 adaptive icon, user profile; 374 JVM tests, APK builds)
- 6.3 Test on a real Android phone: 🔴 no phone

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
| 3.1.1 | Live Sorani model (Amin-khattab, 12.5% CER) | LT | ✅ |
| 3.1.2 | Whisper for Kurmanji, Southern and Hawrami | LT | ✅ |
| 3.1.3 | No made-up text in silence | LT | ✅ |
| 4.1 | Core screens, RTL, Kurdish wording | UI | ✅ |
| 4.2 | Russian bug fixed (Kurdish-only check on every path) | AB | ✅ |
| 4.3 | Teal + gold design built and installed | UI, AB | ✅ |
| 4.5 | History, family, emergency tile, WhatsApp switch | AB | ✅ |
| 4.6 | User profile (gender → wife/husband), first-run + Settings | AB | ✅ |
| 4.7 | App icon F3 "Three waves" (owner pick) | UI | ✅ |
| — | Owner phone test 5/5 | O | ✅ |

**Exit:** owner test passed. **Done.**

---

### M2 · Our own fast Sorani model live on the iPhone 🟡 (current focus)

**Exit criteria:** first word ≤ 300 ms (median), final ≤ 800 ms, RTF ≤ 0.3 on the owner's iPhone; Sorani CER no worse than today (12.3%); Apache/CC licence.

| ID | Work package | Owner | Status | Needs |
| --- | --- | --- | --- | --- |
| 3.1.4 | Fine-tune today's model (12.31% CER), on the phone | LT | ✅ | — |
| 3.2.1 | Plan and data list (docs/core-model.md) | LT, DS | ✅ | — |
| 3.2.2 | Downloads 1–7 approved | O | ✅ | — |
| 3.2.3 | Mac smoke test (train → ONNX → INT8) | LT | ✅ | — |
| 3.2.4 | Side experiment: 20M 160 ms Zipformer (`ekv-live160`): failed, loss NaN from epoch 1, CER 100% after 11 epochs | LT | 🔴 | not on the critical path |
| 3.2.5 | Fine-tuned model at 160 ms, INT8, scored on 922 clips: 12.86% CER, 40.38% WER (320 ms: 12.03% / 38.35%) | LT, QA | ✅ | — |
| 3.2.6 | App ready: `model.json` drop-in, partial every chunk | AB | ✅ | — |
| 3.2.6b | Non-model delay cut (warm load, 10 ms mic) | AB | ✅ | phone check |
| 3.2.7 | iPhone bench, 160 ms: first word 439 → 394 ms after fix (333 ms quiet-start clips) ❌; 300 needs retraining (delay penalty), final 54 ms ✅, RTF 0.186 ✅, 181 MB | AB | 🟡 | first word misses 300 ms |
| 3.2.8 | 160 ms fine-tune on Kaggle (`ekv-sorani-160`) finished 15 Dec: no gain (dev CER 11.97% before and after epoch 1, best epoch 0). Keep the current 160 ms model | LT | ✅ | no change to the app |
| 3.3.2a | More Sorani: KOSAR (about 300 h) | O → LT | 👤 | HF terms plus HF_TOKEN in Kaggle |
| 3.3.2b | More Sorani: Zainab (29 h) | O → LT | 👤 | download and upload to Kaggle |
| 3.4.1 | Challenge score sheet | QA | ✅ | — |

**Fallback if CER is too high:** switch the base to the 66M Zipformer2 (docs/research/streaming-base-models.md).
**Critical path:** 3.2.8 `ekv-sorani-160` result → score → 3.2.7 iPhone re-bench → **M2** (first word still misses 300 ms)

---

### M3 · All 4 varieties live, with a score for each ⬜

**Exit criteria:** live text for Sorani, Kurmanji, Southern and Hawrami from one engine; a CER for each on unseen speakers; the weakest variety improved; automatic dialect detection on the phone.

| ID | Work package | Owner | Status | Needs |
| --- | --- | --- | --- | --- |
| 3.3.1 | Add Kurmanji, Southern and Hawrami data to training | LT | ⬜ | M2 recipe |
| 3.3.3 | Southern audio search (no more open data; 7.8 h) | DS | ✅ | — |
| 3.3.3b | Email the authors for Southern data (#12) | O | 👤 | owner yes |
| 3.3.4 | Dialect detection in the app | DS | ✅ | phone check |
| 3.3.5 | Hawrami error analysis (24.8 → 18.4%) | DS | ✅ | — |
| 3.3.6 | Hawrami training to cut the real error (about 18%) | LT | ⬜ | 3.3.1 |
| 3.4.4 | Honest test sets for every variety (unseen speakers) | QA | 🟡 | Southern ✅ 13.7%; Kurmanji ✅ 22.8% CER on 1 unseen WOWA Muş speaker (vs 13.2% challenge), [results](../engine/evals/asr/results/2026-12-14-kurmanji-unseen.md); Sorani, Hawrami ⬜ |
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
| 5.4 | Spoken replies (personal build only) | — | ✅ | — |
| 4.4.2 | Action Button with the phone locked: owner test | O | 👤 | — |
| 5.5 | 12-step rehearsal with a second tester | O | 👤 | a tester |
| E2 | Older voices: fewer errors on long pauses | LT | ⬜ | — |

---

### M5 · Android on a real phone 🔴

**Exit criteria:** the APK runs on an Android phone, offline, with the same results as iOS.

| ID | Work package | Owner | Status | Needs |
| --- | --- | --- | --- | --- |
| 6.1 | Native Kotlin code, 370 tests, Kurdish-only check | AN | ✅ | — |
| 6.2 | Teal design, F3 icon, user profile | AN | ✅ | — |
| 6.3 | Test on a real Android phone | AN | 🔴 | an Android phone |

## Critical path

**Path 1:** 3.2.3 smoke test → 3.2.4 train → 3.2.5 INT8 → 3.2.6 in the app → 3.2.7 iPhone ≤ 300 ms → **M2** → 3.3.1 4 varieties → **M3**


## Risk register (top 5)

| Risk | Likelihood | Impact | Response |
| --- | --- | --- | --- |
| The 160 ms model still misses 300 ms | Medium | High | Delay penalty; smaller chunks; show partial words sooner |
| Southern has too little data (7.8 h) | High | High | Transfer from Sorani; email the authors (#12); state the limits honestly |
| Too little Sorani data for 160 ms to beat 12.5% (LT: about a 10% chance) | High | High | KOSAR and Zainab (👤 owner); fall back to the 66M Zipformer2 base |
| The free Kaggle quota runs out | Medium | Medium | Short runs; checkpoints; one run at a time |
| Licence of the live Sorani model | Medium | High | Replace it with our own model (M2) |
| The Mac's memory or disk runs out | Medium | Medium | Max 2 heavy jobs; ≥ 15 GB free; clean caches |
