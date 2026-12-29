extends RefCounted
## GM_SCENE=khung (AG5): đo khung hình khựng lúc sinh tàu địch loại mới và lúc dựng đảo lớn, và in "dấu vân tay" của hình
## dựng ra để so trước / sau khi sửa cách dựng.
## GM_PART (nhiều phần cách nhau dấu phẩy):
##   tau      ngoài khơi, lần lượt 9 cỡ tàu x 3 lượt sinh tự nhiên (world._update_enemies), xoá sạch khuôn trước khi đo
##   trum     tàu tướng và chiến hạm huyền thoại tự hiện ra lúc đang chơi (AP2)
##   nhanh    đi nhanh thẳng tới từng cảng xa (chưa dựng): khung lúc màn hình đen và khung người chơi nhìn thấy, tách riêng
##   dao      tàu tới gần từng đảo lớn (nhà cửa dựng dần) rồi chạy vào bến
##   len      như dao, rồi cập bến / đổ bộ (khung lúc rời tàu)
##   bo       như len, rồi đi dọc lối mòn 25 m/s, không dịch chuyển tức thì (người chơi đi thật thì gặp gì)
##   di       lên bờ ở cảng rồi chạy 8 m/s qua phố, từ cửa nhà này sang cửa nhà kế (GM_ISLE, mặc định binh_minh); khung nào lâu
##            thì in kèm: số pipeline vừa dịch, node thêm, mesh / đảo đang dựng
##   khuon    so: 9 loại tàu x 4 phe: số đỉnh, mã băm hình, vật cản, trạm thuỷ thủ, miệng pháo (không cửa sổ cũng được)
##   dao_so   so: số nút, vật cản, hình va chạm, người, rương của từng đảo lớn sau khi dựng xong
##   huy      huỷ giữa chừng lúc đang dựng dở khuôn tàu: không còn node mồ côi
##   huy_dao  đổi cảnh ở 11 mốc lúc đảo lớn (GM_ISLE) đang dựng dở, vào lại: không còn node mồ côi
## GM_ISLE=<id,...> chỉ đo các đảo này.
## Số đo chính thức: GM_EXCLUSIVE=1 GM_NOSAVE=1 GM_SCENE=khung GM_PART=tau tools/run.sh 590 <log> -w --resolution 1920x1080 --path .

static var w: Node
static var _last := 0
static var _frames: Array = []       # [ms] từng khung từ lần _reset() gần nhất
static var _tags: Array = []         # nhãn lúc khung đó kết thúc
static var _tag: Callable


static func run(world: Node) -> void:
	w = world
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for k: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(k, 1e9)
	_clear_foes()
	(w.get("daynight") as Node).call("set_hour", 11.0)
	(w.get("weather") as Node).call("set_state", "clear", true)
	if not w.get_tree().process_frame.is_connected(_tick):
		w.get_tree().process_frame.connect(_tick)
	await _wait(1.0)
	var parts := OS.get_environment("GM_PART").split(",", false)
	if "huy_dao" in parts:
		await _part_huy_dao()
		if not (Engine.get_meta("khung_huy") as Dictionary).has("done"):
			return      # đang đổi cảnh, lượt sau chạy tiếp
	if "khuon" in parts:
		await _part_khuon()
	if "tau" in parts:
		await _part_tau()
	if "trum" in parts:
		await _part_trum()
	if "nhanh" in parts:
		await _part_nhanh()
	if "dao" in parts or "len" in parts or "bo" in parts:
		await _part_dao("len" in parts or "bo" in parts, "bo" in parts)
	if "di" in parts:
		await _part_di()
	if "mesh" in parts:
		_part_mesh()
	if "dao_so" in parts:
		await _part_dao_so()
	if "huy" in parts:
		await _part_huy()
	await _wait(1.0)
	print("KHUNG bo_nho tinh=%.1f MB video=%.1f MB doi_tuong=%d nut=%d mo_coi=%d" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])
	print("KHUNG OK")
	w.get_tree().quit()


