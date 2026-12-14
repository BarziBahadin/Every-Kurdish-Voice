"""Tests for the audio degradations. Run: <venv python> -I evals/asr/robustness/test_degrade.py"""
import sys
import unittest
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import degrade  # noqa: E402

SR = 16000


def tone(hz, seconds=2.0):
    t = np.arange(int(SR * seconds)) / SR
    return (0.3 * np.sin(2 * np.pi * hz * t)).astype(np.float32)


def band_energy(x, low, high):
    spectrum = np.abs(np.fft.rfft(x)) ** 2
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    return spectrum[(freqs >= low) & (freqs < high)].sum()


class Noise(unittest.TestCase):
    def test_mix_hits_the_asked_snr(self):
        speech = tone(440)
        for snr in (10, 5):
            noisy = degrade.add_noise(speech, degrade.street_noise(len(speech), SR, seed=1), snr)
            noise = noisy - speech
            measured = 10 * np.log10(np.sum(speech.astype(np.float64) ** 2) / np.sum(noise.astype(np.float64) ** 2))
            self.assertAlmostEqual(measured, snr, delta=0.05)

    def test_street_noise_is_mostly_low_rumble(self):
        noise = degrade.street_noise(SR * 4, SR, seed=1)
        self.assertGreater(band_energy(noise, 20, 500), 5 * band_energy(noise, 2000, 8000))

    def test_street_noise_rises_and_falls_like_passing_cars(self):
        noise = degrade.street_noise(SR * 8, SR, seed=1)
        loudness = [np.sqrt(np.mean(chunk ** 2)) for chunk in np.split(noise, 16)]
        self.assertGreater(max(loudness) / min(loudness), 1.5)

    def test_same_seed_same_noise(self):
        self.assertTrue(np.array_equal(degrade.street_noise(SR, SR, seed=3), degrade.street_noise(SR, SR, seed=3)))


class PhoneBand(unittest.TestCase):
    def test_keeps_length(self):
        self.assertEqual(len(degrade.phone_band(tone(1000), SR)), SR * 2)

    def test_keeps_the_voice_band(self):
        out = degrade.phone_band(tone(1000), SR)
        self.assertGreater(band_energy(out, 900, 1100), 0.8 * band_energy(tone(1000), 900, 1100))

    def test_cuts_above_3400_hz(self):
        x = tone(5000)
        self.assertLess(band_energy(degrade.phone_band(x, SR), 3600, 8000), 0.01 * band_energy(x, 3600, 8000))

    def test_cuts_below_300_hz(self):
        x = tone(120)
        self.assertLess(band_energy(degrade.phone_band(x, SR), 20, 250), 0.01 * band_energy(x, 20, 250))


class Clips(unittest.TestCase):
    def test_fifty_different_sentences(self):
        rows = [("1", "a.wav", "x"), ("1", "b.wav", "x"), ("2", "c.wav", "y")] + [(str(i), f"{i}.wav", "z") for i in range(3, 60)]
        picked = degrade.pick_clips(rows, 50)
        self.assertEqual(len(picked), 50)
        self.assertEqual(len({sentence for sentence, _, _ in picked}), 50)
        self.assertEqual(picked[0][1], "a.wav")


if __name__ == "__main__":
    unittest.main()
