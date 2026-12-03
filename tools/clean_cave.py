"""Entfernt Kleinteile (Felsbrocken, Felle, Knochen) vom Höhlenboden, damit der Altar frei steht.
Aufruf: python3 tools/clean_cave.py IN.glb OUT.glb MAX_GROESSE"""
import sys, bpy
src, dst, maxs = sys.argv[1], sys.argv[2], float(sys.argv[3])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = [o for o in bpy.data.objects if o.type == "MESH"][0]
bpy.context.view_layer.objects.active = o
o.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.separate(type="LOOSE")
bpy.ops.object.mode_set(mode="OBJECT")
parts = [p for p in bpy.data.objects if p.type == "MESH"]
removed = 0
for p in parts:
    d = p.dimensions
    if max(d.x, d.y, d.z) < maxs:
        bpy.data.objects.remove(p); removed += 1
print("parts", len(parts), "removed", removed)
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_vertex_color="ACTIVE")
