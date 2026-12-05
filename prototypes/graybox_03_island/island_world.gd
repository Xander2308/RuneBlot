class_name IslandWorld
extends Node3D
## Builds Level 1 on Alex' Meshy island: the Meshy terrain with faceted low-poly shading (Poly
## Haven textures only as close-range detail), paths painted into the ground, a faceted sea with a
## crisp foam line along the real shore, wooden staircases, the gate bridge over the channel and the
## pier, villages, pastures with animals, longships in the bay, chunky trees and boulder heaps.
## Golden afternoon light; fights switch to dusk in step 2.

const PACK := "res://assets/models/pack/"
const BATTLE := "res://assets/models/battle/"

const C_GRASS := Color(0.6, 0.65, 0.3)
const C_GRASS_HI := Color(0.71, 0.71, 0.36)
const C_SAND := Color(0.85, 0.7, 0.47)
const C_PATH := Color(0.82, 0.68, 0.5)
const C_ROCK := Color(0.56, 0.56, 0.54)
const C_ROCK_DK := Color(0.41, 0.41, 0.4)
const C_WOOD := Color(0.42, 0.27, 0.16)
const C_WOOD_DK := Color(0.28, 0.17, 0.1)
const C_THATCH := Color(0.8, 0.68, 0.43)
const C_PINE := Color(0.34, 0.5, 0.25)
const C_LEAF := Color(0.52, 0.65, 0.26)
const C_TRUNK := Color(0.38, 0.25, 0.15)
const C_BOULDER := Color(0.62, 0.6, 0.6)
const C_FOAM := Color(0.95, 0.96, 0.97)
const C_SEA := Color(0.2, 0.43, 0.69)
const C_SEA_DEEP := Color(0.08, 0.21, 0.36)      # open water: deeper, quieter than the old cartoon blue
const C_SEA_SHALLOW := Color(0.2, 0.5, 0.58)   # over the shelf round the island

const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
varying vec3 wpos;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(w.x * 0.21 + TIME * 0.6) * 0.16 + cos(w.z * 0.18 + w.x * 0.07 + TIME * 0.5) * 0.13 + sin((w.x + w.z) * 0.6 + TIME * 1.3) * 0.04;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	if (n.y < 0.0) { n = -n; }
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = pow(COLOR.rgb, vec3(2.2));   // vertex colours are sRGB
	ROUGHNESS = 0.38;   // the facets catch the low sun as they rock
	SPECULAR = 0.5;
}
"""

const TERRAIN_SHADER := """
shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D path_mask : filter_linear;
uniform vec4 mask_rect;   // x0, z0, width, depth (metres)
uniform vec3 path_col : source_color = vec3(0.8, 0.66, 0.48);
uniform sampler2D detail_grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 puddle_col = vec3(0.012, 0.011, 0.01);   // the browser has no reflections: lifted there, or puddles read as holes
uniform float cloud_shadow = 0.22;   // drifting cloud shadows over the island (softer at dusk)
uniform float detail_near = 18.0;
uniform float detail_far = 55.0;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));   // one normal per facet: the low-poly look
	if (dot(n, wnrm) < 0.0) { n = -n; }
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 col = texture(albedo_tex, UV).rgb;
	col = mix(vec3(lum(col)), col, 0.85) * vec3(0.97, 0.95, 0.92);
	float lilac = clamp((min(col.r, col.b) - col.g) * 16.0, 0.0, 1.0);   // Meshy's lilac cliffs -> cool grey stone
	col = mix(col, vec3(lum(col)) * vec3(0.98, 0.99, 1.0), lilac);   // a touch less lemon, closer to the reference olive
	float up = smoothstep(0.55, 0.85, n.y);
	vec2 muv = (wpos.xz - mask_rect.xy) / mask_rect.zw;
	float path = texture(path_mask, muv).r * up;
	col = mix(col, path_col * (0.94 + 0.06 * fract(sin(dot(floor(wpos.xz * 1.3), vec2(12.9, 78.2))) * 43758.5)), path);
	// the battle ground: trampled mud with puddles (the one place photo detail is allowed to lead)
	float nz = texture(noise_tex, wpos.xz * 0.035).r;
	// a ragged, trampled edge (tongues of mud into the grass, tufts of grass left in the mud), not a soft disc
	float edge_n = texture(noise_tex, wpos.xz * 0.075 + 7.7).r * 0.7 + texture(noise_tex, wpos.xz * 0.3 + 1.3).r * 0.3;
	float arena = smoothstep(0.3, 0.62, texture(path_mask, muv).g + (edge_n - 0.5) * 0.7) * up;
	vec3 mud = mix(texture(mud_tex, wpos.xz / 3.4).rgb, texture(soil_tex, wpos.xz / 4.1 + 0.3).rgb, smoothstep(0.4, 0.7, nz) * 0.6);
	mud = mix(vec3(lum(mud)), mud, 0.6) * vec3(0.92, 0.8, 0.7) * 0.62;   // dark, wet, less orange
	float pn = texture(noise_tex, wpos.xz * 0.022 + 3.1).r;
	float puddle = smoothstep(0.665, 0.685, pn) * smoothstep(0.5, 0.9, arena);
	float wet = smoothstep(0.6, 0.67, pn) * smoothstep(0.5, 0.9, arena);   // darker soaked rim around each puddle
	col = mix(col, mud, arena);
	col *= 1.0 - 0.35 * wet;
	col = mix(col, puddle_col, puddle * 0.92);   // linear: the mud itself is already ~0.05
	ROUGHNESS = mix(mix(0.92, 0.7, arena), 0.15, puddle);
	// Poly Haven only as close-range detail: a gentle breakup that fades out with distance
	float near = 1.0 - smoothstep(detail_near, detail_far, length(wpos - CAMERA_POSITION_WORLD));
	vec3 dg = texture(detail_grass, wpos.xz / 3.0).rgb;
	vec3 dr = texture(detail_rock, vec2(wpos.x + wpos.z, wpos.y) / 4.0).rgb;
	float d = mix(lum(dr) / 0.35, lum(dg) / 0.3, up);
	col *= mix(1.0, clamp(0.78 + 0.22 * d, 0.7, 1.2), near * 0.65);
	float cloud = smoothstep(0.42, 0.68, texture(noise_tex, wpos.xz * 0.009 + vec2(TIME * 0.006, TIME * 0.0035)).r);
	col *= 1.0 - cloud_shadow * cloud;
	ALBEDO = col;
	SPECULAR = mix(0.2, 0.3, puddle);   // no env reflection: only a small sun glint on the black water
}
"""

var layout: IslandLayout
var nav_region: NavigationRegion3D
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _blockers: StaticBody3D
var _flat_mat: StandardMaterial3D
## 0 day, 1 evening: blends toward dusk_target (fights happen at dusk, walking in brighter day).
var dusk := 0.0
var dusk_target := 0.0
const DUSK_RATE := 0.7   # per second: about 1.5 s for the switch
var _env: Environment
var _sun: DirectionalLight3D
var _fire_lights: Array[OmniLight3D] = []
var _veg_mat: ShaderMaterial
var _terrain_mat: ShaderMaterial
var markers := {}   ## ambush name → [ring, label]

## Vegetation: vertex colours like the rest, dissolving (dither) right in front of the camera and in
## a tube between the camera and what it looks at, so trees never hide the troop or a fight.
const VEG_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec3 focus = vec3(0.0, -1000.0, 0.0);
uniform float hole = 0.0;
uniform float fade_all = 0.0;   // a whole house standing in the way
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float bayer(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}
void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.92;
	vec3 cam = CAMERA_POSITION_WORLD;
	float fade = 1.0 - smoothstep(6.5, 11.0, distance(wpos, cam));   // anything this close to the lens is in the way
	if (hole > 0.0) {
		vec3 d = focus - cam;
		float t = clamp(dot(wpos - cam, d) / dot(d, d), 0.0, 1.0);
		float r = distance(wpos, cam + d * t);
		float tube = (1.0 - smoothstep(hole * 0.6, hole, r)) * smoothstep(0.15, 0.3, t) * (1.0 - smoothstep(0.92, 1.02, t));
		fade = max(fade, tube * 0.93);
	}
	fade = max(fade, fade_all);
	if (fade > bayer(FRAGCOORD.xy)) discard;
}
"""

## One material for everything tall the camera may look through: trees, houses, palisade, rocks, camp.
func _see_mat() -> ShaderMaterial:
	if _veg_mat == null:
		_veg_mat = ShaderMaterial.new()
		_veg_mat.shader = Shader.new()
		_veg_mat.shader.code = VEG_SHADER
	return _veg_mat

## Opens the see-through tube toward a point (radius 0 closes it).
func see_through(point: Vector3, radius: float) -> void:
	for m in [_veg_mat] + _house_mats:
		if m:
			m.set_shader_parameter("focus", point + Vector3(0, 1.0, 0))
			m.set_shader_parameter("hole", radius)

var houses: Array[MeshInstance3D] = []
var _house_mats: Array[ShaderMaterial] = []

