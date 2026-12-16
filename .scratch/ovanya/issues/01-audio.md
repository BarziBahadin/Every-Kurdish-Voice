# 01 · Deliver audio as it arrives

Status: done

[Ovanya plan](../spec.md) · P0 · iOS · Start here · No model dependency

**First change.** Add a Debug-only public-file input in [DictationSession](../../../ios/EveryKurdishVoice/EveryKurdishVoiceApp.swift). Reuse its cancellation and serial worker. Leave the normal recorder, existing benchmark and shipped weights unchanged.

1. Take a cleared 16 kHz mono PCM16 public WAV from the existing fixture folders. Record its hash and exact frame count. Feed 160 samples every 10 ms against absolute monotonic deadlines. Release the first block after 10 ms. Deliver only elapsed audio, including a short tail. Keep the reference, future frames and timestamps of future events away from the decoder.
2. Preserve sample offsets. Track actual arrival, queue depth, enqueue-to-consume delay and dropped frames. A 160 ms model step advances 2,560 samples or 5,120 PCM16 bytes. Feed the front end continuously and let the graph decide readiness. Never delay the front end until 160 ms blocks fill.
3. Keep the input queue bounded. Start with a one-second capacity, fail visibly on overflow and report stalls. Never silently drop speech. Cancel by session ID, release pending data and ignore late work. No inference on the UI or audio callback thread.
4. Emit one local summary per public clip with expected/consumed samples, holes, repeats, overflows, final remainder and monotonic event times. End, simulated interruption and Cancel are different outcomes. No speech recognition is claimed at this step.

**Done when** the owner's iPhone replays short, medium and near-limit public files, including a non-multiple of 160 ms. Require exact sample accounting, no early delivery, no unreported overflows and zero stale events after interruption or immediate restart. Start with p95 queue delay ≤10 ms as an internal aim. Stop on drift before integrating a model. Record failures. No microphone or simulator.

## Run the Debug replay on the owner's iPhone

Install a signed Debug build. Stage the existing CC BY 4.0 Google FLEURS Central Kurdish development fixture `10623784092146445277.wav` in the app's `Documents/sorani-dev/`. The short fixture is the bundled DOLMA Hawrami test row 0. For the near-limit case, repeat that public clip and trim to 463,937 frames (28.996 seconds). This exercises a 97-frame final block. It is a synthetic duration fixture. [Source and attribution](../../../ios/EveryKurdishVoice/SampleAttribution.txt)

Prepare the derived WAV on the Mac from the project root:

```python
import wave
with wave.open("EveryKurdishVoice/LocalAssets/hawrami-sample.wav", "rb") as source:
    pcm = source.readframes(source.getnframes())
    with wave.open("/private/tmp/ekv-replay-near.wav", "wb") as output:
        output.setparams(source.getparams())
        output.writeframes((pcm * 9)[:463937 * 2])
```

Copy the file to the app's `Documents/ekv-replay-near.wav`. Launch the Debug app with `--replay-public-audio` and collect the `EKV_REPLAY` lines in the device console through `EKV_REPLAY_SUITE`. Every case checks its input SHA-256 and frame count. Queue depth counts buffered 10 ms blocks. Queue delay starts immediately before enqueue and ends at consumption. Arrival lateness is measured from the absolute deadline for the final sample in each block.

**13 December 2026 device result.** All six replay cases passed on the owner’s iPhone 17 Pro Max. The first build rejected the short WAV before delivery. The corrected reader delivered the exact hash-pinned PCM payload. Four complete replays had no holes, repeats, early blocks, overflow or drops. Both restarts passed. Maximum per-case p95 queue delay was 0.0581 ms. Maximum arrival lateness was 5.950 ms. The consumer kept up throughout, so the overflow path was not exercised. [Device output](../replay-iphone.txt)

The seven-case follow-up on the same phone passed (`EKV_REPLAY_SUITE pass=true`). The forced-stall case DD180AE7-CF00-40A2-A7B3-122012108F70 peaked at 100 blocks, consumed 16,000 frames and reported one overflow with 160 dropped frames. The following Sorani and near-limit replays delivered all 192,960 and 463,937 frames respectively with zero drops, holes or repeats.
