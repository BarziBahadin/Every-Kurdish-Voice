#!/usr/bin/env python3
"""Benchmark for the voice commands, on the Mac. See README.md in this folder.

  bench.py                  print the results (Markdown)
  bench.py failures         print every failed clean sentence as well
  bench.py learn [folder]   count the speech models' letter mistakes again, into mistakes.json. `folder` is a
                            checkout that has the git-ignored .scratch/public-test/fleurs-test-live-ft-160.json
"""
import json, os, random, re, statistics, subprocess, sys, tempfile, time, unicodedata
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "../../.."))
LOCK = "/private/tmp/claude-501/ekv-build.lock"  # one build at a time on this Mac
SEED = 2212
COPIES = 3  # misheard copies of every sentence
RESULTS = "engine/evals/asr/results/challenge-2026-12-14/"
# name, code in sentences.txt, whose letter mistakes
DIALECTS = [("Sorani", "ckb", "Sorani"), ("Kurmanji", "kmr", "Kurmanji"), ("Badini, Arabic letters", "bad", "Sorani"),
            ("Badini, Latin letters", "bad-latn", "Kurmanji"), ("Southern", "sdh", "Southern"), ("Hawrami", "hac", "Hawrami")]
# Older parts of the app that also do what was asked. Decided before the first run.
ALSO_RIGHT = {"nextPrayer": ["older: کاتی بانگ"], "setTimer": ["older: reminder"]}


def load(path, root=ROOT):
    with open(os.path.join(root, path), encoding="utf-8") as f: return json.load(f)


# ---- letter mistakes, from real model outputs

def clean(text):
    text = unicodedata.normalize("NFC", text).lower()
    for a, b in [("ھ", "ه"), ("ه\u200c", "ە"), ("ي", "ی"), ("ى", "ی"), ("ك", "ک"), ("ة", "ە"), ("\u200c", ""), ("\u200d", ""), ("ـ", "")]:
        text = text.replace(a, b)
    return " ".join("".join(c if c.isalpha() else " " for c in text).split())


def align(a, b):
    """Pairs (right letter or '', model's letter or '') on one cheapest path, and the number of mistakes."""
    rows = [list(range(len(b) + 1))]
    for i, x in enumerate(a, 1):
        row = [i]
        for j, y in enumerate(b, 1):
            row.append(min(rows[-1][j - 1] + (x != y), rows[-1][j] + 1, row[-1] + 1))
        rows.append(row)
    i, j, out = len(a), len(b), []
    while i or j:
        if i and j and rows[i][j] == rows[i - 1][j - 1] + (a[i - 1] != b[j - 1]):
            i, j = i - 1, j - 1; out.append((a[i], b[j]))
        elif i and rows[i][j] == rows[i - 1][j] + 1:
            i -= 1; out.append((a[i], ""))
        else:
            j -= 1; out.append(("", b[j]))
    return out[::-1], rows[-1][-1]


def learn(folder):
    # The matcher's own costs were learned from the even clips of the first four files, so only their odd ones count here.
    challenge = load(RESULTS + "outputs.json")["varieties"]
    sources = {
        "Sorani": [challenge["Sorani"]["clips"][1::2], load(".scratch/live-sorani/mac-int8.json")["clips"][1::2],
                   load(".scratch/public-test/fleurs-test-live-ft-160.json", folder)["clips"][1::2]],
        "Kurmanji": [challenge["Kurmanji"]["clips"][1::2],
                     load("engine/evals/asr/results/kurmanji-ankara-2026-12-15/outputs.json")["clips"][1::2]],
        "Southern": [challenge["Southern"]["clips"][1::2], load(RESULTS + "outputs-southern-unseen.json")["varieties"]["Southern-unseen"]["clips"]],
        "Hawrami": [challenge["Hawrami"]["clips"][1::2], load("engine/evals/asr/older-voices/older-hawrami-whisper.json")["clips"]],
    }
    tables = {}
    for name, lists in sources.items():
        seen, wrong, rates, lost = Counter(), Counter(), [], 0
        for clip in (c for clips in lists for c in clips):
            ref, heard = clean(clip["reference"]), clean(clip["prediction"])
            if not ref: continue
            path, mistakes = align(ref, heard)
            if mistakes > 0.4 * len(ref): lost += 1; continue  # a lost clip says nothing about letters
            rates.append(round(mistakes / len(ref), 4))
            for k, (x, y) in enumerate(path):
                if x: seen[x] += 1
                # A run of dropped or added letters is a missed word, not a wrong letter.
                alone = all(a == b for a, b in path[max(k - 1, 0):k] + path[k + 1:k + 2])
                if x != y and (x and y or alone): wrong[x, y] += 1
        tables[name] = {"clips": len(rates), "lost": lost, "rates": sorted(rates), "seen": dict(sorted(seen.items())),
                        "wrong": [[x, y, n] for (x, y), n in sorted(wrong.items(), key=lambda kv: (-kv[1], kv[0]))]}
        print(f"{name}: {len(rates)} clips, {lost} lost, mean {100 * statistics.mean(rates):.1f}% wrong letters")
    with open(os.path.join(HERE, "mistakes.json"), "w", encoding="utf-8") as f:
        f.write("{\n" + ",\n".join(json.dumps(k) + ": " + json.dumps(v, ensure_ascii=False) for k, v in tables.items()) + "\n}\n")


