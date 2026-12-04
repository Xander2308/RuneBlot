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
	assert_near(scene.all_units()[0].anim.speed_scale, 0.02, 0.0001, "animations slow down with Odin's time")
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
