class_name NorthKit
extends RefCounted
## Đồ dựng cho trại du mục phương bắc (AH16, bộ tộc hư cấu Người Sao Bắc): lều da hình nón, lều vòm,
## giàn phơi, kho trên cọc, xe trượt, cọc khắc thú, đống củi / xương... Mọi hình dựng bằng code, tự thiết kế.
## `B` gom mọi khối của một cụm vào MỘT mesh, một vật liệu (màu và chất liệu nằm trong đỉnh), nên cả trại
## chỉ tốn vài lệnh vẽ. Vách lều là mesh riêng (shaders/north_hide.gdshader), có cache theo kiểu lều.

# Loại chất liệu (UV2.x trong shaders/north_prop.gdshader).
const PLAIN := 0
const WOOD := 1
const STONE := 2
const FUR := 3
const SNOW := 4
const BONE := 5
const FISH := 6
const EMBER := 7

const C_WOOD := Color(0.62, 0.50, 0.38)
const C_WOOD_D := Color(0.44, 0.34, 0.26)
const C_BARK := Color(0.33, 0.26, 0.21)
const C_CUT := Color(0.78, 0.63, 0.44)
const C_STONE := Color(0.52, 0.53, 0.56)
const C_SNOW := Color(0.83, 0.87, 0.93)
const C_BONE := Color(0.84, 0.80, 0.70)
const C_ROPE := Color(0.50, 0.41, 0.29)
const C_FUR_A := Color(0.46, 0.33, 0.22)
const C_FUR_B := Color(0.71, 0.64, 0.54)
const C_FUR_C := Color(0.29, 0.24, 0.21)
const C_FUR_W := Color(0.86, 0.84, 0.78)
const C_HIDE := Color(0.60, 0.46, 0.32)
const C_FISH := Color(0.62, 0.40, 0.28)
const C_MEAT := Color(0.40, 0.15, 0.11)
const C_IRON := Color(0.16, 0.16, 0.17)

const DOOR_HW := 0.64          # nửa bề ngang cửa lều (người chơi đội nón 1,8 m, thân 0,35 m)
const DOOR_H := 2.06           # chiều cao cửa

## Các kiểu lều. r: bán kính chân, h: đỉnh chóp (nón) / đỉnh vòm, n: số cọc.
const TENTS := {
	"non_to": {"cone": true, "r": 3.9, "h": 5.7, "n": 14},
	"non": {"cone": true, "r": 3.3, "h": 4.9, "n": 12},
	"non_nho": {"cone": true, "r": 2.8, "h": 4.4, "n": 11},
	"vom": {"cone": false, "r": 3.0, "h": 2.85, "n": 14},
	"vom_nho": {"cone": false, "r": 2.6, "h": 2.7, "n": 12},
}

static var _tent_cache := {}
static var _mat_prop: ShaderMaterial = null
static var _mat_hide := {}


static func prop_mat() -> ShaderMaterial:
	if _mat_prop == null:
		_mat_prop = ShaderMaterial.new()
		_mat_prop.shader = load("res://shaders/north_prop.gdshader")
		_mat_prop.set_shader_parameter("wood_tex", load("res://assets/polyhaven/hull_detail.jpg"))
		_mat_prop.set_shader_parameter("rock_tex", load("res://assets/polyhaven/rock_detail.jpg"))
	return _mat_prop


## "leu" = vách lều; "xuong" = vỏ thuyền da tẩm dầu.
static func hide_mat(kind: String) -> ShaderMaterial:
	if not _mat_hide.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/north_hide.gdshader")
		if kind == "xuong":
			m.set_shader_parameter("hide_a", Color(0.50, 0.37, 0.22))
			m.set_shader_parameter("hide_b", Color(0.62, 0.49, 0.31))
			m.set_shader_parameter("hide_c", Color(0.40, 0.30, 0.20))
			m.set_shader_parameter("panel", Vector2(0.95, 0.62))
			m.set_shader_parameter("gloss", 0.8)
		_mat_hide[kind] = m
	return _mat_hide[kind]


# ================= Bộ gom đỉnh =================

class B:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var xf := Transform3D.IDENTITY     # chỗ đặt cụm đang dựng
	var snow := 1.0                    # tuyết bám mặt trên (0 = trong nhà)
	var _c := Color.WHITE
	var _k := Vector2.ZERO
	var rng := RandomNumberGenerator.new()

	func ink(col: Color, kind := 0, s := -1.0) -> void:
		_c = col.srgb_to_linear()
		_c.a = snow if s < 0.0 else s
		_k = Vector2(kind, 0)

	## Đổi sắc nhẹ quanh màu gốc cho đồ vật không giống hệt nhau.
	func vary(col: Color, k := 0.10) -> Color:
		var f := 1.0 + rng.randf_range(-k, k)
		return Color(col.r * f, col.g * f * (1.0 + rng.randf_range(-k, k) * 0.2), col.b * f)

	func tri(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3, ua: Vector2, ub: Vector2, ud: Vector2) -> void:
		# Mặt trước của Godot là chiều kim đồng hồ: tích có hướng phải ngược pháp tuyến.
		var flip := (b - a).cross(d - a).dot(na + nb + nd) > 0.0
		var bs := xf.basis
		v.append(xf * a)
		v.append(xf * (d if flip else b))
		v.append(xf * (b if flip else d))
		n.append((bs * na).normalized())
		n.append((bs * (nd if flip else nb)).normalized())
		n.append((bs * (nb if flip else nd)).normalized())
		u.append(ua)
		u.append(ud if flip else ub)
		u.append(ub if flip else ud)
		for i in 3:
			c.append(_c)
			u2.append(_k)

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nn: Vector3, w := 1.0, h := 1.0) -> void:
		tri(a, b, d, nn, nn, nn, Vector2.ZERO, Vector2(w, 0), Vector2(w, h))
		tri(a, d, e, nn, nn, nn, Vector2.ZERO, Vector2(w, h), Vector2(0, h))

	## Hộp `size` đặt tại t (UV chạy theo cạnh dài).
	func box(size: Vector3, t: Transform3D) -> void:
		var h := size * 0.5
		for ax in 3:
			var p := (ax + 1) % 3
			var q := (ax + 2) % 3
			if size[p] < size[q]:
				var tmp := p
				p = q
				q = tmp
			for sg: float in [-1.0, 1.0]:
				var nn := Vector3.ZERO
				nn[ax] = sg
				var o := nn * h[ax]
				var pv := Vector3.ZERO
				pv[p] = h[p]
				var qv := Vector3.ZERO
				qv[q] = h[q]
				quad(t * (o - pv - qv), t * (o + pv - qv), t * (o + pv + qv), t * (o - pv + qv), (t.basis * nn).normalized(), size[p], size[q])

	func beam(a: Vector3, b: Vector3, w: float, h: float) -> void:
		var t := GeoKit.beam_xf(a, b)
		box(Vector3(w, h, a.distance_to(b)), t)

	## Ống cong qua các điểm; rad = bán kính ở từng điểm.
	func path(pts: PackedVector3Array, rad: PackedFloat32Array, seg := 6, caps := true) -> void:
		var m := pts.size()
		if m < 2:
			return
		var rings: Array[PackedVector3Array] = []
		var nrms: Array[PackedVector3Array] = []
		var lens := PackedFloat32Array([0.0])
		var x := Vector3.ZERO
		for i in m:
			var t := (pts[mini(i + 1, m - 1)] - pts[maxi(i - 1, 0)]).normalized()
			if i == 0:
				x = t.cross(Vector3.FORWARD)
				if x.length_squared() < 0.02:
					x = t.cross(Vector3.RIGHT)
			x = (x - t * x.dot(t)).normalized()
			var z := x.cross(t)
			var r := PackedVector3Array()
			var nr := PackedVector3Array()
			for k in seg:
				var a := TAU * k / seg
				var d := x * cos(a) + z * sin(a)
				r.append(pts[i] + d * rad[i])
				nr.append(d)
			rings.append(r)
			nrms.append(nr)
			if i > 0:
				lens.append(lens[i - 1] + pts[i].distance_to(pts[i - 1]))
		for i in m - 1:
			for k in seg:
				var k1 := (k + 1) % seg
				var va := rad[i] * TAU * k / seg
				var vb := rad[i] * TAU * (k + 1) / seg
				var ua := Vector2(lens[i], va)
				var ub := Vector2(lens[i], vb)
				var uc := Vector2(lens[i + 1], vb)
				var ud := Vector2(lens[i + 1], va)
				tri(rings[i][k], rings[i][k1], rings[i + 1][k1], nrms[i][k], nrms[i][k1], nrms[i + 1][k1], ua, ub, uc)
				tri(rings[i][k], rings[i + 1][k1], rings[i + 1][k], nrms[i][k], nrms[i + 1][k1], nrms[i + 1][k], ua, uc, ud)
		if caps:
			for e in 2:
				var i := 0 if e == 0 else m - 1
				if rad[i] < 0.004:
					continue
				var t := (pts[0] - pts[1]) if e == 0 else (pts[m - 1] - pts[m - 2])
				t = t.normalized()
				for k in seg:
					var k1 := (k + 1) % seg
					tri(pts[i], rings[i][k], rings[i][k1], t, t, t, Vector2.ZERO, Vector2(0.02, 0.05), Vector2(0.05, 0.02))

	func tube(a: Vector3, b: Vector3, r0: float, r1: float, seg := 6, caps := true) -> void:
		path(PackedVector3Array([a, b]), PackedFloat32Array([r0, r1]), seg, caps)

	## Khối tròn méo (đá, đống tuyết, bọc da). bs = trục, r = bán kính ba trục, jit = độ sần.
	func blob(at: Vector3, r: Vector3, bs := Basis.IDENTITY, seg := 8, rings := 5, jit := 0.0, floor_y := -INF) -> void:
		var g: Array[PackedVector3Array] = []
		for i in rings + 1:
			var th := -PI * 0.5 + PI * i / rings
			var row := PackedVector3Array()
			for k in seg:
				var a := TAU * k / seg
				var d := Vector3(cos(th) * cos(a), sin(th), cos(th) * sin(a))
				var f := 1.0
				if jit > 0.0:
					f += rng.randf_range(-jit, jit)
				if i == 0 or i == rings:
					f = 1.0
				var p := at + bs * (d * r * f)
				p.y = maxf(p.y, floor_y)
				row.append(p)
			g.append(row)
		_grid(g, true)

	## Lưới điểm thành mặt mượt; wrap = khép vòng theo cột.
	func _grid(g: Array[PackedVector3Array], wrap: bool, out := Vector3.ZERO) -> void:
		var rows := g.size()
		var cols := g[0].size()
		var nn: Array[PackedVector3Array] = []
		var mid := Vector3.ZERO
		if wrap:
			for r in g:
				for p in r:
					mid += p
			mid /= rows * cols
		for i in rows:
			var nr := PackedVector3Array()
			for k in cols:
				var k0 := (k - 1 + cols) % cols if wrap else maxi(k - 1, 0)
				var k1 := (k + 1) % cols if wrap else mini(k + 1, cols - 1)
				var du := g[i][k1] - g[i][k0]
				var dv := g[mini(i + 1, rows - 1)][k] - g[maxi(i - 1, 0)][k]
				var q := du.cross(dv)
				if q.length_squared() < 1e-10:
					q = g[i][k] - mid if wrap else out
				if wrap:
					if q.dot(g[i][k] - mid) < 0.0:
						q = -q
				elif q.dot(out) < 0.0:
					q = -q
				nr.append(q.normalized() if q.length_squared() > 1e-12 else Vector3.UP)
			nn.append(nr)
		var vv := 0.0
		for i in rows - 1:
			var uu := 0.0
			var dv2 := g[i][0].distance_to(g[i + 1][0])
			for k in cols if wrap else cols - 1:
				var k1 := (k + 1) % cols
				var du2 := g[i][k].distance_to(g[i][k1])
				var ua := Vector2(uu, vv)
				var ub := Vector2(uu + du2, vv)
				var uc := Vector2(uu + du2, vv + dv2)
				var ud := Vector2(uu, vv + dv2)
				tri(g[i][k], g[i][k1], g[i + 1][k1], nn[i][k], nn[i][k1], nn[i + 1][k1], ua, ub, uc)
				tri(g[i][k], g[i + 1][k1], g[i + 1][k], nn[i][k], nn[i + 1][k1], nn[i + 1][k], ua, uc, ud)
				uu += du2
			vv += dv2

	func sheet(g: Array[PackedVector3Array], out: Vector3) -> void:
		_grid(g, false, out)

	func build(out: ArrayMesh, mat: Material) -> ArrayMesh:
		if v.is_empty():
			return out
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = u
		arr[Mesh.ARRAY_TEX_UV2] = u2
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, mat)
		return out


