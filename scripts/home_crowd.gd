class_name HomeCrowd
extends HallCrowd
## AM2 (27/12): người ở trong một tầng nhà dân (scripts/burglary.gd). Ban ngày nấu ăn, ngồi, viết; đêm nằm ngủ trên giường, nghe
## tiếng động thì cựa rồi dậy xem. Bắt gặp trộm: người bạo thì vớ gậy, dao đánh lại, người nhát chạy ra cửa la làng, ở trên lầu thì
## co vào góc mà la; trẻ con chỉ chạy, không ai làm đau được.

const TURN_IN := 14.0            # dậy xem mà không thấy gì thì chừng này giây sau ngủ lại

var home := {}
var fl := 0
var deaf := false                # nơi công cộng (quán rượu): bước chân người lạ không làm ai ngoái lại
var _quilts := {}


func begin(w: Node, mgr: Node, e: Dictionary, r: HallKit.R, g: AStarGrid2D, roster: Array) -> void:
	super(w, mgr, e, r, g, roster)
	# Chỗ bước ra khỏi ghế phải là sàn trống đủ thân người.
	for st: Dictionary in stations:
		var sp: Vector3 = st["stand"]
		var c0 := free_cell(Vector2(sp.x, sp.z), 5)
		if c0.x >= 0 and grid.is_point_solid(_cell(Vector2(sp.x, sp.z))):
			var q0 := grid.get_point_position(c0)
			st["stand"] = Vector3(q0.x, sp.y, q0.y)
	# Mỗi người còn thức có thêm vài chỗ đứng trống, cách xa các chỗ khác, để không ai phải đứng trùng chỗ ai.
	for row: Dictionary in roster:
		if row.has("bed"):
			continue
		var kid := bool(row.get("kid", false))
		for i in 3 if kid else 1:
			_add_spot(r as HouseKit.Rm, "choi" if kid else "dung")
	# Lính gác trong dinh thự: mỗi phòng một chỗ dừng, đi hết phòng này sang phòng khác.
	if roster.any(func(q: Dictionary) -> bool: return bool(q.get("guard", false))):
		for z: Dictionary in (r as HouseKit.Rm).zones:
			var c1 := free_cell((z["r"] as Rect2).get_center(), 14)
			if c1.x >= 0:
				var g1 := grid.get_point_position(c1)
				stations.append({"kind": "dung", "job": "tuan", "pos": Vector3(g1.x, 0, g1.y), "stand": Vector3(g1.x, 0, g1.y), "yaw": _rng.randf() * TAU, "user": null})


func _add_spot(rm: HouseKit.Rm, job: String) -> void:
	for t in 24:
		var p := Vector2(_rng.randf_range(-rm.hx, rm.hx), _rng.randf_range(-rm.hz, rm.hz)) * 0.86
		if grid.is_point_solid(_cell(p)):
			continue
		var ok := true
		for st: Dictionary in stations:
			for k: String in ["pos", "stand"]:
				if Vector2((st[k] as Vector3).x, (st[k] as Vector3).z).distance_to(p) < 0.85:
					ok = false
		if ok:
			stations.append({"kind": "dung", "job": job, "pos": Vector3(p.x, 0, p.y), "stand": Vector3(p.x, 0, p.y), "yaw": _rng.randf() * TAU, "user": null})
			return


## Phòng nhỏ: mỗi lúc chỉ một người đi (dinh thự rộng: hai), đường đi vòng qua chỗ người khác đang đứng, ngồi.
func _someone_moving(c: Clerk) -> bool:
	var n := 0
	for o_v: Variant in people:
		if o_v != c and is_instance_valid(o_v) and (o_v as Clerk).state in ["di", "vao", "ra", "day", "nghe", "nam"]:
			n += 1
	return n >= (2 if bool(home.get("big", false)) else 1)


func path(a: Vector2, b: Vector2) -> Array:
	var put: Array = []
	for o_v: Variant in people:
		var o := o_v as Clerk
		if not is_instance_valid(o) or o.state == "ngu":
			continue
		var p := _lp(o.global_position)
		if p.distance_to(a) < 0.05 or p.distance_to(b) < 0.05:
			continue
		var cc := _cell(p)
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				var q := cc + Vector2i(dx, dz)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q) and grid.get_point_position(q).distance_to(p) < 0.46:
					grid.set_point_solid(q, true)
					put.append(q)
	var out := super(a, b)
	for q: Vector2i in put:
		grid.set_point_solid(q, false)
	return out


