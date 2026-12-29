class_name TavernCrowd
extends HomeCrowd
## AN4 (27/12): khách và người bưng đồ trong một tầng quán rượu (scripts/tavern.gd). Ngồi uống, tựa quầy, tựa lan can, đứng nói chuyện;
## mỗi bàn mỗi lúc một người nói, người kia nghe hoặc nhấp ngụm. Người bưng đồ đi giữa quầy và các bàn, đặt ca đầy xuống, dọn ca cũ về.
## Có đánh nhau thì người đứng gần dạt ra xem (scripts/tavern_brawl.gd điều khiển người vào cuộc).

const CARRY := Vector3(0, 1.03, 0.41)
const SPOTS := [Vector3(-0.13, 0.008, -0.07), Vector3(0.13, 0.008, -0.07), Vector3(0.0, 0.008, 0.05), Vector3(-0.14, 0.008, 0.08), Vector3(0.14, 0.008, 0.08)]

var tray: MeshInstance3D
var tray_mugs: Array = []
var _clock := 0.0
var _groups := {}                # bàn số -> [người đang ngồi / đứng quanh]
var _grp_t := 0.0
var _gate_t := 20.0
var target := 0                  # số khách mong muốn (đi lại được), theo giờ

static var _head := -2


func begin(w: Node, mgr: Node, e: Dictionary, r: HallKit.R, g: AStarGrid2D, roster: Array) -> void:
	deaf = true
	super(w, mgr, e, r, g, roster)
	if fl == 0:
		tray = MeshInstance3D.new()
		tray.mesh = TavernKit.item("khay")
		tray.layers = 1 | HouseKit.LAYER
		tray.visibility_range_end = 26.0
		add_child(tray)
		for i in 3:
			_tray_add(_new_mug("ca_bia"))
		_tray_home()
	target = roster.size()


## Quán có sẵn chỗ ngồi, chỗ đứng: không rải thêm người đứng giữa lối đi.
func _add_spot(_rm: HouseKit.Rm, _job: String) -> void:
	pass


func tv() -> Tavern:
	return halls as Tavern


func _spawn(row: Dictionary) -> Clerk:
	var c := super(row)
	c.display_name = str(row.get("title", "Khách quán"))
	c.speed = _rng.randf_range(0.95, 1.15)
	c.set_meta("ly", {"u": -1.0, "n": _rng.randf_range(1.0, 11.0), "tay": _rng.randf() < 0.6})
	return c


func hear(_p: Vector3, _r: float, _k: float) -> void:
	pass


# ---------- Chọn chỗ ----------

func _movers(c: Clerk) -> int:
	var n := 0
	for o_v: Variant in people:
		if o_v != c and is_instance_valid(o_v) and (o_v as Clerk).state in ["di", "vao", "ra", "ve", "den"]:
			n += 1
	return n


func _choose(c: Clerk) -> Dictionary:
	if ready_done:
		if tv().brawl.on or _movers(c) >= 2 or tv().floor_of(home, c.global_position) < 0:
			return {}
		if str(c.row["job"]) in ["bang", "xuc_xac"]:
			return {}
	var list: Array = []
	for st: Dictionary in stations:
		if st["user"] != null or st == c.st or not c.jobs.has(str(st["job"])) or ready_done and bool(st.get("fix", false)):
			continue
		if c.job == "bung" and not _can_serve(c, st):
			continue
		list.insert(_rng.randi() % (list.size() + 1), st)
	if not ready_done:
		return {} if list.is_empty() else list[0]
	var at := _lp(c.global_position)
	if c.st.has("stand"):
		at = Vector2((c.st["stand"] as Vector3).x, (c.st["stand"] as Vector3).z)
	for i in mini(3, list.size()):
		var to: Vector3 = list[i]["stand"]
		if not path(at, Vector2(to.x, to.z)).is_empty():
			return list[i]
	return {}


## Người bưng đồ: có khay thì đi đặt / dọn ca, xong hai chỗ thì về quầy; tay không thì về quầy lấy khay.
func _can_serve(c: Clerk, st: Dictionary) -> bool:
	if str(st["kind"]) == "lay":
		return not c.cargo or int(c.get_meta("chuyen", 0)) >= 2
	if not ready_done or not c.cargo or int(c.get_meta("chuyen", 0)) >= 2:
		return false
	return st.has("mug") and is_instance_valid(st["mug"]) and tray_mugs.size() < SPOTS.size() or not is_instance_valid(st.get("mug")) and not tray_mugs.is_empty()


func _go(c: Clerk, st: Dictionary) -> void:
	c.set_meta("ket", 0)
	super(c, st)
	_no_way(c)


