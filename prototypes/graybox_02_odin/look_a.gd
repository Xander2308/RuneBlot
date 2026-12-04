class_name LookA
extends RefCounted
## Look A "Dunkle Miniatur": diorama shapes, Diablo-4-like lighting – dirt, fog, light shafts,
## particles, muted earthy palette (colour only in fire, blood and Odin's magic).
## Desktop (Forward+): volumetric fog + god rays. Web (Compatibility): depth fog fallback.

const PACK := "res://assets/models/pack/"
const BATTLE := "res://assets/models/battle/"
const C_MUD_A := Color(0.19, 0.16, 0.12)
const C_MUD_B := Color(0.28, 0.25, 0.17)

static func is_web() -> bool:
	return OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility"

static func make_environment(web: bool) -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.045, 0.05, 0.055)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.32, 0.35, 0.4)
	e.ambient_light_energy = 0.38
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.05
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 1.0
	e.adjustment_enabled = true
	e.adjustment_saturation = 0.72
	e.adjustment_contrast = 1.12
	e.adjustment_brightness = 0.97
	if web:
		e.fog_enabled = true
		e.fog_light_color = Color(0.42, 0.45, 0.48)
		e.fog_density = 0.018
		e.fog_height = 0.6
		e.fog_height_density = 0.25
	else:
		e.ssao_enabled = true
		e.ssao_intensity = 1.6
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = 0.022
		e.volumetric_fog_albedo = Color(0.55, 0.6, 0.66)
		e.volumetric_fog_anisotropy = 0.6
		e.volumetric_fog_length = 70.0
		e.volumetric_fog_ambient_inject = 0.35
		e.fog_enabled = true
		e.fog_light_color = Color(0.25, 0.27, 0.3)
		e.fog_density = 0.004
	return e

## Builds sky light, ground, set dressing and ambient particles under `root`.
static func dress(root: Node3D, arena: Vector2) -> void:
	var web := is_web()
	var we := WorldEnvironment.new()
	we.environment = make_environment(web)
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.84, 0.62)
	sun.light_energy = 2.3
	sun.light_volumetric_fog_energy = 3.0
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-32, -62, 0)
	root.add_child(sun)
	var fill := DirectionalLight3D.new()  # cold rim from the other side keeps silhouettes readable
	fill.light_color = Color(0.45, 0.55, 0.75)
	fill.light_energy = 0.6
	fill.rotation_degrees = Vector3(-40, 120, 0)
	root.add_child(fill)
	_ground(root, arena)
	if not web:
		root.add_child(ground_mist(arena))
	_dress_edges(root, arena)
	_fires(root, arena)
	root.add_child(ambient_particles(arena))

## Low mist lying in the hollows: a FogVolume hugging the ground.
static func ground_mist(arena: Vector2) -> FogVolume:
	var fv := FogVolume.new()
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fv.size = Vector3(arena.x + 20, 1.6, arena.y + 16)
	fv.position.y = 0.3
	var fm := FogMaterial.new()
	fm.density = 0.22
	fm.albedo = Color(0.6, 0.65, 0.7)
	fm.height_falloff = 1.2
	fm.edge_fade = 0.4
	fv.material = fm
	return fv

static func _noise_tex(freq: float, seed: int, as_normal := false) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.noise = n
	t.as_normal_map = as_normal
	if as_normal:
		t.bump_strength = 6.0
	return t

