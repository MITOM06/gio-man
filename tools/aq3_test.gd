extends "res://tools/dongtac_test.gd"
## GM_SCENE=aq3: leo thang (mọi loại), khom mà ngắm / bắn / nạp, cá chết, kéo cá. GM_PART chọn phần, cách nhau dấu phẩy:
##   cot (dây chằng cột buồm), man (thang mạn), thap (chòi canh), den (hải đăng), cau (cầu ván ra bến), nha (thang nhà),
##   linh (lính trèo mạn), bac (bậc thang đi bộ), khom, ca, keo. Để keo sau cùng (xong keo còn ở trong cuộc săn).
##   Thang dây ở đền, thang băng: kịch bản temple, frost.
## Trống = các phần leo + khom. In "AQ3 <mục> ok=..." rồi "AQ3 OK" / "AQ3 FAIL [...]".
## Chụp dải khung hình: chạy có cửa sổ, thêm --fixed-fps 60 và GM_FILM=<thư mục>.

const SIDE := [[90.0, 1.0, 5.2, 30.0], [150.0, 1.1, 5.2, 30.0], [186.0, 1.1, 5.2, 30.0]]
var eye := Callable()      # máy quay riêng: eye.call(i, cam)


static func run(world: Node) -> void:
	var t: Node = (load("res://tools/aq3_test.gd") as Script).new()
	world.add_child(t)
	await t.call("go", world)


func ok(c: bool, tag: String, info := "") -> void:
	print("AQ3 ", tag, " ok=", c, ("  (" + info + ")") if info != "" else "")
	if not c:
		bad.append(tag)


func go(world: Node) -> void:
	w = world
	ch = w.character
	on = ch
	out = OS.get_environment("GM_FILM")
	w._general_t = 1e9
	w._spawn_t = 1e9
	w._sea_t = 1e9
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	var parts := OS.get_environment("GM_PART")
	if parts == "":
		parts = "cot,man,thap,khom"
	for p: String in parts.split(","):
		if has_method("p_" + p):
			await call("p_" + p)
		else:
			ok(false, "khong_co_phan_" + p)
	print("AQ3 OK" if bad.is_empty() else "AQ3 FAIL %s" % [bad])
	w.get_tree().quit()


func _aim() -> void:
	if eye.is_valid():
		for i in cams.size():
			eye.call(i, cams[i].get_child(0) as Camera3D)
		return
	super()


func hold(act: String, on_: bool) -> void:
	press(act, on_)


## Đợi tới khi rời trạng thái đang có (hoặc hết giờ). Trả số giây.
func until(done: Callable, most: float) -> float:
	var t := 0.0
	while t < most and not done.call():
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	return t


# ---------- Leo ----------

var _hand := 0.0
var _foot := 0.0
var _n := 0
var _back := 0            # số lần thấy người quay lưng vào thang
var _moved := {}          # tay / chân nào đã đổi bậc
var _last := Vector3.INF
var _jump := 0.0          # bước nhảy lớn nhất của người trong một khung (m)


var tick := Callable()    # đo mỗi khung hình: tick.call(giây từ lúc bắt đầu)
var tick_t := 0.0


## Theo dõi người đang leo mỗi khung hình, độc lập với quay phim.
func _process(d: float) -> void:
	if tick.is_valid():
		tick_t += d
		tick.call(tick_t)
	if w == null or not is_instance_valid(on):
		return
	var h := _human()
	if h == null or not h.is_inside_tree():
		return
	var at := h.global_position
	# Tính theo khung 1/30 giây: máy chạy chậm, khung dài hơn thì quãng dời được phép dài theo.
	if _last != Vector3.INF and at.distance_to(_last) / maxf(1.0, d * 30.0) > _jump:
		_jump = at.distance_to(_last) / maxf(1.0, d * 30.0)
		_note["nhay"] = "%s %s %s" % [_was, _where(), at - _last]
	_last = at
	_was = _where()
	var cp: ClimbPose = h.climb_pose() if h.has_method("climb_pose") else null
	if cp == null or cp.mode != "ladder" or cp.weight < 0.99 or h._climb_mode != "ladder":
		return
	_n += 1
	if cp.gap_of("tay") > maxf(_hand, 0.05):
		_note["tay"] = "%s s=%.2f %s" % [_where(), ch.global_position.y, cp.limbs.map(func(d: Dictionary) -> int: return d.k)]
	if cp.gap_of("chan") > maxf(_foot, 0.05):
		_note["chan"] = "%s %s" % [_where(), cp.limbs.map(func(d: Dictionary) -> int: return d.k)]
	_hand = maxf(_hand, cp.gap_of("tay"))
	_foot = maxf(_foot, cp.gap_of("chan"))
	for i in 4:
		if float(cp.limbs[i].t) < 1.0:
			_moved[i] = true
	var z := (h.global_basis.z).normalized()
	var o: Vector3 = cp.line.out
	if on == ch and str(ch.climb.get("kind", "")) == "tower" and z.dot(o) > -0.5:
		_back += 1


