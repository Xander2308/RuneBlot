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
var _clock := 0.0
var _regroup_time := 0.0
var _repath_timer := 0.0
var _regroup_path: Array[PackedVector3Array] = []
var _regroup_idx: Array[int] = []
var _parked: Array[bool] = []
var _idle_target: Array[Vector2] = []
var _needs_target: Array[bool] = []
var _walk_time: Array[float] = []
var _park_face: Array[Vector2] = []
var _cache_target: Array[Vector2] = []
var _cache_age: Array[int] = []
var ray_count := 0  ## line-of-sight rays cast (for tests / profiling)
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
		_regroup_path.append(PackedVector3Array())
		_regroup_idx.append(1)
		_parked.append(false)
		_idle_target.append(Vector2.ZERO)
		_needs_target.append(false)
		_walk_time.append(0.0)
		_park_face.append(Vector2.ZERO)
		_cache_target.append(Vector2.ZERO)
		_cache_age.append(TRAIL_RESCAN_TICKS)

const TRAIL_MAX := 80
const IDLE_WALK_GIVEUP := 2.5  ## s; a figure that can't reach its idle spot stays where it is
const BODY_GAP := 0.75  ## m; two capsules (r 0.35) plus a little air
const OVERLAP_ITERATIONS := 3
const IDLE_LOOK_ANGLE := 0.7  ## rad, how far an idle figure looks left/right
const IDLE_LOOK_SPEED := 0.6  ## rad/s base rhythm of the look-around
const REGROUP_TIMEOUT := 20.0  ## s; safety stop for a regroup run
const REGROUP_NEAR := 5.0  ## m; figures closer than this just keep following
const REGROUP_SPEED_MUL := 1.0  ## × member top speed (already faster than the leader)
const REGROUP_REPATH := 1.0  ## s between path updates (the leader may move)
const PARK_MIN_GAP := 1.0  ## m; spacing between parked figures
const PARK_ARRIVE := 0.12  ## m; close enough to its idle spot → park
const IDLE_MOVE_SPEED := 2.5  ## m/s; calm walk to the idle spot
const TRAIL_SCAN := 24  ## crumbs checked for line of sight
const TRAIL_RESCAN_TICKS := 6
const IDLE_DAMPING_MUL := 10.0
const RAY_H := 0.3  ## below bridge rail height (0.6)
const LEADER_AVOID_RADIUS := 1.3

