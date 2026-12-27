class_name TempleBuild
extends RefCounted
## Dựng hình khối Đền Thuyền Đá cho scripts/temple.gd (ROADMAP AF1). Mọi thứ theo toạ độ cục bộ của đền:
## gốc = giữa cổng, y = 0 là mặt sân, +Z đi vào trong (về phía núi), +X sang phải.
##   z 0        cổng đá ba cửa, tường bao 72 x 132 m (tường đông sập một mảng ở z 40..46, tường tây ở z 96..101)
##   z 2..55    sân ngoài: lối giữa, nhà bia, hàng cột đổ, trại quân, chỗ đào bới
##   z 55..66   bậc lớn lên nền đá (cao 4,5 m)
##   z 66..128  nền đá: hiên trước, chính điện (gác lửng cao 9,5 m, hai gian bên), Cửa Sóng, hậu cung
##   dưới nền   cầu thang từ hậu cung xuống, hành lang bệ đá, khoang Thuyền Đá, lối kín ra mặt tây
## Khối lớn gộp vào một mesh thấy từ xa, chi tiết nhỏ vào mesh chỉ thấy gần; va chạm vào Temple.body; chướng ngại
## cho người máy (theo tầng) vào Temple.obs_grid; sàn cho người máy vào Temple.floors.
## Kiểu dáng (chốt 26/12): đền bậc đá trong rừng kiểu Trung Mỹ, tự dựng, không chép công trình có thật: khối đá vát giật
## cấp, gờ trát đỏ, mào đá đục lỗ trên nóc, trụ đá khắc có bát lửa, tượng chiến binh đá. Không mái ngói, không mái cong.

const D := Temple.DECK
const G := Temple.GAL
const VIEW := 900.0
const NEAR := 170.0
const HALL_H := 9.5            # chính điện cao (tính từ nền đá)
const CHAP_H := 5.0            # gian bên
const SANC_H := 7.0            # hậu cung
const UNDER_H := 3.9           # hầm (dưới tấm nền dày 0,6)

var T: Temple
var bt := GeoKit.Batch.new()
var sm := GeoKit.Batch.new()
var kit: OutpostKit
var lvl := [0.0]               # mặt nền hiện tại cho đồ của OutpostKit
var rng := RandomNumberGenerator.new()
var st: Material               # đá tường cũ
var blk: Material              # đá khối sáng
var pave: Material             # đá lát
var carved: Material           # đá mịn tạc tượng
var dark: Material             # nét khắc
var bronze: Material
var moss: Material
var paint: Material             # gờ trát vữa đỏ đã bạc
var basin: Array                # bát đá (bàn tế, trụ lửa): mảng mesh của TownProps.lathe


## Chuẩn bị; các bước dựng trả về để Temple chạy rải qua nhiều khung (khỏi khựng) hoặc chạy hết một lượt.
func steps_for(t: Temple) -> Array:
	T = t
	rng.seed = 90417
	st = GeoKit.mat("stone_old", Color(0.98, 0.97, 0.90), 1.7)
	carved = GeoKit.mat("plaster", Color(0.66, 0.67, 0.62))
	blk = GeoKit.mat("stone_wall", Color(0.92, 0.90, 0.84))
	pave = GeoKit.mat("stone_paving", Color(0.86, 0.86, 0.80))
	dark = GeoKit.flat("dc_carve", Color(0.13, 0.13, 0.12), 0.95)
	bronze = GeoKit.flat("dc_bronze", Color(0.42, 0.33, 0.16), 0.42, 0.75)
	moss = GeoKit.flat("dc_moss", Color(0.20, 0.31, 0.13), 0.95)
	paint = GeoKit.mat("plaster", Color(0.60, 0.30, 0.23))
	basin = TownProps.lathe("dc_basin", [Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.6, 0.12), Vector2(0.9, 0.62), Vector2(0.76, 0.62), Vector2(0.5, 0.3), Vector2(0.0, 0.26)], 12)
	var dummy := Island.new()        # OutpostKit cần một Island để gắn đèn lửa
	dummy.collision_layer = 0
	T.root.add_child(dummy)
	kit = OutpostKit.new().setup(dummy, T.root, func(_at: Vector2) -> float: return float(lvl[0]), Vector3.ZERO, 771)
	kit.solid = func(c: Vector3, size: Vector3, yaw: float) -> void:
		_col(c, size, yaw)
		_ob_box(c.x, c.z, size.x * 0.5, size.z * 0.5, yaw, c.y - size.y * 0.5, c.y + size.y * 0.5)
	return [_walls, _gate, _court, _flush, _camp, _flush, _stair, _podium, _flush, _hall, _flush, _chapels, _sanctum, _flush,
		_undercroft, _climbs, _flush, func() -> void: kit.flush("TempleKit")]


## Đẩy phần đã dựng ra mesh (mỗi cụm nhà một mesh: khuất tầm nhìn thì khỏi vẽ).
func _flush() -> void:
	if not bt.is_empty():
		bt.flush(T.root, "Temple", VIEW, true)
	if not sm.is_empty():
		sm.flush(T.root, "TempleSmall", NEAR, false)
	bt = GeoKit.Batch.new()
	sm = GeoKit.Batch.new()


# ---------- Đồ nghề ----------

func _col(c: Vector3, size: Vector3, yaw := 0.0, tilt := Basis()) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(Basis(Vector3.UP, yaw) * tilt, c)
	T.body.add_child(cs)


func _reg(ob: Array, x0: float, x1: float, z0: float, z1: float) -> void:
	for gx in range(int(floor(x0 / Temple.CELL)), int(floor(x1 / Temple.CELL)) + 1):
		for gz in range(int(floor(z0 / Temple.CELL)), int(floor(z1 / Temple.CELL)) + 1):
			var k := Vector2i(gx, gz)
			if not T.obs_grid.has(k):
				T.obs_grid[k] = []
			(T.obs_grid[k] as Array).append(ob)


## Chướng ngại hộp cho người máy đứng trong khoảng cao y0..y1 (cùng quy ước với Island._ob_push).
func _ob_box(cx: float, cz: float, hx: float, hz: float, yaw: float, y0: float, y1: float, key := "") -> void:
	if y1 - y0 < 0.5 and key == "":
		return
	var ob := [1, cx, cz, hx, hz, -yaw, y0, y1]
	if key != "":
		ob.append(key)
	var ex := absf(hx * cos(yaw)) + absf(hz * sin(yaw)) + 0.6
	var ez := absf(hx * sin(yaw)) + absf(hz * cos(yaw)) + 0.6
	_reg(ob, cx - ex, cx + ex, cz - ez, cz + ez)


func _ob_circle(cx: float, cz: float, r: float, y0: float, y1: float) -> void:
	_reg([0, cx, cz, r, 0.0, 0.0, y0, y1], cx - r - 0.6, cx + r + 0.6, cz - r - 0.6, cz + r + 0.6)


func box(m: Material, size: Vector3, pos: Vector3, yaw := 0.0, solid := true, bevel := 0.05, big := true) -> void:
	(bt if big else sm).box(m, size, Transform3D(Basis(Vector3.UP, yaw), pos), bevel)
	if solid:
		_col(pos, size, yaw)
		_ob_box(pos.x, pos.z, size.x * 0.5, size.z * 0.5, yaw, pos.y - size.y * 0.5, pos.y + size.y * 0.5)


## Tường thẳng từ a tới b (XZ), chân ở y0, cao h, dày th.
func wall(m: Material, a: Vector2, b: Vector2, y0: float, h: float, th := 1.2, ob := true) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 0.05:
		return
	var yaw := atan2(d.x, d.y)
	var c := Vector3((a.x + b.x) * 0.5, y0 + h * 0.5, (a.y + b.y) * 0.5)
	bt.box(m, Vector3(th, h, ln), Transform3D(Basis(Vector3.UP, yaw), c), 0.06)
	_col(c, Vector3(th, h, ln), yaw)
	if ob:
		_ob_box(c.x, c.z, th * 0.5, ln * 0.5, yaw, y0, y0 + h)


## Tường a -> b có một ô cửa: bắt đầu cách a t0 mét, rộng w, cao oh (tính từ y0).
func wall_open(m: Material, a: Vector2, b: Vector2, y0: float, h: float, th: float, t0: float, w: float, oh: float) -> void:
	var dir := (b - a).normalized()
	wall(m, a, a + dir * t0, y0, h, th)
	wall(m, a + dir * (t0 + w), b, y0, h, th)
	if oh < h - 0.01:
		wall(m, a + dir * t0, a + dir * (t0 + w), y0 + oh, h - oh, th, false)


## Tấm nằm ngang (sàn, trần, mái): mặt trên ở y_top, dày th.
func slab(m: Material, x0: float, x1: float, z0: float, z1: float, y_top: float, th: float, solid := true) -> void:
	var size := Vector3(x1 - x0, th, z1 - z0)
	var c := Vector3((x0 + x1) * 0.5, y_top - th * 0.5, (z0 + z1) * 0.5)
	bt.box(m, size, Transform3D(Basis(), c), 0.05)
	if solid:
		_col(c, size)


func column(m: Material, x: float, z: float, y0: float, h: float, r: float) -> void:
	bt.box(blk, Vector3(r * 2.7, 0.4, r * 2.7), Transform3D(Basis(), Vector3(x, y0 + 0.2, z)), 0.06)
	bt.cyl(m, Vector3(x, y0 + 0.4, z), Vector3(x, y0 + h - 0.4, z), r, r * 0.9, 12, false)
	bt.box(blk, Vector3(r * 2.7, 0.4, r * 2.7), Transform3D(Basis(), Vector3(x, y0 + h - 0.2, z)), 0.06)
	_col(Vector3(x, y0 + h * 0.5, z), Vector3(r * 1.8, h, r * 1.8))
	_ob_circle(x, z, r + 0.1, y0, y0 + h)


## Bậc đá đặc đi lên theo +Z từ (z0, y0) tới (z1, y1), rộng x0..x1. Va chạm là một mặt dốc; ghi sàn cho người máy.
func steps(m: Material, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, n: int) -> void:
	var run := (z1 - z0) / n
	var rise := (y1 - y0) / n
	var xc := (x0 + x1) * 0.5
	for i in n:
		var h := (i + 1) * rise
		bt.box(m, Vector3(x1 - x0, h, run + 0.02), Transform3D(Basis(), Vector3(xc, y0 + h * 0.5, z0 + (i + 0.5) * run)), 0.03)
	var dz := z1 - z0 + 0.6
	var dy := (y1 - y0) * dz / (z1 - z0)
	var ang := atan2(dy, dz)
	var tilt := Basis(Vector3.RIGHT, -ang)
	var mid := Vector3(xc, (y0 + y1) * 0.5, (z0 + z1) * 0.5) - tilt.y * 0.15
	_col(mid, Vector3(x1 - x0, 0.3, sqrt(dz * dz + dy * dy)), 0.0, tilt)
	T.floors.append([x0, x1, z0, z1, y0, y1])


