extends "res://tools/aq3_test.gd"
## GM_SCENE=ar2: những thao tác từng phi logic của người chơi (bảng ở docs/ra-dong-tac.md). GM_PART chọn phần, cách nhau dấu phẩy:
##   ngang (ngắm / đỡ mà bước ngang, lùi), haguc, nem, hoi, an, huyt, nhom, lancan (nhảy qua lan can), choi (lao từ chòi),
##   du (đu dây), phao, boi, chet, lan (lăn, nhảy).
## Trống = mọi phần. In "AR2 <mục> ok=..." rồi "AR2 OK" / "AR2 FAIL [...]".
## Chụp dải khung hình: chạy có cửa sổ, thêm --fixed-fps 60 và GM_FILM=<thư mục>.

const ALL_PARTS := "ngang,lan,haguc,nem,hoi,an,huyt,nhom,lancan,choi,du,phao,boi,chet"
const BA := [[20.0, 1.0, 4.8, 28.0], [92.0, 1.0, 4.8, 28.0], [200.0, 1.0, 4.8, 28.0]]


static func run(world: Node) -> void:
	var t: Node = (load("res://tools/ar2_test.gd") as Script).new()
	world.add_child(t)
	await t.call("go", world)


func ok(c: bool, tag: String, info := "") -> void:
	print("AR2 ", tag, " ok=", c, ("  (" + info + ")") if info != "" else "")
	if not c:
		bad.append(tag)


func go(world: Node) -> void:
	w = world
	ch = w.character
	on = ch
	HandDeed.instant = false
	out = OS.get_environment("GM_FILM")
	w._general_t = 1e9
	w._spawn_t = 1e9
	w._sea_t = 1e9
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	var parts := OS.get_environment("GM_PART")
	for p: String in (parts if parts != "" else ALL_PARTS).split(","):
		if has_method("p_" + p):
			await call("p_" + p)
			for a: String in ["move_fwd", "move_back", "move_left", "move_right", "aim", "block", "sprint", "jump", "crouch"]:
				press(a, false)
			tick = Callable()
			eye = Callable()
		else:
			ok(false, "khong_co_phan_" + p)
	print("AR2 OK" if bad.is_empty() else "AR2 FAIL %s" % [bad])
	w.get_tree().quit()


## Bước nhảy lớn nhất của người trong một khung hình (m) từ lúc start_watch().
func jump_ok(tag: String, most := 0.35) -> void:
	ok(_jump < most, tag + "_khong_nhay_coc", "%.2f m / khung  %s" % [_jump, "" if _jump < most else str(_note.get("nhay", "")).left(160)])


## Đo chân trượt: bàn chân đang chịu lực (thấp hơn) đi ngang bao nhanh so với đất (m/s, trung bình).
var _f_last := {}
var _f_sum := 0.0
var _f_n := 0


func feet_start() -> void:
	_f_last = {}
	_f_sum = 0.0
	_f_n = 0
	var last_t := [0.0]
	tick_t = 0.0
	tick = func(t: float) -> void:
		var dt: float = t - last_t[0]
		last_t[0] = t
		if dt <= 0.0:
			return
		var now := {}
		for s: String in ["L", "R"]:
			now[s] = _bone("DEF-toe." + s).origin
		var low := "L" if (now.L as Vector3).y < (now.R as Vector3).y else "R"
		if _f_last.has(low) and _f_last.get("low") == low:
			var d: Vector3 = (now[low] as Vector3) - (_f_last[low] as Vector3)
			_f_sum += Vector2(d.x, d.z).length() / dt
			_f_n += 1
		_f_last = now
		_f_last["low"] = low


func feet_end() -> float:
	tick = Callable()
	return _f_sum / maxi(1, _f_n)


# ---------- Trên bờ ----------

