import { maxSeconds, sampleRate, scores, wav } from './audio.mjs';

const $ = selector => document.querySelector(selector);
const audio = $('#audio');
const canvas = $('canvas');
const models = { 'hawrami-whisper': 'Hawrami Whisper', 'omni-300m': 'Meta OmniASR' };
const titles = { studio: 'Dictation studio', clips: 'Clips', results: 'Results' };
const clips = [];
let available = Object.keys(models);
let current;
let loading = false;

const time = seconds => '0:' + seconds.toFixed(2).padStart(5, '0');
const percent = value => (value * 100).toFixed(1) + '%';

function navigate(page) {
  audio.pause();
  $('#message').textContent = '';
  $('h1').textContent = titles[page];
  for (const section of document.querySelectorAll('main section')) section.hidden = section.id !== page;
  for (const button of document.querySelectorAll('nav button')) {
    if (button.dataset.page === page) button.setAttribute('aria-current', 'page');
    else button.removeAttribute('aria-current');
  }
  if (page === 'clips') {
    $('#list').replaceChildren();
    for (const clip of clips) {
      const button = document.createElement('button');
      button.textContent = clip.name;
      const meta = document.createElement('small');
      meta.textContent = clip.variety + ' · ' + clip.duration.toFixed(2) + ' s';
      button.append(meta);
      button.onclick = () => openClip(clip);
      $('#list').append(button);
    }
  }
  if (page === 'results') {
    $('#samples').replaceChildren();
    for (const clip of clips) {
      for (const [id, text] of Object.entries(clip.predictions)) {
        const result = scores(clip.reference, text);
        const timing = id === 'omni-300m' && clip.omniSeconds ? clip.omniSeconds.toFixed(2) + ' s' : '—';
        const row = $('#samples').insertRow();
        for (const value of [clip.name, models[id], percent(result.cer), percent(result.wer), timing]) {
          row.insertCell().textContent = value;
        }
      }
    }
  }
}

for (const button of document.querySelectorAll('nav button')) {
  button.onclick = () => navigate(button.dataset.page);
}
$('#helpButton').onclick = () => $('#helpDialog').showModal();

function showResults() {
  for (const id of Object.keys(models)) {
    const card = $('#' + id);
    const local = current.local?.[id];
    const prediction = local ? local.text : current.predictions[id];
    const source = card.querySelector('small');
    if (local?.message) source.textContent = local.message;
    else if (local) source.textContent = 'This Mac · ' + (local.server_ms / 1000).toFixed(2) + ' s';
    else source.textContent = (prediction ? 'Saved sample result' : '') +
      (available.includes(id) ? (prediction ? '' : 'Ready on this Mac') : (prediction ? ' · ' : '') + 'Model file not on this Mac');
    const output = card.querySelector('p');
    const metrics = card.querySelector('.metrics');
    metrics.replaceChildren();
    const result = prediction && scores(current.reference, prediction);
    metrics.hidden = !result;
    card.querySelector('.copy').hidden = !prediction;
    output.classList.toggle('empty', !prediction);
    if (prediction) output.textContent = prediction;
    else if (local?.message) output.textContent = '';
    else if (local?.status === 'no_speech') output.textContent = 'No speech detected. Try another recording.';
    else output.textContent = available.includes(id) ? 'Choose Transcribe locally to generate text.' : 'This model can’t run here. Saved results still show on the first sample.';
    if (!result) continue;
    for (const [name, value] of [['Character error', result.cer], ['Word error', result.wer]]) {
      const label = document.createElement('span');
      const number = document.createElement('b');
      label.textContent = name;
      number.textContent = percent(value);
      label.append(number);
      metrics.append(label);
    }
  }
}

let activeRun;
$('#cancelRun').onclick = () => activeRun?.abort();
window.addEventListener('pagehide', () => activeRun?.abort());

