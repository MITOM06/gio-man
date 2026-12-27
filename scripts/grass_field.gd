class_name GrassField
extends Node3D
## Thảm thực vật quanh máy quay: cỏ, hoa, dương xỉ, cây lá to, cành khô, đá cuội.
## Bộ vị trí mẫu của mỗi lớp (MultiMesh theo ô TILE mét) dùng chung cho mọi ô; độ cao đất và "chỗ này mọc gì" nằm trong ba ảnh nhỏ
## (1 điểm = 1 m, cuộn vòng theo toạ độ thế giới) mà shader tự đọc (shaders/cover.gdshaderinc). Đi tới đâu chỉ phải tính thêm các ô mới,
## vài hàng mỗi khung, không dựng lại lưới nào: hết khựng khi chạy qua đồng cỏ, và cỏ dày hơn hẳn cách cũ.
## Đất cho biết chỗ mọc qua cover_prep() / cover_at() của Island, BigIsle, Mainland.

const TILE := 16
const NT := 12
const W := TILE * NT
const REACH := [30.0, 62.0, 84.0]        # theo mức đồ hoạ
const DIR := "res://assets/nature/cover/"
## Các lớp: mesh, loại vật liệu, số bụi một ô, vòng hiện (x..y dần hiện, z..w dần tắt), hệ số to, điều kiện ô (0 cỏ / bãi, 1 tán rừng, 2 sỏi đá), cỡ min max.
const LAYERS := [
	{"id": "gan", "cards": 4, "seg": 2, "n": 1250, "ring": [-9.0, -5.0, 17.0, 25.0], "grow": 1.0, "on": 0, "s": [0.72, 1.25]},
	{"id": "vua", "cards": 3, "seg": 1, "n": 520, "ring": [15.0, 23.0, 40.0, 54.0], "grow": 1.55, "on": 0, "s": [0.8, 1.3]},
	{"id": "xa", "cards": 2, "seg": 1, "n": 190, "ring": [36.0, 50.0, 62.0, 84.0], "grow": 2.3, "on": 0, "s": [0.85, 1.3]},
	{"id": "duong_xi_a", "n": 60, "ring": [-9.0, -5.0, 22.0, 30.0], "on": 1, "s": [0.7, 1.35], "lod": 0, "slot": 0.0},
	{"id": "duong_xi_a", "n": 60, "ring": [20.0, 28.0, 46.0, 62.0], "on": 1, "s": [0.7, 1.35], "lod": 1, "slot": 0.0},
	{"id": "duong_xi_b", "n": 70, "ring": [-9.0, -5.0, 20.0, 32.0], "on": 1, "s": [0.8, 1.5], "lod": 0, "slot": 0.45},
	{"id": "la_to", "n": 26, "ring": [-9.0, -5.0, 26.0, 40.0], "on": 1, "s": [0.8, 1.5], "lod": 0, "slot": 1.1},
	{"id": "mon", "n": 22, "ring": [-9.0, -5.0, 26.0, 40.0], "on": 1, "s": [0.8, 1.6], "lod": 0, "slot": 1.9},
	{"id": "canh_a", "n": 7, "ring": [-9.0, -5.0, 24.0, 34.0], "on": 1, "s": [0.7, 1.7], "lod": 0, "slot": 0.0, "solid": true},
	{"id": "canh_b", "n": 12, "ring": [-9.0, -5.0, 18.0, 26.0], "on": 1, "s": [0.7, 1.5], "lod": 0, "slot": 0.7, "solid": true},
	{"id": "da_nho_a", "n": 26, "ring": [-9.0, -5.0, 20.0, 32.0], "on": 2, "s": [0.25, 1.5], "slot": 0.0, "stone": true},
	{"id": "da_nho_b", "n": 26, "ring": [-9.0, -5.0, 20.0, 32.0], "on": 2, "s": [0.25, 1.3], "slot": 0.9, "stone": true},
	{"id": "da_nho_c", "n": 26, "ring": [-9.0, -5.0, 20.0, 32.0], "on": 2, "s": [0.25, 1.6], "slot": 1.7, "stone": true},
]

