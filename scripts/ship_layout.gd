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
const CABIN_MIN_H := 2.0        # khoang dưới lầu lái phải cao ít nhất chừng này (sàn tới mặt lầu lái) mới vào được
const DOOR_OPEN := 0.85         # cửa mở quá chừng này mới đi qua được
const HATCH_TOP := 2.1          # [F] Xuống hầm: đứng quanh đoạn đầu miệng hầm dài chừng này (m)
const COAMING_H := 0.4          # gờ chắn nước quanh miệng hầm cao chừng này (đầu lối xuống chỉ là ngưỡng thấp)
const BOWSPRIT_STEEVE := 0.38  # góc ngóc của xà mũi (rad, ~22°)
const STERN_L := 32.0           # tàu dài từ cỡ này có hai pháo đuôi (scripts/ship_builder.gd)

# Tiện nghi theo cỡ tàu (AE2): tàu thật càng nhỏ càng ít chỗ. Một chỗ duy nhất, mọi nơi khác hỏi qua amenities().
#                      nhỏ (< 29 m)         vừa (< 45 m)             lớn
#   súng đuổi ở mũi    không                có                       có
#   pháo đuôi          không                có (từ STERN_L)          có
#   phòng ngủ lính     không                có                       có
#   trạm xá            2 chiếu trong kho    giường kê trong khoang   khu riêng có vách (+ phòng thuyền phó)
const MID_L := 29.0             # tàu dài từ cỡ này là cỡ vừa
const BIG_L := 45.0             # tàu dài từ cỡ này là tàu lớn
const BAY_HALL := 1.9           # khoảng đệm giữa vách khoang và vách trước khu trạm xá / thuyền phó
const BAY_DOOR_X := 1.45        # tâm hai cửa (trạm xá bên phải x > 0, thuyền phó bên trái x < 0)
const BAY_DOOR_HW := 0.6        # nửa bề rộng cửa


static func size_of(p: Dictionary) -> int:
	var L: float = p.L
	return 0 if L < MID_L else (1 if L < BIG_L else 2)


static func amenities(p: Dictionary) -> Dictionary:
	var k := size_of(p)
	return {"size": k, "bow_guns": k >= 1, "stern_guns": float(p.L) >= STERN_L, "bunks": k >= 1,
		"cots": k >= 1, "sick_bay": k >= 2}


## Khu trạm xá + phòng thuyền phó của tàu lớn: tầng 1, đuôi tàu, chia đôi bằng vách dọc ở x = 0.
## { level, z0 (vách trước, có hai cửa), z1 (vách đuôi khoang) }. {} nếu tàu không đủ lớn.
static func sick_bay(p: Dictionary) -> Dictionary:
	return _plan(p).bay


## Điểm ở khu nào: 1 = trạm xá, -1 = phòng thuyền phó, 0 = ngoài hai phòng.
static func bay_side(p: Dictionary, pos: Vector3) -> int:
	var b := sick_bay(p)
	if b.is_empty() or deck_of(p, pos) != int(b.level) or pos.z <= float(b.z0):
		return 0
	return 1 if pos.x > 0.0 else -1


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
	return float(p.B) * 0.5 * ShipBuilder.plan(p, t) * 0.45


## Trạm vỏ tàu (t) có mép boong nằm đúng tại z. Mũi và đuôi vát ra ngoài (ShipBuilder.z_at) nên ở hai đầu
## boong dài hơn L và t_of(z) không còn khớp với hình vẽ; khúc giữa thì hai cái như nhau.
static func deck_t(p: Dictionary, z: float) -> float:
	var L: float = p.L
	var t := z / L + 0.5
	if t >= 0.25 and t <= 0.85:
		return t
	var s := clampf(t, 0.0, 1.0)
	for i in 8:
		s = clampf(s - (ShipBuilder.z_at(p, s, ShipBuilder.deck_y(p, s)) - z) / L, 0.0, 1.0)
	return s


# Bảng tra dọc tàu (AR5): nửa bề ngang boong và cao độ mặt boong chỉ phụ thuộc z, mà mỗi bước chân của mỗi người hỏi lại
# vài lần, mỗi lần dò trạm vỏ 8 vòng. Mỗi ô 2,5 cm tính đúng bằng công thức ở lần đầu có người đứng tới, sau đó nội suy;
# ô nào có bậc (lầu lái, boong mũi) hay ở ngoài hai đầu thì tính thẳng như cũ.
const TAB_K := 40.0              # số ô mỗi mét
const TAB_NONE := -1e9
static var _tabs := {}


class ZTab:
	var z0 := 0.0
	var n := 0
	var hw := PackedFloat64Array()
	var fl := PackedFloat64Array()
	# Quãng z có thang lên lầu lái, lên boong mũi: cao độ ở đó còn tuỳ x.
	var a0 := 0.0
	var a1 := 0.0
	var f0 := 0.0
	var f1 := 0.0


static func _tab(p: Dictionary) -> ZTab:
	var key := Vector4(p.L, p.B, p.F, p.D)
	var hit: Variant = _tabs.get(key)
	if hit != null:
		return hit
	var T := ZTab.new()
	var L: float = p.L
	T.z0 = -L * 0.5 - float(p.rb) - 1.0
	T.n = int((L + float(p.rb) + float(p.rs) + 2.0) * TAB_K)
	T.hw.resize(T.n + 1)
	T.hw.fill(TAB_NONE)
	T.fl.resize(T.n + 1)
	T.fl.fill(TAB_NONE)
	T.a1 = z_of(p, p.qs) + 0.05
	T.a0 = z_of(p, p.qs) - stair_len(p) - 0.05
	T.f0 = z_of(p, p.fe) - 0.05
	T.f1 = z_of(p, p.fe) + fore_stair_len(p) + 0.05
	if float(p.fe) <= 0.0:
		T.f1 = T.f0
	_tabs[key] = T
	return T


