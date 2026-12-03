class_name Island
extends Node3D
## Terrassen-Insel aus Kacheln (Stufen wie bei einer Fjordküste).
## Liefert Gelände, Kollision, Wasser, Bäume, Felsen und den Runenkreis.

const N := 26
const CELL := 1.0
const STEP := 0.55
const BASE := 0.3
const WATER_SIZE := 70.0

var levels := {} # Vector2i -> int
var rune_center := Vector3.ZERO
var rune_radius := 2.2
var ally_spot := Vector3.ZERO
var foe_spot := Vector3.ZERO
var rng := RandomNumberGenerator.new()

var col_grass := Color("6f9446")
var col_grass_hi := Color("86a752")
var col_sand := Color("cdb684")
var col_rock := Color("8d8578")
var col_rock_dark := Color("5f5a52")


func top_y(lvl: int) -> float:
	return BASE + lvl * STEP


func cell_center(c: Vector2i) -> Vector3:
	return Vector3((c.x - N * 0.5 + 0.5) * CELL, top_y(levels.get(c, 0)), (c.y - N * 0.5 + 0.5) * CELL)


func build() -> void:
	rng.seed = 23
	_generate()
	_build_terrain()
	_build_water()
	_build_rune_circle()
	_build_decor()


func _generate() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.085
	for x in N:
		for z in N:
			var p := Vector2(x - N * 0.5 + 0.5, z - N * 0.5 + 0.5)
			var d := p.length() / (N * 0.5)
			var h := 1.05 - d * d * 1.25 + noise.get_noise_2d(x, z) * 0.5
			if h < 0.08:
				continue
			levels[Vector2i(x, z)] = clampi(int(h * 3.6), 0, 3)
	# Plätze einebnen: Runenkreis, eigene Truppen, Strand der Angreifer
	var rc := Vector2i(N / 2 - 3, N / 2 + 2)
	_flatten(rc, 3, 2)
	_flatten(Vector2i(N / 2 + 3, N / 2 + 1), 2, 2)
	_flatten(Vector2i(N / 2 - 1, N / 2 - 7), 2, 0)
	rune_center = cell_center(rc) + Vector3(0.5, 0, 0.5)
	ally_spot = cell_center(Vector2i(N / 2 + 3, N / 2 + 1))
	foe_spot = cell_center(Vector2i(N / 2 - 1, N / 2 - 7))


func _flatten(c: Vector2i, r: int, lvl: int) -> void:
	for x in range(c.x - r, c.x + r + 2):
		for z in range(c.y - r, c.y + r + 2):
			var k := Vector2i(x, z)
			if Vector2(x - c.x - 0.5, z - c.y - 0.5).length() <= r + 0.4:
				levels[k] = lvl


