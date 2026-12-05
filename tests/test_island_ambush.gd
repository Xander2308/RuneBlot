extends TestBase
## Graybox 3 · step 2: ambushes are real fights on the island, with dusk, loot and Gunst that carries on.

func _scene() -> Node3D:
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	tree.root.add_child(s)
	await _frames(3)
	return s

func _frames(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _enter(s: Node3D, k: int) -> void:
	var p: Vector3 = IslandLayout.AMBUSHES[k][1]
	s.troop.leader.global_position = p
	await _frames(3)

func _wipe(s: Node3D, team: CombatUnit.Team) -> void:
	for u in s.battle.living(team):
		u.take_damage(99999.0, null)

func _wait_until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.physics_frame
	return cond.call()

func test_walking_into_an_ambush_starts_a_fight_at_dusk() -> void:
	var s := await _scene()
	assert_true(s.battle == null, "no fight on the way")
	assert_true(s.world.dusk < 0.05, "daylight while walking")
	await _enter(s, 0)
	assert_true(s.battle != null, "the ambush starts a fight")
	assert_false(s.world.markers[IslandLayout.AMBUSHES[0][0]][1].visible, "the sprung ambush loses its marker")
	var roster: Array = IslandLayout.AMBUSHES[0][3]
	assert_eq(s.battle.living(CombatUnit.Team.ENEMY).size(), roster.size(), "the ambush's enemies come out")
	assert_eq(s.battle.living(CombatUnit.Team.TROOP).size(), 8, "the whole troop fights")
	var a: Vector3 = IslandLayout.AMBUSHES[0][1]
	var ha: float = s.layout.walk_height(a.x, a.z)
	for e in s.battle.living(CombatUnit.Team.ENEMY):
		var p: Vector3 = e.global_position
		assert_true(s.layout.walkable(p.x, p.z), "enemy stands on walkable ground %s" % p)
		assert_true(absf(s.layout.walk_height(p.x, p.z) - ha) < 1.6, "enemy on the same terrace %s" % p)
		assert_true(absf(e.vis_pos().y - s.layout.walk_height(p.x, p.z)) < 0.05, "figure stands on the terrain")
	for t in s.battle.living(CombatUnit.Team.TROOP):
		var p: Vector3 = t.global_position
		assert_true(Vector2(p.x, p.z).distance_to(Vector2(a.x, a.z)) < 7.0, "troop fights together at the ambush %s" % p)
		assert_true(absf(s.layout.walk_height(p.x, p.z) - ha) < 1.6, "troop member on the same terrace %s" % p)
	assert_true(await _wait_until(func(): return s.world.dusk > 0.9, 480), "evening light once the fight begins")
	s.queue_free()

func test_victory_drops_loot_and_gunst_carries_on() -> void:
	var s := await _scene()
	await _enter(s, 0)
	s.battle.gunst.add(20.0)
	var g: float = s.battle.gunst.value
	_wipe(s, CombatUnit.Team.ENEMY)
	assert_true(await _wait_until(func(): return s.battle == null, 900), "the fight ends after a victory")
	assert_true(s.run_gunst >= g, "Gunst is kept for the next fight (%.1f ≥ %.1f)" % [s.run_gunst, g])
	assert_true(s.loot_drop != null, "a loot bundle lies on the battlefield")
	for m in s.troop.members():
		var mp: Vector3 = m.global_position
		assert_true(s.layout.walkable(mp.x, mp.z), "after the fight every warrior stands on walkable ground %s" % mp)
	assert_true(await _wait_until(func(): return s.world.dusk < 0.1, 480), "daylight returns")
	var lp: Vector3 = s.loot_drop.global_position
	s.troop.leader.global_position = Vector3(lp.x, 0, lp.z)
	assert_true(await _wait_until(func(): return s.loot_drop == null, 60), "walking over the bundle picks it up")
	assert_eq(s.loot.size(), 1, "one bag piece looted")
	assert_true(s.loot[0] in IslandLayout.LOOT, "a known bag piece: %s" % s.loot[0])
	s.queue_free()

func test_each_ambush_happens_only_once() -> void:
	var s := await _scene()
	await _enter(s, 0)
	_wipe(s, CombatUnit.Team.ENEMY)
	await _wait_until(func(): return s.battle == null, 900)
	s.troop.leader.global_position = Vector3(-40, 0, 4)
	await _frames(3)
	await _enter(s, 0)
	assert_true(s.battle == null, "the cleared ambush stays quiet")
	s.queue_free()

func test_next_fight_starts_with_the_carried_gunst() -> void:
	var s := await _scene()
	await _enter(s, 0)
	s.battle.gunst.add(30.0)
	_wipe(s, CombatUnit.Team.ENEMY)
	await _wait_until(func(): return s.battle == null, 900)
	var g: float = s.run_gunst
	await _enter(s, 2)
	assert_true(s.battle != null, "second ambush fights")
	assert_true(absf(s.battle.gunst.value - g) < 0.01, "it starts with the Gunst earned before")
	s.queue_free()

func test_defeat_restarts_the_same_ambush() -> void:
	var s := await _scene()
	await _enter(s, 0)
	var n: int = s.battle.living(CombatUnit.Team.ENEMY).size()
	_wipe(s, CombatUnit.Team.TROOP)
	assert_true(await _wait_until(func(): return s.battle != null and s.battle.living(CombatUnit.Team.TROOP).size() == 8 and not s.battle.is_over, 900), "the troop gets up and the ambush starts again")
	assert_eq(s.battle.living(CombatUnit.Team.ENEMY).size(), n, "all enemies are back")
	s.queue_free()

func test_every_ambush_finds_room_for_its_enemies() -> void:
	var s := await _scene()
	for k in IslandLayout.AMBUSHES.size():
		var a: Array = IslandLayout.AMBUSHES[k]
		var at := Vector3(a[1].x, 0, a[1].z)
		var n: int = (a[3] as Array).size() + (1 if a[4] else 0)
		var spots: Array[Vector3] = s.ambush_spots(at, n)
		assert_eq(spots.size(), n, "%s: a spot per enemy" % a[0])
		for p in spots:
			assert_true(s.stands_with(at, p, true), "%s: %s reachable on the same terrace" % [a[0], p])
			assert_true(p.distance_to(at) > 4.0, "%s: enemies break out at a distance, not on top of the troop %s" % [a[0], p])
	s.queue_free()

func _min_gap(units: Array) -> float:
	var best := INF
	for i in units.size():
		for j in range(i + 1, units.size()):
			best = minf(best, (units[i] as CombatUnit).pos2().distance_to((units[j] as CombatUnit).pos2()))
	return best

func test_fighters_keep_room_between_them() -> void:
	var s := await _scene()
	await _enter(s, 0)
	assert_true(_min_gap(s.battle.living(CombatUnit.Team.TROOP)) >= 1.5, "troop lines up with room (%.2f m)" % _min_gap(s.battle.living(CombatUnit.Team.TROOP)))
	assert_true(_min_gap(s.battle.living(CombatUnit.Team.ENEMY)) >= 2.0, "enemies break out spread (%.2f m)" % _min_gap(s.battle.living(CombatUnit.Team.ENEMY)))
	await _wait_until(func(): return s.battle.started, 400)
	await _frames(360)   # three seconds of melee
	var gaps: Array[float] = []
	for team in [CombatUnit.Team.TROOP, CombatUnit.Team.ENEMY]:
		var us: Array = s.battle.living(team)
		for u in us:
			var near := INF
			for v in us:
				if v != u:
					near = minf(near, (u as CombatUnit).pos2().distance_to((v as CombatUnit).pos2()))
			if near < INF:
				gaps.append(near)
	gaps.sort()
	var median: float = gaps[gaps.size() / 2] if not gaps.is_empty() else 99.0
	assert_true(median >= 1.3, "in the melee fighters do not clump (median gap %.2f m)" % median)
	s.queue_free()
