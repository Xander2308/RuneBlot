extends SceneTree
## Dev only: screenshot of any scene after a moment. Args after --: scene_path name [seconds]
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	root.add_child(load(a[0]).instantiate())
	var frames := int(float(a[2]) * 60.0) if a.size() > 2 else 60
	for i in frames:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % a[1])
	print("saved")
	quit()
