extends Node3D
## Würfel-Labor: Odin wirft vor der Opferschale, die Kamera fährt in die Welt.

const SETS := {
	"Beutel (gemischt)": ["d6", "d6", "d8", "d4", "bone", "bone"],
	"Sechs W6": ["d6", "d6", "d6", "d6", "d6", "d6"],
	"Chaos (14 Stück)": ["d6", "d6", "d6", "d6", "d8", "d8", "d8", "d4", "d4", "d4", "bone", "bone", "bone", "bone"],
}

var island: Island
var cam: Camera3D
var yaw := -0.785
var pitch := -0.62
var dist := 30.0
var dist_target := 30.0
var focus := Vector3(0, 0.6, 0)
var dragging := false

var dice: Array[Die] = []
var throwing := false
var hall: OdinHall
var env: Environment
var view := 0.0 # 0 = Odin, 1 = Karte
var view_tween: Tween
var follow := Vector3.ZERO
var banner: Label
var foes: Array[Node3D] = []
var allies: Array[Node3D] = []
var labels: Array[Label3D] = []

var ui_result: RichTextLabel
var ui_magnet: CheckBox
var ui_slowmo: CheckBox
var ui_set: OptionButton
var click_streams: Array[AudioStreamWAV] = []
var players: Array[AudioStreamPlayer] = []
var rune_mat: StandardMaterial3D
var shadows := {}
var shadow_mat: StandardMaterial3D
var rain: CPUParticles3D
var ui_rain: CheckBox
var rune_light: OmniLight3D
var rune_flash := 0.0
var t := 0.0


func _ready() -> void:
	randomize()
	_build_environment()
	island = Island.new()
	add_child(island)
	island.build()
	rune_mat = (island.get_node("RuneCircle") as MeshInstance3D).material_override
	rune_light = island.get_node("RuneLight")
	shadow_mat = StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_color = Color(0.05, 0.07, 0.12, 0.32)
	_build_troops()
	_build_longship()
	_build_rain()
	hall = OdinHall.new()
	add_child(hall)
	hall.build()
	hall.setup_environment(env)
	_setup_shot()
	_build_camera()
	_build_sound()
	_build_ui()
	await get_tree().create_timer(1.2).timeout
	throw_bag()


# ---------------------------------------------------------------- Welt

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("141d30")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8a9ab0")
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color("1a2540")
	env.fog_density = 0.003
	env.fog_sky_affect = 1.0
	env.glow_enabled = false
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	env.adjustment_enabled = false
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe2b8")
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.light_cull_mask = 1
	sun.rotation_degrees = Vector3(-62, -30, 0)
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("9fb6d6")
	fill.light_energy = 0.25
	fill.light_cull_mask = 1
	fill.rotation_degrees = Vector3(-30, 140, 0)
	add_child(fill)


func _mat(c: String, _rough := 0.9) -> Material:
	return Flat.mat(Color(c))


