"""JATOT R6 - forecourt props (docs/redesign/ART_DIRECTION.md, phase R6).

Built with the HATINGGABI builder (hg_lib) and its texture atlas, read-only. Like R5, every prop is modelled in its
OWN frame (metres, Z up, FRONT faces -Y) and HG_Tools.ForecourtRetrofit places it:
  CanopyFascia : origin = centre of the existing canopy's footprint, at the canopy's BOTTOM face; -Y = road side.
  PumpFace     : origin = centre of the pump's Screen, on its front surface; -Y = toward the lane.
  PriceBoard   : origin = ground, midway between the two posts.
  IslandRing   : origin = ground at the island centre; Y = along the island (world Z).
  OilStains    : same frame as IslandRing.

Sizes come from the Roblox parts (Config.STUDS_PER_M = 3.3):
  Canopy mesh 59.86 x 4.06 x 40.06 studs = 18.14 x 1.23 x 12.14 m.
  Pump Screen 2.6 x 1.35 studs = 0.788 x 0.409 m. Island 7 x 17 studs with rounded ends (radius 3.5 studs).
"""
import math
import random

from hg_lib import asset

CAT = "Forecourt"


# ------------------------------------------------------------------ helpers
def _rr_path(hx, hy, r, n=6):
    """Counter-clockwise rounded rectangle (seen from +Z): list of (point, outward normal)."""
    out = []
    corners = ((hx - r, -hy + r, -90), (hx - r, hy - r, 0), (-hx + r, hy - r, 90), (-hx + r, -hy + r, 180))
    for cx, cy, a0 in corners:
        for k in range(n + 1):
            a = math.radians(a0 + 90 * k / n)
            nx, ny = math.cos(a), math.sin(a)
            out.append(((cx + nx * r, cy + ny * r), (nx, ny)))
    return out


def _stadium(half_len, r, n=10):
    """Counter-clockwise stadium (straight sides along Y), as (point, outward normal) with the arc centres at
    (0, +-half_len); `r` is the base radius, offsets are applied along the normals."""
    out = []
    for cy, a0 in ((half_len, 0), (-half_len, 180)):
        for k in range(n + 1):
            a = math.radians(a0 + 180 * k / n)
            nx, ny = math.cos(a), math.sin(a)
            out.append(((nx * r, cy + ny * r), (nx, ny)))
    return out


def _off(pn, d):
    (x, y), (nx, ny) = pn
    return (x + nx * d, y + ny * d)


def _band(b, path, d_in, d_out, z0, z1, mat, caps=(True, True), inner=True):
    """A closed vertical band along `path`: outer wall at offset d_out, inner wall at d_in, top/bottom caps."""
    n = len(path)
    for i in range(n):
        j = (i + 1) % n
        oi, oj = _off(path[i], d_out), _off(path[j], d_out)
        ii, ij = _off(path[i], d_in), _off(path[j], d_in)
        b.quad([(oi[0], oi[1], z0), (oj[0], oj[1], z0), (oj[0], oj[1], z1), (oi[0], oi[1], z1)], mat, double=False)
        if inner:
            b.quad([(ii[0], ii[1], z1), (ij[0], ij[1], z1), (ij[0], ij[1], z0), (ii[0], ii[1], z0)], mat, double=False)
        if caps[1]:
            b.quad([(ii[0], ii[1], z1), (oi[0], oi[1], z1), (oj[0], oj[1], z1), (ij[0], ij[1], z1)], mat, double=False)
        if caps[0]:
            b.quad([(ij[0], ij[1], z0), (oj[0], oj[1], z0), (oi[0], oi[1], z0), (ii[0], ii[1], z0)], mat, double=False)


def _flat_ring(b, path, d_in, d_out, z, mat, skip=()):
    """A flat painted ring (normal +Z) between two offsets of `path`; segment indices in `skip` are left out
    (worn-off paint)."""
    n = len(path)
    for i in range(n):
        if i in skip:
            continue
        j = (i + 1) % n
        oi, oj = _off(path[i], d_out), _off(path[j], d_out)
        ii, ij = _off(path[i], d_in), _off(path[j], d_in)
        b.quad([(ii[0], ii[1], z), (oi[0], oi[1], z), (oj[0], oj[1], z), (ij[0], ij[1], z)], mat, double=False)


