"""Append digital silence for controlled endpoint checks on the two short tails."""
import hashlib
import json
import wave
from pathlib import Path

root = Path(__file__).resolve().parent
marks = json.loads((root / "speech-marks.json").read_text())
for clip in json.loads((root / "paced-inputs.json").read_text()):
    if clip["folder"] != "bundle":
        continue
    source, = (root.parents[1] / "EveryKurdishVoice").rglob(clip["file"])
    raw = source.read_bytes()
    assert hashlib.sha256(raw).hexdigest() == clip["sha256"]
    pcm = raw[44:]  # Preserve the four samples beyond the bundled RIFF size.
    assert raw[36:40] == b"data" and len(pcm) == 2 * clip["frames"]
    mark = marks[clip["sha256"]]
    extra = mark["end"] + 12800 - clip["frames"]
    assert extra > 0
    output = root / "conditions-audio" / f"hawrami-{mark['id']}-tail800.wav"
    with wave.open(str(output), "wb") as wav:
        wav.setparams((1, 2, 16000, 0, "NONE", ""))
        wav.writeframes(pcm + bytes(extra * 2))
    with wave.open(str(output)) as wav:
        assert wav.getnframes() == mark["end"] + 12800
        assert wav.readframes(clip["frames"]) == pcm
        assert wav.readframes(extra) == bytes(extra * 2)
    print(output.name, extra, hashlib.sha256(output.read_bytes()).hexdigest())
