extends Node3D
## Odin's cave (hub) – mood diorama only, no functions yet. A cut-away rock dome like a doll's
## house: Yggdrasil's root breaks through the ceiling, Mimir's well glows cold blue, the fire
## burns warm, Odin's high seat waits. Stations carry names for the later click-to-fly camera.
## Spec: design/odin-kraefte-beutel-skilltree.md §5.

const ROCK := "res://assets/textures/ground/rock_"
const R := 9.0          # dome radius
const STATIONS := {
	"Yggdrasil": Vector3(-4.6, 0, -3.2),
	"Mimirs Brunnen": Vector3(4.0, 0, -1.2),
	"Hlidskjalf": Vector3(0.0, 0, -5.6),
	"Wurftisch": Vector3(-1.6, 0, 1.4),
	"Raben": Vector3(5.4, 0, -4.6),
}

var _stations := {}
var _cam: Camera3D
var _t := 0.0

func station(n: String) -> Node3D:
	return _stations.get(n)

func _ready() -> void:
	_mood()
	_floor()
	_dome()
	for n in STATIONS:
		var s := Node3D.new()
		s.name = n
		s.position = STATIONS[n]
		add_child(s)
		_stations[n] = s
	_yggdrasil(_stations["Yggdrasil"])
	_well(_stations["Mimirs Brunnen"])
	_throne(_stations["Hlidskjalf"])
	_table(_stations["Wurftisch"])
	_ravens(_stations["Raben"])
	_fire(Vector3(0.6, 0, -1.4))
	_clutter()
	for n in _stations:
		_name_tag(_stations[n], n)
	_cam = Camera3D.new()
	_cam.fov = 40
	add_child(_cam)
	_cam.current = true
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 24.0
	attrs.dof_blur_far_transition = 8.0
	attrs.dof_blur_amount = 0.08
	_cam.attributes = attrs
	_place_cam(0.0)
	add_child(PostFx.new())

func _process(delta: float) -> void:
	_t += delta
	_place_cam(_t)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("back"):
		get_tree().change_scene_to_file("res://prototypes/launcher/launcher.tscn")

## Slow breathing drift so the diorama feels alive.
func _place_cam(t: float) -> void:
	var a := sin(t * 0.12) * 0.12
	_cam.position = Vector3(sin(a) * 12.0, 6.6 + sin(t * 0.2) * 0.12, cos(a) * 12.0 - 0.5)
	_cam.look_at(Vector3(0, 1.6, -2.6))

func _mood() -> void:
	var web := LookA.is_web()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.015, 0.012, 0.012)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.25, 0.28, 0.38)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.6
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_hdr_threshold = 1.0
	e.ssao_enabled = not web
	e.ssao_intensity = 2.5
	if not web:
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = 0.025
		e.volumetric_fog_albedo = Color(0.6, 0.6, 0.65)
	else:
		e.fog_enabled = true
		e.fog_density = 0.015
		e.fog_light_color = Color(0.08, 0.07, 0.07)
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	# cold shaft of moonlight through a crack in the ceiling, onto the high seat
	var moon := SpotLight3D.new()
	moon.light_color = Color(0.6, 0.72, 1.0)
	moon.light_energy = 16.0
	moon.light_volumetric_fog_energy = 4.0
	moon.spot_range = 16.0
	moon.spot_angle = 16.0
	moon.shadow_enabled = true
	moon.position = Vector3(-0.8, 9.5, -4.0)
	add_child(moon)
	moon.look_at(Vector3(0, 0, -5.4))

