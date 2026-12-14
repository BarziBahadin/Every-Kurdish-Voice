import assert from 'node:assert/strict';
import { scores, wav } from './audio.mjs';

const clip = wav(new Float32Array([-1, 0, 1]));
const data = new DataView(await clip.arrayBuffer());
assert.equal(clip.type, 'audio/wav');
assert.equal(data.getUint32(24, true), 16000);
assert.equal(data.getUint32(40, true), 6);
assert.equal(data.getInt16(44, true), -32768);
assert.equal(data.getInt16(48, true), 32767);
assert.equal(wav(new Float32Array(464000)).size, 928044);
assert.throws(() => wav([]), RangeError);
assert.throws(() => wav(new Float32Array(464001)), RangeError);
assert.deepEqual(scores('سەعات،  دوانزە.', 'سەعات دوانزە'), { cer: 0, wer: 0 });
assert.deepEqual(scores('a b', 'a c'), { cer: 1 / 3, wer: 0.5 });
assert.equal(scores('تەمامیو', 'تەمامیۊ').cer, 1 / 7);
