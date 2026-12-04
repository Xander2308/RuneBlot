class_name TroopLeader
extends TroopMember
## The player-controlled leader: WASD with acceleration/deceleration.

var _script_input := Vector2.ZERO
var _use_script := false

func set_script_input(dir: Vector2) -> void:
	_use_script = true
	_script_input = dir.limit_length(1.0)

func _input_dir() -> Vector2:
	if _use_script:
		return _script_input
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")

func _physics_process(delta: float) -> void:
	var dir := _input_dir()
	var target := dir * Tuning.leader_max_speed
	var rate := Tuning.leader_accel if dir.length() > 0.01 else Tuning.leader_decel
	var v := vel2().move_toward(target, rate * delta)
	velocity = Vector3(v.x, 0, v.y)
	move_and_slide()
	global_position.y = 0.0
	_turn(delta)