static func _tick() -> void:
	var now := Time.get_ticks_usec()
	if _last > 0:
		_frames.append((now - _last) / 1000.0)
		_tags.append(str(_tag.call()) if _tag.is_valid() else "")
	_last = now


static func _reset() -> void:
	_frames.clear()
	_tags.clear()


## "lâu nhất X ms, quá 25 ms: n, quá 35 ms: m" của các khung từ lần _reset() gần nhất.
static func _stats() -> String:
	var worst := 0.0
	var a := 0
	var b := 0
	for ms: float in _frames:
		worst = maxf(worst, ms)
		a += 1 if ms > 25.0 else 0
		b += 1 if ms > 35.0 else 0
	return "worst=%.1f over25=%d over35=%d frames=%d" % [worst, a, b, _frames.size()]


static func _top(n: int) -> String:
	var order := range(_frames.size())
	order.sort_custom(func(i: int, j: int) -> bool: return float(_frames[i]) > float(_frames[j]))
	var out: Array = []
	for k in mini(n, order.size()):
		out.append("%.0f(%s)" % [_frames[order[k]], _tags[order[k]]])
	return " ".join(out)


static func _wait(s: float) -> void:
	await w.get_tree().create_timer(s).timeout


static func _clear_foes() -> void:
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()


static func _at_sea() -> void:
	var ship: Ship = w.get("player_ship")
	ship.global_position = Vector3(600, 0, -1200)
	ship.anchored = true
	w.call("_enter_sail")


# ---------- Sinh tàu ----------

## Mỗi con tàu gặp lần đầu (khuôn chưa có). Đặt người chơi vào đúng tình huống rồi để game tự thả.
static func _part_trum() -> void:
	_at_sea()
	Game.legends = []
	await _wait(2.0)
	for lap in 2:
		_clear_foes()
		w.set("general", null)
		ShipBuilder._templates.clear()
		await _wait(0.5)
		_reset()
		w.set("_general_t", 0.0)
		var left := 10.0
		while left > 0.0 and not is_instance_valid(w.get("general")):
			await _wait(0.1)
			left -= 0.1
		await _wait(0.6)
		print("KHUNG trum/tuong", lap, " ra=", is_instance_valid(w.get("general")), " sau ", snappedf(10.0 - left, 0.1), " s ", _stats(), " ", _top(3))
	w.set("_general_t", 1e9)
	for id: String in Legends.LIST:
		_clear_foes()
		(w.get("bosses") as Dictionary).clear()
		ShipBuilder._templates.clear()
		var ship: Ship = w.get("player_ship")
		var to := (Vector3(600, 0, -1200) - Legends.lair(id)).normalized()
		ship.global_position = Legends.lair(id) + to * (Legends.appear_r(id) + 60.0)
		await _wait(3.0)
		_reset()
		ship.global_position = Legends.lair(id) + to * (Legends.appear_r(id) - 30.0)
		var left := 10.0
		while left > 0.0 and not (w.get("bosses") as Dictionary).has(id):
			await _wait(0.1)
			left -= 0.1
		await _wait(0.6)
		var b: Variant = (w.get("bosses") as Dictionary).get(id)
		print("KHUNG trum/", id, " ra=", is_instance_valid(b), " sau ", snappedf(10.0 - left, 0.1), " s ", _stats(), " ", _top(3), "" if not is_instance_valid(b) else " hp=%d nguoi=%d/%d ten=%s" % [(b as Ship).max_hp, (b as Ship).crew_count, (b as Ship).crew_max, (b as Ship).display_name])


