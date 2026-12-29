class_name HouseRooms
extends RefCounted
## AQ1 (28/12): chia phòng trong nhà dân. Khang: nhà to hơn, nhà giàu siêu to, nhiều phòng.
## Mỗi tầng trả {"zones": [{"r": Rect2, "t": kiểu phòng của HouseKit.THEMES}], "parts": [vách ngăn]}, toạ độ tầng: gốc giữa sàn, +Z ra cửa chính.
## Vách: {"x": true nếu chạy dọc Z, "at": toạ độ tim vách, "a", "b": hai đầu, "gaps": [[tâm, nửa rộng], ...] khung cửa không cánh}.
## Vách không bao giờ rơi vào cửa sổ: cửa sổ nằm giữa đoạn tường 2 m, vách đặt ở mối nối hai đoạn.

const T := 0.14            # dày vách
const HEAD := 2.18         # cao khung cửa trong nhà
const HALL := 2.9          # nửa bề ngang sảnh dinh thự

static var _cache := {}


static func of(h: Dictionary, f: int) -> Dictionary:
	var key := "%s|%d|%d|%d|%d|%d" % [h["id"], f, h["W"], h["D"], h["floors"], h["variant"]]
	if not _cache.has(key):
		_cache[key] = _manor(h, f) if HouseShell.manor(h) else _plain(h, f)
	return _cache[key]


static func _plain(h: Dictionary, f: int) -> Dictionary:
	var hx := float(h["W"]) * 0.5 - 0.2
	var hz := float(h["D"]) * 0.5 - 0.2
	var one := {"zones": [{"r": Rect2(-hx, -hz, hx * 2.0, hz * 2.0), "t": HouseKit.theme(h, f)}], "parts": []}
	if float(h["W"]) * float(h["D"]) < 60.0 or int(h["variant"]) in [38, 41, 42, 43]:
		return one
	# Nhà lớn: phòng ngoài (phía cửa chính) và phòng trong. Vách tránh chân thang.
	var at := 1.0 if int(h["D"]) >= 10 else 0.0
	if at == 0.0 and f < int(h["floors"]) - 1:      # chân thang ở ngay chỗ vách
		return one
	var k := absi(hash(str(h["id"]) + "trong%d" % f))
	var back: Array = HouseKit.UPPER[HouseKit.rank(h)]
	var t: String = back[k % back.size()]
	if f > 0 and t == HouseKit.theme(h, f):
		t = back[(k + 1) % back.size()]
	return {"zones": [{"r": Rect2(-hx, at + T * 0.5, hx * 2.0, hz - at - T * 0.5), "t": HouseKit.theme(h, f)},
			{"r": Rect2(-hx, -hz, hx * 2.0, at - T * 0.5 + hz), "t": t}],
		"parts": [{"x": false, "at": at, "a": -hx, "b": hx, "gaps": [[0.55, 0.56]]}]}


