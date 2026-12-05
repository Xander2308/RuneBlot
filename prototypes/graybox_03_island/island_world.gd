class_name IslandWorld
extends Node3D
## Builds Level 1 in the look of Alex' island reference: plateaus as chunky rock blocks with
## steep, faceted cliffs in offset strata and an overhanging grass lip; flat comic colours (vertex
## colours, no photo textures); smooth sandy paths; big wooden staircases over the cliffs; a
## stair-bridge over the river; a bright faceted sea with a white foam ring; chunky low-poly pines
## and round trees; golden afternoon light (fights switch to dusk in step 2).

const PACK := "res://assets/models/pack/"
const BATTLE := "res://assets/models/battle/"

const C_GRASS := Color(0.5, 0.66, 0.22)
const C_GRASS_HI := Color(0.63, 0.73, 0.28)
const C_SAND := Color(0.88, 0.7, 0.42)
const C_PATH := Color(0.86, 0.7, 0.48)
const C_ROCK := Color(0.6, 0.56, 0.55)
const C_ROCK_DK := Color(0.42, 0.38, 0.4)
const C_WOOD := Color(0.42, 0.27, 0.16)
const C_WOOD_DK := Color(0.28, 0.17, 0.1)
const C_THATCH := Color(0.8, 0.68, 0.43)
const C_PINE := Color(0.2, 0.42, 0.2)
const C_LEAF := Color(0.42, 0.6, 0.2)
const C_TRUNK := Color(0.38, 0.25, 0.15)

