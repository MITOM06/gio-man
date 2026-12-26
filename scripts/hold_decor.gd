class_name HoldDecor
extends RefCounted
## Đồ đạc các tầng dưới boong cho giống tàu chiến buồm thế kỷ 18 (M3):
## khuỷu treo dưới xà + cột trụ giữa tàu, võng cuộn gọn treo trần, bàn ăn treo giữa hai khẩu pháo,
## giá đạn tròn, xô nước / thùng cát, đồ bếp quanh lò + ống khói lên boong, tời neo xuyên tầng,
## máy bơm xích sau cột chính, thùng nước / rượu nằm xếp tầng có chèn và cuộn cáp neo ở hầm hàng.
##
## Mọi hình gộp vào mesh khoang có sẵn (cx.hold_det / hold_glass / hold_kit; ống khói trên boong vào cx.det)
## nên không thêm draw call; không thêm đèn (đèn lồng mới chỉ có kính phát sáng).
## Đồ đứng trên sàn đều ghi vào cx.out.obstacles_hold (người không đi xuyên); đồ treo trên đầu (> 2 m) thì không cần.
## Gọi một lần ở cuối ShipBuilder._hold_steps, sau khi các khoang đã đặt đồ của mình.

const C_OAK := Color(0.53, 0.38, 0.23)
const C_RUM := Color(0.33, 0.19, 0.11)
const C_RED := Color(0.55, 0.10, 0.07)
const C_COPPER := Color(0.70, 0.38, 0.20)
const C_TIN := Color(0.62, 0.62, 0.60)
const C_LEATHER := Color(0.22, 0.13, 0.08)
const C_SAND := Color(0.74, 0.64, 0.44)
const C_WATER := Color(0.20, 0.28, 0.33)
const C_TABLE := Color(0.56, 0.42, 0.27)
const C_BENCH := Color(0.42, 0.30, 0.19)
const LANE := 1.4      # khe giữa hai vật cản giữa lối: 0,3 + 0,3 (lề người) + 0,8 chỗ đi


## Các bước xếp đồ, chạy lần lượt theo thứ tự này (ShipBuilder._hold_steps; tàu máy thì rải ra nhiều khung).
static func steps(cx: Dictionary) -> Array:
	var p: Dictionary = cx.p
	# Đồ to, có chỗ cố định trước (tời, bơm, bếp); đồ nhỏ lấp chỗ còn trống sau.
	var out: Array = [_capstan.bind(cx), _pumps.bind(cx)]
	for r: Dictionary in ShipLayout.rooms(p):
		if str(r.kind) == "bep":
			out.append(_galley.bind(cx, r))
	for i in range(1, int(p.n) + 1):
		out.append(_gun_deck.bind(cx, i))
		out.append(_frames.bind(cx, i))
	for r2: Dictionary in ShipLayout.rooms(p):
		if str(r2.kind) == "kho":
			out.append(_stowage.bind(cx, r2))
	out.append(_cable_tier.bind(cx))
	return out


# =====================================================================
# Tiện ích
# =====================================================================

static func _room_kind(p: Dictionary, i: int, z: float) -> String:
	for r: Dictionary in ShipLayout.rooms(p):
		if int(r.level) == i and z >= float(r.z0) and z <= float(r.z1):
			return str(r.kind)
	return ""


## Chỗ (x, z) bán kính r ở tầng i còn trống: không chắn thang / cửa vách, không chồng vật cản đã có,
## không nằm trong khoang thuyền trưởng. mast_ok = được đứng sát cột buồm (tời, bơm); wall = đồ sát vách
## (được nằm ngoài bề ngang đi được). gap = khe tối thiểu tới mép vật cản khác: đồ đứng giữa lối dùng khe đủ
## một người lách qua (thuỷ thủ chỉ trượt quanh vật cản tròn, kẹt trong hốc giữa hai vật đứng sát nhau).
static func _clear(cx: Dictionary, i: int, x: float, z: float, r: float, mast_ok := false, wall := false, gap := 0.1) -> bool:
	var p: Dictionary = cx.p
	if not wall and absf(x) > ShipLayout.hold_half_width(p, z, i):
		return false
	if _room_kind(p, i, z) in ["cabin", ""]:
		return false
	if mast_ok:
		var lr := ShipLayout.level_range(p, i)
		if z - r < lr.x + 0.1 or z + r > lr.y - 0.1:
			return false
		for st: Dictionary in ShipLayout.stairs(p):
			if int(st.i) != i and int(st.i) != i + 1:
				continue
			if x + r > float(st.x0) - 0.5 and x - r < float(st.x1) + 0.5 \
					and z + r > minf(st.z_top, st.z_bot) - 1.4 and z - r < maxf(st.z_top, st.z_bot) + 1.4:
				return false
		for w: Dictionary in ShipLayout.walls(p):
			if int(w.level) == i and absf(z - float(w.z)) < r + 0.8 and absf(x) - r < float(w.door) + 0.2:
				return false
	elif not ShipBuilder._free_spot(p, i, x, z, r):
		return false
	for o: Dictionary in cx.out.obstacles_hold:
		if int(o.get("level", 1)) != i:
			continue
		if Vector2(x - float(o.get("x", 0.0)), z - float(o.z)).length() < r + float(o.r) + gap:
			return false
	return true


## Thanh hộp từ a tới b, tiết diện w x w, nằm trong mặt phẳng ngang thân tàu (vuông góc trục dọc).
static func _bar(g: ShipBuilder.Geo, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 0.001:
		return
	var y := d / ln
	var x := y.cross(Vector3.BACK)
	if x.length_squared() < 1e-4:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y)
	g.box((a + b) * 0.5, Vector3(w, ln, w), col, Basis(x, y, z))


