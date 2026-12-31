class_name GeoKit
extends RefCounted
## Khối hình dựng bằng code cho công trình trên đảo và đáy biển: hộp vát cạnh, dầm, ống, đá sần.
## Batch gom mọi khối của một cụm (thị trấn, xóm chài, phế tích...) theo vật liệu thành MỘT mesh,
## nên cả cụm chỉ tốn vài draw call dù có hàng trăm tấm ván, cọc, đèn.

static var _rock_cache := {}
static var _cpu := {}          # khoá -> [đỉnh, pháp tuyến, uv] (đã bỏ chỉ số), giữ ở CPU
## AF5: khác null thì flush() để luồng phụ tính tiếp tuyến / gộp đỉnh (phần nặng nhất), mesh gắn sau bằng finish_job().
## Chỉ scripts/big_isle.gd đặt, trong đúng một bước dựng dần, để tàu tới gần đảo lớn không bị khựng.
static var async_jobs: Variant = null
static var _flag_cache := {}   # số đỉnh * 4 + cờ (0, 1 = UV theo mét, 2 = thêm: thớ gỗ dọc v) -> PackedVector2Array cho UV2
# AG2: lúc dựng thế giới, tính tangent + gộp đỉnh của Batch.flush chạy ở luồng phụ (xem defer_begin).
static var _defer := false
static var _jobs: Array = []   # [ArrayMesh, [[mã việc, Material, mảng vào -> mảng mặt đã tính], ...]]
static var _jobs_done := 0     # các việc trước chỉ số này đã đưa vào mesh


