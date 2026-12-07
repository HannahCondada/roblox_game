"""Furniture, interior props, vehicles. Metres, origin at ground (or mount) centre, FRONT faces -Y."""
import math
import random
from hg_lib import asset

LABELS = ["label_a", "label_b", "label_c", "label_d", "label_e", "label_f"]


# ======================================================================================
# FURNITURE / INTERIOR
# ======================================================================================

@asset("Furniture")
def CashierCounter(g):
    """L-shaped counter, 3.0 m long; cashier stands on +Y side, customers on -Y side."""
    b = g.part()
    b.box((3.0, 0.7, 0.95), (0, 0, 0), "wood_dark", base=True)
    b.box((3.1, 0.8, 0.05), (0, 0, 0.95), "plastic_white", base=True)
    b.box((0.7, 1.4, 0.95), (1.15, 1.05, 0), "wood_dark", base=True)
    b.box((0.8, 1.5, 0.05), (1.15, 1.05, 0.95), "plastic_white", base=True)
    b.box((3.0, 0.02, 0.6), (0, -0.36, 0.15), "label_d", base=True)  # front promo panel
    # glass candy display on counter
    b.box((0.8, 0.4, 0.04), (-0.9, -0.1, 1.0), "metal_gray", base=True)
    for i in range(6):
        b.box((0.1, 0.08, 0.1), (-1.2 + i * 0.12, -0.1, 1.04), LABELS[i % 6], base=True)
    gl = g.part("Glass")
    gl.box((0.8, 0.4, 0.35), (-0.9, -0.1, 1.04), "GLASS", base=True)
    # cigarette rack / shelf behind cashier
    b.box((1.8, 0.3, 0.04), (-0.5, 1.6, 1.4), "wood_old", base=True)
    rnd = random.Random(3)
    for i in range(12):
        b.box((0.12, 0.2, 0.18), (-1.3 + i * 0.14, 1.6, 1.44), rnd.choice(LABELS), base=True)


@asset("Furniture")
def CashRegister(g):
    b = g.part()
    b.box((0.4, 0.4, 0.12), (0, 0, 0), "plastic_white", base=True)
    b.box((0.36, 0.25, 0.08), (0, -0.05, 0.12), "plastic_black", rot=(12, 0, 0), base=True)
    b.box((0.25, 0.08, 0.15), (0, 0.15, 0.12), "plastic_white", base=True)
    b.box((0.2, 0.02, 0.08), (0, 0.11, 0.2), "GLOW_GREEN", base=True)


@asset("Furniture")
def CashierBell(g):
    b = g.part()
    b.cyl(0.06, 0.015, (0, 0, 0), "metal_dark", seg=10)
    b.sph(0.045, (0, 0, 0.02), "chrome", scale=(1, 1, 0.75), sub=1)
    b.cyl(0.006, 0.02, (0, 0, 0.05), "chrome", seg=5)


@asset("Furniture")
def ShelfStocked(g):
    """Double-sided gondola shelf, 2.0 x 0.7 x 1.5, fully stocked with snack products."""
    b = g.part()
    rnd = random.Random(11)
    b.box((2.0, 0.7, 0.1), (0, 0, 0), "metal_dark", base=True)
    b.box((2.0, 0.06, 1.5), (0, 0, 0.1), "metal_gray", base=True)
    for x in (-0.98, 0.98):
        b.box((0.04, 0.7, 1.5), (x, 0, 0.1), "metal_gray", base=True)
    for z in (0.12, 0.5, 0.88, 1.26):
        for sy in (-1, 1):
            b.box((1.92, 0.3, 0.03), (0, sy * 0.19, z), "metal_gray", base=True)
            b.box((1.92, 0.02, 0.06), (0, sy * 0.34, z), "paint_red" if z < 0.2 else "plastic_white", base=True)
            x = -0.9
            while x < 0.85:
                w = rnd.uniform(0.1, 0.2)
                h = rnd.uniform(0.14, 0.3)
                if rnd.random() < 0.88:
                    b.box((w * 0.9, 0.22, h), (x + w / 2, sy * 0.19, z + 0.03), rnd.choice(LABELS), base=True)
                x += w
    # shelf-top cardboard boxes
    b.box((0.5, 0.4, 0.3), (-0.5, 0, 1.6), "cardboard", base=True)
    b.box((0.4, 0.35, 0.22), (0.4, 0.05, 1.6), "cardboard", base=True)


