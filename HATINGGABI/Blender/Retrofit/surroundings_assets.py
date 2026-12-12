"""JATOT R7 - surroundings props (docs/redesign/ART_DIRECTION.md, phase R7).

Built with the HATINGGABI builder (hg_lib) and its texture atlas, read-only. Like R5 and R6, every prop is modelled
in its OWN frame (metres, Z up, FRONT faces -Y, origin on the ground) and HG_Tools.SurroundingsRetrofit places it.

  Jeepney       : a parked passenger jeepney, nose at -Y. Invented livery; the route board is SurfaceGui in Roblox.
  Tricycle      : a motorcycle with a covered sidecar (sidecar on the rider's right = -X), nose at -Y.
                  Replaces the rough HATINGGABI tricycle (Workspace.Vehicles.Tricycle), which goes to a backup.
  KeroseneBooth : a small side booth (ref 5): painted hollow block, green roll-up shutter half down, GI roof,
                  a drum with a hand pump, gallon jugs. The GAAS / KEROSENE board is SurfaceGui.
  ServicePole   : a concrete pole with a crossarm, a cluster of kWh meters and a tangle of coiled drop wires.
                  The spans between poles are Beams in Roblox, hung from the notes "arm_l/arm_m/arm_r" and "drop".
  TarpFrame     : two bamboo poles with ropes and a backing sheet for a tarpaulin; the tarp's art is SurfaceGui.
"""
import math
import random

from hg_lib import asset

CAT = "Surroundings"


def _wheel(b, x, y, r, w, hub=0.45, seg=12):
    b.cyl(r, w, (x, y, r), "rubber_black", rot=(0, 90, 0), seg=seg, base=False)
    b.cyl(r * hub, w + 0.02, (x, y, r), "chrome", rot=(0, 90, 0), seg=8, base=False)


# ------------------------------------------------------------------ jeepney
# a prancing horse silhouette (u = along the hood, negative = forward; v = up), for the two chrome hood ornaments
HORSE = [(0.12, 0.0), (0.1, 0.1), (0.0, 0.12), (-0.08, 0.13), (-0.12, 0.22), (-0.16, 0.3), (-0.2, 0.28),
         (-0.15, 0.18), (-0.18, 0.13), (-0.23, 0.1), (-0.15, 0.08), (-0.1, 0.06), (-0.05, 0.03), (0.04, 0.04),
         (0.08, 0.0)]
JL, JW = 6.0, 1.9  # length, width (metres)


