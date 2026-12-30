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
##   xen <món> <lượt> <giây>  bật / tắt xen kẽ một món rồi in chênh lệch ms từng lượt. Trận đánh nhẹ dần theo thời gian nên đo
##                      trước rồi tắt sau là sai (28/12: tưởng cá mập tốn 3,7 ms, đo xen kẽ thì 0,3). Món: ssao, msaa2, bong_mem, glow,
##                      nguoi, nguoi_than, an_<script>, tau_<bộ phận,...>, cpuhat, denxa...
##   dong <giây>        từng giây: trung vị, p95, khung nặng nhất, số người dò đường (GM_DONG=1: đo ngay lúc vừa áp mạn)
##   moikhung | ham | vatly | linh <giây>   giá _process theo script | hàm của world | bước vật lý | lính theo việc đang làm
##   quandich           giá dựng thuyền đoàn các phe: dồn một khung và dựng dần (scripts/crew_prep.gd)
##   sinhtau            giá từng khúc của việc sinh một tàu địch
##   bam [luong]        băm mọi bộ đồ đeo để so hai bản mã, hoặc so tính ngay với tính ở luồng phụ
##   doduong | motau    giá DeckSearch | các lưới của tàu xếp theo số tam giác
##   matna              hình khoét nước khỏi lòng tàu có khớp vỏ thật của mọi cỡ tàu không, tính hết bao lâu
##   quet <tên> <tầng> [ngẩng độ]   quét 20 góc nhìn trong một tầng tàu, ghép một ảnh
##   sohien <tên>       người đứng yên dưới hầm bị ẩn có nhận ra được từ góc này không
##   bang               bảng cảng, hải đồ đang mở có tự đổi khi mất người, sang ngày không
##   dapsong <tên> [tầng]   cho sóng đập mạn tàu đang chạy, chụp trong khoang ngay sau đó
##   demhong <tên> <giây> | lotvao   đếm nước hồng lọt vào lòng tàu | liệt kê vật ngoài tàu cắt vào lòng tàu
##   nuochong <1|2|0>   tô mặt biển (2: chỉ phần nằm trong thân tàu) màu hồng: thấy ngay chỗ nước lọt vào lòng tàu (trong <tầng> mieng = nhìn xuống miệng hầm)
##   cap | chay <m/s> | trong <tầng> <t> <hướng độ> <ngẩng độ>   neo ở cảng | chạy ngoài khơi | đứng trong lòng tàu mà nhìn
##   quanso | demquan <giây>   số trạm mỗi loại tàu | từng giây mỗi bên có bao nhiêu người trên boong, dưới hầm, trên chòi
##                      (xen duoiham: ẩn người dưới hầm; xen quan<N>: mỗi bên chỉ còn N người trên boong)
##   kiem <n>          n thứ nhiều tam giác nhất trong khung nhìn | o dinhthu, dinhthu_san; xen che | bong | ngoai<m> (AS3)
##   soi <n>            in độ sáng trung bình 4x4 ô của khung hình, n lần cách nhau 0,25 giây