def mishear(text, table, rng):
    """Writes `text` with the model's own kinds of mistakes, as many as in one of its real clips."""
    total = sum(table["seen"].values())
    scale = rng.choice(table["rates"]) * total / sum(n for _, _, n in table["wrong"])
    options = defaultdict(list)
    for x, y, n in table["wrong"]: options[x].append((y, n))
    out = ""
    for c in text.lower():
        for source, letters, keep in ((c, table["seen"].get(c), c), ("", total, "")):
            draw, new = rng.random(), keep
            for y, n in options[source] if letters else []:
                draw -= scale * n / letters
                if draw < 0: new = y; break
            out += new
    return " ".join(out.split()) or text


# ---- sentences

def commands():
    rows, command = [], None
    with open(os.path.join(HERE, "sentences.txt"), encoding="utf-8") as f:
        for number, line in enumerate(f, 1):
            line = line.strip()
            if not line or line.startswith("#"): continue
            if line.startswith("["): command = line[1:-1]; continue
            code, _, text = line.partition(" ")
            if not command or not text or code not in {d[1] for d in DIALECTS}: sys.exit(f"sentences.txt line {number}: {line}")
            rows.append((command, code, text))
    with open(os.path.join(ROOT, "ios/EveryKurdishVoice/VoiceCommand.swift"), encoding="utf-8") as f:
        ids = re.sub(r" *//.*", "", f.read()).split("enum VoiceCommandID", 1)[1].split("\n}", 1)[0]
        order = re.findall(r"\w+", " ".join(re.findall(r"case ((?:.*,\s*\n)*.*)", ids)))  # a case can go on over several lines
    known = set(order)
    unknown = {c for c, _, _ in rows} - known
    if unknown: print(f"Left out, this branch has no such command: {', '.join(sorted(unknown))}\n")
    missing = known - {c for c, _, _ in rows}
    if missing: print(f"No sentences yet for: {', '.join(sorted(missing))}\n")
    return [r for r in rows if r[0] in known], order


def examples(order):
    """The catalogue's own example sentences: nearly all must work, or this benchmark is broken."""
    with open(os.path.join(HERE, "../words-to-check.md"), encoding="utf-8") as f:
        table = [[c.strip() for c in line.split("|")[1:-1]] for line in f if re.match(r"\| \d+ \|", line)]
    return [(order[int(row[0]) - 1], code, "example", text, text) for row in table if int(row[0]) <= len(order)
            for code, text in zip(("ckb", "kmr", "bad", "sdh", "hac"), row[2:]) if text]


def ordinary():
    """Real transcripts (right text, what the model wrote), by code. Nobody asked the app for anything in them."""
    challenge = load(RESULTS + "outputs.json")["varieties"]
    regions = load(".scratch/offline-whisper/regions-iphone.json")
    reference = {c["file"]: c["reference"] for c in regions["inputs"]}
    phone = {k: [{"reference": reference[c["file"]], "prediction": c["prediction"]} for c in regions["results"]["installed"]["selected-" + k]["clips"]]
             for k in ("Badini", "Bakur")}
    def stretches(clips):
        """These clips are minutes of storytelling. The app stops after 29 seconds, so the first three stretches of 25 words."""
        return [{k: " ".join(c[k].split()[i:i + 25]) for k in ("reference", "prediction")} for c in clips for i in (0, 25, 50)]

    lists = {
        "ckb": challenge["Sorani"]["clips"],
        "kmr": challenge["Kurmanji"]["clips"] + phone["Bakur"] + stretches(load("engine/evals/asr/results/kurmanji-ankara-2026-12-15/outputs.json")["clips"]),
        "bad-latn": phone["Badini"],
        "sdh": challenge["Southern"]["clips"] + load(RESULTS + "outputs-southern-unseen.json")["varieties"]["Southern-unseen"]["clips"],
        "hac": challenge["Hawrami"]["clips"] + load("engine/evals/asr/older-voices/older-hawrami-whisper.json")["clips"],
    }
    rng = random.Random(SEED)
    rows = []  # code, kind, clean or misheard, text
    for code, clips in lists.items():
        for column, key in (("clean", "reference"), ("misheard", "prediction")):
            for text in sorted({c[key].strip() for c in clips} - {""}):
                rows.append((code, "whole", column, text))
                words = text.split()
                pieces = []
                while words and len(pieces) < 4:  # as short as a command, so harder
                    size = rng.randint(2, 5)
                    pieces.append(" ".join(words[:size])); words = words[size:]
                rows += [(code, "piece", column, p) for p in pieces if " " in p]
    return rows


