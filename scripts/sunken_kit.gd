class_name SunkenKit
extends RefCounted
## Các kiểu chỗ lặn ngoài xác tàu thường (AH12), bối cảnh châu Âu và châu Mỹ: đền Hy Lạp chìm, đền bậc Trung Mỹ kèm
## xuồng độc mộc, tàu chiến Âu gãy đôi, tàu buôn lật úp (chui vào lòng được), thuyền dài Bắc Âu, cảng thuộc địa chìm,
## hang san hô, bãi xương cá voi. DiveSite gọi build(self) khi def có "kind"; phần cát, cá, rong, ánh sáng vẫn do DiveSite lo.
##
## Luật chung: khối nhìn thấy có va chạm (trừ chi tiết nhỏ gắn trên khối đặc); cửa và lối đi rộng từ 2 m; chỗ kín nào
## cũng có ít nhất hai lối ra, lòng tàu úp có thêm túi khí để lấy hơi (site.air). site.doors = [điểm ngoài, điểm trong]... để bài thử bơi vào, bơi ra.

const STONE := Color(0.84, 0.82, 0.74)
const MARBLE := Color(0.90, 0.88, 0.82)
const BONE := Color(0.92, 0.88, 0.76)
const WOOD := Color(0.42, 0.33, 0.24)


## Bộ dựng của một chỗ lặn: gom hình theo vật liệu, thêm va chạm vào chính DiveSite (StaticBody3D).
class B:
	var s: DiveSite                    # null = dựng trên cạn (scripts/small_isles.gd): va chạm đi qua sink
	var sink := Callable()             # (Shape3D, Transform3D trong khung của xf)
	var b := GeoKit.Batch.new()
	var rng := RandomNumberGenerator.new()
	var xf := Transform3D()            # khung của công trình trong toạ độ điểm lặn
	var lo := Vector3.ONE * INF        # hộp bao (khung công trình) cho cá né
	var hi := Vector3.ONE * -INF
	var insts := {}                    # khoá hình + vật liệu -> [Mesh, Material, [Transform3D trong khung điểm lặn]]

	func _init(site: DiveSite, yaw: float, y: float) -> void:
		s = site
		rng.seed = int(site.def.get("seed", 1)) * 7 + 3 if site != null else 1
		xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(0, y, 0))

	func grow(p: Vector3, m := 0.0) -> void:
		lo = lo.min(p - Vector3.ONE * m)
		hi = hi.max(p + Vector3.ONE * m)

	## Cao độ đáy tại (x, z) của khung, tính theo khung.
	func floor_at(x: float, z: float) -> float:
		var p := xf * Vector3(x, 0, z)
		return s._h(p.x, p.z) - xf.origin.y

	func shape(sh: Shape3D, t: Transform3D) -> void:
		if s == null:
			sink.call(sh, xf * t)
			return
		var cs := CollisionShape3D.new()
		cs.shape = sh
		cs.transform = xf * t
		s.add_child(cs)
		var bb := (xf * t) * _bounds(sh)
		s.solid_rects.append(Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z))

	func _bounds(sh: Shape3D) -> AABB:
		if sh is BoxShape3D:
			return AABB((sh as BoxShape3D).size * -0.5, (sh as BoxShape3D).size)
		if sh is CylinderShape3D:
			var c := sh as CylinderShape3D
			return AABB(Vector3(-c.radius, -c.height * 0.5, -c.radius), Vector3(c.radius * 2.0, c.height, c.radius * 2.0))
		var pts: PackedVector3Array = (sh as ConvexPolygonShape3D).points if sh is ConvexPolygonShape3D else ((sh as ConcavePolygonShape3D).get_faces() if sh is ConcavePolygonShape3D else PackedVector3Array())
		if pts.is_empty():
			return AABB()
		var bb := AABB(pts[0], Vector3.ZERO)
		for p: Vector3 in pts:
			bb = bb.expand(p)
		return bb

	func block(m: Material, size: Vector3, t: Transform3D, bevel := 0.05, solid := true) -> void:
		b.box(m, size, xf * t, bevel)
		if solid:
			var bx := BoxShape3D.new()
			bx.size = size
			shape(bx, t)
			for i in 8:
				grow(t * (size * 0.5 * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)))

	## Trụ tròn a -> b (khung công trình), có va chạm.
	func post(m: Material, p: Vector3, q: Vector3, r0: float, r1: float, seg := 12, solid := true) -> void:
		b.cyl(m, xf * p, xf * q, r0, r1, seg, true)
		if solid:
			var cy := CylinderShape3D.new()
			cy.radius = maxf(r0, r1)
			cy.height = p.distance_to(q)
			var y := (q - p).normalized()
			var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
			shape(cy, Transform3D(Basis(x, y, x.cross(y)), (p + q) * 0.5))
			grow(p, cy.radius)
			grow(q, cy.radius)

	## Ống trơn liền khối theo đường điểm (xương, rễ): pts trong khung công trình, sec[i] = (nửa ngang, nửa cao).
	## Va chạm là các trụ nối đốt (ẩn).
	func tube(m: Material, pts: Array, sec: Array, seg := 10, solid := true) -> void:
		var n := pts.size()
		var g: Array = []
		var gn: Array = []
		var run := 0.0
		var runs: Array = []
		for i in n:
			var d: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
			var x := d.cross(Vector3.UP)
			x = (Vector3.RIGHT if x.length() < 0.05 else x).normalized()
			var y := x.cross(d)
			var row: Array = []
			var rn: Array = []
			var e: Vector2 = sec[i]
			for j in seg:
				var a := TAU * j / float(seg)
				row.append((pts[i] as Vector3) + x * cos(a) * e.x + y * sin(a) * e.y)
				rn.append((x * cos(a) * e.y + y * sin(a) * e.x).normalized())
			g.append(row)
			gn.append(rn)
			if i > 0:
				run += (pts[i] as Vector3).distance_to(pts[i - 1])
			runs.append(run)
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var uv := PackedVector2Array()
		for i2 in n - 1:
			for j2 in seg:
				var k := (j2 + 1) % seg
				for c: Array in [[i2, j2, 0], [i2 + 1, j2, 0], [i2 + 1, k, 1], [i2, j2, 0], [i2 + 1, k, 1], [i2, k, 1]]:
					v.append(g[c[0]][c[1]])
					nn.append(gn[c[0]][c[1]])
					uv.append(Vector2((j2 + int(c[2])) * 0.12, runs[c[0]]))
		for cap: int in [0, n - 1]:
			var dn := ((pts[0] as Vector3) - (pts[1] as Vector3)).normalized() if cap == 0 else ((pts[n - 1] as Vector3) - (pts[n - 2] as Vector3)).normalized()
			for j3 in seg:
				for q: Vector3 in [pts[cap], g[cap][j3], g[cap][(j3 + 1) % seg]]:
					v.append(q)
					nn.append(dn)
					uv.append(Vector2(q.x, q.z))
		skin(m, v, nn, uv, false)
		if solid:
			for i4 in n - 1:
				var p0: Vector3 = pts[i4]
				var p1: Vector3 = pts[i4 + 1]
				var cy := CylinderShape3D.new()
				var r0: Vector2 = sec[i4]
				cy.radius = (r0.x + r0.y) * 0.5
				cy.height = p0.distance_to(p1)
				var yy := (p1 - p0).normalized()
				var xx := yy.cross(Vector3.FORWARD if absf(yy.z) < 0.9 else Vector3.RIGHT).normalized()
				shape(cy, Transform3D(Basis(xx, yy, xx.cross(yy)), (p0 + p1) * 0.5))
				grow(p0, cy.radius)
				grow(p1, cy.radius)

	## Hình lặp lại nhiều (đá tảng, cột): gom theo hình + vật liệu, vẽ bằng MultiMesh.
	func model(me: Mesh, t: Transform3D, m: Material) -> void:
		var k := "%d_%d" % [me.get_instance_id(), m.get_instance_id()]
		if not insts.has(k):
			insts[k] = [me, m, []]
		(insts[k][2] as Array).append(xf * t)

	## Đá tảng có va chạm lồi. s = bán kính.
	func boulder(m: Material, p: Vector3, r: float, squash := 1.0, free := true) -> void:
		var v := rng.randi() % 8
		var bs := Basis(Vector3.UP, rng.randf() * TAU)
		if free:
			bs = bs * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))
		var t := Transform3D(bs, p)
		var sc := Vector3(r, r * squash, r)
		model(GeoKit.rock_mesh(v), t * Transform3D(Basis.from_scale(sc), Vector3.ZERO), m)
		var src := SeaFlora._rock_shape(v, 1.0)
		var pts := PackedVector3Array()
		for q: Vector3 in src.points:
			pts.append(q * sc)
		var sh := ConvexPolygonShape3D.new()
		sh.points = pts
		shape(sh, t)
		grow(p, r * 0.9)

	## Mặt cong tự do: tam giác [đỉnh], pháp tuyến, uv mét. Va chạm hai mặt.
	func skin(m: Material, v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, solid := true) -> void:
		for i in range(0, v.size(), 3):
			# Godot: mặt trước là chiều kim đồng hồ. Ngược với pháp tuyến thì đổi hai đỉnh.
			if (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).dot(n[i]) > 0.0:
				var a := v[i + 1]
				v[i + 1] = v[i + 2]
				v[i + 2] = a
				var b2 := uv[i + 1]
				uv[i + 1] = uv[i + 2]
				uv[i + 2] = b2
		b._add("p%d" % m.get_instance_id(), m, [v, n, uv], xf, 1)
		if solid:
			var sh := ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(v)
			shape(sh, Transform3D())
			for p: Vector3 in v:
				grow(p)

	func to_site(p: Vector3) -> Vector3:
		return xf * p

	func door(outside: Vector3, inside: Vector3) -> void:
		s.doors.append([s.to_global(xf * outside), s.to_global(xf * inside)])

	func chest(p: Vector3, yaw: float) -> void:
		s.chest_spots.append([xf * p, yaw + xf.basis.get_euler().y])

	## Túi khí: tâm mặt nước trong túi, bán kính, cao tới trần.
	func pocket(p: Vector3, r: float, hgt: float) -> void:
		s.air.append([s.to_global(xf * p), r, hgt])

	func done(vis := 260.0) -> void:
		var mi := b.flush(s._content, "Ruin", vis, false)
		if mi != null:
			var stony := str(s.def.get("kind", "")) in ["temple", "pyramid", "harbour", "cave", "whale"]
			mi.material_overlay = DiveSite.moss_stone() if stony else DiveSite.moss_mat()
		for q: Array in insts.values():
			var cs: Array = []
			cs.resize((q[2] as Array).size())
			cs.fill(Color.WHITE)
			var mmi := s._multimesh(q[0], q[1], q[2], cs)
			if q[1] is ShaderMaterial:
				mmi.layers = 2             # vật liệu dưới nước đã tự có lớp bám và vân nắng
			else:
				mmi.material_overlay = DiveSite.moss_stone()
		s.set_box(xf, lo, hi)


static func build(site: DiveSite) -> void:
	match str(site.def.get("kind", "")):
		"temple": _temple(site)
		"pyramid": _pyramid(site)
		"warship": _warship(site)
		"capsized": _capsized(site)
		"longship": _longship(site)
		"harbour": _harbour(site)
		"cave": _cave(site)
		"whale": _whale(site)


static func stone(name := "stone_old", tint := STONE, scale := 1.0) -> Material:
	return GeoKit.mat(name, tint, scale)


## Đá, xương mặt nhẵn (không có mạch xây) theo ảnh đá tự nhiên.
static func smooth(key: String, tint: Color, uv := 0.5, bump := 0.5) -> Material:
	var fresh := not Island._mats.has(key)
	var m := GeoKit.rock_mat(key, tint)
	if fresh:
		m.uv1_scale = Vector3.ONE * uv
		m.normal_scale = bump
		m.roughness = 0.82
	return m


static func _base_y(site: DiveSite, r: float) -> float:
	# Mức cao trung bình của đáy dưới chân công trình.
	var y := 0.0
	var n := 0
	for i in 5:
		for j in 5:
			y += site._h((i - 2) * r * 0.5, (j - 2) * r * 0.5)
			n += 1
	return y / n


static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static var _parts := {}


static func _part(key: String, maker: Callable) -> Mesh:
	if not _parts.has(key):
		_parts[key] = maker.call()
	return _parts[key]


# ================= ĐỀN HY LẠP =================

## Cột Doric: 20 rãnh dọc, thân hơi phình, đầu cột tròn đỡ phiến vuông. Cao 1 đơn vị trụ (thân), bán kính 1.
static func _fluted(h0: float, h1: float, broken: float, sd: int) -> Mesh:
	return _part("flute_%.2f_%.2f_%.2f_%d" % [h0, h1, broken, sd], func() -> Mesh:
		var st := _st()
		var rows := 4
		var seg := 80
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var tilt := rng.randf_range(0.10, 0.28) * broken
		var ta := rng.randf() * TAU
		var g: Array = []
		for i in rows + 1:
			var t := i / float(rows)
			var y := lerpf(h0, h1, t)
			var r := 0.52 * (1.0 - 0.20 * pow(y / 6.4, 1.4))
			var row: Array = []
			for j in seg:
				var a := TAU * j / float(seg)
				var fl := absf(sin(a * 10.0))
				var rr := r * (1.0 - 0.055 * (1.0 - pow(1.0 - fl, 2.0)))
				var yy := y
				if i == rows and broken > 0.0:
					yy += cos(a - ta) * tilt * 1.6 + 0.09 * sin(a * 5.0 + sd) + 0.05 * sin(a * 13.0)
				row.append(Vector3(cos(a) * rr, yy, sin(a) * rr))
			g.append(row)
		for i2 in rows:
			for j2 in seg:
				var k := (j2 + 1) % seg
				for v: Vector3 in [g[i2][j2], g[i2 + 1][k], g[i2 + 1][j2], g[i2][j2], g[i2][k], g[i2 + 1][k]]:
					st.set_uv(Vector2(v.x + v.z, v.y))
					st.add_vertex(v)
		for cap: Array in [[g[rows], 1.0], [g[0], -1.0]]:
			var c := Vector3.ZERO
			for v2: Vector3 in cap[0]:
				c += v2
			c /= seg
			for j3 in seg:
				var a3: Vector3 = cap[0][j3]
				var b3: Vector3 = cap[0][(j3 + 1) % seg]
				st.set_smooth_group(-1)
				for v3: Vector3 in ([c, a3, b3] if float(cap[1]) > 0.0 else [c, b3, a3]):
					st.set_uv(Vector2(v3.x, v3.z))
					st.add_vertex(v3)
			st.set_smooth_group(0)
		st.generate_normals()
		return st.commit())