func _rock_mat(scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(ROCK + "albedo.jpg")
	m.normal_enabled = true
	m.normal_texture = load(ROCK + "normal.jpg")
	m.normal_scale = 1.4
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.albedo_color = Color(0.55, 0.52, 0.52)
	m.roughness = 0.95
	return m

func _floor() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(R * 2.2, R * 2.2)
	mi.mesh = pm
	var m := LookA.ground_material(Vector2(R * 2.2, R * 2.2))
	m.set_shader_parameter("brightness", 0.6)
	mi.material_override = m
	add_child(mi)

## Back half of a rough dome (the front is cut away for the diorama view).
func _dome() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := FastNoiseLite.new()
	n.seed = 9
	n.frequency = 0.35
	n.fractal_octaves = 3
	var seg_a := 40
	var seg_e := 16
	var pts := []
	for j in seg_e + 1:
		var row := []
		var el := PI / 2.0 * j / seg_e
		for i in seg_a + 1:
			var az := PI * 0.05 + PI * 0.9 * i / seg_a    # back half: left → back → right
			var dir := Vector3(-cos(az) * cos(el), sin(el), -sin(az) * cos(el))
			var rr := R * (1.0 + n.get_noise_3dv(dir * 3.0) * 0.18) * (0.85 if j < 2 else 1.0)
			row.append(Vector3(dir.x * rr, dir.y * R * 0.82 * (1.0 + n.get_noise_3dv(dir * 5.0) * 0.1), dir.z * rr))
		pts.append(row)
	for j in seg_e:
		for i in seg_a:
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i + 1]
			var c: Vector3 = pts[j + 1][i]
			var d: Vector3 = pts[j + 1][i + 1]
			for v in [a, c, b, b, c, d]:   # wound to face inward
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _rock_mat(0.35)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)

## A tapered, twisting tube along a curve (roots).
func _tube(points: PackedVector3Array, r0: float, r1: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 10
	var rings := []
	for k in points.size():
		var p := points[k]
		var fwd := (points[mini(k + 1, points.size() - 1)] - points[maxi(k - 1, 0)]).normalized()
		var side := fwd.cross(Vector3.FORWARD if absf(fwd.z) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(fwd).normalized()
		var r := lerpf(r0, r1, float(k) / (points.size() - 1)) * (1.0 + sin(k * 1.7) * 0.08)
		var ring := []
		for s in sides + 1:
			var a := TAU * s / sides + k * 0.25
			ring.append(p + (side * cos(a) + up * sin(a)) * r)
		rings.append(ring)
	for k in rings.size() - 1:
		for s in sides:
			var a: Vector3 = rings[k][s]
			var b: Vector3 = rings[k][s + 1]
			var c: Vector3 = rings[k + 1][s]
			var d: Vector3 = rings[k + 1][s + 1]
			for v in [a, b, c, b, d, c]:
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

func _curve(a: Vector3, b: Vector3, c: Vector3, d: Vector3, steps: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in steps + 1:
		var t := float(i) / steps
		out.append(a.bezier_interpolate(b, c, d, t))
	return out

func _bark() -> StandardMaterial3D:
	var m := _rock_mat(0.8)
	m.albedo_color = Color(0.5, 0.36, 0.25)
	return m

func _yggdrasil(at: Node3D) -> void:
	var bark := _bark()
	# the main root bursts from the ceiling and digs into the floor, smaller roots split off
	at.add_child(_tube(_curve(Vector3(1.5, 8.5, -2.5), Vector3(0.5, 5.0, -1.0), Vector3(-1.0, 2.5, 1.0), Vector3(0.2, -0.3, 0.6), 22), 1.25, 0.55, bark))
	at.add_child(_tube(_curve(Vector3(0.0, 3.0, 0.4), Vector3(1.5, 1.2, 1.0), Vector3(2.4, 0.4, 1.2), Vector3(3.2, -0.2, 1.6), 14), 0.45, 0.12, bark))
	at.add_child(_tube(_curve(Vector3(-0.6, 2.2, 0.8), Vector3(-1.6, 0.8, 1.4), Vector3(-2.2, 0.2, 2.2), Vector3(-2.6, -0.2, 2.8), 12), 0.38, 0.1, bark))
	at.add_child(_tube(_curve(Vector3(-0.4, 6.0, -1.0), Vector3(-2.2, 6.5, -0.2), Vector3(-3.0, 5.0, 0.4), Vector3(-3.6, 4.2, 0.2), 12), 0.4, 0.12, bark))
	# glowing runes carved into the root
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.5, 0.85, 1.0)
	rm.emission_enabled = true
	rm.emission = Color(0.45, 0.8, 1.0)
	rm.emission_energy_multiplier = 3.0
	var glyphs := ["ᚠ", "ᚢ", "ᚦ", "ᚨ", "ᚱ", "ᚲ", "ᛟ"]
	for i in glyphs.size():
		var l := Label3D.new()
		l.text = glyphs[i]
		l.font_size = 96
		l.pixel_size = 0.004
		l.modulate = Color(0.55, 0.88, 1.0) * 2.2
		l.outline_size = 0
		var t := 0.2 + i * 0.1
		l.position = Vector3(1.5, 8.5, -2.5).bezier_interpolate(Vector3(0.5, 5.0, -1.0), Vector3(-1.0, 2.5, 1.0), Vector3(0.2, -0.3, 0.6), t) + Vector3(0, 0, 1.15 - t * 0.5)
		at.add_child(l)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.45, 0.75, 1.0)
	glow.light_energy = 1.6
	glow.omni_range = 5.0
	glow.position = Vector3(0, 3.0, 1.4)
	at.add_child(glow)

## Mimir's well: a glowing spring in a ring of stones (in the myth it lies under Yggdrasil's root).
func _well(at: Node3D) -> void:
	for k in 11:
		var a := TAU * k / 11.0
		_put(at, "res://assets/models/pack/" + ("rocks_a.glb" if k % 2 else "rocks_c.glb"), Vector3(cos(a), 0, sin(a)) * 1.25, a, 0.8)
	var water := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.1
	cm.bottom_radius = 1.1
	cm.height = 0.04
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.03, 0.12, 0.2)
	wm.emission_enabled = true
	wm.emission = Color(0.25, 0.7, 1.0)
	wm.emission_energy_multiplier = 0.7
	wm.roughness = 0.02
	wm.metallic_specular = 1.0
	cm.material = wm
	water.mesh = cm
	water.position.y = 0.06
	at.add_child(water)
	var l := OmniLight3D.new()
	l.light_color = Color(0.35, 0.7, 1.0)
	l.light_energy = 5.0
	l.omni_range = 8.0
	l.light_volumetric_fog_energy = 3.0
	l.position.y = 0.9
	at.add_child(l)
	at.add_child(_motes(Color(0.5, 0.85, 1.0), Vector3(0, 0.3, 0)))

