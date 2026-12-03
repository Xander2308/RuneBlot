extends Node3D
## Contact-sheet renderer for the battle units.
##   godot res://scenes/char_test.tscn -- --anim=walk --t=0.4 --shot=/abs/out.png
## Options:
##   --anim=<clip>   clip to show (default idle; "signature" = attack/shoot/cast per unit)
##   --t=<sec>       time in the clip ("end" = last frame, "hit" = CharFactory.hit_time)
##   --view=quarter|front|side|back|game   camera (game = far, steep, like the battle camera)
##   --kinds=a,b     subset of units (default all six)
##   --weapons       show the weapon models instead of the units
##   --shot=/abs.png save a screenshot and quit (otherwise stays open)

var _args := {}


func _parse() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1] if kv.size() > 1 else "1"


func _ready() -> void:
	_parse()
	_setup_world()
	var anim: String = _args.get("anim", "idle")
	var kinds: Array = CharFactory.KINDS.duplicate()
	if _args.has("kinds"):
		kinds = Array(String(_args["kinds"]).split(","))
	var spacing := 1.0
	var x0 := -spacing * (kinds.size() - 1) / 2.0
	if _args.has("weapons"):
		_show_weapons()
	else:
		for i in range(kinds.size()):
			var kind: String = kinds[i]
			var u := CharFactory.make(kind)
			u.position = Vector3(x0 + i * spacing, 0, 0)
			add_child(u)
			var ap: AnimationPlayer = u.get_node("Anim")
			var clip := anim
			if anim == "signature":
				# each unit's own attack: archer shoots, mage casts, the others swing
				clip = {"archer": "shoot", "mage": "cast"}.get(kind, "attack")
			if not ap.has_animation(clip):
				clip = "idle"
			ap.play(clip, 0.0)
			var t_s: String = _args.get("t", "0")
			var t := ap.get_animation(clip).length - 0.001 if t_s == "end" else float(t_s)
			if t_s == "hit":
				t = CharFactory.hit_time(kind, clip)
			ap.seek(t, true)
			ap.pause()
			var lbl := Label3D.new()
			lbl.text = "%s  %s %.2fs" % [kind, clip, t]
			lbl.font_size = 22
			lbl.pixel_size = 0.0022
			lbl.position = Vector3(0, 0.02, 0.45)
			lbl.rotation_degrees = Vector3(-60, 0, 0)
			lbl.modulate = Color(0.1, 0.1, 0.1)
			lbl.outline_size = 0
			u.add_child(lbl)
	_setup_camera(kinds.size() * spacing)
	if _args.has("shot"):
		for i in range(6):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(_args["shot"])
		print("saved ", _args["shot"])
		get_tree().quit()


func _show_weapons() -> void:
	var names := ["sword", "short_sword", "spear", "great_axe", "staff", "bow", "quiver",
		"round_shield_red_blue", "round_shield_blue_white", "kite_shield"]
	for i in range(names.size()):
		var w: Node3D = CharFactory._weapon(names[i])
		w.position = Vector3(-2.25 + i * 0.5, 0.55, 0)
		add_child(w)
		var lbl := Label3D.new()
		lbl.text = names[i]
		lbl.font_size = 18
		lbl.pixel_size = 0.002
		lbl.modulate = Color(0.1, 0.1, 0.1)
		lbl.position = Vector3(-2.25 + i * 0.5, 0.02, 0.35)
		lbl.rotation_degrees = Vector3(-60, 0, 0)
		add_child(lbl)
	# a 1.0 unit reference post
	var post := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 1.0, 0.03)
	post.mesh = bm
	post.position = Vector3(-2.7, 0.5, 0)
	add_child(post)


func _setup_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.78, 0.82, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 35, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 20.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.47, 0.55, 0.36)
	gm.roughness = 1.0
	ground.material_override = gm
	add_child(ground)


func _setup_camera(width: float) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	var view: String = _args.get("view", "quarter")
	var target := Vector3(0, 0.5, 0)
	cam.fov = 30.0
	match view:
		"front":
			cam.position = Vector3(0, 1.0, 9.0)
		"side":
			cam.position = Vector3(9.0, 1.0, 0.0)
		"back":
			cam.position = Vector3(0, 1.4, -9.0)
		"game":
			cam.fov = 35.0
			cam.position = Vector3(3.0, 11.0, 12.0)
			target = Vector3(0, 0.3, 0)
		_:
			cam.position = Vector3(3.2, 3.6, 8.2)
	if view != "game":
		cam.position *= maxf(1.0, width / 6.0) * 0.82
	cam.position = target + (cam.position - target) * float(_args.get("zoom", "1"))
	cam.look_at_from_position(cam.position, target)
	cam.current = true
