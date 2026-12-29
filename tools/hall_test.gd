extends RefCounted
## GM_SCENE=halls (AF3): nhà lớn vào được và vật dùng được ngoài phố. GM_PART (trống = tất cả trừ "anh", ngăn bằng dấu phẩy):
##   di    = bấm phím đi bộ từ ngoài phố lên thềm, mở cửa, vào giữa nhà, ra lại; camera không lọt qua tường; năm công trình.
##   nguoi = người trong nhà làm việc và đi lại một lúc: không ai lấn vào đồ đạc, tường, người khác; ai cũng có việc.
##   viec  = nộp phạt, lệnh truy bắt, thắp nến, quyên góp, tin giá, hợp đồng chở hàng (nhận, giao).
##   tron  = lính đuổi vào nhà qua cửa; nấp trong toà giải tội thì mất dấu; ra lại không kẹt.
##   luu   = lưu / đọc lại, save cũ không có khoá, save hỏng.
##   pho   = vật ngoài phố và trên đường (scripts/street.gd).
##   anh   = chụp trong ngoài từng nơi (cần GM_SHOT, chạy có cửa sổ). GM_ONLY=<id> để chụp một nơi. GM_NIGHT=1: ban đêm.
##   anhpho = chụp vật ngoài phố và động tác uống, ăn, ngồi, đi xe.
## In từng mục "HALL <tên> ok=..." rồi "HALLS OK" / "HALLS FAIL [...]".

static var bad: Array = []


static func _ok(c: bool, tag: String, info: Variant = "") -> void:
	print("HALL ", tag, " ok=", c, ("  (" + str(info) + ")") if str(info) != "" else "")
	if not c:
		bad.append(tag)


static func run(w: Node) -> void:
	bad = []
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
	w._do_land({"type": "port", "island": w.islands[0]})
	await w._wait(1.0)
	w.mode = w.Mode.FOOT
	w.character.set_active(true)
	_ok(w.halls.places.size() == 5, "so_nha", w.halls.places.map(func(e: Dictionary) -> String: return str(e["id"])))
	var want := OS.get_environment("GM_PART")
	for part: String in ["di", "bam", "nguoi", "viec", "tron", "luu", "pho", "anh", "anhpho", "fps"]:
		if want == "" and (part.begins_with("anh") or part == "fps") or want != "" and not want.split(",").has(part):
			continue
		match part:
			"di":
				await _di(w)
			"nguoi":
				await _nguoi(w)
			"viec":
				await _viec(w)
			"bam":
				await _bam(w)
			"tron":
				await _tron(w)
			"luu":
				await _luu(w)
			"pho":
				await _pho(w)
			"anh":
				await _anh(w)
			"anhpho":
				await _anh_pho(w)
			"fps":
				await _fps(w)
	print("HALLS OK" if bad.is_empty() else "HALLS FAIL %s" % str(bad))


static func _hour(w: Node, h: float) -> void:
	if w.daynight != null:
		w.daynight.call("set_hour", h)


static func _only(e: Dictionary) -> bool:
	var o := OS.get_environment("GM_ONLY")
	return o == "" or str(e["id"]).begins_with(o)


## Đặt người chơi ngoài phố trước cửa e, chờ khu phố và nội thất dựng xong.
static func _front(w: Node, e: Dictionary, out := 2.2) -> void:
	var xf: Transform3D = e["xf"]
	var pl: Rect2 = e["plat"]
	var run: float = 0.38 * ceilf(float(e["ph"]) / 0.17)
	var at := xf * Vector3(float(e["doors"][0]["x"]), 0.0, pl.end.y + run + out)
	var isl: Island = e["isl"]
	for sx: float in [3.4, -3.4, 5.0, -5.0]:
		if isl.clear_at(Vector2(at.x - isl.position.x, at.z - isl.position.z), 0.5):
			break
		at = xf * Vector3(float(e["doors"][0]["x"]) + sx, 0.0, pl.end.y + run + out)
	w.mainland.prepare(at)
	at.y = w.terrain_height(at) + 0.6
	w._land_island = e["isl"]
	w.character.place(at, xf.basis.get_euler().y + PI)
	w.character.cam_yaw = xf.basis.get_euler().y
	w.character.cam_pitch = -0.1
	var t := 0.0
	while not w.halls.live.has(str(e["id"])) and t < 20.0:
		await w._wait(0.1)
		t += 0.1
	await w._wait(1.0)


static func _local(w: Node, e: Dictionary) -> Vector3:
	return (e["inv"] as Transform3D) * w.character.global_position


## Đi bộ bằng phím tới điểm cục bộ to (chỉ xz). Trả quãng còn thiếu.
static func _walk(w: Node, e: Dictionary, to: Vector2, limit := 12.0, stop := 0.35) -> float:
	var t := 0.0
	Input.action_press("move_fwd")
	var d := 1e9
	while t < limit:
		var l := _local(w, e)
		var v := to - Vector2(l.x, l.z)
		d = v.length()
		if d < stop:
			break
		var g := (e["xf"] as Transform3D).basis * Vector3(v.x, 0, v.y)
		w.character.cam_yaw = atan2(g.x, g.z) + PI
		await w._wait(0.05)
		t += 0.05
		_cam_check(w, e)
	Input.action_release("move_fwd")
	await w._wait(0.25)
	return d


static var cam_bad := 0
static var cam_info := ""
static var _cam_run := 0


## Camera không nằm trong tường / ngoài tường khi người ở trong.
static func _cam_check(w: Node, e: Dictionary) -> void:
	var ch: PlayerCharacter = w.character
	var a := ch.arm.global_position
	var b := ch.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, [ch.get_rid()])
	var hit: Dictionary = w.get_world_3d().direct_space_state.intersect_ray(q)
	_cam_run = _cam_run + 1 if not hit.is_empty() else 0
	if _cam_run >= 2:      # một mẫu lẻ là do người đã bước mà camera chưa kịp tính lại trong khung đó
		cam_bad += 1
		cam_info = "%s cam=%s" % [str(e["id"]), str((e["inv"] as Transform3D) * b)]


