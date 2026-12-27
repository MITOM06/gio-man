class_name ArmsMesh
extends RefCounted
## Bộ dựng hình vũ khí / vỏ / dây đeo / đồ cầm tay: cộng dồn mọi chi tiết vào MỘT bề mặt dùng vật liệu chung
## (shaders/arms.gdshader), nên mỗi món chỉ tốn một lệnh vẽ dù có gỗ, đồng, thép, da.
## Mảng nằm bên CPU, không đọc ngược từ GPU.

const METAL := 0
const WOOD := 1
const LEATHER := 2
const COCK := 3      # mỏ cò đá lửa: shader xoay quanh COCK_PIVOT
const ROD := 4       # que thông nòng: shader giấu được
const COCK_PIVOT := Vector3(0.0, 0.058, 0.0)

## Bảng màu dùng chung: [màu, nhám, kim loại, loại].
const STEEL := [Color(0.66, 0.67, 0.69), 0.30, 0.90, METAL]
const EDGE := [Color(0.80, 0.81, 0.83), 0.20, 0.92, METAL]
const IRON := [Color(0.27, 0.26, 0.26), 0.46, 0.80, METAL]
const BRASS := [Color(0.56, 0.45, 0.26), 0.44, 0.80, METAL]
const WALNUT := [Color(0.33, 0.20, 0.12), 0.58, 0.0, WOOD]
const ASH := [Color(0.47, 0.35, 0.22), 0.72, 0.0, WOOD]
const HIDE := [Color(0.25, 0.155, 0.095), 0.74, 0.0, LEATHER]
const DARK_HIDE := [Color(0.13, 0.095, 0.075), 0.66, 0.0, LEATHER]
const PAPER := [Color(0.80, 0.74, 0.60), 0.92, 0.0, LEATHER]

static var _mat: ShaderMaterial

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()
var bones := PackedInt32Array()       # 4 mỗi đỉnh (chỉ khi rig)
var weights := PackedFloat32Array()
var group := 0                        # nhóm giấu / hiện, xem shader
var rigs: Array = []                  # loft(): xương của từng vòng [[4 chỉ số], [4 trọng số]] (rỗng = không buộc)
var _use: Array = STEEL


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/arms.gdshader")
	return _mat


## Chọn chất liệu cho các khối dựng tiếp theo; kind đè loại (vd mỏ cò là sắt nhưng xoay được).
func use(m: Array, kind := -1, tint := 1.0) -> ArmsMesh:
	var col: Color = m[0]
	_use = [Color(col.r * tint, col.g * tint, col.b * tint), m[1], m[2], m[3] if kind < 0 else kind]
	return self


func _vert(p: Vector3, nn: Vector3, t: Vector2) -> int:
	v.append(p)
	n.append(nn)
	var col: Color = _use[0]
	c.append(Color(col.r, col.g, col.b, float(_use[3]) / 5.0))
	uv.append(t)
	uv2.append(Vector2(float(_use[1]) + 2.0 * group, _use[2]))
	return v.size() - 1


## Mặt tam giác quay về phía out (Godot: mặt trước theo chiều kim đồng hồ).
func _tri(a: int, b: int, d: int, out: Vector3) -> void:
	var f := (v[b] - v[a]).cross(v[d] - v[a])
	if f.dot(out) > 0.0:
		idx.append_array([a, d, b])
	else:
		idx.append_array([a, b, d])


