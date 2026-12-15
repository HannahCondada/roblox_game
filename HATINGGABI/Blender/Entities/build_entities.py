"""JATOT - build the Guard's anomalies: sculpt, decimate, unwrap, bake, rig, export, preview.

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P HATINGGABI/Blender/Entities/build_entities.py -- [names] [--fast] [--faces]

Writes Exports/ENT_<Name>.glb, Exports/<Name>_{Color,Normal,Rough}.png, Exports/manifest_<Name>.json (bones, eye points, size),
<Name>.blend and Previews/<Name>_{body,face}.png.
"""
import os
import sys
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import entity_assets as A  # noqa: E402
import entity_lib as L  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
fast = "--fast" in args
names = [a for a in args if not a.startswith("--")] or list(A.ALL)
OUT, PRE = os.path.join(HERE, "Exports"), os.path.join(HERE, "Previews")
os.makedirs(OUT, exist_ok=True)
os.makedirs(PRE, exist_ok=True)


def build(name):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = A.ALL[name]()
    k = 1.6 if fast else 1.0
    sdf = lambda P: L.total(s.layers(P, False))  # noqa: E731
    lo, hi = np.array(s.lo, np.float32), np.array(s.hi, np.float32)
    # the head is a finer piece cut out with a ball (a capsule for the horse); the two pieces overlap so no seam shows
    ks = getattr(s, "k", 1)
    if hasattr(s, "face"):
        c = np.array(s.face.c) * ks + np.array((0, 0.015, -0.015)) * ks
        rad = 0.195 * s.face.s * ks
        cut = lambda P: L.sphere(P, c, rad)  # noqa: E731
        hlo, hhi = np.maximum(lo, c - rad - 0.02), np.minimum(hi, c + rad + 0.02)
    else:
        a0, a1 = s.poll + (0, 0.0, 0.02), s.muz + (0, 0.02, -0.03)
        cut = lambda P: np.minimum(L.cone(P, a0, a1, 0.17, 0.13), L.sphere(P, s.poll + (0, 0, 0.12), 0.16))  # noqa: E731
        hlo, hhi = np.maximum(lo, np.minimum(a0, a1) - 0.2), hi
    over0, over1 = s.vox[0] * k * 1.5, s.vox[1] * k * 1.3
    ph, fh = L.polygonize(lambda P: np.maximum(sdf(P), cut(P) - over0), hlo, hhi, s.vox[0] * k)
    pb, fb = L.polygonize(lambda P: np.maximum(sdf(P), -cut(P) - over1), lo, hi, s.vox[1] * k)
    head, body = L.to_object("head", ph, fh, s.tris[0]), L.to_object("body", pb, fb, s.tris[1])
    print(name, "sculpted %d + %d quads, %.0fs" % (len(fh), len(fb), time.time() - t0))
    parts = [(head, s.headw), (body, 1.0)]
    m0 = bpy.data.materials.new("field")
    m1 = bpy.data.materials.new("direct")
    for o in (head, body):
        o.data.materials.clear()
        o.data.materials.append(m0)
    ex = s.extra()
    if ex:
        pts, faces = [], []
        for p, f in ex:
            n = len(pts)
            pts += list(p)
            faces += [tuple(i + n for i in q) for q in f]
        me = bpy.data.meshes.new("wings")
        me.from_pydata([tuple(map(float, p)) for p in pts], [], faces)
        o = bpy.data.objects.new("wings", me)
        bpy.context.scene.collection.objects.link(o)
        me.materials.append(m0)
        me.materials.append(m1)
        for p in me.polygons:
            p.material_index = 1
        parts.append((o, 0.62))
    ob = L.unwrap(parts)
    ob.name = ob.data.name = "ENT_" + name
    for p in ob.data.polygons:
        p.use_smooth = True
    me = ob.data
    slot = [m.name for m in me.materials]
    remap = np.zeros(len(me.polygons), np.int32)
    me.polygons.foreach_get("material_index", remap)
    direct = np.array([slot[i].startswith("direct") for i in remap])
    me.polygons.foreach_set("material_index", direct.astype(np.int32) if len(slot) > 1 else np.zeros(len(remap), np.int32))
    wing = np.zeros(len(me.vertices), bool)
    for p, d in zip(me.polygons, direct):
        if d:
            wing[list(p.vertices)] = True
    images = L.bake(ob, s, 512 if fast else s.res, OUT, name)
    print(name, "baked %.0fs" % (time.time() - t0))
    me.materials.clear()
    me.materials.append(L.material("ENT_" + name, images))
    me.polygons.foreach_set("material_index", np.zeros(len(me.polygons), np.int32))
    if wing.any():
        auto = s.weights
        s.weights = lambda P, W, I: auto(P, W, I, wing)
    rig = L.rig(ob, s, "ENT_" + name)
    co = np.array([v.co[:] for v in me.vertices])
    me.calc_loop_triangles()
    e = {
        "tris": len(me.loop_triangles), "min": co.min(0).round(4).tolist(), "max": co.max(0).round(4).tolist(),
        "bones": [{"name": b[0], "parent": b[1], "head": [round(float(x), 5) for x in b[2]]} for b in s.bones],
        "glow": [{"name": g[0], "at": [[round(float(x), 5) for x in p] for p in g[1]], "r": g[2]} for g in s.glow],
        "face": [round(float(x), 5) for x in (np.array(s.face.c) * getattr(s, "k", 1) if hasattr(s, "face") else s.poll + (0, -0.15, -0.04))],
    }
    if not fast:
        L.export(rig, ob, os.path.join(OUT, "ENT_%s.glb" % name))
        L.dump(os.path.join(OUT, "manifest_%s.json" % name), e)
        bpy.ops.file.pack_all()
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, name + ".blend"))
    mn, mx = np.array(e["min"]), np.array(e["max"])
    size = float((mx - mn)[[0, 2]].max())
    if "--faces" not in args:
        L.render(ob, os.path.join(PRE, name + "_body.png"), (mn + mx) / 2, size * 2.0, size * 0.15, 28)
    f = e["face"]
    fs = getattr(getattr(s, "face", None), "s", 1.6) * getattr(s, "k", 1)
    L.render(ob, os.path.join(PRE, name + "_face.png"), (f[0], f[1], f[2] - 0.03 * fs), 0.85 * fs, 0.05, 14, (800, 800))
    print("DONE", name, e["tris"], "tris, size", (mx - mn).round(2), "%.0fs" % (time.time() - t0))


for n in names:
    build(n)