var _note := {}
var _was := ""


func _where() -> String:
	if on != ch:
		return str(on.get("trav"))
	return "%s %s u=%.3f rungs=%s" % [ch.level, ch.climb.get("stage", "") if ch.level == "climb" else "", float(ch.climb.get("u", 0.0)), (ch.climb["line"] as LadderLine).rungs.size() if ch.climb.get("line") != null else 0]


func start_watch() -> void:
	_note = {}
	_hand = 0.0
	_foot = 0.0
	_n = 0
	_back = 0
	_moved = {}
	_last = Vector3.INF
	_jump = 0.0


func judge(tag: String) -> void:
	ok(_n > 20 and _hand < 0.06 and _foot < 0.06, tag + "_bam_bac", "tay lệch %.3f m, chân %.3f m, %d khung" % [_hand, _foot, _n])
	ok(_moved.size() == 4 and _back == 0, tag + "_doi_tay_chan", "%d chi, quay lưng %d" % [_moved.size(), _back])
	ok(_jump < 0.35, tag + "_khong_nhay_coc", "%.2f m / khung" % _jump)
	if _hand >= 0.06 or _foot >= 0.06 or _jump >= 0.35:
		print("AQ3   ", tag, " tệ nhất lúc: ", str(_note).left(700))  # no-tr

func p_cot() -> void:
	w._test_ship()
	await wait(0.6)
	var s: Ship = w.player_ship
	s.global_position = Vector3(600, 0, -300)
	s.anchored = true
	var m: Dictionary = s.mast_list[0]
	var path := ShipLayout.shroud_path(s.prof, m, 1.0)
	shoot_from(SIDE)
	w._enter_deck(ShipLayout.shroud_foot(s.prof, m, 1.0) - Vector3(0.25, 0, 0), 0.0)
	await wait(0.6)
	ch.start_climb(path[0], path[1], "mast", false, m)
	start_watch()
	press("move_fwd")
	await film("cot_len", 3.4)
	judge("cot_len")
	ch.climb["u"] = 0.93
	await film("cot_toi", 2.2)
	press("move_fwd", false)
	ok(ch.level == "top", "cot_len_toi_choi", ch.level)
	ch.start_climb(path[0], path[1], "mast", true, m)
	start_watch()
	press("move_back")
	await film("cot_xuong", 3.4)
	judge("cot_xuong")
	ch.climb["u"] = 0.12
	await film("cot_xuong_toi", 2.2)
	press("move_back", false)
	ok(ch.level == "deck", "cot_xuong_toi_boong", ch.level)


func p_man() -> void:
	w._test_ship()
	await wait(0.6)
	var s: Ship = w.player_ship
	s.global_position = Vector3(600, 0, -300)
	s.anchored = true
	shoot_from(SIDE)
	var lz := ShipLayout.z_of(s.prof, float(ShipLayout.ladders(s.prof)[0]))
	var p := s.visual.to_global(Vector3(s.half_beam + 1.4, 0, lz))
	ch.set_active(true)
	w.mode = 1
	ch.enter_water(Vector3(p.x, Waves.height(p.x, p.z) - 1.0, p.z), 0.0)
	var to_ship := -(s.right() * 1.0)
	ch.cam_yaw = atan2(-to_ship.x, -to_ship.z)
	start_watch()
	press("move_fwd")
	await until(func() -> bool: return ch.level == "hull", 8.0)
	ok(ch.level == "hull", "man_bam_duoc", ch.level)
	await film("man_len", 3.4)
	await until(func() -> bool: return ch.level == "deck", 5.0)
	press("move_fwd", false)
	judge("man")
	ok(ch.level == "deck", "man_len_toi_boong", ch.level)


