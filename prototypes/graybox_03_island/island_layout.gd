class_name IslandLayout
extends RefCounted
## Level 1 as data: an island of terraces, stairs, a river and a bridge (structure after Alex'
## reference, 05.12.). Turns the shapes into a 1 m height grid and answers height / walk height /
## walkable. Movement stays flat (Graybox 1); height is visual only.
## Plan: docs/superpowers/plans/2026-12-05-graybox-03-island-step1.md

const X0 := -64.0
const Z0 := -44.0
const W := 128
const H := 88
const SEA_FLOOR := -6.0
const LOW := 1.5            ## default land height (meadow, forest, shore)
const RIVER_BED := -1.4
const RIVER_W := 6.0
const ISLAND_R := Vector2(62, 41)
const MAX_STEP := 0.75      ## height change across one cell a figure can still walk

const SPAWN := Vector3(-46, 0, -14)
const GOAL := Vector3(48, 0, 6)
const BIG_FIGHT := Vector3(0, 0, -6)

## Terraces: [polygon (x, z), height]. Later entries win.
const TERRACES := [
	[[Vector2(-56, -24), Vector2(-34, -28), Vector2(-26, -16), Vector2(-30, -4), Vector2(-48, -2), Vector2(-58, -10)], 8.0],   # village left (start)
	[[Vector2(-26, -38), Vector2(-4, -40), Vector2(2, -30), Vector2(-10, -24), Vector2(-24, -27)], 6.0],                      # pasture (detour)
	[[Vector2(-8, -20), Vector2(12, -24), Vector2(20, -12), Vector2(18, 6), Vector2(4, 10), Vector2(-10, 4), Vector2(-14, -8)], 6.0],  # battle plateau
	[[Vector2(40, -6), Vector2(58, -10), Vector2(60, 8), Vector2(52, 22), Vector2(40, 18), Vector2(36, 6)], 6.0],             # village right (goal)
	[[Vector2(24, -36), Vector2(46, -34), Vector2(44, -20), Vector2(28, -18)], 1.2],                                          # docks (detour)
	[[Vector2(-52, 14), Vector2(-36, 12), Vector2(-30, 22), Vector2(-40, 30), Vector2(-52, 26)], 4.5],                        # rocks (detour)
]

## River centre line, from the north shore to the south shore.
const RIVER := [Vector3(14, 0, -48), Vector3(22, 0, -28), Vector3(24, 0, -10), Vector3(26, 0, 10), Vector3(23, 0, 30), Vector3(27, 0, 48)]

## Stairs / ramps: [from, to, width]; heights come from the terrain at both ends.
const RAMPS := [
	[Vector3(-37, 0, -7), Vector3(-31, 0, 8), 4.0],     # village → meadow
	[Vector3(-21, 0, 2), Vector3(-11, 0, -4), 4.0],     # meadow → plateau
	[Vector3(13, 0, 3), Vector3(18, 0, 13), 4.0],       # plateau → river bank
	[Vector3(31, 0, 13), Vector3(40, 0, 8), 4.0],       # bank → village right
	[Vector3(-16, 0, -13), Vector3(-16, 0, -27), 3.5],  # → pasture
	[Vector3(-36, 0, 6), Vector3(-40, 0, 15), 3.5],     # → rocks
]

## Bridges: [from, to, width]
const BRIDGES := [[Vector3(18.5, 0, 16), Vector3(31.5, 0, 16), 3.6]]

const MAIN_PATH := [SPAWN, Vector3(-38, 0, -9), Vector3(-34, 0, 0), Vector3(-30, 0, 9), Vector3(-25, 0, 6), Vector3(-21, 0, 2), Vector3(-11, 0, -4),
	BIG_FIGHT, Vector3(10, 0, 0), Vector3(15, 0, 7), Vector3(18, 0, 13), Vector3(25, 0, 16), Vector3(32, 0, 13), Vector3(40, 0, 8), GOAL]
const SIDE_PATHS := [
	[Vector3(-16, 0, -12), Vector3(-16, 0, -27), Vector3(-12, 0, -32)],
	[Vector3(33, 0, 11), Vector3(32, 0, -6), Vector3(34, 0, -26)],
	[Vector3(-34, 0, 5), Vector3(-40, 0, 15), Vector3(-44, 0, 21)],
]

## Ambushes (each happens once): [name, position, optional detour?]
const AMBUSHES := [
	["Waldrand", Vector3(-26, 0, 6), false],
	["Weide", Vector3(-12, 0, -31), true],
	["Brücke", Vector3(25, 0, 16), false],
	["Steg", Vector3(34, 0, -26), true],
	["Felsen", Vector3(-44, 0, 21), true],
]

var _h := PackedFloat32Array()      # terrain height at grid vertices
var _walk_h := PackedFloat32Array() # where figures stand (bridges lift them above the water)
var _bridge := PackedByteArray()
var _noise := FastNoiseLite.new()

func _init() -> void:
	_noise.seed = 21
	_noise.frequency = 0.05
	_build()

func _idx(i: int, j: int) -> int:
	return j * (W + 1) + i

func _build() -> void:
	var n := (W + 1) * (H + 1)
	_h.resize(n)
	_bridge.resize(n)
	for j in H + 1:
		for i in W + 1:
			var p := Vector2(X0 + i, Z0 + j)
			_h[_idx(i, j)] = _base(p)
	_h = _blur(_h)
	var base := _h.duplicate()
	for r in RAMPS:
		_ramp(base, r[0], r[1], r[2])
	_walk_h = _h.duplicate()
	for b in BRIDGES:
		_bridge_deck(b[0], b[1], b[2])