async function transcribeModel(id, body, signal) {
  const meta = id === 'omni-300m';
  const status = $('#' + id + ' small');
  const started = performance.now();
  status.textContent = meta ? 'Transcribing · May take a minute or more' : 'Transcribing…';
  const elapsed = document.createElement('span');
  elapsed.setAttribute('aria-hidden', 'true');
  status.append(elapsed);
  const timer = setInterval(() => {
    elapsed.textContent = ' · ' + Math.floor((performance.now() - started) / 1000) + ' s';
  }, 1000);
  try {
    const response = await fetch('/v1/transcriptions?model=' + id, {
      method: 'POST', body,
      signal: AbortSignal.any([signal, AbortSignal.timeout(meta ? 250000 : 40000)]),
    });
    const result = await response.json();
    if (!response.ok) return { message: result.message };
    if (result.model !== id) return { message: 'Unexpected model returned. Try again.' };
    return result;
  } catch {
    return { message: signal.aborted ? 'Canceled' : 'Local transcription failed. Try again.' };
  } finally {
    clearInterval(timer);
  }
}

$('#transcribe').onclick = async () => {
  if (loading || !current) return;
  const choice = $('#modelChoice').value;
  const ids = choice === 'both' ? available : [choice];
  const body = wav(current.samples);
  const run = new AbortController();
  activeRun = run;
  busy(true);
  $('#transcribe').hidden = true;
  $('#cancelRun').hidden = false;
  $('#message').textContent = '';
  current.local ??= {};
  const previous = { ...current.local };
  for (const id of ids) current.local[id] = { message: 'Waiting…' };
  showResults();
  try {
    // Keep one decoder in memory at a time and show the first result immediately.
    for (const id of ids) {
      const result = run.signal.aborted ? { message: 'Canceled' } : await transcribeModel(id, body, run.signal);
      if (result.message && previous[id]?.text) {
        current.local[id] = { ...previous[id], message: result.message + ' · Showing previous result' };
      } else {
        current.local[id] = result;
      }
      showResults();
    }
  } finally {
    activeRun = null;
    $('#cancelRun').hidden = true;
    $('#transcribe').hidden = false;
    busy(false);
  }
};

for (const copy of document.querySelectorAll('.copy')) {
  copy.onclick = async () => {
    try {
      await navigator.clipboard.writeText(copy.closest('article').querySelector('p').textContent);
      $('#message').textContent = 'Transcript copied.';
    } catch {
      $('#message').textContent = 'Select the transcript and copy it manually.';
    }
  };
}

function metadata() {
  $('#format').textContent = current.variety + '  ·  16 kHz  ·  Mono';
  $('#reference').textContent = current.reference || 'Add the words you spoke using Edit details.';
  $('#reference').classList.toggle('empty', !current.reference);
  $('#edit').hidden = !!current.file;
}
$('#edit').onclick = () => {
  $('#transcript').value = current.reference;
  $('#variety').value = current.variety;
  $('#details').returnValue = '';
  $('#details').showModal();
};
$('#details').onclose = () => {
  if ($('#details').returnValue !== 'save') return;
  current.reference = $('#transcript').value.trim();
  current.variety = $('#variety').value;
  metadata();
  showResults();
};
$('#export').onclick = () => {
  const manifest = clips.map(({ name, variety, duration, reference, filename }) =>
    ({ name, variety, duration, reference, filename }));
  const link = document.createElement('a');
  link.download = 'voice-clips.json';
  link.href = URL.createObjectURL(new Blob([JSON.stringify(manifest, null, 2)], { type: 'application/json' }));
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 1000);
};

let peaks = [];
function measurePeaks() {
  if (!current) return;
  const { samples } = current;
  const count = Math.ceil(canvas.clientWidth / 5);
  peaks = [];
  for (let i = 0; i < count; i++) {
    const end = Math.floor((i + 1) * samples.length / count);
    let peak = 0;
    for (let j = Math.floor(i * samples.length / count); j < end; j++) {
      peak = Math.max(peak, Math.abs(samples[j]));
    }
    peaks.push(peak);
  }
  const max = Math.max(0.01, ...peaks);
  peaks = peaks.map(peak => Math.pow(peak / max, 0.66));
  draw();
}

