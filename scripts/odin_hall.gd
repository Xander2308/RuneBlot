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

const T_RELEASE := 1.14 # Sekunden nach Wurfbeginn öffnet sich die Hand
const ODIN_POS := Vector3(0.74, -0.66, 0.26)
const ODIN_ROT := -1.95
const X := Vector3.RIGHT
const Z := Vector3.BACK

var hand: Node3D
var odin: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var poses := {}
var mini: BattleMap
var glow_light: OmniLight3D
var hover := 0.0
var hover_target := 0.0

const MINI := 0.52 # Größe der Miniaturwelt in der Schale
var odin_cam := Transform3D()
const BENCH_POS := Vector3(-0.72, 0.0, -0.55)
const RACK_POS := Vector3(-0.66, 0.44, -0.95)
const RACK_ROT := 0.5
var chest: Node3D
var rack: Node3D
var bench_lamp: OmniLight3D
var herb_nodes: Array[MeshInstance3D] = []
var world: Node3D
var candles: Array[OmniLight3D] = []
var fire_light: OmniLight3D


func build() -> void:
	world = Node3D.new()
	world.name = "OdinWorld"
	world.scale = Vector3.ONE * M
	# Altar so setzen, dass der Schalenrand genau auf dem Rand der Kampfwelt liegt
	var rim_world := RIM_LOCAL * ALTAR_SCALE * M
	world.position = Vector3(0, RIM_Y, 0) - rim_world
	add_child(world)
	_place("res://assets/models/altar_cut.glb", Vector3.ZERO, 0.0, ALTAR_SCALE)
	_place("res://assets/models/cave.glb", Vector3(0.1, -0.02, -2.9), 0.0, 1.5)
	_build_odin()
	_build_miniature()
	_build_lights()
	_build_stations()
	_build_embers()
	# Kamera: vor dem Altar, leicht erhöht, Odin angeschnitten rechts im Bild
	var eye := _w(Vector3(0.12, 0.68, 1.25))
	var look := _w(Vector3(-0.02, 0.42, -0.9))
	odin_cam = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)


func _w(local: Vector3) -> Vector3:
	return world.global_position + local * M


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


func _build_stations() -> void:
	## Odins Werkbank mit der Würfeltruhe und der Kräuterständer: die Orte, an denen er sich vorbereitet
	_place("res://assets/models/hub/tisch.glb", BENCH_POS, 0.5, 0.33)
	chest = _place("res://assets/models/hub/truhe.glb", BENCH_POS + Vector3(0.02, 0.33, 0.0), 0.75, 0.17)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffb066")
	lamp.light_energy = 9.0
	lamp.light_volumetric_fog_energy = 0.3
	lamp.omni_range = 1.5 * M
	lamp.omni_attenuation = 0.7
	lamp.light_cull_mask = 2
	lamp.position = BENCH_POS + Vector3(0.12, 0.5, 0.3)
	world.add_child(lamp)
	bench_lamp = lamp
	rack = _place("res://assets/models/hub/staender.glb", RACK_POS, RACK_ROT, 0.62)
	var rl := OmniLight3D.new()
	rl.light_color = Color("ffc78a")
	rl.light_energy = 8.0
	rl.light_volumetric_fog_energy = 0.2
	rl.omni_range = 1.3 * M
	rl.omni_attenuation = 0.7
	rl.light_cull_mask = 2
	rl.position = RACK_POS + Vector3(0.15, 0.3, 0.35).rotated(Vector3.UP, RACK_ROT)
	world.add_child(rl)


func set_herbs(names: Array) -> void:
	## Hängt die getrockneten Kräuter an den Ständer (flache, ausgeschnittene Bündel)
	for h in herb_nodes:
		h.queue_free()
	herb_nodes.clear()
	for i in names.size():
		var tex: Texture2D = load("res://assets/hub/%s.png" % names[i])
		var q := QuadMesh.new()
		var hgt := 0.2
		q.size = Vector2(hgt * tex.get_width() / tex.get_height(), hgt)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 1.0
		mi.material_override = m
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# obere Stange des Ständers, von links nach rechts
		var x := -0.3 + 0.2 * i
		var off := Vector3(x, 0.4, 0.03).rotated(Vector3.UP, RACK_ROT)
		mi.position = RACK_POS + off
		mi.rotation.y = RACK_ROT + (0.12 if i % 2 == 0 else -0.1)
		world.add_child(mi)
		herb_nodes.append(mi)