# ================= Lều =================

## Bán kính vách ở độ cao y.
static func wall_r(kind: String, y: float) -> float:
	var t: Dictionary = TENTS[kind]
	var r := float(t["r"])
	var h := float(t["h"])
	if bool(t["cone"]):
		return r * maxf(0.0, 1.0 - y / h)
	return r * pow(maxf(0.0, 1.0 - pow(clampf(y / h, 0.0, 1.0), 2.5)), 0.4)


## Chiều cao trần ở khoảng cách d từ tâm lều.
static func ceil_y(kind: String, d: float) -> float:
	var t: Dictionary = TENTS[kind]
	var r := float(t["r"])
	var h := float(t["h"])
	if bool(t["cone"]):
		return h * maxf(0.0, 1.0 - d / r)
	return h * pow(maxf(0.0, 1.0 - pow(clampf(d / r, 0.0, 1.0), 2.5)), 0.4)


## Nửa góc khoảng cửa giữa hai cọc cửa.
static func door_half(kind: String) -> float:
	return asin(minf(0.95, (DOOR_HW + 0.07) / wall_r(kind, DOOR_H))) + deg_to_rad(2.5)


## Góc các cọc khung (cửa ở +Z, góc 0 = +Z, tăng về +X).
static func rib_angles(kind: String) -> PackedFloat32Array:
	var n := int(TENTS[kind]["n"])
	var a := door_half(kind)
	var out := PackedFloat32Array()
	for i in n:
		out.append(a + (TAU - 2.0 * a) * i / (n - 1))
	return out


static func _dir(a: float) -> Vector3:
	return Vector3(sin(a), 0, cos(a))


## Mesh vách + khung + nệm tuyết và đá chân lều. Trả về {"mesh": ArrayMesh, "hole": độ cao lỗ khói}.
## Gốc toạ độ ở tâm nền, cửa quay về +Z.
static func tent(kind: String, parts: Array = []) -> Dictionary:
	if _tent_cache.has(kind):
		return _tent_cache[kind]
	if parts.is_empty():
		parts = tent_parts(kind)
	var mesh := ArrayMesh.new()
	(parts[0] as B).build(mesh, hide_mat("leu"))
	(parts[1] as B).build(mesh, prop_mat())
	var out := {"mesh": mesh, "hole": parts[2], "tris": ((parts[0] as B).v.size() + (parts[1] as B).v.size()) / 3}
	_tent_cache[kind] = out
	return out


static func has_tent(kind: String) -> bool:
	return _tent_cache.has(kind)


## Phần tính đỉnh của lều (chạy được ở luồng phụ) -> [B da, B gỗ, độ cao lỗ khói].
static func tent_parts(kind: String) -> Array:
	var t: Dictionary = TENTS[kind]
	var cone := bool(t["cone"])
	var h := float(t["h"])
	var r0 := float(t["r"])
	var ribs := rib_angles(kind)
	var nrib := ribs.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var top := h * 0.875 if cone else h * 0.985      # mép da trên cùng: lỗ thoát khói
	var hb := B.new()      # da
	var pb := B.new()      # gỗ, dây, đá, tuyết
	hb.rng.seed = hash(kind) + 1
	pb.rng.seed = hash(kind) + 2
	# ---- Vách da ----
	var rows := 15
	var hole_r := wall_r(kind, top) if cone else 0.34
	# Hồ sơ vách: danh sách [bán kính, độ cao] từ chân lên lỗ khói, chia đều theo chiều dài.
	var prof := _profile(kind, top, hole_r, rows)
	var circ := TAU * r0
	var panels := roundf(circ / 1.25)
	var per := panels * 1.25 / TAU      # mét UV trên một radian (khép vòng tròn trịa)
	for i in nrib:
		var a0 := ribs[i]
		var a1 := ribs[(i + 1) % nrib]
		var gate := i == nrib - 1
		if gate:
			a1 += TAU
		_skin(hb, kind, prof, a0, a1, gate, panels, per, h, cone)
	# Vạt da cửa: vén sang trái, buộc vào vách, rũ nếp.
	_flap(pb, kind)
	# ---- Khung cọc ----
	pb.snow = 0.0
	for i in nrib:
		var a := ribs[i] + rng.randf_range(-0.02, 0.02)
		var d := _dir(a)
		pb.ink(pb.vary(C_WOOD_D if i % 3 == 0 else C_WOOD, 0.14), WOOD)
		if cone:
			# Cọc chạy sát mặt trong da, bắt chéo nhau ở chóp rồi thò lên trời.
			var foot := d * (r0 - 0.10) + Vector3(0, -0.12, 0)
			var side := Vector3(d.z, 0, -d.x)
			var apex := Vector3(0, h * 0.965, 0) + side * 0.10 - d * 0.02
			var dirp := (apex - foot).normalized()
			var ext := rng.randf_range(0.55, 1.15)
			var kink := foot.lerp(apex, 0.5) + side * rng.randf_range(-0.03, 0.03) - d * 0.01
			pb.path(PackedVector3Array([foot, kink, apex, apex + dirp * ext]), PackedFloat32Array([0.052, 0.045, 0.036, 0.022]), 6)
		else:
			var pts := PackedVector3Array()
			var rad := PackedFloat32Array()
			for q: Array in prof:
				var rr := float(q[0]) - 0.055
				pts.append(d * maxf(rr, 0.05) + Vector3(0, float(q[1]) - (0.05 if float(q[1]) > 0.5 else 0.12), 0))
				rad.append(0.034)
			# Thò đầu cọc ra khỏi lỗ khói.
			pts.append(-d * 0.18 + Vector3(0, h + 0.10, 0))
			pts.append(-d * 0.42 + Vector3(0, h + rng.randf_range(0.18, 0.30), 0))
			rad.append(0.03)
			rad.append(0.018)
			pb.path(pts, rad, 5)
	# Đai ngang buộc cọc bên trong + dây quấn chóp.
	var belts := [2.35] if cone else [1.05, 1.95]
	for y: float in belts:
		var rr := wall_r(kind, y) - 0.12
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		var a0 := ribs[0] if y < DOOR_H else ribs[0] - 2.0 * door_half(kind)
		var a1 := ribs[nrib - 1]
		var m := 22
		for k in m + 1:
			var a := lerpf(a0, a1, float(k) / m)
			pts.append(_dir(a) * rr + Vector3(0, y + sin(k * 1.7) * 0.015, 0))
			rad.append(0.02)
		pb.ink(C_WOOD, WOOD)
		pb.path(pts, rad, 5)
	pb.ink(C_ROPE)
	if cone:
		for k in 4:
			_ring(pb, 0.17 + 0.012 * (k % 2), h * 0.965 - 0.06 + k * 0.035, 0.017, 10)
	# Hai trụ cửa + xà cửa, buộc dây.
	for sg: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for k in 5:
			var y := (DOOR_H + 0.10) * k / 4.0 - (0.12 if k == 0 else 0.0)
			pts.append(_door_pt(kind, sg * (DOOR_HW + 0.035), y, 0.02))
		pb.ink(C_WOOD, WOOD)
		pb.path(pts, PackedFloat32Array([0.05, 0.047, 0.044, 0.042, 0.038]), 6)
	pb.ink(C_WOOD_D, WOOD)
	var lz := _door_pt(kind, 0.0, DOOR_H + 0.03, 0.055).z       # xà nằm hẳn ngoài da
	pb.tube(Vector3(-DOOR_HW - 0.24, DOOR_H + 0.03, lz), Vector3(DOOR_HW + 0.24, DOOR_H + 0.05, lz), 0.042, 0.036, 6)
	pb.ink(C_ROPE)
	for sg: float in [-1.0, 1.0]:
		var q := _door_pt(kind, sg * (DOOR_HW + 0.035), DOOR_H + 0.03, 0.0)
		for k in 3:
			var x := q.x + (k - 1) * 0.03
			pb.path(PackedVector3Array([Vector3(x, q.y - 0.055, q.z - 0.02), Vector3(x, q.y - 0.045, lz + 0.035), Vector3(x, q.y + 0.05, lz + 0.035), Vector3(x, q.y + 0.06, q.z - 0.02)]), PackedFloat32Array([0.011, 0.011, 0.011, 0.011]), 4, false)
	if lz < 0.0:
		push_warning("NorthKit: xà cửa sai chỗ")  # no-tr
	# Dây chằng ngoài: lều vòm có lưới dây neo đá; lều nón có hai vòng dây ghì.
	pb.snow = 1.0
	pb.ink(C_ROPE)
	if cone:
		for y: float in [h * 0.36, h * 0.62]:
			if y > DOOR_H + 0.1:
				_wall_rope(pb, kind, y, -PI, PI, 84)
			else:
				_wall_rope(pb, kind, y, ribs[0], ribs[nrib - 1], 84)
	else:
		for i in range(1, nrib - 1, 2):
			var a := (ribs[i] + ribs[i + 1]) * 0.5
			var pts := PackedVector3Array()
			var rad := PackedFloat32Array()
			for q: Array in prof:
				pts.append(_dir(a) * (float(q[0]) + 0.03) + Vector3(0, float(q[1]) + 0.02, 0))
				rad.append(0.011)
			pb.path(pts, rad, 4, false)
		_wall_rope(pb, kind, 1.35, ribs[0], ribs[nrib - 1], 84)
	# ---- Chân lều: đá chèn và gờ tuyết, chừa cửa ----
	var ad := door_half(kind) * 0.86
	_berm(pb, kind, r0, ad, rng)
	# Riềm da gập vào trong nền: gió và tuyết không lùa qua chân vách.
	pb.ink(C_FUR_B.darkened(0.45), FUR, 0.0)
	var cuff: Array[PackedVector3Array] = []
	for q: Array in [[0.16, -0.015], [0.05, -0.03], [0.036, -0.16], [0.030, -0.30]]:
		var row := PackedVector3Array()
		for k in 49:
			var a := lerpf(ad, TAU - ad, float(k) / 48.0)
			row.append(_dir(a) * (wall_r(kind, maxf(0.05, float(q[0]))) + float(q[1]) - 0.02 * sin(a * 11.0) * float(q[1] < -0.1)) + Vector3(0, q[0], 0))
		cuff.append(row)
	pb.sheet(cuff, Vector3.UP)
	var m2 := int(circ / 0.62)
	for k in m2:
		var a := lerpf(ad + 0.07, TAU - ad - 0.07, (k + rng.randf_range(0.2, 0.8)) / m2)
		var s := rng.randf_range(0.13, 0.25)
		pb.ink(pb.vary(C_STONE, 0.18), STONE)
		pb.blob(_dir(a) * (r0 + 0.10 + s * 1.15 + rng.randf_range(0.0, 0.06)) + Vector3(0, 0.13 + s * 0.25, 0), Vector3(s * 1.2, s * 0.72, s), Basis(Vector3.UP, rng.randf() * TAU), 7, 4, 0.14)
	# Nền trong lều: cành khô và da trải, che lớp tuyết.
	pb.snow = 0.0
	_floor(pb, r0, rng)
	return [hb, pb, top]


