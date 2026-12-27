class_name SeaKit
extends RefCounted
## Kho hình dưới biển (AM3): san hô, bọt biển, tảo, cỏ biển, đá ngầm lớn, đồ chìm (assets/sea, dựng bằng tools/sea) và vật liệu của chúng.
## Mọi cây mọc theo MultiMesh dùng INSTANCE_CUSTOM: rgb = sắc tuyến tính của từng cây, a = số ngẫu nhiên (tảo bẹ: độ cao chân đốt / 64 m).

const DIR := "res://assets/sea/"

## Loại cây -> các biến thể lưới. Tên loại cũ (brain, stag...) giữ nguyên vì điểm lặn, công trình chìm và bờ đảo gọi theo tên đó.
const VAR := {
	"brain": ["nao_a", "nao_b", "nao_a", "sao_a", "sao_b"], "stag": ["sung_huou_a", "sung_huou_b"], "horn": ["sung_nai_a", "sung_nai_b"], "leaf": ["la_a"], "table": ["ban_a"],
	"tube": ["ong_a", "ong_b"], "sponge": ["thung_a"], "finger": ["ngon_a", "ngon_b"], "soft": ["ngon_b", "roi_b"], "crust": ["mang_a", "mang_b"],
	"whip": ["roi_a", "roi_b"], "fan": ["quat_a", "quat_b"], "anemone": ["hai_quy_a"], "star": ["sao_bien_a", "sao_bien_b"], "urchin": ["nhim_a", "nhim_b"],
	"barnacle": ["ha_a"], "tuft": ["co_bien_a", "co_bien_b"], "grass": ["co_bien_c"], "brown": ["tao_nau_a"], "red": ["tao_do_a"],
	"kelp0": ["tao_be_goc"], "kelp1": ["tao_be_than"], "kelp2": ["tao_be_ngon"], "conch": ["v_oc"],
}
## lưới -> [vật liệu, bán kính quầng tối sát chân ở cỡ 1, bán kính khối cứng ở cỡ 1 (0 = mềm), cao ở cỡ 1]
const KIT := {
	"nao_a": ["nao", 0.62, 0.48, 0.46], "nao_b": ["nao", 0.62, 0.50, 0.58], "sao_a": ["sao", 0.70, 0.55, 0.64], "sao_b": ["sao", 0.70, 0.55, 0.63],
	"sung_nai_a": ["nai", 0.60, 0.50, 0.92], "sung_nai_b": ["nai", 0.60, 0.50, 0.89], "sung_huou_a": ["huou", 0.62, 0.42, 0.82], "sung_huou_b": ["huou", 0.62, 0.42, 0.77],
	"la_a": ["la", 0.55, 0.36, 0.48], "ban_a": ["ban", 0.75, 0.40, 0.47], "ong_a": ["ong", 0.40, 0.0, 0.68], "ong_b": ["ong", 0.38, 0.0, 0.52], "thung_a": ["thung", 0.60, 0.42, 0.98],
	"ngon_a": ["ngon", 0.45, 0.0, 0.56], "ngon_b": ["ngon", 0.45, 0.0, 0.52], "mang_a": ["mang", 0.0, 0.0, 0.07], "mang_b": ["mang", 0.0, 0.0, 0.07],
	"roi_a": ["roi", 0.32, 0.0, 1.04], "roi_b": ["roi", 0.32, 0.0, 0.95], "hai_quy_a": ["hai_quy", 0.45, 0.0, 0.49],
	"tao_be_goc": ["tao_be", 0.45, 0.0, 4.0], "tao_be_than": ["tao_be", 0.0, 0.0, 4.0], "tao_be_ngon": ["tao_be", 0.0, 0.0, 4.2],
	"co_bien_a": ["co", 0.34, 0.0, 0.62], "co_bien_b": ["co", 0.28, 0.0, 0.42], "co_bien_c": ["co", 0.0, 0.0, 0.55],
	"quat_a": ["quat", 0.25, 0.0, 0.87], "quat_b": ["quat", 0.25, 0.0, 0.87], "tao_nau_a": ["tao_la", 0.32, 0.0, 0.43], "tao_do_a": ["tao_la", 0.22, 0.0, 0.25],
	"sao_bien_a": ["sao_bien", 0.17, 0.0, 0.05], "sao_bien_b": ["sao_bien", 0.17, 0.0, 0.05], "nhim_a": ["nhim", 0.18, 0.0, 0.2], "nhim_b": ["nhim", 0.14, 0.0, 0.16],
	"ha_a": ["ha", 0.0, 0.0, 0.03], "v_oc": ["vat:v_oc", 0.10, 0.0, 0.07],
}
## Vật liệu cây: [shader, tầm nhìn (m), tham số].
const MATS := {
	"nao": ["sea_coral_tri", 74.0, {"van": "nao", "van_s": 2.9, "van_k": 1.2, "van_dark": 0.48, "tip_k": 0.0, "old": 0.35}],
	"sao": ["sea_coral_tri", 74.0, {"van": "sao", "van_s": 3.2, "van_k": 1.0, "van_dark": 0.45, "tip_k": 0.25, "old": 0.45}],
	"nai": ["sea_coral_tri", 80.0, {"van": "gai", "van_s": 3.0, "van_k": 0.8, "van_dark": 0.35, "tip": Vector3(0.62, 0.50, 0.30), "tip_k": 0.65, "old": 0.55}],
	"huou": ["sea_coral_tri", 66.0, {"van": "gai", "van_s": 5.0, "van_k": 0.8, "van_dark": 0.35, "tip": Vector3(0.70, 0.60, 0.42), "tip_k": 0.75, "old": 0.70}],
	"la": ["sea_coral_two", 62.0, {"van": "gai", "van_s": 3.0, "van_k": 0.6, "van_dark": 0.35, "tip": Vector3(0.55, 0.46, 0.32), "tip_k": 0.55, "old": 0.4}],
	"ban": ["sea_coral_two", 80.0, {"van": "gai", "van_s": 2.6, "van_k": 1.0, "van_dark": 0.45, "tip": Vector3(0.55, 0.44, 0.28), "tip_k": 0.55, "old": 0.3}],
	"ong": ["sea_coral_two", 62.0, {"van": "xop", "van_s": 2.0, "van_k": 1.0, "van_dark": 0.45, "tip_k": 0.30, "old": 0.35, "back": 0.10}],
	"thung": ["sea_coral_two", 80.0, {"van": "xop", "van_s": 1.0, "van_k": 1.4, "van_dark": 0.55, "tip_k": 0.18, "old": 0.4}],
	"ngon": ["sea_coral_tri", 56.0, {"van": "xop", "van_s": 3.0, "van_k": 0.9, "van_dark": 0.40, "tip_k": 0.15, "old": 0.2}],
	"mang": ["sea_coral_tri", 40.0, {"van": "xop", "van_s": 3.4, "van_k": 1.2, "van_dark": 0.50, "tip_k": 0.0, "old": 0.0}],
	"roi": ["sea_coral", 62.0, {"van": "gai", "van_s": 2.0, "van_k": 0.8, "van_dark": 0.40, "tip_k": 0.35, "old": 0.35, "amp": 0.13, "speed": 0.9, "back": 0.10}],
	"hai_quy": ["sea_coral_two", 46.0, {"van": "tao", "van_s": 1.0, "van_k": 0.3, "van_dark": 0.15, "tip": Vector3(0.62, 0.40, 0.44), "tip_k": 0.75, "old": 0.0, "amp": 0.10, "speed": 1.5, "back": 0.25, "rough": 0.6, "glow": 0.35}],
	"sao_bien": ["sea_coral_tri", 32.0, {"van": "sao", "van_s": 9.0, "van_k": 1.0, "van_dark": 0.35, "tip": Vector3(0.70, 0.55, 0.36), "tip_k": 0.35, "old": 0.0}],
	"nhim": ["sea_coral_two", 34.0, {"van": "gai", "van_s": 1.0, "van_k": 0.4, "van_dark": 0.2, "tip": Vector3(0.12, 0.09, 0.12), "tip_k": 0.4, "old": 0.0, "rough": 0.45}],
	"ha": ["sea_coral_two", 26.0, {"van": "xop", "van_s": 2.0, "van_k": 1.0, "van_dark": 0.4, "tip_k": 0.3, "old": 0.0}],
	"quat": ["sea_leaf", 62.0, {"cut": true, "amp": 0.12, "speed": 0.8, "back": 0.45, "tip_k": 0.10, "tip": Vector3(0.5, 0.42, 0.30)}],
	"tao_la": ["sea_leaf", 48.0, {"cut": true, "amp": 0.16, "speed": 1.0, "back": 0.40, "tip_k": 0.20, "tip": Vector3(0.30, 0.21, 0.06)}],
	"co": ["sea_leaf", 54.0, {"van": "tao", "amp": 0.22, "speed": 1.0, "back": 0.55, "tip_k": 0.22, "tip": Vector3(0.24, 0.20, 0.07)}],
	"tao_be": ["sea_leaf", 0.0, {"van": "tao", "tall": true, "amp": 1.0, "speed": 0.55, "back": 0.80, "tip_k": 0.35, "tip": Vector3(0.34, 0.24, 0.06)}],
}
const FAR_KELP := 105.0

