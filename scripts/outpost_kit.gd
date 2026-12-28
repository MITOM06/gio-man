class_name OutpostKit
extends RefCounted
## AA16: đồ dựng cho căn cứ địch trên bờ (trại hải tặc ở island.gd, pháo đài ở fort.gd): hàng rào cọc nhọn,
## gabion, ụ đất, tháp canh có thang, lều và chòi có đồ bên trong, bếp lửa, giá súng, thùng, bao, đạn, pháo trên
## giá bánh, đuốc, cờ. Mọi khối gộp vào hai GeoKit.Batch (khối lớn thấy xa, đồ vặt chỉ thấy gần) nên mỗi căn cứ
## chỉ tốn vài draw call. Toạ độ của hàm dựng là toạ độ cục bộ của `parent` (đảo hoặc pháo đài); `at` là (x, z).

const BIG_VIEW := 520.0
const SMALL_VIEW := 150.0

var isl: Island
var parent: Node3D
var to_isl := Transform3D.IDENTITY     # parent -> đảo (đèn lửa trại và lưới chướng ngại nằm theo đảo)
var solid := Callable()                # (center, size, yaw): pháo đài tự tạo thân va chạm; rỗng = dùng của đảo
var ground: Callable                   # (at: Vector2) -> float
var bt := GeoKit.Batch.new()
var sm := GeoKit.Batch.new()
var rng := RandomNumberGenerator.new()


func setup(island: Island, node: Node3D, ground_fn: Callable, origin: Vector3, seed_: int) -> OutpostKit:
	isl = island
	parent = node
	ground = ground_fn
	bt.origin = origin
	sm.origin = origin
	rng.seed = seed_
	return self


func flush(tag_name: String) -> void:
	bt.flush(parent, tag_name, BIG_VIEW, true)
	sm.flush(parent, tag_name + "Small", SMALL_VIEW, false)


# ---------- Vật liệu ----------

static func m_bark() -> Material:
	return GeoKit.mat("bark")


static func m_cut() -> Material:
	return GeoKit.mat("beam", Color(0.86, 0.72, 0.54))


static func m_timber() -> Material:
	return GeoKit.mat("beam", Color(0.60, 0.50, 0.40))


static func m_plank() -> Material:
	return GeoKit.mat("wood_planks", Color(0.58, 0.49, 0.39))


static func m_dirt() -> Material:
	return GeoKit.mat("dirt", Color(0.66, 0.55, 0.42))


static func m_wicker() -> Material:
	return GeoKit.mat("thatch", Color(1.15, 0.86, 0.52), 0.6)


static func m_cloth(i: int) -> Material:
	var cols := [Color(0.74, 0.68, 0.54), Color(0.55, 0.47, 0.35), Color(0.42, 0.20, 0.16), Color(0.62, 0.60, 0.52)]
	return GeoKit.mat("cloth", cols[i % 4], 1.0, 0.0, true)


static func m_gun() -> Material:
	return GeoKit.flat("outpost_gun", Color(0.09, 0.09, 0.10), 0.42, 0.8)


static func m_bone() -> Material:
	return GeoKit.flat("outpost_bone", Color(0.82, 0.78, 0.66), 0.8)


# ---------- Tiện ích ----------

func y_of(at: Vector2) -> float:
	return float(ground.call(at))


func p3(at: Vector2, dy := 0.0) -> Vector3:
	return Vector3(at.x, y_of(at) + dy, at.y)


static func yaw_of(dir: Vector2) -> float:
	return atan2(dir.x, dir.y)


func col_box(center: Vector3, size: Vector3, yaw: float) -> void:
	if solid.is_valid():
		solid.call(center, size, yaw)
	else:
		isl._collide_box(center, size, yaw)


func col_post(base: Vector3, r: float, h: float) -> void:
	if solid.is_valid():
		solid.call(base + Vector3(0, h * 0.5, 0), Vector3(r * 1.8, h, r * 1.8), 0.0)
	else:
		isl._collide_cyl(base, r, h)


## Khối hộp đặt theo khung (gốc, xoay) của một đồ vật.
func _bx(b: GeoKit.Batch, m: Material, base: Vector3, bs: Basis, off: Vector3, size: Vector3, extra := Basis(), bevel := 0.02) -> void:
	b.box(m, size, Transform3D(bs * extra, base + bs * off), bevel)


func _lathe(b: GeoKit.Batch, m: Material, key: String, prof: Array, seg: int, at: Vector3, scale := Vector3.ONE, extra := Basis()) -> void:
	TownProps.put(b, m, TownProps.lathe("outpost_" + key, prof, seg), Transform3D(extra * Basis.from_scale(scale), at))


## Cọc gỗ tròn còn vỏ, đầu đẽo nhọn lộ gỗ sáng.
func stake(base: Vector3, h: float, r: float, lean := Basis()) -> void:
	_lathe(bt, m_bark(), "stake", [Vector2(1.08, 0), Vector2(0.94, 1.0)], 7, base, Vector3(r, h, r), lean)
	_lathe(bt, m_cut(), "tip", [Vector2(0.94, 0), Vector2(0.06, 1.0)], 7, base + lean * Vector3(0, h, 0), Vector3(r, r * 2.6, r), lean)


# ---------- Hàng rào, ụ đất, gabion, cổng ----------

## Đoạn rào cọc nhọn: cọc sít nhau, hai đai ngang ở mặt trong, ụ đất đắp chân mặt ngoài.
## `inward` = hướng vào trong trại (xz).
func palisade(a: Vector2, b: Vector2, inward: Vector2, h := 2.5, bank := true) -> void:
	var ln := a.distance_to(b)
	if ln < 0.3:
		return
	isl.tag("palisade")
	var dir := (b - a) / ln
	var n := maxi(1, roundi(ln / 0.25))
	for i in n:
		var q := a + dir * ((i + 0.5) * ln / n)
		var tilt := Basis(Vector3(dir.x, 0, dir.y), rng.randf_range(-0.035, 0.035))
		stake(p3(q, -0.35), h + 0.35 + rng.randf_range(-0.18, 0.14), rng.randf_range(0.11, 0.14), tilt)
	for hh: float in [0.75, h - 0.55]:
		bt.beam(m_timber(), p3(a + inward * 0.16, hh), p3(b + inward * 0.16, hh), 0.1, 0.16)
	var mid := (a + b) * 0.5
	var lo := minf(y_of(a), y_of(b))
	col_box(Vector3(mid.x, lo + h * 0.5, mid.y), Vector3(0.4, h + 0.8, ln + 0.1), yaw_of(dir))
	if bank:
		var m := maxi(1, roundi(ln / 0.45))
		for i in m:
			var q2 := a + dir * ((i + 0.5) * ln / m) - inward * rng.randf_range(0.26, 0.5)
			mound(q2, rng.randf_range(0.55, 0.85), rng.randf_range(0.34, 0.56))
			if rng.randf() < 0.22:
				tuft(q2 - inward * rng.randf_range(0.5, 0.8))


## Đống đất đắp thoải (không chặn: chỉ cao nửa mét, nằm sát chân rào).
func mound(at: Vector2, r: float, h: float) -> void:
	_lathe(bt, m_dirt(), "mound", [Vector2(1.0, 0), Vector2(0.86, 0.38), Vector2(0.55, 0.78), Vector2(0.0, 1.0)], 9,
		p3(at, -0.12), Vector3(r, h, r))