static func _di(w: Node) -> void:
	for e: Dictionary in w.halls.places:
		if not _only(e):
			continue
		var id := str(e["id"])
		cam_bad = 0
		await _front(w, e)
		print("HALL dựng ", id, " ", w.halls.stats.get(id, {}))
		_ok(w.halls.live.has(id), "dung_" + id)
		var d: Dictionary = e["doors"][0]
		var dx := float(d["x"])
		var zi := float(d["zi"])
		# Cửa đóng: đi thẳng vào phải bị chặn.
		w.hud.close_modal()
		await _walk(w, e, Vector2(dx, (e["plat"] as Rect2).end.y + 0.38 * ceilf(float(e["ph"]) / 0.17) + 0.7), 6.0)
		await _walk(w, e, Vector2(dx, (e["plat"] as Rect2).end.y - 0.6), 6.0)
		await _walk(w, e, Vector2(dx, zi - 1.5), 6.0)
		var l := _local(w, e)
		_ok(l.z > zi and absf(l.y) < 0.4, "cua_dong_chan_" + id, l)
		var opt: Dictionary = w._foot_opt
		_ok(str(opt.get("text", "")).contains("Mở cửa"), "chu_mo_cua_" + id, opt.get("text", ""))
		w._interact()
		await w._wait(1.8)
		_ok(w.halls.door_open(e), "mo_cua_" + id)
		var rm: Rect2 = e["room"]
		var left := await _walk(w, e, Vector2(dx, zi - 1.6), 8.0)
		l = _local(w, e)
		_ok(left < 0.5 and w.halls.sheltered() and absf(l.y) < 0.3, "vao_" + id, "%s con %.2f" % [l, left])
		# Đi quanh vài chỗ trống trong phòng.
		var g: AStarGrid2D = (w.halls.live[id]["crowd"] as HallCrowd).grid
		for k: Vector2 in [Vector2(0.25, 0.3), Vector2(0.75, 0.3), Vector2(0.5, 0.75)]:
			var goal := rm.position + rm.size * k
			var cr: HallCrowd = w.halls.live[id]["crowd"]
			var at := g.get_point_position(cr.free_cell(goal, 12))
			var here := _local(w, e)
			for p: Vector2 in cr.path(Vector2(here.x, here.z), at):
				await _walk(w, e, p, 5.0, 0.28)
			l = _local(w, e)
			_ok(Vector2(l.x, l.z).distance_to(at) < 0.7 and l.y > -0.2 and l.y < 0.6, "di_trong_%s_%s" % [id, str(k)], "%s -> %s" % [l, at])
		var here2 := _local(w, e)
		var cr2: HallCrowd = w.halls.live[id]["crowd"]
		for p: Vector2 in cr2.path(Vector2(here2.x, here2.z), Vector2(dx, zi - 1.5)):
			await _walk(w, e, p, 5.0, 0.28)
		if not w.halls.door_open(e):
			w.halls.set_door(e, true)
			await w._wait(1.6)
		left = await _walk(w, e, Vector2(dx, (e["plat"] as Rect2).end.y + 2.6), 9.0)
		_ok(left < 0.6 and not w.halls.sheltered(), "ra_" + id, _local(w, e))
		await w._wait(8.5)
		_ok(not w.halls.door_open(e), "cua_tu_khep_" + id, e["doors"][0]["a"])
		_ok(cam_bad == 0, "camera_" + id, "%d %s" % [cam_bad, cam_info])


## Đứng sát cửa đóng ở nhiều chỗ (chính giữa hai cánh, lệch hai bên), bấm F: cửa phải mở.
static func _bam(w: Node) -> void:
	for e: Dictionary in w.halls.places:
		if not _only(e):
			continue
		var id := str(e["id"])
		await _front(w, e)
		var d: Dictionary = e["doors"][0]
		for dx: float in [0.0, 0.004, -0.3]:
			for dz: float in [0.44, 0.7]:
				w.halls.set_door(e, false)
				d["a"] = 0.0
				w.halls._set_leaf(d)
				var at: Vector3 = (e["xf"] as Transform3D) * Vector3(float(d["x"]) + dx, 0.05, float(d["zi"]) + dz)
				w.character.place(at, (e["xf"] as Transform3D).basis.get_euler().y + PI)
				await w._wait(0.4)
				var txt := str(w._foot_opt.get("text", ""))
				var l0 := _local(w, e)
				w._interact()
				await w._wait(1.8)
				_ok(w.halls.door_open(e), "bam_mo_%s_%.3f_%.2f" % [id, dx, dz], "%s | want %s a %.2f | %s -> %s | deed %s" % [txt, d["want"], float(d["a"]), l0, _local(w, e), w.character.deed.on])


static func _nguoi(w: Node) -> void:
	for e: Dictionary in w.halls.places:
		if not _only(e):
			continue
		_hour(w, 10.0)       # đi hết các nhà trước là tới đêm, khách về hết, chỉ còn người trực
		var id := str(e["id"])
		await _front(w, e, 3.0)
		var cr: HallCrowd = w.halls.live[id]["crowd"]
		var kit: HallKit.R = w.halls.live[id]["kit"]
		var kinds := {}
		var worst := 0.0
		var wi := ""
		var pair := 9.0
		var pi := ""
		var moved := {}
		var start := {}
		for c_v: Variant in cr.people:
			start[c_v] = (c_v as Node3D).global_position
		Engine.time_scale = 4.0
		for i in 400:
			await w._wait(0.2)
			for c_v: Variant in cr.people:
				var c := c_v as HallCrowd.Clerk
				if c.state == "lam":
					kinds[str(c.st["kind"])] = int(kinds.get(str(c.st["kind"]), 0)) + 1
				var lp := (e["inv"] as Transform3D) * c.global_position
				if (start[c_v] as Vector3).distance_to(c.global_position) > 1.0:
					moved[c_v] = true
				if c.state == "di":
					for q: Array in kit.rects:
						var push := Island._ob_push([1, q[0].x, q[0].y, q[1].x, q[1].y, -float(q[2])], Vector2(lp.x, lp.z), 0.2).length()
						if push > worst:
							worst = push
							wi = "%s %s tai %s do %s" % [c.job, c.state, str(lp), str(q)]
				for o_v: Variant in cr.people:
					if o_v != c_v and (c.state == "di" or (o_v as HallCrowd.Clerk).state == "di"):
						var dd := c.global_position.distance_to((o_v as Node3D).global_position)
						if dd < pair:
							pair = dd
							pi = "%s/%s" % [c.job, (o_v as HallCrowd.Clerk).job]
		Engine.time_scale = 1.0
		_ok(worst < 0.06, "khong_lan_do_" + id, "%.3f %s" % [worst, wi])
		_ok(pair > 0.38, "khong_lan_nguoi_" + id, "%.2f %s" % [pair, pi])
		_ok(kinds.size() >= 2, "co_viec_" + id, kinds)
		print("HALL ", id, " người=", cr.people.size(), " đã đi chỗ khác=", moved.size())


