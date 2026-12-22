# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
import json,sys,numpy as np,soundfile as sf
from pathlib import Path
S=str(Path(__file__).resolve().parents[5]/'.scratch')+'/'
d=json.load(open(sys.argv[1]))['clips']
fw=[];excl=0
for c in d:
    a,_=sf.read(S+c['wav'] if not c['wav'].startswith('/') else c['wav'],dtype='float32')
    r=np.sqrt(np.mean((a[:len(a)//160*160].reshape(-1,160)*32768)**2,axis=1))
    on80=10*int(np.argmax(r>80)); audio_t=c['first_word_ms']+on80
    i=int(np.argmax(r>220)); on=10*i
    if on<50: excl+=1; continue
    fw.append(audio_t-on)
f=np.array(fw); print(sys.argv[1].split('/')[-1],'n',len(f),'excluded',excl,'median',np.median(f),'p95',np.percentile(f,95),'<=300',round((f<=300).mean(),3))
