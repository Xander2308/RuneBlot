extends Node3D
## Rune Blót – der Raubzug.
## Odin packt in seiner Höhle einen Beutel Würfel und wählt, wer mitzieht. Dann zieht das Kriegsvolk
## ohne Halt vom Heimatdorf zum Dorf der Sachsen. Odin greift nur mit Würfeln ein, und der Beutel
## wird unterwegs nicht aufgefüllt: Würfel gegen Leben.

enum S { HUB, DIVE, MARCH, VICTORY, DEFEAT }

# Würfelarten: Form (Die.KINDS), Name, Wirkung, Farbe
const DICE := {
	"banner": {"shape": "d6", "name": "Banner", "text": "Alle sammeln sich dort und halten die Stellung. Dabei stecken sie weniger ein.", "color": Color("f0c46a")},
	"hammer": {"shape": "d6", "name": "Hammer", "text": "Druckwelle schleudert Feinde fort. Wasser tötet.", "color": Color("c4ccd6")},
	"kraft": {"shape": "d8", "name": "Kraftrune", "text": "Kreis: wer darin steht, schlägt härter", "color": Color("e0685a")},
	"schild": {"shape": "d8", "name": "Schildrune", "text": "Kreis: wer ihn betritt, erhält einen Schild", "color": Color("5fd0c4")},
	"fluch": {"shape": "bone", "name": "Fluchknochen", "text": "Kreis: Feinde verlieren Leben. Leichen nähren ihn.", "color": Color("efe6d2")},
	"furcht": {"shape": "d4", "name": "Furchtstein", "text": "Feinde im Umkreis fliehen und sind dabei verwundbar", "color": Color("a493ea")},
	"sog": {"shape": "lode", "name": "Sogstein", "text": "Zieht alle Würfel in der Nähe zu sich", "color": Color("6b7cff")},
}
const DICE_ORDER := ["banner", "hammer", "kraft", "schild", "fluch", "furcht", "sog"]
const STOCK := {"banner": 4, "hammer": 3, "kraft": 3, "schild": 2, "fluch": 3, "furcht": 2, "sog": 1}
const POUCH_BASE := 12
const PARTY_BASE := 6
const ROSTER_SIZE := 10
const BLOOD_BASE := 8 # so viele tote Feinde geben einen Würfel zurück
const SAVE_PATH := "user://runeblot_save.json"
const TRAITS := {
	"berserker": {"name": "Berserker", "text": "schlägt unter halbem Leben anderthalbmal so hart"},
	"zaeh": {"name": "Zäh", "text": "8 Leben mehr"},
	"flink": {"name": "Flink", "text": "schlägt und läuft schneller"},
	"hart": {"name": "Harte Hand", "text": "1 Schaden mehr"},
	"glueck": {"name": "Glückskind", "text": "überlebt den ersten tödlichen Treffer"},
	"blutdurst": {"name": "Blutdurst", "text": "heilt 3 Leben für jeden Getöteten"},
}
const NAMES := ["Bjorn", "Ragna", "Sigrid", "Ulf", "Astrid", "Leif", "Gunnar", "Freya", "Ivar", "Hilda", "Torsten", "Ylva",
	"Erik", "Solveig", "Harald", "Ingrid", "Knut", "Runa", "Sven", "Thyra", "Orm", "Liv", "Egil", "Gerda", "Halvar", "Tove", "Rurik", "Dagny"]
const KIND_NAMES := {"warrior": "Schildkrieger", "spearman": "Speerträger", "archer": "Bogenschütze", "mage": "Runenkundiger"}
const START_KINDS := ["warrior", "warrior", "warrior", "warrior", "spearman", "spearman", "spearman", "archer", "archer", "mage"]
# Kräuterständer: jedes geplünderte Dorf trocknet ein Kraut, jedes Kraut wirkt dauerhaft
const HERBS := [
	{"id": "salbei", "name": "Salbei", "text": "Deine Krieger beginnen mit 2 Leben mehr."},
	{"id": "thymian", "name": "Thymian", "text": "Ein dreizehnter Würfel passt in den Beutel."},
	{"id": "kamille", "name": "Kamille", "text": "Schon sechs tote Feinde bringen einen Würfel zurück."},
	{"id": "majoran", "name": "Majoran", "text": "Ein siebter Krieger zieht mit."},
]
# Jeder Raubzug fällt in eine Jahreszeit; sie verändert die ganze Karte
const SEASONS := [
	{"name": "Frühling", "rule": "Schlamm: Würfel bleiben stecken, wo sie fallen", "zone": 1.0,
		"sun": Color("fff1d0"), "energy": 1.75, "amb": Color(1.0, 1.0, 1.0)},
	{"name": "Sommer", "rule": "Lange Tage: Würfelkreise sind größer", "zone": 1.3,
		"sun": Color("ffd699"), "energy": 2.0, "amb": Color(1.08, 1.0, 0.88)},
	{"name": "Winter", "rule": "Eis: Würfel rutschen weit, Fluchknochen treffen doppelt", "zone": 1.0,
		"sun": Color("cfe0ff"), "energy": 1.3, "amb": Color(0.8, 0.92, 1.25)},
]
# Begegnungen entlang des Weges (s = Wegstrecke, trigger = ab hier beginnt sie)
const ENCOUNTERS := [
	{"id": "ambush", "s": 8.6, "trigger": 6.6, "title": "Hinterhalt im Wald"},
	{"id": "wall", "s": 15.6, "trigger": 12.2, "title": "Schildwall auf der Brücke"},
	{"id": "landing", "s": 20.6, "trigger": 18.9, "title": "Landung am Ufer"},
	{"id": "runner", "s": 24.4, "trigger": 22.2, "title": "Der Bote"},
	{"id": "gate", "s": 29.2, "trigger": 26.4, "title": "Das Tor der Sachsen"},
]
const ZONE_R := 1.3
const BRIEFS := {
	"start": ["So wirft Odin", "Tippe unten auf einen Würfel: die Zeit steht still.", "Tippe dann auf die Stelle, an der er fallen soll."],
	"ambush": ["Hinterhalt im Wald", "Sachsen brechen von beiden Seiten aus dem Wald. Eine zweite Schar folgt von hinten.", "Das Banner sammelt deine Leute. Kraft und Schild wirken dort, wo sie stehen."],
	"wall": ["Schildwall auf der Brücke", "Sachsen sperren die Brücke. Dort kämpfen nur zwei nebeneinander.", "Der Hammer schleudert Feinde ins Wasser. Wasser tötet."],
	"landing": ["Landung am Ufer", "Ein Boot bringt immer wieder zwei Sachsen an Land.", "Triff das Boot mit irgendeinem Würfel, dann ist Schluss."],
	"runner": ["Der Bote", "Ein Bote rennt zum Dorf. Kommt er an, warten am Tor drei Sachsen mehr.", "Hammer, Fluch oder Furcht halten ihn auf. Wirf ihm vor die Füße."],
	"gate": ["Das Tor der Sachsen", "Jarl Æthelred hält das Tor. Solange er lebt, strömt Verstärkung nach.", "Töte den Jarl. Was jetzt im Beutel ist, ist alles, was du hast."],
}
const TEAM_COLORS := [Color("f3ead2"), Color("d2362b")]
const UNIT_NAMES := {"warrior": "Krieger", "spearman": "Speer", "archer": "Bogen", "mage": "Magier"}
const DISC_SEGMENTS := {"warrior": 24, "spearman": 3, "archer": 4, "mage": 6}
const GOLD := Color("f0c46a")
const BONE := Color("f2ecdf")
const BLOOD := Color("9c1f1a")

