extends RefCounted
## GM_SCENE=phatau (AF2): nhiệm vụ lén phá ba tàu neo (scripts/sabotage.gd). Chia phần bằng GM_PART, mỗi phần 1-2 phút:
##   a (mặc định) = chủ quán Bến San Hô giao bản chính bằng lời thoại; nhật ký / hải đồ; ba tàu neo, toán canh, xuồng
##                  tuần tra có đèn; lén gài cả ba kho thuốc súng (ngòi chậm, nối đuôi nhau); nổ dây chuyền; thưởng + giữ kín.
##   b = bị phát hiện: lặn thì xuồng không thấy, bơi nổi thì thấy -> báo động, lính xông tới, xuồng nổ súng, nhổ neo;
##       mất thưởng giữ kín nhưng đánh chìm cả ba vẫn xong; lính trên boong thấy mặt cũng hô báo động.
##   c = hợp đồng ngẫu nhiên trên bảng; nổ một tàu thì hai tàu kia cảnh giác; lưu / đọc lại giữa chừng (tàu đã chìm
##       không hiện lại, thùng đang cháy ngòi được trả); làm nốt; tàu mình vào gần là lộ; huỷ hợp đồng; kho thuốc nổ của tàu.
##   anh = chỉ chụp ảnh (cần -w và GM_SHOT): vụng neo lúc chạng vạng, xuồng tuần tra nhìn gần, vụng neo ban đêm.
## In từng mục "PHATAU <tên> ok=..." rồi "PHATAU OK" / "PHATAU FAIL [...]".

static var bad: Array = []


static func _ok(c: bool, tag: String, info: Variant = "") -> void:
	print("PHATAU ", tag, " ok=", c, ("  (" + str(info) + ")") if str(info) != "" else "")
	if not c:
		bad.append(tag)


static func run(w: Node) -> void:
	bad = []
	var part := OS.get_environment("GM_PART")
	if part == "":
		part = "a"
	w._general_t = 1e9
	w._spawn_t = 1e9
	_clear_sea(w)
	if w.weather != null:
		w.weather.call("set_state", "clear", true)
	if w.daynight != null:
		w.daynight.call("set_hour", 23.0)
	Game.notoriety = 0.0
	Game.charges = PowderKeg.MAX
	var sab: Sabotage = w.quests.get("sab")
	_ok(sab != null, "co_bo_xu_ly_pha_tau")
	if sab == null:
		print("PHATAU FAIL ", bad)
		return
	match part:
		"a":
			await _part_a(w, sab)
		"b":
			await _part_b(w, sab)
		"c":
			await _part_c(w, sab)
		"anh":
			await _part_anh(w, sab)
	print("PHATAU OK" if bad.is_empty() else "PHATAU FAIL %s" % str(bad))


# ---------- Đồ dùng chung ----------

static func _clear_sea(w: Node) -> void:
	for e_v: Variant in (w.enemies as Array).duplicate():
		if is_instance_valid(e_v):
			for c_v: Variant in (e_v as Ship).crew:
				(w.combatants as Array).erase(c_v)
			(e_v as Node).queue_free()
	(w.enemies as Array).clear()


## Đặt tàu mình thả neo cách tâm vụng dist mét về phía khơi, người chơi cầm lái.
static func _park(w: Node, s: Dictionary, dist: float) -> void:
	w._enter_sail()
	var ps: Ship = w.player_ship
	var at: Vector3 = (s.c as Vector3) + (s.dir as Vector3) * dist
	ps.global_position = Vector3(at.x, 0, at.z)
	ps.anchored = true
	ps.sail_level = 0
	ps.speed = 0.0
	ps.velocity = Vector3.ZERO


static func _ships(sab: Sabotage, q: Dictionary) -> Array:
	return sab.live(q).ships


static func _count(list: Array) -> int:
	var n := 0
	for e_v: Variant in list:
		if e_v != null and is_instance_valid(e_v) and not (e_v as Ship).sinking:
			n += 1
	return n


static func _wait_ships(w: Node, sab: Sabotage, q: Dictionary, want: int) -> bool:
	for i in 40:
		if _count(_ships(sab, q)) >= want:
			return true
		await w._wait(0.25)
	return false


## Người chơi xuống nước cách mạn ngoài (phía khơi) của tàu e chừng off mét, mặt nước.
static func _swim_to(w: Node, e: Ship, s: Dictionary, off: float, depth := 0.0) -> void:
	var ch: PlayerCharacter = w.character
	ch.set_active(true)
	w.mode = 1
	var at: Vector3 = e.global_position + (s.dir as Vector3) * (e.half_beam + off)
	ch.enter_water(Vector3(at.x, Waves.height(at.x, at.z) - 0.3 - depth, at.z), atan2((s.dir as Vector3).x, (s.dir as Vector3).z))
	ch.camera.current = true


