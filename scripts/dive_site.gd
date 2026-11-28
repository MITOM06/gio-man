class_name DiveSite
extends StaticBody3D
## Điểm lặn: một khoảng đáy cát có xác tàu đắm, rương, sò ngọc, san hô, rong, đàn cá và cá mập.
## Gọi setup(def) SAU add_child. Toạ độ: gốc của node nằm trên mặt nước (y = 0) ngay trên tâm điểm lặn.

const HIDE_DIST := 250.0
const SAND := Color(0.80, 0.74, 0.56)
const SAND_DARK := Color(0.42, 0.42, 0.34)
const CORAL_COLORS := [Color(0.95, 0.42, 0.50), Color(1.0, 0.58, 0.25), Color(0.72, 0.38, 0.85), Color(0.98, 0.82, 0.30), Color(0.35, 0.80, 0.75), Color(0.92, 0.30, 0.30)]

var def: Dictionary = {}
var chests: Array = []
var pearls: Array = []
var sharks: Array = []
var schools: Array = []
var radius := 70.0
var depth := 20.0
var wreck: Node3D = null
var wreck_pos := Vector3.ZERO      # toàn cục

var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _content: Node3D
var _check := 0.0
var _wreck_xz := Vector2.ZERO      # cục bộ
var _wreck_r := 10.0


func setup(d: Dictionary) -> void:
	def = d
	name = str(d.get("id", "dive"))
	radius = float(d.get("radius", 70.0))
	depth = float(d.get("depth", 20.0))
	position = Vector3(float(d["x"]), 0.0, float(d["z"]))
	collision_layer = 1
	collision_mask = 0
	_rng.seed = int(d.get("seed", 1))
	_noise.seed = int(d.get("seed", 1))
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.035
	_noise.fractal_octaves = 3
	_content = Node3D.new()
	_content.name = "Content"
	add_child(_content)
	_build_seabed()
	_build_wreck()
	_build_chests()
	_build_pearls()
	_build_reef()
	_build_life()


# ---------- Đáy biển ----------

func _h(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z) / radius
	var base := -depth + _noise.get_noise_2d(x, z) * 1.3 + _noise.get_noise_2d(x * 4.0 + 50.0, z * 4.0) * 0.25
	return base - 10.0 * smoothstep(0.78, 1.0, r)


## Cao độ đáy (số âm) tại toạ độ toàn cục; ngoài điểm lặn trả về -200.
func floor_y(gx: float, gz: float) -> float:
	var x := gx - position.x
	var z := gz - position.z
	if x * x + z * z > radius * radius:
		return -200.0
	return _h(x, z)


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, _h(x, z), z)


func _build_seabed() -> void:
	var n := 60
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
			var h := _h(x, z)
			verts.append(Vector3(x, h, z))
			var nrm := Vector3(_h(x - 1.0, z) - _h(x + 1.0, z), 2.0, _h(x, z - 1.0) - _h(x, z + 1.0)).normalized()
			norms.append(nrm)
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
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	add_child(cs)


# ---------- Xác tàu ----------

func _build_wreck() -> void:
	var tier := 1 + (_rng.randi() % 4)
	var spec: Dictionary = Game.SHIPS[tier]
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
	# Phủ rêu: lớp vật liệu trong mờ đè lên, không đụng tới vật liệu dùng chung của tàu.
	var algae := SeaLife.flat_mat("algae", Color(0.10, 0.24, 0.17, 0.5), 1.0, 0.0, true)
	for n: Node in wreck.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.material_overlay = algae
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for n2: Node in wreck.find_children("*", "Light3D", true, false):
		(n2 as Light3D).visible = false
	set_meta("wreck_side", side)
	set_meta("wreck_spec", spec)
	# Khối va chạm xấp xỉ thân tàu.
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(B * 0.78, F + D, L * 0.86)
	cs.shape = box
	cs.transform = wreck.transform * Transform3D(Basis.IDENTITY, Vector3(0, (F - D) * 0.5, 0))
	add_child(cs)


