#!/usr/bin/env python3
"""Makes app/unlock.wav: three soft bell notes going up. All of it is computed here."""
import math, pathlib, struct, wave

RATE, LENGTH = 48000, 1.6
NOTES = [(0.00, 587.33, 0.5), (0.11, 880.00, 0.55), (0.22, 1174.66, 0.7)]       # start, pitch, loudness
PARTIALS = [(1, 1.0, 3.2), (2, 0.35, 5.0), (3.01, 0.12, 8.0), (0.5, 0.2, 3.5)]   # times the pitch, loudness, decay

frames = bytearray()
for i in range(int(RATE * LENGTH)):
    t, left, right = i / RATE, 0.0, 0.0
    for n, (start, pitch, loud) in enumerate(NOTES):
        u = t - start
        if u < 0:
            continue
        v = loud * min(1, u / 0.006) * sum(a * math.exp(-d * u) * math.sin(2 * math.pi * pitch * m * u) for m, a, d in PARTIALS)
        pan = 0.4 + 0.1 * n
        left, right = left + v * (1 - pan), right + v * pan
    fade = min(1, (LENGTH - t) / 0.2)
    frames += struct.pack("<hh", *(int(32767 * math.tanh(x * fade * 0.8)) for x in (left, right)))
path = pathlib.Path(__file__).resolve().parent.parent / "app" / "unlock.wav"
with wave.open(str(path), "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(frames)
print(path, len(frames))
