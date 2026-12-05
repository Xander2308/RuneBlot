class_name IslandWorld
extends Node3D
## Builds Level 1 in the look of Alex' island reference: plateaus as chunky rock blocks with
## steep, faceted cliffs in offset strata and an overhanging grass lip; flat comic colours (vertex
## colours, no photo textures); smooth sandy paths; big wooden staircases over the cliffs; a
## stair-bridge over the river; a bright faceted sea with a white foam ring; chunky low-poly pines
## and round trees; golden afternoon light (fights switch to dusk in step 2).

const PACK := "res://assets/models/pack/"
const BATTLE := "res://assets/models/battle/"

const C_GRASS := Color(0.6, 0.65, 0.3)
const C_GRASS_HI := Color(0.71, 0.71, 0.36)
const C_SAND := Color(0.85, 0.7, 0.47)
const C_PATH := Color(0.82, 0.68, 0.5)
const C_ROCK := Color(0.58, 0.52, 0.55)
const C_ROCK_DK := Color(0.44, 0.39, 0.45)
const C_WOOD := Color(0.42, 0.27, 0.16)
const C_WOOD_DK := Color(0.28, 0.17, 0.1)
const C_THATCH := Color(0.8, 0.68, 0.43)
const C_PINE := Color(0.34, 0.5, 0.25)
const C_LEAF := Color(0.52, 0.65, 0.26)
const C_TRUNK := Color(0.38, 0.25, 0.15)
const C_BOULDER := Color(0.6, 0.56, 0.62)
const C_FOAM := Color(0.95, 0.96, 0.97)
const C_SEA := Color(0.2, 0.43, 0.69)

const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
varying vec3 wpos;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(w.x * 0.21 + TIME * 0.6) * 0.07 + cos(w.z * 0.18 + w.x * 0.07 + TIME * 0.5) * 0.06;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	if (n.y < 0.0) { n = -n; }
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = pow(COLOR.rgb, vec3(2.2));   // vertex colours are sRGB
	ROUGHNESS = 0.6;
	SPECULAR = 0.25;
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
	_animals()
	_ships()
	_markers()
	bake_nav()

# ================================================================ light

func _light() -> void:
	var web := LookA.is_web()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.3, 0.5, 0.72)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.78, 0.74, 0.8)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.18
	e.glow_enabled = true
	e.glow_intensity = 0.3
	e.glow_hdr_threshold = 2.2
	e.adjustment_enabled = true
	e.adjustment_saturation = 0.95
	e.adjustment_contrast = 1.08
	e.ssao_enabled = not web
	e.ssao_intensity = 2.6
	e.ssao_radius = 2.2
	e.ssao_power = 1.4
	e.fog_enabled = true   # soft haze over the sea, like the reference
	e.fog_light_color = Color(0.62, 0.72, 0.85)
	e.fog_density = 0.0006
	e.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()   # low, warm late-afternoon sun from the front left
	sun.rotation_degrees = Vector3(-30, -55, 0)
	sun.light_color = Color(1.0, 0.8, 0.56)
	sun.light_energy = 2.6
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 170.0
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

## The island: plateaus as rock blocks. Lowest level gets a sand beach slope on the sea sides
## facing the camera (like the reference), everything else drops in steep facets into the water.
func _land() -> void:
	for p in layout.base_polygons():
		var poly := _rough(p, 5.0, 0.7)
		_cap(poly, IslandLayout.BASE)
		_cliff(poly, IslandLayout.BASE, true)
	for k in IslandLayout.TERRACES.size():
		var t: Array = IslandLayout.TERRACES[k]
		if t[0] == "Strand":
			continue   # the beach is a slope now (see _cliff)
		for p in layout.terrace_polygons(k):
			var poly := _rough(p, 5.0, 0.7)
			_cap(poly, t[2], t[0] == "Steg")
			_cliff(poly, t[2], false, t[0] == "Steg")

