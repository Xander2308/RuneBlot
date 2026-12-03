extends Node3D
## Rune Blót – Spielablauf.
## Odins Höhle ist der Ort der Planung: Würfelbeutel wählen, dann ein Klick auf die Schale.
## In der Welt zieht das Volk von Stadt zu Stadt. An drei Stellen bildet sich ein Runenkreis:
## aufstellen, Odins Hand wirft ihren Schatten, die Würfel fallen und wirken dort, wo sie landen.

signal reward_picked

enum S { HUB, DIVE, MARCH, ARENA, PLACE, DICE, FIGHT, AFTER, GOAL, VICTORY, DEFEAT, REWARD }

const BAG := {"d6": 3, "d4": 2, "d8": 2, "bone": 3} # Vorrat in Odins Höhle
const BAG_BASE := 6 # so viele Würfel dürfen mit auf die Karte
const SAVE_PATH := "user://runeblot_save.json"
# Kräuterständer: jeder Sieg trocknet ein neues Kraut, jedes Kraut wirkt dauerhaft
const HERBS := [
	{"id": "salbei", "name": "Salbei", "text": "Deine Krieger beginnen mit 2 Leben mehr."},
	{"id": "thymian", "name": "Thymian", "text": "Ein siebter Würfel passt in den Beutel."},
	{"id": "kamille", "name": "Kamille", "text": "Der Frühling heilt 3 Leben mehr."},
	{"id": "majoran", "name": "Majoran", "text": "Odins Gabe bietet vier statt drei Möglichkeiten."},
]
const DIE_INFO := {
	"d6": {"name": "Kraftwürfel", "text": "stärkt den Angriff eigener Krieger im Umkreis", "color": Color("f0c46a")},
	"d4": {"name": "Eilstein", "text": "eigene Krieger im Umkreis schlagen schneller", "color": Color("5fd0c4")},
	"d8": {"name": "Schildrune", "text": "eigene Krieger im Umkreis erhalten einen Schild", "color": Color("e0685a")},
	"bone": {"name": "Fluchknochen", "text": "verletzt Feinde im Umkreis", "color": Color("efe6d2")},
}
const SEASONS := [
	{"name": "Frühling", "buff": "Erwachen: deine Krieger heilen 5 Leben", "debuff": "Schlamm: Würfel wirken in kleinerem Umkreis",
		"field": Color("cfe3a4"), "sun": Color("fff1d0"), "energy": 1.7, "amb": Color(1.0, 1.0, 1.0)},
	{"name": "Sommer", "buff": "Kampfeslust: deine Krieger schlagen 25 % härter", "debuff": "Heerzug: zwei Feinde mehr",
		"field": Color("dcc592"), "sun": Color("ffd699"), "energy": 2.0, "amb": Color(1.08, 1.0, 0.88)},
	{"name": "Winter", "buff": "Frost: Fluchknochen treffen doppelt", "debuff": "Kälte: deine Krieger schlagen langsamer",
		"field": Color("f1f5fb"), "sun": Color("cfe0ff"), "energy": 1.25, "amb": Color(0.8, 0.92, 1.25)},
]
const WARBAND := ["warrior", "warrior", "warrior", "spearman", "spearman", "archer", "archer", "mage"]
const MELEE := ["warrior", "spearman", "saxon", "brute"]
const SPOTS := 3
const REWARDS := {
	"die_d6": {"title": "Kraftwürfel", "text": "Ein weiterer Kraftwürfel fällt ab jetzt in jedem Kampf."},
	"die_d4": {"title": "Eilstein", "text": "Ein weiterer Eilstein fällt ab jetzt in jedem Kampf."},
	"die_d8": {"title": "Schildrune", "text": "Eine weitere Schildrune fällt ab jetzt in jedem Kampf."},
	"die_bone": {"title": "Fluchknochen", "text": "Ein weiterer Fluchknochen fällt ab jetzt in jedem Kampf."},
	"unit_warrior": {"title": "Ein Krieger", "text": "Ein Schildkrieger schließt sich deinem Volk an."},
	"unit_spearman": {"title": "Ein Speerträger", "text": "Ein Speerträger mit großer Reichweite stößt dazu."},
	"unit_archer": {"title": "Eine Bogenschützin", "text": "Sie trifft aus der Ferne, hält aber wenig aus."},
	"unit_mage": {"title": "Ein Runenkundiger", "text": "Seine Blitze treffen hart, aber selten."},
	"heal": {"title": "Met und Rast", "text": "Alle deine Krieger werden vollständig geheilt."},
	"sharpen": {"title": "Geschärfte Klingen", "text": "Alle deine Krieger richten dauerhaft 1 Schaden mehr an."},
	"tough": {"title": "Zähes Volk", "text": "Alle deine Krieger erhalten dauerhaft 4 Leben mehr."},
}
const ARENA_R := 3.3 # Runenkreis um den Kampfbereich, zugleich Wand für die Würfel
const ZONE_R := 1.05 # Wirkradius eines gelandeten Würfels
const CELL := 0.62 # Rastermaß für die Aufstellung
const TEAM_COLORS := [Color("f3ead2"), Color("d2362b")]
const UNIT_NAMES := {"warrior": "Krieger", "spearman": "Speer", "archer": "Bogen", "mage": "Magier"}
const GOLD := Color("f0c46a")
const BONE := Color("f2ecdf")

var state := S.HUB
var wave_i := 0 # Ort auf der Karte
var bag_size := BAG_BASE
var wins := 0
var herbs := 0 # Anzahl getrockneter Kräuter
var ui_herbs: Label
var ui_sub: Label
var ui_go: Button
var season_i := 0
var amb_tint := Color(1, 1, 1)
var snow: CPUParticles3D
var ui_season: Label
var ui_reward: Control
var reward_keys: Array[String] = []
var perm_atk := 0
var perm_hp := 0
var env: Environment
var hall: OdinHall
var map: BattleMap
var cam: Camera3D

# Kamera
var cam_map := false
var hub_push := 0.0
var yaw := 0.0
var pitch := -0.82
var dist := 56.0
var dist_target := 56.0
var follow := Vector3.ZERO
var dragging := false

# Weg
var path := PackedVector3Array()
var cum := PackedFloat32Array()
var path_len := 0.0
var wave_s: Array[float] = []
var leader_s := 0.0
var leader_target := 0.0
var march_t := 0.0

