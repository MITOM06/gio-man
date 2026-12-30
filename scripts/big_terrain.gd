class_name BigTerrain
extends Node3D
## AF5: mặt đất của một đảo lớn (scripts/big_isle.gd). Đảo rộng 2–2,5 km nên không dựng một lưới cả đảo lúc vào game
## như đảo thường: chia khối 1024 m (lưới 16 m, nhìn từ xa) và ô 256 m (8 m, gần camera 4 m + va chạm + cây chi
## tiết), tính ở luồng phụ rồi đưa dần vào cảnh — cùng cách với lục địa (scripts/mainland.gd).
## Toạ độ ở đây là toạ độ CỤC BỘ của đảo: nút này là nút ANH EM của đảo (con của world), đặt đúng gốc đảo, để
## Island.apply_view_ranges / CamGuard quét con của đảo không đụng tới lưới đất và rừng.
## Luồng phụ chỉ gọi BigIsle.th / tcol / veg_kind / veg_far: các hàm đó chỉ đọc dữ liệu đã chốt lúc lập kế hoạch.

const TILE := 256.0
const SUPER := 1024.0
const PER_SUPER := 4
const FINE_N := 64               # ô gần: 4 m
const MID_N := 32                # ô xa: 8 m
const FAR_N := 64                # khối: 16 m
const FINE_R := 260.0
const SPLIT_R := 1100.0
const HYST := 120.0
const MAX_RUNNING := 4
const DEEP_CUT := -9.5           # ô lưới sâu hơn mức này ở cả bốn góc thì bỏ
const TREE_MID := 700.0
const TREE_FAR := 4500.0
const WAKE_R := 7600.0           # camera cách mép đảo quá mức này thì chưa cần gì (tầm nhìn xa nhất 7 km)

var isle: BigIsle
var _org := Vector2.ZERO           # gốc đảo (toàn cục), chép sẵn: luồng phụ không được đọc position của nút
var _supers := {}                # Vector2i -> {node, built, pending, split, shown}
var _tiles := {}                 # Vector2i -> {lvl, node, veg, det, tree_body, heights, n, step, super}
var _running := {}               # task id -> job
var _done: Array = []
var _focus := Vector2(INF, INF)
var _last_focus := Vector2(INF, INF)
var _tick := 0.0
var _mat: Material
var _noted := {}                 # ô đã ghi thân cây vào lưới chướng ngại của đảo
var stats := {"jobs": 0, "apply_ms_max": 0.0, "job_ms_max": 0.0}


func setup(i: BigIsle) -> void:
	isle = i
	_org = Vector2(isle.position.x, isle.position.z)
	name = "BigTerrain"
	_mat = Island._terrain_mat()
	var ext := isle.land_ext + Vector2(90.0, 90.0)
	var lo := Vector2i(int(floor(-ext.x / SUPER)), int(floor(-ext.y / SUPER)))
	var hi := Vector2i(int(floor(ext.x / SUPER)), int(floor(ext.y / SUPER)))
	for sy in range(lo.y, hi.y + 1):
		for sx in range(lo.x, hi.x + 1):
			var any := false
			for j in 9:
				for k in 9:
					if isle.th(sx * SUPER + k * SUPER / 8.0, sy * SUPER + j * SUPER / 8.0) > DEEP_CUT:
						any = true
						break
				if any:
					break
			if any:
				_supers[Vector2i(sx, sy)] = {"node": null, "built": false, "pending": false, "split": false, "shown": false}


static func _rect_dist(p: Vector2, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
	var dy := maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)
	return Vector2(dx, dy).length()


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var f := Vector2(cam.global_position.x - isle.position.x, cam.global_position.z - isle.position.z)
	var away := f.length() - isle.bound
	if away > WAKE_R and _running.is_empty() and _done.is_empty():
		_last_focus = f
		return
	# Nhảy xa tới đảo (đi nhanh, hồi sinh, kịch bản thử) hoặc vào game ngay tại đảo: dựng ngay vùng quanh đó.
	if away < 700.0 and (_last_focus.x == INF or f.distance_to(_last_focus) > 500.0):
		prepare(f)
	_last_focus = f
	_focus = f
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.2
		if away <= WAKE_R:
			_update(false)
	_collect()
	var t0 := Time.get_ticks_usec()
	while not _done.is_empty():
		_apply(_done.pop_front())
		if Time.get_ticks_usec() - t0 > 3000:
			break


