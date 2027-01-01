class_name HumanBody
extends RefCounted
## Kho hình người (AK1): lưới thân + quần áo, khuôn mặt, tóc, râu, mũ dựng sẵn từ dữ liệu CC0 của MakeHuman
## (xem tools/nguoi/ và licenses/nguoi-SOURCES.md), bộ xương theo từng dáng người, bảng màu dùng chung cho mọi vật liệu.
##
## Mỗi người: 1 lưới thân có xương (gần) + 1 lưới thân vài trăm đỉnh (xa) + 1 lưới đầu (mặt + mũ) + 1 lưới tóc (tóc + râu + lông mi).
## Lưới và vật liệu dùng chung; khác biệt từng người nằm ở một hàng 32 điểm ảnh trong bảng màu (ảnh 32 × số hàng, thiếu thì nới).
##
## Bộ xương "nghỉ lai": giữ nguyên hướng xương của UAL (animation chạy đúng), chỉ dời vị trí khớp theo từng dáng người.

const DIR := "res://assets/nguoi/"
const HANG_DAU := 2048        # số hàng lúc đầu: vào game đã có chừng 930 người
const COT := 32

static var _ual_global: Array = []     # rest toàn cục của bộ xương UAL1 gốc (chưa dời khớp)
static var _ual_names: Array = []
static var _bang_du_lieu := {}         # dang.json
static var _dang := {}                 # "m_thuong" → {local, skin, motion, g}
static var _luoi := {}                 # "than/linh-m_thuong" → ArrayMesh
static var _manh := {}                 # mảng đỉnh đầu / tóc / mũ đã nạp
static var _dau := {}                  # khoá → lưới đầu / lưới tóc đã gộp
static var _vl := {}                   # vật liệu
static var _bang_anh: Image
static var _bang: ImageTexture
static var _hang := {}                 # khoá hàng → số hàng
static var _hang_ke := 0
static var _khoa := {}                 # số hàng → khoá hàng
static var _chu := {}                  # số hàng → {id của thứ đang mang hàng đó: true}
static var _trong: Array[int] = []     # hàng đã hết chủ, dùng lại được
static var _bang_ban := false


## Rest toàn cục gốc của UAL1 (để đặt vũ khí theo toạ độ cũ). sk = bộ xương vừa tạo, chưa sửa.
static func remember_ual(sk: Skeleton3D) -> void:
	if not _ual_global.is_empty():
		return
	for i in sk.get_bone_count():
		_ual_global.append(sk.get_bone_global_rest(i))
		_ual_names.append(sk.get_bone_name(i))


static func ual_global_rest(bone: int) -> Transform3D:
	return _ual_global[bone]


static func bang() -> Dictionary:
	if _bang_du_lieu.is_empty():
		_bang_du_lieu = (load(DIR + "dang.json") as JSON).data
	return _bang_du_lieu


static func _t12(a: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))


## Bộ xương của một dáng người: rest cục bộ từng xương, Skin, tỉ lệ bước.
static func dang(ten: String, sk: Skeleton3D) -> Dictionary:
	remember_ual(sk)
	if _dang.has(ten):
		return _dang[ten]
	var b := bang()
	var names: Array = b["xuong"]
	var e: Dictionary = b["dang"][ten]
	var glob: Array = _ual_global.duplicate()
	var skin := Skin.new()
	for i in names.size():
		var bi := sk.find_bone(names[i])
		if bi >= 0:
			glob[bi] = _t12(e["H"][i])
		skin.add_named_bind(names[i], _t12(e["G"][i]).affine_inverse())
	var local: Array = []
	for i in glob.size():
		var p := sk.get_bone_parent(i)
		local.append((glob[p] as Transform3D).affine_inverse() * (glob[i] as Transform3D) if p >= 0 else glob[i])
	_dang[ten] = {"ten": ten, "local": local, "global": glob, "skin": skin, "motion": float(e["motion"]), "female": str(e["g"]) == "f"}
	return _dang[ten]


## Dữ liệu dáng người tham chiếu theo giới ("m" / "f").
static func data(g: String, sk: Skeleton3D) -> Dictionary:
	return dang("f_thuong" if g == "f" else "m_thuong", sk)