static func _temple(site: DiveSite) -> void:
	var o := B.new(site, float(site.def.get("yaw", 0.6)), _base_y(site, 16.0) + 0.15)
	var mb := smooth("sea_marble", Color(0.98, 0.96, 0.90), 0.35, 0.45)
	var pv := stone("stone_paving", MARBLE)
	# Ba bậc thềm, chân ăn sâu xuống cát.
	for i in 3:
		var w := 15.4 - i * 0.9
		var d := 26.2 - i * 0.9
		var h := 3.2 if i == 0 else 0.42
		o.block(mb, Vector3(w, h, d), Transform3D(Basis(), Vector3(0, 0.42 * (i + 1) - h * 0.5, 0)), 0.05)
	o.block(pv, Vector3(13.0, 0.06, 23.8), Transform3D(Basis(), Vector3(0, 1.28, 0)), 0.02)
	var top := 1.31
	var H := 6.4
	var cols: Array = []
	for i2 in 9:
		for sx: float in [-1.0, 1.0]:
			cols.append([Vector3(sx * 5.8, top, -10.8 + i2 * 2.7), i2, sx])
	for i3 in range(1, 5):
		for sz: float in [-1.0, 1.0]:
			cols.append([Vector3(-5.8 + i3 * 2.32, top, sz * 10.8), 0 if sz < 0.0 else 8, 0.0])
	var standing := {}
	for c: Array in cols:
		var p: Vector3 = c[0]
		var row: int = c[1]
		# Mặt trước (z+) còn nguyên; càng về sau càng đổ, bên trái đổ nhiều hơn.
		var chance := 0.0 if row >= 7 else (0.35 if p.x > 0.0 else 0.62)
		if row == 0:
			chance = 0.7
		if o.rng.randf() >= chance:
			_column(o, mb, p, H)
			standing["%.1f_%.1f" % [p.x, p.z]] = true
			continue
		var stub := o.rng.randf_range(0.8, 3.4)
		o.model(_fluted(0.0, 3.2, 1.0, 1 + (o.rng.randi() % 4)), Transform3D(Basis(Vector3.UP, o.rng.randf() * TAU) * Basis.from_scale(Vector3(1, stub / 3.2, 1)), p), mb)
		_col_shape(o, p, stub, 0.52)
		# Trống cột lăn ra ngoài.
		var out := Vector3(signf(p.x) if absf(p.x) > 5.0 else 0.0, 0, signf(p.z) if absf(p.z) > 10.0 else 0.0)
		var n := o.rng.randi_range(1, 3)
		for k in n:
			var q := p + out.rotated(Vector3.UP, o.rng.randf_range(-0.3, 0.3)) * (2.9 + k * 1.75)
			var fy := maxf(o.floor_at(q.x, q.z), -3.0)
			var ln := o.rng.randf_range(1.1, 1.6)
			var dir := Vector3(0, 0, 1).rotated(Vector3.UP, o.rng.randf_range(-0.6, 0.6)) if absf(out.x) > 0.5 else Vector3(1, 0, 0).rotated(Vector3.UP, o.rng.randf_range(-0.6, 0.6))
			var at := Vector3(q.x, fy + 0.34, q.z)
			var bs := Basis(dir.cross(Vector3.UP), dir, Vector3.UP).orthonormalized()
			o.model(_fluted(0.0, 1.4, 0.6, 7 + k), Transform3D(bs * Basis.from_scale(Vector3(1, ln / 1.4, 1)), at - dir * ln * 0.5), mb)
			var cy := CylinderShape3D.new()
			cy.radius = 0.5
			cy.height = ln
			o.shape(cy, Transform3D(bs, at))
			o.grow(at, 0.8)
	# Dầm ngang: chỉ có ở chỗ hai cột kề nhau còn đứng.
	var yb := top + H + 0.62
	var pairs: Array = []
	for i4 in 8:
		for sx2: float in [-5.8, 5.8]:
			pairs.append([Vector3(sx2, 0, -10.8 + i4 * 2.7), Vector3(sx2, 0, -10.8 + (i4 + 1) * 2.7)])
	for i5 in 5:
		for sz2: float in [-10.8, 10.8]:
			pairs.append([Vector3(-5.8 + i5 * 2.32, 0, sz2), Vector3(-5.8 + (i5 + 1) * 2.32, 0, sz2)])
	for pr: Array in pairs:
		var a: Vector3 = pr[0]
		var b2: Vector3 = pr[1]
		if not (standing.has("%.1f_%.1f" % [a.x, a.z]) and standing.has("%.1f_%.1f" % [b2.x, b2.z])):
			continue
		var mid := (a + b2) * 0.5
		var ln2 := a.distance_to(b2)
		var along_x := absf(b2.x - a.x) > 0.5
		var bs2 := Basis(Vector3.UP, PI * 0.5) if along_x else Basis()
		o.block(mb, Vector3(0.86, 0.66, ln2 + 0.02), Transform3D(bs2, mid + Vector3(0, yb + 0.33, 0)), 0.03)
		o.block(mb, Vector3(0.80, 0.60, ln2 + 0.02), Transform3D(bs2, mid + Vector3(0, yb + 0.97, 0)), 0.03)
		o.block(mb, Vector3(1.30, 0.22, ln2 + 0.02), Transform3D(bs2, mid + Vector3(0, yb + 1.40, 0)), 0.04)
		for k2 in 2:
			# Ba gờ dọc của dải trang trí.
			var off := (k2 - 0.5) * ln2 * 0.5
			for q2 in 3:
				var g := Vector3(off + (q2 - 1) * 0.17, 0, 0) if along_x else Vector3(0, 0, off + (q2 - 1) * 0.17)
				for f: float in [-1.0, 1.0]:
					var face := Vector3(0, 0, f * 0.42) if along_x else Vector3(f * 0.42, 0, 0)
					o.block(mb, Vector3(0.11, 0.50, 0.06) if along_x else Vector3(0.06, 0.50, 0.11), Transform3D(Basis(), mid + g + face + Vector3(0, yb + 0.97, 0)), 0.015, false)
	_pediment(o, mb, yb + 1.51)
	# Phòng thờ: ba bức tường, cửa trước rộng 3 m, tường sau thủng.
	var wl := mb
	var wh := 5.0
	for sx3: float in [-1.0, 1.0]:
		o.block(wl, Vector3(0.55, wh, 9.2), Transform3D(Basis(), Vector3(sx3 * 3.3, top + wh * 0.5, -0.6)), 0.04)
		o.block(wl, Vector3(1.55, wh, 0.55), Transform3D(Basis(), Vector3(sx3 * 2.28, top + wh * 0.5, 4.2)), 0.04)
	# Vết sập bên phải: hàng đá xếp giật cấp.
	o.block(wl, Vector3(2.4, wh, 0.55), Transform3D(Basis(), Vector3(-1.8, top + wh * 0.5, -5.3)), 0.04)
	o.block(wl, Vector3(1.0, 1.0, 0.55), Transform3D(Basis(), Vector3(2.55, top + 0.5, -5.3)), 0.04)
	o.block(mb, Vector3(4.1, 0.55, 0.75), Transform3D(Basis(), Vector3(0, top + 4.3, 4.2)), 0.04)
	for i6 in 4:
		o.block(mb, Vector3(o.rng.randf_range(0.7, 1.2), 0.5, 0.6), Transform3D(Basis(Vector3.UP, o.rng.randf() * TAU), Vector3(1.9 + i6 * 0.7, top + 0.22, -6.6 - (i6 % 2) * 1.1)), 0.05)
	for z: float in [-3.4, -0.6, 2.2]:
		o.block(mb, Vector3(7.1, 0.45, 0.5), Transform3D(Basis(), Vector3(0, top + wh + 0.22, z)), 0.03)
	for sl: Vector2 in [Vector2(-1.7, -2.0), Vector2(1.6, 0.8), Vector2(-1.6, 0.8)]:
		o.block(pv, Vector3(3.2, 0.16, 2.6), Transform3D(Basis(), Vector3(sl.x, top + wh + 0.53, sl.y)), 0.03)
	# Thần Biển cầm đinh ba trên bệ; rương nằm sau bệ.
	o.block(mb, Vector3(2.0, 1.1, 1.6), Transform3D(Basis(), Vector3(0, top + 0.55, -2.6)), 0.06)
	o.block(mb, Vector3(2.2, 0.16, 1.8), Transform3D(Basis(), Vector3(0, top + 1.14, -2.6)), 0.04)
	o.model(statue(), Transform3D(Basis.from_scale(Vector3.ONE * 1.55), Vector3(0, top + 1.2, -2.6)), mb)
	_col_shape(o, Vector3(0, top + 1.2, -2.6), 3.0, 0.62)
	o.chest(Vector3(0.0, top - 0.02 + 0.1, -4.25), 0.0)
	for i7 in 9:
		var ap := Vector3(o.rng.randf_range(-2.7, 2.7), top + 0.13, o.rng.randf_range(0.3, 3.4))
		o.model(SeaKit.mesh("v_binh_dai"), Transform3D(Basis(Vector3.UP, o.rng.randf() * TAU) * Basis(Vector3.RIGHT, 1.45), ap), SeaKit.solid_mat("gom"))
	o.door(Vector3(0, top + 1.6, 14.5), Vector3(0, top + 1.6, 0.0))
	o.door(Vector3(0.0, top + 2.4, -13.6), Vector3(0.7, top + 2.3, -3.9))
	o.done()


static func _clay() -> Material:
	return GeoKit.flat("sea_clay", Color(0.62, 0.36, 0.24), 0.9)


static func _col_shape(o: B, p: Vector3, h: float, r: float) -> void:
	var cy := CylinderShape3D.new()
	cy.radius = r
	cy.height = h
	o.shape(cy, Transform3D(Basis(), p + Vector3(0, h * 0.5, 0)))
	o.grow(p, r)
	o.grow(p + Vector3(0, h, 0), r)


static func _column(o: B, m: Material, p: Vector3, h: float) -> void:
	o.model(_fluted(0.0, 6.4, 0.0, 1), Transform3D(Basis(Vector3.UP, o.rng.randi() % 20 * TAU / 20.0), p), m)
	_col_shape(o, p, h, 0.52)
	o.post(m, p + Vector3(0, h - 0.02, 0), p + Vector3(0, h + 0.28, 0), 0.43, 0.72, 20, false)
	o.block(m, Vector3(1.5, 0.34, 1.5), Transform3D(Basis(), p + Vector3(0, h + 0.45, 0)), 0.03)


## Trán tường tam giác ở mặt trước, có gờ mái và phù điêu tròn.
static func _pediment(o: B, m: Material, y: float) -> void:
	var W := 6.5
	var R := 2.3
	var z := 10.8
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	for f: float in [1.0, -1.0]:
		var zz := z + f * 0.30
		var tri := [Vector3(-W, y, zz), Vector3(0, y + R, zz), Vector3(W, y, zz)] if f > 0.0 else [Vector3(W, y, zz), Vector3(0, y + R, zz), Vector3(-W, y, zz)]
		for p: Vector3 in tri:
			v.append(p)
			n.append(Vector3(0, 0, f))
			uv.append(Vector2(p.x, p.y))
	o.skin(m, v, n, uv)
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * (W + 0.35), y + 0.02, z)
		var c := Vector3(0, y + R + 0.16, z)
		var ln := a.distance_to(c)
		var bs := Basis(Vector3(0, 0, 1), atan2(c.y - a.y, c.x - a.x))
		o.block(m, Vector3(ln, 0.30, 1.35), Transform3D(bs, (a + c) * 0.5), 0.04)
	o.block(m, Vector3(W * 2.0 + 0.7, 0.16, 1.25), Transform3D(Basis(), Vector3(0, y + 0.06, z)), 0.03)
	# Phù điêu: khiên tròn giữa hai con cá heo cách điệu.
	o.post(m, Vector3(0, y + 0.95, z + 0.28), Vector3(0, y + 0.95, z + 0.44), 0.62, 0.55, 24, false)
	for sx2: float in [-1.0, 1.0]:
		for i in 7:
			var t := i / 6.0
			var p2 := Vector3(sx2 * (1.2 + t * 2.5), y + 0.42 + sin(t * PI) * 0.42 * (1.0 - t * 0.5), z + 0.34)
			o.model(_blob(), Transform3D(Basis.from_scale(Vector3(0.40, 0.26, 0.16) * (1.0 - 0.75 * absf(t - 0.3))), p2), m)


static func _blob() -> Mesh:
	return _part("blob", func() -> Mesh:
		var st := _st()
		SeaCreatures._ellip(st, Transform3D(), Vector3.ONE, func(_d: Vector3) -> Color: return Color.WHITE, 8, 14)
		st.generate_normals()
		return st.commit())