func _throne(at: Node3D) -> void:
	var path := "res://assets/models/hoehle/throne.glb"
	if ResourceLoader.exists(path):
		_put(at, path, Vector3(0, 1.3, -0.2), 0.0, 2.6, true)   # model is centred: lift by half its height
	else:   # stand-in until the model is there
		_put(at, "res://assets/models/pack/rack_hide.glb", Vector3.ZERO, 0.0, 1.6)
	# a step of stone under the high seat
	var step := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.9
	cm.bottom_radius = 2.1
	cm.height = 0.3
	cm.material = _rock_mat(0.6)
	step.mesh = cm
	step.position.y = 0.15
	at.add_child(step)
	if at.get_child_count() > 0:
		for c in at.get_children():
			if c != step and c is Node3D:
				(c as Node3D).position.y += 0.3
	# two fire bowls flank the high seat
	for x in [-2.2, 2.2]:
		var b := Node3D.new()
		b.position = Vector3(x, 0, 0.6)
		at.add_child(b)
		_put(b, "res://assets/models/pack/brazier.glb", Vector3.ZERO, 0.0, 1.5)
		var fp := LookA.fire_particles()
		fp.position.y = 1.35
		fp.amount = 50
		b.add_child(fp)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.6, 0.28)
		l.light_energy = 4.0
		l.omni_range = 6.0
		l.shadow_enabled = not LookA.is_web()
		l.position.y = 1.7
		b.add_child(l)
		var fl := FireFlicker.new()
		fl.light = l
		b.add_child(fl)

func _table(at: Node3D) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.19, 0.11)
	wood.albedo_texture = UiArt.wood()
	wood.roughness = 0.8
	var top := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 0.16, 1.3)
	bm.material = wood
	top.mesh = bm
	top.position.y = 0.85
	at.add_child(top)
	for x in [-0.9, 0.9]:
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.25, 0.8, 1.0)
		lm.material = wood
		leg.mesh = lm
		leg.position = Vector3(x, 0.4, 0)
		at.add_child(leg)
	_put(at, "res://assets/models/odin/bowl.glb", Vector3(0.2, 0.93 + 0.15 * 0.75, 0), 0.0, 0.75, true)
	_put(at, "res://assets/models/odin/coin.glb", Vector3(-0.6, 0.95, 0.3), 0.0, 0.12, true).rotation.x = -PI / 2
	_put(at, "res://assets/models/odin/bone_long.glb", Vector3(-0.7, 0.96, -0.2), 0.6, 0.35, true)
	var candle := OmniLight3D.new()
	candle.light_color = Color(1.0, 0.7, 0.4)
	candle.light_energy = 1.5
	candle.omni_range = 3.0
	candle.position = Vector3(-0.8, 1.5, 0.2)
	at.add_child(candle)
	_put(at, "res://assets/models/pack/lantern.glb", Vector3(-0.85, 0.93, 0.2), 0.0, 0.9)

