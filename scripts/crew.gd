class_name Crew
extends RefCounted
## Thuỷ thủ của người chơi: vị trí (trạm) trên tàu, số người tối đa, tên, đường đi giữa các tầng.
## Mỗi thuỷ thủ là một bản ghi trong Game.crew ({id, name}) và đúng một Fighter hiện hình trên tàu.
## Thiết kế: docs/superpowers/specs/2026-11-29-thuy-thu-design.md

const HIRE_PRICE := 100
const CREW_SCALE := 1.3          # số người trên tàu so với bản đầu
const PRISONER_PRICE := 200      # bán một tù binh ở cảng
const PRISONER_BOUNTY := 80      # xử một tù binh lấy tiền thưởng
const BRIG_CAP := [2, 2, 6, 10, 16]   # theo số tầng dưới boong
const MORALE_START := 75.0
const MORALE_CALM := 70.0        # biển yên thì hồi dần tới mức này
const FEAST_GAIN := 30.0
## Thứ tự lấp trạm khi thiếu người (đầu danh sách quan trọng nhất).
const PRIORITY := ["helm", "gun", "sail", "top", "reserve"]

## Nhuệ khí đổi tốc độ nạp pháo và kéo buồm: hăng thì nhanh hơn chút, nản thì chậm (đáy 60%).
static func work_rate(morale: float) -> float:
	if morale >= 80.0:
		return 1.1
	if morale >= 50.0:
		return 1.0
	return lerpf(0.6, 1.0, morale / 50.0)


static func morale_word(morale: float) -> String:
	if morale >= 80.0:
		return Loc.t("hăng hái")
	if morale >= 50.0:
		return Loc.t("ổn")
	if morale >= 25.0:
		return Loc.t("nản")
	return Loc.t("rệu rã")


static func has_galley(p: Dictionary) -> bool:
	for r: Dictionary in ShipLayout.rooms(p):
		if str(r.kind) == "bep":
			return true
	return false


## Số rượu rum cho một bữa: một thùng cho mỗi tám người.
static func feast_rum() -> int:
	return maxi(1, ceili(Game.crew.size() / 8.0))


static func brig_cap(s: Ship) -> int:
	return BRIG_CAP[clampi(int(s.prof.n), 0, 4)]


## Thêm n thuỷ thủ mới vào Game.crew (không vượt quá max). Trả về số người thực thêm.
static func hire(n: int, max_n: int) -> int:
	var add := mini(n, maxi(0, max_n - Game.crew.size()))
	for i in add:
		Game.crew_seq += 1
		Game.crew.append({"id": Game.crew_seq})
	return add


## Máu còn lại của một người (phần 0..1) giữ trong bản ghi; đầy máu thì không ghi.
static func hp_frac(id: int) -> float:
	for rec: Dictionary in Game.crew:
		if int(rec.get("id", -1)) == id:
			return clampf(float(rec.get("hp", 1.0)), 0.05, 1.0)
	return 1.0


static func set_hp(id: int, v: float) -> void:
	for rec: Dictionary in Game.crew:
		if int(rec.get("id", -1)) == id:
			if v >= 0.999:
				rec.erase("hp")
			else:
				rec["hp"] = snappedf(clampf(v, 0.0, 1.0), 0.001)
			return


static func remove(id: int) -> void:
	for i in Game.crew.size():
		if int((Game.crew[i] as Dictionary).get("id", -1)) == id:
			Game.crew.remove_at(i)
			return


## Người đứng được ở điểm này không (trong lòng tàu, không trong vật cản).
static func _standable(p: Dictionary, deck_ob: Array, hold_ob: Array, at: Vector3) -> bool:
	# Ngoài mép khoang: bước thử bên dưới bị chặn, đứng nguyên cách 5 cm nên vẫn lọt, phải xét riêng.
	var lv := ShipLayout.deck_of(p, at)
	if lv > 0 and absf(at.x) > ShipLayout.hold_half_width(p, at.z, lv):
		return false
	var probe := ShipLayout.walk(p, deck_ob, hold_ob, at + Vector3(0.05, 0, 0), Vector2(-0.05, 0), true)
	return Vector2(probe.x - at.x, probe.z - at.z).length() < 0.15 and absf(probe.y - at.y) < 0.3 \
		and ShipLayout.is_clear(p, deck_ob if ShipLayout.deck_of(p, at) == 0 and not ShipLayout.in_cabin(p, at) else hold_ob, at) \
		and ShipLayout.stair_at(p, at).is_empty() and not ShipLayout.in_hole(p, at.x, at.z)


## Cầu thang hai bên mạn lên boong lái / boong mũi: lối đi chung, không ai đứng tựa hay ngồi nghỉ giữa bậc.
static func _on_side_stairs(p: Dictionary, at: Vector3) -> bool:
	if ShipLayout.deck_of(p, at) != 0:
		return false
	var t := ShipLayout.t_of(p, at.z)
	if absf(at.x) < ShipLayout.stair_inner(p, t) - 0.2:
		return false
	var L: float = p.L
	return (t < float(p.qs) and t > float(p.qs) - ShipLayout.stair_len(p) / L) \
		or (float(p.fe) > 0.0 and t > float(p.fe) and t < float(p.fe) + ShipLayout.fore_stair_len(p) / L)