## Tượng Thần Biển (cao ~2,9): áo choàng xếp nếp, râu dài, tay phải giơ đinh ba.
static func statue() -> Mesh:
	return _part("statue", func() -> Mesh:
		var st := _st()
		var w := func(_d: Vector3) -> Color: return Color.WHITE
		# Thân dưới: áo xếp nếp.
		var g: Array = []
		var seg := 48
		for i in 15:
			var t := i / 14.0
			var row: Array = []
			for j in seg:
				var a := TAU * j / float(seg)
				var r := lerpf(0.42, 0.27, pow(t, 0.7)) + 0.05 * sin(PI * t)
				var fold := 0.034 * sin(a * 11.0 + sin(t * 5.0) * 1.2) * (1.0 - t * 0.55) + 0.02 * sin(a * 5.0 - t * 4.0)
				row.append([Vector3(cos(a) * (r + fold) * 1.12, t * 1.50, sin(a) * (r + fold) * 0.92), Color.WHITE, Vector2(a, t), Vector2.ZERO])
			g.append(row)
		g.reverse()
		SeaCreatures._grid(st, g, true)
		# Ngực, bụng, vai, cổ, đầu.
		SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0, 1.62, 0)), Vector3(0.29, 0.30, 0.21), w, 10, 16)
		SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0, 1.92, 0.02)), Vector3(0.36, 0.27, 0.23), w, 10, 16)
		for sx: float in [1.0, -1.0]:
			SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0.13 * sx, 1.94, 0.15)), Vector3(0.16, 0.11, 0.09), w, 8, 12)
			SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0.36 * sx, 2.05, 0.0)), Vector3(0.13, 0.13, 0.13), w, 8, 12)
		SeaCreatures._pipe(st, [Vector3(0, 2.08, 0), Vector3(0, 2.30, 0.02)], [0.12, 0.10], Color.WHITE, Color.WHITE, 0, 0, 0, 12)
		SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0, 2.44, 0.03)), Vector3(0.135, 0.185, 0.155), w, 12, 16)
		SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0, 2.44, 0.19)), Vector3(0.026, 0.055, 0.035), w, 6, 8)
		for i2 in 26:
			# Tóc xoăn quanh đầu, râu xoăn dưới cằm.
			var a2 := i2 * 2.4
			var y2 := 0.95 - i2 / 26.0 * 1.0
			var rr := sqrt(maxf(0.0, 1.0 - y2 * y2))
			var d := Vector3(cos(a2) * rr, y2, sin(a2) * rr)
			if d.z > 0.45:
				continue
			SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0, 2.46, 0.01) + d * Vector3(0.145, 0.19, 0.165)), Vector3.ONE * 0.052, w, 5, 7)
		for i3 in 15:
			var u := (i3 % 5 - 2) / 2.0
			var v := i3 / 5
			SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(u * 0.085 * (1.0 - v * 0.25), 2.32 - v * 0.075, 0.150 + 0.02 * v - absf(u) * 0.05)), Vector3(0.036, 0.055, 0.040), w, 5, 7)
		for i4 in 9:
			# Vòng vương miện.
			var a4 := PI * 1.15 * (i4 / 8.0 - 0.5) + PI * 0.5
			SeaCreatures._pipe(st, [Vector3(cos(a4) * 0.150, 2.53, 0.03 + sin(a4) * 0.170), Vector3(cos(a4) * 0.165, 2.68, 0.03 + sin(a4) * 0.185)], [0.024, 0.006], Color.WHITE, Color.WHITE, 0, 0, 0, 5)
		# Tay phải giơ cao cầm đinh ba, tay trái đỡ vạt áo.
		SeaCreatures._pipe(st, [Vector3(-0.38, 2.06, 0.0), Vector3(-0.66, 2.02, 0.10), Vector3(-0.72, 2.40, 0.20)], [0.105, 0.085, 0.060], Color.WHITE, Color.WHITE, 0, 0, 0, 10)
		SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(-0.72, 2.46, 0.21)), Vector3(0.075, 0.075, 0.075), w, 7, 10)
		SeaCreatures._pipe(st, [Vector3(0.38, 2.06, 0.0), Vector3(0.52, 1.72, 0.06), Vector3(0.40, 1.46, 0.28)], [0.105, 0.085, 0.060], Color.WHITE, Color.WHITE, 0, 0, 0, 10)
		SeaCreatures._pipe(st, [Vector3(0.40, 1.50, 0.26), Vector3(0.44, 1.05, 0.30), Vector3(0.40, 0.45, 0.26)], [0.10, 0.12, 0.05], Color.WHITE, Color.WHITE, 0, 0, 0, 9)
		SeaCreatures._pipe(st, [Vector3(0.34, 2.10, 0.10), Vector3(0.0, 1.80, 0.27), Vector3(-0.30, 1.52, 0.16)], [0.07, 0.085, 0.07], Color.WHITE, Color.WHITE, 0, 0, 0, 9)
		SeaCreatures._pipe(st, [Vector3(-0.72, 0.02, 0.21), Vector3(-0.72, 3.0, 0.21)], [0.032, 0.030], Color.WHITE, Color.WHITE, 0, 0, 0, 8)
		SeaCreatures._pipe(st, [Vector3(-0.92, 3.0, 0.21), Vector3(-0.52, 3.0, 0.21)], [0.032, 0.032], Color.WHITE, Color.WHITE, 0, 0, 0, 7)
		for x: float in [-0.92, -0.72, -0.52]:
			SeaCreatures._pipe(st, [Vector3(x, 2.98, 0.21), Vector3(x, 3.26, 0.21), Vector3(x, 3.40, 0.21)], [0.026, 0.024, 0.003], Color.WHITE, Color.WHITE, 0, 0, 0, 6)
		st.generate_normals()
		return st.commit())


# ================= ĐỀN BẬC TRUNG MỸ =================

static func _pyramid(site: DiveSite) -> void:
	var o := B.new(site, float(site.def.get("yaw", 0.3)), _base_y(site, 14.0) + 0.1)
	var m := stone("stone_wall", Color(0.80, 0.77, 0.66), 1.2)
	var m2 := stone("stone_old", Color(0.78, 0.74, 0.62))
	var tiers := 6
	var th := 1.1
	var half := func(i: int) -> float: return 11.0 - i * 1.28
	# Hành lang tầng trệt từ mặt sau vào phòng giữa (rộng 2,6; cao 3,3), giếng thông lên miếu trên đỉnh.
	for i in tiers:
		var h: float = half.call(i)
		var y0 := i * th
		var dy := th + (2.6 if i == 0 else 0.0)
		var yc := y0 + th * 0.5 - (1.3 if i == 0 else 0.0)
		if i < 3:
			for sx: float in [-1.0, 1.0]:
				o.block(m, Vector3(h - 1.3, dy, h - 2.6), Transform3D(Basis(), Vector3(sx * (h + 1.3) * 0.5, yc, -(h + 2.6) * 0.5)), 0.05)
				o.block(m, Vector3(h - 2.6, dy, 5.2), Transform3D(Basis(), Vector3(sx * (h + 2.6) * 0.5, yc, 0)), 0.05)
			o.block(m, Vector3(h * 2.0, dy, h - 2.6), Transform3D(Basis(), Vector3(0, yc, (h + 2.6) * 0.5)), 0.05)
		else:
			for sx2: float in [-1.0, 1.0]:
				o.block(m, Vector3(h - 1.15, dy, h * 2.0), Transform3D(Basis(), Vector3(sx2 * (h + 1.15) * 0.5, yc, 0)), 0.05)
				o.block(m, Vector3(2.3, dy, h - 1.15), Transform3D(Basis(), Vector3(0, yc, sx2 * (h + 1.15) * 0.5)), 0.05)
		# Gờ đá viền mỗi tầng.
		for sx3: float in [-1.0, 1.0]:
			o.block(m2, Vector3(0.30, 0.20, h * 2.0 + 0.24), Transform3D(Basis(), Vector3(sx3 * (h - 0.05), y0 + th - 0.08, 0)), 0.04, false)
			if sx3 > 0.0 or i > 2:
				o.block(m2, Vector3(h * 2.0 + 0.24, 0.20, 0.30), Transform3D(Basis(), Vector3(0, y0 + th - 0.08, sx3 * (h - 0.05))), 0.04, false)
			else:
				for q: float in [-1.0, 1.0]:
					o.block(m2, Vector3(h - 1.3, 0.20, 0.30), Transform3D(Basis(), Vector3(q * (h + 1.3) * 0.5, y0 + th - 0.08, -(h - 0.05))), 0.04, false)
	o.block(m2, Vector3(5.2, 0.5, 5.2), Transform3D(Basis(), Vector3(0, -0.20, 0)), 0.02)
	o.block(m2, Vector3(2.6, 0.5, 9.0), Transform3D(Basis(), Vector3(0, -0.22, -7.0)), 0.02)
	var topy := tiers * th
	# Cầu thang mặt trước, hai lan can dốc, đầu rắn lông vũ ở chân.
	var steps := 20
	var z0: float = half.call(5)
	var z1 := 12.6
	for s in steps:
		var y := topy * (s + 1) / steps
		var z := lerpf(z1, z0, (s + 0.5) / steps)
		o.block(m2, Vector3(4.0, topy / steps + 0.35, (z1 - z0) / steps + 0.10), Transform3D(Basis(), Vector3(0, y - 0.32, z)), 0.03)
	for sx4: float in [-1.0, 1.0]:
		var a := Vector3(sx4 * 2.35, 0.25, z1 + 0.3)
		var b := Vector3(sx4 * 2.35, topy + 0.25, z0)
		o.block(m, Vector3(0.65, 0.95, a.distance_to(b)), Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5 - Vector3(0, 0.15, 0)), 0.06)
		_serpent(o, m2, Vector3(sx4 * 2.35, 0.35, z1 + 0.6))
	# Miếu trên đỉnh: hai cửa trước sau rộng 2,4 m, mái đá, diềm mái cao đục lỗ.
	var sy := topy
	for sx5: float in [-1.0, 1.0]:
		o.block(m, Vector3(0.7, 3.0, 4.4), Transform3D(Basis(), Vector3(sx5 * 3.0, sy + 1.5, 0)), 0.05)
		for sz: float in [-1.0, 1.0]:
			o.block(m, Vector3(1.5, 3.0, 0.6), Transform3D(Basis(), Vector3(sx5 * 1.95, sy + 1.5, sz * 1.9)), 0.05)
	o.block(m2, Vector3(7.2, 0.42, 5.0), Transform3D(Basis(), Vector3(0, sy + 3.2, 0)), 0.06)
	o.block(m, Vector3(6.4, 0.7, 4.2), Transform3D(Basis(), Vector3(0, sy + 3.75, 0)), 0.08)
	for i2 in 5:
		o.block(m2, Vector3(0.62, 1.5, 0.6), Transform3D(Basis(), Vector3(-2.4 + i2 * 1.2, sy + 4.8, 0)), 0.06)
	o.block(m2, Vector3(5.8, 0.4, 0.7), Transform3D(Basis(), Vector3(0, sy + 5.7, 0)), 0.06)
	# Bia đá khắc, đầu đá khổng lồ, ba xuồng độc mộc.
	for i3 in 3:
		var p := Vector3(-7.5 + i3 * 7.5, 0, 17.0 + (i3 % 2) * 2.0)
		p.y = o.floor_at(p.x, p.z)
		_stela(o, m2, p, 0.12 * (i3 - 1))
	var hp := Vector3(14.6, 0, 9.0)
	hp.y = o.floor_at(hp.x, hp.z) + 0.62
	o.model(_head(), Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.FORWARD, 0.16) * Basis.from_scale(Vector3.ONE * 1.35), hp), smooth("sea_basalt", Color(0.62, 0.62, 0.60), 0.5, 0.8))
	var hs := SphereShape3D.new()
	hs.radius = 1.45
	o.shape(hs, Transform3D(Basis(), hp + Vector3(0, 0.1, 0)))
	for c: Array in [[Vector3(-15.5, 0, 6.0), 0.5, 0.12], [Vector3(-17.0, 0, -4.0), -0.2, 1.9], [Vector3(10.5, 0, 17.5), 1.9, -0.25]]:
		var cp: Vector3 = c[0]
		cp.y = o.floor_at(cp.x, cp.z)
		_dugout(o, cp, c[1], c[2])
	o.chest(Vector3(1.75, 0.14, 1.75), -2.35)
	o.door(Vector3(0, 1.4, -14.0), Vector3(0, 1.5, -1.0))
	o.door(Vector3(0, sy + 1.4, 6.0), Vector3(0, sy + 1.4, 0.0))
	o.door(Vector3(0, sy + 1.4, 0.0), Vector3(0, 2.4, 0.0))
	o.done()


static func _serpent(o: B, m: Material, p: Vector3) -> void:
	o.block(m, Vector3(0.95, 0.75, 1.5), Transform3D(Basis(), p + Vector3(0, 0.45, 0.4)), 0.12)
	o.block(m, Vector3(0.80, 0.28, 1.1), Transform3D(Basis(Vector3.RIGHT, 0.22), p + Vector3(0, 0.02, 0.75)), 0.08)
	for sx: float in [-1.0, 1.0]:
		o.block(m, Vector3(0.16, 0.20, 0.22), Transform3D(Basis(), p + Vector3(sx * 0.42, 0.74, 0.75)), 0.06, false)
		for k in 3:
			o.block(m, Vector3(0.10, 0.24, 0.10), Transform3D(Basis(), p + Vector3(sx * (0.12 + k * 0.12), 0.06 + 0.03 * k, 1.17 - k * 0.05)), 0.03, false)
			o.block(m, Vector3(0.14, 0.52, 0.36), Transform3D(Basis(Vector3(0, 0, 1), -sx * (0.35 + k * 0.3)) * Basis(Vector3.RIGHT, -0.5), p + Vector3(sx * (0.25 + k * 0.16), 0.95 - k * 0.12, -0.10 - k * 0.06)), 0.04, false)


static func _stela(o: B, m: Material, p: Vector3, lean: float) -> void:
	var bs := Basis(Vector3(0, 0, 1), lean) * Basis(Vector3.RIGHT, -0.06)
	o.block(m, Vector3(1.25, 4.2, 0.42), Transform3D(bs, p + bs * Vector3(0, 1.5, 0)), 0.08)
	for r in 6:
		for c in 3:
			if (r * 3 + c * 5) % 7 == 0:
				continue
			o.block(m, Vector3(0.26, 0.34, 0.09), Transform3D(bs, p + bs * Vector3((c - 1) * 0.35, 0.75 + r * 0.44, 0.22)), 0.05, false)
			o.block(m, Vector3(0.12, 0.12, 0.06), Transform3D(bs, p + bs * Vector3((c - 1) * 0.35 + 0.03, 0.78 + r * 0.44, 0.28)), 0.03, false)


