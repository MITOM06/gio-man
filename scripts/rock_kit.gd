class_name RockKit
extends RefCounted
## Đá, vách, gốc cây quét ảnh (assets/nature/rocks, dựng bằng tools/nature/rock.py). Mỗi lưới có sẵn mức chi tiết tự động của Godot.
## Tảng rải trên đảo được nắn theo cỡ model Kenney cùng tên nên va chạm và chỗ leo đã đặt vẫn khớp.

const DIR := "res://assets/nature/rocks/"
const MAP := {
	"rock_largeA": "da_lon_a", "rock_largeB": "da_lon_b", "rock_largeC": "da_lon_c", "rock_largeD": "da_lon_d", "rock_largeE": "da_lon_e", "rock_largeF": "da_lon_f",
	"rock_tallA": "da_cao_a", "rock_tallB": "da_cao_b", "rock_tallC": "da_cao_c", "rock_tallD": "da_cao_d", "rock_tallE": "da_cao_b",
	"rock_smallA": "da_nho_a", "rock_smallB": "da_nho_b", "rock_smallC": "da_nho_c",
	"stump_old": "da_goc_a", "stump_round": "da_goc_b", "log": "da_khuc",
}
## Màu trung bình (tuyến tính) của ảnh từng tảng, để kéo sắc về cùng một màu đá.
const AVG := {
	"da_bo_a": Vector3(0.072, 0.052, 0.030),
	"da_bo_b": Vector3(0.095, 0.068, 0.038),
	"da_cao_a": Vector3(0.105, 0.065, 0.027),
	"da_cao_b": Vector3(0.113, 0.073, 0.030),
	"da_cao_c": Vector3(0.120, 0.079, 0.035),
	"da_cao_d": Vector3(0.128, 0.084, 0.034),
	"da_goc_a": Vector3(0.106, 0.074, 0.040),
	"da_goc_b": Vector3(0.109, 0.073, 0.039),
	"da_khuc": Vector3(0.128, 0.083, 0.043),
	"da_lon_a": Vector3(0.102, 0.067, 0.032),
	"da_lon_b": Vector3(0.120, 0.079, 0.035),
	"da_lon_c": Vector3(0.160, 0.094, 0.046),
	"da_lon_d": Vector3(0.179, 0.097, 0.050),
	"da_lon_e": Vector3(0.079, 0.054, 0.029),
	"da_lon_f": Vector3(0.128, 0.084, 0.034),
	"da_nho_a": Vector3(0.091, 0.079, 0.052),
	"da_nho_b": Vector3(0.080, 0.069, 0.038),
	"da_nho_c": Vector3(0.115, 0.104, 0.073),
	"da_vach_a": Vector3(0.076, 0.069, 0.046),
	"da_vach_b": Vector3(0.120, 0.084, 0.060),
	"da_vach_c": Vector3(0.095, 0.070, 0.048),
}
const STONE := Vector3(0.150, 0.136, 0.115)       # cùng sắc với lớp đá của mặt đất (terrain_material)
const DARK := Vector3(0.062, 0.058, 0.055)        # đá núi lửa

static var _mesh := {}
static var _mat := {}


static func for_model(name: String) -> ArrayMesh:
	return mesh(MAP[name]) if MAP.has(name) else null


