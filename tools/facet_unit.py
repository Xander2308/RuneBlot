"""Facet filter for the rigged battle UNITS (variant of tools/facet_rigged.py).

Difference to facet_rigged.py: the glTF exporter linearises Blender's byte colour layer, but the
game's materials use vertex_color_is_srgb = true (Godot decodes sRGB again), which made the units
render about twice as dark as their textures. Here the colour is pre-encoded (c ** (1/2.2)) so the
file stores the texture's sRGB value and Godot shows the true colour. Optional brightness LIFT.

Original description:
Facetten-Filter für GERIGGTE Modelle (Skelett und Gewichte bleiben erhalten).

- entfernt Hilfsobjekte (Meshy legt eine "Icosphere" an)
- mittelt die Textur pro Fläche zu einer Farbe (Vertex-Farben, Ebene "Col")
- flach schattiert, keine Textur, keine UVs
- exportiert glb mit Skin (und Animationen, falls vorhanden und gewünscht)

Usage: python3 tools/facet_unit.py IN.glb OUT.glb [SAT=0.9] [anim|noanim] [LIFT=1.0]
"""
import sys
import bpy
import bmesh
from mathutils import Vector


def main():
    src, dst = sys.argv[1], sys.argv[2]
    sat = float(sys.argv[3]) if len(sys.argv) > 3 else 0.9
    with_anim = (sys.argv[4] if len(sys.argv) > 4 else "noanim") == "anim"
    lift = float(sys.argv[5]) if len(sys.argv) > 5 else 1.0

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o.name.lower().startswith("icosphere"):
            bpy.data.objects.remove(o)

    faces_total = 0
    for obj in [o for o in bpy.data.objects if o.type == "MESH"]:
        me = obj.data
        img = None
        for slot in obj.material_slots:
            if slot.material and slot.material.use_nodes:
                for n in slot.material.node_tree.nodes:
                    if n.type == "TEX_IMAGE" and n.image:
                        img = n.image
                        break
            if img:
                break
        for ca in list(me.color_attributes):
            me.color_attributes.remove(ca)
        bm = bmesh.new()
        bm.from_mesh(me)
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

        col = bm.loops.layers.color.new("Col")
        for f in bm.faces:
            if px and uv:
                uvs = [l[uv].uv for l in f.loops]
                c_uv = sum((Vector(t) for t in uvs), Vector((0, 0))) / len(uvs)
                pts = [c_uv] + [c_uv.lerp(Vector(t), 0.5) for t in uvs]
                c = sum((sample(p.x, p.y) for p in pts), Vector((0, 0, 0))) / len(pts)
            else:
                c = Vector((0.6, 0.6, 0.6))
            grey = (c.x + c.y + c.z) / 3.0
            c = Vector((grey, grey, grey)).lerp(c, sat)
            c = Vector([round(v * 28) / 28 for v in c])
            c = Vector([min(1.0, max(0.0, v * lift)) ** (1.0 / 2.2) for v in c])
            for l in f.loops:
                l[col] = (c.x, c.y, c.z, 1.0)
            f.smooth = False
        faces_total += len(bm.faces)
        bm.to_mesh(me)
        bm.free()
        me.color_attributes.active_color = me.color_attributes["Col"]
        me.color_attributes.render_color_index = me.color_attributes.find("Col")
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

    bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_vertex_color="ACTIVE",
                              export_skins=True, export_animations=with_anim)
    print("OK", dst, "faces", faces_total, "anim" if with_anim else "noanim")


main()
