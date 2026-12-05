extends SceneTree
## Dev only: the first seconds of an ambush – reveal, form-up, first clash. Args: ambush_index
func _initialize() -> void:
	_go.call_deferred()

func _shot(name: String) -> void:
	await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)
	print("saved ", name)

func _go() -> void:
	var k := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 0
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	root.add_child(s)
	await physics_frame
	var a: Vector3 = IslandLayout.AMBUSHES[k][1]
	var off := Vector3(-3, 0, 0)
	s.troop.leader.global_position = a + off * 2.0
	var i := 0
	for m in s.troop.members():   # walking along behind the leader
		m.global_position = a + off * 2.0 + Vector3(-1.5 - (i / 2) * 1.6, 0, (i % 2) * 1.6 - 0.8)
		i += 1
	s.cam.snap()
	for f in 8:
		await physics_frame
	s.troop.leader.global_position = a + off * 1.2
	for f in 4:
		await physics_frame
	await _shot("start_a_reveal")
	for f in 40:
		await physics_frame
	await _shot("start_b_formup")
	for f in 160:
		await physics_frame
	await _shot("start_c_clash")
	quit()
