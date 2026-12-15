"""JATOT - Guard role props (perimeter, electrical, generator, fence, gate, equipment, inspection vehicle).

Built with hg_lib and its atlas, like the R5-R7 props: metres, Z up, FRONT faces -Y, origin on the ground (or on the
mounting point for wall props). HG_Tools.GuardWorld places them. Separate parts ("_Door", "_Leaf"...) have their
origin on the hinge so Roblox can swing them.
"""
import math
import random

from hg_lib import asset

CAT = "Guard"


def _bolts(b, pts, y, r=0.018):
    for x, z in pts:
        b.cyl(r, 0.02, (x, y, z), "rust", rot=(90, 0, 0), seg=5, base=False)


def _wire(b, p0, p1, mat, sag=0.06, r=0.012, out=0.05):
    mx = [(p0[i] + p1[i]) / 2 for i in range(3)]
    b.tube([p0, (p0[0] * .7 + mx[0] * .3, p0[1] - out, p0[2] * .6 + mx[2] * .4 - sag), (mx[0], mx[1] - out, mx[2] - sag), p1], r, mat, seg=4)


# ------------------------------------------------------------------ lights
@asset(CAT)
def LightPost(g):
    """Perimeter light: concrete foot, galvanised pole with rust, one arm with a hooded lamp, an electrical box."""
    b = g.part()
    b.box((0.5, 0.5, 0.35), (0, 0, 0), "concrete_dirty", base=True)
    b.box((0.3, 0.3, 0.03), (0, 0, 0.35), "rust", base=True)
    b.cyl(0.085, 5.4, (0, 0, 0.35), "metal_gray", seg=8, r2=0.06)
    b.cyl(0.092, 0.5, (0, 0, 0.36), "rust", seg=8)
    b.cyl(0.072, 0.12, (0, 0, 4.4), "rust", seg=8)
    b.tube([(0, 0, 5.6), (0, -0.25, 5.85), (0, -0.9, 5.9)], 0.04, "metal_gray", seg=6)
    b.box((0.34, 0.55, 0.12), (0, -1.05, 5.88), "paint_black")
    b.box((0.42, 0.63, 0.04), (0, -1.05, 5.95), "rust")
    # box on the post
    b.box((0.36, 0.17, 0.52), (0, -0.17, 1.15), "wall_green", base=True)
    b.box((0.30, 0.02, 0.46), (0, -0.262, 1.18), "metal_dark", base=True)
    for i, m in enumerate(("plastic_red", "paint_yellow_dirty", "plastic_blue", "plastic_green")):
        x = -0.1 + i * 0.066
        _wire(b, (x, -0.275, 1.58), (0.1 - i * 0.066, -0.275, 1.24), m, sag=0.02, out=0.02)
    b.box((0.26, 0.03, 0.04), (0, -0.275, 1.6), "plastic_black")
    b.box((0.26, 0.03, 0.04), (0, -0.275, 1.22), "plastic_black")
    for s in (-1, 1):
        b.box((0.03, 0.07, 0.52), (s * 0.165, -0.285, 1.15), "wall_green", base=True)
        b.box((0.36, 0.07, 0.03), (0, -0.285, 1.41 + s * 0.245), "wall_green")
    b.tube([(0.1, -0.12, 1.67), (0.1, -0.1, 2.1), (0.06, -0.06, 2.6), (0.06, -0.05, 5.5)], 0.018, "rubber_black", seg=4)
    b.box((0.2, 0.2, 0.03), (0, 0, 2.5), "rust")
    lamp = g.part("Lamp")
    lamp.box((0.24, 0.42, 0.04), (0, -1.05, 5.80), "GLOW_WARM")
    d = g.part("Door", origin=(-0.18, -0.32, 1.41))
    d.box((0.36, 0.025, 0.52), (0.18, -0.015, 0), "wall_green")
    d.box((0.16, 0.01, 0.14), (0.18, -0.032, 0.08), "paint_yellow_dirty")
    d.prism([(-0.02, -0.05), (0.02, 0.0), (0.0, 0.0), (0.03, 0.05), (-0.015, 0.01), (0.005, 0.01)], 0.012, (0.18, -0.04, 0.08), "paint_black")
    d.box((0.03, 0.03, 0.07), (0.33, -0.03, 0), "rust")
    g.notes["lamp"] = (0, -1.05, 5.75)
    g.notes["box"] = (0, -0.35, 1.4)


# ------------------------------------------------------------------ wall boxes
def _cab(g, w, h, dp, body, inner, rim=0.05):
    b = g.part()
    b.box((w, dp, h), (0, -dp / 2, 0), body)
    b.box((w - 0.08, 0.02, h - 0.08), (0, -dp - 0.001, 0), inner)
    for sx in (-1, 1):
        b.box((0.04, rim, h), (sx * (w / 2 - 0.02), -dp - rim / 2, 0), body)
    for sz in (-1, 1):
        b.box((w, rim, 0.04), (0, -dp - rim / 2, sz * (h / 2 - 0.02)), body)
    return b


WIRES = ("plastic_red", "paint_yellow_dirty", "plastic_blue", "plastic_green", "plastic_white", "paint_orange")


@asset(CAT)
def FuseboxA(g):
    """Main Electrical Room fusebox: a tall grey steel switchboard cabinet, six fuse slots, a thick bus of wires,
    a red main lever on the side, hazard band. Origin = centre of the back (wall side)."""
    w, h, dp = 1.1, 1.5, 0.28
    b = _cab(g, w, h, dp, "metal_gray", "metal_dark", rim=0.15)
    y = -dp - 0.02
    for i in range(6):
        x = -0.4 + i * 0.16
        b.box((0.1, 0.05, 0.2), (x, y, 0.36), "plastic_white")
        b.cyl(0.03, 0.13, (x, y - 0.04, 0.36), "candle_wax", seg=6, base=False)
        b.cyl(0.032, 0.025, (x, y - 0.04, 0.42), "chrome", seg=6, base=False)
        b.cyl(0.032, 0.025, (x, y - 0.04, 0.30), "chrome", seg=6, base=False)
        _wire(b, (x, y, 0.24), (-0.4 + ((i * 5 + 2) % 6) * 0.16, y, -0.28), WIRES[i], sag=0.05, r=0.014, out=0.07)
    b.box((0.95, 0.05, 0.08), (0, y, -0.32), "plastic_black")
    b.box((0.95, 0.04, 0.16), (0, y, -0.52), "hazard_yb")
    b.box((0.08, 0.2, 0.2), (w / 2 + 0.04, -0.14, 0.2), "metal_dark")
    b.box((0.05, 0.06, 0.34), (w / 2 + 0.1, -0.2, 0.32), "paint_red", rot=(20, 0, 0))
    b.cyl(0.06, 1.0, (-0.3, -0.12, h / 2), "metal_gray", seg=6)
    b.cyl(0.06, 1.0, (0.1, -0.12, h / 2), "metal_gray", seg=6)
    b.cyl(0.045, 1.0, (0.3, -0.12, h / 2), "rust", seg=6)
    b.box((w, 0.15, 0.2), (0, -dp - 0.075, 0.65), "metal_gray")
    for x in (-0.15, 0.15):
        b.cyl(0.05, 0.05, (x, -dp - 0.16, 0.65), "plastic_black", rot=(90, 0, 0), seg=8, base=False)
    lr = g.part("LampFault")
    lr.cyl(0.035, 0.07, (-0.15, -dp - 0.17, 0.65), "GLOW_RED", rot=(90, 0, 0), seg=8, base=False)
    lg = g.part("LampOK")
    lg.cyl(0.035, 0.07, (0.15, -dp - 0.17, 0.65), "GLOW_GREEN", rot=(90, 0, 0), seg=8, base=False)
    d = g.part("Door", origin=(-w / 2, -dp - 0.15, -0.08))
    dh = h - 0.2
    d.box((w, 0.03, dh), (w / 2, -0.015, 0), "metal_gray")
    d.box((w - 0.16, 0.012, 0.05), (w / 2, -0.034, dh / 2 - 0.1), "rust")
    d.box((0.36, 0.012, 0.3), (w / 2, -0.034, 0.22), "paint_yellow_dirty")
    d.prism([(-0.05, -0.12), (0.05, 0.0), (0.0, 0.0), (0.07, 0.12), (-0.04, 0.02), (0.01, 0.02)], 0.012, (w / 2, -0.045, 0.22), "paint_black")
    for k in range(5):
        d.box((0.6, 0.015, 0.02), (w / 2, -0.034, -0.3 - k * 0.05), "metal_dark")
    d.box((0.05, 0.05, 0.16), (w - 0.1, -0.05, 0), "chrome")
    g.notes["front"] = (0, -dp - 0.4, 0)
    g.notes["label"] = (0, -dp - 0.05, -0.64)