## Plateau top: big Delaunay facets, a soft swell away from paths so the light plays on the
## facets, olive grass lighter toward the sun.
func _cap(poly: PackedVector2Array, h: float, sand := false) -> void:
	var pts := poly.duplicate()
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var step := 5.0
	var y := box.position.y + step * 0.5
	while y < box.end.y:
		var x := box.position.x + step * 0.5
		while x < box.end.x:
			var p := Vector2(x + _rng.randf_range(-1.6, 1.6), y + _rng.randf_range(-1.6, 1.6))
			if Geometry2D.is_point_in_polygon(p, poly) and _edge_dist(p, poly) > 1.5:
				pts.append(p)
			x += step
		y += step
	var hts := PackedFloat32Array()
	for p in pts:
		var lift := 0.0
		if _edge_dist(p, poly) > 2.0 and layout.path_distance(p.x, p.y) > 4.0:
			lift = (_noise.get_noise_2d(p.x * 0.25, p.y * 0.25) * 0.5 + 0.5) * 0.45
		hts.append(h + lift)
	var tris := Geometry2D.triangulate_delaunay(pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tris.size(), 3):
		var ia := tris[i]
		var ib := tris[i + 1]
		var ic := tris[i + 2]
		var m := (pts[ia] + pts[ib] + pts[ic]) / 3.0
		if not Geometry2D.is_point_in_polygon(m, poly):
			continue
		var base := C_SAND if sand else C_GRASS.lerp(C_GRASS_HI, clampf(0.5 + _noise.get_noise_2d(m.x * 0.08, m.y * 0.08) * 1.2, 0.0, 1.0))
		_tri(st, Vector3(pts[ia].x, hts[ia], pts[ia].y), Vector3(pts[ib].x, hts[ib], pts[ib].y), Vector3(pts[ic].x, hts[ic], pts[ic].y), _vary(base, 0.035), Vector3.UP)
	_mesh(st, false)

func _edge_dist(p: Vector2, poly: PackedVector2Array) -> float:
	var d := INF
	for k in poly.size():
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[k], poly[(k + 1) % poly.size()])))
	return d

