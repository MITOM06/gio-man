class_name HallKit
extends RefCounted
## AF3 (27/12): nội thất Âu thế kỷ 17–18 cho các công trình vào được (scripts/halls.gd): toà thị chính, nhà thờ, nhà hội.
## Mọi món dựng trong khung của phòng: gốc ở giữa sàn nhà, +Z ra cửa chính, +X sang phải khi đứng trong nhà nhìn ra... (khung
## EuroProps.K của toà nhà). Mỗi món tự ghi va chạm + chỗ chắn đường đi; chỗ làm việc của người ghi vào `stations`.
## Việc dựng chia thành nhiều bước ngắn (steps()), Halls chạy mỗi khung một bước.

const WAX := Color(0.93, 0.88, 0.74)

static var _tools := {}


# ---------- Vật liệu ----------

static func mt(kind: String) -> Material:
	match kind:
		"marble_w":
			return GeoKit.flat("af3_marble_w", Color(0.78, 0.74, 0.66), 0.28)
		"marble_b":
			return GeoKit.flat("af3_marble_b", Color(0.13, 0.12, 0.12), 0.24)
		"slab_a":
			return GeoKit.flat("af3_slab_a", Color(0.56, 0.51, 0.44), 0.6)
		"slab_b":
			return GeoKit.flat("af3_slab_b", Color(0.45, 0.33, 0.27), 0.6)
		"baize":
			return GeoKit.flat("af3_baize", Color(0.07, 0.25, 0.14), 1.0)
		"velvet":
			return GeoKit.flat("af3_velvet", Color(0.42, 0.05, 0.07), 1.0, 0.0, 0.0, true)
		"linen":
			return GeoKit.flat("af3_linen", Color(0.90, 0.88, 0.82), 0.95, 0.0, 0.0, true)
		"paper":
			return GeoKit.flat("af3_paper", Color(0.88, 0.81, 0.64), 0.95)
		"ink":
			return GeoKit.flat("af3_ink", Color(0.08, 0.06, 0.05), 0.8)
		"wax":
			return GeoKit.flat("af3_wax", WAX, 0.5, 0.0, 0.08)
		"flame":
			return GeoKit.flat("af3_flame", Color(1.0, 0.66, 0.26), 1.0, 0.0, 3.4)
		"ember":
			return GeoKit.flat("af3_ember", Color(1.0, 0.27, 0.06), 1.0, 0.0, 2.2)
		"leather":
			return GeoKit.flat("af3_leather", Color(0.30, 0.13, 0.07), 0.55)
		"book0":
			return GeoKit.flat("af3_book0", Color(0.32, 0.15, 0.08), 0.7)
		"book1":
			return GeoKit.flat("af3_book1", Color(0.22, 0.08, 0.07), 0.7)
		"book2":
			return GeoKit.flat("af3_book2", Color(0.12, 0.18, 0.13), 0.7)
		"book3":
			return GeoKit.flat("af3_book3", Color(0.55, 0.44, 0.28), 0.8)
		"slate_board":
			return GeoKit.flat("af3_board", Color(0.075, 0.09, 0.085), 0.9)
		"sack":
			return GeoKit.flat("af3_sack", Color(0.60, 0.50, 0.34), 1.0)
		"cloth_b":
			return GeoKit.flat("af3_cloth_b", Color(0.17, 0.25, 0.42), 0.95)
		"cloth_g":
			return GeoKit.flat("af3_cloth_g", Color(0.34, 0.40, 0.22), 0.95)
		"dial":
			return GeoKit.flat("af3_dial", Color(0.90, 0.87, 0.76), 0.5)
		"soot":
			return TownProps.mat("soot")
	return EuroProps.mat(kind)


# ---------- Phòng đang dựng ----------

class R:
	var b := GeoKit.Batch.new()              # đồ lớn: có bóng
	var s := GeoKit.Batch.new()              # đồ nhỏ: không bóng, đứng gần mới hiện
	var fire := GeoKit.Batch.new()           # ngọn nến
	var body: StaticBody3D
	var root: Node3D
	var room := Rect2()
	var h := 3.0
	var rects: Array = []                    # [tâm Vector2, nửa cỡ Vector2, yaw]: người không đi vào
	var levels: Array = []                   # [Rect2, cao]: bục thấp
	var areas: Array = []                    # Rect2: phần sàn đi được
	var stations: Array = []                 # chỗ làm việc của người trong nhà
	var pts := {}                            # điểm người chơi tương tác
	var lights: Array = []                   # {p, e, r, c, k}
	var movers: Array = []                   # đồng hồ, cân
	var labels: Array = []                   # Label3D cập nhật theo ngày
	var rng := RandomNumberGenerator.new()

	func at(x: float, z: float, yaw := 0.0, y := 0.0) -> F:
		var f := F.new()
		f.r = self
		f.o = Vector3(x, y, z)
		f.yaw = yaw
		f.bs = Basis(Vector3.UP, yaw)
		return f

	func solid(size: Vector3, xf: Transform3D, yaw: float, note := true) -> void:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = size
		cs.shape = bx
		cs.transform = xf
		body.add_child(cs)
		if note and xf.origin.y - size.y * 0.5 < 1.7:
			rects.append([Vector2(xf.origin.x, xf.origin.z), Vector2(size.x, size.z) * 0.5, yaw])

	func level(x: float, z: float) -> float:
		var y := 0.0
		for l: Array in levels:
			if (l[0] as Rect2).has_point(Vector2(x, z)):
				y = maxf(y, float(l[1]))
		return y


## Khung đặt một món: +Z là mặt trước của món.
class F:
	var r: R
	var o := Vector3.ZERO
	var bs := Basis()
	var yaw := 0.0

	func p(v: Vector3) -> Vector3:
		return o + bs * v

	func sub(v: Vector3, y := 0.0) -> F:
		var f := F.new()
		f.r = r
		f.o = p(v)
		f.yaw = yaw + y
		f.bs = Basis(Vector3.UP, f.yaw)
		return f

	func box(m: Material, size: Vector3, c: Vector3, bevel := 0.012, extra := Basis()) -> void:
		r.b.box(m, size, Transform3D(bs * extra, p(c)), bevel)

	func sbox(m: Material, size: Vector3, c: Vector3, extra := Basis()) -> void:
		r.s.box(m, size, Transform3D(bs * extra, p(c)), 0.0)

	func cyl(m: Material, a: Vector3, c: Vector3, r0: float, r1: float, seg := 8, small := false) -> void:
		(r.s if small else r.b).cyl(m, p(a), p(c), r0, r1, seg, true)

	func beam(m: Material, a: Vector3, c: Vector3, w: float, ht: float) -> void:
		r.b.beam(m, p(a), p(c), w, ht, 0.008)

	func lathe(m: Material, key: String, prof: Array, seg: int, c: Vector3, small := false, extra := Basis()) -> void:
		TownProps.put(r.s if small else r.b, m, TownProps.lathe(key, prof, seg), Transform3D(bs * extra, p(c)))

	func put(m: Material, g: TownProps.Geo, small := false) -> void:
		TownProps.put(r.s if small else r.b, m, g.arr(), Transform3D(bs, o))

	func model(path: String, c: Vector3, s: float, y := 0.0) -> void:
		r.b.model(path, Transform3D((bs * Basis(Vector3.UP, y)).scaled(Vector3.ONE * s), p(c)))

	func solid(size: Vector3, c: Vector3, note := true) -> void:
		r.solid(size, Transform3D(bs, p(c)), yaw, note)

	func light(c: Vector3, e: float, rg: float, k := "nen") -> void:
		r.lights.append({"p": p(c), "e": e, "r": rg, "k": k})

	## Chỗ làm việc: gốc người ở `c` quay `turn` so với khung; `side` = lối bước vào (cũng toạ độ khung).
	func station(kind: String, c: Vector3, turn: float, side: Vector3, extra := {}) -> Dictionary:
		var st := {"kind": kind, "pos": p(c), "yaw": yaw + turn, "stand": p(side), "user": null}
		st.merge(extra)
		r.stations.append(st)
		return st


# ---------- Đồ nhỏ ----------

static func candle(f: F, c: Vector3, h := 0.15, r := 0.013, lit := true) -> void:
	f.cyl(mt("wax"), c, c + Vector3(0, h, 0), r, r * 0.92, 6, true)
	if lit:
		TownProps.put(f.r.fire, mt("flame"), TownProps.lathe("af3_flame", [Vector2(0, 0), Vector2(0.007, 0.006), Vector2(0.0085, 0.016), Vector2(0.005, 0.034), Vector2(0, 0.052)], 6), Transform3D(Basis(), f.p(c + Vector3(0, h + 0.006, 0))))


static func candlestick(f: F, c: Vector3, h := 0.22, m := "bronze", lit := true) -> void:
	f.lathe(mt(m), "af3_cstick_%.2f" % h, [Vector2(0.06, 0), Vector2(0.06, 0.012), Vector2(0.018, 0.03), Vector2(0.012, h * 0.5), Vector2(0.02, h * 0.55), Vector2(0.012, h * 0.62), Vector2(0.014, h - 0.03), Vector2(0.032, h - 0.02), Vector2(0.032, h), Vector2(0.0, h)], 8, c, true)
	candle(f, c + Vector3(0, h, 0), 0.14, 0.013, lit)


static func book(f: F, c: Vector3, k: int, open := false, turn := 0.0) -> void:
	var e := Basis(Vector3.UP, turn)
	if open:
		for sx: float in [-1.0, 1.0]:
			f.sbox(mt("paper"), Vector3(0.17, 0.022, 0.25), c + e * Vector3(sx * 0.088, 0.016, 0), e * Basis(Vector3.BACK, sx * 0.05))
		f.sbox(mt("book%d" % (k % 4)), Vector3(0.38, 0.008, 0.27), c + Vector3(0, 0.004, 0), e)
		for i in 7:
			for sx: float in [-1.0, 1.0]:
				f.sbox(mt("ink"), Vector3(0.12 - 0.03 * float((i * 5 + k) % 3), 0.001, 0.006), c + e * Vector3(sx * 0.09, 0.0285, -0.09 + i * 0.028), e * Basis(Vector3.BACK, sx * 0.05))
	else:
		f.sbox(mt("book%d" % (k % 4)), Vector3(0.19, 0.05, 0.26), c + Vector3(0, 0.025, 0), e)
		f.sbox(mt("paper"), Vector3(0.18, 0.036, 0.262), c + e * Vector3(0.008, 0.025, 0), e)


