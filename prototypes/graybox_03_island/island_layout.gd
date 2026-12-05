class_name IslandLayout
extends RefCounted
## Level 1 on Alex' Meshy island (05.12.): the terrain is the Meshy model, turned so the bay opens
## to the north-east like the reference; heights, cliffs and walkability are read straight from
## its mesh. On top: villages, staircases, ambushes. Movement stays flat (Graybox 1); heights are
## visual. Plan: docs/superpowers/plans/2026-12-05-graybox-03-island-step1.md

const TERRAIN := "res://assets/models/island/island_terrain.glb"
const T_YAW := 135.0        ## degrees, bay to the north-east
const T_SCALE := 130.0      ## metres across
const T_SY := 1.3           ## cliffs a bit taller than the model
const T_LIFT := 6.9         ## puts the model's sand rim just above the sea (y 0)

const X0 := -72.0
const Z0 := -76.0
const W := 144
const H := 132
const SEA_FLOOR := -9.0
const MAX_STEP := 1.7       ## per 1 m cell: the model's decorative grooves stay walkable, cliffs (4 m+) do not

const SPAWN := Vector3(-46, 0, -6)
const GOAL := Vector3(44, 0, -22)
const BIG_FIGHT := Vector3(0, 0, 4)

## Staircases over the cliffs: [top/start, bottom/end, width]; heights come from the terrain.
const RAMPS := [
	[Vector3(-38, 0, 9), Vector3(-43, 0, 23), 3.6],    # village → forest terrace
	[Vector3(-8, 0, 36), Vector3(-6, 0, 24), 3.6],     # forest terrace → battle plateau
	[Vector3(-30, 0, -26), Vector3(-24, 0, -36), 3.2], # village → pasture
]

## Bridges: [from, to, width] – the battle plateau's gate down onto the east arm.
## Optional 4th/5th entries fix an end height (NAN = from the terrain) – the pier ends just above the sea.
const BRIDGES := [[Vector3(20, 0, 6), Vector3(32, 0, 8), 3.6], [Vector3(39.5, 0, -25), Vector3(26, 0, -30), 3.0, NAN, 1.5]]

const MAIN_PATH := [SPAWN, Vector3(-40, 0, 4), Vector3(-38, 0, 9), Vector3(-40.5, 0, 16), Vector3(-43, 0, 23), Vector3(-41, 0, 29), Vector3(-35, 0, 34),
	Vector3(-20, 0, 36), Vector3(-8, 0, 36), Vector3(-7, 0, 30), Vector3(-6, 0, 24), Vector3(-3, 0, 14), BIG_FIGHT,
	Vector3(12, 0, 5), Vector3(20, 0, 6), Vector3(26, 0, 7), Vector3(32, 0, 8), Vector3(38, 0, 0), Vector3(42, 0, -12), GOAL]

## Trodden paths drawn on the ground (flat parts only; stairs and bridges are built).
const PATHS := [
	[SPAWN, Vector3(-40, 0, 4), Vector3(-38, 0, 8.5)],
	[Vector3(-44, 0, -12), Vector3(-34, 0, -22), Vector3(-30, 0, -25.5)],
	[Vector3(-24, 0, -36.5), Vector3(-14, 0, -46), Vector3(-6, 0, -52)],
	[Vector3(-43, 0, 23.5), Vector3(-41, 0, 29), Vector3(-35, 0, 34), Vector3(-20, 0, 36), Vector3(-8, 0, 36.5)],
	[Vector3(-6, 0, 23.5), Vector3(-3, 0, 14), BIG_FIGHT, Vector3(12, 0, 5), Vector3(20, 0, 6)],
	[Vector3(32, 0, 8), Vector3(38, 0, 0), Vector3(42, 0, -12), GOAL],
	[Vector3(32, 0, 8), Vector3(34, 0, 22), Vector3(28, 0, 38)],
	[Vector3(42, 0, -12), Vector3(41, 0, -20), Vector3(39.5, 0, -24.5)],
]

