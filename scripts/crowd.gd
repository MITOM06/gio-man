class_name Crowd
extends Node3D
## Đám đông ở một thị trấn cảng: người đi lại theo đường, đứng nói chuyện, mua bán ở chợ,
## ngồi quán và mép cầu tàu, trẻ con chạy, phu khuân hàng, lính tuần.
## - Lính tuần nhận ra người bị truy nã (>= 2 sao) thì hoá thành Fighter đánh người chơi.
## - AB4 (26/12): dân đánh trúng / bắn trúng được (bị thương rồi chạy, hết máu thì ngã chết, xác nằm theo LayBody);
##   truy nã chỉ tăng khi trúng người (scripts/civilians.gd tính). Chém hụt: người đứng sát giật mình né ra.
##   Nổ súng / có người bị chém: dân chạy tán loạn, lát sau người đứng nói chuyện, mua hàng, ngồi quán quay về chỗ cũ;
##   lính tuần nghe súng thì chạy tới xem. Người chết được thay bằng người mới khi người chơi đã đi khỏi một lúc.
## Tự dựng đồ thị đường đi từ dữ liệu thị trấn của Island, bám mặt đất bằng Island.height_local.

const SHOULDER := 0.25          # nửa bề ngang người đi dạo
const NAMES := ["Dân cảng", "Bà bán cá", "Anh thợ rèn", "Cô thợ may", "Lão chài", "Gã phu bến", "Cậu học việc", "Bà hàng xóm"]
const LINES := [
	["Hôm nay biển êm, tàu buôn chắc về sớm."],
	["Đừng có rút kiếm trong cảng, lính tuần không nương tay đâu."],
	["Giá rum ở Bến San Hô rẻ hơn ở đây đấy, nghe nói vậy."],
	["Đêm qua có ánh đèn lạ ngoài khơi. Chắc lại hải tặc."],
	["Tôi chỉ là người bán hàng, đừng hỏi gì nhiều."],
	["Leo lên mái nhà nhìn cả cảng đẹp lắm. Miễn đừng để lính thấy."],
]
const FAR_ANIM := 60.0      # xa hơn: tắt animation, đứng yên
const FAR_HIDE := 150.0     # xa hơn: ẩn hẳn
const PANIC_R := 28.0
const OUTFITS := ["villager", "villager", "sailor", "merchant", "villager", "tavern", "shipwright"]
const FLEE_SPEED := 4.6
const GUARD_LINES := ["Đi đứng cho đàng hoàng, thuyền trưởng.", "Có lệnh truy nã thì liệu mà tránh mặt bọn ta."]
const GUARD_BLADE := "kiem_cong"
const REFILL_MS := 90000    # người chơi đi khỏi và đã chừng này từ lần có người chết: người mới tới thay

var world: Node
var isl: Island
var nodes: Array = []        # Vector3 toàn cục
var links: Array = []        # Array[Array[int]]
var people: Array = []       # Citizen
var guards_fighting: Array = []   # Fighter sinh ra từ lính tuần
var ready_done := false
var life: StreetLife = null      # nếp về nhà, thấy xác, chào hỏi: chỉ đám đông ngoài phố có
var paced := false               # dựng dần (đảo lớn vừa dựng xong lúc tàu tới gần): vài ms mỗi khung
var _pace_t := 0

var _out := Vector2.RIGHT
var _side := Vector2.UP
var _tc := Vector2.ZERO
var _pier_a := 0.0
var _pier_b := 0.0
var _rng := RandomNumberGenerator.new()
var corpses: Array = []      # Citizen đã chết, còn nằm đó
var solids: Array = []       # bàn ghế quán do Crowd dựng (không có va chạm): [tâm toàn cục, bán kính], xác không nằm đè lên
var _missing := 0            # số dân đã chết chưa có người thay
var _lost_guards: Array = [] # lộ trình tuần của những lính đã chết
var _kill_ms := 0
var _counted: Dictionary = {}
var _space: PhysicsDirectSpaceState3D


## Một người dân: Node3D chứa Human; có display_name / role / lines để dùng chung cơ chế nói chuyện NPC.
class Citizen extends Node3D:
	var display_name := "Dân cảng"
	var role := "villager"
	var lines: Array = []
	var look_target: Node3D = null
	var human: Human
	var kind := "walker"
	var path: Array = []           # chỉ số nút còn phải đi
	var at := 0                    # nút hiện tại
	var speed := 1.4
	var wait := 0.0
	var spot := Vector3.ZERO       # chỗ đứng cố định (nói chuyện, mua bán, ngồi)
	var face := Vector3.FORWARD
	var flee_t := 0.0
	var flee_dir := Vector3.ZERO
	var carry: Node3D = null
	var loaded := false
	var talk_t := 0.0
	var patrol: Array = []
	var patrol_i := 0
	var ground_off := 0.0
	var seat_off := 0.0            # ground_off của chỗ ngồi (để ngồi lại sau khi hết hoảng)
	var hp := Civilians.HP
	var dead := false
	var hit_t := 0.0               # vừa trúng đòn: khựng lại rồi mới chạy
	var back := false              # hết hoảng: đang đi về chỗ đứng / ngồi cũ
	var wary := 0.0                # đang dè chừng người cầm kiếm trần (scripts/blade_fear.gd)
	var alarm_t := 0.0             # lính tuần: đang chạy tới chỗ có tiếng súng; dân: đang chạy đi báo lính
	var dead_t := 0.0
	var lay_from := Vector3.ZERO   # đang đổ người vào chỗ nằm (LayBody)
	var lay_yaw := 0.0
	var lay_to: Dictionary = {}
	var lay_k := 0.0
	var rank := randf()            # 0..1: thấp thì chịu khó ở ngoài phố khuya, mưa (scripts/street_life.gd)
	var homing := false            # đang về nhà
	var door: Array = []           # cửa nhà đang về: [điểm trước cửa, nút đường, hướng nhìn vào cửa]
	var eye_t := 0.0               # đứng lại ngoái nhìn eye_at chừng này giây (nghe động, chào hỏi)
	var eye_at := Vector3.INF
	var search_n := 0              # lính: còn lùng mấy ngả quanh chỗ có chuyện