# ---------- Việc làm được ----------

static func _place_by(w: Node, id: String) -> Dictionary:
	for e: Dictionary in w.halls.places:
		if str(e["id"]) == id:
			return e
	return {}


## Đứng trong nhà e tại điểm cục bộ p.
static func _inside(w: Node, e: Dictionary, p: Vector3) -> void:
	await _front(w, e)
	w.character.place((e["xf"] as Transform3D) * (p + Vector3(0, 0.15, 0)), (e["xf"] as Transform3D).basis.get_euler().y + PI)
	await w._wait(0.5)


static func _opt(w: Node, has: String) -> bool:
	return str(w._foot_opt.get("text", "")).contains(has)


static func _viec(w: Node) -> void:
	var qs: Node = w.quests
	qs.data["active"] = []
	Game.town = {}
	# Toà thị chính: nộp phạt từng sao, nộp hết, nhận lệnh truy bắt.
	var e := _place_by(w, "kim_sa/thi_chinh")
	await _front(w, e)
	Game.gold = 5000
	Game.notoriety = 2.6
	_ok(w.halls.pay_fine(false) and absf(Game.notoriety - 1.6) < 0.01 and Game.gold == 5000 - Halls.FINE, "nop_mot_sao", [Game.notoriety, Game.gold])
	w.halls.open_warrants()
	var rows: Array = w.halls._warrant_rows()
	_ok(rows.size() == 2 and not bool(rows[0]["ok"]), "bi_truy_na_khong_nhan_lenh", rows.size())
	w.hud.close_modal()
	_ok(w.halls.pay_fine(true) and Game.notoriety == 0.0 and Game.gold == 5000 - Halls.FINE * 3, "nop_het", Game.gold)
	_ok(not w.halls.pay_fine(true), "sach_thi_khong_thu")
	Game.gold = 10
	Game.notoriety = 1.0
	_ok(not w.halls.pay_fine(true) and Game.gold == 10 and Game.notoriety == 1.0, "thieu_tien_khong_nop")
	Game.notoriety = 0.0
	Game.gold = 5000
	var kit: HallKit.R = w.halls.live[str(e["id"])]["kit"]
	await _inside(w, e, kit.pts["bang"])
	_ok(_opt(w, "lệnh truy bắt"), "chu_bang_lenh", w._foot_opt.get("text", ""))
	w._interact()
	await w._wait(0.3)
	_ok(w.hud.modal != "", "mo_bang_lenh", w.hud.modal)
	w.hud.close_modal()
	var ws: Array = w.halls.warrants().duplicate()
	_ok(ws.size() == 2, "hai_lenh_moi_ngay", ws.map(func(q: Dictionary) -> String: return "%s %d" % [q["kind"], q["reward"]]))
	_ok(w.halls.take_warrant(ws[0]) and (qs.data["active"] as Array).has(ws[0]) and w.halls.warrants().size() == 1, "nhan_lenh")
	qs.data["active"] = []
	# Nói chuyện với quan toà mở bàn việc.
	var cr: HallCrowd = w.halls.live[str(e["id"])]["crowd"]
	var boss: HallCrowd.Clerk = null
	for c_v: Variant in cr.people:
		if (c_v as HallCrowd.Clerk).title != "":
			boss = c_v
			break
	_ok(boss != null, "co_quan")
	if boss != null:
		w.halls._talk(e, boss)
		_ok(w.hud.modal == "dialogue", "quan_noi")
		w.hud.close_modal()
	w.halls.open_hall_desk()
	_ok(w.hud.modal != "", "ban_viec")
	w.hud.close_modal()
	# Nhà thờ: nến, quyên góp.
	e = _place_by(w, "vong_hai/nha_tho")
	await _front(w, e)
	kit = w.halls.live[str(e["id"])]["kit"]
	await _inside(w, e, kit.pts["nen"])
	_ok(_opt(w, "nến"), "chu_nen", w._foot_opt.get("text", ""))
	Game.morale = 50.0
	var g0: int = Game.gold
	w._interact()
	await w._wait(1.4)
	_ok(Game.gold == g0 - Halls.CANDLE and Game.morale > 53.0, "thap_nen", [Game.gold - g0, Game.morale])
	var m1: float = Game.morale
	w.halls.light_candle(e)
	_ok(absf(Game.morale - m1) < 0.5, "nen_thu_hai_khong_cong_nhue_khi", Game.morale - m1)
	await _inside(w, e, kit.pts["hom"])
	_ok(_opt(w, "quyên góp"), "chu_hom", w._foot_opt.get("text", ""))
	g0 = Game.gold
	m1 = Game.morale
	_ok(w.halls.donate(Halls.GIFTS[1]) and Game.gold == g0 - int(Halls.GIFTS[1][0]) and Game.morale > m1 + 12.0, "quyen_gop", Game.morale - m1)
	_ok(not w.halls.donate(Halls.GIFTS[0]), "quyen_gop_moi_ngay_mot_lan")
	# Nhà hội: tin giá, hợp đồng chở hàng nhận rồi giao.
	for id: String in ["lam_hai/nha_hoi", "lo_gom/nha_hoi"]:
		e = _place_by(w, id)
		await _front(w, e)
		kit = w.halls.live[id]["kit"]
		await _inside(w, e, kit.pts["bang_gia"])
		_ok(_opt(w, "bảng giá"), "chu_bang_gia_" + id, w._foot_opt.get("text", ""))
		var best: Array = w.halls.price_best()
		_ok(best.size() >= 3 and int(best[0]["sell"]) > int(best[0]["buy"]), "tin_gia_" + id, best.slice(0, 2).map(func(r: Dictionary) -> String: return "%s %d->%d" % [r["id"], r["buy"], r["sell"]]))
		for l: Label3D in kit.labels:
			print("HALL bảng giá ", l.text.replace("\n", " | "), " px=", snappedf(l.pixel_size, 0.0001))
		w.halls.price_news()
		_ok(w.hud.modal == "dialogue", "doc_tin_gia_" + id)
		w.hud.close_modal()
		var q: Dictionary = w.halls.trade_offer(e)
		_ok(not q.is_empty() and int(q["reward"]) > 0, "co_chuyen_hang_" + id, "%s thuong %d" % [q.get("title", ""), int(q.get("reward", 0))])
		_ok(w.halls.take_trade(e) and (qs.data["active"] as Array).has(q), "nhan_chuyen_" + id)
		_ok(w.halls.trade_offer(e).is_empty(), "moi_ngay_mot_chuyen_" + id)
		var dest: Island = null
		for isl: Island in w.islands:
			if str(isl.def["id"]) == str(q["island"]):
				dest = isl
		Game.res[str(q["res"])] = int(q["n"]) - 1
		g0 = Game.gold
		qs.on_island_arrive(dest)
		await w._wait(0.3)
		_ok((qs.data["active"] as Array).has(q) and Game.gold == g0, "thieu_hang_chua_giao_" + id)
		Game.res[str(q["res"])] = int(q["n"]) + 2
		if id == "lam_hai/nha_hoi":
			qs.on_island_arrive(dest)
		else:
			# Mua bù ngay tại cảng đích (không rời đảo): vẫn giao được.
			var was: Island = w._here_island
			w._here_island = dest
			qs._check_trade()
			w._here_island = was
		await w._wait(0.3)
		_ok(not (qs.data["active"] as Array).has(q) and Game.gold == g0 + int(q["reward"]) and int(Game.res[str(q["res"])]) == 2, "giao_hang_" + id, [Game.gold - g0, Game.res[str(q["res"])]])