## Ambushes (each happens once): [name, position, optional detour?]
## [name, trigger point, detour?, enemies, berserker?]
const AMBUSHES := [
	["Waldrand", Vector3(-22, 0, 35), false, ["grunt", "grunt", "grunt", "grunt", "enemy_archer", "enemy_archer"], false],
	["Weide", Vector3(-8, 0, -50), true, ["grunt", "grunt", "grunt", "enemy_archer", "enemy_archer", "enemy_archer"], false],
	["Tor", Vector3(26, 0, 7), false, ["grunt", "grunt", "grunt", "grunt", "enemy_archer"], true],
	["Steg", Vector3(37.6, 0, -25.7), true, ["grunt", "grunt", "grunt", "grunt", "grunt", "enemy_archer", "enemy_archer"], false],
	["Südweiden", Vector3(28, 0, 36), true, ["grunt", "grunt", "grunt", "grunt", "grunt", "enemy_archer", "enemy_archer"], false],
]
## The big fight in the arena: wave 1 waits in the mud, wave 2 (with the berserker) storms in
## through the palisade gate once wave 1 is down to WAVE_AT fighters.
const BIG_FIGHT_TRIGGER := 9.0
const BIG_WAVES := [
	{"enemies": ["grunt", "grunt", "grunt", "grunt", "grunt", "enemy_archer", "enemy_archer"], "berserker": false},
	{"enemies": ["grunt", "grunt", "grunt", "enemy_archer", "enemy_archer"], "berserker": true},
]
const WAVE_AT := 2
## The palisade gate on the battle plateau's east side (shut until the big fight is won).
const GATE := [Vector3(14.5, 0, 1.5), Vector3(14.5, 0, 10.5)]

## Bag pieces an ambush can drop (they take effect once the bag becomes a deck – design decision 1).
const LOOT := ["Würfel (W8)", "Knochen", "Münze", "Runentafel", "Wolfszahn"]

var _h := PackedFloat32Array()      # terrain height at grid vertices (from the Meshy mesh)
var _walk_h := PackedFloat32Array() # where figures stand (bridges lift them)
var _bridge := PackedByteArray()   # 1 bridge deck, 2 staircase (walkable however steep)
var _runs: Array = []              # per ramp, then per bridge: [ha, hb, span, arch]

const BRIDGE_ARCH := 0.7           # a bridge between two cliffs rises a little in the middle

func _init() -> void:
	_build()

func _idx(i: int, j: int) -> int:
	return j * (W + 1) + i

## World transform of the terrain node (the model's own node transform comes on top).
static func terrain_transform() -> Transform3D:
	var b := Basis(Vector3.UP, deg_to_rad(T_YAW)).scaled(Vector3(T_SCALE, T_SCALE * T_SY, T_SCALE))
	return Transform3D(b, Vector3(0, T_LIFT, 0))

func _build() -> void:
	var n := (W + 1) * (H + 1)
	_h.resize(n)
	_bridge.resize(n)
	var scene: Node3D = (load(TERRAIN) as PackedScene).instantiate()
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var tm := mi.mesh.generate_triangle_mesh()
	var to_world := terrain_transform() * mi.transform
	var to_model := to_world.affine_inverse()
	var down := (to_model.basis * Vector3.DOWN).normalized()
	for j in H + 1:
		for i in W + 1:
			var o := to_model * Vector3(X0 + i, 60.0, Z0 + j)
			var r := tm.intersect_ray(o, down)
			_h[_idx(i, j)] = (to_world * (r["position"] as Vector3)).y if not r.is_empty() else SEA_FLOOR
	scene.free()
	var base := _h.duplicate()
	for r in RAMPS:
		_ramp(base, r[0], r[1], r[2])
	_walk_h = _h.duplicate()
	for b in BRIDGES:
		_bridge_deck(base, b[0], b[1], b[2], b[3] if b.size() > 3 else NAN, b[4] if b.size() > 4 else NAN)

