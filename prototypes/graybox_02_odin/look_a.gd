class_name LookA
extends RefCounted
## Look A "Dunkle Miniatur": diorama shapes, Diablo-4-like lighting – dirt, fog, light shafts,
## particles, muted earthy palette (colour only in fire, blood and Odin's magic).
## Desktop (Forward+): volumetric fog + god rays. Web (Compatibility): depth fog fallback.

const PACK := "res://assets/models/pack/"
const BATTLE := "res://assets/models/battle/"
const C_MUD_A := Color(0.24, 0.2, 0.14)
const C_MUD_B := Color(0.36, 0.33, 0.22)

static func is_web() -> bool:
	return OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility"

static func make_environment(web: bool) -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.06, 0.07, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.3, 0.36, 0.48)
	e.ambient_light_energy = 1.05
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.35
	e.glow_enabled = true
	e.glow_intensity = 0.65
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 1.1
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.0
	e.adjustment_contrast = 1.18
	e.adjustment_brightness = 1.04
	if web:
		e.fog_enabled = true
		e.fog_light_color = Color(0.42, 0.45, 0.48)
		e.fog_density = 0.018
		e.fog_height = 0.6
		e.fog_height_density = 0.25
	else:
		e.ssao_enabled = true
		e.ssr_enabled = true  # puddles mirror figures, trees and fire
		e.ssr_max_steps = 48
		e.ssao_intensity = 1.6
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = 0.008
		e.volumetric_fog_albedo = Color(0.5, 0.56, 0.66)
		e.volumetric_fog_anisotropy = 0.6
		e.volumetric_fog_length = 70.0
		e.volumetric_fog_ambient_inject = 0.35
		e.fog_enabled = true
		e.fog_light_color = Color(0.26, 0.3, 0.36)
		e.fog_density = 0.012
		e.fog_sky_affect = 0.0
	return e

## Builds sky light, ground, set dressing and ambient particles under `root`.
static func dress(root: Node3D, arena: Vector2) -> void:
	_bowl = arena
	var web := is_web()
	var we := WorldEnvironment.new()
	we.environment = make_environment(web)
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.95, 0.72, 0.55)   # last dusk light, low and weak
	sun.light_energy = 1.3
	sun.light_volumetric_fog_energy = 2.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	sun.shadow_blur = 0.6
	sun.rotation_degrees = Vector3(-22, -70, 0)
	root.add_child(sun)
	var fill := DirectionalLight3D.new()  # cold rim from the other side keeps silhouettes readable
	fill.light_color = Color(0.42, 0.52, 0.72)
	fill.light_energy = 0.6
	fill.rotation_degrees = Vector3(-40, 120, 0)
	root.add_child(fill)
	_ground(root, arena)
	if not web:
		root.add_child(ground_mist(arena))
	_dress_edges(root, arena)
	_fires(root, arena)
	root.add_child(ambient_particles(arena))
	root.add_child(PostFx.new())

## Low mist lying in the hollows: a FogVolume hugging the ground.
static func ground_mist(arena: Vector2) -> FogVolume:
	var fv := FogVolume.new()
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fv.size = Vector3(arena.x + 20, 1.6, arena.y + 16)
	fv.position.y = 0.3
	var fm := FogMaterial.new()
	fm.density = 0.08
	fm.albedo = Color(0.6, 0.65, 0.7)
	fm.height_falloff = 1.2
	fm.edge_fade = 0.4
	fv.material = fm
	return fv

static func _noise_tex(freq: float, seed: int, as_normal := false) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.noise = n
	t.as_normal_map = as_normal
	if as_normal:
		t.bump_strength = 6.0
	return t

