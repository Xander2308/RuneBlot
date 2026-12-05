extends SceneTree
## Dev only: a bot plays Level 1 from the left village to the right one – every ambush (detours
## too), the big fight, Odin when it pays – and reports what goes wrong.
## godot --headless --path . --fixed-fps 60 -s tools/autoplay.gd [-- shots]

const STUCK_TIME := 3.0
var s: Node3D
var log_lines: PackedStringArray = []
var t := 0.0
var targets: Array[Vector3] = []
var issues := {}
var fight_log: Array = []
var _fight_t0 := 0.0
var _fight_name := ""
var _min_troop := 99
var no_odin := false
var _last_pos := Vector3.ZERO
var _still := 0.0
var _far_t := 0.0
var _path: PackedVector3Array = []
var _path_i := 0
var _repath := 0.0
var shots := false
var _next_shot := 0.0
var _shot_n := 0

func _initialize() -> void:
	_go.call_deferred()

func note(kind: String, text: String) -> void:
	if not issues.has(kind):
		issues[kind] = []
	if issues[kind].size() < 6:
		issues[kind].append("t=%.0fs %s" % [t, text])

func _go() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	no_odin = "no_odin" in OS.get_cmdline_user_args()
	if shots:
		Engine.max_physics_steps_per_frame = 40
		DirAccess.make_dir_recursive_absolute("res://build/auto")
	s = load("res://prototypes/graybox_03_island/island.tscn").instantiate()
	root.add_child(s)
	for i in 30:
		await physics_frame
	# route: main path with the detours to the side ambushes
	var L := IslandLayout
	var mp: Array = L.MAIN_PATH
	for p in mp:
		targets.append(p)
		if p.is_equal_approx(Vector3(-40, 0, 4)):
			targets.append_array([Vector3(-30, 0, -26), Vector3(-24, 0, -36), Vector3(-14, 0, -46), L.AMBUSHES[1][1], Vector3(-14, 0, -46), Vector3(-24, 0, -36), Vector3(-30, 0, -26), Vector3(-40, 0, 4)])
		if p.is_equal_approx(Vector3(32, 0, 8)):
			targets.append_array([Vector3(34, 0, 22), L.AMBUSHES[4][1], Vector3(34, 0, 22), Vector3(32, 0, 8)])
		if p.is_equal_approx(Vector3(42, 0, -12)):
			targets.append_array([Vector3(41, 0, -20), L.AMBUSHES[3][1], Vector3(41, 0, -20)])
	var dt := 1.0 / Engine.physics_ticks_per_second
	var last_report := 0.0
	while t < 900.0 and not targets.is_empty():
		await physics_frame
		t += dt
		if shots and t >= _next_shot:
			_next_shot = t + (2.0 if s.battle != null else 4.0)
			root.get_texture().get_image().save_jpg("res://build/auto/%03d_%s.jpg" % [_shot_n, ("fight" if s.battle != null else "walk")], 0.8)
			_shot_n += 1
		_check_camera()
		if s.battle != null:
			_play_fight()
			continue
		if _fight_name != "":
			fight_log.append("%s: %.0fs, troop down to %d/8" % [_fight_name, t - _fight_t0, _min_troop])
			_fight_name = ""
			_min_troop = 99
		_walk(dt)
		if t - last_report > 30.0:
			last_report = t
			print("t=%.0f leader %s targets left %d" % [t, str(s.troop.leader.global_position.snapped(Vector3.ONE * 0.1)), targets.size()])
	_report()
	quit()

func _walk(dt: float) -> void:
	var lead: TroopLeader = s.troop.leader
	var lp := lead.global_position
	var goal: Vector3 = targets[0]
	if Vector2(lp.x, lp.z).distance_to(Vector2(goal.x, goal.z)) < 1.6:
		targets.pop_front()
		_path = PackedVector3Array()
		lead.set_script_input(Vector2.ZERO)
		return
	_repath -= dt
	if _path.is_empty() or _repath <= 0.0:
		_repath = 1.0
		var map: RID = s.get_world_3d().navigation_map
		_path = NavigationServer3D.map_get_path(map, Vector3(lp.x, 0, lp.z), Vector3(goal.x, 0, goal.z), true)
		_path_i = 1
		if _path.size() < 2:
			note("no_path", "no nav path from %s to %s" % [lp.snapped(Vector3.ONE * 0.1), goal])
			_path = PackedVector3Array([lp, goal])
	while _path_i < _path.size() - 1 and Vector2(lp.x, lp.z).distance_to(Vector2(_path[_path_i].x, _path[_path_i].z)) < 0.8:
		_path_i += 1
	var wp := _path[mini(_path_i, _path.size() - 1)]
	var d := Vector2(wp.x - lp.x, wp.z - lp.z)
	lead.set_script_input(d.normalized() if d.length() > 0.05 else Vector2.ZERO)
	# stuck leader
	if lp.distance_to(_last_pos) < 0.02:
		_still += dt
		if _still > STUCK_TIME:
			note("leader_stuck", "leader stuck at %s heading for %s" % [lp.snapped(Vector3.ONE * 0.1), goal])
			_still = -5.0
			# nudge sideways so the run goes on
			lead.global_position += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	else:
		_still = maxf(0.0, _still - dt)
	_last_pos = lp
	# followers left behind
	var far := 0.0
	var far_m: TroopMember = null
	for m in s.troop.members():
		if m.global_position.distance_to(lp) > far:
			far = m.global_position.distance_to(lp)
			far_m = m
		var mp: Vector3 = m.global_position
		if not _near_walkable(mp):
			note("member_off_ground", "%s on non-walkable cell %s" % [TroopMember.Role.keys()[m.role], mp.snapped(Vector3.ONE * 0.1)])
	if far > 14.0:
		_far_t += dt
		if _far_t > 6.0:
			note("stragglers", "%s %.0f m behind, stuck at %s (leader %s)" % [TroopMember.Role.keys()[far_m.role], far, far_m.global_position.snapped(Vector3.ONE * 0.1), lp.snapped(Vector3.ONE * 0.1)])
			_far_t = -10.0
	else:
		_far_t = 0.0
	if not _near_walkable(lp):
		note("leader_off_ground", "leader on non-walkable cell %s" % lp.snapped(Vector3.ONE * 0.1))

