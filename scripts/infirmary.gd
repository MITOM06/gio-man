class_name Infirmary
extends RefCounted
## Trạm xá dưới boong (ROADMAP AA5): vài giường bệnh thật trong khoang tầng dưới. Thuỷ thủ mất nhiều máu tự xuống
## nằm, hồi dần, khỏi thì dậy về vị trí. Người đang nằm không làm việc: trạm của họ đổi cho một người dự bị khoẻ,
## họ tạm mang trạm "sick" (nên pháo, buồm, sửa chữa, đổ bộ đều tự bỏ qua họ).
## Máu thuỷ thủ ghi theo phần (0..1) vào Game.crew[..]["hp"] nên giữ qua trận và vào save; bản ghi cũ không có
## khoá này coi là đầy máu.

const ADMIT := 0.6            # lúc yên: dưới mức này thì đi nằm
const ADMIT_ALARM := 0.35     # đang báo động: chỉ người bị nặng mới rời vị trí
const HEAL := 0.01            # hồi mỗi giây khi nằm giường (phần máu tối đa)
const REST_HEAL := 0.001      # hồi mỗi giây khi không nằm, lúc không báo động
const BEDS := [2, 2, 4, 6, 8, 8]     # số giường tối đa theo số tầng dưới boong
const BED_Y := 0.44           # mặt nệm cao hơn sàn
const HALF_W := 0.4
const HALF_L := 1.0
## Gốc người nằm lùi về phía chân giường chừng này (dáng nằm trải từ gốc về phía đầu, scripts/lay_body.gd).
const ORIGIN := 0.14
const MAT_Y := 0.09           # mặt chiếu cao hơn sàn (tàu nhỏ)


# =====================================================================
# Giường (gọi từ ShipBuilder._hold_walls, trước khi bày đồ các khoang để đồ khác tự chừa ra)
# =====================================================================

