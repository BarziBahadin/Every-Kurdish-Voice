# Ovanya · Words while you speak

**13 December 2026 · Highest engineering priority.** All seven [paced audio checks](issues/01-audio.md) passed. The next milestone is a complete Kurdish word on screen before speech ends, offline, using only audio heard so far. It depends on [model and data eligibility](issues/02-rights.md) and a [compatible stream](issues/03-stream.md). [Full product plan](../../docs/archive/implementation-plan.md)

[Streaming research](../../docs/archive/streaming-research.md) · [Current iPhone results](../../docs/handoff/Results.md) · [Competition handoff](../../docs/archive/release-status.md) · [Remaining pilot work](../../docs/archive/daily-prompt-plan.md)

[Open requirements and verification](requirements-status.md) · [Licensing audit](licensing/package.md)

## Starting point

The [earlier baseline](../../docs/handoff/Results.md) processes complete recordings. The installed draft build also processes short windows. The [seven-clip benchmark and separate repetition check](issues/04-words.md) missed both timing targets. Prioritize a compatible incremental encoder. The 106-clip regional phone run measured medians of 0.94–1.13 seconds per file. Those measurements cannot establish first-word or final-display latency. The two Whisper Small models use Metal and Q5_1, and Sorani uses CPU FP16. None demonstrates the requested streaming CPU INT8 path.

The leading research candidate is an adapted Icefall Zipformer with persistent decoder state. It needs eligible Kurdish weights. Under one proposed export, 160 ms advances require about 248 ms of initial audio and leave about 52 ms for other work. This is a calculation from the runtime, not a measured phone result. The [research note](../../docs/archive/streaming-research.md#first-decode-and-the-300-ms-target) gives its assumptions.

## Execution order

Work on the first unblocked goal. P0 takes precedence over the old calendar, assistant features, cosmetic work and additional batch model comparisons. An unavailable checkpoint must not block timing work or data clearance. Keep the competition deadline and access decisions active in parallel.

| Priority | Goal and next action | Evidence required |
| --- | --- | --- |
| P0 · 01 | [Listen](issues/01-audio.md) · feed timed PCM from public files through a bounded queue | Every sample accounted for, zero future audio, drops, duplicates or stale updates. |
| P0 · 02 | [Rights and data](issues/02-rights.md) · inventory the exact weights, data, tokens and runtime | 100% traceable inputs and permissions. Exclude unclear or non-commercial assets from the candidate. |
| P0 · 03 | [Stream and decode](issues/03-stream.md) · find a cleared Kurdish encoder with reusable state | 160 ms advances, bounded look-ahead and caches, CPU path and real partial words in both scripts across four varieties. |
| P0 · 04 | [First words](issues/04-words.md) · render the current hypothesis as it changes | First visible complete word ≤300 ms. Report early mistakes, revisions and misses. |
| P0 · 05 | [Final text](issues/05-final.md) · flush the last frames once | Last speech to visible final text ≤800 ms including endpoint delay. No clipped ending, duplicate final or late text after cancellation. |
| P0 · 06 | [Phone budget](issues/06-phone.md) · compare floating point and INT8 CPU on identical inputs | Processing RTF ≤0.30, zero cloud, no growing backlog. Mid-range evidence required for the ordinary-phone claim. |
| P0 · 07 | [Accuracy](issues/07-accuracy.md) · prioritize the weakest variety | Independent CER for all four varieties, mean and worst, separate regional and script checks. |
| P0 · 08 | [Everyday speech](issues/08-speech.md) · cover older voices, genuine calls, street noise and Kurdish-English | Report each group, English word retention, failures and missing coverage. |
| P1 · 09 | [Release decision](issues/09-release.md) · compare with the frozen build | Publishable evidence, authorized access and recovery path. Automatic selection stays a product goal. |

## What to do first

1. **Next implementation session.** Start with the [current decoder and streaming priorities](../../docs/archive/implementation-plan.md#implementation-priorities). Missing-model recovery passed on the owner's phone. Check [new releases only](licensing/candidate-search.md#new-models-only) for a reusable Kurdish export with 160 ms advances. Use the saved baseline until a new device comparison is authorized. Keep the [0.1.0 (1) snapshot](../../docs/archive/release-status.md#what-is-in-the-snapshot) for comparison.
2. **In parallel.** The [AI audio review](review.md) includes sample boundaries and excludes two mismatched references. The [seven reviewed replays](review-iphone.txt) passed. Keep timing and reference text outside the recognizer and obtain independent speaker coverage.
3. **14 December, noon Erbil.** At the existing readiness review, record whether the streaming artifact, permissions, reference clips and judge route exist. Keep the prepared final-only demo if any streaming claim lacks evidence.
4. **15 December, 18:00 internal target.** Prepare only the verified scope for authorized handoff. The supplied deadline is 23:59 Erbil. Do not assume a new four-variety model can be trained and validated by then. Do not send anything without approval.
5. **After handoff.** Continue the first open P0 item. Prove one eligible Kurdish stream before expanding. Run 04–06 together on that path, then repeat across all varieties. Begin 07–08 data review immediately and reserve unseen evaluation until versions are frozen. Reassess at the 8 January pilot review.

## Measurement contract

The brief supplies 300 ms, 800 ms and 0.30 RTF. Until the organizer specifies aggregation, use **p95 per variety** for the two latency goals and total busy processing time divided by total audio duration per variety for RTF. These are internal decision rules. Report the median, nearest-rank p95, maximum, count, misses and failures. Separate cold and warm runs. Count missing output as a missed deadline, never as zero latency. Show completion rate beside latency percentiles on successful events.

- **Timing origin.** Human-mark speech onset, first word end and last speech sample on public recordings. Map their sample indices to the same monotonic clock as capture, decode and UI events. Without alignment, mark onset-based results unmeasured. A long first word may exceed the onset target even with a fast model.
- **First word.** Measure speech onset to first complete, readable word presented. Additionally record first fragment, first correct stable word and delay relative to the annotated word end. A spinner, partial character or placeholder never counts. Use a render-frame estimate only if labeled. A state assignment alone cannot verify visible latency.
- **Finalization.** Measure last speech to the last displayed, immutable transcript. Separately report Stop or automatic cutoff to display. Include endpoint silence, queue delay, flushing, any rescoring and display time. Never hide a late replacement.
- **Cost.** Log processing intervals for conversion, features, encoder, decoder and finalization. Count overlapping worker time once for elapsed processing RTF. Exclude paced audio waiting, report startup, queue delay and device conditions separately. Log actual peak process and engine memory independently where possible.
- **Accuracy.** Use [the fixed scoring rules](../../docs/archive/release-status.md#reporting-rules-for-the-pilot). Keep raw text, normalized text and failures. Do not average development percentages into an overall completion score.

## Boundaries

Only the owner's physical iPhone may run app or model tests. No simulators, Mac inference, microphone captures, private calls or uploads. Use public clips and simulated interruptions. The Mac may prepare files, build, transfer and collect results. No training run or new hardware is authorized by this plan. A second phone, live speech, donated recordings or separate training compute need a change in scope. Keep these gaps visible.

The brief requests a minimum weakest-variety score. The [supplied FAQ summary](../../docs/design.md#organiser-participant-q-and-a-reviewed-on-11-december) says there is no fixed minimum. Obtain the updated numeric criterion and timing definitions. Until then, track the weakest variety and use the internal comparison in 07. Never assert an official pass.