# ------------------------------------------------------------------ canopy fascia
CANOPY_HX, CANOPY_HY, CANOPY_H = 9.07, 6.094, 1.23
FASCIA_R = 0.9
FASCIA_E = 0.27  # straight sides stand this far out so the rounded corners clear the canopy's square corners
FASCIA_T = 0.10


def _sunburst(b, y, sign, cx, cz, radius, rays=13):
    """A half sunburst on a vertical face at depth y. sign=-1 faces -Y (front), +1 faces +Y (back).
    On the back X is mirrored, which also flips the winding, so one vertex order serves both faces and the rays
    read the same from outside."""
    mx = -sign  # +1 on the front, -1 on the back

    def fan(r, n, yy, mat_of):
        for k in range(n):
            a0 = math.pi * k / n
            a1 = math.pi * (k + 1) / n
            p0 = (cx + math.cos(a0) * r * mx, yy, cz + math.sin(a0) * r)
            p1 = (cx + math.cos(a1) * r * mx, yy, cz + math.sin(a1) * r)
            b.quad([(cx, yy, cz), p0, p1], mat_of(k), double=False)

    fan(radius, rays, y, lambda k: "paint_yellow_dirty" if k % 2 == 0 else "paint_orange")
    # the sun's centre: an oxide half disc, slightly proud of the rays
    fan(radius * 0.34, 10, y + 0.004 * sign, lambda k: "paint_red")


@asset(CAT)
def CanopyFascia(g):
    """A rounded box fascia (like the 1970s-80s Philippine stations) that wraps the existing canopy's edge:
    an oxide-red bottom band, a cream face, a mustard lip, and a half sunburst in the middle of the front and back.
    The soffit and the top cap reach 0.5 m inside the canopy edge to hide the gap at the straight sides."""
    b = g.part()
    path = _rr_path(CANOPY_HX + FASCIA_E, CANOPY_HY + FASCIA_E, FASCIA_R, n=6)
    z_bot, z_top = -0.12, CANOPY_H + FASCIA_E
    z_band, z_lip = 0.18, z_top - 0.22
    t = FASCIA_T
    _band(b, path, -0.5, t, z_bot, z_band, "paint_red", caps=(True, False), inner=False)
    _band(b, path, 0.0, t, z_band, z_lip, "wall_cream", caps=(False, False), inner=False)
    _band(b, path, -0.5, t + 0.05, z_lip, z_top, "paint_yellow_dirty", caps=(True, True), inner=False)
    # inner wall: one plain dark skin from the soffit to the top (only seen from far below or from the roof)
    _band(b, path, -0.5, -0.5 + 0.001, z_bot, z_top, "metal_dark", caps=(False, False), inner=True)
    # rain gutter lip under the mustard band: a thin dark strip that throws a line of shadow
    _band(b, path, t, t + 0.03, z_lip - 0.04, z_lip, "paint_black", caps=(True, False), inner=False)

    yf = -(CANOPY_HY + FASCIA_E + t) - 0.004
    yb = (CANOPY_HY + FASCIA_E + t) + 0.004
    _sunburst(b, yf, -1, 0.0, z_band, 1.0)
    _sunburst(b, yb, +1, 0.0, z_band, 1.0)
    # sign panels (text in Roblox): front left/right of the sun, back, and both short sides
    g.notes["front_l"] = (-4.9, yf - 0.006, (z_band + z_lip) / 2)
    g.notes["front_r"] = (4.9, yf - 0.006, (z_band + z_lip) / 2)
    g.notes["back"] = (0.0, yb + 0.006, (z_band + z_lip) / 2)
    g.notes["side_e"] = (CANOPY_HX + FASCIA_E + t + 0.006, 0, (z_band + z_lip) / 2)
    g.notes["side_w"] = (-(CANOPY_HX + FASCIA_E + t + 0.006), 0, (z_band + z_lip) / 2)
    g.notes["panel_size"] = (6.4, (z_lip - z_band) * 0.82, 0)
    g.notes["side_size"] = (9.0, (z_lip - z_band) * 0.82, 0)


