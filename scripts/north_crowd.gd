class_name NorthCrowd
extends Crowd
## Người của một trại Sao Bắc (AH16, scripts/north_tribe.gd). Dùng chung luật dân thường của Crowd: hoảng khi có súng,
## trúng đòn thì bị thương / chết và lên truy nã (scripts/civilians.gd), không ai đi xuyên ai (scripts/bodies.gd).
## Mỗi người có vài việc; hết một việc thì đi theo lưới đường né lều và đồ tới chỗ làm việc trống kế tiếp. Đêm về lều nằm.
## Đoàn chèo thuyền ngồi trên scripts/skin_boat.gd, tối thì lên bờ.

const BED_T := 2.4             # giây nằm xuống / ngồi dậy
const RUN := 4.4
const FAR_LIVE := 105.0       # xa hơn thì người trên bờ đứng yên, tắt hoạt cảnh

class Folk extends Crowd.Citizen:
	var title := ""                # tên hiện khi nói chuyện ("" = không nói)
	var job := "work"
	var jobs: Array = []
	var row: Array = []            # dòng trong NorthTribe.FOLK (dựng lại người thay)
	var idx := 0
	var state := "nghi"            # nghi | di | vao | lam | ra | thuyen
	var st := {}                   # chỗ đang tới / đang làm
	var way: Array = []            # [Vector3 toàn cục, true nếu trong lều / sát đồ]
	var k := 0.0
	var a_pos := Vector3.ZERO      # vào / ra khỏi chỗ: vị trí và hướng lúc bắt đầu
	var a_yaw := 0.0
	var stay := 0.0
	var t := 0.0
	var late := 0.0                # đi ngủ muộn hơn chừng này giờ
	var pose: PaddlePose
	var tools := {}
	var boat: SkinBoat
	var seat := -1
	var tucked := false            # vạt áo đang nhét dưới vành xuồng
	var essential := false
	var ko_t := 0.0
	var haul := 0                  # đang mang bấy nhiêu con cá về giàn
	var greet_t := 0.0
	var seen_near := false

	func can_talk() -> bool:
		return not dead and ko_t <= 0.0 and flee_t <= 0.0 and hit_t <= 0.0 and visible and not (state in ["lam", "vao", "ra"] and str(st.get("kind", "")) == "ngu") and state != "thuyen"

	func greet(_who: Variant) -> void:
		greet_t = 5.0


var tribe: NorthTribe
var camp := ""
var xf := Transform3D.IDENTITY
var inv := Transform3D.IDENTITY
var L := {}
var net: AStar2D
var circles: Array = []          # [Vector2 cục bộ, bán kính, số lều hoặc -1]
var _queue: Array = []
var _dark := false
var _was_near := true
var _hour := -1.0
var _balls: Array = []           # nắm tuyết đang bay: [node, từ, tới, t, dài]
var _lost: Array = []            # dòng của người đã chết, chờ người thay
var _look := PhysicsRayQueryParameters3D.new()


func begin(w: Node, t: NorthTribe, island: Island, id: String, root: Transform3D, live: Dictionary, astar: AStar2D) -> void:
	world = w
	tribe = t
	isl = island
	camp = id
	xf = root
	inv = root.affine_inverse()
	L = live
	net = astar
	circles = live["solids"]
	_rng.seed = hash(id + "crowd")  # no-tr
	_tc = Vector2(root.origin.x - island.position.x, root.origin.z - island.position.z)
	_pier_a = 1e9
	_pier_b = -1e9
	_space = get_world_3d().direct_space_state
	_dark = t.night()
	_hour = _now()
	# Bodies / Civilians.lay hỏi "solids" toàn cục: [tâm, bán kính].
	for s: Array in circles:
		var c: Vector2 = s[0]
		solids.append([root * Vector3(c.x, 0, c.y), maxf(0.1, float(s[1]) - 0.15)])
	for i in (NorthTribe.FOLK[id] as Array).size():
		_queue.append([NorthTribe.FOLK[id][i], i, null, -1])


func _now() -> float:
	return float(world.get("daynight").get("hour"))


# ---------- Dựng người (mỗi khung một người) ----------

## Trả true khi đã đủ người.
func spawn_next() -> bool:
	if not _queue.is_empty():
		var q: Array = _queue.pop_front()
		_spawn(q[0], q[1], q[2], q[3])
		return false
	for b: SkinBoat in L["boats"]:
		if not b.has_meta("crewed"):
			b.set_meta("crewed", true)
			for i in b.crew.size():
				_queue.append([["", "crew", 1 if (i + b.get_index()) % 3 == 1 else 0, (i * 5 + 2 + b.get_index()) % 6, [], []], 20 + i + b.get_index() * 7, b, i])
			return false
	# Mọi người vào đúng việc của giờ này ngay, không đứng dồn một chỗ.
	for c_v: Variant in people:
		_snap(c_v)
	return true


func _spawn(row: Array, i: int, b: SkinBoat, seat: int) -> Folk:
	var kid := str(row[1]) == "kid"
	var hood := ""
	if str(row[1]) in ["chief", "trader", "guide"]:
		hood = "xuong"
	elif kid:
		hood = "len"
	var c := Folk.new()
	c.row = row
	c.idx = i
	c.title = str(row[0])
	c.display_name = c.title if c.title != "" else "Người Sao Bắc"
	c.job = str(row[1])
	c.jobs = row[4]
	c.lines = row[5]
	c.kind = "kid" if kid else "walker"
	c.essential = c.job in ["chief", "trader", "guide"]
	c.late = [0.0, 0.6, 1.2, 0.3, 1.8, 0.9][i % 6]
	c.speed = 3.1 if kid else [1.25, 1.35, 1.15, 1.4][i % 4]
	c.human = Human.create(HumanFur.outfit(int(row[3]), int(row[2]), hood), i, int(row[2]))
	c.human.scale = Vector3.ONE * (0.64 if kid else [1.0, 0.98, 1.02, 0.96][i % 4])
	c.add_child(c.human)
	add_child(c)
	var ids := net.get_point_ids()
	c.global_position = _gp(net.get_point_position(ids[_rng.randi() % ids.size()]))
	c.rotation.y = _rng.randf() * TAU
	c.human.play(Human.A_IDLE, 0.0)
	c.look_target = world.get("character")
	c.boat = b
	c.seat = seat
	if not kid:
		c.pose = PaddlePose.new()
		c.pose.weight = 0.0
		c.human.skeleton.add_child(c.pose)
	people.append(c)
	return c


func _gp(p: Vector2) -> Vector3:
	var g := xf * Vector3(p.x, 0, p.y)
	g.y = ground_y(g.x, g.z)
	return g


