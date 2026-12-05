extends TestBase
## Graybox 3 · step 3: the big fight in the arena – two waves, the second with the berserker
## through the gate; the palisade gate to the east only opens after the victory.

func _scene() -> Node3D:
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	tree.root.add_child(s)
	await _frames(3)
	return s

func _frames(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _wait_until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.physics_frame
	return cond.call()

func _arrive(s: Node3D) -> void:
	s.troop.leader.global_position = Vector3(-3, 0, 12)   # coming down the path into the arena
	await _frames(3)
	if s.battle != null:
		await _wait_until(func(): return s.battle.started, 400)

func _wipe(s: Node3D, team: CombatUnit.Team) -> void:
	for u in s.battle.living(team):
		u.take_damage(99999.0, null)

func test_gate_is_shut_until_the_big_fight_is_won() -> void:
	var s := await _scene()
	assert_false(s.world.gate_open, "the palisade gate starts closed")
	var c: Vector3 = (IslandLayout.GATE[0] + IslandLayout.GATE[1]) / 2.0
	var y: float = s.layout.height(c.x, c.z) + 1.0
	var q := PhysicsRayQueryParameters3D.create(Vector3(c.x - 3, y, c.z), Vector3(c.x + 3, y, c.z), 1)
	assert_false(s.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "the shut gate blocks the way east")
	s.queue_free()

func test_entering_the_arena_starts_the_big_fight() -> void:
	var s := await _scene()
	await _arrive(s)
	assert_true(s.battle != null, "the big fight starts at the arena")
	var w0: Dictionary = IslandLayout.BIG_WAVES[0]
	assert_eq(s.battle.living(CombatUnit.Team.ENEMY).size(), (w0.enemies as Array).size(), "first wave stands in the arena")
	for e in s.battle.living(CombatUnit.Team.ENEMY):
		var p: Vector3 = e.global_position
		assert_true(s.stands_with(IslandLayout.BIG_FIGHT, Vector3(p.x, 0, p.z), true), "wave 1 enemy inside the arena %s" % p)
	assert_true(await _wait_until(func(): return s.world.dusk > 0.9, 480), "dusk for the big fight")
	s.queue_free()

func test_second_wave_with_the_berserker_comes_through_the_gate() -> void:
	var s := await _scene()
	await _arrive(s)
	_wipe(s, CombatUnit.Team.ENEMY)
	var w1: Dictionary = IslandLayout.BIG_WAVES[1]
	var n: int = (w1.enemies as Array).size() + 1
	assert_true(await _wait_until(func(): return s.battle.living(CombatUnit.Team.ENEMY).size() == n, 120), "wave 2 arrives")
	assert_false(s.battle.is_over, "the fight goes on after wave 1")
	assert_true(s.battle.berserker != null and s.battle.berserker.alive, "the berserker leads wave 2")
	var g: Vector3 = (IslandLayout.GATE[0] + IslandLayout.GATE[1]) / 2.0
	for e in s.battle.living(CombatUnit.Team.ENEMY):
		var p: Vector3 = e.global_position
		assert_true(Vector2(p.x, p.z).distance_to(Vector2(g.x, g.z)) < 7.0, "wave 2 starts at the gate %s" % p)
		assert_true(s.stands_with(IslandLayout.BIG_FIGHT, Vector3(p.x, 0, p.z), true), "wave 2 can reach the arena %s" % p)
	s.queue_free()

func test_victory_opens_the_gate_and_drops_rich_loot() -> void:
	var s := await _scene()
	await _arrive(s)
	_wipe(s, CombatUnit.Team.ENEMY)
	await _frames(4)
	_wipe(s, CombatUnit.Team.ENEMY)
	assert_true(await _wait_until(func(): return s.battle == null, 900), "the big fight ends")
	assert_true(s.world.gate_open, "victory opens the gate")
	assert_true(s.loot_drop != null, "the big fight leaves loot")
	var lp: Vector3 = s.loot_drop.global_position
	s.troop.leader.global_position = Vector3(lp.x, 0, lp.z)
	assert_true(await _wait_until(func(): return s.loot_drop == null, 60), "picked up")
	assert_eq(s.loot.size(), 2, "the big fight gives two bag pieces")
	await _frames(70)   # the gate swings open, its collider is gone
	var c: Vector3 = (IslandLayout.GATE[0] + IslandLayout.GATE[1]) / 2.0
	var y: float = s.layout.height(c.x, c.z) + 1.0
	var q := PhysicsRayQueryParameters3D.create(Vector3(c.x - 3, y, c.z), Vector3(c.x + 3, y, c.z), 1)
	assert_true(s.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "the way east is free")
	s.troop.leader.global_position = Vector3(-3, 0, 12)
	await _frames(3)
	assert_true(s.battle == null, "the big fight happens once")
	s.queue_free()

func test_defeat_restarts_the_big_fight_from_wave_one() -> void:
	var s := await _scene()
	await _arrive(s)
	_wipe(s, CombatUnit.Team.ENEMY)
	await _frames(4)
	_wipe(s, CombatUnit.Team.TROOP)
	var w0: Dictionary = IslandLayout.BIG_WAVES[0]
	assert_true(await _wait_until(func(): return s.battle != null and not s.battle.is_over and s.battle.living(CombatUnit.Team.TROOP).size() == 8, 900), "the troop gets up")
	assert_eq(s.battle.living(CombatUnit.Team.ENEMY).size(), (w0.enemies as Array).size(), "back to wave 1")
	assert_false(s.world.gate_open, "the gate stays shut")
	s.queue_free()

func test_wave_one_waits_visibly_at_the_fires_before_the_fight() -> void:
	var s := await _scene()
	await _frames(3)
	var w0: Dictionary = IslandLayout.BIG_WAVES[0]
	assert_eq(s.arena_waiting.size(), (w0.enemies as Array).size(), "wave 1 already stands in the arena")
	var spots: Array = []
	for w in s.arena_waiting:
		var p: Vector3 = w.global_position
		spots.append(Vector2(p.x, p.z))
		assert_true(Vector2(p.x, p.z).distance_to(Vector2(IslandLayout.BIG_FIGHT.x, IslandLayout.BIG_FIGHT.z)) < 12.0, "waiting inside the arena %s" % p)
	await _arrive(s)
	assert_true(s.arena_waiting.is_empty(), "the waiting figures become the fighters")
	for e in s.battle.living(CombatUnit.Team.ENEMY):
		var best := INF
		for q in spots:
			best = minf(best, e.pos2().distance_to(q))
		assert_true(best < 3.0, "a fighter starts where a waiting raider stood (%.1f m)" % best)
	s.queue_free()
