class_name Flat
## Flächen-Look (Monument Valley × Wanderburg): jede Fläche bekommt je nach
## Ausrichtung einen festen Ton. Kein Licht, keine Texturen.

static var _shader: Shader
static var _cache := {}

const CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_vertex = false;
uniform float top = 1.0;
uniform float lit = 0.86;
uniform float shade = 0.66;
uniform float under = 0.45;
uniform vec3 light_dir = vec3(-0.55, 0.0, 0.83);
uniform vec4 fade_col : source_color = vec4(0.11, 0.17, 0.29, 1.0);
uniform float fade_floor = -1.7;
uniform float fade_h = 1.9;
uniform float emit = 0.0;
varying vec3 wn;
varying vec3 wp;
varying vec3 vc;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vc = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	vec3 n = normalize(wn);
	if (!FRONT_FACING) { n = -n; }
	vec3 base = use_vertex ? vc : albedo.rgb;
	vec2 h = n.xz;
	float side = length(h) > 0.001 ? dot(normalize(h), normalize(light_dir.xz)) * 0.5 + 0.5 : 0.5;
	float f = mix(shade, lit, side);
	f = mix(f, top, smoothstep(0.55, 0.9, n.y));
	f = mix(f, under, smoothstep(-0.55, -0.9, n.y));
	vec3 col = base * mix(f, 1.0, emit);
	col *= mix(0.88, 1.0, smoothstep(-1.0, 3.0, wp.y));
	col = mix(fade_col.rgb, col, smoothstep(fade_floor, fade_floor + fade_h, wp.y));
	ALBEDO = col;
}
"""


static func shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	return _shader


static func mat(c: Color, emit := 0.0) -> ShaderMaterial:
	var key := "%s|%s" % [c.to_html(), emit]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("emit", emit)
	_cache[key] = m
	return m


static func vmat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("use_vertex", true)
	return m
