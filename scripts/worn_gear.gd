class_name WornGear
extends RefCounted
## Đồ đeo trên người: thắt lưng da, dây đeo chéo, vỏ kiếm, bao súng, hộp đạn, kèm cả kiếm / súng lúc đang cất.
## Tất cả là MỘT mesh buộc xương (một lệnh vẽ mỗi người), dùng chung cho mọi người cùng lưới thân và cùng bộ đồ.
## Dây cắt theo đúng mặt lưới thân (lát cắt phẳng, bao lồi, trọng số xương nội suy từ thân) nên thân co giãn thế nào
## dây theo thế ấy, đổi lưới người thì dây tự ôm lưới mới.
## Kiếm và súng đang cất buộc vào hai xương phụ AK-melee, AK-gun (scripts/arms_rig.gd thêm vào bộ xương).

const B_MELEE := "AK-melee"
const B_MELEE2 := "AK-melee2"      # thanh thứ hai của song kiếm
const B_GUN := "AK-gun"
const ARM_BONES := ["upper_arm", "forearm", "hand", "f_index", "f_middle", "f_ring", "f_pinky", "thumb"]

## Dựng một bộ mất 20-40 ms (cắt lưới từng tam giác bằng GDScript), cả thuyền đoàn hiện ra cùng lúc thì game đứng tới
## một giây (đo 28/12). Nên: lát cắt của mỗi thân giữ lại dùng chung cho mọi bộ đồ, và ai biết trước mình sẽ cần bộ nào thì
## gọi ask() để luồng phụ tính sẵn (scripts/crew_prep.gd); build() chỉ còn tạo mesh. Chưa kịp xong thì build() tự tính như cũ.
static var _bodies := {}      # Mesh -> thân (_body)
static var _cache := {}       # khoá -> kết quả
static var _jobs := {}        # khoá -> {id, out}: đang tính ở luồng phụ
static var _mx := Mutex.new() # giữ các bảng "cuts" (nhiều luồng cùng cắt một thân)
static var sync_builds := 0   # kiểm thử: số lần phải tính ngay trong khung


## Thân người mặc lưới mesh. Chỉ gom thứ phải đọc ở luồng chính, phần lọc tam giác để _digest().
## Lưới có meta "cpu" (mảng CPU) thì khỏi đọc từ GPU.
static func _body(mesh: Mesh, skin: Skin, sk: Skeleton3D) -> Dictionary:
	if _bodies.has(mesh):
		return _bodies[mesh]
	var a: Array = mesh.get_meta("cpu") if mesh.has_meta("cpu") else mesh.surface_get_arrays(0)
	var names := PackedStringArray()
	var poses: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var nm := str(skin.get_bind_name(i))
		names.append(nm if nm != "" else sk.get_bone_name(skin.get_bind_bone(i)))
		poses.append(skin.get_bind_pose(i))
	var rest := {}
	for bn: String in ["DEF-hips", "DEF-spine.002", "DEF-spine.003"]:
		rest[bn] = sk.get_bone_global_rest(sk.find_bone(bn))
	# Khai đủ khoá từ đầu: luồng khác đang đọc bảng này thì không được thêm khoá.
	var o := {"raw": a, "names": names, "poses": poses, "rest": rest, "cuts": {}, "mx": Mutex.new(), "v": null, "b": null, "w": null, "per": 0, "tri": null, "pts": null}
	_bodies[mesh] = o
	return o


## Lọc lưới thân, một lần cho mỗi thân (luồng nào cần trước thì làm).
static func _digest(bd: Dictionary) -> void:
	var mx: Mutex = bd.mx
	mx.lock()
	if bd.raw != null:
		_filter(bd)
		bd["raw"] = null
	mx.unlock()


