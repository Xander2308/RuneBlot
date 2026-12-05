extends TestBase
## Playtest 05.12. (Alex): see the leader, fences need gates and must block elsewhere,
## a smooth start of a fight, calmer and heavier walking.

func _scene() -> Node3D:
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	tree.root.add_child(s)
	await _frames(3)
	return s

func _frames(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _ray_blocked(s: Node3D, a: Vector3, b: Vector3) -> bool:
	var y: float = maxf(s.layout.height(a.x, a.z), s.layout.height(b.x, b.z)) + 0.7
	var q := PhysicsRayQueryParameters3D.create(Vector3(a.x, y, a.z), Vector3(b.x, y, b.z), 1)
	return not s.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func test_the_leader_is_shown_on_the_ground_with_a_gold_ring() -> void:
	var s := await _scene()
	var lead: Node3D = s.troop.leader
	assert_true(s.skin.leader_model != null, "the leader wears a model too")
	assert_true(s.skin.leader_ring != null and s.skin.leader_ring.visible, "a gold ring marks the leader")
	await _frames(2)
	var p := lead.global_position
	var y: float = s.layout.walk_height(p.x, p.z)
	assert_true(absf(s.skin.leader_ring.global_position.y - y) < 0.2, "the ring lies on the terrain, not under it")
	assert_true(absf(s.skin.leader_model.global_position.y - y) < 0.2, "the leader stands on the terrain")
	s.queue_free()

func test_fences_block_except_at_their_gates() -> void:
	var s := await _scene()
	# north pasture: straight through the fence between two corners, far from any path
	assert_true(_ray_blocked(s, Vector3(-7, 0, -66.5), Vector3(-7, 0, -60)), "the pasture fence blocks")
	assert_true(_ray_blocked(s, Vector3(43, 0, 27), Vector3(50, 0, 27)), "the south-east fence blocks")
	# the path into the north pasture passes a gate
	assert_false(_ray_blocked(s, Vector3(-14, 0, -46), Vector3(-6, 0, -52)), "a gate where the path enters the pasture")
	s.queue_free()

func test_navigation_still_reaches_the_pasture_ambush() -> void:
	var s := await _scene()
	var map: RID = s.get_world_3d().navigation_map
	for i in 240:
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, IslandLayout.SPAWN) != Vector3.ZERO:
			break
	for k in [1, 4]:   # Weide and Südweiden lie inside the fenced pastures
		var to: Vector3 = IslandLayout.AMBUSHES[k][1]
		var path := NavigationServer3D.map_get_path(map, IslandLayout.SPAWN, to, true)
		assert_true(path.size() > 1, "a way to %s" % IslandLayout.AMBUSHES[k][0])
		if path.size() > 1:
			var end := path[path.size() - 1]
			assert_true(Vector2(end.x, end.z).distance_to(Vector2(to.x, to.z)) < 2.0, "through the gate to %s (%s)" % [IslandLayout.AMBUSHES[k][0], end])
	s.queue_free()

func test_walking_is_calmer_and_heavier_on_the_island() -> void:
	await _frames(2)   # an island from an earlier test may still be leaving
	var before := Tuning.leader_max_speed
	var s := await _scene()
	assert_true(Tuning.leader_max_speed <= 4.8, "slower leader (%.2f m/s)" % Tuning.leader_max_speed)
	assert_true(Tuning.leader_accel <= 15.0, "builds up speed slowly (%.1f)" % Tuning.leader_accel)
	assert_true(TroopMember.accel <= 25.0, "followers carry inertia too (%.1f)" % TroopMember.accel)
	s.queue_free()
	await _frames(2)
	assert_near(Tuning.leader_max_speed, before, 0.001, "Graybox 1 keeps its own tuning after the island")

