extends RefCounted
## GM_SCENE=canh: chụp / đo đồ hoạ theo một danh sách lệnh (AJ1: ánh sáng, trời, biển), đủ giờ và thời tiết trong một lượt nạp.
## Chạy: GM_NOSAVE=1 GM_SCENE=canh GM_SHOT=<thư mục>/x.png GM_LENH=<file lệnh> tools/run.sh 300 <log> -w --resolution 1920x1080 --path .
## Không có GM_LENH thì chụp bộ mặc định (BO). Mỗi dòng một lệnh:
##   o <chỗ>            khoi | thap | dinh | sau | duoi | mui | boong | khoang | bai | bo | pho | hem | dao | xa | nuoc | apman (GM_SHIP=long_vuong)
##   gio <h> | troi <clear|cloudy|rain|storm|fog> | cho <giây> | chup <tên> | do <tên> (đo FPS)
##   env <thuộc tính> <giá trị> | bien <uniform> <giá trị> | bautroi <uniform> <giá trị> | gfx <GM_GFX>
##   cpu                thời gian CPU mỗi khung của trời, biển và bộ nhớ hình
##   an <chuỗi> <1|0>   ẩn / hiện mọi vật có shader (hoặc "người" = da có xương) khớp chuỗi, để biết phần nào tốn GPU
##   ngung <chuỗi> <1|0> dừng / chạy lại _process và _physics_process của node có script khớp chuỗi
##   soi <n>            in độ sáng trung bình 4x4 ô của khung hình, n lần cách nhau 0,25 giây

const BO := """
o khoi
gio 10
chup khoi_10
o thap
chup thap_10
o sau
chup sau_10
gio 13
chup sau_13
o khoi
gio 6
chup khoi_06
gio 17.67
chup khoi_1740
o thap
chup thap_1740
gio 22
chup thap_22
o khoi
chup khoi_22
gio 13
troi rain
chup khoi_mua
troi storm
chup khoi_bao
o thap
chup thap_bao
troi fog
gio 7
chup khoi_suong
troi clear
gio 10
o boong
chup boong_10
gio 17.67
chup boong_1740
gio 22
chup boong_22
gio 13
troi storm
chup boong_bao
troi clear
o khoang
chup khoang_13
o pho
chup pho_13
gio 10
chup pho_10
gio 6
chup pho_06
gio 17.67
chup pho_1740
gio 22
chup pho_22
gio 13
troi rain
chup pho_mua
troi clear
gio 10
o hem
chup hem_10
o bai
chup bai_10
gio 17.67
chup bai_1740
gio 10
o bo
chup bo_10
o dao
chup dao_10
o xa
chup xa_10
o nuoc
chup nuoc_10
"""

static var w: Node
static var cam: Camera3D
static var spot := ""


static func _wait(s: float) -> void:
	await w.get_tree().create_timer(s).timeout


static func run(world: Node) -> void:
	w = world
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for k: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(k, 1e9)
	w.call("_test_ship")
	await _wait(0.5)
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	(w.get("weather") as Node).set("forced", true)
	_weather("clear")
	(w.get("daynight") as Node).call("set_hour", 10.0)
	(w.get("hud") as CanvasLayer).visible = false
	cam = Camera3D.new()
	cam.far = 7000.0
	cam.near = 0.2
	cam.fov = 60.0
	w.add_child(cam)
	var src := BO
	var f := OS.get_environment("GM_LENH")
	if f != "":
		src = FileAccess.get_file_as_string(f)
	for line: String in src.split("\n", false):
		var a := line.strip_edges().split(" ", false)
		if a.is_empty() or a[0].begins_with("#"):
			continue
		await _do(a)
	print("CANH OK")
	w.get_tree().quit()


static func _weather(s: String) -> void:
	(w.get("weather") as Node).call("set_state", s, true)


