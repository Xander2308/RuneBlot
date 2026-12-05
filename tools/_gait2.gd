extends SceneTree
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var c := CharFactory.make("warrior")
	root.add_child(c)
	var ap: AnimationPlayer = c.get_node("Anim")
	var sk: Skeleton3D = c.find_children("*", "Skeleton3D", true, false)[0]
	ap.play("walk")
	for i in 6:
		await process_frame
		await process_frame
		var bi := sk.find_bone("mixamorig_LeftToeBase")
		print(ap.current_animation, " ", ap.current_animation_position, " ", sk.get_bone_global_pose(bi).origin, " pose_q ", sk.get_bone_pose_rotation(sk.find_bone("mixamorig_LeftUpLeg")))
	quit()
