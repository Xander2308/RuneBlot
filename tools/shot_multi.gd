extends SceneTree
## Dev only: several island screenshots in one run. Args after --: groups of "name zoom x z"
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	root.add_child(s)
	await physics_frame
	var mark := Node3D.new()
	s.add_child(mark)
	var i := 0
	while i + 3 < a.size():
		mark.global_position = Vector3(float(a[i + 2]), 0, float(a[i + 3]))
		s.cam.target = mark
		s.cam.zoom = float(a[i + 1])
		s.cam.snap()
		for f in 25:
			await process_frame
		root.get_texture().get_image().save_png("res://build/shots/%s.png" % a[i])
		print("saved ", a[i])
		i += 4
	quit()