func act(at: Vector3, r: float, text: String, fn: Callable, cond := Callable()) -> Dictionary:
	var a := {"at": at, "r": r, "text": text, "fn": fn}
	if cond.is_valid():
		a["cond"] = cond
	T.acts.append(a)
	return a


## Cửa đá trượt (nút riêng có va chạm riêng): Temple._set_door dời theo move rồi tắt va chạm.
func door(key: String, size: Vector3, pos: Vector3, move: Vector3, y0: float, y1: float) -> void:
	var n := Node3D.new()
	n.position = pos
	T.root.add_child(n)
	var bb := GeoKit.Batch.new()
	bb.box(blk, size, Transform3D(), 0.06)
	# Ba lớp sóng khắc trên hai mặt rộng.
	var along_x := size.x >= size.z
	var w := size.x if along_x else size.z
	for s: float in [-1.0, 1.0]:
		var face := Basis() if along_x else Basis(Vector3.UP, PI * 0.5)
		var off := (size.z if along_x else size.x) * 0.5 + 0.012
		for k in 3:
			_glyph(bb, dark, "song", face * Vector3(0, size.y * 0.22 - k * size.y * 0.2, off * s), face, w * 0.5)
	bb.flush(n, "Door", 320.0, true)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	n.add_child(sb)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	T.doors[key] = {"node": n, "shape": cs, "move": move}
	_ob_box(pos.x, pos.z, size.x * 0.5 + 0.1, size.z * 0.5 + 0.1, 0.0, y0, y1, key)


## Nét khắc trong mặt phẳng XY của bs (dày theo Z): sóng (ba hàng chữ chi), trăng (vành khuyết), gió (ba vạch móc).
func _glyph(b: GeoKit.Batch, m: Material, kind: String, c: Vector3, bs: Basis, s: float) -> void:
	var segs: Array = []
	match kind:
		"song":
			for i in 4:
				var x0 := -0.5 + i * 0.25
				segs.append([Vector2(x0, 0.0), Vector2(x0 + 0.125, 0.1)])
				segs.append([Vector2(x0 + 0.125, 0.1), Vector2(x0 + 0.25, 0.0)])
		"trang":
			for i in 7:
				var a0 := 0.9 + i * 0.6
				segs.append([Vector2(cos(a0), sin(a0)) * 0.4, Vector2(cos(a0 + 0.6), sin(a0 + 0.6)) * 0.4])
			for i in 4:
				var a1 := 1.5 + i * 0.75
				segs.append([Vector2(0.14, 0.0) + Vector2(cos(a1), sin(a1)) * 0.3, Vector2(0.14, 0.0) + Vector2(cos(a1 + 0.75), sin(a1 + 0.75)) * 0.3])
		_:
			for i in 3:
				var y := 0.28 - i * 0.26
				var ln := [0.8, 0.55, 0.7][i] as float
				segs.append([Vector2(-0.45, y), Vector2(-0.45 + ln, y)])
				segs.append([Vector2(-0.45 + ln, y), Vector2(-0.45 + ln + 0.1, y + 0.12)])
	for e: Array in segs:
		var p0: Vector2 = (e[0] as Vector2) * s
		var p1: Vector2 = (e[1] as Vector2) * s
		var mid := (p0 + p1) * 0.5
		var d := p1 - p0
		b.box(m, Vector3(d.length() + 0.03 * s, 0.07 * s, 0.03), Transform3D(bs * Basis(Vector3.BACK, atan2(d.y, d.x)), c + bs * Vector3(mid.x, mid.y, 0)), 0.0)


## Bia đá khắc chữ, mặt chữ quay theo yaw.
func stele(pos: Vector3, yaw: float, i: int) -> void:
	var bs := Basis(Vector3.UP, yaw)
	box(blk, Vector3(1.8, 0.5, 1.0), pos + Vector3(0, 0.25, 0), yaw)
	box(st, Vector3(1.3, 2.2, 0.34), pos + Vector3(0, 1.6, 0), yaw)
	bt.box(st, Vector3(0.9, 0.26, 0.34), Transform3D(bs, pos + Vector3(0, 2.82, 0)), 0.08)
	for sx: float in [-1.0, 1.0]:
		sm.box(dark, Vector3(0.05, 1.9, 0.02), Transform3D(bs, pos + bs * Vector3(sx * 0.58, 1.6, 0.176)), 0.0)
	for k in 7:
		var w := 0.9 if k % 3 != 2 else 0.55
		sm.box(dark, Vector3(w, 0.05, 0.02), Transform3D(bs, pos + bs * Vector3(-0.05 + (0.9 - w) * 0.4, 2.45 - k * 0.24, 0.176)), 0.0)
	act(pos + bs * Vector3(0, 1.0, 1.2), 2.4, "[F] Đọc bia đá", T.read_stele.bind(i))


## Đầu tượng đá đẽo khối, mặt nhìn theo +Z của bs: at là giữa đầu, w bề ngang (cổ thò xuống 0,85 w).
func stone_head(b: GeoKit.Batch, m: Material, at: Vector3, bs: Basis, w: float) -> void:
	var put := func(mat: Material, size: Vector3, off: Vector3, bevel: float) -> void:
		b.box(mat, size * w, Transform3D(bs, at + bs * (off * w)), bevel * w)
	put.call(m, Vector3(0.6, 0.45, 0.6), Vector3(0, -0.63, -0.02), 0.04)
	put.call(m, Vector3(1.0, 1.05, 0.95), Vector3.ZERO, 0.12)
	put.call(m, Vector3(0.78, 0.3, 0.2), Vector3(0, -0.38, 0.46), 0.05)       # cằm
	put.call(m, Vector3(0.9, 0.14, 0.14), Vector3(0, 0.24, 0.5), 0.03)        # gờ mày
	put.call(m, Vector3(0.2, 0.4, 0.22), Vector3(0, 0.0, 0.52), 0.04)         # mũi
	put.call(dark, Vector3(0.42, 0.06, 0.04), Vector3(0, -0.33, 0.55), 0.0)   # miệng
	for sx: float in [-1.0, 1.0]:
		put.call(dark, Vector3(0.22, 0.1, 0.04), Vector3(sx * 0.26, 0.1, 0.468), 0.0)
		put.call(m, Vector3(0.14, 0.4, 0.3), Vector3(sx * 0.55, -0.05, 0.0), 0.03)


## Tượng chiến binh đá đứng chống chày (cao ~4 m x s): mũ lông xoè, khuyên tai, tấm ngực tròn. Dựng vào batch b quanh base.
func guardian(b: GeoKit.Batch, m: Material, base: Vector3, yaw: float, s := 1.0) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var put := func(size: Vector3, off: Vector3, tilt := Basis()) -> void:
		b.box(m, size * s, Transform3D(bs * tilt, base + bs * (off * s)), 0.08 * s)
	put.call(Vector3(1.5, 0.4, 1.3), Vector3(0, 0.2, 0))
	for sx: float in [-1.0, 1.0]:
		put.call(Vector3(0.42, 1.15, 0.5), Vector3(sx * 0.3, 0.97, 0))
		put.call(Vector3(0.36, 1.0, 0.4), Vector3(sx * 0.62, 2.1, 0.08), Basis(Vector3.BACK, sx * 0.2))
		put.call(Vector3(0.5, 0.3, 0.6), Vector3(sx * 0.68, 2.72, 0))
		put.call(Vector3(0.14, 0.32, 0.32), Vector3(sx * 0.42, 3.0, 0.0))
	put.call(Vector3(1.05, 1.2, 0.62), Vector3(0, 2.1, 0))
	put.call(Vector3(1.2, 0.3, 0.7), Vector3(0, 1.62, 0))
	put.call(Vector3(0.5, 0.5, 0.1), Vector3(0, 2.32, 0.34))
	stone_head(b, m, base + bs * (Vector3(0, 3.05, 0) * s), bs, 0.56 * s)
	# Mũ: vành đá quanh trán, tấm lông xoè rộng dựng sau đầu.
	put.call(Vector3(0.8, 0.2, 0.74), Vector3(0, 3.42, 0))
	put.call(Vector3(1.5, 0.5, 0.16), Vector3(0, 3.72, -0.14))
	# Cây chày đá chống trước mặt, hai tay đặt lên cán.
	put.call(Vector3(0.14, 1.5, 0.14), Vector3(0, 1.6, 0.48))
	put.call(Vector3(0.34, 0.62, 0.24), Vector3(0, 0.71, 0.48))


## Trụ đá khắc ven lối, trên đỉnh là bát lửa đá (lit: đang cháy).
func fire_post(x: float, z: float, lit: bool) -> void:
	var b := Vector3(x, 0, z)
	bt.box(blk, Vector3(1.0, 0.3, 1.0), Transform3D(Basis(), b + Vector3(0, 0.15, 0)), 0.05)
	bt.box(st, Vector3(0.62, 1.5, 0.62), Transform3D(Basis(), b + Vector3(0, 1.05, 0)), 0.05)
	bt.box(blk, Vector3(0.86, 0.2, 0.86), Transform3D(Basis(), b + Vector3(0, 1.9, 0)), 0.04)
	for a: float in [0.0, PI * 0.5, PI, PI * 1.5]:
		var fb := Basis(Vector3.UP, a)
		_glyph(sm, dark, "song", b + fb * Vector3(0, 1.3, 0.315), fb, 0.5)
		_glyph(sm, dark, "song", b + fb * Vector3(0, 0.9, 0.315), fb, 0.5)
	TownProps.put(bt, carved, basin, Transform3D(Basis().scaled(Vector3(0.5, 0.5, 0.5)), b + Vector3(0, 2.0, 0)))
	_col(b + Vector3(0, 1.25, 0), Vector3(0.8, 2.5, 0.8))
	_ob_circle(x, z, 0.55, 0.0, 2.5)
	if lit:
		_flame(b + Vector3(0, 2.34, 0), 0.6)
		_lamp(b + Vector3(0, 2.7, 0), 1.6, 9.0)


## Đèn dầu nhỏ (không bóng đổ, mờ dần theo khoảng cách) cho chỗ kín.
func _lamp(at: Vector3, energy: float, reach: float, col := Color(1.0, 0.70, 0.40)) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 20.0
	l.position = at
	T.root.add_child(l)