# ------------------------------------------------------------------ pump face
SCREEN_W, SCREEN_H = 0.788, 0.409


@asset(CAT)
def PumpFace(g):
    """The two-window face of an old mechanical pump, framed over the existing Screen: a chrome bezel with a top
    window (pump number, state and order) and two lower windows (pesos and litres) behind amber glass, a small
    visor and four screws. The text stays in the Screen's SurfaceGui (PumpStation drives it)."""
    b = g.part()
    w, h = SCREEN_W, SCREEN_H
    bar, d = 0.028, 0.03
    hw, hh = w / 2, h / 2
    ys = -d / 2
    # outer frame
    b.box((w + 2 * bar, d, bar), (0, ys, hh + bar / 2), "chrome")
    b.box((w + 2 * bar, d, bar), (0, ys, -hh - bar / 2), "chrome")
    b.box((bar, d, h), (-hw - bar / 2, ys, 0), "chrome")
    b.box((bar, d, h), (hw + bar / 2, ys, 0), "chrome")
    # the middle rail between the top window and the two counters, and the post between the counters
    z_mid = -0.005
    b.box((w, d, 0.03), (0, ys, z_mid), "chrome")
    b.box((0.024, d, hh - 0.01), (0, ys, (z_mid - 0.015 - hh) / 2), "chrome")
    # back plate behind the frame edge (soot), so the frame reads as a raised bezel
    b.box((w + 2 * bar + 0.05, 0.012, h + 2 * bar + 0.05), (0, 0.008, 0), "metal_dark")
    # visor
    b.box((w + 2 * bar + 0.06, 0.09, 0.016), (0, -0.045, hh + bar + 0.012), "metal_dark", rot=(-8, 0, 0))
    # screws
    for sx in (-hw - bar - 0.012, hw + bar + 0.012):
        for sz in (-hh - bar - 0.012, hh + bar + 0.012):
            b.cyl(0.008, 0.008, (sx, -0.004, sz), "chrome", rot=(90, 0, 0), seg=6)
    # the window layout is mirrored in ForecourtRetrofit's Screen layout (top window above z_mid, two counters below)


