class_name SmallIsles
extends RefCounted
## AS2 (30/12): đảo nhỏ lấp vùng biển trống, mỗi đảo một nét riêng nhớ được: trạm đèn có nhà người gác, nhà cách ly
## bỏ hoang, mỏ đá phiến có cần cẩu gỗ, xóm người sống trong vỏ tàu mắc cạn, tháp canh gãy bên vách biển, xóm hun khói cá.
## world.gd nối DEFS vào CUỐI world.islands (sau đảo lớn): save lưu last_port là số thứ tự. Thêm đảo mới thì thêm cuối DEFS.
## Chỗ đặt, người, đồ nhặt, biển tên đi chung đường với IsleSites (loại "small") và Waysides.
## Toạ độ trong các hàm dựng: gốc = tâm sân, +Z = cổng vào. Khoá riêng của đảo: camp / tower = có trại hải tặc, tháp gỗ không;
## quiet = không thêm xóm chài, phế tích chung; trees / palms = hệ số mật độ cây; pine = cây lá kim xứ lạnh.

const DEFS := [
	{"id": "den_khuya", "name": "Đảo Đèn Khuya", "x": 6200.0, "z": -10700.0, "r": 200.0, "h": 34.0, "seed": 701, "aspect": 1.7,  # no-tr
		"camp": false, "tower": false, "quiet": true, "trees": 0.35, "palms": 0.0, "pine": true, "chests": 1, "chest_mult": 1.5},
	{"id": "co_vang", "name": "Đảo Cờ Vàng", "x": 17200.0, "z": 9700.0, "r": 210.0, "h": 20.0, "seed": 709, "aspect": 1.2,  # no-tr
		"camp": false, "quiet": true, "trees": 0.7, "palms": 1.0, "chests": 1, "chest_mult": 1.9},
	{"id": "da_phien", "name": "Đảo Đá Phiến", "x": 13200.0, "z": -7000.0, "r": 240.0, "h": 62.0, "seed": 719, "aspect": 1.4,  # no-tr
		"camp": false, "quiet": true, "trees": 0.6, "palms": 0.0, "pine": true, "chests": 1, "chest_mult": 1.8},
	{"id": "mac_can", "name": "Đảo Mắc Cạn", "x": 12600.0, "z": 4300.0, "r": 180.0, "h": 13.0, "seed": 727, "aspect": 2.2,  # no-tr
		"camp": false, "tower": false, "quiet": true, "trees": 0.4, "palms": 1.6, "chests": 1, "chest_mult": 1.6},
	{"id": "thap_gay", "name": "Đảo Tháp Gãy", "x": 19700.0, "z": -4700.0, "r": 220.0, "h": 54.0, "seed": 733, "aspect": 1.9,  # no-tr
		"tower": false, "quiet": true, "trees": 0.6, "palms": 0.3, "chests": 2, "chest_mult": 2.0},
	{"id": "khoi_ca", "name": "Hòn Khói Cá", "x": -7000.0, "z": -9600.0, "r": 190.0, "h": 40.0, "seed": 743, "aspect": 1.5,  # no-tr
		"camp": false, "quiet": true, "trees": 0.5, "palms": 0.0, "pine": true, "chests": 1, "chest_mult": 1.5},
	# AT4.6 (31/12): sáu cảng ở những vùng biển mà trước đó cảng gần nhất cách 5 - 10 km.
	{"id": "sao_mai", "name": "Đảo Sao Mai", "x": 19800.0, "z": -11900.0, "r": 300.0, "h": 52.0, "seed": 751, "aspect": 1.3,  # no-tr
		"port": "Cảng Sao Mai", "port_angle": 150.0, "trees": 0.8, "palms": 0.2, "chests": 1, "chest_mult": 1.9,  # no-tr
		"rumor": "Từ Sao Mai đi về tây là Đảo Hắc Thạch. Tàu buôn ở đây thà vòng thêm nửa ngày còn hơn đi ngang tầm súng của pháo đài đó."},
	{"id": "canh_buom", "name": "Đảo Cánh Buồm", "x": 20300.0, "z": 2400.0, "r": 280.0, "h": 38.0, "seed": 757, "aspect": 1.5,  # no-tr
		"port": "Cảng Cánh Buồm", "port_angle": 185.0, "trees": 0.7, "palms": 1.1, "chests": 1, "chest_mult": 1.8,  # no-tr
		"rumor": "Đảo Đại Ngàn nằm phía tây nam. Rừng ở đó có đền cổ, và có cả người canh đền cầm dao."},
	{"id": "gio_tuyet", "name": "Đảo Gió Tuyết", "x": -5200.0, "z": -12300.0, "r": 290.0, "h": 48.0, "seed": 761, "kind": "snow",  # no-tr
		"port": "Cảng Gió Tuyết", "port_angle": 75.0, "chests": 1, "chest_mult": 1.7,  # no-tr
		"rumor": "Đi về đông gặp mặt biển đóng băng. Ba con tàu kẹt ở đó đã nhiều mùa, đồ trong khoang chưa ai lấy hết."},
	{"id": "nang_vang", "name": "Đảo Nắng Vàng", "x": 10750.0, "z": 4050.0, "r": 270.0, "h": 34.0, "seed": 769, "aspect": 1.2,  # no-tr
		"port": "Cảng Nắng Vàng", "port_angle": -95.0, "trees": 0.8, "palms": 1.5, "chests": 1, "chest_mult": 1.6,  # no-tr
		"rumor": "Phía đông có đám người sống trong vỏ tàu mắc cạn. Trông vậy thôi, họ đổi hàng sòng phẳng lắm."},
	{"id": "da_trang", "name": "Đảo Đá Trắng", "x": 3750.0, "z": -9000.0, "r": 280.0, "h": 60.0, "seed": 773, "aspect": 1.4,  # no-tr
		"port": "Bến Đá Trắng", "port_angle": 110.0, "trees": 0.7, "palms": 0.0, "pine": true, "chests": 1, "chest_mult": 1.6,  # no-tr
		"rumor": "Rạn Vỏ Ốc ở ngay phía tây bến. Lạ nước thì đợi trời sáng hãy ra khơi."},
	{"id": "chan_may", "name": "Đảo Chân Mây", "x": 18750.0, "z": 11500.0, "r": 280.0, "h": 46.0, "seed": 787, "aspect": 1.3,  # no-tr
		"port": "Cảng Chân Mây", "port_angle": -150.0, "trees": 0.9, "palms": 1.0, "chests": 1, "chest_mult": 1.9,  # no-tr
		"rumor": "Đảo Cờ Vàng phía tây bắc từng là nơi cách ly người bệnh. Họ bỏ đi vội, đồ đạc còn để lại."},
]


static func raise(s: IsleSites) -> void:
	match s.id:
		"tram_den":
			_lighthouse(s)
		"nha_cach_ly":
			_quarantine(s)
		"mo_da_phien":
			_quarry(s)
		"xom_vo_tau":
			_hulk(s)
		"thap_gay":
			_broken_tower(s)
		"xom_khoi_ca":
			_smokers(s)


# ================= Đồ nghề chung =================

## Khung toạ độ EuroProps.K đặt tại (x, z) của sân, cao thêm y, xoay thêm turn.
static func _k(s: IsleSites, x: float, z: float, turn := 0.0, y := 0.0) -> EuroProps.K:
	var p := s._p(x, z)
	return EuroProps.K.new(s.isl, s.ib, Vector3(p.x, _y0(s) + y, p.y), s.yaw + turn)


static func _y0(s: IsleSites) -> float:
	return float((IsleSites.spots[s.id]["pos"] as Vector3).y)


static func _slate() -> Material:
	return GeoKit.rock_mat("as2_slate", Color(0.50, 0.50, 0.49))


static func _tar() -> Material:
	return GeoKit.mat("siding", Color(0.20, 0.17, 0.15))


static func _iron() -> Material:
	return Settlement.m_iron()


## Khối hộp xoay tự do, có va chạm.
static func _rock_box(s: IsleSites, m: Material, size: Vector3, xf: Transform3D, solid := true, bevel := 0.06) -> void:
	s.ib.box(m, size, xf, bevel)
	if solid:
		var bs := BoxShape3D.new()
		bs.size = size
		s.isl._add_shape(bs, xf)


## Nhà kho, lò, trạm nhỏ: khối đặc có móng đá, mái hai dốc (nóc dọc Z), cửa ván ở mặt trước. win = cửa sổ hai bên.
static func _shed(s: IsleSites, nm: String, x: float, z: float, turn: float, W: float, D: float, H: float, rise: float, wall: Material, roof: Material,
		win := true, door := true, y := 0.0) -> EuroProps.K:
	s.isl.tag(nm)
	var k := _k(s, x, z, turn, y)
	if y == 0.0:
		k.box(Settlement.m_stone(), Vector3(W + 0.24, 0.8, D + 0.24), Vector3(0, -0.1, 0), 0.04)
	k.box(wall, Vector3(W, H, D), Vector3(0, H * 0.5, 0), 0.02)
	k.col(Vector3(W + 0.2, H + 0.4, D + 0.2), Vector3(0, H * 0.5 - 0.2, 0))
	var g := TownProps.Geo.new()
	EuroProps.gable_end(g, W, H, rise, D * 0.5)
	EuroProps.gable_end(g, W, H, rise, -D * 0.5)
	k.put(wall, g)
	var over := 0.4
	var slope := rise / (W * 0.5)
	EuroProps.gable(s.isl, s.ib, roof, k.p(0, H - over * slope, 0), k.yaw, W + over * 2.0, D + 0.7, rise + over * slope, true, EuroProps.mat("wood_dark"))
	var oak := EuroProps.mat("wood_dark")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(oak, Vector3(0.16, H, 0.16), Vector3(sx * W * 0.5, H * 0.5, sz * D * 0.5), 0.02)
	if door:
		k.box(oak, Vector3(1.24, 2.12, 0.1), Vector3(0, 1.36, D * 0.5 + 0.02))
		k.box(EuroProps.mat("wood_old"), Vector3(1.0, 2.0, 0.08), Vector3(0, 1.3, D * 0.5 + 0.06), 0.01)
		for hy: float in [0.75, 1.9]:
			k.box(_iron(), Vector3(0.8, 0.07, 0.03), Vector3(-0.08, hy, D * 0.5 + 0.11))
		k.cyl(_iron(), Vector3(0.36, 1.3, D * 0.5 + 0.1), Vector3(0.36, 1.3, D * 0.5 + 0.16), 0.05, 0.05, 8)
		if y == 0.0:
			k.solid(Settlement.m_stone(), Vector3(1.5, 0.36, 0.7), Vector3(0, 0.1, D * 0.5 + 0.42))
	if win:
		for q: int in [1, 3]:
			EuroProps.window(k.side(q), 0.0, H * 0.58, W * 0.5, 0.75, 0.85, false, true, oak)
	return k


## Khói lững lờ từ ống khói, nóc lò. at: toạ độ đảo.
static func _smoke(s: IsleSites, at: Vector3, amount := 16, size := 1.0, thick := 0.42) -> void:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.visibility_aabb = AABB(Vector3(-10, -1, -10), Vector3(24, 18, 24))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.25, 0.05, 0.25) * size
	m.direction = Vector3.UP
	m.spread = 9.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 0.9
	m.gravity = Vector3(0.16, 0.10, 0.05)
	m.scale_min = 0.8 * size
	m.scale_max = 1.3 * size
	m.scale_curve = Island._curve(0.4, 3.0)
	m.color_ramp = Island._ramp([[0.0, Color(0.70, 0.69, 0.67, 0.0)], [0.12, Color(0.68, 0.67, 0.65, thick)], [0.5, Color(0.76, 0.76, 0.76, thick * 0.5)], [1.0, Color(0.85, 0.86, 0.88, 0.0)]])
	p.process_material = m
	p.draw_pass_1 = Island._particle_quad("pq_smoke", 1.4, false)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 700.0
	p.position = at
	s.isl.add_child(p)


## Áp vách đá quét ảnh vào sườn dốc phía biển của gờ đất (hải đăng, tháp canh).
static func _cliffs(s: IsleSites) -> void:
	var isl := s.isl
	var r := float(IsleSites.spots[s.id]["r"])
	var hf := func(x: float, z: float) -> float: return isl.height_local(x, z)
	var sets := {}
	var put: Array = []
	isl.tag("vach")
	for i in 90:
		var a := deg_to_rad(s.rng.randf_range(-165.0, -15.0))       # nửa sân phía biển (-Z)
		var d := Vector2(cos(a), sin(a)) * r * s.rng.randf_range(1.2, 1.6)
		var p := s._p(d.x, d.y)
		var c := RockKit.fit_cliff(hf, p, s.rng.randf_range(0.0, 0.5), s.rng.randf())
		if c.is_empty():
			continue
		var sz: Vector3 = c["size"]
		var side: Vector2 = c["side"]
		if put.any(func(e: Array) -> bool: return p.distance_to(e[0]) < sz.x * 0.36 + float(e[1])):
			continue
		# Đỉnh vách không được chờm lên mặt sân.
		if p.distance_to(s.c) - sz.z * 0.5 < r * 0.92:
			continue
		put.append([p, sz.x * 0.36])
		var yaw: float = c["yaw"]
		var at: Vector3 = c["at"]
		isl._cliff_put(sets, c["id"], Transform3D(Basis(Vector3.UP, yaw), at), c["k"])
		var box := BoxShape3D.new()
		box.size = Vector3(sz.x * 0.92, sz.y, sz.z * 0.8)
		isl._note_obstacle(box, Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, sz.y * 0.5, 0)))
		for hd: Array in RockKit.cliff_holds(c):
			hd[0] = isl.position + (hd[0] as Vector3)
			isl.holds.append(hd)
		isl._blocked.append([p + side * sz.x * 0.25, sz.x * 0.3])
		isl._blocked.append([p - side * sz.x * 0.25, sz.x * 0.3])
	for key: String in sets:
		for e2: Array in sets[key]:
			isl._add_multimesh(RockKit.mesh(key, ""), [e2[0]], (e2[0] as Transform3D).origin, 0.0, isl.radius + 2600.0, true)


