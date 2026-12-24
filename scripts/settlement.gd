class_name Settlement
extends RefCounted
## Công trình thêm trên đảo (ROADMAP J2):
##  - Thị trấn cảng: vòng nhà thứ hai, hải đăng trên mũi đất, triền đóng tàu có sườn tàu đóng dở,
##    kè đá + kho hàng + cần cẩu, sạp chợ, đèn đường, rào.
##  - Đảo hoang (không cảng, trừ reef/volcano/fort/home): xóm chài (nhà sàn, giàn phơi cá, xuồng kéo
##    lên bãi, cầu gỗ nhỏ) hoặc tháp canh đổ nát + tường đá cũ.
## Mọi thứ sinh tất định từ seed của đảo, chạy SAU khi đặt trại / rương (không đụng tới chúng).
## Mỗi cụm gộp thành một mesh theo vật liệu (vài draw call); vật nhỏ không đổ bóng.

var isl: Island
var rng := RandomNumberGenerator.new()
var big: GeoKit.Batch
var small: GeoKit.Batch
var sites: Array = []    # [{kind, pos (toàn cục), dir}] — cho kịch bản thử / bản đồ


class Frame:
	var o: Vector3
	var bs: Basis
	var yaw: float

	func _init(c: Vector3, y: float) -> void:
		o = c
		yaw = y
		bs = Basis(Vector3.UP, y)

	func p(x: float, y: float, z: float) -> Vector3:
		return o + bs * Vector3(x, y, z)

	func xf(x: float, y: float, z: float, extra := Basis()) -> Transform3D:
		return Transform3D(bs * extra, p(x, y, z))


static func build(island: Island) -> void:
	island.house_view = 700.0   # nhà thêm (vòng ngoài, kho, nhà gác đèn) ẩn sớm hơn nhà phố chính
	var s := Settlement.new()
	s.isl = island
	s.rng.seed = hash(str(island.def["id"]) + "_settle")
	if island.has_port:
		s._port_town()
	elif not island.biome in ["reef", "volcano", "fort", "home", "town", "snow", "ice"]:
		s._wild()
	island.settle_sites = s.sites


# ---------- Vật liệu ----------
# Gỗ, đá, vôi, rơm: ảnh chụp CC0 qua GeoKit.mat() (ROADMAP O4b), phủ theo kích thước thật.
# towns.gd / ruins.gd / island.gd cũng gọi các hàm này nên đổi ở đây là đổi chung.

static func m_wood() -> Material:
	return GeoKit.mat("wood_planks")


static func m_dark() -> Material:
	return GeoKit.mat("wood_planks", Color(0.34, 0.24, 0.16))


static func m_old() -> Material:
	return GeoKit.mat("wood_old")


static func m_stone() -> Material:
	return GeoKit.mat("stone_wall", Color(1.0, 0.96, 0.90))


static func m_ruin() -> Material:
	return GeoKit.mat("stone_old", Color(0.80, 0.86, 0.76))


static func m_white() -> Material:
	return GeoKit.mat("plaster", Color(1.0, 0.97, 0.92))


static func m_red() -> Material:
	return GeoKit.mat("plaster", Color(0.78, 0.25, 0.17))


## Rơm: UV theo mét (hộp GeoKit, mái Island._roof_soup), hai mặt để nhìn được từ dưới hiên.
static func m_thatch() -> Material:
	return GeoKit.mat("thatch", Color(-1, -1, -1), 1.0, 2.0, true)


static func m_iron() -> Material:
	return GeoKit.flat("iron", Color(0.12, 0.12, 0.13), 0.5, 0.65)


static func m_glass() -> Material:
	return GeoKit.flat("lamp_glass", Color(1.0, 0.80, 0.44), 0.3, 0.0, 2.4)


static func m_rope() -> Material:
	return GeoKit.flat("rope", Color(0.56, 0.46, 0.31), 0.95)


static func m_canvas(i: int) -> Material:
	var cols := [Color(0.66, 0.18, 0.13), Color(0.88, 0.82, 0.68), Color(0.22, 0.34, 0.52), Color(0.74, 0.56, 0.22)]
	return GeoKit.flat("canvas_%d" % i, cols[i % cols.size()], 0.95, 0.0, 0.0, true)


static func m_roof_metal() -> Material:
	return GeoKit.flat("lh_roof", Color(0.20, 0.34, 0.30), 0.45, 0.55)


static func m_rock() -> Material:
	return GeoKit.rock_mat("rock_proc", Color(0.62, 0.60, 0.56))


# ---------- Tiện ích ----------

func _h(p: Vector2) -> float:
	return isl.height_local(p.x, p.y)


func _min_h(c: Vector2, r: float) -> float:
	var lo := _h(c)
	for i in 8:
		lo = minf(lo, _h(c + Vector2.from_angle(TAU * i / 8.0) * r))
	return lo


func _max_h(c: Vector2, r: float) -> float:
	var hi := _h(c)
	for i in 8:
		hi = maxf(hi, _h(c + Vector2.from_angle(TAU * i / 8.0) * r))
	return hi


## Bán kính bờ theo một hướng (như Island._find_shore nhưng dò thô 4 m rồi tinh 0,5 m — nhanh hơn ~6 lần).
func _shore(dir: Vector2, _raw := false) -> float:
	var e := isl.extent(dir)
	var r := e * 1.3
	while r > 0.0:
		if isl.height_local(dir.x * r, dir.y * r) > 0.25:
			var hi := r + 4.0
			while hi > r:
				if isl.height_local(dir.x * hi, dir.y * hi) > 0.25:
					return hi
				hi -= 0.5
			return r
		r -= 4.0
	return e * 0.5


func _mark(c: Vector2, r: float) -> void:
	isl.built_spots.append([c, r])
	isl._blocked.append([c, r])


func _cbox(xf: Transform3D, size: Vector3) -> void:
	var bs := BoxShape3D.new()
	bs.size = size
	isl._add_shape(bs, xf)


## Cách xa trại, tháp canh, rương.
func _far_from_camps(c: Vector2, margin: float) -> bool:
	for cp: Dictionary in isl.camps:
		var g: Vector3 = cp["pos"]
		if c.distance_to(Vector2(g.x - isl.position.x, g.z - isl.position.z)) < float(cp["radius"]) + margin:
			return false
	for t: Dictionary in isl.towers:
		var b: Vector3 = t["base"]
		if c.distance_to(Vector2(b.x - isl.position.x, b.z - isl.position.z)) < margin + 4.0:
			return false
	for ch: Dictionary in isl.chests:
		if is_instance_valid(ch["node"]):
			var cn: Node3D = ch["node"]
			if c.distance_to(Vector2(cn.position.x, cn.position.z)) < margin + 1.0:
				return false
	return true


## Tâm cách xa trại, tháp, khu đặc biệt.
func _clear_of_features(c: Vector2, margin: float) -> bool:
	for cp: Dictionary in isl.camps:
		var g: Vector3 = cp["pos"]
		if c.distance_to(Vector2(g.x - isl.position.x, g.z - isl.position.z)) < float(cp["radius"]) + margin:
			return false
	for t: Dictionary in isl.towers:
		var b: Vector3 = t["base"]
		if c.distance_to(Vector2(b.x - isl.position.x, b.z - isl.position.z)) < margin:
			return false
	# Vùng chừa lớn (cả thị trấn, r ~50 m) không tính: công trình cảng nằm ngay trong đó.
	for bl: Array in isl._blocked:
		if float(bl[1]) < 40.0 and c.distance_to(bl[0]) < float(bl[1]) + margin * 0.5:
			return false
	return isl.is_free(c, margin * 0.5)


# ---------- Khối dùng chung ----------

## Cầu gỗ: ván ngang, dầm dọc, cọc tròn có giằng chéo. a = đầu trên bờ, dir = hướng ra biển.
## Trả về điểm cuối (cục bộ). solid: thêm collision mặt cầu.
func pier(b: GeoKit.Batch, a: Vector2, dir: Vector2, length: float, width: float, top_y: float, step := 4.0, solid := true, bollards := true) -> Vector2:
	isl.tag("pier")
	var side := Vector2(-dir.y, dir.x)
	var yaw := atan2(dir.x, dir.y)
	var bs := Basis(Vector3.UP, yaw)
	var pitch := 0.32
	var n := int(length / pitch)
	var wood := m_wood()
	var dark := m_old()
	for i in n:
		var q := a + dir * ((i + 0.5) * pitch)
		var jy := rng.randf_range(-0.012, 0.01)
		var w := width - (0.0 if i % 7 != 3 else 0.25)
		b.box(wood, Vector3(w, 0.07, pitch - 0.035), Transform3D(bs * Basis(Vector3.UP, rng.randf_range(-0.012, 0.012)), Vector3(q.x, top_y - 0.035 + jy, q.y)), 0.012)
	# Dầm dọc dưới ván
	for sx: float in [-0.42, 0.0, 0.42]:
		var o := side * (width * sx)
		b.beam(dark, Vector3(a.x + o.x, top_y - 0.17, a.y + o.y), Vector3(a.x + o.x + dir.x * length, top_y - 0.17, a.y + o.y + dir.y * length), 0.18, 0.2)
	# Gờ hai bên mép
	for sx2: float in [-1.0, 1.0]:
		var o2 := side * (width * 0.5 - 0.08) * sx2
		b.beam(dark, Vector3(a.x + o2.x, top_y + 0.06, a.y + o2.y), Vector3(a.x + o2.x + dir.x * length, top_y + 0.06, a.y + o2.y + dir.y * length), 0.16, 0.12)
	# Cọc + giằng
	var k := 1.0
	while k <= length + 0.01:
		var q2 := a + dir * minf(k, length - 0.2)
		var floor_y := minf(_h(q2), top_y - 0.6)
		var tops: Array = []
		for sx3: float in [-1.0, 1.0]:
			var pp := q2 + side * ((width * 0.5 - 0.12) * sx3)
			var fy := minf(_h(pp), top_y - 0.5) - 0.6
			b.cyl(dark, Vector3(pp.x, fy, pp.y), Vector3(pp.x, top_y + 0.12, pp.y), 0.17, 0.15, 8)
			tops.append(Vector3(pp.x, top_y - 0.35, pp.y))
		if floor_y < top_y - 1.4:
			var l0: Vector3 = tops[0]
			var r0: Vector3 = tops[1]
			b.beam(dark, l0, Vector3(r0.x, maxf(floor_y + 0.3, top_y - 2.4), r0.z), 0.1, 0.16)
			b.beam(dark, l0, r0, 0.12, 0.16)
		k += step
	var end := a + dir * length
	# Cọc buộc dây ở đầu cầu
	for sx4: float in ([-1.0, 1.0] if bollards else []):
		var bp := end - dir * 0.6 + side * ((width * 0.5 - 0.35) * sx4)
		b.cyl(dark, Vector3(bp.x, top_y, bp.y), Vector3(bp.x, top_y + 0.55, bp.y), 0.17, 0.17, 10)
		b.cyl(m_rope(), Vector3(bp.x, top_y + 0.3, bp.y), Vector3(bp.x, top_y + 0.42, bp.y), 0.19, 0.19, 10, false)
		isl._collide_cyl(Vector3(bp.x, top_y, bp.y), 0.18, 0.6)
	if solid:
		var mid := (a + end) * 0.5
		_cbox(Transform3D(bs, Vector3(mid.x, top_y - 0.2, mid.y)), Vector3(width, 0.4, length))
	return end


