extends Node3D
## Xem thử người kiểu O5 (da / tóc / quần áo UBC):
##   godot res://tools/people_view.tscn -- <png> [góc: front|back|side|quarter|head|feet|shoe] [nhóm: mix|crew|town|skins|few] [animation] [thời điểm]
## Dựng một hàng người đủ kiểu (nam / nữ, mũ, khăn, da sáng / tối), mặc định đứng yên ở dáng Idle.
## animation: tên animation (Walk, Sprint, Sword_Attack, u2/Sword_Regular_A, Swim_Fwd, Sitting_Idle…) hoặc climb_wall / climb_hang.
## Nhóm "few" (5 người) / "duo" (3 người) cho camera gần hơn để soi quần áo.
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path: String = args[0] if args.size() > 0 else "user://people.png"
	var view: String = args[1] if args.size() > 1 else "front"
	var group: String = args[2] if args.size() > 2 else "mix"
	var an: String = args[3] if args.size() > 3 else "Idle"
	var at: float = float(args[4]) if args.size() > 4 else 0.5
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.80)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 25 if view != "back" else 160, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.3
	add_child(sun)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor_m.mesh = pm
	floor_m.material_override = Human.flat(Color(0.75, 0.68, 0.52), 1.0)
	add_child(floor_m)
	# [trang phục, seed, giới (-1 ngẫu nhiên, 0 nam, 1 nữ)]
	var people: Array = []
	match group:
		"crew":
			for i in 8:
				people.append([Crew.outfit("pirate" if i % 3 == 2 else "player", 11 + i * 5), i, 0])
		"skins":
			for i in 10:
				var o: Dictionary = (Human.OUTFITS["villager"] as Dictionary).duplicate()
				o["skin"] = i % 5
				o["hat"] = "none"
				people.append([o, 20 + i, 1 if i >= 5 else 0])
		"duo":
			people = [["player", 7, 0], ["villager", 8, 1], ["sailor", 2, 0]]
		"few":
			people = [["player", 7, 0], ["sailor", 2, 0], ["villager", 8, 1], ["merchant", 6, 1], ["villager", 9, 0]]
		"town":
			for i in 8:
				people.append([["villager", "tavern", "merchant", "villager"][i % 4], 3 + i, 1 if i % 2 == 0 else 0])
		_:
			people = [["player", 7, 0], ["sailor", 2, 0], ["pirate_captain", 4, 0], ["guard", 5, 0],
				["villager", 1, 1], ["villager", 8, 1], ["tavern", 3, 1], ["merchant", 6, 0], ["villager", 9, 0]]
	var gap := 0.9 if an == "Idle" else 1.15
	var x := -(people.size() - 1) * gap * 0.5
	var hs: Array = []
	for p: Array in people:
		var h := Human.create(p[0], p[1], p[2])
		h.position = Vector3(x, 0, 0)
		add_child(h)
		hs.append(h)
		if an.begins_with("climb_"):
			h.set_climb(an.substr(6), at)
		else:
			h.play(an, 0.0)
			h.anim.seek(at, true)
			h.anim.pause()
		x += gap
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 30
	# Khoảng cách vừa khít cả hàng (khung 16:9, fov dọc 30°).
	var half_w := (people.size() - 1) * gap * 0.5 + 0.55
	var dist := maxf(3.4, half_w / tan(atan(tan(deg_to_rad(15.0)) * 16.0 / 9.0)))
	var target := Vector3(0, 1.0, 0)
	match view:
		"side": cam.position = target + Vector3(dist, 0.3, 0.6)
		"shoe":
			# Bàn chân người thứ hai trong hàng, nhìn chếch từ trước bên phải, thấp.
			target = (hs[1] as Human).position + Vector3(0, 0.12, 0.05)
			cam.position = target + Vector3(0.55, 0.22, 0.75)
		"quarter": cam.position = target + Vector3(dist * 0.55, 0.5, dist * 0.85)
		"back": cam.position = target + Vector3(0.3, 0.4, -dist)
		"head":
			target = Vector3(0, 1.62, 0)
			cam.position = target + Vector3(0.0, 0.05, dist * 0.32)
			cam.fov = 26
		"feet":
			target = Vector3(0, 0.35, 0)
			cam.position = target + Vector3(0.0, 0.3, dist * 0.35)
		_: cam.position = target + Vector3(0.4, 0.4, dist)
	cam.look_at(target)
	cam.current = true
	for i in 12:
		await get_tree().process_frame
		if an.begins_with("climb_"):
			for h: Human in hs:
				h.set_climb(an.substr(6), at)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_path)
	print("saved ", out_path)
	get_tree().quit()
