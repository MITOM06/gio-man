class_name ShipRig
extends RefCounted
## Cột, xà, buồm, dây của tàu (tách khỏi ship_builder.gd ở AL1). Mỗi kiểu dựng buồm (spec "rig") là một bảng cột:
##   t = trạm dọc tàu, h = cao trên boong, sq = số tầng buồm vuông, lo = chân buồm vuông thấp nhất (phần của h),
##   w0 / w1 = bề ngang tầng dưới / trên (lần B), gaff = buồm hang sau cột, boom = dài sào dưới (phần của L),
##   gtop = buồm tam giác trên gaff, lateen / lug = buồm tam giác xà xiên / buồm lug, low = buồm thấp cách boong.
## ShipLayout.masts dùng chung bảng này nên chỗ leo, vật cản, chòi quan sát luôn khớp hình.

const Geo := ShipBuilder.Geo
const Ropes := ShipBuilder.Ropes
const TAR := ShipBuilder.C_TAR
const HEMP := ShipBuilder.C_HEMP
const IRON := ShipBuilder.C_IRON
const RUN := Color(0.40, 0.33, 0.23)      # dây lèo, dây kéo (thừng chưa tẩm)

## Kiểu cột buồm của tàu không ghi "rig": theo số cột (chín tàu đầu).
static func rig_of(p: Dictionary, nm: int) -> String:
	var r := str(p.get("rig", ""))
	return r if r != "" else ["sloop", "sloop", "brig", "full"][clampi(nm, 0, 3)]


static func mast_defs(p: Dictionary, nm: int) -> Array:
	var L: float = p.L
	match rig_of(p, nm):
		"sloop":
			return [{"t": 0.40, "h": L * 1.15, "sq": 1, "lo": 0.60, "gaff": true, "w0": 1.5}]
		"brig":
			return [{"t": 0.27, "h": L * 0.95, "sq": 2, "lo": 0.12}, {"t": 0.60, "h": L * 1.05, "sq": 2, "lo": 0.12, "gaff": true}]
		"schooner":
			return [{"t": 0.27, "h": L * 0.95, "sq": 1, "lo": 0.64, "w0": 1.9, "gaff": true, "boom": 0.28}, {"t": 0.60, "h": L * 1.05, "sq": 0, "lo": 0.60, "gaff": true, "gtop": true, "boom": 0.44}]
		"lugger":
			return [{"t": 0.27, "h": L * 0.86, "sq": 0, "lug": 1.5}, {"t": 0.60, "h": L * 0.94, "sq": 0, "lug": 1.7}]
		"cutter":
			return [{"t": 0.38, "h": L * 1.30, "sq": 2, "lo": 0.60, "w0": 2.3, "w1": 1.5, "gaff": true, "boom": 0.70}]
		"ketch":
			return [{"t": 0.50, "h": L * 1.02, "sq": 2, "lo": 0.15, "w0": 2.1, "w1": 1.6}, {"t": 0.72, "h": L * 0.70, "sq": 1, "lo": 0.66, "w0": 1.15, "gaff": true, "boom": 0.30}]
		"brigantine":
			return [{"t": 0.24, "h": L * 0.95, "sq": 3, "lo": 0.12}, {"t": 0.58, "h": L * 1.04, "sq": 0, "lo": 0.58, "gaff": true, "gtop": true, "boom": 0.47}]
		"snow":
			return [{"t": 0.27, "h": L * 0.98, "sq": 3, "lo": 0.12}, {"t": 0.60, "h": L * 1.06, "sq": 3, "lo": 0.13, "gaff": true, "boom": 0.34}]
		"xebec":
			return [{"t": 0.21, "h": L * 0.56, "lateen": 1.05, "sq": 0}, {"t": 0.48, "h": L * 0.68, "lateen": 1.0, "sq": 0}, {"t": 0.71, "h": L * 0.50, "lateen": 0.92, "sq": 0}]
		"fluyt":
			return [{"t": 0.19, "h": L * 0.76, "sq": 2, "lo": 0.15, "w0": 1.55, "w1": 1.15}, {"t": 0.47, "h": L * 0.92, "sq": 3, "lo": 0.13, "w0": 1.7, "w1": 1.0}, {"t": 0.77, "h": L * 0.56, "sq": 0, "lateen": 0.80}]
		"bark":
			return [{"t": 0.20, "h": L * 0.80, "sq": 3, "lo": 0.13}, {"t": 0.47, "h": L * 0.88, "sq": 3, "lo": 0.13}, {"t": 0.76, "h": L * 0.66, "sq": 0, "lo": 0.56, "gaff": true, "gtop": true}]
		"galleon":
			return [{"t": 0.19, "h": L * 0.74, "sq": 2, "lo": 0.15, "w0": 1.6, "w1": 1.05}, {"t": 0.47, "h": L * 0.90, "sq": 3, "lo": 0.12, "w0": 1.8, "w1": 0.95}, {"t": 0.752, "h": L * 0.60, "sq": 0, "lateen": 0.78}]
		"line":
			return [{"t": 0.20, "h": minf(L * 0.84, 50.0), "sq": 4, "lo": 0.10, "w1": 0.95}, {"t": 0.47, "h": minf(L * 0.94, 56.0), "sq": 4, "lo": 0.10, "w1": 1.0}, {"t": 0.75, "h": minf(L * 0.72, 43.0), "sq": 3, "lo": 0.40, "w0": 1.35, "w1": 0.8, "gaff": true}]
		"ship":
			return [{"t": 0.20, "h": minf(L * 0.82, 44.0), "sq": 3, "lo": 0.11}, {"t": 0.47, "h": minf(L * 0.92, 50.0), "sq": 4, "lo": 0.11, "w1": 0.95}, {"t": 0.75, "h": minf(L * 0.68, 37.0), "sq": 2, "lo": 0.50, "w0": 1.3, "w1": 0.9, "gaff": true}]
	return [
		{"t": 0.20, "h": minf(L * 0.80, 44.0), "sq": 3, "lo": 0.11},
		{"t": 0.47, "h": minf(L * 0.90, 50.0), "sq": 3, "lo": 0.11},
		{"t": 0.75, "h": minf(L * 0.66, 36.0), "sq": 1, "lo": 0.58, "gaff": true, "w0": 1.5},
	]


# =====================================================================
# Lưới buồm
# =====================================================================

