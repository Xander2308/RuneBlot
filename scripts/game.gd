extends Node3D
## Rune Blót – Spielablauf.
## Odin wirft die Knochen in die Opferschale. In der Schale zieht sein Volk von der einen
## Stadt zur anderen; drei Wellen stellen sich in den Weg. Wo die Würfel landen, zermalmen
## sie Feinde und hinterlassen einen Runenkreis, der die eigenen Krieger stärkt.

enum S { INTRO, READY, THROW, FLIGHT, MARCH, FIGHT, AFTER, GOAL, VICTORY, DEFEAT }

const DICE_SET := ["d6", "d6", "d8", "d4", "bone", "bone"]
const WARBAND := ["warrior", "warrior", "warrior", "spearman", "spearman", "archer", "archer", "mage"]
const WAVES := [
	["saxon", "saxon", "saxon", "saxon", "saxon"],
	["saxon", "saxon", "saxon", "saxon", "saxon", "brute"],
	["saxon", "saxon", "saxon", "saxon", "saxon", "brute", "brute"],
]
const GRAVITY := 28.0
const HIT_R := 1.35 # Radius, in dem ein liegender Würfel Feinde trifft
const BLESS_R := 2.2 # Radius des Runenkreises
const GOLD := Color("f0c46a")
const BONE := Color("f2ecdf")

var state := S.INTRO
var wave_i := 0
var env: Environment
var hall: OdinHall
var map: BattleMap
var cam: Camera3D

# Kamera
var view := 0.0 # 0 = Odin, 1 = Karte
var view_tween: Tween
var yaw := 0.0
var pitch := -0.82
var dist := 60.0
var dist_target := 60.0
var follow := Vector3.ZERO
var dragging := false

# Weg
var path := PackedVector3Array()
var cum := PackedFloat32Array()
var path_len := 0.0
var wave_s: Array[float] = []
var leader_s := 0.0
var leader_target := 0.0
var march_t := 0.0

# Figuren, Würfel, Runenkreise
var units: Array[Unit] = []
var dice: Array[Die] = []
var rings: Array[Dictionary] = []
var ring_tex: ImageTexture
var ring_id := 0
var throw_log: Array[String] = []

# Oberfläche und Klang
var font_title: Font
var font_text: Font
var ui_title: Control
var ui_prompt: Label
var ui_hud: Control
var ui_wave: Label
var ui_count: Label
var ui_banner: Label
var ui_log: RichTextLabel
var clicks: Array[AudioStreamWAV] = []
var players: Array[AudioStreamPlayer] = []
var t := 0.0

# Testhilfen (Kommandozeile)
var auto := false
var verbose := false
var quit_at_end := false


func _ready() -> void:
	randomize()
	env = Environment.new()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	hall = OdinHall.new()
	add_child(hall)
	hall.build()
	hall.setup_environment(env)
	map = BattleMap.new()
	add_child(map)
	map.build()
	# Die Sonne der Kampfwelt soll den Dunst in Odins Höhle nicht aufhellen
	if map.sun:
		map.sun.light_volumetric_fog_energy = 0.0
	_prepare_path()
	_build_camera()
	_build_sound()
	_build_ui()
	ring_tex = _make_ring_texture()
	_spawn_all()
	_read_args()
	_set_state(S.INTRO)


# ---------------------------------------------------------------- Weg

func _prepare_path() -> void:
	path = map.path
	cum.resize(path.size())
	var acc := 0.0
	for i in path.size():
		if i > 0:
			acc += path[i].distance_to(path[i - 1])
		cum[i] = acc
	path_len = acc
	for spot: Vector3 in map.wave_spots:
		wave_s.append(_path_s_of(spot))


func _path_pos(s: float) -> Vector3:
	s = clampf(s, 0.0, path_len)
	var i := cum.bsearch(s)
	i = clampi(i, 1, path.size() - 1)
	var seg := cum[i] - cum[i - 1]
	var k := 0.0 if seg <= 0.0001 else (s - cum[i - 1]) / seg
	return path[i - 1].lerp(path[i], k)


