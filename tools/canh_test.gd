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
			var ds1: Array = []
			for lan1 in int(a[2]):
				var md: Array = []
				for tat in 2:
					for q1_v: Variant in set1:
						if is_instance_valid(q1_v):
							(q1_v as Node3D).visible = tat == 0
					match a[1]:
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
				ds1.append(md[0] - md[1])
				for q1_v: Variant in set1:
					if is_instance_valid(q1_v):
						(q1_v as Node3D).visible = true
			print("CANH xen %s so=%d bot duoc (ms) = %s" % [a[1], set1.size(), ds1.map(func(x: float) -> String: return "%.1f" % x)])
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
					var kk := "chet" if not f.alive else ("do_duong" if f._way != null else ("leo_du" if not f.trav.is_empty() else ("ra_mep" if not f._cross.is_empty() else ("theo_lo_trinh" if not f.route.is_empty() else ("duoi" if not f._chase.is_empty() else f.state)))))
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
