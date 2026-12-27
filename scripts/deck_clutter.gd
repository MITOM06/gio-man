class_name DeckClutter
extends RefCounted
## Đồ bày trên boong chính theo phe (AL2). Cướp biển: bừa bộn, mỗi băng một kiểu (Đầu Lâu rượu và xương, Rắn Lục lưới và
## giỏ, Cá Nhám đồ nghề săn cá). Hải quân: dây cuộn tròn dẹt, thùng nước chữa cháy xếp hàng, võng cuộn trong lưới trên mạn,
## giá đạn, giá súng. Tàu buôn: hàng chất đống phủ bạt chằng dây. Tàu người chơi: vài món gọn.
## Mọi món tìm chỗ qua Spots: áp mạn hoặc giữa boong, tránh pháo và chỗ tổ pháo đứng, chân dây chằng, thang mạn, chỗ áp mạn,
## cầu thang, miệng hầm, cửa khoang, trạm buồm, bánh lái, và chừa lối đi rộng tối thiểu LANE.
## Chạy ngay sau _build_deck / _build_boats (ShipBuilder._begin_job). Kiểm: tools/layout_check.tscn dựng đủ mọi phe.

const Geo := ShipBuilder.Geo
const Kit := ShipBuilder.Kit
const LANE := 0.86      # lối đi còn lại cạnh một món (người cần 0,6 m)

const WOODS := [Color(0.36, 0.26, 0.16), Color(0.29, 0.20, 0.125), Color(0.42, 0.32, 0.21)]
const RAGS := [Color(0.44, 0.38, 0.29), Color(0.30, 0.31, 0.32), Color(0.27, 0.125, 0.10), Color(0.24, 0.29, 0.36), Color(0.36, 0.33, 0.24), Color(0.52, 0.47, 0.38)]


## Tìm chỗ đặt đồ trên boong. Mọi hình coi như chữ nhật (x, z).
class Spots extends RefCounted:
	var cx: Dictionary
	var p: Dictionary
	var rng := RandomNumberGenerator.new()
	var keep: Array = []        # [x, z, r]: chỗ người đứng / đi qua, không món nào lấn vào
	var solid: Array = []       # [x0, z0, x1, z1]
	var full: Array = []        # [w, d, t0, t1] đã tìm khắp mạn mà không còn chỗ: món bằng hoặc to hơn khỏi tìm lại
	var zone: Array = []        # như solid nhưng là lối đi (cầu thang): cấm đè, không tính khe

	func _init(c: Dictionary) -> void:
		cx = c
		p = c.p
		rng.seed = hash(str(c.spec["id"]) + str(c.faction).get_slice("~", 0))
		for o: Dictionary in c.out.obstacles_deck:
			var r: float = float(o.r)
			var ox: float = o.get("x", 0.0)
			# Vật cản tròn của khẩu pháo rộng hơn khẩu thật: dùng hộp bao bên dưới cho sát.
			if (c.out.footprints as Array).any(func(f: Dictionary) -> bool: return str(f.n).begins_with("phao") and int(f.l) == 0 and ox > f.lo.x and ox < f.hi.x and absf((f.lo.z + f.hi.z) * 0.5 - float(o.z)) < 0.1):
				continue
			solid.append([ox - r, float(o.z) - r, ox + r, float(o.z) + r])
		for f: Dictionary in (c.kit as Kit).foot:
			solid.append([f.lo.x, f.lo.z, f.hi.x, f.hi.z])
		for f: Dictionary in c.out.footprints:
			if int(f.l) != 0:
				continue
			solid.append([f.lo.x, f.lo.z, f.hi.x, f.hi.z])
			if str(f.n).begins_with("phao"):
				# Tổ pháo đứng sau khẩu, đi lại hai bên khẩu.
				var sx := signf((f.lo as Vector3).x + (f.hi as Vector3).x)
				var x_in: float = f.lo.x if sx > 0.0 else f.hi.x
				keep.append([x_in - 0.45 * sx, (f.lo.z + f.hi.z) * 0.5, 0.95])
		for m: Dictionary in c.masts:
			var z: float = float(m.z) + float(m.r) + 0.9
			for x: float in [0.0, float(m.r) + 1.1, -float(m.r) - 1.1]:
				keep.append([x, z, 0.55])
			for sx: float in [1.0, -1.0]:
				var f := ShipLayout.shroud_foot(p, m, sx)
				keep.append([f.x, f.z, 1.0])
		for sx: float in [1.0, -1.0]:
			var g := ShipLayout.gangway(p, sx)
			keep.append([g.x, g.z, 1.7])
			for t: float in ShipLayout.ladders(p):
				keep.append([ShipLayout.deck_half_width(p, ShipLayout.z_of(p, t)) * sx, ShipLayout.z_of(p, t), 1.25])
		var qs: float = p.qs
		var zq := ShipLayout.z_of(p, qs)
		var inner := ShipLayout.stair_inner(p, qs)
		var sl := ShipLayout.stair_len(p)
		keep.append([0.0, zq - 0.9, 1.1])
		for sx: float in [1.0, -1.0]:
			var a := [(inner - 0.15) * sx, zq - sl - 1.1, 40.0 * sx, zq + 1.1]
			zone.append([minf(a[0], a[2]), a[1], maxf(a[0], a[2]), a[3]])
		if float(p.fe) > 0.0:
			var zf := ShipLayout.z_of(p, p.fe)
			var inf := ShipLayout.stair_inner(p, p.fe)
			for sx: float in [1.0, -1.0]:
				var x0 := (inf - 0.15) * sx
				zone.append([minf(x0, 40.0 * sx), zf - 1.0, maxf(x0, 40.0 * sx), zf + ShipLayout.fore_stair_len(p) + 1.0])
		var h: Dictionary = ShipLayout.stairs(p)[0]
		solid.append([h.x0 - 0.1, minf(h.z_top, h.z_bot), h.x1 + 0.1, maxf(h.z_top, h.z_bot)])
		keep.append([(h.x0 + h.x1) * 0.5, minf(h.z_top, h.z_bot) - 0.7, 0.8])
		keep.append([(h.x0 + h.x1) * 0.5, maxf(h.z_top, h.z_bot) + 0.7, 0.8])
		var hp := ShipLayout.helm_pos(p)
		keep.append([hp.x, hp.z, 1.3])
		for mz: Vector3 in c.out.get("stern_muzzles", []):
			keep.append([mz.x + 0.75 * signf(mz.x), mz.z - 2.0, 0.7])

		for k: Array in keep:
			_file(_keep_z, k, k[1] - k[2], k[1] + k[2])
		for q: Array in solid:
			_file(_solid_z, q, q[1] - LANE, q[3] + LANE)
		_hw_z0 = -float(p.L) * 0.5 - 1.0
		for i in int((float(p.L) + 2.0) / 0.25) + 2:
			_hw.append(ShipLayout.deck_half_width(p, _hw_z0 + i * 0.25))

	## Sổ tra theo mét dọc tàu: mỗi chỗ thử chỉ so với vật quanh đó, không phải cả trăm vật trên boong (dò một chỗ từng
	## mất tới 84 ms lúc máy bận, giật khung khi tàu địch hiện ra).
	var _keep_z := {}
	var _solid_z := {}
	var _hw := PackedFloat32Array()
	var _hw_z0 := 0.0

	func _file(book: Dictionary, q: Array, z0: float, z1: float) -> void:
		for c in range(floori(z0), floori(z1) + 1):
			if not book.has(c):
				book[c] = []
			(book[c] as Array).append(q)

	## deck_half_width tra bảng.
	func hw_at(z: float) -> float:
		var u := clampf((z - _hw_z0) / 0.25, 0.0, _hw.size() - 1.001)
		var i := int(u)
		return lerpf(_hw[i], _hw[i + 1], u - i)

	func y_at(x: float, z: float) -> float:
		return ShipLayout.floor_y(p, x, z)

	## by: vật mà món này được kê sát vào (không đòi lối đi ở giữa).
	func _ok(x: float, z: float, hx: float, hz: float, lane: bool, by: Array = []) -> bool:
		var r := [x - hx, z - hz, x + hx, z + hz]
		for q: Array in zone:
			if r[0] < q[2] and r[2] > q[0] and r[1] < q[3] and r[3] > q[1]:
				return false
		var edge := hw_at(z) - 0.3
		for c in range(floori(r[1]), floori(r[3]) + 1):
			for k: Array in _keep_z.get(c, []):
				var dx := maxf(maxf(r[0] - k[0], k[0] - r[2]), 0.0)
				var dz := maxf(maxf(r[1] - k[1], k[1] - r[3]), 0.0)
				if dx * dx + dz * dz < k[2] * k[2]:
					return false
			for q: Array in _solid_z.get(c, []):
				var gx := maxf(r[0] - q[2], q[0] - r[2])
				var gz := maxf(r[1] - q[3], q[1] - r[3])
				if gx < 0.03 and gz < 0.03:
					return false
				if not lane or q in by:
					continue
				# Hai món cách nhau một khe người không lọt nhưng trông như lối đi: thuỷ thủ kẹt vào đó.
				if gz < 0.35 and gx >= 0.03 and gx < LANE:
					return false
				if gx < 0.35 and gz >= 0.12 and gz < 0.66 and absf(x) + hx < edge:
					return false
		var y := y_at(x, z)
		for e: Vector2 in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(-hx, hz), Vector2(hx, hz)]:
			if absf(y_at(x + e.x, z + e.y) - y) > 0.16:
				return false
		return true

	func take(x: float, z: float, hx: float, hz: float) -> void:
		var q := [x - hx, z - hz, x + hx, z + hz]
		solid.append(q)
		_file(_solid_z, q, q[1] - LANE, q[3] + LANE)

	## Chỗ áp mạn cho món dài w (dọc tàu), sâu d (ngang), trong khoảng trạm t0..t1. {} nếu hết chỗ.
	func side(w: float, d: float, t0 := 0.10, t1 := 0.985) -> Dictionary:
		for q: Array in full:
			if w >= q[0] and d >= q[1] and t0 >= q[2] and t1 <= q[3]:
				return {}
		var n := maxi(int(float(p.L) * (t1 - t0) / 0.11), 40)
		n += 1 if n % 2 == 0 else 0
		var hop := 23 if n % 23 != 0 else 19
		var from := rng.randi() % n
		for i in n * 2:      # hai vòng: n lẻ nên vòng sau đổi mạn
			var k := (from + i * hop) % n
			var t := lerpf(t0, t1, k / float(n - 1))
			var z := ShipLayout.z_of(p, t)
			var sx := 1.0 if i % 2 == 0 else -1.0
			var hw := INF
			for e: float in [-0.5, 0.0, 0.5]:
				hw = minf(hw, hw_at(z + w * e))
			var x := (hw + 0.24 - d * 0.5) * sx      # deck_half_width đã trừ 0,35 m từ mặt trong mạn
			if absf(x) - d * 0.5 < 0.75:
				continue
			if _ok(x, z, d * 0.5, w * 0.5, true):
				take(x, z, d * 0.5, w * 0.5)
				return {"at": Vector3(x, y_at(x, z), z), "sx": sx, "yaw": -PI * 0.5 * sx}
		full.append([w, d, t0, t1])
		return {}

	## Kê sát hông xuồng, tời, thành miệng hầm: phía kia vẫn còn lối đi.
	func against(w: float, d: float) -> Dictionary:
		var hosts: Array = (cx.out.footprints as Array).filter(func(f: Dictionary) -> bool:
			var n := str(f.n)
			return int(f.l) == 0 and ((n.begins_with("xuong") and not n.contains("_")) or n == "go_ham_ben"))
		if hosts.is_empty():
			return {}
		var from := rng.randi() % hosts.size()
		for i in hosts.size() * 14:
			var f: Dictionary = hosts[(from + i) % hosts.size()]
			var sx := 1.0 if (i / hosts.size()) % 2 == 0 else -1.0
			var z := lerpf(f.lo.z + w * 0.5, f.hi.z - w * 0.5, rng.randf())
			var edge: float = f.hi.x if sx > 0.0 else f.lo.x
			var x := edge + (0.05 + d * 0.5) * sx
			if f.hi.z - f.lo.z < w or hw_at(z) - absf(x) - d * 0.5 < LANE:
				continue
			var by: Array = solid.filter(func(q: Array) -> bool: return q[0] >= f.lo.x - 0.6 and q[2] <= f.hi.x + 0.6 and q[1] <= f.hi.z + 1.3 and q[3] >= f.lo.z - 1.3)
			if _ok(x, z, d * 0.5, w * 0.5, true, by):
				take(x, z, d * 0.5, w * 0.5)
				return {"at": Vector3(x, y_at(x, z), z), "sx": -sx, "yaw": PI * 0.5 * sx}
		return {}

	## Chỗ giữa boong (hàng chất đống): hai bên còn lối đi.
	func centre(w: float, d: float, t0 := 0.18, t1 := 0.70) -> Dictionary:
		for i in 40:
			var t := lerpf(t0, t1, fmod(0.37 + i * 0.618, 1.0))
			var z := ShipLayout.z_of(p, t)
			for x: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
				if hw_at(z) - absf(x) - d * 0.5 < LANE:
					continue
				if _ok(x, z, d * 0.5, w * 0.5, true):
					take(x, z, d * 0.5, w * 0.5)
					return {"at": Vector3(x, y_at(x, z), z), "sx": 1.0, "yaw": 0.0}
		return {}


