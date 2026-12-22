# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
# Counts words in the DOLMA Southern TRAIN split (never test). Run with the live-sorani venv python.
import json,re,collections,pyarrow.parquet as pq,sys
from pathlib import Path
S=str(Path(__file__).resolve().parents[2])  # .scratch
tr=pq.read_table(S+'/offline-whisper/local/regions/sdh-train.parquet',columns=['sentence','speaker_id']).to_pydict()
te=pq.read_table(S+'/test-audio/dolma-speech/southern_kurdish_test-00000-of-00001.parquet',columns=['sentence','speaker_id']).to_pydict()
norm=lambda t:t.lower().replace('ي','ی').replace('ى','ی').replace('ك','ک').replace('ة','ە').replace('‌','').replace('‍','')
print('train',len(tr['sentence']),'test',len(te['sentence']))
print('sentence overlap',len(set(map(str.strip,tr['sentence']))&set(map(str.strip,te['sentence']))))
print('speaker overlap',len(set(tr['speaker_id'])&set(te['speaker_id'])))
c=collections.Counter(w for s in tr['sentence'] for w in re.split(r'[^\w]+',norm(s)) if len(w)>=3 and not w.isdigit())
json.dump(c,open('southern-list/sdh-counts.json','w'),ensure_ascii=False)
print('distinct',len(c),'>=2',sum(v>=2 for v in c.values()),'>=3',sum(v>=3 for v in c.values()))
