#!/usr/bin/env python3
"""Build ekv-kurmanji.ipynb: a short check of every stage, then the real run. Stops if the check fails."""
import json
from pathlib import Path

here = Path(__file__).parent
script = (here.parent / "ekv_kurmanji.py").read_text()
code = lambda src: {"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": src}
run = ("import subprocess, sys\n"
       "def run(*a):\n"
       "    p = subprocess.Popen([sys.executable, '-u', 'ekv_kurmanji.py', *a], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)\n"
       "    for line in p.stdout: print(line, end='', flush=True)\n"
       "    assert p.wait() == 0, 'failed'\n")
cells = [code("%%writefile ekv_kurmanji.py\n" + script),
         code(run + "run('--smoke', '--work', '/tmp/smoke')"),
         code("run('--hours', '5')")]
nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
                                   "language_info": {"name": "python"},
                                   "kaggle": {"accelerator": "gpu", "isInternetEnabled": True}},
      "nbformat": 4, "nbformat_minor": 5}
(here / "ekv-kurmanji.ipynb").write_text(json.dumps(nb, ensure_ascii=False, indent=1))
print("wrote ekv-kurmanji.ipynb")
