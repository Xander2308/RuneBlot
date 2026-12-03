class_name Unit
extends Node3D
## Eine Spielfigur: marschiert, kämpft selbstständig, stirbt sichtbar.
## Modell und Animationen kommen aus CharFactory (falls vorhanden), sonst ein starres Platzhalter-Modell.

signal died(unit: Unit)
signal hit_landed(unit: Unit, target: Unit, dmg: int)

const STATS := {
	"warrior": {"hp": 14, "atk": 3, "reach": 0.8, "cd": 0.95, "speed": 1.7, "h": 0.75},
	"spearman": {"hp": 12, "atk": 3, "reach": 1.15, "cd": 1.05, "speed": 1.7, "h": 0.75},
	"archer": {"hp": 8, "atk": 2, "reach": 5.5, "cd": 1.5, "speed": 1.7, "h": 0.75, "ranged": "shoot"},
	"mage": {"hp": 8, "atk": 4, "reach": 4.5, "cd": 2.2, "speed": 1.6, "h": 0.78, "ranged": "cast"},
	"saxon": {"hp": 10, "atk": 2, "reach": 0.8, "cd": 1.05, "speed": 1.55, "h": 0.75},
	"brute": {"hp": 30, "atk": 5, "reach": 1.0, "cd": 1.7, "speed": 1.2, "h": 0.92},
}
const GRAVITY := 22.0

var kind := "warrior"
var team := 0
var hp := 10
var max_hp := 10
var atk := 2
var atk_bonus := 0
var reach := 0.8
var cd := 1.0
var speed := 1.6
var ranged := ""
var map: Node3D
var model: Node3D
var anim: AnimationPlayer
var hit_times := {}

var mode := "idle" # idle, march, fight, dead
var goal := Vector3.ZERO
var target: Unit
var alive := true
var cool := 0.0
var attack_t := -1.0
var retarget_t := 0.0
var knock := Vector3.ZERO
var airborne := false
var facing := 0.0
var bob := 0.0
var lunge := 0.0
var flash := 0.0
var dead_t := 0.0
var blessed_by := {}
var base_scale := 1.0
var gone := false # vom Spiel zu entfernen
var stuck_t := 0.0


func setup(k: String, t: int, m: Node3D) -> void:
	kind = k
	team = t
	map = m
	var st: Dictionary = STATS[k]
	hp = st.hp
	max_hp = st.hp
	atk = st.atk
	reach = st.reach
	cd = st.cd
	speed = st.speed
	ranged = st.get("ranged", "")
	if ResourceLoader.exists("res://scripts/char_factory.gd"):
		var factory: GDScript = load("res://scripts/char_factory.gd")
		model = factory.call("make", k)
		base_scale = float(st.h)
		model.scale = Vector3.ONE * base_scale
		anim = model.get_node_or_null("Anim")
		for clip: String in ["attack", "shoot", "cast"]:
			hit_times[clip] = float(factory.call("hit_time", k, clip))
	else:
		var scene: PackedScene = load("res://assets/models/battle/%s.glb" % k)
		model = scene.instantiate()
		_lit_material(model)
	add_child(model)
	cool = randf() * 0.5
	bob = randf() * TAU


func _lit_material(n: Node) -> void:
	for c in n.get_children():
		_lit_material(c)
	if n is MeshInstance3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.92
		(n as MeshInstance3D).material_override = m


func _play(clip: String, restart := false) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	if restart or anim.current_animation != clip:
		if restart:
			anim.stop()
		anim.play(clip, 0.15)


func set_mode(m: String) -> void:
	if not alive:
		return
	mode = m


func tick(delta: float, units: Array[Unit]) -> void:
	flash = maxf(0.0, flash - delta * 5.0)
	lunge = maxf(0.0, lunge - delta * 4.0)
	if not alive:
		_tick_dead(delta)
		return
	cool -= delta
	var moving := false
	# Rückstoß (Würfelaufprall, schwere Treffer)
	if knock.length() > 0.05 or airborne:
		position += knock * delta
		if airborne:
			knock.y -= GRAVITY * delta
			var gy := maxf(map.height_at(position.x, position.z), 0.0)
			if position.y <= gy:
				position.y = gy
				airborne = false
				knock = Vector3.ZERO
		else:
			knock = knock.move_toward(Vector3.ZERO, delta * 9.0)
	match mode:
		"march":
			moving = _move_toward(goal, delta, speed, 0.08)
			if not moving:
				_play("idle")
		"fight":
			moving = _tick_fight(delta, units)
		_:
			_play("idle")
	_separate(delta, units)
	if not airborne:
		var h: float = map.height_at(position.x, position.z)
		position.y = lerpf(position.y, maxf(h, 0.0), minf(1.0, delta * 14.0))
	rotation.y = lerp_angle(rotation.y, facing, minf(1.0, delta * 10.0))
	# Ohne Animationen: einfaches Wippen und Vorstoßen, damit Leben drin ist
	if anim == null:
		bob += delta * (11.0 if moving else 2.5)
		model.position.y = absf(sin(bob)) * (0.07 if moving else 0.015)
		model.position.z = sin(lunge * PI) * 0.25
		model.rotation.x = sin(lunge * PI) * 0.35
	var s := 1.0 + flash * 0.18
	model.scale = Vector3.ONE * base_scale * s


