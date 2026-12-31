extends RefCounted
## GM_SCENE=trom (AM2): vào trộm nhà dân. GM_PART (trống = khop..luu; ngăn bằng dấu phẩy).
##   do    = in số nhà từng nơi, bậc cửa.
##   vo    = chụp vỏ nhà ngoài phố.
##   khop  = dựng rất nhiều nhà: đồ đạc không đè nhau, lối đi thông, giá trị đồ trong nhà.
##   nguoi = người trong nhà đi lại không lẫn vào nhau, không lẫn vào đồ.
##   cay   = cạy khoá, gãy que, phá cửa, cửa sửa hôm sau.        vao_ra = đi qua cửa, trèo cửa sổ, lính vào nhà.
##   lay   = lấy đồ, lục tủ, bán ở chợ, đồ có lại sau vài ngày.   thay = có người thấy / không ai thấy.
##   dem   = người ngủ: đi khom không thức, chạy thì thức.        lau  = lên lầu bằng thang trong nhà, thang bên hông.
##   luu   = lưu, nạp, save cũ, chết khi đang trong nhà.          anh  = chụp cảnh cạy, trèo, lục, ngủ.   fps = đo khung lúc dựng nhà.   pho = FPS giữa phố (tools/trom_pho.gd).
##   kieu  = chụp ruột nhà từng kiểu phòng (GM_KIEU: chỉ vài kiểu, ngăn bằng dấu phẩy; GM_GIO: giờ).
## In từng mục "TROM <tên> ok=..." rồi "TROM OK" / "TROM FAIL [...]".

## Số phép kiểm ít nhất của từng phần: phần nào chết giữa chừng vì lỗi script thì phải báo hỏng, không được im.
const LEAST := {"khop": 4, "nguoi": 3, "cay": 10, "vao_ra": 8, "lay": 8, "thay": 8, "dem": 5, "lau": 5, "luu": 6}

static var bad: Array = []
static var _n := 0


static func _ok(c: bool, tag: String, info: Variant = "") -> void:
	_n += 1
	print("TROM ", tag, " ok=", c, ("  (" + str(info) + ")") if str(info) != "" else "")   # no-tr
	if not c:
		bad.append(tag)


static func _begin(w: Node, isl: Island) -> void:
	w._general_t = 1e9
	w._sea_t = 1e9
	w._spawn_t = 1e9
	Game.notoriety = 0.0
	if w.weather != null:
		w.weather.call("set_state", "clear", true)
	_hour(w, 10.0)
	for e_v: Variant in w.enemies.duplicate():
		(e_v as Node).queue_free()
	w.enemies.clear()
	w._enter_sail()
	w._do_land({"type": "port", "island": isl})
	await w._wait(1.0)
	w.mode = w.Mode.FOOT
	w.character.set_active(true)


static func _hour(w: Node, h: float) -> void:
	if w.daynight != null:
		w.daynight.call("set_hour", h)


static func run(w: Node) -> void:
	bad = []
	if OS.get_environment("GM_PART") == "pho":
		await (load("res://tools/trom_pho.gd") as Script).call("run", w)
		return
	await _begin(w, w.islands[0])
	var want := OS.get_environment("GM_PART")
	const ALL := ["khop", "nguoi", "cay", "vao_ra", "lay", "thay", "dem", "lau", "luu"]
	for part: String in ALL + ["do", "vo", "kieu", "anh", "fps"]:
		if not (part in ALL if want == "" else want.split(",").has(part)):
			continue
		print("PHAN ", part)   # no-tr
		_n = 0
		await (load("res://tools/trom_test.gd") as Script).call("_" + part, w)
		var B := _burg(w)
		var stray := B.get_children().filter(func(n: Node) -> bool: return n.has_meta("home") and not n.is_queued_for_deletion()).size() - B.live.size() - B._jobs.values().filter(func(J: Dictionary) -> bool: return J.has("L")).size()
		if part in ALL:
			_ok(stray == 0, part + " khong_sot_nha", stray)   # no-tr
		if _n < int(LEAST.get(part, 0)):
			_ok(false, part + " chay_het", "%d/%d phep kiem" % [_n, LEAST[part]])   # no-tr
	print("TROM OK" if bad.is_empty() else "TROM FAIL %s" % str(bad))   # no-tr


static func _do(w: Node) -> void:
	for isl: Island in w.islands:
		if isl.homes.is_empty():
			continue
		var f: Array = []
		var b: Array = []
		var kinds := {}
		for h: Dictionary in isl.homes:
			if h.has("foot_truoc"):
				f.append(snappedf(0.07 - (h["foot_truoc"] as Vector2).y, 0.01))
			if h.has("foot_sau"):
				b.append(snappedf(0.07 - (h["foot_sau"] as Vector2).y, 0.01))
			var k := "%dx%dx%d" % [h["W"], h["D"], h["floors"]]
			kinds[k] = int(kinds.get(k, 0)) + 1
		f.sort()
		b.sort()
		print("NHA ", isl.def["id"], " n=", isl.homes.size(), " ", kinds, " truoc=", f, " sau=", b)   # no-tr


static func _cam(w: Node) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 65.0
	w.add_child(cam)
	cam.current = true
	w.hud.visible = false
	return cam


static func _vo(w: Node) -> void:
	var isl: Island = w.islands[0]
	var cam := _cam(w)
	for k in [0, 2, 4]:
		var h: Dictionary = isl.homes[k]
		var xf := isl.global_transform * Transform3D(Basis(Vector3.UP, float(h["yaw"])), h["at"])
		w.character.place(xf * Vector3(5, 1, 9), 0.0)
		cam.global_position = xf * Vector3(3.0, 1.9, float(h["D"]) * 0.5 + 6.0)
		cam.look_at(xf * Vector3(0, 1.6, 0))
		await w._wait(1.0)
		await w._shot("vo%d_truoc" % k)
		cam.global_position = xf * Vector3(5.0, 1.9, -float(h["D"]) * 0.5 - 5.0)
		cam.look_at(xf * Vector3(0, 1.6, 0))
		await w._wait(0.6)
		await w._shot("vo%d_sau" % k)
		HouseShell.show_core(h, false)
		await w._wait(0.3)
		cam.global_position = xf * Vector3(-float(h["W"]) * 0.5 + 0.5, 1.7, -float(h["D"]) * 0.5 + 0.5)
		cam.look_at(xf * Vector3(float(h["W"]) * 0.5, 1.3, float(h["D"]) * 0.5))
		await w._wait(0.6)
		await w._shot("vo%d_trong" % k)
		HouseShell.show_core(h, true)


static func _burg(w: Node) -> Burglary:
	return (w.halls as Halls).homes


## Nhà có tầng `f` theo kiểu `th`, cỡ vừa nhất: [đảo, nhà, tầng].
static func _find_theme(w: Node, th: String, skip := 0) -> Array:
	for isl: Island in w.islands:
		for h: Dictionary in isl.homes:
			if not Burglary.usable(h):
				continue
			for f in int(h["floors"]):
				if HouseKit.theme(h, f) == th:
					if skip <= 0:
						return [isl, h, f]
					skip -= 1
	return []


