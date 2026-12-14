export const sampleRate = 16000;
export const maxSeconds = 29;

export function wav(samples) {
  if (!samples.length || samples.length > maxSeconds * sampleRate) {
    throw new RangeError('Choose a nonempty recording up to 29 seconds long.');
  }
  const bytes = new DataView(new ArrayBuffer(44 + samples.length * 2));
  function label(offset, text) {
    for (let i = 0; i < text.length; i++) bytes.setUint8(offset + i, text.charCodeAt(i));
  }
  label(0, 'RIFF');
  bytes.setUint32(4, bytes.byteLength - 8, true);
  label(8, 'WAVEfmt ');
  bytes.setUint32(16, 16, true);
  bytes.setUint16(20, 1, true);
  bytes.setUint16(22, 1, true);
  bytes.setUint32(24, sampleRate, true);
  bytes.setUint32(28, sampleRate * 2, true);
  bytes.setUint16(32, 2, true);
  bytes.setUint16(34, 16, true);
  label(36, 'data');
  bytes.setUint32(40, samples.length * 2, true);
  samples.forEach((value, i) => {
    const pcm = Math.max(-32768, Math.min(32767, Math.round(value * 32768)));
    bytes.setInt16(44 + i * 2, pcm, true);
  });
  return new Blob([bytes.buffer], { type: 'audio/wav' });
}

// Match the project's NFC, punctuation and whitespace rules in score.py.
function normalize(text) {
  return text.normalize('NFC').replace(/\p{P}/gu, '').trim().replace(/\s+/gu, ' ');
}

function errorRate(reference, prediction) {
  const row = Array.from({ length: prediction.length + 1 }, (_, i) => i);
  for (const unit of reference) {
    let previous = row[0]++;
    prediction.forEach((candidate, i) => {
      const above = row[i + 1];
      row[i + 1] = Math.min(above + 1, row[i] + 1, previous + Number(unit !== candidate));
      previous = above;
    });
  }
  return row.at(-1) / reference.length;
}

export function scores(reference, prediction) {
  const expected = normalize(reference);
  const actual = normalize(prediction);
  if (!expected) return null;
  return {
    cer: errorRate([...expected], [...actual]),
    wer: errorRate(expected.split(' '), actual ? actual.split(' ') : []),
  };
}
