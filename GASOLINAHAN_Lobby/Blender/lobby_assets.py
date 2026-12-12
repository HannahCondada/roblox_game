"""GASOLINAHAN Lobby - Blender models for the separate lobby place.

Built with the HATINGGABI builder (hg_lib) and its texture atlas, so the lobby matches the gas station's
low-poly analog look. Metres, origin at ground centre, FRONT faces -Y (same convention as HATINGGABI).
g.notes holds anchor points (in metres, relative to the asset origin) that the Roblox side uses to add
lights, sounds, prompts and SurfaceGui text.
"""
import math
import random

from hg_lib import asset
from hg_assets_environment import _coconut  # shared palm builder (registers nothing in the Lobby category)

CAT = "Lobby"


# ======================================================================================
# MATCHMAKING AREA
# ======================================================================================

@asset(CAT)
def RegistrationTerminal(g):
    """Old office desk with a beige CRT, keyboard and junk. Player stands on the -Y side."""
    b = g.part()
    # desk: steel frame + wood top
    b.box((1.4, 0.7, 0.04), (0, 0, 0.74), "wood_old", base=True)
    for x in (-0.66, 0.66):
        for y in (-0.31, 0.31):
            b.box((0.04, 0.04, 0.74), (x, y, 0), "metal_dark", base=True)
    b.box((0.45, 0.6, 0.55), (0.42, 0.02, 0.18), "metal_gray", base=True)  # drawer stack
    for z in (0.28, 0.48, 0.64):
        b.box((0.4, 0.02, 0.12), (0.42, -0.29, z), "metal_dark", base=True)
    b.box((1.3, 0.02, 0.35), (0, 0.33, 0.3), "metal_dark", base=True)  # modesty panel
    # CRT monitor (front bezel faces -Y)
    b.push((-0.12, 0.05, 0.78))
    b.box((0.5, 0.46, 0.42), (0, 0.0, 0.08), "plastic_white", base=True)
    b.box((0.34, 0.28, 0.3), (0, 0.3, 0.14), "plastic_white", base=True)  # tube back
    b.box((0.26, 0.22, 0.08), (0, 0.0, 0.0), "plastic_white", base=True)  # stand
    b.box((0.06, 0.02, 0.03), (0.18, -0.235, 0.12), "GLOW_GREEN", base=True)  # power LED
    b.pop()
    sc = g.part("Screen")
    sc.box((0.4, 0.02, 0.3), (-0.12, -0.18, 1.0), "screen_dark")
    # keyboard + mouse + cables
    b.box((0.46, 0.17, 0.03), (-0.12, -0.24, 0.78), "plastic_white", base=True, rot=(0, 0, 0))
    for i in range(4):
        b.box((0.42, 0.025, 0.012), (-0.12, -0.3 + i * 0.035, 0.81), "plastic_black", base=True)
    b.box((0.06, 0.1, 0.03), (0.2, -0.22, 0.78), "plastic_white", base=True)
    b.tube([(-0.12, 0.35, 0.95), (-0.1, 0.4, 0.7), (-0.05, 0.42, 0.2), (0.1, 0.45, 0.0)], 0.012, "rubber_black", seg=4)
    # junk: mug, papers, sticker, logbook
    b.cyl(0.04, 0.1, (0.5, -0.15, 0.78), "plastic_red", seg=7)
    b.box((0.22, 0.3, 0.01), (0.42, 0.12, 0.78), "paper", base=True, rot=(0, 0, 12))
    b.box((0.2, 0.28, 0.03), (0.4, 0.1, 0.79), "label_b", base=True, rot=(0, 0, -8))
    b.box((0.1, 0.004, 0.06), (0.05, -0.236, 0.97), "label_c", base=True)
    g.notes["screen"] = (-0.12, -0.2, 1.0)
    g.notes["prompt"] = (-0.12, -0.35, 1.0)


