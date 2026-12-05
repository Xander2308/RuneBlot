extends SceneTree
## Dev only: an ambush fight on the island at dusk. Args after --: ambush_index [odin]
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var k := int(a[0]) if a.size() > 0 else 0
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var s: Node3D = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	root.add_child(s)
	await physics_frame
	s.troop.leader.global_position = IslandLayout.AMBUSHES[k][1]
	for f in 3:
		await physics_frame
	s.world.set_dusk(true, true)
	s.cam.snap()
	for f in 70:
		await physics_frame
	s.cam.snap()
	for f in 10:
		await process_frame
	root.get_texture().get_image().save_png("res://build/shots/ambush_%d.png" % k)
	print("saved fight")
	if a.size() > 1 and a[1] == "loot":
		for u in s.battle.living(CombatUnit.Team.ENEMY):
			u.take_damage(99999.0, null)
		var n := 0
		while s.battle != null and n < 600:
			await physics_frame
			n += 1
		s.world.set_dusk(false, true)
		s.cam.snap()
		for f in 15:
			await process_frame
		root.get_texture().get_image().save_png("res://build/shots/ambush_%d_loot.png" % k)
		print("saved loot")
	elif a.size() > 1:
		s.battle.odin.try_enter()
		for f in 20:
			await process_frame
		root.get_texture().get_image().save_png("res://build/shots/ambush_%d_odin.png" % k)
		print("saved odin")
	quit()
