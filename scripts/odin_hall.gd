class_name OdinHall
extends Node3D
## Odin vor der Opferschale (Hlautbolli). In der Schale liegt die Welt.

const BOWL_R := 18.0 # Innenradius am Wasser
const RIM_Y := 2.6

var arm_pivot: Node3D
var hand: Node3D
var raven_head: Node3D
var fog_mat: ShaderMaterial
var odin_cam := Transform3D()


func build() -> void:
	_build_bowl()
	_build_floor()
	_build_odin()
	_build_fog()
	_build_torches()
	var eye := Vector3(13.0, 25.0, 58.0)
	odin_cam = Transform3D(Basis.looking_at(Vector3(-1.0, -1.0, 0.0) - eye, Vector3.UP), eye)


func _mat(c: String, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = rough
	m.metallic = metal
	return m


func _build_bowl() -> void:
	# Profil (Radius, Höhe), gedreht um die Y-Achse
	var prof := [
		Vector2(0.0, -1.8), Vector2(16.4, -1.8), Vector2(17.6, -0.6), Vector2(BOWL_R, 1.2),
		Vector2(18.25, RIM_Y), Vector2(19.3, RIM_Y + 0.25), Vector2(20.0, RIM_Y), Vector2(20.2, 1.4),
		Vector2(19.4, -0.8), Vector2(17.2, -2.6), Vector2(12.0, -3.6), Vector2(10.0, -5.5),
		Vector2(11.5, -8.0), Vector2(0.0, -8.0),
	]
	var seg := 96
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var shade := 0.94 + 0.06 * sin(i * 1.7)
		for j in prof.size() - 1:
			var p0: Vector2 = prof[j]
			var p1: Vector2 = prof[j + 1]
			var v := [
				Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x), Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x),
				Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x), Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x),
			]
			var c := Color(shade, shade, shade)
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(c)
				st.add_vertex(v[k])
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := _mat("6d665c", 0.85)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)
	var body := StaticBody3D.new()
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	pm.bounce = 0.35
	body.physics_material_override = pm
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	add_child(body)
	# Eingelegte Goldrunen auf dem Rand
	var gold := _mat("e2b65a", 0.35, 0.8)
	gold.emission_enabled = true
	gold.emission = Color("b8862f")
	gold.emission_energy_multiplier = 0.6
	var strokes := [[0, -1, 0, 1], [0, -0.4, 0.5, -1], [-0.4, -1, 0.4, 1], [0.4, -1, -0.4, 1], [0, -1, 0, 1], [0, 0, 0.5, 0.6]]
	for i in 48:
		var a := TAU * i / 48.0
		var center := Vector3(cos(a) * 19.25, RIM_Y + 0.27, sin(a) * 19.25)
		var n := 1 + (i * 7) % 3
		for k in n:
			var s: Array = strokes[(i + k) % strokes.size()]
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			var p1 := Vector2(s[0], s[1]) * 0.32
			var p2 := Vector2(s[2], s[3]) * 0.32
			bm.size = Vector3(0.07, 0.03, p1.distance_to(p2))
			b.mesh = bm
			b.material_override = gold
			add_child(b)
			var mid := (p1 + p2) * 0.5
			var tangent := Vector3(-sin(a), 0, cos(a))
			var radial := Vector3(cos(a), 0, sin(a))
			b.position = center + tangent * mid.x + radial * mid.y
			var dir := (tangent * (p2.x - p1.x) + radial * (p2.y - p1.y)).normalized()
			b.basis = Basis.looking_at(dir, Vector3.UP)


func _build_floor() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	mi.mesh = pm
	mi.material_override = _mat("1d2128", 1.0)
	mi.position.y = -8.0
	add_child(mi)


