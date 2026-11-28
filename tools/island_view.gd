extends Node3D
## Dựng một đảo (không NPC) và chụp ảnh để kiểm tra.
## Chạy: godot res://tools/island_view.tscn -- <png> <id đảo | all | houses> <town|camp|camp2|tower|aerial|bush|market>

const ISLANDS := [
	{"id": "binh_minh", "name": "Đảo Bình Minh", "x": -150.0, "z": 350.0, "r": 300.0, "h": 42.0, "seed": 11, "port": "Cảng Bình Minh", "port_angle": -67.0, "chests": 0},
	{"id": "san_ho", "name": "Đảo San Hô", "x": 1500.0, "z": -900.0, "r": 260.0, "h": 58.0, "seed": 23, "port": "Bến San Hô", "port_angle": 149.0, "chests": 1},
	{"id": "ca_voi", "name": "Đảo Cá Voi", "x": -1700.0, "z": -1200.0, "r": 340.0, "h": 78.0, "seed": 37, "port": "Vịnh Cá Voi", "port_angle": 35.0, "chests": 1},
	{"id": "rua", "name": "Đảo Rùa", "x": 950.0, "z": 1500.0, "r": 180.0, "h": 30.0, "seed": 41, "chests": 2},
	{"id": "suong_mu", "name": "Đảo Sương Mù", "x": -1350.0, "z": 1550.0, "r": 230.0, "h": 55.0, "seed": 53, "chests": 2},
	{"id": "dau_lau", "name": "Đảo Đầu Lâu", "x": 250.0, "z": -1900.0, "r": 170.0, "h": 36.0, "seed": 67, "chests": 2, "chest_mult": 1.3},
	{"id": "nui_lua", "name": "Đảo Núi Lửa", "x": 2350.0, "z": 700.0, "r": 210.0, "h": 72.0, "seed": 79, "chests": 3, "chest_mult": 1.8},
	{"id": "cat_trang", "name": "Bãi Cát Trắng", "x": -2450.0, "z": 250.0, "r": 150.0, "h": 22.0, "seed": 83, "chests": 2},
]


func _count(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += _count(ch)
	return c


func _person(pos: Vector3) -> void:
	# Hình nộm cao 1,83 m để so tỉ lệ.
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.25
	cm.height = 1.83
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.2, 0.2)
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.915, 0)
	add_child(mi)


var _checks: Array = []


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


