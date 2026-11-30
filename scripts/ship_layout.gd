class_name ShipLayout
extends RefCounted
## Bố trí boong tàu: một nguồn duy nhất cho cả phần dựng hình (ShipBuilder) và phần
## điều khiển nhân vật trên tàu. Mọi toạ độ là cục bộ của tàu: mũi -Z, mạn phải +X, mặt nước y = 0.
## p = ShipBuilder.profile(spec).

const DECK_H := 2.8             # sàn tới sàn giữa hai tầng
const FLOOR_T := 0.12           # độ dày sàn
const STAIR_W := 1.1
const STAIR_RUN := 3.64         # chiều dài cầu thang đo dọc tàu
const STEP_MAX := 0.5           # chênh cao tối đa một bước chân
const TOP_FRAC := 0.62          # chòi quan sát nằm ở 62% chiều cao cột buồm


static func t_of(p: Dictionary, z: float) -> float:
	return clampf(z / float(p.L) + 0.5, 0.0, 1.0)


static func z_of(p: Dictionary, t: float) -> float:
	return (t - 0.5) * float(p.L)


## Chiều dài cầu thang lên lầu lái (dọc thân tàu, nằm ngay TRƯỚC bậc qs).
static func stair_len(p: Dictionary) -> float:
	return maxf(1.2, float(p.qh) * 1.4)


## Chiều dài cầu thang lên boong mũi (nằm ngay SAU bậc fe). 0 nếu tàu không có boong mũi.
static func fore_stair_len(p: Dictionary) -> float:
	if float(p.fe) <= 0.0:
		return 0.0
	return maxf(1.0, float(p.fh) * 1.4)


## Cầu thang nằm hai bên mạn: từ |x| = stair_inner ra tới lan can. Ở giữa là vách có cửa.
static func stair_inner(p: Dictionary, t: float) -> float:
	return float(p.B) * 0.5 * ShipBuilder.plan(t) * 0.45


## Độ cao mặt boong tại (x, z), có tính dốc cầu thang.
static func floor_y(p: Dictionary, x: float, z: float) -> float:
	var t := t_of(p, z)
	var L: float = p.L
	var qs: float = p.qs
	var sl := stair_len(p) / L
	if t < qs and t > qs - sl and absf(x) >= stair_inner(p, t):
		var low := ShipBuilder.deck_y(p, t)
		var high := ShipBuilder.deck_y(p, qs + 0.001)
		return lerpf(low, high, (t - (qs - sl)) / sl)
	var fe: float = p.fe
	if fe > 0.0:
		var fl := fore_stair_len(p) / L
		if t > fe and t < fe + fl and absf(x) >= stair_inner(p, t):
			var high2 := ShipBuilder.deck_y(p, fe - 0.001)
			var low2 := ShipBuilder.deck_y(p, t)
			return lerpf(high2, low2, (t - fe) / fl)
	return ShipBuilder.deck_y(p, t)


## Giới hạn ngang cho nhân vật đứng trên boong tại z (đã trừ lan can).
static func deck_half_width(p: Dictionary, z: float) -> float:
	var t := t_of(p, z)
	return maxf(0.0, ShipBuilder.half_breadth(p, t, ShipBuilder.deck_y(p, t)) - 0.35)


## Khoảng t mà nhân vật đi được trên boong.
static func deck_range(_p: Dictionary) -> Vector2:
	return Vector2(0.07, 0.975)


## Chỗ đứng cầm lái.
static func helm_pos(p: Dictionary) -> Vector3:
	var t := 0.84
	return Vector3(0.0, ShipBuilder.deck_y(p, 0.86), z_of(p, t) + 0.9)