const GROUND_SHADER := """
shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D mask : filter_linear, repeat_disable;   // R grass, G puddles, B gravel
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;   // low-freq noise for breakup
uniform sampler2D mud_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 ground_size = vec2(62.0, 44.0);
uniform float tile_m = 3.4;          // metres per texture repeat
uniform float soften = 0.6;          // mip bias: >0 softens photo detail toward the toy look
uniform float saturation = 0.82;
uniform vec3 grade : source_color = vec3(1.0, 0.95, 0.88);
uniform float brightness = 0.9;
uniform vec3 wet : source_color = vec3(0.1, 0.095, 0.09);
uniform float bowl_rules = 1.0;   // 1: battle bowl (grass up high, water only down low); 0: island (mask decides)
varying vec3 wpos;
varying vec3 wn;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
vec2 rot(vec2 p, float a) { float c = cos(a), s = sin(a); return vec2(c * p.x - s * p.y, s * p.x + c * p.y); }
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
void fragment() {
	vec2 w = wpos.xz;
	vec3 m = texture(mask, w / ground_size + 0.5).rgb;
	float n1 = texture(detail, w * 0.035).r;
	float n2 = texture(detail, w * 0.13 + 7.3).r;
	// anti-tiling: two rotated/offset samples blended by low-freq noise
	vec2 ua = w / tile_m;
	vec2 ub = rot(w, 0.9) / (tile_m * 1.37) + 0.37;
	float ab = smoothstep(0.35, 0.65, n2);
	vec3 mud = mix(texture(mud_albedo, ua, soften).rgb, texture(mud_albedo, ub, soften).rgb, ab);
	vec3 mudn = mix(texture(mud_normal, ua, soften).rgb, texture(mud_normal, ub, soften).rgb, ab);
	vec2 us = rot(w, 2.1) / (tile_m * 1.2) + 0.11;
	vec3 soil = texture(soil_albedo, us, soften).rgb;
	vec3 soiln = texture(soil_normal, us, soften).rgb;
	float soil_w = smoothstep(0.42, 0.72, n1) * 0.7;
	vec3 col = mix(mud, soil, soil_w);
	vec3 nrm = mix(mudn, soiln, soil_w);
	// gravel + leaves on trampled patches (height-blended against the mud)
	vec2 ug = rot(w, 4.0) / (tile_m * 0.8);
	vec3 grv = texture(gravel_albedo, ug, soften).rgb;
	float gw = smoothstep(0.66, 0.8, m.b + (lum(grv) - 0.15) * 0.6 + (n2 - 0.5) * 0.15) * 0.9;
	col = mix(col, grv, gw);
	nrm = mix(nrm, texture(gravel_normal, ug, soften).rgb, gw);
	// grass toward the edges, ragged border
	vec2 uq = w / (tile_m * 1.1) + 0.63;
	vec3 grs = texture(grass_albedo, uq, soften).rgb;
	float qw = smoothstep(0.42, 0.62, m.r + (n2 - 0.5) * 0.3 + (lum(grs) - 0.12) * 0.5);
	qw = max(qw, bowl_rules * smoothstep(0.35, 1.3, wpos.y + (n1 - 0.5) * 1.2));   // the bowl's rim is overgrown
	col = mix(col, grs, qw);
	nrm = mix(nrm, texture(grass_normal, uq, soften).rgb, qw);
	// bare rock on the steep slopes of the bowl (side projections, no stretching)
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);
	float rw = smoothstep(0.1, 0.24, slope + (n2 - 0.5) * 0.12 + (n1 - 0.5) * 0.08);
	vec2 bw = abs(wn.xz) + 0.001;
	bw /= bw.x + bw.y;
	vec2 rx = vec2(wpos.z, wpos.y) / (tile_m * 1.3);
	vec2 rz = vec2(wpos.x, wpos.y) / (tile_m * 1.3) + 0.5;
	vec3 rck = texture(rock_albedo, rx, soften).rgb * bw.x + texture(rock_albedo, rz, soften).rgb * bw.y;
	vec3 rckn = texture(rock_normal, rx, soften).rgb * bw.x + texture(rock_normal, rz, soften).rgb * bw.y;
	col = mix(col, rck * 0.85, rw);
	nrm = mix(nrm, rckn, rw);
	qw = max(qw, rw);   // rock is dry too
	// colour grade toward the target frame: less saturated, warm, a touch darker
	col = mix(vec3(lum(col)), col, saturation) * grade * brightness;
	// wet mud: darker and glossy, puddles fill the low (dark) spots of the texture
	float level = mix(1.0, 1.0 - smoothstep(0.05, 0.4, wpos.y), bowl_rules);
	qw = max(qw, 1.0 - level);
	float wetness = (1.0 - qw) * smoothstep(0.3, 0.75, n1 * 0.7 + m.g * 0.5);   // wet in patches, not everywhere
	col *= 1.0 - wetness * 0.28;
	float puddle = smoothstep(0.72, 0.78, m.g + (0.18 - lum(mud)) * 0.5) * (1.0 - qw);   // small, scattered
	float rim = smoothstep(0.62, 0.74, m.g) * (1.0 - puddle) * (1.0 - qw);
	col *= 1.0 - rim * 0.2;
	col = mix(col, wet, puddle * 0.7);
	ALBEDO = col;
	float cav = 1.0 - lum(mud) * 2.0;   // crevices hold water -> shinier
	ROUGHNESS = mix(mix(0.95, 0.5 - cav * 0.12, wetness), 0.03, puddle);
	SPECULAR = mix(mix(0.25, 0.5, wetness), 0.9, puddle);
	NORMAL_MAP = mix(nrm, vec3(0.5, 0.5, 1.0), puddle);
	NORMAL_MAP_DEPTH = mix(1.0, 0.6, qw);
}
"""

