extends RefCounted
## GM_SCENE=quan (AN4): vào quán rượu. GM_PART (trống = khop..luu; ngăn bằng dấu phẩy).
##   khop  = quán ở mọi cảng: nhà dựng được, đồ không đè nhau, từ cửa tới được mọi chỗ, mô hình có đủ.
##   nguoi = 24 giờ có người, tối đông hơn sáng, không ai lẫn vào nhau / vào đồ, người bưng đồ đặt và dọn ca.
##   vao   = đi bộ qua cửa vào, tới quầy, ra; nói chuyện với chủ quán mở bảng hợp đồng.
##   xx    = xúc xắc: luật, xác suất con lăn, đối thủ không ăn gian, ván thắng / thua đúng tiền, hết hạn mức trong ngày.
##   uong  = gọi rượu, uống, say rồi tỉnh.                tin   = nghe lỏm: bốn loại tin nối hệ thống thật.
##   danh  = ẩu đả thắng / thua, đỡ đòn, đồ văng, gã say.    kiem  = rút kiếm, bắn trong quán: khách chạy, truy nã.
##   luu   = lưu, nạp, save cũ.
##   anh   = chụp ảnh (GM_KIEU: 0,1,2; GM_GOC: vài góc).    viec  = chụp lúc chơi xúc xắc, uống, ẩu đả (GM_GOC: xx, uong, danh).
## In từng mục "QUAN <tên> ok=..." rồi "QUAN OK" / "QUAN FAIL [...]".

const LEAST := {"khop": 5, "nguoi": 7, "vao": 5, "xx": 10, "uong": 5, "tin": 6, "danh": 10, "kiem": 4, "luu": 5}

static var bad: Array = []
static var _n := 0


static func _ok(c: bool, tag: String, info: Variant = "") -> void:
	_n += 1
	print("QUAN ", tag, " ok=", c, ("  (" + str(info) + ")") if str(info) != "" else "")   # no-tr
	if not c:
		bad.append(tag)


static func _hour(w: Node, h: float) -> void:
	w.daynight.call("set_hour", h)


static func _go(w: Node, isl: Island) -> void:
	w._enter_sail()
	w._do_land({"type": "port", "island": isl})
	await w._wait(0.6)
	w.mode = w.Mode.FOOT
	w.character.set_active(true)


static func _begin(w: Node, isl: Island) -> void:
	w._general_t = 1e9
	w._sea_t = 1e9
	w._spawn_t = 1e9
	Game.notoriety = 0.0
	w.weather.call("set_state", "clear", true)
	_hour(w, 19.0)
	for e_v: Variant in w.enemies.duplicate():
		(e_v as Node).queue_free()
	w.enemies.clear()
	await _go(w, isl)


static func _inns(w: Node) -> Array:
	return w.islands.filter(func(i: Island) -> bool: return i.has_meta("inn"))


static func inn(w: Node) -> Tavern:
	return w.halls.inn


## Đứng trong quán của đảo, trước quầy.
static func _inside(w: Node, isl: Island, h := 20.0) -> Dictionary:
	if w.mode != w.Mode.FOOT:
		await _go(w, isl)
	_hour(w, h)
	var T := inn(w)
	if T.live.has(T.inn_of(isl)["id"]):
		T._free(T.inn_of(isl)["id"])
	await w.get_tree().process_frame
	w._land_island = isl
	var p := T.front_of(isl)
	w.character.place(p + Vector3(0, 0.08, 0), float(T.inn_of(isl)["yaw"]) + PI)
	await w._wait(1.0)
	return T.live[T.inn_of(isl)["id"]]


static func run(w: Node) -> void:
	bad = []
	await _begin(w, _inns(w)[0])
	var want := OS.get_environment("GM_PART")
	const ALL := ["khop", "nguoi", "vao", "xx", "uong", "tin", "danh", "kiem", "luu"]
	for part: String in ALL + ["anh", "viec"]:
		if not (part in ALL if want == "" else want.split(",").has(part)):
			continue
		print("PHAN ", part)   # no-tr
		_n = 0
		await (load("res://tools/quan_test.gd") as Script).call("_" + part, w)
		if _n < int(LEAST.get(part, 0)):
			_ok(false, part + " chay_het", "%d/%d phep kiem" % [_n, LEAST[part]])   # no-tr
	print("QUAN OK" if bad.is_empty() else "QUAN FAIL %s" % str(bad))   # no-tr


# ---------- khop ----------

static func _khop(w: Node) -> void:
	var T := inn(w)
	var ports: Array = w.islands.filter(func(i: Island) -> bool: return i.has_port)
	var no: Array = []
	for i: Island in ports:
		if not i.has_meta("inn"):
			no.append(str(i.def["id"]))
	print("CANG ", ports.size(), " co quan ", _inns(w).size(), " khong: ", no)   # no-tr
	_ok(_inns(w).size() >= 6, "nhieu_cang_co_quan", _inns(w).size())
	var over: Array = []
	var cut: Array = []
	var miss: Array = []
	for id: String in ["ca_thiec", "ca_go", "ca_bia", "chai_hanh", "chai_cao", "binh_da", "dia", "khay", "coc_xx", "xuc_xac", "xu"]:
		if TavernKit.item(id) == null or TavernKit.item(id).get_surface_count() == 0:
			miss.append(id)
	for f: String in TavernKit.FILES:
		if not ResourceLoader.exists("res://assets/house/%s.res" % f):
			miss.append(f)
	var kinds := {}
	for isl: Island in _inns(w):
		var L := T.build_now(isl, T.inn_of(isl))
		kinds[int(L["h"]["inn"])] = int(kinds.get(int(L["h"]["inn"]), 0)) + 1
		for f in 2:
			var r: TavernKit.Rm = L["rooms"][f]
			var bl: Array = r.blocks
			for i in bl.size():
				for j in range(i + 1, bl.size()):
					var a: Rect2 = bl[i]
					var c := a.intersection(bl[j])
					if c.size.x > 0.02 and c.size.y > 0.02:
						over.append([str(isl.def["id"]), f, bl[i], bl[j]])
			var cr := T.crowd(L, f)
			if cr == null:
				continue
			var from := Vector2(1.0, 3.0) if f == 0 else Vector2(-2.6, -0.4)
			for st: Dictionary in cr.stations:
				if str(st["kind"]) == "nguoi_choi" or bool(st.get("fix", false)):
					continue
				var to: Vector3 = st["stand"]
				if cr.grid.get_point_path(cr.free_cell(from), cr.free_cell(Vector2(to.x, to.z))).is_empty():
					cut.append([str(isl.def["id"]), f, st["kind"], Vector2(to.x, to.z)])
		if isl == _inns(w)[0]:
			print("DUNG ", T.stats)   # no-tr
			print("TRAM ", (T.crowd(L, 0).stations as Array).size())   # no-tr
		T._free(L["id"])
		await w.get_tree().process_frame
	_ok(over.is_empty(), "do_khong_de_nhau", over.slice(0, 6))
	_ok(cut.is_empty(), "loi_di_thong", cut.slice(0, 8))
	_ok(miss.is_empty(), "mo_hinh_du", miss)
	_ok(kinds.size() >= 2, "nhieu_kieu_quan", kinds)