static func _kieu(w: Node) -> void:
	var cam := _cam(w)
	var B := _burg(w)
	var only := OS.get_environment("GM_KIEU")
	var hour := OS.get_environment("GM_GIO")
	if hour != "":
		_hour(w, hour.to_float())
	var skip := OS.get_environment("GM_BO").to_int()
	for th: String in HouseKit.THEMES:
		if only != "" and not only.split(",").has(th):
			continue
		var q := _find_theme(w, th, skip)
		if q.is_empty():
			print("KIEU ", th, " khong co nha")   # no-tr
			continue
		var isl: Island = q[0]
		var h: Dictionary = q[1]
		var f: int = q[2]
		var xf := B.frame_of(isl, h)
		cam.global_position = xf * Vector3(0, 2, 12)
		w.character.place(xf * Vector3(0, 0.3, float(h["D"]) * 0.5 + 3.0), 0.0)
		await w._wait(0.4)
		var L := B.build_now(isl, h)
		var r: HouseKit.Rm = L["rooms"][f]
		var n := {"cho": r.stations.size(), "luc": r.holds.size(), "giuong": r.beds.size(), "de": r.tops.size()}
		print("KIEU ", th, " ", h["id"], " ", h["W"], "x", h["D"], "x", h["floors"], " muc=", L["rank"], " tang=", f, " ", n, " ", B.stats[L["id"]], " do=", (L["loot"] as Array).map(func(e: Dictionary) -> String: return e["id"]))   # no-tr
		await w._wait(0.8)
		cam.fov = 82.0
		var y := f * float(L["sto"])
		var k := 0
		for sg: float in [1.0, -1.0]:
			# Đứng ở chỗ trống gần góc phòng nhất, ngang tầm mắt, nhìn sang góc đối diện.
			var c := r.grid.get_point_position(r.near_cell(Vector2(sg * r.hx, sg * r.hz), 16))
			cam.global_position = xf * Vector3(c.x, y + 1.72, c.y)
			cam.look_at(xf * Vector3(-sg * r.hx * 0.75, y + 0.75, -sg * r.hz * 0.75))
			# Người chơi đứng ngay chỗ máy ảnh (ẩn) thì đèn, bóng và mắt quen tối mới đúng như lúc chơi.
			w.character.place(xf * Vector3(c.x, y + 0.05, c.y), 0.0)
			w.character.visible = false
			w.character.hidden = true
			await w._wait(2.4 if k == 0 else 0.6)
			await w._shot("%s_%d" % [th, k])
			k += 1
		B._free(L["id"])
	cam.queue_free()
	w.hud.visible = true
	w.character.visible = true
	w.character.hidden = false
	w.character.camera.current = true


# ---------- Đồ nghề ----------

static func _key(name: String, on: bool) -> void:
	if on:
		Input.action_press(name)
	else:
		Input.action_release(name)


## Nhà đầu tiên hợp điều kiện: [đảo, nhà]. big: tìm trong các dinh thự (tầng cao 3,6 m, có lính), không thì bỏ qua chúng.
static func _home(w: Node, ok: Callable, skip := 0, big := false) -> Array:
	for isl: Island in w.islands:
		for h: Dictionary in isl.homes:
			if HouseShell.manor(h) == big and Burglary.usable(h) and ok.call(h):
				if skip <= 0:
					return [isl, h]
				skip -= 1
	return []


## Đặt người chơi ngoài lối vào `k`, cách `d` mét, mặt hướng vào nhà. roster: ép người ở nhà ([] = nhà vắng).
static func _at(w: Node, q: Array, k: String, d: float, roster: Variant = []) -> Dictionary:
	var B := _burg(w)
	var isl: Island = q[0]
	var h: Dictionary = q[1]
	for id: String in B.live.keys():
		B._free(id)
	var xf := B.frame_of(isl, h)
	w.character.place(xf * Vector3(0, 0.5, float(h["D"]) * 0.5 + 6.0), 0.0)
	await w._wait(0.15)
	if roster != null:
		B._start_job(isl, h)
		B._step_job(h["id"])
		B._jobs[h["id"]]["L"]["roster"] = roster
	var fp: Vector3 = w.focus_position()
	if not B.on_foot() or fp.distance_to(xf.origin) > 16.0:
		print("  LAC CHO: mode=", w.mode, " active=", w.character.active, " song=", w.character.alive, " muc=", w.character.level, " tau=", w.character.ship, " chet=", w._dead, " nguoi=", w.character.global_position, " nhin=", fp, " nha=", xf.origin)   # no-tr
	var L := B.build_now(isl, h)
	var e := B.entry(L, k)
	if e.is_empty():
		return L
	_stand(w, B, L, e, d)
	await w._wait(0.35)
	return L


static func _stand(w: Node, B: Burglary, L: Dictionary, e: Dictionary, z: float, x := 0.0) -> void:
	var p := B._ep(L, e, x, z, 0.1)
	if z > 0.0:
		p.y = maxf(w.terrain_height(p), B.floor_at(p, -99.0)) + 0.08
	var to := B._ep(L, e, x, -z) - p
	w.character.place(p, atan2(to.x, to.z) + PI)
	w.character.velocity = Vector3.ZERO


static func _quiet(w: Node) -> void:
	Game.notoriety = 0.0
	Game.burglary = Burglary.clean_save({})
	var B := _burg(w)
	B._hot = {}
	B._seen.clear()
	B.log_.clear()
	# Phần trước để lại lính đang đánh thì phần này hỏng oan (người chơi mất máu, chết giữa chừng).
	for cr: Crowd in w.crowds:
		for f: Variant in cr.guards_fighting.duplicate():
			if is_instance_valid(f):
				cr._restore_guard(f)
	w.character.hp = w.character.max_hp


## Dọn người quanh phố ra xa (kịch bản cần không ai thấy).
static func _clear_street(w: Node, on: bool) -> void:
	for cr: Crowd in w.crowds:
		if not (cr is HallCrowd):
			cr.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
			cr.visible = not on


static func _logged(w: Node, k: String) -> int:
	return _burg(w).log_.filter(func(q: Array) -> bool: return q[0] == k).size()


# ---------- Nhiều nhà ----------

