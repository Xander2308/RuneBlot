extends SceneTree
## Dev only: the troop walking (locomotion check): a few frames while the leader runs east.
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	root.add_child(s)
	await physics_frame
	s.cam.zoom = 0.0
	s.cam.snap()
	s.troop.leader.set_script_input(Vector2(0.3, 1.0).normalized())
	for f in 70:
		await physics_frame
	for k in 3:
		for f in 6:
			await process_frame
		root.get_texture().get_image().save_png("res://build/shots/walk_%d.png" % k)
		print("saved walk ", k)
	quit()
