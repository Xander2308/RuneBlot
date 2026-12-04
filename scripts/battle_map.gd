class_name BattleMap
extends Node3D
## Kampfkarte: eine Insel, vom Fluss geteilt. Heimatdorf oben links, Schlachtfeld-Terrasse
## in der Mitte, Hafenbucht im Norden, Feinddorf rechts, Weiden mit Vieh.
## Alles prozedural (Low-Poly-Facetten mit Vertex-Farben), Gelände als
## unregelmäßiges Dreiecksnetz. Wasser y = 0, Land innerhalb r = 15.
## Kamera der Spielszene schaut von +Z (Süden) nach -Z.

const AMBIENT_COLOR := Color("9cb0d0")
const AMBIENT_ENERGY := 0.75

const LAND_R := 15.0
const WATER_R := 17.9
const H_LOW := 0.8 # Wiesenniveau
const H_HIGH := 1.95 # Plateau der Dörfer
const H_MID := 1.5 # Terrasse des Schlachtfelds
const DECK_Y := H_LOW + 0.07
const BRIDGE_Z := 6.5
const BRIDGE_HALF := 1.55 # halbe Länge entlang X
const BRIDGE_W := 1.5
const MODELS := "res://assets/models/battle/"

# --- Palette (sRGB) ---------------------------------------------------------
const C_GRASS := Color("62833a")
const C_GRASS_SUN := Color("76913f")
const C_GRASS_DARK := Color("4d6a2c")
const C_LIP := Color("3f5a26")
const C_DIRT := Color("a07a52")
const C_DIRT_DARK := Color("85633f")
const C_ROCK := Color("7a756f")
const C_ROCK_LIGHT := Color("8f8a82")
const C_ROCK_DARK := Color("4c4a4b")
const C_SAND := Color("d9cba6")
const C_WET := Color("8c8670")
const C_WOOD := Color("6b4a32")
const C_WOOD_DARK := Color("4d3424")
const C_WOOD_LIGHT := Color("8a6444")

var sun: DirectionalLight3D
var path := PackedVector3Array()
var start_spot := Vector3.ZERO
var goal_spot := Vector3.ZERO
var wave_spots: Array[Vector3] = []
var timing := "" # Bauzeiten pro Abschnitt (ms)
var water_r := WATER_R # Radius der Wasserfläche; im Spiel größer (offenes Meer), in der Schale klein
var with_collision := true # die Miniatur in Odins Schale braucht keine Physik

# Dorf-Zentren und Palisaden-Radius
var town_a := Vector2(-8.8, -6.3)
var town_b := Vector2(9.3, -5.4)
var town_r := 3.2
var gate_a := Vector2.ZERO
var gate_b := Vector2.ZERO
# Das Schlachtfeld in der Mitte: freier, festgetretener Platz mit Palisade zum Fluss hin
var arena := Vector2(-5.1, 3.3)
var arena_r := 3.3
var well_spots: Array[Vector3] = []
const PACK := "res://assets/models/pack/"

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _noise2 := FastNoiseLite.new()
var _coasts: Array[PackedVector2Array] = []
var _plateaus: Array[PackedVector2Array] = []
var _seg_grids: Array[Dictionary] = [] # pro Polylinie: Zelle -> Segment-Indizes
var _path_land: PackedVector2Array # Pfad ohne Brücke (für das Einschneiden)
var _path_land_y: PackedFloat32Array
var _path_grid := {}
var _carve := true
var _trails: Array[PackedVector2Array] = [] # schmale Trampelpfade (nur Farbe)

# Gelände-Netz
var _pts := PackedVector2Array()
var _hts := PackedFloat32Array()
var _tris := PackedInt32Array()
var _tri_grid := {} # Vector2i -> PackedInt32Array (Dreiecks-Indizes)
const TRI_CELL := 1.0

# Hindernisse (x, z, r) und Freiflächen
var _obst_grid := {}
var _clear: Array[Vector3] = []
var _vmat: StandardMaterial3D
var _model_cache := {}
var _body: StaticBody3D


func build() -> void:
	var t0 := Time.get_ticks_msec()
	_rng.seed = 7
	_noise.seed = 3
	_noise.frequency = 0.11
	_noise2.seed = 19
	_noise2.frequency = 0.35
	_vmat = _make_vmat()
	_body = StaticBody3D.new()
	_body.name = "MapCollision"
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7
	pm.bounce = 0.25
	_body.physics_material_override = pm
	add_child(_body)

	var stages: Array[Callable] = [_define_shapes, _define_path, _build_mesh_points, _build_terrain,
		_finalize_path, _build_sun, _build_water, _build_bridge, _build_towns, _build_harbor,
		_build_countryside, _build_arena, _build_pastures, _build_forest, _build_scatter, _build_greens]
	var times := PackedStringArray()
	for st in stages:
		var ts := Time.get_ticks_usec()
		st.call()
		times.append("%s %d" % [st.get_method().trim_prefix("_"), (Time.get_ticks_usec() - ts) / 1000])
	timing = ", ".join(times)
	print("BattleMap built in %d ms (%s)" % [Time.get_ticks_msec() - t0, timing])


# =============================================================================
# Form der Inseln
# =============================================================================

func _define_shapes() -> void:
	# Linke Insel: Dorf oben links auf dem Plateau, Waldarm über der Bucht, Wiese im Süden
	var left := PackedVector2Array([
		Vector2(-12.4, -6.9), Vector2(-10.6, -9.6), Vector2(-8.0, -11.6), Vector2(-4.8, -12.8),
		Vector2(-1.6, -13.4), Vector2(1.6, -13.3), Vector2(4.2, -12.6), Vector2(5.6, -11.8),
		Vector2(5.2, -10.9), Vector2(3.2, -10.6), Vector2(0.6, -10.2), Vector2(-1.8, -9.4),
		Vector2(-3.6, -8.0), Vector2(-4.4, -5.8), Vector2(-4.3, -3.2), Vector2(-3.4, -1.0),
		Vector2(-2.0, 1.2), Vector2(-1.05, 3.2), Vector2(-0.7, 5.0), Vector2(-0.7, 6.5),
		Vector2(-0.95, 8.2), Vector2(-1.75, 9.9), Vector2(-2.75, 11.2), Vector2(-3.7, 12.5), Vector2(-6.3, 12.6),
		Vector2(-8.6, 11.4), Vector2(-11.0, 9.0), Vector2(-12.8, 6.1), Vector2(-13.8, 2.5),
		Vector2(-14.0, -1.0), Vector2(-13.6, -4.2),
	])
	# Rechte Insel: schmaler, Dorf oben rechts, Felder im Süden
	var right := PackedVector2Array([
		Vector2(6.6, -9.4), Vector2(8.6, -10.6), Vector2(10.8, -9.2), Vector2(12.6, -6.4),
		Vector2(13.8, -2.8), Vector2(14.0, 0.6), Vector2(13.5, 3.3), Vector2(12.4, 4.5),
		Vector2(12.5, 6.2), Vector2(11.0, 8.2), Vector2(8.2, 10.0), Vector2(5.2, 11.2),
		Vector2(2.6, 12.2), Vector2(0.4, 12.9), Vector2(-1.2, 13.1), Vector2(-2.0, 12.5),
		Vector2(-1.25, 11.2), Vector2(-0.3, 9.9), Vector2(0.5, 8.2), Vector2(0.7, 6.5),
		Vector2(0.7, 4.8), Vector2(1.3, 2.8), Vector2(2.6, 0.8), Vector2(3.8, -1.2), Vector2(4.6, -3.0),
		Vector2(5.0, -5.6), Vector2(5.4, -8.0),
	])
	var plat_a := PackedVector2Array([
		Vector2(-16.0, -0.8), Vector2(-16.0, -15.0), Vector2(-5.2, -15.0), Vector2(-5.3, -10.4),
		Vector2(-4.9, -8.0), Vector2(-4.85, -5.2), Vector2(-5.0, -2.8), Vector2(-5.6, -1.4),
		Vector2(-7.0, -0.75), Vector2(-9.0, -0.6), Vector2(-11.2, -0.9), Vector2(-13.2, -0.5),
	])
	var plat_b := PackedVector2Array([
		Vector2(16.0, 0.0), Vector2(16.0, -15.0), Vector2(6.0, -15.0), Vector2(6.0, -9.5),
		Vector2(5.7, -7.0), Vector2(5.6, -4.4), Vector2(5.9, -2.0), Vector2(6.9, -0.4),
		Vector2(8.6, 0.1), Vector2(10.6, 0.0), Vector2(12.8, 0.6),
	])
	for poly: PackedVector2Array in [left, right]:
		_coasts.append(_smooth_closed(poly, 0.6))
	for poly: PackedVector2Array in [plat_a, plat_b]:
		_plateaus.append(_smooth_closed(poly, 0.35))
	for poly: PackedVector2Array in _coasts:
		_seg_grids.append(_make_seg_grid(poly, true))
	for poly: PackedVector2Array in _plateaus:
		_seg_grids.append(_make_seg_grid(poly, true))


func _smooth_closed(poly: PackedVector2Array, wobble: float) -> PackedVector2Array:
	# Chaikin glätten, gleichmäßig neu abtasten, mit Rauschen leicht ausfransen
	var p := poly
	for it in 3:
		var q := PackedVector2Array()
		for i in p.size():
			var a := p[i]
			var b := p[(i + 1) % p.size()]
			q.append(a.lerp(b, 0.25))
			q.append(a.lerp(b, 0.75))
		p = q
	var out := _resample(p, 0.4, true)
	for i in out.size():
		var a := out[(i - 1 + out.size()) % out.size()]
		var b := out[(i + 1) % out.size()]
		var t := (b - a).normalized()
		var n := Vector2(t.y, -t.x)
		var v := out[i]
		# an der Brücke keine Ausfransung, dort soll der Kanal sauber sein
		var calm := clampf((absf(v.y - BRIDGE_Z) - 1.5) / 2.0, 0.0, 1.0)
		if absf(v.x) > 4.0:
			calm = 1.0
		elif v.y > 2.0:
			calm = minf(calm, 0.2) # Flussufer bleiben ruhig, sonst wächst der Fluss zu
		calm *= clampf((14.5 - v.length()) / 0.8, 0.35, 1.0)
		var w := _noise2.get_noise_2d(v.x * 0.45, v.y * 0.45) + _noise2.get_noise_2d(v.x * 1.6 + 40.0, v.y * 1.6) * 0.35
		out[i] = v + n * w * wobble * calm
	return out


