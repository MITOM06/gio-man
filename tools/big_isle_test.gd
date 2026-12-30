extends RefCounted
## GM_SCENE=daolon (AF5, scripts/big_isle.gd): bốn đảo lớn phía đông, hai đảo lớn phía tây bắc và bắc (AS1).
## GM_PART = plan | chu_sa | dai_ngan | hac_thach | vanh_ngoc | vach_gio | vuon_nho | map (bỏ trống = plan + map). Mỗi phần 1–2 phút.
##   duong:<id> đi bộ bằng phím dọc MỌI lối mòn từ cảng tới mọi nơi (thêm --fixed-fps 60 cho nhanh), tàu rời cảng ra khơi được
##   roi:<id>   riêng phần tàu rời cảng ra khơi; ket:<id> + GM_KET="x,z;x,z" vật nào chắn ở mấy điểm (tools/ket_test.gd)
##   dem        đếm tam giác, lượt vẽ khi nhìn vào từng đảo cảng lớn (cần -w)
##   plan       lúc vào game các đảo lớn chỉ mới lập kế hoạch; không đè đảo khác / lục địa / mép hải đồ; các nơi nằm trên đất
##   <id đảo>   đưa tàu tới gần (nhà cửa dựng dần), cập bến / thả neo, đi bộ bằng phím tới từng nơi, người / rương / trại
##              không ai dưới nước, cảng có đám đông + pháo + hải đăng
##   map        hải đồ có đủ bốn đảo và tên
##   save       save cũ nạp được, cảng cuối vẫn đúng đảo
## GM_SHOT=<png> (chạy -w): chụp từng đảo nhìn từ trên, vài nơi nhìn gần, và hải đồ.

const FIRST := 44                    # chỉ số của chu_sa trong world.islands
const ORDER := ["chu_sa", "dai_ngan", "hac_thach", "vanh_ngoc", "vach_gio", "vuon_nho"]

static var w: Node
static var ch: PlayerCharacter
static var hud: Node
static var bad := 0
static var tag := "DAOLON"


static func run(world: Node) -> void:
	w = world
	ch = w.get("character")
	hud = w.get("hud")
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	(w.get("daynight") as Node).call("set_hour", 10.5)
	(w.get("weather") as Node).call("set_state", "clear", true)
	bad = 0
	# Dòng báo trên màn hình in ra log: biết ngay vì sao người chơi bị đưa về tàu (gục ngã, tàu chìm...).
	Game.toast.connect(func(t: String) -> void: print("DAOLON báo: ", t))   # no-tr
	var part := OS.get_environment("GM_PART")
	await _wait(1.0)
	if part == "" or part == "plan":
		_t_plan()
	for b: BigIsle in _isles():
		if str(b.def["id"]) in part.split(","):
			await _t_isle(b)
		if "duong:" + str(b.def["id"]) in part.split(","):
			await _t_trails(b)
	for b3: BigIsle in _isles():
		if "roi:" + str(b3.def["id"]) in part.split(","):
			(w.get("player_ship") as Ship).global_position = b3.mooring.origin
			b3.ensure_built()
			w.call("_do_land", {"type": "port", "island": b3})
			await _wait(0.6)
			await _leave(b3)
	for b2: BigIsle in _isles():
		if "ket:" + str(b2.def["id"]) in part.split(","):
			await (load("res://tools/ket_test.gd") as Script).call("run", b2)
	if "save" in part.split(","):
		_t_save()
	if "dem" in part.split(","):
		await _t_count()
	if "anh" in part.split(","):
		await (load("res://tools/north_view.gd") as Script).call("run", w)
	if part == "" or "map" in part.split(","):
		await _t_map()
	if "boi_canh" in part.split(","):
		await (load("res://tools/setting_view.gd") as Script).call("run", w)
	print(tag, " OK" if bad == 0 else " FAIL bad=%d" % bad)  # no-tr
	w.get_tree().quit()


static func _isles() -> Array:
	var out: Array = []
	for i: Island in w.get("islands"):
		if i is BigIsle:
			out.append(i)
	return out


static func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print(tag, " SAI: ", what)  # no-tr


static func _wait(s: float) -> void:
	await w.get_tree().create_timer(s).timeout


static func _th(p: Vector3) -> float:
	return float(w.call("terrain_height", p))


# ---------- Kế hoạch ----------