## Danh sách cột buồm: { z, r, deck, top_y, top_r, height }.
static func masts(p: Dictionary, count: int) -> Array:
	var out: Array = []
	var r: float = 0.12 + float(p.L) * 0.006
	for d: Dictionary in ShipBuilder._mast_defs(p, count):
		var t: float = d.t
		var hd := ShipBuilder.deck_y(p, t)
		out.append({
			"z": z_of(p, t), "r": r, "deck": hd, "height": float(d.h),
			"top_y": hd + float(d.h) * TOP_FRAC, "top_r": clampf(float(p.B) * 0.13, 0.9, 1.5),
		})
	return out


## Đường leo dây chằng: từ lan can (chân) lên mép chòi quan sát (đỉnh). side = -1 trái, +1 phải.
static func shroud_path(p: Dictionary, mast: Dictionary, side: float) -> Array:
	var z: float = float(mast.z) + 1.5
	var t := t_of(p, z)
	var ry: float = ShipBuilder.deck_y(p, t) + float(p.bul)
	var hx: float = ShipBuilder.half_breadth(p, t, ry)
	var base := Vector3(hx * side, ry, z)
	var top := Vector3(float(mast.top_r) * 0.8 * side, float(mast.top_y), float(mast.z) + 0.3)
	return [base, top]


## Chỗ đứng trên boong ngay dưới chân dây chằng (nơi bắt đầu leo).
static func shroud_foot(p: Dictionary, mast: Dictionary, side: float) -> Vector3:
	var z: float = float(mast.z) + 1.5
	var hw := deck_half_width(p, z)
	return Vector3(hw * side, floor_y(p, hw * side, z), z)


## Chỗ lên xuống tàu ở giữa mạn. side = -1 trái, +1 phải.
static func gangway(p: Dictionary, side: float) -> Vector3:
	var z := z_of(p, 0.55)
	var hw := deck_half_width(p, z)
	return Vector3(hw * side, floor_y(p, hw * side, z), z)


## Đi trên boong: thử dịch chuyển d (x, z) từ vị trí from, trượt dọc lan can / vách bậc nếu bị chặn.
## Trả về vị trí mới với y = mặt boong tại đó.
static func move_on_deck(p: Dictionary, mast_list: Array, from: Vector3, d: Vector2) -> Vector3:
	from = off_hole(p, from)
	var base := maxf(floor_y(p, from.x, from.z), from.y)
	var tries: Array = [Vector2(from.x + d.x, from.z + d.y), Vector2(from.x + d.x, from.z), Vector2(from.x, from.z + d.y)]
	var rng := deck_range(p)
	for c: Vector2 in tries:
		var t: float = c.y / float(p.L) + 0.5
		if t < rng.x or t > rng.y:
			continue
		if absf(c.x) > deck_half_width(p, c.y) or in_hole(p, c.x, c.y):
			continue
		var fy := floor_y(p, c.x, c.y)
		if fy - base > 0.5:
			continue
		var blocked := false
		for m: Dictionary in mast_list:
			if Vector2(c.x - float(m.get("x", 0.0)), c.y - float(m.z)).length() < float(m.r) + 0.3:
				blocked = true
				break
		if blocked:
			continue
		return Vector3(c.x, fy, c.y)
	return Vector3(from.x, floor_y(p, from.x, from.z), from.z)


# =====================================================================
# Các tầng dưới boong. Tầng 0 = boong chính, tầng i = sàn ở F - 2,8*i.
# =====================================================================

static var _cache := {}


static func level_y(p: Dictionary, i: int) -> float:
	return float(p.F) - DECK_H * i