# Figuren, Würfel, Arena
var units: Array[Unit] = []
var dice: Array[Die] = []
var chosen := {"d6": 2, "d4": 1, "d8": 1, "bone": 2}
var ring_tex: ImageTexture
var hand_tex: ImageTexture
var zone_tex: ImageTexture
var field_tex: ImageTexture
var arena := {}
var cells: Array[Dictionary] = []
var zones: Array[MeshInstance3D] = []
var hover_cell := -1
var press_cell := -1
var bar_shader: Shader
var level := 0 # Schwierigkeit: steigt mit jedem Sieg
var sel_cell := -1
var throw_log: Array[String] = []

# Oberfläche und Klang
var font_title: Font
var font_text: Font
var font_bold: Font
var ui_title: Control
var ui_bag: Control
var ui_bag_counts := {}
var ui_bag_total: Label
var ui_prompt: Label
var ui_hud: Control
var ui_wave: Label
var ui_count: Label
var ui_banner: Label
var ui_log: RichTextLabel
var ui_fade: ColorRect
var clicks: Array[AudioStreamWAV] = []
var players: Array[AudioStreamPlayer] = []
var t := 0.0

# Testhilfen (Kommandozeile)
var auto := false
var wins_override := -1
var state_count := {}
var auto_t := 0.0
var verbose := false
var quit_at_end := false


func _ready() -> void:
	randomize()
	env = Environment.new()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# Die Höhle liegt weit weg von der Kampfwelt; in ihrer Schale steht nur eine Miniatur
	hall = OdinHall.new()
	hall.position = Vector3(0, 0, -3000)
	add_child(hall)
	hall.build()
	hall.setup_environment(env)
	map = BattleMap.new()
	map.water_r = 46.0 # offenes Meer statt Schalenrand
	add_child(map)
	map.build()
	if map.sun:
		map.sun.light_volumetric_fog_energy = 0.0
	_prepare_path()
	_build_camera()
	_build_sound()
	_build_ui()
	ring_tex = _make_ring_texture()
	hand_tex = _make_hand_texture()
	ring_tex = _white(ring_tex)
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
	_read_args()
	_load_progress()
	_spawn_all()
	_set_state(S.HUB)


# ---------------------------------------------------------------- Weg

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


# ---------------------------------------------------------------- Figuren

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
	cm.top_radius = 0.2 if kind != "brute" else 0.27
	cm.bottom_radius = cm.top_radius
	cm.height = 0.02
	cm.radial_segments = 20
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


func _spawn_all() -> void:
	# Das eigene Volk wartet am Tor der ersten Stadt
	leader_s = 0.5
	var d0 := _path_dir(leader_s)
	for i in WARBAND.size():
		var u := _spawn(WARBAND[i], 0, _slot(i, leader_s), atan2(d0.x, d0.z))
		u.set_meta("slot", i)
		u.max_hp += perm_hp
		u.hp = u.max_hp
	# Die Gegner des Frühlings stehen schon an ihren Plätzen
	for w in SPOTS:
		_spawn_foes(w, 0)


func _fight_id() -> int:
	return wave_i * 3 + season_i


func _spawn_foes(spot: int, season: int) -> void:
	var c: Vector3 = map.wave_spots[spot]
	var dir := _path_dir(wave_s[spot])
	var side := Vector3(-dir.z, 0, dir.x)
	var list: Array[String] = []
	for i in 3 + spot + season + (2 if season == 1 else 0) + (level + 1) / 2:
		list.append("saxon")
	for i in (1 if spot >= 1 else 0) + (1 if season == 2 else 0):
		list.append("brute")
	for kind in list:
		var pos := c + dir * 1.2
		for attempt in 20:
			var cand := c + dir * randf_range(0.7, 2.6) + side * randf_range(-2.2, 2.2)
			if cand.distance_to(c) < ARENA_R - 0.6 and map.is_walkable(cand.x, cand.z):
				pos = cand
				break
		var u := _spawn(kind, 1, pos, atan2(-dir.x, -dir.z))
		u.set_meta("wave", spot * 3 + season)
		u.max_hp = int(round(u.max_hp * (1.0 + 0.08 * level)))
		u.hp = u.max_hp
		if season > 0:
			# Neue Feinde erscheinen mit einem kurzen Aufleuchten
			u.flash = 1.0
			_chips(pos + Vector3(0, 0.3, 0), Color("d2362b"), 6)


func _start_season() -> void:
	## Wetter, Licht und Wirkung der Jahreszeit
	var s: Dictionary = SEASONS[season_i]
	if map.sun:
		var tw := create_tween()
		tw.tween_property(map.sun, "light_color", s.sun, 1.2)
		tw.parallel().tween_property(map.sun, "light_energy", s.energy, 1.2)
		tw.parallel().tween_property(self, "amb_tint", s.amb, 1.2)
	if not arena.is_empty():
		var fm: StandardMaterial3D = (arena.field as MeshInstance3D).material_override
		var col: Color = s.field
		create_tween().tween_property(fm, "albedo_color", Color(col.r, col.g, col.b, 0.85 if season_i == 2 else 0.62), 1.2)
		if season_i == 2:
			if snow == null:
				snow = CPUParticles3D.new()
				snow.amount = 220
				snow.lifetime = 4.5
				snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
				snow.emission_box_extents = Vector3(6.5, 0.2, 6.5)
				snow.direction = Vector3(0.3, -1, 0.1)
				snow.spread = 12.0
				snow.gravity = Vector3.ZERO
				snow.initial_velocity_min = 1.2
				snow.initial_velocity_max = 1.9
				var q := QuadMesh.new()
				q.size = Vector2(0.07, 0.07)
				var qm := StandardMaterial3D.new()
				qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
				qm.albedo_color = Color(1, 1, 1, 0.9)
				qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				q.material = qm
				snow.mesh = q
				add_child(snow)
			var ac: Vector3 = arena.center
			snow.position = _ground(ac) + Vector3(0, 6.0, 0)
			snow.emitting = true
		elif snow:
			snow.emitting = false
	if season_i == 0:
		for u in _allies():
			u.hp = mini(u.max_hp, u.hp + (8 if herbs >= 3 else 5))
	_refresh_hud()


