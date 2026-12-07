"""HATINGGABI - Blender low-poly modeling library.

Core pieces:
  * A procedural 512x512 texture ATLAS (8x8 cells of 64px). Every opaque surface in the
    game samples one cell of this atlas, so every mesh uses ONE material (HG_Atlas).
    That keeps draw calls low in Roblox and gives the muddy PS1 look.
  * Special non-atlas materials: GLASS and GLOW_* (emissive). Faces using these are split
    into separate objects named <Part>_Glass / <Part>_Glow<Color> so Roblox can turn them
    into transparent glass or Neon parts.
  * Builder: a tiny bmesh-based modeling API (box, cyl, sphere, tube, quad, prism, frond).
  * Group: one game asset (e.g. "FuelPump"), made of one or more Builders ("parts").
    Separate parts exist for interactive pieces (doors, nozzles, screens...).

Units: metres. Asset origin = ground-level centre. Asset FRONT faces -Y.
"""
import math
import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, Euler

ATLAS_SIZE = 512
CELL = 64
GRID = ATLAS_SIZE // CELL
TILE_M = 1.2  # metres of surface covered by one atlas cell (non-fit cells)

# (name, kind, colour1, colour2)
CELLS = [
    ("concrete_dirty", "grime", (150, 148, 138), None),
    ("concrete_dark", "grime", (92, 92, 88), None),
    ("paint_white_dirty", "grime", (200, 198, 186), None),
    ("paint_orange", "grime", (214, 108, 34), None),
    ("paint_red", "grime", (160, 38, 34), None),
    ("metal_gray", "noise", (120, 122, 125), None),
    ("metal_dark", "noise", (55, 57, 60), None),
    ("rust", "rust", (118, 72, 46), None),
    ("plastic_white", "noise", (212, 210, 200), None),
    ("plastic_red", "noise", (168, 40, 38), None),
    ("plastic_blue", "noise", (42, 78, 140), None),
    ("plastic_green", "noise", (52, 112, 62), None),
    ("plastic_black", "noise", (30, 30, 32), None),
    ("rubber_black", "noise", (22, 22, 22), None),
    ("wood_old", "wood", (112, 82, 52), None),
    ("wood_dark", "wood", (68, 48, 34), None),
    ("wall_green", "grime", (110, 136, 106), None),
    ("wall_cream", "grime", (200, 186, 150), None),
    ("tile_floor", "tile", (176, 170, 156), None),
    ("tile_restroom", "tile", (150, 166, 158), None),
    ("corrugated", "corrugated", (128, 128, 120), None),
    ("corrugated_rust", "corrugated_rust", (132, 92, 62), None),
    ("hazard_rw", "hazard", (170, 40, 36), (215, 212, 200)),
    ("hazard_yb", "hazard", (214, 180, 40), (30, 30, 30)),
    ("leaf_green", "leaf", (52, 84, 38), None),
    ("leaf_dry", "leaf", (118, 100, 56), None),
    ("bark_coconut", "bark", (96, 82, 62), None),
    ("bark_banana", "bark_banana", (84, 96, 54), None),
    ("dirt", "dirt", (86, 70, 50), None),
    ("grass_dark", "grass", (46, 64, 36), None),
    ("label_a", "label", (198, 48, 40), (232, 202, 62)),
    ("label_b", "label", (40, 90, 170), (230, 230, 220)),
    ("label_c", "label", (230, 180, 40), (160, 40, 30)),
    ("label_d", "label", (60, 140, 70), (232, 222, 192)),
    ("label_e", "label", (122, 50, 132), (232, 202, 62)),
    ("label_f", "label", (222, 120, 40), (40, 40, 40)),
    ("bottle_cola", "noise", (48, 26, 20), None),
    ("bottle_clear", "noise", (150, 172, 160), None),
    ("skin", "noise", (172, 128, 94), None),
    ("cloth_red", "cloth", (138, 30, 30), None),
    ("cloth_gold", "cloth", (190, 150, 62), None),
    ("cloth_white", "cloth", (210, 206, 192), None),
    ("cloth_black", "cloth", (24, 24, 24), None),
    ("screen_dark", "screen", (22, 32, 30), None),
    ("paper", "paper", (212, 202, 172), None),
    ("photo", "photo", (150, 120, 84), None),
    ("cardboard", "noise", (160, 126, 82), None),
    ("chrome", "chrome", (172, 174, 178), None),
    ("asphalt", "noise", (50, 50, 52), None),
    ("glass_dark", "noise", (36, 50, 50), None),
    ("candle_wax", "noise", (226, 216, 180), None),
    ("vinyl_seat", "noise", (62, 30, 26), None),
    ("sign_yellow", "grime", (220, 190, 42), None),
    ("sign_green", "grime", (30, 100, 62), None),
    ("sign_blue", "grime", (32, 62, 130), None),
    ("cloth_plaid", "plaid", (120, 40, 34), (40, 30, 30)),
    ("paint_blue", "grime", (44, 74, 150), None),
    ("paint_yellow_dirty", "grime", (200, 170, 60), None),
    ("hollowblock", "cmu", (142, 140, 130), None),
    ("paint_black", "grime", (36, 36, 36), None),
    ("hair_black", "hair", (16, 15, 14), None),
    ("wall_pink", "grime", (186, 148, 146), None),
    ("mirror_broken", "mirror", (130, 140, 140), None),
    ("gold", "chrome", (182, 142, 52), None),
]
assert len(CELLS) <= GRID * GRID
CELL_INDEX = {c[0]: i for i, c in enumerate(CELLS)}
FIT_KINDS = {"label", "paper", "photo", "mirror", "screen"}

