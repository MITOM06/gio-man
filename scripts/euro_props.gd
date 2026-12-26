class_name EuroProps
extends RefCounted
## AH15 (26/12): công trình kiểu châu Âu / châu Mỹ cho các thị trấn trên lục địa (towns.gd), thay cho lớp công trình
## cũ. Mỗi nơi một chất riêng: Phố Kim Sa gạch đỏ viền đá (toà thị chính có hàng cột và tháp đồng hồ, nhà chợ khung
## gỗ), Vọng Hải đá xám (tháp chuông chóp nhọn), Ruộng Muối nhà nguyện dân chài quét vôi, Lò Gốm lò gạch hình chai và
## nhà phường hội khung gỗ, Đồi Nho nhà thờ dòng tu tường trắng có tháp chuông vòm, dãy hiên cuốn và vườn nho.
## Dùng chung đồ nghề của town_props.gd (Geo, lathe, platform, column...), gộp vào GeoKit.Batch của thị trấn.

const URN := [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.12, 0.16), Vector2(0.24, 0.42), Vector2(0.18, 0.62), Vector2(0.05, 0.72), Vector2(0.0, 0.98)]
const FINIAL := [Vector2(0.0, 0.0), Vector2(0.1, 0.02), Vector2(0.06, 0.14), Vector2(0.13, 0.3), Vector2(0.04, 0.46), Vector2(0.0, 0.7)]
const BALL := [Vector2(0, 0), Vector2(0.18, 0.0), Vector2(0.18, 0.0), Vector2(0.12, 0.12), Vector2(0.38, 0.45), Vector2(0.4, 0.62), Vector2(0.3, 0.9), Vector2(0.0, 1.02)]


static func mat(kind: String) -> Material:
	match kind:
		"sandstone":
			return GeoKit.mat("plaster", Color(0.90, 0.80, 0.62))
		"whitewash":
			return GeoKit.mat("plaster", Color(1.16, 1.13, 1.06))
		"slate":
			return GeoKit.mat("roof_tile", Color(0.36, 0.50, 0.66), 1.0, 2.0, true)
		"copper":
			return GeoKit.flat("ah_copper", Color(0.30, 0.47, 0.40), 0.55, 0.25)
		"brick_soot":
			return GeoKit.mat("brick", Color(0.30, 0.26, 0.24))
		"shutter":
			return GeoKit.mat("wood_planks", Color(0.26, 0.44, 0.40))
		"door_blue":
			return GeoKit.mat("wood_planks", Color(0.22, 0.42, 0.66))
		"grape":
			return GeoKit.flat("ah_grape", Color(0.20, 0.06, 0.20), 0.35)
		"orange":
			return GeoKit.flat("ah_orange", Color(0.92, 0.46, 0.08), 0.6)
	return TownProps.mat(kind)


# ---------- Khung toạ độ cục bộ ----------

## Đặt khối theo khung (gốc o, xoay yaw) của một công trình: +X ngang mặt tiền, +Z ra phía trước.
class K:
	var I: Island
	var b: GeoKit.Batch
	var o: Vector3
	var bs: Basis
	var yaw: float

	func _init(isl: Island, bt: GeoKit.Batch, origin: Vector3, y: float) -> void:
		I = isl
		b = bt
		o = origin
		yaw = y
		bs = Basis(Vector3.UP, y)

	## Cùng gốc, xoay thêm q phần tư vòng (làm bốn mặt của một toà vuông).
	func side(q: int) -> K:
		return K.new(I, b, o, yaw + q * PI * 0.5)

	func at(p: Vector3) -> K:
		return K.new(I, b, o + bs * p, yaw)

	func p(x: float, y: float, z: float) -> Vector3:
		return o + bs * Vector3(x, y, z)

	func box(m: Material, size: Vector3, c: Vector3, bevel := 0.0, extra := Basis()) -> void:
		b.box(m, size, Transform3D(bs * extra, o + bs * c), bevel)

	func solid(m: Material, size: Vector3, c: Vector3, bevel := 0.04) -> void:
		box(m, size, c, bevel)
		col(size, c)

	func col(size: Vector3, c: Vector3) -> void:
		I._collide_box(o + bs * c, size, yaw)

	func col_cyl(c: Vector3, r: float, h: float) -> void:
		I._collide_cyl(o + bs * c, r, h)

	func cyl(m: Material, a: Vector3, c: Vector3, r0: float, r1: float, seg := 10, caps := true) -> void:
		b.cyl(m, o + bs * a, o + bs * c, r0, r1, seg, caps)

	func beam(m: Material, a: Vector3, c: Vector3, w: float, h: float, bevel := 0.0) -> void:
		b.beam(m, o + bs * a, o + bs * c, w, h, bevel)

	func lathe(m: Material, key: String, prof: Array, seg: int, c: Vector3, s := 1.0, turn := 0.0) -> void:
		TownProps.put(b, m, TownProps.lathe(key, prof, seg), Transform3D((bs * Basis(Vector3.UP, turn)).scaled(Vector3.ONE * s), o + bs * c))

	func bell(c: Vector3, s: float) -> void:
		TownProps.put(b, TownProps.mat("bronze"), TownProps.bell_arrays(), Transform3D(bs.scaled(Vector3.ONE * s), o + bs * c))

	func put(m: Material, g: TownProps.Geo) -> void:
		TownProps.put(b, m, g.arr(), Transform3D(bs, o))


# ---------- Hình cơ sở ----------

## Tứ giác phẳng, pháp tuyến theo phía `hint`; uv theo mét * 0,5 dọc a->b và a->d.
static func fq(g: TownProps.Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3) -> void:
	var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-9:
		n = (c - b).cross(d - b)
	if n.length_squared() < 1e-9:
		return
	n = n.normalized()
	if n.dot(hint) < 0.0:
		n = -n
	var u := (b - a).normalized()
	var v := n.cross(u)
	var uv := func(q: Vector3) -> Vector2: return Vector2((q - a).dot(u), absf((q - a).dot(v))) * 0.5
	g.quad(a, b, c, d, n, n, n, n, uv.call(a), uv.call(b), uv.call(c), uv.call(d))


## Mảng tường phía trên một vòm cuốn: từ chân vòm y0 tới y1, giữa x0..x1 (vòm rộng đúng x1 - x0), dày z0..z1.
static func arch_wall(g: TownProps.Geo, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, seg := 8) -> void:
	var xc := (x0 + x1) * 0.5
	var r := (x1 - x0) * 0.5
	for i in seg:
		var a0 := PI - PI * i / seg
		var a1 := PI - PI * (i + 1) / seg
		var p0 := Vector2(xc + cos(a0) * r, y0 + sin(a0) * r)
		var p1 := Vector2(xc + cos(a1) * r, y0 + sin(a1) * r)
		for e: Array in [[z1, Vector3(0, 0, 1)], [z0, Vector3(0, 0, -1)]]:
			var z: float = e[0]
			fq(g, Vector3(p0.x, p0.y, z), Vector3(p1.x, p1.y, z), Vector3(p1.x, y1, z), Vector3(p0.x, y1, z), e[1])
		var am := (a0 + a1) * 0.5
		fq(g, Vector3(p0.x, p0.y, z0), Vector3(p1.x, p1.y, z0), Vector3(p1.x, p1.y, z1), Vector3(p0.x, p0.y, z1), Vector3(-cos(am), -sin(am), 0))
	fq(g, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.UP)


## Tường đầu hồi / mặt tiền uốn lượn: top = các điểm (x, y) từ trái qua phải, chân ở y0, dày z0..z1.
static func silhouette(g: TownProps.Geo, top: Array, y0: float, z0: float, z1: float) -> void:
	for i in top.size() - 1:
		var a: Vector2 = top[i]
		var b: Vector2 = top[i + 1]
		if b.x - a.x > 0.001:
			fq(g, Vector3(a.x, y0, z1), Vector3(b.x, y0, z1), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1), Vector3(0, 0, 1))
			fq(g, Vector3(a.x, y0, z0), Vector3(b.x, y0, z0), Vector3(b.x, b.y, z0), Vector3(a.x, a.y, z0), Vector3(0, 0, -1))
		var e := b - a
		fq(g, Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1), Vector3(-e.y, e.x, 0))
	for s: Array in [[top[0], -1.0], [top[top.size() - 1], 1.0]]:
		var q: Vector2 = s[0]
		fq(g, Vector3(q.x, y0, z0), Vector3(q.x, y0, z1), Vector3(q.x, q.y, z1), Vector3(q.x, q.y, z0), Vector3(float(s[1]), 0, 0))


## Khối chóp cụt n cạnh mặt phẳng (tháp nhọn, lầu chuông tám cạnh). r = khoảng cách tâm tới mặt bên.
static func frustum(g: TownProps.Geo, n: int, r0: float, r1: float, y0: float, y1: float, turn := 0.0) -> void:
	var k := 1.0 / cos(PI / n)
	for i in n:
		var a0 := turn + TAU * (i - 0.5) / n
		var a1 := turn + TAU * (i + 0.5) / n
		var d0 := Vector3(sin(a0), 0, cos(a0)) * k
		var d1 := Vector3(sin(a1), 0, cos(a1)) * k
		fq(g, d0 * r0 + Vector3(0, y0, 0), d1 * r0 + Vector3(0, y0, 0), d1 * r1 + Vector3(0, y1, 0), d0 * r1 + Vector3(0, y1, 0), d0 + d1 + Vector3(0, 0.01, 0))


## Mái hai dốc thẳng: nóc theo trục Z cục bộ. W, L tính tới mép mái; origin = tâm, cao độ mép mái.
## Mặt ngói + mặt dưới gỗ + diềm đầu hồi; va chạm lăng trụ.
static func gable(I: Island, bt: GeoKit.Batch, m: Material, origin: Vector3, yaw: float, W: float, L: float, rise: float, collide := true, ridge: Material = null) -> void:
	var hw := W * 0.5
	var hl := L * 0.5
	var th := 0.18
	var xf := Transform3D(Basis(Vector3.UP, yaw), origin)
	var top := TownProps.Geo.new()
	var wood := TownProps.Geo.new()
	for s: float in [-1.0, 1.0]:
		var nn := Vector3(s * rise, hw, 0).normalized()
		var up := nn * th
		var e0 := Vector3(s * hw, 0, -hl)
		var e1 := Vector3(s * hw, 0, hl)
		var r0 := Vector3(0, rise, -hl)
		var r1 := Vector3(0, rise, hl)
		fq(top, e0 + up, e1 + up, r1 + up, r0 + up, nn)
		fq(wood, e0, e1, r1, r0, -nn)
		fq(top, e0, e1, e1 + up, e0 + up, Vector3(s, -0.3, 0))
		for z: float in [-1.0, 1.0]:
			var a := Vector3(s * hw, 0, z * hl)
			var b := Vector3(0, rise, z * hl)
			fq(wood, a - Vector3(0, 0.12, 0), b - Vector3(0, 0.12, 0), b + up, a + up, Vector3(0, 0, z))
	TownProps.put(bt, m, top.arr(), xf)
	TownProps.put(bt, mat("wood_dark"), wood.arr(), xf)
	bt.box(ridge if ridge != null else mat("ridge"), Vector3(0.34, 0.2, L + 0.06), Transform3D(xf.basis, origin + Vector3(0, rise + th * 0.95, 0)), 0.06)
	if collide:
		var cs := ConvexPolygonShape3D.new()
		cs.points = PackedVector3Array([Vector3(-hw, -0.1, -hl), Vector3(hw, -0.1, -hl), Vector3(0, rise + th, -hl),
			Vector3(-hw, -0.1, hl), Vector3(hw, -0.1, hl), Vector3(0, rise + th, hl)])
		I._add_shape(cs, xf)


## Tam giác đầu hồi (tường) cho mái hai dốc, tại z.
static func gable_end(g: TownProps.Geo, W: float, y: float, rise: float, z: float) -> void:
	var n := Vector3(0, 0, signf(z))
	g.tri(Vector3(-W * 0.5, y, z), Vector3(W * 0.5, y, z), Vector3(0, y + rise, z), n, n, n)