## Ngọn lửa hạt (cùng kiểu với đuốc của OutpostKit, to hơn).
func _flame(at: Vector3, s := 1.0) -> void:
	var f := CPUParticles3D.new()
	f.amount = 18
	f.lifetime = 0.7
	f.mesh = Island._particle_quad("pq_fire", 0.75, true)
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.2 * s
	f.direction = Vector3.UP
	f.spread = 10.0
	f.gravity = Vector3(0, 1.8, 0)
	f.initial_velocity_min = 0.3
	f.initial_velocity_max = 0.9
	f.scale_amount_min = 0.6 * s
	f.scale_amount_max = 1.0 * s
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.85, 0.45, 0.9), Color(1.0, 0.5, 0.12, 0.85), Color(0.6, 0.12, 0.03, 0.0)])
	f.color_ramp = g
	f.position = at
	f.visibility_range_end = 120.0
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	T.root.add_child(f)


## Bậc đá vát bốn phía (chóp cụt, kiểu đền bậc): chân x0..x1, z0..z1 ở y, lên h thì mỗi phía co vào `inset`; trên mép có
## thể thêm một gờ đá thẳng cao `band` nhô ra 0,25 m (band_m: vật liệu gờ). Chỉ là hình (không ai lên tới), không va chạm.
## Trả về [x0, x1, z0, z1, y] của mặt trên để chồng bậc kế.
func talud(m: Material, x0: float, x1: float, z0: float, z1: float, y: float, h: float, inset: float, band := 0.0, band_m: Material = null) -> Array:
	var lo := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	var hi := [Vector3(x0 + inset, y + h, z0 + inset), Vector3(x1 - inset, y + h, z0 + inset), Vector3(x1 - inset, y + h, z1 - inset), Vector3(x0 + inset, y + h, z1 - inset)]
	var mid := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	# UV theo mét trên từng mặt (như hộp của GeoKit: 1 đơn vị = 2 m), hàng đá chạy ngang theo cạnh chân.
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uvs := PackedVector2Array()
	var quads: Array = []
	for i in 4:
		quads.append([lo[i], lo[(i + 1) % 4], hi[(i + 1) % 4], hi[i]])
	quads.append([hi[0], hi[1], hi[2], hi[3]])
	for q: Array in quads:
		var q0: Vector3 = q[0]
		var ua := ((q[1] as Vector3) - q0).normalized()
		var n := ua.cross((q[2] as Vector3) - q0).normalized()
		var out := (q0 + (q[2] as Vector3)) * 0.5 - mid
		var flip := n.dot(Vector3(out.x, absf(out.y) + 0.01, out.z)) < 0.0
		if flip:
			n = -n
		var va := n.cross(ua)
		# Godot: mặt trước theo chiều kim đồng hồ nhìn từ phía pháp tuyến.
		var idx := [0, 1, 2, 0, 2, 3] if flip else [0, 2, 1, 0, 3, 2]
		for k: int in idx:
			var p: Vector3 = q[k]
			vs.append(p)
			ns.append(n)
			uvs.append(Vector2(p.dot(ua), p.dot(va)) * 0.5)
	bt._add("p%d" % m.get_instance_id(), m, [vs, ns, uvs], Transform3D.IDENTITY, true)
	var top := y + h
	if band > 0.0:
		bt.box(band_m if band_m != null else blk, Vector3(x1 - x0 - inset * 2.0 + 0.5, band, z1 - z0 - inset * 2.0 + 0.5), Transform3D(Basis(), Vector3(mid.x, top + band * 0.5, mid.z)), 0.05)
		top += band
	return [x0 + inset, x1 - inset, z0 + inset, z1 - inset, top]


## Mào đá trên nóc: bức vách đục lỗ đứng dọc trục X, tâm (xc, z), chân ở y, rộng w, thân cao h, n trụ; crest: thêm hai
## nấc giật cấp trên đỉnh.
func comb(xc: float, z: float, y: float, w: float, h: float, n: int, th := 0.9, crest := true) -> void:
	bt.box(blk, Vector3(w + 0.6, 0.5, th + 0.5), Transform3D(Basis(), Vector3(xc, y + 0.25, z)), 0.05)
	for i in n:
		var x := xc - w * 0.5 + (i + 0.5) * w / n
		bt.box(st, Vector3(w / n * 0.52, h, th), Transform3D(Basis(), Vector3(x, y + 0.5 + h * 0.5, z)), 0.06)
	bt.box(st, Vector3(w, 0.4, th * 0.8), Transform3D(Basis(), Vector3(xc, y + 0.5 + h * 0.5, z)), 0.04)
	bt.box(paint, Vector3(w + 0.4, 0.5, th + 0.3), Transform3D(Basis(), Vector3(xc, y + 0.75 + h, z)), 0.05)
	if crest:
		bt.box(st, Vector3(w * 0.6, 0.6, th), Transform3D(Basis(), Vector3(xc, y + 1.3 + h, z)), 0.05)
		bt.box(st, Vector3(w * 0.28, 0.6, th), Transform3D(Basis(), Vector3(xc, y + 1.9 + h, z)), 0.05)


## Chậu lửa đồng trên chân đá (trong điện, dưới hầm).
func brazier(x: float, z: float, y0: float) -> void:
	var b := Vector3(x, y0, z)
	bt.cyl(st, b, b + Vector3(0, 0.9, 0), 0.28, 0.2, 8, false)
	TownProps.put(bt, bronze, TownProps.lathe("dc_bowl", [Vector2(0.0, 0.0), Vector2(0.2, 0.02), Vector2(0.46, 0.2), Vector2(0.52, 0.34), Vector2(0.44, 0.34), Vector2(0.0, 0.2)], 12), Transform3D(Basis(), b + Vector3(0, 0.9, 0)))
	_col(b + Vector3(0, 0.65, 0), Vector3(0.9, 1.3, 0.9))
	_ob_circle(x, z, 0.5, y0, y0 + 1.3)
	_flame(b + Vector3(0, 1.2, 0))
	_lamp(b + Vector3(0, 2.1, 0), 2.6, 15.0, Color(1.0, 0.66, 0.36))


func rock(pos: Vector3, scale: Vector3, variant: int, solid := true) -> void:
	bt.mesh(GeoKit.rock_mesh(variant), Transform3D(Basis(Vector3.UP, variant * 1.7).scaled(scale), pos), Settlement.m_rock())
	if solid:
		_col(pos, scale * 1.5)
		_ob_circle(pos.x, pos.z, maxf(scale.x, scale.z) * 0.8, pos.y - scale.y, pos.y + scale.y)


## Cây cổ thụ (mesh cây của lục địa): bản chi tiết khi gần, bản thô khi xa.
func tree(x: float, z: float, s: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, -0.15, z))
	var near := TreeMesh.for_model("tree_oak_dark")
	var far := Island._merged(Mainland.NATURE + "tree_oak_dark.glb")
	for e: Array in [[near, 0.0, 260.0], [far, 260.0, VIEW]]:
		if e[0] == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = e[0]
		mi.transform = xf
		mi.visibility_range_begin = float(e[1])
		mi.visibility_range_end = float(e[2])
		T.root.add_child(mi)
	_col(Vector3(x, 1.6, z), Vector3(0.14 * s, 3.2, 0.14 * s))
	_ob_circle(x, z, 0.09 * s, 0.0, 4.0)


## Bụi rậm nấp được (không va chạm, như bụi trên đảo).
func bush(x: float, z: float, s: float) -> void:
	var m := TreeMesh.for_model("plant_bushLarge")
	if m == null:
		m = Island._merged(Mainland.NATURE + "plant_bushLarge.glb")
	for k in 3:
		var a := TAU * k / 3.0 + x
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.transform = Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * s * (1.0 - k * 0.12)), Vector3(x + cos(a) * 0.9, -0.05, z + sin(a) * 0.9))
		mi.visibility_range_end = 220.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		T.root.add_child(mi)
	T.bushes.append([Vector2(x, z), 1.9])


## Tranh tường: nền vữa ngả màu, hình vẽ bằng nét. kind 1 = Sóng Cả, 2 = lệ bước trên sóng.
func mural(c: Vector3, yaw: float, w: float, h: float, kind: int) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var plaster := GeoKit.mat("plaster", Color(0.80, 0.70, 0.52))
	var blue := GeoKit.flat("dc_blue", Color(0.16, 0.30, 0.44), 0.9)
	var red := GeoKit.flat("dc_ochre", Color(0.52, 0.20, 0.12), 0.9)
	bt.box(plaster, Vector3(w, h, 0.08), Transform3D(bs, c), 0.02)
	bt.box(blk, Vector3(w + 0.4, 0.2, 0.16), Transform3D(bs, c + Vector3(0, h * 0.5 + 0.1, 0)), 0.03)
	bt.box(blk, Vector3(w + 0.4, 0.2, 0.16), Transform3D(bs, c - Vector3(0, h * 0.5 + 0.1, 0)), 0.03)
	var z := 0.05
	if kind == 1:
		# Con sóng cao hơn núi phía trái, đoàn người kéo thuyền lên dốc phía phải.
		for i in 5:
			_glyph(sm, blue, "song", c + bs * Vector3(-w * 0.26, h * 0.3 - i * h * 0.15, z), bs, w * 0.36 + i * 0.3)
		for i in 3:
			_glyph(sm, blue, "song", c + bs * Vector3(-w * 0.1 + i * 0.5, -h * 0.38, z), bs, w * 0.2)
		var slope := bs * Basis(Vector3.BACK, 0.22)
		sm.box(red, Vector3(w * 0.4, 0.07, 0.03), Transform3D(slope, c + bs * Vector3(w * 0.24, -h * 0.2, z)), 0.0)
		sm.box(red, Vector3(1.5, 0.34, 0.03), Transform3D(slope, c + bs * Vector3(w * 0.3, -h * 0.07, z)), 0.0)
		sm.box(red, Vector3(0.07, 0.9, 0.03), Transform3D(bs, c + bs * Vector3(w * 0.3, h * 0.1, z)), 0.0)
		for i in 5:
			sm.box(dark, Vector3(0.1, 0.42, 0.03), Transform3D(bs * Basis(Vector3.BACK, -0.25), c + bs * Vector3(w * 0.06 + i * 0.32, -h * 0.25 + i * 0.07, z)), 0.0)
	else:
		for i in 3:
			var x := -w * 0.3 + i * w * 0.2
			_glyph(sm, blue, "song", c + bs * Vector3(x, -h * 0.3, z), bs, 0.7)
			sm.box(dark, Vector3(0.12, 0.6, 0.03), Transform3D(bs, c + bs * Vector3(x, -h * 0.02, z)), 0.0)
			sm.box(dark, Vector3(0.2, 0.2, 0.03), Transform3D(bs, c + bs * Vector3(x, h * 0.2, z)), 0.0)
		_glyph(sm, red, "trang", c + bs * Vector3(w * 0.2, -h * 0.28, z), bs, 0.7)
		_glyph(sm, red, "gio", c + bs * Vector3(w * 0.38, -h * 0.28, z), bs, 0.6)
		for i in 2:
			var x2 := w * 0.2 + i * w * 0.18
			sm.box(dark, Vector3(0.12, 0.6, 0.03), Transform3D(bs * Basis(Vector3.BACK, 0.9 - i * 1.7), c + bs * Vector3(x2, -h * 0.02, z)), 0.0)
			for k in 3:
				sm.box(red, Vector3(0.4, 0.04, 0.03), Transform3D(bs * Basis(Vector3.BACK, 0.3 * (k - 1)), c + bs * Vector3(x2 + 0.1, h * 0.2 + k * 0.14, z)), 0.0)


