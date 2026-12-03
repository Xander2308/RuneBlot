extends SceneTree
## Probe: prints the imported node tree of a character glb, hand bone frames and the
## track layout of one raw Meshy animation glb.
## godot --headless -s res://tools/chars_probe.gd -- res://assets/chars/warrior.glb /abs/anim.glb


func _dump(n: Node, depth: int) -> void:
	var extra := ""
	if n is Node3D:
		extra = " pos=%s rot=%s scale=%s" % [n.position, n.rotation_degrees, n.scale]
	print("  ".repeat(depth), n.name, " <", n.get_class(), ">", extra)
	for c in n.get_children():
		_dump(c, depth + 1)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var ps: PackedScene = load(args[0])
	var inst := ps.instantiate()
	_dump(inst, 0)
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	for bn in ["mixamorig_Hips", "mixamorig_RightHand", "mixamorig_LeftHand", "mixamorig_LeftForeArm", "mixamorig_Spine2"]:
		var i := sk.find_bone(bn)
		var g := sk.get_bone_global_rest(i)
		print(bn, " idx=", i, " global origin=", g.origin, "\n   X=", g.basis.x, " Y=", g.basis.y, " Z=", g.basis.z, "\n   local rest=", sk.get_bone_rest(i))
	if args.size() > 1:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		var err := doc.append_from_file(args[1], st)
		print("gltf load err=", err)
		var sc := doc.generate_scene(st)
		_dump(sc, 0)
		var ap: AnimationPlayer = sc.find_children("*", "AnimationPlayer", true, false)[0]
		for an in ap.get_animation_list():
			var a := ap.get_animation(an)
			print("ANIM ", an, " len=", a.length, " tracks=", a.get_track_count(), " loop=", a.loop_mode)
			for t in range(mini(a.get_track_count(), 8)):
				print("   ", a.track_get_type(t), " ", a.track_get_path(t), " keys=", a.track_get_key_count(t))
	quit()
