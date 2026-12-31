extends RefCounted
## AT1 + AT2 (đơn 31/12): GM_NOSAVE=1 GM_SCENE=at1 GM_PART=ban|cau|vong|gio|sao|cui (đo, chạy --headless)
## GM_PART=thu|buom|vach|vonganh (chụp: -w --resolution 1600x900, GM_SHOT=<thư mục>/x.png). GM_SHIP chọn tàu.

static var fails: Array = []


static func ok(good: bool, what: String, extra: Variant = "") -> void:
	print("AT1 ", "OK " if good else "FAIL ", what, " ", extra)   # no-tr
	if not good:
		fails.append(what)


static func wait(w: Node, sec: float) -> void:
	await w.get_tree().create_timer(sec).timeout


static func run(w: Node) -> void:
	fails = []
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	(w.get("weather") as Node).call("set_state", "clear", true)
	w.call("_test_ship")
	await wait(w, 0.5)
	for p: String in OS.get_environment("GM_PART").split(",", false):
		print("AT1 --- ", p)   # no-tr
		match p:
			"goc": _lanes(w)
			"dan": await _bullets(w)
			"nganh": await _yield_hunt(w)
			"cang": _exit_port(w)
			"no": await _prize(w)
			"moc": await _hooks(w)
			"manh": await _clue(w)
			"ngan": await _guard_stop(w)
			"ne": await _shun(w, "ne")
			"danh": await _shun(w, "danh")
			"vukhi": await _arms(w)
			"tauto": await _giants(w)
			"taufps": await _giant_fps(w)
			"bang": await _icebound(w)
			"cangmoi": await _new_ports(w)
			"tui": _pockets(w)
			"ket": await _penned(w)
			"mau": await _colours(w)
			"giat": await _shake(w)
			"sua": await _repairs(w, ["than", "buom"])
			"sua2": await _repairs(w, ["phao"])
			"sua3": await _repairs(w, ["het_do"])
			"ban": await _fire_while_boarding(w)
			"cau": await _pier(w)
			"vong": await _hammocks(w, false)
			"vonganh": await _hammocks(w, true)
			"gio": await _wind(w)
			"sao": _stars()
			"cui": await _low_cover(w)
			"thu": await _cold_animals(w)
			"buom": await _torn(w)
			"vach": await _bay(w)
	print("AT1 ", "ALL OK" if fails.is_empty() else "FAIL %d: %s" % [fails.size(), str(fails)])   # no-tr
	w.get_tree().quit()


static func cam(w: Node, at: Vector3, to: Vector3, fov := 55.0) -> Camera3D:
	var c := w.get_node_or_null("At1Cam") as Camera3D
	if c == null:
		c = Camera3D.new()
		c.name = "At1Cam"
		c.near = 0.05
		c.far = 6000.0
		w.add_child(c)
	c.fov = fov
	c.global_position = at
	c.look_at(to)
	c.current = true
	return c


# ---------- AT1.2 ----------

## AT2.8: bắn trừ đạn, hết thì đổi loại, hết sạch thì thôi; lưu / nạp giữ số đạn; sửa tàu trừ kho.
static func _bullets(w: Node) -> void:
	await w.call("_test_stand_on", (w.get("islands") as Array)[10])
	var ch: PlayerCharacter = w.get("character")
	Game.gun = "sung_ngan"
	Game.bullets = {"chi_ngan": 2, "thep_ngan": 1}
	Game.bullet_sel = {}
	var fire := func() -> void:
		ch.armed = false
		ch.aiming = true
		ch.reload_t = 0.0
		ch._act_t = 0.0
		ch.shoot()
	fire.call()
	ok(Bullets.count("chi_ngan") == 1, "ban_tru_mot_vien", Game.bullets)
	fire.call()
	fire.call()
	ok(Bullets.pick("sung_ngan") == "thep_ngan" and Bullets.count("thep_ngan") == 1, "het_thi_doi_loai", Game.bullets)
	fire.call()
	fire.call()
	ok(Bullets.count("chi_ngan") + Bullets.count("thep_ngan") == 0, "het_sach_khong_ban_duoc", Game.bullets)
	Game.gold = 100
	ok(Bullets.buy("doi_ngan", 10) == 10 and Game.gold == 60, "mua_o_cang", Game.gold)
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.save_data()))
	Game.bullets = {}
	Game.apply_save(d)
	ok(Bullets.count("doi_ngan") == 10, "luu_nap", Game.bullets)
	d.erase("bullets")
	Game.apply_save(d)
	ok(Bullets.count("chi_ngan") == Bullets.START, "save_cu_duoc_cap_san", Game.bullets)
	await wait(w, 0.2)


## AT2.6: tàu cướp ở xa thì lánh ra khi mình đi săn, ở sát thì vẫn đánh.
static func _yield_hunt(w: Node) -> void:
	var ps: Ship = w.get("player_ship")
	var h: Node = w.get("hunt")
	var z: Dictionary = Hunt.ZONES[0]
	ps.global_position = z["pos"]
	w.call("_enter_sail")
	await wait(w, 0.3)
	w.call("_test_hunt_ship")
	await wait(w, 0.5)
	ps = w.get("player_ship")
	ps.global_position = z["pos"]
	h.call("start", z)
	ok(bool(w.call("hunting")), "dang_san")
	var far: Ship = w.call("_spawn_enemy", false, "pirate", ps.global_position + Vector3(480, 0, 0), "", 1)
	var near: Ship = w.call("_spawn_enemy", false, "pirate", ps.global_position + Vector3(0, 0, 170), "", 1)
	ps.max_hp = 1e7
	ps.hp = 1e7
	var d0 := far.global_position.distance_to(ps.global_position)
	Engine.time_scale = 3.0
	await wait(w, 40.0)
	Engine.time_scale = 1.0
	var d1 := far.global_position.distance_to(ps.global_position)
	ok(d1 > d0 + 60.0, "tau_xa_lanh_ra", "%d -> %d m" % [d0, d1])
	ok(near.global_position.distance_to(ps.global_position) < 345.0 and ps.hp < ps.max_hp, "tau_sat_van_danh", "%d m, trung %d" % [near.global_position.distance_to(ps.global_position), ps.max_hp - ps.hp])


static func _exit_port(w: Node) -> void:
	var ps: Ship = w.get("player_ship")
	w.call("_enter_sail")
	var isls: Array = w.get("islands")
	var bad := 0
	for i in isls.size():
		if (isls[i] as Island).has_port:
			ps.global_position = (isls[i] as Island).mooring.origin + Vector3(30, 0, 30)
			bad += 0 if int(w.call("nearest_port")) == i else 1
	ok(bad == 0, "cang_gan_nhat_dung", bad)
	Game.save_game()
	var d: Dictionary = Game.save_data()
	ok(d.has("exit_port") and d.has("last_port"), "co_ghi_vao_save", d.get("exit_port"))