# ---------- anh ----------

static func _anh(w: Node) -> void:
	var T := inn(w)
	var by := {}
	for isl: Island in _inns(w):
		var s := Tavern.style(isl)
		if not by.has(s):
			by[s] = isl
	var ks := OS.get_environment("GM_KIEU")
	var goc := OS.get_environment("GM_GOC")
	var cam := Camera3D.new()
	cam.near = 0.03
	w.add_child(cam)
	for s: int in by:
		if ks != "" and not ks.split(",").has(str(s)):
			continue
		var isl: Island = by[s]
		await _go(w, isl)
		var views := {
			"ngoai": [Vector3(1.6, 1.7, 9.5), Vector3(0.9, 1.6, 0.0), 11.0, 60.0],
			"cua": [Vector3(1.0, 1.65, 5.0), Vector3(0.6, 1.2, -2.0), 11.0, 65.0],
			"ngay": [Vector3(1.9, 1.75, 3.4), Vector3(-0.9, 1.25, -2.2), 11.0, 72.0],
			"toi": [Vector3(1.9, 1.75, 3.4), Vector3(-0.9, 1.25, -2.2), 21.0, 72.0],
			"quay": [Vector3(0.4, 1.6, 0.4), Vector3(1.0, 1.25, -3.2), 21.0, 65.0],
			"gac": [Vector3(3.2, 4.6, -2.6), Vector3(-1.2, 1.4, 2.6), 21.0, 72.0],
			"bang": [Vector3(-0.9, 1.55, 3.3), Vector3(-2.7, 0.95, 1.6), 21.0, 62.0],
			"lo": [Vector3(0.7, 1.55, 1.5), Vector3(3.6, 1.05, 0.85), 21.0, 65.0],
			"lua": [Vector3(2.55, 1.05, 2.05), Vector3(3.75, 0.55, 0.95), 21.0, 60.0],
		}
		for k: String in views:
			if goc != "" and not goc.split(",").has(k):
				continue
			var v: Array = views[k]
			_hour(w, v[2])
			var L := await _inside(w, isl, v[2])
			await w._wait(2.0)
			var xf: Transform3D = L["xf"]
			w.hud.visible = false
			w.character.visible = false
			cam.fov = v[3]
			cam.global_position = xf * (v[0] as Vector3)
			cam.look_at(xf * (v[1] as Vector3))
			cam.current = true
			await w._wait(1.6)
			await w._shot("%d_%s" % [s, k])
			w.character.visible = true
			(w.character as PlayerCharacter).camera.current = true
	w.hud.visible = true
	cam.queue_free()
	_ok(true, "anh")


# ---------- nguoi ----------

## Người đứng cách nhau, cách đồ đạc: trả mô tả chỗ sai hoặc "".
static func _clash(T: Tavern, L: Dictionary) -> String:
	for cr: TavernCrowd in L["crowds"]:
		var rm := cr.kit as TavernKit.Rm
		var all: Array = []
		for c_v: Variant in cr.people:
			if is_instance_valid(c_v) and (c_v as HallCrowd.Clerk).ko_t <= 0.0:
				all.append(c_v)
		var k := T.keeper(L["isl"])
		if cr.fl == 0 and k != null:
			all.append(k)
		if (T.world.get("character") as Node3D).visible and T.floor_of(L, T.world.character.global_position) == cr.fl:
			all.append(T.world.character)
		for i in all.size():
			var a := all[i] as Node3D
			var pa := cr._lp(a.global_position)
			for j in range(i + 1, all.size()):
				var pb := cr._lp((all[j] as Node3D).global_position)
				if pa.distance_to(pb) < 0.40:
					return "hai nguoi %.2f m: %s / %s tai %s" % [pa.distance_to(pb), _who(a), _who(all[j]), pa]   # no-tr
			var st := str(a.get("state")) if a is HallCrowd.Clerk else ""
			if a is HallCrowd.Clerk and not st in ["lam", "vao", "ra"] and T.floor_of(L, a.global_position) == cr.fl:
				for b: Rect2 in rm.blocks:
					if b.grow(0.02).has_point(pa):
						return "%s dung trong do %s" % [_who(a), b]   # no-tr
	return ""


## Hôm nay không có gã say (phần đang thử không phải ẩu đả).
static func _no_drunk(isl: Island) -> void:
	(Tavern.ledger()["say"] as Dictionary)[str(isl.def["id"])] = int(Game.day_count)


static func _who(n: Node3D) -> String:
	if n is HallCrowd.Clerk:
		var c := n as HallCrowd.Clerk
		return "%s/%s/%s" % [c.job, c.state, str(c.st.get("kind", ""))]
	return str(n.name)


