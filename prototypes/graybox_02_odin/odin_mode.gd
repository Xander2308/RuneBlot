class_name OdinMode
extends Node
## Odin's intervention as a state machine. Hourglass drains (real time) only while choosing.

signal state_changed(state: int)
signal released(power: int, at: Vector3)

enum State { IDLE, CHOOSE_POWER, CHOOSE_TARGET, THROW, ROLL, READ }
enum { BLITZ, ROOTS, VALKYRIE }
const MIN_FREE := 1.0  ## Gunst that must stay free after reserving (else the hourglass ends at once)

var state: State = State.IDLE
var power := -1
var target_point := Vector3.ZERO
var combo := {}
var casts := 0
var battle: Battle
var bowl: Bowl
var _read_left := 0.0
var _throw_seed := 1

func setup(b: Battle, bw: Bowl) -> void:
	battle = b
	bowl = bw
	bowl.visible = false
	bowl.settled.connect(_on_settled)
	battle.ended.connect(func(_v): _close())

func can_enter() -> bool:
	return state == State.IDLE and battle.started and not battle.is_over and battle.gunst.can_enter(BattleTuning.min_cost() + MIN_FREE)

func affordable(p: int) -> bool:
	return battle.gunst.value >= Powers.cost(p) + MIN_FREE

func try_enter() -> bool:
	if not can_enter():
		return false
	battle.world_speed = BattleTuning.odin_world_speed
	power = -1
	_set_state(State.CHOOSE_POWER)
	return true

func choose_power(p: int) -> bool:
	if state != State.CHOOSE_POWER and state != State.CHOOSE_TARGET:
		return false
	if not affordable(p):
		return false  # keeps an earlier, affordable choice
	battle.gunst.unreserve()
	battle.gunst.reserve(Powers.cost(p))
	power = p
	_set_state(State.CHOOSE_TARGET)
	return true

func choose_target(point: Vector3) -> bool:
	if state != State.CHOOSE_TARGET or not Powers.valid_target(power, point, battle):
		return false
	target_point = point
	bowl.visible = true
	bowl.hide_labels()
	_set_state(State.THROW)
	return true

func throw_bag() -> void:
	if state != State.THROW:
		return
	_throw_seed += 1
	bowl.throw(int(Time.get_ticks_usec()) + _throw_seed)
	_set_state(State.ROLL)

func cancel() -> void:
	if state == State.CHOOSE_POWER or state == State.CHOOSE_TARGET:
		_close()

## Input helpers (keys / click), ignored outside the step they belong to.
func handle_space() -> void:
	match state:
		State.IDLE:
			try_enter()
		State.CHOOSE_POWER, State.CHOOSE_TARGET:
			cancel()
		State.THROW:
			throw_bag()

func handle_power_key(p: int) -> void:
	if state == State.CHOOSE_POWER or state == State.CHOOSE_TARGET:
		choose_power(p)

func handle_click(point: Vector3) -> void:
	match state:
		State.CHOOSE_TARGET:
			choose_target(point)
		State.THROW:
			throw_bag()

func _process(delta: float) -> void:
	if battle == null:
		return
	match state:
		State.CHOOSE_POWER, State.CHOOSE_TARGET, State.THROW:
			if not battle.gunst.drain(BattleTuning.gunst_drain * delta) and power < 0:
				_close()  # nothing reserved and nothing left
			elif battle.gunst.free_part() <= 0.0001 and power >= 0:
				_close()  # hourglass ran out before the throw
			elif power < 0 and battle.gunst.value < BattleTuning.min_cost() + MIN_FREE:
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
	var at := Powers.apply(power, target_point, combo, battle)
	casts += 1
	bowl.visible = false
	_set_state(State.IDLE)
	released.emit(power, at)

func _close() -> void:
	if state == State.IDLE:
		return
	battle.gunst.unreserve()
	battle.world_speed = 1.0
	bowl.stop()
	bowl.visible = false
	power = -1
	_set_state(State.IDLE)

func _set_state(s: State) -> void:
	state = s
	state_changed.emit(s)
