class_name PostFx
extends CanvasLayer
## Always-on finishing pass: a touch of sharpening, film grain and vignette.

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float grain = 0.014;
uniform float sharpen = 0.28;
uniform float vignette = 0.22;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec3 b = (texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)).rgb + texture(screen_tex, SCREEN_UV - vec2(px.x, 0.0)).rgb
		+ texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)).rgb + texture(screen_tex, SCREEN_UV - vec2(0.0, px.y)).rgb) * 0.25;
	c += (c - b) * sharpen;
	float r = length(SCREEN_UV - 0.5);
	c *= 1.0 - vignette * smoothstep(0.35, 0.9, r);
	c += (hash(SCREEN_UV * vec2(1913.0, 1307.0) + fract(TIME * 7.0)) - 0.5) * grain;
	COLOR = vec4(c, 1.0);
}
"""

func _ready() -> void:
	layer = 0
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.focus_mode = Control.FOCUS_NONE
	var sh := Shader.new()
	sh.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	r.material = m
	add_child(r)
