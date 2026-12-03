"""Procedural low-poly weapons in the Rune Blót facet look (one flat colour per face,
stored as vertex colours "Col", no textures).

Conventions (Godot space after export):
  origin = grip point (centre of the fist)
  +Y     = along the weapon (blade / shaft tip / top of the shield)
  +Z     = "front": cutting edge for blades, outer face for shields, string side for the bow
Sizes are for a 1.0-unit-tall character (hand at ~0.52 height).
In Blender we build with +Z up and -Y front (glTF export converts: Blender -Y -> Godot +Z).

Usage: python3 tools/build_weapons.py OUT_DIR
"""
import sys
import math
import random
import bpy
import bmesh
from mathutils import Vector, Matrix

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/weapons"
random.seed(7)

# palette (linear-ish sRGB values as written into vertex colours; Godot reads them as sRGB)
STEEL = (0.62, 0.64, 0.66)
STEEL_D = (0.42, 0.44, 0.47)
IRON = (0.30, 0.31, 0.33)
WOOD = (0.42, 0.26, 0.15)
WOOD_D = (0.30, 0.18, 0.10)
WOOD_L = (0.55, 0.36, 0.20)
LEATHER = (0.36, 0.20, 0.11)
LEATHER_D = (0.25, 0.14, 0.08)
BRASS = (0.72, 0.56, 0.28)
RED = (0.66, 0.16, 0.12)
BLUE = (0.25, 0.45, 0.70)
WHITE = (0.88, 0.85, 0.78)
KITE_RED = (0.52, 0.14, 0.11)
KITE_BROWN = (0.55, 0.40, 0.27)
FEATHER = (0.86, 0.84, 0.78)
FEATHER_R = (0.62, 0.18, 0.12)
RUNE = (0.35, 0.85, 1.0)


class Builder:
    def __init__(self):
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.color.new("Col")

    def _paint(self, faces, color, jitter=0.035):
        for f in faces:
            j = 1.0 + random.uniform(-jitter, jitter)
            # pre-encode: the exporter linearises the byte colour layer, the game material decodes
            # sRGB again (vertex_color_is_srgb) -> store c**(1/2.2) so the file holds the sRGB value
            c = [min(1.0, max(0.0, v * j)) ** (1.0 / 2.2) for v in color]
            for l in f.loops:
                l[self.col] = (c[0], c[1], c[2], 1.0)
            f.smooth = False

    def add_bm(self, src, color, mat=Matrix.Identity(4), jitter=0.035):
        """append geometry of bmesh src (transformed) with colour"""
        src.transform(mat)
        vmap = {}
        for v in src.verts:
            vmap[v] = self.bm.verts.new(v.co)
        new_faces = []
        for f in src.faces:
            try:
                nf = self.bm.faces.new([vmap[v] for v in f.verts])
                new_faces.append(nf)
            except ValueError:
                pass
        self._paint(new_faces, color, jitter)
        src.free()
        return new_faces

    def box(self, size, center, color, rot=Matrix.Identity(4), taper=None):
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=1.0)
        for v in b.verts:
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
            if taper is not None and v.co.z > 0:
                v.co.x *= taper[0]
                v.co.y *= taper[1]
        m = Matrix.Translation(Vector(center)) @ rot
        return self.add_bm(b, color, m)

    def cyl(self, r1, r2, length, center, color, segs=6, rot=Matrix.Identity(4)):
        b = bmesh.new()
        bmesh.ops.create_cone(b, cap_ends=True, cap_tris=False, segments=segs,
                              radius1=r1, radius2=r2, depth=length)
        m = Matrix.Translation(Vector(center)) @ rot
        return self.add_bm(b, color, m)

    def poly(self, pts2d, thickness, color, z_axis="y", offset=(0, 0, 0), bevel_edge=None):
        """extruded polygon. pts2d in (x, z) plane, extruded along y by thickness (centered)."""
        b = bmesh.new()
        top = [b.verts.new((p[0], -thickness / 2, p[1])) for p in pts2d]
        bot = [b.verts.new((p[0], thickness / 2, p[1])) for p in pts2d]
        b.faces.new(top[::-1])
        b.faces.new(bot)
        n = len(pts2d)
        for i in range(n):
            j = (i + 1) % n
            b.faces.new([top[i], top[j], bot[j], bot[i]])
        bmesh.ops.recalc_face_normals(b, faces=b.faces[:])
        return self.add_bm(b, color, Matrix.Translation(Vector(offset)))

    def sphere(self, r, center, color, subdiv=1, scale=(1, 1, 1)):
        b = bmesh.new()
        bmesh.ops.create_icosphere(b, subdivisions=subdiv, radius=r)
        for v in b.verts:
            v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
        return self.add_bm(b, color, Matrix.Translation(Vector(center)))

    def finish(self, name):
        bm = self.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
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
        me.materials.append(mat)
        return obj


