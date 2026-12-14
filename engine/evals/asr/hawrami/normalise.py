"""Hawrami spelling normalisation for scoring, applied to reference and prediction alike.

Usage: python3 normalise.py OUTPUTS.json   (prints CER at each level)

A, encoding: the same letter or no letter at all, written with different code points:
   Arabic ك/ي/ى → Kurdish ک/ی; format marks (LRM, ZWNJ, …) removed.
B, spelling (fair, recommended): one Hawrami vowel, three written conventions.
   hawrami_speech writes the central vowels with a sukun (یْ, وْ); the app's Hawrami model
   writes ۍ/ې and ۊ; ۋ is the model's variant of و. These are folded to ۍ, ۊ and و.
   The vowels stay distinct from ێ and ۆ, so no real error is hidden.
C, reduced (upper bound only, NOT fair): also folds ۍ→ێ and ۊ→ۆ, DOLMA's reduced alphabet.
   It merges distinct Hawrami vowels, so it hides real errors.
"""
import json,sys,unicodedata
from pathlib import Path; sys.path.insert(0,str(Path(__file__).resolve().parent.parent)); from score import normalize, distance
def encoding(t):  # A: same letter, different code point; invisible marks
    t=t.replace('ك','ک').replace('ي','ی').replace('ى','ی')
    return ''.join(c for c in t if unicodedata.category(c)!='Cf')
def spelling(t):  # B: one Hawrami vowel, three spellings
    t=encoding(t)
    for a,b in [('یْ','ۍ'),('ې','ۍ'),('وْ','ۊ'),('ۋ','و')]: t=t.replace(a,b)
    return t
def reduced(t):  # C (upper bound only): DOLMA's reduced alphabet, merges distinct vowels
    t=spelling(t)
    for a,b in [('ۍ','ێ'),('ۊ','ۆ')]: t=t.replace(a,b)
    return t
def cer(clips,f,nospace=False):
    E=U=0
    for c in clips:
        r=normalize(f(c['reference'])); h=normalize(f(c.get('prediction') or ''))
        if nospace: r,h=r.replace(' ',''),h.replace(' ','')
        E+=distance(r,h); U+=len(r)
    return round(100*E/U,2)
data=json.load(open(sys.argv[1])); clips=data["varieties"]["Hawrami"]["clips"] if "varieties" in data else data["clips"]
for name,f in [('as scored',lambda t:t),('A encoding',encoding),('B spelling',spelling),('C reduced (upper bound)',reduced)]:
    print(f'{name:26} CER {cer(clips,f)}%   no-space {cer(clips,f,True)}%')
