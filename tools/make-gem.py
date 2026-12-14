#!/usr/bin/env python3
"""Makes app/gem.png: a cut diamond turning, for the popup of the last achievement.

Every pixel is a ray followed through the stone: bent on the way in, bounced around inside, and out
to a few lamps. The stone looks the same every eighth of a turn, so that is all the sheet holds.
White where it shines and black where it is dark, both see-through, so it sits on any colour.
Needs numpy and Pillow.
"""
import math, pathlib
import numpy as np
from PIL import Image

SIZE, FINE, FRAMES, COLUMNS = 160, 3, 40, 8     # pixels a frame, rays across a pixel, frames, in a row
TILT = math.radians(17)                         # how far we look down on it
BEND = 2.1                                      # 2.4 is real; a little less reads better this small
BOUNCES = 7


def stone():
    """The flat sides, as outward normals and distances."""
    sides = [((0, 0, 1), 0.36)]
    def ring(count, offset, tilt, through, up=1):
        for i in range(count):
            a = 2 * math.pi * (i + offset) / count
            n = np.array([math.sin(tilt) * math.cos(a), math.sin(tilt) * math.sin(a), up * math.cos(tilt)])
            r, z = through
            sides.append((n, n[2] * z + math.sin(tilt) * r))
    ring(8, 0, math.radians(37), (0.98, 0.04))          # crown
    ring(8, 0.5, math.radians(24), (0.64, 0.335))       # stars, round the table
    ring(16, 0.5, math.radians(43), (1.0, 0.04))
    ring(16, 0.5, math.radians(90), (1.0, 0))           # girdle
    ring(8, 0, math.radians(43.5), (0.98, -0.03), -1)   # pavilion
    ring(16, 0.5, math.radians(47), (1.0, -0.03), -1)
    return np.array([s[0] for s in sides], float), np.array([s[1] for s in sides], float)


LAMPS = [((-0.5, -0.6, 0.75), 0.93, 1.5), ((0.75, -0.35, 0.55), 0.95, 1.3), ((0.1, -0.95, 0.15), 0.96, 1.0),
         ((0.0, 0.5, 0.9), 0.95, 1.1), ((-0.9, 0.1, 0.1), 0.95, 0.9), ((0.6, 0.6, -0.5), 0.94, 0.8), ((-0.3, 0.2, -0.95), 0.94, 0.8)]


def light(d):
    """What a ray going out in direction d sees."""
    out = 0.16 + 0.22 * np.clip(d[:, 2], -0.4, 1)
    for at, near, strength in LAMPS:
        at = np.array(at) / np.linalg.norm(at)
        out += strength * np.clip((d @ at - near + 0.05) / 0.07, 0, 1)
    return out


def cross(o, d, N, D, inside):
    """Where rays meet the stone: (distance, side)."""
    nd, no = d @ N.T, D - o @ N.T
    with np.errstate(divide="ignore", invalid="ignore"):
        t = no / nd
    if inside:
        t = np.where(nd > 1e-9, t, np.inf)
        side = t.argmin(1)
        return t[np.arange(len(t)), side], side
    come, go = np.where(nd < -1e-9, t, -np.inf), np.where(nd > 1e-9, t, np.inf)
    side = come.argmax(1)
    start = come[np.arange(len(t)), side]
    return np.where(start < go.min(1), start, np.inf), side


def mirror(cos, ratio):
    """Fresnel: the part that is reflected, and the cosine on the far side."""
    k = 1 - ratio ** 2 * (1 - cos ** 2)
    far = np.sqrt(np.clip(k, 0, 1))
    a = (ratio * cos - far) / (ratio * cos + far + 1e-9)
    b = (cos - ratio * far) / (cos + ratio * far + 1e-9)
    return np.where(k <= 0, 1, (a * a + b * b) / 2), far


def frame(turn, N, D):
    c, s = math.cos(turn), math.sin(turn)
    N = N @ np.array([[c, s, 0], [-s, c, 0], [0, 0, 1]])
    n = SIZE * FINE
    u, v = np.meshgrid((np.arange(n) + 0.5) / n * 2.2 - 1.1, 1.1 - (np.arange(n) + 0.5) / n * 2.2)
    d0 = np.array([0, math.cos(TILT), -math.sin(TILT)])
    up = np.array([0, math.sin(TILT), math.cos(TILT)])
    o = u.reshape(-1, 1) * np.array([1, 0, 0]) + (v.reshape(-1, 1) - 0.27) * up - 4 * d0
    d = np.broadcast_to(d0, o.shape)
    t, side = cross(o, d, N, D, False)
    hit = np.isfinite(t)
    shine, o, d, m = np.zeros(len(t)), o[hit] + t[hit, None] * d[hit], d[hit], N[side[hit]]
    cos = -(d * m).sum(1)
    back, far = mirror(cos, 1 / BEND)
    sum_ = back * light(d + 2 * cos[:, None] * m)
    d = d / BEND + (cos / BEND - far)[:, None] * m
    left = 1 - back
    for _ in range(BOUNCES):
        t, side = cross(o, d, N, D, True)
        o, m = o + t[:, None] * d, N[side]
        cos = (d * m).sum(1)
        back, far = mirror(cos, BEND)
        sum_ += left * (1 - back) * light(d * BEND + (far - BEND * cos)[:, None] * m)
        left, d = left * back, d - 2 * cos[:, None] * m
    shine[hit] = sum_ + left * 0.25
    box = lambda a: a.reshape(SIZE, FINE, SIZE, FINE).mean((1, 3))
    shape, shine = box(hit.astype(float)), box(np.clip(shine, 0, 1.25) / 1.25)
    # Above the middle it is white, below it black.
    tone = shine / np.maximum(shape, 1e-6)
    white, black = np.clip((tone - 0.1) / 0.5, 0, 1) ** 0.8, np.clip((0.2 - tone) / 0.2, 0, 1) * 0.35
    alpha = shape * np.maximum(0.3 + 0.7 * white, black)
    grey = np.clip(0.35 + white, 0, 1)
    return np.dstack([grey, grey, grey, alpha])


def main():
    N, D = stone()
    sheet = Image.new("RGBA", (SIZE * COLUMNS, SIZE * math.ceil(FRAMES / COLUMNS)))
    for i in range(FRAMES):
        one = frame(math.pi / 4 * i / FRAMES, N, D)
        sheet.paste(Image.fromarray((one * 255).round().astype(np.uint8), "RGBA"), (i % COLUMNS * SIZE, i // COLUMNS * SIZE))
    path = pathlib.Path(__file__).resolve().parent.parent / "app" / "gem.png"
    sheet.save(path, optimize=True)
    print(path, path.stat().st_size)


if __name__ == "__main__":
    main()
