extends Node3D
## Graybox 3 – Level 1 island. The Graybox-1 troop walks from the village on the left to the village
## on the right. Step 2: each ambush is a real Graybox-2 fight on the spot (Odin: Space, 1/2/3), at
## dusk; a victory leaves a loot bundle, Gunst carries on to the next fight. Step 3: the big fight
## in the arena (two waves, the berserker through the gate) opens the gate east. Keys as Graybox 1 (WASD, 1/2/3, F, R); mouse wheel or +/- zoom; Esc menu.

const KIND_FOR := {TroopMember.Role.LEADER: "leader", TroopMember.Role.SHIELD: "shield", TroopMember.Role.WARRIOR: "warrior",
	TroopMember.Role.ARCHER: "archer", TroopMember.Role.MAGE: "mage"}
const AFTER_FIGHT := 2.5   ## s the victory / defeat banner stays before the island takes over again
const LOOT_GUNST := 5.0    ## a loot bundle also holds a little Gunst
const PICKUP := 1.6        ## m
const FIGHT_ZOOM := 0.0    ## the battle close-up (the benchmark framing)
const ENEMY_HP := 1.1      ## raiders are tougher than on the Graybox-2 field: an ambush must cost something
const ENEMY_DAMAGE := 1.25
const BIG_ENEMY_HP := 1.0
const BIG_ENEMY_DAMAGE := 1.1
const STRAGGLER := 14.0     ## m: a follower this far behind for STRAGGLER_TIME s – the troop regroups by itself
const STRAGGLER_TIME := 1.0
const LOST_TIME := 9.0
const SPREAD := 1.7        ## the walking formation opens up to fighting distance
const GAP := 1.6           ## m between two fighters when a fight begins
const ENEMY_GAP := 2.2
const PERSONAL_SPACE := 1.9   ## m fighters try to keep from their own side during the melee
const BIG_ZOOM := 0.12
const FIGHT_FRAME_SHIFT := Vector3(0, 0, 1.6)   ## look a bit nearer: the back row stays above the power cards     ## a little wider: the whole arena fight
const BIG_LOOT := 2        ## bag pieces from the big fight
const BIG_GUNST := 15.0

var layout: IslandLayout
var world: IslandWorld
var troop: Troop
var skin: TroopSkin
var cam: IslandCamera
var _toast: Label
var _toast_t := 0.0
var _seen := {}
var _arrived := false

var battle: Battle            ## the running ambush fight, null while walking
var run_gunst := BattleTuning.gunst_start
var loot: Array[String] = []
var loot_drop: Node3D
var _loot_items: Array[String] = []
var _loot_gunst := LOOT_GUNST
var _big := false
var _fight_base_zoom := 0.0
var _markers_on := false
var _far_t := 0.0
var end_panel: Control
var _play_time := 0.0
var arena_waiting: Array[Node3D] = []   ## wave 1 of the big fight, idling at the fires until you come
var _wave0_spots: Array[Vector3] = []
const ARENA_ENTRY := Vector3(-3, 0, 14)   ## where the path comes down into the arena
var _ambush := -1
var _fight_start := Vector3.ZERO
var _after := -1.0
var _won := false
var _walk_zoom := 0.18
var _fight_mark: Node3D
var _status: Label
var _ring: Control
var _help: Label
var reveal_banner: Control
const REVEAL_SLOWMO := 0.35
const REVEAL_TIME := 0.9   ## s real time of slow motion
var _rng := RandomNumberGenerator.new()

## Calmer, heavier walking than the Graybox-1 test field (playtest 05.12.): [key, island value]
const WALK_FEEL := [["leader_max_speed", 4.4], ["leader_accel", 11.0], ["leader_decel", 9.0], ["member_speed_factor", 1.25]]
const MEMBER_ACCEL := 20.0
const MEMBER_TURN := 5.0
static var _saved_feel := {}
static var _feel_users := 0   # two islands can overlap for a frame (scene change, tests)

func _enter_tree() -> void:
	_feel_users += 1
	if _feel_users > 1:
		return
	for kv in WALK_FEEL:
		_saved_feel[kv[0]] = Tuning.get_value(kv[0])
		Tuning.set_value(kv[0], kv[1])
	_saved_feel["accel"] = TroopMember.accel
	_saved_feel["turn"] = TroopMember.turn_speed
	TroopMember.accel = MEMBER_ACCEL
	TroopMember.turn_speed = MEMBER_TURN