## Đống đá vụn, đá thải: mô đất lẫn tảng, thấp thoải. at = tâm (sân), h = cao.
static func _spoil(s: IsleSites, x: float, z: float, r: float, h: float, m: Material, n: int) -> void:
	s.isl.tag("dong_da")
	var k := _k(s, x, z)
	TownProps.put(s.ib, m, TownProps.lathe("as2_spoil", [Vector2(1.0, -0.1), Vector2(0.86, 0.2), Vector2(0.6, 0.62), Vector2(0.3, 0.92), Vector2(0.0, 1.0)], 13),
		Transform3D(k.bs * Basis(Vector3.UP, s.rng.randf() * TAU) * Basis.from_scale(Vector3(r, h, r * 0.82)), k.o))
	for i in n:
		var a := s.rng.randf() * TAU
		var f := sqrt(s.rng.randf())
		var q := Vector3(cos(a) * r * f, h * (1.0 - f * f) * 0.9, sin(a) * r * 0.82 * f)
		var sc := s.rng.randf_range(0.2, 0.55)
		var bs := Basis.from_euler(Vector3(s.rng.randf_range(-0.6, 0.6), s.rng.randf() * TAU, s.rng.randf_range(-0.6, 0.6)))
		if i % 6 != 0:
			s.ib.box(m, Vector3(sc * 2.2, sc * 0.45, sc * 1.5), Transform3D(k.bs * bs, k.p(q.x, q.y + sc * 0.1, q.z)), 0.03)
		else:
			s.ib.mesh(GeoKit.rock_mesh(i), Transform3D(k.bs * bs * Basis.from_scale(Vector3(sc, sc * 0.7, sc)), k.p(q.x, q.y, q.z)), m)
	for j in 3:                   # ba hộp chồng nhỏ dần thay cho mặt cong
		var fr := [0.86, 0.6, 0.34][j] as float
		k.col(Vector3(r * fr * 1.5, h * [0.36, 0.7, 0.94][j], r * fr * 1.24), Vector3(0, h * [0.18, 0.35, 0.47][j], 0))


## Vải phơi trên dây từ a tới b (khung k): áo quần, khăn, chăn.
static func _washing(s: IsleSites, k: EuroProps.K, a: Vector3, b: Vector3, n: int) -> void:
	var prev := a
	for i in 9:
		var t := (i + 1) / 9.0
		var q := a.lerp(b, t) - Vector3(0, sin(PI * t) * 0.35, 0)
		k.cyl(Settlement.m_rope(), prev, q, 0.014, 0.014, 4, false)
		prev = q
	var d := (b - a).normalized()
	var yw := atan2(-d.z, d.x)
	for i in n:
		var t := (i + 0.7) / (n + 0.4)
		var w := s.rng.randf_range(0.4, 0.9)
		var h := s.rng.randf_range(0.6, 1.1)
		var q := a.lerp(b, t) - Vector3(0, sin(PI * t) * 0.35 + h * 0.5 - 0.02, 0)
		k.box(OutpostKit.m_cloth(s.rng.randi()), Vector3(w, h, 0.025), q, 0.008, Basis(Vector3.UP, yw) * Basis(Vector3.RIGHT, s.rng.randf_range(-0.12, 0.12)))


## Chuông đồng treo giữa hai trụ gỗ có mái ván nhỏ.
static func _bell_frame(s: IsleSites, x: float, z: float, turn := 0.0) -> void:
	s.isl.tag("chuong")
	var k := _k(s, x, z, turn)
	var oak := EuroProps.mat("wood_dark")
	for sx: float in [-0.8, 0.8]:
		k.box(oak, Vector3(0.2, 3.0, 0.2), Vector3(sx, 1.3, 0), 0.02)
		k.beam(oak, Vector3(sx, 0.05, -0.8), Vector3(sx, 1.5, 0), 0.12, 0.12)
		k.beam(oak, Vector3(sx, 0.05, 0.8), Vector3(sx, 1.5, 0), 0.12, 0.12)
		k.col(Vector3(0.24, 3.0, 1.2), Vector3(sx, 1.3, 0))
	k.box(oak, Vector3(2.1, 0.2, 0.22), Vector3(0, 2.7, 0), 0.02)
	k.bell(Vector3(0, 1.75, 0), 0.9)
	k.cyl(Settlement.m_rope(), Vector3(0, 1.0, 0.06), Vector3(0, 1.8, 0.02), 0.014, 0.014, 4, false)
	EuroProps.gable(s.isl, s.ib, EuroProps.mat("wood_old"), k.p(0, 2.86, 0), k.yaw + PI * 0.5, 1.3, 2.5, 0.5, false, oak)


## Một cây bắp cải / cây thuốc: lá cong xoè quanh lõi. Cao, rộng chừng 1 (co giãn lúc đặt).
static func _leafy(kind: int) -> Array:
	var key := "as2_la_%d" % kind
	if TownProps._cache.has(key):
		return TownProps._cache[key]
	var g := TownProps.Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + kind
	for ring in 3:
		var n: int = [7, 6, 4][ring]
		for i in n:
			var a := TAU * (i + 0.5 * ring) / n + rng.randf_range(-0.15, 0.15)
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-sin(a), 0, cos(a))
			var reach: float = [0.98, 0.70, 0.36][ring] * rng.randf_range(0.88, 1.08)
			var lift: float = [0.34, 0.62, 0.80][ring] * rng.randf_range(0.9, 1.1)
			var wide: float = [0.36, 0.33, 0.22][ring]
			# Bốn nấc từ cuống ra chót lá: vươn lên rồi rủ mép xuống, gân giữa trũng.
			var pts: Array = []
			for k in 4:
				var t := k / 3.0
				var c := out * (0.08 + reach * t) + Vector3.UP * (0.05 + lift * sin(t * 2.1) * 0.95)
				var hw: float = wide * [0.30, 0.95, 1.0, 0.35][k]
				pts.append([c - side * hw + Vector3.UP * 0.09, c, c + side * hw + Vector3.UP * 0.09])
			for k in 3:
				for q in 2:
					var p0: Vector3 = pts[k][q]
					var p1: Vector3 = pts[k][q + 1]
					var p2: Vector3 = pts[k + 1][q + 1]
					var p3: Vector3 = pts[k + 1][q]
					var nn := (p1 - p0).cross(p3 - p0).normalized()
					if nn.y < 0.0:
						nn = -nn
					g.quad(p0, p1, p2, p3, nn, nn, nn, nn, Vector2(q, k) * 0.3, Vector2(q + 1, k) * 0.3, Vector2(q + 1, k + 1) * 0.3, Vector2(q, k + 1) * 0.3)
	TownProps._cache[key] = g.arr()
	return TownProps._cache[key]


## Luống rau, cây thuốc: đất vun tối màu, thoai thoải hai mép, mỗi cây một bụm lá.
static func _bed(s: IsleSites, x: float, z: float, turn: float, ln: float, leaf: Color) -> void:
	s.isl.tag("luong_rau")
	var k := _k(s, x, z, turn)
	var soil := GeoKit.mat("dirt", Color(0.50, 0.41, 0.33))
	var g := TownProps.Geo.new()
	g.prism([Vector2(-0.56, -0.12), Vector2(-0.40, 0.12), Vector2(-0.18, 0.19), Vector2(0.18, 0.19), Vector2(0.40, 0.12), Vector2(0.56, -0.12)],
		Vector3(-ln * 0.5, 0, 0), Vector3(ln * 0.5, 0, 0))
	k.put(soil, g)
	k.col(Vector3(ln, 0.24, 0.95), Vector3(0, 0.05, 0))
	var key := leaf.to_html(false)
	var ms: Array = [GeoKit.flat("as2_rau_a_" + key, leaf, 0.72, 0.0, 0.0, true), GeoKit.flat("as2_rau_b_" + key, leaf.darkened(0.16), 0.78, 0.0, 0.0, true)]
	for i in int(ln / 0.46):
		if s.rng.randf() < 0.07:      # chỗ đã nhổ
			continue
		var sc := s.rng.randf_range(0.19, 0.29)
		var xf := Transform3D(k.bs * Basis(Vector3.UP, s.rng.randf() * TAU) * Basis.from_scale(Vector3(sc, sc * s.rng.randf_range(0.75, 1.0), sc)), k.p(-ln * 0.5 + 0.28 + i * 0.46, 0.15, s.rng.randf_range(-0.08, 0.08)))
		TownProps.put(s.sb, ms[i % 2], _leafy(i % 3), xf)


## Xuồng nằm trên bãi, hơi nghiêng.
static func _boat(s: IsleSites, x: float, z: float, turn: float, big := false) -> void:
	s.isl.tag("xuong")
	var k := _k(s, x, z, turn)
	k.o.y = s.isl.height_local(k.o.x, k.o.z)
	s.sb.model(Island.KIT + ("boat-row-large" if big else "boat-row-small") + ".glb", Transform3D(k.bs * Basis(Vector3.BACK, 0.1) * Basis.from_scale(Vector3.ONE * 1.55), k.p(0, -0.1, 0)))
	k.col(Vector3(2.2, 0.9, 4.2 if big else 3.6), Vector3(0, 0.4, 0))


# ================= Trạm đèn (Đảo Đèn Khuya) =================

static func _lighthouse(s: IsleSites) -> void:
	var isl := s.isl
	var y := _y0(s)
	var whit := Settlement.m_white()
	var slate := EuroProps.mat("slate")
	var stone := GeoKit.mat("stone_rubble")
	# Tháp đèn sát mép vách, cửa quay vào sân.
	isl.tag("lighthouse")
	var lp := s._p(3.0, -10.5)
	var out := s._d(0, 1)
	var ground := func(x: float, z: float) -> float: return isl.height_local(x, z)
	var col := func(shape: Shape3D, xf: Transform3D) -> void: isl._add_shape(shape, xf)
	Lighthouses.raise(isl, isl.position, "hd_den_khuya", str(isl.def["name"]), str(isl.def["id"]), Vector3(lp.x, y, lp.y), 0.35, out, ground, col)
	# Nhà người gác: nhà thật, cạy cửa vào được.
	var face := s._d(1, 0.15)
	isl._house(s._p(-11.2, -3.0), atan2(face.x, face.y), 6, 8, 1, true, 131)
	# Kho dầu xây đá: tách riêng cho khỏi cháy lan.
	var kd := _shed(s, "kho_dau", 13.0, 0.5, -PI * 0.5, 3.8, 4.4, 2.3, 1.7, stone, slate, false)
	kd.box(EuroProps.mat("whitewash"), Vector3(1.7, 0.34, 0.06), Vector3(0, 2.62, 2.24))
	for e: Array in [[9.6, -3.4], [10.5, -3.9], [9.9, -4.5]]:
		s.k.barrel(Vector2(float(e[0]), float(e[1])))
	# Tường đá quây vườn, gió ở đây thổi bay cả luống cải.
	for e: Array in [[Vector2(-16.0, 5.0), Vector2(-16.0, 14.5)], [Vector2(-15.6, 14.8), Vector2(-4.0, 14.8)], [Vector2(-3.7, 14.4), Vector2(-3.7, 8.6)], [Vector2(-15.6, 4.8), Vector2(-7.4, 4.8)]]:
		TownProps.low_wall(isl, s.ib, s._p((e[0] as Vector2).x, (e[0] as Vector2).y), s._p((e[1] as Vector2).x, (e[1] as Vector2).y), 1.0, stone)
	for i in 3:
		_bed(s, -10.4, 7.6 + i * 2.2, 0.0, 7.0, [Color(0.30, 0.42, 0.24), Color(0.38, 0.46, 0.26), Color(0.26, 0.36, 0.26)][i])
	# Tường chắn mép vực hai bên chân đèn.
	for e: Array in [[Vector2(-15.0, -10.6), Vector2(-4.4, -15.6)], [Vector2(8.2, -15.0), Vector2(15.4, -8.6)]]:
		TownProps.low_wall(isl, s.ib, s._p((e[0] as Vector2).x, (e[0] as Vector2).y), s._p((e[1] as Vector2).x, (e[1] as Vector2).y), 1.05, stone, true)
	_bell_frame(s, -3.6, -11.4, 0.2)
	# Cột tín hiệu có xà ngang, cờ hiệu xếp dưới chân.
	isl.tag("cot_hieu")
	var kc := _k(s, 11.4, 9.0, 0.4)
	kc.cyl(EuroProps.mat("wood_dark"), Vector3(0, -0.4, 0), Vector3(0, 9.5, 0), 0.17, 0.09, 10)
	kc.cyl(EuroProps.mat("wood_dark"), Vector3(-1.9, 7.2, 0), Vector3(1.9, 7.2, 0), 0.07, 0.07, 8)
	for sx: float in [-1.0, 1.0]:
		kc.cyl(Settlement.m_rope(), Vector3(sx * 1.8, 7.2, 0), Vector3(0, 9.3, 0), 0.015, 0.015, 4, false)
		kc.cyl(Settlement.m_rope(), Vector3(sx * 1.7, 7.2, 0), Vector3(sx * 0.2, 1.0, 0), 0.012, 0.012, 4, false)
		kc.cyl(Settlement.m_rope(), Vector3(0, 6.6, 0), Vector3(sx * 2.2, 0.05, -1.6), 0.018, 0.018, 4, false)
	kc.lathe(EuroProps.mat("soot"), "as2_bong_hieu", [Vector2(0, 0), Vector2(0.3, 0.12), Vector2(0.42, 0.42), Vector2(0.3, 0.72), Vector2(0, 0.84)], 12, Vector3(-1.5, 6.2, 0))
	kc.col_cyl(Vector3(0, -0.2, 0), 0.2, 5.0)
	TownProps.woodpile(isl, s.ib, s._p(-15.4, 2.1), s.yaw, 3.6, 1.0, 5, s.rng)
	# Dây phơi, ghế ngó biển.
	isl.tag("day_phoi")
	var kw := _k(s, 0, 0)
	for x: float in [5.0, 10.0]:
		kw.cyl(EuroProps.mat("wood_old"), Vector3(x, -0.3, 13.0), Vector3(x, 2.2, 13.0), 0.07, 0.06, 7)
		kw.col_cyl(Vector3(x, 0, 13.0), 0.1, 2.1)
	_washing(s, kw, Vector3(5.0, 2.1, 13.0), Vector3(10.0, 2.1, 13.0), 5)
	isl.tag("ghe_da")
	kw.solid(Settlement.m_stone(), Vector3(2.0, 0.16, 0.5), Vector3(10.0, 0.48, -10.4))
	for sx: float in [-0.7, 0.7]:
		kw.box(Settlement.m_stone(), Vector3(0.3, 0.5, 0.42), Vector3(10.0 + sx, 0.2, -10.4))
	s.k.lantern(Vector3(-2.7, 2.2, -10.7))
	_cliffs(s)
	IsleSites._person(s.out, Vector2(-1.0, -4.6), Vector2(0.2, 1.0), "sailor", "Ông gác đèn", [
		"Ba mươi mốt năm tôi thắp ngọn đèn này. Tắt đúng một đêm, vì cả đảo ngập trong băng, mà đêm đó chẳng có tàu nào.",
		"Tàu nhìn thấy đèn thì tránh đá ngầm. Còn tôi nhìn thấy tàu thì biết ngoài kia vẫn còn người."])
	IsleSites._person(s.out, Vector2(-5.4, 9.8), Vector2(1.0, 0.4), "villager", "Cô con gái ông gác đèn", [
		"Mỗi tháng một chuyến thuyền chở dầu và bột mì. Trễ một tuần là cha tôi bắt đầu đếm từng củ khoai.",
		"Leo lên phòng đèn mà xem. Trời quang thấy được cả núi tuyết phía tây."])
	IsleSites._item(s.out, s.k.p3(Vector2(10.0, -4.0), 0.9), "[F] Xem mấy thùng dầu", 260, "Có một thùng rỗng, bên trong là tiền dầu dành dụm qua mùa đông: +%s vàng.")
	IsleSites._item(s.out, s.k.p3(Vector2(10.0, -10.4), 0.6), "[F] Đọc sổ trực đèn bỏ quên trên ghế", 320, "Sổ trực ghi giờ từng con tàu đi qua, có con tàu lạ thả neo rồi chèo xuồng vào bờ lúc nửa đêm. Kẹp giữa trang là ít tiền giấy đổi được: +%s vàng.", "map")