func _warrior(pos: Vector3, team: int, face: float) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = face
	add_child(g)
	var tunic := _mat("a8432f" if team == 1 else "2f5f8a")
	var parts := [
		[_cyl(0.13, 0.19, 0.46, 7), tunic, Vector3(0, 0.23, 0), Vector3.ZERO],
		[_sphere(0.12), _mat("e8c3a0"), Vector3(0, 0.56, 0), Vector3.ZERO],
		[_cyl(0.0, 0.14, 0.16, 7), _mat("9aa3ab", 0.5), Vector3(0, 0.66, 0), Vector3.ZERO],
		[_cyl(0.2, 0.2, 0.04, 10), _mat("2b2b2b" if team == 1 else "efe6d2"), Vector3(0, 0.3, 0.2), Vector3(PI / 2, 0, 0)],
		[_cyl(0.015, 0.015, 1.1, 4), _mat("6b4a33"), Vector3(0.2, 0.5, 0), Vector3.ZERO],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.material_override = p[1]
		mi.position = p[2]
		mi.rotation = p[3]
		g.add_child(mi)
	var blob := _blob(0.22)
	blob.position = Vector3(0, 0.01, 0)
	g.add_child(blob)
	g.set_meta("phase", randf() * TAU)
	g.set_meta("face", face)
	g.set_meta("down", 0.0)
	return g


func _cyl(top: float, bottom: float, h: float, seg: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 8
	s.rings = 5
	return s


func _build_troops() -> void:
	for r in 3:
		for c in 4:
			allies.append(_warrior(island.ally_spot + Vector3(-0.9 + c * 0.55 + r * 0.15, 0, -0.6 + r * 0.55), 0, -2.4))
	_spawn_foes()


func _spawn_foes() -> void:
	for f in foes:
		f.queue_free()
	foes.clear()
	for r in 3:
		for c in 4:
			foes.append(_warrior(island.foe_spot + Vector3(-0.9 + c * 0.6 + randf_range(-0.1, 0.1), 0, -0.5 + r * 0.6), 1, 0.4))


func _build_longship() -> void:
	var g := Node3D.new()
	g.position = island.foe_spot + Vector3(-1.5, -0.3, -4.2)
	g.rotation.y = 0.35
	add_child(g)
	var hull := BoxMesh.new()
	hull.size = Vector3(4.4, 0.55, 1.2)
	hull.subdivide_width = 8
	var arr := hull.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var v := verts[i]
		var k := absf(v.x) / 2.2
		v.z *= 1.0 - k * k * 0.85
		v.y += k * k * 0.55
		verts[i] = v
	arr[Mesh.ARRAY_VERTEX] = verts
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var hm := MeshInstance3D.new()
	hm.mesh = m
	hm.material_override = _mat("5b3b24")
	g.add_child(hm)
	var mast := MeshInstance3D.new()
	mast.mesh = _cyl(0.05, 0.05, 2.6, 5)
	mast.material_override = _mat("6b4a33")
	mast.position.y = 1.4
	g.add_child(mast)
	var sail := MeshInstance3D.new()
	var sm := QuadMesh.new()
	sm.size = Vector2(1.9, 1.4)
	sail.mesh = sm
	var smat := _mat("b5413a")
	sail.material_override = smat
	sail.position.y = 1.85
	sail.rotation.y = PI / 2
	g.add_child(sail)
	for i in range(-2, 3):
		var sh := MeshInstance3D.new()
		sh.mesh = _cyl(0.17, 0.17, 0.03, 10)
		sh.material_override = _mat("e9dfc8" if i % 2 else "2e5d7a")
		sh.position = Vector3(i * 0.62, 0.35, 0.5)
		sh.rotation.x = PI / 2
		g.add_child(sh)


func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 32
	cam.far = 600
	var ca := CameraAttributesPractical.new()
	ca.dof_blur_far_enabled = true
	ca.dof_blur_far_distance = 150.0
	ca.dof_blur_far_transition = 140.0
	ca.dof_blur_amount = 0.04
	cam.attributes = ca
	add_child(cam)
	follow = focus
	_update_camera(1.0)


func _update_camera(k: float) -> void:
	dist = lerpf(dist, dist_target, k)
	# Während des Flugs folgt die Karten-Kamera den Würfeln
	var target := focus
	var flying := dice.filter(func(d: Die) -> bool: return is_instance_valid(d) and not d.is_settled)
	if not flying.is_empty():
		var c := Vector3.ZERO
		for d in flying:
			c += d.global_position
		c /= flying.size()
		c.y = clampf(c.y, 0.5, 4.0)
		follow = follow.lerp(c, k * 0.6)
	else:
		follow = follow.lerp(focus, k * 0.3)
	target = follow
	var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
	var map_t := Transform3D(Basis.looking_at(-dir, Vector3.UP), target + dir * dist * 2.3)
	var w := smoothstep(0.0, 1.0, view)
	cam.fov = lerpf(44.0, 14.0, w)
	if w <= 0.001:
		cam.global_transform = hall.odin_cam
	elif w >= 0.999:
		cam.global_transform = map_t
	else:
		var q := Quaternion(hall.odin_cam.basis.orthonormalized()).slerp(Quaternion(map_t.basis.orthonormalized()), w)
		# Bogen nach oben, damit die Fahrt über den Schalenrand gleitet
		var pos := hall.odin_cam.origin.lerp(map_t.origin, w) + Vector3(0, sin(w * PI) * 4.0, 0)
		cam.global_transform = Transform3D(Basis(q), pos)


func _go_view(to: float, secs: float) -> void:
	if view_tween:
		view_tween.kill()
	view_tween = create_tween()
	view_tween.tween_property(self, "view", to, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ---------------------------------------------------------------- Klang

func _build_sound() -> void:
	# Kurze Holz-/Knochen-Klacks, zur Laufzeit erzeugt
	for f in [1650.0, 2300.0, 1150.0]:
		var rate := 22050
		var n := int(rate * 0.07)
		var data := PackedByteArray()
		data.resize(n * 2)
		for i in n:
			var tt := float(i) / rate
			var env := exp(-tt * 75.0)
			var s := (sin(TAU * f * tt) * 0.55 + sin(TAU * f * 2.71 * tt) * 0.2 + randf_range(-1, 1) * 0.35 * exp(-tt * 260.0)) * env
			data.encode_s16(i * 2, int(clampf(s, -1, 1) * 30000))
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = rate
		w.data = data
		click_streams.append(w)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)


func _on_impact(d: Die, strength: float) -> void:
	for p in players:
		if not p.playing:
			var idx := 2 if d.kind == "bone" else (1 if d.kind == "d8" or d.kind == "d4" else 0)
			p.stream = click_streams[idx]
			p.volume_db = linear_to_db(clampf(strength / 9.0, 0.05, 1.0)) - 4.0
			p.pitch_scale = randf_range(0.9, 1.12)
			p.play()
			return


# ---------------------------------------------------------------- Oberfläche

func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.1, 0.72)
	sb.border_color = Color(0.94, 0.91, 0.84, 0.18)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var theme := Theme.new()
	theme.default_font_size = 17
	theme.set_color("font_color", "Label", Color("f2ecdf"))
	theme.set_color("font_color", "CheckBox", Color("f2ecdf"))
	theme.set_color("default_color", "RichTextLabel", Color("f2ecdf"))

	var title := PanelContainer.new()
	title.theme = theme
	title.add_theme_stylebox_override("panel", _panel_style())
	title.position = Vector2(24, 20)
	layer.add_child(title)
	var tv := VBoxContainer.new()
	title.add_child(tv)
	var h := Label.new()
	h.text = "RUNE BLÓT"
	h.add_theme_font_size_override("font_size", 34)
	tv.add_child(h)
	var sub := Label.new()
	sub.text = "Würfel-Labor · Odin vor der Opferschale\nZiehen dreht die Karte, Mausrad zoomt."
	sub.add_theme_color_override("font_color", Color("cfc7b6"))
	tv.add_child(sub)

	var bar := PanelContainer.new()
	bar.theme = theme
	bar.add_theme_stylebox_override("panel", _panel_style())
	bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_right = -24
	bar.offset_bottom = -20
	layer.add_child(bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	bar.add_child(hb)
	ui_set = OptionButton.new()
	for k in SETS.keys():
		ui_set.add_item(k)
	hb.add_child(ui_set)
	ui_magnet = CheckBox.new()
	ui_magnet.text = "Runenmagnet"
	ui_magnet.button_pressed = true
	hb.add_child(ui_magnet)
	ui_slowmo = CheckBox.new()
	ui_slowmo.text = "Zeitlupe am Ende"
	ui_slowmo.button_pressed = true
	hb.add_child(ui_slowmo)
	ui_rain = CheckBox.new()
	ui_rain.text = "Regen"
	ui_rain.toggled.connect(func(on: bool) -> void: rain.emitting = on)
	hb.add_child(ui_rain)
	var btn := Button.new()
	btn.text = "  Würfel werfen  [Leertaste]  "
	btn.add_theme_font_size_override("font_size", 19)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color("f0c46a")
	bs.set_corner_radius_all(10)
	bs.content_margin_top = 10
	bs.content_margin_bottom = 10
	btn.add_theme_stylebox_override("normal", bs)
	var bsh := bs.duplicate() as StyleBoxFlat
	bsh.bg_color = Color("f6d488")
	btn.add_theme_stylebox_override("hover", bsh)
	btn.add_theme_stylebox_override("pressed", bs)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color("1d1406"))
	btn.add_theme_color_override("font_hover_color", Color("1d1406"))
	btn.add_theme_color_override("font_pressed_color", Color("1d1406"))
	btn.pressed.connect(throw_bag)
	btn.focus_mode = Control.FOCUS_NONE
	hb.add_child(btn)

	var res := PanelContainer.new()
	res.theme = theme
	res.add_theme_stylebox_override("panel", _panel_style())
	res.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	res.grow_vertical = Control.GROW_DIRECTION_BEGIN
	res.offset_left = 24
	res.offset_bottom = -20
	res.custom_minimum_size = Vector2(340, 0)
	layer.add_child(res)
	ui_result = RichTextLabel.new()
	ui_result.bbcode_enabled = true
	ui_result.fit_content = true
	ui_result.scroll_active = false
	ui_result.custom_minimum_size = Vector2(320, 0)
	res.add_child(ui_result)
	ui_result.text = "[color=#b9b2a3]Letzter Wurf[/color]\nNoch nichts geworfen"
	banner = Label.new()
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.offset_top = 110
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 52)
	banner.add_theme_color_override("font_color", Color("f0c46a"))
	banner.add_theme_color_override("font_outline_color", Color(0.06, 0.07, 0.09, 0.9))
	banner.add_theme_constant_override("outline_size", 14)
	banner.modulate.a = 0.0
	layer.add_child(banner)


