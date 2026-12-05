extends SceneTree
## Dev only: the big fight – wave 1, wave 2 at the gate, the open gate after the victory.
func _initialize() -> void:
	_go.call_deferred()

func _shot(name: String) -> void:
	for f in 12:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/%s.png" % name)
	print("saved ", name)

func _go() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	root.add_child(s)
	await physics_frame
	s.troop.leader.global_position = Vector3(-3, 0, 12)
	for f in 3:
		await physics_frame
	s.world.set_dusk(true, true)
	for f in 60:
		await physics_frame
	s.cam.snap()
	await _shot("big_wave1")
	for u in s.battle.living(CombatUnit.Team.ENEMY):
		u.take_damage(99999.0, null)
	for f in 40:
		await physics_frame
	s.cam.snap()
	await _shot("big_wave2")
	for u in s.battle.living(CombatUnit.Team.ENEMY):
		u.take_damage(99999.0, null)
	var n := 0
	while s.battle != null and n < 600:
		await physics_frame
		n += 1
	s.world.set_dusk(false, true)
	for f in 200:
		await physics_frame
	var mark := Node3D.new()
	s.add_child(mark)
	mark.global_position = Vector3(15, 0, 6)
	s.cam.target = mark
	s.cam.zoom = 0.12
	s.cam.snap()
	await _shot("big_gate_open")
	quit()