@asset("Furniture")
def WallShelf(g):
    """Single-sided wall shelf (back against +Y), 2.0 x 0.4 x 1.8."""
    b = g.part()
    rnd = random.Random(29)
    b.box((2.0, 0.05, 1.8), (0, 0.18, 0), "metal_gray", base=True)
    for x in (-0.98, 0.98):
        b.box((0.04, 0.4, 1.8), (x, 0, 0), "metal_gray", base=True)
    for z in (0.1, 0.5, 0.9, 1.3, 1.7):
        b.box((1.92, 0.38, 0.03), (0, 0, z), "metal_gray", base=True)
        if z > 1.6:
            continue
        x = -0.9
        while x < 0.85:
            w = rnd.uniform(0.08, 0.18)
            h = rnd.uniform(0.15, 0.32)
            kind = rnd.random()
            if kind < 0.3:  # bottles / cans
                b.cyl(w * 0.4, h, (x + w / 2, -0.02, z + 0.03), rnd.choice(LABELS + ["bottle_clear"]), seg=6)
            elif kind < 0.92:
                b.box((w * 0.9, 0.25, h), (x + w / 2, -0.02, z + 0.03), rnd.choice(LABELS), base=True)
            x += w


@asset("Furniture")
def BeverageCooler(g):
    """Upright glass-door drinks chiller, 1.0 x 0.7 x 2.0, door faces -Y."""
    b = g.part()
    rnd = random.Random(5)
    b.box((1.0, 0.7, 0.12), (0, 0, 0), "metal_dark", base=True)
    b.box((0.06, 0.7, 2.0), (-0.47, 0, 0), "plastic_white", base=True)
    b.box((0.06, 0.7, 2.0), (0.47, 0, 0), "plastic_white", base=True)
    b.box((1.0, 0.06, 2.0), (0, 0.32, 0), "plastic_white", base=True)
    b.box((1.0, 0.7, 0.3), (0, 0, 1.9), "paint_red", base=True)  # header
    b.box((0.85, 0.02, 0.2), (0, -0.36, 1.95), "label_a", base=True)
    b.box((0.04, 0.04, 1.6), (0.38, -0.36, 0.25), "chrome", base=True)  # handle
    for z in (0.15, 0.55, 0.95, 1.35):
        b.box((0.88, 0.6, 0.02), (0, 0, z), "metal_gray", base=True)
        for i in range(7):
            for j in range(2):
                m = rnd.choice(["bottle_cola", "bottle_cola", "label_c", "label_d", "bottle_clear", "label_b"])
                b.cyl(0.035, 0.26, (-0.36 + i * 0.12, -0.12 + j * 0.14, z + 0.02), m, seg=6)
                b.cyl(0.015, 0.06, (-0.36 + i * 0.12, -0.12 + j * 0.14, z + 0.28), m, seg=5)
    b.box((0.03, 0.03, 1.7), (-0.42, -0.25, 0.15), "GLOW_WHITE", base=True)
    gl = g.part("Glass")
    gl.box((0.9, 0.02, 1.75), (0, -0.34, 0.13), "GLASS", base=True)


@asset("Furniture")
def IceCreamFreezer(g):
    b = g.part()
    b.box((1.3, 0.7, 0.8), (0, 0, 0), "plastic_white", base=True)
    b.box((1.2, 0.02, 0.45), (0, -0.36, 0.2), "label_b", base=True)
    b.box((1.32, 0.72, 0.05), (0, 0, 0.8), "metal_gray", base=True)
    for i in range(8):
        b.box((0.12, 0.1, 0.08), (-0.5 + i * 0.14, 0.05, 0.72), LABELS[i % 6], base=True)
    gl = g.part("Glass")
    gl.box((1.2, 0.6, 0.02), (0, 0, 0.84), "GLASS", base=True)


@asset("Furniture")
def MonoblocChair(g):
    _monobloc(g.part(), "plastic_white")


@asset("Furniture")
def MonoblocChairRed(g):
    _monobloc(g.part(), "plastic_red")


def _monobloc(b, m):
    b.box((0.46, 0.44, 0.04), (0, 0, 0.42), m, base=True)
    for x in (-0.2, 0.2):
        for y in (-0.19, 0.19):
            b.cyl(0.03, 0.43, (x, y, 0), m, seg=4, r2=0.022)
    # backrest with slats, slightly reclined (back at +Y)
    b.push((0, 0.21, 0.46), (-12, 0, 0))
    for x in (-0.2, 0.2):
        b.box((0.04, 0.03, 0.42), (x, 0, 0), m, base=True)
    b.box((0.44, 0.03, 0.1), (0, 0, 0.32), m, base=True)
    for x in (-0.12, -0.04, 0.04, 0.12):
        b.box((0.04, 0.025, 0.3), (x, 0, 0.02), m, base=True)
    b.pop()
    for x in (-0.23, 0.23):  # armrests
        b.box((0.04, 0.4, 0.03), (x, 0.0, 0.62), m, base=True)
        b.box((0.03, 0.03, 0.2), (x, -0.18, 0.43), m, base=True)


@asset("Furniture")
def MonoblocTable(g):
    b = g.part()
    b.cyl(0.45, 0.03, (0, 0, 0.7), "plastic_white", seg=8)
    for a in (45, 135, 225, 315):
        x, y = 0.3 * math.cos(math.radians(a)), 0.3 * math.sin(math.radians(a))
        b.cyl(0.03, 0.7, (x, y, 0), "plastic_white", seg=4, r2=0.025)


