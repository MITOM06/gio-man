class_name DeckSearch
extends RefCounted
## Tìm đường vòng quanh đồ đạc trong cùng một tầng tàu (A* trên lưới, đi thử bằng đúng ShipLayout.walk). Fighter gọi khi
## đã kẹt nên không tốn gì lúc đi bình thường.
## AF6: dò rải ra nhiều khung. Trước đây mỗi lần dò bị cắt ở 5 ms, máy bận thì chỉ quét được hơn một mét quanh chân:
## khe giữa xuồng cứu sinh và miệng hầm không bao giờ dò ra lối, người ta bị nhấc xuyên qua đồ.
## AJ: mọi lần dò trên một con tàu dùng chung lưới gắn theo tàu và nhớ ô nào sang được ô nào (_hops): boong không đổi thì
## lần sau chỉ tra bảng. Trước đây mỗi người đi thử lại từng bước 6 cm, lúc áp mạn riêng việc này tốn 3 ms mỗi bước vật lý.

const STEP := 0.3
const MAX_NODES := 2500
const FINE_STEP := 0.15          # khe hẹp mà lưới thô bỏ sót
const FINE_NODES := 6000
const HOP := 0.06               # dài một bước thử, cỡ bước đi thật mỗi khung
const LYING_R := 0.45            # quanh đầu, ngực, hông, chân người nằm
const LYING_COST := 1.2
const WOOD_R := 0.24             # quanh bốn góc gờ miệng hầm: gần hơn là chân xuyên gỗ
const NEAR := 0.1                # tới cách đích chừng này là tới hẳn
const FRAME_USEC := 1200         # mọi người dùng chung chừng này µs mỗi khung hình
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

static var free_run := false     # kiểm thử: dò một mạch, không chia khung
static var _frame := -1
static var _left := 0
static var _memo := {}           # id tàu -> {"key": chữ ký boong, "p": prof, "hops": {}} (hops: Vector4i(ô, tầng cao, hướng) -> chỗ tới, INF = không qua được)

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
var _seen := {}
var _cells: Array = []
var _hops: Dictionary
var _woods: Array = []           # bốn góc gờ của từng miệng hầm
var _dead := {}                  # ô nằm đè lên người đang nằm: đi qua thì tính đắt thêm, còn lối khác thì vòng qua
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
	var c0 := Vector2i(roundi(from.x / _grid), roundi(from.z / _grid))
	_cells = [c0]
	_seen[c0] = 0
	_hops = _memo_of(s)
	_woods = (s.built.get("hatch_ends", []) as Array) + (s.built.get("hatch_back", []) as Array)
	_mark_lying(s)
	_start_d = Vector2(to.x - from.x, to.z - from.z).length()
	_best_d = _start_d


## Dò tiếp trong phần giờ còn lại của khung này. true = xong (xem result).
func step() -> bool:
	if done:
		return true
	var f := Engine.get_process_frames()      # theo khung hình: khung chậm chạy hai bước vật lý, đừng trả giá hai lần
	if f != _frame:
		_frame = f
		_left = FRAME_USEC
	if _left <= 0 and not free_run and not whole:
		return false
	var t0 := Time.get_ticks_usec()
	var g := Vector2(goal.x, goal.z)
	var timed := not free_run and not whole
	while not _open.is_empty() and _nodes.size() < _max and not exact:
		if timed and Time.get_ticks_usec() - t0 > _left:
			_left = 0
			return false
		var cur: int = _open.pop_back()
		var cur_key: float = _keys.pop_back()
		var at: Vector3 = _nodes[cur]
		for d: Vector2i in DIRS:
			var cell: Vector2i = _cells[cur] + d
			if _seen.has(cell):
				continue
			# Mở một ô (tám hướng, mỗi hướng sáu bước thử) có khi mất 4 ms: hết giờ giữa chừng thì xếp ô này lại lên đầu, khung
			# sau làm nốt; hướng thử rồi đã nằm trong _seen hay _hops. Riêng nút đầu không được nhớ nên phải mở trọn.
			if timed and cur > 0 and Time.get_ticks_usec() - t0 > _left:
				_open.append(cur)
				_keys.append(cur_key)
				_left = 0
				return false
			var want := Vector2(cell) * _grid
			var move := want - Vector2(at.x, at.z)
			var q := _edge(cur, at, cell, want)
			if q == Vector3.INF:
				continue
			_seen[cell] = _nodes.size()
			var dd := g.distance_to(Vector2(q.x, q.z))
			var cost: float = float(_cost[cur]) + move.length() + (LYING_COST if _dead.has(cell) and absf(float(_dead[cell]) - q.y) < 0.8 else 0.0)
			var key := -(cost + dd)
			var slot := _keys.bsearch(key)
			_keys.insert(slot, key)
			_open.insert(slot, _nodes.size())
			_cells.append(cell)
			_nodes.append(q)
			_parent.append(cur)
			_cost.append(cost)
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


