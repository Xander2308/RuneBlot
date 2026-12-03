extends Node3D
## Testszene für die Kampfkarte.
## Aufruf: godot res://scenes/map_test.tscn -- [--shot=/abs/pfad.png] [--shot-time=1.0]
##         [--cam=overview|wave1|wave2|wave3|low|...] [--debug-path] [--check]

var map: BattleMap
var cam: Camera3D
var shot_path := ""
var shot_time := 1.0
var cam_mode := "overview"
var debug_path := false
var run_check := false
var _t := 0.0
var _done := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--shot-time="):
			shot_time = float(a.substr(12))
		elif a.begins_with("--cam="):
			cam_mode = a.substr(6)
		elif a == "--debug-path":
			debug_path = true
		elif a == "--check":
			run_check = true
	map = BattleMap.new()
	add_child(map)
	map.build()
	_build_env()
	_build_camera()
	if debug_path:
		_draw_debug()
	if run_check:
		var ok := _check()
		print("CHECK ", "PASSED" if ok else "FAILED")
		get_tree().quit(0 if ok else 1)


func _build_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("05070b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = BattleMap.AMBIENT_COLOR
	env.ambient_light_energy = BattleMap.AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_camera() -> void:
	cam = Camera3D.new()
	cam.far = 400.0
	add_child(cam)
	var pitch := deg_to_rad(47.0)
	var yaw := 0.0
	var target := Vector3(0, 0.6, 0.6)
	var dist := 112.0
	cam.fov = 14.0
	match cam_mode:
		"wave1", "wave2", "wave3":
			var i := int(cam_mode.substr(4)) - 1
			target = map.wave_spots[i]
			dist = 45.0
		"start":
			target = map.start_spot
			dist = 45.0
		"goal":
			target = map.goal_spot
			dist = 45.0
		"low":
			pitch = deg_to_rad(24.0)
			yaw = deg_to_rad(-28.0)
			target = Vector3(-1.0, 0.8, 0.0)
			dist = 46.0
			cam.fov = 30.0
		"low2":
			pitch = deg_to_rad(20.0)
			yaw = deg_to_rad(35.0)
			target = Vector3(4.0, 1.0, -2.0)
			dist = 30.0
			cam.fov = 30.0
		"top":
			pitch = deg_to_rad(89.0)
		"bridge":
			target = Vector3(0, 0.8, 6.5)
			dist = 30.0
		"townA":
			target = Vector3(map.town_a.x, 1.8, map.town_a.y)
			dist = 40.0
		"townB":
			target = Vector3(map.town_b.x, 1.8, map.town_b.y)
			dist = 40.0
		"bay":
			target = Vector3(0, 0.3, -4.0)
			dist = 45.0
	var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, -pitch).rotated(Vector3.UP, yaw)
	cam.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), target + dir * dist)


func _draw_debug() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("ffe14a")
	for i in range(0, map.path.size(), 2):
		_marker(map.path[i], 0.06, mat)
	var colors := [Color("ff4040"), Color("40ff60"), Color("40a0ff")]
	for i in map.wave_spots.size():
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = colors[i]
		_marker(map.wave_spots[i], 0.25, m)
		_ring(map.wave_spots[i], 2.2, m)
	var ms := StandardMaterial3D.new()
	ms.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ms.albedo_color = Color.WHITE
	_marker(map.start_spot, 0.3, ms)
	var mg := StandardMaterial3D.new()
	mg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mg.albedo_color = Color.BLACK
	_marker(map.goal_spot, 0.3, mg)


