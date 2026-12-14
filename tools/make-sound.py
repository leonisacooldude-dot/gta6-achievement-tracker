#!/usr/bin/env python3
"""Makes the sounds: app/unlock.wav, three soft bell notes going up, and app/finale.wav, the same
with a chord as the bar opens and a shimmer while the diamond turns. All of it is computed here."""
import math, pathlib, random, struct, wave

RATE = 48000
NOTES = [(0.00, 587.33, 0.5), (0.11, 880.00, 0.55), (0.22, 1174.66, 0.7)]       # start, pitch, loudness
PARTIALS = [(1, 1.0, 3.2), (2, 0.35, 5.0), (3.01, 0.12, 8.0), (0.5, 0.2, 3.5)]   # times the pitch, loudness, decay



def write(name, length, notes, volume=0.8):
    """notes: (start, pitch, loudness, place from left 0 to right 1, how much quicker it fades)"""
    left, right = [0.0] * int(RATE * length), [0.0] * int(RATE * length)
    for start, pitch, loud, pan, quick in notes:
        first = math.ceil(start * RATE)
        for i in range(first, min(len(left), first + int(RATE * 2.4 / quick))):
            u = i / RATE - start
            v = loud * min(1, u / 0.006) * sum(a * math.exp(-d * quick * u) * math.sin(2 * math.pi * pitch * m * u) for m, a, d in PARTIALS)
            left[i] += v * (1 - pan)
            right[i] += v * pan
    frames = bytearray()
    for i, pair in enumerate(zip(left, right)):
        fade = min(1, (length - i / RATE) / 0.2)
        frames += struct.pack("<hh", *(int(32767 * math.tanh(x * fade * volume)) for x in pair))
    path = pathlib.Path(__file__).resolve().parent.parent / "app" / name
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(frames)
    print(path, len(frames))


chime = [(start, pitch, loud, 0.4 + 0.1 * n, 1) for n, (start, pitch, loud) in enumerate(NOTES)]
write("unlock.wav", 1.6, chime)

chord = [(1.75 + 0.07 * n, p, 0.34, 0.3 + 0.1 * n, 0.8) for n, p in enumerate((293.66, 587.33, 739.99, 880.00, 1174.66))]
some = random.Random(6)
shimmer = [(2.35 + 0.085 * n + some.uniform(0, 0.04), some.choice((2349.32, 2959.96, 3520.00, 4698.64, 5919.91)),
            0.15 * (1 - n / 42), some.uniform(0.1, 0.9), 2.2) for n in range(36)]
write("finale.wav", 6.2, chime + chord + shimmer)