static func steps(cx: Dictionary) -> Array:
	var acts: Array = []
	_furnish(cx, acts)
	# Hộp giữ sổ chỗ trống, chung cho mọi bước; không cất trong cx vì Spots giữ cx (thành vòng, không giải phóng được).
	var box := {}
	return [_step.bind(cx, box, Callable())] + acts.map(func(a: Callable) -> Callable: return _step.bind(cx, box, a))


static func _step(cx: Dictionary, box: Dictionary, act: Callable) -> void:
	if not box.has("s"):
		box["s"] = Spots.new(cx)       # bước đầu chỉ làm việc này: pháo, xuồng, cột đã nằm đúng chỗ
		return
	var det: Geo = cx.det
	cx.det = cx.fine      # nút "Fine", tắt khi ở xa
	act.call(cx, box["s"])
	cx.det = det


## Ghi vào acts mọi việc bày biện theo phe, mỗi việc nhận (cx, Spots).
static func _furnish(cx: Dictionary, acts: Array) -> void:
	var fac: String = str(cx.faction)
	var nat := fac.get_slice("@", 1) if fac.contains("@") else ""
	var L: float = (cx.p as Dictionary).L
	if bool((cx.spec as Dictionary).get("fireship", false)):
		_fireship(acts, L)
		return
	if bool((cx.spec as Dictionary).get("whaler", false)):
		_run(acts, [_harpoons, _oil_casks, _rope_mess, _harpoons, _oil_casks], 6)
	if not fac.begins_with("player") and fac != "":
		acts.append(_boat_load.bind(fac.get_slice("@", 0).get_slice("~", 0), nat))
	match fac.get_slice("@", 0).get_slice("~", 0):
		"pirate":
			_pirate(acts, nat, L)
		"navy":
			_navy(acts, L)
		"merchant":
			_merchant(acts, L)
		_:
			_player(acts, L)


static func _run(acts: Array, list: Array, n: int) -> void:
	for i in n:
		acts.append(list[i % list.size()])


static func _pirate(acts: Array, nat: String, L: float) -> void:
	var list: Array = []
	match nat:
		"ran_luc":
			list = [_net_heap, _hammock, _sacks, _chest, _baskets, _rope_mess, _barrels_mess, _spars, _arms_tub, _crates_mess, _rag_heap]
		"ca_nham":
			list = [_harpoons, _fish_tubs, _net_heap, _barrels_mess, _bones, _rope_mess, _spars, _hammock, _crates_mess, _chest, _rag_heap]
		_:
			list = [_rum, _cage, _barrels_mess, _bones, _chest, _arms_tub, _crates_mess, _rope_mess, _hammock, _sacks, _rag_heap]
	# Giữa boong trước (khó tìm chỗ nhất), rồi các cụm lớn áp mạn, rồi món nhỏ nhét giữa hai khẩu pháo.
	acts.append(_heap.bind(nat))
	acts.append(_gaming)
	if L >= 32.0:
		acts.append(_heap.bind(nat))
	if L >= 44.0:
		acts.append(_heap.bind(nat))
	_run(acts, list, int(L * 0.36))
	_run(acts, [_small.bind(nat, true)], int(L * 0.14))
	_run(acts, [_small.bind(nat)], int(L * 0.42))
	acts.append(_floor_mess.bind(int(L * 0.55)))
	acts.append(_scorch.bind(int(L * 0.16)))
	acts.append(_litter.bind(int(L * 0.7), nat))
	acts.append(_washing.bind(2 if L < 30.0 else 3))
	acts.append(_stern_trophy.bind(nat).unbind(1))
	acts.append(_rail_junk.bind(int(L * 0.14)))


## Tàu hoả công: dầu hắc, bó củi khô, thùng thuốc súng chất kín boong, hắc ín loang lổ.
static func _fireship(acts: Array, L: float) -> void:
	_run(acts, [_brush.bind(true)], 2)
	_run(acts, [_tar_casks, _brush.bind(false), _powder_kegs, _tar_casks, _brush.bind(false), _rag_heap], int(L * 0.5))
	acts.append(_scorch.bind(int(L * 0.4)))


static func _navy(acts: Array, L: float) -> void:
	_run(acts, [_flemish, _shot_rack, _flemish, _arms_rack, _flemish, _shot_rack], int(L * 0.24))
	acts.append(_fire_buckets.unbind(1))
	if L >= 25.0:
		acts.append(_hammock_nets.unbind(1))


static func _merchant(acts: Array, L: float) -> void:
	_run(acts, [_cargo.bind(true)], 1 if L < 33.0 else (2 if L < 45.0 else 3))
	_run(acts, [_stowed.bind(true)], int(L * 0.10))
	_run(acts, [_cargo.bind(false), _barrel_row, _crates, _coop, _sacks, _spars, _flemish], int(L * 0.24))
	_run(acts, [_stowed.bind(false)], int(L * 0.30))
	acts.append(_fire_buckets.unbind(1))


static func _player(acts: Array, L: float) -> void:
	_run(acts, [_flemish, _shot_rack, _barrel_row, _spars, _flemish, _crates], int(L * 0.13))
	acts.append(_fire_buckets.unbind(1))


# =====================================================================
# Tiện ích
# =====================================================================

## Khung đặt đồ của một chỗ: gốc trên sàn, trục X chạy dọc mạn, trục Z hướng vào giữa boong.
static func _frame(at: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, at.yaw), at.at)


## Ghi hộp bao cả cụm thành vật cản. h = cao.
static func _block(cx: Dictionary, nm: String, at: Dictionary, w: float, d: float, h: float) -> void:
	var c: Vector3 = at.at
	var hx := d * 0.5 if absf(float(at.yaw)) > 0.1 else d * 0.5
	ShipBuilder._foot(cx, nm, 0, c + Vector3(-hx, 0, -w * 0.5), c + Vector3(hx, h, w * 0.5))


static func _wood(s: Spots) -> Color:
	var c: Color = WOODS[s.rng.randi() % WOODS.size()]
	return Color(c.r, c.g, c.b, ShipBuilder.M_WOOD)


static func _tint(s: Spots, dark: float) -> Color:
	var k := s.rng.randf_range(0.72, 1.0) * dark
	return Color(k, k * s.rng.randf_range(0.93, 1.0), k * s.rng.randf_range(0.86, 1.0))


## Chọc một món vào khung cục bộ của cụm.
static func _put(cx: Dictionary, f: Transform3D, model: String, at: Vector3, yaw := 0.0, sc := 1.0, tint := Color.WHITE, tilt := Vector3.ZERO) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis.from_euler(tilt)
	(cx.kit as Kit).add(model, f * Transform3D(b.scaled_local(Vector3.ONE * sc), at), tint)


## Vải rủ / nhàu: lưới n x m điểm lấy từ hàm f(u, v) -> Vector3 (cục bộ khung), hai mặt.
static func _cloth(g: Geo, fr: Transform3D, n: int, m: int, f: Callable, col: Color) -> void:
	col.a = ShipBuilder.M_CLOTH
	var pts: Array = []
	for j in m + 1:
		var row: Array = []
		for i in n + 1:
			row.append(fr * (f.call(i / float(n), j / float(m)) as Vector3))
		pts.append(row)
	var nr: Array = []
	for j in m + 1:
		var row: Array = []
		for i in n + 1:
			var du: Vector3 = pts[j][mini(i + 1, n)] - pts[j][maxi(i - 1, 0)]
			var dv: Vector3 = pts[mini(j + 1, m)][i] - pts[maxi(j - 1, 0)][i]
			var q := dv.cross(du)
			row.append(q.normalized() if q.length_squared() > 1e-10 else Vector3.UP)
		nr.append(row)
	for j in m:
		for i in n:
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i + 1]
			var c: Vector3 = pts[j + 1][i + 1]
			var d: Vector3 = pts[j + 1][i]
			g.v.append_array([a, b, c, a, c, d])
			g.n.append_array([nr[j][i], nr[j][i + 1], nr[j + 1][i + 1], nr[j][i], nr[j + 1][i + 1], nr[j + 1][i]])
			for k in 6:
				g.c.append(col)
				g.uv2.append(Vector2(0.5, 0.5))
			var u0 := i * a.distance_to(b)
			var v0 := j * a.distance_to(d)
			var u1 := u0 + a.distance_to(b)
			var v1 := v0 + a.distance_to(d)
			g.uv.append_array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1)])


## Kiếm / mã tấu cắm hoặc gác nghiêng: chuôi ở at, lưỡi theo dir.
static func _blade(g: Geo, at: Vector3, dir: Vector3, up: Vector3, ln := 0.72) -> void:
	dir = dir.normalized()
	var sd := dir.cross(up).normalized()
	var bs := Basis(sd, dir, sd.cross(dir))
	var steel := Color(0.36, 0.35, 0.33, ShipBuilder.M_IRON)
	for k in 3:
		var a := ln * k / 3.0
		g.box(at + dir * (a + ln / 6.0) + sd * 0.02 * k * k * 0.5, Vector3(0.036 - 0.007 * k, ln / 3.0 + 0.01, 0.007), steel, bs * Basis(Vector3.BACK, -0.05 * k))
	g.box(at - dir * 0.01, Vector3(0.12, 0.016, 0.05), ShipBuilder.mat_of(ShipBuilder.C_BRASS, ShipBuilder.M_BRASS), bs)
	g.cyl(at - dir * 0.13, at - dir * 0.01, 0.015, 0.014, Color(0.16, 0.10, 0.06, ShipBuilder.M_LEATHER), 6, true)


# =====================================================================
# Cướp biển
# =====================================================================

static func _barrels_mess(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.75, 0.80)
	if at.is_empty():
		return
	var f := _frame(at)
	var t := _tint(s, 0.72)
	_put(cx, f, "barrel", Vector3(-0.45, 0, -0.02), s.rng.randf() * 6.0, 0.60, t)
	# Thùng đổ nằm, chèn nêm.
	_put(cx, f, "barrel", Vector3(0.45, 0.355, -0.38), 0.0, 0.56, _tint(s, 0.66), Vector3(PI * 0.5, 0, 0))
	var g: Geo = cx.det
	for e: float in [-0.24, 0.24]:
		g.box(f * Vector3(0.45 + e, 0.05, 0.1), Vector3(0.14, 0.10, 0.09), _wood(s), f.basis * Basis(Vector3.BACK, -signf(e) * 0.5))
	if s.rng.randf() < 0.6:
		_put(cx, f, "bucket", Vector3(-0.45, 0.835, -0.02), 1.0, 0.9, _tint(s, 0.7), Vector3(0.05, 0, 0.09))
	_block(cx, "thung_bua", at, 1.75, 0.80, 0.85)