func setup(w: Node, island: Island) -> void:
	world = w
	isl = island
	_rng.seed = hash(str(island.def.get("id", "")) + "crowd")
	_out = island.port_dir.normalized()
	_side = Vector2(-_out.y, _out.x)
	_tc = island.town_center
	var pe := Vector2(island.pier_end.x - island.position.x, island.pier_end.z - island.position.z)
	_pier_b = pe.dot(_out) + 2.0
	_pier_a = island.shore_r - 16.0
	if not island.has_port:
		# Làng trên lục địa (scripts/towns.gd): chỉ đi theo các điểm đi lại của làng, không có cầu tàu.
		_tc = island.walk_center
		_pier_a = 1e9
		_pier_b = -1e9
	_build.call_deferred()


# ---------- Toạ độ ----------

func _g(l2: Vector2) -> Vector3:
	return Vector3(isl.position.x + l2.x, ground_y(isl.position.x + l2.x, isl.position.z + l2.y), isl.position.z + l2.y)


func _on_pier(gx: float, gz: float) -> bool:
	var l := Vector2(gx - isl.position.x, gz - isl.position.z)
	var a := l.dot(_out)
	return a > _pier_a and a < _pier_b and absf(l.dot(_side)) < 2.6


## Cao độ chỗ đứng: mặt đất, hoặc mặt cầu tàu.
func ground_y(gx: float, gz: float) -> float:
	var h := isl.height_local(gx - isl.position.x, gz - isl.position.z)
	if _on_pier(gx, gz):
		return maxf(h, Island.PIER_Y)
	return h


func _free_spot(p: Vector3) -> bool:
	if p.y < 0.6 and not _on_pier(p.x, p.z):
		return false
	# Bắt đầu cao hơn mọi mái nhà: tia sinh ra trong lòng căn nhà ba tầng thì không chạm gì, tưởng là chỗ trống.
	var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 16.0, 0), p - Vector3(0, 0.6, 0), 1))
	if hit.is_empty():
		return true
	return (hit["position"] as Vector3).y < p.y + 0.35


func _clear_line(a: Vector3, b: Vector3) -> bool:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3(0, 1.0, 0), b + Vector3(0, 1.0, 0), 1)).is_empty()


## Đoạn đi dạo phải đủ rộng cho cả người: hai bên vai cũng lọt, không chỉ một tia ở giữa.
func _clear_walk(a: Vector3, b: Vector3) -> bool:
	var s := (b - a).cross(Vector3.UP).normalized() * SHOULDER
	return _clear_line(a, b) and _clear_line(a + s, b + s) and _clear_line(a - s, b - s)


# ---------- Dựng đồ thị đường đi + người ----------

## Hết phần giờ của khung này thì chờ khung sau (chỉ khi dựng dần). Trả false nếu đã rời cảnh: thôi dựng.
func _breathe() -> bool:
	if not paced or Time.get_ticks_usec() - _pace_t < 5000:
		return true
	await get_tree().process_frame
	_pace_t = Time.get_ticks_usec()
	return is_inside_tree()


func _build() -> void:
	# Chờ thân va chạm tĩnh của đảo vào không gian vật lý.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	_pace_t = Time.get_ticks_usec()
	_space = get_world_3d().direct_space_state
	var cand: Array = []
	var tca := _tc.dot(_out)
	# Phố chính: từ chân cầu tàu tới quán rượu, hai bên lề.
	var a := isl.shore_r - 12.0 if isl.has_port else -1e9
	while a > tca - 26.0:
		for lat: float in [-1.8, 1.8, -7.5, 7.5]:
			cand.append(_out * a + _side * lat)
		a -= 4.5
	# Quảng trường.
	for r: float in ([4.5, 9.0] if isl.has_port else []):
		for i in 10:
			var ang := TAU * i / 10.0 + (0.3 if r > 5.0 else 0.0)
			cand.append(_tc + Vector2(cos(ang), sin(ang)) * r)
	# Thủ phủ (lục địa): đại lộ, hai phố vòng qua quán rượu, hai phố ngang (island.gd _build_city).
	if bool(isl.def.get("city", false)):
		var ca := 14.0
		while ca < 236.0:
			var lats: Array = [-2.4, 2.4] if ca > 50.0 else [-9.0, 9.0]
			for lat2: float in lats:
				cand.append(_tc - _out * ca + _side * lat2)
			ca += 5.0
		for sw: float in [-1.0, 1.0]:
			var wa := 12.0
			while wa < 124.0:
				cand.append(_tc - _out * wa + _side * (sw * 64.0))
				wa += 5.0
		for street: float in [130.0, 192.0]:
			var cb := -84.0
			while cb <= 84.0:
				cand.append(_tc - _out * (street + (1.6 if int(cb) % 2 == 0 else -1.6)) + _side * cb)
				cb += 5.0
		for r2: float in [7.0, 11.0]:
			for i2 in 10:
				var ang2 := TAU * i2 / 10.0
				cand.append(_tc - _out * 161.0 + Vector2(cos(ang2), sin(ang2)) * r2)
	# Phố, chợ, sân của thành phố / làng mới (scripts/towns.gd).
	cand.append_array(isl.walk_pts)
	# Cầu tàu.
	var pa := _pier_a + 3.0
	while pa < _pier_b - 3.0:
		cand.append(_out * pa)
		pa += 6.0
	for c: Vector2 in cand:
		if not await _breathe():
			return
		var g := _g(c)
		if _free_spot(g) and isl.clear_at(c, SHOULDER):
			var dup := false
			for n: Vector3 in nodes:
				if n.distance_to(g) < 1.5:
					dup = true
					break
			if not dup:
				nodes.append(g)
	links.resize(nodes.size())
	for i in nodes.size():
		links[i] = []
	for i in nodes.size():
		if not await _breathe():
			return
		for j in range(i + 1, nodes.size()):
			var d: float = (nodes[i] as Vector3).distance_to(nodes[j])
			if d < 10.5 and absf((nodes[i] as Vector3).y - (nodes[j] as Vector3).y) < 1.6 and _clear_walk(nodes[i], nodes[j]):
				(links[i] as Array).append(j)
				(links[j] as Array).append(i)
	# Bỏ các nút lẻ loi.
	if nodes.size() < 6:
		return
	await _spawn_people()
	life = StreetLife.new(self)
	ready_done = is_inside_tree()