@asset(CAT)
def FuseboxB(g):
    """Rear Generator Room fusebox: an older squat wooden-backed box, rusted green, three porcelain knife switches
    and a nest of loose wires, double conduit out of the bottom. Origin = centre of the back."""
    b = g.part()
    b.box((1.5, 0.05, 1.15), (0, -0.025, 0), "wood_dark")
    w, h, dp = 1.2, 0.85, 0.22
    b.box((w, dp, h), (0, -0.05 - dp / 2, 0), "sign_green")
    b.box((w - 0.1, 0.02, h - 0.1), (0, -0.05 - dp, 0), "rust")
    for sx in (-1, 1):
        b.box((0.05, 0.16, h), (sx * (w / 2 - 0.025), -0.35, 0), "sign_green")
    for sz in (-1, 1):
        b.box((w, 0.16, 0.05), (0, -0.35, sz * (h / 2 - 0.025)), "rust" if sz < 0 else "sign_green")
    y = -0.29
    for i in range(3):  # porcelain knife switches
        x = -0.36 + i * 0.36
        b.box((0.24, 0.05, 0.34), (x, y, 0.14), "plastic_white")
        for s in (-0.05, 0.05):
            b.box((0.02, 0.05, 0.24), (x + s, y - 0.045, 0.15), "gold")
        b.box((0.16, 0.05, 0.04), (x, y - 0.07, 0.28), "wood_dark")
    for i in range(6):
        x0, x1 = -0.46 + i * 0.18, -0.46 + ((i * 4 + 1) % 6) * 0.18
        _wire(b, (x0, y, -0.04), (x1, y, -0.34), WIRES[5 - i], sag=0.08, r=0.013, out=0.1)
    _wire(b, (0.3, y, -0.3), (0.5, -0.3, -0.75), "rubber_black", sag=0.1, out=0.12, r=0.016)
    b.cyl(0.05, 0.9, (-0.3, -0.16, -h / 2 - 0.9), "rust", seg=6)
    b.cyl(0.05, 0.9, (-0.15, -0.16, -h / 2 - 0.9), "metal_gray", seg=6)
    b.cyl(0.05, 0.6, (0.35, -0.16, h / 2), "rust", seg=6)
    b.box((0.3, 0.07, 0.12), (0.0, -0.1, h / 2 + 0.08), "plastic_black")
    lr = g.part("LampFault")
    lr.sph(0.04, (-0.07, -0.16, h / 2 + 0.08), "GLOW_RED", sub=1)
    lg = g.part("LampOK")
    lg.sph(0.04, (0.07, -0.16, h / 2 + 0.08), "GLOW_GREEN", sub=1)
    d = g.part("Door", origin=(w / 2, -0.43, 0))  # hinged on the right, unlike box A
    d.box((w, 0.025, h), (-w / 2, -0.013, 0), "sign_green")
    d.box((w - 0.1, 0.012, 0.06), (-w / 2, -0.03, -h / 2 + 0.1), "rust")
    d.box((0.5, 0.012, 0.14), (-w / 2, -0.03, 0.18), "paint_white_dirty")
    d.box((0.2, 0.012, 0.2), (-w / 2, -0.03, -0.1), "hazard_rw")
    d.cyl(0.05, 0.04, (-w + 0.12, -0.045, 0), "rust", rot=(90, 0, 0), seg=6, base=False)
    g.notes["front"] = (0, -0.7, 0)


@asset(CAT)
def BreakerPanel(g):
    """Breaker panel: cream steel box, two columns of five breakers, one big main breaker, door with a paper chart."""
    w, h, dp = 0.7, 0.95, 0.16
    b = _cab(g, w, h, dp, "wall_cream", "metal_dark", rim=0.09)
    y = -dp - 0.015
    for c in (-1, 1):
        for r in range(5):
            b.box((0.22, 0.03, 0.085), (c * 0.14, y, 0.16 - r * 0.11), "plastic_black")
            b.box((0.07, 0.04, 0.035), (c * 0.14 - c * 0.04, y - 0.025, 0.16 - r * 0.11), "plastic_white")
    b.box((0.2, 0.04, 0.12), (0, y, 0.32), "plastic_black")
    b.box((0.06, 0.06, 0.07), (0, y - 0.03, 0.34), "plastic_red")
    b.cyl(0.035, 0.9, (-0.18, -0.08, h / 2), "metal_gray", seg=6)
    b.cyl(0.035, 0.9, (0.12, -0.08, h / 2), "metal_gray", seg=6)
    lr = g.part("LampFault")
    lr.cyl(0.028, 0.05, (0.25, -dp - 0.06, 0.4), "GLOW_RED", rot=(90, 0, 0), seg=6, base=False)
    d = g.part("Door", origin=(-w / 2, -dp - 0.09, -0.04))
    d.box((w, 0.025, h - 0.1), (w / 2, -0.013, 0), "wall_cream")
    d.box((0.34, 0.01, 0.4), (w / 2, -0.03, 0.12), "paper")
    d.box((0.04, 0.03, 0.12), (w - 0.07, -0.035, 0), "metal_dark")
    d.box((0.5, 0.01, 0.05), (w / 2, -0.03, -0.32), "rust")
    g.notes["front"] = (0, -dp - 0.4, 0)


@asset(CAT)
def JunctionBox(g):
    """Small weatherproof junction box with two conduits (under each CCTV camera)."""
    b = g.part()
    b.box((0.34, 0.14, 0.42), (0, -0.07, 0), "metal_gray")
    b.box((0.28, 0.02, 0.34), (0, -0.15, 0), "wall_cream")
    b.box((0.14, 0.012, 0.1), (0, -0.165, 0.06), "paint_yellow_dirty")
    _bolts(b, [(-0.12, 0.14), (0.12, 0.14), (-0.12, -0.14), (0.12, -0.14)], -0.165)
    b.cyl(0.025, 1.6, (0.08, -0.06, 0.2), "metal_gray", seg=5)
    b.cyl(0.025, 1.0, (-0.08, -0.06, -1.2), "rust", seg=5)
    lr = g.part("LampFault")
    lr.sph(0.028, (0.1, -0.16, -0.08), "GLOW_RED", sub=1)


