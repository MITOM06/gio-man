class_name HallCrowd
extends Crowd
## AF3 (27/12): người trong toà thị chính, nhà thờ, nhà hội (scripts/halls.gd). Dùng chung luật dân thường của Crowd: trúng
## đòn thì bị thương / chết và lên truy nã (scripts/civilians.gd), không ai đi xuyên ai (scripts/bodies.gd).
## Mỗi người có vài chỗ làm việc (HallKit ghi vào stations): viết sổ, lấy sách, cân hàng, khuân thùng, quét sàn, thắp nến, ngồi
## cầu nguyện, đứng đợi. Xong việc thì đi theo lưới đường né đồ đạc tới chỗ trống kế tiếp. Có súng / đổ máu trong nhà: chạy ra
## góc xa ngồi thụp xuống. Người giữ việc chính (thẩm phán, hội trưởng, cha xứ) gục rồi tỉnh, không chết.

const BODY_R := 0.27

class Clerk extends Crowd.Citizen:
	var title := ""                # tên khi nói chuyện ("" = không nói)
	var job := ""
	var jobs: Array = []           # việc làm được (trùng "job" của chỗ làm)
	var row := {}
	var state := "nghi"            # nghi | di | vao | lam | ra | so
	var st := {}
	var way: Array = []            # Vector3 toàn cục
	var k := 0.0
	var a_pos := Vector3.ZERO
	var a_yaw := 0.0
	var stay := 0.0
	var t := 0.0
	var pose: PaddlePose
	var tools := {}
	var essential := false
	var ko_t := 0.0
	var greet_t := 0.0
	var cargo := false             # phu: đang bê thùng
	var from_end := 0              # nhấc từ chồng nào
	var stuck := 0.0

	func can_talk() -> bool:
		return not dead and ko_t <= 0.0 and flee_t <= 0.0 and hit_t <= 0.0 and visible

	func greet() -> void:
		greet_t = 6.0


var halls: Node
var place := {}
var xf := Transform3D.IDENTITY
var inv := Transform3D.IDENTITY
var stations: Array = []
var grid: AStarGrid2D
var kit: HallKit.R
var _queue: Array = []


func begin(w: Node, mgr: Node, e: Dictionary, r: HallKit.R, g: AStarGrid2D, roster: Array) -> void:
	world = w
	halls = mgr
	place = e
	isl = e["isl"]
	xf = e["xf"]
	inv = e["inv"]
	kit = r
	grid = g
	stations = r.stations
	_rng.seed = hash(str(e["id"]) + "crowd")  # no-tr
	_tc = Vector2(xf.origin.x - isl.position.x, xf.origin.z - isl.position.z)
	_pier_a = 1e9
	_pier_b = -1e9
	_space = get_world_3d().direct_space_state
	_queue = roster.duplicate()


## Mỗi khung dựng một người. Trả true khi đủ.
func spawn_next() -> bool:
	if _queue.is_empty():
		ready_done = true
		return true
	_snap(_spawn(_queue.pop_front()))
	return false


func _spawn(row: Dictionary) -> Clerk:
	var c := Clerk.new()
	c.row = row
	c.title = str(row.get("title", ""))
	c.job = str(row["job"])
	c.jobs = row.get("jobs", [c.job])
	c.essential = bool(row.get("ess", false))
	c.display_name = c.title if c.title != "" else "Dân cảng"
	c.lines = row.get("lines", [])
	c.kind = "talker"
	c.speed = _rng.randf_range(1.05, 1.3)
	c.human = Human.create(row["fit"], int(row.get("seed", _rng.randi() % 60)), int(row.get("fem", -1)))
	c.human.scale = Vector3.ONE * _rng.randf_range(0.97, 1.02)
	c.add_child(c.human)
	add_child(c)
	c.human.play(Human.A_IDLE, 0.0)
	c.look_target = world.get("character")
	c.pose = PaddlePose.new()
	c.pose.weight = 0.0
	c.human.skeleton.add_child(c.pose)
	people.append(c)
	return c


# ---------- Toạ độ, đường đi ----------

func ground_y(gx: float, gz: float) -> float:
	var l := inv * Vector3(gx, xf.origin.y, gz)
	return xf.origin.y + kit.level(l.x, l.z)


func _on_pier(_gx: float, _gz: float) -> bool:
	return false


func _lp(g: Vector3) -> Vector2:
	var l := inv * g
	return Vector2(l.x, l.z)


func _gp(l: Vector2) -> Vector3:
	var g := xf * Vector3(l.x, 0, l.y)
	g.y = xf.origin.y + kit.level(l.x, l.y)
	return g


