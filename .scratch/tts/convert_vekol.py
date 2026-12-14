"""Make the Vekol Sorani Piper voice loadable by sherpa-onnx (character frontend).

Usage: python3 -I convert_vekol.py <dir with model.onnx and model.onnx.json> <out dir>
Writes <out>/model.onnx (with sherpa-onnx metadata) and <out>/tokens.txt.
Needs the `onnx` Python package. Unverified until a WAV is heard.
"""
import json
import sys
from pathlib import Path

import onnx

src, out = Path(sys.argv[1]), Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
config = json.loads((src / "model.onnx.json").read_text(encoding="utf-8"))

# Piper maps each character to a list of ids; sherpa-onnx wants "char id" per line.
lines = []
for char, ids in config["phoneme_id_map"].items():
    if char == "\n":
        continue
    lines.append(f"{' ' if char == ' ' else char} {ids[0]}")
(out / "tokens.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")

model = onnx.load(src / "model.onnx")
meta = {
    "model_type": "vits",
    "comment": "piper",
    "frontend": "characters",
    # Piper input is ^ _ c _ c _ ... $ : pad 0 between characters, bos 1, eos 2.
    "add_blank": "1",
    "blank_id": "0",
    "pad_id": "0",
    "use_eos_bos": "1",
    "bos_id": str(config["phoneme_id_map"]["^"][0]),
    "eos_id": str(config["phoneme_id_map"]["$"][0]),
    "language": "Central Kurdish",
    "n_speakers": str(config.get("num_speakers", 1)),
    "sample_rate": str(config["audio"]["sample_rate"]),
    "punctuation": " ".join(c for c in ".,?!؟،;:" if c in config["phoneme_id_map"]),
}
del model.metadata_props[:]
for key, value in meta.items():
    model.metadata_props.add(key=key, value=value)
onnx.save(model, out / "model.onnx")
print(json.dumps(meta, ensure_ascii=False))