## Món nhỏ lọt giữa hai khẩu pháo.
static func _small(cx: Dictionary, s: Spots, nat: String, mid := false) -> void:
	var at := s.against(0.84, 0.72) if mid else s.side(0.84, 0.72)
	if at.is_empty():
		return
	var f := _frame(at)
	var h := 0.8
	match s.rng.randi() % 7:
		0:
			_put(cx, f, "barrel", Vector3(0, 0, -0.02), s.rng.randf() * 6.0, 0.56, _tint(s, 0.68))
			_put(cx, f, "bottle", Vector3(0.05, 0.78, 0.06), 0.0, 0.34)
			_put(cx, f, "bowl", Vector3(-0.10, 0.78, -0.08), 0.0, 0.85, _tint(s, 0.8))
		1:
			_put(cx, f, "crate", Vector3(0, 0, -0.02), s.rng.randf_range(-0.15, 0.15), 0.52, _tint(s, 0.68))
			_put(cx, f, "coil_loose", Vector3(0.0, 0.405, -0.02), 0.5, 0.62, _tint(s, 0.7))
			h = 0.55
		2:
			_put(cx, f, "sack", Vector3(-0.08, 0, -0.04), 0.7, 0.86, _tint(s, 0.72))
			_put(cx, f, "bucket", Vector3(0.27, 0, 0.12), 0.0, 0.7, _tint(s, 0.7))
			h = 0.6
		3:
			# Đống đạn lăn trong khung gỗ thấp.
			var g: Geo = cx.det
			for e: float in [-0.33, 0.33]:
				g.box(f * Vector3(e, 0.05, 0), Vector3(0.05, 0.10, 0.62), _wood(s), f.basis)
				g.box(f * Vector3(0, 0.05, e * 0.88), Vector3(0.66, 0.10, 0.05), _wood(s), f.basis)
			for k in 14:
				var ly := 0 if k < 9 else (1 if k < 13 else 2)
				var ix := k if ly == 0 else (k - 9 if ly == 1 else 0)
				var q := Vector3(-0.17 + 0.17 * (ix % 3), 0.085, -0.17 + 0.17 * (ix / 3)) if ly == 0 else (Vector3(-0.085 + 0.17 * (ix % 2), 0.205, -0.085 + 0.17 * (ix / 2)) if ly == 1 else Vector3(0, 0.325, 0))
				_put(cx, f, "cannon-ball", q, 0.0, 0.53)
			h = 0.36
		4:
			_put(cx, f, "barrel_broken", Vector3(-0.06, 0, -0.04), 0.4, 0.52, _tint(s, 0.62))
			_put(cx, f, "stave", Vector3(0.28, 0.02, 0.10), 1.1, 0.55, _tint(s, 0.62))
			h = 0.6
		5:
			if nat == "ran_luc":
				_put(cx, f, "basket", Vector3(0, 0, 0), 0.4, 1.0, _tint(s, 0.75))
				_put(cx, f, "bottle", Vector3(0.05, 0.10, 0.0), 0.0, 0.40, Color.WHITE, Vector3(0.2, 0, 0.2))
				h = 0.45
			else:
				_put(cx, f, "tub", Vector3(0, 0, 0), 0.0, 0.95, _tint(s, 0.68))
				_put(cx, f, "skull", Vector3(0.0, 0.24, 0.0), s.rng.randf() * 3.0, 1.0, Color(0.84, 0.80, 0.70))
				_put(cx, f, "bone", Vector3(0.05, 0.25, 0.12), 0.6, 0.8, Color(0.84, 0.80, 0.70))
				h = 0.45
		_:
			_put(cx, f, "chest_small", Vector3(0, 0, -0.02), s.rng.randf_range(-0.2, 0.2), 1.0, _tint(s, 0.72))
			h = 0.45
	_block(cx, "do_nho", at, 0.84, 0.72, h)


## Đống đồ cướp được chất giữa boong: hòm, thùng, bao, vải phủ xộc xệch.
static func _heap(cx: Dictionary, s: Spots, nat: String) -> void:
	var at := s.centre(2.1, 1.35, 0.14, 0.90)
	if at.is_empty():
		at = s.centre(1.7, 1.15, 0.14, 0.90)
		if at.is_empty():
			return
	var f := _frame(at)
	f.basis = Basis(Vector3.UP, PI * 0.5 if s.rng.randf() < 0.5 else -PI * 0.5)
	f = f * Transform3D(Basis.from_scale(Vector3.ONE * 0.80), Vector3.ZERO)
	var g: Geo = cx.det
	_put(cx, f, "crate", Vector3(-0.55, 0, 0.05), 0.15, 0.78, _tint(s, 0.70))
	_put(cx, f, "crate", Vector3(-0.50, 0.61, 0.0), -0.30, 0.62, _tint(s, 0.66))
	_put(cx, f, "barrel", Vector3(0.36, 0, -0.26), 0.7, 0.72, _tint(s, 0.68))
	_put(cx, f, "sack", Vector3(0.80, 0, 0.18), 1.1, 1.0, _tint(s, 0.74))
	_put(cx, f, "sack_low", Vector3(0.30, 0, 0.42), 2.0, 0.95, _tint(s, 0.72))
	if nat == "ca_nham":
		_put(cx, f, "net", Vector3(0.05, 0.02, 0.38), 0.3, 0.72, _tint(s, 0.7))
	elif nat == "ran_luc":
		_put(cx, f, "basket", Vector3(0.36, 1.0, -0.26), 0.4, 0.95, _tint(s, 0.75))
	else:
		_put(cx, f, "skull", Vector3(0.36, 1.0, -0.26), 0.4, 1.1, Color(0.84, 0.80, 0.70))
	_put(cx, f, "bottle", Vector3(-0.38, 1.10, 0.12), 0.0, 0.36)
	# Tấm bạt cũ phủ hờ một góc.
	var rag: Color = RAGS[s.rng.randi() % RAGS.size()].darkened(0.08)
	var r0 := s.rng.randf() * 9.0
	_cloth(g, f, 12, 12, func(u: float, v: float) -> Vector3:
		var x := lerpf(-1.02, -0.10, u)
		var z := lerpf(-0.60, 0.62, v)
		var over := smoothstep(0.30, 0.42, absf(z)) 
		var side := smoothstep(-0.92, -0.99, x)
		var y := lerpf(1.115, 0.64, smoothstep(-0.22, -0.12, x) * 0.0 + over)
		y = lerpf(y, 0.10, maxf(smoothstep(0.50, 0.60, absf(z)) * (0.75 + 0.2 * sin(x * 9.0 + r0)), side * 0.9))
		return Vector3(x + 0.02 * sin(z * 15.0 + r0) * (1.0 - y), y + 0.018 * sin(x * 13.0 + z * 9.0 + r0), z + 0.03 * sin(x * 14.0 + r0) * (1.0 - y)), rag)
	var c: Vector3 = at.at
	ShipBuilder._foot(cx, "dong_do", 0, c + Vector3(-0.60, 0, -0.95), c + Vector3(0.60, 1.0, 0.95))


## Xuồng gác trên boong tàu máy: cướp biển quăng đồ cướp được vào lòng xuồng, tàu buôn và hải quân phủ bạt chằng dây.
## (Tàu mình để trống: xuồng còn hạ xuống nước.) Đồ nằm trong khối cản sẵn có của xuồng nên không lấn lối đi.
static func _boat_load(cx: Dictionary, s: Spots, fac: String, nat: String) -> void:
	var g: Geo = cx.det
	var n := 0
	for b: Transform3D in cx.out.get("deck_boats", []):
		n += 1
		var sc := b.basis.get_scale()
		var r0 := s.rng.randf() * 9.0
		if fac != "pirate":
			# Bạt căng qua sống dây giữa, mép trùm quá be xuồng, dây chằng luồn dưới bụng.
			var tarp: Color = Color(0.50, 0.48, 0.41) if fac == "navy" else [Color(0.43, 0.38, 0.28), Color(0.28, 0.29, 0.22), Color(0.36, 0.29, 0.21)][s.rng.randi() % 3]
			_cloth(g, b, 26, 12, func(u: float, v: float) -> Vector3:
				var z := lerpf(-3.62, 2.86, u)
				var a := (v - 0.5) * 2.0
				var hw := Whaleboat.half(z) + 0.07
				var e := clampf(absf(a) / 0.84, 0.0, 1.0)
				var y := Whaleboat.sheer(z) + 0.21 + 0.15 * (1.0 - pow(e, 1.5)) - 0.03 * absf(sin(z * 2.42 + 0.4)) * (1.0 - e)      # trên đầu cọc chèo
				var drop := clampf((absf(a) - 0.84) / 0.16, 0.0, 1.0)
				y -= drop * (0.36 + 0.03 * sin(z * 5.0 + r0))
				return Vector3(signf(a) * (hw * e + 0.03 * drop + 0.02 * drop * sin(z * 11.0 + r0)), y, z), tarp)
			for k in 5:
				var z := lerpf(-2.9, 2.3, k / 4.0)
				var hw := Whaleboat.half(z) + 0.12
				var y := Whaleboat.sheer(z)
				ShipBuilder._curve(g, [b * Vector3(-hw * 0.72, y - 0.52, z), b * Vector3(-hw, y - 0.14, z), b * Vector3(-hw, y + 0.21, z), b * Vector3(0, y + 0.38, z), b * Vector3(hw, y + 0.21, z), b * Vector3(hw, y - 0.14, z), b * Vector3(hw * 0.72, y - 0.52, z)], 0.013, 0.013, ShipBuilder.C_HEMP, 5, 3)
			continue
		var f := Transform3D(Basis.IDENTITY, b.origin)
		var m := sc.y
		var turn := n % 2 == 0      # chiếc thứ hai xếp khác đi
		var kegs := [-1.02, 1.80] if turn else [0.40, 1.80]
		for z: float in kegs:
			_put(cx, f, "barrel", Vector3(-0.30 * sc.x, (Whaleboat.FLOOR_Y + 0.33) * m, z * sc.z), 0.0, 0.52 * m, _tint(s, 0.68), Vector3(PI * 0.5, 0, 0))
		_put(cx, f, "crate", Vector3(0.36 * sc.x, Whaleboat.FLOOR_Y * m, kegs[0] * sc.z), 0.12, 0.62 * m, _tint(s, 0.66))
		_put(cx, f, "sack", Vector3(0.40 * sc.x, Whaleboat.FLOOR_Y * m, 1.80 * sc.z), 1.1, 0.85 * m, _tint(s, 0.72))
		_put(cx, f, "sack", Vector3(0.12 * sc.x, Whaleboat.SEAT_Y * m, 1.18 * sc.z), 2.3, 0.80 * m, _tint(s, 0.66), Vector3(0, 0, 0.10))
		_put(cx, f, "sack_low", Vector3(-0.42 * sc.x, Whaleboat.SEAT_Y * m, 1.16 * sc.z), 0.4, 0.80 * m, _tint(s, 0.74))
		_put(cx, f, "coil_loose", Vector3(-0.18 * sc.x, Whaleboat.BOW_Y * m, -2.55 * sc.z), 0.8, 0.85 * m, _tint(s, 0.66))
		match nat:
			"ca_nham":
				_put(cx, f, "net", Vector3(0.0, Whaleboat.SEAT_Y * m, -0.42 * sc.z), PI * 0.5, 0.80 * m, _tint(s, 0.72))
			"ran_luc":
				_put(cx, f, "basket", Vector3(-0.42 * sc.x, Whaleboat.SEAT_Y * m, -0.36 * sc.z), 0.3, 0.95 * m, _tint(s, 0.75))
				_put(cx, f, "sack_low", Vector3(0.36 * sc.x, Whaleboat.SEAT_Y * m, -0.34 * sc.z), 1.9, 0.85 * m, _tint(s, 0.70))
			_:
				_put(cx, f, "crate", Vector3(-0.34 * sc.x, Whaleboat.SEAT_Y * m, -0.34 * sc.z), -0.25, 0.50 * m, _tint(s, 0.70))
				_put(cx, f, "bottle", Vector3(0.24 * sc.x, Whaleboat.SEAT_Y * m, -0.30 * sc.z), 0.0, 0.34)
		# Sào, xà buồm gãy gác dọc trên ván ngồi, mỗi cây một nẻo.
		for k in 3:
			var x0 := (0.66 - 0.13 * k) * sc.x * (-1.0 if turn else 1.0)
			var y := (Whaleboat.SEAT_Y + 0.05 + 0.02 * k) * m
			var a := f * Vector3(x0, y, (-1.75 - 0.2 * k) * sc.z)
			var e := f * Vector3(x0 - 0.10 * k * sc.x, y + 0.02 * k, (2.52 - 0.5 * k) * sc.z)
			g.cyl(a, e, 0.045 * m, 0.032 * m, _wood(s).darkened(0.12), 7, true)
		# Buồm rách vắt qua be xuồng, một góc thõng ra ngoài.
		var side := 1.0 if turn else -1.0
		var rag: Color = (cx.col.sail as Color).darkened(0.18)
		_cloth(g, b, 14, 12, func(u: float, v: float) -> Vector3:
			var z := lerpf(-2.05, -0.62, u) + 0.05 * sin(v * 9.0 + r0)
			var hw := Whaleboat.half(z)
			var top := Whaleboat.sheer(z) + 0.05
			var t := v * 1.75
			var fold := 0.030 * sin(z * 13.0 + r0) + 0.018 * sin(z * 27.0 + v * 5.0)
			if t < 1.0:      # trong lòng xuồng: võng từ ván ngồi lên be
				return Vector3(side * lerpf(-0.10, hw, t), lerpf(Whaleboat.SEAT_Y + 0.05, top, smoothstep(0.25, 1.0, t)) + absf(fold) * 1.6, z)
			var d := t - 1.0
			return Vector3(side * (hw + 0.075 + absf(fold)), top - d * (0.62 + 0.16 * sin(z * 4.0 + r0)), z), rag)


