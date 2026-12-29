extends RefCounted
## AR3 (29/12): dân và lính tuần phản ứng có lý không (scripts/street_life.gd). GM_SCENE=nepsong GM_PART=dem|mua|xac|sung|chao|chu [GM_AT=<đảo>]
##   dem: tối thì phố vãn dần, không ai biến mất / hiện ra trước mắt, sáng thì đông lại, ai về chỗ nấy;  mua: mưa to thì tránh mưa;
##   xac: dân, lính thấy xác thì có phản ứng, xác không mất khi đang nhìn;  sung: lính tới chỗ nổ súng, lùng vài ngả rồi về tuyến;
##   chao: đi ngang thì được chào;  chu: lục nhà vắng thì chủ về, thấy người lạ thì la, không thấy thì lại đi.

static var bad := 0


static func _ok(good: bool, what: String) -> void:
	print("NEPSONG ", "OK   " if good else "FAIL ", what)   # no-tr
	if not good:
		bad += 1


static func run(w: Node) -> void:
	bad = 0
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 11.0)
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(v, 1e9)
	w.player_ship.anchored = true
	Game.notoriety = 0.0
	var id := OS.get_environment("GM_AT")
	var isl: Island = null
	for i: Island in w.islands:
		if str(i.def["id"]) == (id if id != "" else "binh_minh"):
			isl = i
	var tc := isl.position + Vector3(isl.town_center.x, 0, isl.town_center.y)
	tc.y = isl.height_at(tc.x, tc.z) + 0.2
	w._do_land({"type": "beach", "island": isl, "point": tc})
	var ch: PlayerCharacter = w.character
	ch.place(tc, 0.0)
	var cr: Crowd = null
	for t in 60:
		await w._wait(0.25)
		cr = Civilians.crowd_of(w, isl)
		if cr != null:
			break
	await w._wait(1.0)
	var part := OS.get_environment("GM_PART")
	for p: String in (["dem", "mua", "xac", "sung", "chao", "chu"] if part == "" else Array(part.split(","))):
		print("NEPSONG --- ", p, " ", isl.name, " người ", cr.people.size(), " trong nhà ", cr.life.indoors.size())   # no-tr
		Game.notoriety = 0.0
		ch.hp = ch.max_hp
		match p:
			"dem":
				await _night(w, cr, ch)
			"mua":
				await _rain(w, cr)
			"xac":
				await _corpse(w, cr, ch)
			"sung":
				await _shot(w, cr, ch)
			"chao":
				await _hail(w, cr, ch)
			"chu":
				await _owner(w, cr, ch, isl)
	print("NEPSONG ", "OK" if bad == 0 else "FAIL %d" % bad)   # no-tr
	w.get_tree().quit()


## Chạy t giây; ai đang trong khung hình và không bị che mà biến mất / hiện ra / nhảy chỗ thì đếm.
static func _watch(w: Node, cr: Crowd, t: float, stop := Callable()) -> Dictionary:
	var pop := 0
	var jump := 0
	var was := {}
	var worst := ""
	var left := t
	while left > 0.0:
		await w.get_tree().process_frame
		left -= w.get_process_delta_time()
		var now := {}
		for c_v: Variant in cr.people:
			if is_instance_valid(c_v) and (c_v as Node3D).visible:
				now[c_v] = (c_v as Node3D).global_position
		for c: Variant in was:
			if not is_instance_valid(c):
				continue
			if not now.has(c):
				if not cr.life.unseen(was[c]) and cr.guards_fighting.is_empty():
					pop += 1
					worst = "mất %s" % c.kind
			elif (now[c] as Vector3).distance_to(was[c]) > 0.6 and not cr.life.unseen(now[c]) and not cr.life.unseen(was[c]):
				jump += 1
				worst = "nhảy %s %.1f m" % [c.kind, (now[c] as Vector3).distance_to(was[c])]
		for c2: Variant in now:
			if not was.is_empty() and not was.has(c2) and not cr.life.unseen(now[c2]):
				pop += 1
				worst = "hiện %s" % c2.kind
		was = now
		if stop.is_valid() and stop.call():
			break
	return {"pop": pop, "jump": jump, "worst": worst, "left": left}


static func _civ_out(cr: Crowd) -> int:
	return cr.people.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.kind != "guard").size()