static func _profile(kind: String, top: float, hole_r: float, rows: int) -> Array:
	var cone := bool(TENTS[kind]["cone"])
	var raw: Array = []
	var m := 60
	for i in m + 1:
		var y := top * i / m
		if not cone:
			# Vòm: đi theo góc để phần nóc không bị thưa điểm.
			y = top * sin(PI * 0.5 * i / m)
		var r := maxf(wall_r(kind, y), hole_r)
		raw.append(Vector2(r, y))
		if not cone and wall_r(kind, y) <= hole_r:
			break
	var total := 0.0
	for i in raw.size() - 1:
		total += (raw[i + 1] as Vector2).distance_to(raw[i])
	var out: Array = [[(raw[0] as Vector2).x, 0.0]]
	var acc := 0.0
	var want := total / rows
	for i in raw.size() - 1:
		var p: Vector2 = raw[i]
		var q: Vector2 = raw[i + 1]
		var d := p.distance_to(q)
		while acc + d >= want and out.size() < rows:
			var f := (want - acc) / d
			var x := p.lerp(q, f)
			out.append([x.x, x.y])
			p = x
			d = p.distance_to(q)
			acc = 0.0
		acc += d
	var e: Vector2 = raw[raw.size() - 1]
	out.append([e.x, e.y])
	return out


## Điểm trên mặt vách ở độ cao y, lệch ngang x so với trục cửa.
static func _door_pt(kind: String, x: float, y: float, lift := 0.0) -> Vector3:
	var r := wall_r(kind, maxf(y, 0.0)) + lift
	return Vector3(x, y, sqrt(maxf(0.0001, r * r - x * x)))


## Da căng giữa hai cọc: võng vào giữa, nhăn nhẹ. gate = khoảng cửa (chừa lỗ cửa).
static func _skin(hb: B, kind: String, prof: Array, a0: float, a1: float, gate: bool, panels: float, per: float, h: float, cone: bool) -> void:
	var cols := 6 if gate else 4
	var amid := (a0 + a1) * 0.5
	var pt := func(a: float, r: float, y: float, k: float) -> Vector3:
		# k 0..1 ngang khoảng cọc: 0 và 1 tì lên cọc (gồ ra), giữa võng.
		var bump := sin(PI * k)
		var fold := sin(a * 23.0 + y * 1.3) * 0.012 * (1.0 - y / h)
		var foot := 0.10 * pow(maxf(0.0, 1.0 - y / 0.45), 2.0)      # mép dưới xoè ra nằm trên tuyết
		var rr := r - bump * (0.055 if cone else 0.03) * (0.4 + 0.6 * minf(1.0, r)) + fold + foot
		return _dir(a) * rr + Vector3(0, y, 0)
	var shade := func(r: float, y: float, k: float) -> Color:
		var soot := pow(clampf((y / h - 0.60) / 0.36, 0.0, 1.0), 1.6) * (0.85 if cone else 0.6)
		var sn := clampf(1.0 - y / 0.75, 0.0, 1.0) * 0.8
		if not cone:
			sn = maxf(sn, clampf((y / h - 0.80) * 3.0, 0.0, 0.62))
		return Color(soot, sn, pow(absf(k - 0.5) * 2.0, 6.0), 1.0)
	var emit := func(g: Array) -> void:
		_hide_grid(hb, g, panels)
	if not gate:
		var g: Array = []
		for q: Array in prof:
			var row: Array = []
			for j in cols + 1:
				var k := float(j) / cols
				var a := lerpf(a0, a1, k)
				row.append([pt.call(a, q[0], q[1], k), Vector2(a * per, _arc_len(prof, q)), shade.call(q[0], q[1], k), float(q[1]) / h])
			g.append(row)
		emit.call(g)
		return
	# Khoảng cửa: hai mép bên từ chân tới xà, rồi phần trên xà.
	for sg: float in [-1.0, 1.0]:
		var g: Array = []
		for i in 9:
			var y := DOOR_H * i / 8.0
			var r := wall_r(kind, y)
			var ae := amid + sg * asin(minf(0.98, DOOR_HW / r))
			var ar := a0 if sg < 0.0 else a1
			var row: Array = []
			for j in 3:
				var a := lerpf(ar, ae, j / 2.0)
				row.append([pt.call(a, r, y, 0.0), Vector2(a * per, y * 1.15), shade.call(r, y, 0.0), y / h])
			g.append(row)
		emit.call(g)
	var g2: Array = []
	var ys: Array = [[wall_r(kind, DOOR_H), DOOR_H]]
	for q: Array in prof:
		if float(q[1]) > DOOR_H + 0.08:
			ys.append(q)
	for q: Array in ys:
		var row: Array = []
		for j in cols + 1:
			var k := float(j) / cols
			var a := lerpf(a0, a1, k)
			row.append([pt.call(a, q[0], q[1], k * 0.0), Vector2(a * per, _arc_len(prof, q)), shade.call(q[0], q[1], k), float(q[1]) / h])
		g2.append(row)
	emit.call(g2)


static func _arc_len(prof: Array, q: Array) -> float:
	var s := 0.0
	var last := Vector2(prof[0][0], prof[0][1])
	for e: Array in prof:
		var p := Vector2(e[0], e[1])
		if p.y > float(q[1]) + 0.001:
			break
		s += p.distance_to(last)
		last = p
	return s + last.distance_to(Vector2(q[0], q[1]))


## Lưới da: mỗi điểm [vị trí, uv, màu, cao 0..1]. Pháp tuyến mượt, quay ra ngoài trục lều.
static func _hide_grid(hb: B, g: Array, panels: float) -> void:
	var rows := g.size()
	var cols: int = (g[0] as Array).size()
	var nn: Array = []
	for i in rows:
		var nr := PackedVector3Array()
		for j in cols:
			var du: Vector3 = (g[i][mini(j + 1, cols - 1)][0] as Vector3) - (g[i][maxi(j - 1, 0)][0] as Vector3)
			var dv: Vector3 = (g[mini(i + 1, rows - 1)][j][0] as Vector3) - (g[maxi(i - 1, 0)][j][0] as Vector3)
			var q := du.cross(dv)
			var p: Vector3 = g[i][j][0]
			if q.dot(Vector3(p.x, 0.35, p.z)) < 0.0:
				q = -q
			nr.append(q.normalized())
		nn.append(nr)
	for i in rows - 1:
		for j in cols - 1:
			for tr: Array in [[[i, j], [i, j + 1], [i + 1, j + 1]], [[i, j], [i + 1, j + 1], [i + 1, j]]]:
				var a: Array = g[tr[0][0]][tr[0][1]]
				var b: Array = g[tr[1][0]][tr[1][1]]
				var d: Array = g[tr[2][0]][tr[2][1]]
				var na: Vector3 = nn[tr[0][0]][tr[0][1]]
				var nb: Vector3 = nn[tr[1][0]][tr[1][1]]
				var nd: Vector3 = nn[tr[2][0]][tr[2][1]]
				var flip := ((b[0] as Vector3) - (a[0] as Vector3)).cross((d[0] as Vector3) - (a[0] as Vector3)).dot(na + nb + nd) > 0.0
				var order := [[a, na], [d, nd], [b, nb]] if flip else [[a, na], [b, nb], [d, nd]]
				for e: Array in order:
					hb.v.append(hb.xf * (e[0][0] as Vector3))
					hb.n.append((hb.xf.basis * (e[1] as Vector3)).normalized())
					hb.u.append(e[0][1])
					hb.c.append(e[0][2])
					hb.u2.append(Vector2(panels, e[0][3]))


## Vạt cửa vén ngược ra sau, buộc vào vách bên trái cửa: lộ mặt lông bên trong.
static func _flap(b: B, kind: String) -> void:
	var g: Array[PackedVector3Array] = []
	for i in 11:
		var y := 0.20 + (DOOR_H - 0.14) * i / 10.0
		var r := wall_r(kind, y)
		var ae := -asin(minf(0.98, (DOOR_HW + 0.06) / r))
		# Dưới xoè rộng, giữa túm lại chỗ buộc dây.
		var f := float(i) / 10.0
		var w := lerpf(0.78, 0.40, pow(f, 0.8)) - 0.30 * exp(-pow((f - 0.60) * 6.0, 2.0))
		var row := PackedVector3Array()
		for j in 10:
			var k := float(j) / 9.0
			var a := ae - k * w / r
			var fold := (0.5 + 0.5 * sin(k * 17.0 + f * 1.2)) * lerpf(0.085, 0.045, f)
			row.append(_dir(a) * (r + 0.05 + fold) + Vector3(0, y - k * 0.06, 0))
		g.append(row)
	b.ink(C_FUR_B, FUR, 0.0)
	b.sheet(g, _dir(-asin(minf(0.98, (DOOR_HW + 0.4) / wall_r(kind, 1.0)))))
	var ty := 0.20 + (DOOR_H - 0.14) * 0.60
	var tw := wall_r(kind, ty)
	var ta := -asin(minf(0.98, (DOOR_HW + 0.06) / tw))
	b.ink(C_ROPE)
	for q in 2:
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		for k in 7:
			var a := ta + 0.03 - (0.36 / tw) * k / 6.0
			pts.append(_dir(a) * (tw + 0.02 + 0.115 * sin(PI * k / 6.0)) + Vector3(0, ty - 0.02 + q * 0.03, 0))
			rr.append(0.011)
		b.path(pts, rr, 4, false)