## Bụi cỏ khô mọc sát chân rào, chân đống đất.
func tuft(at: Vector2) -> void:
	var green := GeoKit.flat("outpost_weed", Color(0.33, 0.40, 0.16), 1.0, 0.0, 0.0, true)
	var base := p3(at, -0.03)
	for k in 7:
		var a := rng.randf() * TAU
		var tip := base + Vector3(cos(a) * 0.14, rng.randf_range(0.18, 0.34), sin(a) * 0.14)
		sm.cyl(green, base + Vector3(cos(a) * 0.04, 0, sin(a) * 0.04), tip, 0.016, 0.002, 4, false)


## Sọt đan cành nhồi đất (gabion), che đạn.
func gabion(at: Vector2, r := 0.48, h := 1.25) -> void:
	isl.tag("gabion")
	var base := p3(at, -0.06)
	var prof: Array = []
	for i in 11:
		prof.append(Vector2(1.0 if i % 2 == 0 else 0.9, i / 10.0))
	_lathe(bt, m_wicker(), "gabion", prof, 12, base, Vector3(r, h, r), Basis(Vector3.UP, rng.randf() * TAU))
	for k in 7:
		var a := TAU * k / 7.0 + rng.randf() * 0.3
		var o := Vector3(cos(a), 0, sin(a)) * r
		bt.cyl(m_plank(), base + o * 1.02, base + o * 1.05 + Vector3(0, h + 0.1, 0), 0.028, 0.022, 5, true)
	for y: float in [0.12, 0.62, 1.1]:
		_lathe(sm, Settlement.m_rope(), "gabband%d" % int(y * 100), [Vector2(1.0, y - 0.03), Vector2(1.06, y), Vector2(1.0, y + 0.03)], 12, base, Vector3(r, h / 1.25, r))
	_lathe(bt, m_dirt(), "gabfill", [Vector2(0.94, 0), Vector2(0.55, 0.1), Vector2(0.0, 0.16)], 10, base + Vector3(0, h - 0.05, 0), Vector3(r, 1, r))
	col_post(base, r, h + 0.1)


## Chông ngang ngoài cổng: một cây gỗ xuyên các cọc nhọn chéo.
func chevaux(at: Vector2, yaw: float, ln := 3.2) -> void:
	isl.tag("chevaux")
	var bs := Basis(Vector3.UP, yaw)
	var c := p3(at, 0.62)
	bt.cyl(m_bark(), c + bs * Vector3(-ln * 0.5, 0, 0), c + bs * Vector3(ln * 0.5, 0, 0), 0.15, 0.14, 8)
	var n := int(ln / 0.42)
	for i in n:
		var x := -ln * 0.5 + (i + 0.5) * ln / n
		var tilt := 0.8 if i % 2 == 0 else -0.8
		var d := bs * Vector3(0, cos(tilt), sin(tilt))
		var a := c + bs * Vector3(x, 0, 0) - d * 0.85
		bt.cyl(m_timber(), a, a + d * 1.55, 0.06, 0.055, 6, true)
		bt.cyl(m_cut(), a + d * 1.55, a + d * 1.85, 0.055, 0.004, 6, false)
	col_box(Vector3(at.x, c.y - 0.1, at.y), Vector3(ln, 1.1, 1.0), yaw)


## Cổng rào: hai trụ lớn, xà ngang có đầu lâu, hai cánh ván mở vào trong. `inward` là hướng vào trại.
func gate(at: Vector2, inward: Vector2, width: float, skull := true) -> void:
	isl.tag("gate")
	var yaw := yaw_of(inward)
	var bs := Basis(Vector3.UP, yaw)
	var side := Vector2(inward.y, -inward.x)     # = bs * +X
	var y := y_of(at)
	for s: float in [-1.0, 1.0]:
		var q := at + side * (s * (width * 0.5 + 0.2))
		var b := p3(q, -0.4)
		var top := y + 3.55
		bt.cyl(m_bark(), b, Vector3(q.x, top, q.y), 0.24, 0.2, 9, true)
		bt.cyl(m_cut(), Vector3(q.x, top, q.y), Vector3(q.x, top + 0.4, q.y), 0.19, 0.01, 9, false)
		col_post(b, 0.26, 3.9)
		# Cánh cổng xoay quanh bản lề ở trụ, mở vào trong gần sát vách rào.
		var leaf := width * 0.5 - 0.35
		var hinge := at + side * (s * (width * 0.5 - 0.02))
		var ld := inward.rotated(s * 0.28)
		var ly := yaw_of(ld)
		var lb := Basis(Vector3.UP, ly)
		var mid := hinge + ld * (leaf * 0.5 + 0.2)
		var base := p3(mid, 0.12)
		var k := int(leaf / 0.24)
		for i in k:
			var z := -leaf * 0.5 + (i + 0.5) * leaf / k
			_bx(bt, m_timber(), base, lb, Vector3(0, 1.05 + rng.randf_range(-0.05, 0.05), z), Vector3(0.08, 2.1, leaf / k - 0.02))
		for hh: float in [0.35, 1.7]:
			_bx(bt, m_plank(), base, lb, Vector3(-s * 0.07, hh, 0), Vector3(0.07, 0.18, leaf))
			_bx(sm, Settlement.m_iron(), base, lb, Vector3(s * 0.055, hh, 0), Vector3(0.02, 0.09, leaf * 0.9))
		var diag := Vector2(leaf, 1.35)
		_bx(bt, m_plank(), base, lb, Vector3(-s * 0.07, 1.02, 0), Vector3(0.06, 0.14, diag.length()), Basis(Vector3.RIGHT, -atan2(diag.y, diag.x)))
		col_box(base + Vector3(0, 1.05, 0), Vector3(0.14, 2.3, leaf), ly)
	var l := at - side * (width * 0.5 + 0.55)
	var r := at + side * (width * 0.5 + 0.55)
	bt.beam(m_timber(), Vector3(l.x, y + 3.3, l.y), Vector3(r.x, y + 3.3, r.y), 0.22, 0.26)
	if skull:
		var c := Vector3(at.x, y + 3.02, at.y) - bs * Vector3(0, 0, 0.14)
		_lathe(sm, m_bone(), "skull", [Vector2(0.02, -0.16), Vector2(0.09, -0.12), Vector2(0.11, -0.04), Vector2(0.17, 0.02), Vector2(0.17, 0.12), Vector2(0.11, 0.2), Vector2(0.0, 0.22)], 10, c)
		for s2: float in [-1.0, 1.0]:
			sm.box(m_gun(), Vector3(0.06, 0.06, 0.04), Transform3D(bs, c + bs * Vector3(s2 * 0.065, 0.03, -0.155)), 0.01)
			sm.cyl(m_bone(), c + bs * Vector3(-0.3, -0.26 * s2, 0), c + bs * Vector3(0.3, 0.26 * s2, 0), 0.028, 0.028, 6)
	for s3: float in [-1.0, 1.0]:
		lantern(Vector3(at.x, y + 2.9, at.y) + bs * Vector3(s3 * (width * 0.5 - 0.35), 0, 0), false)


