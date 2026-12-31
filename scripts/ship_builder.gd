class_name ShipBuilder
extends RefCounted
## Dựng hình một con tàu buồm hoàn toàn bằng code từ bảng thông số (Game.SHIPS).
## Quy ước: mũi tàu hướng -Z, mạn phải +X, mặt nước ở y = 0.
## Bố trí boong (cầu thang, miệng hầm, khoang dưới, chòi quan sát, dây chằng) lấy từ ShipLayout.
##
## Để nhẹ máy, mọi chi tiết tĩnh được gộp vào vài mesh lớn (Geo = màu theo đỉnh, Kit = đạo cụ Kenney),
## và mỗi (loại tàu, phe) chỉ dựng một lần rồi nhân bản.

const C_IRON := Color(0.10, 0.10, 0.11)
const C_DARK := Color(0.06, 0.05, 0.05)
const C_ROPE := Color(0.56, 0.46, 0.31, 4.0 / 16.0)
const C_TAR := Color(0.12, 0.10, 0.08)
const C_GOLD := Color(0.80, 0.60, 0.20, 3.0 / 16.0)
const C_BRASS := Color(0.72, 0.55, 0.22)
const C_GLASS := Color(1.0, 0.80, 0.42)
const C_SKYLIGHT := Color(0.66, 0.76, 0.86)
const C_INNER := Color(0.50, 0.39, 0.26)
const C_FLOOR := Color(0.44, 0.34, 0.23)
const C_CLOTH := Color(0.76, 0.71, 0.60, 5.0 / 16.0)

## Loại vật liệu của một mặt, ghi vào alpha của màu đỉnh (shaders/detail.gdshader). 1.0 = tự đoán theo màu.
const M_IRON := 1.0 / 16.0
const M_BRASS := 2.0 / 16.0
const M_GILT := 3.0 / 16.0      # gỗ chạm thếp vàng
const M_ROPE := 4.0 / 16.0
const M_CLOTH := 5.0 / 16.0
const M_LEATHER := 6.0 / 16.0
const M_BRICK := 7.0 / 16.0
const M_SPAR := 8.0 / 16.0      # cột, xà, sào tròn
const M_CHAR := 9.0 / 16.0      # gỗ cháy
const M_PAINT := 10.0 / 16.0    # ván sơn
const M_VOID := 11.0 / 16.0     # khoảng tối
const M_WOOD := 12.0 / 16.0     # ván trần, kể cả khi màu rất sẫm
const C_VOID := Color(0.03, 0.028, 0.026, M_VOID)
const C_GILT := Color(0.80, 0.60, 0.20, M_GILT)
const C_HEMP := Color(0.56, 0.46, 0.31, M_ROPE)
const C_CANVAS := Color(0.70, 0.64, 0.52, M_CLOTH)

static var _tex := {}
static var _mats := {}
static var _templates := {}
static var _paint_keys: Array = []      # khuôn dựng của các kiểu sơn người chơi (giữ ít, bỏ cái cũ nhất)
const PAINT_KEEP := 4
static var _tpl_keys: Array = []        # khuôn tàu máy, cũ dùng nhất đứng đầu
const TPL_KEEP := 16                    # nhiều hơn thì bỏ cái lâu không dùng (mỗi khuôn tàu lớn ~15–25 MB)
static var _kit_mat: Material
static var _props: ShipProps


static func mat_of(c: Color, id: float) -> Color:
	return Color(c.r, c.g, c.b, id)


# =====================================================================
# Gom hình học
# =====================================================================

## Mesh màu theo đỉnh. Chiều quấn tam giác không quan trọng (shader tự quay pháp tuyến về phía mắt).
## uv = (dọc thớ, ngang thớ) theo mét; uv2 = 0..1 trên mặt hộp (cạnh mòn).
class Geo extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()

	## Chỗ bắt đầu trên ảnh ván, mỗi mặt một chỗ khác nhau.
	func _off() -> float:
		return fmod(v.size() * 0.61803, 9.0)

	func tri(a: Vector3, b: Vector3, d: Vector3, col: Color) -> void:
		var nn := (d - a).cross(b - a)
		if nn.length_squared() < 1e-12:
			return
		nn = nn.normalized()
		var eu := (b - a).normalized()
		var ev := nn.cross(eu)
		var o := _off()
		for q: Vector3 in [a, b, d]:
			v.append(q)
			n.append(nn)
			c.append(col)
			uv.append(Vector2((q - a).dot(eu) + o, (q - a).dot(ev)))
			uv2.append(Vector2(0.5, 0.5))

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void:
		var nn := (d - a).cross(b - a)
		if nn.length_squared() < 1e-12:
			nn = (e - a).cross(d - a)
			if nn.length_squared() < 1e-12:
				return
		nn = nn.normalized()
		var lu := maxf(a.distance_to(b), e.distance_to(d))
		var lv := maxf(b.distance_to(d), a.distance_to(e))
		var o := _off()
		var ua := Vector2(o, 0.0)
		var ub := Vector2(o + lu, 0.0)
		var ud := Vector2(o + lu, lv)
		var ue := Vector2(o, lv)
		var wb := Vector2(1, 0)
		var we := Vector2(0, 1)
		if lv > lu:
			ub = Vector2(o, lu)
			ud = Vector2(o + lv, lu)
			ue = Vector2(o + lv, 0.0)
			wb = Vector2(0, 1)
			we = Vector2(1, 0)
		v.append_array([a, b, d, a, d, e])
		n.append_array([nn, nn, nn, nn, nn, nn])
		c.append_array([col, col, col, col, col, col])
		uv.append_array([ua, ub, ud, ua, ud, ue])
		uv2.append_array([Vector2.ZERO, wb, Vector2.ONE, Vector2.ZERO, Vector2.ONE, we])

	## Mặt nối dài (nẹp, tay vịn chạy nhiều khúc): cho sẵn pháp tuyến từng đỉnh và UV mét liền mạch, không cạnh mòn ở mối.
	func strip(a: Vector3, b: Vector3, d: Vector3, e: Vector3, na: Vector3, nb: Vector3, nd: Vector3, ne: Vector3, u0: float, u1: float, v0: float, v1: float, w0: float, w1: float, col: Color) -> void:
		v.append_array([a, b, d, a, d, e])
		n.append_array([na, nb, nd, na, nd, ne])
		c.append_array([col, col, col, col, col, col])
		uv.append_array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1)])
		# uv2.x đứng yên quanh 0,5 (hệ số nhỏ để shader vẫn đo được cỡ): chỉ hai mép dọc bị mòn.
		var x0 := 0.4 + 0.02 * fmod(u0, 5.0)
		var x1 := x0 + 0.02 * (u1 - u0)
		uv2.append_array([Vector2(x0, w0), Vector2(x1, w0), Vector2(x1, w1), Vector2(x0, w0), Vector2(x1, w1), Vector2(x0, w1)])

	## Hộp là hình dùng nhiều nhất (tàu lớn hơn chục nghìn cái): chép từ hộp đơn vị thay vì gọi từng mặt.
	## Đỉnh xếp theo cặp mặt X, Y, Z (12 đỉnh mỗi cặp) để nhân UV theo cỡ thật bằng một phép biến đổi.
	static var _uv_v: PackedVector3Array
	static var _uv_n: PackedVector3Array
	static var _uv_a: Array = []      # [cặp][0: u theo trục thứ nhất, 1: u theo trục thứ hai]

	static func _unit() -> void:
		for ax in 3:
			var a := (ax + 1) % 3
			var b := (ax + 2) % 3
			var q0 := PackedVector2Array()
			var q1 := PackedVector2Array()
			for sg: float in [-1.0, 1.0]:
				for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					var p := Vector3.ZERO
					p[ax] = 0.5 * sg
					p[a] = q.x - 0.5
					p[b] = q.y - 0.5
					var nn := Vector3.ZERO
					nn[ax] = sg
					_uv_v.append(p)
					_uv_n.append(nn)
					q0.append(q)
					q1.append(Vector2(q.y, q.x))
			_uv_a.append([q0, q1])

	func box(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
		if size.x < 0.0005 or size.y < 0.0005 or size.z < 0.0005:
			return
		if _uv_a.is_empty():
			_unit()
		var o := _off()
		v.append_array(Transform3D(basis * Basis.from_scale(size), center) * _uv_v)
		n.append_array(_uv_n if basis == Basis.IDENTITY else Transform3D(basis.orthonormalized(), Vector3.ZERO) * _uv_n)
		var cc := PackedColorArray()
		cc.resize(36)
		cc.fill(col)
		c.append_array(cc)
		for ax in 3:
			var la: float = size[(ax + 1) % 3]
			var lb: float = size[(ax + 2) % 3]
			var k := 0 if la >= lb else 1
			var q: PackedVector2Array = _uv_a[ax][k]
			uv.append_array(Transform2D(Vector2(maxf(la, lb), 0), Vector2(0, minf(la, lb)), Vector2(o + ax * 1.7, 0)) * q)
			uv2.append_array(q)

	static var _circ := {}      # số cạnh -> [cos], [sin]

	static func circle(seg: int) -> Array:
		if not _circ.has(seg):
			var cs := PackedFloat32Array()
			var sn := PackedFloat32Array()
			for i in seg + 1:
				cs.append(cos(TAU * i / seg))
				sn.append(sin(TAU * i / seg))
			_circ[seg] = [cs, sn]
		return _circ[seg]

	## Trụ / nón cụt từ a tới b, pháp tuyến tròn. flat = giữ mặt phẳng từng cạnh (bát giác, cọc vuông).
	func cyl(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, seg := 6, caps := false, spar := false, flat := false) -> void:
		var y := b - a
		var length := y.length()
		if length < 1e-4:
			return
		y /= length
		var x := y.cross(Vector3.FORWARD)
		if x.length_squared() < 1e-4:
			x = y.cross(Vector3.RIGHT)
		x = x.normalized()
		var z := x.cross(y)
		if spar and col.a > 0.99 and maxf(col.r, maxf(col.g, col.b)) > 0.17:
			col.a = ShipBuilder.M_SPAR
		var tb := circle(seg)
		var cs: PackedFloat32Array = tb[0]
		var sn: PackedFloat32Array = tb[1]
		var o := _off()
		var u1 := o + length
		var arc := TAU * maxf(r0, r1) / seg
		var d0 := x
		var cone := (r0 - r1) / length      # nón: pháp tuyến ngả theo độ thon
		for i in seg:
			var d1 := x * cs[i + 1] + z * sn[i + 1]
			var p0 := a + d0 * r0
			var p1 := a + d1 * r0
			var p2 := b + d1 * r1
			var p3 := b + d0 * r1
			var n0 := d0 + y * cone
			var n1 := d1 + y * cone
			if flat:
				n0 = (d0 + d1).normalized()
				n1 = n0
			v.append_array([p0, p1, p2, p0, p2, p3])
			n.append_array([n0, n1, n1, n0, n1, n0])
			c.append_array([col, col, col, col, col, col])
			var v0 := arc * i
			var v1 := v0 + arc
			uv.append_array([Vector2(o, v0), Vector2(o, v1), Vector2(u1, v1), Vector2(o, v0), Vector2(u1, v1), Vector2(u1, v0)])
			uv2.append_array([Vector2(0, 0.5), Vector2(0, 0.5), Vector2(1, 0.5), Vector2(0, 0.5), Vector2(1, 0.5), Vector2(1, 0.5)])
			if caps:
				tri(a, p1, p0, col)
				tri(b, p3, p2, col)
			d0 = d1

	## Tiện tròn quanh trục a -> dir: prof = [Vector2(bán kính, m dọc trục)]. Cạnh gắt khi hai khúc gập quá 40°.
	func lathe(at: Vector3, dir: Vector3, prof: Array, col: Color, seg := 10) -> void:
		dir = dir.normalized()
		var x := dir.cross(Vector3.FORWARD)
		if x.length_squared() < 1e-3:
			x = dir.cross(Vector3.RIGHT)
		x = x.normalized()
		var z := x.cross(dir)
		var tb := circle(seg)
		var o := _off()
		var u := o
		for j in range(1, prof.size()):
			var p0: Vector2 = prof[j - 1]
			var p1: Vector2 = prof[j]
			var t := p1 - p0
			var ln := t.length()
			if ln < 1e-5:
				continue
			t /= ln
			var m0 := t
			var m1 := t
			if j > 1:
				var q := (p0 - (prof[j - 2] as Vector2)).normalized()
				if q.dot(t) > 0.77:
					m0 = (q + t).normalized()
			if j + 1 < prof.size():
				var q2 := ((prof[j + 1] as Vector2) - p1).normalized()
				if q2.dot(t) > 0.77:
					m1 = (q2 + t).normalized()
			var arc := TAU * maxf(p0.x, p1.x) / seg
			for i in seg:
				var da: Vector3 = x * tb[0][i] + z * tb[1][i]
				var db: Vector3 = x * tb[0][i + 1] + z * tb[1][i + 1]
				var a0 := at + da * p0.x + dir * p0.y
				var b0 := at + db * p0.x + dir * p0.y
				var a1 := at + da * p1.x + dir * p1.y
				var b1 := at + db * p1.x + dir * p1.y
				var na0 := da * m0.y - dir * m0.x
				var nb0 := db * m0.y - dir * m0.x
				var na1 := da * m1.y - dir * m1.x
				var nb1 := db * m1.y - dir * m1.x
				v.append_array([a0, b0, b1, a0, b1, a1])
				n.append_array([na0, nb0, nb1, na0, nb1, na1])
				c.append_array([col, col, col, col, col, col])
				var w0 := arc * i
				uv.append_array([Vector2(u, w0), Vector2(u, w0 + arc), Vector2(u + ln, w0 + arc), Vector2(u, w0), Vector2(u + ln, w0 + arc), Vector2(u + ln, w0)])
				uv2.append_array([Vector2(0, 0.5), Vector2(0, 0.5), Vector2(1, 0.5), Vector2(0, 0.5), Vector2(1, 0.5), Vector2(1, 0.5)])
			u += ln

	## Vòng tròn (vành bánh lái, vòng neo) ghép từ các đoạn trụ. ax_u, ax_v = hai trục của mặt phẳng vòng.
	func ring(center: Vector3, ax_u: Vector3, ax_v: Vector3, radius: float, thick: float, col: Color, seg := 12) -> void:
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			cyl(center + (ax_u * cos(a0) + ax_v * sin(a0)) * radius, center + (ax_u * cos(a1) + ax_v * sin(a1)) * radius, thick, thick, col, 5)

	func append(o: Geo) -> void:
		v.append_array(o.v)
		n.append_array(o.n)
		c.append_array(o.c)
		uv.append_array(o.uv)
		uv2.append_array(o.uv2)

	func mesh() -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

	func node(nm: String, mat: Material, shadows := true) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.name = nm
		if v.size() > 0:
			mi.mesh = mesh()
		mi.material_override = mat
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi


## Dây: mỗi khúc là một dải hai tam giác, shader (ship_rope) bung ra quay cạnh về mắt đúng bán kính thật.
class Ropes extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()

	func seg(a: Vector3, b: Vector3, r: float, col: Color) -> void:
		var d := b - a
		var l := d.length()
		if l < 1e-4:
			return
		d /= l
		var rr := Vector2(r, 0)
		v.append_array([a, a, b, a, b, b])
		n.append_array([d, d, d, d, d, d])
		c.append_array([col, col, col, col, col, col])
		uv.append_array([Vector2(-1, 0), Vector2(1, 0), Vector2(1, l), Vector2(-1, 0), Vector2(1, l), Vector2(-1, l)])
		uv2.append_array([rr, rr, rr, rr, rr, rr])

	## Dây có đầu buộc vào xà ngang của cột đứng ở zm: xà xoay (ShipRig) thì đầu đó đi theo. on_a, on_b: đầu nào trên xà.
	func spar_seg(a: Vector3, b: Vector3, r: float, col: Color, zm: float, on_a := true, on_b := false) -> void:
		var at := v.size()
		seg(a, b, r, col)
		var code := Vector2(r, 4.0 * roundf((zm + 50.0) * 100.0) + (1.0 if on_a and on_b else (2.0 if on_a else 3.0)))
		var tint := Color(col, clampf(a.distance_to(b) / 64.0, 0.0, 1.0))
		for i in range(at, v.size()):
			uv2[i] = code
			c[i] = tint

	## Dây chùng: võng xuống sag (m) ở giữa.
	func slack(a: Vector3, b: Vector3, sag: float, r: float, col: Color, parts := 6) -> void:
		var prev := a
		for k in range(1, parts + 1):
			var u := k / float(parts)
			var q := a.lerp(b, u) - Vector3(0, sin(PI * u) * sag, 0)
			seg(prev, q, r, col)
			prev = q

	func node(nm: String) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.name = nm
		if v.size() > 0:
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = n
			arr[Mesh.ARRAY_COLOR] = c
			arr[Mesh.ARRAY_TEX_UV] = uv
			arr[Mesh.ARRAY_TEX_UV2] = uv2
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mi.mesh = m
		mi.material_override = ShipBuilder._rope_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi


## Gộp đồ vật (thùng, hòm, rương, bao... trong assets/ship/props.res) thành một mesh dùng chung ảnh ghép.
class Kit extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var foot: Array = []      # hộp bao từng đạo cụ đã đặt: {n, lo, hi} (kiểm xuyên vật thể)

	func add(model: String, xf: Transform3D, tint := Color.WHITE) -> void:
		var part := ShipBuilder._kit_part(model)
		if part.is_empty():
			return
		var base := v.size()
		var pv: PackedVector3Array = part["v"]
		var nb := xf.basis.orthonormalized()
		v.append_array(xf * pv)
		n.append_array(Transform3D(nb, Vector3.ZERO) * (part["n"] as PackedVector3Array))
		uv.append_array(part["uv"])
		if part.has("c"):
			for q: Color in part["c"]:
				c.append(q * tint)
		else:
			var cc := PackedColorArray()
			cc.resize(pv.size())
			cc.fill(tint)
			c.append_array(cc)
		var from := idx.size()
		idx.append_array(part["idx"])
		if base > 0:
			for i in range(from, idx.size()):
				idx[i] += base

	func put(model: String, pos: Vector3, yaw := 0.0, s := 1.0, tint := Color.WHITE) -> void:
		lay(model, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos), tint)

	## Đặt theo tư thế bất kỳ (thùng lăn nằm, rương hé nắp) và ghi hộp bao.
	func lay(model: String, xf: Transform3D, tint := Color.WHITE) -> void:
		var part := ShipBuilder._kit_part(model)
		if part.is_empty():
			return
		add(model, xf, tint)
		var bb := xf * AABB(part["lo"], (part["hi"] as Vector3) - (part["lo"] as Vector3))
		foot.append({"n": model, "lo": bb.position, "hi": bb.end})

	func node(nm: String, shadows := true) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.name = nm
		if v.size() > 0:
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = n
			arr[Mesh.ARRAY_COLOR] = c
			arr[Mesh.ARRAY_TEX_UV] = uv
			arr[Mesh.ARRAY_INDEX] = idx
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mi.mesh = m
		mi.material_override = ShipBuilder._props_mat()
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi


static func _kit_part(model: String) -> Dictionary:
	if _props == null:
		_props = load("res://assets/ship/props.res")
	if not _props.parts.has(model):
		push_error("không có đồ vật: " + model)      # no-tr
		return {}
	return _props.parts[model]


# =====================================================================
# Vật liệu, texture
# =====================================================================

## Cờ người chơi chỉ phụ thuộc mẫu cờ đang chọn, không phụ thuộc màu sơn.
static func _flag_key(faction: String) -> String:
	if faction.begins_with("player"):
		return "player#" + str(Paint.look_of(faction)["flag"])
	return faction


static func _flag_tex(faction: String) -> ImageTexture:
	faction = _flag_key(faction)
	var key := "flag_" + faction
	if _tex.has(key):
		return _tex[key]
	var W := 96
	var H := 64
	var img := Image.create(W, H, true, Image.FORMAT_RGB8)
	var white := Color(0.93, 0.92, 0.88)
	var kind := faction.get_slice("@", 0)
	var nat := faction.get_slice("@", 1) if faction.contains("@") else ""
	var own_flag := faction.get_slice("#", 1) if faction.begins_with("player#") else ""
	for y in H:
		for x in W:
			var col: Color
			var p := Vector2(x, y)
			var np: Variant = Nations.flag_pixel(nat, x, y, W, H) if nat != "" else null
			if own_flag != "":
				np = Paint.flag_pixel(own_flag, x, y, W, H)
			if np != null:
				col = np
			elif kind == "pirate":
				col = Color(0.03, 0.03, 0.03)
				var skull := p.distance_to(Vector2(48, 24)) < 13.0 or (absf(x - 48.0) < 7.5 and y >= 30 and y < 41)
				var eyes := p.distance_to(Vector2(43, 23)) < 3.6 or p.distance_to(Vector2(53, 23)) < 3.6 or (absf(x - 48.0) < 1.5 and y >= 28 and y < 32)
				var teeth := (y >= 36 and y < 41) and (int(x) % 4 == 0) and absf(x - 48.0) < 7.5
				var bones := false
				for seg: Array in [[Vector2(22, 44), Vector2(74, 58)], [Vector2(74, 44), Vector2(22, 58)]]:
					var a: Vector2 = seg[0]
					var b: Vector2 = seg[1]
					var tt := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
					if p.distance_to(a.lerp(b, tt)) < 2.6 or p.distance_to(a) < 4.5 or p.distance_to(b) < 4.5:
						bones = true
				if (skull and not eyes and not teeth) or bones:
					col = white
			elif kind == "merchant":
				col = Color(0.10, 0.27, 0.66)
				if absf(y - 32.0) < 6.0 or absf(x - 34.0) < 6.0:
					col = white
			elif kind == "navy":
				# Cờ tuần tra: nền trắng, chữ thập xanh đậm chéo, viền đỏ.
				col = white
				var dd := absf((x - 48.0) * 0.67 - (y - 32.0))
				var dd2 := absf((x - 48.0) * 0.67 + (y - 32.0))
				if dd < 5.0 or dd2 < 5.0:
					col = Color(0.08, 0.16, 0.42)
				if y < 4 or y > H - 5:
					col = Color(0.70, 0.08, 0.08)
			else:
				col = Color(0.70, 0.07, 0.07)
				if y < 5 or y > H - 6:
					col = C_GOLD
				var sun := p.distance_to(Vector2(40, 32))
				if sun < 11.0 or (sun < 19.0 and int(floor((p - Vector2(40, 32)).angle() / (TAU / 16.0) + 16.0)) % 2 == 0 and sun > 13.0):
					col = C_GOLD
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


static func _noise_tex() -> NoiseTexture2D:
	if _tex.has("noise"):
		return _tex["noise"]
	var n := FastNoiseLite.new()
	n.frequency = 0.02
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	_tex["noise"] = t
	return t


## Độ cũ của tàu theo phe: hải quân cọ sơn luôn tay, cướp biển thì không.
static func age_of(faction: String) -> float:
	match faction.get_slice("@", 0):
		"navy":
			return 0.12
		"merchant":
			return 0.42
		"pirate":
			return 0.92
	return 0.28


static func _wood_mat(kind: String, path: String, boards: String, age: float) -> ShaderMaterial:
	var key := "%s_%d" % [kind, int(age * 100.0)]
	if _mats.has(key):
		return _mats[key]
	var m := _shader_mat(key, path)
	m.set_shader_parameter("board_a", load("res://assets/ship/%s_albedo.jpg" % boards))
	m.set_shader_parameter("board_n", load("res://assets/ship/%s_normal.jpg" % boards))
	m.set_shader_parameter("masks", load("res://assets/ship/masks.png"))
	m.set_shader_parameter("noise", _noise_tex())
	m.set_shader_parameter("age", age)
	return m


## Thân tàu (shaders/hull.gdshader).
static func _hull_mat(age := 0.35) -> ShaderMaterial:
	return _wood_mat("hull", "res://shaders/hull.gdshader", "board", age)


## Mặt boong (shaders/ship_deck.gdshader).
static func _deck_mat(age := 0.35) -> ShaderMaterial:
	return _wood_mat("deck", "res://shaders/ship_deck.gdshader", "deck", age)


## Cột, lan can, súng, đồ đạc (shaders/detail.gdshader). Tên uniform "noise" được salvage_kit.gd dùng lại.
static func _detail_mat(age := 0.35) -> ShaderMaterial:
	var key := "detail_%d" % int(age * 100.0)
	if _mats.has(key):
		return _mats[key]
	var m := _wood_mat("detail", "res://shaders/detail.gdshader", "board", age)
	for k: String in ["spar_a", "iron_a", "cloth_a"]:
		var f: String = {"spar_a": "spar", "iron_a": "iron", "cloth_a": "canvas"}[k]
		m.set_shader_parameter(k, load("res://assets/ship/%s_albedo.jpg" % f))
		m.set_shader_parameter(k.replace("_a", "_n"), load("res://assets/ship/%s_normal.jpg" % f))
	return m


static func _props_mat() -> Material:
	if _kit_mat == null:
		var m := _wood_mat("props", "res://shaders/ship_props.gdshader", "board", 0.0)
		m.set_shader_parameter("atlas_a", load("res://assets/ship/props_albedo.jpg"))
		m.set_shader_parameter("atlas_n", load("res://assets/ship/props_normal.jpg"))
		m.set_shader_parameter("atlas_m", load("res://assets/ship/props_orm.jpg"))
		_kit_mat = m
	return _kit_mat


## Kính cửa sổ, đèn trên boong: ban ngày là kính tối, tối thì có ánh đèn (set_night).
static func _glass_mat() -> ShaderMaterial:
	return _shader_mat("glass", "res://shaders/ship_glass.gdshader")


## Trời tối tới đâu (0 ngày .. 1 đêm): world.gd gọi khi độ sáng mặt trời đổi.
static func set_night(k: float) -> void:
	_glass_mat().set_shader_parameter("night", k)


static func _shader_mat(key: String, path: String) -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load(path)
	_mats[key] = m
	return m


## c2 / stripes: buồm sọc hai màu (stripes = số cặp sọc mỗi cánh, 0 = một màu).
static func _sail_mat(c: Color, c2 := Color.BLACK, stripes := 0.0, age := 0.3) -> ShaderMaterial:
	var key := "sail_%s_%d" % [c.to_html(), int(age * 100.0)]
	if stripes > 0.0:
		key += "_%s_%d" % [c2.to_html(), int(stripes)]
	if _mats.has(key):
		return _mats[key]
	var m := _shader_mat(key, "res://shaders/sail.gdshader")
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("cloth_a", load("res://assets/ship/canvas_albedo.jpg"))
	m.set_shader_parameter("cloth_n", load("res://assets/ship/canvas_normal.jpg"))
	m.set_shader_parameter("noise", _noise_tex())
	m.set_shader_parameter("age", age)
	if stripes > 0.0:
		m.set_shader_parameter("tint2", c2)
		m.set_shader_parameter("stripes", stripes)
	return m


static func _flag_mat(faction: String) -> ShaderMaterial:
	var worn := age_of(faction)
	faction = _flag_key(faction)
	var key := "flagmat_" + faction
	if _mats.has(key):
		return _mats[key]
	var m := _shader_mat(key, "res://shaders/flag.gdshader")
	m.set_shader_parameter("tex", _flag_tex(faction))
	m.set_shader_parameter("cloth_a", load("res://assets/ship/canvas_albedo.jpg"))
	m.set_shader_parameter("worn", worn)
	return m


static func _rope_mat() -> ShaderMaterial:
	return _shader_mat("rope", "res://shaders/ship_rope.gdshader")


# =====================================================================
# Hình dạng thân tàu (ShipLayout và ship.gd phụ thuộc — không đổi chữ ký)
# =====================================================================