static func inkwell(f: F, c: Vector3) -> void:
	f.cyl(mt("iron"), c, c + Vector3(0, 0.045, 0), 0.028, 0.022, 8, true)
	f.cyl(mt("linen"), c + Vector3(0.004, 0.04, 0), c + Vector3(0.05, 0.22, -0.03), 0.002, 0.006, 4, true)


static func papers(f: F, c: Vector3, n: int) -> void:
	for i in n:
		f.sbox(mt("paper"), Vector3(0.20, 0.004, 0.28), c + Vector3(0.012 * sin(i * 2.7), 0.003 + 0.004 * i, 0.01 * cos(i * 1.9)), Basis(Vector3.UP, 0.18 * sin(i * 4.1)))


# ---------- Bàn ghế ----------

static func leg(f: F, c: Vector3, h: float, m: Material) -> void:
	f.lathe(m, "af3_leg_%.2f" % h, [Vector2(0.035, 0), Vector2(0.04, 0.04), Vector2(0.025, 0.09), Vector2(0.022, h * 0.35), Vector2(0.038, h * 0.5), Vector2(0.022, h * 0.62), Vector2(0.03, h * 0.78), Vector2(0.036, h * 0.8), Vector2(0.036, h)], 7, c)


static func table(f: F, w: float, d: float, h := 0.76, cloth := "", m := "wood_dark") -> void:
	var wd := mt(m)
	f.box(wd, Vector3(w, 0.045, d), Vector3(0, h - 0.0225, 0), 0.012)
	f.box(wd, Vector3(w - 0.12, 0.07, d - 0.12), Vector3(0, h - 0.08, 0), 0.005)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			leg(f, Vector3(sx * (w * 0.5 - 0.09), 0, sz * (d * 0.5 - 0.09)), h - 0.08, wd)
		f.box(wd, Vector3(0.05, 0.05, d - 0.18), Vector3(sx * (w * 0.5 - 0.09), 0.10, 0), 0.008)
	f.box(wd, Vector3(w - 0.18, 0.05, 0.05), Vector3(0, 0.10, 0), 0.008)
	if cloth != "":
		f.box(mt(cloth), Vector3(w + 0.03, 0.12, d + 0.03), Vector3(0, h - 0.054, 0), 0.012)
	f.solid(Vector3(w, h, d), Vector3(0, h * 0.5, 0))


## Ghế: gốc khung = chỗ đặt gốc người ngồi (mặt ghế nằm phía sau -Z 0,3 m), người quay mặt về +Z.
static func chair(f: F, arms := true, seat := "leather") -> void:
	var wd := mt("wood_dark")
	var cz := -0.32
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			f.box(wd, Vector3(0.045, 0.42, 0.045), Vector3(sx * 0.235, 0.21, cz + sz * 0.19), 0.006)
		f.box(wd, Vector3(0.045, 0.80, 0.045), Vector3(sx * 0.235, 0.80, cz - 0.215), 0.006, Basis(Vector3.RIGHT, -0.06))
		if arms:
			f.box(wd, Vector3(0.045, 0.24, 0.045), Vector3(sx * 0.255, 0.55, cz + 0.17), 0.006)
			f.box(wd, Vector3(0.06, 0.035, 0.44), Vector3(sx * 0.258, 0.675, cz - 0.01), 0.01)
		f.box(wd, Vector3(0.03, 0.03, 0.34), Vector3(sx * 0.235, 0.12, cz), 0.004)
	f.box(wd, Vector3(0.50, 0.05, 0.43), Vector3(0, 0.40, cz), 0.008)
	f.box(mt(seat), Vector3(0.46, 0.045, 0.40), Vector3(0, 0.44, cz), 0.02)
	f.box(mt(seat), Vector3(0.42, 0.52, 0.04), Vector3(0, 0.88, cz - 0.205), 0.015, Basis(Vector3.RIGHT, -0.06))
	f.box(wd, Vector3(0.56, 0.07, 0.055), Vector3(0, 1.20, cz - 0.24), 0.02)
	f.solid(Vector3(0.54, 0.46, 0.42), Vector3(0, 0.23, cz - 0.02))
	f.solid(Vector3(0.54, 0.80, 0.07), Vector3(0, 0.82, cz - 0.23), false)


## Ghế dài tựa lưng (ghế chờ, ghế nhà thờ). Gốc = hàng chân người ngồi, dài w theo X.
static func bench(f: F, w: float, back := true, m := "wood_dark") -> void:
	var wd := mt(m)
	var cz := -0.32
	f.box(wd, Vector3(w, 0.045, 0.38), Vector3(0, 0.448, cz), 0.012)
	f.box(wd, Vector3(w - 0.1, 0.10, 0.03), Vector3(0, 0.375, cz + 0.13), 0.005)
	for sx: float in [-1.0, 1.0]:
		var x := sx * (w * 0.5 - 0.03)
		if back:
			f.box(wd, Vector3(0.06, 0.98, 0.10), Vector3(x, 0.49, cz - 0.20), 0.012, Basis(Vector3.RIGHT, -0.05))
			f.box(wd, Vector3(0.06, 0.44, 0.40), Vector3(x, 0.22, cz), 0.012)
			f.box(wd, Vector3(0.07, 0.05, 0.36), Vector3(x, 0.64, cz - 0.02), 0.015)
			f.box(wd, Vector3(0.05, 0.20, 0.05), Vector3(x, 0.54, cz + 0.12), 0.008)
		else:
			f.box(wd, Vector3(0.07, 0.43, 0.30), Vector3(sx * (w * 0.5 - 0.18), 0.215, cz), 0.012)
	if back:
		f.box(wd, Vector3(w - 0.08, 0.30, 0.03), Vector3(0, 0.78, cz - 0.20), 0.008, Basis(Vector3.RIGHT, -0.05))
		f.box(wd, Vector3(w, 0.06, 0.07), Vector3(0, 0.97, cz - 0.215), 0.02)
	f.solid(Vector3(w, 0.47, 0.42), Vector3(0, 0.235, cz))
	if back:
		f.solid(Vector3(w, 0.55, 0.08), Vector3(0, 0.72, cz - 0.21), false)


## Bàn cao mặt nghiêng của thư lại: người đứng ở z = -0,52 quay mặt về +Z.
static func high_desk(f: F, k: int) -> void:
	var wd := mt("wood_dark")
	for sx: float in [-1.0, 1.0]:
		f.box(wd, Vector3(0.055, 1.00, 0.055), Vector3(sx * 0.46, 0.50, -0.22), 0.008)
		f.box(wd, Vector3(0.055, 1.12, 0.055), Vector3(sx * 0.46, 0.56, 0.22), 0.008)
		f.box(wd, Vector3(0.04, 0.05, 0.42), Vector3(sx * 0.46, 0.18, 0), 0.006)
	f.box(wd, Vector3(0.92, 0.05, 0.04), Vector3(0, 0.18, 0.22), 0.006)
	f.box(wd, Vector3(0.94, 0.20, 0.03), Vector3(0, 0.96, 0.23), 0.006)
	var tilt := Basis(Vector3.RIGHT, -0.24)
	f.box(wd, Vector3(1.06, 0.035, 0.60), Vector3(0, 1.065, 0), 0.01, tilt)
	f.box(wd, Vector3(1.06, 0.035, 0.03), Vector3(0, 1.02, -0.29), 0.008, tilt)
	f.box(wd, Vector3(1.06, 0.03, 0.14), Vector3(0, 1.145, 0.33), 0.006)
	# Sổ mở nằm trên mặt nghiêng.
	var up := tilt * Vector3(0, 0.02, 0)
	for sx: float in [-1.0, 1.0]:
		f.sbox(mt("paper"), Vector3(0.21, 0.022, 0.31), Vector3(sx * 0.107, 1.078, -0.02) + up, tilt * Basis(Vector3.BACK, sx * 0.04))
		for i in 9:
			f.sbox(mt("ink"), Vector3(0.15 - 0.03 * float((i * 7 + k) % 3), 0.001, 0.006), Vector3(sx * 0.107, 1.078, -0.02) + tilt * Vector3(0, 0.032, 0.11 - i * 0.027), tilt * Basis(Vector3.BACK, sx * 0.04))
	inkwell(f, Vector3(0.40, 1.16, 0.33))
	candlestick(f, Vector3(-0.42, 1.16, 0.33), 0.13)
	f.solid(Vector3(1.06, 1.12, 0.62), Vector3(0, 0.56, 0.0))


# ---------- Tủ, kệ, quầy ----------

static func bookcase(f: F, w: float, h: float, d := 0.34) -> void:
	var wd := mt("wood_dark")
	f.box(wd, Vector3(w, h, 0.03), Vector3(0, h * 0.5, 0.015), 0.0)
	for sx: float in [-1.0, 1.0]:
		f.box(wd, Vector3(0.05, h, d), Vector3(sx * (w * 0.5 - 0.025), h * 0.5, d * 0.5), 0.008)
	f.box(wd, Vector3(w + 0.10, 0.09, d + 0.06), Vector3(0, h + 0.03, d * 0.5), 0.02)
	f.box(wd, Vector3(w, 0.10, d), Vector3(0, 0.05, d * 0.5), 0.008)
	var rows := int((h - 0.12) / 0.40)
	var rg := f.r.rng
	for i in rows:
		var y := 0.10 + i * (h - 0.12) / rows
		f.box(wd, Vector3(w - 0.08, 0.03, d - 0.02), Vector3(0, y + 0.015, d * 0.5), 0.0)
		var x := -w * 0.5 + 0.07
		var top := (h - 0.12) / rows - 0.06
		while x < w * 0.5 - 0.12:
			if rg.randf() < 0.10:
				x += rg.randf_range(0.05, 0.16)        # chỗ sổ đang được lấy ra
				continue
			var t := snappedf(rg.randf_range(0.035, 0.085), 0.01)
			var bh := snappedf(minf(top, rg.randf_range(0.24, 0.33)), 0.02)
			f.sbox(mt("book%d" % (rg.randi() % 4)), Vector3(t - 0.004, bh, 0.22), Vector3(x + t * 0.5, y + 0.03 + bh * 0.5, 0.15))
			x += t
	f.solid(Vector3(w, h, d), Vector3(0, h * 0.5, d * 0.5))


