# Tries train-word additions to the Southern list and weight grids; picks on dev, reports held-out. Run from .scratch/dialect.
import json,re
from collections import defaultdict
sp=json.load(open('../../ios/EveryKurdishVoice/Spelling.json'))
norm=lambda t:t.lower().replace('ي','ی').replace('ى','ی').replace('ك','ک').replace('ة','ە').replace('‌','').replace('‍','')
FW=set('ji li bi di de ku ew ez min me xwe ne na wî wê ê û bo jî ser ber re ra hev vê wan bû ye e yê ya ên tu em hûn wek ti kes dibe'.split())
base={'sorani':set(map(norm,sp['ckb'])),'kurmanji':set(map(norm,sp['kmr']))|FW,'southern':set(map(norm,sp['sdh'])),'hawrami':set(map(norm,sp['hac']))}
counts=json.load(open('southern-list/sdh-counts.json'))
U={'sorani':-0.253,'kurmanji':-0.210,'southern':-0.146,'hawrami':-0.223};WW={'sorani':.5,'kurmanji':.5,'southern':1,'hawrami':1}
T={'Sorani':'sorani','Kurmanji':'kurmanji','Badini':'kurmanji','Southern':'southern','Hawrami':'hawrami'}
def share(words,v,t):
    ts=[x for x in re.split(r'[^\w]+',norm(t)) if x and (v=='kurmanji' or len(x)>=3)]
    return sum(x in words[v] for x in ts)/len(ts) if ts else 0
def run(words,lf,wf):
    L=json.load(open(lf));W=json.load(open(wf));c=defaultdict(lambda:[0,0])
    for r in L:
        w=W.get(r['file'])
        if not w: continue
        h={'sorani':(r['live'],r['mean_logp'])}|{m:(w[m]['text'],w[m]['mean_logp']) for m in ['kurmanji','southern','hawrami']}
        g=max(h,key=lambda v:h[v][1]-U[v]+WW[v]*share(words,v,h[v][0]))
        c[r['variety']][1]+=1;c[r['variety']][0]+=g==T[r['variety']]
    return {k:f'{a}/{b}' for k,(a,b) in c.items()}
import sys
for k in [None,10,5,3,2,1]:
  for minus in [False,True]:
    if k is None and minus: continue
    words=dict(base)
    if k:
        add={w for w,n in counts.items() if n>=k}
        if minus: add-=base['sorani']
        words['southern']=base['southern']|add
    print(k,minus,len(words['southern']),'dev',run(words,'live-output.json','whisper-output.json'),'ho',run(words,'heldout-live.json','heldout-whisper.json'))
print('--- grid')
for k in [10,5,3,2,1]:
  for sw in [0.3,0.4,0.5,0.6,0.7]:
    WW['southern']=sw
    words=dict(base); words['southern']=base['southern']|{w for w,n in counts.items() if n>=k}
    d=run(words,'live-output.json','whisper-output.json'); h=run(words,'heldout-live.json','heldout-whisper.json')
    ok=all(eval(v)>=0.8 for v in d.values()) and eval(d['Southern'])>0.85
    print('OK ' if ok else '   ',k,sw,'dev',d,'ho',h)
print('--- grid2')
def tot(d): return sum(int(v.split('/')[0]) for v in d.values())
res=[]
for k in [3,2,1]:
  words=dict(base); words['southern']=base['southern']|{w for w,n in counts.items() if n>=k}
  for sw in [0.6,0.7,0.8,1.0]:
    for kw in [0.5,0.7,0.9,1.2]:
      for so in [0.5,0.7]:
        WW.update(southern=sw,kurmanji=kw,sorani=so)
        d=run(words,'live-output.json','whisper-output.json')
        sh={k2:eval(v) for k2,v in d.items()}
        res.append((min(sh.values()),sh['Southern'],k,sw,kw,so,d))
res.sort(key=lambda x:(-x[0],-x[1]))
for r in res[:8]: print(r)
print('--- heldout of picks')
for k,sw,kw,so in [(1,.7,.7,.5),(1,.7,.7,.7)]:
  words=dict(base); words['southern']=base['southern']|{w for w,n in counts.items() if n>=k}
  WW.update(southern=sw,kurmanji=kw,sorani=so); print(k,sw,kw,so,run(words,'heldout-live.json','heldout-whisper.json'))
print('--- grid3 minus hac/ckb')
res=[]
for k in [3,2,1]:
  words=dict(base); words['southern']=base['southern']|({w for w,n in counts.items() if n>=k}-base['hawrami']-base['sorani'])
  for sw in [0.6,0.7,0.8,1.0]:
    for kw in [0.5,0.7,0.9]:
      for so in [0.5,0.7]:
        WW.update(southern=sw,kurmanji=kw,sorani=so)
        d=run(words,'live-output.json','whisper-output.json')
        sh={k2:eval(v) for k2,v in d.items()}
        res.append((min(sh.values()),sh['Southern'],k,sw,kw,so,d))
res.sort(key=lambda x:(-x[0],-x[1]))
for r in res[:5]:
  k,sw,kw,so=r[2:6]; words=dict(base); words['southern']=base['southern']|({w for w,n in counts.items() if n>=k}-base['hawrami']-base['sorani'])
  WW.update(southern=sw,kurmanji=kw,sorani=so); print(r, 'HO', run(words,'heldout-live.json','heldout-whisper.json'))
print('--- grid4 hawrami weight')
res=[]
for k in [2,1]:
  words=dict(base); words['southern']=base['southern']|({w for w,n in counts.items() if n>=k}-base['hawrami']-base['sorani'])
  for sw in [0.6,0.7,0.8,1.0]:
    for kw in [0.7,0.9]:
      for so in [0.5,0.7]:
        for hw in [1.0,1.3,1.6,2.0]:
          WW.update(southern=sw,kurmanji=kw,sorani=so,hawrami=hw)
          d=run(words,'live-output.json','whisper-output.json')
          sh={k2:eval(v) for k2,v in d.items()}
          if min(sh.values())>=0.8 and sh['Southern']>=0.85: res.append((sum(sh.values()),k,sw,kw,so,hw,d))
res.sort(key=lambda x:-x[0])
for r in res[:6]:
  k,sw,kw,so,hw=r[1:6]; words=dict(base); words['southern']=base['southern']|({w for w,n in counts.items() if n>=k}-base['hawrami']-base['sorani'])
  WW.update(southern=sw,kurmanji=kw,sorani=so,hawrami=hw); print(r,'HO',run(words,'heldout-live.json','heldout-whisper.json'))
print(len(res))
