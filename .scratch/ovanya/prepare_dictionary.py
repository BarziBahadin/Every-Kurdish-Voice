# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Extract repeated spellings from public training transcripts only."""
import json
import re
from collections import Counter
from pathlib import Path

import pyarrow.parquet as pq

root = Path(__file__).resolve().parents[2]
cache = root / ".scratch/ovanya/licensing/local"
regions = root / ".scratch/offline-whisper/local/regions"


phrases = {}


def vocabulary(code, lines):
    counts = Counter()
    pairs = Counter()
    for line in set(lines):
        text = line.replace("ي", "ی").replace("ك", "ک")
        tokens = list(re.finditer(r"\b[\u0621-\u063a\u0641-\u064aپچژڕڵڤکگھەیێۆۊ]+\b", text))
        counts.update({token.group() for token in tokens if len(token.group()) >= 4})
        pairs.update({left.group() + " " + right.group() for left, right in zip(tokens, tokens[1:])
                      if text[left.end():right.start()] == " "})
    phrases[code] = sorted(pair for pair, count in pairs.items() if count >= 3)
    return sorted(word for word, count in counts.items() if count >= 3)


words = {"ckb": vocabulary("ckb", (line.split("\t")[2] for line in
                           (cache / "fleurs-ckb-train.tsv").read_text().splitlines()))}
for code, path in [("hac", cache / "hawrami-train.parquet"), ("sdh", regions / "sdh-train.parquet")]:
    words[code] = vocabulary(code, pq.read_table(path, columns=["sentence"])["sentence"].to_pylist())

# Original starter vocabulary. Regional repacks have unresolved reuse terms.
words["kmr"] = sorted(set("""
silav spas rojbaş başî çawa çi navê heval hevalên malbat malbata zarok zarokên
dibistan dibistanê xwendin xwendekar pirtûk pirtûka pirtûkxane zanîngeh mamoste
kurdî kurmancî ziman zimanê gotin gotina axaftin deng dengê dengdan
nivîs nivîsîn wergerandin peyv peyvên hevok bersiv pirs pirsgirêk çare çareserî
îro sibê sibeh şev şevê êvar êvarê niha paşê berî roja rojane rojên rojhilat
hefte hefteyê heftane mehê salê saet saetê deqîqe demjimêr duşem sêşem çarşem
pêncşem înê şemî yekşem yekşemê yek du sê çar pênc şeş heft heşt neh deh yazdeh
diwanzdeh derman bijîşk nexweşxane tenduristî nexweş baştir xwarin vexwarin avê
çay qehwe nanê şîv taştê malê malbatê bajar bajarê gund gundê welat welatê
rêya derî dikan bazar karê civîn civîna telefon peyam peyama agahî nûçe hewa
baran berf tav roj çiya çem baxçe daristan xwezayî dinya mirovan kesek herkesî
çûn hatin dibêjim dibêje dikim dike dikin dixwazim dixwaze dikarim dikarî
dikare dibînim dibîne heye hene tune nekin bike bikin bide bidin bîne bibîr
bîranîn bîranîna guherandin guherîne betal tomar tomarkirin destpêk dawî
bêje bibêje careke din jî ji bo li ser heta lêbelê heke çimkî rehet
xweş gelek pir baş girîng mezin biçûk rast nû kevn zû dereng hêdî hemû herdem
""".split()))
phrases["kmr"] = [
    "ez dikim", "tu dikî", "ew dike", "em dikin", "hûn dikin", "ew dikin",
    "ez dixwazim", "tu dixwazî", "ew dixwaze", "em dixwazin", "hûn dixwazin",
    "ez dikarim", "tu dikarî", "ew dikare", "em dikarin", "hûn dikarin",
    "roj baş", "gelek spas", "ji bo", "ji kerema", "kerema xwe", "bi xêr",
    "xêr hatî", "navê min", "saet çend", "çawa yî", "tu çawa", "di nav",
    "di malê", "li malê", "zimanê kurdî", "roja yekşemê", "hefteya din"
]
assert words.keys() == phrases.keys() and all(phrases.values())
print({code: len(entries) for code, entries in phrases.items()})
words.update({code + "_pairs": entries for code, entries in phrases.items()})
(root / "EveryKurdishVoice/Spelling.json").write_text(json.dumps(words, ensure_ascii=False, indent=2) + "\n")
print({code: len(entries) for code, entries in words.items()})