func _path_dir(s: float) -> Vector3:
	var d := _path_pos(s + 0.4) - _path_pos(s - 0.4)
	d.y = 0
	return d.normalized() if d.length() > 0.001 else Vector3.RIGHT


func _path_s_of(p: Vector3) -> float:
	var best := 0
	var bd := 1e9
	for i in path.size():
		var d := Vector2(path[i].x - p.x, path[i].z - p.z).length_squared()
		if d < bd:
			bd = d
			best = i
	return cum[best]


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, maxf(map.height_at(p.x, p.z), 0.0), p.z)


# ---------------------------------------------------------------- Figuren

func _spawn(kind: String, team: int, pos: Vector3, face: float) -> Unit:
	var u := Unit.new()
	add_child(u)
	u.setup(kind, team, map)
	u.position = _ground(pos)
	u.facing = face
	u.rotation.y = face
	u.died.connect(_on_died)
	u.hit_landed.connect(_on_hit)
	units.append(u)
	return u


func _slot(i: int, s: float) -> Vector3:
	# Marschformation: Dreierreihen hinter der Spitze
	var row := i / 3
	var col := i % 3 - 1
	var ss := s - row * 0.55
	var dir := _path_dir(ss)
	var side := Vector3(-dir.z, 0, dir.x)
	var center := _path_pos(ss)
	# Auf Engstellen (Brücke) rückt die Reihe zusammen
	for k: float in [1.0, 0.5, 0.0]:
		var p := center + side * col * 0.48 * k
		if map.is_walkable(p.x, p.z):
			return _ground(p)
	return _ground(center)


func _spawn_all() -> void:
	leader_s = minf(1.6, path_len * 0.1)
	var d0 := _path_dir(leader_s)
	for i in WARBAND.size():
		var u := _spawn(WARBAND[i], 0, _slot(i, leader_s), atan2(d0.x, d0.z))
		u.set_meta("slot", i)
	for w in WAVES.size():
		var spot: Vector3 = map.wave_spots[w]
		var back := -_path_dir(wave_s[w])
		var list: Array = WAVES[w]
		for i in list.size():
			var pos := spot
			for attempt in 12:
				var a := randf() * TAU
				var r := sqrt(randf()) * 1.25
				var c := spot + Vector3(cos(a), 0, sin(a)) * r
				if map.is_walkable(c.x, c.z):
					pos = c
					break
			var u := _spawn(list[i], 1, pos, atan2(back.x, back.z))
			u.set_meta("wave", w)


func _allies() -> Array[Unit]:
	return units.filter(func(u: Unit) -> bool: return u.alive and u.team == 0)


func _foes(w := -1) -> Array[Unit]:
	return units.filter(func(u: Unit) -> bool: return u.alive and u.team == 1 and (w < 0 or u.get_meta("wave") == w))


func _on_died(u: Unit) -> void:
	_chips(u.position + Vector3(0, 0.4, 0), Color("9c1f1a"), 14)
	_sound(2, 0.8, 0.7)


func _on_hit(u: Unit, target: Unit, _dmg: int) -> void:
	_chips(target.position + Vector3(0, 0.45, 0), Color("9c1f1a"), 4)
	_sound(1 if u.ranged == "" else 0, 0.35, randf_range(0.75, 0.95))


# ---------------------------------------------------------------- Ablauf

func _set_state(s: int) -> void:
	state = s
	if verbose:
		print("STATE ", S.keys()[s], " wave=", wave_i, " allies=", _allies().size(), " foes=", _foes().size(), " t=", snappedf(t, 0.1))
	ui_title.visible = s == S.INTRO
	ui_hud.visible = s != S.INTRO
	ui_prompt.visible = s in [S.INTRO, S.READY, S.VICTORY, S.DEFEAT]
	match s:
		S.INTRO, S.READY:
			ui_prompt.text = "LEERTASTE  ·  Wirf die Knochen"
		S.VICTORY, S.DEFEAT:
			ui_prompt.text = "LEERTASTE  ·  Neuer Raubzug"
	_refresh_hud()
	if s in [S.VICTORY, S.DEFEAT] and quit_at_end:
		print("RESULT ", S.keys()[s], " allies_left=", _allies().size(), " t=", snappedf(t, 0.1))
		get_tree().quit()


