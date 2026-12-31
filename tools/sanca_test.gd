extends RefCounted
## GM_SCENE=sanca (AH7 - AH11): săn cá lớn. Chia phần bằng GM_PART:
##   a    trúng rồi phóng tiếp được ngay; lao cắm lại, đi theo thân; đủ số cú thì chết; thưởng một lần
##   b    phóng đủ 8 hướng quanh xuồng, tầm gần tới xa; đỡ ngắm; xuồng xoay, tự giữ cự ly
##   c    xuồng chịu 8 cú, có báo trước, chèo tránh được, trúng lao thì bỏ đòn, vỏ thủng dần
##   d/e  cú cuối: cá lao tới (d) / vọt từ dưới lên (e); nhảy trước khi đập; bơi về, trèo tàu, cá cắn người chậm
##   f    bãi không có cá bơi sẵn, đúng một con; kéo cá; bảng chọn; con to hơn tới trần; Esc; trả trạng thái
##   moi  người chơi trung bình (ngắm lệch vài độ, phản xạ chậm): tỉ lệ thắng, thời gian một trận
##   anh1, anh2, anh3 (anh = cả ba)  chụp ảnh (cần cửa sổ)
## Nhiều phần thì cách nhau dấu phẩy; bỏ trống = a tới f.

static var bad: Array = []
static var _fin := ""        # phần nào chạy trọn tới cuối (lỗi script giữa chừng thì không đặt được)


static func _ok(c: bool, tag: String, info: Variant = "") -> void:
	print("SANCA ", tag, " ok=", c, ("  (" + str(info) + ")") if str(info) != "" else "")
	if not c:
		bad.append(tag)


static func run(w: Node) -> void:
	bad = []
	var part := OS.get_environment("GM_PART")
	w._general_t = 1e9
	w._spawn_t = 1e9
	w._sea_t = 1e9
	_no_enemies(w)
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	w._test_hunt_ship()
	await w._wait(0.8)
	for p: String in (["a", "b", "c", "d", "e", "f"] if part == "" else ["anh1", "anh2", "anh3"] if part == "anh" else Array(part.split(","))):
		_fin = ""
		match p:
			"a": await _part_a(w)
			"b": await _part_b(w)
			"c": await _part_c(w)
			"d": await _part_finale(w, "rush")
			"e": await _part_finale(w, "breach")
			"f": await _part_f(w)
			"moi": await _part_moi(w)
			"anh1": await _anh1(w)
			"anh2": await _anh2(w)
			"anh3": await _anh3(w)
		_ok(_fin != "", "chay_tron_phan_" + p)
	print("SANCA OK" if bad.is_empty() else "SANCA FAIL %s" % str(bad))