## Mọi thứ tính một lần cho mỗi cỡ tàu: { stairs, ranges, rooms, walls }.
static func _plan(p: Dictionary) -> Dictionary:
	var key := "%s|%s|%s|%d" % [p.L, p.B, p.F, int(p.n)]
	if _cache.has(key):
		return _cache[key]
	var n: int = p.n
	var L: float = p.L
	var zc := z_of(p, 0.53 if L < 20.0 else 0.40)
	var cx := clampf(float(p.B) * 0.17, 1.15, 2.7)
	var stair_list: Array = []
	for i in range(1, n + 1):
		# Tầng lẻ: thang bên phải, đi xuống về phía đuôi. Tầng chẵn: bên trái, xuống về phía mũi.
		var side := 1.0 if i % 2 == 1 else -1.0
		var fore := zc - STAIR_RUN * 0.5
		var aft := zc + STAIR_RUN * 0.5
		stair_list.append({
			"i": i, "x0": cx * side - STAIR_W * 0.5, "x1": cx * side + STAIR_W * 0.5,
			"z_top": fore if side > 0.0 else aft, "z_bot": aft if side > 0.0 else fore,
		})

	var ranges: Array = [Vector2.ZERO]
	for i in range(1, n + 1):
		var t0 := 0.14
		while t0 < 0.5 and _half_raw(p, t0, i) < 0.9:
			t0 += 0.01
		var t1 := 0.95
		while t1 > 0.5 and _half_raw(p, t1, i) < 0.9:
			t1 -= 0.01
		ranges.append(Vector2(z_of(p, t0), z_of(p, t1)))

	# Hai vách chuẩn: trước cầu thang (a) và sau cầu thang (b).
	var a := zc - STAIR_RUN * 0.5 - 1.4
	var b := maxf(zc + STAIR_RUN * 0.5 + 1.4, z_of(p, 0.70))
	var table: Array = [
		[["ngu", "kho", "cabin"]],
		[["ngu", "bep", "cabin"], ["thuoc_sung", "kho", "giam"]],
		[["phao", "", "cabin"], ["ngu", "bep", "giam"], ["thuoc_sung", "kho", ""]],
		[["phao", "", "cabin"], ["phao", "", "bep"], ["ngu", "", "giam"], ["thuoc_sung", "kho", ""]],
	]
	var room_list: Array = []
	var wall_list: Array = []
	var mast_r: float = 0.12 + L * 0.006
	for i in range(1, n + 1):
		var r: Vector2 = ranges[i]
		var kinds: Array = table[n - 1][i - 1]
		# Ô trống "" = phòng bên cạnh kéo dài sang.
		var spans: Array = []
		if kinds[1] == "" and kinds[2] == "":
			spans = [[kinds[0], r.x, r.y]]
		elif kinds[1] == "":
			spans = [[kinds[0], r.x, b], [kinds[2], b, r.y]]
		elif kinds[2] == "":
			spans = [[kinds[0], r.x, a], [kinds[1], a, r.y]]
		else:
			spans = [[kinds[0], r.x, a], [kinds[1], a, b], [kinds[2], b, r.y]]
		for k in spans.size():
			room_list.append({"level": i, "kind": spans[k][0], "z0": spans[k][1], "z1": spans[k][2]})
			if k > 0:
				var wz: float = spans[k][1]
				var hw := _half_raw(p, t_of(p, wz), i)
				wall_list.append({"level": i, "z": wz, "door": maxf(clampf(hw * 0.35, 0.9, 1.8), mast_r + 1.3)})

	var out := {"stairs": stair_list, "ranges": ranges, "rooms": room_list, "walls": wall_list}
	_cache[key] = out
	return out


static func stairs(p: Dictionary) -> Array:
	return _plan(p).stairs


static func rooms(p: Dictionary) -> Array:
	return _plan(p).rooms


static func walls(p: Dictionary) -> Array:
	return _plan(p).walls


## Khoảng z đi được của tầng i (i >= 1).
static func level_range(p: Dictionary, i: int) -> Vector2:
	return _plan(p).ranges[i]


static func _half_raw(p: Dictionary, t: float, i: int) -> float:
	return ShipBuilder.half_breadth(p, t, level_y(p, i) + 0.6) - 0.45


## Nửa bề ngang đi được ở tầng i tại z (đã trừ vách lót).
static func hold_half_width(p: Dictionary, z: float, i := 1) -> float:
	return maxf(0.3, _half_raw(p, t_of(p, z), i))


