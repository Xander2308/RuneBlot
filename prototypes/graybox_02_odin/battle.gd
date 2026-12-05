class_name Battle
extends Node3D
## Graybox 2 – Odin-Moment. Fixed battlefield, auto-battle, Gunst, Odin mode.

signal ended(victory: bool)
signal wave_started(n: int)
signal impact(strength: float)   ## heavy blows, lightning, fire: the camera may shake

const TROOP := [
	["leader", TroopMember.Role.LEADER, Vector3(-7, 0, 0)],
	["shield", TroopMember.Role.SHIELD, Vector3(-6.5, 0, -1.8)],
	["shield", TroopMember.Role.SHIELD, Vector3(-6.5, 0, 1.8)],
	["warrior", TroopMember.Role.WARRIOR, Vector3(-7.5, 0, -3.4)],
	["warrior", TroopMember.Role.WARRIOR, Vector3(-7.5, 0, 3.4)],
	["mage", TroopMember.Role.MAGE, Vector3(-10, 0, 0)],
	["archer", TroopMember.Role.ARCHER, Vector3(-10.5, 0, -2.2)],
	["archer", TroopMember.Role.ARCHER, Vector3(-10.5, 0, 2.2)],
]
const ENEMIES := [
	["grunt", Vector3(7, 0, -3.6)],
	["grunt", Vector3(7, 0, -1.8)],
	["grunt", Vector3(7, 0, 1.8)],
	["grunt", Vector3(7, 0, 3.6)],
	["grunt", Vector3(6.5, 0, 0.0)],
	["enemy_archer", Vector3(10.5, 0, -2.0)],
	["enemy_archer", Vector3(10.5, 0, 2.0)],
]
const ARENA := Vector2(32, 20)

@export var seed := 1
@export var start_delay := -1.0  ## < 0: use BattleTuning.start_delay
@export var auto_start := true
@export var with_ui := false  ## battle.tscn: true (Odin mode, bowl, FX, HUD, input)
@export var standalone := true  ## false: fights on someone else's ground (island ambush) – no arena, camera or menu keys

## Who fights where (absolute positions). Defaults: the Graybox-2 battlefield.
var troop_spec: Array = TROOP
var enemy_spec: Array = ENEMIES
var berserker_at: Variant = Vector3(8.5, 0, 0)  ## null: no berserker
var gunst_start := -1.0  ## < 0: BattleTuning.gunst_start
var ground: Callable  ## (x, z) -> height of the ground figures stand on; empty: flat at 0
## Reinforcements: [[enemy_spec, berserker_at or null], …]; the next one comes when the enemies
## are down to wave_at fighters. The fight is only won when every wave is beaten.
var waves: Array = []
var mechanics := false  ## unit mechanics package A (Skjaldborg, fire arrows, berserksgangr, Odin's spear)
var fire_interval := BattleTuning.fire_interval
var fire_zone: FireZone
var _next_fire := -1.0
var _dedicated_done := false
var galdr_interval := BattleTuning.galdr_interval
var _next_galdr := {}   ## mage → fight time of its next rune circle
var _later: Array = []   ## [battle clock, Callable] – things that happen a little later in fight time
var _hitstop := 0.0
var enemy_hp_mult := 1.0      ## the island's raiders are tougher than the Graybox-2 test field
var enemy_damage_mult := 1.0
var personal_space := 0.0  ## m fighters keep from their own side (0: off, the Graybox-2 field)
var wave_at := 2
var wave := 0

var world_speed := 1.0
var clock := 0.0
var started := false
var is_over := false
var gunst := Gunst.new()
var berserker: Berserker
var _units: Array[CombatUnit] = []
var _unit_root: Node3D
var _since_ready := 0.0
var odin: OdinMode
var bowl: Bowl
var fx: OdinFx
var hud: BattleHud
var cam_rig: BattleCamera

func _ready() -> void:
	if standalone:
		_build_arena()
	_unit_root = Node3D.new()
	add_child(_unit_root)
	restart()
	if with_ui:
		_build_ui()

func _build_ui() -> void:
	fx = OdinFx.new()
	add_child(fx)
	bowl = Bowl.new()
	odin = OdinMode.new()
	add_child(odin)
	hud = BattleHud.new()
	add_child(hud)
	hud.setup(self, odin, bowl)
	hud.visible = true  # carved HUD (U hides it for clean look shots)
	odin.setup(self, bowl)
	odin.state_changed.connect(func(st): fx.set_active(st != OdinMode.State.IDLE))
	if cam_rig:
		odin.state_changed.connect(func(st): if st == OdinMode.State.IDLE: cam_rig.back_home())
		odin.entered.connect(cam_rig.focus)
	odin.released.connect(show_power_fx)
	ended.connect(func(v): hud.show_banner(v))

