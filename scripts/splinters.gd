class_name Splinters
extends MultiMeshInstance3D
## Mảnh gỗ / đá văng ra khi đạn trúng: một MultiMesh duy nhất (1 draw call), tối đa CAP mảnh cùng lúc.
## Mảnh bay theo đường đạn và xoay; rơi xuống boong thì nằm theo tàu vài giây rồi teo dần;
## rơi xuống nước thì nổi dập dềnh, trôi một lúc rồi chìm. Không có thân vật lý, không đổ bóng.

const CAP := 260
const WOOD := 0
const STONE := 1

static var _inst: Splinters
static var peak := 0             # số mảnh sống cùng lúc nhiều nhất (cho kịch bản thử)
static var _mesh: ArrayMesh

const FLY := 1
const DECK := 2
const WATER := 3


class Bit:
	var st := 0
	var kind := 0
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var b := Basis.IDENTITY
	var ax := Vector3.UP
	var w := 0.0
	var s := Vector3.ONE
	var t := 0.0
	var life := 5.0
	var ship: Node3D = null
	var lt := Transform3D.IDENTITY
	var col := Color.WHITE


var _bits: Array[Bit] = []
var _next := 0
var _live := 0
var _fresh := false             # vừa phun mảnh mới (khung tới phải chạy dù đang 0 mảnh)


## Bộ mảnh dùng chung (tự tạo dưới parent khi chưa có).
static func pool(parent: Node) -> Splinters:
	if is_instance_valid(_inst) and _inst.is_inside_tree():
		return _inst
	_inst = Splinters.new()
	parent.add_child(_inst)
	return _inst


static func release() -> void:
	_mesh = null
	_inst = null


static func live_count() -> int:
	return _inst._live if is_instance_valid(_inst) else 0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Mảnh văng khắp nơi quanh tàu: hộp hiển thị lớn, khỏi phải tính lại mỗi khung.
	custom_aabb = AABB(Vector3(-1e5, -200, -1e5), Vector3(2e5, 600, 2e5))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _shard_mesh()
	mm.instance_count = CAP
	mm.visible_instance_count = 0
	multimesh = mm
	for i in CAP:
		_bits.append(Bit.new())


## Mảnh ván vỡ: thanh dẹt dài 1 (theo z), rộng 1 (x), dày 1 (y), hai đầu toè nhọn lởm chởm.
static func _shard_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Mặt cắt ngang: lục giác dẹt; hai đầu là chóp lệch tâm.
	var ring: Array[Vector3] = []
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		ring.append(Vector3(cos(a) * 0.5, sin(a) * 0.5, 0.0))
	var z0 := -0.32
	var z1 := 0.36
	var tip0 := Vector3(0.18, 0.05, -0.5)
	var tip1 := Vector3(-0.22, -0.08, 0.5)
	var uv_l := 1.0
	for k in 6:
		var a0 := ring[k]
		var a1 := ring[(k + 1) % 6]
		var p00 := a0 + Vector3(0, 0, z0 + (0.06 if k % 2 == 0 else -0.08))
		var p01 := a1 + Vector3(0, 0, z0 + (0.06 if k % 2 == 1 else -0.08))
		var p10 := a0 + Vector3(0, 0, z1 + (0.07 if k % 3 == 0 else -0.05))
		var p11 := a1 + Vector3(0, 0, z1 + (0.07 if k % 3 == 1 else -0.05))
		var u0 := float(k) / 6.0
		var u1 := float(k + 1) / 6.0
		_tri(st, p00, p10, p11, Vector2(u0, 0.2), Vector2(u0, 0.8), Vector2(u1, 0.8))
		_tri(st, p00, p11, p01, Vector2(u0, 0.2), Vector2(u1, 0.8), Vector2(u1, 0.2))
		_tri(st, tip0, p00, p01, Vector2((u0 + u1) * 0.5, 0.0), Vector2(u0, 0.2), Vector2(u1, 0.2))
		_tri(st, p10, tip1, p11, Vector2(u0, 0.8), Vector2((u0 + u1) * 0.5, uv_l), Vector2(u1, 0.8))
	st.generate_normals()
	_mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_texture = load("res://assets/polyhaven/hull_detail.jpg")
	m.roughness = 0.85
	m.uv1_scale = Vector3(0.35, 0.6, 1.0)
	m.disable_receive_shadows = true
	_mesh.surface_set_material(0, m)
	return _mesh


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	# Nhìn từ ngoài vào, a -> b -> c đi theo chiều kim đồng hồ (Godot: mặt trước là chiều kim đồng hồ).
	for pair: Array in [[a, ua], [b, ub], [c, uc]]:
		st.set_uv(pair[1])
		st.add_vertex(pair[0])