def rot_x(deg):
    return Matrix.Rotation(math.radians(deg), 4, "X")


def rot_y(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Y")


def rot_z(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Z")


# ---------------------------------------------------------------- blades
def sword(name, blade_len, blade_w, guard_w):
    b = Builder()
    grip = 0.085
    # grip (leather) centred on origin, slightly longer below
    b.cyl(0.016, 0.016, grip, (0, 0, 0.0), LEATHER, segs=6)
    # pommel
    b.sphere(0.024, (0, 0, -grip / 2 - 0.016), BRASS, subdiv=1, scale=(1, 0.8, 0.9))
    # cross guard
    gz = grip / 2 + 0.012
    b.box((guard_w, 0.03, 0.022), (0, 0, gz), STEEL_D)
    # blade: flat diamond section, edges along -Y (front) and +Y
    z0 = gz + 0.011
    t = 0.014
    w = blade_w / 2
    tip = z0 + blade_len
    pts_front = [(-w, z0), (w, z0), (w * 0.85, tip - blade_w * 1.1), (0, tip), (-w * 0.85, tip - blade_w * 1.1)]
    # blade body (two-tone: fuller darker strip)
    b.poly(pts_front, t, STEEL)
    b.poly([(-w * 0.28, z0 + 0.02), (w * 0.28, z0 + 0.02), (w * 0.2, tip - blade_w * 1.6), (-w * 0.2, tip - blade_w * 1.6)],
           t * 1.25, STEEL_D)
    return b.finish(name)


def spear():
    b = Builder()
    # shaft from -0.48 (butt) to +0.78, grip at origin
    b.cyl(0.014, 0.012, 1.26, (0, 0, 0.15), WOOD, segs=6)
    # leather wrap at grip
    b.cyl(0.017, 0.017, 0.09, (0, 0, 0), LEATHER, segs=6)
    # iron butt cap
    b.cyl(0.016, 0.012, 0.04, (0, 0, -0.47), IRON, segs=6)
    # socket + leaf head
    b.cyl(0.018, 0.014, 0.06, (0, 0, 0.80), IRON, segs=6)
    z0 = 0.83
    pts = [(0, z0), (0.034, z0 + 0.06), (0.026, z0 + 0.12), (0, z0 + 0.21), (-0.026, z0 + 0.12), (-0.034, z0 + 0.06)]
    b.poly(pts, 0.012, STEEL)
    b.poly([(0, z0 + 0.01), (0.008, z0 + 0.06), (0, z0 + 0.17), (-0.008, z0 + 0.06)], 0.017, STEEL_D)
    return b.finish("spear")


def great_axe():
    b = Builder()
    # long haft, grip (right hand) near the lower end; haft runs -0.12 .. +0.78
    b.cyl(0.02, 0.017, 0.92, (0, 0, 0.33), WOOD, segs=6)
    b.cyl(0.023, 0.023, 0.10, (0, 0, 0.0), LEATHER, segs=6)
    b.cyl(0.023, 0.023, 0.07, (0, 0, 0.42), LEATHER_D, segs=6)
    b.cyl(0.022, 0.018, 0.03, (0, 0, -0.13), IRON, segs=6)
    # head: bearded blade towards -Y (front edge), back spike towards +Y
    zc = 0.70
    b.box((0.05, 0.06, 0.10), (0, 0, zc), IRON)
    # blade profile in (y, z) -> build in x,z plane then rotate so the blade goes to -Y
    pts = [(0.02, zc - 0.05), (0.10, zc - 0.10), (0.20, zc - 0.17), (0.25, zc - 0.10),
           (0.27, zc + 0.02), (0.25, zc + 0.14), (0.19, zc + 0.20), (0.10, zc + 0.10), (0.02, zc + 0.05)]
    faces = b.poly(pts, 0.026, STEEL)
    # bright cutting edge strip
    b.poly([(0.235, zc - 0.115), (0.265, zc - 0.10), (0.285, zc + 0.02), (0.265, zc + 0.15),
            (0.235, zc + 0.14), (0.25, zc + 0.02)], 0.018, (0.80, 0.81, 0.82))
    # back spike
    b.poly([(-0.02, zc - 0.035), (-0.09, zc), (-0.02, zc + 0.035)], 0.03, STEEL_D)
    obj = b.finish("great_axe")
    # rotate so the blade (built along +X) points to -Y (front)
    obj.data.transform(rot_z(-90))
    return obj


def staff():
    b = Builder()
    # gnarled staff: chain of slightly offset segments, grip at origin, bottom at -0.55, top ~ +0.52
    random.seed(11)
    pts = []
    z = -0.56
    x = y = 0.0
    while z < 0.40:
        pts.append(Vector((x, y, z)))
        z += 0.09
        x += random.uniform(-0.012, 0.012)
        y += random.uniform(-0.012, 0.012)
        x *= 0.7
        y *= 0.7
    # crook at the top: bends sideways then curls back
    crook = [Vector((0.01, 0, 0.47)), Vector((0.045, 0, 0.53)), Vector((0.085, 0, 0.555)),
             Vector((0.115, 0, 0.53)), Vector((0.112, 0, 0.485))]
    pts = pts + crook
    for i in range(len(pts) - 1):
        a, c = pts[i], pts[i + 1]
        d = c - a
        L = d.length
        mid = (a + c) / 2
        r = 0.017 if i < len(pts) - 6 else 0.015
        if i % 3 == 1:
            r *= 1.18  # knot
        q = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        col = WOOD_D if i % 2 else WOOD
        b.cyl(r, r * 0.92, L + 0.012, mid, col, segs=6, rot=q)
    # knots
    b.sphere(0.022, (0.012, 0, -0.20), WOOD_D, subdiv=1, scale=(1, 1, 1.3))
    b.sphere(0.02, (-0.012, 0.004, 0.18), WOOD_D, subdiv=1, scale=(1, 1, 1.3))
    # rune stone held in the crook (emissive by colour; factory adds a light/emission)
    b.sphere(0.03, (0.06, 0, 0.495), RUNE, subdiv=1, scale=(1, 0.8, 1.15))
    # leather wrap at the grip
    b.cyl(0.021, 0.021, 0.08, (0, 0, 0), LEATHER, segs=6)
    return b.finish("staff")


# ---------------------------------------------------------------- shields
def round_shield(name, c1, c2, stripe):
    """disc with 4 quadrants (c1/c2 alternating) + diagonal stripe, iron rim, boss.
    Grip (origin) behind the boss; face looks to -Y (Blender) = +Z (Godot)."""
    b = Builder()
    R = 0.19
    T = 0.022
    segs = 16
    for q in range(4):
        col = c1 if q % 2 == 0 else c2
        a0 = q * math.pi / 2
        pts = [(0.0, 0.0)]
        for k in range(5):
            a = a0 + k * (math.pi / 2) / 4
            pts.append((math.cos(a) * R, math.sin(a) * R))
        b.poly(pts, T, col, offset=(0, -0.02, 0))
    if stripe is not None:
        # diagonal band across the face (slightly raised)
        w = 0.022
        d = Vector((math.cos(math.radians(55)), math.sin(math.radians(55))))
        n = Vector((-d.y, d.x))
        L = R * 0.97
        p = [(d * -L + n * w), (d * L + n * w), (d * L - n * w), (d * -L - n * w)]
        b.poly([(v.x, v.y) for v in p], T * 0.4, stripe, offset=(0, -0.02 - T * 0.55, 0))
    # rim
    for k in range(segs):
        a = k * 2 * math.pi / segs
        a2 = (k + 1) * 2 * math.pi / segs
        p1 = Vector((math.cos(a) * R, 0, math.sin(a) * R))
        p2 = Vector((math.cos(a2) * R, 0, math.sin(a2) * R))
        mid = (p1 + p2) / 2 + Vector((0, -0.02, 0))
        d = (p2 - p1)
        q = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        b.cyl(0.011, 0.011, d.length + 0.006, mid, STEEL_D, segs=4, rot=q)
    # boss
    b.sphere(0.045, (0, -0.032, 0), STEEL, subdiv=1, scale=(1, 0.6, 1))
    # grip bar behind
    b.box((0.012, 0.016, 0.09), (0, 0.0, 0), LEATHER)
    obj = b.finish(name)
    obj.data.transform(Matrix.Translation(Vector((0, 0.012, 0))))
    return obj


def kite_shield():
    b = Builder()
    T = 0.024
    # kite outline in (x, z): rounded top, pointed bottom. grip at origin (upper third)
    top = 0.17
    W = 0.15
    outline = []
    for k in range(9):
        a = math.pi * k / 8
        outline.append((math.cos(a) * W, top + math.sin(a) * 0.07))
    outline = outline[::-1]  # left -> right over the top
    outline = [(-W, top)] + outline[1:-1] + [(W, top)]
    right = [(W * 0.95, 0.02), (W * 0.72, -0.16), (W * 0.36, -0.30)]
    left = [(-W * 0.36, -0.30), (-W * 0.72, -0.16), (-W * 0.95, 0.02)]
    full = outline[::-1]  # right->left over top
    full = [(W, top)] + full[1:-1] + [(-W, top)] if False else None
    # build polygon CCW in (x,z): start bottom tip, go up right side, over top, down left side
    ring = [(0, -0.38)] + right[::-1] + [(W, top)]
    for k in range(1, 8):
        a = math.pi * k / 8
        ring.append((math.cos(a) * W, top + math.sin(a) * 0.07))
    ring += [(-W, top)] + left[::-1]
    # split into left (red) and right (brown) halves along x = 0
    rpts = [p for p in ring if p[0] >= -1e-6]
    lpts = [p for p in ring if p[0] <= 1e-6]
    rpts = [(0, -0.38)] + [p for p in ring[1:] if p[0] > 1e-6] + [(0, top + 0.07)]
    lpts = [(0, top + 0.07)] + [p for p in ring[1:] if p[0] < -1e-6] + [(0, -0.38)]
    b.poly(rpts, T, KITE_BROWN, offset=(0, -0.022, 0))
    b.poly(lpts, T, KITE_RED, offset=(0, -0.022, 0))
    # rim around
    pts3 = [Vector((p[0], -0.022, p[1])) for p in ring]
    for i in range(len(pts3)):
        p1, p2 = pts3[i], pts3[(i + 1) % len(pts3)]
        d = p2 - p1
        if d.length < 1e-4:
            continue
        q = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        b.cyl(0.009, 0.009, d.length + 0.004, (p1 + p2) / 2, IRON, segs=4, rot=q)
    # central vertical strip and boss
    b.box((0.02, T * 0.5, 0.5), (0, -0.022 - T * 0.6, -0.08), IRON)
    b.sphere(0.035, (0, -0.04, 0.02), STEEL, subdiv=1, scale=(1, 0.6, 1))
    b.box((0.012, 0.016, 0.09), (0, 0.0, 0), LEATHER)
    obj = b.finish("kite_shield")
    obj.data.transform(Matrix.Translation(Vector((0, 0.012, 0))))
    return obj


# ---------------------------------------------------------------- ranged
def bow():
    """recurve-ish longbow. grip at origin, limbs along +-Z (Blender), string side towards the archer."""
    b = Builder()
    H = 0.40   # half height
    segs = 8
    pts = []
    for k in range(-segs, segs + 1):
        t = k / segs
        z = t * H
        y = 0.07 * (t * t) - 0.012 * (t ** 4)  # limbs bend away (towards +Y = back)
        x = 0.0
        pts.append(Vector((x, y, z)))
    # recurve tips
    pts[0] = pts[0] + Vector((0, -0.02, 0.0))
    pts[-1] = pts[-1] + Vector((0, -0.02, 0.0))
    for i in range(len(pts) - 1):
        a, c = pts[i], pts[i + 1]
        d = c - a
        tt = abs((i + 0.5) / segs - 1)
        r = 0.016 * (1 - 0.55 * tt)
        q = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        b.cyl(r, r * 0.95, d.length + 0.006, (a + c) / 2, WOOD_L if i % 2 else WOOD, segs=5, rot=q)
    b.cyl(0.02, 0.02, 0.08, (0, 0, 0), LEATHER, segs=6)
    # string between tips
    s1, s2 = pts[0], pts[-1]
    d = s2 - s1
    q = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    b.cyl(0.0035, 0.0035, d.length, (s1 + s2) / 2, WHITE, segs=3, rot=q)
    obj = b.finish("bow")
    # limbs bend towards +Y (Blender) = -Z (Godot) = towards the archer, so the string runs between
    # the archer and the grip; the recurve tips flick back towards the target (+Z Godot).
    return obj


def quiver():
    """leather tube with fletched arrows; origin at the centre of the tube's back (strap point).
    Tube axis +Z (tilted on the back by the factory)."""
    b = Builder()
    L = 0.30
    b.cyl(0.05, 0.042, L, (0, 0, 0), LEATHER, segs=7)
    b.cyl(0.054, 0.054, 0.03, (0, 0, L / 2 - 0.01), LEATHER_D, segs=7)
    b.cyl(0.046, 0.046, 0.02, (0, 0, -L / 2 + 0.01), LEATHER_D, segs=7)
    # arrows sticking out
    for k, (dx, dy) in enumerate([(-0.018, 0.0), (0.014, -0.012), (0.012, 0.016), (-0.006, -0.02)]):
        top = L / 2 + 0.07 + 0.012 * (k % 2)
        b.cyl(0.004, 0.004, 0.14, (dx, dy, top - 0.07), WOOD_L, segs=4)
        col = FEATHER if k % 2 == 0 else FEATHER_R
        b.poly([(dx - 0.012, top - 0.05), (dx, top - 0.06), (dx + 0.012, top - 0.05), (dx + 0.006, top),
                (dx - 0.006, top)], 0.004, col, offset=(0, dy, 0))
    # strap
    b.box((0.012, 0.01, 0.34), (0, 0.052, 0.0), LEATHER_D, rot=Matrix.Identity(4))
    obj = b.finish("quiver")
    return obj


def arrow():
    """nocked arrow: origin at the nock (string end), shaft along +Z (Blender) = +Y (Godot)."""
    b = Builder()
    L = 0.5
    b.cyl(0.0045, 0.0045, L, (0, 0, L / 2), WOOD_L, segs=4)
    # head
    b.poly([(-0.012, L - 0.005), (0.012, L - 0.005), (0, L + 0.04)], 0.004, STEEL)
    # fletching (two crossed vanes)
    b.poly([(0, 0.01), (0.016, 0.02), (0.016, 0.08), (0, 0.09)], 0.003, FEATHER_R)
    b.poly([(0, 0.01), (-0.016, 0.02), (-0.016, 0.08), (0, 0.09)], 0.003, FEATHER)
    obj = b.finish("arrow")
    return obj


def export(obj, path):
    for o in bpy.data.objects:
        o.select_set(o == obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_vertex_color="ACTIVE", export_normals=True, export_materials="EXPORT")
    print("OK", path, len(obj.data.polygons), "faces")


def main():
    import os
    os.makedirs(OUT, exist_ok=True)
    makers = {
        "sword": lambda: sword("sword", 0.36, 0.05, 0.12),
        "short_sword": lambda: sword("short_sword", 0.24, 0.046, 0.10),
        "spear": spear,
        "great_axe": great_axe,
        "staff": staff,
        "round_shield_red_blue": lambda: round_shield("round_shield_red_blue", RED, BLUE, WHITE),
        "round_shield_blue_white": lambda: round_shield("round_shield_blue_white", BLUE, WHITE, None),
        "kite_shield": kite_shield,
        "bow": bow,
        "quiver": quiver,
        "arrow": arrow,
    }
    for name, fn in makers.items():
        bpy.ops.wm.read_factory_settings(use_empty=True)
        obj = fn()
        export(obj, os.path.join(OUT, name + ".glb"))


main()