func _new_citizen(outfit: String, kind: String, pos: Vector3, scale_k := 1.0) -> Citizen:
	var c := Citizen.new()
	c.kind = kind
	c.human = Human.create(outfit, _rng.randi() & 0xffff)
	c.human.scale = Vector3.ONE * scale_k
	c.add_child(c.human)
	add_child(c)
	c.global_position = pos
	c.rotation.y = _rng.randf() * TAU
	c.human.play(Human.A_IDLE, 0.0)
	c.human.anim.seek(_rng.randf() * 2.0)
	c.look_target = world.get("character")
	people.append(c)
	return c


func _rand_node(connected := true) -> int:
	for t in 20:
		var i := _rng.randi() % nodes.size()
		if not connected or not (links[i] as Array).is_empty():
			return i
	return 0


func _nearest_node(p: Vector3) -> int:
	var best := 0
	var bd := 1e9
	for i in nodes.size():
		var d := (nodes[i] as Vector3).distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	return best


## Đường ngắn nhất (BFS) giữa hai nút.
func _route(from: int, to: int) -> Array:
	if from == to:
		return []
	var prev := {from: -1}
	var q: Array = [from]
	while not q.is_empty():
		var u: int = q.pop_front()
		if u == to:
			break
		for v: int in links[u]:
			if not prev.has(v):
				prev[v] = u
				q.append(v)
	if not prev.has(to):
		return []
	var out: Array = []
	var cur := to
	while cur != from:
		out.push_front(cur)
		cur = prev[cur]
	return out


func _random_walk(c: Citizen, hops: int) -> void:
	c.path = []
	var cur := c.at
	var last := -1
	for k in hops:
		var nb: Array = (links[cur] as Array).duplicate()
		if nb.is_empty():
			break
		if nb.size() > 1:
			nb.erase(last)
		var nx: int = nb[_rng.randi() % nb.size()]
		c.path.append(nx)
		last = cur
		cur = nx


func _spawn_people() -> void:
	var talkable := 0
	var outfits := OUTFITS
	# Người đi dạo (thủ phủ đông gấp đôi).
	var village := not isl.has_port
	var walkers := 11
	if bool(isl.def.get("city", false)) or isl.walk_pts.size() > 120:
		walkers = 20
	elif village:
		walkers = 8
	for i in walkers:
		if not await _breathe():
			return
		var n := _rand_node()
		var c := _new_citizen(outfits[_rng.randi() % outfits.size()], "walker", nodes[n])
		c.at = n
		c.speed = _rng.randf_range(1.2, 1.6)
		c.wait = _rng.randf() * 4.0
		if talkable < 4:
			talkable += 1
			c.display_name = NAMES[_rng.randi() % NAMES.size()]
			c.lines = LINES[_rng.randi() % LINES.size()]
			isl.npcs.append(c)
	# Nhóm đứng nói chuyện ở quảng trường / phố.
	for gi in (1 if village else 2):
		var centre: Vector3 = _g(_tc + _side * (5.0 if gi == 0 else -5.0) - _out * (9.0 + gi * 4.0))
		if not _free_spot(centre):
			centre = nodes[_rand_node()]
		var n_in := 2 + _rng.randi() % 2
		for k in n_in:
			var ang := TAU * k / n_in + _rng.randf() * 0.4
			var p := centre + Vector3(cos(ang), 0, sin(ang)) * 0.9
			p.y = ground_y(p.x, p.z)
			var c2 := _new_citizen(outfits[_rng.randi() % outfits.size()], "talker", p)
			c2.spot = p
			c2.face = (centre - p) * Vector3(1, 0, 1)
			c2.talk_t = _rng.randf() * 5.0
	if village:
		# Làng: thêm trẻ con chạy chơi, không có chợ / cầu tàu / quán / phu / lính tuần.
		for i2 in 3:
			var n5 := _rand_node()
			var kid := _new_citizen("tre_em", "kid", nodes[n5], 0.64)
			kid.at = n5
			kid.speed = 3.3
		return
	if not await _breathe():
		return
	# Khách ở chợ: đứng trước các sạp.
	for st: Vector2 in [_tc + _out * 0.5 + _side * 4.8, _tc - _out * 5.0 - _side * 4.8, _tc + _out * 6.0 - _side * 4.8]:
		var p2 := _g(st)
		if not _free_spot(p2):
			continue
		var c3 := _new_citizen("villager", "buyer", p2)
		c3.spot = p2
		var stall := _g(st + (_side if st.dot(_side) - _tc.dot(_side) > 0.0 else -_side) * 1.7)
		c3.face = (stall - p2) * Vector3(1, 0, 1)
	# Người ngồi mép cầu tàu, chân thả xuống nước.
	for sx: float in [-1.0, 1.0]:
		var along := _pier_b - 7.0 - (3.0 if sx > 0.0 else 9.0)
		var l2 := _out * along + _side * (2.25 * sx)
		var p3 := Vector3(isl.position.x + l2.x, Island.PIER_Y - 0.48, isl.position.z + l2.y)
		var c4 := _new_citizen("sailor" if sx > 0.0 else "villager", "sitter", p3)
		c4.spot = p3
		c4.face = Vector3(_side.x, 0, _side.y) * sx
		c4.ground_off = -0.48
		c4.seat_off = -0.48
	if not await _breathe():
		return
	# Quán rượu ngoài trời: bàn + ghế dài, người ngồi uống.
	_tavern_terrace()
	if not await _breathe():
		return
	# Trẻ con.
	for i in 3:
		var n4 := _rand_node()
		var k := _new_citizen("tre_em", "kid", nodes[n4], 0.64)
		k.at = n4
		k.speed = 3.3
	# Phu khuân vác: từ cầu tàu vào kho.
	var pier_n := _nearest_node(_g(_out * (_pier_b - 6.0)))
	var store_n := _nearest_node(_g(_tc + _out * 22.0 - _side * 8.0))
	if pier_n != store_n and not _route(pier_n, store_n).is_empty():
		for i in 2:
			var c5 := _new_citizen("sailor", "porter", nodes[pier_n if i == 0 else store_n])
			c5.at = pier_n if i == 0 else store_n
			c5.patrol = [pier_n, store_n]
			c5.patrol_i = 1 if i == 0 else 0
			c5.loaded = i == 0
			c5.speed = 1.15
			var crate := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.55, 0.42, 0.42)
			crate.mesh = bm
			crate.material_override = Human.flat(Color(0.45, 0.32, 0.18), 0.9)
			crate.position = Vector3(0, 1.15, 0.36)
			c5.human.add_child(crate)
			c5.carry = crate
	# Lính tuần: đi vòng từ chân cầu tàu qua quảng trường tới quán rượu.
	var route_pts := [_g(_out * (isl.shore_r - 12.0)), _g(_tc + _out * 6.0), _g(_tc - _side * 6.0), _g(_tc - _out * 20.0), _g(_tc + _side * 6.0)]
	var route: Array = []
	for rp: Vector3 in route_pts:
		var ni := _nearest_node(rp)
		if route.is_empty() or route[route.size() - 1] != ni:
			route.append(ni)
	for i in 3:
		var start: int = route[(i * 2) % route.size()]
		# Nút đường có khi sát cột đèn: đứng lệch ra một chút, không thì vai lún vào cột.
		var stand: Vector3 = nodes[start]
		var off := isl.obstacle_push(stand.x, stand.z, 0.25)
		var gd := _new_citizen(HumanOutfit.linh_o(isl), "guard", stand + Vector3(off.x, 0.0, off.y))
		gd.at = start
		gd.role = "guard"
		gd.display_name = "Lính tuần"
		gd.lines = GUARD_LINES
		gd.patrol = route
		gd.patrol_i = (i * 2 + 1) % route.size()
		gd.speed = 1.25
		_arm_guard(gd)
		isl.npcs.append(gd)


