extends Node3D
## Xem thử người và trang phục (AK1), ánh sáng như ngoài trời trong game.
## Một ảnh:    godot res://tools/people_view.tscn -- <png> [góc] [nhóm] [animation] [thời điểm]
## Nhiều ảnh:  godot res://tools/people_view.tscn -- <thư mục>/ "tên|góc|nhóm|animation|thời điểm|cầm" "tên|…" …
##   góc: front | back | side | quarter | head | bust | face (sát mặt người đứng giữa) | hand | feet | shoe; thêm "@8" = máy ảnh lùi 8 m
##        (xem lưới xa).
##   nhóm: mix | crew | town | skins | few | duo | quan (quân ba nước, mỗi nước 5 cấp) | cuop (ba băng) | mat (nhiều khuôn mặt) | toc_m | toc_f | rau | mu | tiem hoặc tiem:<id>,<id> (Wardrobe.LIST) |
##        "ma:<mã>,<mã>:f,<mã>:m:12" = bất kỳ bộ nào trong HumanOutfit.BO (f nữ, m nam, số cuối = seed).
##   animation: tên animation (Walk, Sprint, Sword_Attack, Swim_Fwd, Sitting_Idle…), climb_wall / climb_hang, helm, hoặc A+B = nửa thân trên B.
##   cầm: none | sword | pistol | mã súng / kiếm trong Weapons.
var _hs: Array = []
var _banh: Node3D      # tâm bánh lái giả cho dáng "helm"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://people.png"
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.38, 0.62)
	sm.sky_horizon_color = Color(0.66, 0.74, 0.80)
	sm.ground_bottom_color = Color(0.20, 0.17, 0.13)
	sm.ground_horizon_color = Color(0.55, 0.53, 0.48)
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_intensity = 1.8
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.25
	add_child(sun)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_m.mesh = pm
	floor_m.material_override = Human.flat(Color(0.42, 0.37, 0.30), 1.0)
	add_child(floor_m)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	if not out.ends_with("/"):
		await _chup(cam, sun, out, [args[1] if args.size() > 1 else "front", args[2] if args.size() > 2 else "mix",
			args[3] if args.size() > 3 else "Idle", args[4] if args.size() > 4 else "0.5", OS.get_environment("GM_CAM")])
	else:
		for a: String in args.slice(1):
			if a == "do":
				await _do()
				continue
			var q := a.split("|")
			var md := ["", "front", "mix", "Idle", "0.5", ""]
			for i in q.size():
				if q[i] != "":
					md[i] = q[i]
			await _chup(cam, sun, out + md[0] + ".png", md.slice(1))
	get_tree().quit()


## "do": đo thời gian dựng người (lần đầu mỗi kiểu phải nạp lưới, lần sau dùng lại) và bộ nhớ.
func _do() -> void:
	for i in 8:          # bộ đệm khung hình, bóng đổ cấp xong đã
		await get_tree().process_frame
	var m0 := [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED), Performance.get_monitor(Performance.MEMORY_STATIC)]
	var ma: Array = HumanOutfit.BO.keys()
	for vong in 3:
		var t: Array[float] = []
		var hs: Array = []
		for i in 80:
			var t0 := Time.get_ticks_usec()
			var h := Human.create(ma[i % ma.size()], i * 7 + vong * 1000)
			add_child(h)
			t.append((Time.get_ticks_usec() - t0) / 1000.0)
			hs.append(h)
		await get_tree().process_frame
		await get_tree().process_frame
		var s := t.duplicate()
		s.sort()
		var tong := 0.0
		for x: float in t:
			tong += x
		print("DO vòng %d: 80 người, trung bình %.2f ms, giữa %.2f, chậm nhất %.2f; vram +%.0f MB, ram +%.0f MB" % [vong + 1, tong / 80.0, s[40], s[79],   # no-tr
			(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) - m0[0]) / 1048576.0, (Performance.get_monitor(Performance.MEMORY_STATIC) - m0[1]) / 1048576.0])
		if vong == 2:
			var t0 := Time.get_ticks_usec()
			for i in 40:
				(hs[i] as Human).set_outfit(ma[(i + 9) % ma.size()], i)
			print("DO đổi đồ lúc đang chơi: %.2f ms / người" % ((Time.get_ticks_usec() - t0) / 40000.0))   # no-tr
		for h: Human in hs:
			h.queue_free()
		await get_tree().process_frame