## Chỗ đánh bạc: thùng úp kê ván, bát, chai, xúc xắc, ngồi trên xô úp và hòm nhỏ.
static func _gaming(cx: Dictionary, s: Spots) -> void:
	var at := s.centre(1.9, 1.3, 0.16, 0.92)
	if at.is_empty():
		return
	var f := _frame(at)
	f.basis = Basis(Vector3.UP, PI * 0.5)
	var g: Geo = cx.det
	_put(cx, f, "barrel_half", Vector3(0, 0, 0), 0.0, 0.66, _tint(s, 0.72))
	var top := 0.70 * 0.66
	for k in 4:
		g.box(f * Vector3(0.01 * k, top + 0.02, -0.255 + k * 0.17), Vector3(0.86 - 0.05 * (k % 2), 0.032, 0.16), _wood(s), f.basis * Basis(Vector3.UP, 0.02 * (k - 1)))
	top += 0.036
	_put(cx, f, "bowl", Vector3(-0.22, top, 0.10), 0.0, 0.9, _tint(s, 0.85))
	_put(cx, f, "bottle", Vector3(0.28, top, -0.12), 0.0, 0.34)
	_put(cx, f, "bottle", Vector3(0.10, top + 0.05, 0.20), 0.8, 0.32, Color.WHITE, Vector3(0, 0, PI * 0.5))
	for k in 9:
		var q := Vector3(s.rng.randf_range(-0.15, 0.15), top + 0.003, s.rng.randf_range(-0.16, 0.08))
		if k < 5:      # lá bài
			g.box(f * q, Vector3(0.062, 0.002, 0.092), Color(0.66, 0.60, 0.47, ShipBuilder.M_CLOTH), f.basis * Basis(Vector3.UP, s.rng.randf() * 6.0))
		else:
			g.cyl(f * q, f * (q + Vector3(0, 0.005, 0)), 0.016, 0.016, ShipBuilder.mat_of(ShipBuilder.C_GOLD, ShipBuilder.M_BRASS), 7, true)
	_put(cx, f, "bucket", Vector3(-0.72, 0.36, 0.05), 0.0, 1.0, _tint(s, 0.7), Vector3(PI, 0, 0))
	_put(cx, f, "crate", Vector3(0.70, 0, -0.05), 0.2, 0.46, _tint(s, 0.7))
	var c: Vector3 = at.at
	ShipBuilder._foot(cx, "ban_bac", 0, c + Vector3(-0.42, 0, -0.95), c + Vector3(0.42, 0.62, 0.95))


static func _crates_mess(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.65, 0.86)
	if at.is_empty():
		return
	var f := _frame(at)
	_put(cx, f, "crate", Vector3(-0.42, 0, -0.02), 0.12, 0.60, _tint(s, 0.68))
	_put(cx, f, "crate-bottles", Vector3(0.44, 0, 0.0), -0.2, 0.55, _tint(s, 0.7))
	_put(cx, f, "crate", Vector3(-0.38, 0.475, 0.0), -0.35, 0.48, _tint(s, 0.72))
	_put(cx, f, "bottle", Vector3(-0.30, 0.86, 0.12), 0.0, 0.34)
	_put(cx, f, "bowl", Vector3(-0.52, 0.86, 0.02), 0.0, 0.9, _tint(s, 0.8))
	_block(cx, "hom_bua", at, 1.65, 0.86, 0.95)


static func _chest(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.35, 0.82)
	if at.is_empty():
		return
	var f := _frame(at)
	var sc := 0.72
	var g: Geo = cx.det
	_put(cx, f, "chest_base", Vector3(-0.15, 0, -0.06), 0.0, sc, _tint(s, 0.85))
	_put(cx, f, "chest_lid", Vector3(-0.15, 0.46 * sc, -0.06 - 0.35 * sc), 0.0, sc, _tint(s, 0.85), Vector3(-1.35, 0, 0))
	# Bên trong: vải vóc thò ra, vài đồng vàng.
	var rag: Color = RAGS[s.rng.randi() % RAGS.size()]
	var r0 := s.rng.randf() * 6.0
	_cloth(g, f * Transform3D(Basis.IDENTITY, Vector3(-0.15, 0.40 * sc, -0.06)), 6, 6, func(u: float, v: float) -> Vector3:
		return Vector3((u - 0.5) * 1.02 * sc, 0.03 + 0.05 * sin(u * 9.0 + r0) * sin(v * 7.0 + r0) - 0.30 * maxf(v - 0.78, 0.0) * 4.0 * sc * 0.6, (v - 0.44) * 0.80 * sc), rag)
	for k in 14:
		var q := Vector3(-0.15 + s.rng.randf_range(-0.30, 0.30), 0.40 * sc + 0.085, -0.06 + s.rng.randf_range(-0.2, 0.12))
		g.cyl(f * q, f * (q + Vector3(0.002, 0.008, 0.001)), 0.020, 0.020, ShipBuilder.mat_of(ShipBuilder.C_GOLD, ShipBuilder.M_BRASS), 7, true)
	_put(cx, f, "bottle", Vector3(0.50, 0.055, 0.05), 0.4, 0.34, Color.WHITE, Vector3(0, 0, PI * 0.5))
	_block(cx, "ruong_mo", at, 1.35, 0.82, 0.72)


static func _sacks(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.50, 0.80)
	if at.is_empty():
		return
	var f := _frame(at)
	var dk := 0.72 if bool(cx.col.shabby) else 0.95
	_put(cx, f, "sack", Vector3(-0.42, 0, -0.05), 0.4, 0.9, _tint(s, dk))
	_put(cx, f, "sack", Vector3(0.10, 0, -0.10), 2.1, 0.9, _tint(s, dk))
	_put(cx, f, "sack_low", Vector3(0.50, 0, 0.0), 1.2, 0.85, _tint(s, dk))
	_block(cx, "bao_hang", at, 1.50, 0.80, 0.7)


static func _baskets(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.30, 0.72)
	if at.is_empty():
		return
	var f := _frame(at)
	_put(cx, f, "basket", Vector3(-0.36, 0, 0), 0.3, 1.0, _tint(s, 0.8))
	_put(cx, f, "basket", Vector3(0.32, 0, -0.03), 1.5, 0.85, _tint(s, 0.75))
	var g: Geo = cx.det
	# Trái cây / rau trong giỏ.
	for k in 16:
		var c := Vector3(-0.36, 0.30, 0) if k < 9 else Vector3(0.32, 0.25, -0.03)
		var a := k * 2.4
		var r := 0.035 + 0.055 * sqrt(float(k % 9))
		var q := f * (c + Vector3(cos(a) * r, s.rng.randf_range(-0.02, 0.03), sin(a) * r))
		var fr := Color(0.46, 0.28, 0.08) if k % 3 != 0 else Color(0.33, 0.35, 0.12)
		g.lathe(q - Vector3(0, 0.035, 0), Vector3.UP, [Vector2(0, 0), Vector2(0.03, 0.012), Vector2(0.038, 0.036), Vector2(0.03, 0.06), Vector2(0, 0.072)], Color(fr.r, fr.g, fr.b, ShipBuilder.M_LEATHER), 7)
	_block(cx, "gio_bua", at, 1.30, 0.72, 0.5)


static func _net_heap(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.75, 0.92)
	if at.is_empty():
		return
	var f := _frame(at)
	_put(cx, f, "net", Vector3(0, 0, -0.02), s.rng.randf_range(-0.2, 0.2), 1.0, _tint(s, 0.75))
	_put(cx, f, "tub", Vector3(0.52, 0, 0.0), 0.0, 0.9, _tint(s, 0.7))
	_block(cx, "dong_luoi", at, 1.75, 0.92, 0.45)


static func _rope_mess(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.45, 0.82)
	if at.is_empty():
		return
	var f := _frame(at)
	_put(cx, f, "coil_loose", Vector3(-0.32, 0, 0), s.rng.randf() * 6.0, 0.95, _tint(s, 0.72))
	_put(cx, f, "coil_loose", Vector3(0.34, 0, -0.06), s.rng.randf() * 6.0, 0.85, _tint(s, 0.62))
	_put(cx, f, "coil", Vector3(-0.26, 0.14, -0.05), 1.0, 0.8, _tint(s, 0.7), Vector3(0.18, 0, 0.12))
	# Đầu dây bò lung tung ra sàn.
	var g: Geo = cx.det
	var pts: Array = []
	for k in 6:
		pts.append(f * Vector3(0.45 - k * 0.20, 0.026, 0.24 + 0.09 * sin(k * 1.9)))
	ShipBuilder._curve(g, pts, 0.022, 0.022, ShipBuilder.C_HEMP.darkened(0.25), 5, 3)
	ShipBuilder._foot(cx, "cuon_day_bua", 0, f * Vector3(-0.7, 0, -0.4), f * Vector3(0.7, 0.3, 0.4))


static func _arms_tub(cx: Dictionary, s: Spots) -> void:
	var at := s.side(0.86, 0.80)
	if at.is_empty():
		return
	var f := _frame(at)
	_put(cx, f, "barrel_half", Vector3.ZERO, 0.0, 0.62, _tint(s, 0.68))
	var g: Geo = cx.det
	for k in 6:
		var a := k * 1.05 + 0.3
		var o := Vector3(cos(a), 0, sin(a) * 0.8)
		if k < 3:
			_blade(g, f * (o * 0.20 + Vector3(0, 0.92, 0)), f.basis * (o * -0.16 + Vector3(0, -1, 0)), f.basis * Vector3.RIGHT)
		else:
			# Giáo áp mạn.
			g.cyl(f * (o * 0.05 + Vector3(0, 0.1, 0)), f * (o * 0.26 + Vector3(0, 1.75, 0)), 0.017, 0.015, _wood(s), 6, true)
			g.cyl(f * (o * 0.26 + Vector3(0, 1.75, 0)), f * (o * 0.285 + Vector3(0, 1.97, 0)), 0.022, 0.002, ShipBuilder.C_IRON, 6)
	_block(cx, "thung_vu_khi", at, 0.86, 0.80, 1.0)