## Đèn đường gộp: đế đá, cột gỗ vát cạnh, tay đỡ, lồng đèn sắt có kính phát sáng.
func lamp(b: GeoKit.Batch, p: Vector2, y := -999.0, yaw := 0.0) -> void:
	if y < -900.0:
		p = isl.free_spot(p, 0.25)      # không cắm cột đèn vào vách nhà / đồ vật
	isl.tag("lamp")
	var g := _h(p) if y < -900.0 else y
	var bs := Basis(Vector3.UP, yaw)
	var base := Vector3(p.x, g, p.y)
	b.box(m_stone(), Vector3(0.46, 0.4, 0.46), Transform3D(bs, base + Vector3(0, 0.1, 0)), 0.05)
	b.box(m_dark(), Vector3(0.17, 3.0, 0.17), Transform3D(bs, base + Vector3(0, 1.75, 0)), 0.03)
	var arm_end := base + bs * Vector3(0.55, 3.05, 0)
	b.beam(m_iron(), base + Vector3(0, 3.1, 0), arm_end, 0.05, 0.06)
	b.beam(m_iron(), base + Vector3(0, 2.75, 0), base + bs * Vector3(0.35, 3.05, 0), 0.04, 0.04)
	var lc := arm_end - Vector3(0, 0.33, 0)
	b.box(m_glass(), Vector3(0.24, 0.32, 0.24), Transform3D(bs, lc), 0.02)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(m_iron(), Vector3(0.03, 0.36, 0.03), Transform3D(bs, lc + bs * Vector3(0.13 * sx, 0, 0.13 * sz)), 0.0)
	b.box(m_iron(), Vector3(0.32, 0.05, 0.32), Transform3D(bs, lc + Vector3(0, 0.19, 0)), 0.015)
	b.box(m_iron(), Vector3(0.18, 0.08, 0.18), Transform3D(bs, lc + Vector3(0, 0.25, 0)), 0.02)
	b.box(m_iron(), Vector3(0.28, 0.04, 0.28), Transform3D(bs, lc - Vector3(0, 0.18, 0)), 0.01)
	isl._collide_cyl(base, 0.18, 3.0)


## Sạp chợ: 4 cột, quầy, mái vải dốc, hàng bày trên quầy. Mặt trước (+Z cục bộ) quay ra đường.
func stall(b: GeoKit.Batch, s: GeoKit.Batch, c: Vector2, yaw: float, canvas: int, goods: String) -> void:
	isl.tag("stall")
	var f := Frame.new(Vector3(c.x, _h(c), c.y), yaw)
	var dark := m_dark()
	for sx: float in [-1.2, 1.2]:
		b.box(dark, Vector3(0.12, 2.5, 0.12), f.xf(sx, 1.25, 0.75), 0.02)
		b.box(dark, Vector3(0.12, 2.1, 0.12), f.xf(sx, 1.05, -0.75), 0.02)
	b.box(m_wood(), Vector3(2.5, 0.08, 0.9), f.xf(0, 0.95, 0.35), 0.02)
	b.box(m_wood(), Vector3(2.5, 0.85, 0.06), f.xf(0, 0.5, 0.78), 0.015)
	b.box(m_wood(), Vector3(2.3, 0.06, 0.8), f.xf(0, 0.35, 0.3), 0.01)
	# Mái vải: hai tấm dốc ra trước, mép trước rủ xuống (diềm).
	var cv := m_canvas(canvas)
	b.beam(cv, f.p(0, 2.18, -0.95), f.p(0, 2.55, 0.05), 2.8, 0.03, 0.0)
	b.beam(cv, f.p(0, 2.55, 0.05), f.p(0, 2.35, 1.05), 2.8, 0.03, 0.0)
	for i in 7:
		var x := -1.2 + i * 0.4
		b.box(cv, Vector3(0.36, 0.22, 0.02), f.xf(x, 2.24, 1.06, Basis(Vector3.RIGHT, 0.08)), 0.0)
	b.box(m_canvas(1), Vector3(2.8, 0.05, 0.05), f.xf(0, 2.56, 0.05), 0.0)
	match goods:
		"fish":
			for i in 7:
				s.model(Island.SURVIVAL + "fish.glb", Transform3D(f.bs * Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)).scaled(Vector3.ONE * 2.6), f.p(-1.0 + i * 0.33, 1.0, 0.35 + rng.randf_range(-0.12, 0.12))))
			s.model(Island.SURVIVAL + "bucket.glb", Transform3D(f.bs.scaled(Vector3.ONE * 4.0), f.p(1.6, 0.0, 0.6)))
			s.model(Island.SURVIVAL + "fish-large.glb", Transform3D(f.bs.scaled(Vector3.ONE * 2.4), f.p(0.6, 0.38, 0.3)))
		"pots":
			for i in 3:
				s.model(Island.NATURE + "pot_small.glb", Transform3D(f.bs.scaled(Vector3.ONE * 2.6), f.p(-0.9 + i * 0.8, 0.99, 0.35)))
			s.model(Island.NATURE + "pot_large.glb", Transform3D(f.bs.scaled(Vector3.ONE * 2.8), f.p(1.7, 0.0, 0.2)))
		_:
			for i in 3:
				s.model(Island.NATURE + "crop_pumpkin.glb", Transform3D(f.bs.scaled(Vector3.ONE * 2.2), f.p(-0.8 + i * 0.75, 0.99, 0.35)))
			s.model(Island.KIT + "crate.glb", Transform3D(f.bs.scaled(Vector3.ONE * 0.8), f.p(1.75, 0.0, 0.1)))
	_cbox(f.xf(0, 0.55, 0.3), Vector3(2.6, 1.1, 1.1))


## Một đống hàng: thùng, thùng tô-nô, bao (gộp vào lô vật nhỏ).
func cargo(s: GeoKit.Batch, c: Vector2, yaw: float, n: int, on_y := -INF) -> void:
	isl.tag("cargo")
	var g := maxf(_h(c), on_y)      # trên mặt kè thì đứng trên kè, không chìm vào thân đá
	var f := Frame.new(Vector3(c.x, g, c.y), yaw)
	var models := ["crate", "barrel", "crate-bottles", "crate", "barrel"]
	for i in n:
		var m: String = models[(i + rng.randi()) % models.size()]
		var x := (i % 3) * 1.25 - 1.25
		var z := (i / 3) * 1.3
		var sc := 0.85 if m != "barrel" else 0.75
		var y := 0.0
		s.model(Island.KIT + m + ".glb", Transform3D(f.bs * Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)).scaled(Vector3.ONE * sc), f.p(x, y, z)))
		if m == "crate" and rng.randf() < 0.45:
			s.model(Island.KIT + "crate.glb", Transform3D(f.bs * Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)).scaled(Vector3.ONE * 0.7), f.p(x, 0.66, z)))
	isl._collide_box(f.p(0, 0.6, (n / 3) * 0.6), Vector3(3.6, 1.2, 1.4 + (n / 3) * 1.3), yaw)


## Tường có lỗ (cửa / cửa sổ): đoạn thẳng p0 -> p1 (cục bộ frame), từ y0 cao h.
## hole = [tâm theo t (0..1), rộng, đáy, đỉnh] hoặc [].
func wall(b: GeoKit.Batch, f: Frame, mat: Material, p0: Vector2, p1: Vector2, y0: float, h: float, th: float, hole: Array, solid := true) -> void:
	var L := p0.distance_to(p1)
	var d := (p1 - p0) / L
	var yaw := atan2(d.y, d.x)
	var bs := Basis(Vector3.UP, -yaw)
	var pieces: Array = []   # [t0, t1, y_a, y_b]
	if hole.is_empty():
		pieces.append([0.0, L, y0, y0 + h])
	else:
		var hc: float = float(hole[0]) * L
		var hw: float = float(hole[1]) * 0.5
		pieces.append([0.0, hc - hw, y0, y0 + h])
		pieces.append([hc + hw, L, y0, y0 + h])
		if float(hole[2]) > 0.05:
			pieces.append([hc - hw, hc + hw, y0, y0 + float(hole[2])])
		pieces.append([hc - hw, hc + hw, y0 + float(hole[3]), y0 + h])
	for pc: Array in pieces:
		var t0: float = pc[0]
		var t1: float = pc[1]
		if t1 - t0 < 0.02 or float(pc[3]) - float(pc[2]) < 0.02:
			continue
		var mid := p0 + d * ((t0 + t1) * 0.5)
		var yc := (float(pc[2]) + float(pc[3])) * 0.5
		var size := Vector3(t1 - t0, float(pc[3]) - float(pc[2]), th)
		var xf := Transform3D(f.bs * bs, f.p(mid.x, yc, mid.y))
		b.box(mat, size, xf, 0.015)
		if solid:
			_cbox(xf, size)
	if not hole.is_empty():
		# Khung cửa
		var hc2: float = float(hole[0]) * L
		var hw2: float = float(hole[1]) * 0.5
		for e: float in [-1.0, 1.0]:
			var q := p0 + d * (hc2 + e * (hw2 + 0.04))
			b.box(m_dark(), Vector3(0.09, float(hole[3]) - float(hole[2]) + 0.1, th + 0.06), Transform3D(f.bs * bs, f.p(q.x, y0 + (float(hole[2]) + float(hole[3])) * 0.5, q.y)), 0.015)
		var q2 := p0 + d * hc2
		b.box(m_dark(), Vector3(hole[1] + 0.26, 0.1, th + 0.08), Transform3D(f.bs * bs, f.p(q2.x, y0 + float(hole[3]) + 0.04, q2.y)), 0.015)
		if float(hole[2]) > 0.05:
			b.box(m_dark(), Vector3(hole[1] + 0.2, 0.07, th + 0.14), Transform3D(f.bs * bs, f.p(q2.x, y0 + float(hole[2]) - 0.02, q2.y)), 0.015)


