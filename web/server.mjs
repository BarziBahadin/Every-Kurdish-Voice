import { createServer } from 'node:http';
import { access, readFile, writeFile, unlink } from 'node:fs/promises';
import { createHash, randomUUID } from 'node:crypto';
import { execFile } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import { maxSeconds, sampleRate } from './audio.mjs';

// Serve only the studio and the two approved public clips on this Mac.
const files = new Map([
  ['/', ['index.html', 'text/html']],
  ['/studio.css', ['studio.css', 'text/css']],
  ['/icon.svg', ['../docs/design/icons/F3-three-waves.svg', 'image/svg+xml']],
  ['/studio.mjs', ['studio.mjs', 'text/javascript']],
  ['/audio.mjs', ['audio.mjs', 'text/javascript']],
  ['/hawrami-comparison.wav', ['../ios/EveryKurdishVoice/hawrami-comparison.wav', 'audio/wav']],
  ['/hawrami-sample.wav', ['../ios/EveryKurdishVoice/LocalAssets/hawrami-sample.wav', 'audio/wav']],
]);

const read = path => readFile(new URL(path, import.meta.url));
const { fixtures, models } = JSON.parse(await read('../docs/backend/fixtures.json'));
const whisper = JSON.parse(await read('../.scratch/omniasr-evaluation/simulator-result.json'));
const omni = JSON.parse(await read('../.scratch/omniasr-evaluation/mac-result.json'));
const clips = [];
for (const fixture of fixtures) {
  const source = files.get('/' + fixture.file);
  if (!source) continue;
  const audio = await read(source[0]).catch(() => null);
  if (!audio || createHash('sha256').update(audio).digest('hex') !== fixture.sha256) {
    console.warn('Skipping missing or mismatched recording', fixture.file);
    continue;
  }
  const predictions = { [fixture.local_baseline_model]: fixture.local_baseline_prediction };
  if (fixture.sha256 === whisper.sample_sha256) predictions['hawrami-whisper'] = whisper.prediction;
  if (fixture.sha256 === omni.sample_sha256) predictions['omni-300m'] = omni.prediction;
  clips.push({
    name: 'Hawrami sample ' + (fixture.row === 968 ? '01' : '02'),
    file: fixture.file,
    variety: 'Hawrami',
    reference: fixture.reference,
    duration: fixture.frames / 16000,
    predictions,
    omniSeconds: fixture.sha256 === omni.sample_sha256 ? omni.inference_seconds : null,
  });
}
clips.sort((a, b) => a.name.localeCompare(b.name));

const run = promisify(execFile);
const whisperDecoder = fileURLToPath(new URL(
  '../.scratch/kurdish-dictation-day-two/downloads/HostSmoke.app/Contents/MacOS/HostSmoke', import.meta.url
));
const omniRoot = fileURLToPath(new URL('../.scratch/omniasr-evaluation/', import.meta.url));
const venv = join(omniRoot, 'local/venv');
let decoding = false;

// Offer only the models whose files are on this Mac.
async function availableModels() {
  const needs = { 'hawrami-whisper': whisperDecoder, 'omni-300m': join(omniRoot, 'local/omniASR-LLM-300M.pt') };
  const ids = [];
  for (const [id, path] of Object.entries(needs)) {
    if (await access(path).then(() => true, () => false)) ids.push(id);
  }
  return ids;
}

function runOmni(file) {
  // Release the model's GPU memory after each recording on the 8 GB Mac.
  return run(join(venv, 'bin/python'), [
    join(omniRoot, 'run_sample.py'), '--device', 'mps', '--beam-size', '1', '--audio', file,
  ], {
    timeout: 240000,
    env: {
      ...process.env,
      DYLD_LIBRARY_PATH: join(venv, 'lib'),
      PYTORCH_ENABLE_MPS_FALLBACK: '1',
      HF_HUB_OFFLINE: '1',
    },
  });
}

function scriptOf(text) {
  const latin = /\p{Script=Latin}/u.test(text);
  if (/\p{Script=Arabic}/u.test(text)) return latin ? 'mixed' : 'Arab';
  return latin ? 'Latn' : 'unknown';
}