func chest_center() -> Vector3:
	return _w(BENCH_POS + Vector3(0.02, 0.42, 0.0))


func rack_center() -> Vector3:
	return _w(RACK_POS + Vector3(0, 0.3, 0))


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


# ---------------------------------------------------------------- Miniaturwelt in der Schale
func _build_miniature() -> void:
	# Ein verkleinertes Abbild der Karte. Gespielt wird in der echten Welt, nicht hier.
	mini = BattleMap.new()
	mini.water_r = BOWL_R / MINI
	add_child(mini)
	mini.build()
	mini.scale = Vector3.ONE * MINI
	mini.position = Vector3(0, 0.25, 0)
	if mini.sun:
		mini.sun.queue_free()
		mini.sun = null
	for b in mini.find_children("*", "CollisionObject3D", true, false):
		(b as CollisionObject3D).collision_layer = 0
		(b as CollisionObject3D).collision_mask = 0


func bowl_center() -> Vector3:
	return global_position + Vector3(0, 0.6, 0)


func bowl_rim_point() -> Vector3:
	return global_position + Vector3(BOWL_R, RIM_Y, 0)


# ---------------------------------------------------------------- Odin (geriggt)
# Posen als Drehungen im Modellraum (Y oben, Blick +Z, links +X), Eltern zuerst.
const BODY := [["Spine", X, 12.0], ["Spine1", X, 10.0], ["Neck", X, 8.0], ["Head", X, 14.0]]
const L_ARM := [["LeftArm", Z, -44.0], ["LeftArm", X, -16.0], ["LeftForeArm", X, -38.0]]
const POSES := {
	"base": [BODY, L_ARM, [["RightArm", Z, 44.0], ["RightArm", X, -14.0], ["RightForeArm", X, -36.0]]],
	"breath": [[["Spine", X, 13.5], ["Spine1", X, 11.0], ["Neck", X, 8.0], ["Head", X, 12.0]], L_ARM,
		[["RightArm", Z, 44.0], ["RightArm", X, -15.0], ["RightForeArm", X, -39.0]]],
	"gather": [[["Spine", X, 7.0], ["Spine1", X, 8.0], ["Neck", X, 6.0], ["Head", X, 10.0]], L_ARM,
		[["RightArm", Z, 40.0], ["RightArm", X, -12.0], ["RightForeArm", X, -100.0], ["RightHand", X, -15.0]]],
	"shake": [[["Spine", X, 7.0], ["Spine1", X, 8.0], ["Neck", X, 6.0], ["Head", X, 9.0]], L_ARM,
		[["RightArm", Z, 40.0], ["RightArm", X, -14.0], ["RightForeArm", X, -86.0], ["RightHand", X, 12.0]]],
	"reach": [[["Spine", X, 17.0], ["Spine1", X, 13.0], ["Neck", X, 8.0], ["Head", X, 16.0]], L_ARM,
		[["RightArm", Z, 30.0], ["RightArm", X, -72.0], ["RightForeArm", X, -22.0], ["RightHand", X, -10.0]]],
	"release": [[["Spine", X, 18.0], ["Spine1", X, 13.0], ["Neck", X, 8.0], ["Head", X, 16.0]], L_ARM,
		[["RightArm", Z, 30.0], ["RightArm", X, -78.0], ["RightForeArm", X, -8.0], ["RightHand", X, 45.0]]],
	"after": [[["Spine", X, 15.0], ["Spine1", X, 12.0], ["Neck", X, 8.0], ["Head", X, 15.0]], L_ARM,
		[["RightArm", Z, 30.0], ["RightArm", X, -74.0], ["RightForeArm", X, -12.0], ["RightHand", X, 25.0]]],
}
const ANIM_BONES := ["Spine", "Spine1", "Neck", "Head", "LeftArm", "LeftForeArm", "RightArm", "RightForeArm", "RightHand"]