func _tavern_terrace() -> void:
	var base := _tc - _out * 25.0 + _side * 5.5
	var g := _g(base)
	if not _free_spot(g) or not _free_spot(_g(base + _side * 1.6)) or not _free_spot(_g(base - _side * 1.6)):
		base = _tc - _out * 25.0 - _side * 5.5
		g = _g(base)
		if not _free_spot(g):
			return
	solids.append([g, 1.45])
	var wood := Human.flat(Color(0.40, 0.27, 0.15), 0.9)
	var yaw := atan2(_out.x, _out.y)
	var table := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.0, 0.08, 1.8)
	table.mesh = tm
	table.material_override = wood
	add_child(table)
	table.global_position = g + Vector3(0, 0.78, 0)
	table.rotation.y = yaw
	var leg := BoxMesh.new()
	leg.size = Vector3(0.1, 0.78, 0.1)
	for lx: float in [-0.4, 0.4]:
		for lz: float in [-0.8, 0.8]:
			var lm := MeshInstance3D.new()
			lm.mesh = leg
			lm.material_override = wood
			table.add_child(lm)
			lm.position = Vector3(lx, -0.39, lz)
	var mug := CylinderMesh.new()
	mug.top_radius = 0.06
	mug.bottom_radius = 0.06
	mug.height = 0.14
	for mz: float in [-0.5, 0.1, 0.55]:
		var mm := MeshInstance3D.new()
		mm.mesh = mug
		mm.material_override = Human.flat(Color(0.55, 0.42, 0.28), 0.6)
		table.add_child(mm)
		mm.position = Vector3(0.18 * signf(mz + 0.01), 0.11, mz)
	var bench := BoxMesh.new()
	bench.size = Vector3(0.36, 0.08, 1.8)
	var sx_dir := Vector3(_side.x, 0, _side.y)
	for s: float in [-1.0, 1.0]:
		var b := MeshInstance3D.new()
		b.mesh = bench
		b.material_override = wood
		add_child(b)
		var bp := g + sx_dir * (0.85 * s)
		bp.y = ground_y(bp.x, bp.z)
		b.global_position = bp + Vector3(0, 0.45, 0)
		b.rotation.y = yaw
		for lz2: float in [-0.75, 0.75]:
			var lm2 := MeshInstance3D.new()
			var lb := BoxMesh.new()
			lb.size = Vector3(0.08, 0.45, 0.08)
			lm2.mesh = lb
			lm2.material_override = wood
			b.add_child(lm2)
			lm2.position = Vector3(0, -0.225, lz2)
		# Hai người mỗi ghế, quay mặt vào bàn.
		for k in 2:
			var along := Vector3(_out.x, 0, _out.y) * (-0.45 + 0.9 * k)
			var sp := bp + along + sx_dir * (0.12 * s)
			var c := _new_citizen("sailor" if (k + int(s > 0.0)) % 2 == 0 else "pirate", "sitter", sp)
			c.spot = sp
			c.face = -sx_dir * s
			c.talk_t = _rng.randf() * 4.0


# ---------- Mỗi khung hình ----------

func _process(delta: float) -> void:
	if not ready_done:
		return
	var ch: Node3D = world.get("character")
	var focus: Vector3 = world.call("focus_position")
	var on_land: bool = ch != null and bool(ch.get("active")) and ch.get("ship") == null
	var tc_g := _g(_tc)
	var near_town := Vector2(focus.x - tc_g.x, focus.z - tc_g.z).length() < 220.0
	if not near_town:
		# Ở xa: ẩn hết cho nhẹ máy.
		if visible:
			visible = false
			_clear_corpses()
			if life != null:
				life.away()
		if (_missing > 0 or not _lost_guards.is_empty()) and Time.get_ticks_msec() - _kill_ms > REFILL_MS:
			_repopulate()
		return
	visible = true
	if life != null:
		life.tick(delta, ch, on_land)
	_watch_player(ch, on_land, tc_g)
	_bare = on_land and BladeFear.bare(ch)
	for c_v in people:
		if not is_instance_valid(c_v):
			continue
		var c: Citizen = c_v
		var d := c.global_position.distance_to(focus)
		if d > FAR_HIDE:
			c.visible = false
			continue
		c.visible = true
		# Người đang chạy / vừa trúng đòn thì ở xa vẫn cử động (bị bắn từ xa, chạy ra xa rồi còn phải quay về).
		var animate := d < FAR_ANIM or c.flee_t > 0.0 or c.hit_t > 0.0 or c.back
		c.human.anim.active = animate
		if not animate:
			continue
		_step(c, delta, ch, on_land)
	_update_corpses(delta)
	_update_guards(delta, ch, on_land)


