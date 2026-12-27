extends SceneTree
## Đóng gói nguyên liệu tàu (AJ4). Chạy tools/ship_assets.py trước để có build/tai/tau/, rồi:
##   godot --headless --audio-driver Dummy --path . --script res://tools/ship_assets.gd [-- tex|props]
## Ra assets/ship/: ảnh ván (8 tấm xếp hàng, mỗi hàng một tấm thật), ảnh gỗ cột, mặt nạ (sơn tróc / gỉ / hà), vải bố, sắt,
## ảnh ghép đồ vật và props.res (lưới đã giảm). Xong thì chạy --import.

const SRC := "res://build/tai/tau/"
const OUT := "res://assets/ship/"
const ROWS := 8
const ROW_H := 256
const LEN := 4096

# Mép từng tấm ván trong ảnh gốc 4K (đo bằng đường tối nhất giữa hai ván).
const HULL_BOARDS := [[163, 474], [474, 789], [789, 1105], [1105, 1420], [2677, 2992], [2992, 3308], [3308, 3628], [3628, 3945]]
const DECK_BOARDS := [[4, 503], [503, 991], [991, 1432], [1432, 1879], [1879, 2294], [2294, 2716], [2716, 3176], [3176, 3617]]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var want := OS.get_cmdline_user_args()
	if want.is_empty() or want.has("tex"):
		_boards("weathered_brown_planks", HULL_BOARDS, false, "board")
		_boards("brown_planks_03", DECK_BOARDS, true, "deck")
		_spar()
		_masks()
		_cloth()
		_iron()
	if want.is_empty() or want.has("props"):
		_props()
	quit()


func _load(path: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(SRC + path))
	img.convert(Image.FORMAT_RGB8)
	return img


func _save(img: Image, nm: String, q := 0.9) -> void:
	var p := ProjectSettings.globalize_path(OUT + nm)
	if nm.ends_with(".png"):
		img.save_png(p)
	else:
		img.save_jpg(p, q)
	print(nm, "  ", img.get_width(), "x", img.get_height(), "  ", FileAccess.get_file_as_bytes(p).size() / 1024, " KB")


func _mean(img: Image) -> Color:
	var s := img.duplicate() as Image
	s.resize(16, 16, Image.INTERPOLATE_BILINEAR)
	var c := Color(0, 0, 0)
	for y in 16:
		for x in 16:
			c += s.get_pixel(x, y)
	return c / 256.0


## Ảnh màu -> tỉ lệ so với màu trung bình (0,5 = đúng trung bình) để shader nhân với màu gỗ của từng tàu.
func _ratio(img: Image, m: Color) -> void:
	var d := img.get_data()
	var lut: Array = []
	for k in 3:
		var t := PackedByteArray()
		t.resize(256)
		for i in 256:
			t[i] = clampi(roundi(float(i) / maxf(m[k] * 255.0, 1.0) * 127.5), 0, 255)
		lut.append(t)
	var lr: PackedByteArray = lut[0]
	var lg: PackedByteArray = lut[1]
	var lb: PackedByteArray = lut[2]
	for i in range(0, d.size(), 3):
		d[i] = lr[d[i]]
		d[i + 1] = lg[d[i + 1]]
		d[i + 2] = lb[d[i + 2]]
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGB8, d)


## Xoay ảnh 90 độ thuận chiều kim đồng hồ; ảnh pháp tuyến thì xoay cả vectơ.
func _turn(img: Image, normal: bool) -> void:
	img.rotate_90(CLOCKWISE)
	if normal:
		var d := img.get_data()
		for i in range(0, d.size(), 3):
			var x := d[i]
			d[i] = d[i + 1]
			d[i + 1] = 255 - x
		img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGB8, d)


## Cắt từng tấm ván thật ra khỏi ảnh, xếp thành 8 hàng đều nhau, thớ gỗ chạy ngang.
func _boards(src: String, list: Array, vertical: bool, nm: String) -> void:
	for kind: String in ["diffuse", "nor_gl", "rough"]:
		var img := _load(src + "/" + kind + ".jpg")
		var glob := _mean(img)
		if vertical:
			_turn(img, kind == "nor_gl")
		var out := Image.create(LEN, ROWS * ROW_H, false, Image.FORMAT_RGB8)
		for r in ROWS:
			var a: int = list[r][0] + 7
			var b: int = list[r][1] - 7
			var row := img.get_region(Rect2i(0, a, img.get_width(), b - a))
			row.resize(LEN, ROW_H, Image.INTERPOLATE_LANCZOS)
			if kind == "diffuse":
				_ratio(row, _mean(row).lerp(glob, 0.35))
			out.blit_rect(row, Rect2i(0, 0, LEN, ROW_H), Vector2i(0, r * ROW_H))
		if kind == "rough":
			out.resize(LEN / 2, ROWS * ROW_H / 2, Image.INTERPOLATE_BILINEAR)
			out.convert(Image.FORMAT_L8)
		_save(out, nm + {"diffuse": "_albedo.jpg", "nor_gl": "_normal.jpg", "rough": "_rough.jpg"}[kind], 0.88)


func _spar() -> void:
	for kind: String in ["diffuse", "nor_gl"]:
		var img := _load("rough_wood/" + kind + ".jpg")
		if kind == "diffuse":
			_ratio(img, _mean(img))
		_turn(img, kind == "nor_gl")
		_save(img, "spar" + {"diffuse": "_albedo.jpg", "nor_gl": "_normal.jpg"}[kind], 0.88)


func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## R = chỗ sơn tróc lộ gỗ, G = gỉ, B = hà bám (độ cao).
func _masks() -> void:
	var S := 2048
	var a := _load("wood_peeling_paint_weathered/diffuse.jpg").get_data()
	var b := _load("rusty_metal_04/diffuse.jpg").get_data()
	var c := _barnacles(S)
	var d := PackedByteArray()
	d.resize(S * S * 3)
	for i in S * S:
		var j := i * 3
		d[j] = int(255.0 * _smooth(-22.0, 62.0, float(a[j]) - float(a[j + 2])))
		d[j + 1] = int(255.0 * _smooth(4.0, 74.0, float(b[j]) - float(b[j + 2])))
		d[j + 2] = c[i]
	_save(Image.create_from_data(S, S, false, Image.FORMAT_RGB8, d), "masks.png")