## AT3.1 + AT3.2: cảnh quăng móc, bị quăng móc, lục đồ trên tàu vừa chiếm, cảnh phóng về, nổ.
static func _hooks(w: Node) -> void:
	var cs: Cutscene = w.get("cutscene")
	for by_foe: bool in [false, true]:
		await w.call("_b2_reset", OS.get_environment("GM_SHIP") if OS.has_environment("GM_SHIP") else "thuyen_chai")
		var e0: Ship = await w.call("_b2_foe", 2, 30.0)
		cs.enabled = true
		w.call("_start_boarding", e0, true, by_foe)
		var tag := "hooked" if by_foe else "hook"
		ok(cs.state == tag, "canh_" + tag, cs.state)
		for i in 3:
			while cs.state == tag and cs._t < [1.0, 3.0, 3.8][i]:
				await w.get_tree().process_frame
			if cs.state == tag:
				await w.call("_shot", "%s_%d" % [tag, i])
		var guard := 0
		while cs.holding() and guard < 80:
			guard += 1
			await wait_real(w, 0.1)
		ok(not cs.holding() and not w.get_tree().paused and w.call("hauling"), "xong_%s_danh_tiep" % tag)
		cs.enabled = false
		w.call("_end_boarding", false)
		await wait(w, 0.3)


static func _prize(w: Node) -> void:
	var cs: Cutscene = w.get("cutscene")
	await w.call("_b2_reset", "thuyen_chai")
	var ps: Ship = w.get("player_ship")
	var e: Ship = await w.call("_b2_foe", 2)
	w.call("_start_boarding", e)
	await wait(w, 0.5)
	w.call("_enter_sail")
	w.call("_end_boarding", true)
	await wait(w, 0.5)
	var ch: PlayerCharacter = w.get("character")
	var side := 1.0 if (e.global_position - ps.global_position).dot(ps.right()) > 0.0 else -1.0
	ok(w.call("boarding_partner", ps, side) == e, "leo_sang_duoc")
	w.call("_enter_deck", Vector3.ZERO, 0.0)
	ch.enter_ship(e, ShipLayout.gangway(e.prof, -side), "deck", 0.0)
	await wait(w, 0.4)
	# Dời tới cạnh từng món đồ trên tàu đó, phòng nào cũng phải lục được một lần.
	var gold := Game.gold
	var seen := {}
	for m: Dictionary in e.obstacles + (e.built.get("obstacles_hold", []) as Array):
		if not m.has("n"):
			continue
		var hold := int(m.level) > 0
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var at := Vector3(float(m.x) + d.x * (float(m.hx) + 0.45), float(m.y0), float(m.z) + d.y * (float(m.hz) + 0.45))
			if hold:
				at.y = ShipLayout.level_y(e.prof, int(m.level))
			else:
				at.y = ShipLayout.floor_y(e.prof, at.x, at.z)
			ch.local = at
			ch.level = "hold" if hold else "deck"
			var o := PrizeSearch.option(ch)
			if not o.is_empty() and not seen.has(o["key"]):
				seen[o["key"]] = str(o["kind"])
				var text := PrizeSearch.take(e, str(o["key"]), str(o["kind"]))
				print("AT1   luc ", o["kind"], ": ", text)
	ok(seen.size() >= 2 and Game.gold > gold, "luc_duoc_do", seen)
	ch.enter_ship(e, ShipLayout.gangway(e.prof, -side), "deck", 0.0)
	await wait(w, 0.4)
	await w.call("_shot", "dem_gio")
	cs.enabled = true
	var fuse := e.get_meta("doomed") as DoomedFuse
	fuse.t = DoomedFuse.FUSE - 0.2
	var hp0 := ps.hp
	var hp1 := ch.hp
	await wait(w, 0.5)
	ok(cs.state == "escape", "canh_phong_ve", cs.state)
	for i in 4:
		while cs.state == "escape" and cs._t < [0.55, 1.2, 1.6, 2.3][i]:
			await w.get_tree().process_frame
		if cs.state == "escape":
			await w.call("_shot", "escape_%d" % i)
	var g2 := 0
	while cs.holding() and g2 < 80:
		g2 += 1
		await wait_real(w, 0.1)
	await wait(w, 0.4)
	await w.call("_shot", "escape_no")
	ok(ch.ship == ps and ch.active and ch.alive, "da_ve_tau_minh")
	ok(ps.hp < hp0 and not ps.sinking and e.sinking, "tau_no_tau_minh_mat_mau", "%d -> %d, nguoi %d -> %d" % [hp0, ps.hp, hp1, ch.hp])
	cs.enabled = false


static func wait_real(w: Node, sec: float) -> void:
	await w.get_tree().create_timer(sec, true, false, true).timeout


## AT3.5: manh mối đánh dấu đúng cửa, lưu được, vào nhà rồi thì mất dấu.
static func _clue(w: Node) -> void:
	var T: GDScript = load("res://tools/trom_test.gd")
	var B: Burglary = T._burg(w)
	Game.burglary = {}
	var q: Array = T._home(w, func(h: Dictionary) -> bool: return true, 2)
	var L: Dictionary = await T._at(w, q, "truoc", 1.2)
	var text: Array = B._tip(L, true)
	var cl := Burglary.clues()
	ok(cl.size() == 1, "co_dau_manh_moi", [text, cl])
	if cl.is_empty():
		return
	var pos: Vector3 = cl[0]["pos"]
	var h2: Dictionary = {}
	for h: Dictionary in (q[0] as Island).homes:
		if str(h["id"]) == str(cl[0]["id"]):
			h2 = h
	var L2: Dictionary = await T._at(w, [q[0], h2], "truoc", 1.2)
	var door := B._ep(L2, B.entry(L2, "truoc"), 0.0, 0.0)
	ok(door.distance_to(pos) < 1.5, "dau_dung_cho_cua", snappedf(door.distance_to(pos), 0.01))
	var saved: Dictionary = Burglary.clean_save(JSON.parse_string(JSON.stringify(Game.burglary)))
	ok((saved["clues"] as Array).size() == 1, "luu_nap_giu_dau")
	var ch: PlayerCharacter = w.get("character")
	ch.global_position += (B.frame_of(q[0], h2).basis * Vector3(4, 0, 14))
	await wait(w, 0.6)
	ch.cam_yaw = atan2(ch.global_position.x - pos.x, ch.global_position.z - pos.z)
	await wait(w, 0.5)
	await w.call("_shot", "nhan")
	Game.day_count += 2
	ok(Burglary.clues().is_empty(), "qua_ngay_thi_mat_dau")