## Độ cao mặt boong tại (x, z), có tính dốc cầu thang.
static func floor_y(p: Dictionary, x: float, z: float) -> float:
	var T := _tab(p)
	var u := (z - T.z0) * TAB_K
	var i := int(u)
	if u < 0.0 or i >= T.n or (z > T.a0 and z < T.a1) or (z > T.f0 and z < T.f1):
		return _floor_y(p, x, z)
	var a := T.fl[i]
	if a == TAB_NONE:
		a = _floor_y(p, 0.0, T.z0 + i / TAB_K)
		T.fl[i] = a
	var b := T.fl[i + 1]
	if b == TAB_NONE:
		b = _floor_y(p, 0.0, T.z0 + (i + 1) / TAB_K)
		T.fl[i + 1] = b
	if absf(a - b) > 0.02:
		return _floor_y(p, x, z)
	return a + (b - a) * (u - i)


static func _floor_y(p: Dictionary, x: float, z: float) -> float:
	var t := t_of(p, z)
	if t < 0.25 or t > 0.85:
		# Hai đầu: cao độ lấy theo trạm vỏ thật tại z, bậc boong (mũi / lầu lái) vẫn cắt đúng chỗ vách.
		var s := deck_t(p, z)
		var y := ShipBuilder.deck_y(p, s)
		if s >= float(p.qs):
			y -= float(p.qh)
		elif s <= float(p.fe):
			y -= float(p.fh)
		if t >= float(p.qs):
			y += float(p.qh)
		elif t <= float(p.fe):
			y += float(p.fh)
		var sl0 := fore_stair_len(p) / float(p.L)
		if not (float(p.fe) > 0.0 and t > float(p.fe) and t < float(p.fe) + sl0 and absf(x) >= stair_inner(p, t)):
			if not (t < float(p.qs) and t > float(p.qs) - stair_len(p) / float(p.L) and absf(x) >= stair_inner(p, t)):
				return y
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
	var T := _tab(p)
	var u := (z - T.z0) * TAB_K
	var i := int(u)
	if u < 0.0 or i >= T.n:
		return _deck_half_width(p, z)
	var a := T.hw[i]
	if a == TAB_NONE:
		a = _deck_half_width(p, T.z0 + i / TAB_K)
		T.hw[i] = a
	var b := T.hw[i + 1]
	if b == TAB_NONE:
		b = _deck_half_width(p, T.z0 + (i + 1) / TAB_K)
		T.hw[i + 1] = b
	if absf(a - b) > 0.06:
		return _deck_half_width(p, z)
	return a + (b - a) * (u - i)


static func _deck_half_width(p: Dictionary, z: float) -> float:
	var t := deck_t(p, z)
	return maxf(0.0, ShipBuilder.half_breadth(p, t, ShipBuilder.deck_y(p, t)) - 0.35)


static var _range_cache := {}


## Khoảng đi được trên boong, tính theo z / L + 0.5 (mũi vát ra trước nên đầu mũi âm, đuôi quá 1):
## tới sát chỗ hai mạn chụm lại ở mũi và sát lan can đuôi.
static func deck_range(p: Dictionary) -> Vector2:
	var key := Vector4(p.L, p.B, p.F, p.D)      # mỗi loại tàu một bộ số riêng (ShipBuilder.profile, layout_check kiểm trùng); hàm này chạy mỗi bước chân trên boong
	var hit: Variant = _range_cache.get(key)
	if hit != null:
		return hit
	var L: float = p.L
	# Trạm mũi nơi một người còn đứng vừa bên cạnh xà mũi (xà chui lên giữa boong, AE1): nửa bề ngang boong
	# = 0,55 m chỗ đứng + bán kính xà + khe hở. Ngược công thức ShipBuilder.plan.
	var sprit_r := (0.12 + L * 0.006) * 0.8
	var k := clampf((0.55 + sprit_r + 0.15) / (float(p.B) * 0.5), 0.0, 1.0)
	var tb := ShipBuilder.plan_t(p, k)
	var front := ShipBuilder.z_at(p, tb, ShipBuilder.deck_y(p, tb))
	var back := ShipBuilder.z_at(p, 1.0, ShipBuilder.deck_y(p, 1.0)) - 0.35
	_range_cache[key] = Vector2(front / L + 0.5, back / L + 0.5)
	return _range_cache[key]


## Chỗ đứng cầm lái.
static func helm_pos(p: Dictionary) -> Vector3:
	var t := 0.84
	return Vector3(0.0, ShipBuilder.deck_y(p, 0.86), z_of(p, t) + 0.9)


## Chỗ đặt chân của người đang giữ bánh lái: đủ gần để hai tay tới vành.
static func wheel_stand(p: Dictionary) -> Vector3:
	return helm_pos(p) + Vector3(0, 0, -0.27)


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
			if m.has("hx"):
				if _box_level(m, fy) and _box_dist(m, c)[0] < _gap(m, fy):
					blocked = true
					break
				continue
			if Vector2(c.x - float(m.get("x", 0.0)), c.y - float(m.z)).length() < float(m.r) + 0.3:
				blocked = true
				break
		if blocked:
			continue
		return Vector3(c.x, fy, c.y)
	# Đặt người vào một chỗ đang có đồ (d = 0): tìm chỗ trống sát đó thay vì để đứng lấn vào đồ.
	if d == Vector2.ZERO:
		return free_near(p, mast_list, Vector3(from.x, floor_y(p, from.x, from.z), from.z))      # hàm này chỉ cho boong chính
	return Vector3(from.x, floor_y(p, from.x, from.z), from.z)