@asset(CAT)
def Jeepney(g):
    """A parked passenger jeepney: a long chrome hood with a grille and a pair of chrome horses, a cream body with
    red, mustard and blue stripes, open side windows on thin pillars, two long benches inside, a rear step and
    grab bar, a roof with a front visor and a route board. About 2k triangles."""
    b = g.part()
    hw = JW / 2
    yf, yr = -JL / 2, JL / 2
    # chassis and wheels
    b.box((JW - 0.3, JL - 0.4, 0.18), (0, 0.1, 0.42), "metal_dark", base=True)
    for y in (yf + 0.95, yr - 1.1):
        for x in (-hw + 0.12, hw - 0.12):
            _wheel(b, x, y, 0.38, 0.24)
    # fenders over the front wheels and wheel arches at the back
    for x in (-hw + 0.12, hw - 0.12):
        b.box((0.3, 0.95, 0.06), (x, yf + 0.95, 0.84), "chrome", rot=(0, 0, 0))
        b.box((0.28, 0.1, 0.3), (x, yf + 0.5, 0.7), "chrome", rot=(30, 0, 0))
        b.box((0.28, 0.9, 0.08), (x, yr - 1.1, 0.86), "metal_dark")
        b.box((0.26, 0.05, 0.3), (x, yr - 0.55, 0.55), "rubber_black")  # mud flap
    # hood: long chrome box with a ridge, grille and bumper
    hy0, hy1 = yf + 0.15, yf + 1.75
    b.box((1.4, hy1 - hy0, 0.5), (0, (hy0 + hy1) / 2, 0.82), "chrome", base=True)
    b.box((0.12, hy1 - hy0, 0.06), (0, (hy0 + hy1) / 2, 1.32), "chrome", base=True)
    b.box((1.3, 0.05, 0.44), (0, hy0 - 0.02, 0.86), "metal_dark", base=True)
    for k in range(7):
        x = -0.54 + k * 0.18
        b.box((0.05, 0.04, 0.4), (x, hy0 - 0.05, 0.88), "chrome", base=True)
    b.box((JW + 0.1, 0.12, 0.12), (0, yf - 0.02, 0.58), "chrome", base=True)  # bumper
    b.box((0.4, 0.04, 0.13), (0, yf - 0.09, 0.6), "paint_white_dirty", base=True)  # plate
    for x in (-0.55, 0.55):  # headlights (off: the jeep is parked)
        b.cyl(0.12, 0.08, (x, hy0 - 0.06, 1.05), "chrome", rot=(90, 0, 0), seg=10, base=False)
        b.cyl(0.09, 0.09, (x, hy0 - 0.07, 1.05), "glass_dark", rot=(90, 0, 0), seg=10, base=False)
    # the chrome horses on the hood (two stylised prancing shapes) and an antenna with a little flag
    for x in (-0.22, 0.22):
        b.prism(HORSE, 0.035, (x, hy0 + 0.45, 1.32), "chrome", rot=(0, 0, 90))
    b.cyl(0.01, 1.2, (hw - 0.05, hy1 - 0.1, 1.3), "chrome", seg=4)
    b.quad([(hw - 0.05, hy1 - 0.1, 2.35), (hw - 0.05, hy1 + 0.25, 2.3), (hw - 0.05, hy1 - 0.1, 2.15)], "paint_red")
    # cab: front body, dashboard, windshield, steering wheel
    cy0 = hy1
    b.box((JW, 0.08, 0.55), (0, cy0, 0.82), "paint_white_dirty", base=True)
    b.box((JW - 0.2, 0.4, 0.12), (0, cy0 + 0.25, 1.28), "plastic_black", base=True)
    b.box((JW - 0.25, 0.04, 0.55), (0, cy0 + 0.02, 1.42), "GLASS", base=True)
    b.cyl(0.18, 0.03, (hw - 0.55, cy0 + 0.6, 1.45), "plastic_black", rot=(60, 0, 0), seg=10, base=False)
    # side mirrors
    for x in (-hw - 0.15, hw + 0.15):
        b.box((0.03, 0.03, 0.3), (x * 0.95, cy0 + 0.05, 1.35), "chrome", base=True)
        b.box((0.16, 0.03, 0.2), (x, cy0 + 0.05, 1.62), "chrome", base=True)
    # body sides: a cream lower panel with three stripes, pillars and the window openings
    by0, by1 = cy0, yr
    blen = by1 - by0
    bc = (by0 + by1) / 2
    for s in (-1, 1):
        x = s * (hw - 0.02)
        b.box((0.05, blen, 0.78), (x, bc, 0.58), "paint_white_dirty", base=True)
        b.box((0.06, blen, 0.07), (x + s * 0.004, bc, 0.72), "paint_red", base=True)
        b.box((0.06, blen, 0.05), (x + s * 0.006, bc, 0.81), "paint_yellow_dirty", base=True)
        b.box((0.06, blen, 0.06), (x + s * 0.008, bc, 1.18), "plastic_blue", base=True)
        b.box((0.07, blen, 0.04), (x, bc, 1.36), "chrome", base=True)  # window sill
        for k in range(8):  # thin pillars between the open windows
            y = by0 + 0.05 + k * (blen - 0.1) / 7
            b.box((0.05, 0.06, 0.62), (x, y, 1.38), "chrome", base=True)
        # name painted on the side under the windows: a panel the SurfaceGui sits on
    g.notes["side_r"] = (hw + 0.04, bc - 0.3, 1.0)
    g.notes["side_l"] = (-(hw + 0.04), bc - 0.3, 1.0)
    g.notes["side_size"] = (2.6, 0.24, 0)
    # roof: slab with a front visor and a rear overhang, a chrome roof rail
    b.box((JW + 0.04, blen + 0.5, 0.08), (0, bc - 0.05, 2.0), "paint_white_dirty", base=True)
    b.box((JW + 0.06, 0.4, 0.06), (0, by0 - 0.15, 1.96), "paint_red", rot=(-12, 0, 0), base=True)
    for x in (-hw + 0.05, hw - 0.05):
        b.box((0.04, blen + 0.3, 0.04), (x, bc, 2.1), "chrome", base=True)
    # route board on the roof front
    b.box((1.5, 0.06, 0.32), (0, by0 - 0.05, 2.1), "paint_white_dirty", base=True)
    g.notes["route"] = (0, by0 - 0.085, 2.26)
    g.notes["route_size"] = (1.42, 0.27, 0)
    # inside: floor, two long vinyl benches with backrests
    b.box((JW - 0.12, blen - 0.1, 0.04), (0, bc, 0.62), "plastic_black", base=True)
    for s in (-1, 1):
        b.box((0.42, blen - 0.6, 0.1), (s * (hw - 0.3), bc + 0.15, 0.95), "vinyl_seat", base=True)
        b.box((0.42, blen - 0.6, 0.32), (s * (hw - 0.3), bc + 0.15, 0.64), "metal_dark", base=True)
        b.box((0.08, blen - 0.6, 0.32), (s * (hw - 0.1), bc + 0.15, 1.05), "vinyl_seat", base=True)
    # rear: open entrance with a step, a grab bar and tail lights
    b.box((0.9, 0.3, 0.06), (0, yr + 0.12, 0.42), "chrome", base=True)
    b.box((JW, 0.06, 0.3), (0, yr, 0.6), "paint_white_dirty", base=True)
    for x in (-0.48, 0.48):
        b.box((0.05, 0.05, 1.3), (x, yr + 0.02, 0.62), "chrome", base=True)
    b.box((1.0, 0.05, 0.05), (0, yr + 0.02, 1.92), "chrome", base=True)
    for x in (-hw + 0.15, hw - 0.15):
        b.box((0.14, 0.04, 0.1), (x, yr + 0.03, 0.75), "plastic_red", base=True)
    g.notes["tail"] = (0, yr + 0.05, 1.2)


