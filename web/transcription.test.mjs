// Run with node web/transcription.test.mjs while the local studio is running.
import assert from 'node:assert/strict';
import { sampleRate, wav } from './audio.mjs';

const studio = 'http://127.0.0.1:4173';
async function transcribe(body, status, model = 'auto') {
  const response = await fetch(studio + '/v1/transcriptions?model=' + model, {
    method: 'POST', body,
  });
  const result = await response.json();
  assert.equal(response.status, status, result.message);
  assert.equal(result.request_id, response.headers.get('x-request-id'));
  return result;
}

const silence = wav(new Float32Array(sampleRate));
assert.equal((await transcribe(silence, 200)).status, 'no_speech');
assert.equal((await transcribe(silence, 400, 'other')).code, 'invalid_model');
const quiet = await transcribe(silence, 200, 'omni-300m');
assert.equal(quiet.status, 'no_speech');
assert.equal(quiet.model, 'omni-300m');
assert.equal((await transcribe(silence.slice(0, 50, 'audio/wav'), 400)).code, 'invalid_audio');

const available = await (await fetch(studio + '/models.json')).json();
const clips = await (await fetch(studio + '/samples.json')).json();
assert.equal(clips.length, 2);
for (const clip of clips) {
  const audio = await (await fetch(studio + '/' + clip.file)).blob();
  const result = await transcribe(audio, 200, 'hawrami-whisper');
  assert.equal(result.status, 'final');
  assert.equal(result.model, 'hawrami-whisper');
  assert.equal(result.audio_ms, Math.round(clip.duration * 1000));
  assert.equal(result.text, clip.predictions[result.model]);
  console.log(clip.name, result.server_ms, 'ms', result.text);
  // Use the clip without a saved Meta prediction to exercise fresh inference.
  if (!clip.predictions['omni-300m'] && available.includes('omni-300m')) {
    const meta = await transcribe(audio, 200, 'omni-300m');
    assert.equal(meta.model, 'omni-300m');
    assert.equal(meta.status, 'final');
    assert.equal(meta.audio_ms, result.audio_ms);
    assert.ok(meta.text.trim() && meta.inference_ms > 0);
    console.log(clip.name, meta.model, meta.server_ms, 'ms', meta.text);
  }
}
