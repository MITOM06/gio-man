class_name CoverSpot
extends RefCounted
## AR3 (29/12): chỗ nấp cho anh em được lệnh phục kích (crew_orders.gd). Lấy thẳng các vật cản đã ghi trên đảo (đá, thân cây, thùng,
## vách nhà, xuồng đậu trên bãi), đặt người ra phía sau vật so với điểm phục kích rồi dò tia: người đứng ở điểm đó có thật sự bị che không.
## Chỉ tính một lần lúc ra lệnh.

const NEAR := 3.0             # sát điểm phục kích hơn thế thì lộ
const FAR := 22.0             # nấp xa hơn thế thì không kịp xông ra
const GOOD := 13.0            # ngoài tầm này thì kém dần: thà nấp sau vật xa còn hơn nằm giữa bãi
const MAX_OBS := 60           # xét chừng này vật gần nhất


## [{at, score, kind}] với kind "vat" (sau vật) hoặc "bui" (trong bụi).
static func find(w: Node, isl: Island, point: Vector3) -> Array:
	var out: Array = []
	var land: Landing = w.landing
	for b: Dictionary in w.island_list(isl, "bushes"):
		var c: Vector3 = b["pos"]
		if Vector2(c.x - point.x, c.z - point.z).length() < FAR:
			for off: Vector2 in [Vector2.ZERO, Vector2(0.7, 0.4), Vector2(-0.7, -0.4)]:
				_add(out, w, land, point, c + Vector3(off.x, 0, off.y) * float(b["radius"]) * 0.8, 4.4, "bui")
	var obs: Array = []
	if isl != null:
		var p := Vector2(point.x - isl.position.x, point.z - isl.position.z)
		for ob: Array in isl.obstacles:
			var d := Vector2(float(ob[1]), float(ob[2])).distance_to(p)
			var size := float(ob[3]) if int(ob[0]) == 0 else maxf(float(ob[3]), float(ob[4]))
			if d - size < FAR and d > 1.0 and size > 0.14:
				obs.append([d - size, ob])
		obs.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
		if obs.size() > MAX_OBS:
			obs.resize(MAX_OBS)
		for e: Array in obs:
			for q: Vector2 in _behind(e[1], p):
				_add(out, w, land, point, Vector3(q.x + isl.position.x, 0, q.y + isl.position.z), 0.0, "vat")
	for bt: Dictionary in land.boats:
		var at: Vector3 = bt["at"]
		var dir: Vector3 = bt["dir"]
		var side := dir.cross(Vector3.UP).normalized()
		if side.dot(point - at) > 0.0:
			side = -side
		for t: float in [-0.45, 0.0, 0.45]:
			_add(out, w, land, point, at + dir * (float(bt["half"]) * t) + side * 1.5, 0.0, "vat")
	return out


## Các chỗ (cục bộ) sát sau lưng vật, nhìn từ p. Vật dài thì vài chỗ dọc theo nó.
static func _behind(ob: Array, p: Vector2) -> Array:
	var c := Vector2(float(ob[1]), float(ob[2]))
	var dir := (c - p).normalized()
	var out: Array = []
	if int(ob[0]) == 0:
		out.append(c + dir * (float(ob[3]) + 0.5))
		return out
	var ax := Vector2.from_angle(float(ob[5]))
	var az := ax.orthogonal()
	var hx := float(ob[3])
	var hz := float(ob[4])
	# Mặt xa điểm phục kích nhất: nấp dọc theo mặt ấy.
	var by_x := absf(dir.dot(ax)) * hz > absf(dir.dot(az)) * hx
	var n := ax * signf(dir.dot(ax)) if by_x else az * signf(dir.dot(az))
	var along := az if by_x else ax
	var half := hz if by_x else hx
	var face := hx if by_x else hz
	for t: float in [0.0, 1.6, -1.6, 3.4, -3.4]:
		if absf(t) <= maxf(half - 0.35, 0.0):
			out.append(c + n * (face + 0.5) + along * t)
	return out


static func _add(out: Array, w: Node, land: Landing, point: Vector3, q: Vector3, bonus: float, kind: String) -> void:
	var d := Vector2(q.x - point.x, q.z - point.z).length()
	if d < NEAR or d > FAR:
		return
	q = land.unblock(q)
	q.y = float(w.terrain_height(q))
	var by := float(w.terrain_height(point))
	if q.y < 0.15 or absf(q.y - by) > 3.0 or w.halls.owns(q):
		return
	var sc := bonus - absf(d - 6.5) * 0.12
	if kind == "bui":
		if not w.in_bush(q):
			return
	else:
		var eye := Vector3(point.x, by + 1.6, point.z)
		if not w._solid_between(eye, q + Vector3(0, 0.55, 0)):
			return           # vật thấp quá hoặc hở: ngồi sau đó vẫn thấy
		sc += 2.4
		if w._solid_between(eye, q + Vector3(0, 1.05, 0)):
			sc += 1.0       # che kín cả đầu người ngồi khom
	out.append({"at": q, "score": sc, "kind": kind})


## Nằm rạp ở q, đầu hướng về look có đủ chỗ không (thân dài 1,8 m, đất không gãy khúc).
static func can_lie(w: Node, q: Vector3, look: Vector3) -> bool:
	var dir := (look * Vector3(1, 0, 1)).normalized()
	for t: float in [-0.9, -0.45, 0.45, 0.8]:
		var e := q + dir * t
		if (w.landing as Landing).unblock(e).distance_to(e) > 0.05:
			return false
	var a := float(w.terrain_height(q + dir * 0.8))
	var b := float(w.terrain_height(q - dir * 0.9))
	return absf(a - b) < 0.75 and absf((a * 0.9 + b * 0.8) / 1.7 - q.y) < 0.12