func p_thap() -> void:
	var isl: Island = null
	for i_v: Island in w.islands:
		if not w.island_list(i_v, "towers").is_empty():
			isl = i_v
			break
	w._do_land({"type": "port", "island": isl})
	await wait(0.5)
	var tw: Dictionary = w.island_list(isl, "towers")[0]
	await _tower(tw, "thap")


func p_den() -> void:
	if w.mode != w.Mode.FOOT:         # chạy riêng phần này thì phải lên bờ trước
		for i_v: Island in w.islands:
			if not w.island_list(i_v, "towers").is_empty():
				w._do_land({"type": "port", "island": i_v})
				break
		await wait(0.5)
	var r: Dictionary = {}
	for id: String in w.lighthouses.records:
		r = w.lighthouses.records[id]
		if str(r.isl) != "" and r.has("a"):
			break
	var tw := {"base": r.base, "top": r.top, "a": r.a, "b": r.b, "face": r.face, "lighthouse": r.id,
		"exit_top": r.top, "exit_base": r.base}
	await _tower(tw, "den")


func _tower(tw: Dictionary, tag: String) -> void:
	ch.place((tw["base"] as Vector3) + Vector3(0, 0.3, 0), 0.0)
	await wait(1.0)
	shoot_from(SIDE)
	ch.start_climb(tw.get("a", tw["base"]), tw.get("b", tw["top"]), "tower", false, tw)
	start_watch()
	press("move_fwd")
	await film(tag + "_len", 2.4)
	judge(tag + "_len")
	ch.climb["u"] = 0.86
	await film(tag + "_toi", 2.2)
	await until(func() -> bool: return ch.level != "climb", 6.0)
	press("move_fwd", false)
	ok(ch.level == "land", tag + "_len_toi_noi", ch.level)
	await wait(0.4)
	ch.start_climb(tw.get("a", tw["base"]), tw.get("b", tw["top"]), "tower", true, tw)
	start_watch()
	press("move_back")
	await film(tag + "_xuong", 3.0)
	judge(tag + "_xuong")
	if ch.level == "climb":
		ch.climb["u"] = 0.14
	await film(tag + "_xuong_toi", 2.2)
	await until(func() -> bool: return ch.level != "climb", 6.0)
	press("move_back", false)
	ok(ch.level == "land", tag + "_xuong_toi_dat", ch.level)


func p_nha() -> void:
	var isl: Island = w.islands[0]
	w._do_land({"type": "port", "island": isl})
	await wait(0.8)
	# Thử vài thang nhà gần trung tâm nhất (có cái bị thùng, hàng rào chắn lối).
	var list: Array = isl.holds.filter(func(h: Array) -> bool: return bool(h[3]) and h.size() > 4)
	var c := isl.surface_point(isl.town_center.x, isl.town_center.y)
	list.sort_custom(func(x: Array, y: Array) -> bool: return c.distance_to(x[0]) < c.distance_to(y[0]))
	ok(not list.is_empty(), "nha_co_thang", "%d thang" % list.size())
	shoot_from(SIDE)
	var got := false
	w.mode = 1
	ch.set_active(true)
	for h: Array in list.slice(0, 8):
		var o: Vector3 = (h[4]["out"] as Vector3).normalized()
		ch.place((h[0] as Vector3) + o * 1.1 + Vector3(0, 0.3, 0), atan2(-o.x, -o.z))
		await wait(1.2)
		ch.cam_yaw = atan2(o.x, o.z)
		print("AQ3   nha thang ", h[0], " đứng ", ch.global_position, " trước mặt ", ch.call("_ray", ch.global_position + Vector3(0, 1, 0), ch.global_position + Vector3(0, 1, 0) - o * 1.6).get("position"), " bám được ", ch.wall_ahead())  # no-tr
		press("move_fwd")
		press("sprint")             # giữ chạy mà lao vào thang thì bám
		await until(func() -> bool: return ch.level == "wall", 1.5)
		press("sprint", false)
		got = ch.level == "wall"
		if got:
			break
		press("move_fwd", false)
		await wait(0.2)
	ok(got, "nha_bam_thang", ch.level)
	start_watch()
	await film("nha_len", 2.2)
	judge("nha")
	press("move_fwd", false)


