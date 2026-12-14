#!/usr/bin/env python3
"""Prove that no speaker appears in two splits, and report sentence overlap.

Usage:
  python3 -I check_splits.py --speaker client_id --text sentence \
      train=local/cv/train.tsv dev=local/cv/dev.tsv test=local/cv/test.tsv
  python3 -I check_splits.py --self-test

Exit code 1 if any speaker is shared between splits (or a column is missing).
Sentence overlap is reported, not fatal: Common Voice reuses prompts across
speakers, and we score on unseen speakers, not unseen sentences.
"""
import argparse
import csv
import itertools
import sys
import tempfile
from pathlib import Path

csv.field_size_limit(sys.maxsize)


def load(path, speaker, text):
    with open(path, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE))
    if rows and speaker not in rows[0]:
        raise SystemExit(f"{path}: no column '{speaker}'. Columns: {', '.join(rows[0])}")
    return rows


def check(splits, speaker, text):
    """splits: {name: rows}. Returns the number of shared speakers."""
    speakers = {name: {r[speaker] for r in rows if r.get(speaker)} for name, rows in splits.items()}
    sentences = {name: {r[text].strip() for r in rows if r.get(text)} for name, rows in splits.items()}
    shared_total = 0
    for name, rows in splits.items():
        print(f"{name}: {len(rows)} clips, {len(speakers[name])} speakers")
    for a, b in itertools.combinations(splits, 2):
        shared = speakers[a] & speakers[b]
        overlap = sentences[a] & sentences[b]
        shared_total += len(shared)
        status = "FAIL" if shared else "ok"
        print(f"{a} vs {b}: {len(shared)} shared speakers [{status}], {len(overlap)} shared sentences")
        for s in sorted(shared)[:5]:
            print(f"  shared speaker: {s}")
    return shared_total


def self_test():
    rows = "client_id\tpath\tsentence\n"
    with tempfile.TemporaryDirectory() as d:
        d = Path(d)
        (d / "a.tsv").write_text(rows + "s1\t1.mp3\tیەک\ns2\t2.mp3\tدوو\n", encoding="utf-8")
        (d / "b.tsv").write_text(rows + "s3\t3.mp3\tیەک\n", encoding="utf-8")
        (d / "c.tsv").write_text(rows + "s2\t4.mp3\tسێ\n", encoding="utf-8")
        load_all = lambda *n: {x: load(d / f"{x}.tsv", "client_id", "sentence") for x in n}
        assert check(load_all("a", "b"), "client_id", "sentence") == 0
        assert check(load_all("a", "b", "c"), "client_id", "sentence") == 1
    print("self-test passed")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--speaker", default="client_id")
    p.add_argument("--text", default="sentence")
    p.add_argument("--self-test", action="store_true")
    p.add_argument("splits", nargs="*", help="name=path.tsv")
    args = p.parse_args()
    if args.self_test:
        return self_test()
    if len(args.splits) < 2:
        p.error("give at least two name=path.tsv splits")
    splits = {}
    for item in args.splits:
        name, path = item.split("=", 1)
        splits[name] = load(path, args.speaker, args.text)
    sys.exit(1 if check(splits, args.speaker, args.text) else 0)


if __name__ == "__main__":
    main()