# ------------------------------------------------------------------ tricycle
def _underbone(b):
    """A small underbone motorcycle along Y, front at -Y."""
    _wheel(b, 0, -0.68, 0.29, 0.1, seg=10)
    _wheel(b, 0, 0.62, 0.29, 0.1, seg=10)
    b.box((0.06, 0.55, 0.06), (0.06, -0.56, 0.64), "chrome", rot=(-62, 0, 0))
    b.box((0.06, 0.55, 0.06), (-0.06, -0.56, 0.64), "chrome", rot=(-62, 0, 0))
    b.box((0.2, 0.5, 0.26), (0, -0.25, 0.57), "paint_red", rot=(20, 0, 0))
    b.box((0.24, 0.42, 0.3), (0, 0.2, 0.42), "metal_dark")
    b.box((0.26, 0.68, 0.18), (0, 0.27, 0.73), "paint_red")
    b.box((0.25, 0.62, 0.08), (0, 0.27, 0.86), "vinyl_seat")
    b.tube([(0.09, 0.12, 0.33), (0.12, 0.55, 0.36), (0.12, 0.9, 0.44)], 0.035, "chrome", seg=5)
    b.box((0.72, 0.035, 0.035), (0, -0.64, 1.1), "chrome")
    b.box((0.22, 0.16, 0.16), (0, -0.72, 1.0), "paint_red")
    b.cyl(0.06, 0.03, (0, -0.81, 1.0), "glass_dark", rot=(90, 0, 0), seg=8, base=False)
    b.box((0.18, 0.22, 0.05), (0, 0.76, 0.64), "paint_red")
    b.box((0.09, 0.02, 0.05), (0, 0.87, 0.67), "plastic_red")


