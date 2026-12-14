"""Evaluate the first 20 distinct Sorani development prompts in FLEURS archive order."""
import hashlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tarfile
from time import perf_counter

import soundfile as sf

from run_sample import ROOT, REVISION, verify

sys.path.insert(0, str(ROOT.parent / 'kurdish-dictation-day-two'))
from score import distance, normalize

LOCAL = ROOT / 'local'
WAVS = LOCAL / 'sorani-dev'
DATA_REVISION = '70bb2e84b976b7e960aa89f1c648e09c59f894dd'


def prepare():
    verify(LOCAL / 'dev.tsv', 'ef2aee781f92664715d15a8f17c2d788d5e6eeee5731eba2ec513bac32cfd248')
    # The first 16 MiB contain all selected entries, each read to its full WAV length.
    archive = LOCAL / 'dev-prefix.tar.gz'
    verify(archive, '0766c8a760fa2816126f999ee3efcd923a3645a0b39ca7996365b0769d91dcac')
    rows = [line.split('\t') for line in (LOCAL / 'dev.tsv').read_text().splitlines()]
    by_name = {row[1]: row for row in rows}
    previous = json.loads((ROOT / 'sorani-test.json').read_text())['clips']
    prompts = {normalize(c['reference']) for c in previous}
    hashes = {c['sha256'] for c in previous}
    ids = {c['id'] for c in previous}
    WAVS.mkdir(exist_ok=True)
    clips = []
    with tarfile.open(archive, 'r|gz') as tar:
        for entry in tar:
            if not entry.isfile():
                continue
            name = Path(entry.name).name
            key, _, ref, _, _, frames, gender = by_name[name]
            if key in ids or normalize(ref) in prompts or int(frames) > 29 * 16000:
                continue
            data = tar.extractfile(entry).read()
            audio, rate = sf.read(io.BytesIO(data))
            if rate != 16000 or audio.shape != (int(frames),) or not normalize(ref):
                raise ValueError(name)
            path = WAVS / name
            sf.write(path, audio, rate, subtype='PCM_16')
            digest = hashlib.sha256(path.read_bytes()).hexdigest()
            if digest in hashes:
                continue
            ids.add(key)
            hashes.add(digest)
            prompts.add(normalize(ref))
            clips.append(dict(id=key, file=name, gender=gender, reference=ref, frames=len(audio),
                              sha256=digest, source_sha256=hashlib.sha256(data).hexdigest()))
            if len(clips) == 20:
                return clips
    raise ValueError('Need 20 distinct clips')


def scores(reference, prediction):
    result = {}
    for prefix, ref, hyp in [('raw', reference, prediction),
                             ('normalized', normalize(reference), normalize(prediction))]:
        for metric, a, b in [('cer', ref, hyp), ('wer', ref.split(), hyp.split())]:
            result[f'{prefix}_{metric}'] = dict(edits=distance(a, b), units=len(a))
    return result


def main():
    clips = prepare()
    start = perf_counter()
    report = dict(model='facebook/omniASR-LLM-300M', revision=REVISION, device='Mac MPS',
                  dtype='BF16', beam_size=1, language_prompt=None, load_policy='fresh process per clip',
                  dataset='Google FLEURS, Conneau et al.', dataset_revision=DATA_REVISION,
                  split='ckb_iq/dev', license='CC BY 4.0', speaker_ids=None, clips=clips)
    for i, clip in enumerate(clips, 1):
        begin = perf_counter()
        command = [sys.executable, str(ROOT / 'run_sample.py'), '--device', 'mps',
                   '--beam-size', '1', '--audio', str(WAVS / clip['file'])]
        try:
            run = subprocess.run(command, capture_output=True, text=True, check=True, timeout=300)
            result = json.loads(run.stdout)
            clip['load_seconds'] = result['load_ms'] / 1000
            clip['inference_seconds'] = result['inference_ms'] / 1000
            clip['prediction'] = result['prediction']
            clip['scores'] = scores(clip['reference'], clip['prediction'])
            clip['status'] = 'final' if clip['prediction'] else 'empty'
        except subprocess.TimeoutExpired:
            clip.update(status='failed', error='300 second timeout')
        except subprocess.CalledProcessError as error:
            clip.update(status='failed', error=error.stderr[-1000:])
        clip['wall_seconds'] = perf_counter() - begin
        print(i, clip['id'], clip['status'], round(clip['wall_seconds'], 2), flush=True)
        (LOCAL / 'sorani-cold-progress.json').write_text(json.dumps(report, ensure_ascii=False, indent=2))
    report['elapsed_seconds'] = perf_counter() - start
    scored = [c for c in clips if 'scores' in c]
    totals = dict(attempted=len(clips), successful=sum(c['status'] == 'final' for c in clips),
                  scored=len(scored), audio_seconds=sum(c['frames'] for c in scored) / 16000,
                  inference_seconds=sum(c['inference_seconds'] for c in scored))
    totals['failed'] = len(clips) - totals['successful']
    if scored:
        totals['rtf'] = totals['inference_seconds'] / totals['audio_seconds']
        for metric in scored[0]['scores']:
            edits = sum(c['scores'][metric]['edits'] for c in scored)
            units = sum(c['scores'][metric]['units'] for c in scored)
            totals[metric] = dict(edits=edits, units=units, rate=edits / units)
    report['totals'] = totals
    assert totals['attempted'] == 20 and totals['scored'] >= totals['successful']
    print(totals)
    (ROOT / 'sorani-dev.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')


if __name__ == '__main__':
    main()
