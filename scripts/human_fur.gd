class_name HumanFur
extends RefCounted
## Áo da lông của bộ tộc phương bắc (AH16), dựng trên hệ nhân vật có sẵn: lấy thân đã mặc đồ rộng của HumanCloth,
## đẩy chỗ có vải ra theo pháp tuyến thành lớp da lông dày (giữ nguyên trọng số xương nên không bao giờ lòi thân
## bên trong ra), rồi thêm vạt áo dài quanh hông, viền lông ở gấu / cổ tay / miệng ủng, mũ trùm (đội lên hoặc
## lật ra sau), thắt lưng. Tất cả là MỘT mesh hai mặt: mặt da (đầu, cổ) và mặt lông.
## Trang phục có khoá "fur": {"hood": "len" | "xuong", "yoke": 0..1, "furry": 0..1}; màu: shirt = da áo,
## vest = lông viền, sash = thắt lưng / găng, trousers, boots.

const HumanCloth := preload("res://scripts/human_cloth.gd")
const FLAGS := {"sleeves": true, "boots": true, "neck": false, "sash": false}
const KINDS := ["len", "xuong"]

## Các bộ áo của bộ tộc: màu đất, màu lông thú, đỏ gạch từ đất son. Tự phối, không theo hoa văn của dân tộc nào.
const VARIANTS := [
	{"shirt": Color(0.55, 0.41, 0.27), "vest": Color(0.86, 0.82, 0.74), "sash": Color(0.26, 0.15, 0.10), "trousers": Color(0.42, 0.33, 0.25), "boots": Color(0.50, 0.40, 0.30), "fur": {"hood": "len", "yoke": 1.0, "furry": 0.0}},
	{"shirt": Color(0.38, 0.28, 0.20), "vest": Color(0.72, 0.62, 0.48), "sash": Color(0.55, 0.22, 0.13), "trousers": Color(0.56, 0.49, 0.40), "boots": Color(0.33, 0.25, 0.19), "fur": {"hood": "len", "yoke": 0.0, "furry": 1.0}},
	{"shirt": Color(0.70, 0.63, 0.52), "vest": Color(0.36, 0.28, 0.22), "sash": Color(0.24, 0.17, 0.13), "trousers": Color(0.34, 0.28, 0.23), "boots": Color(0.62, 0.55, 0.45), "fur": {"hood": "len", "yoke": 0.8, "furry": 0.6}},
	{"shirt": Color(0.50, 0.27, 0.17), "vest": Color(0.88, 0.85, 0.78), "sash": Color(0.20, 0.14, 0.11), "trousers": Color(0.46, 0.38, 0.29), "boots": Color(0.44, 0.34, 0.25), "fur": {"hood": "xuong", "yoke": 0.0, "furry": 0.0}},
	{"shirt": Color(0.45, 0.42, 0.38), "vest": Color(0.80, 0.78, 0.74), "sash": Color(0.42, 0.20, 0.13), "trousers": Color(0.30, 0.28, 0.27), "boots": Color(0.42, 0.40, 0.38), "fur": {"hood": "xuong", "yoke": 0.7, "furry": 1.0}},
	{"shirt": Color(0.53, 0.43, 0.31), "vest": Color(0.30, 0.22, 0.17), "sash": Color(0.50, 0.21, 0.13), "trousers": Color(0.50, 0.40, 0.29), "boots": Color(0.30, 0.22, 0.17), "fur": {"hood": "len", "yoke": 0.0, "furry": 0.3}},
]

static var _made := {}      # "m_len" -> ArrayMesh
static var _mats := {}      # "m" / "f" -> ShaderMaterial


## Mặc áo lông cho người vừa dựng (human.gd gọi ở cuối _dress).
static func dress(h: Human, d: Dictionary) -> void:
	var g := "f" if bool(d["female"]) else "m"
	var fur: Dictionary = h.outfit["fur"]
	var skin_mat: Material = h.body.material_override
	h.body.mesh = mesh(d, str(fur.get("hood", "len")))
	h.body.material_override = null
	h.body.set_surface_override_material(0, skin_mat)
	h.body.set_surface_override_material(1, _mat(g, d["land"]))
	h.body.set_instance_shader_parameter("cut", Vector4(float(fur.get("furry", 0.0)), float(fur.get("yoke", 0.0)), 0.0, 0.0))


## Ngồi trong lỗ xuồng thì vạt áo nhét dưới vành: giấu phần dưới thắt lưng để không thò qua mặt boong.
static func tuck(h: Human, on: bool) -> void:
	var fur: Dictionary = h.outfit.get("fur", {})
	h.body.set_instance_shader_parameter("cut", Vector4(float(fur.get("furry", 0.0)), float(fur.get("yoke", 0.0)), 1.0 if on else 0.0, 0.0))


## Trang phục (dict cho Human.create) số i của bộ tộc. female: 0 nam, 1 nữ. hood: "" theo bộ, hoặc "len" / "xuong".
static func outfit(i: int, female: int, hood := "") -> Dictionary:
	var o: Dictionary = (Human.OUTFITS["north"] as Dictionary).duplicate(true)
	o.merge((VARIANTS[i % VARIANTS.size()] as Dictionary).duplicate(true), true)
	if hood != "":
		(o["fur"] as Dictionary)["hood"] = hood
	o["female"] = female == 1
	o["skin"] = [1, 2, 0, 2, 1, 3][i % 6]
	o["hair"] = [0, 1, 0, 3, 1, 0][i % 6]
	# Đội mũ trùm thì tóc cắt sát (tóc dài xuyên qua mũ); lật mũ thì nữ búi tóc.
	if str((o["fur"] as Dictionary)["hood"]) == "len":
		o["hair_style"] = "buzzed_f" if female == 1 else "buzzed"
	else:
		o["hair_style"] = "buzzed_f" if female == 1 else "parted"      # nữ lật mũ thì đội mũ lông tròn
	o["beard"] = female == 0 and i % 3 == 1
	return o