# ---- the app's decision

def decide(timed, rest):
    """What the app does with every sentence. The first list runs alone, so its times count."""
    app = os.path.join(ROOT, "ios/EveryKurdishVoice")
    with tempfile.TemporaryDirectory() as out:
        with open(os.path.join(app, "Assistant.swift"), encoding="utf-8") as f: source = f.read()
        # The Mac build has no battery level, so battery questions would look unknown: pretend 50%, as catalog/run-tests.sh does.
        source, n = re.subn(r"(#else\s+return )nil(\s+#endif\s+\}\s+\}\s+extension QuickAnswer\.Action)", r"\g<1>50\2", source)
        if n != 1: sys.exit("Assistant.swift: battery stub not found, see catalog/run-tests.sh")
        with open(os.path.join(out, "Assistant.swift"), "w", encoding="utf-8") as f: f.write(source)
        files = [os.path.join(app, f + ".swift") for f in "VoiceCommand VoiceCommands VoiceCommandCatalog CommandMatcher Routing SpokenTime WakeWord "
                 "Calling Reminders KurdishText LanguageSettings Theme DesignA".split()]
        files += [os.path.join(out, "Assistant.swift"), os.path.join(ROOT, ".scratch/reminders/MacTheme.swift"), os.path.join(HERE, "main.swift")]
        os.makedirs(os.path.dirname(LOCK), exist_ok=True)
        # Apple's python3 points SDKROOT at the command line tools, which can't build SwiftUI code.
        sdk = subprocess.check_output(["xcrun", "--sdk", "macosx", "--show-sdk-path"], text=True, env={k: v for k, v in os.environ.items() if k != "SDKROOT"}).strip()
        build = subprocess.run(["lockf", "-k", LOCK, "swiftc", "-O", "-wmo", *files, "-o", out + "/run"], capture_output=True, text=True, env={**os.environ, "SDKROOT": sdk})
        if build.returncode: sys.exit("\n".join(l for l in build.stderr.splitlines() if "error" in l) or build.stderr)
        def start(texts):
            files = [tempfile.TemporaryFile("w+", encoding="utf-8", dir=out) for _ in range(2)]
            files[0].write("\n".join(texts) + "\n"); files[0].seek(0)
            return subprocess.Popen([out + "/run"], stdin=files[0], stdout=files[1]), files[1], len(texts)

        def finish(job):
            process, output, count = job
            if process.wait(): sys.exit("the Swift program failed")
            output.seek(0)
            rows = [line.rstrip("\n").split("\t") for line in output]
            assert len(rows) == count, f"{len(rows)} answers for {count} sentences"
            return [(float(match), float(all), kind, names.split("|") if names else []) for match, all, kind, names in rows]

        began = time.monotonic()
        first = finish(start(timed))
        jobs = [start(rest[:len(rest) // 2]), start(rest[len(rest) // 2:])]
        results = first + finish(jobs[0]) + finish(jobs[1])
        print(f"{time.monotonic() - began:.0f} s for {len(results)} sentences, after the build", file=sys.stderr)
        return results


def verdict(command, kind, names):
    right = {command, *ALSO_RIGHT.get(command, [])}
    if kind == "none": return "nothing"
    if kind == "run": return "first" if names[0] in right else "wrong"
    return "shown" if right & set(names) else "others"


# ---- report

def percent(n, of): return f"{100 * n / of:.1f}%" if of else "–"


def interval(by_command, other=None):
    """95% range of "right first time", or of its lead over `other`: whole commands are redrawn, as their sentences are alike."""
    rng, values = random.Random(SEED), []
    names = sorted(set(by_command) & set(other)) if other else sorted(by_command)
    share = lambda d, picked: sum(d[c][0] for c in picked) / sum(d[c][1] for c in picked)
    for _ in range(2000):
        picked = [rng.choice(names) for _ in names]
        values.append(share(by_command, picked) - (share(other, picked) if other else 0))
    values.sort()
    exact = share(by_command, names) - (share(other, names) if other else 0)
    return [round(100 * v) for v in (exact, values[50], values[1949])]


def main(everything):
    with open(os.path.join(HERE, "mistakes.json"), encoding="utf-8") as f: tables = json.load(f)
    voice = {code: table for _, code, table in DIALECTS}
    label = {code: name for name, code, _ in DIALECTS}
    said, order = commands()
    # command, code, clean, misheard or example, the sentence, what the app gets
    cases = [(command, code, "clean", text, text) for command, code, text in said]
    timed = len(cases)
    for command, code, text in said:
        rng = random.Random(f"{SEED} {code} {text}")  # adding a sentence leaves the others' mistakes alone
        cases += [(command, code, "misheard", text, mishear(text, tables[voice[code]], rng)) for _ in range(COPIES)]
    cases += examples(order)
    talk = ordinary()
    results = decide([c[4] for c in cases[:timed]], [c[4] for c in cases[timed:]] + [t[3] for t in talk])

    commit = subprocess.check_output(["git", "-C", ROOT, "log", "-1", "--format=%h, %cd", "--date=format:%d %B %Y", "--", "ios/EveryKurdishVoice"], text=True).strip()
    changed = subprocess.check_output(["git", "-C", ROOT, "status", "--porcelain", "--", "ios/EveryKurdishVoice"], text=True)
    print(f"App code last changed in {commit}{', plus uncommitted changes' if changed else ''}. Seed {SEED}.\n")
    tally, by_command = Counter(), defaultdict(lambda: defaultdict(lambda: [0, 0]))
    outcomes = []
    for case, (_, _, kind, names) in zip(cases, results):
        command, code, column = case[:3]
        v = verdict(command, kind, names)
        outcomes.append((case, v, kind, names))
        tally[code, column] += 1; tally[code, column, v] += 1
        tally[code, column, "older"] += v == "wrong" and names[0].startswith("older")
        pair = by_command[code, column][command]
        pair[0] += v == "first"; pair[1] += 1
    codes = [d[1] for d in DIALECTS if tally[d[1], "clean"]]

    def table(title, note, header, rows):
        print(f"### {title}\n\n{note}\n")
        print("| | " + " | ".join(header) + " |\n|---|" + "---:|" * len(header))
        for name, cells in rows: print(f"| {name} | " + " | ".join(cells) + " |")
        print()

    names_of = [label[c] for c in codes]
    for column, title, note in (("clean", "Clean sentences", "Spelled correctly."), ("misheard", "Misheard sentences", f"The same sentences, {COPIES} times each, with the speech models' kinds of letter mistakes.")):
        rows = [("Sentences tried", [str(tally[c, column]) for c in codes])]
        if column == "clean": rows.append(("Words per sentence, average", [f"{statistics.mean(len(text.split()) for _, code, text in said if code == c):.1f}" for c in codes]))
        for v, name in (("first", "**Right command first time**"), ("range", "95% range"), ("shown", "Right command among the 3 shown"), ("others", "Buttons shown, none right"),
                        ("wrong", "Wrong action at once"), ("older", "… of which calls, Help, reminders or fixed answers"), ("nothing", "Nothing found")):
            rows.append((name, ["{1}–{2}%".format(*interval(by_command[c, column])) if v == "range" else percent(tally[c, column, v], tally[c, column]) for c in codes]))
        table(title, note, names_of, rows)
    table("Check: the catalogue's own example sentences", "From `words-to-check.md`. These should nearly all work; the app was built on them.", names_of,
          [("Sentences tried", [str(tally[c, "example"]) for c in codes]), ("Right command first time", [percent(tally[c, "example", "first"], tally[c, "example"]) for c in codes])])

    heard = [(t, kind, names) for t, (_, _, kind, names) in zip(talk, results[len(cases):])]
    rows = []
    for which, kind_name in (("whole", "Whole sentences"), ("piece", "Pieces of 2–5 words")):
        for column in ("clean", "misheard"):
            got = {c: [(k, n) for t, k, n in heard if t[:3] == (c, which, column)] for c in codes}
            rows.append((f"**{kind_name}, {column}**", [str(len(got[c])) if got[c] else "no text" for c in codes]))
            for name, test in (("a command ran", lambda k, n: k == "run" and not n[0].startswith("older")), ("calls, Help, reminders or answers acted", lambda k, n: k == "run" and n[0].startswith("older")),
                               ("buttons shown", lambda k, n: k == "choose")):
                rows.append((f"– {name}", [f"{sum(test(k, n) for k, n in got[c])} ({percent(sum(test(k, n) for k, n in got[c]), len(got[c]))})" if got[c] else "–" for c in codes]))
    table("False triggers on ordinary speech", "Real transcripts in which nobody asked the app for anything. Misheard here is what the model really wrote.", names_of, rows)
    print("Commands that ran:\n")
    for (code, which, column, text), kind, names in heard:
        if kind == "run" and not names[0].startswith("older"): print(f"- {label[code]}, {which}, {column}: «{text[:90]}» → {names[0]}")
    acted = Counter(names[0].split(" «")[0] for _, kind, names in heard if kind == "run" and names[0].startswith("older"))
    print("\nThe older parts that acted: " + ", ".join(f"{name[7:]} {n}" for name, n in acted.most_common()) + ".\n")

    rows = []
    for column, name in ((0, "Matching"), (1, "The whole decision")):
        times = {c: sorted(r[column] / 1000 for case, r in zip(cases[:timed], results) if case[1] == c) for c in codes}
        rows += [(f"{name}, median", [f"{statistics.median(times[c]):.1f} ms" for c in codes]), (f"{name}, slowest", [f"{times[c][-1]:.1f} ms" for c in codes])]
    table("Time", "On this Mac, optimised build, clean sentences, one at a time. Other work on the Mac makes it slower.", names_of, rows)

    print("### Is Sorani the best?\n\nRight first time, Sorani minus the other dialect, on the commands both have. In brackets the 95% range: if it includes 0, the difference may be chance.\n")
    print("| Compared with | Commands | Clean | Misheard |\n|---|---:|---:|---:|")
    for code in codes[1:]:
        cells = ["{:+d} points ({:+d} to {:+d})".format(*interval(by_command["ckb", c], by_command[code, c])) for c in ("clean", "misheard")]
        print(f"| {label[code]} | {len(set(by_command['ckb', 'clean']) & set(by_command[code, 'clean']))} | {cells[0]} | {cells[1]} |")

    def show(kind, names): return "nothing" if kind == "none" else ("did " if kind == "run" else "showed ") + ", ".join(n if len(n) < 50 else n[:50] + "…»" for n in names)
    clean_misses = [o for o in outcomes if o[0][2] == "clean" and o[1] != "first"]
    # Worst first: a wrong action, then the commands missed in the largest share of their clean sentences. One sentence per command.
    asked, missed = Counter(o[0][0] for o in outcomes if o[0][2] == "clean"), Counter(o[0][0] for o in clean_misses if o[1] in ("nothing", "others"))
    picked, used, shares = [], set(), Counter()
    def take(pool, limit):
        while pool and len(picked) < limit:
            pool = [o for o in pool if o[0][0] not in used]
            if not pool: return
            best = min(pool, key=lambda o: (shares[o[0][1]], -missed[o[0][0]] / asked[o[0][0]], o[0][0]))  # dialects take turns
            picked.append(best); used.add(best[0][0]); shares[best[0][1]] += 1
    take([o for o in clean_misses if o[1] == "wrong"], 10)
    take([o for o in clean_misses if o[1] in ("nothing", "others") and o[0][1] != "bad-latn"], 20)
    print("\n### 20 useful failures\n\nChosen by rule, all from clean sentences: up to 10 wrong actions, then the commands missed most often; one per command, dialects in turn.\n")
    print("| Dialect | Said | Expected | What happened |\n|---|---|---|---|")
    for (command, code, _, text, _), _, kind, names in picked: print(f"| {label[code]} | {text} | {command} | {show(kind, names)} |")
    if everything:
        print("\n### Every clean sentence that failed\n")
        for (command, code, _, text, _), v, kind, names in clean_misses: print(f"{v}\t{code}\t{command}\t{text}\t{show(kind, names)}")


if __name__ == "__main__":
    if sys.argv[1:2] == ["learn"]: learn(sys.argv[2] if len(sys.argv) > 2 else ROOT)
    else: main("failures" in sys.argv)