func _repath(c: Clerk) -> void:
	c.set_meta("ket", int(c.get_meta("ket", 0)) + 1)
	if int(c.get_meta("ket")) > 5:
		# Tìm lối mấy lần vẫn kẹt: thôi việc này, chọn việc khác.
		c.way = []
		_give_up(c)
		return
	# Người chơi đang đứng chắn thì tìm lối vòng qua họ.
	var put: Array = []
	var ch: Node3D = world.get("character")
	if ch != null and absf(ch.global_position.y - c.global_position.y) < 1.2:
		var p := _lp(ch.global_position)
		var cc := _cell(p)
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				var q := cc + Vector2i(dx, dz)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q) and grid.get_point_position(q).distance_to(p) < 0.84:
					grid.set_point_solid(q, true)
					put.append(q)
	super(c)
	for q: Vector2i in put:
		grid.set_point_solid(q, false)
	_no_way(c)


## Lối vừa bị người khác đứng chặn: thôi, đứng lại chờ một nhịp rồi chọn việc khác (không lướt thẳng qua người ta).
func _no_way(c: Clerk) -> void:
	var to := xf * (c.st["stand"] as Vector3) - c.global_position
	if c.way.is_empty() and Vector2(to.x, to.z).length() > 0.25:
		_give_up(c)


func _give_up(c: Clerk) -> void:
	_release(c)
	c.state = "nghi"
	c.stay = _rng.randf_range(0.8, 2.0)


# ---------- Ca, khay ----------