## Lưới giờ chung cho cả tàu nên ai cũng ra cùng một lối: lối đó có xác thì cả đám giẫm lên. Đánh dấu để dò vòng qua.
func _mark_lying(s: Ship) -> void:
	# Đầu gờ miệng hầm không có vật cản (đặt vào là bịt lối trên thuyền nhỏ) nên cũng tính đắt: còn lối khác thì vòng ra.
	for e: Vector3 in (s.built.get("hatch_ends", []) as Array) + (s.built.get("hatch_back", []) as Array):
		_mark(e, WOOD_R, e.y)
	for c: Variant in s.crew:
		if not is_instance_valid(c) or not (c as Node).has_meta("lay"):
			continue
		var pts: Array = (c as Node).get_meta("lay")
		for i in pts.size():
			_mark(pts[i][0], LYING_R, (c as Node3D).position.y)


func _mark(at: Vector3, r: float, y: float) -> void:
	var k := ceili(r / _grid)
	var mid := Vector2i(roundi(at.x / _grid), roundi(at.z / _grid))
	for x in range(-k, k + 1):
		for z in range(-k, k + 1):
			var cell := mid + Vector2i(x, z)
			if (Vector2(cell) * _grid).distance_to(Vector2(at.x, at.z)) < r:
				_dead[cell] = y


## Từ nút cur (đang ở at) sang ô cell: chỗ đứng được, INF nếu bị chặn hoặc bị đẩy lệch xa khỏi ô muốn tới. Nút đầu là
## chỗ người đang đứng, lệch lưới, nên không nhớ. Mỗi ô có đúng một chỗ đứng chung cho mọi lần dò: đi tới lệch chỗ đó thì
## phải bước thử được nốt sang, nhờ vậy bảng nhớ luôn là lối đã đi thử thật.
func _edge(cur: int, at: Vector3, cell: Vector2i, want: Vector2) -> Vector3:
	var key := Vector4i.ZERO
	if cur > 0:
		var c: Vector2i = _cells[cur]
		key = Vector4i(c.x, c.y, _band(at.y), (cell.x - c.x + 1) * 3 + cell.y - c.y + 1)
		var known: Variant = _hops.get(key)
		if known != null:
			return known
	var q := _hop(at, want)
	if Vector2(q.x, q.z).distance_to(want) > _grid * 0.4 or _cuts_wood(at, q):
		q = Vector3.INF
	else:
		var spot := Vector4i(cell.x, cell.y, _band(q.y), -1)
		var home: Variant = _hops.get(spot)
		if home == null:
			_hops[spot] = q
		elif not q.is_equal_approx(home):
			var h: Vector3 = home
			q = h if _hop(q, Vector2(h.x, h.z)).distance_to(h) < 0.03 else Vector3.INF
	if cur > 0:
		_hops[key] = q
		# Sang được mà không đổi bậc thì về cũng được: nhớ luôn chiều ngược (nấc cao thì chỉ nhảy xuống được, phải thử riêng).
		if q != Vector3.INF and absf(q.y - at.y) < 0.05:
			var c2: Vector2i = _cells[cur]
			_hops[Vector4i(cell.x, cell.y, _band(q.y), (c2.x - cell.x + 1) * 3 + c2.y - cell.y + 1)] = at
	return q


## Bước at -> q có lọt vào góc gờ miệng hầm không. Bodies.limit cấm hẳn bước vào đó, nên vạch lối qua đó thì hai người gặp
## nhau ở miệng hầm là đứng mãi (thuyền đầu game, 2027). Lỡ đang đứng trong đó thì được bước ra.
func _cuts_wood(at: Vector3, q: Vector3) -> bool:
	var a := Vector2(at.x, at.z)
	var b := Vector2(q.x, q.z)
	for e: Vector3 in _woods:
		if absf(e.y - q.y) > Bodies.DY:
			continue
		var o := Vector2(e.x, e.z)
		if Geometry2D.get_closest_point_to_segment(o, a, b).distance_to(o) < Bodies.CORE_WOOD - 0.005 \
				and not (a.distance_to(o) < Bodies.CORE_WOOD and b.distance_to(o) > a.distance_to(o)):
			return true
	return false


## Tầng cao (nấc 25 cm) kèm kiểu dò, để ô trên boong lái không lẫn với ô trong cabin ngay bên dưới.
func _band(y: float) -> int:
	return roundi(y * 4.0) * 4 + (2 if _below else 0) + (1 if _grid < STEP else 0)


## Bảng nhớ của tàu s; boong có thêm bớt đồ, cửa đóng mở hay tàu đổi khuôn thì bỏ bảng cũ.
static func _memo_of(s: Ship) -> Dictionary:
	var k := [s.obstacles.hash(), (s.built.get("obstacles_hold", []) as Array).hash()]
	if s.prof.has("doors"):
		for id: String in ShipLayout.doors(s.prof):
			k.append(ShipLayout.door_open(s.prof, id))
	var sid := s.get_instance_id()
	var m: Dictionary = _memo.get(sid, {})
	if m.is_empty() or m.key != k or not is_same(m.p, s.prof):
		if _memo.size() > 6:
			for i: int in _memo.keys():
				if not is_instance_id_valid(i):
					_memo.erase(i)
		m = {"key": k, "p": s.prof, "hops": {}}
		_memo[sid] = m
	return m.hops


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