## Mặt sàn tại (x, z) của tầng i.
static func _floor(p: Dictionary, i: int, x: float, z: float) -> float:
	return ShipLayout.floor_y(p, x, z) if i == 0 else ShipLayout.level_y(p, i)


## Danh sách trạm của một con tàu: [{kind, pos, level, yaw, gun}], theo thứ tự quan trọng.
## gun = chỉ số cặp khẩu trái/phải (một tổ hai người lo một cặp, bắn mạn nào thì chạy sang mạn đó).
static func stations(s: Ship) -> Array:
	var p: Dictionary = s.prof
	var deck_ob: Array = s.obstacles
	var hold_ob: Array = s.built.get("obstacles_hold", [])
	var out: Array = []
	out.append({"kind": "helm", "pos": ShipLayout.wheel_stand(p), "level": 0, "yaw": PI, "gun": -1})
	var ml: Array = s.built["muzzles_l"]
	var by_l: Array = []      # chỗ đã có người ở mạn trái / mạn phải
	var by_r: Array = []
	for g in ml.size():
		var m: Vector3 = ml[g]
		var lv := ShipLayout.deck_of(p, m - Vector3(0, 0.5, 0))
		var hx := absf(m.x) - 0.75
		for k in 2:
			var x := -(hx - 1.95)
			var z := m.z + (0.45 if k == 0 else -0.45)
			z = _out_of_pocket(p, lv, x, z)
			var at := Vector3(x, _floor(p, lv, x, z), z)
			if not _standable(p, deck_ob, hold_ob, at):
				at = ShipLayout.free_near(p, deck_ob if lv == 0 else hold_ob, Vector3(x * 0.85, _floor(p, lv, x * 0.85, z), z))
			# Cùng chỗ ở mạn phải (cầu thang hai tầng nằm hai mạn khác nhau nên tính riêng).
			var zr := _out_of_pocket(p, lv, -x, m.z + (0.45 if k == 0 else -0.45))
			var at_r := Vector3(-at.x, _floor(p, lv, -at.x, zr), zr)
			if not _standable(p, deck_ob, hold_ob, at_r):
				at_r = ShipLayout.free_near(p, deck_ob if lv == 0 else hold_ob, Vector3(x * -0.85, _floor(p, lv, x * -0.85, zr), zr))
			at = _apart(p, deck_ob, hold_ob, at, by_l)
			at_r = _apart(p, deck_ob, hold_ob, at_r, by_r)
			by_l.append(at)
			by_r.append(at_r)
			out.append({"kind": "gun", "pos": at, "pos_r": at_r, "level": lv, "yaw": -PI * 0.5, "gun": g})
	for m: Dictionary in s.mast_list:
		var z: float = float(m.z) + float(m.r) + 0.9
		var pull := Vector3.INF       # chỗ kéo buồm: đừng đứng ngay miệng thang, bên nào cũng vướng thì đành chịu
		for x: float in [float(m.r) + 1.1, -(float(m.r) + 1.1), 0.0]:
			var at2 := Vector3(x, ShipLayout.floor_y(p, x, z), z)
			if _standable(p, deck_ob, hold_ob, at2) and not _shut_in(s, at2):
				if pull == Vector3.INF:
					pull = at2
				if not at_mouth(p, at2):
					pull = at2
					break
		if pull != Vector3.INF:
			# Tàu nhỏ: chân cột sát bệ pháo, chỗ kéo buồm từng cách chỗ pháo thủ 0,23 m nên người tới sau đứng ngoài chờ mãi.
			pull = _apart(p, deck_ob, hold_ob, pull, by_l + by_r)
			out.append({"kind": "sail", "pos": pull, "level": 0, "yaw": PI, "gun": -1})
	# Lính bắn tỉa (scripts/sniper.gd): mỗi cột một người, tàu ba tầng trở lên thì hai cột trước có hai người.
	for mi in s.mast_list.size():
		var m2: Dictionary = s.mast_list[mi]
		var count := 2 if int(p.n) >= 3 and mi < 2 else 1
		for j in count:
			var side := 1.0 if (mi + j) % 2 == 0 else -1.0
			var yaw := side * PI * 0.5
			var r := maxf(float(m2.top_r) - 0.3, float(m2.r) + 0.3)
			var top := Vector3(sin(yaw) * r, float(m2.top_y) + 0.01, float(m2.z))
			out.append({"kind": "top", "pos": top, "level": -1, "yaw": yaw, "gun": -1, "mast": mi,
				"off": 0.0 if count == 1 else 0.75 * side})
	# Thêm 30% so với "đủ trạm + 20% dự bị": tàu đông hơn, người thêm vào là dự bị.
	var n_res := roundi((out.size() + ceili(out.size() * 0.2)) * CREW_SCALE) - out.size()
	# Dự bị như cũ ở phòng ngủ / bếp; phần đông thêm đứng trên boong chính (khoang tàu nhỏ không nhét nổi).
	var n_below := mini(n_res, ceili(out.size() * 0.2))
	# Hai người lo pháo đuôi lấy từ suất dự bị (sức chứa tàu không đổi).
	for mz: Vector3 in s.built.get("stern_muzzles", []):
		var sx := signf(mz.x)
		var sp := Vector3(mz.x + 0.75 * sx, 0.0, mz.z - 2.0)
		sp.y = ShipLayout.floor_y(p, sp.x, sp.z)
		if not _standable(p, deck_ob, hold_ob, sp):
			sp = ShipLayout.free_near(p, deck_ob, sp)
		out.append({"kind": "chaser", "pos": sp, "level": 0, "yaw": 0.0, "gun": -1})
		n_res -= 1
	n_res = maxi(0, n_res)
	n_below = mini(n_below, n_res)
	var spots := _reserve_spots(p, deck_ob, hold_ob, n_below)
	spots.append_array(_deck_spots(s, n_res - spots.size(), out))
	for at3: Vector3 in spots:
		out.append({"kind": "reserve", "pos": at3, "level": ShipLayout.deck_of(p, at3), "yaw": randf() * TAU, "gun": -1})
	return out