func p_ngang() -> void:
	await ashore()
	shoot_from(BA)
	w.equip_weapon("sung_ngan")
	ch.reload_t = 0.0
	press("aim")
	await wait(1.0)
	for row: Array in [["thang", ["move_fwd"]], ["trai", ["move_left"]], ["phai", ["move_right"]], ["lui", ["move_back"]], ["cheo", ["move_fwd", "move_right"]], ["lui_cheo", ["move_back", "move_left"]]]:
		for a: String in row[1]:
			press(a)
		await wait(0.5)
		feet_start()
		await film("ngang_ngam_" + str(row[0]), 1.1)
		var v := feet_end()
		for a: String in row[1]:
			press(a, false)
		ok(v < 0.75, "ngam_buoc_%s_chan_khong_truot" % row[0], "%.2f m/s" % v)
		await wait(0.3)
	ch.crouching = true
	press("move_fwd")
	await wait(0.6)
	feet_start()
	await wait(1.1)
	var base := feet_end()          # khom đi thẳng: hoạt cảnh gốc đã trượt chừng này
	print("AR2 moc khom di thang ", base)
	press("move_fwd", false)
	press("move_left")
	await wait(0.6)
	feet_start()
	await film("ngang_khom_trai", 1.1)
	var vk := feet_end()
	ok(vk < base + 0.15, "khom_ngam_buoc_ngang", "%.2f m/s" % vk)
	press("move_left", false)
	press("aim", false)
	ch.crouching = false
	await wait(1.2)
	# Đỡ kiếm: mặt vẫn hướng về đối thủ, không quay lưng.
	var f := _foe(ch.global_position + ch.facing_dir() * 3.0, "pirate")
	f.has_pistol = false
	f.process_mode = Node.PROCESS_MODE_DISABLED
	f.state = "combat"
	press("block")
	await wait(1.0)
	for row2: Array in [["trai", "move_left"], ["lui", "move_back"]]:
		f.global_position = ch.global_position + ch.facing_dir() * 3.0
		ch.cam_yaw = ch.yaw + PI
		press(row2[1])
		await until(func() -> bool:
			ch.cam_yaw = ch.yaw + PI       # theo ngay từ đầu, không thì góc dồn lại rồi giật một cái đúng lúc bắt đầu đo
			return false, 0.7)
		feet_start()
		await film("ngang_do_" + str(row2[0]), 1.0, func(_t: float) -> void:
			ch.cam_yaw = ch.yaw + PI)       # máy quay theo đối thủ như người chơi thật: đi vòng quanh nó
		var v2 := feet_end()
		var to: Vector3 = f.global_position - ch.global_position
		to.y = 0.0
		press(row2[1], false)
		ok(ch.facing_dir().dot(to.normalized()) > 0.8, "do_%s_mat_huong_doi_thu" % row2[0], "%.2f" % ch.facing_dir().dot(to.normalized()))
		ok(v2 < 0.75, "do_buoc_%s_chan_khong_truot" % row2[0], "%.2f m/s" % v2)
	press("block", false)
	_drop(f)
	await wait(0.5)


func p_lan() -> void:
	await ashore()
	shoot_from(BA)
	press("move_fwd")
	await wait(0.6)
	press("jump")
	await film("nhay_chay", 1.2)
	press("jump", false)
	press("move_fwd", false)
	await wait(0.6)
	press("jump")
	await film("nhay_tai_cho", 1.1)
	press("jump", false)
	ch.toggle_blade()
	await wait(1.0)
	press("move_fwd")
	await wait(0.3)
	press("jump")
	await film("lan", 1.1)
	press("jump", false)
	press("move_fwd", false)
	ch.toggle_blade()
	await wait(1.0)


## Đầu lưỡi kiếm (toàn cục).
func _tip() -> Vector3:
	return ch.human.rig.melee.global_transform * Vector3(0, 0, 0.72)


func p_haguc() -> void:
	await ashore()
	shoot_from([[60.0, 1.0, 5.0, 28.0], [120.0, 1.0, 5.0, 28.0]])
	for low: bool in [true, false]:
		var tag := "haguc_%s" % ("khom" if low else "dung")
		ch.crouching = low
		await wait(0.4)
		var f := _foe(ch.global_position + ch.facing_dir() * 1.9, "guard")
		f.has_pistol = false
		f.rotation.y = ch.yaw            # quay lưng về phía mình
		f.state = "idle"
		await wait(0.2)
		var hit := [INF, 0.0]
		ch.stealth_kill(f)
		await film(tag, 1.7, func(t: float) -> void:
			if hit[0] == INF and not f.alive:
				hit[0] = _tip().distance_to(f.global_position + Vector3(0, 1.1, 0))
				hit[1] = t, 0.1)
		ok(not f.alive, tag + "_chet")
		ok(hit[1] > 0.12, tag + "_luoi_toi_noi_moi_chet", "%.2f s, lưỡi cách %.2f m" % [hit[1], hit[0]])
		_drop(f)
		ch.crouching = false
		await wait(1.0)