static func _alive(e: Ship) -> Array:
	var out: Array = []
	for c_v: Variant in e.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).alive:
			out.append(c_v)
	return out


static func _wait_crew(w: Node, ships: Array) -> bool:
	for i in 40:
		var all := true
		for e_v: Variant in ships:
			if e_v != null and is_instance_valid(e_v) and not (e_v as Ship).crew_spawned:
				all = false
		if all:
			return true
		await w._wait(0.25)
	return false


## Vàng trong người lính (chết là tự cộng vào túi, luật có sẵn) không tính vào phần thưởng đang đo.
static func _strip_coins(ships: Array) -> void:
	for e_v: Variant in ships:
		if e_v != null and is_instance_valid(e_v):
			for c_v: Variant in (e_v as Ship).crew:
				if is_instance_valid(c_v):
					(c_v as Fighter).loot = 0


static func _powder_room(e: Ship) -> Dictionary:
	for r: Dictionary in ShipLayout.rooms(e.prof):
		if str(r.kind) == "thuoc_sung":
			return r
	return {}


## Vào thẳng kho thuốc súng của tàu e (thử: người dưới khoang đã bị tiêu ngủ hạ, khỏi tuỳ may rủi) rồi bấm [F] gài.
static func _plant(w: Node, e: Ship) -> PowderKeg:
	var ch: PlayerCharacter = w.character
	for c_v: Variant in _alive(e):
		if ShipLayout.deck_of(e.prof, (c_v as Fighter).position) > 0:
			(c_v as Fighter).fall_asleep(1e9)
	var room := _powder_room(e)
	if room.is_empty():
		return null
	var z := (float(room.z0) + float(room.z1)) * 0.5
	var lv := int(room.level)
	ch.set_active(true)
	w.mode = 1
	ch.enter_ship(e, Vector3(ShipLayout.hold_half_width(e.prof, z, lv) * 0.35, ShipLayout.level_y(e.prof, lv), z), "hold", 0.0)
	await w._wait(0.4)
	w._stealth_target = null
	w._update_foot()
	var prompt := str((w._foot_opt as Dictionary).get("text", ""))
	var n0: int = (w.kegs as Array).size()
	w._stealth_target = null
	w._interact()
	if (w.kegs as Array).size() <= n0:
		print("PHATAU   plant: không gài được, prompt='", prompt, "' level=", ch.level)  # no-tr
		return null
	return (w.kegs as Array).back()


## Tua ngòi: thùng nổ sớm nhất còn `left` giây, các thùng khác giữ nguyên khoảng cách.
static func _fast_forward(kegs: Array, left: float) -> void:
	var first := INF
	for k: PowderKeg in kegs:
		first = minf(first, k.time_left())
	for k: PowderKeg in kegs:
		k.t += first - left


static func _reload(w: Node) -> Sabotage:
	var txt := JSON.stringify(Game.quests)
	w.remove_child(w.quests)
	w.quests.free()
	Game.quests = JSON.parse_string(txt)
	w.quests = (load("res://scripts/quests.gd") as Script).new()
	w.quests.set("world", w)
	w.add_child(w.quests)
	return w.quests.get("sab")


static func _active(w: Node, q: Dictionary) -> bool:
	for a: Dictionary in w.quests.data["active"]:
		if str(a["id"]) == str(q["id"]):
			return true
	return false


# ---------- a: bản chính, lén gài cả ba, nổ dây chuyền ----------

