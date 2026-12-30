class_name VegLod
extends Node3D
## Cây, dừa, bụi quét ảnh (assets/nature/trees, dựng bằng tools/nature/) với ba mức chi tiết:
##   gần  (~8 nghìn tam giác, chỉ vài chục mét quanh máy quay), vừa (~1 nghìn), xa = một tấm ảnh 24 góc nhìn.
## Đảo và lục địa chỉ khai "cây loài này đứng ở đây" (add): tấm ảnh xa vẽ theo ô của họ, còn bản gần / vừa / bóng đổ do nút này gom
## lại quanh máy quay mỗi khi đi được vài mét, ở luồng phụ, rồi nạp lên GPU rải vài khung vào bộ nút dự phòng và đổi bộ một lượt.
## Đổi mức bằng chấm tan trong shader (shaders/veg.gdshaderinc) nên không thấy nhảy hình.

enum { TREE, OAK, PALM, BUSH, OLIVE, CYPRESS, PINE, HEATH }
const DIR := "res://assets/nature/trees/"
## Loài: tên file, bộ ảnh lá, vỏ (dừa dùng chung một bộ), h / r = cao, bán kính tán (đơn vị mô hình), t = bán kính thân ở tầm ngực, k = tỉ lệ thêm,
## hue = kéo sắc lá (tuyến tính): ảnh quét ngả ô-liu, lá vùng nhiệt đới đang mùa phải xanh hơn. Bản gần và ảnh xa nhân cùng một số.
const SP := [
	{"n": "la_rong", "hue": Vector3(0.76, 0.98, 0.80), "h": 1.40, "r": 0.7102, "t": 0.062, "k": 1.0, "branch": true, "fine": true},
	{"n": "la_nghieng", "hue": Vector3(0.74, 0.97, 0.80), "h": 1.40, "r": 1.2917, "t": 0.080, "k": 0.92, "branch": true, "fine": true},
	{"n": "la_tron", "h": 1.40, "r": 0.8831, "t": 0.032, "k": 1.12, "branch": true, "fine": true},
	{"n": "phuong", "hue": Vector3(0.80, 1.0, 0.82), "h": 1.40, "r": 0.8963, "t": 0.085, "k": 1.35, "branch": true, "cov": 0.10},
	{"n": "linh_sam_a", "h": 1.40, "r": 0.2453, "t": 0.022, "k": 2.1, "branch": true, "back": 0.35, "cov": 0.14},
	{"n": "linh_sam_b", "h": 1.40, "r": 0.3017, "t": 0.030, "k": 1.7, "branch": true, "back": 0.35, "cov": 0.14},
	{"n": "thong_a", "h": 1.40, "r": 0.3209, "t": 0.018, "k": 1.6, "branch": true, "back": 0.35, "cov": 0.14},
	{"n": "thong_b", "h": 1.40, "r": 0.4405, "t": 0.022, "k": 1.25, "branch": true, "back": 0.35, "cov": 0.14},
	{"n": "dua_a", "hue": Vector3(0.68, 1.0, 0.66), "tex": "dua", "h": 1.4684, "r": 0.8324, "t": 0.030, "k": 1.08, "back": 0.42},
	{"n": "dua_b", "hue": Vector3(0.68, 1.0, 0.66), "tex": "dua", "h": 1.379, "r": 1.0424, "t": 0.030, "k": 1.05, "back": 0.42},
	{"n": "dua_c", "hue": Vector3(0.68, 1.0, 0.66), "tex": "dua", "h": 1.2438, "r": 0.789, "t": 0.033, "k": 1.0, "back": 0.42},
	{"n": "bui_a", "h": 0.4437, "r": 0.2764, "t": 0.0, "k": 1.0, "bush": true, "alone": 0},
	{"n": "bui_b", "h": 0.7301, "r": 0.345, "t": 0.0, "k": 0.72, "bush": true},
	{"n": "bui_d", "h": 1.0765, "r": 0.3675, "t": 0.0, "k": 0.56, "bush": true, "tint": 0.62, "back": 0.45},
	# AS1: loài của hai đảo tây bắc, bắc. Dùng lại mô hình quét có sẵn, đổi sắc lá và dáng ("slim" = bóp bề ngang; "r" đã kể slim).
	{"n": "la_tron", "hue": Vector3(0.98, 0.94, 1.28), "h": 1.40, "r": 0.8831, "t": 0.050, "k": 0.62, "branch": true, "fine": true},        # ô liu: thấp, lá xám bạc
	{"n": "linh_sam_a", "hue": Vector3(0.74, 0.80, 0.72), "h": 1.40, "r": 0.1570, "slim": 0.64, "t": 0.022, "k": 1.45, "branch": true, "back": 0.30, "cov": 0.14},        # bách: cột lá hẹp, sẫm
	{"n": "thong_b", "hue": Vector3(0.92, 0.92, 0.88), "h": 1.40, "r": 0.4405, "t": 0.026, "k": 0.72, "branch": true, "back": 0.35, "cov": 0.14},        # thông lùn vì gió
	{"n": "bui_a", "hue": Vector3(1.55, 0.74, 2.1), "h": 0.4437, "r": 0.2764, "t": 0.0, "k": 0.62, "bush": true, "alone": 0},        # thạch nam: bụi lúp xúp ngả tím nâu
	{"n": "bui_b", "hue": Vector3(1.25, 0.70, 1.6), "h": 0.7301, "r": 0.345, "t": 0.0, "k": 0.40, "bush": true},
]
const N_FLOAT := 16                        # một cây: 12 số vị trí + 4 số riêng (tuyết, sắc, úa, trống)
const NEAR := [14.0, 24.0, 34.0]           # theo mức đồ hoạ: bản gần tới đây
const MID := [46.0, 70.0, 95.0]            # bản vừa tới đây, xa hơn là ảnh
const SHADOW := [40.0, 75.0, 110.0]
const BUSH_K := 0.55                       # bụi thấp nên đổi mức sớm hơn
const STEP := 6.0                          # đi quá chừng này thì gom lại
const GRID := 128.0
const SECT := 4

