class_name SalvageKit
extends RefCounted
## Hàng trôi sau khi tàu chìm và rương dưới đáy biển (AH13). Kiểu Âu thế kỷ 17–18, đúng tỉ lệ người:
## rương gỗ sồi đai sắt nắp vòm có khoá (rộng 0,95 m), thùng rượu ghép nan (dài 0,9 m), kiện hàng bọc vải bố buộc dây,
## bó ván, xà gãy kéo theo mảnh buồm. Hình dựng một lần, dùng chung. Trôi: float_step() cho nổi theo sóng, chìm một phần.

const KINDS := ["chest", "barrel", "bale", "planks", "sail"]  # no-tr
## Chìm bao nhiêu: khoảng (m) từ mặt nước tới gốc toạ độ của món đồ (dương = gốc nằm dưới mặt nước).
const DRAFT := {"chest": 0.36, "barrel": 0.04, "bale": 0.10, "planks": 0.04, "sail": 0.05, "keg": 0.03, "board": 0.02}
## Nửa cỡ để lấy độ dốc mặt sóng.
const SPAN := {"chest": 0.5, "barrel": 0.5, "bale": 0.5, "planks": 1.1, "sail": 1.4, "keg": 0.3, "board": 0.8}
const CHEST_W := 0.95
const CHEST_D := 0.58
const CHEST_H := 0.42

const OAK := Color(0.47, 0.33, 0.20)
const OAK2 := Color(0.40, 0.28, 0.17)
const PINE := Color(0.60, 0.46, 0.30)
const IRON := Color(0.17, 0.16, 0.16)
const BRASS := Color(0.78, 0.58, 0.24)
const BURLAP := Color(0.62, 0.52, 0.36)
const HEMP := Color(0.58, 0.47, 0.29)
const CANVAS := Color(0.80, 0.75, 0.62)

static var _m := {}
static var _mats := {}


## Bộ gom đỉnh: vị trí, pháp tuyến, màu (a = chất liệu), uv mét.
class Kit:
	const WOOD := 1.0
	const FE := 0.8
	const BR := 0.6
	const CLOTH := 0.4
	const ROPE := 0.2
	var st := SurfaceTool.new()
	var rng := RandomNumberGenerator.new()

	func _init(sd := 1) -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		rng.seed = sd

	func v(p: Vector3, n: Vector3, c: Color, uv: Vector2) -> void:
		st.set_normal(n)
		st.set_color(c)
		st.set_uv(uv)
		st.add_vertex(p)

	func quad(p: Array, n: Vector3, c: Color, uv: Array) -> void:
		for i: int in [0, 1, 2, 0, 2, 3]:
			v(p[i], n, c, uv[i])

	func tone(c: Color, k := 0.12) -> Color:
		var f := rng.randf_range(1.0 - k, 1.0 + k)
		return Color(c.r * f, c.g * f, c.b * f)

	## Hộp vát cạnh: u dọc cạnh dài nhất.
	func box(size: Vector3, xf: Transform3D, col: Color, id: float, bv := 0.008) -> void:
		var h := size * 0.5
		bv = minf(bv, minf(h.x, minf(h.y, h.z)) * 0.6)
		var c := Color(col.r, col.g, col.b, id)
		var e := Color(col.r * 1.12, col.g * 1.12, col.b * 1.12, id)
		var o := Vector2(rng.randf(), rng.randf()) * 3.0
		var long := 0 if size.x >= size.y and size.x >= size.z else (1 if size.y >= size.z else 2)
		var ax := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
		for i in 3:
			var u := (i + 1) % 3
			var w := (i + 2) % 3
			for s: float in [1.0, -1.0]:
				var pts: Array = []
				var uvs: Array = []
				for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var p: Vector3 = ax[i] * h[i] * s + ax[u] * (h[u] - bv) * q.x + ax[w] * (h[w] - bv) * q.y
					pts.append(xf * p)
					uvs.append(o + (Vector2(p[long], p[u if u != long else w]) if i != long else Vector2(p[u], p[w])))
				quad(pts, (xf.basis * (ax[i] * s)).normalized(), c, uvs)
			# Cạnh vát chạy dọc trục i.
			for su: float in [1.0, -1.0]:
				for sw: float in [1.0, -1.0]:
					var a: Vector3 = ax[u] * h[u] * su + ax[w] * (h[w] - bv) * sw
					var b: Vector3 = ax[u] * (h[u] - bv) * su + ax[w] * h[w] * sw
					var l: Vector3 = ax[i] * (h[i] - bv)
					quad([xf * (a - l), xf * (a + l), xf * (b + l), xf * (b - l)], (xf.basis * (ax[u] * su + ax[w] * sw)).normalized(), e,
						[o, o + Vector2(size[i], 0), o + Vector2(size[i], bv), o + Vector2(0, bv)])

	func tube(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, id: float, seg := 8, caps := false) -> void:
		var y := (b - a)
		var ln := y.length()
		if ln < 1e-5:
			return
		y /= ln
		var x := y.cross(Vector3.UP)
		if x.length() < 0.05:
			x = y.cross(Vector3.RIGHT)
		x = x.normalized()
		var z := x.cross(y)
		var c := Color(col.r, col.g, col.b, id)
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var d0 := x * cos(a0) + z * sin(a0)
			var d1 := x * cos(a1) + z * sin(a1)
			var u0 := float(i) / seg * TAU * r0
			var u1 := float(i + 1) / seg * TAU * r0
			for q: Array in [[a + d0 * r0, d0, Vector2(0, u0)], [b + d0 * r1, d0, Vector2(ln, u0)], [b + d1 * r1, d1, Vector2(ln, u1)], [a + d0 * r0, d0, Vector2(0, u0)], [b + d1 * r1, d1, Vector2(ln, u1)], [a + d1 * r0, d1, Vector2(0, u1)]]:
				v(q[0], q[1], c, q[2])
			if caps:
				for q2: Array in [[a, -y], [b, y]]:
					var r := r0 if q2[0] == a else r1
					v(q2[0], q2[1], c, Vector2.ZERO)
					v((q2[0] as Vector3) + d0 * r, q2[1], c, Vector2(d0.x, d0.z) * r)
					v((q2[0] as Vector3) + d1 * r, q2[1], c, Vector2(d1.x, d1.z) * r)

	## Dây thừng / thanh sắt uốn theo đường điểm.
	func rope(pts: Array, r: float, col: Color, id: float, seg := 6, closed := false) -> void:
		var n := pts.size()
		for i in (n if closed else n - 1):
			tube(pts[i], pts[(i + 1) % n], r, r, col, id, seg)

	func rivet(p: Vector3, n: Vector3, r := 0.011) -> void:
		tube(p - n * 0.004, p + n * 0.006, r, r * 0.55, Color(0.24, 0.22, 0.21), FE, 6, true)

	func done() -> ArrayMesh:
		st.index()
		st.generate_tangents()
		return st.commit()