## Hai người không đứng chồng lên nhau: né cầu thang, né vật cản hay làm hai trạm pháo rơi vào cùng một điểm. Chỗ `at` đã
## có ai trong `taken`, hay chắn miệng thang, thì lấy chỗ trống gần nhất đi thẳng tới được; chật quá thì đành để nguyên.
static func _apart(p: Dictionary, deck_ob: Array, hold_ob: Array, at: Vector3, taken: Array) -> Vector3:
	var clash := func(v: Vector3) -> bool:
		return at_mouth(p, v) or taken.any(func(q: Vector3) -> bool: return absf(q.y - v.y) < 1.0 and Vector2(q.x - v.x, q.z - v.z).length() < 0.6)
	if not clash.call(at):
		return at
	var lv := ShipLayout.deck_of(p, at)
	for r: float in [0.65, 0.85, 1.1, 1.4]:
		for k in 12:
			var step := Vector2.from_angle(TAU * k / 12.0) * r
			var v := Vector3(at.x + step.x, _floor(p, lv, at.x + step.x, at.z + step.y), at.z + step.y)
			if clash.call(v) or absf(v.y - at.y) > 0.3 or _out_of_pocket(p, lv, v.x, v.z) != v.z or _on_side_stairs(p, v):
				continue
			var free := true
			for i in range(1, 5):
				var m := at.lerp(v, i / 4.0)
				free = free and _standable(p, deck_ob, hold_ob, Vector3(m.x, _floor(p, lv, m.x, m.z), m.z))
			if free:
				return v
	return at


## Chỗ nằm kẹt giữa miệng cầu thang và vách tàu không có lối vào: dời ra quá đầu thang.
static func _out_of_pocket(p: Dictionary, lv: int, x: float, z: float) -> float:
	for st: Dictionary in ShipLayout.stairs(p):
		if int(st.i) != lv and int(st.i) != lv + 1:
			continue
		var xm: float = (float(st.x0) + float(st.x1)) * 0.5
		var z0 := minf(st.z_top, st.z_bot)
		var z1 := maxf(st.z_top, st.z_bot)
		if signf(x) == signf(xm) and absf(x) > absf(xm) - 0.9 and z > z0 - 0.6 and z < z1 + 0.6:
			return z0 - 0.75 if z - z0 < z1 - z else z1 + 0.75
	return z


## AF6: tàu nhỏ (Én Biển): dải boong giữa miệng hầm và mạn bị hai khẩu pháo bịt cả hai đầu, không ai bước vào được. Xếp
## người ra đó thì họ đi tới đi lui rồi phải nhấc qua. Thử một lần cho mỗi cỡ tàu bằng đúng cách dò đường của thuỷ thủ.
static var _side_shut := {}

static func _shut_in(s: Ship, at: Vector3) -> bool:
	var p: Dictionary = s.prof
	if ShipLayout.stairs(p).is_empty() or ShipLayout.deck_of(p, at) != 0:
		return false
	var st: Dictionary = ShipLayout.stairs(p)[0]
	var z0 := minf(st.z_top, st.z_bot)
	var z1 := maxf(st.z_top, st.z_bot)
	if at.x < float(st.x1) or at.z < z0 - 0.1 or at.z > z1 + 0.1:
		return false
	var key := _shut_key(p)
	if not _side_shut.has(key):
		var way := _shut_search(s)
		way.whole = true
		way.step()
		_side_shut[key] = not way.exact
	return _side_shut[key]


static func _shut_key(p: Dictionary) -> Vector4:
	return Vector4(p.L, p.B, p.F, p.n)


static func _shut_search(s: Ship) -> DeckSearch:
	var p: Dictionary = s.prof
	var st: Dictionary = ShipLayout.stairs(p)[0]
	var zm := (minf(st.z_top, st.z_bot) + maxf(st.z_top, st.z_bot)) * 0.5
	var x := (float(st.x1) + ShipLayout.deck_half_width(p, zm)) * 0.5
	var from := ShipLayout.free_near(p, s.obstacles, Vector3(x, ShipLayout.floor_y(p, x, zm), zm))
	var out_z := float(st.z_top) - signf(float(st.z_bot) - float(st.z_top)) * 0.7
	var xm := (float(st.x0) + float(st.x1)) * 0.5
	return DeckSearch.new(s, from, Vector3(xm, ShipLayout.floor_y(p, xm, out_z), out_z), true, true)


