class_name GrassField
extends Node3D
## Thảm cỏ quanh camera: chia ô vuông, mỗi ô một MultiMesh các bụi cỏ, dựng dần khi lại gần và bỏ khi ra xa.
## Chỉ mọc ở chỗ mặt đất của đảo đang tô màu cỏ (Island.grass_at), màu bụi lấy theo màu đất nên liền mảng.

const CELL := 16.0
const PER_CELL := 340
const REACH := [0.0, 40.0, 64.0]      # theo mức đồ hoạ: thấp thì tắt

var world: Node
var _cells := {}                      # Vector2i -> MultiMeshInstance3D hoặc null (ô không có cỏ)
var _mesh: ArrayMesh
var _mat: ShaderMaterial
var _t := 0.0


func setup(w: Node) -> void:
	world = w
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/grass.gdshader")
	_mesh = _clump_mesh()


## Một bụi cỏ: chín lá cong. Gốc tối ngọn sáng và gió lay do shader tính theo độ cao.
static func _clump_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x) * rng.randf_range(0.016, 0.028)
		var base := out * rng.randf_range(0.0, 0.14)
		var h := rng.randf_range(0.18, 0.38)
		var mid := base + out * h * 0.18 + Vector3(0, h * 0.62, 0)
		var tip := base + out * h * 0.55 + Vector3(0, h, 0)
		for p: Vector3 in [base - side, base + side, mid + side * 0.65, base - side, mid + side * 0.65, mid - side * 0.65,
				mid - side * 0.65, mid + side * 0.65, tip]:
			st.set_color(Color.WHITE)
			st.set_normal(Vector3.UP)      # sáng đều như mặt đất, khỏi loang lổ theo hướng lá
			st.add_vertex(p)
	return st.commit()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.08
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var reach: float = REACH[clampi(Settings.quality, 0, 2)]
	var at := cam.global_position
	var keep := {}
	if reach > 0.0 and at.y < 60.0:
		var r := int(ceil(reach / CELL))
		var c := Vector2i(int(floor(at.x / CELL)), int(floor(at.z / CELL)))
		var missing: Array = []
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var k := c + Vector2i(dx, dy)
				var mid := Vector2((k.x + 0.5) * CELL, (k.y + 0.5) * CELL)
				var d := mid.distance_to(Vector2(at.x, at.z))
				if d > reach + CELL * 0.5:
					continue
				keep[k] = true
				if not _cells.has(k):
					missing.append([d, k])
		# Ô gần dựng trước; mỗi lượt vài ô có cỏ thôi cho khỏi khựng.
		missing.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
		var built := 0
		for m: Array in missing:
			_cells[m[1]] = _build(m[1], reach)
			if _cells[m[1]] != null:
				built += 1
			if built >= 4:
				break
	for k2: Vector2i in _cells.keys():
		if not keep.has(k2):
			if _cells[k2] != null:
				(_cells[k2] as Node).queue_free()
			_cells.erase(k2)


func _build(k: Vector2i, reach: float) -> MultiMeshInstance3D:
	var origin := Vector3(k.x * CELL, 0.0, k.y * CELL)
	var isl: Object = null
	for i: Island in world.get("islands"):
		if bool(i.def.get("main", false)):
			continue      # điểm trên lục địa: cỏ theo lưới lục địa
		var d := Vector2(origin.x + CELL * 0.5 - i.position.x, origin.z + CELL * 0.5 - i.position.z).length()
		if d < i.radius * 1.1 + CELL:
			isl = i
			break
	if isl == null:
		var ml: Variant = world.get("mainland")
		if ml != null and (ml as Mainland).sdist(origin.x + CELL * 0.5, origin.z + CELL * 0.5) > -CELL * 2.0:
			isl = ml
	if isl == null:
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var xfs: Array = []
	var cols: Array = []
	for n in PER_CELL:
		var x := origin.x + rng.randf() * CELL
		var z := origin.z + rng.randf() * CELL
		var g: Dictionary = isl.call("grass_at", x, z)
		if g.is_empty():
			continue
		var s := rng.randf_range(0.75, 1.35)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s))
		xfs.append(Transform3D(basis, Vector3(x - origin.x, float(g.h) - 0.04, z - origin.z)))
		cols.append((g.color as Color) * rng.randf_range(0.9, 1.18))
	if xfs.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _mesh
	mm.instance_count = xfs.size()
	for i2 in xfs.size():
		mm.set_instance_transform(i2, xfs[i2])
		mm.set_instance_color(i2, cols[i2])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = origin
	mi.visibility_range_end = reach + CELL
	add_child(mi)
	return mi