## Tầng đang đứng (0 = boong chính) suy ra từ độ cao.
static func deck_of(p: Dictionary, pos: Vector3) -> int:
	if pos.y > level_y(p, 1) + DECK_H * 0.5:
		return 0
	return clampi(roundi((float(p.F) - pos.y) / DECK_H), 1, int(p.n))


static func room_at(p: Dictionary, pos: Vector3) -> Dictionary:
	var i := deck_of(p, pos)
	for r: Dictionary in rooms(p):
		if int(r.level) == i and pos.z >= float(r.z0) and pos.z <= float(r.z1):
			return r
	return {}


## Đầu trên của cầu thang thứ nhất (trên boong chính).
static func hatch_pos(p: Dictionary) -> Vector3:
	var s: Dictionary = stairs(p)[0]
	var x: float = (float(s.x0) + float(s.x1)) * 0.5
	return Vector3(x, ShipBuilder.deck_y(p, t_of(p, s.z_top)), float(s.z_top))


static func hatch_size(p: Dictionary) -> Vector2:
	var s: Dictionary = stairs(p)[0]
	return Vector2(STAIR_W, absf(float(s.z_bot) - float(s.z_top)))


## Chỗ đứng ở tầng 1 ngay chân cầu thang.
static func hold_entry(p: Dictionary) -> Vector3:
	var s: Dictionary = stairs(p)[0]
	return Vector3((float(s.x0) + float(s.x1)) * 0.5, level_y(p, 1), float(s.z_bot) + 0.7)


## Miệng cầu thang trên boong chính (người và vật không được đứng vào).
static func in_hole(p: Dictionary, x: float, z: float) -> bool:
	var s: Dictionary = stairs(p)[0]
	return x > float(s.x0) - 0.1 and x < float(s.x1) + 0.1 \
		and z > minf(s.z_top, s.z_bot) + 0.05 and z < maxf(s.z_top, s.z_bot) + 0.1


static func off_hole(p: Dictionary, pos: Vector3) -> Vector3:
	if not in_hole(p, pos.x, pos.z) or pos.y < level_y(p, 1) + DECK_H * 0.5:
		return pos
	var s: Dictionary = stairs(p)[0]
	var x := float(s.x0) - 0.35
	return Vector3(x, floor_y(p, x, pos.z), pos.z)


## Cầu thang mà điểm pos đang nằm trong ô thang (theo cả chiều cao). {} nếu không.
static func stair_at(p: Dictionary, pos: Vector3) -> Dictionary:
	for s: Dictionary in stairs(p):
		if pos.x < float(s.x0) or pos.x > float(s.x1):
			continue
		if pos.z < minf(s.z_top, s.z_bot) or pos.z > maxf(s.z_top, s.z_bot):
			continue
		var i: int = s.i
		var upper: float = floor_y(p, pos.x, float(s.z_top)) if i == 1 else level_y(p, i - 1)
		if pos.y >= level_y(p, i) - STEP_MAX and pos.y <= upper + STEP_MAX:
			return s
	return {}


static func _ramp_y(p: Dictionary, s: Dictionary, x: float, z: float) -> float:
	var i: int = s.i
	var upper: float = floor_y(p, x, float(s.z_top)) if i == 1 else level_y(p, i - 1)
	var k := clampf((z - float(s.z_top)) / (float(s.z_bot) - float(s.z_top)), 0.0, 1.0)
	return lerpf(upper, level_y(p, i), k)


## Độ cao mặt đi được tại (x, z) khi đang ở độ cao cur_y. NAN = không đặt chân được.
static func _surface(p: Dictionary, x: float, z: float, cur_y: float, below_ok: bool, stairs_ok := true) -> float:
	var s := stair_at(p, Vector3(x, cur_y, z))
	if not s.is_empty():
		if not stairs_ok:
			return NAN
		var ry := _ramp_y(p, s, x, z)
		# Đứng ở tầng trên thì đây là lỗ, ở tầng dưới thì là gầm thang: chỉ bước vào từ hai đầu.
		return ry if below_ok and absf(ry - cur_y) <= STEP_MAX else NAN
	if not below_ok and in_hole(p, x, z):
		return NAN
	var i := deck_of(p, Vector3(x, cur_y, z))
	return floor_y(p, x, z) if i == 0 else level_y(p, i)