# ---------- Thị trấn cảng ----------

func _port_town() -> void:
	var out := isl.port_dir
	var side := Vector2(-out.y, out.x)
	var tc := isl.town_center
	var tca := tc.dot(out)
	var sh := isl.shore_r - tca
	var face_out := atan2(out.x, out.y)
	big = isl._town_batch
	small = GeoKit.Batch.new(big.origin)
	var P := func(a: float, l: float) -> Vector2: return tc + out * a + side * l

	# 1. Vòng nhà thứ hai: hàng sau quán rượu và hai dãy ngoài rào, nhìn ra biển.
	var ring := [
		[-55.0, 0.0, 6, 6, 2, true, 21], [-55.0, 13.0, 4, 6, 1, false, 22], [-55.0, -13.0, 4, 6, 2, false, 23],
		[-52.0, 26.0, 4, 4, 1, true, 24], [-52.0, -26.0, 6, 6, 1, false, 25],
		[-36.0, 47.0, 4, 6, 2, false, 26], [-36.0, -47.0, 4, 6, 1, true, 27],
		[-21.0, 49.0, 6, 6, 1, false, 28], [-21.0, -49.0, 4, 6, 2, false, 29],
		[-6.0, 48.0, 4, 6, 1, true, 30], [-6.0, -48.0, 6, 6, 2, false, 31],
		[9.0, 47.0, 4, 4, 1, false, 32], [9.0, -47.0, 4, 6, 1, false, 33],
	]
	var n_ring := 0
	for lot: Array in ring:
		var hp: Vector2 = P.call(float(lot[0]), float(lot[1]))
		var W := int(lot[2])
		var D := int(lot[3])
		if not isl.is_free(hp, maxf(W, D) * 0.62 + 1.2) or not _clear_of_features(hp, maxf(W, D) * 0.7):
			continue
		if not isl._house(hp, face_out, W, D, int(lot[4]), bool(lot[5]), int(lot[6])):
			continue
		n_ring += 1
		_mark(hp, maxf(W, D) * 0.75 + 1.0)
		# Sân sau có rào, trước cửa vài thùng.
		var back := hp - out * (D * 0.5 + 2.2)
		if isl.is_free(back, 1.0):
			isl._fence_line(back - side * (W * 0.5 + 1.0), back + side * (W * 0.5 + 1.0))
		var door := hp + out * (D * 0.5 + 1.0) + side * (W * 0.5 - 0.6)
		if isl.is_free(door, 0.6):
			small.model(Island.KIT + ("barrel" if n_ring % 2 == 0 else "crate") + ".glb", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 0.7), isl._lp(door)))
			isl._collide_cyl(isl._lp(door), 0.45, 0.9)
		if n_ring % 3 == 1:
			lamp(big, hp + out * (D * 0.5 + 2.0) - side * (W * 0.5 + 0.8))
	isl.houses_built += n_ring

	# 2. Hải đăng trên mũi đất gần cảng.
	_lighthouse_site(tc, out)

	# 3. Triền đóng tàu (một bên) và kè đá + kho hàng (bên kia).
	var slip_sign := 0.0
	for lat: float in [-31.0, -35.0, 31.0, 35.0, -27.0, 27.0]:
		if _slipway(P, sh, lat, out, side):
			slip_sign = signf(lat)
			break
	var q := -slip_sign if slip_sign != 0.0 else 1.0
	_quay(P, sh, q, out, side, face_out)

	# 4. Sạp chợ hai bên phố chính (khe giữa các nhà), quay mặt vào đường.
	var stalls := [[17.5, 12.0, 0, "fish"], [-16.5, 11.5, 3, "pots"], [17.5, -12.0, 2, "fish"], [-16.5, -11.5, 1, "veg"]]
	for st: Array in stalls:
		var sp: Vector2 = P.call(float(st[0]), float(st[1]))
		if not isl.is_free(sp, 1.9):
			continue
		var fy := atan2(-side.x * signf(float(st[1])), -side.y * signf(float(st[1])))
		stall(big, small, sp, fy, int(st[2]), str(st[3]))

	# 5. Đèn dọc cầu tàu.
	var pa := isl.shore_r - 8.0
	var pi := 0
	while pa < isl.shore_r + 23.0:
		var lp2 := out * pa + side * (2.25 if pi % 2 == 0 else -2.25)
		var inward := -side * (1.0 if pi % 2 == 0 else -1.0)
		lamp(big, lp2, Island.PIER_Y, atan2(-inward.y, inward.x))
		pa += 12.0
		pi += 1

	big.flush(isl, "TownMerged", 900.0, true)
	small.flush(isl, "TownProps", 350.0, false)
	isl._town_batch = null


func _lighthouse_site(tc: Vector2, out: Vector2) -> void:
	var best := Vector2.ZERO
	var best_dir := Vector2.ZERO
	var best_s := -1e9
	var oa := out.angle()
	for i in 90:
		var ang := TAU * i / 90.0
		var da := absf(wrapf(ang - oa, -PI, PI))
		if da < 0.3 or da > 1.7:
			continue
		var dir := Vector2.from_angle(ang)
		var rs := _shore(dir, false)
		var c := dir * (rs - 10.0)
		var h := _h(c)
		if h < 2.2 or h > 34.0 or c.distance_to(tc) < 78.0:
			continue
		var rl := _shore(dir.rotated(0.1), false)
		var rr := _shore(dir.rotated(-0.1), false)
		var prom := rs - (rl + rr) * 0.5
		var unflat := _max_h(c, 4.0) - _min_h(c, 4.0)
		if unflat > 3.5:
			continue
		if not _clear_of_features(c, 14.0):
			continue
		var s := prom * 1.2 + minf(h, 18.0) * 0.35 - unflat * 3.0 - da * 4.0
		if s > best_s:
			best_s = s
			best = c
			best_dir = dir
	if best_s < -1e8:
		return
	_lighthouse(best, best_dir)