static func build(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var cap: int = BEDS[clampi(int(p.n), 0, BEDS.size() - 1)]
	var cots: Array = []
	p["cots"] = cots
	if not ShipLayout.sick_bay(p).is_empty():
		_bay_beds(cx, cap)
		cx.out["cots"] = cots
		return
	var rooms: Array = []
	for kind: String in ["ngu", "kho", "bep", "phao"]:
		for r: Dictionary in ShipLayout.rooms(p):
			if str(r.kind) == kind:
				rooms.append(r)
	for r2: Dictionary in rooms:
		var i: int = r2.level
		var z: float = float(r2.z1) - HALF_L - 0.2
		while z > float(r2.z0) + HALF_L + 0.2 and cots.size() < cap:
			var hw := minf(ShipLayout.hold_half_width(p, z - HALF_L, i), ShipLayout.hold_half_width(p, z + HALF_L, i))
			for sx: float in [1.0, -1.0]:
				# Sát vách trước, chật thì lùi dần vào trong (chừa lối giữa).
				var x := hw - HALF_W - 0.15
				while x >= (1.15 if ShipLayout.amenities(p).cots else 0.7) and cots.size() < cap:
					if _fits(cx, i, x * sx, z):
						_cot(cx, i, x * sx, z)
						break
					x -= 0.25
			z -= 0.3
	cx.out["cots"] = cots


static func _fits(cx: Dictionary, i: int, x: float, z: float) -> bool:
	var p: Dictionary = cx.p
	var sx := signf(x)
	var near := Vector2(x - sx * 0.78, z + 0.55)
	var circles: Array = [[Vector2(x, z - 0.65), 0.45], [Vector2(x, z), 0.45], [Vector2(x, z + 0.65), 0.45], [near, 0.3]]
	for c: Array in circles:
		var at: Vector2 = c[0]
		var r: float = c[1]
		if not ShipBuilder._free_spot(p, i, at.x, at.y, r) or absf(at.x) + r > ShipLayout.hold_half_width(p, at.y, i) + 0.05:
			return false
		for o: Dictionary in cx.out.obstacles_hold:
			if int(o.get("level", 1)) == i and at.distance_to(Vector2(float(o.get("x", 0.0)), float(o.z))) < r + float(o.r):
				return false
	return true


## Tàu lớn: hai dãy giường trong trạm xá (sát mạn và sát vách ngăn), lối đi ở giữa. Dãy trong né cột buồm.
static func _bay_beds(cx: Dictionary, cap: int) -> void:
	var p: Dictionary = cx.p
	var bay := ShipLayout.sick_bay(p)
	var i: int = bay.level
	var zs := [float(bay.z0) + 1.6, float(bay.z0) + 1.6]
	var mr: float = cx.mast_r
	while (cx.p.cots as Array).size() < cap:
		var k := 0 if float(zs[0]) <= float(zs[1]) else 1
		var z: float = zs[k]
		if k == 1:
			for mz: float in p.get("mast_z", []):
				if absf(z - mz) < HALF_L + mr + 0.15:
					z = mz + HALF_L + mr + 0.15
		if z + HALF_L > float(bay.z1) - 1.6:      # chừa cuối phòng cho bàn mổ
			break
		if k == 0:
			var hw := minf(ShipLayout.hold_half_width(p, z - HALF_L, i), ShipLayout.hold_half_width(p, z + HALF_L, i))
			_cot(cx, i, hw - HALF_W - 0.15, z, -1.0)
		else:
			_cot(cx, i, HALF_W + 0.12, z, 1.0)
		zs[k] = z + HALF_L * 2.0 + 0.45


## Chỗ (x, z) bán kính r ở tầng i có đè lên giường hay chỗ đứng cạnh giường không.
static func covers(p: Dictionary, i: int, x: float, z: float, r: float) -> bool:
	for c: Dictionary in p.get("cots", []):
		if int(c.level) != i:
			continue
		if absf(x - float(c.x)) < r + HALF_W + 0.05 and absf(z - float(c.z)) < r + HALF_L + 0.05:
			return true
		if Vector2(x - (c.stand as Vector3).x, z - (c.stand as Vector3).z).length() < r + 0.25:
			return true
	return false


## side: chỗ đứng cạnh giường ở phía nào (-1 / +1); 0 = phía giữa tàu.
static func _cot(cx: Dictionary, i: int, x: float, z: float, side := 0.0) -> void:
	var p: Dictionary = cx.p
	if side == 0.0:
		side = -signf(x)
	if not ShipLayout.amenities(p).cots:
		_mat(cx, i, x, z, side)
		return
	var g: ShipBuilder.Geo = cx.hold_det
	var lo := ShipLayout.level_y(p, i)
	var hi := ShipBuilder._ceil_y(p, i)
	var sx := -side
	var wood := Color(0.36, 0.25, 0.15)
	var linen := Color(0.86, 0.83, 0.74)
	var red := Color(0.62, 0.10, 0.08)
	g.box(Vector3(x, lo + 0.29, z), Vector3(HALF_W * 2.0, 0.08, HALF_L * 2.0), wood)
	for lx: float in [-1.0, 1.0]:
		for lz: float in [-1.0, 1.0]:
			g.box(Vector3(x + lx * (HALF_W - 0.04), lo + 0.19, z + lz * (HALF_L - 0.04)), Vector3(0.07, 0.38, 0.07), wood.darkened(0.2))
	g.box(Vector3(x, lo + 0.385, z), Vector3(HALF_W * 2.0 - 0.06, 0.11, HALF_L * 2.0 - 0.06), linen.darkened(0.12))
	g.box(Vector3(x, lo + BED_Y + 0.02, z - HALF_L + 0.24), Vector3(0.52, 0.07, 0.34), linen)
	# Vạch đỏ ở hai đầu nệm, hòm thuốc dưới gầm, bảng chữ thập treo cao quá đầu.
	for ez: float in [-1.0, 1.0]:
		g.box(Vector3(x, lo + 0.385, z + ez * (HALF_L - 0.02)), Vector3(HALF_W * 2.0 - 0.05, 0.115, 0.03), red)
	g.box(Vector3(x, lo + 0.12, z - 0.5), Vector3(0.36, 0.22, 0.3), wood.lightened(0.1))
	g.box(Vector3(x - sx * 0.185, lo + 0.14, z - 0.5), Vector3(0.012, 0.11, 0.035), red)
	g.box(Vector3(x - sx * 0.185, lo + 0.14, z - 0.5), Vector3(0.012, 0.035, 0.11), red)
	var sign_at := Vector3(x, hi - 0.42, z + HALF_L - 0.15)
	g.box(sign_at, Vector3(0.34, 0.34, 0.03), linen)
	for face: float in [0.02, -0.02]:
		g.box(sign_at + Vector3(0, 0, face), Vector3(0.07, 0.24, 0.012), red)
		g.box(sign_at + Vector3(0, 0, face), Vector3(0.24, 0.07, 0.012), red)
	for dx: float in [-0.13, 0.13]:
		g.cyl(sign_at + Vector3(dx, 0.17, 0), Vector3(sign_at.x + dx, hi, sign_at.z), 0.008, 0.008, ShipBuilder.C_ROPE, 3)
	_claim(cx, i, x, z, side, BED_Y)


## Tàu nhỏ: chỉ có manh chiếu cói trải sàn và bọc vải gối đầu, không giường không biển chữ thập.
static func _mat(cx: Dictionary, i: int, x: float, z: float, side: float) -> void:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var lo := ShipLayout.level_y(p, i)
	var straw := Color(0.66, 0.55, 0.30)
	g.box(Vector3(x, lo + 0.035, z), Vector3(HALF_W * 2.0 - 0.06, 0.05, HALF_L * 2.0 - 0.06), straw)
	# Sợi cói đan ngang khít nhau và nẹp vải hai mép (nhìn ra chiếu, không ra tấm ván).
	for k in 22:
		g.box(Vector3(x, lo + 0.063, z - 0.9 + k * 0.085), Vector3(HALF_W * 2.0 - 0.06, 0.005, 0.022),
			straw.darkened(0.14 + 0.08 * (k % 2)))
	for ex: float in [-1.0, 1.0]:
		g.box(Vector3(x + ex * (HALF_W - 0.05), lo + 0.066, z), Vector3(0.05, 0.008, HALF_L * 2.0 - 0.06), Color(0.30, 0.16, 0.12))
	g.box(Vector3(x, lo + 0.11, z - HALF_L + 0.22), Vector3(0.46, 0.10, 0.28), ShipBuilder.C_CLOTH.darkened(0.2))
	_claim(cx, i, x, z, side, MAT_Y)


static func _claim(cx: Dictionary, i: int, x: float, z: float, side: float, top: float) -> void:
	var p: Dictionary = cx.p
	var lo := ShipLayout.level_y(p, i)
	for dz: float in [-0.64, -0.2, 0.24, 0.66]:
		cx.out.obstacles_hold.append({"level": i, "x": x, "z": z + dz, "r": HALF_W - 0.02})
	(p["cots"] as Array).append({"level": i, "x": x, "z": z, "stand": Vector3(x + side * 0.78, lo, z + 0.55),
		"lie": Vector3(x, lo + top, z + ORIGIN)})


# =====================================================================
# Lúc chạy
# =====================================================================

static func frac(f: Fighter) -> float:
	return clampf(f.hp / f.max_hp, 0.0, 1.0)


static func cots(s: Ship) -> Array:
	return s.built.get("cots", [])


## Những người đang chiếm giường (kể cả đang đi tới).
static func patients(s: Ship) -> Array:
	return s.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.alive and c.ship == s and c.is_sick())