static func _nguoi(w: Node) -> void:
	var T := inn(w)
	var isl: Island = _inns(w)[0]
	_no_drunk(isl)
	var count := {}
	for h: float in [8.0, 14.0, 20.0]:
		var L := await _inside(w, isl, h)
		var n := 0
		for cr: TavernCrowd in L["crowds"]:
			n += cr.people.size()
		count[h] = n
	print("SO KHACH ", count)   # no-tr
	_ok(int(count[20.0]) >= 10 and int(count[20.0]) <= 16, "toi_10_16_khach", count[20.0])
	_ok(int(count[20.0]) > int(count[14.0]) and int(count[14.0]) > int(count[8.0]), "toi_dong_hon_sang", count)
	var L2: Dictionary = T.live[T.inn_of(isl)["id"]]
	var cr0 := T.crowd(L2, 0)
	(w.character as Node3D).global_position = (L2["xf"] as Transform3D) * Vector3(1.0, 0.1, 3.3)
	w.test_speed = 3.0
	var why := ""
	var clash := 0
	var frames := 0
	var kinds := {}
	var served := 0
	var cleared := 0
	var drank := 0
	var had := {}
	var wait := ""
	var t := 0.0
	var worst := 0.0
	while t < 200.0 or (t < 500.0 and (served == 0 or cleared == 0)):      # người bưng đồ có lúc bị khách chắn lối khá lâu
		await w.get_tree().physics_frame
		t += w.get_physics_process_delta_time()
		frames += 1
		if frames % 6 != 0:
			continue
		var q := _clash(T, L2)
		if q != "":
			clash += 1
			if why == "" or clash % 40 == 0:
				why = q
				print("  LECH ", snappedf(t, 0.1), " ", q)   # no-tr
		for c_v: Variant in cr0.people:
			var c := c_v as HallCrowd.Clerk
			if not is_instance_valid(c):
				continue
			kinds[str(c.st.get("kind", c.state))] = true
			if c.job == "bung":
				var now := "%s/%s khay=%d chuyen=%d" % [c.state, c.st.get("kind", ""), cr0.tray_mugs.size(), int(c.get_meta("chuyen", 0))]
				if now != wait:
					wait = now
					print("  BUNG ", snappedf(t, 0.1), " ", now)   # no-tr
			if c.has_meta("ly") and float((c.get_meta("ly") as Dictionary)["u"]) > 2.0 and c.state == "lam":
				drank += 1
			worst = maxf(worst, c.stuck)
		for st: Dictionary in cr0.stations:
			if str(st["kind"]) == "dat":
				var has := is_instance_valid(st.get("mug"))
				var i := cr0.stations.find(st)
				if had.has(i) and has != had[i]:
					if has:
						served += 1
					else:
						cleared += 1
				had[i] = has
	w.test_speed = 1.0
	print("VIEC ", kinds.keys(), " dat ca ", served, " don ca ", cleared, " uong ", drank)   # no-tr
	_ok(clash == 0, "khong_ai_lan_vao_nhau", "%d/%d %s" % [clash, frames / 6, why])
	_ok(served > 0 and cleared > 0, "nguoi_bung_do_lam_viec", [served, cleared])
	_ok(drank > 0, "khach_uong", drank)
	var kp := T.keeper(isl)
	var lk := (L2["inv"] as Transform3D) * kp.global_position
	_ok(absf(lk.y) < 0.05 and lk.distance_to(TavernKit.KEEPER) < 0.4, "chu_quan_sau_quay", lk)
	_ok(kinds.has("uong") and kinds.has("tro") and (kinds.has("uong_dung") or kinds.has("chuyen")), "nhieu_viec", kinds.keys())


# ---------- vao ----------

static func _walk(w: Node, goal: Vector3, near := 0.45, limit := 9.0) -> bool:
	var ch: PlayerCharacter = w.character
	var t := 0.0
	Input.action_press("move_fwd")
	while t < limit:
		await w.get_tree().physics_frame
		t += w.get_physics_process_delta_time()
		var to := goal - ch.global_position
		if Vector2(to.x, to.z).length() < near:
			break
		ch.cam_yaw = atan2(to.x, to.z) + PI
	Input.action_release("move_fwd")
	return t < limit


static func _vao(w: Node) -> void:
	var T := inn(w)
	var isl: Island = _inns(w)[0]
	_no_drunk(isl)
	var L := await _inside(w, isl, 20.0)
	var ch: PlayerCharacter = w.character
	var e := T.entry(L, "truoc")
	var out := T._ep(L, e, 0.0, 5.0)
	out.y = w.terrain_height(out)
	ch.place(out + Vector3(0, 0.1, 0), 0.0)
	await w._wait(1.5)
	_ok(T.here.is_empty() and float(e["a"]) > 0.5, "cua_mo_san", e["a"])
	var ok := await _walk(w, T._ep(L, e, 0.0, -1.2))
	await w._wait(0.4)
	_ok(ok and T.here == L and T.floor_of(L, ch.global_position) == 0, "di_bo_vao_quan", (L["inv"] as Transform3D) * ch.global_position)
	var ok2 := await _walk(w, (L["xf"] as Transform3D) * TavernKit.ORDER, 0.5)
	await w._wait(0.5)
	w._update_foot()
	print("GOI Y ", w._foot_opt.get("text", ""), " o ", (L["inv"] as Transform3D) * ch.global_position, " danh=", T.brawl.on, " ban=", T.busy(), " modal=", w.hud.modal, " muc=", ch.level, " log=", T.log_)   # no-tr
	_ok(ok2 and str(w._foot_opt.get("type", "")) == "npc" and w._foot_opt.get("npc") == T.keeper(isl), "toi_quay_noi_chuyen", w._foot_opt.get("text", ""))
	w._interact()
	await w._wait(0.3)
	_ok(str(w.hud.modal) in ["contracts", "dialogue"], "chu_quan_mo_hop_dong", w.hud.modal)
	w.hud.close_modal()
	var ok3 := await _walk(w, (L["xf"] as Transform3D) * Vector3(1.0, 0, 2.4), 0.5)
	var ok4 := await _walk(w, out, 1.0)
	await w._wait(0.3)
	_ok(ok3 and ok4 and T.here.is_empty(), "di_bo_ra_ngoai", ch.global_position.distance_to(out))


# ---------- xx ----------

static func _until(w: Node, f: Callable, limit := 12.0) -> bool:
	var t := 0.0
	while t < limit:
		if bool(f.call()):
			return true
		await w.get_tree().physics_frame
		t += w.get_physics_process_delta_time()
	return false