## N: restart everything, also mid-Odin.
func full_restart() -> void:
	if odin:
		odin._close()
	restart()
	if fx:
		fx.set_active(false, true)
	if cam_rig:
		cam_rig.snap_home()
	if hud:
		hud.hide_banner()

func _unhandled_input(event: InputEvent) -> void:
	if not with_ui:
		return
	if not standalone:
		if event.is_action_pressed("odin"):
			odin.handle_space()
		elif event.is_action_pressed("mode_1"):
			odin.handle_power_key(OdinMode.BLITZ)
		elif event.is_action_pressed("mode_2"):
			odin.handle_power_key(OdinMode.ROOTS)
		elif event.is_action_pressed("mode_3"):
			odin.handle_power_key(OdinMode.VALKYRIE)
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("restart"):
		full_restart()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_U:
		hud.visible = not hud.visible
	elif event.is_action_pressed("back"):
		get_tree().change_scene_to_file("res://prototypes/launcher/launcher.tscn")
	elif event.is_action_pressed("odin"):
		odin.handle_space()
	elif event.is_action_pressed("mode_1"):
		odin.handle_power_key(OdinMode.BLITZ)
	elif event.is_action_pressed("mode_2"):
		odin.handle_power_key(OdinMode.ROOTS)
	elif event.is_action_pressed("mode_3"):
		odin.handle_power_key(OdinMode.VALKYRIE)

## Short graybox flash where a power lands.
## A sound in the fight's world (only with the UI: the balance sims stay silent and fast).
func sfx(n: String, at: Variant = null, db := 0.0) -> void:
	if with_ui:
		Sfx.play(n, at, self, db)

func show_power_fx(power: int, at: Vector3) -> void:
	impact.emit(0.8 if power == OdinMode.BLITZ else 0.3)
	var g := Vector3(at.x, ground_y(at.x, at.z), at.z)
	sfx("lightning" if power == OdinMode.BLITZ else ("roots" if power == OdinMode.ROOTS else "valkyrie"), g)
	match power:
		OdinMode.BLITZ:
			_fx_lightning(g)
		OdinMode.ROOTS:
			_fx_roots(g)
		_:
			_fx_valkyrie(g)

