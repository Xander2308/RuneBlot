"""Inspect a rigged/animated Meshy glb: objects, bones (rest heads), actions, bbox.
Usage: python3 tools/chars_inspect.py IN.glb [bones]"""
import sys
import bpy
from mathutils import Vector

src = sys.argv[1]
show_bones = len(sys.argv) > 2 and sys.argv[2] == "bones"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
for o in bpy.data.objects:
    print("OBJ", o.name, o.type, tuple(round(v, 3) for v in o.location),
          tuple(round(v, 3) for v in o.rotation_euler), tuple(round(v, 3) for v in o.scale),
          "parent=", o.parent.name if o.parent else None)
    if o.type == "MESH":
        vs = [o.matrix_world @ v.co for v in o.data.vertices]
        mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        print("   faces", len(o.data.polygons), "bbox", tuple(round(v, 3) for v in mn), tuple(round(v, 3) for v in mx))
    if o.type == "ARMATURE" and show_bones:
        for b in o.data.bones:
            h = o.matrix_world @ b.head_local
            t = o.matrix_world @ b.tail_local
            print("   BONE", b.name, tuple(round(v, 3) for v in h), tuple(round(v, 3) for v in t))
for a in bpy.data.actions:
    print("ACTION", a.name, tuple(a.frame_range), "fps", bpy.context.scene.render.fps)
