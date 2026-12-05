class_name IslandLayout
extends RefCounted
## Level 1 as data, traced from Alex' island reference (05.12.): a round island standing high out
## of the sea on steep cliffs, a bay top right, a river bending from the bay to the south shore,
## stacked plateaus (village + pasture on top, the battle plateau in the middle, the forest
## terrace and the beach below, the east lowland with the goal village across the river),
## wooden staircases over the cliffs and two bridges. Movement stays flat (Graybox 1); heights
## are visual. Plan: docs/superpowers/plans/2026-12-05-graybox-03-island-step1.md

const X0 := -64.0
const Z0 := -46.0
const W := 128
const H := 92
const SEA_FLOOR := -9.0
const BASE := 7.0           ## forest terrace / east lowland
const RIVER_BED := -1.5
const RIVER_W := 5.0
const MAX_STEP := 0.75      ## height change across one cell a figure can still walk

const SPAWN := Vector3(-40, 0, -20)
const GOAL := Vector3(46, 0, -10)
const BIG_FIGHT := Vector3(2, 0, -3)

## The island's shore (cliff top), with the bay notch top right.
const OUTLINE := [Vector2(-58, -6.5), Vector2(-53, -23), Vector2(-43, -32), Vector2(-25, -37), Vector2(-10, -41),
	Vector2(8.5, -40), Vector2(11, -28), Vector2(16, -19), Vector2(21, -16), Vector2(27, -21), Vector2(32, -30), Vector2(36, -38), Vector2(45, -33), Vector2(53, -23),
	Vector2(59, -5), Vector2(58, 16), Vector2(50, 36), Vector2(30, 41), Vector2(5, 41), Vector2(-20, 40),
	Vector2(-38, 36), Vector2(-52, 25), Vector2(-58, 10)]

## Plateaus: [name, polygon, height]. Later entries sit on top.
const TERRACES := [
	["Strand", [Vector2(-44, 31), Vector2(-22, 35), Vector2(0, 36), Vector2(8, 38), Vector2(6, 44), Vector2(-24, 44), Vector2(-46, 38)], 1.2],
	["Steg", [Vector2(24, -16), Vector2(28.5, -20.5), Vector2(33, -18), Vector2(30, -13)], 1.2],
	["Kampfplateau", [Vector2(-15, -18), Vector2(-2.5, -21), Vector2(10, -18), Vector2(17, -12), Vector2(19, -3), Vector2(16, 6.5),
		Vector2(10, 12), Vector2(-5, 12), Vector2(-15, 6.5), Vector2(-20, -3), Vector2(-18, -13)], 12.0],
	["Dorf links", [Vector2(-56, -10), Vector2(-51, -24), Vector2(-41, -31), Vector2(-26, -32), Vector2(-22, -24), Vector2(-21.5, -14),
		Vector2(-24, -9), Vector2(-36, -6.5), Vector2(-48, 0)], 15.5],
	["Weide", [Vector2(-27, -33), Vector2(-21, -34), Vector2(0, -39), Vector2(7.6, -38), Vector2(7.6, -30), Vector2(-2.5, -26), Vector2(-22.5, -23)], 15.5],
	["Dorf rechts", [Vector2(37, -30), Vector2(46, -30), Vector2(55, -18), Vector2(56, 0), Vector2(48, 6.5), Vector2(36, 5), Vector2(31, -6.5), Vector2(34, -20)], 10.0],
]

## River centre line: from the bay down to the south shore.
const RIVER := [Vector3(19, 0, -22), Vector3(21, 0, -13), Vector3(27, 0, -4), Vector3(26, 0, 4), Vector3(18, 0, 12),
	Vector3(8, 0, 18), Vector3(4, 0, 23), Vector3(3.5, 0, 32), Vector3(4, 0, 46)]

