class_name IslandCamera
extends Node3D
## Follows the leader. One zoom value spans the close-up (the benchmark framing of the battle
## camera) and the whole island seen like a model on a table. Mouse wheel or +/- zoom.

const CLOSE_OFFSET := Vector3(0, 6.8, 9.2)   ## same as BattleCamera.HOME_OFFSET
const FAR_OFFSET := Vector3(-30.0, 100.0, 122.0)   ## from the front left, like the reference
const ISLAND_CENTRE := Vector3(-3, 0, -12)
const FOLLOW := 3.0
const ZOOM_RATE := 5.0

var target: Node3D
var layout: IslandLayout
var zoom := 0.18          ## 0 close-up … 1 whole island
var _calm := 0.0
var _lift := 0.0          ## 0…1: how far the camera swings up over a cliff in the way
var _trauma := 0.0        ## 0…1, decays; offset grows with its square (small hits barely move it)
var _shake_t := 0.0          ## s left of a slow, cinematic move (fight start / end)
var camera: Camera3D
var _z := 0.18            ## smoothed zoom
var _focus := Vector3.ZERO

func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.far = 600.0
	add_child(camera)
	camera.current = true
	camera.attributes = CameraAttributesPractical.new()
	snap()

func snap() -> void:
	_z = zoom
	_focus = _target_point()
	_apply()

func shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)

## The next couple of seconds the camera glides instead of following snappily.
func glide(sec := 2.2) -> void:
	_calm = sec

func zoom_by(d: float) -> void:
	zoom = clampf(zoom + d, 0.0, 1.0)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(-0.06)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(0.06)
	elif e is InputEventKey and e.pressed:
		if e.keycode == KEY_MINUS or e.keycode == KEY_KP_SUBTRACT:
			zoom_by(0.12)
		elif e.keycode == KEY_PLUS or e.keycode == KEY_KP_ADD or e.keycode == KEY_EQUAL:
			zoom_by(-0.12)

func _process(delta: float) -> void:
	_trauma = maxf(0.0, _trauma - delta * 1.6)
	_shake_t += delta
	var k := 0.35 if _calm > 0.0 else 1.0
	_calm -= delta
	_z = lerpf(_z, zoom, 1.0 - exp(-ZOOM_RATE * k * delta))
	_focus = _focus.lerp(_target_point(), 1.0 - exp(-FOLLOW * k * delta))
	_apply()

## The leader (at the height it stands on) close up; the island centre when zoomed out.
func _target_point() -> Vector3:
	var p := ISLAND_CENTRE
	if target:
		p = target.global_position
		if layout:
			p.y = layout.walk_height(p.x, p.z)
	return p.lerp(ISLAND_CENTRE, smoothstep(0.45, 0.95, zoom))

func _apply() -> void:
	if camera == null:
		return
	var t := _z * _z * (3.0 - 2.0 * _z)
	var off := CLOSE_OFFSET.lerp(FAR_OFFSET, pow(_z, 1.6))
	off = _clear_offset(off)
	var jolt := Vector3(sin(_shake_t * 37.0), sin(_shake_t * 41.0 + 1.3), sin(_shake_t * 29.0 + 2.1)) * _trauma * _trauma * 0.35
	camera.global_position = _focus + off + jolt
	camera.look_at(_focus + Vector3(0, lerpf(0.6, 0.0, t), 0) + jolt * 0.5)
	var a := camera.attributes as CameraAttributesPractical
	a.dof_blur_far_enabled = _z < 0.35   # only the close-up gets the miniature depth of field
	a.dof_blur_far_distance = off.length() + 8.0
	a.dof_blur_far_transition = 12.0
	a.dof_blur_amount = 0.08

## A cliff between camera and troop: swing the offset up toward a top-down view (smoothly)
## until the line is clear.
func _clear_offset(off: Vector3) -> Vector3:
	var want := 0.0
	for i in 9:
		var k := i / 8.0
		if not view_blocked(_focus + _lifted(off, k)):
			want = k
			break
		want = 1.0
	var dt := get_process_delta_time()
	_lift = move_toward(_lift, want, (3.0 if want > _lift else 0.8) * maxf(dt, 0.001))
	return _lifted(off, _lift)

func _lifted(off: Vector3, k: float) -> Vector3:
	var top := Vector3(off.x * 0.25, off.length(), off.z * 0.25).normalized() * off.length()
	return off.slerp(top, k) if k > 0.0 else off

func view_blocked(from: Vector3) -> bool:
	if layout == null:
		return false
	var to := _focus + Vector3(0, 1.0, 0)
	for k in range(1, 16):
		var q := from.lerp(to, k / 16.0)
		if q.x > layout.X0 and q.x < layout.X0 + layout.W and q.z > layout.Z0 and q.z < layout.Z0 + layout.H and layout.height(q.x, q.z) > q.y + 0.3:
			return true
	return false

func camera_distance() -> float:
	return camera.global_position.distance_to(_focus)
