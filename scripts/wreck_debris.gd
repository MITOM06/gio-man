class_name WreckDebris
extends Node3D
## Mảnh tàu văng lên trời khi tàu nổ (AA8, AH3): mảng ván vỏ, xương sườn, khúc cột / xà, sắt vụn. Mỗi loại một
## MultiMesh (4 draw call). Bay theo đường đạn và lộn vòng, rơi xuống biển bắn nước; gỗ nổi dập dềnh rồi chìm, sắt chìm luôn.

const CAP := 28                   # mỗi loại
const PLANK := 0                  # vài tấm ván vỏ còn dính trên một thanh đà
const RIB := 1                    # khúc xương sườn cong
const SPAR := 2
const IRON := 3

static var _inst: WreckDebris


class Piece:
	var st := 0                   # 0 trống, 1 bay, 2 nổi
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var b := Basis.IDENTITY
	var ax := Vector3.UP
	var w := 0.0
	var s := 1.0
	var t := 0.0
	var life := 7.0


var _mm: Array[MultiMesh] = []
var _bits: Array = []             # [loại][i] -> Piece
var _next := [0, 0, 0, 0]
var _busy := false


static func pool(parent: Node) -> WreckDebris:
	if is_instance_valid(_inst) and _inst.is_inside_tree():
		return _inst
	_inst = WreckDebris.new()
	parent.add_child(_inst)
	return _inst


static func release() -> void:
	_inst = null


static func live_count() -> int:
	var n := 0
	if is_instance_valid(_inst):
		for arr: Array in _inst._bits:
			for q: Piece in arr:
				n += 1 if q.st != 0 else 0
	return n


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	for kind in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh(kind)
		mm.instance_count = CAP
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-1e5, -200, -1e5), Vector3(2e5, 600, 2e5))
		add_child(mi)
		_mm.append(mm)
		var arr: Array = []
		for i in CAP:
			arr.append(Piece.new())
		_bits.append(arr)


## Lưới của một loại, tâm ở gốc.
static func _mesh(kind: int) -> Mesh:
	if kind == PLANK or kind == RIB:
		return _wood_mesh(kind)
	var c := CylinderMesh.new()
	c.top_radius = 0.13 if kind == SPAR else 0.17
	c.bottom_radius = 0.17 if kind == SPAR else 0.27
	c.height = 3.2 if kind == SPAR else 1.5
	c.radial_segments = 8
	c.rings = 1
	var mat2 := StandardMaterial3D.new()
	if kind == SPAR:
		mat2.albedo_color = Color(0.55, 0.40, 0.24)
		mat2.albedo_texture = load("res://assets/polyhaven/hull_detail.jpg")
		mat2.roughness = 0.9
	else:
		mat2.albedo_color = Color(0.09, 0.09, 0.10)
		mat2.metallic = 0.7
		mat2.roughness = 0.45
	c.material = mat2
	return c


## Mảng ván vỏ gãy lởm chởm / khúc xương sườn cong, dựng từ hộp.
static func _wood_mesh(kind: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	if kind == PLANK:
		# Ba tấm ván dài ngắn khác nhau, một đầu xiên, còn đóng trên hai thanh đà.
		for b: Array in [[Vector3(-0.27, 0, 0.12), Vector3(0.25, 0.07, 2.3), 0.03], [Vector3(0, 0, -0.18), Vector3(0.26, 0.07, 1.7), -0.02], [Vector3(0.28, 0, 0.3), Vector3(0.25, 0.07, 1.3), 0.05]]:
			box.size = b[1]
			st.append_from(box, 0, Transform3D(Basis(Vector3.UP, float(b[2])), b[0]))
		for z: float in [-0.35, 0.45]:
			box.size = Vector3(0.86, 0.11, 0.13)
			st.append_from(box, 0, Transform3D(Basis(Vector3.UP, z * 0.2), Vector3(0.02, -0.085, z)))
	else:
		var p := Vector3(0, 0, -1.05)
		var a := 0.5
		for i in 5:
			var dir := Vector3(0, sin(a), cos(a))
			box.size = Vector3(0.19, 0.2 - i * 0.012, 0.5)
			st.append_from(box, 0, Transform3D(Basis(Vector3.RIGHT, -a), p + dir * 0.23))
			p += dir * 0.44
			a -= 0.25
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.40, 0.28, 0.17) if kind == PLANK else Color(0.30, 0.21, 0.13)
	mat.albedo_texture = load("res://assets/polyhaven/hull_detail.jpg")
	mat.uv1_scale = Vector3(1.5, 0.6, 1.0)
	mat.roughness = 0.95
	m.surface_set_material(0, mat)
	return m


