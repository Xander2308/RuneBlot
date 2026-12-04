class_name GrayboxLevel
extends Node3D
## Graybox test level, built in code. Left → right: open field, trees, pass,
## bridge over a river, 90° curve corridor. Obstacles on physics layer 1.

const SIZE := Vector2(60, 40)
const SPAWN := Vector3(-24, 0, 0)

const C_FLOOR := Color(0.62, 0.64, 0.61)
const C_OBST := Color(0.5, 0.51, 0.5)
const C_TREE := Color(0.42, 0.5, 0.42)
const C_BRIDGE := Color(0.55, 0.48, 0.4)
const C_WATER := Color(0.35, 0.5, 0.62)

func build() -> void:
	_light()
	# floor
	_box(Vector3(0, -0.5, 0), Vector3(SIZE.x, 1, SIZE.y), C_FLOOR, true, true)
	# invisible edge walls
	var hx := SIZE.x / 2.0
	var hz := SIZE.y / 2.0
	_box(Vector3(-hx - 0.5, 1, 0), Vector3(1, 2, SIZE.y + 2), C_OBST, true, false)
	_box(Vector3(hx + 0.5, 1, 0), Vector3(1, 2, SIZE.y + 2), C_OBST, true, false)
	_box(Vector3(0, 1, -hz - 0.5), Vector3(SIZE.x + 2, 2, 1), C_OBST, true, false)
	_box(Vector3(0, 1, hz + 0.5), Vector3(SIZE.x + 2, 2, 1), C_OBST, true, false)
	# tree cluster (deterministic jitter)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for ix in 4:
		for iz in 3:
			var p := Vector3(-14.5 + ix * 3.0 + rng.randf_range(-0.6, 0.6), 1.5, -4.0 + iz * 4.0 + rng.randf_range(-0.6, 0.6))
			_box(p, Vector3(1, 3, 1), C_TREE, true, true)
	# pass: rock wall across the map with a 2.5 m gap at z = 0
	var gap := 2.5
	var len_r := hz - gap / 2.0
	_box(Vector3(0, 1, -(gap / 2.0 + len_r / 2.0)), Vector3(3, 2, len_r), C_OBST, true, true)
	_box(Vector3(0, 1, gap / 2.0 + len_r / 2.0), Vector3(3, 2, len_r), C_OBST, true, true)
	# river x 7..13 (visual water, invisible blockers), bridge z -1.5..1.5
	_box(Vector3(10, 0.01, 0), Vector3(6, 0.02, SIZE.y), C_WATER, false, true)
	var rl := hz - 1.5
	_box(Vector3(10, 1, -(1.5 + rl / 2.0)), Vector3(6, 2, rl), C_WATER, true, false)
	_box(Vector3(10, 1, 1.5 + rl / 2.0), Vector3(6, 2, rl), C_WATER, true, false)
	_box(Vector3(10, 0.03, 0), Vector3(10, 0.04, 3), C_BRIDGE, false, true)
	# rails only over the water (x 7..13): no dead-end pockets beside the rail ends
	_box(Vector3(10, 0.3, -1.6), Vector3(6, 0.6, 0.2), C_BRIDGE, true, true)
	_box(Vector3(10, 0.3, 1.6), Vector3(6, 0.6, 0.2), C_BRIDGE, true, true)
	# curve corridor: east from x 15 to 26 (z -2..2), then north (x 22..26) to z 18
	_box(Vector3(20.5, 1, -2.25), Vector3(11, 2, 0.5), C_OBST, true, true)  # south
	_box(Vector3(26.25, 1, 8), Vector3(0.5, 2, 21), C_OBST, true, true)    # east
	_box(Vector3(18.5, 1, 2.25), Vector3(7, 2, 0.5), C_OBST, true, true)   # north
	_box(Vector3(21.75, 1, 11), Vector3(0.5, 2, 18), C_OBST, true, true)   # west
	bake_nav()

var nav_region: NavigationRegion3D

## Navigation mesh from the static colliders (used only for "Sammeln").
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

func zone_points() -> Dictionary:
	return {
		"open": Vector3(-20, 0, 0),
		"trees": Vector3(-10, 0, 0),
		"pass": Vector3(0, 0, 0),
		"bridge": Vector3(10, 0, 0),
		"curve": Vector3(24, 0, 0),
		"curve_end": Vector3(24, 0, 14),
	}

func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.81, 0.85, 0.84)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.72, 0.75)
	env.environment.ambient_light_energy = 0.6
	add_child(env)

func _box(pos: Vector3, size: Vector3, color: Color, collide: bool, visible_mesh: bool) -> void:
	var parent: Node3D
	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
		parent = body
	else:
		parent = Node3D.new()
	parent.position = pos
	add_child(parent)
	if visible_mesh:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.9
		bm.material = mat
		mi.mesh = bm
		parent.add_child(mi)