static var _inst: VegLod
static var _mats := {}                     # loài*10 + mức -> [vật liệu lá, vật liệu gỗ]
static var _meshes := {}
static var _far := {}                      # loài -> mesh tấm ảnh xa
static var _all_mats: Array[ShaderMaterial] = []

var _grid := {}                            # Vector2i -> Array các lô {sp, buf, owner, x, z, r}
var _banks := [{}, {}]                     # khoá loài*100 + mức*10 + góc phần tư -> MultiMeshInstance3D
var _bank := 0
var _task := -1
var _out := {}
var _queue: Array = []                     # khoá còn phải nạp vào bộ dự phòng
var _center := Vector3(1e9, 0, 0)
var _next := Vector3.ZERO
var _dirty := false
var _zoom := 1.0
var _q := -1
var _wind := -1.0
var _wt := 0.0
var stats := {"gather_ms": 0.0, "apply_ms": 0.0, "near": 0, "mid": 0}


# ---------- Chọn loài ----------

## Loại cây theo tên model cũ (Kenney), -1 = không phải cây.
static func kind_of(model: String) -> int:
	if model.begins_with("tree_palm"):
		return PALM
	if model.begins_with("tree_"):
		return OAK if model.ends_with("_dark") or model.contains("tall") else TREE
	if model.begins_with("plant_bush"):
		return BUSH
	return -1


static func _h(x: float, z: float, s: float) -> float:
	var v := sin(floorf(x * 4.0) * 12.9898 + floorf(z * 4.0) * 78.233 + s * 37.719) * 43758.5453
	return v - floorf(v)