func _build_odin() -> void:
	odin = _place("res://assets/chars/odin.glb", ODIN_POS, ODIN_ROT, 1.0)
	skel = odin.find_children("*", "Skeleton3D", true, false)[0]
	var att := BoneAttachment3D.new()
	att.bone_name = "mixamorig_RightHand"
	skel.add_child(att)
	hand = Node3D.new()
	hand.position = Vector3(0, 0.12, 0.03)
	att.add_child(hand)
	for name: String in POSES.keys():
		poses[name] = _capture(POSES[name])
	skel.reset_bone_poses()
	anim = AnimationPlayer.new()
	anim.name = "Anim"
	odin.add_child(anim)
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", _clip([[0.0, "base"], [2.4, "breath"], [4.8, "base"]], true))
	lib.add_animation("throw", _clip([[0.0, "base"], [0.5, "gather"], [0.62, "shake"], [0.74, "gather"],
		[1.02, "reach"], [T_RELEASE, "release"], [1.8, "after"], [3.0, "base"]], false))
	anim.add_animation_library("", lib)
	anim.play("idle")


func _rot(bone: String, axis: Vector3, deg: float) -> void:
	# Dreht einen Knochen um eine Achse des Modellraums (um sein Gelenk)
	var i := skel.find_bone("mixamorig_" + bone)
	var g := skel.get_bone_global_pose(i)
	var ng := Transform3D(Basis(axis, deg_to_rad(deg)) * g.basis, g.origin)
	var p := skel.get_bone_parent(i)
	var pg := skel.get_bone_global_pose(p) if p >= 0 else Transform3D()
	skel.set_bone_pose_rotation(i, (pg.affine_inverse() * ng).basis.get_rotation_quaternion())


func _capture(groups: Array) -> Dictionary:
	skel.reset_bone_poses()
	for g: Array in groups:
		for r: Array in g:
			_rot(r[0], r[1], r[2])
	var out := {}
	for b: String in ANIM_BONES:
		out[b] = skel.get_bone_pose_rotation(skel.find_bone("mixamorig_" + b))
	return out


func _clip(keys: Array, loop: bool) -> Animation:
	var a := Animation.new()
	var base := str(odin.get_path_to(skel))
	for b: String in ANIM_BONES:
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, NodePath("%s:mixamorig_%s" % [base, b]))
		a.track_set_interpolation_type(tr, Animation.INTERPOLATION_CUBIC)
		for k: Array in keys:
			var q: Quaternion = poses[k[1]][b]
			a.rotation_track_insert_key(tr, k[0], q)
	a.length = keys[keys.size() - 1][0]
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	return a


func play_throw() -> void:
	anim.play("throw", 0.2)
	anim.queue("idle")


func hand_position() -> Vector3:
	return hand.global_position


func debug_pose(name: String) -> void:
	anim.stop()
	for b: String in ANIM_BONES:
		var q: Quaternion = poses[name][b]
		skel.set_bone_pose_rotation(skel.find_bone("mixamorig_" + b), q)


