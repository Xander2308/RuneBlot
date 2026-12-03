class_name OdinHall
extends Node3D
## Odins Höhle: Seher am Altar, die Welt liegt in der Schale.
## Modelle aus Meshy (assets/models), vereinheitlicht durch tools/normalize_model.py.
## Maßstab: 1 Meter in der Höhle = M Welteinheiten der Kampfwelt.

const BOWL_R := 18.0 # Innenradius am Wasser (Kollision, passt zur Altar-Schale)
const RIM_Y := 2.6
const M := 48.7
const ALTAR_SCALE := 0.59
const RIM_LOCAL := Vector3(-0.033, 0.5, 0.023) # Schalenrand-Mitte im Altar-Modell

var hand: Node3D
var hand_rest := Transform3D()
var odin: Node3D
var odin_cam := Transform3D()
var world: Node3D
var candles: Array[OmniLight3D] = []
var fire_light: OmniLight3D


func build() -> void:
	_build_bowl_collision()
	world = Node3D.new()
	world.name = "OdinWorld"
	world.scale = Vector3.ONE * M
	# Altar so setzen, dass der Schalenrand genau auf dem Rand der Kampfwelt liegt
	var rim_world := RIM_LOCAL * ALTAR_SCALE * M
	world.position = Vector3(0, RIM_Y, 0) - rim_world
	add_child(world)
	_place("res://assets/models/altar_cut.glb", Vector3.ZERO, 0.0, ALTAR_SCALE)
	_place("res://assets/models/cave.glb", Vector3(0.1, -0.02, -2.7), 0.0, 1.45)
	odin = _place("res://assets/models/odin2.glb", Vector3(0.88, -0.42, 0.02), -PI / 2, 1.0)
	_build_hand()
	_build_lights()
	_build_embers()
	# Kamera: vor dem Altar, leicht erhöht, Odin angeschnitten rechts im Bild
	var eye := _w(Vector3(-1.0, 1.3, 2.0))
	var look := _w(Vector3(0.22, 0.5, -0.35))
	odin_cam = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)


func _w(local: Vector3) -> Vector3:
	return world.position + local * M


func _place(path: String, pos: Vector3, rot_y: float, scl: float) -> Node3D:
	var scene: PackedScene = load(path)
	var n := scene.instantiate() as Node3D
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * scl
	world.add_child(n)
	_fix_materials(n)
	return n


func _fix_materials(n: Node) -> void:
	# Vertex-Farben als Grundfarbe, matt, Facetten bleiben flach
	for c in n.get_children():
		_fix_materials(c)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.92
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.layers = 2


func _build_bowl_collision() -> void:
	# Unsichtbare Schale für die Würfelphysik (sichtbar ist das Altar-Modell)
	var prof := [
		Vector2(0.0, -1.8), Vector2(16.4, -1.8), Vector2(17.6, -0.6), Vector2(BOWL_R, 1.2),
		Vector2(18.6, RIM_Y), Vector2(19.6, RIM_Y + 0.3), Vector2(20.5, RIM_Y),
	]
	var seg := 48
	var faces := PackedVector3Array()
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		for j in prof.size() - 1:
			var p0: Vector2 = prof[j]
			var p1: Vector2 = prof[j + 1]
			var v := [
				Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x), Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x),
				Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x), Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x),
			]
			for k in [0, 1, 2, 0, 2, 3]:
				faces.append(v[k])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var body := StaticBody3D.new()
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	pm.bounce = 0.35
	body.physics_material_override = pm
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _build_hand() -> void:
	# Die Hand des Sehers, kommt beim Wurf über die Schale
	hand = Node3D.new()
	hand.name = "Hand"
	world.add_child(hand)
	var model: PackedScene = load("res://assets/models/hand.glb")
	var h := model.instantiate() as Node3D
	h.rotation = Vector3(0, PI, -0.4)
	h.scale = Vector3.ONE * 0.9
	hand.add_child(h)
	h.visible = false # Odins eigene Hände sind im Modell; Wurf-Animation folgt per Rig
	_fix_materials(h)
	hand_rest = Transform3D(Basis.from_euler(Vector3(0, -0.3, 0)), Vector3(1.6, 0.9, 0.9))
	hand.transform = hand_rest


