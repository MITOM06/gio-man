class_name Island
extends StaticBody3D
## Một hòn đảo: địa hình sinh bằng code; nhà, cây, trại, đạo cụ lấy từ các bộ asset CC0
## (Quaternius Medieval Village MegaKit, Kenney Nature / Survival / Pirate Kit).
##
## Dữ liệu cho lối chơi (toạ độ TOÀN CỤC):
##   camps  : [{ "pos": Vector3, "radius": float, "guards": Array[Vector3], "name": String }]
##   towers : [{ "base": Vector3, "top": Vector3, "name": String }]   (leo theo đoạn thẳng base → top)
##   bushes : [{ "pos": Vector3, "radius": float }]                    (bụi rậm ẩn nấp, không collision)

const NPCScript := preload("res://scripts/npc.gd")
const KIT := "res://assets/kenney_pirate/"
const VILLAGE := "res://assets/village/"
const NATURE := "res://assets/kenney_nature/"
const SURVIVAL := "res://assets/kenney_survival/"
const TOWN_H := 2.6
const TOWN_R := 62.0
const PIER_Y := 1.7
const TOWER_H := 9.0
const CAMP_R := 13.0

## Kenney Nature Kit dùng tông xanh ngọc, màu phẳng. Mỗi vật liệu được thay bằng shader có vân
## (shaders/nature_material.gdshader): [loại, màu sáng, màu tối]. Loại: 0 lá/cỏ, 1 vỏ cây, 2 đá, 3 gỗ, 4 đất, 5 màu trơn.
const NATURE_MATS := {
	"leafsGreen": [0, Color(0.27, 0.41, 0.17), Color(0.16, 0.29, 0.11)],
	"leafsDark": [0, Color(0.19, 0.31, 0.13), Color(0.11, 0.21, 0.09)],
	"grass": [0, Color(0.33, 0.46, 0.19), Color(0.22, 0.35, 0.14)],
	"leafsFall": [0, Color(0.55, 0.37, 0.15), Color(0.40, 0.25, 0.10)],
	"stone": [2, Color(0.58, 0.56, 0.52), Color(0.38, 0.37, 0.34)],
	"stoneDark": [2, Color(0.44, 0.43, 0.40), Color(0.28, 0.27, 0.26)],
	"woodBark": [1, Color(0.38, 0.28, 0.19), Color(0.19, 0.13, 0.09)],
	"woodBarkDark": [1, Color(0.28, 0.20, 0.14), Color(0.14, 0.10, 0.07)],
	"woodBirch": [1, Color(0.74, 0.70, 0.63), Color(0.40, 0.37, 0.33)],
	"wood": [3, Color(0.52, 0.37, 0.23), Color(0.36, 0.25, 0.15)],
	"woodDark": [3, Color(0.38, 0.26, 0.16), Color(0.25, 0.17, 0.10)],
	"woodInner": [3, Color(0.72, 0.58, 0.40), Color(0.56, 0.43, 0.28)],
	"dirt": [4, Color(0.42, 0.33, 0.23), Color(0.30, 0.23, 0.15)],
	"corn": [5, Color(0.78, 0.64, 0.34), Color(0.62, 0.50, 0.24)],
	"colorRed": [5, Color(0.55, 0.17, 0.13), Color(0.44, 0.12, 0.09)],
	"colorRedDark": [5, Color(0.42, 0.12, 0.10), Color(0.32, 0.09, 0.07)],
	"colorPurple": [5, Color(0.42, 0.31, 0.50), Color(0.32, 0.23, 0.40)],
	"colorYellow": [5, Color(0.78, 0.64, 0.26), Color(0.62, 0.50, 0.18)],
	"colorTan": [5, Color(0.64, 0.51, 0.36), Color(0.52, 0.40, 0.27)],
}
## Màu cũ (giữ lại cho code ngoài nếu có tham chiếu).
const NATURE_COLORS := {
	"leafsGreen": Color(0.24, 0.48, 0.16), "leafsDark": Color(0.15, 0.34, 0.13), "grass": Color(0.36, 0.58, 0.20),
	"stone": Color(0.60, 0.59, 0.56), "stoneDark": Color(0.45, 0.44, 0.42),
	"woodBark": Color(0.40, 0.28, 0.18), "woodBarkDark": Color(0.31, 0.21, 0.14), "wood": Color(0.56, 0.39, 0.24),
	"woodDark": Color(0.42, 0.28, 0.17), "dirt": Color(0.45, 0.35, 0.25), "woodBirch": Color(0.78, 0.70, 0.58),
}

static var _scene_cache := {}
static var _mats := {}
static var _piece_cache := {}
static var _merged_cache := {}
static var _house_cache := {}
## Đặt false để dựng đảo không có NPC (scene thử).
static var spawn_npcs := true

var def: Dictionary = {}
var radius := 200.0
var has_port := false
var port_dir := Vector2.RIGHT      # hướng từ tâm đảo ra biển tại cảng (toạ độ XZ)
var town_center := Vector2.ZERO    # toạ độ cục bộ
var shore_r := 0.0
var pier_end := Vector3.ZERO       # toàn cục: chỗ nhân vật lên/xuống tàu
var mooring := Transform3D()       # toàn cục: chỗ tàu neo
var npcs: Array = []
var chests: Array = []
var outline := PackedVector2Array()   # đường bờ biển (toàn cục XZ) cho bản đồ
var camps: Array = []
var towers: Array = []
var bushes: Array = []
var houses_built := 0

var _noise := FastNoiseLite.new()
var _coast := FastNoiseLite.new()
var _forest := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _mm := {}            # đường dẫn model -> Array[Transform3D] (gom lại thành MultiMesh)
var _blocked: Array = [] # [Vector2 tâm cục bộ, bán kính]: chỗ không rải cây
var _roads: Array = []   # các đoạn đường [Vector2 a, Vector2 b] để tô màu đất
var _prop_body := RID()
var _shapes: Array = []  # giữ tham chiếu Shape3D đã đưa vào PhysicsServer
var _cyl_cache := {}
var _flames: Array = []  # lửa trại: {light, seed, base} — đèn chập chờn trong _process


func setup(d: Dictionary) -> void:
	def = d
	name = str(d["id"])
	radius = float(d["r"])
	position = Vector3(float(d["x"]), 0.0, float(d["z"]))
	collision_layer = 1
	collision_mask = 0
	_rng.seed = int(d["seed"])
	_noise.seed = int(d["seed"])
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0 / (radius * 0.42)
	_noise.fractal_octaves = 4
	_coast.seed = int(d["seed"]) + 77
	_coast.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_coast.frequency = 1.0 / (radius * 0.8)
	_forest.seed = int(d["seed"]) + 191
	_forest.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_forest.frequency = 1.0 / 55.0
	if d.has("port"):
		has_port = true
		port_dir = Vector2.from_angle(deg_to_rad(float(d["port_angle"])))
		var raw := _find_shore(port_dir, true)
		town_center = port_dir * (raw - 42.0)
		shore_r = _find_shore(port_dir, false)
		_blocked.append([town_center, TOWN_R * 0.8])
		_roads.append([port_dir * (shore_r - 14.0), town_center - port_dir * 30.0])
	# Chọn vị trí trước khi dựng địa hình để tô màu đất và chừa chỗ không rải cây.
	var tower_spot := _pick_tower_spot()
	var camp_spots := _pick_camp_spots(tower_spot)
	_build_terrain()
	_build_outline()
	if has_port:
		_build_port()
	_build_tower(tower_spot)
	for i in camp_spots.size():
		_build_camp(camp_spots[i], i, camp_spots.size())
	_place_chests()
	_scatter_props()
	_flush_multimeshes()


# ---------- Độ cao ----------

func _raw_height(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z) / radius
	var rr := r + _coast.get_noise_2d(x, z) * 0.16
	var base := lerpf(-10.0, 3.0, smoothstep(1.0, 0.7, rr))
	var inland := smoothstep(0.66, 0.2, rr)
	var n := _noise.get_noise_2d(x, z) * 0.5 + 0.5
	return base + pow(n, 1.6) * float(def["h"]) * inland


func height_local(x: float, z: float) -> float:
	var h := _raw_height(x, z)
	if has_port:
		var d := Vector2(x, z).distance_to(town_center)
		if d < TOWN_R:
			h = lerpf(h, TOWN_H, smoothstep(TOWN_R, TOWN_R * 0.55, d))
	return h


## Độ cao địa hình tại toạ độ toàn cục; ngoài đảo trả về đáy biển sâu.
func height_at(gx: float, gz: float) -> float:
	var x := gx - position.x
	var z := gz - position.z
	if x * x + z * z > radius * radius * 1.4:
		return -30.0
	return height_local(x, z)


func _find_shore(dir: Vector2, raw: bool) -> float:
	var r := radius * 1.25
	while r > 0.0:
		var h := _raw_height(dir.x * r, dir.y * r) if raw else height_local(dir.x * r, dir.y * r)
		if h > 0.25:
			return r
		r -= 1.0
	return radius * 0.5


func surface_point(lx: float, lz: float) -> Vector3:
	return Vector3(position.x + lx, height_local(lx, lz), position.z + lz)


func _lp(l2: Vector2, dy := 0.0) -> Vector3:
	return Vector3(l2.x, height_local(l2.x, l2.y) + dy, l2.y)


