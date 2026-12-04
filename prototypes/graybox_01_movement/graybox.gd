extends Node3D
## Graybox 1 – Bewegung. Root: wires level, troop, camera, HUD.

var level: GrayboxLevel
var troop: Troop

func _ready() -> void:
	level = GrayboxLevel.new()
	add_child(level)
	level.build()
	troop = Troop.new()
	add_child(troop)
	troop.spawn(GrayboxLevel.SPAWN, 1)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mode_1"):
		troop.mode = Troop.Mode.FORMATION
	elif event.is_action_pressed("mode_2"):
		troop.mode = Troop.Mode.NET
	elif event.is_action_pressed("mode_3"):
		troop.mode = Troop.Mode.SWARM
	elif event.is_action_pressed("cycle_shape"):
		troop.cycle_shape()
