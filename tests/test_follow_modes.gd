extends TestBase

func _min_pair_dist(pts: Array[Vector2]) -> float:
	var m := INF
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			m = minf(m, pts[i].distance_to(pts[j]))
	return m

func test_wedge_offsets() -> void:
	var o := FollowModes.formation_offsets(FollowModes.Shape.WEDGE, 7, 1.4)
	assert_true(o.size() == 7, "7 offsets")
	for v in o:
		assert_true(v.y > 0.0, "offset behind leader: %s" % v)
	assert_true(_min_pair_dist(o) >= 1.0, "no two offsets closer than 1.0")

func test_line_width() -> void:
	var o := FollowModes.formation_offsets(FollowModes.Shape.LINE, 7, 1.4)
	var xs := o.map(func(v): return v.x)
	assert_near(xs.max() - xs.min(), 6 * 1.4, 0.01, "line width")

func test_circle_radius() -> void:
	var o := FollowModes.formation_offsets(FollowModes.Shape.CIRCLE, 7, 1.4)
	var c := Vector2.ZERO
	for v in o:
		c += v
	c /= o.size()
	var r := o[0].distance_to(c)
	for v in o:
		assert_near(v.distance_to(c), r, 0.01, "equidistant from centroid")

func test_to_world_rotation() -> void:
	var w := FollowModes.to_world(Vector2(0, 1), Vector2(5, 5), PI / 2)
	assert_near((w - Vector2(5, 5)).length(), 1.0, 1e-4, "length preserved")
	assert_near((w - Vector2(5, 5)).dot(Vector2(0, 1)), 0.0, 1e-4, "rotated 90°")

func test_spring_rest_zero() -> void:
	var f := FollowModes.spring(Vector2(0, 0), Vector2(1.4, 0), 1.4, 5.0)
	assert_true(f.length() < 1e-4, "no force at rest length")

func test_spring_stretched_pulls() -> void:
	var f := FollowModes.spring(Vector2(0, 0), Vector2(3, 0), 1.4, 5.0)
	assert_true(f.x > 0.0, "pulls a toward b")

func test_spring_compressed_pushes() -> void:
	var f := FollowModes.spring(Vector2(0, 0), Vector2(0.5, 0), 1.4, 5.0)
	assert_true(f.x < 0.0, "pushes a away from b")

func test_separation_pushes_apart() -> void:
	var pts: Array[Vector2] = [Vector2(0, 0), Vector2(0.3, 0)]
	var s := FollowModes.separation(0, pts, 0.9)
	assert_true(s.x < 0.0, "point 0 pushed away from point 1")

func test_nearest_k() -> void:
	var pts: Array[Vector2] = [Vector2(0, 0), Vector2(5, 0), Vector2(1, 0), Vector2(9, 0), Vector2(2, 0)]
	var n := FollowModes.nearest(0, pts, 2)
	n.sort()
	assert_true(n == [2, 4], "nearest two are 2 and 4, got %s" % [n])

func test_extreme_values_no_nan() -> void:
	var limit := 12.0 * 2.0 + 0.001
	for extreme in [0, 1]:
		var t := Tuning.snapshot()
		for k in Tuning.RANGES:
			t[k] = Tuning.RANGES[k][extreme]
		var cap: float = t["leader_max_speed"] * t["member_speed_factor"]
		for identical in [false, true]:
			var pos: Array[Vector2] = []
			var vel: Array[Vector2] = []
			for i in 5:
				pos.append(Vector2.ZERO if identical else Vector2(i * 0.7, i * 0.3))
				vel.append(Vector2(1, 0))
			var nb := FollowModes.nearest(0, pos, int(t["net_neighbors"]))
			var a := FollowModes.net_velocity(0, pos, vel, Vector2(3, 3), nb, t, 1.0 / 120.0)
			var b := FollowModes.swarm_velocity(0, pos, vel, Vector2(3, 3), t)
			for v in [a, b]:
				assert_true(is_finite(v.x) and is_finite(v.y), "finite result (extreme %d)" % extreme)
				assert_true(v.length() <= cap + 0.001 and v.length() <= limit, "capped speed (extreme %d, %s)" % [extreme, v])

func test_ranges_cover_tuning() -> void:
	for k in Tuning.RANGES:
		var v = Tuning.get_value(k)
		assert_true(v != null, "%s exists" % k)
		var r: Array = Tuning.RANGES[k]
		assert_true(v >= r[0] and v <= r[1], "%s default inside range" % k)

func test_alex_values_pinned() -> void:
	var pinned := {
		"leader_max_speed": 7.13, "leader_accel": 34.17, "leader_decel": 31.14,
		"member_speed_factor": 1.32, "spacing": 1.65, "formation_turn_smooth": 11.69,
		"net_stiffness": 17.6, "net_neighbors": 2, "net_anchor": 6.9, "net_damping": 3.04,
		"swarm_cohesion": 2.19, "swarm_separation": 2.98, "swarm_alignment": 0.59, "swarm_seek": 2.98,
		"separation_radius": 1.34, "obstacle_feeler": 3.11, "obstacle_push": 10.03,
		"idle_gather": 0.59, "cam_follow": 12.55,
	}
	for k in pinned:
		assert_near(Tuning.get_value(k), pinned[k], 0.001, "%s pinned" % k)