static func _ground(root: Node3D, arena: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = arena + Vector2(30, 24)
	var m := StandardMaterial3D.new()
	var grad := Gradient.new()
	grad.set_color(0, C_MUD_A)
	grad.set_color(1, C_MUD_B)
	var albedo := _noise_tex(0.012, 3)
	albedo.color_ramp = grad
	m.albedo_texture = albedo
	m.normal_enabled = true
	m.normal_texture = _noise_tex(0.05, 9, true)
	m.normal_scale = 0.8
	m.roughness_texture = _noise_tex(0.03, 5)
	m.roughness = 1.0
	m.uv1_scale = Vector3(6, 6, 6)
	pm.material = m
	mi.mesh = pm
	root.add_child(mi)
	# a few wet puddles: dark and glossy
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 6:
		var p := MeshInstance3D.new()
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cm := CylinderMesh.new()
		var r := rng.randf_range(0.5, 1.2)
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.01
		cm.radial_segments = 12
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.13, 0.12, 0.1, 0.85)
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.roughness = 0.08
		pmat.metallic_specular = 0.9
		cm.material = pmat
		p.mesh = cm
		p.position = Vector3(rng.randf_range(-arena.x / 2 + 2, arena.x / 2 - 2), 0.005, rng.randf_range(-arena.y / 2 + 2, arena.y / 2 - 2))
		p.scale = Vector3(1, 1, rng.randf_range(0.5, 1.0))
		p.rotation.y = rng.randf() * TAU
		root.add_child(p)

static func _place(root: Node3D, path: String, pos: Vector3, rot: float, scale: float) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = rot
	n.scale = Vector3.ONE * scale
	root.add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = prop_material()
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n

static var _prop_mat: StandardMaterial3D

## The pack models are vertex-coloured; muted and a little grimy for Look A.
static func prop_material() -> StandardMaterial3D:
	if _prop_mat == null:
		_prop_mat = StandardMaterial3D.new()
		_prop_mat.vertex_color_use_as_albedo = true
		_prop_mat.vertex_color_is_srgb = true
		_prop_mat.albedo_color = Color(0.72, 0.7, 0.66)
		_prop_mat.roughness = 0.92
		_prop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _prop_mat

static func _dress_edges(root: Node3D, arena: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var hx := arena.x / 2.0
	var hz := arena.y / 2.0
	# tall pines along the back and sides: they cut the low sun into shafts through the fog
	for i in 26:
		var t := float(i) / 26.0
		var pos: Vector3
		if i < 14:
			pos = Vector3(lerpf(-hx - 3, hx + 3, t * 26.0 / 14.0), 0, -hz - rng.randf_range(1.0, 5.0))
		elif i < 20:
			pos = Vector3(-hx - rng.randf_range(1.5, 5.0), 0, lerpf(-hz, hz, (i - 14) / 6.0))
		else:
			pos = Vector3(hx + rng.randf_range(1.5, 5.0), 0, lerpf(-hz, hz, (i - 20) / 6.0))
		_place(root, BATTLE + ("pine_tall.glb" if rng.randf() < 0.7 else "pine_small.glb"), pos, rng.randf() * TAU, rng.randf_range(2.2, 3.4))
	# rocks, bushes, ferns, tall grass at the edges and a few inside
	var props := ["rocks_a.glb", "rocks_b.glb", "rocks_c.glb", "bush_a.glb", "bush_b.glb", "fern_a.glb", "fern_b.glb", "grass_tall.glb", "grass_tall.glb", "grass_tall.glb"]
	for i in 70:
		var edge := rng.randf() < 0.8
		var pos: Vector3
		if edge:
			var side := rng.randi() % 4
			match side:
				0: pos = Vector3(rng.randf_range(-hx, hx), 0, -hz + rng.randf_range(-1.0, 1.5))
				1: pos = Vector3(rng.randf_range(-hx, hx), 0, hz + rng.randf_range(-1.5, 2.5))
				2: pos = Vector3(-hx + rng.randf_range(-1.0, 1.5), 0, rng.randf_range(-hz, hz))
				_: pos = Vector3(hx + rng.randf_range(-1.5, 1.0), 0, rng.randf_range(-hz, hz))
		else:
			pos = Vector3(rng.randf_range(-hx + 2, hx - 2), 0, rng.randf_range(-hz + 1.5, -hz + 4) if rng.randf() < 0.5 else rng.randf_range(hz - 4, hz - 1.5))
		_place(root, PACK + props[rng.randi() % props.size()], pos, rng.randf() * TAU, rng.randf_range(1.0, 1.8))
	# a broken fence and a cairn give the place a history
	_place(root, PACK + "fence_broken.glb", Vector3(-hx + 3, 0, hz - 1.5), 0.3, 1.4)
	_place(root, PACK + "cairn.glb", Vector3(hx - 3, 0, -hz + 2), 0.0, 1.5)
	_place(root, PACK + "grave.glb", Vector3(-2, 0, -hz + 1.5), 0.2, 1.3)

static func _fires(root: Node3D, arena: Vector2) -> void:
	for spot in [Vector3(-arena.x / 2 + 2.5, 0, -arena.y / 2 + 2.5), Vector3(arena.x / 2 - 3, 0, arena.y / 2 - 2.5), Vector3(1.5, 0, arena.y / 2 - 1.2)]:
		var fire := Node3D.new()
		fire.position = spot
		root.add_child(fire)
		_place(fire, PACK + "brazier.glb", Vector3.ZERO, 0.0, 1.3)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.2)
		l.light_energy = 3.0
		l.omni_range = 7.0
		l.light_volumetric_fog_energy = 2.0
		l.position.y = 1.4
		l.shadow_enabled = false
		fire.add_child(l)
		fire.add_child(fire_particles())
		var flicker := FireFlicker.new()
		flicker.light = l
		fire.add_child(flicker)