## AT2.9: lính đứng gần cửa thì ngăn; phá cửa bị ngăn từ xa hơn bẻ khoá.
static func _guard_stop(w: Node) -> void:
	var T: GDScript = load("res://tools/trom_test.gd")
	var B: Burglary = T._burg(w)
	Game.burglary = {}
	var q: Array = T._home(w, func(h: Dictionary) -> bool: return true, 2)
	await T._begin(w, q[0])
	for row: Array in [["pha", 11.0, true], ["cay", 11.0, false], ["cay", 4.0, true]]:
		Game.wanted = {}
		B._hot = {}
		B._stop_act()
		for cr0_v: Variant in w.get("crowds"):      # lính ca trước còn đứng cạnh thì bắt gặp ngay lúc đang dựng ca này
			for c0_v: Variant in (cr0_v as Crowd).people:
				if is_instance_valid(c0_v) and (c0_v as Crowd.Citizen).kind == "guard" and (c0_v as Node3D).global_position.distance_to(w.focus_position()) < 60.0:
					(c0_v as Node3D).global_position += Vector3(0, 0, 400)
		var L: Dictionary = await T._at(w, q, "truoc", 0.7)
		var e := B.entry(L, "truoc")
		e["st"] = "khoa"
		var cr: Crowd = null
		var g: Crowd.Citizen = null
		for cr_v: Variant in w.get("crowds"):
			if cr_v is HallCrowd or not (cr_v as Crowd).visible or not (cr_v as Crowd).ready_done:
				continue
			for c_v: Variant in (cr_v as Crowd).people:
				if is_instance_valid(c_v) and (c_v as Crowd.Citizen).kind == "guard":
					cr = cr_v
					g = c_v
		if g == null:
			print("AT1   khong co linh o ", (q[0] as Island).def["id"])
			ok(false, "co_linh_de_thu")
			return
		for o_v: Variant in cr.people:
			if is_instance_valid(o_v) and o_v != g:
				(o_v as Node3D).global_position += Vector3(0, 0, 400) if (o_v as Node3D).global_position.distance_to(w.focus_position()) < 60.0 else Vector3.ZERO
		B.log_.clear()
		if str(row[0]) == "pha":
			B.bash(L, e)
		else:
			B.pick(L, e)
		var out: Vector3 = (w.get("character") as Node3D).global_position - B._ep(L, e, 0.0, 0.0)
		out.y = 0.0
		var hit := false
		for i in 60:
			if is_instance_valid(g):
				g.global_position = B._ep(L, e, 0.0, 0.0) + out.normalized() * float(row[1])
				g.global_position.y = (w.get("character") as Node3D).global_position.y
				g.rotation.y = atan2(-out.x, -out.z)
			await w.get_tree().physics_frame
			hit = hit or B.log_.any(func(l: Array) -> bool: return l[0] in ["ngan", "thay"])      # đứng sát thì lính nhận mặt ngay, khỏi quát
			if hit or (B._act.is_empty() and str(row[0]) == "cay"):
				break
			if B._act.is_empty() and str(row[0]) == "pha" and e["st"] == "khoa":
				B.bash(L, e)
		ok(hit == bool(row[2]), "linh_%s_%dm" % [row[0], int(row[1])], "ngan=%s sao=%d %s" % [hit, Game.wanted_stars(), B.log_])
		B._stop_act()


## AT3.3: thuyền phó cầm lái, có hải trình đi ngang tàu cướp: lệnh né thì không lại gần, lệnh đánh thì vào đánh rồi nhớ đường đi tiếp.
static func _shun(w: Node, only: String) -> void:
	for order: String in [only]:
		await w.call("_b2_reset", "en_bien")
		Game.mate_order = order
		var ps: Ship = w.get("player_ship")
		ps.max_hp = 1e7
		ps.hp = 1e7
		w.set("_mate_hold_fire", true)
		var fwd := ps.forward()
		var goal := ps.global_position + fwd * 1500.0
		var e: Ship = w.call("_spawn_enemy", false, "pirate", ps.global_position + fwd * 700.0 + ps.right() * 40.0, "", 1)
		e.set_process(false)
		w.call("_enter_deck", ShipLayout.gangway(ps.prof, 1.0) - Vector3(0.9, 0, 0), 0.0)
		await wait(w, 1.0)
		w.set("course_goal", goal)
		w.set("course_name", "Thử")   # no-tr
		var least := 1e9
		var fought := false
		Engine.time_scale = 4.0
		for i in 60:
			await wait(w, 1.5)
			if is_instance_valid(e):
				least = minf(least, e.global_position.distance_to(ps.global_position))
			fought = fought or w.get("_mate_foe") != null
			if ps.global_position.distance_to(goal) < 200.0 or (order == "danh" and fought and least < 250.0):
				break
		Engine.time_scale = 1.0
		var left := ps.global_position.distance_to(goal)
		if order == "ne":
			ok(least > 240.0 and not fought, "ne_tu_xa", "gan nhat %d m, con %d m" % [least, left])
			ok(left < 900.0, "van_di_toi_dich", left)
		else:
			ok(fought and least < 250.0, "lao_vao_danh", least)
			if is_instance_valid(e):
				e.take_damage(1e9, e.global_position, null)
			await wait(w, 3.0)
			ok(w.get("course_goal") != null and (w.get("course_goal") as Vector3).distance_to(goal) < 1.0, "danh_xong_di_tiep", w.get("course_goal"))


## AT2.7: thuỷ thủ vá thân, vá buồm, sửa pháo đều lấy đồ trong kho; hết đồ thì không sửa.
static func _repairs(w: Node, parts: Array) -> void:
	var s: Ship = w.get("player_ship")
	Engine.time_scale = 5.0
	for part: String in parts:
		Game.res["go"] = 0 if part == "het_do" else 100
		Game.res["sat"] = 0 if part == "het_do" else 100
		Game.res["vai"] = 0 if part == "het_do" else 100
		var hp0 := s.max_hp * (0.25 if part in ["than", "het_do"] else 1.0)
		s.hp = hp0
		if part == "buom":
			ShipDamage.set_tear(s, 0.3)
		if part == "phao":
			s.break_gun(0, 0)
		for i in 50:
			await wait(w, 1.0)
			if part == "than" and s.hp >= s.max_hp * 0.399 or part == "buom" and s.sail_tear <= 0.0 or part == "phao" and not s.gun_broken[0][0] or part == "het_do" and i > 8:
				break
		if part == "phao":
			print("AT1   ", ShipDamage.gun_note(s))   # no-tr
		var used := [100 - int(Game.res["go"]), 100 - int(Game.res["sat"]), 100 - int(Game.res["vai"])]
		match part:
			"than": ok(s.hp >= s.max_hp * 0.399 and used[0] > 0 and used[1] > 0 and used[2] == 0, "va_than_tru_go_sat", used)
			"buom": ok(s.sail_tear <= 0.0 and used[2] > 0, "va_buom_tru_vai", used)
			"phao": ok(not s.gun_broken[0][0] and used[1] == ShipDamage.GUN_SAT, "sua_phao_tru_sat", used)
			"het_do": ok(is_equal_approx(s.hp, hp0), "het_do_thi_khong_va", s.hp / s.max_hp)
	Engine.time_scale = 1.0