@asset(CAT)
def Tricycle(g):
    """A Filipino tricycle: an underbone motorcycle with a covered sidecar on its right (-X). The sidecar has a
    sloped nose with a chrome bumper, a blue body with a cream stripe, a vinyl bench, a roof that also shades the
    driver, a canvas flap at the back and a route plate on the roof front."""
    b = g.part()
    b.push((0.42, 0, 0))
    _underbone(b)
    b.pop()
    # sidecar chassis, wheel and the strut to the bike
    _wheel(b, -1.25, 0.32, 0.27, 0.1, seg=10)
    b.box((1.15, 1.8, 0.08), (-0.82, 0.1, 0.34), "metal_dark", base=True)
    b.box((0.7, 0.06, 0.06), (0.05, 0.3, 0.4), "metal_dark", base=True)
    b.box((0.7, 0.06, 0.06), (0.05, -0.4, 0.4), "metal_dark", base=True)
    # body: outer wall, back wall, nose, sloped nose cover
    b.box((0.06, 1.75, 0.72), (-1.38, 0.1, 0.42), "paint_blue", base=True)
    b.box((1.04, 0.06, 0.72), (-0.86, 0.97, 0.42), "paint_blue", base=True)
    b.box((1.04, 0.5, 0.58), (-0.86, -0.56, 0.42), "paint_blue", base=True)
    b.box((0.98, 0.42, 0.06), (-0.86, -0.86, 0.86), "paint_blue", rot=(-38, 0, 0))
    b.box((0.06, 0.6, 0.5), (-0.33, -0.56, 0.42), "paint_blue", base=True)  # inner nose wall
    b.box((1.08, 0.06, 0.08), (-0.86, -0.85, 0.5), "chrome", base=True)  # bumper
    b.box((0.06, 1.5, 0.1), (-1.415, 0.1, 0.8), "paint_white_dirty", base=True)  # stripe
    b.box((0.06, 1.5, 0.04), (-1.42, 0.1, 0.94), "chrome", base=True)
    for y in (-0.62, 0.62):  # small lights on the sidecar nose and back
        b.box((0.12, 0.03, 0.06), (-1.2, y * 1.42, 0.74), "plastic_red" if y > 0 else "glass_dark", base=True)
    # bench and back rest
    b.box((0.9, 0.62, 0.1), (-0.86, 0.5, 0.56), "vinyl_seat", base=True)
    b.box((0.9, 0.1, 0.46), (-0.86, 0.88, 0.66), "vinyl_seat", base=True)
    # roof posts and the roof over the sidecar and the driver
    for x, y in ((-1.37, -0.82), (-1.37, 0.94), (-0.36, 0.94), (-0.36, -0.82)):
        b.cyl(0.022, 1.25, (x, y, 0.76), "chrome", seg=5)
    b.box((1.95, 2.05, 0.06), (-0.5, 0.06, 2.01), "paint_blue", base=True)
    b.box((1.95, 0.05, 0.18), (-0.5, -0.97, 1.88), "paint_white_dirty", base=True)
    b.box((0.05, 2.05, 0.18), (-1.475, 0.06, 1.88), "paint_white_dirty", base=True)
    b.box((0.04, 0.9, 0.62), (-1.39, 0.45, 1.36), "cloth_black", base=True)  # canvas flap
    b.box((1.25, 0.04, 0.24), (-0.5, -1.0, 2.07), "sign_yellow", base=True)  # route plate
    g.notes["route"] = (-0.5, -1.025, 2.19)
    g.notes["route_size"] = (1.18, 0.2, 0)
    b.box((0.3, 0.02, 0.15), (0.42, 0.97, 0.5), "paint_white_dirty", base=True)  # number plate


# ------------------------------------------------------------------ kerosene booth
BW, BD, BH = 2.4, 1.8, 2.35