## Loài mọc ở điểm (x, z) toàn cục, độ cao h. cold: đảo tuyết. Cùng chỗ luôn ra cùng loài; từng khoảnh ~45 m có một loài trội. Gọi được từ luồng phụ.
static func pick(kind: int, x: float, z: float, h: float, cold := false) -> int:
	var a := _h(x, z, 1.0)
	match kind:
		PALM:
			return 8 if a < 0.42 else (9 if a < 0.72 else 10)
		BUSH:
			return 11 if a < 0.40 else (12 if a < 0.68 else 13)
		OLIVE:
			return 14
		CYPRESS:
			return 15
		PINE:
			return 16 if a < 0.72 else 7
		HEATH:
			return 17 if a < 0.62 else (18 if a < 0.86 else 12)
	if cold or h > 118.0 + a * 40.0:
		var c := _h(x, z, 2.0)
		return 4 if c < 0.26 else (5 if c < 0.55 else (6 if c < 0.78 else 7))
	var cell := _h(floorf(x / 45.0) * 7.0, floorf(z / 45.0) * 7.0, 3.0)
	var t := cell if a < 0.6 else _h(x, z, 4.0)
	if kind == OAK:
		return 3 if t < 0.45 else (0 if t < 0.75 else 2)
	return 0 if t < 0.34 else (1 if t < 0.54 else (2 if t < 0.80 else 3))


## Bán kính va chạm của thân (m) ở tỉ lệ s, đã kể tỉ lệ riêng của loài.
static func trunk_r(sp: int, s: float) -> float:
	return clampf(snappedf(float(SP[sp]["t"]) * s * float(SP[sp]["k"]) + 0.06, 0.05), 0.25, 0.8)


## Ghi thêm một cây vào mảng thường (kiểu tham chiếu) out, 16 số một cây.
static func put(out: Array, sp: int, at: Vector3, yaw: float, s: float, snow := 0.0, dry := 0.25) -> void:
	var k := s * float(SP[sp]["k"])
	var kx := k * float(SP[sp].get("slim", 1.0))
	var cy := cos(yaw) * kx
	var sy := sin(yaw) * kx
	out.append_array([cy, 0.0, sy, at.x, 0.0, k, 0.0, at.y, -sy, 0.0, cy, at.z, snow, _h(at.x * 3.1, at.z * 2.7, 5.0), dry, 0.0])


static func put_xf(out: Array, sp: int, xf: Transform3D, snow := 0.0, dry := 0.25) -> void:
	var k := float(SP[sp]["k"])
	var b := xf.basis
	if SP[sp].has("slim"):
		b = b * Basis.from_scale(Vector3(SP[sp]["slim"], 1.0, SP[sp]["slim"]))
	var o := xf.origin
	out.append_array([b.x.x * k, b.y.x * k, b.z.x * k, o.x, b.x.y * k, b.y.y * k, b.z.y * k, o.y, b.x.z * k, b.y.z * k, b.z.z * k, o.z,
		snow, _h(o.x * 3.1, o.z * 2.7, 5.0), dry, 0.0])


# ---------- Tài nguyên ----------

static func _mat(sp: int, lod: int) -> Array:
	var key := sp * 10 + lod
	if _mats.has(key):
		return _mats[key]
	var d: Dictionary = SP[sp]
	var nm := str(d["n"])
	var tx := str(d.get("tex", nm))
	var leaf := ShaderMaterial.new()
	leaf.shader = load("res://shaders/tree_leaf.gdshader")
	leaf.set_shader_parameter("tex", load(DIR + tx + "_leaf.webp"))
	leaf.set_shader_parameter("tex_n", load(DIR + tx + "_leaf_n.jpg"))
	leaf.set_shader_parameter("lod", lod)
	leaf.set_shader_parameter("back", float(d.get("back", 0.75)))
	leaf.set_shader_parameter("cov", float(d.get("cov", 0.30)))
	leaf.set_shader_parameter("fine", bool(d.get("fine", false)) and (lod == 0 or lod == 3))
	var tint := float(d.get("tint", 1.0))
	leaf.set_shader_parameter("tint", (d.get("hue", Vector3.ONE) as Vector3) * tint)
	var wood := ShaderMaterial.new()
	wood.shader = load("res://shaders/tree_wood.gdshader")
	wood.set_shader_parameter("lod", lod)
	if ResourceLoader.exists(DIR + tx + "_trunk.jpg"):
		wood.set_shader_parameter("trunk", load(DIR + tx + "_trunk.jpg"))
		wood.set_shader_parameter("trunk_n", load(DIR + tx + "_trunk_n.jpg"))
	if bool(d.get("branch", false)):
		wood.set_shader_parameter("branch", load(DIR + tx + "_branch.jpg"))
	_mats[key] = [leaf, wood]
	_all_mats.append(leaf)
	_all_mats.append(wood)
	return _mats[key]