const GROUND_TEX := "res://assets/textures/ground/"

## Ground material: real CC0 textures (mud, soil, gravel, grass) blended by the mask.
static func ground_material(size: Vector2, mask: Image = null) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = GROUND_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	if mask == null:
		mask = make_ground_mask(size)
	m.set_shader_parameter("mask", ImageTexture.create_from_image(mask))
	m.set_shader_parameter("detail", _noise_tex(0.02, 3))
	for k in ["mud", "soil", "gravel", "grass", "rock"]:
		m.set_shader_parameter(k + "_albedo", load(GROUND_TEX + k + "_albedo.jpg"))
		m.set_shader_parameter(k + "_normal", load(GROUND_TEX + k + "_normal.jpg"))
	m.set_shader_parameter("ground_size", size)
	return m

const GROUND_EXTRA := Vector2(30, 24)

static var _bowl := Vector2.ZERO   # arena of the dressed scene; props snap onto the ground
static var _hn: FastNoiseLite

## Diorama bowl: flat where the units fight, earth walls rising around it – high at the back
## (they hide the horizon like in the target frame), low at the front so the camera sees in.
static func ground_height(x: float, z: float, arena: Vector2) -> float:
	var dx := maxf(absf(x) - (arena.x / 2.0 + 2.0), 0.0)
	var dz := maxf(absf(z) - (arena.y / 2.0 + 1.8), 0.0)
	var d := sqrt(dx * dx + dz * dz)
	if d <= 0.0:
		return 0.0
	if _hn == null:
		_hn = FastNoiseLite.new()
		_hn.seed = 51
		_hn.frequency = 0.08
		_hn.fractal_octaves = 3
	var n := _hn.get_noise_2d(x, z)
	var hmax := lerpf(1.6, 5.5, smoothstep(-0.3, 1.0, -z / (arena.y * 0.5)))
	var rise := smoothstep(0.0, 7.0 + n * 2.0, d)
	return rise * hmax * (1.0 + n * 0.3) + maxf(n, 0.0) * rise * 1.2

## Ground mesh with the bowl baked in (0.5 m grid, normals + tangents for the normal maps).
static func ground_mesh(size: Vector2, arena: Vector2) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := int(size.x * 2.0)
	var nz := int(size.y * 2.0)
	for j in nz + 1:
		for i in nx + 1:
			var x := -size.x / 2.0 + size.x * i / nx
			var z := -size.y / 2.0 + size.y * j / nz
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, ground_height(x, z, arena), z))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(a + nx + 1)
			st.add_index(a + 1)
			st.add_index(a + nx + 2)
			st.add_index(a + nx + 1)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

## Mask image covering the ground plane: R grass, G puddles, B gravel. Also used on the CPU
## to place grass tufts exactly where the ground is green.
static func make_ground_mask(size: Vector2) -> Image:
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var ng := FastNoiseLite.new()
	ng.seed = 11
	ng.frequency = 0.09
	ng.fractal_octaves = 3
	var np := FastNoiseLite.new()
	np.seed = 23
	np.frequency = 0.16
	var nb := FastNoiseLite.new()
	nb.seed = 37
	nb.frequency = 0.22
	for y in 256:
		for x in 256:
			var w := Vector2((x / 255.0 - 0.5) * size.x, (y / 255.0 - 0.5) * size.y)
			# more grass toward the edges, trampled mud in the middle of the field
			var edge := clampf((absf(w.x) / (size.x * 0.5) + absf(w.y) / (size.y * 0.5)) * 0.6, 0.0, 1.0)
			var g := clampf(ng.get_noise_2dv(w) * 0.4 + edge * 0.9 - 0.15, 0.0, 1.0)
			var p := clampf(np.get_noise_2dv(w) * 0.5 + 0.5, 0.0, 1.0)
			var b := clampf(nb.get_noise_2dv(w) * 0.5 + 0.45, 0.0, 1.0)
			img.set_pixel(x, y, Color(g, p, b))
	return img