static func mat(slime := 0.0, line := -10.0, wet := 1.0) -> ShaderMaterial:
	var key := "%.2f_%.2f_%.2f" % [slime, line, wet]
	if _mats.has(key):
		return _mats[key]
	var src := ShipBuilder._detail_mat() as ShaderMaterial
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/salvage.gdshader")
	m.set_shader_parameter("noise", src.get_shader_parameter("noise"))
	m.set_shader_parameter("grain", load("res://assets/polyhaven/hull_detail.jpg"))
	m.set_shader_parameter("grain_n", load("res://assets/polyhaven/hull_normal.jpg"))
	m.set_shader_parameter("caustic", DiveSite.caustic_tex())
	m.set_shader_parameter("slime", slime)
	m.set_shader_parameter("line", line)
	m.set_shader_parameter("wet", wet)
	_mats[key] = m
	return m


static func mesh(key: String) -> ArrayMesh:
	if not _m.has(key):
		match key:
			"chest_body": _m[key] = _chest_body()
			"chest_lid": _m[key] = _chest_lid()
			"coins": _m[key] = _coins()
			"barrel": _m[key] = _barrel(0.90, 0.24, 0.315)
			"keg": _m[key] = _barrel(0.46, 0.13, 0.17)
			"bale": _m[key] = _bale()
			"planks": _m[key] = _planks()
			"board": _m[key] = _board()
			"sail": _m[key] = _sail()
	return _m[key]


