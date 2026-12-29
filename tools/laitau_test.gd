extends RefCounted
## AR4: đếm chỗ lái phi logic của tàu máy trên nhiều vùng biển, quy ra mỗi 10 phút một con tàu.
## Chạy: GM_NOSAVE=1 GM_SCENE=laitau tools/run.sh 1200 <log> --headless --fixed-fps 20 --path .
## GM_KHU="0,3" chỉ đo vùng đó (danh sách AREAS); GM_PHUT số phút trong game mỗi vùng (6); GM_SEED;
## GM_KIEU=yen (người chơi đậu im, các phe tự đi lại, đánh nhau) | san (đang bị truy nã, tàu mình chạy vòng, bắn trả).

const AREAS := ["tan_man", "dong", "tay", "bac", "nam", "lon", "luc_dia", "khoi"]   # no-tr
const DUMP := 1.0


## Tám vùng: bốn đảo cảng xa nhau, nhà, đảo lớn, sát lục địa, giữa khơi. Lấy từ hải đồ nên thêm đảo thì vẫn đúng.
static func _area(w: Node, k: int) -> Vector3:
	var isl: Array = w.get("islands")
	var ports: Array = isl.filter(func(i: Island) -> bool: return i.has_port)
	var near := Vector3.ZERO
	var r := 0.0
	match k:
		0: near = (isl[0] as Island).position; r = (isl[0] as Island).bound
		1, 2, 3, 4:
			var dir: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK][k - 1]
			var top := -1e9
			for i: Island in ports:
				if not i is BigIsle and i.position.dot(dir) > top:
					top = i.position.dot(dir)
					near = i.position
					r = i.bound
		5:
			for i: Island in isl:
				if i is BigIsle and i.bound > r:
					near = i.position
					r = i.bound
		6:
			for gz in range(-20, 21):
				for gx in range(-40, 41):
					var p := Game.WORLD_CENTER + Vector3(gx * 450.0, 0, gz * 550.0)
					var sd: float = w.get("mainland").sdist(p.x, p.z)
					if sd < -350.0 and sd > -800.0 and Game.edge_dist(p) < Game.WORLD_RADIUS - 2500.0 and bool(w.call("is_open_sea", p, 250.0)):
						return p
		7:
			return (load("res://tools/duel_test.gd") as Script).call("arena", w)
	for m: float in [320.0, 200.0, 120.0]:
		for i2 in 48:
			var a := i2 * 2.399
			var q := near + Vector3(cos(a), 0, sin(a)) * (r + m + 60.0 + i2 * 4.0)
			q.y = 0.0
			if bool(w.call("is_open_sea", q, m)) and Game.edge_dist(q) < Game.WORLD_RADIUS - 800.0:
				return q
	return near + Vector3(r + 400.0, 0, 0)


static func run(w: Node) -> void:
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(v, 1e9)
	(w.get("weather") as Node).call("set_state", "clear", true)
	w.get("convoy").set("wait", 1e9)
	var pick: Array = Array(OS.get_environment("GM_KHU").split(",", false)).map(func(s: String) -> int: return int(s))
	if pick.is_empty():
		pick = range(AREAS.size())
	var mins := float(OS.get_environment("GM_PHUT")) if OS.get_environment("GM_PHUT") != "" else 6.0
	var kinds: Array = [OS.get_environment("GM_KIEU")] if OS.get_environment("GM_KIEU") != "" else ["yen", "san"]
	var all := {}
	for k: int in pick:
		for kind: String in kinds:
			seed(hash("%d %s %s" % [k, kind, OS.get_environment("GM_SEED")]))
			var r: Dictionary = await _one(w, _area(w, k), kind, mins * 60.0)
			_say(AREAS[k] + " " + kind, r)
			for key: String in r:
				all[kind + key] = float(all.get(kind + key, 0.0)) + float(r[key])
				all[key] = float(all.get(key, 0.0)) + float(r[key])
	_say("TONG", all)   # no-tr
	w.get_tree().quit()


## Số liệu thô giữ ở cuối dòng (THO) để cộng nhiều lượt chạy lại.
static func _say(name: String, r: Dictionary) -> void:
	var per := maxf(float(r["giay"]), 1.0) / 600.0
	print("LAITAU %-14s tau-phut=%d | moi 10 phut: cham_dat=%.2f (%.0f s) dam_nhau=%.2f dung_im=%.0f s vong_tron=%.2f duoi_suong=%.0f s | loat=%.1f trung=%.1f lac_dong_minh=%.2f chim=%.2f vo_co_chim=%.2f vat_ly=%.2f ms" % [name, int(float(r["giay"]) / 60.0),   # no-tr
		r["dat"] / per, r["dat_s"] / per, r["dam"] / per, r["im"] / per, r["vong"] / per, r["duoi"] / per, r["loat"] / per, r["trung"] / per, r["lac"] / per, r["chim"] / per, r["tuchim"] / per, r["ms"] / maxf(1.0, r["khung"])])
	print("THO ", name, " ", JSON.stringify(r))   # no-tr