## Gom hình theo vật liệu. Toạ độ thêm vào là toạ độ cục bộ của đảo; mesh lưu tương đối với `origin`.
## Dữ liệu đỉnh gom bằng mảng ở CPU (không dùng SurfaceTool.append_from: hàm đó phải đọc ngược
## dữ liệu từ GPU mỗi lần gọi, chậm hẳn khi chạy có cửa sổ).
class Batch:
	var chunks := {}   # khoá -> [PackedVector3Array đỉnh, PackedVector3Array pháp tuyến, PackedVector2Array uv]
	var mats := {}
	var origin := Vector3.ZERO

	func _init(o := Vector3.ZERO) -> void:
		origin = o

	func _off(xf: Transform3D) -> Transform3D:
		return Transform3D(xf.basis, xf.origin - origin)

	## `metric` = UV của hình tính theo mét (hộp, dầm, ống của GeoKit): ghi UV2.x = 1 (2 nếu thớ gỗ chạy dọc v) để
	## shaders/town_material.gdshaderinc phủ ảnh theo UV thay vì triplanar. src[3] = cờ có sẵn từng đỉnh.
	func _add(key: String, mat: Material, src: Array, xf: Transform3D, metric := 0) -> void:
		if not chunks.has(key):
			chunks[key] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array()]
			mats[key] = mat
		# Packed*Array là kiểu giá trị: lấy ra, nối, rồi gán lại.
		var ch: Array = chunks[key]
		var o := _off(xf)
		var v: PackedVector3Array = ch[0]
		var n: PackedVector3Array = ch[1]
		var uv: PackedVector2Array = ch[2]
		var uv2: PackedVector2Array = ch[3]
		var sv: PackedVector3Array = src[0]
		v.append_array(o * sv)
		n.append_array(Transform3D(o.basis.orthonormalized(), Vector3.ZERO) * (src[1] as PackedVector3Array))
		if metric > 0:
			# Mỗi khối lấy một chỗ khác trên ảnh, khỏi thấy cả dãy ván / cọc giống hệt nhau.
			var at := xf.origin
			uv.append_array(Transform2D(0.0, Vector2(sin(at.x * 7.13 + at.z * 3.7 + at.y), sin(at.z * 5.31 - at.x * 2.9 + at.y * 4.1))) * (src[2] as PackedVector2Array))
		else:
			uv.append_array(src[2])
		uv2.append_array(src[3] if src.size() > 3 else GeoKit._flags(sv.size(), metric))
		ch[0] = v
		ch[1] = n
		ch[2] = uv
		ch[3] = uv2

	## Hộp kích thước `size`, vát cạnh `bevel` m (xf chỉ gồm xoay + dời).
	func box(mat: Material, size: Vector3, xf: Transform3D, bevel := 0.04) -> void:
		_add("p%d" % mat.get_instance_id(), mat, GeoKit.box_arrays(size, bevel), xf, 1)

	## Dầm tiết diện w x h nối a -> b.
	func beam(mat: Material, a: Vector3, b: Vector3, w: float, h: float, bevel := 0.025, up := Vector3.UP) -> void:
		var xf := GeoKit.beam_xf(a, b, up)
		box(mat, Vector3(w, h, a.distance_to(b)), xf, bevel)

	## Ống / cột tròn từ a tới b.
	func cyl(mat: Material, a: Vector3, b: Vector3, r0: float, r1: float, seg := 8, caps := true) -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		GeoKit.tube(st, a, b, r0, r1, seg, caps)
		var arr := st.commit_to_arrays()
		_add("p%d" % mat.get_instance_id(), mat, [arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], arr[Mesh.ARRAY_TEX_UV]], Transform3D.IDENTITY, 2)

	## Mọi mặt của một Mesh có sẵn, gộp theo vật liệu của từng mặt.
	func mesh(m: Mesh, xf: Transform3D, mat_override: Material = null) -> void:
		for s in m.get_surface_count():
			var mt: Material = mat_override if mat_override != null else m.surface_get_material(s)
			_add(_key(mt), mt, GeoKit.cpu_arrays(m, s), xf)

	## Một model (res:// đầy đủ) — cùng cách thay vật liệu như Island._append.
	func model(path: String, xf: Transform3D) -> void:
		for e: Array in Island._pieces(path):
			var m: Mesh = e[0]
			for s in m.get_surface_count():
				var mt: Material = m.surface_get_material(s)
				if path.begins_with(Island.NATURE) and mt != null:
					var nm := mt.resource_name
					if nm == "dirt" and path.get_file().begins_with("rock_"):
						nm = "stone"
					if Island.NATURE_MATS.has(nm):
						mt = Island._nature_mat(nm)
				var k := _key(mt)
				mt = Island._village_remap(mt)
				_add(k, mt, GeoKit.cpu_arrays(m, s), xf * (e[1] as Transform3D))

	## Vật liệu cùng tên (bộ village: mỗi file một bản MI_Plaster...) gộp chung một mặt.
	func _key(mt: Material) -> String:
		if mt == null:
			return "m0"
		if mt.resource_name != "" and mt.resource_name.begins_with("MI_"):
			return "n" + mt.resource_name
		return "m%d" % mt.get_instance_id()

	func is_empty() -> bool:
		return chunks.is_empty()

	## Thêm các mặt (mỗi vật liệu một mặt) vào `out` (tạo mới nếu null).
	func commit(out: ArrayMesh = null) -> ArrayMesh:
		if out == null:
			out = ArrayMesh.new()
		for key: String in chunks:
			var ch: Array = chunks[key]
			if (ch[0] as PackedVector3Array).is_empty():
				continue
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = ch[0]
			arr[Mesh.ARRAY_NORMAL] = ch[1]
			arr[Mesh.ARRAY_TEX_UV] = ch[2]
			arr[Mesh.ARRAY_TEX_UV2] = ch[3]
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, GeoKit._surface_arrays(arr, GeoKit.needs_tangent(mats[key])))
			out.surface_set_material(out.get_surface_count() - 1, mats[key])
		return out

	## Như commit() nhưng phần tính toán (tangent, gộp đỉnh) chạy ở luồng phụ; mesh trả về còn trống cho tới
	## khi GeoKit.join() / _collect() đưa các mặt vào (cùng thứ tự mặt như commit()).
	func _commit_later() -> ArrayMesh:
		var out := ArrayMesh.new()
		var parts: Array = []
		for key: String in chunks:
			var ch: Array = chunks[key]
			if (ch[0] as PackedVector3Array).is_empty():
				continue
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = ch[0]
			arr[Mesh.ARRAY_NORMAL] = ch[1]
			arr[Mesh.ARRAY_TEX_UV] = ch[2]
			arr[Mesh.ARRAY_TEX_UV2] = ch[3]
			var part: Array = [0, mats[key], arr]
			var tan := GeoKit.needs_tangent(mats[key])
			part[0] = WorkerThreadPool.add_task(func() -> void: part[2] = GeoKit._surface_arrays(part[2], tan))
			parts.append(part)
		GeoKit._jobs.append([out, parts])
		GeoKit._collect(false)
		return out

	## Dựng thành MeshInstance3D con của `parent` (đặt tại origin). Trả null nếu trống.
	func flush(parent: Node3D, node_name: String, vis_end: float, shadows: bool) -> MeshInstance3D:
		if chunks.is_empty():
			return null
		var mi := MeshInstance3D.new()
		mi.name = node_name
		if GeoKit.async_jobs == null:
			mi.mesh = _commit_later() if GeoKit._defer else commit()
		else:
			var tans := {}
			for key: String in mats:
				tans[key] = GeoKit.needs_tangent(mats[key])
			var job := {"chunks": chunks, "mats": mats, "tans": tans, "mi": mi, "out": []}
			job["id"] = WorkerThreadPool.add_task(GeoKit._job_arrays.bind(job), false, "geo_batch")
			(GeoKit.async_jobs as Array).append(job)
			chunks = {}
			mats = {}
		mi.position = origin
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 30.0
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		chunks.clear()
		mats.clear()
		return mi


