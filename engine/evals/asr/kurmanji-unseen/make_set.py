#!/usr/bin/env python3
# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Kurmanji-unseen set: the WOWA Muş recordings (Bamberg fd-repo, CC BY 4.0, recorded 2014).

The WOWA PDFs print the Kurmanji text in a font whose code points are shifted by 29, so plain
copy-paste gives gibberish. This decodes the Kurmanji column (left of x≈300; even pages sit 24 pt
further right), joins each numbered utterance, drops [unclear] marks, and writes the frozen list.

Usage: python3 -I make_set.py <wowa_…_mus_A.pdf> > ../sets/kurmanji-unseen.tsv
(Only A: the B WAV and B PDF are different stories.)
The PDFs are in .scratch/test-audio/wowa/wowa__sources-pdf.zip (iran_kurdish_northern+mus/).
Needs pdftotext (poppler).
"""
import re, subprocess, sys, html, collections
CYR = dict(zip("стуфхцчшщъ", "0123456789"))
SPECIAL = {"½": "û", "¬": "ê", "°": "î", "ģ": "ş", "ġ": "ş", "©": "ç", "ک": "", "\x8c": "", "ڲ": "", "ࡆ": ""}
unknown = collections.Counter()
def dec(w):
    out = []
    for c in w:
        o = ord(c)
        if 3 <= o <= 99: out.append(chr(o + 29))
        elif c in SPECIAL: out.append(SPECIAL[c])
        else: unknown[c] += 1; out.append("�")
    return "".join(out)
def parse(pdf):
    t = subprocess.run(["pdftotext", "-bbox", pdf, "-"], capture_output=True, text=True).stdout
    utts, cur, sec = [], None, 0
    for page in t.split("<page ")[1:]:
        words = [(float(m[2]), float(m[1]), html.unescape(m[3])) for m in re.finditer(r'xMin="([0-9.]+)" yMin="([0-9.]+)"[^>]*>([^<]*)</word>', page)]
        nums = sorted((y, w, x) for y, x, w in words if x < 100 and len(w) == 4 and all(c in CYR for c in w))
        off = nums[0][2] - 68.85 if nums else 0
        body = sorted((y, x, w) for y, x, w in words if 95 + off < x < 300 + off)
        bucket = {}
        for y, x, w in body:
            prev = [i for i, (ny, _, _) in enumerate(nums) if ny <= y + 3]
            d = dec(w)
            if "�" in d or re.search(r"[;<>@=]|\?\w|[A-Z]{2,}", d): unknown["dropped:" + d] += 1; continue
            bucket.setdefault(prev[-1] if prev else -1, []).append(d)
        if cur: cur["words"] += bucket.get(-1, [])
        for i, (y, w, _) in enumerate(nums):
            n = int("".join(CYR[c] for c in w))
            if n == 1: sec += 1
            cur = {"section": sec, "n": n, "words": bucket.get(i, [])}; utts.append(cur)
    return [{"section": u["section"], "n": u["n"], "text": re.sub(r"\[[^\]]*\]", "", " ".join(u["words"])).strip()} for u in utts]
rows = {p: parse(p) for p in sys.argv[1:]}
print("source\tutterance\tspeaker\treference")
for p, utts in rows.items():
    rec = p.rsplit("_", 1)[-1].removesuffix(".pdf")
    for u in utts:
        if u["text"]:
            print(f"wowa-mus-{rec}\t{u['n']}\tmus-{rec}-narrator\t{u['text']}")
print("\nunknown:", unknown.most_common(30), file=sys.stderr)