func _next_season() -> void:
	## Am selben Ort wechselt die Jahreszeit im Zeitraffer, neue Feinde rücken an
	_clear_round()
	for u in _allies():
		u.set_mode("idle")
		u.reset_buffs()
	season_i += 1
	throw_log.clear()
	ui_log.text = ""
	_set_state(S.AFTER)
	_banner(SEASONS[season_i].name)
	_start_season()
	await get_tree().create_timer(1.6).timeout
	_spawn_foes(wave_i, season_i)
	_set_state(S.ARENA)
	var c: Vector3 = arena.center
	var dir: Vector3 = arena.dir
	var side: Vector3 = arena.side
	_build_cells(c, dir, side)
	await get_tree().create_timer(0.8).timeout
	_set_state(S.PLACE)


func _allies() -> Array[Unit]:
	return units.filter(func(u: Unit) -> bool: return u.alive and u.team == 0)


func _foes(w := -1) -> Array[Unit]:
	return units.filter(func(u: Unit) -> bool: return u.alive and u.team == 1 and (w < 0 or u.get_meta("wave") == w))


func _centroid(list: Array[Unit]) -> Vector3:
	if list.is_empty():
		return follow
	var c := Vector3.ZERO
	for u in list:
		c += u.position
	return c / list.size()


func _on_died(u: Unit) -> void:
	if u.has_meta("disc"):
		(u.get_meta("disc") as Node3D).visible = false
	_chips(u.position + Vector3(0, 0.4, 0), Color("9c1f1a"), 14)
	_sound(2, 0.8, 0.7)


func _on_hit(u: Unit, target: Unit, _dmg: int) -> void:
	_chips(target.position + Vector3(0, 0.45, 0), Color("9c1f1a"), 4)
	_sound(1 if u.ranged == "" else 0, 0.35, randf_range(0.75, 0.95))


# ---------------------------------------------------------------- Ablauf

func _set_state(s: int) -> void:
	state = s
	state_count[s] = int(state_count.get(s, 0)) + 1
	if verbose:
		print("STATE ", S.keys()[s], " wave=", wave_i, " allies=", _allies().size(), " foes=", _foes().size(), " t=", snappedf(t, 0.1))
	ui_title.visible = s == S.HUB
	ui_herbs.visible = s == S.HUB
	ui_go.visible = s in [S.PLACE, S.VICTORY, S.DEFEAT]
	ui_go.text = "ODIN WÜRFELT" if s == S.PLACE else "ZURÜCK ZUR HÖHLE"
	ui_bag.visible = s == S.HUB
	ui_hud.visible = s != S.HUB and s != S.DIVE
	ui_prompt.visible = s in [S.HUB, S.PLACE, S.VICTORY, S.DEFEAT]
	match s:
		S.PLACE:
			ui_prompt.text = "Stelle deine Krieger auf, dann lass Odin würfeln"
		S.VICTORY, S.DEFEAT:
			ui_prompt.text = ""
	_show_tags(s == S.PLACE)
	_refresh_hud()
	if s in [S.VICTORY, S.DEFEAT] and quit_at_end:
		print("RESULT ", S.keys()[s], " allies_left=", _allies().size(), " t=", snappedf(t, 0.1))
		get_tree().quit()


func _load_progress() -> void:
	if wins_override >= 0:
		wins = wins_override
	elif FileAccess.file_exists(SAVE_PATH):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if data is Dictionary:
			wins = int((data as Dictionary).get("wins", 0))
	herbs = mini(wins, HERBS.size())
	level = mini(wins, 6)
	var ids: Array = []
	var lines: Array[String] = []
	for i in herbs:
		ids.append(HERBS[i].id)
		lines.append("%s  ·  %s" % [HERBS[i].name, HERBS[i].text])
	hall.set_herbs(ids)
	if herbs >= 1:
		perm_hp = 2
	if herbs >= 2:
		bag_size = BAG_BASE + 1
	if lines.is_empty():
		ui_herbs.text = "Der Kräuterständer ist leer. Jeder Sieg trocknet ein neues Kraut."
	else:
		ui_herbs.text = "GETROCKNETE KRÄUTER\n" + "\n".join(lines)
	if wins > 0:
		ui_sub.text = "Raubzug %d  ·  Wähle Odins Würfel. Dann blicke in die Schale." % (wins + 1)
	_refresh_bag()


func _save_progress() -> void:
	if wins_override >= 0:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"wins": wins}))


func _show_tags(on: bool) -> void:
	for u in units:
		if u.has_meta("tag"):
			(u.get_meta("tag") as Label3D).visible = on and u.alive


func _refresh_hud() -> void:
	if state == S.HUB:
		ui_prompt.text = "Klicke auf die Schale" if _bag_total() == bag_size else "Wähle %d Würfel für diese Karte" % bag_size
		return
	ui_wave.text = "DER WEG IST FREI" if state in [S.GOAL, S.VICTORY] else "ORT  %d  VON  %d   ·   %s" % [mini(wave_i + 1, SPOTS), SPOTS, String(SEASONS[season_i].name).to_upper()]
	ui_count.text = "%d Krieger" % _allies().size()
	var in_arena := not arena.is_empty()
	ui_season.visible = in_arena
	if in_arena:
		ui_season.text = "+  %s\n−  %s" % [SEASONS[season_i].buff, SEASONS[season_i].debuff]


func _press() -> void:
	match state:
		S.HUB:
			_start_map()
		S.PLACE:
			_cast_dice()
		S.VICTORY, S.DEFEAT:
			get_tree().reload_current_scene()


func _start_map() -> void:
	if _bag_total() != bag_size:
		return
	_set_state(S.DIVE)
	hall.hover_target = 1.0
	# Fahrt in die Schale, dann durch hellen Dunst hinein in die Welt
	var tw := create_tween()
	tw.tween_property(self, "hub_push", 1.0, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ui_fade, "color:a", 1.0, 0.6).set_delay(0.7)
	await tw.finished
	cam_map = true
	follow = _centroid(_allies())
	dist = 105.0
	dist_target = 56.0
	_update_camera(1.0)
	var out := create_tween()
	out.tween_property(ui_fade, "color:a", 0.0, 0.9)
	await get_tree().create_timer(0.5).timeout
	_begin_march()


func _begin_march() -> void:
	leader_target = maxf(leader_s, wave_s[wave_i] - 1.0)
	march_t = 0.0
	dist_target = 56.0
	for u in _allies():
		u.set_mode("march")
	_set_state(S.MARCH)