func p_nem() -> void:
	await ashore()
	shoot_from([[60.0, 1.0, 5.0, 30.0], [150.0, 1.0, 5.0, 30.0]])
	Game.kit["dao_nem"] = 5
	Game.kit["khoi"] = 3
	Game.kit["tieu_ngu"] = 3
	for id: String in ["dao_nem", "tieu_ngu", "khoi"]:
		var f := _foe(ch.global_position + ch.facing_dir() * 7.0, "guard")
		f.has_pistol = false
		f.rotation.y = ch.yaw
		f.process_mode = Node.PROCESS_MODE_DISABLED
		await wait(0.3)
		Game.kit_tool = id
		w.use_tool(ch.facing_dir())
		await film("nem_" + id, 1.2)
		_drop(f)
		await wait(0.6)
	# Vừa đi vừa ném: chân không trượt.
	press("move_fwd")
	await wait(0.5)
	feet_start()
	await wait(0.8)
	print("AR2 moc di bo ", feet_end(), " toc do ", ch._speed)
	Game.kit_tool = "khoi"
	w.use_tool(ch.facing_dir())
	await wait(0.2)
	feet_start()
	await film("nem_dang_di", 0.45, Callable(), 0.05)
	var v := feet_end()
	press("move_fwd", false)
	ok(v < 0.9, "nem_dang_di_chan_khong_truot", "%.2f m/s" % v)


func p_hoi() -> void:
	await ashore()
	shoot_from(BA)
	for id: String in ["bang", "thuoc"]:
		Game.kit["bang"] = 2 if id == "bang" else 0
		Game.kit["thuoc"] = 2 if id == "thuoc" else 0
		ch.hp = ch.max_hp * 0.5
		press("move_fwd")
		await wait(0.5)
		ch.use_heal()
		var slid := [0.0, 0, Vector3.INF]
		tick = func(_t: float) -> void:
			if ch._heal_t > 0.0:
				if slid[2] != Vector3.INF:
					slid[0] += (ch.global_position - slid[2]).length()
					slid[1] += 1
				slid[2] = ch.global_position
		await film("hoi_di_" + id, 1.8, Callable(), 0.16)
		tick = Callable()
		press("move_fwd", false)
		if id == "bang":
			ok(slid[0] < 0.15 and slid[1] > 10, "quy_bang_bo_khong_truot_di", "%.2f m, %d mẫu" % [slid[0], slid[1]])
		await wait(2.0)
	ch.hp = ch.max_hp


func p_an() -> void:
	await ashore()
	shoot_from([[-25.0, 1.1, 3.6, 28.0], [60.0, 1.1, 3.6, 28.0]])
	Game.res["thit"] = 3
	ch.hp = ch.max_hp * 0.5
	var h0 := ch.hp
	w.use_meat()
	await wait(0.15)
	ok(ch.human.acts().busy(), "an_thit_co_dong_tac")
	await film("an_thit", 2.6, Callable(), 0.22)
	ok(ch.hp > h0 and int(Game.res["thit"]) == 2, "an_thit_hoi_mau", "%d → %d" % [h0, ch.hp])
	ch.hp = ch.max_hp


func p_huyt() -> void:
	await ashore()
	shoot_from([[-25.0, 1.2, 3.4, 28.0], [60.0, 1.2, 3.4, 28.0]])
	w._whistle_cd = 0.0
	w._whistle()
	await wait(0.1)
	ok(ch.human.acts().busy(), "huyt_sao_co_dong_tac")
	await film("huyt_sao", 1.1)


func p_nhom() -> void:
	await ashore()
	shoot_from([[-25.0, 1.2, 3.4, 28.0], [60.0, 1.2, 3.4, 28.0], [180.0, 1.2, 3.4, 28.0]])
	press("spy")
	await film("nhom", 1.3)
	ok(ch.human.acts().busy(), "ong_nhom_cam_tren_tay")
	press("spy", false)
	await film("nhom_cat", 0.8)


# ---------- Trên tàu ----------

func _ship(id := "") -> Ship:
	if id != "":
		Game.current = id
		w.refresh_player_ship()
	else:
		w._test_ship()
	await wait(0.8)
	var s: Ship = w.player_ship
	s.global_position = Vector3(600, 0, -300)
	s.anchored = true
	return s