## Bước đi trên tàu, mọi tầng: thử dịch d (x, z) từ from, trượt dọc vách nếu bị chặn.
## deck_ob: vật cản boong chính [{x, z, r}]; hold_ob: vật cản các tầng [{level, x, z, r}].
## below_ok = false: miệng cầu thang bị chặn (tàu không phải của mình).
## stairs_ok = false: không bước vào cầu thang (người máy đang đi trong một tầng); đang ở trên thang thì vẫn đi tiếp.
static func walk(p: Dictionary, deck_ob: Array, hold_ob: Array, from: Vector3, d: Vector2, below_ok: bool, stairs_ok := true) -> Vector3:
	var on_stair := not stair_at(p, from).is_empty()
	stairs_ok = stairs_ok or on_stair
	var cur_deck := deck_of(p, from)
	for c: Vector2 in [Vector2(from.x + d.x, from.z + d.y), Vector2(from.x + d.x, from.z), Vector2(from.x, from.z + d.y)]:
		if c.is_equal_approx(Vector2(from.x, from.z)):
			continue
		var y := _surface(p, c.x, c.y, from.y, below_ok, stairs_ok)
		if is_nan(y) or y - from.y > STEP_MAX:
			continue
		var to := Vector3(c.x, y, c.y)
		# Rơi khỏi bậc boong thì được, còn trong thang và dưới khoang thì không có chỗ hụt.
		if (on_stair or cur_deck > 0) and from.y - y > STEP_MAX:
			continue
		var i := deck_of(p, to)
		if not stair_at(p, to).is_empty():
			return to
		var slid: Variant = _slide(deck_ob if i == 0 else hold_ob, -1 if i == 0 else i, from, to)
		if slid == null:
			continue
		var q: Vector3 = slid
		if not q.is_equal_approx(to):
			# Trượt quanh vật cản tròn: tính lại độ cao tại chỗ mới.
			q.y = _surface(p, q.x, q.z, from.y, below_ok)
			if is_nan(q.y) or q.y - from.y > STEP_MAX or ((on_stair or cur_deck > 0) and from.y - q.y > STEP_MAX):
				continue
		if i == 0:
			var t := t_of(p, q.z)
			var rng := deck_range(p)
			if t < rng.x or t > rng.y or absf(q.x) > deck_half_width(p, q.z):
				continue
		else:
			var r := level_range(p, i)
			if q.z < r.x + 0.3 or q.z > r.y - 0.3 or absf(q.x) > hold_half_width(p, q.z, i):
				continue
			if _through_wall(p, i, from, q):
				continue
		return q
	var stay := _surface(p, from.x, from.z, from.y, below_ok)
	return Vector3(from.x, from.y if is_nan(stay) else stay, from.z)


## Vật cản tròn: đụng thì đẩy ra mép để đi vòng qua; kẹt giữa hai vật thì trả null.
## Chỉ tính khi bước làm ta lại gần thêm (lỡ đứng trong thì vẫn bước ra được).
static func _slide(list: Array, level: int, from: Vector3, to: Vector3) -> Variant:
	var at := Vector2(from.x, from.z)
	var out := Vector2(to.x, to.z)
	var near: Array = []
	for m: Dictionary in list:
		if level >= 0 and int(m.get("level", 1)) != level:
			continue
		var c := Vector2(float(m.get("x", 0.0)), float(m.z))
		var radius := float(m.r) + 0.3
		if c.distance_to(out) > radius + 0.5:
			continue
		near.append([c, radius])
		var d := out.distance_to(c)
		if d < radius and d < at.distance_to(c):
			var dir := (out - c) / d if d > 0.001 else (at - c).normalized()
			out = c + dir * (radius + 0.001)
	for n: Array in near:
		var d2 := out.distance_to(n[0])
		if d2 < float(n[1]) and d2 < at.distance_to(n[0]) - 0.001:
			return null
	return Vector3(out.x, to.y, out.y)


