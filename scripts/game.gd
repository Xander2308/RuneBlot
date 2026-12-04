extends Node3D
## Rune Blót – ein Kampf, ein Weg.
## In Odins Höhle wählt man sechs Würfel. Durch die Wolken geht es hinab ins Heimatdorf, wo der Trupp
## aus acht Leuten zusammengestellt wird. Dann führt man ihn frei über die Karte (WASD) zum Dorf der
## Sachsen: sichtbare Trupps, Hinterhalte, Heilbrunnen und am Ende der Jarl in drei Phasen.
## Odin greift mit zwölf Würfen ein. Was einen erwartet, lernt man durch Versuchen.

enum S { HUB, DIVE, VILLAGE, MARCH, VICTORY, DEFEAT }

# Würfelarten: Form (Die.KINDS), Gewicht, Name, Wirkung, Farbe
const DICE := {
	"hammer": {"shape": "d6", "weight": "heavy", "name": "Hammer", "text": "Schwer. Druckwelle schleudert Feinde fort. Wasser tötet.", "color": Color("c4ccd6")},
	"kraft": {"shape": "d8", "weight": "medium", "name": "Kraftrune", "text": "Kreis: wer darin steht, schlägt härter", "color": Color("e0685a")},
	"schild": {"shape": "d8", "weight": "medium", "name": "Schildrune", "text": "Kreis: wer ihn betritt, erhält einen Schild", "color": Color("5fd0c4")},
	"heil": {"shape": "d6", "weight": "light", "name": "Heilrune", "text": "Kreis: deine Leute darin heilen", "color": Color("8fd36a")},
	"horn": {"shape": "d6", "weight": "medium", "name": "Horn", "text": "Deine Leute im Umkreis schlagen und laufen schneller", "color": Color("f0c46a")},
	"fluch": {"shape": "bone", "weight": "light", "name": "Fluchknochen", "text": "Verfluchter Boden: Feinde darin verlieren Leben", "color": Color("efe6d2")},
	"furcht": {"shape": "d4", "weight": "light", "name": "Furchtstein", "text": "Feinde im Umkreis fliehen und sind dabei verwundbar", "color": Color("a493ea")},
	"sog": {"shape": "lode", "weight": "heavy", "name": "Sogstein", "text": "Schwer. Zieht alle Würfel in der Nähe zu sich", "color": Color("6b7cff")},
}
const DICE_ORDER := ["hammer", "kraft", "schild", "heil", "horn", "fluch", "furcht", "sog"]
const DICE_PICK := 6
const THROWS := 12
const PARTY := 8
const SAVE_PATH := "user://runeblot_save2.json"
# Die Klassen und ihre Häuser im Dorf
const CLASSES := {
	"warrior": {"name": "Krieger", "house": "Schmiede", "text": "Der Schmied und seine Gesellen halten die Linie.", "base": {"hp": 2, "atk": 1, "spd": 0},
		"weapons": [["Axt und Rundschild", "ausgewogen"], ["Zweihandaxt", "ein Viertel mehr Schaden, 4 Leben weniger"]]},
	"spearman": {"name": "Speerträger", "house": "Langhaus", "text": "Stechen aus der zweiten Reihe.", "base": {"hp": 1, "atk": 1, "spd": 1},
		"weapons": [["Speer", "ausgewogen"], ["Langspeer", "mehr Reichweite, etwas langsamer"]]},
	"archer": {"name": "Bogenschütze", "house": "Jagdhütte", "text": "Treffen aus der Ferne, halten wenig aus.", "base": {"hp": 0, "atk": 2, "spd": 1},
		"weapons": [["Jagdbogen", "ausgewogen"], ["Langbogen", "viel mehr Reichweite, langsamer"]]},
	"mage": {"name": "Runenkundiger", "house": "Hütte der Seherin", "text": "Seltene, harte Blitze.", "base": {"hp": 0, "atk": 3, "spd": 0},
		"weapons": [["Runenstab", "ausgewogen"], ["Blitzstab", "1 Schaden mehr, langsamer"]]},
}
const CLASS_ORDER := ["warrior", "spearman", "archer", "mage"]
const ATTRS := [["hp", "Leben", "+4 Leben"], ["atk", "Angriff", "+15 % Schaden"], ["spd", "Tempo", "schlägt 8 % schneller"]]
const ZONE_R := 1.3
const TEAM_COLORS := [Color("f3ead2"), Color("d2362b")]
const UNIT_NAMES := {"warrior": "Krieger", "spearman": "Speer", "archer": "Bogen", "mage": "Magier"}
const DISC_SEGMENTS := {"warrior": 24, "spearman": 3, "archer": 4, "mage": 6}
const GOLD := Color("f0c46a")
const BONE := Color("f2ecdf")
const BLOOD := Color("9c1f1a")

static var quick := false # nach einer Niederlage direkt zurück ins Dorf

var state := S.HUB
var env: Environment
var hall: OdinHall
var map: BattleMap
var cam: Camera3D

# Fortschritt (gespeichert)
var wins := 0
var best := 0 # so viele Trupps wurden in einem Versuch schon besiegt
var tries := 0
var level := 0
var picked: Array = ["hammer", "kraft", "schild", "heil", "horn", "fluch"]
var counts := {"warrior": 3, "spearman": 2, "archer": 2, "mage": 1}
var attrs := {"warrior": {"hp": 0, "atk": 0, "spd": 0}, "spearman": {"hp": 0, "atk": 0, "spd": 0},
	"archer": {"hp": 0, "atk": 0, "spd": 0}, "mage": {"hp": 0, "atk": 0, "spd": 0}}
var weapons := {"warrior": 0, "spearman": 0, "archer": 0, "mage": 0}

# Kamera
var cam_map := false
var hub_push := 0.0
var yaw := 0.0
var pitch := -0.82
var dist := 46.0
var dist_target := 46.0
var follow := Vector3.ZERO
var dragging := false
var amb_tint := Color(1, 1, 1)
var shake := 0.0

# Weg, Trupp, Gegner
var path := PackedVector3Array()
var cum := PackedFloat32Array()
var path_len := 0.0
var wave_s: Array[float] = []
var rally := Vector3.ZERO # hierhin führt Odins Rabe den Trupp
var rally_dir := Vector3(1, 0, 0)
var move_to := Vector3.INF # Ziel nach einem Tipp auf den Boden
var raven: Node3D
var groups: Array[Dictionary] = []
var cleared := 0
var threat := false
var kills := 0
var jarl: Unit
var phase := 1
var wells: Array[Dictionary] = []
var trail: Array[Vector3] = [] # Spur des Trupps: Nachzügler laufen ihr nach statt quer durchs Wasser
var nav_t := 0.0
var back_i := -1
var villagers := {}
var focus_class := ""

# Figuren und Würfel
var units: Array[Unit] = []
var dice: Array[Die] = []
var zones: Array[Dictionary] = []
var throws := THROWS
var tray_types: Array = []
var next_mult := 1
var sel_type := "hammer"
var hand_tex: ImageTexture
var zone_tex: ImageTexture
var field_tex: ImageTexture
var cloud_tex: ImageTexture
var bar_shader: Shader
var aim := Vector3.ZERO
var armed := false
var pressing := false
var briefing := false
var hand: MeshInstance3D
var hand_mat: StandardMaterial3D
var reticle: MeshInstance3D
var reticle_mat: StandardMaterial3D
var settle_n := 0
var base_speed := 1.0
var clouds: Array[MeshInstance3D] = []

# Oberfläche und Klang
var touch := false
var ui_s := 1.0
var font_title: Font
var font_text: Font
var font_bold: Font
var ui_layer: CanvasLayer
var ui_title: Control
var ui_sub: Label
var ui_dice: Control
var ui_dice_list: VBoxContainer
var ui_dice_total: Label
var ui_class: PanelContainer
var ui_class_box: VBoxContainer
var ui_prompt: Label
var ui_hud: Control
var ui_wave: Label
var ui_count: Label
var ui_banner: Label
var ui_cloud: TextureRect
var ui_go: Button
var ui_tray: HBoxContainer
var ui_brief: Control
var ui_brief_title: Label
var ui_brief_a: Label
var ui_brief_b: Label
var ui_dim: ColorRect
var ui_turn: Label
var clicks: Array[AudioStreamWAV] = []
var players: Array[AudioStreamPlayer] = []
var t := 0.0

# Testhilfen (Kommandozeile)
var auto := false
var auto_t := 0.0
var wins_override := -1
var hold_aim := false
var hold_brief := false
var hold_class := ""
var state_count := {}
var verbose := false
var quit_at_end := false
var cam_fix := Vector3.INF # Prüfbilder: feste Kamera (x, z, Abstand)
var dbg_t := 0.0


func _ready() -> void:
	randomize()
	Unit.corpses.clear()
	Engine.time_scale = 1.0
	env = Environment.new()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# Die Höhle liegt weit weg von der Welt; in ihrer Schale steht nur eine Miniatur
	hall = OdinHall.new()
	hall.position = Vector3(0, 0, -3000)
	add_child(hall)
	hall.build()
	hall.setup_environment(env)
	map = BattleMap.new()
	map.water_r = 46.0
	add_child(map)
	map.build()
	if map.sun:
		map.sun.light_volumetric_fog_energy = 0.0
	_prepare_path()
	_build_camera()
	_build_sound()
	hand_tex = _make_hand_texture()
	cloud_tex = _make_cloud_texture()
	var zi := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	zi.fill(Color(0, 0, 0, 0))
	_ring(zi, Vector2(64, 64), 58.0, 2.2)
	zone_tex = _white(ImageTexture.create_from_image(zi))
	var fi := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for x in 128:
		for y in 128:
			var r := Vector2(x - 63.5, y - 63.5).length() / 64.0
			fi.set_pixel(x, y, Color(1, 1, 1, clampf((0.93 - r) * 14.0, 0.0, 1.0)))
	field_tex = ImageTexture.create_from_image(fi)
	_build_hand()
	_build_reticle()
	_read_args()
	_build_ui()
	_load_progress()
	_build_village()
	_build_bowl_clouds()
	if quick:
		# Nach einer Niederlage: ohne Umweg über die Höhle zurück ins Dorf
		quick = false
		cam_map = true
		dist = 34.0
		dist_target = 34.0
		follow = _village_center()
		_update_camera(1.0)
		_set_state(S.VILLAGE)
	else:
		_set_state(S.HUB)


# ---------------------------------------------------------------- Fortschritt

func _points_total() -> int:
	## Punkte zum Verteilen: wer weiter kommt, wird stärker
	return 3 + best + wins * 2


func _points_spent() -> int:
	var n := 0
	for c: String in CLASS_ORDER:
		for a: Array in ATTRS:
			n += int(attrs[c][a[0]])
	return n


func _party_total() -> int:
	var n := 0
	for c: String in CLASS_ORDER:
		n += int(counts[c])
	return n


func _load_progress() -> void:
	if wins_override >= 0:
		wins = wins_override
		best = mini(6, wins_override * 3)
	elif FileAccess.file_exists(SAVE_PATH):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if data is Dictionary:
			var d: Dictionary = data
			wins = int(d.get("wins", 0))
			best = int(d.get("best", 0))
			tries = int(d.get("tries", 0))
			var p: Array = d.get("picked", picked)
			if p.size() == DICE_PICK:
				picked = p
			for c: String in CLASS_ORDER:
				counts[c] = int((d.get("counts", counts) as Dictionary).get(c, counts[c]))
				weapons[c] = int((d.get("weapons", weapons) as Dictionary).get(c, 0))
				var a: Dictionary = (d.get("attrs", attrs) as Dictionary).get(c, attrs[c])
				for k: String in ["hp", "atk", "spd"]:
					attrs[c][k] = int(a.get(k, 0))
	level = mini(wins, 6)
	hall.set_herbs([])
	_refresh_dice_ui()


func _save_progress() -> void:
	if wins_override >= 0:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"wins": wins, "best": best, "tries": tries, "picked": picked, "counts": counts, "attrs": attrs, "weapons": weapons}))


# ---------------------------------------------------------------- Ablauf

func _allies() -> Array[Unit]:
	return units.filter(func(u: Unit) -> bool: return u.alive and u.team == 0)


func _foes() -> Array[Unit]:
	return units.filter(func(u: Unit) -> bool: return u.alive and u.team == 1 and u.awake)