static var manor_at := Vector3.ZERO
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
			if a[1] == "che":      # tat che 1: bỏ che khuất
				w.get_viewport().use_occlusion_culling = a[2] != "1"
			elif a[1] == "troi":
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
		"ham":       # từng hàm trong world._process tốn bao nhiêu micro giây
			var res := {}
			var c3: Camera3D = w.get_viewport().get_camera_3d()
			var calls := {"_tick_humans": [0.0], "_update_human_lod": [1.0], "_update_enemies": [0.0], "_update_enemy_crews": [0.0], "_update_muskets": [0.0], "_update_boarding": [0.0],
				"_update_camera": [], "_update_presence": [], "_update_room": [], "_update_sites": [0.0], "_update_foot": [], "_update_flotsam": [0.0], "_update_sea_hazards": [0.0],
				"_update_underwater": [0.0, c3], "_update_wanted": [0.0], "_update_gun": [0.0], "_update_stern": [], "_update_swivel": [], "_update_barrels": [0.0], "_update_ammo": [], "_update_loot": [0.0],
				"_update_spy": [], "_update_fleet": [0.0], "_update_foe_grapple": [0.0], "_update_kegs": []}
			for fn: String in calls:
				var h0 := Time.get_ticks_usec()
				for i in 40:
					w.callv(fn, calls[fn])
				res[fn] = (Time.get_ticks_usec() - h0) / 40.0
			var h1 := Time.get_ticks_usec()
			for i in 40:
				(w.get("ocean") as Ocean).follow(c3.global_position, [w.get("player_ship")] + (w.get("enemies") as Array))
			res["ocean.follow"] = (Time.get_ticks_usec() - h1) / 40.0
			h1 = Time.get_ticks_usec()
			for i in 40:
				(w.get("hud") as Node).call("update_foot", w.get("character"), true)
			res["hud.update_foot"] = (Time.get_ticks_usec() - h1) / 40.0
			var ks := res.keys()
			ks.sort_custom(func(x: String, y: String) -> bool: return res[x] > res[y])
			for k3: String in ks.slice(0, 12):
				print("CANH ham ", k3, " ", roundi(res[k3]), " us")
			print("CANH ham so nguoi trong nhom humans=", w.get_tree().get_nodes_in_group("humans").size())
		"dong":      # diễn biến từng giây: trung vị, p95, số bước vật lý, hạt đang bay, đường đang dò
			for sec in int(a[1]):
				var ms: Array[float] = []
				var t1 := Time.get_ticks_usec()
				var last := t1
				var ph := Engine.get_physics_frames()
				while Time.get_ticks_usec() - t1 < 1000000:
					await w.get_tree().process_frame
					var now := Time.get_ticks_usec()
					ms.append((now - last) / 1000.0)
					last = now
				ms.sort()
				var st := {}
				var search := 0
				var moving := 0
				for f_v: Variant in w.get("combatants"):
					if is_instance_valid(f_v) and f_v is Fighter:
						st[str(f_v.state)] = int(st.get(str(f_v.state), 0)) + 1
						search += 1 if f_v._way != null else 0
						moving += 1 if (f_v as Fighter).human.anim.active else 0
				var puffs := 0
				for g2: Node in w.find_children("*", "GPUParticles3D", true, false):
					puffs += 1 if (g2 as GPUParticles3D).emitting else 0
				for g3: Node in w.find_children("*", "CPUParticles3D", true, false):
					puffs += 1 if (g3 as CPUParticles3D).emitting else 0
				var lamp := 0
				for g4: Node in w.find_children("*", "OmniLight3D", true, false):
					lamp += 1 if (g4 as Light3D).is_visible_in_tree() else 0
				print("CANH dong %d p50=%.1f p95=%.1f max=%.1f vatly=%d hat=%d den=%d do_duong=%d anim=%d prim=%dk draw=%d %s" % [sec, ms[ms.size() / 2], ms[int(ms.size() * 0.95)], ms[-1],
					Engine.get_physics_frames() - ph, puffs, lamp, search, moving, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), st])
		"doduong":   # giá từng phần của DeckSearch trên tàu người chơi
			var sh: Ship = w.get("player_ship")
			var t2 := Time.get_ticks_usec()
			for i in 50:
				DeckSearch._memo_of(sh)
			print("CANH doduong memo_of ", (Time.get_ticks_usec() - t2) / 50.0, " us  vat_can=", sh.obstacles.size())
			var st0: Array = Crew.stations(sh).filter(func(q4: Dictionary) -> bool: return int(q4.level) == 0)
			t2 = Time.get_ticks_usec()
			for i in 50:
				DeckSearch.new(sh, st0[i % st0.size()].pos, st0[(i * 7 + 3) % st0.size()].pos, true)
			print("CANH doduong new ", (Time.get_ticks_usec() - t2) / 50.0, " us")
			for lan_i in 3:
				var lan := lan_i % 2      # lượt ba: lưới thô khi bảng nhớ đã đầy
				var tong := 0
				var goi := 0
				var dai := 0
				var nut := 0
				for i in 30:
					var ds := DeckSearch.new(sh, st0[i % st0.size()].pos, st0[(i * 7 + 3) % st0.size()].pos, true, lan == 1)
					while not ds.done:
						DeckSearch._left = DeckSearch.FRAME_USEC
						DeckSearch._frame = Engine.get_process_frames()
						var t3 := Time.get_ticks_usec()
						ds.step()
						var d3 := Time.get_ticks_usec() - t3
						tong += d3
						goi += 1
						dai = maxi(dai, d3)
					nut += ds._nodes.size()
				print("CANH doduong ", ["tho", "min"][lan], " 30 lan: tong=", tong / 1000.0, " ms, so buoc=", goi, " buoc dai nhat=", dai, " us, nut=", nut)
		"quandich":  # giá dựng thuyền đoàn một tàu địch vừa vào tầm, theo phe
			w.set_process(false)
			w.set_physics_process(false)
			for tr4 in 3:
				for fc4: String in ["pirate", "navy", "merchant"]:
					w.call("_spawn_enemy", false, fc4, null, "", tr4)
			for e_v: Variant in (w.get("enemies") as Array).duplicate():
				if not is_instance_valid(e_v) or (e_v as Ship).sinking:
					continue
				var e4: Ship = e_v
				if e4.crew_spawned:
					w.call("_despawn_ship_crew", e4)
				var q4 := Time.get_ticks_usec()
				w.call("_spawn_ship_crew", e4)
				print("CANH quandich ", e4.faction, "/", e4.nation, " nguoi=", e4.crew.size(), " = ", (Time.get_ticks_usec() - q4) / 1000.0, " ms")
				q4 = Time.get_ticks_usec()
				w.call("_despawn_ship_crew", e4)
				# Như trong game: dựng dần từng khung rồi mới hiện ra.
				WornGear._cache.clear()
				WornGear._bodies.clear()
				await w.get_tree().process_frame
				w.call("_prep_ship_crew", e4)
				var pr4: CrewPrep = w.get("_crew_preps")[e4.get_instance_id()].prep
				w.get("_crew_preps")[e4.get_instance_id()].ready = true      # canh tự đẩy từng bước để bấm giờ
				var n4 := 0
				var mx4 := 0
				var done4 := false
				var s4 := WornGear.sync_builds
				while not done4:
					var z4 := Time.get_ticks_usec()
					WornGear.poll()
					done4 = pr4.step()
					mx4 = maxi(mx4, Time.get_ticks_usec() - z4)
					n4 += 1
					await w.get_tree().process_frame
				q4 = Time.get_ticks_usec()
				w.call("_spawn_ship_crew", e4)
				print("CANH quandich   dung dan: %d khung, khung nang nhat %.1f ms, luc hien ra %.1f ms, tinh gap %d" % [n4, mx4 / 1000.0, (Time.get_ticks_usec() - q4) / 1000.0, WornGear.sync_builds - s4])
				w.call("_despawn_ship_crew", e4)
		"bam":       # băm mảng đỉnh của mọi tổ hợp đồ đeo trên vài thân (so mã cũ với mã mới); "bam luong" = tính ở luồng phụ
			var seen6 := {}
			var specs6: Array = []
			for me: String in ArmsRig.CARRY:
				for sl6: String in ArmsRig.CARRY[me]:
					for gn: Array in [["", ""], ["sung_ngan", "nguc"], ["sung_ngan", "that_lung"], ["sung_truong", "lung2" if sl6 == "lung" else "lung"]]:
						specs6.append({"melee": me, "slot": sl6, "gun": gn[0], "gun_slot": gn[1]})
			WornGear._cache.clear()
			var men6: Array = []
			for i in 40:
				var h6 := Human.create({"ma": ["sailor", "thuy_binh_dong_lam", "cuop_dau_lau", "linh_dong_lam", "merchant"][i % 5], "female": i % 7 == 6}, i * 31 + 5)
				if not seen6.has(h6.body.mesh) and men6.size() < 8:
					seen6[h6.body.mesh] = true
					men6.append(h6)
			var t06 := Time.get_ticks_usec()
			if a.size() > 1:
				var keys6: Array = []
				for h6: Human in men6:
					for sp6: Dictionary in specs6:
						keys6.append((load("res://scripts/worn_gear.gd") as GDScript).call("ask", h6.body.mesh, h6.body.skin, h6.skeleton, sp6))
				print("CANH bam giao viec mat ", (Time.get_ticks_usec() - t06) / 1000.0, " ms, ", keys6.size(), " bo")
				while not keys6.all(func(k6: Array) -> bool: return (load("res://scripts/worn_gear.gd") as GDScript).call("ready", k6)):
					await w.get_tree().process_frame
			for h6: Human in men6:
				var all6 := []
				for sp6: Dictionary in specs6:
					var g6: Dictionary = WornGear.build(h6.body.mesh, h6.body.skin, h6.skeleton, sp6)
					var ar6: Array = (g6.mesh as ArrayMesh).surface_get_arrays(0)
					all6.append([ar6[Mesh.ARRAY_VERTEX], ar6[Mesh.ARRAY_NORMAL], ar6[Mesh.ARRAY_BONES], ar6[Mesh.ARRAY_WEIGHTS], ar6[Mesh.ARRAY_INDEX], g6.melee, g6.get("gun"), (g6.skin as Skin).get_bind_count(),
						range((g6.skin as Skin).get_bind_count()).map(func(q6: int) -> Array: return [str((g6.skin as Skin).get_bind_name(q6)), (g6.skin as Skin).get_bind_pose(q6)])])
				print("CANH bam ", str(h6.outfit["look"]["k"]), " ", hash(all6))
				h6.free()
			print("CANH bam het ", (Time.get_ticks_usec() - t06) / 1000.0, " ms")
		"xen":       # xen <tên> <số lượt> <giây>: bật / tắt xen kẽ một món, in chênh lệch trung vị ms mỗi lượt
			var cam0 := w.get_viewport().get_camera_3d().global_position
			var set1: Array = []
			match a[1]:
				"cpuhat", "gpuhat", "denxa", "den":
					var cls1: String = {"cpuhat": "CPUParticles3D", "gpuhat": "GPUParticles3D", "denxa": "OmniLight3D", "den": "OmniLight3D"}[a[1]]
					for q1: Node in w.find_children("*", cls1, true, false):
						if (q1 as Node3D).is_visible_in_tree() and (a[1] == "den" or a[1].ends_with("hat") or (q1 as Node3D).global_position.distance_to(cam0) > 250.0):
							set1.append(q1)
			if a[1].begins_with("ngoai"):      # ngoai<m>: mọi thứ cách tâm dinh thự hơn m mét (trần của việc che khuất)
				for q1: Node in w.find_children("*", "GeometryInstance3D", true, false):
					var g1 := q1 as GeometryInstance3D
					if g1.is_visible_in_tree() and (g1.global_transform * g1.get_aabb().get_center()).distance_to(manor_at) > float(a[1].substr(5)):
						set1.append(g1)
			if a[1].begins_with("an_"):      # an_<đuôi script>: ẩn mọi node hiện có script đó
				for q1: Node in w.find_children("*", "Node3D", true, false):
					if q1.get_script() != null and (q1.get_script() as Script).resource_path.ends_with("/" + a[1].substr(3) + ".gd") and (q1 as Node3D).visible:
						set1.append(q1)
			if a[1] == "nguoi" or a[1].begins_with("nguoi_"):      # nguoi | nguoi_than | nguoi_dau | nguoi_toc | nguoi_do: ẩn cả người / một phần
				for h1_v: Variant in w.get_tree().get_nodes_in_group("humans"):
					var h1: Human = h1_v
					match a[1]:
						"nguoi":
							set1.append(h1._model)
						"nguoi_than":
							set1.append_array([h1.body, h1._xa])
						"nguoi_dau":
							set1.append(h1._mat_mu)
						"nguoi_toc":
							set1.append(h1._toc)
						"nguoi_do":
							if h1.rig != null:
								set1.append_array([h1.rig.gear, h1.rig.gun, h1.rig.melee])
				set1 = set1.filter(func(q1b: Variant) -> bool: return q1b != null and (q1b as Node3D).visible)
			if a[1].begins_with("tau_"):      # tau_Hull,Detail: ẩn các bộ phận đó ở mọi tàu
				for sh1: Node in w.find_children("*", "Node3D", true, false):
					if sh1 is Ship:
						for c1: Node in (sh1 as Ship).visual.get_children():
							for nm1: String in a[1].substr(4).split(","):
								if str(c1.name).begins_with(nm1) and c1 is Node3D and (c1 as Node3D).visible:
									set1.append(c1)
			# duoiham: người ở các tầng dưới boong. quan<N>: mỗi bên chỉ để N người trên boong, còn lại cất hẳn (cả AI).
			var men1: Array = []
			if a[1] == "duoiham" or a[1].begins_with("quan"):
				var left1 := {"crew": 0, "enemy": 0}
				var cap1 := 0 if a[1] == "duoiham" else int(a[1].substr(4))
				for f1_v: Variant in w.get("combatants"):
					if not is_instance_valid(f1_v) or not f1_v is Fighter or not (f1_v as Fighter).alive or (f1_v as Fighter).ship == null:
						continue
					var f1: Fighter = f1_v
					var below1 := ShipLayout.deck_of(f1.ship.prof, f1.position) > 0
					if a[1] == "duoiham":
						if below1:
							men1.append(f1)
					elif str(f1.station.get("kind", "")) != "top":
						left1[f1.team] = int(left1.get(f1.team, 0)) + (0 if below1 else 1)
						if below1 or int(left1[f1.team]) > cap1:
							men1.append(f1)
				set1.append_array(men1.map(func(f1b: Fighter) -> Node3D: return f1b.human._model))
			var ds1: Array = []
			for lan1 in int(a[2]):
				var md: Array = []
				var pr1: Array = []
				for tat in 2:
					for q1_v: Variant in set1:
						if is_instance_valid(q1_v):
							(q1_v as Node3D).visible = tat == 0
					for f1_v: Variant in men1:
						if is_instance_valid(f1_v):
							(f1_v as Fighter).human.anim.active = tat == 0
							if a[1] != "duoiham":
								(f1_v as Fighter).process_mode = Node.PROCESS_MODE_INHERIT if tat == 0 else Node.PROCESS_MODE_DISABLED
					match a[1]:
						"che":
							w.get_viewport().use_occlusion_culling = tat != 0
						"bong_mem":
							(w.get("_sun") as DirectionalLight3D).light_angular_distance = 0.5 if tat == 0 else 0.0
							w.get_tree().root.find_children("*", "DirectionalLight3D", true, false).map(func(l9: Node) -> void: (l9 as DirectionalLight3D).light_angular_distance = 0.5 if tat == 0 else 0.0)
						"bong":
							(w.get("_sun") as DirectionalLight3D).shadow_enabled = tat == 0
						"bong2":
							(w.get("_sun") as DirectionalLight3D).directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if tat == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
						"glow":
							(w.get("_env") as Environment).glow_enabled = tat == 0
						"msaa2":
							w.get_viewport().msaa_3d = Viewport.MSAA_4X if tat == 0 else Viewport.MSAA_2X
						"msaa0":
							w.get_viewport().msaa_3d = Viewport.MSAA_4X if tat == 0 else Viewport.MSAA_DISABLED
						"ssao":
							(w.get("_env") as Environment).ssao_enabled = tat == 0
						"scale85":
							w.get_viewport().scaling_3d_scale = 1.0 if tat == 0 else 0.85
					await _wait(0.3)
					var ms1: Array[float] = []
					var t1x := Time.get_ticks_usec()
					var l1 := t1x
					while Time.get_ticks_usec() - t1x < float(a[3]) * 1e6:
						await w.get_tree().process_frame
						var n1 := Time.get_ticks_usec()
						ms1.append((n1 - l1) / 1000.0)
						l1 = n1
					ms1.sort()
					md.append(ms1[ms1.size() / 2])
					pr1.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
				ds1.append(md[0] - md[1])
				print("CANH xen   luot ", lan1, " truoc=%.1f sau=%.1f ms, tam giac %dk -> %dk" % [md[0], md[1], pr1[0] / 1000, pr1[1] / 1000])
				for q1_v: Variant in set1:
					if is_instance_valid(q1_v):
						(q1_v as Node3D).visible = true
				for f1_v: Variant in men1:
					if is_instance_valid(f1_v):
						(f1_v as Fighter).human.anim.active = true
						(f1_v as Fighter).process_mode = Node.PROCESS_MODE_INHERIT
			w.get_viewport().use_occlusion_culling = true
			print("CANH xen %s so=%d bot duoc (ms) = %s" % [a[1], set1.size(), ds1.map(func(x: float) -> String: return "%.1f" % x)])
		"quanso":    # mỗi loại tàu có bao nhiêu trạm trên boong, dưới hầm, trên chòi
			for sp7: Dictionary in Game.SHIPS:
				var s7 := Ship.new()
				w.add_child(s7)
				s7.setup(sp7, "pirate", "")
				var n7 := {"tren": 0, "duoi": 0, "choi": 0}
				var sts7 := Crew.stations(s7)
				for st7: Dictionary in sts7:
					n7["choi" if int(st7.level) < 0 else ("tren" if int(st7.level) == 0 else "duoi")] += 1
				print("CANH quanso %s dai=%.0f rong=%.0f tong=%d tren=%d duoi=%d choi=%d" % [sp7["id"], sp7["length"], sp7["beam"], sts7.size(), n7.tren, n7.duoi, n7.choi])
				s7.queue_free()
				await w.get_tree().process_frame
		"demhong":   # demhong <tên> <giây>: đếm điểm ảnh hồng (nước lọt vào lòng tàu) nhiều lần trong một nhịp sóng, giữ ảnh lúc nhiều nhất
			var most := 0
			var hits := 0
			var turns := int(float(a[2]) / 0.5)
			for i10 in turns:
				await _wait(0.5)
				await RenderingServer.frame_post_draw
				var im: Image = w.get_viewport().get_texture().get_image()
				im.resize(192, 108, Image.INTERPOLATE_NEAREST)
				var n10 := 0
				for y10 in 108:
					for x10 in 192:
						var c10 := im.get_pixel(x10, y10)
						if c10.r > 0.6 and c10.b > 0.6 and c10.g < 0.75 * minf(c10.r, c10.b):
							n10 += 1
				hits += int(n10 > 2)
				if n10 > most:
					most = n10
					await w.call("_shot", "hong_" + a[1])
			print("CANH hong %-14s nhieu_nhat=%.2f%% man hinh, thay %d/%d lan" % [a[1], most / 207.36, hits, turns])
		"quet":      # quet <tên> <tầng>: đứng 5 chỗ dọc tầng, mỗi chỗ nhìn 4 hướng; ghép một tấm ảnh, đếm điểm hồng từng góc
			var sheet := Image.create_empty(2560, 1152, false, Image.FORMAT_RGB8)
			var line := ""
			for i13 in 5:
				for k13 in 4:
					await _do(("trong %s %s %d %s" % [a[2], [0.1, 0.3, 0.5, 0.7, 0.92][i13], k13 * 90, a[3] if a.size() > 3 else "0"]).split(" "))
					await RenderingServer.frame_post_draw
					var im13: Image = w.get_viewport().get_texture().get_image()
					im13.resize(512, 288, Image.INTERPOLATE_BILINEAR)
					im13.convert(Image.FORMAT_RGB8)
					sheet.blit_rect(im13, Rect2i(0, 0, 512, 288), Vector2i(i13 * 512, k13 * 288))
					var n13 := 0
					for y13 in range(0, 288, 3):
						for x13 in range(0, 512, 3):
							var c13 := im13.get_pixel(x13, y13)
							if c13.r > 0.6 and c13.b > 0.6 and c13.g < 0.75 * minf(c13.r, c13.b):
								n13 += 1
					line += " %.1f" % (n13 / 164.16)
			sheet.save_png(OS.get_environment("GM_SHOT").get_basename() + "_" + a[1] + ".png")
			print("CANH quet %s tang %s (phan tram hong, 4 huong x 5 cho):%s" % [a[1], a[2], line])
		"dapsong":   # dapsong <tên> [tầng]: cho sóng đập mạn phải tàu đang chạy, chụp trong khoang 4 lúc ngay sau đó
			var sh14: Ship = w.get("player_ship")
			var sh14_big := SeaMotion.size_of(sh14.half_len * 2.0)
			var sheet14 := Image.create_empty(2560, 720, false, Image.FORMAT_RGB8)
			await _do(("trong %s 0.35 180 -12" % (a[2] if a.size() > 2 else "9")).split(" "))
			sh14.motion.call("_fx", sh14, Vector2(1, 0), 1.0, sh14_big)
			sh14.motion.call("_fx", sh14, Vector2(0, 1), 1.0, sh14_big)
			for k14 in 4:
				await _wait(0.45)
				await RenderingServer.frame_post_draw
				var im14: Image = w.get_viewport().get_texture().get_image()
				im14.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
				im14.resize(640, 360, Image.INTERPOLATE_BILINEAR)
				im14.convert(Image.FORMAT_RGB8)
				sheet14.blit_rect(im14, Rect2i(0, 0, 640, 360), Vector2i(k14 * 640, 0))
			sheet14.crop(2560, 360)
			sheet14.save_png(OS.get_environment("GM_SHOT").get_basename() + "_" + a[1] + ".png")
		"sohien":    # sohien <tên>: cùng góc nhìn, ẩn rồi hiện người đứng yên dưới hầm; in phần khung hình khác nhau
			var pics: Array = []
			w.get_tree().paused = true           # đứng hình: chỉ còn khác nhau ở người
			for on16: bool in [true, false]:
				w.set("hide_below", on16)
				w.call("_update_human_lod", 1.0)
				for f16 in 6:
					await w.get_tree().process_frame
				await RenderingServer.frame_post_draw
				var im16: Image = w.get_viewport().get_texture().get_image()
				im16.resize(960, 540, Image.INTERPOLATE_NEAREST)
				pics.append(im16)
			w.get_tree().paused = false
			w.set("hide_below", true)
			var n16 := 0
			for y16 in range(0, 540, 2):
				for x16 in range(0, 960, 2):
					var a16: Color = pics[0].get_pixel(x16, y16)
					var b16: Color = pics[1].get_pixel(x16, y16)
					if absf(a16.r - b16.r) + absf(a16.g - b16.g) + absf(a16.b - b16.b) > 0.12:
						n16 += 1
			print("CANH sohien %-10s khac %.3f%% khung hinh" % [a[1], n16 / 1296.0])
			for k16 in 2:
				(pics[k16] as Image).save_png(OS.get_environment("GM_SHOT").get_basename() + "_%s_%s.png" % [a[1], ["an", "hien"][k16]])
		"bang":      # bảng cảng / hải đồ đang mở có tự đổi theo số liệu không
			var hud15: Node = w.get("hud")
			var text := func(n: Node) -> String: return "|".join(n.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text))
			hud15.set("modal", "port")
			hud15.get("_port").call("open", 0, "x", "crew")
			await _wait(0.3)
			var t1: String = text.call(hud15.get("_port"))
			Game.crew.pop_back()
			await _wait(0.3)
			var t2: String = text.call(hud15.get("_port"))
			hud15.call("close_modal")
			hud15.call("toggle_map")
			var t3: String = (hud15.get("_map_title") as Label).text
			Game.day_count += 1
			await _wait(0.3)
			var t4: String = (hud15.get("_map_title") as Label).text
			hud15.call("close_modal")
			print("CANH bang mat_nguoi_doi_ngay=%s sang_ngay_doi_ngay=%s" % [t1 != t2 and t2.contains(str(Game.crew.size())), t3 != t4])
		"lotvao":    # vật nào không thuộc tàu mà khối bao cắt vào lòng tàu mình
			var sh11: Ship = w.get("player_ship")
			var p11 := sh11.prof
			var box := AABB(Vector3(-sh11.half_beam * 0.8, -float(p11.D) * 0.7, -sh11.half_len * 0.8), Vector3(sh11.half_beam * 1.6, float(p11.D) * 0.7 + float(p11.F), sh11.half_len * 1.6))
			for n11: Node in w.find_children("*", "VisualInstance3D", true, false):
				var v11 := n11 as VisualInstance3D
				if v11 is Light3D or not v11.is_visible_in_tree() or sh11.is_ancestor_of(v11) or w.get("character").is_ancestor_of(v11):
					continue
				var b11 := sh11.visual.global_transform.affine_inverse() * v11.global_transform * v11.get_aabb()
				if b11.intersects(box) and b11.size.length() < 400.0:
					var mm := v11 as MultiMeshInstance3D
					print("CANH lot %s %s cỡ=%s%s" % [v11.get_class(), w.get_path_to(v11), b11.size.snapped(Vector3.ONE * 0.1), " n=%d" % mm.multimesh.instance_count if mm != null and mm.multimesh != null else ""])
		"boloc":     # boloc: bỏ mặt nạ nước, để đối chứng phép đếm
			var om2 := (w.get("ocean") as Ocean).mat
			var sh12 := Shader.new()
			sh12.code = om2.shader.code.replace("if (in_hull(wpos))", "if (false)")
			om2.shader = sh12
		"matna":
			_mask_check()
		"nuochong":  # nuochong <1|0>: tô mặt biển màu hồng để thấy ngay chỗ nước lọt vào lòng tàu
			var om := (w.get("ocean") as Ocean).mat
			var pink := Shader.new()
			var raw: String = (load("res://shaders/ocean.gdshader") as Shader).code
			# 1 = hồng cả mặt biển; 2 = chỉ phần nước nằm trong vỏ tàu đứng đầu danh sách (lùi vào 0,25 m cho qua bề dày ván).
			var cond := "" if a[1] == "1" else "if (hull_dist(0, wpos.xz) < -0.25) "
			pink.code = raw.replace("	ALPHA = 1.0;\n", "	ALPHA = 1.0;\n	%s{ EMISSION = vec3(1.0, 0.0, 1.0); ALBEDO = vec3(0.0); }\n" % cond) if a[1] != "0" else raw
			om.shader = pink
		"cap":       # neo ở cảng nhà như lúc người chơi cập bến
			w.call("_do_land", {"type": "port", "island": (w.get("islands") as Array)[0]})
			await _wait(1.0)
		"chay":      # chay <m/s>: tàu chạy thẳng ngoài khơi, người chơi đứng trên tàu
			w.call("_enter_sail")
			w.get("player_ship").global_position = Vector3(600, 0, -1200)
			w.get("player_ship").anchored = false
			w.get("player_ship").sail_level = 2
			w.get("player_ship").sail_target = 2
			w.get("player_ship").speed = float(a[1])
		"trong":     # trong <tầng> <t dọc thân 0..1> <hướng độ> <ngẩng độ>: đứng trong lòng tàu, tầng 0 = boong
			var sh8: Ship = w.get("player_ship")
			var ch8: PlayerCharacter = w.get("character")
			var p8 := sh8.prof
			var lv8 := mini(int(a[1]), int(p8.n))
			var z8 := lerpf(-sh8.half_len, sh8.half_len, 0.5 if a[2] in ["mieng", "ngoai"] else float(a[2]))
			var at8 := Vector3(0.0, ShipLayout.floor_y(p8, 0.0, z8) if lv8 == 0 else ShipLayout.level_y(p8, lv8), z8)
			if ch8.get_parent() != sh8.visual:
				w.call("_enter_deck", ShipLayout.gangway(p8, 1.0), 0.0)
			ch8.enter_ship(sh8, at8, "deck" if lv8 == 0 else "hold", 0.0)
			var c8: Camera3D = sh8.visual.get_node_or_null("CanhCam")
			if c8 == null:
				c8 = Camera3D.new()
				c8.name = "CanhCam"
				c8.fov = 75.0
				c8.near = 0.05
				c8.far = 20000.0
				sh8.visual.add_child(c8)
			c8.position = at8 + Vector3(0, 1.62, 0)
			c8.rotation = Vector3(deg_to_rad(float(a[4])), deg_to_rad(float(a[3])), 0.0)
			if a[2] == "ngoai":      # đứng ngoài mạn (trên cầu tàu / xuồng) nhìn vào lỗ pháo, <hướng độ> = mạn 1 / -1
				c8.position = Vector3(float(a[3]) * (sh8.half_beam + 3.0), float(a[4]), 3.0)
				c8.look_at_from_position(sh8.visual.to_global(c8.position), sh8.visual.to_global(Vector3(0.0, float(a[4]) - 1.0, 0.0)), Vector3.UP)
			if a[2] == "mieng":      # đứng trên boong cạnh miệng hầm, nhìn xuống
				var st8: Dictionary = ShipLayout.stairs(p8)[0]
				var mid8 := Vector3((float(st8.x0) + float(st8.x1)) * 0.5, 0.0, (float(st8.z_top) + float(st8.z_bot)) * 0.5)
				c8.position = Vector3(mid8.x * 0.45, ShipLayout.floor_y(p8, 0.0, mid8.z) + 1.9, float(st8.z_top) + signf(float(st8.z_top) - float(st8.z_bot)) * 0.5)
				c8.look_at_from_position(sh8.visual.to_global(c8.position), sh8.visual.to_global(Vector3(mid8.x, ShipLayout.level_y(p8, 1), float(st8.z_bot))), Vector3.UP)
			c8.current = true
			ch8.human._model.visible = false
			await _wait(0.3)
			print("CANH trong tang=%d/%d san=%.1f mat_nuoc=%.1f level=%s" % [lv8, int(p8.n), at8.y, sh8.visual.to_local(Vector3(c8.global_position.x, Waves.height(c8.global_position.x, c8.global_position.z), c8.global_position.z)).y, ch8.level])
		"demquan":   # demquan <giây>: từng giây, mỗi bên bao nhiêu người trên boong / dưới hầm / trên chòi / chưa lên
			for i7 in int(a[1]):
				var c7 := {"crew": [0, 0, 0], "enemy": [0, 0, 0]}
				for f7_v: Variant in w.get("combatants"):
					if is_instance_valid(f7_v) and f7_v is Fighter and (f7_v as Fighter).alive and (f7_v as Fighter).ship != null and c7.has((f7_v as Fighter).team):
						var f7: Fighter = f7_v
						var k7 := 2 if str(f7.station.get("kind", "")) == "top" else (1 if ShipLayout.deck_of(f7.ship.prof, f7.position) > 0 else 0)
						c7[f7.team][k7] += 1
				var ms7: Array[float] = []
				var t7 := Time.get_ticks_usec()
				var l7 := t7
				while Time.get_ticks_usec() - t7 < 1000000:
					await w.get_tree().process_frame
					ms7.append((Time.get_ticks_usec() - l7) / 1000.0)
					l7 = Time.get_ticks_usec()
				ms7.sort()
				var b7: Variant = (w.get("_boarding") as Dictionary).get("battle")
				print("CANH demquan %d p50=%.1f p95=%.1f minh[boong,ham,choi]=%s dich=%s chua_len=%d dot=%d" % [i7, ms7[ms7.size() / 2], ms7[int(ms7.size() * 0.95)], c7.crew, c7.enemy, (b7 as BoardBattle).pending() if b7 != null else -1, (b7 as BoardBattle).wave if b7 != null else -1])
		"motau":     # mổ tàu người chơi: mọi lưới đang hiện, xếp theo số tam giác
			var ship: Ship = w.get("player_ship")
			var tb: Array = []
			for q2: Node in ship.find_children("*", "GeometryInstance3D", true, false):
				if not (q2 as Node3D).is_visible_in_tree():
					continue
				var hu := false
				var up2: Node = q2
				while up2 != ship:
					if up2 is Human:
						hu = true
					up2 = up2.get_parent()
				if hu:
					continue
				var tri := 0
				var sf := 0
				var me2: Mesh = null
				var cnt := 1
				if q2 is MeshInstance3D:
					me2 = (q2 as MeshInstance3D).mesh
				elif q2 is MultiMeshInstance3D and (q2 as MultiMeshInstance3D).multimesh != null:
					me2 = (q2 as MultiMeshInstance3D).multimesh.mesh
					cnt = (q2 as MultiMeshInstance3D).multimesh.visible_instance_count
					if cnt < 0:
						cnt = (q2 as MultiMeshInstance3D).multimesh.instance_count
				if me2 != null:
					sf = me2.get_surface_count()
					for si in sf:
						if me2 is ArrayMesh:
							var il := (me2 as ArrayMesh).surface_get_array_index_len(si)
							tri += (il if il > 0 else (me2 as ArrayMesh).surface_get_array_len(si)) / 3
				var g2 := q2 as GeometryInstance3D
				var pth := str(ship.get_path_to(q2))
				tb.append([tri * cnt, "%s  tam_giac=%dk x%d mat=%d bong=%d het=%.0f vl=%s" % [pth.substr(maxi(0, pth.length() - 60)), tri / 1000, cnt, sf, g2.cast_shadow, g2.visibility_range_end,
					str((me2.surface_get_material(0) as Material).get_class()) + ":" + str(me2.surface_get_material(0).get("shader").resource_path.get_file() if me2.surface_get_material(0) is ShaderMaterial and me2.surface_get_material(0).get("shader") != null else "") if me2 != null and sf > 0 and me2.surface_get_material(0) != null else "?"]])
			tb.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
			var sum2 := 0
			for e2: Array in tb:
				sum2 += int(e2[0])
			print("CANH motau so luoi=", tb.size(), " tong tam giac=", sum2 / 1000, "k")
			for e2: Array in tb.slice(0, 40):
				print("CANH motau ", e2[1])
		"linh":      # linh <giây>: giá mỗi bước vật lý của lính, gộp theo việc đang làm
			var ag := {}
			var st7 := 0
			var t07 := Time.get_ticks_usec()
			var tot7 := 0
			var dem7 := 0
			while Time.get_ticks_usec() - t07 < float(a[1]) * 1e6:
				await w.get_tree().physics_frame
				st7 += 1
				for f_v: Variant in w.get("combatants"):
					if not is_instance_valid(f_v) or not f_v is Fighter or not (f_v as Node).is_inside_tree():
						continue
					var f: Fighter = f_v
					f.set_physics_process(false)
					var kk := "chet" if not f.alive else ("do_duong" if f._way != null else ("leo_du" if not f.trav.is_empty() else ("ra_mep" if not f._cross.is_empty() else ("theo_lo_trinh" if not f.route.is_empty() else ("duoi" if not f._chase.is_empty() else (f.state + ("" if f.state != "idle" else "/" + f.team + "/" + f.job + ("" if f.ship != null else "/dat") + ("" if f.visible else "/xa"))))))))
					var u7 := Time.get_ticks_usec()
					f._physics_process(1.0 / 60.0)
					var d7 := Time.get_ticks_usec() - u7
					tot7 += d7
					var e7: Array = ag.get_or_add(kk, [0, 0, 0])
					e7[0] += d7
					e7[1] += 1
					e7[2] = maxi(e7[2], d7)
				if st7 % 60 == 0:
					print("CANH linh giay %d: %.2f ms moi buoc" % [st7 / 60, (tot7 - dem7) / 60000.0])
					dem7 = tot7
			for kk: String in ag:
				print("CANH linh %s: %.2f ms moi buoc, %.0f us / nguoi, %.1f nguoi, nang nhat %d us" % [kk, ag[kk][0] / 1000.0 / st7, float(ag[kk][0]) / ag[kk][1], float(ag[kk][1]) / st7, ag[kk][2]])
			for f_v: Variant in w.get("combatants"):
				if is_instance_valid(f_v) and f_v is Fighter:
					(f_v as Node).set_physics_process(true)
		"het":       # het <0|1>: hết trận áp mạn (sau `o apman`), bấm giờ khung dựng lại đội mình; 1 = có 2,5 giây xin hàng để dựng sẵn
			if a.size() > 1 and a[1] == "1":
				w.call("_prep_own_crew")
				await _wait(2.5)
			var h0 := Time.get_ticks_usec()
			w.call("_end_boarding", false)
			print("CANH het %s: _end_boarding = %.1f ms, doi=%d" % [a[1] if a.size() > 1 else "0", (Time.get_ticks_usec() - h0) / 1000.0, ((w.get("player_ship") as Ship).crew as Array).size()])
			await _wait(1.0)
		"sinhtau":   # giá từng khúc của việc sinh một tàu địch
			for tr6 in 3:
				for fc6: String in ["pirate", "navy", "merchant"]:
					var v0 := Time.get_ticks_usec()
					var pl6: Dictionary = w.call("_plan_enemy", false, fc6, null, "", tr6)
					if pl6.is_empty():
						continue
					var v1 := Time.get_ticks_usec()
					w.call("_enemy_hull", pl6)
					var v2 := Time.get_ticks_usec()
					w.call("_enemy_stations", pl6)
					var v3 := Time.get_ticks_usec()
					var e6: Ship = w.call("_enemy_ready", pl6)
					var v4 := Time.get_ticks_usec()
					print("CANH sinhtau %s %s: plan=%.1f hull=%.1f stations=%.1f ready=%.1f ms" % [fc6, str(e6.get_meta("type", "?")), (v1 - v0) / 1000.0, (v2 - v1) / 1000.0, (v3 - v2) / 1000.0, (v4 - v3) / 1000.0])
					await w.get_tree().process_frame
		"moikhung":  # _process của từng nhóm script tốn bao nhiêu mỗi khung
			await _process_cost()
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
		"nha":       # trạng thái dinh thự đang đứng
			var bq: Burglary = (w.get("halls") as Halls).homes
			var chq: PlayerCharacter = w.get("character")
			var cq := w.get_viewport().get_camera_3d()
			print("CANH nha live=", bq.live.keys(), " jobs=", bq._jobs.keys(), " here=", bq.here.get("id", "-"), " cam=", cq.name, " muc=", chq.level, " mode=", w.get("mode"))
			for idq: String in bq.live:
				var Lq: Dictionary = bq.live[idq]
				var rq: Node3D = Lq["root"]
				print("CANH nha ", idq, " hien=", rq.is_visible_in_tree(), " nguoi=", (Lq["inv"] as Transform3D) * chq.global_position, " may=", (Lq["inv"] as Transform3D) * cq.global_position,
					" nhin=", (Lq["inv"] as Transform3D).basis * -cq.global_transform.basis.z)
				for nq: Node in rq.find_children("*", "GeometryInstance3D", true, false):
					print("CANH nha   ", nq.get_parent().name, "/", nq.name, " hien=", (nq as Node3D).is_visible_in_tree(), " lop=", (nq as VisualInstance3D).layers)
		"kiem":      # kiem <n>: n thứ nhiều tam giác nhất đang nằm trong khung nhìn (LOD gốc), gộp theo cha + tên
			var cv := w.get_viewport().get_camera_3d()
			var by := {}
			var pl := cv.get_frustum()
			for g: GeometryInstance3D in w.find_children("*", "GeometryInstance3D", true, false):
				if not g.is_visible_in_tree() or g.layers == 0:
					continue
				var box := g.global_transform * g.get_aabb()
				var dd := cv.global_position.distance_to(box.get_center())
				if g.visibility_range_end > 0.0 and dd > g.visibility_range_end or dd < g.visibility_range_begin:
					continue
				var out := false
				for q: Plane in pl:
					if q.distance_to(box.get_support(-q.normal)) > 0.0:
						out = true
						break
				if out:
					continue
				var me: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else null
				var cnt := 1
				if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
					var mm := (g as MultiMeshInstance3D).multimesh
					me = mm.mesh
					cnt = mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
				if me == null:
					continue
				var key := "%s/%s" % [g.get_parent().name.rstrip("0123456789@"), g.name.rstrip("0123456789@")]
				var row: Array = by.get(key, [0, 0, 1e9])
				var tri := 0
				for si in me.get_surface_count():
					tri += (me as ArrayMesh).surface_get_array_index_len(si) / 3 if me is ArrayMesh else 500
				by[key] = [row[0] + tri * cnt, row[1] + 1, minf(row[2], dd)]
			var ks := by.keys()
			ks.sort_custom(func(k1: String, k2: String) -> bool: return by[k1][0] > by[k2][0])
			for k3: String in ks.slice(0, int(a[1])):
				print("CANH kiem %8dk tam giac %5d vat gan nhat %5.0f m  %s" % [by[k3][0] / 1000, by[k3][1], by[k3][2], k3])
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
			if OS.get_environment("GM_DU") != "":      # đủ quân cho phe mình (mặc định chỉ có 12 người của save mới)
				Crew.hire(999, ship.crew_max)
				w.call("_spawn_player_crew", ship)
			await _wait(1.0)
			for i in 40:      # trong game tàu địch tới từ xa, quân nó đã đứng sẵn trên boong
				if foe.crew_spawned:
					break
				await _wait(0.1)
			var opt: Ship = w.call("_find_board_target")
			if opt != null:
				print("CANH apman quan dich da hien=", foe.crew_spawned, " tinh gap=", WornGear.sync_builds)
				var ub := Time.get_ticks_usec()
				w.call("_start_boarding", opt)
				print("CANH apman _start_boarding = ", (Time.get_ticks_usec() - ub) / 1000.0, " ms, tinh gap=", WornGear.sync_builds)
			cam.current = false
			ch.camera.current = true
			await _wait(6.0 if OS.get_environment("GM_DONG") == "" else 0.5)
		"pho", "hem":
			var isl: Island = (w.get("islands") as Array)[0]
			w.call("_do_land", {"type": "port", "island": isl})
			await _wait(3.0)
			var tc := isl.surface_point(isl.town_center.x, isl.town_center.y)
			var sd := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
			ch.place(tc + sd * 26.0 + Vector3(0, 0.4, 0), atan2(sd.x, sd.z))
			cam.current = true
			await _wait(3.0)
		"dinhthu", "dinhthu_san":     # AS3: hai chỗ đứng của GM_SCENE=fps, nhìn bằng máy quay của người chơi
			var isl3: Island = (w.get("islands") as Array)[0]
			if int(w.get("mode")) == 0:
				w.call("_do_land", {"type": "port", "island": isl3})
				await _wait(4.0)
			var h3: Dictionary = isl3.homes.filter(func(q3: Dictionary) -> bool: return HouseShell.manor(q3))[0]
			var bg: Burglary = (w.get("halls") as Halls).homes
			var x3 := bg.frame_of(isl3, h3)
			ch.place(x3 * (Vector3(0, 0.05, 5.6) if s == "dinhthu" else Vector3(-9, 0.1, 14)), 0.0)
			bg.build_now(isl3, h3)
			var d3 := x3.basis * (Vector3(0, 0, -1) if s == "dinhthu" else Vector3(0.6, 0, -1))
			ch.cam_yaw = atan2(-d3.x, -d3.z)
			ch.cam_pitch = -0.12
			manor_at = x3.origin
			ch.max_hp = 1e6      # lính gác đánh mình giữa lúc đo
			ch.hp = 1e6
			await _wait(1.0)
			for fv: Variant in w.get("combatants"):
				if is_instance_valid(fv) and fv is Fighter and (fv as Fighter).team != "crew":
					(fv as Fighter).process_mode = Node.PROCESS_MODE_DISABLED
			cam.current = false
			ch.camera.current = true
			await _wait(2.0)
			print("CANH ", s, " con song=", ch.alive, " mau=", ch.hp)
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


