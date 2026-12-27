extends SceneTree
## Bước cuối của đồ nội thất (AM2): đọc gltf thô ở build/tai/house/, giảm lưới, ghi assets/house/<tên>.res.
## Chạy:  Godot --headless --path . --script res://tools/house_models.gd   (ONLY=<tên,...> để làm lại vài món)
## Mỗi file .res là một ArrayMesh có LOD, vật liệu trỏ tới assets/house/tex/. Phần mở được (cánh tủ, ngăn kéo, nắp)
## nằm trong meta "parts": [{mesh, at (Transform3D), kind "door" / "drawer" / "lid", w (bề ngang, dấu = phía cánh)}].
## Meta "flames": điểm ngọn nến. Meta "size": AABB cả món.

const RAW := "res://build/tai/house/"
const OUT := "res://assets/house/"

## tên -> [gói, số tam giác nhắm tới, {nodes: tiền tố node lấy vào (trống = tất cả), drop: bỏ, up: kê đáy về y=0}]
const LIST := {
	"bed_gothic": ["GothicBed_01", 5200, {}],
	"cabinet_gothic": ["GothicCabinet_01", 3600, {}],
	"commode": ["GothicCommode_01", 1600, {}],
	"armchair": ["ArmChair_01", 2600, {}],
	"chair_green": ["GreenChair_01", 2200, {}],
	"console": ["ClassicConsole_01", 3000, {}],
	"nightstand_dark": ["ClassicNightstand_01", 1300, {}],
	"sofa": ["Sofa_01", 2600, {}],
	"clock_tall": ["vintage_grandfather_clock_01", 3200, {}],
	"hutch": ["vintage_cabinet_01", 6000, {}],
	"rocker": ["Rockingchair_01", 2600, {}],
	"chair_carved": ["gallinera_chair", 2600, {}],
	"cupboard_low": ["gallinera_table", 2200, {}],
	"frame_a": ["fancy_picture_frame_01", 600, {}],
	"frame_b": ["fancy_picture_frame_02", 5000, {}],
	"mirror": ["ornate_mirror_01", 1500, {}],
	"table_round": ["round_wooden_table_01", 2400, {}],
	"settle": ["painted_wooden_bench", 630, {}],
	"cabinet_white": ["painted_wooden_cabinet", 1100, {}],
	"dresser_blue": ["painted_wooden_cabinet_02", 966, {}],
	"chair_blue": ["painted_wooden_chair_02", 1246, {}],
	"nightstand_blue": ["painted_wooden_nightstand", 470, {}],
	"shelf_red": ["painted_wooden_shelves", 524, {}],
	"stool_white": ["painted_wooden_stool", 676, {}],
	"table_blue": ["painted_wooden_table", 600, {}],
	"stool": ["wooden_stool_01", 700, {}],
	"table_low": ["WoodenTable_01", 952, {}],
	"shelf_worn": ["wooden_bookshelf_worn", 1600, {}],
	"side_table": ["side_table_tall_01", 1200, {}],
	"spinning_wheel": ["spinning_wheel_01", 4000, {}],
	"bust": ["marble_bust_01", 2200, {}],
	"candle_one": ["brass_candleholders", 700, {"nodes": "brass_candleholder_01"}],
	"candle_three": ["brass_candleholders", 1500, {"nodes": "brass_candleholder_02"}],
	"candle_big": ["brass_candleholders", 3200, {"nodes": "brass_candleholder_03"}],
	"goblet": ["brass_goblets", 420, {"nodes": "brass_goblet_01"}],
	"pan": ["brass_pan_01", 500, {}],
	"pot_tall": ["brass_pot_01", 600, {}],
	"pot_low": ["brass_pot_02", 500, {}],
	"plate_wood": ["carved_wooden_plate", 220, {}],
	"vase_white": ["ceramic_vase_01", 500, {}],
	"jar_white": ["ceramic_vase_02", 500, {}],
	"vase_blue": ["antique_ceramic_vase_01", 700, {}],
	"teapot": ["tea_set_01", 1000, {"nodes": "tea_set_01_teapot"}],
	"cup": ["tea_set_01", 380, {"nodes": "tea_set_01_cup_small_01"}],
	"plate_china": ["tea_set_01", 240, {"nodes": "tea_set_01_plate_large_circular"}],
	"sugar": ["tea_set_01", 600, {"nodes": "tea_set_01_sugar_cup"}],
	"chest_iron": ["treasure_chest", 7000, {}],
	"chest_wood": ["wooden_crate_01", 1500, {}],
	"barrel_wine": ["wine_barrel_01", 1500, {}],
	"basket": ["wicker_basket_01", 2400, {}],
	"basket_tall": ["wicker_basket_02", 2000, {}],
	"bucket": ["wooden_bucket_01", 900, {}],
	"tub": ["wooden_bucket_02", 3000, {}],
	"candle_wood": ["wooden_candlestick", 500, {}],
	"lantern": ["wooden_lantern_01", 1400, {}],
	"spoon": ["wooden_spoon", 160, {}],
	"board": ["wooden_cutting_board", 200, {}],
	"watch": ["vintage_pocket_watch", 700, {}],
	"bread": ["croissant", 400, {}],
	"apple": ["food_apple_01", 240, {}],
	"onion": ["yellow_onion", 240, {}],
	"ship_model": ["dutch_ship_medium", 5000, {}],
	"stool_log": ["wooden_stool_02", 900, {}],
}
const TEX_ALIAS := {"ArmChair_01": "Armchair_01"}