## Dáng thân mặc định theo cỡ; tàu có "form" trong Game.SHIPS thì ghi đè từng số:
## fore = đoạn mũi thon (phần chiều dài), bluff = độ nhọn của mũi (nhỏ = mũi tù), sw = bề ngang đuôi, sf / sa = boong vồng
## lên ở mũi / đuôi (phần của F), tum = mạn phình rồi thu vào trên mớn nước, rb / rs = mũi / đuôi vươn ra (m).
static func profile(spec: Dictionary) -> Dictionary:
	var L: float = spec["length"]
	var big: bool = L >= 29.0
	var p := {
		"L": L, "B": float(spec["beam"]), "D": float(spec["draft"]), "F": float(spec["freeboard"]),
		"bul": 1.05 if big else 0.9,
		"qs": 0.72 if big else 0.76,
		"qh": clampf(L * 0.045, 0.7, 2.2),
		"fe": 0.15 if big else -1.0,
		"fh": 0.9 if big else 0.0,
		"rb": L * 0.07, "rs": L * 0.035,
		"n": int(spec.get("decks", 1)),
		"fore": 0.38, "bluff": 0.75, "sw": 0.72, "sf": 0.2, "sa": 0.2, "tum": 0.0, "beak": 1.0, "sprit": 1.0,
		"rig": str(spec.get("rig", "")),
	}
	var form: Dictionary = spec.get("form", {})
	for k: String in form:
		p[k] = float(form[k])
	return p


## Boong vồng lên hai đầu (m trên F).
static func sheer(p: Dictionary, t: float) -> float:
	return float(p.F) * float(p.sf if t < 0.5 else p.sa) * pow(absf(2.0 * t - 1.0), 2.2)


## Cao độ mép boong chính, không tính bậc lầu lái / boong mũi.
static func main_y(p: Dictionary, t: float) -> float:
	return p.F + sheer(p, t)


static func deck_y(p: Dictionary, t: float) -> float:
	var y := main_y(p, t)
	if t >= p.qs:
		y += p.qh
	elif t <= p.fe:
		y += p.fh
	return y


static func keel_y(p: Dictionary, t: float) -> float:
	var f := 1.0
	if t < 0.14:
		f = lerpf(0.35, 1.0, smoothstep(0.0, 0.14, t))
	elif t > 0.86:
		f = lerpf(1.0, 0.7, smoothstep(0.86, 1.0, t))
	return -p.D * f


## Nửa bề ngang mép boong ở trạm t, theo phần của nửa bề ngang tàu.
static func plan(p: Dictionary, t: float) -> float:
	if t < p.fore:
		return pow(sin((t / p.fore) * PI * 0.5), p.bluff)
	if t > 0.7:
		var u := (t - 0.7) / 0.3
		return lerpf(1.0, p.sw, u * u)
	return 1.0


## Ngược của plan ở phần mũi: trạm có bề ngang bằng k phần.
static func plan_t(p: Dictionary, k: float) -> float:
	return float(p.fore) * asin(pow(clampf(k, 0.0, 1.0), 1.0 / float(p.bluff))) / (PI * 0.5)


static func _shape(t: float) -> float:
	if t < 0.4:
		return lerpf(1.35, 0.55, smoothstep(0.0, 0.4, t))
	return lerpf(0.55, 0.85, smoothstep(0.75, 1.0, t))


## Nửa bề ngang của thân tàu ở vị trí t (0 = mũi, 1 = đuôi) và độ cao y.
static func half_breadth(p: Dictionary, t: float, y: float) -> float:
	var wd: float = p.B * 0.5 * plan(p, t)
	var dy := deck_y(p, t)
	if y >= dy:
		return wd * (1.0 - (0.05 + 0.6 * float(p.tum)) * (y - dy) / p.bul)
	# Dáng mặt cắt tính theo boong chính: qua bậc lầu lái, boong mũi thân tàu vẫn liền một mặt, không gãy khúc.
	dy = main_y(p, t)
	if y >= dy:
		return wd
	var ky := keel_y(p, t)
	var s := clampf((y - ky) / (dy - ky), 0.0, 1.0)
	var w := wd * pow(sin(s * PI * 0.5), _shape(t))
	if p.tum > 0.0:
		# Mạn phình: rộng nhất sát mớn nước, thu dần lên mép boong (mép boong giữ nguyên).
		var k := y / dy if y > 0.0 else y / ky
		w *= 1.0 + float(p.tum) * (1.0 - (pow(k, 1.6) if y > 0.0 else k * k)) * smoothstep(0.02, 0.22, t)
	return w


static func z_at(p: Dictionary, t: float, y: float) -> float:
	var z: float = (t - 0.5) * p.L
	var ky := keel_y(p, t)
	var top: float = deck_y(p, t) + p.bul
	var yn := clampf((y - ky) / (top - ky), 0.0, 1.0)
	if t < 0.25:
		var a := 1.0 - t / 0.25
		z -= p.rb * yn * a * a
	elif t > 0.85:
		var b := (t - 0.85) / 0.15
		z += p.rs * yn * b * b
	return z


## Điểm trên vỏ tàu tại (t, y), mạn sx (+1 phải, -1 trái).
static func _hp(p: Dictionary, t: float, y: float, sx: float) -> Vector3:
	return Vector3(half_breadth(p, t, y) * sx, y, z_at(p, t, y))


## Các hàng ngang của vỏ; dải màu giữa hai hàng xem _build_hull (BANDS).
static func _rows(p: Dictionary, t: float) -> Array:
	var ky := keel_y(p, t)
	var dy := deck_y(p, t)
	var my := main_y(p, t)
	return [ky, ky * 0.8, ky * 0.55, ky * 0.25, 0.0, 0.24, lerpf(0.24, my * 0.5, 0.5), my * 0.5, my * 0.75, my - 0.6 if dy - my < 0.3 else my, dy - 0.25, dy, dy + p.bul]


static func _stations(p: Dictionary) -> Array:
	var ts: Array = []
	# Mũi tù và mạn cong gắt ở hai đầu: trạm dày hơn ở đó.
	for i in 13:
		ts.append(0.2 * pow(i / 12.0, 1.5))
	for i in range(1, 27):
		ts.append(0.2 + 0.8 * i / 26.0)
	for step: float in [p.qs, p.fe]:
		if step > 0.0:
			ts.append(step - 0.004)
			ts.append(step + 0.0005)
	ts.sort()
	return ts


## Toạ độ ván vỏ (shaders/hull.gdshader): trừ độ cong boong để mạch ván chạy song song mép mạn.
static func _plank_uv(p: Dictionary, z: float, y: float) -> Vector2:
	return Vector2(z, y - sheer(p, clampf(z / float(p.L) + 0.5, 0.0, 1.0)) * clampf(y / float(p.F), 0.0, 1.0))


static func _build_hull(root: Node3D, p: Dictionary, col: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sd := SurfaceTool.new()
	sd.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Mỗi dải nằm giữa hai hàng của _rows. Alpha: 1 = sơn, 0 = gỗ quét dầu.
	var bands: Array = [col.bottom, col.bottom, col.bottom, col.bottom, col.boot, col.hull, col.hull, col.hull_b, col.hull_b, col.hull_b, col.wale, col.stripe]
	bands = bands.map(func(c: Color) -> Color: return Color(c.r, c.g, c.b, 1.0 if absf(c.a - M_PAINT) < 0.01 else 0.0))
	var nb := bands.size()
	var ts := _stations(p)
	var hole: Dictionary = ShipLayout.stairs(p)[0]
	var hole_a: float = ShipLayout.t_of(p, minf(hole.z_top, hole.z_bot))
	var hole_b: float = ShipLayout.t_of(p, maxf(hole.z_top, hole.z_bot))
	ts.append(hole_a)
	ts.append(hole_b)
	ts.sort()
	var prev: Array = []
	for i in ts.size():
		var t: float = ts[i]
		var pts: Array = []
		for y: float in _rows(p, t):
			pts.append(Vector3(half_breadth(p, t, y), y, z_at(p, t, y)))
		if i > 0:
			for r in nb:
				var a: Vector3 = prev[r]
				var b: Vector3 = pts[r]
				var c: Vector3 = pts[r + 1]
				var d: Vector3 = prev[r + 1]
				st.set_color(bands[r])
				for q: Vector3 in [a, b, c, a, c, d]:
					st.set_uv2(_plank_uv(p, q.z, q.y))
					st.add_vertex(q)
				for q: Vector3 in [b, a, d, b, d, c]:
					st.set_uv2(_plank_uv(p, q.z, q.y) + Vector2(31.7, 0.0))      # mạn trái lệch ván với mạn phải
					st.add_vertex(Vector3(-q.x, q.y, q.z))
			# Mặt boong
			var dl: Vector3 = prev[nb - 1]
			var dr: Vector3 = pts[nb - 1]
			var mid: float = (t + float(ts[i - 1])) * 0.5
			if float(ts[i - 1]) < float(p.qs) and t > float(p.qs) and dr.y > dl.y + 0.05:
				# Bậc lầu lái: gập vuông góc nằm gọn trong vách lầu lái (z = zq - 0.035), không để mặt ván dốc
				# chéo qua vách / khung cửa / vách trong khoang thuyền trưởng (đè hình).
				var zm := ShipLayout.z_of(p, float(p.qs)) - 0.035
				var xv := lerpf(dl.x, dr.x, clampf((zm - dl.z) / maxf(dr.z - dl.z, 0.001), 0.0, 1.0))
				# Mặt đứng chừa lỗ cửa khoang thuyền trưởng (nếu có): mép lỗ nằm trong khung cửa.
				var xd: float = float(ShipLayout.cabin(p).get("door", -1.0)) + 0.05
				var risers: Array = [[-xv, xv]] if xd <= 0.0 else [[-xv, -xd], [xd, xv]]
				var vs: Array = [
						Vector3(-dl.x, dl.y, dl.z), Vector3(dl.x, dl.y, dl.z), Vector3(xv, dl.y, zm), Vector3(-dl.x, dl.y, dl.z), Vector3(xv, dl.y, zm), Vector3(-xv, dl.y, zm),
						Vector3(-xv, dr.y, zm), Vector3(xv, dr.y, zm), Vector3(dr.x, dr.y, dr.z), Vector3(-xv, dr.y, zm), Vector3(dr.x, dr.y, dr.z), Vector3(-dr.x, dr.y, dr.z)]
				for rs: Array in risers:
					var ra: float = rs[0]
					var rb: float = rs[1]
					vs.append_array([Vector3(ra, dl.y, zm), Vector3(rb, dl.y, zm), Vector3(rb, dr.y, zm), Vector3(ra, dl.y, zm), Vector3(rb, dr.y, zm), Vector3(ra, dr.y, zm)])
				sd.set_color(col.deck)
				for v: Vector3 in vs:
					sd.set_uv(Vector2(v.x, v.z + v.y))
					sd.add_vertex(v)
				prev = pts
				continue
			var strips: Array = [[-1.0, 1.0]]
			if mid > hole_a and mid < hole_b:
				strips = [[-1.0, NAN], [NAN, 1.0]]
			sd.set_color(col.deck)
			for k in strips.size():
				# Mép dải: -1 / 1 là lan can, NAN là mép miệng thang.
				var la: Vector3 = Vector3(-dl.x, dl.y, dl.z) if k == 0 or strips.size() == 1 else Vector3(hole.x1, dl.y, dl.z)
				var lb: Vector3 = Vector3(-dr.x, dr.y, dr.z) if k == 0 or strips.size() == 1 else Vector3(hole.x1, dr.y, dr.z)
				var ra: Vector3 = dl if k == 1 or strips.size() == 1 else Vector3(hole.x0, dl.y, dl.z)
				var rb: Vector3 = dr if k == 1 or strips.size() == 1 else Vector3(hole.x0, dr.y, dr.z)
				for v: Vector3 in [la, ra, rb, la, rb, lb]:
					sd.set_uv(Vector2(v.x, v.z))
					sd.add_vertex(v)
		prev = pts
	# Đuôi tàu (transom)
	var stern: Color = Color(col.stern.r, col.stern.g, col.stern.b, 1.0 if absf(col.stern.a - M_PAINT) < 0.01 else 0.0)
	for r in nb:
		var a2: Vector3 = prev[r]
		var c2: Vector3 = prev[r + 1]
		st.set_color(bands[r] if r < 6 else stern)
		for v: Vector3 in [a2, Vector3(-a2.x, a2.y, a2.z), c2, c2, Vector3(-a2.x, a2.y, a2.z), Vector3(-c2.x, c2.y, c2.z)]:
			st.set_uv2(Vector2(v.x + 60.0, v.y))
			st.add_vertex(v)
	st.generate_normals()
	st.index()
	sd.generate_normals()
	sd.index()
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	hull.mesh = st.commit()
	hull.material_override = _hull_mat(col.age)
	hull.set_instance_shader_parameter("inner", col.inner)
	root.add_child(hull)
	var deck := MeshInstance3D.new()
	deck.name = "Deck"
	deck.mesh = sd.commit()
	deck.material_override = _deck_mat(col.age)
	root.add_child(deck)


## Nẹp gỗ chạy dọc thân tàu ở độ cao yf(t): nhô ra out_off, ăn vào in_off, cao 2*hh. Liền một mạch, thớ gỗ chạy dọc.
static func _rail(g: Geo, p: Dictionary, yf: Callable, out_off: float, in_off: float, hh: float, col: Color, t0 := 0.0, t1 := 1.0) -> void:
	var ring: Array = []      # trạm: [bốn góc, hướng ra ngoài]
	for t: float in _stations(p):
		if t < t0 or t > t1:
			continue
		var y: float = yf.call(t)
		var hb := half_breadth(p, t, y)
		var z := z_at(p, t, y)
		var xo := hb + out_off
		var xi := maxf(hb - in_off, 0.0)
		ring.append([[Vector3(xo, y - hh, z), Vector3(xo, y + hh, z), Vector3(xi, y + hh, z), Vector3(xi, y - hh, z)], Vector3.RIGHT])
	if ring.size() < 2:
		return
	for i in ring.size():
		var a: Vector3 = ring[maxi(i - 1, 0)][0][0]
		var b: Vector3 = ring[mini(i + 1, ring.size() - 1)][0][0]
		var d := b - a
		ring[i][1] = Vector3(d.z, 0.0, -d.x).normalized()
	var u := 0.0
	var wx := out_off + in_off
	for i in range(1, ring.size()):
		var q0: Array = ring[i - 1][0]
		var q1: Array = ring[i][0]
		var u1 := u + (q0[0] as Vector3).distance_to(q1[0])
		var o0: Vector3 = ring[i - 1][1]
		var o1: Vector3 = ring[i][1]
		for k in 4:
			var k2 := (k + 1) % 4
			var w := hh * 2.0 if k % 2 == 0 else wx
			var n0 := o0 if k == 0 else (Vector3.UP if k == 1 else (-o0 if k == 2 else Vector3.DOWN))
			var n1 := o1 if k == 0 else (Vector3.UP if k == 1 else (-o1 if k == 2 else Vector3.DOWN))
			for sx: float in [1.0, -1.0]:
				var m := Vector3(sx, 1, 1)
				g.strip(q0[k] * m, q1[k] * m, q1[k2] * m, q0[k2] * m, n0 * m, n1 * m, n1 * m, n0 * m, u, u1, 0.0, w, 0.0, 1.0, col)
		u = u1


## Dải sơn áp ngoài vỏ (dải pháo của tàu chiến): từ y0(t) tới y1(t).
static func _paint_strip(g: Geo, p: Dictionary, y0: Callable, y1: Callable, col: Color, t0: float, t1: float) -> void:
	var prev: Array = []
	for t: float in _stations(p):
		if t < t0 or t > t1:
			continue
		var cur: Array = []
		for k in 4:
			var y: float = lerpf(y0.call(t), y1.call(t), k / 3.0)
			cur.append(_hp(p, t, y, 1.0) + Vector3(0.014, 0, 0))
		if not prev.is_empty():
			for k in 3:
				for sx: float in [1.0, -1.0]:
					var m := Vector3(sx, 1, 1)
					var a: Vector3 = prev[k]
					var b: Vector3 = cur[k]
					var nn: Vector3 = ((cur[k + 1] as Vector3) - a).cross(b - a).normalized()
					if nn.x < 0.0:
						nn = -nn
					nn *= m
					g.strip(a * m, b * m, cur[k + 1] * m, prev[k + 1] * m, nn, nn, nn, nn, a.z, b.z, a.y, cur[k + 1].y, 0.5, 0.5, col)
		prev = cur


static func _build_hull_trim(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.det
	var bul: float = p.bul
	var L: float = p.L
	# Nẹp trên lan can (tay vịn rộng), nẹp chính dưới mép boong, nẹp thấp giữa thân.
	_rail(g, p, func(t: float) -> float: return deck_y(p, t) + bul + 0.045, 0.09, 0.19, 0.045, col.cap)
	_rail(g, p, func(t: float) -> float: return deck_y(p, t) + bul - 0.05, 0.045, 0.02, 0.04, col.cap)
	_rail(g, p, func(t: float) -> float: return deck_y(p, t) - 0.13, 0.08, 0.02, 0.10, col.wale)
	_rail(g, p, func(t: float) -> float: return deck_y(p, t) + 0.03, 0.045, 0.02, 0.035, col.trim)
	_rail(g, p, func(t: float) -> float: return main_y(p, t) * 0.5, 0.05, 0.02, 0.06, col.wale, 0.03, 1.0)
	# Hai đai gỗ dày (wales) ôm thân ngay trên mớn nước, sơn hắc ín: nét đặc trưng tàu thế kỷ 18.
	var black := mat_of((col.wale as Color).lerp(C_TAR, 0.6), M_WOOD)
	var F: float = p.F
	var levels := _gun_levels(cx)
	# Tàu có tầng pháo dưới: đai chạy ngang ngay dưới hàng lỗ pháo thấp nhất (sàn pháo phẳng), không cắt chéo dải sơn.
	var wy := func(t: float) -> float: return F * 0.30 + sheer(p, t) * 0.6
	if not levels.is_empty():
		var low_y := INF
		for gl: int in levels:
			low_y = minf(low_y, ShipLayout.level_y(p, gl))
		wy = func(t: float) -> float: return maxf(low_y - 0.17 - F * 0.035, 0.34) + sheer(p, t) * 0.12
	_rail(g, p, wy, 0.10, 0.03, F * 0.035, black)
	if L >= 29.0:
		_rail(g, p, func(t: float) -> float: return maxf(wy.call(t) - F * 0.11, 0.12), 0.09, 0.03, F * 0.028, black)
		# Lỗ thoát nước sát mặt boong: ống chì thò ra mạn.
		for k in range(1, 9):
			var t := 0.2 + k * 0.08
			var y := deck_y(p, t) + 0.05
			var hb := half_breadth(p, t, y)
			for sx: float in [1.0, -1.0]:
				g.cyl(Vector3((hb - 0.02) * sx, y, z_at(p, t, y)), Vector3((hb + 0.13) * sx, y - 0.02, z_at(p, t, y)), 0.055, 0.055, C_IRON, 8)
				g.cyl(Vector3((hb + 0.128) * sx, y - 0.02, z_at(p, t, y)), Vector3((hb + 0.131) * sx, y - 0.02, z_at(p, t, y)), 0.044, 0.044, C_VOID, 8, true)
	for gl: int in levels:
		var ry := ShipLayout.level_y(p, gl) - 0.05
		if bool(col.chequer):
			_paint_strip(g, p, func(_t: float) -> float: return ry + 0.10, func(_t: float) -> float: return ry + 1.10, col.stripe, 0.03, 1.0)
		_rail(g, p, func(_t: float) -> float: return ry, 0.05, 0.02, 0.05, col.wale, 0.05, 1.0)
	# Cọc lan can phía trong mạn: khung sườn đỡ ván mạn, nhìn từ trên boong không còn là một mặt phẳng.
	var rib: Color = (col.inner as Color).darkened(0.18)
	var z := ShipLayout.z_of(p, 0.09)
	while z < ShipLayout.z_of(p, 0.985):
		var t := ShipLayout.t_of(p, z)
		if absf(t - float(p.qs)) > 0.012 and absf(t - float(p.fe)) > 0.012:
			var y := deck_y(p, t)
			var x0 := half_breadth(p, t, y + 0.02)
			var x1 := half_breadth(p, t, y + bul)
			for sx: float in [1.0, -1.0]:
				var a := Vector3((x0 - 0.085) * sx, y, z)
				var b := Vector3((x1 - 0.085) * sx, y + bul, z)
				g.box((a + b) * 0.5, Vector3(0.11, a.distance_to(b), 0.13), rib, Basis(Vector3.BACK, atan2(a.x - b.x, bul)))
		z += 1.15


# =====================================================================
# Mũi và đuôi
# =====================================================================

## Mặt phẳng dày trong mặt YZ (sống mũi, bánh lái): hai mép trước / sau theo hàng, dày 2 * hw.
static func _slab(g: Geo, rows: Array, hw: float, col: Color) -> void:
	for i in range(1, rows.size()):
		var a: Array = rows[i - 1]      # [y, z trước, z sau, nửa dày (tuỳ chọn)]
		var b: Array = rows[i]
		var wa: float = a[3] if a.size() > 3 else hw
		var wb: float = b[3] if b.size() > 3 else hw
		for sx: float in [1.0, -1.0]:
			g.quad(Vector3(wa * sx, a[0], a[1]), Vector3(wa * sx, a[0], a[2]), Vector3(wb * sx, b[0], b[2]), Vector3(wb * sx, b[0], b[1]), col)
		g.quad(Vector3(-wa, a[0], a[1]), Vector3(wa, a[0], a[1]), Vector3(wb, b[0], b[1]), Vector3(-wb, b[0], b[1]), col)
		g.quad(Vector3(-wa, a[0], a[2]), Vector3(wa, a[0], a[2]), Vector3(wb, b[0], b[2]), Vector3(-wb, b[0], b[2]), col)
	var top: Array = rows[rows.size() - 1]
	var wt: float = top[3] if top.size() > 3 else hw
	g.quad(Vector3(-wt, top[0], top[1]), Vector3(wt, top[0], top[1]), Vector3(wt, top[0], top[2]), Vector3(-wt, top[0], top[2]), col)


## Đường cong mềm qua các điểm (gỗ uốn), dày r0 -> r1.
static func _curve(g: Geo, pts: Array, r0: float, r1: float, col: Color, seg := 6, sub := 4) -> void:
	var n := pts.size()
	var prev: Vector3 = pts[0]
	var total := (n - 1) * sub
	for k in range(1, total + 1):
		var u := k / float(sub)
		var i := mini(int(u), n - 2)
		var f := u - i
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, n - 1)]
		var q := p1.cubic_interpolate(p2, p0, p3, f)
		g.cyl(prev, q, lerpf(r0, r1, (k - 1) / float(total)), lerpf(r0, r1, k / float(total)), col, seg)
		prev = q


