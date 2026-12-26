class_name DiveSite
extends StaticBody3D
## Điểm lặn: một khoảng đáy cát có xác tàu đắm (cột gãy, thân thủng, rêu và hà bám), rương, sò ngọc,
## rạn san hô nhiều dạng, rong, đàn cá (né xác tàu), cá mập (vòng qua vật cản), vệt nắng trên đáy và tia nắng xuyên nước.
## Gọi setup(def) SAU add_child. Toạ độ: gốc của node nằm trên mặt nước (y = 0) ngay trên tâm điểm lặn.

const HIDE_DIST := 250.0
const SAND := Color(0.80, 0.74, 0.56)
const SAND_DARK := Color(0.42, 0.42, 0.34)
const MAST_COLOR := Color(0.30, 0.22, 0.15)

## Bảng màu san hô theo loại.
const PAL := {
	"brain": [Color(0.86, 0.64, 0.38), Color(0.58, 0.72, 0.42), Color(0.82, 0.48, 0.56), Color(0.95, 0.80, 0.52)],
	"stag": [Color(0.82, 0.58, 0.74), Color(0.96, 0.76, 0.46), Color(0.56, 0.82, 0.86), Color(0.98, 0.62, 0.56)],
	"tube": [Color(0.96, 0.46, 0.24), Color(0.86, 0.26, 0.46), Color(0.96, 0.86, 0.30), Color(0.48, 0.36, 0.88)],
	"fan": [Color(0.76, 0.26, 0.66), Color(0.96, 0.56, 0.22), Color(0.96, 0.82, 0.26), Color(0.86, 0.22, 0.26)],
	"anemone": [Color(0.96, 0.58, 0.78), Color(0.72, 0.96, 0.66), Color(0.98, 0.72, 0.38), Color(0.66, 0.56, 0.98)],
	"star": [Color(0.96, 0.46, 0.20), Color(0.86, 0.22, 0.26), Color(0.98, 0.76, 0.30), Color(0.48, 0.36, 0.86)],
}

static var _mesh_cache := {}
static var _clip_cache := {}
static var _caustic_tex: NoiseTexture2D
static var _net_tex: NoiseTexture2D
var solid_rects: Array = []      # Rect2 (x, z cục bộ) của từng khối công trình: đá, san hô không mọc xuyên vào
static var _moss_mat: ShaderMaterial
static var _moss_stone: ShaderMaterial

var def: Dictionary = {}
var chests: Array = []
var pearls: Array = []
var sharks: Array = []
var schools: Array = []
var radius := 70.0
var depth := 20.0
var wreck: Node3D = null
var wreck_pos := Vector3.ZERO      # toàn cục
# AH12: kiểu chỗ lặn khác xác tàu (def "kind", dựng ở scripts/sunken_kit.gd).
var chest_spots: Array = []        # [vị trí cục bộ, hướng]
var doors: Array = []              # [điểm ngoài, điểm trong] toàn cục, mỗi lối ra vào một cặp
var rocks: Array = []              # đá tảng: [tâm xz, bán kính, cao đỉnh], cục bộ
var build_ms := 0
var xf_y := 0.0                    # mức nền của công trình
var air: Array = []                # túi khí: [tâm mặt nước (toàn cục), bán kính, cao tới trần]

var _noise: FastNoiseLite
var _apron: MeshInstance3D = null
var _sea: SeaFloor = null          # đáy biển chung cả hải đồ; không có (tools/dive_view.gd) thì tự dựng nền
var _rng := RandomNumberGenerator.new()
var _content: Node3D
var _check := 0.0
var _wreck_xz := Vector2.ZERO      # cục bộ
var _wreck_r := 10.0
var _box_c := Vector3.ZERO         # tâm hộp né xác tàu (cục bộ điểm lặn)
var _box_yaw := 0.0
var _box_h := Vector3.ONE          # nửa kích thước hộp né, theo trục của xác tàu (đã tính độ nghiêng)
var _decals: Array = []
var _t := 0.0


func setup(d: Dictionary) -> void:
	def = d
	name = str(d.get("id", "dive"))
	radius = float(d.get("radius", 70.0))
	depth = float(d.get("depth", 20.0))
	position = Vector3(float(d["x"]), 0.0, float(d["z"]))
	collision_layer = 1
	collision_mask = 0
	_rng.seed = int(d.get("seed", 1))
	_noise = floor_noise(int(d.get("seed", 1)))
	_content = Node3D.new()
	_content.name = "Content"
	add_child(_content)
	_sea = SeaFloor.main
	if _sea == null:
		_build_seabed()
	if str(d.get("kind", "")) != "":
		wreck_pos = Vector3(position.x, _h(0.0, 0.0), position.z)
		var t0 := Time.get_ticks_usec()
		SunkenKit.build(self)
		build_ms = int((Time.get_ticks_usec() - t0) / 1000.0)
	else:
		_build_wreck()
	_build_chests()
	_build_pearls()
	_build_reef()
	_build_life()
	_build_light()
	add_child(SiteSign.create(int(d.get("seed", 1)), str(d.get("kind", "")) == ""))


# ---------- Đáy biển ----------

static func floor_noise(sd: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.035
	n.fractal_octaves = 3
	return n


## Nền điểm lặn (x, z cục bộ): scripts/sea_floor.gd dùng đúng công thức này rồi nối êm ra đáy biển khơi.
## flat > 0: trong bán kính đó nền gần như phẳng để đặt công trình (AH12).
static func floor_h(noise: FastNoiseLite, d: float, x: float, z: float, flat := 0.0) -> float:
	var k := 1.0 if flat <= 0.0 else lerpf(0.18, 1.0, smoothstep(flat * 0.8, flat * 1.6, sqrt(x * x + z * z)))
	return -d + noise.get_noise_2d(x, z) * 1.3 * k + noise.get_noise_2d(x * 4.0 + 50.0, z * 4.0) * 0.25 * k


func _h(x: float, z: float) -> float:
	if _sea != null:
		return _sea.at(position.x + x, position.z + z)
	return _plain_h(x, z)


## Nền điểm lặn đứng riêng, mép sụt xuống vực tối.
func _plain_h(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z) / radius
	return floor_h(_noise, depth, x, z, float(def.get("flat", 0.0))) - 10.0 * smoothstep(0.78, 1.0, r)


## Cao độ đáy (số âm) tại toạ độ toàn cục; ngoài điểm lặn trả về -200.
func floor_y(gx: float, gz: float) -> float:
	var x := gx - position.x
	var z := gz - position.z
	if x * x + z * z > radius * radius:
		return -200.0
	return _h(x, z)


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, _h(x, z), z)