static func _part_tau() -> void:
	_at_sea()
	await _wait(2.0)
	_reset()
	await _wait(3.0)
	print("KHUNG tau/nen ", _stats())
	ShipBuilder._templates.clear()
	var all_worst: Array = []
	for lap in 3:
		for t in Game.SHIPS.size():
			_clear_foes()
			await _wait(0.4)
			w.set("spawn_tier", t)
			seed(1000 + lap * 100 + t)
			_reset()
			var before := ShipBuilder._templates.size()
			w.set("_spawn_t", 0.0)
			var left := 8.0
			while left > 0.0 and (w.get("enemies") as Array).is_empty():
				await _wait(0.05)
				left -= 0.05
			await _wait(1.6)
			var who: Array = []
			for e: Ship in w.get("enemies"):
				who.append("%s/%s@%s" % [e.spec["id"], e.faction, e.nation])
			var worst := 0.0
			for ms: float in _frames:
				worst = maxf(worst, ms)
			all_worst.append(worst)
			print("KHUNG tau ", " + ".join(who), " khuon_moi=", ShipBuilder._templates.size() - before, " ", _stats(), " cho=", snappedf(8.0 - left, 0.05), "s")
	all_worst.sort()
	print("KHUNG tau/tong luot=", all_worst.size(), " worst=", snappedf(all_worst[-1], 0.1), " trung_vi=", snappedf(all_worst[all_worst.size() / 2], 0.1),
		" qua35=", all_worst.filter(func(x: float) -> bool: return x > 35.0).size())
	w.set("spawn_tier", -1)
	_clear_foes()


# ---------- Đi nhanh ----------

static func _part_nhanh() -> void:
	var fade: ColorRect = (w.get("hud") as Node).get("_fade")
	var only := OS.get_environment("GM_ISLE").split(",", false)
	var seen_all: Array = []
	for isl: Island in w.get("islands"):
		var id := str(isl.def["id"])
		if not isl.has_port or not only.is_empty() and not id in only or only.is_empty() and isl is not BigIsle:
			continue
		if not id in Game.discovered:
			Game.discovered.append(id)
		var ship: Ship = w.get("player_ship")
		_clear_foes()
		# Từ ngoài khơi, xa mọi đảo lớn.
		ship.global_position = isl.position + Vector3(isl.bound + 5200.0, 0, 0)
		ship.anchored = true
		w.call("_enter_sail")
		await _wait(1.5)
		var chua: bool = isl.deferred
		_tag = func() -> String: return "den" if fade.color.a > 0.98 else "thay"
		_reset()
		var t0 := Time.get_ticks_msec()
		await w.call("fast_travel_to", isl)
		var secs := (Time.get_ticks_msec() - t0) / 1000.0
		await _wait(4.0)
		var seen: Array = []
		var dark: Array = []
		for i in _frames.size():
			(dark if _tags[i] == "den" else seen).append(_frames[i])
		seen.sort()
		dark.sort()
		seen_all.append(seen[-1])
		print("KHUNG nhanh/", id, " chua_dung=", chua, " mat ", snappedf(secs, 0.1), " s | THAY worst=", snappedf(seen[-1], 0.1), " qua35=", seen.filter(func(x: float) -> bool: return x > 35.0).size(),
			" top ", seen.slice(-4).map(func(x: float) -> int: return int(x)), " | den worst=", snappedf(dark[-1], 0.1) if not dark.is_empty() else -1.0)
		_tag = Callable()
	print("KHUNG nhanh/tong worst=", snappedf(seen_all.max(), 0.1))


# ---------- Đảo lớn ----------

static func _isles() -> Array:
	var only := OS.get_environment("GM_ISLE").split(",", false)
	var out: Array = []
	for i: Island in w.get("islands"):
		if i is BigIsle and (only.is_empty() or str(i.def["id"]) in only):
			out.append(i)
	return out