@asset("Furniture")
def WallClock(g):
    """Wall clock, origin at centre, face toward -Y. Hands are separate (animated)."""
    b = g.part()
    b.cyl(0.17, 0.05, (0, 0, 0), "plastic_black", rot=(90, 0, 0), seg=12, base=False)
    b.cyl(0.15, 0.01, (0, -0.026, 0), "paper", rot=(90, 0, 0), seg=12, base=False)
    for i in range(12):
        a = math.radians(i * 30)
        b.box((0.012, 0.01, 0.025), (0.13 * math.sin(a), -0.033, 0.13 * math.cos(a)), "plastic_black", rot=(0, i * 30, 0))
    h = g.part("HourHand", (0, -0.04, 0))
    h.box((0.012, 0.005, 0.08), (0, 0, 0.03), "plastic_black")
    mm = g.part("MinuteHand", (0, -0.045, 0))
    mm.box((0.008, 0.005, 0.12), (0, 0, 0.05), "paint_red")


@asset("Furniture")
def CCTVMonitor(g):
    """Small CRT security monitor on counter. Screen separate (Roblox shows feed on it)."""
    b = g.part()
    b.box((0.42, 0.38, 0.36), (0, 0.04, 0), "plastic_black", base=True)
    b.box((0.3, 0.2, 0.26), (0, 0.3, 0.05), "plastic_black", base=True)
    b.box((0.04, 0.01, 0.02), (0.15, -0.155, 0.03), "GLOW_GREEN", base=True)
    b.box((0.3, 0.1, 0.12), (0, 0.15, -0.0), "metal_dark", base=True)  # DVR box under it
    s = g.part("Screen", (0, -0.155, 0.06))
    s.box((0.32, 0.01, 0.25), (0, 0, 0), "screen_dark", base=True)


@asset("Furniture")
def CCTVCamera(g):
    """Wall/ceiling mounted camera. Origin at mount, looking -Y and slightly down."""
    b = g.part()
    b.box((0.1, 0.04, 0.12), (0, 0.02, 0), "plastic_white", base=False)
    b.cyl(0.015, 0.15, (0, -0.06, 0), "plastic_white", rot=(90, 0, 0), seg=5, base=False)
    b.push((0, -0.15, -0.03), (-20, 0, 0))
    b.box((0.09, 0.22, 0.08), (0, 0, 0), "plastic_white")
    b.cyl(0.03, 0.02, (0, -0.115, 0), "glass_dark", rot=(90, 0, 0), seg=8, base=False)
    b.box((0.015, 0.01, 0.015), (0.03, -0.112, 0.03), "GLOW_RED")
    b.pop()


@asset("Furniture")
def OldTV(g):
    """Wall-bracket CRT TV, origin at bracket base, screen faces -Y."""
    b = g.part()
    b.box((0.5, 0.5, 0.04), (0, 0, 0), "metal_dark", base=True)  # bracket shelf
    b.box((0.04, 0.04, 0.3), (0, 0.23, -0.3), "metal_dark", base=True)
    b.box((0.58, 0.46, 0.46), (0, 0, 0.04), "wood_dark", base=True)
    b.box((0.4, 0.2, 0.3), (0, 0.3, 0.1), "plastic_black", base=True)
    b.box((0.08, 0.01, 0.3), (0.22, -0.235, 0.12), "plastic_black", base=True)
    for i in range(2):
        b.cyl(0.015, 0.03, (0.22, -0.24, 0.32 - i * 0.08), "chrome", rot=(90, 0, 0), seg=6, base=False)
    b.cyl(0.004, 0.45, (0.05, 0.05, 0.5), "chrome", rot=(0, 25, 0), seg=4)
    b.cyl(0.004, 0.45, (-0.05, 0.05, 0.5), "chrome", rot=(0, -25, 0), seg=4)
    s = g.part("Screen", (-0.06, -0.235, 0.1))
    s.box((0.38, 0.01, 0.3), (0, 0, 0), "screen_dark", base=True)


@asset("Furniture")
def Radio(g):
    """Old transistor radio, front speaker faces -Y."""
    b = g.part()
    b.box((0.38, 0.13, 0.22), (0, 0, 0), "wood_dark", base=True)
    b.box((0.18, 0.01, 0.16), (-0.08, -0.07, 0.03), "metal_dark", base=True)
    for i in range(6):
        b.box((0.16, 0.012, 0.008), (-0.08, -0.076, 0.05 + i * 0.022), "chrome", base=True)
    b.box((0.12, 0.01, 0.05), (0.11, -0.07, 0.14), "paper", base=True)  # tuning dial
    b.cyl(0.02, 0.02, (0.08, -0.07, 0.06), "plastic_black", rot=(90, 0, 0), seg=8, base=False)
    b.cyl(0.02, 0.02, (0.14, -0.07, 0.06), "plastic_black", rot=(90, 0, 0), seg=8, base=False)
    b.box((0.3, 0.02, 0.02), (0, 0, 0.24), "plastic_black", base=True)  # handle
    b.cyl(0.004, 0.55, (0.16, 0.03, 0.22), "chrome", rot=(0, 35, 0), seg=4)
    b.box((0.02, 0.008, 0.015), (0.16, -0.071, 0.17), "GLOW_RED", base=True)