func _open_arena() -> void:
	_set_state(S.ARENA)
	dist_target = 44.0
	var c: Vector3 = map.wave_spots[wave_i]
	var dir := _path_dir(wave_s[wave_i])
	var side := Vector3(-dir.z, 0, dir.x)
	# Kampffeld und Runenkreis liegen als leuchtende Flächen auf dem Boden
	var field := _mark(field_tex, ARENA_R, SEASONS[0].field, c, 0.06)
	_fade(field, 0.62, 0.8)
	var ring := _mark(ring_tex, ARENA_R, Color(1.8, 1.4, 0.7), c, 0.1)
	ring.scale = Vector3(0.05, 1, 0.05)
	ring.create_tween().tween_property(ring, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fade(ring, 1.0, 0.3)
	_sound(2, 0.6, 1.4)
	# Unsichtbare Wand: hält die Würfel im Kreis
	var wall := StaticBody3D.new()
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.3
	pm.friction = 0.2
	wall.physics_material_override = pm
	var n := 20
	for i in n:
		var a := TAU * i / n
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(TAU * (ARENA_R - 0.35) / n * 1.15, 18.0, 0.5)
		cs.shape = box
		cs.position = Vector3(cos(a), 0, sin(a)) * (ARENA_R - 0.35) + Vector3(0, 8.0, 0)
		cs.rotation.y = -a + PI / 2
		wall.add_child(cs)
	wall.position = _ground(c)
	add_child(wall)
	arena = {"center": c, "dir": dir, "side": side, "ring": ring, "wall": wall, "field": field}
	season_i = 0
	_start_season()
	_build_cells(c, dir, side)
	await get_tree().create_timer(0.9).timeout
	_set_state(S.PLACE)


func _build_cells(c: Vector3, dir: Vector3, side: Vector3) -> void:
	# Unsichtbares Raster, sichtbar nur während der Aufstellung: die eigene Hälfte des Kreises
	cells.clear()
	hover_cell = -1
	sel_cell = -1
	for j in range(0, 6):
		for i in range(-5, 6):
			var p := c - dir * (0.45 + j * CELL) + side * i * CELL
			if p.distance_to(c) > ARENA_R - 0.25 or not map.is_walkable(p.x, p.z):
				continue
			var mi := MeshInstance3D.new()
			var pmesh := PlaneMesh.new()
			pmesh.size = Vector2(CELL * 0.86, CELL * 0.86)
			mi.mesh = pmesh
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.0)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var g := _ground(p)
			mi.position = g + Vector3(0, 0.09, 0)
			mi.rotation.y = atan2(dir.x, dir.z)
			add_child(mi)
			cells.append({"pos": g, "node": mi, "mat": m, "row": j, "col": i, "unit": null})
	# Vorschlag: Nahkämpfer vorn, Fernkämpfer hinten
	var order := range(cells.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var ca: Dictionary = cells[a]
		var cb: Dictionary = cells[b]
		return ca.row * 10 + absi(ca.col) < cb.row * 10 + absi(cb.col))
	var back := order.filter(func(k: int) -> bool: return cells[k].row >= 2)
	for u in _allies():
		var pick := -1
		var pool: Array = order if u.kind in MELEE or back.is_empty() else back
		for k: int in pool:
			if cells[k].unit == null:
				pick = k
				break
		if pick < 0:
			for k: int in order:
				if cells[k].unit == null:
					pick = k
					break
		if pick >= 0:
			_assign(u, pick)
		u.set_mode("march")


func _assign(u: Unit, k: int) -> void:
	cells[k].unit = u
	u.set_meta("cell", k)
	var p: Vector3 = cells[k].pos
	u.goal = p


func _cell_click() -> void:
	if hover_cell < 0:
		sel_cell = -1
		return
	if sel_cell < 0:
		if cells[hover_cell].unit != null:
			sel_cell = hover_cell
			_sound(0, 0.3, 1.3)
		return
	# Figur versetzen oder mit der Figur auf dem Zielfeld tauschen
	var a: Unit = cells[sel_cell].unit
	var b: Unit = cells[hover_cell].unit
	cells[sel_cell].unit = null
	cells[hover_cell].unit = null
	if a != null:
		_assign(a, hover_cell)
	if b != null and b != a:
		_assign(b, sel_cell)
	sel_cell = -1
	_sound(0, 0.4, 1.0)


func _update_cells(delta: float) -> void:
	var show := state == S.PLACE
	if show:
		# Feld unter der Maus finden (Strahl auf die Ebene des Kampfplatzes)
		var mp := get_viewport().get_mouse_position()
		var o := cam.project_ray_origin(mp)
		var d := cam.project_ray_normal(mp)
		hover_cell = -1
		var c: Vector3 = arena.center
		if absf(d.y) > 0.001:
			var hit := o + d * ((c.y - o.y) / d.y)
			var best := 0.45
			for k in cells.size():
				var cp: Vector3 = cells[k].pos
				var dd := Vector2(cp.x - hit.x, cp.z - hit.z).length()
				if dd < best:
					best = dd
					hover_cell = k
	for k in cells.size():
		var m: StandardMaterial3D = cells[k].mat
		var target := 0.0
		if show:
			target = 0.3
			if k == hover_cell:
				target = 0.4
			if k == sel_cell:
				target = 0.75
		m.albedo_color.a = lerpf(m.albedo_color.a, target, minf(1.0, delta * 10.0))