func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for c: Vector2i in levels.keys():
		var lvl: int = levels[c]
		var x0 := (c.x - N * 0.5) * CELL
		var z0 := (c.y - N * 0.5) * CELL
		var y := top_y(lvl)
		var top_col := col_sand if lvl == 0 else col_grass.lerp(col_grass_hi, lvl / 3.0)
		top_col = top_col * rng.randf_range(0.95, 1.04)
		top_col.a = 1.0
		_quad(st, Vector3(x0, y, z0), Vector3(x0 + CELL, y, z0), Vector3(x0 + CELL, y, z0 + CELL), Vector3(x0, y, z0 + CELL), top_col, top_col)
		for d in dirs:
			var nb: int = levels.get(c + d, -1)
			if nb >= lvl:
				continue
			var y_low := top_y(nb) if nb >= 0 else -1.6
			var a: Vector3
			var b: Vector3
			if d.x == 1:
				a = Vector3(x0 + CELL, 0, z0 + CELL); b = Vector3(x0 + CELL, 0, z0)
			elif d.x == -1:
				a = Vector3(x0, 0, z0); b = Vector3(x0, 0, z0 + CELL)
			elif d.y == 1:
				a = Vector3(x0, 0, z0 + CELL); b = Vector3(x0 + CELL, 0, z0 + CELL)
			else:
				a = Vector3(x0 + CELL, 0, z0); b = Vector3(x0, 0, z0)
			# Grasnarbe als schmale Kante, darunter Fels mit dunklerem Fuß
			var lip := minf(0.09, y - y_low)
			var lip_col := top_col * 0.88
			lip_col.a = 1.0
			_quad(st, Vector3(a.x, y, a.z), Vector3(b.x, y, b.z), Vector3(b.x, y - lip, b.z), Vector3(a.x, y - lip, a.z), lip_col, lip_col)
			var rock_top := col_rock * rng.randf_range(0.92, 1.06)
			rock_top.a = 1.0
			var rock_bot := col_rock_dark if nb < 0 else col_rock.lerp(col_rock_dark, 0.45)
			_quad(st, Vector3(a.x, y - lip, a.z), Vector3(b.x, y - lip, b.z), Vector3(b.x, y_low, b.z), Vector3(a.x, y_low, a.z), rock_top, rock_bot)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	add_child(mi)
	var body := StaticBody3D.new()
	var pm := PhysicsMaterial.new()
	pm.friction = 0.75
	pm.bounce = 0.25
	body.physics_material_override = pm
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	add_child(body)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, top: Color, bottom: Color) -> void:
	# a,b oben; c,d unten (bei Deckflächen egal). Vorderseite im Uhrzeigersinn von außen.
	var verts := [[a, top], [b, top], [c, bottom], [a, top], [c, bottom], [d, bottom]]
	for v in verts:
		st.set_color(v[1])
		st.add_vertex(v[0])


func _build_water() -> void:
	# Nähe-zum-Land-Karte für Schaum und Flachwasser
	var res := 160
	var mask := Image.create(res, res, false, Image.FORMAT_L8)
	for c: Vector2i in levels.keys():
		var wx := (c.x - N * 0.5 + 0.5) * CELL
		var wz := (c.y - N * 0.5 + 0.5) * CELL
		var px := int((wx / WATER_SIZE + 0.5) * res)
		var pz := int((wz / WATER_SIZE + 0.5) * res)
		var rad := int(ceil(CELL / WATER_SIZE * res * 0.75))
		for ox in range(-rad, rad + 1):
			for oz in range(-rad, rad + 1):
				var X := clampi(px + ox, 0, res - 1)
				var Z := clampi(pz + oz, 0, res - 1)
				mask.set_pixel(X, Z, Color.WHITE)
	var blur_a := mask.duplicate() as Image
	blur_a.resize(40, 40, Image.INTERPOLATE_BILINEAR)
	blur_a.resize(res, res, Image.INTERPOLATE_CUBIC)
	var blur_b := mask.duplicate() as Image
	blur_b.resize(14, 14, Image.INTERPOLATE_BILINEAR)
	blur_b.resize(res, res, Image.INTERPOLATE_CUBIC)
	var near := Image.create(res, res, false, Image.FORMAT_L8)
	for x in res:
		for z in res:
			var v := maxf(mask.get_pixel(x, z).r, maxf(blur_a.get_pixel(x, z).r * 1.5, blur_b.get_pixel(x, z).r * 1.25))
			near.set_pixel(x, z, Color(minf(v, 1.0), 0, 0))
	var tex := ImageTexture.create_from_image(near)

	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec4 deep : source_color = vec4(0.16, 0.38, 0.47, 1.0);
