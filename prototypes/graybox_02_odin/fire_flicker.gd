class_name FireFlicker
extends Node
## Makes a fire light breathe.

var light: OmniLight3D
var _t := randf() * 10.0

func _process(delta: float) -> void:
	if light == null:
		return
	_t += delta
	light.light_energy = 2.6 + sin(_t * 7.3) * 0.35 + sin(_t * 13.1) * 0.25 + randf() * 0.15