func _set_state(s: int) -> void:
	state = s
	state_count[S.keys()[s]] = true
	if verbose:
		print("STATE ", S.keys()[s], " allies=", _allies().size(), " kills=", kills, " throws=", throws, " cleared=", cleared, " t=", snappedf(t, 0.1))
	if s != S.MARCH:
		briefing = false
		if ui_brief:
			ui_brief.visible = false
		_disarm()
	ui_title.visible = s == S.HUB
	ui_dice.visible = s == S.HUB
	ui_class.visible = s == S.VILLAGE and focus_class != ""
	ui_hud.visible = s in [S.VILLAGE, S.MARCH, S.VICTORY, S.DEFEAT]
	ui_tray.visible = s == S.MARCH
	ui_go.visible = s in [S.VILLAGE, S.VICTORY, S.DEFEAT]
	ui_prompt.visible = s in [S.HUB, S.VILLAGE, S.MARCH]
	for k: String in villagers.keys():
		(villagers[k].node as Node3D).visible = s == S.VILLAGE or s == S.HUB or s == S.DIVE
	_refresh_hud()
	if s in [S.VICTORY, S.DEFEAT] and quit_at_end:
		print("RESULT ", S.keys()[s], " allies_left=", _allies().size(), " throws_left=", throws, " kills=", kills, " cleared=", cleared, " phase=", phase, " t=", snappedf(t, 0.1))
		get_tree().quit()


func _refresh_hud() -> void:
	match state:
		S.HUB:
			ui_prompt.text = "Klicke auf die Schale" if picked.size() == DICE_PICK else "Wähle %d Würfel" % DICE_PICK
		S.VILLAGE:
			ui_wave.text = "DAS HEIMATDORF"
			ui_count.text = "%d von %d im Trupp   ·   %d Punkte frei" % [_party_total(), PARTY, _points_total() - _points_spent()]
			ui_go.text = "AUFBRUCH" if focus_class == "" else "ZURÜCK INS DORF"
			ui_go.disabled = focus_class == "" and _party_total() != PARTY
			ui_go.modulate.a = 0.45 if ui_go.disabled else 1.0
			if focus_class != "":
				ui_prompt.text = ""
			elif _party_total() != PARTY:
				ui_prompt.text = "Der Trupp braucht genau %d Leute" % PARTY
			else:
				ui_prompt.text = "Tippe auf eine Figur, um ihre Klasse auszurüsten"
		S.MARCH:
			ui_count.text = "%d Krieger   ·   %d Würfe%s" % [_allies().size(), throws, "   ·   nächster zählt doppelt" if next_mult > 1 else ""]
			if armed:
				ui_prompt.text = "%s: %s  ·  %s" % [DICE[sel_type].name, DICE[sel_type].text, "Tippe auf das Ziel" if touch else "Klick wirft, Rechtsklick legt zurück"]
			elif throws <= 0:
				ui_prompt.text = "Odins Würfe sind verbraucht"
			elif cleared == 0 and tries <= 1:
				ui_prompt.text = "Tippe auf den Boden, um den Trupp zu führen  ·  Würfel antippen hält die Zeit an" if touch else "WASD führt den Trupp  ·  Tasten 1 bis 6 wählen einen Würfel, die Maus zielt und wirft"
			else:
				ui_prompt.text = ""
		S.VICTORY:
			ui_go.text = "ZURÜCK ZUR HÖHLE"
			ui_go.disabled = false
			ui_go.modulate.a = 1.0
		S.DEFEAT:
			ui_go.text = "NOCH EINMAL"
			ui_go.disabled = false
			ui_go.modulate.a = 1.0


func _press() -> void:
	match state:
		S.HUB:
			_start_dive()
		S.VILLAGE:
			if focus_class != "":
				_focus("")
			elif _party_total() == PARTY:
				_start_raid()
		S.VICTORY:
			get_tree().reload_current_scene()
		S.DEFEAT:
			quick = true
			get_tree().reload_current_scene()


# ---------------------------------------------------------------- Durch die Wolken

func _make_cloud_texture() -> ImageTexture:
	## Weiche Wolke aus vielen überlagerten Flecken; unten etwas dunkler, damit sie Körper hat
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var blobs: Array = []
	for i in 22:
		var a := randf() * TAU
		var r := sqrt(randf()) * 0.3
		blobs.append([0.5 + cos(a) * r * 1.25, 0.52 + sin(a) * r * 0.75, randf_range(0.1, 0.22)])
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var d := 0.0
			for b: Array in blobs:
				var q := 1.0 - Vector2(u - float(b[0]), v - float(b[1])).length() / float(b[2])
				if q > 0.0:
					d += q * q
			var alpha := clampf(d * 1.3 - 0.12, 0.0, 1.0)
			var shade := lerpf(1.0, 0.72, clampf((v - 0.42) * 2.2, 0.0, 1.0))
			img.set_pixel(x, y, Color(shade, shade * 1.01, shade * 1.05, alpha))
	img.resize(256, 256, Image.INTERPOLATE_CUBIC)
	return ImageTexture.create_from_image(img)


func _cloud(pos: Vector3, size: float, alpha: float, layer := 1) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size * 0.62)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = cloud_tex
	m.albedo_color = Color(1, 1, 1, alpha)
	m.disable_receive_shadows = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = layer
	add_child(mi)
	mi.global_position = pos
	return mi


func _build_bowl_clouds() -> void:
	## Über der Schale ziehen kleine Wolken: durch eine davon fällt man in die Welt
	var c := hall.bowl_center()
	var r := c.distance_to(hall.bowl_rim_point())
	for i in 7:
		var a := TAU * i / 7.0 + randf() * 0.5
		var cl := _cloud(c + Vector3(cos(a) * r * randf_range(0.15, 0.6), r * randf_range(0.16, 0.3), sin(a) * r * randf_range(0.15, 0.6)), r * randf_range(0.35, 0.6), 0.5, 2)
		cl.set_meta("orbit", [c, a, r * randf_range(0.15, 0.6), randf_range(0.03, 0.07)])
		clouds.append(cl)


