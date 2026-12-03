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
	var eye := Vector3(0.0, 27.0, 50.0)
	odin_cam = Transform3D(Basis.looking_at(Vector3(0.0, 5.0, -10.0) - eye, Vector3.UP), eye)


func _mat(c: String, _rough := 0.9, _metal := 0.0) -> Material:
	return Flat.mat(Color(c))


func _build_bowl() -> void:
	# Profil (Radius, Höhe), gedreht um die Y-Achse
	var prof := [
		Vector2(0.0, -1.8), Vector2(16.4, -1.8), Vector2(17.6, -0.6), Vector2(BOWL_R, 1.2),
		Vector2(18.25, RIM_Y), Vector2(19.3, RIM_Y + 0.25), Vector2(20.0, RIM_Y), Vector2(20.2, 1.4),
		Vector2(19.4, -0.8), Vector2(17.2, -2.6), Vector2(12.0, -3.6), Vector2(10.0, -5.5),
		Vector2(11.5, -8.0), Vector2(0.0, -8.0),
	]
	var seg := 40
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var shade := 0.94 + 0.06 * sin(i * 1.7)
		var stone := Color("8f9a9f") * shade
		for j in prof.size() - 1:
			var p0: Vector2 = prof[j]
			var p1: Vector2 = prof[j + 1]
			var v := [
				Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x), Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x),
				Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x), Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x),
			]
			var c := stone
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(c)
				st.add_vertex(v[k])
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Flat.vmat()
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
	var gold := Flat.mat(Color("f0c46a"), 0.7)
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
	mi.material_override = _mat("141d30")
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


func _cyl(top: float, bottom: float, h: float, seg := 7) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 2
	return c


func _sph(r: float, seg := 7) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return s


func _build_odin() -> void:
	# Odin bleibt im Dunkeln: eine riesige Silhouette hinter der Schale,
	# ein glimmendes Auge, Hugin auf der Schulter. Man erahnt ihn nur.
	var odin := Node3D.new()
	odin.name = "Odin"
	odin.position = Vector3(0, -14.0, -36.0)
	odin.rotation.y = PI
	odin.scale = Vector3.ONE * 1.55
	add_child(odin)
	var dark := Flat.mat(Color("0c1019"))
	var dark2 := Flat.mat(Color("121826"))
	var black := Flat.mat(Color("07090e"))
	# Mantel, Schultern, Hutkrempe und Krone: nur Umrisse
	_part(odin, _cyl(2.6, 6.2, 12.0, 6), dark, Vector3(0, 11.0, 2.2))
	_part(odin, _sph(3.2, 6), dark, Vector3(0, 16.2, 2.0), Vector3.ZERO, Vector3(1.35, 0.7, 1.0))
	_part(odin, _sph(1.4, 6), dark2, Vector3(0, 18.7, 1.6))
	_part(odin, _cyl(1.3, 0.1, 3.6, 5), dark2, Vector3(0, 16.5, 0.6), Vector3(-0.35, 0, 0))
	_part(odin, _cyl(3.9, 3.9, 0.2, 7), black, Vector3(0, 19.8, 1.6), Vector3(-0.18, 0, 0))
	_part(odin, _cyl(0.4, 1.55, 2.8, 6), black, Vector3(0, 21.2, 1.8), Vector3(-0.22, 0, 0.14))
	# Das eine Auge, unter der Krempe
	var eye := _part(odin, _sph(0.2, 6), Flat.mat(Color("ffd98a"), 1.0), Vector3(0.45, 18.85, 0.3))
	eye.name = "Eye"
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffcf73")
	glow.light_energy = 0.6
	glow.omni_range = 4.0
	glow.position = Vector3(0.45, 18.85, -0.2)
	odin.add_child(glow)
	# Gungnir als dunkle Linie
	var spear := Node3D.new()
	spear.position = Vector3(-5.6, 0, 0.6)
	spear.rotation = Vector3(-0.06, 0, 0.12)
	odin.add_child(spear)
	_part(spear, _cyl(0.14, 0.18, 28.0, 4), black, Vector3(0, 14.0, 0))
	_part(spear, _cyl(0.0, 0.42, 2.6, 4), Flat.mat(Color("3a4458")), Vector3(0, 29.3, 0))
	# Wurfarm: kommt beim Werfen aus dem Dunkel über die Schale
	arm_pivot = Node3D.new()
	arm_pivot.position = Vector3(3.8, 16.2, 1.6)
	odin.add_child(arm_pivot)
	_part(arm_pivot, CapsuleMesh.new(), dark, Vector3(0.3, -2.4, -0.6), Vector3(0.3, 0, -0.15), Vector3(1.2, 2.6, 1.2))
	hand = Node3D.new()
	hand.position = Vector3(0.8, -4.9, -1.9)
	arm_pivot.add_child(hand)
	_part(hand, _sph(0.95, 6), dark2, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.8, 1.25))
	_part(hand, _cyl(0.55, 0.55, 0.18, 8), Flat.mat(Color("e2b65a"), 0.6), Vector3(0.2, 0.15, 0.0), Vector3(0, 0, 1.2))
	arm_pivot.rotation = Vector3(0.1, 0, 0)
	# Hugin auf der Schulter
	var raven := _raven(odin, black)
	raven.position = Vector3(-3.2, 18.4, 2.0)
	raven.rotation.y = 0.5
	raven_head = raven.get_node("Head")