var world: Node
var _h := PackedFloat32Array()
var _g := PackedByteArray()
var _a := PackedByteArray()
var _tex_h: ImageTexture
var _tex_g: ImageTexture
var _tex_a: ImageTexture
var _slots := {}                 # Vector2i trong [0, NT) -> {key, ok, part, lo, hi, on: [cỏ, tán, đá]}
var _queue: Array = []           # ô còn phải tính, gần trước
var _job := {}
var _mm: Array = []
var _mats: Array[ShaderMaterial] = []
var _pool: Array = []
var _live := {}                  # Vector3i(ô x, ô z, lớp) -> MultiMeshInstance3D
var _tile := Vector2i(1 << 20, 0)
var _view := Vector3(1e9, 0, 0)
var _q := -1
var _retry := 0.0
var _upload := false
var _dirty := false
var _push_t := 0.0
var _pushers: Array = []
var stats := {"row_us_max": 0.0}


func setup(w: Node) -> void:
	world = w
	name = "GrassField"
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_h.resize(W * W)
	_g.resize(W * W * 4)
	_a.resize(W * W * 4)
	_tex_h = ImageTexture.create_from_image(Image.create_from_data(W, W, false, Image.FORMAT_RF, _h.to_byte_array()))
	_tex_g = ImageTexture.create_from_image(Image.create_from_data(W, W, false, Image.FORMAT_RGBA8, _g))
	_tex_a = ImageTexture.create_from_image(Image.create_from_data(W, W, false, Image.FORMAT_RGBA8, _a))
	for i in LAYERS.size():
		var l: Dictionary = LAYERS[i]
		var m := ShaderMaterial.new()
		var mesh: ArrayMesh
		if l.has("cards"):
			m.shader = load("res://shaders/cover_card.gdshader")
			m.set_shader_parameter("tex", load(DIR + "tham_c.webp"))
			m.set_shader_parameter("grow", float(l["grow"]))
			mesh = _card_mesh(int(l["cards"]), int(l["seg"]))
		elif l.has("stone"):
			m.shader = load("res://shaders/cover_solid.gdshader")
			m.set_shader_parameter("stone", true)
			m.set_shader_parameter("tex", load("res://assets/nature/rocks/%s_c.webp" % l["id"]))
			m.set_shader_parameter("tex_n", load("res://assets/nature/rocks/%s_n.jpg" % l["id"]))
			mesh = ResourceLoader.load("res://assets/nature/rocks/%s.res" % l["id"], "", ResourceLoader.CACHE_MODE_IGNORE)
		else:
			m.shader = load("res://shaders/cover_solid.gdshader" if l.has("solid") else "res://shaders/cover_plant.gdshader")
			m.set_shader_parameter("tex", load(DIR + "tham_%s.webp" % l["id"]))
			mesh = ResourceLoader.load(DIR + "tham_%s_%d.res" % [l["id"], l["lod"]], "", ResourceLoader.CACHE_MODE_IGNORE)
		var r: Array = l["ring"]
		m.set_shader_parameter("ring", Vector4(r[0], r[1], r[2], r[3]))
		m.set_shader_parameter("slot", float(l.get("slot", 0.0)))
		m.set_shader_parameter("f_height", _tex_h)
		m.set_shader_parameter("f_ground", _tex_g)
		m.set_shader_parameter("f_aux", _tex_a)
		m.set_shader_parameter("noise_a", Island._noise_tex(false))
		mesh.surface_set_material(0, m)
		_mats.append(m)
		_mm.append(_pattern(mesh, int(l["n"]), l["s"], i))
		_pool.append([])


## Bộ vị trí mẫu một ô: rải lưới xê dịch (đều mà không thẳng hàng), thứ tự xáo để mức thấp chỉ vẽ một phần.
func _pattern(mesh: Mesh, n: int, sz: Array, k: int) -> MultiMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + k * 17
	var side := ceili(sqrt(float(n)))
	var cells: Array = range(side * side)
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: int = cells[i]
		cells[i] = cells[j]
		cells[j] = t
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		var c: int = cells[i]
		var x := ((c % side) + rng.randf()) / side * TILE - TILE * 0.5
		var z := ((c / side) + rng.randf()) / side * TILE - TILE * 0.5
		var s := rng.randf_range(float(sz[0]), float(sz[1]))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, 0, z)))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	return mm


