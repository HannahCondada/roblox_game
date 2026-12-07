"""Buildings + fuel pumps. Metres, origin at ground centre, FRONT faces -Y."""
import math
import random
from hg_lib import asset


# ======================================================================================
# BUILDINGS
# ======================================================================================

@asset("Buildings")
def Canopy(g):
    """Large rectangular canopy roof, 18 x 12 m, underside at 5.0 m. Columns are separate."""
    b = g.part()
    W, D, Z0, H = 18.0, 12.0, 5.0, 0.95
    # roof core (dirty white underside)
    b.box((W - 0.2, D - 0.2, H - 0.1), (0, 0, Z0 + 0.05), "paint_white_dirty", base=True)
    # orange fascia band (upper) + white band (lower) all round
    for sx, sy, lx, ly in ((W, 0.12, 0, -D / 2), (W, 0.12, 0, D / 2), (0.12, D, -W / 2, 0), (0.12, D, W / 2, 0)):
        b.box((sx, sy, 0.62), (lx, ly, Z0 + 0.33), "paint_orange", base=True)
        b.box((sx + 0.02, sy + 0.02, 0.3), (lx, ly, Z0 + 0.02), "paint_white_dirty", base=True)
    # flat roof top with a little parapet lip
    b.box((W, D, 0.06), (0, 0, Z0 + H), "concrete_dark", base=True)
    # underside steel beams
    for x in (-6, 0, 6):
        b.box((0.25, D - 0.6, 0.22), (x, 0, Z0 - 0.22), "metal_dark", base=True)
    for y in (-3.5, 3.5):
        b.box((W - 0.6, 0.18, 0.16), (0, y, Z0 - 0.16), "metal_dark", base=True)
    # recessed light housings
    lights = b
    for x in (-7.5, -2.5, 2.5, 7.5):
        for y in (-4.2, 0.0, 4.2):
            b.box((0.9, 0.9, 0.06), (x, y, Z0 - 0.06), "metal_gray", base=True)
            lights.box((0.7, 0.7, 0.03), (x, y, Z0 - 0.09), "GLOW_WHITE", base=True)
    # thin light strip along top edge of fascia (reference 1 look)
    for sx, sy, lx, ly in ((W + 0.06, 0.06, 0, -D / 2 - 0.04), (W + 0.06, 0.06, 0, D / 2 + 0.04),
                           (0.06, D + 0.06, -W / 2 - 0.04, 0), (0.06, D + 0.06, W / 2 + 0.04, 0)):
        b.box((sx, sy, 0.06), (lx, ly, Z0 + H - 0.04), "GLOW_WHITE", base=True)
    # orange glow band under fascia (signage illumination)
    for sx, sy, lx, ly in ((W - 1, 0.05, 0, -D / 2 - 0.07), (W - 1, 0.05, 0, D / 2 + 0.07)):
        b.box((sx, sy, 0.08), (lx, ly, Z0 + 0.42), "GLOW_ORANGE", base=True)
    # brand panel on front fascia (text added in Roblox via SurfaceGui)
    p = g.part("BrandPanel", (0, -D / 2 - 0.09, Z0 + 0.12))
    p.box((4.2, 0.06, 0.7), (0, 0, 0), "plastic_white", base=True)


@asset("Buildings")
def CanopyColumn(g):
    b = g.part()
    b.box((0.95, 0.95, 0.35), (0, 0, 0), "concrete_dirty", base=True)
    b.box((0.55, 0.55, 5.0), (0, 0, 0), "paint_white_dirty", base=True)
    b.box((0.58, 0.58, 0.35), (0, 0, 1.0), "paint_red", base=True)
    b.box((0.58, 0.58, 0.12), (0, 0, 1.5), "paint_red", base=True)
    # pump number plate
    b.box((0.3, 0.03, 0.3), (0, -0.3, 2.3), "sign_yellow", base=True)
    # fire safety signs
    b.box((0.35, 0.02, 0.45), (0, -0.29, 1.65), "paper", base=True)