static func _no_enemies(w: Node) -> void:
	for e_v: Variant in (w.enemies as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	(w.enemies as Array).clear()


static func _park(w: Node, z: Dictionary) -> void:
	w._enter_sail()
	_no_enemies(w)
	var s: Ship = w.player_ship
	s.hp = s.max_hp
	s.global_position = z["pos"]
	s.rotation.y = 0.0
	s.speed = 0.0
	s.anchored = true
	s.sail_level = 0


## Vào thẳng trận với một con kind ở phía trước mũi xuồng, cách `dist`.
static func _begin(w: Node, kind: String, dist := 25.0, tier := 0) -> BigFish:
	var h: Hunt = w.hunt
	_park(w, Hunt.ZONES[0])
	await w._wait(0.3)
	h.start(Hunt.ZONES[0])
	await w._wait(0.5)
	h._end_intro()
	return h.spawn_test_fish(kind, h.boat.global_position - h.boat.global_transform.basis.z * dist + Vector3(0, -0.8, 0), tier)


static func _mouse(w: Node, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	w.hunt.call("handle_input", e)


## Rê chuột tới khi giữa màn hình chỉ vào at.
static func _look_at(h: Hunt, at: Vector3) -> Vector2:
	var yaw := h._cam_yaw
	var pitch := h._cam_pitch
	for i in 4:
		var t := h.boat.global_position + Vector3(0, 2.3, 0) + Vector3(cos(yaw), 0, -sin(yaw)) * 1.1
		var d := at - t
		yaw = atan2(-d.x, -d.z)
		pitch = atan2(-d.y, Vector2(d.x, d.z).length())
	return Vector2(yaw, clampf(pitch, -0.12, 1.2))


static func _aim_cam(h: Hunt, at: Vector3) -> void:
	var v := _look_at(h, at)
	h._cam_yaw = v.x
	h._cam_pitch = v.y


static func _stick_gap(f: BigFish) -> float:
	# Mũi lao phải ngập đúng BigFish.PEN dưới mặt da đang uốn, dù cá đang bơi / lặn.
	var worst := 0.0
	for i in f.sticks.size():
		var n: Node3D = f.sticks[i].node
		var tip := n.global_position - n.global_transform.basis.z.normalized() * BigFish.TIP
		worst = maxf(worst, absf(tip.distance_to(f.stick_point(i)) - BigFish.PEN))
	return worst


static func _part_a(w: Node) -> void:
	var h: Hunt = w.hunt
	for kind: String in ["white", "ray", "sperm"]:
		var f: BigFish = await _begin(w, kind, 14.0)
		f.set_process(false)
		f.global_transform.basis = Basis(Vector3.UP, h.boat.rotation.y + PI * 0.5)
		var drops := 0
		for i in 3:
			var hp0 := f.hp
			_aim_cam(h, f.global_position)
			_mouse(w, true)
			await w._wait(0.85)
			_aim_cam(h, f.global_position)
			await w.get_tree().process_frame
			_mouse(w, false)
			await w._wait(1.15)
			if f.hp < hp0:
				drops += 1
			print("SANCA ", kind, " lan ", i, " hp ", snappedf(hp0, 0.1), " -> ", snappedf(f.hp, 0.1), " cam=", f.sticks.size())
		_ok(drops == 3 and f.sticks.size() == 3, "phong_tiep_duoc_ngay_sau_khi_trung_" + kind, "%d/3 cú trúng, %d cây còn cắm" % [drops, f.sticks.size()])
		# Thả cho cá bơi, lặn, quẫy: lao vẫn dính đúng chỗ.
		f.set_process(true)
		f.boat = h.boat
		var worst := 0.0
		var t := 0.0
		f._go("dive")
		while t < 6.0:
			await w.get_tree().process_frame
			t += w.get_process_delta_time()
			worst = maxf(worst, _stick_gap(f))
		_ok(worst < 0.03 and f.sticks.size() == 3, "lao_dinh_theo_than_" + kind, "lệch lớn nhất %.3f m" % worst)
		if kind == "white":
			var gold0 := Game.gold
			var n := 0
			while f.alive and n < 30:
				f.hurt(f.strike_damage(1.0))
				n += 1
			_ok(n + 3 == int(f.hits), "du_so_cu_thi_chet", "%d cú" % (n + 3))
			var once := Game.gold - gold0
			_ok(once == int(f.max_hp * Hunt.GOLD_PER_HP), "thuong_ngay_khi_chet", once)
			f.died.emit(f)
			_ok(Game.gold - gold0 == once, "thuong_mot_lan")
			_ok(f.sticks.size() == 3 and is_instance_valid(f.sticks[0].node), "chet_roi_lao_van_cam")
		h.abort()
		await w._wait(0.3)
	_fin = "xong"


static func _part_b(w: Node) -> void:
	var h: Hunt = w.hunt
	var f: BigFish = await _begin(w, "white", 16.0)
	f.set_process(false)
	f.max_hp = 1e6
	f.hp = 1e6
	h.set_process(true)
	for dist: float in [9.0, 18.0, 38.0]:
		var hits := 0
		var miss: Array = []
		for i in 8:
			var a := TAU * i / 8.0
			var dir := Vector3(-sin(h._yaw + a), 0, -cos(h._yaw + a))
			var at := h.boat.global_position + dir * (dist + (3.0 if i in [3, 4, 5] else 0.0))
			f.global_position = Vector3(at.x, Waves.height(at.x, at.z) - 0.8, at.z)
			f.global_transform.basis = Basis(Vector3.UP, h._yaw + a + PI * 0.5)
			# Ngắm lệch 3 độ (người chơi thường).
			_aim_cam(h, f.global_position)
			h._cam_yaw += deg_to_rad(3.0) * (1.0 if i % 2 == 0 else -1.0)
			f.hp = f.max_hp
			var hp0 := f.hp
			_mouse(w, true)
			await w._wait(0.85)
			_mouse(w, false)
			await w._wait(2.0)
			if f.hp < hp0:
				hits += 1
			else:
				miss.append(i * 45)
		_ok(hits == 8, "phong_du_8_huong_%dm" % int(dist), "%d/8 trượt=%s" % [hits, str(miss)])
	# Xoay tại chỗ.
	f.set_process(true)
	var y0 := h._yaw
	Input.action_press("move_left")
	await w._wait(1.5)
	Input.action_release("move_left")
	_ok(absf(wrapf(h._yaw - y0, -PI, PI)) > 1.5, "xoay_xuong_tai_cho", "%.2f rad trong 1,5 s" % absf(wrapf(h._yaw - y0, -PI, PI)))
	# Bỏ tay: người chèo tự giữ cự ly.
	f.boat = h.boat
	f._atk_cd = 1e9
	f.global_position = h.boat.global_position + Vector3(48, -0.8, 0)
	var t := 0.0
	var inside := 0.0
	var reach := 0.0
	while t < 40.0:
		await w.get_tree().process_frame
		var dt: float = w.get_process_delta_time()
		t += dt
		f._atk_cd = 1e9
		if t > 10.0:
			var d := Vector2(f.global_position.x - h.boat.global_position.x, f.global_position.z - h.boat.global_position.z).length()
			inside += dt if d > 6.0 and d < 26.0 else 0.0
			reach += dt if f.reachable() else 0.0
	_ok(inside > 25.0, "tu_giu_cu_ly", "%.0f/30 s trong tầm 6 - 26 m" % inside)
	_ok(reach > 18.0, "ca_noi_du_lau", "%.0f/30 s với tới được" % reach)
	# Tầm nhìn với không đụng tàu.
	h.boat.global_position = w.player_ship.global_position + w.player_ship.right() * (w.player_ship.half_beam + 5.0)
	h._yaw = atan2((w.player_ship as Ship).right().x, (w.player_ship as Ship).right().z)
	Input.action_press("move_fwd")
	await w._wait(4.0)
	Input.action_release("move_fwd")
	var l: Vector3 = w.player_ship.visual.to_local(h.boat.global_position)
	_ok(absf(l.x) > (w.player_ship as Ship).half_beam + 1.0, "xuong_khong_vao_vo_tau", "%.1f m cách tim tàu" % absf(l.x))
	h.abort()
	await w._wait(0.3)
	_fin = "xong"


static func _part_c(w: Node) -> void:
	var h: Hunt = w.hunt
	var f: BigFish = await _begin(w, "white", 16.0)
	h.scenes.force = "rush"
	var gaps: Array = []
	var last := -1.0
	var warn_at := -1.0
	var leads: Array = []
	var t := 0.0
	var hp := h.boat_hp
	var cb := func(_f: BigFish) -> void: warn_at = t
	f.warned.connect(cb)
	var warns: Array = []
	f.warned.connect(func(_f: BigFish) -> void: warns.append(1))
	var prev_state := ""
	_ok(h.boat_hp == 8, "xuong_8_mang", h.boat_hp)
	while h.state == "hunting" and t < 400.0:
		await w.get_tree().process_frame
		t += w.get_process_delta_time()
		if f.state == "warn" and prev_state != "warn":
			warn_at = t
		prev_state = f.state
		if h.boat_hp < hp:
			hp = h.boat_hp
			if last > 0.0:
				gaps.append(t - last)
			last = t
			leads.append(t - warn_at)
			print("SANCA cu danh ", 8 - hp, " t=", snappedf(t, 0.1), " bao truoc=", snappedf(t - warn_at, 0.1), " lo=", h._holes.size())
	var sum := 0.0
	var mn := 1e9
	for g: float in gaps:
		sum += g
		mn = minf(mn, g)
	_ok(h.state == "finale" and hp == 0, "du_8_cu_moi_vo", "t=%.0f s" % t)
	_ok(mn > 4.5 and sum / maxf(1.0, gaps.size()) < 22.0, "danh_day_hon_ma_kip_tho", "cách nhau tb %.1f s, gần nhất %.1f s" % [sum / maxf(1.0, gaps.size()), mn])
	var ml := 1e9
	for x: float in leads:
		ml = minf(ml, x)
	_ok(ml > 1.0, "co_bao_truoc", "ít nhất %.1f s từ lúc báo tới lúc trúng" % ml)
	h.abort()
	await w._wait(0.3)
	# Né: thấy báo thì 0,7 s sau chèo tới hết sức.
	for kind: String in ["white", "orca", "ray", "sperm", "humpback"]:
		var dodged := 0
		var tries := 0
		f = await _begin(w, kind, 16.0)
		for i in 4:
			f._atk_cd = 0.0
			f._go("stalk")
			var hp0 := h.boat_hp
			t = 0.0
			var seen := -1.0
			var in_atk := false
			while t < 22.0:
				await w.get_tree().process_frame
				t += w.get_process_delta_time()
				if f.attacking():
					in_atk = true
					if seen < 0.0:
						seen = t
				if seen >= 0.0 and t > seen + 0.7:
					# Chèo ngang hướng cá lao tới.
					var to := (h.boat.global_position - f.global_position) * Vector3(1, 0, 1)
					var fwd := -h.boat.global_transform.basis.z
					Input.action_press("move_fwd")
					var cr := to.normalized().cross(fwd).y
					if f.state == "slap":
						# Đuôi giơ trước mũi thì chèo lùi, sau lái thì chèo tới.
						var tl := (f.tail_tip() - h.boat.global_position).dot(fwd)
						if tl > 0.0:
							Input.action_release("move_fwd")
							Input.action_press("move_back")
					if f.state != "slap" and absf(to.normalized().dot(fwd)) > 0.5:
						Input.action_press("move_left" if cr > 0.0 else "move_right")
					else:
						Input.action_release("move_left")
						Input.action_release("move_right")
				if in_atk and not f.attacking():
					break
			for ac: String in ["move_fwd", "move_back", "move_left", "move_right"]:
				Input.action_release(ac)
			tries += 1
			if h.boat_hp == hp0:
				dodged += 1
			await w._wait(0.5)
		_ok(dodged >= 2, "ne_duoc_" + kind, "%d/%d lần" % [dodged, tries])
		h.abort()
		await w._wait(0.3)
	# Trúng lao lúc đang lấy đà / lao tới thì bỏ đòn.
	f = await _begin(w, "white", 16.0)
	f._stagger = 0
	f._go("charge")
	f.hurt(f.strike_damage(1.0))
	_ok(f.attacking(), "mot_cu_chua_du_bo_don", f.state)
	f.hurt(f.strike_damage(1.0))
	_ok(not f.attacking() and f._atk_cd > 5.0, "trung_lao_thi_bo_don", f.state)
	h.abort()
	await w._wait(0.3)
	_fin = "xong"


static func _part_finale(w: Node, kind: String) -> void:
	var h: Hunt = w.hunt
	var f: BigFish = await _begin(w, "white", 16.0)
	var crew0 := Game.crew.size()
	var s: Ship = w.player_ship
	var on0: int = s.crew.size()
	h.scenes.force = kind
	h.boat_hp = 1
	f.rammed.emit(f)
	_ok(h.state == "finale", "vao_canh_cuoi_" + kind)
	var sc := h.scenes
	var t := 0.0
	var wet_at := -1.0
	var near := 1e9
	while h.state == "finale" and t < 12.0:
		await w.get_tree().process_frame
		t += w.get_process_delta_time()
		if h.state != "finale":
			break
		var all := true
		for j: Dictionary in sc._jump:
			all = all and j.st == "swim"
			# Không ai bị cá xuyên qua.
			var n := j.n as Node3D
			var rel := f.global_transform.affine_inverse() * (n.global_position + Vector3(0, 0.9, 0))
			if j.st == "swim" or j.st == "air":
				near = minf(near, Vector2(rel.x, rel.y).length() if absf(rel.z) < f.length * 0.5 else 99.0)
		if all and wet_at < 0.0:
			wet_at = t
			_ok(not sc._broken, "nhay_truoc_khi_dap_" + kind, "xuống nước hết ở %.2f s, cá đập ở %.2f s" % [wet_at, sc._t_imp])
	_ok(near > f.body_radius() + 0.4, "ca_khong_xuyen_nguoi_" + kind, "gần nhất %.1f m" % near)
	_ok(not h.active and h.swim.running and w.character.level == "swim", "tra_dieu_khien_boi_" + kind, w.character.level)
	_ok(h.can_start().is_empty(), "dang_boi_thi_chua_san_tiep_" + kind)
	_ok(is_instance_valid(sc.wreck) and sc.wreck.bits.size() >= 14, "xuong_vo_manh_" + kind, sc.wreck.bits.size() if is_instance_valid(sc.wreck) else 0)
	# Người chơi: "rush" thì bơi thẳng về và trèo lên; "breach" thì đứng yên một lúc cho cá cắn rồi mới bơi.
	var ch := w.character as PlayerCharacter
	ch.hp = 100.0
	t = 0.0
	var min_hp := 100.0
	var last_hp := 100.0
	var climbed := {}
	while h.swim.running and t < 120.0:
		await w.get_tree().process_frame
		t += w.get_process_delta_time()
		if ch.hp < last_hp - 3.0:
			print("SANCA mat mau ", kind, " t=", snappedf(t, 0.1), " ", snappedf(last_hp, 1), " -> ", snappedf(ch.hp, 1), " level=", ch.level, " cach tau ", snappedf(ch.global_position.distance_to(s.global_position), 0.1),
				" ca ", snappedf(f.nose().distance_to(ch.global_position), 0.1) if is_instance_valid(f) else -1.0, " ", (f.global_position - ch.global_position).snappedf(0.1) if is_instance_valid(f) else Vector3.ZERO, " ", h.swim._fs, " can=", h.swim.bites, " shark=", w.get_tree().root.find_children("*", "Shark", true, false).map(func(n: Node) -> float: return snappedf((n as Node3D).global_position.distance_to(ch.global_position), 0.1)).filter(func(d: float) -> bool: return d < 40.0))
		if fmod(t, 2.0) < w.get_process_delta_time() and t > 14.0:
			print("SANCA boi t=", snappedf(t, 0.1), " hp=", snappedf(ch.hp, 1), " level=", ch.level, " trong he tau=", s.visual.to_local(ch.global_position).snappedf(0.1), " tho=", snappedf(float(ch.get("breath")) if ch.get("breath") != null else -1.0, 0.1), " me_done=", h.swim._me_done, " ", h.swim._fs)
		last_hp = ch.hp
		min_hp = minf(min_hp, ch.hp)
		for m: Dictionary in h.swim.men:
			if str(m.st) in ["wall", "mantle"]:
				climbed[int(m.id)] = true
		if ch.level == "swim" and (kind == "rush" or t > 6.0):
			var lt := ShipLayout.ladder_near(s.prof, ShipLayout.t_of(s.prof, s.visual.to_local(ch.global_position).z))
			var side := signf(s.visual.to_local(ch.global_position).x)
			var hp := PlayerCharacter._hull_point(s.prof, lt, 0.0, side)
			var to: Vector3 = s.visual.to_global(hp[0]) - ch.global_position
			ch.cam_yaw = atan2(-to.x, -to.z)
			Input.action_press("move_fwd")
			if kind == "rush":
				Input.action_press("sprint")
		elif ch.level == "hull":
			Input.action_press("move_fwd")
		else:
			Input.action_release("move_fwd")
			Input.action_release("sprint")
	Input.action_release("move_fwd")
	Input.action_release("sprint")
	_ok(not h.swim.running and ch.ship == s, "ca_nhom_ve_tau_" + kind, "%.0f s, máu thấp nhất %.0f, cắn %d, mất %d người" % [t, min_hp, h.swim.bites, h.swim.lost])
	_ok(climbed.size() + h.swim.lost >= 2, "thuy_thu_treo_thang_" + kind, climbed.size())
	if kind == "breach":
		_ok(min_hp < 100.0, "boi_cham_bi_can", min_hp)
	await w._wait(0.5)
	_ok(Game.crew.size() == crew0 - h.swim.lost and s.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c)).size() >= on0 + 2 - h.swim.lost, "du_thuy_thu_" + kind,
		"%d người, trên tàu %d (lúc đi săn %d)" % [Game.crew.size(), s.crew.size(), on0])
	await w._wait(7.0)
	_ok(w.get_tree().get_nodes_in_group("sea_beast").filter(func(n: Node) -> bool: return n is BigFish).is_empty(), "ca_bo_di_" + kind)
	_fin = "xong"