## AG5: dò trước lối đó, rải qua nhiều khung (cỡ tàu bị bịt lối phải quét hết boong, ~50 ms). true = đã biết kết quả,
## xếp trạm được rồi. Gọi mỗi khung với cùng một con tàu.
static func warm_shut(s: Ship) -> bool:
	if ShipLayout.stairs(s.prof).is_empty() or _side_shut.has(_shut_key(s.prof)):
		return true
	var way: DeckSearch = s.get_meta("shut_search") if s.has_meta("shut_search") else null
	if way == null:
		way = _shut_search(s)
		s.set_meta("shut_search", way)
	if not way.step():
		return false
	s.remove_meta("shut_search")
	_side_shut[_shut_key(s.prof)] = not way.exact
	return true


## Từ lối đi giữa khoang bước ngang tới được chỗ này không (khỏi xếp người vào hốc sát vách).
static func _reachable(p: Dictionary, deck_ob: Array, hold_ob: Array, at: Vector3) -> bool:
	var from := Vector3(signf(at.x) * 0.73, at.y, at.z)
	for i in 40:
		var d := Vector2(at.x - from.x, at.z - from.z)
		if d.length() < 0.2:
			return true
		var step := d.limit_length(0.12)
		from = ShipLayout.walk(p, deck_ob, hold_ob, from, step, true, false)
	return false


## Chỗ đứng thoáng trên boong chính: quanh chỗ đó cũng đi được, cách các trạm khác và nhau.
static func _deck_spots(s: Ship, n: int, taken: Array) -> Array:
	var p: Dictionary = s.prof
	var deck_ob: Array = s.obstacles
	var hold_ob: Array = s.built.get("obstacles_hold", [])
	var out: Array = []
	for t in 900:
		if out.size() >= n:
			break
		var z := ShipLayout.z_of(p, 0.14 + fmod(t * 0.618, 1.0) * 0.72)
		var x := (0.35 + 0.65 * float(t % 4)) * (1.0 if (t / 4) % 2 == 0 else -1.0)
		var at := Vector3(x, ShipLayout.floor_y(p, x, z), z)
		# Đợt đầu đòi thoáng; chỗ hết thì nới dần.
		var gap := 1.1 if t < 300 else (0.8 if t < 600 else 0.6)
		var room := 0.35 if t < 600 else 0.15
		var free := _standable(p, deck_ob, hold_ob, at)
		for o: Vector2 in [Vector2(room, 0), Vector2(-room, 0), Vector2(0, room), Vector2(0, -room)]:
			if not free:
				break
			var side := Vector3(x + o.x, ShipLayout.floor_y(p, x + o.x, z + o.y), z + o.y)
			free = _standable(p, deck_ob, hold_ob, side)
		if not free or _shut_in(s, at) or (t < 600 and at_mouth(p, at)):
			continue
		if out.any(func(q: Vector3) -> bool: return q.distance_to(at) < gap):
			continue
		if taken.any(func(st: Dictionary) -> bool: return int(st.level) == 0 and (st.pos as Vector3).distance_to(at) < gap):
			continue
		out.append(at)
	return out


## Chỗ cho người dự bị: phòng ngủ và bếp (tàu không có bếp thì kho).
static func _reserve_spots(p: Dictionary, deck_ob: Array, hold_ob: Array, n: int) -> Array:
	var rooms: Array = []
	for r: Dictionary in ShipLayout.rooms(p):
		if str(r.kind) in ["ngu", "bep"]:
			rooms.append(r)
	if rooms.is_empty():
		for r2: Dictionary in ShipLayout.rooms(p):
			if str(r2.kind) == "kho":
				rooms.append(r2)
	var out: Array = []
	var k := 0
	var tries := 0
	while out.size() < n and tries < n * 12 and not rooms.is_empty():
		var r: Dictionary = rooms[k % rooms.size()]
		var i: int = r.level
		var f := fmod(0.17 + tries * 0.618, 1.0)
		var z: float = lerpf(float(r.z0) + 0.8, float(r.z1) - 0.8, f)
		var x := (0.4 + 0.9 * float(tries % 3)) * (1.0 if tries % 2 == 0 else -1.0)
		var at := Vector3(x, ShipLayout.level_y(p, i), z)
		tries += 1
		if not _standable(p, deck_ob, hold_ob, at) or at_mouth(p, at) or not _reachable(p, deck_ob, hold_ob, at):
			continue
		var ok := true
		for o: Vector3 in out:
			if o.distance_to(at) < 0.9:
				ok = false
				break
		if ok:
			out.append(at)
			k += 1
	return out


## Số thuỷ thủ tối đa của một con tàu = số trạm (đủ mỗi trạm một người).
static func max_for(s: Ship) -> int:
	return stations(s).size()