func _cast_dice() -> void:
	_set_state(S.DICE)
	sel_cell = -1
	throw_log.clear()
	ui_log.text = ""
	var c: Vector3 = arena.center
	var g := _ground(c)
	# Der Schatten von Odins Hand zieht über den Kampfplatz: ein dunkler, weicher Umriss
	# knapp über den Baumwipfeln, der alles darunter abdunkelt
	var hy := Vector3(0.75, 0, 0.66).normalized() # Fingerrichtung; der Arm kommt von oben links ins Bild
	var hand := MeshInstance3D.new()
	var hq := PlaneMesh.new()
	hq.size = Vector2(11.0, 33.0)
	hq.center_offset = Vector3(0, 0, 10.0) # Handfläche im Ursprung, der Arm reicht aus dem Bild
	hand.mesh = hq
	var hm := StandardMaterial3D.new()
	hm.albedo_texture = hand_tex
	hm.albedo_color = Color(0.01, 0.02, 0.05, 0.72)
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hand.material_override = hm
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand.rotation.y = atan2(-hy.x, -hy.z) # Finger zeigen in Richtung hy
	add_child(hand)
	# Höhe über Grund ausgleichen, damit der Schatten aus Kamerasicht mitten auf dem Kreis liegt
	var back := Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z).normalized()
	var rest := g + Vector3(0, 3.0, 0) + back * (3.0 / tan(-pitch)) - hy * 2.0
	hand.global_position = rest - hy * 16.0
	var tw := hand.create_tween()
	tw.tween_property(hand, "global_position", rest, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9)
	tw.tween_property(hand, "global_position", rest - hy * 16.0, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(hand.queue_free)
	_sound(2, 0.5, 0.5)
	await get_tree().create_timer(1.25).timeout
	# Die Hand öffnet sich: die gewählten Würfel fallen
	for k: String in chosen.keys():
		for i in int(chosen[k]):
			var d := Die.create(k)
			add_child(d)
			var a := randf() * TAU
			var r := sqrt(randf()) * 1.5
			d.global_position = g + Vector3(cos(a) * r, 8.0 + randf() * 1.5, sin(a) * r)
			d.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
			d.linear_velocity = Vector3(randf_range(-1.8, 1.8), -3.0, randf_range(-1.8, 1.8))
			d.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(10, 22)
			d.settled.connect(_on_die_settled)
			d.impact.connect(_on_die_impact)
			dice.append(d)
			await get_tree().create_timer(0.05).timeout
	var waited := 0.0
	while dice.any(func(x: Variant) -> bool: return is_instance_valid(x) and not x.is_settled) and waited < 9.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	await get_tree().create_timer(1.1).timeout
	_begin_fight()


func _begin_fight() -> void:
	for u in _allies():
		if season_i == 1:
			u.atk_mult *= 1.25
		elif season_i == 2:
			u.cd *= 1.2
		u.set_mode("fight")
	for u in _foes(_fight_id()):
		u.set_mode("fight")
	_set_state(S.FIGHT)


func _show_rewards() -> void:
	var keys: Array = REWARDS.keys()
	keys.shuffle()
	reward_keys.clear()
	for k: String in keys.slice(0, 4 if herbs >= 4 else 3):
		reward_keys.append(k)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_CENTER)
	root.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_theme_constant_override("separation", 22)
	var head := _label("ODINS GABE", font_title, 40, GOLD)
	root.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	root.add_child(row)
	for i in reward_keys.size():
		var info: Dictionary = REWARDS[reward_keys[i]]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(300, 190)
		for st: String in ["normal", "hover", "pressed"]:
			var sb := _glass()
			if st != "normal":
				sb.border_color = GOLD
				sb.set_border_width_all(2)
				sb.bg_color = Color(0.09, 0.09, 0.1, 0.86)
			b.add_theme_stylebox_override(st, sb)
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 22
		v.offset_right = -22
		v.offset_top = 18
		v.offset_bottom = -14
		v.add_theme_constant_override("separation", 8)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var ti := _label(info.title, font_title, 24, BONE)
		ti.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ti)
		var tx := _label(info.text, font_text, 19, Color("cfc7b6"))
		tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tx.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(tx)
		var key := _label("Taste %d" % (i + 1), font_text, 16, Color("8f897c"))
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(key)
		b.pressed.connect(_pick_reward.bind(i))
		row.add_child(b)
	ui_hud.get_parent().add_child(root)
	ui_reward = root
	root.modulate.a = 0.0
	root.create_tween().tween_property(root, "modulate:a", 1.0, 0.35)
	_sound(2, 0.5, 1.2)


func _pick_reward(i: int) -> void:
	if state != S.REWARD or ui_reward == null or i >= reward_keys.size():
		return
	var k := reward_keys[i]
	var list := _allies()
	if k.begins_with("die_"):
		var kind := k.substr(4)
		chosen[kind] = int(chosen[kind]) + 1
	elif k.begins_with("unit_"):
		var c := _centroid(list)
		var dir: Vector3 = arena.dir if not arena.is_empty() else _path_dir(leader_s)
		var u := _spawn(k.substr(5), 0, c - dir * 0.6, atan2(dir.x, dir.z))
		var top := 0
		for o in units:
			if o.team == 0 and o != u:
				top = maxi(top, int(o.get_meta("slot")) + 1)
		u.set_meta("slot", top)
		u.atk += perm_atk
		u.max_hp += perm_hp
		u.hp = u.max_hp
		u.flash = 1.0
		_chips(u.position + Vector3(0, 0.4, 0), GOLD, 10)
	elif k == "heal":
		for u in list:
			u.hp = u.max_hp
			u.flash = 1.0
	elif k == "sharpen":
		perm_atk += 1
		for u in list:
			u.atk += 1
			u.flash = 1.0
	elif k == "tough":
		perm_hp += 4
		for u in list:
			u.max_hp += 4
			u.hp += 4
			u.flash = 1.0
	_sound(0, 0.5, 1.3)
	if verbose:
		print("REWARD ", k)
	ui_reward.queue_free()
	ui_reward = null
	reward_picked.emit()


func _clear_round() -> void:
	## Räumt auf, was nur für einen Kampf gilt: Raster, Würfelzeichen, Würfel
	for c in cells:
		(c.node as MeshInstance3D).queue_free()
	cells.clear()
	for z in zones:
		if is_instance_valid(z):
			_fade(z, 0.0, 0.6, true)
	zones.clear()
	_clear_dice()


func _close_arena() -> void:
	if arena.is_empty():
		return
	_clear_round()
	_fade(arena.ring, 0.0, 0.8, true)
	_fade(arena.field, 0.0, 0.8, true)
	(arena.wall as StaticBody3D).queue_free()
	if snow:
		snow.emitting = false
	arena = {}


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


