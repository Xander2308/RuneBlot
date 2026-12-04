class_name BattleHud
extends CanvasLayer
## Gunst bar (with reserved part), three power cards, step hint, end banner, key help.
## Holds the bowl on the right side. No control takes keyboard focus.

const HELP := "Leertaste Odin · 1/2/3 Kraft · N Neustart · Esc Menü"
const STEP_TEXT := {
	OdinMode.State.ROLL: "Die Würfel fallen …",
	OdinMode.State.READ: "",
}
const BAR_W := 420.0

var battle: Battle
var odin: OdinMode
var _fill: ColorRect
var _reserved: ColorRect
var _bar_label: Label
var _step: Label
var _banner: Label
var _cards: Array[PanelContainer] = []
var _card_styles: Array[StyleBoxFlat] = []
var _card_labels: Array[Label] = []

func setup(b: Battle, o: OdinMode, bowl: Bowl) -> void:
	battle = b
	odin = o
	layer = 2
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0.1, 0.1, 0.12, 0.8)
	bar_bg.size = Vector2(BAR_W + 8, 30)
	bar_bg.anchor_left = 0.5
	bar_bg.anchor_right = 0.5
	bar_bg.position = Vector2(-(BAR_W + 8) / 2.0, 14)
	add_child(bar_bg)
	_fill = ColorRect.new()
	_fill.color = Color(0.55, 0.75, 0.95)
	_fill.position = Vector2(4, 4)
	_fill.size = Vector2(0, 22)
	bar_bg.add_child(_fill)
	_reserved = ColorRect.new()
	_reserved.color = Color(0.95, 0.78, 0.25)
	_reserved.position = Vector2(4, 4)
	_reserved.size = Vector2(0, 22)
	bar_bg.add_child(_reserved)
	_bar_label = Label.new()
	_bar_label.position = Vector2(0, 2)
	_bar_label.size = Vector2(BAR_W + 8, 26)
	_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar_label.add_theme_color_override("font_color", Color.WHITE)
	_bar_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_bar_label.add_theme_constant_override("outline_size", 4)
	bar_bg.add_child(_bar_label)
	_step = _big_label(26)
	_step.anchor_left = 0.5
	_step.anchor_right = 0.5
	_step.position = Vector2(-300, 52)
	_step.size = Vector2(600, 40)
	add_child(_step)
	_banner = _big_label(64)
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.position = Vector2(-400, -80)
	_banner.size = Vector2(800, 160)
	_banner.visible = false
	add_child(_banner)
	var cards := HBoxContainer.new()
	cards.anchor_left = 0.5
	cards.anchor_right = 0.5
	cards.anchor_top = 1.0
	cards.anchor_bottom = 1.0
	cards.position = Vector2(-330, -110)
	cards.add_theme_constant_override("separation", 14)
	add_child(cards)
	for p in 3:
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(210, 84)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.12, 0.12, 0.14, 0.85)
		st.border_color = Color(0.95, 0.78, 0.25)
		st.set_corner_radius_all(6)
		pc.add_theme_stylebox_override("panel", st)
		var l := Label.new()
		l.text = "%d  %s\n%d Gunst" % [p + 1, Powers.NAMES[p], roundi(Powers.cost(p))]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 20)
		pc.add_child(l)
		_card_labels.append(l)
		cards.add_child(pc)
		pc.gui_input.connect(_on_card_input.bind(p))
		_cards.append(pc)
		_card_styles.append(st)
	var help := Label.new()
	help.text = HELP
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.position = Vector2(14, -34)
	help.add_theme_color_override("font_color", Color(0.12, 0.13, 0.14))
	add_child(help)
	# bowl on the right, vertically centred
	bowl.anchor_left = 1.0
	bowl.anchor_right = 1.0
	bowl.anchor_top = 0.5
	bowl.anchor_bottom = 0.5
	bowl.position = Vector2(-440, -230)
	add_child(bowl)
	bowl.mouse_filter = Control.MOUSE_FILTER_IGNORE  # a click on the bowl still throws
	_all_no_focus(self)

func _big_label(size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 10)
	return l

func _all_no_focus(n: Node) -> void:
	if n is Control:
		n.focus_mode = Control.FOCUS_NONE
		if n is Label or n is ColorRect:
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_all_no_focus(c)

func card(p: int) -> PanelContainer:
	return _cards[p]

func _on_card_input(event: InputEvent, p: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		odin.handle_power_key(p)
		get_viewport().set_input_as_handled()

func show_banner(victory: bool) -> void:
	_banner.text = ("Sieg" if victory else "Niederlage") + "\nN – nochmal"
	_banner.visible = true

func hide_banner() -> void:
	_banner.visible = false

func _process(_delta: float) -> void:
	if battle == null:
		return
	var g := battle.gunst
	_fill.size.x = BAR_W * g.value / Gunst.MAX
	_reserved.size.x = BAR_W * minf(g.reserved, g.value) / Gunst.MAX
	_reserved.position.x = 4 + _fill.size.x - _reserved.size.x
	_bar_label.text = "Odins Gunst  %d" % roundi(g.value)
	var idle := odin.state == OdinMode.State.IDLE
	if idle:
		_step.text = "" if odin.can_enter() or not battle.started else ("Gunst reicht nicht" if not battle.is_over else "")
		if odin.can_enter():
			_step.text = "Leertaste – Odin greift ein"
	elif odin.state == OdinMode.State.CHOOSE:
		_step.text = "Kraft wählen (1/2/3) – %.1f s" % odin.time_left()
	else:
		_step.text = STEP_TEXT.get(odin.state, "")
	for p in 3:
		var usable := odin.usable(p)
		_cards[p].modulate = Color(1, 1, 1, 1.0 if usable else 0.4)
		_card_labels[p].text = "%d  %s\n%d Gunst" % [p + 1, Powers.NAMES[p], roundi(Powers.cost(p))]
		if odin.affordable(p) and not odin.has_target(p):
			_card_labels[p].text = "%d  %s\nkein Ziel" % [p + 1, Powers.NAMES[p]]
		_card_styles[p].border_width_left = 3 if odin.power == p and not idle else 0
		_card_styles[p].border_width_right = _card_styles[p].border_width_left
		_card_styles[p].border_width_top = _card_styles[p].border_width_left
		_card_styles[p].border_width_bottom = _card_styles[p].border_width_left
