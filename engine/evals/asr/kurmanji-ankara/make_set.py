#!/usr/bin/env python3
# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Kurmanji-Ankara set: 30 WOWA recordings, one speaker code each (Bamberg fd-repo, CC BY 4.0).

Turns each PDF transcript into one reference. Rules, fixed before any model output was seen:
drop page header and footnote, [comments], {notes}, (-) pauses, (UNK), masked names (dxxx…),
cut-off words (n/) and hesitation sounds (i, ii, iii, iiim, ee, aa, mm). ":" marks a long vowel and goes too.
With --verbatim, hesitation sounds and cut-off words stay.

Usage: python3 -I make_set.py [--verbatim] <folder of PDFs> > ../sets/kurmanji-ankara.tsv   (needs pdftotext)
"""
import re, subprocess, sys
from pathlib import Path

verbatim = "--verbatim" in sys.argv
print("source\tspeaker\treference")
for pdf in sorted(Path(sys.argv[-1]).glob("*.pdf")):
    text = subprocess.run(["pdftotext", str(pdf), "-"], capture_output=True, text=True, check=True).stdout
    head, body = text.split("\n", 1)
    speaker = re.match(r"(\S+)_isK", head)[1]
    body = re.split(r"\n\s*1\s+https?://", body)[0]
    body = re.sub(r"\[[^\]]*\]|\{[^}]*\}|\([^)]*\)", " ", body)
    words = []
    for w in body.replace(":", "").split():
        if "xxx" in w: continue
        if not verbatim and (re.fullmatch(r"\S*/", w) or re.fullmatch(r"(i+m?|e{2,}m?|a{2,}|m{2,}|h?mm+)[.,]?", w, re.I)): continue
        words.append(w.split("/")[-1] if "/" in w and not verbatim else w.replace("/", ""))
    print(f"wowa-ankara-{pdf.stem.rsplit('_', 1)[-1]}\t{speaker}\t{' '.join(words)}")
