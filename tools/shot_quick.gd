extends SceneTree
## Dev only: one battle screenshot after a short fight. Args after --: name [cam_x cam_y cam_z look_x look_y look_z]
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var name := a[0] if a.size() > 0 else "quick"
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var b: Battle = load("res://prototypes/graybox_02_odin/battle.tscn").instantiate()
	root.add_child(b)
	for i in 120 * 3:
		await physics_frame
	if a.size() >= 7:
		var cam := root.get_viewport().get_camera_3d()
		b.cam_rig.set_process(false)
		cam.global_position = Vector3(float(a[1]), float(a[2]), float(a[3]))
		cam.look_at(Vector3(float(a[4]), float(a[5]), float(a[6])))
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)
	print("saved ", name)
	quit()
