class_name Seabed
extends Node3D
## Đáy biển nông quanh bờ mọi hòn đảo (ROADMAP J2): cụm san hô nhiều dạng / màu, rừng tảo bẹ đung đưa
## (shader), cỏ biển, đá rêu, vỏ sò, sao biển và vài đàn cá. Gân cát dưới nước vẽ trong terrain shader.
## Toàn bộ là MultiMesh chia ô 64 m (tầm nhìn ~85 m mỗi ô); cả cụm chỉ hiện khi camera ở sát / dưới
## mặt nước gần đảo, nên lúc đi tàu trên biển không tốn gì.

const CELL := 96.0
const VIS := 95.0
const SHOW_Y := 6.0          # camera thấp hơn mức này (lặn / bơi / đứng bãi) mới dựng hình đáy biển

static var _mesh_cache := {}

var isl: Island
var schools: Array = []
var spots: Array = []         # tâm các cụm san hô (toàn cục) — cho kịch bản thử
var kelp_spots: Array = []    # tâm các rừng tảo bẹ (toàn cục)
var _content: Node3D
var _check := 0.0
var _buckets := {}     # ô -> {loại: [[Transform3D, màu]...]}  (chỉ dữ liệu; node dựng khi lần đầu cần hiện)
var _rocks := {}       # ô -> [[biến thể, Transform3D]...]
var _fish: Array = []  # [tâm, bán kính, số con, seed, loại, độ cao đàn]
var _made := false
var _started := false
var _pending: Array = []
var _rng := RandomNumberGenerator.new()


static func build(island: Island) -> void:
	var s := Seabed.new()
	s.name = "Seabed"
	island.add_child(s)
	s.isl = island
	s._build()
	island.set_meta("seabed", s)


func _h(x: float, z: float) -> float:
	return isl.height_local(x, z)


func _excluded(p: Vector2) -> bool:
	if isl.has_port:
		var pe := Vector2(isl.pier_end.x - isl.position.x, isl.pier_end.z - isl.position.z)
		var mo := Vector2(isl.mooring.origin.x - isl.position.x, isl.mooring.origin.z - isl.position.z)
		if p.distance_to(pe) < 120.0 or p.distance_to(mo) < 110.0:
			return true
	return isl.is_built(isl.position.x + p.x, isl.position.z + p.y, 1.0)