## Lưới của loài ở một mức (0 gần, 1 vừa, 2 đổ bóng, 3 = bản gần đứng riêng, 4 = bản vừa đứng riêng), mỗi mức một bộ vật liệu.
static func mesh(sp: int, lod: int) -> ArrayMesh:
	var key := sp * 10 + lod
	if _meshes.has(key):
		return _meshes[key]
	var path := "%s%s_%d.res" % [DIR, SP[sp]["n"], 0 if lod == 0 or lod == 3 else 1]
	# Mỗi mức một bản lưới riêng vì vật liệu gắn theo mặt lưới (MultiMeshInstance3D không ghi đè theo từng mặt được).
	var m: ArrayMesh = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var mats := _mat(sp, mini(lod, 3))
	for i in m.get_surface_count():
		m.surface_set_material(i, mats[1] if m.surface_get_name(i) == "wood" else mats[0])
	_meshes[key] = m
	return m


static func far_mesh(sp: int) -> ArrayMesh:
	if _far.has(sp):
		return _far[sp]
	var d: Dictionary = SP[sp]
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0.5, 0), Vector3(0.5, 0.5, 0), Vector3(0.5, -0.5, 0), Vector3(-0.5, -0.5, 0)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var r := float(d["r"])
	m.custom_aabb = AABB(Vector3(-r, -0.1, -r), Vector3(r * 2.0, float(d["h"]) + 0.2, r * 2.0))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tree_far.gdshader")
	mat.set_shader_parameter("tex", load(DIR + str(d["n"]) + "_far.webp"))
	mat.set_shader_parameter("tex_n", load(DIR + str(d["n"]) + "_far_n.jpg"))
	mat.set_shader_parameter("tree_h", float(d["h"]))
	mat.set_shader_parameter("tree_r", r)
	mat.set_shader_parameter("back", float(d.get("back", 0.75)))
	mat.set_shader_parameter("tint", d.get("hue", Vector3.ONE))
	mat.set_shader_parameter("gain", (0.56 if d.has("tex") else 0.70) * float(d.get("tint", 1.0)))
	m.surface_set_material(0, mat)
	_all_mats.append(mat)
	mat.set_meta("sp", sp)
	_far[sp] = m
	return m


## Nạp sẵn mọi loài (gọi lúc nạp trận) để lúc chơi không khựng.
static func warm() -> void:
	for sp in SP.size():
		far_mesh(sp)
		for lod in 3:
			mesh(sp, lod)


# ---------- Khai cây ----------

static func instance(from: Node) -> VegLod:
	if is_instance_valid(_inst) and not _inst.is_queued_for_deletion():
		return _inst
	_inst = VegLod.new()
	_inst.name = "VegLod"
	var tree := from.get_tree() if from.is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	host.add_child.call_deferred(_inst)
	return _inst


static func _world_pos(n: Node3D) -> Vector3:
	if n.is_inside_tree():
		return n.global_position
	var p := Vector3.ZERO
	var c: Node = n
	while c is Node3D:
		p += (c as Node3D).position
		c = c.get_parent()
	return p