@asset("Furniture")
def WaterDispenser(g):
    b = g.part()
    b.box((0.32, 0.32, 0.95), (0, 0, 0), "plastic_white", base=True)
    b.box((0.2, 0.06, 0.12), (0, -0.17, 0.62), "plastic_black", base=True)
    b.box((0.03, 0.03, 0.04), (-0.05, -0.2, 0.62), "plastic_blue", base=True)
    b.box((0.03, 0.03, 0.04), (0.05, -0.2, 0.62), "plastic_red", base=True)
    b.box((0.2, 0.1, 0.02), (0, -0.18, 0.4), "metal_gray", base=True)
    b.cyl(0.14, 0.4, (0, 0, 0.95), "plastic_blue", seg=8)
    b.cyl(0.05, 0.06, (0, 0, 1.35), "plastic_blue", seg=6)


@asset("Furniture")
def CeilingFan(g):
    """Origin at ceiling mount. Blades separate, spin around vertical axis at their origin."""
    b = g.part()
    b.cyl(0.06, 0.04, (0, 0, -0.04), "plastic_white", seg=8)
    b.cyl(0.012, 0.35, (0, 0, -0.39), "plastic_white", seg=5)
    b.cyl(0.08, 0.1, (0, 0, -0.49), "plastic_white", seg=8)
    bl = g.part("Blades", (0, 0, -0.47))
    for i in range(3):
        bl.push((0, 0, 0), (0, 0, i * 120))
        bl.box((0.6, 0.11, 0.01), (0.36, 0, 0), "plastic_white", rot=(8, 0, 0))
        bl.pop()


@asset("Furniture")
def FluorescentLight(g):
    """Ceiling tube fixture, origin at ceiling, hangs down 0.07 m."""
    b = g.part()
    b.box((1.25, 0.16, 0.05), (0, 0, -0.05), "plastic_white", base=True)
    b.box((1.2, 0.05, 0.03), (0, 0, -0.08), "GLOW_WHITE", base=True)


@asset("Furniture")
def LightSwitch(g):
    """Wall switch plate facing -Y; toggle separate (flips)."""
    b = g.part()
    b.box((0.08, 0.015, 0.12), (0, 0, 0), "plastic_white", base=False)
    t = g.part("Toggle", (0, -0.012, 0))
    t.box((0.02, 0.015, 0.04), (0, 0, 0), "plastic_black", base=False)


@asset("Furniture")
def PaperSign(g):
    """Plain sheet of paper / cardboard sign facing -Y (text via SurfaceGui)."""
    b = g.part()
    b.box((0.5, 0.006, 0.7), (0, 0, 0), "paper", base=True)


@asset("Furniture")
def Poster(g):
    b = g.part()
    b.box((0.6, 0.006, 0.85), (0, 0, 0), "label_e", base=True)


@asset("Furniture")
def BoxStack(g):
    b = g.part()
    b.box((0.6, 0.45, 0.4), (0, 0, 0), "cardboard", base=True)
    b.box((0.55, 0.42, 0.38), (0.05, 0.02, 0.4), "cardboard", rot=(0, 0, 12), base=True)
    b.box((0.4, 0.3, 0.3), (-0.05, 0, 0.78), "cardboard", rot=(0, 0, -8), base=True)


@asset("Furniture")
def TrashBin(g):
    b = g.part()
    b.cyl(0.3, 0.9, (0, 0, 0), "paint_blue", seg=10)
    for z in (0.3, 0.6):
        b.cyl(0.31, 0.03, (0, 0, z), "rust", seg=10)
    b.cyl(0.29, 0.02, (0, 0, 0.88), "rust", seg=10)
    b.box((0.25, 0.2, 0.08), (0.05, 0.02, 0.9), "plastic_black", rot=(0, 0, 20), base=True)


@asset("Furniture")
def FireExtinguisher(g):
    b = g.part()
    b.box((0.2, 0.05, 0.05), (0, 0.1, 0.6), "metal_dark", base=True)
    b.cyl(0.07, 0.5, (0, 0, 0.1), "plastic_red", seg=8)
    b.sph(0.07, (0, 0, 0.6), "plastic_red", scale=(1, 1, 0.6))
    b.box((0.04, 0.12, 0.04), (0, -0.04, 0.66), "plastic_black", base=True)
    b.tube([(0.03, -0.08, 0.66), (0.09, -0.08, 0.5), (0.08, -0.05, 0.3)], 0.012, "rubber_black", seg=4)
    b.box((0.08, 0.01, 0.1), (0, -0.071, 0.3), "paper", base=True)