# ---------- Lính đuổi, nấp toà giải tội ----------

static func _tron(w: Node) -> void:
	var e := _place_by(w, "vong_hai/nha_tho")
	var xf: Transform3D = e["xf"]
	await _front(w, e)
	var kit: HallKit.R = w.halls.live[str(e["id"])]["kit"]
	Game.notoriety = 1.6
	w.character.hp = w.character.max_hp
	await _inside(w, e, Vector3(0, 0, (e["room"] as Rect2).get_center().y))
	var at := xf * Vector3(0.6, 0.0, (e["plat"] as Rect2).end.y + 7.0)
	at.y = w.terrain_height(at)
	var f := Fighter.spawn(w, w, at, "enemy", "guard")
	f.alert(w.character, false)
	# Lính đuổi qua cửa vào nhà.
	var t := 0.0
	var worst := 0.0
	while t < 16.0 and not w.halls.in_room(e, f.global_position):
		await w._wait(0.1)
		t += 0.1
		if OS.get_environment("GM_DEBUG") != "" and int(t * 10) % 5 == 0:
			var d0: Dictionary = e["doors"][0]
			var lf := (e["inv"] as Transform3D) * f.global_position
			print("  %.1f %s a=%.2f want=%.0f lf=%s ground=%.2f via=%s push=%s folk=%d" % [t, f.state, d0["a"], d0["want"], str(lf), w.halls.floor_at(f.global_position, -99.0) - (e["xf"] as Transform3D).origin.y,
				str((e["inv"] as Transform3D) * w.halls.via(f.global_position, w.character.global_position)), str((e["inv"] as Transform3D) * w.halls.push_out((e["xf"] as Transform3D) * (lf - Vector3(0, 0, 0.1)))), w.halls._around(e, d0).size()])
		w.character.hp = w.character.max_hp
	_ok(w.halls.in_room(e, f.global_position), "linh_vao_nha", "%.1f s %s" % [t, str((e["inv"] as Transform3D) * f.global_position)])
	# Đang bị nhìn thấy thì không nấp được.
	w.character.global_position = xf * ((kit.pts["toa"] as Vector3) + Vector3(0, 0.1, 0))
	await w._wait(0.4)
	w.character.hp = w.character.max_hp
	if f.state == "combat":
		_ok(not w.halls.enter_booth(e), "bi_nhin_thay_khong_nap_duoc")
	# Lính ra ngoài (kẻ địch mất tầm nhìn): đặt lính ra trước cửa, khép cửa, rồi nấp.
	f.global_position = at
	f.home = at
	w.halls.set_door(e, false)
	await w._wait(1.6)
	f.state = "combat"
	f.set("_target", w.character)
	_ok(w.halls.enter_booth(e), "nap_vao_toa")
	await w._wait(0.4)
	_ok(w.character.hidden and not w.character.visible and w.character.visibility() == 0.0, "da_an_minh")
	_ok(f.state != "combat", "linh_mat_dau", f.state)
	var hp0: float = w.character.hp
	Engine.time_scale = 4.0
	var seen := false
	for i in 60:
		await w._wait(0.4)
		seen = seen or f.state == "combat"
	Engine.time_scale = 1.0
	_ok(not seen and w.character.hp >= hp0 - 0.5, "linh_khong_tim_thay", [f.state, w.character.hp - hp0])
	_ok(Game.notoriety < 1.3, "nap_lau_bot_truy_na", Game.notoriety)
	_ok(_opt(w, "Ra khỏi"), "chu_ra_toa", w._foot_opt.get("text", ""))
	if is_instance_valid(f):
		f.queue_free()
		w.combatants.erase(f)
	w._interact()
	await w._wait(0.5)
	_ok(not w.character.hidden and w.character.visible and w.halls.hiding.is_empty() and w.character.camera.current, "ra_khoi_toa")
	var from := _local(w, e)
	var left := await _walk(w, e, Vector2(0.0, from.z), 5.0)
	_ok(left < 0.5, "ra_toa_khong_ket", left)
	Game.notoriety = 0.0


# ---------- Lưu, đọc ----------

static func _luu(w: Node) -> void:
	var e := _place_by(w, "lam_hai/nha_hoi")
	await _front(w, e)
	Game.town = {}
	Game.town["nen"] = int(Game.day_count)
	Game.town["cao_thi"] = int(Game.day_count)
	w.halls.warrants()
	var q: Dictionary = w.halls.trade_offer(e)
	var js := JSON.stringify(Game.save_data())
	var back: Variant = JSON.parse_string(js)
	Game.town = {}
	Game.apply_save(back)
	_ok(int(Game.town.get("nen", -1)) == int(Game.day_count) and Halls._done_today("cao_thi"), "luu_viec_trong_ngay", Game.town.keys())
	_ok((Game.town["lenh"] as Array).size() == 2 and w.halls.warrants().size() == 2, "luu_lenh")
	var q2: Dictionary = w.halls.trade_offer(e)
	_ok(str(q2.get("id", "")) == str(q["id"]) and int(q2.get("n", 0)) == int(q["n"]), "luu_chuyen_hang", q2.get("title", ""))
	_ok(w.halls.take_trade(e), "nhan_chuyen_sau_khi_doc")
	var old: Dictionary = JSON.parse_string(js)
	old.erase("town")
	Game.apply_save(old)
	_ok(Game.town.get("lenh", null) is Array and Game.town.get("buon", null) is Dictionary and not Halls._done_today("nen"), "save_cu", Game.town)
	for junk: Variant in ["x", 5, [1, 2], {"nen": "a", "lenh": [1, {"kind": "zz"}], "buon": {"zz": 1, "lam_hai/nha_hoi": {"ngay": 3, "q": 7}}}, {"lenh": {}, "buon": []}]:
		var d2: Dictionary = JSON.parse_string(js)
		d2["town"] = junk
		Game.apply_save(d2)
		w.halls.warrants()
		w.halls.trade_offer(e)
		_ok(Game.town.get("lenh", null) is Array and Game.town.get("buon", null) is Dictionary, "save_hong", junk)
	w.quests.data["active"] = []


