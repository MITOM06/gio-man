extends RefCounted
## GM_SCENE=ab4 (AB4, 26/12): dân thường đánh trúng / bắn trúng được; truy nã chỉ tăng khi trúng người; chém hụt
## không lên sao; nổ súng thì dân hoảng loạn; người giữ việc của cảng không chết hẳn nên nhiệm vụ không kẹt.
## In từng mục "AB4 <tên> ok=..." rồi "AB4 OK" / "AB4 FAIL [...]".

const TOL := 0.08


static func run(w: Node) -> void:
	var bad: Array = []
	var ok := func(c: bool, tag: String, info := "") -> void:
		print("AB4 ", tag, " ok=", c, ("  (" + info + ")") if info != "" else "")
		if not c:
			bad.append(tag)
	var ch: PlayerCharacter = w.character
	w._general_t = 1e9
	w._spawn_t = 1e9
	var isl: Island = w.islands[0]
	w._do_land({"type": "port", "island": isl})
	await w._wait(2.0)
	var cr: Crowd = null
	for c_v: Variant in w.crowds:
		if (c_v as Crowd).isl == isl:
			cr = c_v
	for i in 40:
		if cr != null and cr.ready_done:
			break
		await w._wait(0.25)
	if cr == null or not cr.ready_done:
		print("AB4 FAIL [khong_co_dam_dong]")
		return
	var civ: Variant = w.get("civ")
	ok.call(civ != null, "co_bo_xu_ly_dan")
	var tc := isl.surface_point(isl.town_center.x, isl.town_center.y)
	ch.place(tc + Vector3(0, 0.3, 0), 0.0)
	await w._wait(1.0)
	var people0 := cr.people.size()
	print("AB4 dan=", people0, " npc=", isl.npcs.size())

	# ---------- 1. Chém hụt: không lên sao; người đứng sát chỉ giật mình ----------
	Game.notoriety = 0.0
	var spot := _lonely_spot(cr, isl)
	ch.place(spot + Vector3(0, 0.15, 0), 0.0)
	await w._wait(0.4)
	var hp_sum := _hp_sum(cr)
	for k in 3:
		ch.stamina = 1.0
		ch.attack()
		await w._wait(0.75)
	ok.call(Game.notoriety <= 0.001, "chem_hut_khong_len_sao", "truy nã %.2f" % Game.notoriety)
	ok.call(absf(_hp_sum(cr) - hp_sum) < 0.01 and cr.people.size() == people0, "chem_hut_khong_ai_bi_thuong")
	# Đứng sát một người, quay lưng lại mà vung kiếm: người đó giật mình né ra, vẫn không lên sao.
	_calm(cr)
	var t0 := _pick(cr, ["walker"], [])
	_freeze(t0)
	_put(w, cr, isl, t0, 2.2, true)
	await w._wait(0.3)
	Game.notoriety = 0.0
	var hp0 := float(_val(t0, "hp", 0.0))
	ch.stamina = 1.0
	ch.attack()
	await w._wait(0.6)
	ok.call(is_instance_valid(t0) and t0.flee_t > 0.0 and float(_val(t0, "hp", -1.0)) == hp0 and Game.notoriety <= 0.001,
		"dung_sat_giat_minh_khong_len_sao", "flee %.1f truy nã %.2f" % [t0.flee_t if is_instance_valid(t0) else -1.0, Game.notoriety])

	# ---------- 2. Chém trúng: bị thương, lên sao; chém chết lên nhiều hơn, xác nằm lại không xuyên vật ----------
	await w._wait(2.5)
	_calm(cr)
	Game.notoriety = 0.0
	var t1 := _pick(cr, ["walker"], [t0])
	_freeze(t1)
	_put(w, cr, isl, t1, 1.3)
	await w._wait(0.3)
	hp0 = float(_val(t1, "hp", 0.0))
	var n_hurt := int(w.civ.stats.hurt)
	ch.stamina = 1.0
	ch.attack()
	await w._wait(0.7)
	# Nhát chém rộng có thể trúng hai người đứng sát nhau: tính mức truy nã cho mỗi người.
	var gain_hurt := Game.notoriety / maxf(1.0, float(int(w.civ.stats.hurt) - n_hurt))
	ok.call(is_instance_valid(t1) and float(_val(t1, "hp", hp0)) < hp0 and not bool(_val(t1, "dead", false)), "chem_trung_bi_thuong",
		"máu %.0f -> %.0f" % [hp0, float(_val(t1, "hp", hp0)) if is_instance_valid(t1) else -1.0])
	ok.call(gain_hurt >= 0.3 and Game.wanted_stars() >= 1, "chem_trung_len_sao", "truy nã %.2f" % gain_hurt)
	await w._wait(1.0)
	_calm(cr)
	Game.notoriety = 0.0
	var t2 := _pick(cr, ["walker"], [t0, t1])
	_freeze(t2)
	t2.set("hp", 5.0)
	_put(w, cr, isl, t2, 1.3)
	await w._wait(0.3)
	ch.stamina = 1.0
	ch.attack()
	await w._wait(0.7)
	var gain_kill := Game.notoriety
	ok.call(is_instance_valid(t2) and bool(_val(t2, "dead", false)) and not cr.people.has(t2), "chem_chet")
	ok.call(gain_kill >= 0.8 and gain_kill > gain_hurt + 0.2, "giet_len_sao_nhieu_hon", "giết %.2f, đả thương %.2f" % [gain_kill, gain_hurt])
	await w._wait(1.5)
	ok.call(is_instance_valid(t2) and t2.human.current() == Human.A_DEATH, "nga_co_dong_tac")
	ok.call(_corpse_clear(w, cr, isl, t2), "xac_khong_xuyen_vat")
	await _snap(w, "xac")
	var corpse_at := t2.global_position if is_instance_valid(t2) else Vector3.ZERO
	await w._wait(3.0)
	ok.call(is_instance_valid(t2) and t2.visible and t2.global_position.distance_to(corpse_at) < 0.05, "xac_nam_lai")

	# ---------- 3. Bắn chỉ thiên: dân hoảng loạn, không lên sao, lát sau yên lại ----------
	Civilians.lying.clear()      # xác của phần trước: ai đi ngang thấy thì chạy tiếp (đúng), nhưng phần này chỉ đo tiếng súng
	_calm(cr)
	Game.notoriety = 0.0
	ch.place(tc + Vector3(0, 0.3, 0), 0.0)
	await w._wait(0.6)
	_calm(cr)
	var near_n := 0
	for c_v: Variant in cr.people:
		if is_instance_valid(c_v) and (c_v as Crowd.Citizen).kind != "guard" and (c_v as Node3D).global_position.distance_to(ch.global_position) < 30.0:
			near_n += 1
	var n_before := cr.people.size()
	hp_sum = _hp_sum(cr)
	Input.action_press("aim")
	await w._wait(0.4)
	ch.cam_pitch = 0.85
	await w._wait(0.3)
	ch.reload_t = 0.0
	ch.shoot()
	var fired := ch.reload_t > 0.0
	Input.action_release("aim")
	await w._wait(0.5)
	await w._shot("hoang_loan")
	var fleeing := 0
	for c_v: Variant in cr.people:
		if is_instance_valid(c_v) and (c_v as Crowd.Citizen).flee_t > 0.0:
			fleeing += 1
	ok.call(fired, "da_no_sung")
	ok.call(near_n > 0 and fleeing >= maxi(1, near_n / 2), "ban_chi_thien_dan_hoang_loan", "chạy %d / gần %d" % [fleeing, near_n])
	ok.call(Game.notoriety <= 0.001, "ban_chi_thien_khong_len_sao", "truy nã %.2f" % Game.notoriety)
	ok.call(_hp_sum(cr) >= hp_sum - 0.01 and cr.people.size() == n_before, "ban_chi_thien_khong_ai_trung")     # người bị thương từ trước đang lành dần
	await w._wait(15.0)
	fleeing = 0
	for c_v: Variant in cr.people:
		if is_instance_valid(c_v) and (c_v as Crowd.Citizen).flee_t > 0.0:
			fleeing += 1
	ok.call(fleeing == 0 and cr.people.size() == n_before, "lat_sau_yen_lai", "còn chạy %d" % fleeing)

	# ---------- 4. Bắn trúng dân: chết, lên sao; tường chắn thì không trúng ----------
	_calm(cr)
	Game.notoriety = 0.0
	var t3 := _pick(cr, ["walker"], [t0, t1])
	_freeze(t3)
	_put(w, cr, isl, t3, 9.0)
	await w._wait(0.3)
	var eye := ch.global_position + Vector3(0, 1.5, 0)
	var chest := t3.global_position + Vector3(0, 1.05, 0)
	var box: StaticBody3D = w._test_box((eye + chest) * 0.5, Vector3(2.5, 4.0, 2.5))
	await w._wait(0.2)
	hp0 = float(_val(t3, "hp", 0.0))
	w.player_shot(eye, (chest - eye).normalized(), 70.0, 140.0)
	await w._wait(0.2)
	ok.call(is_instance_valid(t3) and not bool(_val(t3, "dead", false)) and float(_val(t3, "hp", 0.0)) == hp0 and Game.notoriety <= 0.001,
		"tuong_chan_dan_khong_trung")
	box.queue_free()
	await w._wait(0.3)
	# Nghe phát súng vừa rồi người này đã chạy đi: cho đứng lại, đặt người chơi sang chỗ có đường đạn trống.
	_calm(cr)
	_freeze(t3)
	_put(w, cr, isl, t3, 9.0)
	await w._wait(0.3)
	Game.notoriety = 0.0
	eye = ch.global_position + Vector3(0, 1.5, 0)
	chest = t3.global_position + Vector3(0, 1.05, 0)
	var shot_end: Vector3 = w.player_shot(eye, (chest - eye).normalized(), 70.0, 140.0)
	await w._wait(0.4)
	ok.call(is_instance_valid(t3) and bool(_val(t3, "dead", false)), "ban_trung_chet",
		"cách %.1f m, đạn dừng ở %.1f m" % [eye.distance_to(chest), eye.distance_to(shot_end)])
	ok.call(Game.notoriety >= 0.8, "ban_trung_len_sao", "truy nã %.2f" % Game.notoriety)
	await w._wait(1.3)
	ok.call(_corpse_clear(w, cr, isl, t3), "xac_bi_ban_khong_xuyen_vat")

	# ---------- 5. Người giữ việc không chết hẳn (nhiệm vụ không kẹt); dân có tên thì chết, sau có người thay ----------
	_calm(cr)
	Game.notoriety = 0.0
	var tav: Node3D = null
	var wright: Node3D = null
	var folk: Node3D = null
	for n: Node3D in isl.npcs:
		if n is Crowd.Citizen:
			continue
		match str(n.get("role")):
			"tavern":
				tav = n
			"shipwright":
				wright = n
			"villager":
				if folk == null:
					folk = n
	var bell: Node3D = null
	for i2: Island in w.islands:
		if str(i2.def.get("id", "")) == "vong_hai":
			for n2: Node3D in i2.npcs:
				if str(n2.get("display_name")) == "Người giữ gác chuông":   # no-tr
					bell = n2
	var ess := func(n: Node3D) -> bool: return civ != null and n != null and bool(civ.call("is_essential", n))
	ok.call(ess.call(tav) and ess.call(wright) and ess.call(bell) and not ess.call(folk), "nguoi_giu_viec_duoc_danh_dau",
		"quán %s, thợ %s, gác chuông %s, dân %s" % [ess.call(tav), ess.call(wright), ess.call(bell), ess.call(folk)])
	tav = wright      # chủ quán nay đứng sau quầy trong nhà (AN4): đánh thử thợ đóng tàu, cũng là người giữ việc
	tav.set("hp", 5.0)
	_put(w, cr, isl, tav, 1.3)
	await w._wait(0.3)
	ch.stamina = 1.0
	ch.attack()
	await w._wait(0.7)
	ok.call(float(_val(tav, "_down_t", 0.0)) > 0.0 and float(_val(tav, "_dead_t", -1.0)) < 0.0, "chu_quan_guc_khong_chet")
	ok.call(Game.notoriety >= 0.3, "danh_chu_quan_len_sao", "truy nã %.2f" % Game.notoriety)
	ok.call(not isl.npcs.has(tav), "dang_guc_khong_noi_chuyen_duoc")
	await w._wait(1.2)
	ok.call(_corpse_clear(w, cr, isl, tav), "nguoi_guc_khong_xuyen_vat")
	await _snap(w, "chu_quan_guc")
	tav.set("_down_t", 0.3)      # tua nhanh quãng nằm bất tỉnh
	await w._wait(3.0)
	Game.notoriety = 0.0
	ok.call(isl.npcs.has(tav) and float(_val(tav, "_down_t", 1.0)) <= 0.0 and float(_val(tav, "hp", 0.0)) > 30.0, "chu_quan_tinh_lai")
	_put(w, cr, isl, tav, 1.5)
	await w._wait(0.4)
	w._update_foot()
	ok.call((w._foot_opt as Dictionary).get("npc") == tav, "lai_moi_noi_chuyen_duoc", str((w._foot_opt as Dictionary).get("text", "")))
	w._interact()
	await w._wait(0.2)
	ok.call(str(w.hud.modal) != "", "mo_duoc_bang_hop_dong", str(w.hud.modal))
	w.hud.close_modal()
	# Dân có tên không giữ việc gì: chết thật, vắng người chơi một lúc thì có người khác tới thay.
	_calm(cr)
	Game.notoriety = 0.0
	folk.set("hp", 5.0)
	for key: String in ["_flee_t", "_cower_t", "_hit_t"]:      # vừa thấy chủ quán bị đánh nên còn đang chạy: cho đứng lại
		folk.set(key, 0.0)
	folk.set("_goal", folk.position)
	folk.set("_wait", 30.0)
	_put(w, cr, isl, folk, 1.3)
	await w._wait(0.3)
	ch.stamina = 1.0
	ch.attack()
	await w._wait(0.7)
	ok.call(float(_val(folk, "_dead_t", -1.0)) >= 0.0 and not isl.npcs.has(folk), "dan_co_ten_chet")
	await w._wait(1.2)
	ok.call(_corpse_clear(w, cr, isl, folk), "xac_dan_co_ten_khong_xuyen_vat")
	await _snap(w, "xac_dan_co_ten")
	folk.set("_dead_t", 9999.0)
	var out := Vector3(isl.port_dir.x, 0, isl.port_dir.y).normalized()
	ch.place(isl.pier_end - out * 4.0 + Vector3(0, 0.4, 0), 0.0)
	await w._wait(1.0)
	ok.call(isl.npcs.has(folk) and folk.visible and float(_val(folk, "_dead_t", 0.0)) < 0.0, "dan_co_ten_co_nguoi_thay",
		"cách %.0f m" % folk.global_position.distance_to(ch.global_position))
	# Thị trấn: người chơi đi khỏi thì có người mới tới thay chỗ người đã chết.
	var dead_n := people0 - cr.people.size()
	if cr.has_method("_repopulate"):
		cr.call("_repopulate")
	ok.call(dead_n > 0 and cr.people.size() == people0, "thi_tran_co_nguoi_moi", "chết %d, còn %d / %d" % [dead_n, cr.people.size(), people0])

	# ---------- 6. Trẻ con không bị thương; đánh lính tuần thì bị đánh trả ----------
	Game.notoriety = 0.0
	var kid := _pick(cr, ["kid"], [])
	if kid != null and civ != null:
		hp0 = float(_val(kid, "hp", 0.0))
		civ.call("_hit", kid, 80.0, kid.global_position + Vector3(1, 0, 0), "sword")
		ok.call(float(_val(kid, "hp", 0.0)) == hp0 and not bool(_val(kid, "dead", false)) and Game.notoriety <= 0.001, "tre_con_khong_sao")
	else:
		ok.call(false, "tre_con_khong_sao")
	ch.hp = 99999.0
	var gd := _pick(cr, ["guard"], [])
	_freeze(gd)
	_put(w, cr, isl, gd, 1.3)
	await w._wait(0.3)
	ch.stamina = 1.0
	ch.attack()
	await w._wait(0.8)
	var hostile := 0
	for f_v: Variant in cr.guards_fighting:
		if is_instance_valid(f_v) and (f_v as Fighter).alive and (f_v as Fighter).state == "combat":
			hostile += 1
	ok.call(hostile >= 1 and Game.notoriety >= 0.3, "danh_linh_tuan_bi_danh_tra", "lính đánh %d, truy nã %.2f" % [hostile, Game.notoriety])

	print("AB4 OK" if bad.is_empty() else "AB4 FAIL " + str(bad))


