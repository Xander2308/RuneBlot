class_name TuningPanel
extends CanvasLayer
## HUD (always visible) + live tuning sliders (Tab). No control takes keyboard focus,
## so WASD and 1/2/3 keep driving the game while sliders are used.

const LABELS := {
	"leader_max_speed": "Anführer Tempo",
	"leader_accel": "Anführer Beschleunigung",
	"leader_decel": "Anführer Abbremsen",
	"member_speed_factor": "Truppe Aufholtempo",
	"spacing": "Abstand",
	"formation_turn_smooth": "Formation Drehen",
	"net_stiffness": "Netz Spannung",
	"net_neighbors": "Netz Nachbarn",
	"net_anchor": "Netz Zug zum Platz",
	"net_damping": "Netz Dämpfung",
	"swarm_cohesion": "Schwarm Zusammenhalt",
	"swarm_separation": "Schwarm Abstand",
	"swarm_alignment": "Schwarm Gleichlauf",
	"swarm_seek": "Schwarm Folgen",
	"separation_radius": "Persönlicher Raum",
	"obstacle_feeler": "Hindernis Vorausblick",
	"obstacle_push": "Hindernis Ausweichen",
	"idle_gather": "Stehen: Zusammenrücken",
	"cam_follow": "Kamera Nachziehen",
}
const HELP := "WASD bewegen · 1/2/3 Modus · F Form · R Sammeln · Tab Regler · Mausrad Zoom"

var troop: Troop
var _hud: Label
var _panel: PanelContainer
var _sliders := {}
var _value_labels := {}

func _ready() -> void:
	var hud_bg := PanelContainer.new()
	hud_bg.position = Vector2(12, 12)
	hud_bg.focus_mode = Control.FOCUS_NONE
	hud_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_bg)
	_hud = Label.new()
	_hud.add_theme_font_size_override("font_size", 18)
	_hud.focus_mode = Control.FOCUS_NONE
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_bg.add_child(_hud)
	_panel = PanelContainer.new()
	_panel.focus_mode = Control.FOCUS_NONE
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -360
	_panel.offset_right = -12
	_panel.offset_top = 12
	add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.focus_mode = Control.FOCUS_NONE
	scroll.custom_minimum_size = Vector2(340, 545)
	_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.focus_mode = Control.FOCUS_NONE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	for key in Tuning.RANGES:
		var r: Array = Tuning.RANGES[key]
		var row := HBoxContainer.new()
		row.focus_mode = Control.FOCUS_NONE
		var l := Label.new()
		l.text = LABELS.get(key, key)
		l.custom_minimum_size.x = 170
		l.focus_mode = Control.FOCUS_NONE
		var s := HSlider.new()
		s.min_value = r[0]
		s.max_value = r[1]
		s.step = 1.0 if key in Tuning.INT_KEYS else 0.01
		s.value = Tuning.get_value(key)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.focus_mode = Control.FOCUS_NONE
		s.scrollable = false  # mouse wheel zooms the camera, never changes a value
		var v := Label.new()
		v.custom_minimum_size.x = 44
		v.focus_mode = Control.FOCUS_NONE
		s.value_changed.connect(_on_slider.bind(key))
		row.add_child(l)
		row.add_child(s)
		row.add_child(v)
		box.add_child(row)
		_sliders[key] = s
		_value_labels[key] = v
		_on_slider(s.value, key)
	var copy := Button.new()
	copy.text = "Werte kopieren"
	copy.focus_mode = Control.FOCUS_NONE
	copy.pressed.connect(_copy_values)
	box.add_child(copy)
	_panel.visible = false

func slider_for(key: String) -> HSlider:
	return _sliders[key]

func panel_visible() -> bool:
	return _panel.visible

func _on_slider(value: float, key: String) -> void:
	Tuning.set_value(key, value)
	_value_labels[key].text = str(snappedf(Tuning.get_value(key), 0.01))

func _copy_values() -> void:
	var lines: Array[String] = []
	for key in Tuning.RANGES:
		lines.append("%s = %s" % [key, snappedf(Tuning.get_value(key), 0.01)])
	DisplayServer.clipboard_set("\n".join(lines))

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_panel"):
		_panel.visible = not _panel.visible
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if troop == null:
		_hud.text = HELP
		return
	var t := "Modus: %s" % Troop.MODE_NAMES[troop.mode]
	if troop.mode == Troop.Mode.FORMATION:
		t += "  (Form: %s)" % FollowModes.SHAPE_NAMES[troop.shape]
	if troop.is_regrouping():
		t += "  · Sammeln!"
	_hud.text = t + "\n" + HELP