## Nối các vòng (mỗi vòng cùng số điểm, khép kín) thành ống. smooth: pháp tuyến liền; không thì từng mặt phẳng.
func loft(rings: Array, smooth := true, cap0 := true, cap1 := true, inside := false) -> void:
	var m: int = (rings[0] as PackedVector3Array).size()
	var mid: Array[Vector3] = []
	for r: PackedVector3Array in rings:
		var s := Vector3.ZERO
		for p in r:
			s += p
		mid.append(s / m)
	var along := 0.0
	var sgn := -1.0 if inside else 1.0
	var base := v.size()
	if smooth:
		# Pháp tuyến = hướng ra vuông góc với tiếp tuyến vòng và tiếp tuyến dọc.
		for i in rings.size():
			var r: PackedVector3Array = rings[i]
			if i > 0:
				along += mid[i].distance_to(mid[i - 1])
			var a: PackedVector3Array = rings[maxi(i - 1, 0)]
			var b: PackedVector3Array = rings[mini(i + 1, rings.size() - 1)]
			var around := 0.0
			for j in m + 1:
				var k := j % m
				if j > 0:
					around += r[k].distance_to(r[j - 1])
				var tan_r := r[(k + 1) % m] - r[(k + m - 1) % m]
				var tan_l := b[k] - a[k]
				var nn := tan_r.cross(tan_l)
				if nn.length() < 1e-9:
					nn = r[k] - mid[i]
				nn = nn.normalized()
				if nn.dot(r[k] - mid[i]) < 0.0:
					nn = -nn
				_vert(r[k], nn * sgn, Vector2(around, along))
				_bind(i)
		for i in rings.size() - 1:
			for j in m:
				var q0 := base + i * (m + 1) + j
				var q1 := q0 + 1
				var q2 := q0 + m + 1
				var q3 := q2 + 1
				var out := ((v[q0] + v[q1] + v[q2] + v[q3]) * 0.25 - (mid[i] + mid[i + 1]) * 0.5) * sgn
				_tri(q0, q1, q2, out)
				_tri(q1, q3, q2, out)
	else:
		for i in rings.size() - 1:
			var r0: PackedVector3Array = rings[i]
			var r1: PackedVector3Array = rings[i + 1]
			var step := mid[i].distance_to(mid[i + 1])
			var around2 := 0.0
			for j in m:
				var k2 := (j + 1) % m
				var pc := (r0[j] + r0[k2] + r1[j] + r1[k2]) * 0.25
				var fn := (r0[k2] - r0[j]).cross(r1[j] - r0[j])
				if fn.length() < 1e-10:
					fn = (r1[k2] - r1[j]).cross(r1[j] - r0[j])
				fn = fn.normalized()
				if fn.dot(pc - (mid[i] + mid[i + 1]) * 0.5) < 0.0:
					fn = -fn
				fn *= sgn
				var w := r0[j].distance_to(r0[k2])
				var a0 := _vert(r0[j], fn, Vector2(around2, along))
				var a1 := _vert(r0[k2], fn, Vector2(around2 + w, along))
				var a2 := _vert(r1[j], fn, Vector2(around2, along + step))
				var a3 := _vert(r1[k2], fn, Vector2(around2 + w, along + step))
				for e: int in [i, i, i + 1, i + 1]:
					_bind(e)
				_tri(a0, a1, a2, fn)
				_tri(a1, a3, a2, fn)
				around2 += w
			along += step
	if cap0:
		_cap(rings[0], mid[0], mid[0] - mid[1], 0)
	if cap1:
		_cap(rings[-1], mid[-1], mid[-1] - mid[-2], rings.size() - 1)


func _bind(ring_i: int) -> void:
	if not rigs.is_empty():
		var r: Array = rigs[ring_i]
		bones.append_array(r[0])
		weights.append_array(r[1])


func _cap(r: PackedVector3Array, mid: Vector3, out: Vector3, ring_i: int) -> void:
	var nn := (r[1] - r[0]).cross(r[r.size() / 2] - r[0])
	if nn.length() < 1e-10:
		return
	nn = nn.normalized()
	if nn.dot(out) < 0.0:
		nn = -nn
	var m := r.size()
	var c0 := _vert(mid, nn, Vector2.ZERO)
	_bind(ring_i)
	var first := v.size()
	for p in r:
		_vert(p, nn, Vector2(p.distance_to(mid), 0.0))
		_bind(ring_i)
	for j in m:
		_tri(c0, first + j, first + (j + 1) % m, nn)


# ---------- Tiết diện (mặt phẳng XY cục bộ) ----------