## Chùm tấm cỏ: mỗi tấm rộng 1, cao 1 (shader nhân cỡ thật), ngả ra ngoài một chút để nhìn từ trên xuống vẫn thấy mặt lá.
static func _card_mesh(cards: int, seg: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31 + cards
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in cards:
		var a := PI * i / cards + rng.randf_range(-0.25, 0.25)
		var rt := Vector3(cos(a), 0, sin(a))
		var out := Vector3(-sin(a), 0, cos(a)) * (1.0 if i % 2 == 0 else -1.0)
		var at := out * rng.randf_range(0.04, 0.16) + rt * rng.randf_range(-0.12, 0.12)
		var lean := rng.randf_range(0.12, 0.30)
		var flip := rng.randf() < 0.5
		var b := v.size()
		for s in seg + 1:
			var y := float(s) / seg
			for e in 2:
				v.append(at + rt * (e - 0.5) + out * lean * y * (0.55 + 0.45 * y) + Vector3(0, y, 0))
				n.append(out)
				uv.append(Vector2((1 - e) if flip else e, 1.0 - y))
		for s2 in seg:
			var q := b + s2 * 2
			idx.append_array(PackedInt32Array([q, q + 2, q + 1, q + 1, q + 2, q + 3]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _slot(k: Vector2i) -> Vector2i:
	return Vector2i(posmod(k.x, NT), posmod(k.y, NT))


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	if _q != Settings.quality:
		_q = Settings.quality
		_set_quality()
	var c := Vector2i(floori(at.x / TILE), floori(at.z / TILE))
	_retry -= delta
	if c != _tile or _retry <= 0.0:
		var far := Vector2(c - _tile).length() > 6.0
		_tile = c
		_retry = 1.0
		_plan(at)
		if far:
			_view = Vector3(1e9, 0, 0)
	# Lấp các ô mới: rải theo khung; vừa tới nơi lạ (chưa có gì quanh chân) thì làm nhanh hơn.
	var t0 := Time.get_ticks_usec()
	var budget := 2600 if _slots.size() < 9 or not _near_ready() else 700
	while (not _job.is_empty() or not _queue.is_empty()) and Time.get_ticks_usec() - t0 < budget:
		if _job.is_empty():
			_begin(_queue.pop_front())
		else:
			_row()
	if _upload:
		_upload = false
		_tex_h.update(Image.create_from_data(W, W, false, Image.FORMAT_RF, _h.to_byte_array()))
		_tex_g.update(Image.create_from_data(W, W, false, Image.FORMAT_RGBA8, _g))
		_tex_a.update(Image.create_from_data(W, W, false, Image.FORMAT_RGBA8, _a))
		_dirty = true
	if _dirty or at.distance_squared_to(_view) > 9.0:
		_dirty = false
		_view = at
		_show(at)
	_feet(delta, at)


func _near_ready() -> bool:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var k := _tile + Vector2i(dx, dz)
			var s: Variant = _slots.get(_slot(k))
			if s == null or s["key"] != k or not s["ok"]:
				return false
	return true


func _set_quality() -> void:
	var q := clampi(_q, 0, 2)
	for i in LAYERS.size():
		var l: Dictionary = LAYERS[i]
		var k: float = [0.45, 0.7, 1.0][q]
		if q == 0 and (l["id"] == "gan" or l["id"] == "mon" or l["id"] == "la_to" or l["id"] == "da_nho_c"):
			k = 0.0
		var r: Array = l["ring"]
		if q == 0 and l["id"] == "vua":
			r = [-9.0, -5.0, 20.0, 30.0]
		_mats[i].set_shader_parameter("ring", Vector4(r[0], r[1], r[2], r[3]))
		(_mm[i] as MultiMesh).visible_instance_count = int(int(l["n"]) * k)
	_tile = Vector2i(1 << 20, 0)
	_view = Vector3(1e9, 0, 0)


## Lập hàng đợi các ô trong tầm mà chưa tính (hoặc lần trước đất chưa dựng xong).
func _plan(at: Vector3) -> void:
	var reach: float = float(REACH[clampi(_q, 0, 2)]) + TILE
	var r := mini(ceili(reach / TILE), NT / 2 - 1)
	var list: Array = []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := _tile + Vector2i(dx, dz)
			var d := Vector2((k.x + 0.5) * TILE - at.x, (k.y + 0.5) * TILE - at.z).length()
			if d > reach + 4.0:
				continue
			var s: Variant = _slots.get(_slot(k))
			if s != null and s["key"] == k and s["ok"] and not s["part"]:
				continue
			if not _job.is_empty() and _job["key"] == k:
				continue
			list.append([d, k])
	list.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	_queue = list.map(func(e: Array) -> Vector2i: return e[1])


func _ground_of(x: float, z: float) -> Object:
	for i: Island in world.get("islands"):
		if bool(i.def.get("main", false)):
			continue      # điểm trên lục địa: theo lưới lục địa
		if Vector2(x - i.position.x, z - i.position.z).length() < i.bound * 1.1 + TILE:
			return i
	var ml: Variant = world.get("mainland")
	if ml != null and (ml as Mainland).sdist(x, z) > -TILE * 2.0:
		return ml
	return null


func _begin(k: Vector2i) -> void:
	var o := Vector2(k.x * TILE, k.y * TILE)
	var g := _ground_of(o.x + TILE * 0.5, o.y + TILE * 0.5)
	var sl := _slot(k)
	var old: Variant = _slots.get(sl)
	if old != null and old["key"] != k:
		_hide(old["key"])
		_slots.erase(sl)
	if g == null:
		_fill_empty(sl)
		_slots[sl] = {"key": k, "ok": true, "part": false, "lo": -99.0, "hi": -99.0, "on": [false, false, false]}
		return
	g.call("cover_prep", o.x + TILE * 0.5, o.y + TILE * 0.5)
	_job = {"key": k, "slot": sl, "o": o, "g": g, "row": 0, "lo": INF, "hi": -INF, "on": [false, false, false], "part": false, "stamp": Island.cov_stamp}


func _fill_empty(sl: Vector2i) -> void:
	for j in TILE:
		var b := ((sl.y * TILE + j) * W + sl.x * TILE)
		for i in TILE:
			_h[b + i] = -99.0
			_g[(b + i) * 4 + 3] = 0
			_a[(b + i) * 4] = 0
			_a[(b + i) * 4 + 1] = 0
			_a[(b + i) * 4 + 2] = 0


func _row() -> void:
	var t0 := Time.get_ticks_usec()
	var o: Vector2 = _job["o"]
	var sl: Vector2i = _job["slot"]
	var j: int = _job["row"]
	var g: Object = _job["g"]
	var on: Array = _job["on"]
	if not is_instance_valid(g):
		_job = {}
		return
	if int(_job["stamp"]) != Island.cov_stamp:
		_job["stamp"] = Island.cov_stamp
		g.call("cover_prep", o.x + TILE * 0.5, o.y + TILE * 0.5)
	var lo: float = _job["lo"]
	var hi: float = _job["hi"]
	var b := (sl.y * TILE + j) * W + sl.x * TILE
	for i in TILE:
		var r: Color = g.call("cover_at", o.x + i, o.y + j)
		var k := b + i
		var k4 := k * 4
		if r.r < -900.0:
			_job["part"] = true
			_h[k] = -99.0
			_g[k4 + 3] = 0
			_a[k4] = 0
			_a[k4 + 1] = 0
			_a[k4 + 2] = 0
			continue
		_h[k] = r.r
		lo = minf(lo, r.r)
		hi = maxf(hi, r.r)
		var c := Island.cov_c
		_g[k4] = int(clampf(c.r, 0.0, 1.0) * 255.0)
		_g[k4 + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
		_g[k4 + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
		_g[k4 + 3] = int(r.g * 255.0)
		_a[k4] = int(r.b * 255.0)
		_a[k4 + 1] = int(r.a * 255.0)
		_a[k4 + 2] = int(Island.cov_stone * 255.0)
		if r.g > 0.03 or r.a > 0.03:
			on[0] = true
			if r.b > 0.1:
				on[1] = true
		if Island.cov_stone > 0.03:
			on[2] = true
	_job["lo"] = lo
	_job["hi"] = hi
	_job["row"] = j + 1
	stats["row_us_max"] = maxf(float(stats["row_us_max"]), Time.get_ticks_usec() - t0)
	if j + 1 >= TILE:
		_slots[sl] = {"key": _job["key"], "ok": true, "part": _job["part"], "lo": lo, "hi": hi, "on": on}
		_job = {}
		_upload = true


## Bật / tắt các lớp theo khoảng cách tới từng ô.
func _show(at: Vector3) -> void:
	var want := {}
	for sl: Vector2i in _slots:
		var s: Dictionary = _slots[sl]
		var on: Array = s["on"]
		if not (on[0] or on[1] or on[2]) or at.y - float(s["hi"]) > 55.0:
			continue
		var k: Vector2i = s["key"]
		# Mép ô cần độ cao của ô kế bên (nội suy): đợi ba ô phía +x, +z tính xong.
		var ready := true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var nb: Variant = _slots.get(_slot(k + d))
			if nb == null or nb["key"] != k + d or not nb["ok"]:
				ready = false
		if not ready:
			continue
		var ox := (k.x + 0.5) * TILE
		var oz := (k.y + 0.5) * TILE
		var dx := absf(ox - at.x)
		var dz := absf(oz - at.z)
		var dn := Vector2(maxf(dx - TILE * 0.5, 0.0), maxf(dz - TILE * 0.5, 0.0)).length()
		var df := Vector2(dx + TILE * 0.5, dz + TILE * 0.5).length()
		for i in LAYERS.size():
			var l: Dictionary = LAYERS[i]
			if not on[int(l["on"])] or (_mm[i] as MultiMesh).visible_instance_count == 0:
				continue
			var r: Vector4 = _mats[i].get_shader_parameter("ring")
			if dn > r.w + 3.0 or df < r.x - 5.0:
				continue
			want[Vector3i(k.x, k.y, i)] = s
	for w: Vector3i in _live.keys():
		if not want.has(w):
			var mi: MultiMeshInstance3D = _live[w]
			mi.visible = false
			(_pool[w.z] as Array).append(mi)
			_live.erase(w)
	for w2: Vector3i in want:
		var s2: Dictionary = want[w2]
		var mi2: MultiMeshInstance3D = _live.get(w2)
		if mi2 == null:
			if (_pool[w2.z] as Array).is_empty():
				mi2 = MultiMeshInstance3D.new()
				mi2.multimesh = _mm[w2.z]
				mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi2)
			else:
				mi2 = (_pool[w2.z] as Array).pop_back()
			_live[w2] = mi2
			mi2.rotation.y = (absi(hash(w2)) % 4) * PI * 0.5
			mi2.visible = true
		var lo: float = s2["lo"]
		mi2.position = Vector3((w2.x + 0.5) * TILE, lo, (w2.y + 0.5) * TILE)
		mi2.custom_aabb = AABB(Vector3(-TILE * 0.5 - 1.0, -0.6, -TILE * 0.5 - 1.0), Vector3(TILE + 2.0, float(s2["hi"]) - lo + 2.4, TILE + 2.0))


func _hide(k: Vector2i) -> void:
	for i in LAYERS.size():
		var w := Vector3i(k.x, k.y, i)
		if _live.has(w):
			var mi: MultiMeshInstance3D = _live[w]
			mi.visible = false
			(_pool[i] as Array).append(mi)
			_live.erase(w)


## Cỏ rạp dưới chân: tám người / ngựa gần máy quay nhất. Danh sách soát 5 lần một giây, vị trí đẩy mỗi khung.
func _feet(delta: float, at: Vector3) -> void:
	_push_t -= delta
	if _push_t <= 0.0:
		_push_t = 0.2
		var near: Array = []
		var seen: Array = []
		seen.append_array(world.get("combatants"))
		for cr: Crowd in world.get("crowds"):
			if is_instance_valid(cr) and cr.isl != null and Vector2(cr.isl.position.x - at.x, cr.isl.position.z - at.z).length() < cr.isl.bound + 60.0:
				seen.append_array(cr.people)
		for n_v: Variant in seen:
			if is_instance_valid(n_v) and n_v is Node3D and (n_v as Node3D).is_inside_tree():
				var d := (n_v as Node3D).global_position.distance_squared_to(at)
				if d < 900.0:
					near.append([d, n_v])
		near.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
		_pushers = near.slice(0, 8).map(func(e: Array) -> Variant: return e[1])
	var a: Array[Vector4] = []
	for p: Variant in _pushers:
		if is_instance_valid(p):
			var g := (p as Node3D).global_position
			a.append(Vector4(g.x, g.y, g.z, 0.95))
	var cnt := a.size()
	a.resize(8)
	var w: float = Waves.wind
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("push_n", cnt)
		if cnt > 0:
			m.set_shader_parameter("push", a)
		m.set_shader_parameter("wind", w)
