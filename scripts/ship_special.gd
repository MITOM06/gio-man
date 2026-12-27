class_name ShipSpecial
extends RefCounted
## Chi tiết riêng của từng nghề (AL1): lò nấu mỡ và xuồng dự phòng của tàu săn cá voi, chất cháy của tàu hoả công,
## hàng mái chèo dài của xebec. Khoá trong Game.SHIPS: "whaler", "fireship", "oars". Chạy trước DeckClutter để đồ bày tránh ra.

const Geo := ShipBuilder.Geo
const OAR := 8.6

static var _oar_mat: ShaderMaterial = null


static func build(cx: Dictionary) -> void:
	var spec: Dictionary = cx.spec
	if bool(spec.get("whaler", false)):
		_tryworks(cx)
		_skids(cx)
	if int(spec.get("oars", 0)) > 0:
		_oars(cx, int(spec["oars"]))


## Lò gạch hai nồi nấu mỡ, ống khói thấp, củi xếp bên hông.
static func _tryworks(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var z := -8.3
	var y := ShipLayout.floor_y(p, 0.0, z)
	var brick := Color(0.27, 0.150, 0.112, ShipBuilder.M_BRICK)      # gạch ám khói
	var iron := ShipBuilder.C_IRON
	g.box(Vector3(0, y + 0.06, z), Vector3(2.35, 0.12, 1.42), cx.col.wale)      # khay nước ngăn lửa bén sàn
	g.box(Vector3(0, y + 0.52, z), Vector3(2.10, 0.82, 1.20), brick)
	g.box(Vector3(0, y + 0.97, z), Vector3(2.20, 0.08, 1.30), Color(0.33, 0.30, 0.27, ShipBuilder.M_BRICK))
	for e: float in [-0.50, 0.50]:
		var c := Vector3(e, y + 1.01, z - 0.08)
		g.lathe(c, Vector3.UP, [Vector2(0.38, 0.0), Vector2(0.43, 0.10), Vector2(0.46, 0.20), Vector2(0.43, 0.205), Vector2(0.38, 0.06), Vector2(0.0, 0.05)], iron, 18)
		g.cyl(c + Vector3(0, 0.055, 0), c + Vector3(0, 0.13, 0), 0.41, 0.41, Color(0.16, 0.12, 0.07, ShipBuilder.M_LEATHER), 18, true)
		g.box(Vector3(e, y + 0.36, z - 0.605), Vector3(0.46, 0.38, 0.03), iron)      # cửa lò
		g.box(Vector3(e, y + 0.36, z - 0.625), Vector3(0.36, 0.05, 0.03), iron)
		g.box(Vector3(e, y + 1.32, z + 0.50), Vector3(0.34, 0.72, 0.26), iron)       # ống khói
		g.box(Vector3(e, y + 1.70, z + 0.50), Vector3(0.40, 0.05, 0.32), iron)
	for e: float in [-1.06, 1.06]:
		g.box(Vector3(e, y + 0.75, z), Vector3(0.025, 0.07, 1.24), iron)
	# Đai sắt ôm lò và muôi cán dài gác trên nồi.
	g.box(Vector3(0, y + 0.75, z - 0.61), Vector3(2.14, 0.07, 0.025), iron)
	g.cyl(Vector3(-0.95, y + 1.24, z - 0.45), Vector3(0.75, y + 1.24, z + 0.20), 0.018, 0.016, Color(0.36, 0.26, 0.16, ShipBuilder.M_WOOD), 6, true)
	ShipBuilder._foot(cx, "lo_nau_mo", 0, Vector3(-1.18, y, z - 0.72), Vector3(1.18, y + 1.7, z + 0.72))
	# Củi.
	var wx := 1.30
	for i in 16:
		var q := Vector3(wx + 0.07 + 0.11 * (i % 4), y + 0.06 + 0.10 * (i / 4), z + 0.02 * sin(i * 2.3))
		g.cyl(q - Vector3(0, 0, 0.42), q + Vector3(0, 0, 0.42 + 0.03 * sin(i * 5.0)), 0.052, 0.047, Color(0.27 + 0.04 * sin(i * 3.0), 0.215, 0.155, ShipBuilder.M_WOOD), 6, true, true)
	ShipBuilder._foot(cx, "cui", 0, Vector3(wx, y, z - 0.46), Vector3(wx + 0.50, y + 0.45, z + 0.46))


## Hai xuồng săn dự phòng gác trên giàn cao giữa boong (người đi lại bên dưới).
static func _skids(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var c: Color = cx.col.wale
	var zs := [3.95, 6.55]
	var top := -INF
	for z: float in zs:
		top = maxf(top, ShipLayout.floor_y(p, 0.0, z) + 2.42)
	var x := minf(ShipLayout.deck_half_width(p, zs[1]) - 0.55, ShipLayout.stair_inner(p, p.qs) - 0.35)
	for z: float in zs:
		g.box(Vector3(0, top + 0.08, z), Vector3(x * 2.0 + 0.5, 0.16, 0.18), c)
		for sx: float in [-1.0, 1.0]:
			var y := ShipLayout.floor_y(p, x, z)
			g.box(Vector3(x * sx, (y + top) * 0.5, z), Vector3(0.16, top - y, 0.16), c)
			g.box(Vector3((x - 0.24) * sx, top - 0.22, z), Vector3(0.09, 0.62, 0.10), c, Basis(Vector3.BACK, 0.8 * sx))
			ShipBuilder._foot(cx, "cot_gian", 0, Vector3(x * sx - 0.10, y, z - 0.10), Vector3(x * sx + 0.10, top, z + 0.10))
	var sc := Vector3(0.58, 0.62, 0.62)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var wb := ShipBuilder.boat_node(cx, sc, true)
		wb.name = "SkidBoat%d" % i
		wb.position = Vector3(0.80 * sx, top + 0.18 + 0.34 * sc.y, (float(zs[0]) + float(zs[1])) * 0.5)
		(cx.root as Node3D).add_child(wb)
		for z: float in zs:
			(cx.rope as ShipBuilder.Ropes).seg(Vector3(0.80 * sx - 0.72, top + 0.06, z), Vector3(0.80 * sx - 0.55, top + 0.95, z), 0.011, ShipBuilder.C_HEMP)
			(cx.rope as ShipBuilder.Ropes).seg(Vector3(0.80 * sx + 0.72, top + 0.06, z), Vector3(0.80 * sx + 0.55, top + 0.95, z), 0.011, ShipBuilder.C_HEMP)


## Mái chèo hai mạn, một lưới, shader quay (shaders/ship_oar.gdshader). Ship._update_oars đặt row / phase.
static func _oars(cx: Dictionary, n: int) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Mặt cắt dọc mái: [ra ngoài, nửa cao, nửa dày]
	var cut := [[0.0, 0.062, 0.062], [OAR * 0.45, 0.056, 0.056], [OAR - 1.75, 0.045, 0.045], [OAR - 1.45, 0.095, 0.026], [OAR - 0.15, 0.150, 0.016], [OAR, 0.120, 0.012]]
	var ports: Array = (cx.out.footprints as Array).filter(func(f: Dictionary) -> bool: return str(f.n).begins_with("phao"))
	for i in n:
		var t := lerpf(0.30, 0.71, i / float(n - 1))
		var z := ShipLayout.z_of(p, t)
		var y: float = ShipBuilder.deck_y(p, t) - 0.42
		for sx: float in [-1.0, 1.0]:
			var x := (ShipBuilder.half_breadth(p, t, y) - 0.02) * sx
			# Miệng lỗ chèo: khung gỗ bọc da, lòng tối.
			g.box(Vector3(x + 0.025 * sx, y, z), Vector3(0.05, 0.34, 0.44), cx.col.cap)
			g.box(Vector3(x + 0.055 * sx, y, z), Vector3(0.012, 0.22, 0.32), ShipBuilder.C_VOID)
			for k in cut.size() - 1:
				var a: Array = cut[k]
				var b: Array = cut[k + 1]
				for j in 6:
					var u0 := TAU * j / 6.0
					var u1 := TAU * (j + 1) / 6.0
					var q := [Vector3(a[0], sin(u0) * a[1], cos(u0) * a[2]), Vector3(b[0], sin(u0) * b[1], cos(u0) * b[2]),
						Vector3(b[0], sin(u1) * b[1], cos(u1) * b[2]), Vector3(a[0], sin(u1) * a[1], cos(u1) * a[2])]
					for id: int in [0, 1, 2, 0, 2, 3]:
						var v: Vector3 = q[id]
						st.set_normal(Vector3(0, v.y, v.z).normalized())
						st.set_uv(Vector2(z, y))
						st.set_uv2(Vector2(x, j / 6.0))
						st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = "Oars"
	mi.mesh = st.commit()
	if _oar_mat == null:
		_oar_mat = ShaderMaterial.new()
		_oar_mat.shader = load("res://shaders/ship_oar.gdshader")
		_oar_mat.set_shader_parameter("wood", load("res://assets/ship/spar_albedo.jpg"))
		_oar_mat.set_shader_parameter("len", OAR)
	mi.material_override = _oar_mat
	# Shader đẩy đỉnh đi xa chỗ dựng: khai hộp bao thật để không bị cắt nhầm.
	mi.custom_aabb = AABB(Vector3(-float(p.B) * 0.5 - OAR, -2.0, -float(p.L) * 0.5), Vector3(float(p.B) + OAR * 2.0, 8.0, float(p.L)))
	mi.visibility_range_end = 700.0
	mi.visible = false
	(cx.root as Node3D).add_child(mi)