func _gp(l2: Vector2, dy := 0.0) -> Vector3:
	return Vector3(position.x + l2.x, height_local(l2.x, l2.y) + dy, position.z + l2.y)


func _slope_at(x: float, z: float) -> float:
	var h := height_local(x, z)
	return maxf(absf(height_local(x + 2.0, z) - h), absf(height_local(x, z + 2.0) - h)) * 0.5


func _is_blocked(p: Vector2, margin := 0.0) -> bool:
	for b: Array in _blocked:
		if p.distance_to(b[0]) < float(b[1]) + margin:
			return true
	return false


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ---------- Địa hình ----------

func _build_terrain() -> void:
	var ext := radius * 1.18
	var n := clampi(int(ext * 2.0 / 4.5), 60, 170)
	var step := ext * 2.0 / float(n)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize((n + 1) * (n + 1))
	cols.resize(verts.size())
	norms.resize(verts.size())
	var heights := PackedFloat32Array()
	heights.resize(verts.size())
	for j in n + 1:
		for i in n + 1:
			var x := -ext + i * step
			var z := -ext + j * step
			heights[j * (n + 1) + i] = height_local(x, z)
	var sand := Color(0.87, 0.80, 0.63)
	var wet := Color(0.64, 0.58, 0.45)
	var grass := Color(0.32, 0.44, 0.21)
	var grass2 := Color(0.22, 0.33, 0.15)
	var rock := Color(0.46, 0.44, 0.41)
	var dirt := Color(0.52, 0.42, 0.30)
	var earth := Color(0.55, 0.47, 0.35)    # đất nện trong thị trấn
	for j in n + 1:
		for i in n + 1:
			var k := j * (n + 1) + i
			var h := heights[k]
			var x := -ext + i * step
			var z := -ext + j * step
			verts[k] = Vector3(x, h, z)
			var hl := heights[k - 1] if i > 0 else h
			var hr := heights[k + 1] if i < n else h
			var hd := heights[k - (n + 1)] if j > 0 else h
			var hu := heights[k + (n + 1)] if j < n else h
			var nrm := Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
			norms[k] = nrm
			var slope := 1.0 - nrm.y
			var c := wet.lerp(sand, smoothstep(-0.5, 0.8, h))
			var gmix := smoothstep(2.9, 4.6, h + _coast.get_noise_2d(x * 3.0, z * 3.0) * 1.2)
			c = c.lerp(grass.lerp(grass2, smoothstep(8.0, 30.0, h)), gmix)
			c = c.lerp(rock, smoothstep(0.16, 0.34, slope))
			var p2 := Vector2(x, z)
			if has_port:
				var dt := p2.distance_to(town_center)
				c = c.lerp(earth, smoothstep(TOWN_R * 0.72, TOWN_R * 0.45, dt) * 0.92)
			for rd: Array in _roads:
				c = c.lerp(dirt, smoothstep(float(rd[2]) if rd.size() > 2 else 7.0, 2.0, _seg_dist(p2, rd[0], rd[1])) * 0.85)
			cols[k] = c
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			var b := a + 1
			var c2 := a + (n + 1)
			var d2 := c2 + 1
			# Bỏ ô nằm hẳn dưới đáy sâu để nhẹ hơn.
			if heights[a] < -9.5 and heights[b] < -9.5 and heights[c2] < -9.5 and heights[d2] < -9.5:
				continue
			idx.append_array(PackedInt32Array([a, b, d2, a, d2, c2]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = _terrain_mat()
	add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	add_child(cs)


static func _terrain_mat() -> ShaderMaterial:
	if _mats.has("terrain"):
		return _mats["terrain"]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/terrain_material.gdshader")
	m.set_shader_parameter("noise_a", _noise_tex(false))
	m.set_shader_parameter("noise_n", _noise_tex(true))
	_mats["terrain"] = m
	return m


func _build_outline() -> void:
	for i in 40:
		var a := TAU * i / 40.0
		var dir := Vector2(cos(a), sin(a))
		var r := _find_shore(dir, false)
		outline.append(Vector2(position.x + dir.x * r, position.z + dir.y * r))


# ---------- Nạp và ghép asset ----------

## Nạp PackedScene của một model (có cache). Model Kenney Pirate / Survival được đổi vật liệu
## sang chất liệu thật ngay lần nạp đầu (đổi trên chính mesh nên mọi bản sao đều dùng chung).
static func scene(path: String) -> PackedScene:
	if not _scene_cache.has(path):
		var ps: PackedScene = load(path)
		_scene_cache[path] = ps
		if ps != null and (path.begins_with(KIT) or path.begins_with(SURVIVAL)):
			var stone := false
			for k: String in ["tower", "castle", "rock", "campfire-pit", "stone", "hole"]:
				if path.get_file().contains(k):
					stone = true
			var n := ps.instantiate()
			_patch_colormap(n, stone)
			n.free()
	return _scene_cache[path]


static func _patch_colormap(n: Node, stone: bool) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh := (n as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			var mt := mesh.surface_get_material(si)
			if mt is BaseMaterial3D and (mt as BaseMaterial3D).albedo_texture != null:
				var tex := (mt as BaseMaterial3D).albedo_texture
				if tex.resource_path.contains("colormap"):
					mesh.surface_set_material(si, _prop_mat(tex, stone))
	for c in n.get_children():
		_patch_colormap(c, stone)


## Nhiễu dùng chung cho các shader chất liệu (ảnh xám và bản pháp tuyến).
static func _noise_tex(normal: bool) -> Texture2D:
	var key := "noise_n" if normal else "noise_a"
	if _mats.has(key):
		return _mats[key]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_octaves = 4
	n.seed = 1234
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	if normal:
		t.as_normal_map = true
		t.bump_strength = 5.0
	_mats[key] = t
	return t


## Vật liệu thật cho đạo cụ Kenney dùng bảng màu "colormap": gỗ, sắt, vải, đồng (stone = màu xám là đá).
static func _prop_mat(atlas: Texture2D, stone: bool) -> ShaderMaterial:
	var key := "prop_%s_%s" % [atlas.resource_path, stone]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/prop_material.gdshader")
	m.set_shader_parameter("atlas", atlas)
	m.set_shader_parameter("noise_a", _noise_tex(false))
	m.set_shader_parameter("noise_n", _noise_tex(true))
	m.set_shader_parameter("stone_mode", 1.0 if stone else 0.0)
	m.set_shader_parameter("scale", 1.6)
	_mats[key] = m
	return m


static func _nature_mat(name: String) -> ShaderMaterial:
	var key := "nat_" + name
	if _mats.has(key):
		return _mats[key]
	var d: Array = NATURE_MATS[name]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/nature_material.gdshader")
	m.set_shader_parameter("kind", int(d[0]))
	m.set_shader_parameter("color_a", d[1])
	m.set_shader_parameter("color_b", d[2])
	m.set_shader_parameter("noise_a", _noise_tex(false))
	m.set_shader_parameter("noise_n", _noise_tex(true))
	_mats[key] = m
	return m


## Model của Kenney Pirate Kit (giữ cho code cũ ở world.gd dùng).
static func kit(model: String) -> Node3D:
	var n: Node3D = scene(KIT + model + ".glb").instantiate()
	return n


static func _collect(n: Node, xf: Transform3D, out: Array) -> void:
	if n is Node3D:
		xf = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out.append([(n as MeshInstance3D).mesh, xf])
	for c in n.get_children():
		_collect(c, xf, out)


## Danh sách [Mesh, Transform3D] của một file model (đường dẫn res:// đầy đủ).
static func _pieces(path: String) -> Array:
	if _piece_cache.has(path):
		return _piece_cache[path]
	var out: Array = []
	var ps: PackedScene = scene(path)
	if ps == null:
		push_warning("Island: thiếu asset " + path)
	else:
		var n := ps.instantiate()
		_collect(n, Transform3D.IDENTITY, out)
		n.free()
	_piece_cache[path] = out
	return out


## Gộp một model vào bộ SurfaceTool theo vật liệu (để cả căn nhà chỉ còn vài draw call).
static func _append(sts: Dictionary, mats: Dictionary, path: String, xf: Transform3D) -> void:
	for e: Array in _pieces(path):
		var mesh: Mesh = e[0]
		for s in mesh.get_surface_count():
			var m: Material = mesh.surface_get_material(s)
			var key := "mat%d" % s
			if m != null and m.resource_name != "":
				key = m.resource_name
				if path.begins_with(NATURE) and NATURE_MATS.has(key):
					m = _nature_mat(key)
					key = "nat_" + key
			if not sts.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				sts[key] = st
				mats[key] = m
			(sts[key] as SurfaceTool).append_from(mesh, s, xf * (e[1] as Transform3D))


static func _append_box(sts: Dictionary, mats: Dictionary, key: String, mat: Material, size: Vector3, xf: Transform3D) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	if not sts.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts[key] = st
		mats[key] = mat
	(sts[key] as SurfaceTool).append_from(bm, 0, xf)


static func _commit(sts: Dictionary, mats: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key: String in sts:
		(sts[key] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[key])
	return mesh


## Một model gộp thành một mesh duy nhất (dùng cho MultiMesh).
static func _merged(path: String) -> ArrayMesh:
	if _merged_cache.has(path):
		return _merged_cache[path]
	var sts := {}
	var mats := {}
	_append(sts, mats, path, Transform3D.IDENTITY)
	var m := _commit(sts, mats)
	_merged_cache[path] = m
	return m


func _mm_add(path: String, lpos: Vector3, yaw: float, s: float) -> void:
	_mm_add_xf(path, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), lpos))


func _mm_add_xf(path: String, xf: Transform3D) -> void:
	if not _mm.has(path):
		_mm[path] = []
	(_mm[path] as Array).append(xf)


## Một tấm rào chạy dọc trục X của model, "xô lệch" theo dốc để chân từng cọc bám mặt đất
## (cọc vẫn đứng thẳng, không nghiêng như khi xoay cả tấm). half_w = nửa chiều dài tấm (m).
func _mm_add_slope(path: String, lpos: Vector3, yaw: float, s: float, half_w: float, sink := 0.2) -> void:
	var b := Basis(Vector3.UP, yaw)
	var t := b.x
	var h0 := height_local(lpos.x - t.x * half_w, lpos.z - t.z * half_w)
	var h1 := height_local(lpos.x + t.x * half_w, lpos.z + t.z * half_w)
	var slope := (h1 - h0) / (2.0 * half_w)
	var bx := (t + Vector3.UP * slope) * s
	var xf := Transform3D(Basis(bx, Vector3.UP * s, b.z * s), Vector3(lpos.x, (h0 + h1) * 0.5 - sink, lpos.z))
	_mm_add_xf(path, xf)


func _flush_multimeshes() -> void:
	for path: String in _mm:
		var xfs: Array = _mm[path]
		var mesh := _merged(path)
		if mesh.get_surface_count() == 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var small := path.contains("grass") or path.contains("flower") or path.contains("mushroom") or path.contains("plant_flat")
		if small:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = radius + 260.0
		else:
			mi.visibility_range_end = radius + 2600.0
		add_child(mi)
	_mm.clear()


## Collision cho cây, đá, nhà… được thêm thẳng vào PhysicsServer3D (một body tĩnh riêng của đảo),
## nên hàng nghìn vật cản không tốn node nào. Tia đạn pháo vẫn nhận "collider" là chính đảo này.
func _prop_body_rid() -> RID:
	if _prop_body.is_valid():
		return _prop_body
	_prop_body = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(_prop_body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(_prop_body, get_world_3d().space)
	PhysicsServer3D.body_set_collision_layer(_prop_body, 1)
	PhysicsServer3D.body_set_collision_mask(_prop_body, 0)
	PhysicsServer3D.body_set_state(_prop_body, PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
	PhysicsServer3D.body_attach_object_instance_id(_prop_body, get_instance_id())
	return _prop_body


func _add_shape(shape: Shape3D, xf: Transform3D) -> void:
	if not is_inside_tree():
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = xf
		add_child(cs)
		return
	_shapes.append(shape)
	PhysicsServer3D.body_add_shape(_prop_body_rid(), shape.get_rid(), xf)


func _exit_tree() -> void:
	if _prop_body.is_valid():
		PhysicsServer3D.free_rid(_prop_body)
		_prop_body = RID()


func _collide_cyl(lpos: Vector3, r: float, h: float) -> void:
	var key := "%.2f_%.2f" % [r, h]
	if not _cyl_cache.has(key):
		var cyl := CylinderShape3D.new()
		cyl.radius = r
		cyl.height = h
		_cyl_cache[key] = cyl
	_add_shape(_cyl_cache[key], Transform3D(Basis(), lpos + Vector3(0, h * 0.5, 0)))


func _collide_box(lpos: Vector3, size: Vector3, yaw: float) -> void:
	var bs := BoxShape3D.new()
	bs.size = size
	_add_shape(bs, Transform3D(Basis(Vector3.UP, yaw), lpos))


## Đặt một model riêng lẻ (đạo cụ lớn, ít). path = res:// đầy đủ.
func _place(path: String, lpos: Vector3, yaw: float, s: float, collide_r := 0.0, collide_h := 0.0) -> Node3D:
	if path.begins_with(NATURE):
		var mi := MeshInstance3D.new()
		mi.mesh = _merged(path)
		mi.position = lpos
		mi.rotation.y = yaw
		mi.scale = Vector3.ONE * s
		add_child(mi)
		if collide_r > 0.0:
			_collide_cyl(lpos, collide_r, collide_h)
		return mi
	var ps: PackedScene = scene(path)
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	n.position = lpos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	add_child(n)
	if collide_r > 0.0:
		_collide_cyl(lpos, collide_r, collide_h)
	return n


func _add_prop(model: String, lpos: Vector3, yaw: float, s: float, collide_r := 0.0, collide_h := 0.0) -> Node3D:
	return _place(KIT + model + ".glb", lpos, yaw, s, collide_r, collide_h)


static func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var key := c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		_mats[key] = m
	return _mats[key]


## Vật liệu có texture lấy từ bộ village (gỗ, đá), phủ kiểu triplanar.
static func _tex_mat(key: String, tex: String, tint: Color, scale: float) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.9
	var t: Texture2D = load(VILLAGE + tex)
	if t != null:
		m.albedo_texture = t
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
	_mats[key] = m
	return m


## Vân gỗ tự sinh (ảnh xám) để nhân với màu; dùng cho cầu tàu, tháp canh, cột đèn.
static func _plank_tex() -> ImageTexture:
	if _mats.has("plank_tex"):
		return _mats["plank_tex"]
	var img := Image.create(128, 128, true, Image.FORMAT_RGB8)
	var n := FastNoiseLite.new()
	n.frequency = 0.09
	for y in 128:
		for x in 128:
			var plank: int = y / 16
			var edge: float = 0.68 if (y % 16) == 0 else 1.0
			var grain: float = 0.88 + 0.12 * n.get_noise_2d(x * 0.5 + plank * 37.0, y * 4.0)
			var tone: float = 0.90 + 0.10 * sin(plank * 12.9898)
			var g: float = clampf(edge * grain * tone, 0.0, 1.0)
			img.set_pixel(x, y, Color(g, g, g))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_mats["plank_tex"] = t
	return t


static func _plank_mat(key: String, tint: Color) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _plank_tex()
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.6
	m.roughness = 0.9
	_mats[key] = m
	return m


static func _wood_mat() -> StandardMaterial3D:
	return _plank_mat("wood", Color(0.52, 0.38, 0.24))


func _box(lpos: Vector3, size: Vector3, yaw: float, mat: Variant, solid := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(mat) if mat is Color else (mat as Material)
	mi.position = lpos
	mi.rotation.y = yaw
	add_child(mi)
	if solid:
		_collide_box(lpos, size, yaw)
	return mi


# ---------- Nhà (ghép từ Medieval Village MegaKit) ----------

## Dựng một căn nhà W x D mét (bội số 2), mái dốc dọc trục Z, mặt tiền có cửa ở +Z. Gốc toạ độ ở tâm nền.
static func house_mesh(W: int, D: int, floors: int, brick_ground: bool, variant: int) -> ArrayMesh:
	var key := "%d_%d_%d_%s_%d" % [W, D, floors, brick_ground, variant]
	if _house_cache.has(key):
		return _house_cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var sts := {}
	var mats := {}
	var V := VILLAGE
	for f in floors:
		var y := f * 3.0
		var brick := brick_ground and f == 0
		var wn := "Wall_UnevenBrick_" if brick else "Wall_Plaster_"
		for side in 4:
			var n: int = (W if side < 2 else D) / 2
			for i in n:
				var off := -n + 1.0 + 2.0 * i
				var xf: Transform3D
				match side:
					0:
						xf = Transform3D(Basis(), Vector3(off, y, D * 0.5))
					1:
						xf = Transform3D(Basis(Vector3.UP, PI), Vector3(-off, y, -D * 0.5))
					2:
						xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(W * 0.5, y, -off))
					_:
						xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-W * 0.5, y, off))
				var kind := "Straight"
				if f == 0 and side == 0 and i == n / 2:
					kind = "Door_Flat"
				else:
					var r := rng.randf()
					if r < 0.40:
						kind = "Window_Wide_Flat"
					elif r < 0.58:
						kind = "Window_Wide_Round"
					elif r < 0.70:
						kind = "Window_Thin_Round"
					elif r < 0.80 and not brick:
						kind = "WoodGrid"
				_append(sts, mats, V + wn + kind + ".gltf", xf)
				match kind:
					"Door_Flat":
						_append(sts, mats, V + ("DoorFrame_Flat_Brick" if brick else "DoorFrame_Flat_WoodDark") + ".gltf", xf)
						_append(sts, mats, V + ("Door_1_Flat" if variant % 2 == 0 else "Door_4_Flat") + ".gltf", xf * Transform3D(Basis(), Vector3(-0.51, 0.0, -0.08)))
					"Window_Wide_Flat":
						_append(sts, mats, V + "Window_Wide_Flat1.gltf", xf)
						if rng.randf() < 0.6:
							_append(sts, mats, V + "WindowShutters_Wide_Flat_Open.gltf", xf)
					"Window_Wide_Round":
						_append(sts, mats, V + "Window_Wide_Round1.gltf", xf)
						if rng.randf() < 0.6:
							_append(sts, mats, V + "WindowShutters_Wide_Round_Open.gltf", xf)
					"Window_Thin_Round":
						_append(sts, mats, V + "Window_Thin_Round1.gltf", xf)
						if rng.randf() < 0.6:
							_append(sts, mats, V + "WindowShutters_Thin_Round_Open.gltf", xf)
		for cx: float in [-1.0, 1.0]:
			for cz: float in [-1.0, 1.0]:
				_append(sts, mats, V + "Corner_Exterior_Wood.gltf", Transform3D(Basis(), Vector3(cx * W * 0.5, y, cz * D * 0.5)))
	var top := floors * 3.0
	_append(sts, mats, V + "Roof_RoundTiles_%dx%d.gltf" % [W, D], Transform3D(Basis(), Vector3(0, top, 0)))
	_append(sts, mats, V + "Roof_Front_Brick%d.gltf" % W, Transform3D(Basis(), Vector3(0, top, D * 0.5)))
	_append(sts, mats, V + "Roof_Front_Brick%d.gltf" % W, Transform3D(Basis(Vector3.UP, PI), Vector3(0, top, -D * 0.5)))
	if variant % 3 != 1:
		_append(sts, mats, V + "Prop_Chimney.gltf", Transform3D(Basis(), Vector3(W * 0.24, top + W * 0.18, -D * 0.2)))
	# Móng đá và khối tối bên trong (để nhìn qua cửa sổ không thấy xuyên nhà).
	_append_box(sts, mats, "foundation", _tex_mat("stone", "T_UnevenBrick_BaseColor.png", Color(0.80, 0.78, 0.74), 0.3),
		Vector3(W + 0.7, 2.4, D + 0.7), Transform3D(Basis(), Vector3(0, -1.15, 0)))
	_append_box(sts, mats, "inside", _mat(Color(0.05, 0.04, 0.04), 1.0),
		Vector3(W - 0.7, top - 0.1, D - 0.7), Transform3D(Basis(), Vector3(0, top * 0.5, 0)))
	var mesh := _commit(sts, mats)
	_house_cache[key] = mesh
	return mesh


## Tháp đá 4 x 4 m cao 4 tầng, mái chóp ngói. Cửa ở +Z.
static func fort_tower_mesh() -> ArrayMesh:
	if _house_cache.has("fort"):
		return _house_cache["fort"]
	var sts := {}
	var mats := {}
	var V := VILLAGE
	for f in 4:
		var y := f * 3.0
		for side in 4:
			for i in 2:
				var off := -1.0 + 2.0 * i
				var xf: Transform3D
				match side:
					0:
						xf = Transform3D(Basis(), Vector3(off, y, 2.0))
					1:
						xf = Transform3D(Basis(Vector3.UP, PI), Vector3(-off, y, -2.0))
					2:
						xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(2.0, y, -off))
					_:
						xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-2.0, y, off))
				var kind := "Straight"
				if f == 0 and side == 0 and i == 1:
					kind = "Door_Round"
				elif f >= 1 and i == (f + side) % 2:
					kind = "Window_Thin_Round"
				_append(sts, mats, V + "Wall_UnevenBrick_" + kind + ".gltf", xf)
				if kind == "Door_Round":
					_append(sts, mats, V + "DoorFrame_Round_Brick.gltf", xf)
					_append(sts, mats, V + "Door_1_Round.gltf", xf * Transform3D(Basis(), Vector3(-0.51, 0.0, -0.08)))
				elif kind == "Window_Thin_Round":
					_append(sts, mats, V + "Window_Thin_Round1.gltf", xf)
		for cx: float in [-1.0, 1.0]:
			for cz: float in [-1.0, 1.0]:
				_append(sts, mats, V + "Corner_Exterior_Wood.gltf", Transform3D(Basis(), Vector3(cx * 2.0, y, cz * 2.0)))
	_append(sts, mats, V + "Roof_Tower_RoundTiles.gltf", Transform3D(Basis(), Vector3(0, 12.0, 0)))
	_append_box(sts, mats, "foundation", _tex_mat("stone", "T_UnevenBrick_BaseColor.png", Color(0.80, 0.78, 0.74), 0.3),
		Vector3(4.8, 3.0, 4.8), Transform3D(Basis(), Vector3(0, -1.45, 0)))
	_append_box(sts, mats, "inside", _mat(Color(0.05, 0.04, 0.04), 1.0), Vector3(3.3, 11.9, 3.3), Transform3D(Basis(), Vector3(0, 6.0, 0)))
	var mesh := _commit(sts, mats)
	_house_cache["fort"] = mesh
	return mesh