func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _cyl(top: float, bottom: float, h: float, seg := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 2
	return c


func _sph(r: float, seg := 10) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return s


func _build_odin() -> void:
	# Sitzt am Rand der Schale, Blick zur Mitte. Aus Primitiven, als Platzhalter.
	var odin := Node3D.new()
	odin.name = "Odin"
	odin.position = Vector3(0, -8.0, 30.5)
	add_child(odin)
	var cloak := _mat("2c3240", 0.95)
	var cloak_in := _mat("4a2a2a", 0.95)
	var skin := _mat("c9a284")
	var beard := _mat("b8b3aa")
	var hat_m := _mat("262a33", 0.95)
	var wood := _mat("5b3b24")
	var steel := _mat("aab3bb", 0.35, 0.7)
	# Sitzstein
	_part(odin, _cyl(4.2, 4.8, 6.5, 8), _mat("4b4740"), Vector3(0, 3.25, 3.0))
	# Mantel als breiter Kegel, Schultern, Kapuzenkragen
	_part(odin, _cyl(2.6, 5.6, 10.0, 12), cloak, Vector3(0, 11.0, 2.2))
	_part(odin, _sph(3.0, 12), cloak, Vector3(0, 15.6, 2.2), Vector3.ZERO, Vector3(1.25, 0.75, 1.0))
	_part(odin, _cyl(1.6, 2.4, 1.4, 12), cloak_in, Vector3(0, 17.2, 2.0))
	# Kopf, Bart, Hut mit breiter Krempe
	_part(odin, _sph(1.35, 12), skin, Vector3(0, 18.6, 1.7))
	_part(odin, _cyl(1.25, 0.15, 3.2, 10), beard, Vector3(0, 16.6, 0.7), Vector3(-0.35, 0, 0))
	_part(odin, _cyl(3.6, 3.6, 0.22, 20), hat_m, Vector3(0, 19.7, 1.7), Vector3(-0.12, 0, 0))
	_part(odin, _cyl(0.45, 1.5, 2.6, 12), hat_m, Vector3(0, 21.0, 1.85), Vector3(-0.2, 0, 0.12))
	# Linker Arm ruht, hält Gungnir
	_part(odin, CapsuleMesh.new(), cloak, Vector3(-3.6, 13.2, 1.0), Vector3(0.6, 0, 0.35), Vector3(1.2, 2.4, 1.2))
	var spear := Node3D.new()
	spear.position = Vector3(-5.0, 0, 0.2)
	spear.rotation = Vector3(-0.08, 0, 0.1)
	odin.add_child(spear)
	_part(spear, _cyl(0.16, 0.2, 26.0, 6), wood, Vector3(0, 13.0, 0))
	_part(spear, _cyl(0.0, 0.42, 2.4, 4), steel, Vector3(0, 27.2, 0))
	# Rechter Arm mit Gelenk an der Schulter, wirft die Würfel
	arm_pivot = Node3D.new()
	arm_pivot.position = Vector3(3.5, 15.6, 1.8)
	odin.add_child(arm_pivot)
	_part(arm_pivot, CapsuleMesh.new(), cloak, Vector3(0.4, -2.3, -0.6), Vector3(0.3, 0, -0.15), Vector3(1.15, 2.5, 1.15))
	hand = Node3D.new()
	hand.position = Vector3(0.9, -4.7, -1.8)
	arm_pivot.add_child(hand)
	_part(hand, _sph(0.9, 8), skin, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.8, 1.2))
	arm_pivot.rotation = Vector3(0.25, 0, 0)
	# Hugin auf der linken Schulter
	var raven := Node3D.new()
	raven.position = Vector3(-3.0, 17.9, 2.3)
	raven.rotation.y = 0.5
	odin.add_child(raven)
	var black := _mat("16171b", 0.6)
	_part(raven, _sph(0.75, 10), black, Vector3.ZERO, Vector3(0.4, 0, 0), Vector3(0.8, 0.8, 1.35))
	_part(raven, _cyl(0.05, 0.42, 1.4, 4), black, Vector3(0, -0.2, 1.3), Vector3(PI / 2 - 0.4, 0, 0), Vector3(1.0, 1.0, 0.3))
	raven_head = Node3D.new()
	raven_head.position = Vector3(0, 0.75, -0.75)
	raven.add_child(raven_head)
	_part(raven_head, _sph(0.42, 10), black, Vector3.ZERO)
	_part(raven_head, _cyl(0.0, 0.17, 0.7, 4), _mat("2b2b2b", 0.4), Vector3(0, -0.05, -0.55), Vector3(-PI / 2, 0, 0))


func _build_fog() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix;
uniform sampler2D n : repeat_enable, filter_linear;
uniform vec4 col : source_color = vec4(0.62, 0.66, 0.72, 1.0);
uniform float strength = 0.75;
uniform float inner = 21.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(n, wp.xz * 0.012 + vec2(TIME * 0.006, TIME * 0.004)).r;
	a *= texture(n, wp.xz * 0.025 - vec2(TIME * 0.009, 0.0)).r * 1.6;
	float r = length(wp.xz);
	a *= smoothstep(inner, inner + 6.0, r) * (1.0 - smoothstep(70.0, 110.0, r));
	ALBEDO = col.rgb;
	ALPHA = clamp(a * strength, 0.0, 0.92);
}
"""
	fog_mat = ShaderMaterial.new()
	fog_mat.shader = sh
	fog_mat.set_shader_parameter("n", tex)
	# Mehrere Nebelschichten in verschiedenen Höhen
	for y in [-6.5, -3.5, -0.5, 2.2]:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(240, 240)
		mi.mesh = pm
		mi.material_override = fog_mat
		mi.position = Vector3(y * 3.0, y, y * -2.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _build_torches() -> void:
	for side in [-1, 1]:
		var p := Vector3(side * 15.0, -8.0, 27.0)
		var post := MeshInstance3D.new()
		post.mesh = _cyl(0.5, 0.7, 11.0, 6)
		post.material_override = _mat("3b2a1c")
		post.position = p + Vector3(0, 5.5, 0)
		add_child(post)
		var bowl := MeshInstance3D.new()
		bowl.mesh = _cyl(1.4, 0.7, 1.0, 8)
		bowl.material_override = _mat("3a3a3a", 0.5, 0.6)
		bowl.position = p + Vector3(0, 11.3, 0)
		add_child(bowl)
		var flame := MeshInstance3D.new()
		flame.name = "Flame"
		flame.mesh = _cyl(0.0, 1.0, 2.4, 6)
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color("ffb347")
		flame.material_override = fm
		flame.position = p + Vector3(0, 13.0, 0)
		add_child(flame)
		var l := OmniLight3D.new()
		l.name = "TorchLight"
		l.light_color = Color("ff9a3c")
		l.light_energy = 2.2
		l.omni_range = 30.0
		l.position = p + Vector3(0, 13.5, 0)
		add_child(l)


func animate(t: float) -> void:
	raven_head.rotation.y = sin(t * 0.8) * 0.5 + (0.6 if fmod(t, 7.0) > 6.3 else 0.0)
	for c in get_children():
		if c.name.begins_with("Flame"):
			c.scale = Vector3.ONE * (1.0 + sin(t * 13.0 + c.position.x) * 0.08)
		elif c.name.begins_with("TorchLight"):
			(c as OmniLight3D).light_energy = 2.2 + sin(t * 11.0 + c.position.x) * 0.25


func throw_motion() -> Tween:
	var tw := create_tween()
	tw.tween_property(arm_pivot, "rotation:x", -0.85, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(arm_pivot, "rotation:x", 1.35, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	return tw


func rest_motion() -> void:
	var tw := create_tween()
	tw.tween_property(arm_pivot, "rotation:x", 0.25, 0.8).set_trans(Tween.TRANS_SINE)