static func _part(key: String, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = key
	mi.mesh = mesh(key)
	mi.material_override = m
	return mi


# ---------- Món đồ ----------

## Rương đứng, gốc ở giữa đáy. Nắp là node riêng "Lid" quay quanh bản lề phía sau.
static func chest(slime := 0.0, line := -10.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Chest"
	n.set_meta("chest", {"w": CHEST_W, "d": CHEST_D, "h": CHEST_H})
	var m := mat(slime, line)
	n.add_child(_part("chest_body", m))
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, CHEST_H, -CHEST_D * 0.5)
	lid.add_child(_part("chest_lid", m))
	n.add_child(lid)
	return n


## Rương đáy biển: nghiêng, vùi một phần trong cát, rong và hà bám.
static func sunken_chest(opened := false) -> Node3D:
	var n := chest(0.75)
	if opened:
		(n.get_node("Lid") as Node3D).rotation.x = -1.75
	return n


## Mở nắp tại chỗ (thay cho việc rương biến mất): nắp bật lên, vàng loé, rồi vàng hết, rương rỗng nằm lại.
static func open_chest(n: Node3D) -> void:
	var lid := n.get_node_or_null("Lid") as Node3D
	if lid == null:
		n.queue_free()
		return
	var c := _part("coins", _gold_mat())
	c.position = Vector3(0, CHEST_H - 0.10, 0)
	n.add_child(c)
	for l: Node in n.find_children("*", "OmniLight3D", true, false):
		var t2 := n.create_tween()
		t2.tween_property(l, "light_energy", 0.0, 2.2)
		t2.tween_callback(l.queue_free)
	var t := n.create_tween()
	t.tween_property(lid, "rotation:x", -1.75, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.5)
	t.tween_property(c, "scale", Vector3(0.9, 0.05, 0.9), 0.9)
	t.tween_callback(c.queue_free)


static func _gold_mat() -> Material:
	return GeoKit.flat("sea_gold", Color(0.95, 0.72, 0.25), 0.3, 0.9)


## Một món hàng trôi cùng vài mảnh vụn quanh nó. Trả node cha; float_step() lo cho từng món.
static func flotsam(kind: String, sd: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var root := Node3D.new()
	root.name = "Flotsam_" + kind
	root.add_to_group("flotsam")     # Ocean: nước quanh món hàng vẫn là nước sâu, phần chìm không bị bọt bờ tô trắng
	_add_piece(root, kind, Vector3.ZERO, rng)
	var extra: Array = ["board", "keg", "board", "board"]
	for i in rng.randi_range(1, 3):
		var a := rng.randf() * TAU
		_add_piece(root, extra[rng.randi() % extra.size()], Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.7, 3.0), rng)
	return root


static func _add_piece(root: Node3D, kind: String, at: Vector3, rng: RandomNumberGenerator) -> void:
	var n: Node3D
	var line := float(DRAFT[kind])
	if kind == "chest":
		n = chest(0.0, line)
	else:
		n = Node3D.new()
		n.add_child(_part(kind, mat(0.0, line, 0.75)))
	n.name = kind
	n.position = at
	n.set_meta("kind", kind)
	n.set_meta("yaw", rng.randf() * TAU)
	n.set_meta("spin", rng.randf_range(-0.12, 0.12))
	n.set_meta("seed", rng.randf() * 20.0)
	n.set_meta("roll", rng.randf_range(-0.35, 0.35) if kind in ["barrel", "keg"] else 0.0)
	root.add_child(n)


## Nổi theo sóng: chìm đúng phần của nó, nghiêng theo mặt sóng (trễ một nhịp vì có quán tính), xoay chậm, thùng lăn quanh trục.
static func float_step(root: Node3D, delta: float) -> void:
	root.global_position.y = 0.0
	root.rotation = Vector3.ZERO
	for c: Node in root.get_children():
		if not c.has_meta("kind"):
			continue
		var n := c as Node3D
		var kind: String = n.get_meta("kind")
		var p := n.global_position
		var s := float(SPAN[kind])
		var h := Waves.height(p.x, p.z)
		var nx := (Waves.height(p.x - s, p.z) - Waves.height(p.x + s, p.z)) / (2.0 * s)
		var nz := (Waves.height(p.x, p.z - s) - Waves.height(p.x, p.z + s)) / (2.0 * s)
		var up := Vector3(nx, 1.0, nz).normalized()
		var sd: float = n.get_meta("seed")
		var t: float = float(n.get_meta("t", 0.0)) + delta
		n.set_meta("t", t)
		var yaw: float = float(n.get_meta("yaw")) + float(n.get_meta("spin")) * delta
		n.set_meta("yaw", yaw)
		# Lắc riêng: vật ngắn lắc nhanh hơn vật dài.
		var w := 2.1 / sqrt(s)
		up = (up + Vector3(sin(t * w + sd), 0, cos(t * w * 0.83 + sd * 1.7)) * 0.055 / sqrt(s)).normalized()
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		var b := Basis.looking_at((fwd - up * fwd.dot(up)).normalized(), up, true)
		if kind in ["barrel", "keg"]:
			b = b * Basis(Vector3.RIGHT, float(n.get_meta("roll")) + sin(t * 0.9 + sd) * 0.35)
		var y := h - float(DRAFT[kind]) + sin(t * w * 1.1 + sd) * 0.02
		var first := not n.has_meta("live")
		n.set_meta("live", true)
		n.global_position.y = y          # sóng dài hơn món hàng nhiều: đi sát mặt nước, làm trễ là lúc hở lúc chìm nghỉm
		n.global_basis = b if first else n.global_basis.orthonormalized().slerp(b, 1.0 - exp(-5.0 * delta))


# ---------- Rương ----------

static func _chest_body() -> ArrayMesh:
	var k := Kit.new(3)
	var W := CHEST_W
	var D := CHEST_D
	var H := CHEST_H
	var th := 0.028
	# Vách: ba ván ngang mỗi mặt, hở khe nhỏ; lòng rỗng (mở ra thấy bên trong).
	for i in 3:
		var bh := (H - 0.05) / 3.0
		var y := 0.05 + (i + 0.5) * bh
		for s: float in [1.0, -1.0]:
			k.box(Vector3(W, bh - 0.004, th), Transform3D(Basis(), Vector3(0, y, s * (D - th) * 0.5)), k.tone(OAK), Kit.WOOD, 0.006)
			k.box(Vector3(th, bh - 0.004, D - th * 2.0), Transform3D(Basis(), Vector3(s * (W - th) * 0.5, y, 0)), k.tone(OAK2), Kit.WOOD, 0.004)
	k.box(Vector3(W - 0.02, 0.03, D - 0.02), Transform3D(Basis(), Vector3(0, 0.055, 0)), OAK2, Kit.WOOD)
	# Chân đế gờ quanh.
	for s2: float in [1.0, -1.0]:
		k.box(Vector3(W + 0.05, 0.065, 0.045), Transform3D(Basis(), Vector3(0, 0.033, s2 * (D * 0.5 + 0.004))), k.tone(OAK2), Kit.WOOD, 0.012)
		k.box(Vector3(0.045, 0.065, D - 0.03), Transform3D(Basis(), Vector3(s2 * (W * 0.5 + 0.004), 0.033, 0)), k.tone(OAK2), Kit.WOOD, 0.012)
	# Đai sắt đứng có đinh tán, đai ngang mép trên, ke góc.
	for bx: float in [-0.30, 0.0, 0.30]:
		for s3: float in [1.0, -1.0]:
			if bx == 0.0 and s3 > 0.0:
				continue
			k.box(Vector3(0.050, H - 0.07, 0.006), Transform3D(Basis(), Vector3(bx, H * 0.5 + 0.03, s3 * (D * 0.5 + 0.003))), IRON, Kit.FE, 0.002)
			for q in 4:
				k.rivet(Vector3(bx, 0.10 + q * (H - 0.14) / 3.0, s3 * (D * 0.5 + 0.006)), Vector3(0, 0, s3))
	for s4: float in [1.0, -1.0]:
		k.box(Vector3(W + 0.012, 0.034, 0.007), Transform3D(Basis(), Vector3(0, H - 0.017, s4 * (D * 0.5 + 0.003))), IRON, Kit.FE, 0.002)
		k.box(Vector3(0.007, 0.034, D + 0.012), Transform3D(Basis(), Vector3(s4 * (W * 0.5 + 0.003), H - 0.017, 0)), IRON, Kit.FE, 0.002)
		for sz: float in [1.0, -1.0]:
			k.box(Vector3(0.075, H - 0.08, 0.006), Transform3D(Basis(), Vector3(s4 * (W * 0.5 - 0.034), H * 0.5 + 0.03, sz * (D * 0.5 + 0.0035))), IRON, Kit.FE, 0.002)
			k.box(Vector3(0.006, H - 0.08, 0.060), Transform3D(Basis(), Vector3(s4 * (W * 0.5 + 0.0035), H * 0.5 + 0.03, sz * (D * 0.5 - 0.027))), IRON, Kit.FE, 0.002)
			for q2 in 3:
				k.rivet(Vector3(s4 * (W * 0.5 - 0.034), 0.12 + q2 * 0.125, sz * (D * 0.5 + 0.007)), Vector3(0, 0, sz))
		# Quai xách: hai tai và vòng sắt rủ.
		for hz: float in [0.085, -0.085]:
			k.tube(Vector3(s4 * (W * 0.5), 0.29, hz), Vector3(s4 * (W * 0.5 + 0.030), 0.29, hz), 0.014, 0.012, IRON, Kit.FE, 7, true)
		var ring: Array = []
		for q3 in 9:
			var a := PI * q3 / 8.0
			ring.append(Vector3(s4 * (W * 0.5 + 0.024 + 0.010 * sin(a)), 0.29 - sin(a) * 0.085, cos(a) * 0.085))
		k.rope(ring, 0.0085, IRON, Kit.FE, 7)
	# Bản khoá và ổ khoá móc (khoá đồng hình tim).
	k.box(Vector3(0.115, 0.135, 0.008), Transform3D(Basis(), Vector3(0, H - 0.085, D * 0.5 + 0.004)), IRON, Kit.FE, 0.003)
	for sx: float in [1.0, -1.0]:
		for sy: float in [1.0, -1.0]:
			k.rivet(Vector3(sx * 0.044, H - 0.085 + sy * 0.054, D * 0.5 + 0.009), Vector3(0, 0, 1), 0.008)
	k.box(Vector3(0.074, 0.068, 0.028), Transform3D(Basis(), Vector3(0, H - 0.120, D * 0.5 + 0.034)), BRASS, Kit.BR, 0.012)
	var sh: Array = []
	for q4 in 9:
		var a2 := PI * q4 / 8.0
		sh.append(Vector3(cos(a2) * 0.023, H - 0.090 + sin(a2) * 0.038, D * 0.5 + 0.034))
	k.rope(sh, 0.0065, IRON, Kit.FE, 7)
	k.tube(Vector3(0, H - 0.118, D * 0.5 + 0.047), Vector3(0, H - 0.118, D * 0.5 + 0.0495), 0.008, 0.008, Color(0.03, 0.03, 0.03), Kit.FE, 8, true)
	return k.done()


## Nắp vòm: ván cong dọc theo chiều rộng, hai đầu bịt ván, đai sắt ôm qua vòm. Gốc ở bản lề (mép sau).
static func _chest_lid() -> ArrayMesh:
	var k := Kit.new(5)
	var W := CHEST_W
	var D := CHEST_D
	var rise := 0.215
	var off := Vector3(0, 0, D * 0.5)
	var pt := func(t: float, grow: float) -> Vector3:
		# Cung elip từ mép trước (t=0) tới mép sau (t=1).
		var a := PI * t
		return off + Vector3(0, sin(a) * (rise + grow) + 0.012, cos(a) * (D * 0.5 + grow))
	var nr := func(t: float) -> Vector3:
		var a := PI * t
		return Vector3(0, sin(a) / rise, cos(a) / (D * 0.5)).normalized()
	var boards := 7
	for i in boards:
		var col := k.tone(OAK if i % 2 == 0 else OAK2, 0.1)
		var c := Color(col.r, col.g, col.b, Kit.WOOD)
		var o := Vector2(k.rng.randf(), k.rng.randf()) * 3.0
		var t0 := (i + 0.02) / boards
		var t1 := (i + 0.98) / boards
		var sub := 3
		for j in sub:
			var u0 := lerpf(t0, t1, j / float(sub))
			var u1 := lerpf(t0, t1, (j + 1) / float(sub))
			var a: Vector3 = pt.call(u0, 0.0)
			var b: Vector3 = pt.call(u1, 0.0)
			var na: Vector3 = nr.call(u0)
			var nb: Vector3 = nr.call(u1)
			var hx := Vector3(W * 0.5, 0, 0)
			var l0 := o.y + j * 0.035
			var l1 := l0 + 0.035
			for q: Array in [[a - hx, na, Vector2(0, l0)], [b - hx, nb, Vector2(0, l1)], [b + hx, nb, Vector2(W, l1)], [a - hx, na, Vector2(0, l0)], [b + hx, nb, Vector2(W, l1)], [a + hx, na, Vector2(W, l0)]]:
				k.v(q[0], q[1], c, (q[2] as Vector2) + o)
			# Mặt trong.
			var ai := a - na * 0.026
			var bi := b - nb * 0.026
			var ci := Color(c.r * 0.6, c.g * 0.6, c.b * 0.6, Kit.WOOD)
			k.quad([ai - hx, ai + hx, bi + hx, bi - hx], -na, ci, [o, o + Vector2(W, 0), o + Vector2(W, 0.05), o + Vector2(0, 0.05)])
		# Khe giữa hai ván: rãnh tối.
		if i > 0:
			var g: Vector3 = pt.call(float(i) / boards, -0.006)
			k.box(Vector3(W, 0.004, 0.010), Transform3D(Basis(Vector3.RIGHT, atan2((nr.call(float(i) / boards) as Vector3).z, (nr.call(float(i) / boards) as Vector3).y)), g), Color(0.10, 0.07, 0.05), Kit.WOOD, 0.0)
	# Hai đầu vòm.
	for s: float in [1.0, -1.0]:
		var n := 14
		for i2 in n:
			var a2: Vector3 = pt.call(i2 / float(n), -0.002)
			var b2: Vector3 = pt.call((i2 + 1) / float(n), -0.002)
			var base := off + Vector3(0, 0.012, 0)
			for x: float in [W * 0.5 - 0.004, W * 0.5 - 0.030]:
				var pv := Vector3(s * x, 0, 0)
				var nv := Vector3(s if x > W * 0.5 - 0.01 else -s, 0, 0)
				for q2: Vector3 in [base, a2, b2]:
					k.v(q2 + pv, nv, Color(OAK2.r * 0.95, OAK2.g * 0.95, OAK2.b * 0.95, Kit.WOOD), Vector2(q2.z, q2.y))
	# Viền sắt mép nắp.
	for sz: float in [1.0, -1.0]:
		k.box(Vector3(W + 0.014, 0.030, 0.008), Transform3D(Basis(), off + Vector3(0, 0.018, sz * (D * 0.5 + 0.003))), IRON, Kit.FE, 0.002)
	for sx: float in [1.0, -1.0]:
		k.box(Vector3(0.008, 0.030, D + 0.010), Transform3D(Basis(), off + Vector3(sx * (W * 0.5 + 0.002), 0.018, 0)), IRON, Kit.FE, 0.002)
	# Đai ôm vòm, đinh tán.
	for bx: float in [-0.44, -0.30, 0.0, 0.30, 0.44]:
		var wd := 0.050 if absf(bx) < 0.4 else 0.062
		var n2 := 18
		for i3 in n2:
			var u0 := i3 / float(n2)
			var u1 := (i3 + 1) / float(n2)
			var a3: Vector3 = pt.call(u0, 0.006)
			var b3: Vector3 = pt.call(u1, 0.006)
			var mid := (a3 + b3) * 0.5
			var nm: Vector3 = nr.call((u0 + u1) * 0.5)
			k.box(Vector3(wd, 0.006, a3.distance_to(b3) + 0.004), Transform3D(Basis(Vector3.RIGHT, nm, Vector3.RIGHT.cross(nm)), mid + Vector3(bx, 0, 0)), IRON, Kit.FE, 0.0015)
			if i3 % 4 == 2:
				k.rivet(mid + Vector3(bx, 0, 0) + nm * 0.004, nm)
	# Bản lề khoá thò xuống phía trước.
	k.box(Vector3(0.050, 0.120, 0.007), Transform3D(Basis(), off + Vector3(0, -0.030, D * 0.5 + 0.0125)), IRON, Kit.FE, 0.002)
	return k.done()


static func _coins() -> ArrayMesh:
	var k := Kit.new(9)
	for i in 120:
		var p := Vector3(k.rng.randf_range(-0.40, 0.40), 0, k.rng.randf_range(-0.22, 0.22))
		p.y = 0.075 * (1.0 - pow(absf(p.x) / 0.42, 2.0)) * (1.0 - pow(absf(p.z) / 0.25, 2.0)) + k.rng.randf_range(-0.01, 0.01)
		var n := Vector3(k.rng.randf_range(-0.6, 0.6), 1.0, k.rng.randf_range(-0.6, 0.6)).normalized()
		k.tube(p, p + n * 0.004, 0.021, 0.021, BRASS, Kit.BR, 9, true)
	return k.done()


# ---------- Thùng rượu, nằm dọc trục X ----------

static func _barrel(ln: float, r_end: float, r_mid: float) -> ArrayMesh:
	var k := Kit.new(int(ln * 100.0))
	var staves := 20
	var rows := 10
	var rad := func(t: float) -> float: return lerpf(r_end, r_mid, 1.0 - pow(absf(t * 2.0 - 1.0), 2.1))
	for s in staves:
		var col := k.tone(OAK, 0.16)
		var o := Vector2(k.rng.randf(), k.rng.randf()) * 3.0
		for i in rows:
			var t0 := i / float(rows)
			var t1 := (i + 1) / float(rows)
			for half in 2:
				# Mỗi nan gồm hai nửa: giữa nan nhô, mép nan lõm và sẫm thành khe.
				var a0 := TAU * (s + half * 0.5) / staves
				var a1 := TAU * (s + half * 0.5 + 0.5) / staves
				var pts: Array = []
				for q: Array in [[t0, a0, half], [t1, a0, half], [t1, a1, 1 - half], [t0, a1, 1 - half]]:
					var edge: bool = int(q[2]) == 0
					var r: float = float(rad.call(q[0])) - (0.004 if edge else 0.0)
					var d := Vector3(0, cos(q[1]), sin(q[1]))
					var slope: float = (float(rad.call(minf(1.0, float(q[0]) + 0.05))) - float(rad.call(maxf(0.0, float(q[0]) - 0.05)))) / (0.1 * ln)
					var shade := 0.62 if edge else 1.0
					pts.append([Vector3((float(q[0]) - 0.5) * ln, 0, 0) + d * r, (d - Vector3(slope, 0, 0)).normalized(),
						Color(col.r * shade, col.g * shade, col.b * shade, Kit.WOOD), o + Vector2(float(q[0]) * ln, float(q[1]) * r)])
				for idx: int in [0, 1, 2, 0, 2, 3]:
					k.v(pts[idx][0], pts[idx][1], pts[idx][2], pts[idx][3])
	# Hai đáy thùng: ván thụt vào trong miệng, vành ngoài.
	for sx: float in [1.0, -1.0]:
		var x := sx * ln * 0.5
		var n := 28
		for i2 in n:
			var a2 := TAU * i2 / n
			var a3 := TAU * (i2 + 1) / n
			var d0 := Vector3(0, cos(a2), sin(a2))
			var d1 := Vector3(0, cos(a3), sin(a3))
			var rim := Color(OAK2.r, OAK2.g, OAK2.b, Kit.WOOD)
			k.quad([Vector3(x, 0, 0) + d0 * r_end, Vector3(x, 0, 0) + d1 * r_end, Vector3(x, 0, 0) + d1 * (r_end - 0.020), Vector3(x, 0, 0) + d0 * (r_end - 0.020)], Vector3(sx, 0, 0), rim, [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.02), Vector2(0, 0.02)])
			k.quad([Vector3(x, 0, 0) + d0 * (r_end - 0.020), Vector3(x, 0, 0) + d1 * (r_end - 0.020), Vector3(x - sx * 0.030, 0, 0) + d1 * (r_end - 0.020), Vector3(x - sx * 0.030, 0, 0) + d0 * (r_end - 0.020)], -d0, Color(rim.r * 0.7, rim.g * 0.7, rim.b * 0.7, Kit.WOOD), [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.02), Vector2(0, 0.02)])
		var bn := 5
		var ri := r_end - 0.019
		for b in bn:
			# Ván đáy: dải dọc cắt theo hình tròn.
			var z0 := lerpf(-ri, ri, b / float(bn)) + 0.0015
			var z1 := lerpf(-ri, ri, (b + 1) / float(bn)) - 0.0015
			var c3 := k.tone(OAK2, 0.12)
			var cc := Color(c3.r, c3.g, c3.b, Kit.WOOD)
			var o2 := Vector2(k.rng.randf(), k.rng.randf()) * 3.0
			for j in 4:
				var za := lerpf(z0, z1, j / 4.0)
				var zb := lerpf(z0, z1, (j + 1) / 4.0)
				var ha := sqrt(maxf(0.0, ri * ri - za * za))
				var hb := sqrt(maxf(0.0, ri * ri - zb * zb))
				var xx := x - sx * 0.026
				k.quad([Vector3(xx, -ha, za), Vector3(xx, ha, za), Vector3(xx, hb, zb), Vector3(xx, -hb, zb)], Vector3(sx, 0, 0), cc, [o2 + Vector2(-ha, za), o2 + Vector2(ha, za), o2 + Vector2(hb, zb), o2 + Vector2(-hb, zb)])
	# Đai sắt.
	for t: float in [0.03, 0.15, 0.31, 0.69, 0.85, 0.97]:
		var wd := 0.040 * ln / 0.9
		var n3 := 30
		for i4 in n3:
			var a4 := TAU * i4 / n3
			var a5 := TAU * (i4 + 1) / n3
			var xa := (t - 0.5) * ln - wd * 0.5
			var xb := xa + wd
			var ra := float(rad.call(clampf(xa / ln + 0.5, 0.0, 1.0))) + 0.004
			var rb := float(rad.call(clampf(xb / ln + 0.5, 0.0, 1.0))) + 0.004
			var e0 := Vector3(0, cos(a4), sin(a4))
			var e1 := Vector3(0, cos(a5), sin(a5))
			var fe := Color(IRON.r, IRON.g, IRON.b, Kit.FE)
			for q3: Array in [[xa, ra, e0], [xb, rb, e0], [xb, rb, e1], [xa, ra, e0], [xb, rb, e1], [xa, ra, e1]]:
				k.v(Vector3(q3[0], 0, 0) + (q3[2] as Vector3) * float(q3[1]), q3[2], fe, Vector2(float(q3[0]), a4 * ra))
		k.rivet(Vector3((t - 0.5) * ln, float(rad.call(t)) * 0.0 + (float(rad.call(t)) + 0.004) * cos(0.6), (float(rad.call(t)) + 0.004) * sin(0.6)), Vector3(0, cos(0.6), sin(0.6)), 0.009)
	# Nút gỗ ở bụng thùng.
	k.tube(Vector3(0, r_mid - 0.01, 0), Vector3(0, r_mid + 0.022, 0), 0.026, 0.022, PINE, Kit.WOOD, 10, true)
	return k.done()


