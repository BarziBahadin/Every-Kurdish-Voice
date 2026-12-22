# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
# Copy of .scratch/public-test/run.py (main checkout) with env BP (blank penalty) and PRIME (ms of leading silence).
#!/usr/bin/env python3
"""Transcribe public Kurdish test sets on the Mac with the app's own models and settings,
writing results JSON for evals/asr/score.py (score-transcripts skill).

Usage (from .scratch/, with live-sorani/local/venv/bin/python -I):
  public-test/run.py fleurs-live  [onnx_dir] [out.json]   # live Sorani, 320 ms streaming, greedy
  public-test/run.py fleurs-ctc                           # OmniASR CTC v2 FP16, as OmniASRBridge.mm
  public-test/run.py whisper <set>                        # set: southern | dolma-hawrami | hawrami-speech | kobani
Audio from .scratch/test-audio (owner's public download, 14 Dec 2026). Converted clips are cached
in public-test/local/ (git-ignored).
"""
import io
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import numpy as np
BP = float(os.environ.get("BP", "0"))
PRIME = int(os.environ.get("PRIME", "0")) * 16
import soundfile as sf

S = Path(__file__).resolve().parents[5] / ".scratch"
AUDIO = S / "test-audio"
LOCAL = S / "public-test" / "local"
WHISPER_CLI = S / "offline-whisper/local/build/bin/whisper-cli"
WHISPER = {  # the app's files and decoder tokens (docs/handoff/Notices.md, HawramiTranscriber.swift)
    "southern": (S / "offline-whisper/local/whisper-small-me/q5_1.bin", "nl"),
    "dolma-hawrami": (S.parent / "EveryKurdishVoice/LocalAssets/hawrami-base.bin", "fa"),
    "hawrami-speech": (S.parent / "EveryKurdishVoice/LocalAssets/hawrami-base.bin", "fa"),
    "kobani": (S / "offline-whisper/local/whisper-small-kurmanji-v10/q5_1.bin", "tr"),
}
SETS = {
    "southern": (["dolma-speech/southern_kurdish_test-00000-of-00001.parquet"], "sentence"),
    "dolma-hawrami": (["dolma-speech/hawrami_test-00000-of-00001.parquet"], "sentence"),
    "hawrami-speech": (["hawrami-speech/test-00000-of-00001.parquet"], "sentence"),
    "kobani": (["fleurs-kobani/test-00000-of-00002.parquet", "fleurs-kobani/test-00001-of-00002.parquet"], "kurdish"),
}


def to16k(data: bytes, name: str) -> np.ndarray:
    audio, sr = sf.read(io.BytesIO(data), dtype="float32", always_2d=True)
    if sr == 16000:
        return audio.mean(1)
    with tempfile.TemporaryDirectory() as d:  # macOS afconvert: mono 16 kHz PCM16
        src, dst = Path(d) / name, Path(d) / "out.wav"
        src.write_bytes(data)
        subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1", str(src), str(dst)], check=True)
        audio, sr = sf.read(dst, dtype="float32")
    assert sr == 16000
    return audio


def parquet_clips(key):
    import pyarrow.parquet as pq
    files, text_col = SETS[key]
    out_dir = LOCAL / key
    out_dir.mkdir(parents=True, exist_ok=True)
    clips = []
    for f in files:
        for i, r in enumerate(pq.read_table(AUDIO / f).to_pylist()):
            name = Path(r["audio"]["path"]).stem
            wav = out_dir / f"{name}.wav"
            if not wav.exists():
                sf.write(wav, to16k(r["audio"]["bytes"], Path(r["audio"]["path"]).name), 16000, subtype="PCM_16")
            clips.append({"id": str(r.get("id") or name), "file": wav.name, "speaker": r.get("speaker_id"),
                          "reference": r[text_col], "wav": wav})
    return clips


def fleurs_clips():
    rows = [line.split("\t") for line in (AUDIO / "fleurs-ckb/test.tsv").read_text().splitlines()]
    clips = [{"id": r[0], "file": r[1], "reference": r[2], "speaker": None, "row": i,
              "wav": AUDIO / "fleurs-ckb/extracted/test" / r[1]} for i, r in enumerate(rows)]
    k, n = map(int, os.environ.get("SHARD", "0/1").split("/"))  # SHARD=k/n: every n-th clip from k
    return clips[k::n]


def run_whisper(key):
    model, token = WHISPER[key]
    clips = parquet_clips(key)
    pad_dir = LOCAL / key / "padded"
    pad_dir.mkdir(exist_ok=True)
    inputs = []
    for c in clips:  # the app pads to 16,320 samples (whisper.cpp skips <=100 mel frames)
        audio, _ = sf.read(c["wav"], dtype="float32")
        if len(audio) < 16_320:
            p = pad_dir / c["file"]
            sf.write(p, np.pad(audio, (0, 16_320 - len(audio))), 16000, subtype="PCM_16")
            c["wav"] = p
        inputs.append(c["wav"])
    t0 = time.perf_counter()
    for i in range(0, len(inputs), 50):
        batch = [str(p) for p in inputs[i:i + 50] if not Path(str(p) + ".txt").exists()]
        if batch:  # greedy, no context, no timestamps: as HawramiTranscriber.swift
            cmd = [str(WHISPER_CLI), "-m", str(model), "-l", token, "-bs", "1", "-mc", "0", "-nt", "-np",
                   "-t", "4", "-otxt"]
            for b in batch:
                cmd += ["-f", b]
            subprocess.run(cmd, check=True, capture_output=True)
        print(f"{key}: {min(i + 50, len(inputs))}/{len(inputs)}", flush=True)
    for c in clips:
        c["prediction"] = Path(str(c["wav"]) + ".txt").read_text().strip()
    return clips, time.perf_counter() - t0, f"{model.parent.name}/{model.name}, token {token}, greedy, Metal"


