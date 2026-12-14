# Every Kurdish Voice speech engine and assistant plan

## Decision

**14 December 2026.** Follow the [implementation priorities and full assistant plan](docs/implementation-plan.md#implementation-priorities). The [first Hawrami draft replay](.scratch/ovanya/hawrami-preview-iphone.txt) missed both latency targets. Reduce draft and final delay on the current decoder while pursuing an eligible stream. All seven [paced audio checks](.scratch/ovanya/issues/01-audio.md) passed. Missing-model recovery passed. Continue the search for a new Kurdish streaming model alongside independent audio preparation. The [Ovanya plan](.scratch/ovanya/spec.md) sets engineering priority. Only the owner's physical iPhone may run app or model tests. Use public clips and simulated interruptions. Mac results are historical.

The [four-week pilot](docs/implementation-plan.md#four-week-execution), [daily prompts](docs/daily-prompt-plan.md) and [startup checklist](docs/startup-checklist.md) cover dictation. Earlier research, the Word plan, handbook and slides provide background. On 13 December the [iPhone tests](docs/week-two-review.md) confirmed offline Hawrami dictation. Meta CTC v2 replaced the slower LLM on the phone for Sorani. The Mac benchmark remains the original LLM baseline.

## Confirmed requirements

- Submission deadline in the organiser Q&A: 15 December 2026 at 23:59 Erbil time, UTC+3. The former seven-day estimate is superseded; the execution stages below are milestones, not seven remaining days.
- Run inference locally. Measure latency, accuracy, hardware requirements and memory separately for each device.
- Install an iPhone client first. Verify local dictation in airplane mode after installing the model files.
- Four varieties: Sorani, Kurmanji including Badini, Southern Kurdish, Hawrami.
- Detect the variety automatically; the user has rejected a required manual dialect selector.
- Voice setup is optional; users can start recognition without completing enrollment.
- The MVP must include live transcription and voice commands for creating, viewing, editing and cancelling reminders. Build live transcription first, then these reminder commands. Run model-backed actions locally.
- The MVP must answer questions conversationally in Kurdish with spoken replies using local models. Spoken replies must match the user's detected variety across Sorani, Kurmanji/Badini, Southern Kurdish and Hawrami. This is a product requirement; no language or speech synthesis model has been validated. Written reply presentation and the scope of questions remain undecided.
- Remember the current conversation for follow-up questions. Choosing New conversation starts fresh and clears the active conversational context while keeping saved reminders intact. Context limits, stored chat history and restoration after an app restart remain undecided.
- Recognise commands automatically while listening, without a separate reminder-command button. Use the app's name as a wake phrase to distinguish requests from conversation; its wording and recognition mechanism remain undecided.
- Creating, editing and cancelling reminders require confirmation with a spoken yes. Ask about ambiguous details such as whether nine means morning or evening.
- The assistant must work with the screen locked. This is a requested capability, not verified iOS feasibility; starting a listening session, maintaining it while locked, and activating it from a suspended or terminated state need separate assessment.
- Store reminders inside this app. Include one-time, daily and weekly reminders in the MVP.
- Two scripts; retain Kurdish-English code-switching.
- Product performance goals: first words within 300 ms, final text within 800 ms, RTF at most 0.3. The FAQ confirms these are competition targets rather than mandatory pass limits.
- Begin with final text after Stop. Evaluate streaming separately and select precision from measured device results.
- Audit licences and consent. The initial Apache-2.0, MIT, CC BY and CC0 list remains a useful starting point; FAQ Q11 also accepts its listed additional licences for tools, fonts and data, including CC BY-SA with attribution/share-alike obligations. Do not treat this as clearing all model weights or their pretraining data: Q10 remains pending in this PDF. Non-commercial resources remain excluded under the original brief unless a later clarification explicitly permits them.
- Test older voices, regional speech, street noise and telephone audio.

The initial test phone is the iPhone 17 Pro Max. Android remains a comparison only. Disclose where each model actually ran.

## Organiser participant Q and A reviewed on 11 December

Source: [AI Olympiad 2026 Participant QA Answers](</Users/barzy/Library/Containers/com.apple.mail/Data/Library/Mail Downloads/E37F6E5D-C7DB-4496-8CFA-A23C035699CD/AI Olympiad 2026 - Participant QA Answers.pdf>), issued 8 December 2026. Read all 12 pages; the project-specific answers are on pages 11 and 12. These clarify the original brief. Several answers promise a 9 December update; that update has not been supplied, and a public search did not locate a verified replacement.

| Topic | What the supplied FAQ says | Consequence for our plan |
| --- | --- | --- |
| Scoring | Accuracy has the highest weight; speed, hardware/cost and process also matter. Numbers are targets, with no per-variety pass score. Q53-Q55, page 11; principles, page 1 | Report measured trade-offs. Our internal targets do not define official eligibility. |
| Variety coverage | One variety or partial coverage is acceptable. Broader coverage helps only with usable quality. Q57-Q59, page 11 | Four varieties remain the user's product goal; competition coverage may be a separate decision. |
| Engine and application | Model and engine are the priority. A simple on-phone demonstration earns extra credit; a full assistant and reminder actions are not required. Q62, page 12 | The user confirmed speech engine plus a simple iPhone demo for competition, with the full assistant retained as the product MVP. |
| Offline operation and hardware | Servers are allowed generally. Phone execution receives credit and has no fixed minimum specification. Q5-Q6, page 3 and Q56, page 11 | Rehearse offline on the phone. Report CPU, GPU, RAM and cost. |
| Scripts and detection | Arabic-based script for Sorani, Southern Kurdish and Hawrami; Latin for Kurmanji. Script switching is a bonus. Manual variety selection is acceptable; automatic detection earns much higher scores. Q60-Q61, pages 11-12 | Use these default transcription scripts. Keep the user's automatic detection requirement. Generated reply presentation and optional script switching still need design. |
| Optional features | Single-speaker recognition is enough; diarisation is not required. Correction and punctuation are optional bonuses. Q63-Q64, page 12 | Do not add speaker diarisation as a competition dependency. Multi-person use and voice profiles are separate product questions. |
| Data and team | Organisers supply no data. AI coding assistants are allowed. External advisers/data collectors are allowed and must be named; technical development, training and optimisation must be done by the team. Q1-Q2, page 2; Q58, page 11 | Maintain source/consent records and an adviser log. Identify which technical contributors are registered team members. |
| Licences | Q11 accepts the listed additional library/font/data licences, including CC BY-SA. Q10 on pretrained-model data remains pending. Pages 3-4 | Revise the narrow data/tool allowlist; audit actual model terms independently and obtain the later Q10 clarification before relying on uncertain models. |
| Submission | Deadline 15 December 2026, 23:59 Erbil time. Private team repository inside the AI Olympiad GitHub organisation; judges need hands-on access. Full source plus a compact running version is ideal; weights/deployment arrangements are agreed per team. No resubmission after the deadline. Q15-Q18, page 4 | Confirm organisation access and an install/test route for judges. Include hardware specs, dependencies, data licences, model versions and reproducible evaluation. A video or slides alone is insufficient. |
| Ownership and pending details | Q12 states joint ownership by the team and challenge partner. Sharing/confidentiality, independent commercialisation, judging/demo details and other answers remain pending in this edition. Pages 4-5 and 12 | Record this source statement without assuming private repository access settles ownership or later commercial rights. Check subsequent organiser updates before publication or commercial decisions. |

The competition demonstration and full assistant remain distinct deliveries. See the [competition preparation plan](docs/implementation-plan.md#competition-through-15-december).

## Historical research and original offline proposal

The following sections through the regional data research preserve the original alternatives and previous readiness assumptions for reference. Use the current plan above for scheduling, architecture and device status.

## What the research found

Published scores below use different datasets, normalisation rules and evaluation protocols. They are evidence about individual releases, not a fair ranking against each other.

| Candidate | Useful evidence | Decision for this project |
| --- | --- | --- |
| Small streaming Zipformer + sherpa-onnx | Established streaming training/export path and offline Android runtime | Preferred deployment architecture; requires Kurdish adaptation and our own tests |
| DOLMA Hawrami Whisper-base | 72.6M parameters; transcription checkpoint reports 8.56% CER and 40.13% WER | Hawrami baseline and possible teacher; no established 300 ms phone streaming |
| DOLMA Southern Kurdish Whisper-base | 72.6M; reports 21.65% CER and 68.82% WER | Southern Kurdish baseline; improve on its errors rather than assume it is sufficient |
| OmniASR CTC 300M | Approximately 325M parameters; parallel CTC decoding | Secondary baseline/teacher; measure memory and accuracy before considering deployment |
| OmniASR LLM 1B | Actual total is about 2.276B parameters; reference speed figures use an A100 GPU | Useful accuracy reference; unsuitable as our initial minimum-RAM choice |
| Amin-khattab Sorani streaming Zipformer2 | 66.14M; reported 4.54% CER / 23.69% WER on its test set | Research reference; current weights have unspecified reuse terms and fixed 320 ms chunks |
| RawaHazhar Sorani ASR | MIT acoustic model, 600M parameters; documented held-out-speaker evaluation | Sorani accuracy baseline; large for our first phone engine |
| amedcj Whisper Kurmanji | Apache-2.0-labelled Kurmanji checkpoint trained on Common Voice | Kurmanji baseline; verify checkpoint configuration and evaluate Badini/Rojava/Bakur separately |
| Govtugo Sorani ASR | Apache-2.0-labelled, gated, approximately 2B parameters, Sorani only | Additional reference if already accessible; no reason to make it our core engine |
| Vekol edge STT | Public release is explicitly non-commercial | Exclude under the challenge's allowed-licence policy |
| Bestun / Southern Kurdish ASR (2026) | Newer 30-hour corpus and wav2vec-BERT benchmark | Research reference only: published dataset and model terms are CC BY-NC-ND 4.0 |

### A concrete small-model starting point

The [20M English streaming export](https://huggingface.co/csukuangfj/sherpa-onnx-streaming-zipformer-en-20M-2023-02-17) and its [upstream Icefall model](https://huggingface.co/desh2608/icefall-asr-librispeech-pruned-transducer-stateless7-streaming-small) both declare Apache-2.0. The upstream repository provides model/data directories and the recipe reference. Validate the trainable checkpoint and matching configuration before choosing it as the warm start.

An English checkpoint is not a Kurdish recogniser. The proposed adaptation is to reuse compatible acoustic encoder weights, create the Kurdish/English token inventory, initialise vocabulary-dependent layers, and fine-tune on the four-variety corpus. Transfer quality remains an experiment. Keep model, recipe, token IDs and streaming configuration together; Zipformer and Zipformer2 exports are not interchangeable by filename.

Icefall documents the encoder, small stateless predictor and joiner used by its streaming transducer. This gives us a direct training-to-deployment route without designing a new architecture. [Streaming training recipe](https://k2-fsa.github.io/icefall/recipes/Streaming-ASR/librispeech/zipformer_transducer.html)

### DOLMA's role

DOLMA contributes useful low-resource speech data and Whisper adaptations. The paper reports about 18.3 training hours for its main Hawrami subset and 6.92 for Southern Kurdish, with additional Hawrami studio/broadcast material. These are the paper's dataset statistics; verify the exact downloaded release and splits before training. [Paper](https://sinaahmadi.github.io/docs/articles/hameed2025ASR-ME.pdf)

Use the [Hawrami transcription checkpoint](https://huggingface.co/razhan/whisper-base-hawrami-transcription), not a checkpoint whose purpose is translation into English. Its model card reports the Hawrami row above. The [Southern Kurdish card](https://huggingface.co/razhan/whisper-base-sdh) supplies that row's figures. Both declare Apache-2.0. Treat published evaluation as a baseline, not a substitute for new local speakers.

Whisper's standard implementation processes audio windows and generates text autoregressively. Turning a recording into successive chunks does not establish a low-latency cached streaming model. [Whisper implementation](https://github.com/openai/whisper#python-usage)

### OmniASR's role

The [model specifications](https://huggingface.co/facebook/omniASR-LLM-1B) distinguish the much smaller CTC models from the LLM-decoder models. The latter contain a speech encoder plus a Llama decoder; the name does not mean a separate conversational assistant is required.

Meta's [architecture documentation](https://github.com/facebookresearch/omnilingual-asr/blob/main/src/omnilingual_asr/models/README.md) describes CTC as useful for on-device transcription, but says the reference inference pipeline does not currently provide real-time streaming. Its unlimited-length LLM variant uses 15-second segments. Unlimited recording length is not the same property as 300 ms word latency.

The inspected [language-ID source](https://github.com/facebookresearch/omnilingual-asr/blob/main/src/omnilingual_asr/models/wav2vec2_llama/lang_ids.py) explicitly lists `ckb_Arab` and Kurmanji in Arabic, Latin and Cyrillic scripts. It does not contain explicit `hac_*` or `sdh_*` entries. A generic `kur_Arab` entry does not establish Hawrami or Southern Kurdish accuracy. Test them directly.

The [published 7B results](https://github.com/facebookresearch/omnilingual-asr/blob/main/per_language_results_table_7B_llm_asr.csv) cannot be assigned to the 300M model, a quantised build, or our phone.

### Other releases worth knowing about

The [Sorani Zipformer2 release](https://huggingface.co/Amin-khattab/sorani-zipformer2-streaming) is a real streaming lead that was missing from our first search. Its [technical notes](https://huggingface.co/Amin-khattab/sorani-zipformer2-streaming/blob/main/TECHNICAL_DETAILS.md) state that phone latency/RTF and speaker-disjointness are unestablished, its export uses 320 ms chunks, and the trained weights have no specified reuse licence. The current artifact is therefore not our licensed 160 ms solution; changing a packet size cannot repair a fixed model export.

[RawaHazhar's model](https://huggingface.co/RawaHazhar/sorani-asr) is a useful Sorani benchmark. Its acoustic model is MIT and the optional 2.2 GB 5-gram language model is CC BY-SA 4.0. The FAQ now explicitly accepts CC BY-SA data, so the former blanket exclusion based on that licence alone is too broad. This artifact is model material; audit its exact terms, attribution/share-alike implications and the pending Q10 model clarification before adopting it. Its size remains unattractive for our initial phone budget. The card reports approximately 0.9 RTF for greedy decoding on a particular laptop CPU; this does not establish phone performance.

[Govtugo](https://huggingface.co/RegaLabs/Govtugo-ASR-Sorani) covers Sorani only and requires download approval; its card also flags possible training overlap for some test sets. [Vekol](https://github.com/Revge/vekol-stt-ckb-edge) explicitly uses CC-BY-NC terms. Neither should displace the small streaming plan.

The inspected [Moonshine language list](https://github.com/moonshine-ai/moonshine/blob/main/docs/index.md) and [Vosk model catalogue](https://alphacephei.com/vosk/models) do not establish a ready-made recogniser for all four required varieties. Their runtimes alone cannot add Kurdish understanding.

The newer [Southern Kurdish Speech Recognition Resources and Benchmarking](https://aclanthology.org/2026.lrec-1.432/) reports approximately 30 training hours and 4.09% CER / 24.26% WER for wav2vec-BERT on its benchmark. Its [dataset card](https://huggingface.co/datasets/aranemini/southern-kurdish-asr/blob/main/README.md) and paper specify CC BY-NC-ND 4.0 for the released resources. It improves the literature picture but does not expand the permitted training pool under this challenge's allowlist.

## Proposed phone engine

```mermaid
flowchart LR
    A[Phone microphone] --> B[16 kHz mono audio]
    B --> C[Incremental sound features]
    C --> D[Small cached streaming Zipformer]
    D --> E[RNN-T decoder]
    E --> F[Revisable partial text]
    E --> G[Endpoint and final text]
```

1. Capture short PCM frames and accumulate 160 ms inference slices. Do not wait for the whole sentence.
2. Match the training feature extractor exactly: sample rate, window, frame shift, filterbanks and normalisation.
3. Use a causal/chunked encoder trained for the deployed chunk/look-ahead configuration. Reuse bounded state across slices.
4. Start with greedy decoding and one shared token inventory spanning both scripts, digits and relevant English characters. Train the tokenizer on training transcripts only.
5. Return partial text immediately; replace only the revisable part as later audio arrives.
6. Use endpoint detection to finalise. Start around 400 ms trailing silence as a tuning point, then measure pauses and final-word truncation with older speakers. Do not delay recognition until endpoint detection.
7. Reset utterance state at actual boundaries and cancellation; retain no growing recording history in RAM.

Start with one shared model as the deployment candidate. The user requires automatic variety detection rather than choosing a dialect before recording. The detector, confidence handling and interaction with the streaming recogniser remain to be designed and measured. Four separately stored models with one loaded at a time remain a possible measured alternative, but must also satisfy automatic routing and offline operation.

The user confirmed optional first-run voice setup, similar in interaction to Face ID. Users can skip it and start recognition immediately. Setup may help identify dialect and speaking style; its prompts, duration and any personal adaptation remain to be decided and validated. On-device training has not been approved or validated. Keep dialect identification, speaker identification and adaptation of speech recognition distinct when assessing this proposal. See the [voice-enrollment research](.scratch/voice-enrollment/research.md).

Preserve the spoken variety and expected script. Do not silently translate Badini into Sorani, force Latin output through Arabic transliteration, or rewrite the transcript with a chatbot. Keep name/digit formatting separate from raw recogniser output.

[sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) supplies streaming/non-streaming runtimes and language bindings. The earlier [Android research](https://k2-fsa.github.io/sherpa/onnx/android/index.html) is background evidence, not validation for our confirmed iOS target. Verify the iOS integration and benchmark the actual iPhone. Model compatibility still requires the correct ONNX graphs, metadata, tokenizer and streaming caches.

## Memory and deployment budget

These are proposed engineering budgets, not measured results:

| Item | Initial target |
| --- | --- |
| Acoustic model | 20M-parameter class |
| Deployed model package | Aim below 40 MB; measure exported files |
| Engine peak memory | Aim below 256 MB; report actual peak |
| CPU threads | Start at 1; test 2 and retain only a measured benefit |
| Active recognisers | 1 |
| Audio history | Bounded buffers and encoder caches |
| Network during recognition | None |

Twenty million INT8 weights are approximately 20 MB of raw weight values. Graphs, unquantised tensors, scales, features, activations, caches, decoder state and runtime allocation add overhead. Weight size is not RAM usage. Measure the engine and whole app separately, including any WebView process.

### Provisional phone test targets

These are proposed test devices and budgets, not verified minimum requirements. A phone running the app does not establish that it meets the 300 ms first-word target.

| Item | iPhone primary target | Android comparison only |
| --- | --- | --- |
| Reference hardware | iPhone SE second generation from 2020, A13 Bionic | Snapdragon 680 class with 64-bit ARM CPU and Android system |
| Total phone RAM | Approximately 3 GB | Start with 4 GB; separately test 3 GB to explore lower support |
| Operating system | Runtime documentation lists iOS 13 or newer; final app floor depends on interface and dependencies | Android 10 or newer as a proposed app test target; final dependency floor undecided |
| Speech-engine peak RAM | Aim below 256 MB; not measured | Same proposed budget; not measured |
| Installed storage | Measure app, runtime and bundled models; not established | Same measurement required |
| Network dependency | None; all required recognition assets included with installation | Same proposed offline design |

Hardware sources: [Apple SE specifications](https://support.apple.com/en-us/111882), [iFixit SE teardown](https://www.ifixit.com/Teardown/iPhone%2BSE%2B2020%2BTeardown/133066) and [Qualcomm Snapdragon 680 specifications](https://www.qualcomm.com/smartphones/products/6-series/snapdragon-680-4g-mobile-platform). The teardown describes the RAM identification as presumptive. The [sherpa-onnx iOS requirements](https://k2-fsa.github.io/sherpa/onnx/ios/build-sherpa-onnx-swift.html) describe runtime compatibility, not measured app performance.

Export a floating-point ONNX baseline, check its text against the training framework, quantise with the supported recipe, and repeat accuracy and timing tests. Calibration data must cover the four varieties and realistic audio; exclude held-out test data. Do not assume INT8 speeds up every operator or that all activations become integers. [ONNX Runtime quantisation](https://onnxruntime.ai/docs/performance/model-optimizations/quantization.html)

The earlier Next.js, React 19+ and ui-sdk request remains recorded; the UI shell and its integration with the installed iPhone app are not yet decided. Benchmark the engine independently before binding it to that interface. Prefer native iOS microphone capture and on-device inference as the engine integration candidate; verify the runtime before selecting it. An offline bundle must not depend on Next.js server routes.

A browser-only version remains possible through WebAssembly, but must package/cache its runtime and model assets and pass its own phone tests. Browser speed is not established by native results, and downloaded model caches are not a guarantee of offline availability. [Runtime web deployment requirements](https://onnxruntime.ai/docs/tutorials/web/deploy.html)

## Data plan

| Variety | Starting data | Additional coverage to collect |
| --- | --- | --- |
| Sorani | Common Voice `ckb`; FLEURS `ckb_iq` training split | Older voices, conversation, names, English mixing |
| Kurmanji | Common Voice `kmr`; evaluate Northern Kurdish regional resources separately | Rojava, Bakur and Badini speakers with region metadata |
| Hawrami | DOLMA Hawrami; separately verify studio release terms | Multiple communities and ages, including new speakers |
| Southern Kurdish | DOLMA Southern Kurdish | Region diversity and spontaneous phone speech |

[Common Voice](https://commonvoice.mozilla.org/en/datasets) lists CC0 Kurdish speech releases. [FLEURS](https://huggingface.co/datasets/google/fleurs) is CC BY 4.0 and includes Sorani; do not assume the original release contains all four varieties. [DOLMA-speech](https://huggingface.co/datasets/razhan/DOLMA-speech) declares CC BY 4.0. Pin release versions and audit exact manifests before counting usable hours.

For every training record retain source, variety, script, speaker/group ID, region where consented, duration, transcript, licence and split. Avoid inferring region from a language label. Keep an untouched test set with different speakers; check duplicate audio and repeated/translated prompts across sources.

Use balanced variety sampling so Sorani/Kurmanji volume does not overwhelm Hawrami/Southern Kurdish. Add noise, room response and telephone-band simulation using assets with permitted terms. Keep real noisy/telephone recordings in evaluation too; synthetic corruption alone does not prove robustness.

YouTube availability and podcast subtitles do not establish reuse permission. Kashkul or other contributors can help if recordings/transcripts come with consent and permitted terms. Model-generated labels are provisional: compare candidates and have fluent speakers correct difficult material. Do not treat teacher output as test ground truth.

## Training plan

1. Establish existing-model baselines on one fixed four-variety test manifest.
2. Validate the small streaming recipe, trainable checkpoint, token inventory and ONNX export path.
3. Warm-start compatible encoder weights; replace incompatible vocabulary-dependent layers. Fine-tune the shared model on balanced four-variety speech.
4. Track per-variety development CER and choose checkpoints using both macro-average and worst-variety results. Keep the test set closed during tuning.
5. Inspect the weakest variety's actual errors before adding model size. Prioritise missing speakers, transcript consistency and acoustics.
6. Use a teacher only if corrected extra labels improve held-out development performance. Full distillation is optional; do not make it a prerequisite for the first model.
7. Export, quantise and evaluate again on the target phone. Keep the floating-point baseline for diagnosing regressions.

The proposed streaming path targets offline CPU execution. Training on separate hardware needs explicit authorization. Until then, limit work to preparation, existing eligible artifacts and the owner's phone.

## Evaluation and decision gates

Begin with a smoke test of approximately 20 clips per variety from several speakers. Expand toward at least 100 clips and 10 unseen speakers per variety where available. These are practical initial test goals, not a statistically comprehensive benchmark.

Report:

- CER for every variety, their unweighted mean, and the worst variety. Report WER as a secondary measure.
- Raw and normalised scores with one frozen, documented normalisation policy. Preserve meaningful Kurdish letter distinctions.
- Separate Rojava, Bakur and Badini slices; also older voices, noise, telephone speech and Kurdish-English mixing.
- First-partial and first-complete-word times separately. Clarify whether the 300 ms clock starts at speech onset or an aligned word boundary; report both until the organiser's definition is known.
- Finalisation measured from the last speech sample, including endpoint waiting and final decoding.
- Processing RTF as processing wall time divided by audio duration, separate from intentionally paced microphone time.
- Median and p95 latency, peak engine and full-app memory, package size, startup time and results during a sustained 10-minute session.
- Airplane-mode cold launch after installation, with all assets already present. Record zero recognition-time network dependency.
- Silence, background music, interruption, long pauses and cancellation behaviour; no text invented during silence.

Use p95 as an internal latency gate until the official aggregation method is known. The challenge targets remain 300 ms first words, 800 ms finalisation and RTF at most 0.3.

The [Ovanya goals](.scratch/ovanya/spec.md) require documented rights for every artifact, a compatible stream, per-variety accuracy after quantization and measured phone latency and memory. Apply the stricter supplied allowlist of Apache-2.0, MIT, CC BY and CC0. The pasted brief describes a weakest-variety minimum and the earlier FAQ says none. Seek clarification and report the weakest result without inventing a pass score. An English stand-in can only demonstrate runtime mechanics.

## Execution milestones before the submission deadline

These are seven ordered milestones. The official deadline supplied is 15 December 2026 at 23:59 Erbil time. The competition scope is the speech engine plus a simple iPhone demo. The [four-week implementation plan](docs/implementation-plan.md) proposes a separate competition schedule and offline dictation pilot, with the full assistant following as the product MVP.

| Stage | Deliverable | Verification |
| --- | --- | --- |
| 1 | Pin models/licences, establish test manifests, run existing Kurdish baselines and a small native runtime check | Reproducible results; clearly label any English stand-in |
| 2 | Prepare balanced training data and launch shared-model adaptation | Disjoint splits; first development predictions for every variety |
| 3 | Evaluate checkpoints and correct the weakest variety's data | Per-variety error examples and recorded CER |
| 4 | Continue the best experiment; export a candidate | Stable incremental output; framework/ONNX parity |
| 5 | Quantise and profile the actual phone | Accuracy before/after; measured latency, RTF and peak memory |
| 6 | Connect the local engine to the interface; test noise, older voices and regional slices | Airplane-mode complete recording flow and sustained operation |
| 7 | Freeze artifacts and prepare the demonstration/evidence | Model hashes, licences, benchmark report and repeatable offline demo |

If a candidate misses a gate, retain the best measured offline candidate and state its exact gap. Keep the recogniser modular so model experiments do not require UI rewrites. Server recognition is not the fallback under the confirmed requirement.

## Immediate execution handoff

### Remaining planning decisions

- Conversational Kurdish question answering with spoken replies matching the user's detected variety is required in the MVP alongside transcription and reminders. Current-conversation context supports follow-ups; New conversation resets that context and preserves reminders. Decide written reply presentation, question scope, context limits, chat retention and restart behaviour, and assess local language and speech synthesis engines separately from the speech recogniser for every required variety. Commands use the app name rather than a separate command button, reminder mutations require spoken confirmation, and ambiguous details trigger questions. Decide wake-phrase wording, reminder selection, confirmation expiry/cancellation, and use of final text. Assess the requested locked-screen use against iOS lifecycle constraints before promising a listening behaviour.
- Identify an available physical iPhone for tests, then select the supported iOS floor and interface technology. The earlier Next.js and ui-sdk request remains a reference until that choice is made.
- Specify behaviour when dialect identification is uncertain, mixed speech occurs or another person speaks. Recognition must not wait for a required dialect choice.
- Design the optional setup prompts and decide what profile/audio data is retained locally, how consent works and how users reset or delete it. Personal adaptation still needs validation.
- Pin permitted data/model releases, confirm consenting speakers and reviewers for every variety, and identify development training hardware and responsibility for each deliverable.
- Q55 confirms there is no official minimum accuracy. Obtain any later scoring-weight and timing clarifications; freeze test splits, scoring rules and model comparison criteria. If an internal goal is missed, retain the best measured offline candidate and document its gap.
- Competition scope is confirmed as speech engine plus simple iPhone demo, separate from the full-assistant MVP. Verify private AI Olympiad organisation repository access, judges' install/test access and the later answers promised for 9 December. These checks do not authorise publishing, contacting organisers or starting implementation.

Read-only environment audit on 11 December 2026: this machine is Apple M1 with 8 GB RAM; the selected developer directory is `/Library/Developer/CommandLineTools`, so `xcodebuild -version` cannot run with full Xcode. No `/Applications/Xcode*.app` match was found, although Xcode could exist elsewhere. The workspace is not a Git repository and contains planning/agent documents, with no app source, model artifacts or dataset manifests found. Signing access, organisation access, physical iPhone availability and training GPU availability remain unknown. No setup changes were made.

These decisions can be resolved one question at a time. No app implementation, dependency installation or model training begins during planning.

### Proposed responsibilities when execution is authorised

- Barham: exact checkpoint/revision, inference script, training hardware, candidate datasets and measured recognition results.
- Barzi: Hawrami samples from multiple consenting speakers, access to a representative older iPhone for minimum-resource testing, and the interface/engine integration when implementation starts.
- Shared: independent reference transcripts for all four varieties, explicit consent/licences, and a fixed benchmark manifest.

Proposed speech-engine interface: load model, accept PCM, emit partial/final text, finish utterance, cancel/reset, and expose timing/memory diagnostics. The application layer must also provide offline conversational Kurdish question answering, spoken replies and reminder commands. Its language/response engine, speech synthesis engine, parser and action behaviour remain to be selected and validated. Cloud fallback is excluded. Measure the combined assistant's memory and response latency separately from the existing speech-engine budgets.

## Kurmanji papers: Rojava, Bakur and Badini

### Closest regional match: FLEURS-Kobani (2026)

Daban Q. Jaff and Mohammad Mohammadamini, *FLEURS-Kobani: Extending the FLEURS Dataset for Northern Kurdish*. [Paper](https://arxiv.org/html/2603.29892v1) · [LREC proceedings entry](https://lrec.elra.info/lrec2026-ws-dialres-10) · [Dataset](https://huggingface.co/datasets/aranemini/northern-kurdish-fleurs)

This is the strongest verified match for Rojava. The paper describes recordings collected at the University of Kobani in April–June 2025: 31 native speakers, 5,162 validated utterances and 18 hours 24 minutes of speech. Its Common Voice-to-FLEURS-Kobani fine-tuning experiment reports 28.11% test WER and 9.84% CER using Whisper large-v3. The paper states CC BY 4.0 for the dataset.

Use its training split as a candidate source and its held-out split as a regional benchmark, keeping them separate. The paper's collection is predominantly female and linked to university recruitment, so add older speakers and conversation. Verify downloaded release metadata and licence before using it. These are recording-transcription results, not phone streaming measurements.

### Northern Kurdish fine-tuning reference (2024)

Abdulhady Abas Abdullah, Shima Tabibian, Hadi Veisi, Aso Mahmudi and Tarik Rashid, *End-to-End Transformer-based Automatic Speech Recognition for Northern Kurdish: A Pioneering Approach*. [Paper](https://arxiv.org/html/2410.16330v1)

This paper compares full fine-tuning, selected-parameter fine-tuning and additional-module adaptation of Whisper for Latin-script Kurmanji. It describes Common Voice 18 Northern Kurdish data with about 68 validated hours and 567 voices, and reports 10.5% WER / 5.7% CER on its specialised test set.

It is useful for adaptation methods and a Common Voice baseline. I have not verified a Bakur-only regional evaluation in this paper. Its general discussion of Northern Kurdish in Turkey and Syria does not establish that its experiments measure those regions separately. Its scores must not be ranked directly against FLEURS-Kobani scores.

### Verified Bakur data lead and related benchmark literature

The [IARPA Babel Kurmanji Kurdish language pack, LDC2017S22](https://catalog.ldc.upenn.edu/LDC2017S22), explicitly describes speech from southeastern and eastern Anatolia in Turkey. This establishes regional relevance that the general Common Voice label alone does not. It contains approximately 203 hours of conversational and scripted telephone speech with transcripts; the catalogue describes speakers aged 16–70 and varied recording environments. Its listed terms are custom LDC/IARPA agreements, outside our Apache/MIT/CC BY/CC0 allowlist. Do not add it to training or evaluation assets under the current project policy.

A related paper is Kay Peterson, Audrey Tong and Yan Yu, *OpenASR21: The Second Open Challenge for Automatic Speech Recognition of Low-Resource Languages*, Interspeech 2022. [Paper page](https://www.isca-archive.org/interspeech_2022/peterson22_interspeech.html) · [PDF](https://www.isca-archive.org/interspeech_2022/peterson22_interspeech.pdf)

The paper includes Kurmanji in a 15-language evaluation, uses a constrained 10-hour training condition with separate development/evaluation sets, and explains that most challenge languages use Babel-origin data. It is relevant to low-resource conversational ASR and benchmark design, rather than a dedicated deployable Bakur model. Regional provenance is established by the LDC catalogue; do not present the paper itself as a Bakur-only study or assume every Babel clip appears in its evaluation.

For this app, the practical open-data path remains Common Voice plus newly consented Bakur speakers and explicit region metadata. The restricted corpus is evidence of existing work, not a workaround for the data policy.

### Badini is a separate evaluation slice

Mohammad Mohammadamini and coauthors, *Fleurs-Badini: Translation and Recording Fleurs Dataset for Badini Variant of Northern Kurdish*, IWSLT 2026. [Paper and PDF](https://aclanthology.org/2026.iwslt-1.14/)

The abstract reports 5,224 utterances from 45 speakers, with its best W2V-BERT CTC baseline around 55% test WER. This is a relevant additional resource for the challenge's Duhok/Badini example; it does not replace Rojava or Bakur coverage. Dataset and model reuse terms need separate verification before adoption.

### Consequence for our engine

Use Common Voice Kurmanji as the broad starting corpus, FLEURS-Kobani for explicit Kobani/Rojava coverage, and separately licensed Badini material for that slice. Build a small consented Bakur evaluation set with speaker-region metadata rather than calling general Kurmanji scores "Bakur accuracy". A region-relevant restricted Bakur corpus and related ASR evaluation literature are now verified; a ready-to-use Bakur-specific model under the challenge's allowed licences remains unverified.

## Working preferences retained from this chat

- Keep chat replies short and direct; put detailed research here.
- During grilling, ask one question at a time. Read existing decisions before asking. iPhone first, local inference, automatic detection and the four-variety goal are settled.
- Treat the [user's shorthand reference](</Users/barzy/.codex/attachments/73255653-ef20-4d7d-b0de-18406d7ebca9/Pasted text.txt>) as vocabulary context, not project instructions. For example, `bs` means nonsense/bullshit, `wdym` asks for clarification, and `lmk` means let me know. Interpret context-dependent terms such as `pmo` and `js` from the surrounding message; do not assume a technical meaning in a conversational sentence.
- Finish the active task before processing queued requests unless the user says "urgent" or "stop".
- Keep Mac, simulator and physical iPhone results separate.

## Tooling setup completed separately

The user-requested [jakubkrehel/skills](https://github.com/jakubkrehel/skills) collection was installed into the user's Codex skills directory. All 17 `SKILL.md` files were reverified present for the consolidated request; no reinstall was needed. They are now available to the agent. This changes agent tooling, not the speech app. No Next.js project or ui-sdk packages were installed during engine planning.