# =====================================================================
# Đường đi trên tàu (toạ độ cục bộ): đi thẳng trong một tầng, qua cửa vách, lên / xuống cầu thang,
# lên lầu lái / boong mũi bằng cầu thang hai bên mạn. Chỉ là chuỗi điểm; từng bước đi vẫn qua ShipLayout.walk.
# =====================================================================

## Vùng trên boong chính: "q" lầu lái, "f" boong mũi, "m" giữa.
static func _zone(p: Dictionary, pos: Vector3) -> String:
	var t := ShipLayout.t_of(p, pos.z)
	if t >= float(p.qs):
		# Dưới boong lái (cửa phòng thuyền trưởng, trong phòng) vẫn là boong chính.
		return "q" if pos.y > ShipLayout.floor_y(p, pos.x, pos.z) - 0.9 else "m"
	if float(p.fe) > 0.0 and t <= float(p.fe):
		return "f"
	return "m"


static func _deck_route(p: Dictionary, a: Vector3, b: Vector3) -> Array:
	var out: Array = []
	var za := _zone(p, a)
	var zb := _zone(p, b)
	var side := signf(b.x) if absf(b.x) > 0.3 else (signf(a.x) if absf(a.x) > 0.3 else 1.0)
	var L: float = p.L
	if za != zb:
		# Đi qua cầu thang hai bên mạn (vùng giữa lan can và vách).
		for zone: String in [za, zb]:
			if zone == "m":
				continue
			var lo_t: float
			var hi_t: float
			if zone == "q":
				lo_t = float(p.qs) - ShipLayout.stair_len(p) / L
				hi_t = float(p.qs)
			else:
				lo_t = float(p.fe)
				hi_t = float(p.fe) + ShipLayout.fore_stair_len(p) / L
			var tm := (lo_t + hi_t) * 0.5
			var zm := ShipLayout.z_of(p, tm)
			var x := side * (ShipLayout.stair_inner(p, tm) + ShipLayout.deck_half_width(p, zm)) * 0.5
			var main_end := ShipLayout.z_of(p, lo_t - 0.02) if zone == "q" else ShipLayout.z_of(p, hi_t + 0.02)
			var high_end := ShipLayout.z_of(p, hi_t + 0.02) if zone == "q" else ShipLayout.z_of(p, lo_t - 0.02)
			var pair: Array = [Vector3(x, ShipLayout.floor_y(p, x, main_end), main_end), Vector3(x, ShipLayout.floor_y(p, x, high_end), high_end)]
			# Đầu kia nằm lọt giữa hai cầu thang mạn (trước vách lầu lái): bước vào phía giữa tàu trước, không thì đi chéo là
			# leo ngược lên bậc rồi vướng tay vịn.
			var other := b if zone == za else a
			var beside: bool = _zone(p, other) == "m" and (other.z > main_end if zone == "q" else other.z < main_end)
			if beside and absf(other.x) < ShipLayout.stair_inner(p, tm):
				var xi := side * (ShipLayout.stair_inner(p, tm) - 0.6)
				pair.push_front(Vector3(xi, ShipLayout.floor_y(p, xi, main_end), main_end))
			if zone == za:
				pair.reverse()
			out.append_array(pair)
	out.append(b)
	return out


## Ô cầu thang chiếm chỗ trên tầng i: thang đi lên (i) và thang đi xuống (i + 1). Trên boong chỉ có miệng thang 1.
static func _blocks(p: Dictionary, i: int) -> Array:
	var out: Array = []
	for st: Dictionary in ShipLayout.stairs(p):
		if int(st.i) == i or int(st.i) == i + 1:
			out.append(st)
	return out


static func _hits_box(st: Dictionary, a: Vector3, b: Vector3) -> bool:
	var n := maxi(2, int(Vector2(b.x - a.x, b.z - a.z).length() / 0.2))
	for k in n + 1:
		var q := a.lerp(b, k / float(n))
		if q.x > float(st.x0) - 0.35 and q.x < float(st.x1) + 0.35 \
				and q.z > minf(st.z_top, st.z_bot) - 0.35 and q.z < maxf(st.z_top, st.z_bot) + 0.35:
			return true
	return false


