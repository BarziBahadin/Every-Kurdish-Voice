# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Verify public development fixtures, audit split overlap and prepare iPhone review."""

import csv
import hashlib
import json
import unicodedata
import wave
from pathlib import Path

import pyarrow.parquet as pq


here = Path(__file__).resolve().parent
cache = here / "licensing/local"
regions = here.parent / "offline-whisper/local/regions"
sorani = here.parent / "omniasr-evaluation"


def read_json(path):
    return json.loads(path.read_text())


def fingerprint(text):
    text = unicodedata.normalize("NFC", text).casefold()
    return " ".join("".join(c for c in text if not unicodedata.category(c).startswith("P")).split())


def verify_source(dataset, source, path):
    meta = read_json(cache / f"datasets_{dataset}.json")
    record = next(s for s in meta["siblings"] if s["rfilename"] == source)
    with path.open("rb") as data:
        assert hashlib.file_digest(data, "sha256").hexdigest() == record["lfs"]["sha256"], path


def dolma(config, split, path):
    verify_source("razhan_DOLMA-speech", f"{config}/{split}-00000-of-00001.parquet", path)
    rows = []
    for batch in pq.ParquetFile(path).iter_batches(batch_size=128):
        for row in batch.to_pylist():
            assert row["language"] == config
            rows.append(dict(
                id=str(row["id"]), speaker=row["speaker_id"], seconds=row["duration"],
                reference=row["sentence"], prompt=fingerprint(row["sentence"]),
                english=fingerprint(row["english"]),
                encoded=hashlib.sha256(row["audio"]["bytes"]).hexdigest(),
            ))
    return rows


def fleurs(split):
    source = f"data/ckb_iq/{split}.tsv"
    meta = read_json(cache / "datasets_google_fleurs.json")
    record = next(s for s in meta["siblings"] if s["rfilename"] == source)
    data = (cache / f"fleurs-ckb-{split}.tsv").read_bytes()
    assert hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest() == record["blobId"]
    rows = []
    for line in data.decode().splitlines():
        key, file, text, _, _, frames, _ = line.split("\t")
        rows.append(dict(id=key, file=file, reference=text, prompt=fingerprint(text),
                         frames=int(frames), seconds=int(frames) / 16000))
    return rows


def compare(label, train, other, fields):
    print(label)
    for rows in (train, other):
        print(len(rows), "clips")
        if "seconds" in rows[0]:
            print(round(sum(r["seconds"] for r in rows) / 60, 2), "minutes")
    for key in fields:
        seen = {r[key] for r in train if r[key]}
        check = {r[key] for r in other if r[key]}
        print(key, "unique", len(seen), len(check), "shared", len(seen & check),
              "affected rows", sum(r[key] in seen for r in other))


def audit_kurmanji():
    verify_source("SECT19N_Preprocessed-CVS-24-KMR", "validated.tsv", regions / "cv.tsv")
    with (regions / "cv.tsv").open() as data:
        references = {Path(r["path"]).stem: r for r in csv.DictReader(
            data, delimiter="\t", quoting=csv.QUOTE_NONE)}
    splits = {}
    for split, file in [("train", "cv-train"), ("validation", "cv"), ("test", "cv-test")]:
        path = regions / f"{file}.parquet"
        verify_source("computeram_commonvoice-kmr", f"data/{split}-00000-of-00001.parquet", path)
        rows = []
        for batch in pq.ParquetFile(path).iter_batches(batch_size=128):
            for row in batch.to_pylist():
                key = Path(row["path"]).stem
                ref = references.get(key)
                matched = ref and ref["client_id"] == row["client_id"]
                rows.append(dict(id=key, speaker=row["client_id"], prompt_id=row["sentence_id"],
                                 prompt=fingerprint(ref["sentence"]) if matched else "",
                                 encoded=hashlib.sha256(row["audio"]["bytes"]).hexdigest()))
        print(split, "unverified Latin references", sum(not r["prompt"] for r in rows))
        splits[split] = rows
    for a, b in [("train", "validation"), ("train", "test"), ("validation", "test")]:
        compare(f"Kurmanji {a}/{b}", splits[a], splits[b],
                ["id", "speaker", "prompt_id", "prompt", "encoded"])