static func _t_plan() -> void:
	var isles := _isles()
	_check(isles.size() == BigIsle.DEFS.size(), "đủ đảo lớn")   # no-tr
	var all: Array = w.get("islands")
	var ml: Mainland = w.get("mainland")
	print(tag, " nodes=", w.get_tree().get_node_count(), " islands=", all.size())
	for b: BigIsle in isles:
		var id := str(b.def["id"])
		# Chỉ số trong world.islands là số ghi trong save: đảo lớn cũ giữ nguyên chỗ, đảo mới chỉ nối thêm phía sau.
		_check(all.find(b) == FIRST + ORDER.find(id) and ORDER.has(id), "%s đổi chỉ số đảo (%d)" % [id, all.find(b)])   # no-tr
		_grades(b)
		_check(b.deferred, id + " lúc vào game chưa dựng nhà cửa")   # no-tr
		_check(b.get_child_count() < 4, id + " chưa có nút con (%d)" % b.get_child_count())   # no-tr
		# Kích thước đất thật theo đường bờ.
		var lo := Vector2(1e9, 1e9)
		var hi := Vector2(-1e9, -1e9)
		var out_max := -1e9
		for q: Vector2 in b.outline:
			var l := q - Vector2(b.position.x, b.position.z)
			lo = lo.min(l)
			hi = hi.max(l)
			out_max = maxf(out_max, l.length() - b.extent(l.normalized()))
			if ml.sdist(q.x, q.y) > -200.0:
				_check(false, id + " chạm lục địa")   # no-tr
				break
		_check(out_max < 0.0, id + " bờ lấn ra ngoài extent %.0f m" % out_max)   # no-tr
		_check(Game.edge_dist(b.position) + b.bound <= Game.WORLD_RADIUS - 300.0, id + " ra mép hải đồ")   # no-tr
		for o: Island in all:
			if o == b:
				continue
			for q3: Vector2 in b.outline:
				if o.near(Vector3(q3.x, 0, q3.y), 300.0):
					_check(false, id + " đè " + str(o.def["id"]))   # no-tr
					break
		if b.has_port:
			_check(_th(b.mooring.origin) < -5.0, id + " chỗ neo cạn %.1f" % _th(b.mooring.origin))   # no-tr
			_check(b.th(b.town_center.x, b.town_center.y) > 2.0, id + " thị trấn cảng trên đất")   # no-tr
		var names: Array = []
		for p: Dictionary in b.pois:
			var c: Vector2 = p["pos"]
			var h := b.th(c.x, c.y)
			names.append("%s(%s) h=%.1f" % [p["id"], p["kind"], h])
			if not str(p["kind"]) in ["jetty", "wreck"]:
				_check(h > 1.2, "%s/%s dưới nước (%.1f)" % [id, p["id"], h])   # no-tr
			# Các nơi không chồng lên nhau.
			for p2: Dictionary in b.pois:
				if p2 == p or str(p["kind"]) == "crater" or str(p2["kind"]) == "crater":
					continue
				var need := float(p["r"]) + float(p2["r"])
				if str(p["kind"]) == "jetty" or str(p2["kind"]) == "jetty":
					continue
				_check(c.distance_to(p2["pos"]) > need * 0.8, "%s: %s chồng %s (%.0f m)" % [id, p["id"], p2["id"], c.distance_to(p2["pos"])])   # no-tr
		print(tag, " ", id, " kế hoạch ", b.plan_ms, " ms; đất ", int(hi.x - lo.x), " x ", int(hi.y - lo.y), " m; bound=", int(b.bound), "; khối đất=", b.terrain._supers.size(), "; lối mòn=", b.trails.size(), " đoạn")  # no-tr
		print(tag, "   ", ", ".join(names))
	# Lãnh hải: đảo thường giữ nguyên bán kính.
	for o2: Island in all:
		if not o2 is BigIsle and Nations.PORT_NATION.has(str(o2.def["id"])):
			_check(is_equal_approx(Nations.zone_r(o2), Nations.ZONE_R), str(o2.def["id"]) + " lãnh hải đổi %.0f" % Nations.zone_r(o2))   # no-tr
	# Save cũ: cảng cũ vẫn đúng chỉ số.
	_check(str((all[0] as Island).def["id"]) == "binh_minh", "đảo 0 vẫn là Bình Minh")   # no-tr


