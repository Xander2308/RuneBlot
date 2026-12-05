extends SceneTree
## Dev only: the troop walking into the east village (houses must not hide it).
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	root.add_child(s)
	await physics_frame
	s.troop.leader.global_position = Vector3(42, 0, -14)
	for f in 3:
		await physics_frame
	s.cam.snap()
	s.troop.leader.set_script_input(Vector2(0.15, -1.0).normalized())
	for f in 60:
		await physics_frame
	for f in 8:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/goal_walk.png")
	print("saved goal_walk")
	quit()