func _choose(c: Clerk) -> Dictionary:
	# Vừa chạy ra ngoài phố thì đứng yên ngoài đó. Lúc mới dựng (chưa ready_done) thì chưa ai có chỗ, cứ chọn.
	if ready_done and (_someone_moving(c) or (halls as Burglary).floor_of(home, c.global_position) < 0):
		return {}
	var at := _lp(c.global_position)
	if c.st.has("stand"):
		at = Vector2((c.st["stand"] as Vector3).x, (c.st["stand"] as Vector3).z)
	for t in 4:
		var st := super(c)
		if st.is_empty() or not ready_done:
			return st
		if not path(at, Vector2((st["stand"] as Vector3).x, (st["stand"] as Vector3).z)).is_empty():
			return st
	return {}


func _spawn(row: Dictionary) -> Clerk:
	var c := super(row)
	c.display_name = "Chủ nhà"
	if row.get("guard", false):
		c.display_name = "Lính dinh thự"
		c.speed = 1.2
		c.human.show_gun = false
		c.human.set_arms(GUARD_BLADE, "sung_truong")
	if row.get("kid", false):
		c.human.scale = Vector3.ONE * 0.64
		c.speed = 1.5
	c.set_meta("wake", 0.0)
	return c


## Lính gác chỉ dừng mỗi phòng vài giây, ngó quanh rồi đi tiếp.
func _start(c: Clerk, instant: bool) -> void:
	super(c, instant)
	if str(c.st.get("job", "")) == "tuan":
		c.stay = _rng.randf_range(4.0, 8.0)


func _snap(c: Clerk) -> void:
	if not c.row.has("bed"):
		super(c)
		return
	_lie(c)


func _lie(c: Clerk) -> void:
	_release(c)
	_hide_tools(c)
	c.state = "ngu"
	c.kind = "sitter"
	c.pose.weight = 0.0
	var b: Dictionary = c.row["bed"]
	c.global_position = xf * (b["lie"] as Vector3)
	c.rotation.y = xf.basis.get_euler().y + float(b["yaw"])
	c.human.lie_down(0.0)
	c.set_meta("wake", 0.0)
	_quilt(c, true)


## Chăn phủ trên người đang nằm: mặt vải gồ theo thân, rủ hai bên.
func _quilt(c: Clerk, on: bool) -> void:
	var q: MeshInstance3D = _quilts.get(c)
	if q == null:
		if not on:
			return
		q = MeshInstance3D.new()
		q.mesh = _quilt_mesh()
		q.material_override = HouseKit.tex("rough_linen", 0.6, [Color(0.62, 0.34, 0.24), Color(0.46, 0.52, 0.60), Color(0.55, 0.52, 0.34)][_quilts.size() % 3], true)
		q.layers = 1 | HouseKit.LAYER
		q.visibility_range_end = 24.0
		add_child(q)
		_quilts[c] = q
	q.visible = on
	if on:
		q.global_transform = Transform3D(Basis(Vector3.UP, c.rotation.y), c.global_position)
		q.scale = Vector3(1, 1, 1) * (0.72 if c.row.get("kid", false) else 1.0)


static var _qm: ArrayMesh