## Kệ hàng của nhà hội: vải cuộn, bình gốm, hộp gỗ, bao nhỏ.
static func goods_shelf(f: F, w: float, h: float, d := 0.42) -> void:
	var wd := mt("wood")
	for sx: float in [-1.0, 0.0, 1.0]:
		f.box(wd, Vector3(0.05, h, d), Vector3(sx * (w * 0.5 - 0.025), h * 0.5, d * 0.5), 0.008)
	f.box(wd, Vector3(w, h, 0.02), Vector3(0, h * 0.5, 0.01), 0.0)
	var rows := maxi(2, int(h / 0.52))
	var rg := f.r.rng
	for i in rows:
		var y := 0.06 + i * (h - 0.08) / rows
		f.box(wd, Vector3(w - 0.04, 0.035, d), Vector3(0, y, d * 0.5), 0.004)
		for half: float in [-1.0, 1.0]:
			var x0 := half * w * 0.25
			var hw := w * 0.25 - 0.06
			match rg.randi() % 4:
				0:
					for k in 5:
						var m := mt(["cloth_b", "velvet", "cloth_g", "linen"][rg.randi() % 4])
						var x := x0 - hw + 0.08 + k * (hw * 2.0 - 0.16) / 4.0
						f.cyl(m, Vector3(x, y + 0.085, 0.05), Vector3(x, y + 0.085, d - 0.02), 0.065, 0.065, 9, true)
				1:
					for k in 3:
						var x := x0 - hw + 0.13 + k * (hw * 2.0 - 0.26) / 2.0
						f.lathe(mt(["glaze_cream", "glaze_blue", "terracotta"][k]), "af3_pot", [Vector2(0.06, 0), Vector2(0.10, 0.08), Vector2(0.105, 0.15), Vector2(0.06, 0.23), Vector2(0.045, 0.26), Vector2(0.06, 0.28), Vector2(0.0, 0.27)], 10, Vector3(x, y + 0.018, d * 0.5), true)
				2:
					for k in 2:
						f.box(mt("wood"), Vector3(hw * 0.85, 0.24, d - 0.10), Vector3(x0 + (k - 0.5) * hw * 1.0, y + 0.14, d * 0.5), 0.01)
				_:
					for k in 3:
						var x := x0 - hw + 0.14 + k * (hw * 2.0 - 0.28) / 2.0
						f.lathe(mt("sack"), "af3_sacklet", [Vector2(0.09, 0), Vector2(0.115, 0.05), Vector2(0.10, 0.16), Vector2(0.03, 0.22), Vector2(0.055, 0.27), Vector2(0, 0.25)], 8, Vector3(x, y + 0.018, d * 0.5), true)
	f.solid(Vector3(w, h, d), Vector3(0, h * 0.5, d * 0.5))


static func counter(f: F, w: float, d := 0.62, h := 1.0) -> void:
	var wd := mt("wood_dark")
	f.box(mt("wood"), Vector3(w, 0.05, d), Vector3(0, h - 0.025, 0), 0.012)
	f.box(wd, Vector3(w - 0.08, h - 0.05, d - 0.10), Vector3(0, (h - 0.05) * 0.5, 0), 0.006)
	var n := maxi(2, int(w / 0.8))
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * w / n
		f.box(mt("wood"), Vector3(w / n - 0.16, h - 0.36, 0.02), Vector3(x, h * 0.5 - 0.02, d * 0.5 - 0.045), 0.008)
	f.box(wd, Vector3(w - 0.04, 0.10, d - 0.06), Vector3(0, 0.05, 0), 0.01)
	f.solid(Vector3(w, h, d), Vector3(0, h * 0.5, 0))


## Lan can gỗ tiện ngăn chỗ dân và chỗ làm việc.
static func rail(f: F, w: float) -> void:
	var wd := mt("wood_dark")
	f.box(wd, Vector3(w, 0.06, 0.11), Vector3(0, 0.93, 0), 0.02)
	f.box(wd, Vector3(w, 0.08, 0.09), Vector3(0, 0.08, 0), 0.01)
	for sx: float in [-1.0, 1.0]:
		f.box(wd, Vector3(0.11, 1.02, 0.11), Vector3(sx * (w * 0.5 - 0.055), 0.51, 0), 0.015)
		f.lathe(wd, "af3_knob", [Vector2(0.045, 0), Vector2(0.03, 0.02), Vector2(0.055, 0.06), Vector2(0.045, 0.10), Vector2(0, 0.12)], 8, Vector3(sx * (w * 0.5 - 0.055), 1.02, 0))
	var n := int(w / 0.20)
	for i in n:
		f.lathe(wd, "af3_balus", [Vector2(0.024, 0), Vector2(0.024, 0.08), Vector2(0.014, 0.14), Vector2(0.032, 0.30), Vector2(0.014, 0.56), Vector2(0.024, 0.66), Vector2(0.024, 0.80)], 6, Vector3(-w * 0.5 + 0.11 + (i + 0.5) * (w - 0.22) / n, 0.12, 0))
	f.solid(Vector3(w, 0.98, 0.12), Vector3(0, 0.49, 0))


# ---------- Lò sưởi, đèn, đồng hồ ----------

static func fireplace(f: F, h: float) -> void:
	var st := mt("sandstone")
	var d := 0.52
	for sx: float in [-1.0, 1.0]:
		f.box(st, Vector3(0.36, 1.16, d), Vector3(sx * 0.68, 0.58, d * 0.5), 0.02)
		f.box(st, Vector3(0.24, 1.0, 0.05), Vector3(sx * 0.68, 0.55, d + 0.02), 0.015)
	f.box(mt("plaster_ochre"), Vector3(1.72, h - 1.14, d - 0.04), Vector3(0, (h + 1.14) * 0.5, (d - 0.04) * 0.5), 0.02)
	f.box(st, Vector3(1.72, 0.26, d + 0.02), Vector3(0, 1.17, (d + 0.02) * 0.5), 0.02)
	f.box(st, Vector3(2.0, 0.08, d + 0.18), Vector3(0, 1.34, (d + 0.18) * 0.5), 0.025)
	f.box(mt("soot"), Vector3(1.0, 1.16, 0.03), Vector3(0, 0.58, 0.02), 0.0)
	for sx: float in [-1.0, 1.0]:
		f.box(mt("soot"), Vector3(0.02, 1.05, d - 0.06), Vector3(sx * 0.492, 0.525, d * 0.5 - 0.03), 0.0)
	f.box(mt("soot"), Vector3(1.0, 0.03, d - 0.04), Vector3(0, 1.05, d * 0.5 - 0.02), 0.0)
	f.box(mt("stone_wall"), Vector3(1.8, 0.05, 0.55), Vector3(0, 0.025, d + 0.25), 0.015)
	# Kiềng sắt, củi, than hồng.
	for sx: float in [-1.0, 1.0]:
		f.box(mt("iron"), Vector3(0.03, 0.03, 0.42), Vector3(sx * 0.26, 0.10, 0.27), 0.0)
		f.box(mt("iron"), Vector3(0.03, 0.34, 0.03), Vector3(sx * 0.26, 0.17, 0.48), 0.0)
	for i in 3:
		f.cyl(mt("bark"), Vector3(-0.36, 0.15 + (0.09 if i == 2 else 0.0), 0.17 + i * 0.11 - (0.16 if i == 2 else 0.0)), Vector3(0.36, 0.16 + (0.10 if i == 2 else 0.0), 0.20 + i * 0.10 - (0.16 if i == 2 else 0.0)), 0.055, 0.05, 7)
	f.box(mt("ember"), Vector3(0.6, 0.04, 0.24), Vector3(0, 0.06, 0.25), 0.0)
	candlestick(f, Vector3(-0.78, 1.38, 0.34), 0.22)
	candlestick(f, Vector3(0.78, 1.38, 0.34), 0.22)
	f.lathe(mt("glaze_blue"), "af3_vase", [Vector2(0.05, 0), Vector2(0.09, 0.09), Vector2(0.10, 0.17), Vector2(0.045, 0.27), Vector2(0.07, 0.33), Vector2(0, 0.31)], 10, Vector3(0.36, 1.38, 0.34), true)
	# Rổ củi, que cời.
	f.cyl(mt("wood_old"), Vector3(1.28, 0, 0.26), Vector3(1.28, 0.34, 0.26), 0.21, 0.24, 10)
	for i in 4:
		f.cyl(mt("bark"), Vector3(1.18 + 0.06 * i, 0.12, 0.22 + 0.03 * (i % 2)), Vector3(1.16 + 0.08 * i, 0.60, 0.20 + 0.06 * (i % 2)), 0.04, 0.036, 6)
	f.solid(Vector3(1.72, h, d), Vector3(0, h * 0.5, d * 0.5))
	f.solid(Vector3(0.9, 0.5, 0.35), Vector3(0, 0.25, d + 0.17))
	f.solid(Vector3(0.5, 0.5, 0.5), Vector3(1.28, 0.25, 0.26))
	f.light(Vector3(0, 0.55, d + 0.25), 1.7, 6.5, "lua")


## Đèn chùm vành sắt treo xích, n ngọn nến. Trên tầm đầu người.
static func chandelier(f: F, y: float, top: float, rad := 0.55, n := 8) -> void:
	var m := mt("bronze")
	var prev := Vector3(rad, y, 0)
	for i in n * 2:
		var a := TAU * (i + 1) / (n * 2)
		var c := Vector3(cos(a) * rad, y, sin(a) * rad)
		f.beam(m, prev, c, 0.022, 0.05)
		prev = c
	for i in 4:
		var a := TAU * i / 4.0
		f.beam(m, Vector3(cos(a) * rad, y, sin(a) * rad), Vector3(0, y + 0.10, 0), 0.02, 0.03)
		f.cyl(mt("iron"), Vector3(cos(a) * rad, y, sin(a) * rad), Vector3(0, y + 0.62, 0), 0.007, 0.007, 4, true)
	f.cyl(m, Vector3(0, y + 0.02, 0), Vector3(0, y + 0.66, 0), 0.03, 0.018, 8)
	f.cyl(mt("iron"), Vector3(0, y + 0.66, 0), Vector3(0, top, 0), 0.012, 0.012, 5, true)
	for i in n:
		var a := TAU * (i + 0.5) / n
		var c := Vector3(cos(a) * rad, y + 0.02, sin(a) * rad)
		f.cyl(m, c, c + Vector3(0, 0.03, 0), 0.035, 0.04, 7, true)
		candle(f, c + Vector3(0, 0.03, 0), 0.13)
	f.light(Vector3(0, y - 0.12, 0), 1.5, 8.5, "chum")


static func sconce(f: F, y := 1.95) -> void:
	f.box(mt("bronze"), Vector3(0.12, 0.26, 0.02), Vector3(0, y, 0.01), 0.008)
	f.beam(mt("bronze"), Vector3(0, y - 0.05, 0.02), Vector3(0, y - 0.05, 0.15), 0.018, 0.018)
	f.cyl(mt("bronze"), Vector3(0, y - 0.05, 0.15), Vector3(0, y - 0.02, 0.15), 0.025, 0.036, 7, true)
	candle(f, Vector3(0, y - 0.02, 0.15), 0.13)