@asset("Buildings")
def Store(g):
    """Roadside convenience store, 12 x 8 m. Door opening at x=-3.5 (front)."""
    b = g.part()
    W, D, H, T = 12.0, 8.0, 3.2, 0.2
    fy = -D / 2
    # raised slab + floor
    b.box((W + 0.4, D + 0.4, 0.18), (0, 0, 0), "concrete_dirty", base=True)
    b.box((W - 0.3, D - 0.3, 0.03), (0, 0, 0.18), "tile_floor", base=True)
    # front sidewalk
    b.box((W + 0.4, 2.4, 0.15), (0, fy - 1.4, 0), "concrete_dirty", base=True)

    def wall(x0, x1, y, z0, z1, mat_out="wall_cream"):
        b.box((x1 - x0, T, z1 - z0), ((x0 + x1) / 2, y, 0.18 + z0), mat_out, base=True)

    # FRONT WALL: door gap x[-4.2,-2.8], z<2.3 ; window x[-2.4,5.4], z[0.9,2.55]
    wall(-6, -4.2, fy, 0, H, "wall_green")
    wall(-4.2, -2.8, fy, 2.3, H, "wall_cream")
    wall(-2.8, -2.4, fy, 0, H, "wall_green")
    wall(-2.4, 5.4, fy, 0, 0.9, "wall_green")
    wall(-2.4, 5.4, fy, 2.55, H, "wall_cream")
    wall(5.4, 6, fy, 0, H, "wall_green")
    # back wall (with closed metal back door)
    wall(-6, 6, -fy, 0, H, "wall_cream")
    b.box((1.0, 0.06, 2.1), (4.0, -fy - 0.13, 0.18), "metal_dark", base=True)
    # side walls; right side (+X) has a small barred window at z[1.4,2.3], y[-1,1]
    b.box((T, D, H), (-W / 2, 0, 0.18), "wall_cream", base=True)
    b.box((T, D, 1.4), (W / 2, 0, 0.18), "wall_cream", base=True)
    b.box((T, D, H - 2.3), (W / 2, 0, 0.18 + 2.3), "wall_cream", base=True)
    b.box((T, 3.0, 0.9), (W / 2, -2.5, 0.18 + 1.4), "wall_cream", base=True)
    b.box((T, 3.0, 0.9), (W / 2, 2.5, 0.18 + 1.4), "wall_cream", base=True)
    for yy in (-0.75, -0.45, -0.15, 0.15, 0.45, 0.75):
        b.cyl(0.015, 0.9, (W / 2 + 0.12, yy, 0.18 + 1.4), "rust", seg=4)
    # green wainscot band outside (lower 1 m), slightly proud of the walls
    b.box((0.04, D, 1.0), (-W / 2 - 0.12, 0, 0.18), "wall_green", base=True)
    b.box((0.04, D, 1.0), (W / 2 + 0.12, 0, 0.18), "wall_green", base=True)
    b.box((W, 0.04, 1.0), (0, -fy + 0.12, 0.18), "wall_green", base=True)
    # interior ceiling + roof slab + parapet
    b.box((W - 0.4, D - 0.4, 0.05), (0, 0, 0.18 + H - 0.25), "paint_white_dirty", base=True)
    b.box((W + 0.3, D + 0.3, 0.25), (0, 0, 0.18 + H), "concrete_dark", base=True)
    # front signboard frame (sign face is separate part)
    b.box((W + 0.3, 0.35, 0.9), (0, fy - 0.2, 0.18 + H - 0.05), "paint_orange", base=True)
    # window mullions and frames
    for x in (-2.4, 0.2, 2.8, 5.4):
        b.box((0.08, 0.12, 1.65), (x, fy, 0.18 + 0.9), "metal_gray", base=True)
    b.box((7.8, 0.12, 0.08), (1.5, fy, 0.18 + 0.9), "metal_gray", base=True)
    b.box((7.8, 0.12, 0.08), (1.5, fy, 0.18 + 2.51), "metal_gray", base=True)
    # door frame
    b.box((0.08, 0.14, 2.3), (-4.2, fy, 0.18), "metal_gray", base=True)
    b.box((0.08, 0.14, 2.3), (-2.8, fy, 0.18), "metal_gray", base=True)
    b.box((1.48, 0.14, 0.08), (-3.5, fy, 0.18 + 2.26), "metal_gray", base=True)
    # corrugated awning over the windows
    b.box((W + 0.2, 1.6, 0.04), (0, fy - 0.85, 0.18 + 2.75), "corrugated", rot=(-8, 0, 0), base=True)
    for x in (-5.5, -1.5, 2.5, 5.5):
        b.box((0.05, 1.5, 0.05), (x, fy - 0.8, 0.18 + 2.72), "metal_dark", rot=(-8, 0, 0))
    # exterior wall lamps (warm) beside door
    for x in (-4.6, -2.4 + 0.2):
        b.box((0.18, 0.12, 0.25), (x, fy - 0.15, 0.18 + 2.45), "metal_dark", base=True)
        b.box((0.14, 0.04, 0.18), (x, fy - 0.22, 0.18 + 2.48), "GLOW_WARM", base=True)
    # aircon unit on the side wall
    b.box((0.7, 0.45, 0.5), (-W / 2 - 0.35, 1.5, 0.18 + 2.2), "plastic_white", base=True)
    b.box((0.6, 0.02, 0.38), (-W / 2 - 0.35, 1.27, 0.18 + 2.26), "metal_dark", base=True)
    b.tube([(-W / 2 - 0.35, 1.5, 2.38), (-W / 2 - 0.3, 1.6, 1.0), (-W / 2 - 0.15, 1.7, 0.3)], 0.025, "rubber_black", seg=4)

    # glass panes (front windows + door side)
    gl = g.part("Glass")
    for x0, x1 in ((-2.4, 0.2), (0.2, 2.8), (2.8, 5.4)):
        gl.box((x1 - x0 - 0.08, 0.03, 1.57), ((x0 + x1) / 2, fy, 0.18 + 0.94), "GLASS", base=True)
    gl.box((0.03, 1.94, 0.86), (W / 2, 0, 0.18 + 1.42), "GLASS", base=True)

    # sign face (Roblox adds text + light)
    s = g.part("Sign", (0, fy - 0.39, 0.18 + H + 0.03))
    s.box((8.0, 0.04, 0.65), (0, 0, 0), "plastic_white", base=True)
    g.notes["door_hinge"] = (-4.15, fy, 0.18)