func _exit_tree() -> void:   # Graybox 1 keeps its own feel
	Engine.time_scale = 1.0
	_feel_users -= 1
	if _feel_users > 0:
		return
	for kv in WALK_FEEL:
		Tuning.set_value(kv[0], _saved_feel[kv[0]])
	TroopMember.accel = _saved_feel["accel"]
	TroopMember.turn_speed = _saved_feel["turn"]

var _music: Node   ## the war drums while a fight lasts

func _ready() -> void:
	layout = IslandLayout.new()
	world = IslandWorld.new()
	add_child(world)
	world.build(layout)
	_rng.seed = 7
	_spawn_troop(IslandLayout.SPAWN)
	_fight_mark = Node3D.new()
	add_child(_fight_mark)
	cam = IslandCamera.new()
	cam.target = troop.leader
	cam.layout = layout
	add_child(cam)
	_hud()
	_ambience()
	toast("Führe den Trupp ins Dorf im Osten\nOdins Raben zeigen Abstecher mit Beute", 6.0)

## Wind over the island, the sea all round, a crackle at every camp fire.
func _ambience() -> void:
	Sfx.loop("amb_wind", self)
	Sfx.loop("amb_sea", self)
	for l in world._fire_lights:
		Sfx.loop("amb_fire", self, l.global_position)

func _hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var title := _label(UiArt.title_font(), 22, UiArt.GOLD)
	title.text = "Level 1 · Vom Dorf links zum Dorf rechts"
	title.position = Vector2(20, 14)
	cl.add_child(title)
	var help := _label(UiArt.body_font(), 15, Color(0.85, 0.8, 0.7, 0.5))
	_help = help
	help.text = "WASD laufen · Mausrad / +− Zoom · 1/2/3 Formation · R Sammeln · M Hinterhalte zeigen (Test) · Esc Menü"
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
	_ring = BattleHud.GunstRing.new()   # the same carved Gunst ring as in a fight, so Gunst reads as one thing
	_ring.anchor_left = 0.5
	_ring.anchor_right = 0.5
	_ring.position = Vector2(-60, 10)
	_ring.size = Vector2(120, 120)
	cl.add_child(_ring)
	_status = _label(UiArt.body_font(), 18, UiArt.BONE)   # the loot so far
	_status.anchor_left = 0.5
	_status.anchor_right = 0.5
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.position = Vector2(-400, 132)
	_status.size = Vector2(800, 30)
	cl.add_child(_status)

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

func toast(text: String, sec := 3.5) -> void:
	_toast.text = text
	_toast_t = sec

## Wave 1 stands in the arena from the start: rows facing the path down from the forest.
func _place_arena_waiting() -> void:
	var bf := IslandLayout.BIG_FIGHT
	var to := Vector3(bf.x - ARENA_ENTRY.x, 0, bf.z - ARENA_ENTRY.z).normalized()
	var w0: Dictionary = IslandLayout.BIG_WAVES[0]
	_wave0_spots = formation_spots(bf + to * 4.0, to, (w0.enemies as Array).size() + (1 if w0.berserker else 0), bf)
	for i in (w0.enemies as Array).size():
		var kind: String = w0.enemies[i]
		var m := CharFactory.make(CombatUnit.MODEL_FOR.get(kind, "saxon"))
		m.scale = Vector3.ONE * float(CombatUnit.MODEL_SCALE.get(kind, 1.45))
		var mat := LookMaterials.facet(Color(0.86, 0.78, 0.76), Color(0.95, 0.5, 0.35), 0.28, 0.5)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			for si in (mi as MeshInstance3D).mesh.get_surface_count():
				(mi as MeshInstance3D).set_surface_override_material(si, mat)
		add_child(m)
		var p := _wave0_spots[i]
		m.global_position = Vector3(p.x, layout.walk_height(p.x, p.z), p.z)
		m.rotation.y = atan2(-to.x, -to.z) + randf_range(-0.4, 0.4)   # looking up the path (models face +Z)
		var ap: AnimationPlayer = m.get_node("Anim")
		ap.play("idle")
		ap.seek(randf() * 2.0, true)
		arena_waiting.append(m)

func _spawn_troop(at: Vector3) -> void:
	troop = Troop.new()
	add_child(troop)
	troop.spawn(Vector3(at.x, 0, at.z), 1)
	skin = TroopSkin.new()
	add_child(skin)
	skin.setup(troop, layout)