uniform vec4 shallow : source_color = vec4(0.36, 0.68, 0.68, 1.0);
uniform vec4 foam_col : source_color = vec4(0.96, 0.97, 0.94, 1.0);
uniform sampler2D near_land : filter_linear, repeat_disable;
uniform float size = 70.0;
varying vec2 wpos;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos = w.xz;
	VERTEX.y += sin(w.x * 0.55 + TIME * 1.1) * 0.035 + cos(w.z * 0.48 + TIME * 0.9) * 0.035;
}
void fragment() {
	if (length(wpos) > 17.9) discard;
	vec2 uv = wpos / size + 0.5;
	float n = texture(near_land, uv).r;
	vec3 col = mix(deep.rgb, shallow.rgb, smoothstep(0.05, 0.85, n));
	float wave = sin(n * 26.0 - TIME * 1.5 + sin(wpos.x * 0.7) * 0.6) * 0.5 + 0.5;
	float foam = smoothstep(0.86, 0.97, n);
	foam += smoothstep(0.93, 1.0, wave) * smoothstep(0.45, 0.7, n) * (1.0 - smoothstep(0.9, 1.0, n)) * 0.8;
	float sparkle = step(0.985, fract(sin(dot(floor(wpos * 3.0), vec2(12.9898, 78.233))) * 43758.5453 + TIME * 0.05));
	col = mix(col, foam_col.rgb, clamp(foam, 0.0, 1.0));
	ALBEDO = col + sparkle * 0.08 * (1.0 - n);
	ROUGHNESS = 0.22;
	SPECULAR = 0.45;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("near_land", tex)
	mat.set_shader_parameter("size", WATER_SIZE)
	var plane := PlaneMesh.new()
	plane.size = Vector2(WATER_SIZE * 3.0, WATER_SIZE * 3.0)
	plane.subdivide_width = 120
	plane.subdivide_depth = 120
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_rune_circle() -> void:
	var res := 512
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(res, res) * 0.5
	_ring(img, c, 236, 7)
	_ring(img, c, 176, 4)
	var runes := [
		[[0, -1, 0, 1], [0, -0.4, 0.6, -1], [0, 0, 0.6, -0.5]],
		[[-0.4, 1, -0.4, -1], [-0.4, -1, 0.4, -0.3], [0.4, -0.3, 0.4, 1]],
		[[0, -1, 0, 1], [0, -0.5, 0.5, 0], [0.5, 0, 0, 0.5]],
		[[0, -1, 0, 1], [-0.5, -0.4, 0.5, 0.4]],
		[[-0.4, -1, -0.4, 1], [0.4, -1, 0.4, 1], [-0.4, -0.3, 0.4, 0.3]],
		[[0, -1, 0, 1], [-0.5, -1, 0, -0.4], [0.5, -1, 0, -0.4]],
		[[-0.5, -1, 0.5, 1], [0.5, -1, -0.5, 1]],
		[[0, -1, 0, 1], [0, -1, 0.5, -0.5], [0.5, -0.5, 0, 0], [0, 0, 0.5, 0.5], [0.5, 0.5, 0, 1]],
	]
	for i in 16:
		var a := TAU * i / 16.0
		var center := c + Vector2(cos(a), sin(a)) * 206
		var rot := a + PI / 2
		for seg in runes[i % 8]:
			var p1 := center + Vector2(seg[0], seg[1]).rotated(rot) * 15
			var p2 := center + Vector2(seg[2], seg[3]).rotated(rot) * 15
			_line(img, p1, p2, 4.5)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.albedo_color = Color("3fa9f5")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * rune_radius * 2.25
	var mi := MeshInstance3D.new()
	mi.name = "RuneCircle"
	mi.mesh = plane
	mi.material_override = mat
	mi.position = rune_center + Vector3(0, 0.012, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var light := OmniLight3D.new()
	light.name = "RuneLight"
	light.light_color = Color("7fcfff")
	light.light_energy = 0.6
	light.omni_range = 4.5
	light.position = rune_center + Vector3(0, 1.2, 0)
	add_child(light)
	# Stehende Steine mit Kollision
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color("9a958a")
	stone_mat.roughness = 0.9
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var p := rune_center + Vector3(cos(a), 0, sin(a)) * (rune_radius + 0.35)
		var h := rng.randf_range(0.7, 1.05)
		_static_box(p + Vector3(0, h * 0.5, 0), Vector3(0.28, h, 0.22), -a, stone_mat)


func _ring(img: Image, c: Vector2, r: float, w: float) -> void:
	var steps := int(TAU * r * 1.5)
	for i in steps:
		var a := TAU * i / steps
		_dot(img, c + Vector2(cos(a), sin(a)) * r, w)


func _line(img: Image, a: Vector2, b: Vector2, w: float) -> void:
	var n := int(a.distance_to(b) * 1.5) + 1
	for i in n + 1:
		_dot(img, a.lerp(b, float(i) / n), w)


func _dot(img: Image, p: Vector2, w: float) -> void:
	for x in range(int(p.x - w - 1), int(p.x + w + 2)):
		for y in range(int(p.y - w - 1), int(p.y + w + 2)):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var d := Vector2(x, y).distance_to(p)
			var al := clampf(w - d + 0.5, 0.0, 1.0)
			if al > img.get_pixel(x, y).a:
				img.set_pixel(x, y, Color(1, 1, 1, al))


func _static_box(pos: Vector3, size: Vector3, ry: float, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = ry
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)


func _is_reserved(p: Vector3) -> bool:
	var flat := Vector2(p.x, p.z)
	return flat.distance_to(Vector2(rune_center.x, rune_center.z)) < rune_radius + 1.2 \
		or flat.distance_to(Vector2(ally_spot.x, ally_spot.z)) < 2.6 \
		or flat.distance_to(Vector2(foe_spot.x, foe_spot.z)) < 2.6


func _build_decor() -> void:
	var pine_mats := []
	for c in [Color("2f5a3c"), Color("3a6b45"), Color("27503a")]:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.95
		pine_mats.append(m)
	var trunk := StandardMaterial3D.new()
	trunk.albedo_color = Color("6b4a33")
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color("9a958a")
	rock_mat.roughness = 0.95
	var tuft_mat := StandardMaterial3D.new()
	tuft_mat.albedo_color = Color("6c9244")
	for c: Vector2i in levels.keys():
		var lvl: int = levels[c]
		var p := cell_center(c) + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
		if _is_reserved(p):
			continue
		var roll := rng.randf()
		if lvl >= 1 and roll < 0.02 + lvl * 0.03 + _cluster(p):
			_pine(p, rng.randf_range(0.75, 1.35), pine_mats[rng.randi() % 3], trunk)
		elif roll > 0.94:
			_rock(p, rng.randf_range(0.18, 0.4), rock_mat)
		elif lvl >= 1 and roll > 0.6:
			for i in 3:
				var t := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = 0.05
				cm.height = 0.22
				cm.radial_segments = 3
				t.mesh = cm
				t.material_override = tuft_mat
				t.position = p + Vector3(rng.randf_range(-0.4, 0.4), 0.1, rng.randf_range(-0.4, 0.4))
				t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(t)


func _cluster(p: Vector3) -> float:
	# Bäume in Gruppen statt gleichmäßig verteilt
	var n := sin(p.x * 0.45 + 1.3) * cos(p.z * 0.38 - 0.7)
	return clampf(n - 0.15, 0.0, 1.0) * 0.55


func _pine(p: Vector3, s: float, mat: Material, trunk: Material) -> void:
	var body := StaticBody3D.new()
	body.position = p
	add_child(body)
	var tm := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.07 * s
	tc.bottom_radius = 0.1 * s
	tc.height = 0.5 * s
	tc.radial_segments = 5
	tm.mesh = tc
	tm.material_override = trunk
	tm.position.y = 0.25 * s
	body.add_child(tm)
	for i in 3:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = (0.62 - i * 0.15) * s
		cm.height = (0.9 - i * 0.12) * s
		cm.radial_segments = 7
		cone.mesh = cm
		cone.material_override = mat
		cone.position.y = (0.75 + i * 0.42) * s
		cone.rotation.y = rng.randf() * TAU
		body.add_child(cone)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.3 * s
	cyl.height = 1.9 * s
	cs.shape = cyl
	cs.position.y = 0.95 * s
	body.add_child(cs)


func _rock(p: Vector3, s: float, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = p
	body.rotation.y = rng.randf() * TAU
	add_child(body)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = s
	sm.height = s * 1.2
	sm.radial_segments = 6
	sm.rings = 3
	mi.mesh = sm
	mi.material_override = mat
	mi.position.y = s * 0.3
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = s * 0.8
	cs.shape = sh
	cs.position.y = s * 0.2
	body.add_child(cs)