static func _khop(w: Node) -> void:
	var B := _burg(w)
	var n := 0
	var sum := [0.0, 0.0, 0.0]
	var cnt := [0, 0, 0]
	var themes := {}
	var hold := [0, 0, 0]
	var tight: Array = []
	var peak := 0.0
	var rooms := 0
	var unlit := 0
	_quiet(w)
	for isl: Island in w.islands:
		for i in range(0, isl.homes.size(), 4):
			var h: Dictionary = isl.homes[i]
			if not Burglary.usable(h):
				continue
			var L := B.build_now(isl, h)
			n += 1
			if n > 6:
				peak = maxf(peak, float(B.stats[L["id"]]["peak"]))
			var rk: int = L["rank"]
			cnt[rk] += 1
			hold[rk] += (L["holds"] as Array).size()
			for q: Dictionary in L["loot"]:
				sum[rk] += float(q["n"]) if q["id"] == "tien" else (float(Burglary.ITEMS[q["id"]]["v"]) if Burglary.ITEMS.has(q["id"]) else 0.0)
			var beds := 0
			for r: HouseKit.Rm in L["rooms"]:
				themes[r.theme] = int(themes.get(r.theme, 0)) + 1
				beds += r.beds.size()
				rooms += 1
				unlit += 1 if r.lights.is_empty() else 0
				if not r.joined([]):
					tight.append("%s tang %d loi tac" % [h["id"], r.fl])   # no-tr
				for a in r.blocks.size():
					var qa: Rect2 = r.blocks[a]
					if qa.position.x < -r.hx - 0.02 or qa.end.x > r.hx + 0.02 or qa.position.y < -r.hz - 0.02 or qa.end.y > r.hz + 0.02:
						tight.append("%s tang %d ra ngoai tuong" % [h["id"], r.fl])   # no-tr
					for b in range(a + 1, r.blocks.size()):
						if a == 0 and b == 1 and r.fl > 0 and not r.stair.is_empty():
							continue   # tầng giữa: thang lên nằm ngay trên ô thang dưới
						var x := qa.intersection(r.blocks[b])
						if x.size.x > 0.03 and x.size.y > 0.03 and x.get_area() > 0.02:
							tight.append("%s tang %d de nhau %s" % [h["id"], r.fl, x])   # no-tr
				for q: Dictionary in r.holds:
					if r.near_cell(Vector2((q["p"] as Vector3).x, (q["p"] as Vector3).z)).x < 0:
						tight.append("%s khong toi duoc %s" % [h["id"], q["kind"]])   # no-tr
			if beds == 0:
				tight.append("%s khong co giuong %dx%dx%d %s" % [h["id"], h["W"], h["D"], h["floors"], (L["rooms"] as Array).map(func(r: HouseKit.Rm) -> String: return r.theme)])   # no-tr
			B._free(L["id"])
			if n % 12 == 0:
				await w.get_tree().process_frame
	print("KHOP nha=", n, " muc=", cnt, " gia_tri_tb=", [snappedf(sum[0] / maxf(cnt[0], 1), 1), snappedf(sum[1] / maxf(cnt[1], 1), 1), snappedf(sum[2] / maxf(cnt[2], 1), 1)], " cho_luc_tb=", [snappedf(hold[0] / maxf(cnt[0], 1), 0.1), snappedf(hold[1] / maxf(cnt[1], 1), 0.1), snappedf(hold[2] / maxf(cnt[2], 1), 0.1)], " kieu=", themes, " khung_nang_nhat=", peak)   # no-tr
	for t: String in tight.slice(0, 20):
		print("  ", t)
	_ok(tight.size() <= n / 50, "khop bo_tri", "%d loi / %d nha" % [tight.size(), n])   # no-tr
	_ok(themes.size() >= 12, "khop so_kieu", themes.size())
	_ok(unlit <= rooms / 30, "khop co_den", "%d / %d phong khong co ngon den nao" % [unlit, rooms])   # no-tr


static func _nguoi(w: Node) -> void:
	var B := _burg(w)
	_quiet(w)
	_clear_street(w, true)
	var worst := 0.0
	var wi := ""
	var pair := 9.0
	var pi := ""
	var walked := 0
	for skip in [0, 3, 7, 12, 18, 25]:
		var q := _home(w, func(h: Dictionary) -> bool: return int(h["W"]) * int(h["D"]) >= 24, skip)
		var L := await _at(w, q, "", 0.0, [{"f": 0, "row": _row(0)}, {"f": 0, "row": _row(1)}, {"f": 0, "row": _row(0, false, true)}])
		var cr: HomeCrowd = L["crowds"][0]
		var r: HouseKit.Rm = L["rooms"][0]
		Engine.time_scale = 4.0
		for i in 160:
			await w._wait(0.2)
			for a in cr.people.size():
				var c: HallCrowd.Clerk = cr.people[a]
				c.stay = minf(c.stay, 2.0)      # đổi việc luôn tay cho nhiều lượt đi
				var l := (L["inv"] as Transform3D) * c.global_position
				if c.state == "di":
					walked += 1
					for b: Rect2 in r.blocks:
						var c2 := b.get_center()
						var push := Island._ob_push([1, c2.x, c2.y, b.size.x * 0.5, b.size.y * 0.5, 0.0], Vector2(l.x, l.z), 0.2).length()
						if push > worst:
							worst = push
							wi = "%s %s %s" % [L["id"], c.job, l]
				for b2 in range(a + 1, cr.people.size()):
					var o: HallCrowd.Clerk = cr.people[b2]
					var d := c.global_position.distance_to(o.global_position)
					if d < pair:
						pair = d
						pi = "%s %s %s / %s %s" % [L["id"], c.job, c.state, o.job, o.state]
		Engine.time_scale = 1.0
		B._free(L["id"])
	_ok(walked > 60 and worst < 0.06, "nguoi khong_lan_do", "%.3f %s, %d mau di" % [worst, wi, walked])   # no-tr
	_ok(pair > 0.38, "nguoi khong_lan_nguoi", "%.2f %s" % [pair, pi])
	_clear_street(w, false)


# ---------- Cạy, phá ----------

static func _work_lock(w: Node, right := true) -> void:
	var B := _burg(w)
	var t := 0.0
	while B.lock != null and t < 14.0:
		if right:
			if B.lock.turn < 0.05:
				B.lock.angle = move_toward(B.lock.angle, B.lock.target, 0.09)
			B.lock.holding = absf(B.lock.angle - B.lock.target) < B.lock.tol()
		else:
			B.lock.angle = B.lock.target + (0.5 if B.lock.target < 0.0 else -0.5)
			B.lock.holding = true
		await w.get_tree().process_frame
		t += w.get_process_delta_time()
		if not right and _logged(w, "gay") > 0:
			break