# ---------- Ngoài phố ----------

static func _go(w: Node, p: Vector3, look: Vector3) -> void:
	w.mainland.prepare(p)
	var isl: Island = null
	for i_v: Variant in w.islands:
		if isl == null or (i_v as Island).position.distance_to(p) < isl.position.distance_to(p):
			isl = i_v
	w._land_island = isl
	p.y = w.terrain_height(p) + 0.4
	var d := look - p
	w.character.place(p, atan2(d.x, d.z))
	w.character.cam_yaw = atan2(d.x, d.z) + PI
	w.character.cam_pitch = -0.2
	await w._wait(0.8)
	w.street.build_now(p)
	await w._wait(0.6)


## Đi bằng phím tới điểm toàn cục to.
static func _walk_to(w: Node, to: Vector3, limit := 9.0, stop := 0.4) -> float:
	var t := 0.0
	var d := 1e9
	Input.action_press("move_fwd")
	while t < limit:
		var v: Vector3 = (to - (w.character as Node3D).global_position) * Vector3(1, 0, 1)
		d = v.length()
		if d < stop:
			break
		w.character.cam_yaw = atan2(v.x, v.z) + PI
		await w._wait(0.05)
		t += 0.05
	Input.action_release("move_fwd")
	await w._wait(0.3)
	return d


## Chỗ trống cách món đồ một quãng để đi bộ lại.
static func _start_at(it: Dictionary, r: float) -> Vector3:
	var xf: Transform3D = it["xf"]
	var isl: Island = it.get("isl")
	for a: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2]:
		var p := xf * (Vector3(sin(a), 0, cos(a)) * r)
		if isl == null or isl.clear_at(Vector2(p.x - isl.position.x, p.z - isl.position.z), 0.45):
			return p
	return xf * Vector3(0, 0, r)


static func _of(w: Node, kind: String, isl := "") -> Array:
	return (w.street.items as Array).filter(func(it: Dictionary) -> bool: return it["kind"] == kind and (isl == "" or it.has("isl") and str((it["isl"] as Island).def["id"]) == isl))


## Bỏ lính đã rút gươm vì lúc nãy bị truy nã (kịch bản tự nâng truy nã), hồi máu.
static func _calm(w: Node) -> void:
	for f_v: Variant in (w.combatants as Array).duplicate():
		if is_instance_valid(f_v) and f_v is Fighter and (f_v as Fighter).ship == null and (f_v as Fighter).team == "enemy":
			w.combatants.erase(f_v)
			(f_v as Node).queue_free()
	w.character.hp = w.character.max_hp