static func _fish_count(w: Node) -> int:
	return w.get_tree().get_nodes_in_group("sea_beast").filter(func(n: Node) -> bool: return n is BigFish and not n.is_queued_for_deletion()).size()


static func _part_f(w: Node) -> void:
	var h: Hunt = w.hunt
	var s: Ship = w.player_ship
	_park(w, Hunt.ZONES[1])
	await w._wait(7.0)      # con của phần thử trước (nếu có) lặn đi mất rồi
	_ok(_fish_count(w) == 0, "bai_khong_co_ca_boi_san", _fish_count(w))
	# Bốn bãi săn vẫn là biển sâu (đảo mới không lấn vào).
	for z: Dictionary in Hunt.ZONES:
		var top := -1e9
		for i in 24:
			for r: float in [0.0, 120.0, 240.0]:
				top = maxf(top, float(w.terrain_height((z["pos"] as Vector3) + Vector3(cos(TAU * i / 24.0), 0, sin(TAU * i / 24.0)) * r)))
		_ok(top < -6.0, "bai_san_nuoc_sau_" + str(z["id"]), top)
	s.sail_level = 1
	s.anchored = false
	h.start(h.can_start())
	await w._wait(0.6)
	_ok(_fish_count(w) == 1 and h.fish.size() == 1, "dung_mot_con", _fish_count(w))
	h.level = 0
	h._set_off()
	await w._wait(0.6)
	h._end_intro()
	var steps := Hunt.ladder(h.zone)
	var hp_last := 0.0
	var gold_last := 0
	for i in steps.size() + 1:
		var f := h.quarry
		var g0 := Game.gold
		_ok(_fish_count(w) == 1, "van_dung_mot_con_%d" % i, _fish_count(w))
		if i < steps.size():
			_ok(f.max_hp > hp_last, "con_%d_to_hon" % i, "%s bậc %d dài %.1f m, máu %.0f, %d cú" % [f.kind, f.tier, f.length, f.max_hp, ceili(f.hits)])
		else:
			_ok(is_equal_approx(f.max_hp, hp_last), "toi_tran", "%.0f" % f.max_hp)
		hp_last = f.max_hp
		f.hurt(1e6)
		var gain := Game.gold - g0
		_ok(gain >= gold_last, "thuong_tang_%d" % i, gain)
		gold_last = gain
		if i == 0:
			var t := 0.0
			var top := -99.0
			while h.state == "hunting" and t < 9.0:
				await w.get_tree().process_frame
				t += w.get_process_delta_time()
				if t > 4.2 and h.state == "hunting":
					top = f.global_position.y - Waves.height(f.global_position.x, f.global_position.z)
			_ok(top > -f.length * 0.1 and absf(absf(f._roll) - float(f.death().roll)) < 0.3, "chet_ngua_bung_noi_len", "cách mặt nước %.2f m, lật %.1f rad" % [top, f._roll])
			_ok(h.state == "haul", "sang_canh_keo_ca", h.state)
			t = 0.0
			while h.state == "haul" and t < 10.0:
				await w.get_tree().process_frame
				t += w.get_process_delta_time()
			_ok(h.scenes._pullers.size() >= 2, "co_nguoi_keo_day", h.scenes._pullers.size())
		else:
			h._done_t = 0.01
			await w._wait(0.6)
			h.scenes.skip()
			await w._wait(0.1)
		_ok(h.state == "choice" and w.hud.modal == "san", "bang_chon_%d" % i, h.state)
		if i < steps.size():
			h.scenes.choose("more")
			await w._wait(1.0)
			_ok(h.state == "intro" and h.boat_hp == 8, "con_ke_%d" % (i + 1), h.state)
			await w._wait(0.3)
			h._end_intro()
	var g1 := Game.gold
	w.hud.close_modal()          # Esc
	await w._wait(1.2)
	_ok(not h.active and Game.gold == g1, "esc_khong_mat_thuong", Game.gold - g1)
	_ok(w.mode == 0 and s.sail_level == 1 and not s.anchored, "ve_dung_trang_thai_cam_lai", "buồm %d neo %s" % [s.sail_level, s.anchored])
	_ok(_fish_count(w) == 0, "di_roi_khong_con_ca", _fish_count(w))
	# Đi từ boong (AH6): về đúng chỗ đứng.
	_park(w, Hunt.ZONES[1])
	var at := Vector3.ZERO
	# Chỗ giữa boong không sát việc nào khác (thang, cửa, súng) để F là xuống xuồng săn.
	for i in 24:
		var sx := 1.4 if i % 2 else -1.4
		var sz := lerpf(-0.25, 0.25, i / 23.0) * float(s.prof.L)
		at = ShipLayout.free_near(s.prof, s.obstacles, Vector3(sx, ShipLayout.floor_y(s.prof, sx, sz), sz))
		w._enter_deck(at, 0.7)
		await w._wait(0.1)
		w._update_foot()
		if str(w._foot_opt.get("type", "")) == "hunt":
			break
	await w._wait(0.3)
	at = w.character.local
	w._update_foot()
	w._interact()
	await w._wait(0.6)
	_ok(h.active, "bam_F_tren_boong_vao_san", "%s opt=%s can=%s level=%s cho=%s" % [h.state, w._foot_opt.get("type", "-"), not h.can_start().is_empty(), w.character.level, at])
	h._end_intro()
	h.return_to_ship()
	await w._wait(1.2)
	_ok(w.mode == 1 and w.character.ship == s and w.character.local.distance_to(at) < 0.4, "di_tu_boong_ve_dung_cho", w.character.local.distance_to(at))
	w._enter_sail()
	_fin = "xong"


