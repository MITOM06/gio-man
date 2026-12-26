class_name DeckSearch
extends RefCounted
## Tìm đường vòng quanh đồ đạc trong cùng một tầng tàu (A* trên lưới, đi thử bằng đúng ShipLayout.walk). Fighter gọi khi
## đã kẹt nên không tốn gì lúc đi bình thường.
## AF6: dò rải ra nhiều khung. Trước đây mỗi lần dò bị cắt ở 5 ms, máy bận thì chỉ quét được hơn một mét quanh chân:
## khe giữa xuồng cứu sinh và miệng hầm không bao giờ dò ra lối, người ta bị nhấc xuyên qua đồ.

const STEP := 0.3
const MAX_NODES := 2500
const FINE_STEP := 0.15          # khe hẹp mà lưới thô bỏ sót
const FINE_NODES := 6000
const HOP := 0.06               # dài một bước thử, cỡ bước đi thật mỗi khung
const NEAR := 0.1                # tới cách đích chừng này là tới hẳn
const FRAME_USEC := 3000         # cả tàu dùng chung chừng này µs mỗi khung vật lý
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

static var free_run := false     # kiểm thử: dò một mạch, không chia khung
static var _frame := -1
static var _left := 0

var whole := false               # dò một mạch trong một lần gọi step (lúc dựng tàu)
var done := false
var exact := false               # dò ra lối tới đúng đích (không thì result chỉ tới chỗ gần nhất)
var goal := Vector3.INF          # điểm đang nhắm
var _p: Dictionary
var _deck: Array
var _hold: Array
var _from: Vector3
var _below: bool
var _grid: float
var _max: int
var _nodes: Array
var _parent: Array = [-1]
var _cost: Array = [0.0]
var _seen := {Vector2i.ZERO: 0}
var _cells: Array = [Vector2i.ZERO]
var _open: Array = [0]           # sắp theo điểm, rẻ nhất nằm cuối (_keys giữ -điểm để bsearch)
var _keys: Array = [0.0]
var _best := 0
var _best_d := 0.0
var _start_d := 0.0


func _init(s: Ship, from: Vector3, to: Vector3, below_ok: bool, fine := false) -> void:
	_p = s.prof
	_deck = s.obstacles
	_hold = s.built.get("obstacles_hold", [])
	_from = from
	goal = to
	_below = below_ok
	_grid = FINE_STEP if fine else STEP
	_max = FINE_NODES if fine else MAX_NODES
	_nodes = [from]
	_start_d = Vector2(to.x - from.x, to.z - from.z).length()
	_best_d = _start_d


## Dò tiếp trong phần giờ còn lại của khung này. true = xong (xem result).
func step() -> bool:
	if done:
		return true
	var f := Engine.get_physics_frames()
	if f != _frame:
		_frame = f
		_left = FRAME_USEC
	if _left <= 0 and not free_run and not whole:
		return false
	var t0 := Time.get_ticks_usec()
	var g := Vector2(goal.x, goal.z)
	while not _open.is_empty() and _nodes.size() < _max and not exact:
		if not free_run and not whole and Time.get_ticks_usec() - t0 > _left:
			_left = 0
			return false
		var cur: int = _open.pop_back()
		_keys.pop_back()
		var at: Vector3 = _nodes[cur]
		for d: Vector2i in DIRS:
			var cell: Vector2i = _cells[cur] + d
			if _seen.has(cell):
				continue
			var want := Vector2(_from.x, _from.z) + Vector2(cell) * _grid
			var move := want - Vector2(at.x, at.z)
			var q := _hop(at, want)
			# Bị chặn hoặc bị đẩy lệch xa khỏi ô muốn tới thì coi như ô đó không đi được từ đây.
			if Vector2(q.x, q.z).distance_to(want) > _grid * 0.4:
				continue
			_seen[cell] = _nodes.size()
			var dd := g.distance_to(Vector2(q.x, q.z))
			var key := -(float(_cost[cur]) + move.length() + dd)
			var slot := _keys.bsearch(key)
			_keys.insert(slot, key)
			_open.insert(slot, _nodes.size())
			_cells.append(cell)
			_nodes.append(q)
			_parent.append(cur)
			_cost.append(float(_cost[cur]) + move.length())
			# Đứng ngay dưới chân đích nhưng khác bậc boong thì chưa phải là tới.
			if dd < _best_d and absf(q.y - goal.y) < 0.6:
				_best_d = dd
				_best = _nodes.size() - 1
			# Sát đích rồi: từ đây bước được tới tận nơi không (đích hiếm khi nằm đúng ô lưới).
			if dd < _grid * 1.5 and _reach(_nodes.size() - 1):
				exact = true
				break
	_left -= Time.get_ticks_usec() - t0
	done = true
	return true


## Từ nút i bước tới được đúng đích: thêm đích làm nút cuối.
func _reach(i: int) -> bool:
	var q := _hop(_nodes[i], Vector2(goal.x, goal.z))
	if Vector2(q.x - goal.x, q.z - goal.z).length() > NEAR or absf(q.y - goal.y) > 0.6:
		return false
	_best = _nodes.size()
	_best_d = 0.0
	_nodes.append(q)
	_parent.append(i)
	_cells.append(_cells[i])
	_cost.append(_cost[i])
	return true


## Bước từ at tới want theo từng bước ngắn như người đi thật: bước một phát 0,3 m thì lọt qua được vật mỏng, dò ra
## "lối" mà người đi từng bước 5 cm lại vướng.
func _hop(at: Vector3, want: Vector2) -> Vector3:
	var q := at
	for i in ceili(want.distance_to(Vector2(at.x, at.z)) / HOP) + 1:
		var d := want - Vector2(q.x, q.z)
		if d.length() < 0.01:
			break
		q = ShipLayout.walk(_p, _deck, _hold, q, d.limit_length(HOP), _below, false, true)
	return q


## Đã dò hết mà chỉ quanh quẩn trong một hốc nhỏ: mọi chỗ tới được trong hốc đó; [] nếu không phải bị nhốt.
func pocket() -> Array:
	return _nodes if done and not exact and _open.is_empty() and _nodes.size() < 60 else []


## Các điểm trung gian tới chỗ gần đích nhất dò được; [] nếu không có chỗ nào gần đích hơn chỗ đang đứng.
func result() -> Array:
	if _best == 0 or (_best_d > _start_d - 0.3 and not exact):
		return []
	var out: Array = []
	var i := _best
	while i > 0:
		out.push_front(_nodes[i])
		i = _parent[i]
	return out