## Hải đăng: bệ đá bát giác, thân thon sơn trắng – đỏ, ban công lan can sắt, phòng đèn kính, mái vòm đồng.
func _lighthouse(c: Vector2, dir: Vector2) -> void:
	isl.tag("lighthouse")
	var g := _min_h(c, 3.6)
	var b := GeoKit.Batch.new(Vector3(c.x, g, c.y))
	var base := Vector3(c.x, g, c.y)
	var up := Vector3.UP
	b.cyl(m_stone(), base - up * 1.6, base + up * 1.3, 4.0, 3.8, 8)
	b.cyl(m_stone(), base + up * 1.3, base + up * 1.55, 3.95, 3.95, 8)
	var H := 17.0
	var bands := 6
	for i in bands:
		var y0 := 1.5 + H * i / float(bands)
		var y1 := 1.5 + H * (i + 1) / float(bands)
		var r0 := lerpf(2.7, 1.85, float(i) / bands)
		var r1 := lerpf(2.7, 1.85, float(i + 1) / bands)
		b.cyl(m_white() if i % 2 == 0 else m_red(), base + up * y0, base + up * y1, r0, r1, 20, false)
	var top := 1.5 + H
	var yaw := atan2(-dir.x, -dir.y)
	var f := Frame.new(base, yaw)
	# Cửa (quay vào đảo) + cửa sổ nhỏ lên dần quanh thân.
	b.box(m_dark(), Vector3(1.1, 2.1, 0.3), f.xf(0, 2.6, 2.62), 0.03)
	b.box(m_stone(), Vector3(1.5, 0.25, 0.5), f.xf(0, 3.75, 2.62), 0.04)
	b.box(m_stone(), Vector3(1.6, 0.3, 1.0), f.xf(0, 1.45, 3.2), 0.05)
	for i in 4:
		var a := PI * 0.6 * i + 0.8
		var y := 5.5 + i * 3.1
		var r := lerpf(2.7, 1.85, (y - 1.5) / H) + 0.02
		var wp := Vector3(sin(a) * r, y, cos(a) * r)
		var wyaw := a
		b.box(GeoKit.flat("win_dark", Color(0.06, 0.06, 0.08), 0.3), Vector3(0.5, 0.8, 0.12), f.xf(wp.x, wp.y, wp.z, Basis(Vector3.UP, wyaw)), 0.02)
		b.box(m_stone(), Vector3(0.7, 0.1, 0.2), f.xf(wp.x * 1.03, wp.y - 0.45, wp.z * 1.03, Basis(Vector3.UP, wyaw)), 0.02)
	# Ban công
	b.cyl(m_stone(), base + up * (top - 0.1), base + up * (top + 0.25), 2.75, 2.75, 20)
	for i in 16:
		var a2 := TAU * i / 16.0
		var a3 := TAU * (i + 1) / 16.0
		var p0 := base + Vector3(cos(a2) * 2.6, top + 0.25, sin(a2) * 2.6)
		var p1 := base + Vector3(cos(a3) * 2.6, top + 0.25, sin(a3) * 2.6)
		b.cyl(m_iron(), p0, p0 + up * 1.0, 0.035, 0.035, 5, false)
		b.cyl(m_iron(), p0 + up * 1.0, p1 + up * 1.0, 0.045, 0.045, 5, false)
		b.cyl(m_iron(), p0 + up * 0.5, p1 + up * 0.5, 0.025, 0.025, 4, false)
	# Phòng đèn
	b.cyl(m_red(), base + up * (top + 0.25), base + up * (top + 0.9), 1.55, 1.55, 16)
	b.cyl(m_glass(), base + up * (top + 0.9), base + up * (top + 2.6), 1.35, 1.35, 16)
	for i in 8:
		var a4 := TAU * i / 8.0
		var mp := base + Vector3(cos(a4) * 1.38, 0, sin(a4) * 1.38)
		b.cyl(m_iron(), mp + up * (top + 0.9), mp + up * (top + 2.6), 0.05, 0.05, 4, false)
	b.cyl(m_roof_metal(), base + up * (top + 2.6), base + up * (top + 2.8), 1.75, 1.75, 16)
	b.cyl(m_roof_metal(), base + up * (top + 2.8), base + up * (top + 4.1), 1.7, 0.12, 16)
	b.cyl(m_iron(), base + up * (top + 4.0), base + up * (top + 5.0), 0.05, 0.02, 5)
	b.cyl(m_roof_metal(), base + up * (top + 4.1), base + up * (top + 4.35), 0.2, 0.0, 8)
	var mi := b.flush(isl, "Lighthouse2", 3200.0, true)
	if mi != null:
		mi.visibility_range_end_margin = 60.0
	isl._collide_cyl(base - up * 1.0, 3.9, 2.55)
	isl._collide_cyl(base + up * 1.5, 2.6, H + 0.2)
	isl._collide_cyl(base + up * (top - 0.1), 2.7, 0.35)
	# Ánh đèn (không đổ bóng) để ban đêm thấy từ xa.
	var lt := OmniLight3D.new()
	lt.name = "LighthouseLamp"
	lt.light_color = Color(1.0, 0.82, 0.5)
	lt.light_energy = 2.2
	lt.omni_range = 16.0
	lt.shadow_enabled = false
	lt.position = base + up * (top + 1.8)
	isl.add_child(lt)
	# Nhà người gác đèn ngay cạnh, nếu đất cho phép.
	var side := Vector2(-dir.y, dir.x)
	for sx: float in [1.0, -1.0]:
		var hp := c + side * (8.5 * sx) - dir * 3.0
		if isl.is_free(hp, 3.6) and isl._house(hp, atan2(-dir.x, -dir.y), 4, 4, 1, true, 44):
			_mark(hp, 4.0)
			break
	_mark(c, 6.0)
	sites.append({"kind": "lighthouse", "pos": isl.position + base + up * top, "dir": Vector3(dir.x, 0, dir.y)})


## Triền đóng tàu: dốc gỗ ra nước, trên có sườn tàu đóng dở (sống, sườn cong, vài đường ván), giàn giáo.
func _slipway(P: Callable, sh: float, lat: float, out: Vector2, side: Vector2) -> bool:
	isl.tag("slipway")
	var a_s := -1.0
	var a := 0.0
	while a < sh + 40.0:
		if _h(P.call(a, lat)) < 0.0:
			a_s = a
			break
		a += 1.0
	if a_s < 0.0:
		return false
	var a0 := a_s - 14.0
	var a1 := a_s + 8.0
	var g0 := _h(P.call(a0, lat))
	if g0 < 1.0 or g0 > 3.6:
		return false
	for t in 6:
		var pt: Vector2 = P.call(lerpf(a0, a_s, t / 5.0), lat)
		if not isl.is_free(pt, 3.2) or not _clear_of_features(pt, 4.0):
			return false
	var y0 := g0 + 0.25
	var y1 := -1.6
	var slip_y := func(aa: float) -> float: return lerpf(y0, y1, (aa - a0) / (a1 - a0))
	var b := isl._town_batch
	var dark := m_old()
	var wood := m_wood()
	var p3 := func(aa: float, ll: float, yy: float) -> Vector3:
		var q2: Vector2 = P.call(aa, ll)
		return Vector3(q2.x, yy, q2.y)
	# Ray + tà vẹt
	for sx: float in [-1.15, 1.15]:
		b.beam(dark, p3.call(a0, lat + sx, y0 - 0.15), p3.call(a1, lat + sx, y1 - 0.15), 0.32, 0.3)
	var k := a0 + 0.4
	while k < a1:
		var yk: float = slip_y.call(k)
		b.beam(dark, p3.call(k, lat - 1.9, yk - 0.38), p3.call(k, lat + 1.9, yk - 0.38), 0.24, 0.18)
		var gk := _h(P.call(k, lat))
		if gk < yk - 0.6 and int(k) % 3 == 0:
			for sx2: float in [-1.15, 1.15]:
				b.cyl(dark, p3.call(k, lat + sx2, minf(gk, yk - 1.0) - 0.5), p3.call(k, lat + sx2, yk - 0.3), 0.14, 0.13, 6)
		k += 1.05
	# Sườn tàu đóng dở: đuôi lên dốc, mũi hướng ra biển.
	var ka := a0 + 2.6
	var kb := a1 - 6.5
	var kl := kb - ka
	var f3: Vector3 = ((p3.call(kb, lat, slip_y.call(kb)) as Vector3) - (p3.call(ka, lat, slip_y.call(ka)) as Vector3)).normalized()
	var r3 := Vector3(side.x, 0, side.y)
	var u3 := f3.cross(r3).normalized()
	if u3.y < 0.0:
		u3 = -u3
	var keel_lift := 0.75
	var keel := func(t: float) -> Vector3:
		var aa := lerpf(ka, kb, t)
		return (p3.call(aa, lat, slip_y.call(aa)) as Vector3) + u3 * keel_lift
	# Kê sống tàu
	var kt := 0.0
	while kt <= 1.0:
		var kp: Vector3 = keel.call(kt)
		b.box(m_dark(), Vector3(0.7, keel_lift, 0.7), Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), kp - u3 * (keel_lift * 0.5 + 0.02)), 0.05)
		kt += 0.2
	b.beam(wood, keel.call(-0.04), keel.call(1.04), 0.36, 0.42, 0.04, u3)
	var ribs := 10
	var hh := 2.7
	var prev: Array = []
	for i in ribs:
		var t := float(i) / (ribs - 1)
		var hw := 2.5 * pow(sin(PI * (0.1 + 0.8 * t)), 0.55)
		var kp2: Vector3 = keel.call(t)
		var pts: Array = []
		for j in 9:
			var ph := -PI * 0.5 + PI * j / 8.0
			var xw := hw * sin(ph) * (1.0 + 0.08 * (1.0 - cos(ph)))
			var yw := hh * (1.0 - cos(ph)) * 0.92 + 0.2
			pts.append(kp2 + r3 * xw + u3 * yw)
		for j2 in 8:
			b.beam(m_dark(), pts[j2], pts[j2 + 1], 0.16, 0.2, 0.02, f3)
		# Đầu sườn nhô cao hơn mép mạn
		for e: int in [0, 8]:
			var pe: Vector3 = pts[e]
			b.beam(m_dark(), pe, pe + u3 * 0.5 + r3 * (0.08 * (1 if e == 8 else -1)), 0.15, 0.18, 0.02, f3)
		# Ván vỏ: phủ phần dưới, đang đóng dở ở nửa sau
		if not prev.is_empty():
			var strakes := [1, 2, 3] if i < 4 else ([2, 3] if i < 7 else [3])
			for sj: int in strakes:
				for mirror: int in [sj, 8 - sj]:
					var qa: Vector3 = prev[mirror]
					var qb: Vector3 = pts[mirror]
					var outn := ((qa + qb) * 0.5 - (keel.call(t) as Vector3)).normalized()
					b.beam(wood, qa + outn * 0.1, qb + outn * 0.1, 0.62, 0.07, 0.01, outn)
		prev = pts
	# Sống mũi cong vút + trụ lái
	var bow: Vector3 = keel.call(1.0)
	var prev_b := bow
	for j3 in 6:
		var tt := (j3 + 1) / 6.0
		var pb := bow + f3 * (sin(tt * PI * 0.5) * 1.6) + u3 * (tt * (hh + 0.9))
		b.beam(m_dark(), prev_b, pb, 0.3, 0.3, 0.03, r3)
		prev_b = pb
	var stern: Vector3 = keel.call(0.0)
	b.beam(m_dark(), stern, stern + u3 * (hh + 0.6) - f3 * 0.4, 0.3, 0.3, 0.03, r3)
	# Giàn giáo một bên + thang
	var sgn := 1.0
	var ga := 0.15
	while ga <= 0.86:
		var gp: Vector3 = (keel.call(ga) as Vector3) + r3 * (sgn * 3.3)
		var gy := isl.height_local(gp.x, gp.z)
		b.cyl(dark, Vector3(gp.x, minf(gy, gp.y) - 0.4, gp.z), Vector3(gp.x, gp.y + 2.9, gp.z), 0.09, 0.09, 6)
		ga += 0.233
	var w0: Vector3 = (keel.call(0.15) as Vector3) + r3 * (sgn * 2.95) + u3 * 1.75
	var w1: Vector3 = (keel.call(0.85) as Vector3) + r3 * (sgn * 2.95) + u3 * 1.75
	b.beam(wood, w0, w1, 0.9, 0.08, 0.01)
	b.beam(dark, w0 + r3 * (sgn * 0.4) + Vector3.UP * 1.0, w1 + r3 * (sgn * 0.4) + Vector3.UP * 1.0, 0.06, 0.08)
	# Collision: mặt dốc, khối thân tàu, sàn giàn giáo
	var ra: Vector3 = p3.call(a0, lat, y0)
	var rb: Vector3 = p3.call(a1, lat, y1)
	var rxf := GeoKit.beam_xf(ra, rb)
	_cbox(Transform3D(rxf.basis, rxf.origin - rxf.basis.y * 0.2), Vector3(3.8, 0.4, ra.distance_to(rb)))
	var hc: Vector3 = (keel.call(0.5) as Vector3) + u3 * 1.3
	_cbox(Transform3D(GeoKit.beam_xf(keel.call(0.0), keel.call(1.0), u3).basis, hc), Vector3(4.4, 2.6, kl * 1.02))
	var wxf := GeoKit.beam_xf(w0, w1)
	_cbox(Transform3D(wxf.basis, wxf.origin - Vector3(0, 0.04, 0)), Vector3(0.9, 0.08, w0.distance_to(w1)))
	# Gỗ xẻ + thùng đồ nghề cạnh triền
	var lp: Vector2 = P.call(a0 + 2.0, lat - signf(lat) * 4.8)
	if isl.is_free(lp, 1.6):
		big.model(Island.NATURE + "log_stackLarge.glb", Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)).scaled(Vector3.ONE * 3.6), isl._lp(lp)))
		isl._collide_cyl(isl._lp(lp), 1.2, 1.2)
	var pl: Vector2 = P.call(a0 + 6.5, lat - signf(lat) * 4.6)
	if isl.is_free(pl, 1.3):
		for i2 in 5:
			b.box(m_wood(), Vector3(0.3, 0.07, 4.2), Transform3D(Basis(Vector3.UP, atan2(out.x, out.y) + rng.randf_range(-0.04, 0.04)), isl._lp(pl, 0.12 + i2 * 0.075) + Vector3(side.x, 0, side.y) * (i2 * 0.05)), 0.01)
		isl._collide_box(isl._lp(pl, 0.25), Vector3(0.6, 0.5, 4.2), atan2(out.x, out.y))
	for t2 in 6:
		_mark(P.call(lerpf(a0, a_s + 2.0, t2 / 5.0), lat), 4.0)
	var mid: Vector2 = P.call((a0 + a1) * 0.5, lat)
	sites.append({"kind": "slipway", "pos": isl.position + Vector3(mid.x, _h(P.call(a0, lat)), mid.y), "dir": Vector3(out.x, 0, out.y)})
	return true


