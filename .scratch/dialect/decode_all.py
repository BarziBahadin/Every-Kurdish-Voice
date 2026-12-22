#!/usr/bin/env python3
# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Run the live Sorani model (INT8, 320 ms streaming, greedy, as on the phone) over the dev clips
of every variety and save what it writes, for DialectDetector to be measured on.

Usage (repo root of the main checkout, where the git-ignored clips live):
  .scratch/live-sorani/local/venv/bin/python -I <worktree>/.scratch/dialect/decode_all.py <main checkout> out.json [manifest.json]
With a manifest (from heldout.py), decodes those clips instead of the dev clips.
"""
import json, sys
from pathlib import Path
import numpy as np, soundfile as sf

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "live-sorani"))
import mac_check as mc  # noqa: E402
import kaldi_native_fbank as knf  # noqa: E402

def clips(root):
    s = root / ".scratch"
    for c in json.loads((s / "omniasr-evaluation/sorani-dev.json").read_text())["clips"]:
        yield "Sorani", "FLEURS", s / "omniasr-evaluation/local/sorani-dev" / c["file"], c["reference"]
    # FLEURS-Kobani dev: manifest.json lists all 20 (references.json has only 3 rows).
    for c in json.loads((s / "offline-whisper/local/kurmanji/manifest.json").read_text()):
        yield "Kurmanji", "FLEURS-Kobani", s / "offline-whisper/local/kurmanji/kurmanji-dev" / c["file"], c["reference"]
    for c in json.loads((s / "offline-whisper/local/regions/manifest.json").read_text()):
        v = {"Bakur": "Kurmanji", "Badini": "Badini", "Southern": "Southern"}[c["variety"]]
        yield v, c["label"], s / "offline-whisper/local/regions/fixtures" / c["file"], c["reference"]
    for c in json.loads((s / "offline-whisper/local/regions/more.json").read_text()):
        yield "Southern", c["label"], s / "offline-whisper/local/regions/more" / c["file"], c["reference"]
    for c in json.loads((s / "kurdish-dictation-day-two/downloads/dev/manifest.json").read_text()):
        yield "Hawrami", "DOLMA", s / "kurdish-dictation-day-two/downloads/dev" / f"{c['name']}.wav", c["reference"]

def main(root, out, manifest=None):
    d = Path(root) / ".scratch/live-sorani/local/onnx"
    enc, dec, joi = (mc.session(d / f"{n}.int8.onnx") for n in ("encoder", "decoder", "joiner"))
    meta = enc.get_modelmeta().custom_metadata_map
    T, shift = int(meta["T"]), int(meta["decode_chunk_len"])
    tokens = dict(l.rsplit(" ", 1)[::-1] for l in (d / "tokens.txt").read_text().splitlines())
    ctx = int(dec.get_modelmeta().custom_metadata_map["context_size"])
    rows = []
    todo = ([(c["variety"], c["source"], Path(c["file"]), c["reference"]) for c in json.loads(Path(manifest).read_text())]
            if manifest else clips(Path(root)))
    for variety, source, path, ref in todo:
        audio, sr = sf.read(path, dtype="float32")
        assert sr == 16000, path
        fb = knf.OnlineFbank(mc.fbank_opts())
        fb.accept_waveform(16000, audio.tolist() + [0.0] * 8000)
        fb.input_finished()
        states = {i.name: np.zeros([x if isinstance(x, int) else 1 for x in i.shape],
                                   dtype=np.int64 if "int64" in i.type else np.float32) for i in enc.get_inputs()[1:]}
        hyp, done, logps, blanks = [0] * ctx, 0, [], []
        dout = dec.run(None, {"y": np.array([hyp[-ctx:]], np.int64)})[0]
        while fb.num_frames_ready - done >= T:
            x = np.stack([fb.get_frame(done + i) for i in range(T)])[None].astype(np.float32)
            outs = enc.run(None, {"x": x, **states})
            states = dict(zip(states, outs[1:]))
            done += shift
            for frame in outs[0][0]:
                lp = mc.log_softmax(joi.run(None, {"encoder_out": frame[None], "decoder_out": dout})[0])[0]
                tok = int(lp.argmax())
                blanks.append(float(np.exp(lp[0])))
                if tok:
                    logps.append(float(lp[tok]))
                    hyp.append(tok)
                    dout = dec.run(None, {"y": np.array([hyp[-ctx:]], np.int64)})[0]
        text = "".join(tokens[str(t)] for t in hyp[ctx:]).replace("▁", " ").strip()
        rows.append({"variety": variety, "source": source, "file": str(path.relative_to(root)) if path.is_relative_to(root) else str(path),
                     "seconds": round(len(audio) / 16000, 2), "reference": ref, "live": text,
                     # Confidence: Sorani speech gives sure tokens; other varieties give unsure ones.
                     "mean_logp": round(float(np.mean(logps)), 4) if logps else None,
                     "blank": round(float(np.mean(blanks)), 4)})
        print(variety, "|", text[:70], flush=True)
    Path(out).write_text(json.dumps(rows, ensure_ascii=False, indent=1))

if __name__ == "__main__":
    main(*sys.argv[1:4])