## Mái bốn dốc thẳng (không cong): W dọc X, D dọc Z là khung tường; over = phần mái chìa ra. Trả về cao độ nóc.
static func hip_roof(I: Island, bt: GeoKit.Batch, origin: Vector3, yaw: float, W: float, D: float, rise: float, over: float, m: Material = null, ridge: Material = null) -> float:
	if W > D:
		var t := W
		W = D
		D = t
		yaw += PI * 0.5
	if m == null:
		m = mat("roof_tile")
	if ridge == null:
		ridge = mat("ridge")
	var hw := W * 0.5 + over
	var hd := D * 0.5 + over
	var r := hd - hw
	var xf := Transform3D(Basis(Vector3.UP, yaw), origin)
	var top := TownProps.Geo.new()
	var wood := TownProps.Geo.new()
	for s: float in [-1.0, 1.0]:
		fq(top, Vector3(s * hw, 0, -hd), Vector3(s * hw, 0, hd), Vector3(0, rise, r), Vector3(0, rise, -r), Vector3(s * rise, hw, 0))
		var n := Vector3(0, hw, s * rise).normalized()
		var sl := Vector2(hw, rise).length()
		top.tri(Vector3(-hw, 0, s * hd), Vector3(hw, 0, s * hd), Vector3(0, rise, s * r), n, n, n,
			Vector2(0, 0), Vector2(hw, 0), Vector2(hw, sl) * 0.5)
		fq(wood, Vector3(s * hw, 0.02, -hd), Vector3(s * hw, 0.02, hd), Vector3(s * hw, -0.2, hd), Vector3(s * hw, -0.2, -hd), Vector3(s, 0, 0))
		fq(wood, Vector3(-hw, 0.02, s * hd), Vector3(hw, 0.02, s * hd), Vector3(hw, -0.2, s * hd), Vector3(-hw, -0.2, s * hd), Vector3(0, 0, s))
	fq(wood, Vector3(-hw, -0.2, -hd), Vector3(hw, -0.2, -hd), Vector3(hw, -0.2, hd), Vector3(-hw, -0.2, hd), Vector3.DOWN)
	TownProps.put(bt, m, top.arr(), xf)
	TownProps.put(bt, mat("wood_dark"), wood.arr(), xf)
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			bt.beam(ridge, xf * Vector3(sx * hw * 0.99, 0.04, sz * hd * 0.99), xf * Vector3(0, rise + 0.04, sz * r), 0.26, 0.16, 0.05)
	bt.box(ridge, Vector3(0.32, 0.2, r * 2.0 + 0.3), Transform3D(xf.basis, xf * Vector3(0, rise + 0.05, 0)), 0.06)
	var cs := ConvexPolygonShape3D.new()
	cs.points = PackedVector3Array([Vector3(-hw, -0.15, -hd), Vector3(hw, -0.15, -hd), Vector3(-hw, -0.15, hd), Vector3(hw, -0.15, hd),
		Vector3(0, rise, -r), Vector3(0, rise, r)])
	I._add_shape(cs, xf)
	return origin.y + rise


# ---------- Cửa, cửa sổ, đồng hồ, chong chóng gió ----------

## Cửa sổ trên mặt z của khung k: khung đá, kính, nẹp gỗ, bậu; arched = đầu vòm; shutters = hai cánh chớp.
static func window(k: K, x: float, y: float, z: float, w: float, h: float, arched := false, shutters := false, frame: Material = null) -> void:
	var fr := frame if frame != null else mat("sandstone")
	var gl := mat("glass")
	var wd := mat("wood_dark")
	k.box(fr, Vector3(w + 0.3, h + (0.15 if arched else 0.3), 0.12), Vector3(x, y - (0.075 if arched else 0.0), z + 0.03))
	k.box(gl, Vector3(w, h, 0.06), Vector3(x, y, z + 0.075))
	if arched:
		k.cyl(fr, Vector3(x, y + h * 0.5, z - 0.03), Vector3(x, y + h * 0.5, z + 0.09), w * 0.5 + 0.15, w * 0.5 + 0.15, 12)
		k.cyl(gl, Vector3(x, y + h * 0.5, z + 0.045), Vector3(x, y + h * 0.5, z + 0.105), w * 0.5, w * 0.5, 12)
	k.box(wd, Vector3(0.07, h + (w * 0.45 if arched else 0.0), 0.05), Vector3(x, y + (w * 0.225 if arched else 0.0), z + 0.115))
	for f: float in [0.5, 0.0]:
		k.box(wd, Vector3(w, 0.06, 0.05), Vector3(x, y + h * f - (0.0 if arched or f == 0.0 else 0.04), z + 0.115))
	k.box(fr, Vector3(w + 0.5, 0.12, 0.24), Vector3(x, y - h * 0.5 - 0.14, z + 0.1))
	if shutters:
		for s: float in [-1.0, 1.0]:
			k.box(mat("shutter"), Vector3(w * 0.52, h + 0.1, 0.06), Vector3(x + s * (w * 0.78 + 0.12), y, z + 0.05))


## Cửa lớn hai cánh đầu vòm, khung đá có trụ hai bên. y = ngưỡng.
static func arch_door(k: K, x: float, y: float, z: float, w: float, h: float, leaf: Material = null, frame: Material = null) -> void:
	var fr := frame if frame != null else mat("sandstone")
	var lf := leaf if leaf != null else mat("wood_dark")
	var sp := y + h - w * 0.5
	k.box(fr, Vector3(w + 0.6, sp - y, 0.16), Vector3(x, (y + sp) * 0.5, z + 0.04))
	k.cyl(fr, Vector3(x, sp, z - 0.04), Vector3(x, sp, z + 0.12), w * 0.5 + 0.3, w * 0.5 + 0.3, 16)
	k.box(lf, Vector3(w, sp - y, 0.08), Vector3(x, (y + sp) * 0.5, z + 0.1))
	k.cyl(lf, Vector3(x, sp, z + 0.06), Vector3(x, sp, z + 0.14), w * 0.5, w * 0.5, 16)
	k.box(mat("hole"), Vector3(0.04, sp - y + w * 0.45, 0.03), Vector3(x, (y + sp + w * 0.45) * 0.5, z + 0.14))
	for yy: float in [y + 0.55, sp - 0.35]:
		k.box(mat("iron"), Vector3(w - 0.12, 0.09, 0.03), Vector3(x, yy, z + 0.145))
	k.box(fr, Vector3(0.34, 0.5, 0.26), Vector3(x, sp + w * 0.5 + 0.2, z + 0.05))


## Tam giác trán cửa đặt trên cửa sổ / cửa.
static func pediment(k: K, x: float, y: float, z: float, w: float, h: float, m: Material) -> void:
	var g := TownProps.Geo.new()
	silhouette(g, [Vector2(x - w * 0.5, y + 0.1), Vector2(x, y + h), Vector2(x + w * 0.5, y + 0.1)], y, z - 0.02, z + 0.24)
	k.put(m, g)


## Mặt đồng hồ trên mặt z: vành đồng, mặt kem, mười hai vạch, hai kim.
static func clock(k: K, x: float, y: float, z: float, r: float) -> void:
	k.cyl(mat("bronze"), Vector3(x, y, z - 0.02), Vector3(x, y, z + 0.1), r, r, 20)
	k.cyl(mat("glaze_cream"), Vector3(x, y, z + 0.02), Vector3(x, y, z + 0.13), r * 0.88, r * 0.88, 20)
	var dk := mat("iron")
	for i in 12:
		var a := TAU * i / 12.0
		k.box(dk, Vector3(0.06 if i % 3 else 0.1, r * 0.16, 0.02), Vector3(x + sin(a) * r * 0.74, y + cos(a) * r * 0.74, z + 0.14), 0.0, Basis(Vector3.BACK, -a))
	for e: Array in [[-1.05, 0.44, 0.09], [1.05, 0.64, 0.06]]:
		var a2: float = e[0]
		var ln: float = r * float(e[1])
		k.box(dk, Vector3(float(e[2]), ln, 0.02), Vector3(x + sin(a2) * ln * 0.42, y + cos(a2) * ln * 0.42, z + 0.16), 0.0, Basis(Vector3.BACK, -a2))


## Chong chóng gió: cần sắt, chữ thập bốn hướng, mũi tên và hình con thuyền (hoặc gà trống) mạ vàng.
static func vane(k: K, at: Vector3, s := 1.0, ship := true) -> void:
	var ir := mat("iron")
	var au := mat("gold")
	k.cyl(ir, at, at + Vector3(0, 1.9 * s, 0), 0.05 * s, 0.025 * s, 6)
	k.cyl(au, at + Vector3(0, 0.3 * s, 0), at + Vector3(0, 0.46 * s, 0), 0.13 * s, 0.13 * s, 8)
	k.box(ir, Vector3(0.9 * s, 0.04 * s, 0.04 * s), at + Vector3(0, 0.75 * s, 0))
	k.box(ir, Vector3(0.04 * s, 0.04 * s, 0.9 * s), at + Vector3(0, 0.75 * s, 0))
	var c := at + Vector3(0, 1.2 * s, 0)
	k.box(au, Vector3(1.3 * s, 0.05 * s, 0.05 * s), c)
	var g := TownProps.Geo.new()
	var pts: Array
	if ship:
		pts = [[Vector2(-0.45, 0.05), Vector2(0.45, 0.05), Vector2(0.6, 0.24), Vector2(-0.6, 0.24)], [Vector2(-0.4, 0.3), Vector2(-0.02, 0.3), Vector2(-0.06, 0.72), Vector2(-0.36, 0.66)],
			[Vector2(0.06, 0.3), Vector2(0.44, 0.3), Vector2(0.38, 0.8), Vector2(0.06, 0.86)]]
	else:
		pts = [[Vector2(-0.2, 0.1), Vector2(0.22, 0.1), Vector2(0.34, 0.42), Vector2(-0.3, 0.36)], [Vector2(0.18, 0.3), Vector2(0.4, 0.36), Vector2(0.44, 0.74), Vector2(0.28, 0.78)],
			[Vector2(-0.24, 0.24), Vector2(-0.18, 0.44), Vector2(-0.5, 0.86), Vector2(-0.66, 0.5)]]
	for q: Array in pts:
		for sg: float in [-1.0, 1.0]:
			var z := 0.02 * sg
			var v: Array = []
			for e: Vector2 in q:
				v.append(c + Vector3(e.x * s, e.y * s, z))
			fq(g, v[0], v[1], v[2], v[3], Vector3(0, 0, sg))
	k.put(au, g)


## Góc tường xếp đá so le (đá góc): x, z = góc, từ y0 tới y1.
## thick > 0: nhà rỗng bên trong, mỗi viên là hai cánh ôm góc, không dày quá tường để khỏi lòi vào phòng.
static func quoins(k: K, x: float, z: float, y0: float, y1: float, m: Material, thick := 0.0) -> void:
	var n := int((y1 - y0) / 0.5)
	for i in n:
		var a := 0.78 if i % 2 == 0 else 0.5
		var c := 0.5 if i % 2 == 0 else 0.78
		if thick > 0.0:
			var y := y0 + (i + 0.5) * (y1 - y0) / n
			var d := thick + 0.02
			k.box(m, Vector3(a, 0.44, d), Vector3(x - signf(x) * (a * 0.5 - 0.05), y, z - signf(z) * (d * 0.5 - 0.05)))
			k.box(m, Vector3(d, 0.44, c), Vector3(x - signf(x) * (d * 0.5 - 0.05), y, z - signf(z) * (c * 0.5 - 0.05)))
			continue
		k.box(m, Vector3(a, 0.44, c), Vector3(x - signf(x) * (a * 0.5 - 0.05), y0 + (i + 0.5) * (y1 - y0) / n, z - signf(z) * (c * 0.5 - 0.05)))


static func chimney(k: K, x: float, y0: float, y1: float, z: float, s := 0.85) -> void:
	k.box(mat("brick"), Vector3(s, y1 - y0, s), Vector3(x, (y0 + y1) * 0.5, z), 0.02)
	k.box(mat("sandstone"), Vector3(s + 0.22, 0.16, s + 0.22), Vector3(x, y1, z), 0.02)
	for sx: float in [-0.2, 0.2]:
		k.cyl(mat("terracotta"), Vector3(x + sx, y1, z), Vector3(x + sx, y1 + 0.5, z), 0.14, 0.11, 8)


## Lan can đá: hàng con tiện giữa hai tay vịn, từ a tới b (cùng cao độ).
static func balustrade(k: K, a: Vector3, b: Vector3, m: Material, h := 0.9) -> void:
	var L := a.distance_to(b)
	var n := maxi(2, int(L / 0.34))
	for i in n:
		var q := a.lerp(b, (i + 0.5) / n)
		k.cyl(m, q, q + Vector3(0, h - 0.1, 0), 0.085, 0.055, 6, false)
	k.beam(m, a + Vector3(0, h - 0.06, 0), b + Vector3(0, h - 0.06, 0), 0.2, 0.13, 0.02)
	k.beam(m, a + Vector3(0, 0.05, 0), b + Vector3(0, 0.05, 0), 0.2, 0.1)


## Cột đá tròn kiểu cổ điển: đế vuông, thân thuôn, đầu cột vuông. c = chân cột.
static func stone_column(k: K, c: Vector3, h: float, r: float, m: Material) -> void:
	k.box(m, Vector3(r * 2.7, 0.2, r * 2.7), c + Vector3(0, 0.1, 0), 0.02)
	k.cyl(m, c + Vector3(0, 0.2, 0), c + Vector3(0, 0.34, 0), r * 1.22, r * 1.05, 12)
	k.cyl(m, c + Vector3(0, 0.3, 0), c + Vector3(0, h - 0.24, 0), r, r * 0.84, 12, false)
	k.cyl(m, c + Vector3(0, h - 0.36, 0), c + Vector3(0, h - 0.18, 0), r * 0.86, r * 1.2, 12)
	k.box(m, Vector3(r * 2.6, 0.2, r * 2.6), c + Vector3(0, h - 0.1, 0), 0.02)