## Độ dốc dọc lối mòn (mỗi 4 m) và lối mòn không cắt ngang nơi nào ngoài hai đầu của nó.
static func _grades(b: BigIsle) -> void:
	var id := str(b.def["id"])
	var worst := 0.0
	var at := Vector2.ZERO
	for sg: Array in b.trails:
		var a: Vector2 = sg[0]
		var e: Vector2 = sg[1]
		var n := maxi(1, int(a.distance_to(e) / 4.0))
		for i in n:
			var p := a.lerp(e, float(i) / n)
			var q := a.lerp(e, float(i + 1) / n)
			var g := absf(b.th(q.x, q.y) - b.th(p.x, p.y)) / maxf(p.distance_to(q), 0.1)
			if g > worst:
				worst = g
				at = q
			_check(b.th(q.x, q.y) > 0.5, "%s lối mòn dưới nước ở %s (cao %.2f)" % [id, str(q.round()), b.th(q.x, q.y)])   # no-tr
	print(tag, "   ", id, " lối mòn dốc nhất ", snappedf(worst, 0.01), " ở ", at.round())  # no-tr
	if id in ["vach_gio", "vuon_nho"]:
		_check(worst < 0.75, "%s lối mòn quá dốc %.2f" % [id, worst])   # no-tr


## Đi bộ bằng phím dọc mọi lối mòn, bắt đầu từ cảng. Lối nối vào một nơi đã tới được thì đi tiếp từ đó; đoạn nào không đi hết thì sai.
static func _t_trails(b: BigIsle) -> void:
	var id := str(b.def["id"])
	(w.get("player_ship") as Ship).global_position = b.mooring.origin
	b.ensure_built()
	w.call("_do_land", {"type": "port", "island": b})
	await _wait(0.6)
	# Trại hải tặc: dời lính đi chỗ khác, kịch bản này chỉ đo đường.
	for f: Variant in (w.get("_island_fighters") as Array).duplicate():
		if is_instance_valid(f):
			(f as Node).queue_free()
	(w.get("_island_fighters") as Array).clear()
	var start := b.pier_end - Vector3(b.port_dir.x, 0, b.port_dir.y) * 6.0
	ch.place(start + Vector3(0, 0.4, 0), 0.0)
	await _wait(0.6)
	var head := b._cp(52.0, 0.0)
	var left := await _walk_path([b._cp(-20.0, 0.0), b._cp(8.0, 9.0), b._cp(30.0, 9.0), head], b)
	_check(left < 4.0, "%s từ cầu tàu ra đầu lối mòn, còn %.0f m ở %s" % [id, left, str(ch.global_position.round())])   # no-tr
	var seen: Array = [head]            # đầu mút đã tới
	var done := {}
	var reached := {}
	var total := 0.0
	var more := true
	while more:
		more = false
		for i in b.trails.size():
			if done.has(i):
				continue
			var a: Vector2 = b.trails[i][0]
			var e: Vector2 = b.trails[i][1]
			if _near(seen, e):
				var t := a
				a = e
				e = t
			elif not _near(seen, a):
				continue
			done[i] = true
			more = true
			total += a.distance_to(e)
			if Vector2(ch.global_position.x - b.position.x, ch.global_position.z - b.position.z).distance_to(a) > 5.0:
				b.terrain.prepare(a)
				ch.place(_g(b, a, 0.5), 0.0)
				await _wait(0.4)
			ch.hp = 100.0
			var lf := await _walk_path([e], b)
			_check(lf < 4.0, "%s kẹt giữa lối mòn %s -> %s, còn %.0f m, đang ở %s" % [id, str(a.round()), str(e.round()), lf, str((ch.global_position - b.position).round())])   # no-tr
			seen.append(e)
			for p: Dictionary in b.pois:
				if not reached.has(p["id"]) and e.distance_to(p["pos"]) < float(p["r"]) + (24.0 if p["kind"] == "camp" else 9.0):
					# Tới nơi rồi thì mọi lối khác nối vào đó cũng đi tiếp được.
					reached[p["id"]] = true
					for sg: Array in b.trails:
						for q: Vector2 in [sg[0], sg[1]]:
							if q.distance_to(p["pos"]) < float(p["r"]) + (24.0 if p["kind"] == "camp" else 9.0):
								seen.append(q)
	for p: Dictionary in b.pois:
		_check(reached.has(p["id"]), "%s không có lối mòn đi bộ tới %s" % [id, p["id"]])   # no-tr
	_check(done.size() == b.trails.size(), "%s còn %d đoạn lối mòn rời" % [id, b.trails.size() - done.size()])   # no-tr
	print(tag, " ", id, " đi bộ hết ", done.size(), " đoạn lối mòn, ", int(total), " m, tới ", reached.size(), "/", b.pois.size(), " nơi")  # no-tr
	await _leave(b)