var state := S.HUB
var env: Environment
var hall: OdinHall
var map: BattleMap
var cam: Camera3D

# Fortschritt (gespeichert)
var wins := 0
var raids := 0
var roster: Array = [] # {name, kind, trait, raids}
var fallen: Array = [] # Namen der Gefallenen
var herbs := 0
var level := 0
var season_i := 0
var pouch_size := POUCH_BASE
var party_size := PARTY_BASE
var blood_need := BLOOD_BASE
var perm_hp := 0

# Vorbereitung
var pouch := {"banner": 3, "hammer": 2, "kraft": 2, "schild": 1, "fluch": 2, "furcht": 1, "sog": 1}
var party: Array[int] = [] # Indizes in roster
var spent: Array[String] = []
var sel_type := "banner"

# Kamera
var cam_map := false
var hub_push := 0.0
var yaw := 0.0
var pitch := -0.82
var dist := 50.0
var dist_target := 50.0
var follow := Vector3.ZERO
var dragging := false
var amb_tint := Color(1, 1, 1)
var shake := 0.0

# Weg und Marsch
var path := PackedVector3Array()
var cum := PackedFloat32Array()
var path_len := 0.0
var wave_s: Array[float] = []
var leader_s := 0.0
var enc_next := 0 # nächste Begegnung, die noch nicht begonnen hat
var enc_open := -1 # laufende Begegnung, deren Ende noch aussteht
var threat := false
var blood := 0
var kills := 0
var jarl: Unit
var runner: Unit
var runner_s := 0.0
var runner_done := false
var boat: Node3D
var boat_pos := Vector3.ZERO
var boat_t := 0.0
var boat_left := 0
var ambush_t := -1.0
var gate_t := -1.0

# Figuren und Würfel
var units: Array[Unit] = []
var dice: Array[Die] = []
var zones: Array[Dictionary] = []
var hand_tex: ImageTexture
var zone_tex: ImageTexture
var field_tex: ImageTexture
var bar_shader: Shader
var aim := Vector3.ZERO
var blot_target: Unit
var armed := false # ein Würfel ist gewählt, die Zeit steht fast still
var pressing := false
var briefing := false
var touch := false
var ui_s := 1.0 # größere Bedienelemente auf Geräten mit Berührung
var ui_brief: Control
var ui_brief_title: Label
var ui_brief_a: Label
var ui_brief_b: Label
var ui_dim: ColorRect
var ui_turn: Label
var drop_cool := 0.0
var hand: MeshInstance3D
var hand_mat: StandardMaterial3D
var reticle: MeshInstance3D
var reticle_mat: StandardMaterial3D
var settle_n := 0
var base_speed := 1.0

# Oberfläche und Klang
var font_title: Font
var font_text: Font
var font_bold: Font
var ui_title: Control
var ui_sub: Label
var ui_info: Label
var ui_pouch: Control
var ui_pouch_counts := {}
var ui_pouch_total: Label
var ui_roster: Control
var ui_roster_list: VBoxContainer
var ui_roster_total: Label
var ui_start: Button
var ui_prompt: Label
var ui_hud: Control
var ui_wave: Label
var ui_rule: Label
var ui_count: Label
var ui_banner: Label
var ui_fade: ColorRect
var ui_go: Button
var ui_tray: HBoxContainer
var clicks: Array[AudioStreamWAV] = []
var players: Array[AudioStreamPlayer] = []
var t := 0.0

# Testhilfen (Kommandozeile)
var auto := false
var auto_t := 0.0
var wins_override := -1
var hold_aim := false
var hold_brief := false
var state_count := {}
var verbose := false
var quit_at_end := false


func _ready() -> void:
	randomize()
	Unit.corpses.clear()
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
	_set_state(S.HUB)


# ---------------------------------------------------------------- Fortschritt und Kriegsvolk

func _new_viking(kind: String) -> Dictionary:
	var used: Array = fallen.duplicate()
	for v: Dictionary in roster:
		used.append(v.name)
	var pool: Array = NAMES.filter(func(n: String) -> bool: return not used.has(n))
	var nm: String = pool.pick_random() if not pool.is_empty() else "%s der Jüngere" % NAMES.pick_random()
	return {"name": nm, "kind": kind, "perk": TRAITS.keys().pick_random(), "raids": 0}


func _fill_roster() -> void:
	## Neue Leute stoßen zum Dorf, bis es wieder zehn sind
	if roster.is_empty():
		for k: String in START_KINDS:
			roster.append(_new_viking(k))
	while roster.size() < ROSTER_SIZE:
		roster.append(_new_viking(["warrior", "warrior", "spearman", "archer", "mage"].pick_random()))


func _load_progress() -> void:
	if wins_override >= 0:
		wins = wins_override
		raids = wins_override
	elif FileAccess.file_exists(SAVE_PATH):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if data is Dictionary:
			var d: Dictionary = data
			wins = int(d.get("wins", 0))
			raids = int(d.get("raids", wins))
			roster = d.get("roster", [])
			fallen = d.get("fallen", [])
	_fill_roster()
	herbs = mini(wins, HERBS.size())
	level = mini(wins, 6)
	season_i = raids % SEASONS.size()
	perm_hp = 2 if herbs >= 1 else 0
	pouch_size = POUCH_BASE + (1 if herbs >= 2 else 0)
	blood_need = BLOOD_BASE - (2 if herbs >= 3 else 0)
	party_size = PARTY_BASE + (1 if herbs >= 4 else 0)
	var ids: Array = []
	var lines: Array[String] = []
	for i in herbs:
		ids.append(HERBS[i].id)
		lines.append("%s: %s" % [HERBS[i].name, HERBS[i].text])
	hall.set_herbs(ids)
	party.clear()
	for i in mini(party_size, roster.size()):
		party.append(i)
	while _pouch_total() < pouch_size:
		pouch["banner"] = int(pouch["banner"]) + 1
	var info := "Raubzug %d  ·  %s  ·  %s" % [raids + 1, SEASONS[season_i].name, SEASONS[season_i].rule]
	if not lines.is_empty():
		info += "\n" + "\n".join(lines)
	if not fallen.is_empty():
		info += "\nGefallen: " + ", ".join(fallen.slice(maxi(0, fallen.size() - 12)))
	ui_info.text = info
	_refresh_pouch()
	_refresh_roster()
	_scale_hub.call_deferred()


func _scale_hub() -> void:
	if not touch:
		return
	await get_tree().process_frame
	await get_tree().process_frame
	ui_pouch.pivot_offset = Vector2(0, ui_pouch.size.y)
	ui_pouch.scale = Vector2(1.22, 1.22)
	ui_roster.pivot_offset = ui_roster.size
	ui_roster.scale = Vector2(1.22, 1.22)


func _save_progress() -> void:
	if wins_override >= 0:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"wins": wins, "raids": raids, "roster": roster, "fallen": fallen}))


func _end_raid(won: bool) -> void:
	## Wer fiel, ist für immer fort; wer heimkehrt, wird zum Veteranen
	var keep: Array = []
	for i in roster.size():
		var v: Dictionary = roster[i]
		if party.has(i):
			var alive := false
			for u in units:
				if u.team == 0 and u.alive and u.get_meta("roster", -1) == i:
					alive = true
			if not alive:
				fallen.append(v.name)
				continue
			v.raids = int(v.raids) + 1
		keep.append(v)
	roster = keep
	raids += 1
	if won:
		wins += 1
	_save_progress()