static func clock(f: F) -> void:
	var wd := mt("wood_dark")
	f.box(wd, Vector3(0.54, 0.46, 0.30), Vector3(0, 0.23, 0.15), 0.02)
	f.box(wd, Vector3(0.40, 1.06, 0.03), Vector3(0, 0.99, 0.02), 0.0)
	for sx: float in [-1.0, 1.0]:
		f.box(wd, Vector3(0.09, 1.06, 0.24), Vector3(sx * 0.165, 0.99, 0.13), 0.01)
	f.box(wd, Vector3(0.52, 0.06, 0.30), Vector3(0, 1.54, 0.15), 0.015)
	f.box(wd, Vector3(0.48, 0.52, 0.27), Vector3(0, 1.82, 0.14), 0.02)
	f.box(wd, Vector3(0.58, 0.07, 0.33), Vector3(0, 2.11, 0.16), 0.02)
	f.lathe(mt("gold"), "af3_finial", [Vector2(0.02, 0), Vector2(0.045, 0.04), Vector2(0.02, 0.09), Vector2(0, 0.13)], 8, Vector3(0, 2.14, 0.16))
	f.cyl(mt("gold"), Vector3(0, 1.82, 0.27), Vector3(0, 1.82, 0.284), 0.195, 0.195, 20)
	f.cyl(mt("dial"), Vector3(0, 1.82, 0.28), Vector3(0, 1.82, 0.288), 0.175, 0.175, 20)
	for i in 12:
		var a := TAU * i / 12.0
		f.sbox(mt("ink"), Vector3(0.012, 0.035, 0.002), Vector3(sin(a) * 0.145, 1.82 + cos(a) * 0.145, 0.289), Basis(Vector3.BACK, -a))
	f.solid(Vector3(0.54, 2.1, 0.30), Vector3(0, 1.05, 0.15))
	f.r.movers.append({"k": "clock", "xf": Transform3D(f.bs, f.p(Vector3(0, 1.82, 0.292))), "pend": Transform3D(f.bs, f.p(Vector3(0, 1.48, 0.12)))})


# ---------- Bảng, tranh, huy hiệu ----------

## Bảng gỗ treo tường ghim giấy (lệnh truy nã, tin rao).
static func notice(f: F, w: float, h: float, y := 1.55) -> void:
	f.box(mt("wood"), Vector3(w, h, 0.03), Vector3(0, y, 0.02), 0.004)
	for sx: float in [-1.0, 1.0]:
		f.box(mt("wood_dark"), Vector3(0.07, h + 0.12, 0.05), Vector3(sx * w * 0.5, y, 0.025), 0.01)
		f.box(mt("wood_dark"), Vector3(w + 0.07, 0.07, 0.05), Vector3(0, y + sx * (h * 0.5 + 0.02), 0.025), 0.01)
	var rg := f.r.rng
	var nx := int(w / 0.36)
	for i in nx:
		for j in 2:
			if rg.randf() < 0.12:
				continue
			var c := Vector3(-w * 0.5 + (i + 0.5) * w / nx + rg.randf_range(-0.02, 0.02), y + (0.25 if j == 0 else -0.24) * h, 0.038 + 0.002 * ((i + j) % 2))
			var e := Basis(Vector3.BACK, rg.randf_range(-0.05, 0.05))
			sheet(f, c, e, 0.27, minf(0.38, h * 0.42), rg.randi() % 2 == 0)


## Một tờ giấy dán: dòng chữ mờ, có khi là hình mặt người của lệnh truy nã. Mặt giấy quay +Z.
static func sheet(f: F, c: Vector3, e: Basis, w: float, h: float, face: bool) -> void:
	f.sbox(mt("paper"), Vector3(w, h, 0.002), c, e)
	var y := h * 0.38
	f.sbox(mt("ink"), Vector3(w * 0.66, 0.022, 0.001), c + e * Vector3(0, y, 0.0018), e)
	if face:
		f.r.s.cyl(mt("ink"), f.p(c + e * Vector3(0, 0.03, 0.001)), f.p(c + e * Vector3(0, 0.03, 0.0022)), w * 0.17, w * 0.17, 12, true)
		f.r.s.cyl(mt("paper"), f.p(c + e * Vector3(0, 0.026, 0.0015)), f.p(c + e * Vector3(0, 0.026, 0.0030)), w * 0.125, w * 0.12, 12, true)
		f.sbox(mt("ink"), Vector3(w * 0.52, 0.016, 0.001), c + e * Vector3(0, 0.03 + w * 0.13, 0.0034), e)
		y = -h * 0.16
	else:
		y = h * 0.24
	while y > -h * 0.42:
		f.sbox(mt("ink"), Vector3(w * (0.55 + 0.2 * absf(sin(y * 91.0))), 0.006, 0.001), c + e * Vector3(0, y, 0.0018), e)
		y -= 0.026


## Huy hiệu thành: khiên viền vàng, con thuyền ba buồm trên sóng.
static func arms(f: F, y: float, s := 1.0) -> void:
	for e: Array in [[1.0, "gold", 0.03, 0.05], [0.90, "cloth_b", 0.05, 0.062]]:
		var k: float = float(e[0]) * s
		var pts: Array = []
		for i in 13:
			var t := i / 12.0
			pts.append(Vector2(lerpf(-0.48, 0.48, t), 0.55 - 0.05 * sin(PI * t * 2.0) * (1.0 if t < 0.5 else -1.0)))
		for i in range(1, 12):
			var t := i / 12.0
			pts.append(Vector2(0.48 * cos(t * PI) * (1.0 if t < 0.5 else 1.0), -0.12 - 0.55 * sin(t * PI)))
		_plate(f, pts, Vector3(0, y, 0), k, float(e[2]), float(e[3]), mt(str(e[1])))
	var g := mt("gold")
	var hull: Array = [Vector2(-0.30, -0.10), Vector2(0.30, -0.06), Vector2(0.22, -0.22), Vector2(-0.20, -0.22)]
	_plate(f, hull, Vector3(0, y, 0), s, 0.06, 0.08, g)
	for i in 3:
		var x := -0.17 + i * 0.17
		f.box(g, Vector3(0.014, 0.42, 0.01) * s, Vector3(x * s, y + 0.10 * s, 0.07), 0.0)
		_plate(f, [Vector2(x - 0.065, 0.28 - absf(i - 1.0) * 0.05), Vector2(x + 0.065, 0.28 - absf(i - 1.0) * 0.05), Vector2(x + 0.085, -0.02), Vector2(x - 0.085, -0.02)], Vector3(0, y, 0), s, 0.066, 0.078, mt("linen"))
	for i in 4:
		f.box(mt("linen"), Vector3(0.13, 0.018, 0.012) * s, Vector3((-0.21 + i * 0.14) * s, y + (-0.29 + 0.012 * (i % 2)) * s, 0.066), 0.0, Basis(Vector3.BACK, 0.25 if i % 2 == 0 else -0.25))


static func _plate(f: F, pts: Array, c: Vector3, s: float, z0: float, z1: float, m: Material) -> void:
	var g := TownProps.Geo.new()
	var mid := Vector2.ZERO
	for p: Vector2 in pts:
		mid += p / pts.size()
	var n := pts.size()
	for i in n:
		var a: Vector2 = pts[i] * s
		var b: Vector2 = pts[(i + 1) % n] * s
		var q := mid * s
		var A := c + Vector3(a.x, a.y, z1)
		var B := c + Vector3(b.x, b.y, z1)
		var M := c + Vector3(q.x, q.y, z1)
		g.tri(M, A, B, Vector3.BACK, Vector3.BACK, Vector3.BACK, q, a, b)
		var out := Vector3((a + b).x * 0.5 - q.x, (a + b).y * 0.5 - q.y, 0)
		EuroProps.fq(g, A, B, B - Vector3(0, 0, z1 - z0), A - Vector3(0, 0, z1 - z0), out)
	f.put(m, g)


## Bảng đá đen ghi giá hàng bằng phấn; chữ do Halls cập nhật mỗi ngày.
static func chalkboard(f: F, w: float, h: float, y := 1.75) -> void:
	f.box(mt("slate_board"), Vector3(w, h, 0.03), Vector3(0, y, 0.03), 0.0)
	for sx: float in [-1.0, 1.0]:
		f.box(mt("wood"), Vector3(0.07, h + 0.14, 0.06), Vector3(sx * (w * 0.5 + 0.03), y, 0.03), 0.01)
		f.box(mt("wood"), Vector3(w + 0.13, 0.07, 0.06), Vector3(0, y + sx * (h * 0.5 + 0.03), 0.03), 0.01)
	f.box(mt("wood"), Vector3(w * 0.6, 0.02, 0.09), Vector3(0, y - h * 0.5 - 0.05, 0.08), 0.0)
	f.sbox(mt("linen"), Vector3(0.05, 0.012, 0.012), Vector3(0.1, y - h * 0.5 - 0.034, 0.09))
	var l := Label3D.new()
	l.font_size = 40
	l.pixel_size = 0.0019
	l.outline_size = 0
	l.modulate = Color(0.86, 0.87, 0.82, 0.92)
	l.shaded = true
	l.double_sided = false
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.visibility_range_end = 16.0
	l.transform = Transform3D(f.bs, f.p(Vector3(-w * 0.5 + 0.10, y, 0.049)))
	l.set_meta("board", Vector2(w - 0.2, h - 0.18))
	f.r.root.add_child(l)
	f.r.labels.append(l)


# ---------- Hàng hoá ----------

static func crate(f: F, c: Vector3, s := 0.5, turn := 0.0) -> void:
	var e := Basis(Vector3.UP, turn)
	f.box(mt("wood"), Vector3(s - 0.04, s - 0.04, s - 0.04), c + Vector3(0, s * 0.5, 0), 0.0, e)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			f.box(mt("wood_dark"), Vector3(0.055, s, 0.055), c + e * Vector3(sx * (s * 0.5 - 0.03), s * 0.5, sz * (s * 0.5 - 0.03)), 0.005, e)
		for y: float in [0.03, s - 0.03]:
			f.box(mt("wood_dark"), Vector3(s - 0.1, 0.055, 0.03), c + e * Vector3(0, y, sx * (s * 0.5 - 0.018)), 0.004, e)
			f.box(mt("wood_dark"), Vector3(0.03, 0.055, s - 0.1), c + e * Vector3(sx * (s * 0.5 - 0.018), y, 0), 0.004, e)


