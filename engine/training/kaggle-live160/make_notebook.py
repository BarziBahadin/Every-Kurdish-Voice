#!/usr/bin/env python3
"""Build ekv-live160.ipynb from ../ekv_finetune.py, ../ekv_train160.py and ../holdout.json (single sources)."""
import json
from pathlib import Path

here = Path(__file__).parent


def code(src):
    return {"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": src}


cells = [
    {"cell_type": "markdown", "metadata": {}, "source":
     "# Every Kurdish Voice · our own live model (160 ms, four varieties)\n\n"
     "Needs **GPU** and **Internet**. One run trains for about 10 hours, then exports `ekv-live160.zip` "
     "(Output tab). To continue training, add this notebook's previous output as an input and run again.\n\n"
     "Base: desh2608 Zipformer (Apache-2.0). Data: FLEURS Sorani, FLEURS-Kobani, DOLMA-speech, hawrami_speech "
     "(CC BY 4.0); Common Voice (CC0) joins automatically when attached as a dataset. Public test clips are kept out."},
    code("!pip -q install kaldi-native-fbank onnx onnxruntime sentencepiece soundfile"),
    code("%%writefile ekv_finetune.py\n" + (here.parent / "ekv_finetune.py").read_text()),
    code("%%writefile ekv_train160.py\n" + (here.parent / "ekv_train160.py").read_text()),
    code("%%writefile holdout.json\n" + (here.parent / "holdout.json").read_text()),
    code("!PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True python ekv_train160.py --work /kaggle/working"),
]
nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
                                   "language_info": {"name": "python"},
                                   "kaggle": {"accelerator": "gpu", "isInternetEnabled": True}},
      "nbformat": 4, "nbformat_minor": 5}
(here / "ekv-live160.ipynb").write_text(json.dumps(nb, ensure_ascii=False, indent=1))
print("wrote ekv-live160.ipynb")