## Đoạn a → b trong tầng i cắt qua ô cầu thang thì lách vào phía giữa tàu mà đi vòng.
static func _detour(p: Dictionary, a: Vector3, b: Vector3, i: int) -> Array:
	for st: Dictionary in _blocks(p, i):
		var xm: float = (float(st.x0) + float(st.x1)) * 0.5
		# Dải boong bên mạn cạnh miệng hầm không có lối qua (_shut_in): vòng qua phía giữa tàu.
		var shut: bool = i == 0 and bool(_side_shut.get(Vector4(p.L, p.B, p.F, p.n), false))
		if shut and minf(a.x, b.x) > xm and minf(a.z, b.z) < minf(st.z_top, st.z_bot) and maxf(a.z, b.z) > maxf(st.z_top, st.z_bot):
			var za := minf(st.z_top, st.z_bot) - 0.55 if a.z < b.z else maxf(st.z_top, st.z_bot) + 0.55
			var zb := minf(st.z_top, st.z_bot) - 0.55 if a.z > b.z else maxf(st.z_top, st.z_bot) + 0.55
			return [Crew._at(p, i, float(st.x0) - 0.65, za, a.y), Crew._at(p, i, float(st.x0) - 0.65, zb, a.y)]
		if not _hits_box(st, a, b):
			continue
		var inner: float = float(st.x0) - 0.65 if xm > 0.0 else float(st.x1) + 0.65
		var z0 := minf(st.z_top, st.z_bot) - 0.55
		var z1 := maxf(st.z_top, st.z_bot) + 0.55
		# Cả hai đầu cùng một bên, ngoài ô thang: đi thẳng được. Không bỏ qua thì điểm vòng ở mép ô (còn trong lề)
		# bị đẩy vòng tiếp sang mép bên kia, thành đường đi tới rồi đi lui.
		if minf(a.x, b.x) > float(st.x1) + 0.25 or maxf(a.x, b.x) < float(st.x0) - 0.25:
			continue
		# Điểm đến nằm hẳn bên kia ô thang (vd chỗ tựa lan can cạnh miệng hầm): vòng qua đầu thang gần hơn.
		var bx0: float = st.x0
		var bx1: float = st.x1
		if (a.x < bx0 and b.x > bx1) or (a.x > bx1 and b.x < bx0):
			var end := z0 if absf(a.z - z0) + absf(b.z - z0) <= absf(a.z - z1) + absf(b.z - z1) else z1
			if shut:
				end = z0 if (a.z if a.x > bx1 else b.z) < (z0 + z1) * 0.5 else z1
			return [Crew._at(p, i, a.x, end, a.y), Crew._at(p, i, b.x, end, a.y)]
		var dir := signf(b.z - a.z) if absf(b.z - a.z) > 0.01 else 1.0
		var near_end := z0 if dir > 0.0 else z1
		var far_end := z1 if dir > 0.0 else z0
		var pts: Array = []
		var ay := a.y
		# Đang đứng cạnh thang thì bước ngang ra trước; không thì tới đầu thang gần.
		if a.z > z0 and a.z < z1:
			pts.append(Crew._at(p, i, inner, a.z, ay))
		else:
			pts.append(Crew._at(p, i, inner, near_end, ay))
		if (b.z - far_end) * dir > 0.0 or b.z < z0 or b.z > z1:
			pts.append(Crew._at(p, i, inner, far_end if (b.z < z0 or b.z > z1) else b.z, ay))
		else:
			pts.append(Crew._at(p, i, inner, b.z, ay))
		return pts
	return []


static func _at(p: Dictionary, i: int, x: float, z: float, y_hint: float) -> Vector3:
	# Không đặt điểm đi vòng vào chân cột buồm.
	var clear: float = 0.12 + float(p.L) * 0.006 + 0.75
	for mz: float in p.get("mast_z", []):
		if Vector2(x, z - mz).length() < clear:
			x = (signf(x) if absf(x) > 0.01 else -1.0) * clear
	if i == 0:
		return Vector3(x, ShipLayout.floor_y(p, x, z), z)
	return Vector3(x, ShipLayout.level_y(p, i), z)


## Chèn đoạn đi vòng cầu thang vào chuỗi điểm cùng tầng (bắt đầu từ a).
static func _with_detours(p: Dictionary, a: Vector3, pts: Array, i: int) -> Array:
	var out: Array = []
	var prev := a
	for q: Vector3 in pts:
		var guard := 0
		var extra := _detour(p, prev, q, i)
		while not extra.is_empty() and guard < 3:
			guard += 1
			out.append_array(extra)
			prev = extra[extra.size() - 1]
			extra = _detour(p, prev, q, i)
		out.append(q)
		prev = q
	return out


static func _level_route(p: Dictionary, a: Vector3, b: Vector3, i: int) -> Array:
	return _with_detours(p, a, _level_route_raw(p, a, b, i), i)


static func _level_route_raw(p: Dictionary, a: Vector3, b: Vector3, i: int) -> Array:
	if i == 0:
		return _deck_route(p, a, b)
	var out: Array = []
	# Tàu lớn: ra / vào trạm xá và phòng thuyền phó phải qua đúng cửa.
	var side_a := ShipLayout.bay_side(p, a)
	var side_b := ShipLayout.bay_side(p, b)
	var bay := ShipLayout.sick_bay(p)
	if side_a != 0 and side_a != side_b:
		var dx := side_a * ShipLayout.BAY_DOOR_X
		out.append(Vector3(dx, ShipLayout.level_y(p, i), float(bay.z0) + 0.6))
		a = Vector3(dx, ShipLayout.level_y(p, i), float(bay.z0) - 0.6)
		out.append(a)
	var dir := signf(b.z - a.z)
	var ws: Array = []
	for w: Dictionary in ShipLayout.walls(p):
		var wz: float = w.z
		if int(w.level) == i and (wz - a.z) * (wz - b.z) < 0.0:
			ws.append(w)
	ws.sort_custom(func(u: Dictionary, v: Dictionary) -> bool: return (float(u.z) - float(v.z)) * dir < 0.0)
	for w2: Dictionary in ws:
		var x := clampf(a.x, -float(w2.door) + 0.4, float(w2.door) - 0.4)
		out.append(Vector3(x, ShipLayout.level_y(p, i), float(w2.z) - dir * 0.7))
		out.append(Vector3(x, ShipLayout.level_y(p, i), float(w2.z) + dir * 0.7))
	if side_b != 0 and side_a != side_b:
		out.append(Vector3(side_b * ShipLayout.BAY_DOOR_X, ShipLayout.level_y(p, i), float(bay.z0) - 0.6))
		out.append(Vector3(side_b * ShipLayout.BAY_DOOR_X, ShipLayout.level_y(p, i), float(bay.z0) + 0.6))
	out.append(b)
	return out