## Dựng ngay (chặn luồng chính) mọi thứ cần quanh điểm cục bộ f.
func prepare(f: Vector2) -> void:
	_focus = f
	_last_focus = f
	var t0 := Time.get_ticks_msec()
	for round_i in 4:
		_update(true)
		if _running.is_empty() and _done.is_empty():
			break
		for tid: int in _running.keys():
			WorkerThreadPool.wait_for_task_completion(tid)
			_done.append(_running[tid])
		_running.clear()
		while not _done.is_empty():
			_apply(_done.pop_front())
	if Time.get_ticks_msec() - t0 > 50:
		print("Đảo lớn ", isle.name, ": dựng sẵn mặt đất quanh ", Vector2i(f), " mất ", Time.get_ticks_msec() - t0, " ms")  # no-tr


func _collect() -> void:
	for tid: int in _running.keys():
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
			_done.append(_running[tid])
			_running.erase(tid)


func _busy(kind: String, key: Vector2i) -> bool:
	for job: Dictionary in _running.values():
		if job["kind"] == kind and job["key"] == key:
			return true
	for job2: Dictionary in _done:
		if job2["kind"] == kind and job2["key"] == key:
			return true
	return false


func _update(all: bool) -> void:
	var want: Array = []     # [ưu tiên, kind, key, lvl]
	# Ô 256 m có cây và va chạm né nhà cửa: chỉ dựng sau khi nhà cửa trên đảo đã dựng xong (BigIsle.deferred).
	var may_split := not isle.deferred
	for sk: Vector2i in _supers:
		var s: Dictionary = _supers[sk]
		var r := Rect2(sk.x * SUPER, sk.y * SUPER, SUPER, SUPER)
		var d := _rect_dist(_focus, r)
		if not s["built"] and not s["pending"] and (not all or d < 2600.0):
			want.append([d * 0.5 + 400.0, "super", sk, 2])
		var split: bool = may_split and d < (SPLIT_R + HYST if s["split"] else SPLIT_R)
		if split and not s["split"]:
			s["split"] = true
			s["shown"] = false
			for ty in PER_SUPER:
				for tx in PER_SUPER:
					var tk := Vector2i(sk.x * PER_SUPER + tx, sk.y * PER_SUPER + ty)
					_tiles[tk] = {"lvl": -1, "node": null, "veg": null, "det": null, "tree_body": RID(), "cliff_sh": [], "cols": PackedColorArray(), "shade": PackedByteArray(), "heights": PackedFloat32Array(), "n": 0, "step": 0.0, "super": sk}
		elif not split and s["split"]:
			s["split"] = false
			for ty in PER_SUPER:
				for tx in PER_SUPER:
					_free_tile(Vector2i(sk.x * PER_SUPER + tx, sk.y * PER_SUPER + ty))
			_show_super(sk, true)
		if s["split"]:
			for ty in PER_SUPER:
				for tx in PER_SUPER:
					var tk2 := Vector2i(sk.x * PER_SUPER + tx, sk.y * PER_SUPER + ty)
					var t: Dictionary = _tiles[tk2]
					var dt := _rect_dist(_focus, Rect2(tk2.x * TILE, tk2.y * TILE, TILE, TILE))
					var lvl := 0 if dt < (FINE_R + HYST * 0.5 if int(t["lvl"]) == 0 else FINE_R) else 1
					if int(t["lvl"]) != lvl and not _busy("tile", tk2):
						want.append([dt, "tile", tk2, lvl])
	want.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for w: Array in want:
		if not all and _running.size() >= MAX_RUNNING:
			break
		var job := {"kind": w[1], "key": w[2], "lvl": w[3], "out": {}}
		if w[1] == "super":
			(_supers[w[2]] as Dictionary)["pending"] = true
		var tid := WorkerThreadPool.add_task(_run_job.bind(job), false, "big_isle")
		_running[tid] = job
	for sk2: Vector2i in _supers:
		var s2: Dictionary = _supers[sk2]
		if not s2["split"] or s2["shown"]:
			continue
		var ok := true
		for ty in PER_SUPER:
			for tx in PER_SUPER:
				if int((_tiles[Vector2i(sk2.x * PER_SUPER + tx, sk2.y * PER_SUPER + ty)] as Dictionary)["lvl"]) < 0:
					ok = false
		if ok:
			s2["shown"] = true
			_show_super(sk2, false)