static func _cay(w: Node) -> void:
	var B := _burg(w)
	_quiet(w)
	_clear_street(w, true)
	var q := _home(w, func(h: Dictionary) -> bool: return int(h["floors"]) >= 2 and HouseKit.rank(h) == 2)
	var L := await _at(w, q, "truoc", 0.9)
	var e := B.entry(L, "truoc")
	e["st"] = "khoa"
	e["want"] = 0.0
	var opts := B.foot_options(w.character.global_position)
	_ok(opts.any(func(o: Array) -> bool: return str(o[2]["text"]).contains("[G]")), "cay loi_nhac", opts.map(func(o: Array) -> String: return o[2]["text"]))
	B.pick(L, e)
	await w._wait(0.5)
	_ok(B.lock != null and w.ui_blocked() and (w.character.work_anim != "" or w.character.deed.on), "cay bat_dau", "chot=%d" % B.lock.pins())   # no-tr
	await _work_lock(w, false)
	_ok(int(B.book()["picks"]) == 2 and B.lock != null, "cay gay_que", B.book()["picks"])
	await _work_lock(w)
	await w._wait(1.6)
	_ok(e["st"] == "mo" and float(e["a"]) > 0.9 and B.lock == null and not w.ui_blocked() and w.character.work_anim == "", "cay mo_cua", "a=%.2f" % float(e["a"]))   # no-tr
	_ok(Game.notoriety == 0.0, "cay khong_ai_thay", Game.notoriety)
	# Hết que thì không cạy được.
	B.book()["picks"] = 0
	e["st"] = "khoa"
	B.pick(L, e)
	_ok(B.lock == null, "cay het_que")
	# Phá cửa bằng vai.
	B.set_entry(L, e, false)
	await w._wait(1.3)
	_stand(w, B, L, e, 0.8)
	await w._wait(0.3)
	var hits := 0
	while e["st"] == "khoa" and hits < 9:
		B.bash(L, e)
		await w._wait(1.15)
		hits += 1
	_ok(e["st"] == "pha" and hits >= 3 and hits <= 6, "cay pha_cua", "%d cu huc" % hits)   # no-tr
	B._free(L["id"])
	L = B.build_now(q[0], q[1])
	_ok(B.entry(L, "truoc")["st"] == "pha", "cay cua_con_hong")
	B._free(L["id"])
	Game.day_count += 1
	L = B.build_now(q[0], q[1])
	_ok(B.entry(L, "truoc")["st"] != "pha", "cay hom_sau_da_sua")
	Game.day_count -= 1
	_clear_street(w, false)


# ---------- Vào ra ----------

static func _walk(w: Node, to: Vector3, limit := 6.0, run := false) -> float:
	var t := 0.0
	var ch: PlayerCharacter = w.character
	_key("move_fwd", true)
	_key("sprint", run)
	while t < limit:
		var d := to - ch.global_position
		if Vector2(d.x, d.z).length() < 0.22:
			break
		ch.set("cam_yaw", atan2(d.x, d.z) + PI)
		await w.get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	_key("move_fwd", false)
	_key("sprint", false)
	return t


static func _vao_ra(w: Node) -> void:
	var B := _burg(w)
	_quiet(w)
	_clear_street(w, true)
	var ch: PlayerCharacter = w.character
	for skip in [0, 9]:
		var q := _home(w, func(h: Dictionary) -> bool: return HouseShell.plan(h["W"], h["D"], h["floors"], h["brick"], h["variant"], h["city"]).any(func(s: Array) -> bool: return s[5] == "sau"), skip)
		var L := await _at(w, q, "truoc", 1.6)
		for k: String in ["truoc", "sau"]:
			var e := B.entry(L, k)
			e["st"] = "mo"
			_stand(w, B, L, e, 1.5)
			B.set_entry(L, e, true)
			await w._wait(1.4)
			var t := await _walk(w, B._ep(L, e, 0.0, -0.8))
			await w._wait(0.2)
			var dy := ch.global_position.y - (L["xf"] as Transform3D).origin.y
			_ok(B.here == L and absf(dy) < 0.12, "vao_ra vao_%s" % k, "%s t=%.1f dy=%.2f" % [L["id"], t, dy])   # no-tr
			await _walk(w, B._ep(L, e, 0.0, (e["foot"] as Vector2).x + 0.8))
			await w._wait(0.2)
			_ok(B.here.is_empty(), "vao_ra ra_%s" % k)
			B.set_entry(L, e, false)
			await w._wait(1.3)
			_ok(float(e["a"]) < 0.02, "vao_ra khep_%s" % k, e["a"])
	# Cửa sổ.
	var q2 := _home(w, func(h: Dictionary) -> bool: return HouseShell.plan(h["W"], h["D"], h["floors"], h["brick"], h["variant"], h["city"]).any(func(s: Array) -> bool: return s[5] == "so"))
	var L2 := await _at(w, q2, "so", 0.8)
	var e2 := B.entry(L2, "so")
	e2["st"] = "chot"
	e2["want"] = 0.0
	B.pry(L2, e2)
	await w._wait(2.8)
	_ok(e2["st"] == "he", "vao_ra nay_then")
	B.climb(L2, e2, true)
	await w._wait(2.0)
	_ok(B.here == L2 and ch.level == "land" and absf(ch.global_position.y - (L2["xf"] as Transform3D).origin.y) < 0.12, "vao_ra treo_vao", ch.global_position.y - (L2["xf"] as Transform3D).origin.y)
	B.climb(L2, e2, false)
	await w._wait(2.0)
	_ok(B.here.is_empty() and ch.level == "land", "vao_ra treo_ra")
	# Lính đuổi vào nhà: qua cửa chứ không xuyên tường, không đạp lên đồ.
	var e3 := B.entry(L2, "truoc")
	e3["st"] = "mo"
	var r: HouseKit.Rm = L2["rooms"][0]
	var c := r.near_cell(Vector2(r.hx * 0.4, -r.hz * 0.6), 9)
	var cp := r.grid.get_point_position(c)
	ch.place((L2["xf"] as Transform3D) * Vector3(cp.x, 0.05, cp.y), 0.0)
	ch.hp = 9999.0
	ch.max_hp = 9999.0
	var start := (L2["xf"] as Transform3D) * Vector3(1.0, 0, -float(q2[1]["D"]) * 0.5 - 5.0)
	start.y = w.terrain_height(start)
	var f := Fighter.spawn(w, w, start, "enemy", "guard")
	f.alert(ch)
	var bad_in := 0
	var t2 := 0.0
	var got := false
	while t2 < 16.0 and not got:
		await w.get_tree().physics_frame
		t2 += 1.0 / Engine.physics_ticks_per_second
		var l := (L2["inv"] as Transform3D) * f.global_position
		var ax := absf(l.x) - float(q2[1]["W"]) * 0.5
		var az := absf(l.z) - float(q2[1]["D"]) * 0.5
		var on_door := false
		for e: Dictionary in L2["entries"]:
			var s := (e["inv"] as Transform3D) * l
			if e["door"] and absf(s.x) < 0.62 and absf(s.z) < 0.5:
				on_door = true
		if maxf(ax, az) < 0.12 and maxf(ax, az) > -0.15 and not on_door:
			bad_in += 1
		if B.floor_of(L2, f.global_position) == 0:
			for b: Rect2 in r.blocks:
				if b.grow(-0.02).has_point(Vector2(l.x, l.z)):
					bad_in += 1
			got = f.global_position.distance_to(ch.global_position) < 1.9
	_ok(got and bad_in == 0, "vao_ra linh_vao_nha", "t=%.1f xuyen=%d" % [t2, bad_in])   # no-tr
	w.combatants.erase(f)
	f.queue_free()
	ch.hp = 100.0
	ch.max_hp = 100.0
	_clear_street(w, false)


