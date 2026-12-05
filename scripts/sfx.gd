class_name Sfx
## Sound effects. The files are synthesised by tools/synth_sfx.py (no samples, no licences).
## Sfx.play("hit_metal", where, parent) – a random variant, slightly detuned, placed in the world
## (heard from the camera). Many identical sounds in the same instant are thinned out, so a
## melee of eight does not turn into a wall of noise.

const DIR := "res://assets/audio/"
const NAMES := ["hit_metal", "hit_flesh", "swing", "bow", "arrow_hit", "bolt", "death", "drum",
	"lightning", "roots", "valkyrie", "horn", "smash", "fire", "galdr", "loot", "gate",
	"victory", "defeat", "click", "step", "mus_fight", "amb_wind", "amb_sea", "amb_fire"]
const MAX_SAME := 3          # of one sound within WINDOW_MS
const WINDOW_MS := 110
## Mix: per-sound level, so a single file need not be re-rendered to balance the fight.
const GAIN := {"hit_metal": -7.0, "hit_flesh": -5.0, "swing": -13.0, "bow": -10.0, "arrow_hit": -9.0,
	"bolt": -9.0, "death": -6.0, "drum": -3.0, "lightning": 0.0, "roots": -3.0, "valkyrie": -4.0,
	"horn": -4.0, "smash": -2.0, "fire": -6.0, "galdr": -7.0, "loot": -8.0, "gate": -6.0,
	"victory": -3.0, "defeat": -3.0, "click": -12.0, "step": -17.0, "mus_fight": -11.0, "amb_wind": -15.0, "amb_sea": -13.0, "amb_fire": -12.0}

static var muted := false
static var _streams := {}     # name -> Array[AudioStream]
static var _recent := {}      # name -> Array[int] (msec of the last plays)

static func variants(n: String) -> int:
	return _load(n).size()

static func stream_for(n: String) -> AudioStream:
	var list := _load(n)
	return null if list.is_empty() else list[randi() % list.size()]

static func reset() -> void:
	_recent.clear()

## A one-shot. `at` is a world position (Vector3) or null for a flat sound (UI, stings).
static func play(n: String, at: Variant, parent: Node, db := 0.0, pitch_var := 0.07) -> Node:
	if muted or parent == null or not parent.is_inside_tree():
		return null
	var s := stream_for(n)
	if s == null:
		return null
	var now := Time.get_ticks_msec()
	var hist: Array = _recent.get(n, [])
	hist = hist.filter(func(t: int) -> bool: return now - t < WINDOW_MS)
	if hist.size() >= MAX_SAME:
		_recent[n] = hist
		return null
	hist.append(now)
	_recent[n] = hist
	var vol: float = GAIN.get(n, -6.0) + db
	var pitch := 1.0 + randf_range(-pitch_var, pitch_var)
	var p: Node
	if at is Vector3:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = s
		p3.volume_db = vol + 6.0          # the camera hangs ~25 m above the fight
		p3.unit_size = 16.0
		p3.panning_strength = 0.6
		p3.attenuation_filter_cutoff_hz = 9000.0
		p3.pitch_scale = pitch
		parent.add_child(p3)
		p3.global_position = at
		p3.play()
		p = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.stream = s
		p2.volume_db = vol
		p2.pitch_scale = pitch
		parent.add_child(p2)
		p2.play()
		p = p2
	p.finished.connect(p.queue_free)
	return p

## Fade a bed out and remove it (music at the end of a fight).
static func fade_out(p: Node, sec := 1.5) -> void:
	if p == null or not is_instance_valid(p) or not p.is_inside_tree():
		return
	var tw := p.create_tween()
	tw.tween_property(p, "volume_db", -60.0, sec).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(p.queue_free)

## A looping bed (wind, sea) – flat, or at a place (a camp fire).
static func loop(n: String, parent: Node, at: Variant = null, db := 0.0) -> Node:
	var s := stream_for(n)
	if s == null or parent == null:
		return null
	var p: Node
	if at is Vector3:
		var p3 := AudioStreamPlayer3D.new()
		p3.unit_size = 6.0
		p3.max_distance = 45.0
		p3.stream = s
		p3.volume_db = GAIN.get(n, -10.0) + db + 6.0
		parent.add_child(p3)
		p3.global_position = at
		p = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.stream = s
		p2.volume_db = GAIN.get(n, -10.0) + db
		parent.add_child(p2)
		p = p2
	if not muted:
		p.call("play", 0.0 if n.begins_with("mus_") else randf() * 5.0)   # beds start somewhere else in their loop
	return p

static func _load(n: String) -> Array:
	if _streams.has(n):
		return _streams[n]
	var list: Array = []
	if ResourceLoader.exists(DIR + n + ".ogg"):
		list.append(load(DIR + n + ".ogg"))
	else:
		var i := 0
		while ResourceLoader.exists(DIR + "%s_%d.ogg" % [n, i]):
			list.append(load(DIR + "%s_%d.ogg" % [n, i]))
			i += 1
	if n.begins_with("amb_") or n.begins_with("mus_"):
		for s in list:
			(s as AudioStreamOggVorbis).loop = true
	_streams[n] = list
	return list
