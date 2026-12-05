extends TestBase

func test_web_environment_has_no_volumetric_fog() -> void:
	var e := LookA.make_environment(true)
	assert_true(not e.volumetric_fog_enabled and e.fog_enabled, "web: depth fog only")
	var d := LookA.make_environment(false)
	assert_true(d.volumetric_fog_enabled, "desktop: volumetric fog")

func test_scene_units_use_rigged_models() -> void:
	var scene: Battle = load("res://prototypes/graybox_02_odin/battle.tscn").instantiate()
	scene.start_delay = 0.0
	tree.root.add_child(scene)
	await tree.process_frame
	for u in scene.all_units():
		assert_true(u.model != null and u.anim != null, "%s has a model + animations" % u.kind)
	scene.world_speed = 0.02
	await tree.physics_frame
	await tree.physics_frame
	var sc: float = scene.all_units()[0].anim.speed_scale   # the run stride factor (0.45…1.4) rides on top
	assert_true(sc >= 0.02 * 0.45 - 0.0001 and sc <= 0.02 * 1.4 + 0.0001, "animations slow down with Odin's time (%.4f)" % sc)
	var u: CombatUnit = scene.living(CombatUnit.Team.TROOP)[2]
	u.take_damage(99999.0, null)
	assert_true(scene.find_children("*", "Decal", true, false).size() >= 1, "blood stays on the ground")
	scene.queue_free()
	await tree.process_frame

func test_ground_uses_real_textures() -> void:
	var m := LookA.ground_material(Vector2(62, 44))
	for k in ["mud", "soil", "gravel", "grass"]:
		var a: Texture2D = m.get_shader_parameter(k + "_albedo")
		var n: Texture2D = m.get_shader_parameter(k + "_normal")
		assert_true(a != null and a.resource_path.begins_with("res://assets/textures/ground/"), k + " albedo is a real texture")
		assert_true(n != null, k + " normal map set")
		assert_true(a.get_width() <= 1024, k + " stays small for web")

func test_diorama_bowl_rises_at_the_edges() -> void:
	var arena := Vector2(32, 20)
	assert_near(LookA.ground_height(0, 0, arena), 0.0, 0.001, "arena centre is flat")
	assert_near(LookA.ground_height(15, 9, arena), 0.0, 0.001, "arena corner is flat (units walk there)")
	assert_true(LookA.ground_height(0, -22, arena) > 3.0, "back wall rises high (hides the horizon)")
	assert_true(LookA.ground_height(0, 20, arena) < LookA.ground_height(0, -20, arena), "front stays lower than the back")
	var mesh := LookA.ground_mesh(arena + LookA.GROUND_EXTRA, arena)
	var aabb := mesh.get_aabb()
	assert_true(aabb.size.y > 3.0, "ground mesh carries the bowl")

func test_sparks_fly_where_iron_meets_iron() -> void:
	var n := Node3D.new()
	tree.root.add_child(n)
	LookA.spark_burst(Vector3(1, 1, 0), n)
	var ps := n.find_children("*", "GPUParticles3D", true, false)
	assert_eq(ps.size(), 1, "one burst")
	assert_true((ps[0] as GPUParticles3D).one_shot and (ps[0] as GPUParticles3D).emitting, "a single bright burst")
	assert_eq(n.find_children("*", "OmniLight3D", true, false).size(), 1, "with a flash of light")
	n.queue_free()