## Đặt nhà tại vị trí cục bộ l2, mặt tiền quay về hướng yaw. Trả về false nếu đất quá dốc / quá sát nước.
func _house(l2: Vector2, yaw: float, W: int, D: int, floors: int, brick_ground: bool, variant: int) -> bool:
	var fz := Vector2(sin(yaw), cos(yaw))
	var fx := Vector2(cos(yaw), -sin(yaw))
	var lo := 999.0
	var hi := -999.0
	for cx: float in [-0.5, 0.0, 0.5]:
		for cz: float in [-0.5, 0.0, 0.5]:
			var q := l2 + fx * (W * cx) + fz * (D * cz)
			var h := height_local(q.x, q.y)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	if lo < 1.3 or hi - lo > 1.9:
		return false
	var mi := MeshInstance3D.new()
	mi.mesh = house_mesh(W, D, floors, brick_ground, variant)
	mi.position = Vector3(l2.x, hi + 0.05, l2.y)
	mi.rotation.y = yaw
	mi.visibility_range_end = 1800.0
	add_child(mi)
	var top := floors * 3.0
	_collide_box(Vector3(l2.x, hi + (top - 1.5) * 0.5, l2.y), Vector3(W + 0.3, top + 1.5, D + 0.3), yaw)
	# Mái: lăng trụ tam giác dọc theo Z cục bộ (đầu hồi ở hai đầu Z), đứng / chạy được trên mái.
	var rh := 0.57 * W + 1.45
	var hw := W * 0.5 + 0.7
	var hd := D * 0.5 + 0.3
	var pts := PackedVector3Array([
		Vector3(-hw, top - 0.45, -hd), Vector3(hw, top - 0.45, -hd), Vector3(0, top + rh, -hd),
		Vector3(-hw, top - 0.45, hd), Vector3(hw, top - 0.45, hd), Vector3(0, top + rh, hd),
	])
	var roof := ConvexPolygonShape3D.new()
	roof.points = pts
	_add_shape(roof, Transform3D(Basis(Vector3.UP, yaw), Vector3(l2.x, hi + 0.05, l2.y)))
	return true