static func _quilt_mesh() -> ArrayMesh:
	if _qm != null:
		return _qm
	var g := TownProps.Geo.new()
	var rows := 16
	var cols := 14
	var at := func(i: int, j: int) -> Vector3:
		var v := i / float(rows)                       # 0 = ngực, 1 = bàn chân
		var u := j / float(cols) * 2.0 - 1.0
		var body := lerpf(0.215, 0.13, smoothstep(0.0, 0.55, v)) + 0.055 * smoothstep(0.86, 0.95, v)
		var legs := 1.0 - 0.16 * smoothstep(0.35, 0.6, v) * exp(-pow(u * 7.0, 2.0))
		var side := pow(maxf(0.0, 1.0 - pow(absf(u) / 0.86, 3.2)), 0.6) if absf(u) < 0.86 else 0.0
		var wr := 0.010 * sin(v * 21.0 + u * 6.0) + 0.007 * sin(u * 17.0 - v * 9.0)
		return Vector3(u * 0.37, -0.075 + (body + 0.075) * side * legs + wr * (0.3 + side), lerpf(-0.36, 1.02, v))
	var nrm := func(i: int, j: int) -> Vector3:
		var dx: Vector3 = at.call(i, mini(j + 1, cols)) - at.call(i, maxi(j - 1, 0))
		var dz: Vector3 = at.call(mini(i + 1, rows), j) - at.call(maxi(i - 1, 0), j)
		return dz.cross(dx).normalized()
	for i in rows:
		for j in cols:
			var a: Vector3 = at.call(i, j)
			var b: Vector3 = at.call(i, j + 1)
			var c: Vector3 = at.call(i + 1, j + 1)
			var d: Vector3 = at.call(i + 1, j)
			g.quad(a, b, c, d, nrm.call(i, j), nrm.call(i, j + 1), nrm.call(i + 1, j + 1), nrm.call(i + 1, j), Vector2(a.x, a.z) * 0.5, Vector2(b.x, b.z) * 0.5, Vector2(c.x, c.z) * 0.5, Vector2(d.x, d.z) * 0.5)
	var bt := GeoKit.Batch.new()
	TownProps.put(bt, HallKit.mt("linen"), g.arr(), Transform3D())
	_qm = bt.commit()
	return _qm


func any_awake() -> bool:
	for c_v: Variant in people:
		if is_instance_valid(c_v) and (c_v as Clerk).state != "ngu":
			return true
	return false


func ground_y(gx: float, gz: float) -> float:
	var l := inv * Vector3(gx, xf.origin.y, gz)
	if fl > 0 or absf(l.x) < kit.room.size.x * 0.5 + 0.1 and absf(l.z) < kit.room.size.y * 0.5 + 0.1:
		return xf.origin.y
	# Ra ngoài cửa: bậc đá rồi mặt đất.
	return (halls as Burglary).floor_at(Vector3(gx, xf.origin.y, gz), isl.global_position.y + isl.height_local(gx - isl.global_position.x, gz - isl.global_position.z))


# ---------- Ngủ, thức ----------

## Nghe tiếng động (bán kính r). Đủ to hoặc đủ lâu thì dậy.
func hear(p: Vector3, r: float, k: float) -> void:
	for c_v: Variant in people:
		var c := c_v as Clerk
		if not is_instance_valid(c) or c.dead:
			continue
		var d := c.global_position.distance_to(p) + (3.0 if absf(c.global_position.y - p.y) > 1.8 else 0.0)
		if d > r:
			continue
		c.set_meta("src", p)
		if c.state == "ngu":
			c.set_meta("wake", float(c.get_meta("wake")) + k * clampf(1.6 - d / r, 0.4, 1.4))
		elif c.flee_t <= 0.0:
			c.set_meta("look", 3.5)


func _step(c0: Citizen, delta: float, ch: Node3D, on_land: bool) -> void:
	var c := c0 as Clerk
	if c.ko_t <= 0.0 and c.hit_t <= 0.0:
		if not deaf and ch != null and bool(ch.get("active")) and ch.get("ship") == null:
			var r := float(ch.call("noise"))
			var d := c.global_position.distance_to(ch.global_position) + (4.0 if absf(c.global_position.y - ch.global_position.y) > 1.8 else 0.0)
			if r > 0.0 and d < r * 1.15 and (halls as Burglary).here == home:
				if c.state == "ngu":
					c.set_meta("wake", float(c.get_meta("wake")) + delta * clampf(1.25 - d / r, 0.1, 1.0) * (r / 9.0))
				elif d < r * 0.8:
					c.set_meta("look", 1.5)
				c.set_meta("src", ch.global_position)
		match c.state:
			"ngu":
				_sleep_step(c, delta)
				return
			"day":
				_rise_step(c, delta)
				return
			"nghe":
				_listen_step(c, delta)
				return
			"nam":
				_bed_step(c, delta)
				return
		# Đang thức mà nghe động: ngừng tay ngoái nhìn.
		var lk := float(c.get_meta("look", 0.0))
		if lk > 0.0 and c.flee_t <= 0.0:
			c.set_meta("look", lk - delta)
			if not _seated(c.st) and c.state != "vao" and c.state != "ra":
				_face_to(c, (c.get_meta("src") as Vector3) - c.global_position, delta, 5.0)
				c.human.play(Human.A_IDLE, 0.3)
				_relax(c, delta)
				return
			var dl := c.global_transform.affine_inverse() * (c.get_meta("src") as Vector3)
			c.pose.look = clampf(atan2(dl.x, dl.z), -1.1, 1.1)
	super(c0, delta, ch, on_land)