func p_lancan() -> void:
	var s: Ship = await _ship()
	var p := s.prof
	var z := 0.0
	# Chỗ lan can trống, không vướng dây chằng.
	for k in 30:
		z = -3.0 + k * 0.3
		var free := true
		for m: Dictionary in s.mast_list:
			free = free and absf(z - ShipLayout.shroud_foot(p, m, 1.0).z) > 1.6
		if free:
			break
	var hw := ShipLayout.deck_half_width(p, z)
	w._enter_deck(Vector3(hw - 0.25, ShipLayout.floor_y(p, hw - 0.25, z), z), -PI * 0.5)
	await wait(0.6)
	shoot_from([[90.0, 0.9, 6.0, 32.0], [140.0, 1.2, 6.0, 32.0], [0.0, 1.0, 6.0, 32.0]])
	press("move_fwd")
	await wait(0.25)
	start_watch()
	press("jump")
	await film("lancan", 2.3)
	press("jump", false)
	press("move_fwd", false)
	ok(ch.ship == null, "lancan_da_qua", ch.level)
	jump_ok("lancan")
	await wait(1.0)


func p_choi() -> void:
	var s: Ship = await _ship()
	var m: Dictionary = s.mast_list[0]
	var path := ShipLayout.shroud_path(s.prof, m, 1.0)
	w._enter_deck(ShipLayout.shroud_foot(s.prof, m, 1.0) - Vector3(0.25, 0, 0), 0.0)
	await wait(0.4)
	ch.start_climb(path[0], path[1], "mast", false, m)
	ch.climb["u"] = 0.98
	press("move_fwd")
	await until(func() -> bool: return ch.level == "top", 6.0)
	press("move_fwd", false)
	await wait(0.5)
	shoot_from([[90.0, 0.9, 7.0, 32.0], [150.0, 1.2, 7.0, 32.0]])
	start_watch()
	w.on_mast_dive()
	await film("choi_lao", 3.4)
	jump_ok("choi", 0.62)
	ok(ch.level == "swim", "choi_xuong_nuoc", ch.level)


func p_du() -> void:
	var s: Ship = await _ship()
	var e: Ship = w._spawn_enemy(true, "pirate", s.global_position + Vector3(60, 0, 0))
	await wait(0.5)
	w._start_boarding(e)
	await wait(0.6)
	var side: float = w._boarding["side"]
	await until(func() -> bool: return not w.hauling() or (w._boarding["grapple"] as Grapple).swingable(), 30.0)
	var p := s.prof
	var z := 0.0
	for k: float in [0.45, 0.4, 0.55, 0.35, 0.6]:       # tránh chân dây chằng (nhấn Space ở đó là leo cột)
		z = ShipLayout.z_of(p, k)
		var foot := Vector3(side * ShipLayout.deck_half_width(p, z), ShipLayout.floor_y(p, 0.0, z), z)
		if s.mast_list.all(func(m: Dictionary) -> bool: return foot.distance_to(ShipLayout.shroud_foot(p, m, side)) > 1.5):
			break
	var hw := ShipLayout.deck_half_width(p, z)
	ch.max_hp = 1e6
	ch.hp = 1e6
	w._enter_deck(Vector3(side * (hw - 0.3), ShipLayout.floor_y(p, side * (hw - 0.3), z), z), -side * PI * 0.5)
	await wait(0.4)
	shoot_from([[90.0, 1.4, 7.0, 34.0], [150.0, 1.6, 7.0, 34.0], [10.0, 1.4, 7.0, 34.0]])
	start_watch()
	var far := [0.0, 0]
	var since := [0]
	for n: String in ["DEF-hand.L", "DEF-hand.R"]:
		_bone(n)               # gắn điểm đọc từ trước: khung vừa gắn nó còn nằm ở gốc xương
	tick_t = 0.0
	tick = func(_t: float) -> void:
		if ch.level != "swing" or ch._rope == null or not ch._rope.visible or ch.human.climb_pose().weight < 1.0:
			since[0] = 0
			return
		since[0] += 1
		if since[0] < 4:       # 0,15 giây đầu tay còn đang đưa lên nắm; xương đọc được chậm một hai khung
			return
		var ax := ch._rope.global_basis.y.normalized()
		for sd: String in ["L", "R"]:
			var hd := _bone("DEF-hand." + sd)
			var q := hd * Vector3(-HumanAct.PALM if sd == "R" else HumanAct.PALM, HumanAct.WRIST, 0) - ch._rope.global_position
			var off := (q - ax * q.dot(ax)).length()
			if off > far[0]:
				_note["du"] = "%s t=%.2f lệch %s" % [sd, float(ch._swing.t), (ch.human.global_basis.inverse() * (q - ax * q.dot(ax))).snapped(Vector3.ONE * 0.01)]
			far[0] = maxf(far[0], off)
			far[1] += 1
	press("move_fwd")
	press("jump")
	await film("du_day", 1.6)
	press("jump", false)
	press("move_fwd", false)
	tick = Callable()
	print("AR2 du level=", ch.level, " tàu địch=", ch.ship == e, " rise=", BoardBattle.rise(s, e))  # no-tr
	ok(far[1] > 10 and far[0] < 0.08, "du_tay_nam_day", "xa nhất %.3f m, %d mẫu %s" % [far[0], far[1], _note.get("du", "")])
	jump_ok("du")
	w._boarding = {}