# ================= Nhà cách ly (Đảo Cờ Vàng) =================

static func _quarantine(s: IsleSites) -> void:
	var isl := s.isl
	var wall := Settlement.m_white()
	var stone := Settlement.m_stone()
	var oak := EuroProps.mat("wood_dark")
	var old := EuroProps.mat("wood_old")
	var tile := EuroProps.mat("roof_tile")
	# Dãy nhà bệnh dài 21 m: nửa trái còn mái, nửa phải sập, đi vào được.
	isl.tag("nha_benh")
	var k := _k(s, 0.0, -9.5)
	const W := 21.0
	const D := 8.0
	const T := 0.5
	for i in 19:
		for j in 7:
			if s.rng.randf() < (0.06 if i < 11 else 0.3):
				continue
			k.box(TownProps.mat("paving"), Vector3(1.08, 0.12, 1.1), Vector3(-9.9 + i * 1.1, -0.03, -3.35 + j * 1.12), 0.02)
	# Tường dọc: mỗi gian 3 m một cửa sổ; cao độ còn lại của từng trụ (8 trụ) ở mặt trước và mặt sau.
	var tops := {1.0: [4.2, 4.2, 4.2, 4.2, 4.2, 3.4, 1.9, 2.7], -1.0: [4.2, 4.2, 4.2, 4.2, 4.2, 4.0, 3.3, 2.2]}
	for sz: float in [1.0, -1.0]:
		var hs: Array = tops[sz]
		var z := sz * (D * 0.5 - T * 0.5)
		for i in 8:
			var x := -W * 0.5 + i * 3.0
			var pw := 1.8 if i > 0 and i < 7 else 1.15
			var cx := x + (0.0 if i > 0 and i < 7 else (0.325 if i == 0 else -0.325))
			var h: float = hs[i]
			k.box(wall, Vector3(pw, h + 0.4, T), Vector3(cx, (h - 0.4) * 0.5, z), 0.05)
			k.col(Vector3(pw, h + 0.4, T), Vector3(cx, (h - 0.4) * 0.5, z))
			if h < 4.0:            # đỉnh tường vỡ nham nhở
				for n in 3:
					k.box(wall, Vector3(pw * 0.3, s.rng.randf_range(0.2, 0.6), T * 0.9), Vector3(cx + (n - 1) * pw * 0.3, h + 0.08, z), 0.08, Basis(Vector3.BACK, s.rng.randf_range(-0.2, 0.2)))
			if i == 7:
				continue
			var gx := x + 1.5
			var hh := minf(h, float(hs[i + 1]))
			if sz > 0.0 and i == 3:          # cửa chính
				k.box(wall, Vector3(1.24, 1.5, T), Vector3(gx, 3.45, z), 0.03)
				k.box(stone, Vector3(1.5, 0.26, T + 0.14), Vector3(gx, 2.6, z), 0.03)
				k.col(Vector3(1.3, 1.6, T), Vector3(gx, 3.4, z))
				k.box(old, Vector3(0.07, 2.4, 1.1), Vector3(gx - 0.6, 1.25, z + 0.75), 0.01)
				k.col(Vector3(0.1, 2.4, 1.1), Vector3(gx - 0.6, 1.25, z + 0.75))
				continue
			k.box(wall, Vector3(1.24, 1.5, T), Vector3(gx, 0.35, z), 0.03)
			k.box(stone, Vector3(1.5, 0.14, T + 0.2), Vector3(gx, 1.14, z), 0.03)
			k.col(Vector3(1.26, 1.6, T), Vector3(gx, 0.4, z))
			if hh > 3.2:
				k.box(wall, Vector3(1.24, hh - 2.7, T), Vector3(gx, (hh + 2.7) * 0.5, z), 0.03)
				k.col(Vector3(1.26, hh - 2.7, T), Vector3(gx, (hh + 2.7) * 0.5, z))
				for n in 3:            # song sắt: người vào đây không được ra
					k.cyl(_iron(), Vector3(gx - 0.35 + n * 0.35, 1.2, z), Vector3(gx - 0.35 + n * 0.35, 2.75, z), 0.02, 0.02, 5, false)
	# Hai đầu hồi.
	var g := TownProps.Geo.new()
	EuroProps.gable_end(g, D, 4.2, 2.3, -W * 0.5 + 0.02)
	EuroProps.gable_end(g, D, 4.2, 2.3, W * 0.5 - T)
	var kl := k.side(3)               # +Z của khung này = đầu trái
	var g2 := TownProps.Geo.new()
	EuroProps.silhouette(g2, [Vector2(-D * 0.5, 4.2), Vector2(0, 6.5), Vector2(D * 0.5, 4.2)], -0.4, W * 0.5 - T, W * 0.5)
	kl.put(wall, g2)
	kl.col(Vector3(D, 4.8, T), Vector3(0, 2.0, W * 0.5 - T * 0.5))
	var kr := k.side(1)
	var g3 := TownProps.Geo.new()
	EuroProps.silhouette(g3, [Vector2(-4.0, 2.7), Vector2(-3.1, 2.9), Vector2(-2.4, 1.9), Vector2(-1.2, 1.5), Vector2(-0.6, 0.6)], -0.4, W * 0.5 - T, W * 0.5)
	EuroProps.silhouette(g3, [Vector2(1.6, 0.7), Vector2(2.3, 1.7), Vector2(3.2, 2.0), Vector2(4.0, 2.2)], -0.4, W * 0.5 - T, W * 0.5)
	kr.put(wall, g3)
	kr.col(Vector3(3.2, 2.0, T), Vector3(-2.4, 0.8, W * 0.5 - T * 0.5))
	kr.col(Vector3(2.4, 1.9, T), Vector3(2.8, 0.7, W * 0.5 - T * 0.5))
	# Mái ngói còn trên bốn gian trái, vì kèo trơ trên hai gian giữa, phần còn lại rơi xuống nền.
	EuroProps.gable(isl, s.ib, tile, k.p(-4.6, 4.05, 0), k.yaw + PI * 0.5, D + 0.9, 12.4, 2.6)
	for x: float in [2.6, 4.5]:
		k.beam(oak, Vector3(x, 4.15, -3.9), Vector3(x, 4.15, 3.9), 0.18, 0.2)
		k.beam(oak, Vector3(x, 4.15, -3.9), Vector3(x, 6.4, 0), 0.15, 0.18)
		if x < 3.0:
			k.beam(oak, Vector3(x, 4.15, 3.9), Vector3(x, 6.4, 0), 0.15, 0.18)
	k.beam(oak, Vector3(1.5, 6.4, 0), Vector3(4.9, 6.3, 0), 0.16, 0.18)
	isl.tag("mai_sap")
	k.beam(oak, Vector3(5.6, 0.12, -2.6), Vector3(9.4, 1.9, -3.4), 0.18, 0.2)
	k.beam(oak, Vector3(6.2, 0.2, 1.7), Vector3(9.6, 0.5, -1.6), 0.18, 0.2)
	for i in 46:
		var q := Vector3(s.rng.randf_range(5.4, 9.6), 0.04, s.rng.randf_range(-3.2, 2.9))
		k.box(tile, Vector3(0.34, 0.05, 0.24), q + Vector3(0, s.rng.randf_range(0.02, 0.24), 0), 0.01, Basis.from_euler(Vector3(s.rng.randf_range(-0.5, 0.5), s.rng.randf() * TAU, s.rng.randf_range(-0.5, 0.5))))
	k.col(Vector3(3.6, 0.7, 1.6), Vector3(7.6, 0.3, -2.8))
	# Giường sắt hai bên lối giữa: cái còn đệm rơm, cái chỉ còn khung.
	for e: Array in [[-8.6, -2.5, 0.0], [-5.8, -2.5, 0.03], [-3.0, -2.5, 0.0], [-8.6, 2.4, PI], [-5.8, 2.4, PI], [2.6, -2.4, -0.25], [4.6, 1.9, 1.1]]:
		_cot(s, k, float(e[0]), float(e[1]), float(e[2]))
	isl.tag("ban_ghi_so")
	var td := k.p(-9.4, 0, 0.1)
	var rel := s.k.to_isl.affine_inverse() * td
	s.k.table(rel, Basis(Vector3.UP, PI * 0.5), 1.5, 0.8)
	s.k.col_box(rel + Vector3(0, 0.42, 0), Vector3(0.8, 0.84, 1.5), 0.0)
	s.k.stool(rel + Vector3(0.95, 0, 0.1))
	s.k.lantern(rel + Vector3(0, 0.95, -0.5))
	# Tường bao trát vôi, có đoạn sập; hai trụ cổng, một cánh cổng còn đứng.
	for e: Array in [[Vector2(-19, -16.5), Vector2(-19, 4.0)], [Vector2(-19, 7.5), Vector2(-19, 15)], [Vector2(-18.7, 15.3), Vector2(-2.7, 15.3)], [Vector2(2.7, 15.3), Vector2(18.7, 15.3)],
			[Vector2(19, 15), Vector2(19, -4.0)], [Vector2(19, -8.0), Vector2(19, -16.5)], [Vector2(-18.7, -16.8), Vector2(6.0, -16.8)], [Vector2(9.5, -16.8), Vector2(18.7, -16.8)]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		TownProps.low_wall(isl, s.ib, s._p(a.x, a.y), s._p(b.x, b.y), 2.1, wall, true)
	for e: Array in [[-19.0, 5.7], [19.0, -6.0], [7.8, -16.8]]:
		for i in 9:
			var sc := s.rng.randf_range(0.18, 0.42)
			var q := _k(s, float(e[0]) + s.rng.randf_range(-1.3, 1.3), float(e[1]) + s.rng.randf_range(-1.3, 1.3))
			s.sb.box(wall, Vector3(sc * 2.0, sc, sc * 1.4), Transform3D(Basis.from_euler(Vector3(s.rng.randf_range(-0.4, 0.4), s.rng.randf() * TAU, s.rng.randf_range(-0.4, 0.4))), q.p(0, sc * 0.3, 0)), 0.05)
	for sx: float in [-2.3, 2.3]:
		EuroProps.gate_pier_at(isl, s.ib, s._p(sx, 15.3), s.yaw, 2.7, 0.62)
	isl.tag("canh_cong")
	_iron_leaf(_k(s, -1.95, 15.7, -PI * 0.5 + 0.25), 1.8, 2.2)
	var fallen := _k(s, 4.6, 12.0, 0.5)
	fallen.bs = fallen.bs * Basis(Vector3.RIGHT, -PI * 0.5 + 0.03)
	fallen.o.y += 0.08
	_iron_leaf(fallen, 1.8, 2.2, false)
	# Cờ vàng: hiệu báo có dịch, tàu nào thấy cũng tránh xa.
	var fl := s.k.flag(Vector2(-7.0, 11.0), "trade", 10.0, 0.6)
	fl.material_override = _yellow_flag()
	fl.scale = Vector3.ONE * 1.5
	fl.visibility_range_end = 900.0
	# Phiến đá giấm: chỗ trao tiền với người ngoài.
	isl.tag("da_giam")
	var kv := _k(s, 6.6, 19.0, 0.3)
	kv.solid(stone, Vector3(1.0, 0.8, 0.8), Vector3(0, 0.3, 0), 0.08)
	kv.box(stone, Vector3(1.3, 0.2, 1.05), Vector3(0, 0.78, 0), 0.06)
	kv.cyl(TownProps.mat("hole"), Vector3(0, 0.885, 0), Vector3(0, 0.89, 0), 0.26, 0.26, 14)
	kv.cyl(TownProps.mat("water"), Vector3(0, 0.89, 0), Vector3(0, 0.895, 0), 0.23, 0.23, 14)
	# Giếng, nhà ông thầy thuốc còn ở lại, vườn thuốc.
	EuroProps.covered_well(isl, s.ib, s.sb, s._p(-3.4, 4.4), s.yaw)
	var hf := s._d(1, 0)
	isl._house(s._p(-14.2, 6.0), atan2(hf.x, hf.y), 6, 6, 1, false, 77)
	for i in 2:
		_bed(s, -13.2, 11.4 + i * 1.9, 0.0, 6.4, [Color(0.36, 0.44, 0.30), Color(0.44, 0.42, 0.52)][i])
	# Hố đốt đồ: khung giường, chăn cháy dở.
	isl.tag("ho_dot")
	var kb := _k(s, 6.0, 5.6)
	kb.lathe(GeoKit.mat("dirt", Color(0.40, 0.385, 0.37)), "as2_tro", [Vector2(2.1, 0.0), Vector2(1.6, 0.07), Vector2(0.7, 0.3), Vector2(0.0, 0.36)], 16, Vector3(0, 0.0, 0))
	for i in 44:
		var a := s.rng.randf() * TAU
		var d := sqrt(s.rng.randf()) * 1.75
		s.sb.box(TownProps.mat("soot"), Vector3(s.rng.randf_range(0.06, 0.14), 0.05, s.rng.randf_range(0.12, 0.4)),
			Transform3D(Basis.from_euler(Vector3(s.rng.randf_range(-0.3, 0.3), s.rng.randf() * TAU, 0)), kb.p(cos(a) * d, 0.05 + 0.3 * maxf(0.0, 1.0 - d / 1.7), sin(a) * d)), 0.01)
	for i in 7:
		var a := s.rng.randf() * TAU
		kb.beam(TownProps.mat("soot"), Vector3(cos(a) * 1.5, 0.1, sin(a) * 1.5), Vector3(-cos(a) * 0.4, s.rng.randf_range(0.4, 0.8), -sin(a) * 0.4), 0.09, 0.09)
	for i in 13:
		var a := TAU * i / 13.0
		s.sb.mesh(GeoKit.rock_mesh(i), Transform3D(Basis(Vector3.UP, a * 3.0).scaled(Vector3.ONE * 0.26), kb.p(cos(a) * 2.2, 0.06, sin(a) * 2.2)), Settlement.m_rock())
	kb.col(Vector3(2.6, 0.8, 2.6), Vector3(0, 0.3, 0))
	# Nghĩa địa rắc vôi, thập tự gỗ.
	for i in 3:
		for j in 4:
			if i == 1 and j == 2:
				continue
			isl.tag("mo")
			var km := _k(s, 11.6 + i * 2.5, -1.4 + j * 3.7, s.rng.randf_range(-0.12, 0.12))
			var mound := TownProps.lathe("as2_nam_mo", [Vector2(1.0, -0.2), Vector2(0.88, 0.3), Vector2(0.62, 0.74), Vector2(0.3, 0.95), Vector2(0.0, 1.0)], 14)
			var sink := s.rng.randf_range(0.7, 1.0)      # mộ lâu năm thì xẹp
			TownProps.put(s.ib, GeoKit.mat("dirt", Color(0.80, 0.75, 0.66)), mound, Transform3D(km.bs * Basis.from_scale(Vector3(0.58, 0.36 * sink, 1.12)), km.p(0, 0, 0.2)))
			var lean := Basis(Vector3.BACK, s.rng.randf_range(-0.14, 0.14)) * Basis(Vector3.RIGHT, s.rng.randf_range(-0.1, 0.1))
			km.box(old, Vector3(0.11, 1.3, 0.09), Vector3(0, 0.55, -0.95), 0.01, lean)
			km.box(old, Vector3(0.62, 0.11, 0.09), Vector3(0, 0.88, -0.93), 0.01, lean)
			km.col(Vector3(0.6, 1.2, 0.2), Vector3(0, 0.5, -0.95))
	s.k.cart(Vector2(9.4, 10.6), 1.2)
	IsleSites._person(s.out, Vector2(-9.0, 6.4), Vector2(1.0, 0.2), "villager", "Ông thầy thuốc già", [
		"Ngày trước tàu nào treo cờ vàng phải neo ngoài kia bốn mươi ngày. Ai còn đứng được thì mới cho vào bờ.",
		"Trạm đóng cửa đã lâu, người ta quên mất tôi vẫn còn ở đây. Mà thôi, cây thuốc thì không biết quên."])
	IsleSites._person(s.out, Vector2(9.4, 1.2), Vector2(1.0, 0.3), "villager", "Bà giữ mộ", [
		"Mộ nào có tên thì tôi sơn lại mỗi mùa xuân. Mộ không tên thì tôi gọi theo tên con tàu họ tới.",
		"Rắc vôi rồi, không lây nữa đâu. Nhưng nắm tay tôi thì người ta vẫn ngại."])
	IsleSites._item(s.out, s.k.p3(Vector2(6.6, 19.0), 1.0), "[F] Vét lòng phiến đá giấm", 280, "Người mua thả tiền vào giấm cho khỏi lây bệnh, có mấy đồng chưa ai dám nhặt: +%s vàng.")
	IsleSites._item(s.out, rel + Vector3(0, 0.95, 0), "[F] Lật sổ nhập trạm", 460, "Dòng cuối ghi tên một thuyền trưởng khai gian hàng hoá, kèm bản vẽ chỗ ông ta giấu đồ. Ngăn bàn còn ít tiền: +%s vàng.", "map")


## Giường sắt trong nhà bệnh.
static func _cot(s: IsleSites, k: EuroProps.K, x: float, z: float, turn: float) -> void:
	s.isl.tag("giuong")
	var kk := EuroProps.K.new(s.isl, s.sb, k.p(x, 0.03, z), k.yaw + turn)
	var ir := GeoKit.flat("as2_ri", Color(0.27, 0.17, 0.12), 0.85, 0.3)
	for sz: float in [-1.0, 1.0]:
		var h := 1.05 if sz < 0.0 else 0.75
		for sx: float in [-0.42, 0.42]:
			kk.cyl(ir, Vector3(sx, 0, sz * 0.95), Vector3(sx, h, sz * 0.95), 0.025, 0.025, 6)
		kk.cyl(ir, Vector3(-0.42, h, sz * 0.95), Vector3(0.42, h, sz * 0.95), 0.025, 0.025, 6)
		for n in 4:
			kk.cyl(ir, Vector3(-0.25 + n * 0.17, 0.45, sz * 0.95), Vector3(-0.25 + n * 0.17, h, sz * 0.95), 0.012, 0.012, 4, false)
	for sx: float in [-0.42, 0.42]:
		kk.cyl(ir, Vector3(sx, 0.45, -0.95), Vector3(sx, 0.45, 0.95), 0.022, 0.022, 5, false)
	if s.rng.randf() < 0.75:
		kk.box(GeoKit.mat("sack", Color(0.78, 0.72, 0.60)), Vector3(0.8, 0.14, 1.75), Vector3(0, 0.52, 0.04), 0.05, Basis(Vector3.RIGHT, s.rng.randf_range(-0.03, 0.03)))
		kk.box(OutpostKit.m_cloth(3), Vector3(0.6, 0.12, 0.34), Vector3(0, 0.62, -0.66), 0.05)
		if s.rng.randf() < 0.6:
			kk.box(OutpostKit.m_cloth(1), Vector3(0.86, 0.05, 0.9), Vector3(0.03, 0.62, 0.42), 0.02, Basis(Vector3.UP, 0.08))
	else:
		for n in 7:
			kk.box(ir, Vector3(0.84, 0.015, 0.05), Vector3(0, 0.45, -0.8 + n * 0.27))
	kk.col(Vector3(0.9, 0.9, 1.95), Vector3(0, 0.45, 0))


## Cánh cổng song sắt rộng w cao h, bản lề ở gốc, chạy theo +X.
static func _iron_leaf(k: EuroProps.K, w: float, h: float, solid := true) -> void:
	var ir := GeoKit.flat("as2_ri", Color(0.27, 0.17, 0.12), 0.85, 0.3)
	for y: float in [0.25, h * 0.55, h - 0.25]:
		k.box(ir, Vector3(w, 0.06, 0.04), Vector3(w * 0.5, y, 0))
	for i in 9:
		var x := i * w / 8.0
		k.cyl(ir, Vector3(x, 0.12, 0), Vector3(x, h, 0), 0.018, 0.018, 5, false)
		k.cyl(ir, Vector3(x, h, 0), Vector3(x, h + 0.16, 0), 0.032, 0.0, 6, false)
	if solid:
		k.col(Vector3(w, h, 0.1), Vector3(w * 0.5, h * 0.5, 0))


static func _yellow_flag() -> Material:
	if not Island._mats.has("as2_co_vang"):
		var m := (ShipBuilder._flag_mat("trade") as ShaderMaterial).duplicate() as ShaderMaterial
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.80, 0.60, 0.14))
		img.generate_mipmaps()
		m.set_shader_parameter("tex", ImageTexture.create_from_image(img))
		m.set_shader_parameter("worn", 0.7)
		Island._mats["as2_co_vang"] = m
	return Island._mats["as2_co_vang"]


