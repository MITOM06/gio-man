class_name LadderLine
extends RefCounted
## Một cái thang thật: tâm từng bậc từ dưới lên, trong hệ toạ độ của tàu (thang mạn, dây chằng cột buồm) hoặc thế giới
## (chòi canh, hải đăng, thang dây, thang nhà). Người leo đứng ở quãng s (mét, đo dọc thang từ bậc 0) và tay chân bám đúng
## các bậc này (ClimbPose, dáng "ladder"). Các hàm dựng ở dưới phải khớp chỗ vẽ bậc trong ship_builder, ship_rig, island...

const REACH_IN := 0.34        # tâm bậc cách gốc người (giữa hai bàn chân) chừng này
const OVER := 0.95            # tới đỉnh: chân còn thấp hơn mặt sàn chừng này thì chống tay đu lên (khớp hoạt cảnh ClimbUp_1m)

var rungs := PackedVector3Array()
var arc := PackedFloat32Array()     # quãng dọc thang của từng bậc
var out := Vector3.FORWARD          # hướng ngang từ mặt thang ra phía người leo
var half0 := 0.3                    # nửa bề ngang ở bậc dưới cùng / trên cùng
var half1 := 0.3
var rad := 0.03                     # nửa bề dày bậc (bàn chân đứng trên mặt này)
var deep := 0.03                    # nửa bề sâu bậc
var back := 0.3                     # khoảng trống sau tâm bậc: mũi giày không cắm vào vách
var ground := -INF                  # cao độ mặt đất ở chân thang (y trong hệ của thang)
var top := INF                      # cao độ mặt sàn trên
var rail_up := 0.0                  # thanh dọc nhô lên khỏi bậc trên cùng chừng này: hết bậc thì tay nắm thanh dọc
var lip := Vector3.INF              # hết cả thanh dọc thì tay vịn vào đây (mép sàn, lan can), giữa hai tay
var first_hand := 0                 # bậc thấp nhất tay nắm được (dưới nữa là lan can, mã não)


## d: {foot, up (đơn vị), first, gap, len, out, half, rad, deep, back, ground, top, lip, rail_up}
static func straight(d: Dictionary) -> LadderLine:
	var l := LadderLine.new()
	var foot: Vector3 = d.foot
	var up: Vector3 = d.up
	var y: float = d.first
	while y < float(d.len):
		l.rungs.append(foot + up * y)
		y += float(d.gap)
	for k: String in ["out", "rad", "deep", "back", "ground", "top", "lip", "rail_up"]:
		if d.has(k):
			l.set(k, d[k])
	l.half0 = d.get("half", 0.3)
	l.half1 = l.half0
	return l.done()


## Đổi bản ghi thang (dict như straight) từ hệ cục bộ sang hệ thế giới (chỉ xoay quanh trục đứng và dời chỗ).
static func moved(d: Dictionary, xf: Transform3D) -> Dictionary:
	var o := d.duplicate()
	o["foot"] = xf * (d.foot as Vector3)
	o["up"] = (xf.basis * (d.up as Vector3)).normalized()
	o["out"] = xf.basis * (d.out as Vector3)
	if d.has("lip"):
		o["lip"] = xf * (d.lip as Vector3)
	for k: String in ["ground", "top"]:
		if d.has(k):
			o[k] = float(d[k]) + xf.origin.y
	return o


## Thang cho PlayerCharacter.start_climb(a, b, kind, .., extra) trong hệ của kiểu leo đó; extra.ladder là bản ghi thang.
static func of(a: Vector3, b: Vector3, kind: String, extra: Dictionary, p: Dictionary) -> LadderLine:
	if kind == "mast":
		return shroud(p, extra, signf(b.x) if absf(b.x) > 0.01 else 1.0)
	if extra.has("ladder"):
		var l := straight(extra["ladder"])
		if l.ok():
			return l
	# Không có bản ghi: coi như thang thẳng a → b, bậc cách 0,32 m.
	var up := (b - a).normalized()
	var flat := Vector3(a.x - b.x, 0, a.z - b.z)
	if extra.has("face"):
		flat = -Vector3(sin(float(extra.face)), 0, cos(float(extra.face)))
	elif extra.has("over") and flat.length() < 0.3:
		flat = a - (extra["over"] as Vector3)
	if Vector2(flat.x, flat.z).length() < 0.01:
		flat = Vector3.BACK
	return straight({"foot": a, "up": up, "first": 0.3, "gap": 0.32, "len": a.distance_to(b), "out": flat, "ground": a.y, "top": b.y})


func done() -> LadderLine:
	out = Vector3(out.x, 0, out.z).normalized()
	arc.resize(rungs.size())
	for i in rungs.size():
		arc[i] = 0.0 if i == 0 else arc[i - 1] + rungs[i - 1].distance_to(rungs[i])
	return self


func ok() -> bool:
	return rungs.size() >= 3


func gap() -> float:
	return arc[arc.size() - 1] / float(arc.size() - 1)


## Chỉ số bậc (lẻ) ở quãng s; ngoài hai đầu thì kéo thẳng tiếp.
func index_at(s: float) -> float:
	var n := arc.size()
	if s <= 0.0:
		return s / maxf(arc[1], 0.01)
	if s >= arc[n - 1]:
		return n - 1 + (s - arc[n - 1]) / maxf(arc[n - 1] - arc[n - 2], 0.01)
	var i := clampi(int(s / gap()), 0, n - 2)
	while i > 0 and arc[i] > s:
		i -= 1
	while i < n - 2 and arc[i + 1] < s:
		i += 1
	return i + (s - arc[i]) / maxf(arc[i + 1] - arc[i], 0.001)