def fixture(path, folder, variety, row, clip):
    data = path.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    assert digest == clip.get("sha256", clip.get("wav_sha256"))
    with wave.open(str(path)) as audio:
        frames = audio.getnframes()
        assert audio.getparams()[:4] == (1, 2, 16000, clip.get("frames", frames))
    # The two bundled WAVs understate the RIFF size by eight bytes. Match phone replay.
    pcm = data[44:]
    assert data[36:40] == b"data" and int.from_bytes(data[40:44], "little") == len(pcm) == 2 * frames
    assert row["reference"] == clip["reference"]
    is_sorani = variety == "Sorani"
    source = "google/fleurs" if is_sorani else "razhan/DOLMA-speech"
    meta = read_json(cache / f"datasets_{source.replace('/', '_')}.json")
    split = {"Sorani": "ckb_iq/dev", "Hawrami": "hawrami/test",
             "Southern Kurdish": "southern_kurdish/test"}[variety]
    return dict(id=row["id"], variety=variety, folder=folder, file=path.name,
                dataset=source, revision=meta["sha"], split=split, license="CC BY 4.0",
                region=None, script="Arab", purpose="development review",
                reference=row["reference"], frames=frames, sha256=digest,
                pcmSHA256=hashlib.sha256(pcm).hexdigest(), speaker=row.get("speaker"))


def main():
    train, dev, test = (fleurs(split) for split in ("train", "dev", "test"))
    compare("Sorani train/dev", train, dev, ["id", "file", "prompt"])
    compare("Sorani train/test", train, test, ["id", "file", "prompt"])
    compare("Sorani dev/test", dev, test, ["id", "file", "prompt"])
    southern_train = dolma("southern_kurdish", "train", regions / "sdh-train.parquet")
    southern_test = dolma("southern_kurdish", "test", regions / "sdh.parquet")
    hawrami_train = dolma("hawrami", "train", cache / "hawrami-train.parquet")
    hawrami_test = dolma("hawrami", "test", cache / "hawrami-test.parquet")
    fields = ["id", "speaker", "prompt", "english", "encoded"]
    compare("Southern train/test", southern_train, southern_test, fields)
    compare("Hawrami train/test", hawrami_train, hawrami_test, fields)
    compare("Southern train/Hawrami test", southern_train, hawrami_test, ["english", "encoded"])
    compare("Hawrami train/Southern test", hawrami_train, southern_test, ["english", "encoded"])
    audit_kurmanji()

    review = []
    for clip in read_json(sorani / "iphone-ctc.json")["clips"]:
        if clip["id"] in {"1532", "1620", "1655", "1563", "1575"}:
            row = next(r for r in dev if r["file"] == clip["file"])
            assert (row["id"], row["frames"]) == (clip["id"], clip["frames"])
            path = sorani / "local/sorani-dev" / clip["file"]
            review.append(fixture(path, "sorani-dev", "Sorani", row, clip))
    for manifest, directory, folder in [("manifest", "fixtures", "regional-dev"),
                                        ("more", "more", "regional-more")]:
        for clip in read_json(regions / f"{manifest}.json"):
            if clip["variety"] == "Southern" and clip["source"] in {"4101", "11243"}:
                row = southern_test[clip["row"]]
                assert row["id"] == clip["source"]
                path = regions / directory / clip["file"]
                review.append(fixture(path, folder, "Southern Kurdish", row, clip))
    demo = read_json(here.parent / "kurdish-dictation-day-two/downloads/dev/manifest.json")
    for index, file in [(0, "LocalAssets/hawrami-sample.wav"), (968, "hawrami-comparison.wav")]:
        clip = next(c for c in demo if c["row"] == index)
        path = here.parents[1] / "EveryKurdishVoice" / file
        review.append(fixture(path, "bundle", "Hawrami", hawrami_test[index], clip))

    marks = read_json(here / "speech-marks.json")
    assert len(review) == len({r["pcmSHA256"] for r in review}) == len(marks) == 9
    assert {r["sha256"] for r in review} == set(marks)
    inputs = []
    for row in review:
        mark = marks[row["sha256"]]
        assert mark["id"] == row["id"]
        assert 0 <= mark["start"] < mark["firstWordEnd"] <= mark["end"] <= row["frames"]
        assert mark["use"] in {"development", "mismatched"}
        if mark["use"] == "development":
            inputs.append({key: row[key] for key in ["folder", "file", "frames", "sha256"]})
    assert len(inputs) == 7
    (here / "paced-inputs.json").write_text(json.dumps(inputs, indent=2) + "\n")
    output = here / "review-clips.json"
    output.write_text(json.dumps(review, ensure_ascii=False, indent=2) + "\n")
    print("Verified review clips", [(r["id"], r["frames"]) for r in review])


if __name__ == "__main__":
    main()