# ---------- Kiện hàng bọc vải bố ----------

static func _bale() -> ArrayMesh:
	var k := Kit.new(17)
	var H := Vector3(0.47, 0.27, 0.31)
	var nz := FastNoiseLite.new()
	nz.seed = 4
	nz.frequency = 2.4
	nz.fractal_octaves = 3
	var ropes_x := [-0.22, 0.20]
	var surf := func(d: Vector3) -> Vector3:
		# Khối bầu vuông: gần hộp nhưng cạnh tròn, phồng giữa hai dây, thắt lại chỗ dây siết.
		var e := 5.0
		var r := pow(pow(absf(d.x), e) + pow(absf(d.y), e) + pow(absf(d.z), e), -1.0 / e)
		var p := d * r * H
		var pinch := 0.0
		for rx: float in ropes_x:
			pinch = maxf(pinch, exp(-pow((p.x - rx) / 0.045, 2.0)))
		pinch = maxf(pinch, exp(-pow(p.z / 0.045, 2.0)) * 0.9)
		var k2 := 1.0 - 0.055 * pinch + 0.035 * nz.get_noise_3dv(p * 1.3) + 0.012 * sin(p.x * 60.0 + p.y * 25.0) * exp(-pow((absf(p.x) - H.x) / 0.12, 2.0))
		return p * k2
	var n := 16
	for f in 6:
		var a := f / 2
		var s := 1.0 if f % 2 == 0 else -1.0
		var ax := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
		var g: Array = []
		for i in n + 1:
			var row: Array = []
			for j in n + 1:
				var u := tan(lerpf(-1.0, 1.0, i / float(n)) * PI * 0.25)
				var w := tan(lerpf(-1.0, 1.0, j / float(n)) * PI * 0.25)
				var d: Vector3 = (ax[a] * s + ax[(a + 1) % 3] * u + ax[(a + 2) % 3] * w).normalized()
				var p: Vector3 = surf.call(d)
				var t1: Vector3 = (surf.call((d + ax[(a + 1) % 3] * 0.02).normalized()) as Vector3) - p
				var t2: Vector3 = (surf.call((d + ax[(a + 2) % 3] * 0.02).normalized()) as Vector3) - p
				var nn := t1.cross(t2).normalized()
				if nn.dot(d) < 0.0:
					nn = -nn
				var cr := 1.0 - 0.3 * exp(-pow(p.z / 0.05, 2.0)) * 0.6
				row.append([p, nn, Color(BURLAP.r * cr, BURLAP.g * cr, BURLAP.b * cr, Kit.CLOTH), Vector2(p.x + p.y * 0.3, p.z + p.y)])
			g.append(row)
		for i2 in n:
			for j2 in n:
				for q: Array in [g[i2][j2], g[i2 + 1][j2], g[i2 + 1][j2 + 1], g[i2][j2], g[i2 + 1][j2 + 1], g[i2][j2 + 1]]:
					k.v(q[0], q[1], q[2], q[3])
	# Dây: hai vòng ngang, một vòng dọc, nút ở mặt trên.
	for rx2: float in ropes_x:
		var loop: Array = []
		for i3 in 32:
			var an := TAU * i3 / 32.0
			var d2 := Vector3(rx2 / H.x * 0.62, sin(an), cos(an))
			for it in 4:
				# Chỉnh hướng để x của mặt vải đúng bằng vị trí dây.
				var pp: Vector3 = surf.call(d2.normalized())
				d2.x += (rx2 - pp.x) * 1.6
			loop.append((surf.call(d2.normalized()) as Vector3) * 1.018)
		k.rope(loop, 0.013, HEMP, Kit.ROPE, 6, true)
		var kn: Vector3 = (surf.call(Vector3(rx2 / H.x * 0.7, 1.0, 0.0).normalized()) as Vector3) * 1.03
		kn.x = rx2
		k.tube(kn + Vector3(-0.030, 0, 0), kn + Vector3(0.030, 0.004, 0), 0.026, 0.022, HEMP, Kit.ROPE, 7, true)
		k.rope([kn, kn + Vector3(0.05, 0.022, 0.05), kn + Vector3(0.07, 0.006, 0.12), kn + Vector3(0.055, -0.012, 0.17)], 0.009, HEMP, Kit.ROPE, 5)
	var lp: Array = []
	for i5 in 40:
		var an2 := TAU * i5 / 40.0
		lp.append((surf.call(Vector3(cos(an2), sin(an2), 0.0)) as Vector3) * 1.018)
	k.rope(lp, 0.013, HEMP, Kit.ROPE, 6, true)
	return k.done()


