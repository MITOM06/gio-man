class_name CabinDecor
extends RefCounted
## Bày biện phòng thuyền trưởng (AC9): hải đồ vẽ thật trên bàn, bản đồ treo vách, chân dung, giá súng, gươm,
## áo khoác mũ ba góc, đồng hồ, mô hình tàu, rèm cửa sổ, ống nhòm, rương. Toàn khối dựng gộp vào mesh khoang.
## Đồ treo vách nằm sát vách (không lấn lối đi); đồ đặt sàn đều có vật cản.

const PAPER := Color(0.86, 0.77, 0.55)
const INK := Color(0.25, 0.16, 0.08)
const SEA := Color(0.62, 0.70, 0.66)
const LAND := Color(0.45, 0.50, 0.24)
const RED := Color(0.62, 0.10, 0.08)


## Tấm hải đồ w x h, vẽ trên mặt phẳng XY của bs (mặt nhìn +Z của bs), gốc ở giữa tấm.
static func chart(g: ShipBuilder.Geo, at: Vector3, bs: Basis, w: float, h: float) -> void:
	var put := func(x: float, y: float, sx: float, sy: float, lift: float, col: Color, turn := 0.0) -> void:
		g.box(at + bs * Vector3(x * w, y * h, lift), Vector3(sx, sy, 0.002), col, bs * Basis(Vector3.BACK, turn))
	put.call(0.0, 0.0, w, h, 0.0, PAPER)
	put.call(0.0, 0.0, w * 0.90, h * 0.86, 0.002, SEA)
	# Đảo: mỗi đảo vài mảng chồng lệch nhau cho ra bờ gồ ghề, có một chấm đỏ là cảng.
	var isles := [Vector3(-0.30, 0.22, 1.0), Vector3(0.08, -0.20, 1.4), Vector3(0.30, 0.20, 0.8), Vector3(-0.14, -0.06, 0.6), Vector3(0.33, -0.26, 0.5), Vector3(-0.34, -0.28, 0.7)]
	for i in isles.size():
		var q: Vector3 = isles[i]
		var r := h * 0.085 * q.z
		for k in 3:
			put.call(q.x + (k - 1) * 0.028 * q.z, q.y + ((k * 7 + i) % 3 - 1) * 0.04 * q.z, r * 1.25, r, 0.004 + k * 0.0004, LAND.darkened(0.08 * ((k + i) % 3)), 0.6 * k + i)
		put.call(q.x, q.y, h * 0.022, h * 0.022, 0.007, RED)
	# Đường đi chấm đứt giữa hai cảng, hoa gió, khung mực.
	for k2 in 9:
		var u := k2 / 8.0
		put.call(lerpf(-0.28, 0.06, u), lerpf(0.18, -0.17, u) + sin(u * PI) * 0.10, h * 0.035, h * 0.012, 0.008, RED, -0.6 + u)
	for a: float in [0.0, PI * 0.5, PI * 0.25, -PI * 0.25]:
		put.call(0.36, 0.02, h * (0.16 if a == 0.0 or a == PI * 0.5 else 0.09), h * 0.012, 0.008, INK, a)
	for sx: float in [-0.455, 0.455]:
		put.call(sx, 0.0, 0.008, h * 0.88, 0.005, INK)
	for sy: float in [-0.44, 0.44]:
		put.call(0.0, sy, w * 0.91, 0.008, 0.005, INK)


static func _framed_chart(g: ShipBuilder.Geo, at: Vector3, bs: Basis, w: float, h: float, wood: Color) -> void:
	g.box(at + bs * Vector3(0, 0, 0.012), Vector3(w + 0.10, h + 0.10, 0.024), wood, bs)
	chart(g, at + bs * Vector3(0, 0, 0.027), bs, w, h)


static func _portrait(g: ShipBuilder.Geo, at: Vector3, bs: Basis, coat: Color) -> void:
	g.box(at + bs * Vector3(0, 0, 0.015), Vector3(0.44, 0.56, 0.03), ShipBuilder.C_BRASS, bs)
	var o := func(x: float, y: float, sx: float, sy: float, lift: float, col: Color) -> void:
		g.box(at + bs * Vector3(x, y, lift), Vector3(sx, sy, 0.004), col, bs)
	o.call(0.0, 0.0, 0.36, 0.48, 0.032, Color(0.14, 0.18, 0.16))
	o.call(0.0, -0.14, 0.26, 0.18, 0.036, coat)
	o.call(0.0, -0.09, 0.05, 0.11, 0.040, Color(0.92, 0.90, 0.84))
	o.call(0.0, 0.04, 0.13, 0.15, 0.040, Color(0.80, 0.60, 0.44))
	o.call(0.0, 0.125, 0.23, 0.045, 0.044, Color(0.08, 0.07, 0.07))
	o.call(0.0, 0.16, 0.13, 0.05, 0.043, Color(0.08, 0.07, 0.07))


