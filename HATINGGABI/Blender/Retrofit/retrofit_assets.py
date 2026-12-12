"""JATOT R4 - store exterior retrofit props (docs/redesign/ART_DIRECTION.md, phase R4).

Built with the HATINGGABI builder (hg_lib) and its texture atlas, read-only.

IMPORTANT: every asset here is modelled in the STORE's own frame, not around its own centre:
origin = the Store asset's origin (ground centre of the 12 x 8 m store), metres, FRONT faces -Y, exactly as in
hg_assets_structures.Store. In Roblox the store's pivot is CFrame.new(-0.8, 0.2, 13.8) (no rotation), so every
retrofit model is placed with one PivotTo(store pivot) and lands in the right spot.

Store reference (from hg_assets_structures.Store): W 12, D 8, wall H 3.2, walls 0.2 thick, floor top z 0.18.
  front wall outer face y = -4.1; door gap x[-4.2, -2.8] z < 2.48; front windows x[-2.4, 5.4] z[1.08, 2.73]
  front pillars: x[-6, -4.2] (beside the door), x[-2.8, -2.4], x[5.4, 6]
  side walls outer face x = +-6.1 (+X side = Roblox west, -X side = Roblox east, which has a 0.6 m skin)
  sidewalk y[-6.6, -4.2] top z 0.15; signboard frame z[3.33, 4.23]; wall lamps x -4.6 / -2.2, z[2.63, 2.88]

g.notes are anchor points (metres, store frame) for the Roblox side: SurfaceGui text faces, lights, sizes.
A "*_size" note is (width, height, 0) in metres, not a position.
"""
import math
import random

from hg_lib import asset

CAT = "Retrofit"
FY = -4.1  # front wall outer face
Z0 = 0.18  # floor top


# ======================================================================================
# GI-SHEET AWNING (replaces the RustyAwning model, same footprint)
# ======================================================================================

@asset(CAT)
def GIAwning(g):
    """Corrugated GI sheets on a steel angle frame, sloping from the wall (z 3.12) to the front (z 2.66).
    Sheets alternate between galvanised grey and rust-streaked. Wooden fascia, half-round gutter, downpipe."""
    b = g.part()
    rnd = random.Random(46)
    x0, x1 = -6.08, 6.25  # east end stops at the Roblox east wall skin (x -6.12)
    yb, zb = FY - 0.02, 3.12  # back edge (at the wall)
    yf, zf = -5.70, 2.66  # front edge
    depth = math.hypot(yb - yf, zb - zf)
    slope = math.degrees(math.atan2(zb - zf, yb - yf))  # down toward the front

    def at(y):  # z of the roof plane at y
        return zf + (zb - zf) * (y - yf) / (yb - yf)

    # sheets: corrugations run down the slope; each sheet 0.96 m wide, 0.06 m side lap
    sheet_w, pitch, amp = 0.96, 0.125, 0.016
    n = int(math.ceil((x1 - x0) / (sheet_w - 0.06)))
    for i in range(n):
        sx0 = x0 + i * (sheet_w - 0.06)
        sx1 = min(sx0 + sheet_w, x1 + 0.02)
        mat = "corrugated_rust" if rnd.random() < 0.55 else "corrugated"
        lift = 0.004 * (i % 2)  # alternate sheets sit on top of their neighbours at the lap
        steps = max(4, int(round((sx1 - sx0) / pitch * 4)))
        pts = []
        for k in range(steps + 1):
            x = sx0 + (sx1 - sx0) * k / steps
            pts.append((x, amp * math.sin(2 * math.pi * (x - sx0) / pitch) + lift))
        sag = rnd.uniform(-0.01, 0.01)  # sheets are never perfectly flat
        for k in range(steps):
            (xa, da), (xc, dc) = pts[k], pts[k + 1]
            b.quad([(xa, yf - 0.04, zf + da + sag), (xc, yf - 0.04, zf + dc + sag),
                    (xc, yb, zb + dc), (xa, yb, zb + da)], mat)
    # frame: wall angle, front angle, rafters and braces
    b.box((x1 - x0, 0.06, 0.06), (0, yb - 0.03, zb - 0.07), "metal_dark", base=True)
    b.box((x1 - x0, 0.05, 0.07), (0, yf + 0.02, zf - 0.08), "metal_dark", base=True)
    for x in (-6.03, -4.4, -2.0, 0.6, 3.1, 6.15):
        b.box((0.05, depth, 0.06), (x, (yb + yf) / 2, (zb + zf) / 2 - 0.06), "metal_dark", rot=(-slope, 0, 0))
        # diagonal brace from the wall up to the rafter
        b.tube([(x, yb, zb - 0.75), (x, yf + 0.55, at(yf + 0.55) - 0.07)], 0.018, "metal_dark", seg=4)
        b.box((0.08, 0.02, 0.1), (x, yb + 0.01, zb - 0.8), "metal_dark", base=True)  # wall plate
    # painted wooden fascia under the front edge (mustard, flaking)
    b.box((x1 - x0 + 0.04, 0.03, 0.16), (0, yf - 0.03, zf - 0.2), "paint_yellow_dirty", base=True)
    # half-round gutter along the front and a downpipe at the west (+X) end
    b.cyl(0.055, x1 - x0 + 0.1, (0, yf - 0.1, zf - 0.03), "metal_gray", rot=(0, 90, 0), seg=6, base=False)
    b.tube([(6.2, yf - 0.1, zf - 0.03), (6.32, yf - 0.1, zf - 0.2), (6.32, yf - 0.1, 0.25),
            (6.32, yf - 0.28, 0.08)], 0.035, "metal_gray", seg=5)
    b.box((0.08, 0.03, 0.06), (6.32, yf - 0.06, 1.4), "metal_dark", base=True)  # downpipe clip
    g.notes["front_edge"] = (0, yf, zf)
    g.notes["gutter_west"] = (6.32, yf - 0.28, 0.08)


