extends RefCounted
## GM_SCENE=ammo (AB1: kho đạn của tàu người chơi). In "AMMO OK" / "AMMO FAIL [...]".
## Bắn trừ đúng số nòng, hết loại nào không bắn được loại đó, tự chuyển loại, mua ở cảng, cảng cho đạn khi túi rỗng,
## save cũ được cấp kho, lưu / đọc lại giữ số đạn, tàu địch không bị giới hạn.


static func run(w: Node) -> void:
	var bad: Array = []
	var ok := func(c: bool, tag: String, info: Variant) -> void:
		print("AMMO ", tag, " ok=", c, " ", info)
		if not c:
			bad.append(tag)
	var set_stock := func(d: Dictionary) -> void:
		for kind: String in Ammo.ORDER:
			Game.ammo[kind] = int(d.get(kind, 0))
	var set_gold := func(g: int) -> void:
		Game.add_gold(g - Game.gold)
	var new_balls := func(old: Array, splash: bool) -> int:
		return w.get_children().filter(func(c: Node) -> bool:
			return not old.has(c) and c.get("splash_radius") != null and (float(c.get("splash_radius")) > 0.0) == splash).size()

	await w._b2_reset("thuyen_chai")
	var s: Ship = w.player_ship
	var n: int = s.gun_side.size()
	var load_all := func() -> void:
		for side in 2:
			for i in n:
				s.gun_loaded[side][i] = true
				s.gun_broken[side][i] = false
		s._pending.clear()
	w._force_alarm = true
	w._update_alarm()
	w._mate_hold_fire = true
	Game.upgrades["phao"] = 1
	await w._wait(1.0)

	# --- Kho ban đầu (chơi mới): đầy đạn tròn, sức chứa theo cỡ tàu ---
	Game.ammo = {}
	ok.call(Ammo.count("round") == Ammo.cap("round") and Ammo.cap("round") == 100 + 45 * n * 2 and Ammo.count("chain") > 0, "kho_ban_dau", Game.ammo)
	var small := Ammo.cap("round")
	Game.current = "long_vuong"
	var big := Ammo.cap("round")
	Game.current = "thuyen_chai"
	ok.call(big > small * 3, "suc_chua_theo_co_tau", [small, big])
	ok.call(s.get("ammo_limited") == true, "tau_minh_co_gioi_han", "")

	# --- Bắn trừ đúng số nòng ---
	load_all.call()
	var before := Ammo.count("round")
	var fired: bool = s.fire(1, null)
	ok.call(fired and s._pending.size() == n and Ammo.count("round") == before - n, "ban_tru_dung_so_nong", [before, Ammo.count("round"), n])
	await w._wait(0.3)
	await w._shot("helm")      # GM_SHOT: dòng số đạn lúc cầm lái đang chiến đấu
	load_all.call()
	before = Ammo.count("round")
	ok.call(s.fire_gun(0, 0, 0.0, 0.05) and Ammo.count("round") == before - 1, "khau_dang_dung_tru_mot_vien", [before, Ammo.count("round")])

	# --- Kho còn ít hơn số khẩu: chỉ nổ chừng đó, khẩu còn lại vẫn nạp sẵn ---
	set_stock.call({"round": 1})
	load_all.call()
	s.fire(1, null)
	ok.call(s._pending.size() == 1 and Ammo.count("round") == 0 and s.guns_ready(1).x == n - 1, "kho_con_it_chi_ban_chung_do", [s._pending.size(), Ammo.count("round"), s.guns_ready(1)])

	# --- Hết đạn: không bắn được ---
	load_all.call()
	ok.call(not s.can_fire(1) and not s.fire(1, null) and s._pending.is_empty(), "het_dan_khong_ban_duoc", s._pending.size())
	load_all.call()
	w._player_fire(1)
	ok.call(s._pending.is_empty() and s.guns_ready(1).x == n, "het_dan_bam_ban_khong_no", s._pending.size())
	load_all.call()
	ok.call(not s.fire_gun(1, 0, 0.0, 0.05) and s._pending.is_empty(), "het_dan_khau_dang_dung_khong_ban", "")

	# --- Hết đạn tròn mà còn loại khác: tự chuyển, có đạn tròn lại thì về đạn tròn ---
	set_stock.call({"round": 0, "chain": 0, "heavy": 5})
	s.ammo = "round"
	await w._wait(0.25)
	ok.call(s.ammo == "heavy", "het_dan_tron_tu_chuyen_dan_nang", s.ammo)
	load_all.call()
	s.ammo = "heavy"
	s.fire(1, null)
	ok.call(Ammo.count("heavy") == 5 - n and s._pending.size() == n and str((s._pending[0] as Dictionary).ammo) == "heavy", "ban_dan_nang_tru_dan_nang", Ammo.count("heavy"))
	Game.ammo["round"] = 30
	await w._wait(0.25)
	ok.call(s.ammo == "round", "co_dan_tron_lai_thi_ve_dan_tron", s.ammo)
	# Chưa mở khoá đạn nặng thì không tự chuyển sang nó.
	Game.upgrades.erase("phao")
	set_stock.call({"round": 0, "heavy": 5})
	s.ammo = "round"
	await w._wait(0.25)
	load_all.call()
	ok.call(s.ammo == "round" and not s.can_fire(1), "chua_mo_khoa_khong_tu_chuyen", s.ammo)
	Game.upgrades["phao"] = 1

	# --- Phím X bỏ qua loại đã hết ---
	set_stock.call({"round": 10, "chain": 0, "heavy": 5})
	s.ammo = "round"
	w.cycle_ammo()
	var c1: String = s.ammo
	w.cycle_ammo()
	ok.call(c1 == "heavy" and s.ammo == "round", "doi_dan_bo_qua_loai_het", [c1, s.ammo])

	# --- Súng mũi dùng đạn tròn ---
	set_stock.call({"round": 5})
	s.chase_reload = 0.0
	s._pending.clear()
	var ch_ok: bool = s.fire_chase(null)
	ok.call(ch_ok and Ammo.count("round") == 3, "sung_mui_tru_dan_tron", Ammo.count("round"))
	set_stock.call({"round": 0})
	s.chase_reload = 0.0
	s._pending.clear()
	ok.call(not s.fire_chase(null) and s._pending.is_empty() and s.chase_reload <= 0.0, "het_dan_tron_sung_mui_im", "")

	# --- Pháo cối dùng đạn cối ---
	Game.upgrades["coi"] = 1
	set_stock.call({"round": 50, "bomb": 3})
	var tgt := s.global_position + s.right() * 200.0
	s.mortar_reload = 0.0
	var old := w.get_children()
	var m1: bool = s.fire_mortar(tgt, 2)
	ok.call(m1 and Ammo.count("bomb") == 1 and new_balls.call(old, true) == 2, "phao_coi_tru_dan_coi", Ammo.count("bomb"))
	s.mortar_reload = 0.0
	old = w.get_children()
	var m2: bool = s.fire_mortar(tgt, 2)
	ok.call(m2 and Ammo.count("bomb") == 0 and new_balls.call(old, true) == 1, "con_mot_qua_ban_mot_qua", new_balls.call(old, true))
	s.mortar_reload = 0.0
	old = w.get_children()
	ok.call(not s.fire_mortar(tgt, 2) and s.mortar_reload <= 0.0 and new_balls.call(old, true) == 0, "het_dan_coi_khong_ban", "")
	w._fire_mortar()
	ok.call(new_balls.call(old, true) == 0, "het_dan_coi_bam_T_khong_ban", "")
	Game.upgrades.erase("coi")

	# --- Thùng thuốc nổ thả đuôi: trừ kho, hết kho thì không lăn thêm thùng mới ---
	set_stock.call({"round": 50, "barrel": 2})
	w.barrels = w.BARREL_MAX      # đang bày đủ 3 thùng mà kho chỉ còn 2: chỉ thả được 2
	await w._wait(0.2)
	var afloat := func() -> int: return w.get_tree().get_nodes_in_group(FireBarrel.GROUP).size()
	var b0: int = afloat.call()
	for i in 3:
		w.drop_barrel()
	ok.call(afloat.call() == b0 + 2 and Ammo.count("barrel") == 0 and int(w.barrels) == 0, "thung_tha_duoi_tru_kho", [afloat.call() - b0, Ammo.count("barrel"), w.barrels])
	w._barrel_t = w.BARREL_RECHARGE - 0.05
	await w._wait(0.3)
	ok.call(int(w.barrels) == 0, "het_kho_khong_lan_thung_moi", w.barrels)

	# --- Tàu địch không bị giới hạn ---
	var e: Ship = await w._b2_foe(0, 60.0)
	set_stock.call({})
	for i in e.gun_side.size():
		e.gun_loaded[0][i] = true
	e._pending.clear()
	var e_fired: bool = e.fire(0, null)
	ok.call(e.get("ammo_limited") != true and e_fired and e._pending.size() == e.gun_side.size(), "tau_dich_khong_gioi_han", e._pending.size())
	e._pending.clear()

	# --- Thu đạn từ tàu chiếm được (cắt theo sức chứa) ---
	var txt := Ammo.loot(int(e.spec["guns"]))
	ok.call(txt != "" and Ammo.count("round") == int(e.spec["guns"]) * 2 * Ammo.LOOT_ROUND and Ammo.count("barrel") == 1, "chiem_tau_thu_dan", txt)
	Game.ammo["round"] = Ammo.cap("round") - 3
	ok.call(Ammo.add("round", 50) == 3 and Ammo.count("round") == Ammo.cap("round"), "thu_dan_cat_theo_suc_chua", "")
	w.enemies.erase(e)
	e.queue_free()

	# --- Mua: giá theo loại, không quá sức chứa, không quá số vàng ---
	set_stock.call({"round": 10})
	set_gold.call(1000)
	var got := Ammo.buy("round", 20)
	ok.call(got == 20 and Ammo.count("round") == 30 and Game.gold == 1000 - 20 * int(Ammo.INFO.round.price), "mua_dan_tron", [got, Game.gold])
	ok.call(int(Ammo.INFO.chain.price) > int(Ammo.INFO.round.price) and int(Ammo.INFO.heavy.price) > int(Ammo.INFO.chain.price), "gia_khac_nhau_theo_loai", "")
	set_gold.call(7)
	ok.call(Ammo.buy("heavy", 10) == 1 and Game.gold == 7 - int(Ammo.INFO.heavy.price), "mua_theo_so_vang_dang_co", Game.gold)
	set_gold.call(999999)
	Ammo.buy("round", 999999)
	ok.call(Ammo.count("round") == Ammo.cap("round") and Ammo.buy("round", 1) == 0, "mua_khong_qua_suc_chua", Ammo.count("round"))
	Game.upgrades.erase("phao")
	ok.call(Ammo.buy("chain", 5) == 0, "chua_mo_khoa_khong_mua_duoc", "")
	Game.upgrades["phao"] = 1

	# --- Cập cảng lúc hết đạn, hết tiền: cảng cho ít đạn tròn; còn tiền thì phải mua ---
	set_gold.call(0)
	set_stock.call({"round": 0})
	w._do_land({"type": "port", "island": w.islands[0]})
	await w._wait(0.5)
	ok.call(Ammo.count("round") == Ammo.RELIEF and Game.gold == 0, "cap_cang_tui_rong_duoc_cho_dan", Ammo.count("round"))
	set_gold.call(500)
	set_stock.call({"round": 0})
	ok.call(Ammo.relief() == "" and Ammo.count("round") == 0, "con_tien_thi_khong_cho", "")

	# --- Bảng cảng: tab Đạn pháo, bấm nút mua ---
	w.hud._port.open(0, "Cảng Bình Minh", "ammo")
	w.hud.modal = "port"
	await w._wait(0.3)
	var want := Loc.t("Mua %d · %d") % [20, 20 * int(Ammo.INFO.round.price)]
	var btn: Button = null
	var todo: Array = [w.hud._port._body]
	var rows := 0
	while not todo.is_empty():
		var nd: Node = todo.pop_back()
		if nd is Button and (nd as Button).text == want and btn == null:
			btn = nd
		if nd is PanelContainer:
			rows += 1
		todo.append_array(nd.get_children())
	ok.call(btn != null and rows >= Ammo.ORDER.size(), "bang_cang_co_tab_dan", [rows, want])
	await w._shot("tab")       # GM_SHOT: tab Đạn pháo trong bảng cảng
	if btn != null:
		btn.pressed.emit()
		await w._wait(0.1)
		ok.call(Ammo.count("round") == 20 and Game.gold == 500 - 20 * int(Ammo.INFO.round.price), "bam_nut_mua_duoc_dan", [Ammo.count("round"), Game.gold])
	w.hud.close_modal()

	# --- Lưu / đọc lại giữ số đạn; save cũ (chưa có trường đạn) được cấp kho ---
	set_stock.call({"round": 37, "chain": 5, "heavy": 2, "bomb": 1, "barrel": 4})
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.save_data()))
	Game.ammo = {}
	Game.apply_save(d)
	ok.call(Ammo.count("round") == 37 and Ammo.count("chain") == 5 and Ammo.count("heavy") == 2 and Ammo.count("bomb") == 1 and Ammo.count("barrel") == 4, "luu_doc_lai_giu_so_dan", Game.ammo)
	d.erase("ammo")
	Game.apply_save(d)
	ok.call(Game.ammo.is_empty(), "save_cu_chua_co_dan", "")
	ok.call(Ammo.count("round") == Ammo.cap("round") and Ammo.count("chain") > 0 and Ammo.count("barrel") > 0, "save_cu_duoc_cap_dan", Game.ammo)

	print("AMMO OK" if bad.is_empty() else "AMMO FAIL " + str(bad))
