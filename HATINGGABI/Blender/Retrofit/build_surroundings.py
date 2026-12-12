"""JATOT R7 - build the surroundings props, save Surroundings.blend, export RF7_Surroundings.glb + manifest, render previews.

Run (headless, from the repo root):
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P HATINGGABI/Blender/Retrofit/build_surroundings.py

Same export method as build_retrofit.py (R4): every asset in a row along +X, plus 4 marker cubes
(M0/MX/MY/MZ_Forecourt at 0 and +2 m on each axis) so HG_Tools.RetrofitImporter recovers scale, rotation and offset.
The R7 props are modelled in their own frames (see surroundings_assets.py); SurroundingsRetrofit places each copy.
"""
import json
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
HG_SCRIPTS = os.path.join(os.path.dirname(HERE), "ModelingScripts")
sys.path.insert(0, HG_SCRIPTS)
sys.path.insert(0, HERE)

import hg_lib  # noqa: E402

hg_lib.REGISTRY.clear()
import surroundings_assets  # noqa: E402,F401

CAT = "Surroundings"
GAP = 1.0
OUT = os.path.join(HERE, "Exports")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0

    os.makedirs(OUT, exist_ok=True)
    atlas = hg_lib.save_atlas_image(os.path.join(OUT, "RF7_Atlas.png"))
    mats = hg_lib.make_materials(atlas)

    root = bpy.data.collections.new("JATOT_Surroundings")
    sc.collection.children.link(root)
    col = bpy.data.collections.new(CAT)
    root.children.link(col)

    manifest = {"unit": "metre", "front": "-Y", "frame": "own", "categories": {CAT: {}}}
    cursor = 5.0
    stats = {}
    placed = []
    for cat, fn in hg_lib.REGISTRY:
        if cat != CAT:
            continue
        g = hg_lib.Group(fn.__name__, cat)
        fn(g)
        lo, hi = g.bounds()
        ox = cursor - lo.x
        cursor = ox + hi.x + GAP
        origin = Vector((ox, 0.0, 0.0))
        gcol = bpy.data.collections.new(g.name)
        col.children.link(gcol)
        objs = []
        for p in g.parts:
            objs += p.finalize(gcol, mats, origin + p.origin)
        tris = 0
        for o in objs:
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
        biggest = max(len(o.data.loop_triangles) for o in objs)
        stats[g.name] = (tris, biggest)
        placed.append((g.name, origin, lo, hi))
        manifest["categories"][CAT][g.name] = {
            "origin": list(origin),
            "objects": [o.name for o in objs],
            "parts": {o.name: list(o.location - origin) for o in objs},
            "size": list(hi - lo),
            "notes": {k: list(v) for k, v in g.notes.items()},
            "tris": tris,
        }
        print("built %-16s tris=%5d biggest_mesh=%5d objs=%d" % (g.name, tris, biggest, len(objs)))

    for tag, loc in (("M0", (0, 0, 0)), ("MX", (2, 0, 0)), ("MY", (0, 2, 0)), ("MZ", (0, 0, 2))):
        b = hg_lib.Builder("%s_%s" % (tag, CAT))
        b.box((0.2, 0.2, 0.2), (0, 0, 0), "paint_red")
        b.finalize(col, mats, Vector(loc))

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "Surroundings.blend"))

    bpy.ops.object.select_all(action="DESELECT")
    for o in col.all_objects:
        o.select_set(True)
    glb = os.path.join(OUT, "RF7_%s.glb" % CAT)
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_cameras=False, export_lights=False, export_materials="EXPORT")
    print("exported", glb, os.path.getsize(glb))
    with open(os.path.join(OUT, "manifest_surroundings.json"), "w") as f:
        json.dump(manifest, f, indent=1)
    print("TOTAL TRIS", sum(t for t, _ in stats.values()), "ASSETS", len(stats))
    print("MAX MESH TRIS", max(stats.items(), key=lambda kv: kv[1][1]))

    # ---------------------------------------------------------------- previews: one close shot per asset
    for tag in ("M0", "MX", "MY", "MZ"):
        o = bpy.data.objects.get("%s_%s" % (tag, CAT))
        if o:
            o.hide_render = True
    prev = os.path.join(HERE, "Previews")
    os.makedirs(prev, exist_ok=True)
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.display.shading.show_shadows = True
    sc.render.resolution_x, sc.render.resolution_y = 1000, 1000
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 50
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam
    for name, origin, lo, hi in placed:
        centre = origin + (lo + hi) / 2
        size = max((hi - lo).x, (hi - lo).z, 0.3)
        cam.location = centre + Vector((size * 0.55, -size * 1.9, size * 0.35))
        d = centre - cam.location
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(prev, "RF7_%s.png" % name)
        bpy.ops.render.render(write_still=True)
        print("preview", sc.render.filepath)


main()