static func _pho(w: Node) -> void:
	var st: Street = w.street
	var ch: PlayerCharacter = w.character
	var count := {}
	for it: Dictionary in st.items:
		var k := "%s@%s" % [it["kind"], str((it["isl"] as Island).def["id"]) if it.has("isl") else "-"]
		count[k] = int(count.get(k, 0)) + 1
	print("HALL phố có ", count)
	for id: String in Street.TOWNS:
		for k: String in ["bench", "board", "stall", "bell"]:
			var want := int(Street.TOWNS[id][k])
			_ok(_of(w, k, id).size() >= want, "du_%s_%s" % [k, id], "%d/%d" % [_of(w, k, id).size(), want])
	_ok(_of(w, "coach").size() == Street.COACHES.size(), "du_xe_ngua", _of(w, "coach").map(func(c: Dictionary) -> String: return str(c["id"])))
	_ok(_of(w, "well").size() >= 4, "du_gieng", _of(w, "well").size())
	Game.notoriety = 0.0
	Game.gold = 1000
	# Mọi món: đi bộ từ ngoài vào tới tầm bấm, có chữ F đúng.
	var words := {"well": "Múc nước", "bench": "Ngồi nghỉ", "board": "cáo thị", "bell": "chuông", "stall": "bánh", "coach": "xe ngựa"}
	for it: Dictionary in st.items:
		var o := (it["xf"] as Transform3D).origin
		var k := str(it["kind"])
		var goal: Vector3
		match k:
			"well":
				goal = _start_at(it, float(it["r"]) + 0.75)
			"coach":
				goal = (it["xf"] as Transform3D) * Vector3(1.35, 0, 0.7)
			"stall":
				goal = (it["xf"] as Transform3D) * Vector3(0, 0, 1.45)
			"bench":
				goal = (it["xf"] as Transform3D) * Vector3(0.42, 0, 0.75)
			_:
				goal = (it["xf"] as Transform3D) * Vector3(0, 0, 0.95)
		var start := _start_at(it, 4.2) if k != "coach" else (it["xf"] as Transform3D) * Vector3(4.0, 0, 0.7)
		await _go(w, start, o)
		w.hud.close_modal()
		var left := await _walk_to(w, goal, 7.0)
		var texts: Array = st.foot_options(ch.global_position).map(func(q: Array) -> String: return str(q[2]["text"]))
		var hit := texts.any(func(t: String) -> bool: return t.contains(str(words[k])))
		_ok(hit and left < 1.3, "toi_duoc_%s_%d" % [k, it["n"]], "%s con %.2f %s o %s" % ["" if hit else "KHONG CO CHU", left, str(texts), str((it["isl"] as Island).def["id"]) if it.has("isl") else str(o.round())])
	# Uống nước.
	var well: Dictionary = _of(w, "well")[0]
	await _go(w, _start_at(well, float(well["r"]) + 0.7), (well["xf"] as Transform3D).origin)
	ch.hp = ch.max_hp * 0.4
	ch.stamina = 0.2
	st.drink(well)
	_ok(not st._act.is_empty(), "bat_dau_uong")
	var near := 9.0
	for i in 50:
		await w._wait(0.1)
		if not st._act.is_empty():
			var pr: Node3D = st._act["prop"]
			var head: Vector3 = ch.human.skeleton.global_transform * ch.human.skeleton.get_bone_global_pose(ch.human.skeleton.find_bone("DEF-head")).origin
			near = minf(near, pr.global_position.distance_to(head))
	_ok(st._act.is_empty() and ch.hp > ch.max_hp * 0.5 and ch.stamina > 0.95, "uong_xong", [ch.hp / ch.max_hp, ch.stamina])
	_ok(near < 0.26, "coc_len_mieng", near)
	# Ngồi ghế.
	var bench: Dictionary = _of(w, "bench", "kim_sa")[0]
	await _go(w, (bench["xf"] as Transform3D) * Vector3(0.42, 0, 1.3), (bench["xf"] as Transform3D).origin)
	ch.hp = ch.max_hp * 0.4
	st.sit(bench, st._seats(bench)[1])
	await w._wait(4.0)
	var sk: Skeleton3D = ch.human.skeleton
	var hip := (bench["xf"] as Transform3D).affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("DEF-hips")).origin)
	_ok(not st._sit.is_empty() and ch.hp > ch.max_hp * 0.43, "ngoi_hoi_mau", ch.hp / ch.max_hp)
	_ok(hip.y > 0.5 and hip.y < 0.68 and absf(hip.z) < 0.14, "ngoi_dung_mat_ghe", hip)
	Input.action_press("move_fwd")
	await w._wait(0.8)
	Input.action_release("move_fwd")
	_ok(st._sit.is_empty() and ch.human.position.length() < 0.05, "bam_di_thi_dung_day")
	# Cáo thị.
	var board: Dictionary = _of(w, "board", "kim_sa")[0]
	await _go(w, (board["xf"] as Transform3D) * Vector3(0, 0, 1.0), (board["xf"] as Transform3D).origin)
	st.read_board()
	_ok(w.hud.modal == "dialogue", "doc_cao_thi")
	w.hud.close_modal()
	Game.town.erase("cao_thi")
	Game.notoriety = 2.0
	await w._wait(0.4)
	_ok((st.live[board["n"]]["wanted"] as Node3D).visible, "to_truy_na_hien")
	var guards: Array = []
	for cr_v: Variant in w.crowds:
		for c_v: Variant in (cr_v as Crowd).people:
			if (c_v as Crowd.Citizen).kind == "guard":
				guards.append(c_v)
	var watched: bool = st._guard_sees(18.0)
	var done := st.tear_poster()
	_ok(done and absf(Game.notoriety - 1.5) < 0.05 or watched and absf(Game.notoriety - 2.25) < 0.05, "xe_to_truy_na", [done, watched, Game.notoriety])
	Game.town["cao_thi"] = int(Game.day_count)
	Game.notoriety = 1.5
	if not st._guard_sees(18.0):
		_ok(not st.tear_poster() and absf(Game.notoriety - 1.5) < 0.05, "moi_ngay_xe_mot_lan", Game.notoriety)
	Game.notoriety = 0.0
	_calm(w)
	# Chuông.
	var bell: Dictionary = _of(w, "bell", "vong_hai")[0]
	await _go(w, (bell["xf"] as Transform3D) * Vector3(0, 0, 0.95), (bell["xf"] as Transform3D).origin)
	await w._wait(3.0)
	var bp := (bell["xf"] as Transform3D).origin
	var dist := func() -> Array:
		var o: Array = []
		for cr_v: Variant in w.crowds:
			if is_instance_valid(cr_v):
				for c_v: Variant in (cr_v as Crowd).people:
					if is_instance_valid(c_v) and (c_v as Crowd.Citizen).kind == "guard":
						o.append(snappedf((c_v as Node3D).global_position.distance_to(bp), 0.1))
		o.sort()
		return o
	var d0: Array = dist.call()
	var called := st.ring(bell)
	var best := 999.0
	var d1: Array = []
	for i in 40:
		await w._wait(0.5)
		d1 = dist.call()
		best = minf(best, float(d1[0]) if not d1.is_empty() else 999.0)
	print("HALL chuông: lính cách ", d0.slice(0, 3), " -> gần nhất ", best, " gọi được ", called)
	_ok(called >= 1 and best < 12.0, "linh_chay_toi_chuong", [d0.slice(0, 3), best])
	Game.notoriety = 0.0
	# Quầy bánh.
	var stall: Dictionary = _of(w, "stall", "kim_sa")[0]
	await _go(w, (stall["xf"] as Transform3D) * Vector3(0, 0, 1.4), (stall["xf"] as Transform3D).origin)
	ch.hp = ch.max_hp * 0.4
	Game.gold = 100
	_ok(st.buy_pie(stall) and Game.gold == 100 - Street.PIE, "mua_banh", Game.gold)
	await w._wait(6.4)
	_ok(st._act.is_empty() and ch.hp > ch.max_hp * 0.65, "an_banh_hoi_mau", ch.hp / ch.max_hp)
	Game.gold = 3
	_ok(not st.buy_pie(stall) and Game.gold == 3, "thieu_tien_khong_ban")
	# Người bán, phu xe làm việc, không lấn vào quầy / xe / ngựa.
	for it: Dictionary in [stall, _of(w, "coach", "kim_sa")[0]]:
		await _go(w, (it["xf"] as Transform3D) * Vector3(4.0, 0, 2.5), (it["xf"] as Transform3D).origin)
		var cr: HallCrowd = st.live[it["n"]]["crowd"]
		var kit: HallKit.R = st.live[it["n"]]["kit"]
		var kinds := {}
		var worst := 0.0
		Engine.time_scale = 4.0
		# Việc kế chọn ngẫu nhiên và phu xe có hai chỗ chải ngựa: chờ tới khi thấy đổi việc, tối đa 600 giây trong game.
		for i in 750:
			if i >= 200 and kinds.size() >= 2:
				break
			await w._wait(0.2)
			var c := cr.people[0] as HallCrowd.Clerk
			if c.state == "lam":
				kinds[str(c.st["kind"])] = int(kinds.get(str(c.st["kind"]), 0)) + 1
			else:
				var lp := (it["inv"] as Transform3D) * c.global_position
				for q: Array in kit.rects:
					worst = maxf(worst, Island._ob_push([1, q[0].x, q[0].y, q[1].x, q[1].y, -float(q[2])], Vector2(lp.x, lp.z), 0.2).length())
		Engine.time_scale = 1.0
		_ok(kinds.size() >= 2 and worst < 0.06, "nguoi_%s_lam_viec" % it["kind"], [kinds, worst])
	# Xe ngựa: tới từng trạm.
	Game.gold = 2000
	var ids: Array = Street.COACHES
	for i in ids.size():
		var a: Dictionary = _of(w, "coach", ids[i])[0]
		var b: Dictionary = _of(w, "coach", ids[(i + 1) % ids.size()])[0]
		await _go(w, (a["xf"] as Transform3D) * Vector3(1.6, 0, 0.7), (a["xf"] as Transform3D).origin)
		var g0: int = Game.gold
		var fare := st.fare(a["id"], b["id"])
		var h0: float = w.daynight.hour
		if i == 0:
			st.open_coach(a)
			_ok(w.hud.modal != "", "bang_xe_ngua")
			w.hud.close_modal()
		st.ride(a, b)
		await w._wait(4.0)
		var L: Dictionary = st.live.get(a["n"], {})
		var gone := (L["root"] as Node3D).position.distance_to((a["xf"] as Transform3D).origin) if not L.is_empty() else -1.0
		var t := 0.0
		while not st.riding.is_empty() and t < 20.0:
			await w._wait(0.2)
			t += 0.2
		await w._wait(1.8)
		var dd := ch.global_position.distance_to((b["xf"] as Transform3D).origin)
		_ok(st.riding.is_empty() and gone > 3.0 and dd < 3.5 and Game.gold == g0 - fare and ch.camera.current and ch.human.visible, "xe_%s_%s" % [a["id"], b["id"]],
			"lan banh %.1f m, xuong cach tram %.1f m, gia %d, %.1f -> %.1f gio" % [gone, dd, fare, h0, w.daynight.hour])
		var out := (b["xf"] as Transform3D) * Vector3(4.2, 0, 0.6)
		var lf := await _walk_to(w, out, 5.0)
		_ok(lf < 0.7, "xuong_xe_khong_ket_%s" % b["id"], lf)