static func _part_a(w: Node, sab: Sabotage) -> void:
	var ch: PlayerCharacter = w.character
	var data: Dictionary = w.quests.data
	# 1. Chủ quán Bến San Hô giao việc bằng lời thoại.
	var port: Island = w.quests.call("_island", str(Sabotage.MAIN.port))
	w._do_land({"type": "port", "island": port})
	var tav: Node = null
	for i in 24:
		for n: Node3D in port.npcs:
			if is_instance_valid(n) and str(n.get("role")) == "tavern":
				tav = n
		if tav != null:
			break
		await w._wait(0.25)
	_ok(tav != null, "co_chu_quan_san_ho")
	if tav == null:
		return
	data["done"] = 0
	var early: bool = w.quests.on_npc_talk(tav)
	_ok(early and str(w.hud.modal) == "contracts" and sab.main_state() == 0, "moi_choi_chua_duoc_giao", w.hud.modal)
	w.hud.close_modal()
	data["done"] = 3
	w.quests.on_npc_talk(tav)
	_ok(str(w.hud.modal) == "dialogue", "chu_quan_mo_loi_thoai", w.hud.modal)
	var lines := 0
	while str(w.hud.modal) == "dialogue" and lines < 12:
		w.hud.advance_dialogue()
		lines += 1
	_ok(lines == (Sabotage.MAIN.lines as Array).size() and sab.main_state() == 1, "het_loi_thoai_la_nhan_viec", lines)
	var q := {}
	for a: Dictionary in data["active"]:
		if str(a.get("kind", "")) == "sabotage":
			q = a
	_ok(not q.is_empty() and bool(q.get("main", false)), "ban_chinh_nam_trong_nhat_ky")
	if q.is_empty():
		return
	# 2. Nhật ký, khung theo dõi, hải đồ.
	var title := str(w.quests.title_of(q))
	var desc := str(w.quests.desc_of(q))
	var names: Array = q["names"]
	_ok(title != "" and desc.contains(str(names[0])) and desc.contains(str(names[2])), "nhat_ky_co_ten_ba_tau", title)
	var tracked := false
	for ln: Dictionary in w.quests.tracker_lines():
		tracked = tracked or (str(ln.title) == title and str(ln.obj) != "" and int(ln.dist) > 0)
	var marked := false
	for mk: Dictionary in w.quests.markers():
		marked = marked or ((mk.pos as Vector3).is_finite() and float(mk.r) > 50.0 and str(mk.label) == title)
	_ok(tracked and marked, "co_tren_khung_theo_doi_va_hai_do")
	w.quests.on_npc_talk(tav)
	_ok(str(w.hud.modal) == "contracts", "noi_lan_nua_mo_bang_hop_dong", w.hud.modal)
	w.hud.close_modal()
	# 3. Vụng neo: ba tàu có tên, thả neo, chưa hay biết gì.
	var s := sab.site(q)
	_ok(bool(s.ok), "tim_duoc_vung_neo", "cách bờ %d m" % int((s.c as Vector3).distance_to(w.quests.call("_island", str(q["island"])).position)))
	_park(w, s, 420.0)
	await w._wait(0.6)
	_ok(await _wait_ships(w, sab, q, 3), "ba_tau_hien_ra")
	var ships := _ships(sab, q)
	if _count(ships) < 3:
		return
	var anchored := true
	var deep := true
	var named := true
	for i in 3:
		var e: Ship = ships[i]
		anchored = anchored and e.anchored and not e.alarm and e.sail_level == 0 and (e.get_meta("ai") as Node).process_mode == Node.PROCESS_MODE_DISABLED
		deep = deep and float(w.terrain_height(e.global_position)) < -6.0
		named = named and e.display_name.begins_with(str(names[i])) and e.faction == "navy" and e.nation == "xich_thach"
	var gap01: float = (ships[0] as Ship).global_position.distance_to((ships[1] as Ship).global_position)
	_ok(anchored, "tau_tha_neo_khong_bao_dong")
	_ok(deep and gap01 > (ships[1] as Ship).half_len * 2.0 + 15.0, "cho_neo_du_sau_tau_khong_cham_nhau", "cách nhau %.0f m" % gap01)
	_ok(named, "tau_dung_ten_dung_phe", (ships[0] as Ship).display_name)
	_ok(not _powder_room(ships[0]).is_empty() and not _powder_room(ships[1]).is_empty(), "tau_co_kho_thuoc_sung")
	_ok(not w.in_combat, "tau_minh_o_xa_khong_rung_chuong")
	# 4. Bơi vào: toán canh neo và xuồng tuần tra.
	_swim_to(w, ships[1], s, 14.0)
	await w._wait(1.0)
	await _wait_crew(w, ships)
	await w._wait(0.8)
	var watch_ok := true
	var info := ""
	for i in 3:
		var e: Ship = ships[i]
		var crew := _alive(e)
		var sentries := 0
		var fighting := 0
		for f: Fighter in crew:
			sentries += 1 if str(f.station.get("kind", "")) == "watch" else 0
			fighting += 1 if f.state == "combat" else 0
		info += "%d người/%d gác  " % [crew.size(), sentries]
		watch_ok = watch_ok and crew.size() == Sabotage.WATCH and sentries == 2 and fighting == 0
	_ok(watch_ok, "toan_canh_neo", info)
	var boats: Array = sab.live(q).boats
	var boats_ok := boats.size() == 2
	var lamps := 0
	var boat_nodes: Array = []
	for b: Dictionary in boats:
		var bn: Node3D = b.node
		boat_nodes.append(bn)
		boats_ok = boats_ok and is_instance_valid(bn) and float(w.terrain_height(bn.global_position)) < -1.5
		for l: Node in bn.find_children("*", "OmniLight3D", true, false):
			lamps += 1 if (l as OmniLight3D).visible and (l as OmniLight3D).light_energy > 0.5 else 0
		for e_v: Variant in ships:
			boats_ok = boats_ok and bn.global_position.distance_to((e_v as Ship).global_position) > (e_v as Ship).half_beam + 12.0
	_ok(boats_ok, "hai_xuong_tuan_tra_tren_nuoc", boats.size())
	_ok(lamps == 2, "dem_xuong_thap_den", lamps)
	await w._shot("vung_neo")
	# Lính gác đổi chỗ dọc lan can (đợi một vòng đổi gác).
	var posts0: Array = []
	for f: Fighter in _alive(ships[1]):
		if str(f.station.get("kind", "")) == "watch":
			f.station["wait"] = 0.5
			posts0.append([f, int(f.station.k)])
	var b0: Dictionary = boats[0]
	var bp0: Vector3 = (b0.node as Node3D).global_position
	await w._wait(4.0)
	var moved := 0
	for one: Array in posts0:
		moved += 1 if int((one[0] as Fighter).station.k) != int(one[1]) else 0
	_ok(moved == 2, "linh_gac_doi_cho", moved)
	_ok((b0.node as Node3D).global_position.distance_to(bp0) > 4.0, "xuong_dang_cheo", "%.1f m" % (b0.node as Node3D).global_position.distance_to(bp0))
	_ok(int(sab.live(q).level) == 0 and not bool(q["seen"]), "boi_xa_xuong_khong_bi_lo")
	# 5. Gài cả ba kho thuốc súng.
	var gold0 := Game.gold
	var kegs: Array = []
	for i in 3:
		var k: PowderKeg = await _plant(w, ships[i])
		if k == null:
			_ok(false, "gai_tau_%d" % i)
			return
		kegs.append(k)
		if i == 0:
			await w._shot("kho_thuoc_sung")
		await w._wait(0.5)
	var k0: PowderKeg = kegs[0]
	var k1: PowderKeg = kegs[1]
	var k2: PowderKeg = kegs[2]
	_ok(k0.powder and absf(k0.fuse - Sabotage.SLOW_FUSE) < 0.01 and k0.time_left() > Sabotage.SLOW_FUSE - 10.0, "ngoi_chay_cham", "%.0f giây" % k0.fuse)
	var d1 := k1.time_left() - k0.time_left()
	var d2 := k2.time_left() - k1.time_left()
	_ok(absf(d1 - Sabotage.FUSE_STEP) < 0.4 and absf(d2 - Sabotage.FUSE_STEP) < 0.4, "thung_sau_no_noi_duoi", "%.2f / %.2f giây" % [d1, d2])
	_ok(Game.charges == 0 and int(q["lit"]) == 3, "tru_du_ba_thung", "mang %d, đang cháy %d" % [Game.charges, int(q["lit"])])
	_ok(str(w.hud.get("_fuse").text) != "" and str(w.quests.call("_objective", q)).contains("3"), "hud_dem_nguoc_ngoi", w.hud.get("_fuse").text)
	_ok(int(sab.live(q).level) == 0 and not bool(q["seen"]), "gai_xong_chua_ai_hay")
	# 6. Rút ra xa rồi nổ dây chuyền.
	_swim_to(w, ships[1], s, 110.0)
	await w._wait(0.3)
	var hp0 := ch.hp
	var hulls := ships.duplicate()
	_strip_coins(hulls)
	_fast_forward(kegs, 2.5)
	var blew: Array = [-1.0, -1.0, -1.0]
	var broke := 0
	var t := 0.0
	var broken := {}
	# Vụ nổ xé thân tàu tới trễ một nhịp sau khi tàu tính là chìm: đợi thấy đủ ba tàu gãy.
	while t < 14.0 and (blew.has(-1.0) or _active(w, q) or broken.size() < 3):
		await w.get_tree().process_frame
		t += w.get_process_delta_time()
		for i in 3:
			if is_instance_valid(hulls[i]) and (hulls[i] as Ship).sinking and (hulls[i] as Ship).has_meta("broken"):
				broken[i] = true
			if float(blew[i]) < 0.0 and (not is_instance_valid(kegs[i]) or (kegs[i] as PowderKeg).exploded):
				blew[i] = t
				if i == 1:
					await w._shot("no_day_chuyen")
	broke = broken.size()
	_ok(not blew.has(-1.0) and float(blew[1]) > float(blew[0]) and float(blew[2]) > float(blew[1]) and float(blew[2]) - float(blew[0]) < 6.0,
		"no_day_chuyen", "%.1f / %.1f / %.1f giây" % [blew[0], blew[1], blew[2]])
	_ok(broke == 3 and _count(ships) == 0, "ca_ba_tau_gay_doi_chim", broke)
	_ok(not _active(w, q) and sab.main_state() == 2, "nhiem_vu_xong")
	var want := int(Sabotage.MAIN.reward) + int(round(float(Sabotage.MAIN.reward) * Sabotage.BONUS))
	_ok(Game.gold - gold0 == want, "thuong_kem_phan_giu_kin", "+%d vàng (mong %d)" % [Game.gold - gold0, want])
	_ok(Game.notoriety <= 0.001, "pha_len_khong_bi_truy_na", Game.notoriety)
	_ok(ch.alive and ch.hp >= hp0 - 0.5, "dung_xa_khong_bi_thuong", "%.0f -> %.0f" % [hp0, ch.hp])
	await w._wait(1.2)
	await w._shot("tau_chim")
	var gone := true
	for bn_v: Variant in boat_nodes:
		gone = gone and (not is_instance_valid(bn_v) or (bn_v as Node).is_queued_for_deletion())
	_ok(gone, "don_xuong_khi_xong")