func _lp(g: Vector3) -> Vector2:
	var l := inv * g
	return Vector2(l.x, l.z)


func ground_y(gx: float, gz: float) -> float:
	return isl.position.y + isl.height_local(gx - isl.position.x, gz - isl.position.z)


# ---------- Đường đi ----------

## Đường từ chỗ đứng tới st: ra khỏi chỗ cũ, theo lưới, rồi vào chỗ mới. Kéo thẳng những đoạn trống.
func _go(c: Folk, st: Dictionary) -> void:
	_release(c)
	c.st = st
	if st.has("user"):
		st["user"] = c
	c.state = "di"
	c.way = _leave_path(c)
	var from := _lp(c.global_position if c.way.is_empty() else (c.way[c.way.size() - 1][0] as Vector3))
	var enter: Array = st["way"]
	var first := Vector2((enter[0] as Vector3).x, (enter[0] as Vector3).z)
	for p: Vector2 in _path(from, first):
		c.way.append([_gp(p), false])
	for i in enter.size():
		c.way.append([_at(enter[i]), i > 0 or st["kind"] != "ngu"])
	c.set_meta("in", str(st["kind"]) == "ngu")


func _at(l: Vector3) -> Vector3:
	var g := xf * l
	g.y = ground_y(g.x, g.z)
	return g


## Đang ở trong lều / sát đồ của chỗ cũ: đi ngược lối vào.
func _leave_path(c: Folk) -> Array:
	var out: Array = []
	var room: Array = c.get_meta("room", [])
	for i in range(room.size() - 1, -1, -1):
		out.append([_at(room[i]), true])      # cả đoạn ra cửa: không để _keep_out đẩy xuyên vách
	c.remove_meta("room")
	return out


func _path(a: Vector2, b: Vector2) -> Array:
	if NorthTribe.clear_seg(circles, a, b, 0.26):
		return [b]
	var ia := _near_id(a)
	var ib := _near_id(b)
	var pts: Array = [a]
	for p: Vector2 in net.get_point_path(ia, ib):
		pts.append(p)
	pts.append(b)
	var out: Array = []
	var i := 0
	while i < pts.size() - 1:
		var j := mini(pts.size() - 1, i + 9)
		while j > i + 1 and not NorthTribe.clear_seg(circles, pts[i], pts[j], 0.26):
			j -= 1
		out.append(pts[j])
		i = j
	return out


func _near_id(p: Vector2) -> int:
	var best := net.get_closest_point(p)
	if NorthTribe.clear_seg(circles, p, net.get_point_position(best), 0.05):
		return best
	var bd := 1e9
	for id: int in net.get_point_ids():
		var q := net.get_point_position(id)
		var d := q.distance_squared_to(p)
		if d < bd and d < 40.0 and NorthTribe.clear_seg(circles, p, q, 0.05):
			bd = d
			best = id
	return best


## Đẩy ra khỏi mọi vòng chắn (người đang đi ngoài trời bị xô lệch, hay đang chạy loạn).
func _keep_out(g: Vector3, delta: float) -> Vector3:
	var p := _lp(g)
	var q := p
	for s: Array in circles:
		var d := q - (s[0] as Vector2)
		var rr := float(s[1]) + 0.20
		if d.length_squared() < rr * rr:
			q = (s[0] as Vector2) + (d.normalized() if d.length() > 0.01 else Vector2.RIGHT) * rr
	if q == p:
		return g
	q = p.move_toward(q, 3.2 * delta + 0.004)      # đẩy dần, không giật
	var o := xf * Vector3(q.x, 0, q.y)
	return Vector3(o.x, g.y, o.z)


func _release(c: Folk) -> void:
	if c.st.has("user") and c.st["user"] == c:
		c.st["user"] = null
	c.st = {}


# ---------- Chọn việc ----------

func _bed_time(c: Folk) -> bool:
	var h := _now()
	if c.kind == "kid":
		return h >= 19.8 or h < 6.2
	return (h >= 20.5 + c.late) or h < 5.3 + c.late * 0.4


func _free_station(kinds: Array, c: Folk) -> Dictionary:
	var list: Array = []
	for st: Dictionary in L["stations"]:
		if st["user"] == null and kinds.has(str(st["kind"])) and st != c.st:
			list.append(st)
	if list.is_empty():
		return {}
	return list[_rng.randi() % list.size()]


func _stroll() -> Dictionary:
	var ids := net.get_point_ids()
	for k in 12:
		var p := net.get_point_position(ids[_rng.randi() % ids.size()])
		if p.length() < float(NorthTribe.CAMPS[camp]["r"]) - 3.0 and p.length() > 4.4:
			return {"kind": "di", "way": [Vector3(p.x, 0, p.y)], "pos": Vector3(p.x, 0, p.y), "yaw": _rng.randf() * TAU, "user": null}
	return {"kind": "di", "way": [Vector3(0, 0, 6.5)], "pos": Vector3(0, 0, 6.5), "yaw": PI, "user": null}


func _boat_station(c: Folk) -> Dictionary:
	var g := c.boat.global_transform * c.boat.board_pt(c.seat)
	var l := inv * g
	return {"kind": "len", "way": [Vector3(l.x, 0, l.z)], "pos": Vector3(l.x, 0, l.z), "yaw": 0.0, "user": null}


func _rack_station() -> Dictionary:
	var st := {}
	for s: Dictionary in L["stations"]:
		if str(s["kind"]) == "phoi" and s["user"] == null:
			return s
		if str(s["kind"]) == "phoi" and st.is_empty():
			st = s
	return {"kind": "phoi", "way": [st["way"][0]], "pos": st["way"][0], "yaw": st["yaw"], "user": null}


func _choose(c: Folk) -> Dictionary:
	if _bed_time(c):
		var b := _free_station(["ngu"], c)
		if b.is_empty():
			b = _free_station(["lua"], c)
		return b if not b.is_empty() else _stroll()
	if c.haul > 0:
		return _rack_station()
	if c.boat != null and is_instance_valid(c.boat) and not _dark and c.boat.hurry <= 0.0 and c.boat.state == "bai" and c.boat.crew[c.seat] == null:
		return _boat_station(c)
	if c.kind == "kid":
		return _stroll()
	var want: Array = c.jobs if not c.jobs.is_empty() else ["lua", "di"]
	if _dark:
		want = ["lua"]
	for k in 3:
		var kind := str(want[_rng.randi() % want.size()])
		if kind == "di":
			return _stroll()
		var st := _free_station([kind], c)
		if not st.is_empty():
			return st
	return _stroll()