func lantern(at: Vector3, lit := true) -> void:
	sm.cyl(Settlement.m_iron(), at + Vector3(0, 0.16, 0), at + Vector3(0, 0.42, 0), 0.012, 0.012, 5)
	sm.box(Settlement.m_glass(), Vector3(0.16, 0.22, 0.16), Transform3D(Basis(), at), 0.02)
	for dy: float in [-0.13, 0.14]:
		sm.box(Settlement.m_iron(), Vector3(0.22, 0.04, 0.22), Transform3D(Basis(), at + Vector3(0, dy, 0)), 0.01)
	if lit:
		_light(at, 1.2, 7.0, Color(1.0, 0.72, 0.38))


## Đèn chập chờn theo đảo (Island._process nâng hạ quanh y = 0.8 nên bọc trong một nút neo).
func _light(at: Vector3, energy: float, reach: float, col: Color) -> void:
	var anchor := Node3D.new()
	anchor.position = at - Vector3(0, 0.8, 0)
	parent.add_child(anchor)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 20.0
	l.position = Vector3(0, 0.8, 0)
	anchor.add_child(l)
	isl._flames.append({"light": l, "seed": rng.randf() * 100.0, "base": energy})
	isl.set_process(true)


## Đuốc cắm cột: cột gỗ, chén sắt, ngọn lửa nhỏ.
func torch(at: Vector2, h := 1.9) -> void:
	isl.tag("torch")
	var b := p3(at, -0.2)
	var top := p3(at, h)
	bt.cyl(m_timber(), b, top, 0.07, 0.055, 7, true)
	sm.cyl(Settlement.m_iron(), top, top + Vector3(0, 0.2, 0), 0.07, 0.14, 8, false)
	var fire := CPUParticles3D.new()
	fire.amount = 12
	fire.lifetime = 0.55
	fire.mesh = Island._particle_quad("pq_fire", 0.75, true)
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.07
	fire.direction = Vector3.UP
	fire.spread = 8.0
	fire.gravity = Vector3(0, 1.6, 0)
	fire.initial_velocity_min = 0.2
	fire.initial_velocity_max = 0.6
	fire.scale_amount_min = 0.3
	fire.scale_amount_max = 0.5
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.85, 0.45, 0.9), Color(1.0, 0.5, 0.12, 0.85), Color(0.6, 0.12, 0.03, 0.0)])
	fire.color_ramp = g
	fire.position = top + Vector3(0, 0.26, 0)
	fire.visibility_range_end = 120.0
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fire)
	_light(top + Vector3(0, 0.5, 0), 1.5, 9.0, Color(1.0, 0.58, 0.24))
	col_post(b, 0.09, h + 0.2)


## Cột cờ có dây chằng, cờ bay.
func flag(at: Vector2, faction: String, ht := 7.0, yaw := 0.0) -> MeshInstance3D:
	isl.tag("flag")
	var b := p3(at, -0.3)
	var top := p3(at, ht)
	bt.cyl(m_timber(), b, top, 0.11, 0.06, 8, true)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var q := at + Vector2(cos(a), sin(a)) * 1.3
		sm.cyl(Settlement.m_rope(), p3(q, 0.0), p3(at, ht * 0.6), 0.012, 0.012, 4, false)
		sm.cyl(m_timber(), p3(q, -0.15), p3(q, 0.16), 0.035, 0.03, 5, true)
		mound(at + Vector2(cos(a), sin(a)) * 0.3, 0.3, 0.3)
	var f := ShipBuilder._flag_mesh(2.3, 1.5, ShipBuilder._flag_mat(faction))
	f.position = top - Vector3(0, 0.05, 0)
	f.rotation.y = yaw
	f.visibility_range_end = 400.0
	parent.add_child(f)
	col_post(b, 0.13, ht)
	return f


# ---------- Tháp canh ----------

## Tháp canh gỗ 5,2 m, thang leo được ở mặt `face`, sàn có lan can và mái tranh.
func watchtower(at: Vector2, face: Vector2) -> void:
	isl.tag("watchtower")
	var yaw := yaw_of(face)
	var bs := Basis(Vector3.UP, yaw)
	var lo := 1e9
	var hi := -1e9
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			var c := bs * Vector3(s * 1.45, 0, t * 1.45)
			var yy := y_of(at + Vector2(c.x, c.z))
			lo = minf(lo, yy)
			hi = maxf(hi, yy)
	var deck := hi + 5.0
	var o := Vector3(at.x, deck, at.y)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			var foot := bs * Vector3(s * 1.55, 0, t * 1.55)
			var q := at + Vector2(foot.x, foot.z)
			var f := p3(q, -0.4)
			var head := o + bs * Vector3(s * 1.2, 0, t * 1.2)
			bt.cyl(m_bark(), f, head, 0.17, 0.14, 8, true)
			bt.cyl(m_timber(), head, head + Vector3(0, 2.35, 0), 0.085, 0.075, 7, true)
			col_post(f, 0.2, deck - f.y)
	# Giằng chéo ba mặt (mặt có thang để trống).
	for i in 3:
		var fb := bs * Basis(Vector3.UP, PI * 0.5 + i * PI * 0.5)
		var a0 := Vector3(at.x, lo + 0.5, at.y) + fb * Vector3(-1.5, 0, 1.52)
		var a1 := Vector3(at.x, deck - 0.5, at.y) + fb * Vector3(1.24, 0, 1.24)
		var b0 := Vector3(at.x, lo + 0.5, at.y) + fb * Vector3(1.5, 0, 1.52)
		var b1 := Vector3(at.x, deck - 0.5, at.y) + fb * Vector3(-1.24, 0, 1.24)
		bt.beam(m_timber(), a0, a1, 0.09, 0.09)
		bt.beam(m_timber(), b0, b1, 0.09, 0.09)
	for i in 11:
		var x := -1.5 + (i + 0.5) * 3.0 / 11.0
		_bx(bt, m_plank(), o, bs, Vector3(x, -0.05, 0), Vector3(3.0 / 11.0 - 0.02, 0.1, 3.0))
	for s: float in [-1.0, 1.0]:
		_bx(bt, m_timber(), o, bs, Vector3(0, -0.2, s * 1.25), Vector3(3.0, 0.2, 0.18))
		# Vách che ngang hông và lưng.
		_bx(bt, m_timber(), o, bs, Vector3(s * 1.45, 1.0, 0), Vector3(0.1, 0.1, 2.9))
		for k in 7:
			_bx(bt, m_plank(), o, bs, Vector3(s * 1.45, 0.48, -1.2 + k * 0.4), Vector3(0.07, 0.95, 0.3))
		_bx(bt, m_timber(), o, bs, Vector3(s * 0.95, 1.0, 1.45), Vector3(1.0, 0.1, 0.1))
	_bx(bt, m_timber(), o, bs, Vector3(0, 1.0, -1.45), Vector3(2.9, 0.1, 0.1))
	for k in 7:
		_bx(bt, m_plank(), o, bs, Vector3(-1.2 + k * 0.4, 0.48, -1.45), Vector3(0.3, 0.95, 0.07))
	# Sàn đứng được (vật lý), không tính vào lưới đi dưới đất vì ở trên cao.
	col_box(o - Vector3(0, 0.1, 0), Vector3(3.0, 0.2, 3.0), yaw)
	for s: float in [-1.0, 1.0]:
		col_box(o + bs * Vector3(s * 1.45, 0.55, 0), Vector3(0.12, 1.0, 2.9), yaw)
	col_box(o + bs * Vector3(0, 0.55, -1.45), Vector3(2.9, 1.0, 0.12), yaw)
	_lathe(bt, Settlement.m_thatch(), "towerroof", [Vector2(2.45, 0), Vector2(1.3, 0.75), Vector2(0.0, 1.5)], 4,
		o + Vector3(0, 2.25, 0), Vector3.ONE, Basis(Vector3.UP, yaw + PI * 0.25))
	# Thang.
	var fz := bs.z
	var fx := bs.x
	var lad := at + Vector2(fz.x, fz.z) * 1.6
	var foot_y := y_of(lad)
	# Vách mỏng sau thang để tay bám được (nhân vật leo khi tia dò trúng mặt đứng).
	col_box(Vector3(lad.x, (foot_y + deck) * 0.5, lad.y) - fz * 0.05, Vector3(0.66, deck - foot_y, 0.08), yaw)
	for s: float in [-1.0, 1.0]:
		var a := Vector3(lad.x, foot_y - 0.1, lad.y) + fx * (0.3 * s)
		bt.cyl(m_timber(), a, Vector3(a.x, deck + 0.9, a.z), 0.045, 0.04, 6, true)
	var yy2 := foot_y + 0.3
	while yy2 < deck:
		var c2 := Vector3(lad.x, yy2, lad.y)
		bt.cyl(m_timber(), c2 - fx * 0.3, c2 + fx * 0.3, 0.028, 0.028, 5, false)
		yy2 += 0.32
	var world_at := isl.position + to_isl * Vector3(lad.x, foot_y, lad.y)
	isl.holds.append([world_at, 0.75, deck - foot_y + 0.6, true, {"foot": world_at, "up": Vector3.UP, "first": 0.3, "gap": 0.32,
		"len": deck - foot_y, "out": to_isl.basis * fz, "rad": 0.028, "back": 0.05, "ground": world_at.y, "top": world_at.y + deck - foot_y}])
	lantern(o + Vector3(0, 1.85, 0))


