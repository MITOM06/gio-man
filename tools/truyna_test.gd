extends RefCounted
## AQ2: truy nã theo nước, treo thưởng, tha tàu báo tin, chiến lợi phẩm theo cỡ tàu, xử tù binh trên ván cầu.
## GM_NOSAVE=1 GM_SCENE=truyna GM_PART=muc|bien|bo|chienloi|van tools/run.sh 400 <log> --headless --path .
## GM_PART=van và GM_PART=anh_* chụp ảnh thì thêm -w --resolution 1920x1080 và GM_SHOT=<ảnh>.png. GM_SHIP chọn tàu cho van.

static var fails: Array = []


static func ok(good: bool, what: String, extra: Variant = "") -> void:
	print("TRUYNA ", "OK " if good else "FAIL ", what, " ", extra)   # no-tr
	if not good:
		fails.append(what)


static func wait(w: Node, sec: float) -> void:
	await w.get_tree().create_timer(sec).timeout


static func quiet_sea(w: Node) -> void:
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()


static func run(w: Node) -> void:
	fails = []
	quiet_sea(w)
	(w.get("weather") as Node).call("set_state", "clear", true)
	await wait(w, 0.3)
	var part := OS.get_environment("GM_PART")
	for p: String in (["muc", "bien", "bo", "chienloi", "van"] if part == "" else Array(part.split(","))):
		print("TRUYNA --- ", p)   # no-tr
		match p:
			"muc":
				_levels(w)
			"bien":
				await _at_sea(w)
			"bo":
				await _in_town(w)
			"chienloi":
				_spoils(w)
			"van":
				await _plank(w)
	print("TRUYNA ", "ALL OK" if fails.is_empty() else "FAIL %d: %s" % [fails.size(), str(fails)])   # no-tr
	w.get_tree().quit()


# ---------- Mức truy nã, lưu / nạp ----------

static func _levels(w: Node) -> void:
	Game.notoriety = 0.0
	Game.wanted_at = ""
	w.call("_add_notoriety", 1.5, "thu", "xich_thach")
	ok(absf(Game.wanted_by("xich_thach") - Bounty.climb(0.0, 1.5)) < 0.001 and Game.wanted_by("xich_thach") < 1.5, "sao_cao_len_cham", Game.wanted)
	Game.notoriety = 0.0
	Game.wanted["xich_thach"] = 1.5
	ok(Game.wanted_by("xich_thach") == 1.5 and Game.wanted_by("dong_lam") == 0.0 and Game.wanted_by("bach_hai") == 0.0, "toi_o_nuoc_nao_nuoc_do_tinh", Game.wanted)
	ok(Game.notoriety == 1.5 and Game.wanted_stars() == 2, "bien_xa_lay_muc_cao_nhat", Game.notoriety)
	Game.wanted_at = "dong_lam"
	ok(Game.notoriety == 0.0 and Game.wanted_stars() == 0, "sang_nuoc_khac_thi_sach", Game.notoriety)
	Game.wanted_at = "xich_thach"
	ok(Game.notoriety == 1.5, "ve_nuoc_truy_na", Game.notoriety)
	Game.ease_wanted(1.0)
	ok(absf(Game.wanted_by("xich_thach") - 0.5) < 0.001, "giam_dung_nuoc", Game.wanted)
	Game.notoriety = 3.0
	ok(Game.wanted_by("dong_lam") == 3.0 and Game.wanted_by("bach_hai") == 3.0, "dat_mot_so_cho_moi_nuoc", Game.wanted)
	# Lưu rồi nạp qua JSON như thật.
	Game.wanted = {"dong_lam": 2.5, "xich_thach": 0.4, "bach_hai": 0.0}
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.save_data()))
	ok(absf(float(d["notoriety"]) - 2.5) < 0.001, "ban_cu_van_doc_duoc_mot_so", d["notoriety"])
	Game.notoriety = 0.0
	Game.apply_save(d)
	ok(Game.wanted_by("dong_lam") == 2.5 and Game.wanted_by("xich_thach") == 0.4 and Game.wanted_by("bach_hai") == 0.0, "nap_lai_dung_tung_nuoc", Game.wanted)
	d.erase("wanted")
	d["notoriety"] = 2.3
	Game.apply_save(d)
	ok(Game.wanted_by("dong_lam") == 2.3 and Game.wanted_by("xich_thach") == 2.3, "save_cu_chi_co_mot_so", Game.wanted)
	d["wanted"] = {"dong_lam": "x", "xich_thach": 99, "la": 3}
	Game.apply_save(d)
	ok(Game.wanted_by("dong_lam") == 0.0 and Game.wanted_by("xich_thach") == 4.0 and not Game.wanted.has("la"), "save_hong_thi_loc", Game.wanted)
	var line: Array = [0.5, 1.25, 1.3, 2.0, 2.25, 3.0, 3.25, 4.0].map(func(v: float) -> int: return Bounty.price(v))
	ok(line[0] == 0 and line[1] == 0 and line[2] >= 1000 and line[7] == 10000 and range(1, 8).all(func(i: int) -> bool: return line[i] >= line[i - 1]), "tien_thuong_tang_theo_sao", line)
	Game.reset()
	ok(Game.wanted_by("") == 0.0 and Game.wanted_at == "", "hanh_trinh_moi_thi_sach", Game.wanted)