@asset(CAT)
def OutdoorCamera(g):
    """Outdoor security camera: beige housing with a sun hood on a wall bracket, lens towards -Y, tilted down."""
    b = g.part()
    b.box((0.16, 0.03, 0.2), (0, 0, 0), "metal_gray")
    b.tube([(0, 0, 0), (0, -0.16, 0.02), (0, -0.28, 0.1)], 0.025, "metal_gray", seg=5)
    b.push((0, -0.34, 0.16), (14, 0, 0))
    b.box((0.16, 0.42, 0.15), (0, 0, 0), "plastic_white")
    b.box((0.2, 0.5, 0.02), (0, -0.04, 0.095), "wall_cream")
    b.box((0.14, 0.02, 0.13), (0, -0.215, 0), "plastic_black")
    b.cyl(0.05, 0.06, (0, -0.24, 0), "glass_dark", rot=(90, 0, 0), seg=8, base=False)
    b.pop()
    b.tube([(0, -0.14, 0.12), (0.04, -0.06, -0.02), (0.02, -0.01, -0.12)], 0.012, "rubber_black", seg=4)
    l = g.part("Led")
    l.box((0.02, 0.02, 0.02), (0.055, -0.57, 0.15), "GLOW_RED")


# ------------------------------------------------------------------ generator and fuel
@asset(CAT)
def Generator(g):
    """Old skid-mounted diesel generator: engine block, radiator, alternator, day tank, control box, exhaust stack.
    Operator side is -Y."""
    b = g.part()
    L = 2.5
    for y in (-0.36, 0.36):
        b.box((L, 0.12, 0.14), (0, y, 0.04), "metal_dark", base=True)
    for x in (-1.1, 0, 1.1):
        b.box((0.1, 0.84, 0.1), (x, 0, 0.06), "rust", base=True)
    # engine
    b.box((1.0, 0.46, 0.5), (-0.2, 0, 0.24), "sign_green", base=True)
    b.box((0.92, 0.34, 0.2), (-0.2, 0, 0.74), "sign_green", base=True)
    for i in range(4):
        x = -0.55 + i * 0.235
        b.box((0.17, 0.3, 0.1), (x, 0, 0.94), "metal_dark", base=True)
        b.cyl(0.03, 0.06, (x, 0, 1.04), "rust", seg=5)
        b.tube([(x, -0.17, 0.9), (x + 0.02, -0.27, 0.8), (x + 0.02, -0.25, 0.6)], 0.012, "chrome", seg=4)
    b.box((0.95, 0.09, 0.1), (-0.2, 0.25, 0.82), "rust", base=True)  # manifold
    b.tube([(0.2, 0.28, 0.88), (0.2, 0.32, 1.2), (0.2, 0.3, 1.5), (0.2, 0.3, 2.05)], 0.055, "rust", seg=7)
    b.cyl(0.11, 0.5, (0.2, 0.3, 1.35), "rust", seg=8)
    b.box((0.14, 0.02, 0.14), (0.2, 0.3, 2.1), "metal_dark", rot=(30, 0, 0))
    b.cyl(0.07, 0.2, (-0.35, -0.28, 0.5), "paint_white_dirty", seg=8, base=False)  # oil filter
    b.cyl(0.07, 0.2, (-0.1, -0.28, 0.5), "paint_orange", seg=8, base=False)
    b.box((0.24, 0.1, 0.16), (-0.55, -0.26, 0.42), "metal_gray", base=True)  # injection pump
    # radiator and fan
    b.box((0.16, 0.76, 0.86), (-1.05, 0, 0.2), "metal_dark", base=True)
    for k in range(7):
        b.box((0.02, 0.66, 0.03), (-1.14, 0, 0.32 + k * 0.11), "metal_gray")
    b.box((0.2, 0.8, 0.06), (-1.05, 0, 1.04), "sign_green", base=True)
    b.cyl(0.05, 0.06, (-1.05, 0, 1.1), "gold", seg=8)
    b.cyl(0.3, 0.03, (-0.86, 0, 0.62), "metal_gray", rot=(0, 90, 0), seg=10, base=False)
    b.box((0.03, 0.06, 0.56), (-0.82, 0, 0.62), "paint_red")
    b.box((0.03, 0.56, 0.06), (-0.82, 0, 0.62), "paint_red")
    b.tube([(-0.95, 0.1, 1.0), (-0.78, 0.1, 1.06), (-0.62, 0.05, 0.96)], 0.035, "rubber_black", seg=6)
    # alternator
    b.cyl(0.27, 0.6, (0.62, 0, 0.5), "metal_gray", rot=(0, 90, 0), seg=10, base=False)
    for k in range(3):
        b.cyl(0.285, 0.03, (0.45 + k * 0.17, 0, 0.5), "metal_dark", rot=(0, 90, 0), seg=10, base=False)
    b.cyl(0.2, 0.08, (0.95, 0, 0.5), "rust", rot=(0, 90, 0), seg=10, base=False)
    b.box((0.4, 0.4, 0.12), (0.62, 0, 0.18), "metal_dark", base=True)
    # control box on the alternator
    b.box((0.5, 0.22, 0.46), (0.66, -0.2, 0.82), "metal_gray", base=True)
    b.box((0.44, 0.02, 0.4), (0.66, -0.315, 0.85), "paint_black", base=True)
    for x in (0.53, 0.66, 0.79):
        b.cyl(0.05, 0.02, (x, -0.33, 1.15), "paper", rot=(90, 0, 0), seg=10, base=False)
        b.box((0.008, 0.01, 0.04), (x, -0.345, 1.16), "paint_red", rot=(0, 30, 0))
    b.cyl(0.03, 0.04, (0.79, -0.34, 0.93), "plastic_red", rot=(90, 0, 0), seg=8, base=False)
    # day tank over the alternator end
    for x in (0.95, 1.2):
        for y in (0.05, 0.4):
            b.box((0.04, 0.04, 1.1), (x, y, 0.1), "metal_dark", base=True)
    b.box((0.44, 0.5, 0.36), (1.07, 0.22, 1.2), "paint_red", base=True)
    b.cyl(0.06, 0.05, (1.07, 0.14, 1.56), "metal_gray", seg=8)
    b.box((0.02, 0.02, 0.28), (1.0, -0.04, 1.24), "bottle_clear", base=True)
    b.tube([(0.95, 0.05, 1.2), (0.6, 0.3, 0.8), (-0.1, 0.28, 0.6), (-0.5, -0.2, 0.55)], 0.014, "rubber_black", seg=4)
    # battery
    b.box((0.3, 0.2, 0.22), (1.1, -0.25, 0.18), "plastic_black", base=True)
    b.tube([(1.05, -0.25, 0.42), (0.8, -0.34, 0.5), (0.2, -0.3, 0.35)], 0.016, "plastic_red", seg=4)
    _bolts(b, [(-0.6, 0.3), (-0.4, 0.3), (-0.2, 0.3), (0.0, 0.3), (0.2, 0.3)], -0.235)
    c = g.part("Cap", origin=(1.07, 0.14, 1.61))
    c.cyl(0.075, 0.05, (0, 0, 0), "metal_dark", seg=8)
    c.box((0.14, 0.03, 0.03), (0, 0, 0.06), "chrome")
    f = g.part("FuseCover", origin=(0.45, -0.32, 0.93))
    f.box((0.16, 0.03, 0.14), (0.1, -0.01, 0), "plastic_black")
    f.box((0.06, 0.012, 0.06), (0.1, -0.03, 0), "paint_yellow_dirty")
    lo = g.part("CableLoose")
    lo.tube([(0.45, -0.3, 0.55), (0.35, -0.5, 0.35), (0.2, -0.62, 0.06), (-0.05, -0.6, 0.05)], 0.025, "paint_orange", seg=5)
    lo.cyl(0.045, 0.12, (-0.1, -0.6, 0.05), "plastic_black", rot=(0, 90, 0), seg=6, base=False)
    fx = g.part("CableFixed")
    fx.tube([(0.45, -0.3, 0.55), (0.3, -0.44, 0.45), (0.1, -0.4, 0.5), (0.02, -0.27, 0.56)], 0.025, "paint_orange", seg=5)
    fx.cyl(0.045, 0.1, (0.02, -0.25, 0.57), "plastic_black", rot=(90, 0, 0), seg=6, base=False)
    lg = g.part("LampRun")
    lg.cyl(0.022, 0.04, (0.6, -0.34, 1.03), "GLOW_GREEN", rot=(90, 0, 0), seg=6, base=False)
    lr = g.part("LampFault")
    lr.cyl(0.022, 0.04, (0.72, -0.34, 1.03), "GLOW_RED", rot=(90, 0, 0), seg=6, base=False)
    g.notes["fuel"] = (1.07, -0.1, 1.5)
    g.notes["fuse"] = (0.55, -0.4, 0.93)
    g.notes["cable"] = (0.0, -0.4, 0.45)
    g.notes["start"] = (0.79, -0.4, 0.95)
    g.notes["exhaust"] = (0.2, 0.3, 2.15)
    g.notes["engine"] = (-0.2, 0, 0.8)