## Cliff like the reference: the grass breaks over the edge in a darker chamfer, then one big
## facet band leaning slightly outward to the foot, broken once at a random height so the wall
## reads as a few large slabs. Sea sides facing the camera on the lowest level become a sand
## beach slope instead. A crisp foam ribbon runs along the waterline.
func _cliff(poly: PackedVector2Array, top: float, is_base: bool, sand := false) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foam := SurfaceTool.new()
	foam.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cw := Geometry2D.is_polygon_clockwise(poly)
	var n := poly.size()
	var nrm: Array[Vector2] = []
	var foot: Array[float] = []
	var beach: Array[bool] = []
	var mid_t: Array[float] = []
	var mid_o: Array[float] = []
	for k in n:
		var cn := _corner_normal(poly, k, cw)
		nrm.append(cn)
		var outside := poly[k] + cn * 2.5
		var g := layout.height(outside.x, outside.y)
		var f := g if g > 0.5 else -1.6   # water: the wall dives below the surface
		foot.append(minf(f, top - 0.5))
		beach.append(is_base and g < 0.0 and cn.y > 0.25)   # sea side facing the camera
		mid_t.append(_rng.randf_range(0.35, 0.65))
		mid_o.append(_rng.randf_range(-0.5, 0.7))
	for k in n:
		var k2 := (k + 1) % n
		var a := poly[k]
		var b := poly[k2]
		var d := (b - a).normalized()
		var out := Vector2(d.y, -d.x) if not cw else Vector2(-d.y, d.x)
		var want := Vector3(out.x, 0.15, out.y)
		var grass_dk := (C_SAND if sand else C_GRASS).darkened(0.18)
		if beach[k] and beach[k2]:
			# grass lip → low rock wall → sand strip sloping into the water
			var pa := [Vector3(a.x, top, a.y), Vector3(a.x + nrm[k].x * 0.55, top - 0.7, a.y + nrm[k].y * 0.55),
				Vector3(a.x + nrm[k].x * 1.3, 1.5, a.y + nrm[k].y * 1.3), Vector3(a.x + nrm[k].x * 4.8, 0.2, a.y + nrm[k].y * 4.8),
				Vector3(a.x + nrm[k].x * 6.3, -1.5, a.y + nrm[k].y * 6.3)]
			var pb := [Vector3(b.x, top, b.y), Vector3(b.x + nrm[k2].x * 0.55, top - 0.7, b.y + nrm[k2].y * 0.55),
				Vector3(b.x + nrm[k2].x * 1.3, 1.5, b.y + nrm[k2].y * 1.3), Vector3(b.x + nrm[k2].x * 4.8, 0.2, b.y + nrm[k2].y * 4.8),
				Vector3(b.x + nrm[k2].x * 6.3, -1.5, b.y + nrm[k2].y * 6.3)]
			var cols := [grass_dk, C_ROCK, _vary(C_SAND, 0.04), C_SAND.darkened(0.15)]
			for r in 4:
				_quad(st, pa[r], pb[r], pb[r + 1], pa[r + 1], _vary(cols[r], 0.06), Vector3(out.x, 0.6 if r == 1 else 1.0, out.y))
			_foam_strip(foam, Vector2(pa[3].x, pa[3].z), Vector2(pb[3].x, pb[3].z), out, 0.9)
			continue
		var lean := 0.12
		var A := [Vector3(a.x, top, a.y)]
		var B := [Vector3(b.x, top, b.y)]
		var ca := a + nrm[k] * 0.55
		var cb := b + nrm[k2] * 0.55
		A.append(Vector3(ca.x, top - 0.7, ca.y))
		B.append(Vector3(cb.x, top - 0.7, cb.y))
		var ya := lerpf(top - 0.7, foot[k], mid_t[k])
		var yb := lerpf(top - 0.7, foot[k2], mid_t[k2])
		var ma := ca + nrm[k] * ((top - ya) * lean + mid_o[k])
		var mb := cb + nrm[k2] * ((top - yb) * lean + mid_o[k2])
		A.append(Vector3(ma.x, ya, ma.y))
		B.append(Vector3(mb.x, yb, mb.y))
		var fa := ca + nrm[k] * ((top - foot[k]) * lean)
		var fb := cb + nrm[k2] * ((top - foot[k2]) * lean)
		A.append(Vector3(fa.x, foot[k] - 0.6, fa.y))
		B.append(Vector3(fb.x, foot[k2] - 0.6, fb.y))
		# chamfer (grass), then two slabs of rock: each quad split on alternating diagonals
		_quad(st, A[0], B[0], B[1], A[1], _vary(grass_dk, 0.05), want)
		for r in [1, 2]:
			var col := C_ROCK.lerp(C_ROCK_DK, 0.15 + 0.35 * (r - 1))
			if sand:
				col = col.lerp(C_SAND, 0.4)
			if (k + r) % 2 == 0:
				_tri(st, A[r], B[r], B[r + 1], _vary(col, 0.09), want)
				_tri(st, A[r], B[r + 1], A[r + 1], _vary(col, 0.09), want)
			else:
				_tri(st, A[r], B[r], A[r + 1], _vary(col, 0.09), want)
				_tri(st, B[r], B[r + 1], A[r + 1], _vary(col, 0.09), want)
		if foot[k] < 0.0 and foot[k2] < 0.0:
			var wa := ca + nrm[k] * ((top - 0.0) * lean)
			var wb := cb + nrm[k2] * ((top - 0.0) * lean)
			_foam_strip(foam, wa, wb, out, 0.6)
	_mesh(st, true)
	var fm := foam.commit()
	if fm.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.mesh = fm
		mi.material_override = _flat_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

## A crisp white band on the water hugging the shore (width jittered, low-poly).
func _foam_strip(st: SurfaceTool, a: Vector2, b: Vector2, out: Vector2, w: float) -> void:
	var y := 0.14
	var wa := w * _rng.randf_range(0.7, 1.3)
	var wb := w * _rng.randf_range(0.7, 1.3)
	var a2 := a + out * wa
	var b2 := b + out * wb
	_quad(st, Vector3(a.x - out.x * 0.3, y, a.y - out.y * 0.3), Vector3(b.x - out.x * 0.3, y, b.y - out.y * 0.3), Vector3(b2.x, y, b2.y), Vector3(a2.x, y, a2.y), C_FOAM, Vector3.UP)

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

## Smooth sandy ribbons for the trodden paths; the way down to the lower bridge is stepping stones.
func _paths() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pi in IslandLayout.PATHS.size():
		var path: Array = IslandLayout.PATHS[pi]
		if pi == 3:
			_stepping_stones(st, path)
			continue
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

