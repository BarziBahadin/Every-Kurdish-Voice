# WBS by milestone

The same work packages as [wbs.md](wbs.md), grouped under the milestone each one delivers. IDs match wbs.md.
Status: ✅ done · 🟡 in progress · ⬜ to do · 🔴 blocked · 👤 needs the owner

---

## M0 · App works on the iPhone ✅

| ID | Work package | Owner | Status |
| --- | --- | --- | --- |
| 3.1.1 | Live Sorani model (Amin-khattab, 12.5% CER) | LT | ✅ |
| 3.1.2 | Whisper for Kurmanji, Southern and Hawrami | LT | ✅ |
| 3.1.3 | No made-up text in silence | LT | ✅ |
| 4.1 | Core screens, RTL, Kurdish wording | UI | ✅ |
| 4.2 | Russian bug fixed (Kurdish-only check on every path) | AB | ✅ |
| 4.3 | Teal + gold design built and installed | UI, AB | ✅ |
| 4.5 | History, family, emergency tile, WhatsApp switch | AB | ✅ |
| — | Owner phone test 5/5 | O | ✅ |

**Exit:** owner test passed. **Done.**

---

## M2 · Our own fast Sorani model live on the iPhone 🟡 (current focus)

**Exit criteria:** first word ≤ 300 ms (median), final ≤ 800 ms, RTF ≤ 0.3 on the owner's iPhone; Sorani CER no worse than today (12.3%); Apache/CC licence.

| ID | Work package | Owner | Status | Needs |
| --- | --- | --- | --- | --- |
| 3.1.4 | Fine-tune today's model (12.31% CER), on the phone | LT | ✅ | — |
| 3.2.1 | Plan and data list (docs/core-model.md) | LT, DS | ✅ | — |
| 3.2.2 | Downloads 1–7 approved | O | ✅ | — |
| 3.2.3 | Mac smoke test (train → ONNX → INT8) | LT | ✅ | — |
| 3.2.4 | Train the 160 ms Zipformer on Kaggle (`ekv-live160`) | LT | 🟡 queued | a free T4 |
| 3.2.5 | Convert to INT8 ONNX, score with the challenge sheet | LT, QA | ⬜ | 3.2.4 |
| 3.2.6 | App ready: `model.json` drop-in, partial every chunk | AB | ✅ | — |
| 3.2.6b | Non-model delay cut (warm load, 10 ms mic) | AB | ✅ | phone check |
| 3.2.7 | iPhone bench: ≤ 300 / ≤ 800 ms, RTF ≤ 0.3 | AB | ⬜ | 3.2.5 |
| 3.2.8 | Tune the delay penalty, retrain if too slow | LT | ⬜ | 3.2.7 |
| 3.3.2a | More Sorani: KOSAR (about 300 h) | O → LT | 👤 | HF terms plus HF_TOKEN in Kaggle |
| 3.3.2b | More Sorani: Zainab (29 h) | O → LT | 👤 | download and upload to Kaggle |
| 3.4.1 | Challenge score sheet | QA | ✅ | — |

**Fallback if CER is too high:** switch the base to the 66M Zipformer2 (docs/research/streaming-base-models.md).
**Critical path:** 3.2.4 → 3.2.5 → 3.2.7 → (3.2.8) → **M2**

---

## M3 · All 4 varieties live, with a score for each ⬜

**Exit criteria:** live text for Sorani, Kurmanji, Southern and Hawrami from one engine; a CER for each on unseen speakers; the weakest variety improved; automatic dialect detection on the phone.

| ID | Work package | Owner | Status | Needs |
| --- | --- | --- | --- | --- |
| 3.3.1 | Add Kurmanji, Southern and Hawrami data to training | LT | ⬜ | M2 recipe |
| 3.3.3 | Southern audio search (no more open data; 7.8 h) | DS | ✅ | — |
| 3.3.3b | Email the authors for Southern data (#12) | O | 👤 | owner yes |
| 3.3.4 | Dialect detection in the app | DS | ✅ | phone check |
| 3.3.5 | Hawrami error analysis (24.8 → 18.4%) | DS | ✅ | — |
| 3.3.6 | Hawrami training to cut the real error (about 18%) | LT | ⬜ | 3.3.1 |
| 3.4.4 | Honest test sets for every variety (unseen speakers) | QA | 🟡 | Southern ✅; Kurmanji ⬜ |
| 3.4.5 | Fold ك and invisible marks in score.py for all varieties | QA | ⬜ | — |

**Critical path:** M2 → 3.3.1 → 3.3.6 → 3.4.4 → **M3**

---

## M4 · Assistant final rehearsal passes 🟡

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

## M5 · Android on a real phone 🔴

**Exit criteria:** the APK runs on an Android phone, offline, with the same results as iOS.

| ID | Work package | Owner | Status | Needs |
| --- | --- | --- | --- | --- |
| 6.1 | Native Kotlin code, 370 tests, Kurdish-only check | AN | ✅ | — |
| 6.2 | Update to the teal design | AN | ⬜ | — |
| 6.3 | Test on a real Android phone | AN | 🔴 | an Android phone |