func _cell(p: Vector2) -> Vector2i:
	var c := Vector2i(((p - grid.offset) / grid.cell_size).round())
	var rg := grid.region
	return Vector2i(clampi(c.x, rg.position.x, rg.end.x - 1), clampi(c.y, rg.position.y, rg.end.y - 1))


func free_cell(p: Vector2, reach := 6) -> Vector2i:
	var c := _cell(p)
	if not grid.is_point_solid(c):
		return c
	var best := Vector2i(-1, -1)
	var bd := 1e9
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var q := c + Vector2i(dx, dz)
			if not grid.is_in_boundsv(q) or grid.is_point_solid(q):
				continue
			var d := grid.get_point_position(q).distance_squared_to(p)
			if d < bd:
				bd = d
				best = q
	return best


func _open(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, int(ceil(a.distance_to(b) / 0.1)))
	for i in range(1, n):
		if grid.is_point_solid(_cell(a.lerp(b, float(i) / n))):
			return false
	return true


func path(a: Vector2, b: Vector2) -> Array:
	var ca := free_cell(a)
	var cb := free_cell(b)
	if ca.x < 0 or cb.x < 0:
		return []
	var raw := grid.get_point_path(ca, cb)
	if raw.is_empty():
		return []
	var pts: Array = [a]
	for p: Vector2 in raw:
		pts.append(p)
	pts.append(b)
	var out: Array = []
	var i := 0
	while i < pts.size() - 1:
		var j := mini(pts.size() - 1, i + 24)
		while j > i + 1 and not _open(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	return out


# ---------- Chọn việc ----------

func _release(c: Clerk) -> void:
	if c.st.has("user") and c.st["user"] == c:
		c.st["user"] = null
	c.st = {}


func _choose(c: Clerk) -> Dictionary:
	var list: Array = []
	for st: Dictionary in stations:
		if st["user"] != null or not c.jobs.has(str(st["job"])) or st == c.st:
			continue
		var lift := str(st["kind"]) == "khuan"
		if c.cargo and (not lift or int(st["end"]) == c.from_end):
			continue       # đang bê thùng thì chỉ có một việc: đem sang chồng bên kia
		if lift and not c.cargo and int(st["end"]) != int(place.get("crate", 0)):
			continue
		list.append(st)
	if list.is_empty():
		return {}
	return list[_rng.randi() % list.size()]


func _go(c: Clerk, st: Dictionary) -> void:
	_release(c)
	c.st = st
	st["user"] = c
	c.state = "di"
	c.stuck = 0.0
	c.way = []
	var to := Vector2((st["stand"] as Vector3).x, (st["stand"] as Vector3).z)
	for p: Vector2 in path(_lp(c.global_position), to):
		c.way.append(_gp(p))


const APART := 0.46          # hai người trong phòng không bước lại gần nhau hơn chừng này


## Vào ngay chỗ làm (lúc mới dựng).
func _snap(c: Clerk) -> void:
	_release(c)
	_hide_tools(c)
	var st := _choose(c)
	if st.is_empty():
		var p := grid.get_point_position(free_cell(kit.room.get_center(), 30))
		c.global_position = _gp(p)
		c.state = "nghi"
		c.stay = 3.0
		return
	c.st = st
	st["user"] = c
	c.global_position = xf * (st["pos"] as Vector3)
	c.rotation.y = _yaw(st)
	c.state = "lam"
	_start(c, true)
	if str(st["kind"]) != "khuan":
		c.t = _rng.randf() * 20.0


func _yaw(st: Dictionary) -> float:
	return xf.basis.get_euler().y + float(st["yaw"])


func _seated(st: Dictionary) -> bool:
	var k := str(st.get("kind", ""))
	return k == "ngoi" or k == "cau" or (k == "viet" and not bool(st.get("stand_up", false)))


# ---------- Mỗi khung hình ----------

func _process(delta: float) -> void:
	if not ready_done:
		return
	var ch: Node3D = world.get("character")
	var focus: Vector3 = world.call("focus_position")
	var d0 := focus.distance_to(xf.origin)
	visible = d0 < 75.0
	if not visible:
		return
	for c_v: Variant in people:
		if not is_instance_valid(c_v):
			continue
		var c := c_v as Clerk
		var live := d0 < 32.0 or c.flee_t > 0.0 or c.ko_t > 0.0 or c.hit_t > 0.0
		c.human.anim.active = live
		c.pose.active = live
		if live:
			_step(c, delta, ch, true)
	_update_corpses(delta)


func _step(c0: Citizen, delta: float, ch: Node3D, _on_land: bool) -> void:
	var c := c0 as Clerk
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
		_cower(c, delta)
		return
	match c.state:
		"nghi":
			c.kind = "walker"
			c.human.play(Human.A_IDLE, 0.3)
			_relax(c, delta)
			c.stay -= delta
			if c.stay <= 0.0:
				var st := _choose(c)
				if st.is_empty():
					c.stay = 4.0
				else:
					_go(c, st)
		"di":
			_travel(c, delta, ch)
		"vao":
			_enter(c, delta)
		"lam":
			_work(c, delta)
			c.stay -= delta
			if c.stay <= 0.0 and c.greet_t <= 0.0:
				var nx := _choose(c)
				if nx.is_empty():
					c.stay = _rng.randf_range(12.0, 25.0)
				else:
					c.set_meta("next", nx)
					nx["user"] = c
					c.state = "ra"
					c.k = 0.0
					c.a_pos = c.global_position
					_hide_tools(c)
		"ra":
			_exit(c, delta)


func _relax(c: Clerk, delta: float) -> void:
	c.pose.weight = move_toward(c.pose.weight, 0.0, delta * 4.0)


func _travel(c: Clerk, delta: float, ch: Node3D) -> void:
	c.kind = "walker"
	_relax(c, delta)
	if c.way.is_empty():
		c.state = "vao"
		c.k = 0.0
		c.a_pos = c.global_position
		c.a_yaw = c.rotation.y
		return
	var goal: Vector3 = c.way[0]
	var to := goal - c.global_position
	to.y = 0.0
	var dist := to.length()
	# Bỏ sớm một điểm góc chỉ khi từ đây đi thẳng tới điểm sau được. Không thì cắt vào góc bàn, khựng lại, dò ra đúng điểm
	# góc đó rồi lại bỏ, đứng mãi một chỗ.
	if dist < (0.07 if c.way.size() == 1 else (0.18 if dist < 0.03 or _open(_lp(c.global_position), _lp(c.way[1])) else 0.03)):
		c.way.pop_front()
		return
	var dir := to / dist
	var spd := c.speed * (0.85 if c.cargo else 1.0)
	# Người chơi chắn lối: đứng đợi, lâu quá thì đi việc khác.
	var np := c.global_position + dir * minf(spd * delta, dist)
	var halt := false
	if ch != null and bool(ch.get("active")):
		var tp := ch.global_position - c.global_position
		if absf(tp.y) < 1.2 and Vector2(tp.x, tp.z).length() < 0.75 and tp.dot(dir) > 0.0:
			halt = true
	var side := _around(c, dir, np, spd * delta)
	if side == Vector3.INF:
		halt = true
	else:
		np = side
	if halt or grid.is_point_solid(_cell(_lp(np))) and not grid.is_point_solid(_cell(_lp(c.global_position))) and dist > 0.45:
		c.stuck += delta
		c.human.play(Human.A_IDLE, 0.25)
		if c.stuck > 1.6:
			c.stuck = 0.0
			_repath(c)
		return
	np.y = move_toward(c.global_position.y, ground_y(np.x, np.z), delta * 0.9)
	c.global_position = np
	_face_to(c, dir, delta, 9.0)
	c.human.gait("u2/Walk_Carry" if c.cargo else Human.A_WALK, spd, 0.25)
	if c.cargo:
		_tool(c, "thung", Transform3D(Basis(), Vector3(0, 0.98, 0.42)), true)


## Bước tới np mà lấn vào người khác đang đứng / đi trong phòng thì lách sang một bên (AR1); hai bên đều vướng thì INF: đứng
## đợi. Đợi quá 4 giây (hai người kẹt đối đầu trong khe) thì mới cho qua.
func _around(c: Clerk, dir: Vector3, np: Vector3, step: float) -> Vector3:
	var near: Array = []
	for o_v: Variant in people:
		if is_instance_valid(o_v) and o_v != c:
			var op := (o_v as Node3D).global_position
			if absf(op.x - np.x) < 0.6 and absf(op.z - np.z) < 0.6 and absf(op.y - np.y) < 1.0:
				near.append(op)
	if near.is_empty():
		c.remove_meta("lach")
		return np
	var here := c.global_position
	var ok := func(q: Vector3) -> bool:
		for op: Vector3 in near:
			var d := Vector2(op.x - q.x, op.z - q.z).length()
			if d < APART and d < Vector2(op.x - here.x, op.z - here.z).length():
				return false
		return true
	if bool(ok.call(np)):
		return np
	var t := float(c.get_meta("lach", 0.0)) + step
	c.set_meta("lach", t)
	if t > 4.0 * c.speed:
		return np
	for a: float in [-0.7, 0.7, -1.3, 1.3, -1.9]:      # ai cũng tránh về bên phải mình trước
		var q := here + dir.rotated(Vector3.UP, a) * step
		if not grid.is_point_solid(_cell(_lp(q))) and bool(ok.call(q)):
			return q
	return Vector3.INF


func _repath(c: Clerk) -> void:
	c.way = []
	var to := Vector2((c.st["stand"] as Vector3).x, (c.st["stand"] as Vector3).z)
	for p: Vector2 in path(_lp(c.global_position), to):
		c.way.append(_gp(p))


## Từ chỗ đứng cạnh: xoay đúng hướng, bước ngang vào chỗ, rồi mới ngồi / cầm đồ.
func _enter(c: Clerk, delta: float) -> void:
	c.kind = "talker"
	var at := xf * (c.st["pos"] as Vector3)
	var far := Vector2(at.x - c.a_pos.x, at.z - c.a_pos.z).length()
	var t_turn := 0.35
	var t_move := far / 0.75
	var t_sit := 0.55 if _seated(c.st) else 0.1
	var all := t_turn + t_move + t_sit
	c.k += delta
	c.rotation.y = lerp_angle(c.a_yaw, _yaw(c.st), smoothstep(0.0, t_turn, c.k))
	var q := clampf((c.k - t_turn) / maxf(t_move, 0.01), 0.0, 1.0)
	var np := c.a_pos.lerp(at, q)
	np.y = move_toward(c.global_position.y, at.y, delta * 0.9)
	c.global_position = np
	if c.cargo:
		c.human.gait("u2/Walk_Carry", 0.7, 0.2)
	elif q > 0.0 and q < 1.0 and far > 0.2:
		c.human.gait(Human.A_WALK, 0.7, 0.2)
	elif q >= 1.0 and _seated(c.st):
		c.human.play(Human.A_SIT, 0.5)
	else:
		c.human.play(Human.A_IDLE, 0.2)
	if c.k >= all:
		c.global_position = at
		c.state = "lam"
		_start(c, false)


func _exit(c: Clerk, delta: float) -> void:
	_relax(c, delta)
	var g := xf * (c.st["stand"] as Vector3)
	g.y = c.global_position.y
	var far := Vector2(g.x - c.a_pos.x, g.z - c.a_pos.z).length()
	var t_up := 0.55 if _seated(c.st) else 0.15
	c.k += delta
	var q := clampf((c.k - t_up) / maxf(far / 0.75, 0.01), 0.0, 1.0)
	c.global_position = Vector3(lerpf(c.a_pos.x, g.x, q), c.global_position.y, lerpf(c.a_pos.z, g.z, q))
	if c.cargo:
		c.human.gait("u2/Walk_Carry", -0.7 if far > 0.1 else 0.7, 0.2)
		_tool(c, "thung", Transform3D(Basis(), Vector3(0, 0.98, 0.42)), true)
	elif q > 0.0 and q < 1.0 and far > 0.2:
		c.human.gait(Human.A_WALK, 0.7, 0.25)
	else:
		c.human.play(Human.A_IDLE, 0.45)
	if q >= 1.0:
		var nx: Dictionary = c.get_meta("next", {})
		c.remove_meta("next")
		if nx.is_empty():
			_release(c)
			c.state = "nghi"
			c.stay = 1.0
		else:
			nx["user"] = null
			_go(c, nx)


# ---------- Việc ----------

func _start(c: Clerk, instant: bool) -> void:
	c.t = 0.0
	c.talk_t = 0.0
	c.remove_meta("done")
	c.kind = "sitter" if _seated(c.st) else "talker"
	c.human.play(Human.A_SIT if _seated(c.st) else Human.A_IDLE, 0.0 if instant else 0.3)
	match str(c.st["kind"]):
		"viet":
			c.stay = 1e9 if c.jobs.size() == 1 else _rng.randf_range(35.0, 70.0)
		"ngoi", "cau":
			c.stay = _rng.randf_range(60.0, 130.0)
		"ke":
			c.stay = 10.5
		"khuan":
			c.stay = 2.6
		"quet":
			c.stay = _rng.randf_range(14.0, 26.0)
		"nen":
			c.stay = _rng.randf_range(12.0, 20.0)
		_:
			c.stay = _rng.randf_range(25.0, 55.0)


func _hold(c: Clerk, left: bool, at: Vector3, thumb: Vector3, fing: Vector3) -> void:
	var g := c.human.global_transform
	if left:
		c.pose.hand_l = g * at
		c.pose.axis_l = g.basis * thumb
		c.pose.fing_l = g.basis * fing
	else:
		c.pose.hand_r = g * at
		c.pose.axis_r = g.basis * thumb
		c.pose.fing_r = g.basis * fing


func _tool(c: Clerk, id: String, at: Transform3D, on: bool) -> void:
	if not c.tools.has(id):
		if not on:
			return
		var mi := MeshInstance3D.new()
		mi.mesh = HallKit.tool_mesh(id)
		mi.visibility_range_end = 40.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.human.add_child(mi)
		c.tools[id] = mi
	var n: MeshInstance3D = c.tools[id]
	n.visible = on
	if on:
		n.transform = at


func _hide_tools(c: Clerk) -> void:
	for id: String in c.tools:
		if not (id == "thung" and c.cargo):
			(c.tools[id] as Node3D).visible = false


func _work(c: Clerk, delta: float) -> void:
	var on := 1.0
	var kind := str(c.st["kind"])
	var p := c.pose
	p.lean = 0.0
	p.twist = 0.0
	p.look = move_toward(p.look, 0.0, delta * 2.0)
	p.use_l = true
	p.use_r = true
	if c.greet_t > 0.0:
		# Có người hỏi chuyện: ngừng tay, ngẩng lên; người đứng thì quay hẳn sang.
		on = 0.0
		var who := c.look_target
		if who != null and is_instance_valid(who):
			if _seated(c.st) or bool(c.st.get("stand_up", false)):
				var dl := c.global_transform.affine_inverse() * who.global_position
				p.look = clampf(atan2(dl.x, dl.z), -0.9, 0.9)
			else:
				_face_to(c, who.global_position - c.global_position, delta, 5.0)
		if _seated(c.st):
			c.human.play("Sitting_Talking", 0.5)
		else:
			c.human.play(Human.A_TALK, 0.4)
	else:
		c.rotation.y = lerp_angle(c.rotation.y, _yaw(c.st), 1.0 - exp(-6.0 * delta))
		if kind != "ngoi" and kind != "dung":
			c.human.play(Human.A_SIT if _seated(c.st) else Human.A_IDLE, 0.4)
	var t := c.t
	match kind:
		"viet":
			_write(c, t, on)
		"cau":
			# Cúi đầu, hai tay đan trước ngực; lâu lâu ngẩng lên nhìn cung thánh.
			var up := smoothstep(0.80, 0.90, fposmod(t / 23.0, 1.0)) * (1.0 - smoothstep(0.97, 1.0, fposmod(t / 23.0, 1.0)))
			var y := 0.86 - 0.06 * up + 0.006 * sin(t * 1.5)
			_hold(c, true, Vector3(0.012, y, 0.10), Vector3(0.0, 0.5, -1.0), Vector3(-0.35, 0.95, 0.35))
			_hold(c, false, Vector3(-0.012, y, 0.10), Vector3(0.0, 0.5, -1.0), Vector3(0.35, 0.95, 0.35))
			p.lean = lerpf(0.30, 0.10, up)
		"ngoi":
			c.talk_t -= delta
			if c.talk_t <= 0.0 and on > 0.0:
				c.talk_t = _rng.randf_range(5.0, 11.0)
				c.human.play("Sitting_Talking" if _rng.randf() < 0.4 else Human.A_SIT, 0.5)
			on = 0.0
		"dung":
			c.talk_t -= delta
			if c.talk_t <= 0.0 and on > 0.0:
				c.talk_t = _rng.randf_range(4.0, 9.0)
				c.human.play([Human.A_IDLE, "u2/Idle_FoldArms", Human.A_TALK, Human.A_IDLE][_rng.randi() % 4], 0.35)
			on = 0.0
		"ke":
			on *= _shelf(c, t)
		"can":
			on *= _weigh(c, t)
		"quet":
			_sweep(c, t, delta)
		"nen":
			_candle(c, t)
		"giang":
			# Hai tay giữ mép giá sách, mắt nhìn trang; thỉnh thoảng nâng tay phải lật trang.
			var u := fposmod(t, 17.0)
			var turn := smoothstep(12.0, 12.6, u) * (1.0 - smoothstep(13.6, 14.2, u))
			_hold(c, true, Vector3(0.27, 1.13, 0.40), Vector3(0, 0.35, 1), Vector3(-0.9, 0.0, 0.35))
			_hold(c, false, Vector3(lerpf(-0.27, 0.10 - 0.22 * smoothstep(12.8, 13.5, u), turn), 1.13 + 0.10 * turn, 0.40 + 0.06 * turn), Vector3(0, 0.35, 1), Vector3(0.9, 0.0, 0.35))
			p.lean = 0.10
		"nhao":
			# Nhào bột trên quầy: hai tay ấn xuống đẩy ra rồi kéo về, thỉnh thoảng gập khối bột.
			var s := sin(t * 3.1)
			var fold := smoothstep(0.86, 0.92, fposmod(t / 7.0, 1.0)) * (1.0 - smoothstep(0.96, 1.0, fposmod(t / 7.0, 1.0)))
			for sx: float in [-1.0, 1.0]:
				_hold(c, sx > 0.0, Vector3(sx * lerpf(0.055, 0.12, fold), 1.085 - 0.022 * s + 0.09 * fold, 0.50 + 0.055 * s), Vector3(-sx * 0.6, 0.2, 0.6), Vector3(-sx * 0.25, -0.35, 0.9))
			p.lean = 0.26 + 0.05 * s
		"khuay":
			# Khuấy nồi bằng muôi cán dài, tay trái giữ mép nồi qua miếng vải... đứng hơi cúi nhìn vào nồi.
			var a := t * 1.9
			var top := Vector3(-0.14 + 0.05 * cos(a), 1.17, 0.40 + 0.05 * sin(a))
			var tip := Vector3(0.10 * cos(a), 0.74, 0.61 + 0.10 * sin(a))
			var ax := (top - tip).normalized()
			_hold(c, false, top - ax * 0.05, ax, Vector3(0.7, -0.15, 0.6))
			p.use_l = false
			p.lean = 0.24
			_tool(c, "muoi", Transform3D(Basis(Quaternion(Vector3.UP, ax)), tip), p.weight > 0.5)
		"chai":
			# Chải lông ngựa: tay phải cầm bàn chải đưa dọc sườn, tay trái đặt lên lưng ngựa.
			var u := fposmod(t * 0.42, 1.0)
			var press := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.55, 0.68, u))
			var go := smoothstep(0.08, 0.6, u) * (1.0 - smoothstep(0.68, 1.0, u))
			var at := Vector3(lerpf(0.10, -0.42, go), lerpf(1.36, 1.10, go), lerpf(0.44, 0.555, press))
			_hold(c, false, at + Vector3(0, 0, -0.035), Vector3(0, 1, 0.1), Vector3(0.9, 0.1, 0.25))
			_hold(c, true, Vector3(0.26, 1.42, 0.52), Vector3(-0.5, 0.5, 0.5), Vector3(-0.35, 0.35, 0.85))
			p.lean = 0.12
			p.twist = 0.16 * (0.5 - go)
			_tool(c, "chai", Transform3D(Basis(), at), p.weight > 0.5)
		"khuan":
			_lift(c, t)
			on = 0.0
		_:
			on = 0.0
	p.weight = move_toward(p.weight, on, delta * 3.0)