func _build_lights() -> void:
	# Lichtstrahl durch den Höhleneingang
	var beam := SpotLight3D.new()
	beam.light_color = Color("a9c8ff")
	beam.light_energy = 30.0
	beam.light_volumetric_fog_energy = 9.0
	beam.spot_range = 9.0 * M
	beam.spot_angle = 9.0
	beam.spot_attenuation = 0.6
	beam.shadow_enabled = false
	world.add_child(beam)
	beam.position = Vector3(-0.6, 4.2, -4.2)
	beam.look_at(world.to_global(Vector3(0.05, 0.0, 0.1)) , Vector3.UP)
	# Kerzen am Altar
	for p in [Vector3(-0.45, 0.42, 0.35), Vector3(0.5, 0.42, -0.35), Vector3(-0.3, 0.42, -0.5)]:
		var l := OmniLight3D.new()
		l.light_color = Color("ffae5a")
		l.light_energy = 4.0
		l.omni_range = 2.4 * M
		l.omni_attenuation = 1.4
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = 0.3
		l.position = p
		world.add_child(l)
		candles.append(l)
		var flame := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.006
		fm.height = 0.022
		fm.radial_segments = 6
		fm.rings = 3
		flame.mesh = fm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("ffd27a")
		mat.emission_enabled = true
		mat.emission = Color("ffb347")
		mat.emission_energy_multiplier = 6.0
		flame.material_override = mat
		flame.position = p
		world.add_child(flame)
	# Warmes Seitenlicht auf Odin (Kerzenschein von unten)
	var rim := OmniLight3D.new()
	rim.light_color = Color("ff9c50")
	rim.light_energy = 3.0
	rim.light_volumetric_fog_energy = 0.0
	rim.omni_range = 1.8 * M
	rim.position = Vector3(0.45, 0.55, 0.35)
	world.add_child(rim)
	# Kaltes Streulicht an den Höhlenwänden
	var cold := OmniLight3D.new()
	cold.light_color = Color("6f8fc8")
	cold.light_energy = 1.2
	cold.light_volumetric_fog_energy = 0.0
	cold.omni_range = 5.0 * M
	cold.position = Vector3(-0.3, 2.6, -3.2)
	world.add_child(cold)
	# Glut der Feuerstelle im Hintergrund
	fire_light = OmniLight3D.new()
	fire_light.light_color = Color("ff7a2e")
	fire_light.light_energy = 4.0
	fire_light.omni_range = 3.0 * M
	fire_light.position = Vector3(0.9, 0.25, -2.0)
	world.add_child(fire_light)


func _build_embers() -> void:
	var p := GPUParticles3D.new()
	p.amount = 120
	p.lifetime = 4.0
	p.position = Vector3(0.9, 0.15, -2.0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.15 * M * 0.1
	pm.initial_velocity_max = 0.4 * M * 0.1
	pm.gravity = Vector3(0, 0.05, 0) * M
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25 * M * 0.02
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 2.0
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.006, 0.006) * M
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color("ffb04a")
	mat.emission_enabled = true
	mat.emission = Color("ff8a2a")
	mat.emission_energy_multiplier = 8.0
	q.material = mat
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(Vector3(-2, -1, -2) * M * 0.02, Vector3(4, 8, 4) * M * 0.02)
	world.add_child(p)


func setup_environment(env: Environment) -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("05070b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("4a5a7a")
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 2.0
	env.ssao_intensity = 2.5
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.15
	env.glow_hdr_threshold = 1.2
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0014
	env.volumetric_fog_albedo = Color("8ea4c8")
	env.volumetric_fog_emission = Color("0a0e16")
	env.volumetric_fog_length = 260.0
	env.volumetric_fog_anisotropy = 0.55
	env.fog_enabled = false


func animate(t: float) -> void:
	for i in candles.size():
		candles[i].light_energy = 4.0 + sin(t * 9.0 + i * 1.7) * 0.25 + sin(t * 23.0 + i) * 0.12
	fire_light.light_energy = 4.0 + sin(t * 7.0) * 0.6 + sin(t * 17.0) * 0.3
	if odin:
		odin.position.y = -0.42 + sin(t * 1.1) * 0.003


func throw_motion() -> Tween:
	# Hand fährt über die Schale, holt aus und öffnet sich
	var over := Transform3D(Basis.from_euler(Vector3(0.2, -0.6, 0.0)), Vector3(0.28, 0.62, 0.12))
	var tw := create_tween()
	tw.tween_property(hand, "transform", over, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(hand, "rotation:x", 0.9, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	return tw


func rest_motion() -> void:
	var tw := create_tween()
	tw.tween_property(hand, "transform", hand_rest, 0.9).set_trans(Tween.TRANS_SINE)