static func _rum(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.55, 0.80)
	if at.is_empty():
		return
	var f := _frame(at)
	var g: Geo = cx.det
	# Thùng rượu nằm trên giá chữ X, có vòi; dưới vòi là chậu.
	for e: float in [-0.30, 0.30]:
		for t: float in [0.7, -0.7]:
			g.box(f * Vector3(-0.2 + e, 0.24, -0.04), Vector3(0.07, 0.72, 0.07), _wood(s), f.basis * Basis(Vector3.RIGHT, t))
	_put(cx, f, "barrel", Vector3(-0.60, 0.62, -0.04), 0.0, 0.54, _tint(s, 0.72), Vector3(0, 0, -PI * 0.5))
	g.cyl(f * Vector3(0.18, 0.44, -0.04), f * Vector3(0.28, 0.42, -0.04), 0.016, 0.02, ShipBuilder.mat_of(ShipBuilder.C_BRASS, ShipBuilder.M_BRASS), 7, true)
	_put(cx, f, "bucket", Vector3(0.33, 0, 0.0), 0.0, 0.85, _tint(s, 0.75))
	_put(cx, f, "bowl", Vector3(0.62, 0, 0.12), 0.0, 1.0, _tint(s, 0.8))
	_put(cx, f, "bottle", Vector3(0.62, 0.055, -0.18), 0.9, 0.34, Color.WHITE, Vector3(0, 0, PI * 0.5))
	_put(cx, f, "bottle", Vector3(0.52, 0, -0.26), 0.0, 0.34)
	_block(cx, "thung_ruou", at, 1.55, 0.80, 0.95)


static func _bones(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.10, 0.76)
	if at.is_empty():
		return
	var f := _frame(at)
	_put(cx, f, "tub", Vector3(-0.1, 0, 0), 0.0, 1.0, _tint(s, 0.66))
	var white := Color(0.86, 0.82, 0.72)
	for k in 7:
		var a := k * 0.9
		_put(cx, f, "bone", Vector3(-0.1 + cos(a) * 0.09, 0.27 + 0.022 * k, sin(a) * 0.08), a * 1.7, 0.85, white, Vector3(0, 0, 0.25 * sin(a)))
	_put(cx, f, "skull", Vector3(-0.12, 0.44, 0.02), 0.4, 1.0, white)
	_put(cx, f, "skull", Vector3(0.36, 0, 0.10), -0.5, 1.0, white, Vector3(0, 0, 0.5))
	_put(cx, f, "bone", Vector3(0.36, 0.03, -0.18), 0.7, 0.9, white)
	_block(cx, "chau_xuong", at, 1.10, 0.76, 0.6)


## Lồng sắt nhốt tù bày trên boong, bên trong còn bộ xương.
static func _cage(cx: Dictionary, s: Spots) -> void:
	if bool(cx.get("cage", false)):
		_bones(cx, s)
		return
	var at := s.side(1.10, 0.96)
	if at.is_empty():
		return
	cx["cage"] = true
	var f := _frame(at)
	var g: Geo = cx.det
	var hx := 0.48
	var hz := 0.42
	var h := 1.45
	var iron := ShipBuilder.C_IRON
	g.box(f * Vector3(0, 0.04, 0), Vector3(hx * 2.0 + 0.06, 0.08, hz * 2.0 + 0.06), _wood(s), f.basis)
	for y: float in [0.10, h * 0.5, h]:
		for e: float in [-1.0, 1.0]:
			g.box(f * Vector3(0, y, hz * e), Vector3(hx * 2.0, 0.035, 0.014), iron, f.basis)
			g.box(f * Vector3(hx * e, y, 0), Vector3(0.014, 0.035, hz * 2.0), iron, f.basis)
	for i in 8:
		var x := lerpf(-hx, hx, i / 7.0)
		for e: float in [-1.0, 1.0]:
			g.cyl(f * Vector3(x, 0.08, hz * e), f * Vector3(x, h, hz * e), 0.010, 0.010, iron, 5)
	for i in range(1, 6):
		var z := lerpf(-hz, hz, i / 6.0)
		for e: float in [-1.0, 1.0]:
			g.cyl(f * Vector3(hx * e, 0.08, z), f * Vector3(hx * e, h, z), 0.010, 0.010, iron, 5)
		g.cyl(f * Vector3(-hx, h, z), f * Vector3(hx, h, z), 0.010, 0.010, iron, 5)
	var white := Color(0.80, 0.76, 0.66)
	_put(cx, f, "skull", Vector3(-0.18, 0.08, -0.16), 0.8, 1.0, white, Vector3(0.2, 0, 0))
	for k in 6:
		_put(cx, f, "bone", Vector3(-0.05 + 0.08 * k - 0.1, 0.11, -0.05 + 0.05 * sin(k * 2.0)), k * 0.7, 0.85, white)
	_cloth(g, f * Transform3D(Basis.IDENTITY, Vector3(0.12, 0.10, 0.12)), 5, 4, func(u: float, v: float) -> Vector3:
		return Vector3((u - 0.5) * 0.5, 0.03 + 0.04 * sin(u * 8.0) * cos(v * 6.0), (v - 0.5) * 0.36), RAGS[0])
	_block(cx, "long_sat", at, 1.10, 0.96, h)


static func _hammock(cx: Dictionary, s: Spots) -> void:
	var at := s.side(2.60, 0.86)
	if at.is_empty():
		return
	var f := _frame(at)
	var g: Geo = cx.det
	var ropes: ShipBuilder.Ropes = cx.rope
	var w := 1.15
	for e: float in [-1.0, 1.0]:
		g.cyl(f * Vector3(w * e, 0, -0.02), f * Vector3((w + 0.06) * e, 1.35, -0.02), 0.05, 0.045, _wood(s), 8, true)
		g.cyl(f * Vector3((w - 0.02) * e, 0.02, -0.02), f * Vector3((w - 0.32) * e, 0.05, -0.02), 0.035, 0.035, _wood(s), 6, true)
		for k in 5:
			ropes.seg(f * Vector3((w + 0.04) * e, 1.18, -0.02), f * Vector3(0.78 * e, 0.90, -0.26 + 0.12 * k), 0.007, ShipBuilder.C_HEMP)
	var rag: Color = RAGS[s.rng.randi() % RAGS.size()].lightened(0.08)
	_cloth(g, f, 10, 6, func(u: float, v: float) -> Vector3:
		var x := (u - 0.5) * 1.56
		var sag := 0.42 * (1.0 - pow(absf(u - 0.5) * 2.0, 2.0))
		var side := (v - 0.5) * 2.0
		return Vector3(x, 0.90 - sag + 0.20 * side * side * (1.0 - 0.6 * absf(u - 0.5) * 2.0), side * 0.27 - 0.02), rag)
	# Tấm chăn vắt qua.
	_cloth(g, f, 4, 6, func(u: float, v: float) -> Vector3:
		var side := (v - 0.5) * 2.3
		return Vector3(-0.28 + u * 0.42, 0.54 + 0.22 * minf(side * side, 1.0) - 0.22 * maxf(absf(side) - 1.0, 0.0) * 2.0 + 0.015 * sin(u * 9.0), side * 0.27 - 0.02), RAGS[(s.rng.randi() + 2) % RAGS.size()])
	_block(cx, "vong_boong", at, 2.60, 0.86, 1.3)


## Buồm cũ, vải rách vo thành đống.
static func _rag_heap(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.70, 0.84)
	if at.is_empty():
		return
	var f := _frame(at)
	var g: Geo = cx.det
	var r0 := s.rng.randf() * 9.0
	var cloth: Color = (cx.col.sail as Color).darkened(0.12)
	_cloth(g, f, 16, 9, func(u: float, v: float) -> Vector3:
		var x := (u - 0.5) * 1.62
		var z := (v - 0.5) * 0.80
		var dome := maxf(1.0 - pow(absf(u - 0.5) * 2.0, 2.4) - pow(absf(v - 0.5) * 2.0, 2.2), 0.0)
		var fold := absf(sin(x * 6.0 + sin(z * 5.0 + r0) * 1.4 + r0)) * 0.11 + 0.05 * sin(z * 17.0 + x * 4.0)
		return Vector3(x + 0.05 * sin(z * 9.0 + r0), 0.012 + dome * (0.24 + fold), z + 0.04 * sin(x * 8.0 + r0)), cloth)
	for k in 3:
		ShipBuilder._curve(g, [f * Vector3(-0.5 + 0.45 * k, 0.05, -0.36), f * Vector3(-0.46 + 0.45 * k, 0.40, 0.0), f * Vector3(-0.42 + 0.45 * k, 0.05, 0.38)], 0.013, 0.013, ShipBuilder.C_HEMP, 5, 3)
	_block(cx, "vai_cu", at, 1.70, 0.84, 0.42)


static func _harpoons(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.90, 0.62)
	if at.is_empty():
		return
	var f := _frame(at)
	var g: Geo = cx.det
	for e: float in [-0.75, 0.75]:
		g.box(f * Vector3(e, 0.5, -0.10), Vector3(0.08, 1.0, 0.09), _wood(s), f.basis)
		for y: float in [0.45, 0.68, 0.91]:
			g.box(f * Vector3(e, y, 0.02), Vector3(0.05, 0.04, 0.18), _wood(s), f.basis)
	for k in 6:
		var y := 0.50 + 0.23 * (k % 3)
		var z := 0.0 + 0.07 * (k / 3)
		g.cyl(f * Vector3(-0.92, y, z), f * Vector3(0.62, y, z), 0.016, 0.018, _wood(s), 6, true)
		g.cyl(f * Vector3(0.62, y, z), f * Vector3(0.88, y, z), 0.010, 0.008, ShipBuilder.C_IRON, 5)
		g.box(f * Vector3(0.88, y, z), Vector3(0.10, 0.055, 0.008), ShipBuilder.C_IRON, f.basis)
	_put(cx, f, "coil", Vector3(-0.2, 0, 0.02), 0.0, 0.85, _tint(s, 0.75))
	_put(cx, f, "tub", Vector3(0.42, 0, 0.0), 0.0, 0.85, _tint(s, 0.7))
	_block(cx, "gia_lao", at, 1.90, 0.62, 1.05)


static func _fish_tubs(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.45, 0.82)
	if at.is_empty():
		return
	var f := _frame(at)
	var g: Geo = cx.det
	for q: Array in [[-0.36, 0.62], [0.40, 0.55]]:
		_put(cx, f, "barrel_half", Vector3(q[0], 0, 0), 0.0, q[1], _tint(s, 0.68))
		# Cá ướp trong thùng.
		for k in 7:
			var a := k * 1.7 + float(q[0])
			var c := Vector3(float(q[0]) + cos(a) * 0.12, 0.66 * float(q[1]) + 0.02 * (k % 3), sin(a) * 0.12)
			var d := Vector3(cos(a * 1.9), 0.12, sin(a * 1.9)).normalized()
			g.lathe(f * (c - d * 0.17), f.basis * d, [Vector2(0.012, 0), Vector2(0.034, 0.05), Vector2(0.044, 0.14), Vector2(0.034, 0.25), Vector2(0.008, 0.33)], Color(0.36, 0.38, 0.38, ShipBuilder.M_LEATHER), 7)
	_block(cx, "thung_ca", at, 1.45, 0.82, 0.62)