func _resample(p: PackedVector2Array, step: float, closed: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := p.size()
	var segs := n if closed else n - 1
	var carry := 0.0
	out.append(p[0])
	for i in segs:
		var a := p[i]
		var b := p[(i + 1) % n]
		var l := a.distance_to(b)
		var d := step - carry
		while d <= l:
			out.append(a.lerp(b, d / l))
			d += step
		carry = l - (d - step)
	if closed and out.size() > 1 and out[out.size() - 1].distance_to(out[0]) < step * 0.5:
		out.remove_at(out.size() - 1)
	return out


func _make_seg_grid(poly: PackedVector2Array, closed: bool) -> Dictionary:
	# Segmente in 2er-Zellen einsortieren (schnelle Abstandsabfrage bis ~2 Einheiten)
	var g := {}
	var n := poly.size()
	var segs := n if closed else n - 1
	for i in segs:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var mn := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(2.2, 2.2)
		var mx := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(2.2, 2.2)
		for cx in range(floori(mn.x / 2.0), floori(mx.x / 2.0) + 1):
			for cz in range(floori(mn.y / 2.0), floori(mx.y / 2.0) + 1):
				var k := Vector2i(cx, cz)
				if not g.has(k):
					g[k] = PackedInt32Array()
				var arr: PackedInt32Array = g[k]
				arr.append(i)
				g[k] = arr
	return g


func _poly_dist(idx: int, poly: PackedVector2Array, p: Vector2) -> float:
	# Abstand zur Polylinie (gesättigt bei 2.2)
	var g: Dictionary = _seg_grids[idx]
	var k := Vector2i(floori(p.x / 2.0), floori(p.y / 2.0))
	if not g.has(k):
		return 2.2
	var best := 2.2
	var n := poly.size()
	for i: int in g[k]:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best:
			best = d
	return best


func _sdf(idx: int, poly: PackedVector2Array, p: Vector2) -> float:
	var d := _poly_dist(idx, poly, p)
	return d if Geometry2D.is_point_in_polygon(p, poly) else -d


func coast_sdf(p: Vector2) -> float:
	var best := -99.0
	for i in _coasts.size():
		best = maxf(best, _sdf(i, _coasts[i], p))
	return best


func plateau_sdf(p: Vector2) -> float:
	var best := -99.0
	for i in _plateaus.size():
		best = maxf(best, _sdf(_coasts.size() + i, _plateaus[i], p))
	return best


# =============================================================================
# Höhenfunktion
# =============================================================================

static func _pw(x: float, xs: Array, ys: Array) -> float:
	# stückweise linear
	if x <= xs[0]:
		return ys[0]
	for i in range(1, xs.size()):
		var x1: float = xs[i]
		if x <= x1:
			var x0: float = xs[i - 1]
			var y0: float = ys[i - 1]
			var y1: float = ys[i]
			return lerpf(y0, y1, (x - x0) / (x1 - x0))
	return ys[ys.size() - 1]


const COAST_X := [-1.7, -0.3, -0.07, 0.1, 0.24, 0.42, 0.6, 0.72]
const PLAT_X := [-0.12, 0.1, 0.3, 0.42]
const PLAT_Y := [0.0, 0.35, 0.92, 1.0]


func _coast_profile(dc: float, top: float) -> float:
	var r := top - 0.1
	return _pw(dc, COAST_X, [-0.95, -0.32, -0.05, 0.05, 0.1, 0.1 + r * 0.45, 0.1 + r * 0.93, top])


func _raw_height(p: Vector2) -> float:
	var dc := coast_sdf(p)
	var dp := plateau_sdf(p)
	var n := _noise.get_noise_2d(p.x, p.y)
	var top := H_LOW + n * 0.16 + _hills(p)
	var plat := _pw(dp, PLAT_X, PLAT_Y)
	top = lerpf(top, H_HIGH + n * 0.07, plat)
	# Schlachtfeld: eigene Terrasse zwischen Dorfplateau und Wiesen
	var mesa := 1.0 - smoothstep(arena_r + 0.35, arena_r + 0.8, p.distance_to(arena))
	top = maxf(top, lerpf(top, H_MID + n * 0.05, mesa))
	var h := _coast_profile(dc, top)
	if _carve and dc > 0.5:
		var pr := _path_query(p)
		if pr.x < 2.3:
			var w := 1.0 - smoothstep(0.85, 2.1, pr.x)
			h = lerpf(h, pr.y, w)
	# harte Grenze: kein Land außerhalb r = 14.7
	var r := p.length()
	if r > 14.4:
		h = minf(h, -0.05 - (r - 14.4) * 1.5)
	return maxf(h, -0.95)


func _hills(p: Vector2) -> float:
	# sanfte Waldhügel für eine lebendigere Silhouette
	var h := 0.0
	for hl: Vector4 in [Vector4(-11.6, 4.5, 2.4, 0.5), Vector4(-6.4, 10.3, 2.2, 0.45), Vector4(-2.8, 9.4, 1.4, 0.25),
			Vector4(12.0, 2.6, 1.6, 0.3), Vector4(3.6, 2.6, 1.3, 0.3)]:
		var d := p.distance_to(Vector2(hl.x, hl.y)) / hl.z
		h += hl.w * exp(-d * d * 1.6)
	return h


func _path_query(p: Vector2) -> Vector2:
	# (Abstand zum Landpfad, Pfadhöhe am nächsten Punkt)
	var k := Vector2i(floori(p.x / 2.0), floori(p.y / 2.0))
	if not _path_grid.has(k):
		return Vector2(99.0, 0.0)
	var best := 99.0
	var by := 0.0
	for i: int in _path_grid[k]:
		var a := _path_land[i]
		var b := _path_land[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best:
			best = d
			by = lerpf(_path_land_y[i], _path_land_y[i + 1], t)
	return Vector2(best, by)


# =============================================================================
# Pfad
# =============================================================================

func _define_path() -> void:
	gate_a = town_a + Vector2(0.45, 0.89).normalized() * town_r
	gate_b = town_b + Vector2(-0.2, 0.98).normalized() * town_r
	var ctrl := PackedVector2Array([
		gate_a, gate_a + Vector2(0.3, 1.1), Vector2(-6.95, -1.0), Vector2(-7.05, 0.8),
		Vector2(-6.7, 2.2), Vector2(-5.5, 3.3), Vector2(-4.4, 4.7), Vector2(-3.55, 6.05),
		Vector2(-BRIDGE_HALF, BRIDGE_Z), Vector2(BRIDGE_HALF, BRIDGE_Z),
		Vector2(3.5, 6.35), Vector2(4.5, 5.75), Vector2(5.7, 5.0), Vector2(6.8, 4.1),
		Vector2(7.6, 2.8), Vector2(8.1, 1.0), Vector2(8.45, -0.6), gate_b + Vector2(-0.05, 1.1), gate_b,
	])
	# Catmull-Rom (Brückensegment bleibt gerade)
	var dense := PackedVector2Array()
	for i in ctrl.size() - 1:
		var p0 := ctrl[maxi(i - 1, 0)]
		var p1 := ctrl[i]
		var p2 := ctrl[i + 1]
		var p3 := ctrl[mini(i + 2, ctrl.size() - 1)]
		for s in 12:
			var t := s / 12.0
			if absf(p1.y - BRIDGE_Z) < 0.01 and absf(p2.y - BRIDGE_Z) < 0.01:
				dense.append(p1.lerp(p2, t))
			else:
				dense.append(_catmull(p0, p1, p2, p3, t))
	dense.append(ctrl[ctrl.size() - 1])
	var pts := _resample(dense, 0.3, false)
	if pts[pts.size() - 1].distance_to(gate_b) > 0.05:
		pts.append(gate_b)
	path.resize(pts.size())
	for i in pts.size():
		path[i] = Vector3(pts[i].x, 0.0, pts[i].y)
	wave_spots = [_nearest_on_path(Vector2(-6.1, 5.1)), _nearest_on_path(Vector2(4.4, 5.75)), _nearest_on_path(Vector2(7.3, 3.4))]
	start_spot = Vector3(-7.45, 0.0, 2.1)
	for t: Array in [
		[Vector2(-7.0, 3.0), Vector2(-8.6, 3.5), Vector2(-9.9, 4.2)],
		[Vector2(-6.5, 4.6), Vector2(-7.7, 6.5), Vector2(-9.1, 7.6)],
		[Vector2(-4.5, 6.3), Vector2(-4.5, 7.6), Vector2(-4.7, 8.7)],
		[Vector2(-5.4, 5.6), Vector2(-3.9, 3.7), Vector2(-2.2, 2.4)],
		[Vector2(5.5, 5.1), Vector2(6.2, 6.3), Vector2(6.7, 7.0)],
		[Vector2(7.4, 3.3), Vector2(8.6, 5.4), Vector2(9.6, 6.6)],
		[Vector2(7.9, 1.6), Vector2(6.0, 1.3), Vector2(4.1, 0.8)],
		[Vector2(8.2, 0.9), Vector2(10.2, 1.2), Vector2(11.8, 0.7)],
	]:
		_trails.append(PackedVector2Array(t))
	# vom Tor zum Dorfplatz
	for pair: Array in [[gate_a, town_a], [gate_b, town_b]]:
		var g: Vector2 = pair[0]
		var c: Vector2 = pair[1]
		_trails.append(PackedVector2Array([g, g.lerp(c, 0.35), g.lerp(c, 0.6)]))
		_trails.append(PackedVector2Array([g.lerp(c, 0.12) + (c - g).orthogonal().normalized() * 0.25, g.lerp(c, 0.5) + (c - g).orthogonal().normalized() * 0.2]))
		_trails.append(PackedVector2Array([g.lerp(c, 0.12) - (c - g).orthogonal().normalized() * 0.25, g.lerp(c, 0.5) - (c - g).orthogonal().normalized() * 0.2]))
	var inward := (town_b - gate_b).normalized()
	goal_spot = Vector3(gate_b.x + inward.x * 1.5, 0.0, gate_b.y + inward.y * 1.5)


func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


func _nearest_on_path(p: Vector2) -> Vector3:
	var best := 0
	var bd := 1e9
	for i in path.size():
		var d := Vector2(path[i].x, path[i].z).distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	return path[best]


func on_bridge(x: float, z: float) -> bool:
	return absf(x) <= BRIDGE_HALF and absf(z - BRIDGE_Z) <= BRIDGE_W * 0.5


func _path_profile() -> void:
	# Höhen entlang des Pfads: Gelände ohne Einschnitt, stark geglättet
	_carve = false
	var n := path.size()
	var y := PackedFloat32Array()
	var fixed := PackedByteArray()
	y.resize(n)
	fixed.resize(n)
	for i in n:
		var p := Vector2(path[i].x, path[i].z)
		if on_bridge(p.x, p.y) and absf(p.x) < BRIDGE_HALF - 0.4:
			y[i] = DECK_Y
			fixed[i] = 1
		elif i < 8 or i >= n - 8:
			# an den Toren weich an die Plateauhöhe binden, die Rampe liegt außerhalb
			y[i] = _raw_height(p)
			fixed[i] = 2
		else:
			y[i] = _raw_height(p)
			fixed[i] = 0
	var raw := y.duplicate()
	for pass_i in 5:
		var nx := PackedFloat32Array()
		nx.resize(n)
		for i in n:
			if fixed[i] == 1:
				nx[i] = y[i]
				continue
			var s := 0.0
			for k in range(-6, 7):
				s += y[clampi(i + k, 0, n - 1)]
			nx[i] = s / 13.0
			if fixed[i] == 2:
				var e := mini(i, n - 1 - i)
				nx[i] = lerpf(nx[i], raw[i], pow(1.0 - e / 8.0, 1.5))
		y = nx
	for i in n:
		path[i].y = y[i]
	# Landteil für das Einschneiden
	_path_land = PackedVector2Array()
	_path_land_y = PackedFloat32Array()
	for i in n:
		var p := Vector2(path[i].x, path[i].z)
		if fixed[i] != 1:
			_path_land.append(p)
			_path_land_y.append(y[i])
	# Segment-Gitter (Sprung über die Brücke auslassen)
	_path_grid = {}
	for i in _path_land.size() - 1:
		var a := _path_land[i]
		var b := _path_land[i + 1]
		if a.distance_to(b) > 0.6:
			continue
		var mn := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(2.4, 2.4)
		var mx := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(2.4, 2.4)
		for cx in range(floori(mn.x / 2.0), floori(mx.x / 2.0) + 1):
			for cz in range(floori(mn.y / 2.0), floori(mx.y / 2.0) + 1):
				var k := Vector2i(cx, cz)
				if not _path_grid.has(k):
					_path_grid[k] = PackedInt32Array()
				var arr: PackedInt32Array = _path_grid[k]
				arr.append(i)
				_path_grid[k] = arr
	_carve = true


func _finalize_path() -> void:
	for i in path.size():
		path[i].y = height_at(path[i].x, path[i].z)
	for i in wave_spots.size():
		var w := wave_spots[i]
		wave_spots[i] = Vector3(w.x, height_at(w.x, w.z), w.z)
	start_spot.y = height_at(start_spot.x, start_spot.z)
	goal_spot.y = height_at(goal_spot.x, goal_spot.z)
	# Freiflächen: Pfad, Sammelplätze
	for w in wave_spots:
		_clear.append(Vector3(w.x, w.z, 2.6))
	_clear.append(Vector3(start_spot.x, start_spot.z, 2.0))
	_clear.append(Vector3(goal_spot.x, goal_spot.z, 1.6))
	_clear.append(Vector3(arena.x, arena.y, arena_r + 0.5))


# =============================================================================
# Gelände-Netz
# =============================================================================

var _pt_grid := {}
const PT_CELL := 0.2


func _try_add(p: Vector2, min_d: float) -> bool:
	var k := Vector2i(floori(p.x / PT_CELL), floori(p.y / PT_CELL))
	var r := int(ceil(min_d / PT_CELL))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var kk := Vector2i(k.x + dx, k.y + dz)
			if _pt_grid.has(kk):
				var q: Vector2 = _pts[_pt_grid[kk]]
				if q.distance_to(p) < min_d:
					return false
	_pt_grid[k] = _pts.size()
	_pts.append(p)
	return true


func _add_rows(poly: PackedVector2Array, offsets: Array, closed: bool, step: float, only_land: bool) -> void:
	var line := _resample(poly, step, closed)
	var n := line.size()
	for i in n:
		var a := line[(i - 1 + n) % n] if closed or i > 0 else line[i]
		var b := line[(i + 1) % n] if closed or i < n - 1 else line[i]
		var t := (b - a).normalized()
		var nrm := Vector2(-t.y, t.x)
		for o: float in offsets:
			var jit := t * _rng.randf_range(-0.09, 0.09)
			var p := line[i] + nrm * o + jit
			if p.length() > 16.5:
				continue
			if only_land and coast_sdf(p) < 0.8:
				continue
			_try_add(p, 0.13)


func _inward_sign(poly: PackedVector2Array) -> float:
	# +1 wenn die linke Normale nach innen zeigt
	var area := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		area += a.x * b.y - b.x * a.y
	return 1.0 if area > 0.0 else -1.0


func _build_mesh_points() -> void:
	_path_profile()
	# 1) Pfad-Reihen (glatte Rampen)
	var land_path := PackedVector2Array()
	for p in path:
		if not on_bridge(p.x, p.z):
			land_path.append(Vector2(p.x, p.z))
	var segs: Array[PackedVector2Array] = []
	var cur := PackedVector2Array()
	for i in land_path.size():
		if i > 0 and land_path[i].distance_to(land_path[i - 1]) > 0.6:
			segs.append(cur)
			cur = PackedVector2Array()
		cur.append(land_path[i])
	segs.append(cur)
	for s in segs:
		_add_rows(s, [0.0, 0.55, -0.55, 1.05, -1.05, 1.6, -1.6], false, 0.38, false)
	# 2) Küstenreihen
	for poly in _coasts:
		var sg := _inward_sign(poly)
		var offs := []
		for o: float in COAST_X:
			offs.append(o * sg)
		offs.append(1.0 * sg)
		_add_rows(poly, offs, true, 0.36, false)
	# 3) Plateau-Kanten (nur auf Land)
	for poly in _plateaus:
		var sg := _inward_sign(poly)
		var offs := []
		for o: float in [-0.4, -0.12, 0.1, 0.3, 0.42, 0.75]:
			offs.append(o * sg)
		_add_rows(poly, offs, true, 0.34, true)
	# 4) Füllpunkte (Jitter-Gitter), im tiefen Wasser grober
	var step := 0.5
	var r_max := 16.3
	var x := -r_max
	while x <= r_max:
		var z := -r_max
		while z <= r_max:
			var p := Vector2(x + _rng.randf_range(-0.2, 0.2) * step, z + _rng.randf_range(-0.2, 0.2) * step)
			if p.length() <= r_max:
				var deep := coast_sdf(p) < -2.0
				if not deep or (int(round(x / step)) % 2 == 0 and int(round(z / step)) % 2 == 0):
					_try_add(p, 0.28 if not deep else 0.6)
			z += step
		x += step
	# Rand-Ring, damit das Netz rund abschließt
	for i in 96:
		var a := TAU * i / 96.0
		_try_add(Vector2(cos(a), sin(a)) * 16.6, 0.2)
	_hts.resize(_pts.size())
	for i in _pts.size():
		_hts[i] = _raw_height(_pts[i])


func _build_terrain() -> void:
	_tris = Geometry2D.triangulate_delaunay(_pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var tri_count := _tris.size() / 3
	var keep := PackedInt32Array()
	for t in tri_count:
		var i0 := _tris[t * 3]
		var i1 := _tris[t * 3 + 1]
		var i2 := _tris[t * 3 + 2]
		var a := Vector3(_pts[i0].x, _hts[i0], _pts[i0].y)
		var b := Vector3(_pts[i1].x, _hts[i1], _pts[i1].y)
		var c := Vector3(_pts[i2].x, _hts[i2], _pts[i2].y)
		var nrm := (b - a).cross(c - a)
		if nrm.y < 0.0:
			var tmp := b
			b = c
			c = tmp
			var ti := i1
			i1 = i2
			i2 = ti
			_tris[t * 3 + 1] = i1
			_tris[t * 3 + 2] = i2
			nrm = -nrm
		nrm = nrm.normalized()
		keep.append(t)
		var col := _face_color(a, b, c, nrm)
		# Godot: Vorderseite im Uhrzeigersinn -> a, c, b
		st.set_color(col)
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)
		if maxf(a.y, maxf(b.y, c.y)) > -0.9:
			faces.append(a)
			faces.append(c)
			faces.append(b)
		_grid_tri(t)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = _vmat
	mi.layers = 1 | 4 # Ebene 3: nur der Boden nimmt Runenzeichen und Schatten (Decals) an
	add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_body.add_child(cs)


func _grid_tri(t: int) -> void:
	var a := _pts[_tris[t * 3]]
	var b := _pts[_tris[t * 3 + 1]]
	var c := _pts[_tris[t * 3 + 2]]
	var mn := Vector2(minf(a.x, minf(b.x, c.x)), minf(a.y, minf(b.y, c.y)))
	var mx := Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.y, maxf(b.y, c.y)))
	for cx in range(floori(mn.x / TRI_CELL), floori(mx.x / TRI_CELL) + 1):
		for cz in range(floori(mn.y / TRI_CELL), floori(mx.y / TRI_CELL) + 1):
			var k := Vector2i(cx, cz)
			if not _tri_grid.has(k):
				_tri_grid[k] = PackedInt32Array()
			var arr: PackedInt32Array = _tri_grid[k]
			arr.append(t)
			_tri_grid[k] = arr