# ---------- Vật đặc hình hộp (chân đế pháo, gờ miệng hầm, lan can, tời...) ----------

const BOX_GAP := 0.15      # tâm người cách mép vật ít nhất chừng này
const LOW_GAP := 0.06      # vật thấp ngang ống chân (gờ miệng hầm): chỉ cần chừa cho chân


static func _gap(m: Dictionary, y: float) -> float:
	return BOX_GAP if float(m.y1) > y + 0.55 else LOW_GAP


## Hộp bao các vật đặt trên tàu (ShipBuilder._foot) -> vật cản cho walk. Vật chỉ cao tới mắt cá thì bước qua được.
static func box_obstacles(footprints: Array) -> Array:
	var out: Array = []
	for f: Dictionary in footprints:
		var lo: Vector3 = f.lo
		var hi: Vector3 = f.hi
		if str(f.n).begins_with("cuon_day"):
			continue      # cuộn dây thấp, bước qua được (chắn thì bịt lối ra mũi tàu nhỏ)
		if str(f.n) == "mieng_ham":
			continue      # phủ cả lỗ hầm: in_hole đã lo, thêm vào đây thì người leo thang từ dưới lên bị chặn
		# Gờ miệng hầm đã có hàng vật cản tròn chặn từ ngoài (ShipBuilder._hatch); thêm hộp thì chìa quá đầu
		# thang, người lên tới bậc trên cùng bị nhốt, đi vòng mãi hoặc phải dịch chuyển.
		if str(f.n).begins_with("go_ham"):
			continue
		out.append({"level": int(f.l), "x": (lo.x + hi.x) * 0.5, "z": (lo.z + hi.z) * 0.5, "hx": (hi.x - lo.x) * 0.5,
			"hz": (hi.z - lo.z) * 0.5, "y0": lo.y, "y1": hi.y, "r": 0.0, "n": f.n,
			"sill": str(f.n).begins_with("go_ham")})     # gờ miệng hầm: chỉ chặn người đang đứng trên boong
	return out


static func _box_level(m: Dictionary, y: float) -> bool:
	if bool(m.get("sill", false)) and y < float(m.y0) - 0.1:
		return false      # đang ở trên thang, dưới mặt boong
	return float(m.y1) > y + 0.25 and float(m.y0) < y + 1.5


## [khoảng cách có dấu từ pt tới mép hộp (âm = đang ở trong), hướng ra ngoài].
static func _box_dist(m: Dictionary, pt: Vector2) -> Array:
	var rel := pt - Vector2(float(m.x), float(m.z))
	var q := Vector2(clampf(rel.x, -float(m.hx), float(m.hx)), clampf(rel.y, -float(m.hz), float(m.hz)))
	var off := rel - q
	if off.length() > 0.0001:
		return [off.length(), off.normalized()]
	var ex := float(m.hx) - absf(rel.x)
	var ez := float(m.hz) - absf(rel.y)
	if ex < ez:
		return [-ex, Vector2(1.0 if rel.x >= 0.0 else -1.0, 0.0)]
	return [-ez, Vector2(0.0, 1.0 if rel.y >= 0.0 else -1.0)]


# ---------- Tra vật cản theo ô dọc tàu (AG2) ----------
# Tàu lớn có vài trăm vật cản; _slide và is_clear chạy mỗi bước chân của mỗi người (trận áp mạn ~110 người) mà
# trước đây duyệt hết danh sách. Mỗi danh sách được xếp một lần vào các ô OB_CELL mét dọc tàu (theo tầng), các
# hàm trên chỉ duyệt vật trong ô đang đứng, vẫn theo thứ tự cũ nên kết quả y như duyệt hết.
const OB_CELL := 1.5
const OB_MARGIN := 1.0      # nới thêm khi xếp ô (điểm đang xét có thể bị đẩy lệch chút trong lúc duyệt)
const OB_MIN := 12          # danh sách ngắn hơn chừng này thì duyệt thẳng
static var _ob_ix: Array = []                  # [[danh sách, số phần tử lúc xếp, {khoá ô -> PackedInt32Array}], ...]
static var _ob_none := PackedInt32Array()


## Khoá ô. kind 0 = mọi tầng; 1 = đúng tầng (vật không ghi tầng coi là tầng 1, như _slide);
## 2 = đúng tầng hoặc vật không ghi tầng (như is_clear).
static func _ob_key(kind: int, level: int, z: float) -> int:
	return (kind * 16 + level) * 4096 + clampi(int(floor(z / OB_CELL)) + 2048, 0, 4095)


## Bảng ô của danh sách vật cản (xếp lần đầu gặp; danh sách thêm / bớt phần tử thì xếp lại). {} = duyệt thẳng.
static func _ob_index(list: Array) -> Dictionary:
	var n := list.size()
	if n < OB_MIN:
		return {}
	for i in _ob_ix.size():
		var e: Array = _ob_ix[i]
		if is_same(e[0], list):
			if int(e[1]) != n:
				e[1] = n
				e[2] = _ob_build(list)
			if i > 0:      # danh sách hay dùng dồn dần lên đầu
				_ob_ix[i] = _ob_ix[i - 1]
				_ob_ix[i - 1] = e
			return e[2]
	if _ob_ix.size() >= 24:
		_ob_ix = _ob_ix.slice(0, 12)
	var ix := _ob_build(list)
	_ob_ix.append([list, n, ix])
	return ix