## Viết: tay phải cầm bút đi từng dòng từ trái sang phải, chấm mực giữa chừng; tay trái giữ mép giấy.
func _write(c: Clerk, t: float, on: float) -> void:
	var h: Vector3 = c.st["hand"]
	var tilt := float(c.st["slope"])
	var u := fposmod(t, 21.0)
	var dip := smoothstep(18.0, 18.6, u) * (1.0 - smoothstep(20.2, 20.8, u))
	var ln := fposmod(u, 6.0) / 6.0
	var row := floorf(u / 6.0)
	# Người quay mặt về +Z thì bên phải là -X: chữ chạy từ trái (+X) sang phải (-X).
	var x := h.x + lerpf(0.09, -0.07, minf(ln * 1.12, 1.0)) + 0.003 * sin(t * 17.0)
	var dz := -0.026 * row + 0.004 * sin(t * 23.0)
	var at := Vector3(x, h.y + dz * tan(tilt), h.z + dz)
	at = at.lerp(Vector3(h.x - 0.26, h.y + 0.13, h.z + 0.10), dip)
	_hold(c, false, at + Vector3(-0.012, 0.030, -0.012), Vector3(0.35, 0.75, -0.55), Vector3(0.45, -0.35, 0.85))
	_hold(c, true, Vector3(h.x + 0.20, h.y - 0.015, h.z - 0.03), Vector3(-0.45, 0.25, 0.85), Vector3(-0.75, tilt * 0.6 - 0.12, 0.65))
	c.pose.lean = 0.30 if not bool(c.st.get("stand_up", false)) else 0.20
	_tool(c, "but", Transform3D(Basis(Vector3.FORWARD, -0.45) * Basis(Vector3.RIGHT, -0.55), at + Vector3(0, -0.012 + 0.02 * dip, 0.0)), on > 0.5 and c.pose.weight > 0.6)