## Vào ngay chỗ đúng giờ, không đi bộ tới (lúc mới dựng, lúc giờ nhảy vì ngủ).
func _snap(c: Folk) -> void:
	if c.dead or c.ko_t > 0.0 or c.flee_t > 0.0:
		return
	if c.boat != null and is_instance_valid(c.boat) and (c.boat.state != "bai" or not _bed_time(c)):
		c.haul = 0
		_board(c)
		return
	if c.state == "thuyen" and c.boat != null:
		c.boat.crew[c.seat] = null
	c.haul = 0
	_release(c)
	_hide_tools(c)
	c.set_meta("room", [])
	var st := _choose(c)
	c.st = st
	if st.has("user"):
		st["user"] = c
	c.way = []
	c.state = "lam"
	c.global_position = _seat_pos(c)
	c.rotation.y = _yaw(st)
	c.ground_off = _off(c)
	_room(c)
	_start(c, true)


func _yaw(st: Dictionary) -> float:
	return xf.basis.get_euler().y + float(st["yaw"])


## Gốc người so với mặt đất ở chỗ này: ngồi ghế 0,44 m (hoạt cảnh ngồi có mặt ghế 0,47 m, trẻ con thấp hơn), nằm nệm 0,11 m.
func _off(c: Folk) -> float:
	match str(c.st["kind"]):
		"lua", "deo", "cau":
			return 0.44 - 0.47 * c.human.scale.y
		"ngu":
			return 0.11
	return 0.0


func _seat_pos(c: Folk) -> Vector3:
	var l: Vector3 = c.st["pos"]
	var g := xf * l
	return Vector3(g.x, ground_y(g.x, g.z) + _off(c), g.z)


## Nhớ lối vào để lúc rời chỗ đi ngược ra.
func _room(c: Folk) -> void:
	c.set_meta("room", (c.st["way"] as Array).duplicate() if str(c.st["kind"]) not in ["di"] else [])


func _board(c: Folk) -> void:
	_release(c)
	_hide_tools(c)
	c.remove_meta("room")
	c.state = "thuyen"
	c.kind = "sitter"
	c.way = []
	c.ground_off = 0.0
	c.boat.crew[c.seat] = c
	c.human.play(Human.A_IDLE if c.boat.kind == "thuyen" and c.seat == 5 else Human.A_SIT, 0.35)
	c.pose.weight = 1.0


# ---------- Mỗi khung hình ----------

func _process(delta: float) -> void:
	if not ready_done:
		return
	var ch: Node3D = world.get("character")
	var focus: Vector3 = world.call("focus_position")
	var on_land: bool = ch != null and bool(ch.get("active")) and ch.get("ship") == null
	var h := _now()
	var gap := absf(h - _hour)
	gap = minf(gap, 24.0 - gap)
	_hour = h
	_dark = tribe.night()
	if gap > 0.4:
		for c_v: Variant in people:
			if is_instance_valid(c_v):
				_snap(c_v)
	var near := Vector2(focus.x - xf.origin.x, focus.z - xf.origin.z).length() < 240.0
	visible = true
	if near and not _was_near:
		# Vừa quay lại gần: ai cũng đang ở đúng việc của giờ này.
		for c_v: Variant in people:
			if is_instance_valid(c_v) and (c_v as Folk).boat == null:
				_snap(c_v)
	_was_near = near
	if not near and not corpses.is_empty() and not _sea_dead():
		_clear_corpses()
	if not near and not _lost.is_empty() and Time.get_ticks_msec() - _kill_ms > REFILL_MS:
		_repopulate()
	if near:
		_watch(ch, on_land)
	for c_v: Variant in people:
		if not is_instance_valid(c_v):
			continue
		var c := c_v as Folk
		var d := c.global_position.distance_to(focus)
		var sunk := c.state == "thuyen" and c.boat != null and is_instance_valid(c.boat) and c.boat.kind == "xuong"
		if sunk != c.tucked:
			c.tucked = sunk
			HumanFur.tuck(c.human, sunk)
		if c.state == "thuyen":
			c.visible = d < 420.0
			c.human.anim.active = d < 170.0
			c.pose.active = d < 170.0
			_aboard(c, delta)
			continue
		var crew := c.boat != null
		if not near and not crew:
			c.visible = false
			continue
		c.visible = d < FAR_HIDE
		var animate := d < FAR_LIVE or c.flee_t > 0.0 or c.hit_t > 0.0 or c.ko_t > 0.0
		if animate and not c.human.anim.active and c.state == "lam" and str(c.st.get("kind", "")) == "ngu":
			_lie_now(c)
		c.human.anim.active = animate
		if c.pose != null:
			c.pose.active = animate
		if animate or crew:
			_step(c, delta, ch, on_land)
	_fly_balls(delta)
	_update_corpses(delta)


## Chĩa súng ngay gần: lánh ra như dân thị trấn.
func _watch(ch: Node3D, on_land: bool) -> void:
	if ch != null and on_land and bool(ch.get("alive")) and bool(ch.get("aiming")):
		panic(ch.global_position, 12.0)


func _step(c0: Citizen, delta: float, ch: Node3D, on_land: bool) -> void:
	var c := c0 as Folk
	c.t += delta
	c.greet_t = maxf(0.0, c.greet_t - delta)
	if c.ko_t > 0.0:
		_ko_step(c, delta)
		return
	if c.hp < Civilians.HP:
		c.hp = minf(Civilians.HP, c.hp + Civilians.HEAL * delta)
		c.human.set_wounds(1.0 - c.hp / Civilians.HP)
	if c.hit_t > 0.0:
		c.hit_t -= delta
		return
	if c.flee_t > 0.0:
		_run(c, delta)
		return
	match c.state:
		"nghi":
			c.stay -= delta
			c.human.play(Human.A_IDLE, 0.25)
			if c.stay <= 0.0:
				_go(c, _choose(c))
		"di":
			_travel(c, delta, ch, on_land)
		"vao":
			_enter(c, delta)
		"lam":
			_work(c, delta)
			c.stay -= delta
			var asleep := str(c.st["kind"]) == "ngu"
			var bed := _bed_time(c)
			if asleep and bed:
				c.stay = 1.0 + c.late * 3.0
			elif not asleep and bed and c.stay > 4.0 + c.late * 4.0:
				c.stay = 4.0 + c.late * 4.0
			if c.stay <= 0.0 and c.greet_t <= 0.0:
				c.state = "ra"
				c.k = 0.0
				c.a_pos = c.global_position
				c.a_yaw = c.rotation.y
				if asleep:
					c.human.restart(Human.A_LIE, 0.2, c.human.length(Human.A_LIE) / BED_T)
		"ra":
			_exit(c, delta)