# ---------- Lấy đồ ----------

static func _rob_all(w: Node, L: Dictionary) -> void:
	var B := _burg(w)
	for q: Dictionary in L["loot"]:
		if q.get("node") != null:
			w.character.place((L["xf"] as Transform3D) * ((q["p"] as Vector3) * Vector3(1, 0, 1) + Vector3(0, int(q["f"]) * float(L["sto"]) + 0.05, 0)), 0.0)
			B.grab(L, q)
			await w._wait(0.75)
	for q: Dictionary in L["holds"]:
		w.character.place((L["xf"] as Transform3D) * ((q["h"]["p"] as Vector3) + Vector3(0, int(q["f"]) * float(L["sto"]) + 0.05, 0)), 0.0)
		await w._wait(0.05)
		q["mo"] = true
		B.search(L, q)
		var t := 0.0
		while B.busy() and t < 3.0:
			await w._wait(0.1)
			t += 0.1
		if w.hud.modal == "dialogue":
			for k in 6:
				w.hud.advance_dialogue()


static func _lay(w: Node) -> void:
	var B := _burg(w)
	_quiet(w)
	_clear_street(w, true)
	var gold0 := Game.gold
	var q := _home(w, func(h: Dictionary) -> bool: return HouseKit.rank(h) == 2)
	var L := await _at(w, q, "", 1.0)
	var n := (L["loot"] as Array).size()
	var opts := 0
	for hd: Dictionary in L["holds"]:
		w.character.place((L["xf"] as Transform3D) * ((hd["h"]["p"] as Vector3) + Vector3(0, int(hd["f"]) * 3.0 + 0.05, 0)), 0.0)
		await w._wait(0.05)
		if B.foot_options(w.character.global_position).any(func(o: Array) -> bool: return str(o[2]["text"]).contains("Lục") or str(o[2]["text"]).contains("Cạy")):   # no-tr
			opts += 1
	_ok(opts == (L["holds"] as Array).size(), "lay loi_nhac_luc", "%d/%d" % [opts, (L["holds"] as Array).size()])
	await _rob_all(w, L)
	var sack: Array = B.book()["sack"]
	print("LAY ", n, " mon; bao=", sack.map(func(s: Array) -> String: return s[0]), " vang=+", Game.gold - gold0, " luc=", _logged(w, "luc"))   # no-tr
	_ok(sack.size() >= 3 and Game.gold > gold0, "lay co_do", sack.size())
	_ok((L["loot"] as Array).all(func(s: Dictionary) -> bool: return s.get("node") == null), "lay het_do_bay")
	var here := str((L["isl"] as Island).def["id"])
	var v0 := Burglary.sack_value(here)
	var v1 := Burglary.sack_value("noi_khac")
	_ok(v0 < v1 and v1 > 150, "lay gia", "tai cho %d, noi khac %d" % [v0, v1])   # no-tr
	var g1 := Game.gold
	_ok(Burglary.sell("noi_khac") == v1 and Game.gold == g1 + v1 and (B.book()["sack"] as Array).is_empty(), "lay ban")
	B._free(L["id"])
	L = B.build_now(q[0], q[1])
	_ok((L["loot"] as Array).all(func(s: Dictionary) -> bool: return s.get("node") == null) and (L["holds"] as Array).all(func(s: Dictionary) -> bool: return s["done"]), "lay quay_lai_van_trong")
	B._free(L["id"])
	Game.day_count += Burglary.RESTOCK
	L = B.build_now(q[0], q[1])
	_ok((L["loot"] as Array).any(func(s: Dictionary) -> bool: return s.get("node") != null) and not (L["holds"] as Array).any(func(s: Dictionary) -> bool: return s["done"]), "lay vai_ngay_sau_co_lai")
	Game.day_count -= Burglary.RESTOCK
	B._free(L["id"])
	_clear_street(w, false)


# ---------- Bị thấy ----------

static func _row(fem := 0, brave := false, kid := false) -> Dictionary:
	return {"job": "ngoi", "jobs": ["ngoi", "dung", "bep"] if not kid else ["choi"], "fit": Halls.FOLK, "seed": 7 + fem, "fem": fem, "kid": kid, "brave": brave}


static func _thay(w: Node) -> void:
	var B := _burg(w)
	_quiet(w)
	var ch: PlayerCharacter = w.character
	_clear_street(w, true)
	var q := _home(w, func(h: Dictionary) -> bool: return int(h["floors"]) == 1 and int(h["D"]) >= 6)
	# Chủ nhà nhát ở nhà: thấy là la, chạy ra cửa.
	var L := await _at(w, q, "truoc", 1.4, [{"f": 0, "row": _row(1)}])
	var e := B.entry(L, "truoc")
	e["st"] = "mo"
	B.set_entry(L, e, true)
	await w._wait(1.4)
	var own: HallCrowd.Clerk = (L["crowds"][0] as HomeCrowd).people[0]
	await _walk(w, B._ep(L, e, 0.0, -1.0), 4.0)
	var t := 0.0
	while Game.notoriety < 0.5 and t < 9.0:
		var d := ch.global_position - own.global_position
		own.rotation.y = atan2(d.x, d.z)
		await w._wait(0.1)
		t += 0.1
	_ok(Game.wanted_stars() == 1 and _logged(w, "thay") == 1, "thay chu_nha_la", "t=%.1f sao=%d" % [t, Game.wanted_stars()])   # no-tr
	_ok(own.flee_t > 0.0, "thay chu_nha_chay")
	# Chủ nhà bạo: đánh lại.
	_quiet(w)
	L = await _at(w, q, "truoc", 1.4, [{"f": 0, "row": _row(0, true)}, {"f": 0, "row": _row(0, false, true)}])
	var cr: HomeCrowd = L["crowds"][0]
	var kid: HallCrowd.Clerk = cr.people[1]
	_ok(cr.hit(kid, 500.0, kid.global_position + Vector3(1, 0, 0), "sword") == "" and not kid.dead, "thay tre_con_khong_bi_thuong")
	B.caught(cr.people[0], cr)
	await w._wait(0.3)
	_ok((L["owners"] as Array).size() == 1 and (L["owners"][0] as Fighter).state == "combat", "thay chu_nha_danh_lai")
	B._free(L["id"])
	await w._wait(0.2)
	_ok(not w.combatants.any(func(f: Variant) -> bool: return is_instance_valid(f) and (f as Node).has_meta("chu_nha")), "thay di_xa_thi_don")
	_clear_street(w, false)
	# Lính tuần thấy đang cạy cửa: xông vào. Quay lưng thì không.
	_quiet(w)
	var town: Crowd = null
	for c0: Crowd in w.crowds:
		if not (c0 is HallCrowd or c0 is ManorWatch) and c0.isl == q[0]:
			town = c0
	L = await _at(w, q, "truoc", 0.9)
	e = B.entry(L, "truoc")
	e["st"] = "khoa"
	e["want"] = 0.0
	for p: Crowd.Citizen in town.people:
		if p.kind != "guard":
			p.visible = false
	var gd: Crowd.Citizen = null
	for p: Crowd.Citizen in town.people:
		if p.kind == "guard":
			gd = p
	town.process_mode = Node.PROCESS_MODE_DISABLED
	var gp := B._ep(L, e, 1.5, 8.5)      # ngoài tầm nghe tiếng cạy khoá (Burglary.STOP_R)
	gp.y = w.terrain_height(gp)
	gd.global_position = gp
	var dir := ch.global_position - gp
	gd.rotation.y = atan2(-dir.x, -dir.z)
	B.pick(L, e)
	await w._wait(2.5)
	_ok(Game.notoriety < 0.1 and B.lock != null, "thay linh_quay_lung")
	gd.rotation.y = atan2(dir.x, dir.z)
	t = 0.0
	while Game.notoriety < 0.5 and t < 6.0:
		await w._wait(0.1)
		t += 0.1
	_ok(Game.wanted_stars() >= 1 and B.lock == null and town.guards_fighting.size() >= 1, "thay linh_thay", "t=%.1f" % t)   # no-tr
	town.process_mode = Node.PROCESS_MODE_INHERIT
	Game.notoriety = 0.0