func _show_super(sk: Vector2i, coarse: bool) -> void:
	var s: Dictionary = _supers[sk]
	if s["node"] != null:
		(s["node"] as Node3D).visible = coarse
	if not coarse:
		for ty in PER_SUPER:
			for tx in PER_SUPER:
				var t: Dictionary = _tiles[Vector2i(sk.x * PER_SUPER + tx, sk.y * PER_SUPER + ty)]
				for k: String in ["node", "veg", "det"]:
					if t[k] != null:
						(t[k] as Node3D).visible = true


func _free_tile(tk: Vector2i) -> void:
	var t: Variant = _tiles.get(tk)
	if t == null:
		return
	for k: String in ["node", "veg", "det"]:
		if t[k] != null:
			(t[k] as Node).queue_free()
	if (t["tree_body"] as RID).is_valid():
		PhysicsServer3D.free_rid(t["tree_body"])
	_tiles.erase(tk)


## Độ cao đúng trên lưới đã dựng (nếu ô đó đã có lưới), không thì theo hàm độ cao của đảo.
func surface_height(lx: float, lz: float) -> float:
	var k := Vector2i(int(floor(lx / TILE)), int(floor(lz / TILE)))
	var t: Variant = _tiles.get(k)
	if t != null and not (t["heights"] as PackedFloat32Array).is_empty():
		return _grid_h(t, lx - k.x * TILE, lz - k.y * TILE)
	return isle.height_local(lx, lz)


## Quanh điểm cục bộ này đã có lưới mịn + va chạm chưa (kịch bản thử, chờ trước khi thả người xuống).
func fine_at(lx: float, lz: float) -> bool:
	var t: Variant = _tiles.get(Vector2i(int(floor(lx / TILE)), int(floor(lz / TILE))))
	return t != null and int(t["lvl"]) == 0


## Chỗ này mọc gì (toạ độ cục bộ đảo, scripts/grass_field.gd): đọc lưới mịn đã dựng.
func cover_mix(lx: float, lz: float) -> Color:
	var k := Vector2i(int(floor(lx / TILE)), int(floor(lz / TILE)))
	var t: Variant = _tiles.get(k)
	if t == null or int(t["lvl"]) != 0 or (t["heights"] as PackedFloat32Array).is_empty():
		return Color(-999.0, 0, 0, 0)
	var n: int = t["n"]
	var step: float = t["step"]
	var x := lx - k.x * TILE
	var z := lz - k.y * TILE
	return Island.cover_mix(_grid_h(t, x, z), t["cols"], t["shade"], n + 1, clampf(x / step, 0.0, n - 0.001), clampf(z / step, 0.0, n - 0.001), t["heights"], step)


static func _grid_h(t: Dictionary, lx: float, lz: float) -> float:
	var n: int = t["n"]
	var step: float = t["step"]
	var hs: PackedFloat32Array = t["heights"]
	var fx := clampf(lx / step, 0.0, n - 0.001)
	var fz := clampf(lz / step, 0.0, n - 0.001)
	var i := int(fx)
	var j := int(fz)
	var a := fx - i
	var b := fz - j
	var h00 := hs[j * (n + 1) + i]
	var h11 := hs[(j + 1) * (n + 1) + i + 1]
	if a >= b:
		var h10 := hs[j * (n + 1) + i + 1]
		return h00 + (h10 - h00) * a + (h11 - h10) * b
	var h01 := hs[(j + 1) * (n + 1) + i]
	return h00 + (h11 - h01) * a + (h01 - h00) * b


# ---------- Việc ở luồng phụ ----------

