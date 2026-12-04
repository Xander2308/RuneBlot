class_name CombatUnit
extends CharacterBody3D
## A fighter in the auto-battle. All timing uses battle.clock and delta * battle.world_speed,
## so Odin's slow motion slows the fight but not the bowl.

signal died(unit: CombatUnit)

enum Team { TROOP, ENEMY }

const C_ENEMY := Color(0.55, 0.56, 0.58)
const C_ENEMY_RING := Color(0.8, 0.15, 0.12)
const TARGET_RETHINK := 0.5

var team: Team = Team.TROOP
var kind := "warrior"  ## key into BattleTuning.stats
var role: TroopMember.Role = TroopMember.Role.WARRIOR
var battle: Battle
var hp := 100.0
var max_hp := 100.0
var damage := 10.0
var cooldown := 1.0
var attack_range := 1.2
var speed := 3.0
var alive := true
var stunned_until := -1.0
var rooted_until := -1.0
var shield := 0.0
var shield_until := -1.0
var radius := 0.35
var height := 1.4

var target: CombatUnit
var _next_attack := 0.0
var _next_think := 0.0
var _body_mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _hp_front: MeshInstance3D
var _hp_root: Node3D
var _status: Label3D
var _shape: CollisionShape3D
var _ring: MeshInstance3D

func setup(t: Team, k: String, r: TroopMember.Role, b: Battle) -> void:
	team = t
	kind = k
	role = r
	battle = b
	var s: Array = BattleTuning.stats[k]
	max_hp = s[0]
	hp = max_hp
	damage = s[1]
	cooldown = s[2]
	attack_range = s[3]
	speed = s[4]
	collision_layer = 8
	collision_mask = 1 | 8
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_build_visuals()

func _base_color() -> Color:
	return TroopMember.ROLE_COLORS[role] if team == Team.TROOP else C_ENEMY

func _build_visuals() -> void:
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = height
	_shape.shape = cap
	_shape.position.y = height / 2.0
	add_child(_shape)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = _base_color()
	_body_mesh = MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = height
	cm.material = _mat
	_body_mesh.mesh = cm
	_body_mesh.position.y = height / 2.0
	add_child(_body_mesh)
	if team == Team.ENEMY:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = radius + 0.12
		tm.outer_radius = radius + 0.24
		var rm := StandardMaterial3D.new()
		rm.albedo_color = C_ENEMY_RING
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm.material = rm
		ring.mesh = tm
		ring.scale = Vector3(1, 0.12, 1)
		add_child(ring)
		_ring = ring
	# hp bar (billboard quads)
	_hp_root = Node3D.new()
	_hp_root.position.y = height + 0.35
	add_child(_hp_root)
	var back := MeshInstance3D.new()
	back.mesh = _quad(Vector2(0.9, 0.12), Color(0.15, 0.15, 0.15))
	_hp_root.add_child(back)
	_hp_front = MeshInstance3D.new()
	_hp_front.mesh = _quad(Vector2(0.9, 0.12), Color(0.35, 0.85, 0.35) if team == Team.TROOP else Color(0.9, 0.3, 0.25))
	_hp_front.position.z = 0.001
	_hp_root.add_child(_hp_front)
	_status = Label3D.new()
	_status.position.y = height + 0.7
	_status.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status.font_size = 64
	_status.outline_size = 16
	_status.modulate = Color(1, 0.9, 0.6)
	_status.no_depth_test = true
	add_child(_status)

func _quad(size: Vector2, c: Color) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	q.material = m
	return q

func pos2() -> Vector2:
	return Vector2(global_position.x, global_position.z)

func is_stunned() -> bool:
	return battle.clock < stunned_until

func is_rooted() -> bool:
	return battle.clock < rooted_until

func apply_stun(sec: float) -> void:
	stunned_until = maxf(stunned_until, battle.clock + sec)

func apply_root(sec: float) -> void:
	rooted_until = maxf(rooted_until, battle.clock + sec)

func give_shield(amount: float, sec: float) -> void:
	shield = maxf(shield, amount)
	shield_until = battle.clock + sec

func take_damage(amount: float, from: CombatUnit) -> void:
	if not alive:
		return
	if shield > 0.0 and battle.clock < shield_until:
		var absorbed := minf(shield, amount)
		shield -= absorbed
		amount -= absorbed
	hp -= amount
	_flash()
	if from:
		battle.on_hit(from, self)
	if hp <= 0.0:
		_die(from)

func heal_full() -> void:
	if alive:
		hp = max_hp

func revive() -> void:
	if alive:
		return
	alive = true
	hp = max_hp
	rotation = Vector3.ZERO
	_shape.disabled = false
	_hp_root.visible = true
	_mat.albedo_color = _base_color()

func _die(from: CombatUnit) -> void:
	alive = false
	hp = 0.0
	_shape.disabled = true
	rotation.z = PI / 2  # falls over and stays there
	position.y = radius
	_hp_root.visible = false
	_status.text = ""
	if _ring:
		_ring.visible = false
	_mat.albedo_color = _base_color().darkened(0.45)
	battle.on_death(self, from)
	died.emit(self)

func _flash() -> void:
	_mat.albedo_color = Color.WHITE
	var tw := create_tween()
	tw.tween_property(_mat, "albedo_color", _base_color() if alive else _base_color().darkened(0.45), 0.15)

func _physics_process(delta: float) -> void:
	if not alive or battle == null:
		return
	_hp_front.scale.x = clampf(hp / max_hp, 0.0, 1.0)
	_hp_front.position.x = -0.45 * (1.0 - _hp_front.scale.x)
	_update_status()
	if not battle.started or battle.is_over:
		velocity = Vector3.ZERO
		return
	if is_stunned():
		velocity = Vector3.ZERO
		return
	_think()
	_act(delta * battle.world_speed)

func _update_status() -> void:
	var t := ""
	if is_stunned():
		t = "betäubt"
	elif is_rooted():
		t = "gefesselt"
	elif shield > 0.0 and battle.clock < shield_until:
		t = "geschützt"
	_status.text = t

func _think() -> void:
	if battle.clock < _next_think and target != null and target.alive:
		return
	_next_think = battle.clock + TARGET_RETHINK
	target = battle.nearest_enemy_of(self)

func _act(dt: float) -> void:
	if target == null:
		velocity = Vector3.ZERO
		return
	var to := target.pos2() - pos2()
	var dist := to.length()
	var ranged := attack_range > 3.0
	var move := Vector2.ZERO
	if dist > attack_range:
		move = to.normalized()
	elif ranged and dist < attack_range * 0.6:
		move = -to.normalized()  # keep distance
	if is_rooted():
		move = Vector2.ZERO
	if move != Vector2.ZERO and dt > 0.0:
		velocity = Vector3(move.x, 0, move.y) * speed * battle.world_speed
		move_and_slide()
		global_position.y = 0.0 if alive else radius
		rotation.y = atan2(-move.x, -move.y)
	else:
		velocity = Vector3.ZERO
		if dist > 0.01:
			rotation.y = atan2(-to.x, -to.y)
	if dist <= attack_range + radius and battle.clock >= _next_attack:
		_next_attack = battle.clock + cooldown
		_attack(target)

func _attack(t: CombatUnit) -> void:
	t.take_damage(damage, self)
	if attack_range > 3.0:
		battle.show_shot(self, t)
