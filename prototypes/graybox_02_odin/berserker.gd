class_name Berserker
extends CombatUnit
## Big enemy. Every few seconds it winds up (red circle grows) and smashes everything around it.
## Stun or root interrupts the windup.

var windup_left := -1.0
var _next_windup := 0.0
var _disc: MeshInstance3D
var _disc_mat: StandardMaterial3D

func setup(t: Team, k: String, r: TroopMember.Role, b: Battle) -> void:
	radius = 0.55
	height = 2.3
	super.setup(t, k, r, b)
	_mat.albedo_color = _base_color()
	_disc = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.02
	_disc_mat = StandardMaterial3D.new()
	_disc_mat.albedo_color = Color(0.9, 0.1, 0.05, 0.45)
	_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.material = _disc_mat
	_disc.mesh = cm
	_disc.position.y = 0.03
	_disc.visible = false
	_visual.add_child(_disc)   # lifted with the figure on uneven ground
	_next_windup = BattleTuning.berserker_interval * 0.6

func _base_color() -> Color:
	return Color(0.45, 0.08, 0.08)

var raging := false
var exhausted := false
var _rage_until := -1.0
var _exhaust_until := -1.0
var _base_speed := -1.0

## Berserksgangr (mechanics only): below half health he rages – faster, nothing stops him –
## then collapses exhausted: slow, takes double damage.
func take_damage(amount: float, from: CombatUnit) -> void:
	super.take_damage(amount, from)
	if alive and battle.mechanics and not raging and not exhausted and _rage_until < 0.0 and hp < max_hp * 0.5:
		raging = true
		_rage_until = battle.clock + BattleTuning.rage_time
		_base_speed = speed
		speed *= BattleTuning.rage_speed
		stunned_until = -1.0
		rooted_until = -1.0

func _damage_mult(from: CombatUnit) -> float:
	return 2.0 if exhausted else super._damage_mult(from)

func _status_text() -> String:
	if raging:
		return "Raserei!"
	if exhausted:
		return "erschöpft"
	return super._status_text()

func _rage_tick() -> void:
	if raging and battle.clock >= _rage_until:
		raging = false
		exhausted = true
		_exhaust_until = battle.clock + BattleTuning.exhaust_time
		speed = _base_speed * 0.5
		interrupt()
	elif exhausted and battle.clock >= _exhaust_until:
		exhausted = false
		speed = _base_speed

func start_windup() -> void:
	windup_left = BattleTuning.berserker_windup
	_disc.visible = true
	_hit_at = -1.0
	_play("attack_heavy", true)

func interrupt() -> void:
	if windup_left >= 0.0:
		windup_left = -1.0
		_disc.visible = false
		_next_windup = battle.clock + BattleTuning.berserker_interval * 0.5
		_play("hit", true)

func apply_stun(sec: float) -> void:
	if raging:
		return   # neither fire nor iron
	super.apply_stun(sec)
	interrupt()

func apply_root(sec: float) -> void:
	if raging:
		return
	super.apply_root(sec)
	interrupt()

func _die(from: CombatUnit) -> void:
	windup_left = -1.0
	_disc.visible = false
	super._die(from)

func _physics_process(delta: float) -> void:
	if not alive or battle == null:
		return
	_rage_tick()
	if windup_left >= 0.0:
		_hp_front.scale.x = clampf(hp / max_hp, 0.0, 1.0)
		_hp_front.position.x = -0.45 * (1.0 - _hp_front.scale.x)
		if battle.is_over:
			return
		windup_left -= delta * battle.world_speed
		if anim:  # the heavy chop connects exactly when the windup ends
			anim.speed_scale = battle.world_speed * CharFactory.hit_time("brute", "attack_heavy") / BattleTuning.berserker_windup
		var p := 1.0 - maxf(windup_left, 0.0) / BattleTuning.berserker_windup
		var r := BattleTuning.berserker_radius * p
		_disc.scale = Vector3(r, 1, r)
		_status.text = "holt aus!"
		if windup_left <= 0.0:
			_smash()
		return
	if battle.started and not battle.is_over and battle.clock >= _next_windup and not is_stunned() and not exhausted:
		var near := battle.nearest_enemy_of(self)
		if near and near.pos2().distance_to(pos2()) < BattleTuning.berserker_radius + 2.0:
			start_windup()
			return
	super._physics_process(delta)

func _smash() -> void:
	battle.impact.emit(0.6)
	battle.sfx("smash", vis_pos())
	windup_left = -1.0
	_disc.visible = false
	_next_windup = battle.clock + BattleTuning.berserker_interval
	for u in battle.living(Team.TROOP):
		if u.pos2().distance_to(pos2()) <= BattleTuning.berserker_radius + u.radius:
			u.take_damage(BattleTuning.berserker_aoe, self)
