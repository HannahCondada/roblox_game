"""JATOT - sculpting toolkit for the Guard's anomalies (used by entity_assets.py / build_entities.py).

A creature is a signed distance field split into named layers (skin, hair, cloth, teeth, eye...). From that field we get
  * the mesh       (OpenVDB polygonizes a fine grid for the head and a coarser one for the body, then Decimate)
  * the textures   (every texel is projected back onto the field: colour, occlusion, normal and roughness are exact)
  * the skinning   (weights from the distance to each bone)
Metres, Z up, the creature faces -Y and its left hand is on +X. No external models or images are used.
"""
import json
import math
import os

import bmesh
import bpy
import numpy as np
import openvdb
from mathutils import Vector

F = np.float32


# ---------------------------------------------------------------- maths
def V(*a):
    return np.array(a, dtype=F)


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def smax(a, b, k):
    return -smin(-a, -b, k)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    if np.ndim(t) == 1 and np.ndim(a + b) >= 1 and (np.shape(a)[-1:] == (3,) or np.shape(b)[-1:] == (3,)):
        t = t[:, None]
    return a * (1 - t) + b * t


def sphere(P, c, r):
    return np.linalg.norm(P - V(*c), axis=1) - r


def ellipsoid(P, c, r):
    q = P - V(*c)
    r = V(*r)
    k0 = np.linalg.norm(q / r, axis=1)
    k1 = np.linalg.norm(q / (r * r), axis=1)
    return np.where(k1 < 1e-9, -r.min(), k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)).astype(F)


def cone(P, a, b, ra, rb=None):
    """capsule whose radius goes from ra to rb"""
    rb = ra if rb is None else rb
    a, b = V(*a), V(*b)
    ab = b - a
    t = np.clip((P - a) @ ab / max(float(ab @ ab), 1e-12), 0, 1)
    d = np.linalg.norm(P - a - t[:, None] * ab, axis=1)
    return (d - (ra + (rb - ra) * t)).astype(F)


def chain(P, pts, radii, k=0.0):
    d = None
    for i in range(len(pts) - 1):
        c = cone(P, pts[i], pts[i + 1], radii[i], radii[i + 1])
        d = c if d is None else smin(d, c, k)
    return d


def box(P, c, h, r=0.0):
    q = np.abs(P - V(*c)) - V(*h) + r
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r


def mirror(P):
    Q = P.copy()
    Q[:, 0] = np.abs(Q[:, 0])
    return Q


_lat = np.random.default_rng(4747).random((64, 64, 64)).astype(F)


def noise(P, f, seed=0):
    """value noise 0..1"""
    q = P * F(f) + F(seed * 17.31 + 100)
    i = np.floor(q).astype(np.int32)
    t = q - i
    t = t * t * (3 - 2 * t)
    i &= 63
    j = (i + 1) & 63
    x0, y0, z0 = i.T
    x1, y1, z1 = j.T
    tx, ty, tz = t.T
    a = _lat[x0, y0, z0] * (1 - tx) + _lat[x1, y0, z0] * tx
    b = _lat[x0, y1, z0] * (1 - tx) + _lat[x1, y1, z0] * tx
    c = _lat[x0, y0, z1] * (1 - tx) + _lat[x1, y0, z1] * tx
    d = _lat[x0, y1, z1] * (1 - tx) + _lat[x1, y1, z1] * tx
    return ((a * (1 - ty) + b * ty) * (1 - tz) + (c * (1 - ty) + d * ty) * tz).astype(F)


def fbm(P, f, oct=4, seed=0):
    s, a, n = 0.0, 0.5, 0.0
    for o in range(oct):
        s = s + a * noise(P, f * 2 ** o, seed + o)
        n += a
        a *= 0.5
    return s / n


def ridge(P, f, seed=0, sharp=8):
    """thin branching lines (veins, cracks) 0..1"""
    return (1 - np.abs(2 * fbm(P, f, 3, seed) - 1)) ** (sharp * 4)


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], dtype=F)