func _sleep_step(c: Clerk, delta: float) -> void:
	var w := maxf(0.0, float(c.get_meta("wake")) - delta * 0.035)
	c.set_meta("wake", w)
	c.human.anim.active = false
	# Hơi thở: chăn phập phồng rất nhẹ.
	var q: MeshInstance3D = _quilts.get(c)
	if q != null:
		q.scale.y = (0.72 if c.row.get("kid", false) else 1.0) * (1.0 + 0.035 * sin(c.t * 1.5))
	c.t += delta
	if w > 0.45:
		(halls as Burglary)._mark(c, w)
	if w >= 1.0:
		_wake(c)


func _wake(c: Clerk) -> void:
	if c.state != "ngu":
		return
	c.state = "day"
	c.k = 0.0
	c.human.anim.active = true
	c.a_pos = c.global_position
	c.a_yaw = c.rotation.y
	_quilt(c, false)
	(halls as Burglary).log_.append(["thuc", fl])
	var full := c.human.anim.get_animation(Human.A_LIE).length
	c.human.restart(Human.A_LIE, 0.0, full / 1.7)


## Ngồi dậy, bước xuống cạnh giường.
func _rise_step(c: Clerk, delta: float) -> void:
	c.k += delta
	var to := xf * (c.row["bed"]["stand"] as Vector3)
	var q := smoothstep(0.55, 1.75, c.k)
	var p := c.a_pos.lerp(to, q)
	p.y = lerpf(c.a_pos.y, to.y, smoothstep(0.35, 0.9, q))
	c.global_position = p
	var d := to - c.a_pos
	c.rotation.y = lerp_angle(c.a_yaw, atan2(d.x, d.z), smoothstep(0.3, 1.2, c.k))
	if c.k >= 1.9:
		c.state = "nghe"
		c.stay = TURN_IN
		c.human.play(Human.A_IDLE, 0.3)
	c.kind = "talker"


## Đứng nghe ngóng, quay về phía có tiếng động; yên thì ngủ lại.
func _listen_step(c: Clerk, delta: float) -> void:
	_relax(c, delta)
	c.stay -= delta
	c.human.play(Human.A_IDLE, 0.3)
	var src: Vector3 = c.get_meta("src", c.global_position + Vector3(0, 0, 1))
	var a := atan2(src.x - c.global_position.x, src.z - c.global_position.z) + 0.9 * sin(c.stay * 0.8)
	c.rotation.y = lerp_angle(c.rotation.y, a, 1.0 - exp(-3.0 * delta))
	if c.stay <= 0.0:
		c.state = "nam"
		c.k = 0.0
		c.a_pos = c.global_position
		c.a_yaw = c.rotation.y


func _bed_step(c: Clerk, delta: float) -> void:
	var b: Dictionary = c.row["bed"]
	if c.k == 0.0:
		c.human.lie_down(1.5)
	c.k += delta
	var to := xf * (b["lie"] as Vector3)
	var q := smoothstep(0.1, 1.4, c.k)
	var p := c.a_pos.lerp(to, q)
	p.y = lerpf(c.a_pos.y, to.y, smoothstep(0.0, 0.45, q))
	c.global_position = p
	c.rotation.y = lerp_angle(c.a_yaw, xf.basis.get_euler().y + float(b["yaw"]), q)
	if c.k >= 1.5:
		_lie(c)


# ---------- Bắt gặp trộm ----------

func react(c: Clerk, ch: PlayerCharacter) -> void:
	if c.row.get("guard", false):
		guard_up(c, ch)
		return
	if c.row.get("brave", false) and not c.row.get("kid", false):
		_stand_up_to(c, ch)
		return
	_flee(c, ch.global_position, 14.0)


