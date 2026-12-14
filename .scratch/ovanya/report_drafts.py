"""Summarize one saved --preview-reviewed-audio log. No inference or device access."""
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent / "kurdish-dictation-day-two"))
from score import distance, normalize

marks = json.loads((here / "speech-marks.json").read_text())
clips = {row["sha256"]: row for row in json.loads((here / "review-clips.json").read_text())}
expected = json.loads((here / "paced-inputs.json").read_text())
events = defaultdict(list)
decodes = defaultdict(list)
frames = {}
traces = {}
for line in Path(sys.argv[1]).read_text().splitlines():
    event = re.search(r"EKV_REPLAY_(DRAFT|FINAL) id=(\S+) (?:seq=(\d+) )?.*?stateNs=(\d+) text=(.*)", line)
    frame = re.search(r"EKV_REPLAY_FRAME id=(\S+) stage=(DRAFT|FINAL) seq=(\d+) estimatedNs=(\d+)", line)
    decode = re.search(r"EKV_DECODE id=(\S+) stage=(draft|final) .*?startNs=(\d+) endNs=(\d+)", line)
    if event:
        stage, replay, seq, ns, text = event.groups()
        events[replay].append((stage, int(ns), text, seq or "0"))
    elif frame:
        replay, stage, seq, ns = frame.groups()
        frames.setdefault((replay, stage, seq), int(ns))
    elif decode:
        name, stage, start, end = decode.groups()
        decodes[name].append((stage, int(start), int(end)))
    elif "EKV_REPLAY id=" in line:
        fields = dict(re.findall(r"(\w+)=(\S+)", line.split("EKV_REPLAY ", 1)[1]))
        digest = fields["sha256"]
        if digest in traces:
            raise ValueError("Use one reviewed preview run per log")
        traces[digest] = fields

if not any(events.values()):
    raise ValueError("No preview or final events in this log")

rows = []
for source in expected:
    digest = source["sha256"]
    clip, mark = clips[digest], marks[digest]
    trace = traces.get(digest, {})
    samples = source["frames"]
    valid = (trace.get("pass") == "true" and trace.get("outcome") == "end"
             and int(trace["consumed"]) == int(trace["expected"]) == samples)
    origin = int(trace["originNs"]) if valid else None
    records = events.get(trace.get("id"), []) if valid else []
    drafts = [(time, text) for stage, time, text, _ in records if stage == "DRAFT" and text.strip()]
    finals = [(time, text) for stage, time, text, _ in records if stage == "FINAL"]
    final = finals[0] if len(finals) == 1 else None
    first = drafts[0][0] if drafts else None
    ref = normalize(clip["reference"])
    hyp = normalize(final[1]) if final else ""
    # Match whole words after replay only. A state change without a frame is unverified.
    visible = []
    final_ms = None
    for stage, state, text, seq in records:
        frame = frames.get((trace["id"], stage, seq))
        if frame is None or frame < state:
            continue
        if stage == "FINAL" and final:
            final_ms = (frame-origin-mark["end"]*62500)/1e6
        ms = (frame-origin-mark["start"]*62500)/1e6
        words = normalize(text).split()
        visible.append((ms, words[0] if words else "", stage))
    target = normalize(mark["firstWord"])
    correct = next((ms for ms, word, stage in visible if stage == "DRAFT" and ms >= 0 and word == target), None)
    stable = None
    if final_ms is not None:
        for ms, word, _ in reversed(visible):
            if word != target or ms < 0:
                break
            stable = ms
    first_frame = next((ms for ms, _, stage in visible if stage == "DRAFT"), None)
    duration = (mark["firstWordEnd"]-mark["start"])/16
    calls = decodes[Path(source["file"]).stem] if valid else []
    opening = next(((start, end) for stage, start, end in calls if stage == "draft"), None)
    busy = sum(end-start for _, start, end in calls)/1e6 if calls else None
    assert stable is None or (final and hyp.split()[0] == target)
    rows.append(dict(id=mark["id"], variety=clip["variety"], audioComplete=valid,
                     audioMs=samples/16, decodeBusyMs=busy,
                     firstDecodeStartMs=(opening[0]-origin-mark["start"]*62500)/1e6 if opening else None,
                     firstDecodeCostMs=(opening[1]-opening[0])/1e6 if opening else None,
                     drafts=len(drafts), finals=len(finals),
                     firstDraftStateMs=(first-origin-mark["start"]*62500)/1e6 if first else None,
                     finalStateMs=(final[0]-origin-mark["end"]*62500)/1e6 if final else None,
                     wordDurationMs=duration, firstDraftFrameMs=first_frame,
                     firstCorrectDraftFrameMs=correct, stableCorrectFrameMs=stable,
                     stableFromWordEndMs=stable-duration if stable is not None else None,
                     firstWordRevisions=sum(a[1] != b[1] for a, b in zip(visible, visible[1:])),
                     finalFrameMs=final_ms,
                     charErrors=distance(ref, hyp), chars=len(ref),
                     wordErrors=distance(ref.split(), hyp.split()), words=len(ref.split())))

groups = {}
for variety in sorted({r["variety"] for r in rows}):
    group = [r for r in rows if r["variety"] == variety]
    measured = all(r["decodeBusyMs"] is not None and r["finals"] == 1 for r in group)
    groups[variety] = dict(clips=len(group), missingDraft=sum(not r["drafts"] for r in group),
                           decodeOnlyRTF=sum(r["decodeBusyMs"] for r in group)/sum(r["audioMs"] for r in group) if measured else None,
                           correctDraftUnder300=sum(r["firstCorrectDraftFrameMs"] is not None and r["firstCorrectDraftFrameMs"] < 300 for r in group),
                           stableUnder300=sum(r["stableCorrectFrameMs"] is not None and r["stableCorrectFrameMs"] < 300 for r in group),
                           finalWithin800=sum(r["finalFrameMs"] is not None and 0 <= r["finalFrameMs"] <= 800 for r in group),
                           failedFinal=sum(r["finals"] != 1 for r in group),
                           cer=sum(r["charErrors"] for r in group)/sum(r["chars"] for r in group),
                           wer=sum(r["wordErrors"] for r in group)/sum(r["words"] for r in group))
print(json.dumps(dict(scope="Development only. Frame times estimate refresh. Correct means exact normalized first word. Missing events miss the deadline.", groups=groups, clips=rows), indent=2))