## Đầu đá khổng lồ kiểu Trung Mỹ: mũ ôm, má bầu, môi dày.
static func _head() -> Mesh:
	return _part("head", func() -> Mesh:
		var st := _st()
		var w := func(_d: Vector3) -> Color: return Color.WHITE
		SeaCreatures._ellip(st, Transform3D(), Vector3(0.92, 1.0, 0.92), w, 16, 24)
		SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0, 0.42, -0.04)), Vector3(1.0, 0.68, 1.0), w, 12, 24)
		SeaCreatures._pipe(st, [Vector3(-0.96, 0.36, 0.35), Vector3(-0.5, 0.36, 0.86), Vector3(0, 0.36, 0.99), Vector3(0.5, 0.36, 0.86), Vector3(0.96, 0.36, 0.35)], [0.10, 0.11, 0.11, 0.11, 0.10], Color.WHITE, Color.WHITE, 0, 0, 0, 8)
		SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0, -0.10, 0.92)), Vector3(0.24, 0.26, 0.20), w, 10, 14)
		for sx: float in [1.0, -1.0]:
			SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0.17 * sx, -0.20, 0.94)), Vector3(0.12, 0.10, 0.13), w, 8, 10)
			SeaCreatures._ellip(st, Transform3D(Basis(Vector3(0, 0, 1), -0.12 * sx), Vector3(0.38 * sx, 0.12, 0.82)), Vector3(0.21, 0.09, 0.09), w, 8, 12)
			SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0.36 * sx, 0.24, 0.84)), Vector3(0.25, 0.06, 0.11), w, 6, 12)
			SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0.52 * sx, -0.30, 0.66)), Vector3(0.28, 0.32, 0.24), w, 10, 12)
			SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0.96 * sx, 0.02, 0.08)), Vector3(0.11, 0.32, 0.20), w, 8, 10)
		SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0, -0.46, 0.83)), Vector3(0.36, 0.085, 0.14), w, 8, 14)
		SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0, -0.60, 0.79)), Vector3(0.32, 0.085, 0.14), w, 8, 14)
		st.generate_normals()
		return st.commit())


## Xuồng độc mộc đục từ một thân cây, dài 6,2 m.
static func _dugout(o: B, p: Vector3, yaw: float, roll: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), roll), p + Vector3(0, 0.05 if absf(roll) < 1.0 else 0.55, 0))
	_hull(o, t, {"L": 6.2, "B": 0.86, "D": 0.52, "rise": 0.16, "cols": 22, "rows": 5, "wall": 0.055, "bilge": 0.45, "tint": Color(0.38, 0.27, 0.17), "ribs": 0.0, "blunt": 0.35})


# ================= VỎ THUYỀN DỰNG TAY =================

## Vỏ thuyền ghép ván, có mặt trong mặt ngoài. Trục z dọc thân (đuôi -L/2, mũi +L/2), y = 0 ở đáy giữa thân.
## opt: L, B, D, rise (mũi đuôi vểnh), rows (hàng ván), cols, wall (dày), ribs (cách nhau, 0 = không), gap(Callable t, v, side) -> lỗ,
## stern (0 nhọn .. 1 vuông), bilge (nhỏ = đáy bẹt), clink (ván chồng mí), solid.
static func hull_pt(opt: Dictionary, t: float, v: float, side: float) -> Vector3:
	var L := float(opt["L"])
	var blunt := float(opt.get("blunt", 0.55))
	var a := t
	var stern := float(opt.get("stern", 0.0))
	var w := pow(maxf(0.0, sin(PI * clampf(a, 0.0, 1.0))), blunt)
	if stern > 0.0 and t < 0.5:
		w = maxf(w, lerpf(stern, 1.0, smoothstep(0.0, 0.42, t)))
	var e := absf(t * 2.0 - 1.0)
	var rise := float(opt.get("rise", 0.3)) * pow(e, 2.6)
	var keel := rise * (0.55 if stern <= 0.0 or t > 0.5 else 0.1)
	var top := float(opt["D"]) + rise
	var x := float(opt["B"]) * 0.5 * w * pow(v, float(opt.get("bilge", 0.5)))
	# "rake": mũi và đuôi vươn cong ra ngoài khi lên cao (thuyền dài Bắc Âu).
	var rake := float(opt.get("rake", 0.0)) * smoothstep(0.62, 1.0, e) * sin(v * 1.45) * signf(t - 0.5)
	return Vector3(side * x, lerpf(keel, top, v), (t - 0.5) * L + rake)


static func _hull(o: B, tf: Transform3D, opt: Dictionary) -> void:
	var cols: int = opt["cols"]
	var rows: int = opt["rows"]
	var wall := float(opt.get("wall", 0.07))
	var gap: Callable = opt.get("gap", Callable())
	var clink := float(opt.get("clink", 0.0))
	var tint: Color = opt.get("tint", WOOD)
	var mo := GeoKit.old_wood_mat("sunk_hull_%s" % tint.to_html(), tint, 0.5)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var solid := PackedVector3Array()
	for side: float in [1.0, -1.0]:
		var g: Array = []
		for j in rows + 1:
			var row: Array = []
			for i in cols + 1:
				var t := i / float(cols)
				var vv := j / float(rows)
				var p := hull_pt(opt, t, vv, side)
				var du := hull_pt(opt, minf(1.0, t + 0.01), vv, side) - hull_pt(opt, maxf(0.0, t - 0.01), vv, side)
				var dv := hull_pt(opt, t, minf(1.0, vv + 0.04), side) - hull_pt(opt, t, maxf(0.0, vv - 0.04), side)
				var nr := du.cross(dv) * side
				nr = nr.normalized() if nr.length() > 1e-6 else Vector3(side, 0, 0)
				if nr.x * side < 0.0:
					nr = -nr
				row.append([p, nr])
			g.append(row)
		var hole := func(i: int, j: int) -> bool:
			if i < 0 or j < 0 or i >= cols or j >= rows:
				return true
			return gap.is_valid() and bool(gap.call((i + 0.5) / cols, (j + 0.5) / rows, side))
		for j2 in rows:
			for i2 in cols:
				if hole.call(i2, j2):
					continue
				var q: Array = [g[j2][i2], g[j2][i2 + 1], g[j2 + 1][i2 + 1], g[j2 + 1][i2]]
				# Ván chồng mí: mép dưới nhô ra hơn mép trên.
				var oo := [clink, clink, 0.0, 0.0]
				var out: Array = []
				var inn: Array = []
				for k in 4:
					var pp: Vector3 = q[k][0]
					var nn: Vector3 = q[k][1]
					out.append(pp + nn * float(oo[k]))
					inn.append(pp - nn * wall)
				var u0 := (i2 / float(cols)) * float(opt["L"])
				var u1 := ((i2 + 1) / float(cols)) * float(opt["L"])
				var v0 := j2 * 0.37 + side * 3.0
				var uvs := [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v0 + 0.3), Vector2(u0, v0 + 0.3)]
				var tri: Array = [0, 1, 2, 0, 2, 3] if side < 0.0 else [0, 2, 1, 0, 3, 2]
				for k2: int in tri:
					v.append(tf * (out[k2] as Vector3))
					n.append(tf.basis * (q[k2][1] as Vector3))
					uv.append(uvs[k2])
					solid.append(tf * (out[k2] as Vector3))
				tri.reverse()
				for k3: int in tri:
					v.append(tf * (inn[k3] as Vector3))
					n.append(tf.basis * -(q[k3][1] as Vector3))
					uv.append(uvs[k3])
				# Bề dày ở mép lỗ và mép trên.
				for ed: Array in [[0, 1, i2, j2 - 1], [1, 2, i2 + 1, j2], [2, 3, i2, j2 + 1], [3, 0, i2 - 1, j2]]:
					if int(ed[3]) < 0 or not hole.call(ed[2], ed[3]):
						if not (clink > 0.0 and int(ed[3]) == j2 - 1 and j2 > 0):
							continue
					var a: Vector3 = out[ed[0]]
					var b: Vector3 = out[ed[1]]
					var c: Vector3 = inn[ed[1]]
					var d: Vector3 = inn[ed[0]]
					var en := (b - a).cross(c - a).normalized()
					var mid := ((out[0] as Vector3) + (out[2] as Vector3)) * 0.5
					if en.dot((a + b) * 0.5 - mid) < 0.0:
						en = -en
					var ord: Array = [a, b, c, a, c, d]
					if (b - a).cross(c - a).dot(en) > 0.0:
						ord = [a, c, b, a, d, c]
					for p2: Vector3 in ord:
						v.append(tf * p2)
						n.append(tf.basis * en)
						uv.append(Vector2(p2.z, p2.y))
	o.skin(mo, v, n, uv, false)
	if bool(opt.get("solid", true)):
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(solid)
		o.shape(sh, Transform3D())
	for p3: Vector3 in solid:
		o.grow(p3)
	# Sườn: đi sát mặt trong từ đáy lên mép.
	var step := float(opt.get("ribs", 1.1))
	var mr := GeoKit.old_wood_mat("sunk_rib", Color(0.34, 0.27, 0.20), 0.6)
	if step > 0.0:
		var nrib := int(float(opt["L"]) * 0.88 / step)
		var rw := float(opt.get("rib_w", 0.14))
		for r in nrib:
			var t2 := 0.06 + 0.88 * (r + 0.5) / nrib
			for side2: float in [1.0, -1.0]:
				var prev := Vector3.INF
				for k4 in 9:
					var vv2 := k4 / 8.0
					var c2 := hull_pt(opt, t2, vv2, side2)
					c2 -= (c2 - Vector3(0, float(opt["D"]) * 0.75, c2.z)).normalized() * (wall + rw * 0.4)
					# Chỗ vỏ bục thì sườn cũng gãy mất, chừa lối bơi.
					var torn := gap.is_valid() and bool(gap.call(t2, vv2 - 0.0625, side2))
					if prev != Vector3.INF and not torn and prev.distance_to(c2) > 0.04:
						o.b.beam(mr, o.xf * tf * prev, o.xf * tf * c2, rw, rw, 0.02, (o.xf.basis * tf.basis * Vector3(0, 0, 1)))
					prev = c2
		# Sống đáy.
		var pk := Vector3.INF
		for k5 in 13:
			var c3 := hull_pt(opt, 0.03 + 0.94 * k5 / 12.0, 0.0, 1.0) - Vector3(0, 0.06, 0)
			if pk != Vector3.INF:
				o.b.beam(mr, o.xf * tf * pk, o.xf * tf * c3, rw * 1.5, rw * 1.6, 0.02)
			pk = c3


# ================= TÀU BUÔN LẬT ÚP =================

static func _capsized(site: DiveSite) -> void:
	var o := B.new(site, float(site.def.get("yaw", 0.9)), _base_y(site, 10.0))
	var L := 25.0
	var W := 8.2
	var D := 5.0
	# Úp ngược: mép mạn cắm cát, đáy tàu thành mái. Mạn phải bục một mảng rộng, đuôi toác hẳn.
	var gap := func(t: float, v: float, side: float) -> bool:
		if side > 0.0 and absf(t - 0.56) < 0.075 and v > 0.40:
			return true
		if t < 0.09 and v > 0.25:
			return true
		return _plank_gone(t * 13.0, v * 11.0, side, 0.055) and v < 0.85
	var opt := {"L": L, "B": W, "D": D, "rise": 0.9, "cols": 40, "rows": 11, "wall": 0.09, "ribs": 1.35, "stern": 0.78, "bilge": 0.42, "blunt": 0.42, "gap": gap, "tint": Color(0.44, 0.34, 0.25), "rib_w": 0.18}
	var tf := Transform3D(Basis(Vector3.RIGHT, 0.05) * Basis(Vector3(0, 0, 1), PI - 0.14), Vector3(0.0, D - 0.55, 0))
	_hull(o, tf, opt)
	# Bánh lái, sống tàu lộ trên lưng.
	var wd := GeoKit.old_wood_mat("sunk_rib", Color(0.34, 0.27, 0.20), 0.6)
	o.block(wd, Vector3(0.22, 0.5, L * 0.86), tf * Transform3D(Basis(), Vector3(0, -0.22, 0.4)), 0.04)
	o.block(wd, Vector3(0.14, 3.0, 1.1), tf * Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.25, 1.5, -L * 0.5 - 0.65)), 0.05)
	# Dầm boong nằm gần mặt cát, thùng và kiện rơi xuống "trần" nay là sàn.
	for i in 6:
		var t := 0.22 + i * 0.11
		var a := hull_pt(opt, t, 0.82, 1.0)
		if absf(t - 0.56) < 0.1:
			continue
		o.block(wd, Vector3(a.x * 1.9, 0.22, 0.24), tf * Transform3D(Basis(), Vector3(0, a.y, a.z)), 0.03)
	for i2 in 9:
		var p := Vector3(o.rng.randf_range(-2.2, 2.2), 0, o.rng.randf_range(-7.5, 7.0))
		if absf(p.z - 1.5) < 1.6:
			p.z += 3.4
		p.y = o.floor_at(p.x, p.z) + 0.28
		_cargo(o, "barrel" if i2 % 3 != 2 else "bale", p, o.rng.randf() * TAU)
	var cz := -4.6
	o.chest(Vector3(-1.0, o.floor_at(-1.0, cz) + 0.08, cz), 0.4)
	# Túi khí dưới đáy tàu (nay là trần).
	o.pocket(Vector3(0.45, D - 0.55 - 1.25, 0.5), 3.4, 1.05)
	_mirror(o, tf, opt, D - 0.55 - 1.25, 0.24, 0.80)
	var gx := W * 0.5
	o.door(Vector3(-gx - 3.6, 1.6, 1.5), Vector3(-0.4, 1.7, 1.5))
	o.door(Vector3(1.8, 1.7, -L * 0.5 - 3.0), Vector3(1.4, 1.8, -7.5))
	# Hàng văng ra ngoài.
	for i3 in 7:
		var q := Vector3(-gx - o.rng.randf_range(1.0, 6.0), 0, o.rng.randf_range(-6.0, 8.0))
		if absf(q.z - 1.5) < 1.6:
			q.z += 3.6
		q.y = o.floor_at(q.x, q.z) + 0.2
		_cargo(o, ["barrel", "bale", "planks"][i3 % 3], q, o.rng.randf() * TAU)
	o.done()


## Hàng hoá của SalvageKit nằm dưới đáy (có va chạm hộp).
static func _cargo(o: B, kind: String, p: Vector3, yaw: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = SalvageKit.mesh(kind)
	mi.material_override = SalvageKit.mat(0.8)
	mi.transform = o.xf * Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), o.rng.randf_range(-0.2, 0.2)), p)
	mi.visibility_range_end = 90.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.s._content.add_child(mi)
	var bx := BoxShape3D.new()
	bx.size = {"barrel": Vector3(0.86, 0.52, 0.52), "bale": Vector3(0.88, 0.5, 0.58), "planks": Vector3(0.62, 0.2, 2.2)}[kind]
	o.shape(bx, Transform3D(Basis(Vector3.UP, yaw), p))