const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;
uniform vec3 deep : source_color = vec3(0.14, 0.4, 0.66);
uniform vec3 shallow : source_color = vec3(0.27, 0.56, 0.78);
uniform vec3 foam : source_color = vec3(0.96, 0.97, 0.97);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(w.x * 0.31 + TIME * 0.9) * 0.28 + cos(w.z * 0.27 + w.x * 0.1 + TIME * 0.7) * 0.24;
}
void fragment() {
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));   // faceted water like the reference
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, d);
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	v.xyz /= v.w;
	float thick = max(VERTEX.z - v.z, 0.0);
	float wob = sin(thick * 3.0 - TIME * 1.4) * 0.15;
	float f = 1.0 - smoothstep(0.5 + wob, 0.9 + wob, thick);
	vec3 col = mix(shallow, deep, smoothstep(0.0, 7.0, thick));
	col *= 0.9 + 0.2 * clamp(NORMAL.y * 0.5 + dot(NORMAL, vec3(0.4, 0.0, 0.3)) * 2.0, 0.0, 1.0);   // facet play
	ALBEDO = mix(col, foam, f);
	ROUGHNESS = 0.35;
	SPECULAR = 0.4;
	ALPHA = mix(0.8, 0.97, smoothstep(0.0, 4.0, thick));
}
"""

var layout: IslandLayout
var nav_region: NavigationRegion3D
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _blockers: StaticBody3D
var _flat_mat: StandardMaterial3D

func build(l: IslandLayout) -> void:
	layout = l
	_rng.seed = 12
	_noise.seed = 3
	_noise.frequency = 0.3
	_flat_mat = StandardMaterial3D.new()
	_flat_mat.vertex_color_use_as_albedo = true
	_flat_mat.vertex_color_is_srgb = true   # colours are picked in sRGB (otherwise everything washes out)
	_flat_mat.roughness = 0.92
	_flat_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_light()
	_sea()
	_land()
	_paths()
	_blockers = StaticBody3D.new()
	_blockers.collision_layer = 1
	_blockers.collision_mask = 0
	add_child(_blockers)
	_terrain_blockers()
	_stairs()
	_bridges()
	_palisade()
	_village(Vector3(IslandLayout.SPAWN.x, 0, IslandLayout.SPAWN.z) + Vector3(-3, 0, -3), 0.35)
	_village(Vector3(IslandLayout.GOAL.x, 0, IslandLayout.GOAL.z) + Vector3(3, 0, -4), PI + 0.5)
	_pastures()
	_docks()
	_vegetation()
	_battle_camp()
	_markers()
	bake_nav()

# ================================================================ light

func _light() -> void:
	var web := LookA.is_web()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.42, 0.6, 0.78)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.74, 0.82)
	e.ambient_light_energy = 0.65
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.0
	e.glow_enabled = true
	e.glow_intensity = 0.4
	e.glow_hdr_threshold = 2.2
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.05
	e.adjustment_contrast = 1.1
	e.ssao_enabled = not web
	e.ssao_intensity = 1.4
	e.ssao_radius = 1.5
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()   # warm afternoon sun from the left, long soft shadows
	sun.rotation_degrees = Vector3(-36, -48, 0)
	sun.light_color = Color(1.0, 0.82, 0.6)
	sun.light_energy = 2.3
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_max_distance = 160.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)

# ================================================================ mesh helpers (flat shaded, vertex colours)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, want := Vector3.ZERO) -> void:
	var n := (b - a).cross(c - a)
	if want != Vector3.ZERO and n.dot(want) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	n = n.normalized()
	for v in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, want: Vector3) -> void:
	_tri(st, a, b, c, col, want)
	_tri(st, a, c, d, col, want)

func _vary(c: Color, amount: float) -> Color:
	var k := 1.0 + _rng.randf_range(-amount, amount)
	return Color(c.r * k, c.g * k, c.b * k)

func _mesh(st: SurfaceTool, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _flat_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

# ================================================================ land

## Rough outline: long edges split into ~3 m pieces, each corner nudged in/out (chunky, hand-made).
func _rough(poly: PackedVector2Array, seg: float, amp: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in poly.size():
		var a := poly[k]
		var b := poly[(k + 1) % poly.size()]
		var n := maxi(1, int(a.distance_to(b) / seg))
		for s in n:
			var p := a.lerp(b, float(s) / n)
			var j := _noise.get_noise_2d(p.x * 0.7, p.y * 0.7) * amp
			var dir := (b - a).normalized()
			out.append(p + Vector2(-dir.y, dir.x) * j)
	return out

func _land() -> void:
	var levels: Array = []   # [polygon, top, bottom, sand?]
	for p in layout.base_polygons():
		levels.append([p, IslandLayout.BASE, IslandLayout.SEA_FLOOR, false])
	for k in IslandLayout.TERRACES.size():
		var t: Array = IslandLayout.TERRACES[k]
		for p in layout.terrace_polygons(k):
			var sand: bool = t[0] == "Strand" or t[0] == "Steg"
			levels.append([p, t[2], IslandLayout.SEA_FLOOR if sand else t[2] - 14.0, sand])
	for lv in levels:
		var poly := _rough(lv[0], 3.0, 0.45)
		_cap(poly, lv[1], lv[3])
		_cliff(poly, lv[1], lv[2], lv[3])
	# sea floor (seen through the river and the bay)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f := IslandLayout.SEA_FLOOR + 0.2
	_quad(st, Vector3(-300, f, -300), Vector3(300, f, -300), Vector3(300, f, 300), Vector3(-300, f, 300), Color(0.75, 0.68, 0.5), Vector3.UP)
	_mesh(st, false)

## Plateau top: Delaunay over the rough edge plus a jittered grid inside, flat with gentle
## per-facet colour play; grass lightens toward the sun side.
func _cap(poly: PackedVector2Array, h: float, sand: bool) -> void:
	var pts := poly.duplicate()
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var step := 3.2
	var y := box.position.y + step * 0.5
	while y < box.end.y:
		var x := box.position.x + step * 0.5
		while x < box.end.x:
			var p := Vector2(x + _rng.randf_range(-1.0, 1.0), y + _rng.randf_range(-1.0, 1.0))
			if Geometry2D.is_point_in_polygon(p, poly) and _edge_dist(p, poly) > 1.2:
				pts.append(p)
			x += step
		y += step
	var tris := Geometry2D.triangulate_delaunay(pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tris.size(), 3):
		var a := pts[tris[i]]
		var b := pts[tris[i + 1]]
		var c := pts[tris[i + 2]]
		var m := (a + b + c) / 3.0
		if not Geometry2D.is_point_in_polygon(m, poly):
			continue
		var base := C_SAND if sand else C_GRASS.lerp(C_GRASS_HI, clampf(0.5 + _noise.get_noise_2d(m.x * 0.15, m.y * 0.15), 0.0, 1.0))
		_tri(st, Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), Vector3(c.x, h, c.y), _vary(base, 0.05), Vector3.UP)
	_mesh(st, false)

func _edge_dist(p: Vector2, poly: PackedVector2Array) -> float:
	var d := INF
	for k in poly.size():
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[k], poly[(k + 1) % poly.size()])))
	return d

## Cliff: a grass lip that hangs over a little, then rock in strata (each band nudged in or out),
## darker toward the bottom. Every facet keeps its own colour – the chunky look of the reference.
func _cliff(poly: PackedVector2Array, top: float, bottom: float, sand: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cw := Geometry2D.is_polygon_clockwise(poly)
	var rows: Array[float] = [top, top - 0.45]
	var hh := top - 0.45
	while hh > bottom + 0.1:
		hh -= _rng.randf_range(1.8, 3.0)
		rows.append(maxf(hh, bottom))
	var n := poly.size()
	# offsets per corner and row (outward positive)
	var off: Array = []
	for r in rows.size():
		var row: Array[float] = []
		for k in n:
			var p := poly[k]
			var o := 0.0
			if r == 0:
				o = 0.25   # grass lip overhang
			elif r > 1:
				o = _noise.get_noise_3d(p.x * 0.5, p.y * 0.5, r * 3.1) * 0.9 - 0.15 * r
			row.append(o)
		off.append(row)
	for k in n:
		var a := poly[k]
		var b := poly[(k + 1) % n]
		var d := (b - a).normalized()
		var out := Vector2(d.y, -d.x) if not cw else Vector2(-d.y, d.x)
		var na := _corner_normal(poly, k, cw)
		var nb := _corner_normal(poly, (k + 1) % n, cw)
		for r in rows.size() - 1:
			var y0: float = rows[r]
			var y1: float = rows[r + 1]
			var a0 := a + na * float(off[r][k])
			var b0 := b + nb * float(off[r][(k + 1) % n])
			var a1 := a + na * float(off[r + 1][k])
			var b1 := b + nb * float(off[r + 1][(k + 1) % n])
			var col: Color
			if r == 0:
				col = C_SAND if sand else C_GRASS.darkened(0.08)
			else:
				col = C_ROCK.lerp(C_ROCK_DK, clampf((top - y0) / 14.0, 0.0, 1.0))
				if sand:
					col = col.lerp(C_SAND, 0.35)
			var want := Vector3(out.x, 0, out.y)
			_quad(st, Vector3(a0.x, y0, a0.y), Vector3(b0.x, y0, b0.y), Vector3(b1.x, y1, b1.y), Vector3(a1.x, y1, a1.y), _vary(col, 0.12), want)
	# underside of the overhanging lip
	_mesh(st, true)

func _corner_normal(poly: PackedVector2Array, k: int, cw: bool) -> Vector2:
	var n := poly.size()
	var p0 := poly[(k - 1 + n) % n]
	var p1 := poly[k]
	var p2 := poly[(k + 1) % n]
	var d1 := (p1 - p0).normalized()
	var d2 := (p2 - p1).normalized()
	var n1 := Vector2(d1.y, -d1.x) if not cw else Vector2(-d1.y, d1.x)
	var n2 := Vector2(d2.y, -d2.x) if not cw else Vector2(-d2.y, d2.x)
	return (n1 + n2).normalized()

## Smooth sandy ribbons for the trodden paths, a hair above the grass.
func _paths() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for path in IslandLayout.PATHS:
		var line := PackedVector2Array()
		for p in path:
			line.append(Vector2(p.x, p.z))
		for poly in Geometry2D.offset_polyline(line, 1.5, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
			var tri := Geometry2D.triangulate_polygon(poly)
			for i in range(0, tri.size(), 3):
				var v: Array[Vector3] = []
				for q in 3:
					var p := poly[tri[i + q]]
					v.append(Vector3(p.x, layout.level_at(p.x, p.y) + 0.06, p.y))
				if absf(v[0].y - v[1].y) > 1.0 or absf(v[0].y - v[2].y) > 1.0:
					continue   # never drape a path down a cliff
				_tri(st, v[0], v[1], v[2], _vary(C_PATH, 0.03), Vector3.UP)
	_mesh(st, false)

func _sea() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(560, 460)
	pm.subdivide_width = 110
	pm.subdivide_depth = 90
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = WATER_SHADER
	pm.material = sm
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ================================================================ blockers + navigation

func _terrain_blockers() -> void:
	var floor_cs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(IslandLayout.W, 1, IslandLayout.H)
	floor_cs.shape = fb
	floor_cs.position = Vector3(IslandLayout.X0 + IslandLayout.W / 2.0, -0.5, IslandLayout.Z0 + IslandLayout.H / 2.0)
	_blockers.add_child(floor_cs)
	for j in IslandLayout.H:
		var start := -1
		for i in IslandLayout.W + 1:
			var cz := IslandLayout.Z0 + j + 0.5
			var blocked := i < IslandLayout.W and not layout.walkable(IslandLayout.X0 + i + 0.5, cz)
			if blocked and start < 0:
				start = i
			elif not blocked and start >= 0:
				_block_box(Vector3(IslandLayout.X0 + (start + i) / 2.0, 1.5, cz), Vector3(i - start, 3, 1))
				start = -1

func _block_box(pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	_blockers.add_child(cs)

func _block_round(pos: Vector3, r: float) -> void:
	if not layout.walkable(pos.x, pos.z):
		return
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = 3.0
	cs.shape = c
	cs.position = Vector3(pos.x, 1.5, pos.z)
	_blockers.add_child(cs)

func bake_nav() -> void:
	nav_region = NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 1.5
	nm.agent_max_climb = 0.25
	nav_region.navigation_mesh = nm
	add_child(nav_region)
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	NavigationServer3D.region_set_navigation_mesh(nav_region.get_rid(), nm)

# ================================================================ wood: stairs, bridges, docks

func _beam(st: SurfaceTool, a: Vector3, b: Vector3, w: float, h: float, col: Color) -> void:
	var d := (b - a)
	var f := d.normalized()
	var side := f.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(f).normalized()
	var sx := side * w / 2.0
	var sy := up * h / 2.0
	var c := [a - sx - sy, a + sx - sy, a + sx + sy, a - sx + sy, b - sx - sy, b + sx - sy, b + sx + sy, b - sx + sy]
	var cen := (a + b) / 2.0
	for q in [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]:
		var p0: Vector3 = c[q[0]]
		var p1: Vector3 = c[q[1]]
		var p2: Vector3 = c[q[2]]
		var p3: Vector3 = c[q[3]]
		var face := (p0 + p1 + p2 + p3) / 4.0
		_quad(st, p0, p1, p2, p3, _vary(col, 0.06), face - cen)

## A staircase that runs out over the cliff like in the reference: treads, two heavy stringers,
## posts down to the ground below and a handrail.
func _stairs() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in IslandLayout.RAMPS:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var w: float = r[2]
		_run(st, a, b, w, true)
	_mesh(st, true)

func _run(st: SurfaceTool, a: Vector3, b: Vector3, w: float, is_stairs: bool) -> void:
	var len := Vector2(b.x - a.x, b.z - a.z).length()
	var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var n := int(len / (0.55 if is_stairs else 0.42))
	var low := minf(layout.walk_height(a.x, a.z), layout.walk_height(b.x, b.z))
	var prev_h := -INF
	for k in n + 1:
		var t := float(k) / n
		var p := Vector3(lerpf(a.x, b.x, t), 0, lerpf(a.z, b.z, t))
		var hgt := layout.walk_height(p.x, p.z)
		if is_stairs and absf(hgt - prev_h) < 0.05 and k > 0 and k < n:
			continue   # flat part on the plateau needs no treads
		prev_h = hgt
		_beam(st, p + Vector3(0, hgt - 0.06, 0) - side * (w / 2.0 - 0.1), p + Vector3(0, hgt - 0.06, 0) + side * (w / 2.0 - 0.1), 0.48 if is_stairs else 0.38, 0.14, _vary(C_WOOD, 0.1))
	for s in [-1.0, 1.0]:
		var prev := Vector3.ZERO
		var m := maxi(2, int(len / 2.4))
		for k in m + 1:
			var t := float(k) / m
			var p: Vector3 = Vector3(lerpf(a.x, b.x, t), 0, lerpf(a.z, b.z, t)) + side * (w / 2.0) * s
			var hgt := layout.walk_height(p.x - side.x * s * 0.5, p.z - side.z * s * 0.5)
			var top := Vector3(p.x, hgt + 1.0, p.z)
			var foot := minf(layout.height(p.x, p.z), hgt) - 0.3
			if not is_stairs:
				foot = maxf(IslandLayout.RIVER_BED, minf(layout.height(p.x, p.z), hgt) - 0.3)
			if foot < low - 0.5 or k == 0 or k == m or is_stairs:
				_beam(st, Vector3(p.x, foot, p.z), top, 0.26, 0.26, C_WOOD_DK)
			if k > 0:
				_beam(st, prev, top, 0.16, 0.16, C_WOOD)
				_beam(st, prev - Vector3(0, 1.05, 0), top - Vector3(0, 1.05, 0), 0.3, 0.42, C_WOOD_DK)   # stringer
			prev = top

func _bridges() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for br in IslandLayout.BRIDGES:
		_run(st, br[0], br[1], br[2], false)
	_mesh(st, true)

func _docks() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(24, 0, -19.5)
	var b := Vector3(17, 0, -25)
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var len := a.distance_to(b)
	for k in int(len / 0.42) + 1:
		var p := a + dir * k * 0.42 + Vector3(0, 1.35, 0)
		_beam(st, p - side * 1.3, p + side * 1.3, 0.38, 0.12, _vary(C_WOOD, 0.1))
	for k in 4:
		for s in [-1.0, 1.0]:
			var p: Vector3 = a + dir * (k * len / 3.0) + side * 1.3 * s
			_beam(st, Vector3(p.x, -2.0, p.z), Vector3(p.x, 1.9, p.z), 0.26, 0.26, C_WOOD_DK)
	_mesh(st, true)

# ================================================================ palisade, villages, pastures

func _palisade() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var poly: Array = IslandLayout.TERRACES[2][1]
	var gate := Vector2(16.6, 3.0)
	var c := Vector2(IslandLayout.BIG_FIGHT.x, IslandLayout.BIG_FIGHT.z)
	for e in [[poly[2], poly[3]], [poly[3], poly[4]], [poly[4], poly[5]], [poly[5], poly[6]]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var n := int(a.distance_to(b) / 0.55)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n)
			p += (c - p).normalized() * 1.4
			if p.distance_to(gate) < 2.6:
				continue
			var h := 2.4 + _rng.randf_range(-0.25, 0.3)
			var y := layout.level_at(p.x, p.y)
			_beam(st, Vector3(p.x, y - 0.3, p.y), Vector3(p.x, y + h, p.y), 0.42, 0.42, _vary(C_WOOD, 0.12))
			_tri(st, Vector3(p.x - 0.21, y + h, p.y), Vector3(p.x + 0.21, y + h, p.y), Vector3(p.x, y + h + 0.5, p.y), C_WOOD_DK, Vector3(0, 0.3, 1))
			_tri(st, Vector3(p.x, y + h, p.y - 0.21), Vector3(p.x, y + h, p.y + 0.21), Vector3(p.x, y + h + 0.5, p.y), C_WOOD_DK, Vector3(1, 0.3, 0))
	_mesh(st, true)
	for bp in [Vector3(-6, 0, -15), Vector3(7, 0, -15), Vector3(13, 0, -2), Vector3(-14, 0, -6)]:
		add_child(LookA.banner(Vector3(bp.x, layout.level_at(bp.x, bp.z), bp.z)))

## Longhouse: timber walls, steep thatch roof down low, crossed gable boards, dark door.
func _house(st: SurfaceTool, pos: Vector3, yaw: float, size: Vector3) -> void:
	var y := layout.level_at(pos.x, pos.z)
	var basis := Basis(Vector3.UP, yaw)
	var o := Vector3(pos.x, y, pos.z)
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	var wall := size.y
	var ridge := wall + size.z * 0.75
	var P := func(x: float, yy: float, z: float) -> Vector3: return o + basis * Vector3(x, yy, z)
	# walls
	var corners := [P.call(-hx, 0, -hz), P.call(hx, 0, -hz), P.call(hx, 0, hz), P.call(-hx, 0, hz)]
	for k in 4:
		var a: Vector3 = corners[k]
		var b: Vector3 = corners[(k + 1) % 4]
		var out := ((a + b) / 2.0 - o)
		out.y = 0
		_quad(st, a, b, b + Vector3(0, wall, 0), a + Vector3(0, wall, 0), _vary(C_WOOD, 0.08), out)
	# gable triangles
	for s in [-1.0, 1.0]:
		_tri(st, P.call(hx * s, wall, -hz), P.call(hx * s, wall, hz), P.call(hx * s, ridge, 0), C_WOOD.darkened(0.1), basis * Vector3(s, 0, 0))
	# roof (overhangs walls and eaves)
	for s in [-1.0, 1.0]:
		_quad(st, P.call(-hx - 0.6, ridge + 0.1, 0), P.call(hx + 0.6, ridge + 0.1, 0), P.call(hx + 0.6, wall - 0.5, (hz + 0.9) * s), P.call(-hx - 0.6, wall - 0.5, (hz + 0.9) * s), _vary(C_THATCH, 0.05), basis * Vector3(0, 1, s))
	# crossed gable boards
	for s in [-1.0, 1.0]:
		for k in [-1.0, 1.0]:
			_beam(st, P.call((hx + 0.6) * s, ridge + 0.1, 0), P.call((hx + 0.6) * s, ridge + 1.3, 0.9 * k), 0.16, 0.16, C_WOOD_DK)
	_quad(st, P.call(-0.6, 0, hz + 0.02), P.call(0.6, 0, hz + 0.02), P.call(0.6, 1.9, hz + 0.02), P.call(-0.6, 1.9, hz + 0.02), Color(0.1, 0.06, 0.04), basis * Vector3(0, 0, 1))
	var ext := Vector3(absf(cos(yaw)) * size.x + absf(sin(yaw)) * size.z, 3, absf(sin(yaw)) * size.x + absf(cos(yaw)) * size.z)
	_block_box(Vector3(pos.x, 1.5, pos.z), ext * 0.9)

func _village(c: Vector3, face: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spots := [[Vector3(-7, 0, -6), 0.15, Vector3(9, 2.4, 5.0)], [Vector3(5, 0, -8), -0.3, Vector3(8, 2.2, 4.6)], [Vector3(-9, 0, 5), 1.35, Vector3(7, 2.2, 4.2)], [Vector3(8, 0, 5), 1.7, Vector3(6, 2.0, 3.8)]]
	for s in spots:
		var off: Vector3 = (s[0] as Vector3).rotated(Vector3.UP, face)
		_house(st, c + off, s[1] + face, s[2])
	_mesh(st, true)
	_fire(c + Vector3(1.0, 0, 0.5).rotated(Vector3.UP, face), false)
	for it in [["barrels.glb", BATTLE, Vector3(3, 0, -3)], ["crates.glb", BATTLE, Vector3(-3, 0, -1.5)], ["cart.glb", PACK, Vector3(3.5, 0, 3.5)], ["well_a.glb", PACK, Vector3(-3, 0, 2.5)]]:
		var p: Vector3 = c + (it[2] as Vector3).rotated(Vector3.UP, face)
		_put(it[1] + it[0], p, _rng.randf() * TAU, 1.1)
		_block_round(p, 0.7)

func _fence_loop(st: SurfaceTool, pts: Array) -> void:
	for k in pts.size():
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[(k + 1) % pts.size()]
		var n := maxi(1, int(a.distance_to(b) / 2.2))
		var prev := Vector3.ZERO
		for s in n + 1:
			var p := a.lerp(b, float(s) / n)
			var y := layout.level_at(p.x, p.z)
			_beam(st, Vector3(p.x, y - 0.2, p.z), Vector3(p.x, y + 1.1, p.z), 0.2, 0.2, C_WOOD_DK)
			var top := Vector3(p.x, y + 0.95, p.z)
			if s > 0:
				_beam(st, prev, top, 0.12, 0.12, C_WOOD)
				_beam(st, prev - Vector3(0, 0.45, 0), top - Vector3(0, 0.45, 0), 0.12, 0.12, C_WOOD)
			prev = top

func _pastures() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_fence_loop(st, [Vector3(-16, 0, -36), Vector3(4, 0, -38.5), Vector3(5, 0, -31.5), Vector3(-3, 0, -28.5), Vector3(-17, 0, -27)])
	_fence_loop(st, [Vector3(12, 0, 28), Vector3(26, 0, 22), Vector3(36, 0, 26), Vector3(34, 0, 36), Vector3(16, 0, 37)])
	_fence_loop(st, [Vector3(38, 0, 12), Vector3(50, 0, 12), Vector3(50, 0, 22), Vector3(40, 0, 22)])
	_mesh(st, true)

# ================================================================ vegetation + rocks

func _pine(st: SurfaceTool, p: Vector3, s: float) -> void:
	var col := _vary(C_PINE, 0.12)
	_beam(st, p + Vector3(0, -0.2, 0), p + Vector3(0, 1.1 * s, 0), 0.32 * s, 0.32 * s, C_TRUNK)
	var y := 0.8 * s
	for k in 3:
		var r := (1.25 - k * 0.3) * s
		var hh := 1.5 * s
		var seg := 7
		var rot := _rng.randf() * TAU
		for i in seg:
			var a0 := rot + TAU * i / seg
			var a1 := rot + TAU * (i + 1) / seg
			var b0 := p + Vector3(cos(a0) * r, y, sin(a0) * r)
			var b1 := p + Vector3(cos(a1) * r, y, sin(a1) * r)
			var tip := p + Vector3(0, y + hh, 0)
			var c := col.lightened(0.08) if i < seg / 2 else col   # sun side a bit lighter
			_tri(st, b0, b1, tip, c, (b0 + b1) / 2.0 - p + Vector3(0, r * 0.6, 0))
			_tri(st, b0, b1, p + Vector3(0, y, 0), col.darkened(0.3), Vector3.DOWN)
		y += hh * 0.55

func _blob(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, detail := 1) -> void:
	var ico := _ico(detail)
	var verts: Array = ico[0]
	var faces: Array = ico[1]
	var vv: Array[Vector3] = []
	for v in verts:
		var q: Vector3 = v * (1.0 + _rng.randf_range(-0.12, 0.12))
		vv.append(c + Vector3(q.x * r.x, q.y * r.y, q.z * r.z))
	for f in faces:
		var a: Vector3 = vv[f[0]]
		var b: Vector3 = vv[f[1]]
		var d: Vector3 = vv[f[2]]
		var m := (a + b + d) / 3.0
		var shade := 1.0 + (m.y - c.y) / maxf(r.y, 0.01) * 0.12
		_tri(st, a, b, d, _vary(Color(col.r * shade, col.g * shade, col.b * shade), 0.05), m - c)

var _ico_cache := {}

func _ico(detail: int) -> Array:
	if _ico_cache.has(detail):
		return _ico_cache[detail]
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i in verts.size():
		verts[i] = (verts[i] as Vector3).normalized()
	var faces: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for d in detail:
		var nf: Array = []
		var mid := {}
		for f in faces:
			var m: Array[int] = []
			for e in [[f[0], f[1]], [f[1], f[2]], [f[2], f[0]]]:
				var key := "%d_%d" % [mini(e[0], e[1]), maxi(e[0], e[1])]
				if not mid.has(key):
					verts.append(((verts[e[0]] + verts[e[1]]) / 2.0).normalized())
					mid[key] = verts.size() - 1
				m.append(mid[key])
			nf.append([f[0], m[0], m[2]])
			nf.append([f[1], m[1], m[0]])
			nf.append([f[2], m[2], m[1]])
			nf.append([m[0], m[1], m[2]])
		faces = nf
	_ico_cache[detail] = [verts, faces]
	return _ico_cache[detail]

func _round_tree(st: SurfaceTool, p: Vector3, s: float) -> void:
	_beam(st, p + Vector3(0, -0.2, 0), p + Vector3(0, 1.6 * s, 0), 0.34 * s, 0.34 * s, C_TRUNK)
	var col := _vary(C_LEAF, 0.12)
	_blob(st, p + Vector3(0, 2.3 * s, 0), Vector3(1.3, 1.15, 1.3) * s, col, 0)
	_blob(st, p + Vector3(0.6 * s, 1.9 * s, 0.3 * s), Vector3(0.8, 0.7, 0.8) * s, col.lightened(0.05), 0)

## Trees in clumps like the reference: thick around the villages and on the forest terrace,
## lines along cliff rims, bushes beside the paths; big grey rocks piled at cliff feet.
func _vegetation() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clumps := [[Vector2(-50, -16), 7.0, 14], [Vector2(-30, -28), 5.0, 8], [Vector2(-48, 6), 7.0, 16], [Vector2(-36, 20), 8.0, 22],
		[Vector2(-20, 28), 6.0, 12], [Vector2(-52, 18), 5.0, 9], [Vector2(-6, -36), 3.5, 5], [Vector2(52, -14), 6.0, 12],
		[Vector2(42, -24), 4.0, 6], [Vector2(54, 10), 5.0, 10], [Vector2(44, 30), 5.0, 8], [Vector2(-16, 14), 3.0, 5]]
	for cl in clumps:
		for k in int(cl[2]):
			var a := _rng.randf() * TAU
			var d := sqrt(_rng.randf()) * float(cl[1])
			var q: Vector2 = cl[0] + Vector2(cos(a), sin(a)) * d
			_tree(st, q)
	# solitary trees and bushes along the paths
	var tries := 0
	var placed := 0
	while placed < 120 and tries < 3000:
		tries += 1
		var x := _rng.randf_range(-56, 56)
		var z := _rng.randf_range(-40, 40)
		var dp := layout.path_distance(x, z)
		if not layout.walkable(x, z) or dp < 2.4 or dp > 6.0:
			continue
		if Vector2(x, z).distance_to(Vector2(IslandLayout.BIG_FIGHT.x, IslandLayout.BIG_FIGHT.z)) < 11.0:
			continue
		if _rng.randf() < 0.3:
			_tree(st, Vector2(x, z))
		else:
			var y := layout.level_at(x, z)
			_blob(st, Vector3(x, y + 0.35, z), Vector3(0.8, 0.55, 0.8) * _rng.randf_range(0.8, 1.4), _vary(C_LEAF.darkened(0.1), 0.1), 0)
		placed += 1
	var veg := _mesh(st, true)
	var vm := _flat_mat.duplicate() as StandardMaterial3D
	vm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER   # trees right in front of the close camera dissolve
	vm.distance_fade_min_distance = 5.0
	vm.distance_fade_max_distance = 9.0
	veg.material_override = vm
	_rocks()

func _tree(st: SurfaceTool, q: Vector2) -> void:
	if not layout.walkable(q.x, q.y) or layout.path_distance(q.x, q.y) < 2.6:
		return
	var y := layout.level_at(q.x, q.y)
	var p := Vector3(q.x, y, q.y)
	if _rng.randf() < 0.62:
		_pine(st, p, _rng.randf_range(0.9, 1.35))
	else:
		_round_tree(st, p, _rng.randf_range(0.8, 1.15))
	_block_round(p, 0.45)

## Grey boulders heaped at the feet of the cliffs (on the lower ground) and a few on top.
func _rocks() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in IslandLayout.TERRACES.size():
		var t: Array = IslandLayout.TERRACES[k]
		if t[0] == "Strand" or t[0] == "Steg":
			continue
		for poly in layout.terrace_polygons(k):
			var cw := Geometry2D.is_polygon_clockwise(poly)
			for e in poly.size():
				var a := poly[e]
				var b := poly[(e + 1) % poly.size()]
				var d := (b - a).normalized()
				var out := Vector2(d.y, -d.x) if not cw else Vector2(-d.y, d.x)
				var n := int(a.distance_to(b) / 5.0)
				for s in n:
					if _rng.randf() > 0.55:
						continue
					var p := a.lerp(b, (s + _rng.randf()) / maxf(n, 1)) + out * _rng.randf_range(0.8, 2.2)
					var ground := layout.height(p.x, p.y)
					if ground < 0.6 or ground > float(t[2]) - 1.0 or layout.path_distance(p.x, p.y) < 2.5:
						continue
					var r := _rng.randf_range(0.9, 2.2)
					_blob(st, Vector3(p.x, ground + r * 0.35, p.y), Vector3(r, r * 0.8, r), _vary(C_ROCK, 0.08), 0)
					_block_round(Vector3(p.x, 0, p.y), r * 0.8)
	for k in 14:   # sea stacks and boulders in the surf
		var a := _rng.randf() * TAU
		var p := Vector2(cos(a) * 64.0, sin(a) * 44.0)
		if layout.height(p.x, p.y) > -2.0:
			continue
		var r := _rng.randf_range(1.2, 3.0)
		_blob(st, Vector3(p.x, r * 0.2, p.y), Vector3(r, r * 0.9, r), _vary(C_ROCK, 0.08), 0)
	_mesh(st, true)

# ================================================================ props, fires, camp, markers

func _put(path: String, pos: Vector3, rot: float, scale: float, keep_material := false) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	pos.y = layout.level_at(pos.x, pos.z) + pos.y
	n.position = pos
	n.rotation.y = rot
	n.scale = Vector3.ONE * scale
	add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not keep_material:
			(mi as MeshInstance3D).material_override = LookA.prop_material()
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n

func _fire(pos: Vector3, big: bool) -> void:
	var f := Node3D.new()
	f.position = Vector3(pos.x, layout.level_at(pos.x, pos.z), pos.z)
	add_child(f)
	var s := 2.0 if big else 1.3
	var bf: Node3D = (load(BATTLE + "bonfire_big.glb") as PackedScene).instantiate()
	bf.scale = Vector3.ONE * s
	bf.position.y = 0.345 * s - 0.06
	f.add_child(bf)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.3)
	l.light_energy = 2.5 if big else 1.6
	l.omni_range = 7.0
	l.position.y = 1.4
	f.add_child(l)
	var fp := LookA.fire_particles()
	fp.position.y = 0.4 * s
	f.add_child(fp)
	var sc := LookA.smoke_column()
	sc.position.y += 1.0
	f.add_child(sc)
	var fl := FireFlicker.new()
	fl.light = l
	f.add_child(fl)
	_block_round(f.position, 0.5 * s)

func _battle_camp() -> void:
	var c := IslandLayout.BIG_FIGHT
	_fire(c + Vector3(-7, 0, -6), true)
	_fire(c + Vector3(6, 0, -8), true)
	_fire(c + Vector3(9, 0, 4), true)
	for k in 10:
		var p := c + Vector3(_rng.randf_range(-9, 9), 0, _rng.randf_range(-8, 7))
		var ax := _put(BATTLE + "axe.glb", p + Vector3(0, 0.06, 0), _rng.randf() * TAU, 1.0, true)
		if ax:
			ax.rotation.x = -PI / 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [Vector2(-12, -12), Vector2(-9, -16), Vector2(12, -12), Vector2(-14, 2)]:
		var r := _rng.randf_range(1.8, 2.8)
		_blob(st, Vector3(q.x, layout.level_at(q.x, q.y) + r * 0.3, q.y), Vector3(r, r * 0.85, r), _vary(C_ROCK, 0.08), 0)
		_block_round(Vector3(q.x, 0, q.y), r * 0.8)
	_mesh(st, true)

func _markers() -> void:
	for a in IslandLayout.AMBUSHES:
		_marker(a[1], ("Hinterhalt · " + a[0]) + (" (Abstecher)" if a[2] else ""), Color(0.85, 0.2, 0.12), 3.0)
	_marker(IslandLayout.BIG_FIGHT, "Großer Kampf", Color(0.95, 0.7, 0.2), 7.0)
	_marker(IslandLayout.GOAL, "Ziel", UiArt.BONE, 3.0)

func _marker(at: Vector3, text: String, col: Color, r: float) -> void:
	var y := layout.walk_height(at.x, at.z)
	var ring := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * r * 2.0
	qm.orientation = PlaneMesh.FACE_Y
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec3 tint : source_color;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float ring = smoothstep(0.8, 0.9, r) * (1.0 - smoothstep(0.93, 1.0, r));
	float dash = step(0.5, fract(atan(UV.y - 0.5, UV.x - 0.5) * 4.0));
	ALBEDO = tint;
	ALPHA = ring * dash * 0.7;
}
"""
	sm.set_shader_parameter("tint", col)
	qm.material = sm
	ring.mesh = qm
	ring.position = Vector3(at.x, y + 0.1, at.z)
	add_child(ring)
	var l := Label3D.new()
	l.text = text.to_upper()
	l.font = UiArt.title_font()
	l.font_size = 64
	l.modulate = Color(col, 0.95)
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.00028
	l.position = Vector3(at.x, y + 3.2, at.z)
	add_child(l)