static func _ring(b: B, r: float, y: float, rad: float, seg: int, at := Vector3.ZERO) -> void:
	var pts := PackedVector3Array()
	var rr := PackedFloat32Array()
	for k in seg + 1:
		pts.append(at + _dir(TAU * k / seg) * r + Vector3(0, y, 0))
		rr.append(rad)
	b.path(pts, rr, 4, false)


static func _wall_rope(b: B, kind: String, y: float, a0: float, a1: float, m: int) -> void:
	var pts := PackedVector3Array()
	var rr := PackedFloat32Array()
	for k in m + 1:
		var a := lerpf(a0, a1, float(k) / m)
		pts.append(_dir(a) * (wall_r(kind, y) + 0.020) + Vector3(0, y + sin(a * 9.0) * 0.02, 0))
		rr.append(0.012)
	b.path(pts, rr, 4, false)


## Gờ tuyết ôm chân lều.
static func _berm(b: B, kind: String, r0: float, ad: float, rng: RandomNumberGenerator) -> void:
	var m := 36
	var prev := PackedVector3Array()
	b.ink(C_SNOW, SNOW, 0.0)
	var ph := rng.randf() * TAU
	for k in m + 1:
		var f := float(k) / m
		var a := lerpf(ad, TAU - ad, f)
		var fade := minf(1.0, minf(f, 1.0 - f) * 16.0)
		var hh := (0.17 + 0.09 * sin(a * 3.0 + ph) + 0.06 * sin(a * 7.0 + ph * 2.0)) * fade + 0.01
		var w := 0.50 + 0.18 * sin(a * 4.0 + ph * 1.7)
		var d := _dir(a)
		var ring := PackedVector3Array([
			d * (wall_r(kind, hh * 0.92) + 0.10 * pow(maxf(0.0, 1.0 - hh * 0.92 / 0.45), 2.0) + 0.02) + Vector3(0, hh * 0.92, 0),
			d * (r0 + 0.10 + 0.12 * w) + Vector3(0, hh, 0),
			d * (r0 + 0.45 * w) + Vector3(0, hh * 0.66, 0),
			d * (r0 + 0.80 * w) + Vector3(0, hh * 0.24, 0),
			d * (r0 + 1.25 * w) + Vector3(0, -0.06, 0)])
		if k > 0:
			for j in 4:
				var up := Vector3.UP
				var n0 := (up * 0.8 + d * (0.1 + j * 0.22)).normalized()
				var n1 := (up * 0.8 + d * (0.1 + (j + 1) * 0.22)).normalized()
				b.tri(prev[j], prev[j + 1], ring[j + 1], n0, n1, n1, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
				b.tri(prev[j], ring[j + 1], ring[j], n0, n1, n0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
		prev = ring


static func _floor(b: B, r0: float, rng: RandomNumberGenerator) -> void:
	b.ink(Color(0.30, 0.25, 0.18), PLAIN)
	var m := 20
	for k in m:
		var a0 := TAU * k / m
		var a1 := TAU * (k + 1) / m
		b.tri(Vector3(0, 0.03, 0), _dir(a0) * (r0 + 0.07) + Vector3(0, 0.02, 0), _dir(a1) * (r0 + 0.07) + Vector3(0, 0.02, 0), Vector3.UP, Vector3.UP, Vector3.UP, Vector2.ZERO, Vector2(a0 * 3.0, r0), Vector2(a1 * 3.0, r0))
	for k in 46:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.7, r0 - 0.5)
		var p := _dir(a) * d + Vector3(0, 0.035, 0)
		var q := _dir(rng.randf() * TAU) * rng.randf_range(0.18, 0.42)
		b.ink(b.vary(Color(0.42, 0.36, 0.22), 0.25), PLAIN)
		b.tube(p - q, p + q, 0.010, 0.004, 3, false)


# ================= Đồ trong lều =================

## Đồ trong một lều, đặt theo b.xf (tâm nền, cửa +Z). Trả về:
## beds: [Transform3D cục bộ chỗ nằm (đầu về -Z)], solids: [[Vector2, bán kính]] (cục bộ), seats: [[Vector3, hướng nhìn]].
static func furnish(b: B, kind: String, rng: RandomNumberGenerator, beds: int) -> Dictionary:
	var r := float(TENTS[kind]["r"])
	var out := {"beds": [], "solids": [], "seats": []}
	var base := b.xf
	b.snow = 0.0
	# Bếp giữa: vòng đá, tro, than hồng, củi.
	_hearth(b, 0.46, rng)
	(out["solids"] as Array).append([Vector2.ZERO, 0.62])
	# Chỗ nằm dọc vách hai bên và phía sau.
	var rb := r - 0.84
	var side := PI * 0.5 - 0.17
	var step := 2.0 * atan(0.98 / (rb - 0.45)) + 0.03      # hai nệm kề nhau không chờm lên nhau
	var spots := [side, -side, side + step, -side - step]
	for i in mini(beds, spots.size()):
		var a: float = spots[i]
		if i >= 2 and r < 3.25:
			break      # lều nhỏ chỉ đủ hai chỗ nằm
		var at := _dir(a) * rb
		var bx := Transform3D(Basis(Vector3.UP, a + PI * 0.5), at)
		b.xf = base * bx
		_bed(b, rng, i)
		(out["beds"] as Array).append(bx)
	b.xf = base
	# Góc sau: giỏ, bọc da, hòm; xà ngang treo thịt cá phía trên.
	var back := -(r - 0.72)
	for k in 3:
		var x := (k - 1) * 0.56
		b.xf = base * Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(x, 0.03, back + absf(x) * 0.22))
		if k == 1:
			_bundle(b, rng, 0.30)
		else:
			_basket(b, 0.21 + rng.randf() * 0.04, 0.34, rng)
	b.xf = base
	(out["solids"] as Array).append([Vector2(0, back + 0.02), 0.62])
	var hy := 2.0
	var hz := -minf(r - 1.05, wall_r(kind, hy) - 0.22)
	var hw := sqrt(maxf(0.2, pow(wall_r(kind, hy) - 0.05, 2.0) - hz * hz))
	b.ink(C_WOOD_D, WOOD)
	b.tube(Vector3(-hw, hy, hz), Vector3(hw, hy + 0.02, hz), 0.024, 0.02, 5)
	var m := int(hw * 2.0 / 0.16)
	for k in m:
		var x := lerpf(-hw + 0.12, hw - 0.12, (k + 0.5) / m)
		if k % 3 == 2:
			_strip(b, Vector3(x, hy - 0.02, hz), rng.randf_range(0.28, 0.42), rng)
		else:
			fish(b, Vector3(x, hy - 0.02, hz), rng.randf_range(0.30, 0.42), rng.randf_range(-0.3, 0.3))
	# Đèn dầu đá, bát gỗ, giáo dựng cạnh cửa.
	b.xf = base * Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.78, 0.03, -0.55))
	b.ink(C_STONE, STONE)
	b.blob(Vector3(0, 0.05, 0), Vector3(0.17, 0.07, 0.11), Basis.IDENTITY, 9, 4, 0.05)
	b.ink(Color(0.10, 0.08, 0.05))
	b.blob(Vector3(0, 0.105, 0), Vector3(0.12, 0.016, 0.07), Basis.IDENTITY, 8, 3)
	b.xf = base * Transform3D(Basis(), Vector3(-0.72, 0.03, -0.62))
	_bowl(b, 0.13)
	b.xf = base
	b.ink(C_WOOD, WOOD)
	var sa := 0.62
	var sp := _dir(sa + door_half(kind) * 0.4) * (wall_r(kind, 0.05) - 0.22)
	var sq := _dir(sa + door_half(kind) * 0.4) * (wall_r(kind, 1.75) - 0.17) + Vector3(0, 1.75, 0)
	b.tube(sp, sq, 0.018, 0.015, 5)
	b.ink(C_BONE, BONE)
	b.tube(sq, sq + (sq - sp).normalized() * 0.17, 0.022, 0.003, 5, false)
	(out["seats"] as Array).append([Vector3(0.95, 0.03, 0.75), Vector3.ZERO])
	(out["seats"] as Array).append([Vector3(-0.95, 0.03, 0.75), Vector3.ZERO])
	b.snow = 1.0
	return out


static func _hearth(b: B, r: float, rng: RandomNumberGenerator) -> void:
	var m := int(TAU * r / 0.24)
	for k in m:
		var a := TAU * k / m + rng.randf_range(-0.06, 0.06)
		var s := rng.randf_range(0.10, 0.14)
		b.ink(b.vary(C_STONE * 0.72, 0.2), STONE)
		b.blob(_dir(a) * r + Vector3(0, s * 0.45, 0), Vector3(s, s * 0.8, s * 0.9), Basis(Vector3.UP, rng.randf() * TAU), 7, 4, 0.13)
	b.ink(Color(0.13, 0.12, 0.12))
	for k in 12:
		var a0 := TAU * k / 12.0
		var a1 := TAU * (k + 1) / 12.0
		b.tri(Vector3(0, 0.075, 0), _dir(a0) * r + Vector3(0, 0.045, 0), _dir(a1) * r + Vector3(0, 0.045, 0), Vector3.UP, Vector3.UP, Vector3.UP, Vector2.ZERO, Vector2(1, 0), Vector2(0, 1))
	for k in 10:
		var p := _dir(rng.randf() * TAU) * rng.randf() * r * 0.55 + Vector3(0, 0.09, 0)
		b.ink(Color(0.12, 0.08, 0.07), EMBER)
		b.blob(p, Vector3(0.06, 0.035, 0.05), Basis(Vector3.UP, rng.randf() * TAU), 6, 3, 0.2)
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		var d := _dir(a)
		b.ink(b.vary(C_BARK * 0.8, 0.2), WOOD)
		b.tube(d * r * 0.86 + Vector3(0, 0.07, 0), d * r * 0.10 + Vector3(0, 0.26 + 0.02 * k, 0), 0.036, 0.028, 6)


## Chỗ nằm: nệm cành, da lông trải, gối cuộn. Dài 1,9 m theo Z (đầu -Z), mặt nệm cao 0,11 m.
static func _bed(b: B, rng: RandomNumberGenerator, i: int) -> void:
	var cols := [C_FUR_A, C_FUR_B, C_FUR_C, C_FUR_W]
	var col: Color = cols[(i + rng.randi() % 2) % 4]
	for layer in 2:
		var w := 0.45 - layer * 0.05
		var l := 0.98 - layer * 0.05
		var y := 0.075 + layer * 0.035
		var g: Array[PackedVector3Array] = []
		for r in 9:
			var fz := r / 8.0 * 2.0 - 1.0
			var row := PackedVector3Array()
			for k in 7:
				var fx := k / 6.0 * 2.0 - 1.0
				var edge := maxf(absf(fx), absf(fz))
				var wob := 1.0 + 0.05 * sin(fz * 7.0 + fx * 5.0 + i * 2.0 + layer)
				var yy := y + rng.randf_range(-0.006, 0.008)
				if edge > 0.95:
					yy = 0.035
				row.append(Vector3(fx * w * wob, yy, fz * l * wob))
			g.append(row)
		b.ink(b.vary(C_HIDE if layer == 0 else col, 0.08), FUR)
		b.sheet(g, Vector3.UP)
	b.ink(b.vary(cols[(i + 2) % 4], 0.06), FUR)
	b.tube(Vector3(-0.30, 0.17, -0.80), Vector3(0.30, 0.17, -0.80), 0.085, 0.08, 8)