## Áp bộ xương của một dáng lên người.
static func apply(sk: Skeleton3D, d: Dictionary) -> void:
	var local: Array = d["local"]
	for i in local.size():
		sk.set_bone_rest(i, local[i])
	sk.reset_bone_poses()
	sk.motion_scale = d["motion"]


# ---------- Chọn dáng, khuôn mặt ----------

static func kieu(k: String) -> Dictionary:
	var t: Dictionary = bang()["kieu"]
	return t.get(k, t["dan_ao"])


## Khuôn mặt hợp với kiểu quần áo (mỗi mặt đi với một dáng người). chung: "trang" | "lai" | "den".
static func chon_mat(k: String, nu: bool, chung: String, rng: RandomNumberGenerator) -> String:
	var ds: Array = kieu(k)["dang"]
	var mats: Dictionary = bang()["mat"]
	var hop: Array = []
	for lan in 2:
		for m: String in mats:
			var e: Dictionary = mats[m]
			if m.begins_with("f") != nu or not ds.has(e["dang"]) or m == "m00":
				continue
			if lan == 1 or str(e["chung"]) == chung:
				hop.append(m)
		if not hop.is_empty():
			break
	return hop[rng.randi() % hop.size()]


static func co_mat(m: String) -> bool:
	return (bang()["mat"] as Dictionary).has(m)


static func chung(m: String) -> String:
	return str(bang()["mat"][m]["chung"])


static func tuoi(m: String) -> float:
	return float(bang()["mat"][m]["tuoi"])


static func dang_cua(m: String) -> String:
	return str(bang()["mat"][m]["dang"])


# ---------- Lưới ----------

static func luoi(k: String, dg: String, xa: bool) -> ArrayMesh:
	var p := ("xa/" if xa else "than/") + k + "-" + dg
	var m: ArrayMesh = _luoi.get(p)
	if m == null:
		m = load(DIR + p + ".res") as ArrayMesh
		_luoi[p] = m
	return m


static func _doc(ten: String) -> Resource:
	var r: Resource = _manh.get(ten)
	if r == null:
		r = load(DIR + "dau/" + ten + ".res")
		_manh[ten] = r
	return r