# ======================================================================================
# SARI-SARI WINDOW (on the pillar beside the door, Roblox east of the door)
# ======================================================================================

@asset(CAT)
def SariSariWindow(g):
    """A red-framed tindahan window set onto the wall: chicken wire over shelves of sachets and jars,
    a small payment gap ("bintana") at the ledge, and a wooden counter ledge outside."""
    b = g.part()
    rnd = random.Random(7)
    cx, wx, z_lo, z_hi = -5.1, 1.3, Z0 + 0.86, Z0 + 1.98
    y_back, y_front = FY - 0.01, FY - 0.17
    xl, xr = cx - wx / 2, cx + wx / 2
    labels = ["label_a", "label_b", "label_c", "label_d", "label_e", "label_f"]
    # dark interior box (fakes depth: the shelves sit inside it)
    b.box((wx, 0.02, z_hi - z_lo), (cx, y_back - 0.01, z_lo), "wood_dark", base=True)
    b.box((wx, 0.16, 0.02), (cx, (y_back + y_front) / 2, z_hi - 0.02), "wood_dark", base=True)
    for x in (xl, xr):
        b.box((0.02, 0.16, z_hi - z_lo), (x, (y_back + y_front) / 2, z_lo), "wood_dark", base=True)
    # shelves with products and jars
    for z in (z_lo + 0.36, z_lo + 0.72):
        b.box((wx - 0.04, 0.12, 0.02), (cx, y_back - 0.07, z), "wood_old", base=True)
        x = xl + 0.06
        while x < xr - 0.08:
            w = rnd.uniform(0.06, 0.11)
            h = rnd.uniform(0.08, 0.22)
            b.box((w, 0.07, h), (x + w / 2, y_back - 0.06, z + 0.02), rnd.choice(labels), base=True)
            x += w + 0.015
    for i in range(4):  # gallon candy jars on the bottom shelf
        jx = xl + 0.16 + i * 0.32
        b.cyl(0.065, 0.17, (jx, y_back - 0.08, z_lo + 0.02), "bottle_clear", seg=7)
        b.cyl(0.05, 0.05, (jx, y_back - 0.08, z_lo + 0.19), rnd.choice(["plastic_red", "plastic_blue", "plastic_green"]), seg=7)
        b.sph(0.045, (jx, y_back - 0.08, z_lo + 0.09), rnd.choice(labels), scale=(1, 1, 0.8), sub=1)
    # hanging sachet strips behind the wire
    for i in range(7):
        x = xl + 0.12 + i * 0.18
        b.box((0.09, 0.005, 0.32), (x, y_front + 0.05, z_hi - 0.36), rnd.choice(labels), base=True)
    # red painted frame
    b.box((wx + 0.16, 0.08, 0.08), (cx, y_front + 0.02, z_hi), "paint_red", base=True)
    b.box((wx + 0.16, 0.08, 0.08), (cx, y_front + 0.02, z_lo - 0.08), "paint_red", base=True)
    for x in (xl - 0.04, xr + 0.04):
        b.box((0.08, 0.08, z_hi - z_lo + 0.16), (x, y_front + 0.02, z_lo - 0.08), "paint_red", base=True)
    # chicken wire: a fine grid, with the payment gap left open at the bottom middle
    gap_x0, gap_x1, gap_z = cx - 0.17, cx + 0.17, z_lo + 0.17
    step = 0.085
    x = xl + step
    while x < xr - 0.02:
        z_from = gap_z if gap_x0 < x < gap_x1 else z_lo
        b.box((0.008, 0.008, z_hi - z_from), (x, y_front, z_from), "metal_gray", base=True)
        x += step
    z = z_lo + step
    while z < z_hi - 0.02:
        if z < gap_z:
            for a0, a1 in ((xl, gap_x0), (gap_x1, xr)):
                b.box((a1 - a0, 0.008, 0.008), ((a0 + a1) / 2, y_front, z), "metal_gray")
        else:
            b.box((wx, 0.008, 0.008), (cx, y_front, z), "metal_gray")
        z += step
    b.box((0.36, 0.03, 0.03), (cx, y_front - 0.01, gap_z), "paint_red", base=True)  # gap lintel
    # counter ledge outside, on two brackets
    b.box((wx + 0.24, 0.28, 0.04), (cx, y_front - 0.12, z_lo - 0.12), "wood_dark", base=True)
    for x in (xl + 0.1, xr - 0.1):
        b.tube([(x, FY - 0.01, z_lo - 0.42), (x, y_front - 0.2, z_lo - 0.13)], 0.015, "metal_dark", seg=4)
    # little sign board above (text in Roblox)
    b.box((1.22, 0.03, 0.24), (cx, FY - 0.03, z_hi + 0.14), "wood_old", base=True)
    g.notes["sign_face"] = (cx, FY - 0.05, z_hi + 0.26)
    g.notes["sign_size"] = (1.12, 0.2, 0)
    g.notes["window_light"] = (cx, y_back - 0.1, z_hi - 0.12)