# ---------- b: bị phát hiện ----------

static func _part_b(w: Node, sab: Sabotage) -> void:
	var ch: PlayerCharacter = w.character
	var q := sab.give_main()
	var s := sab.site(q)
	_park(w, s, 420.0)
	await w._wait(0.6)
	_ok(await _wait_ships(w, sab, q, 3), "ba_tau_hien_ra")
	var ships := _ships(sab, q)
	if _count(ships) < 3:
		return
	_swim_to(w, ships[1], s, 14.0)
	await w._wait(1.0)
	await _wait_crew(w, ships)
	var st := sab.live(q)
	var boats: Array = st.boats
	_ok(boats.size() == 2, "co_xuong_tuan_tra")
	if boats.size() < 2:
		return
	var b: Dictionary = boats[0]
	# 1. Lặn sát xuồng: không thấy.
	var t := 0.0
	var top := 0.0
	while t < 3.0:
		var bp: Vector3 = (b.node as Node3D).global_position + (b.node as Node3D).global_basis.x * 7.0
		ch.enter_water(Vector3(bp.x, Waves.height(bp.x, bp.z) - 4.0, bp.z), 0.0)
		await w._wait(0.25)
		t += 0.25
		top = maxf(top, float(b.meter))
	_ok(ch.underwater and top <= 0.001 and int(st.level) == 0, "lan_thi_xuong_khong_thay", "meter %.2f" % top)
	# 2. Bơi nổi sát xuồng: bị thấy, báo động.
	var gold0 := Game.gold
	t = 0.0
	while t < 6.0 and int(st.level) < 2:
		var bp2: Vector3 = (b.node as Node3D).global_position + (b.node as Node3D).global_basis.x * 7.0
		ch.enter_water(Vector3(bp2.x, Waves.height(bp2.x, bp2.z) - 0.3, bp2.z), 0.0)
		await w._wait(0.25)
		t += 0.25
	_ok(int(st.level) == 2 and bool(q["seen"]), "boi_noi_bi_xuong_thay", "sau %.1f giây" % t)
	await w._wait(0.6)
	var alarmed := true
	for e_v: Variant in ships:
		var e: Ship = e_v
		alarmed = alarmed and e.alarm and e.anchored and not e.has_meta("sab_covert") and (e.get_meta("stations") as Array).size() > Sabotage.WATCH
	_ok(alarmed, "ca_ba_tau_bao_dong", (ships[0] as Ship).alarm)
	var at_post := 0
	for f: Fighter in _alive(ships[1]):
		at_post += 1 if str(f.station.get("kind", "")) in ["helm", "gun", "sail"] else 0
	_ok(at_post >= 5, "thuy_thu_chay_ve_tram_chien_dau", at_post)
	# 3. Xuồng nổ súng vào người bơi nổi.
	for bb: Dictionary in boats:
		bb.shoot_t = 0.0
	var hp0 := ch.hp
	ch.hp = 1000.0
	t = 0.0
	while t < 12.0 and int(b.hits) == 0:
		var bp3: Vector3 = (b.node as Node3D).global_position + (b.node as Node3D).global_basis.x * 9.0
		ch.enter_water(Vector3(bp3.x, Waves.height(bp3.x, bp3.z) - 0.3, bp3.z), 0.0)
		await w._wait(0.5)
		t += 0.5
	# Trúng hay trượt là may rủi (xa thì khó trúng); đã trúng thì phải mất máu.
	_ok(int(b.shots) >= 1 and (int(b.hits) == 0) == (ch.hp >= 1000.0), "xuong_no_sung_vao_nguoi_boi",
		"%d phát, trúng %d, máu -%.0f" % [int(b.shots), int(b.hits), 1000.0 - ch.hp])
	ch.hp = hp0
	# 4. Hết giờ thì nhổ neo.
	st.t = Sabotage.WEIGH_T - 0.5
	await w._wait(1.5)
	var sailing := true
	for e_v: Variant in ships:
		var e: Ship = e_v
		var ai: Node = e.get_meta("ai")
		sailing = sailing and not e.anchored and ai.process_mode != Node.PROCESS_MODE_DISABLED and float(ai.get("aggro")) > 0.0 and not e.has_meta("sab_alarm")
	_ok(sailing and bool(st.weighed), "ba_tau_nho_neo_di_san")
	await w._shot("bao_dong")
	# 5. Bị lộ rồi vẫn làm xong bằng cách đánh chìm; không còn thưởng giữ kín, phá tàu hải quân thì bị truy nã.
	_park(w, s, 420.0)
	_strip_coins(ships)
	for e_v: Variant in ships.duplicate():
		var e: Ship = e_v
		e.take_damage(e.max_hp * 3.0 + 100.0, e.global_position, w.player_ship)
		await w._wait(0.3)
	await w._wait(0.5)
	_ok(not _active(w, q) and sab.main_state() == 2, "danh_chim_ca_ba_van_xong")
	_ok(Game.gold - gold0 == int(Sabotage.MAIN.reward), "bi_lo_mat_thuong_giu_kin", "+%d vàng" % (Game.gold - gold0))
	_ok(Game.notoriety > 0.5, "bi_lo_thi_bi_truy_na", Game.notoriety)
	# 6. Lính trên boong thấy mặt và còn sống đủ lâu thì hô báo động, cả tàu xông tới.
	Game.notoriety = 0.0
	_clear_sea(w)
	await w._wait(0.6)
	var q2: Dictionary = w.quests.make_contract("sabotage", "rua")
	_ok(str(q2.get("kind", "")) == "sabotage", "tao_hop_dong_dao_rua", q2.get("kind", ""))
	if str(q2.get("kind", "")) != "sabotage":
		return
	w.quests.accept(q2)
	var s2 := sab.site(q2)
	_park(w, s2, 420.0)
	await w._wait(0.6)
	_ok(await _wait_ships(w, sab, q2, 3), "ba_tau_hop_dong_hien_ra")
	var ships2 := _ships(sab, q2)
	if _count(ships2) < 3:
		return
	_swim_to(w, ships2[0], s2, 14.0)
	await w._wait(0.8)
	await _wait_crew(w, ships2)
	var e0: Ship = ships2[0]
	var helm: Fighter = null
	for f: Fighter in _alive(e0):
		if str(f.station.get("kind", "")) == "helm":
			helm = f
	_ok(helm != null, "co_nguoi_truc_lai")
	if helm == null:
		return
	# Đứng ngay trước mặt người trực lái (anh ta nhìn về mũi).
	var front := ShipLayout.free_near(e0.prof, e0.obstacles, helm.position + Vector3(0, 0, -3.0))
	ch.enter_ship(e0, front, "deck", 0.0)
	var st2 := sab.live(q2)
	t = 0.0
	while t < 12.0 and int(st2.level) < 2:
		ch.hp = 1000.0
		await w._wait(0.25)
		t += 0.25
	_ok(int(st2.level) == 2 and bool(q2["seen"]), "linh_thay_mat_ho_bao_dong", "sau %.1f giây" % t)
	await w._wait(0.5)
	var after := 0
	for f: Fighter in _alive(e0):
		after += 1 if f.state == "combat" else 0
	_ok(after >= 3, "ca_tau_xong_toi", after)
	await w._shot("linh_xong_toi")
	ch.hp = ch.max_hp