static func barrel(f: F, c: Vector3, s := 1.0) -> void:
	f.lathe(mt("wood"), "af3_barrel_%.2f" % s, [Vector2(0.0, 0.0), Vector2(0.235, 0.0), Vector2(0.235, 0.0), Vector2(0.285, 0.22), Vector2(0.30, 0.40), Vector2(0.285, 0.58), Vector2(0.235, 0.80), Vector2(0.235, 0.80), Vector2(0.215, 0.80), Vector2(0.215, 0.775), Vector2(0.0, 0.775)].map(func(p: Vector2) -> Vector2: return p * s), 14, c)
	for y: float in [0.07, 0.24, 0.56, 0.73]:
		var r := (0.24 + 0.062 * sin(PI * y / 0.8)) * s
		f.cyl(mt("iron"), c + Vector3(0, y * s - 0.02, 0), c + Vector3(0, y * s + 0.02, 0), r + 0.004, r + 0.004, 14)


static func sack(f: F, c: Vector3, s := 1.0, turn := 0.0) -> void:
	f.lathe(mt("sack"), "af3_sack_%.2f" % s, [Vector2(0.0, 0.0), Vector2(0.22, 0.0), Vector2(0.27, 0.10), Vector2(0.26, 0.34), Vector2(0.17, 0.52), Vector2(0.05, 0.60), Vector2(0.10, 0.68), Vector2(0.0, 0.66)].map(func(p: Vector2) -> Vector2: return p * s), 10, c, false, Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, 0.05))


## Cân đòn trên quầy: cột đồng, đòn cân và hai đĩa đung đưa (node riêng).
static func scales(f: F, c: Vector3) -> void:
	f.lathe(mt("bronze"), "af3_scale", [Vector2(0.11, 0), Vector2(0.11, 0.02), Vector2(0.03, 0.05), Vector2(0.016, 0.10), Vector2(0.012, 0.50), Vector2(0.022, 0.52), Vector2(0.0, 0.56)], 9, c)
	f.r.movers.append({"k": "scale", "xf": Transform3D(f.bs, f.p(c + Vector3(0, 0.50, 0.022)))})
	for i in 4:
		f.cyl(mt("bronze"), c + Vector3(0.40 + i * 0.075, 0, 0.05), c + Vector3(0.40 + i * 0.075, 0.09 - i * 0.017, 0.05), 0.030 - i * 0.004, 0.030 - i * 0.004, 8, true)


static func coins(f: F, c: Vector3) -> void:
	for i in 5:
		var q := c + Vector3(0.06 * i - 0.1, 0, 0.03 * (i % 2))
		f.cyl(mt("gold"), q, q + Vector3(0, 0.012 + 0.012 * ((i * 3) % 4), 0), 0.018, 0.018, 8, true)


# ---------- Đồ nhà thờ ----------

static func altar(f: F, w := 2.0) -> void:
	f.box(mt("stone"), Vector3(w, 0.94, 0.72), Vector3(0, 0.47, 0), 0.02)
	f.box(mt("sandstone"), Vector3(w + 0.14, 0.07, 0.86), Vector3(0, 0.975, 0), 0.02)
	f.box(mt("linen"), Vector3(w * 0.72, 0.012, 0.90), Vector3(0, 1.016, 0), 0.0)
	f.box(mt("linen"), Vector3(w * 0.72, 0.40, 0.012), Vector3(0, 0.82, 0.446), 0.0)
	f.box(mt("gold"), Vector3(w * 0.72, 0.025, 0.014), Vector3(0, 0.64, 0.447), 0.0)
	for sx: float in [-1.0, 1.0]:
		for i in 3:
			candlestick(f, Vector3(sx * (0.36 + i * 0.22), 1.02, -0.20), 0.42 - i * 0.07, "gold")
	book(f, Vector3(0, 1.022, 0.12), 1, true)
	f.solid(Vector3(w + 0.14, 1.0, 0.90), Vector3(0, 0.5, 0))
	f.light(Vector3(0, 1.75, 0.35), 1.15, 6.5, "nen")


## Mặt trời thếp vàng: đĩa tròn và mười sáu tia dài ngắn.
static func sun_disc(f: F, y: float, s := 1.0) -> void:
	f.cyl(mt("gold"), Vector3(0, y, 0.05), Vector3(0, y, 0.11), 0.30 * s, 0.27 * s, 28)
	f.cyl(mt("sandstone"), Vector3(0, y, 0.10), Vector3(0, y, 0.118), 0.20 * s, 0.19 * s, 24)
	for i in 16:
		var a := TAU * i / 16.0
		var ln := (0.72 if i % 2 == 0 else 0.55) * s
		var d := Vector2(sin(a), cos(a))
		var q := Vector2(d.y, -d.x) * 0.055 * s
		_plate(f, [d * 0.30 * s - q, d * 0.30 * s + q, d * ln], Vector3(0, y, 0), 1.0, 0.04, 0.075, mt("gold"))


static func lectern(f: F) -> void:
	var wd := mt("wood_dark")
	f.box(wd, Vector3(0.52, 0.08, 0.46), Vector3(0, 0.04, 0), 0.015)
	f.lathe(wd, "af3_lect", [Vector2(0.12, 0), Vector2(0.06, 0.08), Vector2(0.05, 0.40), Vector2(0.075, 0.48), Vector2(0.05, 0.56), Vector2(0.06, 0.92), Vector2(0.10, 1.0)], 9, Vector3(0, 0.08, 0))
	var tilt := Basis(Vector3.RIGHT, -0.32)
	f.box(wd, Vector3(0.62, 0.035, 0.46), Vector3(0, 1.14, 0), 0.01, tilt)
	f.box(wd, Vector3(0.62, 0.05, 0.03), Vector3(0, 1.085, -0.21), 0.006, tilt)
	for sx: float in [-1.0, 1.0]:
		f.sbox(mt("paper"), Vector3(0.20, 0.03, 0.30), Vector3(sx * 0.102, 1.168, 0.0), tilt * Basis(Vector3.BACK, sx * 0.05))
	f.solid(Vector3(0.60, 1.2, 0.46), Vector3(0, 0.6, 0))


## Giá nến ba bậc bằng sắt; mỗi ngày số nến đang cháy một khác. Trả các vị trí nến còn trống (để người chơi thắp).
static func candle_rack(f: F, w := 1.0) -> Array:
	var ir := mt("iron")
	var out: Array = []
	for sx: float in [-1.0, 1.0]:
		f.box(ir, Vector3(0.035, 0.80, 0.035), Vector3(sx * (w * 0.5 - 0.04), 0.40, 0.14), 0.0)
		f.box(ir, Vector3(0.035, 1.02, 0.035), Vector3(sx * (w * 0.5 - 0.04), 0.51, -0.14), 0.0)
		f.beam(ir, Vector3(sx * (w * 0.5 - 0.04), 0.10, 0.18), Vector3(sx * (w * 0.5 - 0.04), 0.10, -0.18), 0.03, 0.03)
	for j in 3:
		var y := 0.80 + 0.12 * j
		var z := 0.14 - 0.14 * j
		f.box(ir, Vector3(w, 0.02, 0.10), Vector3(0, y, z), 0.0)
		f.box(ir, Vector3(w, 0.05, 0.012), Vector3(0, y + 0.02, z + 0.05), 0.0)
		var n := int(w / 0.10)
		for i in n:
			var c := Vector3(-w * 0.5 + 0.05 + (i + 0.5) * (w - 0.1) / n, y + 0.01, z)
			f.cyl(mt("bronze"), c, c + Vector3(0, 0.015, 0), 0.02, 0.022, 6, true)
			if f.r.rng.randf() < 0.55:
				candle(f, c + Vector3(0, 0.012, 0), snappedf(f.r.rng.randf_range(0.05, 0.13), 0.01), 0.011)
			else:
				out.append(f.p(c + Vector3(0, 0.012, 0)))
	f.solid(Vector3(w, 1.1, 0.40), Vector3(0, 0.55, 0))
	f.light(Vector3(0, 1.35, 0.10), 0.7, 4.0, "nen")
	return out


static func alms_box(f: F) -> void:
	var wd := mt("wood_dark")
	f.box(wd, Vector3(0.12, 0.86, 0.12), Vector3(0, 0.43, 0), 0.01)
	f.box(wd, Vector3(0.34, 0.05, 0.34), Vector3(0, 0.025, 0), 0.01)
	f.box(wd, Vector3(0.34, 0.26, 0.28), Vector3(0, 0.98, 0), 0.015)
	f.box(mt("wood"), Vector3(0.38, 0.03, 0.32), Vector3(0, 1.12, 0), 0.01)
	f.box(mt("ink"), Vector3(0.10, 0.004, 0.02), Vector3(0, 1.137, 0.03), 0.0)
	for sx: float in [-1.0, 1.0]:
		f.box(mt("iron"), Vector3(0.03, 0.27, 0.29), Vector3(sx * 0.12, 0.98, 0), 0.0)
	f.cyl(mt("iron"), Vector3(0, 0.96, 0.14), Vector3(0, 0.96, 0.165), 0.03, 0.03, 8, true)
	f.solid(Vector3(0.36, 1.13, 0.34), Vector3(0, 0.565, 0))


