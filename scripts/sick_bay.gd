class_name SickBay
extends RefCounted
## Khu trạm xá + phòng thuyền phó của tàu lớn (AE3): nửa đuôi tầng 1 (dưới phòng thuyền trưởng) chia đôi.
## Vách khoang -> khoảng đệm -> vách trước có hai cửa -> vách dọc ở x = 0: bên phải trạm xá, bên trái phó.
## Vị trí lấy từ ShipLayout.sick_bay; giường do Infirmary xếp trước. Vách và đồ đều ghi footprint (vật đặc).

const DOOR_H := 2.2
const WALL_T := 0.1


static func build(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var bay := ShipLayout.sick_bay(p)
	var i: int = bay.level
	var z0: float = bay.z0
	var z1: float = bay.z1
	var lo := ShipLayout.level_y(p, i)
	var hi := ShipBuilder._ceil_y(p, i)
	_walls(cx, i, z0, z1, lo, hi)
	_stern_windows(cx, z1, lo)
	_infirmary(cx, i, z0, z1, lo, hi)
	_mate_room(cx, i, z0, z1, lo, hi)
	for at: Array in [[0.0, z0 - 1.0], [2.6, z0 + 2.4], [2.6, z1 - 2.6], [-2.4, lerpf(z0, z1, 0.45)]]:
		ShipBuilder._lantern(cx, Vector3(at[0], hi - 0.36, at[1]), hi, Color(1.0, 0.76, 0.48), 2.4)


## Vật đặc hình hộp: tâm c, cỡ s. Vừa vẽ vừa ghi footprint (người đi và xác chết không xuyên qua).
static func _solid(cx: Dictionary, i: int, nm: String, c: Vector3, s: Vector3, col: Color) -> void:
	(cx.hold_det as ShipBuilder.Geo).box(c, s, col)
	ShipBuilder._foot(cx, nm, i, c - s * 0.5, c + s * 0.5)


static func _walls(cx: Dictionary, i: int, z0: float, z1: float, lo: float, hi: float) -> void:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var wood: Color = ShipBuilder.C_INNER.lightened(0.06)
	var trim: Color = (cx.col as Dictionary).wale
	var dx := ShipLayout.BAY_DOOR_X
	var dh := ShipLayout.BAY_DOOR_HW
	var t := ShipLayout.t_of(p, z0)
	var ys := ShipBuilder._lining_rows(p, t, lo, hi)
	# Vách trước: hai mảng ngoài bám theo vỏ tàu, một mảng giữa hai cửa, phần trên khung cửa.
	for r in ys.size() - 1:
		var a := ShipBuilder._lining_x(p, t, ys[r])
		var b := ShipBuilder._lining_x(p, t, ys[r + 1])
		for sx: float in [1.0, -1.0]:
			var e := (dx + dh) * sx
			g.quad(Vector3(e, ys[r], z0), Vector3(a * sx, ys[r], z0), Vector3(b * sx, ys[r + 1], z0), Vector3(e, ys[r + 1], z0), wood)
	var wide := ShipBuilder._lining_x(p, t, lo + 0.9)
	var outer := dx + dh
	for sx2: float in [1.0, -1.0]:
		ShipBuilder._foot(cx, "vach_yte_ngoai", i, Vector3(outer * sx2, lo, z0 - WALL_T * 0.5), Vector3(wide * sx2, hi, z0 + WALL_T * 0.5))
	_solid(cx, i, "vach_yte_giua", Vector3(0, (lo + hi) * 0.5, z0), Vector3((dx - dh) * 2.0, hi - lo, WALL_T), wood)
	for side: float in [1.0, -1.0]:
		g.box(Vector3(dx * side, (lo + DOOR_H + hi) * 0.5, z0), Vector3(dh * 2.0, hi - lo - DOOR_H, WALL_T), wood)
		g.box(Vector3(dx * side, lo + DOOR_H, z0), Vector3(dh * 2.0 + 0.16, 0.12, WALL_T + 0.08), trim)
		for jx: float in [-1.0, 1.0]:
			g.box(Vector3(dx * side + (dh + 0.04) * jx, lo + DOOR_H * 0.5, z0), Vector3(0.09, DOOR_H, WALL_T + 0.08), trim)
	# Vách dọc ngăn hai phòng, nẹp ngang tầm hông và sát trần.
	_solid(cx, i, "vach_yte_doc", Vector3(0, (lo + hi) * 0.5, (z0 + z1) * 0.5), Vector3(WALL_T, hi - lo, z1 - z0), wood.darkened(0.05))
	for y: float in [lo + 0.08, lo + 1.0, hi - 0.25]:
		g.box(Vector3(0, y, (z0 + z1) * 0.5), Vector3(WALL_T + 0.04, 0.08, z1 - z0), trim)
	# Biển: chữ thập đỏ trên cửa trạm xá, mỏ neo đồng trên cửa phòng thuyền phó (nhìn từ khoảng đệm).
	var sign_at := Vector3(dx, minf(lo + DOOR_H + 0.3, hi - 0.19), z0 - WALL_T * 0.5 - 0.02)
	g.box(sign_at, Vector3(0.34, 0.34, 0.03), ShipBuilder.C_CLOTH.lightened(0.2))
	var red := Color(0.62, 0.10, 0.08)
	g.box(sign_at + Vector3(0, 0, -0.02), Vector3(0.07, 0.24, 0.012), red)
	g.box(sign_at + Vector3(0, 0, -0.02), Vector3(0.24, 0.07, 0.012), red)
	var pl := Vector3(-dx, sign_at.y, sign_at.z)
	g.box(pl, Vector3(0.46, 0.22, 0.03), trim.darkened(0.2))
	g.box(pl + Vector3(0, 0.0, -0.02), Vector3(0.03, 0.16, 0.012), ShipBuilder.C_BRASS)
	g.box(pl + Vector3(0, -0.05, -0.02), Vector3(0.14, 0.03, 0.012), ShipBuilder.C_BRASS)
	g.box(pl + Vector3(0, 0.05, -0.02), Vector3(0.08, 0.025, 0.012), ShipBuilder.C_BRASS)


static func _stern_windows(cx: Dictionary, z1: float, lo: float) -> void:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var gl: ShipBuilder.Geo = cx.hold_glass
	var wale: Color = (cx.col as Dictionary).wale
	var zc := z1 - 0.04
	var hw := ShipBuilder.half_breadth(p, ShipLayout.t_of(p, zc), lo + 1.4) - 0.3
	for k in 4:
		var x: float = lerpf(-hw * 0.68, hw * 0.68, k / 3.0)
		var w := hw * 1.5 / 4.0 * 0.74
		gl.box(Vector3(x, lo + 1.45, zc - 0.03), Vector3(w, 0.70, 0.03), ShipBuilder.C_SKYLIGHT)
		g.box(Vector3(x, lo + 1.45, zc - 0.05), Vector3(0.04, 0.70, 0.03), wale)
		g.box(Vector3(x, lo + 1.45, zc - 0.05), Vector3(w, 0.04, 0.03), wale)
		g.box(Vector3(x, lo + 1.05, zc - 0.07), Vector3(w + 0.14, 0.06, 0.14), wale)


## Trạm xá: tủ thuốc trên vách trước, bàn mổ cuối phòng, ghế đẩu của thầy thuốc, xô nước.
static func _infirmary(cx: Dictionary, i: int, z0: float, z1: float, lo: float, hi: float) -> void:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var kit: ShipBuilder.Kit = cx.hold_kit
	var wood := Color(0.34, 0.22, 0.12)
	var linen := Color(0.88, 0.86, 0.78)
	var red := Color(0.62, 0.10, 0.08)
	var dark := ShipBuilder.C_IRON
	# Tủ thuốc: sát vách trước, bên phải cửa.
	var x0 := ShipLayout.BAY_DOOR_X + ShipLayout.BAY_DOOR_HW + 0.3
	var x1 := minf(x0 + 1.7, ShipLayout.hold_half_width(p, z0 + 0.4, i) - 0.1)
	if x1 - x0 > 0.7:
		var cxm := (x0 + x1) * 0.5
		var w := x1 - x0
		var zf := z0 + WALL_T * 0.5
		g.box(Vector3(cxm, lo + 0.95, zf + 0.02), Vector3(w, 1.9, 0.04), wood.darkened(0.2))
		for ex: float in [-0.5, 0.5]:
			g.box(Vector3(cxm + ex * w, lo + 0.95, zf + 0.2), Vector3(0.05, 1.9, 0.36), wood)
		g.box(Vector3(cxm, lo + 0.38, zf + 0.2), Vector3(w, 0.76, 0.36), wood)
		for dxk: float in [-0.25, 0.25]:
			g.box(Vector3(cxm + dxk * w, lo + 0.55, zf + 0.39), Vector3(0.1, 0.035, 0.03), ShipBuilder.C_BRASS)
		for shelf: float in [1.15, 1.52, 1.9]:
			g.box(Vector3(cxm, lo + shelf, zf + 0.2), Vector3(w, 0.04, 0.36), wood.lightened(0.14))
		for k in int(w / 0.22):
			var bx := x0 + 0.16 + k * 0.22
			kit.put("bottle", Vector3(bx, lo + 0.77, zf + 0.22), 0.0, 0.3)
			var tint := Color.from_hsv(fmod(0.08 + k * 0.17, 1.0), 0.45, 0.55)
			g.cyl(Vector3(bx, lo + 1.17, zf + 0.2), Vector3(bx, lo + 1.33 - 0.03 * (k % 3), zf + 0.2), 0.06, 0.06, tint, 6, true)
			g.box(Vector3(bx, lo + 1.60, zf + 0.2), Vector3(0.14, 0.12, 0.2), linen.darkened(0.06 * (k % 2)))
		ShipBuilder._foot(cx, "tu_thuoc", i, Vector3(x0 - 0.03, lo, zf), Vector3(x1 + 0.03, lo + 1.92, zf + 0.4))
	# Bàn mổ / bàn thuốc cuối phòng, khăn trắng, dụng cụ.
	var tz := z1 - 0.95
	var tx := clampf(ShipLayout.hold_half_width(p, z1, i) * 0.5, 1.4, 2.6)
	for lx: float in [-0.72, 0.72]:
		for lz: float in [-0.3, 0.3]:
			g.box(Vector3(tx + lx, lo + 0.4, tz + lz), Vector3(0.08, 0.8, 0.08), wood)
	g.box(Vector3(tx, lo + 0.82, tz), Vector3(1.6, 0.06, 0.74), wood.lightened(0.1))
	g.box(Vector3(tx - 0.3, lo + 0.857, tz), Vector3(0.9, 0.014, 0.76), linen)
	g.box(Vector3(tx - 0.3, lo + 0.868, tz + 0.1), Vector3(0.2, 0.008, 0.06), red.darkened(0.2))
	for k2 in 4:
		g.box(Vector3(tx - 0.62 + k2 * 0.11, lo + 0.872, tz - 0.16), Vector3(0.025, 0.012, 0.26 - 0.03 * k2), dark.lightened(0.45))
	g.cyl(Vector3(tx + 0.3, lo + 0.85, tz), Vector3(tx + 0.3, lo + 0.95, tz), 0.14, 0.18, ShipBuilder.C_BRASS, 10, false, false)
	g.box(Vector3(tx + 0.3, lo + 0.89, tz), Vector3(0.24, 0.02, 0.24), Color(0.45, 0.6, 0.7))
	g.box(Vector3(tx + 0.62, lo + 0.93, tz), Vector3(0.24, 0.16, 0.34), wood.darkened(0.15))
	g.box(Vector3(tx + 0.62, lo + 1.015, tz), Vector3(0.05, 0.01, 0.18), red)
	g.box(Vector3(tx + 0.62, lo + 1.015, tz), Vector3(0.14, 0.01, 0.05), red)
	ShipBuilder._foot(cx, "ban_mo", i, Vector3(tx - 0.82, lo, tz - 0.4), Vector3(tx + 0.82, lo + 0.9, tz + 0.4))
	# Ghế đẩu + xô nước cạnh bàn.
	var sx := tx + 1.25
	if sx + 0.25 < ShipLayout.hold_half_width(p, tz, i):
		g.cyl(Vector3(sx, lo + 0.42, tz), Vector3(sx, lo + 0.47, tz), 0.18, 0.18, wood, 8, true)
		g.cyl(Vector3(sx, lo, tz), Vector3(sx, lo + 0.42, tz), 0.05, 0.05, wood.darkened(0.2), 5)
		ShipBuilder._foot(cx, "ghe_thay_thuoc", i, Vector3(sx - 0.18, lo, tz - 0.18), Vector3(sx + 0.18, lo + 0.47, tz + 0.18))


## Phòng thuyền phó: giường sát mạn, rương, bàn hải đồ + ghế, tủ sách tựa vách ngăn, thảm.
static func _mate_room(cx: Dictionary, i: int, z0: float, z1: float, lo: float, hi: float) -> void:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var kit: ShipBuilder.Kit = cx.hold_kit
	var wale: Color = (cx.col as Dictionary).wale
	var wood := Color(0.34, 0.20, 0.12)
	# Giường sát mạn trái.
	var bz := z0 + 2.4
	var bx := -(minf(ShipLayout.hold_half_width(p, bz - 1.0, i), ShipLayout.hold_half_width(p, bz + 1.0, i)) - 0.55)
	_solid(cx, i, "giuong_pho", Vector3(bx, lo + 0.25, bz), Vector3(0.9, 0.5, 2.0), wale)
	g.box(Vector3(bx, lo + 0.54, bz + 0.18), Vector3(0.84, 0.08, 1.5), Color(0.16, 0.24, 0.40))
	g.box(Vector3(bx, lo + 0.56, bz - 0.76), Vector3(0.62, 0.1, 0.34), Color(0.90, 0.88, 0.82))
	kit.put("chest", Vector3(bx, lo, bz + 1.5), PI * 0.5, 0.55)
	# Giường ngủ được (như giường phòng sĩ quan cũ). Bỏ trống thì "bed" = gốc toạ độ, lời nhắc ngủ hiện lung tung.
	cx.out["bed"] = Vector3(bx, lo, bz)
	# Bàn hải đồ giữa phòng phía đuôi, thảm dưới chân.
	var half := ShipLayout.hold_half_width(p, z1 - 2.6, i)
	var tc := Vector3(-clampf(half * 0.5, 1.5, 3.0), lo, z1 - 2.6)
	g.box(tc + Vector3(0, 0.012, 0), Vector3(2.3, 0.012, 2.4), Color(0.42, 0.09, 0.09))
	g.box(tc + Vector3(0, 0.022, 0), Vector3(1.9, 0.012, 2.0), Color(0.55, 0.40, 0.18))
	for lx: float in [-0.55, 0.55]:
		for lz: float in [-0.3, 0.3]:
			g.box(tc + Vector3(lx, 0.38, lz), Vector3(0.07, 0.76, 0.07), wale)
	g.box(tc + Vector3(0, 0.78, 0), Vector3(1.3, 0.07, 0.8), wale.lightened(0.18))
	CabinDecor.chart(g, tc + Vector3(0, 0.821, 0), Basis(Vector3.RIGHT, -PI * 0.5), 0.9, 0.56)
	kit.put("bottle", tc + Vector3(0.48, 0.815, 0.2), 0.0, 0.34)
	ShipBuilder._foot(cx, "ban_pho", i, tc + Vector3(-0.65, 0, -0.4), tc + Vector3(0.65, 0.82, 0.4))
	(cx.out.chart_tables as Array).append({"pos": tc, "r": 0.7, "cabin": false})
	ShipBuilder._chair(g, tc + Vector3(0, 0, 0.75), Vector3(0, 0, -1), wood.lightened(0.1))
	ShipBuilder._foot(cx, "ghe_pho", i, tc + Vector3(-0.23, 0, 0.53), tc + Vector3(0.23, 1.05, 0.97))
	# Tủ sách tựa vách ngăn.
	var sz := lerpf(z0, z1, 0.45)
	var sx := -(WALL_T * 0.5 + 0.2)
	g.box(Vector3(sx + 0.18, lo + 0.9, sz), Vector3(0.04, 1.8, 1.3), wood.darkened(0.2))
	for ez: float in [-0.64, 0.64]:
		g.box(Vector3(sx, lo + 0.9, sz + ez), Vector3(0.4, 1.8, 0.05), wood)
	g.box(Vector3(sx, lo + 1.81, sz), Vector3(0.44, 0.06, 1.36), wale)
	for shelf in 4:
		var y := lo + 0.12 + shelf * 0.45
		g.box(Vector3(sx, y, sz), Vector3(0.4, 0.05, 1.26), wood.lightened(0.15))
		if shelf == 3:
			continue
		for bk in 7:
			var bh := 0.30 - 0.03 * (bk % 3)
			var bc := Color.from_hsv(fmod(0.05 + bk * 0.13 + shelf * 0.31, 1.0), 0.55, 0.42)
			g.box(Vector3(sx - 0.02, y + bh * 0.5 + 0.02, sz - 0.47 + bk * 0.155), Vector3(0.24, bh, 0.11), bc)
	ShipBuilder._foot(cx, "tu_sach_pho", i, Vector3(sx - 0.22, lo, sz - 0.68), Vector3(sx + 0.22, lo + 1.84, sz + 0.68))