static func _near(list: Array, p: Vector2) -> bool:
	return list.any(func(q: Vector2) -> bool: return q.distance_to(p) < 3.0)


static func _walk_path(pts: Array, b: BigIsle) -> float:
	var left := 0.0
	for p: Vector2 in pts:
		b.terrain.prepare(p)
		var g := _g(b, p)
		left = await _walk_to(g, Vector2(ch.global_position.x - g.x, ch.global_position.z - g.z).length() / 3.0 + 8.0, 2.0)
		if left > 4.0:
			return left
	return left


## Lên tàu ở bến rồi chạy máy ra khơi 300 m: tàu không mắc cạn, không kẹt cầu tàu.
static func _leave(b: BigIsle) -> void:
	var id := str(b.def["id"])
	var ship: Ship = w.get("player_ship")
	_check(ship.global_position.distance_to(b.mooring.origin) < 12.0, "%s tàu đậu ở bến (%.0f m)" % [id, ship.global_position.distance_to(b.mooring.origin)])   # no-tr
	w.call("_enter_sail")
	await _wait(0.5)
	ship.anchored = false
	var p0 := ship.global_position
	w.call("_sail_step", 1)      # bấm phím giữa hai khung thì _process không thấy: gọi thẳng lệnh kéo buồm
	w.call("_sail_step", 1)
	var t := 0.0
	while t < 200.0 and b.sea_dist(ship.global_position.x, ship.global_position.z) < 300.0:
		# Lái ra khơi theo hướng cảng.
		var fwd := -ship.global_basis.z
		var turn := Vector2(fwd.x, fwd.z).angle_to(b.port_dir)
		for k: Array in [["move_right", turn > 0.12], ["move_left", turn < -0.12]]:
			if k[1]:
				Input.action_press(k[0])
			else:
				Input.action_release(k[0])
		await w.get_tree().physics_frame
		t += 1.0 / 60.0
		if OS.get_environment("GM_PART").begins_with("roi") and fmod(t, 10.0) < 1.0 / 60.0:
			print(tag, "   t=", int(t), " at=", ship.global_position.snapped(Vector3.ONE), " v=", ship.velocity.length() if "velocity" in ship else ship.get("speed"), " buom=", ship.sail_target, " neo=", ship.anchored, " lech=", snappedf(turn, 0.01), " mode=", w.get("mode"), " ui=", w.call("ui_blocked"))  # no-tr
	for k2: String in ["move_right", "move_left"]:
		Input.action_release(k2)
	var d := b.sea_dist(ship.global_position.x, ship.global_position.z)
	_check(d >= 300.0, "%s tàu rời cảng ra khơi: mới cách bờ %.0f m sau %.0f s, đi được %.0f m" % [id, d, t, ship.global_position.distance_to(p0)])   # no-tr
	print(tag, " ", id, " tàu rời bến, cách bờ ", int(d), " m sau ", int(t), " s")  # no-tr


## Save cũ (chép vào HOME tạm trước khi chạy): cảng cuối, vị trí đọc ra đúng.
static func _t_save() -> void:
	var all: Array = w.get("islands")
	var lp := Game.last_port
	_check(lp >= 0 and lp < all.size(), "last_port %d hợp lệ" % lp)   # no-tr
	print(tag, " save: last_port=", lp, " (", str((all[lp] as Island).def["id"]) if lp >= 0 and lp < all.size() else "?", ") vàng=", Game.gold, " đã ghi hải đồ ", Game.discovered.size(), " đảo")  # no-tr


## Tam giác, lượt vẽ khi nhìn từ biển vào và từ đầu phố vào trong, từng đảo cảng lớn.
static func _t_count() -> void:
	for b: BigIsle in _isles():
		if not b.has_port:
			continue
		var d3 := Vector3(b.port_dir.x, 0, b.port_dir.y)
		(w.get("player_ship") as Ship).global_position = b.mooring.origin
		b.ensure_built()
		w.call("_do_land", {"type": "port", "island": b})
		await _wait(1.0)
		var cam := Camera3D.new()
		cam.far = 9000.0
		cam.fov = 70.0
		w.add_child(cam)
		var tc := _g(b, b.town_center)
		for v: Array in [["bien", b.mooring.origin + d3 * 260.0 + Vector3(0, 9, 0), tc + Vector3(0, 12, 0)], ["pho", _g(b, b._cp(-24.0, 0.0), 2.2), _g(b, b._cp(120.0, 0.0), 4.0)],
				["cao", b.position + d3 * 1150.0 + Vector3(0, 420, 0), b.position]]:
			cam.global_position = v[1]
			cam.look_at(v[2])
			cam.current = true
			b.terrain.prepare(Vector2(cam.global_position.x - b.position.x, cam.global_position.z - b.position.z))
			await _wait(3.0)
			print(tag, " đếm ", b.def["id"], " ", v[0], ": ", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0), " nghìn tam giác, ",  # no-tr
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " lượt vẽ")  # no-tr
		cam.queue_free()
		await _wait(0.3)


