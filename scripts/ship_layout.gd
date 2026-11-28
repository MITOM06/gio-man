class_name ShipLayout
extends RefCounted
## Bố trí boong tàu: một nguồn duy nhất cho cả phần dựng hình (ShipBuilder) và phần
## điều khiển nhân vật trên tàu. Mọi toạ độ là cục bộ của tàu: mũi -Z, mạn phải +X, mặt nước y = 0.
## p = ShipBuilder.profile(spec).

const HOLD_HEADROOM := 2.25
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


## Miệng hầm xuống khoang dưới (giữa boong).
static func hatch_pos(p: Dictionary) -> Vector3:
	# Thuyền nhỏ một cột buồm (cột ở t = 0,40): dời miệng hầm ra sau cột cho khỏi chạm chân cột.
	var t := 0.53 if float(p.L) < 20.0 else 0.36
	return Vector3(0.0, ShipBuilder.deck_y(p, t), z_of(p, t))


static func hatch_size(p: Dictionary) -> Vector2:
	return Vector2(float(p.B) * 0.22, float(p.L) * 0.07)


## Sàn khoang dưới (phẳng).
static func hold_y(p: Dictionary) -> float:
	return ShipBuilder.deck_y(p, 0.5) - HOLD_HEADROOM


## Khoảng t của khoang dưới: từ sau mũi tới sát đuôi (khoang thuyền trưởng ở cuối).
static func hold_range(_p: Dictionary) -> Vector2:
	return Vector2(0.20, 0.95)


## Nửa bề ngang đi được trong khoang tại z (tính ở tầm đầu gối, đã trừ vách lót).
static func hold_half_width(p: Dictionary, z: float) -> float:
	var t := t_of(p, z)
	return maxf(0.3, ShipBuilder.half_breadth(p, t, hold_y(p) + 0.6) - 0.45)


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
	var base := maxf(floor_y(p, from.x, from.z), from.y)
	var tries: Array = [Vector2(from.x + d.x, from.z + d.y), Vector2(from.x + d.x, from.z), Vector2(from.x, from.z + d.y)]
	var rng := deck_range(p)
	for c: Vector2 in tries:
		var t: float = c.y / float(p.L) + 0.5
		if t < rng.x or t > rng.y:
			continue
		if absf(c.x) > deck_half_width(p, c.y):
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


## Đi trong khoang dưới.
static func move_in_hold(p: Dictionary, from: Vector3, d: Vector2) -> Vector3:
	var rng := hold_range(p)
	var z := clampf(from.z + d.y, z_of(p, rng.x) + 0.4, z_of(p, rng.y) - 0.4)
	var hw := hold_half_width(p, z)
	var x := clampf(from.x + d.x, -hw, hw)
	return Vector3(x, hold_y(p), z)


## Chỗ đứng trong khoang ngay dưới miệng hầm.
static func hold_entry(p: Dictionary) -> Vector3:
	var h := hatch_pos(p)
	return Vector3(0.0, hold_y(p), h.z + hatch_size(p).y * 0.5 + 0.6)