func at_index(k: float) -> Vector3:
	var n := rungs.size()
	var i := clampi(floori(k), 0, n - 2)
	return rungs[i] + (rungs[i + 1] - rungs[i]) * (k - i)


func at(s: float) -> Vector3:
	return at_index(index_at(s))


## Quãng s mà thang ở cao độ y.
func s_at_y(y: float) -> float:
	var n := rungs.size()
	var i := 0
	while i < n - 2 and rungs[i + 1].y < y:
		i += 1
	var a := rungs[i]
	var b := rungs[i + 1]
	return arc[i] + (y - a.y) / maxf(b.y - a.y, 0.01) * (arc[i + 1] - arc[i])


func half_at(k: float) -> float:
	return lerpf(half0, half1, clampf(k / maxf(rungs.size() - 1, 1.0), 0.0, 1.0))


## Quãng thấp nhất / cao nhất của gốc người.
func lo() -> float:
	return s_at_y(ground) if ground > -1e8 else -0.3


func hi() -> float:
	if top < 1e8:
		return maxf(s_at_y(top - OVER), lo() + 0.1)
	return arc[arc.size() - 1] - 1.2


## Tốc độ leo (m/s): mỗi giây chừng hai nhịp tay chân; vội thì nhanh gấp rưỡi.
func speed(fast: bool) -> float:
	return clampf(gap() * 4.0, 1.2, 1.65) * (1.45 if fast else 1.0)


## Chỗ đứng và hướng của người (gốc ở bàn chân, +Z quay vào thang, +Y dọc theo thang) khi ở quãng s.
func frame(s: float) -> Transform3D:
	var up := (at(s + 1.5) - at(s)).normalized()
	var z := -out
	z = (z - up * z.dot(up)).normalized()
	return Transform3D(Basis(up.cross(z), up, z), at(s) - z * (REACH_IN + maxf(deep - 0.03, 0.0)))


# ---------- Các thang trên tàu (hệ toạ độ của tàu) ----------

static var _cache := {}


static func _hull_key(p: Dictionary) -> String:
	return "%.2f_%.2f_%.2f_%.3f_%.3f" % [float(p.L), float(p.B), float(p.bul), float(p.qs), float(p.fe)]


## Dây chằng cột buồm: bậc thừng (ratlines) y như ShipRig._shrouds. Người leo phía ngoài mạn, mặt quay vào cột.
static func shroud(p: Dictionary, mast: Dictionary, side: float) -> LadderLine:
	var key := "s%.2f_%.0f_%s" % [float(mast.z), side, _hull_key(p)]
	if _cache.has(key):
		return _cache[key]
	var L: float = p.L
	var path := ShipLayout.shroud_path(p, mast, side)
	var base: Vector3 = path[0]
	var tip: Vector3 = path[1]
	var spread := clampf(L * 0.075, 1.5, 3.4)
	var ends: Array = []
	for f: float in [-0.5, 0.5]:
		var bz := base.z + f * spread
		var tb := ShipLayout.t_of(p, bz)
		var ry: float = ShipBuilder.deck_y(p, tb) + float(p.bul)
		ends.append([Vector3((ShipBuilder.half_breadth(p, tb, ry) + 0.16) * side, ry + 0.02, bz), tip + Vector3(0, 0, f * 0.34)])
	var a: Vector3 = ((ends[0][0] as Vector3) + (ends[1][0] as Vector3)) * 0.5
	var b: Vector3 = ((ends[0][1] as Vector3) + (ends[1][1] as Vector3)) * 0.5
	var l := LadderLine.new()
	var steps := int(base.distance_to(tip) / 0.40)
	for k in steps:
		var s := k / float(steps)
		if s > 0.965:
			break
		l.rungs.append(a.lerp(b, s))
	l.half0 = spread * 0.5
	l.half1 = 0.2
	l.out = Vector3(side, 0, 0)
	l.rad = 0.012
	l.deep = 0.012
	l.back = 0.5
	l.first_hand = 2
	l.ground = a.y
	l.top = float(mast.top_y)
	var r := float(mast.top_r)
	l.lip = Vector3(r * side, float(mast.top_y), tip.z)
	# Leo lọt giữa hai dây chằng gần tâm nhất (khe rộng hơn vai), không đứng đè lên một sợi.
	var n_sh := 4 if L < 29.0 else (5 if L < 45.0 else 7)
	if n_sh % 2 == 1:
		var f0 := 0.5 / float(n_sh - 1)
		for k in l.rungs.size():
			l.rungs[k] += Vector3(0, 0, f0 * lerpf(spread, 0.34, k / float(steps)))
	_cache[key] = l.done()
	return l


## Thang gỗ đóng vào mạn: y như ShipBuilder._ladder_mesh.
static func hull(p: Dictionary, t: float, side: float) -> LadderLine:
	var key := "h%.3f_%.0f_%s" % [t, side, _hull_key(p)]
	if _cache.has(key):
		return _cache[key]
	var l := LadderLine.new()
	var rail: float = ShipBuilder.deck_y(p, t) + float(p.bul)
	var y := maxf(-0.35, ShipBuilder.keel_y(p, t) + 0.2)
	while y < rail - 0.05:
		l.rungs.append(Vector3(side * (ShipBuilder.half_breadth(p, t, y) + 0.06), y, ShipBuilder.z_at(p, t, y)))
		y += 0.3
	var n: Vector3 = PlayerCharacter._hull_point(p, t, rail - 0.6, side)[1]
	l.out = Vector3(n.x, 0, n.z)
	l.rad = 0.0375
	l.deep = 0.065
	l.back = 0.06
	l.top = rail
	l.lip = Vector3(side * ShipBuilder.half_breadth(p, t, rail), rail, ShipBuilder.z_at(p, t, rail))
	_cache[key] = l.done()
	return l