# ---------------------------------------------------------------- Ablauf

func _allies() -> Array[Unit]:
	return units.filter(func(u: Unit) -> bool: return u.alive and u.team == 0)


func _foes() -> Array[Unit]:
	return units.filter(func(u: Unit) -> bool: return u.alive and u.team == 1 and u.awake)


func _set_state(s: int) -> void:
	state = s
	state_count[S.keys()[s]] = true
	if verbose:
		print("STATE ", S.keys()[s], " allies=", _allies().size(), " kills=", kills, " dice=", _pouch_total(), " t=", snappedf(t, 0.1))
	if s != S.MARCH:
		briefing = false
		if ui_brief:
			ui_brief.visible = false
		_disarm()
	ui_title.visible = s == S.HUB
	ui_pouch.visible = s == S.HUB
	ui_roster.visible = s == S.HUB
	ui_hud.visible = s in [S.MARCH, S.VICTORY, S.DEFEAT]
	ui_tray.visible = s == S.MARCH
	ui_go.visible = s in [S.VICTORY, S.DEFEAT]
	ui_prompt.visible = s in [S.HUB, S.MARCH]
	_refresh_hud()
	if s in [S.VICTORY, S.DEFEAT] and quit_at_end:
		print("RESULT ", S.keys()[s], " allies_left=", _allies().size(), " dice_left=", _pouch_total(), " kills=", kills, " enc=", enc_next, " t=", snappedf(t, 0.1))
		get_tree().quit()


func _refresh_hud() -> void:
	if state == S.HUB:
		if _pouch_total() != pouch_size:
			ui_prompt.text = "Packe %d Würfel in den Beutel" % pouch_size
		elif party.size() != mini(party_size, roster.size()):
			ui_prompt.text = "Wähle %d Krieger für den Raubzug" % mini(party_size, roster.size())
		else:
			ui_prompt.text = "Klicke auf die Schale oder auf Aufbruch"
		if ui_start:
			ui_start.disabled = not _ready_to_go()
			ui_start.modulate.a = 1.0 if _ready_to_go() else 0.4
		return
	ui_count.text = "%d Krieger   ·   Blut %d / %d" % [_allies().size(), blood, blood_need]
	if state == S.MARCH:
		if armed and sel_type == "blot":
			ui_prompt.text = ("BLÓT: %s opfern. Drei Würfel kehren zurück." % blot_target.unit_name) if blot_target != null else "BLÓT: tippe auf einen deiner Krieger. Er stirbt, drei Würfel kehren zurück."
		elif armed:
			ui_prompt.text = "%s: %s  ·  Tippe auf das Ziel" % [DICE[sel_type].name, DICE[sel_type].text]
		elif _pouch_total() == 0:
			ui_prompt.text = "Der Beutel ist leer. Blut oder Blót bringen Würfel zurück."
		else:
			ui_prompt.text = "Tippe auf einen Würfel, um die Zeit anzuhalten" if kills < 12 and raids == 0 else ""


func _press() -> void:
	match state:
		S.HUB:
			_start_map()
		S.VICTORY, S.DEFEAT:
			get_tree().reload_current_scene()


func _ready_to_go() -> bool:
	return _pouch_total() == pouch_size and party.size() == mini(party_size, roster.size())


func _start_map() -> void:
	if not _ready_to_go() or state != S.HUB:
		return
	_set_state(S.DIVE)
	hall.hover_target = 1.0
	_spawn_party()
	_spawn_standing_foes()
	_apply_season()
	_refresh_tray()
	# Fahrt in die Schale, dann durch hellen Dunst hinein in die Welt
	var tw := create_tween()
	tw.tween_property(self, "hub_push", 1.0, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ui_fade, "color:a", 1.0, 0.6).set_delay(0.7)
	await tw.finished
	cam_map = true
	follow = _centroid(_allies())
	dist = 100.0
	dist_target = 42.0
	_update_camera(1.0)
	var out := create_tween()
	out.tween_property(ui_fade, "color:a", 0.0, 0.9)
	await get_tree().create_timer(0.6).timeout
	ui_wave.text = "DER RAUBZUG BEGINNT"
	ui_rule.text = "%s  ·  %s" % [SEASONS[season_i].name, SEASONS[season_i].rule]
	_sound(3, 0.8, 0.7)
	_set_state(S.MARCH)
	if raids == 0:
		_brief("start")
	else:
		_banner(String(SEASONS[season_i].name))


func _apply_season() -> void:
	var s: Dictionary = SEASONS[season_i]
	amb_tint = s.amb
	if map.sun:
		map.sun.light_color = s.sun
		map.sun.light_energy = s.energy


func _spawn_party() -> void:
	leader_s = 0.6
	var d0 := _path_dir(leader_s)
	var n := 0
	for i in party:
		var v: Dictionary = roster[i]
		var u := _spawn(v.kind, 0, _slot(n, leader_s), atan2(d0.x, d0.z))
		u.set_meta("slot", n)
		u.set_meta("roster", i)
		u.unit_name = v.name
		u.max_hp += perm_hp + mini(int(v.raids), 3) * 2
		match String(v.perk):
			"zaeh":
				u.max_hp += 8
			"flink":
				u.base_cd *= 0.8
				u.cd = u.base_cd
				u.speed *= 1.15
			"hart":
				u.atk += 1
			"glueck":
				u.lucky = true
			"blutdurst":
				u.bloodthirst = true
			"berserker":
				u.berserk = true
		u.hp = u.max_hp
		u.set_mode("march")
		var tag: Label3D = u.get_meta("tag")
		tag.text = v.name
		tag.font_size = 30
		tag.visible = true
		n += 1


func _foe(kind: String, pos: Vector3, face: float, hold := 0.0, awake := true) -> Unit:
	var u := _spawn(kind, 1, pos, face)
	u.max_hp = int(round(u.max_hp * (1.0 + 0.08 * level)))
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


func _spawn_standing_foes() -> void:
	## Was man schon von weitem sieht: der Schildwall auf der Brücke und die Wache am Tor
	var ws: float = ENCOUNTERS[1].s
	var back := _path_dir(ws)
	var face := atan2(-back.x, -back.z)
	for row in 2:
		for a: float in [-0.42, 0.42]:
			_foe("saxon", _at(ws - 0.5 + row * 0.7, a), face, 0.9, false)
	_foe("brute", _at(ws + 1.5, 0.0), face, 1.2, false)
	if level >= 2:
		_foe("saxon", _at(ws + 2.2, 0.0), face, 1.2, false)
	var gs: float = ENCOUNTERS[4].s
	back = _path_dir(gs)
	face = atan2(-back.x, -back.z)
	jarl = _foe("brute", _at(gs + 0.3, -1.0), face, 2.6, false)
	jarl.base_scale *= 1.35
	jarl.max_hp = 95 + level * 12
	jarl.hp = jarl.max_hp
	jarl.atk = 6
	for a: float in [-1.6, -0.6, 0.5]:
		_foe("saxon", _at(gs - 0.7, a - 0.8), face, 2.6, false)
	for i in level / 2:
		_foe("saxon", _at(gs - 1.3, -1.2 + i * 0.9), face, 2.6, false)


func _wake(from_s: float, to_s: float) -> void:
	for u in units:
		if u.team == 1 and u.alive and not u.awake:
			var us := _path_s_of(u.position)
			if us >= from_s and us <= to_s:
				u.awake = true