## Như _physics_cost nhưng cho _process: tắt tự động, tự gọi từng nhóm và bấm giờ.
static func _process_cost() -> void:
	var groups := {}
	for n: Node in w.get_tree().root.find_children("*", "", true, false):
		if n.is_processing() and n.can_process() and n.get_script() != null and n.has_method("_process"):      # can_process: bỏ node đang ngủ theo cha
			(groups.get_or_add(str((n.get_script() as Script).resource_path.get_file()), []) as Array).append(n)
	for g: String in groups:
		for n_v: Variant in groups[g]:
			(n_v as Node).set_process(false)
	var sum := {}
	const FRAMES := 150
	var t_all := Time.get_ticks_usec()
	for i in FRAMES:
		await w.get_tree().process_frame
		var dt := w.get_process_delta_time()
		for g: String in groups:
			var t0 := Time.get_ticks_usec()
			for n_v: Variant in groups[g]:
				if is_instance_valid(n_v) and (n_v as Node).is_inside_tree():
					(n_v as Node).call("_process", dt)
			sum[g] = float(sum.get(g, 0.0)) + (Time.get_ticks_usec() - t0) / 1000.0
	print("CANH moikhung khung=%.2f ms" % ((Time.get_ticks_usec() - t_all) / 1000.0 / FRAMES))
	var keys := sum.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return sum[a] > sum[b])
	for g: String in keys.slice(0, 22):
		print("CANH moikhung %s x%d=%.2f ms" % [g, (groups[g] as Array).size(), float(sum[g]) / FRAMES])
	for g: String in groups:
		for n_v: Variant in groups[g]:
			if is_instance_valid(n_v):
				(n_v as Node).set_process(true)