## Đèn lồng treo chỉ có kính phát sáng (không thêm OmniLight cho nhẹ máy).
static func _lamp(cx: Dictionary, pos: Vector3, ceil_y: float) -> void:
	var g: ShipBuilder.Geo = cx.hold_det
	var gl: ShipBuilder.Geo = cx.hold_glass
	g.cyl(Vector3(pos.x, ceil_y, pos.z), pos + Vector3(0, 0.12, 0), 0.01, 0.01, ShipBuilder.C_IRON, 3)
	gl.box(pos, Vector3(0.13, 0.19, 0.13), ShipBuilder.C_GLASS)
	g.box(pos + Vector3(0, 0.115, 0), Vector3(0.17, 0.035, 0.17), ShipBuilder.C_IRON)
	g.box(pos - Vector3(0, 0.115, 0), Vector3(0.15, 0.035, 0.15), ShipBuilder.C_IRON)


## Thùng gỗ nằm ngang dọc tàu (bụng phình, đai sắt).
static func _cask(g: ShipBuilder.Geo, c: Vector3, col: Color, s := 1.0) -> void:
	var h := Vector3(0, 0, 0.46 * s)
	g.cyl(c - h, c, 0.26 * s, 0.32 * s, col, 10, true)
	g.cyl(c, c + h, 0.32 * s, 0.26 * s, col, 10, true)
	for f: float in [-0.80, -0.30, 0.30, 0.80]:
		var rr := lerpf(0.325, 0.272, absf(f)) * s
		var q := c + h * f
		g.cyl(q - Vector3(0, 0, 0.025), q + Vector3(0, 0, 0.025), rr, rr, ShipBuilder.C_IRON, 10)
	g.box(c + Vector3(0, 0.32 * s, 0), Vector3(0.06, 0.03, 0.06), ShipBuilder.C_DARK)


static func _tub(g: ShipBuilder.Geo, base: Vector3, r: float, h: float, wood: Color, fill: Color) -> void:
	g.cyl(base, base + Vector3(0, h, 0), r * 0.92, r, wood, 9, true)
	for hy: float in [0.15, 0.75]:
		g.cyl(base + Vector3(0, h * hy - 0.015, 0), base + Vector3(0, h * hy + 0.015, 0), r * (0.93 + 0.07 * hy) + 0.008, r * (0.93 + 0.07 * hy) + 0.008, ShipBuilder.C_IRON, 9)
	g.cyl(base + Vector3(0, h - 0.06, 0), base + Vector3(0, h - 0.05, 0), r * 0.97, r * 0.97, fill, 9, true)


# =====================================================================
# Khung tàu: khuỷu treo dưới xà, cột trụ giữa tàu, võng cuộn gọn
# =====================================================================

static func _frames(cx: Dictionary, i: int) -> void:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var lo := ShipLayout.level_y(p, i)
	var hi := ShipBuilder._ceil_y(p, i)
	var lr := ShipLayout.level_range(p, i)
	var up: Dictionary = ShipLayout.stairs(p)[i - 1]
	var knee: Color = ShipBuilder.C_INNER.darkened(0.34)
	var yb := hi - 0.165                       # mặt dưới xà trần (_hold_level dựng xà dày 0,15 ở hi - 0,09)
	# Đúng vị trí xà của _hold_level: chia đều cnt khúc, xà ở các mốc chẵn.
	var cnt := maxi(6, int((lr.y - lr.x) / 1.15))
	for k in range(2, cnt - 1, 2):
		var z := lerpf(lr.x, lr.y, k / float(cnt))
		var kind := _room_kind(p, i, z)
		if kind == "cabin":
			continue
		var t := ShipLayout.t_of(p, z)
		var xt := ShipBuilder._lining_x(p, t, yb) - 0.05
		var yl := yb - 0.95
		var xl := ShipBuilder._lining_x(p, t, yl) - 0.05
		for sx: float in [1.0, -1.0]:
			# Khuỷu treo không được thò vào ô thang đi lên.
			var xin := (xt - 0.75) * sx
			var inside := xin > float(up.x0) - 0.1 and xin < float(up.x1) + 0.1
			if inside and z > minf(up.z_top, up.z_bot) - 0.3 and z < maxf(up.z_top, up.z_bot) + 0.3:
				continue
			_bar(g, Vector3(xt * sx, yb + 0.02, z), Vector3(xl * sx, yl, z), 0.15, knee)
			_bar(g, Vector3(xt * sx, yb - 0.06, z), Vector3((xt - 0.75) * sx, yb - 0.06, z), 0.13, knee)
			_bar(g, Vector3((xt - 0.04) * sx, yb - 0.52, z), Vector3((xt - 0.46) * sx, yb - 0.10, z), 0.12, knee)
			# Hai bu lông sắt
			for by: float in [0.25, 0.6]:
				var bx := lerpf(xt, xl, by / 0.95) - 0.08
				g.box(Vector3(bx * sx, yb - by, z), Vector3(0.025, 0.05, 0.05), ShipBuilder.C_IRON)
		# Cột trụ (stanchion) giữa tàu dưới xà, cách một xà một cột.
		if (k / 2) % 2 == 1 and _clear(cx, i, 0.0, z, 0.16, false, false, LANE):
			g.cyl(Vector3(0, lo, z), Vector3(0, yb, z), 0.10, 0.09, knee.lightened(0.06), 8)
			g.box(Vector3(0, yb - 0.06, z), Vector3(0.26, 0.12, 0.2), knee)
			g.box(Vector3(0, lo + 0.04, z), Vector3(0.24, 0.08, 0.24), knee)
			if kind == "phao" or kind == "ngu":
				# Móc treo trên cột (mắc đồ, đèn)
				g.box(Vector3(0.11, lo + 1.75, z), Vector3(0.06, 0.03, 0.03), ShipBuilder.C_IRON)
			cx.out.obstacles_hold.append({"level": i, "x": 0.0, "z": z, "r": 0.13})
		# Võng cuộn gọn buộc dưới xà (ban ngày; ở khoang ngủ thì võng đang mắc sẵn).
		if kind == "phao" and (k / 2) % 2 == 0:
			var zm := lerpf(lr.x, lr.y, (k + 1) / float(cnt))
			for sx2: float in [1.0, -1.0]:
				for off: float in [0.75, 1.35]:
					var xh := (ShipBuilder._lining_x(p, ShipLayout.t_of(p, zm), hi - 0.3) - off) * sx2
					if xh * sx2 < 1.0:
						continue
					if absf(xh - (float(up.x0) + float(up.x1)) * 0.5) < 1.0 and zm > minf(up.z_top, up.z_bot) - 0.6 and zm < maxf(up.z_top, up.z_bot) + 0.6:
						continue
					var a := Vector3(xh, hi - 0.33, zm - 0.48)
					var b := Vector3(xh, hi - 0.33, zm + 0.48)
					g.cyl(a, b, 0.105, 0.105, ShipBuilder.C_CLOTH.darkened(0.12 if off > 1.0 else 0.04), 7, true)
					for f: float in [0.22, 0.78]:
						var q := a.lerp(b, f)
						g.cyl(q - Vector3(0, 0, 0.02), q + Vector3(0, 0, 0.02), 0.112, 0.112, ShipBuilder.C_ROPE, 7)
						g.cyl(q + Vector3(0, 0.1, 0), Vector3(q.x, hi, q.z), 0.01, 0.01, ShipBuilder.C_ROPE, 3)