func _trigger(i: int) -> void:
	var e: Dictionary = ENCOUNTERS[i]
	var es: float = e.s
	enc_open = i
	state_count["ENC%d" % i] = true
	ui_wave.text = String(e.title).to_upper()
	_brief(e.id)
	_sound(3, 0.9, 0.6)
	shake = maxf(shake, 0.3)
	if verbose:
		print("ENC ", e.id, " allies=", _allies().size(), " dice=", _pouch_total(), " t=", snappedf(t, 0.1))
	match String(e.id):
		"ambush":
			# Sie brechen von beiden Seiten aus dem Wald
			for k in 4 + level / 2:
				var p := _at(es + randf_range(-0.8, 0.8), randf_range(2.6, 3.4))
				_pop_in(_foe("saxon", p, 0.0))
			for k in 3 + (level + 1) / 2:
				var p := _at(es + randf_range(-0.8, 0.8), randf_range(-2.0, -1.5))
				_pop_in(_foe("saxon", p, 0.0))
			ambush_t = 9.0
		"wall":
			_wake(es - 2.0, es + 3.5)
		"landing":
			# Ein Boot legt an und bringt Nachschub, bis ein Würfel es zerschlägt
			var best := 99.0
			for sign: float in [1.0, -1.0]:
				for k in range(4, 30):
					var p := _at(es, sign * k * 0.25)
					if not map.is_walkable(p.x, p.z):
						if k * 0.25 < best:
							best = k * 0.25
							boat_pos = _at(es, sign * (k * 0.25 + 0.5))
						break
			boat_pos.y = 0.0
			boat = load("res://assets/models/battle/rowboat.glb").instantiate()
			boat.scale = Vector3.ONE * 0.55
			_vertex_material(boat)
			add_child(boat)
			boat.global_position = boat_pos + Vector3(0, -0.05, 0)
			boat_left = 5 + level / 2
			boat_t = 0.5
		"runner":
			var back := _path_dir(es)
			var face := atan2(-back.x, -back.z)
			for a: float in [-0.7, 0.0, 0.7]:
				_pop_in(_foe("saxon", _at(es + 0.4, a), face))
			if level >= 1:
				_pop_in(_foe("brute", _at(es + 1.1, 0.0), face))
			runner = _foe("saxon", _at(es + 1.6, 0.9), 0.0)
			runner.set_mode("march")
			runner.max_hp = 12
			runner.hp = 12
			runner_s = es + 1.6
			runner_done = false
			_pop(runner.position + Vector3(0, 1.2, 0), "Bote!", Color("ff8f7d"), 0.5, 1.6)
		"gate":
			_wake(es - 3.0, path_len + 3.0)
			gate_t = 9.0
			_pop(jarl.position + Vector3(0, 1.7, 0), "Jarl Æthelred", Color("ff8f7d"), 0.55, 2.2)


