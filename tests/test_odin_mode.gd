extends TestBase

func _make(gunst: float) -> Array:
	var b := Battle.new()
	b.start_delay = 0.0
	tree.root.add_child(b)
	var bowl := Bowl.new()
	tree.root.add_child(bowl)
	var o := OdinMode.new()
	tree.root.add_child(o)
	o.setup(b, bowl)
	await tree.process_frame
	b.gunst.value = gunst
	return [b, bowl, o]

func _free(s: Array) -> void:
	for n in s:
		n.queue_free()
	await tree.process_frame

func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await tree.physics_frame
		t += 1.0 / Engine.physics_ticks_per_second

func _wait_idle(o: OdinMode, max_s: float) -> void:
	var t := 0.0
	while o.state != OdinMode.State.IDLE and t < max_s:
		await tree.physics_frame
		t += 1.0 / Engine.physics_ticks_per_second

func test_enter_needs_gunst() -> void:
	var s: Array = await _make(15)
	var o: OdinMode = s[2]
	assert_true(not o.try_enter(), "15 Gunst: cannot enter")
	s[0].gunst.value = 25
	assert_true(o.try_enter(), "25 Gunst: enter")
	assert_true(o.state == OdinMode.State.CHOOSE_POWER, "choosing power")
	await _free(s)

func test_world_speed_in_and_out() -> void:
	var s: Array = await _make(60)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	o.try_enter()
	assert_near(b.world_speed, BattleTuning.odin_world_speed, 0.0001, "slow motion")
	o.cancel()
	assert_near(b.world_speed, 1.0, 0.0001, "back to normal")
	assert_true(o.state == OdinMode.State.IDLE, "idle")
	await _free(s)

func test_drain_until_the_throw() -> void:
	var s: Array = await _make(80)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	o.try_enter()
	o.choose_power(OdinMode.ROOTS)
	await _wait(2.0)
	assert_near(b.gunst.value, 70.0, 0.6, "2 s choosing drains 10")
	assert_true(o.choose_target(b.berserker.global_position), "target ok")
	await _wait(1.0)
	assert_near(b.gunst.value, 65.0, 0.6, "still drains while waiting to throw")
	o.throw_bag()
	var v := b.gunst.value
	await _wait(0.8)
	assert_near(b.gunst.value, v, 0.001, "hourglass stands while the bag rolls")
	await _free(s)

func test_exact_cost_is_not_offered() -> void:
	var s: Array = await _make(30)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	o.try_enter()
	assert_true(not o.choose_power(OdinMode.BLITZ), "exactly 30: Blitz not offered (would end at once)")
	assert_true(o.choose_power(OdinMode.ROOTS), "roots still fine")
	b.gunst.value = BattleTuning.min_cost()
	await _wait(0.1)
	await _free(s)
	var s2: Array = await _make(BattleTuning.min_cost())
	assert_true(not s2[2].can_enter(), "exactly min cost: cannot enter")
	await _free(s2)

func test_close_stops_the_bowl() -> void:
	var s: Array = await _make(60)
	var b: Battle = s[0]
	var bowl: Bowl = s[1]
	var o: OdinMode = s[2]
	o.try_enter()
	o.choose_power(OdinMode.BLITZ)
	o.choose_target(b.berserker.global_position)
	o.throw_bag()
	await _wait(0.2)
	o._close()
	assert_true(not bowl.is_rolling(), "roll stopped on close")
	await _free(s)

func test_power_card_click() -> void:
	var scene: Battle = load("res://prototypes/graybox_02_odin/battle.tscn").instantiate()
	scene.start_delay = 0.0
	tree.root.add_child(scene)
	await tree.process_frame
	await tree.physics_frame
	scene.gunst.value = 60
	scene.odin.try_enter()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	scene.hud.card(OdinMode.ROOTS).gui_input.emit(ev)
	assert_true(scene.odin.power == OdinMode.ROOTS, "clicking card 2 picks Wurzeln")
	scene.queue_free()
	await tree.process_frame

func test_timeout_ends_without_effect() -> void:
	var s: Array = await _make(22)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	o.try_enter()
	o.choose_power(OdinMode.ROOTS)
	await _wait(1.0)
	assert_true(o.state == OdinMode.State.IDLE, "hourglass ran out → idle")
	assert_near(b.gunst.value, 20.0, 0.01, "reserved cost returned, free part gone")
	assert_near(b.gunst.reserved, 0.0, 0.001, "no reservation left")
	assert_near(b.world_speed, 1.0, 0.001, "normal speed")
	for e in b.living(CombatUnit.Team.ENEMY):
		assert_true(not e.is_rooted(), "nobody rooted")
	await _free(s)

