extends RefCounted
## AR4: người lái của tàu máy (tàu thường lẫn trùm). Ai muốn đi hướng nào thì đưa `want`; người lái nhìn trước chừng
## mười mấy giây theo đúng vòng quay và đà của con tàu này, chọn hướng gần `want` nhất mà không vào chỗ cạn, không đâm
## tàu khác, không ra khỏi hải đồ. Lỡ mắc cạn thì trở buồm lùi ra rồi mới đi tiếp.
## Độ sâu nhớ theo ô CELL m dùng chung cho mọi tàu, nên dò nhiều hướng vẫn rẻ.

const THINK := 0.4               # giây giữa hai lần chọn hướng
const CELL := 16.0
const MEMORY := 60000            # quá chừng này ô thì quên hết, nhớ lại từ đầu
const TURNS := [0.0, 0.2, -0.2, 0.42, -0.42, 0.7, -0.7, 1.0, -1.0, 1.4, -1.4, 1.9, -1.9, 2.5, -2.5, PI]
const TIMES := [1.5, 3.0, 5.0, 7.5, 10.5, 14.0]
const AGROUND := 1.6             # giây chạm đáy mà gần như không nhích: coi là mắc cạn
const BACK_OFF := Vector2(6.0, 14.0)   # giây lùi ít nhất / nhiều nhất

static var _deep := {}           # Vector2i -> độ cao đáy (đảo, lục địa)

var ship: Ship
var world: Node
var hot := 0.0                   # 0..1: đường trước mặt vướng tới đâu (1 = hướng nào cũng vướng)
var backing := 0.0               # > 0: đang lùi ra khỏi chỗ cạn
var _t := randf() * THINK
var _dir := Vector3.ZERO
var _asked := Vector3.ZERO
var _stuck := 0.0
var _ports: Array = []
var _coast := false


func _init(s: Ship, w: Node) -> void:
	ship = s
	world = w


static func depth(w: Node, x: float, z: float) -> float:
	var k := Vector2i(floori(x / CELL), floori(z / CELL))
	var h: Variant = _deep.get(k)
	if h == null:
		if _deep.size() > MEMORY:
			_deep.clear()
		h = float(w.call("land_height", Vector3((k.x + 0.5) * CELL, 0.0, (k.y + 0.5) * CELL)))
		_deep[k] = h
	return h


## Mực nước cần có dưới tàu này: mớn nước, thêm khoảng chừa vì ô dò rộng 16 m và đáy dốc.
func keel() -> float:
	return -(float(ship.spec["draft"]) + 2.2)


## Lái về `want` (vectơ ngang, đã chuẩn hoá) với buồm `sail`. ram: tàu này là đích, không tránh nó.
## Trả false khi đang lùi khỏi chỗ cạn (người gọi khỏi làm gì khác).
func steer(want: Vector3, sail: int, delta: float, ram: Ship = null) -> bool:
	if _ashore(delta):
		return false
	_t -= delta
	if _t <= 0.0 or _dir == Vector3.ZERO or (hot <= 0.0 and want.dot(_asked) < 0.985):
		_t = THINK
		_asked = want
		_dir = _choose(want, sail, ram)
	ship.rudder = ship.helm_for(ship.forward().signed_angle_to(_dir, Vector3.UP))
	# Vướng thì bớt buồm: vòng quay hẹp lại, có chạm cũng nhẹ.
	ship.sail_level = mini(sail, 1) if hot > 0.35 else sail
	return true


## Đi theo cung từ hướng đang có sang hướng lệch `a` (rad): các điểm mũi tàu sẽ tới ở TIMES.
func _arc(a: float, v: float) -> PackedVector2Array:
	var p := Vector2(ship.global_position.x, ship.global_position.z)
	var tmax := deg_to_rad(float(ship.spec["turn"]))
	var yaw := ship.rotation.y
	var goal := yaw + a
	var w := ship.yaw_rate
	var lag := 1.0 - exp(-0.75 / (0.9 * ship.heft))
	var out := PackedVector2Array()
	var t := 0.0
	var k := 0
	while k < TIMES.size():
		var err := goal - yaw
		var need := clampf(err / 1.2, -tmax, tmax)
		w = lerpf(w, need, lag)
		yaw += w * 0.75
		p += Vector2(-sin(yaw), -cos(yaw)) * v * 0.75
		t += 0.75
		if t >= float(TIMES[k]):
			out.append(p)
			k += 1
	return out


