"""JATOT R5 - store interior props (docs/redesign/ART_DIRECTION.md, phase R5).

Built with the HATINGGABI builder (hg_lib) and its texture atlas, read-only.

Unlike the R4 props (modelled in the store's frame), these are modelled in their OWN frame, because they are
repeated or fitted to existing furniture (shelf ends, counter top). RetrofitBuilder places each copy:
  origin = the point the prop hangs from or stands on, FRONT faces -Y, Z up, metres.
  ShelfEnd*  : origin = bottom centre of the panel's back face (the face against the shelf end); it grows toward -Y.
  SachetLine : origin = the middle of the hanging wire; the strips hang down (-Z), the ceiling wires go up (+Z).
  CandyJars  : origin = the counter top, between the two jars.

Sizes come from the Roblox furniture (Config.STUDS_PER_M = 3.3):
  gondola ShelfStocked end 2.31 x 6.27 studs = 0.70 x 1.90 m; WallShelf end 1.34 x 5.94 studs = 0.41 x 1.80 m.
"""
import math
import random

from hg_lib import asset

CAT = "Interior"
LABELS = ["label_a", "label_b", "label_c", "label_d", "label_e", "label_f"]


def _sachet_strip(b, x, y, z_top, n, rnd, w=0.055, h=0.07, gap=0.006, sway=0.0):
    """A vertical strip of joined sachets (like shampoo / 3-in-1 coffee strips), hanging from z_top.
    Each sachet is a double-sided quad with a crimped top band; the strip leans slightly with `sway`."""
    z = z_top
    mat = rnd.choice(LABELS)  # one product per strip
    for i in range(n):
        dx = sway * i * h
        b.quad([(x - w / 2 + dx, y, z), (x + w / 2 + dx, y, z),
                (x + w / 2 + dx + sway * h, y, z - h), (x - w / 2 + dx + sway * h, y, z - h)], mat)
        z -= h + gap
    return z


def _shelf_end(g, width, height, strips, seed):
    """A wood-grid end panel: plywood back board, a solid wood frame, a lattice of thin battens in front,
    a hand-written price card and a hook with sachet strips (like a sari-sari store's shelf end)."""
    b = g.part()
    rnd = random.Random(seed)
    t_board, t_frame, t_bat = 0.012, 0.03, 0.012
    y_board = -t_board / 2
    # plywood back board
    b.box((width, t_board, height - 0.06), (0, y_board, 0.03), "wood_old", base=True)
    # frame: two stiles and three rails (bottom kick, middle, top)
    fw = 0.045
    yf = -t_board - t_frame / 2
    for x in (-width / 2 + fw / 2, width / 2 - fw / 2):
        b.box((fw, t_frame, height), (x, yf, 0), "wood_dark", base=True)
    for z, hh in ((0.0, 0.11), (height * 0.48, fw), (height - fw, fw)):
        b.box((width - 2 * fw, t_frame, hh), (0, yf, z), "wood_dark", base=True)
    # lattice: thin battens in a square grid between the rails, slightly irregular (hand-built)
    yb = -t_board - t_bat / 2 - 0.004
    inner_w = width - 2 * fw
    cols = max(2, int(round(inner_w / 0.13)))
    for k in range(1, cols):
        x = -inner_w / 2 + inner_w * k / cols + rnd.uniform(-0.006, 0.006)
        b.box((0.016, t_bat, height - 0.11 - fw), (x, yb, 0.11), "wood_old", base=True)
    z = 0.11 + 0.13
    while z < height - fw - 0.04:
        b.box((inner_w, t_bat, 0.016), (0, yb - 0.002, z + rnd.uniform(-0.005, 0.005)), "wood_old", base=True)
        z += 0.13
    # chicken wire over the top half (where the small items would be), as in the reference sari-sari shelves
    y_wire = -t_board - t_frame - 0.004
    step = 0.06
    z0, z1 = height * 0.48 + fw, height - fw
    x = -inner_w / 2 + step
    while x < inner_w / 2 - 0.01:
        b.box((0.004, 0.004, z1 - z0), (x, y_wire, z0), "metal_gray", base=True)
        x += step
    z = z0 + step
    while z < z1 - 0.01:
        b.box((inner_w, 0.004, 0.004), (0, y_wire, z), "metal_gray")
        z += step
    # price card (text in Roblox) on the middle rail, and a nail
    b.box((min(0.26, width - 0.12), 0.004, 0.11), (0, yf - t_frame / 2 - 0.003, height * 0.48 - 0.1), "paper", base=True)
    g.notes["card"] = (0, yf - t_frame / 2 - 0.006, height * 0.48 - 0.045)
    g.notes["card_size"] = (min(0.26, width - 0.12) - 0.02, 0.1, 0)
    # hooks with sachet strips, hanging in front of the lower lattice
    for i in range(strips):
        hx = (i - (strips - 1) / 2) * min(0.16, width / (strips + 1))
        hz = height * 0.46
        yh = yb - 0.03
        b.tube([(hx, -t_board - t_frame, hz + 0.03), (hx, yh, hz + 0.03), (hx, yh - 0.005, hz + 0.06)], 0.004, "metal_gray", seg=4)
        _sachet_strip(b, hx, yh - 0.004, hz + 0.02, rnd.randint(5, 7), rnd, sway=rnd.uniform(-0.04, 0.04))