## Sắc tự nhiên (tuyến tính) dưới ánh trắng; nước lọc theo độ sâu trong shader.
const PAL := {
	"nao_a": [Vector3(0.230, 0.170, 0.066), Vector3(0.150, 0.165, 0.060), Vector3(0.270, 0.205, 0.090), Vector3(0.180, 0.125, 0.060)],
	"sao_a": [Vector3(0.200, 0.155, 0.062), Vector3(0.135, 0.150, 0.075), Vector3(0.240, 0.150, 0.060), Vector3(0.165, 0.135, 0.095)],
	"sung_nai_a": [Vector3(0.310, 0.185, 0.060), Vector3(0.270, 0.170, 0.065)],
	"sung_huou_a": [Vector3(0.300, 0.200, 0.085), Vector3(0.260, 0.190, 0.100), Vector3(0.330, 0.200, 0.070), Vector3(0.240, 0.185, 0.190)],
	"la_a": [Vector3(0.215, 0.130, 0.065), Vector3(0.180, 0.125, 0.110), Vector3(0.165, 0.150, 0.065)],
	"ban_a": [Vector3(0.220, 0.165, 0.080), Vector3(0.200, 0.175, 0.105)],
	"ong_a": [Vector3(0.260, 0.165, 0.290), Vector3(0.460, 0.300, 0.050), Vector3(0.200, 0.170, 0.200)],
	"thung_a": [Vector3(0.250, 0.115, 0.075), Vector3(0.200, 0.120, 0.095)],
	"ngon_a": [Vector3(0.420, 0.070, 0.035), Vector3(0.460, 0.170, 0.035), Vector3(0.300, 0.210, 0.110), Vector3(0.200, 0.110, 0.190)],
	"mang_a": [Vector3(0.400, 0.075, 0.035), Vector3(0.470, 0.185, 0.040), Vector3(0.420, 0.300, 0.060), Vector3(0.330, 0.130, 0.170), Vector3(0.180, 0.140, 0.240)],
	"roi_a": [Vector3(0.210, 0.160, 0.110), Vector3(0.190, 0.120, 0.200), Vector3(0.250, 0.180, 0.070)],
	"hai_quy_a": [Vector3(0.240, 0.215, 0.120), Vector3(0.170, 0.210, 0.110), Vector3(0.330, 0.250, 0.190)],
	"sao_bien_a": [Vector3(0.430, 0.130, 0.035), Vector3(0.330, 0.065, 0.040), Vector3(0.400, 0.260, 0.120), Vector3(0.250, 0.110, 0.140)],
	"nhim_a": [Vector3(0.022, 0.016, 0.022), Vector3(0.070, 0.022, 0.030), Vector3(0.050, 0.044, 0.030)],
	"nhim_b": [Vector3(0.170, 0.070, 0.090), Vector3(0.110, 0.120, 0.070), Vector3(0.140, 0.050, 0.040)],
	"ha_a": [Vector3(0.420, 0.390, 0.330)],
	"quat_a": [Vector3(0.250, 0.110, 0.300), Vector3(0.200, 0.090, 0.230), Vector3(0.430, 0.310, 0.100)],
	"quat_b": [Vector3(0.420, 0.160, 0.040), Vector3(0.420, 0.300, 0.110), Vector3(0.330, 0.060, 0.060)],
	"co_bien_a": [Vector3(0.090, 0.135, 0.034), Vector3(0.120, 0.150, 0.040), Vector3(0.070, 0.115, 0.036)],
	"tao_nau_a": [Vector3(0.180, 0.115, 0.030), Vector3(0.150, 0.110, 0.034)],
	"tao_do_a": [Vector3(0.240, 0.035, 0.045), Vector3(0.180, 0.030, 0.050)],
	"tao_be_goc": [Vector3(0.200, 0.140, 0.034), Vector3(0.170, 0.135, 0.036)],
	"v_oc": [Vector3(1.0, 0.95, 0.88)],
}
## Loại cũ gọi từ bờ đảo / điểm lặn / công trình chìm: nhân cỡ cho bằng cây trước đây.
const FIT := {"brain": 1.30, "stag": 1.25, "tube": 1.55, "fan": 1.25, "anemone": 1.15, "star": 1.35, "table": 1.25, "sponge": 1.0, "soft": 1.45, "whip": 1.30, "urchin": 1.25, "tuft": 1.35, "conch": 1.6}