var _bare := false             # người chơi đang cầm kiếm trần trên bờ


func _face_to(c: Citizen, dir: Vector3, delta: float, rate := 8.0) -> void:
	if dir.length() > 0.01:
		c.rotation.y = lerp_angle(c.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-rate * delta))


## Đi về phía đích; trả true khi tới nơi.
func _walk_to(c: Citizen, target: Vector3, spd: float, delta: float, ch: Node3D, on_land: bool) -> bool:
	var to := target - c.global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.35:
		return true
	var dir := to / dist
	# Né người chơi: lách sang bên khi người chơi chắn đường.
	if on_land and ch != null:
		var tp := ch.global_position - c.global_position
		tp.y = 0.0
		if tp.length() < 1.6 and tp.normalized().dot(dir) > 0.3:
			var side := Vector3(-dir.z, 0, dir.x)
			if side.dot(tp) > 0.0:
				side = -side
			dir = (dir * 0.4 + side).normalized()
	var np := c.global_position + dir * minf(spd * delta, dist)
	# Lính tuần đi đường dài qua phố: chạm cột, thùng thì lách ra, không để vai lún vào. (Dân thường có đích là
	# ghế ngồi nằm trong khối, đẩy ra là đi mãi không tới.)
	if c.role == "guard":
		var push := isl.obstacle_push(np.x, np.z, 0.25)
		np.x += push.x
		np.z += push.y
	np.y = ground_y(np.x, np.z) + c.ground_off
	c.global_position = np
	_face_to(c, dir, delta)
	return false


func _step(c: Citizen, delta: float, ch: Node3D, on_land: bool) -> void:
	if c.hp < Civilians.HP:
		c.hp = minf(Civilians.HP, c.hp + Civilians.HEAL * delta)
		c.human.set_wounds(1.0 - c.hp / Civilians.HP)
	if c.hit_t > 0.0:
		c.hit_t -= delta       # vừa trúng đòn: khựng lại ôm vết thương rồi mới chạy
		return
	# Đang chạy trốn.
	if c.flee_t > 0.0:
		c.flee_t -= delta
		var np := c.global_position + c.flee_dir * FLEE_SPEED * delta
		var gy := ground_y(np.x, np.z)
		var walled := not _clear_line(c.global_position, c.global_position + c.flee_dir * 0.9)
		if not walled and (gy > 0.5 or _on_pier(np.x, np.z)):
			np.y = gy
			c.global_position = np
		else:
			c.flee_dir = c.flee_dir.rotated(Vector3.UP, 1.2)
		_face_to(c, c.flee_dir, delta, 12.0)
		c.human.gait(Human.A_SPRINT, FLEE_SPEED)
		if c.carry != null:
			c.carry.visible = false
		if c.flee_t <= 0.0:
			c.at = _nearest_node(c.global_position)
			c.path = []
			c.wait = _rng.randf_range(2.0, 5.0)
			if c.kind in ["talker", "buyer", "sitter"]:
				# Hết hoảng: đứng thở một lúc rồi đi về chỗ cũ.
				c.path = _route(c.at, _nearest_node(c.spot))
				c.back = true
		return
	if c.eye_t > 0.0:
		c.eye_t -= delta
		if c.eye_at != Vector3.INF:
			_face_to(c, (c.eye_at - c.global_position) * Vector3(1, 0, 1), delta, 7.0)
			if c.human._cur != Human.A_TALK:
				c.human.play(Human.A_IDLE, 0.2)
		return
	if c.homing and life != null:
		life.go(c, delta, ch, on_land)
		return
	if c.back:
		_step_back(c, delta, ch, on_land)
		return
	if (_bare or c.wary > 0.0) and ch != null and BladeFear.step(self, c, delta, ch, _bare):
		return
	match c.kind:
		"walker", "kid":
			if c.wait > 0.0:
				c.wait -= delta
				c.human.play(Human.A_IDLE if c.kind == "walker" else Human.A_IDLE)
				return
			if c.path.is_empty():
				_random_walk(c, _rng.randi_range(3, 7) if c.kind == "walker" else _rng.randi_range(2, 4))
				if c.path.is_empty():
					c.wait = 3.0
					return
			var nx: int = c.path[0]
			# AQ2: người nhận ra kẻ có tiền thưởng chạy đi báo lính (scripts/bounty.gd).
			var rush := 2.5 if c.alarm_t > 0.0 else 1.0
			c.alarm_t = maxf(0.0, c.alarm_t - delta)
			if _walk_to(c, nodes[nx], c.speed * rush, delta, ch, on_land):
				c.at = nx
				c.path.pop_front()
				if c.path.is_empty():
					c.wait = _rng.randf_range(1.5, 6.0) if c.kind == "walker" else _rng.randf_range(0.3, 1.5)
			c.human.gait(Human.A_WALK if c.kind == "walker" and rush == 1.0 else Human.A_JOG, c.speed * rush, 0.2)
		"talker", "buyer":
			c.global_position = c.spot
			_face_to(c, c.face, delta, 4.0)
			c.talk_t -= delta
			if c.talk_t <= 0.0:
				c.talk_t = _rng.randf_range(3.0, 7.0)
				var pick := _rng.randi() % 3
				if c.kind == "buyer":
					c.human.restart(Human.A_INTERACT if pick == 0 else Human.A_IDLE, 0.25)
				else:
					c.human.play([Human.A_TALK, "u2/Idle_FoldArms", Human.A_IDLE][pick], 0.3)
		"sitter":
			c.global_position = c.spot
			_face_to(c, c.face, delta, 6.0)
			c.talk_t -= delta
			if c.talk_t <= 0.0:
				c.talk_t = _rng.randf_range(4.0, 9.0)
				c.human.play(Human.A_SIT if _rng.randf() < 0.5 else "Sitting_Talking", 0.4)
		"porter":
			if c.wait > 0.0:
				c.wait -= delta
				c.human.play(Human.A_PICKUP if c.wait > 0.4 else Human.A_IDLE, 0.15)
				return
			if c.path.is_empty():
				var goal: int = c.patrol[c.patrol_i]
				c.path = _route(c.at, goal)
				if c.path.is_empty():
					c.patrol_i = (c.patrol_i + 1) % c.patrol.size()
					c.loaded = not c.loaded
					c.wait = 1.2
					return
			var nx2: int = c.path[0]
			if _walk_to(c, nodes[nx2], c.speed, delta, ch, on_land):
				c.at = nx2
				c.path.pop_front()
			c.carry.visible = c.loaded
			c.human.gait("u2/Walk_Carry" if c.loaded else Human.A_WALK, c.speed, 0.2)
		"guard":
			c.alarm_t = maxf(0.0, c.alarm_t - delta)
			if c.wait > 0.0:
				c.wait -= delta
				c.human.play(Human.A_IDLE, 0.2)
				return
			if c.path.is_empty() and c.search_n > 0:
				# Tới nơi rồi: lùng thêm vài ngả quanh đó, chưa về tuyến tuần ngay.
				c.search_n -= 1
				_random_walk(c, 2)
				c.alarm_t = 6.0
			if c.path.is_empty():
				c.alarm_t = 0.0
				var goal2: int = c.patrol[c.patrol_i]
				c.path = _route(c.at, goal2)
				c.patrol_i = (c.patrol_i + 1) % c.patrol.size()
				if c.path.is_empty():
					c.wait = 2.0
					return
			var nx3: int = c.path[0]
			# Nghe súng: chạy tới chỗ có tiếng nổ, tới nơi đứng ngó rồi đi tuần tiếp.
			var run := 2.6 if c.alarm_t > 0.0 else 1.0
			if _walk_to(c, nodes[nx3], c.speed * run, delta, ch, on_land):
				c.at = nx3
				c.path.pop_front()
				if c.path.is_empty():
					c.wait = _rng.randf_range(1.0, 3.0) if c.search_n <= 0 else _rng.randf_range(1.5, 2.6)
					if c.search_n > 0:
						c.eye_t = c.wait          # đứng ngó sang bên rồi mới đi ngả khác
						c.wait = 0.0
						c.eye_at = c.global_position + Vector3(sin(c.rotation.y + 1.4), 0, cos(c.rotation.y + 1.4)) * 5.0
					c.alarm_t = 0.0
			if c.alarm_t > 0.0:
				c.human.gait(Human.A_JOG, c.speed * run, 0.2)
			else:
				c.human.play("Walk_Formal", 0.2)