# ================= Mỏ đá phiến =================

static func _quarry(s: IsleSites) -> void:
	var isl := s.isl
	var sl := _slate()
	var dk := GeoKit.rock_mat("as2_slate_d", Color(0.34, 0.345, 0.34))
	var oak := EuroProps.mat("wood_dark")
	var old := EuroProps.mat("wood_old")
	var k := _k(s, 0, 0)
	# Vách khai thác bốn tầng khoét vào sườn đồi: từng khối đã cắt, mép so le, có chỗ mới cạy ra.
	isl.tag("vach_mo")
	const BH := 2.5
	for t in 4:
		var z0 := -13.0 - t * 3.3
		var hw := 15.5 + t * 1.2
		var x := -hw
		while x < hw:
			var w := s.rng.randf_range(1.5, 3.2)
			var hh := BH + s.rng.randf_range(-0.16, 0.14) - (s.rng.randf_range(0.5, 1.1) if s.rng.randf() < 0.13 else 0.0)
			var jut := s.rng.randf_range(-0.42, 0.42)
			var dep := 4.2 if t < 3 else 8.0
			var y0 := t * BH - 0.5
			var m: Material = dk if s.rng.randf() < 0.3 else sl
			# Đá phiến tách lớp: mỗi khối gồm hai ba phiến dày lệch nhau.
			var n := 2 + s.rng.randi() % 2
			var yy := y0
			for q in n:
				var lh := (hh + 0.5) / n
				k.box(m, Vector3(w - 0.03, lh + 0.02, dep), Vector3(x + w * 0.5, yy + lh * 0.5, z0 - dep * 0.5 + jut + s.rng.randf_range(-0.1, 0.1)), 0.05)
				yy += lh
			k.col(Vector3(w, hh + 0.5, dep), Vector3(x + w * 0.5, y0 + (hh + 0.5) * 0.5, z0 - dep * 0.5 + jut))
			x += w
	# Bậc đục trong đá lên tầng một.
	isl.tag("bac_da")
	var st := s._p(-10.4, -13.2)
	TownProps.steps(isl, s.ib, Vector3(st.x, _y0(s), st.y), s.yaw, 1.7, BH, sl)
	# Đống đá thải hai bên, phiến vụn dưới chân vách.
	_spoil(s, -20.5, -9.0, 5.4, 3.0, dk, 130)
	_spoil(s, 20.5, -10.5, 5.8, 3.5, dk, 150)
	_spoil(s, 21.0, 2.0, 3.6, 1.7, dk, 70)
	for i in 46:
		var q := Vector3(s.rng.randf_range(-15.0, 15.0), 0.03, s.rng.randf_range(-12.2, -10.6) if i % 2 == 0 else s.rng.randf_range(-12.4, 8.0))
		var sc := s.rng.randf_range(0.12, 0.36)
		s.sb.box(dk if i % 3 == 0 else sl, Vector3(sc * 1.8, sc * 0.3, sc * 1.2), Transform3D(k.bs * Basis.from_euler(Vector3(s.rng.randf_range(-0.2, 0.2), s.rng.randf() * TAU, s.rng.randf_range(-0.2, 0.2))), k.p(q.x, q.y, q.z)), 0.02)
	# Cần cẩu gỗ: cột cao, tay vươn, bánh xe đạp chân kéo tời, khối đá đang treo.
	isl.tag("can_cau")
	var c := _k(s, 6.5, -5.5)
	c.solid(Settlement.m_stone(), Vector3(1.8, 0.7, 1.8), Vector3(0, 0.0, 0))
	c.cyl(oak, Vector3(0, 0.2, 0), Vector3(0, 11.0, 0), 0.34, 0.24, 12)
	c.col_cyl(Vector3(0, 0, 0), 0.4, 6.0)
	for e: Array in [[4.6, 3.4], [5.2, -1.0], [0.6, 5.4]]:       # ba chân chống
		c.cyl(oak, Vector3(float(e[0]), -0.2, float(e[1])), Vector3(0, 9.4, 0), 0.17, 0.13, 9)
		c.col_cyl(Vector3(float(e[0]) * 0.94, 0, float(e[1]) * 0.94), 0.26, 2.0)
	var tip := Vector3(-7.4, 9.6, -3.2)
	c.beam(oak, Vector3(0, 2.4, 0), tip, 0.32, 0.4, 0.03)
	c.cyl(Settlement.m_rope(), Vector3(0, 10.8, 0), tip, 0.035, 0.035, 5, false)
	c.cyl(Settlement.m_rope(), Vector3(0, 10.8, 0), tip * 0.55 + Vector3(0, 1.1, 0), 0.03, 0.03, 5, false)
	for q: Vector3 in [tip, Vector3(0, 10.6, 0.3)]:
		c.cyl(old, q - Vector3(0, 0.1, 0.16), q + Vector3(0, -0.1, 0.16), 0.3, 0.3, 14)
	var hook := Vector3(tip.x, 5.0, tip.z)
	c.cyl(Settlement.m_rope(), tip, hook, 0.03, 0.03, 5, false)
	c.box(oak, Vector3(0.3, 0.45, 0.2), hook, 0.04)
	var blk := hook + Vector3(0, -2.2, 0)
	c.box(sl, Vector3(1.9, 0.9, 1.3), blk, 0.05, Basis(Vector3.UP, 0.3))
	for e: Array in [[-0.8, -0.5], [0.8, -0.5], [-0.8, 0.5], [0.8, 0.5]]:
		c.cyl(_iron(), hook - Vector3(0, 0.2, 0), blk + Basis(Vector3.UP, 0.3) * Vector3(float(e[0]), 0.45, float(e[1])), 0.022, 0.022, 5, false)
	_tread_wheel(s, c, Vector3(2.9, 2.35, 0.9))
	c.cyl(Settlement.m_rope(), Vector3(2.4, 2.4, 0.5), Vector3(0, 10.4, 0.3), 0.03, 0.03, 5, false)
	# Khối đá nằm chờ, xe trượt.
	for e: Array in [[-1.6, -10.0, 0.2, 1.8, 0.8], [-4.6, -9.4, -0.3, 2.2, 1.0], [-1.9, -9.7, 0.0, 1.2, 0.6]]:
		isl.tag("khoi_da")
		var b := _k(s, float(e[0]), float(e[1]), float(e[2]))
		if e[3] == 1.2:
			b.box(sl, Vector3(1.2, 0.5, 0.9), Vector3(0, 1.05, -0.3), 0.05, Basis(Vector3.UP, 0.4))
			continue
		b.solid(sl, Vector3(float(e[3]), float(e[4]), 1.3), Vector3(0, float(e[4]) * 0.5, 0), 0.05)
	# Đường ray gỗ và thùng goòng chạy ra cổng.
	isl.tag("duong_ray")
	for x: float in [-7.9, -7.0]:
		k.beam(old, Vector3(x, 0.1, -9.0), Vector3(x, 0.1, 20.0), 0.12, 0.14, 0.01)
	for i in 27:
		k.box(oak, Vector3(1.5, 0.1, 0.18), Vector3(-7.45, 0.02, -8.6 + i * 1.06), 0.02)
	isl.tag("goong")
	var gw := _k(s, -7.45, 6.0)
	gw.box(old, Vector3(1.15, 0.7, 1.9), Vector3(0, 0.95, 0), 0.03)
	gw.box(_iron(), Vector3(1.2, 0.07, 1.95), Vector3(0, 1.24, 0))
	gw.box(_iron(), Vector3(1.2, 0.07, 1.95), Vector3(0, 0.72, 0))
	for sx: float in [-0.45, 0.45]:
		for sz: float in [-0.6, 0.6]:
			gw.cyl(oak, Vector3(sx - 0.05, 0.4, sz), Vector3(sx + 0.05, 0.4, sz), 0.24, 0.24, 12)
	for i in 12:
		gw.box(sl, Vector3(0.42, 0.09, 0.3), Vector3(s.rng.randf_range(-0.35, 0.35), 1.28 + i * 0.025, s.rng.randf_range(-0.7, 0.7)), 0.01, Basis.from_euler(Vector3(s.rng.randf_range(-0.3, 0.3), s.rng.randf() * TAU, s.rng.randf_range(-0.3, 0.3))))
	gw.col(Vector3(1.3, 1.5, 2.0), Vector3(0, 0.7, 0))
	# Xưởng tách phiến: mái lợp đá một dốc, bốn cột, bên dưới là đá xếp đứng từng hàng.
	isl.tag("xuong_da")
	var w := _k(s, 13.5, 8.6, -PI * 0.5)
	for x: float in [-3.6, 0.0, 3.6]:
		w.box(oak, Vector3(0.22, 3.1, 0.22), Vector3(x, 1.45, 1.9), 0.02)
		w.box(oak, Vector3(0.22, 2.3, 0.22), Vector3(x, 1.05, -1.9), 0.02)
		w.beam(oak, Vector3(x, 2.2, -2.3), Vector3(x, 3.15, 2.4), 0.14, 0.18)
		w.col(Vector3(0.26, 3.0, 0.26), Vector3(x, 1.45, 1.9))
	w.beam(EuroProps.mat("slate"), Vector3(0, 2.34, -2.5), Vector3(0, 3.33, 2.6), 8.4, 0.12, 0.02)
	var rs := BoxShape3D.new()
	rs.size = Vector3(8.4, 0.2, 5.2)
	isl._add_shape(rs, GeoKit.beam_xf(w.p(0, 2.34, -2.5), w.p(0, 3.33, 2.6)))
	w.solid(GeoKit.mat("stone_rubble"), Vector3(8.0, 2.3, 0.4), Vector3(0, 1.0, -2.2))
	for r in 3:
		_slates(s, w, Vector3(-2.7 + r * 2.4, 0.0, -1.1), 1.7, 22)
	for e: Array in [[-13.5, 10.8, 0.2], [-13.5, 12.2, 0.2], [10.6, 16.6, 1.4]]:
		isl.tag("phien_da")
		_slates(s, _k(s, float(e[0]), float(e[1]), float(e[2])), Vector3.ZERO, 3.2, 40)
	w.solid(old, Vector3(1.5, 0.42, 0.42), Vector3(2.2, 0.2, 0.9))
	# Nhà thợ, chòi cai mỏ, lán rèn đục.
	var hf := s._d(1, 0.1)
	isl._house(s._p(-17.6, 5.6), atan2(hf.x, hf.y), 6, 8, 1, true, 53)
	s.k.grindstone(Vector2(9.4, 2.6), 0.6)
	s.k.campfire(Vector2(3.6, 6.6))
	for i in 3:
		var a := 0.2 + i * 1.5
		s.k.log_seat(Vector2(3.6, 6.6) + Vector2.from_angle(a) * 2.3, OutpostKit.yaw_of(Vector2.from_angle(a)))
	s.k.barrel(Vector2(9.0, 13.2))
	s.k.cart(Vector2(-3.6, 15.0), 0.35)
	IsleSites._person(s.out, Vector2(1.2, -1.2), Vector2(0.4, 1.0), "villager", "Ông cai mỏ", [
		"Gõ một nhát mà nghe tiếng chuông là đá lành. Nghe tiếng bộp thì bỏ, trong ruột nó nứt rồi.",
		"Nửa số mái nhà ở các cảng phía bắc lợp bằng đá của đảo này. Ngói cháy được, đá phiến thì không."])
	IsleSites._person(s.out, Vector2(9.6, 8.4), Vector2(-1.0, 0.1), "villager", "Bác thợ tách phiến", [
		"Đục vào đúng thớ thì khối đá mở ra như lật trang sách. Lệch một ly là thành đá vụn.",
		"Mùa đông nước đóng băng trong khe tự tách đá giùm chúng tôi. Cũng có khi nó tách cả vách xuống đầu."])
	IsleSites._person(s.out, Vector2(8.8, -1.4), Vector2(0.3, 1.0), "sailor", "Anh đạp bánh xe", [
		"Hai người đạp trong bánh xe kéo được khối đá nặng bằng khẩu đại bác. Đạp cả ngày mà vẫn đứng nguyên một chỗ."])
	IsleSites._item(s.out, s.k.p3(Vector2(-7.45, 6.0), 1.2), "[F] Bới thùng goòng", 240, "Dưới lớp đá vụn là túi tiền công của ca đêm: +%s vàng.")
	IsleSites._item(s.out, s.k.p3(Vector2(-4.6, -8.7), 0.8), "[F] Xem hình khắc trên khối đá", 380, "Ai đó khắc hình một vịnh nhỏ với dấu thập lên đá, chưa kịp chở đi. Khe đá bên cạnh nhét ít tiền: +%s vàng.", "map")