# ---------- c: hợp đồng ngẫu nhiên, lưu / đọc lại giữa chừng, huỷ, kho thuốc nổ ----------

static func _part_c(w: Node, sab: Sabotage) -> void:
	var data: Dictionary = w.quests.data
	# 1. Hợp đồng ngẫu nhiên: cứ sáu cái thì một cái là phá tàu; có trên bảng quán rượu.
	data["seq"] = 5
	var q: Dictionary = w.quests.make_contract()
	_ok(str(q.get("kind", "")) == "sabotage", "hop_dong_thu_sau_la_pha_tau", q.get("kind", ""))
	if str(q.get("kind", "")) != "sabotage":
		return
	var names: Array = q["names"]
	var isl: Island = w.quests.call("_island", str(q["island"]))
	_ok(isl != null and not isl.has_port and names.size() == 3 and names[0] != names[1] and names[1] != names[2] and names[0] != names[2]
		and int(q["reward"]) >= 1500 and str(q["fac"]) == "pirate", "hop_dong_du_truong", "%s · %s · %d vàng" % [q["island"], str(names), int(q["reward"])])
	_ok(str(w.quests.title_of(q)) != "" and str(w.quests.desc_of(q)).contains(str(names[1])), "bang_hop_dong_doc_duoc", w.quests.title_of(q))
	(data["board"] as Array).append(q)
	w.hud.open_contracts("t", data["board"], func(_q: Dictionary) -> void: pass)
	await w._wait(0.3)
	await w._shot("bang_hop_dong")
	w.hud.close_modal()
	w.quests.accept(q)
	_ok(_active(w, q), "nhan_hop_dong")
	w.hud.open_journal(data["active"], func(_q: Dictionary) -> void: pass)
	await w._wait(0.3)
	await w._shot("nhat_ky")
	w.hud.close_modal()
	var s := sab.site(q)
	_ok(bool(s.ok), "tim_duoc_vung_neo")
	_park(w, s, 420.0)
	await w._wait(0.6)
	_ok(await _wait_ships(w, sab, q, 3), "ba_tau_hien_ra")
	var ships := _ships(sab, q)
	if _count(ships) < 3:
		return
	var pos1: Vector3 = (ships[1] as Ship).global_position
	_swim_to(w, ships[0], s, 14.0)
	await w._wait(0.8)
	await _wait_crew(w, ships)
	# 2. Làm từng tàu một: nổ tàu đầu, hai tàu kia cảnh giác nhưng chưa lộ.
	var gold0 := Game.gold
	var k0: PowderKeg = await _plant(w, ships[0])
	_ok(k0 != null, "gai_tau_dau")
	if k0 == null:
		return
	_swim_to(w, ships[2], s, 120.0)
	_strip_coins(ships)
	_fast_forward([k0], 1.0)
	for i in 30:
		if (q["sunk"] as Array).size() >= 1:
			break
		await w._wait(0.25)
	await w._wait(0.6)
	var st := sab.live(q)
	_ok((q["sunk"] as Array).size() == 1 and _active(w, q), "no_mot_tau_ghi_nhan", str(q["sunk"]))
	var wary := int(st.level) == 1 and not bool(q["seen"])
	for i in [1, 2]:
		var e: Ship = ships[i]
		wary = wary and e != null and is_instance_valid(e) and e.alarm and e.anchored
	_ok(wary, "hai_tau_kia_canh_giac_van_neo", "mức %d" % int(st.level))
	# 3. Gài tàu thứ hai rồi lưu / đọc lại giữa chừng (phiên mới: tàu và thùng không còn).
	var k1: PowderKeg = await _plant(w, ships[1])
	await w._wait(0.6)
	_ok(k1 != null and Game.charges == 1 and int(q["lit"]) == 1, "gai_tau_hai", "mang %d, đang cháy %d" % [Game.charges, int(q["lit"])])
	w._enter_sail()
	_clear_sea(w)
	for k_v: Variant in (w.kegs as Array).duplicate():
		if is_instance_valid(k_v):
			(k_v as Node).queue_free()
	(w.kegs as Array).clear()
	await w._wait(0.3)
	sab = _reload(w)
	await w._wait(0.3)
	var q2 := {}
	for a: Dictionary in w.quests.data["active"]:
		if str(a.get("kind", "")) == "sabotage":
			q2 = a
	_ok(not q2.is_empty() and (q2["sunk"] as Array).size() == 1 and not bool(q2["seen"]), "doc_lai_con_nhiem_vu", str(q2.get("sunk", "")))
	if q2.is_empty():
		return
	_ok(Game.charges == 2 and int(q2["lit"]) == 0, "thung_dang_chay_duoc_tra_lai", "mang %d" % Game.charges)
	_park(w, sab.site(q2), 420.0)
	await w._wait(0.6)
	_ok(await _wait_ships(w, sab, q2, 2), "doc_lai_tau_hien_lai")
	var ships2 := _ships(sab, q2)
	var e1: Ship = ships2[1]
	_ok(ships2[0] == null and _count(ships2) == 2, "tau_da_chim_khong_hien_lai", _count(ships2))
	_ok(e1 != null and e1.global_position.distance_to(pos1) < 1.5 and e1.display_name.begins_with(str(names[1])) and not e1.alarm and e1.anchored
		and int(sab.live(q2).level) == 0, "tau_ve_dung_cho_cu_yen_tinh", e1.display_name if e1 != null else "")
	_ok(str(w.quests.title_of(q2)) != "" and not (w.quests.target_of(q2) as Dictionary).is_empty(), "doc_lai_van_co_dich")
	# 4. Làm nốt hai tàu: xong, có thưởng giữ kín.
	var s2 := sab.site(q2)
	_swim_to(w, ships2[1], s2, 14.0)
	await w._wait(0.8)
	await _wait_crew(w, ships2)
	var ka: PowderKeg = await _plant(w, ships2[1])
	var kb: PowderKeg = await _plant(w, ships2[2])
	_ok(ka != null and kb != null and Game.charges == 0, "gai_not_hai_tau")
	if ka == null or kb == null:
		return
	_swim_to(w, ships2[1], s2, 120.0)
	_strip_coins(ships2)
	_fast_forward([ka, kb], 1.0)
	for i in 40:
		if not _active(w, q2):
			break
		await w._wait(0.25)
	var want := int(q2["reward"]) + int(round(float(q2["reward"]) * Sabotage.BONUS))
	_ok(not _active(w, q2) and Game.gold - gold0 == want, "lam_not_nhan_du_thuong", "+%d vàng (mong %d)" % [Game.gold - gold0, want])
	# 5. Tàu mình vào quá gần là lộ; huỷ hợp đồng thì tàu thành tàu thường, xuồng được dọn.
	_clear_sea(w)
	await w._wait(0.5)
	var q3: Dictionary = w.quests.make_contract("sabotage", "rua")
	w.quests.accept(q3)
	var s3 := sab.site(q3)
	_park(w, s3, 420.0)
	await w._wait(0.6)
	await _wait_ships(w, sab, q3, 3)
	var ships3 := _ships(sab, q3).duplicate()
	var st3 := sab.live(q3)
	await w._wait(1.0)
	_ok(_count(ships3) == 3 and int(st3.level) == 0, "neo_xa_chua_lo", "mức %d" % int(st3.level))
	_park(w, s3, Sabotage.SHIP_SEE_NIGHT * 1.4)
	await w._wait(0.8)
	_ok(int(st3.level) == 0 and bool(st3.warned), "lai_gan_duoc_nhac_truoc")
	# Rời bánh lái ra mạn tàu mình để nhảy xuống bơi: thuỷ thủ không được tự nã pháo vào vụng còn đang yên.
	var ps: Ship = w.player_ship
	ps.rotation.y = float(s3.yaw)       # quay mạn về phía vụng: có thù trong tầm là bắn được ngay
	Crew.hire(999, ps.crew_max)
	w.on_crew_hired()
	w._enter_deck(ShipLayout.wheel_stand(ps.prof) + Vector3(0.8, 0, 0), 0.0)
	var fired0 := int(w._last_fire_ms)
	await w._wait(12.0)
	_ok(int(w._last_fire_ms) == fired0 and int(st3.level) == 0 and w._mate_foe == null, "dung_tren_boong_thuy_thu_khong_tu_ban", "mức %d" % int(st3.level))
	ps.anchored = false                 # quên thả neo: người lái cũng không được tự đưa tàu vào đánh
	await w._wait(2.5)
	_ok(w._mate_foe == null and int(st3.level) == 0, "nguoi_lai_khong_tu_dua_tau_vao_danh")
	_park(w, s3, Sabotage.SHIP_SEE_NIGHT - 30.0)
	await w._wait(0.8)
	_ok(int(st3.level) == 2 and bool(q3["seen"]), "tau_minh_vao_gan_la_lo", "mức %d" % int(st3.level))
	_park(w, s3, 420.0)
	w.quests.abandon(q3)
	await w._wait(0.6)
	var freed := true
	for e_v: Variant in ships3:
		var e: Ship = e_v
		freed = freed and is_instance_valid(e) and not e.has_meta("sab") and not e.has_meta("sab_alarm") and not e.anchored \
			and (e.get_meta("ai") as Node).process_mode != Node.PROCESS_MODE_DISABLED
	_ok(not _active(w, q3) and freed, "huy_thi_tau_thanh_tau_thuong")
	# 6. Kho thuốc nổ của tàu (Ammo "keg"): mua ở cảng, lên tàu mình là tự lấy cho đủ số mang theo.
	_clear_sea(w)
	Game.ammo["keg"] = 0
	Game.gold = 1000
	Game.charges = 1
	var got := Ammo.buy("keg", 2)
	_ok(got == 2 and Game.gold == 1000 - 2 * PowderKeg.PRICE and int(Ammo.INFO.keg.price) == PowderKeg.PRICE, "mua_thung_du_tru", "mua %d, còn %d vàng" % [got, Game.gold])
	w._enter_sail()
	await w._wait(0.8)
	_ok(Game.charges == PowderKeg.MAX and Ammo.count("keg") == 0, "len_tau_tu_lay_thung", "mang %d, kho %d" % [Game.charges, Ammo.count("keg")])