# ---------- Cây, đá, cỏ ----------

func _scatter_props() -> void:
	var palms := ["tree_palmDetailedTall", "tree_palmTall", "tree_palmBend", "tree_palmDetailedTall"]
	var rocks := ["rock_largeA", "rock_largeB", "rock_largeC", "rock_largeD", "rock_largeE", "rock_largeF", "rock_tallA", "rock_tallB", "rock_tallC", "rock_tallD"]
	var trees := ["tree_default", "tree_oak", "tree_detailed", "tree_fat", "tree_default_dark", "tree_oak_dark", "tree_detailed_dark", "tree_tall", "tree_thin", "tree_plateau"]
	var shrubs := ["plant_bush", "plant_bushDetailed", "plant_bushLarge", "plant_bushSmall", "plant_bushTriangle"]
	var tufts := ["grass_large", "grass", "grass_leafsLarge", "plant_flatTall", "plant_flatShort"]
	var flowers := ["flower_redA", "flower_yellowA", "flower_purpleA", "flower_redB", "flower_yellowB", "flower_purpleB"]
	var extras := ["stump_old", "stump_round", "log", "log_stack", "mushroom_redGroup", "mushroom_tanGroup", "rock_smallA", "rock_smallB"]
	var cap_palm := int(radius * 0.7)
	var cap_tree := int(radius * 1.6)
	var cap_rock := int(radius * 0.22)
	var n_palm := 0
	var n_tree := 0
	var n_rock := 0
	var tries := int(radius * 22.0)
	for t in tries:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * radius * 0.95
		var x := cos(a) * r
		var z := sin(a) * r
		var h := height_local(x, z)
		if h < 0.6:
			continue
		var p2 := Vector2(x, z)
		if _is_blocked(p2):
			continue
		var slope := _slope_at(x, z)
		var roll := _rng.randf()
		var yaw := _rng.randf() * TAU
		var wood := _forest.get_noise_2d(x, z)
		if roll < 0.14:
			# Cọ ở dải bờ biển
			if h > 1.3 and h < 9.0 and slope < 0.45 and n_palm < cap_palm:
				var s := _rng.randf_range(5.0, 7.5)
				_mm_add(NATURE + palms[_rng.randi() % palms.size()] + ".glb", Vector3(x, h - 0.15, z), yaw, s)
				_collide_cyl(Vector3(x, h, z), 0.3, 3.0)
				n_palm += 1
		elif roll < 0.42:
			# Cây rừng mọc thành mảng phía trong
			if h > 4.6 and slope < 0.5 and wood > -0.1 and n_tree < cap_tree:
				var s2 := _rng.randf_range(4.2, 6.8) * (1.0 + maxf(wood, 0.0) * 0.5)
				_mm_add(NATURE + trees[_rng.randi() % trees.size()] + ".glb", Vector3(x, h - 0.1, z), yaw, s2)
				_collide_cyl(Vector3(x, h, z), 0.4, 3.0)
				n_tree += 1
		elif roll < 0.47:
			if n_rock < cap_rock and (h < 2.2 or slope > 0.12 or h > 12.0):
				var s3 := _rng.randf_range(2.6, 6.5)
				var m: String = rocks[_rng.randi() % rocks.size()]
				_mm_add(NATURE + m + ".glb", Vector3(x, h - 0.2, z), yaw, s3)
				var rr := (0.33 if m.begins_with("rock_tall") else 0.42) * s3
				_collide_cyl(Vector3(x, h - 0.3, z), snappedf(rr, 0.25), snappedf((0.75 if m.begins_with("rock_tall") else 0.3) * s3 + 0.3, 0.5))
				n_rock += 1
		elif roll < 0.60:
			if h > 3.2 and slope < 0.6:
				_mm_add(NATURE + shrubs[_rng.randi() % shrubs.size()] + ".glb", Vector3(x, h - 0.05, z), yaw, _rng.randf_range(2.6, 4.2))
		elif roll < 0.90:
			if h > 3.0 and slope < 0.7:
				_mm_add(NATURE + tufts[_rng.randi() % tufts.size()] + ".glb", Vector3(x, h - 0.02, z), yaw, _rng.randf_range(2.2, 3.6))
		elif roll < 0.97:
			if h > 3.2 and slope < 0.5:
				_mm_add(NATURE + flowers[_rng.randi() % flowers.size()] + ".glb", Vector3(x, h - 0.02, z), yaw, _rng.randf_range(2.4, 3.4))
		else:
			if h > 3.5 and slope < 0.4 and wood > -0.2:
				_mm_add(NATURE + extras[_rng.randi() % extras.size()] + ".glb", Vector3(x, h - 0.03, z), yaw, _rng.randf_range(2.6, 3.8))


