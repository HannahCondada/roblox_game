"""JATOT R4 - build the store retrofit props, save Retrofit.blend, export RF_Retrofit.glb + manifest, render previews.

Run (headless, from the repo root):
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P HATINGGABI/Blender/Retrofit/build_retrofit.py

Uses the HATINGGABI builder and atlas read-only (build_all.py and its exports are not touched).
Like build_all.py, the GLB holds every asset in a row along +X plus 4 marker cubes (M0/MX/MY/MZ_Retrofit at
0 and +2 m on each axis) so the Roblox importer (HG_Tools.RetrofitImporter) recovers scale, rotation and offset.
Every asset is modelled in the store's frame (see retrofit_assets.py), so the previews also show them on the
original Store model, exactly where they will sit in Roblox.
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
import hg_assets_structures  # noqa: E402  (for the Store model in the previews only)
import retrofit_assets  # noqa: E402,F401

CAT = "Retrofit"
GAP = 2.0
OUT = os.path.join(HERE, "Exports")


def build_group(fn, cat, mats, collection, origin):
    g = hg_lib.Group(fn.__name__, cat)
    fn(g)
    objs = []
    for p in g.parts:
        objs += p.finalize(collection, mats, origin + p.origin)
    return g, objs


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0

    os.makedirs(OUT, exist_ok=True)
    atlas = hg_lib.save_atlas_image(os.path.join(OUT, "RF_Atlas.png"))
    mats = hg_lib.make_materials(atlas)

    root = bpy.data.collections.new("JATOT_Retrofit")
    sc.collection.children.link(root)
    col = bpy.data.collections.new(CAT)
    root.children.link(col)

    manifest = {"unit": "metre", "front": "-Y", "frame": "store", "categories": {CAT: {}}}
    cursor = 5.0
    stats = {}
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
        manifest["categories"][CAT][g.name] = {
            "origin": list(origin),
            "objects": [o.name for o in objs],
            "parts": {o.name: list(o.location - origin) for o in objs},
            "size": list(hi - lo),
            "notes": {k: list(v) for k, v in g.notes.items()},
            "tris": tris,
        }
        print("built %-18s tris=%5d biggest_mesh=%5d objs=%d" % (g.name, tris, biggest, len(objs)))

    for tag, loc in (("M0", (0, 0, 0)), ("MX", (2, 0, 0)), ("MY", (0, 2, 0)), ("MZ", (0, 0, 2))):
        b = hg_lib.Builder("%s_%s" % (tag, CAT))
        b.box((0.2, 0.2, 0.2), (0, 0, 0), "paint_red")
        b.finalize(col, mats, Vector(loc))

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "Retrofit.blend"))

    bpy.ops.object.select_all(action="DESELECT")
    for o in col.all_objects:
        o.select_set(True)
    glb = os.path.join(OUT, "RF_%s.glb" % CAT)
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_cameras=False, export_lights=False, export_materials="EXPORT")
    print("exported", glb, os.path.getsize(glb))
    with open(os.path.join(OUT, "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1)
    print("TOTAL TRIS", sum(t for t, _ in stats.values()), "ASSETS", len(stats))
    print("MAX MESH TRIS", max(stats.items(), key=lambda kv: kv[1][1]))

    # ---------------------------------------------------------------- previews: everything on the real store
    col.hide_render = True
    prev_col = bpy.data.collections.new("Preview")
    sc.collection.children.link(prev_col)
    far = Vector((0, 200, 0))  # away from the export row
    build_group(hg_assets_structures.Store, "Buildings", mats, prev_col, far)
    build_group(hg_assets_structures.StoreDoor, "Buildings", mats, prev_col, far + Vector((-4.15, -4.0, 0.18)))
    for cat, fn in hg_lib.REGISTRY:
        if cat == CAT:
            build_group(fn, cat, mats, prev_col, far)

    prev = os.path.join(HERE, "Previews")
    os.makedirs(prev, exist_ok=True)
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.display.shading.show_shadows = True
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 30
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam
    shots = {
        "front": ((0.5, -15.0, 3.2), (0.0, -4.5, 1.8)),
        "front_east": ((-9.5, -10.5, 2.6), (-3.5, -4.6, 1.5)),
        "front_west": ((10.5, -10.5, 2.8), (3.5, -4.0, 1.7)),
        "sari_close": ((-4.2, -8.0, 1.7), (-5.0, -4.3, 1.4)),
        "east_side": ((-13.0, -4.0, 2.4), (-6.7, -2.0, 1.8)),
    }
    for name, (loc, look) in shots.items():
        cam.location = Vector(loc) + far
        d = (Vector(look) + far) - cam.location
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(prev, "RF_%s.png" % name)
        bpy.ops.render.render(write_still=True)
        print("preview", sc.render.filepath)


main()