# ---------------------------------------------------------------- field -> mesh
def total(layers):
    d = None
    for _, l in layers:
        d = l if d is None else np.minimum(d, l)
    return d


def evalf(fn, P, chunk=400000):
    return np.concatenate([fn(P[i:i + chunk]) for i in range(0, len(P), chunk)])


def polygonize(fn, lo, hi, vox):
    lo, hi = V(*lo), V(*hi)
    C = 4
    n = (np.ceil((hi - lo) / (vox * C)).astype(int) + 1)
    ax = [lo[i] + np.arange(n[i]) * vox * C for i in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3).astype(F)
    coarse = evalf(fn, G).reshape(n)
    fine = np.repeat(np.repeat(np.repeat(coarse, C, 0), C, 1), C, 2)
    near = np.abs(coarse) < vox * C * 2.6
    idx = np.argwhere(near)
    off = np.stack(np.meshgrid(*[np.arange(C)] * 3, indexing="ij"), -1).reshape(-1, 3)
    cells = (idx[:, None, :] * C + off[None]).reshape(-1, 3)
    P = lo + cells.astype(F) * vox
    fine[cells[:, 0], cells[:, 1], cells[:, 2]] = evalf(fn, P)
    band = vox * 3
    fine = np.clip(fine, -band, band).astype(F)
    g = openvdb.FloatGrid(band)
    g.copyFromArray(fine)
    g.transform = openvdb.createLinearTransform(voxelSize=vox)
    pts, quads = g.convertToQuads(isovalue=0.0)
    return np.asarray(pts, dtype=F) + lo, np.asarray(quads)


def to_object(name, pts, faces, tris=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(map(float, p)) for p in pts], [], [tuple(map(int, f)) for f in faces])
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if tris:  # drop crumbs the grid left behind
        seen, small = set(), []
        for f in bm.faces:
            if f in seen:
                continue
            isl, st = [], [f]
            seen.add(f)
            while st:
                g = st.pop()
                isl.append(g)
                for e in g.edges:
                    for h in e.link_faces:
                        if h not in seen:
                            seen.add(h)
                            st.append(h)
            if len(isl) < 40:
                small += isl
        bmesh.ops.delete(bm, geom=small, context="FACES")
    bm.to_mesh(me)
    bm.free()
    if tris:
        me.calc_loop_triangles()
        n = len(me.loop_triangles)
        if n > tris:
            m = ob.modifiers.new("dec", "DECIMATE")
            m.ratio = tris / n
            apply_mods(ob)
    return ob


