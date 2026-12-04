extends Node3D
## Graybox 1 – Bewegung. Root: wires level, troop, camera, HUD.

var level: GrayboxLevel
var troop: Troop
var cam: CameraRig
var panel: TuningPanel

func _ready() -> void:
	level = GrayboxLevel.new()
	add_child(level)
	level.build()
	troop = Troop.new()
	add_child(troop)
	troop.spawn(GrayboxLevel.SPAWN, 1)
	cam = CameraRig.new()
	cam.target = troop.leader
	add_child(cam)
	panel = TuningPanel.new()
	panel.troop = troop
	add_child(panel)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mode_1"):
		troop.mode = Troop.Mode.FORMATION
	elif event.is_action_pressed("mode_2"):
		troop.mode = Troop.Mode.NET
	elif event.is_action_pressed("mode_3"):
		troop.mode = Troop.Mode.SWARM
	elif event.is_action_pressed("cycle_shape"):
		troop.cycle_shape()
	elif event.is_action_pressed("regroup"):
		troop.regroup()
	elif event.is_action_pressed("back"):
		get_tree().change_scene_to_file("res://prototypes/launcher/launcher.tscn")