## Lấy một cuốn sổ trên kệ, mở xem, cất lại.
func _shelf(c: Clerk, t: float) -> float:
	var ys: Array = c.st["y"]
	var y := float(ys[int(absf(c.st["yaw"] * 10.0) + c.get_instance_id() % 7) % ys.size()])
	var pull := smoothstep(0.6, 1.4, t)
	var back := smoothstep(8.0, 8.9, t)
	var away := smoothstep(1.7, 2.5, t) * (1.0 - smoothstep(7.0, 7.9, t))
	var sh := Vector3(-0.05, y, 0.46)
	var hold := Vector3(-0.02, 1.12, 0.33)
	var at := sh.lerp(hold, away)
	_hold(c, false, at + Vector3(-0.09, 0.0, -0.02), Vector3(0.1, 0.9, 0.2), Vector3(0.35, 0.05, 1))
	_hold(c, true, at + Vector3(0.10, -0.01 * away, -0.02), Vector3(-0.1, 0.9, 0.2), Vector3(-0.35, 0.05, 1))
	c.pose.use_l = away > 0.05
	c.pose.lean = 0.08 + 0.16 * away + (0.22 if y < 0.9 else 0.0) * (1.0 - away)
	_tool(c, "so", Transform3D(Basis(Vector3.RIGHT, lerpf(PI * 0.5, 0.75, away)) * Basis(Vector3.BACK, (1.0 - away) * PI * 0.5), at), t > 1.2 and t < 8.4)
	return pull * (1.0 - back)