static func _night(w: Node, cr: Crowd, ch: PlayerCharacter) -> void:
	w.daynight.call("set_hour", 18.8)
	await w._wait(1.5)
	var day := _civ_out(cr)
	# Kim đồng hồ nhích từng 0,2 giờ: đúng đường chạy bình thường, không phải nhảy giờ.
	var pop := 0
	var jump := 0
	var why := ""
	for h: float in [19.2, 19.6, 20.0, 20.4, 20.8, 21.2, 21.6, 22.0, 22.4, 22.8, 23.2]:
		w.daynight.call("set_hour", h)
		ch.cam_yaw += 0.7
		var r := await _watch(w, cr, 9.0)
		pop += int(r["pop"])
		jump += int(r["jump"])
		if r["worst"] != "":
			why = r["worst"]
	await w._wait(20.0)
	var late := _civ_out(cr)
	_ok(late <= day * 0.45 and late > 0, "khuya phố vãn: %d -> %d người, lính %d" % [day, late, cr.people.size() - late])   # no-tr
	_ok(pop == 0 and jump == 0, "không ai biến mất / hiện ra / nhảy chỗ trước mắt (%d, %d %s)" % [pop, jump, why])   # no-tr
	_ok(not cr.people.any(func(c: Variant) -> bool: return is_instance_valid(c) and c.kind == "kid" and not (c.homing and c.path.is_empty())), "không còn trẻ con chơi ngoài phố (đứng ở cửa đợi người chơi khuất mắt thì được)")   # no-tr
	await w._shot("khuya")
	w.daynight.call("set_hour", 10.0)      # như vừa ngủ dậy
	await _watch(w, cr, 25.0)
	var morn := _civ_out(cr)
	var off := 0
	for c_v: Variant in cr.people:
		var c := c_v as Crowd.Citizen
		if c.kind in ["talker", "buyer", "sitter"] and not c.back and c.global_position.distance_to(c.spot) > 0.3:
			off += 1
	_ok(morn >= day - 2 and off == 0, "sáng ra đông lại: %d, sai chỗ %d" % [morn, off])   # no-tr


static func _rain(w: Node, cr: Crowd) -> void:
	w.daynight.call("set_hour", 11.0)
	w.weather.call("set_state", "clear", true)
	await w._wait(2.0)
	var dry := _civ_out(cr)
	w.weather.call("set_state", "storm", true)
	var r := await _watch(w, cr, 75.0)
	var wet := _civ_out(cr)
	_ok(wet <= dry * 0.55, "mưa to (%.2f): %d -> %d người" % [Waves.rain, dry, wet])   # no-tr
	_ok(int(r["pop"]) + int(r["jump"]) == 0, "tránh mưa mà không biến mất trước mắt (%d, %d %s)" % [r["pop"], r["jump"], r["worst"]])   # no-tr
	w.weather.call("set_state", "clear", true)
	await _watch(w, cr, 70.0)
	_ok(_civ_out(cr) >= dry - 6, "tạnh thì trở ra: %d" % _civ_out(cr))   # no-tr


static func _corpse(w: Node, cr: Crowd, ch: PlayerCharacter) -> void:
	w.daynight.call("set_hour", 11.0)
	var guard: Crowd.Citizen = null
	var dead: Crowd.Citizen = null
	for c_v: Variant in cr.people:
		var c := c_v as Crowd.Citizen
		if c.kind == "guard" and guard == null:
			guard = c
		elif c.kind == "walker" and dead == null:
			dead = c
	# Xác đặt giữa đường lính tuần sắp đi qua.
	var n: int = guard.patrol[guard.patrol_i]
	dead.global_position = cr.nodes[n]
	cr.life.log_.clear()
	cr._kill(dead, dead.global_position + Vector3(1, 0, 0))
	var at := dead.global_position
	ch.place(at + Vector3(4.0, 0.3, 4.0), 0.0)
	ch.cam_yaw = atan2(4.0, 4.0)
	await _watch(w, cr, 50.0, func() -> bool: return cr.life.log_.any(func(e: Array) -> bool: return e[1] == "guard"))
	var civ := cr.life.log_.filter(func(e: Array) -> bool: return e[0] == "xac" and e[1] != "guard").size()
	var gd := cr.life.log_.filter(func(e: Array) -> bool: return e[0] == "xac" and e[1] == "guard").size()
	_ok(civ + gd >= 2 and gd >= 1, "thấy xác: dân %d, lính %d có phản ứng" % [civ, gd])   # no-tr
	await w._shot("xac")
	dead.dead_t = Civilians.BODY_T + 1.0
	ch.cam_yaw = atan2(ch.global_position.x - at.x, ch.global_position.z - at.z)
	await w._wait(2.0)
	_ok(is_instance_valid(dead), "xác không mất lúc đang nhìn")   # no-tr
	ch.place(at + Vector3(9.0, 0.3, 9.0), 0.0)      # máy quay còn sát xác thì chưa dọn: bước ra xa rồi quay lưng
	ch.cam_yaw = atan2(9.0, 9.0) + PI
	await w._wait(1.5)
	_ok(not is_instance_valid(dead), "quay đi thì dọn")   # no-tr