## Phun n mảnh từ pos theo hướng normal (toàn cục). inward: phần mảnh bắn ngược vào trong (qua boong).
## col_a / col_b: màu sơn và màu gỗ mới vỡ (mảnh lấy ngẫu nhiên giữa hai màu).
func spray(pos: Vector3, normal: Vector3, n: int, col_a: Color, col_b: Color, speed := 1.0, size := 1.0,
		inward := 0.3, kind := WOOD) -> void:
	var nrm := normal.normalized() if normal.length() > 0.01 else Vector3.UP
	for i in n:
		var bit := _take()
		bit.st = FLY
		bit.kind = kind
		bit.t = 0.0
		bit.ship = null
		bit.p = pos + Vector3(randf_range(-0.4, 0.4), randf_range(-0.3, 0.4), randf_range(-0.4, 0.4)) * size
		var d := nrm
		if randf() < inward:
			d = -nrm * 0.6
		d = (d + Vector3(randf_range(-0.8, 0.8), randf_range(0.15, 1.3), randf_range(-0.8, 0.8))).normalized()
		bit.v = d * randf_range(5.0, 15.0) * speed
		bit.b = Basis(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), randf() * TAU)
		bit.ax = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		bit.w = randf_range(6.0, 22.0)
		# Đa số là dăm nhỏ, thỉnh thoảng một mảnh ván lớn.
		var big := randf() < 0.12
		var ln := (randf_range(0.8, 1.7) if big else randf_range(0.18, 0.75)) * size
		if kind == STONE:
			var r := randf_range(0.15, 0.5) * size
			bit.s = Vector3(r, r * randf_range(0.6, 1.0), r * randf_range(0.8, 1.3))
			bit.life = randf_range(1.0, 1.6)
		else:
			bit.s = Vector3(ln * randf_range(0.12, 0.3), ln * randf_range(0.04, 0.09), ln)
			bit.life = randf_range(4.0, 7.0)
		bit.col = col_a.lerp(col_b, randf()) * randf_range(0.85, 1.12)
		bit.col.a = 1.0
	_fresh = true
	peak = maxi(peak, _count_live())


## Thanh ván dài bật ra khỏi thân (AA7): to, lộn chậm, bay vồng lên rồi rơi xuống biển / xuống boong.
func planks(pos: Vector3, normal: Vector3, n: int, col_a: Color, col_b: Color, speed := 1.0, size := 1.0) -> void:
	var nrm := normal.normalized() if normal.length() > 0.01 else Vector3.UP
	for i in n:
		var bit := _take()
		bit.st = FLY
		bit.kind = WOOD
		bit.t = 0.0
		bit.ship = null
		bit.p = pos + Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.6), randf_range(-0.6, 0.6)) * size
		var d := (nrm + Vector3(randf_range(-0.7, 0.7), randf_range(0.5, 1.4), randf_range(-0.7, 0.7))).normalized()
		bit.v = d * randf_range(6.0, 13.0) * speed
		bit.b = Basis(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), randf() * TAU)
		bit.ax = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		bit.w = randf_range(3.0, 10.0)
		bit.s = Vector3(randf_range(0.2, 0.38), randf_range(0.07, 0.12), randf_range(1.3, 2.6)) * Vector3(1.0, 1.0, size)
		bit.life = randf_range(6.0, 10.0)
		bit.col = col_a.lerp(col_b, randf()) * randf_range(0.85, 1.12)
		bit.col.a = 1.0
	_fresh = true
	peak = maxi(peak, _count_live())


func _take() -> Bit:
	for k in CAP:
		var i := (_next + k) % CAP
		if _bits[i].st == 0:
			_next = (i + 1) % CAP
			return _bits[i]
	# Đầy: lấy mảnh già nhất ở vòng kế tiếp.
	var b := _bits[_next]
	_next = (_next + 1) % CAP
	return b