func _pop_in(u: Unit) -> void:
	u.scale = Vector3.ONE * 0.01
	var grow := u.create_tween()
	grow.tween_interval(randf_range(0.0, 0.4))
	grow.tween_property(u, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _vertex_material(n: Node) -> void:
	for c in n.get_children():
		_vertex_material(c)
	if n is MeshInstance3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.9
		(n as MeshInstance3D).material_override = m


func _tick_march(delta: float) -> void:
	var allies := _allies()
	var foes := _foes()
	threat = not foes.is_empty()
	if allies.is_empty():
		_banner("Dein Volk ist gefallen")
		_end_raid(false)
		_set_state(S.DEFEAT)
		return
	if jarl != null and not jarl.alive:
		# Der Jarl ist tot: die Sachsen fliehen, das Dorf wird geplündert
		for u in foes:
			u.flee_t = 99.0
			u.flee_from = _centroid(allies)
		_end_raid(true)
		if wins <= HERBS.size():
			_banner("Sieg  ·  %s trocknet in Odins Höhle" % HERBS[wins - 1].name)
		else:
			_banner("Das Dorf ist geplündert")
		_sound(4, 0.9, 0.8)
		_set_state(S.VICTORY)
		return
	# Begegnungen beginnen, sobald die Spitze sie erreicht
	if enc_next < ENCOUNTERS.size() and leader_s >= float(ENCOUNTERS[enc_next].trigger):
		_trigger(enc_next)
		enc_next += 1
	# Das Boot bringt Nachschub
	if boat != null and boat_left > 0:
		boat_t -= delta
		if boat_t <= 0.0:
			boat_t = 7.0
			boat_left -= 1
			for k in 2:
				var land := boat_pos.lerp(_at(float(ENCOUNTERS[2].s), 0.0), 0.3 + k * 0.08)
				_pop_in(_foe("saxon", land, 0.0))
			_sound(2, 0.6, 0.9)
	# Hinterhalt: eine zweite Schar fällt dem Trupp in den Rücken
	if ambush_t > 0.0:
		ambush_t -= delta
		if ambush_t <= 0.0:
			var rear := maxf(1.5, leader_s - 3.2)
			for k in 3 + level / 2:
				_pop_in(_foe("saxon", _at(rear + randf_range(-0.4, 0.4), randf_range(-1.2, 1.2)), 0.0))
			_pop(_at(rear, 0.0) + Vector3(0, 1.3, 0), "Von hinten!", Color("ff8f7d"), 0.5, 1.6)
			_sound(3, 0.8, 0.8)
	# Am Tor strömt Verstärkung aus dem Dorf, solange der Jarl lebt
	if gate_t > 0.0:
		gate_t -= delta
		if gate_t <= 0.0:
			gate_t = 9.0 - mini(level, 4) * 0.8
			_pop_in(_foe("saxon", _at(path_len - 0.6, -0.4), 0.0))
	# Der Bote rennt zum Dorf
	if runner != null and not runner_done:
		if not runner.alive:
			runner_done = true
			_pop(runner.position + Vector3(0, 1.0, 0), "Bote gefällt", GOLD, 0.45, 1.6)
		elif runner.flee_t <= 0.0:
			runner_s = maxf(runner_s, _path_s_of(runner.position)) + 1.15 * delta
			runner.goal = _at(runner_s + 0.6, 0.9)
			if runner_s >= path_len - 1.0:
				runner_done = true
				runner.alive = false
				runner.gone = true
				_banner("Der Bote hat das Dorf gewarnt")
				var gs: float = ENCOUNTERS[4].s
				var back := _path_dir(gs)
				for k in 3:
					_foe("saxon", _at(gs - 1.6, -2.0 + k * 0.9), atan2(-back.x, -back.z), 2.6, false)
	# Eine Begegnung ist vorbei, wenn niemand mehr steht: kurze Rast
	foes = _foes()
	threat = not foes.is_empty()
	if enc_open >= 0 and not threat and (boat == null or boat_left <= 0) and ambush_t <= 0.0:
		enc_open = -1
		for u in allies:
			if u.hp < u.max_hp:
				u.hp = mini(u.max_hp, u.hp + 5)
				u.flash = 0.6
		if enc_next < ENCOUNTERS.size():
			ui_wave.text = "WEITER ZUM DORF DER SACHSEN"
			_pop(_centroid(allies) + Vector3(0, 1.4, 0), "Rast: +5 Leben", Color("8fd36a"), 0.42, 1.6)
	# Kämpfen oder marschieren
	var holding := false
	for u in allies:
		if u.hold_t > 0.0:
			holding = true
	if threat:
		for u in allies:
			u.set_mode("fight")
	else:
		var lead_ok := true
		for u in allies:
			if u.hold_t > 0.0:
				u.set_mode("fight")
				continue
			u.set_mode("march")
			u.goal = _slot(u.get_meta("slot"), leader_s)
			if u.position.distance_to(u.goal) > 2.2:
				lead_ok = false
		if lead_ok and not holding and (boat == null or boat_left <= 0):
			leader_s = minf(path_len - 1.4, leader_s + 1.0 * delta)


func _on_died(u: Unit) -> void:
	if u.has_meta("disc"):
		(u.get_meta("disc") as Node3D).visible = false
	if u.has_meta("tag"):
		(u.get_meta("tag") as Node3D).visible = false
	_chips(u.position + Vector3(0, 0.4, 0), BLOOD, 34)
	_chips(u.position + Vector3(0, 0.7, 0), Color("6a100d"), 12)
	_sound(2, 0.8, 0.7)
	shake = maxf(shake, 0.25)
	var on_land: bool = map.height_at(u.position.x, u.position.z) > 0.0
	if on_land:
		# Blut und Leiche bleiben bis zum Ende des Raubzugs
		var b := _mark(field_tex, randf_range(0.34, 0.5), Color("6a100d"), u.position, 0.07)
		_fade(b, 0.78, 0.25)
		Unit.corpses.append(u.position)
	if u.drowned:
		_pop(u.position + Vector3(0, 0.8, 0), "ertrunken", Color("8fc4e8"), 0.4, 1.2)
	if u.team == 1:
		kills += 1
		blood += 1
		if blood >= blood_need:
			blood -= blood_need
			_return_dice(1)
			_pop(u.position + Vector3(0, 1.3, 0), "Blut nährt Odin: +1 Würfel", GOLD, 0.42, 1.8)
			_sound(4, 0.8, 1.2)
	else:
		_pop(u.position + Vector3(0, 1.2, 0), "%s fällt" % u.unit_name, Color("ff8f7d"), 0.42, 1.8)
	_refresh_hud()


func _on_hit(u: Unit, target: Unit, dmg: int) -> void:
	_chips(target.position + Vector3(0, 0.45, 0), BLOOD, 9)
	_sound(1 if u.ranged == "" else 0, 0.35, randf_range(0.75, 0.95))
	_pop(target.position + Vector3(randf_range(-0.18, 0.18), 0.85, 0), str(dmg), BONE if target.team == 1 else Color("ff8f7d"), 0.24, 0.25)
	if u.kind == "brute":
		shake = maxf(shake, 0.3)
	if not target.alive and u.alive and u.bloodthirst:
		u.hp = mini(u.max_hp, u.hp + 3)
		u.flash = 0.6


# ---------------------------------------------------------------- Würfel

func _pouch_total() -> int:
	var n := 0
	for k: String in pouch.keys():
		n += int(pouch[k])
	return n


func _return_dice(n: int) -> void:
	## Verbrauchte Würfel kehren in den Beutel zurück (Blut und Blót)
	for i in n:
		var k := "fluch"
		if not spent.is_empty():
			var j := randi() % spent.size()
			k = spent[j]
			spent.remove_at(j)
		pouch[k] = int(pouch[k]) + 1
	_refresh_tray()


func _time() -> void:
	## Solange ein Würfel gewählt ist oder eine Begegnung angesagt wird, steht die Zeit fast still
	Engine.time_scale = base_speed * (0.04 if (armed or briefing) and state == S.MARCH else 1.0)
	if ui_dim:
		ui_dim.visible = (armed or briefing) and state == S.MARCH


func _select(type: String) -> void:
	## Würfel wählen: die Zeit hält an, bis er geworfen ist. Noch einmal tippen legt ihn zurück.
	if state != S.MARCH:
		return
	if briefing:
		_brief_close()
	if armed and type == sel_type:
		_disarm()
		return
	if type != "blot" and int(pouch.get(type, 0)) <= 0:
		return
	sel_type = type
	armed = true
	pressing = false
	aim = _ground(_focus_target())
	if not touch:
		aim = _aim_point(get_viewport().get_mouse_position())
	hand_mat.albedo_color.a = 0.74 if type != "blot" else 0.0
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
	blot_target = null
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
	if sel_type == "blot":
		var victim := blot_target
		if victim == null or not victim.alive:
			return
		_disarm()
		_blot(victim)
		return
	var at := aim
	var type := sel_type
	armed = false
	pressing = false
	reticle.visible = false
	_time()
	_throw(at, type)


func _brief(key: String) -> void:
	## Ansage vor einer Begegnung: die Zeit steht, bis der Spieler weitergeht oder einen Würfel wählt
	var b: Array = BRIEFS[key]
	ui_brief_title.text = String(b[0]).to_upper()
	ui_brief_a.text = b[1]
	ui_brief_b.text = b[2]
	if auto and not hold_brief:
		return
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


func _place_hand() -> void:
	# Höhe über Grund ausgleichen, damit der Schatten aus Kamerasicht über dem Zielpunkt liegt
	var hy := Vector3(0.75, 0, 0.66).normalized()
	var back := Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z).normalized()
	var want := aim + Vector3(0, 3.0, 0) + back * (3.0 / tan(-pitch)) - hy * 0.6
	hand.global_position = hand.global_position.lerp(want, 0.5)
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.008) * 0.06
	reticle.global_position = aim + Vector3(0, 0.12, 0)
	blot_target = null
	if sel_type == "blot":
		# Das Opfer: der Ring springt auf den nächsten eigenen Krieger
		var best := 1.1
		for u in _allies():
			var dd := Vector2(u.position.x - aim.x, u.position.z - aim.z).length()
			if dd < best:
				best = dd
				blot_target = u
		reticle_mat.albedo_color = Color(2.6, 0.25, 0.2)
		if blot_target != null:
			reticle.global_position = blot_target.position + Vector3(0, 0.12, 0)
		reticle.scale = Vector3(0.5 * pulse, 0.3, 0.5 * pulse)
	else:
		reticle.scale = Vector3(pulse, 0.3, pulse)
		reticle_mat.albedo_color = Color(2.2, 1.8, 0.9)


func _aim_point(screen: Vector2) -> Vector3:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	var hit := follow
	if absf(d.y) > 0.001:
		hit = o + d * ((follow.y - o.y) / d.y)
	return _ground(hit)


func _can_drop() -> bool:
	return state == S.MARCH and cam_map


func _throw(at: Vector3, type: String) -> void:
	## Die Hand öffnet sich: ein Würfel der gewählten Art fällt auf den Zielpunkt
	if int(pouch.get(type, 0)) <= 0:
		return
	pouch[type] = int(pouch[type]) - 1
	spent.append(type)
	var a := randf() * TAU
	var r := sqrt(randf()) * 0.22
	_spawn_die(type, at + Vector3(cos(a) * r, 7.0, sin(a) * r), 0)
	var hy := Vector3(0.75, 0, 0.66).normalized()
	if hand_mat.albedo_color.a < 0.1:
		hand.global_position = at + Vector3(0, 3.0, 0) - hy * 0.6
		hand_mat.albedo_color.a = 0.74
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(hand_mat, "albedo_color:a", 0.0, 0.5)
	_refresh_tray()
	_refresh_hud()


