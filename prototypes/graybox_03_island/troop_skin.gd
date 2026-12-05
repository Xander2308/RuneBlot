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

var troop: Troop
var layout: IslandLayout
var _models: Array[Node3D] = []
var _anims: Array[AnimationPlayer] = []
var _locos: Array = []   ## Locomotion per member (null if a model lacks walk/run)
var _leader_loco: Locomotion
var leader_model: Node3D
var leader_ring: MeshInstance3D   ## soft painted gold ring: who sets the way
var _leader_anim: AnimationPlayer

func setup(t: Troop, l: IslandLayout) -> void:
	troop = t
	layout = l
	_skin_leader()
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
		_locos.append(Locomotion.attach(model, MODEL_FOR.get(m.role, "warrior"), 1.65 if lead else 1.45))

func _skin_leader() -> void:
	var lead := troop.leader
	for c in lead.get_children():   # capsule, nose and the old torus would sit under the terrain
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = false
	leader_model = CharFactory.make("warrior")
	leader_model.scale = Vector3.ONE * 1.65
	leader_model.rotation.y = PI   # the models look along +Z, TroopMember walks along −Z
	lead.add_child(leader_model)
	var mat := LookMaterials.facet(Color(1.18, 1.1, 0.95), Color(1.0, 0.82, 0.5), 0.5, 0.5)
	for mi in leader_model.find_children("*", "MeshInstance3D", true, false):
		for si in (mi as MeshInstance3D).mesh.get_surface_count():
			(mi as MeshInstance3D).set_surface_override_material(si, mat)
	_leader_anim = leader_model.get_node("Anim")
	_leader_anim.play("idle")
	_leader_loco = Locomotion.attach(leader_model, "warrior", 1.65)
	leader_ring = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.1, 2.1)
	qm.orientation = PlaneMesh.FACE_Y
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	# gold band with a thin dark edge: reads on sunlit yellow grass as well as on dark mud
	sm.shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float band = smoothstep(0.58, 0.64, r) * (1.0 - smoothstep(0.8, 0.86, r));
	float edge = smoothstep(0.82, 0.86, r) * (1.0 - smoothstep(0.9, 0.96, r));
	ALBEDO = mix(vec3(0.12, 0.07, 0.02), vec3(1.0, 0.74, 0.25), band / max(band + edge, 0.001));
	ALPHA = band * 0.85 + edge * 0.45;
}
"""
	qm.material = sm
	leader_ring.mesh = qm
	leader_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lead.add_child(leader_ring)

var _prev := {}
var _prev_yaw := {}

## Lean into turns a little: the body rolls toward the inside of the curve.
func _lean(n: Node3D, model: Node3D, delta: float) -> void:
	var yaw := n.rotation.y
	var rate := 0.0
	if _prev_yaw.has(n) and delta > 0.0:
		rate = angle_difference(_prev_yaw[n], yaw) / delta
	_prev_yaw[n] = yaw
	var want := clampf(rate * 0.035, -0.14, 0.14)
	model.rotation.z = lerpf(model.rotation.z, want, 1.0 - exp(-8.0 * delta))

## How fast a figure really moves over the ground (pushing against a wall is not walking).
func _ground_speed(n: Node3D, delta: float) -> float:
	var p := Vector2(n.global_position.x, n.global_position.z)
	var sp := 0.0
	if _prev.has(n) and delta > 0.0:
		sp = p.distance_to(_prev[n]) / delta
	_prev[n] = p
	return minf(sp, 12.0)

func _physics_process(delta: float) -> void:
	if troop == null:
		return
	var lp := troop.leader.global_position
	var lift := layout.walk_height(lp.x, lp.z) - lp.y
	leader_model.position.y = lift
	leader_ring.position.y = lift + 0.04
	_leader_loco.update(_ground_speed(troop.leader, delta), delta)
	if _leader_loco.step_landed:   # every footfall heard: the troop has weight
		Sfx.play("step", leader_model.global_position, self, 0.0, 0.12)
	_lean(troop.leader, leader_model, delta)
	var ms := troop.members()
	for k in mini(ms.size(), _models.size()):
		var m := ms[k]
		var p := m.global_position
		_models[k].position.y = layout.walk_height(p.x, p.z) - p.y
		var sp := _ground_speed(m, delta)
		if _locos[k] != null:
			_locos[k].update(sp, delta)
			if _locos[k].step_landed:
				Sfx.play("step", _models[k].global_position, self, -5.0, 0.15)
		_lean(m, _models[k], delta)
