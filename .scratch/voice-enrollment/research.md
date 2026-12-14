# Voice enrollment: evidence and planning implications

Research checked 2026-12-10. Planning proposal only; no app implementation or model training authorised. Context: installed iPhone app, offline CPU INT8, minimum practical RAM, four Kurdish varieties, and a proposed first-word target of 300 ms. None of the sources below establishes Kurdish accuracy or target-phone latency.

## Three different capabilities

| Capability | What it does | What enrollment does not establish |
| --- | --- | --- |
| Language/dialect identification | Scores predefined language/variety hypotheses from audio. OpenAI's `detect_language` returns language-token probabilities and is decorated with `torch.no_grad()`: this is inference, not training. | A classifier is not a recogniser for an unsupported variety. A generic language classifier does not establish separation of Sorani, Kurmanji, Southern Kurdish and Hawrami, or Badini/Rojava/Bakur. [OpenAI source](https://github.com/openai/whisper/blob/main/whisper/decoding.py) |
| Speaker identity/embedding | Represents speaker characteristics. ECAPA-TDNN maps variable-length utterances to fixed-length speaker embeddings for speaker verification. | A voice fingerprint does not itself transcribe words, label a dialect, or prove that ASR adapts to a person's pronunciation. These require an explicitly trained connection to the relevant task. [Authors' paper](https://arxiv.org/abs/2005.07143) |
| Personalised ASR adaptation | Changes recognition behaviour for an individual. Google's Euphonia work begins with an ASR model trained on thousands of hours, then fine-tunes selected parameters using an individual's speech. | This is different from extracting an embedding. The reported experiments use restricted read-speech domains; the authors caution against assuming the same results on general tasks. [Google Research](https://research.google/blog/project-euphonias-personalized-speech-recognition-for-non-standard-speech/) |

## Can a brief enrollment replace missing dialect training?

No such replacement is demonstrated by these sources. The defensible claim is that enrollment may help select or condition an already capable model, and sufficiently supported personalisation may improve it. It does not show that a few sentences supply a missing variety's vocabulary, orthography and acoustic coverage. This is an evidence limit, not a claim that low-data transfer is impossible.

Face-ID-like setup is a useful interaction analogy, but it bundles different technical promises: identifying a person, inferring a variety, and improving transcription. They should be evaluated separately. Recording an enrollment sample and producing a profile can be inference; updating weights is a training project with its own memory, runtime, energy and regression measurements. An INT8 inference export alone is not evidence of a working on-device training path.

Google's deployed Project Relate provides a useful counterexample to an instant-training assumption: its help centre describes at least 500 phrase recordings, uploads, and up to 24 hours to create the personalised model. It says the spoken words must match the written cards because text and audio are paired for training. This is a particular system's workflow, not a minimum-data theorem, and it does not meet this project's wholly offline setup requirement. [Project Relate help](https://sites.research.google/relate/help/)

## Mandatory reading and accessibility

Design inference: mandatory reading makes literacy in the displayed script a condition of access. That conflicts with serving non-literate users. Age itself does not imply low literacy; test older users separately rather than equating the two. Read prompts may also elicit a reading style instead of the spontaneous speech the app needs to recognise.

Proposal: allow immediate use. Offer optional calibration through ordinary speech, or spoken prompts that the user can repeat. Repetition removes the reading requirement but still needs testing: it can prime the prompt speaker's variety and pronunciation. Free speech can support identification, but supervised adaptation needs trustworthy transcripts; the system's own uncertain output is not automatically ground truth.

## Detection without blocking transcription

Proposal: begin with the shared recogniser described in `desine.md`; treat any variety estimate as provisional. Score additional natural speech as it arrives and update that estimate without requiring a manual dialect choice. OpenAI's separate probability-returning identification function illustrates the separation between identification and weight training; it is not evidence that Whisper itself meets this app's streaming budget. [OpenAI source](https://github.com/openai/whisper/blob/main/whisper/decoding.py)

More audio permits reassessment; it does not guarantee monotonically improving confidence or correctness. Mixed speech, borrowed words and short generic phrases need an uncertain/mixed path. Any conditioning or routing based on the estimate should remain reversible, and only be retained if it improves transcription on unseen speakers. Measure incorrect-routing harm, per-variety transcription error, calibration completion across literacy groups, and phone latency/memory with and without identification. Neither mandatory enrollment nor live weight updates is yet justified as a dependency of first use.