## Kè đá dọc mép nước (một đường thẳng bám theo bờ) + kho hàng lớn + cần cẩu gỗ + hàng hoá.
func _quay(P: Callable, sh: float, q: float, out: Vector2, side: Vector2, face_out: float) -> void:
	isl.tag("quay")
	var b := isl._town_batch
	var top := Island.PIER_Y + 0.05
	# Mép nước tại từng vị trí ngang; khớp một đường thẳng a = k0 + k1 * lat.
	var pts: Array = []
	var lat := 10.0
	while lat <= 42.0:
		var l := lat * q
		var a := sh - 22.0
		while a < sh + 30.0:
			if _h(P.call(a, l)) < 0.15:
				pts.append(Vector2(l, a))
				break
			a += 0.5
		lat += 2.0
	if pts.size() < 8:
		return
	var mx := 0.0
	var my := 0.0
	for v: Vector2 in pts:
		mx += v.x
		my += v.y
	mx /= pts.size()
	my /= pts.size()
	var sxy := 0.0
	var sxx := 0.0
	for v2: Vector2 in pts:
		sxy += (v2.x - mx) * (v2.y - my)
		sxx += (v2.x - mx) * (v2.x - mx)
	var k1 := clampf(sxy / maxf(sxx, 0.001), -0.6, 0.6)
	var front_at := func(l: float) -> float: return my + k1 * (l - mx) + 1.8
	# Chọn đoạn liên tục dài nhất không đụng gì.
	var run: Array = []
	var best_run: Array = []
	var l3 := 10.0
	while l3 <= 42.0:
		var lq := l3 * q
		var fa: float = front_at.call(lq)
		var ok := true
		for dd: float in [-2.5, -5.5]:
			var cp: Vector2 = P.call(fa + dd, lq)
			if not isl.is_free(cp, 1.6) or not _clear_of_features(cp, 2.0):
				ok = false
		if ok:
			run.append(lq)
			if run.size() > best_run.size():
				best_run = run.duplicate()
		else:
			run = []
		l3 += 2.0
	if best_run.size() < 6:
		return
	var l_a: float = best_run[0]
	var l_b: float = best_run[best_run.size() - 1]
	var dir_l := (side * (l_b - l_a) + out * (float(front_at.call(l_b)) - float(front_at.call(l_a)))).normalized()
	var yaw := atan2(dir_l.x, dir_l.y)
	var nrm := Vector2(dir_l.y, -dir_l.x)
	if nrm.dot(out) < 0.0:
		nrm = -nrm
	var fa_a: float = front_at.call(l_a)
	var fa_b: float = front_at.call(l_b)
	var e0: Vector2 = P.call(fa_a, l_a)
	var e1: Vector2 = P.call(fa_b, l_b)
	var length := e0.distance_to(e1) + 2.0
	var depth := 7.0
	var cmid := (e0 + e1) * 0.5 - nrm * (depth * 0.5)
	var bs := Basis(Vector3.UP, yaw)
	# Thân kè: các khối 4 m nối liền (đá vát cạnh), đỉnh lát đá, mép có đá viền.
	var nseg := int(ceil(length / 4.0))
	var seg_len := length / nseg
	for i in nseg:
		var cc := cmid + dir_l * ((i + 0.5) * seg_len - length * 0.5)
		var xf := Transform3D(bs, Vector3(cc.x, (top - 3.2) * 0.5, cc.y))
		b.box(m_stone(), Vector3(depth, top + 3.2, seg_len + 0.02), xf, 0.06)
		var ec := cc + nrm * (depth * 0.5 - 0.35)
		b.box(m_stone(), Vector3(0.8, 0.28, seg_len - 0.04), Transform3D(bs, Vector3(ec.x, top + 0.08, ec.y)), 0.07)
		if i % 2 == 1:
			var bp := cc + nrm * (depth * 0.5 - 0.75)
			b.cyl(m_iron(), Vector3(bp.x, top + 0.2, bp.y), Vector3(bp.x, top + 0.75, bp.y), 0.16, 0.12, 10)
			b.cyl(m_iron(), Vector3(bp.x, top + 0.75, bp.y), Vector3(bp.x, top + 0.85, bp.y), 0.2, 0.2, 10)
			isl._collide_cyl(Vector3(bp.x, top, bp.y), 0.2, 0.8)
		_mark(cc, 3.6)
	_cbox(Transform3D(bs, Vector3(cmid.x, (top - 3.2) * 0.5, cmid.y)), Vector3(depth, top + 3.2, length))
	# Bậc đá xuống nước ở đầu kè
	var s0 := e0 + dir_l * 1.4
	for i in 5:
		var sp := s0 + nrm * (0.3 + i * 0.45)
		b.box(m_stone(), Vector3(1.4, 0.3, 0.5), Transform3D(Basis(Vector3.UP, atan2(nrm.x, nrm.y)), Vector3(sp.x, top - 0.3 - i * 0.32, sp.y)), 0.05)
	# Kho hàng phía sau kè, mặt tiền nhìn ra kè
	var face := atan2(nrm.x, nrm.y)
	var houses_done := 0
	for wh: Array in [[0.5, 8, 8, 41], [0.15, 6, 8, 42], [0.85, 4, 6, 43]]:
		var W := int(wh[1])
		var D := int(wh[2])
		var hp := e0.lerp(e1, float(wh[0])) - nrm * (depth + 1.6 + D * 0.5)
		if not isl.is_free(hp, maxf(W, D) * 0.6 + 0.6) or not _clear_of_features(hp, maxf(W, D) * 0.6):
			continue
		if isl._house(hp, face, W, D, 1, true, int(wh[3])):
			houses_done += 1
			_mark(hp, maxf(W, D) * 0.75)
			var cg := hp + nrm * (D * 0.5 + 2.6) + dir_l * (W * 0.5 - 1.2)
			if isl.is_free(cg, 1.6):
				cargo(small, cg, face + PI * 0.5, 4 + houses_done, top)
	isl.houses_built += houses_done
	# Cần cẩu gỗ trên kè: cột, giằng, cần vươn ra nước, dây + kiện hàng treo.
	var cp2 := e0.lerp(e1, 0.72) - nrm * 1.6
	var cb := Vector3(cp2.x, top, cp2.y)
	var o3 := Vector3(nrm.x, 0, nrm.y)
	var s3 := Vector3(dir_l.x, 0, dir_l.y)
	b.box(m_dark(), Vector3(1.4, 0.3, 1.4), Transform3D(bs, cb + Vector3(0, 0.15, 0)), 0.04)
	b.cyl(m_old(), cb, cb + Vector3(0, 6.2, 0), 0.24, 0.2, 10)
	for e: Vector3 in [o3, -o3, s3, -s3]:
		b.beam(m_old(), cb + e * 1.0 + Vector3(0, 0.25, 0), cb + Vector3(0, 2.2, 0), 0.14, 0.14)
	var tip := cb + o3 * 5.2 + Vector3(0, 5.4, 0)
	b.beam(m_old(), cb + Vector3(0, 1.8, 0), tip, 0.2, 0.22)
	b.beam(m_rope(), cb + Vector3(0, 6.1, 0), tip, 0.05, 0.05, 0.0)
	var hang := tip - Vector3(0, 3.0, 0)
	b.cyl(m_rope(), tip, hang + Vector3(0, 0.5, 0), 0.03, 0.03, 4, false)
	small.model(Island.KIT + "crate.glb", Transform3D(Basis(Vector3.UP, 0.3).scaled(Vector3.ONE * 0.8), hang - Vector3(0, 0.15, 0)))
	isl._collide_cyl(cb, 0.3, 6.2)
	# Hàng chờ bốc dỡ trên kè
	cargo(small, e0.lerp(e1, 0.32) - nrm * 2.6, yaw, 5, top + 0.02)
	sites.append({"kind": "quay", "pos": isl.position + cb, "dir": o3})


