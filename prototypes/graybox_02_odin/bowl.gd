class_name Bowl
extends SubViewportContainer
## Odin's wooden bowl: own little 3D world with real physics (runs at normal speed while
## the battle is in slow motion). throw() drops the bag; `settled` delivers the readings.

signal settled(readings: Dictionary)

const RADIUS := 0.8
const WALL_H := 0.5
const SETTLE_LIN := 0.12
const SETTLE_ANG := 0.5
const SETTLE_HOLD := 0.3
const FORCE_READ := 2.5
const BONE_HALF := 0.14  ## half length of the bone's inner segment (capsule h 0.4, r 0.06)
const C_WOOD := Color(0.45, 0.3, 0.18)

var viewport: SubViewport
var die: RigidBody3D
var bone_a: RigidBody3D
var bone_b: RigidBody3D
var coin: RigidBody3D
var rune: RigidBody3D
var _pieces: Array[RigidBody3D] = []
var _labels := {}
var _sum_label: Label3D
var _rolling := false
var _t := 0.0
var _still := 0.0

func _ready() -> void:
	stretch = true
	custom_minimum_size = Vector2(420, 420)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.size = Vector2i(420, 420)
	add_child(viewport)
	_build_world()
	_freeze(true)

func _build_world() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.35, 1.75)
	cam.fov = 42
	viewport.add_child(cam)
	cam.look_at(Vector3(0, 0, 0.05))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	sun.shadow_enabled = true
	viewport.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.7, 0.65)
	env.environment.ambient_light_energy = 0.7
	viewport.add_child(env)
	# floor (disc) + ring of walls; invisible tall walls keep pieces inside
	var floor_body := StaticBody3D.new()
	var fs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = RADIUS
	cyl.height = 0.2
	fs.shape = cyl
	fs.position.y = -0.1
	floor_body.add_child(fs)
	var fm := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = RADIUS
	cm.bottom_radius = RADIUS * 0.85
	cm.height = 0.2
	cm.material = _mat(C_WOOD)
	fm.mesh = cm
	fm.position.y = -0.1
	floor_body.add_child(fm)
	viewport.add_child(floor_body)
	var seg := 20
	for k in seg:
		var a := TAU * k / seg
		var wall := StaticBody3D.new()
		var ws := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var w := TAU * RADIUS / seg * 1.08
		bs.size = Vector3(w, 2.0, 0.12)
		ws.shape = bs
		ws.position.y = 1.0
		wall.add_child(ws)
		var wm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, WALL_H, 0.12)
		bm.material = _mat(C_WOOD.lightened(0.1))
		wm.mesh = bm
		wm.position.y = WALL_H / 2.0
		wall.add_child(wm)
		wall.position = Vector3(sin(a), 0, cos(a)) * (RADIUS + 0.06)
		wall.rotation.y = a
		viewport.add_child(wall)
	die = _piece(BoxShape3D.new(), Vector3(0.22, 0.22, 0.22), 0.3, Color(0.92, 0.9, 0.85), "box")
	bone_a = _piece(CapsuleShape3D.new(), Vector3(0.06, 0.4, 0), 0.1, Color(0.95, 0.93, 0.86), "capsule")
	bone_b = _piece(CapsuleShape3D.new(), Vector3(0.06, 0.4, 0), 0.1, Color(0.95, 0.93, 0.86), "capsule")
	coin = _piece(CylinderShape3D.new(), Vector3(0.12, 0.03, 0), 0.05, Color(0.85, 0.68, 0.25), "cylinder")
	rune = _piece(BoxShape3D.new(), Vector3(0.4, 0.08, 0.08), 0.15, Color(0.55, 0.42, 0.3), "box")
	_pip_marks()
	_sum_label = Label3D.new()
	_sum_label.position = Vector3(0, 0.12, RADIUS * 0.75)
	_sum_label.font_size = 64
	_sum_label.pixel_size = 0.0028
	_sum_label.no_depth_test = true
	_sum_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sum_label.modulate = Color(1, 0.92, 0.6)
	_sum_label.outline_size = 12
	viewport.add_child(_sum_label)