var _placed_waiting := false

func _physics_process(_delta: float) -> void:
	if not _placed_waiting:   # needs the blockers in the physics world (formation spots avoid them)
		_placed_waiting = true
		_place_arena_waiting()

func _process(delta: float) -> void:
	_play_time += delta
	_toast_t -= delta
	_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
	_status.visible = battle == null
	_help.visible = battle == null   # the battle HUD brings its own key line
	_toast.position.y = 190 if battle != null else 160   # below the Gunst ring (and the Odin prompt in a fight)
	world.see_through(cam._focus, 3.4 * (1.0 - smoothstep(0.15, 0.4, cam.zoom)))
	world.update_house_fade(cam.camera.global_position, cam._focus, delta)
	_status.text = ("Beute: " + ", ".join(loot)) if not loot.is_empty() else ""
	_ring.visible = battle == null
	_ring.value = run_gunst / Gunst.MAX
	_ring.number = roundi(run_gunst)
	if battle != null:
		_fight_mark.global_position = battle.fight_centre() + FIGHT_FRAME_SHIFT
		var spread := 0.0   # frame everyone who still fights
		for u in battle.all_units():
			if u.alive:
				spread = maxf(spread, u.pos2().distance_to(Vector2(_fight_mark.global_position.x, _fight_mark.global_position.z)))
		cam.zoom = maxf(_fight_base_zoom, fight_zoom(spread))
		if _after >= 0.0:
			_after -= delta
			if _after < 0.0:
				_after_fight()
		return
	var lp := troop.leader.global_position
	var far := 0.0
	for m in troop.members():
		far = maxf(far, m.global_position.distance_to(lp))
	_far_t = _far_t + delta if far > STRAGGLER else 0.0
	if _far_t > STRAGGLER_TIME and not troop.is_regrouping():   # nobody stays stuck behind a corner
		troop.regroup()
	if _far_t > LOST_TIME:   # still hopelessly stuck (a fence corner): it catches up out of sight
		var lead := Vector3(lp.x, 0, lp.z)
		var taken: Array[Vector3] = [lead]
		for m in troop.members():
			if m.global_position.distance_to(lp) > STRAGGLER:
				var behind := Vector3(sin(troop.leader.rotation.y), 0, cos(troop.leader.rotation.y))   # the leader walks along its −Z
				var p := _spot_toward(lead, behind, taken)
				m.global_position = p
				taken.append(p)
		_far_t = 0.0
	for k in IslandLayout.AMBUSHES.size():
		var a: Array = IslandLayout.AMBUSHES[k]
		var p: Vector3 = a[1]
		if not _seen.has(a[0]) and Vector2(lp.x, lp.z).distance_to(Vector2(p.x, p.z)) < 4.0:
			_seen[a[0]] = true   # each ambush happens once
			_start_ambush(k)
			return
	if loot_drop != null and Vector2(lp.x, lp.z).distance_to(Vector2(loot_drop.global_position.x, loot_drop.global_position.z)) < PICKUP:
		_pick_up()
	var bf := IslandLayout.BIG_FIGHT
	if not _seen.has("big") and Vector2(lp.x, lp.z).distance_to(Vector2(bf.x, bf.z)) < IslandLayout.BIG_FIGHT_TRIGGER:
		_seen["big"] = true   # once; a defeat restarts it on the spot
		_start_big_fight()
		return
	var g := IslandLayout.GOAL
	if not _arrived and Vector2(lp.x, lp.z).distance_to(Vector2(g.x, g.z)) < 4.0:
		_arrived = true
		_show_end()

# ================================================================ ambush fights

func _start_ambush(k: int) -> void:
	var a: Array = IslandLayout.AMBUSHES[k]
	_ambush = k
	var lp := troop.leader.global_position
	var spots := ambush_spots(Vector3(lp.x, 0, lp.z), (a[3] as Array).size() + (1 if a[4] else 0))
	var enemy_spec: Array = []
	var lead := Vector3(lp.x, 0, lp.z)
	for i in (a[3] as Array).size():   # they break out of the undergrowth a few steps further out
		var out := spots[i] + (spots[i] - lead).normalized() * 3.0
		enemy_spec.append([a[3][i], spots[i], out if stands_with(spots[i], out, true) else spots[i]])
	_big = false
	_begin_fight(11 + k, enemy_spec, spots[spots.size() - 1] if a[4] else null, [], FIGHT_ZOOM)
	world.clear_marker(a[0])
	world.raven_away(a[0])
	_reveal("Hinterhalt", a[0])