## Đặt quả cân lên đĩa, chờ đòn cân đứng im, ghi nhớ rồi nhấc ra.
func _weigh(c: Clerk, t: float) -> float:
	var u := fposmod(t, 8.0)
	var a := smoothstep(0.2, 1.0, u) * (1.0 - smoothstep(6.6, 7.4, u))
	var over := smoothstep(1.0, 1.9, u) * (1.0 - smoothstep(5.2, 6.2, u))
	var at := Vector3(-0.42, 1.10, 0.50).lerp(Vector3(-0.24, 1.21, 0.56), over)
	_hold(c, false, at + Vector3(-0.02, 0.03, -0.03), Vector3(0.4, 0.6, -0.3), Vector3(0.2, -0.55, 0.8))
	_hold(c, true, Vector3(0.28, 1.035, 0.38), Vector3(-0.6, 0.1, 0.8), Vector3(-0.5, -0.05, 0.9))
	c.pose.lean = 0.16
	_tool(c, "qua", Transform3D(Basis(), at + Vector3(0.0, -0.03, 0.0)), a > 0.6 and over < 0.95)
	return a


## Quét sàn: hai tay cầm cán chổi đẩy ra kéo vào, vừa quét vừa nhích từng bước ngắn.
func _sweep(c: Clerk, t: float, delta: float) -> void:
	var s := sin(t * 2.3)
	var top := Vector3(0.13, 1.20, 0.17 + 0.03 * s)
	var foot := Vector3(-0.12 - 0.10 * s, 0.03, 0.66 + 0.16 * s)
	var ax := (top - foot).normalized()
	_hold(c, true, top, ax, Vector3(-0.8, 0.0, 0.5))
	_hold(c, false, top - ax * 0.40, ax, Vector3(0.75, 0.1, 0.6))
	c.pose.lean = 0.20 + 0.05 * s
	c.pose.twist = 0.12 * s
	var y := ax
	var x := y.cross(Vector3.FORWARD).normalized()
	_tool(c, "choi", Transform3D(Basis(x, y, x.cross(y)), foot + ax * 1.34), true)
	# Nhích lùi rất chậm nếu phía sau còn trống.
	var np := c.global_position - c.global_transform.basis.z * delta * 0.07
	if not grid.is_point_solid(_cell(_lp(np))) and c.global_position.distance_to(xf * (c.st["pos"] as Vector3)) < 1.2:
		var ch: Node3D = world.get("character")
		if ch == null or ch.global_position.distance_to(np) > 0.7:
			c.global_position = np


