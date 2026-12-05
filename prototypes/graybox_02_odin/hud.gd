class_name BattleHud
extends CanvasLayer
## Carved HUD: Gunst as a glowing rune ring, powers as burnt-in wooden tablets, the choose
## window as a raven eye that slowly closes, the bowl on a soft dark ground. No control takes
## keyboard focus. Look direction: design/odin-kraefte-beutel-skilltree.md §6.

const HELP := "Leertaste Odin · 1/2/3 Kraft · N Neustart · U Oberfläche · Esc Menü"
const STEP_TEXT := {
	OdinMode.State.ROLL: "Die Würfel fallen …",
	OdinMode.State.READ: "",
}

var battle: Battle
var odin: OdinMode
var _ring: GunstRing
var _step: Label
var _banner: Label
var _eye: RavenEye
var _cards: Array[PanelContainer] = []
var _tablets: Array[Tablet] = []
var _bowl_ground: ColorRect

func setup(b: Battle, o: OdinMode, bowl: Bowl) -> void:
	battle = b
	odin = o
	layer = 2
	_ring = GunstRing.new()
	_ring.anchor_left = 0.5
	_ring.anchor_right = 0.5
	_ring.position = Vector2(-60, 10)
	_ring.size = Vector2(120, 120)
	add_child(_ring)
	_step = _label(UiArt.title_font(), 24, UiArt.BONE)
	_step.anchor_left = 0.5
	_step.anchor_right = 0.5
	_step.position = Vector2(-400, 132)
	_step.size = Vector2(800, 36)
	add_child(_step)
	_banner = _label(UiArt.title_font(), 72, UiArt.GOLD)
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.position = Vector2(-450, -110)
	_banner.size = Vector2(900, 220)
	_banner.visible = false
	add_child(_banner)
	_eye = RavenEye.new()
	_eye.anchor_left = 0.5
	_eye.anchor_right = 0.5
	_eye.anchor_top = 1.0
	_eye.anchor_bottom = 1.0
	_eye.position = Vector2(-40, -196)
	_eye.size = Vector2(80, 44)
	_eye.visible = false
	add_child(_eye)
	var cards := HBoxContainer.new()
	cards.anchor_left = 0.5
	cards.anchor_right = 0.5
	cards.anchor_top = 1.0
	cards.anchor_bottom = 1.0
	cards.position = Vector2(-363, -142)
	cards.add_theme_constant_override("separation", 18)
	add_child(cards)
	for p in 3:
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(230, 116)
		pc.add_theme_stylebox_override("panel", UiArt.wood_style())
		var t := Tablet.new()
		t.power = p
		t.custom_minimum_size = Vector2(200, 96)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(t)
		cards.add_child(pc)
		pc.gui_input.connect(_on_card_input.bind(p))
		pc.pivot_offset = Vector2(115, 116)   # scale from the bottom edge: sinks toward the screen edge
		_cards.append(pc)
		_tablets.append(t)
	var help := _label(UiArt.body_font(), 15, Color(0.85, 0.8, 0.7, 0.45))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	help.text = HELP if b.standalone else "Leertaste Odin · 1/2/3 Kraft · Esc Menü"
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.position = Vector2(16, -30)
	help.size = Vector2(700, 24)
	add_child(help)
	# soft dark ground behind the bowl so it reads over the battle
	_bowl_ground = ColorRect.new()
	_bowl_ground.anchor_left = 1.0
	_bowl_ground.anchor_right = 1.0
	_bowl_ground.anchor_top = 0.5
	_bowl_ground.anchor_bottom = 0.5
	_bowl_ground.position = Vector2(-500, -290)
	_bowl_ground.size = Vector2(540, 540)
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """
shader_type canvas_item;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	COLOR = vec4(0.03, 0.02, 0.02, (1.0 - smoothstep(0.35, 1.0, r)) * 0.75);
}
"""
	_bowl_ground.material = sm
	_bowl_ground.visible = false
	add_child(_bowl_ground)
	bowl.anchor_left = 1.0
	bowl.anchor_right = 1.0
	bowl.anchor_top = 0.5
	bowl.anchor_bottom = 0.5
	bowl.position = Vector2(-440, -230)
	add_child(bowl)
	bowl.mouse_filter = Control.MOUSE_FILTER_IGNORE  # a click on the bowl still throws
	bowl.visibility_changed.connect(func(): _bowl_ground.visible = bowl.visible)
	_all_no_focus(self)