# ---------- Đảo hoang ----------

func _wild() -> void:
	var big_isl := isl.radius >= 200.0
	var hamlet := big_isl or rng.randf() < 0.6
	var ruin := big_isl or not hamlet
	if hamlet:
		_hamlet()
	if ruin:
		_ruin()


func _hamlet() -> void:
	var best_s := -1e9
	var best := Vector2.ZERO
	var best_dir := Vector2.ZERO
	var off := rng.randf() * TAU
	for i in 64:
		var dir := Vector2.from_angle(off + TAU * i / 64.0)
		var rs := _shore(dir, false)
		var c := dir * (rs - 11.0)
		var h := _h(c)
		if h < 1.0 or h > 4.8:
			continue
		var tang := Vector2(-dir.y, dir.x)
		var ok := true
		var spread := 0.0
		for k: float in [-12.0, 0.0, 12.0]:
			var q := c + tang * k
			var hq := _h(q)
			if hq < 0.6 or hq > 6.0:
				ok = false
			spread = maxf(spread, _max_h(q, 3.0) - _min_h(q, 3.0))
			if not _clear_of_features(q, 22.0):
				ok = false
		if not ok:
			continue
		# Bãi thoải ra nước cho cầu gỗ / xuồng.
		var hw := _h(dir * (rs + 8.0))
		var s := -spread * 2.0 - absf(h - 2.2) - maxf(hw + 0.8, 0.0) * 2.0 + rng.randf() * 0.6
		if s > best_s:
			best_s = s
			best = c
			best_dir = dir
	if best_s < -1e8:
		return
	var b := GeoKit.Batch.new(Vector3(best.x, _h(best), best.y))
	small = GeoKit.Batch.new(b.origin)
	var dir2 := best_dir
	var tang2 := Vector2(-dir2.y, dir2.x)
	var face := atan2(dir2.x, dir2.y)
	var n_huts := 2 + rng.randi() % 3
	var offs := [0.0, 11.5, -11.5, 23.0]
	var huts := 0
	for k in n_huts:
		var q := best + tang2 * float(offs[k])
		var dq := q.normalized()
		var rq := _shore(dq, false)
		var hc := dq * (rq - rng.randf_range(10.0, 13.5))
		var hh := _h(hc)
		if hh < 0.7 or hh > 5.5 or not isl.is_free(hc, 4.0) or not _clear_of_features(hc, 6.0):
			continue
		_stilt_hut(b, hc, atan2(dq.x, dq.y) + rng.randf_range(-0.15, 0.15))
		huts += 1
		_mark(hc, 5.0)
	if huts == 0:
		return
	isl._blocked.append([best, 16.0])
	isl._blocked.append([best + dir2 * 8.0, 14.0])
	# Cầu gỗ nhỏ ra nước
	var j0 := best + tang2 * 5.5
	var jd := j0.normalized()
	var deck_y := 1.25
	var ja := j0
	for t in 40:
		if _h(ja) <= deck_y - 0.08:
			break
		ja += jd * 0.5
	var jl := 0.0
	var jb := ja
	while jl < 16.0 and _h(jb) > -2.0:
		jb += jd
		jl += 1.0
	jl = clampf(jl + 3.0, 9.0, 16.0)
	if isl.is_free(ja + jd * 3.0, 1.5):
		pier(b, ja, jd, jl, 2.2, deck_y, 3.0)
		_mark(ja + jd * 4.0, 2.5)
		# Xuồng buộc cạnh cầu
		var bp := ja + jd * (jl - 2.5) + Vector2(-jd.y, jd.x) * 2.4
		small.model(Island.KIT + "boat-row-small.glb", Transform3D(Basis(Vector3.UP, atan2(jd.x, jd.y) + PI * 0.5).scaled(Vector3.ONE * 1.5), Vector3(bp.x, -0.35, bp.y)))
	# Xuồng kéo lên bãi, mái chèo
	for k2 in 2:
		var bq := best + tang2 * (-6.0 - k2 * 4.5)
		var bd := bq.normalized()
		var p := bq
		for t2 in 40:
			if _h(p) < 0.45:
				break
			p += bd * 0.5
		var hb := _h(p)
		if hb < -0.3 or not isl.is_free(p, 1.6):
			continue
		var yawb := atan2(bd.x, bd.y) + rng.randf_range(-0.5, 0.5) + PI * 0.5
		var bs := Basis(Vector3.UP, yawb) * Basis(Vector3.BACK, rng.randf_range(0.06, 0.16))
		small.model(Island.KIT + ("boat-row-small" if k2 == 0 else "boat-row-large") + ".glb", Transform3D(bs.scaled(Vector3.ONE * 1.55), Vector3(p.x, hb - 0.12, p.y)))
		small.model(Island.KIT + "tool-paddle.glb", Transform3D((Basis(Vector3.UP, yawb + 0.4) * Basis(Vector3.RIGHT, PI * 0.5)).scaled(Vector3.ONE * 1.1), Vector3(p.x, hb + 0.06, p.y) + Vector3(tang2.x, 0, tang2.y) * 2.0))
		isl._collide_box(Vector3(p.x, hb + 0.4, p.y), Vector3(2.2, 0.8, 3.6), yawb)
		_mark(p, 2.2)
	# Giàn phơi cá
	for k3 in 2:
		var rp := best - dir2 * (3.0 + k3 * 0.5) + tang2 * (k3 * 7.0 - 3.5)
		if isl.is_free(rp, 2.2):
			_rack(b, rp, face + PI * 0.5 + rng.randf_range(-0.3, 0.3))
			_mark(rp, 2.4)
	# Bếp lửa giữa xóm + khúc gỗ ngồi
	var fp := best - dir2 * 6.5
	if isl.is_free(fp, 2.4) and _h(fp) > 1.0:
		small.model(Island.SURVIVAL + "campfire-pit.glb", Transform3D(Basis().scaled(Vector3.ONE * 5.0), isl._lp(fp)))
		for k4 in 3:
			var a4 := k4 * 2.1 + 0.4
			var lq := fp + Vector2(cos(a4), sin(a4)) * 2.3
			b.model(Island.NATURE + "log.glb", Transform3D(Basis(Vector3.UP, -a4).scaled(Vector3.ONE * 4.0), isl._lp(lq, -0.05)))
		_mark(fp, 3.0)
	# Lưới phơi trên cọc
	var np := best + tang2 * 15.0 - dir2 * 1.0
	if isl.is_free(np, 2.0):
		_net(b, np, face + PI * 0.5)
		_mark(np, 2.2)
	var cq := best - dir2 * 2.0 - tang2 * 4.0
	if isl.is_free(cq, 2.0) and _h(cq) > 0.8:
		cargo(small, cq, face, 3)
	b.flush(isl, "Hamlet", 900.0, true)
	small.flush(isl, "HamletProps", 350.0, false)
	sites.append({"kind": "hamlet", "pos": isl.position + Vector3(best.x, _h(best), best.y), "dir": Vector3(dir2.x, 0, dir2.y)})