static func _bundle(b: B, rng: RandomNumberGenerator, s: float) -> void:
	b.ink(b.vary(C_HIDE, 0.12), FUR)
	b.blob(Vector3(0, s * 0.72, 0), Vector3(s * 1.15, s * 0.78, s * 0.9), Basis.IDENTITY, 9, 6, 0.05)
	b.ink(C_ROPE)
	for k in 2:
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		var x := (k - 0.5) * s * 0.9
		var f := sqrt(1.0 - pow(x / (s * 1.15), 2.0))
		for j in 11:
			var a := TAU * j / 10.0
			pts.append(Vector3(x, s * 0.72 + sin(a) * s * 0.80 * f, cos(a) * s * 0.92 * f))
			rr.append(0.011)
		b.path(pts, rr, 4, false)


static func _basket(b: B, r: float, h: float, rng: RandomNumberGenerator) -> void:
	var g: Array[PackedVector3Array] = []
	for i in 6:
		var f := i / 5.0
		var rr := r * (0.78 + 0.34 * sin(f * 2.3))
		var row := PackedVector3Array()
		for k in 12:
			row.append(_dir(TAU * k / 12.0) * (rr + (0.006 if (k + i) % 2 == 0 else -0.006)) + Vector3(0, f * h, 0))
		g.append(row)
	b.ink(b.vary(Color(0.55, 0.43, 0.27), 0.12), WOOD)
	b._grid(g, true)
	b.ink(b.vary(Color(0.42, 0.32, 0.20), 0.1), WOOD)
	_ring(b, r * 1.02, h, 0.016, 12)
	# Đồ đựng bên trong: thịt khô hoặc mỡ.
	b.ink(b.vary(C_MEAT if rng.randf() < 0.5 else C_FUR_B, 0.1), FISH)
	b.blob(Vector3(0, h * 0.72, 0), Vector3(r * 0.86, h * 0.22, r * 0.86), Basis.IDENTITY, 9, 4, 0.10)


static func _bowl(b: B, r: float) -> void:
	var g: Array[PackedVector3Array] = []
	for q: Vector2 in [Vector2(0.35, 0.0), Vector2(0.85, 0.05), Vector2(1.0, 0.10), Vector2(0.9, 0.10), Vector2(0.6, 0.045), Vector2(0.05, 0.035)]:
		var row := PackedVector3Array()
		for k in 10:
			row.append(_dir(TAU * k / 10.0) * r * q.x + Vector3(0, q.y, 0))
		g.append(row)
	b.ink(C_WOOD_D, WOOD)
	b._grid(g, true)


# ================= Cá, thịt =================

## Con cá xẻ phơi treo đuôi tại `at`, dài l.
static func fish(b: B, at: Vector3, l: float, yaw := 0.0) -> void:
	b.ink(b.vary(C_FISH, 0.22), FISH)
	var bs := Basis(Vector3.UP, yaw)
	for sg: float in [-1.0, 1.0]:
		# Hai mảng thân xẻ dọc, dính nhau ở đuôi.
		var g: Array[PackedVector3Array] = []
		for q: Vector2 in [Vector2(0.10, 0.0), Vector2(0.10, 0.12), Vector2(0.62, 0.38), Vector2(0.80, 0.62), Vector2(0.62, 0.86), Vector2(0.18, 1.0)]:
			var w := q.x * l * 0.17
			var x0 := sg * (0.010 + q.y * 0.045)
			g.append(PackedVector3Array([
				at + bs * Vector3(x0, -q.y * l, -w), at + bs * Vector3(x0 + sg * 0.018 * q.x, -q.y * l, 0), at + bs * Vector3(x0, -q.y * l, w)]))
		b.sheet(g, bs * Vector3(sg, 0, 0))
	b.tri(at + bs * Vector3(0, -0.02, 0), at + bs * Vector3(0, 0.075, -0.05), at + bs * Vector3(0, 0.075, 0.05), bs * Vector3.RIGHT, bs * Vector3.RIGHT, bs * Vector3.RIGHT, Vector2.ZERO, Vector2(0.1, 0), Vector2(0, 0.1))


static func _strip(b: B, at: Vector3, l: float, rng: RandomNumberGenerator) -> void:
	b.ink(b.vary(C_MEAT, 0.25), FISH)
	var sw := rng.randf_range(-0.02, 0.02)
	b.path(PackedVector3Array([at + Vector3(0, 0.01, 0.0), at + Vector3(sw, -l * 0.45, 0.012), at + Vector3(0, -l, -0.01)]), PackedFloat32Array([0.012, 0.034, 0.014]), 5)


# ================= Công trình ngoài trời =================

## Giàn phơi cá: hai chạc chữ A, ba xà ngang treo cá. Dài l theo X.
static func fish_rack(b: B, l: float, rng: RandomNumberGenerator) -> void:
	var h := 2.15
	for sg: float in [-1.0, 1.0]:
		var x := sg * l * 0.5
		b.ink(b.vary(C_WOOD, 0.12), WOOD)
		b.tube(Vector3(x, -0.25, -0.72), Vector3(x + 0.05, h + 0.35, 0.14), 0.052, 0.036, 6)
		b.tube(Vector3(x + 0.08, -0.25, 0.72), Vector3(x + 0.03, h + 0.35, -0.14), 0.052, 0.036, 6)
		b.tube(Vector3(x + 0.04, 1.12, -0.42), Vector3(x + 0.04, 1.14, 0.42), 0.03, 0.03, 5)
		b.ink(C_ROPE)
		for k in 3:
			_ring(b, 0.07, h + 0.02 + k * 0.03, 0.013, 7, Vector3(x + 0.04, 0, 0))
		# Đá chèn chân.
		for z: float in [-0.70, 0.70]:
			b.ink(b.vary(C_STONE, 0.15), STONE)
			b.blob(Vector3(x + 0.12, 0.06, z + 0.05), Vector3(0.17, 0.12, 0.15), Basis(Vector3.UP, rng.randf() * 3.0), 7, 4, 0.12)
	var bars := [[Vector2(h + 0.12, 0.0), 0.44], [Vector2(h - 0.32, 0.27), 0.40], [Vector2(h - 0.32, -0.27), 0.40]]
	for e: Array in bars:
		var q: Vector2 = e[0]
		b.ink(b.vary(C_WOOD_D, 0.12), WOOD)
		b.tube(Vector3(-l * 0.5 - 0.32, q.x, q.y), Vector3(l * 0.5 + 0.32, q.x + 0.03, q.y), 0.032, 0.026, 6)
		var m := int(l / 0.155)
		for k in m:
			if rng.randf() < 0.10:
				continue
			fish(b, Vector3(lerpf(-l * 0.5 + 0.14, l * 0.5 - 0.10, (k + 0.5) / m), q.x - 0.02, q.y), rng.randf_range(0.36, 0.52), rng.randf_range(-0.35, 0.35))


## Khung căng da: khung cọc dựng nghiêng, tấm da buộc dây bốn phía.
static func hide_frame(b: B, rng: RandomNumberGenerator, col: Color) -> void:
	var w := 0.95
	var h := 2.0
	var tilt := Basis(Vector3.RIGHT, -0.22)
	b.ink(C_WOOD, WOOD)
	for sg: float in [-1.0, 1.0]:
		b.tube(tilt * Vector3(sg * w, -0.25, 0), tilt * Vector3(sg * w, h + 0.25, 0), 0.042, 0.034, 6)
	for y: float in [0.30, h]:
		b.tube(tilt * Vector3(-w - 0.18, y, 0.03), tilt * Vector3(w + 0.18, y, 0.03), 0.034, 0.03, 6)
	b.ink(C_WOOD_D, WOOD)
	b.tube(tilt * Vector3(0.2, h - 0.1, 0) , Vector3(0.1, -0.2, -1.15), 0.034, 0.04, 6)
	# Tấm da: mép lượn, có chân thú.
	var g: Array[PackedVector3Array] = []
	var edge: Array = []
	for i in 9:
		var f := i / 8.0
		var y := lerpf(0.50, h - 0.20, f)
		var hw := 0.60 + 0.14 * cos(f * TAU) * (1.0 if f > 0.5 else 0.8) - 0.10 * exp(-pow((f - 0.96) * 9.0, 2.0))
		var row := PackedVector3Array()
		for k in 7:
			var fx := k / 6.0 * 2.0 - 1.0
			row.append(tilt * Vector3(fx * hw, y + 0.06 * absf(fx) * sin(f * 9.0), 0.02 + 0.03 * (1.0 - fx * fx)))
		g.append(row)
		edge.append([row[0], row[6]])
	b.ink(b.vary(col, 0.06), FUR, 0.0)
	b.sheet(g, tilt * Vector3(0, 0, 1))
	b.ink(C_ROPE)
	for i in range(0, 9, 2):
		for sg in 2:
			var p: Vector3 = edge[i][sg]
			var x := -w if sg == 0 else w
			b.tube(p, tilt * Vector3(x, 0.45 + i * 0.19 + rng.randf_range(-0.04, 0.04), 0.0), 0.007, 0.007, 3, false)
	for k in 4:
		var x := -0.42 + k * 0.28
		b.tube(g[8][clampi(k * 2, 0, 6)], tilt * Vector3(x, h, 0.03), 0.007, 0.007, 3, false)
		b.tube(g[0][clampi(k * 2, 0, 6)], tilt * Vector3(x, 0.30, 0.03), 0.007, 0.007, 3, false)