## Dinh thự: sảnh giữa có thang rộng, hai cánh. Trệt: phòng khách, phòng ăn (trái), thư phòng, kho, bếp (phải).
## Lầu: hành lang quanh lỗ thang, phòng ngủ trẻ con + phòng khách ngủ (trái), phòng ngủ chính ăn thông phòng báu, phòng ngủ phụ (phải), thư viện phía trước.
static func _manor(h: Dictionary, f: int) -> Dictionary:
	var hx := float(h["W"]) * 0.5 - 0.2
	var hz := float(h["D"]) * 0.5 - 0.2
	var o := HALL + T                     # mép trong của hai cánh
	var t2 := T * 0.5
	var L := func(z0: float, z1: float, t: String) -> Dictionary: return {"r": Rect2(-hx, z0, hx - o, z1 - z0), "t": t}
	var R := func(z0: float, z1: float, t: String) -> Dictionary: return {"r": Rect2(o, z0, hx - o, z1 - z0), "t": t}
	var xl := -(o + hx) * 0.5
	var wall_l := {"x": true, "at": -HALL - t2, "a": -hz, "b": hz}
	var wall_r := {"x": true, "at": HALL + t2, "a": -hz, "b": hz}
	var mid_l := {"x": false, "at": 0.0, "a": -hx, "b": -HALL, "gaps": [[xl, 0.62]]}
	var r1 := {"x": false, "at": 0.93, "a": HALL, "b": hx, "gaps": []}
	var r2 := {"x": false, "at": -1.27, "a": HALL, "b": hx, "gaps": []}
	if f == 0:
		wall_l["gaps"] = [[-4.45, 0.62], [4.0, 0.70]]
		wall_r["gaps"] = [[-4.45, 0.62], [-0.17, 0.52], [4.0, 0.70]]
		return {"zones": [{"r": Rect2(-HALL, -hz, HALL * 2.0, hz * 2.0), "t": "m_sanh"}, L.call(t2, hz, "m_khach"), L.call(-hz, -t2, "m_an"),
				R.call(0.93 + t2, hz, "m_sach"), R.call(-1.27 + t2, 0.93 - t2, "m_kho"), R.call(-hz, -1.27 - t2, "m_bep")],
			"parts": [wall_l, wall_r, mid_l, r1, r2]}
	mid_l["gaps"] = []
	wall_l["gaps"] = [[-4.45, 0.55], [1.55, 0.52]]
	wall_r["gaps"] = [[-4.45, 0.55], [1.62, 0.52]]
	r1["gaps"] = [[(o + hx) * 0.5 + 0.6, 0.48]]
	return {"zones": [{"r": Rect2(-HALL, -hz, HALL * 2.0, hz + 2.4), "t": "m_gac"}, {"r": Rect2(-HALL, 2.4 + T, HALL * 2.0, hz - 2.4 - T), "t": "m_thu_vien"},
			L.call(t2, hz, "m_ngu"), L.call(-hz, -t2, "m_con"), R.call(0.93 + t2, hz, "m_chinh"), R.call(-1.27 + t2, 0.93 - t2, "m_bau"), R.call(-hz, -1.27 - t2, "m_ngu")],
		"parts": [wall_l, wall_r, {"x": false, "at": 2.4 + t2, "a": -HALL, "b": HALL, "gaps": [[0.6, 0.62]]}, mid_l, r1, r2]}


## Những khúc đặc của một vách (chừa khung cửa).
static func solid(p: Dictionary) -> Array:
	var out: Array = []
	var a := float(p["a"])
	for g: Array in (p["gaps"] as Array) + [[float(p["b"]) + 1.0, 1.0]]:
		var b := float(g[0]) - float(g[1])
		if b > a + 0.01:
			out.append(Rect2(float(p["at"]) - T * 0.5, a, T, b - a) if p["x"] else Rect2(a, float(p["at"]) - T * 0.5, b - a, T))
		a = float(g[0]) + float(g[1])
	return out


## Có vách ngăn chắn giữa hai điểm cùng tầng không (toạ độ nhà, x và z).
static func hides(h: Dictionary, f: int, a: Vector2, b: Vector2) -> bool:
	for p: Dictionary in of(h, f)["parts"]:
		var da: float = (a.x if p["x"] else a.y) - float(p["at"])
		var db: float = (b.x if p["x"] else b.y) - float(p["at"])
		if da * db >= 0.0:
			continue
		var c := a.lerp(b, da / (da - db))
		var u: float = c.y if p["x"] else c.x
		if u < float(p["a"]) - 0.1 or u > float(p["b"]) + 0.1:
			continue
		if not (p["gaps"] as Array).any(func(g: Array) -> bool: return absf(u - float(g[0])) < float(g[1])):
			return true
	return false


## Phòng thứ mấy đang chứa điểm này (-1: trong khung cửa).
static func at(h: Dictionary, f: int, p: Vector2) -> int:
	var zones: Array = of(h, f)["zones"]
	for i in zones.size():
		if (zones[i]["r"] as Rect2).has_point(p):
			return i
	return -1
