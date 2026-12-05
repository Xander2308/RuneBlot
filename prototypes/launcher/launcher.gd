extends Control
## Start screen: pick which graybox to open. Esc in a graybox comes back here.

const SCENES := {
	"Graybox 1 – Bewegung": "res://prototypes/graybox_01_movement/graybox.tscn",
	"Graybox 2 – Odin": "res://prototypes/graybox_02_odin/battle.tscn",
	"Graybox 3 – Insel (Level 1)": "res://prototypes/graybox_03_island/island.tscn",
	"Odins Höhle – Stimmung": "res://prototypes/odins_hoehle/cave.tscn",
}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()   # dark, warm vignette like firelight on a cave wall
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 p = UV - vec2(0.5, 0.42);
	float r = length(p * vec2(1.6, 1.0));
	vec3 warm = vec3(0.22, 0.11, 0.05);
	vec3 dark = vec3(0.02, 0.015, 0.015);
	COLOR = vec4(mix(warm, dark, smoothstep(0.0, 0.75, r)), 1.0);
}
"""
	bg.material = sm
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	var title := Label.new()
	title.text = "RUNE BLÓT"
	title.add_theme_font_override("font", UiArt.title_font())
	title.add_theme_font_size_override("font_size", 84)
	title.add_theme_color_override("font_color", UiArt.GOLD)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Prototypen"
	sub.add_theme_font_override("font", UiArt.body_font())
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(UiArt.BONE, 0.6))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	box.add_child(spacer)
	var wood := UiArt.wood_style()
	var wood_hover := UiArt.wood_style()
	wood_hover.modulate_color = Color(1.25, 1.12, 0.95)
	for label in SCENES:
		var b := Button.new()
		b.text = label
		b.custom_minimum_size = Vector2(420, 64)
		b.add_theme_font_override("font", UiArt.title_font())
		b.add_theme_font_size_override("font_size", 22)
		b.add_theme_color_override("font_color", UiArt.BONE)
		b.add_theme_color_override("font_hover_color", UiArt.GOLD_HOT)
		b.add_theme_color_override("font_pressed_color", UiArt.GOLD)
		b.add_theme_stylebox_override("normal", wood)
		b.add_theme_stylebox_override("hover", wood_hover)
		b.add_theme_stylebox_override("pressed", wood_hover)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(func(): get_tree().change_scene_to_file(SCENES[label]))
		box.add_child(b)

## Called from the grayboxes on Esc.
static func back(tree: SceneTree) -> void:
	tree.change_scene_to_file("res://prototypes/launcher/launcher.tscn")