## Ảnh nhìn chếch từ bên (người nằm ngay trước mặt thì bị chính người chơi che). Chỉ chụp khi có GM_SHOT.
static func _snap(w: Node, tag: String) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	var ch: PlayerCharacter = w.character
	var yaw0 := ch.cam_yaw
	ch.cam_yaw += 1.0
	ch.cam_pitch = -0.5
	await w._wait(0.4)
	await w._shot(tag)
	ch.cam_yaw = yaw0
	ch.cam_pitch = -0.25


static func _val(n: Object, key: String, dflt: Variant) -> Variant:
	if not is_instance_valid(n):
		return dflt
	var v: Variant = n.get(key)
	return dflt if v == null else v


static func _hp_sum(cr: Crowd) -> float:
	var s := 0.0
	for c_v: Variant in cr.people:
		if is_instance_valid(c_v):
			s += float(_val(c_v, "hp", 0.0))
	return s


## Cho cả thị trấn đứng yên lại (hết chạy, hết khựng).
static func _calm(cr: Crowd) -> void:
	for c_v: Variant in cr.people:
		if is_instance_valid(c_v):
			(c_v as Crowd.Citizen).flee_t = 0.0


static func _freeze(c: Crowd.Citizen) -> void:
	if c == null:
		return
	c.flee_t = 0.0
	c.wait = 30.0
	c.path = []