# ---------- Hoảng loạn ----------

## Bắt đầu / kéo dài quãng chạy trốn khỏi src. Trả true nếu vừa mới bắt đầu chạy.
func _flee(c: Citizen, src: Vector3, t: float) -> bool:
	var fresh := c.flee_t <= 0.0
	if fresh:
		var to := c.global_position - src
		to.y = 0.0
		c.flee_dir = (to.normalized() if to.length() > 0.1 else Vector3.RIGHT).rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5))
		c.ground_off = 0.0
		c.back = false
		c.homing = false
		c.eye_t = 0.0
	c.flee_t = maxf(c.flee_t, t)
	return fresh


## Dân trong bán kính bỏ chạy khỏi src. gun = tiếng súng: chạy lâu hơn, lính tuần chạy tới xem.
## Trả về những người vừa bắt đầu chạy (để chọn người la lên).
func panic(src: Vector3, radius := PANIC_R, gun := false) -> Array:
	var started: Array = []
	var called := 0
	for c_v in people:
		if not is_instance_valid(c_v):
			continue
		var c: Citizen = c_v
		var dist := Vector2(c.global_position.x - src.x, c.global_position.z - src.z).length()
		if c.kind == "guard":
			if gun and dist < radius + 25.0 and c.alarm_t <= 0.0:
				# Người sau dừng sớm hơn một nút đường, khỏi dồn cả vào một chỗ.
				c.path = _route(c.at, _nearest_node(src))
				c.path.resize(maxi(0, c.path.size() - called))
				called += 1
				c.wait = 0.0
				c.alarm_t = 14.0 if not c.path.is_empty() else 0.0
				c.search_n = 2 + called % 2
			continue
		if dist > radius:
			continue
		if _flee(c, src, _rng.randf_range(8.0, 12.0) if gun else _rng.randf_range(5.0, 8.0)):
			started.append(c)
	return started


## Chuông báo động ngoài phố (scripts/street.gd): lính tuần trong bán kính chạy tới xem. Trả về số lính.
func call_guards(src: Vector3, radius: float) -> int:
	var called := 0
	for c_v in people:
		if not is_instance_valid(c_v) or (c_v as Citizen).kind != "guard":
			continue
		var c: Citizen = c_v
		if c.alarm_t > 0.0 or c.global_position.distance_to(src) > radius:
			continue
		c.path = _route(c.at, _nearest_node(src))
		c.path.resize(maxi(0, c.path.size() - called))
		if c.path.is_empty():
			continue
		called += 1
		c.wait = 0.0
		c.alarm_t = 22.0
		c.search_n = 2
	return called


## Có lính tuần nào đang nhìn thấy chỗ p trong tầm reach không.
func guard_sees(p: Vector3, reach: float) -> bool:
	for c_v in people:
		if not is_instance_valid(c_v) or (c_v as Citizen).kind != "guard":
			continue
		var c: Citizen = c_v
		var to := p - c.global_position
		to.y = 0.0
		if to.length() < reach and Vector3(sin(c.rotation.y), 0, cos(c.rotation.y)).dot(to.normalized()) > 0.1 \
				and bool(world.call("line_clear", c.global_position + Vector3(0, 1.6, 0), p + Vector3(0, 1.2, 0))):
			return true
	return false