## Có đáy biển chung thì đây chỉ là tấm nền thưa để nhìn từ mặt nước xuống (đáy biển chung không dựng khi không ai lặn).
func _build_seabed() -> void:
	var n := 60 if _sea == null else 30
	var step := radius * 2.0 / float(n)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var inside := PackedByteArray()
	for j in n + 1:
		for i in n + 1:
			var x := -radius + i * step
			var z := -radius + j * step
			verts.append(Vector3(x, _plain_h(x, z) - (0.0 if _sea == null else 0.2), z))
			norms.append(Vector3(_plain_h(x - 1.0, z) - _plain_h(x + 1.0, z), 2.0, _plain_h(x, z - 1.0) - _plain_h(x, z + 1.0)).normalized())
			var patch := smoothstep(-0.1, 0.45, _noise.get_noise_2d(x * 2.3 + 200.0, z * 2.3))
			var c := SAND.lerp(SAND_DARK, patch * 0.7)
			# Càng ra mép càng tối dần vào vực.
			c = c.lerp(Color(0.05, 0.12, 0.16), smoothstep(0.8, 1.0, sqrt(x * x + z * z) / radius))
			cols.append(c)
			inside.append(1 if x * x + z * z <= radius * radius * 1.06 else 0)
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			var b := a + 1
			var c2 := a + (n + 1)
			var d2 := c2 + 1
			if inside[a] + inside[b] + inside[c2] + inside[d2] < 4:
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
	mi.name = "Seabed"
	mi.mesh = mesh
	mi.material_override = SeaLife.vcol_mat("seabed", 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content.add_child(mi)
	if _sea != null:
		_apron = mi
		return
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	add_child(cs)


# ---------- Xác tàu ----------

## Kính cửa sổ, kính đèn của tàu đã chìm: tối, không còn lửa.
static func dead_glass() -> Material:
	return GeoKit.flat("dead_glass", Color(0.03, 0.05, 0.05), 0.25, 0.2)


## Rêu mỏng, sáng hơn cho đá và công trình đá: vẫn thấy mặt đá bên dưới.
static func moss_stone() -> ShaderMaterial:
	if _moss_stone == null:
		_moss_stone = ShaderMaterial.new()
		_moss_stone.shader = load("res://shaders/wreck_moss.gdshader")
		_moss_stone.set_shader_parameter("moss_color", Color(0.36, 0.42, 0.24))
		_moss_stone.set_shader_parameter("moss_dark", Color(0.20, 0.27, 0.19))
		_moss_stone.set_shader_parameter("film", 0.08)
		_moss_stone.set_shader_parameter("amount", 0.62)
	return _moss_stone


static func moss_mat() -> ShaderMaterial:
	if _moss_mat == null:
		_moss_mat = ShaderMaterial.new()
		_moss_mat.shader = load("res://shaders/wreck_moss.gdshader")
	return _moss_mat


## [dài, rộng, mạn nổi, mớn] của xác tàu theo bậc 1..4.
const WRECK_DIMS := [[22.0, 6.0, 1.8, 2.0], [24.0, 6.4, 1.9, 2.2], [27.0, 7.4, 2.2, 2.6], [33.0, 8.6, 2.6, 3.0]]


func _build_wreck() -> void:
	var tier := 1 + (_rng.randi() % 4)
	# Xác tàu giữ cỡ cũ (nhỏ hơn tàu đang chạy): đáy biển ở điểm lặn đã dàn theo cỡ này.
	var spec: Dictionary = (Game.SHIPS[tier] as Dictionary).duplicate()
	var old: Array = WRECK_DIMS[tier - 1]
	spec.merge({"length": old[0], "beam": old[1], "freeboard": old[2], "draft": old[3], "decks": 1}, true)
	var built := ShipBuilder.build(spec, "merchant")
	wreck = built["root"]
	wreck.name = "Wreck"
	for s: Dictionary in built["sails"]:
		(s["node"] as Node3D).visible = false
	if built.get("flag") != null:
		(built["flag"] as Node3D).visible = false
	if built.get("hold") != null:
		(built["hold"] as Node3D).visible = false
	var a := _rng.randf() * TAU
	var off := _rng.randf_range(0.0, radius * 0.12)
	_wreck_xz = Vector2(cos(a), sin(a)) * off
	var L: float = spec["length"]
	var B: float = spec["beam"]
	var D: float = spec["draft"]
	var F: float = spec["freeboard"]
	_wreck_r = L * 0.5
	var side := 1.0 if _rng.randf() > 0.5 else -1.0
	var roll := _rng.randf_range(0.30, 0.55) * side
	var yaw := _rng.randf() * TAU
	var g := _ground(_wreck_xz.x, _wreck_xz.y)
	_content.add_child(wreck)
	wreck.position = g + Vector3(0, D * 0.45, 0)
	wreck.rotation = Vector3(_rng.randf_range(-0.10, 0.10), yaw, roll)
	wreck_pos = to_global(wreck.position)
	set_meta("wreck_side", side)
	set_meta("wreck_spec", spec)
	var p: Dictionary = built["profile"]
	_break_masts(spec, p, side)
	_hull_holes(p)
	# Rêu, hà: lớp phủ shader theo toạ độ world, không đụng vật liệu dùng chung của tàu.
	for n: Node in wreck.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if str(mi.name).ends_with("Glass"):
			mi.material_override = dead_glass()
		mi.material_overlay = moss_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for n2: Node in wreck.find_children("*", "Light3D", true, false):
		(n2 as Light3D).visible = false
	# Khối va chạm xấp xỉ thân tàu.
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(B * 0.78, F + D, L * 0.86)
	cs.shape = box
	cs.transform = wreck.transform * Transform3D(Basis.IDENTITY, Vector3(0, (F - D) * 0.5, 0))
	add_child(cs)
	# Hộp né (cho cá, cá mập): theo hướng yaw của xác tàu, đã nới để chứa phần nghiêng.
	var hx := box.size.x * 0.5
	var hy := box.size.y * 0.5 + 1.2      # + chân cột gãy, lan can
	var cr := absf(cos(roll))
	var sr := absf(sin(roll))
	_box_h = Vector3(hx * cr + hy * sr, hy * cr + hx * sr, box.size.z * 0.5 + 0.8)
	_box_c = cs.transform.origin
	_box_yaw = yaw


## Hộp né của công trình (SunkenKit): xf = khung công trình trong điểm lặn, lo..hi = hộp bao theo khung đó.
func set_box(xf: Transform3D, lo: Vector3, hi: Vector3) -> void:
	xf_y = xf.origin.y
	_box_c = xf * ((lo + hi) * 0.5)
	_box_h = (hi - lo) * 0.5
	_box_yaw = xf.basis.get_euler().y
	_wreck_xz = Vector2(_box_c.x, _box_c.z)
	_wreck_r = Vector2(_box_h.x, _box_h.z).length()


## Đầu ở p (toàn cục) có đang ở trong túi khí nào không.
static func air_at(sites: Array, p: Vector3) -> bool:
	for s: DiveSite in sites:
		for a: Array in s.air:
			var c: Vector3 = a[0]
			if p.y > c.y and p.y < c.y + float(a[2]) and Vector2(p.x - c.x, p.z - c.z).length() < float(a[1]):
				return true
	return false


## Cắt cột buồm, xà, dây ở độ cao gãy của từng cột (mesh mới, không đụng mesh dùng chung của tàu đang chạy),
## rồi đặt phần gãy đổ xuống: một đoạn tựa từ boong xuống cát, một đoạn nằm hẳn trên cát, xà rơi rải rác.
func _break_masts(spec: Dictionary, p: Dictionary, side: float) -> void:
	var masts := ShipLayout.masts(p, int(spec["masts"]))
	var variant := _rng.randi() % 2
	var fracs: Array = [[0.10, 0.52, 0.34], [0.46, 0.10, 0.62]][variant]
	var cuts: Array = []
	for i in masts.size():
		var m: Dictionary = masts[i]
		cuts.append(float(m.deck) + maxf(2.2, float(m.height) * float(fracs[i % 3])))
	var key := "%s_%d" % [str(spec.get("id", "")), variant]
	var bul: float = p.bul
	var half_l: float = float(p.L) * 0.5
	var keep := func(c: Vector3) -> bool:
		# c = (x trọng tâm, y đỉnh cao nhất, z trọng tâm)
		if c.z < -half_l + 0.5:
			return true            # mũi nhọn (bowsprit) giữ nguyên
		var t := ShipLayout.t_of(p, c.z)
		if c.y < ShipBuilder.deck_y(p, t) + bul + 0.4:
			return true
		var best := 0
		for i in masts.size():
			if absf(c.z - float(masts[i].z)) < absf(c.z - float(masts[best].z)):
				best = i
		return c.y < float(cuts[best])
	# Dây chằng, thang dây mục hết (để lại sẽ thành bậc thang lơ lửng).
	for nm2: String in ["Ropes", "Rigging"]:
		var rn := wreck.get_node_or_null(nm2) as Node3D
		if rn != null:
			rn.visible = false
	for nm: String in ["Detail"]:
		var mi := wreck.get_node_or_null(nm) as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var ck := key + "_" + nm
		if not _clip_cache.has(ck):
			_clip_cache[ck] = _clip_mesh(mi.mesh, keep)
		mi.mesh = _clip_cache[ck]
	# Mảnh gỗ tưa ở chỗ gãy + phần cột đổ.
	var geo := ShipBuilder.Geo.new()
	var mast_r: float = 0.12 + float(p.L) * 0.006
	var lean := Vector3(-side, 0, 0)          # phía xác tàu nghiêng xuống
	var wx := wreck.transform
	for i in masts.size():
		var m2: Dictionary = masts[i]
		var cut: float = cuts[i]
		var top: float = float(m2.deck) + float(m2.height)
		var z: float = m2.z
		# Gốc cột còn lại từ boong tới chỗ gãy, có đai sắt.
		geo.cyl(Vector3(0, float(m2.deck) - 0.3, z), Vector3(0, cut, z), mast_r, mast_r * 0.9, MAST_COLOR, 10, true, true)
		for kb in 2:
			var by := lerpf(float(m2.deck) + 0.6, cut - 0.3, 0.3 + kb * 0.45)
			geo.cyl(Vector3(0, by - 0.05, z), Vector3(0, by + 0.05, z), mast_r * 1.08, mast_r * 1.08, Color(0.12, 0.11, 0.10), 10)
		# Dăm gỗ tưa ở đầu gãy (toạ độ cục bộ xác tàu).
		for k in 6:
			var ang := TAU * k / 6.0 + _rng.randf() * 0.5
			var o := Vector3(cos(ang), 0, sin(ang)) * mast_r * 0.7
			var h := _rng.randf_range(0.25, 0.7)
			var b := Basis(Vector3(sin(ang), 0, -cos(ang)), _rng.randf_range(-0.25, 0.25))
			geo.box(Vector3(o.x, cut + h * 0.5, z + o.z), Vector3(mast_r * 0.5, h, mast_r * 0.35), MAST_COLOR.lightened(0.15), b)
		var piece := top - cut
		if piece < 1.5:
			continue
		# Điểm gãy trong toạ độ điểm lặn.
		var brk := wx * Vector3(0, cut, z)
		var along := 0.75 if _rng.randf() > 0.5 else -0.75
		var dir := (Basis(Vector3.UP, wreck.rotation.y) * lean).rotated(Vector3.UP, along + _rng.randf_range(-0.2, 0.2))
		dir.y = 0.0
		dir = dir.normalized()
		var r0 := mast_r * 0.9
		var a: Vector3
		var e: Vector3
		var drop := brk.y - _h(brk.x, brk.z)
		if i % 2 == 1 and piece > drop * 1.25:
			# Tựa từ chỗ gãy xuống cát.
			a = brk
			var dy := drop
			var reach := sqrt(maxf(piece * piece - dy * dy, 1.0))
			e = a + dir * reach
			e.y = _h(e.x, e.z) + r0 * 0.6
		else:
			# Nằm hẳn trên cát cạnh thân tàu.
			a = _wreck_local(Vector3(side * (float(p.B) * 0.5 + 2.5), 0, z))
			a.y += r0 * 0.6
			var d2 := (Basis(Vector3.UP, wreck.rotation.y) * Vector3(side, 0, 0)).rotated(Vector3.UP, (0.9 if _rng.randf() > 0.5 else -0.9))
			e = a + d2 * piece
			e.y = _h(e.x, e.z) + r0 * 0.4
		_fallen_piece(a, e, r0, r0 * 0.55)
		# Xà ngang rơi gần đó.
		for k2 in 2:
			var c := e.lerp(a, _rng.randf_range(0.2, 0.8)) + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3))
			var yl := float(p.B) * _rng.randf_range(0.9, 1.5)
			var yd := Vector3(1, 0, 0).rotated(Vector3.UP, _rng.randf() * TAU)
			var ya := c - yd * yl * 0.5
			var yb := c + yd * yl * 0.5
			ya.y = _h(ya.x, ya.z) + 0.12
			yb.y = _h(yb.x, yb.z) + 0.12
			_fallen_piece(ya, yb, mast_r * 0.45, mast_r * 0.3)
	if geo.v.size() > 0:
		var sp := geo.node("Splinters", ShipBuilder._detail_mat(), false)
		wreck.add_child(sp)