func _travel(c: Folk, delta: float, ch: Node3D, on_land: bool) -> void:
	c.kind = "kid" if c.job == "kid" else "walker"
	if c.pose != null:
		c.pose.weight = move_toward(c.pose.weight, 0.0, delta * 4.0)
	if c.way.is_empty():
		c.state = "vao"
		c.k = 0.0
		c.a_pos = c.global_position
		c.a_yaw = c.rotation.y
		return
	var goal: Vector3 = c.way[0][0]
	var inside: bool = c.way[0][1]
	var spd := c.speed * (0.72 if inside else 1.0)
	var to := goal - c.global_position
	to.y = 0.0
	var dist := to.length()
	var last := c.way.size() == 1
	if dist < (0.10 if last else 0.30):
		c.way.pop_front()
		return
	var dir := to / dist
	if on_land and ch != null and not inside:
		var tp := ch.global_position - c.global_position
		tp.y = 0.0
		if tp.length() < 1.5 and tp.normalized().dot(dir) > 0.3:
			var side := Vector3(-dir.z, 0, dir.x)
			if side.dot(tp) > 0.0:
				side = -side
			dir = (dir * 0.4 + side).normalized()
	if c.haul > 0:
		spd *= 0.85
	var np := c.global_position + dir * minf(spd * delta, dist)
	if not inside:
		np = _keep_out(np, delta)
	# Kẹt (người chắn đường lâu): tìm đường lại.
	if (np - c.global_position).length() < spd * delta * 0.15:
		c.wait += delta
		if c.wait > 2.5:
			c.wait = 0.0
			_go(c, _choose(c))
			return
	else:
		c.wait = 0.0
	np.y = ground_y(np.x, np.z)
	c.ground_off = 0.0
	c.global_position = np
	_face_to(c, dir, delta, 9.0)
	if c.job == "kid" and spd > 2.0:
		c.human.gait(Human.A_JOG, spd / 0.64, 0.2)
	else:
		c.human.gait("u2/Walk_Carry" if c.haul > 0 else Human.A_WALK, spd, 0.25)
	if c.haul > 0:
		_carry(c)


## Từ chỗ đứng cạnh vào đúng chỗ làm: xoay người, lùi ngồi xuống, bước tới, hay nằm xuống.
func _enter(c: Folk, delta: float) -> void:
	var kind := str(c.st["kind"])
	if kind == "len":
		# Bước qua be thuyền.
		var b := c.boat
		if not is_instance_valid(b) or b.state != "bai" or b.crew[c.seat] != null:
			_release(c)
			c.state = "nghi"
			c.stay = 1.0
			return
		c.k = minf(1.0, c.k + delta / 1.1)
		var seat := b.global_transform * b.seat_xf(c.seat)
		var q := smoothstep(0.0, 1.0, c.k)
		c.global_position = c.a_pos.lerp(seat.origin, q) + Vector3(0, sin(PI * q) * (0.42 if b.kind == "thuyen" else 0.22), 0)
		c.rotation.y = lerp_angle(c.a_yaw, b.yaw, minf(1.0, q * 1.6))
		c.human.play(Human.A_IDLE if c.k < 0.45 or (b.kind == "thuyen" and c.seat == 5) else Human.A_SIT, 0.4)
		if c.k >= 1.0:
			_board(c)
		return
	var dur := {"ngu": BED_T + 0.5, "lua": 1.3, "deo": 1.3, "cau": 1.3, "di": 0.5}.get(kind, 0.6) as float
	c.k = minf(1.0, c.k + delta / dur)
	var at := _seat_pos(c)
	var yw := _yaw(c.st)
	match kind:
		"ngu":
			c.kind = "sitter"
			var turn := 0.5 / dur
			c.rotation.y = lerp_angle(c.a_yaw, yw, smoothstep(0.0, turn, c.k))
			if c.k < turn:
				c.human.play(Human.A_IDLE, 0.2)
			elif c.human.current() != Human.A_LIE:
				c.human.lie_down(BED_T)
			var q := smoothstep(0.45, 0.88, c.k)
			c.global_position = c.a_pos.lerp(at, q)
		"lua", "deo", "cau":
			c.kind = "sitter"
			c.rotation.y = lerp_angle(c.a_yaw, yw, smoothstep(0.0, 0.42, c.k))
			var q := smoothstep(0.42, 1.0, c.k)
			c.global_position = c.a_pos.lerp(at, q)
			c.human.play(Human.A_IDLE if c.k < 0.42 else Human.A_SIT, 0.4)
		_:
			c.rotation.y = lerp_angle(c.a_yaw, yw, smoothstep(0.0, 0.8, c.k))
			c.global_position = c.a_pos.lerp(at, smoothstep(0.2, 1.0, c.k))
			if c.a_pos.distance_to(at) > 0.15 and c.k < 0.85:
				c.human.gait(Human.A_WALK, 0.8, 0.2)
			else:
				c.human.play(Human.A_IDLE, 0.2)
	if c.k >= 1.0:
		c.state = "lam"
		c.ground_off = _off(c)
		_room(c)
		_start(c, false)


func _exit(c: Folk, delta: float) -> void:
	var kind := str(c.st["kind"])
	var dur := {"ngu": BED_T, "lua": 1.0, "deo": 1.0, "cau": 1.0, "di": 0.05}.get(kind, 0.5) as float
	c.k = minf(1.0, c.k + delta / dur)
	_hide_tools(c)
	if c.pose != null:
		c.pose.weight = move_toward(c.pose.weight, 0.0, delta * 4.0)
	var enter: Array = c.st["way"]
	var g := _at(enter[enter.size() - 1])
	if kind == "ngu":
		c.global_position = c.a_pos.lerp(g, smoothstep(0.22, 0.70, c.k))
	elif kind != "di":
		c.global_position = c.a_pos.lerp(g, smoothstep(0.1, 0.9, c.k))
		if kind in ["lua", "deo", "cau"]:
			c.human.play(Human.A_IDLE, 0.45)
		else:
			c.human.gait(Human.A_WALK, -0.7, 0.2)
	if c.k >= 1.0:
		c.ground_off = 0.0
		_go(c, _choose(c))


# ---------- Việc ----------