## Vết cháy trên boong: ván xém đen quanh chỗ đạn rơi.
static func _scorch(cx: Dictionary, s: Spots, n: int) -> void:
	var g: Geo = cx.det
	var p: Dictionary = cx.p
	for i in n:
		var t := s.rng.randf_range(0.12, 0.96)
		var z := ShipLayout.z_of(p, t)
		var hw := ShipLayout.deck_half_width(p, z)
		var x := s.rng.randf_range(-hw, hw)
		var r := s.rng.randf_range(0.30, 0.75)
		if ShipLayout.in_hole(p, x, z) or absf(x) + r > hw + 0.15:
			continue
		var y := s.y_at(x, z)
		var ring: Array = []
		var flat := true
		for k in 15:
			var a := TAU * k / 14.0
			var rr := r * (0.78 + 0.22 * sin(a * 3.0 + i) + 0.12 * sin(a * 7.0 + i * 2.0))
			var q := Vector3(x + cos(a) * rr, 0, z + sin(a) * rr * 1.3)
			q.y = s.y_at(q.x, q.z) + 0.007
			flat = flat and absf(q.y - y) < 0.1 and not ShipLayout.in_hole(p, q.x, q.z)
			ring.append(q)
		if not flat:
			continue
		for k in 14:
			g.tri(Vector3(x, y + 0.008, z), ring[k], ring[k + 1], Color(0.075, 0.062, 0.052, ShipBuilder.M_CHAR))


## Thứ mỏng dính vương trên sàn, giẫm lên được: đoạn dây rối, giẻ, mảng rượu đổ. Nằm cả giữa lối đi.
static func _floor_mess(cx: Dictionary, s: Spots, n: int) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	for i in n:
		var z := ShipLayout.z_of(p, s.rng.randf_range(0.10, 0.96))
		var hw := ShipLayout.deck_half_width(p, z)
		var x := s.rng.randf_range(-hw, hw)
		var a0 := s.rng.randf() * TAU
		var pts: Array = []
		var at := Vector3(x, 0, z)
		var ok := true
		var kind := i % 3
		var reach := 0.75 if kind == 0 else 0.32
		for q: Array in s.solid:
			if x > q[0] - reach and x < q[2] + reach and z > q[1] - reach and z < q[3] + reach:
				ok = false
				break
		var y := s.y_at(x, z)
		for e: Vector2 in [Vector2(-reach, 0), Vector2(reach, 0), Vector2(0, -reach), Vector2(0, reach)]:
			ok = ok and absf(s.y_at(x + e.x, z + e.y) - y) < 0.09 and not ShipLayout.in_hole(p, x + e.x, z + e.y) and absf(x + e.x) < hw + 0.1
		if not ok:
			continue
		match kind:
			0:      # dây rối: một vòng cuộn dở rồi vuột ra
				for k in 13:
					var u := k / 12.0
					var r := 0.16 + 0.55 * u * u
					var q := at + Vector3(cos(a0 + u * 8.0) * r, 0, sin(a0 + u * 8.0) * r * 0.8)
					q.y = s.y_at(q.x, q.z) + 0.013 + (0.016 if k in [4, 9] else 0.0)
					pts.append(q)
				ShipBuilder._curve(g, pts, 0.013, 0.013, ShipBuilder.C_HEMP.darkened(0.30), 5, 2)
			1:      # giẻ
				var rag: Color = (RAGS[s.rng.randi() % RAGS.size()] as Color).darkened(0.25)
				_cloth(g, Transform3D(Basis(Vector3.UP, a0), Vector3(x, 0, z)), 6, 5, func(u: float, v: float) -> Vector3:
					var lx := (u - 0.5) * 0.52 + 0.03 * sin(v * 9.0 + a0)
					var lz := (v - 0.5) * 0.36 + 0.03 * sin(u * 8.0 + a0)
					var w := Vector3(x, 0, z) + Basis(Vector3.UP, a0) * Vector3(lx, 0, lz)
					return Vector3(lx, s.y_at(w.x, w.z) + 0.008 + 0.022 * absf(sin(u * 8.0 + a0) * sin(v * 6.0 + a0)), lz), rag)
			_:      # vệt rượu, dầu đổ
				var r0 := s.rng.randf_range(0.16, 0.30)
				var prev := Vector3.ZERO
				for k in 13:
					var a := TAU * k / 12.0
					var rr := r0 * (0.8 + 0.2 * sin(a * 3.0 + a0) + 0.1 * sin(a * 5.0 + a0 * 3.0))
					var q := at + Vector3(cos(a) * rr * 1.4, 0, sin(a) * rr)
					q.y = s.y_at(q.x, q.z) + 0.006
					if k > 0:
						g.tri(Vector3(x, y + 0.007, z), prev, q, Color(0.07, 0.042, 0.030, ShipBuilder.M_LEATHER))
					prev = q


## Đồ lăn lóc sát chân mạn: chai, bát, xương, cầu đạn (thấp dưới mắt cá, không chắn ai).
static func _litter(cx: Dictionary, s: Spots, n: int, nat: String) -> void:
	var p: Dictionary = cx.p
	for i in n:
		var t := s.rng.randf_range(0.10, 0.97)
		var z := ShipLayout.z_of(p, t)
		var sx := 1.0 if s.rng.randf() < 0.5 else -1.0
		var x := (ShipLayout.deck_half_width(p, z) + s.rng.randf_range(-0.02, 0.14)) * sx
		var hit := false
		for q: Array in s.solid + s.zone:
			if x > q[0] - 0.14 and x < q[2] + 0.14 and z > q[1] - 0.14 and z < q[3] + 0.14:
				hit = true
				break
		if hit:
			continue
		var f := Transform3D(Basis(Vector3.UP, s.rng.randf() * TAU), Vector3(x, s.y_at(x, z), z))
		match s.rng.randi() % (6 if nat != "ran_luc" else 4):
			0, 1:
				_put(cx, f, "bottle", Vector3(0, 0.050, 0), 0.0, 0.32, Color.WHITE, Vector3(0, 0, PI * 0.5))
			2:
				_put(cx, f, "bowl", Vector3.ZERO, 0.0, 0.8, _tint(s, 0.8), Vector3(0.1, 0, 0))
			3:
				_put(cx, f, "cannon-ball", Vector3(0, 0.055, 0), 0.0, 0.34)
			_:
				_put(cx, f, "bone", Vector3(0, 0.02, 0), 0.0, 0.8, Color(0.82, 0.78, 0.68))


## Quần áo phơi trên dây căng giữa hai chùm dây chằng, treo thẳng trên mạn (ngoài tầm người đi).
static func _washing(cx: Dictionary, s: Spots, n: int) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var ropes: ShipBuilder.Ropes = cx.rope
	var guns: Array = cx.out.footprints.filter(func(f: Dictionary) -> bool: return str(f.n).begins_with("phao"))
	var done := 0
	for i in 24:
		if done >= n:
			return
		var ln := s.rng.randf_range(2.6, 3.8)
		var z := ShipLayout.z_of(p, s.rng.randf_range(0.16, 0.92))
		var sx := 1.0 if (i + done) % 2 == 0 else -1.0
		var ta := ShipLayout.t_of(p, z)
		var tb := ShipLayout.t_of(p, z + ln)
		if tb > 0.96 or absf(ShipBuilder.deck_y(p, ta) - ShipBuilder.deck_y(p, tb)) > 0.3:
			continue
		var bad := false
		for k: Array in s.keep:
			if k[0] * sx > 0.9 and k[1] > z - 0.4 and k[1] < z + ln + 0.4 and k[2] > 0.96:
				bad = true
		for q: Dictionary in guns:
			if signf(q.lo.x + q.hi.x) == sx and q.hi.z > z - 0.2 and q.lo.z < z + ln + 0.2:
				bad = true
		for d: Vector3 in cx.get("lines", []):
			if d.x == sx and d.y < z + ln + 0.5 and d.z > z - 0.5:
				bad = true
		if bad:
			continue
		var ends: Array = []
		for e: Array in [[ta, z], [tb, z + ln]]:
			var ry: float = ShipBuilder.deck_y(p, e[0]) + float(p.bul)
			var foot := Vector3((ShipBuilder.half_breadth(p, e[0], ry) - 0.05) * sx, ry, e[1])
			var head := foot + Vector3(0.05 * sx, 1.55, 0)
			g.cyl(foot + Vector3(0, -0.5, 0), head, 0.035, 0.028, _wood(s), 6, true)
			ends.append(head)
		if not cx.has("lines"):
			cx["lines"] = []
		(cx.lines as Array).append(Vector3(sx, z, z + ln))
		ropes.slack(ends[0], ends[1], 0.12, 0.009, ShipBuilder.C_HEMP)
		var at := 0.30
		while at < ln - 0.55:
			var w := s.rng.randf_range(0.38, 0.62)
			var h := s.rng.randf_range(0.55, 1.0)
			var u0 := at / ln
			var a: Vector3 = (ends[0] as Vector3).lerp(ends[1], u0) - Vector3(0, sin(PI * u0) * 0.12, 0)
			var fr := Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), a)
			var r0 := s.rng.randf() * 9.0
			var c: Color = RAGS[s.rng.randi() % RAGS.size()]
			var kind := s.rng.randi() % 3
			_cloth(g, fr, 6, 6, func(u: float, v: float) -> Vector3:
				# Áo: vai rộng hơn thân; quần: chân tách; còn lại là khăn, chăn.
				var x := (u - 0.5) * w * (1.0 + (0.35 if kind == 0 and v < 0.35 else 0.0))
				return Vector3(x + w * 0.5, -v * h, 0.05 * sin(u * 7.0 + r0) * v + 0.07 * v * v), c)
			at += w + s.rng.randf_range(0.12, 0.35)
		done += 1


## Đồ trên lan can đuôi theo băng: sọ người, hàm cá mập, lưới vắt.
static func _stern_trophy(cx: Dictionary, nat: String) -> void:
	var p: Dictionary = cx.p
	var y: float = ShipBuilder.deck_y(p, 1.0) + p.bul
	var z := ShipBuilder.z_at(p, 1.0, y)
	var hw := ShipBuilder.half_breadth(p, 1.0, y)
	var g: Geo = cx.det
	if nat == "ca_nham":
		# Bộ hàm cá mập đóng trên vách đuôi: vành xương hai cung và hàng răng.
		var c := Vector3(0, y - 0.35, ShipBuilder.z_at(p, 1.0, y - 0.35) + 0.10)
		var bone := Color(0.74, 0.70, 0.60, ShipBuilder.M_LEATHER)
		g.ring(c, Vector3(1.25, 0, 0), Vector3.UP, 0.40, 0.045, bone, 16)
		for k in 22:
			var a := TAU * k / 22.0
			var d := Vector3(cos(a) * 1.25, sin(a), 0)
			g.cyl(c + d * 0.385, c + d * 0.27, 0.026, 0.002, Color(0.86, 0.83, 0.76, ShipBuilder.M_LEATHER), 4)
	elif nat != "ran_luc":
		for sx: float in [-1.0, 1.0]:
			(cx.kit as Kit).add("skull", Transform3D(Basis(Vector3.UP, PI if sx > 0.0 else PI).scaled(Vector3.ONE * 1.25), Vector3(hw * 0.88 * sx, y + 0.10, z)), Color(0.84, 0.80, 0.70))


## Lưới, vải vắt ngoài lan can.
static func _rail_junk(cx: Dictionary, s: Spots, n: int) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	for i in n:
		var t := s.rng.randf_range(0.14, 0.95)
		var z := ShipLayout.z_of(p, t)
		var sx := 1.0 if i % 2 == 0 else -1.0
		var w := s.rng.randf_range(0.7, 1.3)
		var bad := absf(t - float(p.qs)) < 0.04 or absf(t - float(p.fe)) < 0.04
		for k: Array in s.keep:
			if k[0] * sx > 0.9 and absf(k[1] - z) < k[2] + w * 0.5:
				bad = true
		if bad:
			continue
		var c: Color = RAGS[s.rng.randi() % RAGS.size()]
		var ln := s.rng.randf_range(0.35, 0.8)
		var r0 := s.rng.randf() * 9.0
		_cloth(g, Transform3D.IDENTITY, 7, 8, func(u: float, v: float) -> Vector3:
			var zz := z + (u - 0.5) * w * (1.0 - 0.15 * v)
			var tt := ShipLayout.t_of(p, zz)
			var ry: float = ShipBuilder.deck_y(p, tt) + float(p.bul)
			var fold := 0.025 * sin(u * 11.0 + r0)
			if v < 0.35:      # phía trong mạn
				var k := v / 0.35
				return Vector3((ShipBuilder.half_breadth(p, tt, ry) - 0.225 - fold * (1.0 - k)) * sx, ry + 0.10 - 0.30 * (1.0 - k), zz)
			var k2 := (v - 0.35) / 0.65
			var over := clampf(k2 / 0.25, 0.0, 1.0)
			var yy := ry + 0.105 - maxf(k2 - 0.25, 0.0) / 0.75 * ln
			return Vector3((ShipBuilder.half_breadth(p, tt, yy) + lerpf(-0.22, 0.13 + absf(fold), over)) * sx, yy, zz), c)