# ---------- Phố Kim Sa: toà thị chính, nhà chợ, cổng chợ, giếng ----------

## Toà thị chính kiêm nhà hội thương nhân: nền đá có bậc, hàng hiên năm vòm trên cột đá, tầng trên cửa sổ cao có ban
## công, mái ngói bốn dốc với cửa mái và ống khói, tháp đồng hồ giữa nhà có lầu chuông tám cột và vòm đồng.
## W = mặt tiền, D = sâu.
static func town_hall(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, W := 16.0, D := 10.0) -> float:
	I.tag("town_hall")
	var yaw := atan2(face.x, face.y)
	var y := TownProps.ground_max(I, at, yaw, W + 3.0, D + 3.0)
	var ph := 0.75
	var base := Vector3(at.x, y, at.y)
	TownProps.platform(I, bt, base, yaw, W + 3.4, D + 3.4, ph, mat("stone"), W * 0.55)
	var k := K.new(I, bt, base + Vector3(0, ph, 0), yaw)
	var brick := mat("brick")
	var tr := mat("sandstone")
	var gh := 4.2
	var uh := 3.8
	var pd := 2.7
	var hz := D * 0.5
	var zf := hz - pd
	# Tầng trệt lùi vào sau hàng hiên.
	# AF3: tầng trệt rỗng, vào được (scripts/hall_shell.gd): tường gạch ngoài, vữa trong, lỗ cửa và cửa sổ thật.
	var inn := HallShell.inner(Color(0.98, 0.93, 0.80))
	var sw := mat("stone_wall")
	var fops: Array = [HallShell.hole(0.0, 1.9, 0.0, 3.1, true, "door")]
	for x: float in [-6.15, -3.08, 3.08, 6.15]:
		fops.append(HallShell.hole(x, 1.1, 1.1, 3.35))
	HallShell.wall(k, -W * 0.5, W * 0.5, 0.0, gh, zf - HallShell.T, zf, fops, brick, inn, tr, 0.7, sw)
	var bops: Array = []
	for x: float in [-6.15, -3.08, 3.08, 6.15]:
		bops.append(HallShell.hole(x, 1.0, 1.2, 3.3))
	HallShell.wall(k.side(2), -W * 0.5, W * 0.5, 0.0, gh, hz - HallShell.T, hz, bops, brick, inn, tr, 0.7, sw)
	for q: int in [1, 3]:
		var off0 := 1.0 if q == 1 else -1.0
		var sops: Array = []
		for x: float in [-1.6, 1.6]:
			sops.append(HallShell.hole(x + off0 * pd * 0.5, 1.0, 1.2, 3.3))
		HallShell.wall(k.side(q), -hz + (pd if q == 1 else 0.0), hz - (pd if q == 3 else 0.0), 0.0, gh, W * 0.5 - HallShell.T, W * 0.5, sops, brick, inn, tr, 0.7, sw)
	HallShell.register(k, "thi_chinh", "town_hall", Rect2(-W * 0.5 + HallShell.T, -hz + HallShell.T, W - HallShell.T * 2.0, D - pd - HallShell.T * 2.0), gh - 0.1,
		[{"x": 0.0, "z": zf - HallShell.T * 0.5, "w": 1.9, "h": 3.1}], Rect2(-W * 0.5 - 1.7, -hz - 1.7, W + 3.4, D + 3.4), ph, W * 0.55)
	# Hàng hiên: hai trụ góc, bốn cột tròn, năm vòm cuốn; vòm hai đầu hồi.
	var nb := 5
	var xs: Array = []
	for i in nb + 1:
		xs.append(lerpf(-W * 0.5 + 0.34, W * 0.5 - 0.34, float(i) / nb))
	var zc := hz - 0.34
	var sp := 2.55
	var g := TownProps.Geo.new()
	for i in nb + 1:
		var x: float = xs[i]
		if i == 0 or i == nb:
			k.solid(tr, Vector3(0.68, gh, 0.68), Vector3(x, gh * 0.5, zc), 0.03)
		else:
			stone_column(k, Vector3(x, 0, zc), sp, 0.25, tr)
			k.box(tr, Vector3(0.6, gh - sp, 0.5), Vector3(x, (gh + sp) * 0.5, zc))
			k.col_cyl(Vector3(x, 0, zc), 0.3, gh)
		if i < nb:
			arch_wall(g, x + (0.34 if i == 0 else 0.3), float(xs[i + 1]) - (0.34 if i == nb - 1 else 0.3), sp, gh, zc - 0.25, zc + 0.25)
			k.box(tr, Vector3(0.3, 0.46, 0.62), Vector3((x + float(xs[i + 1])) * 0.5, gh - 0.3, zc), 0.02)
	k.put(tr, g)
	for q: int in [1, 3]:
		var ks := k.side(q)
		var g2 := TownProps.Geo.new()
		var sx := -1.0 if q == 1 else 1.0      # trục X của mặt hồi chạy ngược / xuôi trục Z của nhà
		var a := sx * (hz - 0.68)
		var c := sx * zf
		arch_wall(g2, minf(a, c), maxf(a, c), sp, gh, W * 0.5 - 0.55, W * 0.5 - 0.05)
		ks.put(tr, g2)
	k.box(mat("wood_dark"), Vector3(W - 0.6, 0.1, pd - 0.3), Vector3(0, gh - 0.06, zf + (pd - 0.3) * 0.5))
	# Cửa và cửa sổ sau hiên.
	for sx: float in [-1.0, 1.0]:
		k.box(mat("iron"), Vector3(0.05, 0.05, 0.4), Vector3(sx * 1.6, 2.75, zf + 0.2))
		k.box(Settlement.m_glass(), Vector3(0.2, 0.3, 0.2), Vector3(sx * 1.6, 2.5, zf + 0.36))
		k.box(mat("iron"), Vector3(0.28, 0.06, 0.28), Vector3(sx * 1.6, 2.68, zf + 0.36))
	# Tầng trên trùm ra tới mép hiên.
	k.solid(brick, Vector3(W, uh, D), Vector3(0, gh + uh * 0.5, 0))
	k.box(tr, Vector3(W + 0.24, 0.3, D + 0.24), Vector3(0, gh + 0.05, 0), 0.04)
	k.box(tr, Vector3(W + 0.3, 0.24, D + 0.3), Vector3(0, gh + uh - 0.36, 0), 0.03)
	k.box(tr, Vector3(W + 0.8, 0.26, D + 0.8), Vector3(0, gh + uh - 0.06, 0), 0.05)
	for i in 21:
		k.box(tr, Vector3(0.24, 0.2, 0.3), Vector3(lerpf(-W * 0.5, W * 0.5, i / 20.0), gh + uh - 0.27, hz + 0.24))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			quoins(k, sx * W * 0.5, sz * hz, gh + 0.2, gh + uh - 0.5, tr)
		quoins(k, sx * W * 0.5, -hz, 0.7, gh - 0.1, tr, HallShell.T)
	for i in nb:
		var xm := (float(xs[i]) + float(xs[i + 1])) * 0.5
		if i == 2:
			arch_door(k, xm, gh + 0.2, hz, 1.3, 2.7, mat("glass"))
		else:
			window(k, xm, gh + 1.75, hz, 1.1, 1.9)
			pediment(k, xm, gh + 2.9, hz, 1.7, 0.42 if i % 2 == 0 else 0.2, tr)
	# Ban công giữa mặt tiền.
	k.solid(tr, Vector3(3.6, 0.2, 1.05), Vector3(0, gh + 0.1, hz + 0.52), 0.03)
	for sx: float in [-1.0, 1.0]:
		k.beam(tr, Vector3(sx * 1.4, gh - 0.75, hz), Vector3(sx * 1.4, gh, hz + 0.85), 0.24, 0.3)
		k.box(tr, Vector3(0.22, 1.05, 0.22), Vector3(sx * 1.68, gh + 0.72, hz + 0.92), 0.02)
		balustrade(k, Vector3(sx * 1.68, gh + 0.2, hz + 0.1), Vector3(sx * 1.68, gh + 0.2, hz + 0.84), tr)
	balustrade(k, Vector3(-1.58, gh + 0.2, hz + 0.92), Vector3(1.58, gh + 0.2, hz + 0.92), tr)
	# Hai mặt hồi và mặt sau.
	for q: int in [1, 3]:
		var ks := k.side(q)
		for x: float in [-3.0, 0.0, 3.0]:
			window(ks, x, gh + 1.75, W * 0.5, 1.0, 1.8)
	var kb := k.side(2)
	for x: float in [-6.15, -3.08, 0.0, 3.08, 6.15]:
		window(kb, x, gh + 1.75, hz, 1.0, 1.8)
	arch_door(kb, 0.0, 0.0, hz, 1.3, 2.5)
	# Mái, cửa mái, ống khói.
	var ry := gh + uh + 0.12
	var rise := 3.5
	hip_roof(I, bt, k.p(0, ry, 0), yaw, W, D, rise, 0.75)
	for sx: float in [-1.0, 1.0]:
		var kd := k.at(Vector3(sx * 4.7, ry + 1.0, hz - 1.45))
		kd.box(brick, Vector3(1.3, 1.5, 2.2), Vector3(0, 0.5, -0.6))
		window(kd, 0.0, 0.62, 0.5, 0.75, 0.9)
		gable(I, bt, mat("roof_tile"), kd.p(0, 1.2, -1.05), yaw, 1.8, 3.6, 0.75, false)
		var gg := TownProps.Geo.new()
		gable_end(gg, 1.36, 1.2, 0.6, 0.5)
		kd.put(brick, gg)
		chimney(k, sx * 6.0, ry + 0.6, ry + 3.5, -2.6)
	# Tháp đồng hồ.
	var s := 3.5
	var t0 := ry + 0.3
	var t1 := ry + 7.2
	k.solid(brick, Vector3(s, t1 - t0, s), Vector3(0, (t0 + t1) * 0.5, 0))
	for e: Array in [[ry + rise + 0.25, 0.22, 0.24], [t1 - 0.1, 0.55, 0.3]]:
		k.box(tr, Vector3(s + float(e[1]), float(e[2]), s + float(e[1])), Vector3(0, float(e[0]), 0), 0.03)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(tr, Vector3(0.5, t1 - t0, 0.5), Vector3(sx * (s * 0.5 - 0.17), (t0 + t1) * 0.5, sz * (s * 0.5 - 0.17)))
			k.lathe(tr, "ah_urn", URN, 8,
				Vector3(sx * (s * 0.5 - 0.05), t1 + 0.05, sz * (s * 0.5 - 0.05)))
	for q in 4:
		var kq := k.side(q)
		clock(kq, 0.0, t1 - 1.45, s * 0.5, 0.98)
		window(kq, 0.0, ry + rise + 1.25, s * 0.5, 0.6, 1.0, true)
	var oct := TownProps.Geo.new()
	frustum(oct, 8, 1.42, 1.42, t1, t1 + 0.4)
	frustum(oct, 8, 1.42, 1.5, t1 + 2.5, t1 + 2.75)
	frustum(oct, 8, 1.5, 1.72, t1 + 2.75, t1 + 2.95)
	k.put(tr, oct)
	for i in 8:
		var an := TAU * (i + 0.5) / 8.0
		k.cyl(tr, Vector3(sin(an) * 1.3, t1 + 0.4, cos(an) * 1.3), Vector3(sin(an) * 1.3, t1 + 2.52, cos(an) * 1.3), 0.13, 0.11, 8, false)
	k.col(Vector3(2.6, 3.0, 2.6), Vector3(0, t1 + 1.5, 0))
	k.bell(Vector3(0, t1 + 1.0, 0), 0.75)
	k.box(mat("wood_dark"), Vector3(2.4, 0.18, 0.18), Vector3(0, t1 + 2.25, 0))
	k.lathe(mat("copper"), "ah_dome", [Vector2(1.74, 0.0), Vector2(1.7, 0.12), Vector2(1.62, 0.55), Vector2(1.38, 1.0), Vector2(0.98, 1.4), Vector2(0.42, 1.66), Vector2(0.34, 1.7),
		Vector2(0.34, 1.7), Vector2(0.34, 2.3), Vector2(0.46, 2.36), Vector2(0.3, 2.62), Vector2(0.06, 2.95), Vector2(0.0, 3.0)], 16, Vector3(0, t1 + 2.95, 0))
	vane(k, Vector3(0, t1 + 5.8, 0), 1.0)
	return y


