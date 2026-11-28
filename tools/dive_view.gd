extends Node3D
## Xem thử điểm lặn: godot res://tools/dive_view.tscn -- <png> <góc: wide|wreck|fish|shark|chest|reef|top|shore|test> [seed] [depth]
## Tự giả lập môi trường dưới nước (nền xanh đậm + sương) vì scene chính chưa có.

var _follow: Shark = null


func _process(_d: float) -> void:
	if _follow != null and is_instance_valid(_follow):
		var cam := get_viewport().get_camera_3d()
		cam.global_position = _follow.global_position + _follow.facing_dir().rotated(Vector3.UP, 1.1) * 5.0 + Vector3(0, 0.8, 0)
		cam.look_at(_follow.global_position)


func _underwater_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.17, 0.25)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.55, 0.65)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.22, 0.30)
	env.fog_density = 0.03
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-70, 30, 0)
	sun.light_color = Color(0.55, 0.85, 0.90)
	sun.light_energy = 0.7
	add_child(sun)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path: String = args[0] if args.size() > 0 else "user://dive.png"
	var view: String = args[1] if args.size() > 1 else "wide"
	var seed_v: int = int(args[2]) if args.size() > 2 else 7
	var depth: float = float(args[3]) if args.size() > 3 else 20.0
	var cam := Camera3D.new()
	cam.far = 800.0
	cam.fov = 65.0
	add_child(cam)
	cam.current = true

	if view == "shore":
		# Cá ven đảo: dựng một đảo thật rồi rải đàn cá.
		_underwater_env()
		Island.spawn_npcs = false
		var isl := Island.new()
		add_child(isl)
		isl.setup({"id": "rua", "name": "Đảo Rùa", "x": 0.0, "z": 0.0, "r": 180.0, "h": 30.0, "seed": 41, "chests": 0})
		var list := SeaLife.shore_schools(isl, 4)
		print("SHORE SCHOOLS ", list.size())
		for s: FishSchool in list:
			add_child(s)
			print("  school at ", s.position.snapped(Vector3.ONE * 0.1), " floor ", snappedf(isl.height_at(s.position.x, s.position.z), 0.1), " kind ", s.kind, " n=", s.count)
		if not list.is_empty():
			var s0: FishSchool = list[0]
			var out_dir := (s0.position - isl.position)
			out_dir.y = 0.0
			out_dir = out_dir.normalized()
			cam.position = s0.position + out_dir * (s0.radius + 5.0) + Vector3(0, 0.3, 0)
			cam.look_at(s0.position)
		await _shoot(out_path)
		return

	_underwater_env()
	var t0 := Time.get_ticks_msec()
	var site := DiveSite.new()
	add_child(site)
	site.setup({"id": "thu", "name": "Xác tàu thử", "x": 300.0, "z": -200.0, "depth": depth, "seed": seed_v, "chests": 2, "sharks": 2, "radius": 70.0})
	var nodes := site.find_children("*", "", true, false).size()
	print("BUILD ms=", Time.get_ticks_msec() - t0, " nodes=", nodes, " chests=", site.chests.size(), " pearls=", site.pearls.size(), " schools=", site.schools.size(), " sharks=", site.sharks.size())
	var w := site.wreck_pos

	if view == "test":
		cam.position = w + Vector3(20, 8, 20)
		await _test(site)
		return

	match view:
		"wreck":
			cam.position = w + Vector3(16, 5, 14)
			cam.look_at(w + Vector3(0, 3, 0))
		"fish":
			var s: FishSchool = site.schools[1]
			cam.position = s.global_position + Vector3(s.radius + 2.5, 0.8, 3.0)
			cam.look_at(s.global_position)
		"shark":
			_follow = site.sharks[0]
		"chest":
			var c: Node3D = site.chests[0]["node"]
			cam.position = c.global_position + Vector3(4.5, 2.2, 4.0)
			cam.look_at(c.global_position + Vector3(0, 0.5, 0))
		"reef":
			cam.position = w + Vector3(-26, 4.5 - 0.0, 22)
			cam.position.y = site.floor_y(cam.position.x, cam.position.z) + 2.2
			cam.look_at(w + Vector3(0, 1, 0))
		"top":
			cam.position = Vector3(w.x, -1.5, w.z + 0.5)
			cam.look_at(w)
		_:
			cam.position = w + Vector3(34, 11, 30)
			cam.look_at(w + Vector3(0, 2, 0))
	for i in 260:
		await get_tree().process_frame
		if view == "shark" and not site.sharks.is_empty():
			var sh: Shark = site.sharks[0]
			cam.position = sh.global_position + sh.facing_dir().rotated(Vector3.UP, 1.0) * 6.5 + Vector3(0, 1.2, 0)
			cam.look_at(sh.global_position)
	print("FPS ", Engine.get_frames_per_second(), " draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	await _shoot(out_path)


func _shoot(out_path: String) -> void:
	print("shoot: waiting frames")
	for i in 30:
		await get_tree().process_frame
	print("shoot: capture")
	# Cửa sổ bị che (macOS) thì frame_post_draw có thể không bao giờ tới: ép vẽ một khung đồng bộ.
	RenderingServer.force_draw(true, 0.0)
	get_viewport().get_texture().get_image().save_png(out_path)
	print("saved ", out_path)
	get_tree().quit()


func _test(site: DiveSite) -> void:
	# 1) floor_y khớp collision.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var worst := 0.0
	var space := get_world_3d().direct_space_state
	for i in 12:
		var a := TAU * i / 12.0
		var r := 8.0 + i * 4.0
		var gx := site.position.x + cos(a) * r
		var gz := site.position.z + sin(a) * r
		var fy := site.floor_y(gx, gz)
		var q := PhysicsRayQueryParameters3D.create(Vector3(gx, 0, gz), Vector3(gx, -80, gz), 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			print("  ray miss at r=", r)
			continue
		var hy: float = (hit["position"] as Vector3).y
		# Tia có thể trúng khối xác tàu ở gần tâm; chỉ tính khi trúng đáy.
		if absf(hy - fy) < 3.0:
			worst = maxf(worst, absf(hy - fy))
	print("FLOOR worst diff=", snappedf(worst, 0.01), " outside=", site.floor_y(site.position.x + 500.0, site.position.z))
	# 2) Cá mập cắn người bơi giả.
	var dummy := Node3D.new()
	dummy.set_script(load("res://tools/dive_dummy.gd"))
	add_child(dummy)
	var sh: Shark = site.sharks[0]
	dummy.global_position = sh.global_position + sh.facing_dir() * 8.0
	site.set_target(dummy)
	var t := 0.0
	while t < 12.0 and int(dummy.get("hits")) < 2:
		await get_tree().process_frame
		t += get_process_delta_time()
	print("BITES ", dummy.get("hits"), " dmg=", dummy.get("total"), " in ", snappedf(t, 0.1), "s  shark state=", sh.state)
	# Không lặn (underwater = false) thì cá mập không săn.
	dummy.set("underwater", false)
	var before: int = dummy.get("hits")
	t = 0.0
	while t < 6.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	print("NO HUNT ON SURFACE ", int(dummy.get("hits")) == before)
	# 2b) Mục tiêu nấp sau xác tàu: cá mập phải vòng qua, không xuyên thân.
	dummy.set("underwater", true)
	# Đặt cá mập và mục tiêu hai bên mạn xác tàu (theo trục ngang của thân), cùng độ cao giữa thân.
	var bc: Vector3 = site.to_global(site.get("_box_c"))
	var yw: float = site.get("_box_yaw")
	var bh: Vector3 = site.get("_box_h")
	var ax3 := Vector3(cos(yw), 0, -sin(yw))
	sh.global_position = bc + ax3 * (bh.x + 7.0)
	dummy.global_position = bc - ax3 * (bh.x + 3.0) - Vector3(0, 0.9, 0)
	print("DETOUR setup dist=", snappedf(sh.global_position.distance_to(dummy.global_position), 0.1), " box_half=", bh.snapped(Vector3.ONE * 0.1), " target_inside=", site.wreck_push(dummy.global_position + Vector3(0, 0.9, 0), 0.0).length() > 0.0)
	sh.set("_cool", 0.0)
	sh.state = "hunt"
	var inside := 0
	var frames := 0
	var before2: int = dummy.get("hits")
	t = 0.0
	while t < 14.0 and int(dummy.get("hits")) == before2:
		await get_tree().process_frame
		t += get_process_delta_time()
		frames += 1
		if site.wreck_push(sh.global_position, 0.0).length() > 0.0:
			inside += 1
		if frames % 60 == 0:
			var via: Vector3 = site.detour_point(sh.global_position, dummy.global_position + Vector3(0, 0.9, 0))
			print("   t=", snappedf(t, 0.1), " state=", sh.state, " d=", snappedf(sh.global_position.distance_to(dummy.global_position), 0.1), " via_d=", snappedf(sh.global_position.distance_to(via), 0.1), " cool=", snappedf(float(sh.get("_cool")), 0.1), " y_sh=", snappedf(sh.global_position.y, 0.1), " y_t=", snappedf(dummy.global_position.y, 0.1), " detour_t=", snappedf(float(sh.get("_detour_t")), 0.1), " dir.to=", snappedf((sh.get("_dir") as Vector3).dot((dummy.global_position + Vector3(0, 0.9, 0) - sh.global_position).normalized()), 0.01), " loc=", Vector2((sh.global_position - bc).dot(ax3), (sh.global_position - bc).dot(Vector3(sin(yw), 0, cos(yw)))).snapped(Vector2.ONE * 0.1), " push=", snappedf(site.wreck_push(sh.global_position, 0.9).length(), 0.01))
	print("DETOUR bite=", int(dummy.get("hits")) > before2, " in ", snappedf(t, 0.1), "s  frames_inside_wreck=", inside, "/", frames)
	# Cá trong đàn: tâm vòng bơi có cắt hộp xác tàu không (kiểm trên CPU bằng cùng công thức quỹ đạo).
	var cut := 0
	for sc: FishSchool in site.schools:
		for k in 24:
			var a := TAU * k / 24.0
			var q := sc.global_position + Vector3(cos(a) * sc.radius, 0, sin(a) * sc.radius)
			if site.wreck_push(q, 0.0).length() > 0.0:
				cut += 1
	print("SCHOOL ORBIT POINTS INSIDE WRECK ", cut)
	# 3) Chém chết cá mập.
	sh.hurt(40.0, dummy, "sword")
	print("AFTER 40: alive=", sh.alive, " hp=", sh.hp, " state=", sh.state)
	sh.hurt(40.0, dummy, "sword")
	sh.hurt(40.0, dummy, "sword")
	print("AFTER 120: alive=", sh.alive, " state=", sh.state, " key=", sh.space_key(), " team=", sh.team)
	t = 0.0
	while t < 15.0 and is_instance_valid(sh):
		await get_tree().process_frame
		t += get_process_delta_time()
	print("FREED ", not is_instance_valid(sh))
	await get_tree().create_timer(0.6).timeout
	print("SHARKS LEFT ", site.sharks.size())
	# 4) Ẩn khi camera ở xa.
	get_viewport().get_camera_3d().global_position = site.position + Vector3(600, 0, 0)
	await get_tree().create_timer(0.8).timeout
	print("HIDDEN FAR ", not (site.get_node("Content") as Node3D).visible)
	print("TEST DONE")
	get_tree().quit()