## AT4.6: sáu cảng mới — tàu lớn nhất vẫn đậu lọt, có phố có người, đi nhanh tới được; GM_SHOT thì chụp từ trên cao và trong phố.
static func _new_ports(w: Node) -> void:
	var s: Ship = await (load("res://tools/alshot_test.gd") as Script)._begin(w, "ngai_bien", 10.0)
	(w.get("hud") as CanvasLayer).visible = false
	var shots := OS.get_environment("GM_SHOT") != ""
	var draft := float(s.prof["D"])
	for isl: Island in w.get("islands"):
		if not isl.has_port or isl.deferred:
			continue
		var id := str(isl.def["id"])
		var xf: Transform3D = w.call("mooring_for", isl, s)
		var top := -99.0
		for i in 13:
			for e: float in [-1.0, 0.0, 1.0]:
				top = maxf(top, float(w.call("terrain_height", xf * Vector3(e * s.half_beam * 0.8, 0, (i / 12.0 - 0.5) * float(s.spec["length"]) * 0.94))))
		ok(top < -draft - 0.2, "neo_" + id, "đáy cao nhất %.1f, mớn nước %.1f" % [top, draft])   # no-tr
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.far = 9000.0
	cam.fov = 55.0
	for isl: Island in w.get("islands"):
		var id := str(isl.def["id"])
		if not id in ["sao_mai", "canh_buom", "gio_tuyet", "nang_vang", "da_trang", "chan_may"]:
			continue
		await w.call("fast_travel_to", isl)
		await wait(w, 2.0)
		var walkers := 0
		for cr: Node in w.get("crowds"):
			if cr.get("isl") == isl:
				walkers = (cr.get("people") as Array).size()
		ok(isl.npcs.size() >= 3 and isl.houses_built >= 12, "pho_" + id, "nhà %d, người bán %d, dân %d, điểm đi %d" % [isl.houses_built, isl.npcs.size(), walkers, isl.walk_pts.size()])   # no-tr
		ok(Nations.PORT_NATION.has(id), "nuoc_" + id)
		if not shots:
			continue
		var d := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
		var tc := isl.position + Vector3(isl.town_center.x, 0, isl.town_center.y)
		var side := Vector3(-d.z, 0, d.x)
		var gy := float(w.call("terrain_height", tc))
		for v: Array in [[tc + d * 190.0 + side * 70.0 + Vector3(0, 60, 0), tc + Vector3(0, 6, 0)], [tc + d * 34.0 + side * 7.0 + Vector3(0, gy + 2.2, 0), tc - d * 20.0 + Vector3(0, gy + 3.0, 0)]]:
			cam.look_at_from_position(v[0], v[1], Vector3.UP)
			cam.current = true
			await wait(w, 1.2)
			cam.current = true
			await w.call("_shot", id + ("_xa" if (v[0] as Vector3).y > 40.0 else "_pho"))


## AT4.4: ảnh ba con tàu kẹt băng, mỗi con hai góc xa và một góc sát mạn.
static func _icebound(w: Node) -> void:
	(w.get("hud") as CanvasLayer).visible = false
	w.get("weather").call("set_state", "clear", true)
	w.get("daynight").call("set_hour", 10.0)
	var fr: Node = w.get("frost")
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.far = 9000.0
	cam.fov = 50.0
	for id: String in ["tau_bach_nhan", "tau_gau_bien", "tau_kim_quy"]:
		var pl: Dictionary = Frost.places[id]
		var at: Vector3 = pl["pos"]
		w.get("character").call("place", at + Vector3(22, 3, 22), 0.0)
		(w.get("character") as Node).call("set_active", true)
		w.set("mode", 1)
		await wait(w, 6.0)
		cam.current = true
		var yaw := float(pl["yaw"])
		var k := 0
		for v: Array in [[0.75, 46.0, 13.0, 6.0], [-2.2, 44.0, 9.0, 6.0], [1.35, 17.0, 2.2, 3.5]]:
			var d := Vector3(sin(yaw + float(v[0])), 0, cos(yaw + float(v[0])))
			cam.look_at_from_position(at + d * float(v[1]) + Vector3(0, v[2], 0), at + Vector3(0, v[3], 0), Vector3.UP)
			cam.current = true
			await wait(w, 0.6)
			cam.current = true
			await w.call("_shot", "%s_%d" % [id, k])
			k += 1
		var fh: float = {"tau_bach_nhan": 4.4, "tau_gau_bien": 3.1, "tau_kim_quy": 1.9}[id]
		var bs := Basis(Vector3.UP, yaw)
		for v2: Array in [[Vector3(1.6, fh + 1.75, 9.0), Vector3(-1.0, fh + 0.9, -8.0)], [Vector3(1.2, 1.7, 7.5), Vector3(-1.5, 1.2, -6.0)]]:
			cam.look_at_from_position(at + bs * (v2[0] as Vector3), at + bs * (v2[1] as Vector3), Vector3.UP)
			cam.fov = 68.0
			cam.current = true
			await wait(w, 0.6)
			cam.current = true
			await w.call("_shot", "%s_%d" % [id, k])
			k += 1
		cam.fov = 50.0
	ok(fr != null, "bang")


## AT4.5: ba tàu lớn mới đứng cạnh Long Vương; in số pháo, thuỷ thủ, giá vẽ.
static func _giants(w: Node) -> void:
	var A: Script = load("res://tools/alshot_test.gd")
	var s: Ship = await A._begin(w, "ngai_bien", 9.5)
	(w.get("hud") as CanvasLayer).visible = false
	s.anchored = false
	s.sail_level = 2
	s.speed = s.max_speed() * 0.9
	A._put(w, "long_vuong", "pirate", "dau_lau", Vector3(-70, 0, -10), 0.0, 1)
	A._put(w, "hai_de", "navy", "dong_lam", Vector3(75, 0, -20), 0.0, 1)
	A._put(w, "vien_duong", "merchant", "xich_thach", Vector3(150, 0, -40), 0.0, 1)
	print("AT1   phao ", s.gun_loaded[0].size(), " + ", s.gun_loaded[1].size(), ", thuy thu ", s.crew.size(), "/", s.crew_max)   # no-tr
	ok(s.gun_loaded[0].size() == int(s.spec["guns"]), "du_phao")
	for v: Array in [["ngang", 1.35, 0.10, 120.0], ["cheo", -0.6, 0.18, 110.0], ["sat", 2.3, 0.10, 62.0]]:
		w.set("cam_yaw", v[1])
		w.set("cam_pitch", v[2])
		w.set("cam_dist", v[3])
		await wait(w, 2.5)
		await A._snap(w, v[0])
	w.call("_enter_deck", ShipLayout.helm_pos(s.prof), 0.0)
	await wait(w, 1.5)
	await w.call("_shot", "boong")


## AT4.5: khung hình khi cầm lái tàu lớn nhất so với Long Vương, cùng chỗ cùng góc nhìn (chạy -w, máy rảnh mới có nghĩa).
static func _giant_fps(w: Node) -> void:
	for id: String in ["long_vuong", "ngai_bien", "long_vuong", "ngai_bien"]:
		var s: Ship = await (load("res://tools/alshot_test.gd") as Script)._begin(w, id, 10.0)
		s.anchored = false
		s.sail_level = 2
		await wait(w, 6.0)
		var n := 0
		var worst := 0.0
		var t0 := Time.get_ticks_usec()
		var last := t0
		while Time.get_ticks_usec() - t0 < 8000000:
			await w.get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
			n += 1
		print("AT1   ", id, " ", snappedf(n * 1e6 / (last - t0), 0.1), " hình/giây, khung lâu nhất ", snappedf(worst, 0.1), " ms, lượt vẽ ", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))   # no-tr