# ---------- Chụp ảnh ----------

static func _part_anh(w: Node, sab: Sabotage) -> void:
	var q := sab.give_main()
	var s := sab.site(q)
	w.daynight.call("set_hour", 18.3)
	_park(w, s, 420.0)
	await w._wait(0.6)
	await _wait_ships(w, sab, q, 3)
	var ships := _ships(sab, q)
	_swim_to(w, ships[1], s, 45.0)
	await w._wait(1.0)
	await _wait_crew(w, ships)
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 4000.0
	w.add_child(cam)
	var c: Vector3 = s.c
	cam.global_position = c + (s.dir as Vector3) * 125.0 + (s.along as Vector3) * 60.0 + Vector3(0, 28, 0)
	cam.look_at(c + Vector3(0, 7, 0))
	cam.current = true
	await w._wait(0.6)
	cam.current = true
	await w._shot("vung_chang_vang")
	var bn: Node3D = (sab.live(q).boats as Array)[0].node
	for v: Array in [["xuong_ngang", Vector3(5.2, 2.4, 0.6)], ["xuong_mui", Vector3(2.6, 2.0, -6.0)]]:
		cam.reparent(bn)
		cam.position = v[1]
		cam.look_at(bn.global_position + Vector3(0, 0.7, 0))
		cam.current = true
		await w._wait(0.5)
		await w._shot(str(v[0]))
	cam.reparent(w)
	w.daynight.call("set_hour", 23.0)
	cam.global_position = c + (s.dir as Vector3) * 125.0 + (s.along as Vector3) * 60.0 + Vector3(0, 28, 0)
	cam.look_at(c + Vector3(0, 7, 0))
	cam.current = true
	await w._wait(1.5)
	await w._shot("vung_dem")