@asset("Furniture")
def SandBucket(g):
    b = g.part()
    b.cyl(0.15, 0.3, (0, 0, 0), "plastic_red", seg=8, r2=0.18)
    b.cyl(0.165, 0.02, (0, 0, 0.26), "dirt", seg=8)


@asset("Furniture")
def TrafficCone(g):
    b = g.part()
    b.box((0.38, 0.38, 0.04), (0, 0, 0), "plastic_black", base=True)
    b.cyl(0.15, 0.65, (0, 0, 0.04), "paint_orange", seg=8, r2=0.03)
    b.cyl(0.115, 0.1, (0, 0, 0.25), "paint_white_dirty", seg=8, r2=0.095)


@asset("Furniture")
def BaldeTabo(g):
    """Bucket with dipper (tabo) - every Filipino CR."""
    b = g.part()
    b.cyl(0.16, 0.32, (0, 0, 0), "plastic_blue", seg=8, r2=0.19)
    b.cyl(0.17, 0.01, (0, 0, 0.27), "glass_dark", seg=8)
    b.cyl(0.07, 0.1, (0.05, 0, 0.25), "plastic_red", seg=8, rot=(0, 25, 0))
    b.box((0.03, 0.12, 0.03), (0.09, 0.08, 0.33), "plastic_red", rot=(0, 25, 0))


@asset("Furniture")
def Toilet(g):
    b = g.part()
    b.cyl(0.13, 0.35, (0, 0, 0), "plastic_white", seg=8, r2=0.17)
    b.sph(0.2, (0, -0.05, 0.37), "plastic_white", scale=(0.95, 1.25, 0.25))
    b.box((0.42, 0.18, 0.4), (0, 0.24, 0.35), "plastic_white", base=True)
    b.box((0.44, 0.2, 0.04), (0, 0.24, 0.75), "plastic_white", base=True)
    b.sph(0.14, (0, -0.06, 0.43), "glass_dark", scale=(1, 1.3, 0.1))
    b.box((0.36, 0.45, 0.02), (0, -0.05, 0.44), "rust", rot=(-80, 0, 0), base=False)  # raised lid, stained


@asset("Furniture")
def Sink(g):
    """Wall sink, back at +Y."""
    b = g.part()
    b.box((0.5, 0.38, 0.15), (0, 0, 0.72), "plastic_white", base=True)
    b.box((0.4, 0.28, 0.02), (0, -0.02, 0.86), "rust", base=True)
    b.cyl(0.03, 0.72, (0, 0.05, 0), "metal_gray", seg=6)
    b.box((0.04, 0.12, 0.04), (0, 0.12, 0.9), "chrome", base=True)
    b.cyl(0.01, 0.08, (0, 0.06, 0.9), "chrome", seg=5)


# ======================================================================================
# VEHICLES
# ======================================================================================

def _wheel(b, x, y, r=0.28, w=0.1):
    b.cyl(r, w, (x, y, r), "rubber_black", rot=(0, 90, 0), seg=10, base=False)
    b.cyl(r * 0.45, w + 0.02, (x, y, r), "chrome", rot=(0, 90, 0), seg=8, base=False)


def _underbone(b):
    """Small Filipino underbone motorcycle along Y axis, front at -Y."""
    _wheel(b, 0, -0.65)
    _wheel(b, 0, 0.62)
    b.box((0.08, 0.5, 0.08), (0, -0.55, 0.62), "chrome", rot=(-62, 0, 0))  # fork
    b.box((0.18, 0.5, 0.25), (0, -0.25, 0.55), "paint_red", rot=(20, 0, 0))  # front cowl/underbone
    b.box((0.25, 0.45, 0.3), (0, 0.2, 0.45), "metal_dark")  # engine
    b.box((0.26, 0.65, 0.2), (0, 0.25, 0.72), "paint_red")  # body
    b.box((0.24, 0.6, 0.08), (0, 0.25, 0.86), "vinyl_seat")  # seat
    b.tube([(0.08, 0.15, 0.35), (0.1, 0.55, 0.38), (0.1, 0.85, 0.45)], 0.035, "chrome", seg=5)  # exhaust
    b.box((0.7, 0.04, 0.04), (0, -0.62, 1.08), "metal_dark")  # handlebar
    b.box((0.2, 0.15, 0.15), (0, -0.7, 1.0), "paint_red")
    b.box((0.18, 0.2, 0.05), (0, 0.75, 0.62), "paint_red")  # rear fender
    b.box((0.08, 0.02, 0.04), (0, 0.85, 0.66), "GLOW_RED")


