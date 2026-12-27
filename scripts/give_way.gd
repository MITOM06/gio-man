class_name GiveWay
extends RefCounted
## Nhường lối trên tàu. Trạm pháo tàu nhỏ nằm ngay trong lối đi hẹp giữa bệ pháo và miệng hầm (Én Biển: 0,4 m): pháo thủ
## vào chỗ rồi thì người phía mũi bị nhốt, dò đường chỉ biết đồ đạc nên cứ đi tới đi lui mãi, có khi chính là người
## phải về cầm lái. Người đi xin đường: ai đang đứng chắn thì bước theo lối đó ra chỗ trống gần nhất, đợi người kia qua
## hẳn rồi về trạm. Trạng thái nằm ở Fighter (_aside, _asked); ở đây chỉ tính chỗ.

const LOOK := 1.8          # đồng đội đứng trong chừng này mét phía trước mới tính là chắn
const FAR := 6.0           # tìm chỗ né dọc theo lối đi tới chừng này
const GRAIN := 0.3
const SIDE: Array[float] = [0.6, -0.6, 0.8, -0.8, 1.05, -1.05]


## Lối sắp đi của f, chấm cách nhau GRAIN, dừng ở chỗ đổi tầng.
static func ahead(f: Fighter, far: float) -> Array:
	var out: Array = [f.position]
	var at := f.position
	var gone := 0.0
	for q: Vector3 in f.route:
		if absf(q.y - at.y) > 1.2:
			break
		var d := Vector3(q.x - at.x, 0.0, q.z - at.z)
		var n := maxi(ceili(d.length() / GRAIN), 1)
		for i in range(1, n + 1):
			out.append(at.lerp(q, float(i) / n))
			gone += d.length() / n
			if gone >= far:
				return out
		at = q
	return out


static func near(at: Vector3, pts: Array, r: float) -> bool:
	for q: Vector3 in pts:
		if absf(q.x - at.x) < r and absf(q.z - at.z) < r and absf(q.y - at.y) < 1.0 and Vector2(q.x - at.x, q.z - at.z).length() < r:
			return true
	return false


## f kẹt: bảo những người đang đứng trạm chắn lối tránh ra. Trả về những người đã nhận lời.
static func ask(f: Fighter) -> Array:
	var s := f.ship
	var way := ahead(f, FAR)
	var close := ahead(f, LOOK)
	var stand: Array = []      # chỗ có người đứng yên, không được né vào
	var wall: Array = []
	var last: Vector3 = f.route.back()
	for o_v: Variant in s.crew:
		if not is_instance_valid(o_v) or o_v == f:
			continue
		var o := o_v as Fighter
		if not o.alive or not o.route.is_empty() or not o.trav.is_empty() or absf(o.position.y - f.position.y) > 1.0:
			continue
		# Người đứng ngay chỗ mình tới thì thôi: mình đứng cạnh.
		if o.can_give_way() and near(o.position, close, Bodies.MIN_D - 0.03) and not near(o.position, [last], Bodies.MIN_D):
			wall.append(o)
		else:
			stand.append(o.position)
	var out: Array = []
	# Xa trước: người ở đầu lối ra trước thì người sau mới có chỗ.
	wall.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.position.distance_squared_to(f.position) > b.position.distance_squared_to(f.position))
	for o: Fighter in wall:
		var path := _aside(o, f, way, stand)
		if path.is_empty():
			stand.append(o.position)
			continue
		stand.append(path.back())
		o.step_aside(f, path)
		out.append(o)
	return out


## Đường cho o né khỏi lối way: đi tiếp theo lối đó rồi bước sang bên, tới chỗ không vướng ai. [] = không có chỗ.
static func _aside(o: Fighter, f: Fighter, way: Array, stand: Array) -> Array:
	var s := o.ship
	var hold: Array = s.built.get("obstacles_hold", [])
	var mine: bool = o.on_own_ship()
	var from := 0
	for i in way.size():
		if (way[i] as Vector3).distance_squared_to(o.position) < (way[from] as Vector3).distance_squared_to(o.position):
			from = i
	for k in range(from, way.size()):
		var c: Vector3 = way[k]
		if not Crew._standable(s.prof, s.obstacles, hold, c):
			continue
		var next: Vector3 = way[mini(k + 1, way.size() - 1)]
		var prev: Vector3 = way[maxi(k - 1, 0)]
		var dir := Vector3(next.x - prev.x, 0.0, next.z - prev.z).normalized()
		for off in SIDE:
			var want := c + dir.cross(Vector3.UP) * off
			if near(want, way, Bodies.MIN_D + 0.02) or near(want, stand, Bodies.MIN_D + 0.02) or near(want, [f.position], Bodies.MIN_D + 0.02):
				continue
			var q := c
			for i in ceili(absf(off) / DeckSearch.HOP) + 1:
				var d := Vector2(want.x - q.x, want.z - q.z)
				if d.length() < 0.01:
					break
				q = ShipLayout.walk(s.prof, s.obstacles, hold, q, d.limit_length(DeckSearch.HOP), mine, false, true)
			if Vector2(want.x - q.x, want.z - q.z).length() < 0.05 and absf(q.y - c.y) < 0.5:
				return way.slice(from + 1, k + 1) + [q]
	return []