func _fallen_piece(a: Vector3, b: Vector3, r0: float, r1: float) -> void:
	var g := ShipBuilder.Geo.new()
	g.cyl(a, b, r0, r1, MAST_COLOR, 9, true, true)
	# Vài vòng đai sắt.
	for k in 3:
		var q := a.lerp(b, 0.2 + k * 0.3)
		var d := (b - a).normalized() * 0.06
		g.cyl(q - d, q + d, lerpf(r0, r1, 0.2 + k * 0.3) * 1.08, lerpf(r0, r1, 0.2 + k * 0.3) * 1.08, Color(0.12, 0.11, 0.10), 9)
	var mi := g.node("Fallen", ShipBuilder._detail_mat(), false)
	mi.material_overlay = moss_mat()
	_content.add_child(mi)


## Lỗ thủng hai bên mạn: mảng tối mép lởm chởm, ván gãy chìa ra.
func _hull_holes(p: Dictionary) -> void:
	var g := ShipBuilder.Geo.new()
	var dark := Color(0.015, 0.02, 0.018)
	var plank := Color(0.24, 0.17, 0.11)
	for sx: float in [-1.0, 1.0]:
		var count := 1 if _rng.randf() < 0.6 else 2
		for h in count:
			var t := _rng.randf_range(0.30, 0.72)
			var z := ShipLayout.z_of(p, t)
			var y := ShipBuilder.deck_y(p, t) * _rng.randf_range(0.15, 0.55)
			var rad := clampf(float(p.F) * 0.45, 0.7, 1.6) * _rng.randf_range(0.8, 1.2)
			var pts: Array = []
			var nseg := 14
			for i in nseg:
				var ang := TAU * i / nseg
				var rr := rad * _rng.randf_range(0.55, 1.0)
				var py := y + sin(ang) * rr * 0.75
				var pz := z + cos(ang) * rr
				var tt := ShipLayout.t_of(p, pz)
				var keel := ShipBuilder.keel_y(p, tt)
				var hb := ShipBuilder.half_breadth(p, tt, clampf(py, keel, ShipBuilder.deck_y(p, tt)))
				pts.append(Vector3(sx * (hb + 0.03), py, pz))
			var cy := ShipBuilder.half_breadth(p, t, y)
			var c := Vector3(sx * (cy + 0.02), y, z)
			for i in nseg:
				if sx > 0:
					g.tri(c, pts[i], pts[(i + 1) % nseg], dark)
				else:
					g.tri(c, pts[(i + 1) % nseg], pts[i], dark)
			# Ván gãy chìa ra quanh mép lỗ.
			for k in _rng.randi_range(4, 7):
				var q: Vector3 = pts[_rng.randi() % nseg]
				var length := _rng.randf_range(0.5, 1.3)
				var b := Basis(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * Basis(Vector3(0, 0, 1), sx * _rng.randf_range(0.2, 0.9))
				g.box(q + Vector3(sx * length * 0.3, 0, 0), Vector3(length, 0.05, 0.2), plank, b)
	if g.v.size() > 0:
		wreck.add_child(g.node("Holes", ShipBuilder._detail_mat(), false))


## Bỏ các tam giác (hoặc đoạn thẳng) có trọng tâm không qua keep(c). Trả mesh mới.
static func _clip_mesh(src: Mesh, keep: Callable) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var prim := (src as ArrayMesh).surface_get_primitive_type(s) if src is ArrayMesh else Mesh.PRIMITIVE_TRIANGLES
		var per := 2 if prim == Mesh.PRIMITIVE_LINES else 3
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: Variant = arrays[Mesh.ARRAY_INDEX]
		var new_idx := PackedInt32Array()
		if idx != null and (idx as PackedInt32Array).size() > 0:
			var ii := idx as PackedInt32Array
			for k in range(0, ii.size(), per):
				var c := Vector3.ZERO
				var my := -INF
				for j in per:
					c += verts[ii[k + j]]
					my = maxf(my, verts[ii[k + j]].y)
				c /= per
				if keep.call(Vector3(c.x, my, c.z)):
					for j in per:
						new_idx.append(ii[k + j])
		else:
			for k in range(0, verts.size(), per):
				var c2 := Vector3.ZERO
				var my2 := -INF
				for j in per:
					c2 += verts[k + j]
					my2 = maxf(my2, verts[k + j].y)
				c2 /= per
				if keep.call(Vector3(c2.x, my2, c2.z)):
					for j in per:
						new_idx.append(k + j)
		if new_idx.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = new_idx
		out.add_surface_from_arrays(prim, arrays)
		var mat := src.surface_get_material(s)
		if mat != null:
			out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


func _wreck_local(v: Vector3) -> Vector3:
	# Điểm cạnh xác tàu (toạ độ của tàu, bỏ qua độ nghiêng) -> toạ độ cục bộ của điểm lặn, bám đáy.
	var yaw := wreck.rotation.y
	var p := Vector3(_wreck_xz.x, 0, _wreck_xz.y) + Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.z)
	return _ground(p.x, p.z)