func _visible(a: Vector2, b: Vector2) -> bool:
	ray_count += 1
	var q := PhysicsRayQueryParameters3D.create(Vector3(a.x, RAY_H, a.y), Vector3(b.x, RAY_H, b.y), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## The goal if it is in reach, otherwise a cached breadcrumb target (re-scanned every few ticks).
func _reachable(i: int, from: Vector2, goal: Vector2, lp: Vector2) -> Vector2:
	if _stuck[i] <= 0.4 and _visible_wide(from, goal):
		_cache_age[i] = TRAIL_RESCAN_TICKS
		return goal
	_cache_age[i] += 1
	if _cache_age[i] >= TRAIL_RESCAN_TICKS:
		_cache_age[i] = 0
		_cache_target[i] = _trail_target(from, lp)
	return _cache_target[i]

## Newest of the last TRAIL_SCAN breadcrumbs in line of sight; else the nearest crumb by distance.
func _trail_target(from: Vector2, lp: Vector2) -> Vector2:
	if _visible_wide(from, lp):
		return lp
	var lo := maxi(0, _trail.size() - TRAIL_SCAN)
	for k in range(_trail.size() - 1, lo - 1, -1):
		if _visible_wide(from, _trail[k]):
			return _trail[k]
	var best := lp
	var best_d := INF
	for c in _trail:
		var d := from.distance_squared_to(c)
		if d < best_d:
			best_d = d
			best = c
	return best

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

## Sammeln (R): every follower farther than REGROUP_NEAR runs the shortest way
## (navigation mesh) back to the troop at boosted speed. No teleporting.
func regroup() -> void:
	_regroup_time = REGROUP_TIMEOUT
	_repath_timer = 0.0
	_update_regroup_paths()

func _update_regroup_paths() -> void:
	var map := get_world_3d().navigation_map
	var lp := leader.pos2()
	for i in _members.size():
		var p := _members[i].pos2()
		if p.distance_to(lp) <= REGROUP_NEAR:
			_regroup_path[i] = PackedVector3Array()
			continue
		var to := lp + Vector2(0, 1).rotated(heading) * Tuning.spacing
		_regroup_path[i] = NavigationServer3D.map_get_path(map, Vector3(p.x, 0, p.y), Vector3(to.x, 0, to.y), true)
		_regroup_idx[i] = 1

## Next waypoint on the follower's regroup path, or null when it is back.
func _regroup_waypoint(i: int, p: Vector2, lp: Vector2) -> Variant:
	var path: PackedVector3Array = _regroup_path[i]
	if path.is_empty() or p.distance_to(lp) <= REGROUP_NEAR * 0.6:
		_regroup_path[i] = PackedVector3Array()
		return null
	while _regroup_idx[i] < path.size():
		var w := Vector2(path[_regroup_idx[i]].x, path[_regroup_idx[i]].z)
		if p.distance_to(w) > 0.6:
			return w
		_regroup_idx[i] += 1
	_regroup_path[i] = PackedVector3Array()
	return null

## Fixed idle spots: formation → its slot (if reachable), net/swarm → where it stands;
## then pushed apart until nobody is closer than PARK_MIN_GAP (leader stays fixed).
func _plan_idle_targets(pos: Array[Vector2], offs: Array[Vector2], lp: Vector2) -> void:
	var n := pos.size()
	for i in n:
		var t := pos[i]
		if mode == Mode.FORMATION:
			var slot := FollowModes.to_world(offs[i], lp, heading)
			if _visible_wide(pos[i], slot):
				t = slot
		_idle_target[i] = t
		_walk_time[i] = 0.0
		_parked[i] = false
		_needs_target[i] = false
	for _it in 30:
		for i in n:
			var away := _idle_target[i] - lp
			if away.length() < PARK_MIN_GAP:
				_idle_target[i] = lp + (away.normalized() if away.length() > 1e-3 else Vector2.RIGHT.rotated(i)) * PARK_MIN_GAP
			for j in range(i + 1, n):
				var d := _idle_target[i] - _idle_target[j]
				var dist := d.length()
				if dist < PARK_MIN_GAP:
					var dir := d / dist if dist > 1e-3 else Vector2.RIGHT.rotated(2.39996 * i)
					var push := (PARK_MIN_GAP - dist) * 0.5
					_idle_target[i] += dir * push
					_idle_target[j] -= dir * push
	for i in n:
		if not _visible_wide(pos[i], _idle_target[i]):
			_idle_target[i] = pos[i]

## One figure joins a standing troop: the free spot nearest to where it is
## (candidates on rings around the leader, at least PARK_MIN_GAP from everyone).
func _relaxed_spot(i: int, p: Vector2, lp: Vector2) -> Vector2:
	var others: Array[Vector2] = [lp]
	for j in _members.size():
		if j != i:
			others.append(_idle_target[j] if not _needs_target[j] else _members[j].pos2())
	var cands: Array[Vector2] = [p]
	for ring in range(2, 13):
		var r := ring * 0.5
		var steps := 8 + ring * 2
		for k in steps:
			cands.append(lp + Vector2.RIGHT.rotated(TAU * k / steps) * r)
	cands.sort_custom(func(a, b): return p.distance_squared_to(a) < p.distance_squared_to(b))
	for c in cands:
		var free := true
		for o in others:
			if c.distance_to(o) < PARK_MIN_GAP:
				free = false
				break
		if free and _visible_wide(p, c):
			return c
	return p

## Soft body contact between followers: pairs closer than BODY_GAP are nudged apart
## (move_and_collide, so nobody is pushed into a wall). Figures never pass through each other.
func _resolve_overlaps() -> void:
	for _it in OVERLAP_ITERATIONS:
		var any := false
		for i in _members.size():
			for j in range(i + 1, _members.size()):
				var a := _members[i]
				var b := _members[j]
				var d := a.pos2() - b.pos2()
				var dist := d.length()
				if dist >= BODY_GAP:
					continue
				any = true
				var dir := d / dist if dist > 1e-4 else Vector2.RIGHT.rotated(2.39996 * i)
				# a parked figure holds its ground; the moving one steps aside
				var wa := 0.0 if _parked[i] else (1.0 if _parked[j] else 0.5)
				var wb := 0.0 if _parked[j] else (1.0 if _parked[i] else 0.5)
				if wa == 0.0 and wb == 0.0:
					wa = 0.5
					wb = 0.5
				var corr := dir * (BODY_GAP - dist)
				a.move_and_collide(Vector3(corr.x, 0, corr.y) * wa)
				b.move_and_collide(Vector3(-corr.x, 0, -corr.y) * wb)
				a.global_position.y = 0.0
				b.global_position.y = 0.0
		if not any:
			return

func is_regrouping() -> bool:
	if _regroup_time <= 0.0:
		return false
	for path in _regroup_path:
		if not path.is_empty():
			return true
	return false

func members() -> Array[TroopMember]:
	return _members

func cycle_shape() -> void:
	shape = ((shape + 1) % 3) as FollowModes.Shape

func _physics_process(delta: float) -> void:
	if leader == null:
		return
	_clock += delta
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
	var was_idle := idle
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
	var boost := cap * REGROUP_SPEED_MUL
	if _regroup_time > 0.0:
		_regroup_time -= delta
		_repath_timer += delta
		if _repath_timer >= REGROUP_REPATH:
			_repath_timer = 0.0
			_update_regroup_paths()
	var centroid := Vector2.ZERO
	for p in pos:
		centroid += p
	centroid /= n
	var behind := lp + Vector2(0, 1).rotated(heading) * Tuning.spacing * 2.0
	if idle and not was_idle:
		_plan_idle_targets(pos, offs, lp)
	for i in n:
		var m := _members[i]
		var slot := FollowModes.to_world(offs[i], lp, heading)
		var moved := pos[i].distance_to(_prev_pos[i]) / delta if _prev_pos.size() == n else 99.0
		_stuck[i] = _stuck[i] + delta if (moved < 0.4 and pos[i].distance_to(slot) > 1.5) else 0.0
		slot = _reachable(i, pos[i], slot, lp)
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
				var seek := _reachable(i, pos[i], behind, lp)
				desired = FollowModes.swarm_velocity(i, pos_l, vel_l, seek, t) * m.speed_mul
		if mode != Mode.SWARM:
			desired += FollowModes.separation(i, pos_l, Tuning.separation_radius) * cap
		desired = _leader_avoid(pos[i], lp, desired, cap)
		desired = FollowModes.clamp_vec(desired, cap * minf(m.speed_mul, 1.0) if mode == Mode.FORMATION else cap)
		var regroup_w: Variant = _regroup_waypoint(i, pos[i], lp) if _regroup_time > 0.0 else null
		if regroup_w != null:
			_parked[i] = false
			_needs_target[i] = true
			desired = (regroup_w - pos[i]).normalized() * boost + FollowModes.separation(i, pos_l, Tuning.separation_radius) * cap
			if _net_v.size() > i:
				_net_v[i] = desired
			m.face_dir = Vector2.ZERO
			m.steer(desired, boost, delta)
			continue
		if not idle:
			_parked[i] = false
			m.face_dir = Vector2.ZERO
			m.steer(desired, cap, delta)
			continue
		# standing troop: walk calmly to a fixed spot (planned once, overlap-free), then park
		if _needs_target[i]:
			_needs_target[i] = false
			_walk_time[i] = 0.0
			_idle_target[i] = _relaxed_spot(i, pos[i], lp)
			_parked[i] = false
		if not _parked[i]:
			_walk_time[i] += delta
			if _walk_time[i] > IDLE_WALK_GIVEUP:
				_idle_target[i] = pos[i]  # blocked on the way: this is my spot now
			if pos[i].distance_to(_idle_target[i]) < PARK_ARRIVE:
				_parked[i] = true
				_park_face[i] = pos[i] - centroid
			else:
				m.face_dir = Vector2.ZERO
				# line of sight to the spot was checked when planning: no feelers (they fought the arrive)
				m.steer(FollowModes.arrive(pos[i], vel[i], _idle_target[i], IDLE_MOVE_SPEED), cap, delta, false)
				continue
		# parked: stand still, slow look-around with its own rhythm
		var w := IDLE_LOOK_SPEED * (0.7 + 0.15 * (i % 4))
		m.face_dir = _park_face[i].rotated(sin(_clock * w + i * 1.7) * IDLE_LOOK_ANGLE)
		m.steer(Vector2.ZERO, cap, delta, false)
	_resolve_overlaps()
	_prev_pos = pos