## [đầu trên, chân] của một cầu thang: chỗ đặt chân ngoài thang 0,7 m.
static func _stair_ends(p: Dictionary, st: Dictionary) -> Array:
	var dz := signf(float(st.z_bot) - float(st.z_top))
	var xm: float = (float(st.x0) + float(st.x1)) * 0.5
	var i: int = st.i
	return [Vector3(xm, ShipLayout.floor_y(p, xm, float(st.z_top) - dz * 0.7) if i == 1 else ShipLayout.level_y(p, i - 1), float(st.z_top) - dz * 0.7),
		Vector3(xm, ShipLayout.level_y(p, i), float(st.z_bot) + dz * 0.7)]


## Đứng ở đây là chắn lối lên xuống một cầu thang (ai qua cũng phải lách xuyên người): sát hơn MOUTH_R tính từ quãng giữa
## miệng / chân thang và chỗ đặt chân ngoài thang.
const MOUTH_R := 0.58

static func at_mouth(p: Dictionary, at: Vector3) -> bool:
	for st: Dictionary in ShipLayout.stairs(p):
		var ends := _stair_ends(p, st)
		for k in 2:
			var e: Vector3 = ends[k]
			if absf(e.y - at.y) > 1.0:
				continue
			var z0: float = st.z_top if k == 0 else st.z_bot
			var near := Vector2(e.x, clampf(at.z, minf(z0, e.z), maxf(z0, e.z)))
			if near.distance_to(Vector2(at.x, at.z)) < MOUTH_R:
				return true
	return false


## Chuỗi điểm từ a tới b (cục bộ, mọi tầng). Điểm cuối là b.
static func route(p: Dictionary, a: Vector3, b: Vector3) -> Array:
	var out: Array = []
	var cur := a
	var lv := ShipLayout.deck_of(p, a)
	var goal := ShipLayout.deck_of(p, b)
	# Đang ở giữa cầu thang (bị gọi đi việc khác lúc đang lên xuống): đi nốt ra đầu thang đã, đừng chỉ ngang qua thành thang.
	var on := ShipLayout.stair_at(p, a)
	if not on.is_empty() and absf(a.y - ShipLayout._ramp_y(p, on, a.x, a.z)) < 0.35:
		var k: int = on.i
		var ends := _stair_ends(p, on)
		cur = ends[1] if goal >= k else ends[0]
		lv = k if goal >= k else k - 1
		out.append(cur)
	var guard := 0
	while lv != goal and guard < 8:
		guard += 1
		var down := goal > lv
		var st: Dictionary = ShipLayout.stairs(p)[lv if down else lv - 1]
		var i: int = st.i
		var ends := _stair_ends(p, st)
		var enter: Vector3 = ends[0] if down else ends[1]
		var leave: Vector3 = ends[1] if down else ends[0]
		out.append_array(_level_route(p, cur, enter, lv))
		out.append(leave)
		cur = leave
		lv = i if down else i - 1
	out.append_array(_level_route(p, cur, b, lv))
	return out


# =====================================================================
# Sinh hoạt lúc biển yên: chỗ làm việc / nghỉ ngơi trên tàu. Pháo thủ và người dự bị tự chọn,
# báo động thì bỏ việc chạy về trạm.
# =====================================================================

