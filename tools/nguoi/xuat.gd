extends SceneTree
## Chuyển lưới người đã dựng (build/nguoi/{luoi,dau}/*.bin, do dung.py / dau.py ghi) thành tài nguyên Godot trong assets/nguoi/:
##   than/<kiểu>-<dáng>.res   ArrayMesh thân + quần áo đứng gần (có LOD)
##   xa/<kiểu>-<dáng>.res     ArrayMesh thân nhìn từ xa (vài trăm đỉnh)
##   dau/<tên>.res            mảng đỉnh đầu, tóc, râu, mũ (Resource chỉ có metadata: ghép lại lúc chạy, xem HumanBody)
## Xong thì chạy tiếp va_ong.gd (ống quần bỏ trong ủng của kiểu "tho").
## Chạy: tools/run.sh 600 <log> --headless --path . -s res://tools/nguoi/xuat.gd [-- than dau]

const RA := "res://assets/nguoi/"

var dang := {}


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	dang = (JSON.parse_string(FileAccess.get_file_as_string(RA + "dang.json")) as Dictionary)["dang"]
	for d: String in ["than", "xa", "dau"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(RA + d))
	if a.is_empty() or "than" in a:
		var n := 0
		for f: String in DirAccess.get_files_at("res://build/nguoi/luoi"):
			_than(f.get_basename())
			n += 1
		print("than ", n)      # no-tr
	if a.is_empty() or "dau" in a:
		var n := 0
		for f: String in DirAccess.get_files_at("res://build/nguoi/dau"):
			if f.ends_with(".bin"):
				_dau(f.get_basename())
				n += 1
		print("dau ", n)       # no-tr
	quit()


## Đọc tệp trung gian: {meta, tên mảng → PackedByteArray}.
func _doc(p: String) -> Dictionary:
	var b := FileAccess.get_file_as_bytes(p)
	var n := b.decode_u32(0)
	var meta: Dictionary = JSON.parse_string(b.slice(4, 4 + n).get_string_from_utf8())
	var o := {"meta": meta}
	for k: String in meta["mang"]:
		var e: Array = meta["mang"][k]
		o[k] = b.slice(4 + n + int(e[0]), 4 + n + int(e[0]) + int(e[1]))
	return o


static func _v3(b: PackedByteArray) -> PackedVector3Array:
	return b.to_vector3_array()


static func _v2(b: PackedByteArray) -> PackedVector2Array:
	return b.to_vector2_array()


static func _mau(b: PackedByteArray) -> PackedColorArray:
	var c := PackedColorArray()
	var n := b.size() / 4
	c.resize(n)
	for i in n:
		c[i] = Color8(b[i * 4], b[i * 4 + 1], b[i * 4 + 2], b[i * 4 + 3])
	return c


## Đổi chiều tam giác (Godot: mặt trước theo chiều kim đồng hồ).
static func _idx(b: PackedByteArray) -> PackedInt32Array:
	var f := b.to_int32_array()
	for i in range(0, f.size(), 3):
		var t := f[i + 1]
		f[i + 1] = f[i + 2]
		f[i + 2] = t
	return f


func _t12(a: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))


## Toạ độ lúc đứng nghỉ (tay dang ngang) của từng đỉnh, dạng nửa chính xác: cho vết thương, vết bẩn trong shader.
func _nghi(v: PackedVector3Array, b: PackedInt32Array, w: PackedFloat32Array, dg: String) -> PackedByteArray:
	var d: Dictionary = dang[dg]
	var m: Array[Transform3D] = []
	for i in (d["H"] as Array).size():
		m.append(_t12(d["H"][i]) * _t12(d["G"][i]).affine_inverse())
	var o := PackedByteArray()
	o.resize(v.size() * 8)
	for i in v.size():
		var p := Vector3.ZERO
		for k in 4:
			if w[i * 4 + k] > 0.0:
				p += (m[b[i * 4 + k]] * v[i]) * w[i * 4 + k]
		o.encode_half(i * 8, p.x)
		o.encode_half(i * 8 + 2, p.y)
		o.encode_half(i * 8 + 4, p.z)
		o.encode_half(i * 8 + 6, 1.0)
	return o


