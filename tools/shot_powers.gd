extends SceneTree
## Dev only: Odin's three powers on the island at dusk.
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	Engine.max_physics_steps_per_frame = 24
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	root.add_child(s)
	for f in 3:
		await physics_frame
	s.troop.leader.global_position = Vector3(-3, 0, 12)
	for f in 3:
		await physics_frame
	s.world.set_dusk(true, true)
	for f in 300:
		await physics_frame
	s.cam.snap()
	var b: Battle = s.battle
	var foes := b.living(CombatUnit.Team.ENEMY)
	var mine := b.living(CombatUnit.Team.TROOP)
	b.show_power_fx(OdinMode.ROOTS, foes[0].global_position)
	b.show_power_fx(OdinMode.VALKYRIE, mine[mine.size() - 1].global_position)
	b.show_power_fx(OdinMode.BLITZ, foes[foes.size() - 1].global_position)
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("res://build/shots/powers.png")
	print("saved powers")
	quit()
