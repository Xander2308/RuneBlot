extends TestBase
## Auto-battle tests (no Odin). Battle time runs fast via --fixed-fps.

func _battle(seed: int) -> Battle:
	var b := Battle.new()
	b.seed = seed
	b.start_delay = 0.0
	tree.root.add_child(b)
	return b

func _run_until_end(b: Battle, max_s: float) -> bool:
	var res := {"done": false, "win": false}
	b.ended.connect(func(v): res.done = true; res.win = v, CONNECT_ONE_SHOT)
	var t := 0.0
	while not res.done and t < max_s:
		await tree.physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	return res.win if res.done else false

func test_without_odin_troop_narrowly_loses() -> void:
	var close := 0
	for seed in range(1, 6):
		var b := _battle(seed)
		await tree.process_frame
		var win: bool = await _run_until_end(b, 120.0)
		var survivors := b.living(CombatUnit.Team.ENEMY).size()
		assert_true(not win, "seed %d: troop loses without Odin" % seed)
		if survivors <= 3:
			close += 1
		b.queue_free()
		await tree.process_frame
	assert_true(close >= 3, "close fights: enemy ≤ 3 survivors in ≥ 3 of 5 seeds (got %d)" % close)

func test_berserker_hits_and_kills() -> void:
	var b := _battle(1)
	b.auto_start = false
	await tree.process_frame
	var bz := b.berserker
	var troop := b.living(CombatUnit.Team.TROOP)
	var packed := [troop[3], troop[4], troop[5]]  # warriors + mage (not the shield wall)
	for k in 3:  # pack three figures into the circle
		packed[k].global_position = bz.global_position + Vector3(1.0 + k * 0.6, 0, 0.3 * k)
	bz.start_windup()
	for i in 120 * 3:
		await tree.physics_frame
	var dead := 0
	for k in 3:
		if not packed[k].alive:
			dead += 1
	assert_true(dead >= 2, "berserker AoE kills 2–3 packed figures (killed %d)" % dead)
	b.queue_free()

func test_interrupt_cancels_windup() -> void:
	var b := _battle(1)
	b.auto_start = false
	await tree.process_frame
	var bz := b.berserker
	var u: CombatUnit = b.living(CombatUnit.Team.TROOP)[0]
	u.global_position = bz.global_position + Vector3(1.0, 0, 0)
	var hp := u.hp
	bz.start_windup()
	for i in 120:
		await tree.physics_frame
	bz.apply_stun(2.0)
	for i in 120 * 3:
		await tree.physics_frame
	assert_true(bz.windup_left < 0.0, "windup cancelled")
	assert_near(u.hp, hp, 0.01, "no AoE damage after interrupt")
	b.queue_free()

func test_world_speed_slows_everything() -> void:
	var b := _battle(1)
	await tree.process_frame
	for i in 60:
		await tree.physics_frame
	b.world_speed = 0.02
	var pos := b.all_units().map(func(u): return u.global_position)
	var hp := b.all_units().map(func(u): return u.hp)
	for i in 240:
		await tree.physics_frame
	var units := b.all_units()
	var hits := 0
	for i in units.size():
		assert_true(units[i].global_position.distance_to(pos[i]) < 0.5, "unit %d barely moves at 2 %%" % i)
		if units[i].hp < hp[i]:
			hits += 1
	assert_true(hits <= 2, "almost no attacks land in 2 s of slow motion (%d)" % hits)
	b.queue_free()

func test_gunst_from_kills_and_hits() -> void:
	var b := _battle(1)
	b.auto_start = false
	await tree.process_frame
	var g0 := b.gunst.value
	var enemy: CombatUnit = b.living(CombatUnit.Team.ENEMY)[0]
	var me: CombatUnit = b.living(CombatUnit.Team.TROOP)[0]
	enemy.take_damage(1.0, me)
	assert_near(b.gunst.value, g0 + BattleTuning.gunst_per_hit, 0.01, "+3 per own hit")
	enemy.take_damage(9999.0, me)
	assert_near(b.gunst.value, g0 + 2 * BattleTuning.gunst_per_hit + BattleTuning.gunst_per_kill, 0.01, "+10 per kill (+3 for the hit)")
	b.queue_free()

func test_camera_follows_the_fight_closely() -> void:
	var scene: Battle = load("res://prototypes/graybox_02_odin/battle.tscn").instantiate()
	scene.start_delay = 99.0
	tree.root.add_child(scene)
	await tree.process_frame
	var rig := scene.cam_rig
	assert_true(rig.camera_distance() < 13.0, "close-up framing, not a far overview (%.1f)" % rig.camera_distance())
	scene.set_physics_process(false)   # the battle would overwrite the track point
	rig.track_point = Vector3(6, 0, 2)
	for i in 240:
		await tree.process_frame
	assert_true(rig.look_point().distance_to(Vector3(6, 0, 2)) < 1.0, "camera drifted to the action")
	assert_true(rig.is_home(), "following counts as home framing")
	scene.queue_free()
	await tree.process_frame
