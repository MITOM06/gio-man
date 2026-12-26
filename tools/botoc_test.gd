extends RefCounted
## GM_SCENE=botoc (AH16, scripts/north_tribe.gd): trại du mục phương bắc.
## GM_PART (cách nhau dấu phẩy, trống = chạy hết trừ anh): cho | dan | bien | noi | dem | luu | anh (chụp ảnh, cần -w và GM_SHOT).
## In "BOTOC OK" hoặc "BOTOC FAIL [...]".

static var w: Node
static var tr_: NorthTribe
static var ch: PlayerCharacter
static var hud: HUD
static var bad: Array = []
static var trail: Array = []


static func ok(c: bool, tag: String, info := "") -> void:
	print("BOTOC ", tag, " ok=", c, ("  (" + info + ")") if info != "" else "")
	if not c:
		bad.append(tag)


static func _wait(s: float) -> void:
	await w.get_tree().create_timer(s).timeout


## Tua nhanh. Chạy với --fixed-fps 30 và GM_FIXED=1 thì máy tự chạy nhanh hết mức, không cần tua.
static func _fast(k: float) -> void:
	Engine.time_scale = 1.0 if OS.get_environment("GM_FIXED") == "1" else k


static func _frame() -> void:
	await w.get_tree().process_frame


static func run(world: Node) -> void:
	w = world
	tr_ = w.get("north")
	ch = w.get("character")
	hud = w.get("hud")
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	(w.get("daynight") as Node).call("set_hour", 11.0)
	(w.get("weather") as Node).call("set_state", "clear", true)
	Game.north = {}
	Game.frost = {}
	Game.map_spot = {}
	bad = []
	var part := OS.get_environment("GM_PART")
	var list := part.split(",") if part != "" else PackedStringArray(["cho", "dan", "bien", "noi", "dem", "luu"])
	for p: String in list:
		match p:
			"cho":
				await _p_cho()
			"dan":
				await _p_dan()
			"bien":
				await _p_bien()
			"noi":
				await _p_noi()
			"dem":
				await _p_dem()
			"luu":
				await _p_luu()
			"anh":
				await _p_anh()
	Engine.time_scale = 1.0
	print("BOTOC OK" if bad.is_empty() else "BOTOC FAIL " + str(bad))  # no-tr
	w.get_tree().quit()


static func _isl(id: String) -> Island:
	for i: Island in w.get("islands"):
		if str(i.def["id"]) == str(NorthTribe.places[id]["isl"]):
			return i
	return null


static func _xf(id: String) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(NorthTribe.places[id]["yaw"])), NorthTribe.places[id]["pos"])


## Neo tàu ngoài khơi, đưa người chơi lên bờ gần trại, đợi dựng xong.
static func _go(id: String, local := Vector3(0, 0, 26.0)) -> bool:
	var x := _xf(id)
	var ship: Ship = w.get("player_ship")
	ship.global_position = Vector3(x.origin.x, 0, x.origin.z) + x.basis.z * (float(NorthTribe.places[id]["shore"]) + 95.0) + x.basis.x * 95.0
	ship.anchored = true
	w.call("_enter_sail")
	await _wait(0.2)
	w.call("_do_land", {"type": "beach", "island": _isl(id), "point": x.origin})
	_put(id, local, Vector3(0, 0, -1))
	var t := 0.0
	while not tr_.live.has(id) and t < 25.0:
		await _wait(0.1)
		t += 0.1
	await _wait(0.8)
	return tr_.live.has(id)


static func _put(id: String, local: Vector3, face: Vector3) -> void:
	var g := _xf(id) * local
	var d := _xf(id).basis * face
	g.y = float(w.call("terrain_height", g)) + 0.25 + maxf(0.0, local.y)
	ch.place(g, atan2(-d.x, -d.z))


static func _local(id: String) -> Vector3:
	return _xf(id).affine_inverse() * ch.global_position


## Đi bằng phím tới một điểm cục bộ. Trả khoảng cách còn lại.
static func _walk(id: String, to: Vector3, limit := 7.0) -> float:
	var t := 0.0
	Input.action_press("move_fwd")
	var d := Vector3.ZERO
	trail.clear()
	while t < limit:
		trail.append(_local(id))
		d = to - _local(id)
		d.y = 0.0
		if d.length() < 0.30:
			break
		var g := _xf(id).basis * d
		ch.cam_yaw = atan2(-g.x, -g.z)
		await w.get_tree().physics_frame
		t += 1.0 / 60.0
	Input.action_release("move_fwd")
	await _wait(0.12)
	return d.length()


# ---------- 1. Chỗ đặt, dựng, lều vào ra được ----------