## Staircases over the cliffs: [top/start, bottom/end, width]; heights come from the plateaus.
const RAMPS := [
	[Vector3(-34, 0, -8), Vector3(-38, 0, 4), 3.6],    # village → forest terrace
	[Vector3(-12, 0, 22), Vector3(-4, 0, 10), 3.6],    # forest terrace → battle plateau
	[Vector3(34, 0, 10), Vector3(40, 0, 4), 3.6],      # east lowland → goal village
	[Vector3(36, 0, -15), Vector3(30.5, 0, -17), 3.0],   # goal village → docks
]

## Bridges: [from, to, width]. The first runs down from the plateau gate over the river.
const BRIDGES := [[Vector3(15.5, 0, 3), Vector3(30, 0, 8), 3.6], [Vector3(-1.5, 0, 26), Vector3(9, 0, 26), 3.2]]

const MAIN_PATH := [SPAWN, Vector3(-36, 0, -12), Vector3(-34, 0, -8), Vector3(-36, 0, -2), Vector3(-38, 0, 4), Vector3(-34, 0, 9),
	Vector3(-26, 0, 14), Vector3(-18, 0, 19), Vector3(-12, 0, 22), Vector3(-8, 0, 16), Vector3(-4, 0, 10), Vector3(-2, 0, 4),
	BIG_FIGHT, Vector3(10, 0, 0), Vector3(15.5, 0, 3), Vector3(22.75, 0, 5.5), Vector3(30, 0, 8), Vector3(34, 0, 10),
	Vector3(37, 0, 7), Vector3(40, 0, 4), Vector3(44, 0, -4), GOAL]

## Trodden paths drawn on the ground (flat parts only; stairs and bridges are built).
const PATHS := [
	[SPAWN, Vector3(-36, 0, -12), Vector3(-34, 0, -8.5)],
	[Vector3(-36, 0, -14), Vector3(-25, 0, -22), Vector3(-12, 0, -30), Vector3(-4, 0, -32)],
	[Vector3(-38, 0, 4.5), Vector3(-34, 0, 9), Vector3(-26, 0, 14), Vector3(-18, 0, 19), Vector3(-12, 0, 22.5)],
	[Vector3(-12, 0, 22.5), Vector3(-6, 0, 26), Vector3(-1.5, 0, 26)],
	[Vector3(-4, 0, 10), Vector3(-2, 0, 4), BIG_FIGHT, Vector3(10, 0, 0), Vector3(15.5, 0, 3)],
	[Vector3(30, 0, 8), Vector3(34, 0, 10)],
	[Vector3(30, 0, 8), Vector3(24, 0, 18), Vector3(14, 0, 26), Vector3(9, 0, 26)],
	[Vector3(40, 0, 4), Vector3(44, 0, -4), GOAL],
	[Vector3(44, 0, -4), Vector3(40, 0, -12), Vector3(36, 0, -15)],
]

## Ambushes (each happens once): [name, position, optional detour?]
const AMBUSHES := [
	["Waldrand", Vector3(-26, 0, 14), false],
	["Weide", Vector3(-6, 0, -32), true],
	["Brücke", Vector3(26, 0, 6.8), false],
	["Steg", Vector3(28.5, 0, -17), true],
	["Südweiden", Vector3(20, 0, 24), true],
]

var _h := PackedFloat32Array()      # terrain height at grid vertices (sharp plateaus)
var _walk_h := PackedFloat32Array() # where figures stand (bridges lift them)
var _bridge := PackedByteArray()   # 1 bridge deck, 2 staircase (walkable however steep)

func _init() -> void:
	_build()

func _idx(i: int, j: int) -> int:
	return j * (W + 1) + i

func _build() -> void:
	var n := (W + 1) * (H + 1)
	_h.resize(n)
	_bridge.resize(n)
	var outline := PackedVector2Array(OUTLINE)
	var polys: Array[PackedVector2Array] = []
	for t in TERRACES:
		polys.append(PackedVector2Array(t[1]))
	for j in H + 1:
		for i in W + 1:
			var p := Vector2(X0 + i, Z0 + j)
			var h := SEA_FLOOR
			if Geometry2D.is_point_in_polygon(p, outline):
				h = BASE
			for k in TERRACES.size():
				if Geometry2D.is_point_in_polygon(p, polys[k]):
					h = TERRACES[k][2]
			if river_distance(p.x, p.y) < RIVER_W / 2.0:
				h = RIVER_BED
			_h[_idx(i, j)] = h
	var base := _h.duplicate()
	for r in RAMPS:
		_ramp(base, r[0], r[1], r[2])
	_walk_h = _h.duplicate()
	for b in BRIDGES:
		_bridge_deck(base, b[0], b[1], b[2])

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