## Kiếm vung sát người mà không trúng: giật mình né ra vài bước, rồi thôi.
func startle(c: Citizen, src: Vector3) -> void:
	if is_instance_valid(c) and not c.dead and c.kind != "guard":
		_flee(c, src, _rng.randf_range(1.2, 2.0))


## Người đứng nói chuyện / mua hàng / ngồi quán đi về chỗ cũ sau khi hết hoảng. Không có đường về thì đi lang thang.
func _step_back(c: Citizen, delta: float, ch: Node3D, on_land: bool) -> void:
	if c.wait > 0.0:
		c.wait -= delta
		c.human.play(Human.A_IDLE, 0.25)
		return
	c.human.gait(Human.A_WALK, c.speed, 0.2)
	if not c.path.is_empty():
		var nx: int = c.path[0]
		if _walk_to(c, nodes[nx], c.speed, delta, ch, on_land):
			c.at = nx
			c.path.pop_front()
		return
	var home := Vector3(c.spot.x, ground_y(c.spot.x, c.spot.z), c.spot.z)
	var d := Vector2(home.x - c.global_position.x, home.z - c.global_position.z).length()
	if d > 0.4 and (d > 16.0 or not _clear_line(c.global_position, home)):
		c.back = false
		c.kind = "walker"
		c.wait = 1.0
		return
	if _walk_to(c, home, c.speed, delta, ch, on_land):
		c.back = false
		c.ground_off = c.seat_off
		c.talk_t = 0.0


func _watch_player(ch: Node3D, on_land: bool, tc_g: Vector3) -> void:
	if ch == null or not on_land or not bool(ch.get("alive")):
		return
	var p := ch.global_position
	var in_town := Vector2(p.x - tc_g.x, p.z - tc_g.z).length() < Island.TOWN_R + 20.0 or _on_pier(p.x, p.z)
	if not in_town:
		return
	# Đang đấu kiếm với lính tuần giữa phố: dân quanh đó chạy. Chĩa súng: người đứng gần lánh ra.
	# (Vung kiếm không trúng ai, nổ súng không trúng ai thì không tính truy nã: scripts/civilians.gd.)
	var fighting := false
	for f_v in guards_fighting:
		if is_instance_valid(f_v) and (f_v as Fighter).alive and (f_v as Fighter).state == "combat":
			fighting = true
			break
	if fighting:
		panic(p)
	elif bool(ch.get("aiming")):
		panic(p, 12.0)


# ---------- Trúng đòn, xác ----------

## Người chơi đánh / bắn trúng một người (scripts/civilians.gd gọi, tính truy nã theo kết quả).
## Trả "hurt" | "dead" | "guard" (lính tuần: rút kiếm đánh trả) | "" (trẻ con: không bị thương).
func hit(c: Citizen, dmg: float, from: Vector3, kind: String) -> String:
	if not is_instance_valid(c) or c.dead or not people.has(c):
		return ""
	var ch: Node3D = world.get("character")
	if c.kind == "guard":
		var pos := c.global_position
		var f := _turn_hostile(c, ch)
		for o_v in people.duplicate():
			if is_instance_valid(o_v) and (o_v as Citizen).kind == "guard" and (o_v as Citizen).global_position.distance_to(pos) < 40.0:
				_turn_hostile(o_v as Citizen, ch)
		if f != null:
			f.hurt(dmg, ch, kind)
		return "guard"
	if c.kind == "kid":
		_flee(c, from, _rng.randf_range(6.0, 9.0))
		return ""
	c.hp -= dmg
	var at := c.global_position + Vector3(0, 1.2 * c.human.scale.y, 0)
	var dir := c.global_position - from
	dir.y = 0.0
	FX.blood(world, at, dir)
	if kind == "sword":
		FX.impact(world, at - dir.normalized() * 0.3, -dir)
	c.human.anim.active = true
	c.human.set_wounds(1.0 - maxf(c.hp, 0.0) / Civilians.HP)
	if c.hp <= 0.0:
		_kill(c, from)
		return "dead"
	Sfx.play("hurt", c.global_position, -2.0, Civilians.voice_pitch(c))
	c.hit_t = 0.45
	c.human.restart(Human.A_HIT, 0.05)
	c.flee_t = 0.0
	_flee(c, from, _rng.randf_range(10.0, 14.0))
	return "hurt"


func _kill(c: Citizen, from: Vector3) -> void:
	c.dead = true
	c.flee_t = 0.0
	c.hit_t = 0.0
	c.back = false
	people.erase(c)
	isl.npcs.erase(c)
	corpses.append(c)
	_missing += 1
	_kill_ms = Time.get_ticks_msec()
	if c.carry != null:
		c.carry.visible = false
	var to := from - c.global_position
	to.y = 0.0
	if to.length() > 0.2:
		c.rotation.y = atan2(to.x, to.z)      # quay mặt về phía đòn, ngã ngửa ra sau
	# Chỗ nằm: mặt đất / mặt cầu tàu ngay dưới chân (người đang ngồi thả chân thì kéo lên mặt cầu).
	var pos := c.global_position
	pos.y = ground_y(pos.x, pos.z)
	c.ground_off = 0.0
	var r := Civilians.lay(world, c, isl, self, pos, c.rotation.y, LayBody.DEAD)
	c.set_meta("lay", r.pts)
	c.lay_from = c.global_position
	c.lay_yaw = c.rotation.y
	c.lay_to = r
	c.lay_k = 0.0
	c.visible = true
	c.human.restart(Human.A_DEATH, 0.1, 1.3)
	Sfx.play("death", c.global_position, -3.0, Civilians.voice_pitch(c))
	Civilians.lying.append(c)


func _update_corpses(delta: float) -> void:
	for c_v in corpses.duplicate():
		var c: Citizen = c_v
		if not c.lay_to.is_empty():
			c.lay_k = minf(1.0, c.lay_k + delta / Fighter.LAY_T)
			c.global_position = c.lay_from.lerp(c.lay_to.pos, c.lay_k)
			c.rotation.y = lerp_angle(c.lay_yaw, float(c.lay_to.yaw), c.lay_k)
			if c.lay_k >= 1.0:
				c.lay_to = {}
		c.dead_t += delta
		if c.dead_t > Civilians.BODY_T and (life == null or c.dead_t > Civilians.BODY_T * 6.0 or life.unseen(c.global_position)):      # không biến mất trước mắt
			corpses.erase(c)
			Civilians.lying.erase(c)
			c.queue_free()