# ---------- Ảnh ----------

## Đo trong cùng một lượt: phố có và không có phần AF3 (nội thất, người trong nhà, đồ ngoài phố, xe ngựa).
## Chạy -w --resolution 1920x1080 với GM_EXCLUSIVE=1.
static func _fps(w: Node) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for e: Dictionary in w.halls.places:
		var xf: Transform3D = e["xf"]
		var worst := 0.0
		await _go(w, xf * Vector3(6.0, 0, 26.0), xf.origin)
		w.character.cam_yaw = xf.basis.get_euler().y
		w.character.cam_pitch = -0.12
		for i in 420:
			await w.get_tree().process_frame
			if i > 5:
				worst = maxf(worst, w.get_process_delta_time())
		var r := {true: 0.0, false: 0.0}
		for on: bool in [true, false, true, false, true, false]:
			for n: Node3D in [w.halls, w.street]:
				n.visible = on
				n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
			await w._wait(0.6)
			var t0 := Time.get_ticks_usec()
			var n2 := 0
			while Time.get_ticks_usec() - t0 < 2500000:
				await w.get_tree().process_frame
				n2 += 1
			r[on] += n2 / ((Time.get_ticks_usec() - t0) / 1e6) / 3.0
		for n: Node3D in [w.halls, w.street]:
			n.visible = true
			n.process_mode = Node.PROCESS_MODE_INHERIT
		print("HALLFPS %s: có %.1f, tắt %.1f, khung tệ nhất lúc tới nơi %.1f ms" % [e["id"], r[true], r[false], worst * 1000.0])


static func _cam(w: Node) -> Camera3D:
	var c := Camera3D.new()
	c.near = 0.05
	c.far = 3000.0
	c.fov = 68.0
	w.add_child(c)
	c.current = true
	w.hud.visible = false
	return c


static func _anh(w: Node) -> void:
	for e: Dictionary in w.halls.places:
		if not _only(e):
			continue
		var id := str(e["id"])
		var tag := id.replace("/", "_")
		var xf: Transform3D = e["xf"]
		var rm: Rect2 = e["room"]
		await _front(w, e, 5.0)
		w.halls.set_door(e, true)
		await w._wait(2.0)
		var cam := _cam(w)
		var pl: Rect2 = e["plat"]
		cam.global_position = xf * Vector3(3.5, 1.8, pl.end.y + 8.0)
		cam.look_at(xf * Vector3(0, 2.2, pl.end.y - 3.0))
		await w._wait(0.6)
		await w._shot(tag + "_ngoai")
		var d: Dictionary = e["doors"][0]
		w.character.place(xf * Vector3(float(d["x"]) - 1.3, 0.1, float(d["zi"]) - 0.9), xf.basis.get_euler().y + PI)
		await w._wait(1.0)
		cam.current = true
		var views := [
			[Vector3(float(d["x"]), 1.75, rm.end.y - 0.5), Vector3(0, 1.3, rm.position.y)],
			[Vector3(rm.position.x + 0.5, 2.3, rm.end.y - 0.5), Vector3(rm.end.x, 0.7, rm.position.y + 0.6)],
			[Vector3(rm.end.x - 0.5, 2.3, rm.position.y + 0.5), Vector3(rm.position.x, 0.7, rm.end.y - 0.6)],
			[Vector3(rm.position.x + 0.5, 2.3, rm.position.y + 0.5), Vector3(rm.end.x, 0.7, rm.end.y - 0.6)],
		]
		if str(e["kind"]) == "church":
			views.append([Vector3(1.6, 1.9, rm.position.y + 5.0), Vector3(-0.3, 1.2, rm.position.y - 1.0)])
			views.append([Vector3(0.0, 2.2, rm.position.y + 1.8), Vector3(0.0, 0.8, rm.end.y)])
			views.append([Vector3(-1.0, 1.7, rm.end.y - 3.2), Vector3(rm.end.x, 0.9, rm.end.y - 1.0)])
			views.append([Vector3(1.0, 1.7, rm.end.y - 3.2), Vector3(rm.position.x, 1.0, rm.end.y - 1.6)])
		elif str(e["kind"]) == "town_hall":
			views.append([Vector3(1.2, 1.7, rm.position.y + 3.6), Vector3(-0.2, 0.9, rm.position.y + 0.9)])
			views.append([Vector3(3.0, 1.7, rm.position.y + 4.2), Vector3(rm.end.x, 1.0, rm.position.y + 2.4)])
		else:
			views.append([Vector3(0.6, 1.8, rm.position.y + 3.3), Vector3(-1.4, 0.8, rm.position.y + 1.0)])
			views.append([Vector3(0.0, 1.8, 0.5), Vector3(rm.end.x, 0.8, 0.8)])
		var hours := [10.0] if OS.get_environment("GM_NIGHT") == "" else [22.0]
		for h: float in hours:
			_hour(w, h)
			await w._wait(1.2)
			for i in views.size():
				cam.global_position = xf * (views[i][0] as Vector3)
				cam.look_at(xf * (views[i][1] as Vector3))
				await w._wait(0.5)
				await w._shot("%s_%d%s" % [tag, i, "" if h < 18.0 else "_dem"])
		_hour(w, 10.0)
		cam.queue_free()
		w.character.camera.current = true
		w.hud.visible = true