static func _build_bow(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.det
	var kit: Kit = cx.kit
	var L: float = p.L
	var sc: float = cx.sc
	var rail0: float = deck_y(p, 0.0) + p.bul
	var bsp := ShipLayout.bowsprit(p)
	var bs_dir: Vector3 = bsp.dir
	var bs_r: float = bsp.r
	var front: float = bsp.front
	var rest: float = bsp.rest
	# Sống mũi: tấm gỗ dày rẽ nước, phình ra thành mỏ (knee of the head) đỡ tượng mũi dưới xà.
	var beak: float = p.beak
	var knee := 1.25 * sc * beak            # mỏ vươn ra trước sống mũi (m)
	var rows: Array = []
	var ky := keel_y(p, 0.0)
	var y_h := rail0 - 0.35 * sc
	for i in 13:
		var u := i / 12.0
		var y := lerpf(ky, y_h, u)
		var z := z_at(p, 0.0, y)
		var f := lerpf(0.16, 0.34, smoothstep(0.0, 0.5, u)) * sc + knee * pow(smoothstep(0.45, 1.0, u), 1.7)
		rows.append([y, z - f, z + 0.12, (0.15 - 0.04 * u) * sc])
	_slab(g, rows, 0.13 * sc, col.wale)
	# Phần trên mỏ khép dần vào chân xà mũi.
	var tipz: float = rows[12][1]
	_slab(g, [[y_h, tipz, front + 0.1], [y_h + 0.22 * sc, tipz + 0.10 * sc, front + 0.1], [rest - bs_r * 0.4, front - 0.35 * sc, front + 0.1]], 0.10 * sc, col.wale)
	# Xà mũi (bowsprit): gốc trong thân, chui lên khỏi boong, tì lên đầu sống mũi rồi vươn chéo ra trước;
	# đầu xà chính nối thêm một xà nhỏ (jib-boom). Xem ShipLayout.bowsprit.
	var mast_r: float = cx.mast_r
	var bs_a: Vector3 = bsp.heel
	var bs_out: Vector3 = bsp.out
	var bs_cap: Vector3 = bsp.cap
	var bs_b: Vector3 = bsp.tip
	g.cyl(bs_a, bs_cap, bs_r * 1.08, mast_r * 0.5, col.mast, 12, true, true)
	var boom_up := Vector3(0.0, bs_r * 0.75, 0.0)
	g.cyl(bs_cap - bs_dir * (bs_cap.distance_to(bs_b) * 0.54) + boom_up, bs_b + boom_up, mast_r * 0.4, mast_r * 0.22, col.mast, 9, true, true)
	g.box(bs_cap + boom_up * 0.5, Vector3(mast_r * 1.2, bs_r + mast_r * 1.1, 0.22), C_IRON)
	var at_front := Vector3(0.0, rest, front)
	# Dây bó xà vào mỏ (gammoning): chín vòng thừng quấn khít.
	for k in 9:
		var c := at_front - bs_dir * (0.42 - k * 0.055) + bs_dir * (0.55 * sc)
		g.cyl(c - bs_dir * 0.026, c + bs_dir * 0.026, bs_r * 1.13, bs_r * 1.13, C_HEMP, 10, true)
		for sx: float in [1.0, -1.0]:
			g.cyl(c + Vector3(bs_r * 1.05 * sx, 0, 0), Vector3(0.10 * sc * sx, y_h - 0.15, c.z - 0.05), 0.022, 0.022, C_HEMP, 5)
	# Hai trụ đầu sống mũi (knightheads) ôm hai bên xà.
	var kz := front + 0.4
	var kyh := rest - 0.4 * tan(ShipLayout.BOWSPRIT_STEEVE)
	for sx0: float in [1.0, -1.0]:
		g.cyl(Vector3((bs_r + 0.08) * sx0, rail0 - 0.5, kz), Vector3((bs_r + 0.08) * sx0, kyh + bs_r * 0.7, kz), 0.09 * sc, 0.08 * sc, col.wale, 8, true)
	# Cổ gỗ chèn quanh chỗ xà chui lên khỏi boong.
	var fy := bs_out.y
	g.box(Vector3(0.0, fy + 0.06, bs_out.z - 0.15), Vector3(bs_r * 2.0 + 0.3, 0.12, 0.5), (col.wale as Color).darkened(0.15))
	# Vật cản theo từng khúc xà nhô trên boong: người đi hai bên.
	var z1 := bs_out.z
	while z1 > front + 0.2:
		var z0 := maxf(front + 0.2, z1 - 0.4)
		var top := rest - (z0 - front) * tan(ShipLayout.BOWSPRIT_STEEVE) + bs_r
		_foot(cx, "xa_mui", 0, Vector3(-bs_r, ShipLayout.floor_y(p, 0.0, z1), z0), Vector3(bs_r, top, z1))
		z1 = z0
	cx["bs_a"] = bs_a
	cx["bs_b"] = bs_b
	# Tượng mũi trên mỏ. Tàu lớn: sư tử thếp vàng; tàu nhỏ: đầu cuộn chạm (billet head).
	var neck := Vector3(0.0, y_h + 0.02, tipz + 0.12 * sc)
	var gilt: Color = col.gilt
	if L >= 34.0 and not bool(col.shabby):
		var head := neck + Vector3(0, 0.62, -0.42) * sc
		_curve(g, [neck + Vector3(0, -0.75, 0.42) * sc, neck + Vector3(0, -0.12, -0.10) * sc, neck + Vector3(0, 0.36, -0.22) * sc, head], 0.13 * sc, 0.20 * sc, gilt, 9, 3)
		for sx: float in [1.0, -1.0]:
			_curve(g, [neck + Vector3(0.12 * sx, 0.22, -0.10) * sc, neck + Vector3(0.24 * sx, 0.04, -0.34) * sc, neck + Vector3(0.10 * sx, -0.10, -0.52) * sc], 0.075 * sc, 0.05 * sc, gilt, 7, 3)
		kit.add("lion", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 1.55 * sc), head + Vector3(0, -0.32, 0.02) * sc), Color(1.25, 0.88, 0.36))
	else:
		# Cuộn xoắn hai vòng.
		var pts: Array = [neck + Vector3(0, -0.6, 0.38) * sc]
		for k in 11:
			var a := -0.6 + k * 0.62
			var r := (0.30 - 0.024 * k) * sc
			pts.append(neck + Vector3(0, 0.28 * sc + sin(a) * r, 0.02 - cos(a) * r))
		_curve(g, pts, 0.10 * sc, 0.045 * sc, gilt if not bool(col.shabby) else col.wale, 7, 2)
	# Lan can đầu mũi: ba thanh cong từ mạn quét xuống ôm lấy tượng, nan đứng nối giữa.
	var big := L >= 30.0
	for sx: float in [1.0, -1.0]:
		var ends: Array = []
		for k in (3 if big else 2):
			var ta := 0.050 + 0.014 * k
			var ya: float = rail0 - 0.05 - k * 0.42 * sc
			var from := _hp(p, ta, ya, sx)
			var to := neck + Vector3(0.11 * sx, -0.02 - 0.30 * k, 0.10 + 0.20 * k) * sc
			var m1 := from.lerp(to, 0.42) + Vector3(0.16 * sx, -0.30, 0) * sc
			var m2 := from.lerp(to, 0.76) + Vector3(0.05 * sx, -0.26, 0) * sc
			_curve(g, [from, m1, m2, to], 0.075 * sc, 0.045 * sc, col.trim if k == 0 else col.wale, 6, 4)
			ends.append([from, m1, m2, to])
		if big:
			for j in 4:
				var u := 0.16 + j * 0.24
				var a: Vector3 = (ends[0][0] as Vector3).lerp(ends[0][3], u) + Vector3(0.10 * sx, -0.24 * sin(u * PI), 0) * sc
				var b: Vector3 = (ends[2][0] as Vector3).lerp(ends[2][3], u) + Vector3(0.10 * sx, -0.24 * sin(u * PI), 0) * sc
				g.cyl(a, b, 0.05 * sc, 0.045 * sc, col.wale, 6)
	# Dây xích chằng dưới xà (bobstay) và dây chằng hai bên.
	var ropes: Ropes = cx.rope
	ropes.seg(bs_cap, Vector3(0.0, 0.5, z_at(p, 0.0, 0.5) - 0.3 * sc), 0.035 * sc, C_TAR)
	ropes.seg(bs_cap + bs_dir * -1.2, Vector3(0.0, 1.1, z_at(p, 0.0, 1.1) - 0.34 * sc), 0.035 * sc, C_TAR)
	ropes.seg(bs_b + boom_up, bs_cap + Vector3(0.0, -0.9 * sc, 0.05), 0.02 * sc, C_TAR)
	g.cyl(bs_cap, bs_cap + Vector3(0.0, -1.0 * sc, 0.05), 0.045 * sc, 0.03 * sc, col.mast, 6, true, true)
	ropes.seg(bs_cap + Vector3(0.0, -0.9 * sc, 0.05), Vector3(0.0, 1.5, z_at(p, 0.0, 1.5) - 0.34 * sc), 0.02 * sc, C_TAR)
	for sx: float in [1.0, -1.0]:
		ropes.seg(bs_cap, _hp(p, 0.06, rail0 - 0.7, sx), 0.026 * sc, C_TAR)
	# Neo: xà treo có đầu chạm, thân sắt rèn, đòn ngang gỗ đai sắt, hai mỏ cong; dây neo to chui lỗ mũi.
	for sx: float in [1.0, -1.0]:
		var t := 0.085
		var ry: float = deck_y(p, t) + p.bul
		var hb := half_breadth(p, t, ry)
		var z := z_at(p, t, ry)
		var c_in := Vector3((hb - 0.2) * sx, ry + 0.05, z + 0.2)
		var c_out := Vector3((hb + 0.75 * sc) * sx, ry + 0.22, z - 0.25)
		var cd := (c_out - c_in).normalized()
		var cb := Basis(cd, Vector3.UP, cd.cross(Vector3.UP)).orthonormalized()
		g.box((c_in + c_out) * 0.5, Vector3(c_in.distance_to(c_out), 0.22 * sc, 0.22 * sc), col.wale, cb)
		g.box(c_out + cd * 0.01, Vector3(0.05, 0.26 * sc, 0.26 * sc), col.trim, cb)
		var top := c_out + Vector3(0, -0.35, 0)
		ropes.seg(c_out + Vector3(0, -0.1, 0.04), top, 0.03 * sc, C_HEMP)
		ropes.seg(c_out + Vector3(0, -0.1, -0.04), top, 0.03 * sc, C_HEMP)
		var s2 := 1.5 * sc
		var bot := top + Vector3(0, -s2, 0)
		g.lathe(top, Vector3.DOWN, [Vector2(0.045, 0), Vector2(0.05, s2 * 0.5), Vector2(0.075, s2 * 0.96), Vector2(0.05, s2 * 1.03)].map(func(q: Vector2) -> Vector2: return Vector2(q.x * sc, q.y)), C_IRON, 8)
		g.ring(top + Vector3(0, 0.1 * sc, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.12 * sc, 0.022 * sc, C_IRON, 10)
		for e: float in [1.0, -1.0]:
			g.cyl(top + Vector3(0, -0.14 * sc, 0), top + Vector3(0, -0.14 * sc, 0.72 * sc * e), 0.085 * sc, 0.045 * sc, col.wale, 8, true)
			for f: float in [0.18, 0.48]:
				g.cyl(top + Vector3(0, -0.14 * sc, (f - 0.02) * sc * e), top + Vector3(0, -0.14 * sc, (f + 0.02) * sc * e), (0.092 - 0.05 * f) * sc, (0.092 - 0.05 * f) * sc, C_IRON, 8)
			# Tay neo cong lên, mỏ hình xẻng.
			_curve(g, [bot, bot + Vector3(0.24 * e, 0.02, 0) * sc, bot + Vector3(0.44 * e, 0.17, 0) * sc, bot + Vector3(0.56 * e, 0.42, 0) * sc], 0.062 * sc, 0.03 * sc, C_IRON, 7, 2)
			var pc := bot + Vector3(0.47 * e, 0.27, 0) * sc
			g.box(pc, Vector3(0.05, 0.30, 0.26) * sc, C_IRON, Basis(Vector3.BACK, -0.45 * e))
		var hole := _hp(p, 0.030, deck_y(p, 0.03) - 0.55 * sc, sx)
		g.ring(hole + Vector3(0.02 * sx, 0, -0.02), Vector3.UP, Vector3(-0.35 * sx, 0, 1).normalized(), 0.15 * sc, 0.045 * sc, C_IRON, 10)
		g.cyl(hole - Vector3(0.05 * sx, 0, 0), hole + Vector3(0.035 * sx, 0, 0), 0.14 * sc, 0.14 * sc, C_VOID, 10, true)
		_curve(g, [hole, hole.lerp(top, 0.35) + Vector3(0.25 * sx, -0.75, -0.1) * sc, hole.lerp(top, 0.8) + Vector3(0.1 * sx, -0.45, 0) * sc, top + Vector3(0, 0.1 * sc, 0)], 0.05 * sc, 0.05 * sc, C_HEMP, 6, 4)


## Đèn tàu nhiều mặt: đế và chóp tiện, sáu nẹp, kính. s = cỡ (1 = cao ~0,55 m).
static func _ship_lantern(g: Geo, gl: Geo, at: Vector3, s: float, metal := C_IRON) -> void:
	g.lathe(at + Vector3(0, -0.24 * s, 0), Vector3.UP, [Vector2(0.03 * s, 0), Vector2(0.07 * s, 0.02 * s), Vector2(0.13 * s, 0.05 * s), Vector2(0.14 * s, 0.075 * s), Vector2(0.10 * s, 0.08 * s)], metal, 8)
	gl.cyl(at + Vector3(0, -0.16 * s, 0), at + Vector3(0, 0.12 * s, 0), 0.095 * s, 0.13 * s, C_GLASS, 6, false, false, true)
	for k in 6:
		var a := TAU * k / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		g.cyl(at + d * 0.10 * s + Vector3(0, -0.16 * s, 0), at + d * 0.137 * s + Vector3(0, 0.12 * s, 0), 0.011 * s, 0.011 * s, metal, 4)
	g.lathe(at + Vector3(0, 0.12 * s, 0), Vector3.UP, [Vector2(0.155 * s, 0), Vector2(0.15 * s, 0.02 * s), Vector2(0.09 * s, 0.075 * s), Vector2(0.05 * s, 0.10 * s), Vector2(0.052 * s, 0.13 * s), Vector2(0.02 * s, 0.15 * s), Vector2(0.026 * s, 0.175 * s), Vector2(0.0, 0.20 * s)], metal, 8)


## Một ô cửa sổ kính chì có khung, nẹp chia, bậu và mũ. bs: x = ngang, y = lên, z = ra ngoài.
static func _window(g: Geo, gl: Geo, at: Vector3, bs: Basis, w: float, h: float, frame: Color, cap: Color) -> void:
	var pane := Color(C_GLASS.r, C_GLASS.g, C_GLASS.b, 0.5)
	gl.box(at + bs.z * 0.012, Vector3(w, h, 0.02), pane, bs)
	for sx: float in [-1.0, 1.0]:
		g.box(at + bs.x * sx * (w * 0.5 + 0.035) + bs.z * 0.05, Vector3(0.075, h + 0.06, 0.12), frame, bs)
	g.box(at + bs.y * (h * 0.5 + 0.045) + bs.z * 0.065, Vector3(w + 0.20, 0.09, 0.15), cap, bs)
	g.box(at - bs.y * (h * 0.5 + 0.035) + bs.z * 0.075, Vector3(w + 0.22, 0.07, 0.18), frame, bs)
	g.box(at + bs.z * 0.035, Vector3(0.035, h, 0.03), frame, bs)
	g.box(at + bs.z * 0.035 + bs.y * h * 0.12, Vector3(w, 0.032, 0.03), frame, bs)


## Ban công kín bên hông lầu đuôi (quarter gallery): thân nửa bát giác, chân thon, mái vòm, cửa sổ từng mặt.
static func _quarter_gallery(g: Geo, gl: Geo, c: Vector3, sx: float, rx: float, rz: float, h: float, tiers: int, col: Dictionary) -> void:
	var y0 := c.y - h * 0.5
	var top := y0 + h * tiers
	# [độ cao, tỉ lệ bề ngang, màu của dải phía trên hàng này]
	var lv: Array = [[y0 - h * 0.85, 0.10, col.wale], [y0 - h * 0.55, 0.42, col.wale], [y0 - h * 0.18, 0.82, col.stern], [y0, 1.0, col.stern]]
	for k in tiers:
		lv.append([y0 + h * (k + 1), 1.0 - 0.06 * (k + 1), col.stern])
	lv[lv.size() - 1][2] = col.wale
	lv.append([top + h * 0.22, 0.62, col.wale])
	lv.append([top + h * 0.42, 0.20, col.gilt])
	lv.append([top + h * 0.52, 0.04, col.gilt])
	var ring := func(e: Array) -> Array:
		var out: Array = []
		for k in 6:
			var a := -PI * 0.5 + PI * k / 5.0
			out.append(Vector3(c.x + (cos(a) * rx * float(e[1]) - (0.12 if k == 0 or k == 5 else 0.0)) * sx, e[0], c.z + sin(a) * rz * maxf(float(e[1]), 0.12)))
		return out
	var prev: Array = ring.call(lv[0])
	for i in range(1, lv.size()):
		var cur: Array = ring.call(lv[i])
		for k in 5:
			g.quad(prev[k], prev[k + 1], cur[k + 1], cur[k], lv[i - 1][2])
		# Gờ chạy quanh mỗi tầng.
		if i >= 2 and i <= 3 + tiers:
			for k in 5:
				g.cyl(cur[k], cur[k + 1], 0.045, 0.045, col.gilt if i >= 3 else col.trim, 6)
		prev = cur
	for k in tiers:
		var yy := y0 + h * (k + 0.52)
		var f := 1.0 - 0.06 * (k + 0.5)
		for m in range(1, 4):
			var a0 := -PI * 0.5 + PI * m / 5.0
			var a1 := a0 + PI / 5.0
			var q0 := Vector3(cos(a0) * rx * f * sx, 0, sin(a0) * rz * f)
			var q1 := Vector3(cos(a1) * rx * f * sx, 0, sin(a1) * rz * f)
			var along := (q1 - q0).normalized()
			var out := Vector3(along.z, 0, -along.x)
			if out.x * sx < 0.0:
				out = -out
			_window(g, gl, Vector3(c.x, yy, c.z) + (q0 + q1) * 0.5, Basis(out.cross(Vector3.UP) * -1.0, Vector3.UP, out), q0.distance_to(q1) * 0.66, h * 0.52, col.frame, col.gilt)


static func _build_stern(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.det
	var gl: Geo = cx.glass
	var L: float = p.L
	var sc: float = cx.sc
	var gilt: Color = col.gilt
	var dy1 := deck_y(p, 1.0)
	var rail1: float = dy1 + p.bul
	# Cửa sổ khoang thuyền trưởng + khung. Tàu có khoang dưới lầu lái: hàng cửa sổ ngang tầm mắt người
	# đứng trong khoang, đuôi cao thì thêm hàng thứ hai ở trên (nhìn từ trong cũng thấy đúng hai hàng ấy).
	var count := 3 if L < 30.0 else (5 if L < 50.0 else 7)
	var rows: Array = [dy1 - 0.9]
	var cab := ShipLayout.cabin(p)
	if not cab.is_empty():
		var low_row: float = float(cab.y) + 1.6
		rows = [low_row, dy1 - 0.9] if dy1 - 0.9 - low_row >= 1.1 else [minf(low_row, dy1 - 0.9)]
	var wy: float = rows[0]
	# Vách đuôi ngả ra sau: hệ trục bám theo độ nghiêng.
	var za := z_at(p, 1.0, wy - 0.5)
	var zb := z_at(p, 1.0, rail1)
	var up := Vector3(0, rail1 - wy + 0.5, zb - za).normalized()
	var bs := Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up))
	for ry: float in rows:
		var hw: float = half_breadth(p, 1.0, ry)
		var ww: float = hw * 1.5 / count
		for i in count:
			var x: float = lerpf(-hw * 0.70, hw * 0.70, i / float(count - 1))
			_window(g, gl, Vector3(x, ry, z_at(p, 1.0, ry)), bs, ww * 0.74, 0.74, col.frame, gilt)
			if i > 0:
				# Trụ chạm giữa hai cửa.
				var xm: float = x - hw * 1.40 / float(count - 1) * 0.5
				var at := Vector3(xm, ry, z_at(p, 1.0, ry))
				g.box(at + bs.z * 0.06, Vector3(0.085, 0.98, 0.10), col.stern, bs)
				g.box(at + bs.z * 0.10 + bs.y * 0.36, Vector3(0.11, 0.10, 0.08), gilt, bs)
				g.box(at + bs.z * 0.10 - bs.y * 0.40, Vector3(0.11, 0.08, 0.08), gilt, bs)
		# Hai đường gờ trên, dưới hàng cửa.
		for e: Array in [[0.60, 0.05, gilt], [0.52, 0.03, col.wale], [-0.56, 0.05, col.wale]]:
			var yb: float = ry + float(e[0])
			g.box(Vector3(0, yb, z_at(p, 1.0, yb) + 0.07), Vector3(half_breadth(p, 1.0, yb) * 1.97, float(e[1]) * 1.6, 0.14), e[2], bs)
	cx["stern_rows"] = rows
	# Dưới hàng cửa: dải chạm hoa văn và bảng tên.
	var ty: float = wy - 0.76
	if ty > 0.5:
		g.box(Vector3(0, ty, z_at(p, 1.0, ty) + 0.05), Vector3(half_breadth(p, 1.0, ty) * 1.93, 0.07, 0.12), gilt, bs)
	var ny: float = wy - 1.05
	if ny > 0.7:
		var nw := half_breadth(p, 1.0, ny) * 1.05
		g.box(Vector3(0, ny, z_at(p, 1.0, ny) + 0.05), Vector3(nw, 0.32, 0.06), mat_of(C_DARK, M_PAINT), bs)
		for e: float in [1.0, -1.0]:
			g.box(Vector3(0, ny + 0.17 * e, z_at(p, 1.0, ny + 0.17 * e) + 0.07), Vector3(nw + 0.06, 0.035, 0.06), gilt, bs)
		# Chữ tên tàu: các nét thếp vàng cỡ chữ thật (đọc như một dòng chữ khi nhìn từ xa).
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(cx.spec["id"]))
		var x := -nw * 0.40
		while x < nw * 0.40:
			var lw := rng.randf_range(0.10, 0.17)
			var at := Vector3(x + lw * 0.5, ny, z_at(p, 1.0, ny) + 0.085)
			g.box(at - Vector3(lw * 0.4, 0, 0), Vector3(0.028, 0.18, 0.012), gilt, bs)
			if rng.randf() < 0.8:
				g.box(at + bs.y * (0.08 if rng.randf() < 0.5 else 0.0), Vector3(lw, 0.028, 0.012), gilt, bs)
			if rng.randf() < 0.7:
				g.box(at + Vector3(lw * 0.4, 0, 0), Vector3(0.028, 0.18, 0.012), gilt, bs)
			x += lw + (0.14 if rng.randf() < 0.22 else 0.05)
	# Lan can đuôi, đỉnh uốn vòm (taffrail) có mảng chạm giữa.
	var tz := z_at(p, 1.0, rail1)
	var thw := half_breadth(p, 1.0, rail1)
	g.box(Vector3(0, rail1 + 0.05, tz + 0.02), Vector3(thw * 2.0 + 0.20, 0.12, 0.26), col.cap)
	var arc_prev := Vector3.ZERO
	var rise := (0.42 + 0.02 * float(p.qh)) * sc * (1.35 if float(p.sa) > 0.3 else 1.0)
	for k in 17:
		var u := k / 16.0 * 2.0 - 1.0
		var lift := rise * (pow(cos(u * PI * 0.5), 0.8) + 0.10 * cos(u * PI * 3.0)) + 0.12
		var at := Vector3(u * thw * 0.99, rail1 + lift, tz + 0.05)
		if k > 0:
			g.cyl(arc_prev, at, 0.07 * sc, 0.07 * sc, gilt, 8)
			g.cyl(arc_prev + Vector3(0, -0.10 * sc, 0.03), at + Vector3(0, -0.10 * sc, 0.03), 0.028 * sc, 0.028 * sc, col.trim, 6)
			for zz: float in [0.0, 0.09]:
				g.quad(Vector3(arc_prev.x, rail1 + 0.08, tz + zz), Vector3(at.x, rail1 + 0.08, tz + zz), Vector3(at.x, at.y, tz + zz), Vector3(arc_prev.x, arc_prev.y, tz + zz), col.stern)
		arc_prev = at
	# Hoa văn: vành tròn giữa có mặt sư tử (tàu lớn), dây lá cuộn hai bên.
	var mid := Vector3(0, rail1 + rise * 0.52 + 0.06, tz + 0.12)
	g.ring(mid, Vector3.RIGHT, Vector3.UP, 0.20 * sc, 0.03 * sc, gilt, 14)
	if L >= 30.0 and not bool(col.shabby):
		(cx.kit as Kit).add("lion", Transform3D(Basis.from_scale(Vector3.ONE * 0.75 * sc), mid + Vector3(0, -0.17 * sc, -0.02)), Color(1.25, 0.88, 0.36))
	for sx: float in [1.0, -1.0]:
		for k in 3:
			var c := Vector3((0.30 + 0.21 * k) * thw * sx, rail1 + 0.12 + rise * (0.42 - 0.09 * k), tz + 0.11)
			var r := (0.13 - 0.022 * k) * sc
			var pts: Array = []
			for j in 7:
				var a := -0.4 + j * 0.95
				pts.append(c + Vector3(cos(a) * sx, sin(a), 0) * r * (1.0 - j * 0.11))
			_curve(g, pts, 0.026 * sc, 0.014 * sc, gilt, 5, 2)
		# Trụ góc.
		var prev_c := Vector3.ZERO
		for k in 6:
			var y := lerpf(maxf(wy - 1.1, 0.9), rail1, k / 5.0)
			var at := Vector3((half_breadth(p, 1.0, y) - 0.03) * sx, y, z_at(p, 1.0, y) + 0.05)
			if k > 0:
				g.cyl(prev_c, at, 0.10 * sc, 0.09 * sc, col.trim, 8)
			prev_c = at
		g.lathe(prev_c, Vector3.UP, [Vector2(0.12, 0), Vector2(0.13, 0.08), Vector2(0.07, 0.13), Vector2(0.10, 0.22), Vector2(0.09, 0.30), Vector2(0, 0.36)].map(func(q: Vector2) -> Vector2: return q * sc), gilt, 9)
	# Đèn đuôi tàu.
	var lamps: Array = [0.0] if L < 30.0 else [0.0, thw * 0.75, -thw * 0.75]
	for lx: float in lamps:
		var main := lx == 0.0
		var base := Vector3(lx, rail1 + (rise if main else rise * 0.35) + 0.1, tz + 0.10)
		var lp := base + Vector3(0, 0.62 if main else 0.5, 0.34) * maxf(sc, 0.8)
		_curve(g, [base, base + Vector3(0, 0.10, 0.22) * sc, lp + Vector3(0, -0.45 * sc, 0.02), lp + Vector3(0, -0.30 * sc, 0)], 0.032, 0.026, C_IRON, 6, 3)
		_ship_lantern(g, gl, lp, (1.35 if main else 1.05) * maxf(sc, 0.8), mat_of(C_BRASS, M_BRASS) if main else C_IRON)
	# Ban công hông (tàu lớn)
	if L >= 27.0:
		var tiers := int(cx.spec.get("gallery", 1))
		for sx: float in [1.0, -1.0]:
			var tq := 0.945
			var gh := 1.15 if L < 45.0 else 1.35
			var gy: float = deck_y(p, tq) - 0.75 - gh * (tiers - 1)
			var c := Vector3((half_breadth(p, tq, gy) - 0.02) * sx, gy, z_at(p, tq, gy))
			_quarter_gallery(g, gl, c, sx, 0.62 + 0.010 * L, L * 0.030 + 0.35, gh, tiers, col)
	# Bánh lái: bản gỗ xoè dần xuống dưới, năm bản lề sắt.
	var ky := keel_y(p, 1.0)
	var rw := clampf(L * 0.036, 0.7, 1.6)
	var rows_r: Array = []
	for i in 7:
		var u := i / 6.0
		var y := lerpf(ky, 1.35, u)
		var z := z_at(p, 1.0, y) + 0.05
		rows_r.append([y, z, z + rw * (1.05 - 0.10 * u - 0.55 * smoothstep(0.62, 0.86, u)), 0.11])
	_slab(g, rows_r, 0.11, col.wale)
	g.cyl(Vector3(0, 1.0, z_at(p, 1.0, 1.0) + 0.14), Vector3(0, dy1 - 0.2, z_at(p, 1.0, dy1 - 0.2) + 0.1), 0.11, 0.10, col.wale, 8)
	for i in 5:
		var hy := lerpf(ky + 0.35, 1.1, i / 4.0)
		g.box(Vector3(0, hy, z_at(p, 1.0, hy) + 0.05 + rw * 0.34), Vector3(0.25, 0.075, rw * 0.75), C_IRON)
	var ropes: Ropes = cx.rope
	for sx: float in [1.0, -1.0]:
		ropes.slack(Vector3(0.1 * sx, 0.9, z_at(p, 1.0, 0.9) + rw * 0.7), _hp(p, 0.99, maxf(wy - 1.2, 1.6), sx * 0.7), 0.25, 0.022, C_IRON)


# =====================================================================
# Boong
# =====================================================================

static func _stairs(cx: Dictionary, t_lo: float, t_hi: float, y_high: float, rising_aft: bool) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var L: float = p.L
	var length := (t_hi - t_lo) * L
	var rise := y_high - deck_y(p, (t_lo + t_hi) * 0.5)
	var n := maxi(3, int(ceil(rise / 0.21)))
	var d := length / n
	var tread: Color = (col.deck as Color).darkened(0.12)
	for i in n:
		var k := (i + 0.5) / n
		var tt := lerpf(t_lo, t_hi, k)
		var f := k if rising_aft else 1.0 - k
		var low := deck_y(p, tt)
		var top := lerpf(low, y_high, f)
		var z := ShipLayout.z_of(p, tt)
		var x_in := ShipLayout.stair_inner(p, tt)
		var x_out := half_breadth(p, tt, low) - 0.06
		if x_out - x_in < 0.3:
			continue
		for sx: float in [1.0, -1.0]:
			g.box(Vector3((x_in + x_out) * 0.5 * sx, (low + top) * 0.5 - 0.03, z), Vector3(x_out - x_in, top - low + 0.06, d + 0.01), col.mast)
			g.box(Vector3((x_in + x_out) * 0.5 * sx, top + 0.015, z), Vector3(x_out - x_in + 0.04, 0.04, d + 0.05), tread)
	# Tay vịn phía trong
	for sx: float in [1.0, -1.0]:
		var ta := t_lo if rising_aft else t_hi
		var tb := t_hi if rising_aft else t_lo
		var a := Vector3(ShipLayout.stair_inner(p, ta) * sx, deck_y(p, ta) + 0.9, ShipLayout.z_of(p, ta))
		var b := Vector3(ShipLayout.stair_inner(p, tb) * sx, y_high + 0.9, ShipLayout.z_of(p, tb))
		g.cyl(a, b, 0.045, 0.045, col.cap, 7)
		g.box(a + Vector3(0, -0.45, 0), Vector3(0.12, 0.9, 0.12), col.wale)
		g.lathe(a, Vector3.UP, [Vector2(0.05, 0), Vector2(0.075, 0.05), Vector2(0.055, 0.11), Vector2(0, 0.14)], col.cap, 8)
		for k: float in [0.3, 0.55, 0.8]:
			var q := a.lerp(b, k)
			g.cyl(q + Vector3(0, -0.86, 0), q, 0.022, 0.022, col.cap, 6)
		_foot(cx, "tay_vin", 0, Vector3(a.x - 0.05, a.y - 0.9, a.z), Vector3(a.x + 0.05, maxf(a.y, b.y), b.z))