def apply_mods(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    old = ob.data
    ob.modifiers.clear()
    ob.data = me
    bpy.data.meshes.remove(old)


def active(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


# ---------------------------------------------------------------- UVs, baking
def unwrap(parts):
    """parts: [(object, texel weight)] -> one joined object, packed in one square"""
    for ob, w in parts:
        active(ob)
        if not ob.data.uv_layers:
            ob.data.uv_layers.new(name="UVMap")
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.uv.smart_project(angle_limit=math.radians(72), island_margin=0.0, area_weight=0.3, scale_to_bounds=False)
            bpy.ops.object.mode_set(mode="OBJECT")
        # texel density: UV area = surface area * weight^2
        me = ob.data
        uv = np.zeros(len(me.loops) * 2, F)
        me.uv_layers[0].data.foreach_get("uv", uv)
        uv = uv.reshape(-1, 2)
        me.calc_loop_triangles()
        lt = np.array([t.loops[:] for t in me.loop_triangles])
        a = uv[lt]
        e1, e2 = a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]
        ua = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]).sum() / 2
        sa = sum(t.area for t in me.loop_triangles)
        uv *= w * math.sqrt(sa / max(ua, 1e-9))
        me.uv_layers[0].data.foreach_set("uv", uv.ravel())
    bpy.ops.object.select_all(action="DESELECT")
    for ob, _ in parts:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = parts[0][0]
    if len(parts) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin=0.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def raster(ob, res):
    """-> texel indices, position, normal, tangent, sign, face material index"""
    me = ob.data
    me.calc_tangents()
    me.calc_loop_triangles()
    nl = len(me.loops)
    uv = np.zeros(nl * 2, F)
    me.uv_layers[0].data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2) * res
    co = np.zeros(len(me.vertices) * 3, F)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    vi = np.zeros(nl, np.int32)
    me.loops.foreach_get("vertex_index", vi)
    nrm, tan, sg = np.zeros(nl * 3, F), np.zeros(nl * 3, F), np.zeros(nl, F)
    me.loops.foreach_get("normal", nrm)
    me.loops.foreach_get("tangent", tan)
    me.loops.foreach_get("bitangent_sign", sg)
    nrm, tan = nrm.reshape(-1, 3), tan.reshape(-1, 3)
    pix, bar, tri, mat = [], [], [], []
    for t in me.loop_triangles:
        l = np.array(t.loops[:])
        a, b, c = uv[l]
        x0, y0 = np.floor(np.minimum(np.minimum(a, b), c) - 1.0).astype(int)
        x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c) + 1.0).astype(int)
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, res - 1), min(y1, res - 1)
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9 or x1 < x0 or y1 < y0:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        X, Y = X.ravel(), Y.ravel()
        px, py = X + 0.5, Y + 0.5
        w0 = ((b[1] - c[1]) * (px - c[0]) + (c[0] - b[0]) * (py - c[1])) / den
        w1 = ((c[1] - a[1]) * (px - c[0]) + (a[0] - c[0]) * (py - c[1])) / den
        w2 = 1 - w0 - w1
        size = max(math.sqrt(abs(den)), 1.0)
        e = 1.0 / size  # about one texel of bleed over the edge
        ok = (w0 > -e) & (w1 > -e) & (w2 > -e)
        if not ok.any():
            continue
        pix.append((Y[ok] * res + X[ok]))
        bar.append(np.stack([w0[ok], w1[ok], w2[ok]], 1))
        tri.append(np.repeat(l[None], ok.sum(), 0))
        mat.append(np.full(ok.sum(), t.material_index))
    pix, bar, tri, mat = np.concatenate(pix), np.concatenate(bar).astype(F), np.concatenate(tri), np.concatenate(mat)
    # inside texels win over bleed texels
    order = np.argsort(bar.min(1))
    pix, bar, tri, mat = pix[order], bar[order], tri[order], mat[order]
    last = np.full(res * res, -1)
    last[pix] = np.arange(len(pix))
    keep = last[last >= 0]
    pix, bar, tri, mat = pix[keep], bar[keep], tri[keep], mat[keep]
    P = (co[vi[tri]] * bar[..., None]).sum(1)
    N = (nrm[tri] * bar[..., None]).sum(1)
    T = (tan[tri] * bar[..., None]).sum(1)
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    return pix, P.astype(F), N, T, sg[tri[:, 0]], mat


def dilate(img, filled, n=6):
    res = img.shape[0]
    f = filled.reshape(res, res).copy()
    for _ in range(n):
        acc, cnt = np.zeros_like(img), np.zeros((res, res, 1), F)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            s = np.roll(np.roll(img, dy, 0), dx, 1)
            m = np.roll(np.roll(f, dy, 0), dx, 1)[..., None]
            acc += s * m
            cnt += m
        new = (~f) & (cnt[..., 0] > 0)
        img[new] = (acc / np.maximum(cnt, 1))[new]
        f |= new
    return img