static func _xx(w: Node) -> void:
	var T := inn(w)
	var D := T.dice
	var isl: Island = _inns(w)[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_ok(TavernDice.higher([2, 3], [2, 2]) and TavernDice.higher([3, 1], [2, 6]) and not TavernDice.higher([2, 6], [2, 6]) and not TavernDice.higher([1, 6], [2, 1]), "luat_ho_cao_hon")
	_ok(absf(TavernDice.chance(1, 5) - (1.0 - pow(5.0 / 6.0, 5))) < 0.0001 and TavernDice.chance(6, 5) == 0.0, "xac_suat_nhi_thuc", TavernDice.chance(1, 5))
	var cnt := [0, 0, 0, 0, 0, 0]
	for i in 6000:
		for v: int in D.roll():
			cnt[v - 1] += 1
	var dev := 0.0
	for c: int in cnt:
		dev = maxf(dev, absf(c / 5000.0 - 1.0))
	_ok(dev < 0.06, "con_deu", cnt)
	# Người chơi biết tính (cùng cách nghĩ, không thêm tính liều) đấu với đối thủ: phải quanh 50 %.
	var res := {}
	for st: float in [0.0, 0.5, 1.0]:
		var win := 0
		var turns := 0
		for g in 1500:
			var a := D.roll()
			var b := D.roll()
			var last: Array = []
			var me := g % 2 == 0
			while true:
				turns += 1
				var mv := TavernDice.think(a if me else b, last, 0.5 if me else st, rng)
				if mv.is_empty():
					var n := TavernDice.count(a, last[1]) + TavernDice.count(b, last[1])
					var bidder_wins := n >= int(last[0])
					if bidder_wins != me:
						win += 1
					break
				last = mv
				me = not me
		res[st] = [snappedf(win / 1500.0, 0.001), snappedf(turns / 1500.0, 0.1)]
	print("DAU ", res)   # no-tr
	_ok(res.values().all(func(q: Array) -> bool: return absf(float(q[0]) - 0.5) < 0.08), "khong_ben_nao_loi_san", res)
	# Kẻ hô bừa thì thua.
	var dumb := 0
	for g in 1500:
		var a := D.roll()
		var b := D.roll()
		var last: Array = []
		var me := g % 2 == 0
		while true:
			var mv: Array = TavernDice.think(b, last, 0.5, rng) if not me else ([] if not last.is_empty() and rng.randf() < 0.3 else TavernDice._next_bid(last) if not last.is_empty() else [rng.randi_range(1, 4), rng.randi_range(1, 6)])
			if mv.is_empty() or int(mv[0]) > 10:
				if last.is_empty():
					last = [1, 1]
				if (TavernDice.count(a, last[1]) + TavernDice.count(b, last[1]) >= int(last[0])) != me:
					dumb += 1
				break
			last = mv
			me = not me
	print("HO BUA thang ", dumb / 1500.0)   # no-tr
	_ok(dumb / 1500.0 < 0.45, "ho_bua_thi_thua", dumb / 1500.0)
	# Ngồi vào bàn thật.
	Game.tavern = {}
	_no_drunk(isl)
	var L := await _inside(w, isl, 20.0)
	var ch: PlayerCharacter = w.character
	ch.place((L["xf"] as Transform3D) * Vector3(1.75, 0.08, 1.9), 0.0)
	await w._wait(0.6)
	w._update_foot()
	_ok(str(w._foot_opt.get("text", "")).contains(TranslationServer.translate("xúc xắc")) or w._foot_opt.has("call"), "co_goi_y_ngoi", w._foot_opt.get("text", ""))
	Game.gold = 100
	_ok(D.sit(L), "ngoi_xuong")
	await _until(w, func() -> bool: return D.phase == "cuoc")
	var hip := ch.human.global_position
	_ok(D.phase == "cuoc" and hip.distance_to(D._seat) < 0.05, "ngoi_dung_ghe", hip.distance_to(D._seat))
	_ok(_clash(T, L) == "", "ngoi_khong_lan_ai", _clash(T, L))
	# Con mở màn lăn thật.
	var faces := {}
	var bets: Array = TavernDice.BETS[int(L["h"]["inn"])]
	_ok(D.start(0) and Game.gold == 100 - int(bets[0]), "dat_cuoc_tru_tien", Game.gold)
	var rolled := await _until(w, func() -> bool: return D.phase != "mo", 40.0)
	_ok(rolled and int(D._throw["me"]) in range(1, 7) and int(D._throw["foe"]) in range(1, 7) and (int(D._throw["me"]) > int(D._throw["foe"])) == D.my_turn, "con_mo_man_lan_that", D._throw)
	var long := 0.0
	for i in 12:
		var got := await _until(w, func() -> bool: return not D._sets.is_empty(), 12.0)
		if not got:
			faces["roi"] = 1
			break
		D._set = D._sets.pop_front()
		for who: String in ["me", "foe"]:
			faces[D._set[who]] = int(faces.get(D._set[who], 0)) + 1
			long = maxf(long, D._roll_time(who))
			var x := D._die_at(who, 99.0)
			var at := x.origin - TavernKit.DICE
			if absf(at.x) > 0.39 or absf(at.z) > 0.39 or absf(at.y - TavernKit.DICE_H - TavernKit.DIE * 0.5) > 0.003 or TavernKit.die_face(x.basis) != int(D._set[who]):
				faces["roi"] = int(faces.get("roi", 0)) + 1
	D._set = {}
	print("LAN lau nhat ", long)   # no-tr
	print("MAT ", faces)   # no-tr
	_ok(not faces.has("roi") and faces.size() >= 4 and long < 4.0, "xuc_xac_nam_tren_ban", [faces, long])
	# Thắng: mình hô 3 con 4, hắn lật, có đủ.
	D._shake()
	D.mine = [4, 4, 4, 2, 1]
	D.his = [1, 2, 3, 5, 6]
	D.my_turn = true
	await _until(w, func() -> bool: return D.phase == "ho")
	var g0 := Game.gold
	_ok(D.call_bid(3, 4) and D.phase == "nghi", "ho_duoc")
	D._reveal(false)
	_ok(D.result["win"] and Game.gold == g0 + int(bets[0]) * 2, "thang_dung_tien", [g0, Game.gold])
	await _until(w, func() -> bool: return D.phase == "xong")
	# Thua: hắn hô đúng, mình lật.
	g0 = Game.gold
	D.start(1)
	await _until(w, func() -> bool: return D.phase in ["lac", "ho", "nghi"], 30.0)
	D.phase = "ho"
	D.mine = [1, 1, 2, 3, 4]
	D.his = [6, 6, 6, 5, 5]
	D.bid = [3, 6, false]
	_ok(D.open_cups() and not bool(D.result["win"]) and Game.gold == g0 - int(bets[1]), "thua_dung_tien", [g0, Game.gold, bets[1]])
	await _until(w, func() -> bool: return D.phase == "xong")
	# Một ván trọn vẹn do hai bên tự quyết.
	D.start(0)
	var guard := 0
	while D.phase != "xong" and guard < 60:
		guard += 1
		await _until(w, func() -> bool: return D.phase in ["ho", "xong"], 30.0)
		if D.phase == "ho":
			var mv := TavernDice.think(D.mine, D.bid, 0.5, rng)
			if mv.is_empty():
				D.open_cups()
			else:
				D.call_bid(mv[0], mv[1])
	_ok(D.phase == "xong" and D.result.has("win"), "choi_tron_van", D.result)
	# Hạn mức ngày.
	Game.gold = 5000
	var wins := 0
	while D.purse(L) >= int(bets[2]) and wins < 20:
		D.phase = "xong"
		D.start(2)
		D.bid = [1, 1, false]
		D._finish(true, "lat")
		wins += 1
	D.phase = "xong"
	print("HAN MUC ", wins, " van, con ", D.purse(L), " vang ", Game.gold)   # no-tr
	_ok(D.purse(L) < int(bets[2]) and not D.start(2) and Game.gold <= 5000 + int(bets[2]) * TavernDice.PURSE, "het_tui_doi_thu", D.purse(L))
	var js: Variant = JSON.parse_string(JSON.stringify(Game.save_data()))
	_ok(int(Tavern.clean_save(js["tavern"])["xx"][Tavern.port_of(L)][1]) == int(bets[2]) * TavernDice.PURSE - D.purse(L), "han_muc_nam_trong_save", js["tavern"]["xx"])
	Game.day_count += 1
	_ok(D.purse(L) == int(bets[2]) * TavernDice.PURSE, "hom_sau_co_lai", D.purse(L))
	# Bỏ giữa ván mất cược, máy quay và HUD trả lại.
	g0 = Game.gold
	D.start(0)
	await _until(w, func() -> bool: return D.phase in ["ho", "nghi"], 30.0)
	D.leave()
	await _until(w, func() -> bool: return not D.on())
	await w._wait(0.3)
	_ok(not D.on() and Game.gold == g0 - int(bets[0]) and ch.camera.current and w.hud.visible and ch.human.position.length() < 0.05 and not T.busy(), "dung_day_tra_lai_het", [Game.gold - g0, ch.camera.current, ch.human.position])
	var ok := await _walk(w, (L["xf"] as Transform3D) * Vector3(1.0, 0, 3.0), 0.5)
	_ok(ok, "roi_ban_di_duoc")


# ---------- uong ----------

static func _uong(w: Node) -> void:
	var T := inn(w)
	var isl: Island = _inns(w)[0]
	_no_drunk(isl)
	var L := await _inside(w, isl, 20.0)
	var ch: PlayerCharacter = w.character
	Game.gold = 50
	ch.hp = 50.0
	T.tipsy = 0.0
	_ok(T._can_order(ch.global_position), "dung_quay_goi_duoc")
	var ev := InputEventAction.new()
	ev.action = "plant"
	ev.pressed = true
	Input.parse_input_event(ev)
	await w._wait(0.2)
	_ok(Game.gold == 50 - T.rum_price(L) and T.busy(), "goi_ruou_tru_tien", Game.gold)
	await w._wait(2.6)
	var m := TavernCrowd.mouth(ch.human)
	var lip := ch.human.global_transform.affine_inverse() * (T._prop.global_transform * Vector3(0, 0.116, 0.04)) if T._prop != null else Vector3.INF
	print("MIENG ", m, " MEP CA ", lip)   # no-tr
	_ok(lip.distance_to(m) < 0.09, "ca_cham_mieng", lip.distance_to(m))
	await _until(w, func() -> bool: return not T.busy())
	_ok(T.tipsy > 0.2 and ch.hp > 50.0, "say_va_hoi_mau", [T.tipsy, ch.hp])
	T.tipsy = 1.0
	var roll := 0.0
	var out := (L["xf"] as Transform3D) * Vector3(1.0, 0, 3.0)
	var ok := await _walk(w, out, 0.5)
	for i in 60:
		await w.get_tree().process_frame
		roll = maxf(roll, absf(ch.pivot.rotation.z))
	_ok(ok and roll > 0.005 and roll < 0.12, "say_van_di_duoc", roll)
	T.tipsy = 0.004
	await w._wait(1.0)
	_ok(T.tipsy == 0.0 and ch.pivot.rotation.z == 0.0, "tinh_thi_het", [T.tipsy, ch.pivot.rotation.z])


# ---------- tin ----------

static func _tin(w: Node) -> void:
	var T := inn(w)
	var isl: Island = _inns(w)[0]
	Game.tavern = {}
	Game.bottle_hints = []
	var L := await _inside(w, isl, 20.0)
	var g := T.rumor(L, "gia", 3)
	print("TIN GIA: ", g)   # no-tr
	var best: Array = w.halls.price_best()
	_ok(g != "" and best.any(func(r: Dictionary) -> bool: return g.contains(Economy.res_name(r["id"])) and g.contains(str(r["buy"]))), "gia_dung_cho", best.slice(0, 1))
	var f: Array = w.weather.forecast()
	var tr0 := T.rumor(L, "troi", 1)
	print("TIN TROI: ", tr0, " ", f)   # no-tr
	w.weather._spell = 0.0
	await w._wait(0.2)
	_ok(tr0 != "" and w.weather.state == str(f[0]), "troi_dung_nhu_tin", [w.weather.state, f[0]])
	w.weather.call("set_state", "clear", true)
	var b := T.rumor(L, "chai", 1)
	print("TIN CHAI: ", b)   # no-tr
	_ok(b != "" and Game.bottle_hints.size() == 1, "chai_khoanh_hai_do", Game.bottle_hints)
	var s := T.rumor(L, "tau", 5)
	print("TIN TAU: ", s, " ", Tavern.ledger()["tau"])   # no-tr
	_ok(s != "" and not (Tavern.ledger()["tau"] as Dictionary).is_empty(), "tin_tau", s)
	# Đứng cạnh bàn đang nói chuyện thì nghe được, một bàn một chuyện mỗi ngày.
	var ch: PlayerCharacter = w.character
	ch.place((L["xf"] as Transform3D) * Vector3(-1.55, 0.08, 1.9), 0.0)
	T.log_.clear()
	var got := await _until(w, func() -> bool: return T.log_.any(func(q: Array) -> bool: return q[0] == "tin"), 12.0)
	_ok(got, "nghe_lom_canh_ban", T.log_)
	var k := T.log_.filter(func(q: Array) -> bool: return q[0] == "tin" and true).size()
	await w._wait(6.0)
	_ok(k == 1 and T._told(L, 2), "moi_ban_mot_chuyen", [k, Tavern.ledger()["tin"]])
	# Lái tàu tới đúng chỗ thì con tàu hàng có thật.
	var tau: Dictionary = Tavern.ledger()["tau"]
	if tau.is_empty():
		T.rumor(L, "tau", 5)
		tau = Tavern.ledger()["tau"]
	var at := Vector3(float(tau["x"]), 0, float(tau["z"]))
	w._enter_sail()
	w._spawn_t = 0.0
	w.player_ship.global_position = at + Vector3(700, 0, 0)
	w.player_ship.velocity = Vector3.ZERO
	var near := await _until(w, func() -> bool: return w.enemies.any(func(e: Variant) -> bool: return is_instance_valid(e) and (e as Node3D).global_position.distance_to(at) < 420.0 and str(e.get("faction")) == "merchant"), 30.0)
	_ok(near, "tau_hang_co_that", w.enemies.map(func(e: Node3D) -> String: return "%s %d" % [e.get("faction"), e.global_position.distance_to(at)]))
	w._spawn_t = 1e9
	for e_v: Variant in w.enemies.duplicate():
		(e_v as Node).queue_free()
	w.enemies.clear()


# ---------- danh ----------

static var _bot_clash := 0
static var _bot_why := ""


## Người chơi máy: lại gần kẻ đang đánh gần nhất rồi đấm.
static func _bot(w: Node, B: TavernBrawl, limit: float, fight := true) -> float:
	var ch: PlayerCharacter = w.character
	var t := 0.0
	var n := 0
	_bot_clash = 0
	while B.on and t < limit:
		await w.get_tree().physics_frame
		t += w.get_physics_process_delta_time()
		n += 1
		if n % 6 == 0 and B.on:
			var q := _clash(B.inn, B.L)
			if q != "":
				_bot_clash += 1
				_bot_why = q
		var f := B._aim(ch, 9.0)
		if f == null or not fight:
			Input.action_release("move_fwd")
			continue
		var to := f.global_position - ch.global_position
		ch.cam_yaw = atan2(to.x, to.z) + PI
		if Vector2(to.x, to.z).length() > 1.05:
			Input.action_press("move_fwd")
		else:
			Input.action_release("move_fwd")
			ch.attack()
	Input.action_release("move_fwd")
	return t


static func _pick_foe(T: Tavern, L: Dictionary) -> HallCrowd.Clerk:
	for c_v: Variant in T.crowd(L).people:
		var c := c_v as HallCrowd.Clerk
		if is_instance_valid(c) and c.state == "lam" and c.jobs.has("dung") and not T.crowd(L)._seated(c.st) and c.ko_t <= 0.0:
			return c
	return null


static func _beside(w: Node, T: Tavern, L: Dictionary, c: Node3D) -> void:
	var cr := T.crowd(L)
	var p := cr._lp(c.global_position)
	var best := p
	for i in 24:
		var q := p + Vector2.from_angle(i * TAU / 24.0) * 0.95
		if not cr.grid.is_point_solid(cr._cell(q)) and cr.path(p, q).size() < 14 and cr.people.all(func(o: Node3D) -> bool: return cr._lp(o.global_position).distance_to(q) > 0.6):
			best = q
			break
	var g := cr._gp(best)
	var ch: PlayerCharacter = w.character
	ch.place(g + Vector3(0, 0.05, 0), atan2(c.global_position.x - g.x, c.global_position.z - g.z))


static func _danh(w: Node) -> void:
	var T := inn(w)
	var B := T.brawl
	var isl: Island = _inns(w)[0]
	var ch: PlayerCharacter = w.character
	Game.tavern = {}
	Game.notoriety = 0.0
	var L := await _inside(w, isl, 20.0)
	(Tavern.ledger()["say"] as Dictionary)[Tavern.port_of(L)] = int(Game.day_count)
	var c := _pick_foe(T, L)
	_ok(c != null, "co_nguoi_de_danh")
	_beside(w, T, L, c)
	await w._wait(0.3)
	Game.gold = 100
	Game.morale = 50.0
	ch.armed = false
	ch.max_hp = 400.0
	ch.hp = 400.0
	ch.attack()
	_ok(not ch.armed, "tay_khong_la_dam")
	await _until(w, func() -> bool: return B.on, 2.0)
	_ok(B.on and B.foes.size() >= 2 and B.foes.size() <= 3, "tran_dau_co_hai_ba_nguoi", B.foes.size())
	var clash := ""
	var n0 := B.foes.size()
	var t := await _bot(w, B, 60.0)
	print("DANH ", snappedf(t, 0.1), "s, con ", B.foes.size(), " mau ", ch.hp, " do vang ", B._flung.size(), " vang ", Game.gold, " tinh than ", Game.morale)   # no-tr
	_ok(not B.on and B.out.size() == n0, "thang_tran", B.out.size())
	_ok(Game.gold == 100 + TavernBrawl.PRIZE[int(L["h"]["inn"])] and Game.morale > 50.0, "thang_co_tien_va_tieng", [Game.gold, Game.morale])
	_ok(B.out.all(func(o: Variant) -> bool: return is_instance_valid(o) and not (o as HallCrowd.Clerk).dead and (o as HallCrowd.Clerk).ko_t > 0.0), "nga_chu_khong_chet")
	_ok(B._flung.size() > 0, "do_tren_ban_vang", B._flung.size())
	_ok(Game.notoriety == 0.0, "dam_nhau_khong_bi_truy_na", Game.notoriety)
	var lay := 0.0
	await w._wait(1.5)
	for o: HallCrowd.Clerk in B.out:
		var sc := T.crowd(L)._lay_score(o, T.crowd(L)._lp(o.global_position), o.rotation.y - T.crowd(L).xf.basis.get_euler().y, LayBody.DOWN, false)
		print("  NAM ", T.crowd(L)._lp(o.global_position), " lech ", snappedf(sc, 0.01), " troi ", snappedf(((o.get_meta("lay") as Array)[0][0] as Vector3).distance_to(o.global_transform * (LayBody.DOWN[0][0] as Vector3)), 0.01))   # no-tr
		lay = maxf(lay, sc)
	_ok(lay < 0.12, "nam_khong_lan_do", lay)
	var t0 := Time.get_ticks_usec()
	for i in 5:
		T.crowd(L).lay_in(w.character, (L["xf"] as Transform3D) * Vector3(-1.0 + 0.7 * i, 0, -0.6 + 0.4 * i), 0.7 * i, LayBody.DOWN)
	print("TIM CHO NAM ", (Time.get_ticks_usec() - t0) / 5000.0, " ms")   # no-tr
	_ok(_bot_clash <= 2, "danh_khong_lan_nhau", [_bot_clash, _bot_why])
	w.test_speed = 4.0
	await _until(w, func() -> bool: return B.out.all(func(o: Variant) -> bool: return not is_instance_valid(o) or (o as HallCrowd.Clerk).ko_t <= 0.0), 60.0)
	w.test_speed = 1.0
	_ok(B.out.all(func(o: Variant) -> bool: return is_instance_valid(o) and (o as HallCrowd.Clerk).ko_t <= 0.0), "roi_dung_day")
	# Đỡ đòn.
	T.log_.clear()
	c = _pick_foe(T, L)
	if c == null:
		c = T.crowd(L).people.filter(func(o: HallCrowd.Clerk) -> bool: return o.jobs.has("dung") and o.ko_t <= 0.0)[0]
	_beside(w, T, L, c)
	ch.hp = 400.0
	B.start(L, T.crowd(L), c)
	var hp0 := ch.hp
	var tt := 0.0
	while tt < 14.0 and not T.log_.any(func(q: Array) -> bool: return q[0] == "do"):
		await w.get_tree().physics_frame
		tt += w.get_physics_process_delta_time()
		var th: Variant = B._turn
		var s: Dictionary = B._s.get(th, {}) if th != null else {}
		if not s.is_empty():
			var to: Vector3 = (th as Node3D).global_position - ch.global_position
			ch.yaw = atan2(to.x, to.z)
		if not s.is_empty() and str(s["ph"]) == "dam" and float(s["t"]) > float(s["m"][2]) - 0.12:
			Input.action_press("block")
		elif s.is_empty() or str(s["ph"]) != "dam":
			Input.action_release("block")
	Input.action_release("block")
	_ok(T.log_.any(func(q: Array) -> bool: return q[0] == "do"), "do_dung_nhip", [hp0 - ch.hp, tt])
	# Thua: đứng yên chịu đòn.
	Game.gold = 300
	ch.max_hp = 100.0
	ch.hp = 30.0
	t = await _bot(w, B, 40.0, false)
	await _until(w, func() -> bool: return T.log_.any(func(q: Array) -> bool: return q[0] == "thua"), 8.0)
	await w._wait(0.5)
	print("THUA sau ", snappedf(t, 0.1), "s vang ", Game.gold, " mau ", ch.hp, " cho ", (L["inv"] as Transform3D) * ch.global_position)   # no-tr
	_ok(not B.on and T.log_.any(func(q: Array) -> bool: return q[0] == "thua"), "thua_tran", T.log_)
	_ok(ch.alive and T.floor_of(L, ch.global_position) < 0 and ((L["inv"] as Transform3D) * ch.global_position).z < 9.0, "tinh_day_ngoai_cua", (L["inv"] as Transform3D) * ch.global_position)
	_ok(Game.gold >= 300 - TavernBrawl.LOSS and Game.gold < 300 and ch.hp >= 39.0, "mat_it_tien", [Game.gold, ch.hp])
	await w._wait(4.0)
	var ok := await _walk(w, ch.global_position + (L["xf"] as Transform3D).basis * Vector3(0, 0, 3.0), 0.7)
	_ok(ok, "tinh_day_di_duoc")
	# Gã say: tới gây sự, mời rượu thì thôi.
	Game.tavern = {}
	L = await _inside(w, isl, 20.0)
	var dr: HallCrowd.Clerk = null
	for c_v: Variant in T.crowd(L).people:
		if (c_v as HallCrowd.Clerk).jobs == ["dung"]:
			dr = c_v
	_ok(dr != null, "co_ga_say")
	dr.row["say"] = true
	B._wait = 13.5
	ch.place((L["xf"] as Transform3D) * Vector3(1.0, 0.08, 2.6), 0.0)
	Game.gold = 100
	var came := await _until(w, func() -> bool: return str(B._drunk.get("ph", "")) == "gay", 25.0)
	_ok(came, "ga_say_toi_gay_su", B._drunk.get("ph", ""))
	if came:
		w._update_foot()
		print("GOI Y ", w._foot_opt.get("text", ""))   # no-tr
		B.treat(L)
		_ok(Game.gold == 100 - T.rum_price(L) * 2 and B._drunk.is_empty() and not B.on, "moi_ruou_thi_thoi", Game.gold)


# ---------- kiem ----------

static func _kiem(w: Node) -> void:
	var T := inn(w)
	var isl: Island = _inns(w)[0]
	var ch: PlayerCharacter = w.character
	Game.tavern = {}
	Game.notoriety = 0.0
	var L := await _inside(w, isl, 20.0)
	(Tavern.ledger()["say"] as Dictionary)[Tavern.port_of(L)] = int(Game.day_count)
	var c := _pick_foe(T, L)
	_beside(w, T, L, c)
	await w._wait(0.3)
	var ev := InputEventAction.new()
	ev.action = "weapon_melee"
	ev.pressed = true
	Input.parse_input_event(ev)
	await w._wait(0.2)
	_ok(ch.armed, "phim_1_rut_kiem")
	ch.max_hp = 100.0
	ch.hp = 100.0
	for i in 3:
		ch.attack()
		await w._wait(0.7)
	print("CHEM truy na ", Game.notoriety, " mau ", c.hp if is_instance_valid(c) else 0.0, " state ", c.state if is_instance_valid(c) else "")   # no-tr
	_ok(Game.notoriety > 0.0, "chem_nguoi_bi_truy_na", Game.notoriety)
	_ok(not T.brawl.on, "co_kiem_khong_phai_au_da")
	var fl := 0
	for c_v: Variant in T.crowd(L).people:
		if is_instance_valid(c_v) and (c_v as HallCrowd.Clerk).flee_t > 0.0:
			fl += 1
	_ok(fl >= 3, "khach_hoang_chay", fl)
	var clash := 0
	var why := ""
	for i in 240:
		await w.get_tree().physics_frame
		var q := _clash(T, L)
		if q != "":
			clash += 1
			why = q
	_ok(clash < 12, "chay_khong_lan_nhau", [clash, why])


# ---------- luu ----------

static func _luu(w: Node) -> void:
	Game.tavern = {}
	var A := Tavern.ledger()
	A["xx"]["binh_minh"] = [3, 40]
	A["danh"] = [3, 1]
	A["say"]["kim_sa"] = 2
	A["tin"]["kim_sa:2"] = 3
	A["tau"] = {"x": 100.5, "z": -20.0, "day": 3}
	var before := var_to_str(Game.tavern)
	var txt := JSON.stringify(Game.save_data())
	Game.tavern = {}
	Game.apply_save(JSON.parse_string(txt))
	_ok(var_to_str(Game.tavern) == before, "luu_nguyen_ven", Game.tavern)
	var d: Dictionary = JSON.parse_string(txt)
	d.erase("tavern")
	Game.apply_save(d)
	_ok(Tavern.ledger() == {"xx": {}, "danh": [-1, 0], "say": {}, "tin": {}, "tau": {}}, "save_cu_nap_duoc", Game.tavern)
	d["tavern"] = {"xx": {"a": 1, "b": ["x", 2], "c": [1, 5]}, "danh": "hu", "say": [1], "tin": {"q": "z"}, "tau": {"x": 1}}
	Game.apply_save(d)
	_ok((Tavern.ledger()["xx"] as Dictionary).size() == 1 and (Tavern.ledger()["tau"] as Dictionary).is_empty(), "luu_rac", Game.tavern)
	d["tavern"] = [1, 2]
	Game.apply_save(d)
	_ok((Tavern.ledger()["xx"] as Dictionary).is_empty(), "luu_sai_kieu")
	# Chết khi đang ngồi bàn xúc xắc: không kẹt máy quay, về được.
	var T := inn(w)
	var isl: Island = _inns(w)[0]
	_no_drunk(isl)
	var L := await _inside(w, isl, 20.0)
	Game.gold = 100
	T.dice.sit(L)
	await _until(w, func() -> bool: return T.dice.phase == "cuoc")
	w.character.hurt(9999.0, null, "sword")
	await w._wait(0.5)
	_ok(not T.dice.on() and not T.busy() and w.hud.visible, "chet_khi_dang_choi", T.dice.phase)
	var t := 0.0
	while (w._dead or not w.character.alive) and t < 15.0:
		await w._wait(0.25)
		t += 0.25
		if w.hud.modal != "" and t > 6.0:
			break
	w.hud.close_modal()


# ---------- viec: ảnh lúc đang làm ----------

static func _viec(w: Node) -> void:
	var T := inn(w)
	var goc := OS.get_environment("GM_GOC")
	var ks := OS.get_environment("GM_KIEU")
	var isl: Island = _inns(w)[0]
	for i: Island in _inns(w):
		if ks != "" and str(Tavern.style(i)) == ks:
			isl = i
			break
	await _go(w, isl)
	_no_drunk(isl)
	var ch: PlayerCharacter = w.character
	var cam := Camera3D.new()
	cam.near = 0.03
	cam.fov = 60.0
	w.add_child(cam)
	if goc == "" or goc.split(",").has("xx"):
		var L := await _inside(w, isl, 21.0)
		var D := T.dice
		Game.gold = 230
		ch.place((L["xf"] as Transform3D) * Vector3(1.7, 0.08, 1.9), 0.0)
		await w._wait(1.2)
		await w._shot("xx0_moi")
		D.sit(L)
		await w._wait(1.2)
		await w._shot("xx1_ngoi")
		await _until(w, func() -> bool: return D.phase == "cuoc")
		await w._wait(1.6)
		await w._shot("xx2_cuoc")
		D.start(1)
		await _until(w, func() -> bool: return D.phase == "mo" and bool(D._throw["out"]))
		await w._wait(0.35)
		await w._shot("xx3_mo_lan")
		await _until(w, func() -> bool: return D.phase == "lac", 20.0)
		await w._wait(0.8)
		await w._shot("xx4_lac")
		await _until(w, func() -> bool: return D.phase in ["ho", "nghi"], 20.0)
		D.phase = "ho"
		D._t = 0.0
		D.bid = []
		D.his = [3, 5, 5, 1, 6]
		D._place("foe", D.his)
		await w._wait(0.75)
		await w._shot("xx5_he")
		await w._wait(1.6)
		D.bid = [2, 5, false]
		D.want = [3, 5]
		D._say("2 con 5.")   # no-tr
		await w._wait(0.8)
		await w._shot("xx6_ho")
		Input.action_press("jump")
		await w._wait(0.9)
		await w._shot("xx7_xem")
		Input.action_release("jump")
		await w._wait(0.5)
		D.open_cups()
		await w._wait(1.8)
		await w._shot("xx8_lat")
		# Nhìn từ ngoài: hai người ngồi hai bên bàn.
		await w._wait(2.0)
		D._drop_ui()
		D.phase = "lac"
		D._t = 0.0
		w.hud.visible = false
		cam.global_position = (L["xf"] as Transform3D) * Vector3(1.35, 1.65, 1.55)
		cam.look_at((L["xf"] as Transform3D) * Vector3(2.75, 0.85, 2.95))
		cam.current = true
		await w._wait(0.9)
		await w._shot("xx9_ngoai")
		D._end()
		ch.camera.current = true
		w.hud.visible = true
	if goc == "" or goc.split(",").has("uong"):
		var L := await _inside(w, isl, 21.0)
		Game.gold = 100
		T.order(L)
		cam.global_position = (L["xf"] as Transform3D) * Vector3(-0.35, 1.55, -0.55)
		cam.look_at((L["xf"] as Transform3D) * Vector3(1.0, 1.25, -1.6))
		cam.current = true
		w.hud.visible = false
		for k: String in ["1", "2", "3"]:
			await w._wait(1.05)
			await w._shot("uong" + k)
		await w._wait(2.5)
		ch.camera.current = true
		w.hud.visible = true
		await w._wait(1.0)
		await w._shot("uong4_quay")
	if goc == "" or goc.split(",").has("danh"):
		var L := await _inside(w, isl, 21.0)
		var B := T.brawl
		var c := _pick_foe(T, L)
		_beside(w, T, L, c)
		ch.max_hp = 900.0
		ch.hp = 900.0
		await w._wait(0.8)
		ch.attack()
		await _until(w, func() -> bool: return B.on, 3.0)
		w.hud.visible = false
		var shots := 0
		var t := 0.0
		var next := 0.5
		while B.on and shots < 9 and t < 40.0:
			await w.get_tree().physics_frame
			t += w.get_physics_process_delta_time()
			var f := B._aim(ch, 9.0)
			if f != null:
				var to := f.global_position - ch.global_position
				if Vector2(to.x, to.z).length() > 1.05:
					ch.cam_yaw = atan2(to.x, to.z) + PI
					Input.action_press("move_fwd")
				else:
					Input.action_release("move_fwd")
					if shots % 3 != 2:
						ch.attack()
			if t > next:
				next = t + 1.13
				if shots % 2 == 0:
					var mid := ch.global_position + Vector3(0, 1.15, 0)
					var side := (L["xf"] as Transform3D).basis * Vector3([0.4, -1.2, 1.0, 0.0, -0.5][shots / 2], 0.55, 2.2)
					cam.global_position = mid + side
					cam.look_at(mid)
					cam.current = true
				else:
					ch.camera.current = true
				await w.get_tree().process_frame
				await w._shot("danh%d" % shots)
				shots += 1
		Input.action_release("move_fwd")
		ch.camera.current = true
		await w._wait(1.2)
		await w._shot("danh_xong")
		ch.max_hp = 100.0
		ch.hp = 100.0
		w.hud.visible = true
	cam.queue_free()
	_ok(true, "viec")