## Mảng của một mặt mesh từ đỉnh rời: tính tangent (cho normal map) rồi gộp đỉnh trùng. Chỉ tính toán trên mảng,
## không đụng tới GPU hay cây node, nên chạy được ở luồng phụ.
static func _surface_arrays(arr: Array, tangents := true) -> Array:
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	if tangents:
		st.generate_tangents()
	st.index()
	return st.commit_to_arrays()


## Vật liệu nhà phố (shaders/town_*) tự tính tiếp tuyến trong shader: mesh của nó khỏi mang tangent (dựng nhanh gần gấp đôi).
static func needs_tangent(m: Material) -> bool:
	var sm := m as ShaderMaterial
	return sm == null or sm.shader == null or not (sm.shader.resource_path.begins_with("res://shaders/town_") or sm.shader.resource_path.begins_with("res://shaders/frost_"))


## AG2: từ đây tới defer_end(), Batch.flush() trả về node ngay còn mesh được tính ở luồng phụ (tính tangent
## chiếm gần nửa thời gian dựng thế giới: ~11 trong 24 giây). Ai cần đọc mesh (AABB, số mặt) thì gọi join() trước.
static func defer_begin() -> void:
	_defer = true


static func defer_end() -> void:
	_defer = false
	join()


## Như defer_end() nhưng không chờ: dùng cho cụm dựng dần lúc đang chơi (ở xa, chưa ai nhìn rõ), mesh hiện ra sau
## vài khung khi pump() thấy tính xong.
static func defer_stop() -> void:
	_defer = false


## Gọi mỗi khung (world._process): đưa vào cảnh nhiều nhất một mesh đã tính xong.
static func pump() -> void:
	if not _jobs.is_empty():
		_collect(false, 1)


## Chờ mọi việc đang tính rồi đưa các mặt vào mesh (luồng chính).
static func join() -> void:
	_collect(true)


## Đưa vào mesh những việc đã tính xong, theo thứ tự tạo (để bộ nhớ tạm không dồn lại); wait = chờ cả việc chưa xong.
static func _collect(wait: bool, most := 1 << 30) -> void:
	while _jobs_done < _jobs.size():
		if most <= 0:
			return
		most -= 1
		var job: Array = _jobs[_jobs_done]
		if not wait:
			for part: Array in job[1]:
				if not WorkerThreadPool.is_task_completed(int(part[0])):
					return
		var out: ArrayMesh = job[0]
		for part: Array in job[1]:
			WorkerThreadPool.wait_for_task_completion(int(part[0]))
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[2])
			out.surface_set_material(out.get_surface_count() - 1, part[1])
		_jobs[_jobs_done] = null
		_jobs_done += 1
	_jobs.clear()
	_jobs_done = 0