# ---------- Đêm ----------

static func _dem(w: Node) -> void:
	var B := _burg(w)
	_quiet(w)
	_clear_street(w, true)
	_hour(w, 23.5)
	await w._wait(0.5)
	var ch: PlayerCharacter = w.character
	var q := _home(w, func(h: Dictionary) -> bool: return int(h["floors"]) == 1 and int(h["D"]) >= 6)
	var L := await _at(w, q, "truoc", 1.4, null)
	B._free(L["id"])
	# Đang dựng dở mà bị gọi dựng lại (kịch bản và _scan cùng nhắm một nhà): không được để sót căn vô hình chắn cửa.
	B._start_job(q[0], q[1])
	for i in 60:
		if B._jobs.has(q[1]["id"]):
			B._step_job(q[1]["id"])
	# Ép có người ngủ.
	B._start_job(q[0], q[1])
	B._step_job(q[1]["id"])
	var LL: Dictionary = B._jobs[q[1]["id"]]["L"]
	while (LL["rooms"] as Array).size() < 1 or (LL["entries"] as Array).is_empty():
		B._step_job(q[1]["id"])
	var row := _row(0)
	row["bed"] = ((LL["rooms"][0] as HouseKit.Rm).beds as Array)[0]
	LL["roster"] = [{"f": 0, "row": row}]
	L = B.build_now(q[0], q[1])
	var c: HallCrowd.Clerk = (L["crowds"][0] as HomeCrowd).people[0]
	_ok(c.state == "ngu" and not B.awake(L) and not bool(L["lit"]), "dem dang_ngu")
	var e := B.entry(L, "truoc")
	e["st"] = "mo"
	B.set_entry(L, e, true)
	_stand(w, B, L, e, 1.2)
	await w._wait(1.4)
	ch.crouching = true
	var r: HouseKit.Rm = L["rooms"][0]
	var by := (L["xf"] as Transform3D) * (row["bed"]["stand"] as Vector3)
	await _walk(w, B._ep(L, e, 0.0, -0.9), 5.0)
	for k in 14:
		var v := B.via(ch.global_position, by)
		await _walk(w, v, 0.6)
		if OS.get_environment("GM_DBG") != "":
			print("  di ", (L["inv"] as Transform3D) * ch.global_position, " toi ", (L["inv"] as Transform3D) * v, " dich ", row["bed"]["stand"], " v=", ch.velocity.length())   # no-tr
	await w._wait(1.5)
	if OS.get_environment("GM_DBG") != "":
		for cr: Crowd in w.crowds:
			for p: Variant in cr.people:
				if is_instance_valid(p) and (p as Node3D).global_position.distance_to(ch.global_position) < 3.0:
					print("  gan: ", p.kind, " hien=", p.visible, " dam_dong=", cr.name, " hien=", cr.visible, " cach=", snappedf((p as Node3D).global_position.distance_to(ch.global_position), 0.01))   # no-tr
		print("  dem hp=", ch.hp, " song=", ch.alive, " linh=", w.crowds.map(func(cr: Crowd) -> int: return cr.guards_fighting.size() if "guards_fighting" in cr else -1), " nha=", B.live.keys(), " cho=", (L["inv"] as Transform3D) * ch.global_position)   # no-tr
	_ok(c.state == "ngu" and Game.notoriety == 0.0, "dem di_khom_khong_thuc", "cach %.1f m, muc %.2f" % [ch.global_position.distance_to(c.global_position), float(c.get_meta("wake"))])   # no-tr
	if OS.get_environment("GM_SHOT") != "":
		await w._shot("ngu")
	ch.crouching = false
	var t := 0.0
	var a := B._ep(L, e, 0.0, -0.9)
	while c.state == "ngu" and t < 8.0:
		var v := B.via(ch.global_position, a)
		t += await _walk(w, v, 0.4) + 0.02
		if ch.global_position.distance_to(a) < 0.5:
			a = by if a != by else B._ep(L, e, 0.0, -0.9)
	_ok(c.state != "ngu", "dem di_manh_thi_thuc", "t=%.1f" % t)   # no-tr
	await w._wait(2.4)
	_ok(c.global_position.y < (L["xf"] as Transform3D).origin.y + 0.05, "dem dung_day", c.state)
	_hour(w, 10.0)
	_clear_street(w, false)


# ---------- Lầu ----------