## Khai một lô cây cùng loài. buf: 16 số một cây, toạ độ theo gốc `at` (cục bộ trong owner). far_end: thấy ảnh xa tới đâu.
## Lô tự hết hiệu lực khi owner bị xoá hay ẩn. near = false: chỉ có ảnh xa (rừng chân trời).
static func add(owner: Node3D, at: Vector3, sp: int, buf: PackedFloat32Array, far_end: float, near := true) -> MultiMeshInstance3D:
	var n := buf.size() / N_FLOAT
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = far_mesh(sp)
	mm.instance_count = n
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = far_end
	mi.visibility_range_end_margin = 40.0
	owner.add_child(mi)
	var me := instance(owner)
	if not near:
		return mi
	var o := _world_pos(owner) + at
	var w := buf.duplicate()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in range(0, w.size(), N_FLOAT):
		w[i + 3] += o.x
		w[i + 7] += o.y
		w[i + 11] += o.z
		lo = Vector2(minf(lo.x, w[i + 3]), minf(lo.y, w[i + 11]))
		hi = Vector2(maxf(hi.x, w[i + 3]), maxf(hi.y, w[i + 11]))
	var c := (lo + hi) * 0.5
	var key := Vector2i(floori(c.x / GRID), floori(c.y / GRID))
	if not me._grid.has(key):
		me._grid[key] = []
	(me._grid[key] as Array).append({"sp": sp, "buf": w, "owner": weakref(mi), "x": c.x, "z": c.y, "r": (hi - lo).length() * 0.5})
	if Vector2(me._center.x, me._center.z).distance_to(c) < 260.0 + (hi - lo).length() * 0.5:
		me._dirty = true
	return mi


# ---------- Gom quanh máy quay ----------

func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_wt -= delta
	if _wt <= 0.0:
		_wt = 0.25
		var w: float = Waves.get("wind")
		if absf(w - _wind) > 0.015:
			_wind = w if _wind < 0.0 else lerpf(_wind, w, 0.25)
			for m: ShaderMaterial in _all_mats:
				m.set_shader_parameter("wind", _wind)
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_queue = _out.keys()
		for k: int in _banks[1 - _bank]:
			if not _out.has(k):
				_queue.append(k)
	if not _queue.is_empty():
		_apply()
		return
	var z := tan(deg_to_rad(37.5)) / tan(deg_to_rad(clampf(cam.fov, 5.0, 100.0) * 0.5))
	z = 1.0 if z < 1.3 else (1.5 if z < 2.2 else 2.0)
	var at := cam.global_position
	if at.distance_squared_to(_center) < STEP * STEP and not _dirty and z == _zoom and _q == Settings.quality:
		return
	_zoom = z
	_q = Settings.quality
	_start(at)


func _radii() -> Array:
	var q := clampi(_q, 0, 2)
	return [float(NEAR[q]) * _zoom, float(MID[q]) * minf(_zoom, 1.6), float(SHADOW[q])]


func _start(at: Vector3) -> void:
	_dirty = false
	_next = at
	var r := _radii()
	var reach := float(r[1]) + STEP * 2.0 + 4.0
	var list: Array = []
	var c := Vector2i(floori(at.x / GRID), floori(at.z / GRID))
	var span := ceili((reach + 180.0) / GRID)
	for gz in range(-span, span + 1):
		for gx in range(-span, span + 1):
			var k := c + Vector2i(gx, gz)
			var arr: Variant = _grid.get(k)
			if arr == null:
				continue
			for i in range((arr as Array).size() - 1, -1, -1):
				var e: Dictionary = arr[i]
				var o: Variant = (e["owner"] as WeakRef).get_ref()
				if o == null:
					(arr as Array).remove_at(i)
					continue
				if Vector2(float(e["x"]) - at.x, float(e["z"]) - at.z).length() > reach + float(e["r"]):
					continue
				if (o as Node3D).is_inside_tree() and (o as Node3D).is_visible_in_tree():
					list.append(e)
			if (arr as Array).is_empty():
				_grid.erase(k)
	_task = WorkerThreadPool.add_task(_gather.bind(at, list, r), true, "veg_lod")


