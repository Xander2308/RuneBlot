extends SceneTree
## Dev only: mechanics in a real island fight – shield wall, fire-arrow warning and fire, berserker rage.
func _initialize() -> void:
	_go.call_deferred()

func _shot(name: String) -> void:
	await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)
	print("saved ", name)

func _go() -> void:
	Engine.max_physics_steps_per_frame = 16
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	root.add_child(s)
	await physics_frame
	s.troop.leader.global_position = IslandLayout.AMBUSHES[3][1]
	for f in 3:
		await physics_frame
	s.world.set_dusk(true, true)
	for f in 200:
		await physics_frame
	s.cam.snap()
	var b: Battle = s.battle
	b._next_fire = b.clock + 0.05
	for f in 40:
		await physics_frame
	await _shot("mech_warn")
	for f in 60:
		await physics_frame
	await _shot("mech_burn")
	quit()