## AT3.6: chụp món mới đeo trên người (hông, lưng), cầm tay, hai đòn song kiếm.
static func _arms(w: Node) -> void:
	w.call("_enter_sail")
	(w.get("hud") as CanvasLayer).visible = false
	var at := (w.get("player_ship") as Ship).global_position + Vector3(120, 9, 0)
	var row: Array = []
	for i in 6:
		var h := Human.create("sailor", i + 3)
		w.add_child(h)
		h.global_position = at + Vector3(i * 1.7 - 4.25, 0, 0)
		h.set_arms(["kiem_doi", "kiem_doi", "kiem_ban", "kiem_ban", "kiem_doi", "kiem_ban"][i], ["sung_hai_nong", "sung_ky_binh", "sung_hai_nong", "sung_ky_binh", "sung_hai_nong", "sung_ky_binh"][i])
		h.set_wear({"kiem": ["hong", "lung", "hong", "lung", "hong", "lung"][i], "sung": "that_lung" if i == 2 else "nguc"})
		h.play(Human.A_IDLE)
		row.append(h)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 38.0
	cam.current = true
	var look := func(dz: float) -> void:
		cam.look_at_from_position(at + Vector3(0, 1.3, dz), at + Vector3(0, 0.95, 0), Vector3.UP)
	look.call(8.2)
	await wait(w, 1.0)
	cam.current = true
	await w.call("_shot", "truoc")
	look.call(-8.2)
	await wait(w, 0.3)
	await w.call("_shot", "sau")
	look.call(8.2)
	for i in 6:
		(row[i] as Human).set_weapon("sword" if i in [0, 1, 2, 4] else "pistol", true)
		(row[i] as Human).play(Human.A_SWORD_IDLE if i in [0, 1, 2, 4] else Human.A_PISTOL_AIM)
	await wait(w, 0.5)
	await w.call("_shot", "cam")
	for f: Array in [["u2/Sword_Regular_A", 0.12], ["u2/Sword_Regular_A", 0.26], ["u2/Sword_Regular_A_Trai", 0.12], ["u2/Sword_Regular_A_Trai", 0.26], ["u2/Sword_Regular_B_Trai", 0.27]]:
		for i in [0, 1, 4]:
			(row[i] as Human).restart(f[0], 0.0, 0.001)
			(row[i] as Human).anim.seek(f[1], true)
		await wait(w, 0.25)
		await w.call("_shot", "%s_%d" % [str(f[0]).get_file(), int(float(f[1]) * 100.0)])
	ok((row[0] as Human).arms().melee2 != null and (row[0] as Human).arms().melee2.visible, "hai_tay_hai_kiem")
	ok((row[2] as Human).arms().melee2 == null, "kiem_ban_mot_tay")
	# Đánh thật bằng nhân vật: bốn đòn luân phiên, súng hai nòng bắn liền hai phát.
	await w.call("_test_stand_on", (w.get("islands") as Array)[10])
	Game.arms_owned = Weapons.MELEE_ORDER + Weapons.GUN_ORDER
	w.call("equip_weapon", "kiem_doi")
	w.call("equip_weapon", "sung_hai_nong")
	var ch: PlayerCharacter = w.get("character")
	Game.bullets = {"chi_ngan": 5}
	ch.aiming = true
	ch.reload_t = 0.0
	ch._act_t = 0.0
	ch.shoot()
	var r1 := ch.reload_full
	ch.reload_t = 0.0
	ch._act_t = 0.0
	ch.aiming = true
	ch.shoot()
	ok(r1 < 0.5 and ch.reload_full > 1.0 and Bullets.count("chi_ngan") == 3, "hai_nong_ban_lien_hai_phat", [r1, ch.reload_full, Game.bullets])


## AT1.6: loang từ lối lên tàu bằng chính hàm đi bộ, tìm chỗ vào được mà không ra được.
static func _pockets(w: Node) -> void:
	for id: String in OS.get_environment("GM_SHIPS").split(",", false):
		OS.set_environment("GM_SHIP", id)
		w.call("_test_ship")
		var s: Ship = w.get("player_ship")
		var hold: Array = s.built.get("obstacles_hold", [])
		var key := func(q: Vector3) -> Vector3i: return Vector3i(roundi(q.x / 0.2), ShipLayout.deck_of(s.prof, q), roundi(q.z / 0.2))
		var st := ShipLayout.gangway(s.prof, 1.0)
		var at := {key.call(st): st}
		var back := {}
		var open: Array = [key.call(st)]
		var stuck: Array = []
		while not open.is_empty():
			var c: Vector3i = open.pop_back()
			var p: Vector3 = at[c]
			var moved := false
			for k in 8:
				var q := ShipLayout.walk(s.prof, s.obstacles, hold, p, Vector2.from_angle(TAU * k / 8.0) * 0.21, true)
				moved = moved or Vector2(q.x - p.x, q.z - p.z).length() > 0.03
				var n: Vector3i = key.call(q)
				if n == c:
					continue
				if not at.has(n):
					at[n] = q
					open.append(n)
				if not back.has(n):
					back[n] = []
				(back[n] as Array).append(c)
			if not moved:
				stuck.append(p)
		var good := {key.call(st): true}
		open = [key.call(st)]
		while not open.is_empty():
			for n: Vector3i in back.get(open.pop_back(), []):
				if not good.has(n):
					good[n] = true
					open.append(n)
		var trap: Array = at.keys().filter(func(c: Vector3i) -> bool: return not good.has(c))
		print("AT1   ", id, ": ", at.size(), " o, dung cung ", stuck.size(), ", vao duoc khong ra duoc ", trap.size(), " ",
			trap.slice(0, 6).map(func(c: Vector3i) -> Vector3: return (at[c] as Vector3).snapped(Vector3.ONE * 0.01)))   # no-tr


static func _penned(w: Node) -> void:
	await w.call("_test_stand_on", (w.get("islands") as Array)[10])
	var ch: PlayerCharacter = w.get("character")
	var steps := func(keys: Array, sec: float) -> void:
		for k: String in keys:
			Input.action_press(k)
			await wait(w, sec)
			Input.action_release(k)
	await steps.call(["move_fwd"], 1.6)
	var pen := ch.global_position
	for k in 8:
		var b := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.6, 4.0, 0.2)
		cs.shape = bx
		b.add_child(cs)
		w.add_child(b)
		b.global_position = pen + Vector3(sin(TAU * k / 8.0), 0, cos(TAU * k / 8.0)) * 0.55 + Vector3(0, 1.0, 0)
		b.rotation.y = TAU * k / 8.0
	await steps.call(["move_fwd", "move_left"], 0.4)
	ok(ch.global_position.distance_to(pen) < 0.4, "dang_bi_nhot", ch.global_position - pen)
	await steps.call(["move_back", "move_right", "move_fwd", "move_left"], 0.4)
	ok(ch.global_position.distance_to(pen) > 0.6, "tu_ra_khoi_goc_ket", ch.global_position - pen)
	# Đẩy vào một bức tường thì không bị dời.
	var from := ch.global_position
	await steps.call(["move_fwd"], 2.0)
	print("AT1   day mot huong: ", ch.global_position - from)   # no-tr


