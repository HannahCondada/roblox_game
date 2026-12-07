"""Philippine provincial environment assets. Metres, origin at ground centre, FRONT faces -Y."""
import math
import random
from hg_lib import asset


def _coconut(b, height, lean, seed):
    rnd = random.Random(seed)
    pts, rs = [], []
    n = 9
    for i in range(n + 1):
        t = i / n
        pts.append((lean * t * t * height * 0.25, lean * 0.3 * t * t * height * 0.1, t * height))
        rs.append(0.2 - 0.07 * t + (0.05 if i == 0 else 0))
    b.tube(pts, rs, "bark_coconut", seg=6, cap=True)
    top = pts[-1]
    # crown
    b.sph(0.22, (top[0], top[1], top[2] + 0.05), "leaf_dry", scale=(1, 1, 0.8))
    for i in range(4):
        a = i * 90 + 20
        b.sph(0.11, (top[0] + 0.17 * math.cos(math.radians(a)), top[1] + 0.17 * math.sin(math.radians(a)), top[2] - 0.15),
              "leaf_green" if i % 2 else "leaf_dry")
    for i in range(10):
        yaw = i * 36 + rnd.uniform(-12, 12)
        pitch = rnd.uniform(10, 35)
        dry = rnd.random() < 0.2
        b.frond((top[0], top[1], top[2] + 0.1), yaw, -60 if dry else pitch, rnd.uniform(3.0, 3.8) * (0.7 if dry else 1),
                0.28 if dry else 0.55,
                0.4 if dry else rnd.uniform(1.5, 2.2), "leaf_dry" if dry else "leaf_green")


@asset("Environment")
def CoconutTreeA(g):
    _coconut(g.part(), 8.5, 1.0, 1)


@asset("Environment")
def CoconutTreeB(g):
    _coconut(g.part(), 10.5, -0.6, 2)


@asset("Environment")
def CoconutTreeC(g):
    _coconut(g.part(), 7.0, 1.8, 3)


@asset("Environment")
def BananaTree(g):
    b = g.part()
    rnd = random.Random(9)
    for k, (ox, oy, h) in enumerate(((0, 0, 2.4), (0.45, 0.2, 1.6), (-0.3, 0.35, 1.1))):
        b.cyl(0.13 if k == 0 else 0.09, h, (ox, oy, 0), "bark_banana", seg=6, r2=0.08)
        for i in range(6 if k == 0 else 4):
            yaw = i * (360 / (6 if k == 0 else 4)) + rnd.uniform(-20, 20)
            b.frond((ox, oy, h), yaw, rnd.uniform(25, 55), rnd.uniform(1.4, 2.0) * (1 if k == 0 else 0.7),
                    0.32, rnd.uniform(0.6, 1.1), "leaf_green", segs=5, zig=False)
        # dead leaves hanging down the stem
        b.frond((ox, oy, h * 0.85), rnd.uniform(0, 360), -75, 1.2, 0.25, 0.1, "leaf_dry", segs=3, zig=False)


@asset("Environment")
def Bush(g):
    b = g.part()
    rnd = random.Random(4)
    for i in range(6):
        b.sph(rnd.uniform(0.35, 0.6), (rnd.uniform(-0.6, 0.6), rnd.uniform(-0.5, 0.5), rnd.uniform(0.25, 0.6)),
              "leaf_green" if i % 3 else "leaf_dry", scale=(1, 1, 0.8))


@asset("Environment")
def TallGrass(g):
    """Patch of tall cogon-like grass, ~2 x 2 m, made of crossed blade quads."""
    b = g.part()
    rnd = random.Random(6)
    for i in range(26):
        x, y = rnd.uniform(-1, 1), rnd.uniform(-1, 1)
        h = rnd.uniform(0.6, 1.3)
        a = rnd.uniform(0, math.pi)
        dx, dy = math.cos(a) * 0.12, math.sin(a) * 0.12
        lean = (rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.25))
        b.quad([(x - dx, y - dy, 0), (x + dx, y + dy, 0), (x + lean[0], y + lean[1], h)],
               "grass_dark" if i % 4 else "leaf_dry")


@asset("Environment")
def ForestTree(g):
    """Dark broadleaf (mango/acacia-like) tree for the forest wall."""
    b = g.part()
    rnd = random.Random(12)
    b.tube([(0, 0, 0), (0.2, 0.1, 2.5), (0.1, 0.2, 4.5)], [0.35, 0.25, 0.18], "wood_dark", seg=6)
    b.tube([(0.2, 0.1, 2.5), (1.6, 0.4, 4.2)], [0.15, 0.08], "wood_dark", seg=5)
    b.tube([(0.15, 0.15, 3.2), (-1.4, -0.3, 4.8)], [0.13, 0.07], "wood_dark", seg=5)
    for i in range(7):
        b.sph(rnd.uniform(1.4, 2.2), (rnd.uniform(-1.8, 1.8), rnd.uniform(-1.6, 1.6), rnd.uniform(4.8, 6.5)),
              "leaf_green", scale=(1, 1, 0.7))


@asset("Environment")
def ElectricPole(g):
    """Concrete utility pole, 9 m, crossarm along X. Wire attach points at crossarm ends (+-1.1, 0, 8.5)."""
    b = g.part()
    b.cyl(0.17, 9.0, (0, 0, 0), "concrete_dark", seg=6, r2=0.11)
    b.box((2.4, 0.12, 0.12), (0, -0.15, 8.3), "metal_dark", base=True)
    for x in (-1.1, -0.4, 0.4, 1.1):
        b.cyl(0.04, 0.16, (x, -0.15, 8.42), "plastic_white", seg=6)
    b.box((0.6, 0.08, 0.08), (0, -0.15, 7.6), "metal_dark", base=True)
    b.box((0.4, 0.02, 0.3), (0, -0.18, 2.5), "paper", base=True)  # faded poster stapled on
    b.cyl(0.02, 2.5, (0.12, -0.14, 3.0), "rubber_black", seg=4)  # drop cable


