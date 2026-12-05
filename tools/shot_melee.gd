extends SceneTree
## Dev only: the big fight in full swing at dusk (benchmark check).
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
	for f in 600:
		await physics_frame
	s.cam.snap()
	for f in 4:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/melee.png")
	print("saved melee")
	quit()