func _start_dive() -> void:
	if picked.size() != DICE_PICK or state != S.HUB:
		return
	_save_progress()
	_set_state(S.DIVE)
	hall.hover_target = 1.0
	_sound(3, 0.7, 0.5)
	# Sturz in die Schale: die Wolke über der Miniatur wächst, bis sie das Bild füllt
	ui_cloud.visible = true
	ui_cloud.modulate.a = 0.0
	ui_cloud.scale = Vector2.ONE
	var tw := create_tween()
	tw.tween_property(self, "hub_push", 1.0, 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ui_cloud, "modulate:a", 1.0, 0.55).set_delay(1.1)
	tw.parallel().tween_property(ui_cloud, "scale", Vector2(1.9, 1.9), 1.7).set_ease(Tween.EASE_IN)
	await tw.finished
	# Schnitt mitten in der Wolke: jetzt fällt die Kamera über der Insel durch die Wolkendecke
	cam_map = true
	follow = _village_center()
	dist = 150.0
	dist_target = 150.0
	pitch = -1.15
	_update_camera(1.0)
	var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir).normalized()
	var sky: Array[MeshInstance3D] = []
	for i in 26:
		var along := randf_range(52.0, 142.0)
		var off := side * randf_range(-15.0, 15.0) + up * randf_range(-8.0, 8.0)
		if i < 9:
			off *= 0.2
		sky.append(_cloud(follow + dir * along + off, randf_range(20.0, 38.0), 0.92))
	var out := create_tween()
	out.tween_property(ui_cloud, "modulate:a", 0.0, 0.9)
	out.parallel().tween_property(ui_cloud, "scale", Vector2(3.2, 3.2), 0.9).set_ease(Tween.EASE_OUT)
	out.parallel().tween_property(self, "pitch", -0.82, 3.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	out.parallel().tween_property(self, "dist", 34.0, 3.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	out.parallel().tween_property(self, "dist_target", 34.0, 3.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_sound(2, 0.5, 0.4)
	await get_tree().create_timer(3.5).timeout
	ui_cloud.visible = false
	for cl in sky:
		cl.queue_free()
	_set_state(S.VILLAGE)


# ---------------------------------------------------------------- Das Heimatdorf

func _free_spot(s: float, across: float) -> Vector3:
	## Begehbarer Punkt neben dem Weg; rückt näher an den Weg, wenn dort etwas im Weg steht
	var a := across
	for i in 8:
		var p := _at(s, a)
		if map.is_walkable(p.x, p.z):
			return p
		a *= 0.75
	return _at(s, 0.0)


func _village_center() -> Vector3:
	return _ground(Vector3(map.town_a.x, 0, map.town_a.y + 0.6))


func _build_village() -> void:
	## Vor jedem Haus steht, wer dort arbeitet: die vier Klassen des Dorfes
	var spots := [Vector2(-0.78, -0.42), Vector2(0.78, -0.5), Vector2(0.85, 0.7), Vector2(-0.72, 0.75)]
	for i in CLASS_ORDER.size():
		var c: String = CLASS_ORDER[i]
		var sp: Vector2 = spots[i]
		var pos := _ground(Vector3(map.town_a.x + sp.x, 0, map.town_a.y + sp.y))
		var node := Node3D.new()
		add_child(node)
		node.global_position = pos
		var model := CharFactory.make(c)
		model.scale = Vector3.ONE * 0.95
		node.add_child(model)
		var to_road := Vector3(map.town_a.x, 0, map.town_a.y + 3.0) - pos
		node.rotation.y = atan2(to_road.x, to_road.z)
		var anim: AnimationPlayer = model.get_node_or_null("Anim")
		if anim and anim.has_animation("idle"):
			anim.play("idle")
		var sign := Label3D.new()
		sign.font = font_bold
		sign.font_size = 44
		sign.pixel_size = 0.0045
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.no_depth_test = true
		sign.modulate = BONE
		sign.outline_modulate = Color(0, 0, 0, 0.85)
		sign.outline_size = 12
		sign.position.y = 1.45
		node.add_child(sign)
		villagers[c] = {"node": node, "sign": sign, "pos": pos}
	_refresh_village()


func _refresh_village() -> void:
	for c: String in CLASS_ORDER:
		var info: Dictionary = CLASSES[c]
		(villagers[c].sign as Label3D).text = "%s\n%s  ×%d" % [info.house, info.name, int(counts[c])]
		(villagers[c].sign as Label3D).visible = focus_class == ""
	_refresh_hud()


func _focus(c: String) -> void:
	## Kamera fährt an das Haus heran, daneben erscheinen die Werte der Klasse
	focus_class = c
	dist_target = 17.0 if c != "" else 34.0
	_sound(0, 0.4, 1.1)
	ui_class.visible = c != "" and state == S.VILLAGE
	if c != "":
		_build_class_panel()
	_refresh_village()


func _change_count(c: String, d: int) -> void:
	var n := int(counts[c]) + d
	if n < 0 or n > PARTY or (d > 0 and _party_total() >= PARTY):
		return
	counts[c] = n
	_sound(0, 0.3, 1.2 if d > 0 else 0.9)
	_build_class_panel()
	_refresh_village()


func _change_attr(c: String, k: String, d: int) -> void:
	var n := int(attrs[c][k]) + d
	if n < 0 or n > 5 or (d > 0 and _points_spent() >= _points_total()):
		return
	attrs[c][k] = n
	_sound(0, 0.3, 1.2 if d > 0 else 0.9)
	_build_class_panel()
	_refresh_hud()


func _change_weapon(c: String, i: int) -> void:
	weapons[c] = i
	_sound(0, 0.3, 1.0)
	_build_class_panel()


func _pips(filled: int, extra: int) -> String:
	return "●".repeat(filled) + "◆".repeat(extra) + "○".repeat(maxi(0, 8 - filled - extra))


func _build_class_panel() -> void:
	for ch in ui_class_box.get_children():
		ch.queue_free()
	var c := focus_class
	if c == "":
		return
	var info: Dictionary = CLASSES[c]
	var head := _label(String(info.house).to_upper(), font_title, int(24 * ui_s), GOLD)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ui_class_box.add_child(head)
	var sub := _label("%s  ·  %s" % [info.name, info.text], font_text, int(18 * ui_s), BONE)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui_class_box.add_child(sub)
	# Wie viele ziehen mit
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	ui_class_box.add_child(row)
	var cl := _label("Im Trupp", font_bold, int(19 * ui_s), BONE)
	cl.custom_minimum_size = Vector2(int(150 * ui_s), 0)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(cl)
	var minus := _panel_button("−", int(44 * ui_s))
	minus.pressed.connect(_change_count.bind(c, -1))
	row.add_child(minus)
	var cn := _label("%d" % int(counts[c]), font_title, int(24 * ui_s), GOLD)
	cn.custom_minimum_size = Vector2(int(50 * ui_s), 0)
	row.add_child(cn)
	var plus := _panel_button("+", int(44 * ui_s))
	plus.pressed.connect(_change_count.bind(c, 1))
	row.add_child(plus)
	var tot := _label("%d von %d" % [_party_total(), PARTY], font_text, int(17 * ui_s), Color("b9b2a3"))
	row.add_child(tot)
	# Werte: die Richtung der Klasse ist vorgegeben (●), eigene Punkte verstärken sie (◆)
	var free := _points_total() - _points_spent()
	var ph := _label("Werte  ·  %d Punkte frei" % free, font_bold, int(19 * ui_s), BONE)
	ph.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ui_class_box.add_child(ph)
	for a: Array in ATTRS:
		var ar := HBoxContainer.new()
		ar.add_theme_constant_override("separation", 12)
		ui_class_box.add_child(ar)
		var an := _label(a[1], font_text, int(18 * ui_s), BONE)
		an.custom_minimum_size = Vector2(int(90 * ui_s), 0)
		an.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		ar.add_child(an)
		var pp := _label(_pips(int(info.base[a[0]]) + 1, int(attrs[c][a[0]])), font_text, int(18 * ui_s), GOLD)
		pp.custom_minimum_size = Vector2(int(150 * ui_s), 0)
		pp.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		ar.add_child(pp)
		var am := _panel_button("−", int(40 * ui_s))
		am.pressed.connect(_change_attr.bind(c, a[0], -1))
		ar.add_child(am)
		var ap := _panel_button("+", int(40 * ui_s))
		ap.pressed.connect(_change_attr.bind(c, a[0], 1))
		ar.add_child(ap)
		var ad := _label(a[2], font_text, int(15 * ui_s), Color("b9b2a3"))
		ar.add_child(ad)
	# Waffe
	var wh := _label("Waffe", font_bold, int(19 * ui_s), BONE)
	wh.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ui_class_box.add_child(wh)
	var wl: Array = info.weapons
	for i in wl.size():
		var on := int(weapons[c]) == i
		var wb := _panel_button("%s  ·  %s" % [wl[i][0], wl[i][1]], int(420 * ui_s))
		wb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		wb.add_theme_font_size_override("font_size", int(17 * ui_s))
		wb.add_theme_color_override("font_color", GOLD if on else Color("cfc7b6"))
		wb.pressed.connect(_change_weapon.bind(c, i))
		ui_class_box.add_child(wb)


func _villager_at(screen: Vector2) -> String:
	var best_c := ""
	var best_d := 90.0 * ui_s
	for c: String in CLASS_ORDER:
		var p: Vector3 = villagers[c].pos
		var d := cam.unproject_position(p + Vector3(0, 0.6, 0)).distance_to(screen)
		if d < best_d:
			best_d = d
			best_c = c
	return best_c


# ---------------------------------------------------------------- Der Raubzug

func _start_raid() -> void:
	focus_class = ""
	tries += 1
	_save_progress()
	throws = THROWS
	tray_types = picked.duplicate()
	sel_type = tray_types[0]
	next_mult = 1
	_spawn_party()
	_spawn_world()
	dist_target = 40.0
	_refresh_tray()
	ui_wave.text = "ZUM DORF DER SACHSEN"
	_sound(3, 0.8, 0.7)
	_set_state(S.MARCH)
	if tries <= 1 and not auto:
		if touch:
			_brief("So führt Odin", "Ein Tipp auf den Boden führt den Trupp. Deine Leute kämpfen von selbst.", "Tippe unten auf einen Würfel: die Zeit steht still. Tippe dann auf das Ziel. Du hast %d Würfe." % THROWS)
		else:
			_brief("So führt Odin", "WASD führt den ganzen Trupp. Deine Leute kämpfen von selbst.", "Die Würfel sind davon getrennt: Tasten 1 bis 6 wählen, die Maus zielt, ein Klick wirft. Du hast %d Würfe." % THROWS)


func _spawn_party() -> void:
	rally = _ground(_path_pos(3.0))
	rally_dir = _path_dir(3.0)
	var n := 0
	# Nahkämpfer vorn, Fernkämpfer hinten
	for c: String in CLASS_ORDER:
		for i in int(counts[c]):
			var u := _spawn(c, 0, _slot_pos(n), atan2(rally_dir.x, rally_dir.z))
			u.set_meta("slot", n)
			var base: Dictionary = CLASSES[c].base
			var hp_pts := int(base.hp) + int(attrs[c].hp)
			var atk_pts := int(base.atk) + int(attrs[c].atk)
			var spd_pts := int(base.spd) + int(attrs[c].spd)
			u.max_hp += hp_pts * 4
			u.set_meta("mult", 1.0 + atk_pts * 0.15)
			u.base_cd *= pow(0.92, spd_pts)
			if int(weapons[c]) == 1:
				match c:
					"warrior":
						u.set_meta("mult", float(u.get_meta("mult")) * 1.25)
						u.max_hp -= 4
					"spearman":
						u.reach += 0.3
						u.base_cd *= 1.1
					"archer":
						u.reach += 1.5
						u.base_cd *= 1.15
					"mage":
						u.atk += 1
						u.base_cd *= 1.2
			u.cd = u.base_cd
			u.hp = u.max_hp
			u.leash = 3.0
			u.post = u.position
			u.set_mode("fight")
			n += 1
	# Odins Rabe zeigt, wohin der Trupp geführt wird
	raven = Node3D.new()
	add_child(raven)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.2
	tm.outer_radius = 0.26
	tm.rings = 24
	tm.ring_segments = 5
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(1.6, 1.3, 0.7)
	ring.material_override = rm
	ring.scale = Vector3(1, 0.3, 1)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raven.add_child(ring)
	raven.global_position = rally + Vector3(0, 0.1, 0)
	raven.visible = false


func _line_free(a: Vector3, b: Vector3, fine := 0.12) -> bool:
	## Ist der gerade Weg begehbar (kein Wasser, kein Zaun, kein Fels)?
	var d := Vector2(b.x - a.x, b.z - a.z)
	var n := maxi(1, int(ceil(d.length() / fine)))
	for i in range(1, n + 1):
		var q := Vector2(a.x, a.z) + d * (float(i) / n)
		if not map.is_walkable(q.x, q.y):
			return false
	return true


func _trail_point(from: Vector3) -> Vector3:
	## Der vorderste Punkt der Truppspur, den man von hier auf geradem Weg erreicht
	var best := trail.size() - 1
	var bd := 1e9
	for i in range(trail.size() - 1, -1, -2):
		var d := Vector2(trail[i].x - from.x, trail[i].z - from.z).length()
		if d < bd:
			bd = d
			best = i
		if d < 7.0 and _line_free(from, trail[i]):
			return trail[i]
	return trail[best] if not trail.is_empty() else rally


func _slot_pos(i: int) -> Vector3:
	## Aufstellung um den Führungspunkt: Dreierreihen hinter der Spitze
	var row := i / 3
	var col := i % 3 - 1
	var side := Vector3(-rally_dir.z, 0, rally_dir.x)
	var p := rally - rally_dir * (0.35 + row * 0.6) + side * col * 0.55
	if map.is_walkable(p.x, p.z):
		return _ground(p)
	return _ground(rally)


func _group(id: String, title: String, s: float, across: float, drop: String, ambush: bool) -> Dictionary:
	var g := {"id": id, "title": title, "pos": _free_spot(s, across), "members": [], "drop": drop, "ambush": ambush, "awake": false, "done": false, "spawned": not ambush}
	groups.append(g)
	return g


func _add(g: Dictionary, kind: String, s: float, across: float, sleeping := true) -> Unit:
	var p := _free_spot(s, across)
	var c: Vector3 = g.pos
	var face := atan2(rally.x - p.x, rally.z - p.z)
	var u := _foe(kind, p, face, 0.9 if sleeping else 0.0, not sleeping)
	(g.members as Array).append(u)
	if c == Vector3.ZERO:
		g.pos = p
	return u


func _spawn_world() -> void:
	## Der feste Ablauf der Karte: sichtbare Trupps, Hinterhalte, Brunnen, der Jarl.
	## Er ist jedes Mal gleich: man lernt ihn kennen und versucht es besser.
	var fs := _path_s_of(Vector3(map.arena.x, 0, map.arena.y)) # Mitte des Schlachtfelds
	var bs := _path_s_of(Vector3(-map.BRIDGE_HALF - 0.4, 0, map.BRIDGE_Z)) # Anfang der Brücke
	var g := _group("field", "Sachsen auf dem Schlachtfeld", fs + 0.4, 0.0, "throws", false)
	for a: float in [-1.5, -0.75, 0.0, 0.75, 1.5]:
		_add(g, "saxon", fs + 0.6 + absf(a) * 0.2, a)
	_group("ambush1", "Hinterhalt an der Palisade", fs + 2.6, 0.0, "mult", true)
	g = _group("wall", "Schildwall auf der Brücke", bs + 1.4, 0.0, "throws", false)
	for row in 2:
		for a: float in [-0.42, 0.42]:
			_add(g, "saxon", bs + 0.9 + row * 0.7, a)
	_add(g, "brute", bs + 2.8, 0.0)
	_add(g, "saxon", bs + 3.6, -0.4)
	_add(g, "saxon", bs + 3.6, 0.4)
	_group("ambush2", "Hinterhalt am Ufer", bs + 6.2, 0.0, "die", true)
	g = _group("guard", "Wache vor dem Dorf", bs + 10.4, 0.0, "mult", false)
	for a: float in [-1.0, -0.35, 0.35, 1.0]:
		_add(g, "saxon", bs + 10.2, a)
	_add(g, "brute", bs + 11.0, -0.5)
	_add(g, "brute", bs + 11.0, 0.5)
	g = _group("boss", "Jarl Æthelred", path_len - 0.6, -0.8, "", false)
	jarl = _add(g, "brute", path_len - 0.4, -1.0)
	jarl.base_scale *= 1.35
	jarl.max_hp = 230 + level * 30
	jarl.hp = jarl.max_hp
	jarl.floor_hp = int(jarl.max_hp * 0.5)
	jarl.atk = 6
	for a: float in [-1.8, -0.9, 0.0, 0.9]:
		_add(g, "saxon", path_len - 1.3, a - 0.6)
	# Heilbrunnen (die Brunnen selbst stehen auf der Karte)
	for p: Vector3 in map.well_spots:
		var glow := _mark(field_tex, 1.5, Color(0.5, 1.3, 1.0), p, 0.08)
		_fade(glow, 0.22, 0.5)
		var sign := Label3D.new()
		sign.text = "Heilbrunnen"
		sign.font = font_bold
		sign.font_size = 34
		sign.pixel_size = 0.004
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.modulate = Color("9fe8d0")
		sign.outline_modulate = Color(0, 0, 0, 0.8)
		sign.outline_size = 10
		add_child(sign)
		sign.global_position = p + Vector3(0, 1.35, 0)
		wells.append({"pos": p, "left": 80.0, "glow": glow, "sign": sign, "acc": 0.0})


func _spring_ambush(g: Dictionary) -> void:
	g.spawned = true
	g.awake = true
	var c: Vector3 = g.pos
	var s := _path_s_of(c)
	_brief(g.title, "Sachsen brechen aus dem Versteck." if g.id == "ambush1" else "Sie haben am Ufer gewartet. Einige kommen von hinten.", "Du kennst die Stelle jetzt. Beim nächsten Mal bist du vorbereitet.")
	_sound(3, 0.9, 0.6)
	shake = maxf(shake, 0.3)
	if g.id == "ambush1":
		for k in 4 + level / 2:
			_pop_in(_add(g, "saxon", s + randf_range(-0.6, 0.9), randf_range(2.4, 3.2), false))
		for k in 4 + (level + 1) / 2:
			_pop_in(_add(g, "saxon", s + randf_range(-0.6, 0.9), randf_range(-2.0, -1.5), false))
	else:
		for k in 5 + level / 2:
			_pop_in(_add(g, "saxon", s + randf_range(0.2, 1.4), randf_range(1.6, 2.6), false))
		for k in 2:
			_pop_in(_add(g, "saxon", s - 2.4, randf_range(-0.6, 0.6), false))
		_pop_in(_add(g, "brute", s + 1.6, 0.0, false))


func _drop(g: Dictionary) -> void:
	## Jeder besiegte Trupp lässt etwas für Odin zurück
	var c := _centroid(_allies())
	var text := ""
	match String(g.drop):
		"throws":
			throws += 2
			text = "Beute: zwei weitere Würfe"
		"mult":
			next_mult = 2
			throws += 1
			text = "Beute: ein Wurf, der doppelt zählt"
		"die":
			var rest: Array = DICE_ORDER.filter(func(k: String) -> bool: return not tray_types.has(k))
			if not rest.is_empty():
				var k: String = rest.pick_random()
				tray_types.append(k)
				text = "Beute: ein neuer Würfel, %s" % DICE[k].name
			throws += 1
	if text != "":
		_pop(c + Vector3(0, 1.5, 0), text, GOLD, 0.48, 2.4)
		_sound(4, 0.8, 1.2)
		_chips(c + Vector3(0, 0.6, 0), GOLD, 16)
	_refresh_tray()
	_refresh_hud()


func _tick_raid(delta: float) -> void:
	var allies := _allies()
	if allies.is_empty():
		best = maxi(best, cleared)
		_save_progress()
		_banner("Dein Trupp ist gefallen")
		_set_state(S.DEFEAT)
		return
	if jarl != null and not jarl.alive:
		for u in _foes():
			u.flee_t = 99.0
			u.flee_from = rally
		wins += 1
		best = maxi(best, 6)
		_save_progress()
		_banner("Der Jarl ist tot. Das Dorf gehört dir.")
		_sound(4, 0.9, 0.8)
		_set_state(S.VICTORY)
		return
	# Führung: WASD oder Pfeiltasten, sonst das angetippte Ziel
	var mv := Vector3(Input.get_axis("ui_left", "ui_right"), 0, Input.get_axis("ui_up", "ui_down"))
	if Input.is_physical_key_pressed(KEY_A):
		mv.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		mv.x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		mv.z -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		mv.z += 1.0
	if mv.length() > 0.1:
		move_to = Vector3.INF
		mv = mv.normalized().rotated(Vector3.UP, yaw)
	elif move_to != Vector3.INF:
		mv = move_to - rally
		mv.y = 0
		if mv.length() < 0.15:
			move_to = Vector3.INF
			mv = Vector3.ZERO
		else:
			mv = mv.normalized()
	if mv.length() > 0.1:
		var step := mv * 2.1 * delta
		# Kleine Hindernisse umgeht der Trupp von selbst: erst geradeaus, dann immer schräger
		var moved := false
		for ang: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.45, -1.45]:
			var st := step.rotated(Vector3.UP, ang)
			if map.is_walkable(rally.x + st.x, rally.z + st.z):
				rally += st
				moved = true
				break
		if not moved and not auto:
			move_to = Vector3.INF
		rally = _ground(rally)
		rally_dir = rally_dir.lerp(mv, minf(1.0, delta * 6.0)).normalized()
	raven.global_position = rally + Vector3(0, 0.1, 0)
	if trail.is_empty() or rally.distance_to(trail[-1]) > 0.4:
		trail.append(rally)
		if trail.size() > 500:
			trail.pop_front()
	nav_t -= delta
	var renav := nav_t <= 0.0
	if renav:
		nav_t = 0.25
	for u in allies:
		var slot := _slot_pos(u.get_meta("slot"))
		if Vector2(u.position.x - slot.x, u.position.z - slot.z).length() < 1.4:
			u.set_meta("way", Vector3.INF)
			u.post = slot
			continue
		if renav or u.get_meta("way", Vector3.INF) == Vector3.INF:
			u.set_meta("way", slot if _line_free(u.position, slot) else _trail_point(u.position))
		u.post = u.get_meta("way")
	# Trupps erwachen, wenn man ihnen nahe kommt; Hinterhalte springen auf
	for g: Dictionary in groups:
		if g.done:
			continue
		var gp: Vector3 = g.pos
		var d := Vector2(rally.x - gp.x, rally.z - gp.z).length()
		if g.ambush and not g.spawned:
			if d < 2.3:
				_spring_ambush(g)
			continue
		var members: Array = g.members
		var living := 0
		var hurt := false
		for m in members:
			if is_instance_valid(m) and (m as Unit).alive:
				living += 1
				if (m as Unit).awake:
					hurt = true
		if not g.awake and (d < 4.6 or hurt):
			g.awake = true
			if g.id == "boss":
				_brief("Jarl Æthelred", "Der Jarl hält das Dorf. Er kämpft in drei Phasen und wird mit jeder gefährlicher.", "Was jetzt an Würfen übrig ist, muss reichen.")
			else:
				ui_wave.text = String(g.title).to_upper()
				_banner(g.title)
			_sound(3, 0.8, 0.7)
		if g.awake:
			for m in members:
				if is_instance_valid(m) and (m as Unit).alive:
					(m as Unit).awake = true
					(m as Unit).leash = 0.0
		if living == 0 and g.spawned:
			g.done = true
			if g.id != "boss":
				cleared += 1
				best = maxi(best, cleared)
				ui_wave.text = "ZUM DORF DER SACHSEN"
				_drop(g)
	_tick_boss()
	# Heilbrunnen: wer daneben steht, heilt, bis der Brunnen leer ist
	for w: Dictionary in wells:
		if float(w.left) <= 0.0:
			continue
		var wp: Vector3 = w.pos
		w.acc = float(w.acc) + delta
		if float(w.acc) < 0.5:
			continue
		w.acc = 0.0
		for u in allies:
			if u.hp < u.max_hp and Vector2(u.position.x - wp.x, u.position.z - wp.z).length() < 1.6 and float(w.left) > 0.0:
				var h := mini(3, u.max_hp - u.hp)
				u.hp += h
				u.flash = 0.4
				w.left = float(w.left) - h
				_pop(u.position + Vector3(0, 0.9, 0), "+%d" % h, Color("9fe8d0"), 0.24, 0.3)
		if float(w.left) <= 0.0:
			_fade(w.glow, 0.0, 1.0)
			(w.sign as Label3D).text = "Brunnen versiegt"
			(w.sign as Label3D).modulate = Color("8d8f96")
	threat = not _foes().is_empty()


func _tick_boss() -> void:
	## Der Jarl in drei Phasen
	if jarl == null or not jarl.alive or not jarl.awake:
		return
	var f := float(jarl.hp) / jarl.max_hp
	var gate := _free_spot(path_len - 0.5, -0.4)
	if phase == 1 and f < 0.66:
		phase = 2
		jarl.floor_hp = int(jarl.max_hp * 0.2)
		_brief("Zweite Phase: das Horn", "Der Jarl ruft seine Hauskerle aus dem Dorf und hebt den Schild.", "Fluch und Furcht halten die Verstärkung auf.")
		jarl.shield += 30
		for k in 5 + level / 2:
			var u := _foe("saxon", gate + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), 0.0)
			(groups[groups.size() - 1].members as Array).append(u)
			_pop_in(u)
		throws += 1
		shake = maxf(shake, 0.5)
		_sound(3, 1.0, 0.5)
	elif phase == 2 and f < 0.33:
		phase = 3
		jarl.floor_hp = -999
		_brief("Dritte Phase: Blutrausch", "Der Jarl wirft den Schild fort. Er schlägt schneller und härter, zwei Hünen stürmen heran.", "Jetzt alles, was du noch hast.")
		jarl.atk += 3
		jarl.base_cd *= 0.65
		jarl.cd = jarl.base_cd
		jarl.speed *= 1.35
		for k in 2:
			var u := _foe("brute", gate + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), 0.0)
			(groups[groups.size() - 1].members as Array).append(u)
			_pop_in(u)
		throws += 1
		shake = maxf(shake, 0.6)
		_sound(3, 1.0, 0.45)
	_refresh_hud()