## The big fight: wave 1 lined up on the far side of the arena, wave 2 with the berserker
## breaking in through the palisade gate.
func _start_big_fight() -> void:
	var bf := IslandLayout.BIG_FIGHT
	var lp := troop.leader.global_position
	var to := Vector3(bf.x - lp.x, 0, bf.z - lp.z).normalized()
	var w0: Dictionary = IslandLayout.BIG_WAVES[0]
	var w1: Dictionary = IslandLayout.BIG_WAVES[1]
	var s0: Array[Vector3] = _wave0_spots if not _wave0_spots.is_empty() else formation_spots(bf + to * 4.0, to, (w0.enemies as Array).size() + (1 if w0.berserker else 0), bf)
	for w in arena_waiting:   # the waiting raiders become the fighters
		w.queue_free()
	arena_waiting.clear()
	var g: Vector3 = (IslandLayout.GATE[0] + IslandLayout.GATE[1]) / 2.0
	var into := Vector3(bf.x - g.x, 0, bf.z - g.z).normalized()
	var s1 := formation_spots(g + into * 2.6, into, (w1.enemies as Array).size() + (1 if w1.berserker else 0), bf)
	var spec0: Array = []
	for i in (w0.enemies as Array).size():
		spec0.append([w0.enemies[i], s0[i]])
	var spec1: Array = []
	for i in (w1.enemies as Array).size():
		spec1.append([w1.enemies[i], s1[i]])
	_big = true
	_begin_fight(5, spec0, s0[s0.size() - 1] if w0.berserker else null, [[spec1, s1[s1.size() - 1] if w1.berserker else null]], BIG_ZOOM)
	battle.wave_at = IslandLayout.WAVE_AT
	battle.wave_started.connect(func(_n):
		world.swing_gate(true)
		toast("Das Tor bricht auf · der Berserker kommt!"))
	world.clear_marker("big")
	_reveal("Der große Kampf", "Zwei Wellen · der Berserker wartet")

## Rows facing `facing` (the troop's direction), centred on `centre`, each spot reachable from `from`.
func formation_spots(centre: Vector3, facing: Vector3, count: int, from: Vector3) -> Array[Vector3]:
	var side := Vector3(-facing.z, 0, facing.x)
	var out: Array[Vector3] = []
	var row := 0
	while out.size() < count and row < 8:
		var per := mini(4, count - out.size())
		for i in per:
			var p := centre + side * ((i - (per - 1) / 2.0) * 2.5) + facing * (row * 2.3) + Vector3(_rng.randf_range(-0.3, 0.3), 0, _rng.randf_range(-0.3, 0.3))
			var tries := 0
			while (not stands_with(from, p, true) or not _free_e(p, out)) and tries < 40:
				p = centre + Vector3(_rng.randf_range(-3.2, 3.2), 0, _rng.randf_range(-3.2, 3.2))
				tries += 1
			out.append(p)
		row += 1
	return out

## A nav path joins a and b (not just the nearest reachable point).
func _connected(a: Vector3, b: Vector3) -> bool:
	var map := get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, a, b, true)
	return path.size() > 1 and Vector2(path[path.size() - 1].x, path[path.size() - 1].z).distance_to(Vector2(b.x, b.z)) < 1.0

