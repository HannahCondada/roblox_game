"""GASOLINAHAN Lobby - build the lobby models, save Lobby.blend, export LB_Lobby.glb + manifest, render previews.

Run (headless, from the repo root):
  blender -b --factory-startup -P GASOLINAHAN_Lobby/Blender/build_lobby.py

Uses the HATINGGABI builder and atlas (read-only: nothing in HATINGGABI/ is written).
Like HATINGGABI, the GLB holds every asset in a row along +X plus 4 marker cubes (M0/MX/MY/MZ_Lobby at
0 and +2 m on each axis) so the Roblox importer can recover scale, rotation and offset exactly.
"""
import json
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
HG_SCRIPTS = os.path.join(REPO, "HATINGGABI", "Blender", "ModelingScripts")
sys.path.insert(0, HG_SCRIPTS)
sys.path.insert(0, HERE)

import hg_lib  # noqa: E402

hg_lib.REGISTRY.clear()
import lobby_assets  # noqa: E402,F401

CAT = "Lobby"
GAP = 2.0
OUT = os.path.join(HERE, "Exports")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0

    os.makedirs(OUT, exist_ok=True)
    # same atlas as the station, written next to the lobby exports (the GLB embeds it anyway)
    atlas = hg_lib.save_atlas_image(os.path.join(OUT, "LB_Atlas.png"))
    mats = hg_lib.make_materials(atlas)

    root = bpy.data.collections.new("GASOLINAHAN_Lobby")
    sc.collection.children.link(root)
    col = bpy.data.collections.new(CAT)
    root.children.link(col)

    manifest = {"unit": "metre", "front": "-Y", "categories": {CAT: {}}}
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
        print("built %-22s tris=%5d biggest_mesh=%5d objs=%d" % (g.name, tris, biggest, len(objs)))

    for tag, loc in (("M0", (0, 0, 0)), ("MX", (2, 0, 0)), ("MY", (0, 2, 0)), ("MZ", (0, 0, 2))):
        b = hg_lib.Builder("%s_%s" % (tag, CAT))
        b.box((0.2, 0.2, 0.2), (0, 0, 0), "paint_red")
        b.finalize(col, mats, Vector(loc))

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "Lobby.blend"))

    bpy.ops.object.select_all(action="DESELECT")
    for o in col.all_objects:
        o.select_set(True)
    glb = os.path.join(OUT, "LB_%s.glb" % CAT)
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_cameras=False, export_lights=False, export_materials="EXPORT")
    print("exported", glb, os.path.getsize(glb))
    with open(os.path.join(OUT, "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1)
    print("TOTAL TRIS", sum(t for t, _ in stats.values()), "ASSETS", len(stats))
    print("MAX MESH TRIS", max(stats.items(), key=lambda kv: kv[1][1]))

    # previews (workbench, textured)
    prev = os.path.join(HERE, "Previews")
    os.makedirs(prev, exist_ok=True)
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.display.shading.show_shadows = True
    sc.render.resolution_x, sc.render.resolution_y = 1600, 700
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 35
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam
    objs = [o for o in col.all_objects if o.type == "MESH" and not o.name.startswith(("M0_", "MX_", "MY_", "MZ_"))]
    xs = [(o.matrix_world @ Vector(c)).x for o in objs for c in o.bound_box]
    zs = [(o.matrix_world @ Vector(c)).z for o in objs for c in o.bound_box]
    w = max(xs) - min(xs)
    chunks = max(1, int(w // 30) + 1)
    seg = w / chunks
    for i in range(chunks):
        x0, x1 = min(xs) + seg * i, min(xs) + seg * (i + 1)
        hz = max([z for o in objs for z in [(o.matrix_world @ Vector(c)).z for c in o.bound_box]
                  if x0 - 2 <= o.location.x <= x1 + 2] or [3.0])
        x = (x0 + x1) / 2
        dist = max(seg * 0.8, hz * 1.4, 6)
        cam.location = (x, -dist, hz * 0.6 + dist * 0.35)
        d = Vector((x, 0, hz * 0.35)) - cam.location
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(prev, "Lobby_%d.png" % i)
        bpy.ops.render.render(write_still=True)
        print("preview", sc.render.filepath)


main()