static func _ob_build(list: Array) -> Dictionary:
	var ix := {}
	for k in list.size():
		var m: Dictionary = list[k]
		var lv := int(m.get("level", 1))
		if lv < 0 or lv > 7:
			return {}
		# Tầm xa nhất mà _slide / is_clear còn xét tới vật này, tính dọc tàu.
		var ext := float(m.hz) + BOX_GAP if m.has("hx") else float(m.get("half", 0.0)) + float(m.r) + 0.8
		var c0 := clampi(int(floor((float(m.z) - ext - OB_MARGIN) / OB_CELL)) + 2048, 0, 4095)
		var c1 := clampi(int(floor((float(m.z) + ext + OB_MARGIN) / OB_CELL)) + 2048, 0, 4095)
		for c in range(c0, c1 + 1):
			_ob_put(ix, c, k)
			_ob_put(ix, (16 + lv) * 4096 + c, k)
			if m.has("level"):
				_ob_put(ix, (32 + lv) * 4096 + c, k)
			else:
				for l in 8:
					_ob_put(ix, (32 + l) * 4096 + c, k)
	for key: int in ix.keys():
		ix[key] = PackedInt32Array(ix[key] as Array)
	return ix


static func _ob_put(ix: Dictionary, key: int, k: int) -> void:
	if ix.has(key):
		(ix[key] as Array).append(k)
	else:
		ix[key] = [k]


## Chỗ at trên boong / tầng hiện tại có đủ trống cho một người đứng không.
static func is_clear(p: Dictionary, list: Array, at: Vector3) -> bool:
	var lv := deck_of(p, at)
	var pt := Vector2(at.x, at.z)
	var ix := _ob_index(list) if lv < 8 else {}
	var cand: PackedInt32Array = ix.get(_ob_key(2, lv, at.z), _ob_none)
	for j in (list.size() if ix.is_empty() else cand.size()):
		var m: Dictionary = list[j] if ix.is_empty() else list[cand[j]]
		if int(m.get("level", lv)) != lv:
			continue
		if m.has("hx"):
			if _box_level(m, at.y) and _box_dist(m, pt)[0] < _gap(m, at.y) - 0.03:
				return false
		else:
			var half := float(m.get("half", 0.0))
			var c := Vector2(float(m.get("x", 0.0)), clampf(pt.y, float(m.z) - half, float(m.z) + half))
			if c.distance_to(pt) < float(m.r) + 0.27:
				return false
	return true


## Khoảng hở thật từ tâm người tới vật gần nhất cùng tầng (m, không tính phần chừa cho bước đi).
static func room_around(p: Dictionary, list: Array, at: Vector3) -> float:
	var lv := deck_of(p, at)
	var pt := Vector2(at.x, at.z)
	var best := INF
	for m: Dictionary in list:
		if int(m.get("level", lv)) != lv:
			continue
		if m.has("hx"):
			if _box_level(m, at.y) and float(m.y1) > at.y + 0.55:
				best = minf(best, _box_dist(m, pt)[0])
		else:
			var half := float(m.get("half", 0.0))
			best = minf(best, Vector2(float(m.get("x", 0.0)), clampf(pt.y, float(m.z) - half, float(m.z) + half)).distance_to(pt) - float(m.r))
	return best


## Chỗ trống gần at nhất trên cùng mặt sàn (xoáy dần ra); không có thì trả at.
static func free_near(p: Dictionary, list: Array, at: Vector3) -> Vector3:
	var lv := deck_of(p, at)
	var y := floor_y(p, at.x, at.z) if lv == 0 else level_y(p, lv)
	if is_clear(p, list, Vector3(at.x, y, at.z)):
		return Vector3(at.x, y, at.z)
	for k in range(1, 11):
		for i in 16:
			var a := TAU * i / 16.0
			var x := at.x + cos(a) * 0.15 * k
			var z := at.z + sin(a) * 0.15 * k
			var t := z / float(p.L) + 0.5
			var rng := deck_range(p)
			if lv == 0 and (t < rng.x or t > rng.y or absf(x) > deck_half_width(p, z) or in_hole(p, x, z)):
				continue
			if lv > 0 and absf(x) > hold_half_width(p, z, lv):
				continue
			var q := Vector3(x, floor_y(p, x, z) if lv == 0 else level_y(p, lv), z)
			if absf(q.y - y) < 0.3 and is_clear(p, list, q):
				return q
	return Vector3(at.x, y, at.z)


## Chỗ đứng sát lan can boong chính gần điểm at, có lối trống từ phía giữa boong ra tới nơi. free_near chỉ biết chỗ đó
## trống: kẽ giữa bệ pháo và thùng hàng cũng trống nhưng không ai vào được.
static func rail_near(p: Dictionary, list: Array, at: Vector3) -> Vector3:
	var sg := signf(at.x)
	var rng := deck_range(p)
	for k in 25:
		var z := at.z + 0.1 * ceilf(k * 0.5) * (1.0 if k % 2 == 1 else -1.0) * 2.0
		var t := z / float(p.L) + 0.5
		if t < rng.x or t > rng.y:
			continue
		var x := deck_half_width(p, z) - 0.4
		var ok := true
		for j in 12:
			var xi := sg * (x - 0.15 * j)
			if not is_clear(p, list, Vector3(xi, floor_y(p, xi, z), z)):
				ok = false
				break
		if ok:
			return Vector3(sg * x, floor_y(p, sg * x, z), z)
	return free_near(p, list, at)


# =====================================================================
# Các tầng dưới boong. Tầng 0 = boong chính, tầng i = sàn ở F - 2,8*i.
# =====================================================================