## Dãy phiến đá mỏng dựng nghiêng dựa nhau, dài ln mét theo X.
static func _slates(s: IsleSites, k: EuroProps.K, at: Vector3, ln: float, n: int) -> void:
	for i in n:
		var h := s.rng.randf_range(0.5, 0.62)
		k.b.box(_slate(), Vector3(0.028, h, 0.36), Transform3D(k.bs * Basis(Vector3.BACK, 0.22 + s.rng.randf_range(-0.03, 0.03)), k.p(at.x - ln * 0.5 + (i + 0.5) * ln / n, at.y + h * 0.47, at.z + s.rng.randf_range(-0.03, 0.03))), 0.004)
	k.col(Vector3(ln, 0.6, 0.42), at + Vector3(0, 0.3, 0))


## Bánh xe đạp chân (tời của cần cẩu): hai vành gỗ, thanh bước ngang, nan. c = trục, trục dọc Z của khung.
static func _tread_wheel(s: IsleSites, k: EuroProps.K, c: Vector3) -> void:
	s.isl.tag("banh_xe_dap")
	var oak := EuroProps.mat("wood_dark")
	var old := EuroProps.mat("wood_old")
	const R := 2.0
	for sz: float in [-0.55, 0.55]:
		for i in 20:
			var a := TAU * i / 20.0
			var b := TAU * (i + 1) / 20.0
			k.beam(oak, c + Vector3(cos(a) * R, sin(a) * R, sz), c + Vector3(cos(b) * R, sin(b) * R, sz), 0.12, 0.2)
		for i in 4:
			var a := PI * i / 4.0 + 0.2
			k.beam(oak, c + Vector3(cos(a) * R, sin(a) * R, sz), c - Vector3(cos(a) * R, sin(a) * R, -sz), 0.1, 0.13)
	for i in 40:
		var a := TAU * i / 40.0
		k.box(old, Vector3(0.3, 0.05, 1.05), c + Vector3(cos(a) * (R - 0.02), sin(a) * (R - 0.02), 0), 0.01, Basis(Vector3.BACK, a + PI * 0.5))
	k.cyl(oak, c + Vector3(0, 0, -1.0), c + Vector3(0, 0, 1.0), 0.16, 0.16, 10)
	for sz: float in [-0.95, 0.95]:
		for sx: float in [-0.9, 0.9]:
			k.beam(oak, Vector3(c.x + sx, -0.2, c.z + sz), c + Vector3(0, 0, sz), 0.18, 0.18)
	k.col(Vector3(4.2, 4.4, 1.5), Vector3(c.x, 2.2, c.z))


# ================= Xóm vỏ tàu (Đảo Mắc Cạn) =================

static func _hull_maker(s: IsleSites, x: float, z: float, turn: float) -> SunkenKit.B:
	var o := SunkenKit.B.new(null, 0.0, 0.0)
	var isl := s.isl
	o.sink = func(sh: Shape3D, t: Transform3D) -> void: isl._add_shape(sh, t)
	var p := s._p(x, z)
	o.xf = Transform3D(Basis(Vector3.UP, s.yaw + turn), Vector3(p.x, _y0(s), p.y))
	o.b = s.ib
	return o


