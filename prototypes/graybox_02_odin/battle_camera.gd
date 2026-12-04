class_name BattleCamera
extends Node3D
## Close camera that drifts after the fight (benchmark: the close-up target frame), dives in
## for Odin's moment and drifts back out.
## Runs on real time (tweens), independent of the battle's slow motion.

const HOME_OFFSET := Vector3(0, 6.8, 9.2)
const HOME_LOOK := Vector3(0, 0, -0.5)
const CLOSE_OFFSET := Vector3(0, 4.2, 5.4)
const FOLLOW_RATE := 1.6   # how quickly the framing catches up with the fight

## Where the fight is; the battle updates this every frame.
var track_point := HOME_LOOK
var _home_look := HOME_LOOK
var _following := true   # false while focused on Odin's moment or flying back
const IN_TIME := 0.6
const HOLD_AFTER := 0.8
const OUT_TIME := 1.8

var camera: Camera3D
var _look := HOME_LOOK
var _tw: Tween

func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 45
	add_child(camera)
	camera.current = true
	var attrs := CameraAttributesPractical.new()  # tilt-shift: sharp action, soft fore- and background
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_near_enabled = false  # near blur turned floating dust into bright bokeh discs
	attrs.dof_blur_amount = 0.1
	camera.attributes = attrs
	_apply(HOME_LOOK + HOME_OFFSET, HOME_LOOK)

func _process(delta: float) -> void:
	_home_look = _home_look.lerp(track_point, 1.0 - exp(-FOLLOW_RATE * delta))
	if _following:
		_apply(_home_look + HOME_OFFSET, _home_look)

func look_point() -> Vector3:
	return _look

func focus(point: Vector3) -> void:
	_following = false
	_go(point + CLOSE_OFFSET, point, IN_TIME, 0.0, Tween.EASE_OUT)

func back_home(delay := HOLD_AFTER) -> void:
	_following = false
	_go(Vector3.ZERO, Vector3.ZERO, OUT_TIME, delay, Tween.EASE_IN_OUT, true)
	_tw.finished.connect(func(): _following = true)

func snap_home() -> void:
	if _tw:
		_tw.kill()
	_tw = null
	_following = true
	track_point = HOME_LOOK
	_home_look = HOME_LOOK
	_apply(HOME_LOOK + HOME_OFFSET, HOME_LOOK)

func is_home() -> bool:
	return _following and camera.position.distance_to(_home_look + HOME_OFFSET) < 0.05

func camera_distance() -> float:
	return camera.position.distance_to(_look)

## live_home: aim at the (still drifting) home framing instead of a fixed pos/look.
func _go(pos: Vector3, look: Vector3, time: float, delay: float, ease_type: int, live_home := false) -> void:
	if _tw:
		_tw.kill()
	var from_pos := camera.position
	var from_look := _look
	_tw = create_tween()
	if delay > 0.0:
		_tw.tween_interval(delay)
	_tw.tween_method(func(t: float):
		var p := _home_look + HOME_OFFSET if live_home else pos
		var l := _home_look if live_home else look
		_apply(from_pos.lerp(p, t), from_look.lerp(l, t)), 0.0, 1.0, time).set_trans(Tween.TRANS_CUBIC).set_ease(ease_type)

func _apply(pos: Vector3, look: Vector3) -> void:
	camera.position = pos
	_look = look
	camera.look_at(look, Vector3.UP)
	var a := camera.attributes as CameraAttributesPractical
	if a:
		var d := pos.distance_to(look)
		a.dof_blur_far_distance = d + 4.0
		a.dof_blur_far_transition = 8.0
		a.dof_blur_near_distance = maxf(d - 5.0, 0.5)
		a.dof_blur_near_transition = 4.0