## uv da MakeHuman có trục V hướng lên: lật cho Godot. uv vải đã theo chiều ảnh.
static func _uv_da(uv: PackedVector2Array, c: PackedByteArray) -> PackedVector2Array:
	for i in uv.size():
		if c[i * 4] == 0 or c[i * 4] == 15:
			uv[i] = Vector2(uv[i].x, 1.0 - uv[i].y)
	return uv


func _than(ten: String) -> void:
	var o := _doc("res://build/nguoi/luoi/%s.bin" % ten)
	var meta: Dictionary = o["meta"]
	for xa in [false, true]:
		var s: String = "x" if xa else ""
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var v := _v3(o["v" + s])
		var b: PackedInt32Array = (o["b" + s] as PackedByteArray).to_int32_array()
		var w: PackedFloat32Array = (o["w" + s] as PackedByteArray).to_float32_array()
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = _v3(o["n" + s])
		a[Mesh.ARRAY_TEX_UV] = _uv_da(_v2(o["uv" + s]), o["c" + s])
		a[Mesh.ARRAY_COLOR] = _mau(o["c" + s])
		a[Mesh.ARRAY_BONES] = b
		a[Mesh.ARRAY_WEIGHTS] = w
		a[Mesh.ARRAY_CUSTOM0] = _nghi(v, b, w, meta["dang"])
		if not xa:
			a[Mesh.ARRAY_TEX_UV2] = _v2(o["uv2"])
		var pre: String = "x" if xa else "f"
		a[Mesh.ARRAY_INDEX] = _idx(o[pre + "0"])
		var lods := {}
		var err: Array = meta["lodx" if xa else "lod"]
		for i in err.size():
			if o.has(pre + str(i + 1)):
				lods[maxf(float(err[i]), 0.0005 * (i + 1))] = _idx(o[pre + str(i + 1)])
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		# Khung bao rộng hơn: tay chân vung xa thân lúc cử động.
		m.custom_aabb = AABB(Vector3(-1.1, -0.3, -1.1), Vector3(2.2, 2.6, 2.2))
		ResourceSaver.save(m, RA + ("xa/" if xa else "than/") + ten + ".res", ResourceSaver.FLAG_COMPRESS)


func _dau(ten: String) -> void:
	var o := _doc("res://build/nguoi/dau/%s.bin" % ten)
	var meta: Dictionary = o["meta"]
	var r := Resource.new()
	var c: PackedByteArray = o["c"]
	r.set_meta("v", _v3(o["v"]))
	r.set_meta("n", _v3(o["n"]))
	var uv := _v2(o["uv"])
	var toc := o.has("la")
	if toc:
		for i in uv.size():
			uv[i] = Vector2(uv[i].x, 1.0 - uv[i].y)
		var la: PackedFloat32Array = (o["la"] as PackedByteArray).to_float32_array()
		var u2 := PackedVector2Array()
		u2.resize(la.size())
		for i in la.size():
			u2[i] = Vector2(la[i], 0)
		r.set_meta("uv2", u2)
	else:
		_uv_da(uv, c)
		var u2 := PackedVector2Array()
		if o.has("uv2"):
			u2 = _v2(o["uv2"])
		else:
			u2.resize(uv.size())
			u2.fill(Vector2.ZERO)
		r.set_meta("uv2", u2)
	r.set_meta("uv", uv)
	r.set_meta("c", _mau(c))
	for k: String in ["c1", "c2"]:
		if o.has(k):
			r.set_meta(k, (o[k] as PackedByteArray).to_float32_array())
	var fs := []
	var ms := []
	for i in 4:
		if o.has("f%d" % i):
			fs.append(_idx(o["f%d" % i]))
		if o.has("m%d" % i):
			ms.append(_idx(o["m%d" % i]))
	r.set_meta("f", fs)
	if not ms.is_empty():
		r.set_meta("m", ms)
	r.set_meta("lod", PackedFloat32Array(meta["lod"]))
	if o.has("lv"):          # lông mi
		var luv := _v2(o["luv"])
		for i in luv.size():
			luv[i] = Vector2(luv[i].x, 1.0 - luv[i].y)
		r.set_meta("mi", {"v": _v3(o["lv"]), "n": _v3(o["ln"]), "uv": luv, "c1": _v3(o["lc"]), "f": _idx(o["lf"])})
		r.set_meta("toi", bool(meta["toi"]))
		r.set_meta("dang", str(meta["dang"]))
	ResourceSaver.save(r, RA + "dau/" + ten + ".res", ResourceSaver.FLAG_COMPRESS)