func _blot(u: Unit) -> void:
	## Das Opfer: ein eigener Krieger stirbt, drei Würfel kehren zurück
	_pop(u.position + Vector3(0, 1.5, 0), "BLÓT", Color("ff5a4a"), 0.8, 1.8)
	_chips(u.position + Vector3(0, 0.6, 0), BLOOD, 60)
	shake = maxf(shake, 0.6)
	_sound(3, 1.0, 0.5)
	u.lucky = false
	u.shield = 0
	u.take_hit(9999, u.position + Vector3(0.1, 0, 0.1), 0.6)
	_return_dice(3)


func _spawn_die(type: String, pos: Vector3, chain: int) -> Die:
	var info: Dictionary = DICE[type]
	var d := Die.create(info.shape)
	add_child(d)
	d.body_mat.albedo_color = (info.color as Color).darkened(0.12)
	d.set_ground(season_i)
	d.global_position = pos
	d.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	d.linear_velocity = Vector3(randf_range(-0.8, 0.8), -4.0, randf_range(-0.8, 0.8))
	d.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(10, 22)
	d.set_meta("type", type)
	d.set_meta("chain", chain)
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
	# Erster harter Aufprall: der Boden bebt, und wer darunter steht, wird getroffen
	if d.has_meta("bumped") or strength < 5.0 or d.global_position.y < 0.0:
		return
	d.set_meta("bumped", true)
	var p := d.global_position
	shake = maxf(shake, 0.45)
	_sound(3, 0.9, randf_range(0.9, 1.15))
	_chips(p + Vector3(0, 0.1, 0), Color("a58f66"), 12)
	_shockwave(p, 1.2, Color(1.7, 1.6, 1.4))
	for u in units:
		if u.alive and Vector2(u.position.x - p.x, u.position.z - p.z).length() < 0.8 and absf(u.position.y - p.y) < 1.2:
			if u.team == 1:
				u.take_hit(6, p, 1.0)
				if u.alive:
					u.fling(p, 2.0)
	# Ein Treffer zerschlägt das Boot der Sachsen
	if boat != null and boat_left > 0 and Vector2(p.x - boat_pos.x, p.z - boat_pos.z).length() < 1.7:
		_smash_boat()


func _smash_boat() -> void:
	boat_left = 0
	_pop(boat_pos + Vector3(0, 1.0, 0), "Boot zerschlagen", GOLD, 0.5, 1.8)
	_chips(boat_pos + Vector3(0, 0.3, 0), Color("7a5a3a"), 40)
	shake = maxf(shake, 0.5)
	var tw := boat.create_tween()
	tw.tween_property(boat, "position:y", boat.position.y - 0.9, 1.6)
	tw.parallel().tween_property(boat, "rotation:z", 0.7, 1.6)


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
	var zr: float = ZONE_R * float(SEASONS[season_i].zone)
	var node := _mark(zone_tex, zr, Color(col.r * 1.6, col.g * 1.6, col.b * 1.6), p, 0.13)
	node.scale = Vector3(0.2, 1, 0.2)
	node.create_tween().tween_property(node, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fade(node, 0.9, 0.2)
	var fill := _mark(field_tex, zr, col, p, 0.11)
	_fade(fill, 0.2, 0.4)
	zones.append({"fill": fill, "node": node, "die": d, "pos": p, "type": type, "value": value, "r": zr, "ttl": ttl, "acc": 0.0, "given": []})


func _on_die_settled(d: Die) -> void:
	var p := d.global_position
	var type: String = d.get_meta("type")
	var col: Color = DICE[type].color
	var v := d.value
	_remove_zone_of(d)
	if d.in_water or map.height_at(p.x, p.z) < 0.0:
		_dissolve(d, 0.2)
		return
	settle_n += 1
	_sound(4, 0.6, 1.0 + 0.07 * (settle_n % 9))
	shake = maxf(shake, 0.18)
	var text := ""
	match type:
		"banner":
			# So viele Krieger, wie der Würfel zeigt, eilen her und halten die Stellung
			var list := _allies()
			list.sort_custom(func(a: Unit, b: Unit) -> bool: return a.position.distance_squared_to(p) < b.position.distance_squared_to(p))
			var n := list.size()
			for i in n:
				var u := list[i]
				var ang := TAU * i / maxf(1.0, n)
				u.post = _ground(p + Vector3(cos(ang), 0, sin(ang)) * (0.55 if n > 1 else 0.0))
				u.leash = 1.7
				u.hold_t = 4.0 + v * 2.0
				u.flash = 0.8
			text = "Banner: %d Augenblicke" % int(4 + v * 2)
			_add_zone(d, type, v, 4.0 + v * 2.0)
		"hammer":
			# Druckwelle: alles im Umkreis fliegt nach außen; wer im Wasser landet, ertrinkt
			_shockwave(p, 2.6, Color(1.9, 1.9, 2.0))
			shake = maxf(shake, 0.55)
			_sound(3, 1.0, 0.7)
			for u in units:
				var dd := Vector2(u.position.x - p.x, u.position.z - p.z).length()
				if u.alive and dd < 2.6:
					if u.team == 1:
						u.take_hit(v + 2, p, 0.0)
						if u.alive:
							u.fling(p, (1.5 + v * 0.45) * (1.0 - dd / 4.0))
			text = "Hammer %d" % v
			_dissolve(d, 1.2)
		"kraft":
			text = "Kraft ×%s" % _num(1.0 + v * 0.2)
			_add_zone(d, type, v, 14.0)
		"schild":
			text = "Schild +%d" % (v * 3)
			_add_zone(d, type, v, 14.0)
		"fluch":
			text = "Fluch %d" % ((v + 1) * (2 if season_i == 2 else 1))
			_add_zone(d, type, v, 6.0)
		"furcht":
			var n := 0
			for u in _foes():
				if Vector2(u.position.x - p.x, u.position.z - p.z).length() < 2.8:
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
	_pop(p + Vector3(0, 0.95, 0), text, col, 0.5, 1.5)
	# Höchste Augenzahl: Odins Gunst, der Würfel teilt sich in zwei weitere
	var chain := int(d.get_meta("chain", 0))
	if type != "sog" and v == int(d.face_values.max()) and chain < 2 and not d.has_meta("burst"):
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
		nd.linear_velocity = Vector3(randf_range(-2.6, 2.6), 6.5, randf_range(-2.6, 2.6))


func _magnet(d: Die) -> void:
	## Sogstein: reißt alle Würfel in der Nähe zu sich; sie rollen neu und ihre Kreise stapeln sich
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
	## Kreise wirken fortlaufend: Kraft, solange man darin steht; Schild beim Betreten; Fluch jede Sekunde
	for u in _allies():
		var m := 1.0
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
		u.atk_mult = minf(m, 6.0)
		if u.has_meta("disc"):
			var dm: StandardMaterial3D = (u.get_meta("disc") as MeshInstance3D).material_override
			dm.albedo_color = tint
	var foes := _foes()
	for i in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[i]
		var zp: Vector3 = z.pos
		z.ttl = float(z.ttl) - delta
		if z.type == "fluch":
			z.acc = float(z.acc) + delta
			if float(z.acc) >= 1.0:
				z.acc = 0.0
				# Leichen im Kreis nähren den Fluch
				var dead := 0
				for c in Unit.corpses:
					if Vector2(c.x - zp.x, c.z - zp.z).length() <= float(z.r):
						dead += 1
				var dmg := (int(z.value) + 1 + mini(dead, 4)) * (2 if season_i == 2 else 1)
				for u in foes:
					if u.alive and Vector2(u.position.x - zp.x, u.position.z - zp.z).length() <= float(z.r):
						u.take_hit(dmg, zp, 0.2)
						_pop(u.position + Vector3(0, 0.9, 0), str(dmg), DICE["fluch"].color, 0.26, 0.3)
				var node: MeshInstance3D = z.node
				node.scale = Vector3(1.12, 1, 1.12)
				node.create_tween().tween_property(node, "scale", Vector3.ONE, 0.3)
		if float(z.ttl) <= 0.0:
			_fade(z.fill, 0.0, 0.5, true)
			_fade(z.node, 0.0, 0.5, true)
			_dissolve(z.die, 0.0)
			zones.remove_at(i)


func _focus_target() -> Vector3:
	var c := _centroid(_allies())
	dist_target = lerpf(dist_target, 36.0 if threat else 42.0, 0.02)
	if threat:
		# Im Kampf zieht es den Blick zum Getümmel
		var foes := _foes()
		var near: Array[Unit] = foes.filter(func(u: Unit) -> bool: return u.position.distance_to(c) < 7.0)
		if not near.is_empty():
			return c.lerp(_centroid(near), 0.4)
	return c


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


func _slot(i: int, s: float) -> Vector3:
	# Marschformation: Dreierreihen hinter der Spitze
	var row := i / 3
	var col := i % 3 - 1
	var ss := s - row * 0.55
	var dir := _path_dir(ss)
	var side := Vector3(-dir.z, 0, dir.x)
	var center := _path_pos(ss)
	# Auf Engstellen (Brücke) rückt die Reihe zusammen
	for k: float in [1.0, 0.5, 0.0]:
		var p := center + side * col * 0.48 * k
		if map.is_walkable(p.x, p.z):
			return _ground(p)
	return _ground(center)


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


# ---------------------------------------------------------------- Oberfläche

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


func _build_ui() -> void:
	font_title = load("res://assets/fonts/cinzel-700.woff2")
	font_text = load("res://assets/fonts/alegreya-sans-500.woff2")
	font_bold = load("res://assets/fonts/alegreya-sans-700.woff2")
	touch = touch or DisplayServer.is_touchscreen_available()
	ui_s = 1.4 if touch else 1.0
	var layer := CanvasLayer.new()
	add_child(layer)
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
	ui_sub = _label("Packe den Beutel. Wähle, wer mitzieht. Dann blicke in die Schale.", font_text, 22, Color("cfc7b6"))
	ui_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(ui_sub)
	ui_info = _label("", font_text, 17, Color("b9b2a3"))
	ui_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(ui_info)
	_build_pouch_ui(layer)
	_build_roster_ui(layer)
	# Aufforderung unten in der Mitte
	ui_prompt = _label("", font_text, int(22 * ui_s), BONE)
	ui_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui_prompt.offset_bottom = -26
	ui_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_prompt)
	# Zurück in die Höhle (nach Sieg oder Niederlage)
	ui_go = _panel_button("ZURÜCK ZUR HÖHLE", 320)
	ui_go.custom_minimum_size = Vector2(320, 64)
	ui_go.add_theme_font_override("font", font_title)
	ui_go.add_theme_font_size_override("font_size", 24)
	ui_go.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui_go.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_go.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui_go.offset_bottom = -70
	ui_go.visible = false
	ui_go.pressed.connect(_press)
	layer.add_child(ui_go)
	# Odins Beutel während des Raubzugs: eine Schaltfläche je Würfelart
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
	ui_wave = _label("", font_title, 22, BONE)
	ui_wave.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui_wave.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_wave.offset_top = 26
	hud.add_child(ui_wave)
	ui_rule = _label("", font_text, 18, Color("d9d2c2"))
	ui_rule.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui_rule.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_rule.offset_top = 58
	hud.add_child(ui_rule)
	ui_count = _label("", font_text, 22, Color("e6dfcf"))
	ui_count.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ui_count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui_count.offset_top = 26
	ui_count.offset_right = -36
	hud.add_child(ui_count)
	# Ansage vor einer Begegnung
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
	# Hinweis für hochkant gehaltene Geräte
	ui_turn = _label("Bitte das Gerät quer halten", font_title, 40, BONE)
	ui_turn.set_anchors_preset(Control.PRESET_CENTER)
	ui_turn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_turn.visible = false
	layer.add_child(ui_turn)
	ui_banner = _label("", font_title, 56, GOLD)
	ui_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_banner.offset_top = 96
	ui_banner.modulate.a = 0.0
	ui_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_banner)
	# Heller Dunst für den Übergang von der Höhle in die Welt
	ui_fade = ColorRect.new()
	ui_fade.color = Color(0.86, 0.9, 0.96, 0.0)
	ui_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_fade)


