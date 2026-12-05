extends TestBase

func test_main_path_is_walkable() -> void:
	var L := IslandLayout.new()
	assert_true(L.walkable(IslandLayout.SPAWN.x, IslandLayout.SPAWN.z), "spawn walkable")
	assert_true(L.walkable(IslandLayout.GOAL.x, IslandLayout.GOAL.z), "goal walkable")
	for p: Vector3 in IslandLayout.MAIN_PATH:
		assert_true(L.walkable(p.x, p.z), "main path point %s walkable" % p)

func test_cliffs_and_water_block() -> void:
	var L := IslandLayout.new()
	assert_false(L.walkable(0, 70), "open sea blocked")
	assert_false(L.walkable(10, -45), "the bay is water")
	# walking straight south off the village plateau (away from the stairs) hits a cliff
	var blocked := false
	for k in 40:
		blocked = blocked or not L.walkable(-52, 0.0 + k * 0.5)
	assert_true(blocked, "village cliff blocked")

func test_bridges_and_pier_are_walkable() -> void:
	var L := IslandLayout.new()
	for b in IslandLayout.BRIDGES:
		var mid: Vector3 = (b[0] + b[1]) / 2.0
		assert_true(L.walkable(mid.x, mid.z), "deck walkable at %s" % mid)
		assert_true(L.walk_height(mid.x, mid.z) > 0.5, "units walk above the water")

func test_gate_bridge_arches_instead_of_sagging() -> void:
	var L := IslandLayout.new()
	var a := L.run_height(IslandLayout.RAMPS.size(), 0.0)
	var b := L.run_height(IslandLayout.RAMPS.size(), 1.0)
	var mid := L.run_height(IslandLayout.RAMPS.size(), 0.5)
	assert_true(mid > (a + b) / 2.0 + 0.3, "gate bridge bows up over its straight line (%.2f vs ends %.2f / %.2f)" % [mid, a, b])
	var c: Vector3 = (IslandLayout.BRIDGES[0][0] + IslandLayout.BRIDGES[0][1]) / 2.0
	assert_true(absf(L.walk_height(c.x, c.z) - (mid + 0.2)) < 0.15, "figures stand on the same deck the mesh shows")

func test_stair_steps_only_go_one_way() -> void:
	var L := IslandLayout.new()
	for r in IslandLayout.RAMPS.size():
		var prev := L.run_height(r, 0.0)
		var down := L.run_height(r, 1.0) < prev
		for k in range(1, 21):
			var h := L.run_height(r, k / 20.0)
			assert_true((h <= prev + 0.001) if down else (h >= prev - 0.001), "ramp %d is monotonic" % r)
			prev = h

func test_heights_follow_the_terraces() -> void:
	var L := IslandLayout.new()
	assert_true(L.height(IslandLayout.SPAWN.x, IslandLayout.SPAWN.z) > 3.5, "left village is up high")
	var bf: Vector3 = IslandLayout.BIG_FIGHT
	assert_true(L.height(bf.x, bf.z) > 2.5, "battle plateau is raised")

func test_navigation_reaches_the_goal() -> void:
	var scene: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	tree.root.add_child(scene)
	var map: RID = scene.get_world_3d().navigation_map
	for i in 240:   # the server builds the big map asynchronously
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, IslandLayout.SPAWN) != Vector3.ZERO:
			break
	var path := NavigationServer3D.map_get_path(map, IslandLayout.SPAWN, IslandLayout.GOAL, true)
	assert_true(path.size() > 1, "a path exists")
	if path.size() > 1:
		var end := path[path.size() - 1]
		assert_true(Vector2(end.x, end.z).distance_to(Vector2(IslandLayout.GOAL.x, IslandLayout.GOAL.z)) < 1.5, "path ends at the goal (%s)" % end)
	scene.queue_free()
	await tree.process_frame

func test_camera_zoom_spans_close_up_to_island() -> void:
	var scene: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	tree.root.add_child(scene)
	await tree.process_frame
	var cam: IslandCamera = scene.cam
	cam.zoom = 0.0
	cam.snap()
	assert_true(cam.camera_distance() < 14.0, "zoom 0 is a close-up (%.1f)" % cam.camera_distance())
	cam.zoom = 1.0
	cam.snap()
	assert_true(cam.camera_distance() > 80.0, "zoom 1 sees the whole island (%.1f)" % cam.camera_distance())
	scene.queue_free()
	await tree.process_frame

func test_every_tread_of_every_staircase_is_walkable() -> void:
	var L := IslandLayout.new()
	for r in IslandLayout.RAMPS:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var side := Vector3(b.z - a.z, 0, -(b.x - a.x)).normalized()
		for k in 21:
			for o in [-0.4, 0.0, 0.4]:   # across most of the width
				var p: Vector3 = a.lerp(b, k / 20.0) + side * o * float(r[2]) * 0.5
				assert_true(L.walkable(p.x, p.z), "stair %s→%s walkable at %s" % [a, b, p.snapped(Vector3.ONE * 0.1)])

func test_camera_rises_over_a_cliff_instead_of_looking_through_it() -> void:
	var scene: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	tree.root.add_child(scene)
	await tree.process_frame
	var cam: IslandCamera = scene.cam
	var mark := Node3D.new()
	scene.add_child(mark)
	mark.global_position = Vector3(-24.5, 0, -35.0)   # foot of the pasture stairs, the village cliff right behind
	cam.target = mark
	cam.zoom = 0.0
	cam.snap()
	for i in 90:
		await tree.process_frame
	assert_false(cam.view_blocked(cam.camera.global_position), "no terrain between the camera and the troop")
	scene.queue_free()
	await tree.process_frame

func test_boulders_are_stones_not_blobs() -> void:
	var w := IslandWorld.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	w._stone(st, Vector3(0, 0, 0), 1.0, Color(0.62, 0.6, 0.6), true)
	var arr := st.commit_to_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var lowest := INF
	var mossy := 0
	var flat_down := 0
	for i in verts.size():
		lowest = minf(lowest, verts[i].y)
		if norms[i].y > 0.6 and cols[i].g > cols[i].r * 1.08:
			mossy += 1
		if norms[i].y < -0.95:
			flat_down += 1
	assert_true(mossy >= 3, "moss on the faces that look up (%d vertices)" % mossy)
	assert_true(flat_down >= 3, "a flat base that sits on the ground (%d)" % flat_down)
	assert_true(lowest > -0.6, "it rests on the ground, not sunk into it like a ball (%.2f)" % lowest)
	w.free()