# Special (non-atlas) surfaces -> (object suffix, linear rgb, is_glow)
SPECIAL = {
    "GLASS": ("Glass", (0.10, 0.14, 0.13), False),
    "GLOW_WHITE": ("GlowWhite", (0.85, 0.92, 1.0), True),
    "GLOW_WARM": ("GlowWarm", (1.0, 0.62, 0.25), True),
    "GLOW_ORANGE": ("GlowOrange", (1.0, 0.35, 0.05), True),
    "GLOW_RED": ("GlowRed", (0.9, 0.05, 0.03), True),
    "GLOW_YELLOW": ("GlowYellow", (1.0, 0.8, 0.25), True),
    "GLOW_GREEN": ("GlowGreen", (0.2, 0.9, 0.35), True),
    "GLOW_CYAN": ("GlowCyan", (0.4, 0.9, 1.0), True),
}
SPECIAL_KEYS = list(SPECIAL)


def mat_id(name):
    if name in CELL_INDEX:
        return CELL_INDEX[name]
    if name in SPECIAL:
        return 1000 + SPECIAL_KEYS.index(name)
    raise KeyError("Unknown material cell: " + name)


# --------------------------------------------------------------------------------------
# Atlas texture generation (numpy)
# --------------------------------------------------------------------------------------

def _vnoise(n, res, rng):
    g = rng.random((res + 1, res + 1))
    x = np.arange(n) * res / n
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    a = g[np.ix_(i, i)]
    b = g[np.ix_(i, i + 1)]
    c = g[np.ix_(i + 1, i)]
    d = g[np.ix_(i + 1, i + 1)]
    fy = f[:, None]
    fx = f[None, :]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def _fbm(n, rng, octaves=(4, 8, 16, 32), weights=(0.45, 0.25, 0.18, 0.12)):
    out = np.zeros((n, n))
    for r, w in zip(octaves, weights):
        out += _vnoise(n, r, rng) * w
    return out