## Gộp nhiều mảnh thành một mặt lưới, giữ LOD từng mức.
class Gop:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var muc: Array[PackedInt32Array] = []
	var sai: Array[float] = []

	## Nối thêm số 0 cho đủ n phần tử (resize() để nguyên rác trong bộ nhớ).
	static func _khong(a: PackedFloat32Array, n: int) -> PackedFloat32Array:
		var z := PackedFloat32Array()
		z.resize(maxi(n - a.size(), 0))
		z.fill(0.0)
		a.append_array(z)
		return a

	func them(r: Resource, fs: Array) -> void:
		var o := v.size()
		var het := o + (r.get_meta("v") as PackedVector3Array).size()
		v.append_array(r.get_meta("v"))
		n.append_array(r.get_meta("n"))
		uv.append_array(r.get_meta("uv"))
		uv2.append_array(r.get_meta("uv2"))
		c.append_array(r.get_meta("c"))
		if r.has_meta("c1"):
			c0.append_array(r.get_meta("c1"))
		c0 = _khong(c0, het * 4)
		if r.has_meta("c2"):
			c1.append_array(r.get_meta("c2"))
		c1 = _khong(c1, het * 4)
		_mat(fs, r.get_meta("lod"), o)

	func _mat(fs: Array, lod: PackedFloat32Array, o: int) -> void:
		var co := muc.size()
		while muc.size() < fs.size():
			muc.append(muc[co - 1].duplicate() if co > 0 else PackedInt32Array())
			sai.append(sai[co - 1] if co > 0 else 0.0)
		var doi: Array = []
		for j in fs.size():
			var f: PackedInt32Array = fs[j]
			if o > 0:
				f = f.duplicate()
				for q in f.size():
					f[q] += o
			doi.append(f)
		for i in muc.size():
			var j := mini(i, fs.size() - 1)
			muc[i].append_array(doi[j])
			if j > 0:
				sai[i] = maxf(sai[i], lod[j - 1])

	func mi(e: Dictionary, lop: float) -> void:
		var o := v.size()
		var k := (e["v"] as PackedVector3Array).size()
		v.append_array(e["v"])
		n.append_array(e["n"])
		uv.append_array(e["uv"])
		var u := PackedVector2Array()
		u.resize(k)
		u.fill(Vector2(lop, 0))
		uv2.append_array(u)
		var m := PackedColorArray()
		m.resize(k)
		m.fill(Color(12.0 / 255.0, 0, 1, 0))
		c.append_array(m)
		c0 = _khong(c0, (o + k) * 4)
		c1 = _khong(c1, (o + k) * 4)
		var lc: PackedVector3Array = e["c1"]
		for i in k:
			c0[(o + i) * 4] = lc[i].x
			c0[(o + i) * 4 + 1] = lc[i].y
			c0[(o + i) * 4 + 2] = lc[i].z
		var f: PackedInt32Array = (e["f"] as PackedInt32Array).duplicate()
		for q in f.size():
			f[q] += o
		if muc.is_empty():
			muc.append(PackedInt32Array())
			sai.append(0.0)
		for i in mini(2, muc.size()):      # xa thì bỏ lông mi
			muc[i].append_array(f)

	func xong() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_CUSTOM0] = c0
		a[Mesh.ARRAY_CUSTOM1] = c1
		a[Mesh.ARRAY_INDEX] = muc[0]
		var lods := {}
		var e := 0.0
		for i in range(1, muc.size()):
			if muc[i].is_empty():
				continue
			e = maxf(sai[i], e + 0.0004)
			lods[e] = muc[i]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods,
			(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		return m


## Đầu của một người: [mặt + mũ, tóc + râu + lông mi]. Cùng khuôn mặt / tóc / râu / mũ thì dùng lại lưới đã gộp.
static func dau(mat: String, toc: String, rau: String, mu: String) -> Array:
	var kd := mat + "|" + mu
	var kt := "%s|%s|%s|%d" % [mat, toc, rau, int(mu != "")]
	if not _dau.has(kd):
		var g := Gop.new()
		var r := _doc(mat)
		g.them(r, r.get_meta("f"))
		if mu != "":
			var q := _doc("mu_" + mu)
			g.them(q, q.get_meta("f"))
		_dau[kd] = g.xong()
	if not _dau.has(kt):
		var g := Gop.new()
		if toc != "":
			var r := _doc("toc_" + toc)
			g.them(r, r.get_meta("m") if mu != "" else r.get_meta("f"))
		if rau != "":
			var r := _doc("rau_%s-%s" % [rau, mat])
			g.them(r, r.get_meta("f"))
		g.mi(_doc(mat).get_meta("mi"), 19.0)
		_dau[kt] = g.xong()
	return [_dau[kd], _dau[kt]]


## Chiếc mũ rời (chưa ai đội), gốc toạ độ ở khớp đầu của người đội.
static func mu_roi(mu: String, look: Dictionary) -> MeshInstance3D:
	var kd := "|" + mu
	if not _dau.has(kd):
		var g := Gop.new()
		var q := _doc("mu_" + mu)
		g.them(q, q.get_meta("f"))
		_dau[kd] = g.xong()
	var mi := MeshInstance3D.new()
	mi.mesh = _dau[kd]
	mi.material_override = vat_lieu("dau")
	mi.set_instance_shader_parameter("hang", float(hang(look, mi)))
	mi.basis = _t12(bang()["dang"]["m_thuong"]["H"][(bang()["xuong"] as Array).find("DEF-head")]).basis
	return mi


# ---------- Vật liệu ----------

const SHADER := {"than": "res://shaders/human_body.gdshader", "rach": "res://shaders/human_body_rach.gdshader", "xa": "res://shaders/human_body_xa.gdshader",
	"dau": "res://shaders/human_body_head.gdshader", "toc": "res://shaders/human_hair.gdshader"}


## ten: khoá trong SHADER.
static func vat_lieu(ten: String) -> ShaderMaterial:
	if _vl.has(ten):
		return _vl[ten]
	var m := ShaderMaterial.new()
	m.shader = load(SHADER[ten])
	m.set_shader_parameter("bang", _anh_bang())
	if ten == "toc":
		m.set_shader_parameter("toc_anh", load(DIR + "anh/toc.png"))
	else:
		m.set_shader_parameter("da_anh", load(DIR + "anh/da.jpg"))
		m.set_shader_parameter("da_nm", load(DIR + "anh/da_nm.png"))
		m.set_shader_parameter("vai_anh", load(DIR + "anh/vai.png"))
	if ten == "than" or ten == "rach":
		m.set_shader_parameter("nep_anh", load(DIR + "anh/nep.png"))
	if ten == "dau":
		m.set_shader_parameter("mat_na", load(DIR + "anh/mat_na.png"))
		m.set_shader_parameter("mat_anh", load(DIR + "anh/mat.png"))
	_vl[ten] = m
	return m


# ---------- Bảng màu ----------

static func _anh_bang() -> ImageTexture:
	if _bang == null:
		_bang_anh = Image.create_empty(COT, HANG_DAU, false, Image.FORMAT_RGBA8)
		_bang = ImageTexture.create_from_image(_bang_anh)
	return _bang


## Hàng trong bảng màu cho bộ {mau, vai, so}; giống hệt thì dùng chung một hàng. chu: người (hay chiếc mũ rời) mang hàng này:
## còn chủ thì hàng không bị ai đè. Trước 0.63 đầy 1.024 hàng là quay vòng đè từ hàng đầu, tức đúng người chơi và thuỷ thủ
## dựng lúc vào game: đánh xong một trận là áo họ đổi màu. Kịch bản `mauao`.
static func hang(look: Dictionary, chu: Object) -> int:
	_anh_bang()
	var mau: Array = look["mau"]
	var vai: Array = look["vai"]
	var so: Array = look["so"]
	var b := PackedByteArray()
	b.resize(COT * 4)
	for i in 16:
		var c: Color = mau[i]
		b[i * 4] = c.r8
		b[i * 4 + 1] = c.g8
		b[i * 4 + 2] = c.b8
		b[i * 4 + 3] = int(vai[i])
		var q: Color = so[i]
		b[64 + i * 4] = q.r8
		b[64 + i * 4 + 1] = q.g8
		b[64 + i * 4 + 2] = q.b8
		b[64 + i * 4 + 3] = q.a8
	var k := b.hex_encode()
	var r := int(_hang.get(k, -1))
	if r >= 0:
		_giu(r, chu)
		return r
	r = _hang_moi()
	_hang[k] = r
	_khoa[r] = k
	_chu[r] = {}
	_giu(r, chu)
	_bang_anh.blit_rect(Image.create_from_data(COT, 1, false, Image.FORMAT_RGBA8, b), Rect2i(0, 0, COT, 1), Vector2i(0, r))
	if not _bang_ban:
		_bang_ban = true
		_gui_bang.call_deferred()
	return r


## chu thôi hàng cũ (thay đồ), nhận hàng r.
static func _giu(r: int, chu: Object) -> void:
	var id := chu.get_instance_id()
	var cu := int(chu.get_meta("hang", -1))
	if cu != r and _chu.has(cu):
		(_chu[cu] as Dictionary).erase(id)
	chu.set_meta("hang", r)
	_chu[r][id] = true


## Một hàng chưa ai dùng. Hết chỗ thì gom hàng của những người đã mất; gom được ít quá thì nới bảng gấp đôi.
static func _hang_moi() -> int:
	var cao := _bang_anh.get_height()
	if _trong.is_empty() and _hang_ke >= cao:
		for r: int in _chu.keys():
			if (_chu[r] as Dictionary).keys().any(func(id: int) -> bool: return is_instance_id_valid(id)):
				continue
			_hang.erase(_khoa[r])
			_khoa.erase(r)
			_chu.erase(r)
			_trong.append(r)
		if _trong.size() < cao / 4:
			_bang_anh.crop(COT, cao * 2)
	if not _trong.is_empty():
		return _trong.pop_back()
	_hang_ke += 1
	return _hang_ke - 1


static func _gui_bang() -> void:
	_bang_ban = false
	if _bang.get_height() != _bang_anh.get_height():
		_bang.set_image(_bang_anh)
	else:
		_bang.update(_bang_anh)