## Mặt nước trong túi khí nhìn từ dưới lên: tấm bạc lăn tăn, cắt vừa khít lòng tàu ở độ cao y (khung công trình).
static func _mirror(o: B, tf: Transform3D, opt: Dictionary, y: float, t0: float, t1: float) -> void:
	var st := _st()
	var prev: Array = []
	for i in 25:
		var t := lerpf(t0, t1, i / 24.0)
		var cur: Array = []
		for side: float in [1.0, -1.0]:
			var last: Vector3 = tf * hull_pt(opt, t, 0.0, side)
			var hit := last
			for k in range(1, 41):
				var q: Vector3 = tf * hull_pt(opt, t, k / 40.0, side)
				if (last.y - y) * (q.y - y) <= 0.0:
					hit = last.lerp(q, clampf((last.y - y) / (last.y - q.y + 1e-6), 0.0, 1.0))
					break
				last = q
			cur.append(Vector3(hit.x, y, hit.z).move_toward(Vector3(0.0, y, hit.z), 0.10))
		if not prev.is_empty():
			for v: Vector3 in [prev[0], cur[0], cur[1], prev[0], cur[1], prev[1]]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		prev = cur
	var mi := MeshInstance3D.new()
	mi.name = "AirPocket"
	mi.mesh = st.commit()
	mi.material_override = SeaLife.shader_mat("air_pocket", "res://shaders/air_pocket.gdshader")
	mi.transform = o.xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 60.0
	o.s._content.add_child(mi)


# ================= THUYỀN DÀI BẮC ÂU =================

static func _longship(site: DiveSite) -> void:
	var o := B.new(site, float(site.def.get("yaw", 0.5)), _base_y(site, 9.0))
	var L := 23.0
	var W := 4.8
	var D := 1.55
	var gap := func(t: float, v: float, side: float) -> bool:
		if side < 0.0 and absf(t - 0.34) < 0.06 and v > 0.35:
			return true
		return _plank_gone(t * 13.0, v * 9.0, side, 0.07) and v > 0.4
	var opt := {"L": L, "B": W, "D": D, "rise": 1.35, "cols": 40, "rows": 9, "wall": 0.05, "ribs": 0.95, "bilge": 0.40, "blunt": 0.62, "rake": 1.25, "clink": 0.045, "gap": gap, "tint": Color(0.40, 0.32, 0.24), "rib_w": 0.10}
	var tf := Transform3D(Basis(Vector3.RIGHT, -0.03) * Basis(Vector3(0, 0, 1), 0.16), Vector3(0, -0.25, 0))
	_hull(o, tf, opt)
	var wd := GeoKit.old_wood_mat("sunk_oak", Color(0.36, 0.27, 0.18), 0.7)
	# Hai cột mũi đuôi cong vút, đầu rắn và đuôi xoắn.
	for e: float in [1.0, -1.0]:
		var pts: Array = []
		# Ôm sát mép mũi của vỏ rồi mới vươn lên thành cổ rắn.
		for i in 7:
			pts.append(hull_pt(opt, 0.5 + 0.5 * e, i / 6.0, 1.0) + Vector3(0, 0, 0.05 * e))
		var nk: Vector3 = pts[6]
		for i1 in 5:
			var t := (i1 + 1) / 5.0
			pts.append(nk + Vector3(0, 1.55 * t, e * (0.42 * sin(t * 2.6))))
		var tipz := absf((pts[11] as Vector3).z)
		var tipy := (pts[11] as Vector3).y
		if e < 0.0:
			for k in range(1, 11):
				var a := k * 0.62
				var r := 0.50 * (1.0 - k / 13.0)
				pts.append(Vector3(0, tipy + sin(a) * r, e * (tipz - 0.50 + cos(a) * r)))
		for i2 in pts.size() - 1:
			var rr := lerpf(0.17, 0.085, i2 / float(pts.size()))
			o.post(wd, tf * (pts[i2] as Vector3), tf * (pts[i2 + 1] as Vector3), rr, rr * 0.96, 9, i2 % 2 == 0)
		if e > 0.0:
			var h := tf * (pts[11] as Vector3)
			o.block(wd, Vector3(0.30, 0.36, 0.72), tf * Transform3D(Basis(Vector3.RIGHT, 0.25), (pts[11] as Vector3) + Vector3(0, 0.12, 0.30)), 0.09)
			o.block(wd, Vector3(0.22, 0.12, 0.56), tf * Transform3D(Basis(Vector3.RIGHT, 0.62), (pts[11] as Vector3) + Vector3(0, -0.13, 0.36)), 0.04)
			for sx: float in [-1.0, 1.0]:
				o.block(wd, Vector3(0.07, 0.10, 0.12), tf * Transform3D(Basis(), (pts[11] as Vector3) + Vector3(sx * 0.15, 0.24, 0.30)), 0.03, false)
				for k2 in 3:
					o.block(wd, Vector3(0.05, 0.34 - k2 * 0.06, 0.16), tf * Transform3D(Basis(Vector3.RIGHT, -0.6 - k2 * 0.35) * Basis(Vector3(0, 0, 1), -sx * 0.4), (pts[11] as Vector3) + Vector3(sx * 0.10, 0.34 - k2 * 0.14, -0.02 - k2 * 0.10)), 0.02, false)
			o.grow(h, 1.0)
	# Khiên tròn dọc mạn, vài cái rơi xuống cát.
	var pal := [Color(0.42, 0.14, 0.11), Color(0.62, 0.55, 0.38), Color(0.14, 0.20, 0.24), Color(0.50, 0.40, 0.20)]
	for i3 in 9:
		for side: float in [1.0, -1.0]:
			var t2 := 0.20 + i3 * 0.075
			var p := hull_pt(opt, t2, 0.93, side)
			var fell: bool = o.rng.randf() < 0.3 or (side < 0.0 and absf(t2 - 0.34) < 0.08)
			var c := tf * (p + Vector3(side * 0.08, 0, 0))
			var ax := tf.basis * Vector3(side, 0.12, 0).normalized()
			if fell:
				var q := c + Vector3(side * o.rng.randf_range(1.0, 3.0), 0, o.rng.randf_range(-0.8, 0.8))
				c = Vector3(q.x, o.floor_at(q.x, q.z) + 0.05, q.z)
				ax = Vector3(o.rng.randf_range(-0.2, 0.2), 1, o.rng.randf_range(-0.2, 0.2)).normalized()
			_shield(o, c, ax, pal[(i3 + (0 if side > 0.0 else 2)) % 4])
	# Ghế chèo, mái chèo gãy, cột buồm đổ.
	for i4 in 8:
		var t3 := 0.22 + i4 * 0.08
		if absf(t3 - 0.5) < 0.05:
			continue
		var s1 := hull_pt(opt, t3, 0.62, 1.0)
		o.block(wd, Vector3(s1.x * 1.9, 0.06, 0.26), tf * Transform3D(Basis(), Vector3(0, s1.y, s1.z)), 0.02)
	o.post(wd, tf * Vector3(0, 0.3, 0.2), tf * Vector3(0.05, 2.5, 0.2), 0.16, 0.14, 12)
	var fa := Vector3(3.6, 0, 1.0)
	var fb := Vector3(9.8, 0, 5.0)
	fa.y = o.floor_at(fa.x, fa.z) + 0.14
	fb.y = o.floor_at(fb.x, fb.z) + 0.10
	o.post(wd, fa, fb, 0.14, 0.09, 11)
	for i5 in 8:
		var a2 := Vector3(o.rng.randf_range(3.2, 7.0) * (1.0 if i5 % 2 == 0 else -1.0), 0, o.rng.randf_range(-9.0, 8.0))
		var d := Vector3(1, 0, 0).rotated(Vector3.UP, o.rng.randf() * TAU)
		var b2 := a2 + d * 4.0
		a2.y = o.floor_at(a2.x, a2.z) + 0.05
		b2.y = o.floor_at(b2.x, b2.z) + 0.05
		o.post(wd, a2, b2, 0.035, 0.03, 6, false)
		o.block(wd, Vector3(0.17, 0.03, 0.85), Transform3D(Basis.looking_at(d, Vector3.UP), b2), 0.01, false)
	# Hai bia đá khắc chữ rune.
	var rs := smooth("sea_granite", Color(0.78, 0.79, 0.80), 0.6, 0.7)
	for r: Array in [[Vector3(-7.5, 0, 7.5), 0.9, 0.08], [Vector3(6.5, 0, -9.0), -2.2, -0.2]]:
		var rp: Vector3 = r[0]
		rp.y = o.floor_at(rp.x, rp.z)
		_rune(o, rs, rp, r[1], r[2])
	o.chest(tf * Vector3(0.15, 0.42, -2.6) - Vector3(0, 0.05, 0), 1.2)
	_cargo(o, "barrel", tf * Vector3(0.5, 0.62, 3.4), 0.4)
	_cargo(o, "bale", tf * Vector3(-0.3, 0.62, 4.9), 1.9)
	o.done()


static func _shield(o: B, c: Vector3, ax: Vector3, col: Color) -> void:
	var m := GeoKit.old_wood_mat("shield_" + col.to_html(), col, 1.4)
	var fe := GeoKit.flat("sea_iron", Color(0.20, 0.15, 0.12), 0.8, 0.3)
	o.post(m, c - ax * 0.018, c + ax * 0.018, 0.44, 0.44, 20)
	o.post(fe, c - ax * 0.022, c + ax * 0.012, 0.46, 0.46, 20, false)
	o.post(m, c + ax * 0.012, c + ax * 0.026, 0.425, 0.42, 20, false)
	o.post(fe, c + ax * 0.02, c + ax * 0.11, 0.105, 0.04, 12, false)


static func _rune(o: B, m: Material, p: Vector3, yaw: float, lean: float) -> void:
	var bs := Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), lean)
	o.boulder(m, p + Vector3(0.75, -0.15, -0.35).rotated(Vector3.UP, yaw), 0.55, 0.8, false)
	o.block(m, Vector3(1.35, 2.7, 0.42), Transform3D(bs, p + bs * Vector3(0, 0.95, 0)), 0.14)
	var ink := GeoKit.flat("rune_ink", Color(0.42, 0.13, 0.09), 0.95)
	for i in 16:
		# Dải chữ chạy vòng cung theo mép bia.
		var a := PI * (i / 15.0)
		var q := Vector3(cos(a) * 0.48, 1.25 + sin(a) * 0.78, 0.215)
		var rot := Basis(Vector3(0, 0, 1), a - PI * 0.5)
		o.block(ink, Vector3(0.022, 0.20, 0.012), Transform3D(bs * rot, p + bs * q), 0.0, false)
		if i % 3 != 0:
			o.block(ink, Vector3(0.020, 0.10, 0.012), Transform3D(bs * rot * Basis(Vector3(0, 0, 1), 0.8 if i % 2 == 0 else -0.8), p + bs * (q + rot * Vector3(0.03, 0.03, 0))), 0.0, false)


# ================= CẢNG THUỘC ĐỊA CHÌM =================

static func _harbour(site: DiveSite) -> void:
	var o := B.new(site, float(site.def.get("yaw", 0.2)), _base_y(site, 26.0) + 0.15)
	var pav := stone("stone_paving", Color(0.74, 0.72, 0.66))
	var wall := stone("stone_wall", Color(0.80, 0.77, 0.70))
	# Quảng trường lát đá, vỡ mép.
	for ix in 5:
		for iz in 5:
			if (ix in [0, 4] and iz in [0, 4]) or (ix == 4 and iz == 2):
				continue
			o.block(pav, Vector3(4.0, 1.6, 4.0), Transform3D(Basis(Vector3.RIGHT, o.rng.randf_range(-0.012, 0.012)) * Basis(Vector3(0, 0, 1), o.rng.randf_range(-0.012, 0.012)), Vector3((ix - 2) * 4.0, -0.72 + o.rng.randf_range(-0.06, 0.02), (iz - 2) * 4.0)), 0.04)
	_fountain(o, Vector3(0, 0.05, 0))
	_tower(o, wall, Vector3(-15.5, 0, -8.0))
	var tints := [Color(0.93, 0.86, 0.72), Color(0.86, 0.72, 0.60), Color(0.90, 0.88, 0.84), Color(0.78, 0.80, 0.78), Color(0.90, 0.78, 0.60)]
	var houses := [[Vector3(-14.0, 0, 7.5), PI * 0.5, 7.4, 6.4, 0], [Vector3(0.5, 0, -16.5), 0.0, 8.4, 6.6, 1], [Vector3(15.8, 0, -10.5), -PI * 0.5, 7.4, 6.6, 2],
		[Vector3(16.0, 0, 5.0), -PI * 0.5, 8.0, 6.4, 3], [Vector3(12.0, 0, -22.5), 0.15, 6.8, 6.0, 4]]
	for h: Array in houses:
		var p: Vector3 = h[0]
		p.y = o.floor_at(p.x, p.z) + 0.12
		_house(o, p, h[1], h[2], h[3], GeoKit.mat("plaster", tints[h[4]]), h[4])
	# Bến đá: tường kè, cọc neo sắt, bậc xuống, cần trục gỗ, xuồng hai đầu nằm cạnh kè.
	var qz := 17.0
	for i in 7:
		var x := -13.5 + i * 4.5
		var y := maxf(o.floor_at(x, qz), -1.5)
		o.block(wall, Vector3(4.45, 3.4, 2.4), Transform3D(Basis(), Vector3(x, minf(y, 0.0) + 0.0, qz)), 0.05)
		o.block(pav, Vector3(4.45, 0.30, 2.7), Transform3D(Basis(), Vector3(x, minf(y, 0.0) + 1.82, qz)), 0.05)
		if i % 2 == 0:
			var fe := GeoKit.flat("sea_iron", Color(0.20, 0.15, 0.12), 0.8, 0.3)
			var by := minf(y, 0.0) + 1.95
			o.post(fe, Vector3(x, by, qz + 0.7), Vector3(x, by + 0.62, qz + 0.7), 0.17, 0.14, 10)
			o.post(fe, Vector3(x, by + 0.62, qz + 0.7), Vector3(x, by + 0.80, qz + 0.7), 0.23, 0.20, 10, false)
	_crane(o, Vector3(6.5, 1.95 + minf(0.0, o.floor_at(6.5, qz)), qz - 0.2))
	var rb := Vector3(-6.0, 0, qz + 5.0)
	rb.y = o.floor_at(rb.x, rb.z)
	_hull(o, Transform3D(Basis(Vector3.UP, 1.3) * Basis(Vector3(0, 0, 1), 0.3), rb + Vector3(0, 0.0, 0)), {"L": 6.0, "B": 1.7, "D": 0.72, "rise": 0.35, "cols": 20, "rows": 6, "wall": 0.03, "ribs": 0.6, "stern": 0.6, "bilge": 0.42, "clink": 0.02, "tint": Color(0.50, 0.46, 0.40), "rib_w": 0.05})
	for i2 in 7:
		var cp := Vector3(o.rng.randf_range(-10, 10), 0, qz + o.rng.randf_range(3.0, 9.0))
		if absf(cp.x + 6.0) < 3.4:
			cp.x += 8.0
		cp.y = o.floor_at(cp.x, cp.z) + 0.22
		_cargo(o, ["barrel", "bale", "barrel"][i2 % 3], cp, o.rng.randf() * TAU)
	o.done()