## Một bụi rậm ẩn nấp: cụm bụi cao ngang ngực, không collision; ghi vào `bushes`.
func _hide_bush(l2: Vector2, r: float) -> void:
	var h := height_local(l2.x, l2.y)
	if h < 1.0:
		return
	bushes.append({"pos": Vector3(position.x + l2.x, h, position.z + l2.y), "radius": r})
	_blocked.append([l2, r + 0.5])
	var count := int(4.0 + r * 2.5)
	for i in count:
		var a := TAU * i / float(count) + _rng.randf() * 0.6
		var d := (0.0 if i == 0 else _rng.randf_range(0.35, 0.9) * r)
		var q := l2 + Vector2(cos(a), sin(a)) * d
		var s := _rng.randf_range(4.2, 5.4)
		var m := "plant_bushDetailed" if i % 3 != 2 else "plant_bushLarge"
		if m == "plant_bushLarge":
			s *= 1.5
		_mm_add(NATURE + m + ".glb", Vector3(q.x, height_local(q.x, q.y) - 0.1, q.y), _rng.randf() * TAU, s)


# ---------- Cảng ----------

func _add_npc(l2: Vector2, outfit: String, display: String, role: String, lines: Array) -> void:
	if not spawn_npcs:
		return
	var n := Node3D.new()
	n.set_script(NPCScript)
	add_child(n)
	n.position = Vector3(l2.x, height_local(l2.x, l2.y), l2.y)
	n.call("setup", outfit, display, role, lines)
	npcs.append(n)


func _lamp(l2: Vector2) -> void:
	var g := _lp(l2)
	_box(g + Vector3(0, 1.5, 0), Vector3(0.16, 3.0, 0.16), 0.0, _wood_mat(), false)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.34, 0.42, 0.34)
	mi.mesh = bm
	if not _mats.has("lamp"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.85, 0.5)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.78, 0.4)
		m.emission_energy_multiplier = 1.6
		_mats["lamp"] = m
	mi.material_override = _mats["lamp"]
	mi.position = g + Vector3(0, 3.15, 0)
	add_child(mi)
	_collide_cyl(g, 0.15, 3.0)


func _stall(l2: Vector2, yaw: float, goods: String) -> void:
	var g := _lp(l2)
	_place(SURVIVAL + "structure-canvas.glb", g, yaw, 5.0)
	_collide_box(g + Vector3(0, 0.6, 0), Vector3(2.4, 1.2, 1.2), yaw)
	_place(SURVIVAL + "workbench.glb", g, yaw, 4.2)
	var fx := Vector3(cos(yaw), 0, -sin(yaw))
	_place(NATURE + goods + ".glb", g + fx * 0.9 + Vector3(0, 0.02, 0.5), yaw, 3.0)
	_place(KIT + "crate.glb", g - fx * 1.7, yaw + 0.3, 0.9)


func _fence_line(a: Vector2, b: Vector2) -> void:
	var d := b - a
	var n := int(d.length() / 2.06)
	var dir := d.normalized()
	var yaw := atan2(-dir.y, dir.x)
	for i in n:
		var q := a + dir * (1.03 + i * 2.06)
		_mm_add_slope(VILLAGE + "Prop_WoodenFence_Single.gltf", _lp(q), yaw, 1.0, 1.03, 0.05)
	if n > 0:
		var mid := (a + b) * 0.5
		_collide_box(_lp(mid, 0.45), Vector3(n * 2.06, 0.9, 0.15), yaw)


