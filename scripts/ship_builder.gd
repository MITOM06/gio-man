class_name ShipBuilder
extends RefCounted
## Dựng hình một con tàu buồm hoàn toàn bằng code từ bảng thông số (Game.SHIPS).
## Quy ước: mũi tàu hướng -Z, mạn phải +X, mặt nước ở y = 0.
## Bố trí boong (cầu thang, miệng hầm, khoang dưới, chòi quan sát, dây chằng) lấy từ ShipLayout.
##
## Để nhẹ máy, mọi chi tiết tĩnh được gộp vào vài mesh lớn (Geo = màu theo đỉnh, Kit = đạo cụ Kenney),
## và mỗi (loại tàu, phe) chỉ dựng một lần rồi nhân bản.

const C_IRON := Color(0.10, 0.10, 0.11)
const C_DARK := Color(0.06, 0.05, 0.05)
const C_ROPE := Color(0.60, 0.52, 0.37)
const C_TAR := Color(0.12, 0.10, 0.08)
const C_GOLD := Color(0.82, 0.62, 0.18)
const C_BRASS := Color(0.72, 0.55, 0.22)
const C_GLASS := Color(1.0, 0.80, 0.42)
const C_SKYLIGHT := Color(0.66, 0.76, 0.86)
const C_INNER := Color(0.50, 0.39, 0.26)
const C_FLOOR := Color(0.44, 0.34, 0.23)
const C_CLOTH := Color(0.80, 0.76, 0.64)

static var _tex := {}
static var _mats := {}
static var _templates := {}
static var _paint_keys: Array = []      # khuôn dựng của các kiểu sơn người chơi (giữ ít, bỏ cái cũ nhất)
const PAINT_KEEP := 4
static var _kit_cache := {}
static var _kit_mat: Material


# =====================================================================
# Gom hình học
# =====================================================================

## Mesh màu theo đỉnh, pháp tuyến phẳng. Chiều quấn tam giác không quan trọng (vật liệu hai mặt).
class Geo extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()

	func tri(a: Vector3, b: Vector3, d: Vector3, col: Color) -> void:
		var nn := (d - a).cross(b - a)
		if nn.length_squared() < 1e-12:
			return
		nn = nn.normalized()
		v.append(a)
		v.append(b)
		v.append(d)
		n.append(nn)
		n.append(nn)
		n.append(nn)
		c.append(col)
		c.append(col)
		c.append(col)

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void:
		tri(a, b, d, col)
		tri(a, d, e, col)

	## Hộp là hình dùng nhiều nhất (tàu lớn hơn chục nghìn cái): chép từ hộp đơn vị thay vì gọi quad / tri từng mặt.
	static var _ub: Geo      # hộp 1 x 1 x 1 dựng bằng đường thường (_box_slow)

	func box(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
		if size.x < 0.001 or size.y < 0.001 or size.z < 0.001 or not basis.is_conformal() or not is_equal_approx(basis.determinant(), 1.0):
			_box_slow(center, size, col, basis)
			return
		if _ub == null:
			_ub = Geo.new()
			_ub._box_slow(Vector3.ZERO, Vector3.ONE, Color.WHITE, Basis.IDENTITY)
		v.append_array(Transform3D(basis * Basis.from_scale(size), center) * _ub.v)
		n.append_array(_ub.n if basis == Basis.IDENTITY else Transform3D(basis, Vector3.ZERO) * _ub.n)
		var cc := PackedColorArray()
		cc.resize(_ub.v.size())
		cc.fill(col)
		c.append_array(cc)

	func _box_slow(center: Vector3, size: Vector3, col: Color, basis: Basis) -> void:
		var h := size * 0.5
		var p: Array[Vector3] = []
		for i in 8:
			p.append(center + basis * Vector3(h.x if (i & 1) else -h.x, h.y if (i & 2) else -h.y, h.z if (i & 4) else -h.z))
		quad(p[0], p[1], p[3], p[2], col)
		quad(p[4], p[6], p[7], p[5], col)
		quad(p[0], p[4], p[5], p[1], col)
		quad(p[2], p[3], p[7], p[6], col)
		quad(p[0], p[2], p[6], p[4], col)
		quad(p[1], p[5], p[7], p[3], col)

	## Trụ / nón cụt từ a tới b. smooth = pháp tuyến tròn (cột buồm), không thì phẳng từng mặt.
	func cyl(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, seg := 6, caps := false, smooth := false) -> void:
		var y := b - a
		if y.length_squared() < 1e-8:
			return
		y = y.normalized()
		var x := y.cross(Vector3.FORWARD)
		if x.length_squared() < 1e-4:
			x = y.cross(Vector3.RIGHT)
		x = x.normalized()
		var z := x.cross(y)
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var d0 := x * cos(a0) + z * sin(a0)
			var d1 := x * cos(a1) + z * sin(a1)
			var p0 := a + d0 * r0
			var p1 := a + d1 * r0
			var p2 := b + d1 * r1
			var p3 := b + d0 * r1
			if smooth:
				var fn := (p2 - p0).cross(p1 - p0)
				var s := 1.0 if fn.dot(d0 + d1) >= 0.0 else -1.0
				for q: Array in [[p0, d0], [p1, d1], [p2, d1], [p0, d0], [p2, d1], [p3, d0]]:
					v.append(q[0])
					n.append((q[1] as Vector3) * s)
					c.append(col)
			else:
				quad(p0, p1, p2, p3, col)
			if caps:
				tri(a, p1, p0, col)
				tri(b, p3, p2, col)

	## Vòng tròn (vành bánh lái, vòng neo) ghép từ các đoạn trụ. ax_u, ax_v = hai trục của mặt phẳng vòng.
	func ring(center: Vector3, ax_u: Vector3, ax_v: Vector3, radius: float, thick: float, col: Color, seg := 12) -> void:
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			cyl(center + (ax_u * cos(a0) + ax_v * sin(a0)) * radius, center + (ax_u * cos(a1) + ax_v * sin(a1)) * radius, thick, thick, col, 4)

	func node(nm: String, mat: Material, shadows := true) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.name = nm
		if v.size() > 0:
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = n
			arr[Mesh.ARRAY_COLOR] = c
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mi.mesh = m
		mi.material_override = mat
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi


## Gộp các đạo cụ Kenney (thùng, hòm, rương, pháo...) thành một mesh dùng chung texture colormap.
class Kit extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var foot: Array = []      # hộp bao từng đạo cụ đã đặt: {n, lo, hi} (kiểm xuyên vật thể)

	func add(model: String, xf: Transform3D) -> void:
		for part: Dictionary in ShipBuilder._kit_parts(model):
			var pv: PackedVector3Array = part["v"]
			var pn: PackedVector3Array = part["n"]
			var pu: PackedVector2Array = part["uv"]
			var pi: PackedInt32Array = part["idx"]
			var base := v.size()
			var nb := xf.basis.orthonormalized()
			v.append_array(xf * pv)
			n.append_array(Transform3D(nb, Vector3.ZERO) * pn)
			uv.append_array(pu)
			for i in pi:
				idx.append(base + i)

	func put(model: String, pos: Vector3, yaw := 0.0, s := 1.0) -> void:
		var from := v.size()
		add(model, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos))
		if v.size() > from:
			var lo := v[from]
			var hi := v[from]
			for i in range(from + 1, v.size()):
				lo = lo.min(v[i])
				hi = hi.max(v[i])
			foot.append({"n": model, "lo": lo, "hi": hi})

	func node(nm: String, shadows := true) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.name = nm
		if v.size() > 0:
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = n
			arr[Mesh.ARRAY_TEX_UV] = uv
			arr[Mesh.ARRAY_INDEX] = idx
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mi.mesh = m
		mi.material_override = ShipBuilder._kit_mat
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi


static func _kit_collect(nd: Node, xf: Transform3D, out: Array) -> void:
	if nd is Node3D:
		xf = xf * (nd as Node3D).transform
	if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
		var m: Mesh = (nd as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var arr := m.surface_get_arrays(s)
			var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var sn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var su: Variant = arr[Mesh.ARRAY_TEX_UV]
			var si: Variant = arr[Mesh.ARRAY_INDEX]
			var pv := PackedVector3Array()
			var pn := PackedVector3Array()
			var pu := PackedVector2Array()
			var pi := PackedInt32Array()
			var nb := xf.basis.orthonormalized()
			for i in sv.size():
				pv.append(xf * sv[i])
				pn.append(nb * sn[i])
				pu.append((su as PackedVector2Array)[i] if su != null else Vector2.ZERO)
			if si != null:
				pi = si
			else:
				for i in sv.size():
					pi.append(i)
			out.append({"v": pv, "n": pn, "uv": pu, "idx": pi})
			if _kit_mat == null:
				var src := m.surface_get_material(s)
				if src is BaseMaterial3D:
					var dup: BaseMaterial3D = src.duplicate()
					dup.albedo_color = Color(0.56, 0.52, 0.46)
					dup.roughness = 0.85
					_kit_mat = dup
				else:
					_kit_mat = src
	for ch in nd.get_children():
		_kit_collect(ch, xf, out)


static func _kit_parts(model: String) -> Array:
	if not _kit_cache.has(model):
		var parts: Array = []
		var nd := Island.kit(model)
		_kit_collect(nd, Transform3D.IDENTITY, parts)
		nd.free()
		_kit_cache[model] = parts
	return _kit_cache[model]


# =====================================================================
# Vật liệu, texture
# =====================================================================

static func _cloth_tex() -> ImageTexture:
	if _tex.has("cloth"):
		return _tex["cloth"]
	var S := 256
	var img := Image.create(S, S, true, Image.FORMAT_RGB8)
	var ns := FastNoiseLite.new()
	ns.frequency = 0.012
	var weave := FastNoiseLite.new()
	weave.frequency = 0.4
	for y in S:
		for x in S:
			var g: float = 0.95 + 0.03 * weave.get_noise_2d(x, y) + 0.05 * ns.get_noise_2d(x, y)
			g -= 0.07 * float(y) / S
			if (x % 32) < 2:
				g *= 0.86
			var band: bool = (y >= 44 and y < 48) or (y >= 82 and y < 86)
			if band:
				g *= 0.85
			var below_band: bool = (y >= 48 and y < 58) or (y >= 86 and y < 96)
			if below_band and (x % 32) >= 15 and (x % 32) <= 16:
				g *= 0.70
			if x < 4 or x > S - 5 or y < 4 or y > S - 5:
				g *= 0.78
			g = clampf(g, 0.0, 1.0)
			img.set_pixel(x, y, Color(g, g, g))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex["cloth"] = t
	return t


## Cờ người chơi chỉ phụ thuộc mẫu cờ đang chọn, không phụ thuộc màu sơn.
static func _flag_key(faction: String) -> String:
	if faction.begins_with("player"):
		return "player#" + str(Paint.look_of(faction)["flag"])
	return faction


static func _flag_tex(faction: String) -> ImageTexture:
	faction = _flag_key(faction)
	var key := "flag_" + faction
	if _tex.has(key):
		return _tex[key]
	var W := 96
	var H := 64
	var img := Image.create(W, H, true, Image.FORMAT_RGB8)
	var white := Color(0.93, 0.92, 0.88)
	var kind := faction.get_slice("@", 0)
	var nat := faction.get_slice("@", 1) if faction.contains("@") else ""
	var own_flag := faction.get_slice("#", 1) if faction.begins_with("player#") else ""
	for y in H:
		for x in W:
			var col: Color
			var p := Vector2(x, y)
			var np: Variant = Nations.flag_pixel(nat, x, y, W, H) if nat != "" else null
			if own_flag != "":
				np = Paint.flag_pixel(own_flag, x, y, W, H)
			if np != null:
				col = np
			elif kind == "pirate":
				col = Color(0.03, 0.03, 0.03)
				var skull := p.distance_to(Vector2(48, 24)) < 13.0 or (absf(x - 48.0) < 7.5 and y >= 30 and y < 41)
				var eyes := p.distance_to(Vector2(43, 23)) < 3.6 or p.distance_to(Vector2(53, 23)) < 3.6 or (absf(x - 48.0) < 1.5 and y >= 28 and y < 32)
				var teeth := (y >= 36 and y < 41) and (int(x) % 4 == 0) and absf(x - 48.0) < 7.5
				var bones := false
				for seg: Array in [[Vector2(22, 44), Vector2(74, 58)], [Vector2(74, 44), Vector2(22, 58)]]:
					var a: Vector2 = seg[0]
					var b: Vector2 = seg[1]
					var tt := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
					if p.distance_to(a.lerp(b, tt)) < 2.6 or p.distance_to(a) < 4.5 or p.distance_to(b) < 4.5:
						bones = true
				if (skull and not eyes and not teeth) or bones:
					col = white
			elif kind == "merchant":
				col = Color(0.10, 0.27, 0.66)
				if absf(y - 32.0) < 6.0 or absf(x - 34.0) < 6.0:
					col = white
			elif kind == "navy":
				# Cờ tuần tra: nền trắng, chữ thập xanh đậm chéo, viền đỏ.
				col = white
				var dd := absf((x - 48.0) * 0.67 - (y - 32.0))
				var dd2 := absf((x - 48.0) * 0.67 + (y - 32.0))
				if dd < 5.0 or dd2 < 5.0:
					col = Color(0.08, 0.16, 0.42)
				if y < 4 or y > H - 5:
					col = Color(0.70, 0.08, 0.08)
			else:
				col = Color(0.70, 0.07, 0.07)
				if y < 5 or y > H - 6:
					col = C_GOLD
				var sun := p.distance_to(Vector2(40, 32))
				if sun < 11.0 or (sun < 19.0 and int(floor((p - Vector2(40, 32)).angle() / (TAU / 16.0) + 16.0)) % 2 == 0 and sun > 13.0):
					col = C_GOLD
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


## Thân tàu: vân gỗ ảnh chụp, gỗ ướt và rêu ở mép nước (shaders/hull.gdshader).
static func _hull_mat() -> ShaderMaterial:
	if _mats.has("hull"):
		return _mats["hull"]
	var m := _shader_mat("hull", "res://shaders/hull.gdshader")
	m.set_shader_parameter("detail", load("res://assets/polyhaven/hull_detail.jpg"))
	m.set_shader_parameter("detail_n", load("res://assets/polyhaven/hull_normal.jpg"))
	var n := FastNoiseLite.new()
	n.frequency = 0.02
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	m.set_shader_parameter("noise", t)
	return m


## Mặt boong: ván dọc ảnh chụp nhân với màu đỉnh.
static func _deck_mat() -> StandardMaterial3D:
	if _mats.has("deck"):
		return _mats["deck"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_texture = load("res://assets/polyhaven/deck_detail.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/polyhaven/deck_normal.jpg")
	m.normal_scale = 1.0
	m.roughness = 0.82
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["deck"] = m
	return m


## Cột, lan can, súng, đồ đạc: gỗ có vân ảnh chụp, sắt và đồng ra kim loại (shaders/detail.gdshader).
static func _detail_mat() -> ShaderMaterial:
	if _mats.has("detail"):
		return _mats["detail"]
	var m := _shader_mat("detail", "res://shaders/detail.gdshader")
	m.set_shader_parameter("grain", load("res://assets/polyhaven/hull_detail.jpg"))
	m.set_shader_parameter("grain_n", load("res://assets/polyhaven/hull_normal.jpg"))
	var n := FastNoiseLite.new()
	n.frequency = 0.03
	n.fractal_octaves = 3
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	m.set_shader_parameter("noise", t)
	return m


static func _shader_mat(key: String, path: String) -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load(path)
	_mats[key] = m
	return m


## c2 / stripes: buồm sọc hai màu (stripes = số cặp sọc mỗi cánh, 0 = một màu).
static func _sail_mat(c: Color, c2 := Color.BLACK, stripes := 0.0) -> ShaderMaterial:
	var key := "sail_" + c.to_html()
	if stripes > 0.0:
		key += "_%s_%d" % [c2.to_html(), int(stripes)]
	if _mats.has(key):
		return _mats[key]
	var m := _shader_mat(key, "res://shaders/sail.gdshader")
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("cloth", _cloth_tex())
	if stripes > 0.0:
		m.set_shader_parameter("tint2", c2)
		m.set_shader_parameter("stripes", stripes)
	return m


static func _flag_mat(faction: String) -> ShaderMaterial:
	faction = _flag_key(faction)
	var key := "flagmat_" + faction
	if _mats.has(key):
		return _mats[key]
	var m := _shader_mat(key, "res://shaders/flag.gdshader")
	m.set_shader_parameter("tex", _flag_tex(faction))
	return m


static func _rope_mat() -> StandardMaterial3D:
	if _mats.has("rope"):
		return _mats["rope"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Vẽ ở lượt trong suốt để không ghi vào depth: shader biển dựa vào depth để vẽ bọt,
	# vật mảnh ghi depth sẽ làm nước sau nó loé trắng thành chấm.
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats["rope"] = m
	return m


static func _line_mat() -> StandardMaterial3D:
	if _mats.has("line"):
		return _mats["line"]
	var m := StandardMaterial3D.new()
	m.albedo_color = C_TAR
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats["line"] = m
	return m


# =====================================================================
# Hình dạng thân tàu (ShipLayout và ship.gd phụ thuộc — không đổi chữ ký)
# =====================================================================

static func profile(spec: Dictionary) -> Dictionary:
	var L: float = spec["length"]
	var big: bool = L >= 29.0
	return {
		"L": L, "B": float(spec["beam"]), "D": float(spec["draft"]), "F": float(spec["freeboard"]),
		"bul": 1.05 if big else 0.9,
		"qs": 0.72 if big else 0.76,
		"qh": clampf(L * 0.045, 0.7, 2.2),
		"fe": 0.15 if big else -1.0,
		"fh": 0.9 if big else 0.0,
		"rb": L * 0.07, "rs": L * 0.035,
		"n": int(spec.get("decks", 1)),
	}


static func deck_y(p: Dictionary, t: float) -> float:
	var y: float = p.F + p.F * 0.2 * pow(absf(2.0 * t - 1.0), 2.2)
	if t >= p.qs:
		y += p.qh
	elif t <= p.fe:
		y += p.fh
	return y


static func keel_y(p: Dictionary, t: float) -> float:
	var f := 1.0
	if t < 0.14:
		f = lerpf(0.35, 1.0, smoothstep(0.0, 0.14, t))
	elif t > 0.86:
		f = lerpf(1.0, 0.7, smoothstep(0.86, 1.0, t))
	return -p.D * f


static func plan(t: float) -> float:
	if t < 0.38:
		return pow(sin((t / 0.38) * PI * 0.5), 0.75)
	if t > 0.7:
		var u := (t - 0.7) / 0.3
		return lerpf(1.0, 0.72, u * u)
	return 1.0


static func _shape(t: float) -> float:
	if t < 0.4:
		return lerpf(1.35, 0.55, smoothstep(0.0, 0.4, t))
	return lerpf(0.55, 0.85, smoothstep(0.75, 1.0, t))


## Nửa bề ngang của thân tàu ở vị trí t (0 = mũi, 1 = đuôi) và độ cao y.
static func half_breadth(p: Dictionary, t: float, y: float) -> float:
	var wd: float = p.B * 0.5 * plan(t)
	var dy := deck_y(p, t)
	if y >= dy:
		return wd * (1.0 - 0.05 * (y - dy) / p.bul)
	var ky := keel_y(p, t)
	var s := clampf((y - ky) / (dy - ky), 0.0, 1.0)
	return wd * pow(sin(s * PI * 0.5), _shape(t))


static func z_at(p: Dictionary, t: float, y: float) -> float:
	var z: float = (t - 0.5) * p.L
	var ky := keel_y(p, t)
	var top: float = deck_y(p, t) + p.bul
	var yn := clampf((y - ky) / (top - ky), 0.0, 1.0)
	if t < 0.25:
		var a := 1.0 - t / 0.25
		z -= p.rb * yn * a * a
	elif t > 0.85:
		var b := (t - 0.85) / 0.15
		z += p.rs * yn * b * b
	return z


## Điểm trên vỏ tàu tại (t, y), mạn sx (+1 phải, -1 trái).
static func _hp(p: Dictionary, t: float, y: float, sx: float) -> Vector3:
	return Vector3(half_breadth(p, t, y) * sx, y, z_at(p, t, y))


static func _rows(p: Dictionary, t: float) -> Array:
	var ky := keel_y(p, t)
	var dy := deck_y(p, t)
	return [ky, ky * 0.6, ky * 0.25, 0.0, 0.24, dy * 0.5, dy - 0.25, dy, dy + p.bul]


static func _stations(p: Dictionary) -> Array:
	var ts: Array = []
	for i in 31:
		ts.append(i / 30.0)
	for step: float in [p.qs, p.fe]:
		if step > 0.0:
			ts.append(step - 0.004)
			ts.append(step + 0.0005)
	ts.sort()
	return ts


static func _quad(st: SurfaceTool, p: Dictionary, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, uvs: float) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_uv(Vector2(v.z * uvs, v.y * uvs * 2.0))
		st.set_uv2(_plank_uv(p, v.z, v.y))
		st.add_vertex(v)


## Toạ độ ván vỏ (shaders/hull.gdshader): trừ độ cong boong để mạch ván chạy song song mép mạn.
static func _plank_uv(p: Dictionary, z: float, y: float) -> Vector2:
	var t := z / float(p.L) + 0.5
	var sheer: float = float(p.F) * 0.2 * pow(absf(2.0 * t - 1.0), 2.2)
	return Vector2(z, y - sheer * clampf(y / float(p.F), 0.0, 1.0))


static func _build_hull(root: Node3D, p: Dictionary, col: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sd := SurfaceTool.new()
	sd.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bands: Array = [col.bottom, col.bottom, col.bottom, col.boot, col.hull, col.hull_b, col.wale, col.stripe]
	var nb := bands.size()
	var ts := _stations(p)
	var hole: Dictionary = ShipLayout.stairs(p)[0]
	var hole_a: float = ShipLayout.t_of(p, minf(hole.z_top, hole.z_bot))
	var hole_b: float = ShipLayout.t_of(p, maxf(hole.z_top, hole.z_bot))
	ts.append(hole_a)
	ts.append(hole_b)
	ts.sort()
	var prev: Array = []
	for i in ts.size():
		var t: float = ts[i]
		var ys := _rows(p, t)
		var pts: Array = []
		for y: float in ys:
			pts.append(Vector3(half_breadth(p, t, y), y, z_at(p, t, y)))
		if i > 0:
			for r in nb:
				var a: Vector3 = prev[r]
				var b: Vector3 = pts[r]
				var c: Vector3 = pts[r + 1]
				var d: Vector3 = prev[r + 1]
				_quad(st, p, a, b, c, d, bands[r], 0.22)
				_quad(st, p, Vector3(-b.x, b.y, b.z), Vector3(-a.x, a.y, a.z), Vector3(-d.x, d.y, d.z), Vector3(-c.x, c.y, c.z), bands[r], 0.22)
			# Mặt boong
			var dl: Vector3 = prev[nb - 1]
			var dr: Vector3 = pts[nb - 1]
			var mid: float = (t + float(ts[i - 1])) * 0.5
			if float(ts[i - 1]) < float(p.qs) and t > float(p.qs) and dr.y > dl.y + 0.05:
				# Bậc lầu lái: gập vuông góc nằm gọn trong vách lầu lái (z = zq - 0.035), không để mặt ván dốc
				# chéo qua vách / khung cửa / vách trong khoang thuyền trưởng (đè hình).
				var zm := ShipLayout.z_of(p, float(p.qs)) - 0.035
				var xv := lerpf(dl.x, dr.x, clampf((zm - dl.z) / maxf(dr.z - dl.z, 0.001), 0.0, 1.0))
				# Mặt đứng chừa lỗ cửa khoang thuyền trưởng (nếu có): mép lỗ nằm trong khung cửa.
				var xd: float = float(ShipLayout.cabin(p).get("door", -1.0)) + 0.05
				var risers: Array = [[-xv, xv]] if xd <= 0.0 else [[-xv, -xd], [xd, xv]]
				var vs: Array = [
						Vector3(-dl.x, dl.y, dl.z), Vector3(dl.x, dl.y, dl.z), Vector3(xv, dl.y, zm), Vector3(-dl.x, dl.y, dl.z), Vector3(xv, dl.y, zm), Vector3(-xv, dl.y, zm),
						Vector3(-xv, dr.y, zm), Vector3(xv, dr.y, zm), Vector3(dr.x, dr.y, dr.z), Vector3(-xv, dr.y, zm), Vector3(dr.x, dr.y, dr.z), Vector3(-dr.x, dr.y, dr.z)]
				for rs: Array in risers:
					var ra: float = rs[0]
					var rb: float = rs[1]
					vs.append_array([Vector3(ra, dl.y, zm), Vector3(rb, dl.y, zm), Vector3(rb, dr.y, zm), Vector3(ra, dl.y, zm), Vector3(rb, dr.y, zm), Vector3(ra, dr.y, zm)])
				for v: Vector3 in vs:
					sd.set_color(col.deck)
					sd.set_uv(Vector2(v.x * 0.42, v.z * 0.42))
					sd.add_vertex(v)
				prev = pts
				continue
			var strips: Array = [[-1.0, 1.0]]
			if mid > hole_a and mid < hole_b:
				strips = [[-1.0, NAN], [NAN, 1.0]]
			for k in strips.size():
				# Mép dải: -1 / 1 là lan can, NAN là mép miệng thang.
				var la: Vector3 = Vector3(-dl.x, dl.y, dl.z) if k == 0 or strips.size() == 1 else Vector3(hole.x1, dl.y, dl.z)
				var lb: Vector3 = Vector3(-dr.x, dr.y, dr.z) if k == 0 or strips.size() == 1 else Vector3(hole.x1, dr.y, dr.z)
				var ra: Vector3 = dl if k == 1 or strips.size() == 1 else Vector3(hole.x0, dl.y, dl.z)
				var rb: Vector3 = dr if k == 1 or strips.size() == 1 else Vector3(hole.x0, dr.y, dr.z)
				for v: Vector3 in [la, ra, rb, la, rb, lb]:
					sd.set_color(col.deck)
					sd.set_uv(Vector2(v.x * 0.42, v.z * 0.42))
					sd.add_vertex(v)
		prev = pts
	# Đuôi tàu (transom)
	for r in nb:
		var a2: Vector3 = prev[r]
		var c2: Vector3 = prev[r + 1]
		var tc: Color = bands[r] if r < 5 else col.stern
		for v: Vector3 in [Vector3(-a2.x, a2.y, a2.z), a2, c2, Vector3(-a2.x, a2.y, a2.z), c2, Vector3(-c2.x, c2.y, c2.z)]:
			st.set_color(tc)
			st.set_uv(Vector2(v.x * 0.22, v.y * 0.44))
			st.set_uv2(Vector2(v.x, v.y))
			st.add_vertex(v)
	st.generate_normals()
	st.generate_tangents()
	sd.generate_normals()
	sd.generate_tangents()
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	hull.mesh = st.commit()
	hull.material_override = _hull_mat()
	root.add_child(hull)
	var deck := MeshInstance3D.new()
	deck.name = "Deck"
	deck.mesh = sd.commit()
	deck.material_override = _deck_mat()
	root.add_child(deck)


## Nẹp gỗ chạy dọc thân tàu ở độ cao yf(t): nhô ra out_off, ăn vào in_off, cao 2*hh.
static func _rail(g: Geo, p: Dictionary, yf: Callable, out_off: float, in_off: float, hh: float, col: Color, t0 := 0.0, t1 := 1.0) -> void:
	var prev: Array = []
	for t: float in _stations(p):
		if t < t0 or t > t1:
			continue
		var y: float = yf.call(t)
		var hb := half_breadth(p, t, y)
		var z := z_at(p, t, y)
		var xo := hb + out_off
		var xi := maxf(hb - in_off, 0.0)
		var cur: Array = [Vector3(xo, y - hh, z), Vector3(xo, y + hh, z), Vector3(xi, y + hh, z), Vector3(xi, y - hh, z)]
		if not prev.is_empty():
			for sx: float in [1.0, -1.0]:
				var m := Vector3(sx, 1, 1)
				for k in 4:
					var k2 := (k + 1) % 4
					g.quad((prev[k] as Vector3) * m, (cur[k] as Vector3) * m, (cur[k2] as Vector3) * m, (prev[k2] as Vector3) * m, col)
		prev = cur


static func _build_hull_trim(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.det
	var bul: float = p.bul
	# Nẹp trên lan can, nẹp chính dưới mép boong, nẹp thấp giữa thân.
	_rail(g, p, func(t: float) -> float: return deck_y(p, t) + bul + 0.04, 0.07, 0.17, 0.05, col.wale.lightened(0.12))
	_rail(g, p, func(t: float) -> float: return deck_y(p, t) - 0.13, 0.07, 0.02, 0.11, col.wale)
	_rail(g, p, func(t: float) -> float: return deck_y(p, t) * 0.5, 0.05, 0.02, 0.07, col.wale, 0.03, 1.0)
	# Hai đai gỗ dày (wales) ôm thân ngay trên mớn nước, sơn hắc ín: nét đặc trưng tàu thế kỷ 18.
	var black: Color = (col.wale as Color).lerp(C_TAR, 0.6)
	var F: float = p.F
	_rail(g, p, func(t: float) -> float: return F * 0.30 + F * 0.12 * pow(absf(2.0 * t - 1.0), 2.2), 0.09, 0.03, F * 0.035, black)
	if float(p.L) >= 29.0:
		_rail(g, p, func(t: float) -> float: return F * 0.19 + F * 0.11 * pow(absf(2.0 * t - 1.0), 2.2), 0.08, 0.03, F * 0.028, black)
		# Lỗ thoát nước sát mặt boong, vệt tối chảy xuống.
		for k in range(1, 9):
			var t := 0.2 + k * 0.08
			var y := deck_y(p, t) + 0.05
			var hb := half_breadth(p, t, y)
			for sx: float in [1.0, -1.0]:
				g.box(Vector3((hb + 0.015) * sx, y, z_at(p, t, y)), Vector3(0.04, 0.09, 0.26), C_DARK)
	for gl: int in _gun_levels(cx):
		var ry := ShipLayout.level_y(p, gl) - 0.05
		_rail(g, p, func(_t: float) -> float: return ry, 0.04, 0.02, 0.05, col.wale, 0.05, 1.0)


# =====================================================================
# Mũi và đuôi
# =====================================================================

static func _build_bow(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.det
	var L: float = p.L
	var sc: float = cx.sc
	var rail0: float = deck_y(p, 0.0) + p.bul
	# Sống mũi
	var prev := Vector3.ZERO
	var n := 7
	for i in n + 1:
		var y := lerpf(keel_y(p, 0.0), rail0 + 0.45, i / float(n))
		var pt := Vector3(0.0, y, z_at(p, 0.0, minf(y, rail0)) - 0.06 - maxf(0.0, y - rail0) * 0.5)
		if i > 0:
			g.cyl(prev, pt, 0.13 * sc, 0.13 * sc, col.wale, 6)
		prev = pt
	# Xà mũi (bowsprit): gốc trong thân, chui lên khỏi boong, tì lên đầu sống mũi rồi vươn chéo ra trước;
	# đầu xà chính nối thêm một xà nhỏ (jib-boom). Xem ShipLayout.bowsprit.
	var mast_r: float = cx.mast_r
	var bsp := ShipLayout.bowsprit(p)
	var bs_a: Vector3 = bsp.heel
	var bs_out: Vector3 = bsp.out
	var bs_dir: Vector3 = bsp.dir
	var bs_r: float = bsp.r
	var bs_cap: Vector3 = bsp.cap
	var bs_b: Vector3 = bsp.tip
	g.cyl(bs_a, bs_cap, bs_r * 1.08, mast_r * 0.5, col.mast, 8, true, true)
	var boom_up := Vector3(0.0, bs_r * 0.75, 0.0)
	g.cyl(bs_cap - bs_dir * (L * 0.07) + boom_up, bs_b + boom_up, mast_r * 0.4, mast_r * 0.22, col.mast, 7, true, true)
	g.box(bs_cap + boom_up * 0.5, Vector3(mast_r * 1.2, bs_r + mast_r * 1.1, 0.22), C_IRON)
	var front: float = bsp.front
	var rest: float = bsp.rest
	var at_front := Vector3(0.0, rest, front)
	# Đai chằng xà vào sống mũi (gammoning) và đai đầu sống mũi.
	for back: float in [0.12, 0.34]:
		g.cyl(at_front - bs_dir * (back + 0.06), at_front - bs_dir * (back - 0.06), bs_r * 1.14, bs_r * 1.14, C_IRON, 8)
	# Hai trụ đầu sống mũi (knightheads) ôm hai bên xà.
	var kz := front + 0.4
	var ky := rest - 0.4 * tan(ShipLayout.BOWSPRIT_STEEVE)
	for sx0: float in [1.0, -1.0]:
		g.cyl(Vector3((bs_r + 0.08) * sx0, rail0 - 0.5, kz), Vector3((bs_r + 0.08) * sx0, ky + bs_r * 0.7, kz), 0.09 * sc, 0.08 * sc, col.wale, 6, true)
	# Cổ gỗ chèn quanh chỗ xà chui lên khỏi boong.
	var fy := bs_out.y
	g.box(Vector3(0.0, fy + 0.06, bs_out.z - 0.15), Vector3(bs_r * 2.0 + 0.3, 0.12, 0.5), col.wale.darkened(0.15))
	# Vật cản theo từng khúc xà nhô trên boong: người đi hai bên.
	var z1 := bs_out.z
	while z1 > front + 0.2:
		var z0 := maxf(front + 0.2, z1 - 0.4)
		var top := rest - (z0 - front) * tan(ShipLayout.BOWSPRIT_STEEVE) + bs_r
		_foot(cx, "xa_mui", 0, Vector3(-bs_r, ShipLayout.floor_y(p, 0.0, z1), z0), Vector3(bs_r, top, z1))
		z1 = z0
	cx["bs_a"] = bs_a
	cx["bs_b"] = bs_b
	# Tượng mũi: khối vàng vươn dưới bowsprit
	var fig_a := Vector3(0.0, rail0 - 0.25, z_at(p, 0.0, rail0) - 0.1)
	var fig_b := fig_a + Vector3(0.0, 0.42, -1.0).normalized() * (1.5 * sc)
	g.cyl(fig_a, fig_b, 0.26 * sc, 0.13 * sc, C_GOLD, 6)
	g.box(fig_b + Vector3(0, 0.12 * sc, -0.08 * sc), Vector3(0.26, 0.30, 0.30) * sc, C_GOLD, Basis(Vector3.RIGHT, -0.4))
	g.box(fig_a.lerp(fig_b, 0.45) + Vector3(0, -0.02, 0), Vector3(0.75, 0.10, 0.5) * sc, C_GOLD, Basis(Vector3.RIGHT, -0.4))
	# Thanh mũi hai bên
	for sx: float in [1.0, -1.0]:
		var ra := _hp(p, 0.07, deck_y(p, 0.07) + p.bul, sx)
		g.cyl(ra, fig_b + Vector3(0.05 * sx, -0.1, 0.25), 0.06 * sc, 0.05 * sc, col.wale, 5)
		var rb := _hp(p, 0.10, deck_y(p, 0.10) + p.bul * 0.3, sx)
		g.cyl(rb, fig_a.lerp(fig_b, 0.6) + Vector3(0.08 * sx, -0.25, 0), 0.055 * sc, 0.045 * sc, col.wale, 5)
	# Dây chằng dưới bowsprit
	var lines: PackedVector3Array = cx.lines
	lines.append(bs_cap)
	lines.append(Vector3(0.0, 0.4, z_at(p, 0.0, 0.4) - 0.1))
	lines.append(bs_b + boom_up)
	lines.append(bs_cap + Vector3(0.0, -bs_r, 0.0))
	lines.append(bs_cap + Vector3(0.0, -bs_r, 0.0))
	lines.append(Vector3(0.0, 0.9, z_at(p, 0.0, 0.9) - 0.1))
	# Xà treo neo + neo
	for sx: float in [1.0, -1.0]:
		var t := 0.085
		var ry: float = deck_y(p, t) + p.bul
		var hb := half_breadth(p, t, ry)
		var z := z_at(p, t, ry)
		var c_in := Vector3((hb - 0.2) * sx, ry + 0.05, z + 0.2)
		var c_out := Vector3((hb + 0.75 * sc) * sx, ry + 0.22, z - 0.25)
		g.cyl(c_in, c_out, 0.11 * sc, 0.10 * sc, col.mast, 6, true)
		var top := c_out + Vector3(0, -0.35, 0)
		lines.append(c_out)
		lines.append(top)
		var shank := 1.5 * sc
		var bot := top + Vector3(0, -shank, 0)
		g.cyl(top, bot, 0.05 * sc, 0.06 * sc, C_IRON, 6)
		g.ring(top + Vector3(0, 0.1 * sc, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.10 * sc, 0.02 * sc, C_IRON, 8)
		g.box(top + Vector3(0, -0.14 * sc, 0), Vector3(0.10 * sc, 0.10 * sc, 1.25 * sc), col.mast)
		for ax: float in [1.0, -1.0]:
			var tip := bot + Vector3(0.48 * sc * ax, 0.40 * sc, 0)
			g.cyl(bot, tip, 0.055 * sc, 0.04 * sc, C_IRON, 5)
			g.box(tip, Vector3(0.20, 0.20, 0.05) * sc, C_IRON, Basis(Vector3(0, 0, 1), 0.7 * ax))


static func _build_stern(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.det
	var gl: Geo = cx.glass
	var L: float = p.L
	var sc: float = cx.sc
	var dy1 := deck_y(p, 1.0)
	var rail1: float = dy1 + p.bul
	# Cửa sổ khoang thuyền trưởng + khung. Tàu có khoang dưới lầu lái: hàng cửa sổ ngang tầm mắt người
	# đứng trong khoang, đuôi cao thì thêm hàng thứ hai ở trên (nhìn từ trong cũng thấy đúng hai hàng ấy).
	var count := 3 if L < 30.0 else 5
	var rows: Array = [dy1 - 0.9]
	var cab := ShipLayout.cabin(p)
	if not cab.is_empty():
		var low_row: float = float(cab.y) + 1.6
		rows = [low_row, dy1 - 0.9] if dy1 - 0.9 - low_row >= 1.1 else [minf(low_row, dy1 - 0.9)]
	var wy: float = rows[0]
	for ry: float in rows:
		var wz: float = z_at(p, 1.0, ry)
		var hw: float = half_breadth(p, 1.0, ry)
		var ww: float = hw * 1.5 / count
		for i in count:
			var x: float = lerpf(-hw * 0.68, hw * 0.68, i / float(count - 1))
			gl.box(Vector3(x, ry, wz + 0.03), Vector3(ww * 0.78, 0.72, 0.05), C_GLASS)
			g.box(Vector3(x, ry, wz + 0.07), Vector3(0.04, 0.72, 0.04), col.wale)
			g.box(Vector3(x, ry, wz + 0.07), Vector3(ww * 0.78, 0.04, 0.04), col.wale)
			if i > 0:
				var xm: float = x - hw * 1.36 / float(count - 1) * 0.5
				g.box(Vector3(xm, ry, wz + 0.06), Vector3(0.09, 0.86, 0.10), col.stern.darkened(0.3))
		for dyb: float in [0.44, -0.44]:
			var yb := ry + dyb
			g.box(Vector3(0, yb, z_at(p, 1.0, yb) + 0.06), Vector3(half_breadth(p, 1.0, yb) * 1.9, 0.09, 0.12), C_GOLD if dyb > 0.0 else col.wale)
	cx["stern_rows"] = rows
	# Viền vàng + bảng tên
	var ty: float = wy - 0.72
	if ty > 0.5:
		g.box(Vector3(0, ty, z_at(p, 1.0, ty) + 0.05), Vector3(half_breadth(p, 1.0, ty) * 1.85, 0.07, 0.10), C_GOLD)
	var ny: float = wy - 1.05
	if ny > 0.7:
		var nw := half_breadth(p, 1.0, ny) * 1.05
		g.box(Vector3(0, ny, z_at(p, 1.0, ny) + 0.04), Vector3(nw, 0.30, 0.06), C_DARK)
		g.box(Vector3(0, ny, z_at(p, 1.0, ny) + 0.075), Vector3(nw * 0.78, 0.10, 0.02), C_GOLD)
	# Lan can đuôi
	var tz := z_at(p, 1.0, rail1)
	var thw := half_breadth(p, 1.0, rail1)
	g.box(Vector3(0, rail1 + 0.06, tz + 0.02), Vector3(thw * 2.0 + 0.14, 0.12, 0.22), col.wale.lightened(0.12))
	g.box(Vector3(0, rail1 + 0.16, tz + 0.02), Vector3(thw * 1.2, 0.10, 0.16), C_GOLD)
	# Đỉnh đuôi uốn vòm (taffrail) viền vàng, hai trụ góc và hoa văn chạm.
	var arc_prev := Vector3.ZERO
	for k in 11:
		var u := k / 10.0 * 2.0 - 1.0
		var at := Vector3(u * thw * 0.98, rail1 + 0.12 + 0.42 * sc * (1.0 - u * u), tz + 0.03)
		if k > 0:
			g.cyl(arc_prev, at, 0.075 * sc, 0.075 * sc, C_GOLD, 6)
			g.quad(Vector3(arc_prev.x, rail1 + 0.1, arc_prev.z), Vector3(at.x, rail1 + 0.1, at.z), at, arc_prev, col.stern)
		arc_prev = at
	for u2: float in [-0.55, -0.25, 0.25, 0.55]:
		g.ring(Vector3(u2 * thw, rail1 + 0.24, tz + 0.09), Vector3.RIGHT, Vector3.UP, 0.11 * sc, 0.022 * sc, C_GOLD, 8)
	for sx: float in [1.0, -1.0]:
		var prev_c := Vector3.ZERO
		for k in 6:
			var y := lerpf(dy1 - 1.7, rail1, k / 5.0)
			var at := Vector3((half_breadth(p, 1.0, y) - 0.04) * sx, y, z_at(p, 1.0, y) + 0.05)
			if k > 0:
				g.cyl(prev_c, at, 0.09 * sc, 0.09 * sc, C_GOLD.darkened(0.15), 6)
			prev_c = at
	# Đèn đuôi tàu
	var lamps: Array = [0.0] if L < 30.0 else [0.0, thw * 0.75, -thw * 0.75]
	for lx: float in lamps:
		var base := Vector3(lx, rail1 + 0.1, tz + 0.12)
		var lp := base + Vector3(0, 0.75 if lx == 0.0 else 0.55, 0.28)
		g.cyl(base, lp + Vector3(0, -0.22, 0), 0.035, 0.03, C_IRON, 5)
		gl.box(lp, Vector3(0.26, 0.36, 0.26) * (1.15 if lx == 0.0 else 0.9), C_GLASS)
		g.box(lp + Vector3(0, 0.24, 0), Vector3(0.34, 0.07, 0.34), C_IRON)
		g.box(lp + Vector3(0, -0.22, 0), Vector3(0.30, 0.06, 0.30), C_IRON)
		g.cyl(lp + Vector3(0, 0.27, 0), lp + Vector3(0, 0.45, 0), 0.10, 0.01, C_IRON, 5)
	# Ban công hông (tàu lớn)
	if L >= 27.0:
		for sx: float in [1.0, -1.0]:
			var tq := 0.955
			var gy: float = deck_y(p, tq) - 0.85
			var gh := half_breadth(p, tq, gy)
			var gz := z_at(p, tq, gy)
			var gc := Vector3((gh + 0.40) * sx, gy, gz)
			g.box(gc, Vector3(0.62, 1.15, L * 0.062), col.stern)
			gl.box(gc + Vector3(0.32 * sx, 0.05, 0), Vector3(0.03, 0.62, L * 0.040), C_GLASS)
			g.box(gc + Vector3(0.33 * sx, 0.05, 0), Vector3(0.04, 0.66, 0.05), col.wale)
			g.box(gc + Vector3(0.03 * sx, 0.64, 0), Vector3(0.66, 0.12, L * 0.066), C_GOLD)
			g.box(gc + Vector3(-0.03 * sx, -0.68, 0), Vector3(0.52, 0.20, L * 0.050), col.wale)
	# Bánh lái đuôi
	var ky := keel_y(p, 1.0)
	var rw := clampf(L * 0.036, 0.7, 1.6)
	var rz := z_at(p, 1.0, 0.0)
	g.box(Vector3(0, (ky + 1.1) * 0.5, rz + 0.04 + rw * 0.5), Vector3(0.22, 1.1 - ky, rw), col.wale)
	g.cyl(Vector3(0, 1.0, rz + 0.12), Vector3(0, dy1 - 0.2, z_at(p, 1.0, dy1 - 0.2) + 0.1), 0.10, 0.10, col.wale, 6)
	for hy: float in [0.75, ky * 0.4]:
		g.box(Vector3(0, hy, rz + 0.04 + rw * 0.35), Vector3(0.27, 0.09, rw * 0.7), C_IRON)


# =====================================================================
# Boong
# =====================================================================

static func _stairs(cx: Dictionary, t_lo: float, t_hi: float, y_high: float, rising_aft: bool) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var L: float = p.L
	var length := (t_hi - t_lo) * L
	var rise := y_high - deck_y(p, (t_lo + t_hi) * 0.5)
	var n := maxi(3, int(ceil(rise / 0.21)))
	var d := length / n
	var tread: Color = (col.deck as Color).darkened(0.12)
	for i in n:
		var k := (i + 0.5) / n
		var tt := lerpf(t_lo, t_hi, k)
		var f := k if rising_aft else 1.0 - k
		var low := deck_y(p, tt)
		var top := lerpf(low, y_high, f)
		var z := ShipLayout.z_of(p, tt)
		var x_in := ShipLayout.stair_inner(p, tt)
		var x_out := half_breadth(p, tt, low) - 0.06
		if x_out - x_in < 0.3:
			continue
		for sx: float in [1.0, -1.0]:
			g.box(Vector3((x_in + x_out) * 0.5 * sx, (low + top) * 0.5 - 0.03, z), Vector3(x_out - x_in, top - low + 0.06, d + 0.01), col.mast)
			g.box(Vector3((x_in + x_out) * 0.5 * sx, top + 0.015, z), Vector3(x_out - x_in + 0.04, 0.04, d + 0.05), tread)
	# Tay vịn phía trong
	for sx: float in [1.0, -1.0]:
		var ta := t_lo if rising_aft else t_hi
		var tb := t_hi if rising_aft else t_lo
		var a := Vector3(ShipLayout.stair_inner(p, ta) * sx, deck_y(p, ta) + 0.9, ShipLayout.z_of(p, ta))
		var b := Vector3(ShipLayout.stair_inner(p, tb) * sx, y_high + 0.9, ShipLayout.z_of(p, tb))
		g.cyl(a, b, 0.045, 0.045, col.wale, 5)
		g.box(a + Vector3(0, -0.45, 0), Vector3(0.10, 0.9, 0.10), col.wale)
		_foot(cx, "tay_vin", 0, Vector3(a.x - 0.05, a.y - 0.9, a.z), Vector3(a.x + 0.05, maxf(a.y, b.y), b.z))


static func _balustrade(g: Geo, z: float, y: float, half_w: float, col: Color, gold: Color) -> void:
	var n := maxi(2, int(half_w * 2.0 / 0.42))
	for i in n + 1:
		var x := lerpf(-half_w, half_w, i / float(n))
		var newel := i == 0 or i == n
		g.box(Vector3(x, y + 0.43, z), Vector3(0.12 if newel else 0.06, 0.86 if newel else 0.80, 0.12 if newel else 0.06), col)
		if newel:
			g.box(Vector3(x, y + 0.92, z), Vector3(0.16, 0.10, 0.16), gold)
	g.box(Vector3(0, y + 0.84, z), Vector3(half_w * 2.0, 0.07, 0.11), col)
	g.box(Vector3(0, y + 0.10, z), Vector3(half_w * 2.0, 0.05, 0.08), col)


static func _barrel(g: Geo, base: Vector3, s := 1.0) -> void:
	var wood := Color(0.48, 0.33, 0.19)
	g.cyl(base, base + Vector3(0, 0.42 * s, 0), 0.27 * s, 0.33 * s, wood, 10)
	g.cyl(base + Vector3(0, 0.42 * s, 0), base + Vector3(0, 0.84 * s, 0), 0.33 * s, 0.27 * s, wood, 10, true)
	for hy: float in [0.12, 0.42, 0.72]:
		var rr := (0.345 if hy == 0.42 else 0.30) * s
		g.cyl(base + Vector3(0, (hy - 0.03) * s, 0), base + Vector3(0, (hy + 0.03) * s, 0), rr, rr, C_IRON, 10)


static func _coil(g: Geo, base: Vector3, r := 0.32) -> void:
	for k in 3:
		g.ring(base + Vector3(0, 0.04 + k * 0.07, 0), Vector3.RIGHT, Vector3.BACK, r - k * 0.03, 0.04, C_ROPE, 10)


## Cánh cửa gỗ có bản lề: nút xoay nm đặt ở bản lề (cục bộ tàu), cánh nằm về phía +x * ext khi đóng.
## Nút riêng để Ship xoay mở / đóng; mọi thứ khác của tàu vẫn gộp mesh.
## zc = mặt giữa cánh lệch khỏi trục bản lề theo z (cánh nằm hẳn một phía trục thì khi mở không ăn vào khung).
static func _door_leaf(cx: Dictionary, nm: String, hinge: Vector3, w: float, h: float, ext: float, wood: Color, zc := 0.0) -> void:
	var g := Geo.new()
	var mid := w * 0.5 * ext
	g.box(Vector3(mid, h * 0.5, zc), Vector3(w, h, 0.05), wood)
	var n := maxi(2, int(w / 0.16))
	for k in range(1, n):
		g.box(Vector3(w * k / float(n) * ext, h * 0.5, zc), Vector3(0.014, h - 0.04, 0.056), wood.darkened(0.35))
	for hy: float in [0.24, h - 0.24]:
		g.box(Vector3(mid, hy, zc), Vector3(w - 0.05, 0.10, 0.07), wood.darkened(0.15))
	var diag := Vector2(w - 0.1, h - 0.58)
	g.box(Vector3(mid, h * 0.5, zc), Vector3(diag.length(), 0.08, 0.066), wood.darkened(0.15), Basis(Vector3.BACK, atan2(diag.y, diag.x) * ext))
	for hy2: float in [0.30, h - 0.30]:
		g.box(Vector3(0.13 * ext, hy2, zc), Vector3(0.28, 0.05, 0.08), C_IRON)
	g.box(Vector3((w - 0.11) * ext, h * 0.47, zc), Vector3(0.05, 0.13, 0.13), C_BRASS)
	var pv := Node3D.new()
	pv.name = nm
	pv.position = hinge
	pv.set_meta("knob", Vector3((w - 0.11) * ext, h * 0.47, zc))      # tay nắm, cho động tác mở cửa
	pv.add_child(g.node("Leaf", _detail_mat()))
	(cx.root as Node3D).add_child(pv)


## Miệng hầm để mở: gờ chắn nước (coaming) gỗ dày quanh miệng, đầu lối xuống chỉ là ngưỡng thấp.
static func _hatch(cx: Dictionary, st: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var dir := signf(float(st.z_bot) - float(st.z_top))
	var zt: float = st.z_top
	var zbt: float = st.z_bot
	var za := minf(zt, zbt)
	var zb := maxf(zt, zbt)
	var x0: float = st.x0
	var x1: float = st.x1
	var xm := (x0 + x1) * 0.5
	var ct := 0.12                                   # bề dày gờ
	var yt := deck_y(p, ShipLayout.t_of(p, zt))
	var yl := minf(yt, deck_y(p, ShipLayout.t_of(p, zbt))) - 0.12
	var top := maxf(yt, deck_y(p, ShipLayout.t_of(p, zbt))) + ShipLayout.COAMING_H
	var wood: Color = col.wale
	# Gờ hai bên (chạy trùm qua hai góc) + gờ đầu cuối; đầu lối xuống chỉ là ngưỡng thấp.
	for x: float in [x0 - ct * 0.5, x1 + ct * 0.5]:
		g.box(Vector3(x, (yl + top) * 0.5, (za + zb) * 0.5), Vector3(ct, top - yl, zb - za + ct * 2.0), wood)
		g.box(Vector3(x + signf(x - xm) * 0.015, top - 0.06, (za + zb) * 0.5), Vector3(ct + 0.03, 0.05, zb - za + ct * 2.0 + 0.03), wood.darkened(0.25))
	g.box(Vector3(xm, (yl + top) * 0.5, zbt + dir * ct * 0.5), Vector3(x1 - x0, top - yl, ct), wood)
	g.box(Vector3(xm, top - 0.06, zbt + dir * (ct * 0.5 + 0.015)), Vector3(x1 - x0, 0.05, ct + 0.03), wood.darkened(0.25))
	g.box(Vector3(xm, (yl + yt + 0.08) * 0.5, zt - dir * ct * 0.5), Vector3(x1 - x0, yt + 0.08 - yl, ct), wood.darkened(0.1))
	# Nhìn từ xa khoang dưới bị giấu: một tấm tối lót đáy miệng hầm để không thấy xuyên ra biển (Ship bật / tắt).
	var dark := Geo.new()
	dark.box(Vector3(xm, yl - 0.02, (za + zb) * 0.5), Vector3(x1 - x0, 0.02, zb - za), C_DARK)
	var pit := dark.node("HatchDark", _detail_mat())
	pit.visible = false
	(cx.root as Node3D).add_child(pit)
	for x4: float in [x0 - ct, x1]:
		_foot(cx, "go_ham_ben", 0, Vector3(x4, yl, za - ct), Vector3(x4 + ct, top, zb + ct))
	_foot(cx, "go_ham_cuoi", 0, Vector3(x0, yl, zbt), Vector3(x1, top, zbt + dir * ct))
	_foot(cx, "mieng_ham", 0, Vector3(x0, yl, zt + dir * 0.3), Vector3(x1, top, zbt))
	# Người không đi xuyên gờ: vật cản tròn (Ship giữ cách tâm r - 0.25 + 0.3 = 0,4 m) đặt lùi vào trong miệng hầm
	# 15 cm, nên chân người dừng cách mặt ngoài gờ (cao tới ngang gối) ~0,13 m mà lối đi giữa gờ và cột buồm
	# không bị bóp hẹp; đầu lối xuống để trống.
	var obst: Array = cx.out.obstacles_deck
	var zz := zt + dir * 0.45
	while (zz - zt) * dir <= absf(zbt - zt) + 0.01:
		for x2: float in [x0 + 0.15, x1 - 0.15]:
			obst.append({"x": x2, "z": zz, "r": 0.3})
		zz += dir * 0.3
	for x3: float in [x0 + 0.15, xm, x1 - 0.15]:
		obst.append({"x": x3, "z": zbt - dir * 0.15, "r": 0.3})


static func _build_deck(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.det
	var gl: Geo = cx.glass
	var kit: Kit = cx.kit
	var L: float = p.L
	var B: float = p.B
	var sc: float = cx.sc
	var qs: float = p.qs
	var obst: Array = cx.out.obstacles_deck

	# Ván mép sẫm chạy quanh chân lan can (waterway) cho mặt boong có khung.
	_rail(g, p, func(t: float) -> float: return deck_y(p, t) + 0.015, -0.04, 0.34, 0.012, (col.deck as Color).darkened(0.45), 0.03, 0.999)
	# --- Lầu lái: cầu thang, vách có cửa, lan can ---
	var sl := ShipLayout.stair_len(p) / L
	var y_q := deck_y(p, qs + 0.001)
	_stairs(cx, qs - sl, qs, y_q, true)
	var zq := ShipLayout.z_of(p, qs)
	var low_q := deck_y(p, qs - 0.01)
	var inner := ShipLayout.stair_inner(p, qs)
	var qh := y_q - low_q
	var cab := ShipLayout.cabin(p)
	if cab.is_empty():
		# Lầu lái thấp: vách liền, cửa chỉ là hình vẽ.
		g.box(Vector3(0, (low_q + y_q) * 0.5, zq - 0.035), Vector3(inner * 2.0, qh, 0.07), col.stern)
		var door_h := minf(1.75, qh - 0.10)
		g.box(Vector3(0, low_q + door_h * 0.5, zq - 0.08), Vector3(0.92, door_h, 0.05), C_DARK.lightened(0.08))
		g.box(Vector3(0, low_q + door_h * 0.5, zq - 0.10), Vector3(0.06, door_h, 0.03), col.wale)
		g.box(Vector3(0.30, low_q + door_h * 0.5, zq - 0.115), Vector3(0.06, 0.06, 0.05), C_BRASS)
	else:
		# Vách có khung cửa thật vào khoang thuyền trưởng; cánh cửa là nút riêng (bản lề bên trái, mở vào trong).
		# Cánh nằm hẳn phía ngoài trục bản lề, lọt trong lòng khung (mép trong khung đúng ±dw): đóng không trùng vách,
		# mở vào trong không ăn vào khung / vách trong.
		var dw: float = cab.door
		var top: float = cab.top
		for sx: float in [1.0, -1.0]:
			var w := inner - dw
			g.box(Vector3((dw + w * 0.5) * sx, (low_q + y_q) * 0.5, zq - 0.035), Vector3(w, qh, 0.07), col.stern)
			g.box(Vector3((dw + 0.05) * sx, (low_q + top) * 0.5, zq - 0.06), Vector3(0.10, top - low_q, 0.14), col.wale)
		g.box(Vector3(0, (top + y_q) * 0.5, zq - 0.035), Vector3(dw * 2.0, y_q - top, 0.07), col.stern)
		g.box(Vector3(0, top + 0.05, zq - 0.06), Vector3(dw * 2.0 + 0.2, 0.10, 0.14), col.wale)
		g.box(Vector3(0, low_q + 0.02, zq - 0.035), Vector3(dw * 2.0, 0.04, 0.16), col.wale.darkened(0.2))
		_door_leaf(cx, "CabinDoor", Vector3(-dw + 0.01, low_q + 0.045, zq - 0.01), dw * 2.0 - 0.02, top - low_q - 0.065, 1.0, col.stern.lightened(0.05), -0.045)
		cx.out.door_defs["cabin"] = [["CabinDoor", -1.0]]
	g.box(Vector3(0, y_q - 0.04, zq - 0.06), Vector3(inner * 2.0 + 0.1, 0.10, 0.14), C_GOLD)
	if qh >= 1.4:
		for sx: float in [1.0, -1.0]:
			gl.box(Vector3(inner * 0.62 * sx, low_q + qh * 0.62, zq - 0.08), Vector3(0.5, 0.45, 0.04), C_GLASS)
			g.box(Vector3(inner * 0.62 * sx, low_q + qh * 0.62, zq - 0.10), Vector3(0.04, 0.45, 0.03), col.wale)
	_balustrade(g, zq + 0.10, y_q, inner, col.wale.lightened(0.15), C_GOLD)
	_foot(cx, "lan_can_lai", 0, Vector3(-inner, y_q, zq + 0.04), Vector3(inner, y_q + 0.9, zq + 0.16))

	# --- Boong mũi ---
	var fe: float = p.fe
	if fe > 0.0:
		var fl := ShipLayout.fore_stair_len(p) / L
		var y_f := deck_y(p, fe - 0.001)
		_stairs(cx, fe, fe + fl, y_f, false)
		var zf := ShipLayout.z_of(p, fe)
		var low_f := deck_y(p, fe + 0.01)
		var inner_f := ShipLayout.stair_inner(p, fe)
		g.box(Vector3(0, (low_f + y_f) * 0.5, zf + 0.035), Vector3(inner_f * 2.0, y_f - low_f, 0.07), col.stern)
		_balustrade(g, zf - 0.10, y_f, inner_f, col.wale.lightened(0.15), C_GOLD)
		_foot(cx, "lan_can_mui", 0, Vector3(-inner_f, y_f, zf - 0.16), Vector3(inner_f, y_f + 0.9, zf - 0.04))
		# Chuông tàu trên lan can boong mũi
		g.box(Vector3(0, y_f + 1.25, zf - 0.10), Vector3(0.5, 0.07, 0.12), col.wale)
		for sx: float in [1.0, -1.0]:
			g.box(Vector3(0.22 * sx, y_f + 1.05, zf - 0.10), Vector3(0.06, 0.4, 0.06), col.wale)
		g.cyl(Vector3(0, y_f + 0.98, zf - 0.10), Vector3(0, y_f + 1.2, zf - 0.10), 0.13, 0.06, C_BRASS, 8, true)

	# --- Miệng cầu thang xuống tầng dưới: gờ chắn nước, để mở ---
	_hatch(cx, ShipLayout.stairs(p)[0])

	# --- Bánh lái + la bàn ---
	var hy := deck_y(p, 0.86)
	var hz: float = ShipLayout.z_of(p, 0.84)
	var wc := Vector3(0, hy + 0.98, hz)
	for sx: float in [1.0, -1.0]:
		g.box(Vector3(0.0, hy + 0.5, hz + 0.16 * sx), Vector3(0.14, 1.0, 0.07), col.wale)
	g.cyl(wc + Vector3(0, 0, -0.2), wc + Vector3(0, 0, 0.2), 0.11, 0.11, col.mast, 8, true)
	# Bánh xe là nút riêng để quay theo bánh lái (Ship._update_wheel); tâm nút = tâm bánh.
	var wg := Geo.new()
	var wr := HelmPose.WHEEL_R
	wg.ring(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, wr, 0.035, col.mast, 14)
	wg.ring(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, wr * 0.35, 0.03, C_BRASS, 8)
	for i in 8:
		var a := TAU * i / 8.0
		var dir := Vector3(cos(a), sin(a), 0)
		# Nan trên cùng bọc đồng để thấy bánh đang quay.
		wg.cyl(Vector3.ZERO, dir * (wr + 0.16), 0.025, 0.02, C_BRASS if i == 2 else col.mast, 4)
	wg.cyl(Vector3(0, 0, -0.07), Vector3(0, 0, 0.05), 0.07, 0.07, C_BRASS, 8, true)
	var wheel := wg.node("Wheel", _detail_mat())
	wheel.position = wc + Vector3(0, 0, 0.26)
	(cx.root as Node3D).add_child(wheel)
	cx.out["helm"] = Vector3(0.0, hy, hz + 0.9)
	cx.out["wheel_pos"] = wc
	var bx := minf(0.85, half_breadth(p, 0.82, hy) * 0.4)
	var bc := Vector3(bx, hy, hz - 0.35)
	g.box(bc + Vector3(0, 0.45, 0), Vector3(0.42, 0.9, 0.42), col.wale.lightened(0.1))
	g.box(bc + Vector3(0, 0.93, 0), Vector3(0.48, 0.06, 0.48), C_BRASS)
	gl.box(bc + Vector3(0, 0.80, 0.215), Vector3(0.22, 0.14, 0.02), C_GLASS)
	g.cyl(bc + Vector3(0, 0.96, 0), bc + Vector3(0, 1.06, 0), 0.13, 0.04, C_BRASS, 8, true)
	obst.append({"x": 0.0, "z": hz, "r": 0.45})
	obst.append({"x": bx, "z": hz - 0.35, "r": 0.4})
	_foot(cx, "banh_lai", 0, Vector3(-wr, hy, hz - 0.2), Vector3(wr, hy + 1.6, hz + 0.33))
	_foot(cx, "la_ban", 0, bc + Vector3(-0.24, 0, -0.24), bc + Vector3(0.24, 1.06, 0.24))

	# --- Tời neo sau cột chính ---
	var masts: Array = cx.masts
	if L >= 21.0:
		var mm: Dictionary = masts[mini(1, masts.size() - 1)]
		var cz: float = float(mm.z) - float(mm.r) - 1.25
		var cy := deck_y(p, ShipLayout.t_of(p, cz))
		var cb := Vector3(0, cy, cz)
		g.cyl(cb, cb + Vector3(0, 0.10, 0), 0.50 * sc, 0.46 * sc, col.wale, 10, true)
		g.cyl(cb + Vector3(0, 0.10, 0), cb + Vector3(0, 0.78, 0), 0.30 * sc, 0.22 * sc, col.mast, 10)
		g.cyl(cb + Vector3(0, 0.78, 0), cb + Vector3(0, 1.0, 0), 0.40 * sc, 0.40 * sc, col.wale, 10, true)
		for i in 6:
			var a2 := TAU * i / 6.0
			var dd := Vector3(cos(a2), 0, sin(a2))
			g.box(cb + Vector3(0, 0.89, 0) + dd * 0.40 * sc, Vector3(0.09, 0.09, 0.09), C_DARK)
			g.box(cb + Vector3(0, 0.45, 0) + dd * 0.29 * sc, Vector3(0.05, 0.6, 0.05), col.wale, Basis(Vector3.UP, -a2))
		obst.append({"x": 0.0, "z": cz, "r": 0.5 * sc + 0.15})
		_foot(cx, "toi_neo", 0, cb + Vector3(-0.46 * sc, 0, -0.46 * sc), cb + Vector3(0.46 * sc, 1.0, 0.46 * sc))

	# --- Giá buộc dây quanh chân cột (tàu lớn) ---
	if L >= 27.0:
		for m: Dictionary in masts:
			var mz: float = m.z
			var my := deck_y(p, ShipLayout.t_of(p, mz))
			var rr: float = float(m.r) + 0.55
			for sx: float in [1.0, -1.0]:
				g.box(Vector3(rr * sx, my + 0.42, mz - rr), Vector3(0.09, 0.84, 0.09), col.wale)
				g.box(Vector3(rr * sx, my + 0.80, mz - rr * 0.5), Vector3(0.08, 0.07, rr), col.wale)
			g.box(Vector3(0, my + 0.80, mz - rr), Vector3(rr * 2.0 + 0.1, 0.08, 0.10), col.wale)
			_foot(cx, "gia_day_sau", 0, Vector3(-rr - 0.05, my, mz - rr - 0.05), Vector3(rr + 0.05, my + 1.0, mz - rr + 0.05))
			for sx4: float in [1.0, -1.0]:
				_foot(cx, "gia_day_ben", 0, Vector3((rr - 0.05) * sx4, my, mz - rr), Vector3((rr + 0.05) * sx4, my + 0.84, mz - rr * 0.5))
			for k in 5:
				g.box(Vector3(lerpf(-rr * 0.8, rr * 0.8, k / 4.0), my + 0.90, mz - rr), Vector3(0.035, 0.22, 0.035), col.mast)

	# --- Đạo cụ Kenney: thùng, hòm, cuộn dây ---
	var tb := 0.955
	var yb := deck_y(p, tb)
	var hb_b := half_breadth(p, tb, yb)
	kit.put("barrel", Vector3((hb_b - 0.7) , yb, ShipLayout.z_of(p, tb)), 0.3, 0.62)
	kit.put("crate", Vector3(-(hb_b - 0.75), yb, ShipLayout.z_of(p, tb)), 0.2, 0.62)
	_coil(g, Vector3(-(hb_b - 0.8), yb, ShipLayout.z_of(p, tb - 0.045)))
	_foot(cx, "cuon_day_duoi", 0, Vector3(-(hb_b - 0.8) - 0.34, yb, ShipLayout.z_of(p, tb - 0.045) - 0.34), Vector3(-(hb_b - 0.8) + 0.34, yb + 0.22, ShipLayout.z_of(p, tb - 0.045) + 0.34))
	obst.append({"x": hb_b - 0.7, "z": ShipLayout.z_of(p, tb), "r": 0.5})
	obst.append({"x": -(hb_b - 0.75), "z": ShipLayout.z_of(p, tb), "r": 0.5})
	var tf := 0.105 if fe > 0.0 else 0.17
	var yf2 := deck_y(p, tf)
	var hb_f := half_breadth(p, tf, yf2)
	if hb_f > 1.3:
		kit.put("barrel", Vector3(hb_f - 0.75, yf2, ShipLayout.z_of(p, tf)), 1.1, 0.58)
		kit.put("crate-bottles", Vector3(-(hb_f - 0.8), yf2, ShipLayout.z_of(p, tf)), -0.4, 0.55)
		obst.append({"x": hb_f - 0.75, "z": ShipLayout.z_of(p, tf), "r": 0.5})
		obst.append({"x": -(hb_f - 0.8), "z": ShipLayout.z_of(p, tf), "r": 0.5})
	var cz2: float = (ShipLayout.bowsprit(p).out as Vector3).z + 0.9
	var cy2 := ShipLayout.floor_y(p, 0.0, cz2)
	_coil(g, Vector3(0.0, cy2, cz2), 0.36)
	_foot(cx, "cuon_day_mui", 0, Vector3(-0.38, cy2, cz2 - 0.38), Vector3(0.38, cy2 + 0.22, cz2 + 0.38))


## Chỗ đặt xuồng trên boong chính (tim xuồng: x, z), đo theo bố trí từng tàu: lọt giữa cột buồm, miệng hầm,
## bệ pháo, tời và cầu thang lầu lái, chừa lối đi hai bên. Số chiếc và cỡ theo Game.boats.
const BOAT_SPOTS := {
	"en_bien": [Vector2(-0.62, -2.5)], "hai_yen": [Vector2(-0.7, -2.7)], "song_bac": [Vector2(-0.8, -3.6)],
	"manh_ho": [Vector2(0.0, 3.3)], "bao_tap": [Vector2(0.0, 3.6)], "than_phong": [Vector2(0.0, 4.2)],
	"hoang_long": [Vector2(-1.45, 5.0), Vector2(1.45, 5.0)], "long_vuong": [Vector2(-1.7, 6.0), Vector2(1.7, 6.0)],
}


## Xuồng nằm trên giá giữa boong (cùng thân gỗ với xuồng săn, whaleboat.gd). Nút "DeckBoat<i>" để ẩn khi
## xuồng đã hạ xuống nước; giá gỗ thì ở lại.
static func _build_boats(cx: Dictionary) -> void:
	var b := Game.boats(cx.spec)
	var spots: Array = BOAT_SPOTS.get(str((cx.spec as Dictionary).get("id", "")), [])
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var sc: Vector3 = b.scale
	for i in mini(int(b.count), spots.size()):
		var at: Vector2 = spots[i]
		var half_len := 4.05 * sc.z
		var y_lo := INF
		var y_hi := -INF
		for k in 9:
			var y := deck_y(p, ShipLayout.t_of(p, at.y + lerpf(-half_len, half_len, k / 8.0)))
			y_lo = minf(y_lo, y)
			y_hi = maxf(y_hi, y)
		var keel := y_hi + 0.10
		var wb := MeshInstance3D.new()
		wb.name = "DeckBoat%d" % i
		wb.mesh = Whaleboat.mesh(true)
		wb.transform = Transform3D(Basis.from_scale(sc), Vector3(at.x, keel + 0.34 * sc.y, at.y))
		wb.visibility_range_end = 450.0
		(cx.root as Node3D).add_child(wb)
		# Giá đỡ: hai đà ngang dưới sống và hai nêm chèn mỗi đà.
		for dz: float in [-1.9 * sc.z, 1.9 * sc.z]:
			var z := at.y + dz
			var fy := deck_y(p, ShipLayout.t_of(p, z))
			g.box(Vector3(at.x, (fy + keel) * 0.5, z), Vector3(1.5 * sc.x, keel - fy, 0.18), col.wale)
			for sx: float in [-1.0, 1.0]:
				g.box(Vector3(at.x + 0.62 * sc.x * sx, keel + 0.09 * sc.y, z), Vector3(0.22 * sc.x, 0.30 * sc.y, 0.16), col.wale.darkened(0.15))
		# Vật cản theo dáng xuồng: khúc giữa đủ bề ngang, hai đầu thon.
		var top := keel + 1.55 * sc.y
		var mid := 2.4 * sc.z
		for part: Array in [["xuong%d" % i, -mid, mid, 1.22], ["xuong%d_mui" % i, -half_len, -mid, 0.9],
				["xuong%d_lai" % i, mid, half_len, 0.9]]:
			var hw: float = float(part[3]) * sc.x
			_foot(cx, str(part[0]), 0, Vector3(at.x - hw, y_lo, at.y + float(part[1])), Vector3(at.x + hw, top, at.y + float(part[2])))


## Ghi chỗ một vật đặc đứng trên sàn: hộp [lo, hi] cục bộ tàu, l = tầng (0 boong chính). Dùng để không đặt đồ
## xuyên nhau, không cho người / xác chết nằm lấn vào (scripts/lay_body.gd, scripts/noclip_test.gd).
static func _foot(cx: Dictionary, nm: String, l: int, lo: Vector3, hi: Vector3) -> void:
	cx.out.footprints.append({"n": nm, "l": l, "lo": lo.min(hi), "hi": lo.max(hi)})


# =====================================================================
# Pháo
# =====================================================================

## Hai khẩu pháo đuôi trên boong sau (tàu từ cỡ ShipLayout.STERN_L, tàu người chơi): bệ bốn bánh, nòng thò
## qua lỗ pháo trên vách đuôi.
static func _build_stern_guns(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var muzzles := ShipLayout.stern_guns(p)
	cx.out["stern_muzzles"] = muzzles
	if muzzles.is_empty():
		return
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var wood: Color = (col.mast as Color).darkened(0.15)
	var yd := deck_y(p, 0.96)
	for k in muzzles.size():
		var m: Vector3 = muzzles[k]
		var x := m.x
		var y := m.y
		var hz := m.z - 0.75
		var bed := yd + 0.24
		g.box(Vector3(x, bed, hz - 0.95), Vector3(0.54, 0.12, 1.05), wood)
		for sx: float in [1.0, -1.0]:
			var ch := y - bed - 0.12
			g.box(Vector3(x + 0.23 * sx, bed + ch * 0.5, hz - 1.05), Vector3(0.09, ch, 0.85), wood)
			for wz: float in [0.55, 1.30]:
				g.cyl(Vector3(x + 0.27 * sx, yd + 0.17, hz - wz), Vector3(x + 0.37 * sx, yd + 0.17, hz - wz), 0.17, 0.17, wood.darkened(0.3), 8, true)
		g.cyl(Vector3(x, y, hz - 1.35), Vector3(x, y, m.z - 0.2), 0.175, 0.115, C_IRON, 8, true, true)
		g.cyl(Vector3(x, y, m.z - 0.3), Vector3(x, y, m.z - 0.15), 0.15, 0.14, C_IRON, 8, true)
		g.cyl(Vector3(x, y, hz - 1.25), Vector3(x, y, hz - 1.15), 0.195, 0.195, C_IRON, 8)
		g.cyl(Vector3(x, y, hz - 1.48), Vector3(x, y, hz - 1.35), 0.06, 0.12, C_IRON, 6, true)
		# Lỗ pháo trên vách đuôi (mặt ngoài).
		g.box(Vector3(x, y, hz + 0.02), Vector3(0.62, 0.52, 0.03), C_DARK)
		for e: float in [1.0, -1.0]:
			g.box(Vector3(x + 0.34 * e, y, hz + 0.04), Vector3(0.06, 0.60, 0.05), col.wale)
			g.box(Vector3(x, y + 0.29 * e, hz + 0.04), Vector3(0.74, 0.06, 0.05), col.wale)
		g.box(Vector3(x, y + 0.02, hz - 0.05), Vector3(0.66, 0.56, 0.03), C_DARK)
		_foot(cx, "phao_duoi%d" % k, 0, Vector3(x - 0.37, yd, hz - 1.5), Vector3(x + 0.37, y + 0.2, hz))


## Một khẩu pháo trên bệ gỗ bốn bánh, nòng thò ra lỗ pháo. out_g != null: đoạn nòng từ vách lót trở ra
## vẽ vào out_g (mesh ngoài thân, luôn hiện) để nhìn từ xa lỗ pháo tầng dưới vẫn có nòng.
static func _deck_gun(g: Geo, hx: float, y_deck: float, y: float, z: float, sx: float, wood: Color, out_g: Geo = null, barrels: Variant = null) -> void:
	var bed := y_deck + 0.24
	g.box(Vector3((hx - 0.95) * sx, bed, z), Vector3(1.05, 0.12, 0.54), wood)
	for sz: float in [1.0, -1.0]:
		g.box(Vector3((hx - 1.05) * sx, bed + 0.17, z + 0.23 * sz), Vector3(0.85, 0.24, 0.09), wood)
		g.box(Vector3((hx - 0.75) * sx, bed + 0.33, z + 0.23 * sz), Vector3(0.40, 0.14, 0.09), wood)
		for wx: float in [0.55, 1.30]:
			g.cyl(Vector3((hx - wx) * sx, y_deck + 0.15, z + 0.27 * sz), Vector3((hx - wx) * sx, y_deck + 0.15, z + 0.37 * sz), 0.15, 0.15, wood.darkened(0.3), 8, true)
	if barrels != null:
		# Nòng vẽ riêng (MultiMesh "Barrels" của tàu) để khẩu bị bắn hỏng thì nòng bật khỏi bệ được (scripts/ship_damage.gd).
		(barrels as Array).append(Transform3D(Basis.IDENTITY if sx > 0.0 else Basis(Vector3.UP, PI), Vector3(hx * sx, y, z)))
		return
	var a := Vector3((hx - 1.35) * sx, y, z)
	var b := Vector3((hx + 0.55) * sx, y, z)
	var og: Geo = g if out_g == null else out_g
	if out_g == null:
		g.cyl(a, b, 0.175, 0.115, C_IRON, 8, true, true)
	else:
		var cut := Vector3((hx - 0.2) * sx, y, z)
		var rc := lerpf(0.175, 0.115, 1.15 / 1.9)
		g.cyl(a, cut, 0.175, rc, C_IRON, 8, true, true)
		out_g.cyl(cut, b, rc, 0.115, C_IRON, 8, true, true)
	og.cyl(Vector3((hx + 0.45) * sx, y, z), Vector3((hx + 0.60) * sx, y, z), 0.15, 0.14, C_IRON, 8, true)
	g.cyl(Vector3((hx - 1.25) * sx, y, z), Vector3((hx - 1.15) * sx, y, z), 0.195, 0.195, C_IRON, 8)
	g.cyl(Vector3((hx - 0.55) * sx, y, z), Vector3((hx - 0.47) * sx, y, z), 0.165, 0.165, C_IRON, 8)
	g.cyl(Vector3((hx - 1.48) * sx, y, z), a, 0.06, 0.12, C_IRON, 6, true)


## Đồ lề quanh một khẩu pháo tầng dưới: lỗ pháo nhìn từ trong (khung gỗ + ánh trời), dây hãm giật,
## giá đạn, xô thuốc, gậy thông nòng treo vách. Tất cả gộp vào mesh khoang (không đổ bóng).
static func _gun_gear(cx: Dictionary, lv: int, hx: float, floor_y: float, y: float, z: float, sx: float) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.hold_det
	var gl: Geo = cx.hold_glass
	var kit: Kit = cx.hold_kit
	var wood: Color = (cx.col.mast as Color).darkened(0.15)
	var t := ShipLayout.t_of(p, z)
	var lx := _lining_x(p, t, y)
	# Lỗ pháo từ phía trong: ô sáng (biển / trời) sau nòng, khung gỗ dày, bậu cửa.
	gl.box(Vector3((lx - 0.01) * sx, y + 0.02, z), Vector3(0.02, 0.56, 0.62), Color(0.42, 0.55, 0.62))
	for dz: float in [0.36, -0.36]:
		g.box(Vector3((lx - 0.05) * sx, y + 0.02, z + dz), Vector3(0.12, 0.74, 0.11), C_INNER.darkened(0.35))
	for dy: float in [0.33, -0.31]:
		g.box(Vector3((lx - 0.05) * sx, y + dy, z), Vector3(0.12, 0.10, 0.84), C_INNER.darkened(0.35))
	# Dây hãm giật: hai sợi từ vòng sắt trên vách tới bệ pháo.
	for sz: float in [1.0, -1.0]:
		var ring := Vector3((lx - 0.04) * sx, y - 0.05, z + 0.55 * sz)
		g.box(ring, Vector3(0.05, 0.08, 0.08), C_IRON)
		g.cyl(ring, Vector3((hx - 1.2) * sx, floor_y + 0.45, z + 0.28 * sz), 0.025, 0.025, C_ROPE, 4)
	# Giá đạn (ba quả) phía trước, xô thuốc phía sau.
	var rx := (lx - 0.42) * sx
	var rz := z + 0.78
	g.box(Vector3(rx, floor_y + 0.06, rz), Vector3(0.24, 0.12, 0.62), wood)
	for k in 3:
		kit.put("cannon-ball", Vector3(rx, floor_y + 0.2, rz + (k - 1) * 0.2), 0.0, 0.3)   # nằm trên mặt giá, không lún vào gỗ
	var bp := Vector3((lx - 0.40) * sx, floor_y, z - 0.68)
	g.cyl(bp, bp + Vector3(0, 0.30, 0), 0.13, 0.15, Color(0.30, 0.20, 0.12), 8, true)
	g.cyl(bp + Vector3(0, 0.08, 0), bp + Vector3(0, 0.11, 0), 0.142, 0.142, C_IRON, 8)
	g.cyl(bp + Vector3(0, 0.24, 0), bp + Vector3(0, 0.27, 0), 0.152, 0.152, C_IRON, 8)
	_obst(cx, lv, rx, rz, 0.2)
	_obst(cx, lv, bp.x, bp.z, 0.18)
	_foot(cx, "gia_dan", lv, Vector3(rx - 0.12, floor_y, rz - 0.31), Vector3(rx + 0.12, floor_y + 0.12, rz + 0.31))
	_foot(cx, "xo_thuoc", lv, bp + Vector3(-0.15, 0, -0.15), bp + Vector3(0.15, 0.3, 0.15))
	# Gậy thông nòng và cây nhồi đạn gác trên hai móc vách, phía trên khẩu pháo.
	var ry := y + 0.75
	var rl := _lining_x(p, t, ry) - 0.08
	for k2 in 2:
		var yy := ry + k2 * 0.16
		var xa := Vector3(rl * sx, yy, z - 1.0)
		var xb := Vector3(rl * sx, yy, z + 1.0)
		g.cyl(xa, xb, 0.022, 0.022, wood.lightened(0.1), 5)
		g.cyl(xb, xb + Vector3(0, 0, 0.16), 0.07, 0.07, C_ROPE.darkened(0.3) if k2 == 0 else wood.darkened(0.2), 6, true)
	for hz: float in [-0.6, 0.6]:
		g.box(Vector3((rl + 0.03) * sx, ry + 0.06, z + hz), Vector3(0.10, 0.26, 0.05), C_IRON)


static func _port(cx: Dictionary, hx: float, y: float, z: float, sx: float, upper: bool) -> void:
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var h := 0.50 if upper else 0.64
	g.box(Vector3((hx + 0.012) * sx, y, z), Vector3(0.03, h, 0.66), C_DARK)
	for dz: float in [0.35, -0.35]:
		g.box(Vector3((hx + 0.03) * sx, y, z + dz), Vector3(0.05, h + 0.08, 0.05), col.wale)
	g.box(Vector3((hx + 0.03) * sx, y - h * 0.5 - 0.02, z), Vector3(0.05, 0.05, 0.75), col.wale)
	if not upper:
		return      # nắp tầng dưới đóng / mở được: MultiMesh "Lids" (_build_low_guns)
	# Nắp lỗ pháo mở hất lên
	var ang := 0.85
	var hinge := Vector3((hx + 0.04) * sx, y + h * 0.5 + 0.03, z)
	var dx := Vector3(cos(ang) * sx, sin(ang), 0)
	var dyv := Vector3(-sin(ang) * sx, cos(ang), 0)
	var bs := Basis(dx, dyv, Vector3(0, 0, 1))
	g.box(hinge + dx * (h * 0.5), Vector3(h, 0.05, 0.64), col.hull_b if not upper else col.stripe, bs)
	g.box(hinge + dx * (h * 0.5) - dyv * 0.03, Vector3(h * 0.9, 0.02, 0.56), Color(0.45, 0.09, 0.07), bs)


static func _build_guns(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var spec: Dictionary = cx.spec
	var out: Dictionary = cx.out
	var g: Geo = cx.det
	var L: float = p.L
	var n: int = spec["guns"]
	var upper: int = n if n <= 8 else int(ceil(n * 0.5))
	var lower: int = n - upper
	var t0 := 0.27
	var t1: float = minf(p.qs - 0.05, p.qs - (ShipLayout.stair_len(p) + 0.6) / L)
	# Tránh chỗ lên xuống tàu và chân dây chằng.
	var avoid: Array = [ShipLayout.z_of(p, 0.55)]
	for m: Dictionary in cx.masts:
		avoid.append(float(m.z) + 1.5)
	var wood: Color = (col.mast as Color).darkened(0.15)
	var barrels: Array = []
	out["barrels_l"] = []
	out["barrels_r"] = []
	var zs: Array = []
	for i in upper:
		var t: float = lerpf(t0, t1, (i + 0.5) / float(upper))
		var z: float = ShipLayout.z_of(p, t)
		for az: float in avoid:
			if absf(z - az) < 0.85:
				z = az + (0.85 if z >= az else -0.85)
		# Tàu nhỏ: bệ pháo (dài 1,54 m vào trong) không được lấn vào gờ miệng hầm.
		var s0: Dictionary = ShipLayout.stairs(p)[0]
		var za := minf(s0.z_top, s0.z_bot) - 0.52
		var zb := maxf(s0.z_top, s0.z_bot) + 0.52
		var hx0 := half_breadth(p, ShipLayout.t_of(p, z), deck_y(p, ShipLayout.t_of(p, z)) + 0.5)
		if float(s0.x1) + 0.12 > hx0 - 1.6 and float(s0.x0) - 0.12 < hx0 and z > za and z < zb:
			# Phía sau không còn chỗ cho người lách vào chân thang lầu lái thì dời khẩu pháo lên trước miệng hầm.
			var foot_z := ShipLayout.z_of(p, float(p.qs)) - ShipLayout.stair_len(p)
			z = za if z - za < zb - z or zb > foot_z - 0.95 else zb
		zs.append(z)
	for i in range(zs.size() - 2, -1, -1):
		zs[i] = minf(float(zs[i]), float(zs[i + 1]) - 0.85)     # hai bệ pháo không chồng lên nhau
	for i in upper:
		var z: float = zs[i]
		var t: float = ShipLayout.t_of(p, z)
		var yd := deck_y(p, t)
		var y: float = yd + 0.5
		var hx: float = half_breadth(p, t, y)
		for sx: float in [-1.0, 1.0]:
			(out["barrels_l" if sx < 0.0 else "barrels_r"] as Array).append(barrels.size())
			_deck_gun(g, hx, yd, y, z, sx, wood, null, barrels)
			_foot(cx, "phao%d%s" % [i, "l" if sx < 0.0 else "r"], 0, Vector3((hx - 1.54) * sx, yd, z - 0.37), Vector3(hx * sx, y + 0.2, z + 0.37))
			_port(cx, hx, y, z, sx, true)
			var mz := Vector3((hx + 0.75) * sx, y, z)
			if sx < 0.0:
				out.muzzles_l.append(mz)
			else:
				out.muzzles_r.append(mz)
		cx.out.obstacles_deck.append({"x": hx - 0.9, "z": z, "r": 0.55})
		cx.out.obstacles_deck.append({"x": -(hx - 0.9), "z": z, "r": 0.55})
	var hg: Geo = cx.hold_det
	var levels := _gun_levels(cx)
	var left := lower
	var low: Array = []
	for li in levels.size():
		var gl: int = levels[li]
		var count := ceili(left / float(levels.size() - li))
		left -= count
		var floor_y: float = ShipLayout.level_y(p, gl)
		var z0 := ShipLayout.z_of(p, 0.26)
		var z1 := ShipLayout.z_of(p, 0.80)
		for r: Dictionary in ShipLayout.rooms(p):
			if int(r.level) == gl and str(r.kind) == "phao":
				z0 = maxf(z0, float(r.z0) + 1.2)
				z1 = minf(z1, float(r.z1) - 1.2)
		for i in count:
			var z: float = lerpf(z0, z1, (i + 0.5) / float(count))
			var t: float = ShipLayout.t_of(p, z)
			var y: float = floor_y + 0.55
			var hx: float = half_breadth(p, t, y)
			for sx: float in [-1.0, 1.0]:
				var sd := 0 if sx < 0.0 else 1
				var lid_x := maxf(half_breadth(p, t, y + 0.34), half_breadth(p, t, y)) + 0.035
				low.append({"side": sd, "i": (out.muzzles_l if sd == 0 else out.muzzles_r).size(), "barrel": barrels.size(),
					"cart": Vector3(hx * sx, floor_y, z), "hinge": Vector3(lid_x * sx, y + 0.35, z)})
				(out["barrels_l" if sx < 0.0 else "barrels_r"] as Array).append(barrels.size())
				barrels.append(Transform3D(Basis.IDENTITY if sx > 0.0 else Basis(Vector3.UP, PI), Vector3(hx * sx, y, z)))
				_foot(cx, "phao%d_%d%s" % [gl, i, "l" if sx < 0.0 else "r"], gl, Vector3((hx - 1.54) * sx, floor_y, z - 0.37), Vector3(hx * sx, y + 0.2, z + 0.37))
				# Chỗ lùi của bệ khi thu pháo (GunPorts): hẹp hơn để tổ pháo vẫn đứng hai bên.
				_foot(cx, "phao_lui%d_%d%s" % [gl, i, "l" if sx < 0.0 else "r"], gl, Vector3((hx - 2.18) * sx, floor_y, z - 0.28), Vector3((hx - 1.54) * sx, y + 0.2, z + 0.28))
				_gun_gear(cx, gl, hx, floor_y, y, z, sx)
				_port(cx, hx, y, z, sx, false)
				var mz := Vector3((hx + 0.75) * sx, y, z)
				if sx < 0.0:
					out.muzzles_l.append(mz)
				else:
					out.muzzles_r.append(mz)
				cx.out.obstacles_hold.append({"level": gl, "x": (hx - 0.95) * sx, "z": z, "r": 0.55})
	if not barrels.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _barrel_mesh()
		mm.instance_count = barrels.size()
		for k in barrels.size():
			mm.set_instance_transform(k, barrels[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Barrels"
		mmi.multimesh = mm
		mmi.material_override = _detail_mat()
		(cx.root as Node3D).add_child(mmi)
	_build_low_guns(cx, low, wood)


## Phần động của pháo tầng dưới: bệ (MultiMesh "Carts", trong khoang) và nắp lỗ pháo (MultiMesh "Lids", mạn
## ngoài). Khuôn dựng ở thế mở, pháo đẩy ra; scripts/gun_ports.gd thu vào / đẩy ra trên từng tàu.
static func _build_low_guns(cx: Dictionary, low: Array, wood: Color) -> void:
	cx.out["low_guns"] = low
	if low.is_empty():
		return
	var cart := Geo.new()
	_deck_gun(cart, 0.0, 0.0, 0.55, 0.0, 1.0, wood, null, [])
	var lid := Geo.new()
	var h := 0.64
	lid.box(Vector3(h * 0.5, 0, 0), Vector3(h, 0.05, 0.66), cx.col.hull_b)
	lid.box(Vector3(h * 0.5, -0.03, 0), Vector3(h * 0.9, 0.02, 0.56), Color(0.45, 0.09, 0.07))
	for bz: float in [-0.2, 0.2]:
		lid.box(Vector3(h * 0.45, 0.035, bz), Vector3(h * 0.8, 0.02, 0.05), C_IRON)
	for part: Array in [["Carts", cart, cx.hold], ["Lids", lid, cx.root]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var tmp := (part[1] as Geo).node("m", _detail_mat())      # chỉ lấy mesh; node tạm không huỷ thì thành node mồ côi (2 cái mỗi khuôn)
		mm.mesh = tmp.mesh
		tmp.free()
		mm.instance_count = low.size()
		for k in low.size():
			var e: Dictionary = low[k]
			var sx := -1.0 if int(e.side) == 0 else 1.0
			var turn := Basis.IDENTITY if sx > 0.0 else Basis(Vector3.UP, PI)
			if str(part[0]) == "Carts":
				mm.set_instance_transform(k, Transform3D(turn, e.cart))
			else:
				mm.set_instance_transform(k, Transform3D(turn * Basis(Vector3.BACK, GunPorts.LID_OPEN), e.hinge))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = part[0]
		mmi.multimesh = mm
		mmi.material_override = _detail_mat()
		mmi.visibility_range_end = 90.0 if str(part[0]) == "Carts" else 600.0
		(part[2] as Node3D).add_child(mmi)


## Một nòng pháo (gốc ở chốt nòng, nòng chĩa theo +X) cho MultiMesh "Barrels". Hình như bản vẽ cũ trong _deck_gun.
static func _barrel_mesh() -> ArrayMesh:
	if _mats.has("barrel_mesh"):
		return _mats["barrel_mesh"]
	var g := Geo.new()
	g.cyl(Vector3(-1.35, 0, 0), Vector3(0.55, 0, 0), 0.175, 0.115, C_IRON, 8, true, true)
	g.cyl(Vector3(0.45, 0, 0), Vector3(0.60, 0, 0), 0.15, 0.14, C_IRON, 8, true)
	g.cyl(Vector3(-1.25, 0, 0), Vector3(-1.15, 0, 0), 0.195, 0.195, C_IRON, 8)
	g.cyl(Vector3(-0.55, 0, 0), Vector3(-0.47, 0, 0), 0.165, 0.165, C_IRON, 8)
	g.cyl(Vector3(-1.48, 0, 0), Vector3(-1.35, 0, 0), 0.06, 0.12, C_IRON, 6, true)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = g.v
	arr[Mesh.ARRAY_NORMAL] = g.n
	arr[Mesh.ARRAY_COLOR] = g.c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mats["barrel_mesh"] = m
	return m


## Các tầng dưới boong có đặt pháo (rỗng nếu mọi pháo đều nằm trên boong).
static func _gun_levels(cx: Dictionary) -> Array:
	var out: Array = []
	if int(cx.spec["guns"]) <= 8:
		return out
	for r: Dictionary in ShipLayout.rooms(cx.p):
		if str(r.kind) == "phao":
			out.append(int(r.level))
	if out.is_empty():
		out.append(1)
	return out


# =====================================================================
# Cột buồm, dây, buồm, cờ
# =====================================================================

## Lưới buồm n×n. CUSTOM0 = độ phồng của đỉnh khi no gió (shaders/sail.gdshader co vào / phồng thêm theo gió),
## COLOR.r = mức rung, COLOR.g = độ sâu túi gió (tô khối).
static func _sail_mesh(grid: Array, n: int, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	for j in n:
		for i in n:
			for q: Array in [grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j][i], grid[j + 1][i + 1], grid[j + 1][i]]:
				var belly: Vector3 = q[3]
				st.set_color(q[2])
				st.set_uv(q[1])
				st.set_custom(0, Color(belly.x, belly.y, belly.z))
				st.add_vertex(q[0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi


## Buồm vuông: gốc toạ độ ở xà ngang phía trên, buồm rủ xuống -Y, căng gió phồng về phía mũi (-Z):
## túi gió sâu nhất quãng 6/10 từ xà xuống, hai góc dưới bị dây lèo giữ lại, chân buồm cong vồng lên.
static func _square_sail(wt: float, wb: float, h: float, mat: Material) -> MeshInstance3D:
	var n := 12
	var grid: Array = []
	for j in n + 1:
		var v := j / float(n)
		var row: Array = []
		for i in n + 1:
			var u := i / float(n)
			var w := lerpf(wt, wb, v)
			var across := pow(sin(PI * u), 0.75)
			var down := sin(PI * (0.04 + 0.80 * pow(v, 0.85)))
			# Múi vải giữa các dây bốc buồm (buntline).
			var puff := 1.0 + 0.07 * pow(sin(PI * u * 4.0), 2.0) * v
			var depth := across * down * puff
			var belly := Vector3(0.0, 0.0, -minf(0.17 * wt, 0.34 * h) * depth)
			var roach := 0.09 * h * sin(PI * u) * v * v * v
			var mask := pow(v, 0.8) * (0.35 + 0.65 * sin(PI * u))
			row.append([Vector3((u - 0.5) * w, -v * h + roach, 0.0) + belly, Vector2(u, v), Color(mask, depth, 0), belly])
		grid.append(row)
	return _sail_mesh(grid, n, mat)


## Buồm dọc (buồm lái, buồm mũi): mặt song tuyến a-b (mép buộc) → d-c, phồng theo belly.
static func _patch_sail(a: Vector3, b: Vector3, c: Vector3, d: Vector3, belly: Vector3, mat: Material) -> MeshInstance3D:
	var n := 10
	var grid: Array = []
	for j in n + 1:
		var v := j / float(n)
		var row: Array = []
		for i in n + 1:
			var u := i / float(n)
			var m := pow(sin(PI * u), 0.8) * pow(sin(PI * v), 0.8)
			var off := belly * 1.9 * m
			row.append([a.lerp(d, u).lerp(b.lerp(c, u), v) + off, Vector2(v, u), Color(m, m, 0), off])
		grid.append(row)
	return _sail_mesh(grid, n, mat)


static func _flag_mesh(w: float, h: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 10
	var nv := 3
	for j in nv:
		for i in nu:
			for q: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var u := q.x / nu
				var v := q.y / nv
				st.set_uv(Vector2(u, v))
				st.set_normal(Vector3(1, 0, 0))
				st.add_vertex(Vector3(0, -v * h, u * w))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _mast_defs(p: Dictionary, nm: int) -> Array:
	var L: float = p.L
	match nm:
		1:
			return [{"t": 0.40, "h": L * 1.15, "sq": 1, "lo": 0.60, "gaff": true}]
		2:
			return [
				{"t": 0.27, "h": L * 0.95, "sq": 2, "lo": 0.12, "gaff": false},
				{"t": 0.60, "h": L * 1.05, "sq": 2, "lo": 0.12, "gaff": true},
			]
	return [
		{"t": 0.20, "h": minf(L * 0.80, 44.0), "sq": 3, "lo": 0.11, "gaff": false},
		{"t": 0.47, "h": minf(L * 0.90, 50.0), "sq": 3, "lo": 0.11, "gaff": false},
		{"t": 0.75, "h": minf(L * 0.66, 36.0), "sq": 1, "lo": 0.58, "gaff": true},
	]


static func _yard(g: Geo, c: Vector3, w: float, r: float, col: Color) -> void:
	for sx: float in [1.0, -1.0]:
		g.cyl(c, c + Vector3(w * 0.5 * sx, 0, 0), r, r * 0.5, col, 6, true)
	g.cyl(c + Vector3(-0.22, 0, 0), c + Vector3(0.22, 0, 0), r * 1.25, r * 1.25, C_IRON, 6)


static func _shrouds(cx: Dictionary, mast: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.rope
	var wood: Geo = cx.det
	var lines: PackedVector3Array = cx.lines
	var col: Dictionary = cx.col
	var sc: float = cx.sc
	for side: float in [1.0, -1.0]:
		var path := ShipLayout.shroud_path(p, mast, side)
		var base: Vector3 = path[0]
		var top: Vector3 = path[1]
		var n_sh := 5
		var spread := clampf(float(p.L) * 0.075, 1.5, 2.8)
		var bases: Array = []
		var tops: Array = []
		for j in n_sh:
			var f := j / float(n_sh - 1) - 0.5
			var bz := base.z + f * spread
			var tb := ShipLayout.t_of(p, bz)
			var ry: float = deck_y(p, tb) + p.bul
			var bp := Vector3((half_breadth(p, tb, ry) + 0.13) * side, ry + 0.02, bz)
			var tp := top + Vector3(0, 0, f * 0.34)
			bases.append(bp)
			tops.append(tp)
			g.cyl(bp, tp, 0.020 * sc, 0.017 * sc, C_TAR, 4)
			lines.append(bp)
			lines.append(tp)
			# Ròng rọc gỗ + dây néo xuống bệ
			# Cặp mã não (deadeye) tròn căng bằng dây, đai sắt đóng xuống mạn.
			var up := (tp - bp).normalized()
			for h: float in [0.04, 0.42]:
				var c := bp + up * h
				wood.cyl(c - Vector3(0.06 * side, 0, 0), c + Vector3(0.06 * side, 0, 0), 0.095 * sc, 0.095 * sc, Color(0.24, 0.15, 0.08), 8, true)
			for dz: float in [-0.035, 0.035]:
				g.cyl(bp + up * 0.04 + Vector3(0, 0, dz), bp + up * 0.42 + Vector3(0, 0, dz), 0.012, 0.012, C_ROPE.darkened(0.3), 3)
			var low_y := bp.y - 0.95
			var low := Vector3((half_breadth(p, ShipLayout.t_of(p, bz), low_y) + 0.05) * side, low_y, bz)
			wood.cyl(bp + Vector3(0.05 * side, 0, 0), low, 0.022, 0.022, C_IRON, 4)
		# Bệ dây chằng ngoài mạn
		var ch_y: float = base.y - 0.40
		wood.box(Vector3((half_breadth(p, ShipLayout.t_of(p, base.z), ch_y) + 0.20) * side, ch_y, base.z), Vector3(0.44, 0.07, spread + 0.5), col.wale)
		# Bậc ngang (ratlines)
		var length := base.distance_to(top)
		var steps := int(length / 0.42)
		for k in range(1, steps):
			var s := k / float(steps)
			if s > 0.965:
				break
			var a: Vector3 = (bases[0] as Vector3).lerp(tops[0], s)
			var b: Vector3 = (bases[n_sh - 1] as Vector3).lerp(tops[n_sh - 1], s)
			g.cyl(a, b, 0.012 * sc, 0.012 * sc, C_TAR, 3)
			# Thêm nét 1 điểm ảnh để nhìn xa vẫn liền nét (khối trụ mảnh bị răng cưa).
			lines.append(a)
			lines.append(b)


static func _build_rig(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var spec: Dictionary = cx.spec
	var out: Dictionary = cx.out
	var root: Node3D = cx.root
	var g: Geo = cx.det
	var L: float = p.L
	var B: float = p.B
	var sc: float = cx.sc
	var lines: PackedVector3Array = cx.lines
	var sail_mat := _sail_mat(col.sail, col.get("sail2", col.sail), float(col.get("sail_n", 0.0)))
	var defs := _mast_defs(p, int(spec["masts"]))
	var masts: Array = cx.masts
	var mast_r: float = cx.mast_r
	var tops: Array = []
	var plats: Array = []
	var yard_r := 0.13 * sc
	var sail_i := 0
	var rail_aft := Vector3(0.0, deck_y(p, 0.98) + p.bul, z_at(p, 0.98, 0.0))

	for mi_idx in defs.size():
		var d: Dictionary = defs[mi_idx]
		var lay: Dictionary = masts[mi_idx]
		var t: float = d.t
		var H: float = d.h
		var hd := deck_y(p, t)
		var zm: float = (t - 0.5) * L
		var top := Vector3(0.0, hd + H, zm)
		var top_y: float = lay.top_y
		var top_r: float = lay.top_r
		tops.append(top)
		plats.append(Vector3(0.0, top_y, zm))
		out.obstacles_deck.append({"x": 0.0, "z": zm, "r": mast_r + 0.25})
		var foot_y: float = hd - 1.0
		for lv in range(1, int(p.n) + 1):
			var lr := ShipLayout.level_range(p, lv)
			if zm > lr.x and zm < lr.y:
				foot_y = ShipLayout.level_y(p, lv)
				out.obstacles_hold.append({"level": lv, "x": 0.0, "z": zm, "r": mast_r + 0.1})
		# Cột dưới, cột trên, mũ nối, đai sắt
		g.cyl(Vector3(0, foot_y, zm), Vector3(0, top_y + 1.1, zm), mast_r, mast_r * 0.84, col.mast, 10, false, true)
		g.cyl(Vector3(0, top_y - 0.4, zm), top, mast_r * 0.66, mast_r * 0.36, col.mast, 8, true, true)
		g.box(Vector3(0, top_y + 1.1, zm), Vector3(mast_r * 2.5, 0.20, mast_r * 2.5), C_DARK.lightened(0.05))
		var by := hd + 1.6
		while by < top_y - 1.0:
			g.cyl(Vector3(0, by - 0.05, zm), Vector3(0, by + 0.05, zm), mast_r * 1.05, mast_r * 1.04, C_IRON, 10)
			by += 2.6
		g.cyl(top, top + Vector3(0, 0.12, 0), mast_r * 0.5, mast_r * 0.5, C_GOLD, 8, true)
		# Chòi quan sát: sàn, xà đỡ, lan can nửa sau
		g.cyl(Vector3(0, top_y - 0.10, zm), Vector3(0, top_y, zm), top_r, top_r, col.deck.darkened(0.15), 12, true)
		g.cyl(Vector3(0, top_y - 0.14, zm), Vector3(0, top_y - 0.10, zm), top_r * 1.03, top_r * 1.03, col.wale, 12)
		for sx: float in [1.0, -1.0]:
			g.box(Vector3(mast_r * 1.3 * sx, top_y - 0.20, zm), Vector3(0.12, 0.16, top_r * 1.7), col.wale)
			g.box(Vector3(0, top_y - 0.32, zm + top_r * 0.45 * sx), Vector3(top_r * 1.7, 0.12, 0.12), col.wale)
		var prev_post := Vector3.ZERO
		for k in 5:
			var ang := deg_to_rad(40.0 + k * 25.0)
			var pp := Vector3(cos(ang) * top_r * 0.93, top_y, zm + sin(ang) * top_r * 0.93)
			g.cyl(pp, pp + Vector3(0, 0.62, 0), 0.03, 0.03, col.wale, 4)
			if k > 0:
				g.cyl(prev_post + Vector3(0, 0.62, 0), pp + Vector3(0, 0.62, 0), 0.03, 0.03, col.wale, 4)
			prev_post = pp
		# Dây chằng cột trên: từ mép chòi lên đầu cột
		for sx: float in [1.0, -1.0]:
			for dz: float in [0.25, 0.75]:
				lines.append(Vector3(top_r * 0.95 * sx, top_y, zm + dz * top_r))
				lines.append(Vector3(0, hd + H * 0.93, zm))

		# Buồm vuông + xà ngang
		var nsq: int = d.sq
		var lo: float = d.lo
		var prev_top := lo * H
		var prev_w := 0.0
		for i in nsq:
			var f := (i + 1) / float(nsq)
			var top_h: float = lerpf(lo, 0.95, f) * H
			var wscale: float = lerpf(2.0, 1.25, i / float(maxi(nsq - 1, 1)))
			if d.gaff and nsq == 1:
				wscale = 1.5
			var wt: float = B * wscale
			var wb: float = wt * 1.12 if i == 0 else prev_w * 0.96
			var foot: float = prev_top + (0.0 if i == 0 else 0.35)
			var yz := zm - mast_r - 0.15
			var sail := _square_sail(wt * 0.92, wb * 0.92, top_h - foot, sail_mat)
			sail.name = "Sail%d" % sail_i
			sail_i += 1
			sail.position = Vector3(0.0, hd + top_h - yard_r, yz - 0.05)
			root.add_child(sail)
			var level := 2 if (i == 0 or i == 2) else 1
			if nsq == 1:
				level = 2
			out.sails.append({"node": sail, "level": level, "kind": "square", "f": 1.0})
			var yc := Vector3(0, hd + top_h, yz)
			_yard(g, yc, wt, yard_r, col.mast)
			# Dây đặt chân võng dưới xà và ròng rọc ở hai đầu xà.
			for sx: float in [1.0, -1.0]:
				var prev_f := yc + Vector3(wt * 0.47 * sx, 0, 0.12)
				for k in range(1, 7):
					var u := k / 6.0
					var nxt := yc + Vector3(wt * 0.47 * sx * (1.0 - u), -0.34 * sc * sin(PI * (u * 3.0 - floorf(u * 3.0 - 0.001))) - 0.12, 0.12)
					lines.append(prev_f)
					lines.append(nxt)
					prev_f = nxt
				g.box(yc + Vector3(wt * 0.49 * sx, -0.22 * sc, 0), Vector3(0.14, 0.22, 0.16) * sc, C_DARK.lightened(0.06))
			# Dây treo xà, dây lèo xà, dây kéo góc buồm
			for sx: float in [1.0, -1.0]:
				var tip := yc + Vector3(wt * 0.5 * sx, 0, 0)
				lines.append(tip)
				lines.append(Vector3(0, minf(hd + top_h + H * 0.10, top.y), zm))
				lines.append(tip)
				if mi_idx + 1 < defs.size():
					var nd: Dictionary = defs[mi_idx + 1]
					lines.append(Vector3(0, deck_y(p, nd.t) + float(nd.h) * lerpf(0.30, 0.70, f), (float(nd.t) - 0.5) * L))
				else:
					lines.append(rail_aft + Vector3(half_breadth(p, 0.97, rail_aft.y) * 0.8 * sx, 0, -0.5))
				if i == 0:
					var clew := Vector3(wb * 0.46 * sx, hd + foot, yz - 0.1)
					var tz := clampf((clew.z + 2.5) / L + 0.5, 0.05, 0.97)
					lines.append(clew)
					lines.append(_hp(p, tz, deck_y(p, tz) + p.bul, sx))
			prev_top = top_h
			prev_w = wt

		if d.gaff:
			var boom: float = minf(L * 0.42, (L * 0.5 - zm) + L * 0.05)
			var y0: float = maxf(hd + 2.2, deck_y(p, ShipLayout.t_of(p, zm + boom)) + 2.45)
			var y1: float = maxf(hd + lo * H - 0.6, y0 + 2.5)
			var gaff: float = boom * 0.7
			var za: float = zm + mast_r
			var pa := Vector3(0.0, y0, za)
			var pb := Vector3(0.0, y1, za)
			var pc := Vector3(0.0, y1 + gaff * 0.42, za + gaff)
			var pd := Vector3(0.0, y0 + 0.5, za + boom)
			var gs := _patch_sail(pa + Vector3(0, 0.15, 0.05), pb + Vector3(0, -0.1, 0.05), pc + Vector3(0, -0.12, -0.1), pd + Vector3(0, 0.15, -0.15), Vector3(B * 0.08, 0, 0), sail_mat)
			gs.name = "Sail%d" % sail_i
			sail_i += 1
			root.add_child(gs)
			out.sails.append({"node": gs, "level": 1, "kind": "fa", "f": 1.0})
			g.cyl(pa, pd, 0.14 * sc, 0.10 * sc, col.mast, 6, true)
			g.cyl(pb, pc, 0.12 * sc, 0.08 * sc, col.mast, 6, true)
			lines.append(pd)
			lines.append(Vector3(0, top_y + 1.0, zm))
			lines.append(pc)
			lines.append(top)
			lines.append(pd)
			lines.append(Vector3(0, deck_y(p, 0.96) + 0.3, ShipLayout.z_of(p, 0.96)))

		_shrouds(cx, lay)
		# Dây chằng giữa các cột
		if mi_idx > 0:
			var pv: Vector3 = tops[mi_idx - 1]
			var pl: Vector3 = plats[mi_idx - 1]
			lines.append(top)
			lines.append(Vector3(0, pl.y, pl.z))
			lines.append(Vector3(0, top_y, zm))
			lines.append(Vector3(0, deck_y(p, defs[mi_idx - 1].t) + 1.2, pl.z + mast_r))
			lines.append(Vector3(0, hd + H * 0.93, zm))
			lines.append(Vector3(0, pv.y - 0.5, pv.z))
		# Dây chằng lùi ra hai mạn
		for sx: float in [1.0, -1.0]:
			var tb := clampf(t + 0.11, 0.0, 0.985)
			lines.append(Vector3(0, hd + H * 0.93, zm))
			lines.append(_hp(p, tb, deck_y(p, tb) + p.bul, sx))

	# Dây chằng mũi + buồm mũi (jib)
	var bs_b: Vector3 = cx.bs_b
	var fore: Vector3 = tops[0]
	var fore_hd := deck_y(p, defs[0].t)
	var head_pt := Vector3(0.0, fore_hd + (fore.y - fore_hd) * 0.88, fore.z - mast_r)
	var bsp := ShipLayout.bowsprit(p)
	var bs_cap: Vector3 = bsp.cap
	lines.append(head_pt)
	lines.append(bs_b)
	lines.append(Vector3(0, (plats[0] as Vector3).y, fore.z - mast_r))
	lines.append(bs_cap)
	var jt := bs_b.lerp(head_pt, 0.06)
	var jh := bs_b.lerp(head_pt, 0.86)
	var jz := lerpf(bs_b.z, fore.z, 0.78)
	var jc := Vector3(0.0, maxf(fore_hd + 2.3, ShipLayout.floor_y(p, 0.0, jz) + 3.0), jz)
	var jib := _patch_sail(jt, jh, jc, jc, Vector3(B * 0.06, 0, 0), sail_mat)
	jib.name = "Sail%d" % sail_i
	sail_i += 1
	root.add_child(jib)
	out.sails.append({"node": jib, "level": 1, "kind": "fa", "f": 1.0})
	lines.append(jc)
	lines.append(_hp(p, 0.3, deck_y(p, 0.3) + p.bul, 1.0))
	if defs.size() >= 3:
		var j2t := (bsp.out as Vector3).lerp(bs_cap, 0.7) + Vector3(0.0, float(bsp.r), 0.0)
		var j2h := Vector3(0.0, fore_hd + (fore.y - fore_hd) * 0.60, fore.z - mast_r)
		var j2c := Vector3(0.0, maxf(fore_hd + 2.3, ShipLayout.floor_y(p, 0.0, fore.z - 2.0) + 2.9), fore.z - 2.0)
		var jib2 := _patch_sail(j2t, j2h, j2c, j2c, Vector3(B * 0.05, 0, 0), sail_mat)
		jib2.name = "Sail%d" % sail_i
		sail_i += 1
		root.add_child(jib2)
		out.sails.append({"node": jib2, "level": 2, "kind": "fa", "f": 1.0})
	# Dây chằng đuôi
	var last: Vector3 = tops[tops.size() - 1]
	lines.append(last)
	lines.append(rail_aft)

	# Cờ trên cột cao nhất
	var best: Vector3 = tops[0]
	for tp: Vector3 in tops:
		if tp.y > best.y:
			best = tp
	var fs: float = clampf(L / 26.0, 0.8, 1.5)
	g.cyl(best, best + Vector3(0, 1.7 * fs, 0), 0.035, 0.025, col.mast, 5)
	var flag := _flag_mesh(2.4 * fs, 1.5 * fs, _flag_mat(cx.faction))
	flag.name = "Flag"
	flag.position = best + Vector3(0, 1.65 * fs, 0.04)
	root.add_child(flag)
	out["mast_top"] = best
	out["mast_tops"] = tops
	out["tops"] = plats


## Đèn bão trên boong (tối mới thắp, scripts/daynight.gd chỉnh độ sáng): chân các cột, đầu lầu lái, đèn đuôi,
## boong mũi. Đèn không đổ bóng và tắt khi ở xa nên nhẹ máy.
static func _build_lamps(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var gl: Geo = cx.glass
	var L: float = p.L
	var sc: float = cx.sc
	var holder := Node3D.new()
	holder.name = "Lamps"
	(cx.root as Node3D).add_child(holder)
	for m: Dictionary in cx.masts:
		# Đèn treo mặt sau cột, cao quá đầu người.
		var at := Vector3(0.0, float(m.deck) + 2.45, float(m.z) + float(m.r) + 0.2)
		gl.box(at, Vector3(0.18, 0.26, 0.18), C_GLASS)
		g.box(at + Vector3(0, 0.17, 0), Vector3(0.24, 0.06, 0.24), C_IRON)
		g.box(at + Vector3(0, -0.16, 0), Vector3(0.22, 0.05, 0.22), C_IRON)
		g.box(at + Vector3(0, 0.22, -0.13), Vector3(0.05, 0.05, 0.3), C_IRON)
		_lamp(holder, at + Vector3(0, 0, 0.18), 10.0, 1.7 * sc)
	# Đầu lầu lái (soi cầu thang, cửa cabin), bánh lái, hai đầu tàu.
	var qs: float = p.qs
	_lamp(holder, Vector3(0.0, deck_y(p, qs + 0.001) + 1.3, ShipLayout.z_of(p, qs) - 0.6), 8.0, 0.9)
	var helm := ShipLayout.helm_pos(p)
	_lamp(holder, helm + Vector3(0.0, 2.3, 0.4), 8.0, 1.1)
	_lamp(holder, Vector3(0.0, deck_y(p, 1.0) + p.bul + 1.1, z_at(p, 1.0, deck_y(p, 1.0) + p.bul) - 0.6), 11.0 * sc, 1.6)
	_lamp(holder, Vector3(0.0, deck_y(p, 0.12) + 2.4, ShipLayout.z_of(p, 0.12)), 9.0, 1.3)
	if L >= 40.0:
		# Tàu dài: khoảng giữa hai cột cũng có đèn để đoạn pháo không tối.
		for t: float in [0.35, 0.62]:
			for sx: float in [1.0, -1.0]:
				var y: float = deck_y(p, t) + float(p.bul) + 0.45
				var at2 := Vector3((half_breadth(p, t, y) - 0.25) * sx, y, z_at(p, t, y))
				gl.box(at2, Vector3(0.14, 0.2, 0.14), C_GLASS)
				g.box(at2 + Vector3(0, 0.13, 0), Vector3(0.19, 0.05, 0.19), C_IRON)
				g.cyl(at2 + Vector3(0, -0.45, 0), at2 + Vector3(0, -0.1, 0), 0.025, 0.025, C_IRON, 4)
				_lamp(holder, at2 + Vector3(-0.3 * sx, 0.25, 0), 7.0, 0.8)


static func _lamp(holder: Node3D, at: Vector3, reach: float, energy: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(1.0, 0.72, 0.42)
	l.light_energy = 0.0
	l.visible = false
	l.omni_range = reach
	l.omni_attenuation = 0.8
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 110.0
	l.distance_fade_length = 40.0
	l.set_meta("base", energy)
	l.add_to_group("ship_lamp", true)
	holder.add_child(l)


# =====================================================================
# Khoang dưới
# =====================================================================

static func _hammock(g: Geo, a: Vector3, b: Vector3, width: float, sag: float, col: Color) -> void:
	var n := 7
	var prev: Array = []
	for i in n + 1:
		var u := i / float(n)
		var w := (sin(PI * u) * 0.9 + 0.1) * width * 0.5
		var c := a.lerp(b, u) - Vector3(0, sin(PI * u) * sag, 0)
		var cur: Array = [c + Vector3(-w, w * 0.35, 0), c, c + Vector3(w, w * 0.35, 0)]
		if not prev.is_empty():
			g.quad(prev[0], cur[0], cur[1], prev[1], col)
			g.quad(prev[1], cur[1], cur[2], prev[2], col.darkened(0.06))
		prev = cur


## Trần của tầng i (tầng 1 trần phẳng ở F, tầng sâu hơn là mặt dưới sàn tầng trên).
static func _ceil_y(p: Dictionary, i: int) -> float:
	return float(p.F) if i == 1 else ShipLayout.level_y(p, i - 1) - ShipLayout.FLOOR_T


## Chỗ đặt đồ có chắn lối không (thang, cửa vách, ngoài tầng).
static func _free_spot(p: Dictionary, i: int, x: float, z: float, r: float) -> bool:
	var lr := ShipLayout.level_range(p, i)
	if z - r < lr.x + 0.1 or z + r > lr.y - 0.1:
		return false
	for st: Dictionary in ShipLayout.stairs(p):
		# Thang đi lên (i) và thang đi xuống (i + 1) của tầng này, chừa thêm chiếu nghỉ hai đầu.
		if int(st.i) != i and int(st.i) != i + 1:
			continue
		if x + r > float(st.x0) - 0.5 and x - r < float(st.x1) + 0.5 \
				and z + r > minf(st.z_top, st.z_bot) - 1.4 and z - r < maxf(st.z_top, st.z_bot) + 1.4:
			return false
	for w: Dictionary in ShipLayout.walls(p):
		if int(w.level) == i and absf(z - float(w.z)) < r + 0.8 and absf(x) - r < float(w.door) + 0.2:
			return false
	# Quanh cột buồm phải chừa đủ chỗ đi vòng qua.
	for mz: float in p.get("mast_z", []):
		if absf(z - mz) < r + 1.0 and absf(x) - r < 1.7:
			return false
	return not Infirmary.covers(p, i, x, z, r)


## Nửa bề ngang của vách lót: bám đúng mặt vỏ đã dựng (vỏ thẳng giữa các hàng _rows), thụt vào một chút.
static func _lining_x(p: Dictionary, t: float, y: float) -> float:
	var ys := _rows(p, t)
	var k := 1
	while k < ys.size() - 2 and y > float(ys[k]):
		k += 1
	var a: float = ys[k - 1]
	var b: float = ys[k]
	var u := clampf((y - a) / maxf(b - a, 0.001), 0.0, 1.0)
	return maxf(0.25, lerpf(half_breadth(p, t, a), half_breadth(p, t, b), u) - 0.14)


## Các độ cao chia vách từ lo tới hi: đúng các hàng ván vỏ (cùng số điểm ở mọi trạm).
static func _lining_rows(p: Dictionary, t: float, lo: float, hi: float) -> Array:
	var out: Array = [lo]
	var ys := _rows(p, t)
	for k in ys.size() - 1:
		out.append(clampf(float(ys[k]), lo, hi))
	out.append(hi)
	out.sort()
	return out


## Sàn / trần phẳng từ z0 tới z1 ở độ cao y, chừa ô thang (hole = {} nếu kín).
static func _planks(p: Dictionary, g: Geo, y: float, z0: float, z1: float, hole: Dictionary, col: Color) -> void:
	var zs: Array = []
	var n := maxi(2, int((z1 - z0) / 1.0))
	for i in n + 1:
		zs.append(lerpf(z0, z1, i / float(n)))
	if not hole.is_empty():
		for hz: float in [float(hole.z_top), float(hole.z_bot)]:
			if hz > z0 and hz < z1:
				zs.append(hz)
	zs.sort()
	for i in range(1, zs.size()):
		var a: float = zs[i - 1]
		var b: float = zs[i]
		var wa := _lining_x(p, ShipLayout.t_of(p, a), y)
		var wb := _lining_x(p, ShipLayout.t_of(p, b), y)
		var fc: Color = col if (i % 2 == 0) else col.darkened(0.08)
		var mid := (a + b) * 0.5
		if not hole.is_empty() and mid > minf(hole.z_top, hole.z_bot) and mid < maxf(hole.z_top, hole.z_bot):
			g.quad(Vector3(-wa, y, a), Vector3(hole.x0, y, a), Vector3(hole.x0, y, b), Vector3(-wb, y, b), fc)
			g.quad(Vector3(hole.x1, y, a), Vector3(wa, y, a), Vector3(wb, y, b), Vector3(hole.x1, y, b), fc)
		else:
			g.quad(Vector3(-wa, y, a), Vector3(wa, y, a), Vector3(wb, y, b), Vector3(-wb, y, b), fc)


static func _hold_stair(cx: Dictionary, st: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.hold_det
	var i: int = st.i
	var zt: float = st.z_top
	var zb: float = st.z_bot
	var upper: float = deck_y(p, ShipLayout.t_of(p, zt)) if i == 1 else ShipLayout.level_y(p, i - 1)
	var lower := ShipLayout.level_y(p, i)
	var xm: float = (float(st.x0) + float(st.x1)) * 0.5
	var steps := 13
	var run := absf(zb - zt)
	for k in steps:
		var f := (k + 0.5) / float(steps)
		g.box(Vector3(xm, lerpf(upper, lower, f) - 0.03, lerpf(zt, zb, f)), Vector3(ShipLayout.STAIR_W, 0.07, run / steps + 0.05), col.mast.lightened(0.08))
	# Tay vịn phía giữa tàu
	var inner: float = float(st.x0) + 0.03 if xm > 0.0 else float(st.x1) - 0.03
	for x: float in [float(st.x0) + 0.04, float(st.x1) - 0.04]:
		g.cyl(Vector3(x, upper - 0.1, zt), Vector3(x, lower + 0.02, zb), 0.06, 0.06, col.wale, 5)
	# Thang từ boong chính: tay vịn bắt đầu thấp hơn mặt gờ.
	var f0 := 0.0
	if i == 1:
		f0 = clampf((0.9 - ShipLayout.COAMING_H + 0.1) / maxf(upper - lower, 0.1), 0.0, 0.4)
	g.cyl(Vector3(inner, lerpf(upper, lower, f0) + 0.9, lerpf(zt, zb, f0)), Vector3(inner, lower + 0.9, zb), 0.045, 0.045, col.mast, 6)
	for f2: float in [maxf(0.08, f0 + 0.02), 0.5, 0.92]:
		var base := Vector3(inner, lerpf(upper, lower, f2), lerpf(zt, zb, f2))
		g.cyl(base, base + Vector3(0, 0.9, 0), 0.035, 0.035, col.wale, 5)
	if i == 1:
		return  # miệng thang trên boong chính đã có gờ chắn nước trong _build_deck
	var dir := signf(zb - zt)
	var start := zt + dir * 0.8
	for x: float in [float(st.x0) - 0.05, float(st.x1) + 0.05]:
		g.box(Vector3(x, upper + 0.92, (start + zb) * 0.5), Vector3(0.08, 0.07, absf(zb - start)), col.mast)
		for f3: float in [0.0, 0.5, 1.0]:
			g.box(Vector3(x, upper + 0.46, lerpf(start, zb, f3)), Vector3(0.07, 0.92, 0.07), col.wale)
	g.box(Vector3(xm, upper + 0.92, zb), Vector3(ShipLayout.STAIR_W + 0.1, 0.07, 0.08), col.mast)


static func _lantern(cx: Dictionary, pos: Vector3, ceil_y: float, warm: Color, energy: float) -> void:
	var g: Geo = cx.hold_det
	var gl: Geo = cx.hold_glass
	g.cyl(Vector3(pos.x, ceil_y, pos.z), pos + Vector3(0, 0.14, 0), 0.012, 0.012, C_IRON, 3)
	gl.box(pos, Vector3(0.17, 0.24, 0.17), C_GLASS)
	g.box(pos + Vector3(0, 0.14, 0), Vector3(0.21, 0.04, 0.21), C_IRON)
	g.box(pos - Vector3(0, 0.14, 0), Vector3(0.19, 0.04, 0.19), C_IRON)
	var light := OmniLight3D.new()
	light.name = "Lantern"
	light.position = pos
	light.light_color = warm
	light.light_energy = energy
	light.omni_range = 8.0
	light.omni_attenuation = 1.3
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 40.0
	light.distance_fade_length = 15.0
	(cx.hold as Node3D).add_child(light)


static func _bulkhead(cx: Dictionary, w: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.hold_det
	var i: int = w.level
	var z: float = w.z
	var door: float = w.door
	var lo := ShipLayout.level_y(p, i)
	var hi := _ceil_y(p, i)
	var t := ShipLayout.t_of(p, z)
	var wood: Color = C_INNER.darkened(0.15)
	var ys := _lining_rows(p, t, lo, hi)
	for r in ys.size() - 1:
		var a := maxf(door, _lining_x(p, t, ys[r]))
		var b := maxf(door, _lining_x(p, t, ys[r + 1]))
		for sx: float in [1.0, -1.0]:
			g.quad(Vector3(door * sx, ys[r], z), Vector3(a * sx, ys[r], z), Vector3(b * sx, ys[r + 1], z), Vector3(door * sx, ys[r + 1], z), wood)
	# Đố cửa
	for sx: float in [1.0, -1.0]:
		g.box(Vector3(door * sx, (lo + hi) * 0.5, z), Vector3(0.16, hi - lo, 0.18), col.wale)
	if hi - lo > 2.45:
		g.box(Vector3(0, (lo + 2.35 + hi) * 0.5, z), Vector3(door * 2.0, hi - lo - 2.35, 0.08), wood)
	g.box(Vector3(0, lo + 2.32, z), Vector3(door * 2.0 + 0.2, 0.14, 0.20), col.wale)


static func _obst(cx: Dictionary, i: int, x: float, z: float, r: float) -> void:
	cx.out.obstacles_hold.append({"level": i, "x": x, "z": z, "r": r})


static func _room_ngu(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.hold_det
	var kit: Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var hi := _ceil_y(p, i)
	var z: float = float(r.z0) + 0.5
	while z + 2.0 < float(r.z1) - 0.3:
		var hw := ShipLayout.hold_half_width(p, z + 1.0, i)
		var xs: Array = [hw * 0.62]
		if hw > 4.0:
			xs.append(hw * 0.30)
		for xa: float in xs:
			for sx: float in [1.0, -1.0]:
				var x := xa * sx
				# Võng dài 2 m: không mắc vắt ngang trên giường bệnh.
				if not _free_spot(p, i, x, z + 1.0, 0.5) or Infirmary.covers(p, i, x, z + 0.4, 0.4) or Infirmary.covers(p, i, x, z + 1.6, 0.4):
					continue
				_hammock(g, Vector3(x, lo + 1.15, z), Vector3(x, lo + 1.15, z + 2.0), 0.75, 0.36, C_CLOTH)
				for zz: float in [z, z + 2.0]:
					g.cyl(Vector3(x, lo + 1.15, zz), Vector3(x, hi - 0.15, zz), 0.012, 0.012, C_ROPE, 3)
				_obst(cx, i, x, z + 1.0, 0.4)
		# Ghế dài ngồi nghỉ cạnh lối giữa (chỗ nào đủ rộng, không chắn thang / cửa / cột).
		for sx2: float in [1.0, -1.0]:
			var bx := 1.35 * sx2
			if hw * 0.62 > 2.1 and _free_spot(p, i, bx, z + 1.0, 0.5):
				g.box(Vector3(bx, lo + 0.43, z + 1.0), Vector3(0.34, 0.07, 1.1), Color(0.38, 0.27, 0.17))
				for leg: float in [0.45, -0.45]:
					g.box(Vector3(bx, lo + 0.2, z + 1.0 + leg), Vector3(0.26, 0.40, 0.07), Color(0.30, 0.21, 0.13))
				_obst(cx, i, bx, z + 0.7, 0.15)
				_obst(cx, i, bx, z + 1.3, 0.15)
				for along: float in [0.27, -0.27]:
					_seat(cx, i, "rest", bx, z + 1.0 + along, -sx2)
		# Rương đồ cá nhân dưới võng ngoài cùng
		for sx: float in [1.0, -1.0]:
			if hw > 1.7 and _free_spot(p, i, (hw - 0.25) * sx, z + 0.4, 0.35):
				kit.put("chest", Vector3((hw - 0.2) * sx, lo, z + 0.4), -PI * 0.5 * sx, 0.42)
				_obst(cx, i, (hw - 0.2) * sx, z + 0.4, 0.35)
		z += 2.7


## Một chỗ ngồi thật trên ghế: bench_x = tâm mặt ghế, face = hướng người ngồi quay mặt (+1 ra mạn phải, -1 mạn trái).
## seat = chỗ đặt chân khi ngồi (hông lùi sau chân 0,33 m), near = chỗ đứng trước khi ngồi xuống (phía lối đi).
static func _seat(cx: Dictionary, i: int, kind: String, bench_x: float, z: float, face: float) -> void:
	var y := ShipLayout.level_y(cx.p, i)
	cx.out.seats.append({
		"kind": kind, "level": i, "yaw": face * PI * 0.5,
		"seat": Vector3(bench_x + face * 0.33, y, z),
		"near": Vector3(bench_x - face * 0.55 if kind == "eat" else bench_x + face * 0.62, y, z),
	})


static func _room_kho(cx: Dictionary, i: int, r: Dictionary, rng: RandomNumberGenerator) -> void:
	var p: Dictionary = cx.p
	var kit: Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var models := ["barrel", "crate", "crate-bottles", "barrel", "crate"]
	var z: float = float(r.z0) + 0.7
	while z < float(r.z1) - 0.6:
		var hw := ShipLayout.hold_half_width(p, z, i)
		var xs: Array = [hw - 0.35, -(hw - 0.35)]
		if hw > 3.8:
			xs.append_array([hw * 0.48, -hw * 0.48])
		for x: float in xs:
			if absf(x) < 1.0 or rng.randf() < 0.2 or not _free_spot(p, i, x, z, 0.45):
				continue
			var m: String = models[rng.randi() % models.size()]
			var sc := rng.randf_range(0.55, 0.68)
			kit.put(m, Vector3(x, lo, z), rng.randf() * TAU, sc)
			_obst(cx, i, x, z, 0.45)
			# Chỉ chồng lên hòm nắp phẳng: hòm chai có cổ chai nhô lên, chồng là xuyên nhau.
			if m != "barrel" and rng.randf() < 0.5 and m == "crate":
				kit.put("crate", Vector3(x, lo + 0.77 * sc, z), rng.randf() * TAU, sc * 0.85)
		z += 1.25


static func _room_thuoc_sung(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.hold_det
	var kit: Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var z: float = float(r.z0) + 0.6
	while z < float(r.z1) - 0.5:
		var hw := ShipLayout.hold_half_width(p, z, i)
		for sx: float in [1.0, -1.0]:
			var x := (hw - 0.3) * sx
			if absf(x) < 0.9 or not _free_spot(p, i, x, z, 0.4):
				continue
			for k in 2:
				_barrel(g, Vector3(x, lo + k * 0.47, z), 0.55)
				g.cyl(Vector3(x, lo + k * 0.47 + 0.20, z), Vector3(x, lo + k * 0.47 + 0.27, z), 0.19, 0.19, Color(0.62, 0.10, 0.07), 10)
			_obst(cx, i, x, z, 0.35)
		z += 0.8
	# Đạn pháo xếp đống
	for k in 4:
		var zb: float = float(r.z1) - 0.7
		if _free_spot(p, i, -1.1 + k * 0.22, zb, 0.15):
			kit.put("cannon-ball", Vector3(-1.1 + k * 0.22, lo + 0.11, zb), 0.0, 0.34)


static func _room_bep(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.hold_det
	var gl: Geo = cx.hold_glass
	var kit: Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var hi := _ceil_y(p, i)
	var zs: float = float(r.z0) + 1.3
	var hw := ShipLayout.hold_half_width(p, zs, i)
	# Bếp lò gạch sát mạn trái, ống khói lên trần
	var x := -(hw - 0.65)
	if _free_spot(p, i, x, zs, 0.6):
		g.box(Vector3(x, lo + 0.45, zs), Vector3(1.0, 0.9, 1.1), Color(0.50, 0.24, 0.17))
		g.box(Vector3(x, lo + 0.93, zs), Vector3(1.08, 0.08, 1.18), C_IRON)
		gl.box(Vector3(x + 0.505, lo + 0.38, zs), Vector3(0.02, 0.28, 0.42), Color(1.0, 0.48, 0.12))
		g.cyl(Vector3(x, lo + 0.97, zs), Vector3(x, hi, zs), 0.11, 0.11, C_IRON, 8)
		g.cyl(Vector3(x + 0.18, lo + 0.97, zs + 0.24), Vector3(x + 0.18, lo + 1.24, zs + 0.24), 0.2, 0.23, C_IRON, 10, true)
		_obst(cx, i, x, zs, 0.65)
		_lantern(cx, Vector3(x + 0.9, lo + 1.0, zs), lo + 1.15, Color(1.0, 0.45, 0.15), 1.4)
	# Bàn ăn dài với ghế băng, xếp dọc hai mạn
	var z: float = float(r.z0) + 1.3
	while z < float(r.z1) - 1.0:
		for sd: float in [1.0, -1.0]:
			var tx := (ShipLayout.hold_half_width(p, z, i) - 1.1) * sd
			if absf(tx) < 1.1 or not _free_spot(p, i, tx, z, 0.9):
				continue
			g.box(Vector3(tx, lo + 0.75, z), Vector3(0.8, 0.07, 1.7), col.wale.lightened(0.18))
			for sz: float in [0.75, -0.75]:
				g.box(Vector3(tx, lo + 0.36, z + sz), Vector3(0.6, 0.72, 0.08), col.wale)
			for sx: float in [0.62, -0.62]:
				g.box(Vector3(tx + sx, lo + 0.43, z), Vector3(0.30, 0.07, 1.6), col.wale.lightened(0.08))
				for leg: float in [0.65, -0.65]:
					g.box(Vector3(tx + sx, lo + 0.2, z + leg), Vector3(0.22, 0.40, 0.07), col.wale)
			# Hai chỗ ngồi ăn trên ghế băng phía lối đi.
			for along: float in [0.42, -0.42]:
				_seat(cx, i, "eat", tx - sd * 0.62, z + along, sd)
			kit.put("bottle", Vector3(tx, lo + 0.79, z + 0.3), 0.0, 0.4)
			g.cyl(Vector3(tx - 0.15, lo + 0.79, z - 0.4), Vector3(tx - 0.15, lo + 0.83, z - 0.4), 0.1, 0.13, C_BRASS, 8, true)
			_obst(cx, i, tx, z - 0.45, 0.55)
			_obst(cx, i, tx, z + 0.45, 0.55)
		z += 2.8
	# Thùng nước, thùng lương ở cuối bếp
	for k in 3:
		var zb := float(r.z1) - 0.7
		var bx := (k - 1) * 0.62
		if _free_spot(p, i, bx, zb, 0.35):
			_barrel(g, Vector3(bx, lo, zb), 0.85)
			_obst(cx, i, bx, zb, 0.35)


static func _bars(cx: Dictionary, i: int, a: Vector3, b: Vector3, h: float) -> void:
	var g: Geo = cx.hold_det
	var n := maxi(2, int(a.distance_to(b) / 0.17))
	for k in n + 1:
		var q := a.lerp(b, k / float(n))
		g.cyl(q, q + Vector3(0, h, 0), 0.016, 0.016, C_IRON, 4)
	for hy: float in [0.08, h * 0.55, h - 0.04]:
		g.cyl(a + Vector3(0, hy, 0), b + Vector3(0, hy, 0), 0.03, 0.03, C_IRON, 4)
	var m := maxi(1, int(ceil(a.distance_to(b) / 0.4)))
	for k in m + 1:
		var q2 := a.lerp(b, k / float(m))
		_obst(cx, i, q2.x, q2.z, 0.15)


## Buồng giam: xà lim song sắt dọc hai mạn.
static func _room_giam(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.hold_det
	var col: Dictionary = cx.col
	var lo := ShipLayout.level_y(p, i)
	var h := minf(2.4, _ceil_y(p, i) - lo)
	var z: float = float(r.z0) + 1.0
	while z + 1.8 < float(r.z1) - 0.3:
		var hw := minf(ShipLayout.hold_half_width(p, z, i), ShipLayout.hold_half_width(p, z + 1.8, i))
		var inner := maxf(1.1, hw - 1.6)
		for sx: float in [1.0, -1.0]:
			if hw - inner < 0.8 or not _free_spot(p, i, (inner + 0.6) * sx, z + 0.9, 0.9):
				continue
			_bars(cx, i, Vector3(inner * sx, lo, z), Vector3(inner * sx, lo, z + 1.8), h)
			for zz: float in [z, z + 1.8]:
				_bars(cx, i, Vector3(inner * sx, lo, zz), Vector3(hw * sx, lo, zz), h)
			g.box(Vector3((hw - 0.3) * sx, lo + 0.25, z + 0.9), Vector3(0.55, 0.1, 1.4), col.wale.lightened(0.1))
			for k in 2:
				cx.out.cells.append({"pos": Vector3((inner + 0.45) * sx, lo, z + 0.55 + 0.7 * k), "yaw": -sx * PI * 0.5, "level": i})
		z += 2.0


## Lồng giam nhỏ trong kho của tàu một tầng (giam 2 người).
static func _small_cage(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	# Giường bệnh đã xếp trước. Lượt đầu chừa rộng như mọi đồ khác; tàu tí hon không còn chỗ thì lượt hai chỉ
	# cần mạn trái (mạn phải là cầu thang) không đè lên giường: cột giữa khoang không chạm xà lim sát vách.
	for loose: bool in [false, true]:
		for sx: float in ([-1.0] if loose else [-1.0, 1.0]):
			var z: float = float(r.z1) - 2.0
			while z > float(r.z0) + (0.15 if loose else 0.3):
				var hw := minf(ShipLayout.hold_half_width(p, z, i), ShipLayout.hold_half_width(p, z + 1.3, i))
				var x := (hw - 0.55) * sx
				var free := false
				if loose:
					free = not Infirmary.covers(p, i, x, z + 0.4, 0.4) and not Infirmary.covers(p, i, x, z + 0.9, 0.4)
				else:
					free = _free_spot(p, i, x, z + 0.65, 0.7)
				if hw - 1.1 > 0.8 and free:
					_cage(cx, i, z, sx, hw)
					return
				z -= 0.2


static func _cage(cx: Dictionary, i: int, z: float, sx: float, hw: float) -> void:
	var p: Dictionary = cx.p
	var lo := ShipLayout.level_y(p, i)
	var h := minf(2.0, _ceil_y(p, i) - lo)
	var inner := hw - 1.1
	_bars(cx, i, Vector3(inner * sx, lo, z), Vector3(inner * sx, lo, z + 1.3), h)
	for zz: float in [z, z + 1.3]:
		_bars(cx, i, Vector3(inner * sx, lo, zz), Vector3(hw * sx, lo, zz), h)
	for k in 2:
		cx.out.cells.append({"pos": Vector3((inner + 0.5) * sx, lo, z + 0.35 + 0.6 * k), "yaw": -sx * PI * 0.5, "level": i})


static func _room_phao(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.hold_det
	var kit: Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var z: float = float(r.z0) + 1.0
	while z < float(r.z1) - 1.0:
		var x := ShipLayout.hold_half_width(p, z, i) * 0.30
		if x > 0.9 and _free_spot(p, i, x, z, 0.4):
			for k in 3:
				kit.put("cannon-ball", Vector3(x + (k - 1) * 0.22, lo + 0.11, z), 0.0, 0.34)
			_obst(cx, i, x, z, 0.3)
			_coil(g, Vector3(-x, lo, z))
		z += 3.5


## Cabin thuyền trưởng ở đuôi: bàn hải đồ, giường, rương, cửa sổ đuôi.
static func _room_cabin(cx: Dictionary, i: int, r: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var g: Geo = cx.hold_det
	var gl: Geo = cx.hold_glass
	var kit: Kit = cx.hold_kit
	var lo := ShipLayout.level_y(p, i)
	var z0: float = r.z0
	var z1: float = r.z1
	var zt: float = lerpf(z0, z1, 0.42)
	var tw := minf(1.5, ShipLayout.hold_half_width(p, zt, i) * 0.6)
	g.box(Vector3(0, lo + 0.008, zt), Vector3(tw * 1.9, 0.012, 2.2), Color(0.42, 0.09, 0.09))
	g.box(Vector3(0, lo + 0.019, zt), Vector3(tw * 1.6, 0.012, 1.9), Color(0.55, 0.14, 0.10))
	g.box(Vector3(0, lo + 0.78, zt), Vector3(tw, 0.07, 0.85), col.wale.lightened(0.18))
	for sx: float in [1.0, -1.0]:
		for sz: float in [1.0, -1.0]:
			g.box(Vector3((tw * 0.5 - 0.08) * sx, lo + 0.37, zt + 0.34 * sz), Vector3(0.08, 0.74, 0.08), col.wale)
	g.box(Vector3(-tw * 0.10, lo + 0.82, zt), Vector3(tw * 0.6, 0.012, 0.55), Color(0.88, 0.80, 0.60))
	for a: float in [0.78, -0.78]:
		g.box(Vector3(-tw * 0.20, lo + 0.83, zt + 0.05), Vector3(0.16, 0.01, 0.03), Color(0.7, 0.1, 0.08), Basis(Vector3.UP, a))
	g.cyl(Vector3(tw * 0.34, lo + 0.815, zt - 0.2), Vector3(tw * 0.34, lo + 0.96, zt - 0.2), 0.025, 0.025, Color(0.9, 0.88, 0.8), 5)
	gl.box(Vector3(tw * 0.34, lo + 1.0, zt - 0.2), Vector3(0.035, 0.07, 0.035), C_GLASS)
	kit.put("bottle", Vector3(tw * 0.30, lo + 0.815, zt + 0.22), 0.0, 0.42)
	_obst(cx, i, 0.0, zt, maxf(tw * 0.5, 0.5))
	CabinDecor.hold_room(cx, i, lo, z0, zt, tw)
	# Giường bên trái, rương bên phải, sát vách đuôi
	var zk: float = z1 - 1.6
	var hwk := minf(ShipLayout.hold_half_width(p, zk + 0.9, i), ShipLayout.hold_half_width(p, zk - 0.9, i))
	var bx := -(hwk - 0.45)
	g.box(Vector3(bx, lo + 0.25, zk), Vector3(0.80, 0.50, 1.95), col.wale)
	g.box(Vector3(bx, lo + 0.53, zk + 0.15), Vector3(0.74, 0.08, 1.55), Color(0.50, 0.12, 0.10))
	g.box(Vector3(bx, lo + 0.56, zk - 0.78), Vector3(0.60, 0.10, 0.34), Color(0.90, 0.88, 0.82))
	for oz: float in [-0.55, 0.55]:
		_obst(cx, i, bx, zk + oz, 0.45)
	cx.out["bed"] = Vector3(bx, lo, zk)
	kit.put("chest", Vector3(hwk - 0.4, lo, zk), -PI * 0.5, 0.60)
	_obst(cx, i, hwk - 0.4, zk, 0.5)
	# Cửa sổ đuôi nhìn từ trong
	var zc := z1 - 0.04
	var hwi := half_breadth(p, ShipLayout.t_of(p, zc), lo + 1.4) - 0.3
	if hwi > 0.6:
		var cnt := 3 if float(p.L) < 30.0 else 5
		for k in cnt:
			var x: float = lerpf(-hwi * 0.68, hwi * 0.68, k / float(cnt - 1))
			gl.box(Vector3(x, lo + 1.45, zc - 0.03), Vector3(hwi * 1.5 / cnt * 0.78, 0.70, 0.03), C_SKYLIGHT)
			g.box(Vector3(x, lo + 1.45, zc - 0.05), Vector3(0.04, 0.70, 0.03), col.wale)
			g.box(Vector3(x, lo + 1.45, zc - 0.05), Vector3(hwi * 1.5 / cnt * 0.78, 0.04, 0.03), col.wale)
		g.box(Vector3(0, lo + 1.03, zc - 0.10), Vector3(hwi * 1.7, 0.07, 0.22), col.wale)


## Ghế tựa nhỏ quay mặt theo hướng face (vector đơn vị trên mặt phẳng).
static func _chair(g: Geo, base: Vector3, face: Vector3, col: Color) -> void:
	var yaw := atan2(face.x, face.z)
	var bs := Basis(Vector3.UP, yaw)
	g.box(base + Vector3(0, 0.46, 0), Vector3(0.44, 0.06, 0.42), col, bs)
	for lx: float in [0.18, -0.18]:
		for lz: float in [0.17, -0.17]:
			g.box(base + bs * Vector3(lx, 0.22, lz), Vector3(0.05, 0.44, 0.05), col.darkened(0.2), bs)
	g.box(base + bs * Vector3(0, 0.78, -0.19), Vector3(0.42, 0.58, 0.05), col, bs)


## Khoang thuyền trưởng dưới lầu lái (chỉ tàu đủ cao, xem ShipLayout.cabin): sàn, vách lót, xà trần,
## vách trước có khung cửa, vách đuôi có cửa sổ và ghế dài, bàn ăn, bàn hải đồ, giường, rương, bàn viết,
## tủ sách, đèn lồng. Gộp vào mesh khoang (ẩn khi camera ở xa), vật cản ghi ở obstacles_hold với level 0.
static func _build_cabin(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var cab := ShipLayout.cabin(p)
	if cab.is_empty():
		return
	var col: Dictionary = cx.col
	var g: Geo = cx.hold_det
	var gl: Geo = cx.hold_glass
	var kit: Kit = cx.hold_kit
	var lo: float = cab.y
	var z0: float = cab.z0
	var z1: float = cab.z1
	var lc := z1 - z0
	var panel := Color(0.56, 0.40, 0.25)
	var fw := Color(0.34, 0.20, 0.12)            # gỗ gụ cho đồ đạc
	var trim := Color(0.55, 0.36, 0.20)
	var ceil_at := func(z: float) -> float: return deck_y(p, ShipLayout.t_of(p, z)) - 0.01
	# Sàn ván + thảm
	_planks(p, g, lo + 0.004, z0 + 0.02, z1, {}, C_FLOOR.lightened(0.06))
	# Vách lót hai bên, sườn, xà trần, nẹp ngang tầm hông
	var cnt := maxi(6, int(lc / 1.1))
	var prev: Array = []
	for k in cnt + 1:
		var z := lerpf(z0 + 0.02, z1, k / float(cnt))
		var t := ShipLayout.t_of(p, z)
		var hi: float = ceil_at.call(z)
		var cur: Array = []
		for y: float in _lining_rows(p, t, lo, hi):
			cur.append(Vector3(_lining_x(p, t, y), y, z))
		if not prev.is_empty():
			for r in cur.size() - 1:
				var wc: Color = panel.darkened(0.04 * (r % 3))
				for sx: float in [1.0, -1.0]:
					var m := Vector3(sx, 1, 1)
					# Thứ tự đỉnh quyết định pháp tuyến: hai mạn đều phải quay vào trong, không thì một bên đen kịt.
					if sx > 0.0:
						g.quad((prev[r] as Vector3) * m, (prev[r + 1] as Vector3) * m, (cur[r + 1] as Vector3) * m, (cur[r] as Vector3) * m, wc)
					else:
						g.quad((prev[r] as Vector3) * m, (cur[r] as Vector3) * m, (cur[r + 1] as Vector3) * m, (prev[r + 1] as Vector3) * m, wc)
			var zm := (z + float((prev[0] as Vector3).z)) * 0.5
			var tm := ShipLayout.t_of(p, zm)
			for sx2: float in [1.0, -1.0]:
				g.box(Vector3((_lining_x(p, tm, lo + 0.95) - 0.025) * sx2, lo + 0.95, zm), Vector3(0.05, 0.07, z - float((prev[0] as Vector3).z) + 0.01), trim)
				g.box(Vector3((_lining_x(p, tm, lo + 0.08) - 0.03) * sx2, lo + 0.08, zm), Vector3(0.06, 0.16, z - float((prev[0] as Vector3).z) + 0.01), fw)
		if k % 2 == 1 or k == cnt:
			var bw := _lining_x(p, t, hi) - 0.03
			g.box(Vector3(0, hi - 0.08, z), Vector3(bw * 2.0, 0.15, 0.17), C_INNER.darkened(0.25))
			for sx3: float in [1.0, -1.0]:
				for r2 in cur.size() - 1:
					var pa: Vector3 = (cur[r2] as Vector3) * Vector3(sx3, 1, 1) - Vector3(0.05 * sx3, 0, 0)
					var pb: Vector3 = (cur[r2 + 1] as Vector3) * Vector3(sx3, 1, 1) - Vector3(0.05 * sx3, 0, 0)
					g.cyl(pa, pb, 0.06, 0.06, C_INNER.darkened(0.3), 4)
		prev = cur
	# Vách trước nhìn từ trong: kín từ sàn tới ngưỡng, chừa khung cửa, khung cửa gỗ sáng.
	var zf := z0 + 0.025
	var tf := ShipLayout.t_of(p, zf)
	var hf: float = float(ceil_at.call(zf)) + 0.01      # sát mặt dưới lầu lái, không để khe hở thấy nẹp vàng phía ngoài
	var dw: float = cab.door
	var sill: float = cab.sill
	var top: float = cab.top
	var ys := _lining_rows(p, tf, lo, hf)
	for r3 in ys.size() - 1:
		var xa := _lining_x(p, tf, ys[r3])
		var xb := _lining_x(p, tf, ys[r3 + 1])
		for sx4: float in [1.0, -1.0]:
			if sx4 > 0.0:
				g.quad(Vector3(dw, ys[r3], zf), Vector3(dw, ys[r3 + 1], zf), Vector3(xb, ys[r3 + 1], zf), Vector3(xa, ys[r3], zf), panel.darkened(0.08))
			else:
				g.quad(Vector3(-dw, ys[r3], zf), Vector3(-xa, ys[r3], zf), Vector3(-xb, ys[r3 + 1], zf), Vector3(-dw, ys[r3 + 1], zf), panel.darkened(0.08))
	g.quad(Vector3(-dw, lo, zf), Vector3(-dw, sill, zf), Vector3(dw, sill, zf), Vector3(dw, lo, zf), panel.darkened(0.08))
	g.quad(Vector3(-dw, top, zf), Vector3(-dw, hf, zf), Vector3(dw, hf, zf), Vector3(dw, top, zf), panel.darkened(0.08))
	for sx5: float in [1.0, -1.0]:
		g.box(Vector3((dw + 0.05) * sx5, (lo + top) * 0.5, zf + 0.03), Vector3(0.10, top - lo, 0.06), trim)
	g.box(Vector3(0, top + 0.05, zf + 0.03), Vector3(dw * 2.0 + 0.2, 0.10, 0.06), trim)
	g.box(Vector3(0, (lo + sill) * 0.5, zf + 0.03), Vector3(dw * 2.0, sill - lo, 0.06), fw)
	# Vách đuôi + cửa sổ (đúng các hàng cửa sổ ở đuôi tàu) + ghế dài dưới cửa sổ
	var tb := ShipLayout.t_of(p, z1)
	var hb: float = ceil_at.call(z1)
	var yb := _lining_rows(p, tb, lo, hb)
	for r4 in yb.size() - 1:
		var x0b := _lining_x(p, tb, yb[r4])
		var x1b := _lining_x(p, tb, yb[r4 + 1])
		g.quad(Vector3(-x0b, yb[r4], z1), Vector3(x0b, yb[r4], z1), Vector3(x1b, yb[r4 + 1], z1), Vector3(-x1b, yb[r4 + 1], z1), panel.darkened(0.1))
	var count := 3 if float(p.L) < 30.0 else 5
	for ry: float in cx.get("stern_rows", []):
		if ry + 0.42 > hb - 0.1:
			continue
		var hwi := _lining_x(p, tb, ry) - 0.15
		var ww := hwi * 1.5 / count * 0.78
		for i in count:
			var x: float = lerpf(-hwi * 0.68, hwi * 0.68, i / float(count - 1))
			gl.box(Vector3(x, ry, z1 - 0.02), Vector3(ww, 0.70, 0.02), C_SKYLIGHT)
			g.box(Vector3(x, ry, z1 - 0.04), Vector3(0.04, 0.70, 0.03), fw)
			g.box(Vector3(x, ry, z1 - 0.04), Vector3(ww, 0.04, 0.03), fw)
			for ex: float in [-0.5, 0.5]:
				g.box(Vector3(x + ex * (ww + 0.06), ry, z1 - 0.05), Vector3(0.06, 0.82, 0.06), trim)
			g.box(Vector3(x, ry + 0.41, z1 - 0.05), Vector3(ww + 0.12, 0.06, 0.06), trim)
		g.box(Vector3(0, ry - 0.42, z1 - 0.09), Vector3(hwi * 1.85, 0.06, 0.16), trim)
	var bench_w := _lining_x(p, tb, lo + 0.45) - 0.1
	g.box(Vector3(0, lo + 0.44, z1 - 0.25), Vector3(bench_w * 2.0, 0.08, 0.48), fw.lightened(0.18))
	g.box(Vector3(0, lo + 0.2, z1 - 0.47), Vector3(bench_w * 2.0, 0.40, 0.04), fw)
	g.box(Vector3(0, lo + 0.49, z1 - 0.25), Vector3(bench_w * 1.9, 0.04, 0.42), Color(0.50, 0.12, 0.10))
	# Chân cột buồm lái xuyên qua khoang: đai đồng ở sàn và trần
	for mz: float in p.get("mast_z", []):
		if mz > z0 + 0.3 and mz < z1 - 0.3:
			var mr: float = cx.mast_r
			g.cyl(Vector3(0, lo, mz), Vector3(0, lo + 0.12, mz), mr + 0.10, mr + 0.06, fw, 10, true)
			g.cyl(Vector3(0, lo + 1.2, mz), Vector3(0, lo + 1.26, mz), mr + 0.02, mr + 0.02, C_BRASS, 10)
			g.cyl(Vector3(0, float(ceil_at.call(mz)) - 0.2, mz), Vector3(0, float(ceil_at.call(mz)), mz), mr + 0.05, mr + 0.12, fw, 10, true)
			_obst(cx, 0, 0.0, mz, mr + 0.12)
	# Bàn ăn dài giữa khoang, ghế hai bên
	var zd := z0 + lc * 0.40
	var tl := clampf(lc * 0.2, 2.0, 3.4)
	# Thảm hai lớp: mặt trên cách sàn ván và cách nhau ≥ 1 cm (khỏi đè hình).
	g.box(Vector3(0, lo + 0.011, zd), Vector3(2.9, 0.012, tl + 1.6), Color(0.45, 0.10, 0.09))
	g.box(Vector3(0, lo + 0.022, zd), Vector3(2.5, 0.012, tl + 1.2), Color(0.60, 0.42, 0.18))
	g.box(Vector3(0, lo + 0.76, zd), Vector3(1.05, 0.06, tl), trim)
	for sz: float in [1.0, -1.0]:
		for sx6: float in [1.0, -1.0]:
			g.box(Vector3(0.42 * sx6, lo + 0.37, zd + (tl * 0.5 - 0.12) * sz), Vector3(0.07, 0.74, 0.07), fw)
	var nch := maxi(2, int(tl / 0.75))
	for c in nch:
		var cz := zd + lerpf(-tl * 0.5 + 0.4, tl * 0.5 - 0.4, c / float(maxi(1, nch - 1)))
		for sx7: float in [1.0, -1.0]:
			_chair(g, Vector3(0.82 * sx7, lo, cz), Vector3(-sx7, 0, 0), fw.lightened(0.1))
		kit.put("bottle", Vector3(0.15 * (1.0 if c % 2 == 0 else -1.0), lo + 0.79, cz), 0.0, 0.36)
		g.cyl(Vector3(-0.2, lo + 0.79, cz + 0.2), Vector3(-0.2, lo + 0.81, cz + 0.2), 0.12, 0.13, C_BRASS, 8, true)
	for oz in range(0, int(tl / 0.7) + 1):
		_obst(cx, 0, 0.0, zd - tl * 0.5 + 0.15 + oz * 0.7, 0.95)
	# Bàn hải đồ: hải đồ trải, compa, nến, quả địa cầu cạnh bàn
	var zc := z0 + lc * 0.66
	g.box(Vector3(0, lo + 0.86, zc), Vector3(1.6, 0.07, 1.05), fw.lightened(0.2))
	g.box(Vector3(0, lo + 0.42, zc), Vector3(1.3, 0.8, 0.75), fw)
	g.box(Vector3(-0.1, lo + 0.9, zc), Vector3(1.15, 0.01, 0.78), Color(0.88, 0.80, 0.60))
	for a: float in [0.6, -0.6]:
		g.box(Vector3(-0.3, lo + 0.91, zc + 0.05), Vector3(0.18, 0.01, 0.025), C_BRASS, Basis(Vector3.UP, a))
	g.box(Vector3(0.25, lo + 0.91, zc - 0.15), Vector3(0.30, 0.01, 0.012), C_DARK, Basis(Vector3.UP, 0.4))
	g.cyl(Vector3(0.6, lo + 0.895, zc - 0.3), Vector3(0.6, lo + 1.05, zc - 0.3), 0.03, 0.03, Color(0.92, 0.9, 0.82), 6)
	gl.box(Vector3(0.6, lo + 1.09, zc - 0.3), Vector3(0.04, 0.08, 0.04), C_GLASS)
	var gp := Vector3(1.25, lo, zc + 0.2)
	g.cyl(gp, gp + Vector3(0, 0.75, 0), 0.05, 0.05, fw, 6)
	g.cyl(gp + Vector3(0, 0.0, 0), gp + Vector3(0, 0.05, 0), 0.25, 0.25, fw, 8, true)
	g.ring(gp + Vector3(0, 1.0, 0), Vector3.RIGHT, Vector3.UP, 0.27, 0.018, C_BRASS, 14)
	g.ring(gp + Vector3(0, 1.0, 0), Vector3.RIGHT, Vector3.BACK, 0.27, 0.014, C_BRASS, 14)
	for band in 8:
		var a0 := -PI * 0.5 + PI * band / 8.0
		var a1 := -PI * 0.5 + PI * (band + 1) / 8.0
		var gc := Color(0.62, 0.55, 0.35) if band % 3 == 1 else Color(0.30, 0.45, 0.55)
		g.cyl(gp + Vector3(0, 1.0 + sin(a0) * 0.24, 0), gp + Vector3(0, 1.0 + sin(a1) * 0.24, 0), cos(a0) * 0.24, cos(a1) * 0.24, gc, 12, false, true)
	_chair(g, Vector3(0, lo, zc + 0.85), Vector3(0, 0, -1), fw.lightened(0.1))
	_obst(cx, 0, 0.0, zc, 0.85)
	_obst(cx, 0, 1.25, zc + 0.2, 0.3)
	# Giường có màn (mạn trái, sát đuôi) + rương cuối giường
	var zk := z1 - 0.8 - 1.35
	var hwk := minf(ShipLayout.cabin_half(p, zk - 1.0), ShipLayout.cabin_half(p, zk + 1.0)) + 0.3
	var bx := -(hwk - 0.55)
	g.box(Vector3(bx, lo + 0.25, zk), Vector3(1.0, 0.50, 2.0), fw)
	g.box(Vector3(bx, lo + 0.54, zk + 0.12), Vector3(0.94, 0.09, 1.6), Color(0.46, 0.12, 0.12))
	g.box(Vector3(bx, lo + 0.58, zk - 0.78), Vector3(0.70, 0.12, 0.34), Color(0.92, 0.90, 0.84))
	for px: float in [-0.46, 0.46]:
		for pz: float in [-0.96, 0.96]:
			g.box(Vector3(bx + px, lo + 0.95, zk + pz), Vector3(0.07, 1.9, 0.07), fw.darkened(0.1))
	g.box(Vector3(bx, lo + 1.92, zk), Vector3(1.04, 0.07, 2.04), fw.darkened(0.1))
	# Màn buộc gọn vào cọc phía chân (buông cả tấm thì che mất người nằm, leo lên giường phải xuyên qua).
	g.box(Vector3(bx + 0.47, lo + 1.45, zk + 0.84), Vector3(0.05, 0.9, 0.16), Color(0.55, 0.14, 0.12))
	g.box(Vector3(bx + 0.47, lo + 1.30, zk + 0.84), Vector3(0.08, 0.06, 0.20), C_BRASS)
	cx.out["cabin_bed"] = Vector3(bx, lo, zk)
	for oz2: float in [-0.6, 0.0, 0.6]:
		_obst(cx, 0, bx, zk + oz2, 0.5)
	kit.put("chest", Vector3(bx, lo, zk - 1.45), 0.0, 0.62)
	_obst(cx, 0, bx, zk - 1.45, 0.45)
	# Bàn viết (mạn phải, sát đuôi): sổ, lọ mực, đèn
	var zw := z1 - 0.8 - 1.2
	var wx := ShipLayout.cabin_half(p, zw) + 0.3 - 0.45
	g.box(Vector3(wx, lo + 0.76, zw), Vector3(0.75, 0.06, 1.3), trim)
	g.box(Vector3(wx + 0.05, lo + 0.37, zw), Vector3(0.6, 0.74, 1.2), fw)
	g.box(Vector3(wx - 0.05, lo + 0.80, zw + 0.2), Vector3(0.28, 0.03, 0.36), Color(0.35, 0.18, 0.12))
	g.box(Vector3(wx - 0.05, lo + 0.815, zw + 0.2), Vector3(0.26, 0.01, 0.30), Color(0.88, 0.84, 0.70))
	g.cyl(Vector3(wx, lo + 0.79, zw - 0.25), Vector3(wx, lo + 0.86, zw - 0.25), 0.04, 0.035, C_DARK, 6, true)
	_chair(g, Vector3(wx - 0.75, lo, zw), Vector3(1, 0, 0), fw.lightened(0.1))
	_obst(cx, 0, wx, zw, 0.55)
	# Tủ sách (mạn phải, giữa khoang) và tủ rượu (mạn trái)
	var zs := z0 + lc * 0.66
	for sx8: float in [1.0, -1.0]:
		var hx2 := ShipLayout.cabin_half(p, zs) + 0.3
		var cxp := (hx2 - 0.28) * sx8
		# Tủ rỗng: hậu, hai hông, nóc, đế; các ngăn để sách / chai.
		g.box(Vector3(cxp + 0.2 * sx8, lo + 0.9, zs), Vector3(0.04, 1.8, 1.3), fw.darkened(0.2))
		for ez: float in [-0.63, 0.63]:
			g.box(Vector3(cxp, lo + 0.9, zs + ez), Vector3(0.45, 1.8, 0.05), fw)
		g.box(Vector3(cxp, lo + 1.81, zs), Vector3(0.5, 0.06, 1.38), trim)
		g.box(Vector3(cxp, lo + 0.06, zs), Vector3(0.45, 0.12, 1.3), fw)
		for sh in 4:
			var shy := lo + 0.25 + sh * 0.45
			g.box(Vector3(cxp, shy - 0.02, zs), Vector3(0.42, 0.04, 1.24), fw.lightened(0.15))
			if sh == 3:
				continue
			if sx8 > 0.0:
				for bk in 7:
					var bc := Color.from_hsv(fmod(0.05 + bk * 0.13 + sh * 0.31, 1.0), 0.55, 0.42)
					var bh := 0.30 - 0.03 * (bk % 3)
					g.box(Vector3(cxp + 0.02 * sx8, shy + bh * 0.5, zs - 0.47 + bk * 0.155), Vector3(0.26, bh, 0.11), bc)
			else:
				for bt in 3:
					kit.put("bottle", Vector3(cxp, shy, zs - 0.4 + bt * 0.4), 0.0, 0.34)
		_obst(cx, 0, cxp, zs - 0.35, 0.35)
		_obst(cx, 0, cxp, zs + 0.35, 0.35)
	# Đèn lồng treo xà trần
	var lamps := maxi(2, int(round(lc / 6.0)))
	for k2 in lamps:
		var lz := z0 + lc * (k2 + 0.5) / lamps
		var lch: float = ceil_at.call(lz)
		_lantern(cx, Vector3(0.9 * (1.0 if k2 % 2 == 0 else -1.0), lch - 0.42, lz), lch, Color(1.0, 0.74, 0.45), 2.6)
	CabinDecor.cabin(cx, lo, z0, z1, ceil_at)


## AG5: việc dựng khoang chia thành từng bước (mỗi bước chạy trọn, không giữ biến nào giữa hai bước ngoài cx), để
## prepare() rải ra nhiều khung; dựng một mạch thì chạy hết theo đúng thứ tự này.
static func _hold_steps(cx: Dictionary) -> Array:
	var p: Dictionary = cx.p
	var rng := RandomNumberGenerator.new()
	rng.seed = int(float(p.L) * 100.0)
	var out: Array = []
	for i in range(1, int(p.n) + 1):
		out.append(_hold_level.bind(cx, i))
	out.append(_hold_walls.bind(cx))
	for r: Dictionary in ShipLayout.rooms(p):
		out.append(_hold_room.bind(cx, r, rng))
	out.append_array(HoldDecor.steps(cx))
	out.append(_hatch_light.bind(cx))
	return out


## Một tầng dưới boong: sàn, vách lót, sườn, xà trần, thang xuống tầng này.
static func _hold_level(cx: Dictionary, i: int) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.hold_det
	var n: int = p.n
	var stair_list: Array = ShipLayout.stairs(p)
	var lo := ShipLayout.level_y(p, i)
	var hi := _ceil_y(p, i)
	var lr := ShipLayout.level_range(p, i)
	var below: Dictionary = stair_list[i] if i < n else {}
	_planks(p, g, lo, lr.x, lr.y, below, C_FLOOR)
	if i == 1:
		# Trần phẳng dưới boong mũi và lầu lái (ở giữa tàu thì chính mặt boong là trần).
		var za := lr.x
		while za < lr.y - 0.1:
			var zb := minf(za + 1.0, lr.y)
			if deck_y(p, ShipLayout.t_of(p, (za + zb) * 0.5)) - float(p.F) > 0.18:
				_planks(p, g, float(p.F) - 0.06, za, zb, {}, C_INNER.darkened(0.2))
			za = zb
	# Vách lót cong theo thân, sườn tàu và xà trần
	var up: Dictionary = stair_list[i - 1]
	var cnt := maxi(6, int((lr.y - lr.x) / 1.15))
	var prev: Array = []
	for k in cnt + 1:
		var z := lerpf(lr.x, lr.y, k / float(cnt))
		var t := ShipLayout.t_of(p, z)
		var cur: Array = []
		for y: float in _lining_rows(p, t, lo, hi):
			cur.append(Vector3(_lining_x(p, t, y), y, z))
		var rows := cur.size() - 1
		if not prev.is_empty():
			for r in rows:
				var wc: Color = C_INNER.darkened(0.05 * (r % 4))
				for sx: float in [1.0, -1.0]:
					var m := Vector3(sx, 1, 1)
					g.quad((prev[r] as Vector3) * m, (cur[r] as Vector3) * m, (cur[r + 1] as Vector3) * m, (prev[r + 1] as Vector3) * m, wc)
		if k % 2 == 0:
			for sx: float in [1.0, -1.0]:
				for r in rows:
					var pa: Vector3 = (cur[r] as Vector3) * Vector3(sx, 1, 1) - Vector3(0.05 * sx, 0, 0)
					var pb: Vector3 = (cur[r + 1] as Vector3) * Vector3(sx, 1, 1) - Vector3(0.05 * sx, 0, 0)
					g.cyl(pa, pb, 0.07, 0.07, C_INNER.darkened(0.35), 4)
			var bw := _lining_x(p, t, hi) - 0.04
			var beam: Color = C_INNER.darkened(0.3)
			if z > minf(up.z_top, up.z_bot) - 0.1 and z < maxf(up.z_top, up.z_bot) + 0.1:
				# Xà dừng ở mép miệng thang.
				for seg: Array in [[-bw, float(up.x0)], [float(up.x1), bw]]:
					g.box(Vector3((seg[0] + seg[1]) * 0.5, hi - 0.09, z), Vector3(seg[1] - seg[0], 0.15, 0.16), beam)
			else:
				g.box(Vector3(0, hi - 0.09, z), Vector3(bw * 2.0, 0.15, 0.16), beam)
		prev = cur
	# Vách đầu và vách cuối tầng
	for z: float in [lr.x, lr.y]:
		var t := ShipLayout.t_of(p, z)
		var ys := _lining_rows(p, t, lo, hi)
		for r in ys.size() - 1:
			var x0 := _lining_x(p, t, ys[r])
			var x1 := _lining_x(p, t, ys[r + 1])
			g.quad(Vector3(-x0, ys[r], z), Vector3(x0, ys[r], z), Vector3(x1, ys[r + 1], z), Vector3(-x1, ys[r + 1], z), C_INNER.darkened(0.12))
	_hold_stair(cx, up)


static func _hold_walls(cx: Dictionary) -> void:
	for w: Dictionary in ShipLayout.walls(cx.p):
		_bulkhead(cx, w)
	Infirmary.build(cx)


## Đồ đạc và đèn của một khoang. rng dùng chung cho mọi khoang, nên các khoang phải dựng đúng thứ tự.
static func _hold_room(cx: Dictionary, r: Dictionary, rng: RandomNumberGenerator) -> void:
	var p: Dictionary = cx.p
	var n: int = p.n
	var i: int = r.level
	match str(r.kind):
		"ngu":
			_room_ngu(cx, i, r)
		"kho":
			if n == 1:
				_small_cage(cx, i, r)
			_room_kho(cx, i, r, rng)
		"thuoc_sung":
			_room_thuoc_sung(cx, i, r)
		"bep":
			_room_bep(cx, i, r)
		"giam":
			_room_giam(cx, i, r)
		"phao":
			_room_phao(cx, i, r)
		"cabin":
			if ShipLayout.sick_bay(p).is_empty():
				_room_cabin(cx, i, r)
			else:
				SickBay.build(cx)
				return     # khu này tự treo đèn
	# Đèn lồng: mỗi khoang ít nhất một ngọn, khoang dài thì cách nhau ~9 m.
	var length: float = float(r.z1) - float(r.z0)
	var lamps := maxi(1, int(round(length / 9.0)))
	var hi2 := _ceil_y(p, i)
	for k in lamps:
		var z: float = float(r.z0) + length * (k + 0.5) / lamps
		var ly := hi2 - 0.36
		var lx := ShipLayout.hold_half_width(p, z, i) * (0.66 if (k + i) % 2 == 0 else -0.66)
		_lantern(cx, Vector3(lx, ly, z), hi2, Color(1.0, 0.72, 0.42), 3.0)


## Ánh sáng trời lọt qua miệng thang để tầng 1 không tối om.
static func _hatch_light(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var hp := ShipLayout.hatch_pos(p)
	var hs := ShipLayout.hatch_size(p)
	var sky := OmniLight3D.new()
	sky.name = "HatchLight"
	sky.position = Vector3(hp.x, ShipLayout.level_y(p, 1) + 1.9, hp.z + hs.y * 0.5)
	sky.light_color = Color(0.75, 0.85, 1.0)
	sky.light_energy = 1.6
	sky.omni_range = 7.0
	sky.shadow_enabled = false
	sky.distance_fade_enabled = true
	sky.distance_fade_begin = 40.0
	sky.distance_fade_length = 15.0
	(cx.hold as Node3D).add_child(sky)

# =====================================================================
# Màu, lắp ráp
# =====================================================================

static func colors(spec: Dictionary, faction: String) -> Dictionary:
	var hull: Color = spec["hull"]
	var stripe: Color = spec["stripe"]
	var sail: Color = spec["sail"]
	var flag := Color(0.72, 0.08, 0.08)
	var nat := faction.get_slice("@", 1) if faction.contains("@") else ""
	faction = faction.get_slice("@", 0)
	if faction == "pirate":
		hull = Color(0.09, 0.08, 0.08)
		stripe = Color(0.42, 0.07, 0.07)
		sail = Color(0.27, 0.24, 0.24)
		flag = Color(0.03, 0.03, 0.03)
	elif faction == "merchant":
		hull = Color(0.36, 0.24, 0.14)
		stripe = Color(0.80, 0.74, 0.56)
		sail = Color(0.94, 0.92, 0.85)
		flag = Color(0.12, 0.30, 0.70)
	elif faction == "navy":
		hull = Color(0.10, 0.14, 0.26)
		stripe = Color(0.88, 0.86, 0.78)
		sail = Color(0.97, 0.96, 0.92)
		flag = Color(0.93, 0.92, 0.88)
	# Màu riêng của quốc gia / băng.
	var own := Nations.ship_colors(faction, nat)
	hull = own.get("hull", hull)
	stripe = own.get("stripe", stripe)
	sail = own.get("sail", sail)
	# Trang trí của người chơi (scripts/paint.gd).
	var sail2 := sail
	var sail_n := 0.0
	if faction.begins_with("player"):
		var lk := Paint.look_of(faction)
		var ph: Dictionary = Paint.HULLS[lk.hull]
		var pst: Dictionary = Paint.STRIPES[lk.stripe]
		var psl: Dictionary = Paint.SAILS[lk.sail]
		hull = ph.get("c", hull)
		stripe = pst.get("c", stripe)
		sail = psl.get("c", sail)
		sail2 = psl.get("c2", sail)
		sail_n = float(psl.get("n", 0.0))
	var two_deck: bool = int(spec["guns"]) > 8
	return {
		"hull": hull, "stripe": stripe, "sail": sail, "flag": flag, "sail2": sail2, "sail_n": sail_n,
		"hull_b": stripe if two_deck else hull,
		"wale": hull.darkened(0.35),
		"stern": hull.lightened(0.08),
		"bottom": Color(0.70, 0.67, 0.60),
		"boot": stripe.darkened(0.25) if hull.v < 0.22 else Color(0.07, 0.06, 0.06),
		"deck": Color(0.64, 0.54, 0.39),
		"mast": Color(0.47, 0.33, 0.20),
	}


## Bắt đầu dựng khuôn: {cx, out, steps, i}. steps = các bước chạy lần lượt (xem _run_job); mỗi bước xong thì nút nó
## tạo đã nằm dưới root / hold, nên bỏ dở lúc nào cũng dọn được (drop_job).
static func _begin_job(spec: Dictionary, faction: String) -> Dictionary:
	var p := profile(spec)
	var col := colors(spec, faction)
	var L: float = p.L
	var root := Node3D.new()
	root.name = "Visual"
	var hold := Node3D.new()
	hold.name = "Hold"
	var out := {
		"root": root, "muzzles_l": [], "muzzles_r": [], "sails": [], "profile": p,
		"hold": hold, "obstacles_deck": [], "obstacles_hold": [], "bed": Vector3.ZERO, "seats": [], "cells": [],
		"door_defs": {}, "cabin_bed": Vector3.ZERO, "footprints": [], "chart_tables": [],
	}
	var cx := {
		"p": p, "col": col, "spec": spec, "faction": faction, "root": root, "out": out, "hold": hold,
		"det": Geo.new(), "glass": Geo.new(), "kit": Kit.new(), "rope": Geo.new(),
		"hold_det": Geo.new(), "hold_glass": Geo.new(), "hold_kit": Kit.new(),
		"lines": PackedVector3Array(),
		"sc": clampf(L / 30.0, 0.72, 1.35),
		"mast_r": 0.12 + L * 0.006,
		"masts": ShipLayout.masts(p, int(spec["masts"])),
		"two_deck": int(spec["guns"]) > 8,
	}
	p["mast_z"] = (cx.masts as Array).map(func(m: Dictionary) -> float: return m.z)
	var steps: Array = [_build_hull.bind(root, p, col), _build_hull_trim.bind(cx), _build_bow.bind(cx), _build_stern.bind(cx),
		_build_rig.bind(cx), _build_guns.bind(cx), _build_deck.bind(cx)]
	if faction.begins_with("player"):
		steps.append(_build_stern_guns.bind(cx))
	else:
		out["stern_muzzles"] = []
	steps.append(_build_boats.bind(cx))
	steps.append(_build_lamps.bind(cx))
	steps.append_array(_hold_steps(cx))
	steps.append(_build_cabin.bind(cx))
	steps.append(_finish_deck.bind(cx))
	steps.append(_finish_hold.bind(cx))
	steps.append(_ladder_mesh.bind(p, _ladder_key(spec)))
	return {"cx": cx, "out": out, "steps": steps, "i": 0}


## Gộp mọi hình phần trên boong thành nút.
static func _finish_deck(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var root: Node3D = cx.root
	for k: Array in [[cx.kit, 0], [cx.hold_kit, 1]]:
		for f: Dictionary in (k[0] as Kit).foot:
			var lv: int = k[1]
			if lv > 0:
				lv = ShipLayout.deck_of(p, (f.lo as Vector3) + Vector3(0, 0.05, 0))
			_foot(cx, str(f.n), lv, f.lo, f.hi)

	root.add_child((cx.det as Geo).node("Detail", _detail_mat()))
	root.add_child((cx.glass as Geo).node("Glass", _shader_mat("emissive", "res://shaders/emissive.gdshader"), false))
	if (cx.kit as Kit).v.size() > 0:
		root.add_child((cx.kit as Kit).node("Props"))
	var ropes := (cx.rope as Geo).node("Ropes", _rope_mat(), false)
	ropes.visibility_range_end = 260.0
	ropes.visibility_range_end_margin = 30.0
	ropes.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	root.add_child(ropes)
	var am := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = cx.lines
	am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	var rig := MeshInstance3D.new()
	rig.name = "Rigging"
	rig.mesh = am
	rig.material_override = _line_mat()
	rig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rig)


## Gộp mọi hình khoang dưới thành nút rồi gắn khoang vào tàu.
static func _finish_hold(cx: Dictionary) -> void:
	var hold: Node3D = cx.hold
	hold.add_child((cx.hold_det as Geo).node("HoldDetail", _detail_mat(), false))
	hold.add_child((cx.hold_glass as Geo).node("HoldGlass", _shader_mat("emissive", "res://shaders/emissive.gdshader"), false))
	if (cx.hold_kit as Kit).v.size() > 0:
		hold.add_child((cx.hold_kit as Kit).node("HoldProps", false))
	for hn in hold.get_children():
		if hn is GeometryInstance3D:
			(hn as GeometryInstance3D).visibility_range_end = 90.0
	(cx.root as Node3D).add_child(hold)


static func _own(n: Node, owner: Node) -> void:
	for ch in n.get_children():
		ch.owner = owner
		_own(ch, owner)


## Trả về { root, muzzles_l, muzzles_r, sails, helm, mast_top, mast_tops, profile } và thêm:
## hold (Node3D khoang dưới), tops (tâm sàn chòi quan sát), wheel_pos, flag,
## obstacles_deck ([{x, z, r}]), obstacles_hold ([{level, x, z, r}]) toạ độ cục bộ, bed (chỗ ngủ trong cabin).
static var _ladder_cache := {}


## Thang mạn: bậc gỗ đóng ngang theo đúng mặt vỏ, từ sát mặt nước lên tới lan can, mỗi bên mạn.
static func _ladder_mesh(p: Dictionary, key: String) -> ArrayMesh:
	if not _ladder_cache.has(key):
		var st := Island.Parts.new()      # không dùng SurfaceTool.append_from: nó đọc ngược hộp từ GPU ở mỗi nấc thang
		var box := Island.Parts.box(Vector3(0.14, 0.09, 0.72))
		for t: float in ShipLayout.ladders(p):
			var top: float = deck_y(p, t) + float(p.bul)
			var y := maxf(-0.35, keel_y(p, t) + 0.2)
			while y < top - 0.05:
				for side: float in [-1.0, 1.0]:
					var a := Vector3(half_breadth(p, t - 0.01, y), y, z_at(p, t - 0.01, y))
					var b := Vector3(half_breadth(p, t + 0.01, y), y, z_at(p, t + 0.01, y))
					var tan := (b - a).normalized()
					var at := Vector3(side * (half_breadth(p, t, y) + 0.06), y, z_at(p, t, y))
					st.add(box, Transform3D(Basis(Vector3.UP, side * atan2(tan.x, tan.z)), at))
				y += 0.3
		var m := ArrayMesh.new()
		st.commit(m)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.66, 0.50, 0.30)
		mat.roughness = 0.9
		m.surface_set_material(0, mat)
		_ladder_cache[key] = m
	return _ladder_cache[key]


static func _ladder_node(p: Dictionary, key: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Ladders"
	mi.mesh = _ladder_mesh(p, key)
	mi.visibility_range_end = 400.0
	return mi


static var _job := {}          # khuôn đang dựng dở bởi prepare()


static func _ladder_key(spec: Dictionary) -> String:
	return str(spec.get("id", "")) + str(spec.get("length", 0))


static func _key(spec: Dictionary, faction: String) -> String:
	return "%s|%s|%s" % [str(spec.get("id", "")), faction, str(spec.get("length", 0))]


## Chạy tiếp các bước còn lại của việc dựng khuôn cho tới khi hết ngân sách; true = đã xong mọi bước.
static func _run_job(job: Dictionary, budget_us: int) -> bool:
	var steps: Array = job["steps"]
	var t0 := Time.get_ticks_usec()
	while int(job["i"]) < steps.size():
		(steps[job["i"]] as Callable).call()
		job["i"] = int(job["i"]) + 1
		if Time.get_ticks_usec() - t0 >= budget_us:
			break
	return int(job["i"]) >= steps.size()


## Đóng khuôn đã dựng xong thành PackedScene, cất vào _templates.
static func _store_job(job: Dictionary, key: String) -> void:
	var built: Dictionary = job["out"]
	var troot: Node3D = built["root"]
	var names: Array = []
	for s: Dictionary in built["sails"]:
		names.append({"name": str((s["node"] as Node).name), "level": s["level"], "kind": s["kind"]})
	built["sails"] = names
	built.erase("root")
	built.erase("hold")
	_own(troot, troot)
	var ps := PackedScene.new()
	ps.pack(troot)
	troot.free()
	built["scene"] = ps
	_templates[key] = built


## AG5: dựng dần khuôn tàu của máy (mỗi khung một lần gọi, tới khi trả true) để lúc build() chỉ còn chép khuôn ra.
## Một lúc chỉ giữ một khuôn dở: hỏi khuôn khác thì khuôn dở bị bỏ. Không dùng cho tàu người chơi (khuôn theo kiểu sơn).
static func prepare(spec: Dictionary, faction: String, budget_us := 4000) -> bool:
	var key := _key(spec, faction)
	if _templates.has(key):
		return true
	if str(_job.get("key", "")) != key:
		drop_job()
		_job = _begin_job(spec, faction)
		_job["key"] = key
	if not _job.has("done"):
		if _run_job(_job, budget_us):
			_job["done"] = true      # đóng khuôn ở khung sau
		return false
	var job := _job
	_job = {}
	_store_job(job, key)
	return true


## Bỏ khuôn đang dựng dở (thế giới bị gỡ, không cần tàu đó nữa): nút của nó chưa vào cảnh nên phải tự giải phóng.
static func drop_job() -> void:
	if _job.is_empty():
		return
	var out: Dictionary = _job["out"]
	_job = {}
	var hold: Node = out["hold"]
	if hold.get_parent() == null:
		hold.free()
	(out["root"] as Node).free()


static func build(spec: Dictionary, faction: String) -> Dictionary:
	# Tàu người chơi: phe kèm kiểu sơn đang dùng, để khuôn dựng tách riêng theo từng kiểu sơn.
	if faction == "player":
		faction = Paint.faction()
	var key := _key(spec, faction)
	if faction.begins_with("player~") and not _templates.has(key):
		_paint_keys.append(key)
		while _paint_keys.size() > PAINT_KEEP:
			_templates.erase(_paint_keys.pop_front())
	if not _templates.has(key):
		# Cần ngay: dựng một mạch (hoặc làm nốt khuôn prepare() đang dựng dở).
		var job := {}
		if str(_job.get("key", "")) == key:
			job = _job
			_job = {}
		else:
			job = _begin_job(spec, faction)
		_run_job(job, 1 << 60)
		_store_job(job, key)
	var tpl: Dictionary = _templates[key]
	var root: Node3D = (tpl["scene"] as PackedScene).instantiate()
	var out: Dictionary = tpl.duplicate(true)
	out.erase("scene")
	out["root"] = root
	out["hold"] = root.get_node("Hold")
	out["flag"] = root.get_node_or_null("Flag")
	if out.has("profile"):
		root.add_child(_ladder_node(out["profile"], _ladder_key(spec)))
	out["wheel"] = root.get_node_or_null("Wheel")
	var sails: Array = []
	for s: Dictionary in tpl["sails"]:
		sails.append({"node": root.get_node(NodePath(str(s["name"]))), "level": s["level"], "kind": s["kind"], "f": 1.0})
	out["sails"] = sails
	# Cánh cửa: id -> [[nút bản lề, chiều xoay mở]].
	var doors := {}
	for id: String in tpl["door_defs"]:
		var leaves: Array = []
		for d: Array in tpl["door_defs"][id]:
			var leaf: Array = [root.get_node(NodePath(str(d[0]))), float(d[1])]
			if d.size() > 2:
				leaf.append(d[2])   # trục xoay ("x" = nắp hầm lật lên); trước đây rơi mất nên nắp quay ngang
			leaves.append(leaf)
		doors[id] = leaves
	out["door_nodes"] = doors
	return out