func _choose(want: Vector3, sail: int, ram: Ship) -> Vector3:
	var p := ship.global_position
	var v := maxf(absf(ship.speed), ship.max_speed() * (0.6 if sail >= 2 else 0.35))
	var reach := v * float(TIMES[-1]) + ship.half_len + 60.0
	_coast = not bool(world.call("is_open_sea", p, reach))
	var rim: bool = Game.edge_dist(p) > Game.WORLD_RADIUS - reach - 120.0
	var near := _traffic(p, reach, ram)
	hot = 0.0
	if not _coast and not rim and near.is_empty():
		return want
	_ports = []
	if _coast:
		for isl: Island in world.get("islands"):
			if isl.has_port and Vector2(isl.pier_end.x - p.x, isl.pier_end.z - p.z).length() < reach + 60.0:
				_ports.append(Vector2(isl.pier_end.x, isl.pier_end.z))
	var fwd := ship.forward()
	var base := fwd.signed_angle_to(want, Vector3.UP)
	var best := INF
	var pick := want
	for off: float in TURNS:
		var a := wrapf(base + off, -PI, PI)
		var bad := _risk(a, v, near, rim)
		var cost := bad + (1.0 - cos(off)) * 0.5 + absf(a) * 0.03
		if cost < best:
			best = cost
			pick = fwd.rotated(Vector3.UP, a)
			hot = clampf(bad / 3.0, 0.0, 1.0)
		if bad <= 0.0 and absf(off) < 0.5 and best < 0.15:
			break                 # hướng muốn đi đã thoáng: khỏi dò tiếp
	pick.y = 0.0
	return pick.normalized()


## Tàu khác có thể gặp trong quãng nhìn trước: [vị trí, vận tốc, khoảng cần chừa].
func _traffic(p: Vector3, reach: float, ram: Ship) -> Array:
	var out: Array = []
	var all: Array = (world.get("enemies") as Array).duplicate()
	all.append(world.get("player_ship"))
	for o_v: Variant in all:
		if not is_instance_valid(o_v) or o_v == ship or o_v == ram:
			continue
		var o: Ship = o_v
		var d := p.distance_to(o.global_position)
		if d > reach + o.max_speed() * 8.0:
			continue
		var room := (ship.half_len + o.half_len) * 0.62 + ship.half_beam + o.half_beam + 10.0
		var vel := Vector2.ZERO if o.sinking or o.boarded else Vector2(o.velocity.x, o.velocity.z)
		out.append([Vector2(o.global_position.x, o.global_position.z), vel, room])
	return out


## Đi theo hướng lệch `a` thì vướng tới đâu (0 = thoáng). Vướng càng sớm càng nặng.
func _risk(a: float, v: float, near: Array, rim: bool) -> float:
	var pts := _arc(a, v)
	var sum := 0.0
	var need := keel()
	for i in pts.size():
		var q := pts[i]
		var t: float = TIMES[i]
		var soon := 1.6 - 0.07 * t
		if _coast:
			var h := depth(world, q.x, q.y)
			if h > need:
				sum += (3.0 + (h - need) * 0.25) * soon
			elif h > need - 3.0:
				sum += 0.35 * soon
			for d: Vector2 in _ports:
				if d.distance_to(q) < ship.half_len + 45.0:
					sum += 1.5 * soon
		if rim and Game.edge_dist(Vector3(q.x, 0.0, q.y)) > Game.WORLD_RADIUS - 130.0:
			sum += 1.2 * soon
		for o: Array in near:
			var gap := ((o[0] as Vector2) + (o[1] as Vector2) * minf(t, 9.0)).distance_to(q)
			if gap < float(o[2]):
				sum += (1.0 + 1.6 * (1.0 - gap / float(o[2]))) * soon
	return sum