func p_phao() -> void:
	var s: Ship = await _ship("long_vuong")
	await wait(0.5)
	var g := Vector2i(1, 0)
	for i in s.gun_loaded[1].size():
		if w._gun_level(1, i) == 0:
			g = Vector2i(1, i)
			break
	s.gun_loaded[g.x][g.y] = false
	var at: Vector3 = w._gun_spot(g.x, g.y, 3.4)
	w._enter_deck(at, -PI * 0.5)
	await wait(0.6)
	start_watch()
	shoot_from([[60.0, 1.0, 4.4, 34.0], [150.0, 1.6, 4.4, 34.0]])
	w.man_gun(g)
	var near := [INF, INF]
	await film("phao_nap", 4.6, func(_t: float) -> void:
		var v: Vector3 = w._vent_at(g).origin
		if ch.human.act != null and ch.human.act.name() == "phao":
			near[0] = minf(near[0], (_bone("DEF-hand.R") * Vector3(-HumanAct.PALM, HumanAct.WRIST + 0.17, 0)).distance_to(v))
			near[1] = minf(near[1], (_bone("DEF-hand.L") * Vector3(HumanAct.PALM, HumanAct.WRIST, 0)).distance_to(v)), 0.2)
	ok(near[0] < 0.12 and near[1] < 0.30, "phao_tay_cham_duoi_nong", "que tới lỗ mồi %.2f m, tay trái %.2f m" % near)
	jump_ok("phao")
	w.leave_gun()
	await wait(0.4)


# ---------- Dưới nước ----------

func _sea_at(d: float) -> Vector3:
	var isl: Island = w.islands[0]
	var sea := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
	var at := isl.global_position + sea.rotated(Vector3.UP, 0.5) * (isl.extent(isl.port_dir) + d)
	return Vector3(at.x, 0.0, at.z)


func p_boi() -> void:
	w.mode = 1
	ch.set_active(true)
	var at := _sea_at(120.0)
	ch.enter_water(at, 0.0)
	await wait(2.0)
	shoot_from([[60.0, 1.0, 5.0, 30.0], [100.0, 0.6, 5.0, 30.0], [180.0, 1.6, 5.0, 30.0]])
	await film("boi_dung_nuoc", 1.4, Callable(), 0.13)
	press("move_fwd")
	await film("boi_vao_da", 1.2)
	await film("boi_thuong", 1.3)
	press("sprint")
	await wait(0.5)
	await film("boi_nhanh", 1.0)
	press("sprint", false)
	ch.cam_pitch = -0.7
	press("crouch")
	await film("boi_lan_xuong", 1.8, Callable(), 0.16)
	press("crouch", false)
	await film("boi_duoi_nuoc", 1.2)
	press("move_fwd", false)
	await film("boi_lo_lung", 1.2)
	press("jump")
	await film("boi_ngoi", 1.8, Callable(), 0.16)
	press("jump", false)
	await wait(1.0)
	ch.hurt(5.0, null, "sword")
	await film("boi_bi_danh", 0.8)
	await p_len_bo()