## Nhà sàn chài: cọc tròn, sàn ván, vách ván có cửa / cửa sổ, hiên trước có lan can, mái tranh dốc, thang.
## Mặt trước (+Z cục bộ) nhìn ra biển.
func _stilt_hut(b: GeoKit.Batch, c: Vector2, yaw: float) -> void:
	isl.tag("stilt_hut")
	var hi := -99.0
	var f0 := Frame.new(Vector3(c.x, 0, c.y), yaw)
	for x: float in [-2.2, 0.0, 2.2]:
		for z: float in [-2.0, 0.0, 2.0, 3.4]:
			var p := f0.p(x, 0, z)
			hi = maxf(hi, isl.height_local(p.x, p.z))
	var fy := maxf(hi + 1.0, 2.1)
	var f := Frame.new(Vector3(c.x, 0, c.y), yaw)
	var dark := m_old()
	var wood := m_wood()
	var W := 4.4
	var D := 4.0
	var porch := 1.5
	# Cọc
	for x2: float in [-2.05, 0.0, 2.05]:
		for z2: float in [-1.85, 0.0, 1.85, 1.85 + porch - 0.1]:
			var p2 := f.p(x2, 0, z2)
			var gy := isl.height_local(p2.x, p2.z)
			b.cyl(dark, Vector3(p2.x, gy - 0.5, p2.z), Vector3(p2.x, fy - 0.08, p2.z), 0.12, 0.11, 7)
	# Giằng chéo dưới sàn
	for z3: float in [-1.85, 1.85]:
		var pa := f.p(-2.05, 0, z3)
		var pb := f.p(2.05, 0, z3)
		b.beam(dark, Vector3(pa.x, fy - 0.25, pa.z), Vector3(pb.x, maxf(isl.height_local(pb.x, pb.z) + 0.3, fy - 1.6), pb.z), 0.08, 0.12)
	# Dầm + ván sàn
	for z4: float in [-1.85, 0.0, 1.85, 1.85 + porch - 0.1]:
		b.box(dark, Vector3(W + 0.2, 0.18, 0.16), f.xf(0, fy - 0.16, z4), 0.02)
	var zz := -D * 0.5
	while zz < D * 0.5 + porch - 0.05:
		b.box(wood, Vector3(W, 0.06, 0.27), f.xf(0, fy - 0.03 + rng.randf_range(-0.01, 0.01), zz + 0.15, Basis(Vector3.UP, rng.randf_range(-0.01, 0.01))), 0.012)
		zz += 0.3
	_cbox(f.xf(0, fy - 0.15, porch * 0.5), Vector3(W, 0.3, D + porch))
	# Vách: sau, hai bên (có cửa sổ), trước (có cửa)
	var wh := 2.25
	var wall_m := m_dark()
	wall(b, f, wall_m, Vector2(-W * 0.5 + 0.05, -D * 0.5 + 0.05), Vector2(W * 0.5 - 0.05, -D * 0.5 + 0.05), fy, wh, 0.08, [])
	wall(b, f, wall_m, Vector2(-W * 0.5 + 0.05, D * 0.5 - 0.05), Vector2(-W * 0.5 + 0.05, -D * 0.5 + 0.05), fy, wh, 0.08, [0.5, 0.8, 0.9, 1.6])
	wall(b, f, wall_m, Vector2(W * 0.5 - 0.05, -D * 0.5 + 0.05), Vector2(W * 0.5 - 0.05, D * 0.5 - 0.05), fy, wh, 0.08, [0.5, 0.8, 0.9, 1.6])
	wall(b, f, wall_m, Vector2(W * 0.5 - 0.05, D * 0.5 - 0.05), Vector2(-W * 0.5 + 0.05, D * 0.5 - 0.05), fy, wh, 0.08, [0.62, 0.9, 0.0, 1.9])
	# Lòng nhà tối (nhìn qua cửa không thấy xuyên)
	b.box(Island._mat(Color(0.05, 0.04, 0.04), 1.0), Vector3(W - 0.4, wh - 0.1, D - 0.4), f.xf(0, fy + wh * 0.5, 0), 0.0)
	_cbox(f.xf(0, fy + wh * 0.5, 0), Vector3(W - 0.3, wh, D - 0.3))
	# Cột góc + xà đầu tường
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(dark, Vector3(0.16, wh + 0.1, 0.16), f.xf(sx * W * 0.5, fy + wh * 0.5, sz * D * 0.5), 0.025)
	for sz2: float in [-1.0, 1.0]:
		b.box(dark, Vector3(W + 0.3, 0.14, 0.18), f.xf(0, fy + wh + 0.05, sz2 * D * 0.5), 0.025)
	# Lan can hiên
	for sx3: float in [-1.0, 1.0]:
		var zf := D * 0.5 + porch - 0.12
		b.box(dark, Vector3(0.1, 0.95, 0.1), f.xf(sx3 * (W * 0.5 - 0.06), fy + 0.47, zf), 0.015)
		b.box(dark, Vector3(0.07, 0.07, porch), f.xf(sx3 * (W * 0.5 - 0.06), fy + 0.9, D * 0.5 + porch * 0.5), 0.01)
		b.box(dark, Vector3(1.4, 0.07, 0.07), f.xf(sx3 * (W * 0.5 - 0.75), fy + 0.9, zf), 0.01)
		_cbox(f.xf(sx3 * (W * 0.5 - 0.06), fy + 0.5, D * 0.5 + porch * 0.5), Vector3(0.1, 1.0, porch))
	# Cột hiên đỡ mái
	for sx4: float in [-1.0, 1.0]:
		b.box(dark, Vector3(0.12, wh + 0.5, 0.12), f.xf(sx4 * (W * 0.5 - 0.06), fy + (wh + 0.5) * 0.5, D * 0.5 + porch - 0.12), 0.02)
	# Mái tranh: dốc hai mái dọc trục X, mái trước kéo dài che hiên. Lớp tranh xếp chồng.
	var ridge := fy + wh + 1.5
	var thatch := m_thatch()
	for sz5: float in [-1.0, 1.0]:
		var eave_z := sz5 * (D * 0.5 + (porch + 0.35 if sz5 > 0.0 else 0.6))
		var eave_y := fy + wh - (0.35 if sz5 < 0.0 else 0.15)
		var top_p := f.p(0, ridge, 0)
		var eave_p := f.p(0, eave_y, eave_z)
		var slope_len := top_p.distance_to(eave_p)
		for layer in 4:
			var t0 := layer / 4.0
			var t1 := t0 + 0.32
			var pa2 := top_p.lerp(eave_p, t0)
			var pb2 := top_p.lerp(eave_p, minf(t1, 1.0))
			var thick := 0.16 + layer * 0.02
			var xf := GeoKit.beam_xf(pa2, pb2)
			var nrm := xf.basis.y
			if nrm.y < 0.0:
				nrm = -nrm
			b.box(thatch, Vector3(W + 1.0, thick, pa2.distance_to(pb2)), Transform3D(xf.basis, xf.origin + nrm * (layer * 0.035)), 0.05)
		var cx := GeoKit.beam_xf(top_p, eave_p)
		_cbox(Transform3D(cx.basis, cx.origin), Vector3(W + 1.0, 0.25, slope_len))
	b.beam(thatch, f.p(-W * 0.5 - 0.55, ridge + 0.1, 0), f.p(W * 0.5 + 0.55, ridge + 0.1, 0), 0.4, 0.3, 0.1)
	# Đầu hồi: ván chồng tam giác
	for sx5: float in [-1.0, 1.0]:
		for r in 4:
			var t := (r + 0.5) / 4.0
			var hgt := (ridge - fy - wh) / 4.0
			var wdt := D * (1.0 - t) + 0.1
			b.box(wall_m, Vector3(0.07, hgt, wdt), f.xf(sx5 * (W * 0.5 - 0.05), fy + wh + hgt * (r + 0.5), -0.05), 0.0)
	# Thang lên hiên
	var drop := fy - isl.height_local(f.p(0, 0, D * 0.5 + porch + 1.3).x, f.p(0, 0, D * 0.5 + porch + 1.3).z)
	if drop > 0.35:
		var run := clampf(drop * 0.95, 0.8, 3.0)
		var z0 := D * 0.5 + porch
		var gp := f.p(0.0, 0, z0 + run)
		var gy2 := isl.height_local(gp.x, gp.z)
		var steps := maxi(2, int(drop / 0.28))
		for sx6: float in [-0.55, 0.55]:
			b.beam(dark, f.p(sx6, fy - 0.05, z0 - 0.05), Vector3(f.p(sx6, 0, z0 + run).x, gy2 - 0.05, f.p(sx6, 0, z0 + run).z), 0.07, 0.2)
		for i in steps:
			var t3 := (i + 0.5) / steps
			b.box(wood, Vector3(1.0, 0.05, 0.26), f.xf(0.0, lerpf(fy - 0.02, gy2, t3), z0 + run * t3), 0.01)
		var ra := f.p(0.0, fy - 0.12, z0 - 0.15)
		var rb := Vector3(gp.x, gy2 - 0.12, gp.z)
		var rx := GeoKit.beam_xf(ra, rb)
		_cbox(rx, Vector3(1.1, 0.24, ra.distance_to(rb)))
	# Đồ trên hiên
	small.model(Island.KIT + "barrel.glb", Transform3D(f.bs.scaled(Vector3.ONE * 0.55), f.p(-1.6, fy, D * 0.5 + 0.6)))
	small.model(Island.SURVIVAL + "bucket.glb", Transform3D(f.bs.scaled(Vector3.ONE * 3.5), f.p(1.7, fy, D * 0.5 + 0.9)))


## Giàn phơi cá: hai chân chữ A, sào ngang, cá treo đầu chúc xuống.
func _rack(b: GeoKit.Batch, c: Vector2, yaw: float) -> void:
	isl.tag("rack")
	var f := Frame.new(Vector3(c.x, 0, c.y), yaw)
	var dark := m_old()
	var tops: Array = []
	for sx: float in [-1.7, 1.7]:
		var apex := f.p(sx, 0, 0)
		var ay := isl.height_local(apex.x, apex.z) + 2.1
		var l := f.p(sx, 0, -0.75)
		var r := f.p(sx, 0, 0.75)
		b.beam(dark, Vector3(l.x, isl.height_local(l.x, l.z) - 0.2, l.z), Vector3(apex.x, ay + 0.15, apex.z), 0.09, 0.09)
		b.beam(dark, Vector3(r.x, isl.height_local(r.x, r.z) - 0.2, r.z), Vector3(apex.x, ay + 0.15, apex.z), 0.09, 0.09)
		tops.append(Vector3(apex.x, ay, apex.z))
	var t0: Vector3 = tops[0]
	var t1: Vector3 = tops[1]
	b.cyl(dark, t0 - (t1 - t0) * 0.06, t1 + (t1 - t0) * 0.06, 0.05, 0.05, 6)
	var lo0 := t0 - Vector3(0, 0.75, 0)
	var lo1 := t1 - Vector3(0, 0.75, 0)
	b.cyl(dark, lo0, lo1, 0.04, 0.04, 6)
	for row: Array in [[t0, t1], [lo0, lo1]]:
		var a: Vector3 = row[0]
		var bb: Vector3 = row[1]
		for i in 9:
			var p := a.lerp(bb, (i + 0.6) / 9.6)
			var fb := Basis(Vector3.UP, yaw + rng.randf_range(-0.3, 0.3)) * Basis(Vector3.BACK, -PI * 0.5 + rng.randf_range(-0.12, 0.12))
			small.model(Island.SURVIVAL + "fish.glb", Transform3D(fb.scaled(Vector3.ONE * 2.6), p - Vector3(0, 0.06, 0)))
	isl._collide_box(f.p(0, isl.height_local(c.x, c.y) + 1.0, 0), Vector3(3.6, 2.0, 0.4), yaw)


