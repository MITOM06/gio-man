extends RefCounted
## GM_SCENE=hoply (AF6): các chỗ chưa hợp lý đã sửa, mỗi chỗ một bước kiểm. GM_PART (trống = tất cả, ngăn bằng dấu phẩy):
##   xuong = báo động: xuồng tuần tra đuổi theo người bơi, giữ cự ly mà bắn, không lấn thân tàu / bãi cạn; người trên
##           xuồng trúng đạn được, bị kéo xuống nước được, chết thì rơi khỏi xuồng; đạn pháo trúng thì xuồng vỡ.
##   ngoi  = báo động khi ngòi đang cháy: một lính chạy tới dập; hạ hắn thì ngòi cháy tiếp; dập rồi thì châm lại được.
##   vach  = lính không nhìn / bắn xuyên vách khoang, xuyên sàn; đạn người chơi cũng vậy.
##   phetich = bấm Esc khi đang đọc bia vẫn được thưởng; bấm F liên tiếp tượng vẫn dừng đúng hướng.
##   khac  = hợp đồng do thám luôn có tháp để leo; hạ lính ở xa không tự có vàng / băng vải; tàu tuần tra không truy
##           mình thì không cản đi nhanh.
##   duong = người trên chín tàu đi giữa mọi trạm / chỗ sinh hoạt, không ai bị nhấc xuyên đồ vì kẹt lối.
## In từng mục "HOPLY <tên> ok=..." rồi "HOPLY OK" / "HOPLY FAIL [...]".

static var bad: Array = []


static func _ok(c: bool, tag: String, info: Variant = "") -> void:
	print("HOPLY ", tag, " ok=", c, ("  (" + str(info) + ")") if str(info) != "" else "")
	if not c:
		bad.append(tag)


static func run(w: Node) -> void:
	bad = []
	w._general_t = 1e9
	w._spawn_t = 1e9
	Game.notoriety = 0.0
	var want := OS.get_environment("GM_PART")
	for part: String in ["phetich", "khac", "vach", "xuong", "ngoi", "duong"]:
		if want != "" and not want.split(",").has(part):
			continue
		match part:
			"phetich":
				await _phetich(w)
			"khac":
				_khac(w)
				_ngam(w)
			"vach":
				await _vach(w)
			"xuong":
				await _xuong(w)
			"ngoi":
				await _ngoi(w)
			"duong":
				await _duong(w)
	print("HOPLY OK" if bad.is_empty() else "HOPLY FAIL %s" % str(bad))


# ---------- Vụng neo của nhiệm vụ phá tàu (dùng lại đồ của tools/sabotage_test.gd) ----------