func _begin_fight(seed: int, enemy_spec: Array, berserker_at: Variant, waves: Array, zoom: float) -> void:
	var lp := troop.leader.global_position
	var lead := Vector3(lp.x, 0, lp.z)
	_fight_start = lead
	_toast_t = 0.0   # the reveal banner speaks now
	var troop_spec: Array = [["leader", TroopMember.Role.LEADER, lead]]
	var placed: Array[Vector3] = [lead]
	var foe := Vector3.ZERO
	for e in enemy_spec:
		foe += e[1]
	var threat := (foe / maxf(enemy_spec.size(), 1) - lead)
	threat.y = 0.0
	threat = threat.normalized() if threat.length() > 0.1 else Vector3.FORWARD
	var slots := battle_line(lead, threat)
	var front_i := 0
	var back_i := 0
	for m in troop.members():   # a battle line toward the enemy: shields and warriors in front, bows and staff behind
		var now := Vector3(m.global_position.x, 0, m.global_position.z)
		var with_us := now.distance_to(lead) < 7.0 and stands_with(lead, now)
		var front := m.role in [TroopMember.Role.SHIELD, TroopMember.Role.WARRIOR]
		var p: Vector3 = slots.front[front_i] if front else slots.back[back_i]
		if front:
			front_i += 1
		else:
			back_i += 1
		if not stands_with(lead, p) or not _free(p, placed):
			p = _spot_toward(lead, threat * (1.0 if front else -1.0), placed)
		placed.append(p)
		# whoever walks with the leader starts from where it stands; a straggler joins at its place
		troop_spec.append([KIND_FOR[m.role], m.role, p, now] if with_us else [KIND_FOR[m.role], m.role, p])
	battle = Battle.new()
	battle.standalone = false
	battle.with_ui = true
	battle.seed = seed
	battle.start_delay = 2.2   # time to walk to the fighting places
	battle.troop_spec = troop_spec
	battle.enemy_spec = enemy_spec
	battle.berserker_at = berserker_at
	battle.waves = waves
	battle.personal_space = PERSONAL_SPACE
	battle.mechanics = true
	battle.enemy_hp_mult = BIG_ENEMY_HP if _big else ENEMY_HP   # the big fight has numbers on its side already
	battle.enemy_damage_mult = BIG_ENEMY_DAMAGE if _big else ENEMY_DAMAGE
	battle.gunst_start = run_gunst
	battle.ground = layout.walk_height
	add_child(battle)
	battle.ended.connect(_on_fight_ended)
	battle.impact.connect(cam.shake)
	_music = Sfx.loop("mus_fight", self)
	troop.visible = false
	troop.process_mode = Node.PROCESS_MODE_DISABLED
	skin.process_mode = Node.PROCESS_MODE_DISABLED
	_fight_mark.global_position = battle.fight_centre()
	cam.target = _fight_mark
	_walk_zoom = cam.zoom
	cam.zoom = zoom
	_fight_base_zoom = zoom
	world.set_dusk(true)
	if loot_drop != null:   # an unclaimed bundle would sit in the middle of the next fight
		_pick_up()

## The goal: a carved board with what the run brought – ambushes, the big fight, loot, Gunst, time.
func _show_end() -> void:
	_toast_t = 0.0
	var cl := CanvasLayer.new()
	cl.layer = 4
	add_child(cl)
	end_panel = Control.new()
	end_panel.set_anchors_preset(Control.PRESET_CENTER)
	end_panel.position = Vector2(-330, -210)
	end_panel.size = Vector2(660, 420)
	cl.add_child(end_panel)
	var plank := Panel.new()
	plank.add_theme_stylebox_override("panel", UiArt.wood_style())
	plank.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_panel.add_child(plank)
	var t := _label(UiArt.title_font(), 46, UiArt.GOLD)
	t.text = "LEVEL 1 GESCHAFFT"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.position = Vector2(0, 24)
	t.size = Vector2(660, 60)
	end_panel.add_child(t)
	var ambushes := 0
	for a in IslandLayout.AMBUSHES:
		ambushes += 1 if _seen.has(a[0]) else 0
	var body := _label(UiArt.body_font(), 24, UiArt.BONE)
	body.name = "Body"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.position = Vector2(30, 110)
	body.size = Vector2(600, 240)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.text = "Hinterhalte: %d / %d\nDer große Kampf: %s\nBeute: %s\nGunst: %d\nZeit: %d:%02d" % [ambushes, IslandLayout.AMBUSHES.size(),
		"gewonnen" if world.gate_open else "–", ", ".join(loot) if not loot.is_empty() else "keine", roundi(run_gunst),
		int(_play_time) / 60, int(_play_time) % 60]
	end_panel.add_child(body)
	var hint := _label(UiArt.body_font(), 18, Color(0.85, 0.8, 0.7, 0.7))
	hint.text = "Esc · zurück zum Menü"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0, 360)
	hint.size = Vector2(660, 30)
	end_panel.add_child(hint)

## Zoom that keeps a fight of this radius (m around its centre) in frame: the close-up for a
## tight melee, wider as archers and stragglers spread out.
func fight_zoom(spread: float) -> float:
	return clampf((spread - 5.0) / 30.0, 0.0, 0.3)