func _start(c: Folk, instant: bool) -> void:
	var kind := str(c.st["kind"])
	c.t = 0.0
	c.talk_t = 0.0
	c.kind = "kid" if c.job == "kid" else ("talker" if kind != "di" else "walker")
	match kind:
		"ngu":
			c.kind = "sitter" if c.job != "kid" else "kid"
			c.stay = 5.0
			if instant:
				_lie_now(c)
		"lua":
			c.kind = "sitter" if c.job != "kid" else "kid"
			c.stay = _rng.randf_range(35.0, 80.0) * (4.0 if c.job in ["chief", "guide"] else 1.0)
			c.human.play(Human.A_SIT, 0.0 if instant else 0.3)
		"deo", "cau":
			c.kind = "sitter"
			c.stay = _rng.randf_range(50.0, 110.0)
			c.human.play(Human.A_SIT, 0.0 if instant else 0.3)
		"di":
			c.stay = _rng.randf_range(0.6, 2.2) if c.job == "kid" else _rng.randf_range(3.0, 9.0)
			c.human.play(["u2/Idle_FoldArms", Human.A_IDLE, Human.A_IDLE][_rng.randi() % 3] if c.job != "kid" else Human.A_IDLE, 0.3)
			if c.job == "kid":
				_snowball(c)
		_:
			c.stay = _rng.randf_range(25.0, 55.0)
	if c.haul > 0 and kind == "phoi":
		c.stay = 6.0 * c.haul
		c.haul = 0


## Nằm sẵn. World đẩy hoạt cảnh bằng anim.advance(), mà advance() chạy tiếp cả hoạt cảnh đang pause():
## phải để tốc độ 0, không thì người ngủ từ từ đứng dậy. play / restart đều đặt lại tốc độ.
func _lie_now(c: Folk) -> void:
	c.human.lie_down(0.0)
	c.human.anim.speed_scale = 0.0


func _work(c: Folk, delta: float) -> void:
	# Có người hỏi chuyện: quay sang nhìn, ngừng tay.
	var on := 1.0
	if c.greet_t > 0.0:
		on = 0.0
		var who := c.look_target
		if who != null and is_instance_valid(who) and not str(c.st["kind"]) in ["lua", "deo", "cau", "ngu"]:
			_face_to(c, who.global_position - c.global_position, delta, 5.0)
	elif str(c.st["kind"]) not in ["ngu", "di"]:
		c.rotation.y = lerp_angle(c.rotation.y, _yaw(c.st), 1.0 - exp(-6.0 * delta))
	if c.pose == null:
		return
	var p := c.pose
	p.sole = Vector3.INF
	p.stretch = false
	p.lean = 0.0
	p.twist = 0.0
	p.use_l = true
	p.use_r = true
	var t := c.t
	match str(c.st["kind"]):
		"lua":
			# Lúc hơ tay, lúc trò chuyện.
			c.talk_t -= delta
			if c.talk_t <= 0.0:
				c.talk_t = _rng.randf_range(4.0, 9.0)
				c.set_meta("warm", _rng.randf() < 0.45)
				c.human.play("Sitting_Talking" if not bool(c.get_meta("warm")) and _rng.randf() < 0.6 else Human.A_SIT, 0.5)
			on *= 1.0 if bool(c.get_meta("warm", false)) else 0.0
			var w := sin(t * 1.7) * 0.02
			_hold(c, true, Vector3(0.12, 0.93 + w, 0.22), Vector3(-1, 0.15, 0), Vector3(-0.1, 0.35, 1))
			_hold(c, false, Vector3(-0.12, 0.93 - w, 0.22), Vector3(1, 0.15, 0), Vector3(0.1, 0.35, 1))
			p.lean = 0.16
		"phoi":
			_hang(c, t, on)
			return
		"cao":
			# Nạo da: hai tay cầm lưỡi nạo kéo từ trên xuống theo mặt da nghiêng.
			var u := fposmod(t * 0.62, 1.0)
			var y := lerpf(1.46, 0.98, smoothstep(0.0, 0.62, u)) if u < 0.62 else lerpf(0.98, 1.46, smoothstep(0.62, 1.0, u))
			var x := sin(floorf(t * 0.62) * 2.1) * 0.16
			var z := 0.33 + 0.22 * y - 0.105 - (0.05 * sin(PI * (u - 0.62) / 0.38) if u > 0.62 else 0.0)
			_hold(c, true, Vector3(x + 0.13, y, z), Vector3(-1, 0, 0), Vector3(0, 0.55, 0.8))
			_hold(c, false, Vector3(x - 0.13, y, z), Vector3(1, 0, 0), Vector3(0, 0.55, 0.8))
			p.lean = 0.10 + (1.46 - y) * 0.35
			_tool(c, "nao", Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(x, y, z)), on > 0.5)
			c.human.play(Human.A_IDLE, 0.3)
		"deo":
			# Đẽo mái chèo nhỏ: tay trái giữ thanh gỗ trên đùi, tay phải đẩy dao ra xa.
			var u := fposmod(t * 0.95, 1.0)
			var s := smoothstep(0.0, 0.5, u) if u < 0.5 else 1.0 - smoothstep(0.5, 1.0, u)
			var ax := Vector3(-0.30, -0.12, 0.94).normalized()
			var hold := Vector3(0.12, 0.80, -0.02)
			var cut := hold + ax * lerpf(0.10, 0.36, s) + Vector3(-0.01, 0.035 + (0.04 * sin(PI * (u - 0.5) * 2.0) if u > 0.5 else 0.0), 0)
			_hold(c, true, hold, ax, Vector3(-0.9, -0.2, -0.2))
			_hold(c, false, cut + Vector3(-0.07, 0.03, 0), Vector3(1, 0.1, 0.1), Vector3(0.1, -0.3, 1))
			p.lean = 0.20
			_tool(c, "thanh", Transform3D(Basis.looking_at(-ax, Vector3.UP), hold), true)
			_tool(c, "dao", Transform3D(Basis(Vector3.BACK, -0.1), cut), on > 0.5)
		"cau":
			# Ngồi câu: nhấp cần đều, lâu lâu giật lên một nhịp.
			var jig := 0.03 * sin(t * 1.3) + 0.10 * pow(maxf(0.0, sin(t * 0.37)), 24.0)
			var g := Vector3(-0.12, 0.84 + jig * 0.6, 0.10)
			var tip := Vector3(0.0, 1.02 + jig, 0.99)
			var ax := (tip - g).normalized()
			_hold(c, false, g, ax, Vector3(0.75, -0.2, 0.5))
			p.use_l = false
			p.lean = 0.12
			_tool(c, "can", Transform3D(Basis.looking_at(-ax, Vector3.UP), g), true)
			_tool(c, "day", Transform3D(Basis.from_scale(Vector3(1, tip.y, 1)), Vector3(tip.x, 0.0, tip.z + 0.01)), true)
		"bua":
			# Bổ củi: rìu nằm trong hai tay theo hoạt cảnh chặt.
			c.human.play("u2/TreeChopping" if on > 0.5 else Human.A_IDLE, 0.3)
			on = 0.0
			_axe(c)
		_:
			on = 0.0
	p.weight = move_toward(p.weight, on, delta * 3.0)