# ---------- Bó ván, mảnh ván, xà gãy ----------

static func _planks() -> ArrayMesh:
	var k := Kit.new(23)
	for i in 7:
		var row := i / 3
		var ln := k.rng.randf_range(1.9, 2.5)
		var x := (i % 3 - 1) * 0.205 + (0.08 if row == 1 else 0.0) + (0.1 if row == 2 else 0.0)
		k.box(Vector3(0.19, 0.045, ln), Transform3D(Basis(Vector3.UP, k.rng.randf_range(-0.05, 0.05)), Vector3(x, -0.045 + row * 0.048, k.rng.randf_range(-0.15, 0.15))), k.tone(PINE if i % 2 == 0 else OAK, 0.14), Kit.WOOD, 0.006)
	for z: float in [-0.55, 0.60]:
		for o: float in [0.0, 0.026]:
			k.rope([Vector3(-0.320, -0.078, z + o), Vector3(0.320, -0.078, z + o), Vector3(0.336, -0.02, z + o), Vector3(0.23, 0.092, z + o), Vector3(-0.02, 0.094, z + o), Vector3(-0.17, 0.040, z + o), Vector3(-0.326, 0.010, z + o)], 0.012, HEMP, Kit.ROPE, 6, true)
		k.tube(Vector3(0.05, 0.095, z - 0.01), Vector3(0.05, 0.10, z + 0.045), 0.026, 0.022, HEMP, Kit.ROPE, 7, true)
	return k.done()