static func _cove(w: Node) -> Dictionary:
	var kit: GDScript = load("res://tools/sabotage_test.gd")
	if w.weather != null:
		w.weather.call("set_state", "clear", true)
	if w.daynight != null:
		w.daynight.call("set_hour", 15.0)
	kit.call("_clear_sea", w)
	Game.charges = PowderKeg.MAX
	var sab: Sabotage = w.quests.get("sab")
	for old: Dictionary in sab._quests():
		sab.drop(old)
		(w.quests.data["active"] as Array).erase(old)
	var q := sab.give_main()
	var s := sab.site(q)
	kit.call("_park", w, s, 420.0)
	await w._wait(0.6)
	await kit.call("_wait_ships", w, sab, q, 3)
	var ships: Array = sab.live(q).ships
	kit.call("_swim_to", w, ships[1], s, 60.0)
	await w._wait(1.0)
	await kit.call("_wait_crew", w, ships)
	return {"kit": kit, "sab": sab, "q": q, "s": s, "st": sab.live(q), "ships": ships}


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _xuong(w: Node) -> void:
	var o := await _cove(w)
	var sab: Sabotage = o.sab
	var st: Dictionary = o.st
	var ships: Array = o.ships
	var ch: PlayerCharacter = w.character
	var s: Dictionary = o.s
	_ok((st.boats as Array).size() == 2, "co_hai_xuong")
	if (st.boats as Array).size() < 2:
		return
	# Người chơi nổi yên một chỗ ngoài khơi vụng, cách vòng tuần chừng 45 m.
	var at: Vector3 = (s.c as Vector3) + (s.dir as Vector3) * 85.0
	sab._raise(o.q, st, 2, "")
	var b: Dictionary = st.boats[0]
	var start := []
	for bb: Dictionary in st.boats:
		start.append(_flat((bb.node as Node3D).global_position, at))
	var t := 0.0
	var clip := 0.0
	var last := {}
	var jump := 0.0
	while t < 60.0:
		ch.hp = 1000.0
		if _flat(ch.global_position, at) > 2.0 or ch.level != "swim":
			ch.enter_water(Vector3(at.x, Waves.height(at.x, at.z) - 0.3, at.z), 0.0)
		st.t = 0.0                       # chưa cho tàu nhổ neo: xét riêng xuồng
		await w.get_tree().process_frame
		t += w.get_process_delta_time()
		for bb: Dictionary in st.boats:
			var p: Vector3 = (bb.node as Node3D).global_position
			for e_v: Variant in ships:
				var e: Ship = e_v
				var l := e.to_local(p)
				clip = maxf(clip, minf(e.half_beam + 1.0 - absf(l.x), e.half_len + 1.0 - absf(l.z)))
			if last.has(bb.k if bb.has("k") else 0):
				jump = maxf(jump, _flat(p, last[bb.k if bb.has("k") else 0]))
			if bb.has("k"):
				last[bb.k] = p
	var ends := []
	for bb: Dictionary in st.boats:
		ends.append(_flat((bb.node as Node3D).global_position, at))
	_ok(float(ends.min()) < 22.0 and float(ends.min()) > 8.0 and float(ends.max()) < 60.0, "xuong_duoi_theo_nguoi_boi",
		"cách %s -> %s m" % [start.map(func(v: float) -> int: return int(v)), ends.map(func(v: float) -> int: return int(v))])
	_ok(clip <= 0.0 and jump < 0.6, "xuong_khong_lan_than_tau_khong_nhay", "lấn %.2f nhảy %.2f m/khung" % [clip, jump])
	_ok(int(st.boats[0].shots) + int(st.boats[1].shots) >= 2, "xuong_giu_cu_ly_ma_ban", int(st.boats[0].shots) + int(st.boats[1].shots))
	await w._shot("xuong_ban")
	# Lặn mất dấu lâu thì chèo về vòng tuần.
	var men: Array = b.get("men", [])
	_ok(men.size() == 3, "nguoi_tren_xuong_la_linh_that", men.size())
	if men.size() < 3:
		return
	_ok(men.all(func(m: Variant) -> bool: return (m as Node3D).position.length() < 4.0), "nguoi_van_ngoi_tren_xuong", men.map(func(m: Variant) -> Vector3: return (m as Node3D).position))
	# Bắn trúng tay chèo: hạ được, rơi khỏi xuồng.
	var node: Node3D = b.node
	var rower: Fighter = men[0]
	var aim := rower.global_transform * Vector3(0, 1.05, 0)
	var from := aim + node.global_basis.x * 12.0 + Vector3(0, 6.0, 0)
	for i in 3:
		if rower.alive:
			w.player_shot(from, (rower.global_transform * Vector3(0, 1.05, 0) - from).normalized(), 70.0)
	_ok(not rower.alive, "ban_trung_nguoi_tren_xuong", rower.hp)
	await w._wait(1.6)
	var l2 := node.to_local(rower.global_position) if is_instance_valid(rower) else Vector3.ZERO
	_ok(is_instance_valid(rower) and absf(l2.x) > Whaleboat.BEAM * Sabotage.BOAT_SC.x + 0.4 and rower.global_position.y < Waves.height(rower.global_position.x, rower.global_position.z) + 0.1,
		"chet_thi_roi_xuong_bien", l2)
	await w._shot("roi_xuong")
	# Bơi sát be xuồng thì kéo được người ngồi trên xuồng xuống.
	var gun: Fighter = men[2]
	var side := node.global_transform * Vector3(1.4, 0, gun.position.z)
	ch.enter_water(Vector3(side.x, Waves.height(side.x, side.z) - 0.3, side.z), 0.0)
	await w._wait(0.15)
	w._update_foot()
	_ok(str((w._foot_opt as Dictionary).get("type", "")) == "boat_pull", "boi_sat_thi_keo_duoc", (w._foot_opt as Dictionary).get("text", ""))
	w._stealth_target = null
	w._interact()
	_ok(not gun.alive, "keo_linh_sung_xuong_nuoc")
	# Hết người bắn thì xuồng chèo ra xa.
	var d0 := _flat(node.global_position, ch.global_position)
	await w._wait(12.0)
	_ok(_flat(node.global_position, ch.global_position) > d0 + 6.0, "het_nguoi_ban_thi_xuong_chay", "%.0f -> %.0f m" % [d0, _flat(node.global_position, ch.global_position)])
	# Đạn pháo trúng xuồng kia: vỡ, chìm, không ai còn ngồi trên đó.
	var b2: Dictionary = st.boats[1]
	var ball: Node3D = (load("res://scripts/cannonball.gd") as GDScript).new()
	ball.set("shooter", w.player_ship)
	w.add_child(ball)
	var bp: Vector3 = (b2.node as Node3D).global_position
	# Bắn chúi từ tầm cao boong tàu: bay là là mặt nước thì gặp ngọn sóng là đạn rơi trước khi tới xuồng.
	ball.global_position = bp + Vector3(14.0, 9.0, 0)
	ball.set("vel", (Vector3(0, 0.4, 0) - Vector3(14.0, 9.0, 0)).normalized() * 90.0)
	await w._wait(1.0)
	var left := 0
	for f_v: Variant in b2.men:
		left += 1 if is_instance_valid(f_v) and (f_v as Fighter).alive else 0
	_ok(bool(b2.sunk) and left == 0, "dan_phao_trung_thi_xuong_vo", left)
	await w._shot("xuong_vo")
	# Tàu mình vào gần: xuồng áp tới bắn, thuỷ thủ mình ra lan can bắn trả.
	o.kit.call("_park", w, s, 150.0)
	b["sunk"] = false
	sab._free_boats(st)
	await w._wait(1.0)
	var hits0 := Fighter.musket_shots
	t = 0.0
	while t < 40.0 and (Fighter.musket_shots == hits0 or int(st.boats[0].shots) + int(st.boats[1].shots) == 0):
		st.t = 0.0
		await w._wait(0.5)
		t += 0.5
	_ok(Fighter.musket_shots > hits0, "thuy_thu_minh_ban_tra_xuong", "sau %.0f giây" % t)
	_ok(int(st.boats[0].shots) + int(st.boats[1].shots) > 0, "xuong_ban_tau_minh", int(st.boats[0].shots) + int(st.boats[1].shots))
	await w._shot("xuong_vay_tau")