func p_cau() -> void:
	w._test_ship()
	await wait(0.6)
	w._do_land({"type": "port", "island": w.islands[0]})
	await wait(1.0)
	ok(not w._gangway.is_empty(), "cau_co_thang")
	if w._gangway.is_empty():
		return
	shoot_from(SIDE)
	ch.start_climb(w._gangway.foot, w._gangway.top, "gangway", true)
	press("move_back")
	await film("cau_xuong", 2.2)
	await until(func() -> bool: return ch.level != "climb", 8.0)
	press("move_back", false)
	ok(ch.level == "land", "cau_xuong_toi_ben", ch.level)
	await wait(0.5)
	ch.call("_attach_ship", w.player_ship, w._gangway.foot, "climb")
	ch.start_climb(w._gangway.foot, w._gangway.top, "gangway")
	press("move_fwd")
	await film("cau_len", 2.2)
	await until(func() -> bool: return ch.level != "climb", 8.0)
	press("move_fwd", false)
	ok(ch.level == "deck", "cau_len_toi_boong", ch.level)


## Đi bộ lên xuống cầu thang trên tàu: lúc chân trụ đứng yên thì đế giày phải nằm trên mặt nấc.
func p_bac() -> void:
	w._test_ship()
	await wait(0.6)
	var s: Ship = w.player_ship
	s.global_position = Vector3(600, 0, -300)
	s.anchored = true
	var p: Dictionary = s.prof
	shoot_from([[90.0, 0.9, 4.4, 30.0], [150.0, 1.3, 4.4, 30.0]])
	for up: bool in [true, false]:
		var tag := "bac_len" if up else "bac_xuong"
		var t: float = float(p.qs) + (-ShipLayout.stair_len(p) / float(p.L) - 0.02 if up else 0.02)
		var z := ShipLayout.z_of(p, t)
		var x := (ShipLayout.stair_inner(p, t) + ShipLayout.deck_half_width(p, z)) * 0.5
		w._enter_deck(Vector3(x, ShipLayout.floor_y(p, x, z), z), 0.0)
		await wait(0.5)
		var ang := PI if up else 0.0        # trên tàu hướng máy quay tính theo tàu
		ch.cam_yaw = ang
		var m := {"gap": 0.0, "n": 0, "sum": 0.0, "all": []}
		tick = func(_t: float) -> void:
			ch.cam_yaw = ang
			var sf: StepFeet = ch.human.step_feet() if ch.human.has_method("step_feet") else null
			if sf == null or sf.weight < 0.99 or sf.solved_feet.size() < 2:
				return
			if is_nan(sf.solved_feet[0]) and is_nan(sf.solved_feet[1]):
				return
			var g := minf(absf(sf.solved_feet[0]) if not is_nan(sf.solved_feet[0]) else 9.0, absf(sf.solved_feet[1]) if not is_nan(sf.solved_feet[1]) else 9.0)
			m.n += 1
			m.sum += g
			m.all.append(g)
			m.gap = maxf(m.gap, g)
		press("move_fwd")
		await film(tag, 2.4)
		press("move_fwd", false)
		tick = Callable()
		print("AQ3   ", tag, " từ z=%.2f tới %s, tầng %s, nấc %s, thang z %.2f..%.2f" % [z, ch.local, ch.level, ShipLayout.step_y(p, ch.local), ShipLayout.z_of(p, float(p.qs)) - ShipLayout.stair_len(p), ShipLayout.z_of(p, float(p.qs))])  # no-tr
		m.all.sort()
		m.gap = m.all[int(m.all.size() * 0.9)] if not m.all.is_empty() else 9.0       # bỏ vài khung chân đang chạm xuống
		ok(m.n > 20 and m.sum / maxf(m.n, 1) < 0.05 and m.gap < 0.10, tag + "_chan_dung_nac", "chân trụ cách mặt nấc trung bình %.3f m, chín phần mười số khung dưới %.3f m, %d khung" % [m.sum / maxf(m.n, 1), m.gap, m.n])
		await wait(0.4)