## Luồng phụ: phần tính của Batch.commit() (chỉ đụng dữ liệu của chính việc này).
static func _job_arrays(job: Dictionary) -> void:
	for key: String in job["chunks"]:
		var ch: Array = job["chunks"][key]
		if (ch[0] as PackedVector3Array).is_empty():
			continue
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = ch[0]
		arr[Mesh.ARRAY_NORMAL] = ch[1]
		arr[Mesh.ARRAY_TEX_UV] = ch[2]
		arr[Mesh.ARRAY_TEX_UV2] = ch[3]
		(job["out"] as Array).append([_surface_arrays(arr, job["tans"][key]), job["mats"][key]])


## Luồng chính: đợi việc xong (nếu chưa) rồi gắn mesh vào nút.
static func finish_job(job: Dictionary) -> void:
	WorkerThreadPool.wait_for_task_completion(job["id"])
	var am := ArrayMesh.new()
	for e: Array in job["out"]:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[0])
		am.surface_set_material(am.get_surface_count() - 1, e[1])
	if is_instance_valid(job["mi"]):
		(job["mi"] as MeshInstance3D).mesh = am


## Mảng UV2 dài `n`: (metric, 0). 0 = UV thường, 1 = UV theo mét, 2 = theo mét và thớ gỗ dọc v (có cache theo cỡ).
static func _flags(n: int, metric: int) -> PackedVector2Array:
	var k := n * 4 + metric
	if not _flag_cache.has(k):
		var a := PackedVector2Array()
		a.resize(n)
		if metric > 0:
			a.fill(Vector2(metric, 0.0))
		_flag_cache[k] = a
	return _flag_cache[k]


## Mảng đỉnh (bỏ chỉ số) của một mặt mesh, lấy một lần rồi giữ ở CPU.
static func cpu_arrays(m: Mesh, s: int) -> Array:
	var key := "%d:%d" % [m.get_instance_id(), s]
	if _cpu.has(key):
		return _cpu[key]
	var arr := m.surface_get_arrays(s)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	if n.size() != v.size():
		n.resize(v.size())
		n.fill(Vector3.UP)
	if uv.size() != v.size():
		uv.resize(v.size())
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var out: Array
	if idx.is_empty():
		out = [v, n, uv]
	else:
		var v2 := PackedVector3Array()
		var n2 := PackedVector3Array()
		var uv2 := PackedVector2Array()
		v2.resize(idx.size())
		n2.resize(idx.size())
		uv2.resize(idx.size())
		for i in idx.size():
			var k := idx[i]
			v2[i] = v[k]
			n2[i] = n[k]
			uv2[i] = uv[k]
		out = [v2, n2, uv2]
	_cpu[key] = out
	return out


## Mảng đỉnh của hộp vát cạnh (cỡ làm tròn 1 cm, có cache).
static func box_arrays(size: Vector3, bevel: float) -> Array:
	var sz := size.snapped(Vector3(0.01, 0.01, 0.01)).max(Vector3(0.01, 0.01, 0.01))
	var bv := snappedf(bevel, 0.005)
	var key := "box%.2f_%.2f_%.2f_%.3f" % [sz.x, sz.y, sz.z, bv]
	if _cpu.has(key):
		return _cpu[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bevel_box_raw(st, sz, bv, Transform3D.IDENTITY)
	var arr := st.commit_to_arrays()
	# Cờ thớ gỗ: mặt nào có cạnh dài chạy theo v (xem _uv_for) thì ghi 2.
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var fl := PackedVector2Array()
	fl.resize(nrm.size())
	for i in nrm.size():
		var an := nrm[i].abs()
		var tall := sz.y > sz.z if an.x >= an.y and an.x >= an.z else (sz.z > sz.x if an.y >= an.z else sz.y > sz.x)
		fl[i] = Vector2(2.0 if tall else 1.0, 0.0)
	var out := [arr[Mesh.ARRAY_VERTEX], nrm, arr[Mesh.ARRAY_TEX_UV], fl]
	_cpu[key] = out
	return out


## Transform đặt trục Z dọc a -> b (dùng cho dầm).
static func beam_xf(a: Vector3, b: Vector3, up := Vector3.UP) -> Transform3D:
	var z := (b - a).normalized()
	var x := up.cross(z)
	if x.length_squared() < 1e-4:
		x = Vector3.RIGHT.cross(z)
	x = x.normalized()
	var y := z.cross(x)
	return Transform3D(Basis(x, y, z), (a + b) * 0.5)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2) -> void:
	# Godot coi mặt trước là chiều kim đồng hồ: tích có hướng phải ngược pháp tuyến.
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
		var tu := uvb
		uvb = uvc
		uvc = tu
	st.set_normal(n)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_uv(uvc)
	st.add_vertex(c)


