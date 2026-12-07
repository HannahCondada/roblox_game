"""HATINGGABI - build every asset, save GasStation.blend, export one GLB per category + manifest.

Run (headless):
  blender -b --factory-startup -P HATINGGABI/Blender/ModelingScripts/build_all.py

Each category GLB contains its assets laid out in a row along +X, plus 4 marker cubes
(M0_<cat> at origin, MX_<cat> at +2m X, MY_<cat> at +2m Y, MZ_<cat> at +2m Z) so Roblox can
recover the exact scale/rotation/offset of the import. manifest.json lists each asset's origin.
"""
import importlib
import json
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
BLENDER_DIR = os.path.dirname(HERE)

import hg_lib  # noqa: E402
hg_lib.REGISTRY.clear()
for _m in ("hg_assets_structures", "hg_assets_props", "hg_assets_environment"):
    if _m in sys.modules:
        importlib.reload(sys.modules[_m])  # re-running inside an open Blender session
    else:
        importlib.import_module(_m)

CATEGORIES = ["Buildings", "FuelPumps", "Furniture", "Vehicles", "Environment", "HorrorProps"]
GAP = 2.0


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0


def main():
    reset_scene()
    tex_path = os.path.join(BLENDER_DIR, "Textures", "HG_Atlas.png")
    atlas = hg_lib.save_atlas_image(tex_path)
    mats = hg_lib.make_materials(atlas)

    root = bpy.data.collections.new("HATINGGABI")
    bpy.context.scene.collection.children.link(root)
    cat_cols = {}
    for c in CATEGORIES:
        col = bpy.data.collections.new(c)
        root.children.link(col)
        cat_cols[c] = col

    manifest = {"unit": "metre", "front": "-Y", "categories": {}}
    cursors = {c: 5.0 for c in CATEGORIES}
    stats = {}
    for cat, fn in hg_lib.REGISTRY:
        g = hg_lib.Group(fn.__name__, cat)
        fn(g)
        lo, hi = g.bounds()
        ox = cursors[cat] - lo.x
        cursors[cat] = ox + hi.x + GAP
        origin = Vector((ox, 0.0, 0.0))
        gcol = bpy.data.collections.new(g.name)
        cat_cols[cat].children.link(gcol)
        objs = []
        for p in g.parts:
            objs += p.finalize(gcol, mats, origin + p.origin)
        tris = 0
        for o in objs:
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
        stats[g.name] = tris
        manifest["categories"].setdefault(cat, {})[g.name] = {
            "origin": list(origin),
            "objects": [o.name for o in objs],
            "parts": {o.name: list(o.location - origin) for o in objs},
            "size": list(hi - lo),
            "notes": {k: list(v) for k, v in g.notes.items()},
            "tris": tris,
        }
        print("built %-24s %-12s tris=%5d objs=%d" % (g.name, cat, tris, len(objs)))

    # markers
    for cat in CATEGORIES:
        for tag, loc in (("M0", (0, 0, 0)), ("MX", (2, 0, 0)), ("MY", (0, 2, 0)), ("MZ", (0, 0, 2))):
            b = hg_lib.Builder("%s_%s" % (tag, cat))
            b.box((0.2, 0.2, 0.2), (0, 0, 0), "paint_red")
            b.finalize(cat_cols[cat], mats, Vector(loc))

    # save material library + main blend
    os.makedirs(os.path.join(BLENDER_DIR, "Materials"), exist_ok=True)
    bpy.data.libraries.write(os.path.join(BLENDER_DIR, "Materials", "HG_MaterialLibrary.blend"),
                             set(mats.values()), fake_user=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BLENDER_DIR, "GasStation.blend"))

    # export one GLB per category
    for cat in CATEGORIES:
        bpy.ops.object.select_all(action="DESELECT")
        for o in cat_cols[cat].all_objects:
            o.select_set(True)
        out = os.path.join(BLENDER_DIR, "Exports", cat, "HG_%s.glb" % cat)
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True,
                                  export_apply=True, export_yup=True, export_cameras=False,
                                  export_lights=False, export_materials="EXPORT")
        print("exported", out, os.path.getsize(out))

    with open(os.path.join(BLENDER_DIR, "Exports", "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1)
    print("TOTAL TRIS", sum(stats.values()), "ASSETS", len(stats))
    print("MAXTRIS", max(stats.items(), key=lambda kv: kv[1]))


main()