@asset(CAT)
def RegistrationHall(g):
    """Open-front barangay registration shed: hollowblock back wall, rusty roof, 4 bays. 16 x 5.5 m."""
    b = g.part()
    W, D, H = 16.0, 5.5, 3.2
    b.box((W + 0.4, D + 0.6, 0.15), (0, 0, 0), "concrete_dark", base=True)  # slab
    b.box((W, 0.2, H), (0, D / 2, 0.15), "hollowblock", base=True)  # back wall
    for x in (-W / 2, W / 2):
        b.box((0.2, D, H), (x, 0, 0.15), "hollowblock", base=True)  # end walls
    # dirty paint band on back wall
    b.box((W - 0.4, 0.02, 1.0), (0, D / 2 - 0.11, 0.15), "wall_green", base=True)
    # front posts and beam
    for x in (-W / 2 + 0.1, -W / 4, 0, W / 4, W / 2 - 0.1):
        b.box((0.22, 0.22, H), (x, -D / 2 + 0.1, 0.15), "concrete_dirty", base=True)
    b.box((W + 0.2, 0.25, 0.35), (0, -D / 2 + 0.1, H - 0.2), "concrete_dirty", base=True)
    # low dividers between the 4 bays
    for x in (-W / 4, 0, W / 4):
        b.box((0.1, 2.2, 1.3), (x, D / 2 - 1.2, 0.15), "wood_old", base=True)
    # rusty corrugated roof (slopes back), one sheet missing, one hanging
    b.push((0, 0, H + 0.2), (8, 0, 0))
    for i, x in enumerate((-6, -2, 2, 6)):
        if i == 2:
            continue
        b.box((4.0, D + 1.4, 0.05), (x, 0, 0), "corrugated_rust" if i % 2 else "corrugated")
    b.pop()
    b.box((3.8, 2.2, 0.05), (2, 1.6, H - 0.1), "corrugated_rust", rot=(-38, 6, 0))
    for x in (-6, -2, 2, 6):
        b.box((0.08, D + 0.6, 0.12), (x - 2, 0, H + 0.25), "wood_dark", rot=(8, 0, 0))
    # fluorescent fixtures (one dead)
    lights = g.part("Tubes")
    for i, x in enumerate((-6, -2, 2, 6)):
        b.box((1.25, 0.14, 0.05), (x, 0.4, H + 0.02), "metal_gray")
        if i != 3:
            lights.cyl(0.025, 1.15, (x, 0.4, H - 0.03), "GLOW_WHITE", rot=(0, 90, 0), seg=6, base=False)
        g.notes["tube%d" % (i + 1)] = (x, 0.4, H - 0.1)
    # sign board above the front beam (text added in Roblox)
    b.box((7.0, 0.12, 1.0), (0, -D / 2 - 0.05, H + 0.15), "wood_old", base=True)
    sg = g.part("SignFace")
    sg.box((6.7, 0.02, 0.8), (0, -D / 2 - 0.12, H + 0.25), "paint_white_dirty", base=True)
    g.notes["sign"] = (0, -D / 2 - 0.14, H + 0.65)
    # four terminal bays along the back wall: desk spots
    for i, x in enumerate((-6, -2, 2, 6)):
        g.notes["bay%d" % (i + 1)] = (x, D / 2 - 1.0, 0.15)
    # litter, sack, plastic chair
    b.box((0.5, 0.35, 0.55), (-7.3, -1.8, 0.15), "cloth_white", base=True, rot=(0, 0, 20))
    b.cyl(0.3, 0.9, (7.2, 2.0, 0.15), "rust", seg=10)  # drum


@asset(CAT)
def BulletinBoard(g):
    """Cork board on two posts: group list, NAWAWALA (missing) posters. Faces -Y."""
    b = g.part()
    for x in (-1.25, 1.25):
        b.box((0.1, 0.1, 2.3), (x, 0, 0), "wood_dark", base=True)
    b.box((2.6, 0.08, 1.35), (0, 0, 0.85), "cardboard", base=True)
    b.box((2.75, 0.12, 0.08), (0, 0, 2.2), "wood_dark", base=True)
    b.box((2.75, 0.12, 0.08), (0, 0, 0.82), "wood_dark", base=True)
    b.box((2.9, 0.5, 0.05), (0, -0.1, 2.32), "corrugated_rust", base=True, rot=(-12, 0, 0))
    rnd = random.Random(47)
    posters = [(-0.95, 1.65), (-0.55, 1.2), (0.75, 1.7), (0.95, 1.15), (0.35, 1.25)]
    for i, (x, z) in enumerate(posters):
        b.box((0.32, 0.01, 0.42), (x, -0.045, z), "paper", rot=(0, rnd.uniform(-6, 6), 0))
        b.box((0.18, 0.01, 0.16), (x, -0.052, z + 0.06), "photo")
    sf = g.part("Face")
    sf.box((1.0, 0.01, 0.9), (-0.05, -0.05, 1.5), "paper")  # the group list (SurfaceGui)
    g.notes["face"] = (-0.05, -0.06, 1.5)