# ---------- Trên biển ----------

static func _sea_in(w: Node, nat: String) -> Vector3:
	for k in 4000:
		var p := Vector3(randf_range(-6500, 6500), 0, randf_range(-6500, 6500))
		if Game.edge_dist(p) < Game.WORLD_RADIUS - 1600.0 and Nations.zone(p, w.get("islands")) == nat and bool(w.call("is_open_sea", p, 380.0)):
			return p
	return Vector3.INF


static func _put(w: Node, p: Vector3) -> void:
	var s: Ship = w.get("player_ship")
	s.global_position = p
	s.anchored = false
	s.sail_level = 0
	s.speed = 0.0
	(w.get("bounty") as Bounty).set("_where_t", 0.0)


static func _hunting(w: Node) -> Array:
	return (w.get("enemies") as Array).filter(func(e: Variant) -> bool: return is_instance_valid(e) and (e as Ship).has_meta("hunter"))


static func _at_sea(w: Node) -> void:
	var b: Bounty = w.get("bounty")
	var s: Ship = w.get("player_ship")
	w.call("_enter_sail")
	s.max_hp = 1e6
	s.hp = 1e6
	Game.notoriety = 0.0
	var home := _sea_in(w, "dong_lam")
	var away := _sea_in(w, "bach_hai")
	ok(home != Vector3.INF and away != Vector3.INF, "co_cho_thu", [home, away])
	_put(w, home)
	await wait(w, 0.8)
	ok(Game.wanted_at == "dong_lam", "biet_dang_o_vung_nao", Game.wanted_at)
	Game.wanted["dong_lam"] = 3.6
	b.set("_navy_t", 0.0)
	b.set("_merc_t", 0.0)
	var t := 0.0
	while t < 25.0 and _hunting(w).size() < 2:
		await wait(w, 0.5)
		t += 0.5
	var kinds := {}
	for e: Ship in _hunting(w):
		var kind := str((e.get_meta("hunter") as Dictionary)["kind"])
		kinds[kind] = true
		var d := e.global_position.distance_to(s.global_position)
		ok(d > 700.0, "hien_ngoai_xa " + kind, "%d m, %s" % [int(d), e.display_name])
		ok(Game.grade_of(int(e.get_meta("tier"))) <= Game.tier(Game.current) + 2, "co_tau_vua_suc " + kind, e.get_meta("tier"))
		if kind == "navy":
			ok(e.nation == "dong_lam", "tau_hoang_gia_cua_nuoc_truy_na", e.nation)
		else:
			ok(e.nation == "tho_san" and Bounty.foe(e), "tho_san_la_dich", e.nation)
	ok(kinds.has("navy") and kinds.has("merc"), "ca_hoang_gia_va_tho_san", kinds)
	# Tìm tới chỗ mình.
	var d0: Array = _hunting(w).map(func(e: Ship) -> float: return e.global_position.distance_to(s.global_position))
	await wait(w, 25.0)
	var d1: Array = _hunting(w).map(func(e: Ship) -> float: return e.global_position.distance_to(s.global_position))
	ok(d1.size() > 0 and float(d1.min()) < float(d0.min()) - 60.0, "tau_san_tim_toi", [d0, d1])
	# Hai loại không tự đánh nhau.
	var hs := _hunting(w)
	if hs.size() >= 2:
		ok(not Nations.hostile(hs[0], hs[1]) and not Nations.hostile(hs[1], hs[0]), "tho_san_khong_danh_hai_quan")
	# Khuất quá lâu thì mất dấu.
	for e: Ship in hs:
		e.global_position = s.global_position + Vector3(1500, 0, 200)
		(e.get_meta("ai") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	b.call("_trail", 80.0)
	ok(_hunting(w).is_empty(), "khuat_lau_thi_mat_dau", _hunting(w).size())
	# Sang vùng nước không truy nã: không ai săn.
	for e: Ship in hs:
		b.call("_mark_hunter", e, "navy" if e.faction == "navy" else "merc", "dong_lam")
	_put(w, away)
	await wait(w, 1.6)
	ok(Game.wanted_at == "bach_hai" and Game.wanted_stars() == 0 and _hunting(w).is_empty(), "sang_nuoc_khac_la_thoat", [Game.wanted_at, _hunting(w).size()])
	quiet_sea(w)
	var n0: int = int(b.stats["navy"]) + int(b.stats["merc"])
	b.set("_navy_t", 0.0)
	b.set("_merc_t", 0.0)
	await wait(w, 6.0)
	ok(int(b.stats["navy"]) + int(b.stats["merc"]) == n0, "nuoc_sach_khong_ai_ra_san")
	# Tàu cướp gần đó đổi hướng khi từ 3 sao.
	_put(w, home)
	await wait(w, 0.8)
	w.set("spawn_tier", 1)
	var g: Ship = w.call("_spawn_enemy", true, "pirate")
	w.set("spawn_tier", -1)
	if g != null:
		g.global_position = s.global_position + Vector3(0, 0, -1000)
		g.remove_meta("hunter")
		b.set("_navy_t", 1e9)
		b.set("_merc_t", 1e9)
		b.set("_gang_t", 0.0)
		await wait(w, 0.5)
		ok(g.has_meta("hunter"), "cuop_cung_tham_thuong", g.nation)
	# Hối lộ xong là hết: thợ săn thôi coi mình là mồi.
	Game.ease_wanted(4.0, "dong_lam")
	b.call("_trail", 0.5)
	ok(_hunting(w).is_empty() and Game.wanted_stars() == 0, "het_sao_het_san")
	# Tha tàu hoàng gia.
	Game.wanted["dong_lam"] = 3.4
	Game.wanted["xich_thach"] = 2.0
	w.set("spawn_tier", 3)
	var r: Ship = w.call("_spawn_enemy", true, "navy", null, "dong_lam")
	w.set("spawn_tier", -1)
	r.global_position = s.global_position + Vector3(60, 0, 0)
	r.crew_count = 1
	r.hp = r.max_hp * 0.1
	r.add_hazard("fire", Vector3(0, 2, 0), 0)
	var info := {"reward": 900, "faction": "navy", "nation": "dong_lam", "tier": 3}
	w.set("_plunder", info)
	Spoils.offer(info, s)
	var said := int(info["after"])
	(w.get("_boarding") as Dictionary).clear()
	w.call("plunder_choose", "quiet")
	Spoils.release(w, r)
	ok(Game.stars_of(Game.wanted_by("dong_lam")) == said and said < 4 and Game.wanted_by("xich_thach") > 1.9, "loan_tin_giam_dung_nuoc", [Game.wanted, said])
	ok(not Bounty.foe(r) and r.hazards.is_empty() and r.crew_count > 1 and not (r.get_meta("ai") as Node).call("_hates_player"), "tau_duoc_tha_khong_con_la_dich", r.crew_count)
	var p0 := r.global_position.distance_to(s.global_position)
	await wait(w, 12.0)
	ok(is_instance_valid(r) and not r.sinking and r.global_position.distance_to(s.global_position) > p0 + 25.0, "tau_duoc_tha_chay_xa", [int(p0), int(r.global_position.distance_to(s.global_position)) if is_instance_valid(r) else -1])
	r.last_attacker = s
	r.take_damage(1.0, r.global_position, s)
	ok(not r.has_meta("spared"), "ban_lai_thi_thanh_dich")
	# Tàu khác: không có nút tha.
	for q: Array in [["pirate", "dau_lau"], ["merchant", "dong_lam"], ["pirate", "tho_san"], ["navy", ""]]:
		ok(not Spoils.royal({"faction": q[0], "nation": q[1]}), "khong_co_nut_tha " + str(q))
	Game.wanted["dong_lam"] = 3.0
	w.set("_plunder", {"reward": 100, "faction": "pirate", "nation": "dau_lau", "tier": 1})
	w.call("plunder_choose", "quiet")
	ok(Game.wanted_by("dong_lam") == 3.0, "tau_cuop_goi_quiet_cung_khong_giam", Game.wanted_by("dong_lam"))


# ---------- Trong phố ----------

static func _in_town(w: Node) -> void:
	var b: Bounty = w.get("bounty")
	var ch: PlayerCharacter = w.get("character")
	var isl: Island = null
	for i: Island in w.get("islands"):
		if i.has_port and str(Nations.PORT_NATION.get(str(i.def["id"]), "")) == "dong_lam" and not bool(i.def.get("main", false)):
			isl = i
			break
	Game.notoriety = 0.0
	w.call("_do_land", {"type": "port", "island": isl})
	await wait(w, 1.5)
	var cr: Crowd = null
	for c_v: Variant in w.get("crowds"):
		if not (c_v is HallCrowd) and (c_v as Crowd).isl == isl:
			cr = c_v
	var tc := isl.town_center
	var at := func(l: Vector2) -> void:
		var g := isl.surface_point(l.x, l.y)
		ch.place(g + Vector3(0, 0.2, 0), 0.0)
	at.call(tc)
	ch.max_hp = 1e6
	ch.hp = 1e6
	await wait(w, 1.0)
	ok(cr != null and cr.ready_done and cr.nodes.size() > 5, "co_dam_dong", "%s %d nguoi" % [isl.def["id"], cr.people.size()])
	# Sạch: không ai để ý.
	b.set("_land_t", 100.0)
	b.set("_next", 0.0)
	await wait(w, 4.0)
	ok(int(b.stats["know"]) == 0 and int(b.stats["foot"]) == 0, "sach_thi_yen", b.stats)
	# Lính tuần tạm coi như không thấy (họ có luật riêng từ trước): dời hết ra xa để thử riêng dân.
	Game.wanted["dong_lam"] = 1.6
	var guards: Array = cr.people.filter(func(c: Variant) -> bool: return (c as Crowd.Citizen).kind == "guard")
	ok(guards.size() > 0, "co_linh_tuan", guards.size())
	for g_v: Variant in guards.slice(1):
		(g_v as Crowd.Citizen).kind = "walker"
	if guards.size() > 0:
		var post := Vector3.ZERO
		for n_v: Variant in cr.nodes:
			var np: Vector3 = n_v
			var nd := np.distance_to(ch.global_position)
			if nd > 45.0 and nd < 110.0 and (post == Vector3.ZERO or nd < post.distance_to(ch.global_position)):
				post = np
		var g0: Crowd.Citizen = guards[0]
		g0.global_position = post
		g0.at = cr._nearest_node(post)
		g0.path = []
		g0.wait = 1e6
	b.set("_land_t", 0.0)
	await wait(w, 2.0)
	ok(int(b.stats["know"]) == 0, "vua_len_bo_chua_ai_nhan_ra")
	# Một người đi đường đối mặt mình: ngờ ngợ rồi nhận ra.
	var c := _face_one(cr, ch)
	b.set("_foot_t", 1e9)
	b.set("_land_t", 100.0)
	b.set("_next", 0.0)
	var t := 0.0
	var asked := false
	while t < 12.0 and int(b.stats["know"]) == 0:
		await wait(w, 0.1)
		t += 0.1
		asked = asked or not (b.get("_eye") as Dictionary).is_empty()
		if is_instance_valid(c) and c.flee_t <= 0.0 and (b.get("_eye") as Dictionary).is_empty():
			_look_at(c, ch)
	ok(asked and int(b.stats["know"]) == 1 and t > 1.8, "ngo_ngo_roi_moi_nhan_ra", "%.1f giay, ngo %s, dang danh %s, khoac %s" % [t, asked, b.call("_fighting"), ch.hidden])
	b.set("_next", 1e9)
	await wait(w, 0.2)
	_drop_tell(b)
	# Đi báo lính: chạy tới lính tuần thì lính được gọi.
	var c2 := _face_one(cr, ch)
	b.call("_go_tell", cr, c2, c2.face)
	var told0 := int(b.stats["told"])
	t = 0.0
	var fast := 0.0
	var last := c2.global_position
	while t < 30.0 and not (b.get("_tell") as Dictionary).is_empty():
		await wait(w, 0.25)
		t += 0.25
		if is_instance_valid(c2):
			fast = maxf(fast, c2.global_position.distance_to(last) / 0.25)
			last = c2.global_position
	ok(int(b.stats["told"]) == told0 + 1 and fast < 6.0, "bao_linh_xong", "%.1f giay, nhanh nhat %.1f m/s, linh cach minh %.0f m, nguoi bao cach linh %.0f m" % [t, fast, (guards[0] as Node3D).global_position.distance_to(ch.global_position) if is_instance_valid(guards[0]) else -1.0,
			last.distance_to((guards[0] as Node3D).global_position) if is_instance_valid(guards[0]) else -1.0])
	# Doạ thì bỏ chạy, không báo nữa.
	var c3 := _face_one(cr, ch)
	b.call("_go_tell", cr, c3, c3.face)
	await wait(w, 0.3)
	cr._flee(c3, ch.global_position, 6.0)
	await wait(w, 0.3)
	ok((b.get("_tell") as Dictionary).is_empty() and int(b.stats["told"]) == told0 + 1, "doa_thi_thoi")
	# Kẻ liều: đúng người đó, đúng chỗ đó, giết không lên sao.
	await _calm_guards(w, cr)
	var c4 := _face_one(cr, ch)
	var pos := c4.global_position
	var man := c4.human
	var people := cr.people.size()
	b.call("_dare", cr, c4)
	var dares: Array = b.get("_dares")
	var f: Fighter = (dares[-1] as Array)[0]
	ok(f.human == man and f.global_position.distance_to(pos) < 0.1 and cr.people.size() == people - 1, "ke_lieu_van_la_nguoi_do", f.global_position.distance_to(pos))
	await wait(w, 1.0)
	ok(f.state == "combat", "ke_lieu_lao_vao", f.state)
	var lv := Game.wanted_by("dong_lam")
	f.hurt(999.0, ch, "sword")
	await wait(w, 0.5)
	ok(Game.wanted_by("dong_lam") <= lv and (b.get("_dares") as Array).is_empty(), "tu_ve_khong_len_sao", Game.wanted_by("dong_lam"))
	# Thợ săn trong phố: hiện khuất mắt, tìm tới, thấy mới đánh.
	Game.wanted["dong_lam"] = 2.0
	b.set("_foot_t", 0.0)
	var cam := w.get_viewport().get_camera_3d()
	t = 0.0
	while t < 40.0 and (b.get("_foot") as Array).is_empty():
		await wait(w, 0.1)
		t += 0.1
	var foot: Array = b.get("_foot")
	ok(foot.size() == 1, "co_mot_tho_san", foot.size())
	if foot.size() > 0:
		var h: Fighter = foot[0]
		var d0 := h.global_position.distance_to(ch.global_position)
		ok(d0 > 34.0 and (cam == null or bool(b.call("_unseen", h.global_position))), "tho_san_hien_khuat_mat", "%.0f m" % d0)
		t = 0.0
		var near := d0
		while t < 70.0 and is_instance_valid(h) and h.state != "combat":
			await wait(w, 0.5)
			t += 0.5
			near = minf(near, h.global_position.distance_to(ch.global_position))
		ok(is_instance_valid(h) and (h.state == "combat" or near < 20.0), "tho_san_lan_toi", "%.0f giay, gan nhat %.0f m, %s" % [t, near, h.state])
		lv = Game.wanted_by("dong_lam")
		h.hurt(9999.0, ch, "sword")
		await wait(w, 0.5)
		ok(Game.wanted_by("dong_lam") <= lv and (b.get("_foot") as Array).is_empty(), "ha_tho_san_khong_len_sao")
	# Hối lộ lính gác: xoá đúng nước tại chỗ.
	Game.wanted["dong_lam"] = 2.6
	Game.wanted["xich_thach"] = 1.5
	Game.gold = 5000
	var guard: Node = null
	for n: Node in isl.npcs:
		if str(n.get("role")) == "guard":
			guard = n
	if guard != null:
		w.call("_guard_talk", guard)
		(w.get("hud") as HUD).advance_dialogue()
		(w.get("hud") as HUD).advance_dialogue()
		await wait(w, 3.5)
		ok(Game.wanted_by("dong_lam") == 0.0 and Game.wanted_by("xich_thach") > 1.3 and absi(Game.gold - 5000 + 3 * Economy.BRIBE_PER_STAR) < 200, "hoi_lo_xoa_nuoc_do", [Game.wanted, Game.gold])


static func _drop_tell(b: Bounty) -> void:
	if not (b.get("_tell") as Dictionary).is_empty():
		b.call("_end_tell")


## Lính đang đánh thì cho thôi (thử riêng chuyện khác).
static func _calm_guards(w: Node, cr: Crowd) -> void:
	for f_v: Variant in cr.guards_fighting.duplicate():
		if is_instance_valid(f_v):
			(w.get("combatants") as Array).erase(f_v)
			(f_v as Node).queue_free()
	cr.guards_fighting.clear()
	await wait(w, 0.2)


static func _look_at(c: Crowd.Citizen, ch: Node3D) -> void:
	var to := ch.global_position - c.global_position
	c.rotation.y = atan2(to.x, to.z)
	c.wait = maxf(c.wait, 1.0)


## Lấy một người đi đường, cho đứng cách mình 4,5 m, quay mặt lại.
static func _face_one(cr: Crowd, ch: PlayerCharacter) -> Crowd.Citizen:
	for c_v: Variant in cr.people:
		var c := c_v as Crowd.Citizen
		if c.kind != "walker" or c.flee_t > 0.0 or c.has_meta("used"):
			continue
		for k in 24:
			var a := k * TAU / 24.0
			var p := ch.global_position + Vector3(cos(a), 0, sin(a)) * 4.5
			p.y = cr.ground_y(p.x, p.z)
			if absf(p.y - ch.global_position.y) < 1.0 and cr._free_spot(p) and cr._clear_line(ch.global_position, p):
				c.global_position = p
				c.at = cr._nearest_node(p)
				c.path = []
				c.set_meta("used", true)
				_look_at(c, ch)
				return c
	return null


# ---------- Chiến lợi phẩm ----------

static func _spoils(w: Node) -> void:
	var s: Ship = w.get("player_ship")
	var rows: Array = []
	for mine: String in ["thuyen_chai", "song_bac", "than_phong", "long_vuong"]:
		var sp := Game.spec(mine)
		s.max_hp = float(sp["hp"])
		s.hp = s.max_hp * 0.1
		Game.current = mine
		var prev_h := -1.0
		var prev_x := -1.0
		var line: Array = []
		for foe: String in ["thuyen_chai", "song_bac", "than_phong", "long_vuong"]:
			var i := Spoils.offer({"reward": 1000, "faction": "pirate", "nation": "dau_lau", "tier": Game.ship_index(foe)}, s)
			var hf := float(i["heal"]) / s.max_hp
			line.append("%s: va %d%%, vang +%d%%" % [foe, int(hf * 100.0), int(float(i["extra"]) / 10.0)])   # no-tr
			ok(hf >= prev_h and float(i["extra"]) >= prev_x, "tau_bai_cang_lon_cang_duoc %s<-%s" % [mine, foe], "")
			prev_h = hf
			prev_x = float(i["extra"])
		rows.append("CHIENLOI tau minh %s | %s" % [mine, " | ".join(line)])   # no-tr
	for r: String in rows:
		print(r)
	Game.current = "thuyen_chai"
	s.max_hp = 130.0
	s.hp = 13.0
	Game.res = {}
	# Chữ trên nút khớp số nhận được.
	var info := {"reward": 1234, "faction": "merchant", "nation": "bach_hai", "tier": Game.ship_index("song_bac")}
	w.set("_plunder", info)
	(w.get("hud") as HUD).open_plunder()
	var btn: Dictionary = (w.get("hud") as HUD).get("_plunder_btn")
	ok(not (btn["quiet"] as Button).visible and (btn["loot"] as Button).visible, "tau_buon_khong_co_nut_tha")
	var txt := ((btn["loot"] as Button).get_meta("sub") as Label).text
	var g0 := Game.gold
	var fits: Dictionary = (info["fits"] as Dictionary).duplicate()
	w.call("plunder_choose", "loot")
	var same := fits.keys().all(func(k: String) -> bool: return int(Game.res.get(k, 0)) == int(fits[k]))
	ok(txt.contains(HUD.fmt(Game.gold - g0)) and same and Game.gold > g0, "nut_vet_ghi_dung_so_nhan", "%s | +%d %s" % [txt, Game.gold - g0, Game.res])
	info = {"reward": 1234, "faction": "navy", "nation": "bach_hai", "tier": Game.ship_index("song_bac")}
	w.set("_plunder", info)
	Game.wanted["bach_hai"] = 2.9
	(w.get("hud") as HUD).open_plunder()
	ok((btn["quiet"] as Button).visible, "tau_hoang_gia_co_nut_tha", ((btn["quiet"] as Button).get_meta("sub") as Label).text)
	var h0 := s.hp
	txt = ((btn["repair"] as Button).get_meta("sub") as Label).text
	w.call("plunder_choose", "repair")
	ok(txt.contains(str(int(roundf(s.hp - h0)))) and s.hp > h0, "nut_va_ghi_dung_so_nhan", "%s | +%.0f" % [txt, s.hp - h0])


# ---------- Xử tù trên ván cầu ----------

static func _plank(w: Node) -> void:
	var pk: Plank = w.get("plank")
	var arena := _sea_in(w, "")
	w.call("_enter_sail")
	# Mọi loại tàu có buồng giam đều phải có chỗ bắc ván.
	var none: Array = []
	var kinds := {}
	var ids: Array = Game.SHIPS.map(func(s: Dictionary) -> String: return str(s["id"]))
	if OS.get_environment("GM_SHIP") != "":
		ids = Array(OS.get_environment("GM_SHIP").split(","))
	var play: Array = ids if OS.get_environment("GM_SHIP") != "" else ["thuyen_chai", "song_bac", "than_phong"]
	for id: String in ids:
		Game.current = id
		w.call("_spawn_player_ship", Transform3D(Basis.IDENTITY, arena))
		await wait(w, 0.3)
		var s: Ship = w.get("player_ship")
		var f := pk.site(s)
		if f.is_empty():
			none.append(id)
			continue
		kinds[id] = "%s %.2f" % [f.kind, f.t]
	ok(none.is_empty(), "tau_nao_cung_bac_duoc_van", none if not none.is_empty() else kinds)
	for id: String in play:
		if none.has(id):
			continue
		Game.current = id
		w.call("_spawn_player_ship", Transform3D(Basis.IDENTITY, arena))
		var s: Ship = w.get("player_ship")
		s.anchored = true
		Game.crew = []
		Crew.hire(999, s.crew_max)
		w.call("on_crew_hired")
		await wait(w, 1.0)
		Game.prisoners = []
		for i in 5:
			Game.prisoners.append({"id": 100 + i})
		pk.enabled = true
		var g0 := Game.gold
		w.call("prisoner_action", "sell", 5)
		ok(Game.prisoners.size() == 5 and Game.gold == g0, id + " giua_bien_khong_ban_duoc")
		w.call("prisoner_action", "execute", 5)
		ok(Game.gold == g0 + 5 * Crew.PRISONER_BOUNTY and Game.prisoners.is_empty() and Crew.PRISONER_BOUNTY < Crew.PRISONER_PRICE, id + " xu_it_tien_hon_ban", Game.gold - g0)
		ok(pk.holding() and w.get_tree().paused, id + " dang_dien")
		if not pk.holding():
			continue
		await _watch(w, pk, s, id)
		ok(not pk.holding() and not w.get_tree().paused and (w.get("hud") as HUD).visible and Game.gold == g0 + 5 * Crew.PRISONER_BOUNTY, id + " het_canh_choi_tiep")
	# Bỏ qua bằng phím.
	Game.prisoners = [{"id": 1}, {"id": 2}]
	w.call("prisoner_action", "execute", 2)
	await wait(w, 1.0)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.keycode = KEY_SPACE
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait(w, 0.3)
	ok(not pk.holding() and not w.get_tree().paused, "bam_phim_la_bo_qua")
	# Ở cảng thì không xử, bán được.
	w.call("_do_land", {"type": "port", "island": (w.get("islands") as Array)[0]})
	await wait(w, 0.5)
	Game.prisoners = [{"id": 1}]
	var g1 := Game.gold
	w.call("prisoner_action", "execute", 1)
	ok(Game.gold == g1 and Game.prisoners.size() == 1, "o_cang_khong_xu")
	w.call("prisoner_action", "sell", 1)
	ok(Game.gold == g1 + Crew.PRISONER_PRICE and Game.prisoners.is_empty(), "o_cang_ban_duoc")


## Theo dõi cả cảnh: chân tù binh phải đặt đúng mặt bậc / mặt ván, không ai lấn vào ai, ván nằm trên lan can.
static func _watch(w: Node, pk: Plank, s: Ship, id: String) -> void:
	var f: Dictionary = pk.spot
	var prof: Dictionary = s.prof
	var rail_top := ShipBuilder.deck_y(prof, f.t) + float(prof.bul) + 0.09
	ok(absf(float(f.rail) - rail_top) < 0.001 and float(f.top) - Plank.THICK >= rail_top - 0.001, id + " van_nam_tren_lan_can", "%.2f" % rail_top)
	var worst := 0.0
	var close := INF
	var who := ""
	var fell := 0
	var shots := [1.2, 4.6, 6.3, 9.0, 12.0] if OS.get_environment("GM_SHOT") != "" else []
	var taken := {}
	var t0 := Time.get_ticks_msec()
	while pk.holding() and Time.get_ticks_msec() - t0 < 60000:
		await w.get_tree().process_frame
		if not pk.holding():
			break
		var bodies: Array = []
		for a: Dictionary in pk.actors:
			var h: Human = a.h
			if str(a.phase) in ["wait", "walk"]:
				bodies.append([h.global_position, "tu"])
				var l := s.visual.to_local(h.global_position)
				var out := absf(l.x)
				if out > float(f.inner) - 0.3:
					worst = maxf(worst, absf(l.y - float(f.top)))
		for h2: Human in (pk.get("_others") as Array):
			bodies.append([h2.global_position, "xem"])
		for i in bodies.size():
			for j in i:
				var d: float = Vector2((bodies[i][0] as Vector3).x - (bodies[j][0] as Vector3).x, (bodies[i][0] as Vector3).z - (bodies[j][0] as Vector3).z).length()
				if d < close:
					close = d
					who = "%s-%s luc %.1f" % [bodies[i][1], bodies[j][1], float(pk.get("_t"))]
		fell = pk.actors.filter(func(a: Dictionary) -> bool: return str(a.phase) == "sink").size()
		for q: float in shots:
			if float(pk.get("_t")) >= q and not taken.has(q):
				taken[q] = true
				pk.set_process(false)
				await w.get_tree().process_frame
				RenderingServer.force_draw()
				w.get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT").replace(".png", "_%s_%02d.png" % [id, int(q * 10.0)]))
				pk.set_process(true)
	ok(worst < 0.03, id + " chan_dat_dung_mat_van", "lech %.3f m" % worst)
	ok(close > 0.5, id + " khong_ai_lan_vao_ai", "%.2f m %s" % [close, who])
	ok(fell >= 2, id + " roi_xuong_bien", fell)