static func _uv_for(p: Vector3, n: Vector3) -> Vector2:
	var an := n.abs()
	if an.x >= an.y and an.x >= an.z:
		return Vector2(p.z, p.y) * 0.5
	if an.y >= an.z:
		return Vector2(p.x, p.z) * 0.5
	return Vector2(p.x, p.y) * 0.5


## Hộp vát cạnh: 6 mặt + 12 dải vát + 8 góc tam giác. Pháp tuyến phẳng từng mặt nên cạnh bắt sáng.
static func bevel_box(st: SurfaceTool, size: Vector3, bevel: float, xf: Transform3D) -> void:
	_bevel_box_raw(st, size, bevel, xf)


static func _bevel_box_raw(st: SurfaceTool, size: Vector3, bevel: float, xf: Transform3D) -> void:
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.45)
	var hi := h - Vector3(b, b, b)
	var bs := xf.basis
	var o := xf.origin
	var put := func(p: Vector3) -> Vector3: return o + bs * p
	var nrm := func(n: Vector3) -> Vector3: return (bs * n).normalized()
	var quad := func(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3) -> void:
		var wn: Vector3 = nrm.call(n)
		var a: Vector3 = put.call(p0)
		var bb: Vector3 = put.call(p1)
		var c: Vector3 = put.call(p2)
		var d: Vector3 = put.call(p3)
		_tri(st, a, bb, c, wn, _uv_for(p0, n), _uv_for(p1, n), _uv_for(p2, n))
		_tri(st, a, c, d, wn, _uv_for(p0, n), _uv_for(p2, n), _uv_for(p3, n))
	# Mặt chính
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := (ax + 1) % 3
			var v := (ax + 2) % 3
			var pts: Array = []
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[ax] = sg * h[ax]
				p[u] = k.x * hi[u]
				p[v] = k.y * hi[v]
				pts.append(p)
			quad.call(pts[0], pts[1], pts[2], pts[3], n)
	if b <= 0.0005:
		return
	# Dải vát dọc 12 cạnh
	for ax in 3:   # trục chạy dọc cạnh
		var u := (ax + 1) % 3
		var v := (ax + 2) % 3
		for su: float in [-1.0, 1.0]:
			for sv: float in [-1.0, 1.0]:
				var pts2: Array = []
				for e: float in [-1.0, 1.0]:
					var pu := Vector3.ZERO
					pu[ax] = e * hi[ax]
					pu[u] = su * h[u]
					pu[v] = sv * hi[v]
					var pv := Vector3.ZERO
					pv[ax] = e * hi[ax]
					pv[u] = su * hi[u]
					pv[v] = sv * h[v]
					pts2.append(pu)
					pts2.append(pv)
				var n2 := Vector3.ZERO
				n2[u] = su
				n2[v] = sv
				quad.call(pts2[0], pts2[2], pts2[3], pts2[1], n2.normalized())
	# Góc
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var c := Vector3(sx * hi.x, sy * hi.y, sz * hi.z)
				var n3 := Vector3(sx, sy, sz).normalized()
				var wn: Vector3 = nrm.call(n3)
				var p0: Vector3 = c + Vector3(sx * b, 0, 0)
				var p1: Vector3 = c + Vector3(0, sy * b, 0)
				var p2: Vector3 = c + Vector3(0, 0, sz * b)
				_tri(st, put.call(p0), put.call(p1), put.call(p2), wn, _uv_for(p0, n3), _uv_for(p1, n3), _uv_for(p2, n3))


