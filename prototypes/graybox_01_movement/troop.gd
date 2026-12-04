class_name Troop
extends Node3D
## Leader + 7 followers. Applies the active follow mode every physics tick.

enum Mode { FORMATION, NET, SWARM }
const MODE_NAMES := ["Feste Formation", "Elastisches Netz", "Schwarm"]
const COMPOSITION := [
	TroopMember.Role.SHIELD, TroopMember.Role.SHIELD,
	TroopMember.Role.WARRIOR, TroopMember.Role.WARRIOR,
	TroopMember.Role.MAGE,
	TroopMember.Role.ARCHER, TroopMember.Role.ARCHER,
]  ## also slot order: front → back

var mode: Mode = Mode.NET
var shape: FollowModes.Shape = FollowModes.Shape.WEDGE
var leader: TroopLeader
var heading := 0.0
var idle := false

var _members: Array[TroopMember] = []
var _net_v: Array[Vector2] = []
var _stuck: Array[float] = []
var _prev_pos: Array[Vector2] = []
var dbg_target := {}  ## seconds a follower has been blocked from its slot  ## internal elastic-net velocity state per follower
var _trail: Array[Vector2] = []  ## leader breadcrumbs, newest last
var _last_mode := -1
var _still_time := 0.0
var _ring: MeshInstance3D