func _label(font: Font, size: int, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 8)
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
	_banner.text = ("SIEG" if victory else "NIEDERLAGE") + "\n"
	_banner.add_theme_color_override("font_color", UiArt.GOLD if victory else Color(0.85, 0.25, 0.18))
	_banner.text += "N – nochmal"
	_banner.visible = true

func hide_banner() -> void:
	_banner.visible = false

func _process(delta: float) -> void:
	if battle == null:
		return
	var g := battle.gunst
	_ring.value = g.value / Gunst.MAX
	_ring.reserved = minf(g.reserved, g.value) / Gunst.MAX
	_ring.number = roundi(g.value)
	var idle := odin.state == OdinMode.State.IDLE
	var choosing := odin.state == OdinMode.State.CHOOSE
	_ring.ready_pulse = idle and odin.can_enter()
	if idle:
		_step.text = "Leertaste – Odin greift ein" if odin.can_enter() else ""
	elif choosing:
		_step.text = "Wähle eine Kraft"
	else:
		_step.text = STEP_TEXT.get(odin.state, "")
	_eye.visible = choosing
	_eye.open = odin.time_left() / OdinMode.CHOOSE_TIME if choosing else 0.0
	for p in 3:
		var t := _tablets[p]
		t.usable = odin.usable(p)
		t.affordable = odin.affordable(p)
		t.has_target = odin.has_target(p)
		t.chosen = odin.power == p and not idle
		t.highlight = choosing and t.usable
		t.queue_redraw()
		# chosen tablet rises, the others sink back
		# outside Odin's moment the tablets rest small and quiet; in it they rise
		var target := 1.08 if t.chosen else (1.0 if choosing else (0.78 if idle else 0.94))
		_cards[p].scale = _cards[p].scale.lerp(Vector2.ONE * target, 1.0 - exp(-12.0 * delta))
		var alpha := 1.0 if t.usable or t.chosen else 0.62
		if idle:
			alpha *= 0.8
		_cards[p].modulate = Color(1, 1, 1, alpha)