# ======================================================================================
# HAND-PAINTED SIGNBOARDS (blank boards; the lettering is SurfaceGui text placed at the notes)
# ======================================================================================

@asset(CAT)
def SignKolaTropa(g):
    """A big hand-painted plank board for an invented soft drink, on the west wall near the front."""
    b = g.part()
    x = 6.1  # west wall outer face (+X)
    yc, zc, w, h = -2.45, Z0 + 1.88, 2.3, 0.95
    for i in range(4):  # four planks, slightly uneven
        zz = zc - h / 2 + i * h / 4
        b.box((0.03, w, h / 4 - 0.01), (x + 0.05, yc + (i % 2) * 0.01, zz), "wood_old", base=True)
    for yy in (yc - w / 2 + 0.06, yc + w / 2 - 0.06):  # battens behind
        b.box((0.03, 0.06, h + 0.1), (x + 0.02, yy, zc - h / 2 - 0.05), "wood_dark", base=True)
    g.notes["face"] = (x + 0.075, yc, zc)
    g.notes["face_size"] = (w - 0.06, h - 0.04, 0)


@asset(CAT)
def SignNoSmoking(g):
    """A painted steel plate hanging from the awning gutter on two short chains."""
    b = g.part()
    xc, yc, zc, w, h = 3.4, -5.72, 2.2, 1.05, 0.34
    b.box((w, 0.015, h), (xc, yc, zc - h / 2), "metal_gray", base=True)
    b.box((w + 0.03, 0.02, 0.02), (xc, yc, zc + h / 2 - 0.01), "rust", base=True)  # rolled top edge
    for x in (xc - w / 2 + 0.08, xc + w / 2 - 0.08):
        for k in range(4):  # chain links
            b.box((0.012, 0.03 if k % 2 else 0.006, 0.05), (x, yc, zc + h / 2 + k * 0.045), "metal_dark", base=True)
    g.notes["face"] = (xc, yc - 0.01, zc)
    g.notes["face_size"] = (w - 0.06, h - 0.04, 0)


