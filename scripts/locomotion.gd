class_name Locomotion
extends RefCounted
## Idle / walk / run without sliding feet. The walk and run clips are played phase-locked
## (one shared step phase) and blended by speed, and the phase advances by the distance the
## figure actually covers – so each foot stays planted while it is on the ground.
## Foot speeds measured from the clips with tools/gait probe (contact phase, model scale 1).

const GAIT := {   # kind: [walk m/s, run m/s] at model scale 1
	"warrior": [0.78, 2.74], "spearman": [0.73, 2.52], "archer": [0.77, 2.66],
	"mage": [0.74, 2.58], "saxon": [0.75, 2.57], "brute": [0.90, 3.10],
}
const WALK_TO_RUN := Vector2(1.05, 1.9)   ## m/s at scale 1: below walk, above run, blended between
const MOVING := Vector2(0.05, 0.22)       ## m/s at scale 1: idle → moving

var tree: AnimationTree
var scale := 1.0
var _walk_d := 0.8    ## m one walk cycle covers at scale 1
var _run_d := 1.7
var _walk_len := 1.0
var _run_len := 0.6
var _phase := 0.0
var step_landed := false   ## true for the frame in which a foot touches down (footstep sounds)
## Phase at which the left foot lands (the right one half a stride later), measured from the
## clips: 0.28 in the walk, 0.13 in the run.
const ARM_BONES := ["mixamorig_LeftShoulder", "mixamorig_LeftArm", "mixamorig_LeftForeArm", "mixamorig_LeftHand",
	"mixamorig_RightShoulder", "mixamorig_RightArm", "mixamorig_RightForeArm", "mixamorig_RightHand"]
const ARMS_WALK := 0.35   ## how much of the ready pose the arms keep while walking
const ARMS_RUN := 0.6     ## … and running
const LAND_WALK := 0.28
const LAND_RUN := 0.13
var _speed := 0.0

## Builds an AnimationTree next to the model's "Anim" player. Returns null if the clips are missing.
static func attach(model: Node3D, kind: String, model_scale: float) -> Locomotion:
	var ap: AnimationPlayer = model.get_node_or_null("Anim")
	if ap == null or not ap.has_animation("walk") or not ap.has_animation("run"):
		return null
	var lo := Locomotion.new()
	lo.scale = model_scale
	var g: Array = GAIT.get(kind, GAIT["warrior"])
	lo._walk_len = ap.get_animation("walk").length
	lo._run_len = ap.get_animation("run").length
	lo._walk_d = float(g[0]) * lo._walk_len
	lo._run_d = float(g[1]) * lo._run_len
	var bt := AnimationNodeBlendTree.new()
	var idle := AnimationNodeAnimation.new()
	idle.animation = &"idle"
	var walk := AnimationNodeAnimation.new()
	walk.animation = &"walk"
	var run := AnimationNodeAnimation.new()
	run.animation = &"run"
	bt.add_node(&"idle", idle, Vector2(0, 0))
	bt.add_node(&"idle_seek", AnimationNodeTimeSeek.new(), Vector2(200, 0))
	bt.add_node(&"walk", walk, Vector2(0, 150))
	bt.add_node(&"run", run, Vector2(0, 300))
	bt.add_node(&"walk_seek", AnimationNodeTimeSeek.new(), Vector2(200, 150))
	bt.add_node(&"run_seek", AnimationNodeTimeSeek.new(), Vector2(200, 300))
	bt.add_node(&"gait", AnimationNodeBlend2.new(), Vector2(400, 200))
	bt.add_node(&"move", AnimationNodeBlend2.new(), Vector2(600, 100))
	bt.connect_node(&"walk_seek", 0, &"walk")
	bt.connect_node(&"run_seek", 0, &"run")
	bt.connect_node(&"gait", 0, &"walk_seek")
	bt.connect_node(&"gait", 1, &"run_seek")
	bt.connect_node(&"idle_seek", 0, &"idle")
	bt.connect_node(&"move", 0, &"idle_seek")
	bt.connect_node(&"move", 1, &"gait")
	# arms at the ready: in motion the arms lean on the (armed) idle pose, so a warrior carries
	# sword and shield instead of pumping them like a sprinter; legs and torso keep the gait
	var idle_arms := AnimationNodeAnimation.new()
	idle_arms.animation = &"idle"
	bt.add_node(&"idle_arms", idle_arms, Vector2(600, 300))
	var arms := AnimationNodeBlend2.new()
	arms.filter_enabled = true
	var anim := ap.get_animation("walk")
	for ti in anim.get_track_count():
		var path := String(anim.track_get_path(ti))
		for bone in ARM_BONES:
			if path.ends_with(":" + bone):
				arms.set_filter_path(anim.track_get_path(ti), true)
	bt.add_node(&"arms", arms, Vector2(800, 150))
	bt.connect_node(&"arms", 0, &"move")
	bt.connect_node(&"arms", 1, &"idle_arms")
	bt.connect_node(&"output", 0, &"arms")
	var t := AnimationTree.new()
	t.name = "Locomotion"
	t.tree_root = bt
	model.add_child(t)
	t.anim_player = t.get_path_to(ap)
	t.active = true
	lo.tree = t
	lo._phase = randf()   # no two figures step or breathe in lockstep
	t.set("parameters/idle_seek/seek_request", randf() * ap.get_animation("idle").length)
	return lo

## speed: m/s the figure moves over the ground (world units).
func update(speed: float, delta: float) -> void:
	if tree == null:
		return
	_speed = lerpf(_speed, speed, 1.0 - exp(-10.0 * delta))   # no flicker from jittery velocities
	var s := _speed / maxf(scale, 0.01)
	var w := smoothstep(WALK_TO_RUN.x, WALK_TO_RUN.y, s)
	var m := smoothstep(MOVING.x, MOVING.y, s)
	var before := _phase
	_phase = fmod(_phase + s * delta / lerpf(_walk_d, _run_d, w), 1.0)
	step_landed = false
	if m > 0.5:
		var land := lerpf(LAND_WALK, LAND_RUN, w)
		for c in [land, land + 0.5]:
			if _crossed(before, _phase, c):
				step_landed = true
	tree.set("parameters/gait/blend_amount", w)
	tree.set("parameters/move/blend_amount", m)
	tree.set("parameters/arms/blend_amount", m * lerpf(ARMS_WALK, ARMS_RUN, w))
	tree.set("parameters/walk_seek/seek_request", _phase * _walk_len)
	tree.set("parameters/run_seek/seek_request", _phase * _run_len)

static func _crossed(a: float, b: float, c: float) -> bool:
	if b >= a:
		return a < c and c <= b
	return c > a or c <= b   # wrapped past 1.0

func arms_weight() -> float:
	return float(tree.get("parameters/arms/blend_amount"))

func blend_weights() -> Vector2:   ## (moving, run) – for tests
	return Vector2(float(tree.get("parameters/move/blend_amount")), float(tree.get("parameters/gait/blend_amount")))