static func _ngoi(w: Node) -> void:
	var o := await _cove(w)
	var sab: Sabotage = o.sab
	var st: Dictionary = o.st
	var e: Ship = o.ships[1]
	var ch: PlayerCharacter = w.character
	var k: PowderKeg = await o.kit.call("_plant", w, e)
	_ok(k != null, "gai_duoc_thung")
	if k == null:
		return
	k.fuse = 1000.0
	var had := Game.charges
	# Rút lên bờ xa xa cho lính không đuổi theo mình, rồi báo động.
	for c_v: Variant in e.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).alive:
			(c_v as Fighter).wake()
			(c_v as Fighter)._stagger = 0.0
	o.kit.call("_swim_to", w, e, o.s, 70.0)
	ch.hp = 1e6
	await w._wait(0.4)
	sab._raise(o.q, st, 2, "")
	var who: Fighter = null
	var t := 0.0
	while t < 45.0 and who == null:
		st.t = 0.0
		ch.hp = 1e6
		await w._wait(0.25)
		t += 0.25
		for c_v: Variant in e.crew:
			if is_instance_valid(c_v) and (c_v as Fighter).alive and (c_v as Fighter).dc != null and str((c_v as Fighter).dc.get("type", "")) == "fuse":
				who = c_v
	_ok(who != null, "co_linh_chay_toi_dap_ngoi", "sau %.0f giây" % t)
	if who == null:
		return
	# Hạ người đó giữa đường: ngòi vẫn cháy, một lúc sau người khác tới.
	who.hurt(9999.0, ch, "stealth")
	await w._wait(3.0)
	_ok(not k.out and k.time_left() > 0.0, "ha_nguoi_do_thi_ngoi_chay_tiep")
	var snaps := Fighter.route_snaps
	t = 0.0
	var at := INF
	while t < 90.0 and not k.out:
		st.t = 0.0
		ch.hp = 1e6
		await w._wait(0.25)
		t += 0.25
		for one: Dictionary in st.kegs:
			if is_instance_valid(one.get("man")) and float(one.get("work", 0.0)) > 0.5:
				at = Vector2((one.man as Fighter).position.x - k.position.x, (one.man as Fighter).position.z - k.position.z).length()
	_ok(k.out and at < 1.5 and at > 0.4, "nguoi_khac_toi_tan_noi_dap", "sau %.0f giây, đứng cách %.2f m, nhấc %d" % [t, at, Fighter.route_snaps - snaps])
	var tl := k.t
	await w._wait(1.0)
	_ok(int(o.q.lit) == 1 and int(st.get("burn", -1)) == 0 and Game.charges == had, "dap_roi_thung_van_con_do", "%d %s %d" % [int(o.q.lit), st.get("burn"), Game.charges])
	_ok(k.t == tl and not k.exploded, "ngoi_tat_han")
	# Quay lại châm lại, không tốn thùng.
	for c_v: Variant in e.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).alive:
			(c_v as Fighter).fall_asleep(1e9)
	ch.enter_ship(e, k.position + Vector3(-signf(k.position.x) * 0.9, 0, 0), "hold", 0.0)
	await w._wait(0.3)
	w._stealth_target = null
	w._update_foot()
	_ok(str((w._foot_opt as Dictionary).get("type", "")) == "relight", "co_loi_nhac_cham_lai", (w._foot_opt as Dictionary).get("text", ""))
	w._stealth_target = null
	w._interact()
	await w._wait(0.5)
	_ok(not k.out and k.time_left() > 30.0 and Game.charges == had, "cham_lai_ngoi", k.time_left())


