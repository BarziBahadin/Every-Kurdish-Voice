# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Hawrami decoding variants on the 100 frozen challenge clips (Mac, one job at a time).
Usage: <venv python> -I decode.py <work dir holding hawrami.tsv> <config,config> [prompt]"""
import csv,io,json,subprocess,sys
from pathlib import Path
import pyarrow.parquet as pq, soundfile as sf
ROOT=Path(__file__).resolve().parents[4]; S=Path(sys.argv[1]); W=S/'wavs'; W.mkdir(exist_ok=True)
CLI=ROOT/'.scratch/offline-whisper/local/build/bin/whisper-cli'; MODEL=ROOT/'ios/EveryKurdishVoice/LocalAssets/hawrami-base.bin'
rows=list(csv.DictReader(open(S/'hawrami.tsv',encoding='utf-8'),delimiter='\t',quoting=csv.QUOTE_NONE))
audio=pq.read_table(ROOT/'.scratch/test-audio'/rows[0]['source'],columns=['audio']).column('audio').to_pylist()
for r in rows:
    out=W/f"{r['row']}.wav"
    if out.exists(): continue
    a,sr=sf.read(io.BytesIO(audio[int(r['row'])]['bytes']),dtype='float32'); tmp=W/'tmp.wav'
    sf.write(tmp,a if a.ndim==1 else a.mean(axis=1),sr)
    subprocess.run(['afconvert','-f','WAVE','-d','LEI16@16000','-c','1',str(tmp),str(out)],check=True)
PROMPT=sys.argv[3] if len(sys.argv)>3 else ''
CONFIGS={
 'greedy':['-bs','1','-bo','1'],
 'beam5':['-bs','5','-bo','5'],
 'greedy-nofallback':['-bs','1','-bo','1','-nf'],
 'greedy-sns':['-bs','1','-bo','1','-sns'],
 'greedy-prompt':['-bs','1','-bo','1','--prompt',PROMPT],
 'greedy-nolatin':['-bs','1','-bo','1','--suppress-regex','^ ?[A-Za-z0-9]+$'],
}
for name in sys.argv[2].split(','):
    out=S/f'{name}.json'
    if out.exists(): continue
    clips=[]
    for r in rows:
        p=subprocess.run([str(CLI),'-m',str(MODEL),'-t','2','-nt','-np','-l','fa',*CONFIGS[name],'-f',str(W/f"{r['row']}.wav")],capture_output=True,text=True,errors='replace',check=True)
        clips.append({'row':r['row'],'speaker':r['speaker'],'reference':r['reference'],'prediction':' '.join(p.stdout.split())})
    out.write_text(json.dumps({'config':name,'clips':clips},ensure_ascii=False,indent=1),encoding='utf-8'); print(name,'done',flush=True)
