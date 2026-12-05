extends TestBase

func test_main_path_is_walkable() -> void:
	var L := IslandLayout.new()
	assert_true(L.walkable(IslandLayout.SPAWN.x, IslandLayout.SPAWN.z), "spawn walkable")
	assert_true(L.walkable(IslandLayout.GOAL.x, IslandLayout.GOAL.z), "goal walkable")
	for p: Vector3 in IslandLayout.MAIN_PATH:
		assert_true(L.walkable(p.x, p.z), "main path point %s walkable" % p)

func test_cliffs_and_water_block() -> void:
	var L := IslandLayout.new()
	assert_false(L.walkable(0, 60), "open sea blocked")
	var r: Vector3 = IslandLayout.RIVER[3]
	assert_false(L.walkable(r.x, r.z + 0.0) and L.height(r.x, r.z) < 0.0, "river bed not walkable")
	assert_true(L.height(r.x, r.z) < 0.0, "river bed lies under the water line")
	# walking straight south off the village plateau (away from the stairs) hits a cliff
	var blocked := false
	for k in 13:
		blocked = blocked or not L.walkable(-44, -5.0 + k * 0.5)
	assert_true(blocked, "village cliff blocked")

func test_bridge_crosses_the_river() -> void:
	var L := IslandLayout.new()
	var b: Array = IslandLayout.BRIDGES[0]
	var mid: Vector3 = (b[0] + b[1]) / 2.0
	assert_true(L.walkable(mid.x, mid.z), "bridge deck walkable")
	assert_true(L.walk_height(mid.x, mid.z) > 0.5, "units walk above the water on the bridge")
	assert_true(L.height(mid.x, mid.z) < 0.0, "terrain under the bridge is river")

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