static func _mat(g: String, land: Dictionary) -> ShaderMaterial:
	if not _mats.has(g):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/north_fur.gdshader")
		for k: String in land:
			m.set_shader_parameter(k, land[k])
		_mats[g] = m
	return _mats[g]


static func ready_for(d: Dictionary, hood: String) -> bool:
	return _made.has(("f_" if bool(d["female"]) else "m_") + hood)


## Áo của giới này (0 nam, 1 nữ) đã may xong mọi kiểu mũ.
static func ready_all(female: int) -> bool:
	for k: String in KINDS:
		if not _made.has(("f_" if female == 1 else "m_") + k):
			return false
	return true


static func mesh(d: Dictionary, hood: String) -> ArrayMesh:
	var key := ("f_" if bool(d["female"]) else "m_") + hood
	if not _made.has(key):
		store(key, arrays(d, hood))
	return _made[key]


## Nạp mảng đã tính ở luồng phụ thành mesh (luồng chính).
static func store(key: String, surf: Array) -> void:
	var m := ArrayMesh.new()
	for a: Array in surf:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_made[key] = m


# ================= Tính mảng đỉnh =================

## Bộ gom đỉnh có trọng số xương cho phần thêm.
class W:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var rest := PackedFloat32Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var idx := PackedInt32Array()
	var stride := 4
	var kind := 0

	## w: [[xương, trọng số]...] tối đa 4.
	func vert(p: Vector3, nn: Vector3, w: Array, f := 0.0, c := Color.WHITE) -> int:
		v.append(p)
		n.append(nn)
		uv.append(Vector2.ZERO)
		uv2.append(Vector2(kind, f))
		col.append(c)
		rest.append_array(PackedFloat32Array([p.x, p.y, p.z, 0.0]))
		var sum := 0.0
		for e: Array in w:
			sum += float(e[1])
		for k in stride:
			bones.append(int(w[k][0]) if k < w.size() else 0)
			weights.append(float(w[k][1]) / sum if k < w.size() else 0.0)
		return v.size() - 1

	func tri(a: int, b: int, c: int) -> void:
		# Mặt trước theo chiều kim đồng hồ nhìn từ phía pháp tuyến.
		if (v[b] - v[a]).cross(v[c] - v[a]).dot(n[a] + n[b] + n[c]) > 0.0:
			idx.append_array(PackedInt32Array([a, c, b]))
		else:
			idx.append_array(PackedInt32Array([a, b, c]))


