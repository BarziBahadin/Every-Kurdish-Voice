"""Profile three fixed Sorani WAVs with the local Mac runner and macOS time."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from time import perf_counter

from run_sample import REVISION, ROOT

baseline = json.loads((ROOT / "sorani-dev.json").read_text())
assert baseline["revision"] == REVISION
clips = {c["id"]: c for c in baseline["clips"]}
selected = ["1545", "1511", "1620"]  # Shortest, median duration, longest.
env = dict(os.environ, HF_HUB_OFFLINE="1", PYTORCH_ENABLE_MPS_FALLBACK="1",
           DYLD_LIBRARY_PATH=str(ROOT / "local/venv/lib"))
out = ROOT / "sorani-timing.json"
report = dict(model=baseline["model"], revision=REVISION, device="Apple M1, 8 GiB, MPS",
              beam_size=1, language_prompt=None, fresh_process=True, trials=[])
for round_index in range(3):
    for clip_id in selected[round_index:] + selected[:round_index]:
        clip = clips[clip_id]
        wav = ROOT / "local/sorani-dev" / clip["file"]
        assert hashlib.sha256(wav.read_bytes()).hexdigest() == clip["sha256"]
        for dtype in (["bfloat16", "float16"] if round_index % 2 == 0 else ["float16", "bfloat16"]):
            trial = dict(clip_id=clip_id, sha256=clip["sha256"], dtype=dtype,
                         repetition=round_index + 1, audio_seconds=clip["frames"] / 16000)
            command = ["/usr/bin/time", "-lp", "/usr/bin/env",
                       "DYLD_LIBRARY_PATH=" + env["DYLD_LIBRARY_PATH"], sys.executable, str(ROOT / "run_sample.py"),
                       "--audio", str(wav), "--device", "mps", "--beam-size", "1", "--dtype", dtype]
            start = perf_counter()
            completed = subprocess.run(command, capture_output=True, text=True, env=env)
            trial["wall_seconds"] = round(perf_counter() - start, 3)
            if completed.returncode:
                trial["error"] = completed.stderr[-2500:]
            else:
                result = json.loads(completed.stdout)
                trial.update(result)
                trial["matches_baseline"] = result["prediction"] == clip["prediction"]
                trial["rtf"] = result["inference_ms"] / (1000 * trial["audio_seconds"])
                trial["peak_footprint_bytes"] = int(re.search(r"(\d+)\s+peak memory footprint", completed.stderr)[1])
            report["trials"].append(trial)
            out.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
            print(clip_id, dtype, trial.get("inference_ms"), trial.get("matches_baseline"),
                  trial["wall_seconds"], flush=True)