static func _soft_quad(color: Color, size: float, additive: bool) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	var g := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	g.gradient = gr
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = g
	q.material = m
	return q

## Floating dust and a few embers over the whole battlefield.
static func ambient_particles(arena: Vector2) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 260
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.visibility_aabb = AABB(Vector3(-arena.x, -1, -arena.y), Vector3(arena.x * 2, 8, arena.y * 2))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(arena.x / 2, 2.5, arena.y / 2)
	pm.gravity = Vector3(0, 0.02, 0)
	pm.direction = Vector3(1, 0.2, 0.3)
	pm.spread = 60
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.25
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.scale_min = 0.4
	pm.scale_max = 1.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.2, Color(1, 1, 1, 1))
	ramp.add_point(0.8, Color(1, 1, 1, 1))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	p.process_material = pm
	p.draw_pass_1 = _soft_quad(Color(0.9, 0.85, 0.75, 0.35), 0.07, true)
	p.position.y = 2.5
	return p

static func fire_particles() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 40
	p.lifetime = 1.6
	p.position.y = 1.2
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.2
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 20
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, 0.4, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.2
	pm.scale_min = 0.3
	pm.scale_max = 1.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.4, 1))
	ramp.add_point(0.4, Color(1.0, 0.4, 0.1, 0.8))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.3, 0.1, 0.05, 0))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	p.process_material = pm
	p.draw_pass_1 = _soft_quad(Color(1.6, 1.0, 0.5, 1), 0.12, true)
	return p

## Red burst on a hit.
static func blood_burst(at: Vector3, parent: Node) -> void:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 18
	p.lifetime = 0.7
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 3.5
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	p.process_material = pm
	p.draw_pass_1 = _soft_quad(Color(0.55, 0.03, 0.02, 0.95), 0.09, false)
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)

static var _blood_tex: Texture2D

## Dark blood pool that stays on the ground.
static func blood_decal(at: Vector3, parent: Node, size: float) -> Decal:
	if _blood_tex == null:
		var g := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.set_color(0, Color(0.32, 0.02, 0.02, 0.95))
		gr.add_point(0.55, Color(0.25, 0.01, 0.01, 0.85))
		gr.set_color(gr.get_point_count() - 1, Color(0.2, 0.0, 0.0, 0.0))
		g.gradient = gr
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.width = 128
		g.height = 128
		_blood_tex = g
	var d := Decal.new()
	d.texture_albedo = _blood_tex
	d.size = Vector3(size, 0.6, size * randf_range(0.6, 1.0))
	parent.add_child(d)
	d.global_position = at + Vector3(0, 0.1, 0)
	d.rotation.y = randf() * TAU
	return d