static var _cache := {}


static func level_y(p: Dictionary, i: int) -> float:
	return float(p.F) - DECK_H * i


## Mọi thứ tính một lần cho mỗi cỡ tàu: { stairs, ranges, rooms, walls }.
static func _plan(p: Dictionary) -> Dictionary:
	var key := Vector4(p.L, p.B, p.F, p.n)   # không dựng chuỗi: hàm này chạy mỗi bước chân của mỗi người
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
		[["phao", "", "cabin"], ["phao", "", "bep"], ["ngu", "", "giam"], ["thuoc_sung", "kho", ""]],		[["phao", "", "cabin"], ["phao", "", "bep"], ["phao", "", ""], ["ngu", "", "giam"], ["thuoc_sung", "kho", ""]],      # AT4.5: Ngai Biển
	]
	if L < MID_L:
		table[0] = [["kho", "", "cabin"]]     # tàu nhỏ không có phòng ngủ lính: khoang trước thành kho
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

	# Khoang thuyền trưởng dưới lầu lái: sàn ngang mặt trần tầng 1 (thấp hơn boong chính một bậc),
	# trần là mặt dưới lầu lái, cửa giữa vách trước. Chỉ tàu có lầu lái đủ cao.
	var cab := {}
	var qs: float = p.qs
	var y_q := ShipBuilder.deck_y(p, qs + 0.001)
	var fl: float = p.F
	if y_q - fl >= CABIN_MIN_H:
		var sill := ShipBuilder.deck_y(p, qs - 0.01)
		cab = {
			"y": fl, "z0": z_of(p, qs), "z1": ShipBuilder.z_at(p, 1.0, fl) - 0.12, "door": 0.48,
			"sill": sill, "top": sill + minf(1.95, y_q - sill - 0.14),
		}
	# Cửa: một cánh ở vách trước khoang thuyền trưởng (miệng hầm để mở, không có nắp).
	# z = mặt phẳng cửa, x0..x1 = khoảng đi qua được, y0..y1 = độ cao người đi qua, dir = phía trong cửa.
	var door_list := {}
	if not cab.is_empty():
		door_list["cabin"] = {"z": float(cab.z0), "x0": -float(cab.door), "x1": float(cab.door), "y0": fl - 1.0, "y1": fl + 1.0, "dir": 1.0}
	var bay := {}
	if L >= BIG_L:
		for rm: Dictionary in room_list:
			if int(rm.level) == 1 and str(rm.kind) == "cabin":
				bay = {"level": 1, "z0": float(rm.z0) + BAY_HALL, "z1": float(rm.z1)}
				# AT1.8: hai phòng đã có vách và cửa riêng, vách khoang có khe ngay phía trước là thừa: bỏ.
				wall_list = wall_list.filter(func(w: Dictionary) -> bool: return int(w.level) != 1 or absf(float(w.z) - float(rm.z0)) > 0.01)
	var out := {"stairs": stair_list, "ranges": ranges, "rooms": room_list, "walls": wall_list, "cabin": cab, "doors": door_list,
		"bay": bay}
	_cache[key] = out
	return out


static func stairs(p: Dictionary) -> Array:
	return _plan(p).stairs


static func rooms(p: Dictionary) -> Array:
	return _plan(p).rooms


static func walls(p: Dictionary) -> Array:
	return _plan(p).walls


## Khoang thuyền trưởng dưới lầu lái: { y (sàn), z0 (vách trước), z1 (vách đuôi), door (nửa bề rộng cửa),
## sill (mặt boong ở ngưỡng cửa), top (đỉnh khung cửa) }. {} nếu lầu lái thấp quá (tàu nhỏ).
static func cabin(p: Dictionary) -> Dictionary:
	return _plan(p).cabin


## Đang ở trong khoang thuyền trưởng (không phải trên mặt lầu lái hay dưới hầm).
static func in_cabin(p: Dictionary, pos: Vector3) -> bool:
	var c: Dictionary = _plan(p).cabin
	if c.is_empty():
		return false
	var y: float = c.y
	return pos.z > float(c.z0) and pos.z < float(c.z1) + 0.5 and pos.y < y + 1.0 and pos.y > y - 1.0


## Nửa bề ngang đi được trong khoang thuyền trưởng tại z (đã trừ vách lót).
static func cabin_half(p: Dictionary, z: float) -> float:
	return maxf(0.3, ShipBuilder.half_breadth(p, t_of(p, z), float(p.F) + 0.6) - 0.45)


## Các cửa: id -> { z, x0, x1, y0, y1, dir }. Hiện chỉ có "cabin" = cửa khoang thuyền trưởng.
static func doors(p: Dictionary) -> Dictionary:
	return _plan(p).doors


## Cửa đang mở đủ để đi qua không. Trạng thái nằm ở p.doors (Ship gắn vào); không có thì coi như mở.
static func door_open(p: Dictionary, id: String) -> bool:
	var st: Dictionary = p.get("doors", {})
	if not st.has(id):
		return true
	return float((st[id] as Dictionary).get("open", 1.0)) >= DOOR_OPEN


## Tâm cửa (ngang ngực người đứng ở ngưỡng cửa), để đo khoảng cách bấm F.
static func door_center(p: Dictionary, id: String) -> Vector3:
	var d: Dictionary = doors(p)[id]
	var y := float(cabin(p).sill)
	return Vector3((float(d.x0) + float(d.x1)) * 0.5, y + 1.0, float(d.z))


static func _crosses(a: float, b: float, z: float) -> bool:
	return (a < z and b >= z) or (a > z and b <= z)