## Người chơi trung bình với bản mới: thấy cá trễ 0,33 s, ngắm lệch vài độ, một nửa số lần thấy báo thì chèo né.
static func _part_moi(w: Node) -> void:
	var h: Hunt = w.hunt
	var rng := RandomNumberGenerator.new()
	var kinds: Array = ["white", "ray", "orca", "humpback", "sperm"]
	if OS.get_environment("GM_KIND") != "":
		kinds = OS.get_environment("GM_KIND").split(",")
	var n_tr := 5
	# GM_KEM=1: người chơi kém (ngắm lệch gấp đôi, phóng chậm, ít né).
	var weak := OS.get_environment("GM_KEM") == "1"
	var nz := 2.2 if weak else 1.0
	for kind: String in kinds:
		var wins := 0
		var tsum := 0.0
		var throws := 0
		var hits_all := 0
		var left := 0
		for trial in n_tr:
			rng.seed = trial * 77 + 5
			seed(trial * 31 + 7)
			var tier := int(OS.get_environment("GM_TIER"))
			var f: BigFish = await _begin(w, kind, 25.0, tier)
			var t := 0.0
			var err := Vector2.ZERO
			var seen: Array = []
			var charge_for := 1.0
			var warn_t := -1.0
			var dodge := false
			var dodge_key := "move_fwd"
			var wait := 0.0
			while t < 300.0 and h.active and h.state == "hunting" and is_instance_valid(f) and f.alive:
				await w.get_tree().process_frame
				var dt: float = w.get_process_delta_time()
				t += dt
				seen.append(f.global_position)
				if seen.size() > 10:
					seen.pop_front()
				err = err.lerp(Vector2(rng.randfn(0.0, 0.35), rng.randfn(0.0, 0.22)) * nz, dt * 2.0)
				var want := _look_at(h, seen[0]) + err
				h._cam_yaw = rotate_toward(h._cam_yaw, want.x, 2.5 * dt)
				h._cam_pitch = move_toward(h._cam_pitch, clampf(want.y, -0.12, 1.2), 1.5 * dt)
				wait -= dt
				if h._charge_t < 0.0:
					if f.reachable() and wait <= 0.0:
						_mouse(w, true)
						charge_for = rng.randf_range(0.5, 1.3)
				elif h._charge_t > charge_for:
					_mouse(w, false)
					throws += 1
					wait = rng.randf_range(1.2, 2.2) + (rng.randf_range(1.0, 3.0) if weak else 0.0)
				if f.attacking() and warn_t < 0.0:
					warn_t = t
					dodge = rng.randf() < (0.2 if weak else 0.5)
					var tl2 := (f.tail_tip() if f.state == "slap" else f.global_position) - h.boat.global_position
					dodge_key = "move_back" if tl2.dot(-h.boat.global_transform.basis.z) > 0.0 else "move_fwd"
				elif not f.attacking():
					warn_t = -1.0
				if dodge and warn_t >= 0.0 and t > warn_t + 0.8:
					Input.action_press(dodge_key)
				else:
					Input.action_release(dodge_key)
			Input.action_release(dodge_key)
			var hits := f.sticks.size() if is_instance_valid(f) else 0
			hits_all += hits
			left += h.boat_hp
			var win: bool = is_instance_valid(f) and not f.alive
			if win:
				wins += 1
				tsum += t
			print("SANCA moi ", kind, " tran=", trial, " thang=", win, " t=", snappedf(t, 0.1), " trung=", hits, " xuong=", h.boat_hp, " state=", h.state)
			h.abort()
			await w._wait(0.5)
			_no_enemies(w)
		print("SANCA MOI ", kind, " bac=", OS.get_environment("GM_TIER"), " kem=", weak, " ti le thang=", wins, "/", n_tr, " tg tb=", snappedf(tsum / maxf(1.0, wins), 0.1), " phong=", throws, " trung=", hits_all, " xuong con tb=", float(left) / n_tr)
	_fin = "xong"