def run_ctc():
    import onnxruntime as ort
    d = S / "omniasr-evaluation/local/ctc/fp16"
    sess = ort.InferenceSession(str(d / "model.onnx"), providers=["CPUExecutionProvider"])
    pieces = json.loads((S.parent / "EveryKurdishVoice/omniasr-ctc-v2-token-pieces.json").read_text())
    clips = fleurs_clips()
    t0 = time.perf_counter()
    for n, c in enumerate(clips):
        a, _ = sf.read(c["wav"], dtype="float32")
        a = a - a.mean()
        a = (a / np.sqrt((a.astype(np.float64) ** 2).mean() + 1e-5)).astype(np.float32)
        logits = sess.run(["logits"], {"audio": a[None]})[0][0]
        best, prev, toks = logits.argmax(-1), -1, []
        for t in best:  # collapse repeats, then drop blank (0)
            if t != 0 and t != prev:
                toks.append(int(t))
            prev = t
        c["prediction"] = "".join(pieces[t] for t in toks).strip()
        if n % 100 == 0:
            print(f"ctc {n}/{len(clips)}", flush=True)
    return clips, time.perf_counter() - t0, "EmreAkgul/omniASR-CTC-300M-v2-ONNX FP16 (app file), greedy CTC, CPU"


def run_live(onnx_dir):
    sys.path.insert(0, str(S / "live-sorani"))
    import onnxruntime as ort
    from mac_check import fbank_opts, session
    import kaldi_native_fbank as knf
    d = Path(onnx_dir)
    enc, dec, joi = (session(d / f"{n}.int8.onnx") if (d / f"{n}.int8.onnx").exists() else session(d / f"{n}.onnx")
                     for n in ("encoder", "decoder", "joiner"))
    md = enc.get_modelmeta().custom_metadata_map
    T, shift = int(md["T"]), int(md["decode_chunk_len"])
    tokens = dict(l.rsplit(" ", 1)[::-1] for l in (d / "tokens.txt").read_text().splitlines())
    ctx = int(dec.get_modelmeta().custom_metadata_map["context_size"])
    clips = fleurs_clips()
    t0 = time.perf_counter()
    for n, c in enumerate(clips):
        a, _ = sf.read(c["wav"], dtype="float32")
        fb = knf.OnlineFbank(fbank_opts())
        fb.accept_waveform(16000, [0.0] * PRIME + a.tolist()); fb.accept_waveform(16000, [0.0] * 8000); fb.input_finished()
        states = {i.name: np.zeros([s if isinstance(s, int) else 1 for s in i.shape],
                                   dtype=np.int64 if "int64" in i.type else np.float32) for i in enc.get_inputs()[1:]}
        hyp = [0] * ctx
        dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
        done, first = 0, None
        # Speech start: first 10 ms frame louder than SilenceGate's threshold (RMS 80 on the Int16 scale).
        rms = np.sqrt(np.mean((a[: len(a) // 160 * 160].reshape(-1, 160) * 32768) ** 2, axis=1))
        onset_ms = 10 * int(np.argmax(rms > 80))
        while fb.num_frames_ready - done >= T:
            tic = time.perf_counter()
            x = np.stack([fb.get_frame(done + i) for i in range(T)])[None].astype(np.float32)
            o = enc.run(None, {"x": x, **states})
            states = dict(zip(states, o[1:]))
            for frame in o[0][0]:
                lg = joi.run(None, {"encoder_out": frame[None], "decoder_out": dout})[0][0]; lg[0] -= BP; tok = int(lg.argmax())
                if tok:
                    hyp.append(tok)
                    dout = dec.run(None, {"y": np.array([hyp[-ctx:]], dtype=np.int64)})[0]
            if first is None and len(hyp) > ctx:
                # Audio needed for this chunk (last frame's window ends 25 ms after its start) + compute.
                first = (done + T - 1) * 10 + 25 - PRIME // 16 - onset_ms + 1000 * (time.perf_counter() - tic)
            done += shift
        c["first_word_ms"] = None if first is None else round(first)
        c["prediction"] = "".join(tokens[str(t)] for t in hyp[ctx:]).replace("▁", " ").strip()
        if n % 100 == 0:
            print(f"live {n}/{len(clips)}", flush=True)
    return clips, time.perf_counter() - t0, f"live Sorani streaming ({d.name}), {shift * 10} ms, greedy, INT8"


def main():
    mode = sys.argv[1]
    if mode == "whisper":
        key = sys.argv[2]
        clips, secs, model = run_whisper(key)
        out = S / f"public-test/{key}-whisper.json"
    elif mode == "fleurs-ctc":
        clips, secs, model = run_ctc()
        key, out = "fleurs-ckb-test", S / "public-test/fleurs-test-ctc.json"
    else:
        onnx_dir = sys.argv[2] if len(sys.argv) > 2 else S / "live-sorani/local/onnx"
        clips, secs, model = run_live(onnx_dir)
        key = "fleurs-ckb-test"
        out = Path(sys.argv[3]) if len(sys.argv) > 3 else S / "public-test/fleurs-test-live.json"
    audio = sum(sf.info(c["wav"]).frames for c in clips) / 16000
    for c in clips:
        c["wav"] = str(Path(c["wav"]).relative_to(S))
    out.write_text(json.dumps({"set": key, "model": model, "device": "M1 Mac (not the iPhone)",
                               "date": time.strftime("%Y-%m-%d"), "audio_seconds": round(audio, 1),
                               "rtf": round(secs / audio, 3), "clips": clips}, ensure_ascii=False, indent=1))
    print("wrote", out)


if __name__ == "__main__":
    main()