func _clear_corpses() -> void:
	for c_v in corpses:
		Civilians.lying.erase(c_v)
		(c_v as Node).queue_free()
	corpses.clear()


## Người chơi đã đi khỏi một lúc: có người mới tới thay dân và lính tuần đã chết.
func _repopulate() -> void:
	for i in _missing:
		var n := _rand_node()
		var c := _new_citizen(OUTFITS[_rng.randi() % OUTFITS.size()], "walker", nodes[n])
		c.at = n
		c.speed = _rng.randf_range(1.2, 1.6)
		c.wait = _rng.randf() * 4.0
	_missing = 0
	var gi := 0
	for patrol: Array in _lost_guards:
		if not patrol.is_empty():
			# Rải dọc tuyến như lúc dựng ban đầu: cùng một nút thì mấy lính trùng khít rồi đi dính chùm.
			var gd := _make_guard(nodes[patrol[(gi * 2) % patrol.size()]], patrol, GUARD_LINES)
			gd.patrol_i = (gi * 2 + 1) % patrol.size()
			gi += 1
	_lost_guards.clear()


# ---------- Lính tuần ----------

func _update_guards(delta: float, ch: Node3D, on_land: bool) -> void:
	# Lính tuần nhận ra người bị truy nã.
	var wanted := Game.wanted_stars() >= 2
	if wanted and on_land and ch != null and bool(ch.get("alive")) and ch.get("hidden") != true:
		var p := ch.global_position
		var halls: Halls = world.get("halls")
		for c_v in people.duplicate():
			if not is_instance_valid(c_v):
				continue
			var c: Citizen = c_v
			if c.kind != "guard":
				continue
			var d := c.global_position.distance_to(p)
			# Lẫn trong đám đông (scripts/lurk.gd): phải tới sát mới nhận ra.
			if d > lerpf(22.0, 3.2, float(ch.get("blend"))) or (halls != null and not halls.sight_clear(c.global_position + Vector3(0, 1.6, 0), p + Vector3(0, 1.2, 0))):
				continue
			var to := p - c.global_position
			to.y = 0.0
			var facing := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
			if d < lerpf(6.0, 1.5, float(ch.get("blend"))) or (facing.dot(to.normalized()) > 0.2 and bool(world.call("line_clear", c.global_position + Vector3(0, 1.6, 0), p + Vector3(0, 1.2, 0)))):
				_turn_hostile(c, ch)
				Game.say("Lính tuần nhận ra kẻ bị truy nã!")
				# Lính khác trong 40 m cũng kéo tới.
				for o_v in people.duplicate():
					if is_instance_valid(o_v) and (o_v as Citizen).kind == "guard" and (o_v as Citizen).global_position.distance_to(p) < 40.0:
						_turn_hostile(o_v as Citizen, ch)
				break
	# Lính đã đánh: chết thì tính truy nã; yên rồi (hết truy nã) thì trở lại đi tuần.
	for f_v in guards_fighting.duplicate():
		if not is_instance_valid(f_v):
			guards_fighting.erase(f_v)
			continue
		var f: Fighter = f_v
		if not f.alive and not _counted.has(f.get_instance_id()):
			_counted[f.get_instance_id()] = true
			_lost_guards.append(f.get_meta("crowd_patrol", []))
			_kill_ms = Time.get_ticks_msec()
			if not f.has_meta("quiet"):
				world.call("_add_notoriety", 0.5, tr("hạ lính cảng"))
		elif f.alive and f.state == "idle" and not f.flung and Game.wanted_stars() < 2:
			_restore_guard(f)


func _turn_hostile(c: Citizen, ch: Node3D, quiet := false) -> Fighter:
	if not is_instance_valid(c) or c.kind != "guard" or not people.has(c):     # không còn trong people: đã hoá rồi
		return null
	var pos := c.global_position
	isl.npcs.erase(c)
	people.erase(c)
	var f := Fighter.spawn(world, world as Node3D, pos, "enemy", HumanOutfit.linh_o(isl))
	f.display_name = "Lính cảng"
	f.hp = 110.0
	f.max_hp = 110.0
	f.damage = 16.0
	f.loot = 30
	f.has_pistol = c.human.show_gun
	f.human.set_arms(GUARD_BLADE, "sung_truong")
	f.points = c.patrol.map(func(i: int) -> Vector3: return nodes[i])
	f.set_meta("crowd_patrol", c.patrol)
	if quiet:
		f.rotation.y = c.rotation.y
		f.set_meta("quiet", true)       # bị kéo vào đống rơm: không ai biết, không lên truy nã
	else:
		f.alert(ch)
	guards_fighting.append(f)
	c.queue_free()
	return f


func _restore_guard(f: Fighter) -> void:
	guards_fighting.erase(f)
	(world.get("combatants") as Array).erase(f)
	var pos := f.global_position
	var patrol: Array = f.get_meta("crowd_patrol", [])
	f.queue_free()
	if patrol.is_empty():
		return
	_make_guard(pos, patrol, ["Lần này tha cho ngươi."])


## Lính tuần: kiếm trong vỏ bên hông, bốn trên mười người đeo súng dài sau lưng (đúng những người sẽ bắn khi bị chọc giận).
func _arm_guard(gd: Citizen) -> void:
	gd.human.show_gun = _rng.randf() < 0.4
	gd.human.set_arms(GUARD_BLADE, "sung_truong")


func _make_guard(pos: Vector3, patrol: Array, lines: Array) -> Citizen:
	var gd := _new_citizen(HumanOutfit.linh_o(isl), "guard", pos)
	gd.at = _nearest_node(pos)
	gd.role = "guard"
	gd.display_name = "Lính tuần"
	gd.lines = lines
	gd.patrol = patrol
	gd.speed = 1.25
	_arm_guard(gd)
	isl.npcs.append(gd)
	return gd
