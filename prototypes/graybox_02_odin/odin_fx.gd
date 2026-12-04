class_name OdinFx
extends CanvasLayer
## Odin's view: desaturated world, colour fringes (chromatic aberration) toward the edges, vignette.

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - vec2(0.5);
	float r = length(d);
	float ca = amount * 0.035 * smoothstep(0.15, 0.75, r);
	vec3 c;
	c.r = texture(screen_tex, uv + d * ca).r;
	c.g = texture(screen_tex, uv).g;
	c.b = texture(screen_tex, uv - d * ca).b;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(g) * vec3(0.88, 0.95, 1.08), amount * 0.45);
	c *= 1.0 - amount * 0.35 * smoothstep(0.3, 0.85, r);
	COLOR = vec4(c, 1.0);
}
"""

var _rect: ColorRect
var _mat: ShaderMaterial
var _active := false

func _ready() -> void:
	layer = 1
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.focus_mode = Control.FOCUS_NONE
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)

func is_active() -> bool:
	return _active

func set_active(on: bool, instant := false) -> void:
	_active = on
	var from: float = _mat.get_shader_parameter("amount") if _mat.get_shader_parameter("amount") != null else 0.0
	var to := 1.0 if on else 0.0
	_rect.visible = true
	if instant:
		_mat.set_shader_parameter("amount", to)
		_rect.visible = on
		return
	var tw := create_tween()
	tw.tween_method(func(v): _mat.set_shader_parameter("amount", v), from, to, 0.25)
	if not on:
		tw.tween_callback(func(): _rect.visible = _active)