static func _do(a: PackedStringArray) -> void:
	match a[0]:
		"o":
			spot = a[1]
			await _go(spot)
		"gio":
			(w.get("daynight") as Node).call("set_hour", float(a[1]))
			await _wait(0.6)
			_aim()
		"troi":
			_weather(a[1])
			await _wait(1.0)
		"cho":
			await _wait(float(a[1]))
		"chup":
			await _wait(0.5)
			_aim()
			await _wait(0.4)
			await w.call("_shot", a[1])
		"do":
			await _wait(0.5)
			_aim()
			print("CANH do ", a[1], " ", await w.call("_measure"))
		"env":
			(w.get("_env") as Environment).set(a[1], str_to_var(" ".join(a.slice(2))))
		"bien", "bautroi":
			var v: Variant = str_to_var(" ".join(a.slice(2)))
			if a[0] == "bautroi":
				((w.get("_env") as Environment).sky.sky_material as ShaderMaterial).set_shader_parameter(a[1], v)
			else:
				var oc: Ocean = w.get("ocean")
				oc.mat.set_shader_parameter(a[1], v)
		"gfx":
			OS.set_environment("GM_GFX", a[1] if a.size() > 1 else "")
			Settings.apply()
			await _wait(0.6)
		"muc":
			Settings.quality = int(a[1])
			Settings.apply()
			await _wait(0.6)
		"tat":       # ngừng phần compute để đo giá: tat troi 1 | tat song 1 | tat bien 1 (ẩn mặt biển)
			if a[1] == "troi":
				(w.get("atmos") as Atmos).frozen = a[2] == "1"
			elif a[1] == "song":
				(w.get("ocean") as Ocean).fft.frozen = a[2] == "1"
			else:
				(w.get("ocean") as Ocean).visible = a[2] != "1"
		"cpu":       # thời gian CPU của phần trời, biển mỗi khung (micro giây)
			var am: Atmos = w.get("atmos")
			var oc: Ocean = w.get("ocean")
			var f := {"troi": func() -> void: am.update(0.016), "bien": func() -> void: oc.follow(cam.global_position, [w.get("player_ship")]),
				"ngay_dem": func() -> void: (w.get("daynight") as Node).call("_apply", 0.016), "song_100": func() -> void:
					for i in 100:
						Waves.height(i * 3.0, 5.0)}
			for k2: String in f:
				var c0 := Time.get_ticks_usec()
				for i in 200:
					(f[k2] as Callable).call()
				print("CANH cpu ", k2, " ", (Time.get_ticks_usec() - c0) / 200, " us")
			var c1 := Time.get_ticks_usec()
			var o2 := Ocean.new()
			w.add_child(o2)
			var c2 := Time.get_ticks_usec()
			var a2 := Atmos.new()
			w.add_child(a2)
			a2.build()
			print("CANH cpu dung_canh bien=", (c2 - c1) / 1000, " ms troi=", (Time.get_ticks_usec() - c2) / 1000, " ms")
			o2.queue_free()
			a2.queue_free()
			print("CANH bo_nho hinh=", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), " MB")
		"vatly":     # bước vật lý tốn ở đâu: bấm giờ từng nhóm node, thêm giá từng hàm của người đang đánh (micro giây / người)
			await _physics_cost()
		"goi":       # gọi hàm của daynight / weather / ocean: goi daynight ten_ham
			(w.get(a[1]) as Node).call(a[2])
		"nhay":
			# Nhảy đêm -> ngày n lần, đo sau bao lâu bóng đổ trong phố (góc dưới trái khung) có ánh trời trở lại.
			var dn: Node = w.get("daynight")
			for i in int(a[1]):
				dn.call("set_hour", 22.0)
				await _wait(randf_range(0.1, 2.5))
				dn.call("set_hour", 10.0)
				var t0 := Time.get_ticks_msec()
				var fr := Engine.get_process_frames()
				var trace := ""
				for k in 14:
					await _wait([0.02, 0.05, 0.05, 0.1, 0.1, 0.2, 0.3, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5][k])
					await RenderingServer.frame_post_draw
					var im := w.get_viewport().get_texture().get_image()
					var sz := im.get_size()
					var c := im.get_region(Rect2i(int(sz.x * 0.05), int(sz.y * 0.88), int(sz.x * 0.09), int(sz.y * 0.08)))
					c.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
					trace += "%d:%.3f " % [Time.get_ticks_msec() - t0, c.get_pixel(0, 0).get_luminance()]
				print("NHAY ", i, " khung=", Engine.get_process_frames() - fr, " ", trace)
		"an":
			var n := 0
			for g: GeometryInstance3D in w.find_children("*", "GeometryInstance3D", true, false):
				if _has_shader(g, a[1]):
					g.layers = 0 if a[2] == "1" else 1
					n += 1
			print("CANH an ", a[1], " ", n, " vật")
			await _wait(0.4)
		"ngung":
			var m := 0
			for q: Node in w.find_children("*", "Node", true, false):
				var sc := q.get_script() as Script
				if sc != null and a[1] in sc.resource_path:
					q.set_process(a[2] != "1")
					q.set_physics_process(a[2] != "1")
					m += 1
			print("CANH ngung ", a[1], " ", m, " node")
			await _wait(0.4)
		"soi":
			for i in int(a[1]):
				await _wait(0.25)
				await RenderingServer.frame_post_draw
				var img := w.get_viewport().get_texture().get_image()
				img.resize(6, 4, Image.INTERPOLATE_TRILINEAR)
				var s := ""
				for y in 4:
					for x in 6:
						s += "%.3f " % img.get_pixel(x, y).srgb_to_linear().get_luminance()
					s += "| "
				print("SOI ", i, " ", s)