## The camera must not sit inside the terrain or look at the troop through a cliff.
func _check_camera() -> void:
	if fmod(t, 1.0) > 0.02:
		return
	var c: Vector3 = s.cam.camera.global_position
	var f: Vector3 = s.cam._focus
	var L: IslandLayout = s.layout
	if c.x > L.X0 and c.x < L.X0 + L.W and c.z > L.Z0 and c.z < L.Z0 + L.H and c.y < L.height(c.x, c.z) + 0.8:
		note("camera_in_ground", "camera %s under/at terrain" % c.snapped(Vector3.ONE * 0.1))
	for k in range(1, 20):
		var q := c.lerp(f + Vector3(0, 1.0, 0), k / 20.0)
		if q.x > L.X0 and q.x < L.X0 + L.W and q.z > L.Z0 and q.z < L.Z0 + L.H and L.height(q.x, q.z) > q.y + 0.3:
			note("camera_blocked", "terrain between camera and %s (at %s, %s)" % [f.snapped(Vector3.ONE * 0.1), q.snapped(Vector3.ONE * 0.1), "fight" if s.battle != null else "walk"])
			break

## A capsule pressed against a blocker sits a hair inside the blocked cell: allow 0.4 m.
func _near_walkable(p: Vector3) -> bool:
	for o in [Vector2.ZERO, Vector2(0.4, 0), Vector2(-0.4, 0), Vector2(0, 0.4), Vector2(0, -0.4)]:
		if s.layout.walkable(p.x + o.x, p.z + o.y):
			return true
	return false

func _play_fight() -> void:
	var b: Battle = s.battle
	if _fight_name == "":
		_fight_name = "big" if s._big else IslandLayout.AMBUSHES[s._ambush][0]
		_fight_t0 = t
	_min_troop = mini(_min_troop, b.living(CombatUnit.Team.TROOP).size())
	if b.is_over and b.living(CombatUnit.Team.TROOP).is_empty() and not issues.has("defeats_" + _fight_name):
		note("defeats_" + _fight_name, "the troop fell")
	if t - _fight_t0 > 120.0:
		note("fight_too_long", "%s still running after 120 s (%d vs %d)" % [_fight_name, b.living(CombatUnit.Team.TROOP).size(), b.living(CombatUnit.Team.ENEMY).size()])
		for u in b.living(CombatUnit.Team.ENEMY):
			u.take_damage(99999.0, null)
	# fighters standing still without a target although enemies live
	if b.started and not b.is_over and fmod(t, 5.0) < 0.02:
		for u in b.living(CombatUnit.Team.TROOP) + b.living(CombatUnit.Team.ENEMY):
			var p := u.global_position
			if not _near_walkable(p):
				note("unit_off_ground", "%s at %s" % [u.kind, p.snapped(Vector3.ONE * 0.1)])
	# Odin like a sensible player
	if not no_odin and b.odin and b.odin.state == OdinMode.State.IDLE and b.started and not b.is_over:
		var want := -1
		var bz := b.berserker
		if bz and bz.alive and bz.windup_left >= 0.0 and b.odin.usable(OdinMode.BLITZ):
			want = OdinMode.BLITZ
		elif b.odin.usable(OdinMode.VALKYRIE) and b.living(CombatUnit.Team.TROOP).size() <= 6:
			want = OdinMode.VALKYRIE
		elif b.odin.usable(OdinMode.ROOTS) and b.living(CombatUnit.Team.ENEMY).size() >= 4 and b.gunst.value >= 60.0:
			want = OdinMode.ROOTS
		if want >= 0 and b.odin.try_enter():
			b.odin.choose_power(want)
			fight_log.append("  Odin %s in %s" % [Powers.NAMES[want], _fight_name])

func _report() -> void:
	print("\n===== AUTOPLAY REPORT (%.0f s simulated) =====" % t)
	print("targets left: %d" % targets.size())
	print("arrived at goal: %s" % str(s._arrived))
	print("loot: %s  gunst: %.0f" % [str(s.loot), s.run_gunst])
	print("fights:")
	for f in fight_log:
		print("  " + str(f))
	print("issues:")
	for k in issues:
		print("  [%s]" % k)
		for line in issues[k]:
			print("     " + line)
	if issues.is_empty():
		print("  none")