static func _balustrade(g: Geo, z: float, y: float, half_w: float, col: Color, gold: Color) -> void:
	# Con tiện: cổ thắt, bụng phình; trụ hai đầu có chóp.
	var n := maxi(2, int(half_w * 2.0 / 0.30))
	var turn := [Vector2(0.045, 0.12), Vector2(0.045, 0.18), Vector2(0.022, 0.22), Vector2(0.050, 0.36), Vector2(0.034, 0.50), Vector2(0.020, 0.60), Vector2(0.040, 0.66), Vector2(0.040, 0.80)]
	for i in n + 1:
		var x := lerpf(-half_w, half_w, i / float(n))
		if i == 0 or i == n:
			g.box(Vector3(x, y + 0.45, z), Vector3(0.13, 0.90, 0.13), col)
			g.box(Vector3(x, y + 0.92, z), Vector3(0.18, 0.06, 0.18), col)
			g.lathe(Vector3(x, y + 0.95, z), Vector3.UP, [Vector2(0.05, 0), Vector2(0.075, 0.06), Vector2(0.06, 0.12), Vector2(0, 0.15)], gold, 8)
		else:
			g.lathe(Vector3(x, y, z), Vector3.UP, turn, col, 6)
	g.box(Vector3(0, y + 0.835, z), Vector3(half_w * 2.0, 0.07, 0.13), col)
	g.box(Vector3(0, y + 0.875, z), Vector3(half_w * 2.0, 0.025, 0.17), col)
	g.box(Vector3(0, y + 0.10, z), Vector3(half_w * 2.0, 0.055, 0.11), col)


static func _barrel(g: Geo, base: Vector3, s := 1.0) -> void:
	var wood := Color(0.48, 0.33, 0.19)
	g.cyl(base, base + Vector3(0, 0.42 * s, 0), 0.27 * s, 0.33 * s, wood, 10)
	g.cyl(base + Vector3(0, 0.42 * s, 0), base + Vector3(0, 0.84 * s, 0), 0.33 * s, 0.27 * s, wood, 10, true)
	for hy: float in [0.12, 0.42, 0.72]:
		var rr := (0.345 if hy == 0.42 else 0.30) * s
		g.cyl(base + Vector3(0, (hy - 0.03) * s, 0), base + Vector3(0, (hy + 0.03) * s, 0), rr, rr, C_IRON, 10)


static func _coil(kit: Kit, base: Vector3, r := 0.32, loose := false, yaw := 0.0) -> void:
	kit.add("coil_loose" if loose else "coil", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(r / 0.37, 1.0, r / 0.37)), base))


## Cánh cửa gỗ có bản lề: nút xoay nm đặt ở bản lề (cục bộ tàu), cánh nằm về phía +x * ext khi đóng.
## Nút riêng để Ship xoay mở / đóng; mọi thứ khác của tàu vẫn gộp mesh.
## zc = mặt giữa cánh lệch khỏi trục bản lề theo z (cánh nằm hẳn một phía trục thì khi mở không ăn vào khung).
static func _door_leaf(cx: Dictionary, nm: String, hinge: Vector3, w: float, h: float, ext: float, wood: Color, zc := 0.0) -> void:
	var g := Geo.new()
	var mid := w * 0.5 * ext
	g.box(Vector3(mid, h * 0.5, zc), Vector3(w, h, 0.05), wood)
	var n := maxi(2, int(w / 0.16))
	for k in range(1, n):
		g.box(Vector3(w * k / float(n) * ext, h * 0.5, zc), Vector3(0.014, h - 0.04, 0.056), wood.darkened(0.35))
	for hy: float in [0.24, h - 0.24]:
		g.box(Vector3(mid, hy, zc), Vector3(w - 0.05, 0.10, 0.07), wood.darkened(0.15))
	var diag := Vector2(w - 0.1, h - 0.58)
	g.box(Vector3(mid, h * 0.5, zc), Vector3(diag.length(), 0.08, 0.066), wood.darkened(0.15), Basis(Vector3.BACK, atan2(diag.y, diag.x) * ext))
	for hy2: float in [0.30, h - 0.30]:
		g.box(Vector3(0.13 * ext, hy2, zc), Vector3(0.28, 0.05, 0.08), C_IRON)
	g.box(Vector3((w - 0.11) * ext, h * 0.47, zc), Vector3(0.05, 0.13, 0.13), C_BRASS)
	var pv := Node3D.new()
	pv.name = nm
	pv.position = hinge
	pv.set_meta("knob", Vector3((w - 0.11) * ext, h * 0.47, zc))      # tay nắm, cho động tác mở cửa
	pv.add_child(g.node("Leaf", _detail_mat(cx.col.age)))
	(cx.root as Node3D).add_child(pv)


## Miệng hầm để mở: gờ chắn nước (coaming) gỗ dày quanh miệng, đầu lối xuống chỉ là ngưỡng thấp.
static func _hatch(cx: Dictionary, st: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var dir := signf(float(st.z_bot) - float(st.z_top))
	var zt: float = st.z_top
	var zbt: float = st.z_bot
	var za := minf(zt, zbt)
	var zb := maxf(zt, zbt)
	var x0: float = st.x0
	var x1: float = st.x1
	var xm := (x0 + x1) * 0.5
	var ct := 0.12                                   # bề dày gờ
	var yt := deck_y(p, ShipLayout.t_of(p, zt))
	var yl := minf(yt, deck_y(p, ShipLayout.t_of(p, zbt))) - 0.12
	var top := maxf(yt, deck_y(p, ShipLayout.t_of(p, zbt))) + ShipLayout.COAMING_H
	var wood: Color = col.wale
	# Gờ hai bên (chạy trùm qua hai góc) + gờ đầu cuối; đầu lối xuống chỉ là ngưỡng thấp.
	for x: float in [x0 - ct * 0.5, x1 + ct * 0.5]:
		g.box(Vector3(x, (yl + top) * 0.5, (za + zb) * 0.5), Vector3(ct, top - yl, zb - za + ct * 2.0), wood)
		g.box(Vector3(x + signf(x - xm) * 0.015, top - 0.06, (za + zb) * 0.5), Vector3(ct + 0.03, 0.05, zb - za + ct * 2.0 + 0.03), wood.darkened(0.25))
	g.box(Vector3(xm, (yl + top) * 0.5, zbt + dir * ct * 0.5), Vector3(x1 - x0, top - yl, ct), wood)
	g.box(Vector3(xm, top - 0.06, zbt + dir * (ct * 0.5 + 0.015)), Vector3(x1 - x0, 0.05, ct + 0.03), wood.darkened(0.25))
	g.box(Vector3(xm, (yl + yt + 0.08) * 0.5, zt - dir * ct * 0.5), Vector3(x1 - x0, yt + 0.08 - yl, ct), wood.darkened(0.1))
	# Nhìn từ xa khoang dưới bị giấu: một tấm tối lót đáy miệng hầm để không thấy xuyên ra biển (Ship bật / tắt).
	var dark := Geo.new()
	dark.box(Vector3(xm, yl - 0.02, (za + zb) * 0.5), Vector3(x1 - x0, 0.02, zb - za), C_VOID)
	var pit := dark.node("HatchDark", _detail_mat(col.age))
	pit.visible = false
	(cx.root as Node3D).add_child(pit)
	for x4: float in [x0 - ct, x1]:
		_foot(cx, "go_ham_ben", 0, Vector3(x4, yl, za - ct), Vector3(x4 + ct, top, zb + ct))
	_foot(cx, "go_ham_cuoi", 0, Vector3(x0, yl, zbt), Vector3(x1, top, zbt + dir * ct))
	_foot(cx, "mieng_ham", 0, Vector3(x0, yl, zt + dir * 0.3), Vector3(x1, top, zbt))
	# Người không đi xuyên gờ: vật cản tròn (Ship giữ cách tâm r - 0.25 + 0.3 = 0,4 m) đặt lùi vào trong miệng hầm
	# 15 cm, nên chân người dừng cách mặt ngoài gờ (cao tới ngang gối) ~0,13 m mà lối đi giữa gờ và cột buồm
	# không bị bóp hẹp; đầu lối xuống để trống.
	var obst: Array = cx.out.obstacles_deck
	var zz := zt + dir * 0.45
	while (zz - zt) * dir <= absf(zbt - zt) + 0.01:
		for x2: float in [x0 + 0.15, x1 - 0.15]:
			obst.append({"x": x2, "z": zz, "r": 0.3})
		zz += dir * 0.3
	for x3: float in [x0 + 0.15, xm, x1 - 0.15]:
		obst.append({"x": x3, "z": zbt - dir * 0.15, "r": 0.3})
	# Hai đầu gờ cạnh lối xuống không có vật cản (đặt vào là bịt lối trên thuyền nhỏ): Bodies đẩy nhẹ người ta ra khỏi đó.
	for x5: float in [x0 - ct * 0.5, x1 + ct * 0.5]:
		for k: float in [-0.04, 0.14]:
			(cx.out.hatch_ends as Array).append(Vector3(x5, yt, zt + dir * k))
		# Góc gờ phía cuối: vật cản tròn đặt lùi vào trong nên người cắt góc vẫn quệt chân vào. Chỉ để dò đường tránh ra,
		# không đẩy: có xác nằm cạnh đó thì người ta bị kẹp giữa gỗ và xác.
		(cx.out.hatch_back as Array).append(Vector3(x5, yt, zbt + dir * ct * 0.5))


static func _build_deck(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.det
	var gl: Geo = cx.glass
	var kit: Kit = cx.kit
	var L: float = p.L
	var B: float = p.B
	var sc: float = cx.sc
	var qs: float = p.qs
	var obst: Array = cx.out.obstacles_deck

	# Ván mép sẫm chạy quanh chân lan can (waterway) cho mặt boong có khung.
	_rail(g, p, func(t: float) -> float: return deck_y(p, t) + 0.015, -0.04, 0.34, 0.012, (col.deck as Color).darkened(0.45), 0.03, 0.999)
	# --- Lầu lái: cầu thang, vách có cửa, lan can ---
	var sl := ShipLayout.stair_len(p) / L
	var y_q := deck_y(p, qs + 0.001)
	_stairs(cx, qs - sl, qs, y_q, true)
	var zq := ShipLayout.z_of(p, qs)
	var low_q := deck_y(p, qs - 0.01)
	var inner := ShipLayout.stair_inner(p, qs)
	var qh := y_q - low_q
	var cab := ShipLayout.cabin(p)
	if cab.is_empty():
		# Lầu lái thấp: vách liền, cửa chỉ là hình vẽ.
		g.box(Vector3(0, (low_q + y_q) * 0.5, zq - 0.035), Vector3(inner * 2.0, qh, 0.07), col.stern)
		var door_h := minf(1.75, qh - 0.10)
		for k in 5:
			g.box(Vector3(-0.36 + k * 0.18, low_q + door_h * 0.5, zq - 0.08), Vector3(0.172, door_h, 0.05), col.inner)
		for hy: float in [0.22, 0.78]:
			g.box(Vector3(-0.10, low_q + door_h * hy, zq - 0.11), Vector3(0.62, 0.06, 0.02), C_IRON)
		for sx: float in [1.0, -1.0]:
			g.box(Vector3(0.50 * sx, low_q + door_h * 0.5, zq - 0.08), Vector3(0.09, door_h + 0.1, 0.10), col.wale)
		g.box(Vector3(0, low_q + door_h + 0.05, zq - 0.08), Vector3(1.12, 0.10, 0.11), col.wale)
		g.box(Vector3(0.30, low_q + door_h * 0.5, zq - 0.115), Vector3(0.06, 0.06, 0.05), C_BRASS)
	else:
		# Vách có khung cửa thật vào khoang thuyền trưởng; cánh cửa là nút riêng (bản lề bên trái, mở vào trong).
		# Cánh nằm hẳn phía ngoài trục bản lề, lọt trong lòng khung (mép trong khung đúng ±dw): đóng không trùng vách,
		# mở vào trong không ăn vào khung / vách trong.
		var dw: float = cab.door
		var top: float = cab.top
		for sx: float in [1.0, -1.0]:
			var w := inner - dw
			g.box(Vector3((dw + w * 0.5) * sx, (low_q + y_q) * 0.5, zq - 0.035), Vector3(w, qh, 0.07), col.stern)
			g.box(Vector3((dw + 0.05) * sx, (low_q + top) * 0.5, zq - 0.06), Vector3(0.10, top - low_q, 0.14), col.wale)
		g.box(Vector3(0, (top + y_q) * 0.5, zq - 0.035), Vector3(dw * 2.0, y_q - top, 0.07), col.stern)
		g.box(Vector3(0, top + 0.05, zq - 0.06), Vector3(dw * 2.0 + 0.2, 0.10, 0.14), col.wale)
		g.box(Vector3(0, low_q + 0.02, zq - 0.035), Vector3(dw * 2.0, 0.04, 0.16), col.wale.darkened(0.2))
		_door_leaf(cx, "CabinDoor", Vector3(-dw + 0.01, low_q + 0.045, zq - 0.01), dw * 2.0 - 0.02, top - low_q - 0.065, 1.0, col.stern.lightened(0.05), -0.045)
		cx.out.door_defs["cabin"] = [["CabinDoor", -1.0]]
	g.box(Vector3(0, y_q - 0.04, zq - 0.06), Vector3(inner * 2.0 + 0.1, 0.10, 0.14), C_GOLD)
	if qh >= 1.4:
		for sx: float in [1.0, -1.0]:
			_window(g, gl, Vector3(inner * 0.62 * sx, low_q + qh * 0.62, zq - 0.075), Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), 0.5, 0.46, col.frame, col.wale)
	_balustrade(g, zq + 0.10, y_q, inner, col.wale.lightened(0.15), C_GOLD)
	_foot(cx, "lan_can_lai", 0, Vector3(-inner, y_q, zq + 0.04), Vector3(inner, y_q + 0.9, zq + 0.16))

	# --- Boong mũi ---
	var fe: float = p.fe
	if fe > 0.0:
		var fl := ShipLayout.fore_stair_len(p) / L
		var y_f := deck_y(p, fe - 0.001)
		_stairs(cx, fe, fe + fl, y_f, false)
		var zf := ShipLayout.z_of(p, fe)
		var low_f := deck_y(p, fe + 0.01)
		var inner_f := ShipLayout.stair_inner(p, fe)
		g.box(Vector3(0, (low_f + y_f) * 0.5, zf + 0.035), Vector3(inner_f * 2.0, y_f - low_f, 0.07), col.stern)
		_balustrade(g, zf - 0.10, y_f, inner_f, col.wale.lightened(0.15), C_GOLD)
		_foot(cx, "lan_can_mui", 0, Vector3(-inner_f, y_f, zf - 0.16), Vector3(inner_f, y_f + 0.9, zf - 0.04))
		# Chuông tàu trên lan can boong mũi
		g.box(Vector3(0, y_f + 1.25, zf - 0.10), Vector3(0.5, 0.07, 0.12), col.wale)
		for sx: float in [1.0, -1.0]:
			g.box(Vector3(0.22 * sx, y_f + 1.05, zf - 0.10), Vector3(0.06, 0.4, 0.06), col.wale)
		g.lathe(Vector3(0, y_f + 0.96, zf - 0.10), Vector3.UP, [Vector2(0.10, 0.02), Vector2(0.145, 0.0), Vector2(0.125, 0.05), Vector2(0.085, 0.13), Vector2(0.07, 0.21), Vector2(0.03, 0.25), Vector2(0, 0.25)], mat_of(C_BRASS, M_BRASS), 12)

	# --- Miệng cầu thang xuống tầng dưới: gờ chắn nước, để mở ---
	_hatch(cx, ShipLayout.stairs(p)[0])

	# --- Bánh lái + la bàn ---
	var hy := deck_y(p, 0.86)
	var hz: float = ShipLayout.z_of(p, 0.84)
	var wc := Vector3(0, hy + 0.98, hz)
	for sx: float in [1.0, -1.0]:
		g.box(Vector3(0.0, hy + 0.5, hz + 0.16 * sx), Vector3(0.16, 1.0, 0.075), col.wale)
		g.box(Vector3(0.0, hy + 0.05, hz + 0.16 * sx), Vector3(0.56, 0.10, 0.10), col.wale)
		for e: float in [1.0, -1.0]:
			g.box(Vector3(0.17 * e, hy + 0.24, hz + 0.16 * sx), Vector3(0.07, 0.42, 0.06), col.wale, Basis(Vector3.BACK, 0.62 * e))
	g.cyl(wc + Vector3(0, 0, -0.2), wc + Vector3(0, 0, 0.2), 0.11, 0.11, col.mast, 12, true)
	for k in 5:
		g.cyl(wc + Vector3(0, 0, -0.10 + k * 0.045), wc + Vector3(0, 0, -0.062 + k * 0.045), 0.128, 0.128, C_HEMP, 12)
	# Bánh xe là nút riêng để quay theo bánh lái (Ship._update_wheel); tâm nút = tâm bánh.
	var wg := Geo.new()
	var wr := HelmPose.WHEEL_R
	wg.ring(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, wr, 0.042, col.wheel, 24)
	wg.ring(Vector3(0, 0, 0.035), Vector3.RIGHT, Vector3.UP, wr, 0.018, mat_of(C_BRASS, M_BRASS), 24)
	wg.ring(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, wr * 0.35, 0.035, col.wheel, 14)
	for i in 8:
		var a := TAU * i / 8.0
		var dir := Vector3(cos(a), sin(a), 0)
		# Nan trên cùng bọc đồng để thấy bánh đang quay.
		wg.lathe(Vector3.ZERO, dir, [Vector2(0.024, 0.06), Vector2(0.030, wr * 0.30), Vector2(0.020, wr * 0.42), Vector2(0.032, wr * 0.66), Vector2(0.022, wr * 0.90), Vector2(0.030, wr * 1.0), Vector2(0.016, wr + 0.05), Vector2(0.028, wr + 0.11), Vector2(0.022, wr + 0.16), Vector2(0, wr + 0.17)], mat_of(C_BRASS, M_BRASS) if i == 2 else col.wheel, 7)
	wg.lathe(Vector3(0, 0, -0.07), Vector3.BACK, [Vector2(0, 0), Vector2(0.10, 0), Vector2(0.10, 0.10), Vector2(0.06, 0.13), Vector2(0, 0.14)], mat_of(C_BRASS, M_BRASS), 12)
	var wheel := wg.node("Wheel", _detail_mat(col.age))
	wheel.position = wc + Vector3(0, 0, 0.26)
	(cx.root as Node3D).add_child(wheel)
	cx.out["helm"] = Vector3(0.0, hy, hz + 0.9)
	cx.out["wheel_pos"] = wc
	var bx := minf(0.85, half_breadth(p, 0.82, hy) * 0.4)
	var bc := Vector3(bx, hy, hz - 0.35)
	g.box(bc + Vector3(0, 0.04, 0), Vector3(0.48, 0.08, 0.48), col.wale)
	g.box(bc + Vector3(0, 0.45, 0), Vector3(0.40, 0.86, 0.40), col.wheel)
	g.box(bc + Vector3(0, 0.915, 0), Vector3(0.48, 0.05, 0.48), col.wale)
	for sx: float in [1.0, -1.0]:
		g.box(bc + Vector3(0.195 * sx, 0.45, 0.195), Vector3(0.05, 0.82, 0.05), col.wale)
	gl.box(bc + Vector3(0, 0.72, 0.205), Vector3(0.24, 0.20, 0.02), Color(C_GLASS.r, C_GLASS.g, C_GLASS.b, 0.5))
	g.lathe(bc + Vector3(0, 0.94, 0), Vector3.UP, [Vector2(0.17, 0), Vector2(0.17, 0.03), Vector2(0.13, 0.05), Vector2(0.11, 0.10), Vector2(0.05, 0.13), Vector2(0, 0.135)], mat_of(C_BRASS, M_BRASS), 12)
	obst.append({"x": 0.0, "z": hz, "r": 0.45})
	obst.append({"x": bx, "z": hz - 0.35, "r": 0.4})
	_foot(cx, "banh_lai", 0, Vector3(-wr, hy, hz - 0.2), Vector3(wr, hy + 1.6, hz + 0.33))
	_foot(cx, "la_ban", 0, bc + Vector3(-0.24, 0, -0.24), bc + Vector3(0.24, 1.06, 0.24))

	# --- Tời neo sau cột chính ---
	var masts: Array = cx.masts
	if L >= 21.0:
		var mm: Dictionary = masts[mini(1, masts.size() - 1)]
		var cz: float = float(mm.z) - float(mm.r) - 1.25
		var cy := deck_y(p, ShipLayout.t_of(p, cz))
		var cb := Vector3(0, cy, cz)
		g.lathe(cb, Vector3.UP, [Vector2(0.50 * sc, 0), Vector2(0.50 * sc, 0.06), Vector2(0.44 * sc, 0.10), Vector2(0.30 * sc, 0.12), Vector2(0.25 * sc, 0.30), Vector2(0.22 * sc, 0.60), Vector2(0.27 * sc, 0.76),
			Vector2(0.40 * sc, 0.79), Vector2(0.42 * sc, 0.84), Vector2(0.42 * sc, 0.96), Vector2(0.36 * sc, 1.0), Vector2(0, 1.02)], col.wale, 16)
		for k in 3:
			g.cyl(cb + Vector3(0, 0.30 + k * 0.10, 0), cb + Vector3(0, 0.385 + k * 0.10, 0), 0.285 * sc, 0.285 * sc, C_HEMP, 14)
		for i in 6:
			var a2 := TAU * i / 6.0
			var dd := Vector3(cos(a2), 0, sin(a2))
			g.box(cb + Vector3(0, 0.89, 0) + dd * 0.40 * sc, Vector3(0.09, 0.09, 0.09), C_VOID)
			g.box(cb + Vector3(0, 0.45, 0) + dd * 0.29 * sc, Vector3(0.05, 0.6, 0.05), col.wale, Basis(Vector3.UP, -a2))
		obst.append({"x": 0.0, "z": cz, "r": 0.5 * sc + 0.15})
		_foot(cx, "toi_neo", 0, cb + Vector3(-0.46 * sc, 0, -0.46 * sc), cb + Vector3(0.46 * sc, 1.0, 0.46 * sc))

	# --- Giá buộc dây quanh chân cột (tàu lớn) ---
	if L >= 27.0:
		for m: Dictionary in masts:
			var mz: float = m.z
			var my := deck_y(p, ShipLayout.t_of(p, mz))
			var rr: float = float(m.r) + 0.55
			for sx: float in [1.0, -1.0]:
				g.box(Vector3(rr * sx, my + 0.42, mz - rr), Vector3(0.09, 0.84, 0.09), col.wale)
				g.box(Vector3(rr * sx, my + 0.80, mz - rr * 0.5), Vector3(0.08, 0.07, rr), col.wale)
			g.box(Vector3(0, my + 0.80, mz - rr), Vector3(rr * 2.0 + 0.1, 0.08, 0.10), col.wale)
			_foot(cx, "gia_day_sau", 0, Vector3(-rr - 0.05, my, mz - rr - 0.05), Vector3(rr + 0.05, my + 1.0, mz - rr + 0.05))
			for sx4: float in [1.0, -1.0]:
				_foot(cx, "gia_day_ben", 0, Vector3((rr - 0.05) * sx4, my, mz - rr), Vector3((rr + 0.05) * sx4, my + 0.84, mz - rr * 0.5))
			for k in 5:
				var px := lerpf(-rr * 0.8, rr * 0.8, k / 4.0)
				g.lathe(Vector3(px, my + 0.66, mz - rr), Vector3.UP, [Vector2(0.012, 0), Vector2(0.018, 0.12), Vector2(0.018, 0.20), Vector2(0.028, 0.24), Vector2(0.024, 0.34), Vector2(0, 0.36)], col.cap, 6)
				if k % 2 == 0:
					kit.add("coil", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.42, 0.5, 0.62)), Vector3(px, my + 0.58, mz - rr - 0.05)))

	# --- Thùng, hòm, cuộn dây hai đầu tàu ---
	var tb := 0.955
	var yb := deck_y(p, tb)
	var hb_b := half_breadth(p, tb, yb)
	kit.put("barrel", Vector3((hb_b - 0.7) , yb, ShipLayout.z_of(p, tb)), 0.3, 0.62)
	kit.put("crate", Vector3(-(hb_b - 0.75), yb, ShipLayout.z_of(p, tb)), 0.2, 0.62)
	_coil(kit, Vector3(-(hb_b - 0.8), yb, ShipLayout.z_of(p, tb - 0.045)))
	_foot(cx, "cuon_day_duoi", 0, Vector3(-(hb_b - 0.8) - 0.34, yb, ShipLayout.z_of(p, tb - 0.045) - 0.34), Vector3(-(hb_b - 0.8) + 0.34, yb + 0.22, ShipLayout.z_of(p, tb - 0.045) + 0.34))
	obst.append({"x": hb_b - 0.7, "z": ShipLayout.z_of(p, tb), "r": 0.5})
	obst.append({"x": -(hb_b - 0.75), "z": ShipLayout.z_of(p, tb), "r": 0.5})
	var tf := 0.105 if fe > 0.0 else 0.17
	var yf2 := deck_y(p, tf)
	var hb_f := half_breadth(p, tf, yf2)
	if hb_f > 1.3:
		kit.put("barrel", Vector3(hb_f - 0.75, yf2, ShipLayout.z_of(p, tf)), 1.1, 0.58)
		kit.put("crate-bottles", Vector3(-(hb_f - 0.8), yf2, ShipLayout.z_of(p, tf)), -0.4, 0.55)
		obst.append({"x": hb_f - 0.75, "z": ShipLayout.z_of(p, tf), "r": 0.5})
		obst.append({"x": -(hb_f - 0.8), "z": ShipLayout.z_of(p, tf), "r": 0.5})
	var cz2: float = (ShipLayout.bowsprit(p).out as Vector3).z + 0.9
	var cy2 := ShipLayout.floor_y(p, 0.0, cz2)
	_coil(kit, Vector3(0.0, cy2, cz2), 0.36)
	_foot(cx, "cuon_day_mui", 0, Vector3(-0.38, cy2, cz2 - 0.38), Vector3(0.38, cy2 + 0.22, cz2 + 0.38))


## Chỗ đặt xuồng trên boong chính (tim xuồng: x, z), đo theo bố trí từng tàu: lọt giữa cột buồm, miệng hầm,
## bệ pháo, tời và cầu thang lầu lái, chừa lối đi hai bên. Số chiếc và cỡ theo Game.boats.
const BOAT_SPOTS := {
	"en_bien": [Vector2(-0.62, -2.5)], "hai_yen": [Vector2(-0.7, -2.7)], "song_bac": [Vector2(-0.8, -3.6)],
	"manh_ho": [Vector2(0.0, 3.3)], "bao_tap": [Vector2(0.0, 3.6)], "than_phong": [Vector2(0.0, 4.2)],
	"hoang_long": [Vector2(-1.45, 5.0), Vector2(1.45, 5.0)], "long_vuong": [Vector2(-1.7, 6.0), Vector2(1.7, 6.0)],
	"sam_dem": [Vector2(-1.0, -5.9)], "dieu_hau": [Vector2(-0.85, -2.5)], "hai_thuong": [Vector2(-1.2, -5.0)],
	"mui_lao": [Vector2(0.0, 4.1)], "kinh_ngu": [Vector2(-1.75, -4.6)], "duoc_troi": [Vector2(-0.95, -1.95)],
	"dong_an": [Vector2(-1.45, 4.5), Vector2(1.45, 4.5)], "kho_vang": [Vector2(-0.15, -7.25), Vector2(-2.5, -7.25)],
	"thanh_tri": [Vector2(-1.7, 5.5), Vector2(1.7, 5.5)],
	"vien_duong": [Vector2(-1.7, 6.0), Vector2(1.7, 6.0)], "hai_de": [Vector2(-1.7, 7.0), Vector2(1.7, 7.0)], "ngai_bien": [Vector2(-1.7, 6.0), Vector2(1.7, 6.0)],
}


static var _boat_mats := {}