func _glow_mat(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

## A soft disc on the ground, brightest at the middle, fading at the rim.
func _radial_mat(c: Color, strength: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec3 tint : source_color;
uniform float strength = 0.5;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float rim = smoothstep(0.75, 0.92, r) * (1.0 - smoothstep(0.92, 1.0, r));
	ALBEDO = tint;
	ALPHA = ((1.0 - smoothstep(0.0, 1.0, r)) * 0.35 + rim) * strength;
}
"""
	sm.set_shader_parameter("tint", c)
	sm.set_shader_parameter("strength", strength)
	return sm

## Thor's lightning: a jagged bolt from the sky, a white flash, then it fades.
func _fx_lightning(g: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = g
	var m := _glow_mat(Color(0.8, 0.9, 1.0), 6.0)
	var rng := RandomNumberGenerator.new()
	var p := Vector3(rng.randf_range(-1.5, 1.5), 16.0, rng.randf_range(-1.5, 1.5))
	for k in 9:   # the main bolt, segment by segment down to the target
		var q := Vector3(0, 0.9, 0).lerp(p, (8.0 - k) / 9.0) + Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7)) * (1.0 if k < 8 else 0.0)
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 0.12, p.distance_to(q))
		bm.material = m
		seg.mesh = bm
		root.add_child(seg)
		seg.position = (p + q) / 2.0
		if p.distance_to(q) > 0.01:
			seg.look_at_from_position(seg.global_position, root.global_position + q, Vector3.FORWARD if absf((q - p).normalized().y) > 0.99 else Vector3.UP)
		p = q
	var l := OmniLight3D.new()
	l.light_color = Color(0.75, 0.85, 1.0)
	l.light_energy = 10.0
	l.omni_range = 14.0
	l.position.y = 3.0
	root.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.45)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(root.queue_free)
	LookA.dust_burst(g + Vector3(0, 0.3, 0), self)

## Yggdrasil's roots: dark thorns break out of the ground in a ring and sink again.
func _fx_roots(g: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = g
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.22, 0.3, 0.12)
	m.roughness = 0.9
	var r := BattleTuning.roots_radius
	for k in 14:
		var ang := TAU * k / 14.0 + randf() * 0.3
		var d := r * (0.35 + randf() * 0.65)
		var thorn := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.14 + randf() * 0.1
		cm.height = 1.1 + randf() * 0.9
		cm.radial_segments = 5
		cm.material = m
		thorn.mesh = cm
		var pos := Vector3(cos(ang) * d, 0, sin(ang) * d)
		thorn.position = pos + Vector3(0, -cm.height, 0)
		thorn.rotation = Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35))
		root.add_child(thorn)
		var tw := create_tween()
		tw.tween_property(thorn, "position:y", ground_y(g.x + pos.x, g.z + pos.z) - g.y + cm.height * 0.35, 0.18).set_delay(randf() * 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(BattleTuning.roots_seconds)
		tw.tween_property(thorn, "position:y", -cm.height, 0.5)
	var ring := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * r * 2.0
	qm.orientation = PlaneMesh.FACE_Y
	qm.material = _radial_mat(Color(0.35, 0.8, 0.25), 0.3)
	ring.mesh = qm
	ring.position.y = 0.06
	root.add_child(ring)
	var tr := create_tween()
	tr.tween_interval(BattleTuning.roots_seconds + 0.7)
	tr.tween_callback(root.queue_free)

## The Valkyrie: a column of golden light falls on the chosen one, feathers of light drift down.
func _fx_valkyrie(g: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = g
	var m := _glow_mat(Color(1.0, 0.85, 0.45, 0.18), 2.0)
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var col := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 0.6
	cm.height = 5.5
	cm.cap_top = false
	cm.cap_bottom = false
	cm.material = m
	col.mesh = cm
	col.position.y = 2.75
	var halo := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(3.0, 3.0)
	hq.orientation = PlaneMesh.FACE_Y
	hq.material = _radial_mat(Color(1.0, 0.82, 0.4), 0.7)
	halo.mesh = hq
	halo.position.y = 0.06
	root.add_child(halo)
	root.add_child(col)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.85, 0.5)
	l.light_energy = 5.0
	l.omni_range = 8.0
	l.position.y = 2.0
	root.add_child(l)
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.9).set_delay(0.25)
	tw.parallel().tween_property(l, "light_energy", 0.0, 1.4)
	tw.tween_callback(root.queue_free)

func restart() -> void:
	for u in _units:
		if is_instance_valid(u) and u.wall_link:
			u.wall_link.queue_free()
		u.queue_free()
	_units.clear()
	world_speed = 1.0
	clock = 0.0
	started = false
	is_over = false
	_since_ready = 0.0
	gunst = Gunst.new()
	gunst.value = BattleTuning.gunst_start if gunst_start < 0.0 else gunst_start
	wave = 0
	_later.clear()
	_next_galdr.clear()
	_next_fire = -1.0
	_dedicated_done = false
	if fire_zone:
		fire_zone.queue_free()
		fire_zone = null
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for t in troop_spec:   # optional 4th entry: where the fighter stands now (walks to its place first)
		_spawn(CombatUnit.new(), CombatUnit.Team.TROOP, t[0], t[1], t[2], rng, t[3] if t.size() > 3 else null)
	for e in enemy_spec:   # optional 3rd entry: where the enemy breaks out from
		var r: TroopMember.Role = TroopMember.Role.ARCHER if e[0] == "enemy_archer" else TroopMember.Role.WARRIOR
		_spawn(CombatUnit.new(), CombatUnit.Team.ENEMY, e[0], r, e[1], rng, e[2] if e.size() > 2 else null)
	berserker = null
	if berserker_at != null:
		berserker = Berserker.new()
		_spawn(berserker, CombatUnit.Team.ENEMY, "berserker", TroopMember.Role.WARRIOR, berserker_at, rng)
	_face_each_other()

func _spawn_wave(w: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31 + wave
	var fresh: Array[CombatUnit] = []
	for e in w[0]:
		var r: TroopMember.Role = TroopMember.Role.ARCHER if e[0] == "enemy_archer" else TroopMember.Role.WARRIOR
		var u := CombatUnit.new()
		_spawn(u, CombatUnit.Team.ENEMY, e[0], r, e[1], rng)
		fresh.append(u)
	if w[1] != null:
		var bz := Berserker.new()
		_spawn(bz, CombatUnit.Team.ENEMY, "berserker", TroopMember.Role.WARRIOR, w[1], rng)
		bz._next_windup = clock + BattleTuning.berserker_interval * 0.6   # his clock starts when he arrives
		berserker = bz
		fresh.append(bz)
	var mid := Vector3.ZERO
	var n := 0
	for u in living(CombatUnit.Team.TROOP):
		mid += u.global_position
		n += 1
	mid /= maxi(n, 1)
	for u in fresh:   # they come in looking at the troop
		var d := mid - u.global_position
		u.rotation.y = atan2(-d.x, -d.z)

## Both sides turn toward the other side's middle (the Graybox-2 field: troop looks +x, enemies −x).
func _face_each_other() -> void:
	var mid := {}
	for team in [CombatUnit.Team.TROOP, CombatUnit.Team.ENEMY]:
		var s := Vector3.ZERO
		var n := 0
		for u in _units:
			if u.team == team:
				s += u.global_position
				n += 1
		mid[team] = s / maxi(n, 1)
	for u in _units:
		var other: Vector3 = mid[CombatUnit.Team.ENEMY if u.team == CombatUnit.Team.TROOP else CombatUnit.Team.TROOP]
		var d := other - u.global_position
		if Vector2(d.x, d.z).length() > 0.01:
			u.rotation.y = atan2(-d.x, -d.z)

## Seconds until the fight begins (the fighters use them to walk to their places).
func formation_left() -> float:
	var d := BattleTuning.start_delay if start_delay < 0.0 else start_delay
	return maxf(0.0, d - _since_ready) if not started else 0.0

const FINAL_BLOW_TIME := 0.9   ## real seconds the last kill of a fight plays in slow motion
const FINAL_BLOW_SPEED := 0.3
## The last foe falls: everything slows for a moment, so the end of a fight is felt, not just read.
func _final_blow() -> void:
	if not is_inside_tree():
		return
	world_speed = 1.0
	Engine.time_scale = FINAL_BLOW_SPEED
	impact.emit(0.45)
	get_tree().create_timer(FINAL_BLOW_TIME, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)

func _exit_tree() -> void:
	Engine.time_scale = 1.0   # never leave the game slowed

const HITSTOP_SPEED := 0.15
## A kill lands with weight: the fight freezes for a blink (never while Odin slows time).
func _hit_stop() -> void:
	if world_speed != 1.0 or (odin and odin.state != OdinMode.State.IDLE) or not is_inside_tree():
		return
	world_speed = HITSTOP_SPEED
	impact.emit(0.12)
	get_tree().create_timer(0.07, true, false, true).timeout.connect(func():
		if is_instance_valid(self) and world_speed == HITSTOP_SPEED:
			world_speed = 1.0)

## Runs f after `sec` of fight time (pauses with Odin's slow motion, dropped on restart).
func later(sec: float, f: Callable) -> void:
	_later.append([clock + sec, f])

func _run_later() -> void:
	var due: Array = []
	for e in _later:
		if clock >= e[0]:
			due.append(e)
	for e in due:
		_later.erase(e)
		(e[1] as Callable).call()

func ground_y(x: float, z: float) -> float:
	return float(ground.call(x, z)) if ground.is_valid() else 0.0

func _spawn(u: CombatUnit, team: CombatUnit.Team, kind: String, role: TroopMember.Role, at: Vector3, rng: RandomNumberGenerator, from: Variant = null) -> void:
	u.setup(team, kind, role, self)
	if team == CombatUnit.Team.ENEMY:
		u.max_hp *= enemy_hp_mult
		u.hp = u.max_hp
		u.damage *= enemy_damage_mult
	_unit_root.add_child(u)
	var j := 0.3 if personal_space <= 0.0 else 0.0   # spaced spawns come placed already
	u.global_position = at + Vector3(rng.randf_range(-j, j), 0, rng.randf_range(-j, j))
	if from != null:   # starts where it stands and walks to its place before the fight begins
		u.form_to = u.global_position
		u.global_position = from
		if team == CombatUnit.Team.ENEMY and with_ui:   # breaking out of the undergrowth
			LookA.dust_burst(Vector3(from.x, ground_y(from.x, from.z) + 0.4, from.z), self)
	u.rotation.y = -PI / 2 if team == CombatUnit.Team.TROOP else PI / 2
	_units.append(u)

## Middle of the living units, kept inside the arena so the framing never shows the void.
func fight_centre() -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for u in all_units():
		if is_instance_valid(u) and u.alive:
			sum += u.global_position
			n += 1
	if n == 0:
		return BattleCamera.HOME_LOOK
	var c := sum / n
	if not standalone:
		return c
	return Vector3(clampf(c.x, -ARENA.x * 0.3, ARENA.x * 0.3), 0.0, clampf(c.z, -ARENA.y * 0.3, ARENA.y * 0.25))

func _physics_process(delta: float) -> void:
	if cam_rig:
		cam_rig.track_point = fight_centre()
	_since_ready += delta
	var d := BattleTuning.start_delay if start_delay < 0.0 else start_delay
	if auto_start and not started and _since_ready >= d:
		started = true
	if started and not is_over:
		clock += delta * world_speed
		_run_later()
		if mechanics:
			_mechanics_tick(delta)
		var troop_alive := living(CombatUnit.Team.TROOP).size()
		var enemy_alive := living(CombatUnit.Team.ENEMY).size()
		if troop_alive > 0 and wave < waves.size() and enemy_alive <= wave_at:
			_spawn_wave(waves[wave])
			wave += 1
			wave_started.emit(wave)
			enemy_alive = living(CombatUnit.Team.ENEMY).size()
		if troop_alive == 0 or enemy_alive == 0:
			is_over = true
			ended.emit(enemy_alive == 0)

func all_units() -> Array[CombatUnit]:
	return _units

func living(team: CombatUnit.Team) -> Array[CombatUnit]:
	var out: Array[CombatUnit] = []
	for u in _units:
		if u.alive and u.team == team:
			out.append(u)
	return out

func nearest_enemy_of(u: CombatUnit) -> CombatUnit:
	var other := CombatUnit.Team.ENEMY if u.team == CombatUnit.Team.TROOP else CombatUnit.Team.TROOP
	if mechanics and u.team == CombatUnit.Team.ENEMY and u.attack_range <= 3.0:   # a shield wall draws the blows
		var wall: CombatUnit = null
		var wd := BattleTuning.taunt_radius
		for t in living(other):
			if t.shield_wall and t.pos2().distance_to(u.pos2()) < wd:
				wd = t.pos2().distance_to(u.pos2())
				wall = t
		if wall:
			return wall
	var best: CombatUnit = null
	var best_d := INF
	for e in living(other):
		var d := e.pos2().distance_squared_to(u.pos2())
		if d < best_d:
			best_d = d
			best = e
	if mechanics and best and u.attack_range <= 3.0:
		# duels instead of one clump: among the close enemies, the one fewest of ours are already on
		var near := sqrt(best_d) + 3.0
		var pick := best
		var pick_score := INF
		for e in living(other):
			var d := e.pos2().distance_to(u.pos2())
			if d > near:
				continue
			var on := 0
			for o in living(u.team):
				if o != u and o.target == e and o.attack_range <= 3.0:
					on += 1
			var score := on * 4.0 + d
			if score < pick_score:
				pick_score = score
				pick = e
		return pick
	return best

## Nearest unit of `team` to a point (alive only unless include_dead), within max_dist.
func unit_near(point: Vector3, team: CombatUnit.Team, max_dist: float, include_dead := false) -> CombatUnit:
	var best: CombatUnit = null
	var best_d := max_dist
	var p := Vector2(point.x, point.z)
	for u in _units:
		if u.team != team or (not u.alive and not include_dead):
			continue
		var d := u.pos2().distance_to(p)
		if d <= best_d:
			best_d = d
			best = u
	return best

func on_hit(attacker: CombatUnit, _victim: CombatUnit) -> void:
	if attacker.team == CombatUnit.Team.TROOP:
		gunst.add(BattleTuning.gunst_per_hit)

func on_death(unit: CombatUnit, _killer: CombatUnit) -> void:
	if unit.team == CombatUnit.Team.ENEMY:
		gunst.add(BattleTuning.gunst_per_kill)
		if mechanics and living(CombatUnit.Team.ENEMY).is_empty() and wave >= waves.size():
			_final_blow()
		elif mechanics:
			_hit_stop()
		if mechanics and not unit.dedicated:   # Odin's favour rises with every fallen foe: show it
			_float_text(unit.vis_pos() + Vector3(0, 2.0, 0), "+%d" % roundi(BattleTuning.gunst_per_kill), Color(1.0, 0.82, 0.35, 0.9))
		if unit.dedicated:
			gunst.add(BattleTuning.gunst_dedicated)
			_float_text(unit.vis_pos() + Vector3(0, 2.4, 0), "+%d Gunst · Odin nimmt ihn" % roundi(BattleTuning.gunst_dedicated), Color(1.0, 0.82, 0.35))

# ---------------------------------------------------------------- unit mechanics (package A)

func _mechanics_tick(delta: float) -> void:
	for u in living(CombatUnit.Team.TROOP):   # Skjaldborg
		if u.kind != "shield":
			continue
		var partner: CombatUnit = null
		for o in living(CombatUnit.Team.TROOP):
			if o != u and o.kind == "shield" and o.pos2().distance_to(u.pos2()) <= BattleTuning.shield_wall_dist:
				partner = o
		var was := u.shield_wall
		u.shield_wall = partner != null
		if u.shield_wall and not was and u.get_instance_id() < partner.get_instance_id():
			_float_text(u.vis_pos().lerp(partner.vis_pos(), 0.5) + Vector3(0, 2.2, 0), "Schildwall!", Color(1.0, 0.82, 0.4))
		_update_wall_link(u, partner)
	if not _dedicated_done:   # the Jarl's spear over the enemy host
		_dedicated_done = true
		_dedicate()
	_fire_tick(delta)
	_galdr_tick()

## The völva sings galdr: a golden rune circle on the densest enemy group; blades in it go blunt.
func _galdr_tick() -> void:
	for m in living(CombatUnit.Team.TROOP):
		if m.kind != "mage":
			continue
		if not _next_galdr.has(m):
			_next_galdr[m] = clock + galdr_interval * 0.5
		if clock < _next_galdr[m]:
			continue
		var foes := living(CombatUnit.Team.ENEMY)
		var best: CombatUnit = null
		var best_n := 0
		for f in foes:
			if f.pos2().distance_to(m.pos2()) > m.attack_range * 1.4:
				continue
			var n := 0
			for o in foes:
				n += 1 if o.pos2().distance_to(f.pos2()) <= BattleTuning.galdr_radius else 0
			if n > best_n:
				best_n = n
				best = f
		if best == null:
			_next_galdr[m] = clock + 1.0
			continue
		_next_galdr[m] = clock + galdr_interval
		for o in foes:
			if o.pos2().distance_to(best.pos2()) <= BattleTuning.galdr_radius:
				o.weakened_until = clock + BattleTuning.galdr_time
		m._play("cast", true)
		_rune_circle(best.vis_pos())
		sfx("galdr", best.vis_pos())

func _rune_circle(at: Vector3) -> void:
	if not with_ui:
		return
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * BattleTuning.galdr_radius * 2.0
	qm.orientation = PlaneMesh.FACE_Y
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform float a = 1.0;
void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d) * 2.0;
	float ring = smoothstep(0.84, 0.9, r) * (1.0 - smoothstep(0.94, 1.0, r));
	float ang = atan(d.y, d.x);
	float runes = step(0.6, fract(ang * 2.546)) * smoothstep(0.66, 0.7, r) * (1.0 - smoothstep(0.78, 0.82, r));
	ALBEDO = vec3(0.75, 0.6, 1.0);
	ALPHA = (ring + runes * 0.8) * a;
}
"""
	qm.material = sm
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = at + Vector3(0, 0.08, 0)
	var tw := create_tween()
	tw.tween_property(mi, "rotation:y", 1.2, BattleTuning.galdr_time)
	tw.parallel().tween_method(func(v: float): sm.set_shader_parameter("a", v), 1.0, 0.0, BattleTuning.galdr_time).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)

