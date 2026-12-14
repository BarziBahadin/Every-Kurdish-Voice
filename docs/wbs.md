# Every Kurdish Voice · Work Breakdown Structure (WBS)

Updated 14 Dec 2026, following PMI/PMBOK practice. This file combines `roadmap.md` (the plan) and its task list (the tasks).
Status: ✅ done · 🟡 in progress · ⬜ to do · 🔴 blocked · 👤 needs the owner · 🗑️ removed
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
| M3 | All 4 varieties live, with a score for each | ⬜ |
| M4 | Assistant final rehearsal passes | 🟡 |
| M5 | Android on a real phone | 🔴 |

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
  - 3.1.4 Kaggle fine-tune run 1 → fetch and score: 🟡 LT
- 3.2 Our own fast model (160 ms)
  - 3.2.1 Plan and data list: ✅ LT, DS
  - 3.2.2 Downloads approved (no Common Voice): ✅ O
  - 3.2.3 Mac smoke test: ✅ LT
  - 3.2.4 Train Sorani on Kaggle: 🟡 LT (`ekv-live160`, T4, 10 h; GPU 26.5 h left until 19 Dec)
  - 3.2.5 Convert to INT8 ONNX: ⬜ LT
  - 3.2.6 Put it in the app: ⬜ AB
  - 3.2.7 iPhone speed test: ≤ 300 / ≤ 800 ms, RTF ≤ 0.3: ⬜ AB
  - 3.2.8 Tune the delay setting and retrain if too slow: ⬜ LT
- 3.3 All 4 varieties
  - 3.3.1 Add Kurmanji, Southern and Hawrami data: ⬜ LT
  - 3.3.2 Extra datasets list → owner approval: 👤 DS → **O**
  - 3.3.3 More Southern audio (only 8 h): ⬜ DS
  - 3.3.4 Dialect detection (built; wire into the app): 🟡 DS
- 3.4 Measurement
  - 3.4.1 Challenge score sheet (per variety, weakest, speed): 🟡 QA
  - 3.4.2 Speed bench on Mac and iPhone: ✅ AB
  - 3.4.3 Older-voice test (37% vs 18%): ✅ QA

### 4.0 iPhone app
- 4.1 Core screens, right-to-left, Kurdish wording: ✅
- 4.2 **Fix the Russian text bug:** 🟡 AB (A1)
- 4.3 New colourful design
  - 4.3.1 4 bold styles: 🟡 UI
  - 4.3.2 Owner picks one: 👤 **O**
  - 4.3.3 Build it, review it, install it: ⬜ UI → AB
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
- 6.1 Native Kotlin code, Design A, 366 tests: ✅ AN (paused)
- 6.2 Update to the new design: ⬜ AN, after 4.3.2
- 6.3 Test on a real Android phone: 🔴 no phone

### 7.0 Closing
- 7.1 Set iPhone Auto-Lock back: 👤 **O**
- 7.2 Move the training scripts into `engine/`: ✅ LT (engine/training/)
- 7.3 Lessons learned in `brain/`: ⬜ PM

## Critical path

**Path 1:** 3.2.3 smoke test → 3.2.4 train → 3.2.5 INT8 → 3.2.6 in the app → 3.2.7 iPhone ≤ 300 ms → **M2** → 3.3.1 4 varieties → **M3**


## Risk register (top 5)

| Risk | Likelihood | Impact | Response |
| --- | --- | --- | --- |
| The 160 ms model still misses 300 ms | Medium | High | Delay penalty; smaller chunks; show partial words sooner |
| Southern has too little data (8 h) | High | High | Find more CC audio; transfer from Sorani; state the limits honestly |
| The free Kaggle quota runs out | Medium | Medium | Short runs; checkpoints; one run at a time |
| Licence of the live Sorani model | Medium | High | Replace it with our own model (M2) |
| The Mac's memory or disk runs out | Medium | Medium | Max 2 heavy jobs; ≥ 15 GB free; clean caches |
