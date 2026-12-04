extends SceneTree
## Dev only: the bowl alone – rest pose and after a throw (seed arg).
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var bowl := Bowl.new()
	root.add_child(bowl)
	bowl.rest_pose()
	for i in 4:
		await process_frame
	bowl.viewport.get_texture().get_image().save_png("res://build/shots/bowl_rest.png")
	var a := OS.get_cmdline_user_args()
	bowl.throw(int(a[0]) if a.size() > 0 else 3)
	var t := 0
	while bowl.is_rolling() and t < 900:
		await physics_frame
		t += 1
	var r := bowl.readings()
	bowl.show_combo(r, BagRules.combo(r))
	for i in 40:
		await process_frame
	bowl.viewport.get_texture().get_image().save_png("res://build/shots/bowl_thrown.png")
	print("readings ", r)
	quit()