# ---------- Tường bao, cổng ----------

func _walls() -> void:
	var W := Temple.HALF_W
	var L := Temple.DEPTH
	var h := 4.4
	wall(st, Vector2(-W, 0), Vector2(-9, 0), 0, h)
	wall(st, Vector2(9, 0), Vector2(W, 0), 0, h)
	wall(st, Vector2(W, -0.6), Vector2(W, 40.0), 0, h)
	wall(st, Vector2(W, 46.0), Vector2(W, L + 0.6), 0, h)
	wall(st, Vector2(-W, -0.6), Vector2(-W, 96.0), 0, h)
	wall(st, Vector2(-W, 101.0), Vector2(-W, L + 0.6), 0, h)
	wall(st, Vector2(-W, L), Vector2(W, L), 0, h)
	# Mũ tường.
	for e: Array in [[-W, 0, -9, 0], [9, 0, W, 0], [-W, L, W, L]]:
		bt.box(blk, Vector3(absf(float(e[2]) - float(e[0])) + 0.3, 0.25, 1.6), Transform3D(Basis(), Vector3((float(e[0]) + float(e[2])) * 0.5, h + 0.12, float(e[1]))), 0.05)
	for e2: Array in [[W, -0.6, 40.0], [W, 46.0, L + 0.6], [-W, -0.6, 96.0], [-W, 101.0, L + 0.6]]:
		bt.box(blk, Vector3(1.6, 0.25, float(e2[2]) - float(e2[1])), Transform3D(Basis(), Vector3(float(e2[0]), h + 0.12, (float(e2[1]) + float(e2[2])) * 0.5)), 0.05)
	# Trụ tường mỗi 11 m, cỏ và gạch vụn dưới chân: tường cũ chứ không phải một dải phẳng.
	for k in 11:
		var zb := 6.0 + k * 12.0
		for sb: float in [-1.0, 1.0]:
			if (sb > 0.0 and absf(zb - 43.0) < 4.5) or (sb < 0.0 and absf(zb - 98.5) < 4.5):
				continue
			box(blk, Vector3(2.0, h + 0.5 - 0.35 * (k % 3), 1.3), Vector3(sb * W, (h + 0.5 - 0.35 * (k % 3)) * 0.5, zb), 0.0, true, 0.08)
	for k in 5:
		for sb: float in [-1.0, 1.0]:
			box(blk, Vector3(1.3, h + 0.4, 2.0), Vector3(sb * (13.0 + k * 5.4), (h + 0.4) * 0.5, 0.0), 0.0, true, 0.08)
	lvl[0] = 0.0
	for k in 46:
		var sd := 1.0 if k % 2 == 0 else -1.0
		kit.tuft(Vector2(sd * rng.randf_range(30.0, 35.0), rng.randf_range(3.0, 126.0)))
		if k % 3 == 0:
			kit.tuft(Vector2(rng.randf_range(-19.0, 19.0), rng.randf_range(3.0, 53.0)))
	for k in 12:
		var sd2 := 1.0 if k % 2 == 0 else -1.0
		sm.mesh(GeoKit.rock_mesh(k), Transform3D(Basis(Vector3.UP, k).scaled(Vector3(0.24, 0.18, 0.3)), Vector3(sd2 * rng.randf_range(33.8, 35.2), 0.05, 8.0 + k * 9.5)), Settlement.m_rock())
	# Hai mảng sập: đầu tường nham nhở, đá đổ hai bên, giữa còn lối chui qua.
	for e3: Array in [[W, 40.0, 46.0], [-W, 96.0, 101.0]]:
		var x: float = e3[0]
		var z0: float = e3[1]
		var z1: float = e3[2]
		box(st, Vector3(1.2, 2.6, 0.9), Vector3(x, 1.3, z0 + 0.45), 0.0, true, 0.12)
		box(st, Vector3(1.2, 1.5, 0.8), Vector3(x, 0.75, z1 - 0.4), 0.0, true, 0.12)
		var out := signf(x)
		for i in 7:
			var side := 1.0 if i % 2 == 0 else -1.0
			var zz := (z0 - 0.6 - rng.randf() * 1.6) if side > 0.0 else (z1 + 0.6 + rng.randf() * 1.6)
			rock(Vector3(x + out * rng.randf_range(-2.6, 2.4), 0.3, zz), Vector3(0.7, 0.55, 0.6) * rng.randf_range(0.7, 1.2), i)


func _gate() -> void:
	# Bốn trụ, ba lối (giữa rộng 4,4 cao 5,2; hai bên rộng 2,2 cao 3,4), trên là khối đá vát và mào đá đục lỗ.
	for e: Array in [[-9.0, -6.0], [-3.8, -2.2], [2.2, 3.8], [6.0, 9.0]]:
		var x0: float = e[0]
		var x1: float = e[1]
		box(blk, Vector3(x1 - x0, 5.2, 3.0), Vector3((x0 + x1) * 0.5, 2.6, 0))
	for s: float in [-1.0, 1.0]:
		box(blk, Vector3(2.2, 1.8, 3.0), Vector3(s * 4.9, 4.3, 0), 0.0, true, 0.05)
	box(blk, Vector3(18.0, 1.8, 3.0), Vector3(0, 6.1, 0), 0.0, true, 0.05)
	slab(st, -10.2, 10.2, -2.5, 2.5, 7.4, 0.4)
	var g1 := talud(st, -10.2, 10.2, -2.5, 2.5, 7.4, 1.3, 0.45, 0.4, paint)
	comb(0.0, 0.0, float(g1[4]), 11.0, 1.2, 5, 0.8, false)
	for s2: float in [-1.0, 1.0]:
		_glyph(bt, dark, "song", Vector3(0, 6.1, 1.52 * s2), Basis(), 3.0)
		_glyph(bt, dark, "song", Vector3(0, 5.75, 1.52 * s2), Basis(), 3.0)
	lvl[0] = 0.0
	kit.torch(Vector2(-4.6, 3.2), 2.3)
	kit.torch(Vector2(4.6, 3.2), 2.3)


# ---------- Sân ngoài ----------

func _court() -> void:
	slab(pave, -20.0, 20.0, 1.6, 55.0, 0.07, 0.14, false)
	for i in 4:
		for s: float in [-1.0, 1.0]:
			fire_post(s * 7.5, 10.0 + i * 12.0, i % 2 == 1)
	# Bàn tế tròn giữa sân: hai bậc đá tròn trên bệ vuông, mặt trên lõm, quanh thân khắc sóng.
	box(blk, Vector3(2.6, 0.4, 2.6), Vector3(0, 0.2, 27.0))
	bt.cyl(st, Vector3(0, 0.4, 27.0), Vector3(0, 0.95, 27.0), 1.15, 1.1, 14)
	bt.cyl(carved, Vector3(0, 0.95, 27.0), Vector3(0, 1.25, 27.0), 0.82, 0.86, 14)
	sm.cyl(dark, Vector3(0, 1.25, 27.0), Vector3(0, 1.262, 27.0), 0.5, 0.5, 12)
	for i in 6:
		var fa := Basis(Vector3.UP, TAU * i / 6.0)
		_glyph(sm, dark, "song", Vector3(0, 0.62, 27.0) + fa * Vector3(0, 0, 1.135), fa, 0.8)
	_col(Vector3(0, 1.05, 27.0), Vector3(1.7, 1.3, 1.7))
	_ob_circle(0.0, 27.0, 1.5, 0.0, 1.7)
	# Nhà bia phía tây: bốn trụ vuông, nóc đá vát, bia thứ nhất.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			box(st, Vector3(0.8, 3.6, 0.8), Vector3(-21.0 + sx * 2.4, 1.8, 15.0 + sz * 2.4), 0.0, true, 0.07)
	slab(st, -24.2, -17.8, 11.8, 18.2, 4.0, 0.4)
	var c1 := talud(st, -24.2, -17.8, 11.8, 18.2, 4.0, 0.8, 0.3, 0.3, paint)
	var c2 := talud(st, float(c1[0]) + 0.9, float(c1[1]) - 0.9, float(c1[2]) + 0.9, float(c1[3]) - 0.9, float(c1[4]), 0.7, 0.25)
	bt.box(blk, Vector3(1.8, 0.4, 1.8), Transform3D(Basis(), Vector3(-21.0, float(c2[4]) + 0.2, 15.0)), 0.06)
	stele(Vector3(-21.0, 0, 15.0), PI * 0.5, 1)
	# Hàng cột đổ phía đông: cột gãy, đĩa đá khắc sóng (nắp giếng tế) lăn tựa nghiêng dưới đất.
	for e: Array in [[18.6, 21.6, 3.4], [23.4, 21.6, 1.3], [18.6, 26.4, 0.8], [23.4, 26.4, 2.5]]:
		var hh: float = e[2]
		bt.cyl(st, Vector3(float(e[0]), 0, float(e[1])), Vector3(float(e[0]), hh, float(e[1])), 0.36, 0.33, 10)
		_col(Vector3(float(e[0]), hh * 0.5, float(e[1])), Vector3(0.66, hh, 0.66))
		_ob_circle(float(e[0]), float(e[1]), 0.45, 0.0, hh)
	bt.cyl(st, Vector3(19.6, 0.33, 28.6), Vector3(22.6, 0.33, 29.4), 0.33, 0.36, 10)
	_col(Vector3(21.1, 0.33, 29.0), Vector3(0.7, 0.66, 3.1), atan2(3.0, 0.8))
	_ob_box(21.1, 29.0, 0.4, 1.6, atan2(3.0, 0.8), 0.0, 0.9)
	var dax := Vector3(cos(0.45), sin(0.45), 0.0)
	var dc := Vector3(21.3, 0.82, 24.0)
	bt.cyl(carved, dc - dax * 0.15, dc + dax * 0.15, 0.8, 0.8, 16)
	var dbs := Basis(Vector3.BACK, 0.45) * Basis(Vector3.UP, PI * 0.5)
	for k2 in 3:
		_glyph(sm, dark, "song", dc + dax * 0.165 + dbs * Vector3(0, 0.3 - k2 * 0.3, 0), dbs, 0.9)
	_col(Vector3(21.0, 0.7, 24.0), Vector3(1.6, 1.4, 1.5))
	_ob_circle(21.0, 24.0, 0.95, 0.0, 1.5)
	# Hai tượng chiến binh đá canh chân bậc lớn.
	for s2: float in [-1.0, 1.0]:
		guardian(bt, carved, Vector3(s2 * 10.5, 0, 51.0), PI, 1.15)
		_col(Vector3(s2 * 10.5, 2.0, 51.0), Vector3(1.8, 4.0, 1.6))
		_ob_circle(s2 * 10.5, 51.0, 1.1, 0.0, 4.0)
	# Cây cổ thụ và bụi rậm dọc chân tường (chỗ nấp cho người đi lén).
	for e2: Array in [[-28.0, 26.0, 8.5], [29.5, 8.0, 7.5], [-29.0, 6.0, 7.0], [30.0, 58.0, 8.0], [-31.0, 70.0, 7.5], [-31.5, 118.0, 8.0], [31.0, 112.0, 7.0]]:
		tree(float(e2[0]), float(e2[1]), float(e2[2]))
	for e3: Array in [[31.5, 16.0], [32.0, 30.0], [31.5, 37.0], [31.0, 49.5], [24.5, 53.0], [-32.0, 12.0], [-31.0, 52.0], [14.0, 4.5], [-15.0, 4.5],
			[32.0, 64.0], [32.5, 76.0], [32.0, 86.0], [-32.0, 80.0], [-32.5, 92.0], [-32.0, 106.0], [32.0, 100.0]]:
		bush(float(e3[0]), float(e3[1]), rng.randf_range(3.2, 4.2))