## Nhà đá trát vữa: cửa rộng 2 m, hai cửa sổ, đầu hồi tam giác, mái ngói sập một nửa còn trơ kèo.
static func _house(o: B, p: Vector3, yaw: float, W: float, D: float, m: Material, k: int) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var at := func(v: Vector3) -> Transform3D: return Transform3D(bs, p + bs * v)
	var quoin := stone("stone_old", Color(0.80, 0.77, 0.70))
	var wd := GeoKit.old_wood_mat("sunk_oak", Color(0.36, 0.27, 0.18), 0.7)
	var tile := GeoKit.mat("roof_tile", Color(0.86, 0.62, 0.50))
	var H := 3.3
	var T := 0.42
	var hw := W * 0.5
	var hd := D * 0.5
	o.block(quoin, Vector3(W + 0.3, 1.8, D + 0.3), at.call(Vector3(0, -0.85, 0)), 0.05)
	# Mặt trước: cửa giữa 2 m, hai cửa sổ.
	var side_w := hw - 1.0
	for sx: float in [-1.0, 1.0]:
		var cx := sx * (1.0 + side_w * 0.5)
		var win := 1.1
		var pier := (side_w - win) * 0.5
		o.block(m, Vector3(pier, H, T), at.call(Vector3(sx * (1.0 + pier * 0.5), H * 0.5, hd - T * 0.5)), 0.02)
		o.block(m, Vector3(pier, H, T), at.call(Vector3(sx * (hw - pier * 0.5), H * 0.5, hd - T * 0.5)), 0.02)
		o.block(m, Vector3(win, 1.0, T), at.call(Vector3(cx, 0.5, hd - T * 0.5)), 0.02)
		o.block(m, Vector3(win, H - 2.3, T), at.call(Vector3(cx, 2.3 + (H - 2.3) * 0.5, hd - T * 0.5)), 0.02)
		o.block(quoin, Vector3(win + 0.3, 0.14, T + 0.16), at.call(Vector3(cx, 0.98, hd - T * 0.5)), 0.03)
		o.block(quoin, Vector3(win + 0.3, 0.22, T + 0.10), at.call(Vector3(cx, 2.36, hd - T * 0.5)), 0.03)
		# Tường bên và đầu hồi.
		o.block(m, Vector3(T, H, D - T * 2.0), at.call(Vector3(sx * (hw - T * 0.5), H * 0.5, 0)), 0.02)
		for g in 5:
			var gy := H + 0.22 + g * 0.44
			var gd := (D - T) * (1.0 - (g + 0.5) / 5.0)
			o.block(m, Vector3(T, 0.45, gd), at.call(Vector3(sx * (hw - T * 0.5), gy, 0)), 0.02)
		for sz: float in [-1.0, 1.0]:
			for q in 7:
				o.block(quoin, Vector3(0.62 if q % 2 == 0 else 0.44, 0.40, 0.44 if q % 2 == 0 else 0.62), at.call(Vector3(sx * (hw - 0.20), 0.24 + q * 0.46, sz * (hd - 0.18))), 0.04, false)
	o.block(m, Vector3(2.0, H - 2.5, T), at.call(Vector3(0, 2.5 + (H - 2.5) * 0.5, hd - T * 0.5)), 0.02)
	o.block(quoin, Vector3(2.5, 0.28, T + 0.12), at.call(Vector3(0, 2.55, hd - T * 0.5)), 0.04)
	# Tường sau: thủng một mảng 2,4 m (lối ra thứ hai).
	o.block(m, Vector3(W * 0.5 - 0.4, H, T), at.call(Vector3(-hw + (W * 0.5 - 0.4) * 0.5, H * 0.5, -hd + T * 0.5)), 0.02)
	o.block(m, Vector3(W * 0.5 - 2.0, H, T), at.call(Vector3(hw - (W * 0.5 - 2.0) * 0.5, H * 0.5, -hd + T * 0.5)), 0.02)
	o.block(m, Vector3(2.4, 0.7, T), at.call(Vector3(0.8, 0.35, -hd + T * 0.5)), 0.06)
	for r in 5:
		o.block(m, Vector3(o.rng.randf_range(0.4, 0.8), 0.35, 0.42), Transform3D(Basis(Vector3.UP, o.rng.randf() * TAU), p + bs * Vector3(o.rng.randf_range(-0.6, 2.2), 0.1, -hd - o.rng.randf_range(0.7, 2.0))), 0.06)
	# Mái: kèo đủ, ngói chỉ còn một phía.
	var rise := 2.2
	var sl := Vector2(hd + 0.35, rise).length()
	var ang := atan2(rise, hd + 0.35)
	for i in 6:
		var x := lerpf(-hw + 0.7, hw - 0.7, i / 5.0)
		for sz2: float in [-1.0, 1.0]:
			if (i + k) % 5 == 3 and sz2 < 0.0:
				continue
			o.block(wd, Vector3(0.13, 0.17, sl), at.call(Vector3(x, H + rise * 0.5 + 0.02, sz2 * (hd + 0.35) * 0.5)) * Transform3D(Basis(Vector3.RIGHT, sz2 * ang), Vector3.ZERO), 0.02)
	o.block(wd, Vector3(W - 0.3, 0.18, 0.16), at.call(Vector3(0, H + rise + 0.05, 0)), 0.02)
	var kept := 1.0 if k % 2 == 0 else -1.0
	for j in 3:
		if j == (k + 1) % 3:
			continue
		var x2 := -hw + (j + 0.5) * W / 3.0
		o.block(tile, Vector3(W / 3.0 - 0.02, 0.10, sl * (1.0 if j != k % 3 else 0.6)), at.call(Vector3(x2, H + rise * (0.5 if j != k % 3 else 0.66) + 0.16, kept * (hd + 0.35) * (0.5 if j != k % 3 else 0.34))) * Transform3D(Basis(Vector3.RIGHT, kept * ang), Vector3.ZERO), 0.03)
	# Lò sưởi.
	o.block(quoin, Vector3(0.5, 3.0, 1.8), at.call(Vector3(-hw + T + 0.25, 1.5, 0)), 0.05)
	o.block(quoin, Vector3(0.9, 2.4, 1.1), at.call(Vector3(-hw + 0.45, H + 1.7, 0)), 0.05)
	o.door(p + bs * Vector3(0, 1.3, hd + 3.0), p + bs * Vector3(0.4, 1.4, 0))
	o.door(p + bs * Vector3(0.8, 1.9, -hd - 3.0), p + bs * Vector3(0.6, 1.8, 0))
	if k == 1:
		o.chest(p + bs * Vector3(hw - 1.2, 0.12, -0.6), yaw - PI * 0.5)


## Tháp chuông 5 x 5, cao ~12 m: vào cửa dưới, bơi thẳng lên, ra bốn cửa vòm trên tầng chuông.
static func _tower(o: B, m: Material, p: Vector3) -> void:
	p.y = o.floor_at(p.x, p.z) + 0.1
	var q := stone("stone_old", Color(0.82, 0.79, 0.72))
	var h := 8.4
	var S := 5.2
	var T := 0.75
	var hs := S * 0.5
	o.block(q, Vector3(S + 0.7, 2.2, S + 0.7), Transform3D(Basis(), p + Vector3(0, -1.0, 0)), 0.06)
	for i in 3:
		var a := i * PI * 0.5 + PI * 0.5
		var bs := Basis(Vector3.UP, a)
		o.block(m, Vector3(S if i == 1 else S - T * 2.0, h, T), Transform3D(bs, p + bs * Vector3(0, h * 0.5, hs - T * 0.5)), 0.03)
	for sx: float in [-1.0, 1.0]:
		o.block(m, Vector3(hs - 1.05, h, T), Transform3D(Basis(), p + Vector3(sx * (hs + 1.05) * 0.5, h * 0.5, hs - T * 0.5)), 0.03)
	o.block(m, Vector3(2.1, h - 3.2, T), Transform3D(Basis(), p + Vector3(0, 3.2 + (h - 3.2) * 0.5, hs - T * 0.5)), 0.03)
	o.block(q, Vector3(2.7, 0.36, T + 0.2), Transform3D(Basis(), p + Vector3(0, 3.3, hs - T * 0.5)), 0.05)
	for y: float in [4.3, h]:
		for i2 in 4:
			var bs2 := Basis(Vector3.UP, i2 * PI * 0.5)
			o.block(q, Vector3(S + 0.36, 0.26, 0.36), Transform3D(bs2, p + bs2 * Vector3(0, y, hs)), 0.05, false)
	# Tầng chuông: bốn trụ góc, vòm, mái chóp.
	var bh := 3.0
	for sx2: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			o.block(m, Vector3(1.25, bh, 1.25), Transform3D(Basis(), p + Vector3(sx2 * (hs - 0.62), h + bh * 0.5, sz * (hs - 0.62))), 0.04)
	o.block(q, Vector3(S + 0.4, 0.45, S + 0.4), Transform3D(Basis(), p + Vector3(0, h + bh + 0.22, 0)), 0.06)
	for i3 in 5:
		var w := (S + 0.1) * (1.0 - i3 / 5.4)
		o.block(q, Vector3(w, 0.42, w), Transform3D(Basis(), p + Vector3(0, h + bh + 0.65 + i3 * 0.40, 0)), 0.10)
	var br := GeoKit.flat("sea_bronze", Color(0.30, 0.42, 0.33), 0.7, 0.35)
	var st := _st()
	SeaFlora.lathe(st, Transform3D(), [[0.0, 0.66, 1.0], [0.05, 0.66, 1.0], [0.14, 0.56, 1.0], [0.45, 0.42, 1.0], [0.85, 0.36, 1.0], [1.0, 0.24, 1.0], [1.06, 0.0, 1.0]], 24, Color.WHITE)
	SeaFlora.lathe(st, Transform3D(), [[0.98, 0.0, 1.0], [0.92, 0.2, 1.0], [0.80, 0.32, 1.0], [0.42, 0.37, 1.0], [0.12, 0.50, 1.0], [0.0, 0.62, 1.0]], 24, Color.WHITE)
	st.generate_normals()
	o.model(st.commit(), Transform3D(Basis(Vector3(0, 0, 1), 0.20), p + Vector3(0.1, h + bh - 1.35, 0)), br)
	var bc := CylinderShape3D.new()
	bc.radius = 0.6
	bc.height = 1.0
	o.shape(bc, Transform3D(Basis(Vector3(0, 0, 1), 0.20), p + Vector3(0.0, h + bh - 0.85, 0)))
	var wd := GeoKit.old_wood_mat("sunk_oak", Color(0.36, 0.27, 0.18), 0.7)
	o.block(wd, Vector3(S - 0.6, 0.24, 0.24), Transform3D(Basis(), p + Vector3(0, h + bh - 0.14, 0)), 0.03)
	o.chest(p + Vector3(-0.9, 0.12, -1.2), 0.5)
	o.door(p + Vector3(0, 1.5, hs + 3.2), p + Vector3(0, 1.6, 0.2))
	o.door(p + Vector3(0, h + 2.2, hs + 3.0), p + Vector3(0.0, h + 0.3 + 0.9, 1.25))
	o.door(p + Vector3(0, h + 1.2, 1.25), p + Vector3(0, 1.6, 0.6))


static func _fountain(o: B, p: Vector3) -> void:
	var q := stone("stone_old", Color(0.86, 0.83, 0.76))
	for i in 8:
		var a := TAU * i / 8.0
		var bs := Basis(Vector3.UP, a)
		o.block(q, Vector3(1.95, 0.75, 0.34), Transform3D(bs, p + bs * Vector3(0, 0.38, 2.2)), 0.05)
		o.block(q, Vector3(2.08, 0.14, 0.52), Transform3D(bs, p + bs * Vector3(0, 0.80, 2.2)), 0.05)
	o.post(q, p, p + Vector3(0, 1.7, 0), 0.32, 0.24, 12)
	o.post(q, p + Vector3(0, 1.62, 0), p + Vector3(0, 1.95, 0), 0.35, 1.05, 20)
	o.post(q, p + Vector3(0, 1.9, 0), p + Vector3(0, 2.7, 0), 0.20, 0.13, 10)


static func _crane(o: B, p: Vector3) -> void:
	var wd := GeoKit.old_wood_mat("sunk_oak", Color(0.36, 0.27, 0.18), 0.7)
	o.block(wd, Vector3(0.34, 5.4, 0.34), Transform3D(Basis(), p + Vector3(0, 2.7, 0)), 0.04)
	var a := p + Vector3(0, 3.6, 0)
	var b := p + Vector3(-0.8, 6.6, 4.6)
	o.block(wd, Vector3(0.26, 0.30, a.distance_to(b)), Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5), 0.03)
	var c := p + Vector3(0, 0.7, 0)
	var d := p + Vector3(-0.4, 5.1, 2.3)
	o.block(wd, Vector3(0.20, 0.22, c.distance_to(d)), Transform3D(Basis.looking_at(d - c, Vector3.UP), (c + d) * 0.5), 0.03)
	for sx: float in [-1.0, 1.0]:
		o.post(wd, p + Vector3(sx * 0.42, 1.2, -0.5), p + Vector3(sx * 0.48, 1.2, -0.5), 0.95, 0.95, 18)
	o.post(wd, p + Vector3(-0.45, 1.2, -0.5), p + Vector3(0.45, 1.2, -0.5), 0.16, 0.16, 10, false)
	var rp := GeoKit.flat("sea_rope", Color(0.40, 0.34, 0.24), 0.95)
	o.post(rp, b, b - Vector3(0.1, 3.2, 0), 0.028, 0.028, 6, false)


