#!/usr/bin/env python3
"""Build ekv-sorani-160.ipynb: today's fine-tuned live Sorani model, fine-tuned again at a 160 ms chunk.

Starts from ekv-sorani-live's best.pt (attached as a kernel source), ~2.5 GPU hours, FLEURS ckb train only;
FLEURS test stays held out. Launch only if 160 ms CER is more than 0.5 points worse than 320 ms."""
import json
from pathlib import Path

here = Path(__file__).parent
script = (here.parent / "ekv_finetune.py").read_text()
code = lambda src: {"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": src}
cells = [
    code("!pip -q install kaldi-native-fbank onnx onnxruntime sentencepiece soundfile"),
    code("%%writefile ekv_finetune.py\n" + script),
    code("import glob; init = glob.glob('/kaggle/input/**/best.pt', recursive=True)[0]; print(init)\n"
         "!python ekv_finetune.py --work /kaggle/working --chunk 8 --init {init} --epochs 3 --lr 5e-5 --hours 2.2"),
]
nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
                                   "language_info": {"name": "python"},
                                   "kaggle": {"accelerator": "gpu", "isInternetEnabled": True}},
      "nbformat": 4, "nbformat_minor": 5}
(here / "ekv-sorani-160.ipynb").write_text(json.dumps(nb, ensure_ascii=False, indent=1))
print("wrote ekv-sorani-160.ipynb")
