"""Render quick workbench previews of each category row from GasStation.blend.
Run: blender -b HATINGGABI/Blender/GasStation.blend -P HATINGGABI/Blender/ModelingScripts/render_preview.py
"""
import math
import os
import bpy
from mathutils import Vector

out_dir = os.path.join(os.path.dirname(bpy.data.filepath), "Previews")
os.makedirs(out_dir, exist_ok=True)
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "TEXTURE"
sc.display.shading.show_shadows = True
sc.render.resolution_x, sc.render.resolution_y = 1600, 700
sc.world = sc.world or bpy.data.worlds.new("W")

cam_data = bpy.data.cameras.new("PreviewCam")
cam_data.lens = 35
cam = bpy.data.objects.new("PreviewCam", cam_data)
sc.collection.objects.link(cam)
sc.camera = cam

root = bpy.data.collections["HATINGGABI"]
for col in root.children:
    for c2 in root.children:
        c2.hide_render = c2 is not col
    objs = [o for o in col.all_objects if o.type == "MESH" and not o.name.startswith(("M0_", "MX_", "MY_", "MZ_"))]
    xs = [(o.matrix_world @ Vector(c)).x for o in objs for c in o.bound_box]
    zs = [(o.matrix_world @ Vector(c)).z for o in objs for c in o.bound_box]
    cx, w = (min(xs) + max(xs)) / 2, max(xs) - min(xs)
    hz = max(zs)
    chunks = max(1, int(w // 45) + 1)
    seg = w / chunks
    for i in range(chunks):
        x = min(xs) + seg * (i + 0.5)
        dist = max(seg * 0.75, hz * 1.6, 6)
        cam.location = (x, -dist, hz * 0.6 + dist * 0.35)
        d = Vector((x, 0, hz * 0.35)) - cam.location
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(out_dir, "%s_%d.png" % (col.name, i))
        bpy.ops.render.render(write_still=True)
        print("preview", sc.render.filepath)