static func _p_cho() -> void:
	ok(NorthTribe.places.size() == NorthTribe.IDS.size(), "du_hai_trai", str(NorthTribe.places))
	# Rương trại cướp trên ba đảo tuyết phải ở nguyên chỗ (save cũ nhớ theo thứ tự rương).
	var want := {"bang_nguyen": [Vector3(-161.4352, 17.42689, -309.4926), Vector3(50.86601, 4.724805, -103.6801)],
		"tuyet_son": [Vector3(153.3963, 5.692827, -21.33553), Vector3(-82.43277, 5.542067, 177.1491)],
		"thong_trang": [Vector3(-5.738544, 12.58516, 67.11244), Vector3(-71.52252, 6.225515, 72.10464)]}
	for i: Island in w.get("islands"):
		var iid := str(i.def["id"])
		if want.has(iid):
			var worst := 0.0
			for k in 2:
				if k < i.chests.size():
					var n: Node3D = i.chests[k]["node"]
					worst = maxf(worst, (n.global_position - i.position).distance_to(want[iid][k]))
			ok(worst < 0.6 and i.chests.size() >= 2, "ruong_cu_" + iid, "lệch %.2f m" % worst)  # no-tr
	for id: String in NorthTribe.IDS:
		var isl := _isl(id)
		var c := Vector2((NorthTribe.places[id]["pos"] as Vector3).x - isl.position.x, (NorthTribe.places[id]["pos"] as Vector3).z - isl.position.z)
		var r := float(NorthTribe.CAMPS[id]["r"])
		var near := 1e9
		for q: Array in isl.built_spots:
			var o: Vector2 = q[0]
			if o.distance_to(c) > 0.5:
				near = minf(near, o.distance_to(c) - r - float(q[1]))
		for fid: String in Frost.places:
			if str(Frost.places[fid]["isl"]) == str(isl.def["id"]):
				var fp: Vector3 = Frost.places[fid]["pos"]
				near = minf(near, Vector2(fp.x - isl.position.x, fp.z - isl.position.z).distance_to(c) - r - float(Frost.PLACES[fid]["r"]))
		ok(near > 8.0, "khong_trung_cho_" + id, "gần nhất cách %.0f m; tâm %s; nền %.1f; mép nước %.0f m" % [near, str(c.snapped(Vector2.ONE)), (NorthTribe.places[id]["pos"] as Vector3).y, NorthTribe.places[id]["shore"]])  # no-tr
		if not await _go(id):
			ok(false, "dung_trai_" + id)
			continue
		var L: Dictionary = tr_.live[id]
		var nodes := _count(L["root"]) + _count(L["crowd"])
		for b: Node in L["boats"]:
			nodes += _count(b)
		print("BOTOC so_lieu ", id, " node=", nodes, " (cảnh ", _count(L["root"]), ", người ", _count(L["crowd"]), ") người=", (L["crowd"] as NorthCrowd).people.size(), " dựng=", tr_.stats[id])  # no-tr
		ok(NorthTribe.seen(id), "phat_hien_" + id)
		# Từng lều: đi bằng phím từ sân qua cửa vào trong, thử húc vách, rồi ra lại.
		var tents: Array = NorthTribe.CAMPS[id]["tents"]
		var good := 0
		var walls := 0
		for k in tents.size():
			var tx: Transform3D = (L["tents"][k] as Node3D).transform
			var kr := float(NorthKit.TENTS[str(tents[k][0])]["r"])
			var out := tx * Vector3(0, 0, kr + 1.7)
			_put(id, out, tx.basis * Vector3(0, 0, -1))
			await _wait(0.15)
			var a := await _walk(id, tx * Vector3(0, 0, kr - 1.1), 3.5)
			var inside := (tx.affine_inverse() * _local(id))
			if a < 0.5 and Vector2(inside.x, inside.z).length() < kr - 0.6:
				# Húc vách bên: không được lọt ra ngoài.
				await _walk(id, tx * Vector3(kr * 0.55, 0, kr * 0.45), 1.6)
				await _walk(id, tx * Vector3(kr + 1.5, 0, kr * 0.8), 1.6)
				var q := tx.affine_inverse() * _local(id)
				if Vector2(q.x, q.z).length() < kr + 0.05:
					walls += 1
				else:
					var path: Array = []
					for n in range(0, trail.size(), 6):
						path.append((tx.affine_inverse() * (trail[n] as Vector3)).snapped(Vector3.ONE * 0.01))
					print("BOTOC lọt vách ", id, " lều ", k, " ở ", q, " đường ", path)  # no-tr
				_put(id, tx * Vector3(0, 0, kr - 1.1), tx.basis * Vector3(0, 0, 1))
				await _wait(0.15)
				if await _walk(id, out, 3.5) < 0.5:
					good += 1
				else:
					print("BOTOC không ra được ", id, " lều ", k, " ở ", tx.affine_inverse() * _local(id))  # no-tr
			else:
				print("BOTOC không vào được ", id, " lều ", k, " còn ", a, " ở ", inside)  # no-tr
		ok(good == tents.size(), "leu_vao_ra_" + id, "%d/%d" % [good, tents.size()])
		ok(walls == tents.size(), "vach_chan_" + id, "%d/%d" % [walls, tents.size()])


static func _count(n: Node) -> int:
	var c := 1
	for k: Node in n.get_children():
		c += _count(k)
	return c


# ---------- 2. Sinh hoạt vài phút: không ai xuyên lều, đồ, nhau ----------