func _init() -> void:
	var only := OS.get_environment("ONLY")
	var total := 0
	for k: String in LIST:
		if only != "" and not only.split(",").has(k):
			continue
		total += _one(k, LIST[k])
	print("XONG tris=", total)
	quit()


func _kind(n: String, model: String) -> String:
	var s := n.to_lower()
	if model == "GothicCommode_01" and s.contains("door"):
		return "drawer"
	if model == "wooden_lantern_01" or model == "wicker_basket_02" or model == "tea_set_01" or model == "wine_barrel_01":
		return ""
	if s.contains("drawer"):
		return "drawer"
	if s.contains("door"):
		return "door"
	if s.ends_with("lid"):
		return "lid"
	if s.ends_with("_lock") or s.ends_with("_latch"):
		return "lidpart"
	return ""


func _mat(m: Material, model: String) -> Material:
	var n := m.resource_name if m != null else model
	n = TEX_ALIAS.get(n, n)
	if n == "vintage_pocket_watch_hands":
		n = "vintage_pocket_watch"
	if n.begins_with("brass_goblets_"):
		n = n.replace("goblets", "goblet")
	var p := OUT + "tex/" + n
	if not ResourceLoader.exists(p + "_a.jpg"):
		print("  THIEU ANH ", n)
		return m
	var o: BaseMaterial3D
	if ResourceLoader.exists(p + "_o.jpg"):
		o = ORMMaterial3D.new()
		o.orm_texture = load(p + "_o.jpg")
	else:
		o = StandardMaterial3D.new()
		o.roughness = 0.45 if n.begins_with("ceramic") or n.begins_with("marble") else 0.72
	o.albedo_texture = load(p + "_a.jpg")
	o.normal_enabled = true
	o.normal_texture = load(p + "_n.jpg")
	o.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	o.resource_name = n
	if model.begins_with("painted_") or model.begins_with("wooden_bucket") or model.begins_with("wicker"):
		o.cull_mode = BaseMaterial3D.CULL_DISABLED if model.begins_with("wicker") else BaseMaterial3D.CULL_BACK
	return o


func _collect(n: Node, xf: Transform3D, out: Array) -> void:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append([String(n.name), t, (n as MeshInstance3D).mesh])
	for c in n.get_children():
		_collect(c, t, out)