func _new_mug(id: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = TavernKit.item(id)
	mi.layers = 1 | HouseKit.LAYER
	mi.visibility_range_end = 24.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _tray_add(m: MeshInstance3D) -> void:
	if m.get_parent() != null:
		m.get_parent().remove_child(m)
	tray.add_child(m)
	m.transform = Transform3D(Basis(Vector3.UP, tray_mugs.size() * 1.7), SPOTS[tray_mugs.size()])
	tray_mugs.append(m)


func _tray_at() -> Transform3D:
	return xf * Transform3D(Basis(Vector3.UP, PI * 0.5), (kit as HouseKit.Rm).pts["khay"])


func _tray_home() -> void:
	tray.visible = true
	tray.global_transform = _tray_at()


## Ca của một chỗ ngồi: nằm trên bàn, ai ngồi chỗ đó thì cầm.
func _mug_of(st: Dictionary) -> MeshInstance3D:
	if not is_instance_valid(st.get("mug")):
		if bool(st.get("lost", false)):
			return null
		var m := _new_mug(["ca_bia", "ca_go", "ca_bia"][(stations.find(st)) % 3])
		add_child(m)
		st["mug"] = m
		(home["loose"] as Array).append({"n": m, "kind": "ca_bia", "t": int(st.get("tb", 1)), "f": fl, "st": st})
	return st["mug"]


func _tool(c: Clerk, id: String, at: Transform3D, on: bool) -> void:
	if id != "thung":
		super(c, id, at, on)
		return
	if on and tray != null:
		tray.global_transform = c.human.global_transform * Transform3D(Basis(), CARRY)


func _hide_tools(c: Clerk) -> void:
	super(c)
	if c.st.has("rest") and is_instance_valid(c.st.get("mug")):
		(c.st["mug"] as Node3D).global_transform = c.st["rest"]


func _relax(c: Clerk, delta: float) -> void:
	if c.job == "bung" and c.cargo:
		_tray_hands(c, CARRY)
		c.pose.lean = 0.03
		c.pose.twist = 0.0
		c.pose.look = 0.0
		c.pose.weight = move_toward(c.pose.weight, 1.0, delta * 5.0)
		return
	super(c, delta)


## Khay và hai bàn tay đi theo thân sau mỗi bước.
func _carry(c: Clerk) -> void:
	if c.job == "bung" and c.cargo and c.state in ["di", "vao", "ra", "nghi"]:
		tray.global_transform = c.human.global_transform * Transform3D(Basis(), CARRY)
		_tray_hands(c, CARRY)
		c.pose.weight = maxf(c.pose.weight, 0.2)


func _travel(c: Clerk, delta: float, ch: Node3D) -> void:
	var was := c.stuck
	super(c, delta, ch)
	# Quệt góc bàn ghế (không phải người chơi chắn): nhích về giữa ô đang đứng rồi tìm lối lại ngay, khỏi đứng ngẩn ra.
	if c.stuck > was and c.stuck < 1.6 and (ch == null or _lp(ch.global_position).distance_to(_lp(c.global_position)) > 0.85):
		var mid := _gp(grid.get_point_position(_cell(_lp(c.global_position))))
		mid.y = c.global_position.y
		c.global_position = c.global_position.move_toward(mid, delta * 0.8)
		if c.global_position.distance_to(mid) < 0.01:
			c.stuck = 1.6
	_carry(c)


## Quán chật: dò đoạn thẳng dày hơn nhà dân, không thì lối đi cắt góc bàn rồi kẹt ở đó.
func _open(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, int(ceil(a.distance_to(b) / 0.03)))
	for i in range(1, n):
		if grid.is_point_solid(_cell(a.lerp(b, float(i) / n))):
			return false
	return true


func _enter(c: Clerk, delta: float) -> void:
	if not (c.job == "bung" and c.cargo):
		super._relax(c, delta)
	super(c, delta)
	_carry(c)


func _exit(c: Clerk, delta: float) -> void:
	super(c, delta)
	_carry(c)
	if c.state != "ra" and c.has_meta("ve"):
		c.remove_meta("ve")
		_send(c)      # đã đứng dậy, bước ra khỏi ghế: giờ mới đi về


func _tray_hands(c: Clerk, at: Vector3) -> void:
	c.pose.use_l = true
	c.pose.use_r = true
	for sx: float in [-1.0, 1.0]:
		_hold(c, sx > 0.0, at + Vector3(sx * 0.215, -0.012, -0.05), Vector3(-sx * 0.25, 0.95, 0.1), Vector3(-sx * 0.35, -0.1, 0.9))


## Miệng so với gốc người (theo xương đầu ở khung vừa rồi).
static func mouth(hm: Human) -> Vector3:
	if _head == -2:
		_head = hm.skeleton.find_bone("DEF-head")
	return hm.global_transform.affine_inverse() * (hm.skeleton.global_transform * (hm.skeleton.get_bone_global_pose(_head) * Vector3(0, 0.055, 0.105)))


## Tay phải cầm quai ca: up 0 = ca nằm ở `rest` (đáy ca), 1 = kề miệng; tip = độ ngửa ca.
static func mug_pose(hm: Human, p: PaddlePose, mug: Node3D, rest: Vector3, up: float, tip: float) -> void:
	var g := hm.global_transform
	var rx := Basis(Vector3.RIGHT, -1.0 * tip - 0.12 * up)
	var at := rest
	if up > 0.0:
		var m := mouth(hm)
		at = rest.lerp(m - rx * Vector3(0, 0.116, -0.040), up)
		at.z += 0.05 * sin(up * PI)
	mug.global_transform = g * Transform3D(rx * Basis(Vector3.UP, PI), at)
	p.hand_r = g * (at + rx * Vector3(-0.076, 0.060, -0.004))
	p.axis_r = g.basis * (rx * Vector3(0.12, 0.98, 0.0))
	p.fing_r = g.basis * (rx * Vector3(0.70, 0.0, 0.70))


# ---------- Việc ----------

func _start(c: Clerk, instant: bool) -> void:
	super(c, instant)
	var k := str(c.st["kind"])
	c.kind = "sitter" if _seated(c.st) else "talker"
	c.set_meta("ly", {"u": -1.0, "n": _rng.randf_range(0.5, 9.0), "tay": _rng.randf() < 0.6})
	match k:
		"uong":
			c.stay = 1e9 if bool(c.st.get("fix", false)) else _rng.randf_range(70.0, 160.0)
		"tro":
			c.stay = 1e9
		"uong_dung", "chuyen", "lan_can":
			c.stay = _rng.randf_range(40.0, 95.0)
		"lay":
			c.stay = 10.4
			c.set_meta("chuyen", 0)
			if not c.cargo:
				c.t = 3.0
				c.stay = 7.4
		"dat":
			c.stay = 4.6
			c.set_meta("chuyen", int(c.get_meta("chuyen", 0)) + 1)
			c.remove_meta("viec")


func _seated(st: Dictionary) -> bool:
	return str(st.get("kind", "")) in ["uong", "tro"]


func _process(delta: float) -> void:
	_clock += delta
	_grp_t -= delta
	if _grp_t <= 0.0:
		_grp_t = 0.6
		_groups = {}
		for c_v: Variant in people:
			var c := c_v as Clerk
			if is_instance_valid(c) and c.state == "lam" and c.st.has("tb") or is_instance_valid(c) and c.state == "lam" and c.st.has("pair"):
				var tb := int(c.st.get("tb", 90))
				if not _groups.has(tb):
					_groups[tb] = []
				(_groups[tb] as Array).append(c)
	super(delta)
	if ready_done and fl == 0:
		_gate(delta)


## Đang tới lượt nói ở bàn của mình.
func _speaks(c: Clerk) -> bool:
	var tb := int(c.st.get("tb", 90))
	var g: Array = _groups.get(tb, [])
	return g.size() > 1 and g[int(_clock / 4.6 + tb * 0.37) % g.size()] == c


func _step(c0: Citizen, delta: float, ch: Node3D, on_land: bool) -> void:
	var c := c0 as Clerk
	if c.ko_t <= 0.0 and c.flee_t <= 0.0 and c.hit_t <= 0.0:
		match c.state:
			"danh":
				c.t += delta
				tv().brawl.step(c, delta)
				return
			"xem":
				c.t += delta
				_watch(c, delta)
				return
			"ve", "den":
				c.t += delta
				_come_go(c, delta)
				return
	super(c0, delta, ch, on_land)
	if c.job == "bung" and c.state == "lam" and c.stay > 11.0:
		c.stay = 3.0       # chưa có lối đi: người bưng đồ thử lại ngay, không đứng ngẩn ra


func _work(c: Clerk, delta: float) -> void:
	var k := str(c.st["kind"])
	if not k in ["uong", "uong_dung", "chuyen", "tro", "lay", "dat", "lan_can"]:
		super(c, delta)
		return
	var p := c.pose
	p.twist = 0.0
	p.look = 0.0
	p.lean = 0.0
	p.use_l = false
	p.use_r = true
	c.rotation.y = lerp_angle(c.rotation.y, _yaw(c.st), 1.0 - exp(-6.0 * delta))
	var on := 0.0
	match k:
		"uong", "uong_dung":
			on = _sip(c, delta, k == "uong")
		"chuyen":
			c.human.play(Human.A_TALK if _speaks(c) else "u2/Idle_FoldArms", 0.4)
		"tro":
			on = tv().dice.foe_step(c, delta)
		"lay":
			on = _at_bar(c, delta)
		"dat":
			on = _serve(c)
		"lan_can":
			c.human.play(Human.A_IDLE, 0.4)
			p.use_l = true
			var s := c.human.scale.y
			for sx: float in [-1.0, 1.0]:
				_hold(c, sx > 0.0, Vector3(sx * 0.25, 1.05 / s, 0.35), Vector3(-sx * 0.9, 0.1, 0.35), Vector3(sx * 0.15, -0.35, 0.9))
			p.lean = 0.20 + 0.015 * sin(c.t * 0.7)
			p.look = 0.45 * sin(c.t * 0.23)
			on = 1.0
	p.weight = move_toward(p.weight, on, delta * 3.2)


## Nhấp từng ngụm, đặt ca xuống bàn, nói chuyện khi tới lượt.
func _sip(c: Clerk, delta: float, seated: bool) -> float:
	var d: Dictionary = c.get_meta("ly")
	var speak := _speaks(c)
	var u := float(d["u"])
	var mug := _mug_of(c.st)
	if mug == null:
		c.human.play(Human.A_SIT if seated else Human.A_IDLE, 0.5)
		return 0.0
	if u < 0.0:
		d["n"] = float(d["n"]) - delta
		if float(d["n"]) <= 0.0 and not speak:
			u = 0.0
	else:
		u += delta
		if u > 5.2:
			u = -1.0
			d["n"] = _rng.randf_range(6.0, 17.0)
			d["tay"] = _rng.randf() < 0.55
	d["u"] = u
	var top := float(c.st.get("top", TavernKit.BAR_H if bool(c.st.get("bar", false)) else 0.925)) / c.human.scale.y + 0.001
	var rest := Vector3(-0.16, top, 0.34 if seated else 0.42)
	var up := 0.0
	var tip := 0.0
	if u >= 0.0:
		up = smoothstep(0.6, 1.5, u) * (1.0 - smoothstep(3.6, 4.5, u))
		tip = smoothstep(1.4, 2.0, u) * (1.0 - smoothstep(3.1, 3.7, u))
	mug_pose(c.human, c.pose, mug, rest, up, tip)
	if up == 0.0:
		c.st["rest"] = mug.global_transform
	c.pose.lean = (0.05 if seated else 0.12) * (1.0 - up) - 0.05 * tip
	if speak:
		c.human.play("Sitting_Talking" if seated else Human.A_TALK, 0.5)
		return 0.0
	c.human.play(Human.A_SIT if seated else Human.A_IDLE, 0.5)
	return 1.0 if u >= 0.0 or bool(d["tay"]) else 0.0


## Đầu quầy: đặt khay xuống, nói với chủ quán vài câu, bưng khay lên đi tiếp.
func _at_bar(c: Clerk, _delta: float) -> float:
	var t := c.t
	var g := c.human.global_transform
	var bar := g.affine_inverse() * _tray_at()
	var down := smoothstep(0.1, 1.1, t)
	var up := smoothstep(8.6, 9.6, t)
	if t < 1.1 or t >= 8.6:
		var k := down * (1.0 - up)
		var at := CARRY.lerp(bar.origin, k)
		at.y += 0.05 * sin(k * PI)
		c.cargo = t >= 8.6 or t < 1.1
		tray.visible = true
		tray.global_transform = g * Transform3D(Basis().slerp(bar.basis.orthonormalized(), k), at)
		_tray_hands(c, at)
		c.pose.lean = 0.03 + 0.20 * k
	else:
		c.cargo = false
		_tray_hands(c, bar.origin)
		c.pose.lean = 0.23
		if not tray.visible and t > 5.0:
			_tray_home()
	c.human.play(Human.A_IDLE if t < 2.0 or t > 7.6 else Human.A_TALK, 0.45)
	return 1.0 if t < 1.5 or t > 7.8 else 0.0


## Bưng khay một tay, tay kia đặt ca đầy xuống bàn hoặc nhặt ca cũ lên khay.
func _serve(c: Clerk) -> float:
	var t := c.t
	var g := c.human.global_transform
	var st := c.st
	c.human.play(Human.A_IDLE, 0.3)
	if not c.cargo:
		return 0.0
	var side := smoothstep(0.0, 0.7, t) * (1.0 - smoothstep(3.7, 4.4, t))
	var tr_ := CARRY.lerp(Vector3(0.23, 1.05, 0.33), side)
	tray.global_transform = g * Transform3D(Basis(), tr_)
	c.pose.use_l = true
	c.pose.use_r = true
	_tray_hands(c, tr_)
	# Mỗi lần ghé một việc: chỗ trống thì đặt ca xuống, chỗ có ca thì dọn lên khay.
	if not c.has_meta("viec"):
		var take := is_instance_valid(st.get("mug"))
		c.set_meta("viec", "don" if take else "dat")
		if take:
			c.set_meta("ca", st["mug"])
		elif not tray_mugs.is_empty():
			c.set_meta("ca", tray_mugs.back())
	var pick := str(c.get_meta("viec")) == "don"
	var mug: Variant = c.get_meta("ca") if c.has_meta("ca") else null
	var table: Vector3 = st["ca"]
	table.y = table.y / c.human.scale.y + 0.001
	var on_tray: Vector3 = tr_ + SPOTS[clampi(tray_mugs.size() - (0 if pick else 1), 0, SPOTS.size() - 1)]
	var a := table if pick else on_tray
	var b := on_tray if pick else table
	var go := smoothstep(1.4, 2.4, t)
	var at := a.lerp(b, go) + Vector3(0, 0.10 * sin(go * PI), 0)
	var reach := smoothstep(0.6, 1.2, t) * (1.0 - smoothstep(2.7, 3.4, t))
	if t > 1.3 and t < 2.55 and is_instance_valid(mug):
		var m := mug as MeshInstance3D
		if m.get_parent() != self:
			tray_mugs.erase(m)
			m.get_parent().remove_child(m)
			add_child(m)
		m.global_transform = g * Transform3D(Basis(Vector3.UP, PI), at)
	elif t >= 2.55 and is_instance_valid(mug):
		c.remove_meta("ca")
		if pick:
			st["mug"] = null
			_tray_add(mug)
		else:
			(mug as Node3D).global_transform = g * Transform3D(Basis(Vector3.UP, PI), table)
			st["mug"] = mug
	if reach > 0.0:
		var far := CARRY + Vector3(-0.2, -0.02, -0.05)
		_hold(c, false, far.lerp(at + Vector3(-0.076, 0.060, 0.0), reach), Vector3(0.12, 0.98, 0.0), Vector3(0.70, 0.0, 0.70))
	if side > 0.0:
		_hold(c, true, (tr_ + Vector3(0.215, -0.012, -0.05)).lerp(tr_ + Vector3(0.05, -0.028, -0.02), side), Vector3(-0.25, 0.95, 0.1).lerp(Vector3(0.95, 0.0, 0.2), side), Vector3(-0.35, -0.1, 0.9).lerp(Vector3(-0.2, 0.0, 0.98), side))
	c.pose.lean = 0.22 * reach
	return 1.0


func _drop(c: Clerk) -> void:
	if c.has_meta("ca"):
		var m: Variant = c.get_meta("ca")
		c.remove_meta("ca")
		if is_instance_valid(m) and (m as Node).get_parent() == self:
			_tray_add(m)
	if c.cargo and c.job == "bung":
		# Hoảng quá buông khay: khay và ca rơi xuống sàn.
		c.cargo = false
		tv().brawl.spill(home, self)
	super(c)


# ---------- Khách ra vào ----------

## Tối thì khách tới thêm, khuya thì về bớt. Ai cũng đi bộ qua cửa chính.
func _gate(delta: float) -> void:
	_gate_t -= delta
	if _gate_t > 0.0 or tv().brawl.on or tv().dice.on():
		return
	_gate_t = _rng.randf_range(14.0, 26.0)
	var want := int(tv()._guests()[1])
	var have := 0
	var idle: Clerk = null
	for c_v: Variant in people:
		var c := c_v as Clerk
		if not is_instance_valid(c) or not c.jobs.has("dung") or c.dead:
			continue
		if tv().floor_of(home, c.global_position) < 0 and c.state == "nghi" and c.flee_t <= 0.0:
			_send(c)      # vừa chạy ra phố vì hoảng: đi luôn
			return
		if c.state != "ve" and not (c.state == "ra" and c.has_meta("ve")):
			have += 1
		if c.state == "lam" and c.ko_t <= 0.0 and not bool(c.row.get("say", false)):
			idle = c
	if have > want and idle != null:
		_send(idle)
	elif have < want:
		_arrive()


func _outside(d: float) -> Vector3:
	var e := tv().entry(home, "truoc")
	var p := tv()._ep(home, e, 0.0, d)
	p.y = ground_y(p.x, p.z)
	return p


## Đi bộ ra cửa rồi đi khỏi. Lối đang bị chắn thì thôi, lượt sau thử lại.
func _send(c: Clerk) -> void:
	var from := c.global_position
	var out: Array = []
	if c.state == "lam":
		from = xf * (c.st["stand"] as Vector3)
		out.append(from)
	if tv().floor_of(home, from) >= 0:
		var walk := path(_lp(from), _lp(_outside(-0.8)))
		if walk.is_empty():
			return
		for p: Vector2 in walk:
			out.append(_gp(p))
	for d: float in [0.3, 1.6, 6.0, 11.0]:
		out.append(_outside(d))
	_hide_tools(c)
	if c.state == "lam":
		# Rời ghế như mọi lần khác (đứng dậy rồi bước ngang ra), không đi bộ xuyên qua chính cái ghế mình ngồi.
		c.set_meta("ve", true)
		c.state = "ra"
		c.k = 0.0
		c.a_pos = c.global_position
		return
	_release(c)
	c.state = "ve"
	c.stuck = 0.0
	c.way = out


func _arrive() -> void:
	var at := _outside(13.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(at) < 9.0 or cam.is_position_in_frustum(at + Vector3(0, 1, 0)) and cam.global_position.distance_to(at) < 45.0 and tv().here.is_empty():
		return
	var fits: Array = ["sailor", Tavern.DOCKER, Halls.FOLK, Tavern.MATE]
	var c := _spawn({"job": "dung", "jobs": ["ngoi", "dung"], "fit": fits[_rng.randi() % fits.size()], "seed": _rng.randi() % 60, "fem": 0})
	c.global_position = at
	c.state = "den"
	c.way = [_outside(6.0), _outside(1.4), _outside(0.2), _outside(-1.0)]


func _come_go(c: Clerk, delta: float) -> void:
	c.kind = "walker"
	super._relax(c, delta)
	if c.way.is_empty():
		if c.state == "den":
			c.state = "nghi"
			c.stay = 0.4
			return
		c.human.play(Human.A_IDLE, 0.3)
		var cam := get_viewport().get_camera_3d()
		if cam == null or not cam.is_position_in_frustum(c.global_position + Vector3(0, 1, 0)) or cam.global_position.distance_to(c.global_position) > 32.0 or tv().here == home:
			people.erase(c)
			c.queue_free()
		return
	var goal: Vector3 = c.way[0]
	var to := goal - c.global_position
	to.y = 0.0
	if to.length() < 0.16:
		c.way.pop_front()
		return
	var ch: Node3D = c.look_target
	if ch != null and is_instance_valid(ch) and ch.visible:
		var tp := ch.global_position - c.global_position
		if absf(tp.y) < 1.2 and Vector2(tp.x, tp.z).length() < 0.75 and tp.dot(to) > 0.0:
			c.human.play(Human.A_IDLE, 0.25)
			return
	var np := c.global_position + to.normalized() * minf(1.25 * delta, to.length())
	np.y = move_toward(c.global_position.y, ground_y(np.x, np.z), delta * 1.2)
	c.global_position = np
	_face_to(c, to, delta, 8.0)
	c.human.gait(Human.A_WALK, 1.25, 0.25)


# ---------- Hoảng, xem đánh nhau ----------

## Người ngồi kẹt giữa băng và bàn thì gập người xuống bàn che đầu; người khác rời ghế rồi mới chạy.
func _flee(c0: Citizen, src: Vector3, t: float) -> bool:
	var c := c0 as Clerk
	if bool(c.st.get("fix", false)) and c.state == "lam":
		var fresh := c.flee_t <= 0.0
		c.flee_t = maxf(c.flee_t, t)
		return fresh
	if c.state == "danh":
		c.state = "nghi"
	var out: Variant = null
	if c.state == "lam" and _seated(c.st) and c.flee_t <= 0.0:
		out = xf * (c.st["stand"] as Vector3)
	var ok := super(c0, src, t)
	if ok and out != null:
		c.way.insert(0, out)
	return ok


func _cower(c: Clerk, delta: float) -> void:
	if not (bool(c.st.get("fix", false)) and c.state == "lam"):
		super(c, delta)
		return
	c.flee_t -= delta
	c.human.play(Human.A_SIT, 0.3)
	c.pose.use_l = true
	c.pose.use_r = true
	for sx: float in [-1.0, 1.0]:
		_hold(c, sx > 0.0, Vector3(sx * 0.10, 1.02, 0.40), Vector3(-sx * 0.3, -0.2, -0.9), Vector3(-sx * 0.45, 0.7, -0.2))
	c.pose.lean = 0.62
	c.pose.look = 0.0
	c.pose.weight = move_toward(c.pose.weight, 1.0, delta * 5.0)


## Bắt đầu xem: người đứng rời chỗ, người ngồi ở xa thì ngồi yên mà ngó.
func gather(at: Vector3) -> void:
	for c_v: Variant in people:
		var c := c_v as Clerk
		if not is_instance_valid(c) or c.dead or c.ko_t > 0.0 or c.state in ["danh", "xem"] or bool(c.st.get("fix", false)):
			continue
		if c.global_position.distance_to(at) > 2.6 and not c.state in ["di", "nghi", "ra", "vao"]:
			continue
		if c.state == "lam" and _seated(c.st):
			c.way = [xf * (c.st["stand"] as Vector3)]
		else:
			c.way = []
		if c.cargo:
			_drop(c)
		else:
			if c.has_meta("next"):
				var nx: Dictionary = c.get_meta("next")
				if nx["user"] == c:
					nx["user"] = null
				c.remove_meta("next")
			_hide_tools(c)
			_release(c)
		c.state = "xem"
		c.k = 0.0
		c.t = _rng.randf() * 5.0


func _watch(c: Clerk, delta: float) -> void:
	super._relax(c, delta)
	var br := tv().brawl
	if not br.on:
		c.state = "nghi"
		c.stay = _rng.randf_range(1.0, 6.0)
		return
	c.kind = "walker" if not c.way.is_empty() else "talker"
	c.k -= delta
	if c.k <= 0.0 and c.way.is_empty():
		c.k = 0.4
		if br.gap(c.global_position) < 1.7:
			c.way = _away(c, br)
	var focus := br.centre()
	if not c.way.is_empty():
		var to := (c.way[0] as Vector3) - c.global_position
		to.y = 0.0
		if to.length() < 0.14:
			c.way.pop_front()
			return
		var np := c.global_position + to.normalized() * minf(2.0 * delta, to.length())
		np.y = xf.origin.y
		c.global_position = np
		_face_to(c, to, delta, 10.0)
		c.human.gait(Human.A_WALK, 2.0, 0.2)
		return
	_face_to(c, focus - c.global_position, delta, 6.0)
	var i := int(c.t / 2.6 + c.get_instance_id() % 5) % 4
	c.human.play([Human.A_TALK, "u2/Yes", Human.A_IDLE, "u2/Idle_FoldArms"][i], 0.35)


func _away(c: Clerk, br: TavernBrawl) -> Array:
	var me := _lp(c.global_position)
	var best := me
	var bs := -1e9
	for i in 18:
		var p := me + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.5, 2.6)
		if grid.is_point_solid(_cell(p)) or absf(p.x) > 3.4 or absf(p.y) > 3.4:
			continue
		var g := br.gap(_gp(p))
		var s := minf(g, 2.6) - 0.25 * p.distance_to(me)
		for o_v: Variant in people:
			if o_v != c and is_instance_valid(o_v) and _lp((o_v as Node3D).global_position).distance_to(p) < 0.7:
				s -= 2.0
		if s > bs:
			bs = s
			best = p
	var out: Array = []
	if best != me:
		for q: Vector2 in path(me, best):
			out.append(_gp(q))
	return out


# ---------- Nằm ----------

## Chỗ nằm trong quán: không lấn đồ đạc, tường, người đứng, người đã nằm.
func lay_in(c: Node3D, pos: Vector3, yaw: float, pose: Array) -> Dictionary:
	var fy := xf.basis.get_euler().y
	var p0 := _lp(pos)
	var best := {"score": 1e9}
	# Chỉ xét đồ quanh đây: quán có gần bốn chục khối, thử cả trăm chỗ nằm.
	var near: Array = []
	for b: Rect2 in (kit as TavernKit.Rm).blocks:
		if p0.distance_to(p0.clamp(b.position, b.end)) < 3.9:
			near.append(b)
	var p1 := p0
	var fc := free_cell(p0)
	if grid.is_point_solid(_cell(p0)) and fc.x >= 0:
		p1 = grid.get_point_position(fc)      # đang sát ghế, bàn: dò từ ô trống cạnh đó
	for k in 9:
		for i in (1 if k == 0 else 12):
			var at := p0 + Vector2.from_angle(TAU * i / 12.0) * 0.28 * k
			if k > 0 and (grid.is_point_solid(_cell(at)) or not _open(p1, at)):
				continue
			for j in 16:
				var w := yaw + PI * 0.125 * ((j + 1) / 2 * (1 if j % 2 == 1 else -1))
				var s := _lay_score(c, at, w - fy, pose, true, near, float(best["score"])) + 0.012 * k + 0.002 * j
				if s < float(best["score"]):
					best = {"score": s, "at": at, "yaw": w}
			if float(best["score"]) < 0.05 + 0.012 * k:
				break
		if float(best["score"]) < 0.05 + 0.012 * k:
			break
	var g := _gp(best["at"])
	var pts: Array = []
	for q: Array in pose:
		pts.append([g + Basis(Vector3.UP, float(best["yaw"])) * (q[0] as Vector3), q[1]])
	return {"pos": g, "yaw": best["yaw"], "score": best["score"], "pts": pts}


func _lay_score(c: Node3D, at: Vector2, w: float, pose: Array, folk := true, near: Array = [], cap := 1e9) -> float:
	var rm := kit as TavernKit.Rm
	var sum := 0.0
	var solid := 8.0 if folk else 1.0       # lúc chọn chỗ: thà sát người đang đứng (họ dạt ra) còn hơn lấn đồ, lấn người nằm
	for q: Array in pose:
		var v := (q[0] as Vector3).rotated(Vector3.UP, w)
		var p := at + Vector2(v.x, v.z)
		var r: float = q[1]
		sum += solid * (maxf(0.0, absf(p.x) + r - rm.hx) + maxf(0.0, absf(p.y) + r - rm.hz))
		if fl > 0:
			sum += solid * maxf(0.0, p.y + r - TavernKit.LZ)
		if sum >= cap:
			return sum
		for b: Rect2 in (near if folk else rm.blocks):
			var d := p.distance_to(p.clamp(b.position, b.end))
			if d < r:
				sum += solid * (r - d + (0.1 if b.has_point(p) else 0.0))
		for o_v: Variant in people:
			if folk and o_v != c and is_instance_valid(o_v) and (o_v as Clerk).ko_t <= 0.0:
				sum += maxf(0.0, r + 0.20 - _lp((o_v as Node3D).global_position).distance_to(p))
		for n_v: Variant in Civilians.lying:
			if is_instance_valid(n_v) and n_v != c and (n_v as Node3D).has_meta("lay") and absf((n_v as Node3D).global_position.y - xf.origin.y) < 1.0:
				for z: Array in (n_v as Node3D).get_meta("lay"):
					sum += solid * maxf(0.0, r + float(z[1]) - _lp(z[0]).distance_to(p))
		var ch: Node3D = world.get("character")
		if folk and ch != null and ch != c:
			sum += maxf(0.0, r + 0.22 - _lp(ch.global_position).distance_to(p))
	return sum


func _relay(c: Clerk, pose: Array) -> void:
	var r := lay_in(c, Vector3(c.global_position.x, xf.origin.y, c.global_position.z), c.rotation.y, pose)
	c.lay_to = r
	c.set_meta("lay", r["pts"])
	c.kind = "talker"      # bodies.gd: đứng yên tại chỗ; để "walker" thì chính các điểm thân đang nằm của mình đẩy mình trôi đi


## Hoạt cảnh bị hất ngã vốn cho sức nổ: cả người bay ngang tầm thắt lưng. Trong quán chỉ là một cú đấm, nên kéo người xuống
## cho chỗ thấp nhất của thân luôn sát sàn: chân ríu lại rồi đổ ngửa.
const LOW := ["DEF-hips", "DEF-foot.L", "DEF-foot.R", "DEF-head", "DEF-hand.L", "DEF-hand.R", "DEF-shin.L", "DEF-shin.R"]

func _ko_step(c: Clerk, delta: float) -> void:
	super(c, delta)
	ground(c.human, c.ko_t > 0.0, delta)


static func ground(hm: Human, down: bool, delta: float) -> void:
	if not down:
		hm.position.y = 0.0
		if hm.has_meta("ha"):
			hm.remove_meta("ha")
		return
	var sk := hm.skeleton
	var low := 9.0
	for n: String in LOW:
		var i := sk.find_bone(n)
		if i >= 0:
			low = minf(low, (hm.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(i).origin)).y)
	# character.gd đặt lại vị trí thân mỗi bước, nên độ hạ cất riêng.
	var y := move_toward(float(hm.get_meta("ha", 0.0)), -clampf(low - 0.12, 0.0, 0.8) * hm.scale.y, delta * 5.0)
	hm.set_meta("ha", y)
	hm.position.y = y


func _knock(c: Clerk, from: Vector3) -> void:
	super(c, from)
	_relay(c, LayBody.DOWN)


func _kill(c0: Citizen, from: Vector3) -> void:
	super(c0, from)
	_relay(c0 as Clerk, LayBody.DEAD)


## Gục vì một cú đấm: ngã ra sau, không máu, nằm một lúc rồi tự dậy.
func knock_out(c: Clerk, from: Vector3) -> void:
	_drop(c)
	c.way = []
	c.flee_t = 0.0
	c.hit_t = 0.0
	c.pose.weight = 0.0
	c.ko_t = Civilians.KO_T + _rng.randf_range(0.0, 6.0)
	var d := from - c.global_position
	if Vector2(d.x, d.z).length() > 0.1:
		c.rotation.y = atan2(d.x, d.z)
	c.lay_from = c.global_position
	c.lay_yaw = c.rotation.y
	c.lay_k = 0.0
	_relay(c, LayBody.DOWN)
	Civilians.lying.append(c)
	c.human.restart(Human.A_KNOCKBACK, 0.08)
	Sfx.play("hurt", c.global_position, -2.0, Civilians.voice_pitch(c))