func _hold(c: Folk, left: bool, at: Vector3, thumb: Vector3, fing: Vector3) -> void:
	var g := c.human.global_transform
	if left:
		c.pose.hand_l = g * at
		c.pose.axis_l = g.basis * thumb
		c.pose.fing_l = g.basis * fing
	else:
		c.pose.hand_r = g * at
		c.pose.axis_r = g.basis * thumb
		c.pose.fing_r = g.basis * fing


## Treo cá lên giàn: cúi nhặt trong giỏ, giơ hai tay quàng đuôi cá lên xà.
func _hang(c: Folk, t: float, on: float) -> void:
	var u := fposmod(t, 6.0)
	var p := c.pose
	var up := 0.0
	if u < 1.7:
		c.human.play(Human.A_PICKUP, 0.25)
	else:
		c.human.play(Human.A_IDLE, 0.35)
		up = smoothstep(1.7, 2.5, u) * (1.0 - smoothstep(4.9, 5.6, u))
	var x := 0.18 * sin(floorf(t / 6.0) * 2.3)
	var tie := 0.02 * sin(t * 6.0) * smoothstep(2.6, 3.0, u)
	var at := Vector3(x, 1.76, 0.44)
	_hold(c, true, at + Vector3(0.07, tie, 0), Vector3(-0.8, 0.5, 0), Vector3(-0.2, 0.6, 0.8))
	_hold(c, false, at + Vector3(-0.07, -tie, 0), Vector3(0.8, 0.5, 0), Vector3(0.2, 0.6, 0.8))
	p.weight = up * on
	_tool(c, "ca", Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3.ONE * 0.62), at + Vector3(0, -0.24, 0.02)), up > 0.25 and on > 0.5 and u > 1.9)


## Hai tay bưng xâu cá đánh được, đi từ thuyền về giàn.
func _carry(c: Folk) -> void:
	for i in mini(3, c.haul):
		_tool(c, "ca%d" % i, Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.02 * i, 1.06 + 0.075 * i, 0.40 + 0.03 * (i % 2))), true)


# ---------- Đồ cầm tay ----------

static var _tool_mesh := {}

static func tool_mesh(id: String) -> ArrayMesh:
	if _tool_mesh.has(id):
		return _tool_mesh[id]
	if id.begins_with("ca") and id != "can":
		_tool_mesh[id] = SkinBoat.catch_mesh()
		return _tool_mesh[id]
	var b := NorthKit.B.new()
	b.snow = 0.0
	match id:
		"nao":       # lưỡi nạo hai tay cầm
			b.ink(NorthKit.C_WOOD_D, NorthKit.WOOD)
			b.tube(Vector3(-0.21, 0, 0), Vector3(-0.07, 0, 0), 0.017, 0.016, 6)
			b.tube(Vector3(0.07, 0, 0), Vector3(0.21, 0, 0), 0.016, 0.017, 6)
			b.ink(NorthKit.C_BONE, NorthKit.BONE)
			b.box(Vector3(0.17, 0.012, 0.062), Transform3D(Basis(), Vector3(0, 0, 0.018)))
		"thanh":     # thanh gỗ đang đẽo
			b.ink(NorthKit.C_CUT, NorthKit.WOOD)
			b.tube(Vector3(0, 0, -0.14), Vector3(0, 0, 0.20), 0.017, 0.019, 6)
			SkinBoat._blade(b, Vector3(0, 0, 0.18), Vector3(0, 0, 1), 0.30, 0.045)
		"dao":
			b.ink(NorthKit.C_WOOD_D, NorthKit.WOOD)
			b.tube(Vector3(-0.13, 0.012, 0), Vector3(-0.03, 0.004, 0), 0.013, 0.012, 6)
			b.ink(NorthKit.C_IRON)
			b.box(Vector3(0.12, 0.004, 0.022), Transform3D(Basis(), Vector3(0.03, 0, 0)))
		"can":       # cần câu ngắn
			b.ink(NorthKit.C_WOOD, NorthKit.WOOD)
			b.tube(Vector3(0, 0, -0.14), Vector3(0, 0, 0.91), 0.015, 0.006, 6)
			b.ink(NorthKit.C_ROPE)
			for k in 4:
				NorthKit._ring(b, 0.018, 0.0, 0.004, 6)
		"day":       # dây câu dài 1 m, kéo giãn theo Y
			b.ink(NorthKit.C_ROPE)
			b.tube(Vector3(0, 0, 0), Vector3(0, 1, 0), 0.0035, 0.0035, 4, false)
		"riu":       # rìu: cán dọc +Z, lưỡi về -Y
			b.ink(NorthKit.C_WOOD, NorthKit.WOOD)
			b.tube(Vector3(0, 0, -0.30), Vector3(0, 0, 0.42), 0.017, 0.015, 6)
			b.ink(NorthKit.C_IRON)
			b.box(Vector3(0.026, 0.15, 0.075), Transform3D(Basis(), Vector3(0, -0.045, 0.37)))
			b.box(Vector3(0.012, 0.035, 0.115), Transform3D(Basis(), Vector3(0, -0.132, 0.37)))
		"tuyet":
			b.ink(NorthKit.C_SNOW, NorthKit.SNOW)
			b.blob(Vector3.ZERO, Vector3(0.045, 0.045, 0.045), Basis.IDENTITY, 7, 5, 0.1)
	_tool_mesh[id] = b.build(ArrayMesh.new(), NorthKit.prop_mat())
	return _tool_mesh[id]


func _tool(c: Folk, id: String, at: Transform3D, on: bool) -> void:
	if not c.tools.has(id):
		if not on:
			return
		var mi := MeshInstance3D.new()
		mi.mesh = tool_mesh(id)
		mi.visibility_range_end = 60.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.human.add_child(mi)
		c.tools[id] = mi
	var n: MeshInstance3D = c.tools[id]
	n.visible = on
	n.transform = at


## Rìu gắn vào xương bàn tay phải: cán dọc theo hướng ngón cái.
func _axe(c: Folk) -> void:
	if not c.tools.has("riu"):
		var ba := BoneAttachment3D.new()
		ba.bone_name = "DEF-hand.R"
		c.human.skeleton.add_child(ba)
		var mi := MeshInstance3D.new()
		mi.mesh = tool_mesh("riu")
		mi.visibility_range_end = 60.0
		# Lòng bàn tay phải hướng -X, ngón +Y, ngón cái +Z.
		mi.transform = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5) * Basis.IDENTITY, Vector3(-0.035, 0.085, 0.0))
		ba.add_child(mi)
		c.tools["riu"] = mi
	(c.tools["riu"] as Node3D).visible = true


func _hide_tools(c: Folk) -> void:
	for id: String in c.tools:
		(c.tools[id] as Node3D).visible = false


# ---------- Trẻ con ném tuyết ----------