static func _p_dan() -> void:
	for id: String in NorthTribe.IDS:
		if not await _go(id, Vector3(0, 0, 7.0)):
			ok(false, "dung_trai_" + id)
			continue
		_put(id, Vector3(5.6, 0, 5.2), Vector3(0, 0, -1))
		var cr: NorthCrowd = tr_.live[id]["crowd"]
		(w.get("daynight") as Node).call("set_hour", 9.0)
		await _wait(0.3)
		_fast(3.0)
		var t := 0.0
		var in_solid := {}
		var in_wall := {}
		var pair := 1e9
		var pair_who := ""
		var pair_bad := 0
		var air := 0.0
		var doing := {}
		var moved := {}
		var last := {}
		var samples := 0
		while t < 210.0:
			await _frame()
			var dt := w.get_process_delta_time()
			t += dt
			samples += 1
			for i in cr.people.size():
				var c := cr.people[i] as NorthCrowd.Folk
				if c.state == "thuyen" or not c.visible:
					continue
				var p := cr._lp(c.global_position)
				var kind := str(c.st.get("kind", ""))
				if c.state == "lam":
					doing[kind] = int(doing.get(kind, 0)) + 1
				moved[c.idx] = float(moved.get(c.idx, 0.0)) + (p.distance_to(last[c.idx]) if last.has(c.idx) else 0.0)
				last[c.idx] = p
				air = maxf(air, absf(c.global_position.y - c.ground_off - cr.ground_y(c.global_position.x, c.global_position.z)) if c.state == "di" else 0.0)
				var inside: bool = c.state != "di" or (not c.way.is_empty() and bool(c.way[0][1])) or (c.boat != null and c.global_position.distance_to(c.boat.global_position) < 5.5)
				if not inside:
					for s: Array in cr.circles:
						var gap := p.distance_to(s[0]) - float(s[1])
						if gap < -0.05:
							in_solid["%d %s" % [c.idx, str((s[0] as Vector2).snapped(Vector2.ONE * 0.1))]] = snappedf(gap, 0.01)
				# Vách lều: thân người không cắt vòng vách (trừ trong khoảng cửa).
				for k in (tr_.live[id]["tents"] as Array).size():
					var tx: Transform3D = (tr_.live[id]["tents"][k] as Node3D).transform
					var kr := float(NorthKit.TENTS[str(NorthTribe.CAMPS[id]["tents"][k][0])]["r"])
					var q := tx.affine_inverse() * Vector3(p.x, 0, p.y)
					var d := Vector2(q.x, q.z).length()
					if absf(d - kr) < 0.22 and absf(atan2(q.x, q.z)) > NorthKit.door_half(str(NorthTribe.CAMPS[id]["tents"][k][0])) and kind != "ngu":
						in_wall["%d lều %d" % [c.idx, k]] = snappedf(d - kr, 0.01)  # no-tr
				for j in range(i + 1, cr.people.size()):
					var o := cr.people[j] as NorthCrowd.Folk
					if o.state == "thuyen" or not o.visible:
						continue
					var d2 := Vector2(c.global_position.x - o.global_position.x, c.global_position.z - o.global_position.z).length()
					if d2 < pair:
						pair = d2
						pair_who = "%d %s/%s - %d %s/%s" % [c.idx, c.state, kind, o.idx, o.state, str(o.st.get("kind", ""))]
					if d2 < 0.33:
						pair_bad += 1
		Engine.time_scale = 1.0
		var busy := 0
		for k2: int in moved:
			if float(moved[k2]) > 3.0:
				busy += 1
		ok(in_solid.is_empty(), "khong_xuyen_do_" + id, str(in_solid))
		ok(in_wall.is_empty(), "khong_xuyen_vach_" + id, str(in_wall))
		ok(pair_bad < samples * 0.01, "khong_xuyen_nhau_" + id, "gần nhất %.2f m (%s), %d/%d khung" % [pair, pair_who, pair_bad, samples])  # no-tr
		ok(air < 0.08, "chan_cham_dat_" + id, "%.3f" % air)
		ok(busy >= 4, "co_di_lai_" + id, "%d người đã đi, việc: %s" % [busy, str(doing.keys())])  # no-tr


# ---------- 3. Thuyền đi săn ----------

static func _p_bien() -> void:
	var id := "sao_bac"
	if not await _go(id, Vector3(0, 0, 40.0)):
		ok(false, "dung_trai_bien")
		return
	var ship: Ship = w.get("player_ship")
	var L: Dictionary = tr_.live[id]
	var cr: NorthCrowd = L["crowd"]
	# Tàu mình neo chắn ngay đường đi của chiếc thuyền lớn.
	var big: SkinBoat = null
	for b: SkinBoat in L["boats"]:
		b._wait = 0.5
		if b.kind == "thuyen":
			big = b
	var a: Vector3 = big.lane[1]
	var c: Vector3 = big.lane[2]
	ship.global_position = a.lerp(c, 0.5)
	ship.global_rotation.y = atan2((c - a).x, (c - a).z) + PI * 0.5
	ship.anchored = true
	_fast(4.0)
	var t := 0.0
	var ground := {}
	var hit := {}
	var boats_near := 1e9
	var hand := 0.0
	var crew_bad := 0
	var racks := 0
	var far := {}
	while t < 620.0:
		await _frame()
		t += w.get_process_delta_time()
		for b: SkinBoat in L["boats"]:
			var hl := float(SkinBoat.SPEC[b.kind]["hl"])
			var hb := float(SkinBoat.SPEC[b.kind]["hb"])
			var home := Vector2(b.global_position.x - b.home.x, b.global_position.z - b.home.z).length()
			far[b.name] = maxf(float(far.get(b.name, 0.0)), home)
			for q: Vector2 in [Vector2(0, hl), Vector2(0, -hl), Vector2(hb, 0), Vector2(-hb, 0), Vector2(hb * 0.6, hl * 0.6), Vector2(-hb * 0.6, hl * 0.6), Vector2(0, 0)]:
				var g := b.global_transform * Vector3(q.x, 0, q.y)
				if home > hl * 2.0 + 14.0 and tr_.sea_floor(g) > g.y - 0.12:
					ground["%s %s" % [b.name, b.state]] = snappedf(tr_.sea_floor(g) - g.y, 0.01)
				var l := ship.to_local(g)
				if absf(l.x) < ship.half_beam and absf(l.z) < ship.half_len:
					hit["%s %s" % [b.name, b.state]] = str(l.snapped(Vector3.ONE * 0.1))
			for o: SkinBoat in L["boats"]:
				if o != b:
					boats_near = minf(boats_near, o.global_position.distance_to(b.global_position))
			for i in b.crew.size():
				if b.crew[i] != null and (b.crew[i] as Node3D).global_position.distance_to((b.global_transform * b.seat_xf(i)).origin) > 0.35:
					crew_bad += 1
		for c_v: Variant in cr.people:
			if (c_v as NorthCrowd.Folk).haul > 0:
				racks += 1
	Engine.time_scale = 1.0
	var trips := 0
	var caught := 0
	for b: SkinBoat in L["boats"]:
		trips += b.trips
		caught += b.caught
		print("BOTOC thuyen ", b.name, " ", b.kind, " chuyến=", b.trips, " cá=", b.caught, " xa nhất=", snappedf(float(far[b.name]), 1.0), " m, đang ", b.state)  # no-tr
	ok(ground.is_empty(), "thuyen_khong_can", str(ground))
	ok(hit.is_empty(), "thuyen_khong_xuyen_tau", str(hit))
	ok(boats_near > 2.2, "thuyen_khong_xuyen_nhau", "%.1f m" % boats_near)
	ok(trips >= 2 and caught >= 3, "di_san_ve", "%d chuyến, %d cá" % [trips, caught])  # no-tr
	ok(racks > 0, "mang_ca_ve_gian")
	ok(crew_bad < 30, "ngoi_dung_cho", str(crew_bad))
	# Tay nắm đúng mái chèo: đo khoảng cách từ lòng bàn tay tới trục mái chèo khi đang chèo.
	(w.get("daynight") as Node).call("set_hour", 10.0)
	await _wait(0.6)
	hand = await _grip_check(L)
	ok(hand < 0.09 and _grips > 400, "tay_nam_mai_cheo", "xa nhất %.3f m, %d lần đo" % [hand, _grips])  # no-tr
	# Súng nổ gần thuyền: bỏ săn chèo về.
	var shot := false
	for b: SkinBoat in L["boats"]:
		if b.state in ["ra", "san"]:
			(w.get("civ") as Civilians).call("_alarm", b.global_position, 45.0, true)
			ok(b.hurry > 0.0 and b.state == "ve", "sung_no_thuyen_ve")
			shot = true
			break
	ok(shot, "co_thuyen_de_thu_sung")


