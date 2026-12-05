extends TestBase
## The rigged models look along their own +Z; the graybox bodies move along their −Z.
## The model must face where the body walks (else everyone runs backwards).

func test_combat_unit_model_faces_its_walk_direction() -> void:
	var b := Battle.new()
	b.with_ui = true
	b.standalone = false
	b.troop_spec = []
	b.enemy_spec = []
	b.berserker_at = null
	tree.root.add_child(b)
	var u := CombatUnit.new()
	u.setup(CombatUnit.Team.TROOP, "warrior", TroopMember.Role.WARRIOR, b)
	b.add_child(u)
	u.rotation.y = atan2(-1.0, 0.0)   # how CombatUnit turns to walk toward +x
	var front := u.model.global_basis.z.normalized()
	assert_true(front.dot(Vector3.RIGHT) > 0.9, "model front points where the unit walks (%s)" % front)
	b.queue_free()

func test_island_troop_model_faces_its_walk_direction() -> void:
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	tree.root.add_child(s)
	await tree.physics_frame
	for m in s.troop.members():
		var model: Node3D = s.skin._models[s.troop.members().find(m)]
		var walk: Vector3 = -(m.global_basis.z as Vector3).normalized()   # TroopMember turns its −Z into the velocity
		assert_true(model.global_basis.z.normalized().dot(walk) > 0.9, "troop model faces its walk direction")
	s.queue_free()
	await tree.process_frame