## Kho trữ trên bốn cọc cao, thang khắc bậc. Cửa kho quay về +Z.
static func cache(b: B, rng: RandomNumberGenerator) -> void:
	var ph := 2.55
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.ink(b.vary(C_WOOD, 0.1), WOOD)
			b.tube(Vector3(sx * 1.02, -0.4, sz * 0.86), Vector3(sx * 0.92, ph, sz * 0.78), 0.105, 0.085, 8)
			# Đĩa gỗ bẹt chặn chuột, chồn leo lên.
			b.ink(b.vary(C_WOOD_D, 0.1), WOOD)
			b.tube(Vector3(sx * 0.945, ph - 0.36, sz * 0.80), Vector3(sx * 0.94, ph - 0.31, sz * 0.80), 0.24, 0.22, 10)
	b.ink(C_WOOD_D, WOOD)
	for sz: float in [-0.80, 0.80]:
		b.tube(Vector3(-1.45, ph + 0.05, sz), Vector3(1.45, ph + 0.05, sz), 0.075, 0.07, 7)
	for k in 9:
		var x := -1.26 + k * 0.315
		b.ink(b.vary(C_WOOD, 0.14), WOOD)
		b.tube(Vector3(x, ph + 0.17, -1.22), Vector3(x, ph + 0.17, 1.30), 0.065, 0.06, 6)
	# Thùng kho: vách cọc nằm chồng mộng, mái dốc phủ da và tuyết.
	var fy := ph + 0.24
	var hw := 1.05
	var hd := 0.82
	for i in 7:
		var y := fy + 0.08 + i * 0.155
		b.ink(b.vary(C_WOOD if i % 2 == 0 else C_WOOD_D, 0.12), WOOD)
		b.tube(Vector3(-hw - 0.16, y, -hd), Vector3(hw + 0.16, y, -hd), 0.082, 0.078, 6)
		if i < 1 or i > 5:
			b.tube(Vector3(-hw - 0.16, y, hd), Vector3(hw + 0.16, y, hd), 0.082, 0.078, 6)
		else:
			b.tube(Vector3(-hw - 0.16, y, hd), Vector3(-0.32, y, hd), 0.082, 0.078, 6)
			b.tube(Vector3(0.32, y, hd), Vector3(hw + 0.16, y, hd), 0.082, 0.078, 6)
		for sx: float in [-hw, hw]:
			b.tube(Vector3(sx, y + 0.075, -hd - 0.16), Vector3(sx, y + 0.075, hd + 0.16), 0.080, 0.076, 6)
	var top := fy + 1.16
	# Cửa kho: tấm da treo.
	var g: Array[PackedVector3Array] = []
	for i in 5:
		var row := PackedVector3Array()
		for k in 5:
			row.append(Vector3(-0.36 + k * 0.18, top - 0.10 - i * 0.22, hd + 0.05 + 0.02 * sin(k * 2.6 + i)))
		g.append(row)
	b.ink(C_HIDE, FUR, 0.0)
	b.sheet(g, Vector3(0, 0, 1))
	for sg: float in [-1.0, 1.0]:
		var gg: Array[PackedVector3Array] = []
		for i in 6:
			var f := i / 5.0
			var row := PackedVector3Array()
			for k in 9:
				var x := -hw - 0.34 + (hw * 2.0 + 0.68) * k / 8.0
				row.append(Vector3(x, top + 0.62 - f * 0.78 - 0.03 * sin(PI * f) + 0.012 * sin(k * 3.1), sg * (f * (hd + 0.34))))
			gg.append(row)
		b.ink(b.vary(C_HIDE * 0.8, 0.05), FUR, 1.0)
		b.sheet(gg, Vector3(0, 0.8, sg * 0.6))
		# Hồi nhà: tấm vách tam giác.
	for sx: float in [-hw, hw]:
		b.ink(C_WOOD_D, WOOD)
		b.tri(Vector3(sx, top - 0.02, -hd), Vector3(sx, top - 0.02, hd), Vector3(sx, top + 0.58, 0), Vector3(signf(sx), 0, 0), Vector3(signf(sx), 0, 0), Vector3(signf(sx), 0, 0), Vector2.ZERO, Vector2(1.6, 0), Vector2(0.8, 0.6))
	b.ink(C_WOOD, WOOD)
	b.tube(Vector3(-hw - 0.45, top + 0.66, 0), Vector3(hw + 0.45, top + 0.66, 0), 0.05, 0.045, 6)
	# Thang: thân cây khắc bậc, tựa vào sàn.
	var a := Vector3(0.0, -0.1, 2.15)
	var c := Vector3(0.0, ph + 0.42, 1.34)
	b.ink(b.vary(C_CUT, 0.06), WOOD)
	b.tube(a, c, 0.115, 0.095, 8)
	for k in 8:
		var p := a.lerp(c, (k + 0.9) / 8.8)
		b.ink(b.vary(C_CUT, 0.12), WOOD, 0.4)
		b.box(Vector3(0.36, 0.045, 0.15), Transform3D(Basis(), p + Vector3(0, 0.02, 0.085)))
	b.ink(C_STONE, STONE)
	b.blob(a + Vector3(0, 0.12, 0.22), Vector3(0.24, 0.14, 0.16), Basis.IDENTITY, 7, 4, 0.12)
	rng.randf()


## Giá gỗ gác xuồng: hai ngựa gỗ chữ X cách nhau l theo X. Mặt gác cao ~1,0 m.
static func boat_rack(b: B, l: float) -> void:
	for sg: float in [-1.0, 1.0]:
		var x := sg * l * 0.5
		b.ink(b.vary(C_WOOD, 0.1), WOOD)
		b.tube(Vector3(x, -0.2, -0.60), Vector3(x + 0.06, 1.32, 0.44), 0.048, 0.04, 6)
		b.tube(Vector3(x + 0.07, -0.2, 0.60), Vector3(x + 0.01, 1.32, -0.44), 0.048, 0.04, 6)
		b.ink(b.vary(C_WOOD_D, 0.1), WOOD)
		b.tube(Vector3(x + 0.04, 0.42, -0.34), Vector3(x + 0.04, 0.42, 0.34), 0.03, 0.03, 5)
		b.ink(C_ROPE)
		for k in 3:
			_ring(b, 0.07, 0.80 + k * 0.03, 0.012, 7, Vector3(x + 0.035, 0, -0.01))
	b.ink(C_WOOD_D, WOOD)
	b.tube(Vector3(-l * 0.5, 0.42, 0.0), Vector3(l * 0.5, 0.42, 0.02), 0.03, 0.028, 6)


## Xe trượt gỗ: hai thanh trượt cong mũi, sàn nan, tay đẩy phía sau. Mũi về +Z, dài ~2,7 m.
static func sled(b: B, rng: RandomNumberGenerator, loaded: bool) -> void:
	for sg: float in [-1.0, 1.0]:
		var x := sg * 0.34
		var pts := PackedVector3Array([Vector3(x, 0.05, -1.30), Vector3(x, 0.045, -0.4), Vector3(x, 0.045, 0.75), Vector3(x, 0.10, 1.12), Vector3(x, 0.26, 1.38), Vector3(x, 0.46, 1.46)])
		b.ink(C_WOOD, WOOD)
		b.path(pts, PackedFloat32Array([0.036, 0.036, 0.036, 0.034, 0.030, 0.024]), 6)
		b.ink(C_BONE, BONE, 0.0)
		b.box(Vector3(0.05, 0.018, 1.9), Transform3D(Basis(), Vector3(x, 0.010, -0.30)))
		b.ink(b.vary(C_WOOD_D, 0.1), WOOD)
		for z: float in [-1.10, -0.35, 0.40]:
			b.tube(Vector3(x, 0.05, z), Vector3(x * 0.94, 0.33, z), 0.024, 0.022, 5)
		b.tube(Vector3(x * 0.94, 0.33, -1.28), Vector3(x, 0.40, 1.42), 0.026, 0.022, 6)
		b.tube(Vector3(x, 0.30, -1.15), Vector3(x * 0.96, 1.00, -1.42), 0.024, 0.02, 6)
	b.ink(C_WOOD, WOOD)
	b.tube(Vector3(-0.40, 0.99, -1.41), Vector3(0.40, 0.99, -1.41), 0.022, 0.022, 6)
	b.tube(Vector3(-0.36, 0.45, 1.45), Vector3(0.36, 0.45, 1.45), 0.024, 0.024, 6)
	for k in 11:
		b.ink(b.vary(C_CUT * 0.85, 0.15), WOOD)
		b.box(Vector3(0.74, 0.022, 0.12), Transform3D(Basis(), Vector3(0, 0.36, -1.20 + k * 0.215)))
	if loaded:
		b.ink(b.vary(C_FUR_A, 0.1), FUR)
		b.blob(Vector3(0, 0.55, -0.55), Vector3(0.36, 0.20, 0.46), Basis.IDENTITY, 10, 6, 0.05)
		b.ink(b.vary(C_FUR_B, 0.1), FUR)
		b.blob(Vector3(0.02, 0.52, 0.32), Vector3(0.33, 0.17, 0.40), Basis(Vector3.UP, 0.2), 10, 6, 0.05)
		b.ink(C_ROPE)
		for z: float in [-0.75, -0.35, 0.15, 0.50]:
			var hh := 0.77 if z < 0.0 else 0.71
			b.path(PackedVector3Array([Vector3(-0.38, 0.36, z), Vector3(-0.33, hh - 0.10, z), Vector3(-0.12, hh, z), Vector3(0.12, hh, z), Vector3(0.33, hh - 0.10, z), Vector3(0.38, 0.36, z)]), PackedFloat32Array([0.011, 0.011, 0.011, 0.011, 0.011, 0.011]), 4, false)
	# Dây kéo cuộn trên mũi.
	b.ink(C_ROPE)
	for k in 3:
		_ring(b, 0.15 - k * 0.02, 0.395 + k * 0.018, 0.012, 9, Vector3(0.0, 0, 0.98))
	rng.randf()


## Đống lửa lớn giữa trại: vòng đá, củi dựng chụm, giá ba chân treo ấm sắt.
static func big_fire(b: B, rng: RandomNumberGenerator) -> void:
	b.snow = 0.0
	b.ink(Color(0.20, 0.19, 0.19))
	for k in 16:
		var a0 := TAU * k / 16.0
		var a1 := TAU * (k + 1) / 16.0
		var r0 := 1.25 + 0.16 * sin(k * 2.3)
		var r1 := 1.25 + 0.16 * sin((k + 1) % 16 * 2.3)
		b.tri(Vector3(0, 0.05, 0), _dir(a0) * r0 + Vector3(0, 0.012, 0), _dir(a1) * r1 + Vector3(0, 0.012, 0), Vector3.UP, Vector3.UP, Vector3.UP, Vector2.ZERO, Vector2(2, 0), Vector2(0, 2))
	_hearth(b, 0.86, rng)
	for k in 7:
		var d := _dir(TAU * k / 7.0 + 0.2)
		b.ink(b.vary(C_BARK, 0.2), WOOD)
		b.tube(d * 0.60 + Vector3(0, 0.05, 0), -d * 0.04 + Vector3(0, 0.74 + 0.03 * k, 0), 0.055, 0.035, 6)
	for k in 3:
		var d := _dir(TAU * k / 3.0 + 0.5)
		b.ink(b.vary(C_WOOD_D, 0.1), WOOD)
		b.tube(d * 1.16 + Vector3(0, -0.2, 0), -d * 0.10 + Vector3(0, 2.15, 0), 0.042, 0.03, 6)
	b.ink(C_ROPE)
	for k in 3:
		_ring(b, 0.07, 1.95 + k * 0.03, 0.013, 7)
	b.ink(C_IRON)
	b.tube(Vector3(0, 1.96, 0), Vector3(0, 1.40, 0), 0.009, 0.009, 4, false)
	var g: Array[PackedVector3Array] = []
	for q: Vector2 in [Vector2(0.03, 1.02), Vector2(0.15, 1.03), Vector2(0.21, 1.12), Vector2(0.20, 1.22), Vector2(0.17, 1.28), Vector2(0.19, 1.30), Vector2(0.15, 1.27), Vector2(0.02, 1.26)]:
		var row := PackedVector3Array()
		for k in 12:
			row.append(_dir(TAU * k / 12.0) * q.x + Vector3(0, q.y, 0))
		g.append(row)
	b._grid(g, true)
	b.path(PackedVector3Array([Vector3(-0.18, 1.29, 0), Vector3(-0.12, 1.42, 0), Vector3(0, 1.46, 0), Vector3(0.12, 1.42, 0), Vector3(0.18, 1.29, 0)]), PackedFloat32Array([0.008, 0.008, 0.008, 0.008, 0.008]), 4, false)
	b.snow = 1.0