func _build() -> void:
	_rng.seed = hash(str(isl.def["id"]) + "_seabed")
	_content = Node3D.new()
	_content.name = "Content"
	add_child(_content)
	_content.visible = false
	_content.process_mode = Node.PROCESS_MODE_DISABLED
	var R := isl.radius
	# Ứng viên: những điểm đáy cát nông quanh bờ.
	var cand: Array = []
	for i in int(R * 7.0):
		var a := _rng.randf() * TAU
		var r := isl.rim(a) * _rng.randf_range(0.6, 1.3)
		var p := Vector2(cos(a), sin(a)) * r
		var h := _h(p.x, p.y)
		if h < -9.2 or h > -1.3 or _excluded(p):
			continue
		cand.append([p, h])
	var buckets := _buckets
	var add := func(kind: String, xf: Transform3D, col: Color) -> void:
		var cell := Vector2i(int(floor(xf.origin.x / CELL)), int(floor(xf.origin.z / CELL)))
		if not buckets.has(cell):
			buckets[cell] = {}
		var d: Dictionary = buckets[cell]
		if not d.has(kind):
			d[kind] = []
		(d[kind] as Array).append([xf, col])
	# Cụm san hô
	var patches: Array = []
	var want := int(R / 7.0)
	for c: Array in cand:
		if patches.size() >= want:
			break
		var p: Vector2 = c[0]
		var ok := true
		for q: Vector2 in patches:
			if p.distance_to(q) < 15.0:
				ok = false
				break
		if ok:
			patches.append(p)
	var kinds := ["brain", "brain", "stag", "stag", "tube", "fan", "anemone", "table", "table"]
	for pc: Vector2 in patches:
		var depth := -_h(pc.x, pc.y)
		spots.append(isl.position + Vector3(pc.x, -depth, pc.y))
		for k in _rng.randi_range(12, 22):
			var a2 := _rng.randf() * TAU
			var r2 := sqrt(_rng.randf()) * 6.5
			var x := pc.x + cos(a2) * r2
			var z := pc.y + sin(a2) * r2
			var h2 := _h(x, z)
			if h2 > -0.9:
				continue
			var kind: String = kinds[_rng.randi() % kinds.size()]
			var room := -h2 - 0.45
			var s := _rng.randf_range(0.7, 1.8)
			var b := Basis(Vector3.UP, _rng.randf() * TAU)
			var y_off := -0.05
			var tall := 1.2
			match kind:
				"brain":
					s = _rng.randf_range(0.8, 2.3)
					tall = 0.42
					b = b.scaled(Vector3(s, s * _rng.randf_range(0.7, 1.1), s))
					y_off = -0.12 * s
				"fan":
					s = _rng.randf_range(0.8, 1.7)
					tall = 1.05
					b = (b * Basis(Vector3(1, 0, 0), _rng.randf_range(-0.15, 0.15))).scaled(Vector3(s, s, s))
				"anemone":
					s = _rng.randf_range(0.35, 0.6)
					tall = 1.2
					b = b.scaled(Vector3(s, s, s))
				"table":
					s = _rng.randf_range(0.6, 1.4)
					tall = 0.6
					b = b.scaled(Vector3(s, s * _rng.randf_range(0.8, 1.2), s))
				_:
					tall = 1.3
					b = b.scaled(Vector3(s, s * _rng.randf_range(0.8, 1.2), s))
			if tall * s > room:
				var k2 := room / (tall * s)
				if k2 < 0.35:
					continue
				b = b.scaled(Vector3.ONE * k2)
			add.call(kind, Transform3D(b, Vector3(x, h2 + y_off, z)), _pal(kind))
		# Đá rêu quanh cụm
		for k3 in _rng.randi_range(1, 3):
			var a3 := _rng.randf() * TAU
			var q3 := pc + Vector2(cos(a3), sin(a3)) * _rng.randf_range(2.0, 7.0)
			var h3 := _h(q3.x, q3.y)
			var s3 := _rng.randf_range(0.6, 2.0)
			if h3 + s3 * 0.7 > -0.6:
				s3 = (-0.6 - h3) / 0.7
			if s3 < 0.3:
				continue
			var cell3 := Vector2i(int(floor(q3.x / CELL)), int(floor(q3.y / CELL)))
			if not _rocks.has(cell3):
				_rocks[cell3] = []
			(_rocks[cell3] as Array).append([_rng.randi() % 8, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s3), Vector3(q3.x, h3 - 0.15 * s3, q3.y))])
		# Vỏ sò, ốc, sao biển trên cát
		for k4 in _rng.randi_range(4, 9):
			var a4 := _rng.randf() * TAU
			var q4 := pc + Vector2(cos(a4), sin(a4)) * _rng.randf_range(1.0, 9.0)
			var h4 := _h(q4.x, q4.y)
			if h4 > -0.7:
				continue
			var kk := ["star", "shell", "shell", "conch"][_rng.randi() % 4] as String
			var s4 := _rng.randf_range(0.8, 1.4)
			add.call(kk, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15)).scaled(Vector3.ONE * s4), Vector3(q4.x, h4 + 0.01, q4.y)), _pal(kk))
	# Rừng tảo bẹ ở chỗ sâu hơn
	var forests: Array = []
	for c2: Array in cand:
		if forests.size() >= int(R / 26.0):
			break
		var p2: Vector2 = c2[0]
		if float(c2[1]) > -3.8:
			continue
		var ok2 := true
		for q2: Vector2 in forests + patches:
			if p2.distance_to(q2) < 18.0:
				ok2 = false
				break
		if ok2:
			forests.append(p2)
	for fc: Vector2 in forests:
		kelp_spots.append(isl.position + Vector3(fc.x, _h(fc.x, fc.y), fc.y))
		for k5 in _rng.randi_range(24, 40):
			var a5 := _rng.randf() * TAU
			var q5 := fc + Vector2(cos(a5), sin(a5)) * sqrt(_rng.randf()) * 7.5
			var h5 := _h(q5.x, q5.y)
			var tall5 := minf(_rng.randf_range(3.0, 7.0), -h5 - 0.7)
			if tall5 < 1.2:
				continue
			var bk := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(_rng.randf_range(0.9, 1.3), tall5, _rng.randf_range(0.9, 1.3)))
			add.call("kelp", Transform3D(bk, Vector3(q5.x, h5 - 0.1, q5.y)), Color(0.42, 0.40, 0.12).lerp(Color(0.56, 0.42, 0.16), _rng.randf()))
	# Thảm cỏ biển ở dải cát nông sát bờ
	var meadows := 0
	for c3: Array in cand:
		if meadows >= int(R / 18.0):
			break
		if float(c3[1]) < -4.0:
			continue
		meadows += 1
		var mc: Vector2 = c3[0]
		for k6 in _rng.randi_range(22, 40):
			var a6 := _rng.randf() * TAU
			var q6 := mc + Vector2(cos(a6), sin(a6)) * sqrt(_rng.randf()) * 5.0
			var h6 := _h(q6.x, q6.y)
			if h6 > -0.7:
				continue
			var hg := minf(_rng.randf_range(0.5, 1.1), -h6 - 0.3)
			var bw := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.2, hg, 1.2))
			add.call("weed", Transform3D(bw, Vector3(q6.x, h6 - 0.05, q6.y)), Color(0.20, 0.42, 0.18).lerp(Color(0.38, 0.48, 0.18), _rng.randf()))
	# Đàn cá quanh các cụm san hô (shader tự bơi; script ẩn khi xa).
	var n_fish := clampi(int(R / 70.0), 2, 5)
	var fish_kinds := ["reef", "angel", "reef", "silver", "angel"]
	for i2 in mini(n_fish, patches.size()):
		var pc2: Vector2 = patches[(i2 * 3 + 1) % patches.size()]
		var depth2 := -_h(pc2.x, pc2.y)
		if depth2 < 2.2:
			continue
		_fish.append([Vector3(pc2.x, -depth2 * 0.5, pc2.y), _rng.randf_range(3.0, 5.0), _rng.randi_range(18, 34), _rng.randi(), fish_kinds[i2 % fish_kinds.size()], clampf(depth2 * 0.35, 0.4, 1.5)])