function draw() {
  if (!current || !canvas.clientWidth) return;
  const width = canvas.clientWidth;
  const height = canvas.clientHeight;
  const scale = devicePixelRatio;
  if (canvas.width !== Math.round(width * scale) || canvas.height !== Math.round(height * scale)) {
    canvas.width = Math.round(width * scale);
    canvas.height = Math.round(height * scale);
  }
  const context = canvas.getContext('2d');
  context.setTransform(scale, 0, 0, scale, 0, 0);
  context.clearRect(0, 0, width, height);
  const cursor = width * audio.currentTime / current.duration;
  context.lineWidth = 3;
  context.lineCap = 'round';
  peaks.forEach((peak, index) => {
    const x = (index + 0.5) * width / peaks.length;
    const half = Math.max(0.7, peak * (height / 2 - 6));
    context.strokeStyle = x < cursor ? '#e3b661' : '#ffffff99';
    context.beginPath();
    context.moveTo(x, height / 2 - half);
    context.lineTo(x, height / 2 + half);
    context.stroke();
  });
  if (cursor > 0) {
    context.fillStyle = '#fff';
    context.fillRect(cursor - 1, 0, 2, height);
  }
}
new ResizeObserver(measurePeaks).observe(canvas);
function progress() {
  if (!current) return;
  $('#elapsed').textContent = time(audio.currentTime);
  $('#seek').value = audio.currentTime;
  draw();
}
audio.ontimeupdate = progress;
$('#seek').oninput = event => {
  audio.currentTime = Number(event.target.value);
  progress();
};

function toggleIcon(id, icon, title) {
  $(id).setAttribute('aria-label', title);
  $(id + ' use').setAttribute('href', '#' + icon);
}
audio.onplay = () => toggleIcon('#playButton', 'pause', 'Pause');
audio.onpause = () => toggleIcon('#playButton', 'play', 'Play');
$('#playButton').onclick = async () => {
  if (!audio.paused) return audio.pause();
  try {
    await audio.play();
  } catch {
    $('#message').textContent = 'Playback failed. Try opening the clip again.';
  }
};
$('#speed').onclick = () => {
  const speeds = [1, 1.25, 1.5, 2, 0.75];
  audio.playbackRate = speeds[(speeds.indexOf(audio.playbackRate) + 1) % speeds.length];
  $('#speed').textContent = audio.playbackRate + '×';
};
$('#sound').onclick = () => {
  audio.muted = !audio.muted;
  if (audio.muted) toggleIcon('#sound', 'muted', 'Unmute');
  else toggleIcon('#sound', 'volume', 'Mute');
};

// Decode through Web Audio so imported stereo and microphone audio share a single PCM format.
async function convert(blob, recorded) {
  if (!blob.size || blob.size > 12 * 1024 * 1024) throw new Error('Choose an audio file between 1 byte and 12 MB.');
  const decoder = new OfflineAudioContext(1, 1, sampleRate);
  const decoded = await decoder.decodeAudioData(await blob.arrayBuffer());
  if (!recorded && decoded.duration > maxSeconds) throw new Error('Choose audio up to 29 seconds long.');
  const length = Math.min(decoded.length, sampleRate * maxSeconds);
  const renderer = new OfflineAudioContext(1, length, sampleRate);
  const source = renderer.createBufferSource();
  source.buffer = decoded;
  source.connect(renderer.destination);
  source.start();
  return (await renderer.startRendering()).getChannelData(0);
}

function busy(state) {
  loading = state;
  for (const button of document.querySelectorAll('nav button, #upload, #record, #modelChoice, #transcribe, #edit, #list button')) button.disabled = state;
}