func _face_color(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> Color:
	var m := (a + b + c) / 3.0
	var p := Vector2(m.x, m.z)
	var hmax := maxf(a.y, maxf(b.y, c.y))
	var hmin := minf(a.y, minf(b.y, c.y))
	var v := _rng.randf_range(-1.0, 1.0)
	var col: Color
	if hmax < -0.02:
		col = C_WET.lerp(Color("4e5a5c"), clampf(-m.y, 0.0, 1.0))
	elif n.y < 0.72 or (hmax - hmin > 0.22 and n.y < 0.86):
		# Fels: oben heller, unten dunkler und kühler
		var hk := clampf(m.y / H_HIGH, 0.0, 1.0)
		col = C_ROCK_DARK.lerp(C_ROCK, smoothstep(0.0, 0.55, hk)).lerp(C_ROCK_LIGHT, smoothstep(0.6, 1.0, hk) * 0.6)
		col = col.lerp(C_ROCK_LIGHT, clampf(v, 0.0, 1.0) * 0.25)
		col = col.darkened(clampf(-v, 0.0, 1.0) * 0.12)
		return col
	elif m.y < 0.2:
		col = C_SAND.lerp(C_WET, clampf((0.06 - m.y) * 6.0, 0.0, 1.0))
		col = col.lightened(v * 0.03) if v > 0.0 else col.darkened(-v * 0.04)
		return col
	else:
		var gn := _noise2.get_noise_2d(p.x * 0.5, p.y * 0.5)
		col = C_GRASS.lerp(C_GRASS_SUN, clampf(gn * 1.6 + 0.35, 0.0, 1.0))
		var gn2 := _noise.get_noise_2d(p.x * 1.7 + 30.0, p.y * 1.7)
		col = col.lerp(Color("5a7434"), clampf(gn2 * 2.0 - 0.3, 0.0, 0.6))
		# dunklere Grasnarbe an Kanten und Hängen
		var lip := 1.0 - smoothstep(0.82, 0.97, n.y)
		col = col.lerp(C_GRASS_DARK, lip * 0.7)
		var dc := coast_sdf(p)
		var dp := plateau_sdf(p)
		if (dc > 0.55 and dc < 0.95) or (dp > 0.36 and dp < 0.7 and dc > 0.9):
			col = col.lerp(C_LIP, 0.55)
		# Pfad und Dorfplätze
		var dirt := _dirt_amount(p)
		if dirt > 0.0:
			col = col.lerp(C_DIRT.lerp(C_DIRT_DARK, clampf(gn + 0.5, 0.0, 1.0) * 0.5), dirt)
	col = col.lightened(v * 0.035) if v > 0.0 else col.darkened(-v * 0.05)
	return col


func _dirt_amount(p: Vector2) -> float:
	var jag := _noise2.get_noise_2d(p.x * 2.0, p.y * 2.0) * 0.18
	var pr := _path_query(p)
	var d := 0.0
	if pr.x < 1.2:
		d = 1.0 - smoothstep(0.42 + jag, 0.62 + jag, pr.x)
	for tr in _trails:
		var td := 9.0
		for i in tr.size() - 1:
			td = minf(td, _seg_dist(p, tr[i], tr[i + 1]))
		d = maxf(d, (1.0 - smoothstep(0.12 + jag * 0.4, 0.27 + jag * 0.4, td)) * 0.7)
	# Schlachtfeld: festgetretene Erde
	var ra := p.distance_to(arena)
	d = maxf(d, (1.0 - smoothstep(arena_r - 0.9 + jag * 4.0, arena_r - 0.2 + jag * 4.0, ra)) * 0.9)
	# Dorfplätze
	for tc: Vector2 in [town_a, town_b]:
		var r := p.distance_to(tc + Vector2(0.3, 1.0))
		d = maxf(d, 1.0 - smoothstep(1.7 + jag * 3.0, 2.1 + jag * 3.0, r))
	return d


# =============================================================================
# Abfragen
# =============================================================================

func height_at(x: float, z: float) -> float:
	if on_bridge(x, z):
		return DECK_Y
	return terrain_height(x, z)


func terrain_height(x: float, z: float) -> float:
	var k := Vector2i(floori(x / TRI_CELL), floori(z / TRI_CELL))
	if not _tri_grid.has(k):
		return -1.5
	var p := Vector2(x, z)
	for t: int in _tri_grid[k]:
		var i0 := _tris[t * 3]
		var i1 := _tris[t * 3 + 1]
		var i2 := _tris[t * 3 + 2]
		var a := _pts[i0]
		var b := _pts[i1]
		var c := _pts[i2]
		var v0 := b - a
		var v1 := c - a
		var v2 := p - a
		var den := v0.x * v1.y - v1.x * v0.y
		if absf(den) < 1e-9:
			continue
		var u := (v2.x * v1.y - v1.x * v2.y) / den
		var v := (v0.x * v2.y - v2.x * v0.y) / den
		if u >= -1e-5 and v >= -1e-5 and u + v <= 1.00001:
			return _hts[i0] + (_hts[i1] - _hts[i0]) * u + (_hts[i2] - _hts[i0]) * v
	return -1.5


func is_walkable(x: float, z: float) -> bool:
	if on_bridge(x, z):
		return true
	if terrain_height(x, z) < 0.04:
		return false
	return not _blocked(Vector2(x, z), 0.0)


func _block(p: Vector2, r: float) -> void:
	for cx in range(floori((p.x - r) / 1.0), floori((p.x + r) / 1.0) + 1):
		for cz in range(floori((p.y - r) / 1.0), floori((p.y + r) / 1.0) + 1):
			var k := Vector2i(cx, cz)
			if not _obst_grid.has(k):
				_obst_grid[k] = []
			(_obst_grid[k] as Array).append(Vector3(p.x, p.y, r))


func _blocked(p: Vector2, margin: float) -> bool:
	var k := Vector2i(floori(p.x), floori(p.y))
	if not _obst_grid.has(k):
		return false
	for o: Vector3 in _obst_grid[k]:
		if p.distance_to(Vector2(o.x, o.y)) < o.z + margin:
			return true
	return false


func _is_clear(p: Vector2, extra: float) -> bool:
	# frei von Pfad und Sammelplätzen?
	for c in _clear:
		if p.distance_to(Vector2(c.x, c.y)) < c.z + extra:
			return false
	return _path_query(p).x > 0.95 + extra and not _near_bridge(p, 0.6 + extra)


func _near_bridge(p: Vector2, m: float) -> bool:
	return absf(p.x) <= BRIDGE_HALF + m and absf(p.y - BRIDGE_Z) <= BRIDGE_W * 0.5 + m


func slope_at(x: float, z: float) -> float:
	var e := 0.25
	var dx := terrain_height(x + e, z) - terrain_height(x - e, z)
	var dz := terrain_height(x, z + e) - terrain_height(x, z - e)
	return Vector2(dx, dz).length() / (2.0 * e)


# =============================================================================
# Licht
# =============================================================================

func _build_sun() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("ffe0b8")
	sun.light_energy = 1.75
	sun.light_cull_mask = 1
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 150.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 0.9
	sun.shadow_blur = 0.9
	sun.directional_shadow_pancake_size = 30.0
	var dir := Vector3(0.78, -0.5, 0.36).normalized()
	sun.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), Vector3(0, 10, 0))
	add_child(sun)