static func _board() -> ArrayMesh:
	var k := Kit.new(29)
	var c := k.tone(OAK2, 0.05)
	k.box(Vector3(0.20, 0.045, 1.35), Transform3D(), c, Kit.WOOD, 0.006)
	# Đầu gãy tưa.
	for i in 6:
		var ln := k.rng.randf_range(0.08, 0.30)
		k.box(Vector3(0.030, k.rng.randf_range(0.018, 0.040), ln), Transform3D(Basis(Vector3.UP, k.rng.randf_range(-0.08, 0.08)), Vector3(-0.083 + i * 0.033, k.rng.randf_range(-0.006, 0.006), 0.67 + ln * 0.5)), k.tone(PINE, 0.1), Kit.WOOD, 0.003)
	for z: float in [-0.6, -0.1, 0.45]:
		k.rivet(Vector3(0.05, 0.022, z), Vector3.UP, 0.010)
	return k.done()


## Xà buồm gãy dài 2,6 m, mảnh buồm rách trải là là mặt nước.
static func _sail() -> ArrayMesh:
	var k := Kit.new(37)
	k.tube(Vector3(-1.3, 0.02, 0), Vector3(0.6, 0.03, 0.02), 0.062, 0.075, OAK, Kit.WOOD, 12, true)
	k.tube(Vector3(0.6, 0.03, 0.02), Vector3(1.25, 0.03, 0.03), 0.075, 0.070, OAK, Kit.WOOD, 12)
	for i in 7:
		var a := TAU * i / 7.0
		k.box(Vector3(k.rng.randf_range(0.12, 0.34), 0.026, 0.022), Transform3D(Basis(Vector3.UP, k.rng.randf_range(-0.1, 0.1)), Vector3(1.32, 0.03 + cos(a) * 0.045, 0.03 + sin(a) * 0.045)), PINE, Kit.WOOD, 0.004)
	var nx := 18
	var nz := 14
	var g: Array = []
	var edge: Array = []
	for i2 in nx + 1:
		edge.append(k.rng.randf_range(0.62, 1.0) * (0.75 + 0.25 * sin(i2 * 0.9)))
	for j in nz + 1:
		var row: Array = []
		for i3 in nx + 1:
			var u := i3 / float(nx)
			var t := j / float(nz)
			var ln := 1.75 * float(edge[i3])
			var z := 0.05 + t * ln
			var fold := sin(u * 23.0 + t * 3.0) * 0.022 * (0.4 + t) + sin(u * 9.0 - t * 6.0) * 0.030 * t
			var y := 0.065 * (1.0 - t) * (1.0 - t) + 0.02 + fold - 0.055 * t * t
			row.append(Vector3(lerpf(-1.15, 0.72, u) + sin(t * 5.0 + u * 2.0) * 0.05 * t, y, z))
		g.append(row)
	for j2 in nz:
		for i4 in nx:
			# Vài lỗ đạn, vết rách.
			if (i4 in [5, 6] and j2 in [6, 7]) or (i4 == 13 and j2 > 4):
				continue
			var a2: Vector3 = g[j2][i4]
			var b: Vector3 = g[j2][i4 + 1]
			var c: Vector3 = g[j2 + 1][i4 + 1]
			var d: Vector3 = g[j2 + 1][i4]
			var n := (d - a2).cross(b - a2).normalized()
			if n.y < 0.0:
				n = -n
			var cc := k.tone(CANVAS, 0.03)
			k.quad([a2, b, c, d], n, Color(cc.r, cc.g, cc.b, Kit.CLOTH), [Vector2(a2.x, a2.z), Vector2(b.x, b.z), Vector2(c.x, c.z), Vector2(d.x, d.z)])
	# Dây giằng buộc buồm vào xà, một đoạn dây thả trôi.
	for i5 in 9:
		var x := lerpf(-1.1, 0.68, i5 / 8.0)
		var lp: Array = []
		for q in 8:
			var a3 := TAU * q / 8.0
			lp.append(Vector3(x + 0.01 * q, 0.025 + cos(a3) * 0.084, 0.01 + sin(a3) * 0.084))
		k.rope(lp, 0.008, HEMP, Kit.ROPE, 5, true)
	var tr: Array = []
	for q2 in 14:
		tr.append(Vector3(-1.2 - q2 * 0.06, 0.05 - q2 * 0.003, sin(q2 * 0.8) * 0.12))
	k.rope(tr, 0.011, HEMP, Kit.ROPE, 5)
	return k.done()