## Toà giải tội bằng gỗ: hai ngăn, ngăn của giáo dân ở bên -X có rèm nhung và cửa mắt cáo. Lưng tựa tường (z = 0), sâu 1,05 m.
static func booth(f: F, w := 1.9) -> void:
	var wd := mt("wood_dark")
	var d := 1.05
	var h := 2.25
	f.box(wd, Vector3(w, h, 0.04), Vector3(0, h * 0.5, 0.02), 0.0)
	for x: float in [-w * 0.5, 0.0, w * 0.5]:
		f.box(wd, Vector3(0.06, h, d), Vector3(x, h * 0.5, d * 0.5), 0.01)
		f.box(wd, Vector3(0.10, h, 0.10), Vector3(x, h * 0.5, d), 0.02)
	f.box(wd, Vector3(w + 0.16, 0.10, d + 0.14), Vector3(0, h + 0.05, d * 0.5), 0.025)
	f.box(wd, Vector3(w, 0.10, d), Vector3(0, 0.05, d * 0.5), 0.01)
	_plate(f, [Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), Vector2(0, 0.42)], Vector3(0, h + 0.10, 0), 1.0, d - 0.02, d + 0.05, wd)
	sun_disc(f.sub(Vector3(0, 0, d + 0.02)), h + 0.22, 0.17)
	# Ngăn giáo dân (-X): rèm nhung khép nửa trên, cửa thấp mắt cáo. Ngăn linh mục (+X): cửa gỗ kín, ô mắt cáo.
	var hw := w * 0.5 - 0.10
	var xl := -w * 0.25
	var xr := w * 0.25
	f.box(wd, Vector3(hw, 0.95, 0.04), Vector3(xl, 0.575, d - 0.01), 0.008)
	f.box(mt("wood"), Vector3(hw - 0.16, 0.66, 0.02), Vector3(xl, 0.575, d + 0.015), 0.008)
	var g := TownProps.Geo.new()
	var n := 14
	for i in n:
		var x0 := xl - hw * 0.5 + hw * i / n
		var x1 := xl - hw * 0.5 + hw * (i + 1) / n
		var z0 := d - 0.03 + 0.022 * sin(i * 2.1)
		var z1 := d - 0.03 + 0.022 * sin((i + 1) * 2.1)
		EuroProps.fq(g, Vector3(x0, 1.05, z0), Vector3(x1, 1.05, z1), Vector3(x1, h - 0.05, z1), Vector3(x0, h - 0.05, z0), Vector3(0, 0, 1))
	f.put(mt("velvet"), g)
	f.box(wd, Vector3(hw, h - 0.10, 0.04), Vector3(xr, h * 0.5 + 0.05, d - 0.01), 0.008)
	f.box(mt("ink"), Vector3(hw - 0.24, 0.50, 0.012), Vector3(xr, 1.52, d + 0.014), 0.0)
	for i in 7:
		var t := -0.5 + i / 6.0
		for sg: float in [-1.0, 1.0]:
			# Nan chéo cắt đúng mép ô cửa (rộng ow, cao 0,50 m).
			var ow := hw - 0.24
			var tg := tan(sg * 0.5)
			var cx := t * ow
			var y0 := -0.25
			var y1 := 0.25
			for side: float in [-0.5, 0.5]:
				var yy := (cx - side * ow) / tg
				if (cx - y0 * tg - side * ow) * side > 0.0:
					y0 = clampf(yy, -0.25, 0.25)
				if (cx - y1 * tg - side * ow) * side > 0.0:
					y1 = clampf(yy, -0.25, 0.25)
			if y1 - y0 > 0.03:
				var ym := (y0 + y1) * 0.5
				f.sbox(mt("wood"), Vector3(0.012, (y1 - y0) / cos(0.5), 0.01), Vector3(xr + cx - ym * tg, 1.52 + ym, d + 0.026), Basis(Vector3.BACK, sg * 0.5))
	f.box(mt("wood"), Vector3(hw - 0.16, 0.72, 0.02), Vector3(xr, 0.66, d + 0.012), 0.01)
	f.solid(Vector3(w + 0.06, h, d + 0.04), Vector3(0, h * 0.5, d * 0.5))


# ---------- Sàn, tường, trần ----------

static func tiles(f: F, area: Rect2, cell: float, a: String, b: String, y := 0.012) -> void:
	var ga := TownProps.Geo.new()
	var gb := TownProps.Geo.new()
	var nx := int(ceil(area.size.x / cell))
	var nz := int(ceil(area.size.y / cell))
	for i in nx:
		for j in nz:
			var x0 := area.position.x + i * cell
			var z0 := area.position.y + j * cell
			var x1 := minf(x0 + cell, area.end.x)
			var z1 := minf(z0 + cell, area.end.y)
			EuroProps.fq(ga if (i + j) % 2 == 0 else gb, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.UP)
	f.put(mt(a), ga)
	f.put(mt(b), gb)


static func planks(f: F, area: Rect2) -> void:
	var g := TownProps.Geo.new()
	var n := int(ceil(area.size.y / 0.24))
	var dz := area.size.y / n
	for i in n:
		var z := area.position.y + i * dz
		EuroProps.fq(g, Vector3(area.position.x, 0.012, z), Vector3(area.end.x, 0.012, z), Vector3(area.end.x, 0.012, z + dz - 0.006), Vector3(area.position.x, 0.012, z + dz - 0.006), Vector3.UP)
	f.put(mt("wood"), g)
	f.box(mt("ink"), Vector3(area.size.x, 0.006, area.size.y), Vector3(area.get_center().x, 0.004, area.get_center().y), 0.0)


## Ván ốp chân tường cao h, chừa các khoảng `gaps` = [[mặt 0..3, tâm, nửa rộng]...]. Mặt: 0 trước, 1 phải, 2 sau, 3 trái.
static func wainscot(f: F, h: float, gaps: Array, m := "wood_dark") -> void:
	var rm := f.r.room
	var c := rm.get_center()
	for q in 4:
		var along := rm.size.x if q % 2 == 0 else rm.size.y
		var dist := (rm.size.y if q % 2 == 0 else rm.size.x) * 0.5
		var fw := f.sub(Vector3(c.x, 0, c.y), q * PI * 0.5)         # +Z của khung = ra phía tường
		var runs: Array = [[-along * 0.5, along * 0.5]]
		for g: Array in gaps:
			if int(g[0]) != q:
				continue
			var next: Array = []
			for r: Array in runs:
				var a := float(g[1]) - float(g[2])
				var b := float(g[1]) + float(g[2])
				if b <= float(r[0]) or a >= float(r[1]):
					next.append(r)
					continue
				if a - float(r[0]) > 0.05:
					next.append([r[0], a])
				if float(r[1]) - b > 0.05:
					next.append([b, r[1]])
			runs = next
		for r: Array in runs:
			var w := float(r[1]) - float(r[0])
			var x := (float(r[0]) + float(r[1])) * 0.5
			fw.box(mt(m), Vector3(w, h, 0.03), Vector3(x, h * 0.5, dist - 0.016), 0.0)
			fw.box(mt(m), Vector3(w, 0.05, 0.06), Vector3(x, h, dist - 0.03), 0.012)
			fw.box(mt(m), Vector3(w, 0.12, 0.05), Vector3(x, 0.06, dist - 0.026), 0.01)
			var n := maxi(1, int(round(w / 0.62)))
			for i in n:
				fw.box(mt("wood"), Vector3(w / n - 0.14, h - 0.34, 0.02), Vector3(float(r[0]) + (i + 0.5) * w / n, h * 0.5 + 0.03, dist - 0.036), 0.008)


static func rug(f: F, w: float, d: float) -> void:
	f.box(mt("velvet"), Vector3(w, 0.012, d), Vector3(0, 0.017, 0), 0.0)
	for sx: float in [-1.0, 1.0]:
		f.box(mt("gold"), Vector3(0.03, 0.003, d - 0.16), Vector3(sx * (w * 0.5 - 0.08), 0.0245, 0), 0.0)
		f.box(mt("gold"), Vector3(w - 0.16, 0.003, 0.03), Vector3(0, 0.0245, sx * (d * 0.5 - 0.08)), 0.0)


# ---------- Ba kiểu phòng ----------

## Danh sách bước dựng của một công trình; Halls gọi mỗi khung một bước.
static func steps(e: Dictionary) -> Array:
	match str(e["kind"]):
		"town_hall":
			return [_th_floor, _th_office, _th_shelves, _th_public, _th_walls]
		"guild":
			return [_gu_floor, _gu_counter, _gu_goods, _gu_walls]
	return [_ch_floor, _ch_pews, _ch_altar, _ch_front, _ch_lights]


static func _th_floor(r: R, _e: Dictionary) -> void:
	var f := r.at(0, 0)
	tiles(f, r.room, 0.62, "marble_w", "marble_b")
	# Bục của quan thị chính.
	var dais := Rect2(-2.7, r.room.position.y, 5.4, 2.35)
	r.levels.append([dais, 0.14])
	var c := dais.get_center()
	f.box(mt("wood_dark"), Vector3(dais.size.x, 0.14, dais.size.y), Vector3(c.x, 0.07, c.y), 0.012)
	f.solid(Vector3(dais.size.x, 0.14, dais.size.y), Vector3(c.x, 0.07, c.y), false)
	rug(r.at(0, 0.55), 1.7, 2.4)
	# Dầm trần, nẹp chân trần.
	var hh := r.h + 0.10
	for i in 7:
		f.box(mt("wood_dark"), Vector3(0.20, 0.24, r.room.size.y), Vector3(-6.6 + i * 2.2, hh - 0.12, r.room.get_center().y), 0.015)
	for sz: float in [r.room.position.y + 0.06, r.room.end.y - 0.06]:
		f.box(mt("wood_dark"), Vector3(r.room.size.x, 0.12, 0.12), Vector3(0, hh - 0.30, sz), 0.02)


static func _th_office(r: R, _e: Dictionary) -> void:
	var zb := r.room.position.y
	# Bàn quan thị chính trên bục: người ngồi quay ra cửa.
	var t := r.at(0, zb + 1.72, 0.0, 0.14)
	table(t, 2.3, 0.82, 0.76, "baize")
	papers(t, Vector3(0.10, 0.767, -0.18), 4)
	book(t, Vector3(-0.55, 0.767, -0.02), 1)
	book(t, Vector3(-0.56, 0.817, -0.03), 2, false, 0.2)
	inkwell(t, Vector3(0.45, 0.767, -0.05))
	candlestick(t, Vector3(0.92, 0.767, 0.12), 0.24)
	candlestick(t, Vector3(-0.92, 0.767, 0.12), 0.24)
	var seat := r.at(0.05, zb + 1.72 - 0.41 - 0.17, 0.0, 0.14)
	chair(seat, true, "velvet")
	seat.station("viet", Vector3.ZERO, 0.0, Vector3(0.78, 0, 0.0), {"hand": Vector3(-0.09, 0.79, 0.36), "slope": 0.0, "job": "thu_ky"})
	r.pts["ban"] = Vector3(0, 0.14, zb + 2.75)
	# Lan can ngăn dân với chỗ làm việc, chừa lối giữa.
	for sx: float in [-1.0, 1.0]:
		rail(r.at(sx * 4.35, zb + 2.75), 3.1)
		var hd := r.at(sx * 4.55, zb + 1.72)
		high_desk(hd, 3 + int(sx))
		hd.station("viet", Vector3(0, 0, -0.50), 0.0, Vector3(0.0, 0, -0.62), {"hand": Vector3(-0.05, 1.105, 0.42), "slope": 0.24, "stand_up": true, "job": "thu_lai"})
	r.at(0, zb).r.pts["bang"] = Vector3(r.room.end.x - 0.95, 0, -1.35)


static func _th_shelves(r: R, _e: Dictionary) -> void:
	var zb := r.room.position.y
	for sx: float in [-1.0, 1.0]:
		var f := r.at(sx * 4.62, zb)
		bookcase(f, 1.85, 2.55)
		f.station("ke", Vector3(0.45 * sx, 0, 0.62), PI, Vector3(0.45 * sx, 0, 0.70), {"y": [1.05, 1.45, 0.75], "job": "thu_lai"})
	arms(r.at(0, zb), 2.85, 1.25)
	for sx: float in [-1.0, 1.0]:
		sconce(r.at(sx * 1.35, zb), 2.15)