func _count_live() -> int:
	var n := 0
	for b: Bit in _bits:
		if b.st != 0:
			n += 1
	return n


func _process(delta: float) -> void:
	if _live == 0 and not _fresh:
		return
	_fresh = false
	var ships: Array = []
	for n: Node in get_tree().get_nodes_in_group("ships"):
		var sh := n as Ship
		if sh != null and not sh.sinking and is_instance_valid(sh.visual):
			ships.append([sh, sh.visual.global_transform.affine_inverse()])
	var mm := multimesh
	var out := 0
	for b: Bit in _bits:
		if b.st == 0:
			continue
		b.t += delta
		var shrink := 1.0
		match b.st:
			FLY:
				b.v.y -= 11.0 * delta
				b.v *= 1.0 - 0.6 * delta
				var prev_y := b.p.y
				b.p += b.v * delta
				b.b = b.b.rotated(b.ax, b.w * delta).orthonormalized()
				var wh := Waves.height(b.p.x, b.p.z)
				if b.p.y < wh:
					if b.kind == STONE:
						b.st = 0
						continue
					if b.s.z > 0.6:
						FX.plunk(get_parent(), b.p, b.s.z * 0.5)
					b.st = WATER
					b.t = 0.0
					b.life = randf_range(3.0, 6.0)
					b.v = Vector3(b.v.x, 0.0, b.v.z) * 0.15
					b.w *= 0.1
					b.b = Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, randf_range(-0.2, 0.2))
				elif b.v.y < 0.0 and b.kind == WOOD:
					_try_land(b, ships, prev_y)
				if b.st == FLY and b.t > b.life:
					shrink = clampf(1.0 - (b.t - b.life) / 0.4, 0.0, 1.0)
					if shrink <= 0.0:
						b.st = 0
						continue
			DECK:
				if not is_instance_valid(b.ship) or (b.ship as Ship).sinking:
					b.st = 0
					continue
				var g: Transform3D = (b.ship as Ship).visual.global_transform * b.lt
				b.p = g.origin
				b.b = g.basis.orthonormalized()
				if b.t > b.life:
					shrink = 1.0 - (b.t - b.life) / 0.6
					if shrink <= 0.0:
						b.st = 0
						continue
			WATER:
				b.v *= 1.0 - 0.8 * delta
				b.p += (b.v + Vector3(0.25, 0, 0.1) * Waves.wind) * delta
				var sink := maxf(0.0, b.t - b.life) * 0.35
				b.p.y = Waves.height(b.p.x, b.p.z) - 0.02 - sink
				b.b = b.b.rotated(Vector3.UP, b.w * delta * 0.2)
				if sink > 0.0:
					shrink = 1.0 - sink * 1.6
					if shrink <= 0.0:
						b.st = 0
						continue
		mm.set_instance_transform(out, Transform3D(b.b.scaled_local(b.s * shrink), b.p))
		mm.set_instance_color(out, b.col)
		out += 1
	mm.visible_instance_count = out
	_live = out
	visible = out > 0


## Mảnh đang rơi: chạm mặt boong của tàu nào thì nằm lại trên đó (theo tàu).
func _try_land(b: Bit, ships: Array, _prev_y: float) -> void:
	for pair: Array in ships:
		var sh: Ship = pair[0]
		var dx := b.p.x - sh.global_position.x
		var dz := b.p.z - sh.global_position.z
		if dx * dx + dz * dz > (sh.half_len + 3.0) * (sh.half_len + 3.0):
			continue
		var inv: Transform3D = pair[1]
		var l: Vector3 = inv * b.p
		if absf(l.z) > sh.half_len * 0.93:
			continue
		if absf(l.x) > ShipLayout.deck_half_width(sh.prof, l.z):
			continue
		var fy := ShipLayout.floor_y(sh.prof, l.x, l.z)
		if l.y > fy + 0.05 or l.y < fy - 1.5:
			continue
		b.st = DECK
		b.t = 0.0
		b.ship = sh
		var tilt := Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.FORWARD, randf_range(-0.12, 0.12))
		b.lt = Transform3D(tilt, Vector3(l.x, fy + b.s.y * 0.45, l.z))
		return