## AT1.1: sáu người đứng yên trước máy quay; gọi thêm tàu đầy thuỷ thủ tới cho tràn bộ đệm, rồi thay đồ lại đúng bộ cũ.
## So màu trung bình từng người trước / sau.
static func _colours(w: Node) -> void:
	var ps: Ship = w.get("player_ship")
	ps.global_position = Vector3(600, 0, -1200)
	Crew.hire(999, ps.crew_max)
	w.call("_spawn_player_crew", ps)
	(w.get("daynight") as Node).call("set_hour", 12.0)
	var stage := Node3D.new()
	w.add_child(stage)
	stage.global_position = ps.global_position + Vector3(0, 60, 0)
	var men: Array = []
	for k in 6:
		var o: Variant = Crew.outfit("navy", k * 7 + 1, "dong_lam") if k % 2 == 0 else Crew.outfit("pirate", k * 5 + 2, "")
		var h := Human.create(o)
		stage.add_child(h)
		h.position = Vector3(k * 0.9 - 2.25, 0, 0)
		h.play(Human.A_IDLE)
		men.append([h, o])
	cam(w, stage.global_position + Vector3(0, 1.1, 5.2), stage.global_position + Vector3(0, 0.95, 0), 50.0)
	await wait(w, 1.5)
	var a := await _look(w)
	for k in 5:
		var e: Ship = w.call("_spawn_enemy", false, "navy", ps.global_position + Vector3(cos(k * 1.2), 0, sin(k * 1.2)) * 70.0, "dong_lam", 3)
		e.anchored = true
		if not e.crew_spawned:
			w.call("_spawn_ship_crew", e)
	await wait(w, 5.0)
	for m: Array in men:
		(m[0] as Human).queue_free()
	await wait(w, 0.3)
	for k in 6:
		var h := Human.create(men[k][1])
		stage.add_child(h)
		h.position = Vector3(k * 0.9 - 2.25, 0, 0)
		h.play(Human.A_IDLE)
	await wait(w, 1.5)
	var b := await _look(w, "sau")
	var worst := 0.0
	for k in 6:
		var d := Vector3(a[k].r - b[k].r, a[k].g - b[k].g, a[k].b - b[k].b).length()
		worst = maxf(worst, d)
		print("AT1   nguoi ", k, " truoc ", a[k].to_html(false), " sau ", b[k].to_html(false), " lech ", snappedf(d, 0.001))   # no-tr
	ok(worst < 0.06, "mau_ao_giu_nguyen", snappedf(worst, 0.001))


static func _look(w: Node, tag := "truoc") -> Array:
	await RenderingServer.frame_post_draw
	var im := w.get_viewport().get_texture().get_image()
	await w.call("_shot", "mau_" + tag)
	var c := w.get_node("At1Cam") as Camera3D
	var out: Array = []
	for k in 6:
		var at := c.global_position + Vector3(k * 0.9 - 2.25, 0.05, -5.2)
		var p := c.unproject_position(at)
		var sum := Color(0, 0, 0)
		var n := 0
		for x in range(-9, 10, 3):
			for y in range(-20, 41, 4):
				var q := Vector2i(int(p.x) + x, int(p.y) + y)
				if Rect2i(Vector2i.ZERO, im.get_size()).has_point(q):
					sum += im.get_pixelv(q)
					n += 1
		out.append(sum / maxf(n, 1.0))
	return out


## AT1.4: đứng yên dưới khoang, đo máy quay (trong hệ toạ độ tàu) nhảy bao nhiêu mỗi khung, lúc neo và lúc chạy.
static func _shake(w: Node) -> void:
	var ps: Ship = w.get("player_ship")
	var ch: Node3D = w.get("character")
	ps.global_position = Vector3(600, 0, -1200)
	var spots: Array = []
	for r: Dictionary in ShipLayout.rooms(ps.prof):
		var y := ShipLayout.level_y(ps.prof, int(r.level))
		for f: float in [0.12, 0.5, 0.88]:
			for x: float in [-1.6, 0.0, 1.6]:
				spots.append(Vector3(x, y, lerpf(float(r.z0), float(r.z1), f)))
	for run: String in ["neo", "chay"]:
		var worst := 0.0
		var bad := 0
		var n := 0
		var total := 0.0
		var where := Vector3.ZERO
		var body := 0.0
		for k in mini(spots.size(), 20):
			var at: Vector3 = spots[k * spots.size() / mini(spots.size(), 20)]
			ps.global_position = Vector3(600, 0, -1200)
			ps.anchored = run == "neo"
			ps.sail_level = 0 if run == "neo" else 2
			ps.speed = 0.0 if run == "neo" else ps.max_speed()
			w.call("_enter_deck", at, 0.0)
			ch.set("cam_yaw", TAU * fmod(k * 0.382, 1.0))
			ch.set("cam_pitch", -0.15)
			for i in 50:
				await w.get_tree().physics_frame
			var cam: Camera3D = ch.get("camera")
			var was := cam.global_position - ch.global_position
			var bwas := ps.visual.global_transform.affine_inverse() * ch.global_position
			var top := 0.0
			for i in 30:
				ps.speed = 0.0 if run == "neo" else ps.max_speed()
				ps.rudder = 0.0 if run == "neo" else 0.6
				await w.get_tree().physics_frame
				var now := cam.global_position - ch.global_position
				var bnow := ps.visual.global_transform.affine_inverse() * ch.global_position
				top = maxf(top, now.distance_to(was))
				if OS.has_environment("GM_VET") and k == int(OS.get_environment("GM_VET")) and run == "chay" and i < 14:
					var arm: SpringArm3D = ch.get("arm")
					print("AT1     vet ", i, " tay=", snappedf(arm.spring_length, 0.001), " muon=", snappedf(ch._indoor_len(1.75, 0.0, 3.2), 0.001), " dau=", (arm.global_position - ch.global_position).snapped(Vector3.ONE * 0.001), " may=", (cam.global_position - ch.global_position).snapped(Vector3.ONE * 0.001), " h=", cam.h_offset, " goc=", snappedf(cam.global_rotation.x, 0.0001), " tau=", ps.visual.global_rotation.snapped(Vector3.ONE * 0.0001))   # no-tr
				body = maxf(body, bnow.distance_to(bwas))
				total += now.distance_to(was)
				was = now
				bwas = bnow
				n += 1
			if top > 0.03:
				bad += 1
				print("AT1     cho ", k, " ", at, " ", snappedf(top, 0.001))   # no-tr
			if top > worst:
				worst = top
				where = at
		print("AT1   ", run, ": cho bi giat ", bad, "/20, nhay lon nhat ", snappedf(worst, 0.001), " m tai ", where, ", trung binh ", snappedf(total / n * 1000.0, 0.01), " mm/khung, nguoi ", snappedf(body, 0.0001))   # no-tr