## Trại của toán quân vào trước (nửa tây sân) và chỗ chúng đào bới (nửa đông).
func _camp() -> void:
	lvl[0] = 0.0
	var k := kit
	k.tent(Vector2(-24.0, 35.0), Vector2(1, 0), 2)
	k.tent(Vector2(-24.0, 41.5), Vector2(1, 0), 0)
	k.tent(Vector2(-17.0, 48.0), Vector2(0.2, -1), 1)
	k.campfire(Vector2(-12.0, 38.0))
	k.log_seat(Vector2(-12.0, 40.4), 0.0)
	k.log_seat(Vector2(-12.0, 35.6), 0.0)
	k.musket_rack(Vector2(-17.0, 31.5), Vector2(0, 1))
	k.stack(Vector2(-8.0, 45.5), 0.5)
	k.barrel(Vector2(-9.5, 32.5))
	k.kegs(Vector2(-26.5, 47.5), 3)
	k.sacks(Vector2(-20.5, 45.0))
	k.flag(Vector2(-9.0, 50.0), "navy" if T.foe() == "navy" else "pirate", 7.5, 0.4)
	# Chỗ đào: phiến lát bị cạy xếp chồng, đống đất, xe chở đất, một tượng chiến binh bị giật đổ.
	var dirt := GeoKit.rock_mat("dc_dirt", Color(0.36, 0.28, 0.20))
	for i in 4:
		box(pave, Vector3(1.4, 0.16, 1.0), Vector3(9.5, 0.16 + i * 0.17, 41.5), 0.12 * i, false, 0.03)
	_col(Vector3(9.5, 0.4, 41.5), Vector3(1.5, 0.8, 1.1))
	_ob_circle(9.5, 41.5, 0.9, 0.0, 0.9)
	for e: Array in [[14.5, 35.0, 1.5], [17.5, 39.5, 1.2], [12.5, 45.5, 1.0]]:
		var r: float = e[2]
		TownProps.put(bt, dirt, TownProps.lathe("dc_mound", [Vector2(1.0, 0.0), Vector2(0.8, 0.32), Vector2(0.45, 0.6), Vector2(0.0, 0.7)], 10), Transform3D(Basis().scaled(Vector3(r, r, r)), Vector3(float(e[0]), -0.05, float(e[1]))))
		_col(Vector3(float(e[0]), 0.3 * r, float(e[1])), Vector3(1.5 * r, 0.7 * r, 1.5 * r))
		_ob_circle(float(e[0]), float(e[1]), 0.85 * r, 0.0, 0.9)
	k.cart(Vector2(8.5, 47.0), 0.9)
	for i in 3:
		sm.cyl(OutpostKit.m_timber(), Vector3(15.2 + i * 0.25, 0.0, 41.6), Vector3(15.4 + i * 0.2, 1.3, 40.9), 0.025, 0.025, 5)
		sm.box(Settlement.m_iron(), Vector3(0.24, 0.3, 0.03), Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(15.2 + i * 0.25, 0.1, 41.66)), 0.0)
	var fallen := GeoKit.Batch.new()
	guardian(fallen, carved, Vector3.ZERO, 0.0, 1.0)
	var fm := MeshInstance3D.new()
	fm.mesh = fallen.commit()
	fm.transform = Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(19.5, 0.62, 46.5))
	fm.visibility_range_end = VIEW
	T.root.add_child(fm)
	_col(Vector3(20.45, 0.6, 48.2), Vector3(1.7, 1.2, 4.2), 0.5)
	_ob_box(20.45, 48.2, 0.85, 2.1, 0.5, 0.0, 1.3)
	var cache := act(Vector3(13.6, 0.6, 43.6), 2.2, "[F] Lục đống đồ đào được", func() -> void:
		T.take_loot("dc:l3", 220, "Bọn đào bới gom được ít đồ đồng vụn và mấy thỏi bạc: +%s vàng."), func() -> bool: return not T.has("dc:l3"))
	cache["at"] = Vector3(13.6, 0.6, 43.6)
	if not T.has("dc:l3"):
		k.sacks(Vector2(13.6, 44.4))


# ---------- Bậc lớn, nền đá ----------

func _stair() -> void:
	steps(blk, -7.0, 7.0, 55.0, 66.0, 0.0, D, 18)
	for s: float in [-1.0, 1.0]:
		for e: Array in [[55.0, 58.7, 1.9], [58.7, 62.3, 3.4], [62.3, 66.0, 4.9]]:
			var z0: float = e[0]
			var z1: float = e[1]
			var h: float = e[2]
			box(st, Vector3(1.2, h, z1 - z0), Vector3(s * 7.6, h * 0.5, (z0 + z1) * 0.5), 0.0, true, 0.08)


func _podium() -> void:
	var h := UNDER_H
	wall(blk, Vector2(-28, 66.5), Vector2(-7, 66.5), 0, h, 1.0)
	wall(blk, Vector2(7, 66.5), Vector2(28, 66.5), 0, h, 1.0)
	wall(blk, Vector2(27.5, 66), Vector2(27.5, 128), 0, h, 1.0)
	wall(blk, Vector2(-28, 127.5), Vector2(28, 127.5), 0, h, 1.0)
	wall_open(blk, Vector2(-27.5, 66), Vector2(-27.5, 128), 0, h, 1.0, 18.4, 1.6, 2.4)
	# Tấm nền dày 0,6 (chừa ô cầu thang xuống hầm trong hậu cung).
	slab(pave, -28, 28, 66, 108.75, D, 0.6)
	slab(pave, -28, 28, 120, 128, D, 0.6)
	slab(pave, -28, 5, 108.75, 120, D, 0.6)
	slab(pave, 9, 28, 108.75, 120, D, 0.6)
	T.floors.append([-28.0, 28.0, 66.0, 108.75, D, D])
	T.floors.append([-28.0, 28.0, 120.0, 128.0, D, D])
	T.floors.append([-28.0, 5.0, 108.75, 120.0, D, D])
	T.floors.append([9.0, 28.0, 108.75, 120.0, D, D])
	# Lan can mép nền.
	var rail := func(a: Vector2, b: Vector2) -> void:
		wall(st, a, b, D, 1.0, 0.4)
		var d := b - a
		bt.box(blk, Vector3(0.6, 0.14, d.length()), Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3((a.x + b.x) * 0.5, D + 1.07, (a.y + b.y) * 0.5)), 0.03)
	rail.call(Vector2(-28, 66.2), Vector2(-7.2, 66.2))
	rail.call(Vector2(7.2, 66.2), Vector2(28, 66.2))
	for s: float in [-1.0, 1.0]:
		rail.call(Vector2(s * 27.8, 66.0), Vector2(s * 27.8, 83.0))
		rail.call(Vector2(s * 27.8, 101.0), Vector2(s * 27.8, 128.0))
	rail.call(Vector2(-28, 127.8), Vector2(28, 127.8))
	# Hiên trước: hai bát đá trên bệ, đuốc.
	lvl[0] = D
	kit.torch(Vector2(-6.0, 70.0), 2.2)
	kit.torch(Vector2(6.0, 70.0), 2.2)
	for s2: float in [-1.0, 1.0]:
		box(blk, Vector3(1.6, 0.5, 1.6), Vector3(s2 * 12.0, D + 0.25, 72.0))
		TownProps.put(bt, carved, basin, Transform3D(Basis(), Vector3(s2 * 12.0, D + 0.5, 72.0)))
		_col(Vector3(s2 * 12.0, D + 1.0, 72.0), Vector3(1.2, 1.0, 1.2))
		_ob_circle(s2 * 12.0, 72.0, 1.0, D, D + 1.5)


# ---------- Chính điện ----------

