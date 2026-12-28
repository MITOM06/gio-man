class_name Lighthouses
extends Node3D
## Hải đăng (ROADMAP AB6): thân rỗng sơn trắng – đỏ, bước vào được qua cửa phía đất liền, thang sắt bám vách
## trong leo lên phòng đèn, sàn đèn có lan can; đêm đèn quét hai luồng. Hải đăng ở đảo cảng do settlement.gd
## dựng (qua raise()), hải đăng ở mũi đất lục địa do nút này tự dựng. Cả hai hiện trên hải đồ.
## Toạ độ trong raise(): cục bộ của `parent` (đảo hoặc nút này), gốc = chân tháp ở mức đất thấp nhất.

const SEG := 16
const R0 := 3.2              # bán kính ngoài của thân ở mặt sàn trong
const R1 := 2.45             # ... ở sàn đèn
const TH := 0.34             # bề dày vách
const H := 15.0              # sàn đèn cao hơn sàn trong
const DOOR_H := 3.0
const TOP_R := 3.3
const BEAM_LEN := 120.0
const SEE_DIST := 3200.0

## Mũi đất lục địa: [id, tên, vị trí dọc bờ v] (mainland.gd).
const CAPES := [
	["hd_bac", "Hải đăng Mũi Sương", -3900.0],
	["hd_ghenh", "Hải đăng Ghềnh Đá", -1850.0],
	["hd_dong", "Hải đăng Hòn Én", 4500.0],
	["hd_muoi", "Hải đăng Đồng Muối", 6500.0],
]

## id -> {name, isl ("dat_lien" hoặc id đảo), pos (chân, toàn cục), lamp (toàn cục), a, b, base, top, face}
static var records := {}

var world: Node
var _live := {}              # id -> {pivot, light, glow, core}
var _cone_mesh: Mesh
var _t := 0.0
var _tick := 0.0
var _beam: ShaderMaterial    # chung cho mọi tia