## Nhà chợ mở: hàng cột gỗ sồi trên đế đá có thanh chống chéo, mái ngói hai dốc lớn, đầu hồi khung gỗ trát vữa,
## lầu thông gió nhỏ trên nóc. Khung cột trùng nhà chợ cũ (đường phố đi xuyên qua giữa hai hàng cột).
static func market_hall(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, W: float, D: float, col_h: float) -> void:
	I.tag("market_hall")
	var yaw := atan2(face.x, face.y)
	var y := TownProps.ground_max(I, at, yaw, W, D)
	TownProps.paving(bt, I, at, yaw, W + 3.0, D + 3.0, 3.3)
	var k := K.new(I, bt, Vector3(at.x, y + 0.1, at.y), yaw)
	var oak := mat("wood_dark")
	var st := mat("sandstone")
	var nz := int(round(D / 3.4)) + 1
	for iz in nz:
		var z := -D * 0.5 + D * iz / (nz - 1)
		for ix in 3:
			if ix == 1 and iz != 0 and iz != nz - 1:
				continue
			var x := W * 0.5 * (ix - 1)
			k.box(st, Vector3(0.62, 0.6, 0.62), Vector3(x, 0.2, z), 0.05)
			k.box(oak, Vector3(0.36, col_h - 0.4, 0.36), Vector3(x, 0.45 + (col_h - 0.4) * 0.5, z), 0.03)
			k.col_cyl(Vector3(x, -0.1, z), 0.3, col_h + 0.1)
			# Thanh chống chéo theo hai phương.
			for s: float in [-1.0, 1.0]:
				if absf(z + s * 1.1) < D * 0.5 and ix != 1:
					k.beam(oak, Vector3(x, col_h - 1.15, z), Vector3(x, col_h - 0.1, z + s * 1.1), 0.16, 0.2)
				if absf(x + s * 1.1) < W * 0.5:
					k.beam(oak, Vector3(x, col_h - 1.15, z), Vector3(x + s * 1.1, col_h - 0.1, z), 0.16, 0.2)
		k.box(oak, Vector3(W + 0.5, 0.32, 0.26), Vector3(0, col_h, z), 0.02)
	for sx: float in [-1.0, 1.0]:
		k.box(oak, Vector3(0.28, 0.32, D + 0.5), Vector3(sx * W * 0.5, col_h, 0), 0.02)
	# Mái dốc lớn, vì kèo chữ A nhìn thấy từ dưới.
	var over := 1.5
	var RW := W + over * 2.0
	var rise := 5.0
	var ey := col_h - 0.45
	gable(I, bt, mat("roof_tile"), k.p(0, ey, 0), yaw, RW, D + 2.2, rise)
	var wy := col_h + 0.16
	var wr := ey + rise - wy - 0.25                 # tường hồi nằm gọn dưới mặt mái
	var ww := RW * (ey + rise - wy) / rise - 0.5
	for iz in nz:
		var z := -D * 0.5 + D * iz / (nz - 1)
		if iz > 0 and iz < nz - 1:
			for sx: float in [-1.0, 1.0]:
				k.beam(oak, Vector3(sx * W * 0.5, wy, z), Vector3(0, wy + wr - 0.1, z), 0.18, 0.22)
			k.box(oak, Vector3(0.2, wr, 0.2), Vector3(0, wy + wr * 0.5, z))
	var g := TownProps.Geo.new()
	for sz: float in [-1.0, 1.0]:
		gable_end(g, ww, wy, wr, sz * D * 0.5)
		gable_end(g, ww, wy, wr, sz * (D * 0.5 - 0.02))
	k.put(mat("plaster_ochre"), g)
	for q: int in [0, 2]:
		var kq := k.side(q)
		var z := D * 0.5 + 0.03
		for sx: float in [-1.0, 1.0]:
			kq.beam(oak, Vector3(sx * ww * 0.5, wy, z), Vector3(0, wy + wr, z), 0.14, 0.26)
			kq.box(oak, Vector3(0.2, wr * 0.52, 0.14), Vector3(sx * ww * 0.24, wy + wr * 0.26, z))
			kq.beam(oak, Vector3(sx * ww * 0.24, wy, z), Vector3(sx * 0.1, wy + wr * 0.42, z), 0.12, 0.16)
		kq.box(oak, Vector3(ww, 0.26, 0.16), Vector3(0, wy + 0.1, z))
		kq.box(oak, Vector3(ww * 0.56, 0.2, 0.14), Vector3(0, wy + wr * 0.45, z))
		kq.box(oak, Vector3(0.2, wr * 0.92, 0.14), Vector3(0, wy + wr * 0.46, z))
	# Lầu thông gió trên nóc.
	var cy := ey + rise
	k.box(oak, Vector3(1.7, 0.9, 1.7), Vector3(0, cy, 0), 0.03)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(oak, Vector3(0.18, 1.3, 0.18), Vector3(sx * 0.72, cy + 1.05, sz * 0.72))
	for q in 4:
		var kq := k.side(q)
		for j in 4:
			kq.box(oak, Vector3(1.4, 0.05, 0.2), Vector3(0, cy + 0.6 + j * 0.26, 0.72), 0.0, Basis(Vector3.RIGHT, 0.6))
	var sg := TownProps.Geo.new()
	frustum(sg, 4, 1.2, 0.02, cy + 1.65, cy + 3.5)
	k.put(mat("roof_tile"), sg)
	k.box(oak, Vector3(2.4, 0.12, 2.4), Vector3(0, cy + 1.62, 0))
	k.col(Vector3(1.8, 3.0, 1.8), Vector3(0, cy + 1.2, 0))
	vane(k, Vector3(0, cy + 3.35, 0), 0.8, false)


## Cổng chợ: bốn trụ gạch viền đá có quả cầu trên đỉnh, vòm sắt uốn bắc qua gian giữa đỡ biển gỗ và đèn.
static func market_gate(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, span := 6.0) -> void:
	I.tag("market_gate")
	var yaw := atan2(face.x, face.y)
	var y := TownProps.ground_max(I, at, yaw, span + 4.0, 2.0)
	var k := K.new(I, bt, Vector3(at.x, y, at.y), yaw)
	var hs := span * 0.5
	var ir := mat("iron")
	for e: Array in [[-hs, 4.1], [hs, 4.1], [-hs - 2.3, 2.7], [hs + 2.3, 2.7]]:
		gate_pier(k, Vector3(float(e[0]), 0, 0), float(e[1]), 0.62)
	# Vòm sắt: hai cung song song, nan đứng, xoắn hai bên.
	var n := 14
	var arc := func(t: float, dy: float) -> Vector3: return Vector3(lerpf(-hs + 0.3, hs - 0.3, t), 3.75 + dy + sin(PI * t) * 1.35, 0.0)
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		for dy: float in [0.0, 0.42]:
			k.beam(ir, arc.call(t0, dy), arc.call(t1, dy), 0.07, 0.07)
		k.beam(ir, arc.call(t0 + 0.5 / n, 0.0), arc.call(t0 + 0.5 / n, 0.42), 0.035, 0.035)
	k.lathe(mat("gold"), "ah_finial", FINIAL, 8, arc.call(0.5, 0.44))
	# Biển gỗ treo dưới vòm (khoảng trống phía dưới > 3,3 m) và đèn.
	k.box(mat("wood_dark"), Vector3(2.7, 0.62, 0.1), Vector3(0, 4.05, 0), 0.03)
	for sz: float in [-1.0, 1.0]:
		k.box(mat("gold"), Vector3(2.4, 0.05, 0.03), Vector3(0, 4.28, sz * 0.06))
		k.box(mat("gold"), Vector3(2.4, 0.05, 0.03), Vector3(0, 3.82, sz * 0.06))
		# Hình cân và con thuyền chạm nổi thay cho chữ.
		k.box(mat("gold"), Vector3(0.7, 0.05, 0.03), Vector3(-0.6, 4.16, sz * 0.06))
		k.box(mat("gold"), Vector3(0.05, 0.3, 0.03), Vector3(-0.6, 4.04, sz * 0.06))
		for sx: float in [-1.0, 1.0]:
			k.box(mat("gold"), Vector3(0.22, 0.06, 0.03), Vector3(-0.6 + sx * 0.32, 3.99, sz * 0.06))
		k.box(mat("gold"), Vector3(0.6, 0.1, 0.03), Vector3(0.6, 3.95, sz * 0.06))
		k.box(mat("gold"), Vector3(0.26, 0.22, 0.03), Vector3(0.52, 4.13, sz * 0.06))
	for sx: float in [-1.0, 1.0]:
		k.cyl(ir, Vector3(sx * 1.15, 4.34, 0), Vector3(sx * 1.15, 4.95, 0), 0.02, 0.02, 5, false)
		# Vòm sắt thấp hai gian bên.
		for i in 6:
			var t0 := i / 6.0
			var t1 := (i + 1) / 6.0
			var q := func(t: float) -> Vector3: return Vector3(sx * lerpf(hs + 0.3, hs + 2.0, t), 2.65 + sin(PI * t) * 0.5, 0.0)
			k.beam(ir, q.call(t0), q.call(t1), 0.06, 0.06)


## Trụ cổng gạch viền đá, quả cầu đá trên đỉnh. c = chân trụ trong khung k.
static func gate_pier(k: K, c: Vector3, h: float, s := 0.7) -> void:
	var st := mat("sandstone")
	k.box(st, Vector3(s + 0.22, 0.6, s + 0.22), c + Vector3(0, 0.15, 0), 0.04)
	k.box(mat("brick"), Vector3(s, h, s), c + Vector3(0, h * 0.5, 0), 0.02)
	k.box(st, Vector3(s + 0.08, 0.16, s + 0.08), c + Vector3(0, h * 0.72, 0), 0.02)
	k.box(st, Vector3(s + 0.3, 0.2, s + 0.3), c + Vector3(0, h + 0.05, 0), 0.04)
	k.lathe(st, "stone_ball", BALL, 12,
		c + Vector3(0, h + 0.14, 0), s * 0.95)
	k.col(Vector3(s + 0.1, h + 0.6, s + 0.1), c + Vector3(0, (h + 0.6) * 0.5, 0))


## Trụ cổng đứng riêng ở điểm at.
static func gate_pier_at(I: Island, bt: GeoKit.Batch, at: Vector2, yaw: float, h: float, s: float) -> void:
	I.tag("gate_pier")
	gate_pier(K.new(I, bt, Vector3(at.x, I.height_local(at.x, at.y), at.y), yaw), Vector3.ZERO, h, s)


## Giếng đá có mái ngói hai dốc nhỏ trên bốn cột gỗ, trục quay, gầu.
static func covered_well(I: Island, bt: GeoKit.Batch, small: GeoKit.Batch, at: Vector2, yaw: float) -> void:
	I.tag("covered_well")
	var y := TownProps.ground_min(I, at, yaw, 3.0, 3.0)
	Street.note_well(I, Vector3(at.x, y, at.y), 1.12)
	var k := K.new(I, bt, Vector3(at.x, y, at.y), yaw)
	var oak := mat("wood_dark")
	k.box(mat("paving"), Vector3(3.6, 0.3, 3.6), Vector3(0, -0.02, 0), 0.04)
	k.lathe(mat("stone"), "well_ring", [Vector2(1.05, -0.2), Vector2(1.05, 0.8), Vector2(1.05, 0.8), Vector2(1.12, 0.86), Vector2(1.12, 0.95),
		Vector2(0.8, 0.95), Vector2(0.8, 0.95), Vector2(0.8, 0.3), Vector2(0.0, 0.3)], 14, Vector3.ZERO)
	k.cyl(mat("water"), Vector3(0, 0.38, 0), Vector3(0, 0.4, 0), 0.78, 0.78, 14)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(sx * 1.35, 0, sz * 1.35)
			k.box(oak, Vector3(0.18, 2.5, 0.18), c + Vector3(0, 1.25, 0), 0.02)
			k.beam(oak, c + Vector3(0, 1.75, 0), c + Vector3(0, 2.4, -sz * 0.65), 0.1, 0.12)
			k.col_cyl(c, 0.12, 2.5)
		k.box(oak, Vector3(0.16, 0.18, 3.1), Vector3(sx * 1.35, 2.5, 0), 0.02)
		k.box(oak, Vector3(0.12, 0.12, 2.7), Vector3(sx * 1.35, 1.75, 0))
	k.box(oak, Vector3(2.9, 0.16, 0.16), Vector3(0, 2.5, 1.35))
	k.box(oak, Vector3(2.9, 0.16, 0.16), Vector3(0, 2.5, -1.35))
	k.cyl(oak, Vector3(-1.35, 1.75, 0), Vector3(1.5, 1.75, 0), 0.09, 0.09, 8)
	k.beam(mat("iron"), Vector3(1.5, 1.75, 0), Vector3(1.5, 1.4, 0), 0.05, 0.05)
	k.cyl(mat("rope"), Vector3(-0.25, 1.75, 0), Vector3(0.25, 1.75, 0), 0.14, 0.14, 8)
	k.cyl(mat("rope"), Vector3(0, 0.95, 0), Vector3(0, 1.7, 0), 0.015, 0.015, 4, false)
	small.model(Island.SURVIVAL + "bucket.glb", Transform3D(k.bs.scaled(Vector3.ONE * 2.2), k.p(0, 0.62, 0)))
	gable(I, bt, mat("roof_tile"), k.p(0, 2.5, 0), yaw + PI * 0.5, 3.7, 3.5, 1.45)
	var g := TownProps.Geo.new()
	gable_end(g, 2.8, 2.58, 1.05, 1.36)
	gable_end(g, 2.8, 2.58, 1.05, -1.36)
	k.side(1).put(mat("wood_old"), g)
	k.col_cyl(Vector3(0, -0.2, 0), 1.12, 1.15)