func _stepping_stones(st: SurfaceTool, path: Array) -> void:
	for k in path.size() - 1:
		var a: Vector3 = path[k]
		var b: Vector3 = path[k + 1]
		var n := int(a.distance_to(b) / 0.9)
		for i in n:
			for row in [-1.0, 0.0, 1.0]:
				if _rng.randf() < 0.25:
					continue
				var p := a.lerp(b, (i + _rng.randf_range(0.0, 0.6)) / n)
				var side := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
				p += side * row * 0.95 + Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.2, 0.2))
				var y := layout.level_at(p.x, p.z) + 0.07
				var r := _rng.randf_range(0.32, 0.5)
				var seg := 6
				var rot := _rng.randf() * TAU
				var col := _vary(Color(0.66, 0.63, 0.66), 0.08)
				for s in seg:
					var a0 := rot + TAU * s / seg
					var a1 := rot + TAU * (s + 1) / seg
					_tri(st, Vector3(p.x, y, p.z), Vector3(p.x + cos(a0) * r, y, p.z + sin(a0) * r), Vector3(p.x + cos(a1) * r, y, p.z + sin(a1) * r), col, Vector3.UP)

func _sea() -> void:
	var pts := PackedVector2Array()
	var step := 6.0
	var y := -230.0
	while y <= 230.0:
		var x := -280.0
		while x <= 280.0:
			var j := step * 0.42 if absf(x) < 270.0 and absf(y) < 225.0 else 0.0
			pts.append(Vector2(x + _rng.randf_range(-j, j), y + _rng.randf_range(-j, j)))
			x += step if absf(x) < 110 and absf(y) < 90 else step * 2.5
		y += step if absf(y) < 90 else step * 2.5
	var tris := Geometry2D.triangulate_delaunay(pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tris.size(), 3):
		var a := pts[tris[i]]
		var b := pts[tris[i + 1]]
		var c := pts[tris[i + 2]]
		var col := _vary(C_SEA, 0.11)
		col = col.lerp(Color(0.3, 0.52, 0.76), clampf(_noise.get_noise_2d(a.x * 0.03, a.y * 0.03), 0.0, 0.4))
		_tri(st, Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(c.x, 0, c.y), col, Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = WATER_SHADER
	mi.material_override = sm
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
	var a := Vector3(27, 0, -19)
	var b := Vector3(21.5, 0, -25.5)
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
	# roof: two thick thatch slabs (the reference shows their edges), overhanging walls and eaves
	for s in [-1.0, 1.0]:
		var r0: Vector3 = P.call(0, ridge, 0.0)
		var r1: Vector3 = P.call(0, wall - 0.55, (hz + 0.9) * s)
		var axis := (basis * Vector3.RIGHT)
		var mid := (r0 + r1) / 2.0
		var down := (r1 - r0)
		var thick := down.cross(axis).normalized() * (0.22 if s > 0 else -0.22)
		var hl := axis * (hx + 0.7)
		var c0 := r0 - hl + thick
		var c1 := r0 + hl + thick
		var c2 := r1 + hl + thick
		var c3 := r1 - hl + thick
		var col := _vary(C_THATCH, 0.05)
		_quad(st, c0, c1, c2, c3, col, thick)
		_quad(st, c3, c2, c2 - thick * 2.0, c3 - thick * 2.0, col.darkened(0.25), down)
		_quad(st, c0 - thick * 2.0, c1 - thick * 2.0, c2 - thick * 2.0, c3 - thick * 2.0, col.darkened(0.4), -thick)
		for e in [-1.0, 1.0]:
			var q0: Vector3 = r0 + hl * e + thick
			var q1: Vector3 = r1 + hl * e + thick
			_quad(st, q0, q1, q1 - thick * 2.0, q0 - thick * 2.0, col.darkened(0.2), axis * e)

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
	var spots := [[Vector3(-8, 0, -6), 0.15, Vector3(11, 2.9, 6.0)], [Vector3(6, 0, -8), -0.3, Vector3(10, 2.7, 5.5)], [Vector3(-10, 0, 6), 1.35, Vector3(8.5, 2.6, 5.0)], [Vector3(9, 0, 5), 1.7, Vector3(7, 2.4, 4.5)]]
	for s in spots:
		var off: Vector3 = (s[0] as Vector3).rotated(Vector3.UP, face)
		_house(st, c + off, s[1] + face, s[2])
	_mesh(st, true)
	for s in [0, 1]:   # chimney smoke from two houses, like the reference
		var off: Vector3 = (spots[s][0] as Vector3).rotated(Vector3.UP, face)
		var sm := LookA.smoke_column()
		sm.position = c + off + Vector3(0, layout.level_at(c.x + off.x, c.z + off.z) + 4.5, 0)
		add_child(sm)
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
	_beam(st, p + Vector3(0, -0.2, 0), p + Vector3(0, 1.7 * s, 0), 0.3 * s, 0.3 * s, C_TRUNK)
	var col := _vary(C_LEAF, 0.12)
	for k in 4:   # a cluster of balls, like the reference's deciduous trees
		var a := TAU * k / 4.0 + _rng.randf()
		var off := Vector3(cos(a) * 0.55, _rng.randf_range(-0.2, 0.35), sin(a) * 0.55) * s
		_blob(st, p + Vector3(0, 2.4 * s, 0) + off, Vector3.ONE * _rng.randf_range(0.7, 0.95) * s, col.lightened(_rng.randf_range(0.0, 0.1)), 0)
	_blob(st, p + Vector3(0, 3.0 * s, 0), Vector3.ONE * 0.8 * s, col.lightened(0.08), 0)

func _vegetation() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clumps := [[Vector2(-50, -16), 7.0, 14], [Vector2(-30, -28), 5.0, 8], [Vector2(-48, 6), 7.0, 16], [Vector2(-36, 20), 8.0, 22],
		[Vector2(-20, 28), 6.0, 12], [Vector2(-52, 18), 5.0, 9], [Vector2(-6, -36), 3.5, 5], [Vector2(52, -14), 6.0, 12],
		[Vector2(42, -24), 4.0, 6], [Vector2(54, 10), 5.0, 10], [Vector2(44, 30), 5.0, 8], [Vector2(-16, 14), 3.0, 5],
		[Vector2(-44, 26), 6.0, 14], [Vector2(-28, 30), 6.0, 12], [Vector2(-8, 30), 4.0, 6], [Vector2(48, 32), 5.0, 9], [Vector2(12, 34), 4.0, 6], [Vector2(-56, 2), 4.0, 7]]
	for cl in clumps:
		for k in int(cl[2]):
			var a := _rng.randf() * TAU
			var d := sqrt(_rng.randf()) * float(cl[1])
			var q: Vector2 = cl[0] + Vector2(cos(a), sin(a)) * d
			_tree(st, q)
	# solitary trees and bushes along the paths
	var tries := 0
	var placed := 0
	while placed < 360 and tries < 9000:
		tries += 1
		var x := _rng.randf_range(-56, 56)
		var z := _rng.randf_range(-40, 40)
		var dp := layout.path_distance(x, z)
		if not layout.walkable(x, z) or dp < 2.4 or dp > 9.0:
			continue
		if Vector2(x, z).distance_to(Vector2(IslandLayout.BIG_FIGHT.x, IslandLayout.BIG_FIGHT.z)) < 11.0:
			continue
		var y := layout.level_at(x, z)
		var roll := _rng.randf()
		if roll < 0.22:
			_tree(st, Vector2(x, z))
		elif roll < 0.55:
			for b in 3:   # bush: a few balls
				_blob(st, Vector3(x + _rng.randf_range(-0.6, 0.6), y + 0.35, z + _rng.randf_range(-0.6, 0.6)), Vector3(0.6, 0.5, 0.6) * _rng.randf_range(0.8, 1.3), _vary(C_LEAF.darkened(0.08), 0.1), 0)
		elif roll < 0.85:
			_fern(st, Vector3(x, y, z), _rng.randf_range(0.7, 1.2), _vary(Color(0.36, 0.56, 0.24), 0.1))
		else:
			_fern(st, Vector3(x, y, z), _rng.randf_range(0.5, 0.8), _vary(Color(0.78, 0.36, 0.16), 0.1))
		placed += 1
	_rims(st)
	var veg := _mesh(st, true)
	var vm := _flat_mat.duplicate() as StandardMaterial3D
	vm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER   # trees right in front of the close camera dissolve
	vm.distance_fade_min_distance = 5.0
	vm.distance_fade_max_distance = 9.0
	veg.material_override = vm
	_rocks()

## Spiky leaf plant (agave/fern), green or rust-red like the reference's accents.
func _fern(st: SurfaceTool, p: Vector3, s: float, col: Color) -> void:
	var n := 7
	for i in n:
		var a := TAU * i / n + _rng.randf_range(-0.2, 0.2)
		var len := _rng.randf_range(0.8, 1.2) * s
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * 0.16 * s
		var tip := p + dir * len + Vector3(0, 0.7 * s, 0)
		var base := p + Vector3(0, 0.05, 0)
		_tri(st, base - side, base + side, tip, col.lightened(0.05 * (i % 2)), Vector3.UP + dir)
		_tri(st, base + side, base - side, tip, col.darkened(0.1), Vector3.UP - dir)

## Trees and bushes lining the plateau rims – the reference frames every terrace this way.
func _rims(st: SurfaceTool) -> void:
	for k in IslandLayout.TERRACES.size():
		var t: Array = IslandLayout.TERRACES[k]
		if t[0] == "Strand" or t[0] == "Steg" or t[0] == "Kampfplateau":
			continue
		for poly in layout.terrace_polygons(k):
			var c := Vector2.ZERO
			for q in poly:
				c += q
			c /= poly.size()
			for e in poly.size():
				var a := poly[e]
				var b := poly[(e + 1) % poly.size()]
				var n := int(a.distance_to(b) / 3.0)
				for i in n:
					if _rng.randf() > 0.5:
						continue
					var q := a.lerp(b, (i + _rng.randf()) / maxf(n, 1))
					q += (c - q).normalized() * _rng.randf_range(1.8, 3.2)
					if _rng.randf() < 0.55:
						_tree(st, q)
					elif layout.walkable(q.x, q.y) and layout.path_distance(q.x, q.y) > 2.5:
						var y := layout.level_at(q.x, q.y)
						for bb in 3:
							_blob(st, Vector3(q.x + _rng.randf_range(-0.6, 0.6), y + 0.35, q.y + _rng.randf_range(-0.6, 0.6)), Vector3(0.6, 0.5, 0.6) * _rng.randf_range(0.8, 1.3), _vary(C_LEAF.darkened(0.08), 0.1), 0)

func _tree(st: SurfaceTool, q: Vector2) -> void:
	if not layout.walkable(q.x, q.y) or layout.path_distance(q.x, q.y) < 2.6:
		return
	var y := layout.level_at(q.x, q.y)
	var p := Vector3(q.x, y, q.y)
	if _rng.randf() < 0.62:
		_pine(st, p, _rng.randf_range(1.2, 1.75))
	else:
		_round_tree(st, p, _rng.randf_range(1.1, 1.5))
	_block_round(p, 0.45)

## Big lavender-grey boulders in heaps of 3–5 at the feet of the cliffs and on plateau rims.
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
				var n := int(a.distance_to(b) / 7.0)
				for s in n:
					if _rng.randf() > 0.7:
						continue
					var p := a.lerp(b, (s + _rng.randf()) / maxf(n, 1)) + out * _rng.randf_range(1.5, 3.0)
					var ground := layout.height(p.x, p.y)
					if ground < 0.6 or ground > float(t[2]) - 1.0 or layout.path_distance(p.x, p.y) < 3.0:
						continue
					_heap(st, Vector3(p.x, ground, p.y), _rng.randf_range(1.4, 2.4))
	for q in [Vector2(-12, -12), Vector2(-9, -16), Vector2(12, -12), Vector2(-15, 1), Vector2(9, -18)]:
		_heap(st, Vector3(q.x, layout.level_at(q.x, q.y), q.y), 1.4)
	for k in 18:   # boulders in the surf
		var a := _rng.randf() * TAU
		var p := Vector2(cos(a) * _rng.randf_range(60, 70), sin(a) * _rng.randf_range(42, 50))
		if layout.height(p.x, p.y) > -2.0:
			continue
		var r := _rng.randf_range(1.0, 2.6)
		_blob(st, Vector3(p.x, r * 0.15, p.y), Vector3(r, r * 0.8, r), _vary(C_BOULDER, 0.08), 0)
	_mesh(st, true)

func _heap(st: SurfaceTool, at: Vector3, s: float) -> void:
	var count := _rng.randi_range(3, 5)
	for i in count:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.7, 1.6) * s * (1.4 if i == 0 else 1.0)
		var off := Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else _rng.randf_range(1.0, 2.2) * s)
		_blob(st, at + off + Vector3(0, r * 0.3, 0), Vector3(r, r * 0.85, r * 1.1), _vary(C_BOULDER, 0.08), 0)
		_block_round(at + off, r * 0.75)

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
	for q in [Vector2(-8, 4), Vector2(9, -12), Vector2(-3, -14)]:   # log piles
		var y := layout.level_at(q.x, q.y)
		var yaw := _rng.randf() * TAU
		var d := Vector3(cos(yaw), 0, sin(yaw)) * 1.6
		for i in 3:
			var o := Vector3(-d.z, 0, d.x).normalized() * (i - 1) * 0.42 + Vector3(0, 0.2, 0)
			_beam(st, Vector3(q.x, y, q.y) + o - d, Vector3(q.x, y, q.y) + o + d, 0.36, 0.36, _vary(C_WOOD, 0.1))
		_beam(st, Vector3(q.x, y + 0.55, q.y) - d * 0.9, Vector3(q.x, y + 0.55, q.y) + d * 0.9, 0.34, 0.34, _vary(C_WOOD, 0.1))
	for q in [Vector2(-12, -12), Vector2(-9, -16), Vector2(12, -12), Vector2(-14, 2)]:
		var r := _rng.randf_range(1.8, 2.8)
		_blob(st, Vector3(q.x, layout.level_at(q.x, q.y) + r * 0.3, q.y), Vector3(r, r * 0.85, r), _vary(C_ROCK, 0.08), 0)
		_block_round(Vector3(q.x, 0, q.y), r * 0.8)
	_mesh(st, true)

