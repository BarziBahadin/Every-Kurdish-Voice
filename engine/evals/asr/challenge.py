"""Challenge card: accuracy per variety plus speed against the targets."""
from score import normalize, score

# Target for each speed measure: first word, final text, real-time factor.
TARGETS = {"first_word_ms": 300, "final_ms": 800, "rtf": 0.3}


def card(outputs, bench):
    rows = {}
    for variety, clips in outputs.items():
        pairs = [(normalize(c["reference"]), normalize(c.get("prediction") or "")) for c in clips]
        rows[variety] = {
            "cer": score(pairs)["rate"],
            "wer": score([(r.split(), h.split()) for r, h in pairs])["rate"],
        }
        speed = bench.get(variety, {})
        for key, limit in TARGETS.items():
            value = speed.get(key)
            rows[variety][key] = value
            rows[variety][key.removesuffix("_ms") + "_pass"] = None if value is None else value <= limit
    return {"varieties": rows, "weakest": max(rows, key=lambda v: rows[v]["cer"])}


def check_set(variety, clips, frozen):
    """Refuse outputs that are not on the frozen list, clip for clip."""
    key = lambda c: (c["source"], str(c["row"]), c["reference"])
    if sorted(map(key, clips)) != sorted(map(key, frozen)):
        raise ValueError(f"{variety}: outputs do not match sets/{variety.lower()}.tsv")


def main():
    import argparse, csv, json
    from pathlib import Path

    ap = argparse.ArgumentParser(description="Print the challenge card.")
    ap.add_argument("outputs", help='JSON: {"varieties": {"Sorani": {"model": ..., "clips": [{source, row, reference, prediction}]}}}')
    ap.add_argument("bench", nargs="?", help='JSON: {"device": ..., "varieties": {"Sorani": {"first_word_ms", "final_ms", "rtf"}}}')
    args = ap.parse_args()

    outputs = json.load(open(args.outputs, encoding="utf-8"))["varieties"]
    bench = json.load(open(args.bench, encoding="utf-8")) if args.bench else {}
    sets = Path(__file__).resolve().parent / "sets"
    for variety, out in outputs.items():
        with open(sets / f"{variety.lower()}.tsv", encoding="utf-8") as f:
            check_set(variety, out["clips"], list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE)))
    result = card({v: o["clips"] for v, o in outputs.items()}, bench.get("varieties", {}))

    mark = {True: "pass", False: "FAIL", None: "not measured"}
    ms = lambda x: "—" if x is None else f"{x:.0f} ms"
    print(f"Speed device: {bench.get('device', 'none')}")
    print("| Variety | Model | Clips | CER | WER | First word ≤300 ms | Final ≤800 ms | RTF ≤0.3 |")
    print("| --- | --- | ---: | ---: | ---: | --- | --- | --- |")
    for v, r in result["varieties"].items():
        rtf = "—" if r["rtf"] is None else f"{r['rtf']:.2f}"
        print(f"| {v} | {outputs[v].get('model', '')} | {len(outputs[v]['clips'])} | {r['cer']:.2%} | {r['wer']:.2%} "
              f"| {ms(r['first_word_ms'])} {mark[r['first_word_pass']]} | {ms(r['final_ms'])} {mark[r['final_pass']]} "
              f"| {rtf} {mark[r['rtf_pass']]} |")
    w = result["weakest"]
    print(f"\nWeakest variety: {w} ({result['varieties'][w]['cer']:.2%} CER)")


if __name__ == "__main__":
    main()