static func _has_shader(g: GeometryInstance3D, key: String) -> bool:
	var mi := g as MeshInstance3D
	if key == "nguoi":
		return mi != null and mi.skin != null
	var mesh: Mesh = mi.mesh if mi != null else null
	if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
	if mesh == null:
		return false
	for i in mesh.get_surface_count():
		var mt: Material = g.material_override
		if mt == null and mi != null:
			mt = mi.get_active_material(i)
		elif mt == null:
			mt = mesh.surface_get_material(i)
		var sm := mt as ShaderMaterial
		if sm != null and sm.shader != null and key in sm.shader.resource_path or sm == null and key == "chuan":
			return true
	return false


## Đặt nhân vật / tàu vào chỗ cần chụp (nạp thế giới quanh đó), rồi đặt máy quay.
static func _go(s: String) -> void:
	var ship: Ship = w.get("player_ship")
	var ch: PlayerCharacter = w.get("character")
	match s:
		"khoi", "thap", "dinh", "sau", "boong", "duoi", "mui":
			w.call("_enter_sail")
			ship.global_position = Vector3(600, 0, -1200)
			ship.rotation.y = 0.6
			ship.anchored = s != "sau"
			ship.sail_level = 2
			ship.sail_target = 2
			if s != "sau":
				ship.speed = 0.0
			cam.current = true
			await _wait(8.0 if s == "sau" else 1.5)
		"khoang":
			w.call("_enter_sail")
			ship.global_position = Vector3(600, 0, -1200)
			ship.anchored = true
			ship.speed = 0.0
			cam.current = false
			var p := ship.prof
			w.call("_enter_deck", ShipLayout.gangway(p, 1.0), 0.0)
			await _wait(0.5)
			ch.level = "hold"
			ch.local = Vector3(0, float(p.hold_y) if "hold_y" in p else 0.4, 1.0)
			ch.camera.current = true
			await _wait(1.5)
		"apman":     # như kịch bản fps: hai tàu lớn áp mạn, cả trăm người đánh nhau; nhìn bằng máy quay của người chơi
			w.call("_enter_sail")
			ship.global_position = Vector3(600, 0, -1200)
			ship.rotation.y = 0.0
			ship.anchored = false
			var foe: Ship = w.call("spawn_boss", "suong_ma")
			_weather("clear")
			foe.global_position = ship.global_position + Vector3(ship.half_beam + foe.half_beam + 6.0, 0, 0)
			foe.rotation.y = ship.rotation.y
			foe.hp = foe.max_hp * 0.3
			await _wait(1.0)
			var opt: Ship = w.call("_find_board_target")
			if opt != null:
				w.call("_start_boarding", opt)
			cam.current = false
			ch.camera.current = true
			await _wait(6.0)
		"pho", "hem":
			var isl: Island = (w.get("islands") as Array)[0]
			w.call("_do_land", {"type": "port", "island": isl})
			await _wait(3.0)
			var tc := isl.surface_point(isl.town_center.x, isl.town_center.y)
			var sd := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
			ch.place(tc + sd * 26.0 + Vector3(0, 0.4, 0), atan2(sd.x, sd.z))
			cam.current = true
			await _wait(3.0)
		"bai", "bo", "dao", "xa":
			var isl2: Island = (w.get("islands") as Array)[4]
			if ch.level != "land":
				w.call("_do_land", {"type": "port", "island": (w.get("islands") as Array)[0]})
				await _wait(1.0)
			var od := Vector3(cos(0.7), 0, sin(0.7))
			var at := isl2.position + od * (isl2.extent(Vector2(od.x, od.z)) - 14.0)
			at.y = float(w.call("terrain_height", at))
			ch.place(at + Vector3(0, 0.5, 0), 0.0)
			cam.current = true
			await _wait(4.0)
		"nuoc":
			var dv: Dictionary = w.get("DIVE_SITES")[0]
			ship.global_position = Vector3(float(dv["x"]) + 26.0, 0, float(dv["z"]) - 20.0)
			ship.anchored = true
			var q := Vector3(float(dv["x"]), -9.0, float(dv["z"]) + 16.0)
			ch.enter_water(q, 0.0)
			ch.global_position = q
			ch.breath = 1.0
			cam.current = true
			await _wait(5.0)
	_aim()