func _hall() -> void:
	var y := D
	var H := HALL_H
	wall_open(st, Vector2(-17.2, 78.6), Vector2(17.2, 78.6), y, H, 1.2, 15.0, 4.4, 5.0)
	wall_open(st, Vector2(-17.2, 105.6), Vector2(17.2, 105.6), y, H, 1.2, 15.2, 4.0, 4.6)
	wall_open(st, Vector2(-16.6, 78.0), Vector2(-16.6, 106.2), y, H, 1.2, 12.8, 2.4, 3.2)
	# Vách đông: cửa sang gian Gió ở dưới, ô cửa sổ ngang tầm gác ở trên (lối vào của người leo dây leo).
	wall(st, Vector2(16.6, 78.0), Vector2(16.6, 90.5), y, H)
	wall(st, Vector2(16.6, 93.5), Vector2(16.6, 106.2), y, H)
	wall(st, Vector2(16.6, 90.5), Vector2(16.6, 90.8), y, 3.2, 1.2, false)
	wall(st, Vector2(16.6, 93.2), Vector2(16.6, 93.5), y, 3.2, 1.2, false)
	wall(st, Vector2(16.6, 90.5), Vector2(16.6, 93.5), y + 3.2, G - D - 3.2, 1.2, false)
	wall(st, Vector2(16.6, 90.5), Vector2(16.6, 93.5), G + 2.6, D + H - G - 2.6, 1.2, false)
	_ob_box(16.6, 90.65, 0.6, 0.15, 0.0, y, y + 3.2)
	_ob_box(16.6, 93.35, 0.6, 0.15, 0.0, y, y + 3.2)
	# Trần, hai bậc đá vát gờ đỏ và mào đá trên nóc.
	slab(st, -17.9, 17.9, 77.3, 106.9, y + H + 0.6, 0.7)
	var r1 := talud(st, -17.9, 17.9, 77.3, 106.9, y + H + 0.6, 2.2, 0.8, 0.5, paint)
	var r2 := talud(st, float(r1[0]) + 2.4, float(r1[1]) - 2.4, float(r1[2]) + 2.4, float(r1[3]) - 2.4, float(r1[4]), 2.0, 0.7, 0.45, blk)
	comb(0.0, 92.1, float(r2[4]), 13.0, 2.6, 5)
	# Trụ áp tường và gờ đá quanh thân điện, khỏi là một mảng phẳng.
	for zp: float in [79.2, 84.6, 99.4, 104.9]:
		for sp: float in [-1.0, 1.0]:
			box(blk, Vector3(0.5, H, 1.1), Vector3(sp * 17.35, y + H * 0.5, zp), 0.0, true, 0.06)
	for xp: float in [-16.0, -10.5, -5.0, 5.0, 10.5, 16.0]:
		box(blk, Vector3(1.1, H, 0.5), Vector3(xp, y + H * 0.5, 77.85), 0.0, true, 0.06)
	bt.box(blk, Vector3(35.0, 0.45, 0.4), Transform3D(Basis(), Vector3(0, y + 6.2, 77.85)), 0.05)
	bt.box(blk, Vector3(6.0, 0.6, 0.5), Transform3D(Basis(), Vector3(0, y + 5.35, 77.8)), 0.06)
	for g3 in 3:
		_glyph(bt, dark, "song", Vector3((g3 - 1) * 8.0, y + 7.6, 77.985), Basis(Vector3.UP, PI), 4.0)
	for sx: float in [-1.0, 1.0]:
		for z: float in [83.5, 89.5, 95.5, 101.0]:
			column(st, sx * 8.0, z, y, H, 0.75)
	# Cánh cửa gỗ của điện bị phá, nằm trên hiên.
	box(Settlement.m_dark(), Vector3(2.1, 0.14, 4.8), Vector3(-5.2, y + 0.07, 75.2), 0.35, false, 0.03)
	bt.box(Settlement.m_dark(), Vector3(2.1, 4.8, 0.14), Transform3D(Basis(Vector3.UP, 0.0) * Basis(Vector3.RIGHT, 0.16), Vector3(3.4, y + 2.35, 77.5)), 0.03)
	_col(Vector3(3.4, y + 2.35, 77.6), Vector3(2.1, 4.8, 0.5))
	_ob_box(3.4, 77.6, 1.05, 0.3, 0.0, y, y + 4.8)
	# Gác lửng ba mặt (tây, sau, đông), lan can phía trong; mặt tây chừa chỗ dựng thang gỗ.
	slab(blk, -16.0, -13.0, 79.2, 105.0, G, 0.4)
	slab(blk, 13.0, 16.0, 79.2, 105.0, G, 0.4)
	slab(blk, -13.0, 13.0, 102.0, 105.0, G, 0.4)
	var grail := func(a: Vector2, b: Vector2) -> void:
		var d := b - a
		var c := Vector3((a.x + b.x) * 0.5, G + 0.5, (a.y + b.y) * 0.5)
		bt.box(st, Vector3(0.3, 1.0, d.length()), Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), c), 0.04)
		_col(c, Vector3(0.3, 1.0, d.length()), atan2(d.x, d.y))
	grail.call(Vector2(-12.85, 79.2), Vector2(-12.85, 94.9))
	grail.call(Vector2(-12.85, 97.1), Vector2(-12.85, 102.0))
	grail.call(Vector2(12.85, 79.2), Vector2(12.85, 102.0))
	grail.call(Vector2(-12.85, 101.85), Vector2(12.85, 101.85))
	for z2: float in [81.0, 87.0, 93.0, 99.0]:
		for sx2: float in [-1.0, 1.0]:
			bt.box(st, Vector3(1.6, 0.5, 0.5), Transform3D(Basis(Vector3.BACK, sx2 * -0.5), Vector3(sx2 * 15.2, G - 0.75, z2)), 0.05)
	# Bệ thờ giữa điện, bàn bản đồ và thùng thuốc súng của bọn đào bới trước Cửa Sóng.
	box(blk, Vector3(4.4, 1.0, 2.0), Vector3(0, y + 0.5, 94.0))
	box(st, Vector3(3.2, 0.5, 1.2), Vector3(0, y + 1.25, 94.3))
	TownProps.put(bt, carved, basin, Transform3D(Basis().scaled(Vector3(0.6, 0.6, 0.6)), Vector3(0, y + 1.0, 93.4)))
	lvl[0] = y
	kit.table(Vector3(-4.6, y, 99.6), Basis(Vector3.UP, 0.3), 2.2, 1.1)
	_col(Vector3(-4.6, y + 0.42, 99.6), Vector3(2.2, 0.84, 1.1), 0.3)
	_ob_box(-4.6, 99.6, 1.1, 0.55, 0.3, y, y + 0.9)
	kit.kegs(Vector2(4.6, 103.4), 3)
	kit.stack(Vector2(-10.6, 81.6), 0.2)
	kit.sacks(Vector2(10.4, 81.4))
	# Vết khói thuốc nổ quanh cửa: nổ mà cửa không suy suyển.
	var soot := GeoKit.flat("dc_soot", Color(0.05, 0.05, 0.05), 1.0)
	for e: Array in [[-2.9, 1.2, 1.6], [2.8, 0.8, 1.3], [-2.6, 3.4, 1.0], [0.4, 5.0, 1.8]]:
		sm.box(soot, Vector3(float(e[2]), float(e[2]) * 0.8, 0.03), Transform3D(Basis(), Vector3(float(e[0]), y + float(e[1]), 104.97)), 0.0)
	brazier(-11.0, 88.0, y)
	brazier(11.0, 88.0, y)
	brazier(-5.2, 103.6, y)
	brazier(11.2, 100.2, y)
	mural(Vector3(-15.95, y + 2.9, 84.5), PI * 0.5, 7.0, 3.4, 1)
	act(Vector3(-14.6, y + 1.0, 84.5), 2.6, "[F] Xem bích hoạ", T.view_mural.bind(1))
	# Cửa Sóng và chỗ xem then.
	door("wave", Vector3(4.0, 4.6, 0.7), Vector3(0, y + 2.3, 105.6), Vector3(0, -4.75, 0), y - 0.5, y + 4.6)
	for s: float in [-1.0, 1.0]:
		bt.box(bronze, Vector3(0.5, 0.36, 0.5), Transform3D(Basis(), Vector3(s * 2.5, y + 2.4, 104.86)), 0.05)
	act(Vector3(0, y + 1.0, 103.9), 2.4, "[F] Xem Cửa Sóng", T.inspect_door, func() -> bool: return not T.has("dc:cua"))
	# Cần đá trên gác sau (then trên).
	var lv := Node3D.new()
	lv.position = Vector3(-6.0, G + 0.55, 104.3)
	T.root.add_child(lv)
	var lb := GeoKit.Batch.new()
	lb.box(st, Vector3(0.22, 1.9, 0.22), Transform3D(Basis(), Vector3(0, 0.8, 0)), 0.04)
	lb.box(bronze, Vector3(0.5, 0.3, 0.3), Transform3D(Basis(), Vector3(0, 1.75, 0)), 0.05)
	lb.flush(lv, "Lever", 200.0, true)
	lv.rotation.x = 0.95 if T.has("dc:don_bay") else -0.45
	T.parts["lever"] = lv
	box(blk, Vector3(1.2, 0.55, 0.9), Vector3(-6.0, G + 0.27, 104.4))
	act(Vector3(-6.0, G + 1.0, 103.3), 2.2, "[F] Kéo cần đá", T.pull_lever, func() -> bool: return not T.has("dc:don_bay"))
	# Bộ xương người đi trước và trang nhật ký trên gác tây.
	var bone := OutpostKit.m_bone()
	var sk := Vector3(-14.8, G, 84.0)
	sm.mesh(GeoKit.rock_mesh(2), Transform3D(Basis().scaled(Vector3(0.11, 0.12, 0.13)), sk + Vector3(0, 0.12, -0.75)), bone)
	for i in 5:
		sm.box(bone, Vector3(0.36 - i * 0.03, 0.03, 0.04), Transform3D(Basis(), sk + Vector3(0, 0.08, -0.5 + i * 0.1)), 0.0)
	sm.cyl(bone, sk + Vector3(0, 0.06, -0.6), sk + Vector3(0, 0.06, 0.1), 0.025, 0.025, 5)
	for sx3: float in [-1.0, 1.0]:
		sm.cyl(bone, sk + Vector3(sx3 * 0.12, 0.05, 0.1), sk + Vector3(sx3 * 0.22, 0.05, 0.95), 0.03, 0.025, 5)
		sm.cyl(bone, sk + Vector3(sx3 * 0.2, 0.05, -0.5), sk + Vector3(sx3 * 0.5, 0.05, 0.0), 0.022, 0.02, 5)
	sm.box(GeoKit.flat("dc_paper", Color(0.80, 0.74, 0.58), 0.9), Vector3(0.3, 0.03, 0.4), Transform3D(Basis(Vector3.UP, 0.4), sk + Vector3(0.55, 0.03, -0.2)), 0.0)
	act(sk + Vector3(0.4, 0.4, 0.0), 2.0, "[F] Đọc trang nhật ký bên bộ xương", T.read_note.bind(2))
	# Thang gỗ bọn đào bới dựng lên gác tây.
	var bam := OutpostKit.m_timber()
	var foot := Vector3(-11.3, y, 96.0)
	var top := Vector3(-12.75, G + 0.5, 96.0)
	for sz: float in [-0.3, 0.3]:
		bt.cyl(bam, foot + Vector3(0, 0, sz), top + Vector3(0, 0, sz), 0.055, 0.05, 6)
	for i2 in 13:
		var p := foot.lerp(top, (i2 + 0.6) / 13.5)
		sm.cyl(bam, p + Vector3(0, 0, -0.34), p + Vector3(0, 0, 0.34), 0.025, 0.025, 5)
	var lad_a := foot + Vector3(0.25, 0, 0)
	var lad_b := Vector3(-12.45, G, 96.0)
	var over := Vector3(-13.9, G, 96.0)
	act(foot + Vector3(0.7, 0.9, 0), 1.7, "[F] Leo thang gỗ lên gác", T.climb_ladder.bind(lad_a, lad_b, over, true))
	act(over + Vector3(0, 0.9, 0), 1.5, "[F] Leo thang gỗ xuống", T.climb_ladder.bind(lad_a, lad_b, over, false))