# ---------- Lều, chòi ----------

## Đồ ngủ: chiếu rơm, chăn, gối cuộn. Đặt dọc theo trục z của bs.
func bedroll(base: Vector3, bs: Basis, ci: int) -> void:
	_bx(sm, Settlement.m_thatch(), base, bs, Vector3(0, 0.05, 0), Vector3(0.78, 0.07, 1.85))
	_bx(sm, m_cloth(ci), base, bs, Vector3(0.02, 0.11, 0.22), Vector3(0.72, 0.09, 1.25), Basis(Vector3.UP, 0.04), 0.04)
	sm.cyl(m_cloth(ci + 1), base + bs * Vector3(-0.3, 0.17, -0.7), base + bs * Vector3(0.3, 0.17, -0.7), 0.12, 0.12, 9)


## Lều bạt chữ A: sống lều gỗ trên hai cặp cọc, vách bạt hai bên và sau, dây chằng, bên trong có chỗ nằm.
func tent(at: Vector2, face: Vector2, ci: int) -> void:
	isl.tag("tent")
	var bs := Basis(Vector3.UP, yaw_of(face))
	var base := Vector3(at.x, y_of(at), at.y)
	var W := 2.6
	var L := 2.8
	var H := 1.95
	var hw := W * 0.5
	var g := TownProps.Geo.new()
	var cloth := m_cloth(ci)
	for s: float in [-1.0, 1.0]:
		var n := Vector3(s * H, hw, 0).normalized()
		var r0 := Vector3(0, H, -L * 0.5)
		var r1 := Vector3(0, H - 0.04, L * 0.5)
		var rm := Vector3(0, H - 0.1, 0)
		var e0 := Vector3(s * hw, 0.12, -L * 0.5)
		var em := Vector3(s * (hw - 0.09), 0.14, 0)
		var e1 := Vector3(s * hw, 0.12, L * 0.5)
		g.quad(e0, em, rm, r0, n, n, n, n, Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 2), Vector2(0, 2))
		g.quad(em, e1, r1, rm, n, n, n, n, Vector2(1.4, 0), Vector2(2.8, 0), Vector2(2.8, 2), Vector2(1.4, 2))
		# Mép trước vén ra thành cửa.
		g.tri(Vector3(0, H - 0.04, L * 0.5), e1, Vector3(s * hw * 1.02, 0.1, L * 0.5 + 0.34), Vector3.BACK, Vector3.BACK, Vector3.BACK)
		g.tri(Vector3(s * hw, 0.12, -L * 0.5), Vector3(0, 0.1, -L * 0.5), Vector3(0, H, -L * 0.5), Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)
	TownProps.put(bt, cloth, [g.v, g.n, g.uv], Transform3D(bs, base))
	for z: float in [-L * 0.5, L * 0.5]:
		bt.cyl(m_timber(), base + bs * Vector3(0, -0.15, z), base + bs * Vector3(0, H + 0.12, z), 0.045, 0.04, 6, true)
		for s: float in [-1.0, 1.0]:
			var peg := bs * Vector3(s * 0.75, 0, z + signf(z) * 0.85)
			var pg := p3(at + Vector2(peg.x, peg.z))
			sm.cyl(Settlement.m_rope(), base + bs * Vector3(0, H + 0.05, z), pg + Vector3(0, 0.1, 0), 0.01, 0.01, 4, false)
			sm.cyl(m_timber(), pg - Vector3(0, 0.1, 0), pg + Vector3(0, 0.16, 0), 0.03, 0.025, 5, true)
	bt.cyl(m_timber(), base + bs * Vector3(0, H + 0.03, -L * 0.5 - 0.2), base + bs * Vector3(0, H + 0.01, L * 0.5 + 0.2), 0.045, 0.045, 6)
	bedroll(base, bs * Basis(Vector3.UP, 0.05), ci + 1)
	bedroll(base + bs * Vector3(-0.72, -0.01, 0.1), bs * Basis(Vector3.UP, -0.08), ci + 2)
	_bx(sm, m_plank(), base, bs, Vector3(0.72, 0.2, -0.8), Vector3(0.5, 0.4, 0.5))
	bottle(base + bs * Vector3(0.68, 0.4, -0.75))
	sm.cyl(Settlement.m_iron(), base + bs * Vector3(0.82, 0.4, -0.9), base + bs * Vector3(0.82, 0.52, -0.9), 0.055, 0.06, 8)
	sack_one(base + bs * Vector3(0.75, 0, 0.3), 0.26)
	for s: float in [-1.0, 1.0]:
		col_box(base + bs * Vector3(s * (hw - 0.12), 0.7, 0), Vector3(0.2, 1.4, L), yaw_of(face))
	col_box(base + bs * Vector3(0, 0.8, -L * 0.5), Vector3(W - 0.2, 1.6, 0.18), yaw_of(face))