@asset(CAT)
def SignLoad(g):
    """A narrow vertical painted plank on the pillar between the door and the windows."""
    b = g.part()
    xc, zc, w, h = -2.6, Z0 + 1.62, 0.36, 1.2
    b.box((w, 0.03, h), (xc, FY - 0.035, zc - h / 2), "paint_white_dirty", base=True)
    b.box((w + 0.04, 0.02, 0.03), (xc, FY - 0.04, zc + h / 2), "wood_dark", base=True)
    b.box((w + 0.04, 0.02, 0.03), (xc, FY - 0.04, zc - h / 2 - 0.03), "wood_dark", base=True)
    g.notes["face"] = (xc, FY - 0.055, zc)
    g.notes["face_size"] = (w - 0.03, h - 0.04, 0)


@asset(CAT)
def TarpFrame(g):
    """Wooden battens, nails and rope ties for a tarpaulin ad on the east wall skin (the tarp itself is a
    Roblox part with the printed design as SurfaceGui, so it can change later for the horror beats)."""
    b = g.part()
    x = -6.74  # east skin outer face (-X)
    yc, zc, w, h = -2.3, Z0 + 1.98, 2.5, 1.25
    for zz in (zc + h / 2, zc - h / 2):
        b.box((0.03, w + 0.1, 0.05), (x - 0.03, yc, zz - 0.025), "wood_old", base=True)
        for yy in (yc - w / 2 + 0.05, yc, yc + w / 2 - 0.05):
            b.cyl(0.012, 0.04, (x - 0.05, yy, zz), "metal_dark", rot=(0, 90, 0), seg=4, base=False)
    # rope ties at the corners, hanging loose
    for yy in (yc - w / 2 - 0.08, yc + w / 2 + 0.08):
        b.tube([(x - 0.04, yy, zc + h / 2), (x - 0.05, yy + (0.04 if yy > yc else -0.04), zc + h / 2 - 0.1),
                (x - 0.045, yy + (0.02 if yy > yc else -0.02), zc + h / 2 - 0.3)], 0.008, "cloth_white", seg=3)
    g.notes["face"] = (x - 0.045, yc, zc)
    g.notes["face_size"] = (w, h - 0.05, 0)


# ======================================================================================
# BUNTING, STOOLS, COOLER, GUTTER
# ======================================================================================

def _bunting(b, a, c, sag, flag_mats, spacing=0.3, rnd=None):
    ax, ay, az = a
    cx, cy, cz = c
    n = max(2, int(math.hypot(cx - ax, cy - ay) / spacing))
    pts = []
    for i in range(n + 1):
        t = i / n
        pts.append((ax + (cx - ax) * t, ay + (cy - ay) * t, az + (cz - az) * t - sag * 4 * t * (1 - t)))
    b.tube(pts, 0.006, "cloth_white", seg=3)
    dx, dy = (cx - ax) / n, (cy - ay) / n
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    for i in range(n):
        px, py, pz = pts[i]
        qx, qy, qz = pts[i + 1]
        mx, my = (px + qx) / 2, (py + qy) / 2
        w = 0.1
        top_l = (mx - ux * w, my - uy * w, (pz + qz) / 2)
        top_r = (mx + ux * w, my + uy * w, (pz + qz) / 2)
        sway = (rnd.uniform(-0.03, 0.03) if rnd else 0)
        tip = (mx + uy * sway, my - ux * sway, (pz + qz) / 2 - 0.22)
        b.quad([top_l, top_r, tip], flag_mats[i % len(flag_mats)])


@asset(CAT)
def Bunting(g):
    """Triangular plastic flags strung along the awning, three sagging spans, plus a second higher strand."""
    b = g.part()
    rnd = random.Random(12)
    flags = ["paint_red", "sign_yellow", "sign_blue", "plastic_white", "plastic_green", "paint_orange"]
    yf = -5.74
    posts = [6.15, 3.1, 0.6, -2.0, -4.4, -6.03]
    for i in range(len(posts) - 1):
        _bunting(b, (posts[i], yf, 2.6), (posts[i + 1], yf, 2.6), 0.16, flags, rnd=rnd)
    # second strand from the signboard corners down to the awning ends, crossing in front of the sign
    _bunting(b, (6.1, -4.42, 3.4), (0.0, -5.0, 2.95), 0.12, flags[::-1], rnd=rnd)
    _bunting(b, (0.0, -5.0, 2.95), (-6.1, -4.42, 3.4), 0.12, flags[::-1], rnd=rnd)