@asset("Vehicles")
def Tricycle(g):
    """Motorcycle with sidecar cab (sidecar on rider's right = -X). Headlights separate."""
    b = g.part()
    b.push((0.35, 0, 0))
    _underbone(b)
    b.pop()
    # sidecar: chassis + body
    _wheel(b, -1.15, 0.35)
    b.box((1.1, 1.7, 0.1), (-0.85, 0.1, 0.32), "metal_dark", base=True)
    b.box((0.06, 1.7, 0.7), (-1.38, 0.1, 0.42), "paint_blue", base=True)  # outer wall
    b.box((1.0, 0.06, 0.7), (-0.88, 0.93, 0.42), "paint_blue", base=True)  # back wall
    b.box((1.0, 0.5, 0.6), (-0.88, -0.6, 0.42), "paint_blue", base=True)  # nose
    b.box((0.9, 0.35, 0.3), (-0.88, -0.83, 0.62), "paint_blue", rot=(-35, 0, 0))
    b.box((1.04, 0.05, 0.08), (-0.88, -0.86, 0.6), "chrome")  # bumper
    b.box((0.06, 1.3, 0.12), (-1.39, 0.1, 0.72), "paint_white_dirty", base=True)  # stripe
    b.box((0.85, 0.6, 0.12), (-0.88, 0.5, 0.52), "vinyl_seat", base=True)  # bench
    b.box((0.85, 0.12, 0.45), (-0.88, 0.85, 0.64), "vinyl_seat", base=True)
    # roof frame + roof over sidecar and driver
    for x, y in ((-1.36, -0.8), (-1.36, 0.9), (-0.4, 0.9)):
        b.cyl(0.025, 1.25, (x, y, 0.75), "chrome", seg=5)
    b.box((1.9, 2.0, 0.06), (-0.5, 0.05, 2.0), "paint_blue", base=True)
    b.box((1.9, 0.05, 0.2), (-0.5, -0.95, 1.86), "paint_white_dirty", base=True)
    b.box((0.06, 2.0, 0.2), (-1.45, 0.05, 1.86), "paint_white_dirty", base=True)
    b.box((0.04, 0.6, 0.35), (-1.39, 0.4, 1.3), "plastic_black", base=True)  # rear canvas
    # plate + dangling rosary-ish charm + name plate on top
    b.box((0.3, 0.02, 0.15), (0.35, 0.95, 0.5), "paint_white_dirty", base=True)
    b.box((1.2, 0.04, 0.22), (-0.5, -0.98, 2.06), "sign_yellow", base=True)
    hl = g.part("Headlights", (0, -0.95, 0))
    hl.sph(0.07, (0.35, 0.22, 1.0), "GLOW_YELLOW", sub=1)
    hl.sph(0.06, (-0.6, 0.1, 0.72), "GLOW_YELLOW", sub=1)
    hl.sph(0.06, (-1.15, 0.1, 0.72), "GLOW_YELLOW", sub=1)


@asset("Vehicles")
def Motorcycle(g):
    b = g.part()
    _underbone(b)
    b.box((0.04, 0.04, 0.35), (-0.15, 0.1, 0.18), "metal_dark", rot=(0, 20, 0))  # kickstand
    b.box((0.06, 0.02, 0.08), (0, -0.78, 1.0), "glass_dark")


# ======================================================================================
# HORROR PROPS
# ======================================================================================

@asset("HorrorProps")
def SantoNino(g):
    """Santo Nino statue (~0.62 m) on a small wooden base, faces -Y."""
    b = g.part()
    b.box((0.26, 0.22, 0.08), (0, 0, 0), "wood_dark", base=True)
    b.cyl(0.1, 0.36, (0, 0, 0.08), "cloth_red", seg=8, r2=0.06)  # robe
    b.cyl(0.105, 0.04, (0, 0, 0.08), "cloth_gold", seg=8)  # hem trim
    b.cyl(0.125, 0.16, (0, 0.01, 0.3), "cloth_red", seg=8, r2=0.07)  # cape
    b.cyl(0.03, 0.04, (0, 0, 0.44), "skin", seg=6)
    b.sph(0.055, (0, 0, 0.5), "skin", scale=(0.9, 0.9, 1.05))
    b.box((0.03, 0.008, 0.008), (-0.02, -0.05, 0.505), "cloth_black")  # eyes
    b.box((0.03, 0.008, 0.008), (0.02, -0.05, 0.505), "cloth_black")
    b.cyl(0.05, 0.07, (0, 0, 0.545), "gold", seg=6, r2=0.065)  # crown
    b.box((0.05, 0.12, 0.04), (0.09, -0.06, 0.36), "cloth_red", rot=(30, 0, 0))  # left arm forward
    b.sph(0.035, (0.1, -0.12, 0.37), "gold")  # globe
    b.box((0.008, 0.008, 0.05), (0.1, -0.12, 0.41), "gold")
    b.box((0.05, 0.05, 0.15), (-0.11, -0.02, 0.42), "cloth_red", rot=(0, -15, 0))  # raised blessing arm
    b.sph(0.02, (-0.125, -0.02, 0.5), "skin")
    b.box((0.02, 0.02, 0.18), (-0.13, -0.05, 0.38), "gold")  # sceptre