def _cell_image(kind, c1, c2, rng):
    N = CELL
    base = np.array(c1, dtype=float) / 255.0
    alt = np.array(c2 if c2 else c1, dtype=float) / 255.0
    n = _fbm(N, rng)
    hf = rng.random((N, N))
    yy, xx = np.mgrid[0:N, 0:N] / float(N)  # yy = v (row 0 = bottom)
    img = np.ones((N, N, 3)) * base
    k = 1.0

    if kind == "noise":
        k = 0.86 + 0.26 * n + 0.06 * hf
    elif kind == "grime":
        cols = rng.random(N) ** 5
        streak = cols[None, :] * np.clip(yy * 1.3 - 0.2, 0, 1)
        bottom = np.clip((0.18 - yy) / 0.18, 0, 1)
        k = (0.84 + 0.28 * n + 0.05 * hf) * (1 - 0.45 * streak) * (1 - 0.35 * bottom * (0.5 + n))
    elif kind == "rust":
        k = 0.8 + 0.3 * n
        m = (_fbm(N, rng) > 0.52)[..., None]
        img = np.where(m, np.array([0.38, 0.2, 0.11]), img)
        k = k * (0.9 + 0.15 * hf)
    elif kind == "wood":
        grain = 0.5 + 0.5 * np.sin(yy * 70 + n * 10)
        gaps = ((yy * N) % 16 < 1.2).astype(float)
        k = (0.78 + 0.25 * grain + 0.1 * n) * (1 - 0.45 * gaps)
    elif kind == "tile":
        grout = (((xx * N) % 16 < 1.1) | ((yy * N) % 16 < 1.1)).astype(float)
        k = (0.88 + 0.2 * n + 0.04 * hf) * (1 - 0.35 * grout)
        dirt = np.clip(_fbm(N, rng) - 0.45, 0, 1) * 1.6
        k = k * (1 - dirt * 0.5)
    elif kind == "cmu":
        row = (yy * N / 16).astype(int)
        off = (row % 2) * 16
        mortar = (((yy * N) % 16 < 1.5) | (((xx * N + off) % 32) < 1.5)).astype(float)
        k = (0.85 + 0.25 * n + 0.08 * hf) * (1 - 0.3 * mortar)
    elif kind == "corrugated":
        k = (0.72 + 0.28 * (0.5 + 0.5 * np.sin(xx * N * 0.78))) * (0.85 + 0.25 * n)
    elif kind == "corrugated_rust":
        k = (0.72 + 0.28 * (0.5 + 0.5 * np.sin(xx * N * 0.78))) * (0.8 + 0.3 * n)
        m = (_fbm(N, rng) > 0.5)[..., None]
        img = np.where(m, np.array([0.36, 0.19, 0.1]), np.array([0.5, 0.5, 0.47]))
    elif kind == "hazard":
        s = (((xx + yy) * 4) % 1.0) < 0.5
        img = np.where(s[..., None], base, alt)
        k = 0.85 + 0.25 * n
    elif kind == "leaf":
        vein = np.clip(1 - np.abs(xx - 0.5) / 0.03, 0, 1)
        side = 0.5 + 0.5 * np.sin((yy * 2 + np.abs(xx - 0.5)) * 40)
        k = (0.75 + 0.3 * n + 0.1 * side) * (1 + 0.4 * vein)
    elif kind == "bark":
        rings = ((yy * N) % 6 < 1.4).astype(float)
        k = (0.8 + 0.3 * n + 0.1 * hf) * (1 - 0.4 * rings)
    elif kind == "bark_banana":
        stripes = 0.5 + 0.5 * np.sin(xx * N * 0.6 + n * 4)
        k = (0.75 + 0.2 * stripes + 0.2 * n)
        m = (_fbm(N, rng) > 0.55)[..., None]
        img = np.where(m, np.array([0.33, 0.27, 0.16]), img)
    elif kind == "dirt":
        k = 0.7 + 0.45 * n + 0.2 * hf
    elif kind == "grass":
        blades = 0.5 + 0.5 * np.sin(xx * N * 1.7 + n * 12)
        k = (0.6 + 0.35 * n + 0.25 * blades * yy)
    elif kind == "label":
        band = ((yy > 0.32) & (yy < 0.62))[..., None]
        img = np.where(band, alt, base)
        cap = (yy > 0.86)[..., None]
        img = np.where(cap, base * 0.6, img)
        blob = ((xx - 0.5) ** 2 / 0.06 + (yy - 0.47) ** 2 / 0.012) < 1
        img = np.where(blob[..., None], base * 0.7 + 0.1, img)
        k = 0.9 + 0.15 * n
    elif kind == "cloth":
        weave = 0.5 + 0.5 * np.sin(xx * N * 3) * np.sin(yy * N * 3)
        k = 0.82 + 0.22 * n + 0.06 * weave
    elif kind == "plaid":
        a = ((xx * N) % 16 < 5)
        b = ((yy * N) % 16 < 5)
        img = np.where((a | b)[..., None], alt, base)
        img = np.where((a & b)[..., None], alt * 0.6, img)
        k = 0.85 + 0.25 * n
    elif kind == "hair":
        k = 0.7 + 0.5 * (0.5 + 0.5 * np.sin(xx * N * 2.3 + n * 6))
    elif kind == "screen":
        scan = ((yy * N) % 2 < 1).astype(float)
        k = (0.8 + 0.4 * n) * (1 - 0.3 * scan)
    elif kind == "paper":
        lines = ((yy * N) % 6 < 1) & (hf > 0.35) & (xx > 0.1) & (xx < 0.9) & (yy < 0.88)
        k = (0.9 + 0.12 * n) * (1 - 0.55 * lines)
    elif kind == "photo":
        head = ((xx - 0.5) ** 2 / 0.025 + (yy - 0.6) ** 2 / 0.04) < 1
        body = ((xx - 0.5) ** 2 / 0.09 + (yy - 0.08) ** 2 / 0.09) < 1
        vign = 1 - np.clip(((xx - 0.5) ** 2 + (yy - 0.5) ** 2) * 2.2, 0, 0.7)
        k = (0.85 + 0.25 * n) * vign * np.where(head | body, 0.35, 1.0)
    elif kind == "mirror":
        k = 0.75 + 0.3 * yy + 0.1 * n
        cx, cy = 0.42, 0.58
        ang = np.arctan2(yy - cy, xx - cx)
        crack = np.zeros((N, N), dtype=bool)
        for a0 in rng.random(9) * 2 * math.pi:
            crack |= (np.abs(((ang - a0 + math.pi) % (2 * math.pi)) - math.pi) < 0.035)
        k = np.where(crack, 0.25, k)
    elif kind == "chrome":
        k = 0.7 + 0.35 * (0.5 + 0.5 * np.sin(xx * 9 + n * 2)) + 0.05 * hf

    img = img * (k[..., None] if np.ndim(k) else k)
    return np.clip(img, 0, 1)


