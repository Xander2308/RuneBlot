extends SceneTree
## Dev only: Odin moment – full frame with HUD + the bowl's own render after the throw.
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var b: Battle = load("res://prototypes/graybox_02_odin/battle.tscn").instantiate()
	root.add_child(b)
	for i in 120 * 3:
		await physics_frame
	b.hud.visible = true
	b.gunst.value = 80
	root.get_texture().get_image().save_png("res://build/shots/hud_fight.png")
	b.odin.try_enter()
	b.odin._left = 999.0   # software rendering is slow; keep the window open for the shot
	for i in 90:
		await process_frame
	b.odin._left = 5.0
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("res://build/shots/odin_choose.png")
	print("state ", b.odin.state, " bowl vis ", b.bowl.visible, " rect ", b.bowl.get_global_rect())
	b.bowl.viewport.get_texture().get_image().save_png("res://build/shots/bowl_rest.png")
	if OS.get_cmdline_user_args().has("rest"):
		quit()
		return
	b.odin.choose_power(OdinMode.BLITZ)
	var t := 0
	while b.odin.state == OdinMode.State.ROLL and t < 1200:
		await physics_frame
		t += 1
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/odin_read.png")
	b.bowl.viewport.get_texture().get_image().save_png("res://build/shots/bowl_only.png")
	print("saved")
	quit()