static func _ground(root: Node3D, arena: Vector2) -> void:
	var size := arena + GROUND_EXTRA
	var mi := MeshInstance3D.new()
	var mask := make_ground_mask(size)
	mi.mesh = ground_mesh(size, arena)
	mi.material_override = ground_material(size, mask)
	root.add_child(mi)
	_plants(root, mask, size, arena)
	_debris(root, arena)

## Low-poly plant clumps (grass, ferns, bushes) where the mask is green – mostly at the edges.
static func _plants(root: Node3D, mask: Image, size: Vector2, arena: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var kinds := [["grass_tall.glb", 1.3, 1.9], ["grass_tall.glb", 1.3, 1.9], ["fern_a.glb", 1.2, 1.7], ["fern_b.glb", 1.2, 1.7], ["bush_a.glb", 1.0, 1.4], ["bush_c.glb", 1.0, 1.4]]
	var placed := 0
	var tries := 0
	while placed < 150 and tries < 6000:
		tries += 1
		var w := Vector2(rng.randf_range(-size.x / 2 + 4, size.x / 2 - 4), rng.randf_range(-size.y / 2 + 3, size.y / 2 - 3))
		var px := mask.get_pixel(clampi(int((w.x / size.x + 0.5) * 255), 0, 255), clampi(int((w.y / size.y + 0.5) * 255), 0, 255))
		if px.r < 0.55 or px.g > 0.62:
			continue
		var k: Array = kinds[rng.randi() % kinds.size()]
		_place(root, PACK + k[0], Vector3(w.x, 0, w.y), rng.randf() * TAU, rng.randf_range(k[1], k[2]))
		placed += 1

## Thousands of small grass tufts where the mask is green (one MultiMesh, cheap).
static func _grass(mask: Image, size: Vector2) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var tries := 0
	while xforms.size() < 7000 and tries < 90000:
		tries += 1
		var w := Vector2(rng.randf_range(-size.x / 2, size.x / 2), rng.randf_range(-size.y / 2, size.y / 2))
		var px := mask.get_pixel(clampi(int((w.x / size.x + 0.5) * 255), 0, 255), clampi(int((w.y / size.y + 0.5) * 255), 0, 255))
		if px.g > 0.64 or rng.randf() > smoothstep(0.42, 0.75, px.r):
			continue
		var sc := rng.randf_range(0.8, 1.6) * (0.7 + px.r * 0.7)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.5), sc))
		xforms.append(Transform3D(b, Vector3(w.x, 0, w.y)))
		var tone := rng.randf_range(0.75, 1.15)
		colors.append(Color(0.75 * tone, 0.8 * tone, 0.5 * tone))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _tuft_mesh()
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi

## A tuft: six thin tapered blades, dark at the root, lighter at the tip.
static func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for k in 6:
		var a := TAU * k / 6.0 + rng.randf() * 0.5
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.04, 0.12)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.018
		var base := Vector3(cos(a), 0, sin(a)) * 0.03
		var h := rng.randf_range(0.18, 0.32)
		var tip := base + lean + Vector3(0, h, 0)
		for v in [[base - side, Color(0.25, 0.28, 0.12)], [base + side, Color(0.25, 0.28, 0.12)], [tip, Color(0.55, 0.6, 0.3)]]:
			st.set_color(v[1])
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	st.set_material(LookMaterials.grass())
	return st.commit()