## The moment an ambush springs: time slows for a breath, a carved banner names it, a red pulse
## at the screen edge, and the camera glides in instead of jumping.
func _reveal(title: String, sub: String) -> void:
	Sfx.play("horn", null, self)
	Sfx.play("drum", null, self, 2.0)
	Engine.time_scale = REVEAL_SLOWMO
	get_tree().create_timer(REVEAL_TIME, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	cam.glide()
	if reveal_banner == null:
		reveal_banner = _make_banner()
	var t: Label = reveal_banner.get_node("Title")
	var st: Label = reveal_banner.get_node("Sub")
	t.text = title.to_upper()
	st.text = sub
	reveal_banner.visible = true
	reveal_banner.modulate.a = 0.0
	reveal_banner.scale = Vector2(1.15, 1.15)
	var tw := reveal_banner.create_tween().set_ignore_time_scale(true)
	tw.tween_property(reveal_banner, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(reveal_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.3)
	tw.tween_property(reveal_banner, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func(): reveal_banner.visible = false)
	var pulse: ColorRect = reveal_banner.get_node("../Pulse")
	pulse.visible = true
	var pm := pulse.material as ShaderMaterial
	pm.set_shader_parameter("amount", 1.0)
	var tp := pulse.create_tween().set_ignore_time_scale(true)
	tp.tween_method(func(v: float): pm.set_shader_parameter("amount", v), 1.0, 0.0, 1.2)
	tp.tween_callback(func(): pulse.visible = false)

func _make_banner() -> Control:
	var cl := CanvasLayer.new()
	cl.layer = 3
	add_child(cl)
	var pulse := ColorRect.new()   # red vignette at the edges
	pulse.name = "Pulse"
	pulse.set_anchors_preset(Control.PRESET_FULL_RECT)
	pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """
shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	vec2 d = UV - 0.5;
	float v = smoothstep(0.28, 0.75, length(d * vec2(1.0, 0.75)));
	COLOR = vec4(0.55, 0.04, 0.02, v * amount * 0.65);
}
"""
	pulse.material = sm
	pulse.visible = false
	cl.add_child(pulse)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_CENTER_TOP)
	root.position = Vector2(-380, 150)
	root.size = Vector2(760, 130)
	root.pivot_offset = Vector2(380, 65)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(root)
	var plank := Panel.new()   # carved wood board like the rest of the UI
	plank.add_theme_stylebox_override("panel", UiArt.wood_style())
	plank.set_anchors_preset(Control.PRESET_FULL_RECT)
	plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(plank)
	var t := _label(UiArt.title_font(), 54, UiArt.GOLD)
	t.name = "Title"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.position = Vector2(0, 8)
	t.size = Vector2(760, 70)
	root.add_child(t)
	var st := _label(UiArt.body_font(), 24, UiArt.BONE)
	st.name = "Sub"
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.position = Vector2(0, 78)
	st.size = Vector2(760, 40)
	root.add_child(st)
	return root

## Where the enemies break out: an arc of walkable ground on the troop's terrace, 7–10 m away,
## each spot reachable in a straight line (no cliff or blocker between). Last spot: the arc's middle.
func ambush_spots(at: Vector3, count: int) -> Array[Vector3]:
	var ok := func(p: Vector3) -> bool: return stands_with(at, p, true)
	var good: Array[bool] = []
	for i in 36:
		var ang := TAU * i / 36.0
		good.append(ok.call(at + Vector3(cos(ang), 0, sin(ang)) * 9.0))
	var best := 0
	var best_n := -1
	for i in 36:   # the angle with the widest run of good neighbours
		var n := 0
		for j in range(-5, 6):
			n += 1 if good[(i + j + 36) % 36] else 0
		if n > best_n:
			best_n = n
			best = i
	var out: Array[Vector3] = []
	var centre := TAU * best / 36.0
	var tries := 0
	while out.size() < count and tries < 400:
		var ang := centre + _rng.randf_range(-0.9, 0.9) * minf(1.0, 0.4 + tries * 0.01)
		var r := _rng.randf_range(7.0, 10.0) * maxf(0.45, 1.0 - tries * 0.003)
		var p := at + Vector3(cos(ang), 0, sin(ang)) * r
		tries += 1
		if not ok.call(p):
			continue
		var crowded := false
		for q in out:
			crowded = crowded or q.distance_to(p) < ENEMY_GAP
		if not crowded:
			out.append(p)
	while out.size() < count:   # tight spot: fall back to a ring right next to the troop
		var ang := TAU * out.size() / count
		out.append(at + Vector3(cos(ang), 0, sin(ang)) * 3.0)
	if count > 0:   # berserker / leader of the pack in the middle of the arc
		var mid := at + Vector3(cos(centre), 0, sin(centre)) * 9.5
		var rest := out.slice(0, count - 1)
		if ok.call(mid) and _free_e(mid, rest):
			out[count - 1] = mid
	return out

## p is on at's terrace and can be reached from it in a straight line (fighters walk straight).
func stands_with(at: Vector3, p: Vector3, off_stairs := false) -> bool:
	if not layout.walkable(p.x, p.z):
		return false
	if off_stairs and (layout.is_stair(p.x, p.z) or layout.is_bridge(p.x, p.z)):
		return false
	var h0 := layout.walk_height(at.x, at.z)
	if absf(layout.walk_height(p.x, p.z) - h0) > 1.2:
		return false
	var d := p - at
	var steps := maxi(1, int(d.length() * 2.0))
	var prev := h0
	for s in range(1, steps + 1):
		var q := at + d * (float(s) / steps)
		var h := layout.walk_height(q.x, q.z)
		if not layout.walkable(q.x, q.z) or absf(h - prev) > IslandLayout.MAX_STEP:
			return false
		prev = h
	return _no_blocker(at, p)

## Rocks, trees, fences and houses block fighters as well (the physics blockers, layer 1).
func _no_blocker(a: Vector3, b: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var space := get_world_3d().direct_space_state
	var pq := PhysicsPointQueryParameters3D.new()
	pq.position = Vector3(b.x, 0.7, b.z)
	pq.collision_mask = 1
	if not space.intersect_point(pq, 1).is_empty():
		return false
	if a.distance_to(b) < 0.05:
		return true
	var rq := PhysicsRayQueryParameters3D.create(Vector3(a.x, 0.7, a.z), Vector3(b.x, 0.7, b.z), 1)
	return space.intersect_ray(rq).is_empty()

## Slots of the battle line around the leader: four in front (shields at the centre, warriors on
## the wings), three behind (the völva in the middle, archers on the flanks).
func battle_line(lead: Vector3, threat: Vector3) -> Dictionary:
	var side := Vector3(-threat.z, 0, threat.x)
	var front: Array[Vector3] = []
	for x in [-0.5, 0.5, -1.5, 1.5]:   # members order: shield, shield, warrior, warrior
		front.append(lead + threat * 2.4 + side * x * GAP * 1.15)
	var back: Array[Vector3] = []
	for x in [0.0, -1.2, 1.2]:   # völva, archer, archer
		back.append(lead - threat * 2.4 + side * x * GAP * 1.3)
	return {"front": front, "back": back}

## The free spot nearest to a wanted direction from the leader (front or back of the line).
func _spot_toward(lead: Vector3, dir: Vector3, taken: Array[Vector3]) -> Vector3:
	var best := Vector3.INF
	var best_score := -INF
	for ring: float in [2.0, 3.2, 4.4]:
		for i in 16:
			var ang := TAU * i / 16.0
			var off := Vector3(cos(ang), 0, sin(ang)) * ring
			var p := lead + off
			if not _free(p, taken) or not stands_with(lead, p):
				continue
			var score := off.normalized().dot(dir) - ring * 0.15
			if score > best_score:
				best_score = score
				best = p
	return best if best != Vector3.INF else _spot_near(lead, taken)

func _free_e(p: Vector3, taken: Array[Vector3]) -> bool:
	for q in taken:
		if q.distance_to(p) < ENEMY_GAP:
			return false
	return true

func _free(p: Vector3, taken: Array[Vector3]) -> bool:
	for q in taken:
		if q.distance_to(p) < GAP:
			return false
	return true

func _spot_near(lead: Vector3, taken: Array[Vector3]) -> Vector3:
	for ring: float in [2.0, 3.6, 5.2, 6.8]:
		for i in 14:
			var ang := TAU * i / 14.0 + ring
			var p := lead + Vector3(cos(ang), 0, sin(ang)) * ring
			if _free(p, taken) and stands_with(lead, p):
				return p
	return lead + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8))