## Súc gỗ ngồi quanh lửa, phủ da. Dài l theo X, mặt ngồi cao 0,44 m.
static func log_seat(b: B, l: float, rng: RandomNumberGenerator) -> void:
	b.ink(b.vary(C_BARK, 0.1), WOOD)
	b.tube(Vector3(-l * 0.5, 0.21, 0), Vector3(l * 0.5, 0.21, 0), 0.215, 0.20, 9, false)
	b.ink(C_CUT, WOOD)
	for sg: float in [-1.0, 1.0]:
		b.tube(Vector3(sg * l * 0.5, 0.21, 0), Vector3(sg * (l * 0.5 + 0.008), 0.21, 0), 0.20, 0.195, 9)
	var g: Array[PackedVector3Array] = []
	for i in 7:
		var a := lerpf(-1.25, 1.25, i / 6.0)
		var row := PackedVector3Array()
		for k in 7:
			var x := (k / 6.0 - 0.5) * minf(l - 0.2, 1.3)
			row.append(Vector3(x + 0.03 * sin(i * 2.0), 0.21 + cos(a) * 0.235, sin(a) * 0.235))
		g.append(row)
	b.ink(b.vary([C_FUR_A, C_FUR_B, C_FUR_C][rng.randi() % 3], 0.08), FUR, 0.0)
	b.sheet(g, Vector3.UP)


## Lỗ câu trên băng: miệng lỗ nước đen, vành băng vụn, ghế thấp, cá vừa câu.
static func ice_hole(b: B, rng: RandomNumberGenerator) -> void:
	b.snow = 0.0
	b.ink(Color(0.015, 0.05, 0.07), FISH)
	for k in 14:
		var a0 := TAU * k / 14.0
		var a1 := TAU * (k + 1) / 14.0
		var r0 := 0.34 + 0.03 * sin(k * 3.1)
		var r1 := 0.34 + 0.03 * sin((k + 1) % 14 * 3.1)
		b.tri(Vector3(0, 0.022, 0), _dir(a0) * r0 + Vector3(0, 0.022, 0), _dir(a1) * r1 + Vector3(0, 0.022, 0), Vector3.UP, Vector3.UP, Vector3.UP, Vector2.ZERO, Vector2(0.01, 0), Vector2(0, 0.01))
	for k in 17:
		var a := TAU * k / 17.0 + rng.randf_range(-0.1, 0.1)
		var s := rng.randf_range(0.06, 0.12)
		b.ink(b.vary(Color(0.66, 0.80, 0.90), 0.08), SNOW)
		b.blob(_dir(a) * rng.randf_range(0.38, 0.50) + Vector3(0, s * 0.35, 0), Vector3(s, s * 0.7, s * 0.8), Basis(Vector3.UP, rng.randf() * TAU), 6, 3, 0.22)
	for k in 3:
		fish_lying(b, Vector3(0.75 + 0.13 * k, 0.035, 0.05 + 0.10 * k), 0.36, 0.4 * k - 0.3)
	b.snow = 1.0
	rng.randf()


