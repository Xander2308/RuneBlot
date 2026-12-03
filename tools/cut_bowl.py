"""Entfernt Wasserfläche und Boden im Inneren der Altar-Schale, damit die Welt darin sichtbar ist.
Aufruf: python3 tools/cut_bowl.py IN.glb OUT.glb RADIUS MIN_Z"""
import sys, math, bpy, bmesh
src, dst, rad, minz = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = [o for o in bpy.data.objects if o.type == "MESH"][0]
bm = bmesh.new(); bm.from_mesh(o.data)
cx, cy = -0.033, -0.023
dead = []
for f in bm.faces:
    c = f.calc_center_median()
    if math.hypot(c.x - cx, c.y - cy) < rad and c.z > minz and f.normal.z > 0.5:
        dead.append(f)
bmesh.ops.delete(bm, geom=dead, context="FACES")
bm.to_mesh(o.data); bm.free()
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_vertex_color="ACTIVE")
print("removed", len(dead))