func _ravens(at: Node3D) -> void:
	# a perch: two logs crossed, the ravens on top
	_put(at, "res://assets/models/pack/rack_b.glb", Vector3.ZERO, -0.5, 1.4)
	var path := "res://assets/models/hoehle/raven.glb"
	if ResourceLoader.exists(path):
		_put(at, path, Vector3(-0.4, 1.75 + 0.27, 0), 0.6, 0.55, true)
		_put(at, path, Vector3(0.45, 1.75 + 0.25, 0.05), -0.9, 0.5, true)

func _fire(pos: Vector3) -> void:
	var f := Node3D.new()
	f.position = pos
	add_child(f)
	_put(f, "res://assets/models/battle/bonfire_big.glb", Vector3(0, 0.345 * 2.0 - 0.05, 0), 0.4, 2.0, true)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.22)
	l.light_energy = 9.0
	l.omni_range = 13.0
	l.omni_attenuation = 1.3
	l.light_volumetric_fog_energy = 2.0
	l.shadow_enabled = true
	l.position.y = 1.0
	f.add_child(l)
	f.add_child(LookA.fire_particles())
	f.add_child(LookA.smoke_column())
	var fl := FireFlicker.new()
	fl.light = l
	f.add_child(fl)

func _clutter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var items := [["barrels.glb", 1.1, "battle"], ["crates.glb", 1.0, "battle"], ["pot.glb", 1.2, "pack"], ["jug.glb", 1.2, "pack"], ["logs_a.glb", 1.2, "pack"], ["rocks_b.glb", 1.4, "pack"], ["rocks_c.glb", 1.6, "pack"], ["rack_hide.glb", 1.4, "pack"]]
	var spots := [Vector3(-6.6, 0, 0.8), Vector3(-6.0, 0, 2.6), Vector3(6.6, 0, 1.4), Vector3(2.4, 0, -6.6), Vector3(-2.6, 0, -6.8), Vector3(7.2, 0, -2.6), Vector3(-7.3, 0, -1.6), Vector3(3.2, 0, 2.8), Vector3(-3.6, 0, 3.6), Vector3(6.2, 0, 3.4)]
	for i in spots.size():
		var it: Array = items[i % items.size()]
		_put(self, "res://assets/models/%s/%s" % [it[2], it[0]], spots[i], rng.randf() * TAU, it[1])

func _motes(col: Color, at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 40
	p.lifetime = 4.0
	p.position = at
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.6
	pm.direction = Vector3.UP
	pm.spread = 25
	pm.initial_velocity_min = 0.15
	pm.initial_velocity_max = 0.4
	pm.gravity = Vector3(0, 0.05, 0)
	pm.scale_min = 0.3
	pm.scale_max = 0.8
	var g := Gradient.new()
	g.set_color(0, Color(col, 0.0))
	g.add_point(0.3, Color(col, 1.0))
	g.set_color(g.get_point_count() - 1, Color(col, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	p.draw_pass_1 = LookA._soft_quad(Color(col * 2.0, 1.0), 0.06, true)
	return p

func _name_tag(at: Node3D, text: String) -> void:
	var l := Label3D.new()
	l.text = text.to_upper()
	l.font = UiArt.title_font()
	l.font_size = 64
	l.pixel_size = 0.0034
	l.modulate = Color(UiArt.BONE, 0.55)
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.7)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(0, 2.6 if text != "Yggdrasil" else 4.2, 0.6)
	at.add_child(l)

func _put(parent: Node3D, path: String, pos: Vector3, rot: float, scale: float, keep_material := false) -> Node3D:
	if not ResourceLoader.exists(path):
		return Node3D.new()
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = rot
	n.scale = Vector3.ONE * scale
	parent.add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not keep_material:
			(mi as MeshInstance3D).material_override = LookA.prop_material_hq()
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n