def build_atlas(seed=1993):
    rng = np.random.default_rng(seed)
    atlas = np.zeros((ATLAS_SIZE, ATLAS_SIZE, 3))
    for i, (name, kind, c1, c2) in enumerate(CELLS):
        cx, cy = i % GRID, i // GRID
        atlas[cy * CELL:(cy + 1) * CELL, cx * CELL:(cx + 1) * CELL] = _cell_image(kind, c1, c2, rng)
    # Analog grade: slight desaturation, yellow-green tint, posterise + dither (PS1 feel)
    gray = atlas.mean(axis=2, keepdims=True)
    atlas = atlas * 0.82 + gray * 0.18
    atlas = atlas * np.array([1.0, 0.98, 0.86])
    levels = 28.0
    atlas = np.floor(atlas * levels + rng.random(atlas.shape[:2])[..., None] * 0.9) / levels
    atlas = np.clip(atlas, 0, 1)
    return atlas


def save_atlas_image(path):
    atlas = build_atlas()
    rgba = np.ones((ATLAS_SIZE, ATLAS_SIZE, 4), dtype=np.float32)
    rgba[..., :3] = atlas
    img = bpy.data.images.get("HG_Atlas") or bpy.data.images.new("HG_Atlas", ATLAS_SIZE, ATLAS_SIZE, alpha=False)
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