@asset(CAT)
def KeroseneBooth(g):
    """A small kerosene side booth (like ref 5): hollow block walls painted green below and cream above, a
    wooden counter in a front opening with a green roll-up shutter half down, a rust GI shed roof, a sign board
    over the opening, a blue drum with a hand pump and two jugs beside it, gallon jugs on the counter and a
    fluorescent tube under the roof."""
    b = g.part()
    hw, hd = BW / 2, BD / 2
    b.box((BW + 0.3, BD + 0.3, 0.12), (0, 0, 0), "concrete_dark", base=True)
    zb, zc = 0.12, 1.0
    # back and side walls: hollow block band, cream above
    b.box((BW, 0.16, zc - zb), (0, hd - 0.08, zb), "wall_green", base=True)
    b.box((BW, 0.16, BH - zc), (0, hd - 0.08, zc), "wall_cream", base=True)
    for s in (-1, 1):
        b.box((0.16, BD, zc - zb), (s * (hw - 0.08), 0, zb), "wall_green", base=True)
        b.box((0.16, BD, BH - zc), (s * (hw - 0.08), 0, zc), "wall_cream", base=True)
    # front: lower wall under the counter, piers each side, a lintel with the sign
    b.box((BW, 0.16, zc - zb), (0, -hd + 0.08, zb), "wall_green", base=True)
    for s in (-1, 1):
        b.box((0.3, 0.16, BH - zc), (s * (hw - 0.15), -hd + 0.08, zc), "wall_cream", base=True)
    b.box((BW, 0.18, 0.35), (0, -hd + 0.08, BH - 0.35), "wall_cream", base=True)
    b.box((BW - 0.2, 0.04, 0.3), (0, -hd - 0.03, BH - 0.33), "paint_white_dirty", base=True)
    g.notes["sign"] = (0, -hd - 0.055, BH - 0.18)
    g.notes["sign_size"] = (BW - 0.3, 0.26, 0)
    # a mustard pinstripe between green and cream on the front
    b.box((BW, 0.02, 0.04), (0, -hd - 0.005, zc - 0.02), "paint_yellow_dirty", base=True)
    # counter ledge
    b.box((BW - 0.5, 0.42, 0.06), (0, -hd + 0.06, zc), "wood_old", base=True)
    # roll-up shutter, half down: slats in two greens, the roll housing on top
    sw = BW - 0.6
    top, low = BH - 0.36, 1.55
    n = 7
    for k in range(n):
        z = top - (k + 1) * (top - low) / n
        b.box((sw, 0.03, (top - low) / n - 0.006), (0, -hd + 0.02, z), "plastic_green" if k % 2 == 0 else "sign_green", base=True)
    b.box((sw, 0.05, 0.06), (0, -hd + 0.01, low - 0.03), "metal_dark", base=True)  # bottom bar
    b.cyl(0.1, sw, (0, -hd + 0.12, top - 0.02), "metal_dark", rot=(0, 90, 0), seg=8, base=False)
    # GI shed roof sloping to the back, with an overhang at the front
    b.box((BW + 0.5, BD + 0.9, 0.04), (0, -0.2, BH + 0.12), "corrugated_rust", rot=(-8, 0, 0), base=True)
    b.box((BW + 0.5, 0.06, 0.1), (0, -hd - 0.62, BH + 0.16), "rust", base=True)
    # fluorescent tube under the lintel, inside
    b.box((0.9, 0.05, 0.05), (0, -hd + 0.35, BH - 0.45), "GLOW_WHITE", base=True)
    g.notes["tube"] = (0, -hd + 0.35, BH - 0.45)
    # inside: a shelf with gallon jugs on the back wall
    b.box((BW - 0.4, 0.3, 0.04), (0, hd - 0.3, 1.45), "wood_old", base=True)
    for k in range(5):
        x = -0.75 + k * 0.37
        b.box((0.2, 0.2, 0.28), (x, hd - 0.3, 1.49), "bottle_clear" if k % 2 == 0 else "plastic_white", base=True)
    # on the counter: two jugs and a funnel
    for x in (-0.5, 0.45):
        b.box((0.18, 0.18, 0.26), (x, -hd - 0.02, zc + 0.06), "plastic_white", base=True)
        b.cyl(0.03, 0.06, (x + 0.05, -hd - 0.02, zc + 0.32), "plastic_red", seg=6)
    b.cyl(0.09, 0.14, (0.0, -hd + 0.0, zc + 0.06), "metal_gray", seg=8, r2=0.02)
    # beside the booth (on its right, +X): a blue drum with a rotary hand pump, and a red drum
    dx = hw + 0.45
    b.cyl(0.3, 0.9, (dx, -0.2, 0.12), "plastic_blue", seg=12)
    b.cyl(0.05, 0.5, (dx, -0.2, 1.02), "metal_dark", seg=6)
    b.box((0.18, 0.12, 0.18), (dx, -0.2, 1.48), "paint_red", base=True)
    b.box((0.04, 0.3, 0.04), (dx + 0.09, -0.32, 1.6), "metal_dark", rot=(20, 0, 0))
    b.tube([(dx - 0.09, -0.2, 1.55), (dx - 0.3, -0.35, 1.3), (dx - 0.32, -0.45, 0.9)], 0.02, "rubber_black", seg=5)
    b.cyl(0.28, 0.85, (dx + 0.15, 0.45, 0.12), "paint_red", seg=12)
    b.cyl(0.3, 0.04, (dx + 0.15, 0.45, 0.97), "rust", seg=12)
    g.notes["drum"] = (dx, -0.2, 1.0)