static func _th_public(r: R, _e: Dictionary) -> void:
	var zf := r.room.end.y
	for sx: float in [-1.0, 1.0]:
		var bn := r.at(sx * 4.62, zf - 0.56, PI)
		bench(bn, 2.3)
		for k in 2:
			bn.station("ngoi", Vector3(-0.55 + k * 1.1, 0, 0), 0.0, Vector3(-0.55 + k * 1.1, 0, 0.35), {"job": "dan"})
	# Chỗ dân đứng trình việc trước lan can, chỗ quét sàn.
	r.at(0, 0).station("dung", Vector3(-1.5, 0, -1.15), PI, Vector3(-1.5, 0, -1.0), {"job": "dan"})
	r.at(0, 0).station("dung", Vector3(5.7, 0, -1.0), PI * 0.5, Vector3(5.7, 0, -1.0), {"job": "dan"})
	for q: Vector2 in [Vector2(-3.2, -0.6), Vector2(3.0, -0.4), Vector2(-5.2, 0.1), Vector2(2.2, 0.9)]:
		r.at(q.x, q.y).station("quet", Vector3.ZERO, r.rng.randf() * TAU, Vector3.ZERO, {"job": "quet"})


static func _th_walls(r: R, _e: Dictionary) -> void:
	var f := r.at(0, 0)
	wainscot(f, 0.95, [[0, 0.0, 1.12], [2, 4.62, 0.95], [2, -4.62, 0.95], [3, -1.35 - r.room.get_center().y, 0.88]])
	fireplace(r.at(r.room.position.x, -1.35, PI * 0.5), r.h + 0.1)
	var right := r.at(r.room.end.x, -1.35, -PI * 0.5)
	notice(right, 1.6, 1.05, 1.68)
	clock(r.at(r.room.end.x, r.room.position.y + 0.55, -PI * 0.5))
	chandelier(r.at(-3.3, -1.0), 2.85, r.h + 0.1)
	chandelier(r.at(3.3, -1.0), 2.85, r.h + 0.1)
	for sx: float in [-1.0, 1.0]:
		sconce(r.at(sx * 4.62, r.room.end.y, PI), 2.05)


static func _gu_floor(r: R, _e: Dictionary) -> void:
	var f := r.at(0, 0)
	planks(f, r.room)
	wainscot(f, 0.90, [[0, 0.0, 1.0 if r.room.size.x > 9.0 else 0.85], [1, 0.9, 0.88]], "wood_dark")


static func _gu_counter(r: R, _e: Dictionary) -> void:
	var big := r.room.size.x > 9.0
	var zb := r.room.position.y
	var w := 3.6 if big else 2.5
	var cx := -1.2 if big else -0.75
	var f := r.at(cx, zb + 1.72)
	counter(f, w)
	scales(f, Vector3(-w * 0.5 + 0.55, 1.0, 0.0))
	coins(f, Vector3(0.45, 1.0, -0.08))
	book(f, Vector3(0.05, 1.0, -0.06), 0, true)
	inkwell(f, Vector3(0.32, 1.0, 0.10))
	candlestick(f, Vector3(w * 0.5 - 0.2, 1.0, 0.05), 0.2)
	f.station("viet", Vector3(0.10, 0, -0.56), 0.0, Vector3(0.10, 0, -0.66), {"hand": Vector3(-0.05, 1.045, 0.45), "slope": 0.0, "stand_up": true, "job": "chu_hoi"})
	f.station("can", Vector3(-w * 0.5 + 0.55, 0, -0.56), 0.0, Vector3(-w * 0.5 + 0.55, 0, -0.66), {"job": "can"})
	goods_shelf(r.at(cx, zb), 2.3 if big else 1.9, 2.1 if big else 1.9)
	f.station("ke", Vector3(-0.85 if big else -0.62, 0, -0.98), PI, Vector3(-0.85 if big else -0.62, 0, -0.90), {"y": [1.15, 1.6, 0.7], "job": "can"})
	r.pts["quay"] = f.p(Vector3(0.10, 0, 0.85))
	f.station("dung", Vector3(1.0 if big else 0.75, 0, 0.72), PI, Vector3(1.0 if big else 0.75, 0, 0.9), {"job": "khach"})


static func _gu_goods(r: R, _e: Dictionary) -> void:
	var big := r.room.size.x > 9.0
	var rm := r.room
	# Góc trái cạnh cửa: thùng hàng chờ khuân; góc trái trong: chỗ xếp.
	var a := r.at(rm.position.x + 0.55, rm.end.y - 0.60)
	crate(a, Vector3(0, 0, 0), 0.56)
	if big:
		crate(a, Vector3(0.62, 0, 0.03), 0.56, 0.05)
		crate(a, Vector3(0.05, 0, -0.62), 0.56, -0.04)
		a.solid(Vector3(1.24, 0.56, 0.60), Vector3(0.32, 0.28, 0.02))
		a.solid(Vector3(0.60, 0.56, 0.60), Vector3(0.05, 0.28, -0.62))
	else:
		a.solid(Vector3(0.58, 0.56, 0.58), Vector3(0, 0.28, 0))
	var bx := rm.position.x + (0.62 if big else 0.45)
	var b := r.at(bx, rm.position.y + (0.62 if big else 0.5))
	if big:
		crate(b, Vector3(0, 0, 0), 0.56, 0.03)
		barrel(b, Vector3(0.72, 0, 0.02))
		sack(b, Vector3(0.05, 0, 0.68))
		sack(b, Vector3(0.0, 0, 1.22), 0.9, 0.8)
		b.solid(Vector3(0.58, 0.56, 0.58), Vector3(0, 0.28, 0))
		b.solid(Vector3(0.60, 0.80, 0.60), Vector3(0.72, 0.40, 0.02))
		b.solid(Vector3(0.55, 0.60, 1.10), Vector3(0.03, 0.30, 0.95))
		# Hai chồng cho phu khuân: từ chồng cạnh cửa sang chồng góc trong rồi ngược lại.
		r.at(0, 0).station("khuan", Vector3(rm.position.x + 1.17, 0, rm.end.y - 1.28), 0.0, Vector3(rm.position.x + 1.17, 0, rm.end.y - 1.45), {"job": "phu", "top": a.p(Vector3(0.62, 0.56, 0.03)), "end": 0})
		r.at(0, 0).station("khuan", Vector3(rm.position.x + 1.33, 0, rm.position.y + 1.50), PI, Vector3(rm.position.x + 1.33, 0, rm.position.y + 1.75), {"job": "phu", "top": b.p(Vector3(0.0, 0.56, 0.0)), "end": 1})
	else:
		barrel(b, Vector3(0, 0, 0), 0.9)
		sack(b, Vector3(0.0, 0, 0.56), 0.85)
		b.solid(Vector3(0.52, 0.72, 0.52), Vector3(0, 0.36, 0))
		b.solid(Vector3(0.48, 0.5, 0.48), Vector3(0, 0.25, 0.56))
	# Bàn khách buôn ngồi tính sổ (chỉ nhà hội lớn).
	if big:
		var t := r.at(3.55, 0.25, -PI * 0.5)
		table(t, 1.5, 0.75)
		book(t, Vector3(0.30, 0.76, -0.12), 3, true)
		papers(t, Vector3(-0.35, 0.76, 0.05), 3)
		candlestick(t, Vector3(-0.05, 0.76, 0.18), 0.18)
		inkwell(t, Vector3(0.05, 0.76, -0.10))
		for k in 2:
			var ch := t.sub(Vector3(0.30 if k == 0 else -0.25, 0, -0.545 if k == 0 else 0.545), 0.0 if k == 0 else PI)
			chair(ch, false)
			if k == 0:
				ch.station("viet", Vector3.ZERO, 0.0, Vector3(0.66, 0, 0.0), {"hand": Vector3(-0.09, 0.79, 0.34), "slope": 0.0, "job": "khach"})
			else:
				ch.station("ngoi", Vector3.ZERO, 0.0, Vector3(0.66, 0, 0.0), {"job": "khach"})


static func _gu_walls(r: R, _e: Dictionary) -> void:
	var big := r.room.size.x > 9.0
	var rm := r.room
	fireplace(r.at(rm.end.x, -0.9, -PI * 0.5), r.h + 0.1)
	if big:
		chalkboard(r.at(rm.end.x, 2.35, -PI * 0.5), 1.7, 1.25, 1.80)
		r.pts["bang_gia"] = Vector3(rm.end.x - 0.95, 0, 2.2)
		r.movers.append({"k": "map", "xf": Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(rm.position.x + 0.03, 1.85, 0.2)), "s": Vector2(2.1, 1.35)})
		chandelier(r.at(-0.4, 0.7), 2.45, r.h + 0.1, 0.5, 6)
		r.at(0, 0).station("dung", Vector3(rm.end.x - 1.15, 0, 2.55), PI * 0.5, Vector3(rm.end.x - 1.3, 0, 2.5), {"job": "khach"})
		r.at(0, 0).station("dung", Vector3(rm.position.x + 1.0, 0, 0.25), -PI * 0.5, Vector3(rm.position.x + 1.2, 0, 0.2), {"job": "khach"})
	else:
		chalkboard(r.at(rm.position.x, -0.25, PI * 0.5), 1.5, 1.05, 1.72)
		r.pts["bang_gia"] = Vector3(rm.position.x + 0.9, 0, -0.1)
		chandelier(r.at(0.2, 0.5), 2.18, r.h + 0.1, 0.38, 5)
		r.at(0, 0).station("dung", Vector3(1.7, 0, 1.2), -2.2, Vector3(1.7, 0, 1.2), {"job": "khach"})
	sconce(r.at(-1.35 if big else -1.2, rm.end.y, PI), 1.95 if big else 1.75)