@asset(CAT)
def WaitingShed(g):
    """Roadside waiting shed with a concrete bench and a painted donor fascia. 4 x 2 m."""
    b = g.part()
    b.box((4.2, 2.2, 0.12), (0, 0, 0), "concrete_dark", base=True)
    b.box((4.0, 0.15, 2.3), (0, 0.95, 0.12), "hollowblock", base=True)
    for x in (-1.9, 1.9):
        b.box((0.15, 0.15, 2.5), (x, -0.9, 0.12), "metal_dark", base=True)
    b.box((3.6, 0.45, 0.08), (0, 0.6, 0.5), "concrete_dirty", base=True)
    for x in (-1.4, 0, 1.4):
        b.box((0.15, 0.4, 0.38), (x, 0.6, 0.12), "concrete_dirty", base=True)
    b.box((4.6, 2.8, 0.06), (0, 0, 2.7), "corrugated_rust", rot=(-6, 0, 0))
    b.box((4.6, 0.06, 0.45), (0, -1.38, 2.42), "paint_blue", base=True)
    sg = g.part("Fascia")
    sg.box((4.2, 0.02, 0.36), (0, -1.42, 2.46), "paint_white_dirty", base=True)
    g.notes["fascia"] = (0, -1.44, 2.64)
    # graffiti and a torn poster
    b.box((0.5, 0.01, 0.6), (1.0, 0.86, 1.3), "paper", rot=(0, 8, 0))
    b.box((0.8, 0.01, 0.3), (-1.1, 0.86, 1.6), "label_e")


# ======================================================================================
# ROADSIDE: ABANDONED STATION, STORE, VEHICLES
# ======================================================================================

@asset(CAT)
def AbandonedCanopy(g):
    """Old fuel canopy, long closed: rusted fascia, one column cracked, a panel sagging. 12 x 8 m."""
    b = g.part()
    for x in (-4, 4):
        b.box((0.5, 0.5, 5.0), (x, 0, 0), "concrete_dirty", base=True)
        b.box((0.6, 0.6, 0.8), (x, 0, 0), "hazard_yb", base=True)
    b.box((12.0, 8.0, 0.25), (0, 0, 5.0), "concrete_dark", base=True)
    for y in (-4.0, 4.0):
        b.box((12.2, 0.15, 0.9), (0, y, 4.7), "paint_red", base=True)
    for x in (-6.0, 6.0):
        b.box((0.15, 8.2, 0.9), (x, 0, 4.7), "paint_red", base=True)
    b.box((3.0, 2.5, 0.06), (3.5, -2.0, 4.1), "plastic_white", rot=(28, -10, 0))  # sagging ceiling panel
    b.box((12.4, 0.05, 0.3), (0, -4.1, 5.05), "rust", base=True)
    fa = g.part("Fascia")
    fa.box((7.0, 0.02, 0.6), (0, -4.1, 4.85), "paint_white_dirty", base=True)
    g.notes["fascia"] = (0, -4.12, 5.15)
    # pump islands + rusted pumps
    for x in (-4, 4):
        b.box((1.0, 3.0, 0.2), (x, 0, 0), "concrete_dirty", base=True)
    for x, tilt in ((-4, 0), (4, 9)):
        b.push((x, -0.9, 0.2), (0, tilt, 0))
        b.box((0.7, 0.45, 1.6), (0, 0, 0), "rust", base=True)
        b.box((0.55, 0.02, 0.35), (0, -0.235, 1.05), "glass_dark", base=True)
        b.box((0.72, 0.47, 0.25), (0, 0, 1.6), "paint_red", base=True)
        b.pop()
    b.tube([(-3.65, -1.0, 1.0), (-3.5, -1.3, 0.5), (-3.3, -1.6, 0.25), (-3.0, -1.8, 0.22)], 0.03, "rubber_black", seg=5)
    g.notes["lamp"] = (-2.0, 1.5, 4.9)


