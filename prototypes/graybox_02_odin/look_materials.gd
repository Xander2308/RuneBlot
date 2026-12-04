class_name LookMaterials
extends RefCounted
## Stylised "low-poly look, high-end feel" materials for Look A:
## facet colours kept, but with mottling, grime toward the ground, soft rim light, wind on grass.

const SRGB := """
vec3 to_lin(vec3 c) { return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045))); }
"""

const FACET := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 rim_color : source_color = vec3(1.0, 0.86, 0.62);
uniform float rim_strength = 0.3;
uniform float grime = 0.55;
uniform float grime_height = 0.7;
uniform float mottle = 0.22;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
%s
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = to_lin(COLOR.rgb) * tint.rgb;
	float n = texture(noise, wpos.xz * 1.9 + vec2(wpos.y * 0.7)).r;
	float n2 = texture(noise, wpos.xz * 7.0 - vec2(wpos.y * 3.0)).r;
	float g = clamp(1.0 - (wpos.y - 0.02) / grime_height, 0.0, 1.0);
	c *= mix(1.0, 0.5 + n * 0.35, g * grime);          // mud creeping up from the ground
	c *= 1.0 - mottle * 0.5 + (n * 0.6 + n2 * 0.4) * mottle;  // breaks the flat facets
	ALBEDO = c;
	ROUGHNESS = 0.82 - n2 * 0.2;
	SPECULAR = 0.35;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color * fres * rim_strength * (1.0 - g * 0.8);
}
""" % SRGB

const GRASS := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float sway = 0.07;
uniform float speed = 1.3;
varying float h;
%s
void vertex() {
	h = VERTEX.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * speed + w.x * 0.55 + w.z * 0.35) + 0.45 * sin(TIME * speed * 2.6 + w.z * 1.3);
	VERTEX.x += s * sway * h * 3.0;
	VERTEX.z += s * sway * 0.5 * h * 3.0;
}
void fragment() {
	ALBEDO = to_lin(COLOR.rgb);
	ROUGHNESS = 0.75;
	BACKLIGHT = vec3(0.35, 0.4, 0.15);   // sun glowing through the blades
}
""" % SRGB

static var _noise: NoiseTexture2D
static var _shaders := {}

static func noise() -> NoiseTexture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.frequency = 0.03
		n.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.noise = n
	return _noise

static func _shader(key: String, code: String) -> Shader:
	if not _shaders.has(key):
		var s := Shader.new()
		s.code = code
		_shaders[key] = s
	return _shaders[key]

## Characters and props. tint multiplies the vertex colours; rim gives figures a soft light edge.
static func facet(tint := Color(1, 1, 1), rim := Color(1.0, 0.86, 0.62), rim_strength := 0.3, grime := 0.55) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("facet", FACET)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("rim_color", rim)
	m.set_shader_parameter("rim_strength", rim_strength)
	m.set_shader_parameter("grime", grime)
	m.set_shader_parameter("noise", noise())
	return m

static func grass() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("grass", GRASS)
	return m