static func _one(w: Node, at: Vector3, kind: String, sec: float) -> Dictionary:
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	(w.get("bosses") as Dictionary).clear()
	Game.legends = Legends.LIST.keys()
	Game.current = "hai_yen"
	Game.hp_frac = 1.0
	w.call("_spawn_player_ship", Transform3D(Basis.IDENTITY, at))
	w.call("_enter_sail")
	var me: Ship = w.get("player_ship")
	me.max_hp = 1e7
	me.hp = me.max_hp
	me.ammo_limited = false
	me.anchored = kind == "yen"
	Game.crew = []
	Crew.hire(999, me.crew_max)
	w.call("on_crew_hired")
	Game.notoriety = 0.0 if kind == "yen" else 3.0
	var r := {"giay": 0.0, "dat": 0, "dat_s": 0.0, "dam": 0, "im": 0.0, "vong": 0, "duoi": 0.0, "loat": 0, "trung": 0, "lac": 0, "chim": 0, "tuchim": 0, "ms": 0.0, "khung": 0}
	var st := {}
	var trace := OS.get_environment("GM_TRACE") != ""
	var t := 0.0
	var add := 0.0
	var way := at
	var pilot := {}
	while t < sec:
		await w.get_tree().process_frame
		if not is_instance_valid(me) or me != w.get("player_ship"):
			break
		var dt: float = w.get_process_delta_time()
		t += dt
		r["ms"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0      # để biết lái có tốn máy hơn không
		r["khung"] += 1
		me.hp = me.max_hp
		for h: Dictionary in me.hazards.duplicate():
			me._remove_hazard(h)
		Game.notoriety = 0.0 if kind == "yen" else 3.0
		add -= dt
		if add <= 0.0:
			add = 2.0
			# Giữ chừng tám tàu quanh vùng này, cỡ và phe theo vùng biển như trong game.
			if (w.get("enemies") as Array).size() < 8:
				var e: Ship = w.call("_spawn_enemy", true)
				if e != null:
					_watch(w, e, st, r)
		for e_v2: Variant in (w.get("enemies") as Array):
			if is_instance_valid(e_v2):
				if not st.has(e_v2):
					_watch(w, e_v2, st, r)      # tàu hộ tống sinh kèm
				_look(e_v2, st[e_v2], dt, r, t, trace)
		if kind == "san":
			_sail(w, me, at, pilot, dt)
	Input.action_release("move_left")
	Input.action_release("move_right")
	return r


## Tàu mình chạy vòng quanh vùng, gặp tàu nào ngang mạn trong tầm thì nã (đạn không đủ chìm vì máu địch được bù).
static func _sail(w: Node, me: Ship, at: Vector3, p: Dictionary, dt: float) -> void:
	me.sail_target = 2 if int(Time.get_ticks_msec()) >= 0 else 1
	p["t"] = float(p.get("t", 0.0)) - dt
	if float(p["t"]) <= 0.0:
		p["t"] = 0.5
		p["a"] = float(p.get("a", 0.0)) + 0.5 * 12.0 / 420.0
		var want: Vector3 = at + Vector3(cos(p["a"]), 0, sin(p["a"])) * 420.0 - me.global_position
		want.y = 0.0
		var best := -9.0
		var dir := want.normalized()
		for i in 17:
			var c := me.forward().rotated(Vector3.UP, (i - 8) * 0.25)
			c.y = 0.0
			c = c.normalized()
			var s := c.dot(dir)
			for d: float in [40.0, 90.0, 150.0, 220.0]:
				var q := me.global_position + c * d
				if float(w.call("land_height", q)) > -7.5:
					s -= 3.0 if d < 100.0 else 1.5
			if s > best:
				best = s
				p["d"] = c
	var r := me.helm_for(me.forward().signed_angle_to(p.get("d", me.forward()), Vector3.UP))
	Input.action_release("move_left")
	Input.action_release("move_right")
	if absf(r) > 0.05:
		Input.action_press("move_right" if r > 0.0 else "move_left", absf(r))
	for e_v: Variant in w.get("enemies"):
		if not is_instance_valid(e_v) or (e_v as Ship).sinking:
			continue
		var e: Ship = e_v
		var to := e.global_position - me.global_position
		to.y = 0.0
		if to.length() < 230.0 and absf(to.normalized().dot(me.right())) > 0.92:
			var side := 1 if to.dot(me.right()) > 0.0 else 0
			if me.guns_ready(side).x >= 3 and me.can_fire(side):
				me.fire(side, e.global_position + e.velocity * (to.length() / Game.BALL_SPEED), 1.0)


static func _watch(w: Node, e: Ship, st: Dictionary, r: Dictionary) -> void:
	st[e] = {"dat": 9.0, "dam": 9.0, "im": 0.0, "yaw": e.rotation.y, "spin": 0.0, "mark": e.global_position, "win": 0.0, "duoi": 0.0, "pend": 0, "last": e.global_position}
	e.damaged.connect(func(s: Ship, _a: float) -> void:
		var by: Variant = s.last_attacker
		if not is_instance_valid(by) or not by is Ship or by == w.get("player_ship") or by == s:
			return
		if s._ram_cd > 1.5:
			return
		r["trung"] += 1
		var b: Ship = by
		var ai: Node = b.get_meta("ai", null)
		if ai != null and ai.get("target") != s and not Nations.hostile(b, s) and not Nations.hostile(s, b) and ai.get("grudge") != s:
			r["lac"] += 1)
	e.sunk.connect(func(s: Ship, by: Variant) -> void:
		r["chim"] += 1
		if by == null or not is_instance_valid(by):
			r["tuchim"] += 1)


static func _look(e: Ship, s: Dictionary, dt: float, r: Dictionary, t: float, trace: bool) -> void:
	if e.sinking or e.boarded or e.anchored or e.has_meta("doomed"):
		return
	r["giay"] += dt
	s["dat"] += dt
	s["dam"] += dt
	var land := false
	for i in e.get_slide_collision_count():
		var o := e.get_slide_collision(i).get_collider()
		if o is Ship:
			if s["dam"] > 5.0:
				r["dam"] += 1
				if trace:
					print("  dam t=", int(t), " ", e.display_name, " vao ", (o as Ship).display_name, " v=", snappedf(e.speed, 0.1), " tai ", Vector2i(int(e.global_position.x), int(e.global_position.z)))   # no-tr
			s["dam"] = 0.0
		elif o != null:
			land = true
	if land:
		r["dat_s"] += dt
		if s["dat"] > 5.0:
			r["dat"] += 1
			if trace:
				var ai0: Node = e.get_meta("ai", null)
				print("  can t=", int(t), " ", e.display_name, " v=", snappedf(e.speed, 0.1), " tai ", Vector2i(int(e.global_position.x), int(e.global_position.z)), " dich=", ai0.get("target") != null if ai0 != null else "?", " wp=", ai0.get("waypoint") if ai0 != null else "?")   # no-tr
		s["dat"] = 0.0
	# Đứng im: tốc độ thật (theo chỗ đứng) dưới 0,7 m/s quá 5 giây.
	var step := Vector2(e.global_position.x - (s["last"] as Vector3).x, e.global_position.z - (s["last"] as Vector3).z).length()
	s["last"] = e.global_position
	s["im"] = s["im"] + dt if step < 0.7 * dt else 0.0
	if s["im"] > 5.0:
		r["im"] += dt
	# Vòng tròn: trong 60 giây quay quá một vòng rưỡi cùng một chiều mà không đi đâu.
	s["spin"] += wrapf(e.rotation.y - float(s["yaw"]), -PI, PI)
	s["yaw"] = e.rotation.y
	s["win"] += dt
	if s["win"] >= 60.0:
		if absf(s["spin"]) > TAU * 1.5 and e.global_position.distance_to(s["mark"]) < 220.0:
			r["vong"] += 1
			if trace:
				print("  vong t=", int(t), " ", e.display_name, " quay ", snappedf(float(s["spin"]) / TAU, 0.1))   # no-tr
		s["win"] = 0.0
		s["spin"] = 0.0
		s["mark"] = e.global_position
	# Bám địch mà mãi không bắn được loạt nào.
	var n := e._pending.size()
	var ai: Node = e.get_meta("ai", null)
	var foe: Variant = ai.get("target") if ai != null else null
	if n > int(s["pend"]):
		r["loat"] += 1
		s["duoi"] = 0.0
	s["pend"] = n
	if foe != null and is_instance_valid(foe) and not (foe as Ship).sinking and e.faction != "merchant" and e.global_position.distance_to((foe as Ship).global_position) < 430.0 and e.hp > e.max_hp * 0.25:
		s["duoi"] += dt
		if s["duoi"] > 45.0:
			r["duoi"] += dt
	else:
		s["duoi"] = 0.0