func _on_died(u: Unit) -> void:
	if u.has_meta("disc"):
		(u.get_meta("disc") as Node3D).visible = false
	_chips(u.position + Vector3(0, 0.4, 0), BLOOD, 34)
	_chips(u.position + Vector3(0, 0.7, 0), Color("6a100d"), 12)
	_sound(2, 0.8, 0.7)
	shake = maxf(shake, 0.25)
	if map.height_at(u.position.x, u.position.z) > 0.0:
		# Blut und Leiche bleiben liegen
		var b := _mark(field_tex, randf_range(0.34, 0.5), Color("6a100d"), u.position, 0.07)
		_fade(b, 0.78, 0.25)
		Unit.corpses.append(u.position)
	if u.drowned:
		_pop(u.position + Vector3(0, 0.8, 0), "ertrunken", Color("8fc4e8"), 0.4, 1.2)
	if u.team == 1:
		kills += 1
	_refresh_hud()


func _on_hit(u: Unit, target: Unit, dmg: int) -> void:
	_chips(target.position + Vector3(0, 0.45, 0), BLOOD, 9)
	_sound(1 if u.ranged == "" else 0, 0.35, randf_range(0.75, 0.95))
	_pop(target.position + Vector3(randf_range(-0.18, 0.18), 0.85, 0), str(dmg), BONE if target.team == 1 else Color("ff8f7d"), 0.24, 0.25)
	if u.kind == "brute":
		shake = maxf(shake, 0.3)


func _focus_target() -> Vector3:
	if state == S.VILLAGE or state == S.DIVE:
		if focus_class != "":
			var p: Vector3 = villagers[focus_class].pos
			# Die Figur steht links im Bild, rechts ist Platz für ihre Werte
			return p + Vector3(1.05, 0.45, 0).rotated(Vector3.UP, yaw)
		return _village_center()
	if threat:
		var near: Array[Unit] = _foes().filter(func(u: Unit) -> bool: return u.position.distance_to(rally) < 7.0)
		if not near.is_empty():
			return rally.lerp(_centroid(near), 0.35)
	return rally


# ---------------------------------------------------------------- Übernommene Bausteine (Weg, Figuren, Zeichen, Kamera, Klang)

func _prepare_path() -> void:
	path = map.path
	cum.resize(path.size())
	var acc := 0.0
	for i in path.size():
		if i > 0:
			acc += path[i].distance_to(path[i - 1])
		cum[i] = acc
	path_len = acc
	for spot: Vector3 in map.wave_spots:
		wave_s.append(_path_s_of(spot))


func _path_pos(s: float) -> Vector3:
	s = clampf(s, 0.0, path_len)
	var i := cum.bsearch(s)
	i = clampi(i, 1, path.size() - 1)
	var seg := cum[i] - cum[i - 1]
	var k := 0.0 if seg <= 0.0001 else (s - cum[i - 1]) / seg
	return path[i - 1].lerp(path[i], k)


func _path_dir(s: float) -> Vector3:
	var d := _path_pos(s + 0.4) - _path_pos(s - 0.4)
	d.y = 0
	return d.normalized() if d.length() > 0.001 else Vector3.RIGHT


func _path_s_of(p: Vector3) -> float:
	var best := 0
	var bd := 1e9
	for i in path.size():
		var d := Vector2(path[i].x - p.x, path[i].z - p.z).length_squared()
		if d < bd:
			bd = d
			best = i
	return cum[best]


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, maxf(map.height_at(p.x, p.z), 0.0), p.z)


func _spawn(kind: String, team: int, pos: Vector3, face: float) -> Unit:
	var u := Unit.new()
	add_child(u)
	u.setup(kind, team, map)
	u.position = _ground(pos)
	u.facing = face
	u.rotation.y = face
	u.died.connect(_on_died)
	u.hit_landed.connect(_on_hit)
	units.append(u)
	# Standscheibe in Teamfarbe: eigene hell, Feinde rot
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.23 if kind != "brute" else 0.29
	cm.bottom_radius = cm.top_radius
	cm.height = 0.02
	cm.radial_segments = int(DISC_SEGMENTS.get(kind, 24)) # die Form der Scheibe zeigt die Waffengattung
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = TEAM_COLORS[team]
	disc.material_override = dm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position.y = 0.04
	u.add_child(disc)
	u.set_meta("disc", disc)
	# Lebensbalken (im Kampfbereich sichtbar); der helle Streifen darüber zeigt einen Schild
	if bar_shader == null:
		bar_shader = Shader.new()
		bar_shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_test_disabled;
