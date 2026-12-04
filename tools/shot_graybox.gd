extends SceneTree
## Dev only: renders screenshots of Graybox 1 (each mode + panel) to build/shots/.
## Run via tools/shot_graybox.sh

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var scene: Node = load("res://prototypes/graybox_01_movement/graybox.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var troop: Troop = scene.troop
	var shots := [["mode_1", Troop.Mode.FORMATION, false], ["mode_2", Troop.Mode.NET, false], ["mode_3", Troop.Mode.SWARM, false], ["panel", Troop.Mode.NET, true]]
	var dirs := [Vector2(1, 0), Vector2(1, -0.3), Vector2(1, 0.3), Vector2(1, 0)]
	for i in shots.size():
		troop.mode = shots[i][1]
		if shots[i][2]:
			var ev := InputEventAction.new()
			ev.action = "toggle_panel"
			ev.pressed = true
			Input.parse_input_event(ev)
		for f in 120 * 2:
			troop.leader.set_script_input(dirs[i])
			await physics_frame
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/shots/%s.png" % shots[i][0])
		print("saved ", shots[i][0], " leader at ", troop.leader.global_position)
	# focus check: drag a slider, then movement input must still move the leader
	var s: HSlider = scene.panel.slider_for("spacing")
	s.value = 1.6
	var before := troop.leader.global_position
	troop.leader._use_script = false
	Input.action_press("move_right")
	for f in 60:
		await physics_frame
	Input.action_release("move_right")
	print("focus check: leader moved ", before.distance_to(troop.leader.global_position), " m")
	quit()