## Đồng hồ mặt trời trên bệ đá (giữa sân toà thị chính).
static func sundial(I: Island, bt: GeoKit.Batch, at: Vector2, yaw: float) -> void:
	I.tag("sundial")
	var k := K.new(I, bt, Vector3(at.x, I.height_local(at.x, at.y), at.y), yaw)
	var st := mat("sandstone")
	k.box(st, Vector3(1.2, 0.36, 1.2), Vector3(0, 0.05, 0), 0.04)
	k.lathe(st, "ah_sundial", [Vector2(0.4, 0.2), Vector2(0.4, 0.32), Vector2(0.24, 0.4), Vector2(0.2, 0.62), Vector2(0.27, 0.8), Vector2(0.18, 0.92), Vector2(0.4, 1.02), Vector2(0.4, 1.02),
		Vector2(0.4, 1.1), Vector2(0.4, 1.1), Vector2(0.0, 1.1)], 12, Vector3.ZERO)
	k.cyl(mat("bronze"), Vector3(0, 1.1, 0), Vector3(0, 1.12, 0), 0.34, 0.34, 16)
	var g := TownProps.Geo.new()
	for s: float in [-1.0, 1.0]:
		var n := Vector3(s, 0, 0)
		g.tri(Vector3(s * 0.012, 1.12, 0.2), Vector3(s * 0.012, 1.12, -0.2), Vector3(s * 0.012, 1.4, -0.2), n, n, n)
	k.put(mat("bronze"), g)
	k.col(Vector3(1.2, 0.5, 1.2), Vector3(0, 0.0, 0))
	k.col_cyl(Vector3(0, 0.2, 0), 0.42, 1.0)


# ---------- Cây sồi, chậu cam ----------

## Cây sồi cổ thụ: một thân to xoè rễ, năm cành lớn, tán gồm nhiều cây lá thật chụm trên các cành.
static func oak(I: Island, bt: GeoKit.Batch, at: Vector2, s: float, rng: RandomNumberGenerator) -> void:
	I.tag("oak")
	var y := TownProps.ground_min(I, at, 0.0, 2.0, 2.0)
	var k := K.new(I, bt, Vector3(at.x, y, at.y), rng.randf() * TAU)
	var bark := mat("bark")
	k.lathe(bark, "ah_oak_trunk", [Vector2(1.35, -0.5), Vector2(1.05, 0.05), Vector2(0.8, 0.5), Vector2(0.66, 1.2), Vector2(0.6, 2.4), Vector2(0.62, 3.4), Vector2(0.5, 4.4), Vector2(0.0, 4.9)], 11, Vector3.ZERO, s)
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf_range(-0.25, 0.25)
		var d := Vector3(cos(a), 0, sin(a))
		k.beam(bark, (d * 0.55 + Vector3(0, 0.4, 0)) * s, (d * (1.5 + rng.randf() * 0.4) - Vector3(0, 0.12, 0)) * s, 0.26 * s, 0.34 * s, 0.1)
	for i in 5:
		var a := TAU * i / 5.0 + rng.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a), 0, sin(a))
		var b0 := Vector3(0, 2.9 + 0.25 * (i % 3), 0) * s
		var b1 := (d * 1.7 + Vector3(0, 4.3 + rng.randf() * 0.4, 0)) * s
		var b2 := (d * 3.0 + Vector3(0, 5.4 + rng.randf() * 0.6, 0)) * s
		k.cyl(bark, b0, b1, 0.36 * s, 0.25 * s, 7, false)
		k.cyl(bark, b1 - (b2 - b1).normalized() * 0.22 * s, b2, 0.25 * s, 0.12 * s, 7, false)
		TownProps._leaf_tree(I, "tree_oak_dark" if i % 2 == 0 else "tree_default", k.o + k.bs * (d * 2.5 * s + Vector3(0, (2.7 + rng.randf() * 0.5) * s, 0)), rng.randf() * TAU, (3.3 + rng.randf() * 0.6) * s, true)
	TownProps._leaf_tree(I, "tree_fat", k.o + Vector3(0, 3.3 * s, 0), rng.randf() * TAU, 4.4 * s, true)
	k.col_cyl(Vector3(0, -0.3, 0), 0.9 * s, 5.0 * s)


## Cây cam trồng trong chậu đất nung trên bệ đá.
static func orange_tub(I: Island, bt: GeoKit.Batch, small: GeoKit.Batch, at: Vector2, rng: RandomNumberGenerator) -> void:
	I.tag("orange_tub")
	var k := K.new(I, bt, Vector3(at.x, I.height_local(at.x, at.y), at.y), rng.randf() * TAU)
	k.box(mat("sandstone"), Vector3(1.05, 0.3, 1.05), Vector3(0, 0.05, 0), 0.04)
	k.lathe(mat("terracotta"), "ah_tub", [Vector2(0.0, 0.0), Vector2(0.34, 0.0), Vector2(0.36, 0.06), Vector2(0.46, 0.56), Vector2(0.54, 0.58), Vector2(0.54, 0.72), Vector2(0.44, 0.72), Vector2(0.44, 0.66), Vector2(0.0, 0.66)], 14, Vector3(0, 0.2, 0))
	k.cyl(mat("earth"), Vector3(0, 0.84, 0), Vector3(0, 0.88, 0), 0.43, 0.43, 12)
	var s := rng.randf_range(1.25, 1.5)
	TownProps._leaf_tree(I, "tree_small", k.o + Vector3(0, 0.82, 0), k.yaw, s)
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf() * 0.4
		var r := rng.randf_range(0.28, 0.36) * s
		var c := Vector3(cos(a) * r, 0.82 + rng.randf_range(0.72, 1.1) * s, sin(a) * r)
		small.cyl(mat("orange"), k.p(c.x, c.y - 0.055, c.z), k.p(c.x, c.y, c.z), 0.026, 0.06, 7, true)
		small.cyl(mat("orange"), k.p(c.x, c.y, c.z), k.p(c.x, c.y + 0.055, c.z), 0.06, 0.026, 7, true)
	k.col(Vector3(1.1, 0.95, 1.1), Vector3(0, 0.45, 0))


# ---------- Vọng Hải: chóp tháp chuông ----------

## Chóp nhọn lợp đá phiến cho tháp chuông vuông: diềm đá, bốn chóp nhỏ góc, chong chóng gió. c = giữa mặt tháp.
static func spire(I: Island, bt: GeoKit.Batch, c: Vector3, yaw: float, W: float, h: float) -> void:
	var k := K.new(I, bt, c, yaw)
	var g := TownProps.Geo.new()
	frustum(g, 4, W * 0.5 + 0.15, W * 0.5 - 0.45, 0.0, 0.8)
	frustum(g, 4, W * 0.5 - 0.45, 0.04, 0.8, h)
	k.put(mat("slate"), g)
	k.box(mat("stone"), Vector3(W + 0.5, 0.24, W + 0.5), Vector3(0, -0.06, 0), 0.04)
	var gc := TownProps.Geo.new()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var q := Vector3(sx * (W * 0.5 - 0.2), 0, sz * (W * 0.5 - 0.2))
			k.box(mat("stone"), Vector3(0.7, 1.2, 0.7), q + Vector3(0, 0.55, 0), 0.03)
			var one := TownProps.Geo.new()
			frustum(one, 4, 0.42, 0.02, 1.15, 2.5)
			gc.add(one.arr(), Transform3D(Basis(), q))
	k.put(mat("slate"), gc)
	for q in 4:
		var kq := k.side(q)
		# Cửa mái nhỏ trên mỗi mặt chóp.
		kq.box(mat("stone"), Vector3(0.8, 1.0, 0.7), Vector3(0, 1.75, W * 0.5 - 1.0), 0.02)
		kq.box(mat("hole"), Vector3(0.44, 0.66, 0.04), Vector3(0, 1.75, W * 0.5 - 0.64))
		gable(I, bt, mat("slate"), kq.p(0, 2.2, W * 0.5 - 1.05), kq.yaw, 1.1, 1.0, 0.55, false, mat("stone"))
	vane(k, Vector3(0, h - 0.3, 0), 1.1, false)
	var cs := ConvexPolygonShape3D.new()
	var hw := W * 0.5 + 0.1
	cs.points = PackedVector3Array([Vector3(-hw, -0.1, -hw), Vector3(hw, -0.1, -hw), Vector3(-hw, -0.1, hw), Vector3(hw, -0.1, hw), Vector3(0, h, 0)])
	I._add_shape(cs, Transform3D(k.bs, c))


# ---------- Làng Ruộng Muối: nhà nguyện dân chài, xe cút kít ----------

## Nhà nguyện dân chài: tường quét vôi trắng, mái ngói, tường hồi trước vươn lên thành gác chuông một nhịp, cửa xanh.
static func fisher_chapel(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2) -> void:
	I.tag("fisher_chapel")
	var yaw := atan2(face.x, face.y)
	var base := Vector3(at.x, I.height_local(at.x, at.y), at.y)
	TownProps.platform(I, bt, base, yaw, 4.6, 5.0, 0.35, mat("stone"), 2.0)
	var k := K.new(I, bt, base + Vector3(0, 0.35, 0), yaw)
	var w := mat("whitewash")
	var tr := mat("sandstone")
	k.solid(w, Vector3(3.2, 2.7, 3.6), Vector3(0, 1.35, -0.1))
	k.box(tr, Vector3(3.3, 0.4, 3.7), Vector3(0, 0.2, -0.1), 0.03)
	gable(I, bt, mat("roof_tile"), k.p(0, 2.5, -0.3), yaw, 4.0, 3.9, 1.35)
	var gb := TownProps.Geo.new()
	gable_end(gb, 3.2, 2.7, 1.05, -1.9)
	k.put(w, gb)
	# Tường hồi trước + gác chuông.
	var g := TownProps.Geo.new()
	silhouette(g, [Vector2(-1.75, 2.75), Vector2(-0.95, 3.75), Vector2(-0.72, 4.1), Vector2(0.72, 4.1), Vector2(0.95, 3.75), Vector2(1.75, 2.75)], 0.0, 1.55, 1.95)
	arch_wall(g, -0.36, 0.36, 4.9, 5.5, 1.55, 1.95, 6)
	k.put(w, g)
	for sx: float in [-1.0, 1.0]:
		k.box(w, Vector3(0.36, 1.4, 0.4), Vector3(sx * 0.54, 4.8, 1.75))
		k.beam(tr, Vector3(sx * 1.8, 2.72, 1.75), Vector3(sx * 0.9, 3.85, 1.75), 0.5, 0.1)
		k.box(tr, Vector3(0.2, 2.75, 0.5), Vector3(sx * 1.68, 1.38, 1.75))
	k.box(tr, Vector3(1.75, 0.12, 0.54), Vector3(0, 4.12, 1.75), 0.02)
	k.box(tr, Vector3(1.7, 0.14, 0.54), Vector3(0, 5.54, 1.75), 0.02)
	pediment(k, 0.0, 5.6, 1.66, 1.6, 0.5, w)
	k.bell(Vector3(0, 4.35, 1.75), 0.3)
	k.box(mat("wood_dark"), Vector3(0.8, 0.08, 0.1), Vector3(0, 4.86, 1.75))
	arch_door(k, 0.0, 0.0, 1.95, 1.1, 2.15, mat("door_blue"))
	k.cyl(tr, Vector3(0, 3.0, 1.93), Vector3(0, 3.0, 2.02), 0.36, 0.36, 12)
	k.cyl(mat("glass"), Vector3(0, 3.0, 1.95), Vector3(0, 3.0, 2.05), 0.25, 0.25, 12)
	for q: int in [1, 3]:
		window(k.side(q), 0.0, 1.6, 1.6, 0.5, 0.8, true)
	# Mỏ neo cũ dựng cạnh cửa.
	var ir := mat("iron")
	var an := Vector3(1.3, 0.0, 2.1)
	k.beam(ir, an + Vector3(0, 0.05, 0.12), an + Vector3(0, 1.35, 0.0), 0.09, 0.09)
	k.box(mat("wood_old"), Vector3(0.8, 0.11, 0.11), an + Vector3(0, 1.15, 0.02))
	for sx: float in [-1.0, 1.0]:
		k.beam(ir, an + Vector3(0, 0.08, 0.12), an + Vector3(sx * 0.42, 0.36, 0.1), 0.1, 0.08)
	k.col(Vector3(0.8, 1.3, 0.3), an + Vector3(0, 0.65, 0.05))


