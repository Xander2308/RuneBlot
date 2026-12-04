class_name CameraRig
extends Node3D
## Angled top-down camera that follows the target smoothly; mouse wheel zooms.

var target: Node3D
var zoom := 22.0
var camera: Camera3D

func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 40.0
	add_child(camera)
	camera.current = true
	_place_camera()
	if target:
		global_position = target.global_position

func zoom_by(amount: float) -> void:
	zoom = clampf(zoom + amount, Tuning.zoom_min, Tuning.zoom_max)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(-1.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.5)

func _process(delta: float) -> void:
	if target:
		var to := target.global_position
		global_position = global_position.lerp(to, 1.0 - exp(-Tuning.cam_follow * delta))
	_place_camera()

func _place_camera() -> void:
	if camera == null:
		return
	var p := deg_to_rad(Tuning.cam_pitch_deg)
	camera.position = Vector3(0, sin(p) * zoom, cos(p) * zoom)
	camera.rotation = Vector3(-p, 0, 0)
