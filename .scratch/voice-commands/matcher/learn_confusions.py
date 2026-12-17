#!/usr/bin/env python3
"""Learn which letters the speech models mix up, from scored outputs already in the repo.

Aligns reference and model text letter by letter. Even-numbered clips give the costs pasted into
CommandMatcher.swift (printed here); odd-numbered clips give confusions.tsv, the error model the bench
corrupts phrases with, so the matcher isn't tested on the very counts it was built from.

Run: python3 learn_confusions.py      (about 1 minute, needs only the standard library)
"""
import json, math, os, unicodedata
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "../../..")
RESULTS = "engine/evals/asr/results/"
LOOK_ALIKES = [("ھ", "ه"), ("ه‌", "ە"), ("ي", "ی"), ("ى", "ی"), ("ك", "ک"), ("ة", "ە"),
               ("‌", ""), ("‍", ""), ("ـ", "")]  # same as KurdishText.letters


def clips():
    def load(path):
        return json.load(open(os.path.join(ROOT, path), encoding="utf-8"))
    challenge = load(RESULTS + "challenge-2026-12-14/outputs.json")["varieties"]
    sets = [(name, v["clips"]) for name, v in challenge.items()]
    sets.append(("Kurmanji", load(RESULTS + "kurmanji-ankara-2026-12-15/outputs.json")["clips"]))
    sets.append(("Sorani", load(".scratch/live-sorani/mac-int8.json")["clips"]))
    live = ".scratch/public-test/fleurs-test-live-ft-160.json"  # the live Sorani model, 922 clips
    if os.path.exists(os.path.join(ROOT, live)):
        sets.append(("Sorani", load(live)["clips"]))
    for name, rows in sets:
        for i, c in enumerate(rows):
            yield name, i, clean(c["reference"]), clean(c["prediction"])


def clean(text):
    text = unicodedata.normalize("NFC", text).lower()
    for a, b in LOOK_ALIKES:
        text = text.replace(a, b)
    return " ".join("".join(c if c.isalpha() else " " for c in text).split())


def align(a, b):
    """Pairs (reference letter or '', model letter or '') on one cheapest path."""
    n = len(b) + 1
    rows = [list(range(n))]
    for i, x in enumerate(a, 1):
        prev, row = rows[-1], [i]
        for j, y in enumerate(b, 1):
            best = prev[j - 1] + (x != y)
            if prev[j] < best: best = prev[j] + 1
            if row[-1] < best: best = row[-1] + 1
            row.append(best)
        rows.append(row)
    i, j, out = len(a), len(b), []
    while i or j:
        if i and j and rows[i][j] == rows[i-1][j-1] + (a[i-1] != b[j-1]):
            i, j = i - 1, j - 1; out.append((a[i], b[j]))
        elif i and rows[i][j] == rows[i-1][j] + 1:
            i -= 1; out.append((a[i], ""))
        else:
            j -= 1; out.append(("", b[j]))
    return out, rows[-1][-1]


pairs, letters = (Counter(), Counter()), (Counter(), Counter())
errors, totals = Counter(), Counter()
used = [0, 0]
for name, i, ref, hyp in clips():
    if not ref: continue
    path, wrong = align(ref, hyp)
    errors[name] += wrong; totals[name] += len(ref)
    if wrong > 0.4 * len(ref): continue  # a lost clip says nothing about letters
    used[i % 2] += 1
    for k, (x, y) in enumerate(path):
        letters[i % 2][x] += 1
        if x == y: continue
        # A lone dropped or added letter is a spelling slip; a run of them is a missed word.
        alone = all(a == b for a, b in path[max(k - 1, 0):k] + path[k + 1:k + 2])
        if (x and y) or alone: pairs[i % 2][x, y] += 1

for name in totals: print(f"{name}: {totals[name]} letters, {100 * errors[name] / totals[name]:.1f}% wrong")
print(f"learned from {used[0]} even clips (costs) and {used[1]} odd clips (confusions.tsv)")


def cost(p): return round(math.log(p) / math.log(0.001), 2)


# Costs: the more often a swap happens, the cheaper. Both directions together; rare ones stay at 1.
P, L = pairs[0], letters[0]
swaps, drops = {}, {}
for (x, y), _ in P.items():
    if x == " " or y == " ": continue
    if x and y:
        n = P[x, y] + P[y, x]
        c = cost(n / (L[x] + L[y]))
        if n >= 8 and c <= 0.75: swaps["".join(sorted(x + y))] = (c, n)
    else:
        z = x or y
        n = P[z, ""] + P["", z]
        c = cost(n / (2 * L[z] + 1))
        if n >= 8 and c <= 0.65: drops[z] = (max(c, 0.4), n)
for title, table in (("swaps", swaps), ("drops", drops)):
    groups = {}
    for key, (c, n) in table.items(): groups.setdefault(round(round(c * 10) / 10, 1), []).append(key)
    print(title)
    for c in sorted(groups): print(f"  ({c}, \"{' '.join(sorted(groups[c]))}\"),")

with open(os.path.join(HERE, "confusions.tsv"), "w", encoding="utf-8") as f:
    f.write("# reference letter, model letter (empty = dropped / added), count; from learn_confusions.py, odd clips\n")
    for (x, y), n in sorted(pairs[1].items(), key=lambda kv: (-kv[1], kv[0])):
        if n >= 3: f.write(f"{x.replace(' ', '_')}\t{y.replace(' ', '_')}\t{n}\n")
    for x, n in sorted(letters[1].items(), key=lambda kv: (-kv[1], kv[0])):
        if x and n >= 30: f.write(f"{x.replace(' ', '_')}\t=\t{n}\n")