## Luồng phụ: chia cây vào từng mức, từng góc phần tư quanh điểm at.
func _gather(at: Vector3, list: Array, r: Array) -> void:
	var t0 := Time.get_ticks_usec()
	var acc := {}
	var n0 := 0
	var n1 := 0
	for e: Dictionary in list:
		var sp: int = e["sp"]
		var bk := BUSH_K if SP[sp].has("bush") else 1.0
		var r0 := float(r[0]) * bk + STEP + 3.0
		var r1 := float(r[1]) * bk + STEP + 3.0
		var rs := float(r[2]) * bk
		var buf: PackedFloat32Array = e["buf"]
		for i in range(0, buf.size(), N_FLOAT):
			var dx := buf[i + 3] - at.x
			var dz := buf[i + 11] - at.z
			var d := dx * dx + dz * dz
			if d > r1 * r1 and d > rs * rs:
				continue
			var q := (1 if dx > 0.0 else 0) + (2 if dz > 0.0 else 0)
			var row := buf.slice(i, i + N_FLOAT)
			if d < r0 * r0:
				_push(acc, sp * 100 + q, row)
				n0 += 1
			if d < r1 * r1:
				_push(acc, sp * 100 + 10 + q, row)
				n1 += 1
			if d < rs * rs:
				_push(acc, sp * 100 + 20 + q, row)
	var out := {}
	for k: int in acc:
		var a := PackedFloat32Array(acc[k])
		var d2: Dictionary = SP[k / 100]
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		var s := 0.0
		for i in range(0, a.size(), N_FLOAT):
			var p := Vector3(a[i + 3], a[i + 7], a[i + 11])
			lo = lo.min(p)
			hi = hi.max(p)
			s = maxf(s, a[i + 5])
		var rr := float(d2["r"]) * s + 0.6
		lo -= Vector3(rr, 0.5, rr)
		hi += Vector3(rr, float(d2["h"]) * s + 0.8, rr)
		# Đệm lên cỡ chẵn để ít phải cấp lại bộ nhớ GPU.
		var n := a.size() / N_FLOAT
		var cap := maxi(8, nearest_po2(n))
		a.resize(cap * N_FLOAT)
		out[k] = [a, n, cap, AABB(lo, hi - lo)]
	_out = out
	stats["near"] = n0
	stats["mid"] = n1
	stats["gather_ms"] = (Time.get_ticks_usec() - t0) / 1000.0


static func _push(acc: Dictionary, k: int, row: PackedFloat32Array) -> void:
	if not acc.has(k):
		acc[k] = []
	(acc[k] as Array).append_array(row)


## Nạp dần vào bộ dự phòng (tối đa ~1 ms mỗi khung), xong thì đổi bộ và báo tâm mới cho shader trong cùng một khung.
func _apply() -> void:
	var t0 := Time.get_ticks_usec()
	var bank: Dictionary = _banks[1 - _bank]
	while not _queue.is_empty():
		var k: int = _queue.pop_back()
		var mi: MultiMeshInstance3D = bank.get(k)
		if not _out.has(k):
			(mi.get_meta("use") as Array)[0] = false
			continue
		var o: Array = _out[k]
		if mi == null:
			mi = MultiMeshInstance3D.new()
			mi.visible = false
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = mesh(k / 100, (k / 10) % 10)
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if (k / 10) % 10 == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.set_meta("use", [true])
			add_child(mi)
			bank[k] = mi
		var m2 := mi.multimesh
		if m2.instance_count != int(o[2]):
			m2.visible_instance_count = -1
			m2.instance_count = int(o[2])
		m2.buffer = o[0]
		m2.visible_instance_count = int(o[1])
		m2.custom_aabb = o[3]
		(mi.get_meta("use") as Array)[0] = true
		if Time.get_ticks_usec() - t0 > 1000:
			break
	if not _queue.is_empty():
		return
	for k2: int in _banks[_bank]:
		(_banks[_bank][k2] as Node3D).visible = false
	_bank = 1 - _bank
	for k3: int in bank:
		(bank[k3] as Node3D).visible = bool(((bank[k3] as Node).get_meta("use") as Array)[0])
	_center = _next
	var r := _radii()
	for sp in SP.size():
		var bk := BUSH_K if SP[sp].has("bush") else 1.0
		var v := Vector4(float(r[0]) * bk, float(r[1]) * bk, float(r[0]) * bk + STEP + 3.0, float(r[1]) * bk + STEP + 3.0)
		for lod in 2:
			if _mats.has(sp * 10 + lod):
				for m: ShaderMaterial in _mats[sp * 10 + lod]:
					m.set_shader_parameter("lod_c", _center)
					m.set_shader_parameter("lod_r", v)
		if _far.has(sp):
			var fm := (_far[sp] as ArrayMesh).surface_get_material(0) as ShaderMaterial
			fm.set_shader_parameter("lod_c", _center)
			fm.set_shader_parameter("lod_r", v)
	stats["apply_ms"] = (Time.get_ticks_usec() - t0) / 1000.0


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _inst == self:
		_inst = null
	# Ván sau bắt đầu lại từ ảnh xa cho tới khi gom xong.
	for m: ShaderMaterial in _all_mats:
		m.set_shader_parameter("lod_c", Vector3(1e9, 0, 0))


