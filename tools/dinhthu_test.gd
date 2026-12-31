extends RefCounted
## GM_SCENE=dinhthu: nhà dân và dinh thự mọi cảng không đè nhau, không đè đồ khác; vào một dinh thự, mọi phòng có đồ, lính, đường đi.
## GM_PART=ve: giá vẽ và giá dựng (số node, lưới, tam giác, vật liệu, lượt vẽ từng chỗ đứng, bước dựng lâu nhất); lượt vẽ chỉ có khi mở cửa sổ.
## GM_PART=do: chỉ đo chỗ đặt. GM_NHA=<đảo>: vào dinh thự của đảo nào (mặc định binh_minh).

var w: Node
var bad := 0


func _ok(c: bool, s: String) -> void:
	print("DINHTHU ", "OK   " if c else "FAIL ", s)   # no-tr
	if not c:
		bad += 1


static func _obb(h: Dictionary) -> Array:
	var y: float = h["yaw"]
	return [Vector2((h["at"] as Vector3).x, (h["at"] as Vector3).z), Vector2(cos(y), -sin(y)), float(h["W"]) * 0.5, float(h["D"]) * 0.5]


## Hai hình chữ nhật chồng nhau sâu bao nhiêu (m), <= 0 là rời.
static func _deep(a: Array, b: Array) -> float:
	var best := 1e9
	var d: Vector2 = (b[0] as Vector2) - (a[0] as Vector2)
	for q: Array in [a, b]:
		for k in 2:
			var ax: Vector2 = q[1] if k == 0 else Vector2(-(q[1] as Vector2).y, (q[1] as Vector2).x)
			var r := 0.0
			for o: Array in [a, b]:
				var ox: Vector2 = o[1]
				r += absf(ax.dot(ox)) * float(o[2]) + absf(ax.dot(Vector2(-ox.y, ox.x))) * float(o[3])
			best = minf(best, r - absf(d.dot(ax)))
	return best


func sites() -> void:
	var total := 0
	var big := 0
	var hit := 0
	for isl: Island in w.islands:
		if isl is BigIsle and Manor.wants(isl):       # đảo lớn dựng dần: dựng nốt để đo
			(isl as BigIsle).ensure_built()
			for e: Array in (isl as BigIsle).step_log:
				if int(e[1]) > 25:
					print("DINHTHU   %s bước %s %d ms" % [isl.name, e[0], e[1]])   # no-tr
			_ok(isl.has_meta("manor") and not _home(isl).is_empty(), "%s có dinh thự" % isl.name)
		if isl.homes.is_empty():
			continue
		var wd := 0.0
		for i in isl.homes.size():
			var A := _obb(isl.homes[i])
			wd += float(isl.homes[i]["W"]) * float(isl.homes[i]["D"])
			for j in range(i + 1, isl.homes.size()):
				var B := _obb(isl.homes[j])
				if (A[0] as Vector2).distance_to(B[0]) > 24.0:
					continue
				var dp := _deep(A, B)
				if dp > 0.05:
					hit += 1
					print("DINHTHU   chồng %s: %s / %s sâu %.2f" % [isl.name, isl.homes[i]["id"], isl.homes[j]["id"], dp])   # no-tr
		total += isl.homes.size()
		var s := "không"
		if isl.has_meta("manor"):
			var m: Dictionary = isl.get_meta("manor")
			big += 1
			var c: Vector2 = m["c"]
			var yard := [c, Vector2(cos(m["yaw"]), -sin(m["yaw"])), Manor.YX - 0.4, (Manor.YZ1 - Manor.YZ0) * 0.5 - 0.4]
			var inn := 0
			for o: Array in isl._occ:
				if _deep(yard, o) > 0.1:
					var l := Manor._local(m, o[0])
					if absf(l.x) > Manor.YX + 0.6 or l.y < Manor.YZ0 - 0.6 or l.y > Manor.YZ1 + 0.6:
						inn += 1
						print("DINHTHU   %s: vật lấn sân ở %s cỡ %.1f x %.1f" % [isl.name, l, o[2], o[3]])   # no-tr
			hit += inn
			var lo := 1e9
			var hi := -1e9
			for k in 16:
				var q := Manor.to_isl(m, [-14.0, 14.0, 0.0, 9.0][k % 4], [-11.0, 17.0, 10.0, -3.0][k / 4])
				var y := isl.height_at(isl.position.x + q.x, isl.position.z + q.y)
				lo = minf(lo, y)
				hi = maxf(hi, y)
			s = "cách tâm phố %.0f m, cao %.1f, sân lệch %.2f..%.2f" % [c.distance_to(isl.town_center), m["y"], lo - float(m["y"]), hi - float(m["y"])]
			if lo < float(m["y"]) - 0.35 or hi > float(m["y"]) + 0.35:
				hit += 1
		print("DINHTHU %s: %d nhà, sàn trung bình %.0f m2, dinh thự: %s" % [isl.name, isl.homes.size(), wd / isl.homes.size(), s])   # no-tr
	_ok(hit == 0, "không nhà nào chồng nhau hay lấn sân dinh thự (%d nhà, lỗi %d)" % [total, hit])
	_ok(big >= 8, "%d cảng có dinh thự" % big)