static func _part_dao(land: bool, walk: bool) -> void:
	var bt: GDScript = load("res://tools/big_isle_test.gd")
	bt.set("w", w)
	bt.set("ch", w.get("character"))
	bt.set("hud", w.get("hud"))
	for b: BigIsle in _isles():
		var id := str(b.def["id"])
		var ship: Ship = w.get("player_ship")
		var ch: PlayerCharacter
		var dir: Vector2 = bt.call("_approach", b)
		var d3 := Vector3(dir.x, 0, dir.y)
		# Tới tầm nhìn mặt đất trước (lưới thô), rồi mới vào tầm dựng nhà cửa: tách hai việc.
		ship.global_position = b.position + d3 * (b.bound + BigIsle.BUILD_R + 500.0)
		ship.anchored = true
		w.call("_enter_sail")
		await _wait(5.0)
		ship.global_position = b.position + d3 * (b.bound + 1800.0)
		_tag = func() -> String: return str(b.step_log[-1][0]) if not b.step_log.is_empty() else "-"
		_reset()
		var t0 := Time.get_ticks_msec()
		while b.deferred and Time.get_ticks_msec() - t0 < 60000:
			await _wait(0.05)
		var secs := (Time.get_ticks_msec() - t0) / 1000.0
		await _wait(1.0)
		print("KHUNG dao/", id, "/dung ", _stats(), " trong ", snappedf(secs, 0.1), "s")
		print("KHUNG dao/", id, "/dung lau nhat: ", _top(8))
		# Chạy tàu vào bến với tốc độ thật nhân 6 (bờ, ô đất mịn, đáy biển hiện dần).
		_tag = Callable()
		_reset()
		var stop := b.bound + 60.0 if not b.has_port else Vector2(b.mooring.origin.x - b.position.x, b.mooring.origin.z - b.position.z).length() + 40.0
		var r := b.bound + 1800.0
		while r > stop:
			r = maxf(stop, r - 110.0 * minf(w.get_process_delta_time(), 0.05))
			ship.global_position = b.position + d3 * r
			await w.get_tree().process_frame
		print("KHUNG dao/", id, "/tau_vao ", _stats(), " ", _top(4))
		if not land:
			continue
		# Lên bờ như người chơi bấm cập bến.
		_reset()
		var start: Vector2
		if b.has_port:
			w.call("_do_land", {"type": "port", "island": b})
			start = b._cp(-30.0, 0.0)
		else:
			var jl: Vector2 = (bt.call("_landing", b) as Dictionary)["pos"]
			w.call("_do_land", {"type": "beach", "island": b, "point": bt.call("_g", b, jl)})
			start = jl
		await _wait(2.0)
		ch = w.get("character")
		print("KHUNG dao/", id, "/len_bo ", _stats(), " ", _top(4))
		if not walk:
			continue
		# Chạy bộ theo các đoạn lối mòn nối tiếp nhau (không dịch chuyển tức thì quá 12 m mỗi khung).
		var path: Array = [start]
		for sg: Array in b.trails:
			path.append(sg[0])
			path.append(sg[1])
		_tag = func() -> String: return str(Vector2i(int(ch.global_position.x - b.position.x), int(ch.global_position.z - b.position.z))) if is_instance_valid(ch) else "?"
		_reset()
		var at := start
		for q: Vector2 in path:
			if q.distance_to(at) > 400.0:
				continue          # hai lối không nối nhau
			while at.distance_to(q) > 0.5:
				at = at.move_toward(q, 25.0 * minf(w.get_process_delta_time(), 0.05))
				if not is_instance_valid(ch):
					ch = w.get("character")     # nút nhân vật vừa được tạo lại (hồi sinh, lên / xuống tàu)
				ch.hp = 100.0
				ch.global_position = bt.call("_g", b, at, 0.15)
				ch.velocity = Vector3.ZERO
				await w.get_tree().process_frame
		print("KHUNG dao/", id, "/di_bo ", _stats(), " ", _top(6))
		_tag = Callable()


static var _pipe := 0
static var _nodes := 0

static func _pipes() -> int:
	var n := 0
	for k in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW]:
		n += RenderingServer.get_rendering_info(k)
	return n


static func _why() -> String:
	var p := _pipes()
	var n := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var s := "pipe+%d node%+d script=%.0f vl=%.0f mesh=%d" % [p - _pipe, n - _nodes, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, GeoKit._jobs.size()]
	_pipe = p
	_nodes = n
	return s