## Battle leftovers: arrows stuck in the mud, dropped shields and spears, logs, broken fences, pots.
static func _debris(root: Node3D, arena: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var hx := arena.x / 2.0 - 1.0
	var hz := arena.y / 2.0 - 1.0
	for i in 22:  # arrows, stuck at an angle
		var a := _place(root, "res://assets/weapons/arrow.glb", Vector3(rng.randf_range(-hx, hx), 0.0, rng.randf_range(-hz, hz)), rng.randf() * TAU, 1.3)
		if a:
			a.rotation.x = deg_to_rad(rng.randf_range(115, 155))
			a.position.y = 0.25
	var weapons := ["round_shield_blue_white", "round_shield_red_blue", "kite_shield", "spear", "short_sword", "sword", "great_axe", "bow", "quiver"]
	for i in 45:  # dropped weapons and shields, lying in the mud
		var wname: String = weapons[rng.randi() % weapons.size()]
		var w := _place(root, "res://assets/weapons/%s.glb" % wname, Vector3(rng.randf_range(-hx, hx), 0.0, rng.randf_range(-hz, hz)), rng.randf() * TAU, 1.45)
		if w:
			w.rotation.x = PI / 2 + rng.randf_range(-0.12, 0.12)
			w.position.y = 0.05
	for i in 12:  # bearded axes (Meshy), lying flat
		var ax := _place(root, BATTLE + "axe.glb", Vector3(rng.randf_range(-hx, hx), 0.0, rng.randf_range(-hz, hz)), rng.randf() * TAU, 1.0, true)
		if ax:
			ax.rotation.x = -PI / 2 + rng.randf_range(-0.1, 0.1)
			ax.position.y = 0.06
	var bits := [[PACK + "rocks_a.glb", 1.3], [PACK + "rocks_b.glb", 1.2], [PACK + "rocks_c.glb", 1.4], [PACK + "rocks_a.glb", 0.8], [PACK + "logs_c.glb", 1.3]]
	for i in 28:
		var it: Array = bits[rng.randi() % bits.size()]
		_place(root, it[0], Vector3(rng.randf_range(-hx, hx), 0.0, rng.randf_range(-hz, hz)), rng.randf() * TAU, it[1])
	for i in 14:  # old blood in the mud
		blood_decal(Vector3(rng.randf_range(-hx, hx), 0.0, rng.randf_range(-hz, hz)), root, rng.randf_range(0.8, 2.2))
	_place(root, PACK + "cart.glb", Vector3(-hx + 4, 0, -hz + 3), 0.6, 1.3).rotation.z = 0.25  # tipped over
	_place(root, PACK + "barrow.glb", Vector3(hx - 5, 0, hz - 2), 2.2, 1.2)
	_corpses(root, rng, hx, hz)

## Fallen warriors from an earlier skirmish (death pose, they do not take part).
static func _corpses(root: Node3D, rng: RandomNumberGenerator, hx: float, hz: float) -> void:
	var kinds := ["saxon", "warrior", "spearman", "saxon", "warrior", "saxon"]
	var spots := [Vector3(-6, 0, -4.5), Vector3(3.5, 0, -5.5), Vector3(-3, 0, 5.5), Vector3(8.5, 0, 4.5), Vector3(-11, 0, -1.5), Vector3(13, 0, -6)]
	for i in kinds.size():
		var c := CharFactory.make(kinds[i])
		c.scale = Vector3.ONE * 1.45
		c.position = spots[i]
		c.rotation.y = rng.randf() * TAU
		(c.get_node("Anim") as AnimationPlayer).autoplay = ""  # must be cleared before entering the tree
		root.add_child(c)
		var m := LookMaterials.facet(Color(0.8, 0.72, 0.68), Color(1.0, 0.6, 0.4), 0.1, 0.8)
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			for si in (mi as MeshInstance3D).mesh.get_surface_count():
				(mi as MeshInstance3D).set_surface_override_material(si, m)
		var ap: AnimationPlayer = c.get_node("Anim")
		ap.play("death")
		ap.seek(ap.current_animation_length - 0.01, true)
		ap.pause()
		blood_decal(spots[i], root, 1.8)

## keep_material: textured models (Meshy, PBR) keep their own material instead of the facet shader.
static func _place(root: Node3D, path: String, pos: Vector3, rot: float, scale: float, keep_material := false) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	if _bowl != Vector2.ZERO and pos.y == 0.0:
		var h := ground_height(pos.x, pos.z, _bowl)
		if h > 0.01:
			pos.y = h - 0.15   # sink a little so nothing floats on slopes
	n.position = pos
	n.rotation.y = rot
	n.scale = Vector3.ONE * scale
	root.add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not keep_material:
			(mi as MeshInstance3D).material_override = prop_material_hq()
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n

static var _prop_hq: ShaderMaterial

static func prop_material_hq() -> ShaderMaterial:
	if _prop_hq == null:
		_prop_hq = LookMaterials.facet(Color(0.9, 0.87, 0.82), Color(1.0, 0.86, 0.62), 0.12, 0.6)
	return _prop_hq

static var _prop_mat: StandardMaterial3D

## The pack models are vertex-coloured; muted and a little grimy for Look A.
static func prop_material() -> StandardMaterial3D:
	if _prop_mat == null:
		_prop_mat = StandardMaterial3D.new()
		_prop_mat.vertex_color_use_as_albedo = true
		_prop_mat.vertex_color_is_srgb = true
		_prop_mat.albedo_color = Color(0.85, 0.83, 0.78)
		_prop_mat.roughness = 0.92
		_prop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _prop_mat

static func _dress_edges(root: Node3D, arena: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var hx := arena.x / 2.0
	var hz := arena.y / 2.0
	# pines crowd the rim of the bowl: dense at the back, thinner on the sides
	for i in 46:
		var pos: Vector3
		if i < 24:
			pos = Vector3(rng.randf_range(-hx - 12, hx + 12), 0, -hz - rng.randf_range(4.5, 12.0))
		elif i < 35:
			pos = Vector3(-hx - rng.randf_range(5.0, 12.0), 0, rng.randf_range(-hz - 6, hz + 4))
		else:
			pos = Vector3(hx + rng.randf_range(5.0, 12.0), 0, rng.randf_range(-hz - 6, hz + 4))
		_place(root, BATTLE + ("pine_tall.glb" if rng.randf() < 0.7 else "pine_small.glb"), pos, rng.randf() * TAU, rng.randf_range(2.0, 3.4))
	# big rocks break out of the slopes
	for k in 18:
		var pos: Vector3
		match k % 3:
			0: pos = Vector3(rng.randf_range(-hx - 4, hx + 4), 0, -hz - rng.randf_range(2.5, 5.0))
			1: pos = Vector3(-hx - rng.randf_range(2.5, 5.0), 0, rng.randf_range(-hz - 3, hz + 1))
			_: pos = Vector3(hx + rng.randf_range(2.5, 5.0), 0, rng.randf_range(-hz - 3, hz + 1))
		_place(root, BATTLE + ("cliff_rock.glb" if k % 2 else "boulder.glb"), pos, rng.randf() * TAU, rng.randf_range(2.2, 3.8))
	# rocks, bushes, ferns, tall grass at the edges and a few inside
	var props := ["rocks_a.glb", "rocks_b.glb", "rocks_c.glb", "bush_a.glb", "bush_b.glb", "fern_a.glb", "fern_b.glb", "grass_tall.glb", "grass_tall.glb", "grass_tall.glb"]
	for i in 70:
		var edge := rng.randf() < 0.8
		var pos: Vector3
		if edge:
			var side := rng.randi() % 4
			match side:
				0: pos = Vector3(rng.randf_range(-hx, hx), 0, -hz + rng.randf_range(-1.0, 1.5))
				1: pos = Vector3(rng.randf_range(-hx, hx), 0, hz + rng.randf_range(-1.5, 2.5))
				2: pos = Vector3(-hx + rng.randf_range(-1.0, 1.5), 0, rng.randf_range(-hz, hz))
				_: pos = Vector3(hx + rng.randf_range(-1.5, 1.0), 0, rng.randf_range(-hz, hz))
		else:
			pos = Vector3(rng.randf_range(-hx + 2, hx - 2), 0, rng.randf_range(-hz + 1.5, -hz + 4) if rng.randf() < 0.5 else rng.randf_range(hz - 4, hz - 1.5))
		_place(root, PACK + props[rng.randi() % props.size()], pos, rng.randf() * TAU, rng.randf_range(1.0, 1.8))
	# palisade behind the fires, banners, big low-poly boulders
	var x := -hx - 1.0
	while x < hx + 1.0:
		_place(root, PACK + "palisade_wall.glb", Vector3(x, 0, -hz - 1.2 - rng.randf() * 0.4), rng.randf_range(-0.06, 0.06), 1.5)
		x += 2.6
	for k in 6:
		_place(root, PACK + "palisade_stakes.glb", Vector3(-hx - 0.8, 0, lerpf(-hz + 1, hz - 3, k / 5.0)), PI / 2, 1.4)
		_place(root, PACK + "palisade_stakes.glb", Vector3(hx + 0.8, 0, lerpf(-hz + 1, hz - 3, k / 5.0)), -PI / 2, 1.4)
	for bp in [Vector3(-6.5, 0, -hz - 0.4), Vector3(4.5, 0, -hz - 0.4), Vector3(hx - 1.5, 0, -2.0)]:
		root.add_child(banner(bp))
	# a broken fence and a cairn give the place a history
	_place(root, PACK + "fence_broken.glb", Vector3(-hx + 3, 0, hz - 1.5), 0.3, 1.4)
	_place(root, PACK + "cairn.glb", Vector3(hx - 3, 0, -hz + 2), 0.0, 1.5)
	_place(root, PACK + "grave.glb", Vector3(-2, 0, -hz + 1.5), 0.2, 1.3)

const FIRE_SPOTS := [Vector3(-10, 0, -6.5), Vector3(-2.5, 0, -7.5), Vector3(6, 0, -6.8), Vector3(12.5, 0, -3.5), Vector3(-13, 0, 4.5), Vector3(11.5, 0, 6.5), Vector3(1.5, 0, 8.3)]

static func _fires(root: Node3D, arena: Vector2) -> void:
	var web := is_web()
	var i := 0
	for spot in FIRE_SPOTS:
		var fire := Node3D.new()
		fire.position = spot
		root.add_child(fire)
		_place(fire, BATTLE + "bonfire_big.glb", Vector3(0, 0.345 * 2.6 - 0.06, 0), i * 1.3, 2.6, true)   # logs, embers, stone ring (Meshy)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.52, 0.18)
		l.light_energy = 7.0
		l.omni_range = 11.0
		l.omni_attenuation = 1.4
		l.light_volumetric_fog_energy = 2.5
		l.position.y = 0.9
		l.shadow_enabled = not web and i < 4   # a few fires throw real shadows
		fire.add_child(l)
		var fp := fire_particles()   # flames lick up out of the log cone (as tall as the target frame)
		fp.position.y = 0.95
		fp.amount = 220
		fp.lifetime = 1.6
		(fp.process_material as ParticleProcessMaterial).emission_sphere_radius = 0.5
		(fp.process_material as ParticleProcessMaterial).scale_max = 1.35
		fire.add_child(fp)
		var sc := smoke_column()
		sc.position.y += 1.2
		fire.add_child(sc)
		var flicker := FireFlicker.new()
		flicker.light = l
		fire.add_child(flicker)
		i += 1

## A slow, rising column of smoke.
static func smoke_column() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 26
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.position.y = 1.0
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 14, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	pm.direction = Vector3(0.15, 1, 0)
	pm.spread = 12
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0.12, 0.1, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.scale_min = 1.0
	pm.scale_max = 1.6
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.3))
	sc.add_point(Vector2(1, 2.6))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.5, 0.45, 0.42, 0.0))
	ramp.add_point(0.12, Color(0.6, 0.55, 0.5, 0.35))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.3, 0.32, 0.35, 0.0))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	p.process_material = pm
	p.draw_pass_1 = _soft_quad(Color(0.36, 0.34, 0.33, 1), 1.4, false)
	return p

