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

const PATH := [Vector2(-16, 2), Vector2(-4, 2), Vector2(-2, 0), Vector2(4, 0), Vector2(16, 0), Vector2(24, 0)]

func _setup(mode: int) -> Array:
	var lvl := _make_level()
	var troop := Troop.new()
	lvl.add_child(troop)
	troop.spawn(GrayboxLevel.SPAWN, int(OS.get_environment("SIM_SEED")) if OS.has_environment("SIM_SEED") else 1)
	troop.mode = mode
	await tree.physics_frame
	return [lvl, troop]

func _p2(n: Node3D) -> Vector2:
	return Vector2(n.global_position.x, n.global_position.z)

func test_path_all_modes() -> void:
	for mode in [Troop.Mode.FORMATION, Troop.Mode.NET, Troop.Mode.SWARM]:
		var s: Array = await _setup(mode)
		var lvl: GrayboxLevel = s[0]
		var troop: Troop = s[1]
		var wp := 0
		var t := 0.0
		var dt := 1.0 / 120.0
		var hist: Array = []  # per second: [leader_pos, follower_positions]
		var stuck_reported := false
		while t < 40.0 and wp < PATH.size():
			var lp := _p2(troop.leader)
			if lp.distance_to(PATH[wp]) < 1.5:
				wp += 1
				if wp >= PATH.size():
					break
			troop.leader.set_script_input((PATH[wp] - lp).normalized())
			await tree.physics_frame
			t += dt
			if int(t / dt) % 120 == 0:
				hist.append([_p2(troop.leader), troop.members().map(func(m): return _p2(m))])
				if hist.size() > 3 and not stuck_reported:
					var a: Array = hist[-4]
					var b: Array = hist[-1]
					if a[0].distance_to(b[0]) > 2.0:
						for i in b[1].size():
							if a[1][i].distance_to(b[1][i]) < 0.2:
								assert_true(false, "mode %d: follower %d stuck near %s at t=%.1f" % [mode, i, b[1][i], t])
								stuck_reported = true
		assert_true(wp >= PATH.size(), "mode %d: leader reached the curve (wp %d, t %.1f)" % [mode, wp, t])
		var lp := _p2(troop.leader)
		for m in troop.members():
			var mp := _p2(m)
			assert_true(mp.distance_to(lp) <= 10.0, "mode %d: follower %s within 10 m of leader (%.1f m)" % [mode, m.role, mp.distance_to(lp)])
			assert_true(absf(mp.x) <= GrayboxLevel.SIZE.x / 2 and absf(mp.y) <= GrayboxLevel.SIZE.y / 2, "mode %d: inside bounds" % mode)
		lvl.queue_free()
		await tree.physics_frame

func test_mode_switch_no_spike() -> void:
	var s: Array = await _setup(Troop.Mode.FORMATION)
	var lvl: GrayboxLevel = s[0]
	var troop: Troop = s[1]
	var cap := Tuning.leader_max_speed * Tuning.member_speed_factor + 0.01
	var last: Array = troop.members().map(func(m): return _p2(m))
	var max_v := 0.0
	var max_jump := 0.0
	for tick in 120 * 9:
		if tick == 360:
			troop.mode = Troop.Mode.NET
		if tick == 720:
			troop.mode = Troop.Mode.SWARM
		troop.leader.set_script_input(Vector2(1, 0) if tick < 120 * 4 else Vector2(0, 1))
		await tree.physics_frame
		var now: Array = troop.members().map(func(m): return _p2(m))
		for i in now.size():
			max_jump = maxf(max_jump, now[i].distance_to(last[i]))
			max_v = maxf(max_v, Vector2(troop.members()[i].velocity.x, troop.members()[i].velocity.z).length())
		last = now
	assert_true(max_v <= cap, "speed never above cap (max %.2f, cap %.2f)" % [max_v, cap])
	assert_true(max_jump <= 0.5, "no tick jump > 0.5 m (max %.3f)" % max_jump)
	lvl.queue_free()
	await tree.physics_frame