## Hà biển: nón cụt có miệng, bám từng đám. Ô ảnh ứng với 1,2 m.
func _barnacles(S: int) -> PackedByteArray:
	var h := PackedByteArray()
	h.resize(S * S)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1720
	var ns := FastNoiseLite.new()
	ns.seed = 5
	ns.frequency = 0.0035
	for k in 5200:
		var cx := rng.randi() % S
		var cy := rng.randi() % S
		# Đám: nhiễu lặp được ở mép ảnh.
		var u := float(cx) / S
		var v := float(cy) / S
		var n := lerpf(lerpf(ns.get_noise_2d(cx, cy), ns.get_noise_2d(cx - S, cy), u),
			lerpf(ns.get_noise_2d(cx, cy - S), ns.get_noise_2d(cx - S, cy - S), u), v)
		if n < rng.randf_range(-0.15, 0.25):
			continue
		var r := rng.randf_range(8.0, 25.0) * (0.75 + n)
		var top := rng.randf_range(0.55, 1.0)
		var ir := int(r) + 1
		var sq := rng.randf_range(0.75, 1.25)
		var ph := rng.randf() * TAU
		for y in range(-ir, ir + 1):
			for x in range(-ir, ir + 1):
				var dd := Vector2(x * sq, y).length() / r
				if dd >= 1.0:
					continue
				var rib := 0.92 + 0.08 * sin(atan2(y, x) * 9.0 + ph)
				var q := (1.0 - dd) / 0.62 if dd > 0.38 else (0.25 + 0.75 * _smooth(0.24, 0.38, dd))
				var i := posmod(cy + y, S) * S + posmod(cx + x, S)
				h[i] = maxi(h[i], int(255.0 * minf(q, 1.0) * rib * top))
	return h


func _cloth() -> void:
	var img := _load("rough_linen/diffuse.jpg")
	img.convert(Image.FORMAT_L8)
	img.convert(Image.FORMAT_RGB8)
	_ratio(img, _mean(img))
	img.convert(Image.FORMAT_L8)
	img.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
	_save(img, "canvas_albedo.jpg", 0.9)
	var nm := _load("rough_linen/nor_gl.jpg")
	nm.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
	_save(nm, "canvas_normal.jpg", 0.9)


func _iron() -> void:
	var img := _load("rust_coarse_01/diffuse.jpg")
	_ratio(img, _mean(img))
	_save(img, "iron_albedo.jpg", 0.88)
	_save(_load("rust_coarse_01/nor_gl.jpg"), "iron_normal.jpg", 0.88)


# =====================================================================
# Đồ vật
# =====================================================================

const TILE := 1024
# tên -> [ô ảnh, gói, [nút lấy (rỗng = hết)], số tam giác muốn giữ, cỡ nhân]. Cỡ nhân để khớp chỗ đặt sẵn trong khoang
# (Kit.put của ShipBuilder từng dùng đồ Kenney to hơn thật 1,6 lần).
const LIST := {
	"barrel_broken": [2, "wooden_barrels_01", ["wooden_barrels_01_piece01"], 620, 1.0],
	"barrel_half": [2, "wooden_barrels_01", ["wooden_barrels_01_piece02"], 420, 1.0],
	"stave": [2, "wooden_barrels_01", ["wooden_barrels_01_piece04"], 60, 1.0],
	"chest_small": [3, "wooden_crate_01", [], 700, 1.0],
	"chest_long": [4, "wooden_crate_02", [], 640, 1.0],
	"bucket": [5, "wooden_bucket_01", [], 520, 1.0],
	"tub": [6, "wooden_bucket_02", [], 620, 1.0],
	"lantern": [8, "wooden_lantern_01", [], 900, 1.0],
	"basket": [9, "wicker_basket_01", [], 700, 1.0],
	"bowl": [11, "wooden_bowl_01", [], 300, 1.0],
	"lion": [12, "lion_head", [], 2600, 1.0],
}
const TILE_SRC := {0: ["wine_barrel_01", "wine_barrel_01"], 1: ["wooden_barrels_01", "wooden_barrels_01_barrel01"], 2: ["wooden_barrels_01", "wooden_barrels_01_pieces"],
	3: ["wooden_crate_01", "wooden_crate_01"], 4: ["wooden_crate_02", "wooden_crate_02"], 5: ["wooden_bucket_01", "wooden_bucket_01"],
	6: ["wooden_bucket_02", "wooden_bucket_02"], 8: ["wooden_lantern_01", "wooden_lantern_01"],
	9: ["wicker_basket_01", "wicker_basket_01"], 11: ["wooden_bowl_01", "wooden_bowl_01"], 12: ["lion_head", "lion_head"]}
const T_BARREL := 0
const T_MISC := 7       # bốn góc: dây thừng quấn | đồng thau / xương | lưới
const T_BOARD := 13
const T_IRON := 14
const T_SACK := 15


func _props() -> void:
	_atlas()
	var pack: Resource = load("res://scripts/ship_props.gd").new()
	var parts := {}
	for nm: String in LIST:
		var e: Array = LIST[nm]
		parts[nm] = _reduce(_gather(e[1], e[2]), int(e[3]), int(e[0]), float(e[4]))
	parts["barrel"] = _barrel(1.60)
	var cb := _chest_base()
	var cl := _chest_lid()
	parts["chest_base"] = cb
	parts["chest_lid"] = cl
	var ch := _new()
	_join(ch, cb, Transform3D.IDENTITY)
	_join(ch, cl, Transform3D(Basis.IDENTITY, Vector3(0, CH_H, -CH_D * 0.5)))
	parts["chest"] = ch
	parts["coil"] = _coil(0.0, 1)
	parts["coil_loose"] = _coil(1.0, 4)
	parts["flemish"] = _flemish()
	parts["net"] = _heap(0.52, 0.26, 21, Rect2(0.52, 0.52, 0.46, 0.46), 2.2)
	parts["skull"] = _skull()
	parts["bone"] = _bone()
	parts["crate"] = _crate(false)
	parts["crate-bottles"] = _crate(true)
	parts["bottle"] = _lathe([Vector2(0, 0.02), Vector2(0.15, 0.0), Vector2(0.17, 0.05), Vector2(0.17, 0.48), Vector2(0.13, 0.58), Vector2(0.06, 0.66),
		Vector2(0.055, 0.84), Vector2(0.075, 0.85), Vector2(0.07, 0.89), Vector2(0, 0.89)], 10, T_IRON, Rect2(0.52, 0.02, 0.46, 0.96))
	parts["cannon-ball"] = _ball(0.32)
	parts["sack"] = _sack(0.30, 0.62, 3)
	parts["sack_low"] = _sack(0.40, 0.30, 11)
	for nm2: String in parts:
		var p: Dictionary = parts[nm2]
		var lo := Vector3.ONE * 1e9
		var hi := -lo
		for q: Vector3 in p.v:
			lo = lo.min(q)
			hi = hi.max(q)
		p["lo"] = lo
		p["hi"] = hi
		print("  ", nm2, "  ", (p.idx as PackedInt32Array).size() / 3, " tam giac  ", (hi - lo).snapped(Vector3.ONE * 0.01))
	pack.parts = parts
	ResourceSaver.save(pack, OUT + "props.res", ResourceSaver.FLAG_COMPRESS)