# ================= HANG SAN HÔ =================

static func _cave(site: DiveSite) -> void:
	var o := B.new(site, float(site.def.get("yaw", 0.0)), _base_y(site, 14.0))
	var m := SeaKit.solid_mat("da_tho")
	# Đường hang: vòng cung hai cửa, phình thành phòng tròn ở giữa.
	var path: Array = []
	for i in 13:
		var t := i / 12.0
		path.append(Vector3(lerpf(-14.0, 14.0, t), 0.0, 5.0 * sin(t * PI) - 1.0))
	var wide := func(t: float) -> float: return 2.1 + 3.2 * exp(-pow((t - 0.5) / 0.13, 2.0))
	for i2 in 13:
		var t2 := i2 / 12.0
		var p: Vector3 = path[i2]
		var d: Vector3 = ((path[mini(i2 + 1, 12)] as Vector3) - (path[maxi(i2 - 1, 0)] as Vector3)).normalized()
		var side := Vector3(d.z, 0, -d.x)
		var w: float = wide.call(t2)
		for s: float in [-1.0, 1.0]:
			for layer in 3:
				var r := o.rng.randf_range(1.75, 2.25) + (0.4 if layer == 0 else 0.0)
				# Tảng đá rộng ~1,1 r: đặt tâm lùi ra để lòng hang còn đủ w.
				var off := w + r * 1.18 + (0.0 if layer < 2 else -0.45)
				var q := p + side * s * off + d * o.rng.randf_range(-0.5, 0.5)
				q.y = o.floor_at(q.x, q.z) + 0.7 + layer * 1.75
				o.boulder(m, q, r, 1.0, false)
			if i2 % 2 == 0:
				var q2 := p + side * s * (w + 5.4)
				q2.y = o.floor_at(q2.x, q2.z) + 0.4
				o.boulder(m, q2, o.rng.randf_range(1.8, 3.0))
	# Trần: tảng bẹt gác ngang; giữa phòng chừa giếng trời.
	for i3 in 12:
		var t3 := (i3 + 0.5) / 12.0
		var pa: Vector3 = (path[i3] as Vector3).lerp(path[i3 + 1], 0.5)
		var w2: float = wide.call(t3)
		var fy := o.floor_at(pa.x, pa.z)
		if w2 < 3.2:
			o.boulder(m, Vector3(pa.x, fy + 5.35, pa.z), 2.9, 0.75, false)
		else:
			for a in 5:
				var an := TAU * a / 5.0 + i3
				var q3 := Vector3(pa.x, fy + 6.3, pa.z) + Vector3(cos(an), 0, sin(an)) * 4.3
				if Vector2(q3.x - (path[6] as Vector3).x, q3.z - (path[6] as Vector3).z).length() < 4.7:
					continue
				o.boulder(m, q3, 2.5, 0.8, false)
	# San hô phủ ngoài, hải quỳ phát sáng trong lòng hang.
	var mid: Vector3 = path[6]
	var gy := o.floor_at(mid.x, mid.z)
	o.chest(Vector3(mid.x + 1.6, gy + 0.08, mid.z + 2.4), PI + 0.4)
	for sg: Array in [["bulb", 14, 0.9], ["anemone", 9, 0.5], ["sponge", 7, 0.8]]:
		var xs: Array = []
		var cs: Array = []
		for k in int(sg[1]):
			var t4 := o.rng.randf_range(0.12, 0.88)
			var idx := int(t4 * 12.0)
			var pp: Vector3 = (path[idx] as Vector3).lerp(path[mini(idx + 1, 12)], t4 * 12.0 - idx)
			var s4 := 1.0 if o.rng.randf() > 0.5 else -1.0
			var q4 := pp + Vector3(0, 0, s4 * (float(wide.call(t4)) - 0.15))
			q4.y = o.floor_at(q4.x, q4.z)
			xs.append(o.xf * Transform3D(Basis(Vector3.UP, o.rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * float(sg[2]) * o.rng.randf_range(0.7, 1.3)), q4))
			cs.append((SeaFlora.PAL["bulb"] as Array)[k % 3])
		if sg[0] == "bulb":
			o.s._multimesh(SeaFlora.mesh("bulb"), SeaFlora.mat("glow"), xs, cs)
		else:
			SeaKit.scatter(o.s._content, sg[0], xs, hash([o.s.name, sg[0]]), o.s.radius)
	for l: Vector3 in [Vector3(mid.x - 5.5, gy + 1.3, mid.z - 0.8), Vector3(mid.x + 5.5, gy + 1.3, mid.z - 0.8)]:
		var li := OmniLight3D.new()
		li.light_color = Color(0.35, 0.85, 1.0)
		li.light_energy = 1.3
		li.omni_range = 7.0
		li.position = o.xf * l
		o.s._content.add_child(li)
	_crust(o, 90)
	# Hai miệng hang và giếng trời giữa phòng: ba lối ra.
	o.door(Vector3(-19.5, o.floor_at(-19.5, -1.0) + 1.9, -1.0), Vector3(mid.x - 1.0, gy + 2.0, mid.z))
	o.door(Vector3(19.5, o.floor_at(19.5, -1.0) + 1.9, -1.0), Vector3(mid.x + 1.0, gy + 2.0, mid.z))
	o.door(Vector3(mid.x, gy + 11.0, mid.z), Vector3(mid.x, gy + 2.4, mid.z))
	o.done()


## San hô bám khắp mặt ngoài khối đá: bắn tia từ trên xuống các khối vừa thêm (tính bằng hộp bao, không cần vật lý).
static func _crust(o: B, n: int) -> void:
	var kinds := ["stag", "brain", "fan", "tube", "soft", "table", "sponge"]
	var xs := {}
	var rocks: Array = []
	for c: Node in o.s.get_children():
		var sh := c as CollisionShape3D
		if sh != null and sh.shape is ConvexPolygonShape3D:
			rocks.append(sh)
	for i in n:
		var r: CollisionShape3D = rocks[o.rng.randi() % rocks.size()]
		var pts := (r.shape as ConvexPolygonShape3D).points
		var best := Vector3.INF
		for k in 6:
			var q := r.transform * pts[o.rng.randi() % pts.size()]
			if best == Vector3.INF or q.y > best.y:
				best = q
		# Bỏ điểm nằm trong lòng tảng khác.
		var hidden := false
		for r2: CollisionShape3D in rocks:
			if r2 != r and best.distance_to(r2.transform.origin) < 1.5:
				hidden = true
				break
		if hidden or best.y < o.xf.origin.y + 2.0:
			continue
		var kd: String = kinds[o.rng.randi() % kinds.size()]
		if not xs.has(kd):
			xs[kd] = []
		var up := ((best - r.transform.origin).normalized() + Vector3.UP * 1.1).normalized()
		var x := up.cross(Vector3(cos(i), 0, sin(i))).normalized()
		(xs[kd] as Array).append(Transform3D(Basis(x, up, x.cross(up)).scaled_local(Vector3.ONE * o.rng.randf_range(0.7, 1.7)), best - up * 0.12))
		o.rng.randi()
	for kd2: String in xs:
		SeaKit.scatter(o.s._content, kd2, xs[kd2], hash([o.s.name, kd2]), o.s.radius)


# ================= BÃI XƯƠNG CÁ VOI =================

static func _whale(site: DiveSite) -> void:
	var o := B.new(site, float(site.def.get("yaw", 0.4)), _base_y(site, 10.0))
	var m := smooth("sea_bone", Color(1.0, 0.95, 0.82), 0.8, 0.35)
	_skeleton(o, m, Vector3(0, 0, 0), 0.0, 1.0, 1.0)
	_skeleton(o, m, Vector3(13.0, -0.5, 9.0), 2.3, 0.72, 0.6)
	# Xuồng săn vỡ và mấy cây lao cắm cát.
	var bp := Vector3(-11.0, 0, 6.0)
	bp.y = o.floor_at(bp.x, bp.z)
	var gap := func(t: float, v: float, side: float) -> bool: return side > 0.0 and absf(t - 0.6) < 0.12 and v > 0.3
	_hull(o, Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3(0, 0, 1), 0.5), bp), {"L": 7.6, "B": 1.8, "D": 0.75, "rise": 0.5, "cols": 26, "rows": 6, "wall": 0.03, "ribs": 0.65, "bilge": 0.42, "clink": 0.02, "gap": gap, "tint": Color(0.52, 0.48, 0.42), "rib_w": 0.05})
	var wd := GeoKit.old_wood_mat("sunk_oak", Color(0.36, 0.27, 0.18), 0.7)
	var fe := GeoKit.flat("sea_iron", Color(0.20, 0.15, 0.12), 0.8, 0.3)
	for i in 4:
		var p := Vector3(-8.0 + i * 1.7, 0, 3.0 + (i % 2) * 2.2)
		p.y = o.floor_at(p.x, p.z)
		var d := Vector3(o.rng.randf_range(-0.7, 0.7), 1.0, o.rng.randf_range(-0.7, 0.7)).normalized()
		o.post(fe, p - d * 0.2, p + d * 0.75, 0.018, 0.018, 6, false)
		o.post(wd, p + d * 0.75, p + d * 2.4, 0.032, 0.028, 7, false)
	# Đốt sống rải rác.
	for i2 in 10:
		var a := o.rng.randf() * TAU
		var r := o.rng.randf_range(7.0, 17.0)
		var q := Vector3(cos(a) * r, 0, sin(a) * r)
		if q.distance_to(bp) < 5.0:
			continue
		q.y = o.floor_at(q.x, q.z) + 0.16
		_vertebra(o, m, Transform3D(Basis(Vector3.UP, o.rng.randf() * TAU) * Basis(Vector3.RIGHT, o.rng.randf_range(-1.4, 0.4)), q), o.rng.randf_range(0.7, 1.0), true)
	o.chest(Vector3(0.0, o.floor_at(0.0, 1.0) + 0.08, 1.0), 0.6)
	o.door(Vector3(6.0, 1.6, 0.35), Vector3(0.3, 1.5, 0.35))
	o.done()


static func _vertebra(o: B, m: Material, t: Transform3D, s: float, solid: bool) -> void:
	var p := t.origin
	var z := t.basis.z
	var y := t.basis.y
	var x := t.basis.x
	o.post(m, p - z * 0.17 * s, p + z * 0.17 * s, 0.22 * s, 0.22 * s, 12, solid)
	o.block(m, Vector3(0.09, 0.62, 0.22) * s, Transform3D(t.basis * Basis(Vector3.RIGHT, -0.3), p + y * 0.46 * s - z * 0.06 * s), 0.03, false)
	for sx: float in [-1.0, 1.0]:
		o.block(m, Vector3(0.52, 0.07, 0.20) * s, Transform3D(t.basis * Basis(Vector3(0, 0, 1), -sx * 0.12), p + x * sx * 0.42 * s), 0.03, false)


