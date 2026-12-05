class_name IslandWorld
extends Node3D
## Builds Level 1's island from IslandLayout: faceted low-poly terrain with the CC0 ground
## textures, a low-poly sea with shore foam, invisible blockers (cliffs, water, houses, trees),
## the navigation mesh, wooden stairs, the bridge, the plateau palisade, placeholder villages,
## forest, fires, and markers for the ambushes and the big fight. Look: dusk like the benchmark.

const PACK := "res://assets/models/pack/"
const BATTLE := "res://assets/models/battle/"

const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley;
uniform vec3 deep : source_color = vec3(0.02, 0.07, 0.1);
uniform vec3 shallow : source_color = vec3(0.08, 0.26, 0.3);
uniform vec3 foam : source_color = vec3(0.8, 0.84, 0.82);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec3 wpos;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(w.x * 0.21 + TIME * 0.9) * 0.09 + cos(w.z * 0.17 + TIME * 0.7) * 0.08;
	wpos = w;
}
void fragment() {
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));   // faceted, low-poly water
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, d);
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	v.xyz /= v.w;
	float thick = max(VERTEX.z - v.z, 0.0);
	float band = sin(thick * 4.0 - TIME * 1.6) * 0.5 + 0.5;
	float f = 1.0 - smoothstep(0.15, 0.7 + band * 0.25, thick);
	vec3 col = mix(shallow, deep, smoothstep(0.0, 5.0, thick));
	ALBEDO = mix(col, foam, step(0.5, f));
	ROUGHNESS = 0.32;
	SPECULAR = 0.35;
	ALPHA = mix(0.55, 0.96, smoothstep(0.0, 3.0, thick));
}
"""

var layout: IslandLayout
var nav_region: NavigationRegion3D
var _rng := RandomNumberGenerator.new()
var _blockers: StaticBody3D

func build(l: IslandLayout) -> void:
	layout = l
	_rng.seed = 12
	var web := LookA.is_web()
	_light(web)
	_terrain()
	_sea()
	_blockers = StaticBody3D.new()
	_blockers.collision_layer = 1
	_blockers.collision_mask = 0
	add_child(_blockers)
	_terrain_blockers()
	_stairs()
	_bridges()
	_palisade()
	_village(Vector3(IslandLayout.SPAWN.x, 0, IslandLayout.SPAWN.z), 0.3)
	_village(Vector3(IslandLayout.GOAL.x, 0, IslandLayout.GOAL.z), PI + 0.4)
	_docks()
	_forest()
	_battle_camp()
	_markers()
	bake_nav()

# ---------------------------------------------------------------- light

func _light(web: bool) -> void:
	var e := LookA.make_environment(web)
	e.background_color = Color(0.03, 0.04, 0.06)
	e.fog_density = 0.004 if not web else 0.006
	e.volumetric_fog_density = 0.004
	e.volumetric_fog_length = 120.0
	if not web:
		e.ssr_enabled = false   # the sea has its own look; saves a lot at island scale
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()   # low dusk sun from the left, warm
	sun.rotation_degrees = Vector3(-24, -58, 0)
	sun.light_color = Color(1.0, 0.68, 0.45)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	var fill := DirectionalLight3D.new()   # cold sky fill from the other side
	fill.rotation_degrees = Vector3(-50, 130, 0)
	fill.light_color = Color(0.5, 0.6, 0.85)
	fill.light_energy = 0.45
	add_child(fill)
	add_child(PostFx.new())

# ---------------------------------------------------------------- terrain

## Faceted mesh: every triangle keeps its own vertices so normals stay flat (low-poly look).
func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var W := IslandLayout.W
	var H := IslandLayout.H
	for j in H:
		for i in W:
			var v := [_v(i, j), _v(i + 1, j), _v(i, j + 1), _v(i + 1, j + 1)]
			var tris := [[0, 1, 2], [1, 3, 2]] if (i + j) % 2 == 0 else [[0, 1, 3], [0, 3, 2]]
			for t in tris:
				for k in t:
					var p: Vector3 = v[k]
					st.set_uv(Vector2(p.x, p.z))
					st.add_vertex(p)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := LookA.ground_material(Vector2(W, H), layout.surface_mask())
	m.set_shader_parameter("bowl_rules", 0.0)
	m.set_shader_parameter("tile_m", 4.0)
	m.set_shader_parameter("brightness", 1.05)
	m.set_shader_parameter("saturation", 0.95)
	mi.material_override = m
	add_child(mi)

func _v(i: int, j: int) -> Vector3:
	return Vector3(IslandLayout.X0 + i, layout.vertex_height(i, j), IslandLayout.Z0 + j)

func _sea() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(520, 420)
	pm.subdivide_width = 150
	pm.subdivide_depth = 120
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = WATER_SHADER
	pm.material = sm
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Row runs of cells nobody can walk on become 3 m tall boxes on layer 1 (rays hit them, nav avoids them).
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

# ---------------------------------------------------------------- wood: stairs, bridge, docks

var _wood: StandardMaterial3D

## Weathered timber: long grain noise, no frame (UiArt.wood is a 9-patch panel, not for tiling).
func _wood_mat() -> StandardMaterial3D:
	if _wood:
		return _wood
	var n := FastNoiseLite.new()
	n.seed = 8
	n.frequency = 0.03
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	var g := Gradient.new()
	g.set_color(0, Color(0.16, 0.1, 0.06))
	g.set_color(1, Color(0.42, 0.29, 0.17))
	t.color_ramp = g
	_wood = StandardMaterial3D.new()
	_wood.albedo_texture = t
	_wood.roughness = 0.9
	_wood.uv1_triplanar = true
	_wood.uv1_scale = Vector3(0.25, 1.6, 0.25)   # stretched = long grain
	return _wood

func _plank(parent: Node3D, pos: Vector3, size: Vector3, yaw: float, pitch := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _wood_mat()
	mi.position = pos
	mi.rotation = Vector3(pitch, yaw, _rng.randf_range(-0.03, 0.03))
	parent.add_child(mi)
	return mi

## Wooden steps laid into each ramp, with log stringers on both sides.
func _stairs() -> void:
	for r in IslandLayout.RAMPS:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var w: float = r[2]
		var d := Vector2(b.x - a.x, b.z - a.z)
		var len := d.length()
		var dir := d / len
		var yaw := atan2(-dir.x, -dir.y)
		var side := Vector3(-dir.y, 0, dir.x)
		var n := int(len / 0.7)
		for k in n + 1:
			var t := float(k) / n
			var p := Vector3(lerpf(a.x, b.x, t), 0, lerpf(a.z, b.z, t))
			p.y = layout.walk_height(p.x, p.z) + 0.04
			_plank(self, p, Vector3(w - 0.4, 0.14, 0.5), yaw)
		for s in [-1.0, 1.0]:
			var pa: Vector3 = Vector3(a.x, 0, a.z) + side * (w / 2.0 - 0.1) * s
			var pb: Vector3 = Vector3(b.x, 0, b.z) + side * (w / 2.0 - 0.1) * s
			pa.y = layout.walk_height(a.x, a.z) + 0.15
			pb.y = layout.walk_height(b.x, b.z) + 0.15
			var mid: Vector3 = (pa + pb) / 2.0
			var lg := _plank(self, mid, Vector3(0.28, 0.28, pa.distance_to(pb)), yaw)
			lg.look_at_from_position(mid, pb, Vector3.UP)

func _bridges() -> void:
	for br in IslandLayout.BRIDGES:
		var a: Vector3 = br[0]
		var b: Vector3 = br[1]
		var w: float = br[2]
		var d := Vector2(b.x - a.x, b.z - a.z)
		var len := d.length()
		var dir := d / len
		var yaw := atan2(-dir.x, -dir.y) + PI / 2.0
		var side := Vector3(-dir.y, 0, dir.x)
		var n := int(len / 0.45)
		for k in n + 1:
			var t := float(k) / n
			var p := Vector3(lerpf(a.x, b.x, t), 0, lerpf(a.z, b.z, t))
			p.y = layout.walk_height(p.x, p.z) - 0.05
			_plank(self, p, Vector3(0.4, 0.12, w), yaw + _rng.randf_range(-0.04, 0.04))
		for s in [-1.0, 1.0]:
			var prev := Vector3.ZERO
			for k in 7:
				var t := float(k) / 6.0
				var p: Vector3 = Vector3(lerpf(a.x, b.x, t), 0, lerpf(a.z, b.z, t)) + side * (w / 2.0) * s
				var top: float = layout.walk_height(p.x - side.x * s, p.z - side.z * s) + 0.9
				var post := _plank(self, Vector3(p.x, top - 1.1, p.z), Vector3(0.22, 2.2, 0.22), 0.0)
				post.rotation = Vector3.ZERO
				var cur := Vector3(p.x, top, p.z)
				if k > 0:
					var rail := _plank(self, (prev + cur) / 2.0, Vector3(0.14, 0.14, prev.distance_to(cur)), 0.0)
					rail.look_at_from_position((prev + cur) / 2.0, cur, Vector3.UP)
				prev = cur

func _docks() -> void:
	var base := Vector3(36, 0, -33)
	for k in 14:
		var p := base + Vector3(0, 0, -k * 0.5)
		p.y = 0.75
		_plank(self, p, Vector3(2.6, 0.12, 0.42), 0.0)
	for k in 4:
		for s in [-1.0, 1.0]:
			_plank(self, base + Vector3(1.2 * s, -0.4, -k * 2.2), Vector3(0.24, 2.6, 0.24), 0.0).rotation = Vector3.ZERO

# ---------------------------------------------------------------- places

func _put(path: String, pos: Vector3, rot: float, scale: float, keep_material := false) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	pos.y = layout.walk_height(pos.x, pos.z) + pos.y
	n.position = pos
	n.rotation.y = rot
	n.scale = Vector3.ONE * scale
	add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not keep_material:
			(mi as MeshInstance3D).material_override = LookA.prop_material_hq()
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n

## Palisade on the plateau's east and north-east rim (the river side), banners inside.
func _palisade() -> void:
	var poly: Array = IslandLayout.TERRACES[2][0]
	for e in [[poly[1], poly[2]], [poly[2], poly[3]]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var len := a.distance_to(b)
		var dir := (b - a) / len
		var inward := Vector2(-dir.y, dir.x)
		var c := Vector2(IslandLayout.BIG_FIGHT.x, IslandLayout.BIG_FIGHT.z)
		if inward.dot(c - a) < 0.0:
			inward = -inward
		var n := int(len / 2.6)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n) + inward * 2.2
			if p.distance_to(Vector2(16, 6)) < 5.0:
				continue   # gate toward the stairs down to the river
			_put(PACK + "palisade_wall.glb", Vector3(p.x, -0.1, p.y), atan2(-dir.x, -dir.y) + PI / 2.0, 1.25)
	for bp in [Vector3(-4, 0, -14), Vector3(8, 0, -16), Vector3(12, 0, 0)]:
		var b := LookA.banner(Vector3(bp.x, layout.walk_height(bp.x, bp.z), bp.z))
		add_child(b)

func _fire(pos: Vector3, big: bool) -> void:
	var f := Node3D.new()
	f.position = Vector3(pos.x, layout.walk_height(pos.x, pos.z), pos.z)
	add_child(f)
	var s := 2.2 if big else 1.4
	var bf: Node3D = (load(BATTLE + "bonfire_big.glb") as PackedScene).instantiate()
	bf.scale = Vector3.ONE * s
	bf.position.y = 0.345 * s - 0.06
	f.add_child(bf)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.25)
	l.light_energy = 6.0 if big else 4.0
	l.omni_range = 11.0 if big else 8.0
	l.position.y = 1.4
	l.shadow_enabled = big and not LookA.is_web()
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

## Placeholder longhouse: timber walls, steep thatch roof, crossed gable ends (Meshy houses in step 4).
func _house(pos: Vector3, yaw: float, size: Vector3) -> void:
	var root := Node3D.new()
	root.position = Vector3(pos.x, layout.walk_height(pos.x, pos.z) - 0.1, pos.z)
	root.rotation.y = yaw
	add_child(root)
	var wall := MeshInstance3D.new()
	var wb := BoxMesh.new()
	wb.size = Vector3(size.x, size.y, size.z)
	wall.mesh = wb
	wall.material_override = _wood_mat()
	wall.position.y = size.y / 2.0
	root.add_child(wall)
	var thatch := StandardMaterial3D.new()
	thatch.albedo_color = Color(0.55, 0.43, 0.26)
	thatch.albedo_texture = load("res://assets/textures/ground/grass_albedo.jpg")
	thatch.uv1_triplanar = true
	thatch.uv1_scale = Vector3.ONE * 0.5
	thatch.roughness = 1.0
	var rh := size.z * 0.62
	for s in [-1.0, 1.0]:
		var roof := MeshInstance3D.new()
		var rb := BoxMesh.new()
		var slope := sqrt(pow(size.z / 2.0 + 0.5, 2) + rh * rh)
		rb.size = Vector3(size.x + 1.0, 0.35, slope)
		roof.mesh = rb
		roof.material_override = thatch
		var ang := atan2(rh, size.z / 2.0 + 0.5)
		roof.rotation.x = ang * s   # both halves lean in to the ridge
		roof.position = Vector3(0, size.y + rh / 2.0, (size.z / 4.0 + 0.25) * s)
		root.add_child(roof)
	for s in [-1.0, 1.0]:   # crossed gable boards
		for k in [-1.0, 1.0]:
			var g := _plank(root, Vector3((size.x / 2.0 + 0.5) * s, size.y + rh + 0.4, 0.35 * k), Vector3(0.15, 1.6, 0.2), 0.0)
			g.rotation = Vector3(0.6 * k, 0, 0)
	var door := MeshInstance3D.new()
	var db := BoxMesh.new()
	db.size = Vector3(1.2, 1.9, 0.1)
	door.mesh = db
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.08, 0.05, 0.03)
	door.material_override = dm
	door.position = Vector3(0, 0.95, size.z / 2.0 + 0.02)
	root.add_child(door)
	# blocker in world space (axis-aligned box around the rotated house is enough for a graybox)
	var ext := Vector3(absf(cos(yaw)) * size.x + absf(sin(yaw)) * size.z, 3, absf(sin(yaw)) * size.x + absf(cos(yaw)) * size.z)
	_block_box(Vector3(pos.x, 1.5, pos.z), ext * 0.92)

func _village(c: Vector3, face: float) -> void:
	var spots := [[Vector3(-7, 0, -5), 0.2, Vector3(9, 2.6, 4.6)], [Vector3(6, 0, -6), -0.35, Vector3(8, 2.4, 4.2)], [Vector3(-8, 0, 6), 1.4, Vector3(7, 2.2, 4.0)]]
	for s in spots:
		var off: Vector3 = (s[0] as Vector3).rotated(Vector3.UP, face)
		_house(c + off, s[1] + face, s[2])
	_fire(c + Vector3(1.5, 0, 1.0).rotated(Vector3.UP, face), false)
	for k in 6:
		var a := face + 2.6 + k * 0.35
		_put(PACK + "fence_a.glb", c + Vector3(cos(a), 0, sin(a)) * 11.0, a + PI / 2.0, 1.2)
	for it in [["barrels.glb", BATTLE, Vector3(3, 0, -3)], ["crates.glb", BATTLE, Vector3(-3, 0, -1.5)], ["cart.glb", PACK, Vector3(4, 0, 4)], ["well_a.glb", PACK, Vector3(-2.5, 0, 3.5)]]:
		var p: Vector3 = c + (it[2] as Vector3).rotated(Vector3.UP, face)
		_put(it[1] + it[0], p, _rng.randf() * TAU, 1.1)
		_block_round(p, 0.7)

## Pines where the land is free of paths: a forest band south of the meadow (cover for the
## ambush), clumps around the villages and along the cliff rims.
func _forest() -> void:
	var placed := 0
	var tries := 0
	while placed < 230 and tries < 6000:
		tries += 1
		var x := _rng.randf_range(IslandLayout.X0 + 2, IslandLayout.X0 + IslandLayout.W - 2)
		var z := _rng.randf_range(IslandLayout.Z0 + 2, IslandLayout.Z0 + IslandLayout.H - 2)
		var h := layout.height(x, z)
		if h < 0.6:
			continue
		var dp := layout.path_distance(x, z)
		var forest_band := x > -32 and x < 12 and z > 9 and z < 36
		var near_village := Vector2(x, z).distance_to(Vector2(IslandLayout.SPAWN.x, IslandLayout.SPAWN.z)) < 18 or Vector2(x, z).distance_to(Vector2(IslandLayout.GOAL.x, IslandLayout.GOAL.z)) < 17
		var plaza := Vector2(x, z).distance_to(Vector2(IslandLayout.BIG_FIGHT.x, IslandLayout.BIG_FIGHT.z)) < 13
		if dp < 3.5 or plaza:
			continue
		var want := 0.75 if forest_band else (0.25 if near_village else 0.12)
		if _rng.randf() > want:
			continue
		if not layout.walkable(x, z) and not forest_band:
			continue
		var tall := _rng.randf() < 0.7
		_put(BATTLE + ("pine_tall.glb" if tall else "pine_small.glb"), Vector3(x, -0.1, z), _rng.randf() * TAU, _rng.randf_range(1.6, 2.6))
		if layout.walkable(x, z):
			_block_round(Vector3(x, 0, z), 0.4)
		placed += 1
	for k in 70:   # bushes and ferns along the paths, rocks on the cliffs
		var x := _rng.randf_range(-58, 58)
		var z := _rng.randf_range(-38, 38)
		if layout.height(x, z) < 0.6:
			continue
		var dp := layout.path_distance(x, z)
		if dp > 2.5 and dp < 7.0:
			_put(PACK + ["bush_a.glb", "bush_b.glb", "fern_a.glb", "fern_b.glb", "grass_tall.glb"][k % 5], Vector3(x, 0, z), _rng.randf() * TAU, _rng.randf_range(1.0, 1.6))
		elif not layout.walkable(x, z):
			_put(BATTLE + ("boulder.glb" if k % 2 else "cliff_rock.glb"), Vector3(x, -0.3, z), _rng.randf() * TAU, _rng.randf_range(1.5, 3.0))

## The big fight: three bonfires, weapons and rocks on the plateau (dressed like the benchmark).
func _battle_camp() -> void:
	var c := IslandLayout.BIG_FIGHT
	_fire(c + Vector3(-7, 0, -6), true)
	_fire(c + Vector3(6, 0, -8), true)
	_fire(c + Vector3(10, 0, 3), true)
	for k in 10:
		var p := c + Vector3(_rng.randf_range(-9, 9), 0, _rng.randf_range(-8, 7))
		var ax := _put(BATTLE + "axe.glb", p + Vector3(0, 0.06, 0), _rng.randf() * TAU, 1.0, true)
		if ax:
			ax.rotation.x = -PI / 2
	for k in 5:
		var p := c + Vector3(_rng.randf_range(-12, 12), 0, _rng.randf_range(-12, 10))
		_put(BATTLE + "boulder.glb", p + Vector3(0, -0.3, 0), _rng.randf() * TAU, _rng.randf_range(1.4, 2.2))
		_block_round(p, 0.9)

# ---------------------------------------------------------------- markers

func _markers() -> void:
	for a in IslandLayout.AMBUSHES:
		_marker(a[1], ("Hinterhalt · " + a[0]) + (" (Abstecher)" if a[2] else ""), Color(0.9, 0.25, 0.15), 3.0)
	_marker(IslandLayout.BIG_FIGHT, "Großer Kampf", UiArt.GOLD, 7.0)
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
	ALPHA = ring * dash * 0.65;
}
"""
	sm.set_shader_parameter("tint", col)
	qm.material = sm
	ring.mesh = qm
	ring.position = Vector3(at.x, y + 0.08, at.z)
	add_child(ring)
	var l := Label3D.new()
	l.text = text.to_upper()
	l.font = UiArt.title_font()
	l.font_size = 64
	l.pixel_size = 0.01
	l.modulate = Color(col, 0.9)
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.75)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.00028
	l.position = Vector3(at.x, y + 3.2, at.z)
	add_child(l)