## Height of the plateau a stair end stands on (looks a little inward so edges don't blur it).
func _end_height(base: PackedFloat32Array, a: Vector3, b: Vector3) -> float:
	var d := Vector2(b.x - a.x, b.z - a.z).normalized()
	return _sample(base, a.x - d.x * 0.8, a.z - d.y * 0.8)

## Where along a→b (0..1) the walk leaves the higher plateau: stairs/bridges start at the cliff edge.
func _edge_t(base: PackedFloat32Array, a: Vector3, b: Vector3, ha: float, hb: float) -> Vector2:
	var hi := maxf(ha, hb)
	var t0 := 0.0
	var t1 := 1.0
	if ha > hb:
		for k in 101:
			var t := k / 100.0
			if _sample(base, lerpf(a.x, b.x, t), lerpf(a.z, b.z, t)) < hi - 0.5:
				t0 = maxf(t - 0.02, 0.0)
				break
	else:
		for k in 101:
			var t := 1.0 - k / 100.0
			if _sample(base, lerpf(a.x, b.x, t), lerpf(a.z, b.z, t)) < hi - 0.5:
				t1 = minf(t + 0.02, 1.0)
				break
	return Vector2(t0, t1)

## Height along a→b: flat on the high plateau, then a straight run down to the low end.
func _run_height(t: float, ha: float, hb: float, span: Vector2) -> float:
	if ha > hb:
		return ha if t <= span.x else lerpf(ha, hb, clampf((t - span.x) / maxf(1.0 - span.x, 0.01), 0.0, 1.0))
	return hb if t >= span.y else lerpf(ha, hb, clampf(t / maxf(span.y, 0.01), 0.0, 1.0))

## Deck/stair height at t (0 = first point, 1 = second) of run r: RAMPS first, then BRIDGES.
## The meshes are built from this, so what figures stand on and what is drawn are the same.
func run_height(r: int, t: float) -> float:
	var q: Array = _runs[r]
	var span: Vector2 = q[2]
	var arch: float = q[3]
	if arch > 0.0:
		return lerpf(q[0], q[1], t) + arch * sin(PI * clampf(t, 0.0, 1.0))
	return _run_height(t, q[0], q[1], span)

func _ramp(base: PackedFloat32Array, a: Vector3, b: Vector3, w: float) -> void:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ha := _end_height(base, a, b)
	var hb := _end_height(base, b, a)
	var span := _edge_t(base, a, b, ha, hb)
	_runs.append([ha, hb, span, 0.0])
	var r := _runs.size() - 1
	var d := b2 - a2
	var len := d.length()
	var dir := d / len
	for j in H + 1:
		for i in W + 1:
			var p := Vector2(X0 + i, Z0 + j)
			var t := (p - a2).dot(dir) / len
			if t >= -0.1 and t <= 1.1 and absf((p - a2).cross(dir)) <= w / 2.0 + 0.5:
				_h[_idx(i, j)] = run_height(r, clampf(t, 0.0, 1.0))
				if absf((p - a2).cross(dir)) <= w / 2.0 and t >= 0.0 and t <= 1.0:
					_bridge[_idx(i, j)] = 2

func _bridge_deck(base: PackedFloat32Array, a: Vector3, b: Vector3, w: float, fix_a := NAN, fix_b := NAN) -> void:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ha := _end_height(base, a, b) if is_nan(fix_a) else fix_a
	var hb := _end_height(base, b, a) if is_nan(fix_b) else fix_b
	var arch := BRIDGE_ARCH if is_nan(fix_a) and is_nan(fix_b) else 0.0
	# a bridge between two cliffs spans straight across; a pier runs flat out, then down to the sea
	var span := _edge_t(base, a, b, ha, hb) if arch == 0.0 else Vector2(0, 1)
	_runs.append([ha, hb, span, arch])
	var r := _runs.size() - 1
	var d := b2 - a2
	var len := d.length()
	var dir := d / len
	for j in H + 1:
		for i in W + 1:
			var p := Vector2(X0 + i, Z0 + j)
			var t := (p - a2).dot(dir) / len
			if t >= -0.05 and t <= 1.05 and absf((p - a2).cross(dir)) <= w / 2.0:
				var k := _idx(i, j)
				_walk_h[k] = run_height(r, clampf(t, 0.0, 1.0)) + 0.2
				_bridge[k] = 1