# ---------- phetich: phế tích (scripts/ruins.gd) ----------

static func _phetich(w: Node) -> void:
	var ru: Node = w.ruins
	var ids: Array = Ruins.ORDER
	# Đã đọc hai bia, đọc bia thứ ba rồi bấm Esc giữa chừng.
	Game.map_spot = {"x": 0.0, "z": 0.0, "isl": ""}
	for i in 2:
		ru._flag(str(ids[i]), "stele")
	Game.gold = 0
	w.hud.modal = ""
	ru._read(str(ids[2]))
	_ok(w.hud.modal == "dialogue", "doc_bia_hien_hoi_thoai", w.hud.modal)
	w.hud.close_modal()
	_ok(Game.gold == Ruins.MAP_FALLBACK, "doc_bia_bam_esc_van_co_thuong", Game.gold)
	ru._read(str(ids[2]))
	w.hud.close_modal()
	_ok(Game.gold == Ruins.MAP_FALLBACK, "doc_lai_khong_thuong_hai_lan", Game.gold)
	Game.map_spot = {}
	# Bấm F ba lần thật nhanh vào một tượng.
	var id := "den_ba_khoi"
	ru.set_process(false)
	if not ru.is_live(id):
		ru._build(id)
	var k: int = ru.item_index(id, "statue", 1)
	var it: Dictionary = ru._live[id]["items"][k]
	var pv: Node3D = it["node"]
	var y0 := pv.rotation.y
	for i in 3:
		ru._turn_statue(id, it)
		await w._wait(0.15)
	await w._wait(1.0)
	_ok(absf(angle_difference(pv.rotation.y, y0 + PI * 1.5)) < 0.02, "tuong_dung_dung_huong", "%.0f°" % rad_to_deg(angle_difference(y0, pv.rotation.y)))
	ru.set_process(true)


# ---------- Mấy lỗi nhỏ ----------

