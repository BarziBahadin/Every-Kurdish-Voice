# Live Sorani text on the iPhone · 14 December 2026

The model is [Amin-khattab/sorani-zipformer2-streaming](https://huggingface.co/Amin-khattab/sorani-zipformer2-streaming) @ `020d828`. Its weights have no licence, so this is research and testing use only, at the owner's direction (2026-12-14). It's a 66M Zipformer2 that steps 320 ms at a time and keeps 2.56 s of left context.

- **Conversion:** [`export_onnx.py`](export_onnx.py) rebuilds the model from icefall source at `3f848bb`. Its output matches the TorchScript release to within 1.07e-06. It then exports the sherpa-onnx layout. The INT8 encoder is 70.5 MB.
- **Mac check:** [`mac_check.py`](mac_check.py) decodes 20 FLEURS Sorani dev clips with 320 ms streaming and greedy search.

  | Version | CER | WER |
  | --- | ---: | ---: |
  | FP32 | 10.73% | 36.50% |
  | INT8 | 10.65% | 36.98% |

  For comparison, the current final-only OmniASR CTC gets 8.51% CER on the same clips.
- **iPhone 17 Pro Max**, iOS 27.2.1, Debug build, INT8, `--live-replay`. Three FLEURS dev clips were played at real-time pace:

  | Clip | Length | Final text after clip end | Time spent decoding | Real-time factor | Peak memory |
  | --- | ---: | ---: | ---: | ---: | ---: |
  | 10597422955130323492 | 6.8 s | 47 ms | 761 ms | 0.119 | 227 MB |
  | 10708002182179586505 | 10.2 s | 45 ms | 1,149 ms | 0.117 | 227 MB |
  | 10376614085066511744 | 16.0 s | 46 ms | 1,869 ms | 0.120 | 227 MB |

  - The live text was the same as decoding the whole file, and the feed had 0 holes, repeats or drops. There were 76 live text updates in total.
  - The final text arrives ~45 ms after speech ends, well inside the 800 ms target.
  - **Two valid runs** ([run 1](iphone-live-replay-1.txt), [run 2](iphone-live-replay-2.txt)):
    - The final texts are identical, with the same 76 live updates.
    - Final latency: run 1 was 45–47 ms, run 2 was 42–47 ms.
    - RTF was 0.117–0.120 and peak memory 225–227 MB.
    - Earlier reruns had been killed because another session was installing its own build on the phone.
- **Not measured yet:** first-word latency against the reference, the live microphone path, and the 3 s pause. The replay test skips the pause logic, so the pause needs a person speaking Kurdish into the phone.

## Accuracy gap, Mac (14 Dec)

All rows are on the same 20 FLEURS Sorani dev clips, scored with `evals/asr/score.py`.

| Setup | CER | WER | Speed (× real time) |
| --- | ---: | ---: | ---: |
| Live model, INT8, greedy | 10.65% | **36.98%** | 0.04–0.08 Mac, 0.12 iPhone |
| Live model, INT8, beam 4 ([`mac-int8-beam4.json`](mac-int8-beam4.json)) | 10.58% | 35.52% | 0.18 Mac (4× slower) |
| Live model, with Arabic ك/ي folded to Kurdish ک/ی | 10.42% | — | — |
| OmniASR CTC, final only (iPhone, 2026-12-13) | **8.51%** | 47.20% | 1.6 s per 5.5 s clip, 1.5 GB peak |

- **The two models win on different measures.** The live model gets about 10 fewer words wrong per 100 (37% vs 47%). The CTC model gets fewer characters wrong. So the "gap" is in spelling detail, not whole words.
- **Beam search isn't worth it:** it improves CER by 0.07 points and is 4× slower.
- **The letter mismatch isn't the cause:** folding ك/ي changes CER by only 0.2 points.
- **Rejected: a CTC second pass for the final text.** It would add about 1.6 s and 1.5 GB to each final, against the 800 ms target and the 227 MB the live model uses.
- **Spelling pass: no gain, not kept** ([`spell_check.py`](spell_check.py), 14 Dec):
  - The app's `Spelling.normalize` leaves CER at 10.65%. It only maps ي/ك to ی/ک, and the model already writes Kurdish letters.
  - Replacing an unknown word with the single dictionary word one edit away makes it worse: 11.07%. The Sorani dictionary has only 1,423 words.
  - With no training, the rest of the gap is the model itself on FLEURS news-style speech.

## End-of-speech pause

As of 14 Dec, a recording ends after **3 s** of quiet (`SpeechWindow.endPause`). It was 1.2 s. The owner asked for this so older speakers can pause. Live words still update during the pause. Final text therefore lands about 3 s after the last word, which is a deliberate trade against the 800 ms target.
