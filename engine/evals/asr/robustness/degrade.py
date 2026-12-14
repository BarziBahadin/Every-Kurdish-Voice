"""Make harder copies of test clips: synthetic street noise at a set SNR, and a phone line
(300-3400 Hz, 8 kHz, 8-bit mu-law, as on a G.711 call). Numpy only; nothing is downloaded."""
import numpy as np


def street_noise(n, sr, seed):
    """Traffic-like noise: mostly low rumble (brown) with some hiss (pink), getting louder and
    quieter as cars pass. Unit RMS, deterministic for a seed."""
    rng = np.random.default_rng(seed)
    spectrum = np.fft.rfft(rng.standard_normal(n))
    freqs = np.fft.rfftfreq(n, 1 / sr)
    f = np.maximum(freqs, 20.0)
    shape = 1 / f + 0.05 / np.sqrt(f)  # brown + a little pink, in amplitude
    shape[freqs < 20] = 0
    noise = np.fft.irfft(spectrum * shape, n)
    t = np.arange(n) / sr
    envelope = np.full(n, 0.35)
    for _ in range(max(1, int(n / sr / 3))):  # a car about every 3 s
        centre, width = rng.uniform(0, n / sr), rng.uniform(0.6, 1.5)
        envelope += rng.uniform(0.6, 1.2) * np.exp(-((t - centre) / width) ** 2)
    noise *= envelope
    return (noise / np.sqrt(np.mean(noise ** 2))).astype(np.float32)


def add_noise(speech, noise, snr_db):
    """Speech plus noise scaled so the speech-to-noise power ratio is snr_db."""
    speech = speech.astype(np.float64)
    noise = np.resize(noise, len(speech)).astype(np.float64)
    scale = np.sqrt(np.sum(speech ** 2) / (np.sum(noise ** 2) * 10 ** (snr_db / 10)))
    return (speech + scale * noise).astype(np.float32)


def _mu_law(x, mu=255):
    """Encode to 8 bits and decode again: the quantisation a phone line adds."""
    x = np.clip(x, -1, 1)
    code = np.round((np.sign(x) * np.log1p(mu * np.abs(x)) / np.log1p(mu) + 1) / 2 * 255)
    y = code / 255 * 2 - 1
    return np.sign(y) * np.expm1(np.abs(y) * np.log1p(mu)) / mu


def phone_band(audio, sr):
    """A 16 kHz clip as heard through a phone call, returned at 16 kHz and the same length."""
    n = len(audio)
    spectrum = np.fft.rfft(audio.astype(np.float64))
    freqs = np.fft.rfftfreq(n, 1 / sr)
    spectrum[(freqs < 300) | (freqs > 3400)] = 0
    narrow = np.fft.irfft(spectrum, n)[::sr // 8000]  # 8 kHz: safe, nothing is left above 4 kHz
    narrow = _mu_law(narrow)
    up = np.fft.rfft(narrow)
    wide = np.fft.irfft(up, n) * (n / len(narrow))  # back to 16 kHz
    spectrum = np.fft.rfft(wide)
    spectrum[(freqs < 300) | (freqs > 3400)] = 0  # a phone's own filters also cut the quantisation hiss
    return np.fft.irfft(spectrum, n).astype(np.float32)


def pick_clips(rows, count):
    """rows: (sentence id, file, reference) in file order. The first clip of each sentence,
    so no sentence is counted twice (FLEURS has several speakers per sentence)."""
    seen, picked = set(), []
    for sentence, file, reference in rows:
        if sentence not in seen:
            seen.add(sentence)
            picked.append((sentence, file, reference))
        if len(picked) == count:
            break
    return picked