static func oval(rx: float, ry: float, seg := 12) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in seg:
		var a := TAU * i / seg
		o.append(Vector2(cos(a) * rx, sin(a) * ry))
	return o


## Chữ nhật vát góc.
static func slab(hx: float, hy: float, bevel: float) -> PackedVector2Array:
	var b := minf(bevel, minf(hx, hy) * 0.98)
	return PackedVector2Array([Vector2(hx, -hy + b), Vector2(hx, hy - b), Vector2(hx - b, hy), Vector2(-hx + b, hy),
		Vector2(-hx, hy - b), Vector2(-hx, -hy + b), Vector2(-hx + b, -hy), Vector2(hx - b, -hy)])


## Đặt tiết diện lên khung xf (Z của xf là hướng dọc).
static func ring(xf: Transform3D, shape: PackedVector2Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	for p in shape:
		o.append(xf * Vector3(p.x, p.y, 0.0))
	return o


## Ống chạy theo đường gấp khúc pts, tiết diện từng điểm (hoặc một tiết diện chung). side = trục X của tiết diện.
func sweep(pts: Array, shapes: Array, smooth := true, side := Vector3.RIGHT, cap0 := true, cap1 := true, inside := false) -> void:
	var rings: Array = []
	for i in pts.size():
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[mini(i + 1, pts.size() - 1)]
		var z := (b - a).normalized()
		var x := (side - z * side.dot(z)).normalized()
		rings.append(ring(Transform3D(Basis(x, z.cross(x), z), pts[i]), shapes[mini(i, shapes.size() - 1)]))
	loft(rings, smooth, cap0, cap1, inside)


## Khối tròn xoay quanh trục Z của xf: profile = [[z, r], ...]; oval_y ép dẹt theo Y.
func lathe(profile: Array, xf := Transform3D.IDENTITY, seg := 14, oval_y := 1.0, smooth := true, inside := false, caps := true) -> void:
	var rings: Array = []
	for p: Array in profile:
		rings.append(ring(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, p[0])), oval(p[1], float(p[1]) * oval_y, seg)))
	loft(rings, smooth, caps, caps, inside)


## Khối hộp vát cạnh, tâm ở pos, xoay rot (rad).
func box(size: Vector3, pos: Vector3, rot := Vector3.ZERO, bevel := 0.0025) -> void:
	var b := minf(bevel, minf(size.x, minf(size.y, size.z)) * 0.3)
	var xf := Transform3D(Basis.from_euler(rot), pos)
	var h := size * 0.5
	var full := slab(h.x, h.y, b)
	var small := slab(h.x - b, h.y - b, b * 0.6)
	var rings: Array = []
	for e: Array in [[-h.z, small], [-h.z + b, full], [h.z - b, full], [h.z, small]]:
		rings.append(ring(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, e[0])), e[1]))
	loft(rings, false)


# ---------- Ghép ----------

## Chép mọi khối của m vào đây qua phép biến hình xf. bone >= 0: buộc cứng vào một xương (chỉ số bind).
func add(m: ArmsMesh, xf := Transform3D.IDENTITY, bone := -1, grp := -1) -> void:
	var base := v.size()
	for i in m.v.size():
		v.append(xf * m.v[i])
		n.append((xf.basis * m.n[i]).normalized())
		var t := m.uv2[i]
		if grp >= 0:
			t.x = fposmod(t.x, 2.0) + 2.0 * grp
		uv2.append(t)
	c.append_array(m.c)
	uv.append_array(m.uv)
	for i in m.idx:
		idx.append(base + i)
	if bone >= 0:
		rig_rest(bone)


## Mọi đỉnh chưa có xương thì buộc cứng vào bone.
func rig_rest(bone: int) -> void:
	for i in range(bones.size() / 4, v.size()):
		bones.append_array([bone, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])


func commit() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	if not bones.is_empty():
		a[Mesh.ARRAY_BONES] = bones
		a[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh.surface_set_material(0, material())
	return mesh