## Quét vòng quanh cặp tàu đang áp mạn: bao nhiêu góc thì tàu thứ hai được phép bắn vào tàu mình.
static func _lanes(w: Node) -> void:
	var ps: Ship = w.get("player_ship")
	ps.global_position = Vector3(600, 0, -1200)
	var a: Ship = w.call("_spawn_enemy", false, "navy", ps.global_position + ps.right() * 20.0, "dong_lam", 2)
	a.global_position = ps.global_position + ps.right() * (ps.half_beam + a.half_beam + 0.8)
	a.rotation.y = ps.rotation.y
	var b: Ship = w.call("_spawn_enemy", false, "navy", ps.global_position + ps.right() * 200.0, "dong_lam", 2)
	ps.boarded = true
	a.boarded = true
	for dist: float in [90.0, 160.0]:
		var free := ""
		var n := 0
		for k in 36:
			var d := ps.right().rotated(Vector3.UP, TAU * k / 36.0)
			b.global_position = ps.global_position + d * dist
			b.velocity = Vector3.ZERO
			b.rotation.y = atan2(-d.z, d.x)
			var good: bool = (load("res://scripts/ship_pilot.gd") as Script).call("lane_clear", w, b, ps, ps.global_position)
			n += 1 if good else 0
			free += "o" if good else "."
		print("AT1   cach ", dist, " m, 0 do = phia tau dang ap man: ", free, " ", n, "/36")   # no-tr


static func _fire_while_boarding(w: Node) -> void:
	var ps: Ship = w.get("player_ship")
	ps.global_position = Vector3(600, 0, -1200)
	Crew.hire(999, ps.crew_max)
	w.call("_spawn_player_crew", ps)
	w.call("_enter_sail")
	var a: Ship = w.call("_spawn_enemy", false, "navy", ps.global_position + ps.right() * (ps.half_beam + 12.0), "dong_lam", 2)
	var b: Ship = w.call("_spawn_enemy", false, "navy", ps.global_position + (ps.right() * 0.35 + ps.forward()).normalized() * 170.0, "dong_lam", 2)
	await wait(w, 0.5)
	for s: Ship in [ps, a, b]:
		s.max_hp = 1e7
		s.hp = 1e7
	Game.notoriety = 4.0
	var hits := [0]
	ps.damaged.connect(func(_s: Ship, _d: float) -> void:
		if ps.last_attacker == b:
			hits[0] += 1)
	w.call("_start_boarding", a)
	var shots := 0
	var was := [true, true]
	var t := 0.0
	while t < 45.0 and shots < 3 and is_instance_valid(b) and not (w.get("_boarding") as Dictionary).is_empty():
		await w.get_tree().physics_frame
		t += w.get_physics_process_delta_time()
		for side in 2:
			var can := b.can_fire(side)
			if was[side] and not can:
				shots += 1
			was[side] = can
	ok(shots >= 1, "tau_thu_hai_ban_luc_ap_man", "shots=%d hits=%d t=%.0f" % [shots, hits[0], t])


# ---------- AT1.5 ----------

static func _pier(w: Node) -> void:
	var isl: Island = (w.get("islands") as Array)[0]
	var out := Vector3(isl.port_dir.x, 0, isl.port_dir.y).normalized()
	var ch: PlayerCharacter = w.get("character")
	w.call("_enter_deck", ShipLayout.gangway((w.get("player_ship") as Ship).prof, 1.0), 0.0)
	ch.place(isl.pier_end - out * 3.0 + Vector3(0, 0.3, 0), 0.0)
	await wait(w, 0.5)
	ch.max_hp = 1e6
	ch.hp = 1e6
	var men: Array = []
	for k in 3:
		var at := isl.pier_end - out * (62.0 + 3.0 * k) + out.cross(Vector3.UP) * (k * 2.0 - 2.0)
		var f: Fighter = w.call("_test_guard", Vector3(at.x, float(w.call("terrain_height", at)), at.z))
		f.has_pistol = false
		f.alert(ch, false)
		men.append(f)
	var near := 0
	var under := 0
	var n := 0
	var t := 0.0
	while t < 26.0:
		await w.get_tree().physics_frame
		t += w.get_physics_process_delta_time()
		for f: Fighter in men:
			if is_instance_valid(f) and isl.on_pier(f.global_position.x, f.global_position.z) and float(w.call("terrain_height", f.global_position)) < 1.2:
				n += 1
				if f.global_position.y < Island.PIER_Y - 0.25:
					under += 1
	for f: Fighter in men:
		if is_instance_valid(f) and f.global_position.distance_to(ch.global_position) < 5.0:
			near += 1
		print("AT1   linh ", f.global_position - isl.pier_end if is_instance_valid(f) else "?")   # no-tr
	ok(n > 30 and under == 0, "linh_di_tren_mat_cau", "mau=%d duoi_san=%d" % [n, under])
	ok(near >= 2, "linh_toi_duoc_dau_cau", near)


# ---------- AT1.7 ----------

static func _hammocks(w: Node, shoot: bool) -> void:
	var ps: Ship = w.get("player_ship")
	Crew.hire(999, ps.crew_max)
	w.call("_spawn_player_crew", ps)
	(w.get("daynight") as Node).call("set_hour", 22.0)
	var beds := (ps.get_meta("spots", []) as Array).filter(func(s: Dictionary) -> bool: return str(s.act) == "sleep")
	ok(beds.size() >= 2, "co_vong_nam", beds.size())
	Engine.time_scale = 4.0
	await wait(w, 70.0)
	Engine.time_scale = 1.0
	var nap: Array = ps.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and (c as Fighter)._nap >= Fighter.BED_LIE_T)
	ok(nap.size() >= 1, "co_nguoi_nam_vong", "%d / %d vong" % [nap.size(), beds.size()])
	ok(nap.all(func(f: Fighter) -> bool: return f.position.distance_to(f.spot.lie) < 0.05), "nam_dung_cho")
	if shoot and not nap.is_empty():
		var f0: Fighter = nap[0]
		var sx := signf(f0.position.x)
		w.call("_enter_deck", (f0.spot.pos as Vector3) + Vector3(-0.2 * sx, 0, 1.4), 0.0)
		await wait(w, 0.6)
		cam(w, ps.to_global(f0.position + Vector3(-1.5 * sx, 0.75, 1.3)), ps.to_global(f0.position + Vector3(0, 0.05, 0)), 70.0)
		await wait(w, 0.6)
		await w.call("_shot", "vong")
		cam(w, ps.to_global(f0.position + Vector3(-1.7 * sx, 0.35, -0.6)), ps.to_global(f0.position + Vector3(0, 0.05, 0)), 70.0)
		await wait(w, 0.3)
		await w.call("_shot", "vong2")
	# Báo động: ai cũng dậy, về trạm.
	ps.alarm = true
	for f: Fighter in nap:
		f._release_spot()
	await wait(w, 2.5)
	ok(nap.all(func(f: Fighter) -> bool: return f._nap < 0.0), "bao_dong_thi_day")