func _refresh_hud() -> void:
	var w := mini(wave_i + 1, WAVES.size())
	ui_wave.text = "WELLE  %d  VON  %d" % [w, WAVES.size()] if state != S.GOAL and state != S.VICTORY else "DER WEG IST FREI"
	ui_count.text = "%d Krieger" % _allies().size()


func _press() -> void:
	match state:
		S.INTRO, S.READY:
			_throw()
		S.VICTORY, S.DEFEAT:
			get_tree().reload_current_scene()


func _throw() -> void:
	_set_state(S.THROW)
	_clear_dice()
	throw_log.clear()
	ui_log.text = ""
	if view > 0.01:
		_go_view(0.0, 0.9)
		await view_tween.finished
	hall.play_throw()
	await get_tree().create_timer(OdinHall.T_RELEASE).timeout
	var spot: Vector3 = map.wave_spots[mini(wave_i, 2)]
	follow = spot
	_go_view(1.0, 2.3)
	_set_state(S.FLIGHT)
	for k: String in DICE_SET:
		var d := Die.create(k)
		add_child(d)
		d.global_position = hall.hand_position() + Vector3(randf_range(-0.5, 0.5), randf_range(-0.3, 0.3), randf_range(-0.5, 0.5))
		d.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		# Zufallsziel rund um die Welle, ballistisch berechnet: reiner Zufall, echte Flugbahn
		var a := randf() * TAU
		var r := sqrt(randf()) * 3.1
		var target := spot + Vector3(cos(a) * r, 0.6, sin(a) * r)
		var flight := randf_range(1.0, 1.3)
		d.linear_velocity = (target - d.global_position) / flight + Vector3(0, 0.5 * GRAVITY * flight, 0)
		d.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(10, 22)
		d.settled.connect(_on_die_settled)
		d.impact.connect(_on_die_impact)
		dice.append(d)
		await get_tree().create_timer(0.03).timeout
	# Warten, bis alle Würfel liegen
	var waited := 0.0
	while dice.any(func(x: Variant) -> bool: return is_instance_valid(x) and not x.is_settled) and waited < 10.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	await get_tree().create_timer(0.9).timeout
	_begin_march()


func _begin_march() -> void:
	leader_target = maxf(leader_s, wave_s[wave_i] - 3.0)
	march_t = 0.0
	for u in _allies():
		u.set_mode("march")
	_set_state(S.MARCH)


func _begin_fight() -> void:
	for u in _allies():
		u.set_mode("fight")
	for u in _foes(wave_i):
		u.set_mode("fight")
	_set_state(S.FIGHT)


func _wave_cleared() -> void:
	for ring in rings:
		_fade_ring(ring)
	rings.clear()
	_clear_dice()
	for u in _allies():
		u.set_mode("idle")
		u.atk_bonus = 0
		u.blessed_by.clear()
	wave_i += 1
	if wave_i >= WAVES.size():
		_banner("Der Weg ist frei")
		leader_target = path_len
		leader_s = _path_s_of(_centroid(_allies()))
		for u in _allies():
			u.set_mode("march")
		_set_state(S.GOAL)
		return
	_banner("Welle %d zerschlagen" % wave_i)
	_set_state(S.AFTER)
	await get_tree().create_timer(2.0).timeout
	leader_s = _path_s_of(_centroid(_allies()))
	_go_view(0.0, 1.6)
	await view_tween.finished
	_set_state(S.READY)


func _centroid(list: Array[Unit]) -> Vector3:
	if list.is_empty():
		return follow
	var c := Vector3.ZERO
	for u in list:
		c += u.position
	return c / list.size()


# ---------------------------------------------------------------- Würfel

func _clear_dice() -> void:
	for d in dice:
		if is_instance_valid(d):
			d.queue_free()
	dice.clear()