@asset("Buildings")
def StoreDoor(g):
    """Aluminium glass door. ORIGIN = HINGE (left edge); door extends +X, 1.32 m wide."""
    b = g.part()
    w, h = 1.32, 2.24
    b.box((0.06, 0.05, h), (0.03, 0, 0), "metal_gray", base=True)
    b.box((0.06, 0.05, h), (w - 0.03, 0, 0), "metal_gray", base=True)
    b.box((w, 0.05, 0.1), (w / 2, 0, h - 0.1), "metal_gray", base=True)
    b.box((w, 0.05, 0.22), (w / 2, 0, 0), "metal_gray", base=True)
    b.box((w - 0.2, 0.1, 0.05), (w / 2, -0.04, 1.05), "chrome", base=True)  # push bar
    b.box((0.4, 0.01, 0.12), (w / 2, -0.03, 1.5), "paper", base=True)  # "PUSH / TULAK" sticker
    gl = g.part("Glass")
    gl.box((w - 0.1, 0.02, h - 0.33), (w / 2, 0, 0.22), "GLASS", base=True)


@asset("Buildings")
def Restroom(g):
    """Public comfort room (CR), 3.2 x 2.6 m. Door opening at front centre (0.9 x 2.1)."""
    b = g.part()
    W, D, H, T = 3.2, 2.6, 2.7, 0.15
    fy = -D / 2
    b.box((W + 0.3, D + 0.3, 0.12), (0, 0, 0), "concrete_dirty", base=True)
    b.box((W - 0.2, D - 0.2, 0.02), (0, 0, 0.12), "tile_restroom", base=True)
    z0 = 0.12
    b.box((W / 2 - 0.45, T, H), (-(W / 4 + 0.225), fy, z0), "wall_pink", base=True)
    b.box((W / 2 - 0.45, T, H), ((W / 4 + 0.225), fy, z0), "wall_pink", base=True)
    b.box((0.9, T, H - 2.1), (0, fy, z0 + 2.1), "wall_pink", base=True)
    b.box((W, T, H), (0, -fy, z0), "wall_pink", base=True)
    b.box((T, D, H), (-W / 2, 0, z0), "wall_pink", base=True)
    b.box((T, D, H), (W / 2, 0, z0), "wall_pink", base=True)
    # interior tiles (lower half)
    b.box((W - 0.32, 0.02, 1.3), (0, -fy - 0.085, z0), "tile_restroom", base=True)
    b.box((0.02, D - 0.32, 1.3), (-W / 2 + 0.085, 0, z0), "tile_restroom", base=True)
    b.box((0.02, D - 0.32, 1.3), (W / 2 - 0.085, 0, z0), "tile_restroom", base=True)
    # high vent window (dark) on back wall
    b.box((0.8, 0.04, 0.3), (0.6, -fy + 0.08, z0 + 2.15), "glass_dark", base=True)
    for xx in (0.3, 0.5, 0.7, 0.9):
        b.box((0.02, 0.06, 0.3), (xx, -fy + 0.1, z0 + 2.15), "rust", base=True)
    # ceiling + sloped corrugated roof
    b.box((W - 0.2, D - 0.2, 0.04), (0, 0, z0 + H - 0.05), "paint_white_dirty", base=True)
    b.box((W + 0.6, D + 0.8, 0.04), (0, 0, z0 + H + 0.1), "corrugated_rust", rot=(-6, 0, 0), base=True)
    # door frame + sign plate (text in Roblox: "CR")
    b.box((0.06, 0.2, 2.1), (-0.48, fy, z0), "wood_dark", base=True)
    b.box((0.06, 0.2, 2.1), (0.48, fy, z0), "wood_dark", base=True)
    b.box((1.02, 0.2, 0.06), (0, fy, z0 + 2.1), "wood_dark", base=True)
    s = g.part("Sign", (0, fy - 0.09, z0 + 2.25))
    s.box((0.5, 0.03, 0.3), (0, 0, 0), "plastic_white", base=True)
    # outside bare bulb fixture
    b.box((0.12, 0.15, 0.12), (0.8, fy - 0.08, z0 + 2.35), "metal_dark", base=True)
    b.sph(0.06, (0.8, fy - 0.18, z0 + 2.32), "GLOW_WARM", sub=1)