static func _aim() -> void:
	var ship: Ship = w.get("player_ship")
	var ch: PlayerCharacter = w.get("character")
	var L := ship.half_len
	var B := ship.half_beam
	var on_ship := func(off: Vector3, aim: Vector3) -> void:
		cam.global_position = ship.global_position + ship.global_transform.basis * off
		cam.look_at(ship.global_position + ship.global_transform.basis * aim)
	match spot:
		"khoi":
			on_ship.call(Vector3(B + 34.0, 11.0, 30.0), Vector3(0, 7.0, -6.0))
		"thap":
			# Nhìn là là mặt nước như người bơi / ngồi xuồng.
			on_ship.call(Vector3(-B - 26.0, 2.6, 24.0), Vector3(0, 5.0, -20.0))
		"dinh":
			on_ship.call(Vector3(0.0, 24.0, 4.0), Vector3(0, 6.0, -90.0))
		"sau":
			on_ship.call(Vector3(14.0, 26.0, L + 40.0), Vector3(0, 0.0, L * 0.2))
		"duoi":
			# Sát đuôi / mũi, nhìn chéo xuống mép nước (tàu đang neo).
			on_ship.call(Vector3(B + 9.0, 7.0, L + 9.0), Vector3(0, 0.0, L * 0.72))
		"mui":
			on_ship.call(Vector3(B + 9.0, 7.0, -L - 9.0), Vector3(0, 0.0, -L * 0.72))
		"boong":
			on_ship.call(Vector3(1.6, ship.prof.F + 2.4, L * 0.35), Vector3(-0.6, ship.prof.F + 0.4, -L * 0.4))
		"pho":
			var isl: Island = (w.get("islands") as Array)[0]
			var tc := isl.surface_point(isl.town_center.x, isl.town_center.y)
			var sd := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
			cam.global_position = tc + sd * 34.0 + Vector3(0, 6.0, 0)
			cam.look_at(tc + Vector3(0, 1.5, 0))
		"hem":
			var isl3: Island = (w.get("islands") as Array)[0]
			var tc3 := isl3.surface_point(isl3.town_center.x, isl3.town_center.y)
			var sd3 := Vector3(isl3.port_dir.x, 0, isl3.port_dir.y)
			cam.global_position = tc3 - sd3 * 6.0 + Vector3(0, 1.8, 0)
			cam.look_at(tc3 + sd3 * 40.0 + Vector3(0, 2.5, 0))
		"bai", "bo", "dao", "xa":
			var isl2: Island = (w.get("islands") as Array)[4]
			var od := Vector3(cos(0.7), 0, sin(0.7))
			var side := Vector3(-od.z, 0, od.x)
			var e := isl2.extent(Vector2(od.x, od.z))
			var rim := isl2.position + od * e
			if spot == "bai":
				cam.global_position = rim - od * 10.0 + Vector3(0, float(w.call("terrain_height", rim - od * 10.0)) + 1.8, 0)
				cam.look_at(rim + side * 26.0 + od * 12.0 + Vector3(0, 0.4, 0))
			elif spot == "bo":
				cam.global_position = rim + od * 18.0 + Vector3(0, 24.0, 0) - side * 30.0
				cam.look_at(rim + side * 14.0 - od * 2.0)
			elif spot == "xa":
				cam.global_position = isl2.position + od * (e + 140.0) + Vector3(0, 14.0, 0)
				cam.look_at(isl2.position + Vector3(0, 14.0, 0))
			else:
				var c := isl2.position + od * e * 0.55
				cam.global_position = c + Vector3(0, float(w.call("terrain_height", c)) + 2.4, 0)
				cam.look_at(isl2.position + Vector3(0, float(w.call("terrain_height", isl2.position)) + 4.0, 0))
		"nuoc":
			cam.global_position = ch.global_position + Vector3(0, 1.0, 5.0)
			cam.look_at(ch.global_position + Vector3(0, 1.6, -14.0))


