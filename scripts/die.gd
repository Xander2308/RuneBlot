class_name Die
extends RigidBody3D
## Ein Würfel oder Knochen mit echter Physik.
## Liest nach dem Liegenbleiben die oben liegende Seite aus.

signal settled(die: Die)
signal impact(die: Die, strength: float)

const KINDS := {
	"d6": {"name": "W6", "mass": 1.0, "color": Color("f1e8d4"), "rough": 0.55},
	"d8": {"name": "W8", "mass": 0.8, "color": Color("b5413a"), "rough": 0.3},
	"d4": {"name": "W4", "mass": 0.6, "color": Color("3f8f86"), "rough": 0.45},
	"bone": {"name": "Knochen", "mass": 0.5, "color": Color("e6dcc4"), "rough": 0.85},
	"lode": {"name": "Sogstein", "mass": 1.6, "color": Color("40365c"), "rough": 0.25},
}

var kind := "d6"
var display_name := "W6"
var face_normals: Array[Vector3] = []
var face_values: Array[int] = []
var read_down := false # W4 wird an der Spitze gelesen (Ecke nach oben)
var value := 0
var is_settled := false
var in_water := false
var calm_time := 0.0
var age := 0.0
var nudges := 0
var _last_sound := 0.0
var body_mat: StandardMaterial3D

static var _ink_mat: Material
const SIZE := 0.6 # Würfelgröße im Verhältnis zur ursprünglichen Bauform


static func create(k: String) -> Die:
	var d := Die.new()
	d.setup(k)
	return d


func setup(k: String) -> void:
	kind = k
	var info: Dictionary = KINDS[k]
	display_name = info.name
	mass = info.mass
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = true
	linear_damp = 0.05
	angular_damp = 0.35
	var pm := PhysicsMaterial.new()
	pm.friction = 0.55
	pm.bounce = 0.32
	physics_material_override = pm

	var mat := StandardMaterial3D.new()
	mat.albedo_color = info.color
	body_mat = mat
	mat.roughness = info.rough
	if _ink_mat == null:
		var ink := StandardMaterial3D.new()
		ink.albedo_color = Color("2a2420")
		ink.roughness = 0.8
		_ink_mat = ink

	match k:
		"d6": _build_d6(mat)
		"d8": _build_d8(mat)
		"d4": _build_d4(mat)
		"bone": _build_bone(mat)
		"lode": _build_d8(mat)
	body_entered.connect(_on_body_entered)


# ---------------------------------------------------------------- Formen
	_resize(SIZE)


func _resize(f: float) -> void:
	## Verkleinert Form und Aussehen gemeinsam (ein Physikkörper selbst darf nicht skaliert werden)
	for c in get_children():
		if not (c is Node3D):
			continue
		var n := c as Node3D
		n.position *= f
		if n is CollisionShape3D:
			var sh := (n as CollisionShape3D).shape
			if sh is BoxShape3D:
				(sh as BoxShape3D).size *= f
			elif sh is ConvexPolygonShape3D:
				var pts := (sh as ConvexPolygonShape3D).points
				for i in pts.size():
					pts[i] *= f
				(sh as ConvexPolygonShape3D).points = pts
			elif sh is SphereShape3D:
				(sh as SphereShape3D).radius *= f
			elif sh is CapsuleShape3D:
				(sh as CapsuleShape3D).radius *= f
				(sh as CapsuleShape3D).height *= f
		else:
			n.scale *= f


func _build_d6(mat: Material) -> void:
	var s := 0.55
	_add_mesh(rounded_box(s, 0.045, 3), mat)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * s
	cs.shape = box
	add_child(cs)
	# Gegenüberliegende Seiten ergeben 7
	var faces := [[Vector3.UP, 1], [Vector3.DOWN, 6], [Vector3.RIGHT, 2], [Vector3.LEFT, 5], [Vector3.BACK, 3], [Vector3.FORWARD, 4]]
	var pips := {
		1: [Vector2(0, 0)],
		2: [Vector2(-1, -1), Vector2(1, 1)],
		3: [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
		4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
		5: [Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)],
		6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)],
	}
	var pip_mesh := CylinderMesh.new()
	pip_mesh.top_radius = 0.052
	pip_mesh.bottom_radius = 0.052
	pip_mesh.height = 0.02
	pip_mesh.radial_segments = 12
	pip_mesh.rings = 1
	for f in faces:
		var n: Vector3 = f[0]
		face_normals.append(n)
		face_values.append(f[1])
		var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := n.cross(u)
		for p in pips[f[1]]:
			var mi := MeshInstance3D.new()
			mi.mesh = pip_mesh
			mi.material_override = _ink_mat
			var pos: Vector3 = n * (s * 0.5 - 0.004) + (u * p.x + v * p.y) * s * 0.26
			mi.transform = Transform3D(_basis_y_to(n), pos)
			add_child(mi)