static func _part_di() -> void:
	var ids := OS.get_environment("GM_ISLE") if OS.get_environment("GM_ISLE") != "" else "binh_minh"
	for isl: Island in w.get("islands"):
		if not str(isl.def["id"]) in ids.split(",") or isl.homes.is_empty():
			continue
		_tag = Callable()
		w.call("_enter_sail")
		(w.get("player_ship") as Ship).global_transform = w.call("mooring_for", isl, w.get("player_ship"))
		await _wait(4.0)
		w.call("_do_land", {"type": "port", "island": isl})
		await _wait(3.0)
		var ch: PlayerCharacter = w.get("character")
		var left: Array = isl.homes.map(func(h: Dictionary) -> Vector3: return isl.position + (h["at"] as Vector3) + Basis(Vector3.UP, h["yaw"]) * Vector3(0, 0, float(h["D"]) * 0.5 + 2.0))
		var at := ch.global_position
		for lap in 2:
			_tag = _why
			_reset()
			var todo := left.duplicate()
			for k in mini(40, todo.size()):
				var best := 0
				for i in todo.size():
					if (todo[i] as Vector3).distance_to(at) < (todo[best] as Vector3).distance_to(at):
						best = i
				var q: Vector3 = todo.pop_at(best)
				while Vector2(q.x - at.x, q.z - at.z).length() > 0.4:
					at = at.move_toward(q, 8.0 * minf(w.get_process_delta_time(), 0.05))
					at.y = maxf(float(w.call("terrain_height", at)), 0.3)
					ch.hp = 100.0
					ch.velocity = Vector3.ZERO
					ch.global_position = at + Vector3(0, 0.1, 0)
					ch.cam_yaw = atan2(-(q.x - at.x), -(q.z - at.z))
					await w.get_tree().process_frame
			print("KHUNG di/%s luot %d %s | %s" % [isl.def["id"], lap, _stats(), _top(14)])
		_tag = Callable()


# ---------- So hình dựng ra ----------

static func _mesh_sig(m: Mesh) -> Array:
	var v := 0
	var h := 0
	if m == null:
		return [0, 0]
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		v += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		h = hash([h, a, m.surface_get_material(s) != null])
	return [v, h]


## Đi hết cây nút: [số nút, số đỉnh, mã băm (tên, loại, vị trí, hình, MultiMesh, đèn)].
static func _tree_sig(root: Node) -> Array:
	var n := 0
	var v := 0
	var h := 0
	var st: Array = [root]
	while not st.is_empty():
		var nd: Node = st.pop_back()
		n += 1
		var row: Array = [str(nd.name) if not str(nd.name).begins_with("@") else "", nd.get_class()]
		if nd is Node3D and nd != root:
			row.append((nd as Node3D).transform)
		if nd is MeshInstance3D:
			var ms := _mesh_sig((nd as MeshInstance3D).mesh)
			v += int(ms[0])
			row.append(ms)
		if nd is MultiMeshInstance3D:
			var mm := (nd as MultiMeshInstance3D).multimesh
			row.append([mm.instance_count, mm.buffer, _mesh_sig(mm.mesh)])
		if nd is GeometryInstance3D:
			row.append([(nd as GeometryInstance3D).visibility_range_end, (nd as GeometryInstance3D).cast_shadow, (nd as GeometryInstance3D).material_override != null])
		if nd is OmniLight3D:
			row.append([(nd as OmniLight3D).omni_range, (nd as OmniLight3D).light_energy, (nd as OmniLight3D).light_color])
		h = hash([h, row])
		var kids := nd.get_children()
		kids.reverse()
		st.append_array(kids)
	return [n, v, h]