func test_blitz_full_flow() -> void:
	var s: Array = await _make(60)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	var bz := b.berserker
	var hp0 := bz.hp
	bz.start_windup()
	o.try_enter()
	o.choose_power(OdinMode.BLITZ)
	assert_true(o.choose_target(bz.global_position), "berserker targeted")
	o.throw_bag()
	assert_true(o.state == OdinMode.State.ROLL, "rolling")
	await _wait_idle(o, 6.0)
	assert_true(o.state == OdinMode.State.IDLE, "released")
	assert_true(bz.hp <= hp0 - BattleTuning.blitz_damage + 0.01, "blitz hit (hp %.0f → %.0f)" % [hp0, bz.hp])
	assert_true(bz.is_stunned(), "stunned")
	assert_true(bz.windup_left < 0.0, "windup interrupted")
	assert_true(b.gunst.value <= 60.0 - 30.0 + 0.01 and b.gunst.value >= 60.0 - 30.0 - 2.0, "cost 30 (+tiny drain), now %.1f" % b.gunst.value)
	await _free(s)

func test_target_died_retargets() -> void:
	var s: Array = await _make(60)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	var e: CombatUnit = b.living(CombatUnit.Team.ENEMY)[0]
	var others := b.living(CombatUnit.Team.ENEMY).filter(func(x): return x != e)
	var hp_sum := 0.0
	for x in others:
		hp_sum += x.hp
	o.try_enter()
	o.choose_power(OdinMode.BLITZ)
	o.choose_target(e.global_position)
	e.take_damage(9999.0, null)
	o.throw_bag()
	await _wait_idle(o, 6.0)
	var hp_after := 0.0
	for x in others:
		hp_after += x.hp
	assert_true(hp_after < hp_sum, "blitz went to the nearest living enemy instead")
	await _free(s)

func test_battle_end_during_mode() -> void:
	var s: Array = await _make(60)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	o.try_enter()
	o.choose_power(OdinMode.BLITZ)
	for x in b.living(CombatUnit.Team.ENEMY):
		x.take_damage(99999.0, null)
	await _wait(0.2)
	assert_true(o.state == OdinMode.State.IDLE, "mode closed at battle end")
	assert_near(b.world_speed, 1.0, 0.001, "normal speed")
	assert_near(b.gunst.reserved, 0.0, 0.001, "reservation returned")
	await _free(s)

func test_space_spam_no_double_cast() -> void:
	var s: Array = await _make(80)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	o.handle_space()
	o.handle_power_key(OdinMode.ROOTS)
	o.handle_click(b.berserker.global_position)
	for i in 10:
		o.handle_space()
		await tree.physics_frame
	await _wait_idle(o, 6.0)
	for i in 5:
		o.handle_click(b.berserker.global_position)
	await _wait(0.5)
	assert_true(o.casts == 1, "exactly one cast (got %d)" % o.casts)
	assert_true(b.gunst.value >= 0.0, "never negative")
	await _free(s)

func test_valkyrie_revives() -> void:
	var s: Array = await _make(60)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	var u: CombatUnit = b.living(CombatUnit.Team.TROOP)[3]
	u.take_damage(99999.0, null)
	assert_true(not u.alive, "fallen")
	o.try_enter()
	o.choose_power(OdinMode.VALKYRIE)
	assert_true(o.choose_target(u.global_position), "fallen figure targeted")
	o.throw_bag()
	await _wait_idle(o, 6.0)
	assert_true(u.alive and u.hp >= u.max_hp - 0.01, "revived at full health")
	await _free(s)

func test_restart_during_mode_is_clean() -> void:
	var scene: Battle = load("res://prototypes/graybox_02_odin/battle.tscn").instantiate()
	scene.start_delay = 0.0
	tree.root.add_child(scene)
	await tree.process_frame
	await tree.physics_frame
	scene.gunst.value = 60
	scene.odin.try_enter()
	scene.odin.choose_power(OdinMode.BLITZ)
	scene.living(CombatUnit.Team.TROOP)[0].take_damage(99999.0, null)
	scene.full_restart()
	await tree.process_frame
	assert_near(scene.world_speed, 1.0, 0.001, "normal speed after restart")
	assert_true(scene.odin.state == OdinMode.State.IDLE, "odin idle")
	assert_near(scene.gunst.value, BattleTuning.gunst_start, 0.001, "gunst reset")
	assert_true(scene.living(CombatUnit.Team.TROOP).size() == 8 and scene.living(CombatUnit.Team.ENEMY).size() == 8, "fresh units")
	assert_true(not scene.fx.is_active(), "fx off")
	assert_true(not scene.bowl.visible, "bowl hidden")
	scene.queue_free()
	await tree.process_frame

func test_hud_no_focus() -> void:
	var scene: Battle = load("res://prototypes/graybox_02_odin/battle.tscn").instantiate()
	tree.root.add_child(scene)
	await tree.process_frame
	var stack: Array = [scene.hud]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control:
			assert_true(n.focus_mode == Control.FOCUS_NONE, "%s takes no focus" % n.name)
		stack.append_array(n.get_children())
	scene.queue_free()
	await tree.process_frame
