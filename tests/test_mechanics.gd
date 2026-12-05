extends TestBase
## Unit mechanics, package A (design/einheiten-mechaniken.md): Skjaldborg, fire arrows,
## berserker rage and the Jarl's spear that dedicates an enemy to Odin.

func _battle(troop: Array, enemies: Array, bz: Variant = null) -> Battle:
	var b := Battle.new()
	b.standalone = false
	b.with_ui = false
	b.mechanics = true
	b.start_delay = 0.0
	b.troop_spec = troop
	b.enemy_spec = enemies
	b.berserker_at = bz
	tree.root.add_child(b)
	return b

func _frames(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _unit(b: Battle, kind: String) -> Array:
	var out := []
	for u in b.all_units():
		if u.kind == kind:
			out.append(u)
	return out

func test_two_shields_side_by_side_lock_into_a_shield_wall() -> void:
	var b := _battle([["shield", TroopMember.Role.SHIELD, Vector3(0, 0, 0)], ["shield", TroopMember.Role.SHIELD, Vector3(0, 0, 1.8)]],
		[["enemy_archer", Vector3(9, 0, 0.9)]])
	await _frames(3)
	var sh: Array = _unit(b, "shield")
	assert_true(sh[0].shield_wall and sh[1].shield_wall, "close together they form a Skjaldborg")
	var archer: CombatUnit = _unit(b, "enemy_archer")[0]
	var hp: float = sh[0].hp
	sh[0].rotation.y = atan2(-1.0, 0.0)   # facing the archer (+x)
	sh[0].take_damage(10.0, archer)
	assert_true(hp - sh[0].hp <= 4.01, "arrows from the front mostly glance off (%.1f taken)" % (hp - sh[0].hp))
	sh[1].global_position = Vector3(0, 0, 8)
	await _frames(2)
	assert_false(sh[0].shield_wall, "alone the wall falls apart")
	b.queue_free()

func test_fire_arrows_are_announced_then_burn_where_the_troop_crowds() -> void:
	var troop := []
	for i in 4:
		troop.append(["warrior", TroopMember.Role.WARRIOR, Vector3(0, 0, i * 0.9)])
	var b := _battle(troop, [["enemy_archer", Vector3(8, 0, 1)], ["enemy_archer", Vector3(8, 0, 3)]])
	b.fire_interval = 0.5
	await _frames(2)
	for u in b.living(CombatUnit.Team.TROOP):   # hold them where they crowd
		u.apply_root(99.0)
	var seen_warning := false
	var burning := false
	for i in 240:
		await tree.physics_frame
		if b.fire_zone != null and b.fire_zone.warning:
			seen_warning = true
			assert_true(Vector2(b.fire_zone.centre.x, b.fire_zone.centre.z).distance_to(Vector2(0, 1.35)) < 2.0, "aimed at the crowd")
		if b.fire_zone != null and not b.fire_zone.warning:
			burning = true
			break
	assert_true(seen_warning, "a warning circle comes first")
	assert_true(burning, "then the ground burns")
	var hp_before := 0.0
	for u in b.living(CombatUnit.Team.TROOP):
		hp_before += u.hp
	await _frames(60)
	var hp_after := 0.0
	for u in b.living(CombatUnit.Team.TROOP):
		hp_after += u.hp
	assert_true(hp_after < hp_before, "standing in the fire hurts")
	b.queue_free()

func test_berserker_rages_then_collapses_exhausted() -> void:
	var b := _battle([["warrior", TroopMember.Role.WARRIOR, Vector3(0, 0, 0)]], [], Vector3(1.2, 0, 0))
	await _frames(2)
	var bz: Berserker = b.berserker
	bz.take_damage(bz.max_hp * 0.55, null)
	await _frames(2)
	assert_true(bz.raging, "below half health he goes berserk")
	bz.apply_stun(2.0)
	assert_false(bz.is_stunned(), "in his rage nothing stops him")
	var hp := bz.hp
	b.clock += BattleTuning.rage_time + 0.1
	await _frames(2)
	assert_false(bz.raging, "the rage burns out")
	assert_true(bz.exhausted, "and leaves him exhausted")
	bz.take_damage(10.0, null)
	assert_true(hp - bz.hp >= 19.9, "exhausted he takes double damage (%.1f)" % (hp - bz.hp))
	b.queue_free()

func test_the_jarl_dedicates_an_enemy_to_odin() -> void:
	var b := _battle([["leader", TroopMember.Role.LEADER, Vector3(0, 0, 0)]], [["grunt", Vector3(8, 0, 0)], ["grunt", Vector3(8, 0, 2)]])
	await _frames(3)
	var marked := []
	for u in b.living(CombatUnit.Team.ENEMY):
		if u.dedicated:
			marked.append(u)
	assert_eq(marked.size(), 1, "one enemy is dedicated to Odin as the fight begins")
	var g := b.gunst.value
	(marked[0] as CombatUnit).take_damage(99999.0, null)
	assert_true(b.gunst.value >= g + BattleTuning.gunst_dedicated - 0.01, "its fall pays extra Gunst")
	b.queue_free()

func test_graybox2_field_stays_as_it_was() -> void:
	var b := Battle.new()   # the standalone benchmark battle keeps its old rules
	assert_false(b.mechanics, "mechanics are off unless switched on")
	b.free()

func test_archers_pick_enemy_archers_first() -> void:
	var b := _battle([["archer", TroopMember.Role.ARCHER, Vector3(0, 0, 0)]],
		[["grunt", Vector3(4, 0, 0)], ["enemy_archer", Vector3(6.5, 0, 1)]])
	await _frames(3)
	var a: CombatUnit = _unit(b, "archer")[0]
	assert_true(a.target != null and a.target.kind == "enemy_archer", "Rabenauge: the enemy bowman first, not the nearest grunt")
	b.queue_free()

func test_the_volva_weakens_a_crowd_with_galdr() -> void:
	var b := _battle([["mage", TroopMember.Role.MAGE, Vector3(0, 0, 0)]],
		[["grunt", Vector3(5, 0, 0)], ["grunt", Vector3(5, 0, 1.2)], ["grunt", Vector3(5.5, 0, -1)]])
	b.galdr_interval = 0.3
	for u in b.all_units():
		u.apply_root(99.0)
	var weak := false
	for i in 120:
		await tree.physics_frame
		for e in b.living(CombatUnit.Team.ENEMY):
			weak = weak or e.weakened()
		if weak:
			break
	assert_true(weak, "enemies in the rune circle are weakened")
	var g: CombatUnit = b.living(CombatUnit.Team.ENEMY)[0]
	var m: CombatUnit = _unit(b, "mage")[0]
	var hp := m.hp
	m.take_damage(10.0, g)
	assert_true(hp - m.hp < 10.0 * (1.0 - BattleTuning.galdr_cut) + 0.01, "a weakened enemy hits softer")
	b.queue_free()

func test_raiders_hit_harder_as_a_pack() -> void:
	var b := _battle([["warrior", TroopMember.Role.WARRIOR, Vector3(0, 0, 0)]],
		[["grunt", Vector3(1, 0, 0)], ["grunt", Vector3(0, 0, 1)], ["grunt", Vector3(-1, 0, 0)]])
	await _frames(2)
	var w: CombatUnit = _unit(b, "warrior")[0]
	var g: CombatUnit = b.living(CombatUnit.Team.ENEMY)[0]
	var hp := w.hp
	w.take_damage(10.0, g)
	assert_true(hp - w.hp >= 10.0 * (1.0 + BattleTuning.pack_bonus) - 0.01, "three raiders on one target: the pack bonus")
	b.queue_free()

func test_melee_spreads_into_duels_instead_of_one_clump() -> void:
	var troop := []
	for i in 4:
		troop.append(["warrior", TroopMember.Role.WARRIOR, Vector3(0, 0, i * 1.6)])
	var b := _battle(troop, [["grunt", Vector3(5, 0, 0)], ["grunt", Vector3(5, 0, 1.6)], ["grunt", Vector3(5, 0, 3.2)], ["grunt", Vector3(5, 0, 4.8)]])
	await _frames(70)
	var counts := {}
	for u in b.living(CombatUnit.Team.TROOP):
		if u.target:
			counts[u.target] = counts.get(u.target, 0) + 1
	var most := 0
	for k in counts:
		most = maxi(most, counts[k])
	assert_true(most <= 2, "no enemy is mobbed by more than two warriors (max %d)" % most)
	assert_true(counts.size() >= 3, "most enemies get an opponent (%d)" % counts.size())
	b.queue_free()

func test_lasting_states_are_shown_as_marks_not_text() -> void:
	var b := _battle([["shield", TroopMember.Role.SHIELD, Vector3(0, 0, 0)], ["shield", TroopMember.Role.SHIELD, Vector3(0, 0, 1.8)], ["leader", TroopMember.Role.LEADER, Vector3(-2, 0, 1)]],
		[["grunt", Vector3(8, 0, 1)]])
	await _frames(4)
	var sh: CombatUnit = _unit(b, "shield")[0]
	assert_eq(sh._status_text(), "", "a shield wall needs no words over the heads")
	assert_true(b.wall_links_visible() >= 1, "a golden link on the ground joins the wall")
	var foe: CombatUnit = b.living(CombatUnit.Team.ENEMY)[0]
	assert_eq(foe._status_text(), "", "Odin's mark is a rune, not a label")
	assert_true(foe.odin_mark != null and foe.odin_mark.visible, "the dedicated enemy carries Odin's rune")
	b.queue_free()

func test_warriors_open_with_a_boar_snout_charge() -> void:
	var b := _battle([["warrior", TroopMember.Role.WARRIOR, Vector3(0, 0, 0)]], [["grunt", Vector3(1.0, 0, 0)]])
	await _frames(2)
	var w: CombatUnit = _unit(b, "warrior")[0]
	var g: CombatUnit = b.living(CombatUnit.Team.ENEMY)[0]
	w.charged = false   # it may already have struck during the first frames
	g.stunned_until = -1.0
	var before := g.pos2()
	w._hit_target = g
	w._land_hit()
	assert_true(g.pos2().distance_to(before) >= 0.8, "the first blow throws the enemy back (%.2f m)" % g.pos2().distance_to(before))
	assert_true(g.is_stunned(), "and staggers it")
	var p2 := g.pos2()
	g.stunned_until = -1.0
	w._hit_target = g
	w._land_hit()
	assert_true(g.pos2().distance_to(p2) < 0.1, "only the opening blow does that")
	b.queue_free()

func test_the_last_enemy_falls_in_slow_motion() -> void:
	var b := _battle([["warrior", TroopMember.Role.WARRIOR, Vector3(0, 0, 0)]], [["grunt", Vector3(6, 0, 0)], ["grunt", Vector3(6, 0, 2)]])
	await _frames(2)
	var w: CombatUnit = _unit(b, "warrior")[0]
	var gs: Array = _unit(b, "grunt")
	gs[0].take_damage(9999.0, w)
	assert_true(Engine.time_scale == 1.0, "an ordinary kill: no slow motion")
	gs[1].take_damage(9999.0, w)
	assert_true(Engine.time_scale < 0.5, "the last one: the world slows (%.2f)" % Engine.time_scale)
	await tree.create_timer(Battle.FINAL_BLOW_TIME + 0.3, true, false, true).timeout
	assert_eq(Engine.time_scale, 1.0, "and runs on again")
	b.queue_free()

func test_a_slain_fighter_is_thrown_back_from_the_blow() -> void:
	var b := _battle([["warrior", TroopMember.Role.WARRIOR, Vector3(0, 0, 0)]], [["grunt", Vector3(3, 0, 0)], ["grunt", Vector3(6, 0, 4)]])
	await _frames(2)
	var w: CombatUnit = _unit(b, "warrior")[0]
	var g: CombatUnit = _unit(b, "grunt")[0]
	g.take_damage(9999.0, w)
	await tree.create_timer(0.5, true, false, true).timeout
	var off := g._visual.global_position.x - g.global_position.x
	assert_true(off > 0.25, "the body lands away from the killer (%.2f)" % off)
	b.queue_free()

func test_several_attackers_surround_one_foe_instead_of_queuing() -> void:
	var troop := [["warrior", TroopMember.Role.WARRIOR, Vector3(0, 0, 0)], ["warrior", TroopMember.Role.WARRIOR, Vector3(0, 0, 1.4)], ["warrior", TroopMember.Role.WARRIOR, Vector3(0, 0, -1.4)]]
	var b := _battle(troop, [["grunt", Vector3(7, 0, 0)]])
	await _frames(2)
	var g: CombatUnit = _unit(b, "grunt")[0]
	g.max_hp = 99999.0
	g.hp = 99999.0
	g.apply_root(99.0)
	await _frames(840)   # 7 s: the charges, the approach, the spreading
	var angs := []
	for w in _unit(b, "warrior"):
		var d: Vector2 = w.pos2() - g.pos2()
		angs.append(d.angle())
	var closest := INF
	for i in angs.size():
		for j in range(i + 1, angs.size()):
			closest = minf(closest, absf(angle_difference(angs[i], angs[j])))
	assert_true(closest > 0.75, "they spread round it (closest pair %.2f rad apart)" % closest)
	b.queue_free()

func test_health_bars_show_only_for_the_hurt_and_the_badly_wounded() -> void:
	var b := _battle([["warrior", TroopMember.Role.WARRIOR, Vector3(0, 0, 0)]], [["grunt", Vector3(14, 0, 0)]])
	await _frames(2)
	var w: CombatUnit = _unit(b, "warrior")[0]
	w.apply_root(99.0)
	w.take_damage(w.max_hp * 0.2, null)
	await _frames(2)
	assert_true(w._hp_root.visible, "just hit: the bar shows")
	b.clock += CombatUnit.BAR_LINGER + 0.5
	await _frames(2)
	assert_true(not w._hp_root.visible, "lightly hurt, a while ago: the bar fades away")
	w.take_damage(w.max_hp * 0.5, null)
	b.clock += CombatUnit.BAR_LINGER + 0.5
	await _frames(2)
	assert_true(w._hp_root.visible, "below half: the bar stays")
	b.queue_free()

func test_fighters_leap_back_from_the_berserkers_swing_but_shields_brace() -> void:
	var b := _battle([["warrior", TroopMember.Role.WARRIOR, Vector3(2.4, 0, 0)], ["shield", TroopMember.Role.SHIELD, Vector3(-2.4, 0, 0)]], [], Vector3(0, 0, 0))
	await _frames(2)
	var bz: Berserker = _unit(b, "berserker")[0]
	var w: CombatUnit = _unit(b, "warrior")[0]
	var sh: CombatUnit = _unit(b, "shield")[0]
	w.charged = true   # no boar-snout stagger here: it would break the windup
	bz.start_windup()
	var t_end := b.clock + BattleTuning.berserker_windup - 0.05
	while b.clock < t_end:
		await tree.physics_frame
	assert_true(w.pos2().distance_to(bz.pos2()) > BattleTuning.berserker_radius, "the warrior leapt clear (%.2f m)" % w.pos2().distance_to(bz.pos2()))
	assert_true(sh.pos2().distance_to(bz.pos2()) < BattleTuning.berserker_radius, "the shield braced and stood")
	b.queue_free()