## Lưới đánh cá phơi giữa hai cọc.
func _net(b: GeoKit.Batch, c: Vector2, yaw: float) -> void:
	isl.tag("net")
	var f := Frame.new(Vector3(c.x, isl.height_local(c.x, c.y), c.y), yaw)
	var dark := m_old()
	for sx: float in [-1.6, 1.6]:
		b.cyl(dark, f.p(sx, -0.4, 0), f.p(sx, 2.3, 0), 0.07, 0.06, 6)
	var net := GeoKit.flat("net", Color(0.30, 0.27, 0.22), 0.95, 0.0, 0.0, true)
	for i in 9:
		var x := -1.55 + i * 0.3875
		var sag := 0.25 * (1.0 - pow((x / 1.55), 2.0))
		b.beam(net, f.p(x, 2.15 - sag, 0.0), f.p(x, 0.6, 0.06), 0.02, 0.02, 0.0)
	for j in 6:
		var y := 0.6 + j * 0.3
		var prev := f.p(-1.55, y, 0.0)
		for i2 in 6:
			var x2 := -1.55 + (i2 + 1) * 0.5167
			var sag2 := 0.25 * (1.0 - pow((x2 / 1.55), 2.0)) * (y - 0.6) / 1.55
			var cur := f.p(x2, y - sag2, 0.03)
			b.beam(net, prev, cur, 0.02, 0.02, 0.0)
			prev = cur
	b.cyl(m_rope(), f.p(-1.6, 2.15, 0), f.p(1.6, 2.15, 0), 0.025, 0.025, 4)
	isl._collide_box(f.p(0, 1.1, 0), Vector3(3.4, 2.2, 0.25), yaw)


func _ruin() -> void:
	var best_s := -1e9
	var best := Vector2.ZERO
	var best_dir := Vector2.ZERO
	var off := rng.randf() * TAU
	for i in 80:
		var dir := Vector2.from_angle(off + TAU * i / 80.0)
		var rs := _shore(dir, false)
		for fr: float in [0.62, 0.72, 0.82]:
			var c := dir * (rs * fr)
			var h := _h(c)
			if h < 5.0 or h > 30.0:
				continue
			var spread := _max_h(c, 4.0) - _min_h(c, 4.0)
			if spread > 3.0:
				continue
			if not _clear_of_features(c, 26.0):
				continue
			var s := minf(h, 22.0) * 0.4 - spread * 2.0 + rng.randf() * 1.5
			if s > best_s:
				best_s = s
				best = c
				best_dir = dir
	if best_s < -1e8:
		return
	var b := GeoKit.Batch.new(Vector3(best.x, _h(best), best.y))
	small = GeoKit.Batch.new(b.origin)
	_ruin_tower(b, best, best_dir)
	var tang := Vector2(-best_dir.y, best_dir.x)
	for sx: float in [-1.0, 1.0]:
		var a := best + tang * (4.2 * sx)
		var wdir := (tang * sx + best_dir * rng.randf_range(-0.5, 0.2)).normalized()
		var L := rng.randf_range(11.0, 19.0)
		_old_wall(b, a, a + wdir * L)
	b.flush(isl, "Ruin", 1000.0, true)
	small.flush(isl, "RuinRubble", 300.0, false)
	sites.append({"kind": "ruin", "pos": isl.position + Vector3(best.x, _h(best), best.y), "dir": Vector3(best_dir.x, 0, best_dir.y)})


## Tháp canh đá đổ nát: vòng tường đá cao thấp lởm chởm, một phía sập, lỗ châu mai, gờ đá, gạch vụn.
func _ruin_tower(b: GeoKit.Batch, c: Vector2, dir: Vector2) -> void:
	isl.tag("ruin_tower")
	var g := _min_h(c, 3.4) - 0.3
	var R := 3.1
	var n := 18
	var door_a := atan2(-dir.y, -dir.x)
	var fall_a := door_a + PI + rng.randf_range(-0.6, 0.6)
	var st := m_ruin()
	var hs: Array = []
	for i in n:
		var a := TAU * i / n
		var dfall := absf(wrapf(a - fall_a, -PI, PI))
		var hgt := rng.randf_range(5.5, 8.0)
		if dfall < 0.9:
			hgt = lerpf(0.8, 3.5, dfall / 0.9) + rng.randf_range(-0.3, 0.6)
		hs.append(hgt)
	for i in n:
		var a := TAU * (i + 0.5) / n
		var hgt: float = (float(hs[i]) * 2.0 + float(hs[(i + 1) % n]) + float(hs[(i - 1 + n) % n])) / 4.0
		var dd := absf(wrapf(a - door_a, -PI, PI))
		var dv := Vector2(cos(a), sin(a))
		var p := c + dv * R
		var yaw := atan2(dv.x, dv.y)
		var chord := 2.0 * R * sin(PI / n) + 0.12
		var bs := Basis(Vector3.UP, yaw)
		if dd < PI / n * 0.9:
			# Ô cửa vòm: chỉ còn phần trên cửa + ngưỡng
			b.box(st, Vector3(chord, hgt - 2.4, 0.85), Transform3D(bs, Vector3(p.x, g + 2.4 + (hgt - 2.4) * 0.5, p.y)), 0.06)
			b.box(st, Vector3(chord + 0.3, 0.3, 1.0), Transform3D(bs, Vector3(p.x, g + 0.15, p.y)), 0.05)
			_cbox(Transform3D(bs, Vector3(p.x, g + 2.4 + (hgt - 2.4) * 0.5, p.y)), Vector3(chord, hgt - 2.4, 0.85))
			continue
		# Thân tường xếp 2–3 lớp đá, lớp trên lệch nhẹ cho ra vẻ đổ vỡ.
		var y := g
		var layer := 0
		while y < g + hgt - 0.05:
			var lh := minf(rng.randf_range(1.2, 2.4), g + hgt - y)
			var jit := Basis(Vector3.UP, yaw + rng.randf_range(-0.03, 0.03) * layer)
			var shrink := 1.0 - layer * 0.04
			b.box(st, Vector3(chord * shrink, lh, 0.85 * shrink), Transform3D(jit, Vector3(p.x, y + lh * 0.5, p.y) + Vector3(dv.x, 0, dv.y) * rng.randf_range(-0.04, 0.04) * layer), 0.07)
			y += lh
			layer += 1
		_cbox(Transform3D(bs, Vector3(p.x, g + hgt * 0.5, p.y)), Vector3(chord, hgt, 0.85))
		if hgt > 4.0 and i % 3 == 1:
			b.box(GeoKit.flat("win_dark", Color(0.06, 0.06, 0.08), 0.3), Vector3(0.22, 0.9, 0.9), Transform3D(bs, Vector3(p.x, g + hgt - 1.6, p.y)), 0.0)
		if hgt > 3.0:
			b.box(st, Vector3(chord + 0.06, 0.22, 0.25), Transform3D(bs, Vector3(p.x, g + 2.6, p.y) + Vector3(dv.x, 0, dv.y) * 0.5), 0.04)
	# Gạch vụn đổ ra phía sập
	var fdir := Vector2(cos(fall_a), sin(fall_a))
	for i2 in 16:
		var d := rng.randf_range(R + 0.3, R + 6.5)
		var q := c + fdir.rotated(rng.randf_range(-0.7, 0.7)) * d
		var sz := Vector3(rng.randf_range(0.45, 1.0), rng.randf_range(0.3, 0.6), rng.randf_range(0.4, 0.9))
		var rb := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4)) * Basis(Vector3.BACK, rng.randf_range(-0.4, 0.4))
		small.box(st, sz, Transform3D(rb, isl._lp(q, sz.y * 0.15)), 0.08)
	for i3 in 5:
		var q2 := c + fdir.rotated(rng.randf_range(-1.0, 1.0)) * rng.randf_range(R + 1.0, R + 5.0)
		var s := rng.randf_range(0.5, 0.9)
		b.mesh(GeoKit.rock_mesh(i3 % 6), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), isl._lp(q2, -0.1)), m_rock())
	# Dầm gỗ mục đổ chéo trong lòng tháp
	b.beam(m_old(), Vector3(c.x, g + 0.3, c.y) + Vector3(fdir.x, 0, fdir.y) * 2.2, Vector3(c.x, g + 2.8, c.y) - Vector3(fdir.x, 0, fdir.y) * 2.4, 0.25, 0.25, 0.03)
	_mark(c, R + 2.0)


## Tường đá cũ chạy theo địa hình, cao thấp, có chỗ đổ.
func _old_wall(b: GeoKit.Batch, a: Vector2, z: Vector2) -> void:
	isl.tag("old_wall")
	var L := a.distance_to(z)
	var d := (z - a) / L
	var yaw := atan2(d.x, d.y)
	var st := m_ruin()
	var t := 0.0
	var phase := rng.randf() * 10.0
	while t < L:
		var seg := rng.randf_range(1.4, 2.2)
		var mid := a + d * (t + seg * 0.5)
		if not isl.is_free(mid, 0.5) or not _far_from_camps(mid, 4.0):
			t += seg
			continue
		var gy := _h(mid)
		if gy < 1.2:
			break
		var hgt := 0.5 + 1.6 * (0.5 + 0.5 * sin(t * 0.45 + phase)) * rng.randf_range(0.7, 1.0)
		if rng.randf() < 0.12:
			t += seg
			continue
		var bs := Basis(Vector3.UP, yaw + rng.randf_range(-0.04, 0.04))
		b.box(st, Vector3(0.9, hgt + 0.4, seg + 0.04), Transform3D(bs, Vector3(mid.x, gy - 0.4 + (hgt + 0.4) * 0.5, mid.y)), 0.08)
		if rng.randf() < 0.6:
			b.box(st, Vector3(0.75, 0.3, seg * rng.randf_range(0.5, 0.9)), Transform3D(bs * Basis(Vector3.BACK, rng.randf_range(-0.08, 0.08)), Vector3(mid.x, gy + hgt + 0.14, mid.y)), 0.08)
		if hgt > 0.4:
			_cbox(Transform3D(bs, Vector3(mid.x, gy + hgt * 0.5, mid.y)), Vector3(0.9, hgt, seg))
		if rng.randf() < 0.3:
			var q := mid + Vector2(-d.y, d.x) * rng.randf_range(0.9, 1.6) * (1.0 if rng.randf() < 0.5 else -1.0)
			var sz := Vector3(rng.randf_range(0.4, 0.7), 0.35, rng.randf_range(0.4, 0.7))
			small.box(st, sz, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)), isl._lp(q, 0.05)), 0.07)
		isl.built_spots.append([mid, 1.6])
		t += seg