## Khối đá lớn, đồ chìm: vật liệu của từng cái.
const SOLID_MAT := {
	"v_cot_a": "cam_thach", "v_cot_b": "cam_thach", "v_cot_nga": "cam_thach", "v_tuong_a": "tuong", "v_tuong_b": "tuong", "v_thap_canh": "tuong", "v_cong": "tuong", "v_ong": "tuong",
	"v_suon": "go", "v_suon_b": "go", "v_buom": "go", "v_chuong": "go", "v_neo": "go", "v_binh_dai": "gom",
}
## Vật quét ảnh dùng chung ảnh của vật khác.
const SKIN := {"v_nong": "v_phao", "v_ruong_mo": "v_ruong"}

static var dens := 1.0            # mật độ cây theo mức đồ hoạ
static var reach := 1.0           # tầm nhìn cây theo mức đồ hoạ
static var _mesh := {}
static var _mat := {}
static var _shape := {}


## Mật độ và tầm nhìn cây theo mức đồ hoạ.
static func set_level(d: float, r: float) -> void:
	dens = d
	reach = r
	for k: String in _mat:
		if MATS.has(k):
			(_mat[k] as ShaderMaterial).set_shader_parameter("far", float(MATS[k][1]) * r)


static func mesh(id: String) -> ArrayMesh:
	if not _mesh.has(id):
		_mesh[id] = load(DIR + id + ".res")
	return _mesh[id]