@asset("Buildings")
def RestroomDoor(g):
    """Plywood door. ORIGIN = HINGE; extends +X 0.86 m."""
    b = g.part()
    b.box((0.86, 0.04, 2.06), (0.43, 0, 0), "wood_old", base=True)
    b.box((0.7, 0.05, 0.02), (0.43, 0, 1.6), "wood_dark", base=True)
    b.box((0.7, 0.05, 0.02), (0.43, 0, 0.5), "wood_dark", base=True)
    b.cyl(0.025, 0.08, (0.76, -0.05, 1.0), "rust", rot=(90, 0, 0), seg=6)
    b.box((0.3, 0.01, 0.2), (0.43, -0.03, 1.75), "paper", base=True)


@asset("Buildings")
def WaitingShed(g):
    b = g.part()
    W, D = 4.0, 1.8
    b.box((W + 0.4, D + 0.4, 0.15), (0, 0, 0), "concrete_dirty", base=True)
    b.box((W, 0.18, 1.1), (0, D / 2 - 0.1, 0.15), "hollowblock", base=True)
    b.box((W - 0.4, 0.45, 0.08), (0, D / 2 - 0.45, 0.55), "concrete_dark", base=True)
    for x in (-1.5, 0, 1.5):
        b.box((0.15, 0.4, 0.4), (x, D / 2 - 0.45, 0.15), "concrete_dark", base=True)
    for x in (-W / 2 + 0.1, W / 2 - 0.1):
        for y in (-D / 2 + 0.1, D / 2 - 0.1):
            b.box((0.1, 0.1, 2.6 if y > 0 else 2.4), (x, y, 0.15), "paint_blue", base=True)
    b.box((W + 0.5, D + 0.6, 0.04), (0, 0, 2.65), "corrugated_rust", rot=(7, 0, 0), base=True)
    # sign board on top front (text in Roblox)
    s = g.part("Sign", (0, -D / 2 - 0.1, 2.25))
    s.box((2.6, 0.04, 0.35), (0, 0, 0), "paint_white_dirty", base=True)