func _snowball(c: Folk) -> void:
	for o_v: Variant in people:
		var o := o_v as Folk
		if o == c or o.job != "kid" or o.flee_t > 0.0 or str(o.st.get("kind", "")) == "ngu":
			continue
		var to := o.global_position - c.global_position
		var d := Vector2(to.x, to.z).length()
		if d < 2.0 or d > 11.0 or not NorthTribe.clear_seg(circles, _lp(c.global_position), _lp(o.global_position), -0.1):
			continue
		c.st["yaw"] = atan2(to.x, to.z) - xf.basis.get_euler().y
		c.stay = 1.6
		c.human.restart("u2/OverhandThrow", 0.15, 1.0)
		var me := c
		get_tree().create_timer(0.42, false).timeout.connect(func() -> void:
			if is_instance_valid(me) and is_instance_valid(o) and me.visible and me.state == "lam":
				_throw(me, o))
		return


func _throw(a: Folk, b: Folk) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = tool_mesh("tuyet")
	mi.visibility_range_end = 80.0
	add_child(mi)
	var from := a.global_position + Vector3(0, 0.95, 0) + Vector3(sin(a.rotation.y), 0, cos(a.rotation.y)) * 0.3
	var to := b.global_position + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.5, 0.9), _rng.randf_range(-0.3, 0.3))
	mi.global_position = from
	_balls.append([mi, from, to, 0.0, maxf(0.25, from.distance_to(to) / 9.0)])


func _fly_balls(delta: float) -> void:
	for e: Array in _balls.duplicate():
		e[3] = float(e[3]) + delta / float(e[4])
		var k: float = minf(1.0, e[3])
		var n: Node3D = e[0]
		n.global_position = (e[1] as Vector3).lerp(e[2], k) + Vector3(0, sin(PI * k) * 0.22 * float(e[4]) * 4.0, 0)
		if k >= 1.0:
			FX.dust(world, n.global_position)
			_balls.erase(e)
			n.queue_free()


# ---------- Đoàn chèo ----------

func _aboard(c: Folk, delta: float) -> void:
	if c.hit_t > 0.0:
		c.hit_t -= delta
		return
	var b := c.boat
	if not is_instance_valid(b):
		return
	if c.hp < Civilians.HP:
		c.hp = minf(Civilians.HP, c.hp + Civilians.HEAL * delta)
		c.human.set_wounds(1.0 - c.hp / Civilians.HP)
	c.human.play(Human.A_IDLE if b.kind == "thuyen" and c.seat == 5 else Human.A_SIT, 0.3)
	if b.state == "bai" and (_dark or _bed_time(c)):
		_ashore(c)


## Rời thuyền lên bờ.
func _ashore(c: Folk) -> void:
	var b := c.boat
	b.crew[c.seat] = null
	c.pose.weight = 0.0
	c.pose.stretch = false
	c.pose.sole = Vector3.INF
	var g := b.global_transform * b.board_pt(c.seat)
	g.y = ground_y(g.x, g.z)
	var l := inv * g
	c.st = {"kind": "xuong_bo", "way": [Vector3(l.x, 0, l.z)], "pos": Vector3(l.x, 0, l.z), "yaw": 0.0}
	c.set_meta("room", [])
	c.state = "ra"
	c.k = 0.0
	c.a_pos = c.global_position
	c.kind = "walker"


## Thuyền về bến có cá (SkinBoat gọi): người săn mang cá lên giàn rồi quay lại.
func unload(c_v: Variant, _b: SkinBoat, n: int) -> void:
	var c := c_v as Folk
	if c == null or not is_instance_valid(c) or c.dead:
		return
	c.haul = n
	_ashore(c)


# ---------- Hoảng, trúng đòn ----------

func panic(src: Vector3, radius := PANIC_R, gun := false) -> Array:
	var started := super(src, radius, gun)
	for b: SkinBoat in L["boats"]:
		if b.state != "bai" and b.global_position.distance_to(src) < radius + 20.0:
			b.scare()
	return started


func startle(c: Citizen, src: Vector3) -> void:
	if is_instance_valid(c) and not c.dead and (c as Folk).ko_t <= 0.0:
		_flee(c, src, _rng.randf_range(1.2, 2.0))


func _flee(c0: Citizen, src: Vector3, t: float) -> bool:
	var c := c0 as Folk
	if c.dead or c.ko_t > 0.0:
		return false
	if c.state == "thuyen":
		if c.boat.state != "bai":
			c.boat.scare()
			return false
		c.boat.crew[c.seat] = null
		c.boat.hurry = maxf(c.boat.hurry, t + 8.0)
		var g := c.boat.global_transform * c.boat.board_pt(c.seat)
		c.global_position = Vector3(g.x, ground_y(g.x, g.z), g.z)
	var fresh := c.flee_t <= 0.0
	if fresh:
		_hide_tools(c)
		if c.pose != null:
			c.pose.weight = 0.0
			c.pose.stretch = false
		var room: Array = c.get_meta("room", [])
		var from := src
		# Đang trong lều hoặc đang đi vào lều: chạy ra cửa trước.
		c.way = []
		if c.state != "di" and str(c.st.get("kind", "")) == "ngu":
			for i in range(room.size() - 1, -1, -1):
				c.way.append([_at(room[i]), true])
		elif c.state == "di" and bool(c.get_meta("in", false)):
			var p := _lp(c.global_position)
			for s: Array in circles:
				if int(s[2]) >= 0 and p.distance_to(s[0]) < float(s[1]) + 0.1:
					var enter: Array = c.st["way"]
					for i in range(mini(enter.size() - 1, 1), -1, -1):
						c.way.append([_at(enter[i]), true])
		_release(c)
		c.remove_meta("room")
		c.kind = "kid" if c.job == "kid" else "walker"
		c.ground_off = 0.0
		c.back = false
		var to := c.global_position - from
		to.y = 0.0
		c.flee_dir = (to.normalized() if to.length() > 0.1 else Vector3.RIGHT).rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5))
	c.flee_t = maxf(c.flee_t, t)
	return fresh