func _piece(shape: Shape3D, dims: Vector3, mass: float, color: Color, kind: String) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.mass = mass
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.25
	pm.friction = 0.7
	rb.physics_material_override = pm
	rb.continuous_cd = true
	rb.linear_damp = 0.6
	rb.angular_damp = 2.0
	var cs := CollisionShape3D.new()
	var mi := MeshInstance3D.new()
	match kind:
		"box":
			(shape as BoxShape3D).size = dims
			var bm := BoxMesh.new()
			bm.size = dims
			mi.mesh = bm
		"capsule":
			# collision is a flat-ish box so a bone settles instead of rolling forever
			shape = BoxShape3D.new()
			(shape as BoxShape3D).size = Vector3(dims.x * 2.0, dims.y, dims.x * 1.5)
			var cm := CapsuleMesh.new()
			cm.radius = dims.x
			cm.height = dims.y
			mi.mesh = cm
			cs.rotation.z = PI / 2  # bone lies along local X
			mi.rotation.z = PI / 2
		"cylinder":
			(shape as CylinderShape3D).radius = dims.x
			(shape as CylinderShape3D).height = dims.y
			var yc := CylinderMesh.new()
			yc.top_radius = dims.x
			yc.bottom_radius = dims.x
			yc.height = dims.y
			mi.mesh = yc
	cs.shape = shape
	mi.material_override = _mat(color)
	rb.add_child(cs)
	rb.add_child(mi)
	viewport.add_child(rb)
	_pieces.append(rb)
	var l := Label3D.new()
	l.font_size = 48
	l.pixel_size = 0.0022
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.visible = false
	viewport.add_child(l)
	_labels[rb] = l
	return rb

## Small marks so faces are readable: die pips as numbers, coin heads dot, rune letters.
func _pip_marks() -> void:
	var faces := {Vector3.UP: "1", Vector3.DOWN: "6", Vector3.RIGHT: "2", Vector3.LEFT: "5", Vector3.BACK: "3", Vector3.FORWARD: "4"}
	for n in faces:
		var l := Label3D.new()
		l.text = faces[n]
		l.font_size = 40
		l.pixel_size = 0.003
		l.modulate = Color(0.1, 0.1, 0.1)
		l.position = n * 0.112
		l.basis = Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD)
		die.add_child(l)
	var runes := {Vector3.UP: "ᚦ", Vector3.BACK: "ᛋ", Vector3.DOWN: "ᛉ", Vector3.FORWARD: "ᛁ"}
	for n in runes:
		var l := Label3D.new()
		l.text = runes[n]
		l.font_size = 40
		l.pixel_size = 0.003
		l.modulate = Color(0.95, 0.85, 0.5)
		l.position = n * 0.042
		l.basis = Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD)
		rune.add_child(l)
	var head := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.06
	hm.bottom_radius = 0.06
	hm.height = 0.005
	hm.material = _mat(Color(0.5, 0.3, 0.05))
	head.mesh = hm
	head.position.y = 0.016
	coin.add_child(head)

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m

func _freeze(on: bool) -> void:
	for p in _pieces:
		p.freeze = on

## Pieces lie calmly in the bowl (shown the moment Odin's view opens).
func rest_pose() -> void:
	stop()
	var spots := [Vector3(-0.25, 0.12, 0.1), Vector3(0.05, 0.07, -0.25), Vector3(0.12, 0.07, -0.05), Vector3(0.3, 0.03, 0.2), Vector3(-0.05, 0.05, 0.3)]
	var order := [die, bone_a, bone_b, coin, rune]
	for k in order.size():
		order[k].position = spots[k]
		order[k].rotation = Vector3(0, k * 0.9, 0)
		order[k].linear_velocity = Vector3.ZERO
		order[k].angular_velocity = Vector3.ZERO

func throw(seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	hide_labels()
	_freeze(false)
	for p in _pieces:
		p.position = Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(0.8, 1.2), rng.randf_range(-0.25, 0.25))
		p.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		p.linear_velocity = Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-2.5, -1.0), rng.randf_range(-0.8, 0.8))
		p.angular_velocity = Vector3(rng.randf_range(-15, 15), rng.randf_range(-15, 15), rng.randf_range(-15, 15))
		p.sleeping = false
	_rolling = true
	_t = 0.0
	_still = 0.0

## Abort a roll (mode closed / restart): pieces freeze, no `settled` follows.
func stop() -> void:
	_rolling = false
	_freeze(true)
	hide_labels()

