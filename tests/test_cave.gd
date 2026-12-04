extends TestBase

func test_cave_has_all_stations() -> void:
	var cave: Node3D = load("res://prototypes/odins_hoehle/cave.tscn").instantiate()
	tree.root.add_child(cave)
	await tree.process_frame
	for n in ["Yggdrasil", "Mimirs Brunnen", "Hlidskjalf", "Wurftisch", "Raben"]:
		assert_true(cave.has_method("station") and cave.station(n) != null, "station %s exists" % n)
	assert_true(cave.find_children("*", "WorldEnvironment", true, false).size() == 1, "own mood")
	assert_true(cave.find_children("*", "Camera3D", true, false).size() == 1, "diorama camera")
	cave.queue_free()
	await tree.process_frame