## Dựng node cho đáy biển (lần đầu camera tới gần / xuống nước).
## budget = số ô dựng trong lần gọi này (dựng rải qua nhiều khung hình cho khỏi giật). Trả true khi xong.
func materialize(budget := 1000000) -> bool:
	if _made:
		return true
	if not _started:
		_started = true
		_pending = _buckets.keys()
	var buckets := _buckets
	# Dựng MultiMesh theo ô
	var meshes := {
		"brain": DiveSite._cached("brain", Callable(DiveSite, "_brain_coral")),
		"stag": DiveSite._cached("stag", Callable(DiveSite, "_stag_coral")),
		"tube": DiveSite._cached("tube", Callable(DiveSite, "_tube_coral")),
		"fan": DiveSite._cached("fan", Callable(DiveSite, "_fan_coral")),
		"anemone": DiveSite._cached("anemone", Callable(DiveSite, "_anemone")),
		"star": DiveSite._cached("star", Callable(DiveSite, "_starfish")),
		"weed": DiveSite._cached("weed", Callable(DiveSite, "_weed_blade")),
		"table": _cached("table", _table_coral),
		"shell": _cached("shell", _scallop),
		"conch": _cached("conch", _conch),
		"kelp": _cached("kelp", _kelp),
	}
	var coral_mat := SeaLife.vcol_mat("coral", 0.8)
	var n_done := 0
	while not _pending.is_empty() and n_done < budget:
		n_done += 1
		var cell: Vector2i = _pending.pop_back()
		var node := Node3D.new()
		var mid := Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL)
		node.position = mid
		_content.add_child(node)
		var d: Dictionary = buckets[cell]
		for kind: String in d:
			var list: Array = d[kind]
			var mat: Material = coral_mat
			if kind == "anemone":
				mat = DiveSite._anemone_mat()
			elif kind == "weed":
				mat = SeaLife.shader_mat("seaweed", "res://shaders/seaweed.gdshader")
			elif kind == "kelp":
				mat = _kelp_mat()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = meshes[kind]
			mm.instance_count = list.size()
			for i in list.size():
				var xf: Transform3D = list[i][0]
				mm.set_instance_transform(i, Transform3D(xf.basis, xf.origin - mid))
				mm.set_instance_color(i, list[i][1])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = mat
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = VIS * (0.6 if kind in ["shell", "conch", "star", "weed"] else 1.0)
			mmi.visibility_range_end_margin = 8.0
			node.add_child(mmi)
	if not _pending.is_empty():
		return false
	_made = true
	for cell2: Vector2i in _rocks:
		var rb := GeoKit.Batch.new(Vector3((cell2.x + 0.5) * CELL, 0, (cell2.y + 0.5) * CELL))
		for e: Array in _rocks[cell2]:
			rb.mesh(GeoKit.rock_mesh(int(e[0])), e[1], _rock_mat())
		var mi := rb.flush(_content, "Rocks", VIS, false)
		if mi != null:
			mi.material_overlay = DiveSite.moss_mat()
	for f: Array in _fish:
		var sc := FishSchool.create(f[0], f[1], f[2], f[3], f[4])
		sc.height = f[5]
		sc.apply_params()
		_content.add_child(sc)
		schools.append(sc)
	return true