static func material(id: String, kind := "") -> ShaderMaterial:
	var key := id + kind
	if _mat.has(key):
		return _mat[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rock.gdshader")
	m.set_shader_parameter("tex", load(DIR + id + "_c.webp"))
	m.set_shader_parameter("tex_n", load(DIR + id + "_n.jpg"))
	m.set_shader_parameter("noise_a", Island._noise_tex(false))
	m.set_shader_parameter("det_c", load("res://assets/nature/ground/rock_c.webp"))
	var avg: Vector3 = AVG[id]
	m.set_shader_parameter("avg", avg)
	if id.begins_with("da_goc") or id == "da_khuc":
		m.set_shader_parameter("tone", avg)
		m.set_shader_parameter("keep", 1.0)
	else:
		m.set_shader_parameter("tone", DARK if kind == "lava" else STONE)
	m.set_shader_parameter("snow", 1.0 if kind == "snow" else 0.0)
	_mat[key] = m
	return m


## kind: "" đá thường, "snow" phủ tuyết, "lava" đá núi lửa.
static func mesh(id: String, kind := "") -> ArrayMesh:
	var key := id + kind
	if _mesh.has(key):
		return _mesh[key]
	var m: ArrayMesh = ResourceLoader.load(DIR + id + ".res", "", ResourceLoader.CACHE_MODE_IGNORE)     # mỗi kiểu một bản vì vật liệu gắn vào lưới
	m.surface_set_material(0, material(id, kind))
	_mesh[key] = m
	return m


## Lưới va chạm thô của vách / đá bờ (da_vach_*, da_bo_*).
static func shape(id: String) -> ConcavePolygonShape3D:
	return load(DIR + id + "_col.res")


# ---------- Vách đá áp vào sườn dốc ----------

## Vách quét ảnh: rộng, cao, dày (m). Mặt trước quay về +z, lưng hở nên chỉ đặt được chỗ sườn đủ dốc để đất phủ hết lưng.
const CLIFFS := [
	{"id": "da_vach_b", "w": 20.2, "h": 7.0, "d": 6.6},
	{"id": "da_vach_c", "w": 8.3, "h": 4.55, "d": 4.4},
	{"id": "da_vach_a", "w": 40.9, "h": 9.8, "d": 8.6},
]


## Thử áp một vách vào sườn ở p (hệ toạ độ của hf: Callable(x, z) -> độ cao). r1, r2: số ngẫu nhiên 0..1.
## Trả {id, basis (đã nhân cỡ), at, yaw, size} hoặc {} nếu sườn không đủ dốc / không đủ thẳng.
static func fit_cliff(hf: Callable, p: Vector2, r1: float, r2: float) -> Dictionary:
	var e := 4.0
	var g := Vector2(float(hf.call(p.x + e, p.y)) - float(hf.call(p.x - e, p.y)), float(hf.call(p.x, p.y + e)) - float(hf.call(p.x, p.y - e))) / (2.0 * e)
	var s := g.length()
	if s < 0.55:
		return {}
	var down := -g / s
	var side := Vector2(down.y, -down.x)
	for q in 3:
		var c: Dictionary = CLIFFS[[2, 0, 1][q] if r1 > 0.55 else ([0, 1, 1][q])]
		var k := lerpf(0.72, 1.12, r2)
		var hw: float = float(c["w"]) * 0.5 * k
		var hd: float = float(c["d"]) * 0.5 * k
		var lo := INF
		var hi := -INF
		var back := INF
		var behind := INF            # đất phía sau lưng vách: sát đỉnh đồi thì lưng hở lộ ra bên kia
		for i in 5:
			var o := p + side * hw * (i - 2) * 0.5
			var f := float(hf.call(o.x + down.x * hd * 0.8, o.y + down.y * hd * 0.8))
			lo = minf(lo, f)
			hi = maxf(hi, f)
			back = minf(back, float(hf.call(o.x - down.x * hd, o.y - down.y * hd)))
			behind = minf(behind, minf(float(hf.call(o.x - down.x * (hd + 4.0), o.y - down.y * (hd + 4.0))), float(hf.call(o.x - down.x * (hd + 10.0), o.y - down.y * (hd + 10.0)))))
		var tall := back - lo
		if hi - lo > tall * 0.45 or lo < 0.4 or behind < back + 0.5:
			continue
		var ky := (tall + 0.9) / float(c["h"])
		if ky < k * 0.55 or ky > k * 1.7:
			continue
		ky = minf(ky, k * 1.35)
		return {"id": c["id"], "yaw": atan2(down.x, down.y), "at": Vector3(p.x, lo - 0.5, p.y), "k": Vector3(k, ky, k),
			"size": Vector3(hw * 2.0, float(c["h"]) * ky, hd * 2.0), "side": side, "down": down}
	return {}


## Vách của một ô đất lớn (lục địa, đảo lớn), tính ở luồng phụ. o = góc ô, ok: Callable(x, z, r) -> bool chỗ trống bán kính r.
## Vách nằm gọn trong ô để không đè vách ô bên cạnh.
static func tile_cliffs(hf: Callable, ok: Callable, o: Vector2, size: float, seed_v: int, most := 4) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v ^ 0x51de
	var out: Array = []
	for t in 46:
		var p := o + Vector2(rng.randf_range(12.0, size - 12.0), rng.randf_range(12.0, size - 12.0))
		var r1 := rng.randf()
		var r2 := rng.randf()
		var h := float(hf.call(p.x, p.y))
		if h < 1.5 or h > 190.0:
			continue
		var c := fit_cliff(hf, p, r1, r2)
		if c.is_empty():
			continue
		var sz: Vector3 = c["size"]
		if not ok.call(p.x, p.y, sz.x * 0.5 + 5.0):
			continue
		if out.any(func(e: Dictionary) -> bool: return Vector2((e["at"] as Vector3).x, (e["at"] as Vector3).z).distance_to(p) < ((e["size"] as Vector3).x + sz.x) * 0.45):
			continue
		out.append(c)
		if out.size() >= most:
			break
	return out


## Nút vẽ một vách đã tính. off: gốc của nút cha.
static func cliff_node(c: Dictionary, off: Vector3, far_end: float, kind := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(c["id"], kind)
	mi.transform = Transform3D(Basis(Vector3.UP, float(c["yaw"])) * Basis.from_scale(c["k"]), (c["at"] as Vector3) - off)
	mi.visibility_range_end = far_end
	return mi


## Chỗ bám dọc chân vách: [tâm (cùng hệ toạ độ với at), bán kính, cao, không phải thang].
static func cliff_holds(c: Dictionary) -> Array:
	var sz: Vector3 = c["size"]
	var at: Vector3 = c["at"]
	var side: Vector2 = c["side"]
	var down: Vector2 = c["down"]
	var n := maxi(1, int(sz.x / 3.0))
	var out: Array = []
	for i in n:
		var q := Vector2(at.x, at.z) + side * (i - (n - 1) * 0.5) * 3.0 + down * sz.z * 0.35
		out.append([Vector3(q.x, at.y, q.y), 2.4, sz.y + 0.9, false])
	return out


## Chỗ (x, z) có nằm trong chân một vách nào không (nới r).
static func in_cliff(list: Array, x: float, z: float, r: float) -> bool:
	for c: Dictionary in list:
		var at: Vector3 = c["at"]
		var d := Vector2(x - at.x, z - at.z)
		var sz: Vector3 = c["size"]
		if absf(d.dot(c["side"])) < sz.x * 0.5 + r and absf(d.dot(c["down"])) < sz.z * 0.5 + r:
			return true
	return false


## Hình va chạm của vách, đã nhân cỡ (máy vật lý không nhận hình co giãn không đều).
static func cliff_shape(id: String, k: Vector3) -> ConcavePolygonShape3D:
	var fs := shape(id).get_faces()
	for i in fs.size():
		fs[i] *= k
	var out := ConcavePolygonShape3D.new()
	out.set_faces(fs)
	return out


# ---------- Đồ nhỏ thay model Kenney cùng tên, cùng cỡ: đống củi, khóm hoa bồn cửa sổ, chum gốm, bí ngô ----------

## Trả [[mesh, xf], ...] như Island._pieces, rỗng = không phải đồ ở đây.
static func small(name: String) -> Array:
	if name == "log":
		return [[_log(0), Transform3D(Basis(), Vector3(0.0, 0.09, 0.0))]]
	if name.begins_with("log_stack"):
		return _log_stack(3 if name.ends_with("Large") else 2)
	if name.begins_with("flower_"):
		return [[_flower(Vector2(3, 2) if name.contains("purple") else (Vector2(1, 3) if name.contains("yellow") else Vector2(0, 3))), Transform3D.IDENTITY]]
	match name:
		"pot_large":
			return [[_lathe([Vector2(0.17, 0.0), Vector2(0.235, 0.05), Vector2(0.262, 0.12), Vector2(0.258, 0.17), Vector2(0.282, 0.185), Vector2(0.282, 0.2),
				Vector2(0.245, 0.2), Vector2(0.235, 0.15), Vector2(0.20, 0.07), Vector2(0.0, 0.055)], 24, 0.0, GeoKit.mat("plaster", Color(0.56, 0.38, 0.28))), Transform3D.IDENTITY]]
		"pot_small":
			return [[_lathe([Vector2(0.085, 0.0), Vector2(0.128, 0.04), Vector2(0.158, 0.10), Vector2(0.150, 0.155), Vector2(0.105, 0.20), Vector2(0.088, 0.225),
				Vector2(0.108, 0.262), Vector2(0.100, 0.268), Vector2(0.076, 0.23), Vector2(0.0, 0.20)], 20, 0.0, GeoKit.mat("plaster", Color(0.50, 0.34, 0.25))), Transform3D.IDENTITY]]
		"crop_pumpkin":
			var body: Array = []
			for i in 11:
				var a := PI * i / 10.0
				body.append(Vector2(0.222 * pow(sin(a), 0.75) if i > 0 and i < 10 else 0.0, 0.135 - 0.135 * cos(a) - 0.030 * pow(absf(cos(a)), 6.0) * signf(-cos(a))))
			return [[_lathe(body, 40, 0.11, GeoKit.mat("plaster", Color(0.72, 0.44, 0.18))), Transform3D.IDENTITY],
				[_lathe([Vector2(0.040, 0.0), Vector2(0.022, 0.03), Vector2(0.019, 0.075), Vector2(0.026, 0.09), Vector2(0.0, 0.092)], 7, 0.0, GeoKit.mat("plaster", Color(0.34, 0.32, 0.17))),
					Transform3D(Basis(Vector3.BACK, 0.22), Vector3(0.0, 0.232, 0.0))]]
	return []


## Khúc gỗ còn vỏ xếp hai lớp, mỗi khúc to nhỏ, xoay một kiểu; hai đầu là mặt cưa.
static func _log_stack(n: int) -> Array:
	var out: Array = []
	for row in 2:
		for i in n - row:
			var b := Basis(Vector3.UP, PI * ((i + row) % 2) + 0.03 * (i - row)) * Basis(Vector3.BACK, 2.1 * i + 1.3 * row)
			out.append([_log((i + row * 2) % 3), Transform3D(b, Vector3((i - (n - row - 1) * 0.5) * 0.205, 0.098 + row * 0.168, 0.02 * (i - 0.5)))])
	return out


static func _log(k: int) -> ArrayMesh:
	var key := "cui%d" % k
	if _mesh.has(key):
		return _mesh[key]
	if not _mat.has("cui"):
		var bark := StandardMaterial3D.new()
		bark.resource_name = "vo_cui"
		bark.albedo_texture = load("res://assets/nature/trees/la_rong_trunk.jpg")
		bark.normal_enabled = true
		bark.normal_texture = load("res://assets/nature/trees/la_rong_trunk_n.jpg")
		bark.roughness = 0.95
		_mat["cui"] = bark
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + k
	var seg := 14
	var rad: Array = []
	for j in seg:
		rad.append((0.097 - k * 0.006) * rng.randf_range(0.94, 1.03))
	var side := SurfaceTool.new()
	side.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap := SurfaceTool.new()
	cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(j: int, e: int) -> Vector3:
		var a := TAU * (j % seg) / seg
		return Vector3(cos(a) * rad[j % seg], sin(a) * rad[j % seg], 0.35 * (e * 2 - 1))
	for j in seg:
		for v: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
			var p: Vector3 = at.call(j + v.x, v.y)
			side.set_normal(Vector3(p.x, p.y, 0.0).normalized())
			side.set_uv(Vector2(float(j + v.x) / seg, v.y * 0.9))
			side.add_vertex(p)
		for e in 2:
			cap.set_normal(Vector3(0.0, 0.0, e * 2 - 1))
			for q: Vector3 in ([Vector3(0.0, 0.0, 0.35), at.call(j + 1, 1), at.call(j, 1)] if e == 1 else [Vector3(0.0, 0.0, -0.35), at.call(j, 0), at.call(j + 1, 0)]):
				cap.set_uv(Vector2(q.x, q.y) * 2.0)
				cap.add_vertex(q)
	side.generate_tangents()
	side.set_material(_mat["cui"])
	cap.set_material(GeoKit.mat("plaster", Color(0.62, 0.50, 0.35)))
	_mesh[key] = cap.commit(side.commit())
	return _mesh[key]


## Khóm hoa: ba tấm bắt chéo lấy một ô của ảnh thảm cỏ quét (cover/tham_c, lưới 4 x 4).
static func _flower(c: Vector2) -> ArrayMesh:
	var key := "hoa%d_%d" % [int(c.x), int(c.y)]
	if _mesh.has(key):
		return _mesh[key]
	if not _mat.has("hoa"):
		var mt := StandardMaterial3D.new()
		mt.resource_name = "tham_hoa"
		mt.albedo_texture = load("res://assets/nature/cover/tham_c.webp")
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mt.alpha_scissor_threshold = 0.4
		mt.roughness = 0.85
		_mat["hoa"] = mt
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var d := Vector3(0.155, 0.0, 0.0).rotated(Vector3.UP, PI * i / 3.0)
		var p := [-d, d, d + Vector3(0.0, 0.30, 0.0), -d + Vector3(0.0, 0.30, 0.0)]
		var uv := [Vector2(0.01, 0.99), Vector2(0.99, 0.99), Vector2(0.99, 0.01), Vector2(0.01, 0.01)]
		for j: int in [0, 2, 1, 0, 3, 2, 0, 1, 2, 0, 2, 3]:      # hai mặt cùng pháp tuyến hướng lên: mặt sau không đen
			st.set_normal((Vector3.UP + (p[j] as Vector3) * 1.5).normalized())
			st.set_uv((c + (uv[j] as Vector2)) * 0.25)
			st.add_vertex(p[j])
	st.set_material(_mat["hoa"])
	_mesh[key] = st.commit()
	return _mesh[key]


## Khối tròn xoay từ đường viền (bán kính, cao) đi từ đáy lên; rib = độ sâu múi (bí ngô 10 múi).
static func _lathe(pts: Array, seg: int, rib: float, mt: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var at := func(i: int, j: int) -> Vector3:
		var q: Vector2 = pts[i]
		var a := TAU * (j % seg) / seg
		var r := q.x * (1.0 - rib * pow(absf(sin(a * 5.0)), 6.0)) if rib > 0.0 else q.x
		return Vector3(cos(a) * r, q.y, sin(a) * r)
	for i in pts.size() - 1:
		for j in seg:
			for v: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				st.set_uv(Vector2(float(j + v.y) / seg, (pts[i + v.x] as Vector2).y * 2.0))
				st.add_vertex(at.call(i + v.x, j + v.y))
	st.index()
	st.generate_normals()
	st.set_material(mt)
	return st.commit()


## Nạp sẵn lúc vào trận mọi hình mà nhà cửa đảo lớn (dựng dần lúc chơi) sẽ gọi tới: khỏi đọc đĩa hay đọc ngược mesh từ GPU giữa chừng.
static func warm() -> void:
	for id: String in AVG:
		mesh(id)
	for sp: int in [0, 2, 8, 9, 10]:           # cây đứng riêng (TreeMesh.for_model)
		VegLod.mesh(sp, 3)
	for sp2: int in [11, 13]:
		VegLod.mesh(sp2, 4)
	for c: String in ["crops_cornStageD", "crops_wheatStageB"]:
		Island._merged(Island.NATURE + c + ".glb")
	for n: String in ["log", "log_stack", "log_stackLarge", "flower_redA", "flower_yellowA", "flower_purpleA", "pot_large", "pot_small", "crop_pumpkin"]:
		for e: Array in Island._pieces(Island.NATURE + n + ".glb"):
			for i in (e[0] as Mesh).get_surface_count():
				GeoKit.cpu_arrays(e[0], i)
