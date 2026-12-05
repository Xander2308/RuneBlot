extends Node3D
## Graybox 3 · step 1 – Level 1 island, walkable. The Graybox-1 troop (unchanged movement) walks
## from the village on the left to the village on the right; ambushes and the big fight are only
## marked yet. Keys as Graybox 1 (WASD, 1/2/3, F, R); mouse wheel or +/- zoom; Esc menu.

var layout: IslandLayout
var world: IslandWorld
var troop: Troop
var skin: TroopSkin
var cam: IslandCamera
var _toast: Label
var _toast_t := 0.0
var _seen := {}
var _arrived := false

func _ready() -> void:
	layout = IslandLayout.new()
	world = IslandWorld.new()
	add_child(world)
	world.build(layout)
	troop = Troop.new()
	add_child(troop)
	troop.spawn(IslandLayout.SPAWN, 1)
	skin = TroopSkin.new()
	add_child(skin)
	skin.setup(troop, layout)
	cam = IslandCamera.new()
	cam.target = troop.leader
	cam.layout = layout
	add_child(cam)
	_hud()

func _hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var title := _label(UiArt.title_font(), 22, UiArt.GOLD)
	title.text = "Level 1 · Vom Dorf links zum Dorf rechts"
	title.position = Vector2(20, 14)
	cl.add_child(title)
	var help := _label(UiArt.body_font(), 15, Color(0.85, 0.8, 0.7, 0.5))
	help.text = "WASD laufen · Mausrad / +− Zoom · 1/2/3 Formation · R Sammeln · Esc Menü"
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.position = Vector2(20, -32)
	cl.add_child(help)
	_toast = _label(UiArt.title_font(), 30, UiArt.BONE)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.position = Vector2(-500, 70)
	_toast.size = Vector2(1000, 90)
	_toast.modulate.a = 0.0
	cl.add_child(_toast)

func _label(font: Font, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func toast(text: String) -> void:
	_toast.text = text
	_toast_t = 3.5

func _process(delta: float) -> void:
	_toast_t -= delta
	_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
	var lp := troop.leader.global_position
	for a in IslandLayout.AMBUSHES:
		var p: Vector3 = a[1]
		if not _seen.has(a[0]) and Vector2(lp.x, lp.z).distance_to(Vector2(p.x, p.z)) < 4.0:
			_seen[a[0]] = true   # each ambush happens once
			toast("Hinterhalt · %s\n(der Kampf kommt in Schritt 2)" % a[0])
	var bf := IslandLayout.BIG_FIGHT
	if not _seen.has("big") and Vector2(lp.x, lp.z).distance_to(Vector2(bf.x, bf.z)) < 7.0:
		_seen["big"] = true
		toast("Der große Kampf\n(kommt in Schritt 3)")
	var g := IslandLayout.GOAL
	if not _arrived and Vector2(lp.x, lp.z).distance_to(Vector2(g.x, g.z)) < 4.0:
		_arrived = true
		toast("Ziel erreicht – Level 1 geschafft")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mode_1"):
		troop.mode = Troop.Mode.FORMATION
	elif event.is_action_pressed("mode_2"):
		troop.mode = Troop.Mode.NET
	elif event.is_action_pressed("mode_3"):
		troop.mode = Troop.Mode.SWARM
	elif event.is_action_pressed("cycle_shape"):
		troop.cycle_shape()
	elif event.is_action_pressed("regroup"):
		troop.regroup()
	elif event.is_action_pressed("back"):
		get_tree().change_scene_to_file("res://prototypes/launcher/launcher.tscn")