## Đưa que mồi tới từng ngọn nến.
func _candle(c: Clerk, t: float) -> void:
	var aim: Vector3 = c.st.get("aim", Vector3(0, 1.2, 0.6))
	var i := floorf(t / 2.4)
	var u := fposmod(t, 2.4)
	var q := smoothstep(0.0, 0.6, u) * (1.0 - smoothstep(1.7, 2.3, u))
	var tip := aim + Vector3(0.12 * sin(i * 2.1), 0.05 * cos(i * 1.3) + 0.05 * (1.0 - q), -0.10 * (1.0 - q))
	var g := Vector3(-0.17, 1.12, 0.26)
	var ax := (tip - g).normalized()
	_hold(c, false, g, ax, Vector3(0.75, -0.2, 0.5))
	c.pose.use_l = false
	c.pose.lean = 0.10
	_tool(c, "moi", Transform3D(Basis.looking_at(-ax, Vector3.UP), g), c.pose.weight > 0.5)


## Phu: nhấc thùng khỏi chồng (đầu 0) hoặc đặt xuống chồng (đầu 1), rồi ngược lại ở chuyến sau.
func _lift(c: Clerk, t: float) -> void:
	c.human.play(Human.A_PICKUP, 0.2)
	if t > 1.1 and not c.has_meta("done"):
		c.set_meta("done", true)
		c.cargo = not c.cargo
		if c.cargo:
			c.from_end = int(c.st["end"])
		if not c.cargo:
			_tool(c, "thung", Transform3D(), false)
		halls.call("move_crate", place, int(c.st["end"]), not c.cargo)
	if c.cargo:
		_tool(c, "thung", Transform3D(Basis(), Vector3(0, 0.98, 0.42)), true)


