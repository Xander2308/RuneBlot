extends TestBase
## Physics-based tests: build level (+ troop) in the running tree.

func _make_level() -> GrayboxLevel:
	var lvl := GrayboxLevel.new()
	tree.root.add_child(lvl)
	lvl.build()
	return lvl

func test_level_builds() -> void:
	var lvl := _make_level()
	await tree.physics_frame
	await tree.physics_frame
	assert_true(lvl.get_child_count() > 20, "level has > 20 children (got %d)" % lvl.get_child_count())
	var zp := lvl.zone_points()
	for k in ["open", "trees", "pass", "bridge", "curve"]:
		assert_true(zp.has(k), "zone %s exists" % k)
		if not zp.has(k):
			continue
		var p: Vector3 = zp[k]
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 5, 0), p + Vector3(0, -5, 0))
		var hit := lvl.get_world_3d().direct_space_state.intersect_ray(q)
		assert_true(not hit.is_empty() and absf(hit.position.y) < 0.05, "floor under zone %s" % k)
	lvl.queue_free()