def bake(ob, spec, res, out, name):
    """colour / normal / roughness from the field. spec.paint(P, N, ao, layer ids, layer distances) -> rgb, rough"""
    big = res * 2
    pix, P0, N0, T, sg, mat = raster(ob, big)
    n = len(pix)
    col, rgh, nor = np.zeros((n, 3), F), np.zeros(n, F), np.zeros((n, 3), F)
    CH = 250000
    for i in range(0, n, CH):
        s = slice(i, i + CH)
        P, Nl = P0[s].copy(), N0[s]
        field = mat[s] == 0  # material 0 = sculpted, 1 = modelled directly (wings)
        fn = lambda Q: total(spec.layers(Q, True))  # noqa: E731
        if field.any():
            Q = P[field]
            M = Nl[field]
            start = Q.copy()
            for _ in range(3):
                d = np.clip(fn(Q), -0.02, 0.02)
                Q = Q - M * d[:, None]
            Q = np.where(np.linalg.norm(Q - start, axis=1, keepdims=True) < 0.03, Q, start)
            e = spec.eps
            g = np.zeros_like(Q)
            for k in ((1, -1, -1), (-1, -1, 1), (-1, 1, -1), (1, 1, 1)):
                g += V(*k) * fn(Q + V(*k) * e)[:, None]
            g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-9
            bad = (g * M).sum(1) < 0.15
            g[bad] = M[bad]
            P[field] = Q
            Nf = Nl.copy()
            Nf[field] = g
        else:
            Nf = Nl
        ao = np.ones(len(P), F)
        if field.any():
            occ = 0
            for h, w in ((0.008, 5.0), (0.025, 3.0), (0.06, 1.8), (0.13, 1.0)):
                occ = occ + np.maximum(h - fn(P[field] + Nf[field] * h), 0) * w / 0.13 * 0.8
            ao[field] = np.clip(1 - occ, 0.12, 1)
        c, r, Nf = spec.paint(P, Nf, ao, mat[s])
        col[s] = np.clip(c, 0, 1)
        rgh[s] = r
        t = T[s] - Nl * (T[s] * Nl).sum(1, keepdims=True)
        t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-9
        b = np.cross(Nl, t) * sg[s][:, None]
        v = np.stack([(Nf * t).sum(1), (Nf * b).sum(1), np.maximum((Nf * Nl).sum(1), 0.05)], 1)
        nor[s] = v / (np.linalg.norm(v, axis=1, keepdims=True) + 1e-9)
    filled = np.zeros(big * big, bool)
    filled[pix] = True
    images = {}
    for key, data in (("Color", col), ("Normal", nor * 0.5 + 0.5), ("Rough", np.stack([np.zeros(n), rgh, np.zeros(n)], 1))):
        base = {"Color": (0.02, 0.02, 0.02), "Normal": (0.5, 0.5, 1), "Rough": (0, 0.7, 0)}[key]
        im = np.tile(np.array(base, F), (big * big, 1))
        im[pix] = data
        im = dilate(im.reshape(big, big, 3), filled)
        im = (im[0::2, 0::2] + im[1::2, 0::2] + im[0::2, 1::2] + im[1::2, 1::2]) / 4
        px = np.ones((res, res, 4), F)
        px[..., :3] = im
        img = bpy.data.images.new("%s_%s" % (name, key), res, res, alpha=False)
        if key != "Color":
            img.colorspace_settings.name = "Non-Color"
        img.pixels.foreach_set(px.ravel())
        img.filepath_raw = os.path.join(out, "%s_%s.png" % (name, key))
        img.file_format = "PNG"
        img.save()
        images[key] = img
    return images


def material(name, images):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED")

    def tex(key):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = images[key]
        return t
    nt.links.new(tex("Color").outputs[0], bsdf.inputs["Base Color"])
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tex("Rough").outputs[0], sep.inputs[0])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex("Normal").outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    return m


# ---------------------------------------------------------------- rig
def segdist(P, a, b):
    a, b = V(*a), V(*b)
    ab = b - a
    t = np.clip((P - a) @ ab / max(float(ab @ ab), 1e-9), 0, 1)
    return np.linalg.norm(P - a - t[:, None] * ab, axis=1)