# ---------- Hoảng ----------

func panic(src: Vector3, radius := PANIC_R, gun := false) -> Array:
	var started: Array = []
	var inside: bool = halls.call("in_room", place, src)
	for c_v: Variant in people:
		if not is_instance_valid(c_v):
			continue
		var c := c_v as Clerk
		if c.ko_t > 0.0 or c.global_position.distance_to(src) > (radius if inside else radius * 0.45):
			continue
		if _flee(c, src, _rng.randf_range(9.0, 14.0) if gun else _rng.randf_range(6.0, 9.0)):
			started.append(c)
	return started


func startle(c: Citizen, src: Vector3) -> void:
	if is_instance_valid(c) and not c.dead and (c as Clerk).ko_t <= 0.0:
		_flee(c, src, _rng.randf_range(2.0, 3.0))


## Chạy ra góc xa nguồn nguy hiểm nhất trong phòng.
func _flee(c0: Citizen, src: Vector3, t: float) -> bool:
	var c := c0 as Clerk
	var fresh := c.flee_t <= 0.0
	c.flee_t = maxf(c.flee_t, t)
	if not fresh:
		return false
	_drop(c)
	var from := _lp(src)
	var me := _lp(c.global_position)
	var best := me
	var bs := -1e9
	for i in 26:
		var rg := grid.region
		var q := Vector2i(rg.position.x + _rng.randi() % rg.size.x, rg.position.y + _rng.randi() % rg.size.y)
		if grid.is_point_solid(q):
			continue
		var p := grid.get_point_position(q)
		var s := p.distance_to(from) - 0.35 * p.distance_to(me)
		for o_v: Variant in people:
			var o := o_v as Clerk
			if o != c and o.flee_t > 0.0 and not o.way.is_empty() and _lp(o.way[o.way.size() - 1]).distance_to(p) < 0.8:
				s -= 4.0
		if s > bs:
			bs = s
			best = p
	c.way = []
	for p: Vector2 in path(me, best):
		c.way.append(_gp(p))
	return true