static var _oyster: ArrayMesh

## Con trai ngọc há miệng: hai mảnh vỏ gân toả từ bản lề (phía -z), mặt trong xà cừ, thịt trai lót đáy. Rộng ~46 cm.
static func oyster() -> ArrayMesh:
	if _oyster != null:
		return _oyster
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hinge := Vector3(0, 0.03, -0.20)
	for part: Array in [[-1.0, 0.0], [1.0, -0.78]]:
		var up := float(part[0])
		var open := Transform3D(Basis(Vector3.RIGHT, float(part[1])), hinge)
		for inner: bool in [false, true]:
			var g: Array = []
			var n := 26
			var m := 7
			for i in n + 1:
				var a := lerpf(-1.62, 1.62, i / float(n))
				var row: Array = []
				for j in m + 1:
					var t := j / float(m)
					var rib := absf(sin(a * 8.0))
					var r := (0.44 - 0.05 * absf(a)) * t * (1.0 + 0.045 * rib * t)
					# Vỏ lõm như cái đĩa: dày nhất ở giữa, mỏng dần ra mép gợn sóng.
					var dome := 0.105 * sin(PI * minf(1.0, 0.10 + t * 0.90)) + 0.016 * rib * t
					var y := up * (dome - (0.016 if inner else 0.0)) + 0.012 * sin(a * 8.0) * t * t
					row.append([open * Vector3(sin(a) * r, y, cos(a) * r), t, rib])
				g.append(row)
			for i2 in n:
				for j2 in m:
					var q: Array = [g[i2][j2], g[i2 + 1][j2], g[i2 + 1][j2 + 1], g[i2][j2 + 1]]
					for k: int in ([0, 1, 2, 0, 2, 3] if (up > 0.0) == inner else [0, 2, 1, 0, 3, 2]):
						var t2: float = q[k][1]
						var c := Color(0.86, 0.84, 0.88).lerp(Color(0.62, 0.66, 0.78), smoothstep(0.75, 1.0, t2)) if inner else Color(0.46, 0.41, 0.36).lerp(Color(0.66, 0.60, 0.52), 0.5 + 0.5 * sin(t2 * 26.0)) * (0.72 + 0.28 * float(q[k][2]))
						c.a = 0.0
						st.set_color(c)
						st.add_vertex(q[k][0])
	# Thịt trai.
	for i3 in 18:
		var a0 := TAU * i3 / 18.0
		var a1 := TAU * (i3 + 1) / 18.0
		var c0 := Vector3(0, 0.035, 0.02)
		var e0 := Vector3(sin(a0) * 0.155, -0.005 + 0.012 * sin(a0 * 5.0), 0.02 + cos(a0) * 0.125)
		var e1 := Vector3(sin(a1) * 0.155, -0.005 + 0.012 * sin(a1 * 5.0), 0.02 + cos(a1) * 0.125)
		for v: Vector3 in [c0, e1, e0]:
			st.set_color(Color(0.72, 0.56, 0.50, 0.0))
			st.add_vertex(v)
	st.generate_normals()
	_oyster = st.commit()
	return _oyster
