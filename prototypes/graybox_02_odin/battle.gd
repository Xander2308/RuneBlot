class_name Battle
extends Node3D
## Graybox 2 – Odin-Moment. Fixed battlefield, auto-battle, Gunst, Odin mode.

signal ended(victory: bool)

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

var world_speed := 1.0
var clock := 0.0
var started := false
var is_over := false
var gunst := Gunst.new()
var berserker: Berserker
var _units: Array[CombatUnit] = []
var _unit_root: Node3D
var _since_ready := 0.0

func _ready() -> void:
	_build_arena()
	_unit_root = Node3D.new()
	add_child(_unit_root)
	restart()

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
	gunst.value = BattleTuning.gunst_start
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for t in TROOP:
		_spawn(CombatUnit.new(), CombatUnit.Team.TROOP, t[0], t[1], t[2], rng)
	for e in ENEMIES:
		var r: TroopMember.Role = TroopMember.Role.ARCHER if e[0] == "enemy_archer" else TroopMember.Role.WARRIOR
		_spawn(CombatUnit.new(), CombatUnit.Team.ENEMY, e[0], r, e[1], rng)
	berserker = Berserker.new()
	_spawn(berserker, CombatUnit.Team.ENEMY, "berserker", TroopMember.Role.WARRIOR, Vector3(8.5, 0, 0), rng)

func _spawn(u: CombatUnit, team: CombatUnit.Team, kind: String, role: TroopMember.Role, at: Vector3, rng: RandomNumberGenerator) -> void:
	u.setup(team, kind, role, self)
	_unit_root.add_child(u)
	u.global_position = at + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
	u.rotation.y = -PI / 2 if team == CombatUnit.Team.TROOP else PI / 2
	_units.append(u)

func _physics_process(delta: float) -> void:
	_since_ready += delta
	var d := BattleTuning.start_delay if start_delay < 0.0 else start_delay
	if auto_start and not started and _since_ready >= d:
		started = true
	if started and not is_over:
		clock += delta * world_speed
		var troop_alive := living(CombatUnit.Team.TROOP).size()
		var enemy_alive := living(CombatUnit.Team.ENEMY).size()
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
	var a := from.global_position + Vector3(0, 1.0, 0)
	var b := to.global_position + Vector3(0, 1.0, 0)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, a.distance_to(b))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.95, 0.7) if from.team == CombatUnit.Team.TROOP else Color(1, 0.5, 0.4)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = m
	mi.mesh = bm
	add_child(mi)
	mi.global_position = (a + b) / 2.0
	if a.distance_to(b) > 0.01:
		mi.look_at(b, Vector3.UP)
	get_tree().create_timer(0.12).timeout.connect(mi.queue_free)

func _build_arena() -> void:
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
	var cam := Camera3D.new()
	cam.fov = 45
	add_child(cam)
	cam.position = Vector3(0, 19, 15)
	cam.look_at(Vector3(0, 0, 0.5))
	cam.current = true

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