# ------------------------------------------------------------------ service pole
@asset(CAT)
def ServicePole(g):
    """A concrete service pole, 9 m (the same height as the HATINGGABI poles), with a steel crossarm and
    insulators, a small transformer can, a board of four kWh meters at head height, and a tangle of coiled
    drop wires halfway up. A hand-painted BAWAL UMIHI DITO sign is stencilled on it (SurfaceGui)."""
    b = g.part()
    rnd = random.Random(7)
    b.cyl(0.17, 9.0, (0, 0, 0), "concrete_dark", seg=8, r2=0.11)
    b.box((0.5, 0.5, 0.25), (0, 0, 0), "concrete_dirty", base=True)
    b.box((2.4, 0.12, 0.12), (0, -0.15, 8.3), "metal_dark", base=True)
    for x in (-1.1, 0.0, 1.1):
        b.cyl(0.045, 0.18, (x, -0.15, 8.42), "plastic_white", seg=6)
    g.notes["arm_l"] = (-1.1, -0.15, 8.6)
    g.notes["arm_m"] = (0.0, -0.15, 8.6)
    g.notes["arm_r"] = (1.1, -0.15, 8.6)
    # braces
    for s in (-1, 1):
        b.box((0.05, 0.05, 0.9), (s * 0.35, -0.15, 7.75), "metal_dark", rot=(0, s * -40, 0), base=True)
    # transformer can on the back
    b.cyl(0.28, 0.85, (0, 0.42, 6.6), "metal_gray", seg=10)
    b.box((0.16, 0.36, 0.1), (0, 0.24, 7.1), "metal_dark", base=True)
    for x in (-0.1, 0.1):
        b.cyl(0.035, 0.18, (x, 0.42, 7.45), "plastic_white", seg=6)
    # meter board: four kWh meters with glass domes
    b.box((0.75, 0.05, 0.9), (0, -0.2, 2.0), "wood_old", base=True)
    for i, (x, z) in enumerate(((-0.2, 2.65), (0.2, 2.65), (-0.2, 2.2), (0.2, 2.2))):
        b.box((0.22, 0.12, 0.3), (x, -0.28, z - 0.15), "metal_gray", base=True)
        b.cyl(0.08, 0.06, (x, -0.35, z + 0.01), "bottle_clear", rot=(90, 0, 0), seg=8, base=False)
    # drop wires down the pole from the coils to the meters
    for k, x in enumerate((-0.18, -0.06, 0.06, 0.18)):
        b.tube([(x * 0.6, -0.17, 6.2), (x * 0.8, -0.19, 4.5), (x, -0.25, 2.95)], 0.012, "rubber_black", seg=4)
    # the tangle: wobbly coils of black wire around the pole at 6.0-7.2 m
    for c in range(6):
        zc = 6.0 + c * 0.22 + rnd.uniform(-0.05, 0.05)
        r = 0.32 + rnd.uniform(0, 0.25)
        sag = rnd.uniform(0.08, 0.3)
        a0 = rnd.uniform(0, math.tau)
        cx, cy = rnd.uniform(-0.1, 0.1), rnd.uniform(-0.18, -0.05)
        pts = []
        n = 14
        for k in range(n + 1):
            a = a0 + math.tau * k / n
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r * 0.75, zc - sag * (0.5 + 0.5 * math.sin(a)) + rnd.uniform(-0.03, 0.03)))
        b.tube(pts, 0.013, "rubber_black", seg=4)
    # a few loose ends hanging down
    for k in range(3):
        x0 = rnd.uniform(-0.35, 0.35)
        b.tube([(x0, -0.25, 6.1), (x0 * 1.2, -0.3, 5.5), (x0 * 1.1 + 0.05, -0.28, 5.05)], 0.012, "rubber_black", seg=4)
    g.notes["drop"] = (0.0, -0.2, 6.6)
    # stencilled sign
    g.notes["sign"] = (0.0, -0.185, 1.45)
    g.notes["sign_size"] = (0.34, 0.5, 0)


# ------------------------------------------------------------------ tarp frame
@asset(CAT)
def TarpFrame(g):
    """Two bamboo poles 3.2 m apart, guyed with ropes, with a thin backing sheet between them: the tarpaulin's
    printed face is a SurfaceGui part that HG_Tools.SurroundingsRetrofit puts in front of it."""
    b = g.part()
    for x in (-1.6, 1.6):
        b.cyl(0.055, 3.6, (x, 0, 0), "wood_old", seg=6, r2=0.045)
        for z in (1.0, 2.0, 3.0):  # bamboo nodes
            b.cyl(0.062, 0.05, (x, 0, z), "wood_dark", seg=6)
        b.tube([(x, 0, 3.4), (x * 1.35, 0.6, 1.5), (x * 1.5, 1.0, 0.02)], 0.01, "cloth_white", seg=3)
    b.box((3.0, 0.015, 1.5), (0, 0.02, 1.7), "paper", base=True)
    for x in (-1.5, 1.5):  # ropes tying the sheet's corners to the poles
        px = -1.6 if x < 0 else 1.6
        for z in (1.72, 3.18):
            b.tube([(x, 0.0, z), (px, 0.0, z + 0.04)], 0.012, "cloth_white", seg=3)
    g.notes["tarp"] = (0, -0.01, 2.45)
    g.notes["tarp_size"] = (2.96, 1.46, 0)