# =====================================================================
# Tầng pháo: bàn ăn treo giữa hai khẩu, giá đạn, xô nước / thùng cát, xô da treo
# =====================================================================

static func _gun_deck(cx: Dictionary, i: int) -> void:
	var p: Dictionary = cx.p
	var zs: Array = []
	for m: Vector3 in cx.out.muzzles_l:
		if ShipLayout.deck_of(p, m - Vector3(0, 0.5, 0)) == i:
			zs.append(m.z)
	if zs.size() < 2:
		return
	zs.sort()
	for k in zs.size() - 1:
		var za: float = zs[k]
		var zb: float = zs[k + 1]
		var gap := zb - za
		var zm := (za + zb) * 0.5
		if _room_kind(p, i, zm) != "phao":
			continue
		for sx: float in [1.0, -1.0]:
			# So le hai mạn: khoảng này bàn ăn thì mạn kia giá đạn + xô.
			var want_table := gap >= 3.8 and ((k + (0 if sx > 0.0 else 1)) % 2 == 0 or gap >= 5.0)
			if want_table and _mess_table(cx, i, zm, sx):
				continue
			if gap < 3.8:
				_stowed_table(cx, i, zm, sx)
			_garland(cx, i, zm, sx, gap)


## Bàn ăn của một mâm (6–8 người) treo giữa hai khẩu pháo: đầu ngoài gác lên con kê ở vách, đầu trong treo
## bằng hai dây lên xà; hai ghế dài hai bên, bát đĩa thiếc gỗ, đèn lồng nhỏ phía trên.
static func _mess_table(cx: Dictionary, i: int, zm: float, sx: float) -> bool:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var kit: ShipBuilder.Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var hi := ShipBuilder._ceil_y(p, i)
	var t := ShipLayout.t_of(p, zm)
	var xo := ShipBuilder._lining_x(p, t, lo + 0.74) - 0.04
	# Bàn ngắn đủ để mép vật cản (cả lề người) còn ngoài hàng đứng của tổ pháo (~1,8 m từ vách).
	var ln := 1.0
	var xi := xo - ln
	if xi < 1.6:
		return false
	var cs: Array = [xo - 0.25, xo - 0.6, xo - 0.95]
	for c: float in cs:
		if not _clear(cx, i, c * sx, zm, 0.45, false, true):
			return false
	var xc := (xo + xi) * 0.5
	g.box(Vector3(xc * sx, lo + 0.74, zm), Vector3(ln, 0.05, 0.72), C_TABLE)
	g.box(Vector3(xc * sx, lo + 0.70, zm), Vector3(ln - 0.1, 0.04, 0.08), C_BENCH)
	g.box(Vector3((xo + 0.01) * sx, lo + 0.68, zm), Vector3(0.07, 0.07, 0.6), C_BENCH.darkened(0.2))
	g.box(Vector3((xi + 0.08) * sx, lo + 0.69, zm), Vector3(0.06, 0.05, 0.74), C_BENCH)
	for dz: float in [0.3, -0.3]:
		g.cyl(Vector3((xi + 0.08) * sx, lo + 0.72, zm + dz), Vector3((xi + 0.08) * sx, hi, zm + dz), 0.012, 0.012, ShipBuilder.C_ROPE, 3)
	# Ghế dài hai bên bàn
	for sz: float in [1.0, -1.0]:
		var bz := zm + sz * 0.55
		var bo := ShipBuilder._lining_x(p, ShipLayout.t_of(p, bz), lo + 0.44) - 0.06
		var bl := bo - xi
		g.box(Vector3((bo + xi) * 0.5 * sx, lo + 0.44, bz), Vector3(bl, 0.05, 0.24), C_BENCH)
		for lx: float in [xi + 0.1, bo - 0.15]:
			g.box(Vector3(lx * sx, lo + 0.21, bz), Vector3(0.06, 0.42, 0.22), C_BENCH.darkened(0.15))
		# Chỗ ngồi ăn thật cho thuỷ thủ, quay mặt vào bàn. Vào ghế từ đầu phía trong (lối giữa tàu), lách dọc ghế:
		# sau lưng ghế sát vách là giá đạn / xô thuốc của khẩu bên cạnh, và đi vòng qua bàn dọc vách thì kẹt.
		for xs: float in [xo - 0.35, xo - 0.75]:
			var near := Vector3((xi - 0.8) * sx, lo, bz)
			if not _near_free(cx, i, near):
				continue
			cx.out.seats.append({"kind": "eat", "level": i, "yaw": 0.0 if sz < 0.0 else PI,
				"seat": Vector3(xs * sx, lo, bz - sz * 0.3), "near": near})
	# Đồ ăn: đĩa gỗ, cốc thiếc, thùng thức ăn chung (mess kid) giữa bàn
	for xs2: float in [xo - 0.25, xo - 0.75]:
		for sz2: float in [0.2, -0.2]:
			g.cyl(Vector3(xs2 * sx, lo + 0.765, zm + sz2), Vector3(xs2 * sx, lo + 0.78, zm + sz2), 0.1, 0.1, C_OAK.lightened(0.1), 8, true)
	g.cyl(Vector3((xo - 0.5) * sx, lo + 0.765, zm), Vector3((xo - 0.5) * sx, lo + 0.9, zm), 0.12, 0.14, C_OAK.darkened(0.1), 8, true)
	g.cyl(Vector3((xo - 0.5) * sx, lo + 0.85, zm), Vector3((xo - 0.5) * sx, lo + 0.87, zm), 0.142, 0.142, ShipBuilder.C_IRON.lightened(0.1), 8)
	for c2: Vector3 in [Vector3((xi + 0.12) * sx, 0, zm - 0.12), Vector3((xo - 0.9) * sx, 0, zm + 0.16)]:
		g.cyl(Vector3(c2.x, lo + 0.765, c2.z), Vector3(c2.x, lo + 0.86, c2.z), 0.04, 0.045, C_TIN, 7, true)
	kit.put("bottle", Vector3((xo - 0.2) * sx, lo + 0.765, zm - 0.22), 0.0, 0.35)
	_lamp(cx, Vector3((xc + 0.1) * sx, hi - 0.55, zm), hi)
	for c3: float in cs:
		cx.out.obstacles_hold.append({"level": i, "x": c3 * sx, "z": zm, "r": 0.45})
	return true