@asset("HorrorProps")
def WoodenCross(g):
    b = g.part()
    b.box((0.07, 0.07, 1.2), (0, 0, 0), "wood_dark", base=True)
    b.box((0.55, 0.06, 0.07), (0, 0, 0.85), "wood_dark", base=True)
    b.box((0.2, 0.01, 0.1), (0, -0.04, 0.68), "paper", base=True)


@asset("HorrorProps")
def GraveCross(g):
    """White roadside accident-memorial cross on a little concrete base."""
    b = g.part()
    b.box((0.4, 0.3, 0.15), (0, 0, 0), "concrete_dark", base=True)
    b.box((0.06, 0.06, 0.9), (0, 0, 0.15), "paint_white_dirty", base=True)
    b.box((0.4, 0.05, 0.06), (0, 0, 0.75), "paint_white_dirty", base=True)
    b.tube([(-0.2, -0.04, 0.8), (-0.1, -0.06, 0.65), (0.1, -0.06, 0.65), (0.2, -0.04, 0.8)], 0.012, "cloth_white", seg=4)


@asset("HorrorProps")
def RoadAltar(g):
    """Small roadside shrine: pedestal + glass-fronted box with gable roof."""
    b = g.part()
    b.box((0.5, 0.5, 1.0), (0, 0, 0), "concrete_dirty", base=True)
    b.box((0.6, 0.6, 0.05), (0, 0, 1.0), "concrete_dark", base=True)
    b.box((0.5, 0.4, 0.55), (0, 0.03, 1.05), "paint_white_dirty", base=True)
    b.box((0.42, 0.02, 0.45), (0, 0.22, 1.1), "cloth_red", base=True)
    b.prism([(-0.33, 0), (0.33, 0), (0, 0.22)], 0.55, (0, 0.03, 1.6), "paint_blue")
    b.box((0.04, 0.02, 0.18), (0, -0.25, 1.85), "paint_white_dirty", base=True)
    b.box((0.12, 0.02, 0.04), (0, -0.25, 1.95), "paint_white_dirty", base=True)
    # wax drips and plastic flowers on the ledge
    for x in (-0.22, 0.2):
        b.cyl(0.025, 0.04, (x, -0.22, 1.05), "candle_wax", seg=6, r2=0.04)
        b.sph(0.03, (x + 0.02, -0.2, 0.99), "candle_wax", scale=(1.4, 1.4, 0.3))
    b.sph(0.035, (0.0, -0.2, 1.12), "cloth_red")
    gl = g.part("Glass")
    gl.box((0.44, 0.02, 0.48), (0, -0.18, 1.08), "GLASS", base=True)


@asset("HorrorProps")
def WallAltar(g):
    """Indoor wall altar shelf (back at +Y) with red cloth; statue/candles placed separately."""
    b = g.part()
    b.box((0.7, 0.3, 0.03), (0, 0, 0), "wood_dark", base=True)
    b.box((0.03, 0.2, 0.18), (-0.3, 0.05, -0.18), "wood_dark", base=True)
    b.box((0.03, 0.2, 0.18), (0.3, 0.05, -0.18), "wood_dark", base=True)
    b.box((0.72, 0.28, 0.005), (0, 0, 0.03), "cloth_red", base=True)
    b.box((0.72, 0.005, 0.15), (0, -0.14, -0.12), "cloth_red", base=True)
    b.box((0.04, 0.02, 0.5), (0, 0.13, 0.4), "wood_dark", base=True)
    b.box((0.25, 0.02, 0.04), (0, 0.13, 0.75), "wood_dark", base=True)
    b.box((0.5, 0.01, 0.35), (0.6, 0.15, 0.3), "photo", base=True)  # old calendar/photo


@asset("HorrorProps")
def Candle(g):
    b = g.part()
    b.cyl(0.025, 0.12, (0, 0, 0), "candle_wax", seg=6)
    b.sph(0.03, (0, 0, 0.01), "candle_wax", scale=(1.6, 1.6, 0.3))
    f = g.part("Flame", (0, 0, 0.14))
    f.sph(0.012, (0, 0, 0.01), "GLOW_WARM", scale=(1, 1, 2), sub=1)


@asset("HorrorProps")
def PhotoFrame(g):
    b = g.part()
    b.box((0.26, 0.02, 0.32), (0, 0, 0), "wood_dark", base=True)
    b.box((0.2, 0.005, 0.25), (0, -0.012, 0.035), "photo", base=True)
    b.box((0.04, 0.12, 0.2), (0, 0.06, 0), "wood_dark", rot=(25, 0, 0), base=True)


