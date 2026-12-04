class_name Tuning
extends RefCounted
## All tuning values of Graybox 1 in one place. Live-editable via the Tab panel.
## Defaults = Alex' values from the first playtest (04.12.2026).

static var leader_max_speed := 7.13
static var leader_accel := 34.17
static var leader_decel := 31.14
static var member_speed_factor := 1.56
static var spacing := 1.65
static var formation_turn_smooth := 11.69
static var net_stiffness := 17.6
static var net_neighbors := 2
static var net_anchor := 6.9
static var net_damping := 3.04
static var swarm_cohesion := 2.19
static var swarm_separation := 2.98
static var swarm_alignment := 0.59
static var swarm_seek := 4.25
static var separation_radius := 1.34
static var obstacle_feeler := 3.11
static var obstacle_push := 10.03
static var idle_delay := 0.8
static var idle_gather := 0.87
static var cam_height := 18.0
static var cam_pitch_deg := 55.0
static var cam_follow := 12.55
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
