extends SceneTree
## Dev only: a contact sheet of the gait – one warrior in side view, 8 poses per stride, walk and run.
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.75, 0.78, 0.8)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.6, 0.65)
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	root.add_child(ground)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.2
	root.add_child(cam)
	var args := OS.get_cmdline_user_args()
	var kind := args[0] if args.size() > 0 else "warrior"
	var holder := Node3D.new()
	root.add_child(holder)
	var m := CharFactory.make(kind)
	m.scale = Vector3.ONE * 1.45
	m.rotation.y = PI
	holder.add_child(m)
	holder.rotation.y = -PI / 2   # walks along +x in the world
	var lo := Locomotion.attach(m, kind, 1.45)
	for sp in [1.6, 4.4]:
		var dt := 1.0 / 60.0
		for i in 120:
			holder.position.x += sp * dt
			lo.update(sp, dt)
			lo.tree.advance(dt)
		var stride := lerpf(0.8, 1.7, 1.0 if sp > 3.0 else 0.0) * 1.45
		var imgs: Array[Image] = []
		for k in 8:
			var step := stride / 8.0
			var n := int(ceil(step / (sp * dt)))
			for i in n:
				holder.position.x += sp * dt
				lo.update(sp, dt)
				lo.tree.advance(dt)
			cam.position = holder.position + Vector3(0, 1.3, 6)
			await process_frame
			await process_frame
			imgs.append(root.get_texture().get_image())
		var w := imgs[0].get_width() / 4
		var h := imgs[0].get_height()
		var sheet := Image.create(w * 8, h, false, imgs[0].get_format())
		for k in 8:
			sheet.blit_rect(imgs[k], Rect2i(imgs[k].get_width() / 2 - w / 2, 0, w, h), Vector2i(w * k, 0))
		sheet.save_png("res://build/shots/gait_%s_%s.png" % [kind, "walk" if sp < 3.0 else "run"])
		print("saved gait ", sp)
	quit()