static func _pick(cr: Crowd, kinds: Array, skip: Array) -> Crowd.Citizen:
	for c_v: Variant in cr.people:
		if is_instance_valid(c_v) and (c_v as Crowd.Citizen).kind in kinds and not skip.has(c_v):
			return c_v
	return null


## Mọi người đang đứng trong thị trấn (dân đám đông + dân có tên).
static func _everyone(cr: Crowd, isl: Island) -> Array:
	var out: Array = []
	for c_v: Variant in cr.people:
		if is_instance_valid(c_v):
			out.append(c_v)
	for n: Node3D in isl.npcs:
		if not out.has(n):
			out.append(n)
	return out


## Chỗ đứng trên phố mà người gần nhất cách 9–24 m (có người chứng kiến nhưng không ai trong tầm kiếm).
static func _lonely_spot(cr: Crowd, isl: Island) -> Vector3:
	var all := _everyone(cr, isl)
	var best := Vector3.ZERO
	var best_d := -1.0
	for n: Vector3 in cr.nodes:
		var d := 1e9
		for o: Node3D in all:
			d = minf(d, o.global_position.distance_to(n))
		if d < 24.0 and d > best_d:
			best_d = d
			best = n
	print("AB4 chỗ vắng: người gần nhất ", snappedf(best_d, 0.1), " m")   # no-tr
	return best


