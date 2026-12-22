# Needs public audio that was deleted on 17 Dec 2026. Download it again first (ask the owner): .scratch/test-audio/README.md
"""Cut a 16 kHz mono WAV at the quietest 100 ms frame between 18 and 28 s from the last cut."""
import sys, wave, array
from pathlib import Path
src, out = sys.argv[1], Path(sys.argv[2])
w = wave.open(src); sr = w.getframerate(); a = array.array("h", w.readframes(w.getnframes()))
f = sr // 10
energy = [sum(abs(x) for x in a[i:i + f]) for i in range(0, len(a), f)]
cuts, start = [0], 0
while len(energy) - start > 280:
    lo, hi = start + 180, start + 280
    k = min(range(lo, hi), key=lambda i: energy[i]); cuts.append(k); start = k
cuts.append(len(energy))
for n, (s, e) in enumerate(zip(cuts, cuts[1:])):
    o = wave.open(str(out / f"{n:03d}.wav"), "wb"); o.setnchannels(1); o.setsampwidth(2); o.setframerate(sr)
    o.writeframes(a[s * f:e * f].tobytes()); o.close()
print(len(cuts) - 1, "chunks")