## [trang phục, seed, giới (-1 ngẫu nhiên, 0 nam, 1 nữ)]
func _nhom(group: String) -> Array:
	var people: Array = []
	match group:
		"crew":
			for i in 8:
				people.append([Crew.outfit("pirate" if i % 3 == 2 else "player", 11 + i * 5), i, 0])
		"skins":
			for i in 10:
				people.append([{"ma": "villager", "skin": i % 5, "hat": "none"}, 20 + i, 1 if i >= 5 else 0])
		"duo":
			people = [["player", 7, 0], ["villager", 8, 1], ["sailor", 2, 0]]
		"few":
			people = [["player", 7, 0], ["sailor", 2, 0], ["villager", 8, 1], ["merchant", 6, 1], ["villager", 9, 0]]
		"town":
			for i in 8:
				people.append([["villager", "tavern", "merchant", "villager"][i % 4], 3 + i, 1 if i % 2 == 0 else 0])
		"quan":
			for nat: String in Nations.NATIONS:
				for bac: String in ["thuy_binh", "linh", "ngu_lam", "si_quan", "thong_doc"]:
					people.append([HumanOutfit.quan(nat, bac), people.size() + 2, 0])
		"cuop":
			for bang: String in Nations.GANGS:
				people.append([HumanOutfit.cuop(bang, true), 3, 0])
				for i in 4:
					people.append([HumanOutfit.cuop(bang), 5 + i, 0])
		"mat":
			for i in 9:
				people.append([["sailor", "villager", "cuop_ran_luc"][i % 3], 40 + i, 1 if i % 4 == 1 else 0])
		"toc_m":
			for t: String in ["buoc", "ngan1", "ngan2", "chai", "ngan3", "roi", "xoan", "dai", "lon", "gia"]:
				people.append([{"ma": "villager", "hair_style": t, "hat": "none", "beard": false, "hair": people.size() % 5, "skin": people.size() % 3}, people.size() + 5, 0])
		"toc_f":
			for t: String in ["nu_bui", "nu_bim", "nu_bim2", "nu_vong", "nu_dai", "nu_buoc", "nu_xoan"]:
				people.append([{"ma": "villager", "hair_style": t, "hat": "none", "hair": people.size() % 5, "skin": people.size() % 3}, people.size() + 5, 1])
		"rau":
			for i in 8:
				people.append([{"ma": "sailor", "hat": "none", "beard": i != 0, "hair": 1 + i % 4, "skin": i % 4}, i * 3 + 1, 0])
		"mu":
			for t: String in ["ba_goc", "hai_goc", "rom", "tron", "khan_dau", "mu_len", "mu_chop", "mu_long", "mu_tru", "mu_vai"]:
				people.append([{"ma": "sailor" if t != "mu_vai" else "villager", "mu": t, "skin": people.size() % 3}, people.size() + 9, 1 if t == "mu_vai" else 0])
		_ when group.begins_with("tiem"):
			for id: String in (Wardrobe.ORDER if group == "tiem" else Array(group.substr(5).split(","))):
				people.append([Wardrobe.look(id), 7, 0])
		_ when group.begins_with("ma:"):
			for m: String in group.substr(3).split(","):
				var q := m.split(":")
				people.append([q[0], int(q[2]) if q.size() > 2 else 3 + people.size(), 1 if q.size() > 1 and q[1] == "f" else 0])
		_:
			people = [["player", 7, 0], ["sailor", 2, 0], ["pirate_captain", 4, 0], ["guard", 5, 0],
				["villager", 1, 1], ["villager", 8, 1], ["tavern", 3, 1], ["merchant", 6, 0], ["villager", 9, 0]]
	return people