static func _filter(bd: Dictionary) -> void:
	var a: Array = bd.raw
	var names: PackedStringArray = bd.names
	var arm := PackedByteArray()
	for nm2 in names:
		var is_arm := 0
		for k: String in ARM_BONES:
			if nm2.contains(k):
				is_arm = 1
		arm.append(is_arm)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := b.size() / v.size()
	# Chỉ giữ tam giác của thân và chân (bỏ tay): lát cắt và chỗ đeo không vướng cánh tay dang ngang lúc đứng nghỉ.
	var keep := PackedByteArray()
	keep.resize(v.size())
	for i in v.size():
		var s := 0.0
		for k in per:
			if arm[b[i * per + k]] == 1:
				s += w[i * per + k]
		keep[i] = 1 if s < 0.55 else 0
	var tri := PackedInt32Array()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, idx.size(), 3):
		if keep[idx[t]] == 1 and keep[idx[t + 1]] == 1 and keep[idx[t + 2]] == 1:
			tri.append_array([idx[t], idx[t + 1], idx[t + 2]])
	var pts := PackedVector3Array()
	for i in v.size():
		if keep[i] == 1 and v[i].y > 0.35:
			pts.append(v[i])
	bd["v"] = v
	bd["b"] = b
	bd["w"] = w
	bd["per"] = per
	bd["tri"] = tri
	bd["pts"] = pts


# ---------- Lát cắt ----------

## Bao lồi của lát cắt thân bởi mặt phẳng (o, nrm): [[Vector2 trong mặt phẳng, {xương: trọng số}], ...] theo vòng.
static func _slice(bd: Dictionary, o: Vector3, nrm: Vector3, ux: Vector3, uy: Vector3) -> Array:
	var cuts: Dictionary = bd.cuts
	var key := [o, nrm, ux]
	_mx.lock()
	var got: Variant = cuts.get(key)
	_mx.unlock()
	if got == null:
		got = _cut(bd, o, nrm, ux, uy)
		_mx.lock()
		cuts[key] = got
		_mx.unlock()
	return got


static func _cut(bd: Dictionary, o: Vector3, nrm: Vector3, ux: Vector3, uy: Vector3) -> Array:
	var v: PackedVector3Array = bd.v
	var tri: PackedInt32Array = bd.tri
	var pts: Array = []
	var seen := {}
	for t in range(0, tri.size(), 3):
		for e in 3:
			var i := tri[t + e]
			var j := tri[t + (e + 1) % 3]
			if i > j:
				var q := i
				i = j
				j = q
			var di := (v[i] - o).dot(nrm)
			var dj := (v[j] - o).dot(nrm)
			if (di < 0.0) == (dj < 0.0):
				continue
			var key := i * 100000 + j
			if seen.has(key):
				continue
			seen[key] = true
			var f := di / (di - dj)
			var p := v[i].lerp(v[j], f) - o
			pts.append([Vector2(p.dot(ux), p.dot(uy)), i, j, f])
	if pts.size() < 3:
		return []
	pts.sort_custom(func(a: Array, b: Array) -> bool: return a[0].x < b[0].x or (a[0].x == b[0].x and a[0].y < b[0].y))
	var hull: Array = []
	for pass_i in 2:
		var start := hull.size()
		for k in pts.size():
			var e2: Array = pts[k] if pass_i == 0 else pts[pts.size() - 1 - k]
			while hull.size() >= start + 2 and ((hull[-1][0] - hull[-2][0]) as Vector2).cross(e2[0] - hull[-1][0]) <= 0.0:
				hull.pop_back()
			hull.append(e2)
		hull.pop_back()
	var out: Array = []
	for h: Array in hull:
		out.append([h[0], _mix(_wt(bd, h[1]), _wt(bd, h[2]), h[3])])
	return out


static func _wt(bd: Dictionary, i: int) -> Dictionary:
	var o := {}
	var per: int = bd.per
	for k in per:
		var w: float = bd.w[i * per + k]
		if w > 0.0:
			var b: int = bd.b[i * per + k]
			o[b] = float(o.get(b, 0.0)) + w
	return o