## The gold band on the ground between two shields in a wall (one per shield, drawn by the
## one with the lower id so a pair shows one band).
func _update_wall_link(u: CombatUnit, partner: CombatUnit) -> void:
	var show := partner != null and u.get_instance_id() < partner.get_instance_id()
	if not show:
		if u.wall_link:
			u.wall_link.visible = false
		return
	if u.wall_link == null:
		if with_ui:
			var mi := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.orientation = PlaneMesh.FACE_Y
			qm.size = Vector2(0.35, 1.0)
			var sm := ShaderMaterial.new()
			sm.shader = Shader.new()
			sm.shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	float ends = smoothstep(0.0, 0.15, UV.y) * smoothstep(1.0, 0.85, UV.y);
	ALBEDO = vec3(1.0, 0.72, 0.25);
	ALPHA = across * across * ends * 0.75;
}
"""
			qm.material = sm
			mi.mesh = qm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			u.wall_link = mi
		else:
			u.wall_link = Node3D.new()
		add_child(u.wall_link)
	var a := u.vis_pos()
	var b := partner.vis_pos()
	u.wall_link.visible = true
	u.wall_link.global_position = (a + b) / 2.0 + Vector3(0, 0.07, 0)
	var d := b - a
	u.wall_link.rotation = Vector3(0, atan2(d.x, d.z), 0)
	u.wall_link.scale = Vector3(1, 1, maxf(Vector2(d.x, d.z).length(), 0.1))

func wall_links_visible() -> int:
	var n := 0
	for u in living(CombatUnit.Team.TROOP):
		if u.wall_link and u.wall_link.visible:
			n += 1
	return n

func _dedicate() -> void:
	var jarl: CombatUnit = null
	for u in living(CombatUnit.Team.TROOP):
		if u.kind == "leader":
			jarl = u
	var foes := living(CombatUnit.Team.ENEMY)
	if jarl == null or foes.is_empty():
		return
	var mid := Vector2.ZERO
	for f in foes:
		mid += f.pos2()
	mid /= foes.size()
	var pick: CombatUnit = foes[0]
	for f in foes:   # the one in the middle of their host
		if f.pos2().distance_to(mid) < pick.pos2().distance_to(mid):
			pick = f
	pick.mark_for_odin()
	_spear_flight(jarl.vis_pos() + Vector3(0, 1.6, 0), pick)
	sfx("bolt", jarl.vis_pos(), 3.0)

func _spear_flight(from: Vector3, target: CombatUnit) -> void:
	if not with_ui:
		return
	var spear := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.06, 1.6)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.8, 0.35)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.7, 0.25)
	m.emission_energy_multiplier = 2.0
	bm.material = m
	spear.mesh = bm
	add_child(spear)
	spear.global_position = from
	var to := target.vis_pos() + Vector3(0, 0.8, 0)
	var tw := create_tween()
	tw.tween_method(func(k: float):
		var p := from.lerp(to, k) + Vector3(0, sin(k * PI) * 3.0, 0)
		var ahead := from.lerp(to, minf(k + 0.02, 1.0)) + Vector3(0, sin(minf(k + 0.02, 1.0) * PI) * 3.0, 0)
		spear.global_position = p
		if p.distance_to(ahead) > 0.001:
			spear.look_at(ahead, Vector3.UP), 0.0, 1.0, 0.9)
	tw.tween_callback(spear.queue_free)

func _float_text(at: Vector3, text: String, col: Color) -> void:
	if not with_ui:
		return
	var l := Label3D.new()
	l.text = text
	l.font = UiArt.title_font()
	l.font_size = 44
	l.modulate = col
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.7)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.0055
	add_child(l)
	l.global_position = at
	var tw := create_tween()
	tw.tween_property(l, "global_position", at + Vector3(0, 1.0, 0), 1.6)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.6).set_delay(0.6)
	tw.tween_callback(l.queue_free)

## Fire arrows: every fire_interval s the enemy archers mark where the troop crowds (red circle),
## the volley lands fire_warn s later and the ground burns for fire_burn s.
func _fire_tick(delta: float) -> void:
	if fire_zone:
		fire_zone.tick(delta * world_speed)
		if fire_zone.done:
			fire_zone.queue_free()
			fire_zone = null
		return
	var archers: Array[CombatUnit] = []
	for e in living(CombatUnit.Team.ENEMY):
		if e.kind == "enemy_archer":
			archers.append(e)
	if archers.is_empty():
		return
	if _next_fire < 0.0:
		_next_fire = clock + fire_interval
		return
	if clock < _next_fire:
		return
	_next_fire = clock + fire_interval + BattleTuning.fire_warn + BattleTuning.fire_burn
	var troop := living(CombatUnit.Team.TROOP)
	if troop.is_empty():
		return
	var best := troop[0].pos2()
	var best_n := -1
	for u in troop:   # the densest spot
		var n := 0
		for o in troop:
			n += 1 if o.pos2().distance_to(u.pos2()) <= BattleTuning.fire_radius else 0
		if n > best_n:
			best_n = n
			best = u.pos2()
	var c := Vector2.ZERO
	var k := 0
	for o in troop:
		if o.pos2().distance_to(best) <= BattleTuning.fire_radius:
			c += o.pos2()
			k += 1
	c /= maxi(k, 1)
	fire_zone = FireZone.new()
	fire_zone.battle = self
	fire_zone.archers = archers
	fire_zone.centre = Vector3(c.x, ground_y(c.x, c.y), c.y)
	add_child(fire_zone)

class FireZone extends Node3D:
	var battle: Battle
	var archers: Array[CombatUnit] = []
	var centre := Vector3.ZERO
	var warning := true
	var done := false
	var _t := 0.0
	var _ring: MeshInstance3D
	var _mat: ShaderMaterial
	var _flames: Array[Node3D] = []

	func _ready() -> void:
		global_position = centre
		if not battle.with_ui:
			return
		_ring = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE * BattleTuning.fire_radius * 2.0
		qm.orientation = PlaneMesh.FACE_Y
		_mat = ShaderMaterial.new()
		_mat.shader = Shader.new()
		_mat.shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float fill = 0.0;
uniform float burn = 0.0;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float edge = smoothstep(0.86, 0.92, r) * (1.0 - smoothstep(0.96, 1.0, r));
	float inside = (1.0 - smoothstep(fill - 0.04, fill, r)) * step(r, 1.0);
	vec3 warn = vec3(0.95, 0.12, 0.05);
	vec3 fire = vec3(1.0, 0.45, 0.08);
	ALBEDO = mix(warn, fire, burn);
	ALPHA = mix(edge * 0.9 + inside * 0.28, (1.0 - smoothstep(0.7, 1.0, r)) * 0.55, burn);
}
"""
		qm.material = _mat
		_ring.mesh = qm
		_ring.position.y = 0.06
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ring)

	func tick(dt: float) -> void:
		_t += dt
		if warning:
			if _mat:
				_mat.set_shader_parameter("fill", clampf(_t / BattleTuning.fire_warn, 0.0, 1.0))
			if _t >= BattleTuning.fire_warn:
				warning = false
				_t = 0.0
				_land()
			return
		for u in battle.living(CombatUnit.Team.TROOP):   # burning ground
			if u.pos2().distance_to(Vector2(centre.x, centre.z)) <= BattleTuning.fire_radius + u.radius:
				var cut := (1.0 - BattleTuning.wall_ranged_cut) if u.shield_wall else 1.0
				u.take_damage(BattleTuning.fire_dps * dt * cut, null)
		if _t >= BattleTuning.fire_burn:
			done = true

	func _land() -> void:
		battle.impact.emit(0.25)
		battle.sfx("fire", global_position)
		if _mat:
			_mat.set_shader_parameter("burn", 1.0)
		for a in archers:
			if is_instance_valid(a) and a.alive and battle.with_ui:
				a._play("shoot", true)
		if not battle.with_ui:
			return
		for i in 5:
			var fp := LookA.fire_particles()
			var ang := TAU * i / 5.0
			fp.position = Vector3(cos(ang), 0, sin(ang)) * BattleTuning.fire_radius * 0.55 + Vector3(0, 0.2, 0)
			fp.scale = Vector3.ONE * 0.6
			add_child(fp)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.5, 0.2)
		l.light_energy = 2.0
		l.omni_range = 5.0
		l.position.y = 1.0
		add_child(l)