func _on_fight_ended(victory: bool) -> void:
	_won = victory
	Sfx.play("victory" if victory else "defeat", null, self)
	Sfx.fade_out(_music, 2.0)
	_music = null
	_after = AFTER_FIGHT

func _after_fight() -> void:
	if not _won:   # defeat: the troop gets up, the same ambush comes again
		battle.full_restart()
		_music = Sfx.loop("mus_fight", self)
		if _big:
			world.swing_gate(false)
		toast("Niederlage · %s beginnt von vorn" % ("der große Kampf" if _big else "der Hinterhalt"))
		return
	run_gunst = battle.gunst.value
	var leader_pos := Vector3.ZERO
	var spots: Array[Vector3] = []   # everyone walks on from where they stood (troop order = members order)
	for u in battle.all_units():
		if u.team != CombatUnit.Team.TROOP:
			continue
		if u.kind == "leader":
			leader_pos = u.global_position
		else:
			spots.append(Vector3(u.global_position.x, 0, u.global_position.z))
	var centre := Vector3.ZERO   # the bundle lies where the enemies fell
	var n := 0
	for u in battle.all_units():
		if u.team == CombatUnit.Team.ENEMY:
			centre += u.global_position
			n += 1
	centre = centre / maxi(n, 1) if n > 0 else battle.fight_centre()
	battle.queue_free()
	battle = null
	troop.queue_free()
	skin.queue_free()
	var map := get_world_3d().navigation_map   # the chase can end at the edge of the walkable world
	var on_nav := NavigationServer3D.map_get_closest_point(map, Vector3(leader_pos.x, 0, leader_pos.z))
	if Vector2(on_nav.x, on_nav.z).distance_to(Vector2(leader_pos.x, leader_pos.z)) > 0.5:
		leader_pos = Vector3(on_nav.x, 0, on_nav.z)
	if not _connected(leader_pos, _fight_start):   # chased into a pocket: walk on from where the fight began
		leader_pos = _fight_start
		spots.clear()
	_spawn_troop(leader_pos)
	var ms := troop.members()
	var taken: Array[Vector3] = [leader_pos]
	for i in ms.size():   # from where they stood – or, if that was over an edge or in a rock, beside the leader
		var p: Vector3 = spots[i] if i < spots.size() else Vector3(ms[i].global_position.x, 0, ms[i].global_position.z)
		if not layout.walkable(p.x, p.z) or not stands_with(leader_pos, p) or not _free(p, taken):
			p = _spot_near(leader_pos, taken)
		taken.append(p)
		ms[i].global_position = p
	cam.target = troop.leader
	cam.zoom = _walk_zoom
	cam.glide(1.6)
	world.set_dusk(false)
	if _big:
		world.open_gate()
	_drop_loot(centre, BIG_LOOT if _big else 1, BIG_GUNST if _big else LOOT_GUNST)
	if _big:
		toast("Sieg · das Tor nach Osten ist offen")