@asset(CAT)
def PricePylon(g):
    """Tall price sign pylon, panels faded, numbers missing. Front -Y."""
    b = g.part()
    b.box((0.4, 0.4, 6.0), (0, 0, 0), "metal_dark", base=True)
    b.box((2.4, 0.3, 3.0), (0, 0, 4.0), "paint_red", base=True)
    for i, z in enumerate((4.3, 5.1, 5.9)):
        b.box((2.0, 0.02, 0.6), (0, -0.16, z), "paint_white_dirty" if i != 1 else "rust", base=True)
    b.box((0.8, 0.8, 0.5), (0, 0, 0), "concrete_dirty", base=True)
    f = g.part("Face")
    f.box((2.2, 0.02, 0.6), (0, -0.17, 6.25), "paint_white_dirty", base=True)
    g.notes["face"] = (0, -0.19, 6.55)


@asset(CAT)
def SariSariStore(g):
    """Small sari-sari store front, closed for the night: hollowblock base, wood upper, grilled window. 5 x 4 m."""
    b = g.part()
    b.box((5.0, 4.0, 0.15), (0, 0, 0), "concrete_dark", base=True)
    b.box((5.0, 0.2, 1.1), (0, -1.9, 0.15), "hollowblock", base=True)
    b.box((5.0, 0.2, 1.6), (0, -1.9, 2.5), "wood_old", base=True)
    for x in (-2.5, 2.5):
        b.box((0.2, 4.0, 3.9), (x, 0, 0.15), "hollowblock", base=True)
    b.box((5.0, 0.2, 3.9), (0, 1.9, 0.15), "hollowblock", base=True)
    # window opening with grill (front)
    b.box((4.4, 0.25, 0.08), (0, -1.9, 1.25), "wood_dark", base=True)
    for i in range(12):
        b.cyl(0.015, 1.2, (-2.05 + i * 0.37, -2.0, 1.3), "metal_dark", seg=4)
    b.box((4.2, 0.05, 1.2), (0, -1.75, 1.3), "wood_dark", base=True)  # closed shutter behind the grill
    b.box((0.35, 0.04, 0.25), (1.5, -2.06, 1.55), "label_a", base=True)  # tiny peephole sign
    # awning
    b.box((5.6, 1.6, 0.05), (0, -2.6, 2.4), "corrugated_rust", rot=(-14, 0, 0))
    for x in (-2.6, 2.6):
        b.box((0.08, 0.08, 2.2), (x, -3.3, 0.15), "wood_dark", base=True)
    # roof
    b.box((5.6, 4.6, 0.06), (0, 0, 4.15), "corrugated", rot=(5, 0, 0))
    # store sign board
    b.box((3.6, 0.1, 0.7), (0, -2.05, 3.3), "paint_white_dirty", base=True)
    s = g.part("Sign")
    s.box((3.4, 0.02, 0.55), (0, -2.12, 3.37), "sign_yellow", base=True)
    g.notes["sign"] = (0, -2.14, 3.65)
    # bulb (on), plastic crates of empty bottles, a bench
    bulb = g.part("Bulb")
    bulb.sph(0.08, (0, -2.7, 2.15), "GLOW_WARM", sub=1)
    b.tube([(0, -2.7, 2.6), (0, -2.7, 2.22)], 0.01, "rubber_black", seg=4)
    g.notes["bulb"] = (0, -2.7, 2.15)
    for k, x in enumerate((-1.9, -1.4)):
        b.box((0.45, 0.32, 0.3), (x, -2.5, 0.15 + (0.3 if k == 1 else 0)), "plastic_red" if k else "plastic_blue", base=True)
        for i in range(3):
            b.cyl(0.035, 0.25, (x - 0.13 + i * 0.13, -2.5, 0.45 + (0.3 if k == 1 else 0)), "bottle_cola", seg=5)
    b.box((1.6, 0.35, 0.05), (1.3, -2.5, 0.45), "wood_old", base=True)
    for x in (0.6, 2.0):
        b.box((0.05, 0.3, 0.3), (x, -2.5, 0.15), "wood_dark", base=True)


def _wheel(b, x, y, r=0.42, flat=False):
    b.cyl(r, 0.25, (x, y, r * (0.75 if flat else 1)), "rubber_black", rot=(0, 90, 0), seg=10, base=False)
    b.cyl(r * 0.55, 0.27, (x, y, r * (0.75 if flat else 1)), "rust", rot=(0, 90, 0), seg=8, base=False)