## Xuồng gác trên tàu: gỗ của xuồng săn nhưng trầm lại cho hợp boong; tàu cướp biển thì sẫm và bạc hẳn.
## pale = vỏ quét vôi trắng ngà như xuồng săn cá voi thật (gác cao trên giàn, nhìn xa phải ra chiếc xuồng).
static func boat_node(cx: Dictionary, sc: Vector3, pale := false) -> MeshInstance3D:
	var wb := MeshInstance3D.new()
	wb.mesh = Whaleboat.mesh(true)
	wb.scale = sc
	wb.visibility_range_end = 260.0
	wb.visibility_range_end_margin = 20.0
	var shabby: bool = cx.col.shabby
	for i in wb.mesh.get_surface_count():
		var m := wb.mesh.surface_get_material(i) as StandardMaterial3D
		if m == null:
			continue
		var key := "%d_%s_%s" % [m.get_instance_id(), shabby, pale]
		if not _boat_mats.has(key):
			var d := m.duplicate() as StandardMaterial3D
			var c := m.albedo_color
			var grey := Color(c.v, c.v * 0.92, c.v * 0.80)
			c = c.lerp(grey, 0.55 if shabby else 0.25)
			d.albedo_color = c.darkened(0.55 if shabby else 0.30)
			if pale and c.v > 0.12:
				var k := 0.55 if shabby else 0.78
				d.albedo_color = d.albedo_color.lerp(Color(0.66, 0.63, 0.55), k)
			d.roughness = 0.9
			_boat_mats[key] = d
		wb.set_surface_override_material(i, _boat_mats[key])
	return wb


## Xuồng nằm trên giá giữa boong (cùng thân gỗ với xuồng săn, whaleboat.gd). Nút "DeckBoat<i>" để ẩn khi
## xuồng đã hạ xuống nước; giá gỗ thì ở lại.
static func _build_boats(cx: Dictionary) -> void:
	var b := Game.boats(cx.spec)
	var spots: Array = BOAT_SPOTS.get(str((cx.spec as Dictionary).get("id", "")), [])
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var sc: Vector3 = b.scale
	for i in mini(int(b.count), spots.size()):
		var at: Vector2 = spots[i]
		var half_len := 4.05 * sc.z
		var y_lo := INF
		var y_hi := -INF
		for k in 9:
			var y := deck_y(p, ShipLayout.t_of(p, at.y + lerpf(-half_len, half_len, k / 8.0)))
			y_lo = minf(y_lo, y)
			y_hi = maxf(y_hi, y)
		var keel := y_hi + 0.10
		var wb := boat_node(cx, sc)
		wb.name = "DeckBoat%d" % i
		wb.position = Vector3(at.x, keel + 0.34 * sc.y, at.y)
		(cx.root as Node3D).add_child(wb)
		cx.out.get_or_add("deck_boats", []).append(Transform3D(Basis.from_scale(sc), wb.position))
		# Giá đỡ: hai đà ngang dưới sống và hai nêm chèn mỗi đà.
		for dz: float in [-1.9 * sc.z, 1.9 * sc.z]:
			var z := at.y + dz
			var fy := deck_y(p, ShipLayout.t_of(p, z))
			g.box(Vector3(at.x, (fy + keel) * 0.5, z), Vector3(1.5 * sc.x, keel - fy, 0.18), col.wale)
			for sx: float in [-1.0, 1.0]:
				g.box(Vector3(at.x + 0.62 * sc.x * sx, keel + 0.09 * sc.y, z), Vector3(0.22 * sc.x, 0.30 * sc.y, 0.16), col.wale.darkened(0.15))
		# Vật cản theo dáng xuồng: khúc giữa đủ bề ngang, hai đầu thon (kéo vào tận giữa: hai hộp chỉ chạm nhau
		# thì người ép sát mối nối bị đẩy qua đẩy lại rồi lọt vào lòng xuồng).
		var top := keel + 1.55 * sc.y
		var mid := 2.4 * sc.z
		for part: Array in [["xuong%d" % i, -mid, mid, 1.22], ["xuong%d_mui" % i, -half_len, 0.0, 0.9],
				["xuong%d_lai" % i, 0.0, half_len, 0.9]]:
			var hw: float = float(part[3]) * sc.x
			_foot(cx, str(part[0]), 0, Vector3(at.x - hw, y_lo, at.y + float(part[1])), Vector3(at.x + hw, top, at.y + float(part[2])))


## Ghi chỗ một vật đặc đứng trên sàn: hộp [lo, hi] cục bộ tàu, l = tầng (0 boong chính). Dùng để không đặt đồ
## xuyên nhau, không cho người / xác chết nằm lấn vào (scripts/lay_body.gd, scripts/noclip_test.gd).
static func _foot(cx: Dictionary, nm: String, l: int, lo: Vector3, hi: Vector3) -> void:
	cx.out.footprints.append({"n": nm, "l": l, "lo": lo.min(hi), "hi": lo.max(hi)})


# =====================================================================
# Pháo
# =====================================================================

## Hai khẩu pháo đuôi trên boong sau (tàu từ cỡ ShipLayout.STERN_L, tàu người chơi): bệ bốn bánh, nòng thò
## qua lỗ pháo trên vách đuôi.
static func _build_stern_guns(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var muzzles := ShipLayout.stern_guns(p)
	cx.out["stern_muzzles"] = muzzles
	if muzzles.is_empty():
		return
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var wood: Color = col.carriage
	var yd := deck_y(p, 0.96)
	for k in muzzles.size():
		var m: Vector3 = muzzles[k]
		var x := m.x
		var y := m.y
		var hz := m.z - 0.75
		# Cùng khẩu pháo với hai mạn, xoay chĩa về sau.
		var one := Geo.new()
		_deck_gun(one, 0.0, 0.0, y - yd, 0.0, 1.0, wood)
		_gun_ropes(one, 0.0, 0.0, y - yd, 0.0, 1.0)
		var turn := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x, yd, hz))
		one.v = turn * one.v
		one.n = Transform3D(turn.basis, Vector3.ZERO) * one.n
		g.append(one)
		# Lỗ pháo trên vách đuôi (mặt ngoài).
		g.box(Vector3(x, y, hz + 0.02), Vector3(0.62, 0.52, 0.03), C_VOID)
		for e: float in [1.0, -1.0]:
			g.box(Vector3(x + 0.34 * e, y, hz + 0.04), Vector3(0.06, 0.60, 0.05), col.wale)
			g.box(Vector3(x, y + 0.29 * e, hz + 0.04), Vector3(0.74, 0.06, 0.05), col.wale)
		g.box(Vector3(x, y + 0.02, hz - 0.05), Vector3(0.66, 0.56, 0.03), C_VOID)
		_foot(cx, "phao_duoi%d" % k, 0, Vector3(x - 0.37, yd, hz - 1.5), Vector3(x + 0.37, y + 0.2, hz))


## Một khẩu pháo trên bệ gỗ bốn bánh kiểu hải quân: hai má bậc thang, trục, bánh gỗ đai sắt, nêm chỉnh tầm, dây hãm.
## Nòng vẽ riêng (MultiMesh "Barrels" của tàu) để khẩu bị bắn hỏng thì nòng bật khỏi bệ được (scripts/ship_damage.gd).
static func _deck_gun(g: Geo, hx: float, y_deck: float, y: float, z: float, sx: float, wood: Color, _out_g: Geo = null, barrels: Variant = null) -> void:
	var bed := y_deck + 0.20
	g.box(Vector3((hx - 1.0) * sx, bed, z), Vector3(0.95, 0.07, 0.40), wood)
	for sz: float in [1.0, -1.0]:
		var zc := z + 0.22 * sz
		# Má súng: bốn bậc thấp dần về sau.
		for st: Array in [[0.42, 0.44, 0.40], [0.80, 0.33, 0.36], [1.12, 0.24, 0.28], [1.36, 0.16, 0.20]]:
			var ht: float = float(st[1]) * ((y - y_deck) / 0.5)
			g.box(Vector3((hx - float(st[0]) - 0.02) * sx, bed + ht * 0.5 - 0.02, zc), Vector3(float(st[2]) + 0.012, ht, 0.10), wood)
		g.cyl(Vector3((hx - 0.62) * sx, y - 0.02, z + 0.12 * sz), Vector3((hx - 0.62) * sx, y - 0.02, z + 0.29 * sz), 0.05, 0.05, C_IRON, 9, true)
		g.box(Vector3((hx - 0.62) * sx, y + 0.035, zc), Vector3(0.20, 0.025, 0.11), C_IRON)
		for wx: float in [0.50, 1.28]:
			var c := Vector3((hx - wx) * sx, y_deck + 0.14, z + 0.285 * sz)
			g.lathe(c, Vector3(0, 0, sz), [Vector2(0.0, 0.0), Vector2(0.14, 0.0), Vector2(0.14, 0.085), Vector2(0.05, 0.085), Vector2(0.045, 0.11), Vector2(0.0, 0.11)], (wood as Color).darkened(0.25), 12)
			g.lathe(c, Vector3(0, 0, sz), [Vector2(0.142, 0.022), Vector2(0.142, 0.062)], C_IRON, 12)
	for wx2: float in [0.50, 1.28]:
		g.box(Vector3((hx - wx2) * sx, y_deck + 0.14, z), Vector3(0.10, 0.10, 0.60), wood)
	g.box(Vector3((hx - 1.22) * sx, y - 0.205, z), Vector3(0.34, 0.06, 0.15), (wood as Color).darkened(0.1), Basis(Vector3.BACK, 0.10 * sx))
	if barrels != null:
		(barrels as Array).append(Transform3D(Basis.IDENTITY if sx > 0.0 else Basis(Vector3.UP, PI), Vector3(hx * sx, y, z)))
		return
	var bg := Geo.new()
	_barrel_geo(bg)
	var xf := Transform3D(Basis.IDENTITY if sx > 0.0 else Basis(Vector3.UP, PI), Vector3(hx * sx, y, z))
	bg.v = xf * bg.v
	bg.n = Transform3D(xf.basis, Vector3.ZERO) * bg.n
	g.append(bg)


## Dây hãm giật (vòng qua đuôi nòng) và hai bộ ròng rọc kéo pháo ra lỗ, buộc vào khoen trên mạn.
static func _gun_ropes(g: Geo, hx: float, y_deck: float, y: float, z: float, sx: float) -> void:
	for sz: float in [1.0, -1.0]:
		var ring := Vector3((hx - 0.09) * sx, y - 0.02, z + 0.56 * sz)
		g.ring(ring + Vector3(-0.02 * sx, -0.03, 0), Vector3.UP, Vector3.BACK, 0.045, 0.011, C_IRON, 8)
		_curve(g, [ring, Vector3((hx - 0.55) * sx, y - 0.22, z + 0.47 * sz), Vector3((hx - 1.15) * sx, y - 0.10, z + 0.33 * sz), Vector3((hx - 1.47) * sx, y + 0.0, z + 0.02 * sz)], 0.026, 0.026, C_HEMP, 6, 3)
		var hook := Vector3((hx - 1.05) * sx, y_deck + 0.30, z + 0.31 * sz)
		var eye := Vector3((hx - 0.10) * sx, y_deck + 0.34, z + 0.50 * sz)
		for q: Vector3 in [eye.lerp(hook, 0.12), eye.lerp(hook, 0.82)]:
			ShipRig.block(g, q, 0.75)
		for dy: float in [0.03, 0.0, -0.03]:
			g.cyl(eye.lerp(hook, 0.12) + Vector3(0, dy, 0), eye.lerp(hook, 0.82) + Vector3(0, dy, 0), 0.008, 0.008, C_HEMP, 4)


## Đồ lề quanh một khẩu pháo tầng dưới: lỗ pháo nhìn từ trong (khung gỗ + ánh trời), dây hãm giật,
## giá đạn, xô thuốc, gậy thông nòng treo vách. Tất cả gộp vào mesh khoang (không đổ bóng).
static func _gun_gear(cx: Dictionary, lv: int, hx: float, floor_y: float, y: float, z: float, sx: float) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.hold_det
	var gl: Geo = cx.hold_glass
	var kit: Kit = cx.hold_kit
	var wood: Color = cx.col.carriage
	var t := ShipLayout.t_of(p, z)
	var lx := _lining_x(p, t, y)
	# Lỗ pháo từ phía trong: ô sáng (biển / trời) sau nòng, khung gỗ dày, bậu cửa.
	gl.box(Vector3((lx - 0.01) * sx, y + 0.02, z), Vector3(0.02, 0.56, 0.62), Color(0.42, 0.55, 0.62))
	for dz: float in [0.36, -0.36]:
		g.box(Vector3((lx - 0.05) * sx, y + 0.02, z + dz), Vector3(0.12, 0.74, 0.11), C_INNER.darkened(0.35))
	for dy: float in [0.33, -0.31]:
		g.box(Vector3((lx - 0.05) * sx, y + dy, z), Vector3(0.12, 0.10, 0.84), C_INNER.darkened(0.35))
	# Dây hãm giật: hai sợi từ vòng sắt trên vách tới bệ pháo.
	for sz: float in [1.0, -1.0]:
		var ring := Vector3((lx - 0.04) * sx, y - 0.05, z + 0.55 * sz)
		g.box(ring, Vector3(0.05, 0.08, 0.08), C_IRON)
		g.cyl(ring, Vector3((hx - 1.2) * sx, floor_y + 0.45, z + 0.28 * sz), 0.025, 0.025, C_ROPE, 4)
	# Giá đạn (ba quả) phía trước, xô thuốc phía sau.
	var rx := (lx - 0.42) * sx
	var rz := z + 0.78
	g.box(Vector3(rx, floor_y + 0.06, rz), Vector3(0.24, 0.12, 0.62), wood)
	for k in 3:
		kit.put("cannon-ball", Vector3(rx, floor_y + 0.2, rz + (k - 1) * 0.2), 0.0, 0.3)   # nằm trên mặt giá, không lún vào gỗ
	var bp := Vector3((lx - 0.40) * sx, floor_y, z - 0.68)
	g.cyl(bp, bp + Vector3(0, 0.30, 0), 0.13, 0.15, Color(0.30, 0.20, 0.12), 8, true)
	g.cyl(bp + Vector3(0, 0.08, 0), bp + Vector3(0, 0.11, 0), 0.142, 0.142, C_IRON, 8)
	g.cyl(bp + Vector3(0, 0.24, 0), bp + Vector3(0, 0.27, 0), 0.152, 0.152, C_IRON, 8)
	_obst(cx, lv, rx, rz, 0.2)
	_obst(cx, lv, bp.x, bp.z, 0.18)
	_foot(cx, "gia_dan", lv, Vector3(rx - 0.12, floor_y, rz - 0.31), Vector3(rx + 0.12, floor_y + 0.12, rz + 0.31))
	_foot(cx, "xo_thuoc", lv, bp + Vector3(-0.15, 0, -0.15), bp + Vector3(0.15, 0.3, 0.15))
	# Gậy thông nòng và cây nhồi đạn gác trên hai móc vách, phía trên khẩu pháo.
	var ry := y + 0.75
	var rl := _lining_x(p, t, ry) - 0.08
	for k2 in 2:
		var yy := ry + k2 * 0.16
		var xa := Vector3(rl * sx, yy, z - 1.0)
		var xb := Vector3(rl * sx, yy, z + 1.0)
		g.cyl(xa, xb, 0.022, 0.022, wood.lightened(0.1), 5)
		g.cyl(xb, xb + Vector3(0, 0, 0.16), 0.07, 0.07, C_ROPE.darkened(0.3) if k2 == 0 else wood.darkened(0.2), 6, true)
	for hz: float in [-0.6, 0.6]:
		g.box(Vector3((rl + 0.03) * sx, ry + 0.06, z + hz), Vector3(0.10, 0.26, 0.05), C_IRON)


static func _port(cx: Dictionary, hx: float, y: float, z: float, sx: float, upper: bool) -> void:
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var h := 0.50 if upper else 0.64
	# Lòng lỗ tối thụt vào, bốn cạnh khung dày.
	g.box(Vector3((hx + 0.012) * sx, y, z), Vector3(0.03, h, 0.66), C_VOID)
	for dz: float in [0.36, -0.36]:
		g.box(Vector3((hx + 0.035) * sx, y, z + dz), Vector3(0.09, h + 0.12, 0.075), col.wale)
	for dy: float in [h * 0.5 + 0.035, -h * 0.5 - 0.035]:
		g.box(Vector3((hx + 0.045) * sx, y + dy, z), Vector3(0.11, 0.07, 0.80), col.wale)
	if not upper:
		return      # nắp tầng dưới đóng / mở được: MultiMesh "Lids" (_build_low_guns)
	# Nắp lỗ pháo mở hất lên, bản lề sắt, dây kéo.
	var ang := 0.85
	var hinge := Vector3((hx + 0.07) * sx, y + h * 0.5 + 0.05, z)
	var dx := Vector3(cos(ang) * sx, sin(ang), 0)
	var dyv := Vector3(-sin(ang) * sx, cos(ang), 0)
	var bs := Basis(dx, dyv, dx.cross(dyv))
	g.box(hinge + dx * (h * 0.5), Vector3(h, 0.05, 0.64), col.stripe, bs)
	g.box(hinge + dx * (h * 0.5) - dyv * 0.035, Vector3(h * 0.9, 0.025, 0.56), Color(0.40, 0.10, 0.075, M_PAINT), bs)
	for bz: float in [-0.2, 0.2]:
		g.box(hinge + dx * (h * 0.42) + dyv * 0.032 + Vector3(0, 0, bz), Vector3(h * 0.8, 0.016, 0.05), C_IRON, bs)
		(cx.rope as Ropes).seg(hinge + dx * (h * 0.9) + dyv * 0.03 + Vector3(0, 0, bz), Vector3((half_breadth(cx.p, ShipLayout.t_of(cx.p, z), y + 0.95) + 0.03) * sx, y + 0.95, z + bz * 0.6), 0.010, C_HEMP)


const GIANT_L := 70.0


## Cửa pháo đóng xen giữa các khẩu thật, cho hàng cửa chạy từ mũi tới đuôi.
static func _shut_ports(cx: Dictionary, y: float, real: Array) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var gap := (float(real[1]) - float(real[0])) / 2.0 if real.size() > 1 else 3.2
	while gap > 3.6:
		gap *= 0.5
	var z0 := float(real[0])
	var k := -int((z0 - ShipLayout.z_of(p, 0.09)) / gap)
	while z0 + gap * k < ShipLayout.z_of(p, 0.90):
		var z := z0 + gap * k
		k += 1
		if real.any(func(o: float) -> bool: return absf(o - z) < 1.2):
			continue
		var t := ShipLayout.t_of(p, z)
		var hx := half_breadth(p, t, y)
		var lean := atan2(half_breadth(p, t, y + 0.35) - half_breadth(p, t, y - 0.35), 0.7)
		var turn := atan2(half_breadth(p, ShipLayout.t_of(p, z + 0.4), y) - half_breadth(p, ShipLayout.t_of(p, z - 0.4), y), 0.8)
		for sx: float in [-1.0, 1.0]:
			var bs := Basis(Vector3.UP, turn * sx) * Basis(Vector3(0, 0, 1), -lean * sx)
			g.box(Vector3((hx + 0.02) * sx, y, z), Vector3(0.10, 0.76, 0.80), col.wale, bs)
			g.box(Vector3((hx + 0.05) * sx, y, z), Vector3(0.10, 0.62, 0.66), col.hull, bs)
			for bz: float in [-0.18, 0.18]:
				g.box(Vector3((hx + 0.105) * sx, y + 0.12, z) + bs * Vector3(0, 0, bz), Vector3(0.016, 0.36, 0.05), C_IRON, bs)