static func _shot(w: Node, cr: Crowd, ch: PlayerCharacter) -> void:
	w.daynight.call("set_hour", 11.0)
	await w._wait(3.0)
	var at := ch.global_position
	cr.panic(at, 45.0, true)
	var run := cr.people.filter(func(c: Variant) -> bool: return c.kind == "guard" and c.alarm_t > 0.0)
	var near := {}
	var looked := {}
	var t := 0.0
	while t < 60.0:
		await w._wait(0.25)
		t += 0.25
		for g: Variant in run:
			if is_instance_valid(g):
				if (g as Node3D).global_position.distance_to(at) < 14.0:
					near[g] = true
				if g.eye_t > 0.0:
					looked[g] = true
	var home := run.filter(func(g: Variant) -> bool: return is_instance_valid(g) and g.alarm_t <= 0.0 and g.search_n <= 0).size()
	_ok(run.size() > 0 and near.size() > 0 and looked.size() > 0 and home == run.size(), "nghe súng: %d lính chạy, %d tới nơi, %d ngó quanh, %d đã về tuyến" % [run.size(), near.size(), looked.size(), home])   # no-tr


static func _hail(w: Node, cr: Crowd, ch: PlayerCharacter) -> void:
	w.daynight.call("set_hour", 11.0)
	await w._wait(12.0)
	cr.life.log_.clear()
	var tried := 0
	for c_v: Variant in cr.people.duplicate():
		var c := c_v as Crowd.Citizen
		if tried >= 5 or not c.kind in ["walker", "guard"]:
			continue
		tried += 1
		var f := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
		var p := c.global_position + f * 2.4
		ch.place(Vector3(p.x, cr.ground_y(p.x, p.z) + 0.1, p.z), c.rotation.y + PI)
		ch.yaw = c.rotation.y + PI
		await w._wait(1.0)
		if not cr.life.log_.is_empty():
			break
	_ok(not cr.life.log_.is_empty(), "được chào %s sau %d người" % [cr.life.log_, tried])   # no-tr
	await w._shot("chao")


static func _owner(w: Node, cr: Crowd, ch: PlayerCharacter, isl: Island) -> void:
	w.daynight.call("set_hour", 11.0)
	var homes: Burglary = w.halls.homes
	for see: bool in [false, true]:      # la làng để sau cùng: cả phố còn hoảng thì chủ căn kế không về
		var L := {}
		var tried := 0
		for h: Dictionary in isl.homes:
			if HouseShell.manor(h) or int(h["floors"]) > 1 or not Burglary.usable(h):
				continue
			tried += 1
			if tried > 14:
				break
			var X := homes.frame_of(isl, h)
			ch.place(X * Vector3(0, 0.4, float(h["D"]) * 0.5 + 3.0), 0.0)
			L = homes.build_now(isl, h)
			await w._wait(0.4)
			if (L["crowds"] as Array).all(func(k: Crowd) -> bool: return k.people.is_empty()):
				# Đứng trong nhà: chỗ thấy cửa trước, hoặc khuất hẳn trên góc.
				var e: Dictionary = homes.entry(L, "truoc")
				var spot: Vector3 = homes._ep(L, e, 0.0, -2.2)
				ch.place(spot + Vector3(0, 0.1, 0), 0.0)
				await w._wait(0.6)
				Game.notoriety = 0.0
				homes.log_.clear()
				if not homes.here.is_empty() and cr.life.bring_owner(L):
					break
			L = {}
		_ok(not L.is_empty(), "có nhà vắng để chủ về (thử %d căn)" % tried)   # no-tr
		if L.is_empty():
			return
		if not see:
			ch.hidden = true
		var seen := false
		var states := {}
		var t := 0.0
		while t < 80.0 and not cr.life.owner.is_empty():
			states[cr.life.owner["st"]] = true
			if not see:
				ch.hidden = true
			await w._wait(0.2)
			t += 0.2
			if homes.log_.any(func(q: Array) -> bool: return q[0] == "thay"):
				seen = true
		ch.hidden = false
		if see:
			_ok(seen and states.has("mo"), "chủ về thấy trộm thì la (%s, %.0f giây)" % [states.keys(), t])   # no-tr
		else:
			_ok(not seen and states.has("ngo") and states.has("ra") and cr.life.owner.is_empty(), "không thấy ai thì ngó rồi lại đi (%s, %.0f giây)" % [states.keys(), t])   # no-tr
		if not cr.life.owner.is_empty():
			cr.life._owner_end()
		await w._wait(1.0)
