"""Setzt den geriggten Odin in eine Seher-Pose (über die Schale gebeugt) und backt sie ins Mesh.
Aufruf: python3 tools/pose_odin.py IN_rig.glb OUT_posed.glb"""
import sys, math, bpy
from mathutils import Matrix, Vector
src, dst = sys.argv[1], sys.argv[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
for o in list(bpy.data.objects):
    if o.type == "MESH" and o.name.startswith("Icosphere"):
        bpy.data.objects.remove(o)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="POSE")
P = arm.pose.bones

def rot(name, axis, deg):
    pb = P["mixamorig:" + name]
    bpy.context.view_layer.update()
    head = pb.head.copy()
    R = Matrix.Translation(head) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-head)
    pb.matrix = R @ pb.matrix
    bpy.context.view_layer.update()

# Blender-Koordinaten: Figur schaut nach -Y, Z oben, linke Seite +X
rot("Spine", "X", 10)
rot("Spine1", "X", 8)
rot("Neck", "X", 8)
rot("Head", "X", 14)
rot("LeftArm", "Y", 38)
rot("RightArm", "Y", -38)
rot("LeftArm", "X", -28)
rot("RightArm", "X", -22)
rot("LeftForeArm", "X", -35)
rot("RightForeArm", "X", -30)
bpy.ops.object.mode_set(mode="OBJECT")
for o in bpy.data.objects:
    if o.type == "MESH":
        bpy.context.view_layer.objects.active = o
        for m in o.modifiers:
            if m.type == "ARMATURE":
                bpy.ops.object.modifier_apply(modifier=m.name)
        o.parent = None
bpy.data.objects.remove(arm)
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB")
print("posed")