static func _dist_polyline(p: Vector2, pts: Array) -> float:
	var best := INF
	for k in pts.size() - 1:
		var a := Vector2(pts[k].x, pts[k].z)
		var b := Vector2(pts[k + 1].x, pts[k + 1].z)
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best

func _sample(arr: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf(x - X0, 0.0, W - 0.001)
	var fz := clampf(z - Z0, 0.0, H - 0.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var a := lerpf(arr[_idx(i, j)], arr[_idx(i + 1, j)], tx)
	var b := lerpf(arr[_idx(i, j + 1)], arr[_idx(i + 1, j + 1)], tx)
	return lerpf(a, b, tz)

func height(x: float, z: float) -> float:
	return _sample(_h, x, z)

## Plateau height without interpolating across cliff edges (props near an edge).
func level_at(x: float, z: float) -> float:
	var i := clampi(int(round(x - X0)), 0, W)
	var j := clampi(int(round(z - Z0)), 0, H)
	return _walk_h[_idx(i, j)]

func walk_height(x: float, z: float) -> float:
	return _sample(_walk_h, x, z)

func is_bridge(x: float, z: float) -> bool:
	var i := clampi(int(round(x - X0)), 0, W)
	var j := clampi(int(round(z - Z0)), 0, H)
	return _bridge[_idx(i, j)] == 1

func is_stair(x: float, z: float) -> bool:
	var i := clampi(int(round(x - X0)), 0, W)
	var j := clampi(int(round(z - Z0)), 0, H)
	return _bridge[_idx(i, j)] == 2

## A 1 m cell can be walked when it is dry land (or a bridge) and not steeper than MAX_STEP.
func walkable(x: float, z: float) -> bool:
	if x <= X0 or x >= X0 + W or z <= Z0 or z >= Z0 + H:
		return false
	if is_bridge(x, z):
		return true
	return cell_walkable(int(x - X0), int(z - Z0))

func cell_walkable(i: int, j: int) -> bool:
	if i < 0 or j < 0 or i >= W or j >= H:
		return false
	var c := [_h[_idx(i, j)], _h[_idx(i + 1, j)], _h[_idx(i, j + 1)], _h[_idx(i + 1, j + 1)]]
	var lo: float = c.min()
	var hi: float = c.max()
	if lo < 0.6:
		return false   # water or sea
	if is_bridge(X0 + i + 0.5, Z0 + j + 0.5) or on_stairs(X0 + i + 0.5, Z0 + j + 0.5):
		return true
	return hi - lo <= MAX_STEP

## Geometric test (not the rounded grid): is this point on a staircase's tread band?
func on_stairs(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for r in RAMPS:
		var a := Vector2(r[0].x, r[0].z)
		var b := Vector2(r[1].x, r[1].z)
		var d := b - a
		var t := (p - a).dot(d) / d.length_squared()
		if t >= -0.03 and t <= 1.03 and absf((p - a).cross(d.normalized())) <= float(r[2]) / 2.0:
			return true
	return false

## Distance to the nearest path, staircase or bridge (keeps trees and rocks off the way).
func path_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := INF
	for sp in PATHS:
		d = minf(d, _dist_polyline(p, sp))
	for r in RAMPS + BRIDGES:
		d = minf(d, _dist_polyline(p, [r[0], r[1]]) - float(r[2]) / 2.0 + 1.5)
	return d