func _one(name: String, d: Array) -> int:
	var id: String = d[0]
	var opt: Dictionary = d[2]
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(RAW + id + "/" + id + ".gltf"), st) != OK:
		print("HONG ", id)
		return 0
	var root := doc.generate_scene(st)
	var ms: Array = []
	_collect(root, Transform3D.IDENTITY, ms)
	var body := {}
	var moving: Array = []
	var flames: Array = []
	var full := 0
	var off := Vector3.ZERO
	var pre: String = opt.get("nodes", "")
	var box := AABB()
	var first := true
	for e: Array in ms:
		if pre != "" and not String(e[0]).begins_with(pre):
			continue
		var bb: AABB = (e[1] as Transform3D) * (e[2] as Mesh).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	if pre != "":
		off = -Vector3(box.get_center().x, box.position.y, box.get_center().z)
	for e: Array in ms:
		if pre != "" and not String(e[0]).begins_with(pre):
			continue
		var kind := _kind(e[0], id)
		var xf := Transform3D(Basis.IDENTITY, off) * (e[1] as Transform3D)
		var dst := body
		if kind != "":
			var bb: AABB = (e[2] as Mesh).get_aabb()
			if xf.origin.length() < 0.001:      # gói không đặt trục xoay: tự lấy ở mép
				var piv := Vector3(bb.position.x, 0, bb.get_center().z)
				if kind != "door":
					piv = Vector3(bb.get_center().x, bb.position.y, bb.position.z)
				if kind == "lidpart":
					piv = Vector3(0, 0.30, -0.2)
				moving.append({"at": Transform3D(Basis.IDENTITY, piv), "kind": kind, "s": {}, "name": e[0]})
				xf = Transform3D(Basis.IDENTITY, -piv)
			else:
				moving.append({"at": Transform3D(Basis.IDENTITY, xf.origin), "kind": kind, "s": {}, "name": e[0]})
				xf = Transform3D(xf.basis, Vector3.ZERO)
			dst = moving[-1]["s"]
		var m: Mesh = e[2]
		for s in m.get_surface_count():
			var mat := m.surface_get_material(s)
			var mn := mat.resource_name if mat != null else id
			var arr := m.surface_get_arrays(s)
			if mn.contains("flame"):
				_flames(arr, xf, flames)
				continue
			if mn.contains("glass"):
				continue
			var n_tri := (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			full += n_tri
			if not dst.has(mn):
				dst[mn] = {"mat": _mat(mat, id), "v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(), "u": PackedVector2Array(), "i": PackedInt32Array()}
			_append(dst[mn], arr, xf)
	root.free()
	# Khoá / chốt đi theo nắp.
	var lid := {}
	for p: Dictionary in moving:
		if p["kind"] == "lid":
			lid = p
	for p: Dictionary in moving.duplicate():
		if p["kind"] == "lidpart":
			moving.erase(p)
			var dst: Dictionary = lid["s"] if not lid.is_empty() else body
			var rel: Vector3 = (p["at"] as Transform3D).origin - ((lid["at"] as Transform3D).origin if not lid.is_empty() else Vector3.ZERO)
			for mn: String in p["s"]:
				if not dst.has(mn):
					dst[mn] = {"mat": p["s"][mn]["mat"], "v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(), "u": PackedVector2Array(), "i": PackedInt32Array()}
				_join(dst[mn], p["s"][mn], rel)
	var k := minf(1.0, float(d[1]) / float(full))
	var mesh := _build(body, k)
	var tris := _tris(mesh)
	var parts: Array = []
	for p: Dictionary in moving:
		var pm := _build(p["s"], k)
		var bb := pm.get_aabb()
		tris += _tris(pm)
		parts.append({"mesh": pm, "at": p["at"], "kind": p["kind"], "w": bb.get_center().x * 2.0, "d": bb.size.z, "name": p["name"]})
	var size := mesh.get_aabb()
	for p: Dictionary in parts:
		size = size.merge((p["at"] as Transform3D) * (p["mesh"] as Mesh).get_aabb())
	mesh.set_meta("parts", parts)
	mesh.set_meta("size", size)
	mesh.set_meta("flames", flames)
	mesh.resource_name = name
	var err := ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%-16s %6d -> %5d tris  parts=%d flames=%d size=%s err=%d" % [name, full, tris, parts.size(), flames.size(), str(size), err])
	return tris


func _tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		n += (m as ArrayMesh).surface_get_array_index_len(s) / 3
	return n


func _flames(arr: Array, xf: Transform3D, out: Array) -> void:
	# Mỗi ngọn lửa là một cụm tấm nhỏ: gộp đỉnh ở gần nhau, lấy tâm.
	var groups: Array = []
	for v: Vector3 in arr[Mesh.ARRAY_VERTEX]:
		var p := xf * v
		var put := false
		for g: Array in groups:
			if Vector2(p.x - g[0].x / g[1], p.z - g[0].z / g[1]).length() < 0.03:
				g[0] += p
				g[1] += 1
				put = true
				break
		if not put:
			groups.append([p, 1])
	for g: Array in groups:
		out.append(g[0] / float(g[1]))


func _append(s: Dictionary, arr: Array, xf: Transform3D) -> void:
	var base := (s["v"] as PackedVector3Array).size()
	var nb := xf.basis.inverse().transposed()
	var v: PackedVector3Array = s["v"]
	var n: PackedVector3Array = s["n"]
	var t: PackedFloat32Array = s["t"]
	var u: PackedVector2Array = s["u"]
	var i: PackedInt32Array = s["i"]
	var av: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var an: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var at: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var au: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	for k in av.size():
		v.append(xf * av[k])
		n.append((nb * an[k]).normalized())
		u.append(au[k])
		if at.size() == av.size() * 4:
			var tt := (xf.basis * Vector3(at[k * 4], at[k * 4 + 1], at[k * 4 + 2])).normalized()
			t.append_array([tt.x, tt.y, tt.z, at[k * 4 + 3]])
	for k: int in arr[Mesh.ARRAY_INDEX]:
		i.append(base + k)
	s["v"] = v
	s["n"] = n
	s["t"] = t
	s["u"] = u
	s["i"] = i


func _join(a: Dictionary, b: Dictionary, off: Vector3) -> void:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b["v"]
	arr[Mesh.ARRAY_NORMAL] = b["n"]
	arr[Mesh.ARRAY_TANGENT] = b["t"]
	arr[Mesh.ARRAY_TEX_UV] = b["u"]
	arr[Mesh.ARRAY_INDEX] = b["i"]
	_append(a, arr, Transform3D(Basis.IDENTITY, off))


## Giảm lưới còn khoảng k phần, rồi sinh LOD xa.
func _build(src: Dictionary, k: float) -> ArrayMesh:
	var fin := ImporterMesh.new()
	for mn: String in src:
		var s: Dictionary = src[mn]
		var idx: PackedInt32Array = s["i"]
		var want := maxi(12, int(idx.size() * k))
		if k < 0.95:
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(s, idx), [], {}, null, mn)
			im.generate_lods(25.0, 60.0, [])
			var best := idx
			for l in im.get_surface_lod_count(0):
				var li := im.get_surface_lod_indices(0, l)
				if absi(li.size() - want) < absi(best.size() - want):
					best = li
			idx = best
			# generate_lods() có thể xếp lại / thêm đỉnh: chỉ số LOD chỉ đúng với mảng đỉnh lấy lại từ chính nó.
			var now := im.get_surface_arrays(0)
			if (now[Mesh.ARRAY_VERTEX] as PackedVector3Array) != (s["v"] as PackedVector3Array):
				print("  dinh doi: ", mn, " ", (s["v"] as PackedVector3Array).size(), " -> ", (now[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
			s = {"mat": s["mat"], "v": now[Mesh.ARRAY_VERTEX], "n": now[Mesh.ARRAY_NORMAL], "t": now[Mesh.ARRAY_TANGENT] if now[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array(), "u": now[Mesh.ARRAY_TEX_UV]}
		fin.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(s, idx), [], {}, s["mat"], mn)
	fin.generate_lods(25.0, 60.0, [])
	return fin.get_mesh()


## Chỉ giữ đỉnh còn dùng.
func _arrays(s: Dictionary, idx: PackedInt32Array) -> Array:
	var map := {}
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var u := PackedVector2Array()
	var o := PackedInt32Array()
	var sv: PackedVector3Array = s["v"]
	var sn: PackedVector3Array = s["n"]
	var stt: PackedFloat32Array = s["t"]
	var su: PackedVector2Array = s["u"]
	for i in idx:
		if not map.has(i):
			map[i] = v.size()
			v.append(sv[i])
			n.append(sn[i])
			u.append(su[i])
			if not stt.is_empty():
				t.append_array([stt[i * 4], stt[i * 4 + 1], stt[i * 4 + 2], stt[i * 4 + 3]])
		o.append(map[i])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = u
	arr[Mesh.ARRAY_INDEX] = o
	if not t.is_empty():
		arr[Mesh.ARRAY_TANGENT] = t
	return arr