# ---------- Hai gian bên ----------

func _chapels() -> void:
	var y := D
	for s: float in [-1.0, 1.0]:
		wall(st, Vector2(s * 27.4, 83.0), Vector2(s * 27.4, 101.0), y, CHAP_H)
		wall(st, Vector2(s * 28.0, 83.5), Vector2(s * 17.2, 83.5), y, CHAP_H, 1.0)
		wall(st, Vector2(s * 28.0, 100.5), Vector2(s * 17.2, 100.5), y, CHAP_H, 1.0)
		slab(st, minf(s * 28.0, s * 17.2), maxf(s * 28.0, s * 17.2), 83.0, 101.0, y + CHAP_H + 0.6, 0.7)
		# Tường chắn mái thấp ở hai đầu (mặt ngoài để trống cho người leo đu lên).
		for z: float in [83.2, 100.8]:
			box(st, Vector3(10.8, 0.5, 0.4), Vector3(s * 22.6, y + CHAP_H + 0.85, z), 0.0, true, 0.04)
		brazier(s * 25.4, 85.4, y)
	# Gian Trăng (tây): bia thứ hai, đĩa trăng trên vách, rương nhỏ, chỗ ngủ của lính.
	stele(Vector3(-25.2, y, 92.0), PI * 0.5, 2)
	_glyph(bt, dark, "trang", Vector3(-22.4, y + 3.0, 99.96), Basis(Vector3.UP, PI), 2.6)
	lvl[0] = y
	for i in 3:
		kit.bedroll(Vector3(-20.0 - i * 1.7, y, 86.2), Basis(Vector3.UP, 0.1 * i), i)
	kit.stack(Vector2(-19.4, 98.2), 0.4)
	var ch := Island.chest_node()
	ch.position = Vector3(-24.4, y, 98.3)
	ch.rotation.y = PI
	T.root.add_child(ch)
	T.parts["dc:l1"] = ch
	if T.has("dc:l1"):
		ChestAct.set_angle(ch, ChestAct.OPEN)
	_col(Vector3(-24.4, y + 0.45, 98.3), Vector3(1.2, 0.9, 0.9))
	_ob_circle(-24.4, 98.3, 0.8, y, y + 1.0)
	act(Vector3(-24.4, y + 0.6, 97.2), 2.0, "[F] Mở rương nhỏ", func() -> void:
		T.take_loot("dc:l1", 420, "Rương đồ tế của gian Trăng, bọn đào bới chưa kịp cạy: +%s vàng."), func() -> bool: return not T.has("dc:l1"))["chest"] = ch
	# Gian Gió (đông): tượng chiến binh đá trên rãnh trượt, phiến đá lõm (then dưới), vạch gió trên vách.
	_glyph(bt, dark, "gio", Vector3(22.4, y + 3.0, 99.96), Basis(Vector3.UP, PI), 2.6)
	sm.box(dark, Vector3(0.5, 0.02, 11.0), Transform3D(Basis(), Vector3(22.0, y + 0.012, 91.5)), 0.0)
	var plate := Node3D.new()
	plate.position = Vector3(22.0, y + (0.0 if T.has("dc:be_da") else 0.07), 96.0)
	T.root.add_child(plate)
	var pb := GeoKit.Batch.new()
	pb.box(blk, Vector3(2.2, 0.14, 2.2), Transform3D(Basis(), Vector3(0, -0.02, 0)), 0.03)
	_glyph(pb, dark, "gio", Vector3(0, 0.055, 0), Basis(Vector3.RIGHT, -PI * 0.5), 1.4)
	pb.flush(plate, "Plate", 120.0, false)
	T.parts["plate"] = plate
	var sn := Node3D.new()
	var z0 := Temple.statue_z(3 if T.has("dc:be_da") else 0)
	sn.position = Vector3(22.0, y, z0)
	T.root.add_child(sn)
	var sb := GeoKit.Batch.new()
	guardian(sb, carved, Vector3.ZERO, PI, 0.8)
	sb.flush(sn, "Statue", 300.0, true)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	sn.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.3, 3.0, 1.2)
	cs.shape = bs
	cs.position = Vector3(0, 1.5, 0)
	body.add_child(cs)
	T.parts["statue"] = sn
	T.parts["statue_act"] = act(Vector3(22.0, y + 1.0, z0 - 1.3), 1.9, "[F] Đẩy tượng chiến binh đá", T.push_statue, func() -> bool: return not T.has("dc:be_da") and not T._busy)
	T._place_statue(z0)


# ---------- Hậu cung ----------

func _sanctum() -> void:
	var y := D
	wall(st, Vector2(-10.5, 106.2), Vector2(-10.5, 125.0), y, SANC_H, 1.0)
	wall(st, Vector2(10.5, 106.2), Vector2(10.5, 125.0), y, SANC_H, 1.0)
	wall(st, Vector2(-11.0, 124.5), Vector2(11.0, 124.5), y, SANC_H, 1.0)
	slab(st, -11.4, 11.4, 106.2, 125.4, y + SANC_H + 0.6, 0.7)
	# Tháp bậc trên hậu cung: năm bậc đá vát gờ đỏ / trắng, trên cùng một gian thờ nhỏ đội mào đá: đỉnh cao nhất của đền.
	var tier := [-11.4, 11.4, 106.2, 125.4, y + SANC_H + 0.6]
	for i in 5:
		var grow := 0.0 if i == 0 else 0.9
		tier = talud(st, float(tier[0]) + grow, float(tier[1]) - grow, float(tier[2]) + grow, float(tier[3]) - grow, float(tier[4]), 2.4, 0.6, 0.4, paint if i % 2 == 0 else blk)
	var ty: float = tier[4]
	var tz := (106.2 + 125.4) * 0.5
	bt.box(st, Vector3(6.0, 3.0, 4.4), Transform3D(Basis(), Vector3(0, ty + 1.5, tz)), 0.08)
	bt.box(dark, Vector3(1.4, 2.1, 0.08), Transform3D(Basis(), Vector3(0, ty + 1.05, tz - 2.2)), 0.0)
	bt.box(paint, Vector3(6.6, 0.45, 5.0), Transform3D(Basis(), Vector3(0, ty + 3.22, tz)), 0.05)
	comb(0.0, tz, ty + 3.45, 5.0, 1.6, 3, 0.8)
	# Lan can quanh ô cầu thang (xuống từ đầu bắc).
	for e: Array in [[4.8, 108.5, 4.8, 120.0], [4.6, 108.5, 9.4, 108.5], [9.2, 108.5, 9.2, 120.0]]:
		wall(st, Vector2(float(e[0]), float(e[1])), Vector2(float(e[2]), float(e[3])), y, 1.0, 0.4)
	# Tượng Vua Thạch Hải ngồi trên ngai, lưng tựa vách sau.
	var kb := Vector3(-1.0, y, 121.6)
	box(blk, Vector3(5.0, 0.8, 3.6), kb + Vector3(0, 0.4, 0))
	box(st, Vector3(3.2, 4.6, 0.8), kb + Vector3(0, 3.1, 1.3))
	bt.box(carved, Vector3(2.2, 1.2, 1.9), Transform3D(Basis(), kb + Vector3(0, 1.4, -0.1)), 0.1)
	bt.box(carved, Vector3(1.9, 2.0, 1.1), Transform3D(Basis(), kb + Vector3(0, 2.9, 0.45)), 0.12)
	stone_head(bt, carved, kb + Vector3(0, 4.55, 0.4), Basis(Vector3.UP, PI), 1.0)
	bt.box(carved, Vector3(0.9, 0.9, 0.14), Transform3D(Basis(), kb + Vector3(0, 3.15, -0.14)), 0.05)
	# Mũ miện đồng: vành quanh trán, ba lá dựng phía trước (lá giữa cao nhất).
	bt.box(bronze, Vector3(1.14, 0.26, 1.08), Transform3D(Basis(), kb + Vector3(0, 5.02, 0.4)), 0.04)
	for cx: float in [-0.36, 0.0, 0.36]:
		var ch := 0.72 if cx == 0.0 else 0.5
		bt.box(bronze, Vector3(0.28, ch, 0.12), Transform3D(Basis(), kb + Vector3(cx, 5.12 + ch * 0.5, -0.06)), 0.04)
	for sx: float in [-1.0, 1.0]:
		bt.box(carved, Vector3(0.6, 0.55, 1.7), Transform3D(Basis(), kb + Vector3(sx * 1.3, 2.25, -0.2)), 0.08)
		bt.box(carved, Vector3(0.62, 1.3, 0.7), Transform3D(Basis(), kb + Vector3(sx * 0.62, 1.05, -1.2)), 0.08)
	_col(kb + Vector3(0, 2.6, 0.2), Vector3(3.2, 3.6, 2.6))
	# Hai bát đồng dâng lửa ở hai góc trước bệ và một quầng sáng ấm hắt lên tượng (không va chạm: nằm trên bệ).
	for sx: float in [-1.0, 1.0]:
		var bowl := kb + Vector3(sx * 2.05, 0.8, -1.35)
		bt.cyl(bronze, bowl, bowl + Vector3(0, 0.22, 0), 0.16, 0.3, 8)
		_flame(bowl + Vector3(0, 0.36, 0), 0.6)
	_lamp(kb + Vector3(0, 3.4, -2.6), 2.0, 11.0, Color(1.0, 0.68, 0.38))
	stele(Vector3(-7.2, y, 114.0), PI * 0.5, 3)
	mural(Vector3(6.9, y + 2.8, 123.95), PI, 5.4, 3.0, 2)
	act(Vector3(6.9, y + 1.0, 122.4), 2.4, "[F] Xem bích hoạ", T.view_mural.bind(2))
	brazier(-7.6, 108.2, y)
	brazier(2.6, 108.2, y)
	# Cầu thang xuống hầm: từ đầu bắc ô (z 120) đi xuống về phía nam.
	steps(blk, 5.0, 9.0, 108.75, 120.0, 0.0, D, 18)


# ---------- Hầm: hành lang bệ đá, khoang Thuyền Đá, lối kín ----------