static func _build_guns(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var spec: Dictionary = cx.spec
	var out: Dictionary = cx.out
	var L: float = p.L
	var n: int = spec["guns"]
	var giant: bool = L >= GIANT_L      # hạm lớn: phần nhiều pháo nằm ở các tầng dưới, hàng cửa pháo chạy suốt mạn
	var upper: int = n if n <= 8 else int(ceil(n * (0.32 if giant else 0.5)))
	var lower: int = n - upper
	var t0 := 0.27
	var t1: float = minf(p.qs - 0.05, p.qs - (ShipLayout.stair_len(p) + 0.6) / L)
	# Tránh chỗ lên xuống tàu và chân dây chằng.
	var avoid: Array = [ShipLayout.z_of(p, 0.55)]
	for m: Dictionary in cx.masts:
		avoid.append(float(m.z) + 1.5)
	var wood: Color = col.carriage
	var barrels: Array = []
	out["barrels_l"] = []
	out["barrels_r"] = []
	var zs: Array = []
	for i in upper:
		var t: float = lerpf(t0, t1, (i + 0.5) / float(upper))
		var z: float = ShipLayout.z_of(p, t)
		for az: float in avoid:
			if absf(z - az) < 0.85:
				z = az + (0.85 if z >= az else -0.85)
		# Tàu nhỏ: bệ pháo (dài 1,54 m vào trong) không được lấn vào gờ miệng hầm.
		var s0: Dictionary = ShipLayout.stairs(p)[0]
		var za := minf(s0.z_top, s0.z_bot) - 0.52
		var zb := maxf(s0.z_top, s0.z_bot) + 0.52
		var hx0 := half_breadth(p, ShipLayout.t_of(p, z), deck_y(p, ShipLayout.t_of(p, z)) + 0.5)
		if float(s0.x1) + 0.12 > hx0 - 1.6 and float(s0.x0) - 0.12 < hx0 and z > za and z < zb:
			# Phía sau không còn chỗ cho người lách vào chân thang lầu lái thì dời khẩu pháo lên trước miệng hầm.
			var foot_z := ShipLayout.z_of(p, float(p.qs)) - ShipLayout.stair_len(p)
			z = za if z - za < zb - z or zb > foot_z - 0.95 else zb
		zs.append(z)
	for i in range(zs.size() - 2, -1, -1):
		zs[i] = minf(float(zs[i]), float(zs[i + 1]) - 0.85)     # hai bệ pháo không chồng lên nhau
	for i in upper:
		var z: float = zs[i]
		var t: float = ShipLayout.t_of(p, z)
		var yd := deck_y(p, t)
		var y: float = yd + 0.5
		var hx: float = half_breadth(p, t, y)
		for sx: float in [-1.0, 1.0]:
			(out["barrels_l" if sx < 0.0 else "barrels_r"] as Array).append(barrels.size())
			_deck_gun(cx.gun, hx, yd, y, z, sx, wood, null, barrels)
			_gun_ropes(cx.gun, hx, yd, y, z, sx)
			_foot(cx, "phao%d%s" % [i, "l" if sx < 0.0 else "r"], 0, Vector3((hx - 1.54) * sx, yd, z - 0.37), Vector3(hx * sx, y + 0.2, z + 0.37))
			_port(cx, hx, y, z, sx, true)
			var mz := Vector3((hx + 0.75) * sx, y, z)
			if sx < 0.0:
				out.muzzles_l.append(mz)
			else:
				out.muzzles_r.append(mz)
		cx.out.obstacles_deck.append({"x": hx - 0.9, "z": z, "r": 0.55})
		cx.out.obstacles_deck.append({"x": -(hx - 0.9), "z": z, "r": 0.55})
	var hg: Geo = cx.hold_det
	var levels := _gun_levels(cx)
	var left := lower
	var low: Array = []
	for li in levels.size():
		var gl: int = levels[li]
		var count := ceili(left / float(levels.size() - li))
		left -= count
		var floor_y: float = ShipLayout.level_y(p, gl)
		var z0 := ShipLayout.z_of(p, 0.17 if giant else 0.26)
		var z1 := ShipLayout.z_of(p, 0.80)
		for r: Dictionary in ShipLayout.rooms(p):
			if int(r.level) == gl and str(r.kind) == "phao":
				z0 = maxf(z0, float(r.z0) + 1.2)
				z1 = minf(z1, float(r.z1) - 1.2)
		if giant:
			_shut_ports(cx, floor_y + 0.55, range(count).map(func(i: int) -> float: return lerpf(z0, z1, (i + 0.5) / float(count))))
		for i in count:
			var z: float = lerpf(z0, z1, (i + 0.5) / float(count))
			var t: float = ShipLayout.t_of(p, z)
			var y: float = floor_y + 0.55
			var hx: float = half_breadth(p, t, y)
			for sx: float in [-1.0, 1.0]:
				var sd := 0 if sx < 0.0 else 1
				var lid_x := maxf(half_breadth(p, t, y + 0.34), half_breadth(p, t, y)) + 0.035
				low.append({"side": sd, "i": (out.muzzles_l if sd == 0 else out.muzzles_r).size(), "barrel": barrels.size(),
					"cart": Vector3(hx * sx, floor_y, z), "hinge": Vector3(lid_x * sx, y + 0.35, z)})
				(out["barrels_l" if sx < 0.0 else "barrels_r"] as Array).append(barrels.size())
				barrels.append(Transform3D(Basis.IDENTITY if sx > 0.0 else Basis(Vector3.UP, PI), Vector3(hx * sx, y, z)))
				_foot(cx, "phao%d_%d%s" % [gl, i, "l" if sx < 0.0 else "r"], gl, Vector3((hx - 1.54) * sx, floor_y, z - 0.37), Vector3(hx * sx, y + 0.2, z + 0.37))
				# Chỗ lùi của bệ khi thu pháo (GunPorts): hẹp hơn để tổ pháo vẫn đứng hai bên.
				_foot(cx, "phao_lui%d_%d%s" % [gl, i, "l" if sx < 0.0 else "r"], gl, Vector3((hx - 2.18) * sx, floor_y, z - 0.28), Vector3((hx - 1.54) * sx, y + 0.2, z + 0.28))
				_gun_gear(cx, gl, hx, floor_y, y, z, sx)
				_port(cx, hx, y, z, sx, false)
				var mz := Vector3((hx + 0.75) * sx, y, z)
				if sx < 0.0:
					out.muzzles_l.append(mz)
				else:
					out.muzzles_r.append(mz)
				cx.out.obstacles_hold.append({"level": gl, "x": (hx - 0.95) * sx, "z": z, "r": 0.55})
	if not barrels.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _barrel_mesh()
		mm.instance_count = barrels.size()
		for k in barrels.size():
			mm.set_instance_transform(k, barrels[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Barrels"
		mmi.multimesh = mm
		mmi.material_override = _detail_mat(cx.col.age)
		(cx.root as Node3D).add_child(mmi)
	_build_low_guns(cx, low, wood)


## Phần động của pháo tầng dưới: bệ (MultiMesh "Carts", trong khoang) và nắp lỗ pháo (MultiMesh "Lids", mạn
## ngoài). Khuôn dựng ở thế mở, pháo đẩy ra; scripts/gun_ports.gd thu vào / đẩy ra trên từng tàu.
static func _build_low_guns(cx: Dictionary, low: Array, wood: Color) -> void:
	cx.out["low_guns"] = low
	if low.is_empty():
		return
	var cart := Geo.new()
	_deck_gun(cart, 0.0, 0.0, 0.55, 0.0, 1.0, wood, null, [])
	var lid := Geo.new()
	var h := 0.64
	lid.box(Vector3(h * 0.5, 0, 0), Vector3(h, 0.05, 0.66), cx.col.lid)
	lid.box(Vector3(h * 0.5, -0.035, 0), Vector3(h * 0.9, 0.025, 0.56), Color(0.40, 0.10, 0.075, M_PAINT))
	for bz: float in [-0.2, 0.2]:
		lid.box(Vector3(h * 0.45, 0.035, bz), Vector3(h * 0.8, 0.02, 0.05), C_IRON)
	for part: Array in [["Carts", cart, cx.hold], ["Lids", lid, cx.root]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var tmp := (part[1] as Geo).node("m", _detail_mat(cx.col.age))      # chỉ lấy mesh; node tạm không huỷ thì thành node mồ côi (2 cái mỗi khuôn)
		mm.mesh = tmp.mesh
		tmp.free()
		mm.instance_count = low.size()
		for k in low.size():
			var e: Dictionary = low[k]
			var sx := -1.0 if int(e.side) == 0 else 1.0
			var turn := Basis.IDENTITY if sx > 0.0 else Basis(Vector3.UP, PI)
			if str(part[0]) == "Carts":
				mm.set_instance_transform(k, Transform3D(turn, e.cart))
			else:
				mm.set_instance_transform(k, Transform3D(turn * Basis(Vector3.BACK, GunPorts.LID_OPEN), e.hinge))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = part[0]
		mmi.multimesh = mm
		mmi.material_override = _detail_mat(cx.col.age)
		mmi.visibility_range_end = 90.0 if str(part[0]) == "Carts" else 600.0
		(part[2] as Node3D).add_child(mmi)


## Một nòng pháo gang đúc (gốc ở mặt vỏ tàu, nòng chĩa theo +X): núm đuôi, vành đế, các đai gờ, miệng loe, lòng nòng.
## Dáng nòng pháo tiện: (bán kính, vị trí dọc nòng), miệng nòng ở 0,60.
const GUN_PROF := [Vector2(0.0, -1.52), Vector2(0.045, -1.51), Vector2(0.062, -1.47), Vector2(0.045, -1.43), Vector2(0.032, -1.40), Vector2(0.06, -1.375), Vector2(0.13, -1.36), Vector2(0.165, -1.33),
		Vector2(0.200, -1.32), Vector2(0.200, -1.275), Vector2(0.182, -1.265), Vector2(0.176, -0.90), Vector2(0.186, -0.89), Vector2(0.186, -0.855), Vector2(0.168, -0.845), Vector2(0.158, -0.50),
		Vector2(0.167, -0.49), Vector2(0.167, -0.455), Vector2(0.146, -0.445), Vector2(0.118, 0.26), Vector2(0.127, 0.27), Vector2(0.127, 0.295), Vector2(0.116, 0.305), Vector2(0.120, 0.42),
		Vector2(0.150, 0.52), Vector2(0.156, 0.56), Vector2(0.142, 0.60), Vector2(0.074, 0.602), Vector2(0.070, 0.50)]


static func _barrel_geo(g: Geo) -> void:
	g.lathe(Vector3.ZERO, Vector3.RIGHT, GUN_PROF, mat_of(Color(0.115, 0.112, 0.11), M_IRON), 14)
	g.cyl(Vector3(0.50, 0, 0), Vector3(0.505, 0, 0), 0.071, 0.071, C_VOID, 12, true)
	g.box(Vector3(-1.10, 0.19, 0), Vector3(0.12, 0.03, 0.07), C_IRON)      # lỗ mồi
	for sz: float in [1.0, -1.0]:
		ShipBuilder._curve(g, [Vector3(-0.78, 0.15, 0.05 * sz), Vector3(-0.72, 0.23, 0.06 * sz), Vector3(-0.58, 0.23, 0.06 * sz), Vector3(-0.52, 0.14, 0.05 * sz)], 0.018, 0.018, C_IRON, 5, 2)


static func _barrel_mesh() -> ArrayMesh:
	if not _mats.has("barrel_mesh"):
		var g := Geo.new()
		_barrel_geo(g)
		_mats["barrel_mesh"] = g.mesh()
	return _mats["barrel_mesh"]


## Các tầng dưới boong có đặt pháo (rỗng nếu mọi pháo đều nằm trên boong).
static func _gun_levels(cx: Dictionary) -> Array:
	var out: Array = []
	if int(cx.spec["guns"]) <= 8:
		return out
	for r: Dictionary in ShipLayout.rooms(cx.p):
		if str(r.kind) == "phao":
			out.append(int(r.level))
	if out.is_empty():
		out.append(1)
	return out


# =====================================================================
# Cột buồm, dây, buồm, cờ: scripts/ship_rig.gd
# =====================================================================

static func _mast_defs(p: Dictionary, nm: int) -> Array:
	return ShipRig.mast_defs(p, nm)


static func _flag_mesh(w: float, h: float, mat: Material) -> MeshInstance3D:
	return ShipRig.flag_mesh(w, h, mat)


## Đèn bão trên boong (tối mới thắp, scripts/daynight.gd chỉnh độ sáng): chân các cột, đầu lầu lái, đèn đuôi,
## boong mũi. Đèn không đổ bóng và tắt khi ở xa nên nhẹ máy.
static func _build_lamps(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var gl: Geo = cx.glass
	var L: float = p.L
	var sc: float = cx.sc
	var holder := Node3D.new()
	holder.name = "Lamps"
	(cx.root as Node3D).add_child(holder)
	for m: Dictionary in cx.masts:
		# Đèn treo mặt sau cột, cao quá đầu người.
		var at := Vector3(0.0, float(m.deck) + 2.45, float(m.z) + float(m.r) + 0.2)
		_ship_lantern(g, gl, at, 1.0)
		g.box(at + Vector3(0, 0.36, -0.13), Vector3(0.035, 0.035, 0.34), C_IRON)
		_lamp(holder, at + Vector3(0, 0, 0.18), 10.0, 1.7 * sc)
	# Đầu lầu lái (soi cầu thang, cửa cabin), bánh lái, hai đầu tàu.
	var qs: float = p.qs
	_lamp(holder, Vector3(0.0, deck_y(p, qs + 0.001) + 1.3, ShipLayout.z_of(p, qs) - 0.6), 8.0, 0.9)
	var helm := ShipLayout.helm_pos(p)
	_lamp(holder, helm + Vector3(0.0, 2.3, 0.4), 8.0, 1.1)
	_lamp(holder, Vector3(0.0, deck_y(p, 1.0) + p.bul + 1.1, z_at(p, 1.0, deck_y(p, 1.0) + p.bul) - 0.6), 11.0 * sc, 1.6)
	_lamp(holder, Vector3(0.0, deck_y(p, 0.12) + 2.4, ShipLayout.z_of(p, 0.12)), 9.0, 1.3)
	if L >= 40.0:
		# Tàu dài: khoảng giữa hai cột cũng có đèn để đoạn pháo không tối.
		for t: float in [0.35, 0.62]:
			for sx: float in [1.0, -1.0]:
				var y: float = deck_y(p, t) + float(p.bul) + 0.45
				var at2 := Vector3((half_breadth(p, t, y) - 0.25) * sx, y, z_at(p, t, y))
				_ship_lantern(g, gl, at2 + Vector3(0, 0.1, 0), 0.9)
				g.cyl(at2 + Vector3(0, -0.45, 0), at2 + Vector3(0, -0.1, 0), 0.025, 0.025, C_IRON, 4)
				_lamp(holder, at2 + Vector3(-0.3 * sx, 0.25, 0), 7.0, 0.8)


static func _lamp(holder: Node3D, at: Vector3, reach: float, energy: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(1.0, 0.72, 0.42)
	l.light_energy = 0.0
	l.visible = false
	l.omni_range = reach
	l.omni_attenuation = 0.8
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 110.0
	l.distance_fade_length = 40.0
	l.set_meta("base", energy)
	l.add_to_group("ship_lamp", true)
	holder.add_child(l)


# =====================================================================
# Khoang dưới
# =====================================================================

const HAMMOCK_SAG := 0.16       # võng thuỷ thủ mắc căng: người nằm gần như thẳng


static func _hammock(g: Geo, a: Vector3, b: Vector3, width: float, sag: float, col: Color) -> void:
	var n := 7
	var prev: Array = []
	for i in n + 1:
		var u := i / float(n)
		var w := (sin(PI * u) * 0.9 + 0.1) * width * 0.5
		var c := a.lerp(b, u) - Vector3(0, sin(PI * u) * sag, 0)
		var cur: Array = [c + Vector3(-w, w * 0.35, 0), c, c + Vector3(w, w * 0.35, 0)]
		if not prev.is_empty():
			g.quad(prev[0], cur[0], cur[1], prev[1], col)
			g.quad(prev[1], cur[1], cur[2], prev[2], col.darkened(0.06))
		prev = cur


## Trần của tầng i (tầng 1 trần phẳng ở F, tầng sâu hơn là mặt dưới sàn tầng trên).
static func _ceil_y(p: Dictionary, i: int) -> float:
	return float(p.F) if i == 1 else ShipLayout.level_y(p, i - 1) - ShipLayout.FLOOR_T


## Chỗ đặt đồ có chắn lối không (thang, cửa vách, ngoài tầng).
static func _free_spot(p: Dictionary, i: int, x: float, z: float, r: float) -> bool:
	var lr := ShipLayout.level_range(p, i)
	if z - r < lr.x + 0.1 or z + r > lr.y - 0.1:
		return false
	for st: Dictionary in ShipLayout.stairs(p):
		# Thang đi lên (i) và thang đi xuống (i + 1) của tầng này, chừa thêm chiếu nghỉ hai đầu.
		if int(st.i) != i and int(st.i) != i + 1:
			continue
		if x + r > float(st.x0) - 0.5 and x - r < float(st.x1) + 0.5 \
				and z + r > minf(st.z_top, st.z_bot) - 1.4 and z - r < maxf(st.z_top, st.z_bot) + 1.4:
			return false
	for w: Dictionary in ShipLayout.walls(p):
		if int(w.level) == i and absf(z - float(w.z)) < r + 0.8 and absf(x) - r < float(w.door) + 0.2:
			return false
	# Quanh cột buồm phải chừa đủ chỗ đi vòng qua.
	for mz: float in p.get("mast_z", []):
		if absf(z - mz) < r + 1.0 and absf(x) - r < 1.7:
			return false
	return not Infirmary.covers(p, i, x, z, r)


## Nửa bề ngang của vách lót: bám đúng mặt vỏ đã dựng (vỏ thẳng giữa các hàng _rows), thụt vào một chút.
static func _lining_x(p: Dictionary, t: float, y: float) -> float:
	var ys := _rows(p, t)
	var k := 1
	while k < ys.size() - 2 and y > float(ys[k]):
		k += 1
	var a: float = ys[k - 1]
	var b: float = ys[k]
	var u := clampf((y - a) / maxf(b - a, 0.001), 0.0, 1.0)
	return maxf(0.25, lerpf(half_breadth(p, t, a), half_breadth(p, t, b), u) - 0.14)


## Các độ cao chia vách từ lo tới hi: đúng các hàng ván vỏ (cùng số điểm ở mọi trạm).
static func _lining_rows(p: Dictionary, t: float, lo: float, hi: float) -> Array:
	var out: Array = [lo]
	var ys := _rows(p, t)
	for k in ys.size() - 1:
		out.append(clampf(float(ys[k]), lo, hi))
	out.append(hi)
	out.sort()
	return out


## Sàn / trần phẳng từ z0 tới z1 ở độ cao y, chừa ô thang (hole = {} nếu kín).
static func _planks(p: Dictionary, g: Geo, y: float, z0: float, z1: float, hole: Dictionary, col: Color) -> void:
	var zs: Array = []
	var n := maxi(2, int((z1 - z0) / 1.0))
	for i in n + 1:
		zs.append(lerpf(z0, z1, i / float(n)))
	if not hole.is_empty():
		for hz: float in [float(hole.z_top), float(hole.z_bot)]:
			if hz > z0 and hz < z1:
				zs.append(hz)
	zs.sort()
	for i in range(1, zs.size()):
		var a: float = zs[i - 1]
		var b: float = zs[i]
		var wa := _lining_x(p, ShipLayout.t_of(p, a), y)
		var wb := _lining_x(p, ShipLayout.t_of(p, b), y)
		var fc: Color = col if (i % 2 == 0) else col.darkened(0.08)
		var mid := (a + b) * 0.5
		if not hole.is_empty() and mid > minf(hole.z_top, hole.z_bot) and mid < maxf(hole.z_top, hole.z_bot):
			g.quad(Vector3(-wa, y, a), Vector3(hole.x0, y, a), Vector3(hole.x0, y, b), Vector3(-wb, y, b), fc)
			g.quad(Vector3(hole.x1, y, a), Vector3(wa, y, a), Vector3(wb, y, b), Vector3(hole.x1, y, b), fc)
		else:
			g.quad(Vector3(-wa, y, a), Vector3(wa, y, a), Vector3(wb, y, b), Vector3(-wb, y, b), fc)


static func _hold_stair(cx: Dictionary, st: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.hold_det
	var i: int = st.i
	var zt: float = st.z_top
	var zb: float = st.z_bot
	var upper: float = deck_y(p, ShipLayout.t_of(p, zt)) if i == 1 else ShipLayout.level_y(p, i - 1)
	var lower := ShipLayout.level_y(p, i)
	var xm: float = (float(st.x0) + float(st.x1)) * 0.5
	var steps := 13
	var run := absf(zb - zt)
	for k in steps:
		var f := (k + 0.5) / float(steps)
		g.box(Vector3(xm, lerpf(upper, lower, f) - 0.03, lerpf(zt, zb, f)), Vector3(ShipLayout.STAIR_W, 0.07, run / steps + 0.05), col.mast.lightened(0.08))
	# Tay vịn phía giữa tàu
	var inner: float = float(st.x0) + 0.03 if xm > 0.0 else float(st.x1) - 0.03
	for x: float in [float(st.x0) + 0.04, float(st.x1) - 0.04]:
		g.cyl(Vector3(x, upper - 0.1, zt), Vector3(x, lower + 0.02, zb), 0.06, 0.06, col.wale, 5)
	# Thang từ boong chính: tay vịn bắt đầu thấp hơn mặt gờ.
	var f0 := 0.0
	if i == 1:
		f0 = clampf((0.9 - ShipLayout.COAMING_H + 0.1) / maxf(upper - lower, 0.1), 0.0, 0.4)
	g.cyl(Vector3(inner, lerpf(upper, lower, f0) + 0.9, lerpf(zt, zb, f0)), Vector3(inner, lower + 0.9, zb), 0.045, 0.045, col.mast, 6)
	for f2: float in [maxf(0.08, f0 + 0.02), 0.5, 0.92]:
		var base := Vector3(inner, lerpf(upper, lower, f2), lerpf(zt, zb, f2))
		g.cyl(base, base + Vector3(0, 0.9, 0), 0.035, 0.035, col.wale, 5)
	if i == 1:
		return  # miệng thang trên boong chính đã có gờ chắn nước trong _build_deck
	var dir := signf(zb - zt)
	var start := zt + dir * 0.8
	for x: float in [float(st.x0) - 0.05, float(st.x1) + 0.05]:
		g.box(Vector3(x, upper + 0.92, (start + zb) * 0.5), Vector3(0.08, 0.07, absf(zb - start)), col.mast)
		for f3: float in [0.0, 0.5, 1.0]:
			g.box(Vector3(x, upper + 0.46, lerpf(start, zb, f3)), Vector3(0.07, 0.92, 0.07), col.wale)
	g.box(Vector3(xm, upper + 0.92, zb), Vector3(ShipLayout.STAIR_W + 0.1, 0.07, 0.08), col.mast)


static func _lantern(cx: Dictionary, pos: Vector3, ceil_y: float, warm: Color, energy: float) -> void:
	var g: Geo = cx.hold_det
	var gl: Geo = cx.hold_glass
	g.cyl(Vector3(pos.x, ceil_y, pos.z), pos + Vector3(0, 0.14, 0), 0.012, 0.012, C_IRON, 3)
	gl.box(pos, Vector3(0.17, 0.24, 0.17), C_GLASS)
	g.box(pos + Vector3(0, 0.14, 0), Vector3(0.21, 0.04, 0.21), C_IRON)
	g.box(pos - Vector3(0, 0.14, 0), Vector3(0.19, 0.04, 0.19), C_IRON)
	var light := OmniLight3D.new()
	light.name = "Lantern"
	light.position = pos
	light.light_color = warm
	light.light_energy = energy
	light.omni_range = 8.0
	light.omni_attenuation = 1.3
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 40.0
	light.distance_fade_length = 15.0
	(cx.hold as Node3D).add_child(light)


static func _bulkhead(cx: Dictionary, w: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.hold_det
	var i: int = w.level
	var z: float = w.z
	var door: float = w.door
	var lo := ShipLayout.level_y(p, i)
	var hi := _ceil_y(p, i)
	var t := ShipLayout.t_of(p, z)
	var wood: Color = C_INNER.darkened(0.15)
	var ys := _lining_rows(p, t, lo, hi)
	for r in ys.size() - 1:
		var a := maxf(door, _lining_x(p, t, ys[r]))
		var b := maxf(door, _lining_x(p, t, ys[r + 1]))
		for sx: float in [1.0, -1.0]:
			g.quad(Vector3(door * sx, ys[r], z), Vector3(a * sx, ys[r], z), Vector3(b * sx, ys[r + 1], z), Vector3(door * sx, ys[r + 1], z), wood)
	# Đố cửa
	for sx: float in [1.0, -1.0]:
		g.box(Vector3(door * sx, (lo + hi) * 0.5, z), Vector3(0.16, hi - lo, 0.18), col.wale)
	if hi - lo > 2.45:
		g.box(Vector3(0, (lo + 2.35 + hi) * 0.5, z), Vector3(door * 2.0, hi - lo - 2.35, 0.08), wood)
	g.box(Vector3(0, lo + 2.32, z), Vector3(door * 2.0 + 0.2, 0.14, 0.20), col.wale)


static func _obst(cx: Dictionary, i: int, x: float, z: float, r: float) -> void:
	cx.out.obstacles_hold.append({"level": i, "x": x, "z": z, "r": r})


static func _room_ngu(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.hold_det
	var kit: Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var hi := _ceil_y(p, i)
	var z: float = float(r.z0) + 0.5
	while z + 2.0 < float(r.z1) - 0.3:
		var hw := ShipLayout.hold_half_width(p, z + 1.0, i)
		var xs: Array = [hw * 0.62]
		if hw > 4.0:
			xs.append(hw * 0.30)
		for xa: float in xs:
			for sx: float in [1.0, -1.0]:
				var x := xa * sx
				# Võng dài 2 m: không mắc vắt ngang trên giường bệnh.
				if not _free_spot(p, i, x, z + 1.0, 0.5) or Infirmary.covers(p, i, x, z + 0.4, 0.4) or Infirmary.covers(p, i, x, z + 1.6, 0.4):
					continue
				_hammock(g, Vector3(x, lo + 1.15, z), Vector3(x, lo + 1.15, z + 2.0), 0.80, HAMMOCK_SAG, C_CLOTH)
				for zz: float in [z, z + 2.0]:
					g.cyl(Vector3(x, lo + 1.15, zz), Vector3(x, hi - 0.15, zz), 0.012, 0.012, C_ROPE, 3)
				_obst(cx, i, x, z + 1.0, 0.4)
				# AT1.7: chỗ nằm thật trên võng; bước lên từ phía lối giữa.
				cx.out.seats.append({"kind": "sleep", "level": i, "yaw": 0.0, "seat": Vector3(x, lo, z + 1.0),
					"near": Vector3(x - sx * 0.80, lo, z + 1.0), "lie": Vector3(x, lo + 1.15 - HAMMOCK_SAG + 0.05, z + 1.0 + Infirmary.ORIGIN)})
		# Ghế dài ngồi nghỉ cạnh lối giữa (chỗ nào đủ rộng, không chắn thang / cửa / cột).
		for sx2: float in [1.0, -1.0]:
			var bx := 1.35 * sx2
			if hw * 0.62 > 2.1 and _free_spot(p, i, bx, z + 1.0, 0.5):
				g.box(Vector3(bx, lo + 0.43, z + 1.0), Vector3(0.34, 0.07, 1.1), Color(0.38, 0.27, 0.17))
				for leg: float in [0.45, -0.45]:
					g.box(Vector3(bx, lo + 0.2, z + 1.0 + leg), Vector3(0.26, 0.40, 0.07), Color(0.30, 0.21, 0.13))
				_obst(cx, i, bx, z + 0.7, 0.15)
				_obst(cx, i, bx, z + 1.3, 0.15)
				for along: float in [0.27, -0.27]:
					_seat(cx, i, "rest", bx, z + 1.0 + along, -sx2)
		# Rương đồ cá nhân dưới võng ngoài cùng
		for sx: float in [1.0, -1.0]:
			if hw > 1.7 and _free_spot(p, i, (hw - 0.25) * sx, z + 0.4, 0.35):
				kit.put("chest", Vector3((hw - 0.2) * sx, lo, z + 0.4), -PI * 0.5 * sx, 0.42)
				_obst(cx, i, (hw - 0.2) * sx, z + 0.4, 0.35)
		z += 2.7


## Một chỗ ngồi thật trên ghế: bench_x = tâm mặt ghế, face = hướng người ngồi quay mặt (+1 ra mạn phải, -1 mạn trái).
## seat = chỗ đặt chân khi ngồi (hông lùi sau chân 0,33 m), near = chỗ đứng trước khi ngồi xuống (phía lối đi).
static func _seat(cx: Dictionary, i: int, kind: String, bench_x: float, z: float, face: float) -> void:
	var y := ShipLayout.level_y(cx.p, i)
	cx.out.seats.append({
		"kind": kind, "level": i, "yaw": face * PI * 0.5,
		"seat": Vector3(bench_x + face * 0.33, y, z),
		"near": Vector3(bench_x - face * 0.55 if kind == "eat" else bench_x + face * 0.62, y, z),
	})


static func _room_kho(cx: Dictionary, i: int, r: Dictionary, rng: RandomNumberGenerator) -> void:
	var p: Dictionary = cx.p
	var kit: Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var models := ["barrel", "crate", "crate-bottles", "barrel", "crate"]
	var z: float = float(r.z0) + 0.7
	while z < float(r.z1) - 0.6:
		var hw := ShipLayout.hold_half_width(p, z, i)
		var xs: Array = [hw - 0.35, -(hw - 0.35)]
		if hw > 3.8:
			xs.append_array([hw * 0.48, -hw * 0.48])
		for x: float in xs:
			if absf(x) < 1.0 or rng.randf() < 0.2 or not _free_spot(p, i, x, z, 0.45):
				continue
			var m: String = models[rng.randi() % models.size()]
			var sc := rng.randf_range(0.55, 0.68)
			kit.put(m, Vector3(x, lo, z), rng.randf() * TAU, sc)
			_obst(cx, i, x, z, 0.45)
			# Chỉ chồng lên hòm nắp phẳng: hòm chai có cổ chai nhô lên, chồng là xuyên nhau.
			if m != "barrel" and rng.randf() < 0.5 and m == "crate":
				kit.put("crate", Vector3(x, lo + 0.77 * sc, z), rng.randf() * TAU, sc * 0.85)
		z += 1.25


static func _room_thuoc_sung(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.hold_det
	var kit: Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var z: float = float(r.z0) + 0.6
	while z < float(r.z1) - 0.5:
		var hw := ShipLayout.hold_half_width(p, z, i)
		for sx: float in [1.0, -1.0]:
			var x := (hw - 0.3) * sx
			if absf(x) < 0.9 or not _free_spot(p, i, x, z, 0.4):
				continue
			for k in 2:
				_barrel(g, Vector3(x, lo + k * 0.47, z), 0.55)
				g.cyl(Vector3(x, lo + k * 0.47 + 0.20, z), Vector3(x, lo + k * 0.47 + 0.27, z), 0.19, 0.19, Color(0.62, 0.10, 0.07), 10)
			_obst(cx, i, x, z, 0.35)
		z += 0.8
	# Đạn pháo xếp đống
	for k in 4:
		var zb: float = float(r.z1) - 0.7
		if _free_spot(p, i, -1.1 + k * 0.22, zb, 0.15):
			kit.put("cannon-ball", Vector3(-1.1 + k * 0.22, lo + 0.11, zb), 0.0, 0.34)


static func _room_bep(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.hold_det
	var gl: Geo = cx.hold_glass
	var kit: Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var hi := _ceil_y(p, i)
	var zs: float = float(r.z0) + 1.3
	var hw := ShipLayout.hold_half_width(p, zs, i)
	# Bếp lò gạch sát mạn trái, ống khói lên trần
	var x := -(hw - 0.65)
	if _free_spot(p, i, x, zs, 0.6):
		g.box(Vector3(x, lo + 0.45, zs), Vector3(1.0, 0.9, 1.1), Color(0.50, 0.24, 0.17))
		g.box(Vector3(x, lo + 0.93, zs), Vector3(1.08, 0.08, 1.18), C_IRON)
		gl.box(Vector3(x + 0.505, lo + 0.38, zs), Vector3(0.02, 0.28, 0.42), Color(1.0, 0.48, 0.12))
		g.cyl(Vector3(x, lo + 0.97, zs), Vector3(x, hi, zs), 0.11, 0.11, C_IRON, 8)
		g.cyl(Vector3(x + 0.18, lo + 0.97, zs + 0.24), Vector3(x + 0.18, lo + 1.24, zs + 0.24), 0.2, 0.23, C_IRON, 10, true)
		_obst(cx, i, x, zs, 0.65)
		_lantern(cx, Vector3(x + 0.9, lo + 1.0, zs), lo + 1.15, Color(1.0, 0.45, 0.15), 1.4)
	# Bàn ăn dài với ghế băng, xếp dọc hai mạn
	var z: float = float(r.z0) + 1.3
	while z < float(r.z1) - 1.0:
		for sd: float in [1.0, -1.0]:
			var tx := (ShipLayout.hold_half_width(p, z, i) - 1.1) * sd
			if absf(tx) < 1.1 or not _free_spot(p, i, tx, z, 0.9):
				continue
			g.box(Vector3(tx, lo + 0.75, z), Vector3(0.8, 0.07, 1.7), col.wale.lightened(0.18))
			for sz: float in [0.75, -0.75]:
				g.box(Vector3(tx, lo + 0.36, z + sz), Vector3(0.6, 0.72, 0.08), col.wale)
			for sx: float in [0.62, -0.62]:
				g.box(Vector3(tx + sx, lo + 0.43, z), Vector3(0.30, 0.07, 1.6), col.wale.lightened(0.08))
				for leg: float in [0.65, -0.65]:
					g.box(Vector3(tx + sx, lo + 0.2, z + leg), Vector3(0.22, 0.40, 0.07), col.wale)
			# Hai chỗ ngồi ăn trên ghế băng phía lối đi.
			for along: float in [0.42, -0.42]:
				_seat(cx, i, "eat", tx - sd * 0.62, z + along, sd)
			kit.put("bottle", Vector3(tx, lo + 0.79, z + 0.3), 0.0, 0.4)
			g.cyl(Vector3(tx - 0.15, lo + 0.79, z - 0.4), Vector3(tx - 0.15, lo + 0.83, z - 0.4), 0.1, 0.13, C_BRASS, 8, true)
			_obst(cx, i, tx, z - 0.45, 0.55)
			_obst(cx, i, tx, z + 0.45, 0.55)
		z += 2.8
	# Thùng nước, thùng lương ở cuối bếp
	for k in 3:
		var zb := float(r.z1) - 0.7
		var bx := (k - 1) * 0.62
		if _free_spot(p, i, bx, zb, 0.35):
			_barrel(g, Vector3(bx, lo, zb), 0.85)
			_obst(cx, i, bx, zb, 0.35)


static func _bars(cx: Dictionary, i: int, a: Vector3, b: Vector3, h: float) -> void:
	var g: Geo = cx.hold_det
	var n := maxi(2, int(a.distance_to(b) / 0.17))
	for k in n + 1:
		var q := a.lerp(b, k / float(n))
		g.cyl(q, q + Vector3(0, h, 0), 0.016, 0.016, C_IRON, 4)
	for hy: float in [0.08, h * 0.55, h - 0.04]:
		g.cyl(a + Vector3(0, hy, 0), b + Vector3(0, hy, 0), 0.03, 0.03, C_IRON, 4)
	var m := maxi(1, int(ceil(a.distance_to(b) / 0.4)))
	for k in m + 1:
		var q2 := a.lerp(b, k / float(m))
		_obst(cx, i, q2.x, q2.z, 0.15)


## Buồng giam: xà lim song sắt dọc hai mạn.
static func _room_giam(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.hold_det
	var col: Dictionary = cx.col
	var lo := ShipLayout.level_y(p, i)
	var h := minf(2.4, _ceil_y(p, i) - lo)
	var z: float = float(r.z0) + 1.0
	while z + 1.8 < float(r.z1) - 0.3:
		var hw := minf(ShipLayout.hold_half_width(p, z, i), ShipLayout.hold_half_width(p, z + 1.8, i))
		var inner := maxf(1.1, hw - 1.6)
		for sx: float in [1.0, -1.0]:
			if hw - inner < 0.8 or not _free_spot(p, i, (inner + 0.6) * sx, z + 0.9, 0.9):
				continue
			_bars(cx, i, Vector3(inner * sx, lo, z), Vector3(inner * sx, lo, z + 1.8), h)
			for zz: float in [z, z + 1.8]:
				_bars(cx, i, Vector3(inner * sx, lo, zz), Vector3(hw * sx, lo, zz), h)
			g.box(Vector3((hw - 0.3) * sx, lo + 0.25, z + 0.9), Vector3(0.55, 0.1, 1.4), col.wale.lightened(0.1))
			for k in 2:
				cx.out.cells.append({"pos": Vector3((inner + 0.45) * sx, lo, z + 0.55 + 0.7 * k), "yaw": -sx * PI * 0.5, "level": i})
		z += 2.0


## Lồng giam nhỏ trong kho của tàu một tầng (giam 2 người).
static func _small_cage(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	# Giường bệnh đã xếp trước. Lượt đầu chừa rộng như mọi đồ khác; tàu tí hon không còn chỗ thì lượt hai chỉ
	# cần mạn trái (mạn phải là cầu thang) không đè lên giường: cột giữa khoang không chạm xà lim sát vách.
	for loose: bool in [false, true]:
		for sx: float in ([-1.0] if loose else [-1.0, 1.0]):
			var z: float = float(r.z1) - 2.0
			while z > float(r.z0) + (0.15 if loose else 0.3):
				var hw := minf(ShipLayout.hold_half_width(p, z, i), ShipLayout.hold_half_width(p, z + 1.3, i))
				var x := (hw - 0.55) * sx
				var free := false
				if loose:
					free = not Infirmary.covers(p, i, x, z + 0.4, 0.4) and not Infirmary.covers(p, i, x, z + 0.9, 0.4)
				else:
					free = _free_spot(p, i, x, z + 0.65, 0.7)
				if hw - 1.1 > 0.8 and free:
					_cage(cx, i, z, sx, hw)
					return
				z -= 0.2


static func _cage(cx: Dictionary, i: int, z: float, sx: float, hw: float) -> void:
	var p: Dictionary = cx.p
	var lo := ShipLayout.level_y(p, i)
	var h := minf(2.0, _ceil_y(p, i) - lo)
	var inner := hw - 1.1
	_bars(cx, i, Vector3(inner * sx, lo, z), Vector3(inner * sx, lo, z + 1.3), h)
	for zz: float in [z, z + 1.3]:
		_bars(cx, i, Vector3(inner * sx, lo, zz), Vector3(hw * sx, lo, zz), h)
	for k in 2:
		cx.out.cells.append({"pos": Vector3((inner + 0.5) * sx, lo, z + 0.35 + 0.6 * k), "yaw": -sx * PI * 0.5, "level": i})


static func _room_phao(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.hold_det
	var kit: Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var z: float = float(r.z0) + 1.0
	while z < float(r.z1) - 1.0:
		var x := ShipLayout.hold_half_width(p, z, i) * 0.30
		if x > 0.9 and _free_spot(p, i, x, z, 0.4):
			for k in 3:
				kit.put("cannon-ball", Vector3(x + (k - 1) * 0.22, lo + 0.11, z), 0.0, 0.34)
			_obst(cx, i, x, z, 0.3)
			_coil(cx.hold_kit, Vector3(-x, lo, z))
		z += 3.5


## Cabin thuyền trưởng ở đuôi: bàn hải đồ, giường, rương, cửa sổ đuôi.
static func _room_cabin(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.hold_det
	var gl: Geo = cx.hold_glass
	var kit: Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var z0: float = r.z0
	var z1: float = r.z1
	var zt: float = lerpf(z0, z1, 0.42)
	var tw := minf(1.5, ShipLayout.hold_half_width(p, zt, i) * 0.6)
	g.box(Vector3(0, lo + 0.008, zt), Vector3(tw * 1.9, 0.012, 2.2), Color(0.42, 0.09, 0.09))
	g.box(Vector3(0, lo + 0.019, zt), Vector3(tw * 1.6, 0.012, 1.9), Color(0.55, 0.14, 0.10))
	g.box(Vector3(0, lo + 0.78, zt), Vector3(tw, 0.07, 0.85), col.wale.lightened(0.18))
	for sx: float in [1.0, -1.0]:
		for sz: float in [1.0, -1.0]:
			g.box(Vector3((tw * 0.5 - 0.08) * sx, lo + 0.37, zt + 0.34 * sz), Vector3(0.08, 0.74, 0.08), col.wale)
	g.box(Vector3(-tw * 0.10, lo + 0.82, zt), Vector3(tw * 0.6, 0.012, 0.55), Color(0.88, 0.80, 0.60))
	for a: float in [0.78, -0.78]:
		g.box(Vector3(-tw * 0.20, lo + 0.83, zt + 0.05), Vector3(0.16, 0.01, 0.03), Color(0.7, 0.1, 0.08), Basis(Vector3.UP, a))
	g.cyl(Vector3(tw * 0.34, lo + 0.815, zt - 0.2), Vector3(tw * 0.34, lo + 0.96, zt - 0.2), 0.025, 0.025, Color(0.9, 0.88, 0.8), 5)
	gl.box(Vector3(tw * 0.34, lo + 1.0, zt - 0.2), Vector3(0.035, 0.07, 0.035), C_GLASS)
	kit.put("bottle", Vector3(tw * 0.30, lo + 0.815, zt + 0.22), 0.0, 0.42)
	_obst(cx, i, 0.0, zt, maxf(tw * 0.5, 0.5))
	CabinDecor.hold_room(cx, i, lo, z0, zt, tw)
	# Giường bên trái, rương bên phải, sát vách đuôi
	var zk: float = z1 - 1.6
	var hwk := minf(ShipLayout.hold_half_width(p, zk + 0.9, i), ShipLayout.hold_half_width(p, zk - 0.9, i))
	var bx := -(hwk - 0.45)
	g.box(Vector3(bx, lo + 0.25, zk), Vector3(0.80, 0.50, 1.95), col.wale)
	g.box(Vector3(bx, lo + 0.53, zk + 0.15), Vector3(0.74, 0.08, 1.55), Color(0.50, 0.12, 0.10))
	g.box(Vector3(bx, lo + 0.56, zk - 0.78), Vector3(0.60, 0.10, 0.34), Color(0.90, 0.88, 0.82))
	for oz: float in [-0.55, 0.55]:
		_obst(cx, i, bx, zk + oz, 0.45)
	cx.out["bed"] = Vector3(bx, lo, zk)
	kit.put("chest", Vector3(hwk - 0.4, lo, zk), -PI * 0.5, 0.60)
	_obst(cx, i, hwk - 0.4, zk, 0.5)
	# Tàu nhỏ: đây là phòng thuyền trưởng, kho vũ khí áp vách mạn phải giữa cửa và cái rương. Tàu có cabin thì kho ở cabin.
	if ShipLayout.cabin(p).is_empty():
		var za := (z0 + 0.4 + zk - 0.55) * 0.5
		var hs := Armory.W * 0.5
		Armory.place(cx, i, lo, za, Armory.wall_x(p, za - hs, za + hs, lo + 0.05, lo + Armory.H))
	# Cửa sổ đuôi nhìn từ trong
	var zc := z1 - 0.04
	var hwi := half_breadth(p, ShipLayout.t_of(p, zc), lo + 1.4) - 0.3
	if hwi > 0.6:
		var cnt := 3 if float(p.L) < 30.0 else 5
		for k in cnt:
			var x: float = lerpf(-hwi * 0.68, hwi * 0.68, k / float(cnt - 1))
			gl.box(Vector3(x, lo + 1.45, zc - 0.03), Vector3(hwi * 1.5 / cnt * 0.78, 0.70, 0.03), C_SKYLIGHT)
			g.box(Vector3(x, lo + 1.45, zc - 0.05), Vector3(0.04, 0.70, 0.03), col.wale)
			g.box(Vector3(x, lo + 1.45, zc - 0.05), Vector3(hwi * 1.5 / cnt * 0.78, 0.04, 0.03), col.wale)
		g.box(Vector3(0, lo + 1.03, zc - 0.10), Vector3(hwi * 1.7, 0.07, 0.22), col.wale)


## Ghế tựa nhỏ quay mặt theo hướng face (vector đơn vị trên mặt phẳng).
static func _chair(g: Geo, base: Vector3, face: Vector3, col: Color) -> void:
	var yaw := atan2(face.x, face.z)
	var bs := Basis(Vector3.UP, yaw)
	g.box(base + Vector3(0, 0.46, 0), Vector3(0.44, 0.06, 0.42), col, bs)
	for lx: float in [0.18, -0.18]:
		for lz: float in [0.17, -0.17]:
			g.box(base + bs * Vector3(lx, 0.22, lz), Vector3(0.05, 0.44, 0.05), col.darkened(0.2), bs)
	g.box(base + bs * Vector3(0, 0.78, -0.19), Vector3(0.42, 0.58, 0.05), col, bs)


## Khoang thuyền trưởng dưới lầu lái (chỉ tàu đủ cao, xem ShipLayout.cabin): sàn, vách lót, xà trần,
## vách trước có khung cửa, vách đuôi có cửa sổ và ghế dài, bàn ăn, bàn hải đồ, giường, rương, bàn viết,
## tủ sách, đèn lồng. Gộp vào mesh khoang (ẩn khi camera ở xa), vật cản ghi ở obstacles_hold với level 0.
static func _build_cabin(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var cab := ShipLayout.cabin(p)
	if cab.is_empty():
		return
	var col: Dictionary = cx.col
	var g: Geo = cx.hold_det
	var gl: Geo = cx.hold_glass
	var kit: Kit = cx.hold_kit
	var lo: float = cab.y
	var z0: float = cab.z0
	var z1: float = cab.z1
	var lc := z1 - z0
	var panel := Color(0.56, 0.40, 0.25)
	var fw := Color(0.34, 0.20, 0.12)            # gỗ gụ cho đồ đạc
	var trim := Color(0.55, 0.36, 0.20)
	var ceil_at := func(z: float) -> float: return deck_y(p, ShipLayout.t_of(p, z)) - 0.01
	# Sàn ván + thảm
	_planks(p, g, lo + 0.004, z0 + 0.02, z1, {}, C_FLOOR.lightened(0.06))
	# Vách lót hai bên, sườn, xà trần, nẹp ngang tầm hông
	var cnt := maxi(6, int(lc / 1.1))
	var prev: Array = []
	for k in cnt + 1:
		var z := lerpf(z0 + 0.02, z1, k / float(cnt))
		var t := ShipLayout.t_of(p, z)
		var hi: float = ceil_at.call(z)
		var cur: Array = []
		for y: float in _lining_rows(p, t, lo, hi):
			cur.append(Vector3(_lining_x(p, t, y), y, z))
		if not prev.is_empty():
			for r in cur.size() - 1:
				var wc: Color = panel.darkened(0.04 * (r % 3))
				for sx: float in [1.0, -1.0]:
					var m := Vector3(sx, 1, 1)
					# Thứ tự đỉnh quyết định pháp tuyến: hai mạn đều phải quay vào trong, không thì một bên đen kịt.
					if sx > 0.0:
						g.quad((prev[r] as Vector3) * m, (prev[r + 1] as Vector3) * m, (cur[r + 1] as Vector3) * m, (cur[r] as Vector3) * m, wc)
					else:
						g.quad((prev[r] as Vector3) * m, (cur[r] as Vector3) * m, (cur[r + 1] as Vector3) * m, (prev[r + 1] as Vector3) * m, wc)
			var zm := (z + float((prev[0] as Vector3).z)) * 0.5
			var tm := ShipLayout.t_of(p, zm)
			for sx2: float in [1.0, -1.0]:
				g.box(Vector3((_lining_x(p, tm, lo + 0.95) - 0.025) * sx2, lo + 0.95, zm), Vector3(0.05, 0.07, z - float((prev[0] as Vector3).z) + 0.01), trim)
				g.box(Vector3((_lining_x(p, tm, lo + 0.08) - 0.03) * sx2, lo + 0.08, zm), Vector3(0.06, 0.16, z - float((prev[0] as Vector3).z) + 0.01), fw)
		if k % 2 == 1 or k == cnt:
			var bw := _lining_x(p, t, hi) - 0.03
			g.box(Vector3(0, hi - 0.08, z), Vector3(bw * 2.0, 0.15, 0.17), C_INNER.darkened(0.25))
			for sx3: float in [1.0, -1.0]:
				for r2 in cur.size() - 1:
					var pa: Vector3 = (cur[r2] as Vector3) * Vector3(sx3, 1, 1) - Vector3(0.05 * sx3, 0, 0)
					var pb: Vector3 = (cur[r2 + 1] as Vector3) * Vector3(sx3, 1, 1) - Vector3(0.05 * sx3, 0, 0)
					g.cyl(pa, pb, 0.06, 0.06, C_INNER.darkened(0.3), 4)
		prev = cur
	# Vách trước nhìn từ trong: kín từ sàn tới ngưỡng, chừa khung cửa, khung cửa gỗ sáng.
	var zf := z0 + 0.025
	var tf := ShipLayout.t_of(p, zf)
	var hf: float = float(ceil_at.call(zf)) + 0.01      # sát mặt dưới lầu lái, không để khe hở thấy nẹp vàng phía ngoài
	var dw: float = cab.door
	var sill: float = cab.sill
	var top: float = cab.top
	var ys := _lining_rows(p, tf, lo, hf)
	for r3 in ys.size() - 1:
		var xa := _lining_x(p, tf, ys[r3])
		var xb := _lining_x(p, tf, ys[r3 + 1])
		for sx4: float in [1.0, -1.0]:
			if sx4 > 0.0:
				g.quad(Vector3(dw, ys[r3], zf), Vector3(dw, ys[r3 + 1], zf), Vector3(xb, ys[r3 + 1], zf), Vector3(xa, ys[r3], zf), panel.darkened(0.08))
			else:
				g.quad(Vector3(-dw, ys[r3], zf), Vector3(-xa, ys[r3], zf), Vector3(-xb, ys[r3 + 1], zf), Vector3(-dw, ys[r3 + 1], zf), panel.darkened(0.08))
	g.quad(Vector3(-dw, lo, zf), Vector3(-dw, sill, zf), Vector3(dw, sill, zf), Vector3(dw, lo, zf), panel.darkened(0.08))
	g.quad(Vector3(-dw, top, zf), Vector3(-dw, hf, zf), Vector3(dw, hf, zf), Vector3(dw, top, zf), panel.darkened(0.08))
	for sx5: float in [1.0, -1.0]:
		g.box(Vector3((dw + 0.05) * sx5, (lo + top) * 0.5, zf + 0.03), Vector3(0.10, top - lo, 0.06), trim)
	g.box(Vector3(0, top + 0.05, zf + 0.03), Vector3(dw * 2.0 + 0.2, 0.10, 0.06), trim)
	g.box(Vector3(0, (lo + sill) * 0.5, zf + 0.03), Vector3(dw * 2.0, sill - lo, 0.06), fw)
	# Vách đuôi + cửa sổ (đúng các hàng cửa sổ ở đuôi tàu) + ghế dài dưới cửa sổ
	var tb := ShipLayout.t_of(p, z1)
	var hb: float = ceil_at.call(z1)
	var yb := _lining_rows(p, tb, lo, hb)
	for r4 in yb.size() - 1:
		var x0b := _lining_x(p, tb, yb[r4])
		var x1b := _lining_x(p, tb, yb[r4 + 1])
		g.quad(Vector3(-x0b, yb[r4], z1), Vector3(x0b, yb[r4], z1), Vector3(x1b, yb[r4 + 1], z1), Vector3(-x1b, yb[r4 + 1], z1), panel.darkened(0.1))
	var count := 3 if float(p.L) < 30.0 else 5
	for ry: float in cx.get("stern_rows", []):
		if ry + 0.42 > hb - 0.1:
			continue
		var hwi := _lining_x(p, tb, ry) - 0.15
		var ww := hwi * 1.5 / count * 0.78
		for i in count:
			var x: float = lerpf(-hwi * 0.68, hwi * 0.68, i / float(count - 1))
			gl.box(Vector3(x, ry, z1 - 0.02), Vector3(ww, 0.70, 0.02), C_SKYLIGHT)
			g.box(Vector3(x, ry, z1 - 0.04), Vector3(0.04, 0.70, 0.03), fw)
			g.box(Vector3(x, ry, z1 - 0.04), Vector3(ww, 0.04, 0.03), fw)
			for ex: float in [-0.5, 0.5]:
				g.box(Vector3(x + ex * (ww + 0.06), ry, z1 - 0.05), Vector3(0.06, 0.82, 0.06), trim)
			g.box(Vector3(x, ry + 0.41, z1 - 0.05), Vector3(ww + 0.12, 0.06, 0.06), trim)
		g.box(Vector3(0, ry - 0.42, z1 - 0.09), Vector3(hwi * 1.85, 0.06, 0.16), trim)
	var bench_w := _lining_x(p, tb, lo + 0.45) - 0.1
	g.box(Vector3(0, lo + 0.44, z1 - 0.25), Vector3(bench_w * 2.0, 0.08, 0.48), fw.lightened(0.18))
	g.box(Vector3(0, lo + 0.2, z1 - 0.47), Vector3(bench_w * 2.0, 0.40, 0.04), fw)
	g.box(Vector3(0, lo + 0.49, z1 - 0.25), Vector3(bench_w * 1.9, 0.04, 0.42), Color(0.50, 0.12, 0.10))
	# Chân cột buồm lái xuyên qua khoang: đai đồng ở sàn và trần
	for mz: float in p.get("mast_z", []):
		if mz > z0 + 0.3 and mz < z1 - 0.3:
			var mr: float = cx.mast_r
			g.cyl(Vector3(0, lo, mz), Vector3(0, lo + 0.12, mz), mr + 0.10, mr + 0.06, fw, 10, true)
			g.cyl(Vector3(0, lo + 1.2, mz), Vector3(0, lo + 1.26, mz), mr + 0.02, mr + 0.02, C_BRASS, 10)
			g.cyl(Vector3(0, float(ceil_at.call(mz)) - 0.2, mz), Vector3(0, float(ceil_at.call(mz)), mz), mr + 0.05, mr + 0.12, fw, 10, true)
			_obst(cx, 0, 0.0, mz, mr + 0.12)
	# Bàn ăn dài giữa khoang, ghế hai bên
	var zd := z0 + lc * 0.40
	var tl := clampf(lc * 0.2, 2.0, 3.4)
	# Thảm hai lớp: mặt trên cách sàn ván và cách nhau ≥ 1 cm (khỏi đè hình).
	g.box(Vector3(0, lo + 0.011, zd), Vector3(2.9, 0.012, tl + 1.6), Color(0.45, 0.10, 0.09))
	g.box(Vector3(0, lo + 0.022, zd), Vector3(2.5, 0.012, tl + 1.2), Color(0.60, 0.42, 0.18))
	g.box(Vector3(0, lo + 0.76, zd), Vector3(1.05, 0.06, tl), trim)
	for sz: float in [1.0, -1.0]:
		for sx6: float in [1.0, -1.0]:
			g.box(Vector3(0.42 * sx6, lo + 0.37, zd + (tl * 0.5 - 0.12) * sz), Vector3(0.07, 0.74, 0.07), fw)
	var nch := maxi(2, int(tl / 0.75))
	for c in nch:
		var cz := zd + lerpf(-tl * 0.5 + 0.4, tl * 0.5 - 0.4, c / float(maxi(1, nch - 1)))
		for sx7: float in [1.0, -1.0]:
			_chair(g, Vector3(0.82 * sx7, lo, cz), Vector3(-sx7, 0, 0), fw.lightened(0.1))
		kit.put("bottle", Vector3(0.15 * (1.0 if c % 2 == 0 else -1.0), lo + 0.79, cz), 0.0, 0.36)
		g.cyl(Vector3(-0.2, lo + 0.79, cz + 0.2), Vector3(-0.2, lo + 0.81, cz + 0.2), 0.12, 0.13, C_BRASS, 8, true)
	for oz in range(0, int(tl / 0.7) + 1):
		_obst(cx, 0, 0.0, zd - tl * 0.5 + 0.15 + oz * 0.7, 0.95)
	# Bàn hải đồ: hải đồ trải, compa, nến, quả địa cầu cạnh bàn
	var zc := z0 + lc * 0.66
	g.box(Vector3(0, lo + 0.86, zc), Vector3(1.6, 0.07, 1.05), fw.lightened(0.2))
	g.box(Vector3(0, lo + 0.42, zc), Vector3(1.3, 0.8, 0.75), fw)
	g.box(Vector3(-0.1, lo + 0.9, zc), Vector3(1.15, 0.01, 0.78), Color(0.88, 0.80, 0.60))
	for a: float in [0.6, -0.6]:
		g.box(Vector3(-0.3, lo + 0.91, zc + 0.05), Vector3(0.18, 0.01, 0.025), C_BRASS, Basis(Vector3.UP, a))
	g.box(Vector3(0.25, lo + 0.91, zc - 0.15), Vector3(0.30, 0.01, 0.012), C_DARK, Basis(Vector3.UP, 0.4))
	g.cyl(Vector3(0.6, lo + 0.895, zc - 0.3), Vector3(0.6, lo + 1.05, zc - 0.3), 0.03, 0.03, Color(0.92, 0.9, 0.82), 6)
	gl.box(Vector3(0.6, lo + 1.09, zc - 0.3), Vector3(0.04, 0.08, 0.04), C_GLASS)
	var gp := Vector3(1.25, lo, zc + 0.2)
	g.cyl(gp, gp + Vector3(0, 0.75, 0), 0.05, 0.05, fw, 6)
	g.cyl(gp + Vector3(0, 0.0, 0), gp + Vector3(0, 0.05, 0), 0.25, 0.25, fw, 8, true)
	g.ring(gp + Vector3(0, 1.0, 0), Vector3.RIGHT, Vector3.UP, 0.27, 0.018, C_BRASS, 14)
	g.ring(gp + Vector3(0, 1.0, 0), Vector3.RIGHT, Vector3.BACK, 0.27, 0.014, C_BRASS, 14)
	for band in 8:
		var a0 := -PI * 0.5 + PI * band / 8.0
		var a1 := -PI * 0.5 + PI * (band + 1) / 8.0
		var gc := Color(0.62, 0.55, 0.35) if band % 3 == 1 else Color(0.30, 0.45, 0.55)
		g.cyl(gp + Vector3(0, 1.0 + sin(a0) * 0.24, 0), gp + Vector3(0, 1.0 + sin(a1) * 0.24, 0), cos(a0) * 0.24, cos(a1) * 0.24, gc, 12, false, true)
	_chair(g, Vector3(0, lo, zc + 0.85), Vector3(0, 0, -1), fw.lightened(0.1))
	_obst(cx, 0, 0.0, zc, 0.85)
	_obst(cx, 0, 1.25, zc + 0.2, 0.3)
	# Giường có màn (mạn trái, sát đuôi) + rương cuối giường
	var zk := z1 - 0.8 - 1.35
	var hwk := minf(ShipLayout.cabin_half(p, zk - 1.0), ShipLayout.cabin_half(p, zk + 1.0)) + 0.3
	var bx := -(hwk - 0.55)
	g.box(Vector3(bx, lo + 0.25, zk), Vector3(1.0, 0.50, 2.0), fw)
	g.box(Vector3(bx, lo + 0.54, zk + 0.12), Vector3(0.94, 0.09, 1.6), Color(0.46, 0.12, 0.12))
	g.box(Vector3(bx, lo + 0.58, zk - 0.78), Vector3(0.70, 0.12, 0.34), Color(0.92, 0.90, 0.84))
	for px: float in [-0.46, 0.46]:
		for pz: float in [-0.96, 0.96]:
			g.box(Vector3(bx + px, lo + 0.95, zk + pz), Vector3(0.07, 1.9, 0.07), fw.darkened(0.1))
	g.box(Vector3(bx, lo + 1.92, zk), Vector3(1.04, 0.07, 2.04), fw.darkened(0.1))
	# Màn buộc gọn vào cọc phía chân (buông cả tấm thì che mất người nằm, leo lên giường phải xuyên qua).
	g.box(Vector3(bx + 0.47, lo + 1.45, zk + 0.84), Vector3(0.05, 0.9, 0.16), Color(0.55, 0.14, 0.12))
	g.box(Vector3(bx + 0.47, lo + 1.30, zk + 0.84), Vector3(0.08, 0.06, 0.20), C_BRASS)
	cx.out["cabin_bed"] = Vector3(bx, lo, zk)
	for oz2: float in [-0.6, 0.0, 0.6]:
		_obst(cx, 0, bx, zk + oz2, 0.5)
	kit.put("chest", Vector3(bx, lo, zk - 1.45), 0.0, 0.62)
	_obst(cx, 0, bx, zk - 1.45, 0.45)
	# Bàn viết (mạn phải, sát đuôi): sổ, lọ mực, đèn
	var zw := z1 - 0.8 - 1.2
	var wx := ShipLayout.cabin_half(p, zw) + 0.3 - 0.45
	g.box(Vector3(wx, lo + 0.76, zw), Vector3(0.75, 0.06, 1.3), trim)
	g.box(Vector3(wx + 0.05, lo + 0.37, zw), Vector3(0.6, 0.74, 1.2), fw)
	g.box(Vector3(wx - 0.05, lo + 0.80, zw + 0.2), Vector3(0.28, 0.03, 0.36), Color(0.35, 0.18, 0.12))
	g.box(Vector3(wx - 0.05, lo + 0.815, zw + 0.2), Vector3(0.26, 0.01, 0.30), Color(0.88, 0.84, 0.70))
	g.cyl(Vector3(wx, lo + 0.79, zw - 0.25), Vector3(wx, lo + 0.86, zw - 0.25), 0.04, 0.035, C_DARK, 6, true)
	_chair(g, Vector3(wx - 0.75, lo, zw), Vector3(1, 0, 0), fw.lightened(0.1))
	_obst(cx, 0, wx, zw, 0.55)
	# Tủ sách (mạn phải, giữa khoang) và tủ rượu (mạn trái)
	var zs := z0 + lc * 0.66
	for sx8: float in [1.0, -1.0]:
		var hx2 := ShipLayout.cabin_half(p, zs) + 0.3
		var cxp := (hx2 - 0.28) * sx8
		# Tủ rỗng: hậu, hai hông, nóc, đế; các ngăn để sách / chai.
		g.box(Vector3(cxp + 0.2 * sx8, lo + 0.9, zs), Vector3(0.04, 1.8, 1.3), fw.darkened(0.2))
		for ez: float in [-0.63, 0.63]:
			g.box(Vector3(cxp, lo + 0.9, zs + ez), Vector3(0.45, 1.8, 0.05), fw)
		g.box(Vector3(cxp, lo + 1.81, zs), Vector3(0.5, 0.06, 1.38), trim)
		g.box(Vector3(cxp, lo + 0.06, zs), Vector3(0.45, 0.12, 1.3), fw)
		for sh in 4:
			var shy := lo + 0.25 + sh * 0.45
			g.box(Vector3(cxp, shy - 0.02, zs), Vector3(0.42, 0.04, 1.24), fw.lightened(0.15))
			if sh == 3:
				continue
			if sx8 > 0.0:
				for bk in 7:
					var bc := Color.from_hsv(fmod(0.05 + bk * 0.13 + sh * 0.31, 1.0), 0.55, 0.42)
					var bh := 0.30 - 0.03 * (bk % 3)
					g.box(Vector3(cxp + 0.02 * sx8, shy + bh * 0.5, zs - 0.47 + bk * 0.155), Vector3(0.26, bh, 0.11), bc)
			else:
				for bt in 3:
					kit.put("bottle", Vector3(cxp, shy, zs - 0.4 + bt * 0.4), 0.0, 0.34)
		_obst(cx, 0, cxp, zs - 0.35, 0.35)
		_obst(cx, 0, cxp, zs + 0.35, 0.35)
	# Đèn lồng treo xà trần
	var lamps := maxi(2, int(round(lc / 6.0)))
	for k2 in lamps:
		var lz := z0 + lc * (k2 + 0.5) / lamps
		var lch: float = ceil_at.call(lz)
		_lantern(cx, Vector3(0.9 * (1.0 if k2 % 2 == 0 else -1.0), lch - 0.42, lz), lch, Color(1.0, 0.74, 0.45), 2.6)
	CabinDecor.cabin(cx, lo, z0, z1, ceil_at)


## AG5: việc dựng khoang chia thành từng bước (mỗi bước chạy trọn, không giữ biến nào giữa hai bước ngoài cx), để
## prepare() rải ra nhiều khung; dựng một mạch thì chạy hết theo đúng thứ tự này.
static func _hold_steps(cx: Dictionary) -> Array:
	var p: Dictionary = cx.p
	var rng := RandomNumberGenerator.new()
	rng.seed = int(float(p.L) * 100.0)
	var out: Array = []
	for i in range(1, int(p.n) + 1):
		out.append(_hold_level.bind(cx, i))
	out.append(_hold_walls.bind(cx))
	for r: Dictionary in ShipLayout.rooms(p):
		out.append(_hold_room.bind(cx, r, rng))
	out.append_array(HoldDecor.steps(cx))
	out.append(_hatch_light.bind(cx))
	return out


## Một tầng dưới boong: sàn, vách lót, sườn, xà trần, thang xuống tầng này.
static func _hold_level(cx: Dictionary, i: int) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.hold_det
	var n: int = p.n
	var stair_list: Array = ShipLayout.stairs(p)
	var lo := ShipLayout.level_y(p, i)
	var hi := _ceil_y(p, i)
	var lr := ShipLayout.level_range(p, i)
	var below: Dictionary = stair_list[i] if i < n else {}
	_planks(p, g, lo, lr.x, lr.y, below, C_FLOOR)
	if i == 1:
		# Trần phẳng dưới boong mũi và lầu lái (ở giữa tàu thì chính mặt boong là trần).
		var za := lr.x
		while za < lr.y - 0.1:
			var zb := minf(za + 1.0, lr.y)
			if deck_y(p, ShipLayout.t_of(p, (za + zb) * 0.5)) - float(p.F) > 0.18:
				_planks(p, g, float(p.F) - 0.06, za, zb, {}, C_INNER.darkened(0.2))
			za = zb
	# Vách lót cong theo thân, sườn tàu và xà trần
	var up: Dictionary = stair_list[i - 1]
	var cnt := maxi(6, int((lr.y - lr.x) / 1.15))
	var prev: Array = []
	for k in cnt + 1:
		var z := lerpf(lr.x, lr.y, k / float(cnt))
		var t := ShipLayout.t_of(p, z)
		var cur: Array = []
		for y: float in _lining_rows(p, t, lo, hi):
			cur.append(Vector3(_lining_x(p, t, y), y, z))
		var rows := cur.size() - 1
		if not prev.is_empty():
			for r in rows:
				var wc: Color = C_INNER.darkened(0.05 * (r % 4))
				for sx: float in [1.0, -1.0]:
					var m := Vector3(sx, 1, 1)
					g.quad((prev[r] as Vector3) * m, (cur[r] as Vector3) * m, (cur[r + 1] as Vector3) * m, (prev[r + 1] as Vector3) * m, wc)
		if k % 2 == 0:
			for sx: float in [1.0, -1.0]:
				for r in rows:
					var pa: Vector3 = (cur[r] as Vector3) * Vector3(sx, 1, 1) - Vector3(0.05 * sx, 0, 0)
					var pb: Vector3 = (cur[r + 1] as Vector3) * Vector3(sx, 1, 1) - Vector3(0.05 * sx, 0, 0)
					g.cyl(pa, pb, 0.07, 0.07, C_INNER.darkened(0.35), 4)
			var bw := _lining_x(p, t, hi) - 0.04
			var beam: Color = C_INNER.darkened(0.3)
			if z > minf(up.z_top, up.z_bot) - 0.1 and z < maxf(up.z_top, up.z_bot) + 0.1:
				# Xà dừng ở mép miệng thang.
				for seg: Array in [[-bw, float(up.x0)], [float(up.x1), bw]]:
					g.box(Vector3((seg[0] + seg[1]) * 0.5, hi - 0.09, z), Vector3(seg[1] - seg[0], 0.15, 0.16), beam)
			else:
				g.box(Vector3(0, hi - 0.09, z), Vector3(bw * 2.0, 0.15, 0.16), beam)
		prev = cur
	# Vách đầu và vách cuối tầng
	for z: float in [lr.x, lr.y]:
		var t := ShipLayout.t_of(p, z)
		var ys := _lining_rows(p, t, lo, hi)
		for r in ys.size() - 1:
			var x0 := _lining_x(p, t, ys[r])
			var x1 := _lining_x(p, t, ys[r + 1])
			g.quad(Vector3(-x0, ys[r], z), Vector3(x0, ys[r], z), Vector3(x1, ys[r + 1], z), Vector3(-x1, ys[r + 1], z), C_INNER.darkened(0.12))
	_hold_stair(cx, up)


static func _hold_walls(cx: Dictionary) -> void:
	for w: Dictionary in ShipLayout.walls(cx.p):
		_bulkhead(cx, w)
	Infirmary.build(cx)


## Đồ đạc và đèn của một khoang. rng dùng chung cho mọi khoang, nên các khoang phải dựng đúng thứ tự.
static func _hold_room(cx: Dictionary, r: Dictionary, rng: RandomNumberGenerator) -> void:
	var p: Dictionary = cx.p
	var n: int = p.n
	var i: int = r.level
	match str(r.kind):
		"ngu":
			_room_ngu(cx, i, r)
		"kho":
			if n == 1:
				_small_cage(cx, i, r)
			_room_kho(cx, i, r, rng)
		"thuoc_sung":
			_room_thuoc_sung(cx, i, r)
		"bep":
			_room_bep(cx, i, r)
		"giam":
			_room_giam(cx, i, r)
		"phao":
			_room_phao(cx, i, r)
		"cabin":
			if ShipLayout.sick_bay(p).is_empty():
				_room_cabin(cx, i, r)
			else:
				SickBay.build(cx)
				return     # khu này tự treo đèn
	# Đèn lồng: mỗi khoang ít nhất một ngọn, khoang dài thì cách nhau ~9 m.
	var length: float = float(r.z1) - float(r.z0)
	var lamps := maxi(1, int(round(length / 9.0)))
	var hi2 := _ceil_y(p, i)
	for k in lamps:
		var z: float = float(r.z0) + length * (k + 0.5) / lamps
		var ly := hi2 - 0.36
		var lx := ShipLayout.hold_half_width(p, z, i) * (0.66 if (k + i) % 2 == 0 else -0.66)
		_lantern(cx, Vector3(lx, ly, z), hi2, Color(1.0, 0.72, 0.42), 3.0)


## Ánh sáng trời lọt qua miệng thang để tầng 1 không tối om.
static func _hatch_light(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var hp := ShipLayout.hatch_pos(p)
	var hs := ShipLayout.hatch_size(p)
	var sky := OmniLight3D.new()
	sky.name = "HatchLight"
	sky.position = Vector3(hp.x, ShipLayout.level_y(p, 1) + 1.9, hp.z + hs.y * 0.5)
	sky.light_color = Color(0.75, 0.85, 1.0)
	sky.light_energy = 1.6
	sky.omni_range = 7.0
	sky.shadow_enabled = false
	sky.distance_fade_enabled = true
	sky.distance_fade_begin = 40.0
	sky.distance_fade_length = 15.0
	(cx.hold as Node3D).add_child(sky)

# =====================================================================
# Màu, lắp ráp
# =====================================================================

## Vỏ màu gỗ (nâu vàng) thì để ván trần quét dầu, màu khác là sơn.
static func _is_wood(c: Color) -> bool:
	return c.h > 0.035 and c.h < 0.135 and c.s > 0.22


## Màu của tàu theo loại, phe, nước / băng và kiểu sơn của người chơi (alpha luôn là 1; mã vật liệu gắn sau ở _tag).
static func colors(spec: Dictionary, faction: String) -> Dictionary:
	var hull: Color = spec["hull"]
	var stripe: Color = spec["stripe"]
	var sail: Color = spec["sail"]
	var flag := Color(0.72, 0.08, 0.08)
	var age := age_of(faction)
	var nat := faction.get_slice("@", 1) if faction.contains("@") else ""
	faction = faction.get_slice("@", 0)
	var deck := Color(0.56, 0.47, 0.34)
	var mast := Color(0.46, 0.33, 0.20)
	var inner := Color(0.44, 0.33, 0.21)
	var bottom := Color(0.40, 0.37, 0.31)
	var shabby := false
	if faction == "pirate":
		# Gỗ hắc ín nâu đen, boong thâm, vải buồm cáu.
		hull = Color(0.145, 0.108, 0.078)
		stripe = Color(0.34, 0.075, 0.06)
		sail = Color(0.40, 0.35, 0.28)
		flag = Color(0.03, 0.03, 0.03)
		deck = Color(0.35, 0.285, 0.205)
		mast = Color(0.27, 0.20, 0.135)
		inner = Color(0.23, 0.175, 0.12)
		bottom = Color(0.20, 0.175, 0.135)
		shabby = true
	elif faction == "merchant":
		hull = Color(0.34, 0.23, 0.135)
		stripe = Color(0.70, 0.63, 0.47)
		sail = Color(0.88, 0.83, 0.71)
		flag = Color(0.12, 0.30, 0.70)
		deck = Color(0.53, 0.44, 0.315)
		bottom = Color(0.33, 0.28, 0.21)
	elif faction == "navy":
		hull = Color(0.10, 0.14, 0.26)
		stripe = Color(0.84, 0.80, 0.68)
		sail = Color(0.95, 0.93, 0.86)
		flag = Color(0.93, 0.92, 0.88)
		deck = Color(0.65, 0.57, 0.43)
		mast = Color(0.55, 0.40, 0.235)
		inner = Color(0.40, 0.13, 0.085)
		bottom = Color(0.50, 0.47, 0.40)
	# Màu riêng của quốc gia / băng.
	var own := Nations.ship_colors(faction, nat)
	hull = own.get("hull", hull)
	stripe = own.get("stripe", stripe)
	sail = own.get("sail", sail)
	deck = own.get("deck", deck)
	mast = own.get("mast", mast)
	# Trang trí của người chơi (scripts/paint.gd).
	var sail2: Color = own.get("sail2", sail)
	var sail_n: float = own.get("sail_n", 0.0)
	if faction.begins_with("player"):
		var lk := Paint.look_of(faction)
		var ph: Dictionary = Paint.HULLS[lk.hull]
		var pst: Dictionary = Paint.STRIPES[lk.stripe]
		var psl: Dictionary = Paint.SAILS[lk.sail]
		hull = ph.get("c", hull)
		stripe = pst.get("c", stripe)
		sail = psl.get("c", sail)
		sail2 = psl.get("c2", sail)
		sail_n = float(psl.get("n", 0.0))
	# Ô cờ (dải sơn ngang tầm lỗ pháo): chỉ tàu nhiều pháo của nhà nước và người chơi.
	var chequer: bool = int(spec["guns"]) > 8 and not shabby
	var wood := _is_wood(hull)
	return {
		"hull": hull, "stripe": stripe, "sail": sail, "flag": flag, "sail2": sail2, "sail_n": sail_n,
		"hull_b": hull,
		"wale": hull.darkened(0.42) if wood else hull.lerp(Color(0.07, 0.06, 0.055), 0.55),
		"stern": hull.lightened(0.05),
		"bottom": bottom,
		"boot": stripe.darkened(0.3) if hull.v < 0.22 and not shabby else Color(0.075, 0.065, 0.06),
		"deck": deck, "mast": mast, "mast_low": mast.lerp(Color(0.80, 0.70, 0.50), 0.35) if faction == "navy" else mast,
		"yard": mast.darkened(0.45) if not shabby else mast.darkened(0.2),
		"cap": hull.darkened(0.45) if wood else Color(0.085, 0.075, 0.07),
		"trim": stripe, "gilt": stripe.darkened(0.35) if shabby else Color(0.74, 0.56, 0.22),
		"frame": stripe.lerp(Color(0.72, 0.66, 0.52), 0.5) if not shabby else mast.darkened(0.25),
		"inner": inner, "lid": hull, "carriage": Color(0.42, 0.13, 0.085) if faction == "navy" else mast.darkened(0.12),
		"wheel": Color(0.33, 0.185, 0.095), "chequer": chequer, "shabby": shabby, "age": age,
	}


## Gắn mã vật liệu vào màu (kênh alpha, xem shaders/detail.gdshader): mặt sơn, gỗ trần, gỗ cột, gỗ thếp.
static func _tag(col: Dictionary) -> void:
	var wood := _is_wood(col.hull)
	var skin := M_WOOD if wood else M_PAINT
	for k: String in ["hull", "hull_b", "stern", "lid", "wale"]:
		col[k] = mat_of(col[k], skin)
	for k: String in ["stripe", "trim", "frame"]:
		col[k] = mat_of(col[k], M_WOOD if _is_wood(col[k]) and bool(col.shabby) else M_PAINT)
	for k: String in ["bottom", "boot"]:
		col[k] = mat_of(col[k], M_PAINT)
	for k: String in ["cap", "deck", "wheel"]:
		col[k] = mat_of(col[k], M_WOOD)
	for k: String in ["mast", "yard"]:
		col[k] = mat_of(col[k], M_SPAR)
	col["mast_low"] = mat_of(col.mast_low, M_SPAR)
	for k: String in ["inner", "carriage"]:
		col[k] = mat_of(col[k], M_WOOD if _is_wood(col[k]) else M_PAINT)
	col["gilt"] = mat_of(col.gilt, M_WOOD if bool(col.shabby) else M_GILT)


## Bắt đầu dựng khuôn: {cx, out, steps, i}. steps = các bước chạy lần lượt (xem _run_job); mỗi bước xong thì nút nó
## tạo đã nằm dưới root / hold, nên bỏ dở lúc nào cũng dọn được (drop_job).
static func _begin_job(spec: Dictionary, faction: String) -> Dictionary:
	var p := profile(spec)
	var col := colors(spec, faction)
	_tag(col)
	var L: float = p.L
	var root := Node3D.new()
	root.name = "Visual"
	var hold := Node3D.new()
	hold.name = "Hold"
	var out := {
		"root": root, "muzzles_l": [], "muzzles_r": [], "sails": [], "profile": p,
		"hold": hold, "obstacles_deck": [], "hatch_ends": [], "hatch_back": [], "obstacles_hold": [], "bed": Vector3.ZERO, "seats": [], "cells": [],
		"yards": [], "door_defs": {}, "cabin_bed": Vector3.ZERO, "footprints": [], "chart_tables": [],
	}
	var cx := {
		"p": p, "col": col, "spec": spec, "faction": faction, "root": root, "out": out, "hold": hold,
		"det": Geo.new(), "gun": Geo.new(), "fine": Geo.new(), "glass": Geo.new(), "kit": Kit.new(), "rope": Ropes.new(),
		"hold_det": Geo.new(), "hold_glass": Geo.new(), "hold_kit": Kit.new(),
		"sc": clampf(L / 30.0, 0.72, 1.35),
		"mast_r": 0.12 + L * 0.006,
		"masts": ShipLayout.masts(p, int(spec["masts"])),
		"two_deck": int(spec["guns"]) > 8,
	}
	p["mast_z"] = (cx.masts as Array).map(func(m: Dictionary) -> float: return m.z)
	var steps: Array = [_build_hull.bind(root, p, col), _build_hull_trim.bind(cx), _build_bow.bind(cx), _build_stern.bind(cx),
		ShipRig.build.bind(cx), _build_guns.bind(cx), _build_deck.bind(cx)]
	if faction.begins_with("player"):
		steps.append(_build_stern_guns.bind(cx))
	else:
		out["stern_muzzles"] = []
	steps.append(_build_boats.bind(cx))
	steps.append(_build_lamps.bind(cx))
	steps.append_array(_hold_steps(cx))
	steps.append(_build_cabin.bind(cx))
	steps.append(ShipSpecial.build.bind(cx))
	steps.append_array(DeckClutter.steps(cx))
	steps.append(_finish_deck.bind(cx))
	steps.append(_finish_hold.bind(cx))
	steps.append(_ladder_mesh.bind(p, _ladder_key(spec)))
	return {"cx": cx, "out": out, "steps": steps, "i": 0}


## Đồ bày trên boong: từ xa mạn tàu che gần hết, thôi vẽ.
static func _near(root: Node3D, n: MeshInstance3D, reach: float) -> void:
	n.visibility_range_end = reach
	n.visibility_range_end_margin = 20.0
	root.add_child(n)


## Gộp mọi hình phần trên boong thành nút.
static func _finish_deck(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var root: Node3D = cx.root
	for k: Array in [[cx.kit, 0], [cx.hold_kit, 1]]:
		for f: Dictionary in (k[0] as Kit).foot:
			var lv: int = k[1]
			if lv > 0:
				lv = ShipLayout.deck_of(p, (f.lo as Vector3) + Vector3(0, 0.05, 0))
			_foot(cx, str(f.n), lv, f.lo, f.hi)

	root.add_child((cx.det as Geo).node("Detail", _detail_mat(cx.col.age)))
	root.add_child((cx.glass as Geo).node("Glass", _glass_mat(), false))
	# Bệ và dây hãm pháo boong trên (nòng ở "Barrels"): mạn tàu che, chừng 20–27 nghìn tam giác mỗi tàu nên xa thì thôi vẽ.
	if (cx.gun as Geo).v.size() > 0:
		_near(root, (cx.gun as Geo).node("Guns", _detail_mat(cx.col.age)), 180.0)
	if (cx.kit as Kit).v.size() > 0:
		_near(root, (cx.kit as Kit).node("Props"), 200.0)
	if (cx.fine as Geo).v.size() > 0:
		_near(root, (cx.fine as Geo).node("Fine", _detail_mat(cx.col.age)), 170.0)
	var ropes := (cx.rope as Ropes).node("Ropes")
	ropes.visibility_range_end = 420.0
	ropes.visibility_range_end_margin = 40.0
	ropes.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	root.add_child(ropes)


## Gộp mọi hình khoang dưới thành nút rồi gắn khoang vào tàu.
static func _finish_hold(cx: Dictionary) -> void:
	var hold: Node3D = cx.hold
	hold.add_child((cx.hold_det as Geo).node("HoldDetail", _detail_mat(cx.col.age), false))
	hold.add_child((cx.hold_glass as Geo).node("HoldGlass", _shader_mat("emissive", "res://shaders/emissive.gdshader"), false))
	if (cx.hold_kit as Kit).v.size() > 0:
		hold.add_child((cx.hold_kit as Kit).node("HoldProps", false))
	for hn in hold.get_children():
		if hn is GeometryInstance3D:
			(hn as GeometryInstance3D).visibility_range_end = 90.0
	(cx.root as Node3D).add_child(hold)


static func _own(n: Node, owner: Node) -> void:
	for ch in n.get_children():
		ch.owner = owner
		_own(ch, owner)


## Trả về { root, muzzles_l, muzzles_r, sails, helm, mast_top, mast_tops, profile } và thêm:
## hold (Node3D khoang dưới), tops (tâm sàn chòi quan sát), wheel_pos, flag,
## obstacles_deck ([{x, z, r}]), obstacles_hold ([{level, x, z, r}]) toạ độ cục bộ, bed (chỗ ngủ trong cabin).
static var _ladder_cache := {}


## Thang mạn: bậc gỗ đóng ngang theo đúng mặt vỏ, từ sát mặt nước lên tới lan can, mỗi bên mạn.
static func _ladder_mesh(p: Dictionary, key: String) -> ArrayMesh:
	if not _ladder_cache.has(key):
		var g := Geo.new()
		for t: float in ShipLayout.ladders(p):
			var top: float = deck_y(p, t) + float(p.bul)
			var y := maxf(-0.35, keel_y(p, t) + 0.2)
			while y < top - 0.05:
				for side: float in [-1.0, 1.0]:
					var a := Vector3(half_breadth(p, t - 0.01, y), y, z_at(p, t - 0.01, y))
					var b := Vector3(half_breadth(p, t + 0.01, y), y, z_at(p, t + 0.01, y))
					var tan := (b - a).normalized()
					var at := Vector3(side * (half_breadth(p, t, y) + 0.06), y, z_at(p, t, y))
					var yaw := Basis(Vector3.UP, side * atan2(tan.x, tan.z))
					g.box(at, Vector3(0.13, 0.075, 0.62), Color(0.27, 0.19, 0.115, M_WOOD), yaw)
					for dz: float in [-0.24, 0.24]:
						g.box(at + yaw * Vector3(0.0, 0.0, dz), Vector3(0.137, 0.02, 0.03), C_IRON, yaw)
				y += 0.3
		var m := g.mesh()
		m.surface_set_material(0, _detail_mat())
		_ladder_cache[key] = m
	return _ladder_cache[key]


static func _ladder_node(p: Dictionary, key: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Ladders"
	mi.mesh = _ladder_mesh(p, key)
	mi.visibility_range_end = 400.0
	return mi


static var _job := {}          # khuôn đang dựng dở bởi prepare()


static func _ladder_key(spec: Dictionary) -> String:
	return str(spec.get("id", "")) + str(spec.get("length", 0))


static func _key(spec: Dictionary, faction: String) -> String:
	return "%s|%s|%s" % [str(spec.get("id", "")), faction, str(spec.get("length", 0))]


## Chạy tiếp các bước còn lại của việc dựng khuôn cho tới khi hết ngân sách; true = đã xong mọi bước.
static func _run_job(job: Dictionary, budget_us: int) -> bool:
	var steps: Array = job["steps"]
	var t0 := Time.get_ticks_usec()
	while int(job["i"]) < steps.size():
		(steps[job["i"]] as Callable).call()
		job["i"] = int(job["i"]) + 1
		if Time.get_ticks_usec() - t0 >= budget_us:
			break
	return int(job["i"]) >= steps.size()


## Đóng khuôn đã dựng xong thành PackedScene, cất vào _templates.
static func _store_job(job: Dictionary, key: String) -> void:
	var built: Dictionary = job["out"]
	var troot: Node3D = built["root"]
	var names: Array = []
	for s: Dictionary in built["sails"]:
		names.append({"name": str((s["node"] as Node).name), "level": s["level"], "kind": s["kind"], "zm": s.get("zm", NAN), "at": (s["node"] as Node3D).position})
	built["sails"] = names
	built.erase("root")
	built.erase("hold")
	_own(troot, troot)
	var ps := PackedScene.new()
	ps.pack(troot)
	troot.free()
	built["scene"] = ps
	_templates[key] = built
	if not key.contains("|player"):
		_tpl_keys.append(key)
		while _tpl_keys.size() > TPL_KEEP:
			_templates.erase(_tpl_keys.pop_front())


## AG5: dựng dần khuôn tàu của máy (mỗi khung một lần gọi, tới khi trả true) để lúc build() chỉ còn chép khuôn ra.
## Một lúc chỉ giữ một khuôn dở: hỏi khuôn khác thì khuôn dở bị bỏ. Không dùng cho tàu người chơi (khuôn theo kiểu sơn).
static func prepare(spec: Dictionary, faction: String, budget_us := 4000) -> bool:
	var key := _key(spec, faction)
	if _templates.has(key):
		return true
	if str(_job.get("key", "")) != key:
		drop_job()
		_job = _begin_job(spec, faction)
		_job["key"] = key
	if not _job.has("done"):
		if _run_job(_job, budget_us):
			_job["done"] = true      # đóng khuôn ở khung sau
		return false
	var job := _job
	_job = {}
	_store_job(job, key)
	return true


## Bỏ khuôn đang dựng dở (thế giới bị gỡ, không cần tàu đó nữa): nút của nó chưa vào cảnh nên phải tự giải phóng.
static func drop_job() -> void:
	if _job.is_empty():
		return
	var out: Dictionary = _job["out"]
	_job = {}
	var hold: Node = out["hold"]
	if hold.get_parent() == null:
		hold.free()
	(out["root"] as Node).free()


static func build(spec: Dictionary, faction: String) -> Dictionary:
	# Tàu người chơi: phe kèm kiểu sơn đang dùng, để khuôn dựng tách riêng theo từng kiểu sơn.
	if faction == "player":
		faction = Paint.faction()
	var key := _key(spec, faction)
	if faction.begins_with("player~") and not _templates.has(key):
		_paint_keys.append(key)
		while _paint_keys.size() > PAINT_KEEP:
			_templates.erase(_paint_keys.pop_front())
	if not _templates.has(key):
		# Cần ngay: dựng một mạch (hoặc làm nốt khuôn prepare() đang dựng dở).
		var job := {}
		if str(_job.get("key", "")) == key:
			job = _job
			_job = {}
		else:
			job = _begin_job(spec, faction)
		_run_job(job, 1 << 60)
		_store_job(job, key)
	var tpl: Dictionary = _templates[key]
	if _tpl_keys.has(key):      # vừa dùng: xếp xuống cuối hàng bỏ
		_tpl_keys.erase(key)
		_tpl_keys.append(key)
	var root: Node3D = (tpl["scene"] as PackedScene).instantiate()
	var out: Dictionary = tpl.duplicate(true)
	out.erase("scene")
	out["root"] = root
	out["hold"] = root.get_node("Hold")
	out["flag"] = root.get_node_or_null("Flag")
	if out.has("profile"):
		root.add_child(_ladder_node(out["profile"], _ladder_key(spec)))
	out["wheel"] = root.get_node_or_null("Wheel")
	var sails: Array = []
	for s: Dictionary in tpl["sails"]:
		sails.append({"node": root.get_node(NodePath(str(s["name"]))), "level": s["level"], "kind": s["kind"], "f": 1.0, "zm": s["zm"], "at": s["at"]})
	out["sails"] = sails
	# Cánh cửa: id -> [[nút bản lề, chiều xoay mở]].
	var doors := {}
	for id: String in tpl["door_defs"]:
		var leaves: Array = []
		for d: Array in tpl["door_defs"][id]:
			var leaf: Array = [root.get_node(NodePath(str(d[0]))), float(d[1])]
			if d.size() > 2:
				leaf.append(d[2])   # trục xoay ("x" = nắp hầm lật lên); trước đây rơi mất nên nắp quay ngang
			leaves.append(leaf)
		doors[id] = leaves
	out["door_nodes"] = doors
	return out