# ---------------------------------------------------------------- Wurf

func throw_bag() -> void:
	if throwing:
		return
	throwing = true
	Engine.time_scale = 1.0
	for d in dice:
		d.queue_free()
	dice.clear()
	for l in labels:
		l.queue_free()
	labels.clear()
	for sh in shadows.values():
		sh.queue_free()
	shadows.clear()
	ui_result.text = "[color=#b9b2a3]Letzter Wurf[/color]\nOdin wirft …"
	banner.modulate.a = 0.0
	if view > 0.01:
		_go_view(0.0, 1.1)
		await view_tween.finished
	var tw := hall.throw_motion()
	await get_tree().create_timer(0.5).timeout
	var kinds: Array = SETS[ui_set.get_item_text(ui_set.selected)]
	var mouth := hall.hand.global_position + Vector3(0, 0.6, -0.8)
	_go_view(1.0, 2.4)
	for k in kinds:
		var d := Die.create(k)
		add_child(d)
		d.global_position = mouth + Vector3(randf_range(-0.2, 0.2), randf_range(-0.1, 0.1), randf_range(-0.2, 0.2))
		d.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		# Zufallsziel auf der Insel, ballistisch berechnet: reiner Zufall, echte Flugbahn
		var target := Vector3(randf_range(-5.5, 4.5), 1.0, randf_range(-4.5, 5.0))
		var flight := randf_range(1.05, 1.35)
		var g := 28.0
		var v := (target - d.global_position) / flight + Vector3(0, 0.5 * g * flight, 0)
		d.linear_velocity = v + Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1))
		d.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(12, 26)
		var sh := _blob(0.34)
		add_child(sh)
		shadows[d] = sh
		d.settled.connect(_on_settled)
		d.impact.connect(_on_impact)
		dice.append(d)
		await get_tree().create_timer(0.025, false).timeout
	await tw.finished
	hall.rest_motion()