func _base(p: Vector2) -> float:
	var e := Vector2(p.x / ISLAND_R.x, p.y / ISLAND_R.y)
	var shore := 1.0 + _noise.get_noise_2dv(p) * 0.09
	if e.length() > shore:
		return SEA_FLOOR
	var h := LOW
	for t in TERRACES:
		if Geometry2D.is_point_in_polygon(p, PackedVector2Array(t[0])):
			h = t[1]
	if _dist_polyline(p, RIVER) < RIVER_W / 2.0:
		h = RIVER_BED
	return h + _noise.get_noise_2d(p.x * 3.0, p.y * 3.0) * 0.08   # small bumps, low-poly feel

func _blur(src: PackedFloat32Array) -> PackedFloat32Array:
	var out := src.duplicate()
	for j in range(1, H):
		for i in range(1, W):
			var s := 0.0
			for dj in [-1, 0, 1]:
				for di in [-1, 0, 1]:
					s += src[_idx(i + di, j + dj)]
			out[_idx(i, j)] = s / 9.0
	return out

func _ramp(base: PackedFloat32Array, a: Vector3, b: Vector3, w: float) -> void:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ha := _sample(base, a.x, a.z)
	var hb := _sample(base, b.x, b.z)
	var d := b2 - a2
	var len := d.length()
	var dir := d / len
	for j in H + 1:
		for i in W + 1:
			var p := Vector2(X0 + i, Z0 + j)
			var t := (p - a2).dot(dir) / len
			var side := absf((p - a2).cross(dir))
			if t >= -0.15 and t <= 1.15 and side <= w / 2.0 + 0.5:
				_h[_idx(i, j)] = lerpf(ha, hb, clampf(t, 0.0, 1.0))

func _bridge_deck(a: Vector3, b: Vector3, w: float) -> void:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ha := maxf(height(a.x, a.z), 0.6)
	var hb := maxf(height(b.x, b.z), 0.6)
	var d := b2 - a2
	var len := d.length()
	var dir := d / len
	for j in H + 1:
		for i in W + 1:
			var p := Vector2(X0 + i, Z0 + j)
			var t := (p - a2).dot(dir) / len
			if t >= 0.0 and t <= 1.0 and absf((p - a2).cross(dir)) <= w / 2.0:
				var k := _idx(i, j)
				_walk_h[k] = maxf(lerpf(ha, hb, t) + 0.25 + sin(t * PI) * 0.6, _h[k])   # slight arch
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

func walk_height(x: float, z: float) -> float:
	return _sample(_walk_h, x, z)

func vertex_height(i: int, j: int) -> float:
	return _h[_idx(i, j)]

func is_bridge(x: float, z: float) -> bool:
	var i := clampi(int(round(x - X0)), 0, W)
	var j := clampi(int(round(z - Z0)), 0, H)
	return _bridge[_idx(i, j)] == 1

## A 1 m cell can be walked when it is dry land (or a bridge) and not steeper than MAX_STEP.
func walkable(x: float, z: float) -> bool:
	if x <= X0 or x >= X0 + W or z <= Z0 or z >= Z0 + H:
		return false
	if is_bridge(x, z):
		return true
	var i := int(x - X0)
	var j := int(z - Z0)
	return cell_walkable(i, j)

func cell_walkable(i: int, j: int) -> bool:
	if i < 0 or j < 0 or i >= W or j >= H:
		return false
	var c := [_h[_idx(i, j)], _h[_idx(i + 1, j)], _h[_idx(i, j + 1)], _h[_idx(i + 1, j + 1)]]
	var lo: float = c.min()
	var hi: float = c.max()
	if lo < 0.35:
		return false   # water or sea
	var cx := X0 + i + 0.5
	var cz := Z0 + j + 0.5
	if is_bridge(cx, cz):
		return true
	return hi - lo <= MAX_STEP

## Distance to the nearest path (main or side) – for path surface, trees and clutter.
func path_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := _dist_polyline(p, MAIN_PATH)
	for sp in SIDE_PATHS:
		d = minf(d, _dist_polyline(p, sp))
	return d

## Ground shader mask (R grass, G puddles, B gravel): trodden paths and plazas, grass elsewhere.
func surface_mask() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	var pn := FastNoiseLite.new()
	pn.seed = 5
	pn.frequency = 0.16
	for j in H:
		for i in W:
			var x := X0 + i + 0.5
			var z := Z0 + j + 0.5
			var d := path_distance(x, z)
			var plaza := minf(Vector2(x, z).distance_to(Vector2(BIG_FIGHT.x, BIG_FIGHT.z)) - 9.0,
				minf(Vector2(x, z).distance_to(Vector2(SPAWN.x, SPAWN.z)) - 6.0, Vector2(x, z).distance_to(Vector2(GOAL.x, GOAL.z)) - 6.0))
			var trodden := 1.0 - smoothstep(1.2, 2.8, minf(d, plaza + 2.0))
			var grass := 1.0 - trodden
			var gravel := trodden * (0.5 + pn.get_noise_2d(x * 2.0, z * 2.0) * 0.5)
			var puddle := trodden * clampf(pn.get_noise_2d(x, z) * 1.6 + 0.2, 0.0, 1.0)
			img.set_pixel(i, j, Color(grass, puddle, gravel))
	return img