@asset("Buildings")
def SariSari(g):
    """Small roadside sari-sari store with a grilled window."""
    b = g.part()
    W, D, H = 3.0, 2.6, 2.5
    fy = -D / 2
    b.box((W + 0.3, D + 0.3, 0.12), (0, 0, 0), "concrete_dark", base=True)
    z0 = 0.12
    # walls: plywood upper on hollowblock base
    b.box((W, 0.12, 0.9), (0, fy, z0), "hollowblock", base=True)
    b.box((0.35, 0.1, H - 0.9), (-W / 2 + 0.175, fy, z0 + 0.9), "wood_old", base=True)
    b.box((0.35, 0.1, H - 0.9), (W / 2 - 0.175, fy, z0 + 0.9), "wood_old", base=True)
    b.box((W, 0.1, H - 2.0), (0, fy, z0 + 2.0), "wood_old", base=True)
    b.box((W, 0.1, H), (0, -fy, z0), "wood_old", base=True)
    b.box((0.1, D, H), (-W / 2, 0, z0), "wood_old", base=True)
    b.box((0.1, D, H), (W / 2, 0, z0), "wood_old", base=True)
    b.box((W - 0.2, D - 0.2, 0.03), (0, 0, z0), "concrete_dirty", base=True)
    # counter ledge + grille
    b.box((W - 0.6, 0.35, 0.05), (0, fy - 0.12, z0 + 0.9), "wood_dark", base=True)
    for i in range(14):
        x = -W / 2 + 0.45 + i * (W - 0.9) / 13
        b.box((0.02, 0.02, 1.1), (x, fy - 0.02, z0 + 0.9), "metal_dark", base=True)
    for z in (1.25, 1.65):
        b.box((W - 0.7, 0.02, 0.02), (0, fy - 0.02, z0 + z), "metal_dark", base=True)
    b.box((0.25, 0.04, 0.15), (0.6, fy - 0.03, z0 + 0.92), "metal_dark", base=True)  # little pass-through hole frame
    # propped-up plywood shutter
    b.box((W - 0.6, 0.04, 1.0), (0, fy - 0.45, z0 + 2.05), "wood_old", rot=(-65, 0, 0), base=True)
    b.cyl(0.02, 1.0, (-1.0, fy - 0.45, z0 + 1.05), "wood_dark", seg=4)
    b.cyl(0.02, 1.0, (1.0, fy - 0.45, z0 + 1.05), "wood_dark", seg=4)
    # hanging snack strips + shelves with products inside
    rnd = random.Random(7)
    labels = ["label_a", "label_b", "label_c", "label_d", "label_e", "label_f"]
    for i in range(9):
        x = -1.1 + i * 0.27
        b.box((0.15, 0.01, 0.6), (x, fy + 0.15, z0 + 1.35), rnd.choice(labels), base=True)
    for z in (0.95, 1.45):
        b.box((W - 0.3, 0.35, 0.03), (0, -fy - 0.25, z0 + z), "wood_dark", base=True)
        for i in range(10):
            x = -1.2 + i * 0.27
            hh = rnd.uniform(0.15, 0.3)
            b.box((0.18, 0.15, hh), (x, -fy - 0.25, z0 + z + 0.03), rnd.choice(labels), base=True)
    # roof: rusty corrugated sheet sloping back, overhanging front
    b.box((W + 0.6, D + 1.4, 0.04), (0, -0.35, z0 + H + 0.08), "corrugated_rust", rot=(-8, 0, 0), base=True)
    # sign board (text in Roblox)
    s = g.part("Sign", (0, fy - 0.07, z0 + H - 0.35))
    s.box((2.4, 0.03, 0.4), (0, 0, 0), "paint_yellow_dirty", base=True)
    # bare bulb
    b.sph(0.05, (0.0, fy - 0.3, z0 + 2.25), "GLOW_WARM", sub=1)