## Chủ nhà vớ con dao, cây rìu đánh lại: đổi thành Fighter đứng đúng chỗ đó.
func _stand_up_to(c: Clerk, ch: PlayerCharacter) -> Fighter:
	_drop(c)
	_quilt(c, false)
	var pos := Vector3(c.global_position.x, xf.origin.y, c.global_position.z)
	people.erase(c)
	var f := Fighter.spawn(world, world as Node3D, pos, "enemy", c.row["fit"])
	f.rotation.y = c.rotation.y
	f.display_name = "Chủ nhà"
	f.hp = 70.0
	f.max_hp = 70.0
	f.damage = 9.0
	f.loot = 0
	f.has_pistol = false
	f.human.set_arms("riu" if int(c.row["seed"]) % 3 == 0 else "dao", "sung_ngan")
	f.points = [pos]
	f.alert(ch)
	f.set_meta("chu_nha", true)
	(home["owners"] as Array).append(f)
	(halls as Burglary).log_.append(["danh_lai"])
	c.queue_free()
	return f


## Lính trong nhà rút kiếm: đổi thành Fighter tại chỗ, từ đó do ManorWatch quản (tính truy nã khi bị giết, hết chuyện thì về tuần).
func guard_up(c: Clerk, ch: PlayerCharacter) -> Fighter:
	if not people.has(c) or c.dead:
		return null
	_drop(c)
	people.erase(c)
	var f := Fighter.spawn(world, world as Node3D, Vector3(c.global_position.x, xf.origin.y, c.global_position.z), "enemy", c.row["fit"])
	f.rotation.y = c.rotation.y
	f.hp = 110.0
	f.max_hp = 110.0
	f.damage = 15.0
	f.loot = 35
	f.has_pistol = false
	f.human.set_arms(GUARD_BLADE, "sung_truong")
	f.points = [f.global_position]
	f.alert(ch)
	if isl.has_meta("manor_watch"):
		(isl.get_meta("manor_watch") as ManorWatch).take_over(f)
	(halls as Burglary).log_.append(["linh"])
	c.queue_free()
	return f


## Tầng trệt mà lối ra còn thoáng thì chạy ra phố la; không thì vào góc xa.
func _flee(c0: Citizen, src: Vector3, t: float) -> bool:
	var c := c0 as Clerk
	if c.state == "ngu":
		_wake(c)
		return false
	if c.state in ["day", "nghe", "nam"]:
		c.state = "nghi"
		if c.global_position.y > xf.origin.y + 0.1:
			c.global_position = xf * (c.row["bed"]["stand"] as Vector3)
	if c.flee_t > 0.0 or fl > 0:
		return super(c0, src, t)
	var B := halls as Burglary
	var e := B.entry(home, "truoc")
	var door := B._ep(home, e, 0.0, -0.9)
	var me := _lp(c.global_position)
	var ds := Vector2(src.x - door.x, src.z - door.z).length()
	if B.floor_of(home, src) < 0 or ds < 1.8 or ds < me.distance_to(_lp(door)) * 0.7:
		return super(c0, src, t)
	c.flee_t = t
	_drop(c)
	c.way = []
	for p: Vector2 in path(me, _lp(door)):
		c.way.append(_gp(p))
	B.set_entry(home, e, true)
	var ft: Vector2 = e["foot"]
	for q: Vector2 in [Vector2(0.0, 0.2), Vector2(0.0, ft.x + 0.5), Vector2(1.6 if hash(home["id"]) % 2 == 0 else -1.6, ft.x + 3.2)]:
		var g := B._ep(home, e, q.x, q.y)
		g.y = ground_y(g.x, g.z)
		c.way.append(g)
	return true


func hit(c0: Citizen, dmg: float, from: Vector3, kind: String) -> String:
	var c := c0 as Clerk
	if c != null and is_instance_valid(c) and c.row.get("kid", false):
		_flee(c, from, 9.0)
		return ""
	if c != null and is_instance_valid(c) and c.row.get("guard", false):
		var f := guard_up(c, world.get("character"))
		if f != null:
			f.hurt(dmg, world.get("character"), kind)
		return "guard"
	if c != null and is_instance_valid(c):
		_quilt(c, false)
	return super(c0, dmg, from, kind)


func panic(src: Vector3, radius := PANIC_R, gun := false) -> Array:
	for c_v: Variant in people:
		if is_instance_valid(c_v) and (c_v as Clerk).state == "ngu" and (c_v as Node3D).global_position.distance_to(src) < radius * 0.7:
			(c_v as Node).set_meta("src", src)
			_wake(c_v as Clerk)
	return super(src, radius, gun)