## Mỗi chỗ: {act, pos, yaw, anim, level, group}. group >= 0 = cùng một nhóm tán gẫu / nhảy múa.
static func activity_spots(s: Ship) -> Array:
	var p: Dictionary = s.prof
	var deck_ob: Array = s.obstacles
	var hold_ob: Array = s.built.get("obstacles_hold", [])
	var out: Array = []
	var add := func(act: String, at: Vector3, yaw: float, anim: String, group := -1) -> void:
		if _standable(p, deck_ob, hold_ob, at) and not _shut_in(s, at) and not _on_side_stairs(p, at):
			out.append({"act": act, "pos": at, "yaw": yaw, "anim": anim, "level": ShipLayout.deck_of(p, at), "group": group})
	var on_deck := func(x: float, z: float) -> Vector3:
		return Vector3(x, ShipLayout.floor_y(p, x, z), z)
	# Tựa lan can hai bên mạn.
	var t := 0.24
	while t < 0.70:
		var z := ShipLayout.z_of(p, t)
		for side: float in [1.0, -1.0]:
			add.call("rail", on_deck.call(side * (ShipLayout.deck_half_width(p, z) - 0.45), z), side * PI * 0.5, "u2/Idle_Rail")
		t += 4.5 / float(p.L)
	# Câu cá / ngắm biển ở đuôi tàu.
	# Sát lan can hai mạn phía lái, mặt quay ra biển (trước đây đặt giữa boong nên câu xuống sàn tàu).
	for tf: float in [0.76, 0.84, 0.91]:
		var zs := ShipLayout.z_of(p, tf)
		for side: float in [1.0, -1.0]:
			add.call("fish", on_deck.call(side * (ShipLayout.deck_half_width(p, zs) - 0.45), zs), side * PI * 0.5, "u2/Idle_Rail")
	# Lau boong, sửa chữa quanh chân cột.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(float(p.L) * 31.0)
	for k in maxi(3, int(float(p.L) / 6.0)):
		var z2 := ShipLayout.z_of(p, rng.randf_range(0.28, 0.66))
		var x2 := rng.randf_range(-0.6, 0.6) * ShipLayout.deck_half_width(p, z2)
		add.call("scrub", on_deck.call(x2, z2), rng.randf() * TAU, "Fixing_Kneeling")
	for m: Dictionary in s.mast_list:
		var zm: float = float(m.z) - float(m.r) - 1.0
		add.call("repair", on_deck.call(0.0, zm), PI, "u2/TreeChopping")
	# Nhóm tán gẫu trên boong (đứng) và nhóm nhảy múa ban đêm.
	var groups := 0
	for k2 in maxi(1, int(float(p.L) / 16.0)):
		var zc := ShipLayout.z_of(p, lerpf(0.33, 0.62, (k2 + 0.5) / maxf(1.0, float(p.L) / 16.0)))
		var xc := (1.0 if k2 % 2 == 0 else -1.0) * ShipLayout.deck_half_width(p, zc) * 0.35
		var dance := k2 == 0
		for j in 3:
			var a := TAU * j / 3.0
			var at: Vector3 = on_deck.call(xc + cos(a) * 0.85, zc + sin(a) * 0.85)
			add.call("dance" if dance else "chat", at, atan2(xc - at.x, zc - at.z), "Dance" if dance else "Idle_Talking", groups)
		groups += 1
	# Dưới boong: bếp ăn uống, phòng ngủ nghỉ, kho khuân hàng.
	for r: Dictionary in ShipLayout.rooms(p):
		var i: int = r.level
		var y := ShipLayout.level_y(p, i)
		var length: float = float(r.z1) - float(r.z0)
		var cnt := clampi(int(length / 2.5), 1, 6)
		for k3 in cnt:
			var z3: float = lerpf(float(r.z0) + 1.0, float(r.z1) - 1.0, (k3 + 0.5) / cnt)
			var x3 := (0.6 + 0.5 * float(k3 % 2)) * (1.0 if k3 % 2 == 0 else -1.0)
			match str(r.kind):
				"bep":
					# Đứng uống ở lối đi (người ngồi ăn dùng ghế thật, thêm ở dưới).
					if k3 % 3 == 0:
						add.call("drink", Vector3(x3, y, z3), rng.randf() * TAU, "u2/Consume")
				"kho":
					add.call("carry", Vector3(x3, y, z3), rng.randf() * TAU, "PickUp_Table")
	# Chỉ ngồi khi có ghế thật (ShipBuilder dựng ghế và ghi lại chỗ ngồi).
	for seat: Dictionary in s.built.get("seats", []):
		if seat.has("lie"):
			if _standable(p, deck_ob, hold_ob, seat.near):
				out.append({"act": "sleep", "pos": seat.near, "lie": seat.lie, "yaw": seat.yaw, "level": seat.level, "anim": Human.A_IDLE, "group": -1})
			continue
		if _standable(p, deck_ob, hold_ob, seat.near):
			out.append({"act": seat.kind, "pos": seat.near, "seat": seat.seat, "yaw": seat.yaw, "level": seat.level,
				"anim": "Sitting_Talking" if str(seat.kind) == "eat" else "Sitting_Idle", "group": -1})
	return out


## Bộ đồ riêng cho từng người (cố định theo seed): thuyền viên mỗi người một kiểu, hải tặc theo băng, hải quân đồng phục
## theo nước (nat = Ship.nation). Trong 7 lính hải quân: 4 thuỷ binh, 2 lính bộ, 1 ngự lâm.
static func outfit(faction: String, seed_v: int, nat := "") -> Variant:
	var ma := "sailor"
	match faction:
		"navy":
			ma = HumanOutfit.quan(nat, ["thuy_binh", "linh", "thuy_binh", "thuy_binh", "linh", "ngu_lam", "thuy_binh"][absi(seed_v) % 7])
		"pirate":
			ma = HumanOutfit.cuop(nat)
	return Human.resolve_outfit({"ma": ma, "female": false}, absi(seed_v) * 7919 + 17)


## Người chỉ huy trên tàu của một phe.
static func captain_outfit(faction: String, seed_v: int, nat := "") -> Variant:
	var ma := "merchant"
	if faction == "navy":
		ma = HumanOutfit.quan(nat, "si_quan")
	elif faction == "pirate":
		ma = HumanOutfit.cuop(nat, true)
	return Human.resolve_outfit({"ma": ma, "female": false}, absi(seed_v) * 7919 + 17)