@asset(CAT)
def JeepneyWreck(g):
    """Abandoned passenger jeepney: rusted body, no windshield, flat tyres, faded side panels. Front -Y."""
    b = g.part()
    b.push((0, 0, 0), (0, 2.5, 0))  # sits crooked on its flat tyres
    for y in (-2.0, 1.7):
        _wheel(b, -0.85, y, flat=y > 0)
        _wheel(b, 0.85, y, flat=True)
    b.box((1.8, 5.4, 0.12), (0, 0.1, 0.55), "metal_dark", base=True)  # chassis
    # hood + grille + bumper
    b.box((1.6, 1.4, 0.7), (0, -2.35, 0.65), "rust", base=True)
    b.box((1.5, 0.05, 0.5), (0, -3.07, 0.75), "chrome")
    b.box((1.9, 0.12, 0.12), (0, -3.15, 0.6), "chrome")
    b.box((0.1, 0.1, 0.5), (0.65, -2.9, 1.35), "chrome")  # a lone silver horse post
    for x in (-0.55, 0.55):
        b.cyl(0.11, 0.06, (x, -3.12, 0.95), "glass_dark", rot=(90, 0, 0), seg=8, base=False)
    # cab + passenger body
    b.box((1.9, 3.9, 0.9), (0, 0.85, 0.67), "paint_yellow_dirty", base=True)
    b.box((1.92, 3.9, 0.12), (0, 0.85, 1.1), "paint_red", base=True)  # stripe
    for x in (-0.95, 0.95):
        for k in range(6):
            b.box((0.05, 0.08, 0.75), (x, -0.75 + k * 0.62, 1.57), "rust", base=True)  # window posts
    b.box((2.0, 4.6, 0.08), (0, 0.6, 2.32), "paint_white_dirty", base=True)  # roof
    b.box((2.04, 4.62, 0.2), (0, 0.6, 2.2), "rust", base=True)
    b.box((1.9, 0.08, 0.8), (0, 2.8, 0.67), "rust", base=True)  # rear
    b.box((0.6, 0.6, 0.05), (0, 2.85, 0.2), "metal_dark", base=True)  # rear step
    # benches inside, one torn
    for x in (-0.6, 0.6):
        b.box((0.4, 3.2, 0.1), (x, 1.0, 1.05), "vinyl_seat", base=True)
    pan = g.part("Panel")
    pan.box((0.02, 2.6, 0.3), (-0.97, 1.0, 1.85), "paint_white_dirty")
    b.pop()
    g.notes["panel"] = (-1.0, 1.0, 1.85)


@asset(CAT)
def SedanWreck(g):
    """Boxy old sedan, rusted out, no wheels on one side, on blocks."""
    b = g.part()
    b.push((0, 0, 0), (-4, 0, 0))
    _wheel(b, -0.78, -1.3, 0.33)
    _wheel(b, -0.78, 1.3, 0.33, flat=True)
    b.box((0.4, 0.4, 0.4), (0.78, -1.3, 0), "hollowblock", base=True)
    b.box((0.4, 0.4, 0.4), (0.78, 1.3, 0), "hollowblock", base=True)
    b.box((1.7, 4.2, 0.6), (0, 0, 0.4), "rust", base=True)
    b.box((1.5, 2.0, 0.55), (0, 0.2, 1.0), "paint_blue", base=True)
    b.box((1.45, 0.05, 0.5), (0, -0.82, 1.02), "glass_dark", base=True, rot=(25, 0, 0))
    b.box((1.72, 4.22, 0.08), (0, 0, 0.98), "chrome")
    b.pop()