## Đưa người chơi ra sát một thuyền đang chèo, đo sai số tay - mái chèo.
static var _grips := 0
static var _worst := 0.0

static func _grip_check(L: Dictionary) -> float:
	_worst = 0.0
	_grips = 0
	for b: SkinBoat in L["boats"]:
		if b.empty():
			continue
		b.state = "ra"
		b._hunt_t = -1.0
		b._k = 1
		b._stroke = 1.0
		ch.place(b.global_position + Vector3(6, 0.5, 0), 0.0)
		await _wait(0.4)
		# Dáng do modifier đè lên chỉ đọc được ngay lúc nó vừa tính xong (khung xong thì Skeleton3D trả dáng gốc).
		var subs: Array = []
		for i in (1 if b.kind == "xuong" else 5):
			var f := b.crew[i] as NorthCrowd.Folk
			if f != null:
				var cb := _measure.bind(b, i, f)
				f.pose.modification_processed.connect(cb)
				subs.append([f.pose, cb])
		await _wait(2.4)
		for e: Array in subs:
			(e[0] as PaddlePose).modification_processed.disconnect(e[1])
	return _worst


static func _measure(b: SkinBoat, i: int, f: NorthCrowd.Folk) -> void:
	var pad := b._paddles[i] as Node3D
	var sk := f.human.skeleton
	for side: String in ["L", "R"]:
		var hb := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("DEF-hand." + side))
		var palm := hb.origin + hb.basis.y.normalized() * 0.075 + hb.basis.x.normalized() * 0.035 * (1.0 if side == "L" else -1.0)
		var p := pad.global_transform.affine_inverse() * palm
		var off := Vector2(p.y, p.z).length() if b.kind == "xuong" else Vector2(p.x, p.z).length()
		_grips += 1
		if off > _worst + 0.004:
			_worst = off
			print("BOTOC tay ", b.kind, " ghế ", i, " ", side, " lệch ", snappedf(off, 0.001), " pha ", snappedf(fposmod(b._phase, 1.0), 0.01))  # no-tr


# ---------- 4. Nói chuyện, đổi hàng, ngồi sưởi, đánh dân ----------

static func _folk(id: String, job: String) -> NorthCrowd.Folk:
	for c_v: Variant in (tr_.live[id]["crowd"] as NorthCrowd).people:
		if (c_v as NorthCrowd.Folk).job == job:
			return c_v
	return null


static func _near(c: Node3D, d := 1.5) -> void:
	var dir := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
	var at := c.global_position + dir * d
	at.y = float(w.call("terrain_height", at)) + 0.2
	ch.place(at, atan2(dir.x, dir.z))
	await _wait(0.4)