## Tia đèn: mép mềm (mặt nghiêng so với mắt thì mờ dần), tia quét sát camera thì tan, không thành mảng che màn hình.
const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float strength = 0.0;
void fragment() {
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * strength * edge * edge * smoothstep(8.0, 60.0, length(VERTEX));
}
"""


static func _beam_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = BEAM_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## Dựng một hải đăng. parent: nút chứa; at: chân tháp (cục bộ parent, y = đất thấp nhất quanh chân);
## floor_h: sàn trong cao hơn `at` bao nhiêu; door: hướng XZ ra cửa; ground: (x, z cục bộ parent) -> y;
## col: (shape, xf cục bộ parent) thêm va chạm. Trả về bản ghi (đã lưu vào records[id]).
static func raise(parent: Node3D, origin_g: Vector3, id: String, name_: String, isl_id: String,
		at: Vector3, floor_h: float, door: Vector2, ground: Callable, col: Callable) -> Dictionary:
	var b := GeoKit.Batch.new(at)
	var small := GeoKit.Batch.new(at)
	var stone := Settlement.m_stone()
	var white := Settlement.m_white()
	var red := Settlement.m_red()
	var iron := Settlement.m_iron()
	var roof := Settlement.m_roof_metal()
	var F := at.y + floor_h
	var c := Vector3(at.x, F, at.z)
	var up := Vector3.UP
	var da := atan2(door.x, door.y)          # góc quanh trục đứng, 0 = +Z
	var dir_of := func(a: float) -> Vector3: return Vector3(sin(a), 0, cos(a))
	var box := func(batch: GeoKit.Batch, m: Material, size: Vector3, xf: Transform3D, solid: bool) -> void:
		batch.box(m, size, xf, 0.03)
		if solid:
			var bs := BoxShape3D.new()
			bs.size = size
			col.call(bs, xf)

	# Bệ đá đặc (đỉnh bệ = sàn trong).
	var plinth_r := R0 + 0.35
	var low := at.y - 1.6
	b.cyl(stone, Vector3(at.x, low, at.z), c, plinth_r + 0.15, plinth_r, SEG)
	var pc := CylinderShape3D.new()
	pc.radius = plinth_r
	pc.height = F - low
	col.call(pc, Transform3D(Basis(), Vector3(at.x, (F + low) * 0.5, at.z)))

	# Bậc / dốc lên cửa: từ đất ngoài cửa tới mép bệ.
	var dv: Vector3 = dir_of.call(da)
	var edge: Vector3 = c + dv * (plinth_r - 0.1)
	var run := 1.4
	for i in 3:
		var q: Vector3 = c + dv * (plinth_r + run)
		var drop := F - float(ground.call(q.x, q.z))
		run = clampf(drop * 1.7, 1.2, 9.0)
	var foot: Vector3 = c + dv * (plinth_r + run)
	foot.y = minf(float(ground.call(foot.x, foot.z)), F) - 0.05
	var ramp := GeoKit.beam_xf(foot - (edge - foot).normalized() * 0.4, edge)
	ramp.origin -= ramp.basis.y * 0.45
	box.call(b, stone, Vector3(2.0, 0.9, foot.distance_to(edge) + 0.4), ramp, true)
	var n_step := int(run / 0.4)
	for i in n_step:
		var p := foot.lerp(edge, (i + 0.5) / n_step)
		b.box(stone, Vector3(2.02, 0.07, 0.26), Transform3D(Basis(up, da), p + up * 0.02), 0.02)

	# Thân rỗng: SEG mảnh vách nghiêng, chia 5 khoang trắng / đỏ; khoang dưới cùng chừa cửa.
	var bands := [0.0, DOOR_H, 6.0, 9.0, 12.0, H]
	var rad := func(y: float) -> float: return lerpf(R0, R1, y / H)
	for k in bands.size() - 1:
		var y0: float = bands[k]
		var y1: float = bands[k + 1]
		for i in SEG:
			var a := da + TAU * (i + 0.5) / SEG
			if k == 0 and (i == 0 or i == SEG - 1):
				continue
			var d: Vector3 = dir_of.call(a)
			var r0: float = rad.call(y0)
			var r1: float = rad.call(y1)
			var p0 := c + d * (r0 - TH * 0.5) + up * y0
			var p1 := c + d * (r1 - TH * 0.5) + up * y1
			var yv := (p1 - p0).normalized()
			var xv := up.cross(d).normalized()
			var xf := Transform3D(Basis(xv, yv, xv.cross(yv)), (p0 + p1) * 0.5)
			var w := 2.0 * r0 * tan(PI / SEG) + 0.02
			box.call(b, white if k % 2 == 0 else red, Vector3(w, p0.distance_to(p1) + 0.02, TH), xf, true)
			# Cửa sổ nhỏ so le.
			if k > 0 and (i + k * 5) % 8 == 3:
				var mid := c + d * (float(rad.call((y0 + y1) * 0.5)) + 0.01) + up * (y0 + y1) * 0.5
				small.box(GeoKit.flat("win_dark", Color(0.06, 0.06, 0.08), 0.3), Vector3(0.45, 0.75, 0.1), Transform3D(Basis(up, a), mid), 0.02)
				small.box(stone, Vector3(0.65, 0.1, 0.2), Transform3D(Basis(up, a), mid - up * 0.43), 0.02)
	# Khung cửa đá + bảng.
	for s: float in [-1.0, 1.0]:
		var a := da + s * TAU / SEG
		box.call(b, stone, Vector3(0.28, DOOR_H, 0.5), Transform3D(Basis(up, a), c + (dir_of.call(a) as Vector3) * (R0 - 0.2) + up * DOOR_H * 0.5), false)
	b.box(stone, Vector3(2.7, 0.3, 0.6), Transform3D(Basis(up, da), c + dv * (R0 - 0.2) + up * (DOOR_H + 0.1)), 0.05)

	# Sàn đèn: các mảnh hình quạt, chừa lỗ thang phía đối diện cửa.
	var deck := GeoKit.mat("wood_planks", Color(0.5, 0.38, 0.26))
	var rings := [[0.0, 0.9], [0.9, 2.35], [2.35, TOP_R]]
	for i in SEG:
		var a0 := da + TAU * i / SEG
		var a1 := da + TAU * (i + 1) / SEG
		for k in rings.size():
			if k == 1 and (i == SEG / 2 - 1 or i == SEG / 2):
				continue
			var ri: float = rings[k][0]
			var ro: float = rings[k][1]
			var pts := PackedVector3Array()
			for y: float in [H - 0.24, H]:
				for q: Array in [[a0, ri], [a0, ro], [a1, ro], [a1, ri]]:
					pts.append(c + (dir_of.call(float(q[0])) as Vector3) * float(q[1]) + up * y)
			_slab(b, deck if k < 2 else stone, pts)
			var cv := ConvexPolygonShape3D.new()
			cv.points = pts
			col.call(cv, Transform3D.IDENTITY)
	# Lan can sắt quanh sàn.
	for i in SEG:
		var a0 := da + TAU * i / SEG
		var a1 := da + TAU * (i + 1) / SEG
		var p0: Vector3 = c + (dir_of.call(a0) as Vector3) * (TOP_R - 0.1) + up * H
		var p1: Vector3 = c + (dir_of.call(a1) as Vector3) * (TOP_R - 0.1) + up * H
		small.cyl(iron, p0, p0 + up * 1.05, 0.035, 0.035, 5, false)
		small.cyl(iron, p0 + up * 1.05, p1 + up * 1.05, 0.045, 0.045, 5, false)
		small.cyl(iron, p0 + up * 0.55, p1 + up * 0.55, 0.025, 0.025, 4, false)
		var rs := BoxShape3D.new()
		rs.size = Vector3(p0.distance_to(p1) + 0.06, 1.1, 0.1)
		col.call(rs, Transform3D(Basis(up, (a0 + a1) * 0.5), (p0 + p1) * 0.5 + up * 0.55))
		if i % 2 == 1:
			# Công xôn đá đỡ mép sàn.
			var d: Vector3 = dir_of.call(a0)
			b.beam(stone, c + d * (R1 - 0.05) + up * (H - 1.0), c + d * (TOP_R - 0.15) + up * (H - 0.25), 0.22, 0.26)
	# Lan can bao kín lỗ thang để đi trên sàn đèn không hụt chân xuống lòng tháp (rơi 15 m là gần chết).
	var h0 := da + TAU * (SEG / 2 - 1) / SEG
	var h1 := da + TAU * (SEG / 2 + 1) / SEG
	var hole := [[h0, 2.35], [h0, 0.9], [da + PI, 0.9], [h1, 0.9], [h1, 2.35], [da + PI, 2.35], [h0, 2.35]]
	for i in hole.size() - 1:
		var p0: Vector3 = c + (dir_of.call(float(hole[i][0])) as Vector3) * float(hole[i][1]) + up * H
		var p1: Vector3 = c + (dir_of.call(float(hole[i + 1][0])) as Vector3) * float(hole[i + 1][1]) + up * H
		small.cyl(iron, p0, p0 + up * 1.0, 0.03, 0.03, 5, false)
		small.cyl(iron, p1, p1 + up * 1.0, 0.03, 0.03, 5, false)
		small.cyl(iron, p0 + up * 1.0, p1 + up * 1.0, 0.04, 0.04, 5, false)
		small.cyl(iron, p0 + up * 0.55, p1 + up * 0.55, 0.022, 0.022, 4, false)
		var hb := BoxShape3D.new()
		hb.size = Vector3(0.08, 1.2, p0.distance_to(p1))
		var along := (p1 - p0).normalized()
		col.call(hb, Transform3D(Basis(Vector3.UP, atan2(along.x, along.z)), (p0 + p1) * 0.5 + up * 0.6))
	# Trụ đỡ mái, mái vòm đồng.
	for i in 8:
		var a := da + TAU * (i + 0.5) / 8.0
		var p: Vector3 = c + (dir_of.call(a) as Vector3) * 2.45 + up * H
		b.cyl(iron, p, p + up * 3.0, 0.07, 0.06, 6, false)
		var ps := CylinderShape3D.new()
		ps.radius = 0.08
		ps.height = 3.0
		col.call(ps, Transform3D(Basis(), p + up * 1.5))
	var ry := F + H + 3.0
	var top := Vector3(at.x, ry, at.z)
	b.cyl(roof, top, top + up * 0.2, 2.85, 2.85, SEG)
	b.cyl(roof, top + up * 0.2, top + up * 1.7, 2.75, 0.2, SEG)
	b.cyl(iron, top + up * 1.6, top + up * 2.7, 0.05, 0.02, 5)
	b.cyl(roof, top + up * 1.7, top + up * 2.0, 0.24, 0.0, 8)
	# Bệ đèn giữa phòng.
	var lamp := c + up * H
	b.cyl(iron, lamp, lamp + up * 0.9, 0.5, 0.36, 12)
	b.cyl(roof, lamp + up * 2.05, lamp + up * 2.25, 0.45, 0.2, 12)
	var ls := CylinderShape3D.new()
	ls.radius = 0.55
	ls.height = 2.25
	col.call(ls, Transform3D(Basis(), lamp + up * 1.12))

	# Thang sắt bám vách trong, đối diện cửa: từ sàn trong xuyên lỗ sàn đèn.
	var av: Vector3 = dir_of.call(da + PI)
	var side := up.cross(av).normalized()
	var la := c + av * (R0 - TH - 0.28)
	var lb := c + av * (R1 - TH - 0.28) + up * H
	for s: float in [-0.3, 0.3]:
		small.cyl(iron, la + side * s, lb + side * s + (lb - la).normalized() * 0.7, 0.045, 0.045, 6, false)
	var ln := la.distance_to(lb)
	var y := 0.35
	while y < ln:
		var p := la.lerp(lb, y / ln)
		small.cyl(iron, p - side * 0.3, p + side * 0.3, 0.025, 0.025, 5, false)
		if fposmod(y, 1.9) < 0.38:
			for s: float in [-0.3, 0.3]:
				small.cyl(iron, p + side * s, p + side * s + av * 0.3, 0.025, 0.025, 4, false)
		y += 0.38
	# Đồ người gác trong phòng dưới.
	for e: Array in [[PI * 0.55, "barrel"], [-PI * 0.55, "crate"], [PI * 0.68, "crate"]]:
		var p: Vector3 = c + (dir_of.call(da + float(e[0])) as Vector3) * (R0 - 0.95)
		small.model(Island.KIT + str(e[1]) + ".glb", Transform3D(Basis(up, float(e[0]) * 2.0).scaled(Vector3.ONE * 0.65), p))
		var cs := CylinderShape3D.new()
		cs.radius = 0.38
		cs.height = 0.8
		col.call(cs, Transform3D(Basis(), p + up * 0.4))

	var mi := b.flush(parent, "Lighthouse_" + id, SEE_DIST, true)
	if mi != null:
		mi.visibility_range_end_margin = 60.0
	small.flush(parent, "LighthouseProps_" + id, 260.0, false)
	var inner := OmniLight3D.new()
	inner.light_color = Color(1.0, 0.75, 0.45)
	inner.light_energy = 0.9
	inner.omni_range = 7.0
	inner.shadow_enabled = false
	inner.distance_fade_enabled = true
	inner.distance_fade_begin = 60.0
	inner.position = c + up * 2.6 + av * 0.8
	parent.add_child(inner)

	# Lên tới nơi thì bước qua lan can lỗ thang sang chỗ đứng ngay bên cạnh (không vòng qua đèn sang phía kia).
	var exit := lamp + (dir_of.call(h1 + 0.36) as Vector3) * 1.62
	var rec := {"id": id, "name": name_, "isl": isl_id, "pos": origin_g + at, "lamp": origin_g + lamp + up * 1.5,
		"a": origin_g + la, "b": origin_g + lb, "base": origin_g + la - av * 0.5, "top": origin_g + exit,
		"ladder": {"foot": origin_g + la, "up": (lb - la) / ln, "first": 0.35, "gap": 0.38, "len": ln, "out": -av, "rad": 0.025, "deep": 0.025,
			"back": 0.24, "ground": origin_g.y + la.y, "top": origin_g.y + lb.y + LadderLine.OVER, "rail_up": 0.7},
		"door": origin_g + foot, "face": atan2(av.x, av.z), "dir": Vector3(door.x, 0, door.y)}
	records[id] = rec
	return rec


## Tấm dày hình quạt từ 8 đỉnh (4 đỉnh mặt dưới rồi 4 đỉnh mặt trên, cùng thứ tự).
static func _slab(b: GeoKit.Batch, m: Material, p: PackedVector3Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3.ZERO
	for v: Vector3 in p:
		mid += v / 8.0
	for q: Array in [[4, 5, 6, 7], [0, 3, 2, 1], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		var a := p[q[0]]
		var bb := p[q[1]]
		var c := p[q[2]]
		var d := p[q[3]]
		var n := (bb - a).cross(c - a)
		if n.length() < 0.0001:
			n = (c - a).cross(d - a)
		if n.length() < 0.0001:
			continue
		n = n.normalized()
		var fc := (a + bb + c + d) * 0.25
		if n.dot(fc - mid) < 0.0:
			n = -n
		for tri: Array in [[a, bb, c], [a, c, d]]:
			var t0: Vector3 = tri[0]
			var t1: Vector3 = tri[1]
			var t2: Vector3 = tri[2]
			# Godot coi mặt trước là chiều kim đồng hồ.
			if (t1 - t0).cross(t2 - t0).dot(n) > 0.0:
				var tmp := t1
				t1 = t2
				t2 = tmp
			for v: Vector3 in [t0, t1, t2]:
				st.set_normal(n)
				st.set_uv(Vector2(v.x, v.z))
				st.add_vertex(v)
	var arr := st.commit_to_arrays()
	b._add("p%d" % m.get_instance_id(), m, [arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], arr[Mesh.ARRAY_TEX_UV]], Transform3D.IDENTITY, 1)


static func _cone() -> ArrayMesh:
	# Tia mảnh, sáng gần đèn rồi tắt nhanh theo khoảng cách (từng khoanh: [xa, bán kính, độ đậm]):
	# nón to tắt đều suốt 120 m thì nhìn ngang tầm đèn thành một dải sáng vắt ngang chân trời.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := Color(1.0, 0.9, 0.62)
	var rings: Array[Vector3] = [Vector3(1.0, 0.35, 0.2), Vector3(12.0, 0.7, 0.11), Vector3(40.0, 1.35, 0.035), Vector3(BEAM_LEN, 2.4, 0.0)]
	for j in rings.size() - 1:
		var r0 := rings[j]
		var r1 := rings[j + 1]
		for i in 14:
			var a0 := TAU * i / 14.0
			var a1 := TAU * (i + 1) / 14.0
			var p := [Vector3(cos(a0) * r0.y, sin(a0) * r0.y, r0.x), Vector3(cos(a1) * r0.y, sin(a1) * r0.y, r0.x),
				Vector3(cos(a1) * r1.y, sin(a1) * r1.y, r1.x), Vector3(cos(a0) * r1.y, sin(a0) * r1.y, r1.x)]
			var ang := [a0, a1, a1, a0]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(tint, r0.z if k < 2 else r1.z))
				st.set_normal(Vector3(cos(float(ang[k])), sin(float(ang[k])), 0.0))
				st.add_vertex(p[k])
	return st.commit()


func setup(w: Node) -> void:
	world = w
	name = "Lighthouses"
	_raise_capes()
	for id: String in records:
		light_up(id)


## Gắn đèn quay cho một hải đăng đã ghi vào records. Đảo lớn dựng hải đăng muộn (scripts/big_isle.gd) gọi lại.
func light_up(id: String) -> void:
	if _live.has(id) or not records.has(id):
		return
	if _beam == null:
		_beam = _beam_mat()
	if _cone_mesh == null:
		_cone_mesh = _cone()
	var cone := _cone_mesh
	var r: Dictionary = records[id]
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.global_position = r["lamp"]
	for s in 2:
		var arm := Node3D.new()
		arm.rotation = Vector3(0.03, PI * s, 0)
		pivot.add_child(arm)
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = _beam
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = SEE_DIST
		arm.add_child(mi)
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.86, 0.58)
	spot.light_energy = 6.0
	spot.spot_range = 90.0
	spot.spot_angle = 9.0
	spot.shadow_enabled = false
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 300.0
	spot.rotation = Vector3(-0.14, PI, 0)
	pivot.add_child(spot)
	var lens := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.36
	cm.bottom_radius = 0.36
	cm.height = 1.1
	cm.radial_segments = 12
	lens.mesh = cm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.75, 0.85, 0.9)
	gm.roughness = 0.1
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.82, 0.45)
	gm.emission_energy_multiplier = 0.0
	lens.material_override = gm
	lens.visibility_range_end = 900.0
	add_child(lens)
	lens.global_position = (r["lamp"] as Vector3) - Vector3(0, 0.05, 0)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.82, 0.5)
	glow.light_energy = 2.0
	glow.omni_range = 16.0
	glow.shadow_enabled = false
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 250.0
	add_child(glow)
	glow.global_position = (r["lamp"] as Vector3) + Vector3(0, 0.4, 0)
	_live[id] = {"pivot": pivot, "glow": glow, "mat": gm, "k": float(hash(id) % 628) / 100.0}


## Hải đăng ở mũi đất lục địa: chọn chỗ đất cao, phẳng sát bờ quanh vị trí v cho trước.
func _raise_capes() -> void:
	var ml: Mainland = world.get("mainland")
	if ml == null:
		return
	for cape: Array in CAPES:
		var best := Vector2.ZERO
		var best_s := -1e9
		for k in 41:
			var v := float(cape[2]) + (k - 20) * 14.0
			var coast := Mainland.SW * ml.coast_u(v) + Mainland.ALONG * v
			var inl := ml.inland_at(coast.x, coast.y)
			for d: float in [18.0, 26.0, 36.0, 48.0, 64.0]:
				var p: Vector2 = coast + inl * d
				if ml._in_site(p.x, p.y, 40.0) or ml.road_at(p.x, p.y).x < 22.0:
					continue
				var h := ml.height(p.x, p.y)
				if h < 2.6 or h > 40.0:
					continue
				var lo := h
				var hi := h
				for j in 8:
					var q := p + Vector2.from_angle(TAU * j / 8.0) * 5.0
					var hq := ml.height(q.x, q.y)
					lo = minf(lo, hq)
					hi = maxf(hi, hq)
				if hi - lo > 4.0:
					continue
				var s := h * 0.3 - (hi - lo) * 2.0 - d * 0.12 - absf(v - float(cape[2])) * 0.02
				if s > best_s:
					best_s = s
					best = p
		if best_s < -1e8:
			push_warning("Lighthouses: không tìm được chỗ cho %s" % cape[0])  # no-tr
			records.erase(cape[0])
			continue
		var lo2 := 1e9
		var hi2 := -1e9
		for j in 17:
			var q := best + (Vector2.ZERO if j == 16 else Vector2.from_angle(TAU * j / 16.0) * 3.6)
			var hq := ml.height(q.x, q.y)
			lo2 = minf(lo2, hq)
			hi2 = maxf(hi2, hq)
		var coast2 := Mainland.SW * ml.coast_u(Mainland.along(best.x, best.y)) + Mainland.ALONG * Mainland.along(best.x, best.y)
		var door := ml.inland_at(coast2.x, coast2.y)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
		var col := func(shape: Shape3D, xf: Transform3D) -> void:
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.transform = xf
			body.add_child(cs)
		var ground := func(x: float, z: float) -> float: return ml.height(x, z)
		raise(self, Vector3.ZERO, str(cape[0]), str(cape[1]), "dat_lien", Vector3(best.x, lo2, best.y),
				hi2 - lo2 + 0.2, door, ground, col)
		ml.clear_zones.append([best, 14.0])


## Lựa chọn F quanh hải đăng (world._update_foot gọi).
func foot_options(p: Vector3) -> Array:
	var out: Array = []
	for id: String in records:
		var r: Dictionary = records[id]
		var base: Vector3 = r["base"]
		if absf(p.x - base.x) > 12.0 or absf(p.z - base.z) > 12.0:
			continue
		var tw := {"base": base, "top": r["top"], "name": title(r), "a": r["a"], "b": r["b"],
			"exit_top": r["top"], "exit_base": base, "face": r["face"], "ladder": r["ladder"], "vault": true, "lighthouse": id}
		out.append([p.distance_to(base), 1.8, {"type": "tower_up", "tower": tw, "text": tr("[F] Leo thang lên phòng đèn")}])
		# Leo xuống được ở chỗ vừa đứng lên, hoặc đứng cạnh lan can lỗ thang.
		var down := {"type": "tower_down", "tower": tw, "text": tr("[F] Leo xuống")}
		out.append([p.distance_to(r["top"]), 2.2, down])
		out.append([p.distance_to(r["b"]), 2.0, down])
	return out


## Tên hiển thị: hải đăng đảo ghép theo tên đảo, hải đăng mũi đất có tên riêng.
static func title(r: Dictionary) -> String:
	var n := TranslationServer.translate(str(r["name"]))
	return str(n) if str(r["isl"]) == "dat_lien" else str(TranslationServer.translate("Hải đăng %s")) % n


func on_top(id: String) -> void:
	if not records.has(id):
		return
	Game.say(tr("%s: đứng trên phòng đèn nhìn được rất xa.") % title(records[id]))
	if int(world.call("sight_from", records[id]["pos"], world.SIGHT_LIGHT)) > 0:
		Game.save_game()


func _process(delta: float) -> void:
	if world == null:
		return
	_t += delta
	var dn: Variant = world.get("daynight")
	var night: float = float(dn.get("night")) if dn != null else 0.0
	var k := smoothstep(0.15, 0.6, night)
	_tick -= delta
	var slow := _tick <= 0.0
	if slow:
		_tick = 0.3
		_beam.set_shader_parameter("strength", k)
	for id: String in _live:
		var e: Dictionary = _live[id]
		var pivot: Node3D = e["pivot"]
		if slow:
			pivot.visible = k > 0.02
			(e["glow"] as OmniLight3D).visible = k > 0.02
			(e["mat"] as StandardMaterial3D).emission_energy_multiplier = 3.0 * k
			(e["glow"] as OmniLight3D).light_energy = 2.0 * k
		if pivot.visible:
			pivot.rotation.y = float(e["k"]) + _t * 0.55


## Dấu hải đăng trên hải đồ (minimap.gd gọi). Chỉ vẽ dấu: dải bờ đã kín chữ.
func draw_map(ci: CanvasItem, c: Vector2, origin: Vector2, scale_m: float, rad: float, _big: bool, _font: Font) -> void:
	for id: String in records:
		var r: Dictionary = records[id]
		if not Game.discovered.has(str(r["isl"])):
			continue
		var p: Vector3 = r["pos"]
		var v := (Vector2(p.x, p.z) - origin) / scale_m
		if absf(v.x) > rad - 6.0 or absf(v.y) > rad - 6.0:
			continue
		var at := c + v
		var ink := Color(0.18, 0.12, 0.08)
		var body := PackedVector2Array([at + Vector2(-3.5, 6), at + Vector2(-2, -4), at + Vector2(2, -4), at + Vector2(3.5, 6)])
		ci.draw_colored_polygon(body, Color(0.93, 0.90, 0.82))
		ci.draw_rect(Rect2(at + Vector2(-3, -0.5), Vector2(6, 2.6)), Color(0.75, 0.18, 0.12))
		body.append(body[0])
		ci.draw_polyline(body, ink, 1.0)
		ci.draw_circle(at + Vector2(0, -5.5), 2.2, Color(1.0, 0.82, 0.3))
		for s: float in [-1.0, 1.0]:
			ci.draw_line(at + Vector2(s * 3.5, -5.5), at + Vector2(s * 8.0, -7.0), Color(1.0, 0.82, 0.3, 0.9), 1.2)