func _wave_cleared() -> void:
	# Nach jedem gewonnenen Kampf (außer dem letzten der Karte) gewährt Odin eine Gabe
	if not (wave_i == SPOTS - 1 and season_i == 2):
		_set_state(S.REWARD)
		for u in _allies():
			u.set_mode("idle")
		await get_tree().create_timer(1.0).timeout
		_show_rewards()
		await reward_picked
	if season_i < 2:
		_next_season()
		return
	_close_arena()
	season_i = 0
	if map.sun:
		var back := create_tween()
		back.tween_property(map.sun, "light_color", SEASONS[0].sun, 1.5)
		back.parallel().tween_property(map.sun, "light_energy", 1.75, 1.5)
		back.parallel().tween_property(self, "amb_tint", Color(1, 1, 1), 1.5)
	for u in _allies():
		u.set_mode("idle")
		u.reset_buffs()
	wave_i += 1
	leader_s = _path_s_of(_centroid(_allies()))
	if wave_i >= SPOTS:
		_banner("Der Weg ist frei")
		leader_target = path_len
		march_t = 0.0
		for u in _allies():
			u.set_mode("march")
		_set_state(S.GOAL)
		return
	_banner("Ort %d bezwungen" % wave_i)
	_set_state(S.AFTER)
	await get_tree().create_timer(2.0).timeout
	_begin_march()


# ---------------------------------------------------------------- Würfel

func _bag_total() -> int:
	var n := 0
	for k: String in chosen.keys():
		n += int(chosen[k])
	return n


func _bag_change(kind: String, delta: int) -> void:
	var v := int(chosen[kind]) + delta
	if v < 0 or v > int(BAG[kind]) or (delta > 0 and _bag_total() >= bag_size):
		return
	chosen[kind] = v
	_sound(0, 0.3, 1.2 if delta > 0 else 0.9)
	_refresh_bag()


func _refresh_bag() -> void:
	for k: String in chosen.keys():
		(ui_bag_counts[k] as Label).text = "%d / %d" % [int(chosen[k]), int(BAG[k])]
	ui_bag_total.text = "%d von %d gewählt" % [_bag_total(), bag_size]
	ui_bag_total.add_theme_color_override("font_color", GOLD if _bag_total() == bag_size else Color("cfc7b6"))
	_refresh_hud()


func _clear_dice() -> void:
	for d in dice:
		if is_instance_valid(d):
			d.queue_free()
	dice.clear()


func _on_die_impact(d: Die, strength: float) -> void:
	_sound(0, clampf(strength / 9.0, 0.05, 1.0), randf_range(0.9, 1.1))
	# Erster harter Aufprall: wer darunter steht, fliegt zur Seite
	if d.has_meta("bumped") or strength < 5.0 or d.global_position.y < 0.0:
		return
	d.set_meta("bumped", true)
	var p := d.global_position
	for u in units:
		if u.alive and Vector2(u.position.x - p.x, u.position.z - p.z).length() < 0.9 and absf(u.position.y - p.y) < 1.2:
			u.fling(p, 2.2)


func _near(list: Array[Unit], p: Vector3, r: float) -> Array[Unit]:
	return list.filter(func(u: Unit) -> bool: return Vector2(u.position.x - p.x, u.position.z - p.z).length() < r)


func _on_die_settled(d: Die) -> void:
	var p := d.global_position
	var info: Dictionary = DIE_INFO[d.kind]
	var col: Color = info.color
	if d.in_water or map.height_at(p.x, p.z) < 0.0:
		throw_log.append("%s  [color=#8fa3b8]versinkt im Meer[/color]" % info.name)
		_show_log()
		return
	# Jede Würfelart wirkt anders, immer dort, wo sie liegen bleibt
	var zr := ZONE_R * (0.75 if season_i == 0 else 1.0)
	var curse := 4 if season_i == 2 else 2
	var friends := _near(_allies(), p, zr)
	var foes := _near(_foes(_fight_id()), p, zr + 0.1)
	var text := ""
	var count := friends.size()
	match d.kind:
		"d6":
			var m := 1.0 + d.value * 0.25
			for u in friends:
				u.atk_mult *= m
				u.flash = 1.0
			text = "Kraft ×%s" % _num(m)
		"d4":
			var m := 1.0 + d.value * 0.2
			for u in friends:
				u.cd /= m
				u.flash = 1.0
			text = "Eile ×%s" % _num(m)
		"d8":
			for u in friends:
				u.shield += d.value * 2
				u.flash = 1.0
			text = "Schild +%d" % (d.value * 2)
		"bone":
			count = foes.size()
			for u in foes:
				u.take_hit(d.value * curse, p, 1.5)
			text = "Fluch %d" % (d.value * curse)
	_add_zone(p, col, zr)
	_pop(p + Vector3(0, 0.95, 0), text, col, 0.62, 2.8)
	var who := "Feinde" if d.kind == "bone" else "Krieger"
	var tail := "für %d %s" % [count, who] if count > 0 else "[color=#8fa3b8]trifft niemanden[/color]"
	throw_log.append("[color=#%s]%s[/color]  [b]%d[/b]   %s  %s" % [col.to_html(false), info.name, d.value, text, tail])
	_show_log()
	# Der Würfel löst sich nach kurzer Zeit auf, sein Zeichen bleibt bis zum Ende des Kampfes
	var tw := d.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(d, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		dice.erase(d)
		d.queue_free())


func _num(v: float) -> String:
	return str(snappedf(v, 0.05)).replace(".", ",")


func _show_log() -> void:
	ui_log.text = "[color=#b9b2a3]ODINS WURF[/color]\n" + "\n".join(throw_log)