static func _p_noi() -> void:
	var id := "sao_bac"
	if not await _go(id, Vector3(4.2, 0, 8.4)):
		ok(false, "dung_trai_noi")
		return
	Game.notoriety = 0.0
	(w.get("daynight") as Node).call("set_hour", 9.5)
	await _wait(0.6)
	# Trưởng tộc: kể chuyện và chỉ một nơi bí ẩn.
	var lines: Array = tr_.tale(id, true)
	var hinted := {}
	for k in 8:
		var a: Array = tr_.tale(id, true)
		hinted[str(a[a.size() - 1])] = true
		if "%" in str(a[a.size() - 1]):
			ok(false, "loi_ke_sot_dau_thay", str(a))
	ok(lines.size() >= 3 and hinted.size() >= 4, "truong_toc_goi_y", "%d gợi ý; %s" % [hinted.size(), str(hinted.keys()[0])])  # no-tr
	for job: String in ["chief", "trader"]:
		var c := _folk(id, job)
		# Phần trước vừa nổ súng: người còn đang hoảng thì chưa nói chuyện, đợi họ bình tĩnh lại.
		for k in 60:
			if c.can_talk():
				break
			await _wait(1.0)
		if not c.can_talk():
			print("BOTOC ", job, " chưa nói được: ", c.state, " flee=", c.flee_t, " hit=", c.hit_t, " ko=", c.ko_t, " hiện=", c.visible, " ", c.st.get("kind", ""))  # no-tr
		await _near(c, 1.7)
		var fo: Dictionary = w.get("_foot_opt")
		var good: bool = str(fo.get("type", "")) == "north" and str(fo.get("act", "")) == "talk" and fo.get("who") == c
		if good:
			w.call("_interact")
			await _wait(0.2)
			good = str(hud.get("modal")) == "dialogue"
			for k in 40:
				if str(hud.get("modal")) == "dialogue":
					hud.call("advance_dialogue")
					await _wait(0.05)
		if not good:
			print("BOTOC gần nhất: ", fo, " cách ", c.global_position.distance_to(ch.global_position), " bảng ", hud.get("modal"), " nói được ", c.can_talk())  # no-tr
		ok(good, "noi_chuyen_" + job, str(fo.get("text", "-")))
		if job == "trader":
			ok(str(hud.get("modal")) == "contracts", "mo_bang_doi_hang", str(hud.get("modal")))
			hud.call("close_modal")
	# Đổi hàng.
	var res0: Dictionary = Game.res.duplicate()
	var gold0 := Game.gold
	Game.res = {"dau": 6, "da": 3, "da_thu": 5}
	Game.gear.erase("ao_thu")
	Game.kit["bang"] = 0
	ok(tr_.trade(NorthTribe.TRADES[0]) and int(Game.res["dau"]) == 5 and int(Game.res["thit"]) == 5, "doi_dau_lay_thit", str(Game.res))
	ok(tr_.trade(NorthTribe.TRADES[2]) and int(Game.res["da"]) == 1 and int(Game.res["da_thu"]) == 8, "doi_da_ca_lay_da_thu", str(Game.res))
	ok(not tr_.trade(NorthTribe.TRADES[2]), "thieu_hang_khong_doi_duoc")
	ok(tr_.trade(NorthTribe.TRADES[3]) and int(Game.kit["bang"]) == 2, "doi_bang")
	var hpm := ch.max_hp
	ok(tr_.trade(NorthTribe.TRADES[4]) and Economy.level("gear", "ao_thu") == 1 and int(Game.res["da_thu"]) == 0 and int(Game.res["dau"]) == 0, "doi_ao_am", str(Game.res))
	ok(ch.max_hp > hpm + 1.0, "ao_am_them_mau", "%.0f -> %.0f" % [hpm, ch.max_hp])
	ok(Game.gold == gold0, "khong_dung_vang")
	# Không vòng nào đổi rồi bán ra lời: giá trị nhận luôn nhỏ hơn giá trị đưa.
	var cheap := true
	for t: Array in NorthTribe.TRADES:
		if Economy.RES.has(t[2]):
			cheap = cheap and int(Economy.RES[t[2]]["base"]) * int(t[3]) < int(Economy.RES[t[0]]["base"]) * int(t[1])
	ok(cheap, "gia_khong_pha_kinh_te")
	Game.res = {"dau": 1}
	Game.res["go"] = Economy.capacity() - 1
	ok(not tr_.trade(NorthTribe.TRADES[0]) and int(Game.res["dau"]) == 1, "ham_day_khong_mat_hang", str(Game.res))
	Game.res = res0
	# Ngồi sưởi lửa hồi máu, bấm đi thì đứng dậy.
	var st := {}
	for s: Dictionary in tr_.live[id]["stations"]:
		if str(s["kind"]) == "lua" and s["user"] == null:
			st = s
	if st.is_empty():
		for s: Dictionary in tr_.live[id]["stations"]:
			if str(s["kind"]) == "lua" and (s["user"] as NorthCrowd.Folk).job != "chief":
				var f := s["user"] as NorthCrowd.Folk
				f.stay = 0.0
				st = s
				await _wait(1.6)
				break
	var app: Vector3 = st["way"][0]
	_put(id, app, (st["pos"] as Vector3) - app)
	await _wait(0.3)
	ch.hp = ch.max_hp * 0.4
	var fo2: Dictionary = w.get("_foot_opt")
	if str(fo2.get("act", "")) != "sit":
		print("BOTOC lời nhắc cạnh ghế: ", fo2.get("text", "-"))  # no-tr
		tr_._sit_down(id, st)
	else:
		w.call("_interact")
	await _wait(4.0)
	var seat := _xf(id) * ((st["pos"] as Vector3) - Vector3(sin(float(st["yaw"])), 0, cos(float(st["yaw"]))) * NorthTribe.SEAT_F)
	var hip := ch.human.skeleton.global_transform * ch.human.skeleton.get_bone_global_pose(ch.human.skeleton.find_bone("DEF-hips"))
	ok(ch.hp > ch.max_hp * 0.48, "suoi_lua_hoi_mau", "%.0f/%.0f" % [ch.hp, ch.max_hp])
	ok(Vector2(hip.origin.x - seat.x, hip.origin.z - seat.z).length() < 0.12, "ngoi_dung_suc_go", "hông cách ghế %.2f m, cao %.2f, lệch %s" % [Vector2(hip.origin.x - seat.x, hip.origin.z - seat.z).length(), hip.origin.y - seat.y, str((ch.human.global_transform.affine_inverse() * hip.origin).snapped(Vector3.ONE * 0.01))])  # no-tr
	Input.action_press("move_fwd")
	await _wait(0.5)
	Input.action_release("move_fwd")
	ok(tr_._sit.is_empty() and st["user"] == null and ch.human.position.length() < 0.01, "di_thi_dung_day")
	# Đánh dân: lên truy nã; trưởng tộc chỉ gục; cả trại hoảng rồi quay về việc.
	var civ: Civilians = w.get("civ")
	var cr: NorthCrowd = tr_.live[id]["crowd"]
	var v: NorthCrowd.Folk = null
	for c_v: Variant in cr.people:
		var f := c_v as NorthCrowd.Folk
		if f.job == "work" and f.state == "lam" and (v == null or f.global_position.distance_to(ch.global_position) < v.global_position.distance_to(ch.global_position)):
			v = f
	var n0 := cr.people.size()
	Game.notoriety = 0.0
	await _near(v, 1.2)
	var r1 := str(civ.call("_hit", v, 30.0, ch.global_position, "sword"))
	ok(r1 == "hurt" and Game.notoriety > 0.2, "danh_dan_len_truy_na", "%s %.2f" % [r1, Game.notoriety])
	civ.call("_alarm", ch.global_position, 28.0, false)
	await _wait(0.6)
	var run := 0
	for c_v: Variant in cr.people:
		if (c_v as NorthCrowd.Folk).flee_t > 0.0:
			run += 1
	ok(run >= 4, "ca_trai_hoang", "%d người chạy" % run)  # no-tr
	var r2 := str(civ.call("_hit", v, 60.0, ch.global_position, "pistol"))
	ok(r2 == "dead" and Game.notoriety > 1.0 and cr.people.size() == n0 - 1 and v.has_meta("lay"), "giet_dan_len_sao", "%s %.2f" % [r2, Game.notoriety])
	var chief := _folk(id, "chief")
	var r3 := str(civ.call("_hit", chief, 99.0, ch.global_position, "pistol"))
	ok(r3 == "down" and is_instance_valid(chief) and not chief.dead, "truong_toc_chi_guc", r3)
	var kid := _folk(id, "kid")
	ok(str(civ.call("_hit", kid, 99.0, ch.global_position, "sword")) == "" and not kid.dead, "tre_con_khong_bi_thuong")
	# Hết hoảng thì ai về việc nấy.
	_put(id, Vector3(0, 0, 40.0), Vector3(0, 0, -1))
	_fast(4.0)
	await _wait(70.0)
	Engine.time_scale = 1.0
	var back := 0
	var lost := 0
	for c_v: Variant in cr.people:
		var f := c_v as NorthCrowd.Folk
		if f.state in ["lam", "di", "thuyen", "vao", "ra"]:
			back += 1
		if cr._lp(f.global_position).length() > 120.0 and f.state != "thuyen":
			lost += 1
	ok(back >= cr.people.size() - 1 and lost == 0, "het_hoang_ve_viec", "%d/%d" % [back, cr.people.size()])
	ok(chief.ko_t <= 0.0 and chief.can_talk() or chief.state != "nghi", "truong_toc_tinh_lai", "%s %.1f" % [chief.state, chief.ko_t])
	Game.notoriety = 0.0