static func _through_wall(p: Dictionary, i: int, from: Vector3, to: Vector3) -> bool:
	for w: Dictionary in walls(p):
		if int(w.level) != i:
			continue
		var wz: float = w.z
		if ((from.z - wz) * (to.z - wz) <= 0.0 or absf(to.z - wz) < 0.25) and absf(to.x) > float(w.door) - 0.25:
			return true
	return false


# =====================================================================
# Vỏ tàu như một khối đặc (cho người bơi / lặn / lội không đi xuyên thân tàu).
# =====================================================================

## Tham số t (0 = mũi, 1 = đuôi) của điểm cục bộ l trên thân tàu, tính cả độ vát mũi / đuôi (z_at).
static func hull_t(p: Dictionary, l: Vector3) -> float:
	var t := t_of(p, l.z)
	for i in 3:
		t = clampf(t - (ShipBuilder.z_at(p, t, l.y) - l.z) / float(p.L), 0.0, 1.0)
	return t


const _HULL_K := [-1.0, -0.7, -0.35, 0.0, 0.35, 0.7, 1.0]


## Đỉnh khối vỏ tại t: mép lan can, hoặc (below_deck) ngay dưới mặt boong.
static func _hull_top(p: Dictionary, t: float, below_deck: bool) -> float:
	return ShipBuilder.deck_y(p, t) + (-0.2 if below_deck else float(p.bul))


## Nửa bề ngang mà tâm quả cầu bán kính r tại độ cao y, dọc z phải giữ để không chạm vỏ; -1 = không chạm theo chiều cao / hai đầu.
static func _hull_need(p: Dictionary, y: float, z: float, r: float, below_deck: bool) -> float:
	var need := -1.0
	for k: float in _HULL_K:
		var dy := k * r
		var yy := y + dy
		var t := hull_t(p, Vector3(0.0, yy, z))
		if yy < ShipBuilder.keel_y(p, t) or yy > _hull_top(p, t, below_deck):
			continue
		# Ngoài hai đầu tàu (ở độ cao này) thì không có vỏ.
		if z < ShipBuilder.z_at(p, 0.0, yy) or z > ShipBuilder.z_at(p, 1.0, yy):
			continue
		need = maxf(need, ShipBuilder.half_breadth(p, t, yy) + sqrt(maxf(r * r - dy * dy, 0.0)))
	return need


## Một quả cầu (tâm l cục bộ tàu, bán kính r) chạm vỏ thì trả khoảng phải dời theo 4 hướng
## [sang mạn sx, xuống dưới sống tàu, ra sau đuôi, ra trước mũi]; không chạm thì [].
static func _hull_clear(p: Dictionary, l: Vector3, r: float, below_deck: bool, sx: float) -> Array:
	if absf(l.x) > float(p.B) * 0.5 + r + 0.2:
		return []
	if l.y < -float(p.D) - r or l.y > float(p.F) * 1.2 + float(p.qh) + float(p.bul) + r:
		return []
	var need := _hull_need(p, l.y, l.z, r, below_deck)
	if need < 0.0 or absf(l.x) >= need:
		return []
	var side := need - sx * l.x
	# Xuống dưới: độ cao gần nhất phía dưới mà quả cầu lọt qua (vỏ hẹp dần về sống tàu).
	var ax := absf(l.x)
	var lo := -float(p.D) - r - 0.05
	var hi := l.y
	for i in 12:
		var mid := (lo + hi) * 0.5
		if _hull_need(p, mid, l.z, r, below_deck) <= ax:
			lo = mid
		else:
			hi = mid
	var down := l.y - lo
	# Ra sau đuôi / trước mũi: đuôi, mũi vát theo độ cao nên lấy chỗ nhô nhất trong tầm quả cầu.
	var z_aft := -INF
	var z_fore := INF
	for k: float in _HULL_K:
		var yy := l.y + k * r
		z_aft = maxf(z_aft, ShipBuilder.z_at(p, 1.0, yy))
		z_fore = minf(z_fore, ShipBuilder.z_at(p, 0.0, yy))
	return [side, down, maxf(0.0, z_aft + r - l.z), maxf(0.0, l.z - (z_fore - r))]