## Chòi của thủ lĩnh: cột góc, vách ván ba mặt, mái tranh hai dốc; trong có bàn bản đồ, giường, giá súng.
func hut(at: Vector2, face: Vector2, W := 3.8, D := 3.2) -> void:
	isl.tag("hut")
	var yaw := yaw_of(face)
	var bs := Basis(Vector3.UP, yaw)
	var hi := -1e9
	var lo := 1e9
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			var c := bs * Vector3(s * W * 0.5, 0, t * D * 0.5)
			var yy := y_of(at + Vector2(c.x, c.z))
			hi = maxf(hi, yy)
			lo = minf(lo, yy)
	var base := Vector3(at.x, lo, at.y)
	var H := 2.35 + (hi - lo)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			bt.cyl(m_bark(), base + bs * Vector3(s * W * 0.5, -0.3, t * D * 0.5), base + bs * Vector3(s * W * 0.5, H, t * D * 0.5), 0.13, 0.11, 8, true)
	var n := int(W / 0.24)
	for i in n:
		var x := -W * 0.5 + (i + 0.5) * W / n
		_bx(bt, m_timber(), base, bs, Vector3(x, H * 0.5 - 0.1 + rng.randf_range(-0.04, 0.04), -D * 0.5), Vector3(W / n - 0.015, H - 0.1, 0.09))
	var m := int(D / 0.24)
	for s: float in [-1.0, 1.0]:
		for i in m:
			var z := -D * 0.5 + (i + 0.5) * D / m
			var win := s > 0.0 and absf(z) < 0.45
			_bx(bt, m_timber(), base, bs, Vector3(s * W * 0.5, (0.45 if win else H * 0.5 - 0.1), z), Vector3(0.09, (1.1 if win else H - 0.1), D / m - 0.015))
		_bx(bt, m_plank(), base, bs, Vector3(s * (W * 0.5 + 0.05), 1.05, 0), Vector3(0.08, 0.14, D))
		col_box(base + bs * Vector3(s * W * 0.5, H * 0.5, 0), Vector3(0.16, H, D), yaw)
	col_box(base + bs * Vector3(0, H * 0.5, -D * 0.5), Vector3(W, H, 0.16), yaw)
	TownProps.gable_roof(isl, bt, Settlement.m_thatch(), to_isl * (base + Vector3(0, H - 0.02, 0)) if not solid.is_valid() else base + Vector3(0, H - 0.02, 0), yaw, W + 0.9, D + 0.8, 1.1, 0.18, false)
	for z2: float in [-D * 0.5, D * 0.5]:
		var gt := TownProps.Geo.new()
		var nz := Vector3(0, 0, signf(z2))
		gt.tri(Vector3(-W * 0.5, H - 0.1, z2), Vector3(W * 0.5, H - 0.1, z2), Vector3(0, H + 0.95, z2), nz, nz, nz, Vector2(0, 0), Vector2(W, 0), Vector2(W * 0.5, 1.1))
		TownProps.put(bt, m_timber(), [gt.v, gt.n, gt.uv], Transform3D(bs, base))
		bt.beam(m_bark(), base + bs * Vector3(-W * 0.5, H - 0.12, z2), base + bs * Vector3(W * 0.5, H - 0.12, z2), 0.14, 0.14)
	var floor_y := hi - lo
	table(base + bs * Vector3(W * 0.2, floor_y, -D * 0.5 + 0.75), bs, 1.3, 0.75)
	stool(base + bs * Vector3(W * 0.2, floor_y, -D * 0.5 + 1.55))
	col_box(base + bs * Vector3(W * 0.2, floor_y + 0.4, -D * 0.5 + 0.75), Vector3(1.3, 0.8, 0.75), yaw)
	bedroll(base + bs * Vector3(-W * 0.5 + 0.6, floor_y + 0.18, -0.35), bs, 2)
	_bx(bt, m_plank(), base, bs, Vector3(-W * 0.5 + 0.6, floor_y + 0.09, -0.35), Vector3(0.9, 0.18, 1.95))
	col_box(base + bs * Vector3(-W * 0.5 + 0.6, floor_y + 0.2, -0.35), Vector3(0.9, 0.4, 1.95), yaw)
	for k in 3:
		musket(base + bs * Vector3(W * 0.5 - 0.14, floor_y + 0.05, 0.35 + k * 0.3), base + bs * Vector3(W * 0.5 - 0.1, floor_y + 1.45, 0.35 + k * 0.3))
	lantern(base + bs * Vector3(0, H - 0.35, D * 0.5 - 0.1))


# ---------- Đồ vặt ----------

func bottle(at: Vector3) -> void:
	var glass := GeoKit.flat("outpost_bottle", Color(0.10, 0.26, 0.14), 0.15, 0.1)
	_lathe(sm, glass, "bottle", [Vector2(0.04, 0), Vector2(0.045, 0.13), Vector2(0.015, 0.18), Vector2(0.014, 0.25), Vector2(0.0, 0.25)], 8, at)


func mug(at: Vector3) -> void:
	sm.cyl(m_timber(), at, at + Vector3(0, 0.12, 0), 0.045, 0.05, 8)


func table(base: Vector3, bs: Basis, w: float, d: float) -> void:
	for i in 4:
		_bx(sm, m_plank(), base, bs, Vector3(0, 0.76, -d * 0.5 + (i + 0.5) * d / 4.0), Vector3(w, 0.06, d / 4.0 - 0.015))
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			_bx(sm, m_timber(), base, bs, Vector3(s * (w * 0.5 - 0.08), 0.37, t * (d * 0.5 - 0.08)), Vector3(0.08, 0.74, 0.08))
	# Bản đồ, chén, chai, dao cắm mặt bàn.
	_bx(sm, GeoKit.flat("outpost_paper", Color(0.78, 0.68, 0.46), 0.95), base, bs, Vector3(-w * 0.12, 0.795, 0.02), Vector3(w * 0.45, 0.008, d * 0.6), Basis(Vector3.UP, 0.18), 0.0)
	mug(base + bs * Vector3(w * 0.28, 0.79, -d * 0.18))
	mug(base + bs * Vector3(w * 0.36, 0.79, d * 0.2))
	bottle(base + bs * Vector3(w * 0.16, 0.79, -d * 0.28))
	sm.cyl(Settlement.m_iron(), base + bs * Vector3(-w * 0.36, 0.78, d * 0.15), base + bs * Vector3(-w * 0.34, 0.92, d * 0.15), 0.008, 0.016, 5)


func stool(base: Vector3) -> void:
	sm.cyl(m_cut(), base + Vector3(0, 0.4, 0), base + Vector3(0, 0.48, 0), 0.19, 0.19, 10)
	for k in 3:
		var a := TAU * k / 3.0
		var o := Vector3(cos(a), 0, sin(a))
		sm.cyl(m_timber(), base + o * 0.18, base + o * 0.11 + Vector3(0, 0.42, 0), 0.028, 0.028, 5)


## Khúc gỗ làm ghế quanh lửa.
func log_seat(at: Vector2, yaw: float, ln := 1.7) -> void:
	isl.tag("log_seat")
	var bs := Basis(Vector3.UP, yaw)
	var c := p3(at, 0.2)
	bt.cyl(m_bark(), c - bs.x * (ln * 0.5), c + bs.x * (ln * 0.5), 0.22, 0.21, 10, false)
	for s: float in [-1.0, 1.0]:
		bt.cyl(m_cut(), c + bs.x * (s * ln * 0.5), c + bs.x * (s * (ln * 0.5 + 0.005)), 0.205, 0.2, 10, true)
	col_box(c, Vector3(ln, 0.44, 0.44), yaw)