# ------------------------------------------------------------------ price board
@asset(CAT)
def PriceBoard(g):
    """A flip-number price board on two mustard posts (like ref 8): a dirty white board with a mustard frame, an
    oxide header, three rows with a coloured grade name and a black tile slot, and a small GI cap on top.
    The grade names and the number tiles are SurfaceGui in Roblox (the prices come from FuelTypes)."""
    b = g.part()
    rnd = random.Random(8)
    post, px = 0.11, 0.78
    for x in (-px, px):
        b.box((post, post, 4.25), (x, 0.04, 0), "paint_yellow_dirty", base=True)
        b.box((0.26, 0.26, 0.12), (x, 0.04, 0), "concrete_dark", base=True)  # footing
    bw, bh, bz0, bt = 1.72, 1.9, 2.05, 0.05
    b.box((bw, bt, bh), (0, 0, bz0), "paint_white_dirty", base=True)
    fr = 0.055
    yfr = -bt / 2 - 0.012
    b.box((bw + 2 * fr, 0.024, fr), (0, yfr, bz0 - fr), "paint_yellow_dirty", base=True)
    b.box((bw + 2 * fr, 0.024, fr), (0, yfr, bz0 + bh), "paint_yellow_dirty", base=True)
    for x in (-bw / 2 - fr / 2, bw / 2 + fr / 2):
        b.box((fr, 0.024, bh), (x, yfr, bz0), "paint_yellow_dirty", base=True)
    # header
    yh = -bt / 2 - 0.008
    hz0, hz1 = bz0 + bh - 0.42, bz0 + bh - 0.04
    b.box((bw - 0.08, 0.012, hz1 - hz0), (0, yh, hz0), "paint_red", base=True)
    g.notes["head"] = (0, yh - 0.008, (hz0 + hz1) / 2)
    g.notes["head_size"] = (bw - 0.12, (hz1 - hz0) - 0.04, 0)
    # rows
    row_h, gap = 0.36, 0.07
    names = ("plastic_green", "plastic_red", "plastic_white")
    z = hz0 - gap
    for i in range(3):
        zc = z - row_h / 2
        b.box((0.6, 0.012, row_h), (-bw / 2 + 0.04 + 0.3, yh, zc - row_h / 2), names[i], base=True)
        b.box((0.92, 0.03, row_h + 0.02), (bw / 2 - 0.04 - 0.46, yh - 0.01, zc - row_h / 2 - 0.01), "paint_black", base=True)
        g.notes["name%d" % (i + 1)] = (-bw / 2 + 0.04 + 0.3, yh - 0.008, zc)
        g.notes["tiles%d" % (i + 1)] = (bw / 2 - 0.04 - 0.46, yh - 0.027, zc)
        z -= row_h + gap
    g.notes["name_size"] = (0.56, row_h - 0.04, 0)
    g.notes["tiles_size"] = (0.88, row_h - 0.03, 0)
    g.notes["foot"] = (0, yh - 0.008, bz0 + 0.07)
    g.notes["foot_size"] = (bw - 0.12, 0.1, 0)
    # GI cap: a little pitched rusty roof over the board
    cap_w = bw + 0.3
    b.prism([(-0.2, 0.0), (0.2, 0.0), (0.0, 0.12)], cap_w, (0, 0, bz0 + bh + fr + 0.01), "corrugated_rust", rot=(0, 0, 90))
    # bolts and a rust streak under each bolt
    for x in (-px, px):
        for zb in (bz0 + 0.3, bz0 + bh - 0.3):
            b.cyl(0.015, 0.02, (x, -post / 2 - 0.004, zb), "metal_dark", rot=(90, 0, 0), seg=6)
            b.quad([(x - 0.01, -post / 2 - 0.0015 + 0.04, zb - 0.02), (x + 0.01, -post / 2 - 0.0015 + 0.04, zb - 0.02),
                    (x + 0.006, -post / 2 - 0.0015 + 0.04, zb - 0.02 - rnd.uniform(0.1, 0.25)),
                    (x - 0.006, -post / 2 - 0.0015 + 0.04, zb - 0.02 - rnd.uniform(0.1, 0.25))], "rust")


# ------------------------------------------------------------------ painted island circle
ISLAND_HALF_LEN = 5.0 / 3.3 * 1.0  # straight part of the island: 10 studs long
ISLAND_R = 3.5 / 3.3


@asset(CAT)
def IslandRing(g):
    """The painted ring around the pump island (ref 5): a mustard band with an oxide pinstripe outside it,
    worn away in a few places where bikes turn."""
    b = g.part()
    path = _stadium(ISLAND_HALF_LEN, ISLAND_R, n=12)
    worn = {3, 4, 17, 18, 19}
    _flat_ring(b, path, 0.25, 0.49, 0.004, "paint_yellow_dirty", skip=worn)
    _flat_ring(b, path, 0.53, 0.58, 0.004, "paint_red", skip={4, 5, 18})


# ------------------------------------------------------------------ oil stains
def _blob(b, cx, cy, r, z, rnd, mat="asphalt", n=12, squash=1.0):
    pts = []
    for k in range(n):
        a = 2 * math.pi * k / n
        rr = r * rnd.uniform(0.62, 1.15)
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr * squash, z))
    b.quad(pts, mat, double=False)


@asset(CAT)
def OilStains(g):
    """Old oil and fuel stains on the slab: under each parked bike, drips by the pump bases and a few faint old
    ones. One mesh; the Roblox part is semi-transparent so the concrete shows through."""
    b = g.part()
    rnd = random.Random(42)
    for sx in (-1, 1):
        _blob(b, sx * 2.18, -0.15, 0.32, 0.006, rnd, squash=1.5)
        _blob(b, sx * 2.25, 0.35, 0.14, 0.007, rnd)
        _blob(b, sx * 1.2, 0.05, 0.1, 0.006, rnd)
        _blob(b, sx * 2.9, -1.4, 0.4, 0.005, rnd, mat="concrete_dark", squash=0.7)
        _blob(b, sx * 1.9, 1.6, 0.22, 0.005, rnd, mat="concrete_dark")