func _take(kind: int) -> Piece:
	var arr: Array = _bits[kind]
	for k in CAP:
		var i: int = (_next[kind] + k) % CAP
		if (arr[i] as Piece).st == 0:
			_next[kind] = (i + 1) % CAP
			return arr[i]
	var q: Piece = arr[_next[kind]]
	_next[kind] = (_next[kind] + 1) % CAP
	return q


## Hất n mảnh loại kind lên từ quanh pos (half_w, half_l: nửa bề ngang / dọc chỗ văng, theo basis của tàu).
func launch(kind: int, n: int, pos: Vector3, frame: Basis, half_w: float, half_l: float, power := 1.0) -> void:
	for i in n:
		var q := _take(kind)
		q.st = 1
		q.t = 0.0
		q.life = randf_range(6.0, 11.0)
		var off := frame.x * randf_range(-half_w, half_w) + frame.z * randf_range(-half_l, half_l)
		q.p = pos + off + Vector3.UP * randf_range(0.0, 1.5)
		var out := Vector3(off.x, 0.0, off.z).normalized() + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
		q.v = (out * randf_range(2.0, 11.0) + Vector3.UP * randf_range(9.0, 21.0 if kind != IRON else 15.0)) * power
		q.b = Basis(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), randf() * TAU)
		q.ax = Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)).normalized()
		q.w = randf_range(2.0, 9.0)
		q.s = randf_range(0.75, 1.2)
	_busy = true


func _process(delta: float) -> void:
	if not _busy:
		return
	var alive := false
	for kind in 4:
		var mm := _mm[kind]
		var out := 0
		for q: Piece in _bits[kind]:
			if q.st == 0:
				continue
			q.t += delta
			var y := 0.0
			if q.st == 1:
				q.v.y -= 11.0 * delta
				q.v *= 1.0 - 0.25 * delta
				q.p += q.v * delta
				q.b = q.b.rotated(q.ax, q.w * delta).orthonormalized()
				if q.v.y < 0.0 and q.p.y < Waves.height(q.p.x, q.p.z):
					FX.plunk(get_parent(), q.p, 1.0)
					if kind == IRON:
						q.st = 0
						continue
					q.st = 2
					q.t = 0.0
					q.v = Vector3(q.v.x, 0.0, q.v.z) * 0.2
					# Khúc cột nằm ngang trên mặt nước, ván và xương sườn nằm bẹt, hơi nghiêng.
					q.b = Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5 if kind == SPAR else randf_range(-0.2, 0.2))
				y = q.p.y
			else:
				q.v *= 1.0 - 0.7 * delta
				q.p += (q.v + Vector3(0.25, 0, 0.1) * Waves.wind) * delta
				var sink := maxf(0.0, q.t - q.life) * 0.45
				if sink > 1.6:
					q.st = 0
					continue
				y = Waves.height(q.p.x, q.p.z) + 0.08 - sink
				q.p.y = y
			mm.set_instance_transform(out, Transform3D(q.b.scaled_local(Vector3.ONE * q.s), Vector3(q.p.x, y, q.p.z)))
			out += 1
		mm.visible_instance_count = out
		alive = alive or out > 0
	_busy = alive