## Bó củi, cành khô buộc dây chất đống.
static func _brush(cx: Dictionary, s: Spots, big: bool) -> void:
	var at := s.centre(1.7, 1.2) if big else s.side(1.5, 0.80)
	if at.is_empty():
		return
	var f := _frame(at)
	if big:
		f.basis = Basis(Vector3.UP, PI * 0.5)
	var g: Geo = cx.det
	var rows := 4 if big else 3
	var ln := 1.5 if big else 1.35
	var h := 0.0
	for r in rows:
		for k in rows - r:
			var c := Vector3(0, 0.17 + r * 0.27, (k - (rows - r - 1) * 0.5) * 0.31 - (0.0 if big else 0.02))
			if absf(c.z) > (0.45 if big else 0.27):
				continue
			h = maxf(h, c.y + 0.18)
			for i in 13:
				var a := i * 2.4
				var rr := 0.135 * sqrt(i / 13.0)
				var o := c + Vector3(s.rng.randf_range(-0.05, 0.05), sin(a) * rr, cos(a) * rr)
				var sk := Vector3(0, s.rng.randf_range(-0.03, 0.03), s.rng.randf_range(-0.03, 0.03))
				var w := s.rng.randf_range(0.10, 0.22)
				g.cyl(f * (o - Vector3(ln * 0.48, 0, 0) - sk), f * (o + Vector3(ln * 0.48, 0, 0) + sk), 0.020, 0.014, Color(w + 0.06, w * 0.92, w * 0.66, ShipBuilder.M_WOOD), 5, true, true)
			for e: float in [-0.32, 0.32]:
				g.cyl(f * (c + Vector3(e * ln - 0.02, 0, 0)), f * (c + Vector3(e * ln + 0.02, 0, 0)), 0.150, 0.150, ShipBuilder.C_HEMP, 9)
	_block(cx, "bo_cui", at, 1.7 if big else 1.5, 1.2 if big else 0.80, h)


## Thùng dầu hắc: sẫm, hắc ín chảy tràn miệng.
static func _tar_casks(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.45, 0.78)
	if at.is_empty():
		return
	var f := _frame(at)
	var g: Geo = cx.det
	var tar := Color(0.018, 0.016, 0.014, ShipBuilder.M_PAINT)
	for e: float in [-0.36, 0.36]:
		_put(cx, f, "barrel_half", Vector3(e, 0, 0), e, 0.62, Color(0.36, 0.33, 0.30))
		g.cyl(f * Vector3(e, 0.38, 0), f * Vector3(e, 0.41, 0), 0.30, 0.30, tar, 16, true)
		for k in 4:
			var a := k * 1.7 + e * 5.0
			var o := Vector3(cos(a), 0, sin(a))
			g.box(f * (Vector3(e, 0.30, 0) + o * 0.375), Vector3(0.07, 0.30, 0.02), tar, f.basis * Basis(Vector3.UP, PI * 0.5 - a))
	_block(cx, "thung_hac_in", at, 1.45, 0.78, 0.5)


## Thùng nhỏ thuốc súng có dây cháy chậm.
static func _powder_kegs(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.35, 0.78)
	if at.is_empty():
		return
	var f := _frame(at)
	var g: Geo = cx.det
	for q: Array in [[-0.44, 0.0, -0.05], [0.0, 0.0, -0.05], [0.44, 0.0, -0.05], [-0.22, 0.54, -0.05], [0.22, 0.54, -0.05]]:
		_put(cx, f, "barrel", Vector3(q[0], q[1], q[2]), s.rng.randf() * 6.0, 0.36 if float(q[1]) < 0.1 else 0.35, _tint(s, 0.62))
	ShipBuilder._curve(g, [f * Vector3(-0.22, 1.03, -0.05), f * Vector3(0.0, 1.08, 0.12), f * Vector3(0.05, 0.60, 0.30), f * Vector3(0.10, 0.02, 0.33), f * Vector3(0.55, 0.015, 0.36)], 0.009, 0.009, ShipBuilder.C_HEMP.darkened(0.4), 5, 4)
	_block(cx, "thung_thuoc", at, 1.35, 0.78, 1.05)


## Thùng dầu cá voi nằm trên giá, xếp chồng.
static func _oil_casks(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.50, 0.86)
	if at.is_empty():
		return
	var f := _frame(at)
	var g: Geo = cx.det
	for q: Array in [[-0.36, 0.36], [0.36, 0.36], [0.0, 0.96]]:
		_put(cx, f, "barrel", Vector3(q[0], q[1], -0.40), 0.0, 0.58, _tint(s, 0.72), Vector3(PI * 0.5, 0, 0))
	for e: float in [-0.70, -0.02, 0.70]:
		g.box(f * Vector3(e, 0.06, 0), Vector3(0.12, 0.12, 0.72), _wood(s), f.basis)
	_block(cx, "thung_dau", at, 1.50, 0.86, 1.32)


# =====================================================================
# Ngăn nắp: hải quân, tàu buôn, tàu người chơi
# =====================================================================

## Dây cuộn dẹt thành đĩa tròn trên sàn.
static func _flemish(cx: Dictionary, s: Spots) -> void:
	var at := s.side(0.86, 0.80)
	if at.is_empty():
		return
	_put(cx, _frame(at), "flemish", Vector3(0, 0.004, 0), s.rng.randf() * 6.0, 0.95, Color(0.95, 0.92, 0.84))
	ShipBuilder._foot(cx, "cuon_day_det", 0, at.at - Vector3(0.38, 0, 0.38), at.at + Vector3(0.38, 0.05, 0.38))


## Giá đạn gỗ khoét lỗ, hai hàng cầu.
static func _shot_rack(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.25, 0.42)
	if at.is_empty():
		return
	var f := _frame(at)
	var g: Geo = cx.det
	var w := ShipBuilder.mat_of(cx.col.inner, (cx.col.inner as Color).a)
	g.box(f * Vector3(0, 0.10, -0.02), Vector3(1.16, 0.20, 0.32), w, f.basis)
	g.box(f * Vector3(0, 0.215, -0.02), Vector3(1.22, 0.03, 0.36), cx.col.cap, f.basis)
	for i in 7:
		for j in 2:
			_put(cx, f, "cannon-ball", Vector3(-0.48 + i * 0.16, 0.255, -0.10 + j * 0.16), 0.0, 0.42)
	_block(cx, "gia_dan", at, 1.25, 0.42, 0.33)


## Giá súng trường và gươm có khoá, sơn sạch.
static func _arms_rack(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.40, 0.42)
	if at.is_empty():
		return
	var f := _frame(at)
	var g: Geo = cx.det
	var w: Color = cx.col.cap
	for e: float in [-0.64, 0.64]:
		g.box(f * Vector3(e, 0.46, -0.10), Vector3(0.07, 0.92, 0.09), w, f.basis)
	g.box(f * Vector3(0, 0.05, 0.0), Vector3(1.34, 0.10, 0.34), w, f.basis)
	g.box(f * Vector3(0, 0.80, -0.08), Vector3(1.34, 0.07, 0.10), w, f.basis)
	for i in 7:
		var x := -0.54 + i * 0.18
		var a := f * Vector3(x, 0.10, 0.08)
		var b := f * Vector3(x, 1.22, -0.075)
		if i % 3 == 2:
			_blade(g, b + Vector3(0, -0.33, 0), a - b, f.basis * Vector3.BACK)
			continue
		g.cyl(a, a.lerp(b, 0.30), 0.032, 0.020, Color(0.27, 0.16, 0.09, ShipBuilder.M_WOOD), 6, true)
		g.cyl(a.lerp(b, 0.28), a.lerp(b, 0.72), 0.022, 0.018, Color(0.27, 0.16, 0.09, ShipBuilder.M_WOOD), 6, true)
		g.cyl(a.lerp(b, 0.34) + f.basis * Vector3(0, 0, 0.018), b + f.basis * Vector3(0, 0, 0.018), 0.012, 0.010, ShipBuilder.C_IRON, 6, true)
	_block(cx, "gia_sung", at, 1.40, 0.42, 1.0)


## Hàng xô chữa cháy treo dưới lan can lầu lái.
static func _fire_buckets(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var zq := ShipLayout.z_of(p, p.qs)
	var y := ShipBuilder.deck_y(p, float(p.qs) + 0.001)
	var low := ShipBuilder.deck_y(p, float(p.qs) - 0.01)
	if y - low < 1.5:
		return
	var inner := ShipLayout.stair_inner(p, p.qs)
	var g: Geo = cx.det
	var dw: float = ShipLayout.cabin(p).get("door", 0.5)
	var n := int((inner - dw - 0.35) / 0.34)
	for sx: float in [-1.0, 1.0]:
		for i in n:
			var x := (dw + 0.36 + i * 0.34) * sx
			g.box(Vector3(x, y - 0.13, zq - 0.13), Vector3(0.035, 0.03, 0.12), ShipBuilder.C_IRON)
			(cx.kit as Kit).add("bucket", Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3.ONE * 0.62), Vector3(x, y - 0.44, zq - 0.185)), Color(0.80, 0.42, 0.34))


