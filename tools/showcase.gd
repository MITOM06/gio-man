extends Node3D
## Dựng tàu và chụp ảnh để kiểm tra hình dáng.
## Chạy: godot res://tools/showcase.tscn -- <png> [phe] [góc] [id tàu | all] [furl | -] [perf]
## Góc cho cả đội: side | front | top.  Góc cho một tàu: q | bow | deck | stairs | helm | hold | hold2 | cabin | top1 | shroud | icon

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path: String = args[0] if args.size() > 0 else "user://showcase.png"
	var faction: String = args[1] if args.size() > 1 else "player"
	var view: String = args[2] if args.size() > 2 else "side"
	var only: String = args[3] if args.size() > 3 else "all"
	var furl: bool = args.size() > 4 and args[4] == "furl"
	if view == "icon" and only == "all":
		only = "song_bac"

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.16, 0.38, 0.72)
	sm.sky_horizon_color = Color(0.66, 0.80, 0.92)
	sm.ground_horizon_color = Color(0.66, 0.80, 0.92)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 38, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 380.0
	add_child(sun)

	var ocean := Ocean.new()
	add_child(ocean)

	var x := 0.0
	var ships: Array = []
	var specs: Array = []
	var t0 := Time.get_ticks_msec()
	for s: Dictionary in Game.SHIPS:
		if only != "all" and s["id"] != only:
			continue
		var b := ShipBuilder.build(s, faction)
		var n: Node3D = b.root
		x += float(s["beam"]) * 0.5 + 9.0
		n.position = Vector3(x, 0, 0)
		x += float(s["beam"]) * 0.5 + 9.0
		add_child(n)
		ships.append(n)
		specs.append(s)
		if furl:
			for sail: Dictionary in b.sails:
				var sn: Node3D = sail.node
				if sail.kind == "square":
					sn.scale = Vector3(1.0, 0.05, 0.3)
				else:
					sn.visible = false
	print("BUILD ms ", Time.get_ticks_msec() - t0, " ships ", ships.size())
	var t1 := Time.get_ticks_msec()
	var again := ShipBuilder.build(specs[0], faction)
	(again.root as Node3D).free()
	print("REBUILD (cache) ms ", Time.get_ticks_msec() - t1)

	var cam := Camera3D.new()
	cam.far = 4000.0
	cam.near = 0.1
	cam.fov = 50
	add_child(cam)
	var mid := Vector3(x * 0.5, 12, 0)
	var s0: Dictionary = specs[0]
	var p := ShipBuilder.profile(s0)
	var o: Vector3 = (ships[0] as Node3D).position
	var L: float = s0["length"]
	var B: float = s0["beam"]
	var dy := ShipBuilder.deck_y(p, 0.5)
	var hy := ShipLayout.level_y(p, 1)
	var target := mid
	match view:
		"front":
			cam.position = mid + Vector3(-10, 10, -120)
		"top":
			cam.position = mid + Vector3(0, 150, 1)
		"q":
			target = o + Vector3(0, dy + L * 0.22, 0)
			cam.position = target + Vector3(L * 0.85, L * 0.20, L * 1.05)
		"bow":
			target = o + Vector3(0, dy + L * 0.2, -L * 0.1)
			cam.position = target + Vector3(-L * 0.8, L * 0.12, -L * 1.0)
		"icon":
			target = o + Vector3(0, 13, 0)
			cam.position = target + Vector3(-34, 4, -40)
		"deck":
			target = o + Vector3(0, dy + 0.5, L * 0.05)
			cam.position = o + Vector3(B * 0.9, dy + L * 0.33, -L * 0.42)
			cam.fov = 60
		"stairs":
			target = o + Vector3(0, ShipBuilder.deck_y(p, p.qs), ShipLayout.z_of(p, p.qs))
			cam.position = target + Vector3(B * 0.15, 3.2, -L * 0.22)
			cam.fov = 65
		"helm":
			target = o + ShipLayout.helm_pos(p) + Vector3(0, 0.9, -1.0)
			cam.position = o + ShipLayout.helm_pos(p) + Vector3(1.8, 2.3, 2.6)
			cam.fov = 65
		"hold":
			var hp := ShipLayout.hatch_pos(p)
			cam.position = o + Vector3(0.0, hy + 1.6, hp.z - 1.4)
			target = cam.position + Vector3(0.1, -0.15, 5.0)
			cam.fov = 75
		"hold2":
			cam.position = o + Vector3(0.2, hy + 1.6, ShipLayout.z_of(p, 0.62))
			target = cam.position + Vector3(-0.1, -0.12, -5.0)
			cam.fov = 75
		"cabin":
			cam.position = o + Vector3(0.3, hy + 1.6, ShipLayout.z_of(p, 0.775))
			target = o + Vector3(0, hy + 1.0, ShipLayout.z_of(p, 0.90))
			cam.fov = 75
		"top1":
			var m: Dictionary = ShipLayout.masts(p, int(s0["masts"]))[0]
			target = o + Vector3(0, float(m.top_y) + 0.3, float(m.z))
			cam.position = target + Vector3(5.5, 2.6, 6.0)
			cam.fov = 55
		"shroud":
			var m2: Dictionary = ShipLayout.masts(p, int(s0["masts"]))[0]
			target = o + Vector3(B * 0.3, (dy + float(m2.top_y)) * 0.5, float(m2.z) + 1.0)
			cam.position = o + Vector3(B * 0.5 + L * 0.5, dy + L * 0.25, float(m2.z) + L * 0.45)
			cam.fov = 45
		_:
			cam.position = mid + Vector3(95, 28, 60)
	cam.look_at(target)
	cam.current = true
	ocean.follow(cam.position, [])

	# Thêm tham số thứ 6 "perf" để chạy lâu hơn và đo FPS ổn định (tắt vsync).
	var perf: bool = args.size() > 5 and args[5] == "perf"
	if perf:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in (400 if perf else 30):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("DRAW CALLS ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" PRIMS ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		" FPS ", Engine.get_frames_per_second())
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_path)
	print("saved ", out_path)
	get_tree().quit()
