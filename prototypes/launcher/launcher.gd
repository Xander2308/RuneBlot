extends Control
## Start screen: pick which graybox to open. Esc in a graybox comes back here.

const SCENES := {
	"Graybox 1 – Bewegung": "res://prototypes/graybox_01_movement/graybox.tscn",
	"Graybox 2 – Odin": "res://prototypes/graybox_02_odin/battle.tscn",
	"Odins Höhle – Stimmung": "res://prototypes/odins_hoehle/cave.tscn",
}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.81, 0.85, 0.84)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.add_theme_constant_override("separation", 16)
	add_child(box)
	var title := Label.new()
	title.text = "Rune Blót – Grayboxes"
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.15, 0.16, 0.17))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	for label in SCENES:
		var b := Button.new()
		b.text = label
		b.custom_minimum_size = Vector2(360, 56)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(func(): get_tree().change_scene_to_file(SCENES[label]))
		box.add_child(b)
	box.position -= box.get_combined_minimum_size() / 2.0

## Called from the grayboxes on Esc.
static func back(tree: SceneTree) -> void:
	tree.change_scene_to_file("res://prototypes/launcher/launcher.tscn")