func _atlas() -> void:
	for kind: String in ["diff", "nor_gl", "arm"]:
		var out := Image.create(TILE * 4, TILE * 4, false, Image.FORMAT_RGB8)
		out.fill({"diff": Color(0.4, 0.33, 0.25), "nor_gl": Color(0.5, 0.5, 1.0), "arm": Color(1.0, 0.8, 0.0)}[kind])
		for t: int in TILE_SRC:
			var f := "%s/textures/%s_%s_1k.jpg" % [TILE_SRC[t][0], TILE_SRC[t][1], kind]
			if not FileAccess.file_exists(SRC + f):
				continue      # ghế không có ảnh "arm": dùng mức chung
			out.blit_rect(_load(f), Rect2i(0, 0, TILE, TILE), Vector2i(t % 4, t / 4) * TILE)
		# Ô ván: bốn tấm ván thật xếp hàng; ô sắt | thuỷ tinh; ô vải bao.
		var at := Vector2i(T_BOARD % 4, T_BOARD / 4) * TILE
		var full := {"diff": "diffuse", "nor_gl": "nor_gl", "arm": "rough"}[kind] as String
		var src := _load("weathered_brown_planks/" + full + ".jpg")
		for r in 4:
			var row := src.get_region(Rect2i(512 * r, int(HULL_BOARDS[r + 2][0]) + 6, 2048, int(HULL_BOARDS[r + 2][1]) - int(HULL_BOARDS[r + 2][0]) - 12))
			row.resize(TILE, TILE / 4, Image.INTERPOLATE_LANCZOS)
			if kind == "arm":
				row = _arm(row, 0.0)
			out.blit_rect(row, Rect2i(0, 0, TILE, TILE / 4), at + Vector2i(0, r * TILE / 4))
		at = Vector2i(T_IRON % 4, T_IRON / 4) * TILE
		if kind == "diff":
			var ir := _load("rust_coarse_01/diffuse.jpg")
			ir.adjust_bcs(0.42, 1.0, 0.45)
			out.blit_rect(ir, Rect2i(0, 0, TILE / 2, TILE), at)
			out.fill_rect(Rect2i(at + Vector2i(TILE / 2, 0), Vector2i(TILE / 2, TILE)), Color(0.075, 0.10, 0.055))
		elif kind == "arm":
			out.fill_rect(Rect2i(at, Vector2i(TILE / 2, TILE)), Color(1.0, 0.58, 0.75))
			out.fill_rect(Rect2i(at + Vector2i(TILE / 2, 0), Vector2i(TILE / 2, TILE)), Color(1.0, 0.12, 0.0))
		else:
			out.blit_rect(_load("rust_coarse_01/nor_gl.jpg"), Rect2i(0, 0, TILE / 2, TILE), at)
		_misc(out, kind)
		at = Vector2i(T_SACK % 4, T_SACK / 4) * TILE
		if kind == "diff":
			var sk := _load("rough_linen/diffuse.jpg")
			_ratio(sk, _mean(sk))
			var ns := FastNoiseLite.new()
			ns.frequency = 0.006
			ns.fractal_octaves = 4
			for y in TILE:
				for x in TILE:
					var n := 0.78 + 0.34 * ns.get_noise_2d(x, y)
					sk.set_pixel(x, y, sk.get_pixel(x, y) * 2.0 * Color(0.60, 0.49, 0.34) * n)
			out.blit_rect(sk, Rect2i(0, 0, TILE, TILE), at)
		elif kind == "nor_gl":
			out.blit_rect(_load("rough_linen/nor_gl.jpg"), Rect2i(0, 0, TILE, TILE), at)
		else:
			out.fill_rect(Rect2i(at, Vector2i(TILE, TILE)), Color(1.0, 0.95, 0.0))
		if kind == "arm":
			out.resize(TILE * 2, TILE * 2, Image.INTERPOLATE_BILINEAR)
		_save(out, "props_" + {"diff": "albedo.jpg", "nor_gl": "normal.jpg", "arm": "orm.jpg"}[kind], 0.88)


## Ảnh độ nhám xám -> AO 1, nhám, kim loại m.
func _arm(img: Image, m: float) -> Image:
	var d := img.get_data()
	for i in range(0, d.size(), 3):
		d[i] = 255
		d[i + 2] = int(m * 255.0)
	return Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGB8, d)


## Gom các nút trong gói glTF: {v, n, uv, idx} (bỏ mặt kính).
func _gather(dir: String, names: Array) -> Dictionary:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(SRC + dir + "/" + dir + ".gltf"), st)
	assert(err == OK)
	var root := doc.generate_scene(st)
	var out := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "idx": PackedInt32Array()}
	_walk(root, Transform3D.IDENTITY, names, out)
	root.free()
	if names.size() == 1:
		# Một mảnh rời: đưa tâm về gốc, đáy ở y = 0.
		var lo := Vector3.ONE * 1e9
		var hi := -lo
		for q: Vector3 in out.v:
			lo = lo.min(q)
			hi = hi.max(q)
		out.v = Transform3D(Basis.IDENTITY, -Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)) * (out.v as PackedVector3Array)
	return out