static func _anh_pho(w: Node) -> void:
	var st: Street = w.street
	var ch: PlayerCharacter = w.character
	Game.gold = 2000
	Game.notoriety = 1.0      # dưới hai sao: tờ truy nã hiện, lính chưa đuổi
	var only := OS.get_environment("GM_ONLY")
	for k: String in ["stall", "coach", "board", "bell", "bench", "well"]:
		if only != "" and not only.split(",").has(k):
			continue
		var list := _of(w, k)
		for j in mini(2 if k != "well" else 1, list.size()):
			var it: Dictionary = list[j * (list.size() / 2)]
			var xf: Transform3D = it["xf"]
			await _go(w, xf * (Vector3(3.6, 0, 4.0) if k != "coach" else Vector3(5.0, 0, -3.0)), xf.origin)
			await w._wait(2.5)
			var cam := _cam(w)
			var views := [[Vector3(1.6, 1.7, 3.6), Vector3(0, 1.0, 0)]]
			if k == "coach":
				views = [[Vector3(4.6, 1.8, 5.0), Vector3(0, 1.0, 1.4)], [Vector3(-4.4, 1.6, 0.6), Vector3(0, 1.0, 1.4)], [Vector3(2.6, 1.7, 5.4), Vector3(0.4, 1.2, 3.4)], [Vector3(3.0, 2.0, -3.4), Vector3(0, 1.1, 0.8)]]
			elif k == "stall":
				views = [[Vector3(1.8, 1.7, 3.8), Vector3(0, 1.1, 0)], [Vector3(-1.9, 1.8, 1.9), Vector3(0.5, 0.95, -0.4)], [Vector3(2.1, 1.7, 0.6), Vector3(0.5, 0.9, -0.8)]]
			for i in views.size():
				cam.global_position = xf * (views[i][0] as Vector3)
				cam.look_at(xf * (views[i][1] as Vector3))
				await w._wait(1.6 if k in ["stall", "coach"] else 0.4)
				await w._shot("pho_%s_%d_%d" % [k, j, i])
			if j == 0:
				match k:
					"well":
						ch.place(_start_at(it, float(it["r"]) + 0.6), 0.0)
						await w._wait(0.3)
						st.drink(it)
						for q: Array in [[0.9, "nhung"], [1.5, "uong"]]:
							await w._wait(float(q[0]))
							_face(cam, ch)
							await w._shot("pho_uong_" + str(q[1]))
					"stall":
						ch.place(xf * Vector3(0, 0.1, 1.4), 0.0)
						await w._wait(0.3)
						st.buy_pie(it)
						for q: Array in [[0.75, "cam"], [0.7, "can"]]:
							await w._wait(float(q[0]))
							_face(cam, ch)
							await w._shot("pho_an_" + str(q[1]))
					"bench":
						st.sit(it, st._seats(it)[1])
						await w._wait(3.0)
						for q: Array in [[Vector3(1.6, 1.3, 2.2), "truoc"], [Vector3(2.4, 0.9, 0.0), "ngang"]]:
							cam.global_position = xf * (q[0] as Vector3)
							cam.look_at(xf * Vector3(0.42, 0.7, 0.1))
							await w._wait(0.2)
							await w._shot("pho_ngoi_" + str(q[1]))
						st._stand()
					"bell":
						ch.place(xf * Vector3(0, 0.1, 0.95), xf.basis.get_euler().y + PI)
						for i in 8:          # camera chơi vướng quầy sau lưng thì trò chơi giấu người: xoay sang chỗ thoáng
							ch.cam_yaw = TAU * i / 8.0
							await w._wait(0.5)
							if ch.arm.spring_length > 1.5:
								break
						st.ring(it)
						for q: Array in [[0.85, "keo"], [0.5, "tha"]]:
							await w._wait(float(q[0]))
							cam.global_position = xf * Vector3(2.3, 1.7, 1.9)
							cam.look_at(xf * Vector3(0, 1.5, 0.7))
							await w._shot("pho_rung_chuong_" + str(q[1]))
					"coach":
						w.hud.visible = true
						st.ride(it, list[(j + 1) % list.size()])
						for i in 3:
							await w._wait(1.9)
							await w._shot("pho_di_xe_%d" % i)
							if i == 1 and st.riding.has("cam"):
								var c2: Camera3D = st.riding["cam"]
								var rt: Node3D = st.riding["L"]["root"]
								cam.global_position = rt.global_transform * Vector3(1.9, 2.3, 3.0)
								cam.look_at(rt.global_transform * Vector3(0, 1.9, 1.3))
								cam.current = true
								await w._shot("pho_di_xe_gan")
								if is_instance_valid(c2):
									c2.current = true
						while not st.riding.is_empty():
							await w._wait(0.2)
						await w._wait(1.5)
						await w._shot("pho_xuong_xe")
			cam.queue_free()
			ch.camera.current = true
			w.hud.visible = true
	Game.notoriety = 0.0


## Camera thử nhìn nửa người trên của người chơi từ phía trước chếch.
static func _face(cam: Camera3D, ch: PlayerCharacter) -> void:
	var b := Basis(Vector3.UP, ch.yaw)
	cam.global_position = ch.global_position + b * Vector3(-0.95, 1.55, 1.05)
	cam.look_at(ch.global_position + b * Vector3(0, 1.32, 0.15))