@asset("Buildings")
def StationSign(g):
    """Roadside pylon sign: logo box on top, price panels below (text added in Roblox)."""
    b = g.part()
    b.box((1.8, 0.8, 0.3), (0, 0, 0), "concrete_dirty", base=True)
    for x in (-0.55, 0.55):
        b.box((0.2, 0.25, 6.2), (x, 0, 0.3), "metal_gray", base=True)
    b.box((1.6, 0.4, 2.0), (0, 0, 2.2), "paint_white_dirty", base=True)  # price box body
    b.box((1.9, 0.5, 1.5), (0, 0, 4.5), "paint_orange", base=True)  # logo box body
    b.box((1.95, 0.55, 0.12), (0, 0, 6.0), "GLOW_WHITE", base=True)
    logo = g.part("Logo", (0, -0.27, 4.6))
    logo.box((1.7, 0.03, 1.3), (0, 0, 0), "plastic_white", base=True)
    prices = g.part("Prices", (0, -0.22, 2.3))
    prices.box((1.45, 0.03, 1.8), (0, 0, 0), "plastic_white", base=True)


@asset("Buildings")
def House(g):
    """Provincial concrete house with gable tin roof and small porch."""
    b = g.part()
    W, D, H = 7.0, 6.0, 2.8
    b.box((W + 0.4, D + 0.4, 0.2), (0, 0, 0), "concrete_dirty", base=True)
    for (sx, sy, x, y) in ((W, 0.15, 0, -D / 2), (W, 0.15, 0, D / 2), (0.15, D, -W / 2, 0), (0.15, D, W / 2, 0)):
        b.box((sx, sy, H), (x, y, 0.2), "wall_cream", base=True)
    b.box((W, 0.17, 1.0), (0, -D / 2, 0.2), "hollowblock", base=True)
    # windows (dark) + door
    for x in (-2.2, 2.2):
        b.box((1.2, 0.2, 1.0), (x, -D / 2, 1.3), "glass_dark", base=True)
        for i in range(5):
            b.box((0.02, 0.24, 1.0), (x - 0.5 + i * 0.25, -D / 2, 1.3), "metal_dark", base=True)
    b.box((0.9, 0.2, 2.0), (0, -D / 2, 0.2), "wood_dark", base=True)
    # gable roof
    rh = 1.4
    b.prism([(-W / 2 - 0.5, 0), (W / 2 + 0.5, 0), (0, rh)], D + 1.2, (0, 0, H + 0.2), "corrugated_rust", rot=(0, 0, 0))
    # porch slab + posts
    b.box((3.5, 2.0, 0.15), (0, -D / 2 - 1.0, 0), "concrete_dirty", base=True)
    for x in (-1.6, 1.6):
        b.cyl(0.07, 2.4, (x, -D / 2 - 1.9, 0.15), "wood_old", seg=6)
    b.box((3.6, 2.2, 0.04), (0, -D / 2 - 1.0, 2.55), "corrugated", rot=(-8, 0, 0), base=True)
    # water drum by the side
    b.cyl(0.32, 0.9, (W / 2 + 0.6, -1.5, 0), "plastic_blue", seg=8)


@asset("Buildings")
def HouseNipa(g):
    """Bahay kubo on stilts with thatched roof."""
    b = g.part()
    W, D = 4.0, 3.5
    for x in (-W / 2 + 0.15, 0, W / 2 - 0.15):
        for y in (-D / 2 + 0.15, D / 2 - 0.15):
            b.cyl(0.08, 1.2, (x, y, 0), "wood_old", seg=5)
    b.box((W, D, 0.12), (0, 0, 1.1), "wood_old", base=True)
    for (sx, sy, x, y) in ((W, 0.08, 0, -D / 2), (W, 0.08, 0, D / 2), (0.08, D, -W / 2, 0), (0.08, D, W / 2, 0)):
        b.box((sx, sy, 2.0), (x, y, 1.22), "leaf_dry", base=True)
    b.box((1.0, 0.1, 0.8), (-0.9, -D / 2, 2.0), "glass_dark", base=True)
    b.box((0.8, 0.1, 1.7), (1.0, -D / 2, 1.22), "wood_dark", base=True)
    # ladder
    for x in (0.75, 1.25):
        b.box((0.06, 0.06, 1.5), (x, -D / 2 - 0.45, 0), "wood_dark", rot=(-20, 0, 0), base=True)
    for i in range(4):
        b.box((0.55, 0.05, 0.04), (1.0, -D / 2 - 0.45 + 0.08 * (2 - i) - 0.1, 0.25 + i * 0.32), "wood_dark", base=True)
    # steep thatched hip roof (4 sided pyramid via cone with 4 segments)
    b.cyl(3.4, 2.2, (0, 0, 3.2), "leaf_dry", seg=4, r2=0.05, rot=(0, 0, 45))


