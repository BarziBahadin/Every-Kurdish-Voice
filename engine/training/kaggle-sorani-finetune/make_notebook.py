#!/usr/bin/env python3
"""Build ekv-sorani-live.ipynb from ekv_finetune.py (the script is the single source)."""
import json
from pathlib import Path

here = Path(__file__).parent
script = (here.parent / "ekv_finetune.py").read_text()


def code(src):
    return {"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": src}


def md(src):
    return {"cell_type": "markdown", "metadata": {}, "source": src}


cells = [
    md("# Every Kurdish Voice · live Sorani fine-tune\n\n"
       "Needs **GPU** and **Internet** turned on (Settings, right side). Press **Save Version → Save & Run All**, "
       "then come back in about 6–10 hours. The result is `ekv-sorani-live.zip` in the **Output** tab.\n\n"
       "It downloads the live Sorani model and Google FLEURS Sorani (CC BY 4.0), measures accuracy, "
       "fine-tunes, keeps the best version, and exports the files the iPhone app needs."),
    code("!pip -q install kaldi-native-fbank onnx onnxruntime sentencepiece soundfile"),
    code("%%writefile ekv_finetune.py\n" + script),
    code("!python ekv_finetune.py --work /kaggle/working"),
]
nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
                                   "language_info": {"name": "python"},
                                   "kaggle": {"accelerator": "gpu", "isInternetEnabled": True}},
      "nbformat": 4, "nbformat_minor": 5}
(here / "ekv-sorani-live.ipynb").write_text(json.dumps(nb, ensure_ascii=False, indent=1))
print("wrote ekv-sorani-live.ipynb")