## Bếp: vòng đá, củi chụm, lửa thật, giá ba chân treo nồi.
func campfire(at: Vector2) -> void:
	isl.tag("campfire")
	var base := p3(at)
	for k in 11:
		var a := TAU * k / 11.0
		var o := Vector3(cos(a), 0, sin(a)) * 0.68
		var s := rng.randf_range(0.14, 0.2)
		sm.mesh(GeoKit.rock_mesh(k), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.8, s)), base + o + Vector3(0, 0.04, 0)), Settlement.m_rock())
	var ash := GeoKit.flat("outpost_ash", Color(0.11, 0.10, 0.09), 1.0)
	_lathe(sm, ash, "ash", [Vector2(0.62, 0.0), Vector2(0.3, 0.05), Vector2(0.0, 0.06)], 12, base + Vector3(0, 0.02, 0))
	for k in 5:
		var a2 := TAU * k / 5.0 + 0.3
		var o2 := Vector3(cos(a2), 0, sin(a2))
		sm.cyl(m_bark(), base + o2 * 0.55 + Vector3(0, 0.08, 0), base + o2 * 0.05 + Vector3(0, 0.34, 0), 0.07, 0.055, 7)
	var apex := base + Vector3(0, 1.75, 0)
	for k in 3:
		var a3 := TAU * k / 3.0 + 0.9
		var o3 := Vector3(cos(a3), 0, sin(a3))
		bt.cyl(m_timber(), base + o3 * 0.95 - Vector3(0, 0.1, 0), apex - o3 * 0.06 + Vector3(0, 0.1, 0), 0.035, 0.03, 6, true)
	sm.cyl(Settlement.m_iron(), apex, base + Vector3(0, 1.02, 0), 0.008, 0.008, 4, false)
	_lathe(sm, m_gun(), "pot", [Vector2(0.0, 0), Vector2(0.16, 0.03), Vector2(0.23, 0.14), Vector2(0.2, 0.27), Vector2(0.22, 0.31), Vector2(0.18, 0.31)], 12, base + Vector3(0, 0.7, 0))
	isl._campfire(to_isl * (base + Vector3(0, 0.18, 0)))
	col_post(base - Vector3(0, 0.1, 0), 0.75, 0.7)


func musket(foot: Vector3, muzzle: Vector3) -> void:
	var d := muzzle - foot
	var stock := foot + d * 0.38
	sm.beam(m_plank(), foot, stock, 0.05, 0.11)
	sm.beam(m_timber(), stock, foot + d * 0.82, 0.04, 0.05)
	sm.cyl(m_gun(), stock, muzzle, 0.018, 0.015, 6)


## Giá súng: hai khung chữ A đỡ thanh ngang, năm khẩu dựng tựa.
func musket_rack(at: Vector2, face: Vector2) -> void:
	isl.tag("musket_rack")
	var yaw := yaw_of(face)
	var bs := Basis(Vector3.UP, yaw)
	var base := p3(at)
	for s: float in [-1.0, 1.0]:
		var x := s * 0.85
		for t: float in [-1.0, 1.0]:
			bt.beam(m_timber(), base + bs * Vector3(x, -0.05, t * 0.34), base + bs * Vector3(x, 1.05, 0), 0.07, 0.07)
	bt.beam(m_timber(), base + bs * Vector3(-0.95, 1.02, 0), base + bs * Vector3(0.95, 1.02, 0), 0.09, 0.09)
	for i in 5:
		var x2 := -0.62 + i * 0.31
		musket(base + bs * Vector3(x2, 0.02, 0.42), base + bs * Vector3(x2, 1.45, -0.08))
	col_box(base + Vector3(0, 0.6, 0), Vector3(1.95, 1.2, 0.75), yaw)


func barrel_shape(b: GeoKit.Batch, base: Vector3, s := 1.0, lying := Basis()) -> void:
	var prof: Array = [Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.33, 0.2), Vector2(0.355, 0.45), Vector2(0.33, 0.7), Vector2(0.27, 0.9), Vector2(0.24, 0.9), Vector2(0.24, 0.86), Vector2(0.0, 0.86)]
	_lathe(b, m_timber(), "barrel", prof, 14, base, Vector3.ONE * s, lying)
	for e: Array in [[0.1, 0.302], [0.27, 0.343], [0.63, 0.343], [0.8, 0.302]]:
		var y := float(e[0])
		var r := float(e[1]) + 0.008
		_lathe(sm, Settlement.m_iron(), "hoop%.2f" % y, [Vector2(r - 0.004, y - 0.025), Vector2(r, y), Vector2(r - 0.004, y + 0.025)], 14, base, Vector3.ONE * s, lying)


func barrel(at: Vector2, s := 1.0) -> void:
	isl.tag("barrel")
	var base := p3(at, -0.02)
	barrel_shape(bt, base, s)
	col_post(base, 0.36 * s, 0.92 * s)


func crate_shape(base: Vector3, yaw: float, s := 0.75) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var c := base + Vector3(0, s * 0.5, 0)
	bt.box(m_plank(), Vector3.ONE * (s - 0.05), Transform3D(bs, c), 0.015)
	var h := s * 0.5 - 0.035
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			sm.box(m_timber(), Vector3(0.08, s, 0.08), Transform3D(bs, c + bs * Vector3(a * h, 0, b * h)), 0.01)
			sm.box(m_timber(), Vector3(s, 0.08, 0.08), Transform3D(bs, c + bs * Vector3(0, a * h, b * h)), 0.01)
			sm.box(m_timber(), Vector3(0.08, 0.08, s), Transform3D(bs, c + bs * Vector3(a * h, b * h, 0)), 0.01)


## Chồng hàng: hai thùng gỗ dưới, một trên, một thùng rượu bên cạnh. Đủ cao để nấp.
func stack(at: Vector2, yaw: float) -> void:
	isl.tag("stack")
	var bs := Basis(Vector3.UP, yaw)
	var base := p3(at, -0.04)
	crate_shape(base + bs * Vector3(-0.42, 0, 0), yaw + 0.04, 0.82)
	crate_shape(base + bs * Vector3(0.44, 0, 0.03), yaw - 0.09, 0.8)
	crate_shape(base + bs * Vector3(-0.05, 0.81, 0), yaw + 0.3, 0.62)
	barrel_shape(bt, base + bs * Vector3(1.22, 0, -0.05))
	col_box(base + bs * Vector3(0, 0.72, 0), Vector3(1.75, 1.45, 0.86), yaw)
	col_post(base + bs * Vector3(1.22, 0, -0.05), 0.36, 0.92)


func sack_one(at: Vector3, r: float) -> void:
	var burlap := GeoKit.flat("outpost_burlap", Color(0.56, 0.47, 0.31), 1.0)
	_lathe(sm, burlap, "sack", [Vector2(0.0, 0), Vector2(0.95, 0.06), Vector2(1.0, 0.7), Vector2(0.72, 1.3), Vector2(0.2, 1.62), Vector2(0.3, 1.82), Vector2(0.0, 1.85)], 9,
		at, Vector3(r, r, r), Basis(Vector3.UP, rng.randf() * TAU))