func test_reverse_and_stop() -> void:
	for mode in [Troop.Mode.FORMATION, Troop.Mode.NET, Troop.Mode.SWARM]:
		var s: Array = await _setup(mode)
		var lvl: GrayboxLevel = s[0]
		var troop: Troop = s[1]
		var min_d := INF
		for tick in 120 * 8:
			var dir := Vector2.ZERO
			if tick < 360:
				dir = Vector2(1, 0)
			elif tick < 600:
				dir = Vector2(-1, 0)
			troop.leader.set_script_input(dir)
			await tree.physics_frame
			var lp := _p2(troop.leader)
			for m in troop.members():
				min_d = minf(min_d, _p2(m).distance_to(lp))
		assert_true(min_d >= 0.4, "mode %d: nobody runs through the leader (min %.2f m)" % [mode, min_d])
		for m in troop.members():
			var sp := Vector2(m.velocity.x, m.velocity.z).length()
			assert_true(sp < 0.3, "mode %d: %s settled when idle (speed %.2f)" % [mode, m.role, sp])
		lvl.queue_free()
		await tree.physics_frame

func test_bridge_pocket_not_stuck() -> void:
	# review repro: start right at the bridge so rear slots sit beside the rails
	var lvl := _make_level()
	var troop := Troop.new()
	lvl.add_child(troop)
	troop.spawn(Vector3(6.5, 0, 0), 1)
	troop.mode = Troop.Mode.FORMATION
	await tree.physics_frame
	var path := [Vector2(16, 0), Vector2(24, 0), Vector2(24, 14)]
	var wp := 0
	var rays := 0
	var ticks := 0
	for tick in 120 * 25:
		var lp := _p2(troop.leader)
		if wp < path.size() and lp.distance_to(path[wp]) < 1.5:
			wp += 1
		troop.leader.set_script_input((path[wp] - lp).normalized() if wp < path.size() else Vector2.ZERO)
		troop.ray_count = 0
		await tree.physics_frame
		rays += troop.ray_count
		ticks += 1
	assert_true(wp >= path.size(), "leader reached curve end")
	var lp := _p2(troop.leader)
	for m in troop.members():
		assert_true(_p2(m).distance_to(lp) <= 10.0, "%s rejoined (%.1f m away, at %s)" % [m.role, _p2(m).distance_to(lp), _p2(m)])
	assert_true(float(rays) / ticks < 120.0, "line-of-sight rays per tick stay small (avg %.0f)" % (float(rays) / ticks))
	lvl.queue_free()
	await tree.physics_frame

func test_idle_no_jitter() -> void:
	for mode in [Troop.Mode.FORMATION, Troop.Mode.NET, Troop.Mode.SWARM]:
		var s: Array = await _setup(mode)
		var lvl: GrayboxLevel = s[0]
		var troop: Troop = s[1]
		for tick in 120 * 7:
			troop.leader.set_script_input(Vector2(1, 0.2) if tick < 120 * 3 else Vector2.ZERO)
			await tree.physics_frame
		var p0: Array = troop.members().map(func(m): return _p2(m))
		var r0: Array = troop.members().map(func(m): return m.rotation.y)
		var path_len: Array = []
		path_len.resize(p0.size())
		path_len.fill(0.0)
		var last: Array = p0.duplicate()
		for tick in 120 * 3:
			await tree.physics_frame
			var now: Array = troop.members().map(func(m): return _p2(m))
			for i in now.size():
				path_len[i] += now[i].distance_to(last[i])
			last = now
		for i in p0.size():
			var m: TroopMember = troop.members()[i]
			assert_true(path_len[i] < 0.05, "mode %d: %s stands still (moved %.3f m in 3 s)" % [mode, m.role, path_len[i]])
			assert_true(absf(angle_difference(r0[i], m.rotation.y)) < deg_to_rad(5), "mode %d: %s does not twitch around" % [mode, m.role])
		lvl.queue_free()
		await tree.physics_frame

func test_regroup_brings_lost_figure_back() -> void:
	var lvl := _make_level()
	var troop := Troop.new()
	lvl.add_child(troop)
	troop.spawn(Vector3(18, 0, 0), 1)
	troop.mode = Troop.Mode.NET
	await tree.physics_frame
	# one figure lost on the far side of the river and the rock wall
	troop.members()[3].global_position = Vector3(-20, 0, 12)
	await tree.physics_frame
	troop.regroup()
	for tick in 120 * 4:
		troop.leader.set_script_input(Vector2.ZERO)
		await tree.physics_frame
	var lp := _p2(troop.leader)
	for m in troop.members():
		assert_true(_p2(m).distance_to(lp) <= 6.0, "%s back with the troop (%.1f m)" % [m.role, _p2(m).distance_to(lp)])
	lvl.queue_free()
	await tree.physics_frame