func _walk(nd: Node, xf: Transform3D, names: Array, out: Dictionary) -> void:
	if nd is Node3D:
		xf = xf * (nd as Node3D).transform
	var mesh: Variant = null
	if nd is ImporterMeshInstance3D:
		mesh = (nd as ImporterMeshInstance3D).mesh
	elif nd is MeshInstance3D:
		mesh = (nd as MeshInstance3D).mesh
	if mesh != null and (names.is_empty() or names.has(str(nd.name))):
		for s: int in mesh.get_surface_count():
			var mat: Material = mesh.get_surface_material(s) if mesh is ImporterMesh else mesh.surface_get_material(s)
			if mat != null and mat.resource_name.contains("glass"):
				continue
			var arr: Array = mesh.get_surface_arrays(s) if mesh is ImporterMesh else mesh.surface_get_arrays(s)
			var base := (out.v as PackedVector3Array).size()
			out.v.append_array(xf * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			out.n.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			out.uv.append_array(arr[Mesh.ARRAY_TEX_UV])
			for i: int in arr[Mesh.ARRAY_INDEX]:
				out.idx.append(base + i)
	for ch in nd.get_children():
		_walk(ch, xf, names, out)


func _tile_uv(t: int, uv: Vector2) -> Vector2:
	var e := 4.0 / TILE
	var q := Vector2(clampf(uv.x, 0.0, 1.0), clampf(uv.y, 0.0, 1.0)) * (1.0 - 2.0 * e) + Vector2(e, e)
	return (Vector2(t % 4, t / 4) + q) * 0.25


## Gộp đỉnh trùng chỗ + trùng UV (bỏ cạnh gắt), bỏ mảnh rời nhỏ hơn `tiny` (đinh tán: ảnh đã vẽ sẵn). Không gộp thì các mép
## đứt làm bộ giảm lưới đứng lại sớm.
func _weld(m: Dictionary, tiny: float) -> Dictionary:
	var v: PackedVector3Array = m.v
	var n: PackedVector3Array = m.n
	var uv: PackedVector2Array = m.uv
	var idx: PackedInt32Array = m.idx
	var key := {}
	var map := PackedInt32Array()
	map.resize(v.size())
	var out := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "idx": PackedInt32Array()}
	for i in v.size():
		var k := [Vector3i((v[i] * 20000.0).round()), Vector2i((uv[i] * 8192.0).round())]
		if not key.has(k):
			key[k] = out.v.size()
			out.v.append(v[i])
			out.n.append(Vector3.ZERO)
			out.uv.append(uv[i])
		map[i] = key[k]
		out.n[map[i]] += n[i]
	for i in out.n.size():
		out.n[i] = (out.n[i] as Vector3).normalized()
	# Mảnh rời theo vị trí.
	var pk := {}
	var up := PackedInt32Array()
	for i in out.v.size():
		var k2 := Vector3i((out.v[i] * 20000.0).round())
		if not pk.has(k2):
			pk[k2] = i
		up.append(pk[k2])
	for t in range(0, idx.size(), 3):
		var a := _root(up, map[idx[t]])
		var b := _root(up, map[idx[t + 1]])
		up[b] = a
		var c := _root(up, map[idx[t + 2]])
		up[c] = a
	var box := {}
	for i in out.v.size():
		var r := _root(up, i)
		box[r] = AABB(out.v[i], Vector3.ZERO) if not box.has(r) else (box[r] as AABB).expand(out.v[i])
	for t in range(0, idx.size(), 3):
		var a2 := map[idx[t]]
		var b2 := map[idx[t + 1]]
		var c2 := map[idx[t + 2]]
		if a2 == b2 or b2 == c2 or a2 == c2 or (box[_root(up, a2)] as AABB).get_longest_axis_size() < tiny:
			continue
		out.idx.append_array([a2, b2, c2])
	return out


func _root(up: PackedInt32Array, i: int) -> int:
	while up[i] != i:
		i = up[i]
	return i


func _reduce(m: Dictionary, tris: int, tile: int, s: float) -> Dictionary:
	m = _weld(m, 0.045)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = m.v
	arr[Mesh.ARRAY_NORMAL] = m.n
	arr[Mesh.ARRAY_TEX_UV] = m.uv
	arr[Mesh.ARRAY_INDEX] = m.idx
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.index()
	var full := st.commit_to_arrays()
	var idx := st.generate_lod(1.0, tris * 3)
	if idx.is_empty():
		idx = full[Mesh.ARRAY_INDEX]
	var fv: PackedVector3Array = full[Mesh.ARRAY_VERTEX]
	var fn: PackedVector3Array = full[Mesh.ARRAY_NORMAL]
	var fu: PackedVector2Array = full[Mesh.ARRAY_TEX_UV]
	var remap := {}
	var out := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "idx": PackedInt32Array()}
	for i in idx:
		if not remap.has(i):
			remap[i] = out.v.size()
			out.v.append(fv[i] * s)
			out.n.append(fn[i])
			out.uv.append(_tile_uv(tile, fu[i]))
		out.idx.append(remap[i])
	return out


# ---------- Hình dựng bằng tay (dùng ô ván, ô sắt / thuỷ tinh, ô vải) ----------

