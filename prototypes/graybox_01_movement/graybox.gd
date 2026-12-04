extends Node3D
## Graybox 1 – Bewegung. Root: wires level, troop, camera, HUD.

var level: GrayboxLevel

func _ready() -> void:
	level = GrayboxLevel.new()
	add_child(level)
	level.build()