# ---------- 5. Đêm về lều, sáng dậy ----------

static func _p_dem() -> void:
	for id: String in NorthTribe.IDS:
		(w.get("daynight") as Node).call("set_hour", 19.4)
		if not await _go(id, Vector3(5.6, 0, 5.2)):
			ok(false, "dung_trai_dem_" + id)
			continue
		var cr: NorthCrowd = tr_.live[id]["crowd"]
		# Chiều tối trôi dần: mọi người tự đi bộ về lều (không nhảy giờ).
		_fast(4.0)
		var h := 19.4
		while h < 23.6:
			h += 0.3
			(w.get("daynight") as Node).call("set_hour", h)
			await _wait(16.0)
		await _wait(60.0)
		Engine.time_scale = 1.0
		var r := _in_bed(id, cr)
		ok(int(r[0]) >= int(r[2]) - 2 and int(r[1]) == 0, "dem_ve_leu_" + id, "%d người nằm trong lều, %d ở ngoài không ngồi lửa, tổng %d; %s" % [r[0], r[1], r[2], r[3]])  # no-tr
		# Đầu người nằm không thò qua vách lều.
		var worst := 1e9
		for c_v: Variant in cr.people:
			var f := c_v as NorthCrowd.Folk
			if f.state == "lam" and str(f.st["kind"]) == "ngu":
				var k := int(f.st["tent"])
				var tx: Transform3D = (tr_.live[id]["tents"][k] as Node3D).global_transform
				var kind := str(NorthTribe.CAMPS[id]["tents"][k][0])
				f.human.anim.active = true
				for bn: String in ["DEF-head", "DEF-hips", "DEF-foot.L", "DEF-foot.R", "DEF-hand.L", "DEF-hand.R"]:
					var g := f.human.skeleton.global_transform * f.human.skeleton.get_bone_global_pose(f.human.skeleton.find_bone(bn)).origin
					var q := tx.affine_inverse() * g
					worst = minf(worst, NorthKit.wall_r(kind, maxf(0.0, q.y)) - Vector2(q.x, q.z).length())
		ok(worst > 0.08, "nam_trong_vach_" + id, "gần vách nhất %.2f m" % worst)  # no-tr
		_flat(id, cr, "tu_ve")
		# Nhảy giờ (ngủ ở quán, đọc save lúc khuya): cũng phải nằm phẳng, không kẹt ở tư thế chống tay.
		(w.get("daynight") as Node).call("set_hour", 21.4)
		await _wait(1.0)
		(w.get("daynight") as Node).call("set_hour", 23.8)
		await _wait(1.5)
		_flat(id, cr, "nhay_gio")
		# Sáng: dậy đi làm.
		_fast(4.0)
		(w.get("daynight") as Node).call("set_hour", 5.0)
		await _wait(1.0)
		h = 5.0
		while h < 7.6:
			h += 0.3
			(w.get("daynight") as Node).call("set_hour", h)
			await _wait(16.0)
		await _wait(40.0)
		Engine.time_scale = 1.0
		var r2 := _in_bed(id, cr)
		ok(int(r2[0]) == 0, "sang_day_lam_" + id, "%d còn nằm; %s" % [r2[0], r2[3]])  # no-tr


## Người đang ngủ thì đầu phải sát nệm (đo xương đầu so với gốc người).
static func _flat(id: String, cr: NorthCrowd, tag: String) -> void:
	var top := 0.0
	var n := 0
	var info := ""
	for c_v: Variant in cr.people:
		var f := c_v as NorthCrowd.Folk
		if f.state != "lam" or str(f.st["kind"]) != "ngu":
			continue
		n += 1
		var sk := f.human.skeleton
		var y := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("DEF-head")).origin).y - f.global_position.y
		if y > top:
			top = y
			info = "%s t=%.2f/%.2f play=%s act=%s pose=%s" % [f.human.anim.assigned_animation, f.human.anim.current_animation_position if f.human.anim.current_animation != "" else -1.0, f.human.length(Human.A_LIE), f.human.anim.is_playing(), f.human.anim.active, f.pose.weight if f.pose != null else -1.0]  # no-tr
	ok(n > 0 and top < 0.35, "nam_phang_%s_%s" % [tag, id], "%d người, đầu cao nhất %.2f m; %s" % [n, top, info])  # no-tr