## Số giây còn phải nằm.
static func time_left(f: Fighter) -> float:
	return (1.0 - frac(f)) / HEAL


static func time_text(sec: float) -> String:
	var n := ceili(sec)
	return Loc.t("%d giây") % n if n < 60 else Loc.t("%d phút %02d giây") % [n / 60, n % 60]


## Một dòng mỗi người đang chữa (lời nhắc cạnh giường, bảng tạm dừng).
static func report(s: Ship, max_lines := 4) -> String:
	var sick := patients(s)
	if sick.is_empty():
		return ""
	sick.sort_custom(func(a: Variant, b: Variant) -> bool: return frac(a) > frac(b))
	var head := Loc.t("Trạm xá: %d / %d giường") if ShipLayout.amenities(s.prof).cots else Loc.t("Nằm dưỡng thương: %d / %d chiếu")
	var out: Array = [head % [sick.size(), cots(s).size()]]
	for k in mini(sick.size(), max_lines):
		var f: Fighter = sick[k]
		out.append(Loc.t("Thuỷ thủ số %d: máu %d%%, còn %s") % [f.crew_id, roundi(frac(f) * 100.0), time_text(time_left(f))])
	if sick.size() > max_lines:
		out.append(Loc.t("và %d người nữa") % (sick.size() - max_lines))
	return "\n".join(out)


