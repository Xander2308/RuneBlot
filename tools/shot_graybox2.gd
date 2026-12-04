extends SceneTree
## Dev only: screenshots of Graybox 2 to build/shots/ (run via xvfb, see shot_graybox.sh).

func _initialize() -> void:
	_go.call_deferred()

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)
	print("saved ", name)

func _go() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var b: Battle = load("res://prototypes/graybox_02_odin/battle.tscn").instantiate()
	root.add_child(b)
	for i in 120 * 6:
		await physics_frame
	await _shot("g2_battle")
	b.gunst.value = 80
	b.berserker.start_windup()
	for i in 30:
		await physics_frame
	b.odin.try_enter()
	b.odin.choose_power(OdinMode.BLITZ)
	for i in 20:
		await process_frame
	await _shot("g2_odin_choose")
	b.odin.choose_target(b.berserker.global_position)
	b.odin.throw_bag()
	while b.odin.state == OdinMode.State.ROLL:
		await physics_frame
	await _shot("g2_odin_read")
	while b.odin.state != OdinMode.State.IDLE:
		await process_frame
	for i in 6:
		await process_frame
	await _shot("g2_release")
	for u in b.living(CombatUnit.Team.ENEMY):
		u.take_damage(99999.0, null)
	for i in 10:
		await physics_frame
	await _shot("g2_banner")
	quit()