static func _in_bed(id: String, cr: NorthCrowd) -> Array:
	var bed := 0
	var out := 0
	var doing := {}
	for c_v: Variant in cr.people:
		var f := c_v as NorthCrowd.Folk
		var kind := f.state + "/" + str(f.st.get("kind", ""))
		doing[kind] = int(doing.get(kind, 0)) + 1
		if f.state == "lam" and str(f.st["kind"]) == "ngu":
			var p := cr._lp(f.global_position)
			var tx: Transform3D = (tr_.live[id]["tents"][int(f.st["tent"])] as Node3D).transform
			if Vector2(tx.origin.x, tx.origin.z).distance_to(p) < 3.6:
				bed += 1
		elif not (f.state == "lam" and str(f.st["kind"]) == "lua"):
			out += 1
	return [bed, out, cr.people.size(), str(doing)]


# ---------- 6. Lưu, đọc lại, gỡ rồi dựng lại ----------

static func _p_luu() -> void:
	var id := "khoi_lam"
	if not await _go(id):
		ok(false, "dung_trai_luu")
		return
	ok(NorthTribe.seen(id), "da_ghi_phat_hien", str(Game.north))
	var js: Variant = JSON.parse_string(JSON.stringify(Game.save_data()))
	ok(js is Dictionary and (js as Dictionary).has("north"), "co_trong_save")
	ok(NorthTribe.clean_save((js as Dictionary)["north"]) == Game.north, "doc_lai_dung", str((js as Dictionary)["north"]))
	ok(NorthTribe.clean_save(null) == {"seen": []} and NorthTribe.clean_save({"seen": ["xxx", 5, "sao_bac", "sao_bac"]}) == {"seen": ["sao_bac"]}, "save_cu_va_save_hong")
	var isl := _isl(id)
	var ob := isl.obstacles.size()
	(w.get("player_ship") as Ship).global_position = Vector3(0, 0, 0)
	w.call("_enter_sail")
	await _wait(1.5)
	ok(not tr_.live.has(id) and tr_.boats.is_empty(), "di_xa_thi_go")
	var left := 0
	for c_v: Variant in w.get("crowds"):
		if not is_instance_valid(c_v) or c_v is NorthCrowd:
			left += 1
	ok(left == 0, "khong_con_dan_trong_danh_sach")
	ok(await _go(id), "quay_lai_dung_lai")
	ok(isl.obstacles.size() == ob, "khong_ghi_vat_can_hai_lan", "%d -> %d" % [ob, isl.obstacles.size()])
	var bush := 0
	for n: Node in isl.get_children():
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null and (n as MultiMeshInstance3D).multimesh.mesh == NorthKit.dry_bush():
			bush += (n as MultiMeshInstance3D).multimesh.instance_count
	ok(bush > 0, "bui_kho_thay_bui_xanh", "%d bụi" % bush)  # no-tr


# ---------- Ảnh ----------

static func _cam(id: String, from: Vector3, to: Vector3, name: String, fov := 60.0, ground := false) -> void:
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.far = 4000.0
	cam.fov = fov
	var f := _xf(id) * from
	var t := _xf(id) * to
	if ground:
		f.y = float(w.call("terrain_height", f)) + from.y
		t.y = float(w.call("terrain_height", t)) + to.y
	cam.global_position = f
	cam.look_at(t)
	cam.current = true
	await _wait(0.5)
	await w.call("_shot", name)
	cam.queue_free()
	await _frame()


static func _near_cam(b: Node3D, from: Vector3, to: Vector3, name: String, fov := 50.0) -> void:
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = fov
	cam.global_position = b.global_transform * from
	cam.look_at(b.global_transform * to)
	cam.current = true
	await _wait(0.25)
	cam.global_position = b.global_transform * from
	cam.look_at(b.global_transform * to)
	await w.call("_shot", name)
	cam.queue_free()
	await _frame()