## Ống thuôn a -> b, pháp tuyến tròn; caps = bịt hai đầu.
static func tube(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, seg := 8, caps := true) -> void:
	var y := b - a
	var ln := y.length()
	if ln < 1e-5:
		return
	y /= ln
	var x := y.cross(Vector3.FORWARD)
	if x.length_squared() < 1e-4:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y)
	var slope := (r0 - r1) / ln
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := x * cos(a0) + z * sin(a0)
		var d1 := x * cos(a1) + z * sin(a1)
		var n0 := (d0 + y * slope).normalized()
		var n1 := (d1 + y * slope).normalized()
		var u0 := float(i) / seg * r0 * TAU * 0.5
		var u1 := float(i + 1) / seg * r0 * TAU * 0.5
		var q := [[a + d0 * r0, n0, Vector2(u0, 0)], [b + d1 * r1, n1, Vector2(u1, ln * 0.5)], [a + d1 * r0, n1, Vector2(u1, 0)],
			[a + d0 * r0, n0, Vector2(u0, 0)], [b + d0 * r1, n0, Vector2(u0, ln * 0.5)], [b + d1 * r1, n1, Vector2(u1, ln * 0.5)]]
		# Giữ chiều mặt trước hướng ra ngoài.
		var ok: bool = ((q[1][0] as Vector3) - (q[0][0] as Vector3)).cross((q[2][0] as Vector3) - (q[0][0] as Vector3)).dot(d0 + d1) < 0.0
		var order := [0, 1, 2, 3, 4, 5] if ok else [0, 2, 1, 3, 5, 4]
		for k: int in order:
			st.set_normal(q[k][1])
			st.set_uv(q[k][2])
			st.add_vertex(q[k][0])
		if caps:
			for cap: Array in [[a, r0, -y], [b, r1, y]]:
				var cc: Vector3 = cap[0]
				var rr: float = cap[1]
				if rr <= 0.001:
					continue
				var cn: Vector3 = cap[2]
				_tri(st, cc, cc + d0 * rr, cc + d1 * rr, cn, Vector2.ZERO, Vector2(cos(a0), sin(a0)) * rr * 0.5, Vector2(cos(a1), sin(a1)) * rr * 0.5)


const THO_N := 8


## Tảng đá thô dáng thật (giảm lưới từ đá quét, assets/nature/rocks/da_tho_*). Bán kính ~1 m, đáy chìm ~0,3 m; tám dáng xoay vòng theo biến thể.
## small = lưới thưa (1/3 số tam giác) cho sỏi vài cm đến chục cm rải trên đất.
static func rock_mesh(variant: int, small := false) -> ArrayMesh:
	var key := posmod(variant, THO_N) + (100000 if small else 0)
	if _rock_cache.has(key):
		return _rock_cache[key]
	var m: ArrayMesh = load("res://assets/nature/rocks/da_tho_%d%s.res" % [posmod(variant, THO_N), "_s" if small else ""])
	_rock_cache[key] = m
	# Bản CPU (không chỉ số) cho Batch, khỏi đọc ngược từ GPU.
	_cpu["%d:0" % m.get_instance_id()] = m.get_meta("cpu")
	return m


## Đá thật (ảnh Poly Haven rock_face_03, CC0) phủ kiểu triplanar.
static func rock_mat(key: String, tint: Color) -> StandardMaterial3D:
	if Island._mats.has(key):
		return Island._mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load("res://assets/polyhaven/rock_detail.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/polyhaven/rock_normal.jpg")
	m.normal_scale = 1.2
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.45
	m.roughness = 0.95
	Island._mats[key] = m
	return m


## Gỗ cũ (ảnh weathered_brown_planks, CC0) cho cọc, sườn tàu, ván cầu.
static func old_wood_mat(key: String, tint: Color, scale := 0.5) -> StandardMaterial3D:
	if Island._mats.has(key):
		return Island._mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load("res://assets/polyhaven/hull_detail.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/polyhaven/hull_normal.jpg")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 0.9
	Island._mats[key] = m
	return m