# ---------- AT2.1 ----------

static func _wind(w: Node) -> void:
	var ps: Ship = w.get("player_ship")
	w.call("_enter_sail")
	var got := {}
	for row: Array in [["xuoi", 1.0], ["ngang", 0.0], ["nguoc", -1.0]]:
		var d: Vector2 = Waves.wind_dir().rotated(acos(float(row[1])))
		ps.global_position = Vector3(600, 0, -1200)
		ps.rotation.y = atan2(-d.x, -d.y)
		ps.anchored = false
		ps.sail_level = 2
		ps.speed = ps.max_speed() * 0.9
		var was := 0.0
		var t := 0.0
		# Chạy tới khi tốc độ thôi đổi (tối đa 25 giây giờ game).
		while t < 25.0:
			was = ps.speed
			await wait(w, 2.5)
			t += 2.5
			if absf(ps.speed - was) < 0.01 * ps.max_speed():
				break
		got[row[0]] = snappedf(ps.speed / ps.max_speed(), 0.001)
		print("AT1   ", row[0], " t=", t, " ", got[row[0]], " he so=", ps.wind_factor())   # no-tr
	print("AT1   ", Game.current, " heft=", ps.heft, " toc do / toi da: ", got)   # no-tr
	ok(float(got["xuoi"]) > float(got["ngang"]) + 0.03 and float(got["ngang"]) > float(got["nguoc"]) + 0.08, "xuoi_nhanh_nguoc_cham")


# ---------- AT2.2 ----------

static func _stars() -> void:
	var lv := 0.0
	var need := {}
	for k in 40:
		lv = Bounty.climb(lv, 1.0)
		var st := Game.stars_of(lv)
		if not need.has(st):
			need[st] = k + 1
	print("AT1   so toi nang (danh chim tau buon) de len tung sao: ", need)   # no-tr
	ok(int(need[1]) == 1 and int(need[4]) >= 6, "len_4_sao_phai_kho", need)
	Game.notoriety = 4.0
	var b := Bounty.new(null)
	ok(b.drowned() and Game.wanted_stars() == 0, "dam_tau_luc_sao_cao_nhat_thi_ve_0")
	Game.notoriety = 2.0
	ok(not b.drowned() and Game.wanted_stars() == 2, "sao_thap_thi_giu")
	Game.notoriety = 0.0


# ---------- AT1.3 ----------

static func _low_cover(w: Node) -> void:
	var isl: Island = (w.get("islands") as Array)[10]
	await w.call("_test_stand_on", isl)
	var ch: PlayerCharacter = w.get("character")
	var f: Fighter = w.call("_test_guard", ch.global_position + Vector3(0, 0, 9))
	f.set_physics_process(false)
	f.rotation.y = PI
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(6, 1.15, 0.3)
	cs.shape = bx
	wall.add_child(cs)
	w.add_child(wall)
	wall.global_position = ch.global_position + Vector3(0, 0.55, 1.0)
	await wait(w, 0.3)
	ch.crouching = false
	var up: float = f._sense_player(ch)
	ch.crouching = true
	var low: float = f._sense_player(ch)
	ok(up > 0.0, "dung_thang_thi_thay", up)
	ok(low == 0.0, "cui_sau_rao_thap_thi_khuat", low)
	ch.crouching = false


# ---------- Ảnh ----------

static func _cold_animals(w: Node) -> void:
	var isl: Island = null
	for i: Island in w.get("islands"):
		if i.biome == "snow":
			isl = i
			break
	(w.get("daynight") as Node).call("set_hour", 11.0)
	var st: Vector3 = await w.call("_test_stand_on", isl)
	var wl: Wildlife = w.get("wildlife")
	wl.enabled = false
	wl.clear_all()
	var seen := {}
	for k in 400:
		var a := TAU * k / 400.0
		var q := isl.position + Vector3(cos(a), 0, sin(a)) * isl.rim(a) * (0.3 + 0.6 * fmod(k * 0.618, 1.0))
		var kd := wl._pick_kind(isl, q)
		seen[kd] = int(seen.get(kd, 0)) + 1
	print("AT1   thu o ", isl.def["id"], ": ", seen, " dung tai ", st)   # no-tr
	ok(not seen.has("lon") and not seen.has("khi") and not seen.has("ran") and not seen.has("sau") and seen.has("tuan"), "vung_tuyet_dung_thu", seen)
	for row: Array in [["tuan", 4.2, 1.3], ["soi", 2.8, 0.9], ["gau", 5.0, 1.6], ["cao", 1.9, 0.6], ["tho", 1.3, 0.4]]:
		var at: Vector3 = w.call("_wild_spot", isl, (w.get("character") as Node3D).global_position + Vector3(10, 0, 0), row[0], 2.0)
		var herd: Array = wl.spawn_herd(isl, row[0], at, 1)
		if herd.is_empty():
			ok(false, "sinh_duoc_" + str(row[0]))
			continue
		await w.call("_pose_animal", herd[0], row[1], 1.1, row[2])
		await w.call("_shot", "thu_" + str(row[0]))
		(herd[0] as Node).queue_free()


static func _torn(w: Node) -> void:
	var ps: Ship = w.get("player_ship")
	ps.global_position = Vector3(600, 0, -1200)
	w.call("_enter_sail")
	ps.anchored = false
	ps.sail_level = 2
	(w.get("daynight") as Node).call("set_hour", 10.0)
	await wait(w, 2.0)
	for v: float in [0.3, 0.6, 0.95]:
		ShipDamage.set_tear(ps, v)
		await wait(w, 0.4)
		for row: Array in [["gan", 0.75], ["xa", 1.9]]:
			var d: float = ps.half_len * 2.0 * float(row[1])
			cam(w, ps.global_position + ps.forward() * d * 0.75 + ps.right() * d * 0.5 + Vector3(0, ps.half_len * 0.7, 0), ps.global_position + Vector3(0, ps.half_len * 0.75, 0))
			await wait(w, 0.15)
			await w.call("_shot", "buom_%d_%s" % [roundi(v * 100), row[0]])


static func _bay(w: Node) -> void:
	var ps: Ship = w.get("player_ship")
	var bay := ShipLayout.sick_bay(ps.prof)
	ok(not bay.is_empty(), "tau_co_tram_xa", Game.current)
	if bay.is_empty():
		return
	var y := ShipLayout.level_y(ps.prof, 1)
	w.call("_enter_deck", Vector3(0.6, y, float(bay.z0) - 1.0), PI)
	await wait(w, 0.8)
	cam(w, ps.to_global(Vector3(0.9, y + 1.65, float(bay.z0) - 7.0)), ps.to_global(Vector3(0, y + 1.2, float(bay.z0))), 75.0)
	await wait(w, 0.6)
	await w.call("_shot", "vach")