## Bỏ dở việc đang làm (chạy, ngã).
func _drop(c: Clerk) -> void:
	if c.has_meta("next"):
		var nx: Dictionary = c.get_meta("next")
		if nx["user"] == c:
			nx["user"] = null
		c.remove_meta("next")
	c.remove_meta("done")
	_release(c)
	if c.cargo:
		c.cargo = false
		halls.call("move_crate", place, c.from_end, true)
	_hide_tools(c)
	c.state = "so"


func _cower(c: Clerk, delta: float) -> void:
	c.kind = "walker" if not c.way.is_empty() else "talker"
	_relax(c, delta)
	if not c.way.is_empty():
		c.flee_t = maxf(c.flee_t, 2.5)
		var to := (c.way[0] as Vector3) - c.global_position
		to.y = 0.0
		if to.length() < 0.15:
			c.way.pop_front()
			return
		var np := c.global_position + to.normalized() * minf(3.4 * delta, to.length())
		np.y = move_toward(c.global_position.y, ground_y(np.x, np.z), delta * 2.0)
		c.global_position = np
		_face_to(c, to, delta, 14.0)
		c.human.gait(Human.A_JOG, 3.4, 0.15)
		return
	c.flee_t -= delta
	var ch: Node3D = c.look_target
	if ch != null and is_instance_valid(ch):
		_face_to(c, ch.global_position - c.global_position, delta, 4.0)
	c.human.play(Human.A_CROUCH_IDLE, 0.3)
	if c.flee_t <= 0.0:
		c.state = "nghi"
		c.stay = _rng.randf_range(1.5, 4.0)


# ---------- Trúng đòn ----------

func hit(c0: Citizen, dmg: float, from: Vector3, kind: String) -> String:
	var c := c0 as Clerk
	if c == null or not is_instance_valid(c) or c.ko_t > 0.0:
		return ""
	if c.essential and c.hp - dmg <= 0.0:
		_knock(c, from)
		return "down"
	return super(c, dmg, from, kind)


func _knock(c: Clerk, from: Vector3) -> void:
	var dir := c.global_position - from
	dir.y = 0.0
	FX.blood(world, c.global_position + Vector3(0, 1.2, 0), dir)
	c.human.anim.active = true
	c.human.set_wounds(1.0)
	c.pose.weight = 0.0
	_drop(c)
	c.way = []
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


func _ko_step(c: Clerk, delta: float) -> void:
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
	var c := c0 as Clerk
	c.pose.weight = 0.0
	_drop(c)
	c.way = []
	super(c, from)
	_missing = 0