static func update(s: Ship, delta: float) -> void:
	if not s.crew_managed or not s.crew_spawned or s.sinking:
		return
	s._infirm_t -= delta
	if s._infirm_t > 0.0:
		return
	var dt := 0.5 - s._infirm_t
	s._infirm_t = 0.5
	var taken := {}
	var waiting: Array = []
	for c_v: Variant in s.crew:
		if is_instance_valid(c_v) and not c_v.alive and c_v.ship == s and c_v.is_sick():
			taken[int(c_v.station.cot)] = c_v      # xác còn nằm trên giường: chưa cho người khác vào
		if not is_instance_valid(c_v) or not c_v.alive or c_v.ship != s or c_v.crew_id < 0:
			continue
		var f: Fighter = c_v
		f.load_wounds()
		if f.is_sick():
			taken[int(f.station.cot)] = f
			if f.in_bed():
				f.set_health(frac(f) + HEAL * dt)
				if frac(f) >= 0.999:
					_discharge(s, f)
		else:
			if frac(f) < 0.999 and not s.alarm and not s.boarded:
				f.set_health(frac(f) + REST_HEAL * dt)
			if frac(f) < (ADMIT_ALARM if s.alarm else ADMIT):
				waiting.append(f)
			else:
				f.fresh = false
	if s.boarded:
		return
	waiting.sort_custom(func(a: Variant, b: Variant) -> bool: return frac(a) < frac(b))
	var list := cots(s)
	for f2: Fighter in waiting:
		var k := 0
		while taken.has(k):
			k += 1
		if k >= list.size():
			break
		if _admit(s, f2, k):
			taken[k] = f2


static func _admit(s: Ship, f: Fighter, k: int) -> bool:
	var st: Dictionary = f.station
	if f.state != "idle" or f.job != "station" or f.muster or f.shooter or f.crossing() or st.is_empty() or str(st.kind) == "top":
		return false
	# Đang chữa cháy / bịt thủng thì làm xong đã.
	if f.dc != null and not (f.dc as Dictionary).has("job"):
		return false
	var idx := int(st.get("idx", -1))
	if str(st.kind) != "reserve":
		var donor := _donor(s, f)
		# Không ai thế được người lái thì họ ở lại cầm lái, không thì tàu trôi thẳng.
		if donor == null and str(st.kind) == "helm":
			return false
		if donor != null:
			idx = int(donor.station.idx)
			donor.assign(st)
	var cot: Dictionary = cots(s)[k]
	f.lie_in({"kind": "sick", "idx": idx, "cot": k, "gun": -1, "level": cot.level, "yaw": 0.0, "pos": cot.stand, "lie": cot.lie},
		f.fresh)
	f.fresh = false
	if not f.in_bed():
		var msg := Loc.t("Thuỷ thủ số %d bị thương nặng, xuống trạm xá (còn %s).") if ShipLayout.amenities(s.prof).cots \
			else Loc.t("Thuỷ thủ số %d bị thương nặng, xuống hầm nằm chiếu (còn %s).")
		Game.say(msg % [f.crew_id, time_text(time_left(f))])
	return true


## Người dự bị khoẻ, đang rảnh, để thế chỗ người đi nằm.
static func _donor(s: Ship, out: Fighter) -> Fighter:
	for c_v: Variant in s.crew:
		if not is_instance_valid(c_v) or c_v == out or not c_v.alive or c_v.ship != s:
			continue
		var f: Fighter = c_v
		if not f.station.is_empty() and str(f.station.kind) == "reserve" and frac(f) >= ADMIT and f.state == "idle" \
				and f.dc == null and not f.shooter and not f.muster:
			return f
	return null


static func _discharge(s: Ship, f: Fighter) -> void:
	var sts: Array = s.get_meta("stations", [])
	var idx := int(f.station.get("idx", -1))
	if idx < 0 or idx >= sts.size():
		return
	f.get_up(sts[idx])
	Game.say(Loc.t("Thuỷ thủ số %d đã khỏi, về vị trí.") % f.crew_id)
