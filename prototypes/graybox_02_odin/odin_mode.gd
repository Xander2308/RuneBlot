class_name OdinMode
extends Node
## Odin's moment (v2): Space → slow motion, bowl appears, 8 s to pick a power →
## dice fall automatically → numbers pop → real time, the power strikes. Targets are automatic.

signal state_changed(state: int)
signal entered(focus: Vector3)
signal released(power: int, at: Vector3)

enum State { IDLE, CHOOSE, ROLL, READ }
enum { BLITZ, ROOTS, VALKYRIE }

const CHOOSE_TIME := 8.0  ## s (real time) to pick a power

var state: State = State.IDLE
var power := -1
var combo := {}
var casts := 0
var battle: Battle
var bowl: Bowl
var _left := 0.0
var _read_left := 0.0
var _throw_seed := 1

func setup(b: Battle, bw: Bowl) -> void:
	battle = b
	bowl = bw
	bowl.visible = false
	bowl.settled.connect(_on_settled)
	battle.ended.connect(func(_v): _close())

func can_enter() -> bool:
	return state == State.IDLE and battle.started and not battle.is_over and battle.gunst.can_enter(BattleTuning.min_cost())

func affordable(p: int) -> bool:
	return battle.gunst.value >= Powers.cost(p)

func has_target(p: int) -> bool:
	return Powers.auto_target(p, battle) != null

func usable(p: int) -> bool:
	return affordable(p) and has_target(p)

func time_left() -> float:
	return _left if state == State.CHOOSE else 0.0

func try_enter() -> bool:
	if not can_enter():
		return false
	battle.world_speed = BattleTuning.odin_world_speed
	power = -1
	_left = CHOOSE_TIME
	bowl.visible = true
	bowl.rest_pose()
	_set_state(State.CHOOSE)
	entered.emit(_focus_point())
	return true

## Pick a power: dice fall at once. Target is chosen automatically at release.
func choose_power(p: int) -> bool:
	if state != State.CHOOSE or not usable(p):
		return false
	battle.gunst.reserve(Powers.cost(p))
	power = p
	_throw_seed += 1
	bowl.throw(int(Time.get_ticks_usec()) + _throw_seed)
	_set_state(State.ROLL)
	return true

func cancel() -> void:
	if state == State.CHOOSE:
		_close()

func handle_space() -> void:
	match state:
		State.IDLE:
			try_enter()
		State.CHOOSE:
			cancel()

func handle_power_key(p: int) -> void:
	choose_power(p)

func _process(delta: float) -> void:
	if battle == null:
		return
	match state:
		State.CHOOSE:
			_left -= delta
			if _left <= 0.0:
				_close()
		State.READ:
			_read_left -= delta
			if _read_left <= 0.0:
				_release()

func _on_settled(readings: Dictionary) -> void:
	if state != State.ROLL:
		return
	combo = BagRules.combo(readings)
	bowl.show_combo(readings, combo)
	_read_left = BattleTuning.read_show_time
	_set_state(State.READ)

func _release() -> void:
	battle.gunst.spend_reserved()
	battle.world_speed = 1.0
	var target = Powers.auto_target(power, battle)
	var at := Powers.apply(power, target if target != null else _focus_point(), combo, battle)
	casts += 1
	bowl.visible = false
	var p := power
	power = -1
	_set_state(State.IDLE)
	released.emit(p, at)

func _close() -> void:
	if state == State.IDLE:
		return
	battle.gunst.unreserve()
	battle.world_speed = 1.0
	bowl.stop()
	bowl.visible = false
	power = -1
	_set_state(State.IDLE)

## Where the camera looks: the berserker if he is winding up, else the middle of the fight.
func _focus_point() -> Vector3:
	var bz := battle.berserker
	if bz and bz.alive and bz.windup_left >= 0.0:
		return bz.global_position
	var c := Vector3.ZERO
	var n := 0
	for u in battle.all_units():
		if u.alive:
			c += u.global_position
			n += 1
	return c / n if n > 0 else Vector3.ZERO

func _set_state(s: State) -> void:
	state = s
	state_changed.emit(s)