func sacks(at: Vector2) -> void:
	isl.tag("sacks")
	for o: Vector2 in [Vector2(0, 0), Vector2(0.55, 0.12), Vector2(0.2, -0.5)]:
		sack_one(p3(at + o, -0.02), rng.randf_range(0.28, 0.33))
	col_post(p3(at + Vector2(0.25, -0.12), -0.05), 0.6, 0.6)


## Chồng đạn pháo hình chóp.
func balls(at: Vector2, yaw := 0.0) -> void:
	isl.tag("balls")
	var bs := Basis(Vector3.UP, yaw)
	var base := p3(at)
	var r := 0.13
	var prof: Array = []
	for i in 7:
		var a := -PI * 0.5 + PI * i / 6.0
		prof.append(Vector2(cos(a) * r, sin(a) * r))
	for layer in 3:
		var n := 3 - layer
		for i in n:
			for j in n:
				var off := Vector3((i - (n - 1) * 0.5) * r * 2.0, r + layer * r * 1.55, (j - (n - 1) * 0.5) * r * 2.0)
				_lathe(sm, m_gun(), "ball", prof, 9, base + bs * off)
	for s: float in [-1.0, 1.0]:
		_bx(sm, m_timber(), base, bs, Vector3(s * 0.43, 0.05, 0), Vector3(0.08, 0.1, 0.94))
		_bx(sm, m_timber(), base, bs, Vector3(0, 0.05, s * 0.43), Vector3(0.94, 0.1, 0.08))
	col_box(base + Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.9), yaw)


## Thùng thuốc súng: thùng nhỏ sơn đai đỏ.
func kegs(at: Vector2, n := 3) -> void:
	isl.tag("kegs")
	var red := GeoKit.flat("outpost_red", Color(0.48, 0.09, 0.06), 0.8)
	for i in n:
		var o: Vector2 = [Vector2(0, 0), Vector2(0.52, 0.06), Vector2(0.24, 0.48), Vector2(-0.5, 0.2)][i % 4]
		var base := p3(at + o, -0.02)
		barrel_shape(bt, base, 0.68)
		_lathe(sm, red, "kegband", [Vector2(0.245, 0.27), Vector2(0.252, 0.33), Vector2(0.245, 0.39)], 14, base)
		col_post(base, 0.26, 0.66)


## Pháo nòng gang trên giá gỗ bốn bánh, chĩa theo `dir`. y tính theo mặt đất tại `at`.
func cannon(at: Vector2, dir: Vector2, y_off := 0.0) -> void:
	isl.tag("cannon")
	var yaw := yaw_of(dir)
	cannon_shape(p3(at, y_off), yaw)
	col_box(p3(at, y_off + 0.55), Vector3(1.15, 1.15, 2.1), yaw)


func cannon_shape(base: Vector3, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var prof: Array = [Vector2(0.0, -0.12), Vector2(0.07, -0.1), Vector2(0.06, 0.0), Vector2(0.2, 0.03), Vector2(0.235, 0.1), Vector2(0.235, 0.16), Vector2(0.21, 0.2),
		Vector2(0.195, 0.75), Vector2(0.215, 0.78), Vector2(0.215, 0.83), Vector2(0.17, 0.86), Vector2(0.135, 1.95), Vector2(0.165, 2.0), Vector2(0.17, 2.12), Vector2(0.075, 2.14), Vector2(0.075, 2.0)]
	var tilt := bs * Basis(Vector3.RIGHT, PI * 0.5 - 0.04)
	TownProps.put(bt, m_gun(), TownProps.lathe("outpost_cannon", prof, 12), Transform3D(tilt, base + bs * Vector3(0, 0.72, -0.85)))
	for s: float in [-1.0, 1.0]:
		_bx(bt, m_plank(), base, bs, Vector3(s * 0.3, 0.42, -0.1), Vector3(0.13, 0.32, 1.45))
		_bx(bt, m_plank(), base, bs, Vector3(s * 0.3, 0.64, 0.2), Vector3(0.13, 0.16, 0.6))
		_bx(sm, Settlement.m_iron(), base, bs, Vector3(s * 0.3, 0.75, 0.2), Vector3(0.15, 0.05, 0.22))
		for z: float in [-0.62, 0.48]:
			var r := 0.24 if z > 0.0 else 0.2
			var c := base + bs * Vector3(s * 0.46, r, z)
			bt.cyl(m_timber(), c - bs.x * 0.06, c + bs.x * 0.06, r, r, 12, true)
			sm.cyl(Settlement.m_iron(), c - bs.x * 0.085, c + bs.x * 0.085, 0.05, 0.05, 8, true)
	for z2: float in [-0.62, 0.48]:
		bt.cyl(m_timber(), base + bs * Vector3(-0.46, 0.24, z2), base + bs * Vector3(0.46, 0.24, z2), 0.065, 0.065, 8)
	_bx(bt, m_plank(), base, bs, Vector3(0, 0.34, -0.15), Vector3(0.55, 0.09, 1.2))


## Đá vụn, rơm, xương, chai vỡ vương vãi cho nền đỡ trơ. Chỉ để nhìn.
func clutter(center: Vector2, r0: float, r1: float, n: int) -> void:
	var straw := GeoKit.flat("outpost_straw", Color(0.66, 0.55, 0.27), 1.0)
	for i in n:
		var a := rng.randf() * TAU
		var q := center + Vector2(cos(a), sin(a)) * rng.randf_range(r0, r1)
		var base := p3(q)
		var kind := rng.randi() % 10
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		if kind < 5:
			var s := rng.randf_range(0.05, 0.14)
			sm.mesh(GeoKit.rock_mesh(i, true), Transform3D(turn.scaled(Vector3(s, s * 0.6, s)), base + Vector3(0, s * 0.2, 0)), Settlement.m_rock())
		elif kind < 8:
			for k in 4:
				var t := turn * Basis(Vector3.UP, rng.randf_range(-0.7, 0.7))
				sm.box(straw, Vector3(0.012, 0.012, rng.randf_range(0.2, 0.42)), Transform3D(t, base + Vector3(rng.randf_range(-0.12, 0.12), 0.015, rng.randf_range(-0.12, 0.12))), 0.0)
		elif kind == 8:
			sm.cyl(m_bone(), base + Vector3(0, 0.03, 0), base + turn * Vector3(0.24, 0.03, 0), 0.022, 0.018, 6)
		else:
			sm.cyl(m_bark(), base + Vector3(0, 0.05, 0), base + turn * Vector3(rng.randf_range(0.3, 0.7), 0.06, 0), 0.045, 0.035, 6)


## Mái bạt bốn cọc che kho hàng.
func awning(at: Vector2, yaw: float, W: float, D: float, ci: int) -> void:
	isl.tag("awning")
	var bs := Basis(Vector3.UP, yaw)
	var y := y_of(at)
	var tops: Array = []
	for t: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			var o := bs * Vector3(sx * W * 0.5, 0, t * D * 0.5)
			var q := at + Vector2(o.x, o.z)
			var top := Vector3(q.x, y + (2.25 if t > 0.0 else 1.85), q.y)
			bt.cyl(m_bark(), p3(q, -0.3), top + Vector3(0, 0.1, 0), 0.07, 0.055, 7, true)
			col_post(p3(q, -0.1), 0.08, 2.2)
			tops.append(top)
	var g := TownProps.Geo.new()
	var mid: Vector3 = ((tops[0] as Vector3) + (tops[3] as Vector3)) * 0.5 - Vector3(0, 0.14, 0)
	for e: Array in [[0, 1], [1, 3], [3, 2], [2, 0]]:
		var a: Vector3 = tops[e[0]]
		var b: Vector3 = tops[e[1]]
		var n := (b - a).cross(mid - a).normalized()
		if n.y < 0.0:
			n = -n
		g.tri(a, b, mid, n, n, n, Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1))
		bt.beam(m_timber(), a, b, 0.05, 0.05)
	TownProps.put(bt, m_cloth(ci), [g.v, g.n, g.uv], Transform3D.IDENTITY)