func _move_toward(p: Vector3, delta: float, spd: float, stop: float) -> bool:
	var d := Vector3(p.x - position.x, 0, p.z - position.z)
	var dist := d.length()
	if dist <= stop:
		return false
	var step := d / dist * minf(spd * delta, dist)
	var nx := position.x + step.x
	var nz := position.z + step.z
	# Wer ins Wasser gestoßen wurde, darf frei zurück an Land
	if map.is_walkable(nx, nz) or not map.is_walkable(position.x, position.z) or stuck_t > 0.4:
		position.x = nx
		position.z = nz
		stuck_t = maxf(0.0, stuck_t - delta)
	elif map.is_walkable(nx, position.z):
		position.x = nx
		stuck_t += delta * 0.5
	elif map.is_walkable(position.x, nz):
		position.z = nz
		stuck_t += delta * 0.5
	else:
		stuck_t += delta # festgefahren: gleich einfach durchgehen
	facing = atan2(d.x, d.z)
	_play("run" if spd > 2.0 else "walk")
	return true


func _tick_fight(delta: float, units: Array[Unit]) -> bool:
	retarget_t -= delta
	if target == null or not is_instance_valid(target) or not target.alive or retarget_t <= 0.0:
		retarget_t = 0.4
		var best: Unit = null
		var bd := 1e9
		for u in units:
			if u.alive and u.team != team:
				var dd := position.distance_squared_to(u.position)
				if dd < bd:
					bd = dd
					best = u
		target = best
	if target == null:
		_play("idle")
		return false
	var to := target.position - position
	to.y = 0
	var dist := to.length()
	# Laufender Angriff: Treffer landet zum Trefferzeitpunkt der Animation
	if attack_t >= 0.0:
		attack_t -= delta
		facing = atan2(to.x, to.z)
		if attack_t < 0.0 and target.alive and (ranged != "" or dist < reach * 1.6):
			var dmg := atk + atk_bonus
			target.take_hit(dmg, position, 2.2 if kind == "brute" else 1.0)
			hit_landed.emit(self, target, dmg)
		return false
	if dist > reach:
		return _move_toward(target.position, delta, speed * 1.35, reach * 0.85)
	facing = atan2(to.x, to.z)
	if cool <= 0.0:
		cool = cd * randf_range(0.9, 1.15)
		var clip := ranged if ranged != "" and anim != null and anim.has_animation(ranged) else "attack"
		_play(clip, true)
		attack_t = float(hit_times.get(clip, 0.35))
		lunge = 1.0
		if ranged != "":
			# Geschoss löst sich zum Trefferzeitpunkt der Animation und fliegt kurz
			_shoot(target, attack_t)
			attack_t += 0.18
	elif anim != null and not anim.is_playing():
		_play("idle")
	return false


func _shoot(t: Unit, delay: float) -> void:
	# Pfeil bzw. Runenblitz als kleines Geschoss
	var p := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 0.03, 0.32) if ranged == "shoot" else Vector3(0.1, 0.1, 0.1)
	p.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("e9dfc8") if ranged == "shoot" else Color("6fe0ff")
	if ranged == "cast":
		m.emission_enabled = true
		m.emission = Color("6fe0ff")
		m.emission_energy_multiplier = 3.0
	p.material_override = m
	p.visible = false
	get_parent().add_child(p)
	var from := position + Vector3(0, 0.5, 0)
	var to := t.position + Vector3(0, 0.4, 0)
	p.position = from
	p.look_at_from_position(from, to, Vector3.UP)
	var tw := p.create_tween()
	tw.tween_interval(maxf(0.0, delay))
	tw.tween_callback(func() -> void: p.visible = true)
	tw.tween_property(p, "position", to, 0.18)
	tw.tween_callback(p.queue_free)


func _separate(delta: float, units: Array[Unit]) -> void:
	for u in units:
		if u == self or not u.alive:
			continue
		var d := position - u.position
		d.y = 0
		var l := d.length()
		if l < 0.36 and l > 0.001:
			var push := d / l * (0.36 - l) * 6.0 * delta
			if map.is_walkable(position.x + push.x, position.z + push.z):
				position += push


func take_hit(dmg: int, from: Vector3, force := 1.0) -> void:
	if not alive:
		return
	hp -= dmg
	flash = 1.0
	var away := position - from
	away.y = 0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	if hp <= 0:
		_die(away, force)
	else:
		knock += away * 1.6 * force
		if anim != null and anim.has_animation("hit") and attack_t < 0.0:
			_play("hit", true)
			anim.queue("idle")


func fling(from: Vector3, power: float) -> void:
	## Wird vom Würfelaufprall weggeschleudert (ohne zu sterben)
	if not alive:
		return
	var away := position - from
	away.y = 0
	away = away.normalized() if away.length() > 0.01 else Vector3.RIGHT
	knock = away * power + Vector3(0, power * 1.1, 0)
	airborne = true


func bless(source_id: int, bonus: int) -> bool:
	if not alive or blessed_by.has(source_id):
		return false
	blessed_by[source_id] = true
	atk_bonus += bonus
	flash = 1.0
	return true


func _die(away: Vector3, force: float) -> void:
	alive = false
	mode = "dead"
	attack_t = -1.0
	knock = away * 2.6 * force + Vector3(0, 3.2 * force, 0)
	airborne = true
	if anim != null and anim.has_animation("death"):
		_play("death", true)
	died.emit(self)


func _tick_dead(delta: float) -> void:
	dead_t += delta
	if airborne:
		position += knock * delta
		knock.y -= GRAVITY * delta
		if anim == null:
			model.rotation.x = minf(model.rotation.x + delta * 9.0, PI / 2)
		var gy := maxf(map.height_at(position.x, position.z), -0.4)
		if position.y <= gy:
			position.y = gy
			airborne = false
	elif anim == null:
		model.rotation.x = lerpf(model.rotation.x, PI / 2, minf(1.0, delta * 12.0))
		model.position.y = 0.08
	# Gefallene versinken nach einer Weile im Boden
	if dead_t > 7.0:
		position.y -= delta * 0.25
		if dead_t > 10.0:
			gone = true
