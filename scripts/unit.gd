class_name Unit
extends Node3D
## Eine Spielfigur: marschiert, kämpft selbstständig, stirbt sichtbar.
## Modell und Animationen kommen aus CharFactory (falls vorhanden), sonst ein starres Platzhalter-Modell.

signal died(unit: Unit)
signal hit_landed(unit: Unit, target: Unit, dmg: int)

const STATS := {
	"warrior": {"hp": 22, "atk": 3, "reach": 0.8, "cd": 0.95, "speed": 1.7, "h": 0.75},
	"spearman": {"hp": 19, "atk": 3, "reach": 1.15, "cd": 1.05, "speed": 1.7, "h": 0.75},
	"archer": {"hp": 13, "atk": 2, "reach": 5.5, "cd": 1.5, "speed": 1.7, "h": 0.75, "ranged": "shoot"},
	"mage": {"hp": 13, "atk": 4, "reach": 4.5, "cd": 2.2, "speed": 1.6, "h": 0.78, "ranged": "cast"},
	"saxon": {"hp": 21, "atk": 2, "reach": 0.8, "cd": 1.05, "speed": 1.55, "h": 0.75},
	"brute": {"hp": 60, "atk": 5, "reach": 1.0, "cd": 1.7, "speed": 1.2, "h": 0.92},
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
var atk_mult := 1.0
var shield := 0
var base_cd := 1.0
var base_scale := 1.0
var gone := false # vom Spiel zu entfernen
var stuck_t := 0.0
# Raubzug: Posten halten, fliehen, ertrinken, Eigenschaften
static var corpses: Array[Vector3] = [] # liegengebliebene Tote bremsen, wo sie sich häufen
var post := Vector3.ZERO
var leash := 0.0 # > 0: hält die Stellung um den Posten
var hold_t := 0.0 # Restdauer eines Banner-Befehls
var flee_t := 0.0
var flee_from := Vector3.ZERO
var floor_hp := -999 # der Jarl fällt nicht, bevor seine nächste Phase begonnen hat
var drown_t := 0.0
var drowned := false
var awake := true
var lucky := false # überlebt den ersten tödlichen Treffer
var bloodthirst := false
var berserk := false
var unit_name := ""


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
	base_cd = st.cd
	speed = st.speed
	ranged = st.get("ranged", "")
	model = CharFactory.make(k)
	base_scale = float(st.h)
	model.scale = Vector3.ONE * base_scale
	anim = model.get_node_or_null("Anim")
	for clip: String in ["attack", "shoot", "cast"]:
		hit_times[clip] = CharFactory.hit_time(k, clip)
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
	# Wasser tötet: wer hineingestoßen wird und nicht schnell herauskommt, ertrinkt
	if not airborne and map.height_at(position.x, position.z) < -0.15:
		drown_t += delta
		if drown_t > (0.6 if team == 1 else 1.6):
			drowned = true
			hp = 0
			_die(Vector3.ZERO, 0.3)
			return
	else:
		drown_t = 0.0
	if hold_t > 0.0:
		hold_t -= delta
		if hold_t <= 0.0:
			leash = 0.0
	if flee_t > 0.0:
		# In Furcht: rennt vom Schrecken weg
		flee_t -= delta
		var away := position - flee_from
		away.y = 0
		away = away.normalized() if away.length() > 0.05 else Vector3.RIGHT
		moving = _move_toward(position + away * 2.0, delta, speed * 1.5, 0.05)
	else:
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
	# Treffer: kurz gestaucht und breit
	model.scale = Vector3(1.0 + flash * 0.25, 1.0 - flash * 0.2, 1.0 + flash * 0.25) * base_scale


func _move_toward(p: Vector3, delta: float, spd: float, stop: float) -> bool:
	var d := Vector3(p.x - position.x, 0, p.z - position.z)
	var dist := d.length()
	if dist <= stop:
		return false
	var heap := 0
	for c in corpses:
		if absf(c.x - position.x) < 0.7 and absf(c.z - position.z) < 0.7:
			heap += 1
	if heap >= 3:
		spd *= 0.65
	var step := d / dist * minf(spd * delta, dist)
	var nx := position.x + step.x
	var nz := position.z + step.z
	# Wer ins Wasser gestoßen wurde, darf frei zurück an Land
	# Festgefahrene drängen sich an Pfählen und Felsen vorbei, aber nie ins Wasser
	var dry: bool = map.terrain_height(nx, nz) >= 0.04 or map.on_bridge(nx, nz)
	if map.is_walkable(nx, nz) or not map.is_walkable(position.x, position.z) or (stuck_t > 0.4 and dry):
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
				if leash > 0.0 and u.position.distance_to(post) > leash + reach:
					continue
				var dd := position.distance_squared_to(u.position)
				if dd < bd:
					bd = dd
					best = u
		target = best
	if target == null:
		if leash > 0.0 and attack_t < 0.0:
			# Niemand in Reichweite des Postens: zurück an den Platz
			var back := _move_toward(post, delta, speed * 1.3, 0.15)
			if not back:
				_play("idle")
			return back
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
			var dmg := int(round((atk + atk_bonus) * atk_mult * (1.5 if berserk and hp * 2 < max_hp else 1.0)))
			target.take_hit(dmg, position, 2.2 if kind == "brute" else 1.0)
			hit_landed.emit(self, target, dmg)
		return false
	if dist > reach:
		if leash > 0.0 and ranged == "" and position.distance_to(post) > leash:
			target = null
			return _move_toward(post, delta, speed * 1.3, 0.15)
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
	# Wer die Stellung hält, steckt weniger ein; wer flieht, mehr
	if hold_t > 0.0 and dmg < 900:
		dmg = int(ceil(dmg * 0.7))
	if flee_t > 0.0:
		dmg = int(ceil(dmg * 1.5))
	# Ein Schild (Rune) fängt Schaden zuerst ab
	var absorbed := mini(shield, dmg)
	shield -= absorbed
	hp = maxi(hp - (dmg - absorbed), floor_hp if dmg < 900 else -1)
	flash = 1.0
	var away := position - from
	away.y = 0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	awake = true
	if hp <= 0 and lucky:
		# Glückskind: der erste tödliche Treffer geht daneben
		lucky = false
		hp = 1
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


func reset_buffs() -> void:
	atk_mult = 1.0
	atk_bonus = 0
	shield = 0
	cd = base_cd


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
	# Tote bleiben liegen, wo sie fielen. Nur das Meer nimmt sie.
	if not airborne and map.height_at(position.x, position.z) < -0.1:
		position.y -= delta * 0.3
		if dead_t > 5.0:
			gone = true