## Hai gươm bắt chéo trên khiên gỗ.
static func _sabres(g: ShipBuilder.Geo, at: Vector3, bs: Basis, wood: Color) -> void:
	g.cyl(at, at + bs * Vector3(0, 0, 0.035), 0.17, 0.17, wood, 12, true)
	g.cyl(at + bs * Vector3(0, 0, 0.035), at + bs * Vector3(0, 0, 0.055), 0.06, 0.05, ShipBuilder.C_BRASS, 10, true)
	for side: float in [1.0, -1.0]:
		var rot := bs * Basis(Vector3.BACK, 0.75 * side)
		var lift := 0.062 + 0.012 * side
		g.box(at + rot * Vector3(0, 0.08, lift), Vector3(0.04, 0.56, 0.008), Color(0.78, 0.80, 0.84), rot)
		g.box(at + rot * Vector3(0, -0.22, lift), Vector3(0.14, 0.025, 0.018), ShipBuilder.C_BRASS, rot)
		g.box(at + rot * Vector3(0, -0.29, lift), Vector3(0.035, 0.12, 0.025), Color(0.16, 0.10, 0.07), rot)


## Phòng thuyền trưởng dưới lầu lái.
static func cabin(cx: Dictionary, lo: float, z0: float, z1: float, ceil_at: Callable) -> void:
	var p: Dictionary = cx.p
	var g: ShipBuilder.Geo = cx.hold_det
	var gl: ShipBuilder.Geo = cx.hold_glass
	var kit: ShipBuilder.Kit = cx.hold_kit
	var lc := z1 - z0
	var fw := Color(0.34, 0.20, 0.12)
	var brass := ShipBuilder.C_BRASS
	var zc := z0 + lc * 0.66

	# Hải đồ vẽ trên bàn, chân nến đồng hai góc, giỏ bản đồ cuộn dưới gầm bàn.
	var flat := Basis(Vector3.RIGHT, -PI * 0.5)
	chart(g, Vector3(-0.1, lo + 0.908, zc), flat, 1.12, 0.76)
	(cx.out.chart_tables as Array).append({"pos": Vector3(0.0, lo, zc), "r": 0.82, "cabin": true})
	for k in 5:
		var at := Vector3(-0.72 + 0.09 * (k % 3), lo + 0.05, zc + 0.46 + 0.07 * (k / 3))
		g.cyl(at, at + Vector3(0.02 * (k - 2), 0.55 + 0.04 * (k % 2), 0.01), 0.03, 0.03, PAPER.darkened(0.04 * k), 6, true)
	g.cyl(Vector3(-0.64, lo, zc + 0.50), Vector3(-0.64, lo + 0.22, zc + 0.50), 0.15, 0.17, fw.lightened(0.1), 10)

	# Vách trước (phẳng, hai bên cửa): bản đồ, chân dung, áo khoác + mũ, đồng hồ, gươm.
	var front := Basis.IDENTITY
	var zf := z0 + 0.03
	var hw := ShipBuilder._lining_x(p, ShipLayout.t_of(p, zf), lo + 1.0)
	var room := hw - 0.6           # bề rộng mảng vách mỗi bên khung cửa
	if room > 0.55:
		var xc := 0.6 + room * 0.5
		var mw := minf(room - 0.2, 1.15)
		_framed_chart(g, Vector3(-xc, lo + 1.35, zf), front, mw, mw * 0.68, fw)
		_sabres(g, Vector3(xc, lo + 1.45, zf), front, fw)
		# Đồng hồ treo cạnh cửa.
		var ck := Vector3(0.78, lo + 1.55, zf)
		if room > 1.1:
			g.cyl(ck, ck + Vector3(0, 0, 0.05), 0.11, 0.11, brass, 14, true)
			g.cyl(ck + Vector3(0, 0, 0.05), ck + Vector3(0, 0, 0.056), 0.085, 0.085, Color(0.92, 0.90, 0.82), 14, true)
			g.box(ck + Vector3(0, 0.025, 0.06), Vector3(0.008, 0.06, 0.003), INK)
			g.box(ck + Vector3(0.02, 0, 0.06), Vector3(0.05, 0.008, 0.003), INK)
			g.box(ck + Vector3(0, -0.2, 0.025), Vector3(0.09, 0.18, 0.05), fw)
		# Móc áo: áo khoác xanh và mũ ba góc của thuyền trưởng.
		if room > 1.5:
			var hk := Vector3(hw - 0.35, lo + 1.62, zf + 0.06)
			g.box(hk + Vector3(0, 0, -0.035), Vector3(0.5, 0.06, 0.05), fw)
			var coat := Color(0.13, 0.17, 0.30)
			g.box(hk + Vector3(-0.11, -0.36, 0.02), Vector3(0.30, 0.62, 0.09), coat)
			g.box(hk + Vector3(-0.11, -0.80, 0.02), Vector3(0.36, 0.30, 0.07), coat.darkened(0.1))
			for b in 4:
				g.box(hk + Vector3(-0.07, -0.18 - 0.13 * b, 0.07), Vector3(0.025, 0.025, 0.01), brass)
			g.box(hk + Vector3(0.15, 0.02, 0.05), Vector3(0.24, 0.035, 0.15), Color(0.09, 0.08, 0.08))
			g.box(hk + Vector3(0.15, 0.07, 0.05), Vector3(0.13, 0.08, 0.11), Color(0.09, 0.08, 0.08))

	# Hai vách mạn khúc trước (trước tủ): chân dung bên trái, giá súng bên phải, rương đi biển ở góc trái.
	var zs := z0 + lc * 0.66 - 0.75
	var wall_x := func(za: float, zb: float, ya: float, yb: float) -> float:
		var x := 99.0
		for z: float in [za, zb]:
			for y: float in [ya, yb]:
				x = minf(x, ShipBuilder._lining_x(p, ShipLayout.t_of(p, z), y))
		return x - 0.09
	if zs - z0 > 1.5:
		var zm := (z0 + 0.3 + zs) * 0.5
		var xp: float = wall_x.call(zm - 0.6, zm + 0.6, lo + 1.1, lo + 1.75)
		for k2 in 2:
			_portrait(g, Vector3(-xp, lo + 1.45, zm - 0.33 + k2 * 0.66), Basis(Vector3.UP, PI * 0.5), RED.darkened(0.2) if k2 == 0 else Color(0.16, 0.24, 0.40))
		var xr: float = wall_x.call(zm - 0.55, zm + 0.55, lo + 0.6, lo + 1.5)
		for y: float in [0.72, 1.3]:
			g.box(Vector3(xr - 0.02, lo + y, zm), Vector3(0.09, 0.07, 1.0), fw)
		for k3 in 4:
			var gz := zm - 0.36 + k3 * 0.24
			g.cyl(Vector3(xr - 0.07, lo + 0.55, gz + 0.02), Vector3(xr - 0.07, lo + 0.95, gz), 0.035, 0.025, fw.lightened(0.25), 6, true)
			g.cyl(Vector3(xr - 0.07, lo + 0.95, gz), Vector3(xr - 0.07, lo + 1.58, gz), 0.016, 0.014, ShipBuilder.C_IRON, 5, true)
	if zs - z0 > 1.0:
		var zk := z0 + 0.5
		var xch := ShipBuilder._lining_x(p, ShipLayout.t_of(p, zk), lo + 0.3) - 0.42
		if xch > 1.0:
			kit.put("chest", Vector3(-xch, lo, zk), PI * 0.5, 0.62)
			ShipBuilder._obst(cx, 0, -xch, zk, 0.42)

	# Vách đuôi: rèm đỏ hai bên hàng cửa sổ, gối trên ghế dài, ống nhòm đặt trên ghế.
	var tb := ShipLayout.t_of(p, z1)
	var bw := ShipBuilder._lining_x(p, tb, lo + 1.2) - 0.12
	var top: float = minf(float(ceil_at.call(z1)) - 0.12, lo + 2.1)
	var velvet := Color(0.48, 0.08, 0.10)
	for side: float in [1.0, -1.0]:
		for f in 3:
			g.box(Vector3((bw - 0.07 - f * 0.085) * side, (top + lo + 0.62) * 0.5, z1 - 0.07 - 0.015 * (f % 2)), Vector3(0.09, top - lo - 0.62, 0.04), velvet.darkened(0.08 * (f % 2)))
		g.box(Vector3((bw - 0.15) * side, lo + 1.15, z1 - 0.095), Vector3(0.28, 0.05, 0.03), brass)
		g.box(Vector3((bw * 0.45) * side, lo + 0.60, z1 - 0.16), Vector3(0.34, 0.20, 0.12), Color(0.20, 0.30, 0.45) if side > 0 else Color(0.62, 0.45, 0.16), Basis(Vector3.RIGHT, 0.25))
	g.box(Vector3(0, top + 0.02, z1 - 0.08), Vector3(bw * 2.0, 0.05, 0.05), brass)
	var tel := Vector3(-0.2, lo + 0.545, z1 - 0.2)
	g.cyl(tel, tel + Vector3(0.24, 0, 0), 0.038, 0.038, fw, 8, true)
	g.cyl(tel + Vector3(0.24, 0, 0), tel + Vector3(0.40, 0, 0), 0.028, 0.028, brass, 8, true)

	# Trên bàn ăn: chân nến ba nhánh, đĩa trái cây, mô hình con tàu trên đế.
	var zd := z0 + lc * 0.40
	var tl := clampf(lc * 0.2, 2.0, 3.4)
	var cn := Vector3(0.0, lo + 0.79, zd - tl * 0.22)
	g.cyl(cn, cn + Vector3(0, 0.03, 0), 0.09, 0.08, brass, 10, true)
	g.cyl(cn, cn + Vector3(0, 0.22, 0), 0.015, 0.015, brass, 6)
	g.box(cn + Vector3(0, 0.18, 0), Vector3(0.26, 0.018, 0.018), brass)
	for ex: float in [-0.12, 0.0, 0.12]:
		var cy := 0.22 if ex == 0.0 else 0.18
		g.cyl(cn + Vector3(ex, cy, 0), cn + Vector3(ex, cy + 0.09, 0), 0.014, 0.014, Color(0.93, 0.90, 0.80), 6, true)
		gl.box(cn + Vector3(ex, cy + 0.115, 0), Vector3(0.018, 0.04, 0.018), ShipBuilder.C_GLASS)
	var md := Vector3(0.05, lo + 0.79, zd + tl * 0.24)
	g.box(md + Vector3(0, 0.02, 0), Vector3(0.14, 0.04, 0.34), fw)
	g.box(md + Vector3(0, 0.10, 0), Vector3(0.11, 0.09, 0.42), fw.lightened(0.2))
	g.box(md + Vector3(0, 0.16, 0.16), Vector3(0.10, 0.05, 0.10), fw.lightened(0.1))
	for mz: float in [-0.12, 0.03, 0.15]:
		g.cyl(md + Vector3(0, 0.14, mz), md + Vector3(0, 0.44 - absf(mz) * 0.5, mz), 0.006, 0.005, fw, 4)
		g.box(md + Vector3(0, 0.30 - absf(mz) * 0.4, mz), Vector3(0.14, 0.13 - absf(mz) * 0.3, 0.008), Color(0.92, 0.88, 0.76))

	# Thảm da cạnh giường.
	var zkb := z1 - 0.8 - 1.35
	var hwk := minf(ShipLayout.cabin_half(p, zkb - 1.0), ShipLayout.cabin_half(p, zkb + 1.0)) + 0.3
	g.box(Vector3(-(hwk - 1.45), lo + 0.012, zkb), Vector3(0.62, 0.012, 1.15), Color(0.42, 0.30, 0.20))
	g.box(Vector3(-(hwk - 1.45), lo + 0.022, zkb), Vector3(0.44, 0.012, 0.95), Color(0.60, 0.46, 0.32))


## Phòng ở đuôi khoang dưới (tàu nhỏ: đây là phòng thuyền trưởng; tàu lớn: phòng sĩ quan).
static func hold_room(cx: Dictionary, i: int, lo: float, z0: float, zt: float, tw: float) -> void:
	var g: ShipBuilder.Geo = cx.hold_det
	var flat := Basis(Vector3.RIGHT, -PI * 0.5)
	chart(g, Vector3(-tw * 0.10, lo + 0.831, zt), flat, tw * 0.62, 0.56)
	(cx.out.chart_tables as Array).append({"pos": Vector3(0.0, lo, zt), "r": maxf(tw * 0.5, 0.5), "cabin": false})