static func _part_khuon() -> void:
	ShipBuilder._templates.clear()
	var sb: GDScript = load("res://scripts/ship_builder.gd")
	var paced := OS.get_environment("GM_RAI") == "1"
	for base: Dictionary in Game.SHIPS:
		for fac: Array in [["player", ""], ["pirate", "ca_nham"], ["merchant", "dong_lam"], ["navy", "xich_thach"], ["pirate", ""]]:
			var s: Dictionary = base.duplicate()
			var frames := 0
			if paced and str(fac[0]) != "player":
				while not sb.call("prepare", s, str(fac[0]) + ("@" + str(fac[1]) if str(fac[1]) != "" else "")):
					frames += 1
					await w.get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			var e := Ship.new()
			w.add_child(e)
			e.setup(s, fac[0], fac[1])
			var t1 := Time.get_ticks_usec()
			seed(7)
			var sts := Crew.stations(e)
			var spots := Crew.activity_spots(e)
			var t2 := Time.get_ticks_usec()
			var data := {}
			for k: String in e.built:
				if not k in ["root", "hold", "flag", "wheel", "door_nodes", "sails"]:
					data[k] = e.built[k]
			var ts := _tree_sig(e.visual)
			print("KHUON ", s["id"], " ", fac[0], "@", fac[1], " nut=", ts[0], " dinh=", ts[1], " hinh=", ts[2], " du_lieu=", hash(var_to_str(data)), " vat_can=", e.obstacles.size(), "/", (e.built["obstacles_hold"] as Array).size(),
				" phao=", (e.built["muzzles_l"] as Array).size(), "/", (e.built["muzzles_r"] as Array).size(), " buom=", (e.built["sails"] as Array).size(), " tram=", sts.size(), ":", hash(var_to_str(sts)), " viec=", hash(var_to_str(spots)))
			print("KHUON_MS ", s["id"], " ", fac[0], "@", fac[1], " dung=", snappedf((t1 - t0) / 1000.0, 0.1), " tram=", snappedf((t2 - t1) / 1000.0, 0.1), " khung_cho=", frames)
			e.queue_free()
			await w.get_tree().process_frame


## Các mesh dùng chung mà đảo dựng: nhà, tháp pháo đài, model gộp cho MultiMesh.
static func _part_mesh() -> void:
	for h: Array in [[4, 6, 1, false, 1], [6, 6, 2, true, 50], [4, 4, 1, false, 62], [6, 8, 2, true, 6], [4, 8, 1, true, 63]]:
		var m := Island.house_mesh(h[0], h[1], h[2], h[3], h[4])
		var row: Array = []
		for s in m.get_surface_count():
			row.append([m.surface_get_format(s), m.surface_get_material(s).resource_name])
		print("MESH nha ", h, " ", _mesh_sig(m), " mat=", m.get_surface_count(), ":", hash(row))
	print("MESH thap ", _mesh_sig(Island.fort_tower_mesh()))
	var keys := Island._merged_cache.keys()
	keys.sort()
	for k: String in keys:
		print("MESH gop ", k.get_file(), " ", _mesh_sig(Island._merged_cache[k]))