## Đẩy điểm p (toàn cục) ra khỏi hộp xác tàu nới thêm margin. Trả về vector cần cộng (0 nếu ở ngoài).
func wreck_push(gp: Vector3, margin := 0.0) -> Vector3:
	var d := gp - to_global(_box_c)
	var ax := Vector3(cos(_box_yaw), 0, -sin(_box_yaw))
	var az := Vector3(sin(_box_yaw), 0, cos(_box_yaw))
	var lx := d.dot(ax)
	var lz := d.dot(az)
	var pen := _box_h + Vector3.ONE * margin - Vector3(absf(lx), absf(d.y), absf(lz))
	if pen.x <= 0.0 or pen.y <= 0.0 or pen.z <= 0.0:
		return Vector3.ZERO
	if pen.y < pen.x and pen.y < pen.z and d.y > 0.0:
		return Vector3(0, pen.y, 0)
	if pen.x < pen.z:
		return ax * signf(lx) * pen.x
	return az * signf(lz) * pen.z


## Đường vòng quanh xác tàu (mặt phẳng ngang): đoạn from→to cắt hộp xác tàu thì trả về góc kế tiếp
## trên đường ngắn nhất đi vòng theo chu vi hộp (nới margin); không cắt thì trả về to.
func detour_point(from: Vector3, to: Vector3, margin := 2.5) -> Vector3:
	var c := to_global(_box_c)
	var ax := Vector2(cos(_box_yaw), -sin(_box_yaw))
	var az := Vector2(sin(_box_yaw), cos(_box_yaw))
	var da := Vector2(from.x - c.x, from.z - c.z)
	var db := Vector2(to.x - c.x, to.z - c.z)
	var a := Vector2(da.dot(ax), da.dot(az))
	var b := Vector2(db.dot(ax), db.dot(az))
	# Cao hơn nóc xác tàu thì không vướng.
	if minf(from.y, to.y) > c.y + _box_h.y + 0.5:
		return to
	var sx := _box_h.x + 0.5
	var sz := _box_h.z + 0.5
	if not _seg_hits_rect(a, b, sx, sz):
		return to
	var ex := _box_h.x + margin
	var ez := _box_h.z + margin
	var cs: Array = [Vector2(ex, ez), Vector2(-ex, ez), Vector2(-ex, -ez), Vector2(ex, -ez)]
	var best_len := INF
	var best_pt := to
	for i in 4:
		var ci: Vector2 = cs[i]
		if _seg_hits_rect(a, ci, sx, sz):
			continue
		for dir: int in [1, -1]:
			var length := a.distance_to(ci)
			var path: Array = [ci]
			var j := i
			var ok := false
			for step in 4:
				var cj: Vector2 = cs[j]
				if not _seg_hits_rect(cj, b, sx, sz):
					length += cj.distance_to(b)
					ok = true
					break
				var nj := posmod(j + dir, 4)
				length += cj.distance_to(cs[nj])
				j = nj
				path.append(cs[j])
			if not ok or length >= best_len:
				continue
			best_len = length
			# Đã tới góc đầu thì nhắm góc kế tiếp (hoặc thẳng tới đích nếu đó là góc cuối).
			var aim: Vector2 = path[0]
			if a.distance_to(aim) < 2.0:
				aim = path[1] if path.size() > 1 else b
			var w2 := ax * aim.x + az * aim.y
			best_pt = Vector3(c.x + w2.x, lerpf(from.y, to.y, 0.5), c.z + w2.y)
	return best_pt


static func _seg_hits_rect(a: Vector2, b: Vector2, hx: float, hz: float) -> bool:
	# Slab test cho đoạn thẳng với hình chữ nhật tâm gốc toạ độ.
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	for i in 2:
		var p0 := a.x if i == 0 else a.y
		var dv := d.x if i == 0 else d.y
		var h := hx if i == 0 else hz
		if absf(dv) < 1e-6:
			if absf(p0) > h:
				return false
			continue
		var ta := (-h - p0) / dv
		var tb := (h - p0) / dv
		if ta > tb:
			var tmp := ta
			ta = tb
			tb = tmp
		t0 = maxf(t0, ta)
		t1 = minf(t1, tb)
		if t0 > t1:
			return false
	return true


## Hộp né xác tàu cho shader đàn cá (toàn cục).
func avoid_params() -> Array:
	var c := to_global(_box_c)
	return [Vector4(c.x, c.y, c.z, _box_yaw), Vector4(_box_h.x + 0.6, _box_h.y + 0.6, _box_h.z + 0.6, 1.0)]


func _build_chests() -> void:
	var count := int(def.get("chests", 1))
	if not chest_spots.is_empty():
		# Công trình mới (AH12): vàng ghi sẵn trong def, không bốc ngẫu nhiên.
		var gold_l: Array = def.get("gold", [])
		for k in mini(count, chest_spots.size()):
			var cid2 := "%s_%d" % [str(def.get("id", "dive")), k]
			var had := chests.size()
			_add_chest(cid2, 0 if Game.chests_opened.has(cid2) else int(gold_l[k]), chest_spots[k][0], Vector3(0.0, float(chest_spots[k][1]), 0.0))
			if k == 0 and chests.size() > had and bool(def.get("map", false)):
				chests[-1]["map"] = true     # rương đầu có thêm một mảnh bản đồ kho báu
		return
	var spec: Dictionary = get_meta("wreck_spec")
	var side: float = get_meta("wreck_side")
	var B: float = spec["beam"]
	var L: float = spec["length"]
	for i in count:
		var cid := "%s_%d" % [str(def.get("id", "dive")), i]
		var gold := int(_rng.randf_range(600.0, 2200.0) * depth / 20.0)
		var zz := lerpf(-L * 0.3, L * 0.3, (i + 0.5) / float(count)) + _rng.randf_range(-1.5, 1.5)
		var lp := _wreck_local(Vector3((B * 0.5 + 2.4 + _rng.randf_range(0.0, 1.6)) * -side, 0, zz))
		# Rương đã mở từ trước vẫn nằm đó, nắp bật, rỗng. Không rút thêm số ngẫu nhiên: thứ tự _rng quyết định vàng, vị trí của điểm lặn cũ.
		if Game.chests_opened.has(cid):
			_add_chest(cid, 0, lp, Vector3(0.10, float(hash(cid) % 628) * 0.01, 0.08))
			continue
		_add_chest(cid, gold, lp, Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.15, 0.15)))