static func _physics_cost() -> void:
	var men: Array[Fighter] = []
	var st := {}
	for f_v: Variant in w.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter:
			men.append(f_v)
			var k := (str(f_v.state) if f_v.alive else "chet") + ("" if f_v.visible else "_an")
			st[k] = int(st.get(k, 0)) + 1
	print("CANH vatly nguoi=", men.size(), " ", st)
	# Mọi node đang chạy _physics_process, gom theo script.
	var groups := {}
	for n: Node in w.get_tree().root.find_children("*", "", true, false):
		if n.is_physics_processing() and n.get_script() != null:
			var k2 := str((n.get_script() as Script).resource_path.get_file())
			(groups.get_or_add(k2, []) as Array).append(n)
	print("CANH vatly vat_dong=%d cap_cham=%d" % [Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)])
	# Tắt bước vật lý tự động, tự gọi từng node và bấm giờ: số của Godot (TIME_PHYSICS_PROCESS) là mức cao nhất trong giây, không phải trung bình.
	_phys_on(groups, false)
	var sum := {}
	var top := {}
	var worst := 0.0
	var all := 0.0
	const STEPS := 240
	for i in STEPS:
		await w.get_tree().physics_frame
		var step := 0.0
		for g: String in groups:
			var t0 := Time.get_ticks_usec()
			for n_v: Variant in groups[g]:
				if is_instance_valid(n_v) and (n_v as Node).is_inside_tree():
					(n_v as Node).call("_physics_process", 1.0 / 60.0)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			sum[g] = float(sum.get(g, 0.0)) + ms
			top[g] = maxf(float(top.get(g, 0.0)), ms)
			step += ms
		all += step
		worst = maxf(worst, step)
	print("CANH vatly tong=%.2f ms (cao nhat %.2f)" % [all / STEPS, worst])
	for g: String in groups:
		if float(sum[g]) / STEPS > 0.02 or float(top[g]) > 1.0:
			print("CANH vatly %s x%d=%.2f ms (cao nhat %.2f)" % [g, (groups[g] as Array).size(), float(sum[g]) / STEPS, float(top[g])])
	_phys_on(groups, true)
	for fn: String in ["_keep_apart", "_separate", "_combat", "_foes", "_physics_process"]:
		var t := 0
		var c := 0
		for f: Fighter in men:
			if not is_instance_valid(f) or not f.alive or f.state != "combat":
				continue
			var t0 := Time.get_ticks_usec()
			for i in 20:
				if fn == "_foes":
					f.call(fn)
				else:
					f.call(fn, 0.0)
			t += Time.get_ticks_usec() - t0
			c += 20
		print("CANH vatly ham %s=%.1f us (%d nguoi)" % [fn, float(t) / maxi(c, 1), c / 20])


static func _phys_on(groups: Dictionary, on: bool) -> void:
	for g: String in groups:
		for n_v: Variant in groups[g]:
			if is_instance_valid(n_v):
				(n_v as Node).set_physics_process(on)
