# Makes the loading-screen background from loading_station.png: dead lights, fog, a sick colour grade and
# someone standing on the forecourt. No blood or gore. Writes four 1024x576 tiles (loading_bg_1..4.png).
# Run:  blender -b --factory-startup -P build_loading_bg.py -- [preview.png]
# (Blender is only used for its bundled numpy and image reading/writing.)
import bpy, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
W, H = 2048, 1152
rng = np.random.default_rng(13)

src = bpy.data.images.load(os.path.join(HERE, "loading_station.png"))
src.scale(W, H)
img = np.array(src.pixels[:], dtype=np.float32).reshape(H, W, 4)[::-1, :, :3].copy()

# coordinates in the units of the 1024x576 original
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
xx, yy = (xx + 0.5) / 2, (yy + 0.5) / 2


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(cell_x, cell_y):
    gx, gy = int(1024 / cell_x) + 3, int(576 / cell_y) + 3
    grid = rng.random((gy, gx)).astype(np.float32)
    fx, fy = xx / cell_x, yy / cell_y
    ix, iy = fx.astype(int), fy.astype(int)
    tx, ty = smooth(0, 1, fx - ix), smooth(0, 1, fy - iy)
    top = grid[iy, ix] * (1 - tx) + grid[iy, ix + 1] * tx
    bot = grid[iy + 1, ix] * (1 - tx) + grid[iy + 1, ix + 1] * tx
    return top * (1 - ty) + bot * ty


def fbm(cell_x, cell_y):
    return noise(cell_x, cell_y) * 0.55 + noise(cell_x / 2.3, cell_y / 2.3) * 0.30 + noise(cell_x / 5, cell_y / 5) * 0.15


def over(color, alpha):
    global img
    a = np.clip(alpha, 0, 1)[..., None]
    img = img * (1 - a) + np.array(color, np.float32) * a


def screen_light(color, amount):
    global img
    add = np.clip(amount, 0, 1)[..., None] * np.array(color, np.float32)
    img = 1 - (1 - img) * (1 - add)


def ellipse(cx, cy, rx, ry, soft=1.0):
    d = np.sqrt(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2)
    return smooth(1 + soft, 1 - soft, d)


# ---- the canopy lamps die, all but two
lum = img @ np.array([0.3, 0.59, 0.11], np.float32)
spots = [(488, 130, 36, 17), (360, 188, 25, 11), (292, 218, 19, 8), (405, 233, 12, 7), (480, 212, 22, 9), (690, 206, 25, 10),
         (740, 224, 22, 8), (475, 244, 14, 6), (561, 229, 20, 8), (612, 241, 9, 6), (536, 252, 14, 5)]
lamp = np.max(np.stack([ellipse(*spot, 0.25) for spot in spots + [(614, 178, 34, 16)]]), axis=0) * smooth(0.12, 0.30, lum)
alive = np.maximum(ellipse(614, 178, 34, 16, 0.3), ellipse(488, 130, 40, 18, 0.3) * 0.45)
dead = lamp * (1 - alive)
img = img * (1 - dead[..., None] * 0.88)

# ---- sick, drained grade
lum = img @ np.array([0.3, 0.59, 0.11], np.float32)
img = img * 0.45 + lum[..., None] * 0.55
img *= np.array([0.80, 0.93, 0.82], np.float32)
img = np.clip((img - 0.02) * 1.06, 0, 1) ** 1.12
# the sky and treeline sink into the dark; the right side of the station is nearly gone
img *= (1 - 0.45 * smooth(330, 200, yy) * (1 - ellipse(500, 170, 330, 150, 0.5)))[..., None]
img *= (1 - 0.30 * smooth(640, 1000, xx))[..., None]

# ---- low ground fog
band = np.exp(-((yy - 352) / 34.0) ** 2)
over((0.20, 0.27, 0.25), band * smooth(0.30, 0.85, fbm(150, 34)) * 0.62)
band = np.exp(-((yy - 420) / 52.0) ** 2)
over((0.12, 0.17, 0.16), band * smooth(0.35, 0.9, fbm(220, 55)) * 0.45)

# ---- the one lamp still working throws a cold shaft down onto the forecourt
FX, FEET, TOP = 690.0, 428.0, 238.0
t = np.clip((yy - 186) / (FEET - 186), 0, 1)
centre = 618 + (FX - 618) * t
half = 16 + 62 * t
shaft = smooth(half * 1.25, half * 0.3, np.abs(xx - centre)) * (yy > 182) * smooth(FEET + 8, FEET - 30, yy)
screen_light((0.56, 0.68, 0.58), shaft * (0.20 + 0.14 * fbm(40, 90)) * (1 - 0.3 * t))
screen_light((0.60, 0.70, 0.56), ellipse(FX, FEET, 88, 19, 0.85) * 0.34)
screen_light((0.55, 0.70, 0.60), ellipse(FX + 4, 300, 46, 120, 0.9) * 0.20)  # haze behind them
screen_light((0.80, 0.95, 0.82), ellipse(614, 178, 46, 24, 0.95) * 0.35)


# ---- someone standing there: too tall, head tipped to one side, arms hanging too low
def capsule(x0, y0, x1, y1, r0, r1):
    px, py = xx - x0, yy - y0
    dx, dy = x1 - x0, y1 - y0
    h = np.clip((px * dx + py * dy) / (dx * dx + dy * dy), 0, 1)
    d = np.hypot(px - dx * h, py - dy * h) - (r0 + (r1 - r0) * h)
    return smooth(0.55, -0.55, d)