func _build_lights() -> void:
	# Höhleneingang hinten links: helle Öffnung + Lichtstrahlen, die schräg in die Höhle fallen
	var opening := MeshInstance3D.new()
	var om := QuadMesh.new()
	om.size = Vector2(0.45, 0.8)
	opening.mesh = om
	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.albedo_color = Color("dfeaff")
	omat.emission_enabled = true
	omat.emission = Color("c8dcff")
	omat.emission_energy_multiplier = 1.6
	opening.material_override = omat
	opening.position = Vector3(-1.75, 1.75, -4.95)
	opening.layers = 2
	world.add_child(opening)
	for k in 3:
		var beam := SpotLight3D.new()
		beam.light_cull_mask = 2
		beam.light_color = Color("b4ccff")
		beam.light_energy = 18.0
		beam.light_volumetric_fog_energy = 7.0
		beam.spot_range = 8.0 * M
		beam.spot_angle = 5.0 + k * 2.5
		beam.spot_attenuation = 0.4
		beam.shadow_enabled = true
		world.add_child(beam)
		beam.position = Vector3(-1.8 + k * 0.18, 2.2, -4.6)
		beam.look_at(world.to_global(Vector3(-1.0 + k * 0.3, 0.0, -1.9)), Vector3.UP)
	# Dichter Dunst nur im Bereich der Strahlen
	var fv := FogVolume.new()
	fv.size = Vector3(1.4, 2.6, 3.4)
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	var fmat := FogMaterial.new()
	fmat.density = 0.008
	fmat.albedo = Color("a8bde0")
	fv.material = fmat
	fv.position = Vector3(-1.2, 1.1, -3.1)
	world.add_child(fv)
	# Kerzen links und rechts der Schale
	for p in [Vector3(-0.62, 0.3, 0.12), Vector3(0.58, 0.3, 0.22), Vector3(0.55, 0.3, -0.5)]:
		var candle := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.016
		cm.bottom_radius = 0.018
		cm.height = 0.05
		cm.radial_segments = 7
		candle.mesh = cm
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color("e9dcc0")
		cmat.emission_enabled = true
		cmat.emission = Color("ffb35a")
		cmat.emission_energy_multiplier = 0.25
		candle.material_override = cmat
		candle.position = p + Vector3(0, 0.035, 0)
		candle.layers = 2
		world.add_child(candle)
		var l := OmniLight3D.new()
		l.light_cull_mask = 2
		l.light_color = Color("ffae5a")
		l.light_energy = 3.5
		l.omni_range = 1.6 * M
		l.omni_attenuation = 1.6
		l.shadow_enabled = true
		l.light_volumetric_fog_energy = 0.4
		l.position = p + Vector3(0, 0.11, 0)
		world.add_child(l)
		candles.append(l)
		var flame := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.008
		fm.height = 0.03
		fm.radial_segments = 6
		fm.rings = 3
		flame.mesh = fm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("ffe0a0")
		mat.emission_enabled = true
		mat.emission = Color("ffb347")
		mat.emission_energy_multiplier = 9.0
		flame.material_override = mat
		flame.position = p + Vector3(0, 0.09, 0)
		world.add_child(flame)
	# Warmes Seitenlicht auf Odins Hand und Gesicht
	var rim := OmniLight3D.new()
	rim.light_cull_mask = 2
	rim.light_color = Color("ff9c50")
	rim.light_energy = 4.0
	rim.light_volumetric_fog_energy = 0.0
	rim.omni_range = 1.2 * M
	rim.position = Vector3(0.25, 0.55, 0.05)
	world.add_child(rim)
	# Die Welt in der Schale leuchtet Odin von unten an
	var glow := OmniLight3D.new()
	glow_light = glow
	glow.light_cull_mask = 2
	glow.light_color = Color("ffe6b8")
	glow.light_energy = 2.2
	glow.light_volumetric_fog_energy = 0.0
	glow.omni_range = 1.5 * M
	glow.omni_attenuation = 1.2
	glow.position = Vector3(0.0, 0.42, 0.0)
	world.add_child(glow)
	# Kaltes Streulicht an den Höhlenwänden
	var cold := OmniLight3D.new()
	cold.light_cull_mask = 2
	cold.light_color = Color("6f8fc8")
	cold.light_energy = 2.5
	cold.light_volumetric_fog_energy = 0.0
	cold.omni_range = 5.0 * M
	cold.position = Vector3(-0.8, 1.2, -2.6)
	world.add_child(cold)
	# Feuer hinter der Schale, rechts
	fire_light = OmniLight3D.new()
	fire_light.light_cull_mask = 2
	fire_light.light_color = Color("ff7a2e")
	fire_light.light_energy = 5.0
	fire_light.omni_range = 2.2 * M
	fire_light.shadow_enabled = true
	fire_light.position = Vector3(0.25, 0.2, -0.75)
	world.add_child(fire_light)


func _build_embers() -> void:
	var p := GPUParticles3D.new()
	p.amount = 120
	p.lifetime = 4.0
	p.position = Vector3(0.25, 0.15, -0.75)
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
	# Die Schale leuchtet auf, wenn die Maus darüber ist
	hover = lerpf(hover, hover_target, 0.12)
	glow_light.light_energy = 2.2 + hover * 3.0 + sin(t * 1.7) * 0.2