static func _ch_floor(r: R, e: Dictionary) -> void:
	var f := r.at(0, 0)
	tiles(f, r.room, 0.70, "slab_a", "slab_b")
	var wh := r.h
	var rm := r.room
	var apse := float(e.get("apse", 0.0))
	# Trần gỗ: vòm thấp hai mảng nghiêng, dầm ngang.
	var g := TownProps.Geo.new()
	var hx := rm.size.x * 0.5
	var z0 := rm.position.y
	var z1 := rm.end.y
	var top := wh + 0.28
	var n := 10
	for i in n:
		var a0 := PI * i / n
		var a1 := PI * (i + 1) / n
		var y0 := wh - 0.62 + sin(a0) * (top - wh + 0.62)
		var y1 := wh - 0.62 + sin(a1) * (top - wh + 0.62)
		EuroProps.fq(g, Vector3(-cos(a0) * hx, y0, z0), Vector3(-cos(a1) * hx, y1, z0), Vector3(-cos(a1) * hx, y1, z1), Vector3(-cos(a0) * hx, y0, z1), Vector3(cos(a0) * 0.5, -1, 0))
	f.put(mt("wood"), g)
	var bays := 5 if rm.size.y > 12.0 else 3
	for i in bays + 1:
		var z := lerpf(z0 + 0.12, z1 - 0.12, float(i) / bays)
		f.box(mt("wood_dark"), Vector3(rm.size.x, 0.20, 0.18), Vector3(0, wh - 0.62, z), 0.02)
		for sx: float in [-1.0, 1.0]:
			f.beam(mt("wood_dark"), Vector3(sx * (hx - 0.04), wh - 1.35, z), Vector3(sx * (hx - 0.75), wh - 0.68, z), 0.12, 0.12)
	# Bục cung thánh.
	var dz := (2.0 if apse > 0.0 else 1.75)
	var dais := Rect2(-hx, z0, rm.size.x, dz)
	if apse > 0.0:
		dais = Rect2(-hx, z0 - apse, rm.size.x, dz + apse)
	r.levels.append([dais, 0.14])
	f.box(mt("stone"), Vector3(rm.size.x, 0.14, dz), Vector3(0, 0.07, z0 + dz * 0.5), 0.012)
	f.solid(Vector3(rm.size.x, 0.14, dz), Vector3(0, 0.07, z0 + dz * 0.5), false)
	if apse > 0.0:
		var zc := z0 - HallShell.T
		f.box(mt("stone"), Vector3(5.6, 0.14, HallShell.T + 0.02), Vector3(0, 0.07, z0 - HallShell.T * 0.5), 0.0)
		f.lathe(mt("stone"), "af3_apse_floor_%.2f" % apse, [Vector2(apse, 0.0), Vector2(apse, 0.14), Vector2(apse, 0.14), Vector2(0.0, 0.14)], 24, Vector3(0, 0, zc))
		f.solid(Vector3(apse * 2.0 - 0.3, 0.14, apse), Vector3(0, 0.07, zc - apse * 0.5), false)
		r.areas.append(Rect2(-apse * 0.72, zc - apse * 0.62, apse * 1.44, apse * 0.62 + 0.8))
	rug(r.at(0, (z1 + z0 + dz) * 0.5 - 0.2), 1.05, rm.size.y - dz - 2.2)


static func _ch_pews(r: R, _e: Dictionary) -> void:
	var big := r.room.size.y > 12.0
	var x0 := 0.86 if big else 0.72
	var x1 := 3.40 if big else 2.12
	var w := x1 - x0
	var zs: Array = []
	var z := 3.3 if big else 0.5
	for i in (7 if big else 3):
		zs.append(z)
		z -= 1.05
	for i in zs.size():
		for sx: float in [-1.0, 1.0]:
			var f := r.at(sx * (x0 + x1) * 0.5, float(zs[i]), PI)
			bench(f, w, true)
			if i % 2 == 0 or i == zs.size() - 1:
				# Khung quay PI nên lối giữa nhà thờ nằm về phía +X * sx của khung.
				var ex := sx * (w * 0.5 - 0.45)
				f.station("cau", Vector3(ex, 0, 0), 0.0, Vector3(sx * (w * 0.5 + 0.45), 0, 0.0), {"job": "tin_do"})


static func _ch_altar(r: R, e: Dictionary) -> void:
	var z0 := r.room.position.y
	var apse := float(e.get("apse", 0.0))
	if apse > 0.0:
		var f := r.at(0, z0 - 1.55, 0.0, 0.14)
		altar(f, 2.1)
		sun_disc(r.at(0, z0 - HallShell.T - apse + 0.05), 3.35, 1.45)
		f.station("nen", Vector3(-0.62, 0, 0.92), PI, Vector3(-0.62, 0, 1.15), {"job": "linh_muc", "aim": Vector3(0.05, 1.45, 0.62)})
	else:
		var f := r.at(0, z0 + 0.50, 0.0, 0.14)
		altar(f, 1.7)
		sun_disc(r.at(0, z0), 2.95, 1.1)
		f.station("nen", Vector3(-0.50, 0, 0.92), PI, Vector3(-0.50, 0, 1.0), {"job": "linh_muc", "aim": Vector3(0.05, 1.45, 0.62)})
	var lx := -2.1 if apse > 0.0 else -1.55
	var lz := z0 + (1.35 if apse > 0.0 else 1.30)
	var l := r.at(lx, lz, 0.0, 0.14)
	lectern(l)
	l.station("giang", Vector3(0, 0, -0.46), 0.0, Vector3(0.0, 0, -0.56), {"job": "linh_muc"})
	r.pts["linh_muc"] = Vector3(lx, 0, lz + 1.0)


static func _ch_front(r: R, _e: Dictionary) -> void:
	var big := r.room.size.y > 12.0
	var rm := r.room
	# Bên phải cửa: giá nến, hòm công đức. Bên trái: toà giải tội.
	var cz := rm.end.y - (2.0 if big else 1.55)
	var rack := r.at(rm.end.x - 0.30, cz, -PI * 0.5)
	r.pts["nen_trong"] = candle_rack(rack, 1.25 if big else 0.95)
	r.pts["nen"] = Vector3(rm.end.x - 1.0, 0, cz)
	rack.station("nen", Vector3(0.25, 0, 0.68), PI, Vector3(0.25, 0, 0.8), {"job": "tin_do", "aim": Vector3(0.0, 1.10, 0.56)})
	var ax := 1.55 if big else 1.38
	var ab := r.at(ax, rm.end.y - (1.15 if big else 1.25), PI) if big else r.at(rm.end.x - 0.25, cz - 0.95, -PI * 0.5)
	alms_box(ab)
	r.pts["hom"] = ab.p(Vector3(0, 0, 0.62))
	var bw := 1.9 if big else 1.6
	var bz := rm.end.y - (2.05 if big else 1.85)
	var bt := r.at(rm.position.x, bz, PI * 0.5)
	booth(bt, bw)
	r.pts["toa"] = bt.p(Vector3(-bw * 0.25, 0, 1.55))
	r.pts["toa_trong"] = bt.p(Vector3(-bw * 0.25, 0.10, 0.50))
	r.pts["toa_mat"] = bt.p(Vector3(-bw * 0.25, 1.56, 0.86))


static func _ch_lights(r: R, _e: Dictionary) -> void:
	var big := r.room.size.y > 12.0
	var rm := r.room
	var zs: Array = [3.4, -2.2] if big else [0.3]
	for z: float in zs:
		chandelier(r.at(0, z), 3.35 if big else 3.0, r.h + 0.2, 0.62 if big else 0.45, 10 if big else 7)
	if big:
		for sx: float in [-1.0, 1.0]:
			for i in 4:
				sconce(r.at(sx * rm.size.x * 0.5, -3.95 + i * 3.04 - 0.0, -sx * PI * 0.5), 2.2)
	for q: Vector2 in ([Vector2(0, 5.6), Vector2(0.1, 0.6)] if big else [Vector2(0.2, 2.3)]):
		r.at(q.x, q.y).station("quet", Vector3.ZERO, r.rng.randf() * TAU, Vector3.ZERO, {"job": "quet"})


# ---------- Đồ cầm tay của người trong nhà ----------

static func tool_mesh(id: String) -> ArrayMesh:
	if _tools.has(id):
		return _tools[id]
	var b := GeoKit.Batch.new()
	match id:
		"but":        # bút lông ngỗng, ngòi ở gốc, chếch lên +Y
			b.cyl(mt("linen"), Vector3.ZERO, Vector3(0, 0.12, 0), 0.0018, 0.003, 5, true)
			b.box(mt("linen"), Vector3(0.002, 0.15, 0.026), Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.17, -0.008)), 0.0)
		"so":         # sổ cầm tay
			b.box(mt("book0"), Vector3(0.20, 0.045, 0.27), Transform3D.IDENTITY, 0.004)
			b.box(mt("paper"), Vector3(0.19, 0.034, 0.274), Transform3D(Basis(), Vector3(0.008, 0, 0)), 0.0)
		"choi":       # chổi cán dài, đầu cán trên ở gốc, xuôi -Y
			b.cyl(mt("wood"), Vector3(0, 0.12, 0), Vector3(0, -1.02, 0), 0.014, 0.016, 7, true)
			b.cyl(mt("sack"), Vector3(0, -0.98, 0), Vector3(0, -1.34, 0), 0.035, 0.11, 9, true)
			b.cyl(mt("rope"), Vector3(0, -1.02, 0), Vector3(0, -1.06, 0), 0.05, 0.055, 9, true)
		"moi":        # que mồi nến dài
			b.cyl(mt("wood"), Vector3(0, 0, -0.12), Vector3(0, 0, 0.36), 0.008, 0.005, 6, true)
			TownProps.put(b, mt("flame"), TownProps.lathe("af3_flame", [Vector2(0, 0), Vector2(0.007, 0.006), Vector2(0.0085, 0.016), Vector2(0.005, 0.034), Vector2(0, 0.052)], 6), Transform3D(Basis(), Vector3(0, 0, 0.36)))
		"thung":      # thùng hàng phu khuân
			var r := R.new()
			r.b = b
			crate(r.at(0, 0), Vector3(0, 0, 0), 0.42)
		"muoi":       # muôi gỗ cán dài, lòng muôi ở gốc, cán theo +Y
			b.cyl(mt("wood"), Vector3(0, 0.0, 0), Vector3(0, 0.60, 0), 0.010, 0.012, 6, true)
			b.cyl(mt("wood"), Vector3(0, -0.02, 0), Vector3(0, 0.03, 0), 0.035, 0.028, 9, true)
		"chai":       # bàn chải lông ngựa, mặt lông về +Z
			b.box(mt("wood"), Vector3(0.17, 0.065, 0.022), Transform3D(Basis(), Vector3(0, 0, -0.012)), 0.008)
			b.box(mt("sack"), Vector3(0.155, 0.055, 0.022), Transform3D(Basis(), Vector3(0, 0, 0.010)), 0.0)
		"qua":        # quả cân
			b.cyl(mt("bronze"), Vector3.ZERO, Vector3(0, 0.05, 0), 0.024, 0.02, 8, true)
	_tools[id] = b.commit()
	return _tools[id]