## Chỗ đứng chờ ngồi phải trống (không chồng vật cản nào, kể cả cái vừa định đặt).
static func _near_free(cx: Dictionary, i: int, at: Vector3) -> bool:
	if absf(at.x) > ShipLayout.hold_half_width(cx.p, at.z, i) - 0.1 or not ShipBuilder._free_spot(cx.p, i, at.x, at.z, 0.3):
		return false
	for o: Dictionary in cx.out.obstacles_hold:
		if int(o.get("level", 1)) == i and Vector2(at.x - float(o.get("x", 0.0)), at.z - float(o.z)).length() < float(o.r) + 0.4:
			return false
	return true


## Khoảng giữa hai khẩu quá hẹp cho bàn: bàn đã kéo lên sát trần (lúc dọn boong chiến đấu).
static func _stowed_table(cx: Dictionary, i: int, zm: float, sx: float) -> void:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var hi := ShipBuilder._ceil_y(p, i)
	var xo := ShipBuilder._lining_x(p, ShipLayout.t_of(p, zm), hi - 0.25) - 0.15
	var xc := xo - 0.62
	if xc < 1.4:
		return
	g.box(Vector3(xc * sx, hi - 0.24, zm), Vector3(1.15, 0.05, 0.62), C_TABLE.darkened(0.06))
	for dx: float in [-0.45, 0.45]:
		for dz: float in [-0.24, 0.24]:
			g.cyl(Vector3((xc + dx) * sx, hi - 0.22, zm + dz), Vector3((xc + dx) * sx, hi, zm + dz), 0.01, 0.01, ShipBuilder.C_ROPE, 3)


## Giá đạn tròn (shot garland) dọc vách giữa hai khẩu + xô nước, thùng cát sẵn sàng chữa cháy.
static func _garland(cx: Dictionary, i: int, zm: float, sx: float, gap: float) -> void:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var kit: ShipBuilder.Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var hi := ShipBuilder._ceil_y(p, i)
	var t := ShipLayout.t_of(p, zm)
	var lx := ShipBuilder._lining_x(p, t, lo + 0.15)
	var half := clampf(gap * 0.5 - 1.25, 0.25, 0.9)
	var gx := lx - 0.14
	if _clear(cx, i, (gx - 0.05) * sx, zm, half * 0.5, false, true):
		g.box(Vector3(gx * sx, lo + 0.07, zm), Vector3(0.2, 0.14, half * 2.0), C_BENCH.darkened(0.1))
		g.box(Vector3((gx + 0.08) * sx, lo + 0.16, zm), Vector3(0.04, 0.06, half * 2.0), C_BENCH.darkened(0.1))
		var nb := int(half * 2.0 / 0.21)
		for k in nb:
			var bz := zm - half + 0.105 + k * 0.21
			kit.put("cannon-ball", Vector3(gx * sx, lo + 0.14, bz), 0.0, 0.3)
		for k2 in maxi(1, int(half * 2.0 / 0.5)):
			cx.out.obstacles_hold.append({"level": i, "x": (gx - 0.05) * sx, "z": zm - half + 0.25 + k2 * 0.5, "r": 0.18})
	# Xô nước và thùng cát phía trong giá đạn (chỉ khi còn chỗ, khỏi chắn tổ pháo).
	var tx := lx - 0.55
	var ok := true
	for dz: float in [0.24, -0.24]:
		if not _clear(cx, i, tx * sx, zm + dz, 0.19, false, true):
			ok = false
	if ok:
		_tub(g, Vector3(tx * sx, lo, zm - 0.24), 0.18, 0.34, C_LEATHER.lightened(0.15), C_WATER)
		g.cyl(Vector3(tx * sx - 0.17, lo + 0.34, zm - 0.24), Vector3(tx * sx + 0.17, lo + 0.34, zm - 0.24), 0.012, 0.012, ShipBuilder.C_ROPE, 3)
		_tub(g, Vector3(tx * sx, lo, zm + 0.24), 0.2, 0.28, C_OAK.darkened(0.15), C_SAND)
		for dz2: float in [0.24, -0.24]:
			cx.out.obstacles_hold.append({"level": i, "x": tx * sx, "z": zm + dz2, "r": 0.2})
	# Xô da chữa cháy treo dưới xà phía trên (cao quá đầu người).
	var hx := ShipBuilder._lining_x(p, t, hi - 0.4) - 0.45
	for k3 in 3:
		var bz2 := zm + (k3 - 1) * 0.28
		var top := Vector3(hx * sx, hi - 0.45, bz2)
		g.cyl(top, top + Vector3(0, -0.24, 0), 0.1, 0.085, C_LEATHER, 7, true)
		g.cyl(top + Vector3(0, -0.01, 0), top + Vector3(0, 0.02, 0), 0.105, 0.105, C_RED, 7)
		g.cyl(top, Vector3(top.x, hi, top.z), 0.01, 0.01, ShipBuilder.C_ROPE, 3)


