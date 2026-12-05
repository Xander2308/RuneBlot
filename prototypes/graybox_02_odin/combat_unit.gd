class_name CombatUnit
extends CharacterBody3D
## A fighter in the auto-battle. All timing uses battle.clock and delta * battle.world_speed,
## so Odin's slow motion slows the fight but not the bowl.

signal died(unit: CombatUnit)

enum Team { TROOP, ENEMY }

const C_ENEMY := Color(0.55, 0.56, 0.58)
const C_ENEMY_RING := Color(0.8, 0.15, 0.12)
const TARGET_RETHINK := 0.5
## Look A: which rigged model each unit kind uses, and its scale (models are ~1 m tall)
const MODEL_FOR := {"leader": "warrior", "shield": "spearman", "warrior": "warrior", "archer": "archer", "mage": "mage", "grunt": "saxon", "enemy_archer": "archer", "berserker": "brute"}
const MODEL_SCALE := {"leader": 1.65, "berserker": 2.0}
const RING_TROOP := Color(1.0, 0.78, 0.35)
const RING_ENEMY := Color(0.9, 0.08, 0.05)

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
const BAR_LINGER := 2.5   ## s a health bar stays after a hit (always while below half)
var _hurt_at := -99.0
var _status: Label3D
var _shape: CollisionShape3D
var _ring: MeshInstance3D
var model: Node3D
var anim: AnimationPlayer
var _clip := ""
var _hit_at := -1.0
var _hit_target: CombatUnit
var _punch := 0.0
var shield_wall := false   ## Skjaldborg: next to another shield
var dedicated := false
var weakened_until := -1.0   ## galdr: blunted blades
var charged := false         ## Eberrüssel: the opening blow of a warrior is spent
var odin_mark: Node3D        ## gold rune over the head of the enemy the Jarl dedicated
var wall_link: Node3D        ## gold band on the ground to the shield next to it (Skjaldborg)     ## the Jarl's spear: this enemy is Odin's
var form_to := Vector3.INF   ## place to walk to before the fight begins
var _visual: Node3D   ## everything you see; lifted onto uneven ground (the body itself moves flat)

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
	_visual = Node3D.new()
	add_child(_visual)
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = height
	_shape.shape = cap
	_shape.position.y = height / 2.0
	add_child(_shape)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = _base_color()
	if battle and battle.with_ui:
		_build_model()
	else:
		_body_mesh = MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = radius
		cm.height = height
		cm.material = _mat
		_body_mesh.mesh = cm
		_body_mesh.position.y = height / 2.0
		_visual.add_child(_body_mesh)
	if team == Team.ENEMY or model != null:
		var ring := MeshInstance3D.new()
		if model != null:
			# soft painted ground ring: reads at a glance, blends into the mud (no neon torus)
			var qm := QuadMesh.new()
			qm.size = Vector2.ONE * (radius + 0.3) * 2.0
			qm.orientation = PlaneMesh.FACE_Y
			var sm := ShaderMaterial.new()
			sm.shader = _ring_shader()
			var rc := RING_TROOP if team == Team.TROOP else RING_ENEMY
			sm.set_shader_parameter("tint", rc)
			sm.set_shader_parameter("strength", 0.55 if role == TroopMember.Role.LEADER else 0.32)
			qm.material = sm
			ring.mesh = qm
			ring.position.y = 0.03
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_visual.add_child(ring)
			_ring = ring
		else:
			var tm := TorusMesh.new()
			tm.inner_radius = radius + 0.14
			tm.outer_radius = radius + 0.2
			var rm := StandardMaterial3D.new()
			rm.albedo_color = C_ENEMY_RING
			rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tm.material = rm
			ring.mesh = tm
			ring.scale = Vector3(1, 0.1, 1)
			ring.position.y = 0.02
			_visual.add_child(ring)
			_ring = ring
	# hp bar (billboard quads)
	_hp_root = Node3D.new()
	_hp_root.position.y = height + 0.35
	_visual.add_child(_hp_root)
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
	_status.font_size = 40
	_status.outline_size = 12
	if battle and battle.with_ui:
		_status.font = UiArt.body_font()
	_status.modulate = Color(1, 0.9, 0.6)
	_status.no_depth_test = true
	_visual.add_child(_status)

static var _ring_sh: Shader

static func _ring_shader() -> Shader:
	if _ring_sh == null:
		_ring_sh = Shader.new()
		_ring_sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;   // lit: fades into shadow like paint on the ground