## Ô T_MISC: dây thừng xoắn (chạy ngang, 6 vòng), đồng thau cũ, xương, lưới đánh cá.
func _misc(out: Image, kind: String) -> void:
	var at := Vector2i(T_MISC % 4, T_MISC / 4) * TILE
	var H := TILE / 2
	var ns := FastNoiseLite.new()
	ns.frequency = 0.02
	ns.fractal_octaves = 4
	for y in H:
		for x in H:
			# Dây: 6 sợi xếp chồng, mỗi sợi ba tao xoắn.
			var row := y * 6.0 / H
			var v := (row - floorf(row)) * 2.0 - 1.0
			var tw := fposmod(x * 24.0 / H + v * 0.9 + floorf(row) * 0.37, 1.0) * 2.0 - 1.0
			var round_ := sqrt(maxf(1.0 - v * v, 0.0))
			var str_ := sqrt(maxf(1.0 - tw * tw, 0.0))
			var n := ns.get_noise_2d(x * 3.0, y * 3.0)
			# Lưới: ô quả trám, nút ở góc.
			var g := Vector2(x + y, x - y) * 10.0 / H
			var dg := Vector2(absf(g.x - roundf(g.x)), absf(g.y - roundf(g.y)))
			var cord := 1.0 - _smooth(0.10, 0.22, minf(dg.x, dg.y)) * (1.0 if dg.length() > 0.26 else 0.35)
			match kind:
				"diff":
					var c := Color(0.42, 0.33, 0.21) * (0.35 + 0.65 * round_ * (0.45 + 0.55 * str_)) * (1.0 + 0.35 * n)
					out.set_pixelv(at + Vector2i(x, y), c)
					var b := 0.5 + 0.5 * ns.get_noise_2d(x + 900.0, y)
					out.set_pixelv(at + Vector2i(x + H, y), Color(0.46, 0.33, 0.13).lerp(Color(0.20, 0.17, 0.10), _smooth(0.45, 0.75, b)))
					out.set_pixelv(at + Vector2i(x, y + H), Color(0.62, 0.55, 0.42).lerp(Color(0.40, 0.31, 0.20), _smooth(0.4, 0.85, b)))
					out.set_pixelv(at + Vector2i(x + H, y + H), Color(0.045, 0.042, 0.035).lerp(Color(0.30, 0.27, 0.20) * (1.0 + 0.4 * n), cord))
				"nor_gl":
					var nn := Vector3(tw * 0.55, -v * 0.75, 0.65).normalized() * 0.5 + Vector3.ONE * 0.5
					out.set_pixelv(at + Vector2i(x, y), Color(nn.x, nn.y, nn.z))
				"arm":
					out.set_pixelv(at + Vector2i(x, y), Color(0.4 + 0.6 * round_ * str_, 0.95, 0.0))
					out.set_pixelv(at + Vector2i(x + H, y), Color(1.0, 0.42, 0.9))
					out.set_pixelv(at + Vector2i(x, y + H), Color(1.0, 0.75, 0.0))
					out.set_pixelv(at + Vector2i(x + H, y + H), Color(0.5 + 0.5 * cord, 0.95, 0.0))


## Thùng gỗ: thân tiện bụng phình lấy ảnh ván thật của wine_barrel_01, sáu đai sắt nổi, hai mặt đáy lõm.
func _barrel(s: float) -> Dictionary:
	var m := _new()
	var H := 0.87
	var prof: Array = []
	for j in 9:
		var y := j / 8.0
		prof.append(Vector2(0.293 + 0.077 * (1.0 - pow(absf(y * 2.0 - 1.0), 2.0)), y * H))
	_join(m, _lathe(prof, 18, T_BARREL, Rect2(0.016, 0.006, 0.845, 0.306)), Transform3D.IDENTITY)
	var at := [0.022, 0.13, 0.30, 0.66, 0.84, 0.945]
	for k in 6:
		var y0: float = at[k] * H
		var y1 := y0 + 0.036
		var r0 := 0.293 + 0.077 * (1.0 - pow(absf(y0 / H * 2.0 - 1.0), 2.0))
		var r1 := 0.293 + 0.077 * (1.0 - pow(absf(y1 / H * 2.0 - 1.0), 2.0))
		var hp := _lathe([Vector2(r0, y0), Vector2(r0 + 0.007, y0 + 0.002), Vector2(r1 + 0.006, y1)], 18, T_IRON, Rect2(0.02, 0.1 + 0.13 * k, 0.46, 0.09))
		_join(m, hp, Transform3D.IDENTITY)
	for up: float in [0.0, 1.0]:
		var yy := 0.035 + (H - 0.07) * up
		var ny := up * 2.0 - 1.0
		# Vành miệng và mặt đáy.
		for ring: Array in [[0.293, up * H, 0.268, up * H], [0.268, up * H, 0.268, yy]]:
			var b0 := (m.v as PackedVector3Array).size()
			for i in 19:
				var a := TAU * i / 18.0
				var d := Vector3(cos(a), 0, sin(a))
				m.v.append(d * ring[0] + Vector3(0, ring[1], 0))
				m.v.append(d * ring[2] + Vector3(0, ring[3], 0))
				var nn := Vector3(0, ny, 0) if ring[0] != ring[2] else -d
				m.n.append(nn)
				m.n.append(nn)
				m.uv.append(_tile_uv(T_BARREL, Vector2(0.016 + 0.845 * i / 18.0, 0.665)))
				m.uv.append(_tile_uv(T_BARREL, Vector2(0.016 + 0.845 * i / 18.0, 0.690)))
			for i in 18:
				_quad(m, b0 + i * 2, b0 + i * 2 + 1, b0 + i * 2 + 3, b0 + i * 2 + 2)
		var c0 := (m.v as PackedVector3Array).size()
		for i in 18:
			var a2 := TAU * i / 18.0
			m.v.append(Vector3(cos(a2) * 0.27, yy, sin(a2) * 0.27))
			m.n.append(Vector3(0, ny, 0))
			m.uv.append(_tile_uv(T_BARREL, Vector2(0.2 + cos(a2) * 0.14, 0.47 + sin(a2) * 0.13)))
		for i in range(1, 17):
			_tri(m, c0, c0 + i, c0 + i + 1)
	for i in m.v.size():
		m.v[i] *= s
	return m


## Tam giác / tứ giác tự xoay đúng chiều theo pháp tuyến đỉnh đầu.
func _tri(m: Dictionary, a: int, b: int, c: int) -> void:
	var nn: Vector3 = (m.v[c] - m.v[a]).cross(m.v[b] - m.v[a])
	if nn.dot(m.n[a] + m.n[b] + m.n[c]) >= 0.0:
		m.idx.append_array([a, b, c])
	else:
		m.idx.append_array([a, c, b])


func _quad(m: Dictionary, a: int, b: int, c: int, d: int) -> void:
	_tri(m, a, b, c)
	_tri(m, a, c, d)


const CH_W := 1.16
const CH_H := 0.46
const CH_D := 0.70


