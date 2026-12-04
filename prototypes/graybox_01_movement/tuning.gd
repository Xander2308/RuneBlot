class_name Tuning
extends RefCounted
## All tuning values of Graybox 1 in one place. Live-editable via the Tab panel.

static var leader_max_speed := 6.0
static var leader_accel := 30.0
static var leader_decel := 40.0
static var member_speed_factor := 1.25
static var spacing := 1.4
static var formation_turn_smooth := 6.0
static var net_stiffness := 8.0
static var net_neighbors := 3
static var net_anchor := 2.5
static var net_damping := 4.0
static var swarm_cohesion := 1.0
static var swarm_separation := 2.5
static var swarm_alignment := 0.8
static var swarm_seek := 2.0
static var separation_radius := 0.9
static var obstacle_feeler := 1.6
static var obstacle_push := 6.0
static var idle_delay := 0.8
static var idle_gather := 0.85
static var cam_height := 18.0
static var cam_pitch_deg := 55.0
static var cam_follow := 5.0
static var zoom_min := 10.0
static var zoom_max := 35.0

## name -> [min, max]; int-valued entries listed in INT_KEYS.
const RANGES := {
	"leader_max_speed": [2.0, 12.0],
	"leader_accel": [5.0, 80.0],
	"leader_decel": [5.0, 80.0],
	"member_speed_factor": [1.0, 2.0],
	"spacing": [0.8, 3.0],
	"formation_turn_smooth": [1.0, 20.0],
	"net_stiffness": [0.0, 30.0],
	"net_neighbors": [1, 6],
	"net_anchor": [0.0, 10.0],
	"net_damping": [0.0, 12.0],
	"swarm_cohesion": [0.0, 5.0],
	"swarm_separation": [0.0, 8.0],
	"swarm_alignment": [0.0, 5.0],
	"swarm_seek": [0.0, 8.0],
	"separation_radius": [0.4, 2.0],
	"obstacle_feeler": [0.5, 4.0],
	"obstacle_push": [0.0, 20.0],
	"idle_gather": [0.5, 1.2],
	"cam_follow": [1.0, 15.0],
}
const INT_KEYS := ["net_neighbors"]
## Static vars without a slider (still part of snapshot()).
const EXTRA_KEYS := ["idle_delay", "cam_height", "cam_pitch_deg", "zoom_min", "zoom_max"]

static func get_value(key: String) -> float:
	return float(_script().get(key))

static func set_value(key: String, v: float) -> void:
	_script().set(key, int(round(v)) if key in INT_KEYS else v)

static func _script() -> Script:
	return load("res://prototypes/graybox_01_movement/tuning.gd")

static func snapshot() -> Dictionary:
	var d := {}
	var s := _script()
	for k in RANGES.keys() + EXTRA_KEYS:
		d[k] = s.get(k)
	return d