## Đặt người chơi cách target chừng dist, quay mặt vào (away = quay lưng lại). Ưu tiên chỗ không có ai khác trong tầm kiếm.
static func _put(w: Node, cr: Crowd, isl: Island, target: Node3D, dist: float, away := false) -> void:
	var tp := target.global_position
	var all := _everyone(cr, isl)
	var fallback := Vector3.INF
	var pick := Vector3.INF
	for i in 16:
		var a := TAU * i / 16.0
		var p := tp + Vector3(cos(a), 0, sin(a)) * dist
		p.y = cr.ground_y(p.x, p.z)
		if not cr._free_spot(p) or not cr._clear_line(p, tp) or absf(p.y - tp.y) > 0.6 or not isl.clear_at(Vector2(p.x - isl.position.x, p.z - isl.position.z), 0.4) \
				or w._solid_between(p + Vector3(0, 1.5, 0), tp + Vector3(0, 1.05, 0)):      # cột, quầy chắn đường đạn
			continue
		if fallback == Vector3.INF:
			fallback = p
		var crowded := false
		for o: Node3D in all:
			if o != target and o.global_position.distance_to(p) < 3.6:
				crowded = true
		if not crowded:
			pick = p
			break
	if pick == Vector3.INF:
		pick = fallback if fallback != Vector3.INF else tp + Vector3(dist, 0, 0)
	var to := tp - pick
	var face := atan2(to.x, to.z) + (PI if away else 0.0)
	w.character.place(pick + Vector3(0, 0.12, 0), face - PI)
	w.character.yaw = face


