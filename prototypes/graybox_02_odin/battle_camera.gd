class_name BattleCamera
extends Node3D
## Fixed overview camera that dives toward the action for Odin's moment and drifts back out.
## Runs on real time (tweens), independent of the battle's slow motion.

const HOME_POS := Vector3(0, 11.0, 13.5)
const HOME_LOOK := Vector3(0, 0, -0.5)
const CLOSE_OFFSET := Vector3(0, 6.5, 8.0)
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
	_apply(HOME_POS, HOME_LOOK)

func focus(point: Vector3) -> void:
	_go(point + CLOSE_OFFSET, point, IN_TIME, 0.0, Tween.EASE_OUT)

func back_home(delay := HOLD_AFTER) -> void:
	_go(HOME_POS, HOME_LOOK, OUT_TIME, delay, Tween.EASE_IN_OUT)

func snap_home() -> void:
	if _tw:
		_tw.kill()
	_apply(HOME_POS, HOME_LOOK)

func is_home() -> bool:
	return camera.position.distance_to(HOME_POS) < 0.05

func camera_distance() -> float:
	return camera.position.distance_to(_look)

func _go(pos: Vector3, look: Vector3, time: float, delay: float, ease_type: int) -> void:
	if _tw:
		_tw.kill()
	var from_pos := camera.position
	var from_look := _look
	_tw = create_tween()
	if delay > 0.0:
		_tw.tween_interval(delay)
	_tw.tween_method(func(t: float): _apply(from_pos.lerp(pos, t), from_look.lerp(look, t)), 0.0, 1.0, time).set_trans(Tween.TRANS_CUBIC).set_ease(ease_type)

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