static func _p_anh() -> void:
	(hud as CanvasLayer).visible = false
	var want := OS.get_environment("GM_VIEWS").split(",", false)
	var yes := func(n: String) -> bool: return want.is_empty() or want.has(n)
	var dn: Node = w.get("daynight")
	var id := "sao_bac"
	dn.call("set_hour", 10.0)
	await _go(id, Vector3(5.6, 0, 6.0))
	var cr: NorthCrowd = tr_.live[id]["crowd"]
	print("BOTOC dựng ", tr_.stats, " lệnh vẽ=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))  # no-tr
	if yes.call("toan"):
		await _cam(id, Vector3(26, 11, 34), Vector3(0, 0, -3), "toan", 60)
		_draws("nhìn toàn trại")  # no-tr
		await _cam(id, Vector3(-3, 1.75, 27), Vector3(0, 1.9, 0), "toan_nguoi", 65, true)
		await _cam(id, Vector3(8, 1.7, 6.5), Vector3(-9, 1.4, -7), "san", 65, true)
		await _cam(id, Vector3(0, 60, 40), Vector3(0, 0, -4), "tren", 60)
		await _cam(id, Vector3(30, 7, float(NorthTribe.places[id]["shore"]) + 45.0), Vector3(-2, 4, 0), "tu_bien", 55)
	if yes.call("ben"):
		await _cam(id, Vector3(17, 2.6, float(NorthTribe.places[id]["shore"]) - 4.0), Vector3(0, 0.4, float(NorthTribe.places[id]["shore"]) - 6.0), "ben", 60, true)
	if yes.call("trong"):
		var tx: Transform3D = (tr_.live[id]["tents"][0] as Node3D).transform
		await _cam(id, tx * Vector3(0.2, 1.65, 3.3), tx * Vector3(0, 0.9, -1.6), "trong", 75)
		var tv: Transform3D = (tr_.live[id]["tents"][2] as Node3D).transform
		await _cam(id, tv * Vector3(-1.1, 1.6, -1.2), tv * Vector3(0.6, 0.9, 2.0), "trong_vom", 78)
	if yes.call("nguoi"):
		var k := 0
		var seen_kind := {}
		for tries in 3:
			for c_v: Variant in cr.people:
				var c := c_v as NorthCrowd.Folk
				var kd := str(c.st.get("kind", ""))
				if c.state != "lam" or seen_kind.has(kd + c.job) or not c.visible or k > 11:
					continue
				seen_kind[kd + c.job] = true
				await _near_cam(c, Vector3(1.35, 1.45, 2.1), Vector3(0, 0.85, 0.2), "nguoi_%d_%s_%s" % [k, c.job, kd], 45)
				k += 1
			await _wait(12.0)
	if yes.call("phoi"):
		await _cam(id, Vector3(-5.2, 1.7, 15.8), Vector3(-10.5, 1.3, 11.5), "phoi", 60, true)
	if yes.call("thuyen"):
		for b: SkinBoat in tr_.live[id]["boats"]:
			b._wait = 0.0
		_fast(4.0)
		await _wait(110.0)
		Engine.time_scale = 1.0
		for b: SkinBoat in tr_.live[id]["boats"]:
			ch.place(b.global_position + Vector3(9, 0.5, 9), 0.0)
			await _wait(0.6)
			print("BOTOC thuyền ", b.kind, " ", b.state, " k=", b._k)  # no-tr
			if b.kind == "thuyen":
				await _near_cam(b, Vector3(6.2, 2.4, 6.4), Vector3(0, 0.9, 0), "thuyen_%s_a" % b.name, 55)
				await _near_cam(b, Vector3(2.4, 2.3, -4.4), Vector3(0, 0.7, 0.8), "thuyen_%s_b" % b.name, 60)
			else:
				await _near_cam(b, Vector3(2.6, 1.3, 2.9), Vector3(0, 0.35, 0), "xuong_%s" % b.name, 50)
				await _wait(0.5)
				await _near_cam(b, Vector3(-2.6, 1.0, 1.4), Vector3(0, 0.35, 0), "xuong_%s_b" % b.name, 50)
		# Ném lao.
		for b: SkinBoat in tr_.live[id]["boats"]:
			b.state = "san"
			b._k = b.lane.size() - 1
			b._begin_hunt()
			if b._hunt_t < 0.0:
				continue
			ch.place(b.global_position + Vector3(9, 0.5, 9), 0.0)
			for q: Array in [[0.75, "ngam"], [3.8, "keo"], [6.2, "cam"], [7.95, "nhac"]]:
				while b._hunt_t >= 0.0 and b._hunt_t < float(q[0]) - 0.25:
					await _frame()
				var sd := signf((b.global_transform.affine_inverse() * b._mark).x)
				await _near_cam(b, Vector3(3.8 * sd, 2.2, 6.4) if b.kind == "thuyen" else Vector3(2.4 * sd, 1.4, 2.6), Vector3(0.2 * sd, 0.9, 2.6) if b.kind == "thuyen" else Vector3(0.1 * sd, 0.4, 0.2), "san_%s_%s" % [b.name, q[1]], 50)
	if yes.call("khoi"):
		await _go("khoi_lam", Vector3(4.0, 0, 6.0))
		await _cam("khoi_lam", Vector3(17, 6, 22), Vector3(0, 0.5, -2), "khoi_lam", 60)
		_draws("Khói Lam")  # no-tr
	if yes.call("bui"):
		for i: Island in w.get("islands"):
			if str(i.def["id"]) == "bang_nguyen":
				var c: Vector3 = (i.chests[1]["node"] as Node3D).global_position
				ch.place(c + Vector3(6, 1.0, 14), 0.0)
				await _wait(1.0)
				var cam := Camera3D.new()
				w.add_child(cam)
				cam.global_position = c + Vector3(16, 7, 26)
				cam.look_at(c)
				cam.current = true
				await _wait(0.6)
				await w.call("_shot", "bui")
				cam.queue_free()
	if yes.call("dem"):
		dn.call("set_hour", 21.2)
		await _go(id, Vector3(5.6, 0, 6.0))
		await _cam(id, Vector3(26, 11, 34), Vector3(0, 0, -3), "toan_dem", 60)
		_draws("đêm")  # no-tr
		await _cam(id, Vector3(8, 1.7, 6.5), Vector3(-9, 1.4, -7), "san_dem", 65, true)
		dn.call("set_hour", 23.8)
		await _wait(1.0)
		var tx: Transform3D = (tr_.live[id]["tents"][0] as Node3D).transform
		await _cam(id, tx * Vector3(0.2, 1.65, 3.3), tx * Vector3(0, 0.7, -1.6), "ngu_dem", 75)
		var shot := 0
		for c_v: Variant in (tr_.live[id]["crowd"] as NorthCrowd).people:
			var c := c_v as NorthCrowd.Folk
			if shot < 2 and c.state == "lam" and str(c.st.get("kind", "")) == "ngu":
				await _near_cam(c, Vector3(1.3, 1.25, 1.0), Vector3(0, 0.15, -0.5), "ngu_gan_%d" % shot, 60)
				shot += 1
	if yes.call("hd"):
		dn.call("set_hour", 10.0)
		await _go(id, Vector3(5.6, 0, 6.0))
		(hud as CanvasLayer).visible = true
		Game.res = {"dau": 6, "da": 3, "da_thu": 9}
		tr_.open_trade()
		await _wait(0.6)
		await w.call("_shot", "doi_hang")
		hud.call("close_modal")
		hud.call("toggle_map")
		await _wait(0.6)
		await w.call("_shot", "hai_do")
		hud.call("close_modal")
	ok(true, "da_chup")


static func _draws(what: String) -> void:
	print("BOTOC lệnh vẽ (", what, ") = ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))  # no-tr
