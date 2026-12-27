extends RefCounted
## Tiệm trang phục (AK4). GM_SCENE=trangphuc. Đặt GM_SHOT=<file.png> (chạy có cửa sổ) để chụp bảng và người chơi mặc từng bậc.


static func run(w: Node) -> void:
	var bad: Array = []
	var need := func(ok: bool, what: String) -> void:
		if not ok:
			bad.append(what)
			print("TRANGPHUC FAIL ", what)
	w.weather.call("set_state", "clear", true)
	for t: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(t, 1e9)
	var face0 := str(Wardrobe.look("goc")["look"]["mat"])
	# 1) Dữ liệu: bộ nào cũng có hình, giữ đúng khuôn mặt, tăng đúng một chỉ số; bậc cao hơn thì đắt hơn.
	var top := {}
	for id: String in Wardrobe.ORDER:
		var d: Dictionary = Wardrobe.LIST[id]
		var lk: Dictionary = Wardrobe.look(id)["look"]
		need.call(id == "goc" or HumanOutfit.co("player_" + id), "khong_co_hinh:" + id)
		need.call(str(lk["mat"]) == face0, "doi_mat:%s %s" % [id, lk["mat"]])
		need.call(id == "goc" or (Wardrobe.STATS.has(d["stat"]) and int(d["v"]) > 0), "chi_so:" + id)
		for k: String in d["cost"]:
			need.call(k == "gold" or Economy.RES.has(k), "vat_lieu:%s %s" % [id, k])
		var g := int((d["cost"] as Dictionary).get("gold", 0))
		var t := int(d["tier"])
		need.call(t == 0 or g > int(top.get(t - 1, 0)), "gia_thap_hon_bac_duoi:" + id)
		top[t] = maxi(int(top.get(t, 0)), g)
	need.call(Wardrobe.ORDER.size() == Wardrobe.LIST.size(), "ORDER_thieu")
	# 2) Lên cảng, mở bảng, thiếu tiền thì không mua được.
	w.call("_do_land", {"type": "port", "island": w.islands[0]})
	await w.call("_wait", 0.6)
	var ch: PlayerCharacter = w.character
	var pp: PortPanel = w.hud.get("_port")
	w.hud.close_modal()
	pp.open(0, "Cảng Bình Minh", "outfit")   # no-tr
	w.hud.set("modal", "port")
	Game.gold = 100
	for r: String in Economy.RES_ORDER:
		Game.res[r] = 0
	pp.suit_pick("do_doc")
	await w.call("_wait", 0.8)
	await w.call("_shot", "thieu")
	pp.suit_wear()
	need.call(Game.outfit == "goc" and Game.outfits_owned.is_empty() and Game.gold == 100, "mua_khi_thieu_tien")
	# 3) Mua từng bộ: trừ đúng giá, người đổi đồ, chỉ số của bộ đó và chỉ chỉ số đó thay đổi.
	var base := _stats(ch)
	for id: String in Wardrobe.ORDER:
		if id == "goc":
			continue
		var c: Dictionary = Wardrobe.cost(id)
		Game.gold = int(c["gold"]) + 7
		for r: String in Economy.RES_ORDER:
			Game.res[r] = int(c.get(r, 0)) + 1
		pp.suit_pick(id)
		pp.suit_wear()
		var paid := Game.gold == 7
		for r: String in Economy.RES_ORDER:
			paid = paid and int(Game.res[r]) == 1
		need.call(paid, "tru_sai_gia:%s con %d" % [id, Game.gold])
		need.call(str(ch.human.outfit["look"]["ma"]) == "player_" + id, "khong_doi_do:" + id)
		var now := _stats(ch)
		var moved: Array = []
		for s: String in base:
			if not is_equal_approx(float(now[s]), float(base[s])):
				moved.append(s)
		need.call(moved == [str(Wardrobe.LIST[id]["stat"])], "chi_so_doi:%s %s" % [id, moved])
		print("TRANGPHUC %s: %s  %s %.3f -> %.3f" % [id, Wardrobe.stat_text(id), Wardrobe.LIST[id]["stat"], base[Wardrobe.LIST[id]["stat"]], now[Wardrobe.LIST[id]["stat"]]])
		if id in ["boong", "buon", "dem", "quy_toc", "chua_bien"]:
			await w.call("_wait", 0.5)
			await w.call("_shot", "mua_" + id)
	# 4) Mặc lại đồ đã có: không tốn gì.
	Game.gold = 0
	for r: String in Economy.RES_ORDER:
		Game.res[r] = 0
	for id: String in ["tuan", "goc", "kiem"]:
		pp.suit_pick(id)
		pp.suit_wear()
		need.call(Game.outfit == id and Game.gold == 0, "mac_lai:" + id)
	need.call(Wardrobe.mult("chem") > 1.0 and is_equal_approx(ch.max_hp, float(base["mau"])), "thay_do_con_chi_so_cu")
	# 5) Lưu rồi nạp; save cũ và save bẩn vẫn nạp được.
	var keep := Game.outfits_owned.duplicate()
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.save_data()))
	Game.outfit = "goc"
	Game.outfits_owned = []
	Game.apply_save(d.duplicate(true))
	need.call(Game.outfit == "kiem" and Game.outfits_owned == keep, "luu_nap %s %s" % [Game.outfit, Game.outfits_owned])
	var dirty := d.duplicate(true)
	dirty["outfit"] = "do_doc"
	dirty["outfits_owned"] = ["kiem", "kiem", "khong_co", 5, "goc"]
	Game.apply_save(dirty)
	need.call(Game.outfit == "goc" and Game.outfits_owned == ["kiem"], "save_ban %s %s" % [Game.outfit, Game.outfits_owned])
	var old := d.duplicate(true)
	old.erase("outfit")
	old.erase("outfits_owned")
	Game.apply_save(old)
	need.call(Game.outfit == "goc" and Game.outfits_owned.is_empty(), "save_cu")
	Game.apply_save(d)
	w.hud.close_modal()
	# 6) Nhìn ngoài đời: bậc nào mặc ra sao, trên cầu cảng.
	if OS.get_environment("GM_SHOT") != "":
		w.hud.visible = false
		for id: String in ["goc", "san", "tuan", "khoac", "do_doc", "chua_bien"]:
			Game.outfit = id
			w.call("apply_gear")
			await w.call("_wait", 0.6)
			await w.call("_shot", "mac_" + id)
	print("TRANGPHUC OK" if bad.is_empty() else "TRANGPHUC FAIL %s" % [bad])
	w.get_tree().quit()


static func _stats(ch: PlayerCharacter) -> Dictionary:
	return {"mau": ch.max_hp, "suc": Wardrobe.mult("suc"), "nap": Economy.reload_mult(), "chem": Economy.melee_mult(), "sung": Wardrobe.mult("sung"),
		"lan": Wardrobe.mult("lan"), "kin": ch.visibility(), "gia": float(Economy.price("da_sau", 0, false))}