uniform vec3 tint : source_color;
uniform float strength = 0.35;
uniform float glow = 0.08;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float ring = smoothstep(0.7, 0.82, r) * (1.0 - smoothstep(0.86, 0.97, r));
	float inner = (1.0 - smoothstep(0.0, 0.85, r)) * 0.08;   // faint pool under the feet
	ALBEDO = tint;
	ROUGHNESS = 1.0;
	EMISSION = tint * ring * glow;
	ALPHA = (ring + inner) * strength;
}
"""
	return _ring_sh

## Rigged model + animations (CharFactory), team-tinted. Enemies darker and reddish, leader a touch brighter.
func _build_model() -> void:
	var mk: String = MODEL_FOR.get(kind, "warrior")
	model = CharFactory.make(mk)
	var sc: float = MODEL_SCALE.get(kind, 1.45)
	model.scale = Vector3.ONE * sc
	model.rotation.y = PI   # the models look along +Z, this body walks along −Z
	_visual.add_child(model)
	anim = model.get_node("Anim")
	var tint := Color(1, 1, 1)
	if team == Team.ENEMY:
		tint = Color(0.86, 0.78, 0.76)   # a hint of blood-red, not a filter
	elif role == TroopMember.Role.LEADER:
		tint = Color(1.15, 1.08, 0.95)
	var rim := Color(1.0, 0.82, 0.5) if team == Team.TROOP else Color(0.95, 0.5, 0.35)
	var m := LookMaterials.facet(tint, rim, 0.45 if team == Team.TROOP else 0.28, 0.5)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for si in (mi as MeshInstance3D).mesh.get_surface_count():
			(mi as MeshInstance3D).set_surface_override_material(si, m)
	height = 1.0 * sc
	_play("idle")
	anim.seek(randf() * anim.get_animation("idle").length, true)   # not everyone breathes in lockstep

func _play(clip: String, restart := false) -> void:
	if anim == null:
		return
	if clip == _clip and not restart:
		return
	_clip = clip
	anim.play(clip)
	if restart:
		anim.seek(0.0, true)

func _attack_clip() -> String:
	if kind == "mage":
		return "cast"
	if attack_range > 3.0:
		return "shoot"
	return "attack"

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

## Where the figure is seen: on the ground of the battlefield (flat arena: y 0).
func vis_pos() -> Vector3:
	return global_position + Vector3(0, _visual.position.y if _visual else 0.0, 0)

func _lift() -> void:
	if _visual and battle:
		_visual.position.y = battle.ground_y(global_position.x, global_position.z) - global_position.y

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
	amount *= _damage_mult(from) * _outgoing_mult(from)
	if shield > 0.0 and battle.clock < shield_until:
		var absorbed := minf(shield, amount)
		shield -= absorbed
		amount -= absorbed
	hp -= amount
	_hurt_at = battle.clock
	_flash()
	var ranged := from != null and is_instance_valid(from) and from.attack_range > 3.0
	var metal := shield_wall or kind in ["shield", "leader"] or amount <= 0.0   # a blocked blow rings on the shield
	battle.sfx("arrow_hit" if ranged else ("hit_metal" if metal else "hit_flesh"), vis_pos() + Vector3(0, 1.0, 0))
	if metal and not ranged and battle.with_ui and model != null:
		LookA.spark_burst(vis_pos() + Vector3(0, height * 0.55, 0), battle)
	if model != null and amount > 0.0:
		LookA.blood_burst(vis_pos() + Vector3(0, height * 0.6, 0), battle)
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
	if model == null:
		rotation.x = 0.0
		rotation.z = 0.0
	position.y = 0.0
	_shape.disabled = false
	if _visual and (absf(_visual.position.x) > 0.001 or absf(_visual.position.z) > 0.001):
		var off := global_transform.basis * Vector3(_visual.position.x, 0, _visual.position.z)
		_visual.position.x = 0.0
		_visual.position.z = 0.0
		move_and_collide(off)   # gets up where the body lay (not inside a rock)
	_play("idle", true)
	_hp_root.visible = true
	_mat.albedo_color = _base_color()

func _die(from: CombatUnit) -> void:
	alive = false
	hp = 0.0
	_shape.disabled = true
	_hit_at = -1.0
	if model != null:
		_play("death", true)
		LookA.blood_decal(vis_pos(), battle, 1.4 if kind != "berserker" else 2.4)
	else:
		rotation.z = PI / 2  # falls over and stays there
		position.y = radius
	_hp_root.visible = false
	_status.text = ""
	if odin_mark:
		odin_mark.visible = false
	if wall_link:
		wall_link.visible = false
	if _ring:
		_ring.visible = false
	_mat.albedo_color = _base_color().darkened(0.45)
	if from != null and is_instance_valid(from) and _visual:   # thrown back from the blow
		var away := pos2() - from.pos2()
		if away.length() > 0.01:
			var push := global_transform.basis.inverse() * Vector3(away.x, 0, away.y).normalized() * (0.9 if kind == "berserker" else 0.6)
			var tw := create_tween().set_parallel()   # x and z only: the height stays with the ground
			tw.tween_property(_visual, "position:x", push.x, 0.35).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
			tw.tween_property(_visual, "position:z", push.z, 0.35).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	battle.sfx("death", vis_pos(), 2.0 if kind == "berserker" else 0.0)
	battle.on_death(self, from)
	died.emit(self)

func _flash() -> void:
	if model != null:
		_punch = 1.0
		return
	_mat.albedo_color = Color.WHITE
	var tw := create_tween()
	tw.tween_property(_mat, "albedo_color", _base_color() if alive else _base_color().darkened(0.45), 0.15)

func _physics_process(delta: float) -> void:
	if battle == null:
		return
	_lift()
	if not alive:
		return
	_hp_front.scale.x = clampf(hp / max_hp, 0.0, 1.0)
	_hp_front.position.x = -0.45 * (1.0 - _hp_front.scale.x)
	_update_status()
	_animate_tick(delta)
	if model != null or battle.mechanics:
		_hp_root.visible = alive and hp < max_hp - 0.5 and (hp < max_hp * 0.5 or battle.clock - _hurt_at < BAR_LINGER)
	if _hit_at >= 0.0 and battle.clock >= _hit_at:
		_land_hit()
	if not battle.started and form_to != Vector3.INF:
		_form_up(delta)
		return
	if form_to != Vector3.INF:   # the fight began before it got there: fight from here
		form_to = Vector3.INF
		collision_mask = 1 | 8
	if not battle.started or battle.is_over:
		velocity = Vector3.ZERO
		return
	if is_stunned():
		velocity = Vector3.ZERO
		_hit_at = -1.0
		_play("idle")
		return
	_think()
	_act(delta * battle.world_speed)

func mark_for_odin() -> void:
	dedicated = true
	odin_mark = Node3D.new()
	odin_mark.position.y = height + 0.75
	_visual.add_child(odin_mark)
	if battle.with_ui:
		var mi := MeshInstance3D.new()
		var pm := PrismMesh.new()   # a small gold rune-shard, point down, slowly turning
		pm.size = Vector3(0.28, 0.36, 0.06)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.8, 0.35)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.72, 0.25)
		m.emission_energy_multiplier = 2.5
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		pm.material = m
		mi.mesh = pm
		mi.rotation.z = PI
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		odin_mark.add_child(mi)
		var tw := odin_mark.create_tween().set_loops()
		tw.tween_property(odin_mark, "position:y", height + 0.9, 0.7).set_trans(Tween.TRANS_SINE)
		tw.tween_property(odin_mark, "position:y", height + 0.75, 0.7).set_trans(Tween.TRANS_SINE)

func weakened() -> bool:
	return battle != null and battle.clock < weakened_until

## Mechanics on the attacker's side: blunted by galdr, stronger as a raider pack.
func _outgoing_mult(from: CombatUnit) -> float:
	if not battle.mechanics or from == null:
		return 1.0
	var m := 1.0
	if from.weakened():
		m *= 1.0 - BattleTuning.galdr_cut
	if from.kind == "grunt":
		var n := 0
		for o in battle.living(from.team):
			if o.kind == "grunt" and o.pos2().distance_to(pos2()) <= BattleTuning.pack_radius:
				n += 1
		if n >= 3:
			m *= 1.0 + BattleTuning.pack_bonus
	return m

## Mechanics: shields turn frontal blows and, locked in a wall, most arrows.
func _damage_mult(from: CombatUnit) -> float:
	if not battle.mechanics or kind != "shield" or from == null:
		return 1.0
	var to := from.pos2() - pos2()
	var facing := Vector2(-sin(rotation.y), -cos(rotation.y))
	if to.length() < 0.01 or facing.dot(to.normalized()) < cos(deg_to_rad(70.0)):
		return 1.0
	if shield_wall and from.attack_range > 3.0:
		return 1.0 - BattleTuning.wall_ranged_cut
	return 1.0 - BattleTuning.shield_front_cut

func _status_text() -> String:
	if is_stunned():
		return "betäubt"
	if is_rooted():
		return "gefesselt"
	if shield > 0.0 and battle.clock < shield_until:
		return "geschützt"
	if weakened():
		return "geschwächt"
	return ""

const STATUS_COLOR := {"Schildwall": Color(1.0, 0.82, 0.4), "Odin geweiht": Color(1.0, 0.85, 0.35), "Raserei!": Color(1.0, 0.3, 0.2),
	"erschöpft": Color(0.65, 0.75, 0.9), "betäubt": Color(0.75, 0.85, 1.0), "gefesselt": Color(0.5, 0.9, 0.4), "geschützt": Color(1.0, 0.95, 0.7), "geschwächt": Color(0.75, 0.6, 1.0)}

func _update_status() -> void:
	var t := _status_text()
	if t != _status.text:
		_status.text = t
		_status.modulate = STATUS_COLOR.get(t, Color(1, 0.9, 0.6))

func _think() -> void:
	if battle.clock < _next_think and target != null and target.alive:
		return
	_next_think = battle.clock + TARGET_RETHINK
	target = battle.nearest_enemy_of(self)
	if battle.mechanics and team == Team.TROOP and kind == "archer":   # Rabenauge: their bowmen first
		var best_d := attack_range * 1.6
		for e in battle.living(Team.ENEMY):
			if e.kind == "enemy_archer" and e.pos2().distance_to(pos2()) < best_d:
				best_d = e.pos2().distance_to(pos2())
				target = e

func _act(dt: float) -> void:
	if target == null:
		velocity = Vector3.ZERO
		return
	var to := target.pos2() - pos2()
	var dist := to.length()
	var ranged := attack_range > 3.0
	var move := Vector2.ZERO
	var danger := _berserker_threat()
	if danger != Vector2.INF and not is_rooted() and not is_stunned() and dt > 0.0:
		var away := (pos2() - danger).normalized() if pos2().distance_to(danger) > 0.01 else Vector2.RIGHT
		if _hit_at < 0.0:
			_play("run")
		velocity = Vector3(away.x, 0, away.y) * speed * 1.5 * battle.world_speed   # a leap back, not a stroll
		move_and_slide()
		global_position.y = 0.0
		rotation.y = atan2(-to.x, -to.y)   # backing off, eyes on the foe
		return
	if not ranged and battle.mechanics:
		var goal := _engage_point(target)   # its own side of the foe: attackers surround, never queue
		var g := goal - pos2()
		if g.length() > 0.2:
			move = g.normalized()
	elif dist > attack_range:
		move = to.normalized()
	elif ranged and dist < attack_range * 0.6:
		move = -to.normalized()  # keep distance
	var push := _personal_space()
	if push != Vector2.ZERO:
		if move != Vector2.ZERO:
			move = (move + push).normalized()
		elif push.length() > 0.2:
			move = push.normalized() * 0.6   # standing too close to a comrade: side-step, keep fighting
	if is_rooted():
		move = Vector2.ZERO
	if move != Vector2.ZERO and dt > 0.0:
		if _hit_at < 0.0:
			_play("run")
		velocity = Vector3(move.x, 0, move.y) * speed * battle.world_speed
		move_and_slide()
		global_position.y = 0.0 if alive else radius
		rotation.y = atan2(-move.x, -move.y)
	else:
		velocity = Vector3.ZERO
		if dist > 0.01:
			rotation.y = atan2(-to.x, -to.y)
		if _hit_at < 0.0:
			_play("idle")
	if dist <= attack_range + radius and battle.clock >= _next_attack and _hit_at < 0.0:
		var opening := battle.mechanics and team == Team.TROOP and kind == "archer" and battle.clock < BattleTuning.opening_volley
		_next_attack = battle.clock + cooldown * (0.5 if opening else 1.0)
		_attack(target)

## Before the fight: walk (not run in a frenzy) to the fighting place, then face the other side.
func _form_up(delta: float) -> void:
	var to := Vector2(form_to.x, form_to.z) - pos2()
	if to.length() < 0.12:
		velocity = Vector3.ZERO
		form_to = Vector3.INF
		collision_mask = 1 | 8
		var foe := battle.nearest_enemy_of(self)
		if foe:
			var d := foe.pos2() - pos2()
			rotation.y = atan2(-d.x, -d.y)
		_play("idle")
		return
	var v := to.normalized() * minf(speed * 1.1, to.length() / maxf(delta, 0.001))
	collision_mask = 1   # comrades crossing each other's way do not block the form-up
	velocity = Vector3(v.x, 0, v.y)
	move_and_slide()
	global_position.y = 0.0
	rotation.y = lerp_angle(rotation.y, atan2(-v.x, -v.y), minf(1.0, delta * 8.0))
	_play("run")

## Push away from own-side fighters closer than battle.personal_space (stronger the closer).
## The centre of a berserker swing about to land on this fighter, or Vector2.INF. Shields brace instead.
func _berserker_threat() -> Vector2:
	if not battle.mechanics or team != Team.TROOP or kind == "shield":
		return Vector2.INF
	for e in battle.living(Team.ENEMY):
		if e is Berserker and e.windup_left > 0.0 and e.windup_left <= BattleTuning.dodge_window \
				and e.pos2().distance_to(pos2()) < BattleTuning.berserker_radius + radius + 0.2:
			return e.pos2()
	return Vector2.INF

const ENGAGE_SPREAD := 1.15   ## rad: two comrades on one foe keep at least this far apart around it
## Where to stand to strike `t`: on the circle of reach round it, turned away from the comrades
## already fighting it, so three warriors on one raider stand round him, not in a line.
func _engage_point(t: CombatUnit) -> Vector2:
	var a := (pos2() - t.pos2()).angle()
	for o in battle.living(team):
		if o == self or o.target != t or o.attack_range > 3.0:
			continue
		var ao := (o.pos2() - t.pos2()).angle()
		var diff := angle_difference(ao, a)
		if absf(diff) < ENGAGE_SPREAD:
			a += (ENGAGE_SPREAD - absf(diff)) * (signf(diff) if diff != 0.0 else (1.0 if get_instance_id() > o.get_instance_id() else -1.0))
	return t.pos2() + Vector2.from_angle(a) * maxf(attack_range * 0.85, t.radius + radius + 0.2)

func _personal_space() -> Vector2:
	var ps := battle.personal_space
	if ps <= 0.0:
		return Vector2.ZERO
	var push := Vector2.ZERO
	for o in battle.living(team):
		if o == self:
			continue
		var d := pos2() - o.pos2()
		var l := d.length()
		if l < ps and l > 0.001:
			push += d / l * (1.0 - l / ps)
	return push

## Start the attack animation; the hit lands when the weapon connects (CharFactory hit time).
func _attack(t: CombatUnit) -> void:
	var clip := _attack_clip()
	_play(clip, true)
	if attack_range <= 3.0:
		battle.sfx("swing", vis_pos())
	_hit_target = t
	_hit_at = battle.clock + maxf(CharFactory.hit_time(MODEL_FOR.get(kind, "warrior"), clip), 0.0) * (1.0 if model != null else 0.0)
	if model == null:
		_land_hit()

func _land_hit() -> void:
	_hit_at = -1.0
	var t := _hit_target
	if t == null or not t.alive or not alive:
		return
	if t.pos2().distance_to(pos2()) > attack_range + radius + 1.0:
		return  # it got away
	if attack_range > 3.0 and battle.with_ui and not battle.standalone:
		# the arrow or bolt is seen flying: the hit lands when it arrives (battle clock, so Odin's slow-mo holds it)
		battle.show_shot(self, t)
		var flight := t.pos2().distance_to(pos2()) / (22.0 if kind == "mage" else 30.0)
		battle.later(flight, func():
			if is_instance_valid(t) and t.alive:
				t.take_damage(damage, self if is_instance_valid(self) else null))
		return
	t.take_damage(damage, self)
	if battle.mechanics and not charged and team == Team.TROOP and kind in ["warrior", "leader"] and t.alive:
		charged = true   # Eberrüssel: the opening blow throws the enemy back and staggers it
		var push := (t.pos2() - pos2()).normalized() * BattleTuning.charge_push
		t.move_and_collide(Vector3(push.x, 0, push.y))   # not through rocks or palisades
		t.apply_stun(BattleTuning.charge_stun)
		battle.impact.emit(0.2)
	if attack_range > 3.0:
		battle.show_shot(self, t)

func _animate_tick(delta: float) -> void:
	if anim == null:
		return
	anim.speed_scale = battle.world_speed
	if _clip == "run" and model != null:   # stride matched to the ground speed (Locomotion.GAIT)
		var g: Array = Locomotion.GAIT.get(MODEL_FOR.get(kind, "warrior"), Locomotion.GAIT["warrior"])
		var native: float = float(g[1]) * model.scale.x
		var ground := Vector2(velocity.x, velocity.z).length() / maxf(battle.world_speed, 0.001)   # velocity already carries the slow-mo
		anim.speed_scale = battle.world_speed * clampf(ground / maxf(native, 0.1), 0.45, 1.4)
	if _punch > 0.0:
		_punch = maxf(0.0, _punch - delta * 6.0)
		var sc: float = MODEL_SCALE.get(kind, 1.45)
		model.scale = Vector3(1.0 + _punch * 0.12, 1.0 - _punch * 0.1, 1.0 + _punch * 0.12) * sc