@asset(CAT)
def ShelfEndWide(g):
    """End panel for the two gondola shelves (ShelfStocked), both ends of each."""
    _shelf_end(g, 0.70, 1.90, 3, 21)


@asset(CAT)
def ShelfEndNarrow(g):
    """End panel for the wall shelves (WallShelf), both ends of each."""
    _shelf_end(g, 0.40, 1.80, 1, 22)


@asset(CAT)
def SachetLine(g):
    """A wire strung across the cashier counter, with strips of sachets and a few small chip bags hanging from it,
    held by two wires from the ceiling."""
    b = g.part()
    rnd = random.Random(5)
    L, up = 3.3, 0.34
    sag = 0.035
    # the line itself, sagging a little between the two ceiling wires
    pts = []
    n = 16
    for i in range(n + 1):
        t = i / n
        pts.append((-L / 2 + L * t, 0, -sag * 4 * t * (1 - t)))
    b.tube(pts, 0.004, "metal_gray", seg=3)
    for x in (-L / 2, L / 2):
        b.tube([(x, 0, 0), (x, 0, up)], 0.004, "metal_gray", seg=3)
        b.box((0.05, 0.05, 0.012), (x, 0, up - 0.012), "metal_dark", base=True)  # ceiling plate
    # strips: mostly sachets, every fourth a pair of small chip bags
    count = 13
    for i in range(count):
        t = (i + 0.5) / count
        x = -L / 2 + L * t + rnd.uniform(-0.03, 0.03)
        z = -sag * 4 * t * (1 - t)
        # clothes-peg holding the strip
        b.box((0.012, 0.016, 0.04), (x, 0, z - 0.03), rnd.choice(["plastic_red", "plastic_blue", "plastic_green"]), base=True)
        if i % 4 == 3:
            for k in range(2):
                bw, bh = 0.13, 0.17
                zt = z - 0.03 - k * (bh + 0.01)
                mat = rnd.choice(LABELS)
                b.quad([(x - bw / 2, 0.004, zt), (x + bw / 2, 0.004, zt), (x + bw / 2 - 0.01, 0.004, zt - bh),
                        (x - bw / 2 + 0.01, 0.004, zt - bh)], mat)
        else:
            _sachet_strip(b, x, 0.003, z - 0.03, rnd.randint(6, 9), rnd, w=0.06, h=0.075, sway=rnd.uniform(-0.05, 0.05))
    g.notes["up"] = (0, 0, up)


@asset(CAT)
def CandyJars(g):
    """Two big plastic candy jars (garapon) with red and green lids, full of wrapped sweets and lollipops."""
    b = g.part()
    gl = g.part("Glass")
    rnd = random.Random(9)
    r, h = 0.115, 0.22
    for i, (jx, lid) in enumerate(((-0.12, "plastic_red"), (0.12, "plastic_green"))):
        # the jar: a clear body, a neck and a screw lid
        gl.cyl(r, h, (jx, 0, 0.0), "GLASS", seg=12)
        gl.cyl(r * 0.78, 0.03, (jx, 0, h), "GLASS", seg=12, r2=r * 0.72)
        b.cyl(r * 0.76, 0.045, (jx, 0, h + 0.025), lid, seg=12)
        b.cyl(r * 0.98, 0.008, (jx, 0, 0.0), "plastic_white", seg=12)  # base ring
        # sweets inside: a pile of wrapped candies up to ~70 %
        fill = h * (0.55 + 0.15 * i)
        z = 0.02
        while z < fill:
            for _k in range(6):
                a = rnd.uniform(0, 2 * math.pi)
                d = rnd.uniform(0, r * 0.72)
                b.sph(0.022, (jx + math.cos(a) * d, math.sin(a) * d, z), rnd.choice(LABELS), scale=(1.4, 1, 0.8), sub=1,
                      rot=(0, 0, math.degrees(a)))
            z += 0.035
        # lollipop sticks poking out of the second jar's top layer
        if i == 1:
            for k in range(3):
                a = k * 2.1
                sx, sy = jx + math.cos(a) * 0.04, math.sin(a) * 0.04
                b.tube([(sx, sy, fill - 0.02), (sx * 1.0 + 0.004, sy, fill + 0.07)], 0.004, "plastic_white", seg=3)
                b.sph(0.02, (sx + 0.004, sy, fill + 0.08), rnd.choice(LABELS), sub=1)
    # a hand-written price tag taped to the front of the first jar (text in Roblox)
    b.box((0.08, 0.003, 0.045), (-0.12, -r - 0.003, 0.08), "paper", base=True)
    g.notes["tag"] = (-0.12, -r - 0.006, 0.1025)
    g.notes["tag_size"] = (0.075, 0.04, 0)