## Đặt một rương ở p (cục bộ), vùi chân trong cát. gold = 0: rương đã mở (rỗng, không tương tác).
func _add_chest(cid: String, gold: int, p: Vector3, rot: Vector3) -> void:
	var n := SalvageKit.sunken_chest(gold <= 0)
	n.position = p + Vector3(0, -0.10, 0)
	n.rotation = rot
	_content.add_child(n)
	if gold <= 0:
		return
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.82, 0.35)
	glow.light_energy = 2.2
	glow.omni_range = 7.0
	glow.position = Vector3(0, 1.1, 0.3)
	n.add_child(glow)
	chests.append({"id": cid, "node": n, "gold": gold})


func _free_spot(min_r: float, max_r: float) -> Vector3:
	for attempt in 20:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(min_r, max_r)
		var x := cos(a) * r
		var z := sin(a) * r
		if Vector2(x, z).distance_to(_wreck_xz) > _wreck_r * 0.75:
			return _ground(x, z)
	return _ground(max_r, 0.0)


func _build_pearls() -> void:
	var oyster := SalvageKit.oyster()
	var pearl := SphereMesh.new()
	pearl.radius = 0.045
	pearl.height = 0.09
	pearl.radial_segments = 14
	pearl.rings = 8
	var shell_m := SeaFlora.mat("coral")
	var pearl_m := SeaLife.flat_mat("pearl", Color(0.96, 0.96, 1.0), 0.2, 1.6)
	var count := _rng.randi_range(8, 14)
	if def.has("pearls"):
		count = int(def["pearls"])
	for i in count:
		var p := _free_spot(4.0, radius * 0.62)
		var n := Node3D.new()
		n.position = p + Vector3(0, 0.05, 0)
		n.rotation.y = _rng.randf() * TAU
		var sh := MeshInstance3D.new()
		sh.mesh = oyster
		sh.position.y = 0.095
		sh.material_override = shell_m
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(sh)
		var pe := MeshInstance3D.new()
		pe.mesh = pearl
		pe.material_override = pearl_m
		pe.position = Vector3(0, 0.165, 0.03)
		n.add_child(pe)
		_content.add_child(n)
		pearls.append({"node": n, "gold": _rng.randi_range(40, 90)})


# ---------- San hô, đá, rong ----------

## Ống thuôn từ a tới b có màu chuyển c0 -> c1 (dựng từng mặt, pháp tuyến tròn).
static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, c0: Color, c1: Color, seg := 6) -> void:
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
		for q: Array in [[a + d0 * r0, d0, c0], [b + d1 * r1, d1, c1], [a + d1 * r0, d1, c0], [a + d0 * r0, d0, c0], [b + d0 * r1, d0, c1], [b + d1 * r1, d1, c1]]:
			st.set_normal(q[1])
			st.set_color(q[2])
			st.add_vertex(q[0])


static func _cached(key: String, maker: Callable) -> ArrayMesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = maker.call()
	return _mesh_cache[key]


## San hô não: bán cầu có rãnh ngoằn ngoèo, rãnh sẫm, gờ sáng.
static func _brain_coral() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lat := 9
	var lon := 22
	var grid: Array = []
	for i in lat + 1:
		var th := (PI * 0.5) * i / float(lat)
		var row: Array = []
		for j in lon + 1:
			var ph := TAU * j / float(lon)
			var g := sin(ph * 6.0 + sin(th * 5.0) * 3.0 + th * 9.0)
			var r := 0.55 * (1.0 + 0.06 * g)
			var p := Vector3(cos(ph) * cos(th) * r, sin(th) * r * 0.75, sin(ph) * cos(th) * r)
			var k := 0.62 + 0.38 * (g * 0.5 + 0.5)
			if i == 0:
				k *= 0.6
			row.append([p, Color(k, k, k)])
		grid.append(row)
	for i in lat:
		for j in lon:
			for q: Array in [grid[i][j], grid[i + 1][j + 1], grid[i][j + 1], grid[i][j], grid[i + 1][j], grid[i + 1][j + 1]]:
				st.set_color(q[1])
				st.add_vertex(q[0])
	st.generate_normals()
	return st.commit()


## San hô sừng hươu: phân nhánh 3 cấp, gốc sẫm, đầu nhánh nhạt.
static func _stag_coral() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var grow := func(self_ref: Callable, a: Vector3, dir: Vector3, length: float, r: float, level: int) -> void:
		var b := a + dir * length
		var k0 := 0.55 + 0.15 * (3 - level)
		var k1 := k0 + 0.15 if level > 0 else 1.0
		_tube(st, a, b, r, r * 0.72, Color(k0, k0, k0), Color(k1, k1, k1), 5)
		if level <= 0:
			return
		var kids := rng.randi_range(2, 3)
		for i in kids:
			var side := dir.cross(Vector3.UP)
			if side.length() < 0.1:
				side = Vector3.RIGHT
			var d2 := dir.rotated(side.normalized(), rng.randf_range(0.35, 0.75)).rotated(dir, TAU * i / kids + rng.randf())
			d2 = (d2 + Vector3.UP * 0.25).normalized()
			self_ref.call(self_ref, b, d2, length * rng.randf_range(0.62, 0.8), r * 0.72, level - 1)
	for i in 5:
		var d := Vector3.UP.rotated(Vector3(1, 0, 0), rng.randf_range(0.2, 0.6)).rotated(Vector3.UP, TAU * i / 5.0 + rng.randf())
		grow.call(grow, Vector3(0, -0.05, 0), d, rng.randf_range(0.35, 0.5), 0.07, 2)
	return st.commit()


## Cụm san hô ống: ống to miệng loe, lòng ống tối.
static func _tube_coral() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf() * 0.4
		var base := Vector3(cos(a) * 0.22, -0.05, sin(a) * 0.22) * rng.randf_range(0.5, 1.2)
		var h := rng.randf_range(0.45, 1.25)
		var top := base + Vector3(cos(a) * 0.12, h, sin(a) * 0.12)
		var r0 := 0.08
		var r1 := rng.randf_range(0.11, 0.16)
		_tube(st, base, top, r0, r1, Color(0.55, 0.55, 0.55), Color(1, 1, 1), 8)
		# Lòng ống tối (mặt trong, hơi thấp hơn miệng).
		# (Nông và hẹp hơn thân ống để mặt trong không lòi ra ngoài thành ống.)
		_tube(st, top - Vector3(0, 0.1, 0), top - Vector3(0, 0.02, 0), r1 * 0.74, r1 * 0.8, Color(0.12, 0.10, 0.10), Color(0.35, 0.3, 0.3), 8)
		var cdisk := top - Vector3(0, 0.09, 0)
		for j in 8:
			var a0 := TAU * j / 8.0
			var a1 := TAU * (j + 1) / 8.0
			for v: Vector3 in [cdisk, cdisk + Vector3(cos(a1), 0, sin(a1)) * r1 * 0.75, cdisk + Vector3(cos(a0), 0, sin(a0)) * r1 * 0.75]:
				st.set_normal(Vector3.UP)
				st.set_color(Color(0.08, 0.06, 0.06))
				st.add_vertex(v)
	return st.commit()