# ---------- Ảnh ----------

static func _snap(w: Node, tag: String) -> void:
	await w._shot(tag)


## Lao cắm nhiều cây, phóng ngược ra sau, rút lao, xuồng hư, bóng cá lặn.
static func _anh1(w: Node) -> void:
	var h: Hunt = w.hunt
	var f: BigFish = await _begin(w, "white", 15.0)
	f._atk_cd = 1e9
	h._prompt_t = 0.0
	for i in 4:
		f._air_t = 20.0
		_mouse(w, true)
		var t := 0.0
		while t < 0.8:
			await w.get_tree().process_frame
			t += w.get_process_delta_time()
			_aim_cam(h, f.global_position)
		if i == 1:
			await _snap(w, "gong")
		_mouse(w, false)
		if i == 0:
			await w._wait(0.12)
			await _snap(w, "vung")
			await w._wait(0.42)
			await _snap(w, "rut1")
			await w._wait(0.2)
			await _snap(w, "rut2")
			await w._wait(0.6)
		else:
			await w._wait(1.3)
	f._go("stalk")
	f._air_t = 20.0
	await w._wait(1.5)
	h._cam.set_meta("free", true)
	h.set_process(false)
	for k in 2:
		var side := f.global_transform.basis.x * (1.0 if k == 0 else -1.0)
		h._cam.global_position = f.global_position + side * 5.0 + Vector3(0, 3.0, 0)
		h._cam.look_at(f.global_position)
		await _snap(w, "cam%d" % k)
		await w._wait(0.4)
	h.set_process(true)
	# Xuồng hư dần.
	for n in 6:
		h.boat_hp -= 1
		h._break_plank(1.0 if n % 3 else -1.0, -1.9 + n * 0.75)
		if n in [1, 5]:
			await w._wait(0.7)
			h.set_process(false)
			h._cam.global_position = h.boat.global_transform * Vector3(4.6, 3.0, -1.0)
			h._cam.look_at(h.boat.global_position + Vector3(0, 0.3, 0))
			await _snap(w, "hu%d" % (n + 1))
			h.set_process(true)
	# Cá lặn: bóng dưới nước.
	f._go("dive")
	f._dive_for = 6.0
	await w._wait(2.6)
	_aim_cam(h, f.global_position)
	await w._wait(0.1)
	await _snap(w, "lan")
	# Sắp húc.
	f._atk_cd = 0.0
	f._go("runup")
	var t2 := 0.0
	while f.state != "warn" and t2 < 8.0:
		await w.get_tree().process_frame
		t2 += w.get_process_delta_time()
		_aim_cam(h, f.global_position)
	await w._wait(1.0)
	_aim_cam(h, f.global_position)
	await _snap(w, "bao")
	h.abort()
	_fin = "xong"