func _drop_loot(at: Vector3, pieces: int, gunst: float) -> void:
	var lead := troop.leader.global_position
	var p := at
	if not stands_with(Vector3(lead.x, 0, lead.z), Vector3(p.x, 0, p.z)):
		p = _spot_near(Vector3(lead.x, 0, lead.z), [] as Array[Vector3])
	var away := Vector2(p.x - lead.x, p.z - lead.z)
	if away.length() < PICKUP + 1.0:   # never right under the leader's feet: the pick-up is a step of its own
		var dir := away.normalized() if away.length() > 0.1 else Vector2.RIGHT
		var q := Vector3(lead.x + dir.x * (PICKUP + 1.2), 0, lead.z + dir.y * (PICKUP + 1.2))
		if stands_with(Vector3(lead.x, 0, lead.z), q):
			p = q
	_loot_items.clear()
	for i in pieces:
		_loot_items.append(IslandLayout.LOOT[_rng.randi() % IslandLayout.LOOT.size()])
	_loot_gunst = gunst
	loot_drop = IslandWorld.loot_bundle()
	add_child(loot_drop)
	loot_drop.global_position = Vector3(p.x, layout.walk_height(p.x, p.z), p.z)
	toast("Sieg · Beute liegt bereit")

func _pick_up() -> void:
	loot.append_array(_loot_items)
	Sfx.play("loot", null, self)
	run_gunst = minf(Gunst.MAX, run_gunst + _loot_gunst)
	toast("Beute: %s · +%d Gunst" % [", ".join(_loot_items), roundi(_loot_gunst)])
	loot_drop.queue_free()
	loot_drop = null

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("back"):
		get_tree().change_scene_to_file("res://prototypes/launcher/launcher.tscn")
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		_markers_on = not _markers_on   # debug: show where the ambushes lie
		world.show_markers(_markers_on)
		return
	if battle != null:   # during a fight Space and 1/2/3 belong to Odin (the battle reads them)
		return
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