## Rương: thân ván, đai sắt, quai; nắp vòm rời (gốc nắp ở bản lề) để dựng hé.
func _chest_base() -> Dictionary:
	var m := _new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 3:
		var y := 0.05 + (i + 0.5) * (CH_H - 0.05) / 3.0
		var th := (CH_H - 0.05) / 3.0 - 0.006
		for sg: float in [-1.0, 1.0]:
			_plank(m, Vector3(sg * (CH_W * 0.5 - 0.02), y, 0), Vector3(0.04, th, CH_D), i + 1, rng.randf())
			_plank(m, Vector3(0, y, sg * (CH_D * 0.5 - 0.02)), Vector3(CH_W - 0.08, th, 0.04), i, rng.randf())
	_plank(m, Vector3(0, 0.03, 0), Vector3(CH_W + 0.05, 0.06, CH_D + 0.05), 2, 0.1)
	for bx: float in [-0.40, 0.40]:
		for sg2: float in [-1.0, 1.0]:
			_iron_box(m, Vector3(bx, CH_H * 0.5 + 0.02, sg2 * (CH_D * 0.5 + 0.004)), Vector3(0.07, CH_H - 0.05, 0.014))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_iron_box(m, Vector3(sx * (CH_W * 0.5 - 0.03), CH_H * 0.5 + 0.02, sz * (CH_D * 0.5 - 0.03)), Vector3(0.075, CH_H - 0.05, 0.075))
		_iron_box(m, Vector3(sx * (CH_W * 0.5 + 0.03), CH_H * 0.58, 0), Vector3(0.018, 0.02, 0.24))
		for sz2: float in [-1.0, 1.0]:
			_iron_box(m, Vector3(sx * (CH_W * 0.5 + 0.014), CH_H * 0.64, sz2 * 0.12), Vector3(0.045, 0.10, 0.025))
	return m


func _chest_lid() -> Dictionary:
	var m := _new()
	var R := CH_D * 0.5
	var c := Vector3(0, 0, R)
	var segs := 8
	for i in segs:
		var a0 := PI * i / segs
		var a1 := PI * (i + 1) / segs
		var pa := Vector3(0, sin(a0) * R * 0.72, cos(a0) * R)
		var pb := Vector3(0, sin(a1) * R * 0.72, cos(a1) * R)
		var t := (pb - pa).normalized()
		var nrm := t.cross(Vector3.LEFT).normalized()
		if nrm.dot(pa + pb) < 0.0:
			nrm = -nrm
		var xf := Transform3D(Basis(Vector3.RIGHT, nrm, Vector3.RIGHT.cross(nrm)), c + (pa + pb) * 0.5 - nrm * 0.02)
		_plank(m, Vector3.ZERO, Vector3(CH_W, 0.04, pa.distance_to(pb) + 0.004), i, 0.13 * i, xf)
		for bx: float in [-0.40, 0.40]:
			_iron_box(m, Vector3(bx, 0.026, 0), Vector3(0.075, 0.014, pa.distance_to(pb) + 0.01), xf)
	for sx: float in [-1.0, 1.0]:
		for k in 4:
			var z := -R + (k + 0.5) * R * 0.5
			var hh := sqrt(maxf(1.0 - z * z / (R * R), 0.0)) * R * 0.72 - 0.015
			_plank(m, c + Vector3(sx * (CH_W * 0.5 - 0.025), hh * 0.5, z), Vector3(0.04, hh, R * 0.5 - 0.004), k, 0.3)
	_iron_box(m, c + Vector3(0, -0.02, R + 0.012), Vector3(0.15, 0.17, 0.025))
	return m


func _iron_box(m: Dictionary, c: Vector3, size: Vector3, xf := Transform3D.IDENTITY) -> void:
	var from := (m.v as PackedVector3Array).size()
	_plank(m, c, size, 0, 0.0, xf)
	for i in range(from, m.v.size()):
		var j := (i - from) % 4
		var f := (i - from) / 4
		m.uv[i] = _tile_uv(T_IRON, Vector2(0.04 + 0.06 * f + (0.05 if j == 1 or j == 2 else 0.0), 0.1 + 0.11 * f + (0.18 if j >= 2 else 0.0)))


## Cuộn dây thừng. loose = 0: cuộn tròn gọn; 1: quăng bừa, méo và xổ ra.
func _coil(loose: float, sd: int) -> Dictionary:
	var prof := [Vector2(0.17, 0.0), Vector2(0.33, 0.0), Vector2(0.37, 0.05), Vector2(0.375, 0.16), Vector2(0.33, 0.215), Vector2(0.24, 0.215), Vector2(0.19, 0.17), Vector2(0.17, 0.0)]
	if loose > 0.0:
		prof = [Vector2(0.16, 0.0), Vector2(0.42, 0.0), Vector2(0.46, 0.03), Vector2(0.40, 0.09), Vector2(0.29, 0.13), Vector2(0.21, 0.10), Vector2(0.16, 0.0)]
	var m := _lathe(prof, 20, T_MISC, Rect2(0.01, 0.01, 0.48, 0.48))
	var ns := FastNoiseLite.new()
	ns.seed = sd
	ns.frequency = 1.1
	for i in m.v.size():
		var p: Vector3 = m.v[i]
		var k := 1.0 + (0.05 + 0.42 * loose) * ns.get_noise_2d(p.x * 2.2, p.z * 2.2)
		m.v[i] = Vector3(p.x * k * (1.0 + 0.15 * loose), p.y * (1.0 + 0.7 * loose * ns.get_noise_2d(p.x * 3.0 + 9.0, p.z * 3.0)), p.z * k)
	return m


## Dây trải tròn sát sàn kiểu hải quân (vòng xoắn ốc phẳng).
func _flemish() -> Dictionary:
	return _lathe([Vector2(0.36, 0.0), Vector2(0.375, 0.02), Vector2(0.36, 0.035), Vector2(0.02, 0.035)], 22, T_MISC, Rect2(0.01, 0.01, 0.48, 0.48))