func _build_pouch_ui(layer: CanvasLayer) -> void:
	# Odins Beutel: die Würfel für den ganzen Raubzug
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _glass())
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 40
	panel.offset_bottom = -40
	layer.add_child(panel)
	ui_pouch = panel
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	panel.add_child(v)
	var head := _label("ODINS BEUTEL", font_title, 21, BONE)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(head)
	for k: String in DICE_ORDER:
		var info: Dictionary = DICE[k]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		v.add_child(row)
		var chip := ColorRect.new()
		chip.color = info.color
		chip.custom_minimum_size = Vector2(14, 14)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(chip)
		var tvb := VBoxContainer.new()
		tvb.add_theme_constant_override("separation", -3)
		tvb.custom_minimum_size = Vector2(380, 0)
		row.add_child(tvb)
		var nm := _label(info.name, font_bold, 19, BONE)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tvb.add_child(nm)
		var ds := _label(info.text, font_text, 15, Color("b9b2a3"))
		ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tvb.add_child(ds)
		var minus := _panel_button("−", 40)
		minus.pressed.connect(_pouch_change.bind(k, -1))
		row.add_child(minus)
		var cnt := _label("", font_bold, 19, BONE)
		cnt.custom_minimum_size = Vector2(50, 0)
		cnt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(cnt)
		ui_pouch_counts[k] = cnt
		var plus := _panel_button("+", 40)
		plus.pressed.connect(_pouch_change.bind(k, 1))
		row.add_child(plus)
	ui_pouch_total = _label("", font_text, 18, GOLD)
	ui_pouch_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(ui_pouch_total)


func _pouch_change(kind: String, delta: int) -> void:
	var n := int(pouch[kind]) + delta
	if n < 0 or n > int(STOCK[kind]) or (delta > 0 and _pouch_total() >= pouch_size):
		return
	pouch[kind] = n
	_sound(0, 0.3, 1.2 if delta > 0 else 0.9)
	_refresh_pouch()


func _refresh_pouch() -> void:
	for k: String in DICE_ORDER:
		(ui_pouch_counts[k] as Label).text = "%d / %d" % [int(pouch[k]), int(STOCK[k])]
	ui_pouch_total.text = "%d von %d Würfeln  ·  der Beutel wird unterwegs nicht aufgefüllt" % [_pouch_total(), pouch_size]
	ui_pouch_total.add_theme_color_override("font_color", GOLD if _pouch_total() == pouch_size else Color("cfc7b6"))
	_refresh_hud()