func run(world: Node) -> void:
	w = world
	w._spawn_t = 1e9
	w._general_t = 1e9
	w._sea_t = 1e9
	await w.get_tree().create_timer(1.0).timeout
	var part := OS.get_environment("GM_PART")
	if part == "anh":
		await photos()
	elif part == "ve":
		await cost()
	else:
		sites()
		if part != "do":
			await inside()
	print("DINHTHU ", "OK" if bad == 0 else "FAIL (%d)" % bad)   # no-tr
	w.get_tree().quit(0 if bad == 0 else 1)


func _isl(id: String) -> Island:
	for isl: Island in w.islands:
		if isl.name == id:
			return isl
	return null


func _home(isl: Island) -> Dictionary:
	for h: Dictionary in isl.homes:
		if HouseShell.manor(h):
			return h
	return {}


## Ảnh ngoài sân (máy quay rời) và từng phòng (máy quay của người chơi). GM_NHA: danh sách đảo.
func photos() -> void:
	var T: Script = load("res://tools/trom_test.gd")
	await T.call("_begin", w, w.islands[0])
	T.call("_quiet", w)
	T.call("_clear_street", w, true)
	var ids := OS.get_environment("GM_NHA")
	for id: String in (ids if ids != "" else "binh_minh").split(","):
		var isl := _isl(id)
		var h := _home(isl)
		if h.is_empty():
			continue
		w.daynight.call("set_hour", 9.5)
		var L: Dictionary = await T.call("_at", w, [isl, h], "truoc", 3.2, [])
		var xf: Transform3D = L["xf"]
		var cam := Camera3D.new()
		cam.far = 4000.0
		cam.fov = 60.0
		w.add_child(cam)
		cam.current = true
		w.hud.visible = false
		for q: Array in [["cong", Vector3(3, 2.2, 30), Vector3(0, 3.5, 0)], ["san", Vector3(-11, 2.0, 15), Vector3(1, 3.2, 3)], ["cao", Vector3(24, 19, 32), Vector3(0, 1, 2)], ["sau", Vector3(12.5, 2.0, -10.6), Vector3(0, 3, -4)]]:
			cam.global_position = xf * (q[1] as Vector3)
			cam.look_at(xf * (q[2] as Vector3))
			await w._wait(1.0)
			await w._shot("%s_%s" % [id, q[0]])
		var tc := isl.position + Vector3(isl.town_center.x, 0, isl.town_center.y)
		cam.global_position = tc + Vector3(30, 55, 60)
		cam.look_at(tc + Vector3(-5, 0, -5))
		await w._wait(1.5)
		await w._shot("%s_pho" % id)
		cam.queue_free()
		w.character.camera.current = true
		for f in int(h["floors"]):
			var r: HouseKit.Rm = L["rooms"][f]
			for i in r.zones.size():
				var rc: Rect2 = r.zones[i]["r"]
				var c := rc.get_center()
				var cell := r.near_cell(c + rc.size * Vector2(0.28, 0.28), 14)
				if cell.x < 0:
					continue
				var p: Vector2 = r.grid.get_point_position(cell)
				w.character.place(xf * Vector3(p.x, f * float(L["sto"]) + 0.05, p.y), 0.0)
				var d := xf.basis * Vector3(c.x - p.x, 0, c.y - p.y)
				w.character.cam_yaw = atan2(-d.x, -d.z)
				w.character.cam_pitch = -0.22
				await w._wait(0.8)
				await w._shot("%s_%d%s" % [id, f, r.zones[i]["t"]])
		w.hud.visible = true


