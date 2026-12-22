# Every Kurdish Voice startup checklist

> **History.** Kept for reference and may be out of date. Current plan: [roadmap](../roadmap.md). All pages: [documentation index](../README.md).

Updated 13 December 2026. **Current target is offline dictation on iPhone.** [Week 2 phone results](week-two-review.md) · [Five Sorani examples for review](../sorani-benchmark.md#five-clips-for-a-fluent-sorani-reviewer)

[Private handoff status](release-status.md) · [Four-week plan](implementation-plan.md) · [Daily prompts](daily-prompt-plan.md) · [Week 2](daily-prompt-plan.md#week-2)

## Confirmed deliverables

**Highest engineering priority · [Ovanya goals 01–08](../../.scratch/ovanya/spec.md).** Timed audio delivery and missing-model recovery passed. [Resume with new model releases and independent speakers](implementation-plan.md#next-step). The checkboxes in this section record agreed requirements. Use the [implementation plan](implementation-plan.md) to track what works.

- [x] The iPhone records speech, runs recognition locally and displays the result without a network connection. This is the agreed target. Physical verification is tracked in item 38.
- [x] The competition target is the speech engine and a simple iPhone demonstration. Disclose hardware, costs, coverage and actual execution location.
- [x] The product MVP includes live transcription, conversational answers, spoken replies matching the detected variety, and creating, viewing, editing and cancelling reminders.
- [x] Product conversation context supports follow-ups. New conversation clears active context and preserves reminders.
- [x] Automatic command activation uses the app name; reminder mutations require spoken confirmation and ambiguous details prompt questions.
- [x] Reminders stay in our app, with one-time, daily and weekly schedules. Optional voice setup and locked-screen use remain product requirements, with feasibility unproven.
- [x] iPhone first. Android specifications are reference information only.
- [x] Local implementation started. Meta OmniASR completed the 20-clip Sorani development run on the Mac.

The deadline in the supplied organiser FAQ is **15 December 2026 at 23:59 Erbil time, UTC+3**. Accuracy has the highest weight. The brief and earlier FAQ disagree about a minimum score for the weakest variety. [Track the worst CER and request the official rule](../../.scratch/ovanya/issues/07-accuracy.md).

## Verified local environment

| Item | Latest evidence through 13 December |
| --- | --- |
| Mac and Xcode | M1, 8 GB RAM, Xcode 27.2 (27B52). Approximately 41 GiB free after simulator shutdown. |
| iPhone 17 Pro Max | iOS 27.2.1 (24B156). Signed app 0.1.0 (1) opened and completed three offline Hawrami dictations. |
| Simulator | iPhone 17 Pro Max running iOS 26.3. The new build installed and matched the build files. The launch retry ended with a simulator service error. |
| Models | Hawrami uses bundled Whisper and [Sorani uses Meta CTC v2](week-two-review.md). [Kurmanji](../kurmanji-benchmark.md) includes Badini and Bakur. [Southern Kurdish](../regional-benchmark.md) uses a separate Whisper checkpoint. Both Whisper Small files need to be installed in Documents. |
| Open inputs | Independent rehearsal, judge route, private repository, approved recordings, reviewers and technical team roles. |

## Devices accounts and responsibilities

1. [x] Confirm iOS 27.2.1 build 24B156. No older physical phone tested.
2. [x] Confirm physical access and permission to install a signed build on the connected phone.
3. [x] Select full Xcode, record its version and complete a physical-device build.
4. [x] Verify development signing and installation on the physical iPhone. Launch is tracked separately in item 38.
5. [ ] Confirm access to the team's private repository inside the AI Olympiad GitHub organisation. Link the workspace through the agreed checkout when authorised; do not create a competing public repository.
6. [ ] Confirm how judges will install or access the running iPhone demo and how long that access must remain usable.
7. [ ] Identify registered technical team members and assign the speech/data, iOS integration and evaluation work. Log named external language advisers and data collectors separately.
8. [ ] Record available compute, RAM, storage, software versions and hardware costs for each test device.

## Existing models and data

9. [ ] Obtain the exact checkpoint, revision, code and current results from any existing team experiment. Do not substitute a model name for an actual reproducible artifact.
10. [ ] Freeze local candidates by variety. Use Meta alone for Sorani and keep Whisper as the Hawrami baseline. Reserve separate release recordings.
11. [ ] Verify weights, tokenizer, decoder and runtime for each target. Keep the [phone CTC hashes](../../.scratch/omniasr-evaluation/ctc-fp16-sha256.txt) separate from the earlier LLM export.
12. [ ] Pin licences for weights, training data and dependencies. Resolve the FAQ's pending pretrained-model data clarification before relying on uncertain terms.
13. [ ] Inventory actual usable audio and transcripts separately for Sorani, Kurmanji/Badini, Southern Kurdish and Hawrami. Record exact release versions and usable hours rather than paper totals alone.
14. [ ] Keep source, consent/reuse basis, licence, variety, script, speaker/group, duration and split metadata for each recording. Preserve attributions and any share-alike obligations.
15. [ ] Identify fluent transcript reviewers for every evaluated variety. Record Rojava, Bakur and Badini coverage explicitly instead of inferring region from a generic Kurmanji label.
16. [ ] Freeze speaker-disjoint training, development and test splits. Check duplicate audio and repeated prompts across sources before training or tuning.
17. [ ] Agree a transcription and normalisation policy. Preserve meaningful Kurdish letter differences; keep raw and normalised evaluation results.
18. [ ] Prepare independent reference transcripts and a fixed starter benchmark including older speakers, spontaneous speech, noise, telephone audio and Kurdish-English mixing. Synthetic augmentation is not a replacement for real evaluation.

## Speech engine and simple iPhone demo

19. [x] Define [accuracy reporting](release-status.md#reporting-rules-for-the-pilot) and document [coverage and limitations](../handoff/Results.md). Comparable independent scores remain open.
20. [x] Define [pilot timing measurements](release-status.md#reporting-rules-for-the-pilot). Organizer clarifications remain tracked under item 32.
21. [ ] Verify microphone consent, Start, Stop, final text, Reset, no speech and permission denial in airplane mode. Measure partial text separately if available.
22. [ ] Use the FAQ's default transcription scripts: Arabic-based for Sorani, Southern Kurdish and Hawrami; Latin for Kurmanji. Treat optional script switching as a separate feature.
23. [ ] Define automatic dialect detection confidence, uncertain and mixed speech behaviour. Keep transcription running without a mandatory dialect selector or enrollment step.
24. [ ] Specify pauses, endpointing, silence, noise, interruptions and cancellation behaviour. Test long pauses with older voices before selecting final endpoint settings.
25. [ ] Check local 16 kHz mono PCM16 capture, final text, silence and cancellation with the selected recognizer.
26. [ ] Verify a clean install, bundled Whisper model, local Meta file requirements and recovery from missing assets.
27. [x] Compare each iPhone runtime with its Mac reference on identical public clips. [Results and limits of the comparison](week-two-review.md#sorani-speed-and-accuracy).
28. [ ] Measure cold load, Stop to displayed text, real-time factor, peak memory, heat and interruptions on the physical phone.

## Evaluation evidence and submission

29. [ ] Select candidates using measured accuracy, speed and hardware cost together. Preserve a working baseline and record experiments, failures and improvements.
30. [x] Prepare [setup steps](../handoff/README.md), [pinned versions and attributions](../handoff/Notices.md), [artifact hashes](release-status.md#what-is-in-the-snapshot) and [device results](../handoff/Results.md). Independent reproduction remains under item 39.
31. [ ] Agree submission access and model-weight arrangements with the organisers through an authorised team contact. Prepare the private source repository and a testable running version; a video is supporting evidence.
32. [ ] Confirm the later organiser updates, demo arrangements and deadline checklist. Record advisers, team contributions and any measured gaps before the final submission; the supplied FAQ allows no resubmission after the deadline.

## Separate product MVP planning

33. [ ] Evaluate local Kurdish conversation and speech synthesis models for all four reply varieties. Verify licensing, latency, privacy and fluent-speaker assessments.
34. [ ] Research wake-phrase detection and iOS locked-screen behaviour separately for an active session, a suspended app and a terminated app. Do not promise Siri-like activation before validation.
35. [ ] Decide interruption behaviour, written reply presentation, question scope, context limits, chat storage and restart restoration. Current-conversation memory and New conversation preserving reminders are already agreed.
36. [ ] Complete optional voice setup, audio/profile retention, consent, deletion/reset, reminder selection and confirmation-expiry design. These decisions remain in the product plan without delaying the competition engine benchmark.

## Week 1 execution checks

37. [ ] Record actual hours available to each owner and confirm who covers signing, model selection and submission when an owner is unavailable. Record the first handoff and when it is due.
38. [x] Verify signed launch and offline microphone dictation on the physical phone. [Build, install route and evidence](week-two-review.md).
39. [ ] Have another tester rehearse the candidate from a clean installation. Record signing, model setup and recovery from a failed run.
40. [ ] Record the competition readiness decision at the planned cutoff, the viable reduced scope if any, and the next pilot action. If submitted, save the exact artifact revision and receipt or access confirmation.

## Week 2 local evaluation

41. [x] Verify the Mac Meta checkpoint and tokenizer checksums against the pinned revision.
42. [x] Verify the three [Sorani WAVs and saved scores](../../.scratch/omniasr-evaluation/sorani-test.json). Keep them outside the new development batch.
43. [x] Verify 20 distinct development recordings against the dataset references. All are labeled male. Speaker IDs are unavailable.
44. [x] Run Meta alone and report [error counts, failures and timings](../sorani-benchmark.md).
    - [ ] Have a fluent reviewer check the five largest character differences against the recordings.
45. [x] Verify the four original ONNX files, both replacement CTC files and available space on the phone. Free space was measured after staging.
46. [x] Three offline Hawrami dictations succeeded. [Meta was tested separately](week-two-review.md).
47. [ ] [Public-clip checks passed](week-two-review.md#reliability). Live microphone auto-stop and a real interruption remain untested.
48. [ ] Get an [independent rehearsal](week-two-review.md#independent-rehearsal). The device coverage table is complete.

The [Wayfinder map](../../.scratch/kurdish-dictation/map.md) records the architecture change and remaining decisions.
