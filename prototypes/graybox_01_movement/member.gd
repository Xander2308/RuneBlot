class_name TroopMember
extends CharacterBody3D
## One troop figure: kinematic capsule on layer 2, collides with obstacles (layer 1) only.

enum Role { LEADER, SHIELD, WARRIOR, ARCHER, MAGE }

const ROLE_COLORS := {
	Role.LEADER: Color(0.93, 0.74, 0.2),
	Role.SHIELD: Color(0.25, 0.45, 0.85),
	Role.WARRIOR: Color(0.82, 0.27, 0.24),
	Role.ARCHER: Color(0.3, 0.68, 0.32),
	Role.MAGE: Color(0.6, 0.35, 0.8),
}
const ROLE_SPEED := { Role.LEADER: 1.0, Role.SHIELD: 0.95, Role.WARRIOR: 1.0, Role.ARCHER: 1.05, Role.MAGE: 0.9 }
static var accel := 50.0       ## m/s² followers reach their wanted speed (the island sets a heavier value)
static var turn_speed := 10.0
const IDLE_TURN_SPEED := 2.0
const IDLE_MAX_TURN := 0.6  ## rad/s cap for idle head turns
const DEADBAND := 0.15  ## m/s; below this a figure stands still
const FEELER_MIN_INTENT := 0.5  ## m/s; feelers only act when the figure really wants to move

var role: Role = Role.WARRIOR
var speed_mul := 1.0
var face_dir := Vector2.ZERO  ## if set (idle), figure turns to this direction

func setup(r: Role, rng: RandomNumberGenerator) -> void:
	role = r
	speed_mul = ROLE_SPEED[r] * rng.randf_range(0.95, 1.05)
	# followers: layer 2, collide with obstacles (1), each other (2) and the leader (4); leader: layer 4, obstacles only
	collision_layer = 4 if r == Role.LEADER else 2
	collision_mask = 1 if r == Role.LEADER else 1 | 2 | 4  # followers also bump into each other
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var h := 1.7 if r == Role.LEADER else 1.4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = h
	cs.shape = cap
	cs.position.y = h / 2.0
	add_child(cs)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ROLE_COLORS[r]
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.35
	cm.height = h
	cm.material = mat
	mi.mesh = cm
	mi.position.y = h / 2.0
	add_child(mi)
	var nose := MeshInstance3D.new()  # shows facing (−Z is forward)
	var nb := BoxMesh.new()
	nb.size = Vector3(0.18, 0.18, 0.3)
	var nm := StandardMaterial3D.new()
	nm.albedo_color = ROLE_COLORS[r].darkened(0.45)
	nb.material = nm
	nose.mesh = nb
	nose.position = Vector3(0, h * 0.72, -0.38)
	add_child(nose)

func vel2() -> Vector2:
	return Vector2(velocity.x, velocity.z)

func pos2() -> Vector2:
	return Vector2(global_position.x, global_position.z)

## Accelerate toward desired velocity (+ obstacle feelers), clamp, move.
func steer(desired: Vector2, cap: float, delta: float, use_feelers := true) -> void:
	if use_feelers:
		desired += _feeler_push(desired)
	if desired.length() < DEADBAND:
		desired = Vector2.ZERO
	var v := vel2().move_toward(desired, accel * delta)
	v = FollowModes.clamp_vec(v, cap)
	velocity = Vector3(v.x, 0, v.y)
	move_and_slide()
	global_position.y = 0.0
	_turn(delta)

func _turn(delta: float) -> void:
	var dir := vel2()
	var rate := turn_speed
	if dir.length() < 0.3:
		dir = face_dir
		rate = IDLE_TURN_SPEED  # standing figures turn their heads calmly
	if dir.length() < 0.01:
		return
	var target := atan2(-dir.x, -dir.y)
	var step := angle_difference(rotation.y, target) * (1.0 - exp(-rate * delta))
	if rate == IDLE_TURN_SPEED:
		step = clampf(step, -IDLE_MAX_TURN * delta, IDLE_MAX_TURN * delta)
	rotation.y += step

func _feeler_push(desired: Vector2) -> Vector2:
	# feelers look where the figure WANTS to go (not where it currently drifts):
	# using the current velocity made figures flip back and forth near obstacles
	if desired.length() < FEELER_MIN_INTENT or not is_inside_tree():
		return Vector2.ZERO
	var space := get_world_3d().direct_space_state
	var fwd := desired.normalized()
	var push := Vector2.ZERO
	var origin := global_position + Vector3(0, 0.3, 0)
	var length := Tuning.obstacle_feeler
	for ang in [0.0, deg_to_rad(35), -deg_to_rad(35)]:
		var d := fwd.rotated(ang)
		var q := PhysicsRayQueryParameters3D.create(origin, origin + Vector3(d.x, 0, d.y) * length, 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var n := Vector2(hit.normal.x, hit.normal.z)
		var dist := origin.distance_to(hit.position)
		var strength := Tuning.obstacle_push * (1.0 - dist / length)
		push += n * strength
		# slide around the obstacle instead of pushing straight back (avoids dead ends)
		var tangent := n.orthogonal()
		var side := tangent.dot(fwd)
		if absf(side) < 0.05:
			side = 1.0 if int(role) % 2 == 0 else -1.0
		push += tangent * signf(side) * strength
	return push