## Red war banner on a pole, cloth moving in the wind.
static func banner(pos: Vector3) -> Node3D:
	var b := Node3D.new()
	b.position = pos
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.04
	cm.bottom_radius = 0.05
	cm.height = 3.6
	cm.radial_segments = 6
	cm.material = prop_material_hq()
	pole.mesh = cm
	pole.position.y = 1.8
	b.add_child(pole)
	var cloth := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.75, 1.5)
	pm.subdivide_width = 4
	pm.subdivide_depth = 8
	pm.orientation = PlaneMesh.FACE_Z
	var sh := Shader.new()
	sh.code = BANNER_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	pm.material = m
	cloth.mesh = pm
	cloth.position = Vector3(0.42, 2.7, 0)
	b.add_child(cloth)
	return b

const BANNER_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
void vertex() {
	float f = (VERTEX.x + 0.375) / 0.75;   // 0 at the pole, 1 at the free edge
	VERTEX.z += sin(TIME * 2.2 + VERTEX.x * 4.0 + VERTEX.y * 2.0) * 0.09 * f;
	VERTEX.x -= f * f * 0.05;
}
void fragment() {
	float tatter = step(0.82, UV.y) * step(0.5, fract(UV.x * 3.0));
	if (tatter > 0.5) { discard; }
	ALBEDO = vec3(0.22, 0.03, 0.025) * (0.85 + 0.15 * sin(UV.y * 40.0));
	ROUGHNESS = 0.95;
}
"""

static func _soft_quad(color: Color, size: float, additive: bool) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	var g := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	g.gradient = gr
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = g
	q.material = m
	return q

## Floating dust and a few embers over the whole battlefield.
static func ambient_particles(arena: Vector2) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 260
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.visibility_aabb = AABB(Vector3(-arena.x, -1, -arena.y), Vector3(arena.x * 2, 8, arena.y * 2))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(arena.x / 2, 1.5, arena.y / 2)
	pm.gravity = Vector3(0, 0.02, 0)
	pm.direction = Vector3(1, 0.2, 0.3)
	pm.spread = 60
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.25
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.scale_min = 0.4
	pm.scale_max = 1.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.2, Color(1, 1, 1, 1))
	ramp.add_point(0.8, Color(1, 1, 1, 1))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	p.process_material = pm
	p.draw_pass_1 = _soft_quad(Color(0.9, 0.8, 0.65, 0.22), 0.06, true)
	p.position.y = 1.6
	return p

static func fire_particles() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 160
	p.lifetime = 1.4
	p.position.y = 0.5
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.38
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 20
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, 0.4, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.6
	pm.scale_curve = _shrink_curve()   # tongues taper as they rise instead of floating balls
	pm.scale_min = 0.35
	pm.scale_max = 1.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.4, 1))
	ramp.add_point(0.4, Color(1.0, 0.4, 0.1, 0.8))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.3, 0.1, 0.05, 0))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	p.process_material = pm
	p.draw_pass_1 = _soft_quad(Color(1.8, 1.05, 0.5, 1), 0.15, true)
	return p

static func _shrink_curve() -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0, 0.6))
	c.add_point(Vector2(0.25, 1.0))
	c.add_point(Vector2(1, 0.0))
	var t := CurveTexture.new()
	t.curve = c
	return t

## Red burst on a hit.
static func blood_burst(at: Vector3, parent: Node) -> void:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 18
	p.lifetime = 0.7
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 3.5
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	p.process_material = pm
	p.draw_pass_1 = _soft_quad(Color(0.55, 0.03, 0.02, 0.95), 0.09, false)
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)

## Iron on iron: a spray of short bright sparks and a blink of light.
static func spark_burst(at: Vector3, parent: Node) -> void:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 12
	p.lifetime = 0.32
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0.6, 0)
	pm.spread = 75
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 6.5
	pm.gravity = Vector3(0, -14, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.0
	pm.scale_curve = _shrink_curve()
	p.process_material = pm
	p.draw_pass_1 = _soft_quad(Color(1.0, 0.78, 0.38, 1.0), 0.07, true)
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.light_energy = 2.2
	l.omni_range = 2.5
	parent.add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.12)
	tw.tween_callback(l.queue_free)

## A soft burst of dust and leaves where someone breaks out of the undergrowth.
static func dust_burst(at: Vector3, parent: Node) -> void:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 14
	p.lifetime = 1.1
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 80
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.2
	pm.gravity = Vector3(0, -0.6, 0)
	pm.damping_min = 1.5
	pm.damping_max = 2.5
	pm.scale_min = 1.6
	pm.scale_max = 3.0
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.8))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	p.draw_pass_1 = _soft_quad(Color(0.62, 0.55, 0.42, 0.55), 0.35, false)
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)

static var _blood_tex: Texture2D

## Dark blood pool that stays on the ground.
static func blood_decal(at: Vector3, parent: Node, size: float) -> Decal:
	if _blood_tex == null:
		var g := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.set_color(0, Color(0.32, 0.02, 0.02, 0.95))
		gr.add_point(0.55, Color(0.25, 0.01, 0.01, 0.85))
		gr.set_color(gr.get_point_count() - 1, Color(0.2, 0.0, 0.0, 0.0))
		g.gradient = gr
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.width = 128
		g.height = 128
		_blood_tex = g
	var d := Decal.new()
	d.texture_albedo = _blood_tex
	d.size = Vector3(size, 0.6, size * randf_range(0.6, 1.0))
	parent.add_child(d)
	d.global_position = at + Vector3(0, 0.1, 0)
	d.rotation.y = randf() * TAU
	return d