static func _hulk(s: IsleSites) -> void:
	var isl := s.isl
	var oak := EuroProps.mat("wood_dark")
	var old := EuroProps.mat("wood_old")
	var wood := Settlement.m_wood()
	const L := 31.0
	const HX := -0.5           # tâm tàu trong sân
	const HZ := -11.5
	const SINK := 1.15
	# Tàu buôn nằm dọc bãi, đáy lún trong cát. Trục tàu theo X của sân, mũi về +X; mạn quay vào sân là side = -1.
	isl.tag("vo_tau")
	var o := _hull_maker(s, HX, HZ, PI * 0.5)
	var opt := {"L": L, "B": 9.4, "D": 6.4, "rise": 1.5, "cols": 42, "rows": 14, "wall": 0.12, "ribs": 1.5, "stern": 0.78, "bilge": 0.42, "blunt": 0.42,
		"tint": Color(0.50, 0.40, 0.30), "rib_w": 0.2}
	opt["gap"] = func(t: float, v: float, side: float) -> bool:
		if side < 0.0 and absf(t - 0.5) < 0.037 and v > 0.2 and v < 0.6:
			return true            # cửa khoét ở mạn
		if side < 0.0 and v > 0.93 and absf(t - 0.655) < 0.04:
			return true            # lối từ cầu thang lên boong
		if v > 0.54 and v < 0.68:  # hàng cửa sổ (lỗ pháo cũ)
			for q: float in [0.2, 0.32, 0.42, 0.62, 0.74, 0.86]:
				if absf(t - q) < 0.012:
					return true
		return side > 0.0 and v > 0.5 and v < 0.86 and SunkenKit._plank_gone(t * 13.0, v * 9.0, side, 0.03)
	var tf := Transform3D(Basis(Vector3.BACK, 0.05), Vector3(0, -SINK, 0))
	SunkenKit._hull(o, tf, opt)
	var hp := func(t: float, v: float, side: float) -> Vector3: return tf * SunkenKit.hull_pt(opt, t, v, side)
	var w := func(p: Vector3) -> Vector3: return o.xf * p
	# Vách đuôi phẳng, ba cửa sổ phòng thuyền trưởng, bánh lái.
	for j in 13:
		var a: Vector3 = hp.call(0.004, j / 13.0, 1.0)
		var b: Vector3 = hp.call(0.004, j / 13.0, -1.0)
		var c: Vector3 = hp.call(0.004, (j + 1) / 13.0, 1.0)
		var d: Vector3 = hp.call(0.004, (j + 1) / 13.0, -1.0)
		var m0 := (a + b) * 0.5
		var m1 := (c + d) * 0.5
		var wd := maxf((a - b).length(), (c - d).length() * 0.96)
		o.block(wood if j % 3 else oak, Vector3(wd, m0.distance_to(m1) + 0.02, 0.14), Transform3D(tf.basis, (m0 + m1) * 0.5), 0.02)
	for x: float in [-1.9, 0.0, 1.9]:
		o.block(oak, Vector3(1.15, 1.25, 0.12), tf * Transform3D(Basis(), Vector3(x, 4.75, -L * 0.5 - 0.06)), 0.02, false)
		o.block(EuroProps.mat("glass"), Vector3(0.9, 1.0, 0.12), tf * Transform3D(Basis(), Vector3(x, 4.75, -L * 0.5 - 0.1)), 0.0, false)
		for q: float in [-0.15, 0.15]:
			o.block(oak, Vector3(0.05, 1.0, 0.05), tf * Transform3D(Basis(), Vector3(x + q, 4.75, -L * 0.5 - 0.17)), 0.0, false)
		o.block(oak, Vector3(0.9, 0.05, 0.05), tf * Transform3D(Basis(), Vector3(x, 4.75, -L * 0.5 - 0.17)), 0.0, false)
	o.block(oak, Vector3(8.0, 0.24, 0.3), tf * Transform3D(Basis(), Vector3(0, 3.85, -L * 0.5 - 0.1)), 0.03, false)
	o.block(oak, Vector3(0.2, 4.2, 1.2), tf * Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.2, 2.6, -L * 0.5 - 0.75)), 0.05)
	# Gờ gỗ chạy dọc mạn, thanh vịn trên cùng, sống mũi vươn ra.
	for v: float in [0.47, 0.72, 1.0]:
		for side: float in [-1.0, 1.0]:
			var prev: Vector3 = hp.call(0.01, v, side)
			for i in 22:
				var t := 0.01 + 0.985 * (i + 1) / 22.0
				var cur: Vector3 = hp.call(t, v, side)
				var mid := (prev + cur) * 0.5
				if not (v == 1.0 and side < 0.0 and absf(t - 0.67) < 0.05):
					s.ib.beam(oak, w.call(prev + Vector3(side * 0.05, 0, 0)), w.call(cur + Vector3(side * 0.05, 0, 0)), 0.16 if v < 1.0 else 0.26, 0.2 if v < 1.0 else 0.14, 0.02)
				prev = cur
	var stem := Vector3.INF
	for i in 9:
		var q: Vector3 = hp.call(0.996, i / 8.0, 1.0) + Vector3(0, 0, 0.12 + 0.05 * i)
		if stem != Vector3.INF:
			s.ib.beam(oak, w.call(stem), w.call(q), 0.34, 0.4, 0.03)
		stem = q
	s.ib.cyl(oak, w.call(tf * Vector3(0, 7.2, L * 0.5 - 2.5)), w.call(tf * Vector3(0, 10.2, L * 0.5 + 5.6)), 0.26, 0.15, 10)      # cần mũi
	# Sàn trong lòng tàu và boong trên.
	var fy := 0.55
	var fv := (fy + SINK) / 6.4
	var dv := 0.86
	var dy := dv * 6.4 - SINK
	for i in 15:
		var t := 0.14 + i * 0.05
		var hwf := absf((hp.call(t, fv, 1.0) as Vector3).x) - 0.2
		o.block(wood, Vector3(hwf * 2.0, 0.3, L * 0.05 + 0.02), Transform3D(Basis(), Vector3(0, fy - 0.15, (t - 0.5) * L)), 0.01)
	for i in 23:
		var t := 0.035 + i * 0.0405
		var hwd := minf(absf((hp.call(t - 0.02, dv, 1.0) as Vector3).x), absf((hp.call(t + 0.02, dv, 1.0) as Vector3).x)) - 0.12
		var yy: float = (hp.call(t, dv, 1.0) as Vector3).y * 0.0 + dy
		o.block(wood if i % 4 else old, Vector3(hwd * 2.0, 0.16, L * 0.0405 + 0.01), Transform3D(Basis(), Vector3(0, yy, (t - 0.5) * L)), 0.012)
		if i % 2 == 0:
			o.block(oak, Vector3(hwd * 2.0, 0.22, 0.2), Transform3D(Basis(), Vector3(0, yy - 0.18, (t - 0.5) * L)), 0.02, false)
	# Khối tránh cho người, thú, cây (vỏ tàu là lưới lõm, lưới chướng ngại không tự biết).
	for i in 7:
		var t := 0.09 + i * 0.137
		var hwm := absf((hp.call(t, 0.6, 1.0) as Vector3).x)
		if absf(t - 0.5) < 0.06:
			continue
		var nb := BoxShape3D.new()
		nb.size = Vector3(hwm * 2.0, 3.0, L * 0.137)
		isl._note_obstacle(nb, o.xf * Transform3D(Basis(), Vector3(0, 1.5, (t - 0.5) * L)))
	# Lều boong đuôi làm nhà, ống khói toả khói bếp.
	var kx := HX - L * 0.5 + 5.4
	var cab := _shed(s, "lau_lai", kx, HZ, PI * 0.5, 5.4, 6.2, 2.3, 1.5, GeoKit.mat("siding", Color(0.62, 0.54, 0.42)), GeoKit.mat("roof_shingle"), true, true, dy + 0.06)
	cab.cyl(_iron(), Vector3(-1.4, 2.6, -1.6), Vector3(-1.4, 4.7, -1.6), 0.13, 0.13, 10)
	cab.cyl(_iron(), Vector3(-1.4, 4.75, -1.6), Vector3(-1.4, 4.95, -1.6), 0.24, 0.02, 10)
	_smoke(s, cab.p(-1.4, 4.9, -1.6), 14, 0.7, 0.3)
	# Cột buồm cụt: sào phơi, dây kéo sang lầu lái và cọc trong sân; buồm cũ căng làm mái che.
	isl.tag("cot_buom_cut")
	var k := _k(s, HX, HZ)
	k.cyl(oak, Vector3(1.6, 0.2, 0), Vector3(1.6, 12.4, 0), 0.36, 0.26, 12)
	k.cyl(old, Vector3(1.62, 12.3, 0), Vector3(1.75, 12.9, 0.05), 0.2, 0.03, 7)
	k.cyl(oak, Vector3(-1.6, 9.6, -0.6), Vector3(4.6, 10.0, 0.7), 0.12, 0.1, 8)
	k.col_cyl(Vector3(1.6, 0.2, 0), 0.38, 12.0)
	_washing(s, k, Vector3(1.6, 7.7, 0.3), Vector3(-7.0, 7.6, 1.2), 7)
	for sz: float in [-1.0, 1.0]:
		for e: float in [-3.6, 5.8]:
			k.cyl(Settlement.m_rope(), Vector3(1.6, 11.6, 0), Vector3(e, dy + 1.0, sz * 4.1), 0.025, 0.025, 5, false)
	var g := TownProps.Geo.new()
	var sail := [Vector3(5.6, dy + 2.9, -2.6), Vector3(5.6, dy + 2.9, 2.6), Vector3(10.4, dy + 2.4, 1.9), Vector3(10.4, dy + 2.4, -1.9)]
	var smid := Vector3(8.0, dy + 2.35, 0)
	for i in 4:
		var a: Vector3 = sail[i]
		var b: Vector3 = sail[(i + 1) % 4]
		var n := (b - a).cross(smid - a).normalized()
		n = n if n.y > 0.0 else -n
		g.tri(a, b, smid, n, n, n, Vector2(0, 0), Vector2(1.6, 0), Vector2(0.8, 1.2))
		k.cyl(old, Vector3(a.x, dy, a.z), a + Vector3(0, 0.1, 0), 0.07, 0.055, 7)
	k.put(OutpostKit.m_cloth(0), g)
	s.k.crate_shape(_loc(s, k.p(8.6, dy + 0.08, -0.9)), 0.3, 0.8)
	s.k.barrel_shape(s.k.bt, _loc(s, k.p(7.4, dy + 0.08, -1.3)))
	s.k.barrel_shape(s.k.bt, _loc(s, k.p(7.0, dy + 0.08, 1.2)), 0.9)
	# Cầu thang gỗ từ sân lên boong.
	isl.tag("cau_thang")
	var x1 := HX + 0.655 * L - L * 0.5            # giữa chỗ trống trên lan can
	var zs := HZ + 5.45
	var ks := _k(s, 0, 0)
	var top := Vector3(x1 + 1.1, dy + 0.08, zs)
	var foot := Vector3(x1 + 8.6, 0.0, zs)
	for sz: float in [-0.7, 0.7]:
		ks.beam(oak, foot + Vector3(0.2, 0, sz), top + Vector3(0, -0.1, sz), 0.1, 0.34, 0.02)
		ks.beam(old, foot + Vector3(-0.2, 1.0, sz), top + Vector3(0, 0.95, sz), 0.07, 0.09, 0.01)
		for i in 5:
			var q := foot.lerp(top, (i + 0.4) / 4.6)
			ks.box(old, Vector3(0.08, 1.0, 0.08), q + Vector3(0, 0.45, sz))
	for i in 17:
		var q := foot.lerp(top, (i + 0.5) / 17.0)
		ks.box(wood, Vector3(0.36, 0.06, 1.4), q + Vector3(0, 0.02, 0), 0.01)
	var ramp := GeoKit.beam_xf(ks.p(foot.x + 0.35, -0.12, foot.z), ks.p(top.x, top.y - 0.1, top.z))
	var rb := BoxShape3D.new()
	rb.size = Vector3(1.4, 0.2, Vector3(foot.x + 0.35, 0, 0).distance_to(Vector3(top.x, top.y, 0)))
	isl._add_shape(rb, ramp)
	ks.solid(wood, Vector3(2.4, 0.14, 1.7), Vector3(x1 - 0.1, dy + 0.01, zs - 0.15), 0.01)
	for e: Array in [[-1.1, 0.6], [1.0, 0.6]]:
		ks.box(oak, Vector3(0.2, dy, 0.2), Vector3(x1 + float(e[0]), dy * 0.5 - 0.1, zs + float(e[1])), 0.02)
		ks.col(Vector3(0.24, dy, 0.24), Vector3(x1 + float(e[0]), dy * 0.5 - 0.1, zs + float(e[1])))
	# Cửa mạn: khung gỗ, dốc ván, màn vải vén một bên.
	isl.tag("cua_man")
	var dx := HX
	ks.box(oak, Vector3(0.24, 3.0, 0.4), Vector3(dx - 1.35, 1.55, HZ + 3.35), 0.02, Basis(Vector3.RIGHT, 0.32))
	ks.box(oak, Vector3(0.24, 3.0, 0.4), Vector3(dx + 1.35, 1.55, HZ + 3.35), 0.02, Basis(Vector3.RIGHT, 0.32))
	ks.box(oak, Vector3(3.1, 0.26, 0.4), Vector3(dx, 3.0, HZ + 3.85), 0.02)
	ks.box(OutpostKit.m_cloth(2), Vector3(0.7, 2.3, 0.06), Vector3(dx - 0.95, 1.75, HZ + 3.42), 0.02, Basis(Vector3.RIGHT, 0.3))
	var ra := ks.p(dx, 0.02, HZ + 5.6)
	var rc := ks.p(dx, fy + 0.02, HZ + 2.5)
	_rock_box(s, wood, Vector3(2.0, 0.16, ra.distance_to(rc)), Transform3D(GeoKit.beam_xf(ra, rc).basis, GeoKit.beam_xf(ra, rc).origin - Vector3(0, 0.08, 0)), true, 0.01)
	# Trong lòng tàu: bàn ăn, chỗ ngủ, thùng, đèn.
	isl.tag("do_trong_tau")
	var tin := ks.p(-6.4 + HX, fy, HZ - 0.3)
	s.k.table(_loc(s, tin), Basis(), 1.9, 1.0)
	ks.col(Vector3(1.9, 0.84, 1.0), Vector3(-6.4 + HX, fy + 0.42, HZ - 0.3))
	for e: Array in [[-7.0, 0.9], [-5.9, 0.95], [-6.6, -1.5]]:
		s.k.stool(_loc(s, ks.p(float(e[0]) + HX, fy, HZ + float(e[1]))))
	for i in 4:
		s.k.bedroll(_loc(s, ks.p(HX + 4.6 + i * 1.7, fy, HZ - 1.3)), Basis(Vector3.UP, 0.05 * (i - 1)), i)
	for e: Array in [[-9.0, -1.0], [-9.5, 0.2], [9.6, 1.0]]:
		s.k.barrel_shape(s.k.bt, _loc(s, ks.p(HX + float(e[0]), fy, HZ + float(e[1]))), 0.95)
		ks.col_cyl(Vector3(HX + float(e[0]), fy, HZ + float(e[1])), 0.36, 0.9)
	for x: float in [-6.4, 5.8]:
		s.k.lantern(_loc(s, ks.p(HX + x, fy + 2.35, HZ - 0.3)))
	# Cọc chống mạn cho tàu khỏi đổ.
	isl.tag("coc_chong")
	for t: float in [0.13, 0.27, 0.9]:
		var hitp: Vector3 = o.xf * (hp.call(t, 0.55, -1.0) as Vector3)
		var lx := (t - 0.5) * L + HX
		var base := ks.p(lx, -0.2, HZ + 6.7)
		s.ib.cyl(EuroProps.mat("bark"), base, hitp, 0.17, 0.14, 8)
		ks.col(Vector3(0.4, 1.8, 0.9), Vector3(lx, 0.8, HZ + 6.3))
	# Cát dạt quanh đáy tàu.
	for i in 12:
		var t := 0.06 + 0.88 * i / 11.0
		var hwb := absf((hp.call(t, 0.22, 1.0) as Vector3).x)
		for side: float in [-1.0, 1.0]:
			if side < 0.0 and absf(t - 0.5) < 0.1:
				continue
			var q := o.xf * Vector3(side * (hwb + 0.35), -0.12, (t - 0.5) * L)
			TownProps.put(s.ib, GeoKit.mat("dirt", Color(1.18, 1.04, 0.80)), TownProps.lathe("as2_cat", [Vector2(1.0, 0), Vector2(0.75, 0.3), Vector2(0.4, 0.75), Vector2(0, 1.0)], 10),
				Transform3D(Basis.from_scale(Vector3(s.rng.randf_range(1.5, 2.1), s.rng.randf_range(0.5, 0.85), s.rng.randf_range(1.5, 2.1))), q))
	# Hai nhà xuồng úp: vỏ xuồng làm mái trên tường đá thấp.
	_boat_house(s, -16.5, 6.5, 1.1)
	_boat_house(s, 15.5, 8.0, -1.0)
	# Sân: bếp chung, giàn lưới, xuồng, sào phơi, tượng mũi tàu dựng làm cột mốc.
	s.k.campfire(Vector2(-6.0, 2.4))
	for i in 3:
		var a := 0.4 + i * 1.9
		s.k.log_seat(Vector2(-6.0, 2.4) + Vector2.from_angle(a) * 2.4, OutpostKit.yaw_of(Vector2.from_angle(a)))
	s.k.awning(Vector2(6.4, 6.4), 0.2, 4.6, 3.4, 0)
	s.k.stack(Vector2(6.0, 5.9), 0.25)
	s.k.sacks(Vector2(7.9, 6.9))
	s.k.meat_rack(Vector2(-11.0, 13.0), 0.5)
	s.k.meat_rack(Vector2(-8.0, 14.4), 0.35)
	s.k.hammock(Vector2(11.6, 15.4), 0.7, 0)
	_boat(s, 12.6, -1.2, 1.2)
	_boat(s, 6.4, 15.6, 0.5, true)
	isl.tag("tuong_mui")
	var kf := _k(s, -4.6, 17.4, 0.3)
	kf.cyl(oak, Vector3(0, -0.4, 0), Vector3(0, 1.5, 0), 0.24, 0.2, 9)
	# Dáng người thật, phủ gỗ sơn bạc màu: một cô gái tạc từ thân cây, lưng còn dính khúc sống mũi.
	var lady := Human.create("villager", 4127, 1)
	lady.position = kf.p(0, 1.42, 0.05)
	lady.rotation.y = kf.yaw
	isl.add_child(lady)
	lady.play(Human.A_IDLE, 0.0)
	lady.anim.seek(0.4, true)
	lady.anim.active = false
	lady.process_mode = Node.PROCESS_MODE_DISABLED
	for mi: Node in lady.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = GeoKit.mat("wood_paint", Color(0.62, 0.60, 0.52))
		(mi as MeshInstance3D).visibility_range_end = 160.0
	kf.beam(oak, Vector3(0, 1.4, -0.34), Vector3(0, 3.1, -0.62), 0.3, 0.34, 0.04)
	kf.col_cyl(Vector3(0, -0.2, 0), 0.32, 3.2)
	IsleSites._person(s.out, Vector2(1.8, -1.6), Vector2(0.1, 1.0), "sailor", "Ông thuyền trưởng mắc cạn", [
		"Con Bà Đầm Biển Cả mắc cạn mười chín năm rồi. Lúc đầu chúng tôi định chờ thuỷ triều lên.",
		"Tàu không đi đâu được nữa, nhưng nó vẫn là tàu. Trên boong tôi vẫn đổi phiên trực, đừng cười."])
	IsleSites._person(s.out, Vector2(-8.6, 3.4), Vector2(1.0, -0.2), "villager", "Bà đầu bếp", [
		"Bếp này là bếp tàu tháo xuống. Nấu cho bốn mươi thuỷ thủ, giờ còn mười hai người, nồi thì vẫn cỡ cũ.",
		"Vào trong mà xem, mát lắm. Mưa thì hứng nước ở boong trên, khỏi đào giếng."])
	IsleSites._person(s.out, Vector2(-9.0, 11.6), Vector2(0.2, -1.0), "villager", "Cậu đan lưới", [
		"Cháu sinh ra trong phòng thuyền trưởng. Cháu chưa đi biển bao giờ, mà ai cũng bảo cháu lớn lên trên tàu."])
	IsleSites._item(s.out, s.k.p3(Vector2(6.0, 6.8), 0.8), "[F] Lục chồng hàng cứu từ khoang tàu", 230, "Đáy thùng còn túi tiền lương mười chín năm chưa phát: +%s vàng.")
	IsleSites._item(s.out, s.k.p3(Vector2(-4.6, 17.4), 1.3), "[F] Xem bệ tượng mũi tàu", 390, "Dưới bệ tượng là ống đồng đựng hải đồ của người lái cũ, quấn trong tấm vải bọc tiền: +%s vàng.", "map")