# ---------- Một đảo ----------

## Hướng tàu tới: đảo cảng thì từ phía cảng, đảo hoang thì phía bãi neo (nơi đầu tiên trong danh sách).
static func _approach(b: BigIsle) -> Vector2:
	if b.has_port:
		return b.port_dir
	return (_landing(b)["pos"] as Vector2).normalized()


## Nơi đổ bộ của đảo hoang: cầu gỗ hoặc bãi tàu đắm (không phải pháo đài).
static func _landing(b: BigIsle) -> Dictionary:
	for p: Dictionary in b.pois:
		if str(p["kind"]) in ["jetty", "wreck"]:
			return p
	return b.pois[0]


static func _g(b: BigIsle, l: Vector2, dy := 0.0) -> Vector3:
	return Vector3(b.position.x + l.x, b.th(l.x, l.y) + dy, b.position.z + l.y)


static func _t_isle(b: BigIsle) -> void:
	var id := str(b.def["id"])
	var ship: Ship = w.get("player_ship")
	var dir := _approach(b)
	var d3 := Vector3(dir.x, 0, dir.y)
	_check(b.deferred, id + " chưa dựng trước khi tới")   # no-tr
	# 1. Tàu tới cách mép đảo ~1,8 km: nhà cửa dựng dần, mỗi bước một khung hình.
	ship.global_position = b.position + d3 * (b.bound + 1800.0)
	ship.anchored = true
	w.call("_enter_sail")
	var t := 0.0
	var worst := 0.0
	var last := Time.get_ticks_usec()
	while b.deferred and t < 40.0:
		await w.get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		t += ms / 1000.0
		if t > 0.5:
			worst = maxf(worst, ms)
	_check(not b.deferred, id + " dựng dần xong trong 40 s")   # no-tr
	print(tag, " ", id, " từng bước (ms): ", b.step_log)  # no-tr
	print(tag, " ", id, " dựng dần: ", snappedf(t, 0.1), " s, tổng ", b.built_ms, " ms, khung hình lâu nhất ", snappedf(worst, 1.0), " ms; nút con=", b.get_child_count(), " nhà=", b.houses_built,  # no-tr
		" trại=", b.camps.size(), " rương=", b.chests.size(), " người=", b.npcs.size(), " chướng ngại=", b.obstacles.size())  # no-tr
	# 2. Cập bến / thả neo.
	var start: Vector3
	if b.has_port:
		w.call("_do_land", {"type": "port", "island": b})
		await _wait(0.5)
		start = b.pier_end + Vector3(0, 0.4, 0) - d3 * 6.0
		_check(Game.last_port == (w.get("islands") as Array).find(b), id + " ghi cảng vừa cập")   # no-tr
		_check(Game.discovered.has(id), id + " ghi hải đồ")   # no-tr
	else:
		var jl: Vector2 = _landing(b)["pos"]
		var sea := b.position + d3 * (b.coast_r(dir) + 150.0)
		_check(_th(sea) < -5.0, id + " chỗ thả neo đủ sâu (%.1f)" % _th(sea))   # no-tr
		ship.global_position = Vector3(sea.x, 0, sea.z)
		w.call("_do_land", {"type": "beach", "island": b, "point": _g(b, jl)})
		await _wait(0.5)
		var inl := jl - dir * 14.0
		start = _g(b, inl, 0.5)
	b.terrain.prepare(Vector2(start.x - b.position.x, start.z - b.position.z))
	ch.place(start, atan2(dir.x, dir.y))
	await _wait(1.5)
	_check(ch.level != "swim" and ch.global_position.y > 0.5, id + " lên bờ đứng được (level=%s y=%.1f)" % [ch.level, ch.global_position.y])   # no-tr
	await _shot_here(id + "_len_bo")
	# Đi bộ thật từ bến vào trong ~60 m.
	var inland := start - d3 * 60.0
	var left := await _walk_to(inland, 30.0)
	_check(left < 12.0, id + " đi từ bến vào trong, còn %.0f m, đang ở %s" % [left, str(ch.global_position.snapped(Vector3.ONE * 0.1))])   # no-tr
	await _wait(0.5)
	_check(w.get("_here_island") == b, id + " ghi nhận đang ở đảo")   # no-tr
	# 3. Tới từng nơi: đứng được, đi quanh được.
	for p: Dictionary in b.pois:
		await _visit(b, p)
	# Thú hoang không sinh ra / đi vào chợ, xóm, làng; ngoài rừng thì vẫn có chỗ.
	var wl: Wildlife = w.get("wildlife")
	if Wildlife.eligible(b):
		var wild_ok := 0
		for p3: Dictionary in b.pois:
			if str(p3["kind"]) in ["market", "hamlet", "stilt"]:
				_check(not wl.ground_ok(b, _g(b, p3["pos"]), "lon"), "%s/%s không có thú hoang trong chỗ người ở" % [id, p3["id"]])   # no-tr
		if b.has_port:
			var sd := Vector2(-b.port_dir.y, b.port_dir.x)
			for sg: float in [-1.0, 1.0]:
				_check(not wl.ground_ok(b, _g(b, b.town_center - b.port_dir * 6.0 + sd * (b.quay_half * sg)), "lon"), id + " không có thú hoang ở cuối dãy phố")   # no-tr
		for k in 240:
			var q := Vector2.from_angle(k * 2.4) * (b.radius * (0.15 + 0.85 * fmod(k * 0.618, 1.0)))
			if wl.ground_ok(b, _g(b, q), "lon"):
				wild_ok += 1
		_check(wild_ok >= 8, "%s vẫn còn chỗ cho thú hoang (%d/240 điểm)" % [id, wild_ok])   # no-tr
		print(tag, " ", id, " thú hoang: ", wild_ok, "/240 điểm mẫu đứng được, chỗ người ở thì không")  # no-tr
	# 4. Người, rương, trại.
	for n: Node3D in b.npcs:
		var g := n.global_position
		var h := _th(g)
		var on_pier := absf(g.y - Island.PIER_Y) < 0.4
		_check(h > 0.6 or on_pier, "%s người %s dưới nước (%.1f)" % [id, n.get("display_name"), h])   # no-tr
		_check(on_pier or g.y > h - 0.5, "%s người %s chìm dưới đất (y=%.1f đất=%.1f)" % [id, n.get("display_name"), g.y, h])   # no-tr
	var want := int(b.def.get("chests", 0))
	_check(b.chests.size() >= want, "%s thiếu rương %d/%d" % [id, b.chests.size(), want])   # no-tr
	for c: Dictionary in b.chests:
		var cn: Node3D = c["node"]
		_check(_th(cn.global_position) > 0.6, "%s rương %s dưới nước" % [id, c.get("id", "?")])   # no-tr
	var camp_n := 0
	for p2: Dictionary in b.pois:
		if p2["kind"] == "camp":
			camp_n += 1
	_check(b.camps.size() == camp_n, "%s số trại %d/%d" % [id, b.camps.size(), camp_n])   # no-tr
	for cp: Dictionary in b.camps:
		for gp: Vector3 in cp["guards"]:
			_check(_th(gp) > 0.6, id + " lính trại dưới nước")   # no-tr
	if camp_n > 0:
		_check((w.get("_island_fighters") as Array).size() >= camp_n * 2, "%s có lính gác trại (%d)" % [id, (w.get("_island_fighters") as Array).size()])   # no-tr
	if b.has_port:
		var has_crowd := false
		for cr: Node in w.get("crowds"):
			if cr.name == "Crowd_" + id:
				has_crowd = true
		_check(has_crowd, id + " có đám đông ở cảng")   # no-tr
		var has_bat := false
		for bt: Variant in w.get("batteries"):
			if bt != null and (bt as Object).get("isl") == b:
				has_bat = true
		_check(has_bat, id + " có pháo cảng")   # no-tr
		_check(Lighthouses.records.has("hd_" + id), id + " có hải đăng")   # no-tr
		_check((w.get("lighthouses") as Lighthouses)._live.has("hd_" + id), id + " hải đăng có đèn quay")   # no-tr
		_check(Nations.zone(b.mooring.origin, w.get("islands")) == str(Nations.PORT_NATION[id]), id + " lãnh hải quanh cảng")   # no-tr
		_check(b.houses_built >= 14, "%s nhà ở cảng %d" % [id, b.houses_built])   # no-tr
	var st: Dictionary = b.terrain.stats
	print(tag, " ", id, " mặt đất: ", st["jobs"], " lượt dựng, lượt lâu nhất ", snappedf(float(st["job_ms_max"]), 1.0), " ms (luồng phụ), đưa vào cảnh lâu nhất ", snappedf(float(st["apply_ms_max"]), 0.1), " ms; ô=", b.terrain._tiles.size(), " nodes=", w.get_tree().get_node_count())  # no-tr
	# 5. Ảnh nhìn từ trên.
	if OS.get_environment("GM_SHOT") != "":
		await _aerial(b, dir, id + "_tren_cao_1", 1250.0, 520.0)
		await _aerial(b, -dir, id + "_tren_cao_2", 1250.0, 520.0)
		await _aerial(b, dir.rotated(1.5), id + "_tren_cao_3", 300.0, 900.0)