func p_linh() -> void:
	w._test_ship()
	await wait(0.6)
	var s: Ship = w.player_ship
	s.global_position = Vector3(600, 0, -300)
	s.anchored = true
	var f := Fighter.spawn(w, s.visual, Vector3.ZERO, "enemy", "pirate")
	var lz := ShipLayout.z_of(s.prof, float(ShipLayout.ladders(s.prof)[0]))
	f.global_position = s.visual.to_global(Vector3(s.half_beam + 2.5, 1.2, lz))
	on = f
	shoot_from(SIDE)
	start_watch()
	var gone := {"n": 0, "why": ""}
	tick = func(_t: float) -> void:
		if not is_instance_valid(f) or f.trav.is_empty():
			return
		var sk: Skeleton3D = f.human.skeleton
		var bone := sk.get_bone_global_pose(sk.find_bone("DEF-hand.R"))
		if not f.is_visible_in_tree() or not bone.is_finite() or not f.global_transform.is_finite():
			gone.n += 1
			gone.why = "cách tiêu điểm %.0f m, xương %s" % [f.global_position.distance_to(w.focus_position()), bone.origin]
	f.hop_to(s, Vector3(s.half_beam - 1.5, ShipLayout.floor_y(s.prof, s.half_beam - 1.5, lz), lz))
	await film("linh_len", 4.5)
	judge("linh")
	await until(func() -> bool: return f.trav.is_empty(), 6.0)
	tick = Callable()
	ok(gone.n == 0, "linh_khong_bien_mat", "%d khung %s" % [gone.n, gone.why])
	ok(f.trav.is_empty() and f.alive, "linh_toi_boong")
	on = ch
	f.queue_free()


# ---------- Khom ----------

const GAN := [[90.0, 0.8, 4.2, 30.0], [35.0, 0.8, 4.2, 30.0], [180.0, 0.9, 4.2, 30.0]]


## Số đo cầm súng lúc này: [mắt cao, nòng cao, góc nòng lệch hướng nhìn (độ), tay phải cách chỗ nắm, đuôi báng cao].
func _gun_now() -> Dictionary:
	var h := ch.human
	var g: Node3D = h.arms().gun
	var y := ch.global_position.y
	var look := -ch.camera.global_basis.z
	var head := _bone("DEF-head")
	return {"mat": head.origin.y + 0.10 - y, "nong": h.muzzle_position().y - y, "lech": rad_to_deg(g.global_basis.z.angle_to(look)),
		"tay": _bone("DEF-hand.R").origin.distance_to(g.global_position), "tay_trai": _bone("DEF-hand.L").origin.distance_to(g.global_position),
		"bang": (g.global_transform * (Weapons.GUN_POINTS[h.gun_id].butt as Vector3)).y - y}


var _att := {}


func _bone(n: String) -> Transform3D:
	if not _att.has(n):
		var a := BoneAttachment3D.new()
		a.bone_name = n
		ch.human.skeleton.add_child(a)
		_att[n] = a
	return (_att[n] as Node3D).global_transform