func is_rolling() -> bool:
	return _rolling

func _physics_process(delta: float) -> void:
	if not _rolling:
		return
	_t += delta
	var still := true
	for p in _pieces:
		if p.linear_velocity.length() > SETTLE_LIN or p.angular_velocity.length() > SETTLE_ANG:
			still = false
			break
	_still = _still + delta if still else 0.0
	if _still >= SETTLE_HOLD or _t >= FORCE_READ:
		_rolling = false
		_put_back_outside()
		_freeze(true)
		settled.emit(readings())

func _put_back_outside() -> void:
	for p in _pieces:
		var h := Vector2(p.position.x, p.position.z)
		if h.length() > RADIUS - 0.05 or p.position.y < -0.2 or p.position.y > 1.5:
			p.position = Vector3(0, 0.15, 0)

func all_pieces_inside() -> bool:
	for p in _pieces:
		if Vector2(p.position.x, p.position.z).length() > RADIUS or p.position.y < -0.2:
			return false
	return true

func readings() -> Dictionary:
	return {
		"die": read_die(die.global_transform.basis),
		"bones": read_bones(bone_a.global_transform, bone_b.global_transform),
		"coin": read_coin(coin.global_transform.basis),
		"rune": read_rune(rune.global_transform.basis),
	}

## Show the combo right at the pieces + the sum under the bowl.
func show_combo(r: Dictionary, combo: Dictionary) -> void:
	_label(die, str(r.die))
	if int(combo.multiplier) > 1:
		_label(bone_a, "×%d" % combo.multiplier)
	if r.coin:
		_label(coin, "Reichweite +")
	_label(rune, BagRules.RUNE_NAMES[r.rune])
	_sum_label.text = "Bonus %d" % roundi(combo.bonus)
	_sum_label.visible = true
	_pop(_sum_label, 0.25)

## Numbers pop up with a little overshoot.
func _pop(l: Label3D, delay := 0.0) -> void:
	l.scale = Vector3.ONE * 0.01
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(l, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func hide_labels() -> void:
	for l in _labels.values():
		l.visible = false
	if _sum_label:
		_sum_label.visible = false

func _label(p: RigidBody3D, text: String) -> void:
	var l: Label3D = _labels[p]
	l.text = text
	l.position = p.position + Vector3(0, 0.18, 0)
	l.visible = true
	_pop(l)

static func _up_local(b: Basis) -> Vector3:
	return (b.orthonormalized().inverse() * Vector3.UP)

static func read_die(b: Basis) -> int:
	var u := _up_local(b)
	var faces := [[Vector3.UP, 1], [Vector3.DOWN, 6], [Vector3.RIGHT, 2], [Vector3.LEFT, 5], [Vector3.BACK, 3], [Vector3.FORWARD, 4]]
	var best := 1
	var best_d := -INF
	for f in faces:
		var d: float = u.dot(f[0])
		if d > best_d:
			best_d = d
			best = f[1]
	return best

static func read_coin(b: Basis) -> bool:
	return _up_local(b).y >= 0.0

static func read_rune(b: Basis) -> int:
	var u := _up_local(b)
	var faces := [[Vector3.UP, 0], [Vector3.BACK, 1], [Vector3.DOWN, 2], [Vector3.FORWARD, 3]]
	var best := 0
	var best_d := -INF
	for f in faces:
		var d: float = u.dot(f[0])
		if d > best_d:
			best_d = d
			best = f[1]
	return best

## 0 apart, 1 touching, 2 stacked.
static func read_bones(a: Transform3D, b: Transform3D) -> int:
	var a0 := a * Vector3(-BONE_HALF, 0, 0)
	var a1 := a * Vector3(BONE_HALF, 0, 0)
	var b0 := b * Vector3(-BONE_HALF, 0, 0)
	var b1 := b * Vector3(BONE_HALF, 0, 0)
	var pts := Geometry3D.get_closest_points_between_segments(a0, a1, b0, b1)
	var pa: Vector3 = pts[0]
	var pb: Vector3 = pts[1]
	var horiz := Vector2(pa.x - pb.x, pa.z - pb.z).length()
	if absf(a.origin.y - b.origin.y) > 0.07 and horiz < 0.25:
		return 2
	if pa.distance_to(pb) < 0.2:
		return 1
	return 0