## Houses dissolve as a whole (not just a hole) while the line from the camera to the troop
## passes through them.
func update_house_fade(cam: Vector3, focus: Vector3, delta: float) -> void:
	var a := Vector2(cam.x, cam.z)
	var b := Vector2(focus.x, focus.z)
	for h in houses:
		var c: Vector3 = h.get_meta("centre")
		var r: float = h.get_meta("radius")
		var p := Geometry2D.get_closest_point_to_segment(Vector2(c.x, c.z), a, b)
		var in_way := p.distance_to(Vector2(c.x, c.z)) < r and p.distance_to(b) > 1.5
		var m := h.material_override as ShaderMaterial
		var cur = m.get_shader_parameter("fade_all")
		var f: float = float(cur) if cur != null else 0.0
		m.set_shader_parameter("fade_all", move_toward(f, 0.85 if in_way else 0.0, delta * 2.5))

## An ambush that has been sprung loses its ground marking.
func clear_marker(name: String) -> void:
	for n in markers.get(name, []):
		(n as Node3D).visible = false
const DAY := {"sun_rot": Vector3(-40, -55, 0), "sun_col": Color(1.0, 0.88, 0.7), "sun_e": 2.9, "amb": Color(0.74, 0.78, 0.84), "amb_e": 0.9,
	"bg": Color(0.32, 0.53, 0.75), "fog": Color(0.66, 0.75, 0.86), "fog_d": 0.0006, "exp": 1.2, "fire": 1.0}
const DUSK := {"sun_rot": Vector3(-16, -62, 0), "sun_col": Color(1.0, 0.58, 0.32), "sun_e": 2.2, "amb": Color(0.62, 0.56, 0.62), "amb_e": 0.78,
	"bg": Color(0.24, 0.3, 0.42), "fog": Color(0.62, 0.5, 0.48), "fog_d": 0.0011, "exp": 1.12, "fire": 2.4}

## The bundle an ambush leaves behind: a tied cloth sack with a coin and a bone on it, a warm glow
## and a painted gold ring so it reads from the walking camera.
static func loot_bundle() -> Node3D:
	var root := Node3D.new()
	root.name = "Loot"
	var bob := Node3D.new()
	bob.scale = Vector3.ONE * 1.4
	root.add_child(bob)
	var sack := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.38
	sm.height = 0.62
	sm.radial_segments = 7
	sm.rings = 4
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.55, 0.4, 0.26)
	cloth.roughness = 0.95
	sm.material = cloth
	sack.mesh = sm
	sack.position.y = 0.3
	bob.add_child(sack)
	var neck := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.16
	cm.height = 0.22
	cm.radial_segments = 6
	cm.material = cloth
	neck.mesh = cm
	neck.position.y = 0.66
	bob.add_child(neck)
	for item in [["coin.glb", Vector3(0.32, 0.12, 0.18), 0.55], ["bone_long.glb", Vector3(-0.28, 0.06, 0.12), 0.5]]:
		var ps := load("res://assets/models/odin/" + item[0]) as PackedScene
		if ps:
			var n: Node3D = ps.instantiate()
			n.position = item[1]
			n.scale = Vector3.ONE * item[2]
			n.rotation = Vector3(0.3, randf() * TAU, 0.2)
			bob.add_child(n)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.4)
	l.light_energy = 1.4
	l.omni_range = 3.5
	l.position.y = 1.0
	root.add_child(l)
	var ring := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.2, 2.2)
	qm.orientation = PlaneMesh.FACE_Y
	var rs := ShaderMaterial.new()
	rs.shader = CombatUnit._ring_shader()
	rs.set_shader_parameter("tint", Color(1.0, 0.78, 0.3))
	rs.set_shader_parameter("strength", 0.7)
	qm.material = rs
	ring.mesh = qm
	ring.position.y = 0.04
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	var tw := bob.create_tween().set_loops()
	tw.tween_property(bob, "position:y", 0.12, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bob, "position:y", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	return root

func set_dusk(on: bool, instant := false) -> void:
	dusk_target = 1.0 if on else 0.0
	if instant:
		dusk = dusk_target
		_apply_light()

func _process(delta: float) -> void:
	if dusk != dusk_target:
		dusk = move_toward(dusk, dusk_target, DUSK_RATE * delta)
		_apply_light()

func _apply_light() -> void:
	if _env == null:
		return
	var t := smoothstep(0.0, 1.0, dusk)
	_sun.rotation_degrees = (DAY.sun_rot as Vector3).lerp(DUSK.sun_rot, t)
	_sun.light_color = (DAY.sun_col as Color).lerp(DUSK.sun_col, t)
	_sun.light_energy = lerpf(DAY.sun_e, DUSK.sun_e, t)
	_env.ambient_light_color = (DAY.amb as Color).lerp(DUSK.amb, t)
	_env.ambient_light_energy = lerpf(DAY.amb_e, DUSK.amb_e, t)
	_env.background_color = (DAY.bg as Color).lerp(DUSK.bg, t)
	_env.fog_light_color = (DAY.fog as Color).lerp(DUSK.fog, t)
	_env.fog_density = lerpf(DAY.fog_d, DUSK.fog_d, t)
	_env.tonemap_exposure = lerpf(DAY["exp"], DUSK["exp"], t)
	if LookA.is_web():   # the browser renderer has no SSAO and lights brighter: tone it to match desktop
		_sun.light_energy *= lerpf(0.72, 1.0, t)       # …but at dusk it lacks the fill: lift the shadows
		_env.ambient_light_energy *= lerpf(0.78, 1.35, t)
		_env.tonemap_exposure *= lerpf(0.9, 1.2, t)
		_env.adjustment_saturation = 0.88
	for l in _fire_lights:
		l.light_energy = l.get_meta("base") * lerpf(DAY.fire, DUSK.fire, t)
	if _terrain_mat:
		_terrain_mat.set_shader_parameter("cloud_shadow", lerpf(0.22, 0.08, t))
		if LookA.is_web():   # sky-tinted water instead of black
			_terrain_mat.set_shader_parameter("puddle_col", Vector3(0.05, 0.055, 0.065).lerp(Vector3(0.07, 0.05, 0.045), t))
	if not LookA.is_web():   # desktop: haze that the fires light up once the fight begins
		_env.volumetric_fog_enabled = t > 0.02
		_env.volumetric_fog_density = 0.005 * t
		_env.volumetric_fog_albedo = Color(0.62, 0.64, 0.78)   # cool haze: the fires glow orange against it
		_env.volumetric_fog_emission = Color(0.05, 0.03, 0.04) * t

func build(l: IslandLayout) -> void:
	layout = l
	_rng.seed = 12
	_noise.seed = 3
	_noise.frequency = 0.3
	_flat_mat = StandardMaterial3D.new()
	_flat_mat.vertex_color_use_as_albedo = true
	_flat_mat.vertex_color_is_srgb = true   # colours are picked in sRGB (otherwise everything washes out)
	_flat_mat.roughness = 0.92
	_flat_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_light()
	_sea()
	_terrain()
	_foam()
	_blockers = StaticBody3D.new()
	_blockers.collision_layer = 1
	_blockers.collision_mask = 0
	add_child(_blockers)
	_terrain_blockers()
	_stairs()
	_bridges()
	_palisade()
	_village(Vector3(-50, 0, -8), 0.5)
	_village(Vector3(48, 0, -20), PI + 0.6)
	_pastures()
	_vegetation()
	_battle_camp()
	_animals()
	_ships()
	_markers()
	bake_nav()
	_gate()   # after the bake: the navmesh keeps the way through, the collider shuts it until the gate opens

# ================================================================ light

func _light() -> void:
	var web := LookA.is_web()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.3, 0.5, 0.72)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.76, 0.82)
	e.ambient_light_energy = 0.85
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED   # the blue backdrop tinted every rock lilac
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.18
	e.glow_enabled = true
	e.glow_intensity = 0.3
	e.glow_hdr_threshold = 2.2
	e.adjustment_enabled = true
	e.adjustment_saturation = 0.95
	e.adjustment_contrast = 1.08
	e.ssao_enabled = not web
	e.ssao_intensity = 1.4
	e.ssao_radius = 2.2
	e.ssao_power = 1.0
	e.fog_enabled = true   # soft haze over the sea, like the reference
	e.fog_light_color = Color(0.62, 0.72, 0.85)
	e.fog_density = 0.0006
	e.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()   # low, warm late-afternoon sun from the front left
	sun.rotation_degrees = Vector3(-30, -55, 0)
	sun.light_color = Color(1.0, 0.8, 0.56)
	sun.light_energy = 2.6
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 170.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	_env = e
	_sun = sun
	_apply_light()   # day values above are only defaults; DAY/DUSK decide

# ================================================================ mesh helpers (flat shaded, vertex colours)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, want := Vector3.ZERO) -> void:
	var n := (b - a).cross(c - a)
	if want != Vector3.ZERO and n.dot(want) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	n = n.normalized()
	for v in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, want: Vector3) -> void:
	_tri(st, a, b, c, col, want)
	_tri(st, a, c, d, col, want)

func _vary(c: Color, amount: float) -> Color:
	var k := 1.0 + _rng.randf_range(-amount, amount)
	return Color(c.r * k, c.g * k, c.b * k)