## Quạt biển: lưới nan toả từ gốc (gân đậm, mép nhạt), mỏng một lớp.
static func _fan_coral() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ribs := 11
	var arcs := 6
	var R := 1.0
	var w := 0.022
	var pt := func(i, j) -> Vector3:
		var ang := lerpf(-1.15, 1.15, float(i) / float(ribs - 1))
		var rr := R * float(j) / float(arcs)
		return Vector3(sin(ang) * rr * 0.9, cos(ang) * rr + 0.08, 0.0)
	var quad := func(a: Vector3, b: Vector3, ca: Color, cb: Color) -> void:
		var d := (b - a)
		var nrm := Vector3(0, 0, 1)
		var side := d.cross(nrm).normalized() * w
		for q: Array in [[a - side, ca], [b - side, cb], [b + side, cb], [a - side, ca], [b + side, cb], [a + side, ca]]:
			st.set_normal(nrm)
			st.set_color(q[1])
			st.add_vertex(q[0])
	var col := func(j) -> Color:
		var k := lerpf(0.55, 1.0, float(j) / float(arcs))
		return Color(k, k, k)
	for i in ribs:
		for j in arcs:
			quad.call(pt.call(i, j), pt.call(i, j + 1), col.call(j), col.call(j + 1))
	for j in range(1, arcs + 1):
		for i in ribs - 1:
			quad.call(pt.call(i, j), pt.call(i + 1, j), col.call(j), col.call(j))
	# Gân nhỏ chéo cho dày lưới.
	for j in range(1, arcs):
		for i in ribs - 1:
			quad.call(pt.call(i, j), pt.call(i + 1, j + 1), col.call(j), col.call(j + 1))
	# Thân gốc.
	_tube(st, Vector3(0, -0.1, 0), Vector3(0, 0.12, 0), 0.05, 0.035, Color(0.45, 0.45, 0.45), Color(0.55, 0.55, 0.55), 6)
	return st.commit()


## Hải quỳ: vòng xúc tu mềm (đung đưa bằng shader rong), đỉnh xúc tu nhạt.
static func _anemone() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for ring in 2:
		var n := 14 if ring == 0 else 9
		var rr := 0.30 if ring == 0 else 0.15
		for i in n:
			var a := TAU * i / float(n) + ring * 0.3
			var base := Vector3(cos(a) * rr, 0.12, sin(a) * rr)
			var tip := base + Vector3(cos(a) * 0.25, rng.randf_range(0.8, 1.1), sin(a) * 0.25)
			_tube(st, base, tip, 0.045, 0.015, Color(0.7, 0.7, 0.7), Color(1, 1, 1), 4)
	# Thân (đĩa thấp).
	_tube(st, Vector3(0, -0.05, 0), Vector3(0, 0.14, 0), 0.34, 0.36, Color(0.45, 0.45, 0.45), Color(0.6, 0.6, 0.6), 10)
	return st.commit()


## Sao biển 5 cánh, giữa gồ lên, mép cánh sẫm.
static func _starfish() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3(0, 0.05, 0)
	var pts: Array = []
	for i in 10:
		var a := TAU * i / 10.0
		var r := 0.22 if i % 2 == 0 else 0.08
		pts.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
	for i in 10:
		var a0: Vector3 = pts[i]
		var a1: Vector3 = pts[(i + 1) % 10]
		for q: Array in [[c, Color(1, 1, 1)], [a1, Color(0.6, 0.6, 0.6)], [a0, Color(0.6, 0.6, 0.6)]]:
			st.set_color(q[1])
			st.add_vertex(q[0])
	st.generate_normals()
	return st.commit()


func _multimesh(mesh: Mesh, mat: Material, xforms: Array, colors: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content.add_child(mmi)
	return mmi


func _pal(kind: String) -> Color:
	var list: Array = PAL[kind]
	var c: Color = list[_rng.randi() % list.size()]
	# Lệch nhẹ sắc độ để không con nào giống hệt.
	c.h = fposmod(c.h + _rng.randf_range(-0.04, 0.04), 1.0)
	c.v = clampf(c.v * _rng.randf_range(0.85, 1.08), 0.0, 1.0)
	c.s *= 0.80
	return c


func _build_reef() -> void:
	var meshes := {
		"brain": _cached("brain", _brain_coral), "stag": _cached("stag", _stag_coral), "tube": _cached("tube", _tube_coral),
		"fan": _cached("fan", _fan_coral), "anemone": _cached("anemone", _anemone), "star": _cached("star", _starfish),
	}
	var xf := {}
	var col := {}
	for k: String in meshes.keys():
		xf[k] = []
		col[k] = []
	var weed_xf: Array = []
	var weed_col: Array = []
	var kelp_xf: Array = []
	var kelp_col: Array = []
	var bubble_spots: Array = []
	var patches := _rng.randi_range(7, 9)
	var kinds := ["brain", "brain", "stag", "stag", "tube", "fan", "anemone"]
	for pi in patches:
		var centre := _free_spot(_wreck_r * 0.8, radius * 0.58)
		if pi < 3:
			bubble_spots.append(centre)
		for k in _rng.randi_range(14, 22):
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * 6.0
			var p := _ground(centre.x + cos(a) * r, centre.z + sin(a) * r)
			if _hits_build(p, 0.7):
				continue
			var kind: String = kinds[_rng.randi() % kinds.size()]
			var s := _rng.randf_range(0.7, 1.9)
			var b := Basis(Vector3.UP, _rng.randf() * TAU)
			var y_off := -0.05
			match kind:
				"brain":
					s = _rng.randf_range(0.8, 2.4)
					b = b.scaled(Vector3(s, s * _rng.randf_range(0.7, 1.1), s))
					y_off = -0.12 * s
				"fan":
					s = _rng.randf_range(0.8, 1.8)
					b = (b * Basis(Vector3(1, 0, 0), _rng.randf_range(-0.15, 0.15))).scaled(Vector3(s, s, s))
				"anemone":
					s = _rng.randf_range(0.35, 0.6)
					b = b.scaled(Vector3(s, s, s))
				_:
					b = b.scaled(Vector3(s, s * _rng.randf_range(0.8, 1.3), s))
			(xf[kind] as Array).append(Transform3D(b, p + Vector3(0, y_off, 0)))
			(col[kind] as Array).append(_pal(kind))
		for k2 in _rng.randi_range(16, 24):
			var a2 := _rng.randf() * TAU
			var r2 := sqrt(_rng.randf()) * 7.5
			var p2 := _ground(centre.x + cos(a2) * r2, centre.z + sin(a2) * r2)
			if _hits_build(p2, 0.8):
				continue
			var tall := minf(_rng.randf_range(4.0, 10.0), -8.2 - p2.y)
			if pi % 3 == 0 and k2 % 3 == 0 and tall > 2.5:
				# Vài khóm tảo bẹ cao; ngọn luôn dưới đáy tàu lớn nhất.
				var wd := _rng.randf_range(0.9, 1.3)
				kelp_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(wd, tall, wd)), p2 - Vector3(0, 0.1, 0)))
				kelp_col.append(Color(0.44, 0.42, 0.13).lerp(Color(0.60, 0.45, 0.17), _rng.randf()))
				continue
			var b2 := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.4, _rng.randf_range(0.6, 1.3), 1.4))
			weed_xf.append(Transform3D(b2, p2 - Vector3(0, 0.05, 0)))
			weed_col.append(Color(0.22, 0.44, 0.17).lerp(Color(0.42, 0.52, 0.18), _rng.randf()))
	# Sao biển rải trên cát.
	for k5 in _rng.randi_range(18, 28):
		var p5 := _free_spot(3.0, radius * 0.66)
		if _hits_build(p5, 0.3):
			continue
		var s5 := _rng.randf_range(0.8, 1.5)
		(xf["star"] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s5), p5 + Vector3(0, 0.02, 0)))
		(col["star"] as Array).append(_pal("star"))
	# Rong mọc quanh mép và cạnh xác tàu.
	for k3 in 40:
		var p3 := _free_spot(2.0, radius * 0.7)
		if _hits_build(p3, 0.7):
			continue
		var b3 := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.4, _rng.randf_range(0.5, 1.2), 1.4))
		weed_xf.append(Transform3D(b3, p3 - Vector3(0, 0.05, 0)))
		weed_col.append(Color(0.20, 0.40, 0.18).lerp(Color(0.38, 0.48, 0.18), _rng.randf()))
	var coral_mat := SeaLife.vcol_mat("coral", 0.8)
	for k4: String in meshes.keys():
		if (xf[k4] as Array).is_empty():
			continue
		var mat: Material = coral_mat
		if k4 == "anemone":
			mat = _anemone_mat()
		_multimesh(meshes[k4], mat, xf[k4], col[k4])
	_multimesh(SeaFlora.mesh("tuft"), SeaFlora.mat("grass"), weed_xf, weed_col).layers = 2
	if not kelp_xf.is_empty():
		_multimesh(SeaFlora.mesh("kelp"), SeaFlora.mat("kelp"), kelp_xf, kelp_col).layers = 2

	# Đá tảng: cùng bộ hình với đáy biển ngoài khơi, mỗi biến thể một MultiMesh.
	var by_v := {}
	for k6 in _rng.randi_range(14, 20):
		var p4 := _free_spot(_wreck_r * 0.6, radius * 0.72)
		var s4 := snappedf(_rng.randf_range(0.5, 1.6) * _rng.randf_range(0.8, 1.5), SeaFlora.ROCK_STEP)
		var yaw4 := Basis(Vector3.UP, _rng.randf() * TAU)
		var v4 := _rng.randi() % 8
		if _blocks_loot(p4, s4 * 1.1) or _hits_build(p4, s4 * 1.15):
			continue
		var at4 := p4 - Vector3(0, 0.14 * s4, 0)
		if not by_v.has(v4):
			by_v[v4] = []
		(by_v[v4] as Array).append(Transform3D(yaw4.scaled(Vector3.ONE * s4), at4))
		_rock_solid(v4, s4, Transform3D(yaw4, at4))
	for v5: int in by_v:
		var list: Array = by_v[v5]
		var white: Array = []
		white.resize(list.size())
		white.fill(Color.WHITE)
		_multimesh(GeoKit.rock_mesh(v5), SeaFlora.rock_mat(), list, white).material_overlay = moss_stone()

	# Quầng tối sát chân san hô, đá.
	var shade: Array = []
	for k7: String in SeaFlora.SHADE:
		for t7: Transform3D in (xf.get(k7, []) as Array) + (kelp_xf if k7 == "kelp" else []):
			shade.append(_shade(t7.origin, float(SeaFlora.SHADE[k7]) * t7.basis.x.length()))
	for v6: int in by_v:
		for t6: Transform3D in by_v[v6]:
			shade.append(_shade(t6.origin, 1.55 * t6.basis.x.length()))
	var dark: Array = []
	dark.resize(shade.size())
	dark.fill(Color(0.68, 0.68, 0.68))
	_multimesh(SeaFlora.mesh("shade"), SeaFlora.mat("shade"), shade, dark).visibility_range_end = radius + 45.0

	# Bong bóng khí.
	var bub := SphereMesh.new()
	bub.radius = 0.045
	bub.height = 0.075
	bub.radial_segments = 12
	bub.rings = 6
	bub.material = SeaLife.shader_mat("bubble_clear", "res://shaders/bubble.gdshader")
	bubble_spots.append(_ground(_wreck_xz.x, _wreck_xz.y) + Vector3(0, 2.0, 0))
	for sp: Vector3 in bubble_spots:
		var ps := CPUParticles3D.new()
		ps.mesh = bub
		ps.amount = 16
		ps.lifetime = 9.0
		ps.preprocess = 9.0
		ps.direction = Vector3.UP
		ps.spread = 10.0
		ps.gravity = Vector3(0, 0.25, 0)
		ps.initial_velocity_min = 0.9
		ps.initial_velocity_max = 1.6
		ps.scale_amount_min = 0.5
		ps.scale_amount_max = 1.8
		ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		ps.emission_sphere_radius = 0.6
		ps.position = sp + Vector3(0, 0.2, 0)
		_content.add_child(ps)