async function transcribe(req, res) {
  const requestId = randomUUID();
  function reply(status, data) {
    res.writeHead(status, {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
      'X-Request-ID': requestId,
    }).end(JSON.stringify({ request_id: requestId, ...data }));
  }
  const fail = (status, code, message) => reply(status, { code, message });
  const host = req.headers.host;
  if (!['127.0.0.1:4173', 'localhost:4173'].includes(host) ||
      (req.headers.origin && req.headers.origin !== 'http://' + host)) {
    return fail(403, 'forbidden', 'Open the studio on this Mac.');
  }
  const alias = new URLSearchParams(req.url.split('?')[1]).get('model') ?? 'auto';
  const model = models.find(item => item.id === (alias === 'auto' ? 'hawrami-whisper' : alias));
  if (!model || !['hawrami-whisper', 'omni-300m'].includes(model.id)) {
    return fail(400, 'invalid_model', 'Choose Hawrami Whisper or Meta OmniASR.');
  }
  if (req.headers['content-type'] !== 'audio/wav' || req.headers['content-encoding']) {
    return fail(415, 'unsupported_audio', 'Send uncompressed WAV audio.');
  }
  const length = Number(req.headers['content-length']);
  if (length > 44 + 2 * maxSeconds * sampleRate) {
    return fail(413, 'audio_too_large', 'Choose a clip up to 29 seconds long.');
  }
  if (!Number.isInteger(length) || length < 46 || length % 2) {
    return fail(400, 'invalid_audio', 'Invalid WAV length.');
  }
  const chunks = [];
  try {
    for await (const chunk of req) chunks.push(chunk);
  } catch {
    return fail(400, 'invalid_audio', 'Recording interrupted.');
  }
  const audio = Buffer.concat(chunks);
  // Both pinned public WAVs understate the RIFF size by eight bytes. Repair only verified copies.
  if (audio.length === length && audio.readUInt32LE(4) === length - 16) {
    const hash = createHash('sha256').update(audio).digest('hex');
    if (fixtures.some(clip => clip.sha256 === hash)) audio.writeUInt32LE(length - 8, 4);
  }
  // shortcut: accept the studio's canonical WAV layout. Other formats go through Import audio.
  if (audio.length !== length || audio.toString('latin1', 0, 4) !== 'RIFF' ||
      audio.readUInt32LE(4) !== length - 8 || audio.toString('latin1', 8, 16) !== 'WAVEfmt ' ||
      audio.readUInt32LE(16) !== 16 || audio.toString('latin1', 36, 40) !== 'data' ||
      audio.readUInt32LE(40) !== length - 44) {
    return fail(400, 'invalid_audio', 'Import this clip through the studio first.');
  }
  if (audio.readUInt16LE(20) !== 1 || audio.readUInt16LE(22) !== 1 ||
      audio.readUInt32LE(24) !== sampleRate || audio.readUInt32LE(28) !== sampleRate * 2 ||
      audio.readUInt16LE(32) !== 2 || audio.readUInt16LE(34) !== 16) {
    return fail(415, 'unsupported_audio', 'Use mono 16 kHz PCM16.');
  }
  if (decoding) {
    res.setHeader('Retry-After', '2');
    return fail(429, 'rate_limited', 'A model is already running. Try again when it finishes.');
  }
  const start = performance.now();
  const file = join(tmpdir(), 'ekv-' + requestId + '.wav');
  let text = '';
  let elapsed = 0;
  if (audio.subarray(44).some(byte => byte !== 0)) {
    const isOmni = model.id === 'omni-300m';
    decoding = true;
    try {
      await writeFile(file, audio, { flag: 'wx', mode: 0o600 });
      if (res.destroyed) return;
      const started = performance.now();
      const job = isOmni ? runOmni(file) : run(whisperDecoder, [file], { timeout: 30000 });
      res.once('close', () => {
        if (!res.writableEnded) job.child.kill();
      });
      const { stdout } = await job;
      if (isOmni) {
        const result = JSON.parse(stdout);
        text = result.prediction.trim();
        elapsed = result.inference_ms;
      } else {
        text = stdout.trim();
        elapsed = Math.round(performance.now() - started);
      }
    } catch (error) {
      if (res.destroyed) return;
      if (error.killed) return fail(504, 'deadline_exceeded', 'Try a shorter clip.');
      if (isOmni) return fail(500, 'internal_error', 'Meta OmniASR failed to run. Check the local model and available memory.');
      return fail(500, 'internal_error', 'Could not run the local Hawrami decoder.');
    } finally {
      decoding = false;
      await unlink(file).catch(error => {
        if (error.code !== 'ENOENT') console.error('Temporary WAV cleanup failed:', error.code);
      });
    }
  }
  reply(200, {
    status: text ? 'final' : 'no_speech', text, model: model.id, revision: model.revision,
    variety: 'unknown', script: scriptOf(text),
    audio_ms: Math.ceil((length - 44) * 500 / sampleRate),
    queue_ms: 0, inference_ms: elapsed, server_ms: Math.round(performance.now() - start),
  });
}

createServer(async (req, res) => {
  if (req.method === 'POST' && req.url.split('?')[0] === '/v1/transcriptions') {
    return transcribe(req, res);
  }
  if (req.method !== 'GET') return res.writeHead(405).end();
  if (req.url === '/samples.json') {
    return res.writeHead(200, { 'Content-Type': 'application/json' }).end(JSON.stringify(clips));
  }
  if (req.url === '/models.json') {
    return res.writeHead(200, { 'Content-Type': 'application/json' }).end(JSON.stringify(await availableModels()));
  }
  const file = files.get(req.url);
  if (!file) return res.writeHead(404).end();
  try {
    const data = await read(file[0]);
    res.writeHead(200, { 'Content-Type': file[1], 'Content-Length': data.length }).end(data);
  } catch {
    res.writeHead(404).end();
  }
}).listen(4173, '127.0.0.1', () => console.log('Open http://127.0.0.1:4173'));