func test_a_fight_starts_from_where_everyone_stands() -> void:
	var s := await _scene()
	var a: Vector3 = IslandLayout.AMBUSHES[0][1]
	s.troop.leader.global_position = a
	var k := 0
	for m in s.troop.members():   # the troop walks with its leader
		var ang := TAU * k / 7.0
		m.global_position = Vector3(a.x + cos(ang) * 1.8, 0, a.z + sin(ang) * 1.8)
		k += 1
	await _frames(2)
	assert_true(s.battle != null, "the ambush is sprung")
	var ms: Array = s.troop.members()   # frozen while the fight runs
	var troop_units: Array = []
	for u in s.battle.living(CombatUnit.Team.TROOP):
		if u.kind != "leader":
			troop_units.append(u)
	assert_eq(troop_units.size(), ms.size(), "every warrior fights")
	var jumps := 0
	for i in ms.size():
		var mp: Vector3 = ms[i].global_position
		if (troop_units[i] as CombatUnit).pos2().distance_to(Vector2(mp.x, mp.z)) > 0.3:
			jumps += 1
	assert_eq(jumps, 0, "no warrior pops to a new spot when the fight begins")
	assert_true(s.battle.formation_left() > 0.0, "they walk to their fighting places first")
	for i in 400:   # just before the start everyone stands in place
		if s.battle.formation_left() < 0.05:
			break
		await tree.physics_frame
	var still := 0
	for u in troop_units:
		still += 1 if (u as CombatUnit).form_to != Vector3.INF else 0
	assert_eq(still, 0, "everyone reached a fighting place in time")
	await _frames(30)
	assert_true(s.battle.started, "then the fight begins")
	s.queue_free()

func test_no_tall_tree_hides_the_path_from_the_camera() -> void:
	var s := await _scene()
	var w: IslandWorld = s.world
	assert_true(w.blocks_view(Vector2(-20, 36 + 3)), "3 m south of the forest path a tree stands in the camera's way")
	assert_false(w.blocks_view(Vector2(-20, 36 - 6)), "north of a path is fine")
	s.queue_free()

func test_the_troop_forms_a_battle_line_toward_the_enemy() -> void:
	var s := await _scene()
	var a: Vector3 = IslandLayout.AMBUSHES[0][1]
	s.troop.leader.global_position = a
	await _frames(2)
	var b: Battle = s.battle
	var foe := Vector2.ZERO
	for e in b.living(CombatUnit.Team.ENEMY):
		foe += e.pos2()
	foe /= b.living(CombatUnit.Team.ENEMY).size()
	var lead := Vector2(a.x, a.z)
	var dir := (foe - lead).normalized()
	var front := 0.0
	var back := 0.0
	var nf := 0
	var nb := 0
	for i in b.troop_spec.size():
		var spec: Array = b.troop_spec[i]
		var p := Vector2(spec[2].x, spec[2].z)
		var depth := (p - lead).dot(dir)   # how far toward the enemy
		if spec[1] in [TroopMember.Role.SHIELD, TroopMember.Role.WARRIOR]:
			front += depth
			nf += 1
		elif spec[1] in [TroopMember.Role.ARCHER, TroopMember.Role.MAGE]:
			back += depth
			nb += 1
	assert_true(front / nf > back / nb + 1.5, "shields and warriors stand in front of archers and the völva (front %.1f, back %.1f)" % [front / nf, back / nb])
	assert_true(front / nf > 0.5, "the front line faces the enemy")
	s.queue_free()

func test_an_ambush_opens_with_a_short_reveal() -> void:
	var s := await _scene()
	s.troop.leader.global_position = IslandLayout.AMBUSHES[0][1]
	await _frames(2)
	assert_true(Engine.time_scale < 0.6, "a moment of slow motion as the ambush springs (%.2f)" % Engine.time_scale)
	assert_true(s.reveal_banner != null and s.reveal_banner.visible, "a carved banner names the ambush")
	for i in 300:
		await tree.process_frame
	assert_near(Engine.time_scale, 1.0, 0.001, "then time runs normally again")
	s.queue_free()
	await tree.process_frame
	Engine.time_scale = 1.0

func test_fight_camera_widens_when_the_fight_spreads() -> void:
	var s := await _scene()
	s.troop.leader.global_position = IslandLayout.AMBUSHES[0][1]
	await _frames(3)
	var near_zoom: float = s.fight_zoom(5.0)
	var far_zoom: float = s.fight_zoom(18.0)
	assert_true(far_zoom > near_zoom + 0.05, "a spread-out fight is framed wider (%.2f vs %.2f)" % [far_zoom, near_zoom])
	assert_true(near_zoom <= 0.02, "a tight melee stays in the close-up")
	s.queue_free()