## Vật liệu màu trơn (có thể kim loại / phát sáng / hai mặt).
static func flat(key: String, c: Color, rough := 0.85, metal := 0.0, emit := 0.0, two_sided := false) -> StandardMaterial3D:
	if Island._mats.has(key):
		return Island._mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	Island._mats[key] = m
	return m


# ---------- Vật liệu ảnh chụp cho công trình (ROADMAP O4b) ----------

const TOWN := "res://assets/town/"

## Bộ vật liệu dùng chung, ảnh quét CC0 gói bởi tools/town/pack.py (nguồn: licenses/polyhaven-SOURCES.md).
## tile = mét / ô ảnh; gain = bù sáng để `tint` trắng cho ra màu thật; grain = gỗ, thớ theo cạnh dài; paint = lớp sơn bong;
## untile = trộn hai bản lệch nhau cho hết lặp ô; roof = sẫm nhạt từng viên ngói; under = lớp xây lộ ra dưới vôi bong.
const MATS := {
	"plaster": {"tex": "voi", "tile": 2.0, "nd": 0.8, "macro": 0.16, "gain": 0.74, "age": 0.55, "under": "da_ran"},      # tường vôi trát (nhuộm được)
	"clay": {"tex": "voi", "tile": 0.9, "nd": 0.5, "macro": 0.2, "gain": 0.74},                             # gốm mộc, vỏ quả (không bong tróc)
	"brick": {"tex": "gach", "tile": 2.2, "nd": 1.0, "gain": 1.25, "macro": 0.22},
	"roof_tile": {"tex": "ngoi_ong", "tile": 3.2, "nd": 1.35, "gain": 1.55, "roof": 1.0, "macro": 0.22},     # ngói ống (âm dương tròn)
	"roof_pan": {"tex": "ngoi_am", "tile": 2.6, "nd": 1.3, "gain": 1.25, "roof": 1.0, "macro": 0.2},         # ngói bản
	"roof_shingle": {"tex": "ngoi_go", "tile": 2.6, "nd": 1.2, "gain": 0.9, "roof": 1.0, "macro": 0.2, "tint": Color(0.86, 0.82, 0.76)},   # ván lợp
	"wood_old": {"tex": "go_tho", "tile": 1.0, "nd": 1.1, "gain": 1.75, "grain": 1.0, "tint": Color(0.80, 0.74, 0.67)},    # gỗ thô bạc màu
	"wood_planks": {"tex": "go_van", "tile": 1.5, "nd": 1.1, "gain": 1.28, "grain": 1.0, "tint": Color(0.60, 0.51, 0.41)}, # ván sàn / cầu
	"wood_paint": {"tex": "go_son", "tile": 1.6, "nd": 0.9, "grain": 1.0, "paint": 1.0},                     # ván sơn bong
	"beam": {"tex": "go_tho", "tile": 0.9, "nd": 1.3, "gain": 1.7, "grain": 1.0},                            # khung gỗ đẽo
	"siding": {"tex": "go_op", "tile": 1.35, "nd": 1.2, "gain": 3.1, "macro": 0.18},                         # ván ốp ngang chồng mí
	"stone_paving": {"tex": "lat_da", "tile": 2.0, "nd": 1.0, "macro": 0.30, "gain": 0.82, "tint": Color(1.0, 0.95, 0.88), "untile": 1.0},
	"stone_wall": {"tex": "da_deo", "tile": 2.6, "nd": 1.0, "gain": 0.80, "macro": 0.24, "untile": 1.0},     # đá đẽo (kè, móng, gờ)
	"stone_rubble": {"tex": "da_khoi", "tile": 2.3, "nd": 1.15, "gain": 1.25, "macro": 0.22, "untile": 1.0}, # đá hộc xây vữa
	"stone_old": {"tex": "da_cu", "tile": 2.4, "nd": 1.2, "gain": 1.05, "macro": 0.26, "untile": 1.0, "moss": 0.7},
	"cobble": {"tex": "lat_tron", "tile": 2.0, "nd": 1.1, "macro": 0.24, "untile": 1.0},                     # đá cuội lát đường
	"cobble_moss": {"tex": "lat_reu", "tile": 1.6, "nd": 1.1, "macro": 0.24, "untile": 1.0},
	"dirt": {"tex": "dat_soi", "tile": 2.0, "nd": 0.9, "gain": 1.45, "untile": 1.0},
	"mud": {"tex": "dat_bun", "tile": 1.4, "nd": 1.0, "gain": 1.2, "untile": 1.0},
	"bark": {"tex": "vo_cay", "tile": 0.9, "nd": 1.5, "gain": 0.62, "grain": 1.0, "macro": 0.24, "tint": Color(0.82, 0.76, 0.68)},      # khúc gỗ còn vỏ
	"thatch": {"tex": "rom", "tile": 1.1, "nd": 1.4, "gain": 0.85, "macro": 0.3, "tint": Color(0.86, 0.76, 0.58)},
	"cloth": {"tex": "vai", "tile": 0.30, "nd": 0.6, "gain": 1.5, "macro": 0.14},
	"sack": {"tex": "bao", "tile": 0.32, "nd": 0.8, "gain": 1.2, "macro": 0.2},
}