func _shade(p: Vector3, r: float) -> Transform3D:
	var n := Vector3(_h(p.x - 0.6, p.z) - _h(p.x + 0.6, p.z), 1.2, _h(p.x, p.z - 0.6) - _h(p.x, p.z + 0.6))
	return SeaFlora.shade_xf(_ground(p.x, p.z), n, r)


## Tảng đá bán kính r ở p có đè lên rương, sò ngọc hay chắn lối vào công trình không.
func _blocks_loot(p: Vector3, r: float) -> bool:
	for l: Dictionary in chests + pearls:
		var q := (l["node"] as Node3D).position
		if Vector2(p.x - q.x, p.z - q.z).length() < r + 0.9:
			return true
	for d: Array in doors:
		var a := to_local(d[0])
		var b := to_local(d[1])
		var near := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		if near.distance_to(Vector2(p.x, p.z)) < r + 1.8:
			return true
	return false


## Chỗ p (cục bộ) có nằm trong hay sát khối công trình nào không: đá, san hô, rong khỏi mọc xuyên tường, xuyên bia đá.
func _hits_build(p: Vector3, r: float) -> bool:
	var q := Vector2(p.x, p.z)
	for rc: Rect2 in solid_rects:
		if rc.grow(r).has_point(q):
			return true
	return false


## Va chạm của tảng đá (bao lồi), để người không bơi xuyên; ghi lại cho cá né.
func _rock_solid(v: int, s: float, xf: Transform3D) -> void:
	var sh := SeaFlora._rock_shape(v, s)
	var bb := AABB(sh.points[0], Vector3.ZERO)
	for q: Vector3 in sh.points:
		bb = bb.expand(q)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.transform = xf
	add_child(cs)
	var c := xf * bb.get_center()
	rocks.append([Vector2(c.x, c.z), Vector2(bb.size.x, bb.size.z).length() * 0.5, xf.origin.y + bb.end.y])


## Đỉnh đá cao nhất trong vòng bơi (tâm c, từ bán kính r0 tới r1; cục bộ); không có đá thì -INF.
func _rock_top(c: Vector2, r0: float, r1: float) -> float:
	var top := -INF
	for q: Array in rocks:
		var d := c.distance_to(q[0])
		if d + float(q[1]) > r0 and d - float(q[1]) < r1:
			top = maxf(top, q[2])
	return top


## Đáy cho cá mập: kể cả tảng đá.
func _floor_rocks(gx: float, gz: float) -> float:
	return maxf(floor_y(gx, gz), _rock_top(Vector2(gx - position.x, gz - position.z), 0.0, 1.6))


static func _anemone_mat() -> ShaderMaterial:
	var m: ShaderMaterial = SeaLife.shader_mat("anemone", "res://shaders/seaweed.gdshader")
	m.set_shader_parameter("sway", 3.5)
	m.set_shader_parameter("speed", 1.8)
	return m


# ---------- Ánh sáng: vệt nắng trên đáy, tia nắng xuyên nước ----------

static func caustic_tex() -> NoiseTexture2D:
	if _caustic_tex == null:
		_caustic_tex = _net(0.028)
	return _caustic_tex


## Lưới nắng cho tấm chiếu trùm cả điểm lặn: mắt lưới ~2 m trên thân tàu, tường đá.
static func net_tex() -> NoiseTexture2D:
	if _net_tex == null:
		_net_tex = _net(0.062)
	return _net_tex


static func _net(freq: float) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n.cellular_jitter = 1.0
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	var g := Gradient.new()
	g.set_offset(0, 0.0)
	g.set_color(0, Color(1, 1, 1))
	g.set_offset(1, 0.22)
	g.set_color(1, Color(0, 0, 0))
	g.add_point(0.07, Color(0.55, 0.55, 0.55))
	var t := NoiseTexture2D.new()
	t.width = 1024
	t.height = 1024
	t.seamless = true
	t.noise = n
	t.color_ramp = g
	t.generate_mipmaps = true
	return t