@asset(CAT)
def Tricycle(g):
    """Parked passenger tricycle with torn canvas (local copy so the lobby is self-contained)."""
    b = g.part()
    _wheel(b, 0.35, -0.75, 0.3)
    _wheel(b, 0.35, 0.7, 0.3)
    _wheel(b, -1.15, 0.35, 0.3)
    b.box((0.25, 1.6, 0.3), (0.35, 0, 0.45), "paint_red", base=True)
    b.box((0.3, 0.6, 0.12), (0.35, 0.2, 0.85), "vinyl_seat", base=True)
    b.cyl(0.02, 0.6, (0.35, -0.75, 0.75), "chrome", rot=(-20, 0, 0), seg=5)
    b.box((0.7, 0.04, 0.04), (0.35, -0.85, 1.32), "chrome")
    b.box((1.1, 1.7, 0.1), (-0.85, 0.1, 0.32), "metal_dark", base=True)
    b.box((0.06, 1.7, 0.7), (-1.38, 0.1, 0.42), "plastic_green", base=True)
    b.box((1.0, 0.06, 0.7), (-0.88, 0.93, 0.42), "plastic_green", base=True)
    b.box((1.0, 0.5, 0.6), (-0.88, -0.6, 0.42), "plastic_green", base=True)
    b.box((0.85, 0.6, 0.12), (-0.88, 0.5, 0.52), "vinyl_seat", base=True)
    for x, y in ((-1.36, -0.8), (-1.36, 0.9), (-0.4, 0.9)):
        b.cyl(0.025, 1.25, (x, y, 0.75), "chrome", seg=5)
    b.box((1.9, 2.0, 0.06), (-0.5, 0.05, 2.0), "plastic_black", base=True)
    b.quad([(-1.4, 0.95, 2.0), (-0.4, 0.95, 2.0), (-0.5, 0.97, 1.3), (-1.35, 0.97, 1.55)], "cloth_black")


# ======================================================================================
# STREET FURNITURE
# ======================================================================================

@asset(CAT)
def UtilityPole(g):
    """Wooden power pole with crossarm, insulators and a transformer can. Wires attach at notes w1..w3."""
    b = g.part()
    b.cyl(0.16, 9.5, (0, 0, 0), "wood_dark", seg=8, r2=0.12)
    b.box((2.2, 0.12, 0.12), (0, 0, 8.6), "wood_dark", base=True)
    for i, x in enumerate((-0.95, 0, 0.95)):
        b.cyl(0.05, 0.16, (x, 0, 8.72), "plastic_white", seg=6)
        g.notes["w%d" % (i + 1)] = (x, 0, 8.9)
    b.cyl(0.3, 0.8, (0, 0.3, 7.0), "metal_gray", seg=10)
    b.box((0.08, 0.3, 0.08), (0, 0.15, 7.4), "metal_dark", base=True)
    b.tube([(0, 0.3, 7.8), (0.3, 0.2, 8.3), (0.95, 0, 8.72)], 0.015, "rubber_black", seg=4)
    # posters stapled on the pole, and a tangle of cables
    b.box((0.25, 0.01, 0.35), (0, -0.17, 2.0), "paper", rot=(0, 4, 0))
    b.box((0.25, 0.01, 0.3), (0.02, -0.15, 2.5), "label_c", rot=(0, -6, 0))
    b.tube([(0, -0.14, 6.0), (0.3, -0.25, 5.6), (-0.2, -0.3, 5.2), (0.15, -0.2, 4.9), (0, -0.14, 4.6)], 0.02, "rubber_black", seg=4)


@asset(CAT)
def StreetLight(g):
    """Concrete post with a curved arm and an old sodium lamp head (lamp at note 'lamp')."""
    b = g.part()
    b.box((0.3, 0.3, 7.0), (0, 0, 0), "concrete_dirty", base=True)
    b.tube([(0, 0, 6.8), (0, -0.6, 7.4), (0, -1.6, 7.6), (0, -2.2, 7.5)], 0.05, "metal_gray", seg=5)
    b.box((0.35, 0.6, 0.18), (0, -2.4, 7.4), "metal_dark", base=True)
    lamp = g.part("Lamp")
    lamp.box((0.28, 0.5, 0.04), (0, -2.4, 7.38), "GLOW_ORANGE", base=True)
    g.notes["lamp"] = (0, -2.4, 7.3)
    b.box((0.3, 0.01, 0.4), (0, -0.16, 1.6), "paper")


@asset(CAT)
def KmPost(g):
    """White kilometre post with a red cap. Text on the 'Face' part."""
    b = g.part()
    b.box((0.35, 0.18, 0.75), (0, 0, 0), "paint_white_dirty", base=True)
    b.box((0.36, 0.19, 0.15), (0, 0, 0.75), "paint_red", base=True)
    f = g.part("Face")
    f.box((0.3, 0.01, 0.4), (0, -0.095, 0.15), "paint_white_dirty", base=True)
    g.notes["face"] = (0, -0.1, 0.4)