## md = [góc, nhóm, animation, thời điểm, đồ cầm]
func _chup(cam: Camera3D, sun: DirectionalLight3D, path: String, md: Array) -> void:
	for h: Human in _hs:
		h.queue_free()
	_hs.clear()
	var view: String = md[0]
	var lui := 0.0
	if view.contains("@"):
		lui = float(view.get_slice("@", 1))
		view = view.get_slice("@", 0)
	var an: String = md[2]
	var at := float(md[3])
	var cam_do: String = md[4]
	var people := _nhom(md[1])
	var gap := 0.42 if view == "head" else 0.9 if an in ["Idle", "Idle_Talking"] else 1.25
	var x := -(people.size() - 1) * gap * 0.5
	for p: Array in people:
		var h := Human.create(p[0], p[1], p[2])
		h.position = Vector3(x, 0, 0)
		add_child(h)
		_hs.append(h)
		if cam_do != "" and cam_do != "none":
			if Weapons.GUNS.has(cam_do):
				h.set_arms("kiem_cong", cam_do)
				h.set_weapon("pistol")
			elif Weapons.MELEE.has(cam_do):
				h.set_arms(cam_do, "sung_ngan")
				h.set_weapon("sword")
			else:
				h.set_weapon(cam_do)
		if an.begins_with("climb_"):
			h.set_climb(an.substr(6), at)
		elif an == "helm":
			h.play(Human.A_IDLE, 0.0)
			if _banh == null:
				_banh = Node3D.new()
				add_child(_banh)
			_banh.position = h.position + Vector3(0, 1.12, 0.52)
			h.set_helm(_banh, 0.4)
		else:
			h.play(an.get_slice("+", 0), 0.0)
			h.anim.seek(at, true)
			h.anim.pause()
			if an.contains("+"):
				h.set_upper(an.get_slice("+", 1), 1.0, 0.0, at)
				h._upper.weight = 1.0
		x += gap
	cam.fov = 30
	# Khoảng cách vừa khít cả hàng (khung 16:9, fov dọc 30°).
	var half_w := (people.size() - 1) * gap * 0.5 + 0.55
	var dist := maxf(3.4, half_w / tan(atan(tan(deg_to_rad(15.0)) * 16.0 / 9.0)))
	var giua: Human = _hs[_hs.size() / 2]
	var target := Vector3(0, 0.95, 0)
	sun.rotation_degrees.y = 160.0 if view == "back" else 35.0
	match view:
		"side": cam.position = target + Vector3(dist, 0.3, 0.6)
		"shoe":
			target = giua.position + Vector3(0, 0.12, 0.05)
			cam.position = target + Vector3(0.55, 0.22, 0.75)
		"quarter": cam.position = target + Vector3(dist * 0.55, 0.5, dist * 0.85)
		"back": cam.position = target + Vector3(0.3, 0.4, -dist)
		"head":
			target = Vector3(0, 1.62, 0)
			cam.position = target + Vector3(0.0, 0.05, half_w * 3.0)
			cam.fov = 21
		"face":
			target = giua.position + Vector3(0, 1.66 if not giua.female() else 1.53, 0.05)
			cam.position = target + Vector3(0.24, 0.02, 0.85)
			cam.fov = 24
		"bust":
			target = Vector3(0, 1.38, 0)
			cam.position = target + Vector3(0.35, 0.1, maxf(1.7, dist * 0.55))
		"hand":
			var hd := giua.skeleton.global_transform * giua.skeleton.get_bone_global_pose(giua.skeleton.find_bone("DEF-hand.R"))
			target = hd.origin
			cam.position = target + Vector3(-0.35, 0.10, 0.60)
		"feet":
			target = Vector3(0, 0.35, 0)
			cam.position = target + Vector3(0.0, 0.3, dist * 0.35)
		_: cam.position = target + Vector3(0.4, 0.4, dist)
	if lui > 0.0:
		var goc := cam.fov * cam.position.distance_to(target)
		cam.position = target + (cam.position - target).normalized() * lui
		cam.fov = clampf(goc / lui, 2.0, 60.0)
	cam.look_at(target)
	for i in 14:
		await get_tree().process_frame
		if an.begins_with("climb_"):
			for h: Human in _hs:
				h.set_climb(an.substr(6), at)
		elif an == "helm":
			for h: Human in _hs:
				h.set_helm(_banh, 0.4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