static func far_of(id: String) -> float:
	var m: String = KIT[id][0]
	if m.begins_with("vat:"):
		return 30.0 * reach
	var f: float = MATS[m][1]
	return (f if f > 0.0 else FAR_KELP) * reach


## Vật liệu cây của một lưới.
static func plant_mat(id: String) -> Material:
	var key: String = KIT[id][0]
	if key.begins_with("vat:"):
		return thing_mat(key.substr(4))
	if _mat.has(key):
		return _mat[key]
	var d: Array = MATS[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % d[0])
	m.set_shader_parameter("caustic", DiveSite.caustic_tex())
	for k: String in d[2]:
		m.set_shader_parameter(k, load(DIR + "van_%s.png" % d[2][k]) if k == "van" else d[2][k])
	if d[0] == "sea_leaf":
		m.set_shader_parameter("tex", load(DIR + "la_c.webp"))
		m.set_shader_parameter("tex_n", load(DIR + "la_n.jpg"))
	m.set_shader_parameter("far", float(d[1]) * reach)
	_mat[key] = m
	return m


static func _growth(m: ShaderMaterial) -> void:
	m.set_shader_parameter("caustic", DiveSite.caustic_tex())
	m.set_shader_parameter("noise_a", Island._noise_tex(false))
	m.set_shader_parameter("phu_c", load(DIR + "phu_c.webp"))
	m.set_shader_parameter("phu_n", load(DIR + "phu_n.jpg"))


