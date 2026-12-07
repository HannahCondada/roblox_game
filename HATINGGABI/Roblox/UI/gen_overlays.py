"""HATINGGABI - generate analog-horror overlay textures (grain, scanlines, vignette) as PNGs.
Run: blender -b --factory-startup -P HATINGGABI/Roblox/UI/gen_overlays.py
"""
import os
import struct
import zlib

import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Textures")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1998)


def write_png(path, rgba):
    h, w, _ = rgba.shape
    raw = b"".join(b"\x00" + rgba[y].astype(np.uint8).tobytes() for y in range(h))

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)
    print("wrote", path)


for name in ("grain_a", "grain_b", "grain_c"):
    n = 256
    v = rng.random((n, n))
    img = np.zeros((n, n, 4))
    img[..., :3] = (v[..., None] * 255)
    img[..., 3] = np.abs(v - 0.5) * 2 * 255 * 0.9  # bright & dark specks visible, mid-grey transparent
    write_png(os.path.join(OUT, name + ".png"), img)

# scanlines: 4 px period, dark lines with soft alpha
img = np.zeros((64, 64, 4))
rows = (np.arange(64) % 4 < 2)
img[rows, :, 3] = 255
write_png(os.path.join(OUT, "scanlines.png"), img)

# vignette: transparent centre, dark green-black corners
n = 512
yy, xx = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1
r = np.sqrt(xx ** 2 * 0.9 + yy ** 2)
a = np.clip((r - 0.55) / 0.75, 0, 1) ** 1.6
img = np.zeros((n, n, 4))
img[..., 0], img[..., 1], img[..., 2] = 4, 8, 6
img[..., 3] = a * 255
write_png(os.path.join(OUT, "vignette.png"), img)