async function openClip(clip, blob, recorded = false) {
  if (loading) return;
  busy(true);
  audio.pause();
  try {
    if (!clip.samples) {
      if (clip.file) {
        const response = await fetch('/' + clip.file);
        if (!response.ok) throw new Error('This example is unavailable. Choose another clip.');
        blob = await response.blob();
      }
      clip.samples = await convert(blob, recorded);
      clip.duration = clip.samples.length / sampleRate;
      clip.url = URL.createObjectURL(wav(clip.samples));
      if (!clip.file) clips.unshift(clip);
    }
    current = clip;
    navigate('studio');
    $('#studio').hidden = false;
    $('#clipName').textContent = clip.name;
    $('#download').href = clip.url;
    $('#download').download = clip.filename;
    $('#duration').textContent = time(clip.duration);
    $('#seek').max = clip.duration;
    audio.src = clip.url;
    audio.playbackRate = 1;
    $('#speed').textContent = '1×';
    metadata();
    measurePeaks();
    progress();
    showResults();
  } catch (error) {
    $('#message').textContent = error instanceof DOMException ? 'Unable to decode this clip. Try a WAV or MP3 file.' : error.message;
  } finally {
    busy(false);
  }
}

let count = 0;
function newClip(blob, name) {
  const number = ++count;
  openClip({
    name: name || 'Recording ' + number,
    filename: 'voice-' + number + '.wav',
    reference: '', variety: 'Unknown', predictions: {},
  }, blob, !name);
}
$('#upload').onclick = () => $('#file').click();
$('#file').onchange = event => {
  const file = event.target.files[0];
  event.target.value = '';
  if (file) newClip(file, file.name);
};

const dialog = $('#recorder');
let session;
function cancel() {
  const active = session;
  session = null;
  clearInterval(active?.ticker);
  clearTimeout(active?.timer);
  active?.stream?.getTracks().forEach(track => track.stop());
  dialog.close();
}
$('#cancel').onclick = cancel;
dialog.oncancel = cancel;
$('#stop').onclick = () => {
  if (session?.recorder?.state === 'recording') {
    $('#stop').disabled = true;
    session.recorder.stop();
  }
};
window.addEventListener('pagehide', cancel);
$('#record').onclick = async () => {
  audio.pause();
  $('#message').textContent = '';
  $('#stop').disabled = true;
  $('#micStatus').textContent = 'Allow microphone access to start recording.';
  dialog.showModal();
  const active = {};
  session = active;
  try {
    const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    if (session !== active) {
      stream.getTracks().forEach(track => track.stop());
      return;
    }
    active.stream = stream;
    const recorder = new MediaRecorder(stream);
    active.recorder = recorder;
    const chunks = [];
    recorder.ondataavailable = event => chunks.push(event.data);
    recorder.onerror = () => {
      if (session !== active) return;
      cancel();
      $('#message').textContent = 'Recording failed. Check your microphone and try again.';
    };
    recorder.onstop = () => {
      if (session !== active) return;
      cancel();
      newClip(new Blob(chunks, { type: recorder.mimeType }));
    };
    recorder.start();
    $('#stop').disabled = false;
    const start = performance.now();
    function tick() {
      $('#micStatus').textContent = 'Recording · ' + time((performance.now() - start) / 1000) + ' / 0:29';
    }
    tick();
    active.ticker = setInterval(tick, 100);
    active.timer = setTimeout(() => $('#stop').click(), maxSeconds * 1000);
  } catch {
    if (session !== active) return;
    cancel();
    $('#message').textContent = 'Microphone unavailable. Allow access in your browser or import an audio file.';
  }
};

$('#studio').hidden = true;
busy(true);
try {
  const response = await fetch('/samples.json');
  if (!response.ok) throw new Error();
  for (const item of await response.json()) clips.push({ ...item, filename: item.file });
  available = await (await fetch('/models.json')).json();
  for (const option of $('#modelChoice').options) {
    option.disabled = option.value === 'both' ? available.length < 2 : !available.includes(option.value);
  }
  $('#modelChoice').value = available.length > 1 ? 'both' : available[0] ?? '';
  $('#transcribe').hidden = !available.length;
} catch {
  $('#message').textContent = 'Unable to load saved examples. Start the studio with node web/server.mjs.';
}
busy(false);
if (clips.length) await openClip(clips[0]);
else if (!$('#message').textContent) $('#message').textContent = 'Record or import a clip to begin.';