## Đặt nhân vật cách nơi đó một quãng (phía lối mòn dẫn tới), chờ đất mịn, rồi đi bộ bằng phím vào.
static func _visit(b: BigIsle, p: Dictionary) -> void:
	var id := "%s/%s" % [b.def["id"], p["id"]]
	var c: Vector2 = p["pos"]
	var kind := str(p["kind"])
	if kind in ["crater", "light"]:
		return
	# Điểm xuất phát: trên lối mòn gần nhất quanh nơi đó; không có thì lùi về phía thấp.
	var from := c + (Vector2.RIGHT if c.length() < 1.0 else -c.normalized()) * (float(p["r"]) + 14.0)
	var best := 1e9
	var need := float(p["r"]) + 10.0
	for sg: Array in b.trails:
		for k in 5:
			var e: Vector2 = (sg[0] as Vector2).lerp(sg[1], k / 4.0)
			var d := absf(e.distance_to(c) - need)
			if d < best and e.distance_to(c) > need * 0.6 and b.th(e.x, e.y) > 1.0:
				best = d
				from = e
	if kind == "camp":
		from = c + Island._camp_gate(c) * (Island.CAMP_R + 16.0)
	if kind == "cave":
		from = c + (p["dir"] as Vector2) * 22.0      # trước cửa hang
	elif kind == "falls":
		from = c + (p["dir"] as Vector2) * 44.0      # dưới hạ lưu, đi ngược lên chân thác
	elif kind == "fort":
		from = c - (p["dir"] as Vector2) * (Island.FORT_R + 8.0)      # cổng ở phía đất liền
	if b.th(from.x, from.y) < 0.8:
		from = c
	b.terrain.prepare(from)
	ch.hp = 100.0          # kịch bản đi bộ, không phải đánh nhau
	ch.place(_g(b, from, 0.6), 0.0)
	await _wait(0.8)
	var y0 := ch.global_position.y
	var gy := b.th(from.x, from.y)
	_check(ch.level != "swim" and absf(y0 - gy) < 1.6, "%s đứng trên đất (level=%s y=%.1f đất=%.1f)" % [id, ch.level, y0, gy])   # no-tr
	_check(b.terrain.fine_at(from.x, from.y), id + " có lưới mịn + va chạm")   # no-tr
	# Đi vào tới sát nơi đó (trại: qua cổng vào sân; nhà / tháp: tới chân công trình).
	var stop := 3.0 if kind in ["camp", "view", "cay"] else minf(float(p["r"]) * 0.5, 14.0)
	var to := c
	if kind == "cave":
		stop = 2.0          # vào hẳn trong hang
	elif kind == "falls":
		to = c + (p["dir"] as Vector2) * 17.0      # tới mép vũng nước dưới chân thác (vách thác thì không leo)
		stop = 9.5
	var goal := _g(b, to)
	var total := from.distance_to(to)
	var left := await _walk_to(goal, total / 3.0 + 10.0, stop)
	var moved := total - left
	_check(moved > (total - stop - 2.0 if kind == "falls" else minf(total - stop - 9.0, 10.0)), "%s đi bộ vào được %.0f / %.0f m, dừng ở %s" % [id, moved, total, str(ch.global_position.snapped(Vector3.ONE * 0.1))])   # no-tr
	_check(ch.level != "swim" and ch.hp > 0.0, "%s không rơi xuống nước (level=%s)" % [id, ch.level])   # no-tr
	_check(ch.active, "%s vẫn đang đi bộ (%s)" % [id, _why()])   # no-tr
	print(tag, " ", id, " (", kind, ") cao ", snappedf(b.th(c.x, c.y), 0.1), " m, đi vào ", snappedf(moved, 0.1), "/", snappedf(total, 0.1), " m")  # no-tr
	if bool(p["map"]) or kind in ["camp", "fort"]:
		await _shot_here(str(b.def["id"]) + "_" + str(p["id"]))