func _mesh(st: SurfaceTool, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _flat_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

# ================================================================ land



func _terrain() -> void:
	var scene: Node3D = (load(IslandLayout.TERRAIN) as PackedScene).instantiate()
	scene.transform = IslandLayout.terrain_transform()
	add_child(scene)
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = TERRAIN_SHADER
	_terrain_mat = sm
	sm.set_shader_parameter("albedo_tex", src.albedo_texture if src else null)
	sm.set_shader_parameter("path_mask", ImageTexture.create_from_image(_path_mask()))
	sm.set_shader_parameter("mask_rect", Vector4(IslandLayout.X0, IslandLayout.Z0, IslandLayout.W, IslandLayout.H))
	sm.set_shader_parameter("detail_grass", load("res://assets/textures/ground/grass_albedo.jpg"))
	sm.set_shader_parameter("detail_rock", load("res://assets/textures/ground/rock_albedo.jpg"))
	sm.set_shader_parameter("mud_tex", load("res://assets/textures/ground/mud_albedo.jpg"))
	sm.set_shader_parameter("soil_tex", load("res://assets/textures/ground/soil_albedo.jpg"))
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.noise = FastNoiseLite.new()
	(nt.noise as FastNoiseLite).frequency = 0.02
	sm.set_shader_parameter("noise_tex", nt)
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Paths painted into the ground (soft edges, 2 px per metre).
func _path_mask() -> Image:
	var img := Image.create(IslandLayout.W * 2, IslandLayout.H * 2, false, Image.FORMAT_RGB8)
	var bf := Vector2(IslandLayout.BIG_FIGHT.x, IslandLayout.BIG_FIGHT.z)
	for j in IslandLayout.H * 2:
		for i in IslandLayout.W * 2:
			var x := IslandLayout.X0 + (i + 0.5) / 2.0
			var z := IslandLayout.Z0 + (j + 0.5) / 2.0
			var d := 99.0
			for path in IslandLayout.PATHS:
				d = minf(d, IslandLayout._dist_polyline(Vector2(x, z), path))
			var v := 1.0 - smoothstep(1.1, 1.9, d)
			var r := Vector2(x, z).distance_to(bf) + _noise.get_noise_2d(x * 0.2, z * 0.2) * 3.5
			var ar := 1.0 - smoothstep(11.0, 14.0, r)
			img.set_pixel(i, j, Color(v * (1.0 - ar), ar, 0))
	return img

## Crisp white foam along the real shoreline (marching squares on the height grid at sea level).
func _foam() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lvl := 0.15
	for j in IslandLayout.H:
		for i in IslandLayout.W:
			var x := IslandLayout.X0 + i
			var z := IslandLayout.Z0 + j
			var c := [layout.height(x, z), layout.height(x + 1, z), layout.height(x + 1, z + 1), layout.height(x, z + 1)]
			var pts: Array[Vector2] = []
			var corners := [Vector2(x, z), Vector2(x + 1, z), Vector2(x + 1, z + 1), Vector2(x, z + 1)]
			for e in 4:
				var h0: float = c[e]
				var h1: float = c[(e + 1) % 4]
				if (h0 - lvl) * (h1 - lvl) < 0.0:
					var t := (lvl - h0) / (h1 - h0)
					pts.append((corners[e] as Vector2).lerp(corners[(e + 1) % 4], t))
			if pts.size() < 2:
				continue
			var a := pts[0]
			var b := pts[1]
			var g := Vector2(layout.height(x + 1.5, z + 0.5) - layout.height(x - 0.5, z + 0.5), layout.height(x + 0.5, z + 1.5) - layout.height(x + 0.5, z - 0.5))
			var out := -g.normalized()   # toward the sea (downhill)
			var w := 0.7 + _noise.get_noise_2d(x * 0.4, z * 0.4) * 0.35
			_quad(st, Vector3(a.x, 0.13, a.y) - Vector3(out.x, 0, out.y) * 0.3, Vector3(b.x, 0.13, b.y) - Vector3(out.x, 0, out.y) * 0.3,
				Vector3(b.x + out.x * w, 0.13, b.y + out.y * w), Vector3(a.x + out.x * w, 0.13, a.y + out.y * w), C_FOAM, Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _flat_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)















func _sea() -> void:
	var pts := PackedVector2Array()
	var step := 6.0
	var y := -230.0
	while y <= 230.0:
		var x := -280.0
		while x <= 280.0:
			var j := step * 0.42 if absf(x) < 270.0 and absf(y) < 225.0 else 0.0
			pts.append(Vector2(x + _rng.randf_range(-j, j), y + _rng.randf_range(-j, j)))
			x += step if absf(x) < 110 and absf(y) < 90 else step * 2.5
		y += step if absf(y) < 90 else step * 2.5
	var tris := Geometry2D.triangulate_delaunay(pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tris.size(), 3):
		var a := pts[tris[i]]
		var b := pts[tris[i + 1]]
		var c := pts[tris[i + 2]]
		var col := _vary(C_SEA_DEEP, 0.08)
		col = col.lerp(C_SEA, clampf(_noise.get_noise_2d(a.x * 0.03, a.y * 0.03) + 0.1, 0.0, 0.35))
		# depth from the sea floor under it: turquoise over the shelf round the island, darker out at sea
		var m := (a + b + c) / 3.0
		var floor_h := layout.height(m.x, m.y)
		var shelf := clampf(inverse_lerp(-11.0, -1.0, floor_h), 0.0, 1.0)
		col = col.lerp(_vary(C_SEA_SHALLOW, 0.05), shelf * 0.85)
		_tri(st, Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(c.x, 0, c.y), col, Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = WATER_SHADER
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ================================================================ blockers + navigation

func _terrain_blockers() -> void:
	var floor_cs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(IslandLayout.W, 1, IslandLayout.H)
	floor_cs.shape = fb
	floor_cs.position = Vector3(IslandLayout.X0 + IslandLayout.W / 2.0, -0.5, IslandLayout.Z0 + IslandLayout.H / 2.0)
	_blockers.add_child(floor_cs)
	for j in IslandLayout.H:
		var start := -1
		for i in IslandLayout.W + 1:
			var cz := IslandLayout.Z0 + j + 0.5
			var blocked := i < IslandLayout.W and not layout.walkable(IslandLayout.X0 + i + 0.5, cz)
			if blocked and start < 0:
				start = i
			elif not blocked and start >= 0:
				_block_box(Vector3(IslandLayout.X0 + (start + i) / 2.0, 1.5, cz), Vector3(i - start, 3, 1))
				start = -1

func _block_box(pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	_blockers.add_child(cs)

func _block_round(pos: Vector3, r: float) -> void:
	if not layout.walkable(pos.x, pos.z) or layout.path_distance(pos.x, pos.z) < 1.8 + r:
		return   # nothing may ever close a path, staircase or bridge
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = 3.0
	cs.shape = c
	cs.position = Vector3(pos.x, 1.5, pos.z)
	_blockers.add_child(cs)

func bake_nav() -> void:
	nav_region = NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 1.5
	nm.agent_max_climb = 0.25
	nav_region.navigation_mesh = nm
	add_child(nav_region)
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	NavigationServer3D.region_set_navigation_mesh(nav_region.get_rid(), nm)

# ================================================================ wood: stairs, bridges, docks

func _beam(st: SurfaceTool, a: Vector3, b: Vector3, w: float, h: float, col: Color) -> void:
	var d := (b - a)
	var f := d.normalized()
	var side := f.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(f).normalized()
	var sx := side * w / 2.0
	var sy := up * h / 2.0
	var c := [a - sx - sy, a + sx - sy, a + sx + sy, a - sx + sy, b - sx - sy, b + sx - sy, b + sx + sy, b - sx + sy]
	var cen := (a + b) / 2.0
	for q in [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]:
		var p0: Vector3 = c[q[0]]
		var p1: Vector3 = c[q[1]]
		var p2: Vector3 = c[q[2]]
		var p3: Vector3 = c[q[3]]
		var face := (p0 + p1 + p2 + p3) / 4.0
		_quad(st, p0, p1, p2, p3, _vary(col, 0.06), face - cen)

## Chunky comic staircases down the cliffs: solid block steps, two heavy stringers,
## thick posts down to the ground and a handrail. Heights come from layout.run_height,
## the same profile the figures walk on.
func _stairs() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in IslandLayout.RAMPS.size():
		var q: Array = IslandLayout.RAMPS[r]
		_stair(st, r, q[0], q[1], q[2])
	_mesh(st, true)

func _stair(st: SurfaceTool, r: int, a: Vector3, b: Vector3, w: float) -> void:
	var dir := Vector3(b.x - a.x, 0, b.z - a.z)
	var len := dir.length()
	dir /= len
	var side := dir.cross(Vector3.UP).normalized()
	var at := func(t: float) -> Vector3: return Vector3(lerpf(a.x, b.x, t), layout.run_height(r, t), lerpf(a.z, b.z, t))
	# the sloped part only: the flat end lies on the plateau
	var t0 := 0.0
	var t1 := 1.0
	var h0 := layout.run_height(r, 0.0)
	var h1 := layout.run_height(r, 1.0)
	for k in 201:
		if absf(layout.run_height(r, k / 200.0) - h0) > 0.02:
			t0 = maxf(0.0, (k - 1) / 200.0)
			break
	for k in 201:
		if absf(layout.run_height(r, 1.0 - k / 200.0) - h1) > 0.02:
			t1 = minf(1.0, 1.0 - (k - 1) / 200.0)
			break
	var rise := absf(h1 - h0)
	var n := maxi(3, int(ceil(rise / 0.42)))
	var wood := _vary(C_WOOD, 0.06)
	# block steps: each one solid down to the step below, so no gaps show the cliff through
	for i in n:
		var ta := lerpf(t0, t1, float(i) / n)
		var tb := lerpf(t0, t1, float(i + 1) / n)
		var top := lerpf(h0, h1, (i + 0.5) / n) + 0.12
		var ca: Vector3 = at.call(ta)
		var cb: Vector3 = at.call(tb)
		var y := top - (rise / n + 0.18) / 2.0
		var pa := Vector3(ca.x, y, ca.z) - dir * 0.04
		var pb := Vector3(cb.x, y, cb.z) + dir * 0.04
		_beam(st, pa, pb, w - 0.5, rise / n + 0.18, _vary(C_WOOD, 0.1))
		_beam(st, Vector3(ca.x, top, ca.z) + dir * 0.03, Vector3(cb.x, top, cb.z) - dir * 0.2, w - 0.38, 0.1, wood.lightened(0.08))   # tread nose
	var s0: Vector3 = at.call(t0)
	var s1: Vector3 = at.call(t1)
	for sgn in [-1.0, 1.0]:
		var off: Vector3 = side * (w / 2.0 - 0.18) * sgn
		_beam(st, s0 + off + Vector3(0, -0.15, 0) - dir * 0.3, s1 + off + Vector3(0, -0.15, 0) + dir * 0.3, 0.34, 0.75, C_WOOD_DK)   # stringer
		var m := maxi(2, int(Vector2(s1.x - s0.x, s1.z - s0.z).length() / 2.6))
		var prev := Vector3.ZERO
		for k in m + 1:
			var t := lerpf(t0, t1, float(k) / m)
			var c: Vector3 = at.call(t)
			var p: Vector3 = c + off
			var top := Vector3(p.x, c.y + 1.15, p.z)
			var ground := minf(layout.height(p.x + side.x * sgn * 0.6, p.z + side.z * sgn * 0.6), c.y) - 0.3
			_beam(st, Vector3(p.x, ground, p.z), top + Vector3(0, 0.1, 0), 0.3, 0.3, C_WOOD_DK)
			if k > 0:
				_beam(st, prev, top, 0.2, 0.2, C_WOOD)   # handrail
			prev = top

## Bridges and the pier: plank deck on two heavy beams, piles down to the ground or sea floor,
## X-bracing under the gate bridge, posts and rails (the pier only gets mooring posts).
func _bridges() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in IslandLayout.BRIDGES.size():
		var q: Array = IslandLayout.BRIDGES[i]
		_bridge(st, IslandLayout.RAMPS.size() + i, q[0], q[1], q[2], q.size() <= 3)
	_mesh(st, true)

func _bridge(st: SurfaceTool, r: int, a: Vector3, b: Vector3, w: float, railed: bool) -> void:
	var dir := Vector3(b.x - a.x, 0, b.z - a.z)
	var len := dir.length()
	dir /= len
	var side := dir.cross(Vector3.UP).normalized()
	var at := func(t: float) -> Vector3: return Vector3(lerpf(a.x, b.x, t), layout.run_height(r, t) + 0.2, lerpf(a.z, b.z, t))
	var n := int(len / 0.42)
	for k in n + 1:   # planks, slightly uneven like hand-cut boards
		var c: Vector3 = at.call(float(k) / n)
		var j := _rng.randf_range(-0.12, 0.12)
		_beam(st, c + Vector3(0, -0.07, 0) - side * (w / 2.0 + j), c + Vector3(0, -0.07, 0) + side * (w / 2.0 - j), 0.38, 0.14, _vary(C_WOOD, 0.12))
	var seg := maxi(4, int(len / 1.5))
	for sgn in [-1.0, 1.0]:   # the two main beams follow the arch in short pieces
		var off: Vector3 = side * (w / 2.0 - 0.25) * sgn
		for k in seg:
			var p0: Vector3 = at.call(float(k) / seg) + off
			var p1: Vector3 = at.call(float(k + 1) / seg) + off
			_beam(st, p0 - Vector3(0, 0.36, 0), p1 - Vector3(0, 0.36, 0), 0.32, 0.46, C_WOOD_DK)
	var m := maxi(2, int(len / 3.0))
	var prev := {}
	for k in m + 1:
		var t := float(k) / m
		var c: Vector3 = at.call(t)
		var feet := []
		for sgn in [-1.0, 1.0]:
			var p: Vector3 = c + side * (w / 2.0 - 0.25) * sgn
			var ground := maxf(-2.6, layout.height(p.x, p.z) - 0.3)
			var deep := ground < c.y - 1.2
			if deep or k == 0 or k == m:
				_beam(st, Vector3(p.x, ground, p.z), Vector3(p.x, c.y - 0.3, p.z), 0.36, 0.36, C_WOOD_DK)
			feet.append(Vector3(p.x, ground, p.z) if deep else Vector3.INF)
			var top := Vector3(p.x, c.y + (1.05 if railed else 0.55), p.z)
			if railed or k % 2 == 0:
				_beam(st, Vector3(p.x, c.y - 0.2, p.z), top + Vector3(0, 0.08, 0), 0.24, 0.24, C_WOOD_DK)
			if railed and prev.has(sgn):
				_beam(st, prev[sgn], top, 0.18, 0.18, C_WOOD)
			prev[sgn] = top
		if railed and feet[0] != Vector3.INF and feet[1] != Vector3.INF:   # X-brace between the two piles
			var l: Vector3 = feet[0]
			var rr: Vector3 = feet[1]
			var hi := c.y - 0.45
			var lo := maxf(l.y, rr.y) + 0.3
			if hi - lo > 1.0:
				_beam(st, Vector3(l.x, lo, l.z), Vector3(rr.x, hi, rr.z), 0.16, 0.2, C_WOOD)
				_beam(st, Vector3(rr.x, lo, rr.z), Vector3(l.x, hi, l.z), 0.16, 0.2, C_WOOD)



# ================================================================ palisade, villages, pastures

## The palisade gate: two leaves of sharpened stakes between heavy posts under a lintel.
var gate_open := false
var _gate_body: StaticBody3D
var _gate_leaves: Array[Node3D] = []

func _gate() -> void:
	var a: Vector3 = IslandLayout.GATE[0]
	var b: Vector3 = IslandLayout.GATE[1]
	var ya := layout.height(a.x, a.z)
	var yb := layout.height(b.x, b.z)
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [Vector3(a.x, ya, a.z), Vector3(b.x, yb, b.z)]:
		_beam(frame, q - Vector3(0, 0.5, 0), q + Vector3(0, 4.1, 0), 0.62, 0.62, C_WOOD_DK)
	var top := maxf(ya, yb) + 3.7
	_beam(frame, Vector3(a.x, top, a.z - 0.6), Vector3(b.x, top, b.z + 0.6), 0.5, 0.55, C_WOOD_DK)
	_mesh(frame, true).material_override = _see_mat()
	for k in 2:
		var hinge: Vector3 = [a, b][k]
		var pivot := Node3D.new()
		pivot.position = Vector3(hinge.x, [ya, yb][k], hinge.z)
		add_child(pivot)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var dir := 1.0 if k == 0 else -1.0   # leaf runs from its hinge toward the middle
		var half := (b.z - a.z) / 2.0
		var n := int(half / 0.45)
		for i in n:
			var z := dir * (0.35 + i * (half - 0.4) / n)
			var h := 2.9 + _rng.randf_range(-0.2, 0.25)
			_beam(st, Vector3(0, -0.1, z), Vector3(0, h, z), 0.4, 0.42, _vary(C_WOOD, 0.1))
			_tri(st, Vector3(-0.21, h, z), Vector3(0.21, h, z), Vector3(0, h + 0.45, z), C_WOOD_DK, Vector3(0, 0.3, 1))
		for y in [0.7, 2.1]:   # cross boards on the outside
			_beam(st, Vector3(0.28, y, dir * 0.2), Vector3(0.28, y, dir * (half - 0.05)), 0.3, 0.16, C_WOOD_DK)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _flat_mat
		pivot.add_child(mi)
		_gate_leaves.append(pivot)
	_gate_body = StaticBody3D.new()
	_gate_body.collision_layer = 1
	_gate_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.8, 4.0, b.z - a.z)
	cs.shape = bs
	_gate_body.add_child(cs)
	_gate_body.position = Vector3(a.x, maxf(ya, yb) + 1.5, (a.z + b.z) / 2.0)
	add_child(_gate_body)

## Only the leaves (wave 2 bursts in); the way stays shut until open_gate().
func swing_gate(open: bool) -> void:
	if open and not _gate_leaves.is_empty() and _gate_leaves[0].is_inside_tree():
		Sfx.play("gate", _gate_leaves[0].global_position, self)
	for k in _gate_leaves.size():   # both leaves swing outward, to the east
		var tw := create_tween()
		var to := (1.35 if k == 0 else -1.35) if open else 0.0
		tw.tween_property(_gate_leaves[k], "rotation:y", to, 0.9 if open else 0.01).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func open_gate() -> void:
	if gate_open:
		return
	gate_open = true
	swing_gate(true)
	_gate_body.queue_free()

func _palisade() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for line in [[Vector2(9, -14), Vector2(13, -7), Vector2(14.5, 1.5)], [Vector2(14.5, 10.5), Vector2(13, 17), Vector2(9, 22)]]:
		for e in line.size() - 1:
			var a: Vector2 = line[e]
			var b: Vector2 = line[e + 1]
			var n := int(a.distance_to(b) / 0.55)
			for k in n:
				var p := a.lerp(b, (k + 0.5) / n)
				var h := 2.4 + _rng.randf_range(-0.25, 0.3)
				var y := layout.height(p.x, p.y)
				_beam(st, Vector3(p.x, y - 0.4, p.y), Vector3(p.x, y + h, p.y), 0.42, 0.42, _vary(C_WOOD, 0.12))
				_tri(st, Vector3(p.x - 0.21, y + h, p.y), Vector3(p.x + 0.21, y + h, p.y), Vector3(p.x, y + h + 0.5, p.y), C_WOOD_DK, Vector3(0, 0.3, 1))
				_tri(st, Vector3(p.x, y + h, p.y - 0.21), Vector3(p.x, y + h, p.y + 0.21), Vector3(p.x, y + h + 0.5, p.y), C_WOOD_DK, Vector3(1, 0.3, 0))
				_block_round(Vector3(p.x, 0, p.y), 0.3)
	_mesh(st, true).material_override = _see_mat()
	for bp in [Vector3(-8, 0, -10), Vector3(8, 0, -10), Vector3(11, 0, 1), Vector3(-12, 0, 12)]:
		add_child(LookA.banner(Vector3(bp.x, layout.level_at(bp.x, bp.z), bp.z)))

func _house(st: SurfaceTool, pos: Vector3, yaw: float, size: Vector3) -> void:
	var y := layout.level_at(pos.x, pos.z)
	var basis := Basis(Vector3.UP, yaw)
	var o := Vector3(pos.x, y, pos.z)
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	var wall := size.y
	var ridge := wall + size.z * 0.75
	var P := func(x: float, yy: float, z: float) -> Vector3: return o + basis * Vector3(x, yy, z)
	# walls
	var corners := [P.call(-hx, 0, -hz), P.call(hx, 0, -hz), P.call(hx, 0, hz), P.call(-hx, 0, hz)]
	for k in 4:
		var a: Vector3 = corners[k]
		var b: Vector3 = corners[(k + 1) % 4]
		var out := ((a + b) / 2.0 - o)
		out.y = 0
		_quad(st, a, b, b + Vector3(0, wall, 0), a + Vector3(0, wall, 0), _vary(C_WOOD, 0.08), out)
	# gable triangles
	for s in [-1.0, 1.0]:
		_tri(st, P.call(hx * s, wall, -hz), P.call(hx * s, wall, hz), P.call(hx * s, ridge, 0), C_WOOD.darkened(0.1), basis * Vector3(s, 0, 0))
	# roof: two thick thatch slabs (the reference shows their edges), overhanging walls and eaves
	for s in [-1.0, 1.0]:
		var r0: Vector3 = P.call(0, ridge, 0.0)
		var r1: Vector3 = P.call(0, wall - 0.55, (hz + 0.9) * s)
		var axis := (basis * Vector3.RIGHT)
		var mid := (r0 + r1) / 2.0
		var down := (r1 - r0)
		var thick := down.cross(axis).normalized() * (0.22 if s > 0 else -0.22)
		var hl := axis * (hx + 0.7)
		var c0 := r0 - hl + thick
		var c1 := r0 + hl + thick
		var c2 := r1 + hl + thick
		var c3 := r1 - hl + thick
		var col := _vary(C_THATCH, 0.05)
		_quad(st, c0, c1, c2, c3, col, thick)
		_quad(st, c3, c2, c2 - thick * 2.0, c3 - thick * 2.0, col.darkened(0.25), down)
		_quad(st, c0 - thick * 2.0, c1 - thick * 2.0, c2 - thick * 2.0, c3 - thick * 2.0, col.darkened(0.4), -thick)
		for e in [-1.0, 1.0]:
			var q0: Vector3 = r0 + hl * e + thick
			var q1: Vector3 = r1 + hl * e + thick
			_quad(st, q0, q1, q1 - thick * 2.0, q0 - thick * 2.0, col.darkened(0.2), axis * e)

	# crossed gable boards
	for s in [-1.0, 1.0]:
		for k in [-1.0, 1.0]:
			_beam(st, P.call((hx + 0.6) * s, ridge + 0.1, 0), P.call((hx + 0.6) * s, ridge + 1.3, 0.9 * k), 0.16, 0.16, C_WOOD_DK)
	_quad(st, P.call(-0.6, 0, hz + 0.02), P.call(0.6, 0, hz + 0.02), P.call(0.6, 1.9, hz + 0.02), P.call(-0.6, 1.9, hz + 0.02), Color(0.1, 0.06, 0.04), basis * Vector3(0, 0, 1))
	var ext := Vector3(absf(cos(yaw)) * size.x + absf(sin(yaw)) * size.z, 3, absf(sin(yaw)) * size.x + absf(cos(yaw)) * size.z)
	if layout.path_distance(pos.x, pos.z) > maxf(ext.x, ext.z) / 2.0 + 1.0:
		_block_box(Vector3(pos.x, 1.5, pos.z), ext * 0.9)

func _village(c: Vector3, face: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spots := [[Vector3(-7, 0, -5), 0.15, Vector3(8.5, 2.3, 4.8)], [Vector3(5, 0, -7), -0.3, Vector3(7.5, 2.2, 4.4)], [Vector3(-8, 0, 5), 1.35, Vector3(6.5, 2.1, 4.0)], [Vector3(7, 0, 4), 1.7, Vector3(5.5, 2.0, 3.6)]]
	for s in spots:   # one mesh per house: each can dissolve on its own when it hides the troop
		var off: Vector3 = (s[0] as Vector3).rotated(Vector3.UP, face)
		var hs := SurfaceTool.new()
		hs.begin(Mesh.PRIMITIVE_TRIANGLES)
		_house(hs, c + off, s[1] + face, s[2])
		var mi := _mesh(hs, true)
		var m := ShaderMaterial.new()
		m.shader = _see_mat().shader
		m.set_shader_parameter("fade_all", 0.0)
		mi.material_override = m
		var size: Vector3 = s[2]
		mi.set_meta("centre", c + off)
		mi.set_meta("radius", maxf(size.x, size.z) * 0.6 + 1.0)
		houses.append(mi)
		_house_mats.append(m)
	for s in [0, 1]:   # chimney smoke from two houses, like the reference
		var off: Vector3 = (spots[s][0] as Vector3).rotated(Vector3.UP, face)
		var sm := LookA.smoke_column()
		sm.position = c + off + Vector3(0, layout.level_at(c.x + off.x, c.z + off.z) + 4.5, 0)
		add_child(sm)
	_fire(c + Vector3(1.0, 0, 0.5).rotated(Vector3.UP, face), false)
	for it in [["barrels.glb", BATTLE, Vector3(3, 0, -3)], ["crates.glb", BATTLE, Vector3(-3, 0, -1.5)], ["cart.glb", PACK, Vector3(3.5, 0, 3.5)], ["well_a.glb", PACK, Vector3(-3, 0, 2.5)]]:
		var p: Vector3 = c + (it[2] as Vector3).rotated(Vector3.UP, face)
		_put(it[1] + it[0], p, _rng.randf() * TAU, 1.1)
		_block_round(p, 0.7)

## Pasture fence: posts and two rails, solid (collider) everywhere except gates where a path
## crosses it – there a 3 m opening between two taller gate posts.
func _fence_loop(st: SurfaceTool, pts: Array) -> void:
	for k in pts.size():
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[(k + 1) % pts.size()]
		var len := a.distance_to(b)
		var steps := maxi(2, int(len / 0.5))
		var open: Array[bool] = []
		for i in steps + 1:
			var p := a.lerp(b, float(i) / steps)
			open.append(layout.path_distance(p.x, p.z) < 1.6)
		# runs of closed pieces become fence, each run with its own collider
		var i := 0
		while i < steps:
			var run_open := open[i] or open[i + 1]
			var j := i
			while j < steps and (open[j] or open[j + 1]) == run_open:
				j += 1
			var p0 := a.lerp(b, float(i) / steps)
			var p1 := a.lerp(b, float(j) / steps)
			if run_open:
				for gp in [p0, p1]:   # gate posts
					var gy := layout.level_at(gp.x, gp.z)
					_beam(st, Vector3(gp.x, gy - 0.2, gp.z), Vector3(gp.x, gy + 1.6, gp.z), 0.3, 0.3, C_WOOD_DK)
			else:
				_fence_run(st, p0, p1)
			i = j

func _fence_run(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 0.05:
		return
	var n := maxi(1, int(round(len / 2.2)))
	var prev := Vector3.ZERO
	for s in n + 1:
		var p := a.lerp(b, float(s) / n)
		var y := layout.level_at(p.x, p.z)
		_beam(st, Vector3(p.x, y - 0.2, p.z), Vector3(p.x, y + 1.1, p.z), 0.2, 0.2, C_WOOD_DK)
		var top := Vector3(p.x, y + 0.95, p.z)
		if s > 0:
			_beam(st, prev, top, 0.12, 0.12, C_WOOD)
			_beam(st, prev - Vector3(0, 0.45, 0), top - Vector3(0, 0.45, 0), 0.12, 0.12, C_WOOD)
			# collider for this piece: thin and tall enough that nobody steps over it
			var mid := (prev + top) / 2.0
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(0.35, 3.0, Vector2(top.x - prev.x, top.z - prev.z).length() + 0.2)
			cs.shape = bs
			cs.position = Vector3(mid.x, mid.y, mid.z)
			cs.rotation.y = atan2(top.x - prev.x, top.z - prev.z)
			_blockers.add_child(cs)
		prev = top

func _pastures() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_fence_loop(st, [Vector3(-16, 0, -62), Vector3(2, 0, -64), Vector3(8, 0, -54), Vector3(-4, 0, -46), Vector3(-16, 0, -50)])
	_fence_loop(st, [Vector3(30, 0, 26), Vector3(44, 0, 22), Vector3(48, 0, 32), Vector3(36, 0, 40)])
	_mesh(st, true)

# ================================================================ vegetation + rocks

func _pine(st: SurfaceTool, p: Vector3, s: float) -> void:
	var col := _vary(C_PINE, 0.12)
	_beam(st, p + Vector3(0, -0.2, 0), p + Vector3(0, 1.1 * s, 0), 0.32 * s, 0.32 * s, C_TRUNK)
	var y := 0.8 * s
	for k in 3:
		var r := (1.25 - k * 0.3) * s
		var hh := 1.5 * s
		var seg := 7
		var rot := _rng.randf() * TAU
		for i in seg:
			var a0 := rot + TAU * i / seg
			var a1 := rot + TAU * (i + 1) / seg
			var b0 := p + Vector3(cos(a0) * r, y, sin(a0) * r)
			var b1 := p + Vector3(cos(a1) * r, y, sin(a1) * r)
			var tip := p + Vector3(0, y + hh, 0)
			var c := col.lightened(0.08) if i < seg / 2 else col   # sun side a bit lighter
			_tri(st, b0, b1, tip, c, (b0 + b1) / 2.0 - p + Vector3(0, r * 0.6, 0))
			_tri(st, b0, b1, p + Vector3(0, y, 0), col.darkened(0.3), Vector3.DOWN)
		y += hh * 0.55

func _blob(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, detail := 1) -> void:
	var ico := _ico(detail)
	var verts: Array = ico[0]
	var faces: Array = ico[1]
	var vv: Array[Vector3] = []
	for v in verts:
		var q: Vector3 = v * (1.0 + _rng.randf_range(-0.12, 0.12))
		vv.append(c + Vector3(q.x * r.x, q.y * r.y, q.z * r.z))
	for f in faces:
		var a: Vector3 = vv[f[0]]
		var b: Vector3 = vv[f[1]]
		var d: Vector3 = vv[f[2]]
		var m := (a + b + d) / 3.0
		var shade := 1.0 + (m.y - c.y) / maxf(r.y, 0.01) * 0.12
		_tri(st, a, b, d, _vary(Color(col.r * shade, col.g * shade, col.b * shade), 0.05), m - c)

const C_MOSS := Color(0.4, 0.49, 0.22)
## A boulder that reads as stone: a flat base that sits on the ground, one cleft face where it once
## split, squat and turned at random, and moss on the faces that look up (land stones).
## `base` is the ground point under its middle, `r` its rough radius.
func _stone(st: SurfaceTool, base: Vector3, r: float, col: Color, moss: bool) -> void:
	var ico := _ico(0)
	var faces: Array = ico[1]
	var sx := r * _rng.randf_range(0.95, 1.3)
	var sy := r * _rng.randf_range(0.6, 0.95)
	var sz := r * _rng.randf_range(0.85, 1.15)
	var yaw := _rng.randf() * TAU
	var cut := Vector3(1.0, _rng.randf_range(0.1, 0.6), 0.0)
	cut = cut.rotated(Vector3.UP, _rng.randf() * TAU).normalized()
	var cut_at := _rng.randf_range(0.45, 0.65)
	const FLOOR := -0.38
	var vv: Array[Vector3] = []
	for v0 in ico[0]:
		var v: Vector3 = v0 * (1.0 + _rng.randf_range(-0.15, 0.15))
		var d := v.dot(cut)
		if d > cut_at:
			v -= cut * (d - cut_at)          # the cleft
		v.y = maxf(v.y, FLOOR)               # the base
		v = Vector3(v.x * sx, (v.y - FLOOR) * sy, v.z * sz).rotated(Vector3.UP, yaw)
		vv.append(base + v - Vector3(0, 0.08 * r, 0))   # bedded in a little
	var tone := _vary(col, 0.07)
	tone = tone.lerp(Color(tone.r * 1.04, tone.g, tone.b * 0.94), _rng.randf())   # warmer or cooler stone
	var top := sy * (1.0 - FLOOR)
	for f in faces:
		var a: Vector3 = vv[f[0]]
		var b: Vector3 = vv[f[1]]
		var d3: Vector3 = vv[f[2]]
		var n := (b - a).cross(d3 - a)
		if n.length() < 1e-6:
			continue
		var m := (a + b + d3) / 3.0
		var out := m - (base + Vector3(0, top * 0.4, 0))
		if n.dot(out) < 0.0:
			n = -n
		n = n.normalized()
		var shade := 0.9 + 0.18 * clampf((m.y - base.y) / maxf(top, 0.01), 0.0, 1.0)
		var c := Color(tone.r * shade, tone.g * shade, tone.b * shade)
		if moss and n.y > 0.55:
			c = c.lerp(_vary(C_MOSS, 0.08), clampf((n.y - 0.55) / 0.4, 0.0, 1.0) * _rng.randf_range(0.55, 0.9))
		_tri(st, a, b, d3, _vary(c, 0.03), out)

var _ico_cache := {}

func _ico(detail: int) -> Array:
	if _ico_cache.has(detail):
		return _ico_cache[detail]
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i in verts.size():
		verts[i] = (verts[i] as Vector3).normalized()
	var faces: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for d in detail:
		var nf: Array = []
		var mid := {}
		for f in faces:
			var m: Array[int] = []
			for e in [[f[0], f[1]], [f[1], f[2]], [f[2], f[0]]]:
				var key := "%d_%d" % [mini(e[0], e[1]), maxi(e[0], e[1])]
				if not mid.has(key):
					verts.append(((verts[e[0]] + verts[e[1]]) / 2.0).normalized())
					mid[key] = verts.size() - 1
				m.append(mid[key])
			nf.append([f[0], m[0], m[2]])
			nf.append([f[1], m[1], m[0]])
			nf.append([f[2], m[2], m[1]])
			nf.append([m[0], m[1], m[2]])
		faces = nf
	_ico_cache[detail] = [verts, faces]
	return _ico_cache[detail]

func _round_tree(st: SurfaceTool, p: Vector3, s: float) -> void:
	_beam(st, p + Vector3(0, -0.2, 0), p + Vector3(0, 1.7 * s, 0), 0.3 * s, 0.3 * s, C_TRUNK)
	var col := _vary(C_LEAF, 0.12)
	for k in 4:   # a cluster of balls, like the reference's deciduous trees
		var a := TAU * k / 4.0 + _rng.randf()
		var off := Vector3(cos(a) * 0.55, _rng.randf_range(-0.2, 0.35), sin(a) * 0.55) * s
		_blob(st, p + Vector3(0, 2.4 * s, 0) + off, Vector3.ONE * _rng.randf_range(0.7, 0.95) * s, col.lightened(_rng.randf_range(0.0, 0.1)), 0)
	_blob(st, p + Vector3(0, 3.0 * s, 0), Vector3.ONE * 0.8 * s, col.lightened(0.08), 0)

## A tall tree just south of a path (the camera looks north from there) would hide the troop.
func blocks_view(q: Vector2) -> bool:
	for back in [2.0, 4.0, 6.0, 8.0]:
		if layout.path_distance(q.x, q.y - back) < 2.6:
			return true
	return false

func _vegetation() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clumps := [[Vector2(-58, -14), 6.0, 14], [Vector2(-40, -26), 5.0, 9], [Vector2(-56, 6), 5.0, 10], [Vector2(-46, 32), 7.0, 18],
		[Vector2(-26, 42), 6.0, 12], [Vector2(-12, 42), 5.0, 8], [Vector2(-26, -58), 5.0, 8], [Vector2(12, -66), 4.0, 6],
		[Vector2(54, -26), 6.0, 12], [Vector2(56, 6), 5.0, 10], [Vector2(50, 40), 5.0, 8], [Vector2(18, 44), 5.0, 8],
		[Vector2(-20, -18), 4.0, 6], [Vector2(18, -18), 3.5, 5]]
	for cl in clumps:
		for k in int(cl[2]):
			var a := _rng.randf() * TAU
			var d := sqrt(_rng.randf()) * float(cl[1])
			var q: Vector2 = cl[0] + Vector2(cos(a), sin(a)) * d
			_tree(st, q)
	# solitary trees and bushes along the paths
	var tries := 0
	var placed := 0
	while placed < 360 and tries < 9000:
		tries += 1
		var x := _rng.randf_range(IslandLayout.X0 + 4, IslandLayout.X0 + IslandLayout.W - 4)
		var z := _rng.randf_range(IslandLayout.Z0 + 4, IslandLayout.Z0 + IslandLayout.H - 4)
		var dp := layout.path_distance(x, z)
		if not layout.walkable(x, z) or dp < 2.4 or dp > 9.0:
			continue
		if Vector2(x, z).distance_to(Vector2(IslandLayout.BIG_FIGHT.x, IslandLayout.BIG_FIGHT.z)) < 11.0:
			continue
		var y := layout.level_at(x, z)
		var roll := _rng.randf()
		if roll < 0.22:
			_tree(st, Vector2(x, z))
		elif roll < 0.55:
			for b in 3:   # bush: a few balls
				_blob(st, Vector3(x + _rng.randf_range(-0.6, 0.6), y + 0.35, z + _rng.randf_range(-0.6, 0.6)), Vector3(0.6, 0.5, 0.6) * _rng.randf_range(0.8, 1.3), _vary(C_LEAF.darkened(0.08), 0.1), 0)
		elif roll < 0.85:
			_fern(st, Vector3(x, y, z), _rng.randf_range(0.7, 1.2), _vary(Color(0.36, 0.56, 0.24), 0.1))
		else:
			_fern(st, Vector3(x, y, z), _rng.randf_range(0.5, 0.8), _vary(Color(0.78, 0.36, 0.16), 0.1))
		placed += 1
	_rims(st)
	var veg := _mesh(st, true)
	veg.material_override = _see_mat()
	_rocks()

## Spiky leaf plant (agave/fern), green or rust-red like the reference's accents.
func _fern(st: SurfaceTool, p: Vector3, s: float, col: Color) -> void:
	var n := 7
	for i in n:
		var a := TAU * i / n + _rng.randf_range(-0.2, 0.2)
		var len := _rng.randf_range(0.8, 1.2) * s
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * 0.16 * s
		var tip := p + dir * len + Vector3(0, 0.7 * s, 0)
		var base := p + Vector3(0, 0.05, 0)
		_tri(st, base - side, base + side, tip, col.lightened(0.05 * (i % 2)), Vector3.UP + dir)
		_tri(st, base + side, base - side, tip, col.darkened(0.1), Vector3.UP - dir)

## Trees and bushes along the cliff rims (cells next to a drop), like the reference frames its terraces.
func _rims(st: SurfaceTool) -> void:
	var placed := 0
	var tries := 0
	while placed < 90 and tries < 6000:
		tries += 1
		var x := _rng.randf_range(IslandLayout.X0 + 4, IslandLayout.X0 + IslandLayout.W - 4)
		var z := _rng.randf_range(IslandLayout.Z0 + 4, IslandLayout.Z0 + IslandLayout.H - 4)
		var h := layout.height(x, z)
		if h < 0.8 or not layout.walkable(x, z):
			continue
		var drop := 0.0
		for a in 8:
			var q := Vector2(x, z) + Vector2.from_angle(TAU * a / 8.0) * 2.5
			drop = maxf(drop, h - layout.height(q.x, q.y))
		if drop < 2.5:
			continue
		if _rng.randf() < 0.6:
			_tree(st, Vector2(x, z))
		elif layout.path_distance(x, z) > 2.5:
			for bb in 3:
				_blob(st, Vector3(x + _rng.randf_range(-0.6, 0.6), h + 0.35, z + _rng.randf_range(-0.6, 0.6)), Vector3(0.6, 0.5, 0.6) * _rng.randf_range(0.8, 1.3), _vary(C_LEAF.darkened(0.08), 0.1), 0)
		placed += 1

func _tree(st: SurfaceTool, q: Vector2) -> void:
	if not layout.walkable(q.x, q.y) or layout.path_distance(q.x, q.y) < 2.6:
		return
	if blocks_view(q):
		return
	var y := layout.level_at(q.x, q.y)
	var p := Vector3(q.x, y, q.y)
	if _rng.randf() < 0.62:
		_pine(st, p, _rng.randf_range(1.2, 1.75))
	else:
		_round_tree(st, p, _rng.randf_range(1.1, 1.5))
	_block_round(p, 0.45)

## Boulder heaps where the ground meets a steep rise (cliff feet), a few on the battle plateau,
## boulders in the surf, and the Meshy cliff tile as two sea stacks.
func _rocks() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var placed := 0
	var tries := 0
	while placed < 24 and tries < 5000:
		tries += 1
		var x := _rng.randf_range(IslandLayout.X0 + 4, IslandLayout.X0 + IslandLayout.W - 4)
		var z := _rng.randf_range(IslandLayout.Z0 + 4, IslandLayout.Z0 + IslandLayout.H - 4)
		var h := layout.height(x, z)
		if h < 0.8 or not layout.walkable(x, z) or layout.path_distance(x, z) < 3.0:
			continue
		var rise := 0.0
		for a in 8:
			var q := Vector2(x, z) + Vector2.from_angle(TAU * a / 8.0) * 3.0
			rise = maxf(rise, layout.height(q.x, q.y) - h)
		if rise < 2.5:
			continue
		_heap(st, Vector3(x, h, z), _rng.randf_range(0.8, 1.3))
		placed += 1
	for q in [Vector2(-14, -8), Vector2(-10, -14), Vector2(10, -12), Vector2(-16, 14)]:
		_heap(st, Vector3(q.x, layout.level_at(q.x, q.y), q.y), 1.3)
	for k in 22:
		var a := _rng.randf() * TAU
		var p := Vector2(cos(a) * _rng.randf_range(66, 76), sin(a) * _rng.randf_range(58, 66)) + Vector2(-4, -12)
		if layout.height(p.x, p.y) > -2.0:
			continue
		var r := _rng.randf_range(1.0, 2.6)
		_stone(st, Vector3(p.x, -0.4, p.y), r, C_BOULDER.darkened(0.38), false)   # wet, dark sea rock
	_mesh(st, true).material_override = _see_mat()
	for sp in [[Vector3(-70, 0, 22), 9.0, 0.7], [Vector3(58, 0, 48), 7.0, 2.3]]:
		var n: Node3D = (load("res://assets/models/island/cliff_tile.glb") as PackedScene).instantiate()
		n.scale = Vector3.ONE * sp[1]
		n.position = sp[0] + Vector3(0, sp[1] * 0.18, 0)
		n.rotation.y = sp[2]
		add_child(n)

func _heap(st: SurfaceTool, at: Vector3, s: float) -> void:
	var count := _rng.randi_range(3, 5)
	for i in count:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.7, 1.6) * s * (1.4 if i == 0 else 1.0)
		var off := Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else _rng.randf_range(1.0, 2.2) * s)
		var g := at + off
		g.y = minf(layout.height(g.x, g.z), at.y + 0.6)
		_stone(st, g, r, C_BOULDER, true)
		_block_round(at + off, r * 0.75)

# ================================================================ props, fires, camp, markers

func _put(path: String, pos: Vector3, rot: float, scale: float, keep_material := false) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	pos.y = layout.walk_height(pos.x, pos.z) + pos.y
	n.position = pos
	n.rotation.y = rot
	n.scale = Vector3.ONE * scale
	add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not keep_material:
			(mi as MeshInstance3D).material_override = LookA.prop_material()
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n

func _fire(pos: Vector3, big: bool) -> void:
	var f := Node3D.new()
	f.position = Vector3(pos.x, layout.level_at(pos.x, pos.z), pos.z)
	add_child(f)
	var s := 2.8 if big else 1.4
	var bf: Node3D = (load(BATTLE + "bonfire_big.glb") as PackedScene).instantiate()
	bf.scale = Vector3.ONE * s
	bf.position.y = 0.345 * s - 0.06
	f.add_child(bf)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.3)
	l.light_energy = 2.5 if big else 1.6
	l.set_meta("base", l.light_energy)
	l.omni_range = 7.0
	l.position.y = 1.4
	f.add_child(l)
	_fire_lights.append(l)
	var fp := LookA.fire_particles()
	fp.position.y = 0.45 * s
	fp.scale = Vector3.ONE * s / 1.5   # flames grow with the log pile
	f.add_child(fp)
	var sc := LookA.smoke_column()
	sc.position.y += 1.0
	f.add_child(sc)
	var fl := FireFlicker.new()
	fl.light = l
	f.add_child(fl)
	_block_round(f.position, 0.5 * s)

func _battle_camp() -> void:
	var c := IslandLayout.BIG_FIGHT
	_fire(c + Vector3(-7, 0, -6), true)
	_fire(c + Vector3(6, 0, -8), true)
	_fire(c + Vector3(9, 0, 4), true)
	for k in 5:   # a few axes stuck in the mud, not a scatter of icons
		var p := c + Vector3(_rng.randf_range(-9, 9), 0, _rng.randf_range(-8, 7))
		var ax := _put(BATTLE + "axe.glb", p + Vector3(0, 0.25, 0), _rng.randf() * TAU, 1.0, true)
		if ax:
			ax.rotation.x = _rng.randf_range(-0.5, -0.2)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [Vector2(-8, 4), Vector2(9, -12), Vector2(-3, -14), Vector2(12, 1), Vector2(-12, -5)]:   # log piles
		var y := layout.level_at(q.x, q.y)
		var yaw := _rng.randf() * TAU
		var d := Vector3(cos(yaw), 0, sin(yaw)) * 1.6
		for i in 3:
			var o := Vector3(-d.z, 0, d.x).normalized() * (i - 1) * 0.42 + Vector3(0, 0.2, 0)
			_beam(st, Vector3(q.x, y, q.y) + o - d, Vector3(q.x, y, q.y) + o + d, 0.36, 0.36, _vary(C_WOOD, 0.1))
		_beam(st, Vector3(q.x, y + 0.55, q.y) - d * 0.9, Vector3(q.x, y + 0.55, q.y) + d * 0.9, 0.34, 0.34, _vary(C_WOOD, 0.1))
	for q in [Vector2(-12, -12), Vector2(-9, -16), Vector2(12, -12), Vector2(-14, 2), Vector2(-15, 9), Vector2(6, 18), Vector2(14, 13), Vector2(-11, 15)]:
		var r := _rng.randf_range(1.8, 2.8)
		_stone(st, Vector3(q.x, layout.level_at(q.x, q.y), q.y), r, C_ROCK, true)
		_block_round(Vector3(q.x, 0, q.y), r * 0.8)
	_mesh(st, true).material_override = _see_mat()

## Cows, sheep and horses grazing in the pastures (Meshy models, own textures).
func _animals() -> void:
	var pens := [[Vector2(-4, -56), 5.0, 6], [Vector2(39, 31), 4.5, 5]]
	var kinds := [["cow", 1.5], ["sheep", 0.95], ["horse", 1.75], ["sheep", 0.95]]
	for pen in pens:
		for i in int(pen[2]):
			var a := _rng.randf() * TAU
			var q: Vector2 = pen[0] + Vector2(cos(a), sin(a)) * _rng.randf_range(0.5, float(pen[1]))
			var kd: Array = kinds[_rng.randi() % kinds.size()]
			var path := "res://assets/models/island/%s.glb" % kd[0]
			var n := _put(path, Vector3(q.x, 0, q.y), _rng.randf() * TAU, kd[1], true)
			if n:
				n.position.y += kd[1] * 0.5   # Meshy models are centred
				_block_round(Vector3(q.x, 0, q.y), 0.6)

const SHIP_FLOAT := 0.265   ## × scale: lifts a longship so its hull rides on the waves
## Longships in the bay by the docks and one under sail further out.
func _ships() -> void:
	var path := "res://assets/models/island/longship.glb"
	if not ResourceLoader.exists(path):
		return
	for sh in [[Vector3(19, 0, -34), 2.6, 15.0], [Vector3(11, 0, -44), 2.2, 14.0], [Vector3(24, 0, -60), 1.0, 15.0]]:
		var n: Node3D = (load(path) as PackedScene).instantiate()
		# the model spans y −0.30…+0.30 (keel to masthead): float the hull, not just the sail
		var line: float = SHIP_FLOAT * sh[2]
		n.position = sh[0] + Vector3(0, line, 0)
		n.rotation.y = sh[1]
		n.scale = Vector3.ONE * sh[2]
		add_child(n)
		var bob := n.create_tween().set_loops()
		bob.tween_property(n, "position:y", line - 0.25, 2.2).set_trans(Tween.TRANS_SINE)
		bob.tween_property(n, "position:y", line, 2.2).set_trans(Tween.TRANS_SINE)

var ravens := {}        ## detour ambush name → raven on its post (lures off the main path)
var goal_beacon: Node3D

## An ambush must surprise: its ring and name are a debug aid only (M toggles them).
## Detours get one of Odin's ravens as a lure, the goal a beacon fire under a banner.
func _markers() -> void:
	for a in IslandLayout.AMBUSHES:
		markers[a[0]] = _marker(a[1], ("Hinterhalt · " + a[0]) + (" (Abstecher)" if a[2] else ""), Color(0.85, 0.2, 0.12), 3.0)
		if a[2]:
			ravens[a[0]] = _raven(a[1])
	markers["big"] = _marker(IslandLayout.BIG_FIGHT, "Großer Kampf", Color(0.95, 0.7, 0.2), 7.0)
	show_markers(false)
	_beacon(IslandLayout.GOAL)
	_signposts()

## Wooden signposts where paths fork: a board per way, carved name, pointing along the path.
const SIGNS := [
	[Vector3(-43.5, 0, 1.0), [[Vector3(-38, 0, 9), "Arena"], [Vector3(-44, 0, -12), "Weide"]]],
	[Vector3(33.5, 0, 10.5), [[Vector3(38, 0, 0), "Dorf"], [Vector3(34, 0, 22), "Südweiden"]]],
	[Vector3(43.8, 0, -14.5), [[Vector3(44, 0, -22), "Dorf"], [Vector3(39.5, 0, -24.5), "Steg"]]],
]
var signposts: Array[Node3D] = []

func _signposts() -> void:
	for sg in SIGNS:
		var at: Vector3 = sg[0]
		var y := layout.walk_height(at.x, at.z)
		var post := Node3D.new()
		post.position = Vector3(at.x, y, at.z)
		add_child(post)
		signposts.append(post)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_beam(st, Vector3(0, -0.3, 0), Vector3(0, 2.7, 0), 0.24, 0.24, C_WOOD_DK)
		var k := 0
		for way in sg[1]:
			var to: Vector3 = way[0]
			var d := Vector3(to.x - at.x, 0, to.z - at.z).normalized()
			var h := 2.35 - k * 0.62
			var tip := d * 1.8
			_beam(st, Vector3(0, h, 0) - d * 0.15, Vector3(0, h, 0) + tip, 0.08, 0.5, _vary(C_WOOD, 0.08))   # the board
			var sd := d.cross(Vector3.UP).normalized()
			_tri(st, Vector3(0, h + 0.25, 0) + tip, Vector3(0, h - 0.25, 0) + tip, Vector3(0, h, 0) + tip + d * 0.4, C_WOOD, sd)
			_tri(st, Vector3(0, h - 0.25, 0) + tip, Vector3(0, h + 0.25, 0) + tip, Vector3(0, h, 0) + tip + d * 0.4, C_WOOD, -sd)
			var nrm := Vector3(d.z, 0, -d.x)   # the board's face
			for side in [1.0, -1.0]:   # carved on both faces, just in front of the wood
				var l := Label3D.new()
				l.text = String(way[1]).to_upper()
				l.font = UiArt.title_font()
				l.font_size = 64
				l.pixel_size = 0.0065
				l.modulate = Color(0.95, 0.88, 0.7)
				l.outline_size = 8
				l.outline_modulate = Color(0.12, 0.07, 0.03, 0.9)
				l.position = Vector3(0, h, 0) + d * 0.85 + nrm * 0.06 * side
				l.rotation.y = atan2(nrm.x * side, nrm.z * side)
				l.visibility_range_end = 40.0
				post.add_child(l)
			k += 1
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _flat_mat
		post.add_child(mi)

func show_markers(on: bool) -> void:
	for k in markers:
		for n in markers[k]:
			(n as Node3D).visible = on

func _raven(at: Vector3) -> Node3D:
	var p := Vector3(at.x + 1.6, layout.walk_height(at.x + 1.6, at.z - 1.0), at.z - 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_beam(st, p - Vector3(0, 0.3, 0), p + Vector3(0, 1.7, 0), 0.22, 0.22, C_WOOD_DK)   # a lone post
	_mesh(st, true)
	var path := "res://assets/models/hoehle/raven.glb"
	var r: Node3D = (load(path) as PackedScene).instantiate() if ResourceLoader.exists(path) else Node3D.new()
	r.scale = Vector3.ONE * 1.25
	r.position = p + Vector3(0, 1.7 + 0.6, 0)
	r.rotation.y = 0.6
	add_child(r)
	var bob := r.create_tween().set_loops()   # it shifts its weight now and then
	bob.tween_property(r, "rotation:y", 0.2, 1.4).set_delay(1.2)
	bob.tween_property(r, "rotation:y", 0.8, 1.1).set_delay(2.0)
	return r

## The raven at a sprung ambush flies off (it saw them coming).
func raven_away(name: String) -> void:
	var r: Node3D = ravens.get(name)
	if r == null or not is_instance_valid(r):
		return
	ravens.erase(name)
	var tw := r.create_tween()
	tw.tween_property(r, "position", r.position + Vector3(6, 9, -8), 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(r, "scale", Vector3.ONE * 0.3, 2.0)
	tw.tween_callback(r.queue_free)
	ravens[name] = r

func _beacon(at: Vector3) -> void:
	var y := layout.walk_height(at.x, at.z)
	goal_beacon = Node3D.new()
	goal_beacon.position = Vector3(at.x + 2.5, y, at.z - 1.5)
	add_child(goal_beacon)
	goal_beacon.add_child(LookA.banner(Vector3.ZERO))
	var bf: Node3D = (load(BATTLE + "bonfire_big.glb") as PackedScene).instantiate()
	bf.scale = Vector3.ONE * 1.6
	bf.position = Vector3(1.2, 0.345 * 1.6 - 0.05, 0.6)
	goal_beacon.add_child(bf)
	var fp := LookA.fire_particles()
	fp.position = Vector3(1.2, 0.7, 0.6)
	goal_beacon.add_child(fp)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.7, 0.35)
	l.light_energy = 2.5
	l.omni_range = 9.0
	l.position = Vector3(1.2, 1.5, 0.6)
	goal_beacon.add_child(l)

func _marker(at: Vector3, text: String, col: Color, r: float) -> Array:
	var y := layout.walk_height(at.x, at.z)
	var ring := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * r * 2.0
	qm.orientation = PlaneMesh.FACE_Y
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec3 tint : source_color;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float ring = smoothstep(0.8, 0.9, r) * (1.0 - smoothstep(0.93, 1.0, r));
	float dash = step(0.5, fract(atan(UV.y - 0.5, UV.x - 0.5) * 4.0));
	ALBEDO = tint;
	ALPHA = ring * dash * 0.7;
}
"""
	sm.set_shader_parameter("tint", col)
	qm.material = sm
	ring.mesh = qm
	ring.position = Vector3(at.x, y + 0.1, at.z)
	add_child(ring)
	var l := Label3D.new()   # names only when you come close; the overview stays clean like the reference
	l.text = text.to_upper()
	l.font = UiArt.title_font()
	l.font_size = 64
	l.modulate = Color(col, 0.95)
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0003
	l.visibility_range_end = 55.0
	l.position = Vector3(at.x, y + 3.2, at.z)
	add_child(l)
	return [ring, l]