## Optional: Schattenreichweite an den Kameraabstand anpassen (schärfere Schatten).
func fit_shadow_distance(camera_distance: float) -> void:
	if sun:
		sun.directional_shadow_max_distance = clampf(camera_distance + 25.0, 40.0, 400.0)


# =============================================================================
# Wasser
# =============================================================================

const WATER_EXT := 18.5


func _build_water() -> void:
	# Höhenkarte des Geländes für Flachwasser und Schaum
	var res := 176
	var img := Image.create(res, res, false, Image.FORMAT_RF)
	for iz in res:
		for ix in res:
			var x := (ix + 0.5) / res * WATER_EXT * 2.0 - WATER_EXT
			var z := (iz + 0.5) / res * WATER_EXT * 2.0 - WATER_EXT
			var h := terrain_height(x, z)
			img.set_pixel(ix, iz, Color(h, 0, 0))
	var tex := ImageTexture.create_from_image(img)
	# Facetten-Netz (jede Fläche eigene Ecken + Zufallswert für Tönung)
	var pts := PackedVector2Array()
	var step := 1.15
	var x := -water_r - 1.0
	while x <= water_r + 1.0:
		var z := -water_r - 1.0
		while z <= water_r + 1.0:
			var p := Vector2(x + _rng.randf_range(-0.38, 0.38) * step, z + _rng.randf_range(-0.38, 0.38) * step)
			if p.length() < water_r + 0.9:
				pts.append(p)
			z += step * 0.87
		x += step
	var tris := Geometry2D.triangulate_delaunay(pts)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for t in tris.size() / 3:
		var a := pts[tris[t * 3]]
		var b := pts[tris[t * 3 + 1]]
		var c := pts[tris[t * 3 + 2]]
		var cen := (a + b + c) / 3.0
		if cen.length() > water_r + 0.6:
			continue
		var ccw := (b - a).cross(c - a) > 0.0
		var r := _rng.randf()
		for v: Vector2 in ([a, c, b] if ccw else [a, b, c]):
			verts.append(Vector3(v.x, 0.0, v.y))
			uvs.append(Vector2(r, 0.0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var shader := Shader.new()
	shader.code = WATER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("land_h", tex)
	mat.set_shader_parameter("extent", WATER_EXT)
	mat.set_shader_parameter("radius", water_r)
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1
	mi.custom_aabb = AABB(Vector3(-water_r - 1.0, -1, -water_r - 1.0), Vector3(water_r * 2.0 + 2.0, 2, water_r * 2.0 + 2.0))
	add_child(mi)


const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
uniform vec4 deep : source_color = vec4(0.085, 0.24, 0.46, 1.0);
uniform vec4 mid : source_color = vec4(0.17, 0.40, 0.66, 1.0);
uniform vec4 shallow : source_color = vec4(0.27, 0.56, 0.72, 1.0);
uniform vec4 foam_col : source_color = vec4(0.93, 0.95, 0.94, 1.0);
uniform sampler2D land_h : filter_linear, repeat_disable;
uniform float extent = 18.5;
uniform float radius = 17.9;
varying vec3 wp;
varying flat float facet;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	float a = sin(w.x * 0.52 + t * 0.7) * cos(w.z * 0.45 - t * 0.55);
	float b = sin(w.x * 0.21 - w.z * 0.29 + t * 0.45);
	float c = sin(dot(w.xz, vec2(1.1, 0.8)) + t * 1.2);
	VERTEX.y += a * 0.075 + b * 0.06 + c * 0.025;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facet = UV.x;
}
void fragment() {
	if (length(wp.xz) > radius) discard;
	vec3 n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	if (dot(n, VIEW) < 0.0) n = -n;
	NORMAL = n;
	vec2 uv = wp.xz / (2.0 * extent) + 0.5;
	float h = texture(land_h, uv).r;
	float sh = smoothstep(-0.8, -0.15, h);
	vec3 col = mix(deep.rgb, mid.rgb, 0.45 + (facet - 0.5) * 0.55);
	col = mix(col, shallow.rgb, sh * sh * 0.55);
	// Schaumkante an der Küste, leicht pulsierend
	float pulse = sin(TIME * 1.1 + wp.x * 0.7 + wp.z * 0.5) * 0.03;
	float foam = smoothstep(-0.11 + pulse, -0.05 + pulse, h);
	float ring = smoothstep(-0.42, -0.36, h) * (1.0 - smoothstep(-0.33, -0.27, h));
	ring *= 0.35 + 0.35 * sin(TIME * 0.8 + wp.x * 0.3);
	col = mix(col, foam_col.rgb, clamp(foam + ring * 0.18, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = mix(0.32, 0.9, foam);
	SPECULAR = 0.45;
}
"""


# =============================================================================
# Hilfen für Modelle und prozedurale Meshes
# =============================================================================

func _make_vmat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.92
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _fix_materials(n: Node) -> void:
	for c in n.get_children():
		_fix_materials(c)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.material_override = _vmat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.layers = 1


func _place(model: String, x: float, z: float, rot_y: float, scl: float, sink := 0.03, y_override := NAN) -> Node3D:
	var scene: PackedScene = load(MODELS + model + ".glb")
	var n := scene.instantiate() as Node3D
	var y := y_override
	if is_nan(y):
		y = _ground_min(Vector2(x, z), 0.5 * scl) - sink
	n.position = Vector3(x, y, z)
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * scl
	add_child(n)
	_fix_materials(n)
	return n


func _ground_min(p: Vector2, r: float) -> float:
	var h := terrain_height(p.x, p.y)
	for i in 6:
		var a := TAU * i / 6.0
		h = minf(h, terrain_height(p.x + cos(a) * r, p.y + sin(a) * r))
	return h


func _model_mesh(model: String) -> ArrayMesh:
	# alle Teil-Meshes eines glb zu einem Mesh zusammenfassen (für MultiMesh)
	if _model_cache.has(model):
		return _model_cache[model]
	var scene: PackedScene = load(MODELS + model + ".glb")
	var root := scene.instantiate() as Node3D
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_collect(root, Transform3D(), st)
	var m := st.commit()
	root.free()
	_model_cache[model] = m
	return m


func _collect(n: Node, xf: Transform3D, st: SurfaceTool) -> void:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D:
		var mesh := (n as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			st.append_from(mesh, s, t)
	for c in n.get_children():
		_collect(c, t, st)


func _add_box_body(center: Vector3, size: Vector3, rot_y: float) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.transform = Transform3D(Basis(Vector3.UP, rot_y), center)
	_body.add_child(cs)


func _add_cyl_body(center: Vector3, r: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	cs.shape = c
	cs.position = center
	_body.add_child(cs)


func _mm(mesh: Mesh, xforms: Array[Transform3D], colors: Array[Color], shadows := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _vmat
	mmi.layers = 1
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	# Vorderseite: a, b, c gegen den Uhrzeigersinn von außen gesehen
	st.set_color(col)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)


func _tri_o(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, inside: Vector3) -> void:
	# Dreieck so drehen, dass die Normale vom Innenpunkt weg zeigt
	var n := (b - a).cross(c - a)
	if n.dot((a + b + c) / 3.0 - inside) < 0.0:
		_tri(st, a, c, b, col)
	else:
		_tri(st, a, b, c, col)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(st, a, b, c, col)
	_tri(st, a, c, d, col)


func _quad_o(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, inside: Vector3) -> void:
	_tri_o(st, a, b, c, col, inside)
	_tri_o(st, a, c, d, col, inside)


func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color, vary := 0.06) -> void:
	var h := size * 0.5
	var c := []
	for i in 8:
		c.append(xf * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	var faces := [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
	for f in faces:
		var k := 1.0 + _rng.randf_range(-vary, vary)
		var fc := Color(col.r * k, col.g * k, col.b * k)
		_quad_o(st, c[f[0]], c[f[1]], c[f[2]], c[f[3]], fc, xf.origin)


func _prism(st: SurfaceTool, xf: Transform3D, r: float, h: float, sides: int, tip: float, col: Color, tip_col: Color) -> void:
	# senkrechter Pfahl mit Spitze (tip = Höhe der Spitze)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		var k := 1.0 + _rng.randf_range(-0.07, 0.07)
		var fc := Color(col.r * k, col.g * k, col.b * k)
		var mid := xf * Vector3(0, h * 0.5, 0)
		_quad_o(st, xf * p0, xf * p1, xf * (p1 + Vector3(0, h, 0)), xf * (p0 + Vector3(0, h, 0)), fc, mid)
		_tri_o(st, xf * (p0 + Vector3(0, h, 0)), xf * (p1 + Vector3(0, h, 0)), xf * Vector3(0, h + maxf(tip, 0.0), 0), tip_col, mid)


func _commit(st: SurfaceTool, name_: String, shadows := true) -> MeshInstance3D:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = st.commit()
	mi.material_override = _vmat
	mi.layers = 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _blob_mesh(seed_: int, r: float, h: float, col_a: Color, col_b: Color, sides := 6) -> ArrayMesh:
	# kleiner Facetten-Klumpen (Busch, Stein)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[0.0, 0.85], [0.45, 1.0], [0.85, 0.6]]
	var ring_pts: Array = []
	for rg in rings:
		var pts: Array[Vector3] = []
		var off := rng.randf() * TAU
		for i in sides:
			var a := off + TAU * i / sides
			var rr: float = r * float(rg[1]) * rng.randf_range(0.82, 1.12)
			pts.append(Vector3(cos(a) * rr, float(rg[0]) * h + rng.randf_range(-0.05, 0.05) * h, sin(a) * rr))
		ring_pts.append(pts)
	var top := Vector3(rng.randf_range(-0.1, 0.1) * r, h, rng.randf_range(-0.1, 0.1) * r)
	for j in 2:
		var lo: Array[Vector3] = ring_pts[j]
		var hi: Array[Vector3] = ring_pts[j + 1]
		for i in sides:
			var i1 := (i + 1) % sides
			var t := float(j) / 2.0
			_tri_o(st, lo[i], lo[i1], hi[i1], col_a.lerp(col_b, t + rng.randf() * 0.4), Vector3(0, h * 0.4, 0))
			_tri_o(st, lo[i], hi[i1], hi[i], col_a.lerp(col_b, t + rng.randf() * 0.4), Vector3(0, h * 0.4, 0))
	var last: Array[Vector3] = ring_pts[2]
	for i in sides:
		_tri_o(st, last[i], last[(i + 1) % sides], top, col_b.lerp(Color.WHITE, rng.randf() * 0.06), Vector3(0, h * 0.4, 0))
	st.generate_normals()
	return st.commit()


# =============================================================================
# Brücke
# =============================================================================

func _build_bridge() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := DECK_Y
	# Planken quer zur Laufrichtung
	var x := -BRIDGE_HALF
	while x < BRIDGE_HALF - 0.05:
		var w := _rng.randf_range(0.15, 0.2)
		var len := BRIDGE_W + _rng.randf_range(-0.08, 0.08)
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.04, 0.04)), Vector3(x + w * 0.5, y - 0.03, BRIDGE_Z + _rng.randf_range(-0.04, 0.04)))
		var tone := C_WOOD_LIGHT.lerp(C_WOOD, _rng.randf())
		_box(st, xf, Vector3(w - 0.025, 0.06, len), tone)
		x += w
	# Längsbalken
	for s: float in [-0.55, 0.55]:
		_box(st, Transform3D(Basis(), Vector3(0, y - 0.13, BRIDGE_Z + s * BRIDGE_W * 0.85)), Vector3(BRIDGE_HALF * 2.0, 0.14, 0.14), C_WOOD_DARK)
	# Pfosten und Geländer
	for s: float in [-1.0, 1.0]:
		var zr := BRIDGE_Z + s * (BRIDGE_W * 0.5 - 0.04)
		var px := -BRIDGE_HALF + 0.15
		var posts: Array[float] = []
		while px <= BRIDGE_HALF - 0.1:
			posts.append(px)
			px += 0.8
		for p in posts:
			var ground := minf(terrain_height(p, zr), y)
			var bottom := ground - 0.4 if ground < 0.2 else ground - 0.05
			var h := y + 0.5 - bottom
			_box(st, Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2)), Vector3(p, bottom + h * 0.5, zr)), Vector3(0.1, h, 0.1), C_WOOD_DARK)
		_box(st, Transform3D(Basis(Vector3.FORWARD, 0.01), Vector3(0, y + 0.46, zr)), Vector3(BRIDGE_HALF * 2.0 - 0.2, 0.07, 0.07), C_WOOD)
		_box(st, Transform3D(Basis(), Vector3(0, y + 0.22, zr)), Vector3(BRIDGE_HALF * 2.0 - 0.2, 0.05, 0.05), C_WOOD_DARK)
	# Stützpfähle im Wasser
	for p: float in [-0.5, 0.5]:
		for s: float in [-0.5, 0.5]:
			var zz := BRIDGE_Z + s * BRIDGE_W * 0.7
			_box(st, Transform3D(Basis(), Vector3(p, (y - 0.15 - 0.6) * 0.5, zz)), Vector3(0.13, y + 0.45, 0.13), C_WOOD_DARK)
	_commit(st, "Bridge")
	_add_box_body(Vector3(0, y - 0.08, BRIDGE_Z), Vector3(BRIDGE_HALF * 2.0, 0.16, BRIDGE_W), 0.0)
	for s: float in [-1.0, 1.0]:
		_add_box_body(Vector3(0, y + 0.3, BRIDGE_Z + s * (BRIDGE_W * 0.5 - 0.04)), Vector3(BRIDGE_HALF * 2.0, 0.6, 0.08), 0.0)


# =============================================================================
# Dörfer
# =============================================================================

func _build_towns() -> void:
	var logs_st := SurfaceTool.new()
	logs_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_palisade(logs_st, town_a, gate_a)
	_palisade(logs_st, town_b, gate_b)
	_commit(logs_st, "Palisades")
	# --- Dorf A (links) ---
	var a := town_a
	_house("longhouse", a + Vector2(-1.2, -1.2), 0.35, 0.68)
	_house("longhouse", a + Vector2(1.55, -0.55), -1.25, 0.6)
	_house("hut", a + Vector2(-1.95, 0.95), 0.9, 0.78)
	_house("stall", a + Vector2(2.2, 0.6), -1.35, 0.78)
	_house("hut", a + Vector2(0.15, -2.35), 0.1, 0.7)
	var ta := a + Vector2(cos(-2.35), sin(-2.35)) * (town_r - 0.35)
	_place("tower", ta.x, ta.y, 0.4, 0.78)
	_flag(Vector3(ta.x, terrain_height(ta.x, ta.y) + 3.2 * 0.78 - 0.1, ta.y))
	_block(a + Vector2(cos(-2.35), sin(-2.35)) * (town_r - 0.35), 0.6)
	_campfire(a + Vector2(0.15, 0.55))
	_prop("barrels", a + Vector2(-0.55, 2.05), 0.4, 0.8)
	_prop("crates", a + Vector2(-1.45, 2.25), 1.0, 0.72)
	_prop("firewood", a + Vector2(-2.55, -0.25), 1.3, 0.8)
	_pack("cart", a + Vector2(1.25, 1.75), 0.6, 1.0, 0.3)
	_pack("brazier", a + Vector2(-0.95, -0.15), 0.0, 1.0, 0.12)
	_pack("rack_hide", a + Vector2(2.35, -1.75), -0.6, 1.0, 0.3)
	_pack("pot", a + Vector2(1.75, 1.3), 0.3, 1.0, 0.12)
	_pack("jug", a + Vector2(2.05, 1.5), 1.2, 1.0, 0.1)
	_pack("logs_tipi", a + Vector2(-2.3, 2.0), 0.5, 1.0, 0.25)
	_pack("lantern", a + Vector2(0.75, 2.25), 0.4, 1.0, 0.1)
	_pack("sign_a", gate_a + Vector2(0.9, 0.9), 0.8, 1.0, 0.1)
	# --- Dorf B (rechts) ---
	var b := town_b
	_house("longhouse", b + Vector2(0.0, -1.45), 0.05, 0.72)
	_house("longhouse", b + Vector2(1.7, 0.5), -1.45, 0.6)
	_house("hut", b + Vector2(-2.1, -0.35), -0.9, 0.8)
	_house("stall", b + Vector2(-1.95, 1.2), 0.5, 0.78)
	for ang: float in [-0.75, -2.45]:
		var tp := b + Vector2(cos(ang), sin(ang)) * (town_r - 0.35)
		_place("tower", tp.x, tp.y, ang + 0.6, 0.78)
		_flag(Vector3(tp.x, terrain_height(tp.x, tp.y) + 3.2 * 0.78 - 0.1, tp.y))
		_block(tp, 0.6)
	_campfire(b + Vector2(-0.45, 0.35))
	_prop("barrels", b + Vector2(2.3, -1.25), 0.0, 0.8)
	_prop("crates", b + Vector2(1.2, 2.3), 0.6, 0.7)
	_pack("brazier", b + Vector2(0.5, 0.6), 0.0, 1.0, 0.12)
	_pack("rack_b", b + Vector2(1.5, -1.9), 0.4, 1.0, 0.3)
	_pack("logs_a", b + Vector2(-1.0, 2.3), 0.9, 1.0, 0.3)
	_pack("sign_b", gate_b + Vector2(-0.9, 0.8), -0.6, 1.0, 0.1)


func _palisade(st: SurfaceTool, c: Vector2, gate: Vector2) -> void:
	var r := town_r
	var gate_ang := (gate - c).angle()
	var gap := 0.6 / r * 1.0 # halbe Lückenbreite (Winkel)
	var n := int(TAU * r / 0.2)
	for i in n:
		var a := TAU * i / n + _rng.randf_range(-0.008, 0.008)
		var da := absf(angle_difference(a, gate_ang))
		if da < gap:
			continue
		var p := c + Vector2(cos(a), sin(a)) * (r + _rng.randf_range(-0.03, 0.03))
		var g := terrain_height(p.x, p.y)
		var h := _rng.randf_range(1.0, 1.25)
		var lr := _rng.randf_range(0.095, 0.115)
		var tilt := Basis(Vector3(cos(a), 0, sin(a)), _rng.randf_range(-0.05, 0.03))
		var xf := Transform3D(tilt * Basis(Vector3.UP, _rng.randf() * TAU), Vector3(p.x, g - 0.15, p.y))
		var tone := C_WOOD.lerp(C_WOOD_LIGHT, _rng.randf() * 0.7).darkened(_rng.randf() * 0.15)
		_prism(st, xf, lr, h, 6, 0.22, tone, tone.lightened(0.12))
		_block(p, 0.2)
	# Querbalken innen
	var segs := 28
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var am := (a0 + a1) * 0.5
		if absf(angle_difference(am, gate_ang)) < gap + 0.12:
			continue
		var p0 := c + Vector2(cos(a0), sin(a0)) * (r - 0.13)
		var p1 := c + Vector2(cos(a1), sin(a1)) * (r - 0.13)
		var pm := (p0 + p1) * 0.5
		var g := terrain_height(pm.x, pm.y)
		var dirv := (p1 - p0)
		var xf := Transform3D(Basis(Vector3.UP, -dirv.angle()), Vector3(pm.x, g + 0.62, pm.y))
		_box(st, xf, Vector3(dirv.length() + 0.05, 0.08, 0.07), C_WOOD_DARK)
		_add_box_body(Vector3(pm.x, g + 0.5, pm.y), Vector3(dirv.length() + 0.1, 1.2, 0.3), -dirv.angle())
	# Tor
	_gate(st, c, gate_ang, gap)
	# Torpfosten rechts/links als Kollision
	for s: float in [-1.0, 1.0]:
		var pp := c + Vector2(cos(gate_ang + s * gap), sin(gate_ang + s * gap)) * r
		_add_cyl_body(Vector3(pp.x, terrain_height(pp.x, pp.y) + 0.6, pp.y), 0.18, 1.3)


func _gate(st: SurfaceTool, c: Vector2, gate_ang: float, gap: float) -> void:
	# Offenes Tor: zwei Pfosten, Querbalken mit Giebel, aufgeschwungene Flügel
	var r := town_r
	var tang := Vector2(-sin(gate_ang), cos(gate_ang))
	var out := Vector2(cos(gate_ang), sin(gate_ang))
	var basis := Basis(Vector3.UP, -tang.angle())
	var posts: Array[Vector3] = []
	for sgn: float in [-1.0, 1.0]:
		var pp := c + Vector2(cos(gate_ang + sgn * gap), sin(gate_ang + sgn * gap)) * r
		var g := terrain_height(pp.x, pp.y)
		posts.append(Vector3(pp.x, g, pp.y))
		_box(st, Transform3D(basis, Vector3(pp.x, g + 0.72, pp.y)), Vector3(0.2, 1.6, 0.2), C_WOOD_DARK)
		# Torflügel, nach innen aufgeschwungen
		var hinge := pp - tang * sgn * 0.08
		var leaf_dir := (-tang * sgn).rotated(sgn * 1.25)
		var lm := hinge + leaf_dir * 0.28 - out * 0.05
		var leaf_basis := Basis(Vector3.UP, -leaf_dir.angle())
		for k in 3:
			var off := Vector3(0, 0, (k - 1) * 0.1)
			_box(st, Transform3D(leaf_basis, Vector3(lm.x, g + 0.5, lm.y) + leaf_basis * off), Vector3(0.56, 0.95, 0.09), C_WOOD.lerp(C_WOOD_LIGHT, 0.3 * k), 0.08)
	var mid := (posts[0] + posts[1]) * 0.5
	var top := maxf(posts[0].y, posts[1].y) + 1.45
	var span := posts[0].distance_to(posts[1])
	_box(st, Transform3D(basis, Vector3(mid.x, top, mid.z)), Vector3(span + 0.5, 0.14, 0.18), C_WOOD)
	_box(st, Transform3D(basis, Vector3(mid.x, top - 0.25, mid.z)), Vector3(span + 0.1, 0.08, 0.1), C_WOOD_DARK)
	# gekreuzte Giebelbretter über dem Balken
	for sgn: float in [-1.0, 1.0]:
		var cb := basis * Basis(Vector3.BACK, sgn * 0.7)
		_box(st, Transform3D(cb, Vector3(mid.x, top + 0.2, mid.z) + basis * Vector3(sgn * 0.12, 0, 0)), Vector3(0.6, 0.07, 0.07), C_WOOD_DARK)


func _flag(base: Vector3) -> void:
	# Wimpel in Segelfarben (rot/weiß), weht nach Osten
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis(), base + Vector3(0, 0.35, 0)), Vector3(0.04, 0.8, 0.04), C_WOOD_DARK)
	var top := base + Vector3(0, 0.72, 0)
	var red := Color("a33a2c")
	var white := Color("e8e0cf")
	var p0 := top
	var p1 := top + Vector3(0, -0.26, 0)
	var tip := top + Vector3(0.55, -0.1, 0.12)
	var m0 := p0.lerp(tip, 0.5) + Vector3(0, 0.02, 0.05)
	var m1 := p1.lerp(tip, 0.5) + Vector3(0, 0.02, 0.05)
	_tri(st, p0, m0, p1, red)
	_tri(st, p1, m0, m1, white)
	_tri(st, m0, tip, m1, red)
	_tri(st, p0, p1, m0, red)
	_tri(st, p1, m1, m0, white)
	_tri(st, m0, m1, tip, red)
	_commit(st, "Flag")


func _house(model: String, p: Vector2, rot: float, scl: float) -> void:
	var n := _place(model, p.x, p.y, rot, scl, 0.06)
	var size := _model_size(model) * scl
	_add_box_body(n.position + Vector3(0, size.y * 0.4, 0), Vector3(size.x * 0.85, size.y * 0.8, size.z * 0.85), rot)
	_block(p, maxf(size.x, size.z) * 0.45)


func _prop(model: String, p: Vector2, rot: float, scl: float) -> void:
	var n := _place(model, p.x, p.y, rot, scl, 0.02)
	var size := _model_size(model) * scl
	_add_box_body(n.position + Vector3(0, size.y * 0.5, 0), size * 0.9, rot)
	_block(p, maxf(size.x, size.z) * 0.45)


const MODEL_SIZES := {
	"longhouse": Vector3(3.68, 2.6, 3.75), "hut": Vector3(1.96, 1.8, 2.05), "stall": Vector3(1.76, 1.4, 1.44),
	"tower": Vector3(1.4, 3.2, 1.35), "gate": Vector3(2.1, 1.5, 0.22), "pier": Vector3(2.12, 0.8, 1.3),
	"longship": Vector3(4.23, 3.0, 2.84), "rowboat": Vector3(2.96, 0.5, 1.41), "boulder": Vector3(0.9, 0.7, 0.91),
	"cliff_rock": Vector3(1.92, 1.6, 1.75), "campfire": Vector3(0.64, 0.4, 0.64), "barrels": Vector3(0.75, 0.6, 0.61),
	"crates": Vector3(0.97, 0.7, 0.92), "firewood": Vector3(1.19, 0.5, 0.76), "field": Vector3(1.93, 0.2, 1.93),
	"pine_small": Vector3(0.78, 1.2, 0.78),
}


func _model_size(model: String) -> Vector3:
	return MODEL_SIZES.get(model, Vector3.ONE)


func _campfire(p: Vector2) -> void:
	var n := _place("campfire", p.x, p.y, _rng.randf() * TAU, 0.85, 0.02)
	_block(p, 0.35)
	var l := OmniLight3D.new()
	l.light_color = Color("ff9a4a")
	l.light_energy = 0.9
	l.omni_range = 2.0
	l.omni_attenuation = 1.4
	l.light_cull_mask = 1
	l.position = n.position + Vector3(0, 0.45, 0)
	add_child(l)


# =============================================================================
# Hafen
# =============================================================================

func _build_harbor() -> void:
	# Stege: unten links an der Kanalmündung, rechts unter dem Plateau
	_pier(Vector2(-0.95, 2.3), 0.05)
	_pier(Vector2(3.3, 0.6), PI - 0.7)
	_pier(Vector2(-3.9, -2.0), 0.15)
	# Langschiffe in der Bucht
	_ship("longship", Vector2(0.8, -6.4), 1.35, 0.8, -0.28)
	_ship("longship", Vector2(-1.1, -3.7), 0.15, 0.72, -0.26)
	# Ruderboote
	_ship("rowboat", Vector2(1.6, -1.2), 2.0, 0.5, -0.08)
	_ship("rowboat", Vector2(0.15, 3.0), 1.7, 0.48, -0.08)
	_ship("rowboat", Vector2(3.2, -4.0), 2.5, 0.48, -0.08)
	# Felsnadeln im Meer
	_sea_rock(Vector2(-5.0, 14.6), 1.0, 0.4, 2.1)
	_sea_rock(Vector2(-3.7, 15.3), 0.5, 2.0, 1.0)
	_sea_rock(Vector2(9.9, 11.8), 0.95, 2.6, 2.4)
	_sea_rock(Vector2(11.0, 11.0), 0.45, 1.1, 0.9)
	_sea_rock(Vector2(-8.9, -13.5), 0.7, 1.7, 1.2)
	_sea_rock(Vector2(14.9, -4.5), 0.6, 0.3, 1.1)
	_sea_rock(Vector2(6.6, -13.6), 0.45, 0.9, 0.8)
	_sea_rock(Vector2(-14.5, 5.5), 0.55, 0.9, 0.9)


func _pier(p: Vector2, rot: float) -> void:
	_place("pier", p.x, p.y, rot, 1.0, 0.0, -0.06)
	_add_box_body(Vector3(p.x, 0.5, p.y), Vector3(2.0, 0.6, 1.1), rot)


func _ship(model: String, p: Vector2, rot: float, scl: float, y: float) -> void:
	_place(model, p.x, p.y, rot, scl, 0.0, y)
	var size := _model_size(model) * scl
	var hull_h := 0.9 * scl if model == "longship" else size.y
	_add_box_body(Vector3(p.x, y + hull_h * 0.5, p.y), Vector3(size.x * 0.85, hull_h, size.z * 0.4), rot)
	if model == "longship":
		_add_cyl_body(Vector3(p.x, y + size.y * 0.55, p.y), 0.08, size.y * 0.8)


func _field(c: Vector2, rot: float, size: Vector2, wheat: bool) -> void:
	# Acker: Furchen mit Pflanzen, Zaun rundherum (begehbar, aber frei von Bäumen)
	_clear.append(Vector3(c.x, c.y, size.length() * 0.5 + 0.2))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var basis := Basis(Vector3.UP, rot)
	var ax := basis * Vector3.RIGHT
	var az := basis * Vector3.BACK
	var rows := int(size.y / 0.32)
	for r in rows:
		var zo := (r + 0.5) / rows * size.y - size.y * 0.5
		var steps := int(size.x / 0.3)
		for k in steps:
			var xo := (k + 0.5) / steps * size.x - size.x * 0.5
			var wp := Vector3(c.x, 0, c.y) + ax * xo + az * zo
			var g := terrain_height(wp.x, wp.z)
			var soil := C_DIRT_DARK.lerp(Color("6e4f33"), _rng.randf() * 0.6)
			_box(st, Transform3D(basis, Vector3(wp.x, g + 0.01, wp.z)), Vector3(size.x / steps + 0.02, 0.1, 0.2), soil, 0.04)
			var plant_h := _rng.randf_range(0.14, 0.22) if wheat else _rng.randf_range(0.1, 0.16)
			var pc := Color("c9a74e").lerp(Color("dcc068"), _rng.randf()) if wheat else Color("5f8a34").lerp(Color("7da040"), _rng.randf())
			var pxf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(wp.x, g + 0.05, wp.z))
			_prism(st, pxf, 0.07 if wheat else 0.08, plant_h * 0.4, 4, plant_h * 0.6, pc.darkened(0.1), pc)
	# Zaun
	var hx := size.x * 0.5 + 0.2
	var hz := size.y * 0.5 + 0.2
	var corners := [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]
	for e in 4:
		var a: Vector2 = corners[e]
		var b: Vector2 = corners[(e + 1) % 4]
		var len := a.distance_to(b)
		var n := int(len / 0.6) + 1
		for k in n + 1:
			if e == 2 and k == n / 2:
				continue # Lücke
			var q := a.lerp(b, float(k) / n)
			var wp := Vector3(c.x, 0, c.y) + ax * q.x + az * q.y
			var g := terrain_height(wp.x, wp.z)
			_box(st, Transform3D(Basis(Vector3.UP, _rng.randf() * 0.4), Vector3(wp.x, g + 0.17, wp.z)), Vector3(0.06, 0.36, 0.06), C_WOOD_DARK)
			if k < n and not (e == 2 and (k == n / 2 - 1 or k == n / 2)):
				var q2 := a.lerp(b, float(k + 1) / n)
				var wp2 := Vector3(c.x, 0, c.y) + ax * q2.x + az * q2.y
				var g2 := terrain_height(wp2.x, wp2.z)
				var m := (wp + wp2) * 0.5
				var d := wp2 - wp
				var rail_basis := Basis(Vector3.UP, -atan2(d.z, d.x))
				for hh: float in [0.14, 0.28]:
					_box(st, Transform3D(rail_basis, Vector3(m.x, (g + g2) * 0.5 + hh, m.z)), Vector3(d.length() + 0.04, 0.04, 0.035), C_WOOD)
	_commit(st, "Field")


func _sea_rock(p: Vector2, r: float, rot: float, h: float) -> void:
	# Facettierte Felsnadel, Fuß unter Wasser
	var mesh := _rock_mesh(int(p.x * 100.0 + p.y), r, h + 0.6)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _vmat
	mi.layers = 1
	mi.position = Vector3(p.x, -0.6, p.y)
	mi.rotation.y = rot
	add_child(mi)
	_add_cyl_body(Vector3(p.x, h * 0.5 - 0.3, p.y), r * 0.85, h + 0.6)


func _rock_mesh(seed_: int, r: float, h: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 6
	var prof := [[0.0, 1.0], [0.28, 0.92], [0.6, 0.8], [0.88, 0.62], [1.0, 0.32]]
	var rings: Array = []
	for rg in prof:
		var pts: Array[Vector3] = []
		var off := rng.randf() * TAU
		var lean := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15)) * r * float(rg[0])
		for i in sides:
			var a := TAU * i / sides + rng.randf_range(-0.2, 0.2)
			var rr: float = r * float(rg[1]) * rng.randf_range(0.78, 1.15)
			pts.append(Vector3(cos(a) * rr, float(rg[0]) * h * rng.randf_range(0.94, 1.04), sin(a) * rr) + lean)
		rings.append(pts)
	var center := Vector3(0, h * 0.45, 0)
	for j in rings.size() - 1:
		var lo: Array[Vector3] = rings[j]
		var hi: Array[Vector3] = rings[j + 1]
		for i in sides:
			var i1 := (i + 1) % sides
			var k := float(j) / (rings.size() - 2)
			var c1 := C_ROCK_DARK.lerp(C_ROCK, k * 0.8 + rng.randf() * 0.3)
			var c2 := C_ROCK_DARK.lerp(C_ROCK, k * 0.8 + rng.randf() * 0.3)
			_tri_o(st, lo[i], lo[i1], hi[i1], c1, center)
			_tri_o(st, lo[i], hi[i1], hi[i], c2, center)
	var top: Array[Vector3] = rings[rings.size() - 1]
	var apex := Vector3(rng.randf_range(-0.2, 0.2) * r, h * 1.04, rng.randf_range(-0.2, 0.2) * r)
	for i in sides:
		_tri_o(st, top[i], top[(i + 1) % sides], apex, C_ROCK.lerp(C_ROCK_LIGHT, rng.randf() * 0.6), center)
	st.generate_normals()
	return st.commit()


func _build_countryside() -> void:
	# links: Gehöfte auf der Wiese
	_house("hut", Vector2(-10.5, 4.6), 0.6, 0.8)
	_house("longhouse", Vector2(-9.7, 8.2), -0.35, 0.58)
	_house("stall", Vector2(-4.7, 9.5), 0.3, 0.78)
	_campfire(Vector2(-9.4, 2.1))
	_prop("firewood", Vector2(-11.3, 2.9), 0.4, 0.8)
	_prop("barrels", Vector2(-9.0, 5.6), 1.1, 0.75)
	_prop("crates", Vector2(-3.9, 8.6), 0.3, 0.7)
	# rechts: Felder, Hof, Langhaus am Südufer
	_field(Vector2(10.7, 2.9), 0.32, Vector2(3.0, 1.9), false)
	_field(Vector2(10.1, 5.0), 0.32, Vector2(2.4, 1.5), true)
	_field(Vector2(-10.1, 5.9), -0.35, Vector2(2.0, 1.3), true)
	_house("hut", Vector2(10.2, 7.3), -0.5, 0.8)
	_house("longhouse", Vector2(6.9, 7.9), 0.4, 0.6)
	_house("stall", Vector2(12.4, 0.4), -1.2, 0.72)
	_campfire(Vector2(8.9, 6.6))
	_prop("barrels", Vector2(11.4, 6.4), 0.2, 0.75)
	_prop("firewood", Vector2(10.4, -0.4) + Vector2(0, 1.4), 1.0, 0.8)
	_prop("crates", Vector2(4.3, 2.0), 0.4, 0.7)
	# Findlinge
	var n := 0
	var tries := 0
	while n < 14 and tries < 400:
		tries += 1
		var p := Vector2(_rng.randf_range(-13.5, 13.5), _rng.randf_range(-12.0, 11.0))
		if terrain_height(p.x, p.y) < 0.5 or slope_at(p.x, p.y) > 0.3 or not _is_clear(p, 0.4) or _blocked(p, 0.6) or _in_town(p, 0.6):
			continue
		var s := _rng.randf_range(0.45, 0.9)
		var mi := MeshInstance3D.new()
		mi.mesh = _rock_mesh(n * 7 + 3, 0.42 * s, 0.55 * s)
		mi.material_override = _vmat
		mi.layers = 1
		mi.position = Vector3(p.x, _ground_min(p, 0.35 * s) - 0.08, p.y)
		mi.rotation.y = _rng.randf() * TAU
		add_child(mi)
		_add_cyl_body(Vector3(p.x, terrain_height(p.x, p.y) + 0.25 * s, p.y), 0.4 * s, 0.5 * s)
		_block(p, 0.4 * s)
		n += 1


# =============================================================================
# Schlachtfeld, Weiden, Requisiten aus dem Fundus
# =============================================================================

func _pack(model: String, p: Vector2, rot: float, scl: float, block_r := 0.0, sink := 0.03) -> Node3D:
	## Requisit aus dem zugekauften Fundus (schon im Facetten-Stil)
	if block_r > 0.0:
		# Hindernisse nie auf den Weg stellen: notfalls zur Seite rücken
		var near := _nearest_on_path(p)
		var q := Vector2(near.x, near.z)
		var need := block_r + 0.85
		if p.distance_to(q) < need:
			var away := p - q
			if away.length() < 0.05:
				away = Vector2(1, 0)
			p = q + away.normalized() * need
	var scene: PackedScene = load(PACK + model + ".glb")
	var n := scene.instantiate() as Node3D
	n.position = Vector3(p.x, _ground_min(p, 0.2) - sink, p.y)
	n.rotation.y = rot
	n.scale = Vector3.ONE * scl
	add_child(n)
	_fix_materials(n)
	if block_r > 0.0:
		_block(p, block_r)
		_add_cyl_body(Vector3(p.x, terrain_height(p.x, p.y) + 0.25, p.y), block_r, 0.5)
	return n


func _fence_line(a: Vector2, b: Vector2, gate_at := -1) -> void:
	var seg := 0.66
	var n := maxi(1, int(round(a.distance_to(b) / seg)))
	var dir := (b - a) / n
	for i in n:
		if i == gate_at:
			continue
		var c := a + dir * (i + 0.5)
		var model: String = ["fence_a", "fence_b", "fence_c", "fence_d"][_rng.randi() % 4]
		_pack(model, c, -dir.angle(), dir.length() / seg, 0.3)


func _paddock(c: Vector2, size: Vector2, rot: float, gate_side: int) -> void:
	## Eingezäunte Weide
	var ax := Vector2(cos(rot), sin(rot)) * size.x * 0.5
	var ay := Vector2(-sin(rot), cos(rot)) * size.y * 0.5
	var corners := [c - ax - ay, c + ax - ay, c + ax + ay, c - ax + ay]
	for i in 4:
		_fence_line(corners[i], corners[(i + 1) % 4], 1 if i == gate_side else -1)
	_clear.append(Vector3(c.x, c.y, size.length() * 0.5 + 0.3))


func _animal(kind: String, p: Vector2, rot: float) -> void:
	## Schaf oder Kuh aus ein paar Klötzen, im selben Facetten-Stil wie die Insel
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cow := kind == "cow"
	var s := 1.0 if cow else 0.62
	var body := Vector3(0.5, 0.25, 0.23) * s
	var leg := 0.17 * s
	var coat := Color("efe9dc")
	if cow:
		coat = [Color("f1ece2"), Color("7a4a2c"), Color("3a2c26")][_rng.randi() % 3]
	var dark := Color("2f2824")
	var base := Transform3D(Basis(Vector3.UP, rot), Vector3(p.x, terrain_height(p.x, p.y), p.y))
	_box(st, base * Transform3D(Basis(), Vector3(0, leg + body.y * 0.5, 0)), body, coat, 0.05)
	if cow and coat.r > 0.8:
		# Flecken
		for k in 3:
			var o := Vector3(_rng.randf_range(-0.16, 0.16), leg + body.y * _rng.randf_range(0.45, 0.8), (-1.0 if k % 2 == 0 else 1.0) * body.z * 0.5)
			_box(st, base * Transform3D(Basis(), o), Vector3(_rng.randf_range(0.1, 0.18), 0.1, 0.02), dark, 0.02)
	if not cow:
		# Wolle: etwas breiter als der Leib
		_box(st, base * Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.01, leg + body.y * 0.62, 0)), body * Vector3(0.8, 0.85, 1.12), coat.darkened(0.04), 0.05)
	var head := Vector3(0.15, 0.13, 0.13) * s
	var grazing := _rng.randf() < 0.5
	var hy := leg + body.y * (0.35 if grazing else 0.95)
	_box(st, base * Transform3D(Basis(Vector3.FORWARD, 0.5 if grazing else -0.2), Vector3(body.x * 0.5 + head.x * 0.35, hy, 0)), head, dark if not cow else coat.darkened(0.12), 0.04)
	if cow:
		for z: float in [-1.0, 1.0]:
			_box(st, base * Transform3D(Basis(), Vector3(body.x * 0.5 + 0.02, hy + 0.09, z * 0.07)), Vector3(0.03, 0.06, 0.03), Color("d8cdb4"), 0.02)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_box(st, base * Transform3D(Basis(), Vector3(x * body.x * 0.36, leg * 0.5, z * body.z * 0.3)), Vector3(0.05 * s + 0.01, leg, 0.05 * s + 0.01), dark if not cow else coat.darkened(0.25), 0.03)
	_commit(st, "Animal")
	_block(p, 0.16)


func _herd(c: Vector2, size: Vector2, rot: float, kinds: Array) -> void:
	var ax := Vector2(cos(rot), sin(rot))
	var ay := Vector2(-sin(rot), cos(rot))
	var placed: Array[Vector2] = []
	for kind: String in kinds:
		for attempt in 12:
			var p := c + ax * _rng.randf_range(-0.34, 0.34) * size.x + ay * _rng.randf_range(-0.3, 0.3) * size.y
			var ok := true
			for q in placed:
				if q.distance_to(p) < 0.55:
					ok = false
			if ok:
				placed.append(p)
				_animal(kind, p, _rng.randf() * TAU)
				break


func _build_pastures() -> void:
	_paddock(Vector2(-10.6, 1.5), Vector2(3.3, 2.3), 0.12, 1)
	_herd(Vector2(-10.6, 1.5), Vector2(3.3, 2.3), 0.12, ["sheep", "sheep", "sheep", "cow", "sheep"])
	_herd(Vector2(3.6, 9.7), Vector2(3.0, 1.8), -0.2, ["cow", "cow", "sheep", "sheep", "cow"])
	# Weide auf der Landzunge über dem Hafen
	_paddock(Vector2(0.4, -11.9), Vector2(4.2, 1.5), 0.05, 2)
	_herd(Vector2(0.4, -11.9), Vector2(4.2, 1.5), 0.05, ["cow", "sheep", "sheep", "cow", "sheep", "sheep"])
	_pack("logs_b", Vector2(-9.9, 1.2), 0.4, 1.0, 0.25)
	_pack("barrow", Vector2(-8.6, 2.6), 1.2, 1.0, 0.25)
	_paddock(Vector2(3.6, 9.7), Vector2(3.0, 1.8), -0.2, 0)
	_pack("cart", Vector2(8.3, 5.9), 2.2, 1.0, 0.3)
	_pack("grave", Vector2(6.3, 2.2), 0.3, 1.0, 0.12)
	_pack("grave", Vector2(6.8, 2.5), -0.2, 0.9, 0.12)
	_pack("sign_c", Vector2(3.6, 7.2), 1.9, 1.0, 0.1)


func _build_arena() -> void:
	## Das Schlachtfeld: Palisade zum Fluss hin, Banner, Felsen am Rand, Trümmer vergangener Kämpfe
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Palisadenbogen im Osten und Nordosten; die Lücke im Südosten führt zur Brücke
	var n := 46
	for i in n:
		var ang := lerpf(-1.25, 0.5, float(i) / (n - 1)) + _rng.randf_range(-0.01, 0.01)
		var p := arena + Vector2(cos(ang), sin(ang)) * (arena_r + _rng.randf_range(-0.04, 0.04))
		if _path_query(p).x < 0.8:
			continue
		var g := terrain_height(p.x, p.y)
		var h := _rng.randf_range(0.95, 1.3)
		var tilt := Basis(Vector3(cos(ang), 0, sin(ang)), _rng.randf_range(-0.08, 0.05))
		var xf := Transform3D(tilt * Basis(Vector3.UP, _rng.randf() * TAU), Vector3(p.x, g - 0.15, p.y))
		var tone := C_WOOD.lerp(C_WOOD_LIGHT, _rng.randf() * 0.7).darkened(_rng.randf() * 0.2)
		_prism(st, xf, _rng.randf_range(0.095, 0.115), h, 6, 0.24, tone, tone.lightened(0.12))
		_block(p, 0.22)
		_add_cyl_body(Vector3(p.x, g + 0.5, p.y), 0.14, 1.1)
	_commit(st, "ArenaPalisade")
	# Banner am Nordrand
	for ang: float in [-2.75, -1.75, -1.45]:
		var p := arena + Vector2(cos(ang), sin(ang)) * (arena_r + 0.15)
		if _path_query(p).x < 1.0:
			continue
		var g := terrain_height(p.x, p.y)
		var pole := SurfaceTool.new()
		pole.begin(Mesh.PRIMITIVE_TRIANGLES)
		_box(pole, Transform3D(Basis(), Vector3(p.x, g + 0.7, p.y)), Vector3(0.06, 1.5, 0.06), C_WOOD_DARK)
		_commit(pole, "BannerPole")
		_flag(Vector3(p.x, g + 1.25, p.y))
		_block(p, 0.15)
	# Felsen am West- und Südrand
	var rocks := ["rocks_a", "rocks_b", "rocks_c", "cairn"]
	var k := 0
	for ang: float in [2.2, 2.55, 2.95, 3.4, 3.8, 1.75]:
		var p := arena + Vector2(cos(ang), sin(ang)) * (arena_r + _rng.randf_range(0.1, 0.5))
		if _path_query(p).x < 1.0:
			continue
		_pack(rocks[k % rocks.size()], p, _rng.randf() * TAU, _rng.randf_range(1.5, 2.3), 0.45, 0.08)
		k += 1
	# Trümmer: wo schon früher gekämpft wurde
	_pack("logs_c", arena + Vector2(-2.1, 1.6), 0.7, 1.0, 0.25)
	_pack("fence_broken", arena + Vector2(1.9, -1.6), 0.9, 1.0, 0.25)
	_pack("rack_b", arena + Vector2(-1.7, -2.2), -0.4, 1.0, 0.25)
	_pack("palisade_stakes", arena + Vector2(2.3, 0.9), 0.3, 1.0, 0.3)
	_pack("barrow", arena + Vector2(0.9, 2.5), 2.4, 1.0, 0.25)
	# Holzstufen am Abstieg vom Dorf
	var steps := SurfaceTool.new()
	steps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var acc := 0.0
	for i in range(1, path.size() - 1):
		var a := path[i - 1]
		var b := path[i + 1]
		var run := Vector2(b.x - a.x, b.z - a.z).length()
		acc += path[i].distance_to(path[i - 1])
		if run < 0.01 or absf(b.y - a.y) / run < 0.22 or acc < 0.27 or on_bridge(path[i].x, path[i].z):
			continue
		acc = 0.0
		var dirv := Vector2(b.x - a.x, b.z - a.z).normalized()
		var xf := Transform3D(Basis(Vector3.UP, -dirv.angle() + PI * 0.5), Vector3(path[i].x, path[i].y + 0.03, path[i].z))
		_box(steps, xf, Vector3(1.25 + _rng.randf_range(-0.1, 0.1), 0.07, 0.2), C_WOOD.lerp(C_WOOD_LIGHT, _rng.randf() * 0.6))
	_commit(steps, "Steps")
	# Brunnen: einer am Rand des Schlachtfelds, einer jenseits des Flusses
	for wp: Vector2 in [arena + Vector2(-2.7, -0.9), Vector2(5.1, 3.5)]:
		var wn := _pack("well_roof", wp, _rng.randf_range(-0.5, 0.5), 1.5, 0.45)
		_clear.append(Vector3(wn.position.x, wn.position.z, 1.3))
		well_spots.append(Vector3(wn.position.x, terrain_height(wn.position.x, wn.position.z), wn.position.z))


func _build_greens() -> void:
	## Büsche, Farne und hohes Gras aus dem Fundus, locker über die Wiesen gestreut
	var kinds := ["bush_a", "bush_b", "bush_c", "fern_a", "fern_b", "grass_tall"]
	var n := 0
	var tries := 0
	while n < 46 and tries < 900:
		tries += 1
		var p := Vector2(_rng.randf_range(-13.5, 13.5), _rng.randf_range(-12.0, 11.5))
		if terrain_height(p.x, p.y) < 0.45 or slope_at(p.x, p.y) > 0.35 or not _is_clear(p, 0.25) or _blocked(p, 0.4) or _in_town(p, 0.3):
			continue
		_pack(kinds[_rng.randi() % kinds.size()], p, _rng.randf() * TAU, _rng.randf_range(0.9, 1.5))
		n += 1


# =============================================================================
# Wald
# =============================================================================

func _forest_density(p: Vector2) -> float:
	# Waldzonen: Westrand links, Norden, Ostrand rechts, Süden rechts, plus Rauschen
	var d := 0.0
	d = maxf(d, smoothstep(-9.5, -11.5, p.x)) # Westrand
	d = maxf(d, smoothstep(9.5, 11.6, p.x)) # Ostrand
	d = maxf(d, smoothstep(-9.6, -10.8, p.y)) # Norden
	d = maxf(d, smoothstep(8.6, 10.2, p.y) * smoothstep(0.5, 3.0, p.x)) # Süden rechts
	d = maxf(d, smoothstep(8.0, 9.6, p.y) * smoothstep(-2.0, -4.0, p.x)) # Süden links
	d = maxf(d, (1.0 - smoothstep(1.0, 2.4, p.distance_to(Vector2(-3.4, 2.4))))) # Hain an der Bucht
	d = maxf(d, (1.0 - smoothstep(0.8, 2.0, p.distance_to(Vector2(3.9, 2.9)))))
	d += _noise.get_noise_2d(p.x * 2.2, p.y * 2.2) * 0.5
	return d


func _build_forest() -> void:
	var meshes: Array[ArrayMesh] = [_pine_mesh(31, 4), _pine_mesh(32, 5), _pine_mesh(33, 3)]
	var xfs_v: Array = [[], [], []]
	var cols_v: Array = [[], [], []]
	var placed := PackedVector2Array()
	var grid := {}
	var tries := 14000
	for i in tries:
		var p := Vector2(_rng.randf_range(-14.6, 14.6), _rng.randf_range(-14.6, 14.6))
		if p.length() > 14.5:
			continue
		var dens := _forest_density(p)
		if dens < 0.55 and _rng.randf() > 0.015:
			continue
		var g := terrain_height(p.x, p.y)
		if g < 0.35 or slope_at(p.x, p.y) > 0.55:
			continue
		if coast_sdf(p) < 0.78:
			continue
		if not _is_clear(p, 0.1) or _blocked(p, 0.35):
			continue
		if _in_town(p, 0.5):
			continue
		var min_d := 0.42 if dens > 0.8 else 0.55
		var k := Vector2i(floori(p.x), floori(p.y))
		var ok := true
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var kk := Vector2i(k.x + dx, k.y + dz)
				if grid.has(kk):
					for q: Vector2 in grid[kk]:
						if q.distance_to(p) < min_d:
							ok = false
		if not ok:
			continue
		if not grid.has(k):
			grid[k] = []
		(grid[k] as Array).append(p)
		placed.append(p)
		# Höhe 1.3 .. 2.3, im dichten Wald größer
		var s := _rng.randf_range(1.3, 1.85) * (1.0 + clampf(dens - 0.6, 0.0, 0.6) * 0.35)
		var sw := s * _rng.randf_range(0.85, 1.05)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sw, s, sw))
		basis = Basis(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0.0, 0.04)) * basis
		var v := _rng.randi() % 3
		(xfs_v[v] as Array).append(Transform3D(basis, Vector3(p.x, _ground_min(p, 0.12) - 0.04, p.y)))
		var kt := _rng.randf_range(0.86, 1.12)
		var tint := Color(kt, kt, kt).lerp(Color(kt * 1.05, kt * 1.02, kt * 0.85), _rng.randf())
		(cols_v[v] as Array).append(tint)
		_block(p, 0.22)
		_add_cyl_body(Vector3(p.x, g + 0.5 * s, p.y), 0.22 * sw, s)
	for v in 3:
		var xa: Array[Transform3D] = []
		xa.assign(xfs_v[v])
		var ca: Array[Color] = []
		ca.assign(cols_v[v])
		_mm(meshes[v], xa, ca)


func _pine_mesh(seed_: int, tiers: int) -> ArrayMesh:
	# Kegeltanne aus gestapelten, facettierten Stufen (Höhe 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_prism(st, Transform3D(), 0.045, 0.16, 5, 0.0, C_WOOD_DARK, C_WOOD_DARK)
	var sides := 7
	var y0 := 0.1
	var span := 0.92 - y0
	for t in tiers:
		var f := float(t) / tiers
		var yb := y0 + span * f * 0.9
		var yt := yb + span / tiers * 1.75
		var last := t == tiers - 1
		if last:
			yt = 1.0
		var rb := 0.34 * (1.0 - f * 0.78) * rng.randf_range(0.95, 1.05)
		var rt := 0.0 if last else rb * 0.34
		var off := rng.randf() * TAU
		var dark := Color("1f3d26").lerp(Color("2c5030"), f)
		var lite := Color("335a35").lerp(Color("4a7342"), f)
		var bot: Array[Vector3] = []
		var top: Array[Vector3] = []
		for i in sides:
			var a := off + TAU * i / sides
			var rr := rb * rng.randf_range(0.88, 1.08)
			bot.append(Vector3(cos(a) * rr, yb - rng.randf_range(0.0, 0.03), sin(a) * rr))
			top.append(Vector3(cos(a) * rt, yt, sin(a) * rt))
		var axis := Vector3(0, (yb + yt) * 0.5, 0)
		for i in sides:
			var i1 := (i + 1) % sides
			var c := dark.lerp(lite, rng.randf())
			_tri_o(st, bot[i], bot[i1], top[i1], c, axis)
			if not last:
				_tri_o(st, bot[i], top[i1], top[i], c.lightened(0.03), axis)
			# Unterseite der Stufe (dunkel)
			_tri_o(st, bot[i], bot[i1], Vector3(0, yb + 0.06, 0), dark.darkened(0.35), Vector3(0, yb + 0.5, 0))
	st.generate_normals()
	return st.commit()


func _in_town(p: Vector2, m: float) -> bool:
	return p.distance_to(town_a) < town_r + m or p.distance_to(town_b) < town_r + m


func _build_scatter() -> void:
	# Grasbüschel, Büsche, kleine Steine als MultiMesh
	var tuft := _tuft_mesh()
	var bush_meshes: Array[ArrayMesh] = [
		_blob_mesh(11, 0.3, 0.42, Color("3c5a2a"), Color("5b7a34")),
		_blob_mesh(12, 0.26, 0.34, Color("41602b"), Color("6a8a3a"), 5),
		_blob_mesh(13, 0.36, 0.38, Color("37552a"), Color("557530"), 7),
	]
	var rock_mesh := _blob_mesh(21, 0.2, 0.16, Color("6f6c69"), Color("a39f99"), 5)
	var t_x: Array[Transform3D] = []
	var t_c: Array[Color] = []
	var b_x: Array = [[], [], []]
	var r_x: Array[Transform3D] = []
	var flower_meshes: Array[ArrayMesh] = [
		_blob_mesh(41, 0.05, 0.07, Color("d9b94a"), Color("f0d872"), 4),
		_blob_mesh(42, 0.05, 0.07, Color("e4ddd0"), Color("faf6ec"), 4),
		_blob_mesh(43, 0.05, 0.07, Color("b06f86"), Color("cf93a6"), 4),
	]
	var f_x: Array = [[], [], []]
	for i in 12000:
		var p := Vector2(_rng.randf_range(-14.4, 14.4), _rng.randf_range(-14.4, 14.4))
		var g := terrain_height(p.x, p.y)
		if g < 0.3 or p.length() > 14.4:
			continue
		var sl := slope_at(p.x, p.y)
		if sl > 0.5 or _blocked(p, 0.15) or _dirt_amount(p) > 0.3:
			continue
		var roll := _rng.randf()
		if roll < 0.75:
			if _path_query(p).x < 0.7:
				continue
			var s := _rng.randf_range(0.7, 1.3)
			t_x.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.8, 1.3), s)), Vector3(p.x, g - 0.01, p.y)))
			var tc := Color(1, 1, 1).lerp(Color(1.25, 1.15, 0.8), _rng.randf())
			t_c.append(tc)
		elif roll < 0.86:
			var dens := _forest_density(p)
			var near_edge := absf(plateau_sdf(p) - 0.1) < 0.9
			if (dens < 0.25 and coast_sdf(p) > 1.3 and not near_edge) or not _is_clear(p, 0.05) or _in_town(p, -0.4):
				continue
			var s := _rng.randf_range(0.7, 1.25)
			var k := _rng.randi() % 3
			(b_x[k] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, g - 0.05, p.y)))
		elif roll < 0.97 and roll >= 0.9:
			if _noise2.get_noise_2d(p.x * 0.7 + 9.0, p.y * 0.7) < 0.15 or _path_query(p).x < 0.8 or g > 1.5:
				continue
			var k := 0 if _rng.randf() < 0.55 else (1 if _rng.randf() < 0.7 else 2)
			for j in 3:
				var q := p + Vector2(_rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.2, 0.2))
				(f_x[k] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(q.x, terrain_height(q.x, q.y) - 0.01, q.y)))
		elif roll < 0.9:
			if not _is_clear(p, 0.0):
				continue
			var s := _rng.randf_range(0.5, 1.4)
			r_x.append(Transform3D(Basis(Vector3(_rng.randf(), 1, _rng.randf()).normalized(), _rng.randf() * TAU).scaled(Vector3(s, s * 0.8, s)), Vector3(p.x, g - 0.03, p.y)))
	_mm(tuft, t_x, t_c, false)
	for k in 3:
		var arr: Array[Transform3D] = []
		arr.assign(b_x[k])
		_mm(bush_meshes[k], arr, [])
	_mm(rock_mesh, r_x, [])
	for k in 3:
		var arr: Array[Transform3D] = []
		arr.assign(f_x[k])
		_mm(flower_meshes[k], arr, [], false)


func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := Color("5f7f30")
	var tip := Color("93a647")
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * 0.025
		var top := d * 0.07 + Vector3(0, 0.17 + 0.03 * (i % 2), 0)
		st.set_color(base)
		st.add_vertex(-side)
		st.set_color(tip)
		st.add_vertex(top)
		st.set_color(base)
		st.add_vertex(side)
	st.generate_normals()
	return st.commit()
