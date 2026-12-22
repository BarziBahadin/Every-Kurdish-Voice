# Brief template

Copy this for any task bigger than a quick question. Save the filled brief in `briefs/backlog/` (waiting) or `briefs/done/` (finished), named `YYYY-MM-DD-short-name.md`. Briefs you keep reusing should become skills.

```
Goal: [what I want, and why it matters]
Context: [who it's for, what already exists, files to read first]
Done looks like: [the exact output: files, format, numbers, length]
Avoid: [things already tried that failed, things I don't want]
Check your work: [how to test it before showing me, e.g. "run on the physical iPhone", "score with engine/evals/asr"]

Before you start, ask me up to five questions about anything unclear.
For anything big, show me a plan first, and tell me what you'd do differently if this were your project.
```

## Example

```
Goal: Measure how fast the English streaming model shows words on the iPhone, so we know whether the runtime can hit 300 ms before paying for Kurdish training.
Context: Read brain/projects/live-text.md and docs/archive/streaming-research.md. The model is in .scratch/streaming-runtime/local/en-20M.
Done looks like: A table in .scratch/streaming-runtime/README.md: first text, first correct word, final text after clip end, RTF, peak memory, for test_wavs 0 and 1.
Avoid: The simulator. Microphone recording. Whisper drafts (already failed).
Check your work: Numbers come from the phone's own log lines, not estimates.

Before you start, ask me up to five questions about anything unclear.
```