func _build_d8(mat: Material) -> void:
	var r := 0.44
	var pts := [Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, r, 0), Vector3(0, -r, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]
	var tris := []
	for sx in [1, -1]:
		for sy in [1, -1]:
			for sz in [1, -1]:
				tris.append([pts[0 if sx > 0 else 1], pts[2 if sy > 0 else 3], pts[4 if sz > 0 else 5]])
	# Werte so verteilen, dass Gegenseiten 9 ergeben
	var order := [1, 7, 5, 3, 6, 4, 2, 8]
	_poly_die(tris, order, mat, 0.62)


func _build_d4(mat: Material) -> void:
	var t := 0.3
	var vs := [Vector3(t, t, t), Vector3(-t, -t, t), Vector3(-t, t, -t), Vector3(t, -t, -t)]
	var tris := [[vs[0], vs[1], vs[2]], [vs[0], vs[3], vs[1]], [vs[0], vs[2], vs[3]], [vs[1], vs[3], vs[2]]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in tris:
		_add_tri(st, tri)
	st.generate_normals()
	_add_mesh(st.commit(), mat)
	_add_convex(vs)
	# Ablesung über die Ecke, die nach oben zeigt
	for k in 4:
		face_normals.append((vs[k] as Vector3).normalized())
		face_values.append(k + 1)
	# Echte W4-Beschriftung: jede Fläche zeigt an jeder Ecke deren Zahl
	for tri in tris:
		var c: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
		var n := c.normalized()
		for corner in tri:
			var k := vs.find(corner)
			var dir := ((corner as Vector3) - c).normalized()
			var pos: Vector3 = c + ((corner as Vector3) - c) * 0.55 + n * 0.004
			_add_label(str(k + 1), pos, n, dir, 0.0026)


func _build_bone(mat: Material) -> void:
	var cap := CapsuleMesh.new()
	cap.radius = 0.12
	cap.height = 0.62
	cap.radial_segments = 10
	cap.rings = 3
	var mi := _add_mesh(cap, mat)
	mi.rotation = Vector3(0, 0, PI / 2)
	for x in [-0.25, 0.25]:
		var sp := SphereMesh.new()
		sp.radius = 0.15
		sp.height = 0.28
		sp.radial_segments = 8
		sp.rings = 5
		var k := _add_mesh(sp, mat)
		k.position = Vector3(x, 0, 0)
		k.scale = Vector3(0.75, 0.9, 1.15)
	# Kerben als Markierung der Seiten
	for f in [[Vector3.UP, 4], [Vector3.DOWN, 3], [Vector3.BACK, 6], [Vector3.FORWARD, 1]]:
		face_normals.append(f[0])
		face_values.append(f[1])
		for j in (f[1] if f[1] < 5 else 3):
			var dot := MeshInstance3D.new()
			var m := SphereMesh.new()
			m.radius = 0.022
			m.height = 0.044
			m.radial_segments = 6
			m.rings = 3
			dot.mesh = m
			dot.material_override = _ink_mat
			var n: Vector3 = f[0]
			dot.position = n * 0.125 + Vector3((j - (f[1] - 1) * 0.5) * 0.07, 0, 0)
			add_child(dot)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.66, 0.25, 0.3)
	cs.shape = box
	add_child(cs)