func _run_job(job: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	var key: Vector2i = job["key"]
	if job["kind"] == "super":
		_build_grid(job["out"], Vector2(key.x * SUPER, key.y * SUPER), SUPER, FAR_N, 28.0)
		_far_trees(job["out"], Vector2(key.x * SUPER, key.y * SUPER))
	else:
		var lvl: int = job["lvl"]
		var o := Vector2(key.x * TILE, key.y * TILE)
		_build_grid(job["out"], o, TILE, FINE_N if lvl == 0 else MID_N, 6.0 if lvl == 0 else 12.0)
		_tile_veg(job["out"], key, o, lvl == 0)
	job["ms"] = (Time.get_ticks_usec() - t0) / 1000.0


## Lưới độ cao + mesh arrays cho một ô vuông góc o (cục bộ đảo), cạnh size, n ô; đỉnh tính theo tâm ô.
func _build_grid(out: Dictionary, o: Vector2, size: float, n: int, skirt: float) -> void:
	var step := size / n
	var W := n + 3
	var hb := PackedFloat32Array()
	hb.resize(W * W)
	var maxh := -999.0
	for j in W:
		for i in W:
			var h := isle.th(o.x + (i - 1) * step, o.y + (j - 1) * step)
			hb[j * W + i] = h
			maxh = maxf(maxh, h)
	out["maxh"] = maxh
	if maxh < DEEP_CUT:
		return
	var half := size * 0.5
	var V := n + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var heights := PackedFloat32Array()
	verts.resize(V * V)
	norms.resize(V * V)
	cols.resize(V * V)
	heights.resize(V * V)
	for j in V:
		for i in V:
			var k := j * V + i
			var b := (j + 1) * W + (i + 1)
			var h := hb[b]
			var x := i * step
			var z := j * step
			verts[k] = Vector3(x - half, h, z - half)
			heights[k] = h
			var nrm := Vector3(hb[b - 1] - hb[b + 1], 2.0 * step, hb[b - W] - hb[b + W]).normalized()
			norms[k] = nrm
			cols[k] = isle.tcol(o.x + x, o.y + z, h, 1.0 - nrm.y)
	var idx := PackedInt32Array()
	for j in n:
		for i in n:
			var a := j * V + i
			var b2 := a + 1
			var c2 := a + V
			var d2 := c2 + 1
			if heights[a] < DEEP_CUT and heights[b2] < DEEP_CUT and heights[c2] < DEEP_CUT and heights[d2] < DEEP_CUT:
				continue
			idx.append_array(PackedInt32Array([a, b2, d2, a, d2, c2]))
	# Váy mép: dải đứng thả xuống ở bốn cạnh, che khe với ô bên cạnh dựng thô hơn.
	var edges := [
		[range(0, V), Vector3(0, 0, -1)],
		[range(0, V).map(func(i: int) -> int: return n * V + i), Vector3(0, 0, 1)],
		[range(0, V).map(func(j: int) -> int: return j * V), Vector3(-1, 0, 0)],
		[range(0, V).map(func(j: int) -> int: return j * V + n), Vector3(1, 0, 0)],
	]
	var skirt_of := PackedInt32Array()       # đỉnh gốc của từng đỉnh váy
	for e: Array in edges:
		var ids: Array = e[0]
		var outn: Vector3 = e[1]
		var base := verts.size()
		for k2: int in ids:
			verts.append(verts[k2] - Vector3(0, skirt, 0))
			norms.append(norms[k2])
			cols.append(cols[k2])
			skirt_of.append(k2)
		var t0: Vector3 = verts[ids[0]]
		var t1: Vector3 = verts[ids[1]]
		var b0: Vector3 = verts[base]
		var flip := (t1 - t0).cross(b0 - t0).dot(outn) > 0.0
		for q in ids.size() - 1:
			var ta: int = ids[q]
			var tb: int = ids[q + 1]
			if heights[ta] < DEEP_CUT and heights[tb] < DEEP_CUT:
				continue
			var ba := base + q
			var bb := base + q + 1
			if flip:
				idx.append_array(PackedInt32Array([ta, ba, tb, tb, ba, bb]))
			else:
				idx.append_array(PackedInt32Array([ta, tb, ba, tb, bb, ba]))
	out["skirt"] = skirt_of
	out["verts"] = verts
	out["norms"] = norms
	out["cols"] = cols
	out["idx"] = idx
	out["heights"] = heights
	out["n"] = n
	out["step"] = step


## Cây / đá của một ô (cố định theo toạ độ ô): mỗi loại (Mainland.VEG) một buffer MultiMesh, 12 số / cây.
func _tile_veg(out: Dictionary, key: Vector2i, o: Vector2, detail: bool) -> void:
	if not out.has("heights"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) ^ (0x5eed + isle.seed_i)
	var tmp := {"heights": out["heights"], "n": out["n"], "step": out["step"]}
	var half := TILE * 0.5
	var plants := {}            # loài (VegLod.SP) -> mảng 16 số / cây
	var cliffs := RockKit.tile_cliffs(isle.th, isle.cliff_ok, o, TILE, hash(key) ^ isle.seed_i, isle.cliff_most)
	out["cliffs"] = cliffs
	var rocks: Array = []       # 12 số / tảng
	var solids := PackedFloat32Array()    # x, y, z, loại (cục bộ đảo)
	var step: float = tmp["step"]
	for t in isle.veg_n:
		var lx := rng.randf() * TILE
		var lz := rng.randf() * TILE
		var roll := rng.randf()
		var yaw := rng.randf() * TAU
		var sk := rng.randf()
		var x := o.x + lx
		var z := o.y + lz
		var h := _grid_h(tmp, lx, lz)
		if h < 0.9:
			continue
		var slope := maxf(absf(_grid_h(tmp, lx + step, lz) - h), absf(_grid_h(tmp, lx, lz + step) - h)) / step
		var kind := isle.veg_kind(x, z, h, slope, roll)
		if kind < 0 or isle.veg_blocked(x, z, 2.2 if kind == 4 else 1.4, true):
			continue
		var vg: Array = Mainland.VEG[kind]
		var s := lerpf(float(vg[2]), float(vg[3]), sk) * isle.veg_scale
		var at := Vector3(lx - half, h - (0.12 if kind != 4 else 0.35), lz - half)
		if RockKit.in_cliff(cliffs, x, z, 1.0):
			continue
		if kind == 4:
			var cy := cos(yaw) * s
			var sy := sin(yaw) * s
			rocks.append_array([cy, 0.0, sy, at.x, 0.0, s, 0.0, at.y, -sy, 0.0, cy, at.z])
			if detail:
				solids.append_array(PackedFloat32Array([x, h, z, kind]))
			continue
		var sp := VegLod.pick(isle.plant_of(kind), _org.x + x, _org.y + z, h)
		if not plants.has(sp):
			plants[sp] = []
		VegLod.put(plants[sp], sp, at, yaw, s)
		if detail and kind != 3:
			solids.append_array(PackedFloat32Array([x, h, z, 100.0 + VegLod.trunk_r(sp, s)]))
	var n: int = out["n"]
	var base := PackedFloat32Array()
	base.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			base[j * (n + 1) + i] = isle.wood_shade(o.x + i * step, o.y + j * step, (out["heights"] as PackedFloat32Array)[j * (n + 1) + i])
	out["shade"] = VegLod.canopy(plants, base, n + 1, step, step, half, half, 7.0)
	var packed := {}
	for sp2: int in plants:
		packed[sp2] = PackedFloat32Array(plants[sp2])
	out["plants"] = packed
	out["veg"] = PackedFloat32Array(rocks)
	out["solids"] = solids


## Rừng thưa nhìn từ xa cho một khối 1024 m (chỉ cây thô, không bóng).
func _far_trees(out: Dictionary, o: Vector2) -> void:
	if not out.has("heights"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(o) ^ (0x7e3 + isle.seed_i)
	var tmp := {"heights": out["heights"], "n": out["n"], "step": out["step"]}
	var half := SUPER * 0.5
	var plants := {}
	var cell := 17.0
	var cells := int(SUPER / cell)
	var step: float = tmp["step"]
	for cj in cells:
		for ci in cells:
			var lx := (ci + rng.randf()) * cell
			var lz := (cj + rng.randf()) * cell
			var yaw := rng.randf() * TAU
			var roll := rng.randf()
			var sk := rng.randf()
			var h := _grid_h(tmp, lx, lz)
			if h < 1.3:
				continue
			var x := o.x + lx
			var z := o.y + lz
			var slope := maxf(absf(_grid_h(tmp, lx + step, lz) - h), absf(_grid_h(tmp, lx, lz + step) - h)) / step
			var kind := isle.veg_far(x, z, h, slope, roll)
			if kind < 0 or kind > 2 or isle.veg_blocked(x, z, 3.0, false):
				continue
			var s := lerpf(5.4, 8.4, sk) * isle.veg_scale
			var sp := VegLod.pick(isle.plant_of(kind), _org.x + x, _org.y + z, h)
			if not plants.has(sp):
				plants[sp] = []
			VegLod.put(plants[sp], sp, Vector3(lx - half, h - 0.4, lz - half), yaw, s)
	for sp2: int in plants:
		plants[sp2] = PackedFloat32Array(plants[sp2])
	out["far"] = plants
	var n: int = out["n"]
	var base := PackedFloat32Array()
	base.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			base[j * (n + 1) + i] = isle.wood_shade(o.x + i * step, o.y + j * step, (out["heights"] as PackedFloat32Array)[j * (n + 1) + i])
	out["shade"] = VegLod.canopy({}, base, n + 1, step, step, half, half)


# ---------- Đưa vào cảnh (luồng chính) ----------

func _mesh_from(out: Dictionary) -> ArrayMesh:
	if not out.has("verts") or (out["idx"] as PackedInt32Array).is_empty():
		return null
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = out["verts"]
	arr[Mesh.ARRAY_NORMAL] = out["norms"]
	arr[Mesh.ARRAY_COLOR] = out["cols"]
	arr[Mesh.ARRAY_INDEX] = out["idx"]
	var fmt := 0
	if out.has("shade"):
		arr[Mesh.ARRAY_CUSTOM0] = VegLod.with_skirt(out["shade"], out["skirt"])
		fmt = VegLod.CUSTOM_FMT
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	return mesh


func _mm(mesh: Mesh, buf: PackedFloat32Array, at: Vector3, from: float, to: float, shadows: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = buf.size() / 12
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = at
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	mi.visibility_range_end_margin = 30.0
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _apply(job: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	stats["jobs"] = int(stats["jobs"]) + 1
	stats["job_ms_max"] = maxf(float(stats["job_ms_max"]), float(job.get("ms", 0.0)))
	var key: Vector2i = job["key"]
	var out: Dictionary = job["out"]
	var ml: Mainland = Island.mainland
	if job["kind"] == "super":
		var s: Dictionary = _supers[key]
		s["pending"] = false
		s["built"] = true
		var root := Node3D.new()
		root.name = "Super_%d_%d" % [key.x, key.y]
		add_child(root)
		root.position = Vector3(key.x * SUPER + SUPER * 0.5, 0.0, key.y * SUPER + SUPER * 0.5)
		var mesh := _mesh_from(out)
		if mesh != null:
			var mi := MeshInstance3D.new()
			mi.name = "TerrainFar"
			mi.mesh = mesh
			mi.material_override = _mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		if out.has("far") and ml != null:
			for sp: int in out["far"]:
				var far_mi := VegLod.add(root, Vector3.ZERO, sp, out["far"][sp], TREE_FAR, false)
				far_mi.visibility_range_begin = TREE_MID
		s["node"] = root
		root.visible = not (s["split"] and s["shown"])
	else:
		var t: Variant = _tiles.get(key)
		if t == null:
			return
		var lvl: int = job["lvl"]
		var cen := Vector3(key.x * TILE + TILE * 0.5, 0.0, key.y * TILE + TILE * 0.5)
		var vis: bool = (_supers[t["super"]] as Dictionary)["shown"]
		if t["node"] != null:
			(t["node"] as Node).queue_free()
			t["node"] = null
		if t["det"] != null:
			(t["det"] as Node).queue_free()
			t["det"] = null
		if (t["tree_body"] as RID).is_valid():
			PhysicsServer3D.free_rid(t["tree_body"])
			t["tree_body"] = RID()
		# Mỗi ô một StaticBody3D riêng (như ô của lục địa): lưới + va chạm mặt đất (chỉ ô gần).
		var root2 := StaticBody3D.new()
		root2.collision_layer = 1
		root2.collision_mask = 0
		root2.name = "Tile_%d_%d" % [key.x, key.y]
		add_child(root2)
		root2.position = cen
		var mesh2 := _mesh_from(out)
		if mesh2 != null:
			var mi2 := MeshInstance3D.new()
			mi2.name = "Terrain"
			mi2.mesh = mesh2
			mi2.material_override = _mat
			mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root2.add_child(mi2)
		if lvl == 0 and out.has("heights") and float(out["maxh"]) > -9.0:
			var n: int = out["n"]
			var step: float = out["step"]
			var hm := HeightMapShape3D.new()
			hm.map_width = n + 1
			hm.map_depth = n + 1
			var hs: PackedFloat32Array = (out["heights"] as PackedFloat32Array).duplicate()
			for i in hs.size():
				hs[i] /= step
			hm.map_data = hs
			var cs := CollisionShape3D.new()
			cs.shape = hm
			cs.scale = Vector3.ONE * step
			root2.add_child(cs)
		root2.visible = vis
		t["node"] = root2
		t["heights"] = out.get("heights", PackedFloat32Array())
		t["cols"] = out.get("cols", PackedColorArray())
		t["shade"] = out.get("shade", PackedByteArray())
		t["n"] = int(out.get("n", 0))
		t["step"] = float(out.get("step", 0.0))
		t["lvl"] = lvl
		if ml == null:
			return
		# Ô vừa lên lưới mịn: dựng lại cây theo độ cao mới cho gốc cây bám đất.
		if t["veg"] != null and lvl == 0 and out.has("plants") and int((t["veg"] as Node).get_meta("lvl", 0)) != 0:
			(t["veg"] as Node).queue_free()
			t["veg"] = null
		if t["veg"] == null and out.has("plants"):
			var vroot := Node3D.new()
			vroot.set_meta("lvl", lvl)
			add_child(vroot)
			vroot.position = cen
			vroot.visible = vis
			for sp2: int in out["plants"]:
				VegLod.add(vroot, Vector3.ZERO, sp2, out["plants"][sp2], TREE_MID + 500.0)
			var rb: PackedFloat32Array = out["veg"]
			if rb.size() >= 12:
				vroot.add_child(_mm(ml._meshes[4], rb, Vector3.ZERO, 0.0, TREE_MID + 500.0, true))
			for cl: Dictionary in out["cliffs"]:
				vroot.add_child(RockKit.cliff_node(cl, cen, TREE_MID + 900.0, "lava" if isle.theme == "volcano" else ""))
			t["veg"] = vroot
		t["cliff_sh"] = []
		if lvl == 0 and out.has("solids"):
			var solids: PackedFloat32Array = out["solids"]
			var cliffs: Array = out["cliffs"]
			if solids.size() > 0 or not cliffs.is_empty():
				var body := PhysicsServer3D.body_create()
				PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
				PhysicsServer3D.body_set_space(body, get_world_3d().space)
				PhysicsServer3D.body_set_collision_layer(body, 1)
				PhysicsServer3D.body_set_collision_mask(body, 0)
				PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, isle.global_transform)
				PhysicsServer3D.body_attach_object_instance_id(body, isle.get_instance_id())
				var note := not _noted.has(key)
				_noted[key] = true
				for r2 in range(0, solids.size(), 4):
					var sh: Shape3D = ml._shapes[int(solids[r2 + 3])] if solids[r2 + 3] < 100.0 else VegLod.trunk_shape(snappedf(solids[r2 + 3] - 100.0, 0.05))
					if sh == null:
						continue
					var hh := (sh as CylinderShape3D).height
					var xf := Transform3D(Basis(), Vector3(solids[r2], solids[r2 + 1] + hh * 0.5 - 0.3, solids[r2 + 2]))
					PhysicsServer3D.body_add_shape(body, sh.get_rid(), xf)
					if note:
						isle.note_tree(sh, xf)
				for cl2: Dictionary in cliffs:
					var csh := RockKit.cliff_shape(cl2["id"], cl2["k"])
					(t["cliff_sh"] as Array).append(csh)          # giữ tham chiếu, không thì RID mất theo
					var cxf := Transform3D(Basis(Vector3.UP, float(cl2["yaw"])), cl2["at"])
					PhysicsServer3D.body_add_shape(body, csh.get_rid(), cxf)
					if note:
						var sz: Vector3 = cl2["size"]
						var box := BoxShape3D.new()
						box.size = Vector3(sz.x * 0.92, sz.y, sz.z * 0.8)
						isle.note_tree(box, Transform3D(cxf.basis, cxf.origin + Vector3(0, sz.y * 0.5, 0)))
						for hd: Array in RockKit.cliff_holds(cl2):
							hd[0] = isle.position + (hd[0] as Vector3)
							isle.holds.append(hd)
				t["tree_body"] = body
	stats["apply_ms_max"] = maxf(float(stats["apply_ms_max"]), (Time.get_ticks_usec() - t0) / 1000.0)


func _exit_tree() -> void:
	for tid: int in _running.keys():
		WorkerThreadPool.wait_for_task_completion(tid)
	_running.clear()
	for tk: Vector2i in _tiles.keys():
		var t: Dictionary = _tiles[tk]
		if (t["tree_body"] as RID).is_valid():
			PhysicsServer3D.free_rid(t["tree_body"])