def _stool(b, x, y, mat, z=0.15, tilt=0.0):
    b.push((x, y, z), (0, tilt, 0))
    b.cyl(0.17, 0.035, (0, 0, 0.42), mat, seg=10, r2=0.16)
    b.cyl(0.13, 0.02, (0, 0, 0.415), mat, seg=10, cap=False)  # rim underside
    for k in range(4):
        a = math.radians(45 + 90 * k)
        top = (math.cos(a) * 0.1, math.sin(a) * 0.1, 0.42)
        bot = (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.0)
        b.tube([bot, top], (0.022, 0.016), mat, seg=4, cap=True)
    b.pop()


@asset(CAT)
def PlasticStools(g):
    """Three monobloc stools in front of the sari-sari window: two stacked, one out (tambay spot)."""
    b = g.part()
    _stool(b, -5.55, -4.85, "plastic_red")
    _stool(b, -5.55, -4.85, "plastic_red", z=0.15 + 0.07)  # stacked: sits a little higher
    _stool(b, -4.75, -5.25, "plastic_blue")
    g.notes["seat_out"] = (-4.75, -5.25, 0.6)


@asset(CAT)
def IceCooler(g):
    """A big chest cooler on the sidewalk left of the door (Roblox west of the door), lid slightly ajar."""
    b = g.part()
    xc, yc, z = -1.6, -4.5, 0.15
    w, d, h = 0.95, 0.52, 0.5
    b.box((w, d, h), (xc, yc, z), "plastic_blue", base=True)
    b.box((w - 0.08, 0.01, h - 0.16), (xc, yc - d / 2 - 0.004, z + 0.06), "plastic_white", base=True)  # front panel
    b.box((w + 0.02, d + 0.02, 0.07), (xc, yc + 0.01, z + h + 0.015), "plastic_white", rot=(3, 0, 0), base=True)  # lid
    for x in (xc - w / 2 - 0.02, xc + w / 2 + 0.02):  # side handles
        b.box((0.03, 0.18, 0.04), (x, yc, z + h - 0.12), "plastic_black", base=True)
    for x in (xc - 0.35, xc + 0.35):
        b.box((0.08, 0.06, 0.05), (x, yc - d / 2 + 0.03, z - 0.0), "rubber_black", base=True)  # feet
    # a drip puddle under it (dark, flat)
    b.box((0.5, 0.35, 0.004), (xc + 0.15, yc - 0.32, z), "asphalt", base=True)
    g.notes["face"] = (xc, yc - d / 2 - 0.012, z + 0.06 + (h - 0.16) / 2)
    g.notes["face_size"] = (w - 0.12, h - 0.2, 0)


@asset(CAT)
def DrainGutter(g):
    """An open concrete drain along the front edge of the sidewalk, with steel grates where people cross."""
    b = g.part()
    y0 = -6.6
    x0, x1 = -6.5, 6.5
    w = 0.32
    yc = y0 - w / 2
    # channel: two low walls and a dark wet floor
    b.box((x1 - x0, 0.06, 0.1), ((x0 + x1) / 2, y0 - 0.03, 0.0), "concrete_dark", base=True)
    b.box((x1 - x0, 0.06, 0.08), ((x0 + x1) / 2, y0 - w + 0.03, 0.0), "concrete_dark", base=True)
    b.box((x1 - x0, w - 0.12, 0.01), ((x0 + x1) / 2, yc, 0.0), "asphalt", base=True)
    # grates opposite the door and the middle of the windows
    for gx in (-3.5, 1.5):
        b.box((1.0, w - 0.1, 0.02), (gx, yc, 0.07), "metal_dark", base=True)
        for k in range(9):
            b.box((0.02, w - 0.1, 0.012), (gx - 0.4 + k * 0.1, yc, 0.09), "rust", base=True)