static func _mix(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
	var o := {}
	for k: int in a:
		o[k] = float(a[k]) * (1.0 - f)
	for k: int in b:
		o[k] = float(o.get(k, 0.0)) + float(b[k]) * f
	return o


## Điểm trên bao lồi theo hướng ang (quanh gốc mặt phẳng): [Vector2, trọng số].
static func _at(hull: Array, ang: float) -> Array:
	var d := Vector2.from_angle(ang)
	for i in hull.size():
		var a: Vector2 = hull[i][0]
		var b: Vector2 = hull[(i + 1) % hull.size()][0]
		var c0 := d.cross(a)
		var c1 := d.cross(b)
		if c0 <= 0.0 and c1 > 0.0:
			var f := c0 / (c0 - c1)
			var p := a.lerp(b, f)
			if p.dot(d) > 0.0:
				return [p, _mix(hull[i][1], hull[(i + 1) % hull.size()][1], f)]
	return []


static func _top4(w: Dictionary) -> Array:
	var ks := w.keys()
	ks.sort_custom(func(a: int, b: int) -> bool: return w[a] > w[b])
	var bi := PackedInt32Array([0, 0, 0, 0])
	var bw := PackedFloat32Array([0, 0, 0, 0])
	var s := 0.0
	for i in mini(4, ks.size()):
		bi[i] = ks[i]
		bw[i] = w[ks[i]]
		s += bw[i]
	for i in 4:
		bw[i] /= maxf(s, 0.0001)
	return [bi, bw]


## Dây da bản rộng width ôm quanh thân theo mặt phẳng (o, nrm). Trả về các điểm giữa mặt ngoài theo góc để gắn khoá, bao.
static func band(m: ArmsMesh, bd: Dictionary, o: Vector3, nrm: Vector3, width: float, lift := 0.0025, thick := 0.0032, seg := 40) -> bool:
	nrm = nrm.normalized()
	var ux := (Vector3.RIGHT - nrm * nrm.x).normalized()
	var uy := nrm.cross(ux)
	var ha := _slice(bd, o - nrm * width * 0.5, nrm, ux, uy)
	var hb := _slice(bd, o + nrm * width * 0.5, nrm, ux, uy)
	if ha.size() < 3 or hb.size() < 3:
		return false
	var rings: Array = []
	var rigs: Array = []
	for i in seg + 1:
		var ang := TAU * (i % seg) / seg
		var pa := _at(ha, ang)
		var pb := _at(hb, ang)
		if pa.is_empty() or pb.is_empty():
			return false
		var a3 := o - nrm * width * 0.5 + ux * (pa[0] as Vector2).x + uy * (pa[0] as Vector2).y
		var b3 := o + nrm * width * 0.5 + ux * (pb[0] as Vector2).x + uy * (pb[0] as Vector2).y
		# Chỗ mặt thân gần song song với mặt cắt (bên hông), dây vẫn giữ đúng bề rộng.
		var ln := a3.distance_to(b3)
		if ln > width * 1.05:
			var c3 := (a3 + b3) * 0.5
			a3 = c3 + (a3 - c3) * (width / ln)
			b3 = c3 + (b3 - c3) * (width / ln)
		# Hướng ra ngoài: vuông góc với mép dây, trong mặt phẳng cắt.
		var e := 0.12
		var q0 := _at(ha, ang - e)
		var q1 := _at(ha, ang + e)
		var od := Vector2.from_angle(ang)
		if not q0.is_empty() and not q1.is_empty():
			var t2 := (q1[0] as Vector2) - (q0[0] as Vector2)
			od = Vector2(t2.y, -t2.x).normalized()
			if od.dot(Vector2.from_angle(ang)) < 0.0:
				od = -od
		var out := ux * od.x + uy * od.y
		var side := (b3 - a3)
		var r := PackedVector3Array([a3 + out * lift, a3 + out * (lift + thick * 0.7), a3 + side * 0.12 + out * (lift + thick), a3 + side * 0.5 + out * (lift + thick * 1.1),
			a3 + side * 0.88 + out * (lift + thick), b3 + out * (lift + thick * 0.7), b3 + out * lift, a3 + side * 0.5 + out * lift])
		rings.append(r)
		rigs.append(_top4(_mix(pa[1], pb[1], 0.5)))
	m.rigs = rigs
	m.loft(rings, false, false, false)
	m.rigs = []
	return true


## Điểm trên mặt thân (bao lồi) của lát cắt ngang cao y, theo hướng ang (0 = trái +X, 90° = trước +Z): [vị trí, hướng ra, trọng số].
static func surface(bd: Dictionary, y: float, ang: float) -> Array:
	var h := _slice(bd, Vector3(0, y, 0), Vector3.UP, Vector3.RIGHT, Vector3(0, 0, 1))
	if h.size() < 3:
		return []
	var p := _at(h, ang)
	var a := _at(h, ang - 0.15)
	var b := _at(h, ang + 0.15)
	if p.is_empty() or a.is_empty() or b.is_empty():
		return []
	var t := (b[0] as Vector2) - (a[0] as Vector2)
	var o := Vector2(t.y, -t.x).normalized()
	if o.dot(p[0]) < 0.0:
		o = -o
	return [Vector3((p[0] as Vector2).x, y, (p[0] as Vector2).y), Vector3(o.x, 0, o.y), p[1]]


## Phải đẩy đoạn thẳng a-b (bán kính r) ra theo hướng out bao nhiêu để không lấn thân.
static func push_out(bd: Dictionary, a: Vector3, b: Vector3, r: float, out: Vector3) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	var o := (out - ab * (out.dot(ab) / l2)).normalized()
	var s := 0.0
	for p: Vector3 in (bd.pts as PackedVector3Array):
		var t := (p - a).dot(ab) / l2
		if t < 0.0 or t > 1.0:
			continue
		var d := p - a - ab * t
		var along := d.dot(o)
		var rest := d.length_squared() - along * along
		if rest < r * r:
			s = maxf(s, along + sqrt(r * r - rest))
	return s


# ---------- Ghép cả bộ ----------

## spec: {melee, slot, gun ("" = không mang), gun_slot}. Trả về {mesh, skin, melee: Transform3D, melee_bone, gun, gun_bone}
## (vị trí đang cất, toạ độ model lúc đứng nghỉ).
static func build(mesh: Mesh, skin: Skin, sk: Skeleton3D, spec: Dictionary) -> Dictionary:
	var key := _key(mesh, spec)
	if ready(key):
		return _cache[key]
	sync_builds += 1
	var out := {}
	_compose(_body(mesh, skin, sk), spec, _shapes(spec), out)
	return _finish(key, out)


static func _key(mesh: Mesh, spec: Dictionary) -> Array:
	return [mesh, spec.melee, spec.slot, spec.gun, spec.gun_slot]


## Nhờ luồng phụ tính sẵn một bộ. Trả về khoá để hỏi ready().
static func ask(mesh: Mesh, skin: Skin, sk: Skeleton3D, spec: Dictionary) -> Array:
	var key := _key(mesh, spec)
	if not _cache.has(key) and not _jobs.has(key):
		var out := {}
		var sp := spec.duplicate()
		_jobs[key] = {"out": out, "id": WorkerThreadPool.add_task(_compose.bind(_body(mesh, skin, sk), sp, _shapes(sp), out), false, "worn_gear")}
	return key


## Bộ này dùng được ngay chưa (luồng phụ vừa xong thì tạo mesh luôn).
static func ready(key: Array) -> bool:
	if _cache.has(key):
		return true
	var j: Dictionary = _jobs.get(key, {})
	if j.is_empty() or not WorkerThreadPool.is_task_completed(j.id):
		return false
	WorkerThreadPool.wait_for_task_completion(j.id)
	_jobs.erase(key)
	_finish(key, j.out)
	return true


## Mỗi khung nhận về nhiều nhất một bộ đã tính xong (kể cả bộ không còn ai hỏi tới).
static func poll() -> void:
	for key: Array in _jobs:
		if WorkerThreadPool.is_task_completed((_jobs[key] as Dictionary).id):
			if _cache.has(key):      # có người cần gấp nên đã tự tính trong lúc chờ
				WorkerThreadPool.wait_for_task_completion((_jobs[key] as Dictionary).id)
				_jobs.erase(key)
			else:
				ready(key)
			return


## Đợi hết việc đang tính dở (thoát game).
static func drain() -> void:
	for key: Array in _jobs:
		WorkerThreadPool.wait_for_task_completion((_jobs[key] as Dictionary).id)
	_jobs.clear()


## Hình vũ khí phải lấy ở luồng chính: kho của Weapons không khoá.
static func _shapes(spec: Dictionary) -> Dictionary:
	return {"sheath": Weapons.sheath_shape(Weapons.blade_key(spec.melee, spec.slot)), "melee": Weapons.melee_shape(spec.melee),
		"gun": Weapons.gun_shape(spec.gun) if str(spec.gun) != "" else null}


static func _finish(key: Array, made: Dictionary) -> Dictionary:
	var out := {"melee": made.melee, "melee_bone": made.melee_bone, "mesh": (made.arms as ArmsMesh).commit()}
	if made.has("melee2"):
		out["melee2"] = made.melee2
	if made.has("gun"):
		out["gun"] = made.gun
		out["gun_bone"] = made.gun_bone
	var gs := Skin.new()
	for b: Array in made.binds:
		gs.add_named_bind(b[0], b[1])
	out["skin"] = gs
	_cache[key] = out
	return out


## Ghép cả bộ thành mảng đỉnh. Chạy được ở luồng phụ: không đụng node, mesh hay kho dùng chung (trừ bd, có khoá).
static func _compose(bd: Dictionary, spec: Dictionary, shapes: Dictionary, out: Dictionary) -> void:
	_digest(bd)
	var m := ArmsMesh.new()
	var names: PackedStringArray = bd.names
	var nb := names.size()
	var hips := names.find("DEF-hips")
	var y0 := ((bd.rest as Dictionary)["DEF-hips"] as Transform3D).origin.y
	# --- Thắt lưng da, khoá, hộp đạn ---
	var by := y0 + ArmsRig.BELT_Y
	m.use(ArmsMesh.HIDE)
	var tilt := Vector3(0.05, 1.0, 0.03)
	band(m, bd, Vector3(0, by, 0), tilt, 0.040, 0.0035, 0.0036, 44)
	var fr := surface(bd, by, PI * 0.5)
	if not fr.is_empty():
		_buckle(m, fr[0] + (fr[1] as Vector3) * 0.0085, fr[1], 0.052, 0.050, _top4(fr[2]))
	var twin := Weapons.pair(spec.melee)
	var px := surface(bd, by - 0.012, PI * (1.42 if twin and spec.slot == "hong" else 0.80))      # hông phải có vỏ kiếm thì túi đạn dời ra sau
	if not px.is_empty():
		_pouch(m, px[0] + (px[1] as Vector3) * 0.024, px[1], _top4(px[2]))
	# --- Kiếm ---
	var mc: Dictionary = ArmsRig.CARRY[Weapons.base(spec.melee)][spec.slot]
	var bk := Weapons.blade_key(spec.melee, spec.slot)
	var mx := _place(bd, mc, bk)
	out["melee"] = mx
	out["melee_bone"] = mc.bone
	m.add(shapes.sheath, mx, nb)
	m.add(shapes.melee, mx, nb, 1)
	if twin:
		# Soi gương qua mặt phẳng giữa người: hông phải, hoặc chéo sau lưng thành chữ X (thanh thứ hai nằm ngoài).
		var flip := Vector3(-1, 1, 1)
		var mc2 := {"bone": mc.bone, "at": (mc.at as Vector3) * flip, "dir": (mc.dir as Vector3) * flip, "up": (mc.up as Vector3) * flip,
			"push": (mc.push as Vector3) * flip, "gap": float(mc.gap) + (0.034 if spec.slot == "lung" else 0.0)}
		var mx2 := _place(bd, mc2, bk)
		out["melee2"] = mx2
		m.add(shapes.sheath, mx2, nb + 2)
		m.add(shapes.melee, mx2, nb + 2, 1)
		if spec.slot != "lung":
			_hanger(m, bd, mx2, spec.melee, by, nb + 2, hips)
	var strap_done := false
	if spec.slot == "lung":
		m.use(ArmsMesh.HIDE)
		band(m, bd, _strap_o(bd, 0.0), ArmsRig.STRAP_N, 0.044)
		strap_done = true
	else:
		_hanger(m, bd, mx, spec.melee, by, nb, hips)
	# --- Súng ---
	if str(spec.gun) != "":
		var gc: Dictionary = (ArmsRig.GUN_CARRY[spec.gun_slot] as Dictionary).duplicate()
		if twin and str(spec.gun_slot) == "lung2":
			gc["gap"] = float(gc.gap) + 0.036
		var gx := _place(bd, gc, spec.gun)
		out["gun"] = gx
		out["gun_bone"] = gc.bone
		var gm := ArmsMesh.new()
		gm.add(shapes.gun)
		# Mỏ cò lên sẵn: shader chỉ xoay được mỏ cò của súng trong tay (toạ độ súng), súng đeo thì xoay ngay ở đây.
		var pv := Vector3(0, 0.058, 0)
		var cb := Basis(Vector3.RIGHT, -0.85)
		for i in gm.v.size():
			if roundi(gm.c[i].a * 5.0) == 3:
				gm.v[i] = pv + cb * (gm.v[i] - pv)
				gm.n[i] = cb * gm.n[i]
		m.add(gm, gx, nb + 1, 2)
		if bool(gc.get("strap", false)):
			var sling := str(spec.gun_slot).begins_with("lung")      # dây của súng dài: súng rời lưng thì dây đi theo
			m.use(ArmsMesh.DARK_HIDE if sling else ArmsMesh.HIDE)
			m.group = 2 if sling else 0
			band(m, bd, _strap_o(bd, 0.055 if strap_done else 0.0), ArmsRig.STRAP_N, 0.036 if sling else 0.050, 0.0025 if not strap_done else 0.004)
			m.group = 0
		if not str(spec.gun_slot).begins_with("lung"):
			_holster(m, gx, nb + 1)
	m.rig_rest(hips)
	# --- Chỉ giữ những xương thật sự dùng ---
	var remap := {}
	var binds: Array = []
	for i in m.bones.size():
		var bi := m.bones[i] if m.weights[i] > 0.0 else -1
		if bi < 0:
			m.bones[i] = 0
			continue
		if not remap.has(bi):
			remap[bi] = binds.size()
			if bi >= nb:
				var extra: Array = [[B_MELEE, "melee"], [B_GUN, "gun"], [B_MELEE2, "melee2"]][bi - nb]
				binds.append([extra[0], (out[extra[1]] as Transform3D).affine_inverse()])
			else:
				binds.append([names[bi], bd.poses[bi]])
		m.bones[i] = remap[bi]
	out["binds"] = binds
	out["arms"] = m


static func _strap_o(bd: Dictionary, side: float) -> Vector3:
	return ((bd.rest as Dictionary)["DEF-spine.003"] as Transform3D).origin + ArmsRig.STRAP_AT + Vector3(side, 0, 0)


## Chỗ đeo: gốc theo xương + độ lệch trong bảng, rồi đẩy ra khỏi mặt thân đúng khoảng hở.
static func _place(bd: Dictionary, c: Dictionary, id: String) -> Transform3D:
	var z: Vector3 = (c.dir as Vector3).normalized()
	var y: Vector3 = c.up
	y = (y - z * y.dot(z)).normalized()
	var b := Basis(y.cross(z), y, z)
	var at := ((bd.rest as Dictionary)[c.bone] as Transform3D).origin + (c.at as Vector3)
	var span: Array = ArmsRig.SPAN[id]
	var ref: float = Weapons.BLADE[id].mouth if Weapons.BLADE.has(id) else 0.0
	var o := at - z * ref
	var push: Vector3 = (c.push as Vector3).normalized()
	var s := 0.0
	for seg: Array in span:
		s = maxf(s, push_out(bd, o + b * (seg[0] as Vector3), o + b * (seg[1] as Vector3), float(seg[2]) + float(c.get("gap", 0.004)), push))
	return Transform3D(b, o + push * s)


static func _buckle(m: ArmsMesh, at: Vector3, out: Vector3, w: float, h: float, rig: Array) -> void:
	m.use(ArmsMesh.BRASS)
	var x := Vector3.UP.cross(out).normalized()
	var xf := Transform3D(Basis(x, Vector3.UP, out), at)
	var k := m.v.size()
	var t := 0.0065
	for e: Array in [[Vector3(w, t, 0.005), Vector3(0, h * 0.5, 0)], [Vector3(w, t, 0.005), Vector3(0, -h * 0.5, 0)], [Vector3(t, h, 0.005), Vector3(w * 0.5, 0, 0)], [Vector3(t, h, 0.005), Vector3(-w * 0.5, 0, 0)], [Vector3(w * 0.9, 0.004, 0.004), Vector3(0, 0, 0.001)]]:
		var bx := ArmsMesh.new()
		bx.use(ArmsMesh.BRASS)
		bx.box(e[0], e[1], Vector3.ZERO, 0.0015)
		m.add(bx, xf)
	_rig_from(m, k, rig)


static func _rig_from(m: ArmsMesh, from: int, rig: Array) -> void:
	for i in m.v.size() - from:
		m.bones.append_array(rig[0])
		m.weights.append_array(rig[1])


## Hộp đạn giấy: hộp da nắp lật, khuy đồng.
static func _pouch(m: ArmsMesh, at: Vector3, out: Vector3, rig: Array) -> void:
	var x := Vector3.UP.cross(out).normalized()
	var xf := Transform3D(Basis(x, Vector3.UP, out), at)
	var k := m.v.size()
	var p := ArmsMesh.new()
	p.use(ArmsMesh.DARK_HIDE)
	p.box(Vector3(0.098, 0.070, 0.036), Vector3(0, -0.012, 0), Vector3.ZERO, 0.008)
	p.box(Vector3(0.102, 0.050, 0.0045), Vector3(0, 0.001, 0.0195), Vector3(0.05, 0, 0), 0.0015)
	p.box(Vector3(0.102, 0.0045, 0.040), Vector3(0, 0.0245, 0.0), Vector3.ZERO, 0.0015)
	p.use(ArmsMesh.BRASS)
	p.lathe([[0.0, 0.0055], [0.003, 0.0045], [0.0042, 0.001]], Transform3D(Basis.IDENTITY, Vector3(0, -0.016, 0.0225)), 8)
	m.add(p, xf)
	_rig_from(m, k, rig)


## Hai quai da treo vỏ kiếm từ thắt lưng: đầu trên theo hông, đầu dưới theo vỏ (vỏ lắc thì quai kéo theo).
static func _hanger(m: ArmsMesh, bd: Dictionary, mx: Transform3D, id: String, by: float, b_sheath: int, _hips: int) -> void:
	if id == "dao" or id == "riu":
		return
	var b: Dictionary = Weapons.BLADE[Weapons.blade_key(id)]
	var mouth := mx * Vector3(0, 0, float(b.mouth) + 0.028)
	var mid := mx * Vector3(0, Weapons.bow_at(id, 0.36), 0.36)
	m.use(ArmsMesh.HIDE)
	for e: Array in [[mouth, atan2(mouth.z, mouth.x) + 0.05], [mid, atan2(mouth.z, mouth.x) - 0.75]]:
		var s := surface(bd, by, e[1])
		if s.is_empty():
			continue
		var a: Vector3 = s[0] + (s[1] as Vector3) * 0.0075
		var z: Vector3 = e[0]
		var dirv := z - a
		if dirv.length() < 0.015:
			dirv = Vector3(0, -0.02, 0)
		var pts: Array = []
		var rg: Array = []
		var top := _top4(s[2])
		for i in 6:
			var f := i / 5.0
			pts.append(a.lerp(z, f) + (s[1] as Vector3) * 0.010 * sin(f * PI))
			var w := {}
			for k in 4:
				if top[1][k] > 0.0:
					w[top[0][k]] = float(top[1][k]) * (1.0 - f)
			w[b_sheath] = f
			rg.append(_top4(w))
		m.rigs = rg
		m.sweep(pts, [ArmsMesh.slab(0.0095, 0.0016, 0.0006)], false, dirv.cross(s[1]).normalized() if absf(dirv.normalized().dot(s[1])) < 0.95 else Vector3(0, 0, 1))
		m.rigs = []
	# Đai da ôm vỏ ở hai chỗ treo.
	var ring := ArmsMesh.new()
	ring.use(ArmsMesh.HIDE)
	for zz: float in [float(b.mouth) + 0.028, 0.36]:
		var y := Weapons.bow_at(id, zz)
		var w2 := 0.0295 if id == "kiem_cong" else 0.0215
		ring.sweep([Vector3(0, y, zz - 0.009), Vector3(0, y, zz + 0.009)], [ArmsMesh.oval(0.0118, w2, 12)])
	m.add(ring, mx, b_sheath)


## Bao súng ngắn: ống da ôm nòng, đuôi khâu, vòng móc lên dây.
static func _holster(m: ArmsMesh, gx: Transform3D, bone: int) -> void:
	var h := ArmsMesh.new()
	h.use(ArmsMesh.HIDE)
	h.sweep([Vector3(0, 0.050, 0.088), Vector3(0, 0.052, 0.14), Vector3(0, 0.058, 0.215), Vector3(0, 0.060, 0.246)],
		[ArmsMesh.oval(0.0235, 0.0375, 14), ArmsMesh.oval(0.0225, 0.0360, 14), ArmsMesh.oval(0.0195, 0.0310, 14), ArmsMesh.oval(0.0120, 0.0180, 14)], true, Vector3.RIGHT, false, true)
	h.sweep([Vector3(0, 0.050, 0.088), Vector3(0, 0.052, 0.14)], [ArmsMesh.oval(0.0210, 0.0350, 14), ArmsMesh.oval(0.0200, 0.0335, 14)], true, Vector3.RIGHT, false, false, true)
	h.use(ArmsMesh.DARK_HIDE)
	h.sweep([Vector3(0, 0.050, 0.086), Vector3(0, 0.050, 0.098)], [ArmsMesh.oval(0.0252, 0.0392, 14)], true, Vector3.RIGHT, false, false)
	m.add(h, gx, bone)