## Vật liệu ảnh quét dùng chung cho công trình. `name` là một khoá của MATS.
## `tint` nhân với màu ảnh (trắng = màu gốc; vôi trắng nhuộm đỏ / vàng / xanh tuỳ nơi).
## `scale` > 1 phóng to vân (gạch to hơn), < 1 thu nhỏ. Có cache theo (tên, tint, scale, uv_m).
## Phủ theo kích thước thật trên hộp / dầm / ống của GeoKit.Batch, triplanar trên hình khác.
## `uv_m` > 0: dùng UV có sẵn của model (uv_m mét cho 1 đơn vị UV) thay cho triplanar.
## `two_sided`: không bỏ mặt sau (mái nhìn từ dưới hiên).
static func mat(name: String, tint := Color(-1, -1, -1), scale := 1.0, uv_m := 0.0, two_sided := false) -> ShaderMaterial:
	var key := "geo_%s_%s_%.2f_%.2f_%s" % [name, tint.to_html() if tint.r >= 0.0 else "goc", scale, uv_m, two_sided]
	if not Island._mats.has(key):
		Island._mats[key] = make(name, tint, scale, uv_m, two_sided)
	return Island._mats[key]


## Như mat() nhưng luôn tạo mới (người gọi đặt thêm tham số riêng rồi tự giữ).
static func make(name: String, tint := Color(-1, -1, -1), scale := 1.0, uv_m := 0.0, two_sided := false) -> ShaderMaterial:
	var def: Dictionary = MATS.get(name, MATS["plaster"])
	var m := ShaderMaterial.new()
	var plaster := def.has("under")
	m.shader = load("res://shaders/town_plaster.gdshader" if plaster else ("res://shaders/town_material_2s.gdshader" if two_sided else "res://shaders/town_material.gdshader"))
	var tex: String = def["tex"]
	m.set_shader_parameter("c_tex", load(TOWN + tex + "_c.webp"))
	m.set_shader_parameter("n_tex", load(TOWN + tex + "_n.jpg"))
	if plaster:
		for e: Array in [["crack", "voi_nut"], ["peel", "voi_troc"], ["under", def["under"]]]:
			m.set_shader_parameter(e[0] + "_c", load(TOWN + e[1] + "_c.webp"))
			m.set_shader_parameter(e[0] + "_n", load(TOWN + e[1] + "_n.jpg"))
	m.set_shader_parameter("noise_a", Island._noise_tex(false))
	m.set_shader_parameter("tint", def.get("tint", Color.WHITE) if tint.r < 0.0 else tint)
	m.set_shader_parameter("tile_m", float(def["tile"]) * scale)
	m.set_shader_parameter("normal_depth", float(def.get("nd", 1.0)))
	m.set_shader_parameter("macro_amount", float(def.get("macro", 0.16)))
	m.set_shader_parameter("uv_m", uv_m)
	for k: String in ["gain", "grain", "paint", "untile", "roof", "moss", "age"]:
		if def.has(k):
			m.set_shader_parameter(k, float(def[k]))
	return m
