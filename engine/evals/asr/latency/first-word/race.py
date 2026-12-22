# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Simulate FirstWordRace on the 922 FLEURS ckb test clips from two runs: A (plain) and B (80 ms of silence first).
Usage: race922.py A.json B.json out.json"""
import json, sys, numpy as np, soundfile as sf
from pathlib import Path
S = str(Path(__file__).resolve().parents[5] / '.scratch') + '/'
A = json.load(open(sys.argv[1])); B = json.load(open(sys.argv[2]))
bmap = {c['file']: c for c in B['clips']}
out = dict(A); clips = []; fwA = []; fwR = []; wins = 0; excl = 0
for a in A['clips']:
    b = bmap[a['file']]
    w = a['wav'] if a['wav'].startswith('/') else S + a['wav']
    x, _ = sf.read(w, dtype='float32')
    r = np.sqrt(np.mean((x[:len(x)//160*160].reshape(-1, 160) * 32768) ** 2, axis=1))
    on80 = 10 * int(np.argmax(r > 80)); on = 10 * int(np.argmax(r > 220))
    ta = a['first_word_ms'] + on80 if a['first_word_ms'] is not None else 1e9
    tb = b['first_word_ms'] + on80 if b['first_word_ms'] is not None else 1e9
    win = b if (tb < ta and tb <= 5000) else a
    wins += win is b
    clips.append({**a, 'prediction': win['prediction']})
    if on >= 50:
        fwA.append(ta - on); fwR.append(min(ta, tb) if min(ta, tb) <= 5000 else ta); fwR[-1] -= on
    else: excl += 1
out['clips'] = clips; out['model'] += ' + FirstWordRace (second stream +80 ms)'
json.dump(out, open(sys.argv[3], 'w'), ensure_ascii=False, indent=1)
for name, f in (('A', fwA), ('race', fwR)):
    f = np.array(f); print(name, 'n', len(f), 'excl', excl, 'median', np.median(f), 'p95', np.percentile(f, 95), '<=300', round((f <= 300).mean(), 3))
print('B won', wins, 'of', len(clips))
