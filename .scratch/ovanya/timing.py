"""Align saved iPhone replay clocks to the reviewed development marks."""
import json
from pathlib import Path

root = Path(__file__).resolve().parent
marks = json.loads((root / "speech-marks.json").read_text())
inputs = json.loads((root / "paced-inputs.json").read_text())
traces = {}
log = (root / "review-iphone.txt").read_text()
review = log.split("\n--replay-reviewed-audio\n")[1].split("\n--")[0]
for line in review.splitlines():
    if line.startswith("EKV_REPLAY "):
        trace = dict(field.split("=", 1) for field in line.split()[1:] if "=" in field)
        digest = trace["sha256"]
        assert digest not in traces
        traces[digest] = trace

rows = []
for clip in inputs:
    digest = clip["sha256"]
    trace, mark = traces[digest], marks[digest]
    frames = clip["frames"]
    assert trace["pass"] == "true" and trace["outcome"] == "end"
    assert int(trace["consumed"]) == int(trace["expected"]) == frames
    start, word, end = (mark[key] for key in ("start", "firstWordEnd", "end"))
    assert mark["use"] == "development" and 0 <= start < word <= end <= frames
    origin = int(trace["originNs"])
    # Earliest scheduled full step containing the last sample of the word.
    step = (word + 2559) // 2560 * 2560
    assert step <= frames and step - 2560 < word <= step
    # Assume perfect speech boundaries and flush a partial step at the endpoint.
    budgets = {}
    for silence in (240, 320, 400):
        endpoint = end + silence * 16
        next_step = (endpoint + 2559) // 2560 * 2560
        budgets[str(silence)] = dict(
            silenceFits=endpoint <= frames, fullStepFits=next_step <= frames,
            flushBudgetMs=800-silence, fullStepBudgetMs=800-(next_step-end)/16)
    rows.append(dict(id=mark["id"], sha256=digest, replay=trace["id"],
                     onsetNs=origin + start * 62500, wordEndNs=origin + word * 62500,
                     speechEndNs=origin + end * 62500,
                     wordMs=(word-start)/16, stepMs=(step-start)/16,
                     firstBudgetMs=300-(step-start)/16,
                     finalBudgetMs=800-(frames-end)/16, silenceMs=budgets))

assert len(rows) == len({row["sha256"] for row in rows}) == 7
print(json.dumps(rows, indent=2))