## Xe cút kít chở muối: thùng gỗ, một bánh trước, hai càng, đống muối.
static func barrow(I: Island, bt: GeoKit.Batch, at: Vector2, yaw: float) -> void:
	I.tag("barrow")
	var k := K.new(I, bt, Vector3(at.x, I.height_local(at.x, at.y), at.y), yaw)
	var w := mat("wood")
	var d := mat("wood_dark")
	k.box(w, Vector3(0.62, 0.05, 0.85), Vector3(0, 0.42, 0.05))
	for s: float in [-1.0, 1.0]:
		k.box(w, Vector3(0.05, 0.3, 0.9), Vector3(s * 0.34, 0.56, 0.05), 0.0, Basis(Vector3.BACK, -s * 0.2))
		k.beam(d, Vector3(s * 0.2, 0.34, 0.85), Vector3(s * 0.3, 0.46, -1.0), 0.06, 0.07)
		k.box(d, Vector3(0.06, 0.42, 0.06), Vector3(s * 0.27, 0.2, -0.35))
	k.box(w, Vector3(0.66, 0.34, 0.05), Vector3(0, 0.58, 0.52), 0.0, Basis(Vector3.RIGHT, 0.25))
	k.cyl(d, Vector3(-0.05, 0.27, 0.82), Vector3(0.05, 0.27, 0.82), 0.27, 0.27, 12)
	k.cyl(mat("iron"), Vector3(-0.035, 0.27, 0.82), Vector3(0.035, 0.27, 0.82), 0.29, 0.29, 12, false)
	k.lathe(mat("salt"), "ah_barrow_salt", [Vector2(0.36, 0.0), Vector2(0.3, 0.12), Vector2(0.16, 0.26), Vector2(0.0, 0.32)], 10, Vector3(0, 0.55, 0.05))
	k.col(Vector3(0.75, 0.75, 1.5), Vector3(0, 0.37, 0.25))


# ---------- Làng Lò Gốm: lò hình chai, nhà phường hội ----------

## Lò gốm hình chai kiểu châu Âu: thân gạch phình ở chân, thuôn lên cổ ống khói cao, đai sắt, cửa vòm, miệng đốt quanh
## chân. Đứng trên dốc thì phía trên lún vào sườn đồi, cửa ngang mặt đất phía `face`.
static func bottle_kiln(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, s := 1.0) -> void:
	I.tag("bottle_kiln")
	var yaw := atan2(face.x, face.y)
	var fp := at + face * (3.9 * s)
	var y := I.height_local(fp.x, fp.y) + 0.05
	var k := K.new(I, bt, Vector3(at.x, y, at.y), yaw)
	var br := mat("brick_kiln")
	var soot := mat("brick_soot")
	var prof := [Vector2(3.3, -2.4), Vector2(3.3, 0.35), Vector2(3.3, 0.35), Vector2(3.12, 0.45), Vector2(3.1, 1.6), Vector2(2.98, 3.0), Vector2(2.68, 4.4), Vector2(2.2, 5.8),
		Vector2(1.68, 7.2), Vector2(1.28, 8.5), Vector2(1.06, 9.7)]
	k.lathe(br, "ah_bottle", prof, 22, Vector3.ZERO, s)
	k.lathe(soot, "ah_bottle_neck", [Vector2(1.06, 9.7), Vector2(0.98, 10.7), Vector2(0.98, 10.7), Vector2(1.16, 10.85), Vector2(1.2, 11.25), Vector2(1.2, 11.25), Vector2(0.86, 11.25),
		Vector2(0.86, 11.25), Vector2(0.84, 10.4), Vector2(0.0, 10.4)], 22, Vector3.ZERO, s)
	for e: Array in [[1.15, 3.15], [2.55, 3.08], [4.0, 2.82], [6.4, 2.02]]:
		var ey: float = float(e[0]) * s
		k.cyl(mat("iron"), Vector3(0, ey, 0), Vector3(0, ey + 0.13, 0), float(e[1]) * s, (float(e[1]) - 0.03) * s, 22, false)
	# Cửa lò xây gồ ra, vòm gạch, bậc đá.
	var dz := 3.05 * s
	k.solid(br, Vector3(2.3, 2.7, 1.0), Vector3(0, 1.15, dz))
	var g := TownProps.Geo.new()
	silhouette(g, [Vector2(-1.15, 2.5), Vector2(0, 3.25), Vector2(1.15, 2.5)], 2.4, dz - 0.6, dz + 0.5)
	k.put(br, g)
	var kd := k.at(Vector3(0, 0, dz + 0.5))
	arch_door(kd, 0.0, -0.05, 0.0, 1.15, 2.0, mat("hole"), mat("sandstone"))
	k.box(mat("sandstone"), Vector3(1.9, 0.3, 0.6), Vector3(0, -0.12, dz + 0.75), 0.03)
	# Miệng đốt quanh chân, vệt ám khói phía trên.
	for i in 7:
		var a := TAU * (i + 1) / 8.0
		var d := Vector3(sin(a), 0, cos(a))
		var gq := k.p(d.x * 3.4 * s, 0, d.z * 3.4 * s)
		if I.height_local(gq.x, gq.z) > y + 0.35:
			continue
		var ka := K.new(I, bt, k.o, yaw + a)
		ka.box(br, Vector3(0.95, 1.0, 0.4), Vector3(0, 0.45, 3.2 * s), 0.02)
		ka.box(mat("hole"), Vector3(0.5, 0.5, 0.06), Vector3(0, 0.4, 3.2 * s + 0.19))
		ka.box(soot, Vector3(0.7, 0.9, 0.04), Vector3(0, 1.4, 3.08 * s), 0.0, Basis(Vector3.RIGHT, -0.05))
	k.col_cyl(Vector3(0, -2.4, 0), 3.2 * s, 5.4 * s + 0.6)
	k.col_cyl(Vector3(0, 3.4 * s, 0), 2.3 * s, 2.8 * s)
	k.col_cyl(Vector3(0, 6.0 * s, 0), 1.2 * s, 5.2 * s)


## Nhà phường hội thợ gốm: tầng dưới xây đá, tầng trên khung gỗ trát vữa chìa ra, mái ngói dốc, biển treo hình bình.
static func guild_hall(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, W := 7.0, D := 5.0) -> void:
	I.tag("guild_hall")
	var yaw := atan2(face.x, face.y)
	var y := TownProps.ground_max(I, at, yaw, W + 3.0, D + 3.0)
	var ph := 0.5
	TownProps.platform(I, bt, Vector3(at.x, y, at.y), yaw, W + 2.0, D + 2.0, ph, mat("stone"), 2.6)
	var k := K.new(I, bt, Vector3(at.x, y + ph, at.y), yaw)
	var tim := mat("wood_dark")
	var big := W > 9.0
	var gh := 3.4 if big else 2.9
	var uh := 2.7
	var jet := 0.4
	var hz := D * 0.5
	# AF3: tầng trệt rỗng, vào được (scripts/hall_shell.gd).
	var dw := 1.7 if big else 1.4
	var wx: Array = [-4.5, -2.5, 2.5, 4.5] if big else [-2.3, 2.3]
	var fops: Array = [HallShell.hole(0.0, dw, 0.0, 2.7 if big else 2.45, true, "door")]
	var bops: Array = []
	for x: float in wx:
		fops.append(HallShell.hole(x, 1.1, 0.98, 2.2, false))
		bops.append(HallShell.hole(x, 1.0, 1.05, 2.15, false))
		for s: float in [-1.0, 1.0]:
			k.box(mat("shutter"), Vector3(0.36, 1.3, 0.06), Vector3(x + s * 0.88, 1.59, hz + 0.04))
	var t := HallShell.T
	var stw := mat("stone_wall")
	var inn := HallShell.inner(Color(0.98, 0.93, 0.80))
	var tr := mat("sandstone")
	HallShell.wall(k, -W * 0.5, W * 0.5, 0.0, gh, hz - t, hz, fops, stw, inn, tr)
	HallShell.wall(k.side(2), -W * 0.5, W * 0.5, 0.0, gh, hz - t, hz, bops, stw, inn, tr)
	for q: int in [1, 3]:
		HallShell.wall(k.side(q), -hz, hz, 0.0, gh, W * 0.5 - t, W * 0.5, [], stw, inn, tr)
	HallShell.register(k, "nha_hoi", "guild", Rect2(-W * 0.5 + t, -hz + t, W - t * 2.0, D - t * 2.0), gh - 0.1,
		[{"x": 0.0, "z": hz - t * 0.5, "w": dw, "h": 2.7 if big else 2.45}], Rect2(-W * 0.5 - 1.0, -hz - 1.0, W + 2.0, D + 2.0), ph, 2.6)
	# Tầng trên chìa ra trước và sau, đầu dầm lộ.
	var UD := D + jet * 2.0
	k.solid(mat("plaster_ochre"), Vector3(W + 0.1, uh, UD), Vector3(0, gh + uh * 0.5, 0), 0.02)
	var nj := 15 if big else 9
	for i in nj:
		var x := lerpf(-W * 0.5 + 0.15, W * 0.5 - 0.15, i / (nj - 1.0))
		k.box(tim, Vector3(0.18, 0.2, UD + 0.24), Vector3(x, gh - 0.06, 0))
	var rise := 4.0
	var hw := W * 0.5 + 0.05
	for q: int in [0, 2]:
		var kq := k.side(q)
		var z := UD * 0.5 + 0.02
		for yy: float in [gh + 0.12, gh + uh - 0.12]:
			kq.box(tim, Vector3(W + 0.3, 0.24, 0.14), Vector3(0, yy, z))
		kq.box(tim, Vector3(W, 0.14, 0.12), Vector3(0, gh + 0.95, z))
		var ns := 11 if big else 7
		for i in ns:
			kq.box(tim, Vector3(0.2, uh, 0.14), Vector3(lerpf(-hw + 0.1, hw - 0.1, i / (ns - 1.0)), gh + uh * 0.5, z))
		for sx: float in [-1.0, 1.0]:
			kq.beam(tim, Vector3(sx * (hw - 0.1), gh + 0.2, z), Vector3(sx * (hw - 1.1), gh + uh - 0.2, z), 0.1, 0.18)
			window(kq, sx * (1.79 if big else 1.72), gh + 1.62, z - 0.02, 0.85, 1.05, false, false, tim)
			if big:
				window(kq, sx * 4.16, gh + 1.62, z - 0.02, 0.85, 1.05, false, false, tim)
		window(kq, 0.0 if not big else 0.6, gh + 1.62, z - 0.02, 0.85, 1.05, false, false, tim)
	# Hai đầu hồi (trục X): tường tam giác, khung gỗ hình chữ A.
	for q: int in [1, 3]:
		var ks := k.side(q)
		var z := hw + 0.02
		var g := TownProps.Geo.new()
		gable_end(g, UD, gh + uh, rise - 0.35, hw)
		ks.put(mat("plaster_ochre"), g)
		for yy: float in [gh + 0.12, gh + 1.35, gh + uh - 0.05]:
			ks.box(tim, Vector3(UD + 0.1, 0.22, 0.14), Vector3(0, yy, z))
		ks.box(tim, Vector3(UD * 0.5, 0.18, 0.12), Vector3(0, gh + uh + rise * 0.44, z))
		for i in 5:
			var x := lerpf(-UD * 0.5 + 0.1, UD * 0.5 - 0.1, i / 4.0)
			ks.box(tim, Vector3(0.2, uh, 0.14), Vector3(x, gh + uh * 0.5, z))
			if i > 0 and i < 4:
				var hh := (rise - 0.35) * (1.0 - absf(x) / (UD * 0.5)) - 0.1
				ks.box(tim, Vector3(0.18, hh, 0.12), Vector3(x, gh + uh + hh * 0.5, z))
		for sx: float in [-1.0, 1.0]:
			ks.beam(tim, Vector3(sx * UD * 0.25, gh + 1.4, z), Vector3(sx * (UD * 0.5 - 0.1), gh + uh - 0.2, z), 0.1, 0.16)
		window(ks, 0.0, gh + uh + 0.95, hw, 0.6, 0.8, false, false, tim)
	gable(I, bt, mat("roof_tile"), k.p(0, gh + uh - 0.3, 0), yaw + PI * 0.5, UD + 1.2, W + 1.4, rise + 0.45)
	chimney(k, 2.2, gh + uh + 1.6, gh + uh + 5.4, -0.9, 0.75)
	# Biển treo.
	var bx := W * 0.5 - 0.7
	k.beam(mat("iron"), Vector3(bx, gh - 0.35, hz + 0.1), Vector3(bx, gh - 0.35, hz + 1.35), 0.05, 0.06)
	k.beam(mat("iron"), Vector3(bx, gh - 0.95, hz + 0.05), Vector3(bx, gh - 0.4, hz + 0.75), 0.03, 0.04)
	TownProps.put(bt, mat("gold"), TownProps.jar_arrays("jug"), Transform3D(k.bs.scaled(Vector3.ONE * 0.8), k.p(bx, gh - 1.02, hz + 1.05)))
	k.cyl(mat("iron"), Vector3(bx, gh - 0.42, hz + 1.05), Vector3(bx, gh - 0.35, hz + 1.05), 0.02, 0.02, 5, false)