uniform float ratio = 1.0;
uniform float shield = 0.0;
uniform vec3 col : source_color = vec3(0.5, 0.8, 0.4);
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 e = min(UV, 1.0 - UV) * vec2(8.0, 1.0);
	float edge = step(min(e.x, e.y), 0.16);
	vec3 c = mix(vec3(0.06, 0.05, 0.05), col, step(UV.x, ratio));
	if (shield > 0.0 && UV.y < 0.38 && UV.x < shield) { c = vec3(0.75, 0.9, 1.0); }
	ALBEDO = mix(c, vec3(0.02), edge);
	ALPHA = 0.92;
}"""
	var bar := MeshInstance3D.new()
	var bq := QuadMesh.new()
	bq.size = Vector2(0.4, 0.06)
	bar.mesh = bq
	var bm := ShaderMaterial.new()
	bm.shader = bar_shader
	bm.set_shader_parameter("col", Color("8fd36a") if team == 0 else Color("e0483c"))
	bm.render_priority = 5
	bar.material_override = bm
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.position.y = 0.92 if kind != "brute" else 1.1
	bar.visible = false
	u.add_child(bar)
	u.set_meta("bar", bar)
	# Namensschild der eigenen Einheiten, nur während der Aufstellung sichtbar
	if team == 0:
		var tag := Label3D.new()
		tag.text = UNIT_NAMES.get(kind, kind)
		tag.font = font_bold
		tag.font_size = 40
		tag.pixel_size = 0.0045
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.fixed_size = false
		tag.modulate = BONE
		tag.outline_modulate = Color(0, 0, 0, 0.85)
		tag.outline_size = 10
		tag.position.y = 1.18
		tag.visible = false
		u.add_child(tag)
		u.set_meta("tag", tag)
	return u


func _centroid(list: Array[Unit]) -> Vector3:
	if list.is_empty():
		return follow
	var c := Vector3.ZERO
	for u in list:
		c += u.position
	return c / list.size()


func _mark(tex: Texture2D, radius: float, col: Color, pos: Vector3, lift: float) -> MeshInstance3D:
	## Eine Fläche, die sich dem Gelände anschmiegt und eine Textur zeigt (Runenkreis, Kampffeld, Würfelzeichen)
	var n := 18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := _ground(pos)
	var pts: Array[Vector3] = []
	for j in n + 1:
		for i in n + 1:
			var x := lerpf(-radius, radius, float(i) / n)
			var z := lerpf(-radius, radius, float(j) / n)
			var h := maxf(map.height_at(base.x + x, base.z + z), 0.0)
			pts.append(Vector3(x, h - base.y + lift, z))
	for j in n:
		for i in n:
			for k: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				st.set_uv(Vector2(float(k.x) / n, float(k.y) / n))
				st.add_vertex(pts[k.y * (n + 1) + k.x])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.albedo_color = Color(col.r, col.g, col.b, 0.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = base
	add_child(mi)
	return mi


func _fade(mi: MeshInstance3D, alpha: float, secs: float, free := false) -> void:
	var tw := mi.create_tween()
	tw.tween_property(mi.material_override, "albedo_color:a", alpha, secs)
	if free:
		tw.tween_callback(mi.queue_free)


func _clear_dice() -> void:
	for d in dice:
		if is_instance_valid(d):
			d.queue_free()
	dice.clear()


func _num(v: float) -> String:
	return str(snappedf(v, 0.05)).replace(".", ",")


func _ring(img: Image, c: Vector2, r: float, w: float) -> void:
	var steps := int(TAU * r * 1.5)
	for i in steps:
		var a := TAU * i / steps
		_dot(img, c + Vector2(cos(a), sin(a)) * r, w)


func _dot(img: Image, p: Vector2, w: float) -> void:
	for x in range(int(p.x - w - 1), int(p.x + w + 2)):
		for y in range(int(p.y - w - 1), int(p.y + w + 2)):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var al := clampf(w - Vector2(x, y).distance_to(p) + 0.5, 0.0, 1.0)
			if al > img.get_pixel(x, y).a:
				img.set_pixel(x, y, Color(al, al, al, al))


func _white(tex: ImageTexture) -> ImageTexture:
	var img := tex.get_image()
	for x in img.get_width():
		for y in img.get_height():
			img.set_pixel(x, y, Color(1, 1, 1, img.get_pixel(x, y).a))
	return ImageTexture.create_from_image(img)


func _make_hand_texture() -> ImageTexture:
	# Weicher Schattenriss: Handfläche, vier Finger, Daumen und ein langer Unterarm
	var img := Image.create(256, 768, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for a in 40:
		var ang := TAU * a / 40.0
		for rr in range(0, 46, 6):
			_dot(img, Vector2(128, 162) + Vector2(cos(ang) * rr, sin(ang) * rr * 1.15), 8.0)
	var fingers := [[Vector2(96, 134), Vector2(54, 46)], [Vector2(116, 124), Vector2(104, 16)],
		[Vector2(140, 124), Vector2(158, 18)], [Vector2(160, 136), Vector2(208, 54)], [Vector2(94, 176), Vector2(22, 150)]]
	for f: Array in fingers:
		var p1: Vector2 = f[0]
		var p2: Vector2 = f[1]
		for k in 40:
			_dot(img, p1.lerp(p2, k / 39.0), 9.0)
	for k in 60:
		_dot(img, Vector2(128, 196).lerp(Vector2(136, 800), k / 59.0), 24.0)
	# Weichzeichnen über Verkleinern und Vergrößern; die Farbe bleibt weiß, nur die Deckkraft zählt
	img.resize(72, 216, Image.INTERPOLATE_BILINEAR)
	img.resize(256, 768, Image.INTERPOLATE_CUBIC)
	for x in 256:
		for y in 768:
			img.set_pixel(x, y, Color(1, 1, 1, img.get_pixel(x, y).a))
	return ImageTexture.create_from_image(img)


func _chips(pos: Vector3, color: Color, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.7
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.06
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	bm.material = m
	p.mesh = bm
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func _pop(pos: Vector3, text: String, color: Color, size: float, hold: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = font_title
	l.font_size = 96
	l.pixel_size = 0.0055 * size
	l.outline_size = 22
	l.modulate = color
	l.outline_modulate = Color(0.05, 0.06, 0.08, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y + 0.5, hold).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(hold - 0.4)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.4).set_delay(hold - 0.4)
	tw.tween_callback(l.queue_free)


func _banner(text: String) -> void:
	ui_banner.text = text
	var tw := create_tween()
	tw.tween_property(ui_banner, "modulate:a", 1.0, 0.5)
	tw.tween_interval(1.8)
	tw.tween_property(ui_banner, "modulate:a", 0.0, 0.8)


func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 44
	cam.near = 0.5
	cam.far = 700
	var ca := CameraAttributesPractical.new()
	ca.dof_blur_far_enabled = true
	ca.dof_blur_far_distance = 150.0
	ca.dof_blur_far_transition = 140.0
	ca.dof_blur_amount = 0.04
	cam.attributes = ca
	add_child(cam)
	follow = map.start_spot
	_update_camera(1.0)


func _update_camera(k: float) -> void:
	var ca := cam.attributes as CameraAttributesPractical
	if not cam_map:
		# Odins Höhle; beim Start fährt die Kamera auf die Schale zu
		var p := smoothstep(0.0, 1.0, hub_push)
		var target := hall.bowl_center()
		var eye := hall.odin_cam.origin.lerp(target + Vector3(0, 9.0, 6.0), p * 0.8)
		var q := Quaternion(hall.odin_cam.basis).slerp(Quaternion(Basis.looking_at(target - eye, Vector3.UP)), p)
		cam.global_transform = Transform3D(Basis(q), eye)
		cam.fov = lerpf(44.0, 30.0, p)
		env.volumetric_fog_density = 0.0014
		env.ambient_light_color = Color("4a5a7a")
		env.ambient_light_energy = 0.4
		ca.dof_blur_amount = 0.04
		return
	dist = lerpf(dist, dist_target, k * 0.6)
	follow = follow.lerp(_focus_target(), k * 0.5)
	if cam_fix != Vector3.INF:
		follow = _ground(Vector3(cam_fix.x, 0, cam_fix.y))
		dist = cam_fix.z
	var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
	cam.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), follow + dir * dist)
	cam.h_offset = randf_range(-1, 1) * shake * 0.3
	cam.v_offset = randf_range(-1, 1) * shake * 0.3
	shake *= 0.86
	cam.fov = 14.0
	env.volumetric_fog_density = 0.0
	env.ambient_light_color = map.AMBIENT_COLOR * amb_tint
	env.ambient_light_energy = map.AMBIENT_ENERGY
	ca.dof_blur_amount = 0.0


func _build_sound() -> void:
	# Kurze Klacks (Würfel), Hiebe und dumpfe Schläge, zur Laufzeit erzeugt
	for f: float in [1650.0, 520.0, 190.0]:
		var rate := 22050
		var n := int(rate * (0.07 if f > 1000.0 else 0.16))
		var data := PackedByteArray()
		data.resize(n * 2)
		for i in n:
			var tt := float(i) / rate
			var e := exp(-tt * (75.0 if f > 1000.0 else 30.0))
			var s := (sin(TAU * f * tt) * 0.55 + sin(TAU * f * 2.71 * tt) * 0.2 + randf_range(-1, 1) * 0.4 * exp(-tt * 200.0)) * e
			data.encode_s16(i * 2, int(clampf(s, -1, 1) * 30000))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = rate
		wav.data = data
		clicks.append(wav)
	for spec: Array in [[70.0, 35.0, 0.4, 9.0, 0.0], [880.0, 880.0, 0.7, 6.0, 1320.0]]:
		var rate2 := 22050
		var n2 := int(rate2 * float(spec[2]))
		var data2 := PackedByteArray()
		data2.resize(n2 * 2)
		var ph := 0.0
		for i in n2:
			var k := float(i) / n2
			var tt2 := float(i) / rate2
			ph += TAU * lerpf(spec[0], spec[1], k) / rate2
			var s2 := sin(ph) * 0.8
			if float(spec[4]) > 0.0:
				s2 = sin(ph) * 0.5 + sin(TAU * float(spec[4]) * tt2) * 0.3
			else:
				s2 += randf_range(-1, 1) * 0.5 * exp(-tt2 * 60.0)
			data2.encode_s16(i * 2, int(clampf(s2 * exp(-tt2 * float(spec[3])), -1, 1) * 30000))
		var wav2 := AudioStreamWAV.new()
		wav2.format = AudioStreamWAV.FORMAT_16_BITS
		wav2.mix_rate = rate2
		wav2.data = data2
		clicks.append(wav2)
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)


func _sound(idx: int, volume: float, pitch_scale: float) -> void:
	for p in players:
		if not p.playing:
			p.stream = clicks[idx]
			p.volume_db = linear_to_db(clampf(volume, 0.03, 1.0)) - 5.0
			p.pitch_scale = pitch_scale
			p.play()
			return


func _label(text: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _glass() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.07, 0.72)
	sb.border_color = Color(0.94, 0.91, 0.84, 0.16)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	return sb


func _bowl_hover() -> bool:
	if state != S.HUB:
		return false
	var mp := get_viewport().get_mouse_position()
	var c := cam.unproject_position(hall.bowl_center())
	var r := c.distance_to(cam.unproject_position(hall.bowl_rim_point()))
	var d := mp - c
	# Die Schale erscheint als flache Ellipse
	return Vector2(d.x / r, d.y / (r * 0.5)).length() < 1.0


func _build_hand() -> void:
	# Der Schatten von Odins Hand: ein dunkler, weicher Umriss knapp über den Baumwipfeln
	hand = MeshInstance3D.new()
	var hq := PlaneMesh.new()
	hq.size = Vector2(7.0, 21.0)
	hq.center_offset = Vector3(0, 0, 6.4) # Handfläche im Ursprung, der Arm reicht aus dem Bild
	hand.mesh = hq
	hand_mat = StandardMaterial3D.new()
	hand_mat.albedo_texture = hand_tex
	hand_mat.albedo_color = Color(0.01, 0.02, 0.05, 0.0)
	hand_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hand_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hand.material_override = hand_mat
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hy := Vector3(0.75, 0, 0.66).normalized() # Fingerrichtung; der Arm kommt von oben links ins Bild
	hand.rotation.y = atan2(-hy.x, -hy.z)
	add_child(hand)


func _build_reticle() -> void:
	reticle = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.82
	tm.outer_radius = 0.92
	tm.rings = 48
	tm.ring_segments = 6
	reticle.mesh = tm
	reticle_mat = StandardMaterial3D.new()
	reticle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	reticle_mat.albedo_color = Color(2.2, 1.8, 0.9)
	reticle_mat.no_depth_test = true
	reticle.material_override = reticle_mat
	reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reticle.scale = Vector3(1, 0.3, 1)
	reticle.visible = false
	add_child(reticle)


func _panel_button(text: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", font_bold)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", BONE)
	b.add_theme_color_override("font_hover_color", GOLD)
	for st: String in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.06 if st == "normal" else 0.14)
		sb.border_color = Color(0.94, 0.91, 0.84, 0.25)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		b.add_theme_stylebox_override(st, sb)
	return b


func _foe(kind: String, pos: Vector3, face: float, hold := 0.0, awake := true) -> Unit:
	var u := _spawn(kind, 1, pos, face)
	u.max_hp = int(round(u.max_hp * (1.2 + 0.1 * level)))
	u.hp = u.max_hp
	u.awake = awake
	u.post = u.position
	u.leash = hold
	u.set_mode("fight")
	return u


func _at(s: float, across: float) -> Vector3:
	## Punkt am Weg: s entlang, across quer dazu (links positiv)
	var d := _path_dir(s)
	return _ground(_path_pos(s) + Vector3(-d.z, 0, d.x) * across)


func _pop_in(u: Unit) -> void:
	u.scale = Vector3.ONE * 0.01
	var grow := u.create_tween()
	grow.tween_interval(randf_range(0.0, 0.4))
	grow.tween_property(u, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- Würfel

func _time() -> void:
	## Solange ein Würfel gewählt ist oder eine Ansage läuft, steht die Zeit fast still
	var slow := 1.0
	if state == S.MARCH and briefing:
		slow = 0.04
	elif state == S.MARCH and armed:
		slow = 0.04 if touch else 0.35
	Engine.time_scale = base_speed * slow
	if ui_dim:
		ui_dim.visible = state == S.MARCH and (briefing or (armed and touch))


func _select(type: String) -> void:
	## Würfel wählen: die Zeit hält an, bis er geworfen ist. Noch einmal tippen legt ihn zurück.
	if state != S.MARCH:
		return
	if briefing:
		_brief_close()
	if armed and type == sel_type:
		_disarm()
		return
	if throws <= 0:
		return
	sel_type = type
	armed = true
	pressing = false
	aim = _ground(_focus_target())
	if not touch:
		aim = _aim_point(get_viewport().get_mouse_position())
	hand_mat.albedo_color.a = 0.74
	var hy := Vector3(0.75, 0, 0.66).normalized()
	hand.global_position = aim + Vector3(0, 3.0, 0) - hy * 9.0
	reticle.visible = true
	_sound(2, 0.4, 0.6)
	_time()
	_refresh_tray()
	_refresh_hud()


func _disarm() -> void:
	armed = false
	pressing = false
	if reticle:
		reticle.visible = false
	if hand_mat:
		hand_mat.albedo_color.a = 0.0
	_time()
	if ui_tray:
		_refresh_tray()
		_refresh_hud()


func _fire() -> void:
	## Loslassen: der gewählte Würfel fällt, die Zeit läuft weiter
	if not armed:
		return
	var at := aim
	var type := sel_type
	armed = false
	pressing = false
	reticle.visible = false
	_time()
	_throw(at, type)


func _brief(title: String, a: String, b: String) -> void:
	## Ansage: die Zeit steht, bis der Spieler weitergeht oder einen Würfel wählt
	ui_wave.text = title.to_upper()
	if auto and not hold_brief:
		return
	ui_brief_title.text = title.to_upper()
	ui_brief_a.text = a
	ui_brief_b.text = b
	briefing = true
	ui_brief.visible = true
	ui_brief.modulate.a = 0.0
	var tw := ui_brief.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(ui_brief, "modulate:a", 1.0, 0.25)
	_time()


func _brief_close() -> void:
	if not briefing:
		return
	briefing = false
	ui_brief.visible = false
	_time()


func _place_hand() -> void:
	# Höhe über Grund ausgleichen, damit der Schatten aus Kamerasicht über dem Zielpunkt liegt
	var hy := Vector3(0.75, 0, 0.66).normalized()
	var back := Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z).normalized()
	var want := aim + Vector3(0, 3.0, 0) + back * (3.0 / tan(-pitch)) - hy * 0.6
	hand.global_position = hand.global_position.lerp(want, 0.5)
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.008) * 0.06
	reticle.global_position = aim + Vector3(0, 0.12, 0)
	reticle.scale = Vector3(pulse, 0.3, pulse)


func _aim_point(screen: Vector2) -> Vector3:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	var hit := follow
	if absf(d.y) > 0.001:
		hit = o + d * ((follow.y - o.y) / d.y)
	return _ground(hit)


func _throw(at: Vector3, type: String) -> void:
	## Die Hand öffnet sich: der Würfel fällt fast senkrecht auf den Zielpunkt
	if throws <= 0:
		return
	throws -= 1
	var mult := next_mult
	next_mult = 1
	var d := _spawn_die(type, at + Vector3(randf_range(-0.12, 0.12), 7.0, randf_range(-0.12, 0.12)), 0)
	d.set_meta("mult", mult)
	var hy := Vector3(0.75, 0, 0.66).normalized()
	if hand_mat.albedo_color.a < 0.1:
		hand.global_position = at + Vector3(0, 3.0, 0) - hy * 0.6
		hand_mat.albedo_color.a = 0.74
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(hand_mat, "albedo_color:a", 0.0, 0.5)
	_refresh_tray()
	_refresh_hud()


func _spawn_die(type: String, pos: Vector3, chain: int) -> Die:
	## Schwere Würfel rammen in den Boden, leichte springen ein wenig. Keiner kullert weit.
	var info: Dictionary = DICE[type]
	var d := Die.create(info.shape)
	add_child(d)
	d.body_mat.albedo_color = (info.color as Color).darkened(0.12)
	var pm := d.physics_material_override
	var spin := 6.0
	match String(info.weight):
		"heavy":
			d.mass *= 4.0
			d.gravity_scale = 2.4
			pm.bounce = 0.0
			pm.friction = 1.0
			d.angular_damp = 3.0
			spin = 3.0
		"medium":
			d.gravity_scale = 1.6
			pm.bounce = 0.12
			pm.friction = 0.9
			d.angular_damp = 2.2
			d.linear_damp = 0.3
			spin = 6.0
		_:
			d.gravity_scale = 1.15
			pm.bounce = 0.32
			pm.friction = 0.8
			d.angular_damp = 1.4
			d.linear_damp = 0.25
			spin = 8.0
	d.global_position = pos
	d.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	d.linear_velocity = Vector3(0, -5.0, 0)
	d.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * spin
	d.set_meta("type", type)
	d.set_meta("chain", chain)
	d.set_meta("mult", 1)
	d.settled.connect(_on_die_settled)
	d.impact.connect(_on_die_impact)
	dice.append(d)
	return d


func _dissolve(d: Die, wait: float) -> void:
	if not is_instance_valid(d) or d.has_meta("gone"):
		return
	d.set_meta("gone", true)
	var tw := d.create_tween()
	tw.tween_interval(wait)
	tw.tween_property(d, "scale", Vector3.ONE * 0.01, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		dice.erase(d)
		d.queue_free())


func _on_die_impact(d: Die, strength: float) -> void:
	_sound(0, clampf(strength / 9.0, 0.05, 1.0), randf_range(0.9, 1.1))
	# Erster harter Aufprall: der Boden bebt, und Feinde darunter werden getroffen
	if d.has_meta("bumped") or strength < 5.0 or d.global_position.y < 0.0:
		return
	d.set_meta("bumped", true)
	var p := d.global_position
	var heavy: bool = DICE[d.get_meta("type")].weight == "heavy"
	if heavy:
		# Schwere Würfel bleiben stecken, wo sie einschlagen
		d.linear_velocity = Vector3.ZERO
		d.angular_velocity *= 0.2
	shake = maxf(shake, 0.7 if heavy else 0.4)
	_sound(3, 0.9, randf_range(0.6, 0.75) if heavy else randf_range(0.95, 1.15))
	_chips(p + Vector3(0, 0.1, 0), Color("a58f66"), 20 if heavy else 10)
	_shockwave(p, 1.7 if heavy else 1.1, Color(1.7, 1.6, 1.4))
	for u in units:
		if u.alive and u.team == 1 and Vector2(u.position.x - p.x, u.position.z - p.z).length() < 0.8 and absf(u.position.y - p.y) < 1.2:
			u.take_hit(10 if heavy else 5, p, 1.0)
			if u.alive:
				u.fling(p, 2.0)


func _shockwave(p: Vector3, radius: float, col: Color) -> void:
	var wave := _mark(zone_tex, radius, col, p, 0.16)
	wave.scale = Vector3(0.25, 1, 0.25)
	var wm: StandardMaterial3D = wave.material_override
	wm.albedo_color.a = 0.9
	var tw := wave.create_tween()
	tw.tween_property(wave, "scale", Vector3.ONE, 0.3).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(wm, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(wave.queue_free)


func _remove_zone_of(d: Die) -> void:
	for i in range(zones.size() - 1, -1, -1):
		if zones[i].die == d:
			_fade(zones[i].fill, 0.0, 0.3, true)
			_fade(zones[i].node, 0.0, 0.3, true)
			zones.remove_at(i)


func _add_zone(d: Die, type: String, value: int, ttl: float) -> void:
	var p := d.global_position
	var col: Color = DICE[type].color
	var node := _mark(zone_tex, ZONE_R, Color(col.r * 1.6, col.g * 1.6, col.b * 1.6), p, 0.13)
	node.scale = Vector3(0.2, 1, 0.2)
	node.create_tween().tween_property(node, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fade(node, 0.9, 0.2)
	var fill := _mark(field_tex, ZONE_R, col, p, 0.11)
	_fade(fill, 0.2, 0.4)
	zones.append({"fill": fill, "node": node, "die": d, "pos": p, "type": type, "value": value, "r": ZONE_R, "ttl": ttl, "acc": 0.0, "given": []})


func _on_die_settled(d: Die) -> void:
	var p := d.global_position
	var type: String = d.get_meta("type")
	var col: Color = DICE[type].color
	var mult := int(d.get_meta("mult", 1))
	var v := d.value * mult
	_remove_zone_of(d)
	if d.in_water or map.height_at(p.x, p.z) < 0.0:
		_dissolve(d, 0.2)
		return
	settle_n += 1
	_sound(4, 0.6, 1.0 + 0.07 * (settle_n % 9))
	shake = maxf(shake, 0.18)
	var text := ""
	match type:
		"hammer":
			# Druckwelle: Feinde im Umkreis fliegen nach außen; wer im Wasser landet, ertrinkt
			_shockwave(p, 2.6, Color(1.9, 1.9, 2.0))
			shake = maxf(shake, 0.55)
			for u in units:
				var dd := Vector2(u.position.x - p.x, u.position.z - p.z).length()
				if u.alive and u.team == 1 and dd < 2.6:
					u.take_hit(v + 2, p, 0.0)
					if u.alive:
						u.fling(p, (1.5 + minf(v, 8.0) * 0.45) * (1.0 - dd / 4.0))
			text = "Hammer %d" % v
			_dissolve(d, 1.2)
		"kraft":
			text = "Kraft ×%s" % _num(1.0 + v * 0.2)
			_add_zone(d, type, v, 14.0)
		"schild":
			text = "Schild +%d" % (v * 3)
			_add_zone(d, type, v, 14.0)
		"heil":
			text = "Heilung %d" % (v + 1)
			_add_zone(d, type, v, 5.0)
		"horn":
			var secs := 3.0 + v * 1.5
			for u in _allies():
				if Vector2(u.position.x - p.x, u.position.z - p.z).length() < 2.8:
					u.set_meta("haste", secs)
					u.flash = 0.8
			_shockwave(p, 2.8, Color(col.r * 1.7, col.g * 1.7, col.b * 1.5))
			text = "Horn: %d Augenblicke" % int(secs)
			_dissolve(d, 1.2)
		"fluch":
			text = "Fluch %d" % (v + 1)
			_add_zone(d, type, v, 6.0)
		"furcht":
			var n := 0
			for u in _foes():
				if Vector2(u.position.x - p.x, u.position.z - p.z).length() < 2.8 and u != jarl:
					u.flee_t = 1.5 + v * 0.7
					u.flee_from = p
					n += 1
			_shockwave(p, 2.8, Color(col.r * 1.6, col.g * 1.6, col.b * 1.8))
			text = "Furcht: %d fliehen" % n
			_dissolve(d, 1.2)
		"sog":
			text = "Sog"
			_magnet(d)
			_dissolve(d, 1.5)
	if mult > 1:
		text += "  (doppelt)"
	_pop(p + Vector3(0, 0.95, 0), text, col, 0.5, 1.5)
	# Höchste Augenzahl: Odins Gunst, der Würfel teilt sich in zwei weitere
	var chain := int(d.get_meta("chain", 0))
	if type != "sog" and d.value == int(d.face_values.max()) and chain < 2 and not d.has_meta("burst"):
		d.set_meta("burst", true)
		_burst.call_deferred(type, p, chain + 1)


func _burst(type: String, p: Vector3, chain: int) -> void:
	if state != S.MARCH:
		return
	_pop(p + Vector3(0, 1.6, 0), "Odins Gunst!", GOLD, 0.5, 1.3)
	_sound(4, 0.9, 1.6)
	_chips(p + Vector3(0, 0.3, 0), GOLD, 16)
	for i in 2:
		var nd := _spawn_die(type, p + Vector3(0, 0.7, 0), chain)
		nd.linear_velocity = Vector3(randf_range(-2.4, 2.4), 6.0, randf_range(-2.4, 2.4))


func _magnet(d: Die) -> void:
	## Sogstein: reißt alle Würfel in der Nähe zu sich; sie werden neu gelesen und ihre Kreise stapeln sich
	var p := d.global_position
	shake = maxf(shake, 0.3)
	_chips(p + Vector3(0, 0.3, 0), DICE["sog"].color, 18)
	for o in dice:
		if o == d or not is_instance_valid(o) or o.in_water or o.has_meta("gone"):
			continue
		var to := p - o.global_position
		to.y = 0
		var l := to.length()
		if l < 3.6 and l > 0.3:
			_remove_zone_of(o)
			o.wake()
			o.apply_central_impulse((to / l * minf(6.0, 2.4 + l * 1.5) + Vector3(0, 3.8, 0)) * o.mass)
			o.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.3)


func _tick_zones(delta: float) -> void:
	## Kreise wirken fortlaufend: Kraft, solange man darin steht; Schild beim Betreten; Heilung und Fluch jede Sekunde
	var allies := _allies()
	for u in allies:
		var m := float(u.get_meta("mult", 1.0))
		var tint: Color = TEAM_COLORS[0]
		for z: Dictionary in zones:
			var zp: Vector3 = z.pos
			if Vector2(u.position.x - zp.x, u.position.z - zp.z).length() > float(z.r):
				continue
			if z.type == "kraft":
				m *= 1.0 + int(z.value) * 0.2
				tint = DICE["kraft"].color
			elif z.type == "schild":
				var given: Array = z.given
				if not given.has(u.get_instance_id()):
					given.append(u.get_instance_id())
					u.shield += int(z.value) * 3
					u.flash = 1.0
				tint = DICE["schild"].color
		var haste := float(u.get_meta("haste", 0.0))
		if haste > 0.0:
			u.set_meta("haste", haste - delta)
			tint = DICE["horn"].color
		u.cd = u.base_cd / (1.6 if haste > 0.0 else 1.0)
		u.atk_mult = minf(m, 8.0)
		if u.has_meta("disc"):
			var dm: StandardMaterial3D = (u.get_meta("disc") as MeshInstance3D).material_override
			dm.albedo_color = tint
	var foes := _foes()
	for i in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[i]
		var zp: Vector3 = z.pos
		z.ttl = float(z.ttl) - delta
		if z.type == "fluch" or z.type == "heil":
			z.acc = float(z.acc) + delta
			if float(z.acc) >= 1.0:
				z.acc = 0.0
				if z.type == "fluch":
					# Leichen im Kreis nähren den Fluch
					var dead := 0
					for c in Unit.corpses:
						if Vector2(c.x - zp.x, c.z - zp.z).length() <= float(z.r):
							dead += 1
					var dmg := int(z.value) + 1 + mini(dead, 4)
					for u in foes:
						if u.alive and Vector2(u.position.x - zp.x, u.position.z - zp.z).length() <= float(z.r):
							u.take_hit(dmg, zp, 0.2)
							_pop(u.position + Vector3(0, 0.9, 0), str(dmg), DICE["fluch"].color, 0.26, 0.3)
				else:
					for u in allies:
						if u.hp < u.max_hp and Vector2(u.position.x - zp.x, u.position.z - zp.z).length() <= float(z.r):
							var h := mini(int(z.value) + 1, u.max_hp - u.hp)
							u.hp += h
							u.flash = 0.4
							_pop(u.position + Vector3(0, 0.9, 0), "+%d" % h, DICE["heil"].color, 0.24, 0.3)
				var node: MeshInstance3D = z.node
				node.scale = Vector3(1.12, 1, 1.12)
				node.create_tween().tween_property(node, "scale", Vector3.ONE, 0.3)
		if float(z.ttl) <= 0.0:
			_fade(z.fill, 0.0, 0.5, true)
			_fade(z.node, 0.0, 0.5, true)
			_dissolve(z.die, 0.0)
			zones.remove_at(i)


func _update_bars() -> void:
	for u in units:
		if not u.has_meta("bar"):
			continue
		var bar: MeshInstance3D = u.get_meta("bar")
		bar.visible = u.alive and (u.hp < u.max_hp or u.shield > 0 or (threat and (u.team == 0 or u.awake)))
		if bar.visible:
			var m: ShaderMaterial = bar.material_override
			m.set_shader_parameter("ratio", clampf(float(u.hp) / u.max_hp, 0.0, 1.0))
			m.set_shader_parameter("shield", clampf(float(u.shield) / u.max_hp, 0.0, 1.0))


# ---------------------------------------------------------------- Oberfläche

func _build_ui() -> void:
	font_title = load("res://assets/fonts/cinzel-700.woff2")
	font_text = load("res://assets/fonts/alegreya-sans-500.woff2")
	font_bold = load("res://assets/fonts/alegreya-sans-700.woff2")
	touch = touch or DisplayServer.is_touchscreen_available()
	ui_s = 1.4 if touch else 1.0
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_layer = layer
	# Leichte Abdunklung, solange die Zeit steht
	ui_dim = ColorRect.new()
	ui_dim.color = Color(0.02, 0.03, 0.07, 0.3)
	ui_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_dim.visible = false
	layer.add_child(ui_dim)
	# Titel (nur in der Höhle)
	var tv := VBoxContainer.new()
	tv.position = Vector2(56, 40)
	tv.add_theme_constant_override("separation", 2)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tv)
	ui_title = tv
	var title := _label("RUNE BLÓT", font_title, 72, BONE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(title)
	ui_sub = _label("Wähle sechs Würfel. Dann blicke in die Schale.", font_text, 22, Color("cfc7b6"))
	ui_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(ui_sub)
	# Odins Würfel
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _glass())
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 40
	panel.offset_bottom = -40
	layer.add_child(panel)
	ui_dice = panel
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 5)
	panel.add_child(pv)
	var head := _label("ODINS WÜRFEL", font_title, 21, BONE)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pv.add_child(head)
	ui_dice_list = VBoxContainer.new()
	ui_dice_list.add_theme_constant_override("separation", 4)
	pv.add_child(ui_dice_list)
	ui_dice_total = _label("", font_text, 18, GOLD)
	ui_dice_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pv.add_child(ui_dice_total)
	# Werte einer Klasse (im Dorf, rechts neben der Figur)
	ui_class = PanelContainer.new()
	ui_class.add_theme_stylebox_override("panel", _glass())
	ui_class.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	ui_class.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui_class.grow_vertical = Control.GROW_DIRECTION_BOTH
	ui_class.offset_right = -48
	ui_class.custom_minimum_size = Vector2(int(520 * ui_s), 0)
	ui_class.visible = false
	layer.add_child(ui_class)
	ui_class_box = VBoxContainer.new()
	ui_class_box.add_theme_constant_override("separation", 8)
	ui_class.add_child(ui_class_box)
	# Aufforderung unten in der Mitte
	ui_prompt = _label("", font_text, int(22 * ui_s), BONE)
	ui_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui_prompt.offset_bottom = -26
	ui_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_prompt)
	# Aufbruch / Zurück / Noch einmal
	ui_go = _panel_button("AUFBRUCH", 320)
	ui_go.custom_minimum_size = Vector2(int(320 * ui_s), int(60 * ui_s))
	ui_go.add_theme_font_override("font", font_title)
	ui_go.add_theme_font_size_override("font_size", int(24 * ui_s))
	ui_go.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui_go.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_go.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui_go.offset_bottom = -30 - int(40 * ui_s)
	ui_go.visible = false
	ui_go.pressed.connect(_press)
	layer.add_child(ui_go)
	# Odins Würfel während des Raubzugs
	ui_tray = HBoxContainer.new()
	ui_tray.add_theme_constant_override("separation", 10)
	ui_tray.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui_tray.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_tray.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui_tray.offset_bottom = -30 - int(34 * ui_s)
	ui_tray.visible = false
	layer.add_child(ui_tray)
	# Kopfzeile in der Welt
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	ui_hud = hud
	ui_wave = _label("", font_title, int(22 * ui_s), BONE)
	ui_wave.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui_wave.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_wave.offset_top = 26
	hud.add_child(ui_wave)
	ui_count = _label("", font_text, int(22 * ui_s), Color("e6dfcf"))
	ui_count.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ui_count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui_count.offset_top = 26
	ui_count.offset_right = -36
	hud.add_child(ui_count)
	# Ansage
	var bp := PanelContainer.new()
	bp.add_theme_stylebox_override("panel", _glass())
	bp.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bp.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bp.offset_top = 100
	bp.custom_minimum_size = Vector2(int(720 * minf(ui_s, 1.25)), 0)
	bp.visible = false
	layer.add_child(bp)
	ui_brief = bp
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	bp.add_child(bv)
	ui_brief_title = _label("", font_title, int(30 * ui_s), GOLD)
	bv.add_child(ui_brief_title)
	ui_brief_a = _label("", font_text, int(21 * ui_s), BONE)
	ui_brief_a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(ui_brief_a)
	ui_brief_b = _label("", font_text, int(21 * ui_s), GOLD)
	ui_brief_b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(ui_brief_b)
	var bb := _panel_button("WEITER", 220)
	bb.custom_minimum_size = Vector2(int(220 * ui_s), int(52 * ui_s))
	bb.add_theme_font_size_override("font_size", int(20 * ui_s))
	bb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bb.pressed.connect(_brief_close)
	bv.add_child(bb)
	ui_turn = _label("Bitte das Gerät quer halten", font_title, 40, BONE)
	ui_turn.set_anchors_preset(Control.PRESET_CENTER)
	ui_turn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_turn.visible = false
	layer.add_child(ui_turn)
	ui_banner = _label("", font_title, 52, GOLD)
	ui_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_banner.offset_top = 96
	ui_banner.modulate.a = 0.0
	ui_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_banner)
	# Die Wolke, durch die man in die Welt fällt
	ui_cloud = TextureRect.new()
	ui_cloud.texture = cloud_tex
	ui_cloud.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ui_cloud.stretch_mode = TextureRect.STRETCH_SCALE
	ui_cloud.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_cloud.offset_left = -700
	ui_cloud.offset_right = 700
	ui_cloud.offset_top = -500
	ui_cloud.offset_bottom = 500
	ui_cloud.pivot_offset = Vector2(1500, 950)
	ui_cloud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_cloud.visible = false
	layer.add_child(ui_cloud)


func _toggle_die(k: String) -> void:
	if picked.has(k):
		picked.erase(k)
	elif picked.size() < DICE_PICK:
		picked.append(k)
	else:
		return
	_sound(0, 0.3, 1.1)
	_refresh_dice_ui()


func _refresh_dice_ui() -> void:
	for c in ui_dice_list.get_children():
		c.queue_free()
	for k: String in DICE_ORDER:
		var info: Dictionary = DICE[k]
		var on := picked.has(k)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(560, 46)
		for st: String in ["normal", "hover", "pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.94, 0.77, 0.42, 0.16) if on else Color(1, 1, 1, 0.04)
			sb.border_color = GOLD if on else Color(0.94, 0.91, 0.84, 0.18)
			sb.set_border_width_all(2 if on else 1)
			sb.set_corner_radius_all(8)
			b.add_theme_stylebox_override(st, sb)
		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 12
		row.offset_right = -12
		row.add_theme_constant_override("separation", 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(row)
		var chip := ColorRect.new()
		chip.color = info.color
		chip.custom_minimum_size = Vector2(14, 14)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(chip)
		var nm := _label(info.name, font_bold, 19, BONE if on else Color("b9b2a3"))
		nm.custom_minimum_size = Vector2(120, 0)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(nm)
		var ds := _label(info.text, font_text, 15, Color("b9b2a3"))
		ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ds.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ds)
		b.pressed.connect(_toggle_die.bind(k))
		ui_dice_list.add_child(b)
	ui_dice_total.text = "%d von %d gewählt  ·  %d Würfe für den ganzen Weg" % [picked.size(), DICE_PICK, THROWS]
	ui_dice_total.add_theme_color_override("font_color", GOLD if picked.size() == DICE_PICK else Color("cfc7b6"))
	_refresh_hud()


func _refresh_tray() -> void:
	for c in ui_tray.get_children():
		c.queue_free()
	var left := _label("%d" % throws, font_title, int(40 * ui_s), GOLD if throws > 0 else Color(1, 1, 1, 0.3))
	left.custom_minimum_size = Vector2(int(70 * ui_s), 0)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_tray.add_child(left)
	for k: String in tray_types:
		var col: Color = DICE[k].color
		var on := armed and k == sel_type
		var live := throws > 0
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(int(96 * ui_s), int(64 * ui_s))
		b.disabled = not live
		for st: String in ["normal", "hover", "pressed", "disabled"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(col.r * 0.3, col.g * 0.3, col.b * 0.3, 0.92 if live else 0.35)
			if on:
				sb.bg_color = Color(col.r * 0.6, col.g * 0.6, col.b * 0.6, 0.95)
			sb.border_color = Color(1, 1, 1, 0.95) if on else Color(col.r, col.g, col.b, 0.6 if live else 0.2)
			sb.set_border_width_all(3 if on else 1)
			sb.set_corner_radius_all(10)
			b.add_theme_stylebox_override(st, sb)
		var short := String(DICE[k].name).replace("rune", "").replace("knochen", "").replace("stein", "")
		var nm := _label(short, font_bold, int(18 * ui_s), col.lightened(0.3) if live else Color(1, 1, 1, 0.3))
		nm.set_anchors_preset(Control.PRESET_FULL_RECT)
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(nm)
		b.pressed.connect(_select.bind(k))
		ui_tray.add_child(b)


# ---------------------------------------------------------------- Eingabe und Schleife

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_SPACE or e.keycode == KEY_ENTER:
			if state == S.MARCH and briefing:
				_brief_close()
			else:
				_press()
		elif state == S.MARCH and e.keycode >= KEY_1 and e.keycode <= KEY_8 and e.keycode - KEY_1 < tray_types.size():
			_select(tray_types[e.keycode - KEY_1])
		elif e.keycode == KEY_ESCAPE:
			if state == S.MARCH:
				_disarm()
			elif state == S.VILLAGE:
				_focus("")
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT and state == S.HUB:
			if e.pressed and _bowl_hover():
				_start_dive()
		elif e.button_index == MOUSE_BUTTON_LEFT and state == S.VILLAGE:
			if e.pressed:
				var c := _villager_at(e.position)
				if c != "" and c != focus_class:
					_focus(c)
		elif e.button_index == MOUSE_BUTTON_LEFT and state == S.MARCH:
			if briefing:
				if e.pressed:
					_brief_close()
			elif armed:
				# Drücken zeigt das Ziel, Loslassen wirft
				aim = _aim_point(e.position)
				if e.pressed:
					pressing = true
				elif pressing:
					_fire()
			elif e.pressed and touch:
				# Tipp auf den Boden: der Trupp zieht dorthin (nur mit Berührung; am Rechner führt WASD)
				var p := _aim_point(e.position)
				if map.is_walkable(p.x, p.z):
					move_to = p
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			if armed and e.pressed:
				_disarm()
			else:
				dragging = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist_target = maxf(18.0, dist_target - 4.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist_target = minf(90.0, dist_target + 4.0)
	elif e is InputEventMouseMotion and armed:
		aim = _aim_point(e.position)
	elif e is InputEventMouseMotion and dragging and cam_map:
		yaw = clampf(yaw - e.relative.x * 0.004, -0.9, 0.9)
		pitch = clampf(pitch - e.relative.y * 0.003, -1.25, -0.5)


func _physics_process(delta: float) -> void:
	for d in dice:
		if is_instance_valid(d):
			d.step(delta)
	for i in range(units.size() - 1, -1, -1):
		if units[i].gone:
			units[i].queue_free()
			units.remove_at(i)
	# Schlafende Feinde sehen niemanden und werden nicht gesehen
	var active: Array[Unit] = []
	var lone: Array[Unit] = []
	for u in units:
		if u.team == 0 or u.awake:
			active.append(u)
	for u in units:
		u.tick(delta, active if (u.team == 0 or u.awake) else lone)
	if state == S.MARCH:
		_tick_zones(delta)
		_tick_raid(delta)
		_auto(delta)
	if state != S.HUB and Engine.get_physics_frames() % 20 == 0 and not armed:
		_refresh_hud()


func _auto_route(goal: Vector3) -> Vector3:
	## Steht etwas im Weg (Palisade, Fluss), geht die Automatik ihre eigene Spur zurück
	if _line_free(rally, goal, 0.03):
		back_i = -1
		return goal
	if back_i < 0:
		back_i = trail.size() - 1
	while back_i > 0 and rally.distance_to(trail[back_i]) < 0.3:
		back_i -= 1
	return trail[back_i]


func _auto(delta: float) -> void:
	## Automatik für Tests: führt den Trupp den Weg entlang, rastet am Brunnen, wirft ins Getümmel
	if not auto or state != S.MARCH:
		return
	var allies := _allies()
	if verbose:
		dbg_t += delta
		if dbg_t > 6.0:
			dbg_t = 0.0
			print('DBG t=%.0f rally=(%.1f,%.1f) s=%.1f/%.1f threat=%s allies=%d foes=%d kills=%d throws=%d goal=%s' % [t, rally.x, rally.z, _path_s_of(rally), path_len, str(threat), allies.size(), _foes().size(), kills, throws, str(move_to)])
	var c := _centroid(allies)
	var hurt := 0.0
	for u in allies:
		hurt += 1.0 - float(u.hp) / u.max_hp
	hurt /= maxf(1.0, allies.size())
	var ahead := _ground(_path_pos(minf(path_len - 1.2, _path_s_of(rally) + 1.2)))
	if not threat:
		var goal := ahead
		for w: Dictionary in wells:
			var wp: Vector3 = w.pos
			if float(w.left) > 0.0 and hurt > 0.2 and wp.distance_to(rally) < 4.5 and float(w.get("waited", 0.0)) < 8.0:
				# neben den Brunnen stellen, nicht hinein (er ist ein Hindernis)
				var off := rally - wp
				off.y = 0
				var beside := _ground(wp + off.normalized() * 0.95)
				if not _line_free(rally, beside, 0.03):
					continue
				goal = beside
				if wp.distance_to(rally) < 1.4:
					w["waited"] = float(w.get("waited", 0.0)) + delta
		move_to = _auto_route(goal)
	else:
		# Stehen die Feinde außer Reichweite, geht der Trupp auf sie zu: direkt, oder über den Weg
		move_to = Vector3.INF
		var nearest: Unit = null
		for u in _foes():
			if nearest == null or u.position.distance_to(rally) < nearest.position.distance_to(rally):
				nearest = u
		if nearest != null and nearest.position.distance_to(rally) > 2.6:
			if _line_free(rally, nearest.position, 0.03):
				back_i = -1
				move_to = nearest.position
			else:
				move_to = _auto_route(ahead)
	if hold_aim:
		if not armed and threat:
			_select(tray_types[0])
		if armed:
			aim = _ground(_centroid(_foes()))
		return
	auto_t += delta
	if not threat or auto_t < 2.6 or throws <= 0:
		return
	var near: Array[Unit] = _foes().filter(func(u: Unit) -> bool: return u.position.distance_to(c) < 6.5)
	if near.size() < 2:
		return
	auto_t = 0.0
	var types: Array = tray_types.filter(func(k: String) -> bool: return k != "sog")
	var type: String = types.pick_random()
	var fc := _centroid(near)
	var target := fc
	if type in ["kraft", "schild", "heil", "horn"]:
		target = c.lerp(fc, 0.3)
		if type == "heil" and hurt < 0.25:
			return
	_throw(_ground(target), type)


func _process(delta: float) -> void:
	t += delta
	_update_bars()
	_update_camera(minf(1.0, delta * 5.0))
	if armed:
		_place_hand()
		_refresh_hud()
	hall.animate(t)
	# Wolken über der Schale ziehen langsam im Kreis
	for cl in clouds:
		var o: Array = cl.get_meta("orbit")
		var a := float(o[1]) + t * float(o[3])
		var c: Vector3 = o[0]
		cl.global_position = Vector3(c.x + cos(a) * float(o[2]), cl.global_position.y, c.z + sin(a) * float(o[2]))
	if state == S.HUB:
		var over := _bowl_hover() and picked.size() == DICE_PICK
		hall.hover_target = 1.0 if over else 0.0
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if over else Input.CURSOR_ARROW)
		if auto:
			_press()
	else:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if state == S.VILLAGE and auto:
		if hold_class != "":
			if focus_class == "":
				_focus(hold_class)
		else:
			_press()
	if ui_prompt.visible:
		ui_prompt.modulate.a = 1.0 if armed else 0.7 + sin(t * 2.6) * 0.3
	if Engine.get_process_frames() % 30 == 0:
		var ws := get_window().size
		ui_turn.visible = ws.y > ws.x


# ---------------------------------------------------------------- Testhilfen
# godot -- --shot=/pfad.png [--shot-state=VILLAGE] [--shot-time=1.5] [--auto] [--hold-aim] [--hold-class=warrior]
# godot --headless -- --auto --speed=4 --log --quit-at-end [--wins=2]
func _read_args() -> void:
	var shot := ""
	var secs := 1.0
	var wait_key := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--shot-time="):
			secs = float(a.substr(12))
		elif a.begins_with("--shot-state="):
			wait_key = a.substr(13)
		elif a.begins_with("--hold-class="):
			hold_class = a.substr(13)
		elif a == "--hold-brief":
			hold_brief = true
		elif a == "--touch":
			touch = true
		elif a == "--hold-aim":
			hold_aim = true
		elif a.begins_with("--wins="):
			wins_override = int(a.substr(7))
		elif a.begins_with("--speed="):
			base_speed = float(a.substr(8))
			Engine.time_scale = base_speed
		elif a == "--auto":
			auto = true
		elif a.begins_with("--cam="):
			var c := a.substr(6).split(",")
			cam_fix = Vector3(float(c[0]), float(c[1]), float(c[2]))
		elif a == "--log":
			verbose = true
		elif a == "--quit-at-end":
			quit_at_end = true
	if shot != "":
		_shoot(shot, secs, wait_key)


func _shoot(shot: String, secs: float, wait_key: String) -> void:
	if wait_key != "":
		while not state_count.has(wait_key):
			await get_tree().process_frame
	await get_tree().create_timer(secs, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot)
	get_tree().quit()