func _heap(r: float, h: float, sd: int, rc: Rect2, rep: float) -> Dictionary:
	var m := _new()
	var ns := FastNoiseLite.new()
	ns.seed = sd
	ns.frequency = 1.3
	var seg := 16
	var rows := 5
	for j in rows + 1:
		var v := float(j) / rows
		for i in seg + 1:
			var a := TAU * i / seg
			var d := Vector3(cos(a), 0, sin(a))
			var rad := r * (1.0 - v) * (1.0 + 0.45 * ns.get_noise_2d(d.x * 1.3, d.z * 1.3))
			var y := h * pow(sin(v * PI * 0.5), 0.8) * (1.0 + 0.8 * ns.get_noise_2d(d.x * rad * 6.0 + 5.0, d.z * rad * 6.0))
			m.v.append(d * rad + Vector3(0, y if j > 0 else 0.0, 0))
			m.n.append(Vector3.ZERO)
			var q := Vector2(d.x, d.z) * rad / r * 0.30 * (rep / 2.2)
			m.uv.append(_tile_uv(T_MISC, rc.get_center() + q * rc.size))
	for j in rows:
		for i in seg:
			var q2 := j * (seg + 1) + i
			for t: Array in [[q2, q2 + seg + 1, q2 + seg + 2], [q2, q2 + seg + 2, q2 + 1]]:
				var nn: Vector3 = (m.v[t[2]] - m.v[t[0]]).cross(m.v[t[1]] - m.v[t[0]])
				if nn.y < 0.0:
					nn = -nn
					t = [t[0], t[2], t[1]]
				for k2: int in t:
					m.idx.append(k2)
					m.n[k2] += nn
	for i in m.n.size():
		m.n[i] = ((m.n[i] as Vector3) + Vector3.UP * 1e-5).normalized()
	return m


func _skull() -> Dictionary:
	var prof: Array = []
	for j in 11:
		var a := PI * j / 10.0
		prof.append(Vector2(sin(a), -cos(a)))
	var m := _lathe(prof, 16, T_MISC, Rect2(0.03, 0.53, 0.44, 0.44))
	m["c"] = PackedColorArray()
	for i in m.v.size():
		var p: Vector3 = m.v[i]
		var q := Vector3(p.x * 0.072, p.y * 0.078, p.z * 0.092)
		var c := 1.0
		if p.z > 0.0:
			# Hàm thu lại, hốc mắt, hốc mũi.
			q.x *= 1.0 - 0.30 * _smooth(0.1, 0.9, -p.y) * p.z
			var e := minf(Vector2(absf(p.x) - 0.42, p.y + 0.02).length(), 9.0)
			var nz := Vector2(p.x * 1.6, p.y + 0.42).length()
			var k := maxf(1.0 - _smooth(0.10, 0.32, e), 1.0 - _smooth(0.06, 0.20, nz))
			q.z -= 0.030 * k
			c = 1.0 - 0.93 * k
			if p.y < -0.62:
				c *= 0.75 + 0.25 * signf(sin(p.x * 34.0))
		else:
			q.y += 0.008 * p.z
		if p.y < -0.55:
			q.y = lerpf(q.y, -0.062, 0.6)
		m.v[i] = q + Vector3(0, 0.065, 0)
		m.c.append(Color(c, c, c))
	return m


func _bone() -> Dictionary:
	return _turned(_lathe([Vector2(0, -0.20), Vector2(0.028, -0.195), Vector2(0.030, -0.17), Vector2(0.013, -0.13), Vector2(0.012, 0.13), Vector2(0.028, 0.17), Vector2(0.030, 0.195), Vector2(0, 0.20)],
		7, T_MISC, Rect2(0.03, 0.53, 0.44, 0.44)), 0.026)


## Đặt nằm ngang dọc trục X, đáy chạm sàn.
func _turned(m: Dictionary, r: float) -> Dictionary:
	var xf := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, r, 0))
	var o := _new()
	_join(o, m, xf)
	return o


func _new() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "idx": PackedInt32Array()}


## Thanh ván: mặt dài lấy trọn một hàng ván trong ô T_BOARD, thớ chạy theo cạnh dài nhất. Cạnh vát nhỏ.
func _plank(m: Dictionary, c: Vector3, size: Vector3, row: int, off: float, xf := Transform3D.IDENTITY) -> void:
	var h := size * 0.5
	var k := size.max_axis_index()
	var bev := minf(0.008, minf(size.x, minf(size.y, size.z)) * 0.3)
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var a := (ax + 1) % 3
			var b := (ax + 2) % 3
			if b == k:
				var t := a
				a = b
				b = t
			var nn := Vector3.ZERO
			nn[ax] = sg
			var base := (m.v as PackedVector3Array).size()
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[ax] = h[ax] * sg
				p[a] = q.x * (h[a] - bev)
				p[b] = q.y * (h[b] - bev)
				m.v.append(xf * (c + p))
				var soft := (nn + Vector3(p[0] / h[0], p[1] / h[1], p[2] / h[2]) * 0.12).normalized()
				m.n.append((xf.basis * soft).normalized())
				var u := fposmod(off, 0.5) + (p[a] / h[a] * 0.5 + 0.5) * minf(size[a] / 1.6, 0.5)
				var v := (float(row % 4) + 0.06 + (p[b] / h[b] * 0.5 + 0.5) * 0.88 * clampf(size[b] / 0.16, 0.15, 1.0)) / 4.0
				m.uv.append(_tile_uv(T_BOARD, Vector2(u, v)))
			var cw: bool = (m.v[base + 2] - m.v[base]).cross(m.v[base + 1] - m.v[base]).dot(xf.basis * nn) > 0.0
			for i: int in ([0, 1, 2, 0, 2, 3] if cw else [0, 2, 1, 0, 3, 2]):
				m.idx.append(base + i)