func _raven(parent: Node3D, m: Material) -> Node3D:
	var raven := Node3D.new()
	parent.add_child(raven)
	_part(raven, _sph(0.75, 6), m, Vector3.ZERO, Vector3(0.4, 0, 0), Vector3(0.8, 0.8, 1.35))
	_part(raven, _cyl(0.05, 0.42, 1.4, 4), m, Vector3(0, -0.2, 1.3), Vector3(PI / 2 - 0.4, 0, 0), Vector3(1.0, 1.0, 0.3))
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.75, -0.75)
	raven.add_child(head)
	_part(head, _sph(0.42, 6), m, Vector3.ZERO)
	_part(head, _cyl(0.0, 0.17, 0.7, 4), m, Vector3(0, -0.05, -0.55), Vector3(-PI / 2, 0, 0))
	for side in [-1, 1]:
		var wing := _part(raven, _cyl(0.0, 0.6, 2.2, 3), m, Vector3(side * 0.7, 0.1, 0.2), Vector3(0, 0, side * 1.35), Vector3(1.0, 1.0, 0.25))
		wing.name = "WingL" if side < 0 else "WingR"
	return raven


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
uniform vec4 col : source_color = vec4(0.36, 0.45, 0.6, 1.0);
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
	# Munin kreist im Dunkel über der Schale
	var pivot := Node3D.new()
	pivot.name = "RavenOrbit"
	pivot.position = Vector3(0, 16.0, -6.0)
	add_child(pivot)
	var r := _raven(pivot, Flat.mat(Color("07090e")))
	r.position = Vector3(24.0, 0, 0)
	r.rotation = Vector3(0, PI, -0.35)
	r.scale = Vector3.ONE * 1.3


func animate(t: float) -> void:
	raven_head.rotation.y = sin(t * 0.8) * 0.5 + (0.6 if fmod(t, 7.0) > 6.3 else 0.0)
	var orbit := get_node("RavenOrbit") as Node3D
	orbit.rotation.y = t * 0.12
	orbit.position.y = 16.0 + sin(t * 0.5) * 1.5
	var flap := sin(t * 5.0) * 0.35
	var bird := orbit.get_child(0)
	bird.get_node("WingL").rotation.z = -1.35 + flap
	bird.get_node("WingR").rotation.z = 1.35 - flap
	var eye := get_node("Odin/Eye") as Node3D
	eye.scale = Vector3.ONE * (0.0 if fmod(t, 6.0) > 5.85 else 1.0)


func throw_motion() -> Tween:
	var tw := create_tween()
	tw.tween_property(arm_pivot, "rotation:x", -0.85, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(arm_pivot, "rotation:x", 1.35, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	return tw


func rest_motion() -> void:
	var tw := create_tween()
	tw.tween_property(arm_pivot, "rotation:x", 0.25, 0.8).set_trans(Tween.TRANS_SINE)