static func _part_dao_so() -> void:
	for b: BigIsle in _isles():
		var id := str(b.def["id"])
		if OS.get_environment("GM_RAI") == "1":
			(w.get("player_ship") as Ship).global_position = b.position + Vector3(b.bound + 1800.0, 0, 0)
			w.call("_enter_sail")
			while b.deferred:
				await w.get_tree().process_frame
		else:
			b.ensure_built()
		await w.get_tree().process_frame
		var cls := {}
		var shapes := 0
		for nd: Node in b.find_children("*", "", true, false):
			cls[nd.get_class()] = int(cls.get(nd.get_class(), 0)) + 1
		shapes = PhysicsServer3D.body_get_shape_count(b._prop_body)
		var sh := 0
		for i in shapes:
			var sx := PhysicsServer3D.body_get_shape_transform(b._prop_body, i)
			var rid := PhysicsServer3D.body_get_shape(b._prop_body, i)
			var data: Variant = PhysicsServer3D.shape_get_data(rid)
			sh = hash([sh, sx, PhysicsServer3D.shape_get_type(rid), data])
		var stat: Array = []
		# Hình tĩnh trực tiếp của đảo; người / thú có trạng thái chạy nên chỉ đếm và lấy vị trí.
		var n := 0
		var v := 0
		var h := 0
		for ch: Node in b.get_children():
			if ch is MeshInstance3D or ch is MultiMeshInstance3D or ch is StaticBody3D:
				var ts := _tree_sig(ch)
				n += int(ts[0])
				v += int(ts[1])
				h = hash([h, ts])
		var people: Array = []
		for nn: Node3D in b.npcs:
			people.append([nn.position.snapped(Vector3.ONE * 0.01), str(nn.get("display_name"))])
		for c: Dictionary in b.chests:
			people.append((c["node"] as Node3D).position.snapped(Vector3.ONE * 0.01))
		stat = [b.obstacles.size(), b.built_spots.size(), b._occ.size(), b._blocked.size(), b._strips.size(), b.walk_pts.size(), b.settle_sites.size()]
		print("DAOSO ", id, " con=", b.get_child_count(), " nut_tinh=", n, " dinh=", v, " hinh=", h, " va_cham=", shapes, ":", sh, " so=", stat, " vat_can=", hash(var_to_str(b.obstacles)), " nguoi=", b.npcs.size(), " ruong=", b.chests.size(), " trai=", b.camps.size(), " nha=", b.houses_built, " vi_tri=", hash(people))
		print("DAOSO ", id, " loai=", cls)
		await _wait(1.0)
		for pb: Node3D in w.get("batteries"):
			if pb.get("isl") == b:
				print("DAOSO ", id, " phao_cang ", _tree_sig(pb), " mat_hinh=", pb.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh == null).size())
		await _crowd_sig(b)


## Đám đông của thị trấn: lưới đường đi, từng người (loại, chỗ đứng / nút xuất phát, tên), không tính chỗ đang đi tới.
static func _crowd_sig(b: BigIsle) -> void:
	for cr: Crowd in w.get("crowds"):
		if cr.isl != b:
			continue
		var n := 0
		while not cr.ready_done and n < 600:
			await w.get_tree().process_frame
			n += 1
		var who: Array = []
		for c: Crowd.Citizen in cr.people:
			who.append([c.kind, c.spot.snapped(Vector3.ONE * 0.01), c.display_name, c.lines, c.speed, c.patrol, c.human.outfit if "outfit" in c.human else ""])
		print("DAOSO ", b.def["id"], " dam_dong nut=", cr.nodes.size(), " duong=", hash([cr.nodes, cr.links]), " nguoi=", cr.people.size(), ":", hash(who), " npc=", b.npcs.size())


## Đổi cảnh (về menu, tải save) đúng lúc đảo lớn đang dựng dở, ở nhiều mốc: vào lại thì không còn node mồ côi.
static func _part_huy_dao() -> void:
	var stops := [1, 4, 9, 15, 22, 30, 38, 48, 1000, 1001, 1002]      # số bước đã xong; từ 1000: xong nhà, đám đông dựng dở ở 3 mốc khung
	var st: Dictionary = Engine.get_meta("khung_huy", {"i": 0, "bad": 0, "base": -1})
	Engine.set_meta("khung_huy", st)
	await _wait(1.0)
	var left := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if int(st["base"]) < 0:
		st["base"] = left
	else:
		print("KHUNG huy_dao buoc=", stops[int(st["i"]) - 1], " mo_coi=", left - int(st["base"]))
		st["bad"] = int(st["bad"]) + (1 if left != int(st["base"]) else 0)
	if int(st["i"]) >= stops.size():
		print("KHUNG huy_dao ", "OK" if int(st["bad"]) == 0 else "FAIL %d" % int(st["bad"]))
		st["done"] = true
		return
	var stop := int(stops[int(st["i"])])
	st["i"] = int(st["i"]) + 1
	var b: BigIsle = _isles()[0]
	(w.get("player_ship") as Ship).global_position = b.position + Vector3(b.bound + 1800.0, 0, 0)
	w.call("_enter_sail")
	while b.deferred and b._stage < stop:
		await w.get_tree().process_frame
	for k in 4 + maxi(stop - 999, 0) * 3:
		await w.get_tree().process_frame
	print("KHUNG huy_dao doi canh o buoc ", b._stage, " viec_luong_phu=", b._jobs.size(), " con_dung=", b.deferred)
	var tree := w.get_tree()
	tree.change_scene_to_file("res://main.tscn")
	await tree.create_timer(1e6).timeout      # thế giới cũ sắp bị xoá: đừng chạy tiếp xuống lệnh thoát