## Bơi vào bãi: từ nằm bơi sang đứng lội.
func p_len_bo() -> void:
	var isl: Island = w.islands[0]
	var best := Vector3.INF
	var dir := Vector3.ZERO
	for k in 72:
		var a := TAU * k / 72.0
		var d := Vector3(sin(a), 0, cos(a))
		var r0 := -1.0
		for i in 260:
			var q := isl.global_position + d * (isl.extent(Vector2(d.x, d.z)) + 40.0 - i * 0.5)
			var h: float = w.terrain_height(q)
			if h > -1.6 and r0 < 0.0:
				r0 = i
			if h > 0.3:
				if i - r0 > 14 and i - r0 < 80:
					best = isl.global_position + d * (isl.extent(Vector2(d.x, d.z)) + 40.0 - (r0 - 8) * 0.5)
					dir = -d
				break
		if best != Vector3.INF:
			break
	if best == Vector3.INF:
		ok(false, "khong_thay_bai_thoai")
		return
	w.mode = 1
	ch.set_active(true)
	ch.enter_water(Vector3(best.x, -1.0, best.z), 0.0)
	ch.cam_yaw = atan2(-dir.x, -dir.z)
	ch.cam_pitch = -0.2
	shoot_from([[60.0, 1.0, 6.0, 30.0], [95.0, 0.8, 6.0, 30.0]])
	press("move_fwd")
	await until(func() -> bool: return float(w.terrain_height(ch.global_position)) > -1.9, 8.0)
	start_watch()
	var turn := [0.0, NAN]
	tick_t = 0.0
	tick = func(_t: float) -> void:
		var up := ch.human.global_basis.y.normalized()
		var hd := _bone("DEF-head").origin.y
		if not is_nan(turn[1]):
			turn[0] = maxf(turn[0], absf(hd - turn[1]))
		turn[1] = hd
		var _u := up
	await until(func() -> bool: return ch.level == "land", 8.0) if out == "" else await film("len_bo", 3.4, Callable(), 0.15)
	await wait(0.4)
	tick = Callable()
	press("move_fwd", false)
	ok(ch.level == "land", "len_bo_dung_day", ch.level)
	ok(turn[0] < 0.30, "len_bo_dau_khong_giat", "đầu nhảy %.2f m / khung" % turn[0])
	jump_ok("len_bo")


# ---------- Chết ở chỗ không đứng được ----------

func p_chet() -> void:
	# Trên thang tháp.
	var isl: Island = null
	for i_v: Island in w.islands:
		if not w.island_list(i_v, "towers").is_empty():
			isl = i_v
			break
	w._do_land({"type": "port", "island": isl})
	await wait(0.5)
	var tw: Dictionary = w.island_list(isl, "towers")[0]
	ch.place(tw["base"], 0.0)
	await wait(0.6)
	ch.start_climb(tw.get("a", tw["base"]), tw.get("b", tw["top"]), "tower", false, tw)
	ch.climb["u"] = 0.55
	press("move_fwd")
	await wait(0.8)
	press("move_fwd", false)
	shoot_from([[60.0, 0.6, 7.0, 36.0], [150.0, 0.6, 7.0, 36.0]])
	start_watch()
	ch.hurt(1e6, null, "sword")
	await film("chet_tren_thang", 2.4, Callable(), 0.2)
	await wait(0.6)
	var y := ch.human.global_position.y
	var gy: float = w.terrain_height(ch.global_position)
	ok(absf(y - gy) < 0.6, "chet_tren_thang_roi_xuong_dat", "cách đất %.2f m" % (y - gy))
	jump_ok("chet_tren_thang", 0.6)
	_wake_up()
	# Đang nhảy.
	await ashore()
	await wait(0.4)
	press("move_fwd")
	await wait(0.4)
	press("jump")
	await wait(0.25)
	press("jump", false)
	press("move_fwd", false)
	shoot_from(BA)
	ch.hurt(1e6, null, "sword")
	await film("chet_dang_nhay", 1.6, Callable(), 0.14)
	var y2 := ch.human.global_position.y
	var g2: float = w.terrain_height(ch.global_position)
	ok(absf(y2 - g2) < 0.35, "chet_dang_nhay_roi_xuong_dat", "cách đất %.2f m" % (y2 - g2))
	_wake_up()
	# Dưới nước.
	w.mode = 1
	ch.set_active(true)
	ch.enter_water(_sea_at(120.0), 0.0)
	press("move_fwd")
	await wait(1.6)
	press("move_fwd", false)
	shoot_from([[60.0, 1.0, 6.0, 32.0], [95.0, 0.6, 6.0, 32.0]])
	ch.hurt(1e6, null, "sword")
	await film("chet_duoi_nuoc", 3.4, Callable(), 0.3)
	var hd := _bone("DEF-head").origin.y
	var hp := _bone("DEF-hips").origin.y
	ok(absf(hd - hp) < 0.45, "chet_duoi_nuoc_nam_ngang", "đầu %.2f hông %.2f" % [hd, hp])
	_wake_up()


func _wake_up() -> void:
	w._dead = false
	w.hud.fade(0.0, 0.1)
	ch.revive()
	ch.max_hp = 100.0
	ch.hp = 100.0