## Gunst: a carved ring that fills with gold; the reserved part burns brighter. Pulses when Odin can act.
class GunstRing extends Control:
	var value := 0.0
	var reserved := 0.0
	var number := 0
	var ready_pulse := false
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.4
		draw_circle(c, r + 12, Color(0, 0, 0, 0.45))
		draw_circle(c, r + 8, UiArt.INK)
		draw_arc(c, r + 8, 0, TAU, 48, UiArt.GOLD.darkened(0.55), 2.0, true)
		draw_arc(c, r, 0, TAU, 64, Color(0.22, 0.14, 0.08), 9.0, true)   # empty groove
		var start := -PI / 2
		var glow := 0.55 + 0.45 * sin(_t * 4.0) if ready_pulse else 0.0
		if value > 0.0:
			draw_arc(c, r, start, start + TAU * value, 64, UiArt.GOLD.lerp(UiArt.GOLD_HOT, glow * 0.5), 9.0, true)
			draw_arc(c, r, start, start + TAU * value, 64, Color(UiArt.GOLD, 0.18 + glow * 0.25), 18.0, true)
		if reserved > 0.0:
			var a0 := start + TAU * (value - reserved)
			draw_arc(c, r, a0, start + TAU * value, 32, UiArt.EMBER, 11.0, true)
		# rune ticks around the ring (every 10 Gunst)
		for k in 10:
			var a := start + TAU * k / 10.0
			draw_line(c + Vector2(cos(a), sin(a)) * (r + 4), c + Vector2(cos(a), sin(a)) * (r + 9), UiArt.GOLD.darkened(0.35), 2.0)
		var f := UiArt.title_font()
		var s := str(number)
		var fs := 30
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string(f, c + Vector2(-w / 2.0, 6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiArt.GOLD_HOT if ready_pulse else UiArt.BONE)
		var lf := UiArt.body_font()
		var lw := lf.get_string_size("GUNST", HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x
		draw_string(lf, c + Vector2(-lw / 2.0, 22), "GUNST", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiArt.GOLD.darkened(0.2))


## A power tablet: key coin, burnt-in icon, name, cost. Charred when too expensive, dim without target.
class Tablet extends Control:
	var power := 0
	var usable := true
	var affordable := true
	var has_target := true
	var chosen := false
	var highlight := false

	func _draw() -> void:
		var burn := UiArt.GOLD if (usable or chosen) else UiArt.GOLD.darkened(0.6)
		if chosen:   # embers glowing in the carving
			UiArt.draw_icon(self, power, Vector2(44, size.y / 2.0), 74, Color(UiArt.EMBER, 0.35))
		UiArt.draw_icon(self, power, Vector2(44, size.y / 2.0), 62, burn if (usable or chosen) else Color(0.08, 0.05, 0.03))
		UiArt.draw_key(self, Vector2(12, 12), 11, str(power + 1), usable or chosen)
		var f := UiArt.title_font()
		var words: PackedStringArray = Powers.NAMES[power].split(" ")
		var y := size.y / 2.0 - (words.size() - 1) * 11.0
		for wd in words:
			draw_string(f, Vector2(88, y + 4), wd.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiArt.BONE if (usable or chosen) else UiArt.BONE.darkened(0.45))
			y += 22.0
		var bf := UiArt.body_font()
		var sub := ("%d Gunst" % roundi(Powers.cost(power))) if (has_target or not affordable) else "kein Ziel"
		if not affordable:
			sub = "%d Gunst – zu wenig" % roundi(Powers.cost(power))
		draw_string(bf, Vector2(88, size.y - 6), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, burn)
		if not affordable:   # charred: dark soot over the wood
			draw_rect(Rect2(Vector2(-14, -10), size + Vector2(28, 20)), Color(0.02, 0.01, 0.0, 0.35))
		if highlight:   # warm glow in the burnt lines instead of a frame
			UiArt.draw_icon(self, power, Vector2(44, size.y / 2.0), 66, Color(UiArt.GOLD_HOT, 0.18))


## The choose window: a raven's eye whose lids slowly close (no hourglass).
class RavenEye extends Control:
	var open := 1.0

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var w := size.x / 2.0
		var h := size.y / 2.0
		var lid := h * clampf(open, 0.0, 1.0)
		var top := PackedVector2Array()
		var bot := PackedVector2Array()
		for i in 21:
			var x := -w + 2.0 * w * i / 20.0
			var k := 1.0 - pow(x / w, 2.0)
			top.append(c + Vector2(x, -h * k))
			bot.append(c + Vector2(x, h * k))
		var shape := top.duplicate()
		var rb := bot.duplicate()
		rb.reverse()
		shape.append_array(rb)
		draw_colored_polygon(shape, UiArt.INK)
		# iris visible between the lids
		var iris_r := h * 0.85
		var opening := PackedVector2Array()
		for i in 21:
			var x := -w + 2.0 * w * i / 20.0
			var k := 1.0 - pow(x / w, 2.0)
			opening.append(c + Vector2(x, -lid * k))
		for i in range(20, -1, -1):
			var x := -w + 2.0 * w * i / 20.0
			var k := 1.0 - pow(x / w, 2.0)
			opening.append(c + Vector2(x, lid * k))
		if lid > 0.5:
			draw_colored_polygon(opening, Color(0.35, 0.2, 0.06))
			draw_circle(c, minf(iris_r, lid), UiArt.GOLD.lerp(UiArt.EMBER, 1.0 - open))
			draw_circle(c, minf(iris_r * 0.4, lid * 0.6), Color(0.02, 0.01, 0.0))
		draw_polyline(top, UiArt.GOLD.darkened(0.3), 2.0, true)
		draw_polyline(bot, UiArt.GOLD.darkened(0.3), 2.0, true)