static func _phys_on(groups: Dictionary, on: bool) -> void:
	for g: String in groups:
		for n_v: Variant in groups[g]:
			if is_instance_valid(n_v):
				(n_v as Node).set_physics_process(on)


## Hình khoét nước (Ocean._hull_rows) có khớp vỏ thật của mọi cỡ tàu không, ở mọi độ cao sóng tới được; và tốn bao lâu để tính.
static func _mask_check() -> void:
	for s: Dictionary in Game.SHIPS:
		var p := ShipBuilder.profile(s)
		var t0 := Time.get_ticks_usec()
		var im: Image = Ocean._hull_rows(p)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var top := Ocean._hull_top(p)
		var leak := 0.0
		var over := 0.0
		for r in range(1, Ocean.CUT_ROWS):
			var y := lerpf(-float(p.D), top, float(r) / (Ocean.CUT_ROWS - 1))
			if y < -2.5 or y > float(p.F):
				continue
			for c in range(1, Ocean.CUT_COLS - 1):
				var q := im.get_pixel(c, r)
				var z := lerpf(q.g, q.b, pow(float(c) / (Ocean.CUT_COLS - 1), 1.5))
				var hull := ShipBuilder.half_breadth(p, ShipLayout.hull_t(p, Vector3(0, y, z)), y)
				leak = maxf(leak, hull - q.r)
				over = maxf(over, q.r - hull)
		print("CANH matna %-12s hụt=%.2f m dư=%.2f m  tính %.1f ms" % [s["id"], leak, over, ms])
