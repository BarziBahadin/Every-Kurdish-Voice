# Every Kurdish Voice · Roadmap

**14 December 2026, 09:40 Erbil · This page is the single plan.** It replaces the schedules in `implementation-plan.md`, `daily-prompt-plan.md`, `week-one-plan.md`, `startup-checklist.md`, `ovanya-gap-checklist.md` and `.scratch/ovanya/spec.md`. Those files stay as evidence and history. When this page and an older one disagree, this page wins.

## Where we are, in one paragraph

The iPhone app transcribes Kurdish offline **after you press Stop**. It works in four varieties, and Hawrami is the strongest. Live text while speaking does **not** work yet. The reason is not the app code: no publicly released Kurdish model can stream in small steps under a licence we can use. Codex checked 88 model revisions and found none. Searching again will not change that. Live text needs **a model we train ourselves**, trained on free compute only: the owner will not spend money (D2, decided 14 Dec). The owner has entered the competition; the plan now targets all product requirements, in this order: live text, answering questions, reminders, calling, spoken replies, then everything else.

## Task list (no target dates, per the owner) · full WBS in [wbs.md](wbs.md)

**A · Fix today**
- [x] A1 Find and fix the Russian text bug (app builder)
- [ ] A2 Owner picks a colourful design → build it → install (UI agent)
- [ ] A3 Fetch and score Kaggle run 1 (team lead)

**B · Competition entry · 🗑️ removed by the owner (14 Dec)**
- [ ] B1 Get the submission rules from the organisers (**owner**)
- [ ] B2 A second person tries the app on a clean phone (**owner**)
- [ ] B3 Freeze: tag the commit, record model checksums (Claude)
- [ ] B4 Push to the organiser repository once there's a link (Claude)
- [ ] B5 Submit and save the receipt (**owner**)

**C · Our own fast Sorani model (M2, current focus)**
- [ ] C1 Mac smoke test passes
- [ ] C2 Launch 160 ms training on Kaggle (free)
- [ ] C3 Score it with the challenge sheet
- [ ] C4 Convert to INT8, put it in the app
- [ ] C5 iPhone test: first word ≤ 300 ms, final ≤ 800 ms (14 Dec: 394 ms median, final 53 ms ✅; ≤300 needs delay-penalty retraining)
- [ ] C6 If too slow: tune the delay setting, retrain

**D · All 4 varieties (M3)**
- [ ] D1 Add Kurmanji, Southern and Hawrami data to training
- [ ] D2 Find more Southern audio (only about 8 h now)
- [ ] D3 Dialect detection in the app (built; wire it in)
- [ ] D4 One score per variety; lift the weakest

**E · Later**
- [ ] E1 Action Button with the phone locked (owner test)
- [ ] E2 Older voices: fewer errors on long pauses
- [ ] E3 Android on a real phone (when there is one)
- [ ] E4 Remind owner: set iPhone Auto-Lock back

## The plan at a glance

| Phase | When | Goal | Done when |
| --- | --- | --- | --- |
| **0 · Ship the entry** | Today → 15 Dec 23:59 | Submit an honest, working post-Stop demo | Code is in the team repository, judges have access, submission receipt saved |
| **1 · Foundation** | 16 – 21 Dec | Git, one plan, start data collection, decide on training | D1–D4 decided; first consented recordings collected |
| **2 · Live Sorani** | 19 Dec – 8 Jan | Our own streaming model shows live Sorani words on the phone | First correct word ≤ 300 ms (p95) on public clips, on the owner's iPhone |
| **3 · All four varieties** | 8 Jan – early Feb | Same live engine for Kurmanji, Southern Kurdish and Hawrami, with automatic variety detection | Per-variety scoreboard filled on unseen speakers |
| **4 · Assistant** | Feb onward | Reminders by voice, Kurdish answers, spoken replies | The 12-step final rehearsal passes with a second tester |

Phase 2 dates assume D2 is approved by 18 December. Every day of delay moves Phases 2–4 by a day.

---

## Phase 0 · Ship the entry (today and tomorrow)

**Demo decision (recommended):** lead with Hawrami, post-Stop. Show Sorani, Kurmanji and Southern Kurdish as "experimental", with their speaker limits stated. Do not claim live text and do not demo "Automatic": it can decode the recording twice and roughly doubles the wait.

### Today, 14 Dec