func _build_port() -> void:
	var out := port_dir
	var side := Vector2(-out.y, out.x)
	var yaw_out := atan2(out.x, out.y)     # yaw sao cho +Z cục bộ trỏ ra biển
	var wood := _wood_mat()

	# Cầu tàu
	var p0 := shore_r - 16.0
	var p1 := shore_r + 42.0
	var mid := out * ((p0 + p1) * 0.5)
	_box(Vector3(mid.x, PIER_Y - 0.2, mid.y), Vector3(5.0, 0.4, p1 - p0), yaw_out, wood)
	var k := p0 + 6.0
	while k <= p1:
		for sx: float in [-1.0, 1.0]:
			var pp := out * k + side * (2.3 * sx)
			_box(Vector3(pp.x, -3.5, pp.y), Vector3(0.45, 11.5, 0.45), yaw_out, wood, false)
		k += 8.0
	var pe := out * (p1 - 2.0)
	pier_end = Vector3(position.x + pe.x, PIER_Y, position.z + pe.y)
	var mo := out * (p1 + 10.0)
	var ship_yaw := atan2(side.x, side.y) + PI   # mũi tàu (-Z) song song với bờ
	mooring = Transform3D(Basis(Vector3.UP, ship_yaw), Vector3(position.x + mo.x, 0.0, position.z + mo.y))
	for i in 5:
		var q := out * (p0 + 14.0 + i * 6.5) + side * (1.6 if i % 2 == 0 else -1.6)
		var m := ["barrel", "crate", "crate-bottles", "barrel", "crate"][i] as String
		_add_prop(m, Vector3(q.x, PIER_Y, q.y), _rng.randf() * TAU, 0.9, 0.6, 1.2)

	var tc := town_center
	# Đường lát đá từ chân cầu tàu qua quảng trường tới quán rượu.
	_road_strip([out * (shore_r - 12.0), tc + out * 8.0, tc - out * 22.0], 4.2)

	# Lô đất: [dọc (ra biển +), ngang, rộng, sâu, tầng, tầng trệt gạch, biến thể, hướng mặt tiền]
	# hướng: 0 = quay vào trục đường (theo dấu của "ngang"), 1 = quay ra biển.
	var lots := [
		[-36.0, 0.0, 6, 8, 2, true, 0, 1],      # quán rượu cuối đường
		[26.0, 15.0, 4, 8, 1, true, 1, 0],      # xưởng tàu sát bờ
		[26.0, -15.0, 4, 8, 1, true, 2, 0],     # kho hàng
		[10.0, 13.0, 6, 6, 2, false, 3, 0],
		[10.0, -13.0, 4, 6, 1, false, 4, 0],
		[-8.0, 14.0, 4, 6, 1, false, 5, 0],
		[-8.0, -14.0, 6, 8, 2, true, 6, 0],
		[-24.0, 14.0, 4, 4, 1, false, 7, 0],
		[-24.0, -14.0, 4, 6, 2, false, 8, 0],
		[4.0, 30.0, 4, 6, 1, false, 9, 0],
		[4.0, -30.0, 4, 4, 1, false, 10, 0],
		[-14.0, 31.0, 4, 4, 1, true, 11, 0],
		[-14.0, -31.0, 4, 6, 1, false, 12, 0],
		[-38.0, 20.0, 4, 6, 1, false, 13, 1],
	]
	var built := 0
	var tavern_door := tc - out * 30.0
	for lot: Array in lots:
		var hp2: Vector2 = tc + out * float(lot[0]) + side * float(lot[1])
		var face := out
		if int(lot[7]) == 0:
			face = -side * signf(float(lot[1]))
		var yaw := atan2(face.x, face.y)
		if _house(hp2, yaw, int(lot[2]), int(lot[3]), int(lot[4]), bool(lot[5]), int(lot[6])):
			built += 1
			if float(lot[0]) == -36.0:
				tavern_door = hp2 + face * (float(lot[3]) * 0.5 + 1.6)
	houses_built = built
	_plaza(tc, 12.5)
	for lot2: Array in lots:
		var lt: float = float(lot2[1])
		if lt == 0.0 or int(lot2[7]) != 0:
			continue
		var hp3: Vector2 = tc + out * float(lot2[0]) + side * lt
		var face2 := -side * signf(lt)
		var door := hp3 + face2 * (float(lot2[2]) * 0.5 + 0.4)
		var road := tc + out * float(lot2[0]) + side * (signf(lt) * 1.8)
		if height_local(door.x, door.y) > 1.3:
			_road_strip([door, road], 2.0)

	# Quảng trường: cột cờ, đèn, chợ nhỏ, xe kéo.
	var fl := tc + out * 2.0
	_add_prop("flag-high", _lp(fl), yaw_out, 2.2, 0.25, 6.0)
	for sx: float in [-1.0, 1.0]:
		_lamp(tc + out * 14.0 + side * (4.0 * sx))
		_lamp(tc - out * 16.0 + side * (4.0 * sx))
		_lamp(out * (shore_r - 13.0) + side * (3.4 * sx))
	_stall(tc + out * 0.5 + side * 6.5, yaw_out - PI * 0.5, "crop_pumpkin")
	_stall(tc - out * 5.0 - side * 6.5, yaw_out + PI * 0.5, "pot_large")
	_stall(tc + out * 6.0 - side * 6.5, yaw_out + PI * 0.5, "crops_cornStageD")
	var wg := tc - out * 12.0 + side * 6.0
	_place(VILLAGE + "Prop_Wagon.gltf", _lp(wg), yaw_out + 0.5, 1.0)
	_collide_box(_lp(wg, 0.7), Vector3(2.0, 1.4, 3.6), yaw_out + 0.5)
	for i in 8:
		var a := _rng.randf() * TAU
		var q2 := tc + Vector2(cos(a), sin(a)) * _rng.randf_range(5.5, 9.0)
		var m2 := ["barrel", "crate", "crate-bottles", "barrel", "crate", "chest", "barrel", "crate"][i] as String
		if m2 == "crate" and i % 2 == 0:
			_place(VILLAGE + "Prop_Crate.gltf", _lp(q2), _rng.randf() * TAU, 0.9, 0.6, 1.0)
		else:
			_add_prop(m2, _lp(q2), _rng.randf() * TAU, 0.95, 0.6, 1.2)
	# Hàng rào sau dãy nhà
	_fence_line(tc + out * 2.0 + side * 40.0, tc - out * 26.0 + side * 40.0)
	_fence_line(tc + out * 2.0 - side * 40.0, tc - out * 26.0 - side * 40.0)

	# Xưởng đóng tàu: xuồng đang đóng dở + gỗ + pháo cạnh chân cầu tàu.
	var yard := out * (shore_r - 20.0) + side * 9.0
	_add_prop("boat-row-large", _lp(yard, 0.3), yaw_out + 0.4, 1.8)
	_place(NATURE + "log_stackLarge.glb", _lp(yard + side * 4.0 - out * 2.0), yaw_out, 4.0, 1.2, 1.2)
	_add_prop("cannon-mobile", _lp(out * (shore_r - 17.0) - side * 7.0), yaw_out, 1.0, 0.8, 1.2)
	_add_prop("cannon-mobile", _lp(out * (shore_r - 17.0) - side * 11.0), yaw_out, 1.0, 0.8, 1.2)

	# Tháp đá canh cảng (ghép từ bộ village) trên mỏm đất cạnh bờ.
	var tw := tc + side * 50.0 + out * 22.0
	var fort := MeshInstance3D.new()
	fort.name = "Lighthouse"
	fort.mesh = fort_tower_mesh()
	fort.position = _lp(tw, 0.1)
	fort.rotation.y = atan2(-side.x, -side.y)
	fort.visibility_range_end = 2500.0
	add_child(fort)
	_collide_box(_lp(tw, 6.0), Vector3(4.4, 14.0, 4.4), fort.rotation.y)

	# Bụi rậm ở rìa thị trấn (chỗ ẩn nấp).
	for ang: float in [0.6, 1.5, 2.4, -0.6, -1.5, -2.4]:
		var dirb := (-out).rotated(ang)
		_hide_bush(tc + dirb * (TOWN_R * 0.72), _rng.randf_range(1.8, 2.6))

	var port_name := str(def["port"])
	_add_npc(out * (shore_r - 20.0) + side * 5.0, "shipwright", "Thợ đóng tàu", "shipwright", [
		"Chào thuyền trưởng. Xưởng %s đóng tàu tốt nhất vùng này." % port_name,
		"Muốn mua tàu mới, đổi tàu hay sửa vỏ thì cứ nói.",
	])
	_add_npc(tavern_door + side * 1.5, "tavern", "Chủ quán rượu", "tavern", [
		"Rượu rum thì có, tin đồn cũng có.",
		str(def.get("rumor", "Nghe nói mấy đảo hoang phía xa có rương kho báu, nhưng hải tặc dựng trại canh cả rồi.")),
	])
	_add_npc(tc + side * 44.0 + out * 20.0, "guard", "Lính gác cảng", "guard", [
		"Cờ đen ngoài khơi là hải tặc. Chúng nổ súng trước, hỏi sau.",
		"Tàu buôn treo cờ xanh thì hiền, nhưng bắn chúng nó thì đừng mong ai thương.",
	])
	_add_npc(tc + out * 9.0 - side * 3.0, "sailor", "Thuỷ thủ già", "sailor", [
		"Giữ buồm nửa chừng khi vào bờ, kẻo mắc cạn.",
		"Xoay ngang mạn rồi hãy bắn. Pháo nằm ở hai bên sườn, không phải ở mũi.",
	])
	var folk := [
		[tc + out * 1.5 + side * 4.2, "Bà bán rau", ["Bí đỏ mới hái sáng nay đấy, thuyền trưởng.", "Dạo này tàu buôn ít ghé, chắc sợ hải tặc."]],
		[tc - out * 5.0 - side * 4.2, "Thợ gốm", ["Chum này đựng nước ngọt đi biển cả tháng không hỏng."]],
		[tc - out * 13.0 + side * 2.5, "Phu khuân vác", ["Hàng về thì có việc, hàng không về thì ngồi chơi.", "Trên đồi có cái tháp canh, leo lên nhìn được cả vùng biển."]],
		[tc + out * 16.0 - side * 2.0, "Ngư dân", ["Cá đi theo dòng nước ấm. Hải tặc thì đi theo tàu buôn."]],
		[tc - out * 24.0 - side * 3.0, "Cô hầu rượu", ["Mấy gã trong quán kháo nhau về trại hải tặc trên đảo hoang.", "Chúng canh rương kỹ lắm. Lẻn vào từ bụi rậm thì may ra."]],
	]
	for fk: Array in folk:
		_add_npc(fk[0], "villager", str(fk[1]), "villager", fk[2])


