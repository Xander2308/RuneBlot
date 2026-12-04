class_name FollowModes
extends RefCounted
## Pure steering math on the XZ plane (Vector2: x = world x, y = world z).
## Leader-local frame: leader faces −Y, so "behind the leader" is +Y.

enum Shape { WEDGE, LINE, CIRCLE }

const SHAPE_NAMES := ["Keil", "Linie", "Kreis"]

## Local slot offsets, front slots first.
static func formation_offsets(shape: int, count: int, spacing: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	match shape:
		Shape.WEDGE:
			var pairs := count / 2
			for r in range(1, pairs + 1):
				out.append(Vector2(-r * spacing * 0.7, r * spacing))
				out.append(Vector2(r * spacing * 0.7, r * spacing))
			if count % 2 == 1:
				out.append(Vector2(0, spacing * 1.5))
		Shape.LINE:
			for i in count:
				out.append(Vector2((i - (count - 1) / 2.0) * spacing, spacing))
		Shape.CIRCLE:
			var r := maxf(spacing, spacing * count / TAU)
			var c := Vector2(0, r + spacing)
			for i in count:
				var a := TAU * i / count
				out.append(c + Vector2(sin(a), -cos(a)) * r)
	out.sort_custom(func(a, b): return a.y < b.y)
	return out

static func to_world(offset: Vector2, leader_pos: Vector2, heading: float) -> Vector2:
	return leader_pos + offset.rotated(heading)

## Desired velocity toward target, slowing inside 2 m.
static func arrive(pos: Vector2, _vel: Vector2, target: Vector2, max_speed: float) -> Vector2:
	var d := target - pos
	var dist := d.length()
	if dist < 0.05:
		return Vector2.ZERO
	return d / dist * max_speed * minf(1.0, dist / 2.0)

## Hooke spring force on a toward/away from b.
static func spring(a: Vector2, b: Vector2, rest: float, k: float) -> Vector2:
	var d := b - a
	var dist := d.length()
	if dist < 1e-6:
		return Vector2.ZERO
	return d / dist * (dist - rest) * k

static func nearest(i: int, positions: Array[Vector2], k: int) -> Array[int]:
	var idx: Array[int] = []
	for j in positions.size():
		if j != i:
			idx.append(j)
	var p := positions[i]
	idx.sort_custom(func(a, b): return p.distance_squared_to(positions[a]) < p.distance_squared_to(positions[b]))
	return idx.slice(0, mini(k, idx.size()))

## Elastic net: springs to neighbours + anchor spring, damped, integrated over delta.
## Damping acts on velocity relative to frame_vel (the leader's), so the net travels with the troop.
static func net_velocity(i: int, positions: Array[Vector2], velocities: Array[Vector2], anchor: Vector2, neighbors: Array[int], t: Dictionary, delta: float, frame_vel := Vector2.ZERO) -> Vector2:
	var p := positions[i]
	var v := velocities[i]
	var f := Vector2.ZERO
	for j in neighbors:
		f += spring(p, positions[j], t["spacing"], t["net_stiffness"])
	f += spring(p, anchor, 0.0, t["net_anchor"])
	f -= (v - frame_vel) * float(t["net_damping"])
	return clamp_vec(v + f * delta, _cap(t))

## Boids: cohesion, separation, alignment, seek.
static func swarm_velocity(i: int, positions: Array[Vector2], velocities: Array[Vector2], seek_target: Vector2, t: Dictionary) -> Vector2:
	var p := positions[i]
	var n := positions.size()
	var centroid := Vector2.ZERO
	var avg_v := Vector2.ZERO
	for j in n:
		if j != i:
			centroid += positions[j]
			avg_v += velocities[j]
	if n > 1:
		centroid /= n - 1
		avg_v /= n - 1
	var cap := _cap(t)
	var to_t := seek_target - p
	var seek := Vector2.ZERO
	if to_t.length() > 0.05:
		seek = to_t.normalized() * cap * minf(1.0, to_t.length() / 3.0) * float(t["swarm_seek"]) / 2.0
	var desired: Vector2 = seek
	desired += (centroid - p) * float(t["swarm_cohesion"]) if n > 1 else Vector2.ZERO
	desired += avg_v * float(t["swarm_alignment"]) * 0.5
	desired += separation(i, positions, float(t["separation_radius"]) * 2.0) * float(t["swarm_separation"]) * 2.0
	return clamp_vec(desired, cap)

## Push away from neighbours closer than radius, stronger when closer.
static func separation(i: int, positions: Array[Vector2], radius: float) -> Vector2:
	var p := positions[i]
	var out := Vector2.ZERO
	for j in positions.size():
		if j == i:
			continue
		var d := p - positions[j]
		var dist := d.length()
		if dist >= radius:
			continue
		var dir := d / dist if dist > 1e-4 else Vector2.RIGHT.rotated(2.39996 * (i - j))
		out += dir * (1.0 - dist / radius)
	return out

static func clamp_vec(v: Vector2, max_len: float) -> Vector2:
	if not (is_finite(v.x) and is_finite(v.y)):
		return Vector2.ZERO
	return v.limit_length(max_len)

static func _cap(t: Dictionary) -> float:
	return float(t["leader_max_speed"]) * float(t["member_speed_factor"])
