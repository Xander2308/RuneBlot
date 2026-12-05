class_name TroopSkin
extends Node
## Puts the rigged Viking models (CharFactory) on the Graybox-1 troop: capsules hidden, idle/run
## by speed, and lifted onto the terrain height (movement itself stays flat).

const MODEL_FOR := {
	TroopMember.Role.LEADER: "warrior",
	TroopMember.Role.SHIELD: "spearman",
	TroopMember.Role.WARRIOR: "warrior",
	TroopMember.Role.ARCHER: "archer",
	TroopMember.Role.MAGE: "mage",
}
const RUN_SPEED := 0.6

var troop: Troop
var layout: IslandLayout
var _models: Array[Node3D] = []
var _anims: Array[AnimationPlayer] = []

func setup(t: Troop, l: IslandLayout) -> void:
	troop = t
	layout = l
	for m in troop.members():
		for c in m.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = false
		var model := CharFactory.make(MODEL_FOR.get(m.role, "warrior"))
		var lead := m.role == TroopMember.Role.LEADER
		model.scale = Vector3.ONE * (1.65 if lead else 1.45)
		model.rotation.y = PI   # the models look along +Z, TroopMember walks along −Z
		m.add_child(model)
		var mat := LookMaterials.facet(Color(1.15, 1.08, 0.95) if lead else Color(1, 1, 1), Color(1.0, 0.82, 0.5), 0.45, 0.5)
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			for si in (mi as MeshInstance3D).mesh.get_surface_count():
				(mi as MeshInstance3D).set_surface_override_material(si, mat)
		var anim: AnimationPlayer = model.get_node("Anim")
		anim.play("idle")
		_models.append(model)
		_anims.append(anim)

func _process(_delta: float) -> void:
	if troop == null:
		return
	var ms := troop.members()
	for k in mini(ms.size(), _models.size()):
		var m := ms[k]
		var p := m.global_position
		_models[k].position.y = layout.walk_height(p.x, p.z) - p.y
		var sp := m.vel2().length()
		var clip := "run" if sp > RUN_SPEED else "idle"
		if _anims[k].current_animation != clip:
			_anims[k].play(clip, CharFactory.BLEND)
		_anims[k].speed_scale = clampf(sp / 5.0, 0.7, 1.4) if clip == "run" else 1.0