## Vật liệu khối đặc chiếu ba mặt. kind: da (đá ngầm), da_tho (tảng nhỏ không màu đỉnh), da_lanh, da_sau, hang (hang buôn lậu nhô khỏi mặt nước), tuong, cam_thach, go, gom.
static func solid_mat(kind: String) -> ShaderMaterial:
	var key := "khoi:" + kind
	if _mat.has(key):
		return _mat[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sea_solid.gdshader")
	_growth(m)
	var base := "res://assets/nature/ground/rock"
	var p := {}
	match kind:
		"da_tho": p = {"vcol": false}
		"da_tho_lanh": p = {"vcol": false, "growth": 0.80, "tone": Vector3(0.175, 0.172, 0.160), "silt": 0.35}
		"da_tho_sau": p = {"vcol": false, "growth": 0.45, "tone": Vector3(0.145, 0.148, 0.148), "silt": 0.8}
		"da_lanh": p = {"growth": 0.80, "tone": Vector3(0.175, 0.172, 0.160), "silt": 0.35}
		"da_sau": p = {"growth": 0.45, "tone": Vector3(0.145, 0.148, 0.148), "silt": 0.8}
		"hang": p = {"alt": Vector3(0.185, 0.165, 0.140), "lit": Vector3(0.20, 0.155, 0.105), "shore": 1.0, "growth": 0.9, "scale": 0.20, "silt": 0.5}
		"tuong":
			base = DIR + "tuong"
			p = {"avg": Vector3(0.286, 0.234, 0.177), "tone": Vector3(0.235, 0.205, 0.160), "keep": 0.8, "scale": 0.45, "obj": true, "growth": 0.72, "bump": 1.3}
		"cam_thach":
			p = {"tone": Vector3(0.330, 0.310, 0.265), "keep": 0.15, "scale": 0.60, "obj": true, "growth": 0.66, "bump": 0.8}
		"go":
			base = DIR + "go"
			p = {"avg": Vector3(0.129, 0.167, 0.023), "tone": Vector3(0.090, 0.066, 0.042), "keep": 0.0, "scale": 0.60, "obj": true, "growth": 0.78, "bump": 1.4, "alt": Vector3(0.110, 0.052, 0.028)}
		"gom":
			p = {"tone": Vector3(0.330, 0.150, 0.080), "keep": 0.0, "scale": 0.9, "obj": true, "growth": 0.5, "bump": 0.4}
	m.set_shader_parameter("base_c", load(base + "_c.webp"))
	m.set_shader_parameter("base_n", load(base + "_n.jpg"))
	for k: String in p:
		m.set_shader_parameter(k, p[k])
	_mat[key] = m
	return m


## Vật liệu vật quét ảnh. dry: đồ trong hang khô, sạch rêu.
static func thing_mat(id: String, dry := false) -> ShaderMaterial:
	var skin: String = SKIN.get(id, id)
	var key := "vat:" + skin + ("_kho" if dry else "")
	if _mat.has(key):
		return _mat[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sea_relic.gdshader")
	_growth(m)
	m.set_shader_parameter("tex", load(DIR + skin + "_c.webp"))
	m.set_shader_parameter("tex_n", load(DIR + skin + "_n.jpg"))
	var tint := Vector3.ONE if dry else Vector3.ONE * 1.35
	if skin in ["v_hom_a", "v_hom_b", "v_thung", "v_thung_vo"] and not dry:
		tint = Vector3(0.95, 0.93, 0.88)
	if skin in ["v_ban", "v_ngua", "v_vua"] and not dry:
		tint = Vector3(0.60, 0.58, 0.50)          # đá tượng ngâm lâu năm: xỉn, rêu và hà phủ gần kín
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("growth", 0.0 if dry else (0.0 if skin == "v_oc" else (0.95 if skin in ["v_ban", "v_ngua", "v_vua"] else 0.62)))
	m.set_shader_parameter("fade", 0.0 if dry or skin == "v_oc" else 0.35)
	m.set_shader_parameter("silt", 0.0 if dry else 0.55)
	_mat[key] = m
	return m


static func mat_of(id: String, biome := 0) -> ShaderMaterial:
	if SOLID_MAT.has(id):
		return solid_mat(SOLID_MAT[id])
	if id.begins_with("v_"):
		return thing_mat(id)
	return solid_mat("da_sau" if biome == SeaFloor.DEEP else ("da_lanh" if biome == SeaFloor.COLD else "da"))


## Khối va chạm của một vật, đã nhân cỡ k (máy vật lý không nhận hình co giãn). Lưới lõm cho đá, tường, xác tàu; khối lồi cho đồ nhỏ.
static func shape(id: String, k := 1.0) -> Shape3D:
	var key := "%s:%.2f" % [id, k]
	if _shape.has(key):
		return _shape[key]
	var src: Shape3D = load(DIR + id + "_col.res")
	if not is_equal_approx(k, 1.0):
		if src is ConcavePolygonShape3D:
			var fs := (src as ConcavePolygonShape3D).get_faces()
			for i in fs.size():
				fs[i] *= k
			var c := ConcavePolygonShape3D.new()
			c.set_faces(fs)
			src = c
		else:
			var pts := (src as ConvexPolygonShape3D).points.duplicate()
			for i2 in pts.size():
				pts[i2] *= k
			var v := ConvexPolygonShape3D.new()
			v.points = pts
			src = v
	_shape[key] = src
	return src


static func ball(r: float) -> SphereShape3D:
	r = snappedf(r, 0.05)
	var key := "cau:%.2f" % r
	if not _shape.has(key):
		var s := SphereShape3D.new()
		s.radius = r
		_shape[key] = s
	return _shape[key]


## Chỗ mọc / cầu đặc của khối đá, vật dựng (đọc được từ luồng phụ sau khi warm()).
static func spots(id: String) -> PackedFloat32Array:
	return mesh(id).get_meta("cho", PackedFloat32Array())


static func balls(id: String) -> PackedFloat32Array:
	var m := mesh(id)
	if m.has_meta("cau"):
		return m.get_meta("cau")
	if id == "v_binh_dai":
		return PackedFloat32Array([0.0, 0.5, 0.0, 0.4])
	var b := m.get_aabb()
	var r := maxf(minf(maxf(b.size.x, b.size.z), b.size.y), minf(b.size.x, b.size.z)) * 0.55
	var out := PackedFloat32Array()
	var long := 0 if b.size.x > b.size.z else 2
	var n := maxi(1, ceili(maxf(b.size.x, b.size.z) / maxf(r * 1.6, 0.2)))
	for i in n:
		var p := b.get_center()
		p[long] = b.position[long] + b.size[long] * (i + 0.5) / n
		out.append_array(PackedFloat32Array([p.x, p.y, p.z, r]))
	return out


## Chọn biến thể và sắc cho một cây. Trả [lưới, Color(r, g, b tuyến tính, ngẫu nhiên)].
static func pick(kind: String, rng: RandomNumberGenerator) -> Array:
	var l: Array = VAR[kind]
	var id: String = l[rng.randi() % l.size()]
	return [id, tint(id, rng)]


static func tint(id: String, rng: RandomNumberGenerator) -> Color:
	var pal: Array = PAL.get(id, PAL.get(id.substr(0, id.length() - 1) + "a", [Vector3(0.3, 0.25, 0.2)]))
	var c: Vector3 = pal[rng.randi() % pal.size()]
	c *= rng.randf_range(0.80, 1.18)
	# Lệch nhẹ ấm / lạnh để không cây nào giống hệt.
	var w := rng.randf_range(-0.08, 0.08)
	return Color(c.x * (1.0 + w), c.y, c.z * (1.0 - w), rng.randf())


## Cả bộ lưới / vật liệu / hình va chạm hay dùng, nạp lúc vào trận từng món một. Trả false khi hết.
static var _todo: Array = []
static var _warmed := false


static func warm_one() -> bool:
	if _warmed:
		return false
	if _todo.is_empty():
		var ids: Array = KIT.keys()
		for id: String in FORMS:
			ids.append(id)
		for id2: String in THINGS:
			ids.append(id2)
		_todo = ids
	var it: String = _todo.pop_back()
	mesh(it)
	if KIT.has(it):
		plant_mat(it)
	else:
		mat_of(it)
		if FORMS.has(it):
			for k: float in SIZES:
				shape(it, k)
		elif it != "v_binh_dai":
			shape(it)
		balls(it)
	_warmed = _todo.is_empty()
	if _warmed:
		for k2: String in ["da_tho", "da_tho_lanh", "da_tho_sau", "da_lanh", "da_sau"]:
			solid_mat(k2)
	return not _warmed


const SIZES := [0.7, 0.85, 1.0, 1.2]
## Khối đá lớn -> [bán kính chân, cao] ở cỡ 1.
const FORMS := {
	"vom_a": [7.0, 7.0], "vom_b": [5.5, 5.7], "hang_a": [6.6, 5.9], "mai_a": [7.0, 4.2], "cot_a": [3.4, 6.9], "cot_b": [2.7, 4.5],
	"mo_a": [4.1, 2.3], "mo_b": [3.0, 1.9], "mo_c": [5.0, 2.5], "vach_a": [6.3, 8.6], "vach_b": [4.2, 6.3],
}
const THINGS := ["v_phao", "v_nong", "v_thung", "v_thung_vo", "v_hom_a", "v_hom_b", "v_chum", "v_binh", "v_binh_dai", "v_ruong", "v_ruong_mo", "v_ban", "v_ngua", "v_vua",
	"v_cot_a", "v_cot_b", "v_cot_nga", "v_tuong_a", "v_tuong_b", "v_thap_canh", "v_cong", "v_ong", "v_suon", "v_suon_b", "v_chuong", "v_neo", "v_buom"]


## Cây rải bằng MultiMesh cho nơi đặt tay (bờ đảo, điểm lặn, công trình chìm). items: loại cũ, danh sách Transform3D đã nhân cỡ theo cây cũ.
## Trả các nút vừa tạo, đã gắn vào parent.
static func scatter(parent: Node3D, kind: String, xfs: Array, rng_seed: int, extra := 0.0) -> Array:
	if xfs.is_empty():
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var by := {}
	for x: Transform3D in xfs:
		if kind == "kelp":
			_kelp_rows(by, x, rng)
			continue
		var p := pick(kind, rng)
		var k: float = FIT.get(kind, 1.0)
		if not by.has(p[0]):
			by[p[0]] = []
		(by[p[0]] as Array).append([Transform3D(x.basis.scaled_local(Vector3.ONE * k), x.origin), p[1]])
	var out: Array = []
	for id: String in by:
		out.append(_multi(parent, id, by[id], extra))
	return out


## San hô cứng đủ to để cản người: [[tâm, bán kính], ...] cho một danh sách cây loại cũ.
static func hard_balls(kind: String, xfs: Array) -> Array:
	var out: Array = []
	if not VAR.has(kind):
		return out
	var kit: Array = KIT[VAR[kind][0]]
	for x: Transform3D in xfs:
		var r := float(kit[2]) * x.basis.x.length() * float(FIT.get(kind, 1.0))
		if r >= SeaFlora.HARD_MIN:
			out.append([x.origin + Vector3(0.0, r * 0.55, 0.0), r * 0.9])
	return out


static func _multi(parent: Node3D, id: String, list: Array, extra: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh(id)
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_custom_data(i, list[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.name = id
	mi.multimesh = mm
	mi.material_override = plant_mat(id)
	mi.layers = 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = far_of(id) + extra
	parent.add_child(mi)
	return mi


## Một cây tảo bẹ cao h (m) dựng từ các đốt 4 m chồng nhau. x: gốc + hướng xoay (cột y dài h, bề ngang cỡ 1).
static func _kelp_rows(by: Dictionary, x: Transform3D, rng: RandomNumberGenerator) -> void:
	var h := x.basis.y.length()
	var bs := x.basis.orthonormalized()
	for e: Array in kelp_parts(h):
		if not by.has(e[0]):
			by[e[0]] = []
		var c := tint("tao_be_goc", rng)
		c.a = float(e[1]) / 64.0
		(by[e[0]] as Array).append([Transform3D(bs.scaled(Vector3.ONE * float(e[2])), x.origin + Vector3(0.0, e[1], 0.0)), c])


## Các đốt của cây cao h: [[lưới, độ cao chân đốt, cỡ], ...].
static func kelp_parts(h: float) -> Array:
	if h < 5.6:
		return [["tao_be_ngon", 0.0, h / 4.2]]
	var n := maxi(2, roundi(h / 4.3))
	var k := h / (n * 4.0 + 0.2)
	var out: Array = []
	for i in n:
		out.append(["tao_be_goc" if i == 0 else ("tao_be_ngon" if i == n - 1 else "tao_be_than"), i * 4.0 * k, k])
	return out


## Một khối đá lớn / đồ chìm dưới dạng nút, có va chạm khi hard.
static func thing(id: String, xf: Transform3D, k := 1.0, hard := true, biome := 0, dry := false) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = mesh(id)
	mi.material_override = thing_mat(id, true) if dry else mat_of(id, biome)
	mi.transform = Transform3D(xf.basis.orthonormalized().scaled_local(Vector3.ONE * k), xf.origin)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not hard:
		return mi
	var root := StaticBody3D.new()
	root.name = id
	root.collision_layer = 1
	root.collision_mask = 0
	root.transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
	mi.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO)
	root.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = shape(id, k)
	root.add_child(cs)
	return root