func _on_die_impact(d: Die, strength: float) -> void:
	_sound(0, clampf(strength / 9.0, 0.05, 1.0), randf_range(0.9, 1.1))
	# Erster harter Aufprall: wer darunter steht, fliegt
	if d.has_meta("bumped") or strength < 5.0 or d.global_position.y < 0.0:
		return
	d.set_meta("bumped", true)
	var p := d.global_position
	for u in units:
		if u.alive and Vector2(u.position.x - p.x, u.position.z - p.z).length() < 0.95 and absf(u.position.y - p.y) < 1.2:
			u.fling(p, 2.6)
			if u.team == 1:
				u.take_hit(2, p, 1.0)


func _on_die_settled(d: Die) -> void:
	var p := d.global_position
	if d.in_water or map.height_at(p.x, p.z) < 0.0:
		throw_log.append("%s  [color=#8fa3b8]versinkt im Meer[/color]" % d.display_name)
		_show_log()
		return
	var crushed := 0
	for u in _foes():
		if Vector2(u.position.x - p.x, u.position.z - p.z).length() < HIT_R:
			u.take_hit(d.value, p, 1.8)
			crushed += 1
	var bonus := int(ceil(d.value / 3.0))
	_add_ring(p, bonus)
	_pop(p + Vector3(0, 0.9, 0), str(d.value), GOLD, 1.0, 2.6)
	var line := "%s  [b]%d[/b]" % [d.display_name, d.value]
	if crushed > 0:
		line += "  [color=#e0685a]trifft %d[/color]" % crushed
	line += "  [color=#f0c46a]Segen +%d[/color]" % bonus
	throw_log.append(line)
	_show_log()
	# Der Würfel löst sich nach kurzer Zeit auf, der Runenkreis bleibt
	var tw := d.create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(d, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		dice.erase(d)
		d.queue_free())


func _show_log() -> void:
	ui_log.text = "[color=#b9b2a3]ODINS WURF[/color]\n" + "\n".join(throw_log)


