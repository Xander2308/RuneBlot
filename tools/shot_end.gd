extends SceneTree
## Dev only: the summary board at the goal.
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	root.add_child(s)
	await physics_frame
	for a in ["Waldrand", "Weide", "Tor"]:
		s._seen[a] = true
	s.loot.append_array(["Knochen", "Münze", "Runentafel"])
	s.run_gunst = 74
	s._play_time = 412
	s.world.open_gate()
	s.troop.leader.global_position = IslandLayout.GOAL
	for f in 30:
		await physics_frame
	s.cam.snap()
	for f in 6:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/end.png")
	print("saved end")
	quit()