func p_khom() -> void:
	await ashore()
	for n: String in ["DEF-head", "DEF-hand.R", "DEF-hand.L"]:
		_bone(n)
	Game.arms_owned = Weapons.MELEE_ORDER + Weapons.GUN_ORDER
	shoot_from(GAN)
	for id: String in ["sung_ngan", "sung_truong"]:
		w.equip_weapon(id)
		ch.reload_t = 0.0
		ch.armed = false
		ch.crouching = false
		await wait(0.8)
		press("aim")
		await wait(1.0)
		var up := _gun_now()
		ch.crouching = true
		await film("khom_%s_ngam" % id, 1.1)
		var lo := _gun_now()
		ok(lo.nong < up.nong - 0.3, id + "_nong_ha_theo_than", "đứng %.2f m, khom %.2f m" % [up.nong, lo.nong])
		ok(absf((lo.mat - lo.nong) - (up.mat - up.nong)) < 0.08, id + "_nong_ngang_mat_nhu_dung", "mắt trên nòng: đứng %.2f, khom %.2f" % [up.mat - up.nong, lo.mat - lo.nong])
		ok(absf(lo.lech - up.lech) < 4.0, id + "_nong_dung_huong", "lệch hướng nhìn: đứng %.1f độ, khom %.1f độ" % [up.lech, lo.lech])
		ok(absf(lo.tay - up.tay) < 0.03 and absf(lo.tay_trai - up.tay_trai) < 0.05, id + "_tay_dung_sung", "phải %.3f/%.3f trái %.3f/%.3f" % [up.tay, lo.tay, up.tay_trai, lo.tay_trai])
		ch.trigger()
		await film("khom_%s_ban" % id, 0.5, Callable(), 0.05)
		press("aim", false)
		var low := [9.0, 0.0]
		await film("khom_%s_nap" % id, ch.reload_t + 0.6, func(_t: float) -> void:
			if ch.loading:
				var q := _gun_now()
				low[0] = minf(low[0], q.bang)
				low[1] = maxf(low[1], q.mat), 0.25)
		ok(low[0] > 0.02 and low[1] < 1.45 and low[1] > 0.5, id + "_nap_thap_khong_cham_dat", "báng thấp nhất %.2f m, mắt cao nhất %.2f m" % low)
		ok(ch.reload_t <= 0.0, id + "_nap_xong", "%.1f" % ch.reload_t)
		press("aim")
		await wait(0.6)
		ch.trigger()
		await wait(0.4)
		press("aim", false)
		press("move_fwd")
		await film("khom_%s_nap_di" % id, minf(ch.reload_t + 0.4, 4.0), Callable(), 0.2)
		press("move_fwd", false)
		_calm()
		await wait(1.0)
	ch.crouching = false


# ---------- Cá ----------

func p_ca() -> void:
	var sc := load("res://tools/sanca_test.gd") as Script
	var kinds := OS.get_environment("GM_KIND")
	for kind: String in (kinds if kinds != "" else "white,ray,humpback").split(","):
		var f: BigFish = await sc.call("_begin", w, kind, 16.0)
		await wait(0.6)
		cell = Vector2i(420, 260)
		shoot_from([[0.0, 0.0, 0.0, 36.0], [0.0, 0.0, 0.0, 36.0]])
		var at := f.global_position
		eye = func(i: int, cam: Camera3D) -> void:
			if is_instance_valid(f):
				at = f.global_position
			var r := f.length * 1.25 if is_instance_valid(f) else 8.0
			cam.global_position = Vector3(at.x, 0, at.z) + (Vector3(r, r * 0.32, 0) if i == 0 else Vector3(r * 0.3, r * 0.75, r * 0.8))
			cam.look_at(Vector3(at.x, 0, at.z))
			cam.current = true
		# Theo từng khung: quay nhanh nhất (rad/giây), nhấc nhanh nhất (m/giây), biên độ quẫy từng giây.
		var st := {"q": f.global_basis.orthonormalized().get_rotation_quaternion(), "p": f.global_position, "turn": 0.0, "move": 0.0, "amp": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]}
		f.hurt(1e6)
		tick = func(t: float) -> void:
			if not is_instance_valid(f):
				return
			var q := f.global_basis.orthonormalized().get_rotation_quaternion()
			var dt := maxf(get_process_delta_time(), 0.004)
			st.turn = maxf(st.turn, q.angle_to(st.q) / dt)
			st.move = maxf(st.move, f.global_position.distance_to(st.p) / dt)
			st.q = q
			st.p = f.global_position
			st.amp[mini(int(t), 5)] = maxf(st.amp[mini(int(t), 5)], f._amp)
		tick_t = 0.0
		await film("ca_%s" % kind, 4.8, Callable(), 0.4)
		tick = Callable()
		var lift := f.global_position.y - Waves.height(f.global_position.x, f.global_position.z)
		var tail := (f.global_transform * (f.deform(Vector3(0, 0, -0.42)) * f.length)).y - (f.global_transform * (Vector3(0, 0, -0.42) * f.length)).y
		ok(st.turn < 3.5 and st.move < 9.0, "ca_%s_khong_khung" % kind, "quay nhanh nhất %.1f rad/giây, dời %.1f m/giây" % [st.turn, st.move])
		ok(st.amp[1] > st.amp[3] and st.amp[4] < 0.012, "ca_%s_giay_yeu_dan" % kind, "biên độ từng giây %s" % [st.amp.map(func(x: float) -> float: return snappedf(x, 0.001))])
		ok(absf(absf(f._roll) - float(f.death().roll)) < 0.35 and lift > -f.length * 0.1, "ca_%s_noi_dung_the" % kind, "lật %.2f rad, tâm thân so mặt nước %.2f m" % [f._roll, lift])
		ok(tail < -0.02 * f.length * float(f.death().sag), "ca_%s_duoi_ru" % kind, "đuôi thấp hơn thân thẳng %.2f m" % -tail)
		eye = Callable()
		w.hunt.abort()
		await wait(0.6)