## Toạ độ đảo -> khung OutpostKit của nơi này.
static func _loc(s: IsleSites, p: Vector3) -> Vector3:
	return s.k.to_isl.affine_inverse() * p


## Nhà kho úp xuồng: tường đá thấp, vỏ xuồng lớn úp làm mái, đầu trước bịt ván có cửa.
static func _boat_house(s: IsleSites, x: float, z: float, turn: float) -> void:
	s.isl.tag("nha_xuong_up")
	var k := _k(s, x, z, turn)
	var st := GeoKit.mat("stone_rubble")
	for sx: float in [-1.55, 1.55]:
		k.solid(st, Vector3(0.45, 1.5, 5.4), Vector3(sx, 0.55, 0), 0.06)
	k.solid(st, Vector3(3.4, 1.5, 0.45), Vector3(0, 0.55, -2.6), 0.06)
	for sx: float in [-1.15, 1.15]:
		k.solid(EuroProps.mat("wood_old"), Vector3(0.95, 2.5, 0.12), Vector3(sx, 1.1, 2.55), 0.02)
	k.box(EuroProps.mat("wood_old"), Vector3(1.5, 0.75, 0.12), Vector3(0, 2.3, 2.55), 0.02)
	k.box(EuroProps.mat("hole"), Vector3(1.4, 1.95, 0.06), Vector3(0, 0.95, 2.42))
	k.col(Vector3(1.4, 2.4, 0.2), Vector3(0, 1.1, 2.42))
	k.box(EuroProps.mat("wood_dark"), Vector3(1.3, 1.9, 0.07), Vector3(1.05, 0.98, 3.0), 0.02, Basis(Vector3.UP, 1.1))
	var o := _hull_maker(s, x, z, turn)
	var opt := {"L": 7.6, "B": 3.9, "D": 1.75, "rise": 0.35, "cols": 18, "rows": 8, "wall": 0.05, "ribs": 0.0, "stern": 0.7, "bilge": 0.5, "blunt": 0.5, "clink": 0.03,
		"tint": Color(0.34, 0.31, 0.27), "solid": false}
	SunkenKit._hull(o, Transform3D(Basis(Vector3.BACK, PI), Vector3(0, 3.0, 0.3)), opt)
	k.col(Vector3(3.6, 1.2, 6.6), Vector3(0, 1.95, 0.2))


# ================= Tháp canh gãy =================

static func _broken_tower(s: IsleSites) -> void:
	var isl := s.isl
	var st := Settlement.m_ruin()
	var blk := Settlement.m_stone()
	var k := _k(s, 0.0, -7.5)
	const N := 22
	const R := 4.4
	const T := 1.05
	isl.tag("thap_gay")
	# Cao độ còn lại theo góc (0 = cửa, phía sân). Phía biển vỡ sâu, mép vỡ nham nhở.
	var tops: Array = []
	for i in N:
		var sa := wrapf(TAU * (i + 0.5) / N, -PI, PI)
		var a := absf(sa)
		# Vết nứt chẻ cả nửa trái mặt trước: đứng trong sân cũng thấy tháp gãy, vành răng chỉ còn một góc.
		var split := smoothstep(0.1, -0.95, sa) * 5.6 if sa < 0.1 else 0.0
		tops.append(maxf(1.4, lerpf(14.0, 1.4, smoothstep(1.15, 2.75, a)) - split) + (s.rng.randf_range(-0.7, 0.9) if a > 1.0 or split > 0.3 else 0.0))
	var ring := func(i: int, y: float) -> Transform3D:
		var a := TAU * (i + 0.5) / N
		var rr := R - 0.055 * y          # thân thuôn lên
		return Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * rr, y, cos(a) * rr))
	for i in N:
		var hgt: float = tops[i]
		var y := -0.6
		var door := i == 0 or i == N - 1
		if door:
			y = 2.5
		var row := 0
		while y < hgt - 0.02:
			var lh := minf(1.25, hgt - y)
			var xf: Transform3D = ring.call(i, y + lh * 0.5)
			var wd := 2.0 * (R + T * 0.5) * tan(PI / N) + 0.02
			var bz := s.rng.randf_range(-0.05, 0.05)
			var top_row := y + lh > hgt - 0.05 and hgt < 13.5
			k.box(st, Vector3(wd * (0.8 if top_row else 1.0), lh + 0.01, T), xf.origin + xf.basis * Vector3(s.rng.randf_range(-0.12, 0.12) if top_row else 0.0, 0, bz), 0.05, xf.basis)
			y += lh
			row += 1
		var base := 2.5 if door else -0.6
		var cxf: Transform3D = ring.call(i, (hgt + base) * 0.5)
		if hgt > base:
			var sh := BoxShape3D.new()
			sh.size = Vector3(2.0 * R * tan(PI / N) + 0.1, hgt - base, T)
			isl._add_shape(sh, Transform3D(k.bs * cxf.basis, k.p(cxf.origin.x, cxf.origin.y, cxf.origin.z)))
		if hgt > 6.4:                     # gờ đá ngang, lỗ châu mai
			var gx: Transform3D = ring.call(i, 6.0)
			k.box(blk, Vector3(1.5, 0.28, 0.3), gx.origin + gx.basis * Vector3(0, 0, T * 0.5 + 0.02), 0.04, gx.basis)
			if i % 4 == 2:
				var sx: Transform3D = ring.call(i, 4.3 + (i % 3) * 2.8)
				k.box(TownProps.mat("hole"), Vector3(0.2, 1.1, 0.1), sx.origin + sx.basis * Vector3(0, 0, T * 0.5 + 0.01), 0.0, sx.basis)
				k.box(blk, Vector3(0.6, 0.2, 0.22), sx.origin + sx.basis * Vector3(0, 0.66, T * 0.5), 0.03, sx.basis)
		if hgt > 13.4:                    # đỉnh còn nguyên: công xôn, lỗ bắn, răng tường
			var cx: Transform3D = ring.call(i, 12.7)
			k.box(blk, Vector3(0.45, 0.6, 0.9), cx.origin + cx.basis * Vector3(0, 0, T * 0.5 + 0.2), 0.05, cx.basis)
			var px: Transform3D = ring.call(i, 13.6)
			k.box(st, Vector3(1.6, 1.0, 0.5), px.origin + px.basis * Vector3(0, 0, T * 0.5 + 0.35), 0.05, px.basis)
			if i % 2 == 0:
				k.box(st, Vector3(0.95, 0.95, 0.5), px.origin + px.basis * Vector3(0, 0.95, T * 0.5 + 0.35), 0.07, px.basis)
	# Khung cửa đá, ngưỡng.
	for sx: float in [-1.0, 1.0]:
		k.box(blk, Vector3(0.34, 2.6, T + 0.14), Vector3(sx * 1.24, 1.2, R - 0.05), 0.04, Basis(Vector3.UP, sx * 0.14))
	k.box(blk, Vector3(3.0, 0.42, T + 0.2), Vector3(0, 2.66, R - 0.05), 0.05)
	k.box(blk, Vector3(2.3, 0.16, 1.3), Vector3(0, 0.02, R), 0.03)
	# Bậc thang đá xoắn theo vách trong, gãy cụt ở chiếu nghỉ.
	isl.tag("bac_xoan")
	for i in 17:
		var a := -0.62 - i * 0.135
		var y := 0.28 + i * 0.27
		var e := Vector3(sin(a) * 2.95, 0, cos(a) * 2.95)
		var bs := Basis(Vector3.UP, a)
		k.box(blk, Vector3(0.62, 0.3, 1.55), e + Vector3(0, y - 0.15, 0), 0.03, bs)
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.62, y + 0.2, 1.55)
		isl._add_shape(bx, Transform3D(k.bs * bs, k.p(e.x, y - (y + 0.2) * 0.5, e.z)))
		k.box(st, Vector3(0.6, y - 0.1, 1.45), e + Vector3(0, (y - 0.3) * 0.5, 0), 0.03, bs)
	# Mảng tường lớn sạt xuống sườn, nằm nghiêng, và vệt gạch đá đổ ra tới bãi.
	isl.tag("mang_tuong")
	var gp := s._p(-2.0, -21.0)
	var gy := func(x: float, z: float) -> float: return isl.ground_y(isl.position.x + x, isl.position.z + z)
	var gn := Vector3(gy.call(gp.x - 2.5, gp.y) - gy.call(gp.x + 2.5, gp.y), 5.0, gy.call(gp.x, gp.y - 2.5) - gy.call(gp.x, gp.y + 2.5)).normalized()
	var lay := Transform3D(Basis(Quaternion(Vector3.UP, gn)) * k.bs * Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.12), Vector3(gp.x, float(gy.call(gp.x, gp.y)) + 0.2, gp.y))
	for r in 4:
		for i in 6:
			if (r == 3 and i in [0, 5]) or (r == 0 and i == 5):
				continue
			var a := (i - 2.5) * TAU / N
			var c := Vector3(sin(a) * R, r * 1.25 - 1.9, cos(a) * R - R)
			_rock_box(s, st, Vector3(1.38, 1.22, T), lay * Transform3D(Basis(Vector3.UP, a), c), true, 0.08)
	# Mặt lưới đất thật (không phải hàm độ cao): sườn dốc chênh nhau cả mét, đá sẽ lơ lửng.
	var hold := func(p: Vector2) -> float: return isl.ground_y(isl.position.x + p.x, isl.position.z + p.y)
	for i in 74:
		var a := deg_to_rad(s.rng.randf_range(-128.0, -52.0))
		var d := 5.6 + 21.0 * s.rng.randf() * s.rng.randf_range(0.55, 1.0)
		var q := s._p(cos(a) * d, -7.5 + sin(a) * d)
		var h: float = hold.call(q)
		var sl := Vector3(hold.call(q - Vector2(1.0, 0)) - hold.call(q + Vector2(1.0, 0)), 2.0, hold.call(q - Vector2(0, 1.0)) - hold.call(q + Vector2(0, 1.0))).normalized()
		if h < -1.2 or sl.y < 0.72:            # dốc quá thì đá đã lăn xuống dưới
			continue
		var sc := s.rng.randf_range(0.35, 1.05)
		var xf := Transform3D(Basis(Quaternion(Vector3.UP, sl)) * Basis.from_euler(Vector3(s.rng.randf_range(-0.6, 0.6), s.rng.randf() * TAU, s.rng.randf_range(-0.6, 0.6))), Vector3(q.x, h + sc * 0.08, q.y))
		if sc > 0.75:
			isl.tag("da_do")
			_rock_box(s, st, Vector3(sc * 1.25, sc * 0.8, sc), xf, true, 0.1)
		else:
			s.ib.box(st, Vector3(sc * 1.2, sc * 0.7, sc), xf, 0.09)
	# Tường luỹ cũ hai bên, khẩu pháo gỉ, đạn.
	for e: Array in [[Vector2(-6.5, -5.4), Vector2(-14.6, -1.6), 1.9], [Vector2(-14.9, -0.8), Vector2(-14.9, 6.0), 1.2], [Vector2(6.5, -5.4), Vector2(12.6, -2.6), 1.5]]:
		TownProps.low_wall(isl, s.ib, s._p((e[0] as Vector2).x, (e[0] as Vector2).y), s._p((e[1] as Vector2).x, (e[1] as Vector2).y), float(e[2]), st)
	s.k.cannon(Vector2(12.6, -7.0), Vector2(0.5, -1.0).normalized())
	s.k.balls(Vector2(10.8, -5.2), 0.4)
	# Giỏ lửa báo hiệu trên cọc sắt.
	isl.tag("gio_lua")
	var kb := _k(s, -9.5, -8.6)
	kb.cyl(_iron(), Vector3(0, -0.2, 0), Vector3(0, 2.4, 0), 0.07, 0.06, 8)
	kb.lathe(TownProps.mat("soot"), "as2_gio_lua", [Vector2(0.1, 2.3), Vector2(0.34, 2.45), Vector2(0.46, 2.9), Vector2(0.4, 2.9), Vector2(0.28, 2.55), Vector2(0, 2.5)], 10, Vector3.ZERO)
	kb.col_cyl(Vector3(0, 0, 0), 0.16, 2.8)
	# Chỗ ở của ông lính già.
	s.k.hut(Vector2(8.6, 3.2), Vector2(-1, 0.25).normalized(), 4.2, 3.4)
	s.k.campfire(Vector2(1.6, 6.0))
	s.k.log_seat(Vector2(-0.8, 6.8), 1.4)
	s.k.log_seat(Vector2(2.4, 8.3), 0.2)
	s.k.barrel(Vector2(6.6, 7.0))
	TownProps.woodpile(isl, s.ib, s._p(-12.4, 4.4), s.yaw, 3.4, 1.0, 5, s.rng)
	# Ống nhòm đồng trên giá ba chân.
	isl.tag("ong_nhom")
	var kt := _k(s, -6.4, -12.6)
	for i in 3:
		var a := TAU * i / 3.0
		kt.cyl(EuroProps.mat("wood_dark"), Vector3(cos(a) * 0.42, -0.05, sin(a) * 0.42), Vector3(0, 1.3, 0), 0.03, 0.025, 6)
	kt.cyl(EuroProps.mat("bronze"), Vector3(0.05, 1.32, 0.45), Vector3(-0.02, 1.42, -0.2), 0.04, 0.05, 10)
	kt.cyl(EuroProps.mat("bronze"), Vector3(-0.02, 1.42, -0.2), Vector3(-0.08, 1.52, -0.8), 0.055, 0.065, 10)
	kt.col_cyl(Vector3(0, 0, 0), 0.4, 1.4)
	_cliffs(s)
	IsleSites._person(s.out, Vector2(3.6, 2.6), Vector2(-0.3, 1.0), "sailor", "Ông lính già giữ tháp", [
		"Tháp đổ đúng đêm tôi đổi phiên. Người trực thay tôi là thằng bạn thân. Từ đó tôi không đổi phiên cho ai nữa.",
		"Biển ăn vào chân vách mỗi năm một gang. Tôi đo cả rồi, tháp với tôi chắc đi cùng một lúc."])
	IsleSites._person(s.out, Vector2(-9.4, 1.6), Vector2(0.4, 1.0), "villager", "Cậu nhặt trứng chim", [
		"Hải âu đẻ ở mấy hốc đá dưới kia. Leo xuống thì dễ, leo lên mà không đánh rơi trứng mới khó.",
		"Đi quá bên kia đồi là thấy khói trại hải tặc. Cháu nhặt trứng bên này thôi."])
	IsleSites._item(s.out, s.k.p3(Vector2(12.6, -5.9), 0.6), "[F] Thò tay vào nòng pháo gỉ", 340, "Có người dùng nòng pháo làm chỗ cất tiền: +%s vàng.")
	IsleSites._item(s.out, s.k.p3(Vector2(-9.5, -8.6), 0.8), "[F] Bới tro dưới giỏ lửa", 430, "Trong lớp tro lẫn một hộp thiếc: bản vẽ các chỗ tuần tra cũ và tiền lương chưa lĩnh: +%s vàng.", "map")