@asset(CAT)
def FuelTank(g):
    """Horizontal diesel storage tank on a steel cradle with a hand pump, drips of rust and a hazard band."""
    b = g.part()
    b.push((0, 0, 0.95))
    b.cyl(0.5, 1.9, (0, 0, 0), "paint_yellow_dirty", rot=(0, 90, 0), seg=12, base=False)
    for x in (-0.6, 0.6):
        b.cyl(0.51, 0.07, (x, 0, 0), "rust", rot=(0, 90, 0), seg=12, base=False)
    b.cyl(0.505, 0.2, (0, 0, 0), "hazard_yb", rot=(0, 90, 0), seg=12, base=False)
    b.pop()
    for x in (-0.6, 0.6):
        b.box((0.1, 0.9, 0.08), (x, 0, 0), "metal_dark", base=True)
        for y in (-0.36, 0.36):
            b.box((0.1, 0.08, 0.62), (x, y, 0), "metal_dark", base=True)
        b.box((0.1, 0.8, 0.1), (x, 0, 0.42), "metal_dark", base=True)
    b.cyl(0.08, 0.1, (0.3, 0, 1.44), "metal_gray", seg=8)
    b.cyl(0.045, 0.35, (-0.3, 0, 1.42), "paint_red", seg=6)
    b.box((0.1, 0.1, 0.16), (-0.3, 0, 1.75), "paint_red", base=True)
    b.tube([(-0.3, 0, 1.86), (-0.3, -0.2, 1.95), (-0.3, -0.4, 1.8)], 0.016, "chrome", seg=4)
    b.tube([(-0.3, -0.05, 1.8), (-0.3, -0.5, 1.6), (-0.34, -0.58, 0.9), (-0.3, -0.56, 0.5)], 0.022, "rubber_black", seg=5)
    g.notes["pump"] = (-0.3, -0.7, 1.1)


@asset(CAT)
def JerryCan(g):
    b = g.part()
    b.box((0.36, 0.17, 0.42), (0, 0, 0), "paint_red", base=True)
    b.box((0.2, 0.18, 0.04), (0, 0, 0.18), "rust", rot=(0, 40, 0))
    b.box((0.2, 0.18, 0.04), (0, 0, 0.18), "rust", rot=(0, -40, 0))
    for y in (-0.05, 0, 0.05):
        b.box((0.2, 0.02, 0.03), (-0.02, y, 0.48), "paint_red")
    for x in (-0.12, 0.08):
        b.box((0.03, 0.14, 0.07), (x, 0, 0.42), "paint_red", base=True)
    b.cyl(0.035, 0.09, (0.15, 0, 0.41), "metal_dark", rot=(0, 25, 0), seg=6)


# ------------------------------------------------------------------ rooms
def _block_wall(b, x0, x1, y, z0, z1, t=0.16, mat="hollowblock", axis="x"):
    if axis == "x":
        n = max(1, round((x1 - x0) / 1.2))
        for i in range(n):  # split so the block pattern tiles
            a, c = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
            zz = z0
            while zz < z1 - 0.01:
                z2 = min(zz + 1.2, z1)
                b.box((c - a, t, z2 - zz), ((a + c) / 2, y, zz), mat, base=True)
                zz = z2
    else:
        n = max(1, round((x1 - x0) / 1.2))
        for i in range(n):
            a, c = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
            zz = z0
            while zz < z1 - 0.01:
                z2 = min(zz + 1.2, z1)
                b.box((t, c - a, z2 - zz), (y, (a + c) / 2, zz), mat, base=True)
                zz = z2


@asset(CAT)
def ElectricalRoom(g):
    """Main Electrical Room: 5.0 x 4.0 m hollow-block utility shed, painted band, steel door, louvre, concrete roof,
    conduits out of the roof. Door opening at x -0.6..0.6 on the front."""
    W, D, H = 5.0, 4.0, 2.9
    hw, hd = W / 2, D / 2
    b = g.part()
    b.box((W + 0.3, D + 0.3, 0.1), (0, 0, 0), "concrete_dirty", base=True)
    b.box((1.6, 0.5, 0.05), (0, -hd - 0.35, 0), "concrete_dirty", base=True)
    t = 0.16
    _block_wall(b, -hw, -0.62, -hd + t / 2, 0.1, H)
    _block_wall(b, 0.62, hw, -hd + t / 2, 0.1, H)
    b.box((1.24, t, H - 2.3), (0, -hd + t / 2, 2.3), "hollowblock", base=True)
    _block_wall(b, -hw, hw, hd - t / 2, 0.1, H)
    _block_wall(b, -hd + t, hd - t, -hw + t / 2, 0.1, H, axis="y")
    _block_wall(b, -hd + t, hd - t, hw - t / 2, 0.1, H, axis="y")
    # faded painted band outside
    for x0, x1 in ((-hw, -0.7), (0.7, hw)):
        b.box((x1 - x0 + 0.02, 0.02, 0.8), ((x0 + x1) / 2, -hd - 0.005, 0.1), "paint_red", base=True)
        b.box((x1 - x0 + 0.02, 0.022, 0.06), ((x0 + x1) / 2, -hd - 0.006, 0.9), "paint_yellow_dirty", base=True)
    for sx in (-1, 1):
        b.box((0.02, D + 0.02, 0.8), (sx * (hw + 0.005), 0, 0.1), "paint_red", base=True)
        b.box((0.022, D + 0.02, 0.06), (sx * (hw + 0.006), 0, 0.9), "paint_yellow_dirty", base=True)
    # frame
    for sx in (-1, 1):
        b.box((0.08, 0.2, 2.2), (sx * 0.6, -hd + t / 2, 0.1), "metal_dark", base=True)
    b.box((1.28, 0.2, 0.08), (0, -hd + t / 2, 2.26), "metal_dark", base=True)
    # roof slab with a rust-stained drip edge
    b.box((W + 0.7, D + 0.8, 0.16), (0, -0.1, H), "concrete_dark", base=True)
    b.box((W + 0.74, 0.04, 0.2), (0, -hd - 0.5, H - 0.02), "rust", base=True)
    # louvre, sign plate, lamp bracket
    for k in range(5):
        b.box((0.8, 0.08, 0.02), (1.6, -hd - 0.02, 1.9 + k * 0.1), "metal_gray", rot=(35, 0, 0))
    b.box((0.9, 0.03, 0.62), (1.6, -hd - 0.005, 1.8), "metal_dark", base=True)
    b.box((1.5, 0.03, 0.34), (0, -hd - 0.03, 2.42), "paint_white_dirty", base=True)
    b.box((0.34, 0.02, 0.34), (-1.3, -hd - 0.02, 1.5), "paint_yellow_dirty", base=True)
    b.tube([(-1.3, -hd, 2.5), (-1.3, -hd - 0.2, 2.62), (-1.3, -hd - 0.28, 2.5)], 0.02, "metal_dark", seg=4)
    b.cyl(0.13, 0.08, (-1.3, -hd - 0.28, 2.42), "metal_dark", seg=8, r2=0.05)
    # conduits and cable tray inside along the back wall and up through the roof
    b.box((W - 0.4, 0.2, 0.05), (0, hd - t - 0.12, 2.62), "metal_gray")
    for i, m in enumerate(("rubber_black", "plastic_red", "rubber_black", "plastic_blue")):
        b.box((W - 0.42, 0.03, 0.03), (0, hd - t - 0.05 - i * 0.045, 2.66), m)
    for x in (1.9, 2.1):
        b.cyl(0.05, 1.1, (x, hd - 0.4, H + 0.1), "metal_gray", seg=6)
    b.box((0.5, 0.3, 0.25), (2.0, hd - 0.4, H + 1.1), "metal_gray", base=True)
    # rubber mat before the boards
    b.box((2.6, 0.8, 0.015), (-0.2, hd - 0.85, 0.1), "rubber_black", base=True)
    l = g.part("Tube")
    l.box((1.2, 0.06, 0.06), (0, 0, 2.8), "GLOW_WHITE")
    o = g.part("Bulb")
    o.sph(0.06, (-1.3, -hd - 0.28, 2.4), "GLOW_WARM", sub=1)
    d = g.part("Door", origin=(-0.56, -hd + 0.04, 0.12))
    d.box((1.12, 0.05, 2.12), (0.56, 0, 0), "paint_blue", base=True)
    d.box((0.9, 0.06, 0.04), (0.56, 0, 0.5), "rust", base=True)
    d.box((0.9, 0.06, 0.04), (0.56, 0, 1.6), "rust", base=True)
    d.box((1.1, 0.055, 0.16), (0.56, 0, 0.0), "rust", base=True)
    for s in (-1, 1):
        d.box((0.05, 0.05, 0.18), (1.0, s * 0.05, 1.0), "chrome", base=True)
    g.notes["sign"] = (0, -hd - 0.048, 2.59)
    g.notes["sign_size"] = (1.42, 0.28, 0)
    g.notes["fusebox"] = (-0.75, hd - t, 1.5)
    g.notes["panel"] = (hw - t, 0.35, 1.55)
    g.notes["cabinet"] = (-hw + t + 0.28, -0.2, 0.1)
    g.notes["tube"] = (0, 0, 2.7)
    g.notes["bulb"] = (-1.3, -hd - 0.28, 2.35)
    g.notes["inner_size"] = (W, D, H)