@asset(CAT)
def RoadSign(g):
    """Rusty roadside sign on a pipe post. Text on 'Face'."""
    b = g.part()
    b.cyl(0.04, 2.6, (0, 0, 0), "metal_gray", seg=6)
    b.box((1.4, 0.04, 0.8), (0, 0.03, 2.1), "rust", base=True)
    f = g.part("Face")
    f.box((1.3, 0.02, 0.7), (0, -0.01, 2.15), "sign_green", base=True)
    g.notes["face"] = (0, -0.03, 2.5)


@asset(CAT)
def BambooFence(g):
    """4 m bamboo fence segment, a little broken."""
    b = g.part()
    rnd = random.Random(12)
    for i in range(14):
        if i in (6, 7):
            continue
        h = rnd.uniform(1.4, 1.8)
        b.cyl(0.04, h, (-2 + i * 0.3, 0, 0), "bark_banana", seg=5, rot=(rnd.uniform(-4, 4), rnd.uniform(-4, 4), 0))
    for z in (0.5, 1.2):
        b.cyl(0.03, 4.1, (0, -0.05, z), "bark_banana", rot=(0, 90, 0), seg=5, base=False)


@asset(CAT)
def Debris(g):
    """Tyre stack, a rusted drum and sacks: clutter for corners."""
    b = g.part()
    for i in range(3):
        b.cyl(0.38, 0.22, (0, 0, i * 0.22), "rubber_black", seg=10)
        b.cyl(0.18, 0.24, (0, 0, i * 0.22 - 0.01), "plastic_black", seg=8)
    b.cyl(0.3, 0.9, (0.9, 0.2, 0), "rust", seg=10)
    b.cyl(0.3, 0.9, (1.4, -0.3, 0.3), "rust", seg=10, rot=(90, 0, 30), base=False)
    for x, y in ((-0.8, 0.3), (-1.2, -0.2)):
        b.sph(0.32, (x, y, 0.2), "cloth_white", scale=(1.2, 0.8, 0.6))


# ======================================================================================
# HORROR / ATMOSPHERE
# ======================================================================================

@asset(CAT)
def BaleteTree(g):
    """Huge balete (strangler fig): braided trunk, hanging aerial roots, dark crown."""
    b = g.part()
    rnd = random.Random(1947)
    for k in range(9):
        a = k * 40 + rnd.uniform(-10, 10)
        r0 = 1.4 + rnd.uniform(-0.2, 0.3)
        pts, rs = [], []
        for i in range(8):
            t = i / 7
            ang = math.radians(a + t * 120)
            rr = r0 * (1 - 0.65 * t)
            pts.append((math.cos(ang) * rr, math.sin(ang) * rr, t * 9.0))
            rs.append(0.45 - 0.25 * t)
        b.tube(pts, rs, "bark_coconut", seg=6, cap=True)
    b.cyl(1.4, 1.2, (0, 0, 0), "bark_coconut", seg=10, r2=1.0)
    # big limbs
    limbs = []
    for k in range(6):
        a = math.radians(k * 60 + rnd.uniform(-15, 15))
        end = (math.cos(a) * 6.5, math.sin(a) * 6.5, 11 + rnd.uniform(-1, 1.5))
        b.tube([(0, 0, 8.0), (end[0] * 0.5, end[1] * 0.5, 10.5), end], [0.45, 0.3, 0.12], "bark_coconut", seg=6)
        limbs.append(end)
    # crown
    for k in range(14):
        a = rnd.uniform(0, math.tau)
        d = rnd.uniform(1.5, 6.5)
        b.sph(rnd.uniform(2.0, 3.2), (math.cos(a) * d, math.sin(a) * d, rnd.uniform(11, 14)), "leaf_green" if k % 4 else "leaf_dry",
              scale=(1, 1, 0.6), sub=1)
    # aerial roots hanging from the limbs
    for k in range(26):
        li = limbs[k % len(limbs)]
        t = rnd.uniform(0.35, 0.95)
        top = (li[0] * t, li[1] * t, 9.5 + 1.5 * t)
        bottom = top[2] - rnd.uniform(3.5, 9.0)
        sway = (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3))
        b.tube([top, (top[0] + sway[0], top[1] + sway[1], (top[2] + bottom) / 2), (top[0], top[1], max(bottom, 0.3))],
               0.04, "bark_coconut", seg=4)