## Hai cảnh cuối và đoạn bơi về.
static func _anh2(w: Node) -> void:
	var h: Hunt = w.hunt
	var only := OS.get_environment("GM_KIND")
	for kind: String in ["rush", "breach"]:
		var f: BigFish = await _begin(w, only if only != "" else ("white" if kind == "rush" else "orca"), 16.0)
		h.scenes.force = kind
		h.boat_hp = 1
		f.rammed.emit(f)
		var marks: Array = [1.2, 1.95, 2.35, 2.7, 3.12, 3.6, 4.5] if kind == "rush" else [1.1, 1.75, 2.1, 2.4, 2.75, 3.1, 3.7, 4.6]
		for m: float in marks:
			while h.state == "finale" and h.scenes._t < m:
				await w.get_tree().process_frame
			await _snap(w, "%s_%d" % [kind, int(m * 100)])
		var t := 0.0
		while h.state == "finale" and t < 8.0:
			await w.get_tree().process_frame
			t += w.get_process_delta_time()
		await w._wait(1.6)
		var ch := w.character as PlayerCharacter
		var s: Ship = w.player_ship
		var to := s.global_position - ch.global_position
		ch.cam_yaw = atan2(-to.x, -to.z)
		await w._wait(0.3)
		await _snap(w, kind + "_boi")
		var cam := Camera3D.new()
		w.add_child(cam)
		cam.current = true
		t = 0.0
		var got := {}
		while h.swim.running and t < 45.0:
			await w.get_tree().process_frame
			t += w.get_process_delta_time()
			for m2: Dictionary in h.swim.men:
				var n := m2.n as Node3D
				var st := str(m2.st)
				var key := st + str(m2.id)
				if got.has(key) or st == "dead":
					continue
				if st == "swim" and t < 4.0:
					continue
				if st == "wall" and float(m2.t) < 0.7 or st == "mantle" and float(m2.t) < 0.35:
					continue
				got[key] = true
				var out := (n.global_position - s.global_position) * Vector3(1, 0, 1)
				cam.global_position = n.global_position + out.normalized() * 5.0 + Vector3(2.2, 2.2, 0)
				cam.look_at(n.global_position + Vector3(0, 0.9, 0))
				await _snap(w, "%s_%s%d" % [kind, st, got.size()])
			if got.size() >= 6:
				break
		cam.queue_free()
		ch.camera.current = true
		h.swim._stop()
		w._enter_sail()
		w.on_crew_hired()
		await w._wait(0.5)
	_fin = "xong"


