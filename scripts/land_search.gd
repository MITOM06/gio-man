class_name LandSearch
extends RefCounted
## Tìm đường vòng quanh rào, nhà, đống hàng cho người đi trên đất (A* trên lưới). Fighter gọi khi đi thẳng và men theo vật
## đều không tới gần đích thêm được, nên lúc đi bình thường không tốn gì. Mỗi khung chỉ dò một lượng nhỏ.

const STEP := 0.5
const MAX_NODES := 2600
const FRAME_USEC := 900         # mọi người dùng chung chừng này µs mỗi khung vật lý
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

static var _frame := -1
static var _left := 0

var done := false
var way: Array = []              # các điểm phải qua, rỗng khi không có lối
var _land: Landing
var _from: Vector3
var _to: Vector3
var _open: Array = [Vector2i.ZERO]     # sắp theo điểm, rẻ nhất nằm cuối
var _keys: Array = [0.0]
var _cost := {Vector2i.ZERO: 0.0}
var _up := {}
var _h := {}                     # ô -> cao mặt đất, -INF là không đứng được
var _shut := {}


func _init(land: Landing, from: Vector3, to: Vector3) -> void:
	_land = land
	_from = from
	_to = to
	_h[Vector2i.ZERO] = from.y


func _at(c: Vector2i) -> Vector3:
	return Vector3(_from.x + c.x * STEP, 0.0, _from.z + c.y * STEP)


func _height(c: Vector2i) -> float:
	if _h.has(c):
		return _h[c]
	var q := _at(c)
	var h := float(_land.world.call("terrain_height", q))
	if h < -0.4 or Vector2(_land.unblock(q).x - q.x, _land.unblock(q).z - q.z).length() > 0.01:
		h = -INF
	_h[c] = h
	return h


## Dò tiếp trong phần thời gian của khung này. true = xong (xem way).
func step() -> bool:
	if done:
		return true
	var fr := Engine.get_physics_frames()
	if fr != _frame:
		_frame = fr
		_left = FRAME_USEC
	var t0 := Time.get_ticks_usec()
	while not done and Time.get_ticks_usec() - t0 < _left:
		_expand()
	_left -= Time.get_ticks_usec() - t0
	return done


func _expand() -> void:
	if _open.is_empty() or _shut.size() > MAX_NODES:
		done = true
		return
	var c: Vector2i = _open.pop_back()
	_keys.pop_back()
	if _shut.has(c):
		return
	_shut[c] = true
	var q := _at(c)
	if Vector2(q.x - _to.x, q.z - _to.z).length() < STEP * 1.1:
		_finish(c)
		return
	for d: Vector2i in DIRS:
		var n := c + d
		if _shut.has(n):
			continue
		var h := _height(n)
		if h == -INF or absf(h - float(_h[c])) > 0.55:
			continue
		if d.x != 0 and d.y != 0 and (_height(c + Vector2i(d.x, 0)) == -INF or _height(c + Vector2i(0, d.y)) == -INF):
			continue              # không cắt chéo qua góc vật
		var g := float(_cost[c]) + Vector2(d).length()
		if g >= float(_cost.get(n, INF)):
			continue
		_cost[n] = g
		_up[n] = c
		var nq := _at(n)
		var key := -(g + Vector2(nq.x - _to.x, nq.z - _to.z).length() / STEP)
		var i := _keys.bsearch(key)
		_keys.insert(i, key)
		_open.insert(i, n)


func _finish(c: Vector2i) -> void:
	done = true
	var pts: Array = [_to]
	while _up.has(c):
		pts.push_front(_at(c))
		c = _up[c]
	# Bỏ điểm giữa hai chỗ đi thẳng được.
	var a := _from
	while not pts.is_empty():
		var k := pts.size() - 1
		while k > 0 and not _straight(a, pts[k]):
			k -= 1
		a = pts[k]
		way.append(a)
		pts = pts.slice(k + 1)


func _straight(a: Vector3, b: Vector3) -> bool:
	var n := int(Vector2(b.x - a.x, b.z - a.z).length() / 0.25) + 1
	for i in range(1, n):
		var q := a.lerp(b, float(i) / n)
		q.y = 0.0
		var u := _land.unblock(q)
		if Vector2(u.x - q.x, u.z - q.z).length() > 0.01:
			return false
	return true