func spawn(at: Vector3, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	leader = TroopLeader.new()
	leader.setup(TroopMember.Role.LEADER, rng)
	add_child(leader)
	leader.global_position = at
	heading = atan2(1.0, 0.0)  # facing +x (toward the level)
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.7
	var rm := StandardMaterial3D.new()
	rm.albedo_color = TroopMember.ROLE_COLORS[TroopMember.Role.LEADER]
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.material = rm
	_ring.mesh = tm
	_ring.scale = Vector3(1, 0.15, 1)
	leader.add_child(_ring)
	var offs := FollowModes.formation_offsets(shape, COMPOSITION.size(), Tuning.spacing)
	for i in COMPOSITION.size():
		var m := TroopMember.new()
		m.setup(COMPOSITION[i], rng)
		add_child(m)
		var w := FollowModes.to_world(offs[i], leader.pos2(), heading)
		m.global_position = Vector3(w.x, 0, w.y)
		_members.append(m)
		_stuck.append(0.0)

const TRAIL_MAX := 80
const IDLE_DAMPING_MUL := 6.0
const RAY_H := 0.3  ## below bridge rail height (0.6)
const LEADER_AVOID_RADIUS := 1.3

func _visible(a: Vector2, b: Vector2) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(a.x, RAY_H, a.y), Vector3(b.x, RAY_H, b.y), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Newest breadcrumb that is in line of sight (falls back to the oldest).
func _trail_target(from: Vector2, lp: Vector2) -> Vector2:
	if _visible_wide(from, lp):
		return lp
	for k in range(_trail.size() - 1, -1, -1):
		if _visible_wide(from, _trail[k]):
			return _trail[k]
	return _trail[0] if not _trail.is_empty() else lp

## Inside the avoid radius: remove the part of desired that points at the leader, then push out.
func _leader_avoid(p: Vector2, lp: Vector2, desired: Vector2, cap: float) -> Vector2:
	var lv := leader.vel2()
	var d := p - lp
	var dist := d.length()
	if dist >= LEADER_AVOID_RADIUS:
		return desired
	var dir := d / dist if dist > 1e-4 else Vector2.RIGHT
	var toward := desired.dot(-dir)
	if toward > 0.0:
		desired += dir * toward
	var k := 1.0 - dist / LEADER_AVOID_RADIUS
	desired += dir * cap * 1.5 * k
	if lv.length() > 0.5:  # step aside, out of the leader's path
		var perp := lv.normalized().orthogonal()
		desired += perp * signf(perp.dot(d) if absf(perp.dot(d)) > 0.01 else 1.0) * cap * 1.5 * k
	return desired

## Line of sight wide enough for a capsule (centre + both shoulders).
func _visible_wide(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	if d.length() < 0.01:
		return true
	var side := d.normalized().orthogonal() * 0.35
	return _visible(a, b) and _visible(a + side, b + side) and _visible(a - side, b - side)

func members() -> Array[TroopMember]:
	return _members

func cycle_shape() -> void:
	shape = ((shape + 1) % 3) as FollowModes.Shape

func _physics_process(delta: float) -> void:
	if leader == null:
		return
	var t := Tuning.snapshot()
	if idle:
		t["net_damping"] = float(t["net_damping"]) * IDLE_DAMPING_MUL
	var lv := leader.vel2()
	var lp := leader.pos2()
	if _trail.is_empty() or _trail[-1].distance_to(lp) > 0.5:
		_trail.append(lp)
		if _trail.size() > TRAIL_MAX:
			_trail.pop_front()
	if mode != _last_mode:
		_net_v.clear()
		for m in _members:
			_net_v.append(m.vel2())
		_last_mode = mode
	if lv.length() > 0.3:
		var target_h := atan2(lv.x, -lv.y)
		heading = lerp_angle(heading, target_h, 1.0 - exp(-Tuning.formation_turn_smooth * delta))
	# idle detection
	_still_time = _still_time + delta if lv.length() < 0.2 else 0.0
	idle = _still_time >= Tuning.idle_delay
	var gather := Tuning.idle_gather if idle else 1.0
	var n := _members.size()
	var slot_shape := shape if mode == Mode.FORMATION else FollowModes.Shape.WEDGE
	var offs := FollowModes.formation_offsets(slot_shape, n, Tuning.spacing * gather)
	var pos: Array[Vector2] = []
	var vel: Array[Vector2] = []
	for m in _members:
		pos.append(m.pos2())
		vel.append(m.vel2())
	# positions incl. leader (index n) for separation from the leader
	var pos_l: Array[Vector2] = pos.duplicate()
	pos_l.append(lp)
	var vel_l: Array[Vector2] = vel.duplicate()
	vel_l.append(lv)
	var cap := Tuning.leader_max_speed * Tuning.member_speed_factor
	var centroid := Vector2.ZERO
	for p in pos:
		centroid += p
	centroid /= n
	var behind := lp + Vector2(0, 1).rotated(heading) * Tuning.spacing * 2.0
	for i in n:
		var m := _members[i]
		var slot := FollowModes.to_world(offs[i], lp, heading)
		var moved := pos[i].distance_to(_prev_pos[i]) / delta if _prev_pos.size() == n else 99.0
		_stuck[i] = _stuck[i] + delta if (moved < 0.4 and pos[i].distance_to(slot) > 1.5) else 0.0
		if _stuck[i] > 0.4 or not _visible_wide(pos[i], slot):
			slot = _trail_target(pos[i], lp)
		var desired := Vector2.ZERO
		match mode:
			Mode.FORMATION:
				desired = FollowModes.arrive(pos[i], vel[i], slot, cap * m.speed_mul)
			Mode.NET:
				var nb: Array[int] = []
				for j in FollowModes.nearest(i, pos_l, Tuning.net_neighbors):
					if _visible(pos[i], pos_l[j]):
						nb.append(j)
				var net_vel: Array[Vector2] = _net_v.duplicate()
				net_vel.append(lv)
				_net_v[i] = FollowModes.net_velocity(i, pos_l, net_vel, slot, nb, t, delta, lv)
				desired = _net_v[i]
			Mode.SWARM:
				var seek := behind
				if _stuck[i] > 0.4 or not _visible_wide(pos[i], behind):
					seek = _trail_target(pos[i], lp)
				desired = FollowModes.swarm_velocity(i, pos_l, vel_l, seek, t) * m.speed_mul
		if mode != Mode.SWARM:
			desired += FollowModes.separation(i, pos_l, Tuning.separation_radius) * cap
		desired = _leader_avoid(pos[i], lp, desired, cap)
		desired = FollowModes.clamp_vec(desired, cap * minf(m.speed_mul, 1.0) if mode == Mode.FORMATION else cap)
		m.face_dir = (pos[i] - centroid) if idle else Vector2.ZERO
		m.steer(desired, cap, delta)
	_prev_pos = pos