func _add_ring(p: Vector3, bonus: int) -> void:
	var dec := Decal.new()
	dec.size = Vector3(BLESS_R * 2.0, 3.0, BLESS_R * 2.0)
	dec.texture_albedo = ring_tex
	dec.texture_emission = ring_tex
	dec.modulate = GOLD
	dec.emission_energy = 2.5
	dec.albedo_mix = 0.9
	dec.upper_fade = 0.2
	dec.lower_fade = 0.2
	dec.cull_mask = 1
	dec.position = Vector3(p.x, maxf(map.height_at(p.x, p.z), 0.0), p.z)
	dec.scale = Vector3.ONE * 0.2
	add_child(dec)
	dec.create_tween().tween_property(dec, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ring_id += 1
	rings.append({"pos": p, "bonus": bonus, "id": ring_id, "node": dec})


func _fade_ring(ring: Dictionary) -> void:
	var dec: Decal = ring.node
	if not is_instance_valid(dec):
		return
	var tw := dec.create_tween()
	tw.tween_property(dec, "emission_energy", 0.0, 0.8)
	tw.parallel().tween_property(dec, "albedo_mix", 0.0, 0.8)
	tw.tween_callback(dec.queue_free)


func _make_ring_texture() -> ImageTexture:
	var res := 256
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(res, res) * 0.5
	_ring(img, c, 118.0, 3.5)
	_ring(img, c, 90.0, 2.0)
	var runes := [
		[[0, -1, 0, 1], [0, -0.4, 0.6, -1], [0, 0, 0.6, -0.5]],
		[[-0.4, 1, -0.4, -1], [-0.4, -1, 0.4, -0.3], [0.4, -0.3, 0.4, 1]],
		[[0, -1, 0, 1], [0, -0.5, 0.5, 0], [0.5, 0, 0, 0.5]],
		[[0, -1, 0, 1], [-0.5, -0.4, 0.5, 0.4]],
		[[-0.4, -1, -0.4, 1], [0.4, -1, 0.4, 1], [-0.4, -0.3, 0.4, 0.3]],
		[[0, -1, 0, 1], [-0.5, -1, 0, -0.4], [0.5, -1, 0, -0.4]],
		[[-0.5, -1, 0.5, 1], [0.5, -1, -0.5, 1]],
		[[0, -1, 0, 1], [0, -1, 0.5, -0.5], [0.5, -0.5, 0, 0], [0, 0, 0.5, 0.5], [0.5, 0.5, 0, 1]],
	]
	for i in 16:
		var a := TAU * i / 16.0
		var center := c + Vector2(cos(a), sin(a)) * 104.0
		for seg: Array in runes[i % 8]:
			var p1 := center + Vector2(seg[0], seg[1]).rotated(a + PI / 2) * 8.0
			var p2 := center + Vector2(seg[2], seg[3]).rotated(a + PI / 2) * 8.0
			var n := int(p1.distance_to(p2) * 1.5) + 1
			for k in n + 1:
				_dot(img, p1.lerp(p2, float(k) / n), 2.0)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _ring(img: Image, c: Vector2, r: float, w: float) -> void:
	var steps := int(TAU * r * 1.5)
	for i in steps:
		var a := TAU * i / steps
		_dot(img, c + Vector2(cos(a), sin(a)) * r, w)


func _dot(img: Image, p: Vector2, w: float) -> void:
	for x in range(int(p.x - w - 1), int(p.x + w + 2)):
		for y in range(int(p.y - w - 1), int(p.y + w + 2)):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var al := clampf(w - Vector2(x, y).distance_to(p) + 0.5, 0.0, 1.0)
			if al > img.get_pixel(x, y).a:
				img.set_pixel(x, y, Color(al, al, al, al))


# ---------------------------------------------------------------- Effekte

func _chips(pos: Vector3, color: Color, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.7
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.06
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	bm.material = m
	p.mesh = bm
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func _pop(pos: Vector3, text: String, color: Color, size: float, hold: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = font_title
	l.font_size = 96
	l.pixel_size = 0.0055 * size
	l.outline_size = 22
	l.modulate = color
	l.outline_modulate = Color(0.05, 0.06, 0.08, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y + 0.5, hold).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(hold - 0.4)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.4).set_delay(hold - 0.4)
	tw.tween_callback(l.queue_free)


func _banner(text: String) -> void:
	ui_banner.text = text
	var tw := create_tween()
	tw.tween_property(ui_banner, "modulate:a", 1.0, 0.5)
	tw.tween_interval(1.8)
	tw.tween_property(ui_banner, "modulate:a", 0.0, 0.8)


# ---------------------------------------------------------------- Kamera

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 44
	cam.near = 0.5
	cam.far = 700
	var ca := CameraAttributesPractical.new()
	ca.dof_blur_far_enabled = true
	ca.dof_blur_far_distance = 150.0
	ca.dof_blur_far_transition = 140.0
	ca.dof_blur_amount = 0.04
	cam.attributes = ca
	add_child(cam)
	follow = map.start_spot
	_update_camera(1.0)


func _go_view(to: float, secs: float) -> void:
	if view_tween:
		view_tween.kill()
	view_tween = create_tween()
	view_tween.tween_property(self, "view", to, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _focus_target() -> Vector3:
	match state:
		S.THROW, S.FLIGHT:
			return map.wave_spots[mini(wave_i, 2)]
		S.INTRO, S.READY:
			return _centroid(_allies()).lerp(map.wave_spots[mini(wave_i, 2)], 0.5)
	return _centroid(_allies())


func _update_camera(k: float) -> void:
	dist = lerpf(dist, dist_target, k)
	follow = follow.lerp(_focus_target(), k * 0.5)
	var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
	var map_t := Transform3D(Basis.looking_at(-dir, Vector3.UP), follow + dir * dist)
	var w := smoothstep(0.0, 1.0, view)
	cam.fov = lerpf(44.0, 14.0, w)
	if w <= 0.001:
		cam.global_transform = hall.odin_cam
	elif w >= 0.999:
		cam.global_transform = map_t
	else:
		var q := Quaternion(hall.odin_cam.basis.orthonormalized()).slerp(Quaternion(map_t.basis.orthonormalized()), w)
		# Bogen nach oben, damit die Fahrt über den Schalenrand gleitet
		var pos := hall.odin_cam.origin.lerp(map_t.origin, w) + Vector3(0, sin(w * PI) * 5.0, 0)
		cam.global_transform = Transform3D(Basis(q), pos)
	# In Odins Welt Dunst und Unschärfe, über der Karte klare Sicht und Tageslicht
	env.volumetric_fog_density = lerpf(0.0014, 0.0, w)
	env.ambient_light_color = Color("4a5a7a").lerp(map.AMBIENT_COLOR, w)
	env.ambient_light_energy = lerpf(0.4, map.AMBIENT_ENERGY, w)
	(cam.attributes as CameraAttributesPractical).dof_blur_amount = lerpf(0.04, 0.0, w)


# ---------------------------------------------------------------- Klang

func _build_sound() -> void:
	# Kurze Klacks (Würfel), Hiebe und dumpfe Schläge, zur Laufzeit erzeugt
	for f: float in [1650.0, 520.0, 190.0]:
		var rate := 22050
		var n := int(rate * (0.07 if f > 1000.0 else 0.16))
		var data := PackedByteArray()
		data.resize(n * 2)
		for i in n:
			var tt := float(i) / rate
			var e := exp(-tt * (75.0 if f > 1000.0 else 30.0))
			var s := (sin(TAU * f * tt) * 0.55 + sin(TAU * f * 2.71 * tt) * 0.2 + randf_range(-1, 1) * 0.4 * exp(-tt * 200.0)) * e
			data.encode_s16(i * 2, int(clampf(s, -1, 1) * 30000))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = rate
		wav.data = data
		clicks.append(wav)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)


func _sound(idx: int, volume: float, pitch_scale: float) -> void:
	for p in players:
		if not p.playing:
			p.stream = clicks[idx]
			p.volume_db = linear_to_db(clampf(volume, 0.03, 1.0)) - 5.0
			p.pitch_scale = pitch_scale
			p.play()
			return


# ---------------------------------------------------------------- Oberfläche

func _label(text: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _build_ui() -> void:
	font_title = load("res://assets/fonts/cinzel-700.woff2")
	font_text = load("res://assets/fonts/alegreya-sans-500.woff2")
	var layer := CanvasLayer.new()
	add_child(layer)
	# Titel (nur am Anfang)
	var tv := VBoxContainer.new()
	tv.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tv.position = Vector2(64, 56)
	tv.add_theme_constant_override("separation", 2)
	layer.add_child(tv)
	ui_title = tv
	var title := _label("RUNE BLÓT", font_title, 84, BONE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(title)
	var sub := _label("Wirf die Knochen. Führe dein Volk von Stadt zu Stadt.", font_text, 24, Color("cfc7b6"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(sub)
	# Aufforderung unten in der Mitte
	ui_prompt = _label("", font_text, 24, BONE)
	ui_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui_prompt.offset_bottom = -48
	layer.add_child(ui_prompt)
	# Kopfzeile im Spiel
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	ui_hud = hud
	ui_wave = _label("", font_title, 22, BONE)
	ui_wave.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui_wave.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_wave.offset_top = 28
	hud.add_child(ui_wave)
	ui_count = _label("", font_text, 22, Color("cfc7b6"))
	ui_count.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ui_count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui_count.offset_top = 28
	ui_count.offset_right = -40
	hud.add_child(ui_count)
	ui_log = RichTextLabel.new()
	ui_log.bbcode_enabled = true
	ui_log.fit_content = true
	ui_log.scroll_active = false
	ui_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_log.custom_minimum_size = Vector2(360, 0)
	ui_log.add_theme_font_override("normal_font", font_text)
	ui_log.add_theme_font_override("bold_font", load("res://assets/fonts/alegreya-sans-700.woff2"))
	ui_log.add_theme_font_size_override("normal_font_size", 20)
	ui_log.add_theme_font_size_override("bold_font_size", 20)
	ui_log.add_theme_color_override("default_color", BONE)
	ui_log.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	ui_log.add_theme_constant_override("shadow_outline_size", 6)
	ui_log.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ui_log.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui_log.offset_left = 40
	ui_log.offset_bottom = -40
	hud.add_child(ui_log)
	ui_banner = _label("", font_title, 58, GOLD)
	ui_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_banner.offset_top = 96
	ui_banner.modulate.a = 0.0
	layer.add_child(ui_banner)


# ---------------------------------------------------------------- Eingabe und Schleife

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_SPACE or e.keycode == KEY_ENTER):
		_press()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_RIGHT:
			dragging = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist_target = maxf(34.0, dist_target - 4.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist_target = minf(110.0, dist_target + 4.0)
	elif e is InputEventMouseMotion and dragging and view > 0.99:
		yaw = clampf(yaw - e.relative.x * 0.004, -0.9, 0.9)
		pitch = clampf(pitch - e.relative.y * 0.003, -1.25, -0.5)


func _physics_process(delta: float) -> void:
	for d in dice:
		if is_instance_valid(d):
			d.step(delta)
	for i in range(units.size() - 1, -1, -1):
		if units[i].gone:
			units[i].queue_free()
			units.remove_at(i)
	for u in units:
		u.tick(delta, units)
	# Runenkreise segnen eigene Krieger, die sie betreten
	for ring in rings:
		var rp: Vector3 = ring.pos
		for u in units:
			if u.alive and u.team == 0 and Vector2(u.position.x - rp.x, u.position.z - rp.z).length() < BLESS_R:
				if u.bless(ring.id, ring.bonus):
					_pop(u.position + Vector3(0, 0.95, 0), "+%d" % ring.bonus, GOLD, 0.55, 1.1)
	match state:
		S.MARCH, S.GOAL:
			march_t += delta
			leader_s = minf(leader_target, leader_s + 1.55 * delta)
			var list := _allies()
			var arrived := leader_s >= leader_target - 0.01
			for u in list:
				u.goal = _slot(u.get_meta("slot"), leader_s)
				if u.position.distance_to(u.goal) > 0.7:
					arrived = arrived and march_t > 40.0
					if verbose and march_t > 12.0 and Engine.get_physics_frames() % 240 == 0:
						print('  LATE ', u.kind, ' pos=', u.position.snapped(Vector3.ONE * 0.1), ' goal=', u.goal.snapped(Vector3.ONE * 0.1), ' mode=', u.mode, ' air=', u.airborne, ' walk=', map.is_walkable(u.position.x, u.position.z))
			if list.is_empty():
				_set_state(S.DEFEAT)
			elif arrived:
				if state == S.MARCH:
					_begin_fight()
				else:
					_banner("Die Stadt ist erreicht")
					_set_state(S.VICTORY)
		S.FIGHT:
			if _allies().is_empty():
				_banner("Dein Volk ist gefallen")
				_set_state(S.DEFEAT)
			elif _foes(wave_i).is_empty():
				_wave_cleared()
	if state != S.INTRO and Engine.get_physics_frames() % 20 == 0:
		_refresh_hud()


func _process(delta: float) -> void:
	t += delta
	_update_camera(minf(1.0, delta * 5.0))
	hall.animate(t)
	if ui_prompt.visible:
		ui_prompt.modulate.a = 0.65 + sin(t * 2.6) * 0.35
	if auto and state in [S.INTRO, S.READY]:
		_press()


# ---------------------------------------------------------------- Testhilfen
# godot -- --shot=/pfad.png --shot-time=6 [--shot-view=1] [--odin-pose=release]
# godot --headless -- --auto --speed=4 --log --quit-at-end
func _read_args() -> void:
	var shot := ""
	var secs := 6.0
	var v := -1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--shot-time="):
			secs = float(a.substr(12))
		elif a.begins_with("--shot-view="):
			v = float(a.substr(12))
		elif a.begins_with("--odin-pose="):
			hall.debug_pose(a.substr(12))
		elif a.begins_with("--speed="):
			Engine.time_scale = float(a.substr(8))
		elif a == "--auto":
			auto = true
		elif a == "--log":
			verbose = true
		elif a == "--quit-at-end":
			quit_at_end = true
	if v >= 0.0:
		view = v
	if shot != "":
		await get_tree().create_timer(secs).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()