@asset(CAT)
def GeneratorRoom(g):
    """Rear Generator Room: 6.4 x 4.8 m lean-to. Low hollow-block walls, steel bars above them, rusty GI roof sloping
    to the back, one barred gate. Gate opening x 0.9..2.3 on the front."""
    W, D = 6.4, 4.8
    hw, hd = W / 2, D / 2
    b = g.part()
    b.box((W + 0.2, D + 0.2, 0.1), (0, 0, 0), "concrete_dark", base=True)
    t = 0.16
    lo = 1.2
    _block_wall(b, -hw, 0.85, -hd + t / 2, 0.1, lo)
    _block_wall(b, 2.35, hw, -hd + t / 2, 0.1, lo)
    _block_wall(b, -hw, hw, hd - t / 2, 0.1, 2.6)
    _block_wall(b, -hd + t, hd - t, -hw + t / 2, 0.1, lo, axis="y")
    _block_wall(b, -hd + t, hd - t, hw - t / 2, 0.1, lo, axis="y")
    top = 2.75
    for x, y in ((-hw + .08, -hd + .08), (0.85, -hd + .08), (2.35, -hd + .08), (hw - .08, -hd + .08), (-hw + .08, 0), (hw - .08, 0), (-hw + .08, hd - .08), (hw - .08, hd - .08)):
        b.box((0.1, 0.1, top), (x, y, 0.1), "wood_dark" if y > 0 else "metal_dark", base=True)
    # bars
    def bars(p0, p1):
        n = int(max(abs(p1[0] - p0[0]), abs(p1[1] - p0[1])) / 0.2)
        for i in range(1, n):
            x, y = p0[0] + (p1[0] - p0[0]) * i / n, p0[1] + (p1[1] - p0[1]) * i / n
            b.box((0.022, 0.022, top - lo), (x, y, lo), "rust", base=True)
        for z in (lo + 0.05, 2.0):
            b.box((abs(p1[0] - p0[0]) + 0.03, abs(p1[1] - p0[1]) + 0.03, 0.04), ((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, z), "rust")
    bars((-hw + .1, -hd + .08), (0.85, -hd + .08))
    bars((2.35, -hd + .08), (hw - .1, -hd + .08))
    bars((-hw + .08, -hd + .1), (-hw + .08, hd - .1))
    bars((hw - .08, -hd + .1), (hw - .08, hd - .1))
    b.box((W, 0.1, 0.12), (0, -hd + .08, top + 0.04), "wood_old", base=True)
    b.box((W, 0.1, 0.12), (0, hd - .08, 2.6), "wood_old", base=True)
    # sloped corrugated roof in sheets
    for i in range(6):
        x = -hw + 0.1 + (W - 0.2) * (i + 0.5) / 6
        b.box((W / 6 + 0.06, D + 0.9, 0.03), (x, -0.05, 2.9 + (i % 2) * 0.015), "corrugated_rust" if i in (1, 4, 5) else "corrugated", rot=(-2.6, 0, 0))
    b.box((1.5, 0.03, 0.34), (-1.2, -hd - 0.02, 2.2), "paint_white_dirty", base=True)
    b.box((0.4, 0.03, 0.4), (-2.6, -hd - 0.01, 0.55), "hazard_rw", base=True)
    # oil stains, sandbags, drip tray
    b.box((2.7, 1.3, 0.012), (-1.0, 0.15, 0.1), "rubber_black", base=True)
    for i in range(3):
        b.sph(0.24, (-2.7 + i * 0.02, -1.75 + i * 0.42, 0.22), "cardboard", scale=(1.1, 0.9, 0.5))
    l = g.part("Bulb")
    l.sph(0.07, (0.4, -0.4, 2.5), "GLOW_WARM", sub=1)
    b.cyl(0.04, 0.1, (0.4, -0.4, 2.56), "plastic_black", seg=6)
    b.tube([(0.4, -0.4, 2.65), (0.4, -0.4, 2.86)], 0.01, "rubber_black", seg=4)
    d = g.part("Door", origin=(0.92, -hd + 0.08, 0.14))
    w = 1.38
    for x in (0.03, w - 0.03):
        d.box((0.05, 0.05, 2.3), (x, 0, 0), "metal_dark", base=True)
    for z in (0.0, 1.0, 2.25):
        d.box((w, 0.05, 0.05), (w / 2, 0, z), "metal_dark", base=True)
    for i in range(1, 8):
        d.box((0.022, 0.022, 2.28), (w * i / 8, 0, 0), "rust", base=True)
    d.box((w - 0.08, 0.03, 0.95), (w / 2, 0, 0.04), "corrugated_rust", base=True)
    for s in (-1, 1):
        d.box((0.14, 0.04, 0.1), (w - 0.12, s * 0.04, 1.0), "chrome", base=True)
    g.notes["sign"] = (-1.2, -hd - 0.038, 2.37)
    g.notes["sign_size"] = (1.42, 0.28, 0)
    g.notes["generator"] = (-1.0, 0.15, 0.1)
    g.notes["fusebox"] = (1.75, hd - t, 1.45)
    g.notes["bulb"] = (0.4, -0.4, 2.45)
    g.notes["can"] = (2.7, 0.2, 0.1)


# ------------------------------------------------------------------ fences and gate
def _mesh(b, w, z0, z1, warp=None, mat="metal_gray", step=0.22, r=0.011):
    """Chain-link look: two sets of diagonal flat strips clipped to the panel; warp(x, z) -> (x, y, z)."""
    warp = warp or (lambda x, z: (x, 0, z))
    h = z1 - z0
    k = -h
    while k < w:
        for flip in (False, True):
            xa, xb = max(k, 0), min(k + h, w)
            if xb - xa > 0.05:
                za, zb = z0 + (xa - k), z0 + (xb - k)
                n = 3 if warp.__name__ != "<lambda>" else 1
                for i in range(n):
                    x0, x1 = xa + (xb - xa) * i / n, xa + (xb - xa) * (i + 1) / n
                    u0, u1 = za + (zb - za) * i / n, za + (zb - za) * (i + 1) / n
                    if flip:
                        x0, x1 = w - x0, w - x1
                    p, q = warp(x0 - w / 2, u0), warp(x1 - w / 2, u1)
                    b.quad([(p[0], p[1], p[2] - r), (q[0], q[1], q[2] - r), (q[0], q[1], q[2] + r), (p[0], p[1], p[2] + r)], mat)
        k += step


def _fence_posts(b, w, h, lean=0.0):
    for sx in (-1, 1):
        b.cyl(0.04, h, (sx * w / 2, 0, 0), "rust" if sx > 0 else "metal_gray", seg=6, rot=(lean * (sx > 0), 0, 0))
        b.cyl(0.09, 0.12, (sx * w / 2, 0, 0), "concrete_dirty", seg=6)


@asset(CAT)
def FencePanel(g):
    """Chain-link panel, 3 m wide, 2.2 m high, pipe frame."""
    b = g.part()
    _fence_posts(b, 3.0, 2.25)
    for z in (0.15, 2.15):
        b.box((3.0, 0.035, 0.035), (0, 0, z), "metal_gray")
    _mesh(b, 3.0, 0.15, 2.15)
    for i in range(3):
        b.box((3.0, 0.012, 0.012), (0, -0.06 - i * 0.05, 2.28 + i * 0.07), "rust")
    for sx in (-1, 1):
        b.box((0.03, 0.2, 0.03), (sx * 1.48, -0.1, 2.35), "metal_gray", rot=(-54, 0, 0))


@asset(CAT)
def FencePanelLoose(g):
    """The same panel with the mesh torn from the right post and curling, the top rail dropped."""
    b = g.part()
    _fence_posts(b, 3.0, 2.25, lean=7)
    b.box((3.0, 0.035, 0.035), (0, 0, 0.15), "metal_gray")
    b.box((2.95, 0.035, 0.035), (0, -0.04, 1.9), "rust", rot=(0, 9, 0))

    def curl(x, z):
        k = max(0.0, (x + 0.1) / 1.6)
        u = max(0.0, (z - 0.15) / 2.0)
        return (x - 0.45 * k * k * u, -0.75 * k * k * (0.3 + u), z - 0.35 * k * u)
    _mesh(b, 3.0, 0.15, 2.15, warp=curl, mat="rust")
    for i in range(3):
        b.tube([(-1.5, -0.06 - i * .05, 2.28 + i * .07), (0, -0.2, 1.9 + i * .06), (1.2, -0.5, 1.2 + i * .1)], 0.008, "rust", seg=3)


@asset(CAT)
def SheetPanel(g):
    """GI sheet patch on a timber frame, 3 m wide, 2.1 m high."""
    b = g.part()
    for x in (-1.46, 0, 1.46):
        b.box((0.08, 0.08, 2.2), (x, 0.06, 0), "wood_old", base=True)
    for z in (0.4, 1.7):
        b.box((3.0, 0.05, 0.08), (0, 0.06, z), "wood_old")
    for i in range(3):
        b.box((1.02, 0.025, 2.0), (-1.0 + i, -0.01 - (i % 2) * 0.012, 0.08), ("corrugated", "corrugated_rust", "corrugated")[i], base=True)
    _bolts(b, [(-1.3 + i * 0.5, z) for i in range(6) for z in (0.4, 1.7)], -0.035, 0.014)


@asset(CAT)
def SheetPanelLoose(g):
    """The same patch with the middle sheet hanging off its nails and a dark gap behind."""
    b = g.part()
    for x in (-1.46, 0, 1.46):
        b.box((0.08, 0.08, 2.2), (x, 0.06, 0), "wood_old", base=True)
    for z in (0.4, 1.7):
        b.box((3.0, 0.05, 0.08), (0, 0.06, z), "wood_dark")
    b.box((1.02, 0.025, 2.0), (-1.0, -0.01, 0.08), "corrugated", base=True)
    b.box((1.02, 0.025, 2.0), (0.16, -0.2, 0.1), "corrugated_rust", rot=(-9, 14, 4), base=True)
    b.box((1.02, 0.025, 2.0), (1.0, -0.01, 0.08), "corrugated", base=True)
    _bolts(b, [(-1.3, 0.4), (-0.8, 0.4), (-1.3, 1.7), (0.8, 1.7), (1.3, 1.7), (1.3, 0.4)], -0.035, 0.014)


@asset(CAT)
def GatePost(g):
    b = g.part()
    b.box((0.26, 0.26, 2.3), (0, 0, 0), "hollowblock", base=True)
    b.box((0.34, 0.34, 0.08), (0, 0, 2.3), "concrete_dark", base=True)


@asset(CAT)
def GateLeaf(g):
    """One leaf of the rear security gate, hinge at the origin, 2.8 m along +X."""
    b = g.part()
    w = 2.8
    for x in (0.04, w - 0.04):
        b.box((0.07, 0.06, 1.95), (x, 0, 0.1), "metal_dark", base=True)
    for z in (0.1, 1.05, 1.99):
        b.box((w, 0.06, 0.06), (w / 2, 0, z), "metal_dark", base=True)
    for i in range(1, 14):
        b.box((0.025, 0.025, 2.1), (w * i / 14, 0, 0.12), "rust", base=True)
        b.cyl(0.025, 0.1, (w * i / 14, 0, 2.2), "rust", seg=4, r2=0.002)
    b.box((w - 0.1, 0.025, 0.9), (w / 2, 0, 0.14), "corrugated_rust", base=True)
    b.box((0.5, 0.04, 0.34), (w / 2, 0, 1.4), "hazard_rw")
    for z in (0.4, 1.7):
        b.cyl(0.04, 0.14, (0, 0, z), "chrome", seg=6)


@asset(CAT)
def Padlock(g):
    """Padlock with a wrapped chain, for the middle of the gate. Origin at the lock body."""
    b = g.part()
    b.box((0.15, 0.07, 0.13), (0, -0.08, 0), "gold")
    b.box((0.02, 0.01, 0.04), (0, -0.12, -0.02), "paint_black")
    b.tube([(-0.045, -0.08, 0.06), (-0.045, -0.08, 0.13), (0, -0.08, 0.17), (0.045, -0.08, 0.13), (0.045, -0.08, 0.06)], 0.014, "chrome", seg=5)
    for k in range(10):
        a = 2 * math.pi * k / 10
        b.box((0.05, 0.022, 0.03), (math.cos(a) * 0.13, math.sin(a) * 0.08, 0.13 + 0.02 * math.sin(a * 2)), "metal_gray", rot=(90 * (k % 2), 0, math.degrees(a) + 90))


# ------------------------------------------------------------------ equipment
@asset(CAT)
def StorageCabinet(g):
    """Two-door steel equipment locker with shelves, 1.2 m wide, 1.9 m tall."""
    b = g.part()
    w, d, h = 1.2, 0.5, 1.9
    b.box((w, 0.03, h), (0, d / 2, 0.06), "metal_gray", base=True)
    for s in (-1, 1):
        b.box((0.03, d, h), (s * w / 2, 0, 0.06), "metal_gray", base=True)
        for y in (-0.2, 0.2):
            b.box((0.06, 0.06, 0.06), (s * (w / 2 - 0.05), y, 0), "metal_dark", base=True)
    for z in (0.06, 0.55, 1.0, 1.45, 1.93):
        b.box((w, d, 0.03), (0, 0, z), "metal_gray", base=True)
    b.box((0.4, 0.3, 0.2), (-0.3, 0.03, 0.58), "cardboard", base=True)
    b.cyl(0.14, 0.1, (0.3, 0, 0.58), "paint_orange", seg=10)
    b.box((0.5, 0.2, 0.14), (0.25, 0.05, 1.48), "plastic_blue", base=True)
    b.cyl(0.06, 0.22, (-0.35, 0, 1.48), "plastic_red", seg=8)
    for s, n in ((-1, "DoorL"), (1, "DoorR")):
        p = g.part(n, origin=(s * w / 2, -d / 2, 0.08))
        p.box((w / 2 - 0.01, 0.025, h - 0.04), (-s * w / 4, -0.015, 0), "wall_green", base=True)
        for k in range(3):
            p.box((0.3, 0.012, 0.015), (-s * w / 4, -0.03, 1.6 + k * 0.05), "metal_dark")
        p.box((0.03, 0.04, 0.14), (-s * (w / 2 - 0.07), -0.04, 0.95), "chrome")
        p.box((0.5, 0.012, 0.06), (-s * w / 4, -0.03, 0.1), "rust")
    g.notes["shelf"] = (0, 0, 1.03)
    g.notes["front"] = (0, -0.5, 1.1)


@asset(CAT)
def Toolbox(g):
    b = g.part()
    b.box((0.46, 0.21, 0.18), (0, 0, 0), "paint_red", base=True)
    b.prism([(-0.105, 0), (0.105, 0), (0.06, 0.07), (-0.06, 0.07)], 0.46, (0, 0, 0.18), "paint_red", rot=(0, 0, 90))
    b.box((0.47, 0.215, 0.02), (0, 0, 0.175), "rust")
    for s in (-1, 1):
        b.box((0.05, 0.02, 0.07), (s * 0.15, -0.11, 0.17), "chrome")
        b.box((0.02, 0.02, 0.07), (s * 0.1, 0, 0.25), "metal_dark", base=True)
    b.cyl(0.015, 0.24, (0, 0, 0.325), "plastic_black", rot=(0, 90, 0), seg=6, base=False)


@asset(CAT)
def WalkieTalkie(g):
    b = g.part()
    b.box((0.07, 0.04, 0.17), (0, 0, 0), "plastic_black", base=True)
    b.box((0.05, 0.01, 0.06), (0, -0.022, 0.03), "metal_dark", base=True)
    b.box((0.045, 0.01, 0.03), (0, -0.022, 0.12), "wall_green", base=True)
    b.cyl(0.009, 0.16, (-0.022, 0, 0.17), "rubber_black", seg=5)
    b.cyl(0.011, 0.02, (0.02, 0, 0.17), "metal_gray", seg=6)
    b.box((0.01, 0.025, 0.05), (-0.038, 0, 0.1), "paint_orange", base=True)


@asset(CAT)
def KeyRing(g):
    b = g.part()
    b.tube([(0.07 * math.cos(a * math.pi / 5), 0.07 * math.sin(a * math.pi / 5), 0.015) for a in range(11)], 0.008, "chrome", seg=4)
    for i in range(4):
        b.push((0.07, 0.0, 0.015 + i * 0.006), (0, 0, -35 + i * 24))
        b.cyl(0.024, 0.006, (0.03, 0, 0), ("gold", "chrome", "gold", "rust")[i], seg=8)
        b.box((0.09, 0.014, 0.006), (0.09, 0, 0.003), ("gold", "chrome", "gold", "rust")[i])
        b.box((0.014, 0.016, 0.006), (0.12, 0.012, 0.003), ("gold", "chrome", "gold", "rust")[i])
        b.pop()


@asset(CAT)
def FuseCarton(g):
    """A small open carton with spare fuses."""
    b = g.part()
    b.box((0.3, 0.2, 0.12), (0, 0, 0), "label_c", base=True)
    b.box((0.26, 0.16, 0.01), (0, 0, 0.12), "cardboard", base=True)
    for i in range(5):
        b.cyl(0.02, 0.1, (-0.1 + i * 0.05, 0, 0.1), "candle_wax", seg=6)
        b.cyl(0.021, 0.02, (-0.1 + i * 0.05, 0, 0.18), "chrome", seg=6)


@asset(CAT)
def MaintenanceGear(g):
    """Coiled extension cord with a hard hat and gloves."""
    b = g.part()
    for k in range(3):
        b.tube([(0.2 * math.cos(a * math.pi / 5), 0.2 * math.sin(a * math.pi / 5), 0.03 + k * 0.035) for a in range(11)], 0.02, "paint_orange", seg=5)
    b.sph(0.14, (0.02, 0.02, 0.12), "paint_yellow_dirty", scale=(1, 1.15, 0.85), sub=2)
    b.cyl(0.17, 0.015, (0.02, 0.0, 0.1), "paint_yellow_dirty", seg=10)


@asset(CAT)
def LostFlashlight(g):
    b = g.part()
    b.cyl(0.028, 0.2, (0, 0, 0.04), "plastic_black", rot=(0, 90, 0), seg=8, base=False)
    b.cyl(0.03, 0.07, (0.13, 0, 0.04), "paint_yellow_dirty", rot=(0, 90, 0), seg=8, r2=0.045, base=False)
    b.cyl(0.04, 0.005, (0.17, 0, 0.04), "chrome", rot=(0, 90, 0), seg=8, base=False)


@asset(CAT)
def Footprint(g):
    """One muddy bare footprint, toes towards -Y."""
    b = g.part()
    pts = [(-0.045, 0.14), (0.035, 0.14), (0.05, 0.06), (0.035, -0.02), (0.06, -0.1), (-0.055, -0.12), (-0.05, 0.02), (-0.06, 0.08)]
    b.quad([(x, y, 0.006) for x, y in pts], "dirt")
    for i, (x, y, r) in enumerate(((-0.045, -0.155, 0.02), (-0.012, -0.165, 0.015), (0.015, -0.16, 0.013), (0.038, -0.15, 0.012), (0.058, -0.132, 0.011))):
        b.cyl(r, 0.004, (x, y, 0.003), "dirt", seg=6)


@asset(CAT)
def ScratchMarks(g):
    """Four long claw scratches for a wall or sheet; flat, facing -Y, origin at the centre."""
    b = g.part()
    rng = random.Random(7)
    for i in range(4):
        x = -0.15 + i * 0.1
        pts = [(x + rng.uniform(-.01, .01), 0.45 - k * 0.2 + rng.uniform(-.02, .02)) for k in range(5)]
        for k in range(4):
            (x0, z0), (x1, z1) = pts[k], pts[k + 1]
            w0, w1 = 0.006 + 0.008 * (k > 0), 0.014 if k < 3 else 0.002
            b.quad([(x0 - w0, -0.01, z0), (x1 - w1, -0.01, z1), (x1 + w1, -0.01, z1), (x0 + w0, -0.01, z0)], "chrome")


# ------------------------------------------------------------------ inspection vehicle
def _sedan(g, paint, trim):
    """A tired 1980s-style box sedan, nose at -Y, 4.3 m long. Glass, left front door, hood and trunk are parts."""
    b = g.part()
    hw = 0.82
    for y in (-1.3, 1.25):
        for x in (-0.72, 0.72):
            b.cyl(0.3, 0.19, (x, y, 0.3), "rubber_black", rot=(0, 90, 0), seg=12, base=False)
            b.cyl(0.16, 0.2, (x, y, 0.3), "rust", rot=(0, 90, 0), seg=8, base=False)
    b.box((1.5, 3.9, 0.14), (0, 0, 0.26), "metal_dark", base=True)
    # sides with wheel arches: sills, front and rear quarters
    for s in (-1, 1):
        x = s * (hw - 0.04)
        b.box((0.08, 0.36, 0.42), (x, -1.93, 0.36), paint, base=True)
        b.box((0.08, 1.96, 0.2), (x, -0.02, 0.3), "rust", base=True)
        b.box((0.08, 0.52, 0.42), (x, 1.86, 0.36), paint, base=True)
        b.box((0.08, 0.7, 0.2), (x, -1.3, 0.62), paint, base=True)
        b.box((0.08, 0.7, 0.22), (x, 1.25, 0.62), paint, base=True)
        for y0, y1 in ((-0.95, 0.0), (0.0, 0.9)):
            if not (s > 0 and y0 < -0.5):  # driver's door (left side of the car = +X when the nose is at -Y)
                b.box((0.07, y1 - y0 - 0.03, 0.42), (x, (y0 + y1) / 2, 0.42), paint, base=True)
        b.box((0.09, 4.1, 0.03), (x, -0.02, 0.66), trim)
        b.box((0.07, 4.1, 0.04), (x, 0, 0.84), paint)
        for y, lean in ((-0.71, -32), (0.12, 0), (1.12, 27)):
            b.box((0.05, 0.06, 0.56), (s * 0.7, y, 1.1), paint, rot=(lean, 0, s * 0))
    # nose and tail
    b.box((1.64, 0.06, 0.36), (0, -2.1, 0.4), "paint_black", base=True)
    for k in range(5):
        b.box((0.8, 0.03, 0.02), (0, -2.14, 0.48 + k * 0.05), "chrome")
    for x in (-0.6, 0.6):
        b.box((0.28, 0.05, 0.18), (x, -2.13, 0.6), "bottle_clear")
        b.box((0.34, 0.05, 0.18), (x, 2.13, 0.64), "plastic_red")
    b.box((1.68, 0.14, 0.13), (0, -2.17, 0.36), "chrome")
    b.box((1.68, 0.14, 0.13), (0, 2.17, 0.4), "chrome")
    b.box((1.64, 0.06, 0.4), (0, 2.1, 0.42), paint, base=True)
    b.box((0.42, 0.02, 0.16), (0, 2.155, 0.66), "paint_white_dirty")
    b.box((0.42, 0.02, 0.16), (0, -2.25, 0.36), "paint_white_dirty")
    # engine bay
    b.box((1.4, 1.1, 0.1), (0, -1.5, 0.45), "metal_dark", base=True)
    b.box((0.7, 0.6, 0.22), (0, -1.45, 0.55), "rust", base=True)
    b.box((0.26, 0.18, 0.18), (0.48, -1.8, 0.55), "plastic_black", base=True)
    b.cyl(0.2, 0.07, (0, -1.45, 0.77), "metal_gray", seg=10)
    # cabin
    b.box((1.5, 2.0, 0.06), (0, 0.1, 0.38), "plastic_black", base=True)
    b.box((1.5, 0.24, 0.3), (0, -0.78, 0.6), "plastic_black", base=True)
    b.tube([(0.36 + 0.16 * math.cos(a * math.pi / 5), -0.55 - 0.05 * math.sin(a * math.pi / 5), 0.9 + 0.15 * math.sin(a * math.pi / 5)) for a in range(11)], 0.014, "plastic_black", seg=4)
    for x in (-0.36, 0.36):
        b.box((0.52, 0.5, 0.16), (x, -0.2, 0.44), "vinyl_seat", base=True)
        b.box((0.52, 0.12, 0.6), (x, 0.08, 0.56), "vinyl_seat", rot=(-10, 0, 0), base=True)
    b.box((1.3, 0.5, 0.16), (0, 0.75, 0.44), "vinyl_seat", base=True)
    b.box((1.3, 0.12, 0.55), (0, 1.02, 0.56), "vinyl_seat", rot=(-12, 0, 0), base=True)
    # roof
    b.box((1.42, 1.6, 0.05), (0, 0.2, 1.36), paint)
    b.box((1.36, 1.5, 0.03), (0, 0.2, 1.395), "rust" if paint != "wall_cream" else paint)
    # glass
    b.quad([(-0.68, -0.86, 0.86), (0.68, -0.86, 0.86), (0.66, -0.56, 1.34), (-0.66, -0.56, 1.34)], "GLASS")
    b.quad([(-0.68, 1.24, 0.86), (0.68, 1.24, 0.86), (0.66, 1.0, 1.34), (-0.66, 1.0, 1.34)], "GLASS")
    for s in (-1, 1):
        b.quad([(s * 0.76, -0.8, 0.86), (s * 0.76, 0.1, 0.86), (s * 0.7, 0.1, 1.34), (s * 0.7, -0.54, 1.34)], "GLASS")
        b.quad([(s * 0.76, 0.14, 0.86), (s * 0.76, 1.18, 0.86), (s * 0.7, 0.98, 1.34), (s * 0.7, 0.14, 1.34)], "GLASS")
    b.box((0.16, 0.06, 0.1), (0.9, -0.7, 0.95), "paint_black")
    h = g.part("Hood", origin=(0, -0.92, 0.85))
    h.box((1.56, 1.2, 0.04), (0, -0.6, 0), paint)
    h.box((0.5, 0.9, 0.02), (0.1, -0.6, 0.025), "rust")
    tr = g.part("Trunk", origin=(0, 1.26, 0.85))
    tr.box((1.56, 0.86, 0.04), (0, 0.43, 0), paint)
    d = g.part("Door", origin=(hw - 0.04, -0.93, 0.63))
    d.box((0.07, 0.92, 0.42), (0, 0.47, 0), paint)
    d.box((0.09, 0.92, 0.03), (0, 0.47, 0.03), trim)
    d.box((0.03, 0.14, 0.03), (0.04, 0.82, 0.1), "chrome")
    g.notes["door"] = (1.15, -0.4, 0.9)
    g.notes["plate"] = (0, 2.5, 0.66)
    g.notes["plate_at"] = (0, 2.168, 0.66)
    g.notes["plate_front_at"] = (0, -2.262, 0.36)
    g.notes["plate_size"] = (0.4, 0.14, 0)
    g.notes["window"] = (-1.15, -0.3, 1.1)
    g.notes["rear"] = (-1.15, 0.7, 1.0)
    g.notes["engine"] = (0, -2.4, 0.8)
    g.notes["seat"] = (0, 0.72, 0.6)
    g.notes["glass_side"] = (-0.78, -0.2, 1.1)


@asset(CAT)
def SedanCream(g):
    _sedan(g, "wall_cream", "plastic_red")


@asset(CAT)
def SedanBlue(g):
    _sedan(g, "paint_blue", "chrome")