# =====================================================================
# Bếp: đồ quanh lò, ống khói lên boong
# =====================================================================

static func _galley(cx: Dictionary, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var i: int = r.level
	var lo := ShipLayout.level_y(p, i)
	var hi := ShipBuilder._ceil_y(p, i)
	var zs: float = float(r.z0) + 1.3
	var x := -(ShipLayout.hold_half_width(p, zs, i) - 0.65)
	# Lò do ShipBuilder._room_bep dựng (chỉ khi chỗ đó trống): tìm lại đúng vật cản của nó.
	var found := false
	for o: Dictionary in cx.out.obstacles_hold:
		if int(o.get("level", 1)) == i and absf(float(o.get("x", 0.0)) - x) < 0.01 and absf(float(o.z) - zs) < 0.01:
			found = true
	if not found:
		return
	var iron: Color = ShipBuilder.C_IRON
	# Viền chắn nồi trên mặt lò, nồi đồng thứ hai, cửa lò nướng, móc treo dụng cụ.
	for dz: float in [0.58, -0.58]:
		g.box(Vector3(x, lo + 1.03, zs + dz), Vector3(1.08, 0.06, 0.03), iron)
	for dx: float in [0.53, -0.53]:
		g.box(Vector3(x + dx, lo + 1.03, zs), Vector3(0.03, 0.06, 1.18), iron)
	var k2 := Vector3(x - 0.2, lo + 0.97, zs - 0.26)
	g.cyl(k2, k2 + Vector3(0, 0.30, 0), 0.19, 0.17, C_COPPER, 10, true)
	g.cyl(k2 + Vector3(0, 0.30, 0), k2 + Vector3(0, 0.34, 0), 0.15, 0.15, C_COPPER.darkened(0.2), 10, true)
	g.cyl(k2 + Vector3(0, 0.34, 0), k2 + Vector3(0, 0.40, 0), 0.025, 0.025, iron, 5, true)
	g.box(Vector3(x + 0.51, lo + 0.72, zs), Vector3(0.03, 0.22, 0.48), iron.lightened(0.05))
	g.box(Vector3(x + 0.535, lo + 0.72, zs + 0.15), Vector3(0.03, 0.03, 0.1), ShipBuilder.C_BRASS)
	g.box(Vector3(x - 0.1, hi - 0.35, zs), Vector3(0.05, 0.05, 1.1), iron)
	for k in 4:
		var hz := zs - 0.42 + k * 0.28
		var hp := Vector3(x - 0.1, hi - 0.38, hz)
		g.cyl(hp, hp + Vector3(0, -0.4 - 0.08 * (k % 2), 0), 0.012, 0.012, iron, 3)
		if k % 2 == 0:
			g.cyl(hp + Vector3(0, -0.46, 0), hp + Vector3(0, -0.52, 0), 0.12, 0.12, iron.lightened(0.08), 8, true)
		else:
			g.cyl(hp + Vector3(0, -0.5, 0), hp + Vector3(0, -0.58, 0), 0.06, 0.05, C_COPPER, 6, true)
	# Thùng ngâm thịt muối (steep tub) và hộc củi hai bên lò.
	var zt := zs - 1.0
	if _clear(cx, i, x + 0.05, zt, 0.36, false, true):
		_tub(g, Vector3(x + 0.05, lo, zt), 0.34, 0.55, C_OAK, Color(0.45, 0.25, 0.18))
		cx.out.obstacles_hold.append({"level": i, "x": x + 0.05, "z": zt, "r": 0.36})
	var zw := zs + 0.98
	if _clear(cx, i, x, zw, 0.36, false, true):
		g.box(Vector3(x, lo + 0.2, zw), Vector3(0.62, 0.4, 0.48), C_BENCH.darkened(0.25))
		for k3 in 5:
			var lyy := lo + 0.44 + (k3 / 3) * 0.1
			var lxx := x - 0.2 + (k3 % 3) * 0.2 + (0.1 if k3 >= 3 else 0.0)
			g.cyl(Vector3(lxx, lyy, zw - 0.24), Vector3(lxx, lyy, zw + 0.24), 0.05, 0.05, Color(0.46, 0.33, 0.2), 6, true)
		cx.out.obstacles_hold.append({"level": i, "x": x, "z": zw, "r": 0.36})
	_chimney(cx, i, x, zs, lo, hi)


## Ống khói từ đỉnh ống lò (vào trần tại (x, zs)) lên boong chính, ra mũ chụp khói. Chỉ dựng khi cả đường
## ống (các tầng trên bếp) và chỗ ra trên boong đều trống; không có thì ống dừng ở trần như cũ.
static func _chimney(cx: Dictionary, i: int, x: float, zs: float, lo: float, hi: float) -> void:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var iron: Color = ShipBuilder.C_IRON
	var best := Vector2.INF
	# Ưu tiên thẳng trên lò, rồi dịch dần vào giữa tàu (ống ngang sát trần ngắn nhất có thể).
	for f: float in [1.0, 0.82, 0.64, 0.46, 0.34, 0.26]:
		for dz: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1]:
			var c := Vector2(x * f, zs + dz)
			if absf(c.x) < 1.0 or not _deck_free(cx, c.x, c.y, 0.25):
				continue
			var ok := true
			for j in range(1, i):
				if absf(c.x) > ShipLayout.hold_half_width(p, c.y, j) - 2.6 or not _clear(cx, j, c.x, c.y, 0.2, false, false, LANE):
					ok = false
			if ok:
				best = c
				break
		if best != Vector2.INF:
			break
	if best == Vector2.INF:
		return
	var yj := hi - 0.2
	if not best.is_equal_approx(Vector2(x, zs)):
		# Ống khói ngang sát trần nối tới chỗ đi lên.
		g.cyl(Vector3(x, yj, zs), Vector3(best.x, yj, best.y), 0.11, 0.11, iron, 8)
		g.cyl(Vector3(x, yj - 0.13, zs), Vector3(x, yj + 0.13, zs), 0.14, 0.14, iron, 8, true)
		g.cyl(Vector3(best.x, yj - 0.13, best.y), Vector3(best.x, hi, best.y), 0.12, 0.12, iron, 8, true)
	var top_in := float(p.F)
	if i > 1:
		g.cyl(Vector3(best.x, hi - 0.05, best.y), Vector3(best.x, top_in, best.y), 0.11, 0.11, iron, 8)
		for j2 in range(1, i):
			cx.out.obstacles_hold.append({"level": j2, "x": best.x, "z": best.y, "r": 0.14})
	# Trên boong: ống đứng, đai đồng, mũ chụp quay về đuôi (charlie noble).
	var d: ShipBuilder.Geo = cx.det
	var yd := ShipLayout.floor_y(p, best.x, best.y)
	var b3 := Vector3(best.x, yd, best.y)
	d.cyl(Vector3(best.x, top_in - 0.05, best.y), b3 + Vector3(0, 1.25, 0), 0.13, 0.12, iron, 8, false, true)
	d.box(b3 + Vector3(0, 0.06, 0), Vector3(0.42, 0.12, 0.42), (cx.col.wale as Color))
	d.cyl(b3 + Vector3(0, 0.9, 0), b3 + Vector3(0, 0.98, 0), 0.135, 0.135, ShipBuilder.C_BRASS, 8)
	d.cyl(b3 + Vector3(0, 1.32, -0.05), b3 + Vector3(0, 1.32, 0.3), 0.17, 0.2, iron, 8, true)
	d.cyl(b3 + Vector3(0, 1.2, 0), b3 + Vector3(0, 1.45, 0), 0.14, 0.14, iron, 8, true)
	cx.out.obstacles_deck.append({"x": best.x, "z": best.y, "r": 0.5})
	cx.out.footprints.append({"n": "ong_khoi", "l": 0, "lo": b3 + Vector3(-0.21, 0, -0.21), "hi": b3 + Vector3(0.21, 1.45, 0.3)})
	cx.out["galley_funnel"] = b3