## Cows, sheep and horses grazing in the pastures (Meshy models, own textures).
func _animals() -> void:
	var pens := [[Vector2(-6, -33), 6.0, 5], [Vector2(24, 29), 6.0, 5], [Vector2(45, 17), 3.5, 3]]
	var kinds := [["cow", 1.5], ["sheep", 0.95], ["horse", 1.75], ["sheep", 0.95]]
	for pen in pens:
		for i in int(pen[2]):
			var a := _rng.randf() * TAU
			var q: Vector2 = pen[0] + Vector2(cos(a), sin(a)) * _rng.randf_range(0.5, float(pen[1]))
			var kd: Array = kinds[_rng.randi() % kinds.size()]
			var path := "res://assets/models/island/%s.glb" % kd[0]
			var n := _put(path, Vector3(q.x, 0, q.y), _rng.randf() * TAU, kd[1], true)
			if n:
				n.position.y += kd[1] * 0.5   # Meshy models are centred
				_block_round(Vector3(q.x, 0, q.y), 0.6)

## Longships in the bay by the docks and one under sail further out.
func _ships() -> void:
	var path := "res://assets/models/island/longship.glb"
	if not ResourceLoader.exists(path):
		return
	for sh in [[Vector3(17.5, 0, -28), 0.8, 15.0], [Vector3(25.5, 0, -33), 0.6, 14.0], [Vector3(31, 0, -49), 1.2, 15.0]]:
		var n: Node3D = (load(path) as PackedScene).instantiate()
		n.position = sh[0] + Vector3(0, 0.6, 0)
		n.rotation.y = sh[1]
		n.scale = Vector3.ONE * sh[2]
		add_child(n)
		var bob := n.create_tween().set_loops()
		bob.tween_property(n, "position:y", 0.35, 2.2).set_trans(Tween.TRANS_SINE)
		bob.tween_property(n, "position:y", 0.6, 2.2).set_trans(Tween.TRANS_SINE)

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
	var l := Label3D.new()   # names only when you come close; the overview stays clean like the reference
	l.text = text.to_upper()
	l.font = UiArt.title_font()
	l.font_size = 64
	l.modulate = Color(col, 0.95)
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0003
	l.visibility_range_end = 55.0
	l.position = Vector3(at.x, y + 3.2, at.z)
	add_child(l)

