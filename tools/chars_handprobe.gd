extends SceneTree
## Prints the hand-bone frames (skeleton space) of a unit at given clip times; used to choose the
## weapon grip offsets in CharFactory.
## godot --headless -s res://tools/chars_handprobe.gd -- warrior RightHand idle:0.5 attack:0.4 ...


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var kind := args[0]
	var bone := "mixamorig_" + args[1]
	var u := CharFactory.make(kind)
	root.add_child(u)
	await process_frame
	var ap: AnimationPlayer = u.get_node("Anim")
	var sk: Skeleton3D = u.find_children("*", "Skeleton3D", true, false)[0]
	var bi := sk.find_bone(bone)
	for spec in args.slice(2):
		var parts: PackedStringArray = spec.split(":")
		ap.play(parts[0], 0.0)
		ap.seek(float(parts[1]), true)
		var g := sk.get_bone_global_pose(bi)
		var w := u.get_node("Att_" if false else ".")
		print("%-14s %-6s X=%s Y=%s Z=%s O=%s" % [spec, args[1], g.basis.x.snapped(Vector3.ONE * 0.01), g.basis.y.snapped(Vector3.ONE * 0.01), g.basis.z.snapped(Vector3.ONE * 0.01), g.origin.snapped(Vector3.ONE * 0.01)])
		for att in sk.get_children():
			if att is BoneAttachment3D and att.bone_name == bone and att.get_child_count() > 0:
				var wn: Node3D = att.get_child(0)
				var wt: Transform3D = g * wn.transform
				print("      weapon %s  up(+Y)=%s  front(+Z)=%s" % [wn.name, wt.basis.y.normalized().snapped(Vector3.ONE * 0.01), wt.basis.z.normalized().snapped(Vector3.ONE * 0.01)])
	quit()