func _poly_die(tris: Array, vals: Array, mat: Material, label_scale: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for idx in tris.size():
		var tri: Array = tris[idx]
		_add_tri(st, tri)
		for p in tri:
			if not pts.has(p):
				pts.append(p)
		var c: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
		var n := c.normalized()
		face_normals.append(n)
		face_values.append(vals[idx])
		var up := (tri[2] as Vector3 - c).normalized()
		_add_label(str(vals[idx]), c + n * 0.004, n, up, 0.0045 * label_scale / 0.62)
	st.generate_normals()
	_add_mesh(st.commit(), mat)
	_add_convex(pts)


# ---------------------------------------------------------------- Hilfen

func _add_tri(st: SurfaceTool, tri: Array) -> void:
	var a: Vector3 = tri[0]
	var b: Vector3 = tri[1]
	var c: Vector3 = tri[2]
	var n := (b - a).cross(c - a)
	var center := (a + b + c) / 3.0
	if n.dot(center) > 0.0: # Godot: Vorderseite im Uhrzeigersinn
		var tmp := b
		b = c
		c = tmp
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _add_convex(pts: Array) -> void:
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array(pts)
	cs.shape = shape
	add_child(cs)


func _add_mesh(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	return mi


func _add_label(txt: String, pos: Vector3, n: Vector3, up: Vector3, px: float) -> void:
	var l := Label3D.new()
	l.text = txt
	l.font_size = 64
	l.pixel_size = px
	l.modulate = Color("f4ead2")
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if txt == "6" or txt == "9":
		l.text = txt + "."
	# Label3D ist von +Z aus lesbar: -Z zeigt ins Innere
	l.transform = Transform3D(Basis.looking_at(-n, up), pos)
	add_child(l)


static func _basis_y_to(n: Vector3) -> Basis:
	var y := n.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	return Basis(x, y, z)


static func rounded_box(s: float, r: float, seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := s * 0.5
	var inner := h - r
	var axes := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	for n in axes:
		var u: Vector3 = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var v: Vector3 = n.cross(u)
		for i in seg:
			for j in seg:
				var q := []
				for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var p: Vector3 = n * h + u * lerpf(-h, h, float(c[0]) / seg) + v * lerpf(-h, h, float(c[1]) / seg)
					var cl := p.clamp(Vector3.ONE * -inner, Vector3.ONE * inner)
					var dn := (p - cl).normalized()
					q.append([cl + dn * r, dn])
				for t in [[0, 1, 2], [0, 2, 3]]:
					for k in [t[0], t[2], t[1]]:
						st.set_normal(q[k][1])
						st.add_vertex(q[k][0])
	return st.commit()


# ---------------------------------------------------------------- Laufzeit

func _on_body_entered(_other: Node) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var strength := linear_velocity.length() + angular_velocity.length() * 0.08
	if now - _last_sound > 0.06 and strength > 0.8:
		_last_sound = now
		impact.emit(self, strength)


func read_value() -> Dictionary:
	## Gibt Wert und Sauberkeit (1 = flach liegend) zurück.
	var target := Vector3.UP
	var best := -2.0
	var best_i := 0
	for i in face_normals.size():
		var w := global_transform.basis * face_normals[i]
		var d := w.normalized().dot(target)
		if d > best:
			best = d
			best_i = i
	return {"value": face_values[best_i], "clean": best}


func step(delta: float) -> void:
	if is_settled:
		return
	age += delta
	if global_position.y < -0.6:
		in_water = true
		_finish(0)
		return
	var calm := linear_velocity.length() < 0.08 and angular_velocity.length() < 0.2
	calm_time = calm_time + delta if calm else 0.0
	if calm_time > 0.3 or (sleeping and age > 0.5) or age > 9.0:
		var r := read_value()
		var threshold := 0.9 if kind != "d4" else 0.75
		if r.clean < threshold and nudges < 3:
			# Schief gelandet (an einer Stufe oder einem anderen Würfel): kleiner Schubs
			nudges += 1
			calm_time = 0.0
			sleeping = false
			apply_central_impulse(Vector3(randf_range(-0.6, 0.6), 2.2, randf_range(-0.6, 0.6)) * mass)
			apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.25)
			return
		_finish(r.value)


func wake() -> void:
	## Der Würfel wird noch einmal bewegt (Sogstein) und danach neu gelesen
	is_settled = false
	calm_time = 0.0
	age = 0.0
	nudges = 0
	sleeping = false


func set_ground(season: int) -> void:
	## Der Boden der Jahreszeit: Schlamm hält fest, Eis lässt rutschen
	var pm := physics_material_override
	if season == 0:
		pm.bounce = 0.0
		pm.friction = 1.0
		linear_damp = 0.7
		angular_damp = 1.4
	elif season == 2:
		pm.bounce = 0.25
		pm.friction = 0.02
		angular_damp = 0.15


func _finish(v: int) -> void:
	is_settled = true
	value = v
	settled.emit(self)
