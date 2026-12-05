extends Node3D
## Graybox 3 – Level 1 island. The Graybox-1 troop walks from the village on the left to the village
## on the right. Step 2: each ambush is a real Graybox-2 fight on the spot (Odin: Space, 1/2/3), at
## dusk; a victory leaves a loot bundle, Gunst carries on to the next fight. The big fight is still
## only marked. Keys as Graybox 1 (WASD, 1/2/3, F, R); mouse wheel or +/- zoom; Esc menu.

const KIND_FOR := {TroopMember.Role.LEADER: "leader", TroopMember.Role.SHIELD: "shield", TroopMember.Role.WARRIOR: "warrior",
	TroopMember.Role.ARCHER: "archer", TroopMember.Role.MAGE: "mage"}
const AFTER_FIGHT := 2.5   ## s the victory / defeat banner stays before the island takes over again
const LOOT_GUNST := 5.0    ## a loot bundle also holds a little Gunst
const PICKUP := 1.6        ## m
const FIGHT_ZOOM := 0.0    ## the battle close-up (the benchmark framing)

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
var _loot_item := ""
var _ambush := -1
var _after := -1.0
var _won := false
var _walk_zoom := 0.18
var _fight_mark: Node3D
var _status: Label
var _help: Label
var _rng := RandomNumberGenerator.new()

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

func _hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var title := _label(UiArt.title_font(), 22, UiArt.GOLD)
	title.text = "Level 1 · Vom Dorf links zum Dorf rechts"
	title.position = Vector2(20, 14)
	cl.add_child(title)
	var help := _label(UiArt.body_font(), 15, Color(0.85, 0.8, 0.7, 0.5))
	_help = help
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
	_status = _label(UiArt.body_font(), 18, UiArt.BONE)
	_status.anchor_left = 1.0
	_status.anchor_right = 1.0
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.position = Vector2(-620, 16)
	_status.size = Vector2(600, 60)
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

func toast(text: String) -> void:
	_toast.text = text
	_toast_t = 3.5

func _spawn_troop(at: Vector3) -> void:
	troop = Troop.new()
	add_child(troop)
	troop.spawn(Vector3(at.x, 0, at.z), 1)
	skin = TroopSkin.new()
	add_child(skin)
	skin.setup(troop, layout)

func _process(delta: float) -> void:
	_toast_t -= delta
	_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
	_status.visible = battle == null
	_help.visible = battle == null   # the battle HUD brings its own key line
	_toast.position.y = 190 if battle != null else 70   # below the Gunst ring and the Odin prompt
	world.see_through(cam._focus, 4.5 * (1.0 - smoothstep(0.15, 0.4, cam.zoom)))
	_status.text = "Gunst %d%s" % [roundi(run_gunst), ("\nBeute: " + ", ".join(loot)) if not loot.is_empty() else ""]
	if battle != null:
		_fight_mark.global_position = battle.fight_centre()
		if _after >= 0.0:
			_after -= delta
			if _after < 0.0:
				_after_fight()
		return
	var lp := troop.leader.global_position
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
	if not _seen.has("big") and Vector2(lp.x, lp.z).distance_to(Vector2(bf.x, bf.z)) < 7.0:
		_seen["big"] = true
		toast("Der große Kampf\n(kommt in Schritt 3)")
	var g := IslandLayout.GOAL
	if not _arrived and Vector2(lp.x, lp.z).distance_to(Vector2(g.x, g.z)) < 4.0:
		_arrived = true
		toast("Ziel erreicht – Level 1 geschafft")

# ================================================================ ambush fights