@asset("HorrorProps")
def BrokenMirror(g):
    """Restroom mirror on wall, face -Y."""
    b = g.part()
    b.box((0.5, 0.02, 0.65), (0, 0, 0), "metal_gray", base=True)
    b.box((0.44, 0.005, 0.59), (0, -0.012, 0.03), "mirror_broken", base=True)


@asset("HorrorProps")
def Newspapers(g):
    b = g.part()
    rnd = random.Random(2)
    for i in range(6):
        b.box((0.42, 0.3, 0.012), (rnd.uniform(-0.03, 0.03), rnd.uniform(-0.03, 0.03), i * 0.013), "paper",
              rot=(0, 0, rnd.uniform(-10, 10)), base=True)
    b.box((0.42, 0.3, 0.01), (0.35, 0.1, 0), "photo", rot=(0, 0, 35), base=True)


@asset("HorrorProps")
def WarningSign(g):
    """Handwritten cardboard warning on a stake. Board separate (text via SurfaceGui)."""
    b = g.part()
    b.box((0.05, 0.05, 1.3), (0, 0.03, 0), "wood_old", base=True)
    w = g.part("Board", (0, -0.01, 0.75))
    w.box((0.8, 0.01, 0.55), (0, 0, 0), "cardboard", rot=(0, 3, 0), base=True)


@asset("HorrorProps")
def Silhouette(g):
    """Too-tall, too-thin standing figure (2.05 m). Faces -Y. Unsettling proportions."""
    b = g.part()
    for x in (-0.07, 0.07):
        b.cyl(0.045, 0.95, (x, 0, 0), "cloth_black", seg=5, r2=0.06)
    b.cyl(0.15, 0.7, (0, 0, 0.92), "cloth_black", seg=6, r2=0.17, )
    b.box((0.36, 0.16, 0.12), (0, 0, 1.6), "cloth_black", base=True)
    b.cyl(0.035, 0.14, (0, 0, 1.7), "cloth_black", seg=5)
    b.sph(0.085, (0, 0, 1.92), "cloth_black", scale=(0.85, 0.9, 1.25))
    for x in (-0.21, 0.21):  # very long arms hanging to the knees
        b.tube([(x, 0, 1.66), (x * 1.08, 0.01, 1.2), (x * 1.05, -0.02, 0.62)], 0.035, "cloth_black", seg=5)
        b.box((0.04, 0.03, 0.18), (x * 1.05, -0.02, 0.45), "cloth_black", base=True)


@asset("HorrorProps")
def WhiteLady(g):
    """Long white dress, very long black hair covering the face. Faces -Y."""
    b = g.part()
    b.cyl(0.32, 1.25, (0, 0, 0), "cloth_white", seg=8, r2=0.15)
    b.cyl(0.15, 0.25, (0, 0, 1.25), "cloth_white", seg=8, r2=0.13)
    b.sph(0.1, (0, 0, 1.62), "skin", scale=(0.85, 0.9, 1.1))
    b.box((0.24, 0.24, 0.85), (0, 0.0, 0.88), "hair_black", base=True)  # hair hangs to the waist
    b.box((0.22, 0.04, 0.75), (0, -0.12, 0.95), "hair_black", base=True)  # over the face
    for x in (-0.18, 0.18):
        b.tube([(x, 0, 1.45), (x * 1.1, -0.03, 1.1), (x * 1.0, -0.05, 0.82)], 0.035, "cloth_white", seg=5)
        b.box((0.035, 0.02, 0.12), (x, -0.05, 0.7), "skin", base=True)


@asset("HorrorProps")
def Customer(g):
    """The quiet customer: plaid shirt, a little too still, slightly too long neck. Faces -Y."""
    b = g.part()
    for x in (-0.1, 0.1):
        b.box((0.13, 0.14, 0.82), (x, 0, 0.06), "paint_blue", base=True)
        b.box((0.13, 0.22, 0.07), (x, -0.04, 0), "rubber_black", base=True)
    b.box((0.42, 0.22, 0.6), (0, 0, 0.88), "cloth_plaid", base=True)
    for x in (-0.25, 0.25):
        b.box((0.11, 0.13, 0.6), (x, 0, 0.86), "cloth_plaid", base=True)
        b.box((0.09, 0.1, 0.12), (x, 0, 0.74), "skin", base=True)
    b.cyl(0.05, 0.16, (0, 0, 1.48), "skin", seg=6)
    b.box((0.22, 0.24, 0.27), (0, 0, 1.62), "skin", base=True)
    b.box((0.23, 0.25, 0.08), (0, 0.01, 1.85), "hair_black", base=True)
    b.box((0.23, 0.06, 0.2), (0, 0.11, 1.68), "hair_black", base=True)
    b.box((0.05, 0.01, 0.02), (-0.05, -0.125, 1.74), "cloth_black", base=True)
    b.box((0.05, 0.01, 0.02), (0.05, -0.125, 1.74), "cloth_black", base=True)
    b.box((0.08, 0.01, 0.015), (0, -0.125, 1.66), "cloth_black", base=True)