# ================= Xóm hun khói (Hòn Khói Cá) =================

static func _smokers(s: IsleSites) -> void:
	var isl := s.isl
	var tar := _tar()
	var oak := EuroProps.mat("wood_dark")
	# Ba nhà đá của dân chài.
	var f := s._d(0, 1)
	var fy := atan2(f.x, f.y)
	for e: Array in [[-15.6, -13.6, 0.35, 21], [0.0, -18.4, 0.0, 34], [15.6, -13.6, -0.35, 47]]:
		isl._house(s._p(float(e[0]), float(e[1])), fy + float(e[2]), 6, 6, 1, true, int(e[3]))
	# Ba lò hun: nhà ván quét hắc ín, nóc có khe thoát khói, cửa mở thấy cá treo.
	for e: Array in [[-8.6, -4.6, 0.25], [8.2, -5.2, -0.2], [17.6, 0.6, -0.9]]:
		var k := _shed(s, "lo_hun", float(e[0]), float(e[1]), float(e[2]), 4.2, 5.0, 3.5, 2.7, tar, GeoKit.mat("roof_shingle", Color(0.42, 0.38, 0.34)), false, false)
		# Khe khói trên nóc.
		k.box(tar, Vector3(1.0, 0.75, 2.4), Vector3(0, 6.25, 0), 0.02)
		for i in 3:
			for sx: float in [-1.0, 1.0]:
				k.box(oak, Vector3(0.1, 0.12, 2.3), Vector3(sx * 0.52, 6.08 + i * 0.2, 0), 0.01, Basis(Vector3.BACK, sx * 0.6))
		EuroProps.gable(isl, s.ib, GeoKit.mat("roof_shingle", Color(0.42, 0.38, 0.34)), k.p(0, 6.6, 0), k.yaw, 1.7, 2.9, 0.55, false, oak)
		_smoke(s, k.p(0, 6.7, 0), 26, 1.25, 0.5)
		# Cửa: hốc tối, cá treo từng sào, than hồng dưới sàn.
		k.box(oak, Vector3(1.7, 2.4, 0.12), Vector3(0, 1.45, 2.52), 0.02)
		k.box(TownProps.mat("hole"), Vector3(1.4, 2.15, 0.1), Vector3(0, 1.38, 2.55))
		k.box(GeoKit.flat("as2_than", Color(1.0, 0.30, 0.06), 1.0, 0.0, 1.6), Vector3(0.9, 0.05, 0.05), Vector3(0, 0.42, 2.6))
		for r in 2:
			var yy := 2.3 - r * 0.85
			k.cyl(oak, Vector3(-0.72, yy, 2.68), Vector3(0.72, yy, 2.68), 0.025, 0.025, 6)
			for i in 6:
				_cod(s.sb, Transform3D(k.bs * Basis(Vector3.UP, s.rng.randf_range(-0.3, 0.3)), k.p(-0.58 + i * 0.23, yy - 0.02, 2.68)), s.rng.randf_range(0.5, 0.62), true)
		k.box(EuroProps.mat("wood_old"), Vector3(1.35, 2.2, 0.08), Vector3(1.16, 1.4, 3.1), 0.02, Basis(Vector3.UP, 1.15))
		k.box(EuroProps.mat("soot"), Vector3(1.9, 0.5, 0.03), Vector3(0, 2.95, 2.51))
		k.col(Vector3(1.6, 2.4, 0.3), Vector3(0, 1.4, 2.62))
		k.solid(Settlement.m_stone(), Vector3(1.6, 0.3, 0.6), Vector3(0, 0.08, 2.95))
	# Giàn phơi cá tuyết: khung chữ A cao, mỗi giàn mấy trăm con treo đuôi.
	_hjell(s, -17.0, 3.8, 0.12, 8.4)
	_hjell(s, -10.6, 10.6, PI * 0.5 + 0.08, 8.0)
	_hjell(s, 11.8, 10.8, PI * 0.5 - 0.1, 9.0)
	# Bàn mổ cá, thùng muối, xe.
	isl.tag("ban_mo_ca")
	var kt := _k(s, 3.4, 2.6, 0.2)
	kt.box(EuroProps.mat("wood_old"), Vector3(3.0, 0.1, 1.1), Vector3(0, 0.9, 0), 0.02)
	for sx: float in [-1.3, 1.3]:
		for sz: float in [-0.4, 0.4]:
			kt.box(oak, Vector3(0.12, 0.95, 0.12), Vector3(sx, 0.42, sz))
	kt.col(Vector3(3.0, 0.95, 1.1), Vector3(0, 0.47, 0))
	for i in 9:
		TownKit.fish(s.sb, Transform3D(kt.bs * Basis(Vector3.UP, s.rng.randf_range(-0.6, 0.6) + (PI if i % 3 == 0 else 0.0)) * Basis(Vector3.BACK, PI * 0.5), kt.p(-1.2 + i * 0.3, 0.99, s.rng.randf_range(-0.2, 0.2))), s.rng.randf_range(0.5, 0.7))
	for e: Vector2 in [Vector2(6.4, 2.0), Vector2(7.2, 2.7), Vector2(6.3, 3.3), Vector2(-3.6, -8.4), Vector2(-3.0, -7.5)]:
		s.k.barrel(e)
	s.k.stack(Vector2(-4.0, 3.6), 0.3)
	s.k.sacks(Vector2(-3.4, 6.4))
	s.k.cart(Vector2(13.2, -5.6), 0.5)
	TownProps.woodpile(isl, s.ib, s._p(-14.4, -5.2), s.yaw + 0.25, 4.4, 1.1, 6, s.rng)
	TownProps.woodpile(isl, s.ib, s._p(3.4, -10.4), s.yaw + PI * 0.5, 4.0, 1.0, 5, s.rng)
	# Bến: xuồng kéo lên bãi, lưới vắt trên cọc, phao và sọt.
	_boat(s, -6.6, 19.2, 0.15, true)
	_boat(s, 7.6, 18.8, -0.2)
	_boat(s, 11.6, 18.6, 0.25, true)
	isl.tag("luoi")
	var kn := _k(s, -13.4, 17.6, 0.3)
	for x: float in [-2.4, 0.0, 2.4]:
		kn.cyl(EuroProps.mat("bark"), Vector3(x, -0.4, 0), Vector3(x, 1.9, 0), 0.08, 0.07, 7)
	kn.cyl(EuroProps.mat("bark"), Vector3(-2.7, 1.85, 0), Vector3(2.7, 1.85, 0), 0.06, 0.06, 7)
	var net := GeoKit.flat("net", Color(0.30, 0.27, 0.22), 0.95, 0.0, 0.0, true)
	for i in 24:
		var x := -2.5 + i * 0.217
		kn.beam(net, Vector3(x, 1.9, 0.07), Vector3(x + s.rng.randf_range(-0.08, 0.08), 0.25, 0.55), 0.016, 0.016)
		kn.beam(net, Vector3(x, 1.9, -0.07), Vector3(x + s.rng.randf_range(-0.08, 0.08), 0.5, -0.4), 0.016, 0.016)
	for j in 9:
		var t := j / 8.0
		kn.beam(net, Vector3(-2.5, lerpf(1.85, 0.3, t), 0.07 + 0.47 * t), Vector3(2.5, lerpf(1.85, 0.3, t), 0.07 + 0.47 * t), 0.016, 0.016)
	kn.col(Vector3(5.2, 1.9, 0.8), Vector3(0, 0.9, 0.05))
	IsleSites._person(s.out, Vector2(-5.2, -1.0), Vector2(0.2, 1.0), "villager", "Bà coi lò", [
		"Gỗ sồi cho màu, gỗ bách xù cho mùi. Đốt nhầm gỗ thông là cá đắng như thuốc.",
		"Quần áo tôi giặt mấy cũng còn mùi khói. Chồng tôi đi biển về cứ theo mùi mà tìm nhà."])
	IsleSites._person(s.out, Vector2(3.0, 4.4), Vector2(0.1, -1.0), "villager", "Chú mổ cá", [
		"Đầu để nấu súp, gan để thắp đèn, bong bóng để làm keo. Con cá tuyết không bỏ thứ gì.",
		"Một sào cá khô đổi được một thùng bột. Tàu đi xa nào cũng phải ghé."])
	IsleSites._person(s.out, Vector2(10.4, 14.4), Vector2(-0.3, -1.0), "villager", "Cô treo cá", [
		"Buộc đuôi từng đôi rồi vắt lên sào, gió làm nốt phần còn lại. Ba tháng sau cứng như thanh củi.",
		"Mèo trên đảo béo hơn người."])
	IsleSites._person(s.out, Vector2(-3.6, 14.0), Vector2(0.4, 1.0), "sailor", "Anh chèo thuyền", [
		"Sương dày thì cứ hít một hơi. Ngửi thấy khói bên nào thì chèo về bên đó."])
	IsleSites._item(s.out, s.k.p3(Vector2(-4.0, 3.6), 0.8), "[F] Lục thùng cá khô", 220, "Giữa hai lớp cá khô là gói tiền bọc vải dầu: +%s vàng.")
	IsleSites._item(s.out, s.k.p3(Vector2(13.2, -5.6), 0.8), "[F] Lục xe chở củi", 300, "Dưới bó củi bách xù có tấm da vẽ đường vào một bãi vắng, gói kèm ít bạc: +%s vàng.", "map")


## Một con cá mổ phơi khô, treo đuôi ở gốc xf, dài L; dark = đã hun khói.
static func _cod(b: GeoKit.Batch, xf: Transform3D, L: float, dark := false) -> void:
	var m := GeoKit.flat("as2_ca_hun", Color(0.45, 0.25, 0.10), 0.55) if dark else GeoKit.flat("as2_ca_kho", Color(0.62, 0.54, 0.40), 0.8)
	TownProps.put(b, m, TownProps.lathe("as2_cod", [Vector2(0.16, 0.0), Vector2(0.03, -0.13), Vector2(0.11, -0.45), Vector2(0.15, -0.72), Vector2(0.09, -0.92), Vector2(0.0, -1.0)], 6),
		Transform3D(xf.basis * Basis.from_scale(Vector3(L * 0.95, L, L * 0.34)), xf.origin))


## Giàn phơi cá: ba khung chữ A cao 4 m, sào dọc sáu tầng, cá treo từng đôi. Chạy dọc Z của khung, dài ln.
static func _hjell(s: IsleSites, x: float, z: float, turn: float, ln: float) -> void:
	s.isl.tag("gian_ca")
	var k := _k(s, x, z, turn)
	var bark := EuroProps.mat("bark")
	const H := 4.1
	const HW := 1.75
	for i in 3:
		var zz := (i - 1) * (ln * 0.5 - 0.3)
		for sx: float in [-1.0, 1.0]:
			k.cyl(bark, Vector3(sx * HW, -0.35, zz), Vector3(-sx * 0.16, H + 0.4, zz), 0.1, 0.07, 7)
			k.col_cyl(Vector3(sx * (HW - 0.1), 0, zz), 0.16, 1.6)
		k.cyl(bark, Vector3(-HW * 0.72, 1.15, zz), Vector3(HW * 0.72, 1.15, zz), 0.055, 0.055, 6)
	# Giằng chéo dọc giàn.
	for sx: float in [-1.0, 1.0]:
		k.cyl(bark, Vector3(sx * HW, 0.1, -ln * 0.5 + 0.3), Vector3(sx * 0.6, 2.9, -0.2), 0.05, 0.045, 6)
	k.cyl(bark, Vector3(0, H, -ln * 0.5 - 0.2), Vector3(0, H, ln * 0.5 + 0.2), 0.07, 0.06, 7)
	var big := GeoKit.Batch.new(k.o)
	for t in 3:
		var y := 1.75 + t * 0.95
		var xw := HW * (1.0 - (y + 0.35) / (H + 0.75)) + 0.12
		for sx: float in [-1.0, 1.0]:
			k.cyl(bark, Vector3(sx * xw, y, -ln * 0.5), Vector3(sx * xw, y, ln * 0.5), 0.045, 0.04, 6)
			var n := int(ln / 0.2)
			for i in n:
				if s.rng.randf() < 0.07:
					continue
				var at := k.p(sx * xw + (0.07 if i % 2 == 0 else -0.07), y + 0.02, -ln * 0.5 + (i + 0.5) * ln / n)
				_cod(big, Transform3D(k.bs * Basis(Vector3.UP, PI * 0.5 + s.rng.randf_range(-0.35, 0.35)), at), s.rng.randf_range(0.55, 0.78))
	big.flush(s.isl, "Hjell", 420.0, true)
	k.col(Vector3(2.2, 1.6, ln - 0.6), Vector3(0, 2.0, 0))
