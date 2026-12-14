#!/usr/bin/env python3
"""Build speaker-separated Sorani splits from Common Voice, using all validated clips.

Common Voice's own train.tsv keeps one clip per sentence (8,119 clips in v28 ckb),
far less than the 137 validated hours. This keeps the official dev/test as they are
and puts every other validated clip in train, unless its speaker or its sentence
appears in dev or test.

Usage:
  python3 -I make_cv_splits.py local/cv/cv-corpus-28.0-2026-12-04/ckb local/splits
  python3 -I make_cv_splits.py --self-test
Then prove the result: python3 -I check_splits.py train=local/splits/train.tsv dev=... test=...
"""
import argparse
import csv
import sys
import tempfile
from pathlib import Path

csv.field_size_limit(sys.maxsize)


def read(path):
    with open(path, newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE)
        return reader.fieldnames, list(reader)


def write(path, fields, rows):
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fields, delimiter="\t", quoting=csv.QUOTE_NONE, escapechar="\\", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def build(corpus, out):
    fields, validated = read(corpus / "validated.tsv")
    _, dev = read(corpus / "dev.tsv")
    _, test = read(corpus / "test.tsv")
    held = dev + test
    held_speakers = {r["client_id"] for r in held}
    held_sentences = {r["sentence"].strip() for r in held}
    held_paths = {r["path"] for r in held}
    train = [r for r in validated
             if r["path"] not in held_paths
             and r["client_id"] not in held_speakers
             and r["sentence"].strip() not in held_sentences]
    out.mkdir(parents=True, exist_ok=True)
    for name, rows in (("train", train), ("dev", dev), ("test", test)):
        write(out / f"{name}.tsv", fields, rows)
    dropped = len(validated) - len(train) - len([r for r in validated if r["path"] in held_paths])
    print(f"train {len(train)} clips, {len({r['client_id'] for r in train})} speakers "
          f"({dropped} validated clips dropped: dev/test speaker or sentence)")
    print(f"dev {len(dev)} clips, test {len(test)} clips (official, unchanged)")
    return train


def self_test():
    head = "client_id\tpath\tsentence\n"
    with tempfile.TemporaryDirectory() as d:
        d = Path(d)
        (d / "validated.tsv").write_text(head + "a\t1\tیەک\na\t2\tدوو\nb\t3\tسێ\nc\t4\tچوار\nd\t5\tیەک\n", encoding="utf-8")
        (d / "dev.tsv").write_text(head + "b\t3\tسێ\n", encoding="utf-8")
        (d / "test.tsv").write_text(head + "c\t4\tچوار\n", encoding="utf-8")
        train = build(d, d / "out")
        # a keeps both clips; d is dropped only if its sentence is held out (it isn't).
        assert sorted(r["path"] for r in train) == ["1", "2", "5"], train
        (d / "dev.tsv").write_text(head + "b\t3\tسێ\nb\t6\tیەک\n", encoding="utf-8")
        train = build(d, d / "out")
        assert sorted(r["path"] for r in train) == ["2"], train  # "یەک" is now a dev sentence
    print("self-test passed")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("corpus", nargs="?", type=Path, help="extracted cv-corpus-*/ckb folder")
    p.add_argument("out", nargs="?", type=Path)
    p.add_argument("--self-test", action="store_true")
    a = p.parse_args()
    if a.self_test:
        return self_test()
    if not (a.corpus and a.out):
        p.error("give the corpus folder and an output folder")
    build(a.corpus, a.out)


if __name__ == "__main__":
    main()