# --------------------------------------------------------------------------------------
# Materials
# --------------------------------------------------------------------------------------

def make_materials(atlas_img):
    mats = {}
    m = bpy.data.materials.new("HG_Atlas")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = atlas_img
    tex.interpolation = "Closest"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.95
    m.use_fake_user = True
    mats["ATLAS"] = m
    for key, (suffix, rgb, glow) in SPECIAL.items():
        mm = bpy.data.materials.new("HG_" + suffix)
        mm.use_nodes = True
        b = mm.node_tree.nodes.get("Principled BSDF")
        b.inputs["Base Color"].default_value = (*rgb, 1.0)
        if glow:
            b.inputs["Emission Color"].default_value = (*rgb, 1.0)
            b.inputs["Emission Strength"].default_value = 4.0
        else:
            b.inputs["Alpha"].default_value = 0.35
            b.inputs["Roughness"].default_value = 0.1
            try:
                mm.surface_render_method = "BLENDED"
            except Exception:
                pass
        mm.use_fake_user = True
        mats[key] = mm
    return mats


# --------------------------------------------------------------------------------------
# Builder
# --------------------------------------------------------------------------------------

def mk(loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    if isinstance(scale, (int, float)):
        scale = (scale, scale, scale)
    return (Matrix.Translation(Vector(loc))
            @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
            @ Matrix.Diagonal((*scale, 1.0)))


class Builder:
    def __init__(self, name, origin=(0, 0, 0)):
        self.name = name
        self.origin = Vector(origin)
        self.bm = bmesh.new()
        self.lay = self.bm.faces.layers.int.new("cell")
        self.stack = [Matrix.Identity(4)]

    # transform stack ------------------------------------------------------------
    @property
    def M(self):
        return self.stack[-1]

    def push(self, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
        self.stack.append(self.M @ mk(loc, rot, scale))

    def pop(self):
        self.stack.pop()

    def _tag(self, faces, mat):
        mid = mat_id(mat)
        for f in faces:
            f[self.lay] = mid
        return faces

    def _add(self, res, mat, local):
        verts = res["verts"]
        bmesh.ops.transform(self.bm, matrix=self.M @ local, verts=verts)
        faces = {f for v in verts for f in v.link_faces}
        return self._tag(faces, mat)

    # primitives ------------------------------------------------------------------
    def box(self, size, loc=(0, 0, 0), mat="concrete_dirty", rot=(0, 0, 0), base=False):
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        lift = Matrix.Translation((0, 0, size[2] / 2 if base else 0))
        local = mk(loc, rot) @ lift @ Matrix.Diagonal((*size, 1.0))
        return self._add(r, mat, local)

    def cyl(self, r, h, loc=(0, 0, 0), mat="metal_gray", rot=(0, 0, 0), seg=8, r2=None, base=True, cap=True):
        res = bmesh.ops.create_cone(self.bm, cap_ends=cap, cap_tris=False, segments=seg,
                                    radius1=r, radius2=(r if r2 is None else r2), depth=h)
        local = mk(loc, rot) @ Matrix.Translation((0, 0, h / 2 if base else 0))
        return self._add(res, mat, local)

    def sph(self, r, loc=(0, 0, 0), mat="leaf_green", scale=(1, 1, 1), sub=1, rot=(0, 0, 0)):
        res = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=r)
        local = mk(loc, rot) @ Matrix.Diagonal((*scale, 1.0))
        return self._add(res, mat, local)

    def tube(self, pts, r, mat="rubber_black", seg=6, cap=False):
        pts = [Vector(p) for p in pts]
        n = len(pts)
        rs = list(r) if isinstance(r, (list, tuple)) else [r] * n
        rings = []
        prev_a = None
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
            if prev_a is None:
                up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
                a = t.cross(up).normalized()
            else:
                a = (prev_a - t * prev_a.dot(t)).normalized()
            prev_a = a
            b = t.cross(a).normalized()
            ring = []
            for k in range(seg):
                ang = 2 * math.pi * k / seg
                ring.append(self.bm.verts.new(self.M @ (p + (a * math.cos(ang) + b * math.sin(ang)) * rs[i])))
            rings.append(ring)
        faces = []
        for i in range(n - 1):
            for k in range(seg):
                q = (rings[i][k], rings[i][(k + 1) % seg], rings[i + 1][(k + 1) % seg], rings[i + 1][k])
                faces.append(self.bm.faces.new(q))
        if cap:
            faces.append(self.bm.faces.new(list(reversed(rings[0]))))
            faces.append(self.bm.faces.new(rings[-1]))
        # make winding point outward
        self.bm.normal_update()
        f0 = faces[0]
        c_ring = sum((v.co for v in rings[0]), Vector()) / seg
        if f0.normal.dot(f0.calc_center_median() - c_ring) < 0:
            for f in faces:
                f.normal_flip()
        return self._tag(faces, mat)

    def quad(self, pts, mat="leaf_green", double=True):
        faces = []
        vs = [self.bm.verts.new(self.M @ Vector(p)) for p in pts]
        faces.append(self.bm.faces.new(vs))
        if double:
            vs2 = [self.bm.verts.new(self.M @ Vector(p)) for p in reversed(pts)]
            faces.append(self.bm.faces.new(vs2))
        return self._tag(faces, mat)

    def prism(self, profile, length, loc=(0, 0, 0), mat="concrete_dirty", rot=(0, 0, 0)):
        """Extrude a closed 2D profile [(x,z),...] (counter-clockwise) along local Y, centred."""
        L = mk(loc, rot)
        front = [self.bm.verts.new(self.M @ L @ Vector((x, -length / 2, z))) for x, z in profile]
        back = [self.bm.verts.new(self.M @ L @ Vector((x, length / 2, z))) for x, z in profile]
        faces = [self.bm.faces.new(list(reversed(front))), self.bm.faces.new(back)]
        n = len(profile)
        for i in range(n):
            j = (i + 1) % n
            faces.append(self.bm.faces.new((front[i], front[j], back[j], back[i])))
        self.bm.normal_update()
        cen = sum((v.co for v in front + back), Vector()) / (2 * n)
        for f in faces:
            if f.normal.dot(f.calc_center_median() - cen) < 0:
                f.normal_flip()
        return self._tag(faces, mat)

    def frond(self, base, yaw, pitch, length, width, droop, mat="leaf_green", segs=7, zig=True):
        """Palm/banana style leaf strip, V-shaped cross-section, double sided."""
        base = Vector(base)
        d = Vector((math.cos(math.radians(yaw)), math.sin(math.radians(yaw)), 0))
        side = Vector((-d.y, d.x, 0))
        cp = math.cos(math.radians(pitch))
        sp = math.sin(math.radians(pitch))
        cen, lef, rig = [], [], []
        for i in range(segs + 1):
            t = i / segs
            p = base + d * (length * t * cp) + Vector((0, 0, length * t * sp - droop * t * t))
            w = width * (0.25 + 0.75 * math.sin(math.pi * min(t * 1.15, 1.0))) * (1 - 0.35 * t)
            if zig and i % 2 == 1:
                w *= 0.6
            cen.append(p)
            lef.append(p + side * w + Vector((0, 0, -w * 0.45)))
            rig.append(p - side * w + Vector((0, 0, -w * 0.45)))
        for i in range(segs):
            self.quad([cen[i], lef[i], lef[i + 1], cen[i + 1]], mat)
            self.quad([cen[i], cen[i + 1], rig[i + 1], rig[i]], mat)

    # output ----------------------------------------------------------------------
    def bounds(self):
        if not self.bm.verts:
            return None
        xs = [v.co.x for v in self.bm.verts]
        ys = [v.co.y for v in self.bm.verts]
        zs = [v.co.z for v in self.bm.verts]
        return (Vector((min(xs), min(ys), min(zs))) + self.origin,
                Vector((max(xs), max(ys), max(zs))) + self.origin)

    def finalize(self, collection, mats, location):
        """Split by surface class and create Blender objects. Returns list of objects."""
        objs = []
        self.bm.normal_update()
        ids = {f[self.lay] for f in self.bm.faces}
        classes = []
        if any(i < 1000 for i in ids):
            classes.append(("ATLAS", lambda i: i < 1000, self.name))
        for k, key in enumerate(SPECIAL_KEYS):
            if 1000 + k in ids:
                classes.append((key, (lambda kk: (lambda i: i == 1000 + kk))(k),
                                self.name + "_" + SPECIAL[key][0]))
        for key, pred, objname in classes:
            bm = self.bm.copy()
            lay = bm.faces.layers.int.get("cell")
            dead = [f for f in bm.faces if not pred(f[lay])]
            bmesh.ops.delete(bm, geom=dead, context="FACES")
            loose = [v for v in bm.verts if not v.link_faces]
            bmesh.ops.delete(bm, geom=loose, context="VERTS")
            _compute_uvs(bm, lay)
            me = bpy.data.meshes.new(objname)
            bm.to_mesh(me)
            bm.free()
            me.materials.append(mats[key])
            ob = bpy.data.objects.new(objname, me)
            ob.location = location
            collection.objects.link(ob)
            objs.append(ob)
        return objs


def _compute_uvs(bm, lay):
    uvl = bm.loops.layers.uv.verify()
    bm.normal_update()
    for f in bm.faces:
        cid = f[lay]
        if cid >= 1000:
            for l in f.loops:
                l[uvl].uv = (0.5, 0.5)
            continue
        nrm = f.normal
        ax = max(range(3), key=lambda i: abs(nrm[i]))
        ia, ib = {0: (1, 2), 1: (0, 2), 2: (0, 1)}[ax]
        pts = [(l.vert.co[ia], l.vert.co[ib]) for l in f.loops]
        amin = min(p[0] for p in pts)
        bmin = min(p[1] for p in pts)
        ea = max(p[0] for p in pts) - amin
        eb = max(p[1] for p in pts) - bmin
        kind = CELLS[cid][1]
        if kind in FIT_KINDS:
            sa, sb = 1.0 / max(ea, 1e-4), 1.0 / max(eb, 1e-4)
        else:
            s = 1.0 / max(TILE_M, ea, eb)
            sa = sb = s
        # mirror U on faces whose normal points along the negative of the "other" axis so text/labels read correctly
        flip = (ax == 0 and nrm[0] < 0) or (ax == 1 and nrm[1] > 0)
        cx, cy = cid % GRID, cid // GRID
        pad = 2
        span = CELL - 2 * pad
        for l, (a, b) in zip(f.loops, pts):
            u = (a - amin) * sa
            v = (b - bmin) * sb
            if flip:
                u = (ea * sa) - u
            l[uvl].uv = ((cx * CELL + pad + u * span) / ATLAS_SIZE,
                         (cy * CELL + pad + v * span) / ATLAS_SIZE)


# --------------------------------------------------------------------------------------
# Groups (assets) and registry
# --------------------------------------------------------------------------------------

REGISTRY = []  # (category, function)


def asset(category):
    def deco(fn):
        REGISTRY.append((category, fn))
        return fn
    return deco


class Group:
    def __init__(self, name, category):
        self.name = name
        self.category = category
        self.parts = []
        self.notes = {}

    def part(self, suffix="", origin=(0, 0, 0)):
        b = Builder(self.name + ("_" + suffix if suffix else ""), origin)
        self.parts.append(b)
        return b

    def bounds(self):
        bs = [p.bounds() for p in self.parts if p.bounds()]
        lo = Vector((min(b[0].x for b in bs), min(b[0].y for b in bs), min(b[0].z for b in bs)))
        hi = Vector((max(b[1].x for b in bs), max(b[1].y for b in bs), max(b[1].z for b in bs)))
        return lo, hi