## Dải đường lát đá bám theo địa hình.
func _road_strip(pts: Array, width: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var have := false
	var dist := 0.0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var dir := (b - a).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		var steps := int(ceil(a.distance_to(b) / 1.5))
		for s in steps + 1:
			var p := a.lerp(b, s / float(steps))
			var l := _lp(p + nrm * width * 0.5, 0.09)
			var r := _lp(p - nrm * width * 0.5, 0.09)
			if have:
				var seg := prev_l.distance_to(l)
				var u0 := dist * 0.25
				var u1 := (dist + seg) * 0.25
				for q: Array in [[prev_l, Vector2(0, u0)], [r, Vector2(1, u1)], [l, Vector2(0, u1)], [prev_l, Vector2(0, u0)], [prev_r, Vector2(1, u0)], [r, Vector2(1, u1)]]:
					st.set_normal(Vector3.UP)
					st.set_uv(q[1])
					st.add_vertex(q[0])
				dist += seg
			prev_l = l
			prev_r = r
			have = true
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	if not _mats.has("cobble"):
		_mats["cobble"] = _cobble_mat()
	mi.material_override = _mats["cobble"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------- Tháp quan sát ----------

func _pick_tower_spot() -> Vector2:
	var best := Vector2.ZERO
	var best_score := -999.0
	for i in 500:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * radius * 0.55
		var p := Vector2(cos(a), sin(a)) * r
		if _is_blocked(p, 12.0):
			continue
		var h := height_local(p.x, p.y)
		var sl := _slope_at(p.x, p.y)
		if h < 5.0 or sl > 0.3:
			continue
		var score := h - sl * 40.0
		if score > best_score:
			best_score = score
			best = p
	_blocked.append([best, 6.0])
	return best


func _build_tower(c: Vector2) -> void:
	var wood := _wood_mat()
	var g := height_local(c.x, c.y)
	# Thang quay về phía dốc xuống (để chỗ đứng dưới chân thang không bị vùi vào sườn đồi).
	var best_dir := Vector2.RIGHT
	var low := 999.0
	for i in 8:
		var d := Vector2.from_angle(TAU * i / 8.0)
		var hh := height_local(c.x + d.x * 3.0, c.y + d.y * 3.0)
		if hh < low:
			low = hh
			best_dir = d
	var yaw := atan2(best_dir.x, best_dir.y)   # +Z cục bộ của tháp = hướng thang
	var fz := Vector3(best_dir.x, 0, best_dir.y)
	var fx := Vector3(cos(yaw), 0, -sin(yaw))
	var o := Vector3(c.x, g, c.y)
	var top_y := g + TOWER_H
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(o + fx * (1.5 * sx) + fz * (1.5 * sz) + Vector3(0, TOWER_H * 0.5 - 1.0, 0), Vector3(0.3, TOWER_H + 2.0, 0.3), yaw, wood)
			_box(o + fx * (1.7 * sx) + fz * (1.7 * sz) + Vector3(0, TOWER_H + 1.3, 0), Vector3(0.16, 2.4, 0.16), yaw, wood, false)
	for lvl: float in [0.33, 0.66]:
		for s: float in [-1.0, 1.0]:
			_box(o + fx * (1.5 * s) + Vector3(0, TOWER_H * lvl, 0), Vector3(0.16, 0.16, 3.0), yaw, wood, false)
			_box(o + fz * (1.5 * s) + Vector3(0, TOWER_H * lvl, 0), Vector3(3.0, 0.16, 0.16), yaw, wood, false)
	# Sàn (đứng được) + lan can 3 mặt, chừa mặt có thang.
	_box(o + Vector3(0, TOWER_H - 0.125, 0), Vector3(3.8, 0.25, 3.8), yaw, wood)
	for s: float in [-1.0, 1.0]:
		_box(o + fx * (1.8 * s) + Vector3(0, TOWER_H + 0.55, 0), Vector3(0.1, 1.0, 3.7), yaw, wood)
	_box(o - fz * 1.8 + Vector3(0, TOWER_H + 0.55, 0), Vector3(3.7, 1.0, 0.1), yaw, wood)
	for s: float in [-1.0, 1.0]:
		_box(o + fz * 1.8 + fx * (1.25 * s) + Vector3(0, TOWER_H + 0.55, 0), Vector3(1.2, 1.0, 0.1), yaw, wood)
	# Mái che
	var roof := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 3.1
	cm.height = 1.6
	cm.radial_segments = 4
	roof.mesh = cm
	roof.material_override = _plank_mat("thatch", Color(0.70, 0.58, 0.34))
	roof.position = o + Vector3(0, TOWER_H + 3.3, 0)
	roof.rotation.y = yaw + PI * 0.25
	add_child(roof)
	# Thang: hai thanh dọc + bậc ngang, từ mặt đất lên mép sàn.
	var foot := o + fz * 2.9
	foot.y = height_local(foot.x, foot.z)
	var head := o + fz * 1.95 + Vector3(0, TOWER_H + 0.05, 0)
	var along := head - foot
	var ln := along.length()
	var up := along / ln
	for s: float in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09, ln + 1.0, 0.09)
		rail.mesh = bm
		rail.material_override = wood
		var bx := fx
		var bz := bx.cross(up).normalized()
		rail.transform = Transform3D(Basis(bx, up, bz), foot + along * 0.5 + up * 0.4 + fx * (0.3 * s))
		add_child(rail)
	var rung := 0.35
	while rung < ln:
		var rg := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.6, 0.06, 0.06)
		rg.mesh = rb
		rg.material_override = wood
		rg.position = foot + up * rung
		rg.rotation.y = yaw
		add_child(rg)
		rung += 0.38
	var base := foot + fz * 0.45
	base.y = height_local(base.x, base.z)
	var top := o + fz * 1.2 + Vector3(0, TOWER_H, 0)
	towers.append({
		"base": Vector3(position.x + base.x, base.y, position.z + base.z),
		"top": Vector3(position.x + top.x, top.y, position.z + top.z),
		"name": "Tháp canh %s" % str(def["name"]),
	})
	# Cờ trên nóc
	_add_prop("flag-pennant", o + Vector3(0, TOWER_H + 3.9, 0), yaw, 1.4)


# ---------- Trại hải tặc ----------

func _pick_camp_spots(tower_spot: Vector2) -> Array:
	var out: Array = []
	if has_port:
		return out
	var want := 2 if radius >= 200.0 else 1
	for attempt in 1200:
		if out.size() >= want:
			break
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.18, 0.55) * radius
		var p := Vector2(cos(a), sin(a)) * r
		var h := height_local(p.x, p.y)
		if h < 3.2 or h > 20.0:
			continue
		if p.distance_to(tower_spot) < 34.0:
			continue
		var ok := true
		for q: Vector2 in out:
			if p.distance_to(q) < 70.0:
				ok = false
		# Cần một khoảnh đất tương đối phẳng.
		var lo := h
		var hi := h
		for i in 8:
			var d := Vector2.from_angle(TAU * i / 8.0) * CAMP_R
			var hh := height_local(p.x + d.x, p.y + d.y)
			lo = minf(lo, hh)
			hi = maxf(hi, hh)
		var limit := 3.2 if attempt < 700 else 5.5
		if not ok or hi - lo > limit or lo < 2.0:
			continue
		out.append(p)
		_blocked.append([p, CAMP_R + 2.0])
	return out


func _build_camp(c: Vector2, index: int, total: int) -> void:
	var names := ["Trại Cá Mập", "Trại Đầu Lâu", "Trại Dao Găm", "Trại Quạ Đen"]
	var cname: String = names[(int(def["seed"]) + index) % names.size()]
	# Cổng chính quay về phía bờ biển gần nhất (hướng ra xa tâm đảo), cổng phụ đối diện.
	var gate_dir := c.normalized() if c.length() > 1.0 else Vector2.RIGHT
	var gate_a := atan2(gate_dir.y, gate_dir.x)
	var seg_w := 2.0
	var n := int(TAU * CAMP_R / seg_w)
	var fence := SURVIVAL + "fence-fortified.glb"
	for i in n:
		var a := TAU * i / float(n)
		var da := absf(wrapf(a - gate_a, -PI, PI))
		if da < 0.2 or absf(da - PI) < 0.14:
			continue
		var dir := Vector2(cos(a), sin(a))
		var q := c + dir * CAMP_R
		var h := height_local(q.x, q.y)
		# Tấm rào nằm ở mép z = -0.22 của model nên dời vào cho khớp vòng tròn.
		var yaw := atan2(-dir.x, -dir.y)
		var shift := Vector3(dir.x, 0, dir.y) * (-0.22 * 4.0)
		var fp := Vector3(q.x, h, q.y) + shift
		_mm_add_slope(fence, fp, yaw, 4.0, seg_w * 0.5, 0.3)
		_collide_box(Vector3(q.x, h + 0.9, q.y), Vector3(seg_w + 0.1, 2.6, 0.3), yaw)
	var ctr := _lp(c)
	# Lửa trại + ghế gỗ
	_place(SURVIVAL + "campfire-pit.glb", ctr, 0.0, 5.0, 0.7, 0.5)
	_place(SURVIVAL + "campfire-stand.glb", ctr, gate_a, 5.0)
	_campfire(ctr + Vector3(0, 0.25, 0))
	for i in 3:
		var a2 := gate_a + 1.1 + i * 1.9
		var q2 := c + Vector2(cos(a2), sin(a2)) * 2.6
		_place(NATURE + "log.glb", _lp(q2), -a2, 4.5)
	# Lều: quay cửa về đống lửa
	var tents := [SURVIVAL + "tent.glb", NATURE + "tent_detailedOpen.glb", SURVIVAL + "tent-canvas.glb"]
	for i in 3:
		var a3 := gate_a + PI + (i - 1) * 0.95
		var dir3 := Vector2(cos(a3), sin(a3))
		var q3 := c + dir3 * 8.0
		var yaw3 := atan2(-dir3.x, -dir3.y)
		_place(tents[i], _lp(q3), yaw3, 5.2)
		_collide_box(_lp(q3, 1.0), Vector3(2.6, 2.0, 2.6), yaw3)
		_place(SURVIVAL + "bedroll.glb", _lp(c + dir3 * 5.2), yaw3 + 0.4, 4.5)
	# Đồ đạc
	var props := [["barrel", 0.5, 6.5], ["crate", 0.9, 7.2], ["crate-bottles", -0.6, 6.0], ["barrel", -1.0, 7.6], ["cannon-mobile", 0.25, 10.0]]
	for pr: Array in props:
		var a4 := gate_a + float(pr[1])
		var q4 := c + Vector2(cos(a4), sin(a4)) * float(pr[2])
		_add_prop(str(pr[0]), _lp(q4), _rng.randf() * TAU, 0.95, 0.6, 1.2)
	_place(SURVIVAL + "workbench.glb", _lp(c + Vector2(cos(gate_a - 1.5), sin(gate_a - 1.5)) * 7.5), gate_a, 4.5, 0.7, 1.2)
	_add_prop("flag-pirate-high", _lp(c + gate_dir * (CAMP_R - 1.2) + Vector2(-gate_dir.y, gate_dir.x) * 2.6), atan2(gate_dir.x, gate_dir.y), 1.7, 0.2, 5.0)

	# Chỗ lính đứng / tuần
	var side := Vector2(-gate_dir.y, gate_dir.x)
	var guards: Array = [
		_gp(c + gate_dir * 2.8 + side * 1.2),
		_gp(c + gate_dir * (CAMP_R + 2.5)),
		_gp(c - gate_dir * (CAMP_R + 2.5)),
		_gp(c - gate_dir * 4.5 - side * 3.0),
	]
	if float(def.get("chest_mult", 1.0)) > 1.2 or total == 1:
		guards.append(_gp(c + side * (CAMP_R + 7.0)))
	camps.append({
		"pos": _gp(c), "radius": CAMP_R, "guards": guards, "name": cname,
		"gate_dir": Vector3(gate_dir.x, 0, gate_dir.y), "chest_spots": [
			c - gate_dir * 5.8 + side * 2.6, c - gate_dir * 6.0 - side * 2.6, c + side * 6.5,
		],
	})
	# Bụi rậm trên các hướng tiếp cận: hai bên mỗi cổng và hai bên sườn.
	for ang: float in [0.55, -0.55, PI - 0.5, PI + 0.5, PI * 0.5, -PI * 0.5]:
		var d5 := gate_dir.rotated(ang)
		_hide_bush(c + d5 * (CAMP_R + _rng.randf_range(4.5, 9.0)), _rng.randf_range(1.7, 2.8))