@asset(CAT)
def RoadsideShrine(g):
    """Small concrete grotto with a veiled figure, candles and wilted flowers. Front -Y."""
    b = g.part()
    b.box((1.2, 0.8, 0.8), (0, 0, 0), "concrete_dirty", base=True)
    b.box((1.0, 0.7, 1.1), (0, 0.05, 0.8), "wall_cream", base=True)
    b.box((0.7, 0.05, 0.85), (0, -0.31, 0.88), "concrete_dark", base=True)  # niche
    b.prism([(-0.6, 0), (0.6, 0), (0, 0.45)], 0.8, (0, 0.05, 1.9), "paint_red")
    b.cyl(0.12, 0.5, (0, -0.1, 0.9), "cloth_white", seg=7, r2=0.06)
    b.sph(0.07, (0, -0.1, 1.45), "skin")
    b.cyl(0.09, 0.25, (0, -0.1, 1.42), "cloth_black", seg=7, r2=0.05)  # veil
    candles = g.part("Flames")
    for i, x in enumerate((-0.45, -0.25, 0.3, 0.45)):
        h = 0.08 + 0.05 * (i % 3)
        b.cyl(0.03, h, (x, -0.35, 0.8), "candle_wax", seg=6)
        candles.sph(0.022, (x, -0.35, 0.8 + h + 0.03), "GLOW_WARM", scale=(1, 1, 1.6), sub=1)
    g.notes["flame"] = (0, -0.35, 0.95)
    b.cyl(0.06, 0.2, (0.2, -0.32, 0.8), "bottle_clear", seg=6)
    b.sph(0.06, (0.2, -0.32, 1.05), "leaf_dry", scale=(1, 1, 0.7))


@asset(CAT)
def Watcher(g):
    """A tall, too-thin figure in a long dark dress, hair covering the face. Shown far away, only briefly."""
    b = g.part()
    b.cyl(0.32, 1.7, (0, 0, 0), "cloth_black", seg=8, r2=0.15)
    b.cyl(0.15, 0.55, (0, 0, 1.7), "cloth_black", seg=7, r2=0.12)
    b.sph(0.13, (0, 0, 2.42), "skin", scale=(0.9, 0.95, 1.15))
    b.cyl(0.17, 0.95, (0, 0.03, 1.6), "hair_black", seg=8, r2=0.12)  # long hair, front and back
    b.box((0.2, 0.06, 0.7), (0, -0.12, 1.75), "hair_black", base=True)
    for x in (-0.2, 0.2):
        b.tube([(x, 0, 2.15), (x * 1.3, 0, 1.6), (x * 1.25, -0.05, 1.05)], 0.035, "skin", seg=4, cap=True)


# ======================================================================================
# TREES (lobby copies of the station's palm, plus a darker banana clump)
# ======================================================================================

@asset(CAT)
def CoconutA(g):
    _coconut(g.part(), 9.0, 1.2, 11)


@asset(CAT)
def CoconutB(g):
    _coconut(g.part(), 11.0, -0.8, 12)


@asset(CAT)
def BananaClump(g):
    b = g.part()
    rnd = random.Random(31)
    for k, (ox, oy, h) in enumerate(((0, 0, 2.6), (0.5, 0.25, 1.8), (-0.35, 0.4, 1.3), (0.2, -0.45, 2.0))):
        b.cyl(0.13 if k == 0 else 0.09, h, (ox, oy, 0), "bark_banana", seg=6, r2=0.08)
        n = 6 if k == 0 else 4
        for i in range(n):
            b.frond((ox, oy, h), i * (360 / n) + rnd.uniform(-20, 20), rnd.uniform(20, 50), rnd.uniform(1.4, 2.1),
                    0.34, rnd.uniform(0.7, 1.2), "leaf_green" if rnd.random() > 0.3 else "leaf_dry", segs=5, zig=False)
        b.frond((ox, oy, h * 0.85), rnd.uniform(0, 360), -75, 1.3, 0.25, 0.1, "leaf_dry", segs=3, zig=False)