## Kiểm tra collision đặt qua PhysicsServer có hoạt động và trả về đúng đảo làm collider.
func _physics_check() -> void:
	for isl: Island in _checks:
		for tw: Dictionary in isl.towers:
			var top: Vector3 = tw["top"]
			var hit := _ray(top + Vector3(0, 2.5, 0), top - Vector3(0, 3, 0))
			print("CHECK tower platform: hit=", not hit.is_empty(), " dy=", snappedf(float(hit.get("position", Vector3.ZERO).y) - top.y, 0.01), " collider_is_island=", hit.get("collider") == isl)
		for camp: Dictionary in isl.camps:
			var cp: Vector3 = camp["pos"]
			var gd: Vector3 = camp["gate_dir"]
			var sd := Vector3(-gd.z, 0, gd.x)
			var h1 := _ray(cp + Vector3(0, 1.2, 0), cp + sd * 20.0 + Vector3(0, 1.2, 0))
			var h2 := _ray(cp + gd * 3.0 + Vector3(0, 1.2, 0), cp + gd * 20.0 + Vector3(0, 1.2, 0))
			print("CHECK camp ", camp["name"], ": side wall dist=", snappedf(cp.distance_to(h1.get("position", cp)), 0.1), " gate open=", h2.is_empty() or cp.distance_to(h2["position"]) > 15.0, " guards=", (camp["guards"] as Array).size())
		if isl.has_port:
			var tc := isl.surface_point(isl.town_center.x, isl.town_center.y)
			var o := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
			var h3 := _ray(tc + Vector3(0, 1.5, 0), tc - o * 60.0 + Vector3(0, 1.5, 0))
			print("CHECK town: tavern wall dist from plaza=", snappedf(tc.distance_to(h3.get("position", tc)), 0.1))


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path: String = args[0] if args.size() > 0 else "user://island.png"
	var id: String = args[1] if args.size() > 1 else "binh_minh"
	var view: String = args[2] if args.size() > 2 else "town"
	Island.spawn_npcs = false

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
	sun.rotation_degrees = Vector3(-46.0, 38.0, 0.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 380.0
	add_child(sun)
	var ocean := Ocean.new()
	add_child(ocean)
	var cam := Camera3D.new()
	cam.far = 7000.0
	cam.fov = 60.0
	add_child(cam)
	var eye := Vector3(0, 30, 60)
	var look := Vector3.ZERO

	if id == "houses":
		var defs := [[4, 4, 1, false, 7], [4, 6, 1, false, 4], [4, 8, 1, true, 1], [6, 6, 2, false, 3], [6, 8, 2, true, 0], [4, 6, 2, false, 8]]
		var x := 0.0
		for d: Array in defs:
			var mi := MeshInstance3D.new()
			mi.mesh = Island.house_mesh(d[0], d[1], d[2], d[3], d[4])
			x += float(d[0]) * 0.5 + 2.5
			mi.position = Vector3(x, 1.0, 0)
			if view == "back":
				mi.rotation.y = PI * 0.75
			else:
				mi.rotation.y = -0.5
			add_child(mi)
			_person(Vector3(x + 0.5, 1.0, float(d[1]) * 0.5 + 2.0))
			x += float(d[0]) * 0.5 + 2.5
		var ground := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(200, 200)
		ground.mesh = pm
		ground.position.y = 1.0
		add_child(ground)
		look = Vector3(x * 0.5, 4.0, 0)
		eye = look + Vector3(0, 6.0, 30.0)
	elif id == "props":
		# Bày các đạo cụ cạnh nhau để soi chất liệu.
		var names := ["barrel", "crate", "crate-bottles", "chest", "cannon", "cannon-mobile", "bottle-large", "boat-row-small", "flag-pirate", "flag"]
		var x2 := 0.0
		for nm: String in names:
			var n := Island.kit(nm)
			n.position = Vector3(x2, 1.0, 0)
			n.rotation.y = -0.6
			add_child(n)
			x2 += 2.6 if not nm.begins_with("boat") else 4.0
		var sv := ["campfire-pit", "tent-canvas", "fence-fortified", "workbench", "structure-canvas", "bedroll"]
		var xs := 0.0
		for nm2: String in sv:
			var path2 := Island.SURVIVAL + nm2 + ".glb"
			if ResourceLoader.exists(path2):
				var n2: Node3D = Island.scene(path2).instantiate()
				n2.position = Vector3(xs, 1.0, -5.0)
				n2.scale = Vector3.ONE * 2.0
				add_child(n2)
			xs += 3.5
		var natv := ["tree_palmTall", "tree_oak", "rock_largeA", "rock_tallB", "plant_bushLarge", "tree_default_dark", "stump_old", "tent_detailedOpen"]
		var xn := 0.0
		for nm3: String in natv:
			var mi3 := MeshInstance3D.new()
			mi3.mesh = Island._merged(Island.NATURE + nm3 + ".glb")
			mi3.position = Vector3(xn, 1.0, -11.0)
			mi3.scale = Vector3.ONE * 3.0
			add_child(mi3)
			xn += 4.5
		var ground2 := MeshInstance3D.new()
		var pm2 := PlaneMesh.new()
		pm2.size = Vector2(200, 200)
		ground2.mesh = pm2
		ground2.material_override = Island._mat(Color(0.80, 0.72, 0.55))
		ground2.position.y = 1.0
		add_child(ground2)
		look = Vector3(11.0, 1.8, -4.0)
		eye = look + Vector3(2.0, 6.0, 15.0)
	else:
		var t0 := Time.get_ticks_msec()
		var isl: Island = null
		for d: Dictionary in ISLANDS:
			if id != "all" and d["id"] != id:
				continue
			var t1 := Time.get_ticks_msec()
			var i2 := Island.new()
			add_child(i2)
			i2.setup(d.duplicate())
			print("%-10s %4d ms  nodes=%d  camps=%d towers=%d bushes=%d chests=%d houses=%s" % [d["id"], Time.get_ticks_msec() - t1, _count(i2), i2.camps.size(), i2.towers.size(), i2.bushes.size(), i2.chests.size(), str(i2.houses_built)])
			_checks.append(i2)
			if isl == null:
				isl = i2
		print("TOTAL BUILD ms ", Time.get_ticks_msec() - t0)
		var c := isl.position
		match view:
			"town":
				var tc := isl.surface_point(isl.town_center.x, isl.town_center.y)
				var o := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
				var s := Vector3(-o.z, 0, o.x)
				look = tc + Vector3(0, 3, 0) - o * 10.0
				eye = tc + o * 34.0 + s * 10.0 + Vector3(0, 13, 0)
				_person(tc + o * 12.0)
			"street":
				var tc2 := isl.surface_point(isl.town_center.x, isl.town_center.y)
				var o2 := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
				look = tc2 - o2 * 30.0 + Vector3(0, 3.5, 0)
				eye = tc2 + o2 * 15.0 + Vector3(1.0, 1.9, 0)
				_person(tc2 + o2 * 9.0 + Vector3(1.5, 0, 0))
			"market":
				var tc3 := isl.surface_point(isl.town_center.x, isl.town_center.y)
				var o3 := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
				var s3 := Vector3(-o3.z, 0, o3.x)
				look = tc3 + Vector3(0, 1.5, 0)
				eye = tc3 + o3 * 4.0 - s3 * 15.0 + Vector3(0, 5.0, 0)
				_person(tc3 + o3 * 3.0)
			"camp", "camp2":
				var camp: Dictionary = isl.camps[1 if view == "camp2" and isl.camps.size() > 1 else 0]
				var cp: Vector3 = camp["pos"]
				var gd: Vector3 = camp["gate_dir"]
				look = cp + Vector3(0, 1.5, 0)
				eye = cp + gd * 30.0 + Vector3(-gd.z, 0, gd.x) * 12.0 + Vector3(0, 12, 0)
				for g: Vector3 in camp["guards"]:
					_person(g)
			"bush":
				var camp2: Dictionary = isl.camps[0]
				var b: Dictionary = isl.bushes[0]
				var bp: Vector3 = b["pos"]
				var cp2: Vector3 = camp2["pos"]
				var dir := (bp - cp2).normalized()
				look = bp + Vector3(0, 0.8, 0)
				eye = bp + dir * 7.0 + Vector3(0, 2.2, 0)
				_person(bp)
			"tower":
				var tw: Dictionary = isl.towers[0]
				var base: Vector3 = tw["base"]
				var top: Vector3 = tw["top"]
				var dir2 := (base - top)
				dir2.y = 0
				dir2 = dir2.normalized()
				look = (base + top) * 0.5
				eye = base + dir2 * 14.0 + Vector3(-dir2.z, 0, dir2.x) * 9.0 + Vector3(0, 6, 0)
				_person(base)
				_person(top)
			"pier":
				var o5 := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
				var s5 := Vector3(-o5.z, 0, o5.x)
				var pe: Vector3 = isl.pier_end
				look = pe - o5 * 18.0 + Vector3(0, 1.0, 0)
				eye = pe - o5 * 6.0 + s5 * 9.0 + Vector3(0, 4.5, 0)
			"fort":
				var tc4 := isl.surface_point(isl.town_center.x, isl.town_center.y)
				var o4 := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
				var s4 := Vector3(-o4.z, 0, o4.x)
				var fp := tc4 + s4 * 50.0 + o4 * 22.0
				look = fp + Vector3(0, 7, 0)
				eye = fp - s4 * 22.0 + o4 * 10.0 + Vector3(0, 5, 0)
				_person(fp - s4 * 5.0)
			"towertop":
				var tw2: Dictionary = isl.towers[0]
				var top2: Vector3 = tw2["top"]
				var b2: Vector3 = tw2["base"]
				var away := (top2 - b2)
				away.y = 0
				away = away.normalized()
				eye = top2 + Vector3(0, 1.7, 0) - away * 0.3
				look = top2 + away * 60.0 + Vector3(0, -12.0, 0)
			_:
				look = c + Vector3(0, 10, 0)
				eye = c + Vector3(isl.radius * 0.9, isl.radius * 0.95, isl.radius * 0.9)
	cam.position = eye
	cam.look_at(look)
	cam.current = true
	ocean.follow(cam.position, [])
	for i in 20:
		await get_tree().process_frame
	await get_tree().create_timer(2.5).timeout
	_physics_check()
	print("FPS ", Engine.get_frames_per_second())
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_path)
	print("saved ", out_path)
	get_tree().quit()