def rig(ob, spec, name):
    """bones: [(name, parent, head, tail, radius)]. spec.weights(P, W, index) may correct the automatic weights."""
    arm = bpy.data.armatures.new(name + "_Rig")
    ao = bpy.data.objects.new(name + "_Rig", arm)
    bpy.context.scene.collection.objects.link(ao)
    active(ao)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    for n, parent, h, t, _ in spec.bones:
        b = arm.edit_bones.new(n)
        b.head, b.tail = Vector(h), Vector(t)
        b.use_connect = False
        if parent:
            b.parent = eb[parent]
        eb[n] = b
    bpy.ops.object.mode_set(mode="OBJECT")
    me = ob.data
    co = np.zeros(len(me.vertices) * 3, F)
    me.vertices.foreach_get("co", co)
    P = co.reshape(-1, 3)
    index = {b[0]: i for i, b in enumerate(spec.bones)}
    W = np.zeros((len(P), len(spec.bones)), F)
    for i, (n, _, h, t, r) in enumerate(spec.bones):
        if r > 0:
            W[:, i] = 1.0 / (segdist(P, h, t) / r + 0.25) ** 7
    W /= W.sum(1, keepdims=True) + 1e-12
    W = spec.weights(P, W, index)
    # four influences at most
    top = np.sort(W, axis=1)[:, -4][:, None]
    W = np.where(W >= top, W, 0)
    W[W < 0.02] = 0
    W /= W.sum(1, keepdims=True) + 1e-12
    for i, b in enumerate(spec.bones):
        g = ob.vertex_groups.new(name=b[0])
        w = W[:, i]
        for v in np.nonzero(w > 0)[0]:
            g.add([int(v)], float(w[v]), "REPLACE")
    ob.parent = ao
    m = ob.modifiers.new("Armature", "ARMATURE")
    m.object = ao
    return ao


def export(ao, ob, path):
    bpy.ops.object.select_all(action="DESELECT")
    ao.select_set(True)
    ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
                              export_skins=True, export_animations=False, export_cameras=False, export_lights=False,
                              export_tangents=False, export_materials="EXPORT", export_def_bones=False)


# ---------------------------------------------------------------- previews
def render(ob, path, at, dist, height, yaw=25, res=(700, 900), lens=60, key=700.0):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = res
    for o in list(sc.objects):
        if o.name.startswith("PV_"):
            bpy.data.objects.remove(o)
    if not sc.world:
        sc.world = bpy.data.worlds.new("w")
        sc.world.use_nodes = True
    bg = next((n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND"), None)
    if bg:
        bg.inputs[0].default_value = (0.03, 0.04, 0.06, 1)
        bg.inputs[1].default_value = 1.0
    at = Vector(at)
    c = bpy.data.objects.new("PV_Cam", bpy.data.cameras.new("PV_Cam"))
    c.data.lens = lens
    sc.collection.objects.link(c)
    a = math.radians(yaw)
    c.location = at + Vector((math.sin(a) * dist, -math.cos(a) * dist, height))
    c.rotation_euler = (at - c.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = c
    for n, off, e, colr in (("Key", (1.0, -1.2, 1.2), key, (1, 0.93, 0.8)), ("Rim", (-1.1, 1.0, 1.0), key * 0.9, (0.5, 0.7, 1.0)),
                            ("Fill", (-1.0, -1.3, -0.1), key * 0.22, (0.7, 0.8, 1.0))):
        l = bpy.data.lights.new("PV_" + n, "AREA")
        l.energy = e * dist * dist / 20
        l.size = dist * 0.3
        l.color = colr
        o = bpy.data.objects.new("PV_" + n, l)
        sc.collection.objects.link(o)
        o.location = at + Vector(off) * dist * 0.8
        o.rotation_euler = (at - o.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def dump(path, data):
    with open(path, "w") as f:
        json.dump(data, f, indent=1)