## Bước from -> to đi xuyên cửa đang đóng.
static func _door_blocks(p: Dictionary, from: Vector3, to: Vector3) -> bool:
	if not p.has("doors"):
		return false
	var all: Dictionary = doors(p)
	for id: String in all:
		var d: Dictionary = all[id]
		var dz: float = d.z
		# Cửa đóng: không đi xuyên, cũng không áp sát quá 0,3 m (thân người / camera khỏi lọt qua cánh cửa).
		var nearer := absf(to.z - dz) < 0.3 and absf(to.z - dz) < absf(from.z - dz)
		if not _crosses(from.z, to.z, dz) and not nearer:
			continue
		var x := (from.x + to.x) * 0.5
		if x < float(d.x0) - 0.05 or x > float(d.x1) + 0.05 or from.y < float(d.y0) or from.y > float(d.y1):
			continue
		if not door_open(p, id):
			return true
	return false


## Gờ chắn nước quanh miệng hầm: từ boong chính chỉ bước vào thang ở đầu trên (ngưỡng thấp), không trèo qua gờ hai bên.
static func _coaming_blocks(p: Dictionary, from: Vector3, to: Vector3, from_stair: bool, to_stair: bool) -> bool:
	if from_stair == to_stair:
		return false
	var s: Dictionary = stairs(p)[0]
	var deck_pt := to if from_stair else from
	if deck_of(p, deck_pt) != 0:
		return false
	var dir := signf(float(s.z_bot) - float(s.z_top))
	if (deck_pt.z - float(s.z_top)) * dir > 0.02:
		return true
	return deck_pt.x < float(s.x0) - 0.05 or deck_pt.x > float(s.x1) + 0.05


## Vách trước khoang thuyền trưởng: ngang tầm boong chính chỉ qua được ở khung cửa.
static func _cabin_wall_blocks(p: Dictionary, from: Vector3, to: Vector3) -> bool:
	var c: Dictionary = _plan(p).cabin
	if c.is_empty() or not _crosses(from.z, to.z, float(c.z0)):
		return false
	var y: float = c.y
	if minf(from.y, to.y) > y + 1.0 or maxf(from.y, to.y) < y - 1.0:
		return false
	var lim: float = float(c.door) - 0.22
	return absf(from.x) > lim or absf(to.x) > lim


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


# ---------- Xà mũi (bowsprit) và pháo đuôi ----------

## Xà mũi như tàu thật: gốc nằm trong thân (dưới boong), chui lên khỏi boong gần mũi, tì lên đầu sống mũi rồi
## vươn chéo ra ngoài. Người đi hai bên, không chui phía dưới.
## { heel (gốc, dưới boong), out (chỗ chui lên khỏi boong), dir, r, front (z sống mũi), rest (độ cao tim xà ở đó),
##   cap (đầu xà chính), tip (đầu xà nối) }.
static func bowsprit(p: Dictionary) -> Dictionary:
	var L: float = p.L
	var r: float = (0.12 + L * 0.006) * 0.8
	var front := ShipBuilder.z_at(p, 0.0, ShipBuilder.deck_y(p, 0.0) + float(p.bul))
	var rest := ShipBuilder.deck_y(p, 0.0) + float(p.bul) + r * 0.6
	var fy := floor_y(p, 0.0, front + 2.0)
	var out_z := front + (rest - fy) / tan(BOWSPRIT_STEEVE)
	fy = floor_y(p, 0.0, out_z)
	out_z = front + (rest - fy) / tan(BOWSPRIT_STEEVE)
	var out := Vector3(0.0, fy, out_z)
	var dir := Vector3(0.0, sin(BOWSPRIT_STEEVE), -cos(BOWSPRIT_STEEVE))
	var at_front := Vector3(0.0, rest, front)
	return {"heel": out - dir * (0.7 / sin(BOWSPRIT_STEEVE)), "out": out, "dir": dir, "r": r, "front": front, "rest": rest,
		"cap": at_front + dir * (L * 0.23 * float(p.sprit)), "tip": at_front + dir * (L * 0.36 * float(p.sprit))}


## Miệng hai khẩu pháo đuôi (cục bộ tàu), bắn về phía sau qua lỗ pháo ở vách đuôi. [] nếu tàu nhỏ.
static func stern_guns(p: Dictionary) -> Array:
	if float(p.L) < STERN_L:
		return []
	var y := ShipBuilder.deck_y(p, 1.0) + 0.5
	var x := ShipBuilder.half_breadth(p, 1.0, ShipBuilder.deck_y(p, 1.0)) * 0.38
	var z := ShipBuilder.z_at(p, 1.0, y) + 0.75
	return [Vector3(-x, y, z), Vector3(x, y, z)]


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