## Người nằm (chết / gục) không lấn khối của đảo, bàn ghế quán, không thò xuống nước, không nằm lơ lửng.
static func _corpse_clear(w: Node, cr: Crowd, isl: Island, n: Node3D) -> bool:
	if not is_instance_valid(n) or not n.has_meta("lay"):
		print("AB4   xác: không có dáng nằm")   # no-tr
		return false
	var good := true
	for q: Array in n.get_meta("lay"):
		var p: Vector3 = q[0]
		var r: float = q[1]
		var depth := isl.obstacle_depth(p.x, p.z, r)
		var gy := cr.ground_y(p.x, p.z)
		if depth > TOL:
			print("AB4   xác lấn khối của đảo ", snappedf(depth, 0.01), " m tại ", p)   # no-tr
			good = false
		if gy < 0.5 and not cr._on_pier(p.x, p.z):
			print("AB4   xác thò xuống nước tại ", p)   # no-tr
			good = false
		if absf(p.y - r - gy) > 0.45:
			print("AB4   xác lệch mặt đất ", snappedf(p.y - r - gy, 0.01), " m tại ", p)   # no-tr
			good = false
		for s: Array in (cr.get("solids") if cr.get("solids") != null else []):
			var c: Vector3 = s[0]
			if Vector2(p.x - c.x, p.z - c.z).length() < float(s[1]) + r - TOL:
				print("AB4   xác lấn bàn ghế quán tại ", p)   # no-tr
				good = false
	# Gốc người đã tới đúng chỗ nằm (không còn trượt).
	return good
