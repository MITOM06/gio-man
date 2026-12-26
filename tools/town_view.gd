extends Node3D
## Dựng riêng một (vài) thị trấn trên lục địa, không người, rồi chụp ảnh và in số mặt vẽ / tam giác / thời gian dựng.
## Nhanh hơn kịch bản "cities" nhiều vì không nạp cả thế giới. Chạy qua tools/run.sh:
##   godot res://tools/town_view.tscn -- <tiền tố ảnh> <id,id,...> [<góc chụp|all|none>[,...]]
## Góc chụp lấy từ meta "o4c_views" (towns.gd). Góc tự đặt: "tên@a:b:dy@ca:cb:cy" = nhìn vào P(a, b) cao dy từ P(ca, cb)
## cao cy trên mặt đất (P(a, b): a mét vào trong đất liền, b mét sang bên, tính từ tâm thị trấn).

func _stats(isl: Island) -> String:
	var out := ""
	for nm: String in ["TownWorks", "TownProps"]:
		var surf := 0
		var tri := 0
		for n: Node in isl.find_children(nm + "*", "MeshInstance3D", true, false):
			var me := (n as MeshInstance3D).mesh
			surf += me.get_surface_count()
			for s in me.get_surface_count():
				var arr := me.surface_get_arrays(s)
				var ix: Variant = arr[Mesh.ARRAY_INDEX]
				tri += (ix as PackedInt32Array).size() / 3 if ix != null and (ix as PackedInt32Array).size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		out += " %s: mặt vẽ=%d tam giác=%d" % [nm, surf, tri]   # no-tr
	return out


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var prefix: String = args[0]
	var ids := (args[1] as String).split(",")
	var want := (args[2] as String).split(",") if args.size() > 2 else PackedStringArray(["all"])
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
	var land := Mainland.new()
	add_child(land)
	land.setup(self)
	Island.mainland = land
	var isles: Array = []
	for d: Dictionary in land.site_defs:
		if str(d["id"]) in ids:
			var t0 := Time.get_ticks_usec()
			var isl := Island.new()
			add_child(isl)
			isl.setup(d.duplicate(true))
			print("TOWN ", d["id"], " dựng ", (Time.get_ticks_usec() - t0) / 1000, " ms, nhà=", isl.houses_built, _stats(isl))   # no-tr
			isl.apply_view_ranges()
			isles.append(isl)
	land.register_sites(isles)
	var cam := Camera3D.new()
	cam.far = 7000.0
	cam.near = 0.1
	cam.fov = 62.0
	add_child(cam)
	cam.current = true
	await get_tree().create_timer(0.3).timeout
	for isl: Island in isles:
		_walks(isl)
	if want[0] != "none":
		for isl: Island in isles:
			var fr: Dictionary = isl._special["town"]
			var c: Vector2 = fr["c"]
			var o: Vector2 = fr["out"]
			var s: Vector2 = fr["side"]
			land.prepare(isl.surface_point(c.x, c.y))
			var views: Array = []
			for vw: Array in isl.get_meta("o4c_views", []):
				if want[0] == "all" or str(vw[0]) in want:
					views.append([vw[0], vw[1], vw[2]])
			for w: String in want:
				var pt := w.split("@")
				if pt.size() == 3:
					var l := pt[1].split_floats(":")
					var e := pt[2].split_floats(":")
					var lp := c - o * l[0] + s * l[1]
					var ep := c - o * e[0] + s * e[1]
					views.append([pt[0], Vector3(ep.x, isl.height_local(ep.x, ep.y) + e[2], ep.y), Vector3(lp.x, isl.height_local(lp.x, lp.y) + l[2], lp.y)])
			for vw: Array in views:
				cam.global_position = isl.position + (vw[1] as Vector3)
				cam.look_at(isl.position + (vw[2] as Vector3))
				ocean.follow(cam.position, [])
				land.prepare(cam.global_position)
				await get_tree().create_timer(0.7).timeout
				RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image().save_png("%s%s_%s.png" % [prefix, isl.def["id"], vw[0]])
				print("SHOT ", isl.def["id"], " ", vw[0])
	Island.mainland = null
	print("TOWN VIEW OK")
	get_tree().quit()


## Đường đi qua cổng, thềm, hiên phải thông: [thị trấn, tên, a0, b0, a1, b1] theo P(a, b). Đi bằng khối con nhộng, bước lên
## tối đa 0,45 m; in đi được bao nhiêu mét và lên cao bao nhiêu (đích là cửa thì dừng ở cánh cửa là đúng).
const WALKS := [
	["kim_sa", "cổng chợ", 18.0, 0.0, 31.0, 0.0], ["kim_sa", "xuyên nhà chợ", 145.0, 1.2, 175.0, 1.2],
	["kim_sa", "cổng sân -> cửa toà thị chính (né đồng hồ mặt trời)", 182.3, -61.0, 181.3, -80.0],
	["ruong_muoi", "thềm nhà nguyện", 15.0, 18.0, 24.0, 18.0],
	["lo_gom", "thềm nhà phường hội", 4.0, 46.0, 14.0, 46.0],
	["doi_che", "cổng giữa -> cửa nhà thờ (né bể nước)", 14.0, 1.1, 37.0, 0.9], ["doi_che", "cổng bên trái", 16.0, -3.9, 26.0, -3.9],
	["doi_che", "cổng bên phải", 16.0, 3.9, 26.0, 3.9],
]


func _walks(isl: Island) -> void:
	var fr: Dictionary = isl._special["town"]
	var c: Vector2 = fr["c"]
	var o: Vector2 = fr["out"]
	var s: Vector2 = fr["side"]
	var space := get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.25
	for w: Array in WALKS:
		if str(w[0]) != str(isl.def["id"]):
			continue
		var a := c - o * float(w[2]) + s * float(w[3])
		var b := c - o * float(w[4]) + s * float(w[5])
		var y := isl.height_local(a.x, a.y)
		var y0 := y
		var n := int(a.distance_to(b) / 0.1)
		var i := 0
		var why := "tới nơi"
		while i < n:
			var p := a.lerp(b, float(i) / n)
			var top := isl.position + Vector3(p.x, y + 1.0, p.y)
			var rq := PhysicsRayQueryParameters3D.create(top, top - Vector3(0, 2.5, 0))
			var hit := space.intersect_ray(rq)
			var ny := isl.height_local(p.x, p.y)
			if not hit.is_empty():
				ny = maxf(ny, (hit["position"] as Vector3).y - isl.position.y)
			if ny - y > 0.45:
				why = "bậc cao %.2f" % (ny - y)
				break
			y = ny
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = cap
			sq.transform = Transform3D(Basis(), isl.position + Vector3(p.x, y + 0.5 + 0.625, p.y))
			var hits := space.intersect_shape(sq, 1)
			if not hits.is_empty():
				var body := hits[0]["collider"] as Node
				var at := "" if body == null else str(body.get_parent().name) + "/" + str(body.name)
				why = "chạm %s tại (%.1f, %.1f)" % [at, float(w[2]) + (float(w[4]) - float(w[2])) * i / n, float(w[3]) + (float(w[5]) - float(w[3])) * i / n]   # no-tr
				break
			i += 1
		print("WALK ", w[0], " ", w[1], ": ", snappedf(i * 0.1, 0.1), "/", snappedf(n * 0.1, 0.1), " m, lên ", snappedf(y - y0, 0.01), " m, ", why)   # no-tr


## mainland.gd báo "đã tới nơi này" cho cảnh cha; ở đây không cần làm gì.
func _discover(_isl: Island) -> void:
	pass
