extends SceneTree
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	for kind in ["warrior", "spearman", "archer", "mage", "saxon", "brute"]:
		var c := CharFactory.make(kind)
		root.add_child(c)
		var ap: AnimationPlayer = c.get_node("Anim")
		var sk: Skeleton3D = c.find_children("*", "Skeleton3D", true, false)[0]
		var out: String = kind + ":"
		for clip in ["walk", "run"]:
			ap.play(clip, 0.0)
			await process_frame
			var feet := ["mixamorig_LeftToeBase", "mixamorig_RightToeBase"]
			var rec := {}
			for f in feet: rec[f] = []
			var times := []
			var a := ap.get_animation(clip)
			var t0 := Time.get_ticks_usec()
			while times.size() < 400:
				await process_frame
				times.append(ap.current_animation_position)
				for f in feet:
					rec[f].append((sk.global_transform * sk.get_bone_global_pose(sk.find_bone(f))).origin)
			var speeds := []
			for f in feet:
				var arr: Array = rec[f]
				var miny := INF
				for p in arr: miny = minf(miny, p.y)
				for i in arr.size() - 1:
					var dt: float = times[i + 1] - times[i]
					if dt <= 0.0005: continue
					if arr[i].y < miny + 0.02 and arr[i + 1].y < miny + 0.02:
						var d: Vector3 = arr[i + 1] - arr[i]
						speeds.append(Vector2(d.x, d.z).length() / dt)
			speeds.sort()
			var med: float = speeds[speeds.size() / 2] if speeds.size() > 0 else -1.0
			out += " %s len %.2f contact %.2f m/s (n %d)" % [clip, a.length, med, speeds.size()]
		print(out)
		c.queue_free()
	quit()