## Điểm trên da cá (toàn cục, đã uốn), thưa vừa đủ để đo.
func _skin(f: BigFish) -> PackedVector3Array:
	var out_p := PackedVector3Array()
	var faces := f._mesh.mesh.get_faces()
	for i in range(0, faces.size(), 5):
		out_p.append(f.global_transform * (f.deform(faces[i]) * f.length))
	return out_p


func p_keo() -> void:
	var sc := load("res://tools/sanca_test.gd") as Script
	var kinds := OS.get_environment("GM_KIND")
	for kind: String in (kinds if kinds != "" else "white,ray,humpback").split(","):
		var f: BigFish = await sc.call("_begin", w, kind, 16.0)
		f.hurt(1e6)
		await wait(0.5)
		w.hunt.scenes.start_haul()
		cell = Vector2i(480, 270)
		var hs: Node = w.hunt.scenes
		var bed: Dictionary = hs._haul.bed
		print("AQ3   keo ", kind, " dài ", f.length, " tàu ", w.player_ship.scene_file_path, " chỗ nằm ", bed)  # no-tr
		shoot_from([[0.0, 0.0, 0.0, 40.0], [0.0, 0.0, 0.0, 40.0], [0.0, 0.0, 0.0, 40.0]])
		eye = func(i: int, cam: Camera3D) -> void:
			if hs._haul.is_empty():
				return
			if i == 2:              # đúng máy quay người chơi thấy
				cam.global_transform = w.hunt._cam.global_transform
				cam.fov = w.hunt._cam.fov
				cam.current = true
				return
			var s: Ship = hs._haul.ship
			var sd: float = hs._haul.side
			var c := s.visual.to_global(Vector3(float(hs._haul.x), float(hs._haul.rail) * 0.7, float(hs._haul.z)))
			var r := s.visual.global_basis.x * sd
			var l := maxf(f.length if is_instance_valid(f) else 6.0, 6.0)
			if bed.has("y"):
				c = s.visual.to_global((bed.at as Vector3) + Vector3(0, 0.6, 0))
				cam.global_position = c + (r * l * 0.95 + Vector3.UP * 1.6 if i == 0 else -s.visual.global_basis.z * l * 0.95 + r * 1.2 + Vector3.UP * 1.6)
			else:
				cam.global_position = c + (r * l * 1.5 + Vector3.UP * 1.2 if i == 0 else -r * 3.0 + s.visual.global_basis.z * l * 1.2 + Vector3.UP * 3.0)
			cam.look_at(c)
			cam.current = true
		var m := {"drop": 0.0, "hull": 9.0, "turn": 0.0, "q": Quaternion.IDENTITY, "n": 0, "under": 9.0, "touch": 0.0}
		tick = func(_t: float) -> void:
			if not is_instance_valid(f) or hs._haul.is_empty():
				return
			var q := f.global_basis.orthonormalized().get_rotation_quaternion()
			var dt := maxf(get_process_delta_time(), 0.004)
			if m.n > 3 and not (bed.has("y") and not m.has("cut")):
				m.turn = maxf(m.turn, q.angle_to(m.q) / dt)
			if bed.has("y"):
				m["cut"] = true
			m.q = q
			m.n += 1
			if m.n % 12 != 0:
				return
			var s: Ship = hs._haul.ship
			var xf := s.visual.global_transform.affine_inverse()
			if bed.has("y"):
				var lo := 9.0
				for v: Vector3 in _skin(f):
					var lv := xf * v
					lo = minf(lo, lv.y - ShipLayout.floor_y(s.prof, lv.x, lv.z))
				m.under = minf(m.under, lo)
				m.touch = lo
				_people(s, hs._haul.bed, f, m)
			else:
				var e := -0.42 if f.kind != "ray" else 0.0
				var tip := Vector3(0, 0, e) if f.kind != "ray" else Vector3(0.58, 0, -0.05)
				m.drop = maxf(m.drop, (f.global_transform * (tip * f.length)).y - (f.global_transform * (f.deform(tip) * f.length)).y)
				for v2: Vector3 in _skin(f):
					var lv2 := xf * v2
					var tt := ShipLayout.t_of(s.prof, lv2.z)
					if tt > 0.02 and tt < 0.98 and lv2.y < float(hs._haul.rail):
						m.hull = minf(m.hull, absf(lv2.x) - ShipBuilder.half_breadth(s.prof, tt, lv2.y))
		await film("keo_%s" % kind, 10.5, Callable(), 0.5)
		tick = Callable()
		ok(m.drop > 0.05 * f.length * float(hs.SAG[f.kind]) if is_instance_valid(f) else false, "keo_%s_ru_theo_trong_luong" % kind, "chót đuôi / chót cánh võng %.2f m" % m.drop)
		ok(m.hull > 0.0, "keo_%s_khong_xuyen_man" % kind, "cách mạn ít nhất %.2f m" % m.hull)
		ok(m.turn < 3.0, "keo_%s_khong_giat" % kind, "quay nhanh nhất %.1f rad/giây" % m.turn)
		if not bed.is_empty():
			ok(m.get("near", 9.0) > 0.40 and int(m.get("in", 0)) == 0, "keo_%s_nguoi_khong_chong_nhau" % kind, "hai người gần nhất %.2f m, đứng trong cá %d khung %s" % [m.get("near", 9.0), m.get("in", 0), m.get("who", "")])
			ok(m.under > -0.04 and m.touch < 0.05, "keo_%s_nam_bep_tren_boong" % kind, "thấp nhất %.3f m, lúc nằm %.3f m so với ván" % [m.under, m.touch])
		ok(w.hunt.state == "choice", "keo_%s_mo_bang" % kind, w.hunt.state)
		eye = Callable()
		w.hunt.abort()
		await wait(0.6)


## Người trên boong quanh con cá: gần nhau nhất bao nhiêu, có ai đứng trong khoảng cá nằm.
func _people(s: Ship, bed: Dictionary, f: BigFish, m: Dictionary) -> void:
	var men: Array = []
	for h: Node in s.visual.find_children("*", "Human", true, false):
		var p := s.visual.to_local((h as Node3D).global_position)
		if (h as Node3D).is_visible_in_tree() and absf(p.y - float(bed.at.y)) < 1.0 and Vector2(p.x - bed.at.x, p.z - bed.at.z).length() < f.length:
			men.append(p)
	for i in men.size():
		var q: Vector3 = men[i]
		if absf(q.x - bed.at.x) < float(bed.wide) * 0.6 and absf(q.z - bed.at.z) < f.length * 0.40:
			m["in"] = int(m.get("in", 0)) + 1
			m["who"] = str(q)
		for j in i:
			m["near"] = minf(m.get("near", 9.0), Vector2(q.x - men[j].x, q.z - men[j].z).length())
