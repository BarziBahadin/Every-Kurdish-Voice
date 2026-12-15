// Run against an idle local studio. Exercises its real model processes and temporary files.
import assert from 'node:assert/strict';
import { readdir, readFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { setTimeout as delay } from 'node:timers/promises';
import { maxSeconds, sampleRate, wav } from './audio.mjs';

const base = 'http://127.0.0.1:4173';
const files = async () => (await readdir(tmpdir())).filter(name => /^ekv-.*\.wav$/.test(name));
const before = new Set(await files());
const residual = async () => (await files()).filter(name => !before.has(name));
async function until(check) {
  for (let i = 0; i < 1000; i++) {
    if (await check()) return;
    await delay(10);
  }
  assert.fail('Timed out waiting for the local audio file lifecycle');
}
function post(model, body, signal) {
  return fetch(base + '/v1/transcriptions?model=' + model, {
    method: 'POST', headers: { 'Content-Type': 'audio/wav' }, body, signal,
  });
}

const available = await (await fetch(base + '/models.json')).json();
const silence = wav(new Float32Array(maxSeconds * sampleRate));
const oversized = new Blob([silence, new Uint8Array(2)]);
for (const [model, path] of [
  ['hawrami-whisper', '../ios/EveryKurdishVoice/hawrami-comparison.wav'],
  ['omni-300m', '../.scratch/omniasr-evaluation/local/sorani-dev/10874470591371837692.wav'],
]) {
  if (!available.includes(model)) {
    console.log(model, 'skipped: model file not on this Mac');
    continue;
  }
  const audio = await readFile(new URL(path, import.meta.url));
  assert.equal((await (await post(model, silence)).json()).status, 'no_speech');
  assert.equal((await post(model, oversized)).status, 413);
  const controller = new AbortController();
  const canceled = assert.rejects(post(model, audio, controller.signal), { name: 'AbortError' });
  await until(async () => (await residual()).length === 1);
  controller.abort();
  await canceled;
  await until(async () => (await residual()).length === 0);
  const padded = Buffer.from(await silence.arrayBuffer());
  audio.copy(padded, 44, 44);
  const response = await post(model, padded);
  const result = await response.json();
  assert.equal(response.status, 200, result.message);
  assert.equal(result.status, 'final');
  assert.equal(result.audio_ms, 29000);
  assert.ok(result.text.trim());
  assert.deepEqual(await residual(), []);
  console.log(model, 'silence, limit, cancellation, cleanup and next 29-second clip passed', result.server_ms, 'ms');
}
