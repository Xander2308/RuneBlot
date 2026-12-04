extends TestBase
## Odin moment v2: Space → slow-mo + 8 s to pick a power → dice fall automatically → numbers →
## real time + action. Targets are picked automatically.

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
	await tree.physics_frame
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
	s[0].gunst.value = 20
	assert_true(o.try_enter(), "20 Gunst: enter")
	assert_true(o.state == OdinMode.State.CHOOSE, "choosing")
	assert_true(s[1].visible, "bowl is there right away")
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

func test_no_gunst_drain_while_choosing() -> void:
	var s: Array = await _make(60)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	o.try_enter()
	await _wait(3.0)
	assert_near(b.gunst.value, 60.0, 0.6, "nothing drains (only kills/hits may add)")
	assert_true(o.time_left() < 5.5 and o.time_left() > 4.5, "8 s window counting down (%.1f)" % o.time_left())
	await _free(s)

func test_timeout_ends_without_effect() -> void:
	var s: Array = await _make(60)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	o.try_enter()
	await _wait(8.3)
	assert_true(o.state == OdinMode.State.IDLE, "8 s over → idle")
	assert_true(o.casts == 0, "no cast")
	assert_true(b.gunst.value >= 60.0 - 0.001, "no Gunst spent")
	assert_near(b.world_speed, 1.0, 0.001, "normal speed")
	await _free(s)

func test_blitz_auto_targets_winding_berserker() -> void:
	var s: Array = await _make(60)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	var bz := b.berserker
	var hp0 := bz.hp
	bz.start_windup()
	o.try_enter()
	assert_true(o.choose_power(OdinMode.BLITZ), "blitz chosen")
	assert_true(o.state == OdinMode.State.ROLL, "dice fall right away")
	await _wait_idle(o, 6.0)
	assert_true(o.state == OdinMode.State.IDLE, "released")
	assert_true(bz.hp <= hp0 - BattleTuning.blitz_damage + 0.01, "blitz hit the berserker (hp %.0f → %.0f)" % [hp0, bz.hp])
	assert_true(bz.is_stunned() and bz.windup_left < 0.0, "stunned, windup interrupted")
	assert_true(o.casts == 1, "one cast")
	await _free(s)

func test_roots_auto_target_densest_group() -> void:
	var s: Array = await _make(60)
	var b: Battle = s[0]
	var enemies := b.living(CombatUnit.Team.ENEMY)
	for k in enemies.size():  # everyone spread out …
		enemies[k].global_position = Vector3(-12 + k * 4.5, 0, -7)
	for k in 3:  # … except three huddled together
		enemies[k].global_position = Vector3(10, 0, 7 + k * 0.6)
	var p = Powers.auto_target(OdinMode.ROOTS, b)
	assert_true(p != null and Vector2(p.x, p.z).distance_to(Vector2(10, 7.6)) < 1.5, "roots aim at the huddle (%s)" % [p])
	await _free(s)

func test_valkyrie_auto_revives_fallen() -> void:
	var s: Array = await _make(60)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	assert_true(not o.has_target(OdinMode.VALKYRIE), "nobody hurt: no Walküren target")
	var u: CombatUnit = b.living(CombatUnit.Team.TROOP)[3]
	b.living(CombatUnit.Team.TROOP)[1].take_damage(30.0, null)
	u.take_damage(99999.0, null)
	o.try_enter()
	assert_true(o.choose_power(OdinMode.VALKYRIE), "valkyrie chosen")
	await _wait_idle(o, 6.0)
	assert_true(u.alive and u.hp >= u.max_hp - 0.01, "fallen figure revived first")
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
	assert_true(o.state == OdinMode.State.IDLE, "closed at battle end")
	assert_near(b.world_speed, 1.0, 0.001, "normal speed")
	assert_near(b.gunst.reserved, 0.0, 0.001, "reservation returned")
	assert_true(not s[1].is_rolling(), "bowl stopped")
	await _free(s)

func test_space_spam_no_double_cast() -> void:
	var s: Array = await _make(80)
	var b: Battle = s[0]
	var o: OdinMode = s[2]
	o.handle_space()
	o.handle_power_key(OdinMode.ROOTS)
	for i in 10:
		o.handle_space()
		o.handle_power_key(OdinMode.BLITZ)
		await tree.physics_frame
	await _wait_idle(o, 6.0)
	assert_true(o.casts == 1, "exactly one cast (got %d)" % o.casts)
	assert_true(b.gunst.value >= 0.0, "never negative")
	await _free(s)

func test_exact_cost_is_enough() -> void:
	var s: Array = await _make(30)
	var o: OdinMode = s[2]
	o.try_enter()
	assert_true(o.choose_power(OdinMode.BLITZ), "exactly 30 Gunst buys Blitz (nothing drains)")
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
	assert_true(scene.cam_rig.is_home(), "camera back home")
	scene.queue_free()
	await tree.process_frame

func test_camera_zooms_in_and_out() -> void:
	var scene: Battle = load("res://prototypes/graybox_02_odin/battle.tscn").instantiate()
	scene.start_delay = 0.0
	tree.root.add_child(scene)
	await tree.process_frame
	await tree.physics_frame
	var home := scene.cam_rig.camera_distance()
	scene.gunst.value = 60
	scene.odin.try_enter()
	await _wait(1.0)
	assert_true(scene.cam_rig.camera_distance() < home * 0.7, "camera moved in (%.1f → %.1f)" % [home, scene.cam_rig.camera_distance()])
	scene.odin.choose_power(OdinMode.BLITZ)
	await _wait_idle(scene.odin, 6.0)
	await _wait(4.0)
	assert_true(scene.cam_rig.is_home(), "camera slowly back out after the action")
	scene.queue_free()
	await tree.process_frame

func test_hud_no_focus_and_card_click() -> void:
	var scene: Battle = load("res://prototypes/graybox_02_odin/battle.tscn").instantiate()
	scene.start_delay = 0.0
	tree.root.add_child(scene)
	await tree.process_frame
	await tree.physics_frame
	var stack: Array = [scene.hud]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control:
			assert_true(n.focus_mode == Control.FOCUS_NONE, "%s takes no focus" % n.name)
		stack.append_array(n.get_children())
	scene.gunst.value = 60
	scene.odin.try_enter()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	scene.hud.card(OdinMode.ROOTS).gui_input.emit(ev)
	assert_true(scene.odin.power == OdinMode.ROOTS, "clicking card 2 picks Wurzeln")
	scene.queue_free()
	await tree.process_frame