parts = [
    capsule(FX - 6, TOP + 13, FX - 3, TOP + 18, 11.5, 12.5),  # head, tipped
    capsule(FX - 1, TOP + 27, FX + 1, TOP + 40, 4.0, 4.5),  # neck
    capsule(FX + 1, TOP + 43, FX + 2, TOP + 104, 13.0, 9.0),  # body
    capsule(FX + 2, TOP + 96, FX + 2, TOP + 160, 10.0, 18.0),  # skirt of a long dress
    capsule(FX - 13, TOP + 45, FX + 15, TOP + 45, 6.0, 6.0),  # shoulders
    capsule(FX - 16, TOP + 46, FX - 23, TOP + 96, 4.4, 3.0),
    capsule(FX - 23, TOP + 96, FX - 22, TOP + 140, 3.0, 2.0),
    capsule(FX + 18, TOP + 46, FX + 23, TOP + 94, 4.4, 3.0),
    capsule(FX + 23, TOP + 94, FX + 25, TOP + 137, 3.0, 2.0),
    capsule(FX - 5, TOP + 150, FX - 7, FEET, 4.0, 2.6),
    capsule(FX + 9, TOP + 150, FX + 9, FEET - 1, 4.0, 2.6),
]
for hand_x, hand_y, side in ((FX - 22, TOP + 140, -1), (FX + 25, TOP + 137, 1)):
    for k in range(4):  # long fingers
        parts.append(capsule(hand_x, hand_y, hand_x + side * (k - 1.2) * 2.0, hand_y + 17 - abs(k - 1.5) * 3, 1.0, 0.45))
for _ in range(120):  # wet black hair falling over the face and shoulders
    a = rng.uniform(-1, 1)
    x0 = FX - 6 + a * 11
    y0 = TOP + 3 + abs(a) * 7 + rng.uniform(-1, 3)
    x1 = x0 + a * rng.uniform(1, 9) + rng.uniform(-3, 3)
    y1 = y0 + rng.uniform(30, 74)
    parts.append(capsule(x0, y0, x1, y1, rng.uniform(0.9, 2.2), 0.3))
figure = np.max(np.stack(parts), axis=0)

# their shadow stretches towards the camera
sh = np.zeros_like(figure)
for k in np.linspace(0, 1, 24):
    sh = np.maximum(sh, ellipse(FX - k * 58, FEET + k * 82, 10 + k * 16, 5 + k * 6, 0.7) * (1 - k * 0.75))
img *= (1 - 0.55 * sh)[..., None]
def blur(a, n):
    for axis in (0, 1):
        c = np.cumsum(np.pad(a, [(n + 1, n) if i == axis else (0, 0) for i in (0, 1)], mode="edge"), axis=axis, dtype=np.float64)
        a = ((np.take(c, range(2 * n + 1, c.shape[axis]), axis=axis) - np.take(c, range(0, c.shape[axis] - 2 * n - 1), axis=axis)) / (2 * n + 1)).astype(np.float32)
    return a


# a soft edge so they sit in the haze, then a thin cold rim where the lamp catches the top of them
figure = blur(figure, 2)
over((0.004, 0.007, 0.007), blur(figure, 9) * 0.45)
over((0.006, 0.010, 0.010), figure * 0.97)
below = np.roll(figure, 7, axis=0)
rim = np.clip(figure - below, 0, 1) * smooth(FEET, TOP, yy)
screen_light((0.55, 0.70, 0.60), blur(rim, 1) * 0.55)
# two pale points where the eyes would be, not quite level
for ex, ey in ((FX - 10.2, TOP + 14.2), (FX - 2.6, TOP + 15.6)):
    screen_light((0.85, 0.95, 0.80), ellipse(ex, ey, 4.6, 3.6, 0.9) * 0.45)
    over((0.93, 0.98, 0.88), ellipse(ex, ey, 1.35, 1.1, 0.5))

# fog curls in front of their feet
over((0.19, 0.26, 0.24), np.exp(-((yy - 424) / 22.0) ** 2) * (0.25 + 0.55 * smooth(0.3, 0.85, fbm(70, 18))))

# ---- vignette
r = np.sqrt(((xx - 530) / 600) ** 2 + ((yy - 285) / 370) ** 2)
img *= (1 - 0.82 * smooth(0.55, 1.25, r))[..., None]
img = np.clip(img + (rng.random((H, W)).astype(np.float32) - 0.5)[..., None] * 0.012, 0, 1)


def save(pixels, path):
    h, w = pixels.shape[:2]
    out = bpy.data.images.new("out", w, h, alpha=True)
    rgba = np.ones((h, w, 4), np.float32)
    rgba[..., :3] = pixels[::-1]
    out.pixels.foreach_set(rgba.ravel())
    out.filepath_raw = path
    out.file_format = "PNG"
    out.save()
    bpy.data.images.remove(out)


for i, (row, col) in enumerate(((0, 0), (0, 1), (1, 0), (1, 1))):
    save(img[row * 576:(row + 1) * 576, col * 1024:(col + 1) * 1024], os.path.join(HERE, "loading_bg_%d.png" % (i + 1)))
if argv:
    save(img, os.path.abspath(argv[0]))
print("saved tiles")