func _build_roster_ui(layer: CanvasLayer) -> void:
	# Das Heimatdorf: wer zieht mit?
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _glass())
	panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -40
	panel.offset_bottom = -40
	layer.add_child(panel)
	ui_roster = panel
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	panel.add_child(v)
	var head := _label("KRIEGSVOLK", font_title, 21, BONE)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(head)
	ui_roster_list = VBoxContainer.new()
	ui_roster_list.add_theme_constant_override("separation", 4)
	v.add_child(ui_roster_list)
	ui_roster_total = _label("", font_text, 18, GOLD)
	ui_roster_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(ui_roster_total)
	# Aufbruch: führt wie der Klick auf die Schale in die Welt
	ui_start = _panel_button("AUFBRUCH", 300)
	ui_start.custom_minimum_size = Vector2(300, 54)
	ui_start.add_theme_font_override("font", font_title)
	ui_start.add_theme_font_size_override("font_size", 22)
	ui_start.pressed.connect(_start_map)
	v.add_child(ui_start)


func _roster_toggle(i: int) -> void:
	if party.has(i):
		party.erase(i)
	elif party.size() < party_size:
		party.append(i)
	else:
		return
	_sound(0, 0.3, 1.1)
	_refresh_roster()


func _refresh_roster() -> void:
	for c in ui_roster_list.get_children():
		c.queue_free()
	for i in roster.size():
		var v: Dictionary = roster[i]
		var on := party.has(i)
		var perk: Dictionary = TRAITS[v.perk]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(470, 44)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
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
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(row)
		var vet := " " + "I".repeat(mini(int(v.raids), 3)) if int(v.raids) > 0 else ""
		var nm := _label(String(v.name) + vet, font_bold, 19, BONE if on else Color("b9b2a3"))
		nm.custom_minimum_size = Vector2(110, 0)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(nm)
		var kd := _label(KIND_NAMES[v.kind], font_text, 16, Color("cfc7b6"))
		kd.custom_minimum_size = Vector2(112, 0)
		kd.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		kd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(kd)
		var pk := _label("%s: %s" % [perk.name, perk.text], font_text, 14, Color("b9b2a3"))
		pk.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		pk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pk)
		b.pressed.connect(_roster_toggle.bind(i))
		ui_roster_list.add_child(b)
	var need := mini(party_size, roster.size())
	ui_roster_total.text = "%d von %d ziehen mit  ·  wer fällt, kehrt nie zurück" % [party.size(), need]
	ui_roster_total.add_theme_color_override("font_color", GOLD if party.size() == need else Color("cfc7b6"))
	_refresh_hud()


func _refresh_tray() -> void:
	for c in ui_tray.get_children():
		c.queue_free()
	var list: Array = DICE_ORDER.duplicate()
	list.append("blot")
	for k: String in list:
		var is_blot := k == "blot"
		var count := 1 if is_blot else int(pouch[k])
		var col: Color = Color("ff5a4a") if is_blot else DICE[k].color
		var on := armed and k == sel_type
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(int(92 * ui_s), int(70 * ui_s))
		b.disabled = count <= 0
		for st: String in ["normal", "hover", "pressed", "disabled"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(col.r * 0.3, col.g * 0.3, col.b * 0.3, 0.92 if count > 0 else 0.35)
			if on:
				sb.bg_color = Color(col.r * 0.6, col.g * 0.6, col.b * 0.6, 0.95)
			sb.border_color = Color(1, 1, 1, 0.95) if on else Color(col.r, col.g, col.b, 0.6 if count > 0 else 0.2)
			sb.set_border_width_all(3 if on else 1)
			sb.set_corner_radius_all(10)
			b.add_theme_stylebox_override(st, sb)
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", -4)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var cnt := _label("+3" if is_blot else str(count), font_title, int(26 * ui_s), col if count > 0 else Color(1, 1, 1, 0.3))
		cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(cnt)
		var short := "Blót" if is_blot else String(DICE[k].name).replace("rune", "").replace("knochen", "").replace("stein", "")
		var nm := _label(short, font_text, int(15 * ui_s), BONE if count > 0 else Color(1, 1, 1, 0.3))
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(nm)
		b.pressed.connect(_select.bind(k))
		ui_tray.add_child(b)


# ---------------------------------------------------------------- Eingabe und Schleife

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_SPACE or e.keycode == KEY_ENTER:
			_press()
		elif state == S.MARCH and e.keycode >= KEY_1 and e.keycode <= KEY_7:
			_select(DICE_ORDER[e.keycode - KEY_1])
		elif state == S.MARCH and e.keycode == KEY_8:
			_select("blot")
		elif state == S.MARCH and e.keycode == KEY_ESCAPE:
			_disarm()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT and state == S.HUB:
			if e.pressed and _bowl_hover():
				_start_map()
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
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			dragging = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist_target = maxf(32.0, dist_target - 4.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist_target = minf(100.0, dist_target + 4.0)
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
	# Schlafende Feinde (noch nicht erreichte Begegnungen) sehen niemanden und werden nicht gesehen
	var active: Array[Unit] = []
	var lone: Array[Unit] = []
	for u in units:
		if u.team == 0 or u.awake:
			active.append(u)
	for u in units:
		u.tick(delta, active if (u.team == 0 or u.awake) else lone)
	drop_cool = maxf(0.0, drop_cool - delta)
	if state == S.MARCH:
		_tick_zones(delta)
		_tick_march(delta)
		_auto(delta)
	if state != S.HUB and Engine.get_physics_frames() % 20 == 0 and not armed:
		_refresh_hud()


func _auto(delta: float) -> void:
	## Automatik für Tests: wirft ins Getümmel, ohne zu opfern
	if not auto or state != S.MARCH:
		return
	if hold_aim:
		if not armed and threat:
			_select("hammer")
		if armed:
			aim = _ground(_centroid(_foes()))
		return
	auto_t += delta
	if not threat or auto_t < 2.4 or _pouch_total() == 0:
		return
	var c := _centroid(_allies())
	var near: Array[Unit] = _foes().filter(func(u: Unit) -> bool: return u.position.distance_to(c) < 6.5)
	var chase := runner != null and not runner_done and runner.alive
	if near.size() < 2 and not chase:
		return
	auto_t = 0.0
	var types: Array = DICE_ORDER.filter(func(k: String) -> bool: return int(pouch[k]) > 0 and k != "sog")
	if types.is_empty():
		return
	sel_type = types.pick_random()
	var fc := _centroid(near) if not near.is_empty() else c
	var target := fc
	if sel_type == "banner":
		target = c
	elif sel_type == "kraft" or sel_type == "schild":
		target = c.lerp(fc, 0.35)
	elif chase and randf() < 0.6:
		target = runner.position + _path_dir(runner_s) * 0.9
	_throw(_ground(target), sel_type)


func _process(delta: float) -> void:
	t += delta
	_update_bars()
	_update_camera(minf(1.0, delta * 5.0))
	if armed:
		_place_hand()
		_refresh_hud()
	hall.animate(t)
	if state == S.HUB:
		var over := _bowl_hover() and _ready_to_go()
		hall.hover_target = 1.0 if over else 0.0
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if over else Input.CURSOR_ARROW)
		if auto:
			_press()
	else:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if ui_prompt.visible:
		ui_prompt.modulate.a = 1.0 if armed else 0.7 + sin(t * 2.6) * 0.3
	if Engine.get_process_frames() % 30 == 0:
		var ws := get_window().size
		ui_turn.visible = ws.y > ws.x


# ---------------------------------------------------------------- Testhilfen
# godot -- --shot=/pfad.png [--shot-state=MARCH] [--shot-enc=1] [--shot-time=1.5] [--auto] [--hold-aim]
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
		elif a.begins_with("--shot-enc="):
			wait_key = "ENC" + a.substr(11)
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