static func _tally(n: Node, o: Dictionary) -> void:
	o["node"] = int(o.get("node", 0)) + 1
	var k := n.get_class()
	o[k] = int(o.get(k, 0)) + 1
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			o["mat_khoi"] = int(o.get("mat_khoi", 0)) + 1
			if mi.mesh is ArrayMesh:
				o["tam_giac"] = int(o.get("tam_giac", 0)) + (maxi((mi.mesh as ArrayMesh).surface_get_array_index_len(i), 0) if (mi.mesh as ArrayMesh).surface_get_array_index_len(i) > 0 else (mi.mesh as ArrayMesh).surface_get_array_len(i)) / 3
			var mt := mi.get_active_material(i)
			if mt != null:
				(o.get_or_add("vat_lieu", {}) as Dictionary)[mt] = 1
		if mi.visibility_range_end <= 0.0:
			o["khong_gioi_han_xa"] = int(o.get("khong_gioi_han_xa", 0)) + 1
	for c: Node in n.get_children():
		_tally(c, o)


func _say(what: String, n: Node) -> void:
	var o := {}
	_tally(n, o)
	if o.has("vat_lieu"):
		o["vat_lieu"] = (o["vat_lieu"] as Dictionary).size()
	print("DINHTHU ve %s %s" % [what, o])


func _draws(what: String) -> void:
	await w._wait(0.7)
	var d := 0
	var t := 0
	for i in 10:
		await w.get_tree().process_frame
		d += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		t += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("DINHTHU ve %s: draws=%d prims=%dk" % [what, d / 10, t / 10000])


## GM_ANH=1: chụp cùng góc để so trước / sau.
func cost() -> void:
	var T: Script = load("res://tools/trom_test.gd")
	await T.call("_begin", w, w.islands[0])
	T.call("_quiet", w)
	T.call("_clear_street", w, true)
	w.daynight.call("set_hour", 11.0)
	w.hud.visible = false
	var isl := _isl(OS.get_environment("GM_NHA") if OS.get_environment("GM_NHA") != "" else "binh_minh")
	var h := _home(isl)
	var B: Burglary = w.halls.homes
	var n0 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	while not HouseKit.warm():      # trong game mô hình đã nạp xong ở luồng phụ từ lúc vào phố
		await w.get_tree().process_frame
	B.slow.clear()
	var L: Dictionary = await T.call("_at", w, [isl, h], "truoc", 3.0, null)
	print("DINHTHU ve dung %s, buoc qua 6 ms: %s, node them %d" % [B.stats.get(h["id"], {}), B.slow, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - n0])
	for f in (L["rooms"] as Array).size():
		_say("tang_%d" % f, (L["rooms"][f] as HouseKit.Rm).root)
	_say("ca_nha", L["root"])
	var xf: Transform3D = L["xf"]
	var root: Node3D = L["root"]
	for q: Array in [["cong", Vector3(0, 0.1, 24.0), Vector3(0, 0, -1)], ["san", Vector3(-9, 0.1, 14), Vector3(0.6, 0, -1)], ["sanh", Vector3(0, 0.05, 5.6), Vector3(0, 0, -1)], ["sau", Vector3(10, 0.1, -10.5), Vector3(-0.5, 0, 1)]]:
		w.character.place(xf * (q[1] as Vector3), 0.0)
		var d := xf.basis * (q[2] as Vector3)
		w.character.cam_yaw = atan2(-d.x, -d.z)
		w.character.cam_pitch = -0.12
		await _draws(q[0])
		if OS.get_environment("GM_ANH") != "":
			await w._shot("ve_" + str(q[0]))
		root.visible = false
		await _draws(str(q[0]) + " (an ruot nha)")
		root.visible = true
	for f in int(h["floors"]):
		var r: HouseKit.Rm = L["rooms"][f]
		for i in r.zones.size():
			var rc: Rect2 = r.zones[i]["r"]
			var c := rc.get_center()
			var cell := r.near_cell(c + rc.size * Vector2(0.28, 0.28), 14)
			if cell.x < 0:
				continue
			var p: Vector2 = r.grid.get_point_position(cell)
			w.character.place(xf * Vector3(p.x, f * float(L["sto"]) + 0.05, p.y), 0.0)
			var d2 := xf.basis * Vector3(c.x - p.x, 0, c.y - p.y)
			w.character.cam_yaw = atan2(-d2.x, -d2.z)
			w.character.cam_pitch = -0.22
			await _draws("%d%s" % [f, r.zones[i]["t"]])
			if OS.get_environment("GM_ANH") != "":
				await w._shot("ve_%d%s" % [f, r.zones[i]["t"]])


func _calm() -> void:
	Game.notoriety = 0.0
	var B: Burglary = w.halls.homes
	B._hot = {}
	B._seen.clear()
	B._crime = 0.0


