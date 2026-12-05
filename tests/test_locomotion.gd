extends TestBase
## Feet stay planted: while a toe is on the ground it barely moves over the ground,
## at a slow walk, a jog and a full run (playtest 05.12.: "walk und run cycles schlecht").

func _foot_slide(kind: String, model_scale: float, speed: float) -> float:
	var root_node := Node3D.new()
	tree.root.add_child(root_node)
	var m := CharFactory.make(kind)
	m.scale = Vector3.ONE * model_scale
	m.rotation.y = PI
	root_node.add_child(m)
	var lo := Locomotion.attach(m, kind, model_scale)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var toes := [sk.find_bone("mixamorig_LeftToeBase"), sk.find_bone("mixamorig_RightToeBase")]
	var samples := []
	var dt := 1.0 / 60.0
	for i in 240:
		root_node.position += Vector3(0, 0, -speed * dt)   # walks along −Z (its front after the turn)
		lo.update(speed, dt)
		lo.tree.advance(dt)
		var row := []
		for b in toes:
			row.append((sk.global_transform * sk.get_bone_global_pose(b)).origin)
		samples.append(row)
	var slide := []
	for f in 2:
		var miny := INF
		for i in range(60, samples.size()):
			miny = minf(miny, samples[i][f].y)
		for i in range(60, samples.size() - 1):
			var a: Vector3 = samples[i][f]
			var b: Vector3 = samples[i + 1][f]
			if a.y < miny + 0.02 * model_scale and b.y < miny + 0.02 * model_scale:
				slide.append(Vector2(b.x - a.x, b.z - a.z).length() / dt)
	root_node.queue_free()
	slide.sort()
	return slide[slide.size() / 2] if not slide.is_empty() else 99.0

func test_feet_stay_planted_from_walk_to_run() -> void:
	for sp in [1.0, 2.4, 4.4]:
		var s := _foot_slide("warrior", 1.45, sp)
		assert_true(s < 0.35, "warrior at %.1f m/s: planted foot slides %.2f m/s" % [sp, s])
	var b := _foot_slide("brute", 2.0, 3.0)
	assert_true(b < 0.35, "brute at 3 m/s: planted foot slides %.2f m/s" % b)

func test_slow_means_walking_fast_means_running() -> void:
	var m := CharFactory.make("warrior")
	tree.root.add_child(m)
	var lo := Locomotion.attach(m, "warrior", 1.45)
	for i in 60:
		lo.update(1.0, 1.0 / 60.0)
	assert_true(lo.blend_weights().y < 0.1, "1 m/s is a walk")
	for i in 60:
		lo.update(4.4, 1.0 / 60.0)
	assert_true(lo.blend_weights().y > 0.9, "4.4 m/s is a run")
	for i in 90:
		lo.update(0.0, 1.0 / 60.0)
	assert_true(lo.blend_weights().x < 0.1, "standing still idles")
	m.queue_free()

func test_a_footfall_is_reported_twice_per_stride() -> void:
	var m := CharFactory.make("warrior")
	tree.root.add_child(m)
	var lo := Locomotion.attach(m, "warrior", 1.0)
	var steps := 0
	for i in 240:   # 4 s at a 1 m/s walk: 4 m, five strides of 0.8 m, ten footfalls
		lo.update(1.0, 1.0 / 60.0)
		if lo.step_landed:
			steps += 1
	assert_true(steps >= 8 and steps <= 11, "about ten footfalls, got %d" % steps)
	var still := 0
	for i in 120:
		lo.update(0.0, 1.0 / 60.0)
		if i > 60 and lo.step_landed:
			still += 1
	assert_eq(still, 0, "standing still makes no footfalls")
	m.queue_free()

func test_running_warriors_keep_their_arms_at_the_ready() -> void:
	# a run with a sword and shield is not a sprint: the arms stay near the ready pose, they do not flail
	var m := CharFactory.make("warrior")
	tree.root.add_child(m)
	var lo := Locomotion.attach(m, "warrior", 1.0)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var hand := sk.find_bone("mixamorig_RightHand")
	var hips := sk.find_bone("mixamorig_Hips")
	var lo_y := INF
	var hi_y := -INF
	for i in 240:
		lo.update(4.4, 1.0 / 60.0)
		lo.tree.advance(1.0 / 60.0)
		if i > 90:
			var y := sk.get_bone_global_pose(hand).origin.y - sk.get_bone_global_pose(hips).origin.y
			lo_y = minf(lo_y, y)
			hi_y = maxf(hi_y, y)
	assert_true(lo.arms_weight() > 0.4, "the ready pose holds the arms while running (%.2f)" % lo.arms_weight())
	assert_true(hi_y - lo_y < 0.35, "the sword hand swings less than a sprinter's (%.2f m)" % (hi_y - lo_y))
	m.queue_free()