## Lưới n x n. CUSTOM0 = độ phồng khi no gió, CUSTOM1 = chỗ dồn về khi cuốn (buồm dọc), COLOR: r = mức rung,
## g = độ sâu túi gió, b = có băng cuốn; UV = 0..1, UV2 = mét (shaders/sail.gdshader).
static func _mesh(n: int, pos: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, col: PackedColorArray, belly: PackedFloat32Array, gather: PackedFloat32Array, mat: Material) -> MeshInstance3D:
	var w := n + 1
	var idx := PackedInt32Array()
	for j in n:
		for i in n:
			var q := j * w + i
			idx.append_array([q, q + 1, q + w + 1, q, q + w + 1, q + w])
	var nrm := PackedVector3Array()
	for j in w:
		for i in w:
			var du := pos[j * w + mini(i + 1, n)] - pos[j * w + maxi(i - 1, 0)]
			var dv := pos[mini(j + 1, n) * w + i] - pos[maxi(j - 1, 0) * w + i]
			var c := dv.cross(du)
			if c.length_squared() < 1e-9:      # góc chụm của buồm tam giác
				c = (pos[mini(j + 1, n) * w + maxi(i - 1, 0)] - pos[maxi(j - 1, 0) * w + maxi(i - 1, 0)]).cross(du)
			nrm.append(c.normalized() if c.length_squared() > 1e-12 else Vector3.RIGHT)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_CUSTOM0] = belly
	arr[Mesh.ARRAY_CUSTOM1] = gather
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
		(Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	return mi


## Buồm vuông: gốc toạ độ ở xà ngang phía trên, buồm rủ xuống -Y, căng gió phồng về phía mũi (-Z):
## túi gió sâu nhất quãng 6/10 từ xà xuống, hai góc dưới bị dây lèo giữ lại, chân buồm cong vồng lên.
static func square_sail(wt: float, wb: float, h: float, mat: Material) -> MeshInstance3D:
	var n := 14
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var bel := PackedFloat32Array()
	var gat := PackedFloat32Array()
	for j in n + 1:
		var v := j / float(n)
		for i in n + 1:
			var u := i / float(n)
			var w := lerpf(wt, wb, v)
			var across := pow(sin(PI * u), 0.75)
			var down := sin(PI * (0.04 + 0.80 * pow(v, 0.85)))
			# Múi vải giữa các dây bốc buồm (buntline).
			var puff := 1.0 + 0.09 * pow(sin(PI * u * 4.0), 2.0) * v
			var depth := across * down * puff
			var belly := Vector3(0.0, 0.0, -minf(0.17 * wt, 0.34 * h) * depth)
			var roach := 0.09 * h * sin(PI * u) * v * v * v
			# Mép đứng hơi lõm vào giữa hai góc.
			var leech := 1.0 - 0.035 * sin(PI * v)
			pos.append(Vector3((u - 0.5) * w * leech, -v * h + roach, 0.0) + belly)
			uv.append(Vector2(u, v))
			uv2.append(Vector2((u - 0.5) * w, v * h))
			col.append(Color(pow(v, 0.8) * (0.35 + 0.65 * sin(PI * u)), clampf(depth, 0.0, 1.0), 1.0))
			bel.append_array([belly.x, belly.y, belly.z])
			gat.append_array([0.0, 0.0, 0.0, 0.0])
	return _mesh(n, pos, uv, uv2, col, bel, gat, mat)


## Buồm dọc: mặt song tuyến a-b (mép buộc) → d-c, phồng theo belly. Cuốn lại thì vải dồn về đoạn g0-g1.
static func patch_sail(a: Vector3, b: Vector3, c: Vector3, d: Vector3, belly: Vector3, mat: Material, g0 := Vector3.INF, g1 := Vector3.INF) -> MeshInstance3D:
	var n := 12
	if not g0.is_finite():
		g0 = a
		g1 = b
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var bel := PackedFloat32Array()
	var gat := PackedFloat32Array()
	for j in n + 1:
		var v := j / float(n)
		var q := g0.lerp(g1, v)
		for i in n + 1:
			var u := i / float(n)
			var m := pow(sin(PI * u), 0.8) * pow(sin(PI * v), 0.8)
			var off := belly * 1.9 * m
			var at := a.lerp(d, u).lerp(b.lerp(c, u), v) + off
			pos.append(at)
			uv.append(Vector2(u, 1.0 - v))
			uv2.append(Vector2(at.z - a.z, a.y - at.y))
			col.append(Color(m, clampf(m, 0.0, 1.0), 0.0))
			bel.append_array([off.x, off.y, off.z])
			gat.append_array([q.x, q.y, q.z, 1.0])
	return _mesh(n, pos, uv, uv2, col, bel, gat, mat)


## Lá cờ: gốc ở góc trên sát cột, bay về +Z.
static func flag_mesh(w: float, h: float, mat: Material, tail := 1.0) -> MeshInstance3D:
	var nu := 18
	var nv := 6
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in nv + 1:
		for i in nu + 1:
			var u := i / float(nu)
			var v := j / float(nv)
			pos.append(Vector3(0, -(0.5 + (v - 0.5) * lerpf(1.0, tail, u)) * h, u * w))
			nrm.append(Vector3.RIGHT)
			uv.append(Vector2(u, v))
	for j in nv:
		for i in nu:
			var q := j * (nu + 1) + i
			idx.append_array([q, q + 1, q + nu + 2, q, q + nu + 2, q + nu + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# =====================================================================
# Gỗ và dây
# =====================================================================

## Xà ngang: phình ở giữa, thon hai đầu, đai sắt giữ xà phụ.
static func _yard(g: Geo, c: Vector3, w: float, r: float, col: Color) -> void:
	for sx: float in [1.0, -1.0]:
		g.cyl(c, c + Vector3(w * 0.22 * sx, 0, 0), r, r * 0.95, col, 9, false, true)
		g.cyl(c + Vector3(w * 0.22 * sx, 0, 0), c + Vector3(w * 0.5 * sx, 0, 0), r * 0.95, r * 0.45, col, 8, true, true)
		g.cyl(c + Vector3(w * 0.40 * sx, 0, 0), c + Vector3((w * 0.40 + 0.06) * sx, 0, 0), r * 0.78, r * 0.78, IRON, 8, true)
	g.cyl(c + Vector3(-0.20, 0, 0), c + Vector3(0.20, 0, 0), r * 1.22, r * 1.22, IRON, 9, true)


# ---------- Xoay xà lúc áp mạn (AR1) ----------
# Xà ngang vươn quá mạn tàu cả nửa bề ngang, nên hai tàu cập sát nhau thì xà bên này đâm vào xà, cột, dây chằng bên kia.
# Tàu thật kéo dây lèo xà cho xà chếch gần dọc theo sống tàu trước khi cập. Xà vẫn nằm trong lưới "Detail", dây trong
# "Ropes": shader xoay quanh cột (tham số brace của từng tàu) nên không thêm lượt vẽ nào. Buồm vuông là nút riêng thì xoay nút.

const BRACE_MAX := 1.16          # xà quay được nhiều nhất chừng này (66 độ) thì chạm dây chằng cột
const BRACE_RATE := 0.45         # rad mỗi giây (bốn, năm người kéo dây)


## Đánh dấu các đỉnh thêm từ from trở đi là của xà trên cột đứng ở zm (đọc ở shaders/detail.gdshader).
static func mark_yard(g: Geo, from: int, zm: float) -> void:
	var k := 2.0 * roundf((zm + 50.0) * 100.0)
	for i in range(from, g.v.size()):
		g.uv2[i].x += k


## Nửa bề ngang mà xà vươn tới khi đã xoay góc a (tâm xà nằm trước cột nên xoay thì lệch sang một bên).
static func yard_reach(y: Dictionary, a: float) -> float:
	return float(y.w) * 0.5 * cos(a) + (float(y.zm) - (y.c as Vector3).z + float(y.r)) * sin(a)


## Góc xoay nhỏ nhất để mọi xà nằm gọn trong phần của tàu mình (nửa thân + nửa khe lúc áp mạn).
static func brace_angle(yards: Array, half_beam: float) -> float:
	var room := half_beam + Grapple.JOIN_GAP * 0.5 - 0.06
	var a := 0.0
	while a < BRACE_MAX and yards.any(func(y: Dictionary) -> bool: return yard_reach(y, a) > room):
		a += 0.02
	return minf(a, BRACE_MAX)


## Xoay xà, buồm, dây của tàu s tới góc a.
static func pose_yards(s: Ship, a: float) -> void:
	for nm: String in ["Detail", "Ropes"]:
		var n := s.visual.get_node_or_null(nm) as GeometryInstance3D
		if n != null:
			n.set_instance_shader_parameter("brace", a)
	for sail: Dictionary in s.built["sails"]:
		if not is_nan(float(sail["zm"])):
			var n2: Node3D = sail["node"]
			var ax := Vector3(0, 0, float(sail["zm"]))
			n2.position = ax + ((sail["at"] as Vector3) - ax).rotated(Vector3.UP, a)
			n2.rotation.y = a


## Ròng rọc gỗ.
static func block(g: Geo, at: Vector3, s: float) -> void:
	g.box(at, Vector3(0.10, 0.17, 0.13) * s, Color(0.21, 0.135, 0.08, ShipBuilder.M_WOOD))
	g.box(at, Vector3(0.112, 0.05, 0.05) * s, IRON)


static func _shrouds(cx: Dictionary, mast: Dictionary) -> void:
	var p: Dictionary = cx.p
	var g: Ropes = cx.rope
	var wood: Geo = cx.det
	var col: Dictionary = cx.col
	var sc: float = cx.sc
	var L: float = p.L
	for side: float in [1.0, -1.0]:
		var path := ShipLayout.shroud_path(p, mast, side)
		var base: Vector3 = path[0]
		var top: Vector3 = path[1]
		var n_sh := 4 if L < 29.0 else (5 if L < 45.0 else 7)
		var spread := clampf(L * 0.075, 1.5, 3.4)
		var bases: Array = []
		var tops: Array = []
		for j in n_sh:
			var f := j / float(n_sh - 1) - 0.5
			var bz := base.z + f * spread
			var tb := ShipLayout.t_of(p, bz)
			var ry: float = ShipBuilder.deck_y(p, tb) + p.bul
			var bp := Vector3((ShipBuilder.half_breadth(p, tb, ry) + 0.16) * side, ry + 0.02, bz)
			var tp := top + Vector3(0, 0, f * 0.34)
			bases.append(bp)
			tops.append(tp)
			var up := (tp - bp).normalized()
			g.seg(bp + up * 0.42, tp, 0.023 * sc, TAR)
			# Cặp mã não (deadeye) tròn căng bằng ba sợi dây, đai sắt đóng xuống mạn.
			for h: float in [0.04, 0.42]:
				var c := bp + up * h
				wood.lathe(c - Vector3(0.045 * side, 0, 0), Vector3(side, 0, 0), [Vector2(0.0, 0.0), Vector2(0.07 * sc, 0.0), Vector2(0.095 * sc, 0.03), Vector2(0.095 * sc, 0.06), Vector2(0.07 * sc, 0.09), Vector2(0.0, 0.09)], Color(0.20, 0.13, 0.08, ShipBuilder.M_WOOD), 9)
			for dz: float in [-0.045, 0.0, 0.045]:
				g.seg(bp + up * 0.05 + Vector3(0.03 * side, 0, dz * sc), bp + up * 0.42 + Vector3(0.03 * side, 0, dz * sc), 0.010, RUN)
			var low_y := bp.y - 0.95
			var low := Vector3((ShipBuilder.half_breadth(p, tb, low_y) + 0.05) * side, low_y, bz)
			wood.cyl(bp + Vector3(0.02 * side, 0, 0), low, 0.020, 0.020, IRON, 5)
			wood.box(low, Vector3(0.05, 0.16, 0.07), IRON)
		# Bệ dây chằng ngoài mạn (channel): tấm gỗ dày trên các gối đỡ.
		var ch_y: float = base.y - 0.40
		var hx := ShipBuilder.half_breadth(p, ShipLayout.t_of(p, base.z), ch_y)
		wood.box(Vector3((hx + 0.20) * side, ch_y, base.z), Vector3(0.44, 0.08, spread + 0.5), col.wale)
		for k in 3:
			var bz2 := base.z + (k - 1) * spread * 0.42
			var hb := ShipBuilder.half_breadth(p, ShipLayout.t_of(p, bz2), ch_y - 0.2)
			wood.box(Vector3((hb + 0.13) * side, ch_y - 0.16, bz2), Vector3(0.34, 0.09, 0.09), col.wale, Basis(Vector3.BACK, 0.75 * side))
		# Bậc ngang (ratlines): võng nhẹ, buộc vào từng dây chằng.
		var length := base.distance_to(top)
		var steps := int(length / 0.40)
		for k in range(2, steps):
			var s := k / float(steps)
			if s > 0.965:
				break
			var a: Vector3 = (bases[0] as Vector3).lerp(tops[0], s)
			var b: Vector3 = (bases[n_sh - 1] as Vector3).lerp(tops[n_sh - 1], s)
			g.seg(a, b, 0.011 * sc, TAR)


## Một thân cột: khúc dưới to, khúc trên nối chồng (nắp cột, vành tì), đai sắt, dây quấn.
static func _mast(cx: Dictionary, d: Dictionary, zm: float, hd: float, foot_y: float, top_y: float, top: Vector3) -> void:
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var mast_r: float = cx.mast_r
	var H: float = d.h
	var low: Color = col.mast_low
	g.cyl(Vector3(0, foot_y, zm), Vector3(0, top_y + 1.1, zm), mast_r, mast_r * 0.84, low, 14, false, true)
	# Khúc trên đứng trước khúc dưới (như thật), kẹp bằng vành tì và mũ cột.
	var fz := 0.0
	var triple: bool = int(d.get("sq", 0)) >= 3
	var y2 := lerpf(top_y, top.y, 0.58)
	if triple:
		g.cyl(Vector3(0, top_y - 0.4, zm + fz), Vector3(0, y2 + 0.7, zm + fz), mast_r * 0.66, mast_r * 0.48, col.mast, 11, true, true)
		g.box(Vector3(0, y2 + 0.7, zm), Vector3(mast_r * 1.7, 0.14, mast_r * 1.9), ShipBuilder.mat_of(ShipBuilder.C_DARK.lightened(0.05), ShipBuilder.M_WOOD))
		for sx: float in [-1.0, 1.0]:
			g.box(Vector3(mast_r * 0.55 * sx, y2 - 0.05, zm), Vector3(0.09, 0.10, 1.1), col.wale)
			g.box(Vector3(0, y2 + 0.03, zm + 0.40 * sx), Vector3(mast_r * 6.0, 0.08, 0.09), col.wale)
		g.cyl(Vector3(0, y2 - 0.2, zm), top, mast_r * 0.44, mast_r * 0.26, col.mast, 10, true, true)
	else:
		g.cyl(Vector3(0, top_y - 0.4, zm), top, mast_r * 0.66, mast_r * 0.34, col.mast, 11, true, true)
	g.box(Vector3(0, top_y + 1.1, zm), Vector3(mast_r * 2.3, 0.20, mast_r * 2.7), ShipBuilder.mat_of(ShipBuilder.C_DARK.lightened(0.05), ShipBuilder.M_WOOD))
	var by := hd + 1.9
	var k := 0
	while by < top_y - 1.0:
		var r := mast_r * lerpf(1.0, 0.84, (by - foot_y) / maxf(top_y + 1.1 - foot_y, 1.0))
		if k % 2 == 0:
			g.cyl(Vector3(0, by - 0.05, zm), Vector3(0, by + 0.05, zm), r * 1.045, r * 1.045, IRON, 14)
		else:
			g.cyl(Vector3(0, by - 0.16, zm), Vector3(0, by + 0.16, zm), r * 1.035, r * 1.035, HEMP, 14)
		by += 1.45
		k += 1
	g.lathe(top, Vector3.UP, [Vector2(mast_r * 0.3, 0), Vector2(mast_r * 0.55, 0.03), Vector2(mast_r * 0.55, 0.09), Vector2(mast_r * 0.2, 0.15), Vector2(0, 0.17)], col.gilt, 9)
	# Nẹp đáy cột trên mặt boong: vành gỗ quấn bạt quét hắc ín.
	g.cyl(Vector3(0, hd - 0.02, zm), Vector3(0, hd + 0.11, zm), mast_r + 0.16, mast_r + 0.10, col.wale, 14)
	g.cyl(Vector3(0, hd + 0.11, zm), Vector3(0, hd + 0.22, zm), mast_r + 0.10, mast_r * 1.02, Color(0.13, 0.115, 0.10, ShipBuilder.M_CLOTH), 14)


## Chòi quan sát: sàn ván trên hai cặp đà, mép nẹp sắt, lan can nửa sau, dây chằng nghiêng (futtock) bám xuống cột.
static func _top_platform(cx: Dictionary, zm: float, top_y: float, top_r: float) -> void:
	var g: Geo = cx.det
	var col: Dictionary = cx.col
	var mast_r: float = cx.mast_r
	var ropes: Ropes = cx.rope
	var deck: Color = (col.deck as Color).darkened(0.12)
	g.cyl(Vector3(0, top_y - 0.09, zm), Vector3(0, top_y, zm), top_r, top_r, col.wale, 20, false)
	for i in 20:
		var a0 := TAU * i / 20.0
		var a1 := TAU * (i + 1) / 20.0
		var q0 := Vector3(cos(a0) * top_r, 0, sin(a0) * top_r)
		var q1 := Vector3(cos(a1) * top_r, 0, sin(a1) * top_r)
		for y: float in [top_y, top_y - 0.09]:
			var c := Vector3(0, y, zm)
			for q: Array in [[c, q0, q1]]:
				var nn := Vector3.UP if y == top_y else Vector3.DOWN
				g.v.append_array([c, c + q[1], c + q[2]])
				g.n.append_array([nn, nn, nn])
				g.c.append_array([deck, deck, deck])
				g.uv.append_array([Vector2(zm, 0.0), Vector2(zm + q0.z, q0.x), Vector2(zm + q1.z, q1.x)])
				g.uv2.append_array([Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5)])
	for sx: float in [1.0, -1.0]:
		g.box(Vector3(mast_r * 1.3 * sx, top_y - 0.20, zm), Vector3(0.12, 0.18, top_r * 1.8), col.wale)
		g.box(Vector3(0, top_y - 0.34, zm + top_r * 0.45 * sx), Vector3(top_r * 1.75, 0.12, 0.13), col.wale)
		for k in 3:
			var a := deg_to_rad(20.0 + k * 35.0)
			ropes.seg(Vector3(cos(a) * top_r * 0.96 * sx, top_y - 0.05, zm + sin(a) * top_r * 0.96), Vector3(mast_r * 0.9 * sx, top_y - 1.7, zm + 0.1), 0.02, TAR)
	var prev_post := Vector3.ZERO
	for k in 6:
		var ang := deg_to_rad(35.0 + k * 22.0)
		var pp := Vector3(cos(ang) * top_r * 0.93, top_y, zm + sin(ang) * top_r * 0.93)
		g.cyl(pp, pp + Vector3(0, 0.66, 0), 0.032, 0.028, col.wale, 6)
		if k > 0:
			g.cyl(prev_post + Vector3(0, 0.64, 0), pp + Vector3(0, 0.64, 0), 0.035, 0.035, col.wale, 6)
			ropes.seg(prev_post + Vector3(0, 0.34, 0), pp + Vector3(0, 0.34, 0), 0.012, TAR)
		prev_post = pp


static func _add_sail(cx: Dictionary, n: MeshInstance3D, level: int, kind: String, zm := NAN) -> void:
	var out: Dictionary = cx.out
	n.name = "Sail%d" % (out.sails as Array).size()
	(cx.root as Node3D).add_child(n)
	out.sails.append({"node": n, "level": level, "kind": kind, "f": 1.0, "zm": zm})


static func build(cx: Dictionary) -> void:
	var p: Dictionary = cx.p
	var col: Dictionary = cx.col
	var spec: Dictionary = cx.spec
	var out: Dictionary = cx.out
	var root: Node3D = cx.root
	var g: Geo = cx.det
	var L: float = p.L
	var B: float = p.B
	var sc: float = cx.sc
	var ropes: Ropes = cx.rope
	var rig := rig_of(p, int(spec["masts"]))
	var mat := ShipBuilder._sail_mat(col.sail, col.get("sail2", col.sail), float(col.get("sail_n", 0.0)), float(col.age))
	var defs := mast_defs(p, int(spec["masts"]))
	var masts: Array = cx.masts
	var mast_r: float = cx.mast_r
	var tops: Array = []
	var plats: Array = []
	var yard_r := 0.13 * sc
	var run := 0.014 * sc
	var stay := 0.026 * sc
	var rail_aft := Vector3(0.0, ShipBuilder.deck_y(p, 0.98) + p.bul, ShipBuilder.z_at(p, 0.98, 0.0))

	for mi_idx in defs.size():
		var d: Dictionary = defs[mi_idx]
		var lay: Dictionary = masts[mi_idx]
		var t: float = d.t
		var H: float = d.h
		var hd := ShipBuilder.deck_y(p, t)
		var zm: float = (t - 0.5) * L
		var top := Vector3(0.0, hd + H, zm)
		var top_y: float = lay.top_y
		tops.append(top)
		plats.append(Vector3(0.0, top_y, zm))
		out.obstacles_deck.append({"x": 0.0, "z": zm, "r": mast_r + 0.25})
		var foot_y: float = hd - 1.0
		for lv in range(1, int(p.n) + 1):
			var lr := ShipLayout.level_range(p, lv)
			if zm > lr.x and zm < lr.y:
				foot_y = ShipLayout.level_y(p, lv)
				out.obstacles_hold.append({"level": lv, "x": 0.0, "z": zm, "r": mast_r + 0.1})
		_mast(cx, d, zm, hd, foot_y, top_y, top)
		_top_platform(cx, zm, top_y, float(lay.top_r))
		# Dây chằng cột trên: từ mép chòi lên đầu cột
		for sx: float in [1.0, -1.0]:
			for dz: float in [0.1, 0.45, 0.8]:
				ropes.seg(Vector3(float(lay.top_r) * 0.95 * sx, top_y, zm + dz * float(lay.top_r)), Vector3(0, hd + H * 0.80, zm), 0.017 * sc, TAR)

		# Buồm vuông + xà ngang
		var nsq: int = d.get("sq", 0)
		var lo: float = d.get("lo", 0.6)
		var gaff: bool = d.get("gaff", false)
		var prev_top := lo * H
		var prev_w := 0.0
		var w0: float = d.get("w0", 2.0)
		var w1: float = d.get("w1", 1.25)
		for i in nsq:
			var f := (i + 1) / float(nsq)
			var top_h: float = lerpf(lo, 0.95, f if nsq < 4 else pow(f, 0.82)) * H
			var wt: float = B * lerpf(w0, w1, i / float(maxi(nsq - 1, 1)))
			var wb: float = wt * 1.12 if i == 0 else prev_w * 0.96
			var foot: float = prev_top + (0.0 if i == 0 else 0.35)
			var yz := zm - mast_r - 0.15
			var sail := square_sail(wt * 0.92, wb * 0.92, top_h - foot, mat)
			sail.position = Vector3(0.0, hd + top_h - yard_r, yz - 0.05)
			_add_sail(cx, sail, 1 if nsq > 1 and i == 1 else 2, "square", zm)
			var yc := Vector3(0, hd + top_h, yz)
			var from_v := g.v.size()
			out.yards.append({"c": yc, "w": wt, "r": yard_r * (1.0 - 0.13 * i), "zm": zm})
			_yard(g, yc, wt, yard_r * (1.0 - 0.13 * i), col.yard)
			for sx: float in [1.0, -1.0]:
				# Dây đặt chân võng dưới xà, có nút treo; ròng rọc hai đầu xà.
				var prev_f := yc + Vector3(wt * 0.47 * sx, 0, 0.12)
				for k in range(1, 7):
					var u := k / 6.0
					var nxt := yc + Vector3(wt * 0.47 * sx * (1.0 - u), -0.34 * sc * sin(PI * (u * 3.0 - floorf(u * 3.0 - 0.001))) - 0.12, 0.12)
					ropes.spar_seg(prev_f, nxt, run, TAR, zm, true, true)
					if k % 2 == 0 and k < 6:
						ropes.spar_seg(nxt, yc + Vector3(wt * 0.47 * sx * (1.0 - u), 0, 0.05), run * 0.8, TAR, zm, true, true)
					prev_f = nxt
				var tip := yc + Vector3(wt * 0.5 * sx, 0, 0)
				block(g, yc + Vector3(wt * 0.49 * sx, -0.20 * sc, 0), sc)
				block(g, yc + Vector3(wt * 0.12 * sx, -0.20 * sc, 0.02), sc * 0.8)
				# Dây treo xà, dây xoay xà (brace), dây kéo góc buồm.
				ropes.spar_seg(tip, Vector3(0, minf(hd + top_h + H * 0.10, top.y), zm), run, RUN, zm)
				if mi_idx + 1 < defs.size():
					var nd: Dictionary = defs[mi_idx + 1]
					ropes.spar_seg(tip, Vector3(0, ShipBuilder.deck_y(p, nd.t) + float(nd.h) * lerpf(0.30, 0.70, f), (float(nd.t) - 0.5) * L), run, RUN, zm)
				else:
					ropes.spar_seg(tip, rail_aft + Vector3(ShipBuilder.half_breadth(p, 0.97, rail_aft.y) * 0.8 * sx, 0, -0.5), run, RUN, zm)
				var clew := Vector3(wb * 0.46 * sx, hd + foot, yz - 0.1)
				if i == 0:
					var tz := clampf((clew.z + 2.5) / L + 0.5, 0.05, 0.97)
					ropes.spar_seg(clew, ShipBuilder._hp(p, tz, ShipBuilder.deck_y(p, tz) + p.bul, sx), run * 1.3, RUN, zm)
				else:
					ropes.spar_seg(clew, Vector3(prev_w * 0.47 * sx, hd + prev_top, yz), run, RUN, zm, true, true)
				if bool(spec.get("fireship", false)) and i == 0:
					# Móc sắt đầu xà: quơ vào dây buồm đối thủ.
					ropes.spar_seg(tip, tip + Vector3(0, -0.5, 0), 0.02, IRON, zm, true, true)
					for hk in 3:
						var ha := TAU * hk / 3.0
						var hd2 := Vector3(cos(ha), 0, sin(ha))
						ShipBuilder._curve(g, [tip + Vector3(0, -0.5, 0), tip + Vector3(0, -0.85, 0) + hd2 * 0.08, tip + Vector3(0, -0.86, 0) + hd2 * 0.26, tip + Vector3(0, -0.62, 0) + hd2 * 0.34], 0.026, 0.012, IRON, 5, 2)
			mark_yard(g, from_v, zm)
			prev_top = top_h
			prev_w = wt

		if gaff:
			var boom: float = minf(L * float(d.get("boom", 0.42)), (L * 0.5 - zm) + L * (0.05 if rig != "cutter" else 0.09))
			var y0: float = maxf(hd + 2.2, ShipBuilder.deck_y(p, ShipLayout.t_of(p, zm + boom)) + 2.45)
			var y1: float = maxf(hd + lo * H - 0.6, y0 + 2.5)
			var gl: float = boom * 0.7
			var za: float = zm + mast_r
			var pa := Vector3(0.0, y0, za)
			var pb := Vector3(0.0, y1, za)
			var pc := Vector3(0.0, y1 + gl * (0.42 if rig != "cutter" else 0.62), za + gl)
			var pd := Vector3(0.0, y0 + 0.5, za + boom)
			_add_sail(cx, patch_sail(pa + Vector3(0, 0.15, 0.05), pb + Vector3(0, -0.1, 0.05), pc + Vector3(0, -0.12, -0.1), pd + Vector3(0, 0.15, -0.15), Vector3(B * 0.08, 0, 0), mat,
				pa + Vector3(0, 0.3, 0.12), pb + Vector3(0, -0.2, 0.12)), 1, "fa")
			g.cyl(pa, pd, 0.14 * sc, 0.09 * sc, col.yard, 9, true, true)
			g.cyl(pb, pc, 0.12 * sc, 0.07 * sc, col.yard, 9, true, true)
			for q: Vector3 in [pa, pb]:
				# Hàm sào ôm cột.
				g.cyl(q + Vector3(0, -0.07, -mast_r), q + Vector3(0, 0.07, -mast_r), mast_r * 1.18, mast_r * 1.18, IRON if q == pa else col.wale, 12)
			# Vòng gỗ giữ mép buồm vào cột.
			var hy := y0 + 0.9
			while hy < y1 - 0.4:
				var r := mast_r * 1.12
				g.cyl(Vector3(0, hy, zm), Vector3(0, hy + 0.045, zm), r, r, (col.mast as Color).darkened(0.35), 12)
				hy += 0.95
			ropes.seg(pd, Vector3(0, top_y + 1.0, zm), run, RUN)
			ropes.seg(pc, Vector3(0, minf(y1 + gl * 0.95, top.y - 0.2), zm), run * 1.2, RUN)
			ropes.seg(pb.lerp(pc, 0.5), Vector3(0, minf(y1 + gl * 0.95, top.y - 0.2), zm), run * 1.2, RUN)
			var sheet := Vector3(0, ShipBuilder.deck_y(p, ShipLayout.t_of(p, pd.z - 0.6)) + (float(p.bul) if pd.z > L * 0.46 else 0.25), minf(pd.z - 0.6, L * 0.485))
			block(g, pd + Vector3(0, -0.22 * sc, -0.6), sc)
			for dx: float in [-0.05, 0.05]:
				ropes.seg(pd + Vector3(dx, -0.22 * sc, -0.6), sheet + Vector3(dx, 0, 0), run, RUN)
			for sx: float in [1.0, -1.0]:
				ropes.seg(pc, ShipBuilder._hp(p, 0.95, ShipBuilder.deck_y(p, 0.95) + p.bul, sx), run, RUN)
			if bool(d.get("gtop", false)):
				var ta := pb + Vector3(0, 0.45, 0.1)
				var tb := Vector3(0, top.y - 0.6, za)
				var tc := pc + Vector3(0, 0.25, -0.25)
				_add_sail(cx, patch_sail(ta, tb, tc, tc, Vector3(B * 0.05, 0, 0), mat, ta, ta.lerp(tb, 0.7)), 2, "fa")

		if d.has("lateen"):
			_lateen(cx, d, zm, hd, mat, 2 if mi_idx == 2 else 1)
		if d.has("lug"):
			_lug(cx, d, zm, hd, mat, mi_idx)

		_shrouds(cx, lay)
		# Dây chằng giữa các cột
		if mi_idx > 0:
			var pv: Vector3 = tops[mi_idx - 1]
			var pl: Vector3 = plats[mi_idx - 1]
			ropes.seg(top, Vector3(0, pl.y, pl.z), stay * 0.8, TAR)
			ropes.seg(Vector3(0, top_y, zm), Vector3(0, ShipBuilder.deck_y(p, defs[mi_idx - 1].t) + 1.2, pl.z + mast_r), stay * 1.3, TAR)
			ropes.seg(Vector3(0, hd + H * 0.93, zm), Vector3(0, pv.y - 0.5, pv.z), stay * 0.6, TAR)
		# Dây chằng lùi ra hai mạn
		for sx: float in [1.0, -1.0]:
			for q: Array in [[0.11, 0.93], [0.125, 0.80]]:
				var tb := clampf(t + float(q[0]), 0.0, 0.985)
				ropes.seg(Vector3(0, hd + H * float(q[1]), zm), ShipBuilder._hp(p, tb, ShipBuilder.deck_y(p, tb) + p.bul, sx), stay * 0.7, TAR)
		# Dây kéo chạy dọc cột xuống giá buộc.
		for k in 4:
			var a := 0.5 + k * 0.7
			var o := Vector3(cos(a) * (mast_r + 0.05), 0, sin(a) * (mast_r + 0.05))
			ropes.seg(Vector3(0, hd + 0.9, zm) + o * 1.7, Vector3(0, top_y - 0.3, zm) + o, run, RUN)

	_head_sails(cx, rig, defs, tops, plats, mat)
	if rig in ["galleon", "fluyt"]:
		_sprit_sail(cx, mat)
	if rig == "galleon":
		_bonaventure(cx, mat)
	# Dây chằng đuôi
	ropes.seg(tops[tops.size() - 1], rail_aft, stay * 0.8, TAR)

	# Cờ trên cột cao nhất
	var best: Vector3 = tops[0]
	for tp: Vector3 in tops:
		if tp.y > best.y:
			best = tp
	var fs: float = clampf(L / 26.0, 0.8, 1.5)
	g.cyl(best, best + Vector3(0, 1.7 * fs, 0), 0.04, 0.025, col.mast, 7, false, true)
	var flag := flag_mesh(2.4 * fs, 1.5 * fs, ShipBuilder._flag_mat(cx.faction))
	flag.name = "Flag"
	flag.position = best + Vector3(0, 1.65 * fs, 0.04)
	root.add_child(flag)
	out["mast_top"] = best
	out["mast_tops"] = tops
	out["tops"] = plats


## Buồm tam giác xà xiên: một xà dài chếch qua đầu cột, mũi xà chúc xuống gần boong, đuôi xà vút lên.
static func _lateen(cx: Dictionary, d: Dictionary, zm: float, hd: float, mat: Material, level: int) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var ropes: Ropes = cx.rope
	var sc: float = cx.sc
	var H: float = d.h
	var k: float = d.lateen
	var x: float = float(cx.mast_r) + 0.16
	var ang := deg_to_rad(52.0)
	var sling := Vector3(x, hd + H * 0.86, zm)
	var dir := Vector3(0, sin(ang), cos(ang))
	# Mũi xà: thấp nhất vẫn cao quá đầu người.
	var fore_len := (H * 0.86 - 2.6) / sin(ang) * minf(k, 1.0)
	var aft_len := fore_len * 0.80 * k
	var a := sling - dir * fore_len
	var c := sling + dir * aft_len
	# Xà ghép hai cây chồng nhau, quấn thừng ở chỗ nối.
	g.cyl(a, sling + dir * aft_len * 0.25, 0.07 * sc, 0.14 * sc, cx.col.yard, 9, true, true)
	g.cyl(sling - dir * fore_len * 0.22 + Vector3(0.05, 0.1, 0) * sc, c, 0.14 * sc, 0.05 * sc, cx.col.yard, 9, true, true)
	for e: float in [-0.18, -0.04, 0.10, 0.22]:
		var q := sling + dir * (e * fore_len)
		g.cyl(q - dir * 0.10, q + dir * 0.10, 0.20 * sc, 0.20 * sc, HEMP, 9, true)
	var z_clew := zm + (c.z - zm) * 1.05
	var y_clew := maxf(ShipBuilder.deck_y(p, ShipLayout.t_of(p, z_clew)), hd) + 2.5
	var clew := Vector3(x + 0.05, y_clew, z_clew)
	var o := Vector3(0.05, -0.12, 0.05)
	_add_sail(cx, patch_sail(a + o, c + o, clew, clew, Vector3(float(p.B) * 0.10, 0, 0), mat, a.lerp(c, 0.12) + o, a.lerp(c, 0.92) + o), level, "fa")
	ropes.seg(a, Vector3(x, ShipBuilder.deck_y(p, ShipLayout.t_of(p, a.z)) + p.bul, a.z - 0.4), 0.018 * sc, RUN)
	ropes.seg(clew, ShipBuilder._hp(p, clampf(ShipLayout.t_of(p, z_clew) + 0.03, 0.0, 0.98), ShipBuilder.deck_y(p, clampf(ShipLayout.t_of(p, z_clew) + 0.03, 0.0, 0.98)) + p.bul, 1.0), 0.018 * sc, RUN)
	for sx: float in [1.0, -1.0]:
		ropes.seg(c, ShipBuilder._hp(p, 0.97, ShipBuilder.deck_y(p, 0.97) + p.bul, sx), 0.013 * sc, RUN)
	ropes.seg(sling, Vector3(0, hd + H * 0.97, zm), 0.03 * sc, HEMP)
	block(g, sling + Vector3(-0.08, 0.35, 0), sc * 1.4)


## Buồm lug: tứ giác treo lệch qua cột, xà trên chếch, không sào dưới.
static func _lug(cx: Dictionary, d: Dictionary, zm: float, hd: float, mat: Material, i: int) -> void:
	var p: Dictionary = cx.p
	var g: Geo = cx.det
	var ropes: Ropes = cx.rope
	var sc: float = cx.sc
	var H: float = d.h
	var w: float = float(p.B) * float(d.lug)
	var x: float = (float(cx.mast_r) + 0.13) * (1.0 if i == 0 else -1.0)
	var y0 := hd + H * 0.66
	var a := Vector3(x, hd + 2.3, zm - w * 0.36)
	var b := Vector3(x, y0, zm - w * 0.34)
	var c := Vector3(x, y0 + w * 0.36, zm + w * 0.52)
	var clew := Vector3(x, maxf(hd, ShipBuilder.deck_y(p, ShipLayout.t_of(p, zm + w * 0.62))) + 2.5, zm + w * 0.62)
	var up := (c - b).normalized()
	g.cyl(b - up * 0.4, c + up * 0.4, 0.09 * sc, 0.06 * sc, cx.col.yard, 9, true, true)
	_add_sail(cx, patch_sail(a, b + Vector3(0, -0.1, 0), c + Vector3(0, -0.1, 0), clew, Vector3(float(p.B) * 0.10 * signf(x), 0, 0), mat, b.lerp(c, 0.05) + Vector3(0, -0.2, 0), b.lerp(c, 0.95) + Vector3(0, -0.2, 0)), 1, "fa")
	# Buồm lug nhỏ phía trên.
	var ya := hd + H * 0.90
	var b2 := Vector3(x, ya, zm - w * 0.16)
	var c2 := Vector3(x, ya + w * 0.16, zm + w * 0.26)
	g.cyl(b2, c2, 0.06 * sc, 0.045 * sc, cx.col.yard, 8, true, true)
	_add_sail(cx, patch_sail(b + Vector3(0, 0.25, 0.1), b2, c2, c + Vector3(0, 0.25, -0.2), Vector3(float(p.B) * 0.06 * signf(x), 0, 0), mat, b2 + Vector3(0, -0.15, 0), c2 + Vector3(0, -0.15, 0)), 2, "fa")
	for q: Vector3 in [b.lerp(c, 0.4), b2.lerp(c2, 0.4)]:
		ropes.seg(q, Vector3(0, minf(q.y + 1.2, hd + H - 0.1), zm), 0.022 * sc, HEMP)
	ropes.seg(a, ShipBuilder._hp(p, ShipLayout.t_of(p, a.z), ShipBuilder.deck_y(p, ShipLayout.t_of(p, a.z)) + p.bul, signf(x)), 0.016 * sc, RUN)
	var ts := clampf(ShipLayout.t_of(p, clew.z) + 0.02, 0.0, 0.98)
	ropes.seg(clew, ShipBuilder._hp(p, ts, ShipBuilder.deck_y(p, ts) + p.bul, signf(x)), 0.016 * sc, RUN)


## Dây chằng mũi + buồm mũi (jib).
static func _head_sails(cx: Dictionary, rig: String, defs: Array, tops: Array, plats: Array, mat: Material) -> void:
	var p: Dictionary = cx.p
	var ropes: Ropes = cx.rope
	var B: float = p.B
	var sc: float = cx.sc
	var mast_r: float = cx.mast_r
	var bs_b: Vector3 = cx.bs_b
	var fore: Vector3 = tops[0]
	var fore_hd := ShipBuilder.deck_y(p, defs[0].t)
	var bsp := ShipLayout.bowsprit(p)
	var bs_cap: Vector3 = bsp.cap
	var head_pt := Vector3(0.0, fore_hd + (fore.y - fore_hd) * 0.88, fore.z - mast_r)
	ropes.seg(head_pt, bs_b, 0.022 * sc, TAR)
	ropes.seg(Vector3(0, (plats[0] as Vector3).y, fore.z - mast_r), bs_cap, 0.034 * sc, TAR)
	if rig in ["xebec", "galleon", "lugger"]:
		return
	# Buồm mũi ngoài.
	var jt := bs_b.lerp(head_pt, 0.06)
	var jh := bs_b.lerp(head_pt, 0.86)
	var jz := lerpf(bs_b.z, fore.z, 0.78)
	var jc := Vector3(0.0, maxf(fore_hd + 2.3, ShipLayout.floor_y(p, 0.0, jz) + 3.0), jz)
	_add_sail(cx, patch_sail(jt, jh, jc, jc, Vector3(B * 0.06, 0, 0), mat, jt, jt.lerp(jh, 0.22)), 1, "fa")
	ropes.seg(jc, ShipBuilder._hp(p, 0.3, ShipBuilder.deck_y(p, 0.3) + p.bul, 1.0), 0.016 * sc, RUN)
	if defs.size() >= 3 or rig in ["cutter", "brigantine", "schooner", "snow"]:
		var j2t := (bsp.out as Vector3).lerp(bs_cap, 0.7) + Vector3(0.0, float(bsp.r), 0.0)
		var j2h := Vector3(0.0, fore_hd + (fore.y - fore_hd) * 0.60, fore.z - mast_r)
		var j2c := Vector3(0.0, maxf(fore_hd + 2.3, ShipLayout.floor_y(p, 0.0, fore.z - 2.0) + 2.9), fore.z - 2.0)
		_add_sail(cx, patch_sail(j2t, j2h, j2c, j2c, Vector3(B * 0.05, 0, 0), mat, j2t, j2t.lerp(j2h, 0.2)), 2, "fa")
		ropes.seg(j2t, j2h, 0.022 * sc, TAR)


## Buồm vuông treo dưới xà mũi (spritsail) của galleon, fluyt.
static func _sprit_sail(cx: Dictionary, mat: Material) -> void:
	var p: Dictionary = cx.p
	var bsp := ShipLayout.bowsprit(p)
	var at: Vector3 = Vector3(0, bsp.rest, bsp.front).lerp(bsp.cap, 0.72)
	var w: float = float(p.B) * 0.95
	var h := clampf(at.y - 2.2, 1.6, 4.2)
	at.y -= float(bsp.r) + 0.16
	_yard(cx.det, at, w, 0.09 * float(cx.sc), cx.col.yard)
	var s := square_sail(w * 0.92, w * 0.86, h, mat)
	s.position = at + Vector3(0, -0.1, -0.05)
	_add_sail(cx, s, 2, "square")
	for sx: float in [1.0, -1.0]:
		(cx.rope as Ropes).seg(at + Vector3(w * 0.48 * sx, 0, 0), bsp.cap, 0.014, RUN)
		(cx.rope as Ropes).seg(at + Vector3(w * 0.42 * sx, -h, 0), ShipBuilder._hp(p, 0.05, ShipBuilder.deck_y(p, 0.05) + p.bul, sx), 0.014, RUN)


## Cột thứ tư của galleon (bonaventure) sát đuôi: thấp, một buồm tam giác, không chòi, không thang dây.
static func _bonaventure(cx: Dictionary, mat: Material) -> void:
	var p: Dictionary = cx.p
	var t := 0.935
	var hd := ShipBuilder.deck_y(p, t)
	var zm := ShipLayout.z_of(p, t)
	var H: float = float(p.L) * 0.30
	var r: float = float(cx.mast_r) * 0.62
	var g: Geo = cx.det
	g.cyl(Vector3(0, hd - 0.3, zm), Vector3(0, hd + H, zm), r, r * 0.5, cx.col.mast, 11, true, true)
	g.cyl(Vector3(0, hd - 0.02, zm), Vector3(0, hd + 0.14, zm), r + 0.13, r + 0.07, cx.col.wale, 12)
	_lateen(cx, {"h": H, "lateen": 0.72}, zm, hd, mat, 2)
	cx.out.obstacles_deck.append({"x": 0.0, "z": zm, "r": r + 0.25})
	ShipBuilder._foot(cx, "cot_lai", 0, Vector3(-r, hd, zm - r), Vector3(r, hd + 3.0, zm + r))
	for sx: float in [1.0, -1.0]:
		for dz: float in [0.5, 1.2]:
			var tb := clampf(ShipLayout.t_of(p, zm + dz), 0.0, 0.99)
			(cx.rope as Ropes).seg(Vector3(0, hd + H * 0.9, zm), ShipBuilder._hp(p, tb, ShipBuilder.deck_y(p, tb) + p.bul, sx), 0.022, TAR)