# ---------- Rương kho báu ----------

func _add_chest(l2: Vector2, cid: String, yaw: float) -> void:
	if Game.chests_opened.has(cid):
		return
	var h := height_local(l2.x, l2.y)
	var n := kit("chest")
	n.position = Vector3(l2.x, h - 0.05, l2.y)
	n.rotation.y = yaw
	n.scale = Vector3.ONE * 1.1
	add_child(n)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.82, 0.35)
	glow.light_energy = 1.6
	glow.omni_range = 7.0
	glow.position = Vector3(0, 1.4, 0)
	n.add_child(glow)
	var value := int(_rng.randf_range(450.0, 1400.0) * float(def.get("chest_mult", 1.0)))
	chests.append({"id": cid, "node": n, "gold": value})


func _place_chests() -> void:
	var count := int(def.get("chests", 0))
	if count <= 0:
		return
	# Đảo hoang: rương nằm trong trại hải tặc, chia đều cho các trại.
	if not camps.is_empty():
		for i in count:
			var camp: Dictionary = camps[i % camps.size()]
			var spots: Array = camp["chest_spots"]
			var l2: Vector2 = spots[(i / camps.size()) % spots.size()]
			var gd: Vector3 = camp["gate_dir"]
			_add_chest(l2, "%s_%d" % [str(def["id"]), i], atan2(gd.x, gd.z))
		return
	# Đảo có cảng (không có trại): rương giấu ở chỗ khuất trên đồi.
	var placed := 0
	var guard := 0
	while placed < count and guard < 400:
		guard += 1
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.15, 0.6) * radius
		var p := Vector2(cos(a), sin(a)) * r
		if height_local(p.x, p.y) < 3.0 or _slope_at(p.x, p.y) > 0.4 or _is_blocked(p, 4.0):
			continue
		_add_chest(p, "%s_%d" % [str(def["id"]), placed], _rng.randf() * TAU)
		_blocked.append([p, 2.0])
		placed += 1


# ---------- Lửa trại, đường lát, vật liệu phụ ----------

## Đá lát / sỏi: texture gạch không đều của bộ village + normal map.
static func _cobble_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.80, 0.76, 0.70)
	m.roughness = 0.92
	var t: Texture2D = load(VILLAGE + "T_UnevenBrick_BaseColor.png")
	if t != null:
		m.albedo_texture = t
	var nt: Texture2D = load(VILLAGE + "T_UnevenBrick_Normal.png")
	if nt != null:
		m.normal_enabled = true
		m.normal_texture = nt
		m.normal_scale = 1.2
	# UV phẳng (mesh đã có UV theo mét); triplanar tốn gấp ba lượt đọc texture trên mảng đất lớn.
	return m


static func _soft_dot() -> GradientTexture2D:
	if _mats.has("soft_dot"):
		return _mats["soft_dot"]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	_mats["soft_dot"] = gt
	return gt


static func _particle_quad(key: String, size: float, additive: bool) -> QuadMesh:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = m
	_mats[key] = q
	return q


static func _ramp(stops: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array()
	g.colors = PackedColorArray()
	for st: Array in stops:
		g.add_point(float(st[0]), st[1])
	# Gradient mới có sẵn 2 điểm mặc định ở 0 và 1: bỏ đi.
	while g.get_point_count() > stops.size():
		g.remove_point(0)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func _curve(a: float, b: float) -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0.0, a))
	c.add_point(Vector2(1.0, b))
	var t := CurveTexture.new()
	t.curve = c
	return t


## Lửa trại thật: ngọn lửa (hạt cộng sáng), tàn lửa bay, khói, đèn chập chờn.
func _campfire(at: Vector3) -> void:
	var root := Node3D.new()
	root.name = "Campfire"
	root.position = at
	add_child(root)
	# Ngọn lửa
	var fire := GPUParticles3D.new()
	fire.amount = 56
	fire.lifetime = 0.75
	fire.randomness = 0.4
	fire.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 4, 3))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.32
	pm.direction = Vector3.UP
	pm.spread = 10.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.3
	pm.gravity = Vector3(0, 2.2, 0)
	pm.damping_min = 0.5
	pm.damping_max = 1.0
	pm.scale_min = 0.7
	pm.scale_max = 1.2
	pm.scale_curve = _curve(1.0, 0.15)
	pm.color_ramp = _ramp([[0.0, Color(1.0, 0.85, 0.45, 0.0)], [0.12, Color(1.0, 0.75, 0.30, 0.9)], [0.5, Color(1.0, 0.42, 0.10, 0.75)], [1.0, Color(0.6, 0.12, 0.04, 0.0)]])
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 2.5
	fire.process_material = pm
	fire.draw_pass_1 = _particle_quad("pq_fire", 0.75, true)
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fire)
	# Tàn lửa
	var sparks := GPUParticles3D.new()
	sparks.amount = 14
	sparks.lifetime = 1.6
	sparks.visibility_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 6, 4))
	var sm := ParticleProcessMaterial.new()
	sm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sm.emission_sphere_radius = 0.25
	sm.direction = Vector3.UP
	sm.spread = 25.0
	sm.initial_velocity_min = 1.2
	sm.initial_velocity_max = 2.6
	sm.gravity = Vector3(0, 0.6, 0)
	sm.scale_min = 0.08
	sm.scale_max = 0.14
	sm.color_ramp = _ramp([[0.0, Color(1.0, 0.8, 0.4, 1.0)], [1.0, Color(1.0, 0.3, 0.05, 0.0)]])
	sm.turbulence_enabled = true
	sm.turbulence_noise_strength = 1.4
	sparks.process_material = sm
	sparks.draw_pass_1 = _particle_quad("pq_spark", 0.6, true)
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sparks)
	# Khói
	var smoke := GPUParticles3D.new()
	smoke.amount = 18
	smoke.lifetime = 4.0
	smoke.visibility_aabb = AABB(Vector3(-4, 0, -4), Vector3(8, 9, 8))
	var km := ParticleProcessMaterial.new()
	km.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	km.emission_sphere_radius = 0.3
	km.direction = Vector3.UP
	km.spread = 12.0
	km.initial_velocity_min = 0.6
	km.initial_velocity_max = 1.0
	km.gravity = Vector3(0.25, 0.35, 0.1)
	km.scale_min = 0.8
	km.scale_max = 1.2
	km.scale_curve = _curve(0.5, 2.6)
	km.color_ramp = _ramp([[0.0, Color(0.35, 0.33, 0.32, 0.0)], [0.15, Color(0.35, 0.33, 0.32, 0.38)], [1.0, Color(0.55, 0.55, 0.55, 0.0)]])
	smoke.process_material = km
	smoke.draw_pass_1 = _particle_quad("pq_smoke", 1.4, false)
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.position = Vector3(0, 0.9, 0)
	root.add_child(smoke)
	# Đèn chập chờn (cập nhật trong _process)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.56, 0.22)
	light.light_energy = 2.2
	light.omni_range = 11.0
	light.position = Vector3(0, 0.8, 0)
	root.add_child(light)
	_flames.append({"light": light, "seed": _rng.randf() * 100.0, "base": 2.2})
	set_process(true)


func _process(_delta: float) -> void:
	if _flames.is_empty():
		set_process(false)
		return
	var t := Time.get_ticks_msec() * 0.001
	for f: Dictionary in _flames:
		var l: OmniLight3D = f["light"]
		if not is_instance_valid(l):
			continue
		var sd: float = f["seed"]
		var k := 0.82 + 0.10 * sin(t * 7.3 + sd) + 0.07 * sin(t * 13.1 + sd * 1.7) + 0.05 * sin(t * 23.7 + sd * 0.3)
		l.light_energy = float(f["base"]) * k
		l.position.y = 0.8 + 0.06 * sin(t * 9.1 + sd)


## Quảng trường lát đá (đĩa bám địa hình) quanh tâm thị trấn.
func _plaza(c: Vector2, r: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 6
	var segs := 28
	var pts: Array = []
	for i in rings + 1:
		var row: Array = []
		var rr := r * i / float(rings)
		for j in segs:
			var a := TAU * j / float(segs)
			var q := c + Vector2(cos(a), sin(a)) * rr
			row.append(_lp(q, 0.1))
		pts.append(row)
	for i in rings:
		for j in segs:
			var j2 := (j + 1) % segs
			var a0: Vector3 = pts[i][j]
			var a1: Vector3 = pts[i][j2]
			var b0: Vector3 = pts[i + 1][j]
			var b1: Vector3 = pts[i + 1][j2]
			for v: Vector3 in [a0, b0, b1, a0, b1, a1]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v.x, v.z) * 0.25)
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _cobble_mat_cached()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _cobble_mat_cached() -> StandardMaterial3D:
	if not _mats.has("cobble"):
		_mats["cobble"] = _cobble_mat()
	return _mats["cobble"]