| By | Task | Who |
| --- | --- | --- |
| 11:00 | Put the project under Git (see the Git notes below) and make the first commit | Claude |
| 11:00 | Send the organiser email drafted in [release-status.md](release-status.md#decision-for-the-team) about model eligibility (Q10), the team repository and judge access | **You** |
| 12:00 | Readiness review: confirm the demo decision above and record who submits | **You** + team |
| 15:00 | Rewrite [handoff/Results.md](handoff/Results.md) for judges: flag Badini (1 speaker) and Bakur (2 speakers) as too small to generalise, and Southern Kurdish speakers as seen in training. Add a plain "What doesn't work yet" section. | Claude |
| 17:00 | Write a one-page judge README: what to tap, what to expect, how to get the weights | Claude |
| Evening | Second person runs the [independent rehearsal](week-two-review.md#independent-rehearsal) on a clean install, from airplane mode | **You** + tester |

### Tomorrow, 15 Dec

| By | Task | Who |
| --- | --- | --- |
| Morning | Push to the organiser's private repository as soon as access arrives | Claude, once you give the URL |
| 18:00 | Freeze: tag the commit, record the model checksums, stop changing code | Claude |
| 23:59 | Submit and save the receipt and the exact commit | **You** |

**If the organisers don't reply about Q10 in time:** submit anyway with the licence table in [handoff/Notices.md](handoff/Notices.md). Say clearly that the weights are pretrained public checkpoints, and ask for a ruling.

### Git notes (from what's on disk)

- The whole folder is 24 GB, almost all of it `.scratch`. Commit the app, `web/`, `docs/` and the small `.scratch` notes and scripts. Ignore `.scratch/**/local/`, `.scratch/**/downloads/`, `handoff-local/` and every model file.
- `LocalAssets/` is already ignored. That's correct: `hawrami-base.bin` is 141 MB, over GitHub's 100 MB file limit. The FAQ allows delivering weights separately, so ship them as a zip with a `SHA256SUMS` file, not in Git.
- Remove the personal signing team ID from the shared project file, or document that judges replace it.

---

## Phase 1 · Foundation (16 – 21 Dec)

1. **One plan, fewer documents.** Move superseded plans into `docs/archive/`. Keep `roadmap.md` (this page), `results.md` (one scoreboard), `decisions.md` (D1–D8 below, with dates) and the research notes. That leaves three living documents instead of twenty.
2. **Start collecting recordings now. This is the slowest part of the whole project.** Accuracy has the highest weight, and every variety lacks independent speakers. Write a one-page consent form. Recruit 10 speakers per variety, mixing ages and genders and including older voices, plus 1–2 fluent reviewers per variety. Keep this audio sealed for final scoring only.
3. **A repeatable phone test.** Write one script that builds, installs and runs the Debug replay suite on the owner's iPhone, then copies the log back to the Mac. Every later phase reuses it.
4. **Decide D1–D4** (below).

**Done when:** Git history exists, three living documents remain, D1–D4 are recorded, and at least one speaker per variety is booked.

---

## Phase 2 · Live Sorani with our own model (19 Dec – 8 Jan)

**Why Sorani first:** it has the most permissively licensed speech. Mozilla Common Voice Central Kurdish is released under CC0, and Google FLEURS under CC BY 4.0. Confirm the exact release terms when downloading, and check what Q10 says about training on them.

**Approach** (from [streaming-research.md](streaming-research.md), which is sound): fine-tune a small (~20M parameter) Zipformer streaming transducer from the Apache-2.0 English checkpoint, with a Kurdish and English vocabulary. Export it with **160 ms steps**, run it with sherpa-onnx on the phone's CPU, and quantize to INT8.

| Step | Output | Kill / pivot rule |
| --- | --- | --- |
| 2a · Data | Speaker-separated train, dev and test splits from Common Voice + FLEURS. Hours and speakers counted. | Under 30 h usable → add Kurmanji Common Voice and train both together |
| 2b · Runtime check | The English 20M model runs on the iPhone through sherpa-onnx with the existing 10 ms audio feeder. Its timing is measured. | First text > 300 ms even with the English model → the runtime is the bottleneck: fix that before training |
| 2c · Train | Kurdish model on free GPU hours (Kaggle or Colab free tier); no paid compute (D2) | Dev CER > 15% after the planned budget → stop and revisit the data before spending more |
| 2d · Phone | Live Sorani words in the app, with the current CTC model kept for the final text | First word p95 > 300 ms or RTF > 0.3 → try a smaller model or INT8 tuning, then report the real numbers |

**2b result, 14 Dec (English model, 320 ms export):** live words appear on the phone while the clip plays. The final text is ready about 30 ms after audio ends, and processing runs at about 0.07× real time. So the runtime isn't the bottleneck. One problem: the model skipped each clip's opening words, in both live and whole-file decoding. The English test has since been removed at the owner's request; the engine stays, ready for a Kurdish model. [Details](../.scratch/streaming-runtime/README.md)

**Keep:** the existing post-Stop engines as the fallback and as the accuracy reference. **Stop:** running repeated Hugging Face searches; a monthly check is enough.

**Done when:** a timed trace from the phone shows a correct Sorani word on screen before the speaker finishes, measured on public clips.

---

## Phase 3 · All four varieties (8 Jan – early Feb)

- Train one shared model on all four varieties, rather than four separate ones. That keeps the app small and makes automatic detection a by-product rather than a separate system.
- Default script per variety (from the FAQ): Arabic-based for Sorani, Southern Kurdish and Hawrami; Latin for Kurmanji. Keep English words as spoken.
- Hawrami has the least data (DOLMA). Keep the current Whisper Hawrami model as the final-text engine until the shared model beats it on the scoreboard.
- Open the sealed recordings from Phase 1 only after freezing a build.

**Done when:** the scoreboard below is filled for all four varieties on unseen speakers, and the weakest variety is named with its number.

---

## Phase 4 · Assistant (February onward)

Reminders by voice already exist in draft form ([Reminders.swift](../ios/EveryKurdishVoice/Reminders.swift)) but are untested. Answers and spoken replies need models that we have not found yet.

1. **Test and finish reminders** on top of live text: create, view, edit and cancel, with a spoken yes.
2. **Spoken replies:** find a Kurdish text-to-speech voice we're allowed to use. Many existing ones (for example Meta MMS) are non-commercial, which excludes them. This may need its own training project. Budget for it in D6.
3. **Answers:** a small on-device language model. Test Kurdish quality with fluent reviewers before building anything around it.
4. **Locked screen:** see D5. Decide this from iOS's rules, not by experiment.

---

## Decisions only you can make

| # | Decision | My recommendation | Needed by |
| --- | --- | --- | --- |
| D1 | Competition scope | **Decided 14 Dec:** owner has entered; no longer a planning driver. | — |
| D2 | Training budget | **Decided 14 Dec:** no spending. Train on free GPU hours (e.g. Kaggle's weekly allowance) or not at all. | — |
| D3 | Test speakers | **Decided 14 Dec:** no volunteer recordings. Test with Kurdish speech found online (prefer Creative Commons), including older voices. | — |
| D4 | Testing rule: physical iPhone only | Keep it for app and timing tests. Allow the Mac and the training machine to compute accuracy on files: that's the same model math and saves days. | 18 Dec |
| D5 | Locked-screen listening | **Decided 14 Dec:** required, wake word "Bradar" (برادەر). iOS doesn't let a third-party app wake on its own name while it isn't running, so plan: start from the app, Action Button or Siri (App Intents), then keep listening while locked. | Before Phase 4 |
| D6 | Spoken replies in all four varieties | Keep it as the goal, but plan it as a separate project after live dictation | Before Phase 4 |
| D7 | Team | **Decided 14 Dec:** the owner works alone. | — |
| D8 | Android | **Decided 14 Dec:** required later. Plan: [android-plan.md](android-plan.md). | After Phase 3 |

## One scoreboard

Fill this table in `results.md` and nowhere else. Measure on the owner's iPhone 17 Pro Max unless stated otherwise. Use the scoring rules in [release-status.md](release-status.md#reporting-rules-for-the-pilot).

| Variety | Speakers (unseen) | CER | WER | First word p95 | Final text p95 | RTF | Status |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Sorani | — | 8.5%* | 47.2%* | — | — | ~0.21* | Post-Stop only |
| Kurmanji | — | 18.9%* | 54.5%* | — | — | — | Post-Stop only |
| Southern | — | 14.1%* | 43.7%* | — | — | — | Post-Stop only, speakers seen in training |
| Hawrami | — | (Mac 6.3%) | (Mac 37.7%) | — | — | — | Post-Stop only, needs a phone benchmark |
| **Targets** | 10 each | lowest possible, weakest named | | ≤ 300 ms | ≤ 800 ms | ≤ 0.30 | |

\* Development clips that were also used to choose models, so not independent.

## Biggest risks

1. **Training doesn't reach usable accuracy.** Mitigation: the Phase 2c kill rule; the post-Stop engines stay available.
2. **Q10 rules out pretrained checkpoints.** Mitigation: ask now. The Phase 2 model starts from Apache-2.0 weights and openly licensed data, which is the cleanest route.
3. **Not enough real speakers.** Mitigation: start recruiting in Phase 1, before the model exists.
4. **Documentation sprawl hides the real state again.** Mitigation: one roadmap, one scoreboard and one decisions log, updated at each phase end.