func _on_settled(d: Die) -> void:
	var p := d.global_position
	var in_rune := not d.in_water and Vector2(p.x - island.rune_center.x, p.z - island.rune_center.z).length() < island.rune_radius
	if in_rune:
		d.value *= 2
		d.set_meta("rune", true)
		rune_flash = 1.0
	var hit := false
	if not d.in_water:
		for f in foes:
			if f.get_meta("down") == 0.0 and Vector2(f.position.x - p.x, f.position.z - p.z).length() < 1.4:
				f.set_meta("down", 0.001)
				hit = true
				break
	d.set_meta("hit", hit)
	if not d.in_water:
		var l := Label3D.new()
		l.text = str(d.value)
		l.font_size = 72
		l.outline_size = 18
		l.pixel_size = 0.006
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.modulate = Color("f0c46a") if in_rune else Color("f2ecdf")
		l.outline_modulate = Color(0.08, 0.09, 0.12, 0.9)
		l.position = p + Vector3(0, 0.7, 0)
		add_child(l)
		labels.append(l)
	if dice.all(func(x: Die) -> bool: return x.is_settled):
		_report()


func _report() -> void:
	throwing = false
	Engine.time_scale = 1.0
	var sum := 0
	var lines := "[color=#b9b2a3]Letzter Wurf[/color]\n[table=2]"
	for d in dice:
		sum += d.value
		var note := ""
		if d.has_meta("rune"):
			note += " [color=#f0c46a]im Runenkreis ×2[/color]"
		if d.get_meta("hit", false):
			note += " · trifft"
		if d.in_water:
			note += " · ins Meer"
		lines += "[cell expand=1]%s%s[/cell][cell][b]%s[/b][/cell]" % [d.display_name, note, "–" if d.in_water else str(d.value)]
	lines += "[cell expand=1][b]Summe[/b][/cell][cell][b]%d[/b][/cell][/table]" % sum
	ui_result.text = lines
	banner.text = "Der Kampf beginnt"
	var bt := create_tween()
	bt.tween_property(banner, "modulate:a", 1.0, 0.6)
	bt.tween_interval(1.8)
	bt.tween_property(banner, "modulate:a", 0.0, 0.8)
	if foes.all(func(f: Node3D) -> bool: return f.get_meta("down") > 0.0):
		await get_tree().create_timer(1.5).timeout
		_spawn_foes()