## Mặt nấc cầu thang (y) dưới điểm pos, khớp ShipBuilder._stairs và _hold_stair. NAN = pos không ở trên cầu thang.
## Người vẫn đi trên mặt dốc (floor_y); chỗ này để từng bàn chân đặt đúng nấc.
static func step_y(p: Dictionary, pos: Vector3) -> float:
	var s := stair_at(p, pos)
	if not s.is_empty():
		var i: int = s.i
		var upper: float = floor_y(p, 0.0, float(s.z_top)) if i == 1 else level_y(p, i - 1)
		var k := clampf((pos.z - float(s.z_top)) / (float(s.z_bot) - float(s.z_top)), 0.0, 0.999)
		return lerpf(upper, level_y(p, i), (floorf(k * 13.0) + 0.5) / 13.0) + 0.005
	var t := t_of(p, pos.z)
	var L: float = p.L
	var qs: float = p.qs
	var fe: float = p.fe
	var lo := qs - stair_len(p) / L
	var hi := qs
	var aft := true
	if fe > 0.0 and t > fe and t < fe + fore_stair_len(p) / L:
		lo = fe
		hi = fe + fore_stair_len(p) / L
		aft = false
	elif not (t < hi and t > lo):
		return NAN
	if absf(pos.x) < stair_inner(p, t) or pos.y < ShipBuilder.deck_y(p, t) - STEP_MAX:
		return NAN
	var y_high := ShipBuilder.deck_y(p, qs + 0.001) if aft else ShipBuilder.deck_y(p, fe - 0.001)
	var n := maxi(3, int(ceil((y_high - ShipBuilder.deck_y(p, (lo + hi) * 0.5)) / 0.21)))
	var kk := (floorf((t - lo) / (hi - lo) * n) + 0.5) / n
	return lerpf(ShipBuilder.deck_y(p, lerpf(lo, hi, kk)), y_high, kk if aft else 1.0 - kk) + 0.035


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
	if i == 0 and in_cabin(p, Vector3(x, cur_y, z)):
		return float(cabin(p).y)
	return floor_y(p, x, z) if i == 0 else level_y(p, i)


## Bước đi trên tàu, mọi tầng: thử dịch d (x, z) từ from, trượt dọc vách nếu bị chặn.
## deck_ob: vật cản boong chính [{x, z, r}]; hold_ob: vật cản các tầng [{level, x, z, r}].
## below_ok = false: miệng cầu thang bị chặn (tàu không phải của mình).
## stairs_ok = false: không bước vào cầu thang (người máy đang đi trong một tầng); đang ở trên thang thì vẫn đi tiếp.
## crew = thuỷ thủ: đi thẳng xuống thang miệng hầm.
## Người chơi (crew = false) không tự bước vào thang miệng hầm: lên / xuống hầm bằng F (cảnh phim, Cutscene.hatch).
## Vật cản trong khoang thuyền trưởng nằm ở hold_ob với level = 0.
static func walk(p: Dictionary, deck_ob: Array, hold_ob: Array, from: Vector3, d: Vector2, below_ok: bool, stairs_ok := true, crew := false) -> Vector3:
	return _walk(p, deck_ob, hold_ob, from, d, below_ok, stairs_ok, crew)


static func _walk(p: Dictionary, deck_ob: Array, hold_ob: Array, from: Vector3, d: Vector2, below_ok: bool, stairs_ok := true, crew := false) -> Vector3:
	var st := stair_at(p, from)
	var on_stair := not st.is_empty()
	var st_i := int(st.get("i", 0))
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
		if _door_blocks(p, from, to) or _cabin_wall_blocks(p, from, to):
			continue
		var to_st := stair_at(p, to)
		if not crew and int(to_st.get("i", 0)) == 1 and st_i != 1:
			continue
		if _coaming_blocks(p, from, to, on_stair and st_i == 1, int(to_st.get("i", 0)) == 1):
			continue
		var i := deck_of(p, to)
		if not to_st.is_empty():
			return to
		var cab := i == 0 and in_cabin(p, to)
		if i == 0 and not cab:
			# Mạn chụm dần ở mũi: men theo lan can thay vì khựng lại. Kẹp trước khi xét vật cản.
			var hw := deck_half_width(p, to.z)
			if absf(to.x) > hw and absf(to.x) - hw <= d.length() * 1.5:
				to.x = signf(to.x) * hw
				to.y = floor_y(p, to.x, to.z)
				if in_hole(p, to.x, to.z) or to.y - from.y > STEP_MAX:
					continue
		var slid: Variant = _slide(hold_ob if cab else (deck_ob if i == 0 else hold_ob), 0 if cab else (-1 if i == 0 else i), from, to)
		if slid == null:
			continue
		var q: Vector3 = slid
		if not q.is_equal_approx(to):
			# Trượt quanh vật cản tròn: tính lại độ cao tại chỗ mới.
			q.y = _surface(p, q.x, q.z, from.y, below_ok, stairs_ok)
			if is_nan(q.y) or q.y - from.y > STEP_MAX or ((on_stair or cur_deck > 0) and from.y - q.y > STEP_MAX):
				continue
		if cab:
			var cb := cabin(p)
			# Sát vách đuôi là ghế dài dưới cửa sổ.
			if q.z > float(cb.z1) - 0.8 or absf(q.x) > cabin_half(p, q.z) or _cabin_wall_blocks(p, from, q):
				continue
			# Sát vách trước chỉ đứng được ở khung cửa.
			if q.z < float(cb.z0) + 0.3 and absf(q.x) > float(cb.door) - 0.22:
				continue
		elif i == 0:
			var t := q.z / float(p.L) + 0.5
			var rng := deck_range(p)
			if t < rng.x or t > rng.y or absf(q.x) > deck_half_width(p, q.z) + 0.001:
				continue
		else:
			var r := level_range(p, i)
			# Lỡ đứng ngoài mép thì vẫn bước vào trong được (bước một khung hình chỉ vài cm, chưa đủ lọt hẳn vào).
			if q.z < r.x + 0.3 or q.z > r.y - 0.3 or (absf(q.x) > hold_half_width(p, q.z, i) and absf(q.x) >= absf(from.x)):
				continue
			if _through_wall(p, i, from, q):
				continue
		return q
	var stay := _surface(p, from.x, from.z, from.y, below_ok)
	return Vector3(from.x, from.y if is_nan(stay) else stay, from.z)