func _pal(kind: String) -> Color:
	var key := kind
	match kind:
		"table":
			key = "brain"
		"shell", "conch":
			return [Color(0.95, 0.88, 0.78), Color(0.92, 0.72, 0.62), Color(0.86, 0.80, 0.68), Color(0.98, 0.84, 0.70)][_rng.randi() % 4]
	var list: Array = DiveSite.PAL[key]
	var c: Color = list[_rng.randi() % list.size()]
	if kind == "table":
		c = c.lerp(Color(0.70, 0.62, 0.48), 0.35)
	c.h = fposmod(c.h + _rng.randf_range(-0.05, 0.05), 1.0)
	c.v = clampf(c.v * _rng.randf_range(0.82, 1.06), 0.0, 1.0)
	return c


static func _rock_mat() -> Material:
	return GeoKit.rock_mat("seabed_rock", Color(0.66, 0.70, 0.64))


static func _kelp_mat() -> ShaderMaterial:
	if Island._mats.has("kelp_mat"):
		return Island._mats["kelp_mat"]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/seaweed.gdshader")
	m.set_shader_parameter("sway", 5.0)
	m.set_shader_parameter("speed", 0.55)
	Island._mats["kelp_mat"] = m
	return m


static func _cached(key: String, maker: Callable) -> ArrayMesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = maker.call()
	return _mesh_cache[key]


## San hô bàn: thân ngắn đỡ 2–3 tầng phiến xoè có bề dày, mép gợn sóng cong lên, gân toả từ tâm.
static func _table_coral() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	DiveSite._tube(st, Vector3(0, -0.05, 0), Vector3(0.04, 0.3, 0.02), 0.1, 0.07, Color(0.45, 0.45, 0.45), Color(0.6, 0.6, 0.6), 7)
	var tiers := [[Vector3(0.0, 0.3, 0.0), 0.62], [Vector3(0.18, 0.42, -0.1), 0.42], [Vector3(-0.2, 0.5, 0.14), 0.3]]
	for t: Array in tiers:
		var c: Vector3 = t[0]
		var R: float = t[1]
		if c.x != 0.0:
			DiveSite._tube(st, Vector3(c.x * 0.4, 0.22, c.z * 0.4), c, 0.05, 0.04, Color(0.5, 0.5, 0.5), Color(0.62, 0.62, 0.62), 5)
		var rings := 4
		var seg := 22
		var ph := rng.randf() * TAU
		var top: Array = []
		var bot: Array = []
		for i in rings + 1:
			var f := float(i) / rings
			var rr := 0.05 + R * f
			var rowt: Array = []
			var rowb: Array = []
			for j in seg:
				var a := TAU * j / seg
				var wob := 1.0 + 0.16 * sin(a * 3.0 + ph) + 0.08 * sin(a * 7.0 + ph * 2.0)
				var lift := f * f * 0.09 + 0.03 * sin(a * 5.0 + ph) * f
				var p := c + Vector3(cos(a) * rr * wob, lift, sin(a) * rr * wob)
				rowt.append(p)
				rowb.append(p - Vector3(0, 0.035 * (1.0 - f * 0.6), 0))
			top.append(rowt)
			bot.append(rowb)
		for i in rings:
			for j in seg:
				var j2 := (j + 1) % seg
				var ka := 0.62 + 0.38 * float(i) / rings
				var kb := 0.62 + 0.38 * float(i + 1) / rings
				if j % 3 == 0:
					ka *= 0.85
				for q: Array in [[top[i][j], ka], [top[i + 1][j2], kb], [top[i][j2], ka], [top[i][j], ka], [top[i + 1][j], kb], [top[i + 1][j2], kb]]:
					st.set_color(Color(q[1], q[1], q[1]))
					st.add_vertex(q[0])
				for q2: Array in [[bot[i][j], 0.35], [bot[i][j2], 0.35], [bot[i + 1][j2], 0.4], [bot[i][j], 0.35], [bot[i + 1][j2], 0.4], [bot[i + 1][j], 0.4]]:
					st.set_color(Color(q2[1], q2[1], q2[1]))
					st.add_vertex(q2[0])
		# Mép dày
		for j in seg:
			var j2 := (j + 1) % seg
			for q3: Vector3 in [top[rings][j], bot[rings][j2], bot[rings][j], top[rings][j], top[rings][j2], bot[rings][j2]]:
				st.set_color(Color(1, 1, 1))
				st.add_vertex(q3)
	st.generate_normals()
	return st.commit()