## Trả [mặt da, mặt lông] cho một giới và một kiểu mũ. Không đụng tới node nên chạy được ở luồng phụ.
static func arrays(d: Dictionary, hood: String) -> Array:
	var land: Dictionary = d["land"]
	var female := bool(d["female"])
	var fl := FLAGS.duplicate()
	fl["female"] = female
	var src: Array = HumanCloth.build_arrays(d["base"], land, fl)
	var v: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var tan: PackedFloat32Array = src[Mesh.ARRAY_TANGENT]
	var rest: PackedFloat32Array = src[Mesh.ARRAY_CUSTOM0]
	var bones: PackedInt32Array = src[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = src[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var stride := bones.size() / v.size()
	var sx: float = land["shoulder_x"]
	var ay: float = land["armpit_y"]
	var wx: float = land["wrist_x"]
	var collar: float = land["collar"]
	var waist: float = land["waist"]
	var crotch: float = land["crotch"]
	var knee: float = land["knee"]
	var ankle: float = land["ankle"]
	var boot := knee - 0.07
	var num := v.size()
	var is_skin := PackedByteArray()
	is_skin.resize(num)
	var o := PackedVector3Array()      # đỉnh lớp lông
	o.resize(num)
	for k in num:
		var r := Vector3(rest[k * 4], rest[k * 4 + 1], rest[k * 4 + 2])
		var ax := absf(r.x)
		var t := 0.0
		if ax > sx and r.y > ay:
			if ax > wx - 0.01:
				t = 0.0035                                        # găng
			else:
				t = lerpf(0.016, 0.021, clampf((ax - sx) / 0.2, 0.0, 1.0))
		else:
			var neck := collar + 0.01 - maxf(r.z, 0.0) * 0.35 + maxf(-r.z, 0.0) * 0.1
			if r.y > neck:
				is_skin[k] = 1
			elif r.y > crotch:
				t = lerpf(0.008, 0.024, smoothstep(neck, neck - 0.07, r.y))
			elif r.y > boot:
				# Mặt trong đùi giữ mỏng, hai ống khỏi cấn nhau.
				t = lerpf(0.010, 0.001, smoothstep(0.1, 0.8, -n[k].x * signf(r.x)))
			else:
				t = lerpf(0.002, 0.018, smoothstep(ankle - 0.035, ankle + 0.01, r.y))      # bàn chân nằm trong ủng (_boot)
				if n[k].y < -0.2:
					t = 0.0                                       # đế ủng không lún xuống đất
		o[k] = v[k] + n[k] * t
	# --- Chia tam giác ---
	var surf: Array = []
	var fur := W.new()
	fur.stride = stride
	for s in 2:
		var remap := PackedInt32Array()
		remap.resize(num)
		remap.fill(-1)
		var a_v := PackedVector3Array()
		var a_n := PackedVector3Array()
		var a_uv := PackedVector2Array()
		var a_t := PackedFloat32Array()
		var a_r := PackedFloat32Array()
		var a_b := PackedInt32Array()
		var a_w := PackedFloat32Array()
		var a_i := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var c := int(is_skin[idx[t]]) + int(is_skin[idx[t + 1]]) + int(is_skin[idx[t + 2]])
			if (s == 0 and c == 0) or (s == 1 and c == 3):
				continue
			for e in 3:
				var k := idx[t + e]
				if remap[k] < 0:
					remap[k] = a_v.size()
					a_v.append(v[k] if s == 0 else o[k])
					a_n.append(n[k])
					a_uv.append(uv[k])
					for q in 4:
						a_t.append(tan[k * 4 + q])
						a_r.append(rest[k * 4 + q])
					for q in stride:
						a_b.append(bones[k * stride + q])
						a_w.append(weights[k * stride + q])
				a_i.append(remap[k])
		if s == 0:
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = a_v
			arr[Mesh.ARRAY_NORMAL] = a_n
			arr[Mesh.ARRAY_TANGENT] = a_t
			arr[Mesh.ARRAY_TEX_UV] = a_uv
			arr[Mesh.ARRAY_CUSTOM0] = a_r
			arr[Mesh.ARRAY_BONES] = a_b
			arr[Mesh.ARRAY_WEIGHTS] = a_w
			arr[Mesh.ARRAY_INDEX] = a_i
			surf.append(arr)
		else:
			fur.v = a_v
			fur.n = a_n
			fur.uv = a_uv
			fur.rest = a_r
			fur.bones = a_b
			fur.weights = a_w
			fur.idx = a_i
			fur.uv2.resize(a_v.size())
			fur.col.resize(a_v.size())
			fur.col.fill(Color.WHITE)
	_extras(fur, d, o, rest, hood)
	var arr2 := []
	arr2.resize(Mesh.ARRAY_MAX)
	arr2[Mesh.ARRAY_VERTEX] = fur.v
	arr2[Mesh.ARRAY_NORMAL] = fur.n
	arr2[Mesh.ARRAY_TEX_UV] = fur.uv
	arr2[Mesh.ARRAY_TEX_UV2] = fur.uv2
	arr2[Mesh.ARRAY_COLOR] = fur.col
	arr2[Mesh.ARRAY_CUSTOM0] = fur.rest
	arr2[Mesh.ARRAY_BONES] = fur.bones
	arr2[Mesh.ARRAY_WEIGHTS] = fur.weights
	arr2[Mesh.ARRAY_INDEX] = fur.idx
	surf.append(arr2)
	return surf


static func _bone(n: String) -> int:
	return HumanBody._ual_names.find(n)


## Nửa rộng, mặt trước, mặt sau của lớp áo quanh độ cao y.
static func _ext(o: PackedVector3Array, rest: PackedFloat32Array, y: float, sx: float) -> Vector3:
	var e := Vector3(0.05, -1.0, 1.0)
	for k in o.size():
		if absf(rest[k * 4 + 1] - y) > 0.02 or absf(rest[k * 4]) > sx + 0.05:
			continue
		e.x = maxf(e.x, absf(o[k].x))
		e.y = maxf(e.y, o[k].z)
		e.z = minf(e.z, o[k].z)
	return e


static func _oval(e: Vector3, a: float, y: float) -> Vector3:
	var dd := Vector2(sin(a), cos(a))
	var bz := (e.y - e.z) * 0.5
	var t := pow(pow(absf(dd.x) / e.x, 2.5) + pow(absf(dd.y) / bz, 2.5), -0.4)
	return Vector3(dd.x * t, y, (e.y + e.z) * 0.5 + dd.y * t)


static func _extras(w: W, d: Dictionary, o: PackedVector3Array, rest: PackedFloat32Array, hood: String) -> void:
	var land: Dictionary = d["land"]
	var female := bool(d["female"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 31 if female else 17
	var hips := _bone("DEF-hips")
	var sp1 := _bone("DEF-spine.001")
	var sp3 := _bone("DEF-spine.003")
	var neck := _bone("DEF-neck")
	var head := _bone("DEF-head")
	var glob: Array = d["global"]
	var waist: float = land["waist"]
	var crotch: float = land["crotch"]
	var collar: float = land["collar"]
	var sx: float = land["shoulder_x"]
	# ---------- Vạt áo ----------
	var y0 := waist + 0.03
	var y1 := crotch - (0.17 if female else 0.13)
	var ext := _ext(o, rest, y0, sx)
	var hip := ext
	var yy := y0
	while yy > crotch + 0.02:
		var e := _ext(o, rest, yy, sx)
		hip = Vector3(maxf(hip.x, e.x), maxf(hip.y, e.y), minf(hip.z, e.z))
		yy -= 0.03
	var hj := (glob[_bone("DEF-thigh.L")] as Transform3D).origin.y
	var cols := 32
	var rows := 8
	# Vạt áo mượn trọng số của lớp quần ngay bên trong: đùi đưa tới đâu vạt đi tới đó, nên ngồi hay chạy đùi không
	# thò qua áo. Giữa hai chân thì chuyển nhanh từ đùi này sang đùi kia; phía sau giữ lại một ít theo hông.
	var cand := PackedInt32Array()
	for k in w.v.size():
		var ry := w.rest[k * 4 + 1]
		if absf(w.rest[k * 4]) < sx + 0.02 and ry > y1 - 0.10 and ry < y0 + 0.05:
			cand.append(k)
	var wt := func(p: Vector3, f: float) -> Array:
		var side := smoothstep(-0.03, 0.03, p.x)
		var acc := {}
		for sg: float in [1.0, -1.0]:
			var share := side if sg > 0.0 else 1.0 - side
			if share < 0.002:
				continue
			var q := Vector3(maxf(p.x * sg, 0.05) * sg, p.y, p.z)
			var best := -1
			var bd := 1e9
			for k in cand:
				if w.rest[k * 4] * sg < 0.0:
					continue
				var dq := w.v[k].distance_squared_to(q)
				if dq < bd:
					bd = dq
					best = k
			if best < 0:
				continue
			for e in w.stride:
				var bw0 := w.weights[best * w.stride + e]
				if bw0 > 0.0:
					var bi := w.bones[best * w.stride + e]
					acc[bi] = float(acc.get(bi, 0.0)) + bw0 * share
		if p.z < 0.0:
			var keep := 0.16 * f * smoothstep(0.0, 0.08, -p.z)
			for bi: int in acc:
				acc[bi] = float(acc[bi]) * (1.0 - keep)
			acc[hips] = float(acc.get(hips, 0.0)) + keep
		var list: Array = []
		for bi: int in acc:
			list.append([bi, acc[bi]])
		list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
		return list.slice(0, 4)
	w.kind = 1
	var grid: Array = []
	var hem_pts: Array = []
	for r in rows + 1:
		var f := float(r) / rows
		var y := lerpf(y0, y1, f)
		var open := smoothstep(0.0, 0.28, f)
		var e := ext.lerp(Vector3(hip.x + 0.014, hip.y + 0.016, hip.z - 0.014), open)
		if y < hj:
			# Dưới khớp háng vạt buông sát đùi: ngồi xuống nó nằm trên đùi chứ không vểnh thành vành.
			var et := _ext(o, rest, y, sx)
			var hug := smoothstep(hj, hj - 0.10, y)
			e = e.lerp(Vector3(maxf(et.x + 0.016, e.x - 0.03), et.y + 0.024, maxf(et.z - 0.030, e.z)), hug)
		e += Vector3(0.012, 0.004, -0.006) * f
		if r == 0:
			e -= Vector3(0.004, 0.004, -0.004)
		var row := PackedInt32Array()
		for c in cols + 1:
			var a := TAU * c / cols
			var p := _oval(e, a, y)
			var fold := 0.006 * f * sin(a * 9.0 + 0.7 * sin(a * 2.0))
			p += Vector3(sin(a), 0, cos(a)) * fold
			if female:
				p.y -= 0.05 * f * smoothstep(0.2, 1.0, -cos(a))     # vạt sau của nữ dài hơn
			var nn := Vector3(sin(a) / e.x, 1.2, cos(a) / maxf(0.05, (e.y - e.z) * 0.5)).normalized()
			row.append(w.vert(p, nn, wt.call(p, f), f))
			if r == rows and c < cols:
				hem_pts.append([p, nn, wt.call(p, 1.0)])
		grid.append(row)
	for r in rows:
		for c in cols:
			w.tri(grid[r][c], grid[r][c + 1], grid[r + 1][c + 1])
			w.tri(grid[r][c], grid[r + 1][c + 1], grid[r + 1][c])
	_ruff(w, hem_pts, 0.017, 0.016, 3, rng, true, 1.0)
	# ---------- Thắt lưng ----------
	var be := _ext(o, rest, waist + 0.055, sx) + Vector3(0.006, 0.006, -0.006)
	var bw := func(p: Vector3) -> Array: return [[hips, 0.6], [sp1, 0.4]] if p.y < waist + 0.06 else [[hips, 0.45], [sp1, 0.55]]
	w.kind = 4
	var rows_b: Array = []
	for q: Array in [[0.018, -0.008], [0.026, 0.004], [0.056, 0.005], [0.076, 0.004], [0.084, -0.008]]:
		var row := PackedInt32Array()
		for c in 29:
			var a := TAU * c / 28.0
			var p := _oval(be + Vector3(q[1], q[1], -float(q[1])), a, waist + float(q[0]))
			row.append(w.vert(p, Vector3(sin(a), (float(q[0]) - 0.05) * 6.0, cos(a)).normalized(), bw.call(p)))
		rows_b.append(row)
	for r in 4:
		for c in 28:
			w.tri(rows_b[r][c], rows_b[r][c + 1], rows_b[r + 1][c + 1])
			w.tri(rows_b[r][c], rows_b[r + 1][c + 1], rows_b[r + 1][c])
	w.kind = 5
	var hw: Array = [[hips, 0.75], [sp1, 0.25]]
	# Khoá xương, túi da bên hông, vỏ dao.
	_block(w, _oval(be, 0.0, waist + 0.052) + Vector3(0, 0, 0.012), Vector3(0.030, 0.014, 0.012), 0.0, hw, Color(0.72, 0.66, 0.52))
	_block(w, _oval(be, 1.15, waist - 0.005) + Vector3(0.022, 0, 0.012), Vector3(0.052, 0.058, 0.026), 1.15, hw, Color(0.13, 0.075, 0.04))
	_block(w, _oval(be, 1.15, waist + 0.03) + Vector3(0.030, 0, 0.015), Vector3(0.055, 0.022, 0.028), 1.15, hw, Color(0.20, 0.12, 0.07))
	_block(w, _oval(be, -1.25, waist - 0.05) + Vector3(-0.026, 0, 0.012), Vector3(0.018, 0.085, 0.010), -1.25, hw, Color(0.17, 0.10, 0.055))
	_block(w, _oval(be, -1.25, waist + 0.065) + Vector3(-0.026, 0, 0.012), Vector3(0.012, 0.034, 0.010), -1.25, hw, Color(0.66, 0.60, 0.48))
	# ---------- Viền cổ tay, miệng ủng ----------
	var cuff := float(land["sleeve_long"]) - 0.016
	for sg: float in [1.0, -1.0]:
		var pts := _around(w, o, rest, func(r: Vector3) -> bool: return absf(r.x * sg - cuff) < 0.014 and r.y > float(land["armpit_y"]), 0, 12, 0.006)
		_ruff(w, pts, 0.015, 0.013, 3, rng)
		var boot := float(land["knee"]) - 0.075
		pts = _around(w, o, rest, func(r: Vector3) -> bool: return absf(r.y - boot) < 0.016 and r.x * sg > 0.0, 1, 14, 0.004)
		_ruff(w, pts, 0.015, 0.013, 3, rng)
		_boot(w, rest, sg, float(land["ankle"]), glob)
	# ---------- Cổ áo dựng, mũ ----------
	_cowl(w, collar, (glob[neck] as Transform3D).origin, head, neck, sp3, hood == "len")
	if hood == "len":
		_hood_up(w, float(d["top"]), collar, head, neck, sp3, rng, female)
	else:
		_hood_down(w, float(d["top"]), collar, (glob[neck] as Transform3D).origin, neck, sp3, rng)
		if female:
			_cap(w, float(d["top"]), head, rng)


## Vòng điểm bám quanh một khúc tay (axis 0: dọc x) hoặc ống chân (axis 1: dọc y) của lớp áo.
## Trả [[điểm, pháp tuyến, trọng số]...] theo thứ tự góc.
static func _around(w: W, o: PackedVector3Array, rest: PackedFloat32Array, pick: Callable, axis: int, m: int, lift: float) -> Array:
	var at := PackedInt32Array()
	var c := Vector3.ZERO
	for k in o.size():
		if pick.call(Vector3(rest[k * 4], rest[k * 4 + 1], rest[k * 4 + 2])):
			at.append(k)
			c += o[k]
	if at.is_empty():
		return []
	c /= at.size()
	var rad := 0.0
	for k in at:
		var q := o[k] - c
		q[axis] = 0.0
		rad = maxf(rad, q.length())
	# Trọng số: lấy của đỉnh gần nhất trong mesh lông (w.v đang chứa lớp bám thân ở đầu mảng).
	var out: Array = []
	for i in m:
		var a := TAU * i / m
		var dd := Vector3(0, cos(a), sin(a)) if axis == 0 else Vector3(cos(a), 0, sin(a))
		var p := c + dd * (rad + lift)
		var best := 0
		var bd := 1e9
		for k in w.v.size():
			var q := w.v[k].distance_squared_to(p)
			if q < bd:
				bd = q
				best = k
		var ws: Array = []
		for s in mini(4, w.stride):
			ws.append([w.bones[best * w.stride + s], w.weights[best * w.stride + s] + 0.00001])
		out.append([p, dd, ws])
	return out


## Viền lông: lõi ống + các túm lông nhọn chĩa ra. pts = vòng kín [[điểm, hướng ra, trọng số]].
static func _ruff(w: W, pts: Array, r: float, hair: float, per: int, rng: RandomNumberGenerator, closed := true, f2 := 0.0) -> void:
	var m := pts.size()
	if m < 3:
		return
	w.kind = 2
	var seg := 6
	var rings: Array = []
	var frames: Array = []
	for i in m:
		var p: Vector3 = pts[i][0]
		var pn: Vector3 = pts[(i + 1) % m][0] if closed or i < m - 1 else p
		var pp: Vector3 = pts[(i - 1 + m) % m][0] if closed or i > 0 else p
		var t := (pn - pp).normalized()
		var out: Vector3 = pts[i][1]
		out = (out - t * out.dot(t)).normalized()
		var up := t.cross(out)
		frames.append([p, out, up, pts[i][2]])
		var row := PackedInt32Array()
		var rr := r * rng.randf_range(0.88, 1.12)
		for k in seg:
			var a := TAU * k / seg
			var dd := out * cos(a) + up * sin(a)
			row.append(w.vert(p + dd * rr, dd, pts[i][2], f2, Color(0.35 + 0.25 * maxf(0.0, cos(a)), 0, 0)))
		rings.append(row)
	for i in (m if closed else m - 1):
		var j := (i + 1) % m
		for k in seg:
			var k1 := (k + 1) % seg
			w.tri(rings[i][k], rings[i][k1], rings[j][k1])
			w.tri(rings[i][k], rings[j][k1], rings[j][k])
	for i in (m if closed else m - 1):
		var j := (i + 1) % m
		for q in per * 7:
			var f := rng.randf()
			var near: Array = frames[i] if f < 0.5 else frames[j]
			var p := (frames[i][0] as Vector3).lerp(frames[j][0], f)
			var a := rng.randf_range(-1.7, 1.7)
			var out: Vector3 = near[1]
			var up: Vector3 = near[2]
			var dd := (out * cos(a) + up * sin(a)).normalized()
			var t := out.cross(up).normalized()
			var side := (t * cos(q * 1.3) + dd.cross(t) * sin(q * 1.3)).normalized() * r * rng.randf_range(0.20, 0.34)
			var tip := p + dd * (r + hair * rng.randf_range(0.6, 1.15)) + t * rng.randf_range(-0.55, 0.55) * hair - Vector3(0, hair * 0.25, 0)
			var root := p + dd * r * 0.55
			var c0 := w.vert(root - side, dd, near[3], f2, Color(0.42, 0, 0))
			var c1 := w.vert(root + side, dd, near[3], f2, Color(0.42, 0, 0))
			var c2 := w.vert(tip, dd, near[3], f2, Color(1, 0, 0))
			w.idx.append_array(PackedInt32Array([c0, c1, c2]))


static func _block(w: W, at: Vector3, h: Vector3, yaw: float, ws: Array, c: Color) -> void:
	var bs := Basis(Vector3.UP, yaw)
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var nn := Vector3.ZERO
			nn[ax] = sg
			var u := (ax + 1) % 3
			var q := (ax + 2) % 3
			var id := PackedInt32Array()
			for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[ax] = sg * h[ax]
				p[u] = e.x * h[u] * 0.94
				p[q] = e.y * h[q] * 0.94
				id.append(w.vert(at + bs * p, bs * nn, ws, 0.0, c))
			w.tri(id[0], id[1], id[2])
			w.tri(id[0], id[2], id[3])


## Mũ trùm đội lên: vỏ lông ôm đầu, chừa mặt, phần dưới xoè thành cổ áo.
static func _hood_up(w: W, top: float, collar: float, head: int, neck: int, sp3: int, rng: RandomNumberGenerator, female: bool) -> void:
	var k_all := 0.96 if female else 1.0
	# [z, tâm y so với đỉnh đầu, nửa rộng, nửa cao, kéo dài phía dưới]
	var prof := [
		[0.096, -0.135, 0.086, 0.100, 1.00], [0.074, -0.128, 0.104, 0.120, 1.12], [0.030, -0.114, 0.119, 0.144, 1.32],
		[-0.020, -0.106, 0.125, 0.152, 1.45], [-0.070, -0.106, 0.117, 0.146, 1.46], [-0.112, -0.110, 0.094, 0.122, 1.40],
		[-0.142, -0.116, 0.058, 0.080, 1.30], [-0.154, -0.120, 0.0004, 0.0006, 1.0]]
	var wf := func(p: Vector3) -> Array:
		var h := smoothstep(collar + 0.005, collar + 0.085, p.y)
		return [[head, maxf(h, 0.0001)], [neck, (1.0 - h) * 0.45], [sp3, (1.0 - h) * 0.55]]
	w.kind = 3
	var cols := 26
	var grid: Array = []
	var rim: Array = []
	for i in prof.size():
		var q: Array = prof[i]
		var row := PackedInt32Array()
		for c in cols + 1:
			var a := TAU * c / cols
			var dx := sin(a)
			var dy := cos(a)
			var hy := float(q[3]) * (1.0 if dy > 0.0 else lerpf(1.0, float(q[4]), -dy))
			var hx := float(q[2]) * (1.0 + (0.16 * maxf(0.0, -dy - 0.35) if i > 1 else 0.0))
			var p := Vector3(dx * hx, top + float(q[1]) + dy * hy, float(q[0]) - (0.03 * maxf(0.0, -dy) if i == 0 else 0.0)) * Vector3(k_all, 1, k_all)
			p += Vector3(dx, dy, 0) * 0.003 * sin(a * 7.0 + i)
			var nn := Vector3(dx / 0.12, dy / 0.15, (float(q[0]) + 0.02) / 0.02).normalized() if i == prof.size() - 1 else Vector3(dx, dy * 0.85, (float(q[0]) + 0.02) * 5.0).normalized()
			row.append(w.vert(p, nn, wf.call(p)))
			if i == 0 and c < cols:
				rim.append([p, Vector3(dx, dy, 0.75).normalized(), wf.call(p)])
		grid.append(row)
	for i in prof.size() - 1:
		for c in cols:
			w.tri(grid[i][c], grid[i][c + 1], grid[i + 1][c + 1])
			w.tri(grid[i][c], grid[i + 1][c + 1], grid[i + 1][c])
	_ruff(w, rim, 0.021, 0.022, 4, rng)


## Mũ lật ra sau: vòng cổ lông dày quanh gáy và túi mũ rủ trên lưng.
static func _hood_down(w: W, _top: float, collar: float, nk: Vector3, neck: int, sp3: int, rng: RandomNumberGenerator) -> void:
	var ws: Array = [[sp3, 0.85], [neck, 0.15]]
	var m := 22
	w.kind = 3
	var rows: Array = []
	var edge: Array = []
	for i in m + 1:
		var a := lerpf(0.32, TAU - 0.32, float(i) / m)      # 0 = trước ngực
		var back := 0.5 - 0.5 * cos(a)
		var c := Vector3(sin(a) * (0.088 + 0.018 * back), collar - 0.020 + 0.030 * back, nk.z + 0.006 + cos(a) * (0.082 + 0.012 * back))
		var out := Vector3(sin(a), 0, cos(a))
		var rh := lerpf(0.020, 0.046, back)
		var rv := lerpf(0.022, 0.050, back)
		var row := PackedInt32Array()
		for k in 9:
			var b := TAU * k / 8.0
			var dd := out * cos(b) + Vector3.UP * sin(b)
			var p := c + out * cos(b) * rh + Vector3.UP * sin(b) * rv
			row.append(w.vert(p, dd, ws))
		rows.append(row)
		edge.append([c + out * rh * 0.45 + Vector3.UP * rv * 0.85, (out * 0.8 + Vector3.UP).normalized(), ws])
	for i in m:
		for k in 8:
			w.tri(rows[i][k], rows[i][k + 1], rows[i + 1][k + 1])
			w.tri(rows[i][k], rows[i + 1][k + 1], rows[i + 1][k])
	# Túi mũ trên lưng.
	var g: Array = []
	var c0 := Vector3(0, collar - 0.055, nk.z - 0.112)
	for i in 7:
		var th := PI * i / 6.0
		var row := PackedInt32Array()
		for k in 13:
			var b := TAU * k / 12.0
			var dd := Vector3(sin(th) * sin(b), cos(th), sin(th) * cos(b))
			row.append(w.vert(c0 + dd * Vector3(0.108, 0.105, 0.050), (dd / Vector3(0.108, 0.105, 0.05)).normalized(), ws))
		g.append(row)
	for i in 6:
		for k in 12:
			w.tri(g[i][k], g[i][k + 1], g[i + 1][k + 1])
			w.tri(g[i][k], g[i + 1][k + 1], g[i + 1][k])
	_ruff(w, edge, 0.019, 0.018, 4, rng, false)


## Ủng mềm bọc bàn chân: đế bẹt, mũi tròn; cổ ủng là lớp da ống chân phủ xuống.
static func _boot(w: W, rest: PackedFloat32Array, sg: float, ankle: float, glob: Array) -> void:
	var tag := "L" if (glob[_bone("DEF-foot.L")] as Transform3D).origin.x * sg > 0.0 else "R"
	var foot := _bone("DEF-foot." + tag)
	var toe := _bone("DEF-toe." + tag)
	var shin := _bone("DEF-shin." + tag)
	var toe_z := (glob[toe] as Transform3D).origin.z
	var ank_z := (glob[foot] as Transform3D).origin.z
	var z0 := 1e9
	var z1 := -1e9
	var yb := 1e9
	var pts: Array = []
	for k in rest.size() / 4:
		var r := Vector3(rest[k * 4], rest[k * 4 + 1], rest[k * 4 + 2])
		if r.x * sg <= 0.0 or r.y > ankle - 0.004:
			continue
		pts.append(r)
		z0 = minf(z0, r.z)
		z1 = maxf(z1, r.z)
		yb = minf(yb, r.y)
	if pts.is_empty():
		return
	# Bề ngang và độ cao bàn chân theo từng khúc dọc.
	var bins := 6
	var lo := PackedFloat32Array()
	var hi := PackedFloat32Array()
	var up := PackedFloat32Array()
	lo.resize(bins)
	hi.resize(bins)
	up.resize(bins)
	lo.fill(1e9)
	hi.fill(-1e9)
	for r: Vector3 in pts:
		var i := clampi(int((r.z - z0) / maxf(0.001, z1 - z0) * bins), 0, bins - 1)
		lo[i] = minf(lo[i], r.x)
		hi[i] = maxf(hi[i], r.x)
		up[i] = maxf(up[i], r.y)
	var rows := 12
	var seg := 14
	var grid: Array = []
	w.kind = 0
	for i in rows + 1:
		var s := float(i) / rows
		s = 0.5 - 0.5 * cos(PI * s)                       # dày điểm ở gót và mũi
		var z := lerpf(z0 - 0.016, z1 + 0.018, s)
		var bf := clampf((z - z0) / maxf(0.001, z1 - z0) * bins - 0.5, 0.0, bins - 1.0)
		var b0 := int(bf)
		var b1 := mini(b0 + 1, bins - 1)
		var fr := bf - b0
		var l := lerpf(lo[b0], lo[b1], fr)
		var h := lerpf(hi[b0], hi[b1], fr)
		var cx := (l + h) * 0.5
		var end := pow(maxf(0.0, 1.0 - pow(absf(s * 2.0 - 1.0), 5.0)), 0.5)
		var hw := maxf(0.004, maxf((h - l) * 0.5 + 0.015, 0.050) * end)
		var top := lerpf(up[b0], up[b1], fr) + 0.016 - yb
		var hh := maxf(0.012, top * lerpf(0.42, 1.0, end))
		var row := PackedInt32Array()
		for c in seg + 1:
			var a := TAU * c / seg
			var ca := cos(a)
			var sa := sin(a)
			var p := Vector3(cx + hw * signf(ca) * pow(absf(ca), 0.7), yb - 0.004 + hh * (0.5 + 0.5 * signf(sa) * pow(absf(sa), 0.8)), z)
			var nn := Vector3(ca / hw, sa / (hh * 0.5), (s * 2.0 - 1.0) * absf(s * 2.0 - 1.0) * 40.0).normalized()
			var kt := smoothstep(toe_z - 0.015, toe_z + 0.03, p.z)
			var ks := 0.5 * smoothstep(ankle - 0.035, ankle + 0.015, p.y) * (1.0 - smoothstep(ank_z + 0.02, ank_z + 0.08, p.z))
			row.append(w.vert(p, nn, [[foot, maxf(0.0001, (1.0 - kt) * (1.0 - ks))], [toe, kt * (1.0 - ks)], [shin, ks]], 1.0 - clampf((p.y - yb) / 0.05, 0.0, 1.0)))
		grid.append(row)
	for i in rows:
		for c in seg:
			w.tri(grid[i][c], grid[i][c + 1], grid[i + 1][c + 1])
			w.tri(grid[i][c], grid[i + 1][c + 1], grid[i + 1][c])


## Cổ áo da dựng quanh cổ, nối từ mép lỗ cổ của áo lên trong mũ: nhìn từ đâu cũng không hở da cổ.
static func _cowl(w: W, collar: float, nk: Vector3, head: int, neck: int, sp3: int, tall: bool) -> void:
	var m := 24
	var at := PackedInt32Array()
	at.resize(m)
	at.fill(-1)
	var far := PackedFloat32Array()
	far.resize(m)
	for k in w.v.size():
		var r := Vector3(w.rest[k * 4], w.rest[k * 4 + 1], w.rest[k * 4 + 2])
		var line := collar + 0.01 - maxf(r.z, 0.0) * 0.35 + maxf(-r.z, 0.0) * 0.1
		if w.uv2[k].x > 0.5 or absf(r.x) > 0.19 or r.y > line + 0.004 or r.y < line - 0.035:
			continue
		var q := Vector2(w.v[k].x, w.v[k].z - nk.z)
		var i := posmod(roundi(atan2(q.x, q.y) / TAU * m), m)
		if q.length() > far[i]:
			far[i] = q.length()
			at[i] = k
	w.kind = 0
	var ring: Array = []            # [điểm, trọng số]
	for i in m:
		var k := at[i]
		for o in range(1, m):
			if k >= 0:
				break
			k = at[(i + o) % m] if at[(i + o) % m] >= 0 else at[(i - o + m) % m]
		if k < 0:
			return
		var ws: Array = []
		for e in w.stride:
			if w.weights[k * w.stride + e] > 0.0:
				ws.append([w.bones[k * w.stride + e], w.weights[k * w.stride + e]])
		ws.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
		var a := TAU * i / m
		var rr := maxf(far[i], 0.085)
		ring.append([Vector3(sin(a) * rr, w.v[k].y, nk.z + cos(a) * rr) + w.n[k] * 0.007, ws.slice(0, 4)])
	var rows := 5
	var grid: Array = []
	for j in rows + 1:
		var f := float(j) / rows
		var row := PackedInt32Array()
		for i in m + 1:
			var a := TAU * i / m
			var out := Vector3(sin(a), 0, cos(a))
			var top := Vector3(sin(a) * (0.083 if tall else 0.092), collar + (0.075 if tall else 0.022) - (0.040 if tall else 0.03) * maxf(0.0, cos(a)), nk.z + 0.006 + cos(a) * (0.086 if tall else 0.090))
			var p := (ring[i % m][0] as Vector3).lerp(top, f) + out * 0.010 * sin(PI * f) - Vector3(0, 0.006 * (1.0 - f), 0)
			var hk := smoothstep(collar + 0.005, collar + 0.085, p.y) * 0.8
			var wa: Array = [[head, maxf(0.0001, hk)], [neck, (1.0 - hk) * 0.45], [sp3, (1.0 - hk) * 0.55]] if j >= 2 else ring[i % m][1]
			row.append(w.vert(p, (out + Vector3(0, 0.45, 0)).normalized(), wa))
		grid.append(row)
	for j in rows:
		for i in m:
			w.tri(grid[j][i], grid[j][i + 1], grid[j + 1][i + 1])
			w.tri(grid[j][i], grid[j + 1][i + 1], grid[j + 1][i])
	# Lớp này nằm trên đường cổ: báo shader đừng cắt bỏ (toạ độ nghỉ đặt thấp hơn cổ).
	for id: PackedInt32Array in grid:
		for k in id:
			w.rest[k * 4 + 1] = minf(w.rest[k * 4 + 1], collar - 0.04)


## Mũ lông tròn (nữ lật mũ trùm ra sau): chỏm da, vành lông dày quanh trán và gáy.
static func _cap(w: W, top: float, head: int, rng: RandomNumberGenerator) -> void:
	var ws: Array = [[head, 1.0]]
	var c := Vector3(0, top - 0.058, -0.016)      # vành nằm trên lông mày
	var e := Vector3(0.106, 0.084, 0.124)
	w.kind = 3
	var g: Array = []
	for i in 8:
		var th := PI * 0.5 * i / 7.0
		var row := PackedInt32Array()
		for k in 23:
			var b := TAU * k / 22.0
			var dd := Vector3(sin(th) * sin(b), cos(th), sin(th) * cos(b))
			row.append(w.vert(c + dd * e, (dd / e).normalized(), ws))
		g.append(row)
	for i in 7:
		for k in 22:
			w.tri(g[i][k], g[i][k + 1], g[i + 1][k + 1])
			w.tri(g[i][k], g[i + 1][k + 1], g[i + 1][k])
	var rim: Array = []
	for k in 24:
		var b := TAU * k / 24.0
		rim.append([c + Vector3(sin(b) * 0.110, 0.002 - 0.030 * maxf(0.0, -cos(b)) + 0.006 * maxf(0.0, cos(b)), cos(b) * 0.126), Vector3(sin(b), 0.1, cos(b)).normalized(), ws])
	_ruff(w, rim, 0.026, 0.018, 4, rng)
