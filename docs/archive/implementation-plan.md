# Every Kurdish Voice · From the current iPhone app to the full offline assistant

> **History.** Kept for reference and may be out of date. Current plan: [roadmap](../roadmap.md). All pages: [documentation index](../README.md).

**14 December 2026 · Next milestone** — Obtain a licensed Kurdish streaming encoder. [Seven public replays](../../.scratch/ovanya/issues/04-words.md#results-on-the-owners-iphone-17-pro-max) produced zero correct first words under 300 ms. The installed build includes a fix for looping Whisper drafts, checked separately on 5381. Preserve the [earlier snapshot](../handoff/Draft-preview.md).

**100% means** someone can skip voice setup, speak naturally in any of the four varieties, see live text, ask a follow-up, hear a reply in the same variety and manage reminders by voice, offline on iPhone. The agreed locked-screen flow and an independent installation must also work.

[Implementation priorities](#implementation-priorities) · [Original checklist](#next-step) · [Live dictation](#live-dictation) · [Assistant](#after-dictation) · [Final test](#full-product-acceptance) · [Competition](#competition-through-15-december)

## What already works

- **Offline dictation on the owner's iPhone 17 Pro Max.** The owner completed three Hawrami recordings with Reset. The app offers four manual model choices, final text, Copy, Share and Clear. Hawrami is bundled. The other models need local files. [App](../../ios/EveryKurdishVoice/EveryKurdishVoiceApp.swift) · [Setup](../handoff/README.md) · [Phone checks](week-two-review.md)
- **Timed public audio in Debug.** All seven replay cases passed, including cancellation, restart, simulated interruption, a short final block and a deliberately stalled consumer. The queue reported the rejected 160 frames. The next two files played through completely. The separate draft replay now also decodes public audio. The separate recognition run covered five Sorani and two Hawrami clips. [Device record](../../.scratch/ovanya/issues/01-audio.md)

The existing phone runs cover 20 Sorani, 20 Kobani, 13 Badini, 20 Bakur and 73 Southern Kurdish clips. These helped select models. Hawrami still needs a comparable phone benchmark. File processing times exclude display time. Keep the [private snapshot](release-status.md#what-is-in-the-snapshot) as the fallback and use the [measured results](../handoff/Results.md) for comparison.

## Implementation priorities

The [first phone result](../../.scratch/ovanya/hawrami-preview-iphone.txt) gives us a baseline for the batch recognizer. The first draft reached UI state 1,733 ms after estimated speech onset. The final arrived 1,271 ms after estimated speech end. These are single-clip measurements before screen presentation. Keep the [12 acceptance checks](#next-step) and the [competition deadlines](#competition-through-15-december) below.

| Order | Work and dependency | Evidence needed to advance |
| --- | --- | --- |
| **1 · Current decoder, timing missed** | The draft scheduler, short Whisper input handling and display estimates are implemented. Retain whole-file finals and reject incomplete Whisper drafts. | [Measurements and tradeoffs](../../.scratch/ovanya/issues/04-words.md). Short inputs produced unreliable guesses. The first decode finished in time on some clips without a usable word. |
| **2 · Streaming, current priority** | Check only new eligible exports. With approved weights, integrate one Kurdish stateful decoder using 160 ms advances, limited look-ahead and a single tail flush. Reuse verified decoder state. Compare floating point with CPU INT8. Training requires separate authorization. | Trace a correct word before speech ends. Verify the [runtime and scoring budgets](#runtime-and-scoring) per variety, including CPU, memory, dropped frames and missed deadlines. Keep the batch fallback until the stream qualifies. |
| **3 · Accuracy, start data preparation now** | Expand cleared dictionaries, prioritizing Kurmanji. Improve automatic variety choice, uncertain results and Kurdish-English handling. Add contextual correction after the raw result. Compare 240, 320 and 400 ms silence with internal pauses before changing endpoint defaults. | Compare fixed and automatic recognition on matched clips. Report raw and corrected CER separately, weakest variety, wrong scripts, English retained, exact names, numbers and times. Reserve unseen speakers for the frozen build. |
| **4 · Assistant, after reliable dictation** | Add hands-free follow-ups and supported lock states with explicit controls. Connect a licensed offline answer model, conversation reset and spoken replies matching all four varieties. Keep changes to reminders behind final speech and separate confirmation. | Complete the [assistant rehearsal](#full-product-acceptance) offline, including refusal, interruption and reset. Verify matching voices with fluent listeners. |
| **5 · Release work, ongoing** | Resolve weight and data rights, consent, scoring rules, team roles and judge access. Freeze an eligible revision before independent verification. Keep the December handoff separate from the full assistant timeline. | [Handoff record](release-status.md), reproducible installation, independent iPhone results and explicit submission authorization. Report any unavailable hardware or evidence. |

**14 December · Priority 1 results.** The [seven-clip run](../../.scratch/ovanya/first-word-results.json) delivered all 1,272,960 frames. Both Hawrami first drafts appeared in about 267 ms and were wrong. No Sorani draft appeared within 300 ms. All final states missed 800 ms. Reported frame times estimate refresh after SwiftUI updates.

**Installed update.** [Whisper](../../ios/EveryKurdishVoice/HawramiTranscriber.swift) now bounds generation, rejects cutoffs and suppresses repeated words on sub-1.02-second drafts. This can also withhold real repetitions. A separate [5381 check](../../.scratch/ovanya/first-word-guard-iphone.txt) showed no loop. First draft UI state slowed from 1,733 to 2,497 ms and final UI state improved from 1,271 to 1,055 ms. Estimated frames arrived at 2,531 and 1,118 ms respectively. The first word still differed from the reference. Debug and Release compiled. The signed Debug update is installed.

**Implementation boundary.** Padding adds silence only to the decoder input. It cannot supply unheard speech. A short draft must never trigger a command. Reuse prior output for a final only if it covers the same audio and decoder settings, including the tail. Until then the batch fallback decodes the whole file. The January review remains a checkpoint, not a promised completion date.

## Next step

**One of the 12 acceptance checks has passed. Step 2 needs a compatible export.** Prioritize the streaming model and independent audio while retaining the measured fallback. The owner selected public models and existing resources. The parallel review in step 3 has verified development inputs. Independent evaluation still needs eligible unseen speakers. Steps 4–11 have partial implementations in the [updated checklist](ovanya-gap-checklist.md). Step 2 remains necessary for true streaming.

Run app and model tests only on the owner's physical iPhone. Current testing covers public audio and simulated interruptions. Live recording, real interruptions and training need separate authorization. Use the Mac for preparation, building, transfer and collecting results. [Testing scope](../../.scratch/ovanya/spec.md#boundaries)

- [x] **1. Verify missing-model recovery.** Passed 13 December on the owner's iPhone. The isolated empty folder produced the expected error, empty text and idle state. Switching to Hawrami reproduced the expected transcript. A fresh process using the installed Sorani files matched clip 1545, then the app launched normally. [Device output](../../.scratch/ovanya/recovery-iphone.txt) · [Check implementation](../../ios/EveryKurdishVoice/EveryKurdishVoiceApp.swift)
- [ ] **2. Secure one usable Kurdish stream.** Check new candidates only. Keep existing phone results and skip repeat runs. The new Sorani INT8 export has no encoder cache. The 160 ms GigaAM release omits Kurdish. Obtain an eligible Kurdish export with **160 ms of new audio** per step, bounded state, matching token IDs, feature settings and decoder. Verify source, reuse terms, training data, notices and hashes. [Screened revisions](../../.scratch/ovanya/licensing/asr-revisions.tsv) · [New findings](../../.scratch/ovanya/licensing/candidate-search.md#new-models-only) · [Rights audit](../../.scratch/ovanya/issues/02-rights.md)
- [ ] **3. Prepare a fair test.** Completed the requested AI audio review of five Sorani and two Southern clips, plus timing checks for two Hawrami samples. Flagged DOLMA 4101 and 11243 for mismatched text. The remaining seven passed paced replay on the phone. Reviewed source, speaker, audio and prompt overlap. Independent sets remain open because speaker labels overlap or are missing and Kurmanji provenance needs confirmation. [Review and split audit](../../.scratch/ovanya/review.md) · [Device log](../../.scratch/ovanya/review-iphone.txt) · [Accuracy criteria](../../.scratch/ovanya/issues/07-accuracy.md)

**If no existing model qualifies**, the team needs to decide whether to authorize adaptation and training compute. The proposed route is a small Icefall streaming model, a Kurdish and English vocabulary covering both scripts, a cleared training split and a matching 160 ms export. Validate the floating-point export before quantization. The [saved timing analysis](../../.scratch/ovanya/review.md#timing-budget-from-saved-replays) shows six of seven clips exceed 300 ms if decoding waits for the full first word at 160 ms steps. Four exceed 800 ms if finalization waits for file end. Independent speaker coverage remains open. [Training proposal](../design.md#training-plan) · [Streaming research](streaming-research.md)

## Live dictation

- [ ] **4. Show one real word during public replay.** As soon as step 2 yields one eligible variety, feed the existing 10 ms blocks into one recognizer. Keep its state between steps. Show revisable text in the recording view while Stop stays available. Save a timed phone trace showing a complete word before speech ends, later revisions and exactly one final result. Only final text enables Copy and Share. [First word](../../.scratch/ovanya/issues/04-words.md)
- [ ] **5. Make the microphone behave the same way.** Feed live samples into the proven stream. Test natural pauses. On Stop, end of speech or the 29-second limit, consume the tail once and show the last word exactly once. Cancel or interrupt, then immediately restart. Check for stale text and leftover temporary audio. Test microphone denial, retry, quiet-room noise and silence. [Final text](../../.scratch/ovanya/issues/05-final.md)
- [ ] **6. Recognize all four varieties automatically.** Start speaking without picking a model or enrolling. Keep listening through uncertain and mixed speech. Use Arabic-based script for Sorani, Southern Kurdish and Hawrami, Latin for Kurmanji including Badini. Preserve English, names, numbers and times. Compare automatic and fixed selection on unseen speakers. Record wrong selections, unknowns and added delay. [Recognition flow](../../.scratch/ovanya/issues/09-release.md)
- [ ] **7. Prove speed, accuracy and offline reliability.** Measure one variety as soon as step 4 works. Repeat with all four on the full microphone path. Freeze the build, model hashes, settings and scoring rules before opening the independent set. Fix regressions on development data and reserve fresh speakers for a new release evaluation. [Device checks](../../.scratch/ovanya/issues/06-phone.md)

### Runtime and scoring

| Check | Proposed acceptance on the owner's iPhone |
| --- | --- |
| Visible text | Per variety, 95th percentile ≤300 ms from speech onset to the first complete visible word and ≤800 ms from last speech to visible final text. Record misses, revisions, stable-word delay and Stop timing separately. [Timing rules](../../.scratch/ovanya/spec.md#measurement-contract) |
| Offline performance | Compare floating point and CPU INT8 on identical clips. Processing time ≤30% of audio duration per variety. Run cold and warm in airplane mode with Wi-Fi off, then sustain ten minutes of paced use offline. Require zero drops and crashes, with a bounded queue. Record startup, memory, heat and package size. Mid-range performance remains unverified. |
| Accuracy | Aim for 20 reviewed development clips and 100 independent clips from 10 unseen speakers per variety. Report raw and normalized character and word error rates, the four-variety mean and the weakest variety. Break out Badini, Bakur and Rojava. On matched development data, require no increase in mean or worst character error rate. [Scoring rules](release-status.md#reporting-rules-for-the-pilot) · [Per-variety limits](../../.scratch/ovanya/issues/07-accuracy.md) |
| Everyday use | Review older voices, spontaneous speech, real calls, street noise and Kurdish-English speech. Report group sizes, errors, English retained and exact names, numbers and times. Keep missing conditions open. [Coverage targets](../../.scratch/ovanya/issues/08-speech.md) |

## After dictation

Before choosing assistant models, agree on the questions to support, wake phrase pronunciation, required locked-screen states and how long conversation data lasts. Check local model and voice permissions and test a sample in each variety. The answer engine, voices and locked-screen behavior are still unproven. [Assistant requirements](../design.md#confirmed-requirements) · [iPhone feasibility](../../.scratch/kurdish-dictation/research-iphone.md#locked-screen-audio-and-wake-behaviour)

- [ ] **8. Offer optional voice setup.** Let people skip setup, complete spoken prompts later and reset or delete the local profile. Define consent and retention before collecting audio. Compare detection and transcription with and without setup. [Enrollment research](../../.scratch/voice-enrollment/research.md)
- [ ] **9. Answer and speak in Kurdish.** Connect finalized speech to a local answer model and a voice matching the detected variety. Test a question, a follow-up referring to the first answer and **New conversation**. The reset must clear context and preserve reminders. Have fluent listeners check meaning, variety and intelligibility across all four varieties. Measure time to first spoken audio and combined memory use.
- [ ] **10. Recognize the app name and work while locked.** Route requests automatically while listening. Measure missed wake phrases and false activations during ordinary speech and the assistant's own replies. Test locking during listening, starting while locked, suspension, system termination and force-quit separately. Any required state that fails stays open until resolved or the owner explicitly changes the scope.
**13 December development build, untested.** [Reminders](../../ios/EveryKurdishVoice/Reminders.swift) uses pending local notifications as the active list. After Stop, microphone transcripts beginning with “Every Kurdish Voice”, “Ovanya” or “ئۆڤانیا” can open the list, draft a reminder, edit by exact title or propose cancellation. Try “ئۆڤانیا بیرخستنەوە دەرمان ڕۆژانە کاتژمێر نۆ” followed by separate recordings of “بەیانی” and “بەڵێ”. The latest source adds numbered duplicate selection and edit follow-ups for rename, repeat and time. Use “at 9:30 evening” or “کاتژمێر ٩:٣٠ ئێوارە”. Each reply requires another recording and expires after 60 seconds. Dates and specific weekday changes use the editor. New conversation clears the draft and transcript. The bell menu has an opt-in for continuing a foreground recording through lock or an app switch up to the existing 29-second limit. Background capture and completion remain unverified. Readback requires a matching system voice. Activation from lock, general conversation memory and live wake detection remain open. The Hawrami replay did not exercise reminder actions.

- [ ] **11. Manage reminders by voice.** Store and schedule one-time, daily and weekly reminders locally. Support create, view, edit and cancel. Ask which reminder or which time when ambiguous. Read back each proposed change and require a spoken yes. A refusal, timeout, interruption or partial transcript must leave the saved schedule intact. Check delivery, rescheduling, cancellation and persistence after relaunch.

## Full product acceptance

- [ ] **12. Have a second tester complete the whole flow offline.** Use a clean installation on the owner's phone, with a verified restoration path for the working preview. Record the signed revision, models, permissions, notices, installation steps and results for each variety. Repeat recovery and the agreed locked-screen cases on this build. [Installation and release record](release-status.md)

**Example final rehearsal** — Skip setup. Dictate a Kurdish sentence containing an English name. Ask a question and a follow-up. Say the app name and ask for a daily reminder at nine. Clarify morning and decline the first proposal. Verify the list is empty. Repeat the request, say yes and check exactly one reminder appears. Start a new conversation, verify the reminder survives, edit it, observe one alert and cancel it. Check that the old and cancelled schedules stay silent. Repeat the scheduling checks for one-time and weekly reminders.

Mark the product **100%** when all twelve checks have passing evidence and the existing dictation controls still work on the release build. A missing model, untested condition or unresolved required lock state keeps the corresponding check open.

## Competition through 15 December

The [supplied organiser FAQ notes](../design.md#organiser-participant-q-and-a-reviewed-on-11-december) allow partial coverage. Rehearse Hawrami Whisper first. Present Sorani with its measured speed and error rates on public recordings.

Review readiness **14 December at noon Erbil time**. Check permitted weights and data, the outstanding pretrained-data clarification, registered contributors, costs, the private team repository and a working judge route. Rehearse the [public sample demo](../handoff/README.md) independently on the owner's phone. Use the verified post-Stop build if streaming is still unproven and the demo is eligible. [Record the decision](release-status.md) even if no build qualifies.

The internal handoff target is **15 December at 18:00** if authorized. The supplied deadline is **15 December 2026 at 23:59 Erbil time**. Save the revision and receipt if submitted.

## Four-week execution

These dates are review points for the dictation pilot. If the model is still unavailable, record the missing files or permissions and advance the remaining unblocked checks. Keep independent evaluation recordings sealed until a candidate is frozen.

| Week | Work | Evidence to advance |
| --- | --- | --- |
| 1 · Dec 12–18 | Verify missing-model recovery, review model eligibility and prepare timing references. Preserve the private demo and competition route. | Phone log, eligibility record, reviewed boundaries and handoff decision. |
| 2 · Dec 19–25 | Continue the first open P0 goal. Integrate one eligible stream if available. Measure words, finalization and CPU cost together. | Phone trace or specific artifact blocker. Keep the existing Meta-only Sorani baseline. |
| 3 · Dec 26–Jan 1 | Expand any proven stream to four varieties, both scripts and difficult conditions. Compare automatic selection when ready. | Per-variety timing and accuracy, reviewed coverage and explicit gaps. |
| 4 · Jan 2–8 | Freeze versions, run an independent evaluation, stress-test the phone and rehearse installation. | Reproducible local demo, measured limitations, attribution, recovery steps and a release decision. |

**8 January 2027 is the dictation pilot review.** Schedule the full assistant release once the local voices, answer model and locked-screen tests have evidence. [Week 1](week-one-plan.md) · [All 28 days](daily-prompt-plan.md) · [Startup checklist](startup-checklist.md)