# ---------- Làng Đồi Nho: nhà thờ dòng tu, cổng vòm, vườn nho, thùng đạp nho ----------

## Nhà thờ dòng tu tường trắng kiểu thuộc địa Tây Ban Nha: mặt tiền uốn lượn có cửa vòm và cửa sổ tròn, tháp chuông vuông
## chóp vòm bên trái, dãy hiên cuốn có mái ngói dọc hông phải. W = cạnh khu nền trong (nền rộng hơn 3,2 m).
static func mission(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, W := 8.0) -> float:
	I.tag("mission")
	var yaw := atan2(face.x, face.y)
	var y := TownProps.ground_max(I, at, yaw, W + 3.0, W + 3.0)
	var ph := 0.6
	TownProps.platform(I, bt, Vector3(at.x, y, at.y), yaw, W + 3.2, W + 3.2, ph, mat("stone"), 3.6)
	var k := K.new(I, bt, Vector3(at.x, y + ph, at.y), yaw)
	var w := mat("whitewash")
	var tr := mat("sandstone")
	var tile := mat("roof_tile")
	var nw := 5.6
	var wh := 5.6
	var zb := -5.2
	var zf := 4.2
	var zl := zf - zb
	var zm := (zf + zb) * 0.5
	# Thân nhà thờ.
	# AF3: lòng nhà rỗng, vào được (scripts/hall_shell.gd). Mặt tiền dày 0,7 m giữ nguyên dáng uốn lượn phía trên.
	var t := HallShell.T
	var inn := HallShell.inner(Color(1.10, 1.07, 1.00))
	var top_y := wh - 0.1
	HallShell.wall(k, -3.1, 3.1, 0.0, 3.4, zf - 0.35, zf + 0.35, [HallShell.hole(0.0, 1.8, 0.0, 3.1, true, "door")], w, inn, tr)
	k.box(inn, Vector3(nw - t, wh - 3.4, 0.02), Vector3(0, (wh + 3.4) * 0.5, zf - 0.365))
	HallShell.wall(k.side(2), -nw * 0.5, nw * 0.5, 0.0, top_y, -zb - t, -zb, [], w, inn, tr, 0.55, tr)
	var rt: Array = [HallShell.hole(-2.4, 0.7, 1.2, 2.55), HallShell.hole(3.0, 0.7, 1.2, 2.55)]
	HallShell.wall(k.side(1), -zf + 0.35, -zb, 0.0, top_y, nw * 0.5 - t, nw * 0.5, rt, w, inn, tr, 0.55, tr)
	var lt: Array = []
	for x: float in [-3.6, -1.2, 1.2]:
		lt.append(HallShell.hole(x, 0.7, 2.7, 4.4, true, "stained"))
	HallShell.wall(k.side(3), zb, zf - 0.35, 0.0, top_y, nw * 0.5 - t, nw * 0.5, lt, w, inn, tr, 0.55, tr)
	HallShell.register(k, "nha_tho", "church", Rect2(-nw * 0.5 + t, zb + t, nw - t * 2.0, zl - 0.35 - t), 5.3,
		[{"x": 0.0, "z": zf, "w": 1.8, "h": 3.1, "t": 0.7}], Rect2(-W * 0.5 - 1.6, -W * 0.5 - 1.6, W + 3.2, W + 3.2), ph, 3.6)
	gable(I, bt, tile, k.p(0, wh - 0.1, zm - 0.3), yaw, nw + 1.0, zl - 0.2, 1.9)
	var ge := TownProps.Geo.new()
	gable_end(ge, nw, wh, 1.55, zb)
	k.put(w, ge)
	# Mặt tiền uốn lượn.
	var top: Array = [Vector2(-3.1, 5.9), Vector2(-2.7, 5.9), Vector2(-2.55, 6.35), Vector2(-2.25, 6.7), Vector2(-1.8, 6.9), Vector2(-1.45, 6.95), Vector2(-1.4, 7.4), Vector2(-1.15, 7.85), Vector2(-0.7, 8.15), Vector2(0.0, 8.28)]
	for i in range(top.size() - 2, -1, -1):
		top.append(Vector2(-(top[i] as Vector2).x, (top[i] as Vector2).y))
	var fg := TownProps.Geo.new()
	silhouette(fg, top, 3.4, zf - 0.35, zf + 0.35)
	k.put(w, fg)
	k.col(Vector3(6.2, 3.2, 0.7), Vector3(0, 5.0, zf))
	for i in top.size() - 1:
		var a: Vector2 = top[i]
		var b: Vector2 = top[i + 1]
		if a.distance_to(b) > 0.05:
			k.beam(tr, Vector3(a.x, a.y + 0.03, zf), Vector3(b.x, b.y + 0.03, zf), 0.86, 0.14)
	var z1 := zf + 0.35
	for sx: float in [-1.0, 1.0]:
		k.box(tr, Vector3(0.34, 3.5, 0.2), Vector3(sx * 1.5, 1.75, z1 + 0.08), 0.02)
		k.box(tr, Vector3(0.5, 0.18, 0.3), Vector3(sx * 1.5, 3.55, z1 + 0.1), 0.02)
		k.lathe(tr, "ah_finial", FINIAL, 8, Vector3(sx * 1.5, 3.95, z1 + 0.1), 0.9)
		k.box(tr, Vector3(0.4, 5.8, 0.16), Vector3(sx * 2.85, 2.9, z1 + 0.03), 0.02)
	k.box(tr, Vector3(3.6, 0.22, 0.34), Vector3(0, 3.76, z1 + 0.1), 0.03)
	k.cyl(tr, Vector3(0, 5.25, z1 - 0.02), Vector3(0, 5.25, z1 + 0.14), 0.78, 0.78, 16)
	k.cyl(mat("glass"), Vector3(0, 5.25, z1), Vector3(0, 5.25, z1 + 0.18), 0.56, 0.56, 16)
	for i in 4:
		k.box(tr, Vector3(1.1, 0.07, 0.05), Vector3(0, 5.25, z1 + 0.19), 0.0, Basis(Vector3.BACK, PI * 0.25 * i))
	k.box(mat("hole"), Vector3(0.6, 0.7, 0.05), Vector3(0, 7.15, z1 + 0.0))
	k.cyl(mat("hole"), Vector3(0, 7.5, z1 - 0.03), Vector3(0, 7.5, z1 + 0.025), 0.3, 0.3, 12)
	# Tháp chuông.
	var s := 2.4
	var kt := k.at(Vector3(-4.0, 0, zf - 0.75))
	var th := 8.2
	kt.solid(w, Vector3(s, th, s), Vector3(0, th * 0.5, 0))
	kt.box(tr, Vector3(s + 0.14, 0.55, s + 0.14), Vector3(0, 0.27, 0), 0.03)
	for yy: float in [5.3, th]:
		kt.box(tr, Vector3(s + 0.3, 0.2, s + 0.3), Vector3(0, yy, 0), 0.03)
	var bg := TownProps.Geo.new()
	var bh := 2.3
	for q in 4:
		var one := TownProps.Geo.new()
		arch_wall(one, -0.68, 0.68, th + 1.35, th + bh, s * 0.5 - 0.42, s * 0.5, 8)
		bg.add(one.arr(), Transform3D(Basis(Vector3.UP, q * PI * 0.5), Vector3.ZERO))
		var kq := kt.side(q)
		window(kq, 0.0, 3.6, s * 0.5, 0.45, 0.9, true)
		window(kq, 0.0, 6.7, s * 0.5, 0.45, 0.8, true)
	kt.put(w, bg)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kt.box(w, Vector3(0.52, bh, 0.52), Vector3(sx * (s * 0.5 - 0.26), th + bh * 0.5, sz * (s * 0.5 - 0.26)))
			kt.lathe(tr, "ah_urn", URN, 8, Vector3(sx * (s * 0.5 - 0.1), th + bh + 0.1, sz * (s * 0.5 - 0.1)), 0.8)
	kt.col(Vector3(s, bh, s), Vector3(0, th + bh * 0.5, 0))
	kt.bell(Vector3(0, th + 0.55, 0), 0.62)
	kt.box(mat("wood_dark"), Vector3(s - 0.2, 0.14, 0.14), Vector3(0, th + 1.55, 0))
	kt.box(tr, Vector3(s + 0.4, 0.22, s + 0.4), Vector3(0, th + bh, 0), 0.04)
	kt.lathe(mat("terracotta"), "ah_mission_dome", [Vector2(1.12, 0.0), Vector2(1.12, 0.3), Vector2(1.08, 0.36), Vector2(0.98, 0.78), Vector2(0.74, 1.12), Vector2(0.4, 1.33), Vector2(0.2, 1.4),
		Vector2(0.2, 1.4), Vector2(0.2, 1.75), Vector2(0.26, 1.8), Vector2(0.0, 2.15)], 16, Vector3(0, th + bh + 0.1, 0))
	vane(kt, Vector3(0, th + bh + 2.05, 0), 0.75, false)
	# Dãy hiên cuốn dọc hông phải.
	var ax := 5.15
	var nb := 4
	var za := zb + 0.25
	var zz := zf - 0.55
	var ks := k.side(1)          # mặt +X của nhà: x' = -z
	var ag := TownProps.Geo.new()
	for i in nb + 1:
		var z := lerpf(za, zz, float(i) / nb)
		if i == 0 or i == nb:
			k.solid(w, Vector3(0.44, 3.2, 0.44), Vector3(ax, 1.6, z), 0.02)
		else:
			stone_column(k, Vector3(ax, 0, z), 2.0, 0.17, tr)
			k.box(w, Vector3(0.36, 1.2, 0.4), Vector3(ax, 2.6, z))
			k.col_cyl(Vector3(ax, 0, z), 0.2, 3.2)
		if i < nb:
			var zn := lerpf(za, zz, float(i + 1) / nb)
			arch_wall(ag, -zn + (0.22 if i == nb - 1 else 0.2), -z - (0.22 if i == 0 else 0.2), 2.0, 3.2, ax - 0.18, ax + 0.18, 8)
	ks.put(w, ag)
	# Hai đầu hiên cũng là vòm cuốn, phía trên xây kín tới mái.
	var eg := TownProps.Geo.new()
	for z: float in [za, zz]:
		arch_wall(eg, nw * 0.5, ax - 0.22, 2.0, 3.2, z - 0.18, z + 0.18, 8)
		for q: float in [-0.18, 0.18]:
			var nn := Vector3(0, 0, signf(q))
			eg.tri(Vector3(nw * 0.5, 3.2, z + q), Vector3(ax, 3.2, z + q), Vector3(nw * 0.5, 4.08, z + q), nn, nn, nn)
	k.put(w, eg)
	var lg := TownProps.Geo.new()
	var e0 := Vector3(ax + 0.55, 3.12, za - 0.5)
	var e1 := Vector3(ax + 0.55, 3.12, zz + 0.4)
	var r0 := Vector3(nw * 0.5, 4.25, za - 0.5)
	var r1 := Vector3(nw * 0.5, 4.25, zz + 0.4)
	fq(lg, e0, e1, r1, r0, Vector3(1, 2, 0))
	k.put(tile, lg)
	var lw := TownProps.Geo.new()
	var dn := Vector3(0, -0.14, 0)
	fq(lw, e0 + dn, e1 + dn, r1 + dn, r0 + dn, Vector3(-1, -2, 0))
	fq(lw, e0, e1, e1 + dn, e0 + dn, Vector3(1, 0, 0))
	fq(lw, e0, r0, r0 + dn, e0 + dn, Vector3(0, 0, -1))
	fq(lw, e1, r1, r1 + dn, e1 + dn, Vector3(0, 0, 1))
	k.put(mat("wood_dark"), lw)
	var cs := ConvexPolygonShape3D.new()
	cs.points = PackedVector3Array([e0 + dn, e1 + dn, r0 + dn, r1 + dn, e0, e1, r0, r1])
	I._add_shape(cs, Transform3D(k.bs, k.o))
	arch_door(ks, 0.4, 0.0, nw * 0.5, 1.1, 2.3)
	for x: float in [-1.6, 1.4]:
		window(ks, x, 4.75, nw * 0.5, 0.6, 0.5, true)
	return y