## Chỗ trên boong chính còn trống cho ống khói: giữa boong (không trên bậc lầu lái / boong mũi), xa miệng hầm,
## xa vật cản boong; pháo boong thì chừa cả chỗ tổ pháo đứng phía trong.
static func _deck_free(cx: Dictionary, x: float, z: float, r: float) -> bool:
	var p: Dictionary = cx.p
	var L: float = p.L
	var t := ShipLayout.t_of(p, z)
	var t0 := 0.12
	if float(p.fe) > 0.0:
		t0 = float(p.fe) + ShipLayout.fore_stair_len(p) / L + 0.02
	var t1: float = float(p.qs) - ShipLayout.stair_len(p) / L - 0.02
	if t < t0 or t > t1:
		return false
	if absf(x) + r > ShipLayout.deck_half_width(p, z) - 0.35:
		return false
	var s0: Dictionary = ShipLayout.stairs(p)[0]
	if x + r > float(s0.x0) - 0.6 and x - r < float(s0.x1) + 0.6 \
			and z + r > minf(s0.z_top, s0.z_bot) - 1.6 and z - r < maxf(s0.z_top, s0.z_bot) + 0.7:
		return false
	for o: Dictionary in cx.out.obstacles_deck:
		var ox := float(o.get("x", 0.0))
		var oz := float(o.z)
		var orr := float(o.r)
		if Vector2(x - ox, z - oz).length() < r + orr + 0.4:
			return false
		if absf(ox) > 1.5 and absf(orr - 0.55) < 0.01:
			# Tổ pháo boong đứng ở phía trong khẩu (~1 m) và đi lại dọc mạn.
			if Vector2(x - (ox - signf(ox) * 1.05), z - oz).length() < r + 1.0:
				return false
	for mz: float in p.get("mast_z", []):
		if Vector2(x, z - mz).length() < r + 1.6:
			return false
	return true


# =====================================================================
# Tời neo xuyên tầng, máy bơm xích sau cột chính
# =====================================================================