func _run(c: Folk, delta: float) -> void:
	c.flee_t -= delta
	var spd := RUN * (0.8 if c.job == "kid" else 1.0)
	if not c.way.is_empty():
		var to := (c.way[0][0] as Vector3) - c.global_position
		to.y = 0.0
		c.flee_t = maxf(c.flee_t, 0.6)
		if to.length() < 0.25:
			c.way.pop_front()
		else:
			var np := c.global_position + to.normalized() * minf(spd * 0.8 * delta, to.length())
			np.y = ground_y(np.x, np.z)
			c.global_position = np
			_face_to(c, to, delta, 14.0)
	else:
		var np := c.global_position + c.flee_dir * spd * delta
		var out := _keep_out(np, delta * 2.0)
		var gy := ground_y(out.x, out.z)
		var moved := Vector2(out.x - c.global_position.x, out.z - c.global_position.z).length()
		if gy < 0.45 or moved < spd * delta * 0.35 or absf(gy - c.global_position.y) > 0.5 or Vector2(out.x - xf.origin.x, out.z - xf.origin.z).length() > 95.0:
			c.flee_dir = c.flee_dir.rotated(Vector3.UP, 1.2)
		else:
			c.global_position = Vector3(out.x, gy, out.z)
		_face_to(c, c.flee_dir, delta, 12.0)
	c.human.gait(Human.A_SPRINT, spd / c.human.scale.y, 0.15)
	if c.flee_t <= 0.0:
		c.haul = 0
		c.state = "nghi"
		c.stay = _rng.randf_range(2.0, 5.0)


func hit(c0: Citizen, dmg: float, from: Vector3, kind: String) -> String:
	var c := c0 as Folk
	if c == null or not is_instance_valid(c) or c.ko_t > 0.0:
		return ""
	if c.essential and c.hp - dmg <= 0.0:
		_knock(c, from)
		return "down"
	return super(c, dmg, from, kind)


## Trưởng tộc và người đổi hàng: gục bất tỉnh rồi tỉnh lại, không chết.
func _knock(c: Folk, from: Vector3) -> void:
	var dir := c.global_position - from
	dir.y = 0.0
	FX.blood(world, c.global_position + Vector3(0, 1.2, 0), dir)
	FX.flash_body(c.human)
	c.human.anim.active = true
	c.human.set_wounds(1.0)
	_hide_tools(c)
	if c.pose != null:
		c.pose.weight = 0.0
	_stand_clear(c)
	c.flee_t = 0.0
	c.hit_t = 0.0
	c.ko_t = Civilians.KO_T
	if dir.length() > 0.2:
		c.rotation.y = atan2(-dir.x, -dir.z)
	var r := Civilians.lay(world, c, isl, self, Vector3(c.global_position.x, ground_y(c.global_position.x, c.global_position.z), c.global_position.z), c.rotation.y, LayBody.DOWN)
	c.set_meta("lay", r.pts)
	c.lay_from = c.global_position
	c.lay_yaw = c.rotation.y
	c.lay_to = r
	c.lay_k = 0.0
	Civilians.lying.append(c)
	c.human.restart(Human.A_KNOCKBACK, 0.08)
	Sfx.play("hurt", c.global_position, -2.0, Civilians.voice_pitch(c))


## Rời ghế / nệm về mặt đất cạnh đó trước khi ngã.
func _stand_clear(c: Folk) -> void:
	c.way = []
	_release(c)
	c.remove_meta("room")
	c.ground_off = 0.0
	c.state = "nghi"
	c.stay = 1.0


func _ko_step(c: Folk, delta: float) -> void:
	if not c.lay_to.is_empty():
		c.lay_k = minf(1.0, c.lay_k + delta / Fighter.LAY_T)
		c.global_position = c.lay_from.lerp(c.lay_to.pos, c.lay_k)
		c.rotation.y = lerp_angle(c.lay_yaw, float(c.lay_to.yaw), c.lay_k)
		if c.lay_k >= 1.0:
			c.lay_to = {}
	var before := c.ko_t
	c.ko_t -= delta
	if before > Fighter.GETUP_T and c.ko_t <= Fighter.GETUP_T:
		c.human.restart(Human.A_LIE, 0.15)
	if c.ko_t > 0.0:
		return
	c.ko_t = 0.0
	c.hp = Civilians.HP
	c.human.set_wounds(0.0)
	c.remove_meta("lay")
	Civilians.lying.erase(c)
	c.state = "nghi"
	c.stay = 1.5


func _kill(c0: Citizen, from: Vector3) -> void:
	var c := c0 as Folk
	_hide_tools(c)
	if c.pose != null:
		c.pose.weight = 0.0
	_lost.append([c.row, c.idx, c.boat, c.seat])
	if c.state == "thuyen":
		var b := c.boat
		b.lose(c)
		if b.state != "bai":
			_overboard(c, b)
			return
		var g := b.global_transform * b.board_pt(c.seat)
		c.global_position = Vector3(g.x, ground_y(g.x, g.z), g.z)
	_release(c)
	c.remove_meta("room")
	c.state = "nghi"
	super(c, from)
	_missing = 0        # người thay do _repopulate ở đây lo


## Chết trên thuyền giữa biển: ngã qua mạn, nổi một lúc rồi chìm.
func _overboard(c: Folk, b: SkinBoat) -> void:
	c.dead = true
	c.flee_t = 0.0
	c.hit_t = 0.0
	people.erase(c)
	corpses.append(c)
	_kill_ms = Time.get_ticks_msec()
	var s := b.board_pt(c.seat)
	s.x *= 1.0 + 0.5 / absf(s.x)
	c.set_meta("sea", [c.global_position, b.global_transform * s, 0.0])
	c.human.restart(Human.A_DEATH, 0.12, 1.4)
	Sfx.play("death", c.global_position, -3.0, Civilians.voice_pitch(c))


func _sea_dead() -> bool:
	for c_v: Variant in corpses:
		if (c_v as Node).has_meta("sea"):
			return true
	return false


func _update_corpses(delta: float) -> void:
	for c_v: Variant in corpses.duplicate():
		var c := c_v as Folk
		if not c.has_meta("sea"):
			continue
		var m: Array = c.get_meta("sea")
		m[2] = float(m[2]) + delta
		var t: float = m[2]
		var k := minf(1.0, t / 0.75)
		var to: Vector3 = m[1]
		var wy := Waves.height(to.x, to.z)
		var p := (m[0] as Vector3).lerp(Vector3(to.x, wy - 0.12, to.z), k)
		p.y += sin(k * PI) * 0.7
		if t - delta < 0.75 and t >= 0.75:
			FX.splash(world, Vector3(to.x, wy, to.z), 0.7)
			Sfx.play("splash", to, -6.0)
		if k >= 1.0:
			p.y = wy - 0.12 - maxf(0.0, t - 9.0) * 0.3
		c.global_position = p
		if t > 22.0:
			corpses.erase(c)
			c.queue_free()
	super(delta)


func _clear_corpses() -> void:
	super()


## Đã vắng người chơi một lúc: người khác tới thay chỗ người đã chết.
func _repopulate() -> void:
	for e: Array in _lost:
		var b: SkinBoat = e[2] if is_instance_valid(e[2]) else null
		_snap(_spawn(e[0], e[1], b, e[3]))
	_lost.clear()
	_missing = 0
