"""Build today's speed file (bench JSON) for challenge.py from saved iPhone results.

Usage, from the main checkout's root:
  .scratch/live-sorani/local/venv/bin/python -I <this file> > bench.json

- Sorani (live model, --live-replay logs, 3 FLEURS dev clips, 2 runs):
  first word = first live text - (replay start + speech onset); onset is the first 10 ms frame
  louder than 10% of the clip's loudest frame. Final = final text - replay end. RTF from EKV_LIVE_COST.
- Kurmanji, Southern (Whisper, iPhone JSONs): final = median decode time after the clip ends;
  RTF = total decode time / total audio. First word is not measured on the phone, so it is left out.
- Hawrami: no iPhone timing yet.
"""
import json, re, statistics
from pathlib import Path
import numpy as np
import soundfile as sf

ROOT = Path.cwd()
LIVE = ROOT / ".scratch/live-sorani"
DEV = ROOT / ".scratch/omniasr-evaluation"
WHISPER = ROOT / ".scratch/offline-whisper"
SR = 16000


def onset_s(wav):
    x, _ = sf.read(wav, dtype="float32")
    rms = np.sqrt((x[: len(x) // 160 * 160].reshape(-1, 160) ** 2).mean(axis=1))
    return int(np.argmax(rms > 0.1 * rms.max())) * 0.01


def field(line, name):
    return re.search(rf"\b{name}=(\S*)", line).group(1)


def sorani():
    refs = {Path(c["file"]).name: c["reference"] for c in json.loads((DEV / "sorani-dev.json").read_text())["clips"]}
    first, final, rtf, checks = [], [], [], []
    for log in sorted(LIVE.glob("iphone-live-replay-*.txt")):
        lines = log.read_text(errors="replace").splitlines()
        for end in [l for l in lines if l.startswith("EKV_LIVE_FINAL")]:
            name = field(end, "file")
            text = next(l for l in lines if l.startswith(f"EKV_LIVE_TEXT file={name} "))
            onset = onset_s(DEV / "local/sorani-dev" / name)
            first.append((int(field(text, "timeNs")) - int(field(end, "originNs"))) / 1e6 - onset * 1000)
            final.append((int(field(end, "finalNs")) - int(field(end, "replayEndNs"))) / 1e6)
            said, want = text.split("text=", 1)[1].split()[0], refs[name].split()[0]
            checks.append(f"{log.name} {name}: first word {said!r}, reference starts {want!r}")
        rtf += [float(field(l, "rtf")) for l in lines if l.startswith("EKV_LIVE_COST")]
    return {"first_word_ms": statistics.median(first), "final_ms": statistics.median(final), "rtf": max(rtf),
            "source": "live replay on iPhone 17 Pro Max, 3 FLEURS ckb dev clips x 2 runs; median ms, worst RTF",
            "checks": checks}


def whisper(clips, seconds_of):
    decode = [c["seconds"] for c in clips]
    return {"final_ms": statistics.median(decode) * 1000, "rtf": sum(decode) / sum(map(seconds_of, clips))}


def main():
    k = json.loads((WHISPER / "kurmanji-iphone.json").read_text())
    frames = {i["file"]: i["frames"] for i in k["inputs"]}
    kurmanji = whisper(k["runs"]["Kurmanji Whisper Q5_1 Metal requested tr"]["clips"], lambda c: frames[c["file"]] / SR)
    kurmanji["source"] = f"{k['device']}, {k['date']}, 20 FLEURS-Kobani dev clips, Metal, token tr; median decode after clip end"
    g = json.loads((WHISPER / "regions-iphone.json").read_text())
    frames = {i["file"]: i["frames"] for i in g["inputs"] if i["variety"] == "Southern"}
    southern = whisper(g["results"]["installed"]["selected-Southern"]["clips"], lambda c: frames[c["file"]] / SR)
    southern["source"] = f"{g['device']}, {g['date']}, 73 DOLMA Southern test clips, installed mes_nl; median decode after clip end"
    print(json.dumps({"device": "iPhone 17 Pro Max (owner's), iOS 27.2.1, Debug builds",
                      "varieties": {"Sorani": sorani(), "Kurmanji": kurmanji, "Southern": southern,
                                    "Hawrami": {"source": "not measured on the iPhone yet"}}},
                     ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()
