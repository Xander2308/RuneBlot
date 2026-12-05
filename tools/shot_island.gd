extends SceneTree
## Dev only: island screenshot. Args after --: name zoom [x z] (moves the troop there first)
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	root.add_child(s)
	await physics_frame
	if a.size() >= 4:   # look at a spot instead of the troop
		var mark := Node3D.new()
		s.add_child(mark)
		mark.global_position = Vector3(float(a[2]), 0, float(a[3]))
		s.cam.target = mark
	s.cam.zoom = float(a[1]) if a.size() > 1 else 1.0
	s.cam.snap()
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % a[0])
	print("saved")
	quit()