## Vỏ sò quạt: các gân toả ra, hơi vồng.
static func _scallop() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ribs := 12
	var c := Vector3(0, 0.01, -0.07)
	for i in ribs:
		var a0 := lerpf(-1.2, 1.2, float(i) / ribs)
		var a1 := lerpf(-1.2, 1.2, float(i + 1) / ribs)
		var am := (a0 + a1) * 0.5
		var r := 0.15
		var p0 := Vector3(sin(a0) * r, 0.015, -0.07 + cos(a0) * r)
		var p1 := Vector3(sin(a1) * r, 0.015, -0.07 + cos(a1) * r)
		var pm := Vector3(sin(am) * r * 1.03, 0.045, -0.07 + cos(am) * r * 1.03)
		for q: Array in [[c, 0.75], [p0, 0.85], [pm, 1.0], [c, 0.75], [pm, 1.0], [p1, 0.85]]:
			st.set_color(Color(q[1], q[1], q[1]))
			st.add_vertex(q[0])
	st.generate_normals()
	return st.commit()


## Ốc xoắn: chuỗi ống thu nhỏ dần theo đường xoắn.
static func _conch() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev := Vector3.ZERO
	var n := 14
	for i in n + 1:
		var t := float(i) / n
		var ang := t * TAU * 1.6
		var rr := 0.07 * (1.0 - t * 0.8)
		var p := Vector3(cos(ang) * rr * 0.6, 0.04 + t * 0.12, sin(ang) * rr * 0.6 + t * 0.06)
		if i > 0:
			var k := 0.65 + 0.35 * float(i % 2)
			DiveSite._tube(st, prev, p, 0.065 * (1.0 - (t - 1.0 / n) * 0.85), 0.065 * (1.0 - t * 0.85), Color(k, k, k), Color(k * 0.9, k * 0.9, k * 0.9), 6)
		prev = p
	return st.commit()


## Tảo bẹ: thân mảnh cao 1 đơn vị (kéo dài theo chiều cao từng cây), lá dài xoè so le, phao khí ở gốc lá.
static func _kelp() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	DiveSite._tube(st, Vector3(0, 0, 0), Vector3(0.03, 1.0, 0.0), 0.035, 0.018, Color(0.5, 0.5, 0.5), Color(0.75, 0.75, 0.75), 5)
	var leaves := 16
	for i in leaves:
		var y := 0.06 + 0.92 * i / float(leaves)
		var a := i * 2.4
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var len := 0.6 + 0.22 * sin(i * 1.7)
		var base := Vector3(0.02 * y, y, 0)
		var w := 0.11 + 0.03 * sin(i * 0.9)
		var k0 := 0.78
		var k1 := 0.9 + 0.1 * float(i) / leaves
		# Lá: dải 4 đoạn, cong vồng lên rồi rủ, mép gợn.
		var prev_l := base
		var prev_r := base
		for s2 in 4:
			var t := (s2 + 1) / 4.0
			var mid := base + dir * (len * t) + Vector3(0, 0.07 * sin(t * PI * 0.8) + 0.04 * t, 0)
			var ww := w * sin(PI * minf(t * 1.1, 1.0)) * (1.0 + 0.2 * sin(t * 9.0))
			var l := mid + side * ww
			var r := mid - side * ww
			var kk := lerpf(k0, k1, t)
			for v: Array in [[prev_l, kk - 0.1], [l, kk], [r, kk], [prev_l, kk - 0.1], [r, kk], [prev_r, kk - 0.1]]:
				st.set_color(Color(v[1], v[1], v[1]))
				st.add_vertex(v[0])
			prev_l = l
			prev_r = r
	st.generate_normals()
	return st.commit()


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.3
	var cam := get_viewport().get_camera_3d()
	var show := false
	var near := false
	if cam != null:
		var cp := cam.global_position
		var d := Vector2(cp.x - isl.position.x, cp.z - isl.position.z).length()
		near = d < isl.bound * 1.2 + 160.0 and cp.y < 45.0
		show = cp.y < SHOW_Y and d < isl.bound * 1.2 + 90.0
	if (near or show) and not _made:
		# Dựng dần khi tới gần (2 ô mỗi khung hình), trước khi người chơi kịp xuống nước.
		if not materialize(1000000 if show else 2):
			_check = 0.0
	if show != _content.visible:
		_content.visible = show
		_content.process_mode = Node.PROCESS_MODE_INHERIT if show else Node.PROCESS_MODE_DISABLED