func inside() -> void:
	var T: Script = load("res://tools/trom_test.gd")
	await T.call("_begin", w, w.islands[0])
	T.call("_quiet", w)
	T.call("_clear_street", w, true)
	w.daynight.call("set_hour", 11.0)
	var B: Burglary = w.halls.homes
	var id := OS.get_environment("GM_NHA")
	var isl := _isl(id if id != "" else "binh_minh")
	var h := _home(isl)
	var L: Dictionary = await T.call("_at", w, [isl, h], "truoc", 3.0, null)
	var xf: Transform3D = L["xf"]
	# Phòng nào cũng tới được từ cửa.
	var rooms := 0
	var closed := 0
	for f in int(h["floors"]):
		var r: HouseKit.Rm = L["rooms"][f]
		var from := r.near_cell(Vector2(0, 5.6) if f == 0 else Vector2(-2.1, -4.0), 14)
		for z: Dictionary in r.zones:
			rooms += 1
			var c := r.near_cell((z["r"] as Rect2).get_center(), 14)
			if c.x < 0 or r.grid.get_point_path(from, c).is_empty():
				closed += 1
				print("DINHTHU   không vào được phòng %s tầng %d" % [z["t"], f])   # no-tr
	_ok(rooms >= 10 and closed == 0, "%d phòng, phòng nào cũng vào được" % rooms)
	_ok((L["holds"] as Array).size() >= 8 and (L["loot"] as Array).size() >= 8, "%d chỗ lục, %d món đồ" % [(L["holds"] as Array).size(), (L["loot"] as Array).size()])
	# Lính.
	var gin: Array = []
	for cr: HomeCrowd in L["crowds"]:
		for c: Node3D in cr.people:
			if Burglary._is_guard(c):
				gin.append([c, cr, {}])
	var mw: ManorWatch = isl.get_meta("manor_watch") if isl.has_meta("manor_watch") else null
	for i in 50:
		if mw != null and mw.ready_done:
			break
		await w._wait(0.2)
	_ok(gin.size() == 3 and mw != null and mw.people.size() == 4, "lính trong nhà %d, ngoài sân %d" % [gin.size(), mw.people.size() if mw != null else 0])
	# Người chơi đứng khuất ngoài tường rào, lính đi tuần 60 giây: trong nhà qua nhiều phòng, ngoài sân đi vòng, không chui vào đồ.
	var gm := Manor.to_isl(isl.get_meta("manor"), 0.0, 27.0)
	w.character.place(isl.position + Vector3(gm.x, isl.height_local(gm.x, gm.y) + 0.1, gm.y), 0.0)
	w.character.hidden = true
	var walk := {}
	var stuck := 0
	for i in 120:
		await w._wait(0.5)
		for g: Array in gin:
			if not is_instance_valid(g[0]):
				continue
			var cr: HomeCrowd = g[1]
			var p := cr._lp((g[0] as Node3D).global_position)
			var rm: HouseKit.Rm = L["rooms"][cr.fl]
			for zi in rm.zones.size():
				if (rm.zones[zi]["r"] as Rect2).has_point(p):
					g[2][zi] = true
			if cr.grid.is_point_solid(cr._cell(p)) and i % 10 == 0:
				stuck += 1
		for c: Node3D in mw.people:
			walk[c] = maxf(float(walk.get(c, 0.0)), 0.0) + 0.0
			if not c.has_meta("t0"):
				c.set_meta("t0", c.global_position)
			walk[c] = maxf(walk[c], (c.get_meta("t0") as Vector3).distance_to(c.global_position))
	var zs := gin.map(func(g: Array) -> int: return (g[2] as Dictionary).size())
	var ws := walk.values().map(func(v: float) -> int: return int(v))
	_ok(zs.max() >= 3 and zs.min() >= 1 and stuck <= 2, "lính trong nhà đi qua %s phòng, đứng trong đồ %d lần" % [zs, stuck])
	_ok(ws.filter(func(v: int) -> bool: return v > 12).size() == 2 and ws.filter(func(v: int) -> bool: return v < 2).size() == 2, "lính ngoài đi xa nhất %s m (2 đứng cổng, 2 đi tuần)" % [ws])
	w.character.hidden = false
	# Lảng vảng trong sân: bị quát trước, chưa truy nã; ở lì thì mới bị bắt.
	_calm()
	var B0 := B
	var yp := Manor.to_isl(isl.get_meta("manor"), 5.0, 13.6)
	var heat0 := -1.0
	var said := -1.0
	for i in 160:
		w.character.place(isl.position + Vector3(yp.x, float(isl.get_meta("manor")["y"]) + 0.05, yp.y), 0.0)
		await w._wait(0.25)
		if said < 0.0 and B0._t - B0._scold_t < 1.0:
			said = Game.notoriety
		if Game.notoriety > 0.0:
			heat0 = Game.notoriety
			break
	_ok(said == 0.0 and heat0 >= 0.9, "trong sân: quát trước (truy nã lúc đó %.1f), ở lì thì truy nã %.1f" % [said, heat0])
	# Bị lính trong nhà bắt gặp.
	for f: Node in w.combatants.duplicate():
		if f is Fighter and (f as Fighter).team == "enemy":
			w.combatants.erase(f)
			f.queue_free()
	mw.guards_fighting.clear()
	_calm()
	var g0: Array = gin.filter(func(g: Array) -> bool: return is_instance_valid(g[0]))[0]
	var gc: Node3D = g0[0]
	var ahead := gc.global_position + Vector3(sin(gc.rotation.y), 0, cos(gc.rotation.y)) * 1.5
	var rm0: HouseKit.Rm = L["rooms"][(g0[1] as HomeCrowd).fl]
	var pc := rm0.near_cell((g0[1] as HomeCrowd)._lp(ahead), 14)
	var pp: Vector2 = rm0.grid.get_point_position(pc)
	w.character.place((g0[1] as HomeCrowd).xf * Vector3(pp.x, 0.05, pp.y), 0.0)
	for i in 60:
		await w._wait(0.2)
		if Game.notoriety > 0.0:
			break
	await w._wait(0.3)
	_ok(Game.notoriety > Bounty.climb(0.0, 1.0) + 0.3 and Game.notoriety >= Bounty.climb(0.0, Burglary.HEAT_MANOR) - 0.05 and mw.guards_fighting.size() >= 1, "lính trong dinh thự bắt gặp: truy nã %.2f (nhà thường 1,0), %d lính xông vào" % [Game.notoriety, mw.guards_fighting.size()])
	# Đồ hiếm.
	var sum := [[0, 0], [0, 0], [0, 0], [0, 0]]
	var worth := [0.0, 0.0, 0.0, 0.0]
	var day := int(Game.day_count)
	for lux in 4:
		for k in 4000:
			Game.day_count = k * Burglary.RESTOCK
			var F := {"id": "thu%d" % lux, "tops": [], "holds": [{"h": {"tier": 0}, "items": []}], "loot": []}
			B._rare(F, lux, [])
			for q: Dictionary in F["loot"]:
				var it: Dictionary = Burglary.ITEMS[q["id"]]
				sum[lux][int(it["b"]) - 1] += 1
				worth[lux] += float(it["v"]) / 4000.0
	Game.day_count = day
	print("DINHTHU đồ hiếm / huyền thoại trên 1000 lần vào (nghèo, thường, giàu, dinh thự): ", sum.map(func(q: Array) -> String: return "%.1f / %.1f" % [q[0] / 4.0, q[1] / 4.0]), " vàng thêm mỗi nhà ", worth.map(func(v: float) -> int: return int(v)))   # no-tr
	_ok(sum[3][1] > sum[2][1] * 5 and sum[0][1] < 40 and worth[1] < 25.0 and worth[3] < 500.0, "dinh thự dễ gặp hơn hẳn, nhà thường hiếm")
	Burglary.book()["sack"] = []
	var bad_mesh := 0
	for k: String in Burglary.ITEMS:
		var n := Burglary.item_node(k)
		var bb := (n as MeshInstance3D).get_aabb()
		if bb.size.length() < 0.01 or bb.size.length() > 0.75:
			bad_mesh += 1
			print("DINHTHU   món %s cỡ %s" % [k, bb.size])   # no-tr
		n.free()
	_ok(bad_mesh == 0, "%d món đều có hình" % Burglary.ITEMS.size())
	B._take(L, {"id": "vuong_mien", "i": 900, "n": 1})
	_ok(Burglary.price("vuong_mien", isl.name, "cho_khac") == 980 and (Burglary.book()["sack"] as Array).size() == 1, "nhặt vương miện, giá %d" % Burglary.sack_value("cho_khac"))
	var lg := B.log_.size()
	B._take(L, {"id": "ban_do", "i": 901, "n": 0})
	_ok(B.log_.size() == lg + 1, "tờ chỉ chỗ bí mật gọi Charts.learn")
	var old := Burglary.clean_save({"rob": {"binh_minh:1:2": [3, [0, 1], [2]]}, "sack": [["coc", "binh_minh"], ["mon_la", "x"]], "picks": 3})
	_ok((old["sack"] as Array).size() == 1 and (old["rob"] as Dictionary).size() == 1, "save cũ nạp được")
