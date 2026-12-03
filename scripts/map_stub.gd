extends Node3D
## Platzhalter-Karte mit derselben Schnittstelle wie BattleMap.
## Wird nur benutzt, solange scripts/battle_map.gd fehlt (Entwicklung/Tests).

const AMBIENT_COLOR := Color("9fb4d0")
const AMBIENT_ENERGY := 0.7

var sun: DirectionalLight3D
var path := PackedVector3Array()
var start_spot := Vector3(-8, 0.5, -3)
var goal_spot := Vector3(8, 0.5, -3)
var wave_spots: Array[Vector3] = []


func build() -> void:
	sun = DirectionalLight3D.new()
	sun.light_color = Color("ffe2b8")
	sun.light_energy = 1.4
	sun.light_cull_mask = 1
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-40, -35, 0)
	add_child(sun)
	var green := StandardMaterial3D.new()
	green.albedo_color = Color("7f9a55")
	for cx in [-7.0, 7.0]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 6.5
		cm.bottom_radius = 6.9
		cm.height = 2.5
		cm.radial_segments = 14
		mi.mesh = cm
		mi.material_override = green
		mi.position = Vector3(cx, -0.75, 0)
		add_child(mi)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 6.5
		sh.height = 2.5
		cs.shape = sh
		body.add_child(cs)
		body.position = mi.position
		add_child(body)
	var bridge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.0, 0.2, 1.4)
	bridge.mesh = bm
	bridge.position = Vector3(0, 0.4, 4.0)
	add_child(bridge)
	var bb := StaticBody3D.new()
	var bcs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = bm.size
	bcs.shape = bsh
	bb.add_child(bcs)
	bb.position = bridge.position
	add_child(bb)
	var water := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 17.9
	wm.bottom_radius = 17.9
	wm.height = 0.02
	water.mesh = wm
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color("2f5f9a")
	water.material_override = blue
	add_child(water)
	var keys := [start_spot, Vector3(-6, 0.5, 1), Vector3(-2.5, 0.5, 4), Vector3(2.5, 0.5, 4), Vector3(6, 0.5, 1), goal_spot]
	for i in keys.size() - 1:
		var a: Vector3 = keys[i]
		var b: Vector3 = keys[i + 1]
		var n := int(a.distance_to(b) / 0.3)
		for k in n:
			path.append(a.lerp(b, float(k) / n))
	path.append(goal_spot)
	wave_spots = [Vector3(-5, 0.5, 2), Vector3(2.5, 0.5, 4), Vector3(6.5, 0.5, 0)]


func height_at(x: float, z: float) -> float:
	if Vector2(x + 7, z).length() < 6.5 or Vector2(x - 7, z).length() < 6.5:
		return 0.5
	if absf(x) < 1.5 and absf(z - 4.0) < 0.7:
		return 0.5
	return -1.0


func is_walkable(x: float, z: float) -> bool:
	return height_at(x, z) > 0.0