@asset("Environment")
def ElectricPoleTransformer(g):
    b = g.part()
    b.cyl(0.17, 9.0, (0, 0, 0), "concrete_dark", seg=6, r2=0.11)
    b.box((2.4, 0.12, 0.12), (0, -0.15, 8.3), "metal_dark", base=True)
    for x in (-1.1, -0.4, 0.4, 1.1):
        b.cyl(0.04, 0.16, (x, -0.15, 8.42), "plastic_white", seg=6)
    b.cyl(0.3, 0.9, (0, -0.45, 6.4), "metal_gray", seg=8)
    b.box((0.2, 0.4, 0.1), (0, -0.25, 6.7), "metal_dark", base=True)
    for x in (-0.12, 0.12):
        b.cyl(0.04, 0.2, (x, -0.45, 7.3), "plastic_white", seg=6)


@asset("Environment")
def Streetlight(g):
    """7 m pole with arm toward -Y; lamp head separate glow."""
    b = g.part()
    b.cyl(0.1, 7.0, (0, 0, 0), "metal_gray", seg=6, r2=0.07)
    b.tube([(0, 0, 6.8), (0, -0.4, 7.25), (0, -1.6, 7.35)], 0.05, "metal_gray", seg=5)
    b.box((0.3, 0.6, 0.15), (0, -1.75, 7.25), "metal_dark", base=True)
    lamp = g.part("Lamp", (0, -1.75, 7.22))
    lamp.box((0.22, 0.45, 0.04), (0, 0, 0), "GLOW_WARM", base=True)


@asset("Environment")
def RoadSign(g):
    """Post with panel facing -Y (text via SurfaceGui)."""
    b = g.part()
    b.cyl(0.04, 2.4, (0, 0.05, 0), "metal_gray", seg=6)
    p = g.part("Panel", (0, 0, 1.8))
    p.box((1.2, 0.03, 0.6), (0, 0, 0), "sign_green", base=True)


@asset("Environment")
def RoadSignDiamond(g):
    b = g.part()
    b.cyl(0.04, 2.2, (0, 0.05, 0), "metal_gray", seg=6)
    b.box((0.6, 0.03, 0.6), (0, 0, 2.0), "sign_yellow", rot=(0, 45, 0), base=False)
    b.box((0.08, 0.035, 0.3), (0, -0.002, 2.03), "paint_black", base=False)
    b.box((0.08, 0.035, 0.08), (0, -0.002, 1.84), "paint_black", base=False)


@asset("Environment")
def ConcreteBarrier(g):
    """Jersey barrier 2 m long along X with faded hazard stripes."""
    b = g.part()
    prof = [(-0.3, 0), (0.3, 0), (0.3, 0.08), (0.16, 0.3), (0.1, 0.8), (-0.1, 0.8), (-0.16, 0.3), (-0.3, 0.08)]
    b.prism(prof, 2.0, (0, 0, 0), "concrete_dirty", rot=(0, 0, 90))
    for x in (-0.6, 0.0, 0.6):
        b.box((0.25, 0.22, 0.3), (x, 0, 0.45), "hazard_rw", rot=(0, 0, 0), base=True)


@asset("Environment")
def DrainageCanal(g):
    """4 m open U-channel along X. Top flush with ground at z=0 (sinks into terrain)."""
    b = g.part()
    b.box((4.0, 1.2, 0.12), (0, 0, -0.8), "concrete_dark", base=True)
    b.box((4.0, 0.15, 0.8), (0, -0.53, -0.8), "concrete_dark", base=True)
    b.box((4.0, 0.15, 0.8), (0, 0.53, -0.8), "concrete_dark", base=True)
    b.box((4.0, 0.9, 0.05), (0, 0, -0.68), "glass_dark", base=True)  # stagnant water
    rnd = random.Random(8)
    for i in range(4):
        b.box((rnd.uniform(0.1, 0.3), rnd.uniform(0.1, 0.2), 0.04), (rnd.uniform(-1.8, 1.8), rnd.uniform(-0.3, 0.3), -0.64),
              rnd.choice(["label_a", "paper", "label_c"]), rot=(0, 0, rnd.uniform(0, 90)), base=True)


@asset("Environment")
def CanalCover(g):
    """Concrete slab bridging the canal at driveways, 4 x 1.6 m."""
    b = g.part()
    b.box((4.0, 1.6, 0.15), (0, 0, -0.08), "concrete_dirty", base=True)


@asset("Environment")
def BlockFence(g):
    """3 m hollow-block fence segment along X with a post."""
    b = g.part()
    b.box((3.0, 0.15, 1.6), (0, 0, 0), "hollowblock", base=True)
    b.box((0.3, 0.3, 1.8), (1.5, 0, 0), "concrete_dirty", base=True)
    for x in (-1.0, 0.0, 1.0):
        b.box((0.35, 0.17, 0.2), (x, 0, 1.2), "glass_dark", base=True)  # decorative breeze-block gaps


@asset("Environment")
def Bench(g):
    b = g.part()
    b.box((1.6, 0.4, 0.05), (0, 0, 0.42), "wood_old", base=True)
    for x in (-0.65, 0.65):
        b.box((0.08, 0.35, 0.42), (x, 0, 0), "wood_dark", base=True)


@asset("Environment")
def Rock(g):
    b = g.part()
    b.sph(0.5, (0, 0, 0.15), "concrete_dark", scale=(1.3, 1, 0.6))
    b.sph(0.3, (0.5, 0.2, 0.08), "concrete_dark", scale=(1, 1, 0.6))