## Vì sao người chơi không còn đi bộ: chế độ, đã gục chưa, máu tàu, tàu lạ gần nhất.
static func _why() -> String:
	var ship: Ship = w.get("player_ship")
	var near := ""
	var bd := 1e9
	for e_v: Variant in w.get("enemies"):
		if is_instance_valid(e_v) and is_instance_valid(ship):
			var d := (e_v as Ship).global_position.distance_to(ship.global_position)
			if d < bd:
				bd = d
				near = "%s cách %d m" % [(e_v as Ship).faction, int(d)]
	return "mode=%s dead=%s/%s alive=%s hp=%d, tàu %d/%d máu, tàu lạ: %d, gần nhất %s" % [str(w.get("mode")), str(w.get("_dead")), str(w.get("_dead_kind")),
		str(ch.alive), int(ch.hp), int(ship.hp) if is_instance_valid(ship) else -1, int(ship.max_hp) if is_instance_valid(ship) else -1, (w.get("enemies") as Array).size(), near]


## Đi bằng phím tới goal (toàn cục, chỉ xét x/z). Trả về quãng còn lại.
static var _lost := false

static func _walk_to(goal: Vector3, limit: float, tol := 1.5) -> float:
	var t := 0.0
	var d := Vector3.ZERO
	var near_d := 1e9
	var still := 0.0
	var dodge := 0.0
	var hand := 1.0
	var dodges := 0
	Input.action_press("move_fwd")
	Input.action_press("sprint")
	while t < limit:
		d = goal - ch.global_position
		d.y = 0.0
		if d.length() < tol:
			break
		# Vướng cột cờ, giếng, người đứng giữa lối: lách sang một bên một giây như người chơi thật, lần sau đổi bên.
		if d.length() < near_d - 0.3:
			near_d = d.length()
			still = 0.0
		still += 1.0 / 60.0
		if still > 0.8:
			dodge = 1.0
			hand = -hand
			still = -1.0
			dodges += 1
		dodge -= 1.0 / 60.0
		ch.cam_yaw = atan2(-d.x, -d.z) + (hand * 1.25 if dodge > 0.0 else 0.0)
		await w.get_tree().physics_frame
		t += 1.0 / 60.0
		if not ch.active and not _lost:
			_lost = true
			print(tag, " thôi đi bộ giữa chừng sau ", snappedf(t, 0.1), " s ở ", ch.global_position.snapped(Vector3.ONE * 0.1), ": ", _why())  # no-tr
	Input.action_release("move_fwd")
	Input.action_release("sprint")
	await _wait(0.2)
	d = goal - ch.global_position
	d.y = 0.0
	if dodges > 2:
		print(tag, "   lách ", dodges, " lần trước ", goal.snapped(Vector3.ONE))  # no-tr
	return d.length()