func _add_zone(p: Vector3, col: Color, r: float) -> void:
	var dec := _mark(zone_tex, r, Color(col.r * 1.6, col.g * 1.6, col.b * 1.6), p, 0.13)
	dec.scale = Vector3(0.2, 1, 0.2)
	dec.create_tween().tween_property(dec, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fade(dec, 0.9, 0.2)
	zones.append(dec)


func _make_ring_texture() -> ImageTexture:
	var res := 256
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(res, res) * 0.5
	_ring(img, c, 118.0, 3.5)
	_ring(img, c, 90.0, 2.0)
	var runes := [
		[[0, -1, 0, 1], [0, -0.4, 0.6, -1], [0, 0, 0.6, -0.5]],
		[[-0.4, 1, -0.4, -1], [-0.4, -1, 0.4, -0.3], [0.4, -0.3, 0.4, 1]],
		[[0, -1, 0, 1], [0, -0.5, 0.5, 0], [0.5, 0, 0, 0.5]],
		[[0, -1, 0, 1], [-0.5, -0.4, 0.5, 0.4]],
		[[-0.4, -1, -0.4, 1], [0.4, -1, 0.4, 1], [-0.4, -0.3, 0.4, 0.3]],
		[[0, -1, 0, 1], [-0.5, -1, 0, -0.4], [0.5, -1, 0, -0.4]],
		[[-0.5, -1, 0.5, 1], [0.5, -1, -0.5, 1]],
		[[0, -1, 0, 1], [0, -1, 0.5, -0.5], [0.5, -0.5, 0, 0], [0, 0, 0.5, 0.5], [0.5, 0.5, 0, 1]],
	]
	for i in 16:
		var a := TAU * i / 16.0
		var center := c + Vector2(cos(a), sin(a)) * 104.0
		for seg: Array in runes[i % 8]:
			var p1 := center + Vector2(seg[0], seg[1]).rotated(a + PI / 2) * 8.0
			var p2 := center + Vector2(seg[2], seg[3]).rotated(a + PI / 2) * 8.0
			var n := int(p1.distance_to(p2) * 1.5) + 1
			for k in n + 1:
				_dot(img, p1.lerp(p2, float(k) / n), 2.0)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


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


# ---------------------------------------------------------------- Effekte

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


# ---------------------------------------------------------------- Kamera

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


func _focus_target() -> Vector3:
	if not arena.is_empty():
		var c: Vector3 = arena.center
		return c
	return _centroid(_allies())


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
	cam.fov = 14.0
	env.volumetric_fog_density = 0.0
	env.ambient_light_color = map.AMBIENT_COLOR * amb_tint
	env.ambient_light_energy = map.AMBIENT_ENERGY
	ca.dof_blur_amount = 0.0


# ---------------------------------------------------------------- Klang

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
	for i in 10:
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


# ---------------------------------------------------------------- Oberfläche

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


func _build_ui() -> void:
	font_title = load("res://assets/fonts/cinzel-700.woff2")
	font_text = load("res://assets/fonts/alegreya-sans-500.woff2")
	font_bold = load("res://assets/fonts/alegreya-sans-700.woff2")
	var layer := CanvasLayer.new()
	add_child(layer)
	# Titel (nur in der Höhle)
	var tv := VBoxContainer.new()
	tv.position = Vector2(64, 56)
	tv.add_theme_constant_override("separation", 2)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tv)
	ui_title = tv
	var title := _label("RUNE BLÓT", font_title, 84, BONE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(title)
	var sub := _label("Wähle Odins Würfel. Dann blicke in die Schale.", font_text, 24, Color("cfc7b6"))
	ui_sub = sub
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(sub)
	ui_herbs = _label("", font_text, 18, Color("b9b2a3"))
	ui_herbs.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui_herbs.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ui_herbs.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui_herbs.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui_herbs.offset_right = -44
	ui_herbs.offset_bottom = -44
	ui_herbs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_herbs)
	_build_bag_ui(layer)
	# Aufforderung unten in der Mitte
	ui_prompt = _label("", font_text, 24, BONE)
	ui_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui_prompt.offset_bottom = -44
	ui_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_prompt)
	# Knopf für Maus und Finger: würfeln bzw. zurück in die Höhle
	ui_go = Button.new()
	ui_go.focus_mode = Control.FOCUS_NONE
	ui_go.custom_minimum_size = Vector2(300, 64)
	ui_go.add_theme_font_override("font", font_title)
	ui_go.add_theme_font_size_override("font_size", 24)
	ui_go.add_theme_color_override("font_color", BONE)
	ui_go.add_theme_color_override("font_hover_color", GOLD)
	ui_go.add_theme_color_override("font_pressed_color", GOLD)
	for st: String in ["normal", "hover", "pressed"]:
		var sb := _glass()
		sb.bg_color = Color(0.05, 0.05, 0.06, 0.86)
		sb.border_color = GOLD if st != "normal" else Color(0.94, 0.77, 0.42, 0.55)
		sb.set_border_width_all(2)
		ui_go.add_theme_stylebox_override(st, sb)
	ui_go.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui_go.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_go.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui_go.offset_bottom = -84
	ui_go.visible = false
	ui_go.pressed.connect(_press)
	layer.add_child(ui_go)
	# Kopfzeile in der Welt
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	ui_hud = hud
	ui_wave = _label("", font_title, 22, BONE)
	ui_wave.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui_wave.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_wave.offset_top = 28
	hud.add_child(ui_wave)
	ui_season = _label("", font_text, 18, Color("d9d2c2"))
	ui_season.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui_season.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui_season.offset_top = 60
	hud.add_child(ui_season)
	ui_count = _label("", font_text, 22, Color("cfc7b6"))
	ui_count.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ui_count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui_count.offset_top = 28
	ui_count.offset_right = -40
	hud.add_child(ui_count)
	ui_log = RichTextLabel.new()
	ui_log.bbcode_enabled = true
	ui_log.fit_content = true
	ui_log.scroll_active = false
	ui_log.autowrap_mode = TextServer.AUTOWRAP_OFF
	ui_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_log.custom_minimum_size = Vector2(520, 0)
	ui_log.add_theme_font_override("normal_font", font_text)
	ui_log.add_theme_font_override("bold_font", font_bold)
	ui_log.add_theme_font_size_override("normal_font_size", 20)
	ui_log.add_theme_font_size_override("bold_font_size", 20)
	ui_log.add_theme_color_override("default_color", BONE)
	ui_log.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	ui_log.add_theme_constant_override("shadow_outline_size", 6)
	ui_log.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ui_log.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui_log.offset_left = 40
	ui_log.offset_bottom = -40
	hud.add_child(ui_log)
	ui_banner = _label("", font_title, 58, GOLD)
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


func _build_bag_ui(layer: CanvasLayer) -> void:
	# Odins Beutel: Würfel für diese Karte auswählen
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _glass())
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 40
	panel.offset_bottom = -56
	layer.add_child(panel)
	ui_bag = panel
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var head := _label("ODINS BEUTEL", font_title, 22, BONE)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(head)
	for k: String in BAG.keys():
		var info: Dictionary = DIE_INFO[k]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		v.add_child(row)
		var chip := ColorRect.new()
		chip.color = info.color
		chip.custom_minimum_size = Vector2(14, 14)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(chip)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", -2)
		tv.custom_minimum_size = Vector2(300, 0)
		row.add_child(tv)
		var nm := _label(info.name, font_bold, 21, BONE)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tv.add_child(nm)
		var ds := _label(info.text, font_text, 17, Color("b9b2a3"))
		ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tv.add_child(ds)
		row.add_child(_bag_button("−", k, -1))
		var cnt := _label("", font_bold, 21, BONE)
		cnt.custom_minimum_size = Vector2(54, 0)
		cnt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(cnt)
		ui_bag_counts[k] = cnt
		row.add_child(_bag_button("+", k, 1))
	ui_bag_total = _label("", font_text, 19, GOLD)
	ui_bag_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(ui_bag_total)
	_refresh_bag.call_deferred()