func _wreck_local(v: Vector3) -> Vector3:
	# Điểm cạnh xác tàu (toạ độ của tàu, bỏ qua độ nghiêng) -> toạ độ cục bộ của điểm lặn, bám đáy.
	var yaw := wreck.rotation.y
	var p := Vector3(_wreck_xz.x, 0, _wreck_xz.y) + Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.z)
	return _ground(p.x, p.z)


func _build_chests() -> void:
	var count := int(def.get("chests", 1))
	var spec: Dictionary = get_meta("wreck_spec")
	var side: float = get_meta("wreck_side")
	var B: float = spec["beam"]
	var L: float = spec["length"]
	for i in count:
		var cid := "%s_%d" % [str(def.get("id", "dive")), i]
		var gold := int(_rng.randf_range(600.0, 2200.0) * depth / 20.0)
		var zz := lerpf(-L * 0.3, L * 0.3, (i + 0.5) / float(count)) + _rng.randf_range(-1.5, 1.5)
		var lp := _wreck_local(Vector3((B * 0.5 + 2.4 + _rng.randf_range(0.0, 1.6)) * -side, 0, zz))
		if Game.chests_opened.has(cid):
			continue
		var n := Island.kit("chest")
		n.position = lp + Vector3(0, -0.08, 0)
		n.rotation = Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.15, 0.15))
		n.scale = Vector3.ONE * 1.2
		_content.add_child(n)
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.82, 0.35)
		glow.light_energy = 2.2
		glow.omni_range = 7.0
		glow.position = Vector3(0, 1.3, 0)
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
	var shell := SphereMesh.new()
	shell.radius = 0.24
	shell.height = 0.16
	shell.radial_segments = 10
	shell.rings = 4
	var pearl := SphereMesh.new()
	pearl.radius = 0.07
	pearl.height = 0.14
	pearl.radial_segments = 8
	pearl.rings = 4
	var shell_m := SeaLife.flat_mat("shell", Color(0.78, 0.70, 0.62), 0.6)
	var pearl_m := SeaLife.flat_mat("pearl", Color(0.96, 0.96, 1.0), 0.2, 1.6)
	var count := _rng.randi_range(8, 14)
	for i in count:
		var p := _free_spot(4.0, radius * 0.62)
		var n := Node3D.new()
		n.position = p + Vector3(0, 0.05, 0)
		n.rotation.y = _rng.randf() * TAU
		var lo := MeshInstance3D.new()
		lo.mesh = shell
		lo.material_override = shell_m
		n.add_child(lo)
		var hi := MeshInstance3D.new()
		hi.mesh = shell
		hi.material_override = shell_m
		hi.position = Vector3(0, 0.13, -0.14)
		hi.rotation.x = -0.9
		n.add_child(hi)
		var pe := MeshInstance3D.new()
		pe.mesh = pearl
		pe.material_override = pearl_m
		pe.position = Vector3(0, 0.1, 0.02)
		n.add_child(pe)
		_content.add_child(n)
		pearls.append({"node": n, "gold": _rng.randi_range(40, 90)})


# ---------- San hô, đá, rong ----------

static func _branch_coral() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 7:
		var c := CylinderMesh.new()
		c.bottom_radius = 0.09
		c.top_radius = 0.035
		c.height = rng.randf_range(0.6, 1.2)
		c.radial_segments = 5
		c.rings = 1
		var b := Basis(Vector3(1, 0, 0), rng.randf_range(0.15, 0.75)).rotated(Vector3.UP, TAU * i / 7.0 + rng.randf())
		var xf := Transform3D(b, b * Vector3(0, c.height * 0.5, 0))
		st.append_from(c, 0, xf)
		# Nhánh con
		var c2 := CylinderMesh.new()
		c2.bottom_radius = 0.045
		c2.top_radius = 0.02
		c2.height = c.height * 0.5
		c2.radial_segments = 4
		c2.rings = 1
		var b2 := b * Basis(Vector3(0, 0, 1), rng.randf_range(0.5, 0.9))
		st.append_from(c2, 0, Transform3D(b2, b * Vector3(0, c.height * 0.6, 0) + b2 * Vector3(0, c2.height * 0.5, 0)))
	st.generate_normals()
	return st.commit()