func _ramp(base: PackedFloat32Array, a: Vector3, b: Vector3, w: float) -> void:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ha := _end_height(base, a, b)
	var hb := _end_height(base, b, a)
	var span := _edge_t(base, a, b, ha, hb)
	var d := b2 - a2
	var len := d.length()
	var dir := d / len
	for j in H + 1:
		for i in W + 1:
			var p := Vector2(X0 + i, Z0 + j)
			var t := (p - a2).dot(dir) / len
			if t >= -0.1 and t <= 1.1 and absf((p - a2).cross(dir)) <= w / 2.0 + 0.5:
				_h[_idx(i, j)] = _run_height(clampf(t, 0.0, 1.0), ha, hb, span)
				if absf((p - a2).cross(dir)) <= w / 2.0 and t >= 0.0 and t <= 1.0:
					_bridge[_idx(i, j)] = 2

func _bridge_deck(base: PackedFloat32Array, a: Vector3, b: Vector3, w: float) -> void:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ha := _end_height(base, a, b)
	var hb := _end_height(base, b, a)
	var span := _edge_t(base, a, b, ha, hb)
	var d := b2 - a2
	var len := d.length()
	var dir := d / len
	for j in H + 1:
		for i in W + 1:
			var p := Vector2(X0 + i, Z0 + j)
			var t := (p - a2).dot(dir) / len
			if t >= -0.05 and t <= 1.05 and absf((p - a2).cross(dir)) <= w / 2.0:
				var k := _idx(i, j)
				_walk_h[k] = _run_height(clampf(t, 0.0, 1.0), ha, hb, span) + 0.2
				_bridge[k] = 1

static func _dist_polyline(p: Vector2, pts: Array) -> float:
	var best := INF
	for k in pts.size() - 1:
		var a := Vector2(pts[k].x, pts[k].z)
		var b := Vector2(pts[k + 1].x, pts[k + 1].z)
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best

func river_distance(x: float, z: float) -> float:
	return _dist_polyline(Vector2(x, z), RIVER)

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
	if is_bridge(X0 + i + 0.5, Z0 + j + 0.5) or is_stair(X0 + i + 0.5, Z0 + j + 0.5):
		return true
	return hi - lo <= MAX_STEP

## Distance to the nearest path, staircase or bridge (keeps trees and rocks off the way).
func path_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := INF
	for sp in PATHS:
		d = minf(d, _dist_polyline(p, sp))
	for r in RAMPS + BRIDGES:
		d = minf(d, _dist_polyline(p, [r[0], r[1]]) - float(r[2]) / 2.0 + 1.5)
	return d

## Polygons for the visual build, river cut out.
func base_polygons() -> Array[PackedVector2Array]:
	return _minus_river(PackedVector2Array(OUTLINE))

func terrace_polygons(k: int) -> Array[PackedVector2Array]:
	return _minus_river(PackedVector2Array(TERRACES[k][1]))

func river_polygon() -> PackedVector2Array:
	var line := PackedVector2Array()
	for p in RIVER:
		line.append(Vector2(p.x, p.z))
	var r := Geometry2D.offset_polyline(line, RIVER_W / 2.0, Geometry2D.JOIN_ROUND, Geometry2D.END_SQUARE)
	return r[0] if r.size() > 0 else PackedVector2Array()

func _minus_river(poly: PackedVector2Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for p in Geometry2D.clip_polygons(poly, river_polygon()):
		if Geometry2D.is_polygon_clockwise(p) == Geometry2D.is_polygon_clockwise(poly):   # holes run the other way
			out.append(p)
	return out
