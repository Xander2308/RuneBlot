extends TestBase

func _all_controls(n: Node, out: Array) -> void:
	if n is Control:
		out.append(n)
	for c in n.get_children():
		_all_controls(c, out)

func test_panel_sliders_and_focus() -> void:
	var p := TuningPanel.new()
	tree.root.add_child(p)
	await tree.process_frame
	var ctrls: Array = []
	_all_controls(p, ctrls)
	var sliders := ctrls.filter(func(c): return c is HSlider)
	assert_true(sliders.size() == Tuning.RANGES.size(), "one slider per range (%d)" % sliders.size())
	for c in ctrls:
		assert_true(c.focus_mode == Control.FOCUS_NONE, "%s takes no keyboard focus" % c.name)
	var old := Tuning.spacing
	var s: HSlider = p.slider_for("spacing")
	s.value = 2.2
	assert_near(Tuning.spacing, 2.2, 0.001, "slider writes Tuning live")
	Tuning.spacing = old
	assert_true(not p.panel_visible(), "panel starts hidden")
	p.queue_free()

func test_camera_follows_and_zoom_clamped() -> void:
	var target := Node3D.new()
	tree.root.add_child(target)
	var cam := CameraRig.new()
	tree.root.add_child(cam)
	cam.target = target
	target.global_position = Vector3(10, 0, 5)
	for i in 240:
		await tree.process_frame
	assert_true(Vector2(cam.global_position.x, cam.global_position.z).distance_to(Vector2(10, 5)) < 0.5, "rig centred on target")
	cam.zoom_by(1000.0)
	assert_near(cam.zoom, Tuning.zoom_max, 0.001, "zoom clamped to max")
	cam.zoom_by(-1000.0)
	assert_near(cam.zoom, Tuning.zoom_min, 0.001, "zoom clamped to min")
	cam.queue_free()
	target.queue_free()

func test_wheel_does_not_change_sliders() -> void:
	var p := TuningPanel.new()
	tree.root.add_child(p)
	await tree.process_frame
	for key in Tuning.RANGES:
		assert_true(not p.slider_for(key).scrollable, "%s slider ignores mouse wheel" % key)
	p.queue_free()

func test_web_physics_rate() -> void:
	assert_true(int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second.web", 0)) == 60, "web export runs physics at 60 Hz")