## Con cá tươi nằm trên tuyết.
static func fish_lying(b: B, at: Vector3, l: float, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	b.ink(b.vary(Color(0.55, 0.60, 0.63), 0.12), FISH, 0.0)
	b.path(PackedVector3Array([at + bs * Vector3(0, 0, l * 0.5), at + bs * Vector3(0, 0.012, l * 0.28), at + bs * Vector3(0, 0.015, 0), at + bs * Vector3(0, 0.0, -l * 0.36)]), PackedFloat32Array([0.008, l * 0.10, l * 0.11, 0.014]), 7)
	b.tri(at + bs * Vector3(0, 0.0, -l * 0.34), at + bs * Vector3(-0.055, 0.006, -l * 0.5), at + bs * Vector3(0.055, 0.006, -l * 0.5), Vector3.UP, Vector3.UP, Vector3.UP, Vector2.ZERO, Vector2(0.1, 0), Vector2(0, 0.1))


## Ghế thấp ba chân.
static func stool(b: B) -> void:
	b.ink(C_WOOD_D, WOOD)
	for k in 3:
		var d := _dir(TAU * k / 3.0)
		b.tube(d * 0.20 + Vector3(0, -0.02, 0), d * 0.11 + Vector3(0, 0.38, 0), 0.022, 0.022, 5)
	b.ink(C_FUR_B, FUR, 0.0)
	b.tube(Vector3(0, 0.38, 0), Vector3(0, 0.44, 0), 0.21, 0.20, 10)


## Tấm chắn gió: cọc cắm nghiêng, da căng giữa. Dài l theo X, cao ~1,7 m, mặt khuất gió về +Z.
static func windbreak(b: B, l: float, rng: RandomNumberGenerator) -> void:
	var m := maxi(2, int(l / 1.15))
	for k in m + 1:
		var x := lerpf(-l * 0.5, l * 0.5, float(k) / m)
		b.ink(b.vary(C_WOOD, 0.14), WOOD)
		b.tube(Vector3(x, -0.3, 0.12), Vector3(x + rng.randf_range(-0.05, 0.05), rng.randf_range(1.80, 2.10), -0.20), 0.045, 0.03, 6)
		if k % 2 == 0:
			b.tube(Vector3(x, 1.35, -0.14), Vector3(x, -0.2, -0.95), 0.032, 0.036, 5)
	for s in m:
		var x0 := lerpf(-l * 0.5, l * 0.5, float(s) / m)
		var x1 := lerpf(-l * 0.5, l * 0.5, float(s + 1) / m)
		var g: Array[PackedVector3Array] = []
		for i in 6:
			var y := 0.05 + 1.58 * i / 5.0
			var row := PackedVector3Array()
			for k in 5:
				var f := k / 4.0
				row.append(Vector3(lerpf(x0, x1, f), y - 0.05 * sin(PI * f) * (i / 5.0), lerpf(0.10, -0.13, y / 1.8) - 0.07 - 0.10 * sin(PI * f)))
			g.append(row)
		b.ink(b.vary([C_HIDE, C_FUR_A, C_HIDE * 1.1][s % 3], 0.10), FUR, 0.0)
		b.sheet(g, Vector3(0, 0, 1))
	# Tuyết dạt phía hứng gió.
	b.ink(C_SNOW, SNOW, 0.0)
	b.blob(Vector3(0, -0.05, -0.42), Vector3(l * 0.52, 0.55, 0.62), Basis.IDENTITY, 14, 6, 0.06, -0.1)


## Đống củi xếp giữa hai cọc.
static func wood_pile(b: B, rng: RandomNumberGenerator) -> void:
	b.ink(C_WOOD_D, WOOD)
	for sg: float in [-1.0, 1.0]:
		for z: float in [-0.22, 0.22]:
			b.tube(Vector3(sg * 0.98, -0.2, z), Vector3(sg * 1.0, 1.0, z), 0.034, 0.03, 5)
	for r in 6:
		var m := 11 - r % 2
		for k in m:
			var x := lerpf(-0.86, 0.86, (k + 0.5 * (r % 2)) / 10.0)
			var rr := rng.randf_range(0.066, 0.086)
			b.ink(b.vary(C_BARK, 0.25), WOOD)
			var z := rng.randf_range(-0.04, 0.04)
			b.tube(Vector3(x, 0.085 + r * 0.142, -0.36 + z), Vector3(x, 0.085 + r * 0.142, 0.36 + z), rr, rr, 6, false)
			b.ink(b.vary(C_CUT, 0.14), WOOD, 0.0)
			for sg: float in [-1.0, 1.0]:
				b.tube(Vector3(x, 0.085 + r * 0.142, sg * 0.36 + z), Vector3(x, 0.085 + r * 0.142, sg * 0.366 + z), rr * 0.96, rr * 0.9, 6)
	# Thớt chẻ củi và vài khúc rơi.
	b.ink(C_BARK, WOOD)
	b.tube(Vector3(1.55, -0.05, 0.35), Vector3(1.55, 0.42, 0.35), 0.24, 0.23, 9, false)
	b.ink(C_CUT, WOOD, 0.3)
	b.tube(Vector3(1.55, 0.42, 0.35), Vector3(1.55, 0.425, 0.35), 0.225, 0.22, 9)
	for k in 4:
		var p := Vector3(1.35 + rng.randf() * 0.7, 0.06, 0.8 + rng.randf() * 0.5)
		var q := _dir(rng.randf() * TAU) * 0.2
		b.ink(b.vary(C_CUT, 0.15), WOOD)
		b.tube(p - q, p + q, 0.055, 0.05, 5)


## Đống xương: xương sườn cá voi dựng cong, đốt sống, xương ống.
static func bone_pile(b: B, rng: RandomNumberGenerator) -> void:
	for k in 5:
		var x := -0.75 + k * 0.36
		var s := rng.randf_range(0.85, 1.12)
		b.ink(b.vary(C_BONE, 0.08), BONE, 0.7)
		b.path(PackedVector3Array([Vector3(x, -0.15, -0.55), Vector3(x + 0.04, 0.70 * s, -0.62), Vector3(x + 0.07, 1.30 * s, -0.36), Vector3(x + 0.09, 1.62 * s, 0.10)]), PackedFloat32Array([0.062, 0.058, 0.046, 0.022]), 7)
	for k in 4:
		var p := Vector3(-0.6 + k * 0.42, 0.13, 0.15 + rng.randf() * 0.25)
		b.ink(b.vary(C_BONE, 0.08), BONE, 0.7)
		b.tube(p + Vector3(0, -0.10, 0), p + Vector3(0.02, 0.10, 0), 0.15, 0.14, 9)
		for a in 3:
			var d := _dir(TAU * a / 3.0 + k)
			b.box(Vector3(0.05, 0.10, 0.24), Transform3D(Basis(Vector3.UP, TAU * a / 3.0 + k), p + d * 0.22))
	for k in 6:
		var p := Vector3(rng.randf_range(-0.8, 0.9), 0.05, rng.randf_range(0.35, 0.95))
		var q := _dir(rng.randf() * TAU) * rng.randf_range(0.14, 0.26)
		b.ink(b.vary(C_BONE, 0.1), BONE, 0.7)
		b.path(PackedVector3Array([p - q, p - q * 0.8, p + q * 0.8, p + q]), PackedFloat32Array([0.042, 0.024, 0.024, 0.044]), 6)


## Cọc gỗ khắc hình một con thú trên đầu, tự thiết kế. kind: "hai_au", "gau", "hai_cau", "ca_voi".
static func post(b: B, kind: String, rng: RandomNumberGenerator) -> void:
	var h := {"hai_au": 2.9, "gau": 2.2, "hai_cau": 1.9, "ca_voi": 2.5}[kind] as float
	b.ink(C_WOOD, WOOD)
	b.path(PackedVector3Array([Vector3(0, -0.4, 0), Vector3(0.02, h * 0.5, 0.01), Vector3(0, h, 0)]), PackedFloat32Array([0.17, 0.155, 0.135]), 10)
	# Rãnh khắc vòng quanh thân, trát than.
	b.ink(Color(0.16, 0.12, 0.10), WOOD, 0.0)
	for k in 5:
		_ring(b, 0.150 - k * 0.002, h * (0.42 + 0.09 * k), 0.013, 12)
	b.ink(Color(0.52, 0.24, 0.15), WOOD, 0.0)
	_ring(b, 0.150, h * 0.465, 0.017, 12)
	_ring(b, 0.146, h * 0.735, 0.017, 12)
	b.ink(C_CUT, WOOD)
	var o := Vector3(0, h, 0)
	match kind:
		"hai_au":      # chim biển dang cánh
			b.path(PackedVector3Array([o + Vector3(0, 0.10, -0.42), o + Vector3(0, 0.14, -0.16), o + Vector3(0, 0.18, 0.12), o + Vector3(0, 0.30, 0.30), o + Vector3(0, 0.31, 0.40)]), PackedFloat32Array([0.03, 0.12, 0.13, 0.085, 0.06]), 8)
			b.ink(Color(0.55, 0.36, 0.16), WOOD, 0.0)
			b.tube(o + Vector3(0, 0.31, 0.42), o + Vector3(0, 0.27, 0.60), 0.035, 0.008, 6)
			for sg: float in [-1.0, 1.0]:
				var g: Array[PackedVector3Array] = []
				for i in 5:
					var f := i / 4.0
					var yy := 0.20 + 0.30 * sin(f * 2.0) - 0.12 * f * f
					g.append(PackedVector3Array([o + Vector3(sg * (0.09 + f * 0.86), yy, 0.16 - f * 0.12), o + Vector3(sg * (0.09 + f * 0.86), yy + 0.03, -0.04 - f * 0.10), o + Vector3(sg * (0.09 + f * 0.80), yy - 0.01, -0.20 - f * 0.06)]))
				b.ink(C_CUT, WOOD)
				b.sheet(g, Vector3.UP)
				b.ink(Color(0.18, 0.14, 0.12), WOOD, 0.0)
				b.tube(o + Vector3(sg * 0.74, 0.44, -0.02), o + Vector3(sg * 0.95, 0.34, -0.12), 0.030, 0.012, 5)
				b.blob(o + Vector3(sg * 0.055, 0.335, 0.385), Vector3(0.016, 0.016, 0.016), Basis.IDENTITY, 5, 3)
		"gau":         # đầu và vai gấu nhìn thẳng
			b.blob(o + Vector3(0, 0.10, -0.02), Vector3(0.27, 0.24, 0.24), Basis.IDENTITY, 10, 6)
			b.blob(o + Vector3(0, 0.40, 0.05), Vector3(0.20, 0.18, 0.19), Basis.IDENTITY, 10, 6)
			b.path(PackedVector3Array([o + Vector3(0, 0.36, 0.14), o + Vector3(0, 0.33, 0.33)]), PackedFloat32Array([0.115, 0.075]), 8)
			b.ink(Color(0.15, 0.11, 0.09), WOOD, 0.0)
			b.blob(o + Vector3(0, 0.36, 0.34), Vector3(0.042, 0.03, 0.03), Basis.IDENTITY, 6, 4)
			for sg: float in [-1.0, 1.0]:
				b.blob(o + Vector3(sg * 0.085, 0.45, 0.215), Vector3(0.02, 0.022, 0.018), Basis.IDENTITY, 6, 4)
			b.ink(C_CUT, WOOD)
			for sg: float in [-1.0, 1.0]:
				b.blob(o + Vector3(sg * 0.145, 0.55, 0.02), Vector3(0.062, 0.066, 0.035), Basis.IDENTITY, 7, 4)
		"hai_cau":     # hải cẩu ngóc đầu
			b.path(PackedVector3Array([o + Vector3(0, 0.06, -0.62), o + Vector3(0, 0.10, -0.40), o + Vector3(0, 0.14, -0.05), o + Vector3(0, 0.28, 0.20), o + Vector3(0, 0.48, 0.30), o + Vector3(0, 0.55, 0.36)]), PackedFloat32Array([0.035, 0.10, 0.20, 0.17, 0.12, 0.09]), 10)
			b.path(PackedVector3Array([o + Vector3(0, 0.53, 0.36), o + Vector3(0, 0.51, 0.47)]), PackedFloat32Array([0.075, 0.045]), 7)
			for sg: float in [-1.0, 1.0]:
				b.ink(C_CUT, WOOD)
				b.sheet([PackedVector3Array([o + Vector3(sg * 0.13, 0.14, 0.12), o + Vector3(sg * 0.15, 0.14, -0.06)]), PackedVector3Array([o + Vector3(sg * 0.36, 0.02, 0.02), o + Vector3(sg * 0.33, 0.02, -0.16)])] as Array[PackedVector3Array], Vector3(sg * 0.4, 1, 0))
				b.sheet([PackedVector3Array([o + Vector3(0, 0.07, -0.58), o + Vector3(sg * 0.05, 0.07, -0.56)]), PackedVector3Array([o + Vector3(sg * 0.08, 0.12, -0.84), o + Vector3(sg * 0.19, 0.12, -0.78)])] as Array[PackedVector3Array], Vector3.UP)
				b.ink(Color(0.12, 0.09, 0.08), WOOD, 0.0)
				b.blob(o + Vector3(sg * 0.066, 0.575, 0.405), Vector3(0.018, 0.02, 0.018), Basis.IDENTITY, 5, 3)
		"ca_voi":      # đuôi cá voi vẫy lên
			b.path(PackedVector3Array([o + Vector3(0, -0.02, 0), o + Vector3(0, 0.22, 0.02), o + Vector3(0, 0.42, 0.05)]), PackedFloat32Array([0.135, 0.085, 0.05]), 9)
			for sg: float in [-1.0, 1.0]:
				var g: Array[PackedVector3Array] = []
				for i in 6:
					var f := i / 5.0
					var x := sg * f * 0.58
					var y0 := 0.36 + 0.26 * f - 0.02 * f * f
					var y1 := 0.52 + 0.18 * sin(f * 2.6) + 0.02
					y1 = maxf(y1, y0 + 0.004)
					g.append(PackedVector3Array([o + Vector3(x, y0, 0.05), o + Vector3(x, (y0 + y1) * 0.5, 0.10), o + Vector3(x, y1, 0.05)]))
				b.ink(C_CUT, WOOD)
				b.sheet(g, Vector3(0, 0, 1))
				b.sheet(_shift(g, Vector3(0, 0, -0.045)), Vector3(0, 0, -1))
	# Gờ tuyết và đá chèn gốc.
	b.ink(C_SNOW, SNOW, 0.0)
	b.blob(Vector3(0, -0.04, 0), Vector3(0.52, 0.20, 0.48), Basis(Vector3.UP, rng.randf() * 3.0), 10, 5, 0.08, -0.1)
	for k in 4:
		b.ink(b.vary(C_STONE, 0.15), STONE)
		b.blob(_dir(k * 1.6 + 0.4) * 0.30 + Vector3(0, 0.12, 0), Vector3(0.12, 0.09, 0.11), Basis(Vector3.UP, k), 6, 4, 0.14)


static func _shift(g: Array[PackedVector3Array], by: Vector3) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for r in g:
		var row := PackedVector3Array()
		for p in r:
			row.append(p + by)
		out.append(row)
	return out


## Ụ tuyết dạt.
static func drift(b: B, r: Vector3, rng: RandomNumberGenerator) -> void:
	b.ink(C_SNOW, SNOW, 0.0)
	b.blob(Vector3(0, -0.08, 0), r, Basis(Vector3.UP, rng.randf() * 3.0), 12, 6, 0.05, -0.12)


static var _bush: ArrayMesh = null

## Bụi cây khô trụi lá phủ tuyết (thay bụi xanh quanh trại cướp trên đảo tuyết). Cao ~1,35 m, rộng ~1,9 m.
static func dry_bush() -> ArrayMesh:
	if _bush != null:
		return _bush
	var b := B.new()
	b.rng.seed = 77
	for k in 30:
		var a := TAU * k / 30.0 + b.rng.randf_range(-0.15, 0.15)
		var lean := b.rng.randf_range(0.15, 1.0)
		var h := lerpf(1.40, 0.72, lean) * b.rng.randf_range(0.85, 1.1)
		var d := _dir(a)
		var p0 := d * b.rng.randf_range(0.03, 0.22)
		var p1 := p0 + d * lean * 0.42 + Vector3(0, h * 0.55, 0)
		var p2 := p1 + d * lean * 0.40 + _dir(a + 1.6) * b.rng.randf_range(-0.12, 0.12) + Vector3(0, h * 0.45, 0)
		b.ink(b.vary(Color(0.27, 0.20, 0.16), 0.22), PLAIN, 0.8)
		b.path(PackedVector3Array([p0, p1, p2]), PackedFloat32Array([0.020, 0.013, 0.004]), 4, false)
		for j in 3:
			var f := b.rng.randf_range(0.35, 0.95)
			var q := p0.lerp(p1, f * 2.0) if f < 0.5 else p1.lerp(p2, f * 2.0 - 1.0)
			var e := q + (_dir(b.rng.randf() * TAU) * 0.6 + d * 0.5 + Vector3(0, 0.7, 0)).normalized() * b.rng.randf_range(0.18, 0.40)
			b.tube(q, e, 0.008, 0.003, 3, false)
	# Mảng tuyết đọng trên cành và quanh gốc.
	for k in 15:
		var a := b.rng.randf() * TAU
		var r := sqrt(b.rng.randf()) * 0.78
		var y := lerpf(1.18, 0.45, r / 0.78) * b.rng.randf_range(0.82, 1.05)
		var s := b.rng.randf_range(0.13, 0.25)
		b.ink(C_SNOW, SNOW, 0.0)
		b.blob(_dir(a) * r + Vector3(0, y, 0), Vector3(s, s * 0.42, s * 0.8), Basis(Vector3.UP, b.rng.randf() * TAU), 7, 4, 0.16)
	b.ink(C_SNOW, SNOW, 0.0)
	b.blob(Vector3(0, 0.02, 0), Vector3(0.80, 0.26, 0.76), Basis.IDENTITY, 11, 5, 0.08, -0.05)
	_bush = b.build(ArrayMesh.new(), prop_mat())
	return _bush