func show_shot(from: CombatUnit, to: CombatUnit) -> void:
	var a := from.vis_pos() + Vector3(0, 1.0, 0)
	var b := to.vis_pos() + Vector3(0, 1.0, 0)
	sfx("bolt" if from.kind == "mage" else "bow", a)
	if with_ui and not standalone:
		_projectile(a, b, from.kind == "mage", from.team)
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, a.distance_to(b))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.95, 0.7) if from.team == CombatUnit.Team.TROOP else Color(1, 0.5, 0.4)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if from.kind == "mage":
		m.albedo_color = Color(0.5, 0.85, 1.0)
		m.emission_enabled = true
		m.emission = Color(0.4, 0.8, 1.0)
		m.emission_energy_multiplier = 1.4
	bm.material = m
	mi.mesh = bm
	add_child(mi)
	mi.global_position = (a + b) / 2.0
	if a.distance_to(b) > 0.01:
		mi.look_at(b, Vector3.UP)
	get_tree().create_timer(0.12).timeout.connect(mi.queue_free)

## A visible arrow (slight arc) or the völva's blue bolt flying to the target.
func _projectile(a: Vector3, b: Vector3, bolt: bool, team: CombatUnit.Team) -> void:
	var mi := MeshInstance3D.new()
	var m := StandardMaterial3D.new()
	if bolt:
		var sm := SphereMesh.new()
		sm.radius = 0.13
		sm.height = 0.26
		sm.radial_segments = 8
		sm.rings = 4
		m.albedo_color = Color(0.55, 0.88, 1.0)
		m.emission_enabled = true
		m.emission = Color(0.4, 0.8, 1.0)
		m.emission_energy_multiplier = 3.0
		sm.material = m
		mi.mesh = sm
	else:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.035, 0.035, 0.75)
		m.albedo_color = Color(0.85, 0.78, 0.6) if team == CombatUnit.Team.TROOP else Color(0.6, 0.45, 0.35)
		m.emission_enabled = true   # a faint glint so it reads at dusk
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.6
		bm.material = m
		mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var d := a.distance_to(b)
	var arc := d * (0.02 if bolt else 0.09)
	var pos_at := func(k: float) -> Vector3: return a.lerp(b, k) + Vector3(0, sin(k * PI) * arc, 0)
	mi.global_position = a
	var tw := create_tween()
	tw.tween_method(func(k: float):
		var p: Vector3 = pos_at.call(k)
		var q: Vector3 = pos_at.call(minf(k + 0.05, 1.0))
		mi.global_position = p
		if p.distance_to(q) > 0.001:
			mi.look_at(q, Vector3.UP), 0.0, 1.0, maxf(d / (22.0 if bolt else 30.0), 0.05))
	tw.tween_callback(mi.queue_free)

