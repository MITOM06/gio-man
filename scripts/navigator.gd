class_name Navigator
extends RefCounted
## Tìm đường trên mặt biển cho người giữ lái: A* trên lưới ô vuông, né chỗ cạn (theo mớn nước của tàu)
## và vùng bắn của pháo đài thù. Lưới đất dựng một lần cho mỗi mớn nước rồi giữ lại.

const CELL := 50.0

var _size := Vector2i.ZERO
var _grids := {}             # mớn nước (làm tròn) -> AStarGrid2D chỉ có đất
var _height: Callable        # terrain_height(Vector3) -> float
var _half := Vector2(5000.0, 5000.0)
var _lands: Array = []        # [{pos: Vector3, r: float}] vùng có đất; ngoài đó khỏi dò độ sâu
var _origin := Vector3.ZERO   # tâm hải đồ (Game.WORLD_CENTER)
var _main: Mainland = null    # lục địa: dò theo khoảng cách tới bờ thay cho danh sách vùng đất


func setup(height_fn: Callable, world_half: Vector2, lands: Array, origin := Vector3.ZERO, main: Mainland = null) -> void:
	_lands = lands
	_height = height_fn
	_half = world_half
	_origin = origin
	_main = main
	_size = Vector2i((world_half * 2.0 / CELL).ceil())


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor((p.x - _origin.x + _half.x) / CELL)), 0, _size.x - 1), clampi(int(floor((p.z - _origin.z + _half.y) / CELL)), 0, _size.y - 1))


func _center(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * CELL - _half.x + _origin.x, 0.0, (c.y + 0.5) * CELL - _half.y + _origin.z)


## Lưới đất cho tàu có mớn nước draft. Ô cạn, và ô sát ô cạn, đều chặn (chừa bề ngang thân tàu).
func _grid(draft: float) -> AStarGrid2D:
	var key := int(ceil(draft))
	if _grids.has(key):
		return _grids[key]
	var limit := -(key + 1.5)
	var shallow := {}
	var h := CELL * 0.4
	for land: Dictionary in _lands:
		var p: Vector3 = land.pos
		var r: float = land.r
		var lo := _cell(p - Vector3(r, 0.0, r))
		var hi := _cell(p + Vector3(r, 0.0, r))
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var c := _center(Vector2i(x, y))
				if land.has("big") and (land["big"] as BigIsle).sea_dist(c.x, c.z) > 110.0:
					continue      # đảo lớn (AF5): ô đã ở ngoài biển sâu, khỏi dò năm điểm
				for o: Vector2 in [Vector2.ZERO, Vector2(h, h), Vector2(-h, h), Vector2(h, -h), Vector2(-h, -h)]:
					if float(_height.call(c + Vector3(o.x, 0.0, o.y))) > limit:
						shallow[Vector2i(x, y)] = true
						break
	# Lục địa: ô sâu trong đất liền chặn luôn, ô ven bờ mới dò độ sâu.
	if _main != null:
		for y2 in _size.y:
			var skip := 0
			for x2 in _size.x:
				if skip > 0:
					skip -= 1
					continue
				var c2 := _center(Vector2i(x2, y2))
				var sd := _main.sdist(c2.x, c2.z)
				if sd < -320.0:
					# Còn cách bờ rất xa thì nhảy cóc (nửa quãng còn lại, vì bờ uốn).
					skip = int((-sd - 320.0) * 0.5 / CELL)
					continue
				if sd > 40.0:
					shallow[Vector2i(x2, y2)] = true
					continue
				for o2: Vector2 in [Vector2.ZERO, Vector2(h, h), Vector2(-h, h), Vector2(h, -h), Vector2(-h, -h)]:
					if float(_height.call(c2 + Vector3(o2.x, 0.0, o2.y))) > limit:
						shallow[Vector2i(x2, y2)] = true
						break
	var g := AStarGrid2D.new()
	g.region = Rect2i(Vector2i.ZERO, _size)
	g.cell_size = Vector2(CELL, CELL)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	for s: Vector2i in shallow:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var n := s + Vector2i(dx, dy)
				if g.is_in_boundsv(n):
					g.set_point_solid(n, true)
	_grids[key] = g
	return g


## Ô đi được gần c nhất (tàu đang neo sát bờ, hoặc người chơi bấm vào đất).
func _free_near(g: AStarGrid2D, c: Vector2i) -> Vector2i:
	for r in 30:
		var best := Vector2i(-1, -1)
		var bd := 1e9
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if g.is_in_boundsv(n) and not g.is_point_solid(n) and Vector2(dx, dy).length() < bd:
					bd = Vector2(dx, dy).length()
					best = n
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## Đi thẳng từ a tới b có vướng ô chặn không.
func _clear(g: AStarGrid2D, a: Vector3, b: Vector3) -> bool:
	var n := maxi(1, int(a.distance_to(b) / (CELL * 0.35)))
	for i in n + 1:
		if g.is_point_solid(_cell(a.lerp(b, float(i) / n))):
			return false
	return true


## Đường từ from tới to: danh sách điểm rẽ (không gồm from). Rỗng nếu không có đường.
## avoid: [{pos: Vector3, r: float}] vùng cần tránh thêm cho lần tìm này.
func path(from: Vector3, to: Vector3, draft: float, avoid: Array = []) -> Array:
	var g := _grid(draft)
	var extra: Array = []
	for a: Dictionary in avoid:
		var p: Vector3 = a.pos
		var r: float = a.r
		# Tàu đang ở trong vùng hoặc đích nằm trong vùng thì không thể né vùng đó.
		if Vector2(p.x - from.x, p.z - from.z).length() < r + CELL or Vector2(p.x - to.x, p.z - to.z).length() < r + CELL:
			continue
		var c := _cell(p)
		var k := int(ceil(r / CELL))
		for dy in range(-k, k + 1):
			for dx in range(-k, k + 1):
				var n := c + Vector2i(dx, dy)
				if g.is_in_boundsv(n) and not g.is_point_solid(n) and Vector2(dx, dy).length() * CELL <= r:
					g.set_point_solid(n, true)
					extra.append(n)
	var out: Array = []
	var s := _free_near(g, _cell(from))
	var t := _free_near(g, _cell(to))
	if s.x >= 0 and t.x >= 0:
		var ids := g.get_id_path(s, t)
		if not ids.is_empty():
			var pts: Array = [from]
			for id: Vector2i in ids:
				pts.append(_center(id))
			if _cell(to) == t:
				pts[pts.size() - 1] = Vector3(to.x, 0.0, to.z)
			# Bỏ các điểm giữa khi đi thẳng được: tàu không bẻ lái ở từng ô.
			var i := 0
			while i < pts.size() - 1:
				var j := pts.size() - 1
				while j > i + 1 and not _clear(g, pts[i], pts[j]):
					j -= 1
				out.append(pts[j])
				i = j
	for n2: Vector2i in extra:
		g.set_point_solid(n2, false)
	return out