## Hòm ván đóng nẹp, cỡ như hòm cũ (1,08 x 0,77 x 1,31). open: không nắp, lót rơm, chai cắm bên trong.
func _crate(open: bool) -> Dictionary:
	var m := _new()
	var W := 1.06
	var D := 1.29
	var H := 0.77
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 4:
		var y := 0.05 + (i + 0.5) * (H - 0.05) / 4.0
		var th := (H - 0.05) / 4.0 - rng.randf_range(0.008, 0.02)
		for sg: float in [-1.0, 1.0]:
			_plank(m, Vector3(sg * (W * 0.5 - 0.02), y, rng.randf_range(-0.006, 0.006)), Vector3(0.035, th, D - 0.05), rng.randi(), rng.randf())
			_plank(m, Vector3(rng.randf_range(-0.006, 0.006), y, sg * (D * 0.5 - 0.02)), Vector3(W - 0.05, th, 0.035), rng.randi(), rng.randf())
	# Trụ góc, nẹp chéo hai đầu, chân đế.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_plank(m, Vector3(sx * (W * 0.5 - 0.045), H * 0.5, sz * (D * 0.5 + 0.006)), Vector3(0.09, H, 0.03), rng.randi(), rng.randf())
			_plank(m, Vector3(sx * (W * 0.5 + 0.004), H * 0.5, sz * (D * 0.5 - 0.055)), Vector3(0.03, H, 0.09), rng.randi(), rng.randf())
		_plank(m, Vector3(sx * W * 0.3, 0.025, 0), Vector3(0.10, 0.05, D - 0.04), rng.randi(), rng.randf())
		var dg := Vector2(D - 0.2, H - 0.12)
		_plank(m, Vector3.ZERO, Vector3(0.028, 0.09, dg.length() - 0.1), rng.randi(), rng.randf(),
			Transform3D(Basis(Vector3.RIGHT, -atan2(dg.y, dg.x) * sx), Vector3(sx * (W * 0.5 + 0.008), H * 0.5, 0)))
	if not open:
		for i in 6:
			var z := -D * 0.5 + (i + 0.5) * D / 6.0
			_plank(m, Vector3(rng.randf_range(-0.01, 0.01), H - 0.005 + rng.randf_range(0.0, 0.004), z), Vector3(W + 0.02, 0.03, D / 6.0 - 0.012), rng.randi(), rng.randf())
		return m
	# Mặt rơm và chai.
	var base := (m.v as PackedVector3Array).size()
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		m.v.append(Vector3(q.x * (W * 0.5 - 0.03), H - 0.16, q.y * (D * 0.5 - 0.03)))
		m.n.append(Vector3.UP)
		m.uv.append(_tile_uv(9, q * 0.12 + Vector2(0.5, 0.5)))
	for i: int in [0, 1, 2, 0, 2, 3]:
		m.idx.append(base + i)
	var bt := _lathe([Vector2(0.075, 0.0), Vector2(0.078, 0.20), Vector2(0.03, 0.30), Vector2(0.026, 0.42), Vector2(0.036, 0.43), Vector2(0, 0.44)], 7, T_IRON, Rect2(0.52, 0.02, 0.46, 0.96))
	for ix in 3:
		for iz in 4:
			if rng.randf() < 0.17:
				continue
			_join(m, bt, Transform3D(Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.16)),
				Vector3((ix - 1) * 0.30, H - 0.26, (iz - 1.5) * 0.29)))
	return m


func _join(m: Dictionary, o: Dictionary, xf: Transform3D) -> void:
	var base := (m.v as PackedVector3Array).size()
	m.v.append_array(xf * (o.v as PackedVector3Array))
	m.n.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (o.n as PackedVector3Array))
	m.uv.append_array(o.uv)
	for i: int in o.idx:
		m.idx.append(base + i)


func _lathe(prof: Array, seg: int, tile: int, r: Rect2) -> Dictionary:
	var m := _new()
	for j in prof.size():
		var p: Vector2 = prof[j]
		var a: Vector2 = prof[maxi(j - 1, 0)]
		var b: Vector2 = prof[mini(j + 1, prof.size() - 1)]
		var t := (b - a).normalized()
		for i in seg + 1:
			var w := TAU * i / seg
			m.v.append(Vector3(cos(w) * p.x, p.y, sin(w) * p.x))
			m.n.append(Vector3(cos(w) * t.y, -t.x, sin(w) * t.y).normalized())
			m.uv.append(_tile_uv(tile, r.position + Vector2(float(i) / seg, float(j) / (prof.size() - 1)) * r.size))
	for j in prof.size() - 1:
		for i in seg:
			var q := j * (seg + 1) + i
			for k: int in [q, q + seg + 1, q + seg + 2, q, q + seg + 2, q + 1]:
				m.idx.append(k)
	return m


func _ball(r: float) -> Dictionary:
	var prof: Array = []
	for j in 8:
		var a := PI * j / 7.0
		prof.append(Vector2(sin(a) * r, -cos(a) * r))
	return _lathe(prof, 12, T_IRON, Rect2(0.02, 0.02, 0.46, 0.96))


## Bao tải: khối phình có nếp, miệng túm lại.
func _sack(r: float, h: float, sd: int) -> Dictionary:
	var m := _new()
	var ns := FastNoiseLite.new()
	ns.seed = sd
	ns.frequency = 1.6
	var seg := 14
	var rows := 9
	for j in rows + 1:
		var v := float(j) / rows
		var rad := r * pow(sin(PI * clampf(0.10 + v * 0.86, 0.0, 1.0)), 0.45) * (1.08 - 0.25 * v)
		for i in seg + 1:
			var a := TAU * i / seg
			var d := Vector3(cos(a), 0, sin(a))
			var k := 1.0 + 0.16 * ns.get_noise_3d(d.x, v * 1.6, d.z) + 0.05 * sin(a * 5.0 + sd) * smoothstep(0.55, 1.0, v)
			m.v.append(d * rad * k + Vector3(0, h * (v + 0.05 * ns.get_noise_2d(d.x * 2.0, d.z * 2.0) * sin(PI * v)), 0))
			m.uv.append(_tile_uv(T_SACK, Vector2(float(i) / seg * 0.98 + 0.01, v * 0.55 + 0.02)))
			m.n.append(Vector3.ZERO)
	for j in rows:
		for i in seg:
			var q := j * (seg + 1) + i
			for t: Array in [[q, q + seg + 1, q + seg + 2], [q, q + seg + 2, q + 1]]:
				var nn: Vector3 = (m.v[t[2]] - m.v[t[0]]).cross(m.v[t[1]] - m.v[t[0]])
				for k2: int in t:
					m.idx.append(k2)
					m.n[k2] += nn
	for j in rows + 1:
		var s0 := j * (seg + 1)
		var sum: Vector3 = m.n[s0] + m.n[s0 + seg]
		m.n[s0] = sum
		m.n[s0 + seg] = sum
	for i in m.n.size():
		m.n[i] = (m.n[i] as Vector3).normalized()
	return m