# ---------- Bóng tán trên mặt đất, va chạm thân ----------

static var _cyl := {}


static func trunk_shape(r: float) -> CylinderShape3D:
	if not _cyl.has(r):
		var c := CylinderShape3D.new()
		c.radius = r
		c.height = 3.0
		_cyl[r] = c
	return _cyl[r]


## Rải độ che tán của các cây (mảng 16 số / cây, toạ độ gốc ở tâm lưới) lên lưới đỉnh (w cột, bước sx / sz, góc -hx, -hz).
## base: độ che nền từng đỉnh (rừng rậm). edge > 0: tán gần mép lưới nhạt dần để hai ô kề nhau không lộ đường ranh. Gọi được từ luồng phụ.
static func canopy(groups: Dictionary, base: PackedFloat32Array, w: int, sx: float, sz: float, hx: float, hz: float, edge := 0.0) -> PackedByteArray:
	var v := base.duplicate()
	var rows := v.size() / w
	for sp: int in groups:
		if SP[sp].has("bush"):
			continue
		var a: Array = groups[sp]
		var rk := float(SP[sp]["r"])
		var power := 0.5 if sp >= 8 and sp < 11 else 0.85        # tán dừa thưa
		for i in range(0, a.size(), N_FLOAT):
			var x := float(a[i + 3])
			var z := float(a[i + 11])
			var r := rk * float(a[i + 5]) * 0.95 + 0.8
			var p := power
			if edge > 0.0:
				p *= clampf(minf(hx - absf(x), hz - absf(z)) / edge, 0.0, 1.0)
			var i0 := maxi(0, ceili((x - r + hx) / sx))
			var i1 := mini(w - 1, floori((x + r + hx) / sx))
			var j0 := maxi(0, ceili((z - r + hz) / sz))
			var j1 := mini(rows - 1, floori((z + r + hz) / sz))
			for j in range(j0, j1 + 1):
				for k in range(i0, i1 + 1):
					var dx := (k * sx - hx - x) / r
					var dz := (j * sz - hz - z) / r
					var d := dx * dx + dz * dz
					if d < 1.0:
						var q := j * w + k
						v[q] = 1.0 - (1.0 - v[q]) * (1.0 - p * (1.0 - d * 0.7))
	var out := PackedByteArray()
	out.resize(v.size() * 4)
	for i2 in v.size():
		out[i2 * 4] = int(clampf(v[i2], 0.0, 1.0) * 255.0)
	return out


## Nối thêm giá trị cho các đỉnh váy mép ô (skirt: đỉnh gốc của từng đỉnh váy).
static func with_skirt(shade: PackedByteArray, skirt: PackedInt32Array) -> PackedByteArray:
	var out := shade.duplicate()
	var b := out.size()
	out.resize(b + skirt.size() * 4)
	for i in skirt.size():
		out[b + i * 4] = shade[skirt[i] * 4]
	return out


const CUSTOM_FMT := Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