## Võng cuộn tròn xếp trong lưới trên mép mạn (lá chắn đạn súng tay của tàu hải quân), chừa chỗ lên xuống tàu.
static func _hammock_nets(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var stop: Array = [[ShipLayout.z_of(p, 0.55), 1.9]]
	for t: float in ShipLayout.ladders(p):
		stop.append([ShipLayout.z_of(p, t), 1.3])
	for m: Dictionary in cx.masts:
		stop.append([float(m.z) + 1.5, clampf(float(p.L) * 0.0375, 0.75, 1.7) + 0.45])
	stop.append([ShipLayout.z_of(p, p.qs), 0.5])
	if float(p.fe) > 0.0:
		stop.append([ShipLayout.z_of(p, p.fe), 0.5])
	var z := ShipLayout.z_of(p, 0.17)
	var roll := Color(0.55, 0.51, 0.42, ShipBuilder.M_CLOTH)
	var k := 0
	while z < ShipLayout.z_of(p, 0.95):
		var hit := false
		for q: Array in stop:
			if absf(z - float(q[0])) < float(q[1]):
				hit = true
				break
		if not hit:
			var t := ShipLayout.t_of(p, z)
			var y: float = ShipBuilder.deck_y(p, t) + p.bul + 0.09
			var x := ShipBuilder.half_breadth(p, t, y) - 0.045
			for sx: float in [-1.0, 1.0]:
				var a := Vector3(x * sx, y + 0.02, z)
				var tone := roll.darkened(0.22 * fmod(k * 0.618, 1.0))
				g.lathe(a, Vector3(0.05 * sin(k * 2.0), 1, 0.22 + 0.05 * sin(k * 1.3)), [Vector2(0, 0), Vector2(0.075, 0.02), Vector2(0.095, 0.12), Vector2(0.09, 0.30), Vector2(0.06, 0.40), Vector2(0, 0.42)], tone, 8)
				if k % 6 == 0:
					g.cyl(Vector3((x + 0.12) * sx, y - 0.02, z - 0.1), Vector3((x + 0.13) * sx, y + 0.42, z - 0.1), 0.012, 0.012, ShipBuilder.C_IRON, 5)
				g.box(Vector3((x + 0.125) * sx, y + 0.40, z), Vector3(0.02, 0.02, 0.180), ShipBuilder.C_HEMP)
				g.box(Vector3((x + 0.125) * sx, y + 0.20, z), Vector3(0.012, 0.012, 0.180), ShipBuilder.C_HEMP)
		z += 0.172
		k += 1


## Kiện hàng nhỏ xếp ngay ngắn: giữa hai khẩu pháo, hoặc sát hông xuồng (mid).
static func _stowed(cx: Dictionary, s: Spots, mid: bool) -> void:
	var at := s.against(1.10, 0.72) if mid else s.side(0.84, 0.72)
	if at.is_empty():
		return
	var f := _frame(at)
	var w := 1.10 if mid else 0.84
	var h := 0.85
	match s.rng.randi() % 5:
		0:
			_put(cx, f, "barrel", Vector3(0, 0, -0.01), s.rng.randf() * 6.0, 0.58, _tint(s, 0.95))
		1:
			_put(cx, f, "crate", Vector3(0, 0, -0.01), 0.0, 0.52, _tint(s, 0.95))
			_put(cx, f, "crate", Vector3(0, 0.41, -0.01), PI, 0.46, _tint(s, 0.95))
		2:
			_put(cx, f, "sack", Vector3(-0.14, 0, -0.03), 0.5, 0.85, _tint(s, 0.95))
			_put(cx, f, "sack_low", Vector3(0.22, 0, 0.04), 2.0, 0.75, _tint(s, 0.95))
			h = 0.6
		3:
			# Kiện vải bố đai dây.
			var g: Geo = cx.det
			var c := Color(0.43, 0.37, 0.27, ShipBuilder.M_CLOTH)
			for k in 2:
				var y := 0.20 + 0.36 * k
				g.box(f * Vector3(0, y, -0.01), Vector3(0.72, 0.35, 0.52), c.darkened(0.10 * k), f.basis)
				for e: float in [-0.20, 0.20]:
					g.box(f * Vector3(e, y, -0.01), Vector3(0.028, 0.365, 0.535), ShipBuilder.C_HEMP, f.basis)
			h = 0.76
		_:
			_put(cx, f, "basket", Vector3(-0.13, 0, 0), 0.3, 0.85, _tint(s, 0.95))
			_put(cx, f, "bucket", Vector3(0.25, 0, 0.04), 1.5, 0.75, _tint(s, 0.95))
			h = 0.5
	_block(cx, "kien_hang", at, w, 0.72, h)


## Đống hàng phủ bạt chằng dây. big = giữa boong.
static func _cargo(cx: Dictionary, s: Spots, big: bool) -> void:
	var w := s.rng.randf_range(2.0, 2.6) if big else s.rng.randf_range(1.6, 2.1)
	var d := 1.5 if big else 0.98
	var h := s.rng.randf_range(0.95, 1.2) if big else s.rng.randf_range(0.8, 1.0)
	var at := s.centre(w, d) if big else s.side(w, d)
	if at.is_empty() and big:      # tàu có xuồng choán giữa: đống nhỏ hơn, tìm cả boong mũi và boong lái
		w = 1.55
		d = 1.2
		at = s.centre(w, d, 0.12, 0.93)
	if at.is_empty():
		return
	var f := _frame(at)
	if big:
		f.basis = Basis(Vector3.UP, PI * 0.5)
	var g: Geo = cx.det
	var tarp: Color = [Color(0.45, 0.41, 0.31), Color(0.29, 0.30, 0.23), Color(0.40, 0.33, 0.24)][s.rng.randi() % 3]
	var r0 := s.rng.randf() * 9.0
	var hw := w * 0.5 - 0.05
	var hd := d * 0.5 - 0.05
	# Mặt cắt: từ sàn lên mép, qua nóc gồ ghề (thùng, hòm bên dưới), xuống sàn bên kia.
	_cloth(g, f, 20, 18, func(u: float, v: float) -> Vector3:
		var a := (u - 0.5) * 2.0
		var b := (v - 0.5) * 2.0
		var ea := clampf((absf(a) - 0.68) / 0.32, 0.0, 1.0)
		var eb := clampf((absf(b) - 0.62) / 0.38, 0.0, 1.0)
		var x := signf(a) * minf(absf(a) / 0.70, 1.0) * hw * (0.94 + 0.06 * ea)
		var z := signf(b) * minf(absf(b) / 0.64, 1.0) * hd * (0.93 + 0.07 * eb)
		var lump := 0.10 * sin(x * 3.3 + r0) * cos(z * 4.1 + r0) + 0.05 * sin(x * 7.0 + z * 5.0 + r0)
		var drop := maxf(ea, eb)
		var top := h - 0.12 + lump * (1.0 - drop)
		var fold := 0.035 * sin((x + z) * 16.0 + r0) * drop
		return Vector3(x + fold * eb, lerpf(top, 0.03, smoothstep(0.0, 1.0, drop) * 0.35 + drop * 0.65), z + fold * ea), tarp)
	# Một góc hòm ló ra dưới bạt.
	_put(cx, f, "crate", Vector3(hw * 0.35, 0.0, hd - 0.36), 0.05, 0.62, _tint(s, 0.95))
	# Dây chằng vắt qua, buộc vào khoen sàn.
	for k in 3:
		var x := lerpf(-hw * 0.62, hw * 0.62, k / 2.0)
		ShipBuilder._curve(g, [f * Vector3(x, 0.02, -hd - 0.03), f * Vector3(x, h * 0.78, -hd * 0.92 - 0.02), f * Vector3(x + 0.02, h + 0.035, 0), f * Vector3(x, h * 0.78, hd * 0.92 + 0.02), f * Vector3(x, 0.02, hd + 0.03)], 0.014, 0.014, ShipBuilder.C_HEMP, 5, 4)
	ShipBuilder._curve(g, [f * Vector3(-hw - 0.03, 0.02, 0.05), f * Vector3(-hw * 0.95 - 0.02, h * 0.78, 0.05), f * Vector3(0, h + 0.045, 0.04), f * Vector3(hw * 0.95 + 0.02, h * 0.78, 0.05), f * Vector3(hw + 0.03, 0.02, 0.05)], 0.014, 0.014, ShipBuilder.C_HEMP, 5, 5)
	_block(cx, "hang_phu_bat", at, w, d, h + 0.05)


static func _barrel_row(cx: Dictionary, s: Spots) -> void:
	var n := 3 if s.rng.randf() < 0.6 else 2
	var at := s.side(n * 0.74 + 0.06, 0.76)
	if at.is_empty():
		return
	var f := _frame(at)
	for i in n:
		_put(cx, f, "barrel", Vector3((i - (n - 1) * 0.5) * 0.74, 0, -0.01), i * 1.7, 0.60, _tint(s, 0.95))
	# Dây chằng hàng thùng vào mạn.
	var g: Geo = cx.det
	var hw := (n - 1) * 0.37 + 0.38
	ShipBuilder._curve(g, [f * Vector3(-hw, 0.52, -0.36), f * Vector3(-hw * 0.9, 0.50, 0.24), f * Vector3(0, 0.48, 0.37), f * Vector3(hw * 0.9, 0.50, 0.24), f * Vector3(hw, 0.52, -0.36)], 0.014, 0.014, ShipBuilder.C_HEMP, 5, 5)
	_block(cx, "hang_thung", at, n * 0.74 + 0.06, 0.76, 0.86)


static func _crates(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.50, 0.72)
	if at.is_empty():
		return
	var f := _frame(at)
	_put(cx, f, "crate", Vector3(-0.36, 0, 0), 0.0, 0.62, _tint(s, 0.95))
	_put(cx, f, "crate", Vector3(0.36, 0, 0), PI, 0.62, _tint(s, 0.95))
	_put(cx, f, "crate", Vector3(-0.05, 0.49, 0), 0.0, 0.62, _tint(s, 0.95))
	_block(cx, "hang_hom", at, 1.50, 0.72, 0.98)


## Chuồng gà nan gỗ (tàu buôn đi dài ngày nào cũng có).
static func _coop(cx: Dictionary, s: Spots) -> void:
	var at := s.side(1.40, 0.70)
	if at.is_empty():
		return
	var f := _frame(at)
	var g: Geo = cx.det
	var w := _wood(s)
	g.box(f * Vector3(0, 0.10, 0), Vector3(1.30, 0.05, 0.60), w, f.basis)
	g.box(f * Vector3(0, 0.76, 0), Vector3(1.36, 0.05, 0.66), w, f.basis)
	g.box(f * Vector3(0, 0.43, -0.29), Vector3(1.30, 0.62, 0.03), w, f.basis)
	for e: float in [-0.63, 0.63]:
		for z: float in [-0.28, 0.28]:
			g.box(f * Vector3(e, 0.38, z), Vector3(0.055, 0.76, 0.055), w, f.basis)
	for i in 12:
		g.box(f * Vector3(-0.56 + i * 0.102, 0.43, 0.285), Vector3(0.022, 0.62, 0.022), w, f.basis)
	for e: float in [-0.64, 0.64]:
		for i in 5:
			g.box(f * Vector3(e, 0.43, -0.2 + i * 0.1), Vector3(0.022, 0.62, 0.022), w, f.basis)
	# Rơm và vài con gà nằm.
	for k in 3:
		var c := Vector3(-0.38 + k * 0.38, 0.13, 0.02 * k)
		var hen := [Color(0.42, 0.24, 0.12), Color(0.62, 0.57, 0.48), Color(0.20, 0.15, 0.12)][k] as Color
		hen.a = ShipBuilder.M_CLOTH
		var d := Vector3(1.0 if k % 2 == 0 else -1.0, 0.18, 0.3).normalized()
		g.lathe(f * (c + Vector3(0, 0.12, 0) - d * 0.13), f.basis * d, [Vector2(0.0, 0), Vector2(0.06, 0.03), Vector2(0.10, 0.12), Vector2(0.08, 0.20), Vector2(0.035, 0.26), Vector2(0.03, 0.30), Vector2(0, 0.33)], hen, 8)
		g.cyl(f * (c + Vector3(0, 0.15, 0) + d * 0.14), f * (c + Vector3(0, 0.30, 0) + d * 0.17), 0.035, 0.022, hen, 7)
		g.box(f * (c + Vector3(0, 0.33, 0) + d * 0.175), Vector3(0.02, 0.04, 0.012), Color(0.55, 0.08, 0.06, ShipBuilder.M_CLOTH), f.basis)
	_block(cx, "chuong_ga", at, 1.40, 0.70, 0.8)


## Xà dự trữ và buồm cuộn chằng dọc chân mạn.
static func _spars(cx: Dictionary, s: Spots) -> void:
	var ln := 3.6 if float(cx.p.L) > 30.0 else 2.6
	var at := s.side(ln, 0.52)
	if at.is_empty():
		return
	var f := _frame(at)
	var g: Geo = cx.det
	var c: Color = cx.col.mast
	for q: Array in [[-0.12, 0.09, 0.075], [0.06, 0.085, 0.07], [-0.03, 0.215, 0.065]]:
		g.cyl(f * Vector3(-ln * 0.48, q[1], q[0]), f * Vector3(ln * 0.46, q[1], q[0]), q[2], float(q[2]) * 0.8, c, 9, true, true)
	var sail: Color = (cx.col.sail as Color).darkened(0.1)
	sail.a = ShipBuilder.M_CLOTH
	g.cyl(f * Vector3(-ln * 0.40, 0.115, 0.185), f * Vector3(ln * 0.30, 0.115, 0.185), 0.10, 0.085, sail, 10, true)
	for k in 5:
		var x := lerpf(-ln * 0.38, ln * 0.28, k / 4.0)
		g.cyl(f * Vector3(x - 0.02, 0.115, 0.185), f * Vector3(x + 0.02, 0.115, 0.185), 0.108, 0.105, ShipBuilder.C_HEMP, 9)
	for e: float in [-0.36, 0.36]:
		g.box(f * Vector3(ln * e, 0.02, 0.0), Vector3(0.09, 0.05, 0.50), _wood(s), f.basis)
	_block(cx, "xa_du_tru", at, ln, 0.52, 0.30)