static func _khac(w: Node) -> void:
	var seen0: Array = Game.viewpoints.duplicate()
	for isl: Island in w.islands:
		if not Game.viewpoints.has(str(isl.def["id"])):
			Game.viewpoints.append(str(isl.def["id"]))
	var none := 0
	for i in 60:
		var q: Dictionary = w.quests.make_contract("scout")
		var isl2: Island = w.quests.call("_island", str(q["island"]))
		none += 1 if (isl2.get("towers") as Array).is_empty() else 0
	Game.viewpoints = seen0
	_ok(none == 0, "do_tham_luon_co_thap", "%d/60 hợp đồng ở đảo không có tháp" % none)
	# Lính chết cách 300 m (nổ tàu, thuỷ thủ mình hạ): không có vàng, băng vải bay về túi.
	var at: Vector3 = w.focus_position()
	var got := []
	for off: float in [300.0, 5.0]:
		var f := Fighter.spawn(w, w, at + Vector3(off, 0, 0), "enemy", "sailor")
		f.loot = 30
		Game.kit["bang"] = 0
		w._coin_buf = 0
		var act: bool = w.character.active
		w.character.active = true
		var bang := 0
		for i in 40:
			w.on_fighter_died(f, "sword")
			bang = maxi(bang, Gadgets.count("bang"))
		w.character.active = act
		got.append([w._coin_buf, bang])
		w._coin_buf = 0
		(w.combatants as Array).erase(f)
		f.free()
	_ok(int(got[0][0]) == 0 and int(got[0][1]) == 0 and int(got[1][0]) > 0 and int(got[1][1]) > 0, "linh_chet_xa_khong_tu_nhat_do", got)
	# Tàu tuần tra ở gần.
	for e_v: Variant in (w.enemies as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	(w.enemies as Array).clear()
	var e := _new_ship(w, "navy")
	Game.notoriety = 0.0
	var calm: bool = w._hostiles_near(1e6)
	Game.notoriety = 1.0
	var hunted: bool = w._hostiles_near(1e6)
	Game.notoriety = 0.0
	_ok(e != null and not calm and hunted, "tau_tuan_tra_khong_truy_thi_van_di_nhanh_duoc", "%s %s" % [calm, hunted])


## Pháo cối / pháo đuôi tự ngắm: chọn địch, không chọn tàu buôn đi ngang dù gần hơn.
static func _ngam(w: Node) -> void:
	for e_v: Variant in (w.enemies as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	(w.enemies as Array).clear()
	Game.notoriety = 0.0
	var m := _new_ship(w, "merchant")
	for e_v: Variant in (w.enemies as Array).duplicate():      # tàu hộ tống đi kèm tàu buôn
		if e_v != m:
			(w.enemies as Array).erase(e_v)
			(e_v as Node).queue_free()
	var me: Ship = w.player_ship
	m.global_position = me.global_position + me.right() * 100.0
	var alone: Ship = w._nearest_hostile(520.0)
	var pi := _new_ship(w, "pirate")
	pi.global_position = me.global_position + me.right() * -300.0
	_ok(alone == null and w._nearest_hostile(520.0) == pi, "phao_tu_ngam_chi_chon_dich", "%s %s" % [alone, w._nearest_hostile(520.0)])
	w.in_combat = true
	w._update_sail(0.016)
	var line: String = str(w.hud._prompt.get("text"))
	_ok(not line.contains(w.tr("[Space] giữ để nấp tránh đạn  ·  [Z] ống nhòm  ·  [B] thùng thuốc nổ")), "trong_tran_khong_nam_li_dong_nhac_phim", line)
	w.in_combat = false


static func _new_ship(w: Node, fac: String) -> Ship:
	for i in 30:
		var e: Ship = w._spawn_enemy(true, fac)
		if e != null:
			return e
	return null


static func _vach(w: Node) -> void:
	for e_v: Variant in (w.enemies as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	(w.enemies as Array).clear()
	var ch: PlayerCharacter = w.character
	w.spawn_tier = 5
	var e := _new_ship(w, "pirate")
	w.spawn_tier = -1
	e.process_mode = Node.PROCESS_MODE_DISABLED
	var p := e.prof
	# Hai chỗ hai bên một vách, lệch hẳn khỏi khung cửa.
	var a := Vector3.INF
	var b := Vector3.INF
	for wl: Dictionary in ShipLayout.walls(p):
		var lv := int(wl.level)
		if lv < 1:
			continue
		var x := ShipLayout.hold_half_width(p, float(wl.z), lv) - 0.5
		if x > float(wl.door) + 0.3:
			a = Vector3(x, ShipLayout.level_y(p, lv), float(wl.z) + 2.5)
			b = Vector3(x, ShipLayout.level_y(p, lv), float(wl.z) - 2.5)
			break
	_ok(a != Vector3.INF, "co_vach_de_thu", e.spec.get("id", ""))
	if a == Vector3.INF:
		return
	ch.set_active(true)
	w.mode = 1
	ch.enter_ship(e, a, "hold", PI)
	var f := Fighter.spawn(w, e.visual, b, "enemy", "sailor", e)
	f.process_mode = Node.PROCESS_MODE_DISABLED
	f.rotation.y = 0.0       # nhìn về +Z: thẳng phía người chơi
	await w._wait(0.2)
	ch.local = a
	f.position = b
	var through := f._sense_player(ch)
	f.hp = 1000.0
	var eye: Vector3 = e.visual.to_global(a + Vector3(0, 1.3, 2.0))
	w.player_shot(eye, (f.global_transform * Vector3(0, 1.05, 0) - eye).normalized(), 50.0)
	var hp_wall := f.hp
	f.position = Vector3(a.x, a.y, a.z + 3.0)       # cùng buồng, trước mặt
	f.rotation.y = PI
	var near := f._sense_player(ch)
	var eye2: Vector3 = e.visual.to_global(a + Vector3(0, 1.3, -2.0))
	w.player_shot(eye2, (f.global_transform * Vector3(0, 1.05, 0) - eye2).normalized(), 50.0)
	_ok(through == 0.0 and near > 0.0, "linh_khong_nhin_xuyen_vach", "%.2f %.2f" % [through, near])
	_ok(hp_wall == 1000.0 and f.hp < 1000.0, "dan_khong_xuyen_vach", "%.0f %.0f" % [hp_wall, f.hp])
	# Từ ngoài biển bắn vào người dưới hầm.
	w._enter_sail()
	ch.set_active(false)
	var hp1 := f.hp
	var out: Vector3 = e.global_position + e.global_basis.x * 40.0 + Vector3(0, 3, 0)
	w.player_shot(out, (f.global_transform * Vector3(0, 1.05, 0) - out).normalized(), 50.0)
	_ok(f.hp == hp1, "dan_khong_xuyen_vo_tau", "%.0f %.0f" % [hp1, f.hp])
	(w.combatants as Array).erase(f)
	f.queue_free()


# ---------- duong: đi lại trên tàu ----------

## Cho một người đi (đúng Fighter._follow_route, bước 1/30 giây) giữa mọi cặp trạm / chỗ sinh hoạt; đếm số lần bị nhấc.
static func _duong(w: Node) -> void:
	var only := OS.get_environment("GM_SHIP")
	var mine: Ship = w.player_ship
	w.process_mode = Node.PROCESS_MODE_DISABLED
	if ResourceLoader.exists("res://scripts/deck_search.gd"):
		(load("res://scripts/deck_search.gd") as GDScript).set("free_run", true)
	var total := 0
	var pairs := 0
	for spec: Dictionary in Game.SHIPS:
		if only != "" and only != str(spec.id):
			continue
		var s := Ship.new()
		w.add_child(s)
		s.setup(spec, "player")
		s.global_position = Vector3(0, 0, -9000)
		s.process_mode = Node.PROCESS_MODE_DISABLED
		w.player_ship = s          # người phe mình trên tàu mình: được đi qua thang miệng hầm
		var pts: Array = []
		for st: Dictionary in Crew.stations(s):
			if str(st.kind) != "top":
				pts.append(st.pos)
		for sp: Dictionary in Crew.activity_spots(s):
			pts.append(sp.pos)
		var f := Fighter.spawn(w, s.visual, pts[0], "crew", "sailor", s)
		(w.combatants as Array).erase(f)
		f.process_mode = Node.PROCESS_MODE_DISABLED
		f.job = "station"
		var snaps := 0
		var n := 0
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for k in 260:
			var a: Vector3 = pts[rng.randi() % pts.size()]
			var b: Vector3 = pts[rng.randi() % pts.size()]
			if ShipLayout.deck_of(s.prof, a) != 0 and ShipLayout.deck_of(s.prof, b) != 0 and k % 3 != 0:
				continue
			n += 1
			f.position = a
			f.route = Crew.route(s.prof, a, b)
			f._route_goal = Vector3.INF
			f._around_goal = Vector3.INF
			var before := Fighter.route_snaps
			var t := 0.0
			while not f.route.is_empty() and t < 120.0:
				f._follow_route(1.0 / 30.0)
				t += 1.0 / 30.0
			if Fighter.route_snaps > before or t >= 120.0:
				snaps += Fighter.route_snaps - before + (1 if t >= 120.0 else 0)
				print("  KET %s %s -> %s  (%.0f s)" % [spec.id, a, b, t])   # no-tr
			if k % 20 == 0:
				await w.get_tree().process_frame
		_ok(snaps == 0, "duong_" + str(spec.id), "%d lần kẹt / %d lượt đi" % [snaps, n])
		total += snaps
		pairs += n
		w.player_ship = mine
		f.queue_free()
		s.queue_free()
	if ResourceLoader.exists("res://scripts/deck_search.gd"):
		(load("res://scripts/deck_search.gd") as GDScript).set("free_run", false)
	w.process_mode = Node.PROCESS_MODE_INHERIT
	print("HOPLY duong tổng ", total, " / ", pairs)   # no-tr
