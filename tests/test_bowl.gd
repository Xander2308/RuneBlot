extends TestBase

func _b(up_local: Vector3) -> Basis:
	# basis whose local axis `up_local` points to world +Y
	return Basis(Quaternion(up_local.normalized(), Vector3.UP))

func test_read_die_faces() -> void:
	var expect := {Vector3.UP: 1, Vector3.DOWN: 6, Vector3.RIGHT: 2, Vector3.LEFT: 5, Vector3.BACK: 3, Vector3.FORWARD: 4}
	for axis in expect:
		assert_true(Bowl.read_die(_b(axis)) == expect[axis], "die face for %s" % axis)

func test_read_die_cocked() -> void:
	var b := _b(Vector3.UP).rotated(Vector3.FORWARD, deg_to_rad(40))
	assert_true(Bowl.read_die(b) == 1, "40° tilt still reads the more-up face")

func test_read_coin() -> void:
	assert_true(Bowl.read_coin(_b(Vector3.UP)), "+Y up = heads")
	assert_true(not Bowl.read_coin(_b(Vector3.DOWN)), "-Y up = tails")

func test_read_rune() -> void:
	var expect := {Vector3.UP: 0, Vector3.BACK: 1, Vector3.DOWN: 2, Vector3.FORWARD: 3}
	for axis in expect:
		assert_true(Bowl.read_rune(_b(axis)) == expect[axis], "rune face for %s" % axis)

func test_read_bones_cases() -> void:
	var a := Transform3D(Basis(), Vector3(0, 0.06, 0))
	assert_true(Bowl.read_bones(a, Transform3D(Basis(), Vector3(0.55, 0.06, 0))) == 0, "apart")
	assert_true(Bowl.read_bones(a, Transform3D(Basis(), Vector3(0.13, 0.06, 0))) == 1, "touching")
	assert_true(Bowl.read_bones(a, Transform3D(Basis(), Vector3(0.05, 0.18, 0))) == 2, "stacked")

func test_throw_settles() -> void:
	var bowl := Bowl.new()
	tree.root.add_child(bowl)
	await tree.process_frame
	for seed in range(1, 11):
		var res := {"got": false, "r": {}}
		var cb := func(r: Dictionary) -> void:
			res.got = true
			res.r = r
		bowl.settled.connect(cb, CONNECT_ONE_SHOT)
		bowl.throw(seed)
		var t := 0.0
		while not res.got and t < 3.0:
			await tree.physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
		assert_true(res.got, "seed %d settled within 3 s" % seed)
		if res.got:
			var r: Dictionary = res.r
			assert_true(r.die >= 1 and r.die <= 6 and r.bones >= 0 and r.bones <= 2 and r.rune >= 0 and r.rune <= 3, "seed %d valid readings %s" % [seed, r])
			assert_true(bowl.all_pieces_inside(), "seed %d: all pieces inside the bowl" % seed)
	bowl.queue_free()