## Cá chết nổi, kéo cá lên mạn, bảng chọn.
static func _anh3(w: Node) -> void:
	var h: Hunt = w.hunt
	var kinds := OS.get_environment("GM_KIND")
	for kind: String in (kinds.split(",") if kinds != "" else ["white", "humpback"]):
		var f: BigFish = await _begin(w, kind, 17.0)
		for i in 5:
			var ax := f.global_transform.basis
			var at := f.global_position + ax.z * f.length * (0.3 - i * 0.12) + Vector3(0, f.body_radius(), 0)
			var l := MeshInstance3D.new()
			l.mesh = Whaleboat.harpoon_mesh()
			w.add_child(l)
			f.stick(l, at, (Vector3(0, -0.45, 0) - ax.x * (1.0 if i % 2 else -0.8) + ax.z * 0.2).normalized())
		f.hurt(1e6)
		var t := 0.0
		while h.state == "hunting" and t < 9.0:
			await w.get_tree().process_frame
			t += w.get_process_delta_time()
			if h.boat != null:
				_aim_cam(h, f.global_position)
			if absf(t - 1.6) < 0.02:
				await _snap(w, kind + "_chet1")
			if absf(t - 4.6) < 0.02:
				await _snap(w, kind + "_chet2")
		for m: float in [0.9, 2.6, 4.2, 6.6]:
			while h.state == "haul" and h.scenes._t < m:
				await w.get_tree().process_frame
			await _snap(w, "%s_keo%d" % [kind, int(m * 10)])
		while h.state == "haul":
			await w.get_tree().process_frame
		await w._wait(0.4)
		await _snap(w, kind + "_bang")
		# Nhìn gần người kéo dây.
		var e: Dictionary = h.scenes._pullers[0] if not h.scenes._pullers.is_empty() else {}
		if not e.is_empty():
			h.set_process(false)
			h.scenes._menu.visible = false
			var n := e.n as Node3D
			h._cam.global_position = n.global_position + n.global_transform.basis * Vector3(2.4, 1.9, 1.6)
			h._cam.look_at(n.global_position + Vector3(0, 1.0, 0))
			for k in 2:
				h.scenes._t = 0.4 + HuntScenes.PULL * (0.1 + 0.45 * k)
				h.scenes._pose_haul(0.0)
				h._cam.global_position = n.global_position + n.global_transform.basis * Vector3(2.4, 1.9, 1.6)
				h._cam.look_at(n.global_position + Vector3(0, 1.0, 0))
				await _snap(w, "%s_tay%d" % [kind, k])
			var n2 := (h.scenes._pullers[-1] as Dictionary).n as Node3D
			var sd := float((h.scenes._pullers[-1] as Dictionary).side)
			h._cam.global_position = n2.global_position + (n2.get_parent() as Node3D).global_transform.basis * Vector3(sd * 0.5, 1.7, -3.0)
			h._cam.look_at(n2.global_position + Vector3(0, 0.95, 0))
			await _snap(w, "%s_tay2" % kind)
			h.set_process(true)
		h.abort()
		await w._wait(0.4)
	_fin = "xong"