## Sống tàu chạm đáy (hoặc cầu tàu) mà không nhích: trở buồm cho tàu lùi, xoay mũi về phía nước sâu.
func _ashore(delta: float) -> bool:
	var touch := false
	for i in ship.get_slide_collision_count():
		var c := ship.get_slide_collision(i).get_collider()
		if c != null and not (c is Ship):
			touch = true
	if backing > 0.0:
		backing -= delta
		_stuck += delta
		ship.astern = true
		ship.sail_level = 1
		# Lùi đủ lâu và nước quanh tàu đã sâu thì đi tiếp.
		if _stuck > BACK_OFF.x and not touch and _afloat():
			backing = 0.0
		if backing <= 0.0:
			ship.astern = false
			_stuck = 0.0
			_t = 0.0
			return false
		if _dir != Vector3.ZERO:
			ship.rudder = ship.helm_for(ship.forward().signed_angle_to(_dir, Vector3.UP))      # buồm mũi trở ngược đẩy mũi quay
		return true
	if touch and absf(ship.speed) < 2.0 and ship.sail_level > 0:
		_stuck += delta
	else:
		_stuck = maxf(0.0, _stuck - delta * 0.5)
	if _stuck > AGROUND:
		_stuck = 0.0
		backing = BACK_OFF.y
		_dir = _deepest()
		return true
	return false


func _afloat() -> bool:
	var p := ship.global_position
	var f := ship.forward()
	for k: float in [1.3, 0.0, -1.0]:
		var q := p + f * ship.half_len * k
		if depth(world, q.x, q.z) > -float(ship.spec["draft"]) - 1.0:
			return false
	return true


## Hướng có nước sâu nhất quanh tàu.
func _deepest() -> Vector3:
	var p := ship.global_position
	var best := INF
	var pick := -ship.forward()
	for i in 16:
		var d := Vector3(sin(i * TAU / 16.0), 0.0, cos(i * TAU / 16.0))
		var s := 0.0
		for r: float in [30.0, 60.0, 100.0, 150.0]:
			s += maxf(depth(world, p.x + d.x * (r + ship.half_len), p.z + d.z * (r + ship.half_len)), -15.0)
		s -= d.dot(ship.forward()) * 1.5
		if s < best:
			best = s
			pick = d
	return pick


## Từ a đi thẳng tới b có đủ sâu, không ra khỏi hải đồ không.
static func clear_run(w: Node, a: Vector3, b: Vector3, need := -8.0) -> bool:
	var n := maxi(1, int(a.distance_to(b) / 45.0))
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / n)
		if Game.edge_dist(q) > Game.WORLD_RADIUS - 200.0 or depth(w, q.x, q.z) > need:
			return false
	return true


## Đạn bay từ s tới `aim` có tàu nào không phải địch (và không phải đích) nằm trên đường, hoặc ngay sau đích không.
static func lane_clear(w: Node, s: Ship, foe: Ship, aim: Vector3) -> bool:
	var a := Vector2(s.global_position.x, s.global_position.z)
	var to := Vector2(aim.x, aim.z) - a
	var far := to.length()
	if far < 1.0:
		return true
	var u := to / far
	var all: Array = (w.get("enemies") as Array).duplicate()
	all.append(w.get("player_ship"))
	for o_v: Variant in all:
		if not is_instance_valid(o_v) or o_v == s or o_v == foe:
			continue
		var o: Ship = o_v
		if o.sinking or (o.faction == "player" and foe.faction != "player" and Bounty.foe(s)) or Nations.hostile(s, o) or Nations.hostile(o, s):
			continue
		var r := Vector2(o.global_position.x + o.velocity.x * 1.2, o.global_position.z + o.velocity.z * 1.2) - a
		var along := r.dot(u)
		if along < 5.0 or along > far + 70.0:
			continue
		var f := Vector2(o.forward().x, o.forward().z)
		var wide := o.half_len * absf(f.cross(u)) + o.half_beam * absf(f.dot(u))
		if o.boarded and foe.boarded and foe.faction == "player":
			# Tàu bạn đang dính vào mạn tàu mình nhắm: chỉ nhịn bắn khi nó thật sự nằm chắn phía trước.
			if along < far - foe.half_beam and absf(r.cross(u)) < wide + 3.0:
				return false
			continue
		if absf(r.cross(u)) < wide + 6.0 + along * 0.06 + s.half_len * 0.5:
			return false
	return true