static func _tube_coral() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 5:
		var c := CylinderMesh.new()
		c.bottom_radius = 0.10
		c.top_radius = 0.16
		c.height = rng.randf_range(0.5, 1.3)
		c.radial_segments = 7
		c.rings = 1
		c.cap_top = false
		var a := TAU * i / 5.0
		var b := Basis(Vector3(cos(a), 0, sin(a)), 0.18)
		st.append_from(c, 0, Transform3D(b, Vector3(cos(a) * 0.2, c.height * 0.5, sin(a) * 0.2)))
	st.generate_normals()
	return st.commit()


static func _weed_blade() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 6
	for i in seg:
		var y0 := i / float(seg)
		var y1 := (i + 1) / float(seg)
		var w0 := 0.11 * (1.0 - y0 * 0.75)
		var w1 := 0.11 * (1.0 - y1 * 0.75)
		for v: Vector3 in [Vector3(-w0, y0, 0), Vector3(w0, y0, 0), Vector3(w1, y1, 0), Vector3(-w0, y0, 0), Vector3(w1, y1, 0), Vector3(-w1, y1, 0)]:
			var s := lerpf(0.55, 1.0, v.y)
			st.set_color(Color(s, s, s))
			st.add_vertex(v)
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


func _build_reef() -> void:
	var dome := SphereMesh.new()
	dome.radius = 0.55
	dome.height = 0.7
	dome.radial_segments = 10
	dome.rings = 5
	var kinds: Array = [dome, _branch_coral(), _tube_coral()]
	var xf: Array = [[], [], []]
	var col: Array = [[], [], []]
	var weed_xf: Array = []
	var weed_col: Array = []
	var bubble_spots: Array = []
	var patches := _rng.randi_range(6, 8)
	for pi in patches:
		var centre := _free_spot(_wreck_r * 0.8, radius * 0.55)
		if pi < 3:
			bubble_spots.append(centre)
		for k in _rng.randi_range(9, 14):
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * 5.5
			var p := _ground(centre.x + cos(a) * r, centre.z + sin(a) * r)
			var ki := _rng.randi() % 3
			var s := _rng.randf_range(0.7, 2.0)
			var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.8, 1.3), s))
			(xf[ki] as Array).append(Transform3D(b, p + Vector3(0, -0.05 if ki > 0 else 0.1 * s, 0)))
			var c: Color = CORAL_COLORS[_rng.randi() % CORAL_COLORS.size()]
			(col[ki] as Array).append(c.lerp(Color(_rng.randf(), _rng.randf(), _rng.randf()), 0.1))
		for k2 in _rng.randi_range(18, 28):
			var a2 := _rng.randf() * TAU
			var r2 := sqrt(_rng.randf()) * 7.0
			var p2 := _ground(centre.x + cos(a2) * r2, centre.z + sin(a2) * r2)
			var hgt := _rng.randf_range(1.4, 3.6)
			var b2 := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.6, hgt, 1.6))
			weed_xf.append(Transform3D(b2, p2 - Vector3(0, 0.1, 0)))
			weed_col.append(Color(0.12, 0.42, 0.20).lerp(Color(0.35, 0.50, 0.15), _rng.randf()))
	# Rong mọc cả trên xác tàu và quanh mép.
	for k3 in 40:
		var p3 := _free_spot(2.0, radius * 0.7)
		var b3 := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.4, _rng.randf_range(1.0, 2.4), 1.4))
		weed_xf.append(Transform3D(b3, p3 - Vector3(0, 0.1, 0)))
		weed_col.append(Color(0.10, 0.36, 0.22).lerp(Color(0.30, 0.46, 0.16), _rng.randf()))
	var coral_mat := SeaLife.vcol_mat("coral", 0.85)
	for ki2 in 3:
		if not (xf[ki2] as Array).is_empty():
			_multimesh(kinds[ki2], coral_mat, xf[ki2], col[ki2])
	_multimesh(_weed_blade(), SeaLife.shader_mat("seaweed", "res://shaders/seaweed.gdshader"), weed_xf, weed_col)

	# Đá (Kenney Nature Kit), gộp thành một mesh.
	var sts := {}
	var mats := {}
	var rocks := ["rock_largeA", "rock_largeB", "rock_largeC", "rock_largeD", "rock_tallA", "rock_tallB", "rock_smallA", "rock_smallB", "stone_largeA", "stone_tallA"]
	for k4 in _rng.randi_range(14, 20):
		var p4 := _free_spot(_wreck_r * 0.6, radius * 0.72)
		var s4 := _rng.randf_range(1.6, 4.5)
		var b4 := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s4)
		Island._append(sts, mats, Island.NATURE + str(rocks[_rng.randi() % rocks.size()]) + ".glb", Transform3D(b4, p4 - Vector3(0, 0.3, 0)))
	for key: String in sts.keys():
		var st: SurfaceTool = sts[key]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = SeaLife.flat_mat("searock", Color(0.34, 0.36, 0.34), 1.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_content.add_child(mi)

	# Bong bóng khí.
	var bub := SphereMesh.new()
	bub.radius = 0.05
	bub.height = 0.1
	bub.radial_segments = 6
	bub.rings = 3
	bub.material = SeaLife.flat_mat("bubble", Color(0.80, 0.93, 1.0, 0.55), 0.1, 0.4, true)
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


# ---------- Cá, cá mập ----------

func _build_life() -> void:
	var wl := _ground(_wreck_xz.x, _wreck_xz.y)
	var kinds := ["silver", "reef", "angel", "tuna", "reef"]
	var n := _rng.randi_range(4, 5)
	for i in n:
		var k: String = kinds[i % kinds.size()]
		var a := TAU * i / float(n) + _rng.randf()
		var off := _rng.randf_range(0.0, _wreck_r * 0.9)
		var r := _rng.randf_range(5.0, 9.0) if k != "tuna" else _rng.randf_range(12.0, 16.0)
		var cy := wl.y + _rng.randf_range(3.0, 8.0)
		var centre := to_global(Vector3(wl.x + cos(a) * off, minf(cy, -2.5), wl.z + sin(a) * off))
		var cnt := _rng.randi_range(30, 58) if k != "tuna" else _rng.randi_range(8, 12)
		var s := FishSchool.create(centre, r, cnt, _rng.randi(), k)
		_content.add_child(s)
		s.global_position = centre
		s.home = s.position
		schools.append(s)
	for i2 in int(def.get("sharks", 1)):
		var home := to_global(Vector3(wl.x, minf(wl.y + _rng.randf_range(4.0, 7.0), -3.0), wl.z))
		# Vòng tuần tra nằm ngoài thân xác tàu để cá mập không bơi xuyên qua vỏ.
		var orbit_r := clampf(maxf(_wreck_r + 7.0, _rng.randf_range(16.0, 26.0)), 10.0, radius * 0.6)
		var sh := Shark.create(home, orbit_r, radius * 0.85, _rng.randi())
		sh.floor_fn = floor_y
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
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.5
	sharks = sharks.filter(func(s: Variant) -> bool: return is_instance_valid(s))
	var cam := get_viewport().get_camera_3d()
	var near := cam != null and Vector2(cam.global_position.x - position.x, cam.global_position.z - position.z).length() < HIDE_DIST
	if near != _content.visible:
		_content.visible = near
		_content.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