## Giá phơi cá, thịt khô.
func meat_rack(at: Vector2, yaw: float) -> void:
	isl.tag("meat_rack")
	var bs := Basis(Vector3.UP, yaw)
	var base := p3(at)
	var fish := GeoKit.flat("outpost_fish", Color(0.55, 0.36, 0.24), 0.7)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			bt.beam(m_timber(), base + bs * Vector3(s * 0.95, -0.1, t * 0.35), base + bs * Vector3(s * 0.95, 1.7, 0), 0.07, 0.07)
	bt.beam(m_bark(), base + bs * Vector3(-1.1, 1.66, 0), base + bs * Vector3(1.1, 1.66, 0), 0.08, 0.08)
	for i in 8:
		var top := base + bs * Vector3(-0.77 + i * 0.22, 1.63, 0)
		var ln := rng.randf_range(0.28, 0.46)
		sm.cyl(Settlement.m_rope(), top, top - Vector3(0, 0.12, 0), 0.006, 0.006, 4, false)
		sm.cyl(fish, top - Vector3(0, 0.12, 0), top - Vector3(0, 0.12 + ln * 0.5, 0), 0.015, 0.055, 6, false)
		sm.cyl(fish, top - Vector3(0, 0.12 + ln * 0.5, 0), top - Vector3(0, 0.12 + ln, 0), 0.055, 0.008, 6, false)
	col_box(base + Vector3(0, 0.85, 0), Vector3(2.1, 1.7, 0.6), yaw)


## Võng mắc giữa hai cọc.
func hammock(at: Vector2, yaw: float, ci: int) -> void:
	isl.tag("hammock")
	var bs := Basis(Vector3.UP, yaw)
	var base := p3(at)
	for s: float in [-1.0, 1.0]:
		var q := bs * Vector3(s * 1.45, 0, 0)
		var f := p3(at + Vector2(q.x, q.z), -0.3)
		bt.cyl(m_bark(), f, Vector3(f.x, base.y + 1.35, f.z), 0.09, 0.075, 7, true)
		col_post(f, 0.1, 1.6)
		sm.cyl(Settlement.m_rope(), base + bs * Vector3(s * 1.45, 1.2, 0), base + bs * Vector3(s * 1.0, 0.78, 0), 0.014, 0.014, 4, false)
	var prev := Vector3(-1.0, 0.78, 0)
	for i in 8:
		var u := (i + 1) / 8.0
		var cur := Vector3(-1.0 + 2.0 * u, 0.78 - sin(PI * u) * 0.3, 0)
		var d := cur - prev
		sm.box(m_cloth(ci), Vector3(d.length() + 0.02, 0.03, 0.55 + 0.2 * sin(PI * (u - 0.0625))), Transform3D(bs * Basis(Vector3.BACK, atan2(d.y, d.x)), base + bs * ((prev + cur) * 0.5)), 0.008)
		prev = cur
	col_box(base + Vector3(0, 0.55, 0), Vector3(2.0, 0.5, 0.7), yaw)


## Xe kéo hai bánh chở thùng.
func cart(at: Vector2, yaw: float) -> void:
	isl.tag("cart")
	var bs := Basis(Vector3.UP, yaw)
	var base := p3(at)
	_bx(bt, m_plank(), base, bs, Vector3(0, 0.66, 0), Vector3(1.1, 0.08, 1.9))
	for s: float in [-1.0, 1.0]:
		_bx(bt, m_timber(), base, bs, Vector3(s * 0.56, 0.86, 0), Vector3(0.07, 0.34, 1.9))
		var c := base + bs * Vector3(s * 0.7, 0.52, -0.15)
		for k in 14:
			var a := TAU * k / 14.0
			var b := TAU * (k + 1) / 14.0
			bt.beam(m_timber(), c + bs * Vector3(0, sin(a) * 0.5, cos(a) * 0.5), c + bs * Vector3(0, sin(b) * 0.5, cos(b) * 0.5), 0.09, 0.07)
		for k in 4:
			var a2 := PI * k / 4.0
			var d := bs * Vector3(0, sin(a2) * 0.48, cos(a2) * 0.48)
			sm.cyl(m_plank(), c - d, c + d, 0.025, 0.025, 5)
		bt.beam(m_timber(), base + bs * Vector3(s * 0.45, 0.62, 0.9), base + bs * Vector3(s * 0.4, 0.06, 2.3), 0.08, 0.08)
	bt.cyl(m_timber(), base + bs * Vector3(-0.72, 0.52, -0.15), base + bs * Vector3(0.72, 0.52, -0.15), 0.05, 0.05, 8)
	barrel_shape(bt, base + bs * Vector3(-0.22, 0.7, -0.45), 0.72)
	crate_shape(base + bs * Vector3(0.18, 0.7, 0.35), yaw + 0.2, 0.55)
	col_box(base + bs * Vector3(0, 0.7, 0.1), Vector3(1.55, 1.3, 2.2), yaw)


## Đá mài trên giá, có chậu nước.
func grindstone(at: Vector2, yaw: float) -> void:
	isl.tag("grindstone")
	var bs := Basis(Vector3.UP, yaw)
	var base := p3(at)
	var c := base + Vector3(0, 0.6, 0)
	bt.cyl(Settlement.m_rock(), c - bs.z * 0.07, c + bs.z * 0.07, 0.32, 0.32, 16, true)
	sm.cyl(Settlement.m_iron(), c - bs.z * 0.25, c + bs.z * 0.25, 0.025, 0.025, 6)
	sm.beam(Settlement.m_iron(), c + bs.z * 0.25, c + bs * Vector3(0.12, -0.14, 0.25), 0.03, 0.03)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			bt.beam(m_timber(), base + bs * Vector3(s * 0.4, -0.05, t * 0.2), base + bs * Vector3(s * 0.08, 0.62, t * 0.18), 0.07, 0.07)
	bucket(base + bs * Vector3(0.62, 0, 0.1))
	col_box(base + Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 0.55), yaw)


func bucket(base: Vector3) -> void:
	_lathe(sm, m_timber(), "bucket", [Vector2(0.0, 0), Vector2(0.14, 0), Vector2(0.18, 0.32), Vector2(0.15, 0.32), Vector2(0.13, 0.26), Vector2(0.0, 0.26)], 10, base)
	_lathe(sm, Settlement.m_iron(), "buckethoop", [Vector2(0.155, 0.08), Vector2(0.166, 0.11), Vector2(0.163, 0.14)], 10, base)