## Cổng vòm tường trắng ba lối: lối giữa cao có gác chuông nhỏ phía trên, hai lối bên thấp, tường bao mũ đá hai bên.
## Trụ đúng chỗ cổng cũ (lối giữa thoáng 3 m).
static func mission_gate(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, wing := 6.0) -> float:
	I.tag("mission_gate")
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var y := TownProps.ground_max(I, at, yaw, 11.0, 2.0)
	TownProps.paving(bt, I, at, yaw, 11.5, 3.0, 2.9)
	var k := K.new(I, bt, Vector3(at.x, y, at.y), yaw)
	var w := mat("whitewash")
	var tr := mat("sandstone")
	var d := 0.42
	for e: Array in [[-1.95, 2.7], [1.95, 2.7], [-4.75, 2.2], [4.75, 2.2]]:
		var x: float = e[0]
		var ht: float = e[1]
		k.box(tr, Vector3(1.0, 0.6, d * 2.0 + 0.18), Vector3(x, 0.15, 0), 0.04)
		k.solid(w, Vector3(0.82, ht, d * 2.0), Vector3(x, ht * 0.5, 0), 0.03)
		k.box(tr, Vector3(0.94, 0.14, d * 2.0 + 0.12), Vector3(x, ht - 0.05, 0), 0.02)
	var g := TownProps.Geo.new()
	arch_wall(g, -1.54, 1.54, 2.7, 4.75, -d, d, 12)
	for sx: float in [-1.0, 1.0]:
		var a := sx * 2.36
		var b := sx * 4.34
		arch_wall(g, minf(a, b), maxf(a, b), 2.2, 3.5, -d, d, 8)
	k.put(w, g)
	for sx: float in [-1.0, 1.0]:
		k.box(w, Vector3(0.82, 2.05, d * 2.0), Vector3(sx * 1.95, 3.725, 0))
		k.box(w, Vector3(0.82, 1.3, d * 2.0), Vector3(sx * 4.75, 2.85, 0))
		k.box(tr, Vector3(3.0, 0.16, d * 2.0 + 0.24), Vector3(sx * 3.7, 3.56, 0), 0.03)
		k.col(Vector3(2.8, 0.5, d * 2.0), Vector3(sx * 3.35, 3.4, 0))
		gate_ball(k, Vector3(sx * 4.75, 3.62, 0), 0.6)
		k.box(w, Vector3(0.4, 1.5, 0.6), Vector3(sx * 0.68, 5.5, 0))
	k.col(Vector3(4.7, 0.6, d * 2.0), Vector3(0, 4.55, 0))
	k.box(tr, Vector3(4.95, 0.18, d * 2.0 + 0.26), Vector3(0, 4.82, 0), 0.03)
	# Gác chuông nhỏ trên lối giữa.
	var g2 := TownProps.Geo.new()
	arch_wall(g2, -0.48, 0.48, 5.75, 6.5, -0.3, 0.3, 8)
	for sx: float in [-1.0, 1.0]:
		var pts := [Vector2(0.88, 5.75), Vector2(1.15, 5.35), Vector2(1.6, 5.05), Vector2(2.1, 4.9)]
		if sx < 0.0:
			pts = [Vector2(-2.1, 4.9), Vector2(-1.6, 5.05), Vector2(-1.15, 5.35), Vector2(-0.88, 5.75)]
		silhouette(g2, pts, 4.85, -0.3, 0.3)
		k.box(w, Vector3(0.4, 0.3, 0.6), Vector3(sx * 0.68, 6.35, 0))
	k.put(w, g2)
	k.box(tr, Vector3(2.0, 0.14, 0.76), Vector3(0, 6.55, 0), 0.03)
	pediment(k, 0.0, 6.62, -0.1, 1.8, 0.6, w)
	k.bell(Vector3(0, 5.02, 0), 0.42)
	k.box(mat("wood_dark"), Vector3(1.0, 0.1, 0.12), Vector3(0, 5.72, 0))
	k.col(Vector3(1.8, 1.8, 0.6), Vector3(0, 5.7, 0))
	# Tường bao hai bên, mũ đá.
	for sx: float in [-1.0, 1.0]:
		var w0 := at + Vector2(bs.x.x, bs.x.z) * sx * 5.1
		var w1 := at + Vector2(bs.x.x, bs.x.z) * sx * (5.2 + wing)
		TownProps.low_wall(I, bt, w0, w1, 1.7, w, true)
	return y


static func gate_ball(k: K, c: Vector3, s: float) -> void:
	k.lathe(mat("sandstone"), "stone_ball", BALL, 12, c, s)


## Bể nước đá nhỏ giữa sân nhà thờ: chân tiện, chậu vỏ sò, mặt nước.
static func patio_basin(I: Island, bt: GeoKit.Batch, at: Vector2, yaw: float) -> void:
	I.tag("patio_basin")
	var k := K.new(I, bt, Vector3(at.x, I.height_local(at.x, at.y), at.y), yaw)
	var st := mat("sandstone")
	k.box(st, Vector3(1.0, 0.3, 1.0), Vector3(0, 0.03, 0), 0.04)
	k.lathe(st, "ah_basin", [Vector2(0.3, 0.15), Vector2(0.18, 0.3), Vector2(0.16, 0.6), Vector2(0.24, 0.7), Vector2(0.5, 0.86), Vector2(0.58, 1.0), Vector2(0.58, 1.0), Vector2(0.5, 1.0), Vector2(0.5, 1.0), Vector2(0.42, 0.9), Vector2(0.0, 0.86)], 14, Vector3.ZERO)
	k.cyl(mat("water"), Vector3(0, 0.94, 0), Vector3(0, 0.96, 0), 0.47, 0.47, 14)
	k.col(Vector3(1.0, 0.36, 1.0), Vector3(0, 0.0, 0))
	k.col_cyl(Vector3(0, 0.1, 0), 0.56, 0.9)


## Thùng đạp nho: nửa thùng gỗ lớn đai sắt, đầy nho.
static func grape_vat(I: Island, bt: GeoKit.Batch, small: GeoKit.Batch, at: Vector2, rng: RandomNumberGenerator) -> void:
	I.tag("grape_vat")
	var k := K.new(I, bt, Vector3(at.x, I.height_local(at.x, at.y), at.y), rng.randf() * TAU)
	k.lathe(mat("wood"), "ah_vat", [Vector2(1.02, -0.1), Vector2(1.16, 0.85), Vector2(1.16, 0.85), Vector2(1.06, 0.85), Vector2(1.06, 0.85), Vector2(1.03, 0.62)], 18, Vector3.ZERO)
	for e: Array in [[0.16, 1.07], [0.62, 1.14]]:
		k.cyl(mat("iron"), Vector3(0, float(e[0]), 0), Vector3(0, float(e[0]) + 0.08, 0), float(e[1]), float(e[1]) + 0.012, 18, false)
	k.cyl(mat("grape"), Vector3(0, 0.6, 0), Vector3(0, 0.66, 0), 1.05, 1.0, 16)
	for i in 26:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.92
		var q := k.p(cos(a) * r, 0.64, sin(a) * r)
		b_grape(small, q, rng.randf_range(0.09, 0.14))
	k.col_cyl(Vector3.ZERO, 1.16, 0.9)


## Một chùm nho nhỏ: chóp sáu cạnh hai tầng.
static func b_grape(bt: GeoKit.Batch, q: Vector3, r: float) -> void:
	bt.cyl(mat("grape"), q, q + Vector3(0, r * 0.75, 0), r, r * 0.55, 6, true)


## Máy ép nho: bệ gỗ, lồng nan, trục vít, tay quay.
static func wine_press(I: Island, bt: GeoKit.Batch, at: Vector2, yaw: float) -> void:
	I.tag("wine_press")
	var k := K.new(I, bt, Vector3(at.x, I.height_local(at.x, at.y), at.y), yaw)
	var w := mat("wood_dark")
	k.box(w, Vector3(1.6, 0.3, 1.6), Vector3(0, 0.25, 0), 0.03)
	for sx: float in [-1.0, 1.0]:
		k.box(w, Vector3(0.24, 2.4, 0.3), Vector3(sx * 0.82, 1.2, 0), 0.03)
	k.box(w, Vector3(2.1, 0.34, 0.36), Vector3(0, 2.35, 0), 0.04)
	for i in 16:
		var a := TAU * i / 16.0
		k.box(mat("wood"), Vector3(0.16, 0.95, 0.04), Vector3(sin(a) * 0.55, 0.88, cos(a) * 0.55), 0.0, Basis(Vector3.UP, a))
	for yy: float in [0.55, 1.2]:
		k.cyl(mat("iron"), Vector3(0, yy, 0), Vector3(0, yy + 0.07, 0), 0.59, 0.59, 16, false)
	k.cyl(mat("grape"), Vector3(0, 1.15, 0), Vector3(0, 1.2, 0), 0.53, 0.53, 14)
	k.cyl(w, Vector3(0, 1.2, 0), Vector3(0, 1.34, 0), 0.5, 0.5, 14)
	k.cyl(mat("iron"), Vector3(0, 1.34, 0), Vector3(0, 2.75, 0), 0.07, 0.07, 8)
	k.box(w, Vector3(1.7, 0.1, 0.1), Vector3(0, 1.72, 0), 0.0, Basis(Vector3.UP, 0.6))
	k.col(Vector3(1.9, 2.5, 1.6), Vector3(0, 1.25, 0))


# ---------- Luống nho nhìn gần ----------

const VINE_CHUNK := 24.0      # cạnh ô gộp cụm lá (mét)
const VINE_NEAR := 40.0       # quá xa chừng này thì chỉ còn ống lá của luống
static var _vine_clump: ArrayMesh = null


## Một cụm lá dài ~0,95 m dọc trục Z phủ quanh luống, mỗi bên treo một chùm nho. 44 tam giác lá + 60 tam giác quả.
static func _vine_mesh() -> ArrayMesh:
	if _vine_clump != null:
		return _vine_clump
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown := Vector3(0, 0.8, 0)
	for i in 22:
		var a := TAU * i / 22.0 * 5.0 + rng.randf_range(-0.25, 0.25)
		var z := -0.44 + 0.88 * i / 21.0
		var p := Vector3(sin(a) * 0.38, 0.98 + cos(a) * 0.44, z)
		TreeMesh._card(st, p, rng.randf_range(0.5, 0.7), Vector3(crown.x, crown.y, z), rng, clampf(0.62 + (p.y - 0.6) * 0.45, 0.5, 1.0))
	for sx: float in [-1.0, 1.0]:
		var c := Vector3(sx * 0.42, 0.78, sx * 0.2)
		var prof := [Vector2(0.035, 0.0), Vector2(0.075, -0.045), Vector2(0.06, -0.14), Vector2(0.006, -0.24)]
		for r in 3:
			var q0: Vector2 = prof[r]
			var q1: Vector2 = prof[r + 1]
			for i in 6:
				var a0 := TAU * i / 6.0
				var a1 := TAU * (i + 1) / 6.0
				var v := [Vector3(cos(a0) * q0.x, q0.y, sin(a0) * q0.x), Vector3(cos(a1) * q0.x, q0.y, sin(a1) * q0.x), Vector3(cos(a1) * q1.x, q1.y, sin(a1) * q1.x), Vector3(cos(a0) * q1.x, q1.y, sin(a0) * q1.x)]
				var u := [Vector2(i * 2.0, -q0.y * 22.0), Vector2(i * 2.0 + 2.0, -q0.y * 22.0), Vector2(i * 2.0 + 2.0, -q1.y * 22.0), Vector2(i * 2.0, -q1.y * 22.0)]
				for k: int in ([0, 1, 2, 0, 2, 3] if r < 2 else [0, 1, 2]):
					st.set_color(Color(1, 1, 1, 0))
					st.set_normal(Vector3((v[k] as Vector3).x, -0.02, (v[k] as Vector3).z).normalized())
					st.set_uv(u[k])
					st.add_vertex(c + (v[k] as Vector3))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/vine_leaf.gdshader")
	m.set_shader_parameter("tex", TreeMesh._leaf_tex())
	_vine_clump = st.commit()
	_vine_clump.surface_set_material(0, m)
	return _vine_clump


## Rải cụm lá theo ô VINE_CHUNK, mỗi ô một MultiMesh chỉ hiện khi đứng gần.
static func vine_leaves(I: Island, xfs: Array[Transform3D]) -> void:
	var cells := {}
	for xf in xfs:
		var key := Vector2i(floori(xf.origin.x / VINE_CHUNK), floori(xf.origin.z / VINE_CHUNK))
		if not cells.has(key):
			cells[key] = [] as Array[Transform3D]
		(cells[key] as Array[Transform3D]).append(xf)
	for key: Vector2i in cells:
		var arr: Array[Transform3D] = cells[key]
		var o := Vector3((key.x + 0.5) * VINE_CHUNK, arr[0].origin.y, (key.y + 0.5) * VINE_CHUNK)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _vine_mesh()
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, Transform3D(arr[i].basis, arr[i].origin - o))
		var mi := MultiMeshInstance3D.new()
		mi.name = "VineLeaves"
		mi.multimesh = mm
		mi.position = o
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = VINE_NEAR
		I.add_child(mi)