func _start_ambush(k: int) -> void:
	var a: Array = IslandLayout.AMBUSHES[k]
	_ambush = k
	var lp := troop.leader.global_position
	var lead := Vector3(lp.x, 0, lp.z)
	var troop_spec: Array = [["leader", TroopMember.Role.LEADER, lead]]
	var placed: Array[Vector3] = [lead]
	for m in troop.members():   # a straggler (on the stairs, below the cliff) joins at the leader's side
		var p := Vector3(m.global_position.x, 0, m.global_position.z)
		if p.distance_to(lead) > 6.0 or not stands_with(lead, p):
			p = _spot_near(lead, placed)
		placed.append(p)
		troop_spec.append([KIND_FOR[m.role], m.role, p])
	var spots := ambush_spots(Vector3(lp.x, 0, lp.z), (a[3] as Array).size() + (1 if a[4] else 0))
	var enemy_spec: Array = []
	for i in (a[3] as Array).size():
		enemy_spec.append([a[3][i], spots[i]])
	battle = Battle.new()
	battle.standalone = false
	battle.with_ui = true
	battle.seed = 11 + k
	battle.start_delay = 1.2
	battle.troop_spec = troop_spec
	battle.enemy_spec = enemy_spec
	battle.berserker_at = spots[spots.size() - 1] if a[4] else null
	battle.gunst_start = run_gunst
	battle.ground = layout.walk_height
	add_child(battle)
	battle.ended.connect(_on_fight_ended)
	troop.visible = false
	troop.process_mode = Node.PROCESS_MODE_DISABLED
	skin.process_mode = Node.PROCESS_MODE_DISABLED
	_fight_mark.global_position = battle.fight_centre()
	cam.target = _fight_mark
	_walk_zoom = cam.zoom
	cam.zoom = FIGHT_ZOOM
	world.set_dusk(true)
	world.clear_marker(a[0])
	if loot_drop != null:   # an unclaimed bundle would sit in the middle of the next fight
		_pick_up()
	toast("Hinterhalt · %s!" % a[0])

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
			crowded = crowded or q.distance_to(p) < 1.2
		if not crowded:
			out.append(p)
	while out.size() < count:   # tight spot: fall back to a ring right next to the troop
		var ang := TAU * out.size() / count
		out.append(at + Vector3(cos(ang), 0, sin(ang)) * 3.0)
	if count > 0:   # berserker / leader of the pack in the middle of the arc
		var mid := at + Vector3(cos(centre), 0, sin(centre)) * 9.5
		if ok.call(mid):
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
	return true

func _spot_near(lead: Vector3, taken: Array[Vector3]) -> Vector3:
	for ring: float in [1.6, 2.6, 3.6]:
		for i in 12:
			var ang := TAU * i / 12.0 + ring
			var p := lead + Vector3(cos(ang), 0, sin(ang)) * ring
			var free := true
			for q in taken:
				free = free and q.distance_to(p) > 1.0
			if free and stands_with(lead, p):
				return p
	return lead + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8))

func _on_fight_ended(victory: bool) -> void:
	_won = victory
	_after = AFTER_FIGHT

func _after_fight() -> void:
	if not _won:   # defeat: the troop gets up, the same ambush comes again
		battle.full_restart()
		toast("Niederlage · der Hinterhalt beginnt von vorn")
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
	_spawn_troop(leader_pos)
	var ms := troop.members()
	for i in mini(ms.size(), spots.size()):
		ms[i].global_position = spots[i]
	cam.target = troop.leader
	cam.zoom = _walk_zoom
	world.set_dusk(false)
	_drop_loot(centre)

func _drop_loot(at: Vector3) -> void:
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
	_loot_item = IslandLayout.LOOT[_rng.randi() % IslandLayout.LOOT.size()]
	loot_drop = IslandWorld.loot_bundle()
	add_child(loot_drop)
	loot_drop.global_position = Vector3(p.x, layout.walk_height(p.x, p.z), p.z)
	toast("Sieg · Beute liegt bereit")

func _pick_up() -> void:
	loot.append(_loot_item)
	run_gunst = minf(Gunst.MAX, run_gunst + LOOT_GUNST)
	toast("Beute: %s · +%d Gunst" % [_loot_item, roundi(LOOT_GUNST)])
	loot_drop.queue_free()
	loot_drop = null

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("back"):
		get_tree().change_scene_to_file("res://prototypes/launcher/launcher.tscn")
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