# ---------- Huỷ giữa chừng ----------

## Bỏ dở giữa chừng ở nhiều mốc khác nhau: không được để lại nút mồ côi; cần ngay khi đang dựng dở thì phải ra đúng con tàu.
static func _part_huy() -> void:
	var sb: GDScript = load("res://scripts/ship_builder.gd")
	_at_sea()
	_clear_foes()
	w.set("_spawn_t", 1e9)
	await _wait(1.0)
	var orphans := func() -> int: return int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var base: int = orphans.call()
	var bad := 0
	# 1. Tắt thả tàu / đi xa đúng lúc đang dựng, ở từng mốc khung.
	for far: bool in [false, true]:
		for stop in [1, 2, 4, 8, 14, 20, 26, 32]:
			ShipBuilder._templates.clear()
			w.set("spawn_tier", 8)
			seed(77 + stop)
			w.set("_spawn_t", 5.0)
			w.call("_spawn_soon", true)
			for k in stop:
				await w.get_tree().process_frame
			var mid: int = orphans.call()
			var ship: Ship = w.get("player_ship")
			var home := ship.global_position
			if far:
				ship.global_position += Vector3(6000, 0, 0)
			else:
				w.set("_spawn_t", 1e9)
			for k2 in 4:
				await w.get_tree().process_frame
			ship.global_position = home
			w.set("_spawn_t", 1e9)
			await _wait(0.3)
			var left: int = orphans.call()
			var q: int = (w.get("_spawn_queue") as Array).size()
			print("KHUNG huy ", "di_xa" if far else "tat", " khung=", stop, " mo_coi_giua=", mid - base, " mo_coi_sau=", left - base, " hang_doi=", q, " tau=", (w.get("enemies") as Array).size())
			bad += 1 if left != base or q != 0 else 0
			_clear_foes()
			await _wait(0.2)
	# 2. Có chỗ cần đúng loại tàu đó ngay khi khuôn đang dựng dở, và cần loại khác.
	var spec: Dictionary = (Game.SHIPS[8] as Dictionary).duplicate()
	var sigs: Array = []
	for stop2 in [0, 3, 9]:
		ShipBuilder._templates.clear()
		for k3 in stop2:
			sb.call("prepare", spec, "navy@dong_lam")
			await w.get_tree().process_frame
		var other: Dictionary = ShipBuilder.build((Game.SHIPS[2] as Dictionary).duplicate(), "pirate@ca_nham")
		(other["root"] as Node).free()
		var got: Dictionary = ShipBuilder.build(spec, "navy@dong_lam")
		sigs.append(_tree_sig(got["root"]))
		(got["root"] as Node).free()
	bad += 0 if sigs[0] == sigs[1] and sigs[1] == sigs[2] else 1
	bad += 0 if int(orphans.call()) == base else 1
	print("KHUNG huy can_ngay giong_nhau=", sigs[0] == sigs[1] and sigs[1] == sigs[2], " mo_coi=", int(orphans.call()) - base)
	w.set("spawn_tier", -1)
	# 3. Thoát game khi khuôn đang dựng dở (world._exit_tree phải dọn).
	ShipBuilder._templates.clear()
	for k4 in 5:
		sb.call("prepare", spec, "navy@dong_lam")
	print("KHUNG huy ", "OK" if bad == 0 else "FAIL %d" % bad)