## Bộ xương dài ~17 m: sọ, hàm, sống lưng cong, mười đôi sườn cao quá đầu người (bơi dọc trong lồng ngực được), xương vây.
static func _skeleton(o: B, m: Material, at: Vector3, yaw: float, k: float, keep: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	var gy := func(x: float, z: float) -> float:
		var q := t * Vector3(x, 0, z)
		return o.floor_at(q.x, q.z) - at.y
	var spine := func(z: float) -> Vector3:
		var u := clampf((z + 8.5) / 12.0, 0.0, 1.0)
		return Vector3(0.35 * sin(z * 0.25), lerpf(float(gy.call(0.0, -9.0)) + 0.25, 3.35 * k, smoothstep(0.0, 0.62, u)) - 0.9 * smoothstep(0.86, 1.0, u), z * k)
	var n := 26
	for i in n:
		var z := lerpf(-9.0, 4.6, i / float(n - 1))
		var p: Vector3 = spine.call(z)
		var d: Vector3 = ((spine.call(z + 0.2) as Vector3) - (spine.call(z - 0.2) as Vector3)).normalized()
		var x := Vector3.UP.cross(d).normalized()
		_vertebra(o, m, t * Transform3D(Basis(x, d.cross(x), d), p), (0.55 + 0.75 * smoothstep(-9.0, -2.0, z)) * k, true)
	for r in 10:
		var z2 := -3.2 + r * 0.86
		var c: Vector3 = spine.call(z2)
		var big := sin(PI * (r + 1.6) / 12.5)
		for s: float in [-1.0, 1.0]:
			if o.rng.randf() > keep + 0.25 * float(s > 0.0):
				continue
			if keep >= 1.0 and s > 0.0 and r in [4, 5]:
				continue                # bộ xương chính: hai sườn bên phải đã gãy, thành lối bơi vào lồng ngực rộng 2,5 m
			var pts: Array = []
			var foot := float(gy.call(s * 1.9 * big * k, z2 * k)) - 0.15
			for j in 10:
				var a := j / 9.0
				var ang := a * PI * 0.92
				pts.append(Vector3(c.x + s * (sin(ang) * 2.15 * big * k + 0.12), lerpf(c.y + 0.08, foot, pow(a, 1.25)) + sin(ang) * 0.30 * k, c.z - 0.75 * a * k + 0.1))
			var tp: Array = []
			var ts: Array = []
			for j2 in 10:
				# Sườn dẹt, dày ở gốc, bè ra giữa rồi thon lại.
				var u2 := j2 / 9.0
				tp.append(t * (pts[j2] as Vector3))
				ts.append(Vector2(lerpf(0.115, 0.075, u2) + 0.03 * sin(u2 * PI), lerpf(0.095, 0.055, u2)) * k)
			o.tube(m, tp, ts, 9)
	# Sọ: hộp sọ, hàm trên thuôn dài, hai xương hàm dưới cong.
	var h: Vector3 = spine.call(4.6)
	var g0 := float(gy.call(0.0, 7.5 * k))
	var tip := Vector3(0.2, g0 + 0.5 * k, 9.3 * k)
	# Hộp sọ tròn phình ở gáy, thuôn dần thành mõm dài hơi vồng.
	var sp: Array = []
	var ss: Array = []
	for q in 16:
		var u0 := q / 15.0
		var back := h + Vector3(0, -0.35 * k, 0.15 * k)
		sp.append(t * (back.lerp(tip, u0) + Vector3(0, 0.30 * sin(u0 * PI) * k, 0)))
		var cran := exp(-pow((u0 - 0.17) / 0.15, 2.0))
		ss.append(Vector2(lerpf(0.62, 0.13, smoothstep(0.1, 1.0, u0)) + 0.62 * cran, lerpf(0.34, 0.09, smoothstep(0.1, 1.0, u0)) + 0.58 * cran) * k * smoothstep(-0.10, 0.07, u0))
	o.tube(m, sp, ss, 16)
	for s2: float in [-1.0, 1.0]:
		var jp: Array = []
		var js: Array = []
		for j3 in 12:
			var u := j3 / 11.0
			var p2 := Vector3(s2 * (0.85 + 0.75 * sin(u * PI * 0.85)) * k * (1.0 - 0.45 * u), lerpf(h.y - 1.2 * k, g0 + 0.16, minf(1.0, u * 2.2)), lerpf(5.4, 9.6, u) * k)
			jp.append(t * p2)
			js.append(Vector2(0.10, 0.17 - 0.05 * u) * k)
		o.tube(m, jp, js, 9)
		# Vây: bả vai và xương ngón nằm trên cát.
		var f := Vector3(s2 * 3.1 * k, 0, 3.2 * k)
		f.y = float(gy.call(f.x, f.z)) + 0.10
		o.block(m, Vector3(1.0, 0.10, 0.8) * k, t * Transform3D(Basis(Vector3.UP, 0.5 * s2), f), 0.04, false)
		for q2 in 4:
			for q3 in 5:
				var fp := f + Vector3(s2 * (0.75 + q3 * 0.34), 0, -0.35 + q2 * 0.24 + q3 * 0.05 * (q2 - 1.5)) * k
				fp.y = float(gy.call(fp.x, fp.z)) + 0.05
				o.block(m, Vector3(0.28, 0.08, 0.10) * k, t * Transform3D(Basis(Vector3.UP, -s2 * 0.1 * (q2 - 1.5)), fp), 0.03, false)


# ================= TÀU CHIẾN GÃY ĐÔI =================

static func _warship(site: DiveSite) -> void:
	var o := B.new(site, float(site.def.get("yaw", 0.7)), _base_y(site, 16.0))
	var spec: Dictionary = (Game.SHIPS[4] as Dictionary).duplicate()
	spec.merge({"id": "sunk_man_of_war", "length": 40.0, "beam": 10.2, "freeboard": 4.4, "draft": 3.6, "decks": 2, "masts": 3}, true)
	var z_cut := 1.0
	for half in 2:
		var built := ShipBuilder.build(spec, "navy")
		var root: Node3D = built["root"]
		root.name = "Half%d" % half
		var prof: Dictionary = built["profile"]
		for s: Dictionary in built["sails"]:
			(s["node"] as Node3D).queue_free()
		for nm: String in ["Ropes", "Rigging", "Flag", "Wheel", "Fine", "Props"]:
			var dn := root.get_node_or_null(nm)
			if dn != null:
				dn.queue_free()
		for l: Node in root.find_children("*", "Light3D", true, false):
			l.queue_free()
		var bow := half == 0
		# Mép gãy lởm chởm theo cao độ và bề ngang.
		var keep := func(c: Vector3) -> bool:
			var jag := sin(c.y * 3.1) * 0.5 + sin(c.y * 7.7 + c.x * 1.7) * 0.35 + sin(c.x * 2.3) * 0.4
			if c.y > 8.0 + sin(c.z * 1.3) * 1.5:
				return false              # cột gãy
			return c.z < -z_cut + jag if bow else c.z > z_cut + jag
		var faces := PackedVector3Array()
		# Nòng, bệ, nắp lỗ pháo vẽ bằng MultiMesh: khẩu nào nằm ngoài nửa còn lại thì bỏ, không để lơ lửng.
		for mm: MultiMeshInstance3D in root.find_children("*", "MultiMeshInstance3D", true, false):
			var rm := _rel(root, mm)
			var left: Array = []
			for i0 in mm.multimesh.instance_count:
				var tx := mm.multimesh.get_instance_transform(i0)
				var c0 := (rm * tx).origin
				if bool(keep.call(c0)) and bool(keep.call(c0 + Vector3(0, 0, 0.9 if bow else -0.9))):
					left.append(tx)
			var nm2 := MultiMesh.new()
			nm2.transform_format = MultiMesh.TRANSFORM_3D
			nm2.mesh = mm.multimesh.mesh
			nm2.instance_count = left.size()
			for i1 in left.size():
				nm2.set_instance_transform(i1, left[i1])
			mm.multimesh = nm2
			mm.material_overlay = DiveSite.moss_mat()
			mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var todo: Array = root.find_children("*", "MeshInstance3D", true, false)
		for mi: MeshInstance3D in todo:
			if mi.is_queued_for_deletion() or mi.mesh == null or not mi.visible:
				continue
			var rel := _rel(root, mi)
			var inv := rel
			var k2 := func(c: Vector3) -> bool: return keep.call(inv * c)
			var cut := _cut(mi.mesh, k2, inv, z_cut)
			if cut.get_surface_count() == 0:
				mi.queue_free()
				continue
			mi.mesh = cut
			if str(mi.name).ends_with("Glass"):
				mi.material_override = DiveSite.dead_glass()
			mi.material_overlay = DiveSite.moss_mat()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for f in cut.get_surface_count():
				if cut.surface_get_primitive_type(f) != Mesh.PRIMITIVE_TRIANGLES:
					continue
				if not (str(mi.name).begins_with("Hull") or str(mi.name).begins_with("Deck") or str(mi.name).begins_with("Hold")):
					continue
				var arr := cut.surface_get_arrays(f)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				if ix.is_empty():
					for v: Vector3 in vs:
						faces.append(rel * v)
				else:
					for i in ix:
						faces.append(rel * vs[i])
		var D := float(spec["draft"])
		var t := Transform3D(Basis(Vector3.UP, 0.28 if bow else -0.22) * Basis(Vector3.RIGHT, 0.10 if bow else -0.13) * Basis(Vector3(0, 0, 1), 0.42 if bow else -0.30), Vector3(-1.5 if bow else 2.0, D * 0.62, -5.5 if bow else 6.5))
		o.s._content.add_child(root)
		root.transform = o.xf * t
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(faces)
		o.shape(sh, t)
		var L := float(prof.L) * 0.5
		for q: Vector3 in [Vector3(4.2, -D * 0.6, 0), Vector3(-4.2, -D * 0.6, 0), Vector3(4.2, 4.4, 0), Vector3(-4.2, 4.4, 0)]:
			o.grow(t * (q + Vector3(0, 0, -L if bow else L)))
			o.grow(t * (q + Vector3(0, 0, -z_cut if bow else z_cut)))
	# Bãi đồ rơi giữa hai nửa: pháo, đạn, cột gãy, mỏ neo, thùng.
	for i2 in 6:
		var p := Vector3(o.rng.randf_range(-6.0, 6.0), 0, o.rng.randf_range(-3.5, 3.5))
		p.y = o.floor_at(p.x, p.z)
		var gt := Transform3D(Basis(Vector3.UP, o.rng.randf() * TAU), p + Vector3(0, 0.12, 0))
		o.model(SeaKit.mesh("v_nong"), gt, SeaKit.thing_mat("v_nong"))
		o.shape(SeaKit.shape("v_nong"), gt)
	var wd := GeoKit.old_wood_mat("sunk_oak", Color(0.36, 0.27, 0.18), 0.7)
	for q2: Array in [[Vector3(7.0, 0, -8.0), Vector3(15.0, 0, 4.0), 0.34], [Vector3(-8.0, 0, 8.0), Vector3(-15.0, 0, -5.0), 0.30], [Vector3(-7.0, 0, 13.0), Vector3(-2.0, 0, 20.5), 0.22]]:
		var a: Vector3 = q2[0]
		var b: Vector3 = q2[1]
		a.y = o.floor_at(a.x, a.z) + float(q2[2]) * 0.6
		b.y = o.floor_at(b.x, b.z) + float(q2[2]) * 0.4
		o.post(wd, a, b, q2[2], float(q2[2]) * 0.7, 12)
	for i3 in 8:
		var c := Vector3(o.rng.randf_range(-9.0, 9.0), 0, o.rng.randf_range(-4.0, 4.0))
		c.y = o.floor_at(c.x, c.z) + 0.2
		_cargo(o, ["barrel", "planks", "barrel", "bale"][i3 % 4], c, o.rng.randf() * TAU)
	var an := Vector3(-9.5, 0, -14.0)
	an.y = o.floor_at(an.x, an.z)
	o.model(SeaKit.mesh("v_neo"), Transform3D(Basis(Vector3.UP, 1.0) * Basis.from_scale(Vector3.ONE * 1.2), an), SeaKit.mat_of("v_neo"))
	o.shape(SeaKit.shape("v_neo", 1.2), Transform3D(Basis(Vector3.UP, 1.0), an))
	o.chest(Vector3(1.2, o.floor_at(1.2, 0.4) + 0.08, 0.4), 0.3)
	o.door(Vector3(-9.0, 2.0, 0.5), Vector3(-0.6, 2.0, 0.5))
	o.done()


## Bỏ phần lưới ngoài nửa còn lại; tam giác vắt qua chỗ gãy thì chẻ nhỏ trước, mép gãy vụn theo từng ván chứ không thành gai dài.
static func _cut(src: Mesh, keep: Callable, rel: Transform3D, z_cut: float) -> ArrayMesh:
	var bb := rel * src.get_aabb()
	if bb.end.y < 6.0 and (bb.position.z > z_cut + 1.4 or bb.end.z < -z_cut - 1.4):
		var side_ok := bool(keep.call(src.get_aabb().get_center()))
		if side_ok and src is ArrayMesh:
			return src
		return ArrayMesh.new()
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		if src is ArrayMesh and (src as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var ar := src.surface_get_arrays(s)
		var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = ar[Mesh.ARRAY_NORMAL] if ar[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var cs: PackedColorArray = ar[Mesh.ARRAY_COLOR] if ar[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var us: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV] if ar[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var u2: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV2] if ar[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
		var tg: PackedFloat32Array = ar[Mesh.ARRAY_TANGENT] if ar[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if ix.is_empty():
			ix = PackedInt32Array(range(vs.size()))
		var keep_ix := PackedInt32Array()
		for k in range(0, ix.size(), 3):
			var todo: Array = [[ix[k], ix[k + 1], ix[k + 2], 0]]
			while not todo.is_empty():
				var tr: Array = todo.pop_back()
				var a := vs[tr[0]]
				var b := vs[tr[1]]
				var c := vs[tr[2]]
				var ka := bool(keep.call(a))
				var same := ka == bool(keep.call(b)) and ka == bool(keep.call(c)) and ka == bool(keep.call((a + b + c) / 3.0))
				var lab := a.distance_to(b)
				var lbc := b.distance_to(c)
				var lca := c.distance_to(a)
				var far := maxf(lab, maxf(lbc, lca))
				if same and not (far < 4.0):
					# Ở hẳn một bên chỗ gãy thì khỏi chẻ.
					var za := (rel * a).z
					var zb := (rel * b).z
					var zc := (rel * c).z
					if minf(za, minf(zb, zc)) > z_cut + 1.4 or maxf(za, maxf(zb, zc)) < -z_cut - 1.4:
						far = 0.0
				if (same and far < 4.0) or far < 0.55 or int(tr[3]) >= 9:
					if bool(keep.call((a + b + c) / 3.0)):
						keep_ix.append_array([tr[0], tr[1], tr[2]])
					continue
				if same and ka and int(tr[3]) > 0:
					keep_ix.append_array([tr[0], tr[1], tr[2]])
					continue
				# Chẻ đôi cạnh dài nhất.
				var i0: int = tr[0]
				var i1: int = tr[1]
				var i2: int = tr[2]
				if lbc >= lab and lbc >= lca:
					i0 = tr[1]
					i1 = tr[2]
					i2 = tr[0]
				elif lca >= lab and lca >= lbc:
					i0 = tr[2]
					i1 = tr[0]
					i2 = tr[1]
				var m := vs.size()
				vs.append((vs[i0] + vs[i1]) * 0.5)
				if not ns.is_empty():
					ns.append((ns[i0] + ns[i1]).normalized())
				if not cs.is_empty():
					cs.append(cs[i0].lerp(cs[i1], 0.5))
				if not us.is_empty():
					us.append((us[i0] + us[i1]) * 0.5)
				if not u2.is_empty():
					u2.append((u2[i0] + u2[i1]) * 0.5)
				if not tg.is_empty():
					for q in 4:
						tg.append((tg[i0 * 4 + q] + tg[i1 * 4 + q]) * 0.5 if q < 3 else tg[i0 * 4 + 3])
				todo.append([i0, m, i2, int(tr[3]) + 1])
				todo.append([m, i1, i2, int(tr[3]) + 1])
		if keep_ix.is_empty():
			continue
		var na: Array = []
		na.resize(Mesh.ARRAY_MAX)
		na[Mesh.ARRAY_VERTEX] = vs
		if not ns.is_empty():
			na[Mesh.ARRAY_NORMAL] = ns
		if not cs.is_empty():
			na[Mesh.ARRAY_COLOR] = cs
		if not us.is_empty():
			na[Mesh.ARRAY_TEX_UV] = us
		if not u2.is_empty():
			na[Mesh.ARRAY_TEX_UV2] = u2
		if not tg.is_empty():
			na[Mesh.ARRAY_TANGENT] = tg
		na[Mesh.ARRAY_INDEX] = keep_ix
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
		var mt := src.surface_get_material(s)
		if mt != null:
			out.surface_set_material(out.get_surface_count() - 1, mt)
	return out


## Tấm ván thứ (dọc a, hàng b) đã mục rơi mất: cả đoạn ván dài chứ không phải ô vuông như cửa sổ.
static func _plank_gone(a: float, b: float, side: float, rate: float) -> bool:
	var h := absf(sin(floorf(a + floorf(b) * 0.37) * 91.7 + floorf(b) * 47.3 + side * 13.0)) * 437.7
	return h - floorf(h) < rate


static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D()
	var p: Node = n
	while p != root and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t