func test_ambushes_are_not_marked_but_ravens_lure_to_the_detours() -> void:
	var s := await _scene()
	for a in IslandLayout.AMBUSHES:
		assert_false(s.world.markers[a[0]][0].visible, "no debug ring gives %s away" % a[0])
	var detours := 0
	for a in IslandLayout.AMBUSHES:
		if a[2]:
			detours += 1
			assert_true(s.world.ravens.has(a[0]), "a raven sits at the detour %s" % a[0])
	assert_true(detours == 3, "three detours")
	assert_true(s.world.goal_beacon != null, "the goal is a beacon you can see from afar")
	s.troop.leader.global_position = IslandLayout.AMBUSHES[1][1]
	for i in 400:   # tweens run on (slow-motion) process time
		await tree.process_frame
	var r = s.world.ravens.get(IslandLayout.AMBUSHES[1][0])
	assert_true(not is_instance_valid(r) or (r as Node3D).global_position.y > s.layout.walk_height(IslandLayout.AMBUSHES[1][1].x, IslandLayout.AMBUSHES[1][1].z) + 3.0, "the raven takes off when the ambush springs")
	s.queue_free()

func test_signposts_stand_at_the_forks_off_the_path() -> void:
	var s := await _scene()
	assert_eq(s.world.signposts.size(), IslandWorld.SIGNS.size(), "a signpost at every fork")
	for p in s.world.signposts:
		var q: Vector3 = p.global_position
		assert_true(s.layout.walkable(q.x, q.z), "signpost on solid ground %s" % q)
		assert_true(s.layout.path_distance(q.x, q.z) > 1.0, "beside the path, not on it %s" % q)
	s.queue_free()

func test_reaching_the_goal_shows_a_summary() -> void:
	var s := await _scene()
	s._seen["Waldrand"] = true
	s.loot.append("Knochen")
	var g: Vector3 = IslandLayout.GOAL
	s.troop.leader.global_position = g
	await _frames(3)
	assert_true(s.end_panel != null and s.end_panel.visible, "a summary board at the goal")
	var text: String = s.end_panel.get_node("Body").text
	assert_true("1 / 5" in text, "it counts the ambushes (%s)" % text)
	assert_true("Knochen" in text, "it lists the loot")
	s.queue_free()

func test_a_house_between_camera_and_troop_fades_as_a_whole() -> void:
	var s := await _scene()
	var w: IslandWorld = s.world
	assert_true(w.houses.size() >= 8, "every house is its own piece (%d)" % w.houses.size())
	var h: MeshInstance3D = w.houses[0]
	var c: Vector3 = h.get_meta("centre")
	var cam := c + Vector3(0, 8, 9)
	var focus := c - Vector3(0, 0, 6)   # looking through the house
	for i in 60:
		w.update_house_fade(cam, focus, 1.0 / 60.0)
	assert_true(float(h.material_override.get_shader_parameter("fade_all")) > 0.6, "the house in the way dissolves")
	for i in 120:
		w.update_house_fade(c + Vector3(40, 8, 40), c + Vector3(40, 0, 30), 1.0 / 60.0)
	assert_true(float(h.material_override.get_shader_parameter("fade_all")) < 0.1, "out of the way it comes back")
	s.queue_free()

func test_a_follower_left_out_of_sight_soon_walks_back() -> void:
	# bot 05.12.: the völva stood at the top of the west stair while the troop was far below
	var s: Node3D = await _scene()
	await _frames(200)   # the navigation map is ready
	var lp := Vector3(-30.3, 0, 34.1)
	s.troop.leader.global_position = lp
	var lost: Node3D = null
	for m in s.troop.members():
		if lost == null:
			lost = m
			m.global_position = Vector3(-40.7, 0, 11.1)
		else:
			m.global_position = lp + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
	var start := lost.global_position
	await tree.create_timer(3.5, true, true).timeout   # game seconds, whatever the test frame rate
	assert_true(lost.global_position.distance_to(start) > 1.5, "it is on its way within 3.5 s (moved %.1f m)" % lost.global_position.distance_to(start))
	s.queue_free()
	await _frames(2)
