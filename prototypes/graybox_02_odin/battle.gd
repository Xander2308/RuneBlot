class_name Battle
extends Node3D
## Graybox 2 – Odin-Moment. Fixed battlefield, auto-battle, Gunst, Odin mode.

signal ended(victory: bool)
signal wave_started(n: int)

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
func show_power_fx(power: int, at: Vector3) -> void:
	var colors := [Color(0.75, 0.85, 1.0), Color(0.35, 0.8, 0.3), Color(1.0, 0.85, 0.4)]
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	var r := 0.5 if power != OdinMode.ROOTS else BattleTuning.roots_radius
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 12.0 if power != OdinMode.ROOTS else 0.1
	var m := StandardMaterial3D.new()
	m.albedo_color = colors[power]
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.material = m
	mi.mesh = cm
	add_child(mi)
	mi.global_position = Vector3(at.x, ground_y(at.x, at.z), at.z) + Vector3(0, cm.height / 2.0, 0)
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.tween_callback(mi.queue_free)

func restart() -> void:
	for u in _units:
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

func ground_y(x: float, z: float) -> float:
	return float(ground.call(x, z)) if ground.is_valid() else 0.0

func _spawn(u: CombatUnit, team: CombatUnit.Team, kind: String, role: TroopMember.Role, at: Vector3, rng: RandomNumberGenerator, from: Variant = null) -> void:
	u.setup(team, kind, role, self)
	_unit_root.add_child(u)
	var j := 0.3 if personal_space <= 0.0 else 0.0   # spaced spawns come placed already
	u.global_position = at + Vector3(rng.randf_range(-j, j), 0, rng.randf_range(-j, j))
	if from != null:   # starts where it stands and walks to its place before the fight begins
		u.form_to = u.global_position
		u.global_position = from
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
	var best: CombatUnit = null
	var best_d := INF
	for e in living(other):
		var d := e.pos2().distance_squared_to(u.pos2())
		if d < best_d:
			best_d = d
			best = e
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

func show_shot(from: CombatUnit, to: CombatUnit) -> void:
	var a := from.vis_pos() + Vector3(0, 1.0, 0)
	var b := to.vis_pos() + Vector3(0, 1.0, 0)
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