func _build_light() -> void:
	# Vệt nắng: hai lớp decal chiếu từ trên xuống, trôi ngược chiều nhau -> lưới sáng lăn tăn trên cát, xác tàu, san hô.
	var top := -1.5
	var bottom := -depth - 11.0
	for i in 2:
		var dc := Decal.new()
		dc.name = "Caustics%d" % i
		var span := radius * (2.0 if i == 0 else 1.7)
		dc.size = Vector3(span, top - bottom, span)
		dc.position = Vector3(0, (top + bottom) * 0.5, 0)
		dc.rotation.y = 0.0 if i == 0 else 0.61
		dc.texture_emission = net_tex() if _sea != null else caustic_tex()
		dc.emission_energy = (0.85 if i == 0 else 0.6) if _sea == null else (0.20 if i == 0 else 0.15)
		if _sea != null:
			dc.cull_mask = 1             # đáy biển (SeaFloor) đã tự vẽ lưới nắng, chỉ chiếu lên công trình, đá, san hô
		dc.modulate = Color(0.62, 0.92, 1.0)
		dc.albedo_mix = 0.0
		dc.upper_fade = 0.05
		dc.lower_fade = 0.35
		dc.normal_fade = 0.35
		dc.distance_fade_enabled = true
		dc.distance_fade_begin = 70.0
		dc.distance_fade_length = 40.0
		_content.add_child(dc)
		_decals.append(dc)
	# Tia nắng: các tấm dọc chéo nhau (MultiMesh, một lượt vẽ), nghiêng theo hướng nắng.
	var mesh := _cached("rays", _ray_mesh)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	var count := 12
	mm.instance_count = count
	var wc := Vector3(_wreck_xz.x, 0, _wreck_xz.y)
	var tilt := Basis(Vector3(0, 0, 1), 0.22) * Basis(Vector3(1, 0, 0), 0.12)
	for i in count:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * radius * 0.5
		var w := _rng.randf_range(1.6, 4.5)
		var h := depth + _rng.randf_range(0.0, 4.0)
		var b := (tilt * Basis(Vector3.UP, _rng.randf() * TAU)).scaled(Vector3(w, h, w))
		mm.set_instance_transform(i, Transform3D(b, wc + Vector3(cos(a) * r, -0.6, sin(a) * r)))
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "LightRays"
	mmi.multimesh = mm
	mmi.material_override = SeaLife.shader_mat("light_rays", "res://shaders/light_rays.gdshader")
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content.add_child(mmi)


## Hai tấm vuông góc, rộng 1, từ y = 0 (mặt nước, UV.y = 0) xuống y = -1 (UV.y = 1).
static func _ray_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var ax := Vector3(1, 0, 0) if k == 0 else Vector3(0, 0, 1)
		var p00 := -ax * 0.5
		var p10 := ax * 0.5
		var p01 := -ax * 0.5 + Vector3(0, -1, 0)
		var p11 := ax * 0.5 + Vector3(0, -1, 0)
		for q: Array in [[p00, Vector2(0, 0)], [p10, Vector2(1, 0)], [p11, Vector2(1, 1)], [p00, Vector2(0, 0)], [p11, Vector2(1, 1)], [p01, Vector2(0, 1)]]:
			st.set_uv(q[1])
			st.set_normal(Vector3.UP)
			st.add_vertex(q[0])
	return st.commit()


# ---------- Cá, cá mập ----------

func _build_life() -> void:
	var wl := _ground(_wreck_xz.x, _wreck_xz.y)
	var wtop := to_global(_box_c).y + _box_h.y
	var hz := maxf(_box_h.x, _box_h.z)
	var kinds := ["silver", "reef", "angel", "tuna", "reef"]
	var n := _rng.randi_range(4, 5)
	var av := avoid_params()
	for i in n:
		var k: String = kinds[i % kinds.size()]
		var r := _rng.randf_range(5.0, 9.0) if k != "tuna" else _rng.randf_range(12.0, 16.0)
		var centre: Vector3
		var over := i == 1 and k != "tuna"
		if over and str(def.get("kind", "")) != "" and wtop + clampf(r * 0.35, 0.6, 3.0) + 1.8 > SeaFlora.TOP_LIMIT:
			over = false           # công trình cao: trên nóc không đủ chỗ dưới sống tàu, cho đàn này bơi cạnh
		if over:
			# Một đàn lượn ngay phía trên xác tàu (đáy đàn cao hơn nóc thân tàu).
			var hgt := clampf(r * 0.35, 0.6, 3.0)
			centre = to_global(Vector3(wl.x, 0, wl.z))
			centre.y = minf(wtop + hgt * 0.5 + 1.8, -2.5 - hgt * 0.5)
			r = minf(r, hz * 0.9)
		else:
			# Các đàn khác bơi cạnh xác tàu, vòng bơi không chạm thân.
			var a := TAU * i / float(n) + _rng.randf()
			var dist := minf(hz + r * 1.4 + 3.0, radius * 0.66)
			var cl := Vector3(wl.x + cos(a) * dist, 0, wl.z + sin(a) * dist)
			cl.y = _h(cl.x, cl.z) + _rng.randf_range(2.5, 6.0)
			# Vòng bơi đi ngang tảng đá thì nâng cả đàn lên khỏi đỉnh đá.
			cl.y = maxf(cl.y, _rock_top(Vector2(cl.x, cl.z), 0.0, r + 1.0) + clampf(r * 0.35, 0.6, 3.0) * 0.5 + 0.6)
			centre = to_global(Vector3(cl.x, minf(cl.y, -2.5), cl.z))
		var cnt := _rng.randi_range(30, 58) if k != "tuna" else _rng.randi_range(8, 12)
		var s := FishSchool.create(centre, r, cnt, _rng.randi(), k)
		_content.add_child(s)
		s.global_position = centre
		s.home = s.position
		s.set_avoid(av[0], av[1])
		schools.append(s)
	for i2 in int(def.get("sharks", 1)):
		var home := to_global(Vector3(wl.x, minf(wl.y + _rng.randf_range(4.0, 7.0), -3.0), wl.z))
		# Vòng tuần tra nằm ngoài thân xác tàu để cá mập không bơi xuyên qua vỏ.
		var orbit_r := clampf(maxf(hz + 7.0, _rng.randf_range(16.0, 26.0)), 10.0, radius * 0.6)
		var sh := Shark.create(home, orbit_r, radius * 0.85, _rng.randi())
		sh.floor_fn = _floor_rocks
		sh.avoid_fn = wreck_push
		sh.detour_fn = detour_point
		_content.add_child(sh)
		sh.global_position = home + Vector3(cos(i2 * 2.1), 0, sin(i2 * 2.1)) * sh.orbit
		sharks.append(sh)


## Người chơi đang bơi (hoặc null): cá né, cá mập săn.
func set_target(t: Node3D) -> void:
	for s: FishSchool in schools:
		if is_instance_valid(s):
			s.target = t
	for sh: Variant in sharks:
		if is_instance_valid(sh):
			(sh as Shark).target = t


func _process(delta: float) -> void:
	if _content.visible:
		_t += delta
		# Vệt nắng trôi chậm theo hai hướng khác nhau.
		if _decals.size() == 2:
			(_decals[0] as Decal).position.x = sin(_t * 0.11) * 2.6
			(_decals[0] as Decal).position.z = cos(_t * 0.09) * 2.6
			(_decals[1] as Decal).position.x = -cos(_t * 0.08) * 3.1
			(_decals[1] as Decal).position.z = sin(_t * 0.12) * 3.1
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.5
	sharks = sharks.filter(func(s: Variant) -> bool: return is_instance_valid(s))
	var cam := get_viewport().get_camera_3d()
	var near := cam != null and Vector2(cam.global_position.x - position.x, cam.global_position.z - position.z).length() < HIDE_DIST
	if near and _sea != null:
		if _apron == null:
			_build_seabed()
		_apron.visible = not _sea.shown_at(position.x, position.z)
	if near != _content.visible:
		_content.visible = near
		_content.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