static func _lau(w: Node) -> void:
	var B := _burg(w)
	_quiet(w)
	_clear_street(w, true)
	var ch: PlayerCharacter = w.character
	for D: int in [6, 8, 10, 14]:
		for fl: int in [2, 3]:
			var q := _home(w, func(h: Dictionary) -> bool: return int(h["floors"]) == fl and int(h["D"]) == D, 0, D == 14)
			if q.is_empty():
				continue
			var L := await _at(w, q, "", 1.0)
			var xf: Transform3D = L["xf"]
			var H := float(L["sto"])
			var st := HouseKit.stair(q[1])
			var x := float(st["x0"]) + 0.43
			var ok := true
			var info := ""
			for f in fl - 1:
				ch.place(xf * Vector3(x, f * H + 0.05, float(st["z0"]) + 0.42), 0.0)
				await w._wait(0.2)
				var t := await _walk(w, xf * Vector3(x, 0, float(st["z1"]) - 0.36), 6.0)
				await w._wait(0.25)
				var y := ch.global_position.y - xf.origin.y
				var up := absf(y - (f + 1) * H) < 0.12 and B.floor_of(L, ch.global_position) == f + 1
				await _walk(w, xf * Vector3(x, 0, float(st["z0"]) + 0.42), 6.0)
				await w._wait(0.25)
				var y2 := ch.global_position.y - xf.origin.y
				ok = ok and up and absf(y2 - f * H) < 0.12
				info += " len t=%.1f y=%.2f xuong y=%.2f" % [t, y, y2]   # no-tr
			_ok(ok, "lau thang_%dx%dx%d" % [q[1]["W"], D, fl], info)
	# Lính đuổi lên lầu.
	var q3 := _home(w, func(h: Dictionary) -> bool: return int(h["floors"]) == 2 and int(h["D"]) >= 6)
	var L3 := await _at(w, q3, "truoc", 1.0)
	B.entry(L3, "truoc")["st"] = "mo"
	var r: HouseKit.Rm = L3["rooms"][1]
	var cp := r.grid.get_point_position(r.near_cell(Vector2(r.hx * 0.5, r.hz * 0.5), 12))
	ch.place((L3["xf"] as Transform3D) * Vector3(cp.x, 3.05, cp.y), 0.0)
	ch.hp = 9999.0
	ch.max_hp = 9999.0
	var s := B._ep(L3, B.entry(L3, "truoc"), 2.0, 5.0)
	s.y = w.terrain_height(s)
	var fg := Fighter.spawn(w, w, s, "enemy", "guard")
	fg.alert(ch)
	var t3 := 0.0
	var top := -9.0
	while t3 < 22.0 and fg.global_position.distance_to(ch.global_position) > 1.9:
		await w.get_tree().physics_frame
		t3 += 1.0 / Engine.physics_ticks_per_second
		top = maxf(top, fg.global_position.y - (L3["xf"] as Transform3D).origin.y)
		if OS.get_environment("GM_DBG") != "" and fmod(t3, 0.5) < 0.017:
			print("  linh ", (L3["inv"] as Transform3D) * fg.global_position, " toi ", (L3["inv"] as Transform3D) * w.halls.via(fg.global_position, ch.global_position), " tt=", fg.state, " d=", fg.global_position.distance_to(ch.global_position))   # no-tr
	_ok(fg.global_position.distance_to(ch.global_position) < 2.0 and top > 2.8, "lau linh_len_lau", "t=%.1f y=%.2f tt=%s" % [t3, top, fg.state])   # no-tr
	w.combatants.erase(fg)
	fg.queue_free()
	ch.hp = 100.0
	ch.max_hp = 100.0
	# Thang bên hông, cửa sổ lầu.
	var q4 := _home(w, func(h: Dictionary) -> bool: return int(h["floors"]) >= 2 and HouseShell.ladder(h["variant"], h["city"]))
	if not q4.is_empty():
		var L4 := await _at(w, q4, "", 1.0)
		var e4 := B.entry(L4, "so_tren")
		var lz := HouseShell.ladder_z(q4[1]["D"])
		var hx := float(q4[1]["W"]) * 0.5
		var foot := (L4["xf"] as Transform3D) * Vector3(hx + 1.6, 0.4, lz)
		foot.y = w.terrain_height(foot) + 0.1
		var face := (L4["xf"] as Transform3D).basis * Vector3(-1, 0, 0)
		ch.place(foot, atan2(face.x, face.z) + PI)
		await w._wait(0.3)
		_key("sprint", true)
		_key("move_fwd", true)
		var t4 := 0.0
		var o4: Array = []
		while t4 < 9.0 and o4.is_empty():
			await w._wait(0.1)
			t4 += 0.1
			o4 = B.wall_options(ch.global_position) if ch.level == "wall" else []
		_key("sprint", false)
		_key("move_fwd", false)
		_ok(not o4.is_empty(), "lau bam_thang_toi_cua_so", "muc=%s y=%.1f" % [ch.level, ch.global_position.y - foot.y])   # no-tr
		if not o4.is_empty():
			e4["st"] = "he"
			B.climb(L4, e4, true)
			await w._wait(2.0)
			_ok(B.floor_of(L4, ch.global_position) == 1 and absf(ch.global_position.y - (L4["xf"] as Transform3D).origin.y - 3.0) < 0.12, "lau vao_cua_so_lau", ch.global_position.y - (L4["xf"] as Transform3D).origin.y)
	_clear_street(w, false)


# ---------- Lưu ----------

static func _luu(w: Node) -> void:
	var B := _burg(w)
	_quiet(w)
	_clear_street(w, true)
	B.book()["picks"] = 5
	B.book()["sack"] = [["lua", "binh_minh"], ["nhan", "kim_sa"]]
	B.book()["rob"]["binh_minh:1:2"] = [3, [0, 2], [1]]
	B.book()["broken"]["binh_minh:1:2:truoc"] = 3
	var before := var_to_str(B.book())
	var txt := JSON.stringify(Game.save_data())
	Game.burglary = {}
	Game.apply_save(JSON.parse_string(txt))
	_ok(var_to_str(Game.burglary) == before, "luu nguyen_ven", Game.burglary)
	var d: Dictionary = JSON.parse_string(txt)
	d.erase("burglary")
	Game.apply_save(d)
	_ok(int(Burglary.book()["picks"]) == 3 and (Burglary.book()["sack"] as Array).is_empty(), "luu save_cu")
	d["burglary"] = {"picks": "x", "sack": [["bay", 1], 5, ["lua", "a"]], "rob": {"a": 3, "b": [1, 2, 3]}, "open": [1]}
	Game.apply_save(d)
	_ok((Burglary.book()["sack"] as Array).size() == 1 and (Burglary.book()["rob"] as Dictionary).is_empty(), "luu rac")
	# Đang cạy khoá mà chết: bỏ dở, về tàu, không kẹt phím.
	var q := _home(w, func(h: Dictionary) -> bool: return int(h["floors"]) == 1)
	var L := await _at(w, q, "truoc", 0.9)
	var e := B.entry(L, "truoc")
	e["st"] = "khoa"
	e["want"] = 0.0
	B.pick(L, e)
	await w._wait(0.3)
	w.character.hurt(9999.0, null, "sword")
	await w._wait(0.4)
	_ok(B.lock == null and not B.busy(), "luu chet_khi_cay")
	var t := 0.0
	while (w._dead or not w.character.alive) and t < 15.0:
		await w._wait(0.25)
		t += 0.25
		if w.hud.modal != "" and t > 6.0:
			break
	print("CHET ", t, " dead=", w._dead, " mode=", w.mode, " modal=", w.hud.modal, " here=", B.here.get("id", ""))   # no-tr
	_ok(B.here.is_empty() and w.character.work_anim == "", "luu chet_thi_ve")
	_clear_street(w, false)


# ---------- Ảnh, đo khung ----------

static func _look(cam: Camera3D, L: Dictionary, e: Dictionary, a: Vector3, b: Vector3) -> void:
	cam.global_position = _burg_ep(L, e, a)
	cam.look_at(_burg_ep(L, e, b))


static func _burg_ep(L: Dictionary, e: Dictionary, v: Vector3) -> Vector3:
	return (L["xf"] as Transform3D) * ((e["seg"] as Transform3D) * v)