func _undercroft() -> void:
	var h := UNDER_H
	# Vách hai bên cầu thang và hành lang.
	wall(st, Vector2(4.7, 97.4), Vector2(4.7, 121.0), 0, h, 0.6)
	wall(st, Vector2(9.3, 97.4), Vector2(9.3, 121.0), 0, h, 0.6)
	slab(pave, 5.0, 9.0, 98.0, 108.75, 0.05, 0.1, false)
	# Mười lăm phiến bệ đá: mỗi hàng một phiến khắc sóng (an toàn), hai phiến kia khắc trăng và gió.
	var tiles: Array = []
	for row in Temple.TILE_SAFE.size():
		var safe := int(Temple.TILE_SAFE[row])
		var others := ["trang", "gio"] if row % 2 == 0 else ["gio", "trang"]
		var oi := 0
		for col in 3:
			var n := Node3D.new()
			n.position = Vector3(Temple.TILE_X0 + (col + 0.5) * Temple.TILE_W, 0.0, Temple.TILE_Z0 + (row + 0.5) * Temple.TILE_D)
			T.root.add_child(n)
			var tb := GeoKit.Batch.new()
			tb.box(blk, Vector3(Temple.TILE_W - 0.08, 0.16, Temple.TILE_D - 0.08), Transform3D(Basis(), Vector3(0, 0.04, 0)), 0.03)
			var kind := "song"
			if col != safe:
				kind = others[oi]
				oi += 1
			_glyph(tb, dark, kind, Vector3(0, 0.125, 0), Basis(Vector3.RIGHT, -PI * 0.5), 0.95)
			tb.flush(n, "Tile", 60.0, false)
			tiles.append([n, row, col])
	T.parts["tiles"] = tiles
	_lamp(Vector3(7.0, 3.0, 103.0), 1.0, 9.0, Color(0.75, 0.85, 1.0))
	# Lỗ bắn tên đồng hai bên vách.
	for i in 5:
		for s: float in [-1.0, 1.0]:
			sm.box(dark, Vector3(0.04, 0.12, 0.12), Transform3D(Basis(), Vector3(7.0 + s * 1.98, 1.3, Temple.TILE_Z0 + (i + 0.5) * Temple.TILE_D)), 0.0)
	# Khoang Thuyền Đá.
	wall_open(st, Vector2(-12.6, 97.7), Vector2(12.6, 97.7), 0, h, 0.6, 18.4, 2.4, 2.7)
	wall(st, Vector2(-12.6, 81.7), Vector2(12.6, 81.7), 0, h, 0.6)
	wall(st, Vector2(12.3, 81.4), Vector2(12.3, 98.0), 0, h, 0.6)
	wall_open(st, Vector2(-12.3, 81.4), Vector2(-12.3, 98.0), 0, h, 0.6, 2.8, 2.0, 2.6)
	slab(pave, -12.0, 12.0, 82.0, 97.4, 0.05, 0.1, false)
	for sx: float in [-1.0, 1.0]:
		for z: float in [84.6, 94.8]:
			column(st, sx * 8.6, z, 0.0, h, 0.5)
	brazier(-9.6, 95.4, 0.0)
	brazier(10.4, 83.6, 0.0)
	_ship()
	# Vòng đồng sau đuôi thuyền (vách tây), mở vách kín.
	var ring := Node3D.new()
	ring.position = Vector3(-11.9, 1.5 - (0.25 if T.has("dc:loi_sau") else 0.0), 89.6)
	T.root.add_child(ring)
	var rb := GeoKit.Batch.new()
	for i in 8:
		var a := TAU * i / 8.0
		rb.cyl(bronze, Vector3(0, cos(a) * 0.2, sin(a) * 0.2), Vector3(0, cos(a + TAU / 8.0) * 0.2, sin(a + TAU / 8.0) * 0.2), 0.03, 0.03, 5)
	rb.box(bronze, Vector3(0.12, 0.2, 0.2), Transform3D(Basis(), Vector3(-0.05, 0.26, 0)), 0.02)
	rb.flush(ring, "Ring", 60.0, false)
	T.parts["ring"] = ring
	act(Vector3(-11.2, 1.2, 89.6), 2.0, "[F] Kéo vòng đồng trên vách", T.pull_ring, func() -> bool: return not T.has("dc:loi_sau"))
	# Lối kín: vách trượt, hành lang hẹp sang tây, cửa hậu ở mặt tây nền đá.
	door("secret", Vector3(0.5, 2.6, 2.0), Vector3(-12.3, 1.3, 85.2), Vector3(0, -2.7, 0), 0.0, 2.6)
	wall(st, Vector2(-27.0, 86.7), Vector2(-12.6, 86.7), 0, h, 0.6)
	wall(st, Vector2(-27.0, 83.7), Vector2(-12.6, 83.7), 0, h, 0.6)
	slab(pave, -27.0, -12.6, 84.0, 86.4, 0.05, 0.1, false)
	door("postern", Vector3(0.6, 2.4, 1.6), Vector3(-27.5, 1.2, 85.2), Vector3(0, -2.5, 0), 0.0, 2.4)
	_lamp(Vector3(-20.0, 2.6, 85.2), 0.7, 7.0, Color(0.75, 0.85, 1.0))


## Thuyền Đá: thân đá nguyên khối mũi quay về đông, cột buồm cụt, cầu ván đá lên boong, rương giữa boong.
func _ship() -> void:
	var c := Vector3(0, 0, 89.7)
	box(st, Vector3(7.4, 1.3, 3.0), c + Vector3(0, 0.65, 0), 0.0, true, 0.12)
	for s: float in [-1.0, 1.0]:
		# Mũi và đuôi vát nhọn, cong lên.
		for k in 2:
			var side := 1.0 if k == 0 else -1.0
			bt.box(st, Vector3(2.6, 1.3, 1.1), Transform3D(Basis(Vector3.UP, s * side * 0.5), c + Vector3(s * 4.7, 0.65, side * 0.62)), 0.1)
		bt.box(st, Vector3(1.0, 1.5, 0.5), Transform3D(Basis(Vector3.BACK, -s * 0.5), c + Vector3(s * 6.0, 1.5, 0)), 0.1)
		_col(c + Vector3(s * 4.9, 0.9, 0), Vector3(2.6, 1.8, 2.2))
		_ob_circle(s * 4.9, 89.7, 1.5, 0.0, 2.0)
		# Mạn thuyền thấp.
		bt.box(st, Vector3(7.4, 0.3, 0.24), Transform3D(Basis(), c + Vector3(0, 1.45, s * 1.38)), 0.05)
		for i in 3:
			_glyph(sm, dark, "song", c + Vector3(-2.4 + i * 2.4, 0.55, s * 1.515), Basis() if s > 0.0 else Basis(Vector3.UP, PI), 1.6)
	_col(c + Vector3(0, 1.45, -1.38), Vector3(7.4, 0.3, 0.24))
	for sx: float in [-1.0, 1.0]:
		_col(c + Vector3(sx * 2.25, 1.45, 1.38), Vector3(2.9, 0.3, 0.24))
	bt.cyl(st, c + Vector3(1.6, 1.3, 0), c + Vector3(1.6, 2.9, 0), 0.22, 0.18, 8)
	_col(c + Vector3(1.6, 2.1, 0), Vector3(0.4, 1.6, 0.4))
	# Cầu ván đá từ nền lên boong ở mạn bắc.
	var lo := c + Vector3(0, 0.0, 4.5)
	var hi := c + Vector3(0, 1.3, 1.5)
	var rxf := GeoKit.beam_xf(lo, hi)
	bt.box(st, Vector3(1.5, 0.2, lo.distance_to(hi)), Transform3D(rxf.basis, (lo + hi) * 0.5 - rxf.basis.y * 0.1), 0.04)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.5, 0.2, lo.distance_to(hi) + 0.3)
	cs.shape = bs
	cs.transform = Transform3D(rxf.basis, (lo + hi) * 0.5 - rxf.basis.y * 0.1)
	T.body.add_child(cs)
	_ob_box(0.0, 92.7, 0.75, 1.5, 0.0, 0.0, 1.0)
	# Rương báu giữa boong.
	var chest := Island.chest_node()
	chest.position = c + Vector3(-1.2, 1.3, -0.2)
	chest.rotation.y = 0.0
	T.root.add_child(chest)
	T.parts["chest"] = chest
	if T.has("dc:bau"):
		ChestAct.set_angle(chest, ChestAct.OPEN)
	_col(c + Vector3(-1.2, 1.75, -0.2), Vector3(1.2, 0.9, 0.9))
	if not T.has("dc:bau"):
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.82, 0.4)
		glow.light_energy = 1.4
		glow.omni_range = 5.0
		glow.position = chest.position + Vector3(0, 1.2, 0)
		T.root.add_child(glow)
		T.parts["chest_glow"] = glow
	act(c + Vector3(-1.2, 1.9, 0.7), 2.3, "[F] Mở rương trên Thuyền Đá", T.open_chest, func() -> bool: return not T.has("dc:bau"))["chest"] = chest


# ---------- Chỗ leo ----------

func _climbs() -> void:
	# Dây leo già phủ mặt đông (nền đá + vách gian Gió) ở z 90..94: bám leo từ sân lên mái gian Gió.
	var top := D + CHAP_H + 0.6
	T.holds.append([Vector3(28.1, 0.0, 92.0), 2.4, top + 0.8])
	var stem := GeoKit.flat("dc_vine", Color(0.24, 0.20, 0.12), 0.95)
	var leaf := TreeMesh.for_model("plant_bush")
	for i in 8:
		var z := 90.1 + i * 0.52
		var p := Vector3(28.06, -0.1, z)
		var seg := 9
		for k in seg:
			var q := Vector3(28.06, (k + 1) * top / seg, z + sin(i * 1.7 + k * 1.1) * 0.35)
			bt.cyl(stem, p, q, 0.06 - k * 0.004, 0.055 - k * 0.004, 5, false)
			if (i + k) % 3 != 1 and leaf != null:
				bt.mesh(leaf, Transform3D(Basis(Vector3.RIGHT, k * 0.9 + i).scaled(Vector3(1.0, 1.9, 1.9)), q + Vector3(0.0, -0.3, 0.0)))
			p = q
	# Rương đồng nhỏ dưới phiến đá vỡ trên nóc gian Gió: phần thưởng cho người leo.
	var ch := Island.chest_node()
	ch.position = Vector3(24.6, top, 99.4)
	ch.rotation.y = PI
	ch.scale = Vector3.ONE * 0.8
	T.root.add_child(ch)
	T.parts["dc:l2"] = ch
	if T.has("dc:l2"):
		ChestAct.set_angle(ch, ChestAct.OPEN)
	_col(Vector3(24.6, top + 0.4, 99.4), Vector3(1.0, 0.8, 0.8))
	act(Vector3(24.6, top + 0.5, 98.4), 2.0, "[F] Mở hòm đồng dưới phiến đá vỡ", func() -> void:
		T.take_loot("dc:l2", 600, "Hòm đồng giấu trên nóc, chưa ai leo tới: +%s vàng và một mảnh giấy vẽ tay.", true), func() -> bool: return not T.has("dc:l2"))["chest"] = ch
	# Bậc đá nhỏ dưới ô cửa sổ phía trong gác đông để bước xuống cho êm.
	box(blk, Vector3(1.0, 0.3, 2.6), Vector3(15.5, G + 0.15, 92.0), 0.0, true, 0.04)