static func _shot_here(name_: String) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	await _wait(0.6)
	await w.call("_shot", name_)


## Ảnh nhìn chéo từ trên cao: camera ngoài bờ phía dir, cách tâm `back` m, cao `up` m, nhìn về tâm đảo.
static func _aerial(b: BigIsle, dir: Vector2, name_: String, back: float, up: float) -> void:
	var cam := Camera3D.new()
	cam.far = 9000.0
	cam.fov = 60.0
	w.add_child(cam)
	var at := b.position + Vector3(dir.x, 0, dir.y) * back + Vector3(0, up, 0)
	cam.global_position = at
	cam.look_at(b.position + Vector3(0, 20.0, 0))
	var old := w.get_viewport().get_camera_3d()
	cam.current = true
	b.terrain.prepare(Vector2(at.x - b.position.x, at.z - b.position.z))
	await _wait(2.5)
	await w.call("_shot", name_)
	if old != null:
		old.current = true
	cam.queue_free()
	await _wait(0.2)


# ---------- Hải đồ ----------

static func _t_map() -> void:
	for b: BigIsle in _isles():
		if not Game.discovered.has(str(b.def["id"])):
			Game.discovered.append(str(b.def["id"]))
		_check(b.outline.size() >= 100, str(b.def["id"]) + " có đường bờ trên hải đồ")   # no-tr
	hud.call("toggle_map")
	await _wait(0.8)
	if OS.get_environment("GM_SHOT") != "":
		await w.call("_shot", "hai_do")
	hud.call("close_modal")
	await _wait(0.3)