## Vật cản tròn: đụng thì đẩy ra mép để đi vòng qua; kẹt giữa hai vật thì trả null.
## Chỉ tính khi bước làm ta lại gần thêm (lỡ đứng trong thì vẫn bước ra được).
static func _slide(list: Array, level: int, from: Vector3, to: Vector3, all := false) -> Variant:
	var at := Vector2(from.x, from.z)
	var out := Vector2(to.x, to.z)
	var near: Array = []
	var ix := _ob_index(list) if level < 8 and not all else {}
	var cand: PackedInt32Array = ix.get(_ob_key(0 if level < 0 else 1, maxi(level, 0), out.y), _ob_none)
	for j in (list.size() if ix.is_empty() else cand.size()):
		var m: Dictionary = list[j] if ix.is_empty() else list[cand[j]]
		if level >= 0 and int(m.get("level", 1)) != level:
			continue
		if m.has("hx"):
			# Loại sớm vật ở xa (tàu lớn hơn trăm vật cản, hàm này chạy mỗi bước chân của mỗi người).
			if absf(out.y - float(m.z)) > float(m.hz) + BOX_GAP or absf(out.x - float(m.x)) > float(m.hx) + BOX_GAP:
				continue
			if not _box_level(m, from.y):
				continue
			var bd := _box_dist(m, out)
			var gap := _gap(m, from.y)
			if float(bd[0]) < gap and float(bd[0]) < float(_box_dist(m, at)[0]) - 0.0001:
				out += (bd[1] as Vector2) * (gap - float(bd[0]) + 0.001)
				near.append([m, -1.0])
			continue
		# "half": vật dài dọc tàu (nòng súng), tính từ điểm gần nhất trên trục của nó.
		var half := float(m.get("half", 0.0))
		var radius := float(m.r) + 0.3
		if absf(out.y - float(m.z)) > half + radius + 0.5:
			continue
		var c := Vector2(float(m.get("x", 0.0)), clampf(out.y, float(m.z) - half, float(m.z) + half))
		if c.distance_to(out) > radius + 0.5:
			continue
		near.append([c, radius])
		var d := out.distance_to(c)
		if d < radius and d < at.distance_to(c):
			var dir := (out - c) / d if d > 0.001 else (at - c).normalized()
			out = c + dir * (radius + 0.001)
	if not ix.is_empty() and absf(out.y - to.z) > OB_MARGIN:
		return _slide(list, level, from, to, true)      # bị đẩy ra ngoài tầm ô đã chọn (hiếm): duyệt hết cho chắc
	for n: Array in near:
		if float(n[1]) < 0.0:
			var bd2 := _box_dist(n[0], out)
			if float(bd2[0]) < _gap(n[0], from.y) and float(bd2[0]) < float(_box_dist(n[0], at)[0]) - 0.001:
				return null
			continue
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
	# Vách khu trạm xá mỏng hơn một bước dài: xét cả đoạn đi, không chỉ điểm đến (lag / chạy nhanh khỏi lọt qua).
	var bay := sick_bay(p)
	if not bay.is_empty() and int(bay.level) == i:
		var bz: float = bay.z0
		if (from.z - bz) * (to.z - bz) <= 0.0 and absf(absf(to.x) - BAY_DOOR_X) > BAY_DOOR_HW - 0.13:
			return true
		if from.x * to.x <= 0.0 and maxf(from.z, to.z) > bz:
			return true
	return false


# =====================================================================
# Vỏ tàu như một khối đặc (cho người bơi / lặn / lội không đi xuyên thân tàu).
# =====================================================================

## Tham số t (0 = mũi, 1 = đuôi) của điểm cục bộ l trên thân tàu, tính cả độ vát mũi / đuôi (z_at).
## Thang gỗ đóng ngoài mạn (cả hai bên): chỗ DUY NHẤT bám trèo lên tàu được. Trả các vị trí t dọc thân.
const LADDER_REACH := 1.1     # đứng / bơi lệch thang chừng này (m) vẫn với tới

static func ladders(p: Dictionary) -> Array:
	return [0.42, 0.66] if float(p.L) > 30.0 else [0.5]


## Thang gần t nhất.
static func ladder_near(p: Dictionary, t: float) -> float:
	var best := 0.5
	var bd := 9.0
	for lt: float in ladders(p):
		if absf(lt - t) < bd:
			bd = absf(lt - t)
			best = lt
	return best


## Ở t có với tới thang không: trả t của thang, không thì -1.
static func ladder_at(p: Dictionary, t: float) -> float:
	var lt := ladder_near(p, t)
	return lt if absf(lt - t) * float(p.L) <= LADDER_REACH else -1.0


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
	if l.y < -float(p.D) - r or l.y > float(p.F) * (1.0 + maxf(p.sf, p.sa)) + maxf(p.qh, p.fh) + float(p.bul) + r:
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
	if in_cabin(p, at):
		var c := cabin(p)
		if q.z < float(c.z0) + 0.15 or q.z > float(c.z1) - 0.15 or q.y < float(c.y) + 0.3:
			return false
		if q.y > ShipBuilder.deck_y(p, t_of(p, q.z)) - 0.22:
			return false
		return absf(q.x) < cabin_half(p, q.z) + 0.25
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
	var bay := sick_bay(p)
	if not bay.is_empty() and int(bay.level) == i:
		var bz: float = bay.z0
		if (prev.z - bz) * (q.z - bz) <= 0.0 and (absf(absf(q.x) - BAY_DOOR_X) > BAY_DOOR_HW - 0.1 or q.y > lo + 2.15):
			return false
		if q.z > bz and prev.z > bz and prev.x * q.x <= 0.0:
			return false
	return true