func _build_arena() -> void:
	if with_ui:
		LookA.dress(self, ARENA)
		_box(Vector3(0, -0.5, 0), Vector3(ARENA.x, 1, ARENA.y), Color.BLACK, false)
	else:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-55, -30, 0)
		sun.shadow_enabled = true
		add_child(sun)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.81, 0.85, 0.84)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.7, 0.72, 0.75)
		env.environment.ambient_light_energy = 0.6
		add_child(env)
		_box(Vector3(0, -0.5, 0), Vector3(ARENA.x, 1, ARENA.y), Color(0.62, 0.64, 0.61), true)
	var hx := ARENA.x / 2.0
	var hz := ARENA.y / 2.0
	for w in [[Vector3(-hx - 0.5, 1, 0), Vector3(1, 2, ARENA.y)], [Vector3(hx + 0.5, 1, 0), Vector3(1, 2, ARENA.y)], [Vector3(0, 1, -hz - 0.5), Vector3(ARENA.x, 2, 1)], [Vector3(0, 1, hz + 0.5), Vector3(ARENA.x, 2, 1)]]:
		_box(w[0], w[1], Color.BLACK, false)
	cam_rig = BattleCamera.new()
	add_child(cam_rig)

func _box(pos: Vector3, size: Vector3, color: Color, visible_mesh: bool) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	if visible_mesh:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.9
		bm.material = m
		mi.mesh = bm
		body.add_child(mi)
	body.position = pos
	add_child(body)