func _marker(p: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = mat
	mi.position = p + Vector3(0, r, 0)
	add_child(mi)


func _ring(c: Vector3, r: float, mat: Material) -> void:
	for i in 32:
		var a := TAU * i / 32.0
		var x := c.x + cos(a) * r
		var z := c.z + sin(a) * r
		_marker(Vector3(x, map.height_at(x, z), z), 0.05, mat)


func _check() -> bool:
	var ok := true
	var p := map.path
	print("path points: ", p.size())
	var max_jump := 0.0
	var max_gap := 0.0
	for i in p.size():
		var x := p[i].x
		var z := p[i].z
		if absf(map.height_at(x, z) - p[i].y) > 0.01:
			print("  path y mismatch at ", i, " ", p[i])
			ok = false
		if not map.is_walkable(x, z):
			print("  not walkable at ", i, " ", p[i])
			ok = false
		# Korridor 1.2 breit: seitlich je 0.6 begehbar
		if i > 0 and i < p.size() - 3:
			var t := (p[i + 1] - p[i - 1])
			var side := Vector3(-t.z, 0, t.x).normalized() * 0.6
			for s: Vector3 in [side, -side]:
				var q := p[i] + s
				if not map.is_walkable(q.x, q.z):
					print("  corridor blocked at ", i, " ", q)
					ok = false
		if i > 0:
			var j := absf(p[i].y - p[i - 1].y)
			max_jump = maxf(max_jump, j)
			max_gap = maxf(max_gap, Vector2(p[i].x - p[i - 1].x, p[i].z - p[i - 1].z).length())
			if j > 0.12:
				print("  height jump %.3f at %d %s" % [j, i, p[i]])
				ok = false
			# Zwischenpunkte: Gelände darf nicht über den Pfad hinausspringen
			for k in range(1, 4):
				var m := p[i - 1].lerp(p[i], k / 4.0)
				var hm := map.height_at(m.x, m.z)
				if absf(hm - m.y) > 0.08:
					print("  bump %.3f between %d and %d" % [hm - m.y, i - 1, i])
					ok = false
	print("max height step %.3f, max spacing %.3f" % [max_jump, max_gap])
	if map.wave_spots.size() != 3:
		print("  need 3 wave spots")
		ok = false
	for wi in map.wave_spots.size():
		var w := map.wave_spots[wi]
		var bad := 0
		var total := 0
		var hmin := 99.0
		var hmax := -99.0
		for ring in range(1, 6):
			var r := 2.2 * ring / 5.0
			for k in 24:
				var a := TAU * k / 24.0
				var x := w.x + cos(a) * r
				var z := w.z + sin(a) * r
				total += 1
				if not map.is_walkable(x, z):
					bad += 1
				var h := map.height_at(x, z)
				hmin = minf(hmin, h)
				hmax = maxf(hmax, h)
		print("wave %d at %s: blocked %d/%d, height range %.2f..%.2f" % [wi + 1, w, bad, total, hmin, hmax])
		if bad > total * 0.05 or hmax - hmin > 0.6:
			ok = false
	for spot: Vector3 in [map.start_spot, map.goal_spot]:
		var lo := 99.0
		var hi := -99.0
		var blocked := 0
		for k in 48:
			var a := TAU * k / 48.0
			var r := 1.5 * (1 + k % 3) / 3.0
			var x := spot.x + cos(a) * r
			var z := spot.z + sin(a) * r
			lo = minf(lo, map.height_at(x, z))
			hi = maxf(hi, map.height_at(x, z))
			if not map.is_walkable(x, z):
				blocked += 1
		print("spot %s: r=1.5 height range %.2f, blocked %d/48" % [spot, hi - lo, blocked])
		if blocked > 10 or hi - lo > 0.45:
			ok = false
	print("start ", map.start_spot, " walkable ", map.is_walkable(map.start_spot.x, map.start_spot.z))
	print("goal ", map.goal_spot, " walkable ", map.is_walkable(map.goal_spot.x, map.goal_spot.z))
	if not map.is_walkable(map.start_spot.x, map.start_spot.z) or not map.is_walkable(map.goal_spot.x, map.goal_spot.z):
		ok = false
	# Bodenbegrenzung: kein Land außerhalb r = 15
	var outside := 0
	for k in 720:
		var a := TAU * k / 720.0
		for r: float in [15.0, 15.5, 16.5]:
			if map.terrain_height(cos(a) * r, sin(a) * r) > 0.0:
				outside += 1
	print("land samples beyond r=15: ", outside)
	if outside > 0:
		ok = false
	# Alles, was Geometrie hat, innerhalb r = 17.5?
	var stats := [0, 0, 0]
	_count(map, stats)
	print("mesh instances %d, multimesh instances %d (%d instances), map build %s" % [stats[0], stats[1], stats[2], map.timing])
	var far := _max_radius(map)
	print("max geometry radius (excl. water/terrain): %.2f" % far)
	if far > 17.5:
		ok = false
	return ok


func _count(n: Node, stats: Array) -> void:
	for c in n.get_children():
		_count(c, stats)
	if n is MeshInstance3D:
		stats[0] += 1
	elif n is MultiMeshInstance3D:
		stats[1] += 1
		stats[2] += (n as MultiMeshInstance3D).multimesh.instance_count


func _max_radius(n: Node) -> float:
	var r := 0.0
	for c in n.get_children():
		r = maxf(r, _max_radius(c))
	if n is GeometryInstance3D and n.name != "Water" and n.name != "Terrain":
		var gi := n as GeometryInstance3D
		var aabb: AABB = gi.global_transform * gi.get_aabb()
		for i in 8:
			var e := aabb.get_endpoint(i)
			r = maxf(r, Vector2(e.x, e.z).length())
	return r


func _process(delta: float) -> void:
	if shot_path == "" or _done or run_check:
		return
	_t += delta
	if _t >= shot_time:
		_done = true
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(shot_path)
		print("saved ", shot_path)
		get_tree().quit()