static func _anh(w: Node) -> void:
	var B := _burg(w)
	_quiet(w)
	_hour(w, 17.0)
	_clear_street(w, true)
	var ch: PlayerCharacter = w.character
	var q := _home(w, func(h: Dictionary) -> bool: return int(h["floors"]) >= 2 and HouseKit.rank(h) == 2 and int(h["W"]) <= 8)
	var L := await _at(w, q, "truoc", 0.9)
	var e := B.entry(L, "truoc")
	await w._wait(1.5)
	await w._shot("1_loi_nhac")
	e["st"] = "khoa"
	e["want"] = 0.0
	B.pick(L, e)
	await w._wait(2.4)
	B.lock.angle = B.lock.target
	B.lock.holding = true
	await w._wait(0.3)
	await w._shot("2_cay_khoa")
	var cam := _cam(w)
	_look(cam, L, e, Vector3(1.7, 1.2, 1.6), Vector3(0.1, 0.8, 0.3))
	await w._shot("3_cay_ngang")
	_look(cam, L, e, Vector3(-0.5, 1.35, 1.15), Vector3(0.35, 0.95, 0.1))
	await w._shot("3_cay_tay")
	B._stop_act()
	e["st"] = "mo"
	B.set_entry(L, e, true)
	await w._wait(1.2)
	_look(cam, L, e, Vector3(0.6, 1.7, 3.4), Vector3(0, 1.2, -1.0))
	await w._shot("4_cua_mo")
	# Lục tủ, rương, dưới gối.
	var n := 0
	var seen := {}
	for hd: Dictionary in L["holds"]:
		if seen.has(hd["h"]["kind"]):
			continue
		seen[hd["h"]["kind"]] = true
		hd["mo"] = true
		var xf: Transform3D = (L["xf"] as Transform3D) * Transform3D(Basis(), Vector3(0, int(hd["f"]) * 3.0, 0))
		ch.place(xf * ((hd["h"]["p"] as Vector3) + Vector3(0, 0.05, 0)), 0.0)
		await w._wait(0.2)
		B.search(L, hd)
		await w._wait(1.0)
		var at: Vector3 = hd["h"]["at"]
		var p: Vector3 = hd["h"]["p"]
		var side := (p - at).cross(Vector3.UP).normalized()
		var eye := p * 1.0 + side * 1.2 + (p - at).normalized() * 0.5
		eye.x = clampf(eye.x, -float(q[1]["W"]) * 0.5 + 0.35, float(q[1]["W"]) * 0.5 - 0.35)
		eye.z = clampf(eye.z, -float(q[1]["D"]) * 0.5 + 0.35, float(q[1]["D"]) * 0.5 - 0.35)
		eye.y = 1.75
		cam.global_position = xf * eye
		cam.look_at(xf * Vector3(at.x, 0.7, at.z))
		await w._shot("5_luc_%s" % hd["h"]["kind"])
		await w._wait(1.6)
		if w.hud.modal == "dialogue":
			for k in 6:
				w.hud.advance_dialogue()
		n += 1
	cam.queue_free()
	w.hud.visible = true
	ch.camera.current = true
	# Trong nhà nhìn bằng camera của game.
	var r: HouseKit.Rm = L["rooms"][0]
	var c := r.grid.get_point_position(r.near_cell(Vector2(0.3, 0.2), 12))
	ch.place((L["xf"] as Transform3D) * Vector3(c.x, 0.05, c.y), 0.6)
	await w._wait(1.2)
	await w._shot("6_trong_nha_cam_game")
	# Trèo cửa sổ.
	var q2 := _home(w, func(h: Dictionary) -> bool: return HouseShell.plan(h["W"], h["D"], h["floors"], h["brick"], h["variant"], h["city"]).any(func(s: Array) -> bool: return s[5] == "so"))
	L = await _at(w, q2, "so", 0.8)
	e = B.entry(L, "so")
	e["st"] = "he"
	cam = _cam(w)
	_look(cam, L, e, Vector3(1.9, 1.6, 2.2), Vector3(0, 1.0, 0))
	await w._wait(0.6)
	await w._shot("7_cua_so")
	B.climb(L, e, true)
	for k in 4:
		await w._wait(0.32)
		await w._shot("8_treo_%d" % k)
	await w._wait(1.0)
	cam.queue_free()
	w.hud.visible = true
	ch.camera.current = true
	# Chợ.
	B.book()["sack"] = [["lua", "binh_minh"], ["nhan", "kim_sa"], ["nhan", "kim_sa"], ["dong_ho", "binh_minh"]]
	w.hud.call("open_port_panel", 0) if w.hud.has_method("open_port_panel") else (w.hud.get("_port") as PortPanel).open(0, "Chợ")   # no-tr
	await w._wait(0.4)
	await w._shot("9_cho")
	(w.hud.get("_port") as Control).visible = false


## Đi bộ dọc phố đông nhà: khung nặng nhất, nhà dựng rải khung thế nào.
static func _fps(w: Node) -> void:
	var B := _burg(w)
	_quiet(w)
	B.stats = {}
	B.slow = []
	var ch: PlayerCharacter = w.character
	var isl: Island = w.islands[0]
	var hs: Array = isl.homes.filter(func(h: Dictionary) -> bool: return Burglary.usable(h))
	hs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["at"] as Vector3).x < (b["at"] as Vector3).x)
	var t0 := Time.get_ticks_msec()
	while B._warm < 2 and Time.get_ticks_msec() - t0 < 30000:
		ch.place(B.frame_of(isl, hs[0]) * Vector3(0, 0.4, float(hs[0]["D"]) * 0.5 + 7.0), 0.0)
		await w._wait(0.2)
	print("FPS nap ", Time.get_ticks_msec() - t0, " ms")   # no-tr
	var ms: Array = []
	var worst: Array = []
	for i in mini(hs.size(), 14):
		var h: Dictionary = hs[i]
		var xf := B.frame_of(isl, h)
		ch.place(xf * Vector3(0, 0.4, float(h["D"]) * 0.5 + 5.0), 0.0)
		for k in 25:
			await w.get_tree().process_frame
		var t := 0.0
		while t < 2.5:
			await w.get_tree().process_frame
			var d := w.get_process_delta_time()
			t += d
			ms.append(d * 1000.0)
			worst.append([d * 1000.0, str(h["id"]), snappedf(t, 0.01), B._jobs.size()])
	ms.sort()
	worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var sum := 0.0
	for v: float in ms:
		sum += v
	print("FPS tb=", snappedf(1000.0 * ms.size() / sum, 0.1), " p99=", snappedf(ms[int(ms.size() * 0.99)], 0.1), " ms, nang nhat=", worst.slice(0, 6))   # no-tr
	var pk := 0.0
	for id: String in B.stats:
		pk = maxf(pk, float(B.stats[id]["peak"]))
	print("FPS so nha dung=", B.stats.size(), " buoc nang nhat=", pk, " ", B.stats.values().slice(0, 14))   # no-tr
	print("FPS buoc cham=", B.slow)   # no-tr
	_ok(pk < 16.0, "fps buoc_dung", pk)