func _bag_button(text: String, kind: String, delta: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(38, 38)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", font_bold)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", BONE)
	b.add_theme_color_override("font_hover_color", GOLD)
	for st: String in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.06 if st == "normal" else 0.14)
		sb.border_color = Color(0.94, 0.91, 0.84, 0.25)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(_bag_change.bind(kind, delta))
	return b


# ---------------------------------------------------------------- Eingabe und Schleife

func _bowl_hover() -> bool:
	if state != S.HUB:
		return false
	var mp := get_viewport().get_mouse_position()
	var c := cam.unproject_position(hall.bowl_center())
	var r := c.distance_to(cam.unproject_position(hall.bowl_rim_point()))
	var d := mp - c
	# Die Schale erscheint als flache Ellipse
	return Vector2(d.x / r, d.y / (r * 0.5)).length() < 1.0


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_SPACE or e.keycode == KEY_ENTER):
		_press()
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode >= KEY_1 and e.keycode <= KEY_4:
		_pick_reward(e.keycode - KEY_1)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT and e.pressed and state == S.HUB:
			if _bowl_hover():
				_start_map()
		elif e.button_index == MOUSE_BUTTON_LEFT and e.pressed and state == S.PLACE:
			press_cell = hover_cell
			_cell_click()
		elif e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and state == S.PLACE:
			# Ziehen: auf einer Figur drücken, über dem Zielfeld loslassen
			if sel_cell >= 0 and sel_cell == press_cell and hover_cell >= 0 and hover_cell != sel_cell:
				_cell_click()
		elif e.button_index == MOUSE_BUTTON_RIGHT or (e.button_index == MOUSE_BUTTON_LEFT and state != S.PLACE):
			dragging = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist_target = maxf(34.0, dist_target - 4.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist_target = minf(110.0, dist_target + 4.0)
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
	for u in units:
		u.tick(delta, units)
	match state:
		S.MARCH, S.GOAL:
			march_t += delta
			leader_s = minf(leader_target, leader_s + 1.55 * delta)
			var list := _allies()
			var arrived := leader_s >= leader_target - 0.01
			for u in list:
				u.goal = _slot(u.get_meta("slot"), leader_s)
				if u.position.distance_to(u.goal) > 0.7:
					arrived = arrived and march_t > 40.0
			if list.is_empty():
				_set_state(S.DEFEAT)
			elif arrived:
				if state == S.MARCH:
					_open_arena()
				else:
					wins += 1
					_save_progress()
					if wins <= HERBS.size():
						_banner("Sieg  ·  %s trocknet in Odins Höhle" % HERBS[wins - 1].name)
					else:
						_banner("Die Stadt ist erreicht")
					_set_state(S.VICTORY)
		S.FIGHT:
			if _allies().is_empty():
				_close_arena()
				_banner("Dein Volk ist gefallen")
				_set_state(S.DEFEAT)
			elif _foes(_fight_id()).is_empty():
				_wave_cleared()
	if state != S.HUB and Engine.get_physics_frames() % 20 == 0:
		_refresh_hud()


func _update_bars() -> void:
	var show := not arena.is_empty()
	for u in units:
		if not u.has_meta("bar"):
			continue
		var bar: MeshInstance3D = u.get_meta("bar")
		var mine := u.team == 0 or int(u.get_meta("wave")) == _fight_id()
		bar.visible = u.alive and ((show and mine) or (u.team == 0 and u.hp < u.max_hp))
		if bar.visible:
			var m: ShaderMaterial = bar.material_override
			m.set_shader_parameter("ratio", clampf(float(u.hp) / u.max_hp, 0.0, 1.0))
			m.set_shader_parameter("shield", clampf(float(u.shield) / u.max_hp, 0.0, 1.0))


func _process(delta: float) -> void:
	t += delta
	_update_bars()
	_update_camera(minf(1.0, delta * 5.0))
	_update_cells(delta)
	hall.animate(t)
	if state == S.HUB:
		var over := _bowl_hover() and _bag_total() == bag_size
		hall.hover_target = 1.0 if over else 0.0
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if over else Input.CURSOR_ARROW)
	else:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if ui_prompt.visible:
		ui_prompt.modulate.a = 0.65 + sin(t * 2.6) * 0.35
	if auto and state == S.HUB:
		while _bag_total() < bag_size:
			chosen["d6"] = int(chosen["d6"]) + 1
		_press()
	elif auto and state == S.REWARD and ui_reward != null:
		_pick_reward(randi() % reward_keys.size())
	elif auto and state == S.PLACE:
		auto_t += delta
		if auto_t > 2.5:
			auto_t = 0.0
			_press()


# ---------------------------------------------------------------- Testhilfen
# godot -- --shot=/pfad.png [--shot-state=PLACE] [--shot-time=1.5] [--auto]
# godot --headless -- --auto --speed=4 --log --quit-at-end
func _read_args() -> void:
	var shot := ""
	var secs := 1.0
	var wait_state := ""
	var skip := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--shot-time="):
			secs = float(a.substr(12))
		elif a.begins_with("--shot-state="):
			wait_state = a.substr(13)
		elif a.begins_with("--shot-skip="):
			skip = int(a.substr(12))
		elif a.begins_with("--wins="):
			wins_override = int(a.substr(7))
		elif a.begins_with("--speed="):
			Engine.time_scale = float(a.substr(8))
		elif a == "--auto":
			auto = true
		elif a == "--log":
			verbose = true
		elif a == "--quit-at-end":
			quit_at_end = true
	if shot != "":
		if wait_state != "":
			var want: int = S.keys().find(wait_state)
			while state != want or int(state_count.get(want, 0)) <= skip:
				await get_tree().process_frame
			if wait_state == "PLACE" or wait_state == "REWARD":
				auto = false
		await get_tree().create_timer(secs).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()