# ======================================================================================
# FUEL PUMPS
# ======================================================================================

@asset("FuelPumps")
def PumpIsland(g):
    b = g.part()
    b.box((1.4, 4.8, 0.2), (0, 0, 0), "concrete_dirty", base=True)
    b.box((1.42, 0.25, 0.21), (0, -2.42, 0), "hazard_yb", base=True)
    b.box((1.42, 0.25, 0.21), (0, 2.42, 0), "hazard_yb", base=True)
    for y in (-2.1, 2.1):
        for x in (-0.45, 0.45):
            b.cyl(0.08, 0.9, (x, y, 0.2), "paint_yellow_dirty", seg=8)
            b.box((0.17, 0.17, 0.1), (x, y, 0.75), "paint_black", base=True)
    # trash bin + squeegee bucket on island
    b.cyl(0.18, 0.55, (0.4, 1.2, 0.2), "plastic_green", seg=8)
    b.cyl(0.14, 0.3, (-0.4, 1.3, 0.2), "plastic_blue", seg=8, r2=0.16)


@asset("FuelPumps")
def FuelPump(g):
    """Dispenser: 0.95 x 0.55 x 1.95 m. Front display on -Y; nozzle holster on +X side."""
    b = g.part()
    b.box((0.95, 0.55, 0.12), (0, 0, 0), "metal_dark", base=True)
    b.box((0.9, 0.5, 0.95), (0, 0, 0.12), "paint_white_dirty", base=True)
    b.box((0.92, 0.52, 0.06), (0, 0, 0.7), "paint_red", base=True)
    b.box((0.9, 0.5, 0.65), (0, 0, 1.07), "metal_gray", base=True)
    b.box((0.98, 0.58, 0.32), (0, 0, 1.72), "paint_red", base=True)
    b.box((0.99, 0.02, 0.06), (0, -0.3, 1.82), "GLOW_RED", base=True)
    b.box((0.99, 0.02, 0.06), (0, 0.3, 1.82), "GLOW_RED", base=True)
    # display bezels front & back
    for sy in (-1, 1):
        b.box((0.66, 0.03, 0.4), (0, sy * 0.26, 1.2), "metal_dark", base=True)
        # fuel grade buttons
        for i, m in enumerate(("plastic_green", "sign_yellow", "plastic_red")):
            b.box((0.12, 0.03, 0.08), (-0.22 + i * 0.22, sy * 0.26, 0.98), m, base=True)
        # warning labels
        b.box((0.3, 0.01, 0.22), (-0.2, sy * 0.255, 0.35), "paper", base=True)
        b.box((0.25, 0.01, 0.15), (0.22, sy * 0.255, 0.45), "hazard_rw", base=True)
    # holster on +X side
    b.box((0.08, 0.2, 0.25), (0.49, -0.1, 0.95), "metal_dark", base=True)
    # hose: from top side, sweeping down and up to the nozzle
    b.tube([(0.47, 0.15, 1.6), (0.62, 0.18, 1.3), (0.7, 0.15, 0.7), (0.66, 0.05, 0.35),
            (0.58, -0.05, 0.5), (0.53, -0.1, 0.92)], 0.03, "rubber_black", seg=5)
    # display faces (separate so Roblox can place SurfaceGui price/litre readouts)
    d = g.part("Display", (0, -0.285, 1.25))
    d.box((0.56, 0.01, 0.3), (0, 0, 0), "screen_dark", base=True)
    d2 = g.part("DisplayBack", (0, 0.285, 1.25))
    d2.box((0.56, 0.01, 0.3), (0, 0, 0), "screen_dark", base=True)
    # nozzle (interactive), origin at its grip
    n = g.part("Nozzle", (0.55, -0.1, 1.0))
    n.box((0.05, 0.06, 0.2), (0, 0, -0.1), "plastic_black", base=True)
    n.box((0.05, 0.08, 0.06), (0, -0.05, 0.08), "metal_dark", base=True)
    n.cyl(0.015, 0.2, (0, -0.1, 0.11), "chrome", rot=(70, 0, 0), seg=5)
