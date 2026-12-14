# Dialect detection · 14 December 2026

The goal is to hear which variety someone speaks and switch the app to it: Sorani by default, plus Kurmanji, Badini, Southern and Hawrami. This prototype runs on the Mac only. Nothing was downloaded, and nothing ran on the phone.

## Design: one pick after Stop

The same audio goes through four models: the live Sorani model and the app's three Whisper specialists (Kurmanji, Southern, Hawrami). Each model gets a score:

- **confidence over its usual level**: the mean token log-probability minus that model's median over all dev clips;
- **plus the share of its words its own list knows** (`Spelling.json`). The Sorani and Kurmanji shares count half. The Kurmanji list also gets ~40 short words it lacked (ji, li, û, ew…).

The highest score names the variety, and that model's text is kept. Badini counts as Kurmanji.

## How the rule was found (tdd + diagnosing-bugs)

The first design had two stages. Stage 1 used the live Sorani model's confidence to say "not Sorani". Stage 2 picked the most confident Whisper model.

1. **Harness bugs.** Whisper ran the wrong Kurmanji and Southern models, and only 3 of 20 Kobani clips loaded. Both were fixed: the app's models are now checked by SHA, and `manifest.json` lists all 20 clips.
2. **Raw confidence can't be compared across models.** Southern Whisper is always the surest; Kurmanji Whisper is sure on anything. Fix: subtract each model's usual level, and add each model's own word-list share.
3. **Stage 1 dropped Southern speech.** The Sorani model is confident on Southern, so 18 of 73 Southern clips never reached stage 2. No threshold fixed it without dropping Sorani. Fix: Sorani becomes the fourth candidate, so all four models always run. A gate at −0.11 would skip only 1 of 20 Sorani dev clips, so it isn't worth keeping.
4. **Southern stays weakest.** Most misses are 2–5 s clips with almost no words in the 1,654-word Southern list. The Kurmanji model writes Latin text full of small words (ê, û, ji) for any audio. «ۊ» is no clean cue either: the Southern model writes it for 9 of 20 Sorani clips. **Next fix:** a bigger Southern word list from more training text.

The rule was picked on dev clips and is reported on held-out clips that were never looked at.

## Results

Each test passes at ≥ 80% (Southern ≥ 70%). See `tests/main.swift`.

| Variety | Dev clips | Held-out clips (test-audio) |
| --- | ---: | ---: |
| Sorani | 18/20 · 90% | 28/30 · 93% (FLEURS ckb test) |
| Kurmanji | 33/40 · 82% | 30/30 · 100% (FLEURS-Kobani) |
| Badini | 13/13 · 100% | none |
| Southern | 53/73 · 73% | 23/30 · 77% (DOLMA) |
| Hawrami | 10/10 · 100% | 28/30 · 93% (DOLMA) |

Dev sources: Sorani is 20 FLEURS dev clips; Kurmanji is 20 FLEURS-Kobani plus 20 regional fixtures (Mêrdîn, Qersî); Badini is 13 fixtures; Southern is 73 DOLMA; Hawrami is 10 DOLMA. Held-out: 30 per variety from `.scratch/test-audio`, with every dev sentence excluded (`heldout.py`).

**Cost:** three Whisper passes for every utterance. Run detection once, on the first few utterances or at setup, then remember the variety; don't run it on every command.

## In the app (wired 14 December 2026)

- **Detect once.** On the first 3 sentences (`DialectCheck`, remembered in UserDefaults), and only when the model is Automatic or Sorani live, the recording is copied. After the reply, `LocalRecognizer.detect` runs the live Sorani model and the three Whisper specialists on the copy, then deletes it.
- **Ask once.** Each detected variety goes to `LanguageSettings.heard`, which asks after 2 sentences in a row and remembers a «نا». During those 3 sentences, the model the app happened to use is not counted as a signal.
- **Pick the model.** At the next recording, a chosen Kurmanji, Badini, Southern or Hawrami picks its Whisper model (`SpeechModel(chosen:)`). Sorani keeps the default, and a specialist picked by hand is never changed.
- **Confidence.** `StreamingTranscriber.confidence` is the mean of `ys_probs` from the result JSON. `HawramiTranscriber.confidence` is the mean log of `whisper_full_get_token_p` over the text tokens. The app decodes greedily, while the Mac harness used whisper-cli defaults, so the usual levels may shift a little on the phone. **Not yet checked on the iPhone.**
- Tests: `.scratch/dialect/wiring/main.swift` covers the JSON confidence, detect-once and the ask-once switch. The app builds for iphoneos.

## Southern word list from DOLMA train (tried, not kept)

The DOLMA Southern **train** split (5,912 sentences, no sentence shared with test) gives 11,615 words (`southern-list/`). Adding them, with any count cut-off, with or without words the Sorani and Hawrami lists share, and with the word weights retuned on dev:

- **No setting reached** Southern > 85% while every other variety stayed ≥ 80% on dev.
- The best dev setting (all words, weights 0.7) on held-out: Southern 77% → 83%, but Hawrami 93% → 80%. Total 109 → 108 of 120, so it was **not kept**.
- **Why:** the Southern and Hawrami Whisper models write common Southern-looking words for any western Kurdish audio. A bigger list then rewards the Southern model on Hawrami and short Kurmanji clips too.
- **Next levers:** combine the 2–3 detected sentences (the ask-once switch already waits for 2 in a row), or use a Hawrami train text to keep only words that tell Southern from Hawrami.

## Files

- [`ios/EveryKurdishVoice/DialectDetector.swift`](../../ios/EveryKurdishVoice/DialectDetector.swift): `pick([Variety: Heard]) -> Variety`. Foundation only.
- [`tests/main.swift`](tests/main.swift): one test per variety. Run it from the repo root:

```bash
swiftc -O ios/EveryKurdishVoice/DialectDetector.swift ios/EveryKurdishVoice/LanguageSettings.swift .scratch/dialect/tests/main.swift -o /tmp/dt && /tmp/dt && /tmp/dt heldout
```

- [`decode_all.py`](decode_all.py) produces [`live-output.json`](live-output.json) and [`heldout-live.json`](heldout-live.json): the live Sorani model's text and confidence.
- [`whisper_all.py`](whisper_all.py) produces [`whisper-output.json`](whisper-output.json) and [`heldout-whisper.json`](heldout-whisper.json): the specialists' output, from the app's models.
- [`heldout.py`](heldout.py): picks the held-out clips.
- [`wiring/main.swift`](wiring/main.swift): app wiring checks.
- [`southern-list/`](southern-list/): DOLMA train word counts and the tuning grid.