# ---------------------------------------------------------------- Ablauf

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_SPACE:
		throw_bag()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_RIGHT:
			dragging = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist_target = maxf(12.0, dist_target - 2.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist_target = minf(55.0, dist_target + 2.0)
	elif e is InputEventMouseMotion and dragging and view > 0.99:
		yaw -= e.relative.x * 0.006
		pitch = clampf(pitch - e.relative.y * 0.004, -1.3, -0.4)


func _blob(r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.004
	cm.radial_segments = 12
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = shadow_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_rain() -> void:
	rain = CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.025, 0.9)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(0.85, 0.9, 1.0, 0.35)
	rm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	qm.material = rm
	rain.mesh = qm
	rain.amount = 900
	rain.lifetime = 1.1
	rain.preprocess = 1.0
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(19, 0.5, 19)
	rain.position = Vector3(0, 16, 0)
	rain.direction = Vector3(0.12, -1, 0.05)
	rain.spread = 2.0
	rain.gravity = Vector3.ZERO
	rain.initial_velocity_min = 15.0
	rain.initial_velocity_max = 17.0
	rain.emitting = false
	add_child(rain)


func _update_shadows() -> void:
	var space := get_world_3d().direct_space_state
	for d: Die in shadows.keys():
		if not is_instance_valid(d):
			continue
		var sh: MeshInstance3D = shadows[d]
		var q := PhysicsRayQueryParameters3D.create(d.global_position, d.global_position + Vector3(0, -14, 0))
		q.exclude = [d.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or d.in_water:
			sh.visible = false
			continue
		sh.visible = true
		var h: float = d.global_position.y - hit.position.y
		sh.global_position = hit.position + Vector3(0, 0.012, 0)
		sh.scale = Vector3.ONE * clampf(1.0 - h * 0.05, 0.35, 1.0)
		(sh.material_override as StandardMaterial3D).albedo_color.a = 0.32


func _physics_process(delta: float) -> void:
	_update_shadows()
	var moving := 0
	for d in dice:
		if not is_instance_valid(d):
			continue
		d.step(delta)
		if d.is_settled:
			continue
		moving += 1
		# Runenmagnet: zieht fallende Würfel sanft zum Kreis
		if ui_magnet.button_pressed:
			var to := island.rune_center - d.global_position
			var flat := Vector2(to.x, to.z)
			var dd := flat.length()
			if dd < 6.0 and dd > 0.05 and d.global_position.y > island.rune_center.y + 0.35:
				var f := (1.0 - dd / 6.0) * 9.0 * d.mass
				d.apply_central_force(Vector3(flat.x / dd, 0, flat.y / dd) * f)
	if ui_slowmo.button_pressed and dice.size() > 1 and moving == 1 and not dice.any(func(x: Die) -> bool: return x.age < 0.8):
		Engine.time_scale = lerpf(Engine.time_scale, 0.35, 0.08)
	elif moving != 1:
		Engine.time_scale = lerpf(Engine.time_scale, 1.0, 0.2)


func _process(delta: float) -> void:
	t += delta
	_update_camera(minf(1.0, delta * 6.0))
	hall.animate(t)
	# In Odins Welt dichter Nebel, auf der Karte klare Sicht
	var wv := smoothstep(0.0, 1.0, view)
	env.volumetric_fog_density = lerpf(0.0014, 0.0, wv)
	env.ambient_light_energy = lerpf(0.4, 0.6, wv)
	(cam.attributes as CameraAttributesPractical).dof_blur_amount = lerpf(0.04, 0.0, wv)
	rune_flash = maxf(0.0, rune_flash - delta * 0.8)
	rune_mat.albedo_color = Color("3fa9f5").lerp(Color("f0c46a"), rune_flash)
	rune_light.light_energy = 0.6 + sin(t * 2.0) * 0.1 + rune_flash * 3.0
	for w in allies + foes:
		var down: float = w.get_meta("down")
		if down > 0.0:
			down = minf(1.0, down + delta * 2.5)
			w.set_meta("down", down)
			w.rotation.z = down * 1.45
		else:
			var ph: float = w.get_meta("phase")
			w.rotation.y = w.get_meta("face") + sin(t * 0.7 + ph) * 0.08
	for l in labels:
		l.position.y += sin(t * 2.0 + l.get_instance_id()) * 0.0008


# ---------------------------------------------------------------- Screenshots für Tests
# Aufruf: godot -- --shot=/pfad/bild.png --shot-time=6 [--shot-view=1]
func _setup_shot() -> void:
	var path := ""
	var secs := 6.0
	var v := -1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.substr(7)
		elif a.begins_with("--shot-time="):
			secs = float(a.substr(12))
		elif a.begins_with("--shot-view="):
			v = float(a.substr(12))
	if path == "":
		return
	if v >= 0.0:
		await get_tree().create_timer(0.1).timeout
		throwing = true
		view = v
	await get_tree().create_timer(secs).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
