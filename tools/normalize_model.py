"""Facetten-Filter für Rune Blót.

Bringt jedes Rohmodell (z. B. von Meshy) in den gemeinsamen Stil:
- alle Teile zu einem Objekt verbinden, Boden mittig auf y=0, feste Höhe
- auf ein Flächenbudget reduzieren
- Textur pro Fläche zu EINER Farbe mitteln (Facetten-Look), leicht posterisiert
- flach schattiert, ohne Textur als glb mit Vertex-Farben exportieren

Aufruf:  python3 tools/normalize_model.py IN.glb OUT.glb HOEHE MAX_FLAECHEN [SAETTIGUNG]
"""
import sys
import bpy
import bmesh
from mathutils import Vector


def main():
    src, dst = sys.argv[1], sys.argv[2]
    height = float(sys.argv[3])
    max_faces = int(sys.argv[4])
    sat = float(sys.argv[5]) if len(sys.argv) > 5 else 0.9

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in bpy.context.scene.objects:
        o.select_set(o in meshes)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Bild der Grundfarbe finden
    img = None
    for slot in obj.material_slots:
        if slot.material and slot.material.use_nodes:
            for n in slot.material.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image:
                    img = n.image
                    break
        if img:
            break

    # Flächen reduzieren
    faces = len(obj.data.polygons)
    if faces > max_faces:
        mod = obj.modifiers.new("dec", "DECIMATE")
        mod.ratio = max_faces / faces
        bpy.ops.object.modifier_apply(modifier=mod.name)

    me = obj.data
    # Vorhandene Vertex-Farben (oft nur Weiß) entfernen, sonst überdecken sie unsere
    for ca in list(me.color_attributes):
        me.color_attributes.remove(ca)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    uv = bm.loops.layers.uv.active

    px = None
    if img:
        w, h = img.size
        px = list(img.pixels[:])

    def sample(u, v):
        x = int((u % 1.0) * (w - 1))
        y = int((v % 1.0) * (h - 1))
        i = (y * w + x) * 4
        return Vector(px[i:i + 3])

    col_layer = bm.loops.layers.color.new("Col")
    for f in bm.faces:
        if px and uv:
            uvs = [l[uv].uv for l in f.loops]
            c_uv = sum((Vector(t) for t in uvs), Vector((0, 0))) / len(uvs)
            pts = [c_uv] + [c_uv.lerp(Vector(t), 0.5) for t in uvs]
            c = sum((sample(p.x, p.y) for p in pts), Vector((0, 0, 0))) / len(pts)
        else:
            c = Vector((0.6, 0.6, 0.6))
        # leicht entsättigen und posterisieren: ruhiger, einheitlicher Look
        grey = (c.x + c.y + c.z) / 3.0
        c = Vector((grey, grey, grey)).lerp(c, sat)
        c = Vector([round(v * 28) / 28 for v in c])
        for l in f.loops:
            l[col_layer] = (c.x, c.y, c.z, 1.0)
        f.smooth = False

    bm.to_mesh(me)
    bm.free()
    me.color_attributes.active_color = me.color_attributes["Col"]
    me.color_attributes.render_color_index = me.color_attributes.find("Col")

    # Boden mittig, feste Höhe
    vs = [obj.matrix_world @ v.co for v in me.vertices]
    mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    size_up = mx.z - mn.z  # Blender: Z ist oben
    s = height / size_up if size_up > 0 else 1.0
    center = Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
    for v in me.vertices:
        v.co = (v.co - center) * s

    # Material: nur Vertex-Farbe, rau, kein Metall
    mat = bpy.data.materials.new("Facet")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    me.materials.clear()
    me.materials.append(mat)
    for uvl in list(me.uv_layers):
        me.uv_layers.remove(uvl)

    bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", use_selection=False,
                              export_vertex_color="ACTIVE", export_normals=True)
    print("OK", dst, "faces", len(me.polygons), "texture" if img else "no texture")


main()
