"""Render a filmstrip (N frames, front three-quarter view) of an animated glb with Blender Workbench.
Usage: python3 tools/chars_filmstrip.py IN.glb OUT.png [N=8]
Also prints the clip length and the hips track range (to judge root motion)."""
import sys
import math
import os
import bpy
from mathutils import Vector

src, dst = sys.argv[1], sys.argv[2]
N = int(sys.argv[3]) if len(sys.argv) > 3 else 8
T0 = float(sys.argv[4]) if len(sys.argv) > 4 else None
T1 = float(sys.argv[5]) if len(sys.argv) > 5 else None
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
for o in list(bpy.data.objects):
    if o.type == "MESH" and o.name.lower().startswith("icosphere"):
        bpy.data.objects.remove(o)
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
act = arm.animation_data.action if arm.animation_data else None
sc = bpy.context.scene
f0, f1 = (int(act.frame_range[0]), int(act.frame_range[1])) if act else (0, 0)
print("CLIP", os.path.basename(src), "frames", f0, f1, "fps", sc.render.fps, "len_s", (f1 - f0) / sc.render.fps)
hips = arm.pose.bones["mixamorig:Hips"]
mn = Vector((9, 9, 9))
mx = Vector((-9, -9, -9))
for f in range(f0, f1 + 1):
    sc.frame_set(f)
    p = arm.matrix_world @ hips.head
    mn = Vector((min(mn.x, p.x), min(mn.y, p.y), min(mn.z, p.z)))
    mx = Vector((max(mx.x, p.x), max(mx.y, p.y), max(mx.z, p.z)))
print("HIPS range", tuple(round(v, 3) for v in mn), tuple(round(v, 3) for v in mx))

cam_d = bpy.data.cameras.new("cam")
cam_d.type = "ORTHO"
cam_d.ortho_scale = 1.45
cam = bpy.data.objects.new("cam", cam_d)
sc.collection.objects.link(cam)
# three-quarter front view from above-right (figure faces -Y)
cam.location = (2.2, -3.2, 2.2)
d = Vector((0, 0, 0.5)) - cam.location
cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
sc.camera = cam
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "TEXTURE"
W, H = (300, 380) if N <= 8 else (170, 230)
sc.render.resolution_x = W
sc.render.resolution_y = H
sc.render.film_transparent = False
tmp = []
a0 = f0 if T0 is None else int(round(T0 * sc.render.fps))
a1 = f1 if T1 is None else int(round(T1 * sc.render.fps))
for i in range(N):
    f = a0 + round((a1 - a0) * i / max(1, N - 1))
    sc.frame_set(f)
    p = arm.matrix_world @ hips.head
    cam.location = (2.2 + p.x, -3.2 + p.y, 2.2)
    d = Vector((p.x, p.y, 0.5)) - cam.location
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    path = "/tmp/_fs_%d.png" % i
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    tmp.append((path, f))
from PIL import Image, ImageDraw
strip = Image.new("RGB", (W * N, H + 20), "white")
dr = ImageDraw.Draw(strip)
for i, (p, f) in enumerate(tmp):
    strip.paste(Image.open(p).convert("RGB"), (i * W, 20))
    dr.text((i * W + 5, 4), "f%d  %.2fs" % (f, (f - f0) / sc.render.fps), fill="black")
dr.text((5, H + 6), os.path.basename(src), fill="black")
strip.save(dst)
print("saved", dst)