static func _main_mast(cx: Dictionary) -> Dictionary:
	var masts: Array = cx.masts
	return masts[mini(1, masts.size() - 1)]


## Tời neo đứng (capstan) dưới boong: trụ tời xuyên trần lên tầng trên; tàu từ ba tầng là tời kép, thêm
## trống tời ở tầng 2 trên cùng trục (thuỷ thủ đẩy cả hai tầng khi kéo neo). Đặt ở chỗ thoáng gần cột chính,
## đứng riêng một mình cho người đi vòng quanh (thuỷ thủ chỉ trượt quanh vật tròn, kẹt nếu có hốc).
static func _capstan(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var n: int = p.n
	if float(p.L) < 21.0 or n < 2:
		return
	var g: ShipBuilder.Geo = cx.hold_det
	var sc: float = cx.sc
	var mm := _main_mast(cx)
	var mz: float = mm.z
	var mr: float = mm.r
	var rr := 0.42 * sc + 0.08
	var top := mini(n, 2 if n >= 3 else 1)
	var cz := INF
	for k in 8:
		var cand: float = mz - mr - rr - 1.9 - k * 0.45 if k % 2 == 0 else mz + mr + rr + 3.6 + (k - 1) * 0.45
		var ok := true
		for lv in range(1, top + 1):
			if not _clear(cx, lv, 0.0, cand, rr, true, false, LANE):
				ok = false
		if ok:
			cz = cand
			break
	if cz == INF:
		return
	var wood: Color = cx.col.mast
	var dark: Color = cx.col.wale
	for lv in range(1, top + 1):
		var lo := ShipLayout.level_y(p, lv)
		var hi := ShipBuilder._ceil_y(p, lv)
		var c := Vector3(0, lo, cz)
		g.cyl(c, Vector3(0, hi, cz), 0.15 * sc, 0.15 * sc, wood.darkened(0.1), 10)
		g.cyl(c, c + Vector3(0, 0.09, 0), 0.42 * sc, 0.40 * sc, dark, 12, true)
		g.cyl(c + Vector3(0, 0.09, 0), c + Vector3(0, 0.82, 0), 0.27 * sc, 0.2 * sc, wood, 10)
		for k in 8:
			var a := TAU * k / 8.0
			var dd := Vector3(cos(a), 0, sin(a))
			_bar(g, c + Vector3(0, 0.1, 0) + dd * 0.3 * sc, c + Vector3(0, 0.8, 0) + dd * 0.22 * sc, 0.06, dark)
		g.cyl(c + Vector3(0, 0.82, 0), c + Vector3(0, 1.04, 0), 0.38 * sc, 0.38 * sc, wood, 12, true)
		g.cyl(c + Vector3(0, 0.95, 0), c + Vector3(0, 0.99, 0), 0.39 * sc, 0.39 * sc, ShipBuilder.C_IRON, 12)
		for k2 in 10:
			var a2 := TAU * (k2 + 0.5) / 10.0
			g.box(c + Vector3(cos(a2) * 0.38 * sc, 0.91, sin(a2) * 0.38 * sc), Vector3(0.05, 0.07, 0.05), ShipBuilder.C_DARK, Basis(Vector3.UP, -a2))
		# Lẫy hãm (pawl) trên sàn
		for sx: float in [1.0, -1.0]:
			_bar(g, c + Vector3(0.38 * sc * sx, 0.04, 0.08), c + Vector3(0.42 * sc * sx, 0.04, -0.2), 0.05, ShipBuilder.C_IRON)
		# Đòn tời gác dưới xà phía trên (lúc không dùng; cao quá đầu)
		for k3 in 3:
			g.box(Vector3(-0.25 + k3 * 0.25, hi - 0.25, cz), Vector3(0.08, 0.08, 2.2 * sc), wood.lightened(0.08))
		cx.out.obstacles_hold.append({"level": lv, "x": 0.0, "z": cz, "r": rr})
	cx.out["hold_capstan"] = Vector2(0.0, cz)


## Hai máy bơm xích sau cột chính ở tầng pháo dưới cùng (không có thì tầng 1), ống bơm đi xuống tới đáy tàu.
## Hai máy đứng tách hai bên lối giữa, mỗi máy một tay quay riêng: vật cản tròn đứng riêng, người đi vòng được
## (khối liền nhau thì thuỷ thủ đi thẳng vào giữa sẽ kẹt).
static func _pumps(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var n: int = p.n
	if n < 2:
		return
	var g: ShipBuilder.Geo = cx.hold_det
	var mm := _main_mast(cx)
	var mr: float = mm.r
	var xp := 1.5
	var pl := 1
	var lvls := ShipBuilder._gun_levels(cx)
	if not lvls.is_empty():
		pl = int(lvls.max())
	var zp := INF
	for k in 6:
		var cand: float = float(mm.z) + mr + 0.6 + k * 0.4
		var ok := true
		for sx: float in [1.0, -1.0]:
			if not _clear(cx, pl, xp * sx, cand, 0.35, true, false, LANE):
				ok = false
		if ok:
			zp = cand
			break
	if zp == INF:
		return
	var lo := ShipLayout.level_y(p, pl)
	var wood: Color = cx.col.mast
	var iron: Color = ShipBuilder.C_IRON
	# Ống bơm xuống các tầng dưới: chỉ đi tiếp khi cả cặp ống ở tầng đó đều có chỗ.
	var deep := pl
	for lv in range(pl + 1, n + 1):
		if not (_clear(cx, lv, xp, zp, 0.18, true, false, LANE) and _clear(cx, lv, -xp, zp, 0.18, true, false, LANE)):
			break
		deep = lv
	for sx2: float in [1.0, -1.0]:
		var c := Vector3(xp * sx2, lo, zp)
		g.box(c + Vector3(0, 0.36, 0), Vector3(0.4, 0.72, 0.46), wood.darkened(0.12))
		g.box(c + Vector3(0, 0.74, 0), Vector3(0.46, 0.05, 0.52), wood.darkened(0.3))
		for dy: float in [0.15, 0.55]:
			g.box(c + Vector3(0, dy, 0), Vector3(0.42, 0.04, 0.48), iron)
		# Máng xả nước (ngắn, chĩa về đuôi, nằm trong vật cản)
		_bar(g, c + Vector3(0, 0.66, 0.2), c + Vector3(0, 0.6, 0.42), 0.1, wood.darkened(0.25))
		g.box(c + Vector3(0, 0.86, 0), Vector3(0.12, 0.24, 0.16), iron)
		# Tay quay hai đầu trục
		var crank := c + Vector3(0.3 * sx2, 0.96, 0)
		g.cyl(c + Vector3(0, 0.96, 0), crank, 0.035, 0.035, iron, 6)
		_bar(g, crank, crank + Vector3(0, -0.28, 0.05), 0.05, iron)
		g.cyl(crank + Vector3(0, -0.28, -0.25), crank + Vector3(0, -0.28, 0.25), 0.035, 0.035, wood.lightened(0.15), 6, true)
		for lv in range(pl + 1, deep + 1):
			var l2 := ShipLayout.level_y(p, lv)
			g.cyl(Vector3(xp * sx2, l2, zp), Vector3(xp * sx2, ShipBuilder._ceil_y(p, lv), zp), 0.12, 0.12, wood.darkened(0.2), 8)
			for k in 3:
				var yy := l2 + 0.4 + k * 0.8
				g.cyl(Vector3(xp * sx2, yy, zp), Vector3(xp * sx2, yy + 0.04, zp), 0.13, 0.13, iron, 8)
			cx.out.obstacles_hold.append({"level": lv, "x": xp * sx2, "z": zp, "r": 0.18})
		cx.out.obstacles_hold.append({"level": pl, "x": xp * sx2, "z": zp, "r": 0.35})


# =====================================================================
# Hầm hàng: thùng nước / thùng rượu nằm xếp tầng có chèn, cuộn cáp neo
# =====================================================================

static func _stowage(cx: Dictionary, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var i: int = r.level
	var lo := ShipLayout.level_y(p, i)
	var unit := 0
	var z: float = float(r.z0) + 0.9
	while z < float(r.z1) - 0.9:
		var hw := minf(ShipLayout.hold_half_width(p, z - 0.5, i), ShipLayout.hold_half_width(p, z + 0.5, i))
		for sx: float in [1.0, -1.0]:
			for x_out: float in [hw - 0.4, hw - 1.75]:
				var x_in := x_out - 0.66
				if x_in < 1.25:
					continue
				if not (_clear(cx, i, x_out * sx, z, 0.42, false, true) and _clear(cx, i, x_in * sx, z, 0.42)):
					continue
				var col := C_OAK if unit % 3 != 2 else C_RUM
				_cask(g, Vector3(x_out * sx, lo + 0.33, z), col)
				_cask(g, Vector3(x_in * sx, lo + 0.33, z), col)
				var top_c := Vector3((x_out + x_in) * 0.5 * sx, lo + 0.33 + 0.57, z)
				_cask(g, top_c, C_RUM if unit % 2 == 0 else col)
				if unit % 2 == 0:
					# Thùng rượu: vòng sơn đỏ đánh dấu.
					g.cyl(top_c - Vector3(0, 0, 0.47), top_c - Vector3(0, 0, 0.44), 0.25, 0.25, C_RED, 10)
				# Nêm chèn hai bên chân mỗi thùng dưới
				for xc: float in [x_out, x_in]:
					for dz: float in [0.3, -0.3]:
						for dx: float in [0.27, -0.27]:
							g.box(Vector3((xc + dx) * sx, lo + 0.06, z + dz), Vector3(0.1, 0.12, 0.16), C_BENCH.darkened(0.3), Basis(Vector3.BACK, 0.6 * signf(dx) * sx))
				cx.out.obstacles_hold.append({"level": i, "x": x_out * sx, "z": z, "r": 0.42})
				cx.out.obstacles_hold.append({"level": i, "x": x_in * sx, "z": z, "r": 0.42})
				unit += 1
		z += 1.05


## Tầng cáp: hai cuộn cáp neo to ở tầng dưới cùng (tàu từ hai tầng).
static func _cable_tier(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var n: int = p.n
	if n < 2:
		return
	var g: ShipBuilder.Geo = cx.hold_det
	var lo := ShipLayout.level_y(p, n)
	var lr := ShipLayout.level_range(p, n)
	var made := 0
	var z := lr.x + 1.4
	while z < lr.y - 1.4 and made < 2:
		var hw := ShipLayout.hold_half_width(p, z, n)
		var cr := clampf(hw * 0.22, 0.45, 0.8)
		for sx: float in [1.0, -1.0]:
			var x := (hw - cr - 0.05) * sx
			if made >= 2 or absf(x) < cr + 1.0 or not _clear(cx, n, x, z, cr + 0.05, false, true):
				continue
			var tar: Color = ShipBuilder.C_ROPE.darkened(0.35)
			for k in 5:
				g.ring(Vector3(x, lo + 0.06 + k * 0.1, z), Vector3.RIGHT, Vector3.BACK, cr - (k % 2) * 0.08, 0.06, tar, 14)
			for k2 in 2:
				g.ring(Vector3(x, lo + 0.06 + k2 * 0.1, z), Vector3.RIGHT, Vector3.BACK, cr * 0.55, 0.06, tar, 10)
			cx.out.obstacles_hold.append({"level": n, "x": x, "z": z, "r": cr + 0.05})
			made += 1
		z += 1.2