## Một quả cầu chạm vỏ: vectơ đẩy ra ngắn nhất (cục bộ tàu), không chạm thì ZERO.
static func hull_push(p: Dictionary, l: Vector3, r: float, below_deck := false) -> Vector3:
	return hull_push_body(p, [l], r, below_deck)


## Cả thân người (nhiều quả cầu, pts[0] là tâm, cục bộ tàu) chạm vỏ: chọn MỘT hướng thoát chung
## (sang mạn phía tâm đang đứng, xuống dưới sống tàu, ra sau đuôi, ra trước mũi) sao cho quãng dời là ngắn nhất
## mà mọi quả cầu đều ra khỏi vỏ. Không chạm thì ZERO. Chọn chung một hướng để người không bị một quả cầu
## lẻ (chân chạm sống mũi chẳng hạn) lôi tuột xuống gầm tàu.
## down_w: hệ số "ngại" hướng xuống (người nổi trên mặt nước thì không bị dìm xuống gầm tàu: để lớn).
static func hull_push_body(p: Dictionary, pts: Array, r: float, below_deck := false, down_w := 2.0) -> Vector3:
	var c: Vector3 = pts[0]
	var sx := signf(c.x) if absf(c.x) > 0.001 else 1.0
	var need := [0.0, 0.0, 0.0, 0.0]
	var hit := false
	for l: Vector3 in pts:
		var cl := _hull_clear(p, l, r, below_deck, sx)
		if cl.is_empty():
			continue
		hit = true
		for i in 4:
			need[i] = maxf(float(need[i]), float(cl[i]))
	if not hit:
		return Vector3.ZERO
	var dirs := [Vector3(sx, 0, 0), Vector3.DOWN, Vector3(0, 0, 1), Vector3(0, 0, -1)]
	var bi := 0
	for i in range(1, 4):
		if float(need[i]) * (down_w if i == 1 else 1.0) < float(need[bi]):
			bi = i
	return (dirs[bi] as Vector3) * (float(need[bi]) + 0.002)


## Camera đặt được ở q không, khi nhân vật đứng tại at (dưới boong) và q nối từ prev.
static func cam_ok(p: Dictionary, at: Vector3, prev: Vector3, q: Vector3) -> bool:
	var i := maxi(1, deck_of(p, at))
	var lo := level_y(p, i)
	var hi := float(p.F) if i == 1 else level_y(p, i - 1)
	var s := stair_at(p, at)
	if not s.is_empty():
		# Trên cầu thang: nhìn được cả hai tầng qua miệng thang.
		var si: int = s.i
		lo = level_y(p, si)
		hi = float(p.F) + 2.0 if si == 1 else (float(p.F) if si == 2 else level_y(p, si - 2))
	var r := level_range(p, i)
	if q.y < lo + 0.3 or q.y > hi - 0.25 or q.z < r.x - 0.2 or q.z > r.y + 0.2:
		return false
	if absf(q.x) > ShipBuilder.half_breadth(p, t_of(p, q.z), q.y) - 0.35:
		return false
	for w: Dictionary in walls(p):
		if int(w.level) == i and (prev.z - float(w.z)) * (q.z - float(w.z)) <= 0.0:
			if absf(q.x) > float(w.door) - 0.15 or q.y > lo + 2.25:
				return false
	return true
