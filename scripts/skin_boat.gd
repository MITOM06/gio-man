class_name SkinBoat
extends Node3D
## Thuyền da của bộ tộc Sao Bắc (AH16), dựng bằng code: khung gỗ bọc da khâu tẩm dầu.
## - "xuong": xuồng một người, mặt sàn kín, mái chèo hai đầu.
## - "thuyen": thuyền lớn hở, khung gỗ lộ bên trong, 6 tay chèo mái dầm + người lái + người phóng lao, buồm da nhỏ.
## Mũi là +Z (người ngồi nhìn về mũi). Mặt nước ở y = 0. Đi theo các điểm trên biển do NorthTribe chọn sẵn
## (đã dò đáy), tránh tàu và thuyền khác; người trên thuyền là Folk của NorthCrowd (đánh trúng, hoảng như dân).

const SPEC := {
	"xuong": {"hl": 2.75, "hb": 0.31, "v": 1.75, "crew": 1},
	"thuyen": {"hl": 4.5, "hb": 0.98, "v": 1.55, "crew": 8},
}
const FLOOR := {"xuong": -0.03, "thuyen": 0.13}      # mặt sàn dưới chân
const SEAT_Y := 0.44            # ván ngồi thuyền lớn
const ROWS := [1.55, 0.35, -0.85]
const PIT := Vector2(-0.52, 0.16)      # lỗ ngồi của xuồng (z sau, z trước)
const SIT_H := 0.47             # mặt ghế của hoạt cảnh ngồi
const HIP := 0.32               # hoạt cảnh ngồi để hông sau gốc người chừng này
const PAD1 := 2.45              # dài mái chèo hai đầu
const PAD2 := 1.50              # dài mái dầm

static var _cache := {}


# ================= Hình =================

static func half(kind: String, z: float) -> float:
	var s: Dictionary = SPEC[kind]
	var t := clampf(absf(z) / float(s["hl"]), 0.0, 1.0)
	if kind == "xuong":
		return float(s["hb"]) * pow(maxf(0.0, 1.0 - pow(t, 2.0)), 0.9) + 0.006
	return float(s["hb"]) * pow(maxf(0.0, 1.0 - pow(t, 3.2)), 0.72) + 0.05


static func sheer(kind: String, z: float) -> float:
	var t := z / float(SPEC[kind]["hl"])
	if kind == "xuong":
		return 0.17 + (0.24 if t > 0.0 else 0.15) * pow(absf(t), 3.2)
	return 0.62 + 0.36 * pow(absf(t), 3.0)


static func keel(kind: String, z: float) -> float:
	var t := absf(z) / float(SPEC[kind]["hl"])
	if kind == "xuong":
		return -0.12 + (0.40 if z > 0.0 else 0.31) * pow(t, 5.0)
	return -0.20 + 0.62 * pow(t, 6.0)


## Mặt cắt nửa vỏ (từ sống lên mép): [x, y].
static func _section(kind: String, z: float) -> Array:
	var b := half(kind, z)
	var k := keel(kind, z)
	var s := sheer(kind, z)
	if kind == "xuong":
		return [Vector2(0, k), Vector2(b * 0.55, k + 0.035), Vector2(b * 0.90, k + (s - k) * 0.42), Vector2(b, s)]
	return [Vector2(0, k), Vector2(b * 0.52, k + 0.02), Vector2(b * 0.70, k + (s - k) * 0.16), Vector2(b * 0.90, k + (s - k) * 0.62), Vector2(b, s)]


static func mesh(kind: String) -> ArrayMesh:
	if not _cache.has(kind):
		var a := build(kind)
		_cache[kind] = commit(a)
	return _cache[kind]


static func has_mesh(kind: String) -> bool:
	return _cache.has(kind)


static func store_mesh(kind: String, parts: Array) -> void:
	if not _cache.has(kind):
		_cache[kind] = commit(parts)


## Phần tính đỉnh (chạy được ở luồng phụ) → [B da, B gỗ].
static func build(kind: String) -> Array:
	var hb := NorthKit.B.new()
	var pb := NorthKit.B.new()
	pb.snow = 0.0
	hb.rng.seed = 5
	pb.rng.seed = 6
	var hl := float(SPEC[kind]["hl"])
	var n := 26
	# --- Vỏ da ---
	for side: float in [-1.0, 1.0]:
		var g: Array = []
		for i in n + 1:
			var z := lerpf(-hl, hl, float(i) / n)
			var row: Array = []
			var acc := 0.0
			var last := Vector2.ZERO
			var sec := _section(kind, z)
			for j in sec.size():
				var q: Vector2 = sec[j]
				if j > 0:
					acc += q.distance_to(last)
				last = q
				# Khung gồ lên dưới lớp da: cứ ~0,45 m một xương ngang.
				var rib := pow(absf(cos(z * PI / 0.46)), 14.0)
				var out := 0.008 * rib * (1.0 if j > 0 and j < sec.size() - 1 else 0.0)
				row.append([Vector3(side * (q.x + out), q.y, z), Vector2(z + 9.0, acc + (0.0 if side > 0.0 else 3.7)), Color(0, 0, rib, 1), 0.0])
			g.append(row)
		_skin(hb, g, func(p: Vector3) -> Vector3: return Vector3(side, -0.5, 0.0))
	if kind == "xuong":
		_kayak_deck(hb, pb, hl)
	else:
		_umiak_frame(hb, pb, hl)
	return [hb, pb]


static func commit(a: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	(a[0] as NorthKit.B).build(m, NorthKit.hide_mat("xuong"))
	(a[1] as NorthKit.B).build(m, NorthKit.prop_mat())
	return m


## Lưới da: pháp tuyến mượt, quay theo hướng `out` cho.
static func _skin(b: NorthKit.B, g: Array, out: Callable) -> void:
	var rows := g.size()
	var cols: int = (g[0] as Array).size()
	var nn: Array = []
	for i in rows:
		var nr := PackedVector3Array()
		for j in cols:
			var du: Vector3 = (g[i][mini(j + 1, cols - 1)][0] as Vector3) - (g[i][maxi(j - 1, 0)][0] as Vector3)
			var dv: Vector3 = (g[mini(i + 1, rows - 1)][j][0] as Vector3) - (g[maxi(i - 1, 0)][j][0] as Vector3)
			var q := du.cross(dv)
			var o: Vector3 = out.call(g[i][j][0])
			if q.length_squared() < 1e-12:
				q = o
			if q.dot(o) < 0.0:
				q = -q
			nr.append(q.normalized())
		nn.append(nr)
	for i in rows - 1:
		for j in cols - 1:
			for tr: Array in [[[i, j], [i, j + 1], [i + 1, j + 1]], [[i, j], [i + 1, j + 1], [i + 1, j]]]:
				var e: Array = []
				var ns := Vector3.ZERO
				for q: Array in tr:
					e.append([g[q[0]][q[1]], nn[q[0]][q[1]]])
					ns += nn[q[0]][q[1]]
				if ((e[1][0][0] as Vector3) - (e[0][0][0] as Vector3)).cross((e[2][0][0] as Vector3) - (e[0][0][0] as Vector3)).dot(ns) > 0.0:
					e = [e[0], e[2], e[1]]
				for q: Array in e:
					b.v.append(b.xf * (q[0][0] as Vector3))
					b.n.append((b.xf.basis * (q[1] as Vector3)).normalized())
					b.u.append(q[0][1])
					b.c.append(q[0][2])
					b.u2.append(Vector2(0, q[0][3]))


static func _kayak_deck(hb: NorthKit.B, pb: NorthKit.B, hl: float) -> void:
	# Mặt sàn kín, gờ giữa hơi cao, chừa lỗ ngồi.
	var zs := PackedFloat32Array()
	for i in 13:
		zs.append(lerpf(-hl, PIT.x, i / 12.0))
	var zf := PackedFloat32Array()
	for i in 15:
		zf.append(lerpf(PIT.y, hl, i / 14.0))
	for list: PackedFloat32Array in [zs, zf]:
		var g: Array = []
		for z in list:
			var b := half("xuong", z)
			var s := sheer("xuong", z)
			var rg := s + 0.055 * (1.0 - pow(absf(z) / hl, 2.0)) + (0.05 * exp(-pow((z - PIT.y) / 0.5, 2.0)) if z >= PIT.y else 0.0)
			var row: Array = []
			for j in 5:
				var f := j / 2.0 - 1.0
				row.append([Vector3(f * b, lerpf(rg, s, absf(f)), z), Vector2(z + 9.0, f * b + 7.0), Color(0, 0, 0.2, 1), 0.0])
			g.append(row)
		_skin(hb, g, func(_p: Vector3) -> Vector3: return Vector3.UP)
	# Hai bên lỗ ngồi.
	for side: float in [-1.0, 1.0]:
		var g: Array = []
		for i in 7:
			var z := lerpf(PIT.x, PIT.y, i / 6.0)
			var b := half("xuong", z)
			var s := sheer("xuong", z)
			var w := 0.205 * sqrt(maxf(0.0, 1.0 - pow((z - (PIT.x + PIT.y) * 0.5) / ((PIT.y - PIT.x) * 0.5), 2.0)))
			g.append([[Vector3(side * w, s + 0.055 + 0.01, z), Vector2(z + 9.0, w + 7.0), Color(0, 0, 0.2, 1), 0.0], [Vector3(side * b, s, z), Vector2(z + 9.0, b + 7.0), Color(0, 0, 0.2, 1), 0.0]])
		_skin(hb, g, func(_p: Vector3) -> Vector3: return Vector3.UP)
	# Vành gỗ quanh lỗ ngồi, hai lớp.
	var zc := (PIT.x + PIT.y) * 0.5
	for y: float in [0.235, 0.275]:
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		for k in 19:
			var a := TAU * k / 18.0
			pts.append(Vector3(sin(a) * 0.215, y + 0.03 * cos(a), zc + cos(a) * 0.35))
			rr.append(0.017)
		pb.ink(NorthKit.C_WOOD_D, NorthKit.WOOD)
		pb.path(pts, rr, 5, false)
	# Dây chằng trên sàn, giá gác lao, mũi và lái bọc xương.
	pb.ink(NorthKit.C_ROPE)
	for z: float in [0.55, 0.95, 1.45, -0.85, -1.25]:
		var b := half("xuong", z)
		var s := sheer("xuong", z)
		pb.path(PackedVector3Array([Vector3(-b, s, z), Vector3(0, s + 0.075, z), Vector3(b, s, z)]), PackedFloat32Array([0.009, 0.009, 0.009]), 4, false)
	pb.ink(NorthKit.C_BONE, NorthKit.BONE)
	pb.tube(Vector3(0, sheer("xuong", hl) - 0.02, hl - 0.05), Vector3(0, sheer("xuong", hl) + 0.08, hl + 0.12), 0.020, 0.008, 6)
	pb.tube(Vector3(0, sheer("xuong", -hl) - 0.02, -hl + 0.05), Vector3(0, sheer("xuong", -hl) + 0.05, -hl - 0.08), 0.020, 0.010, 6)


static func _umiak_frame(hb: NorthKit.B, pb: NorthKit.B, hl: float) -> void:
	var K := "thuyen"  # no-tr
	# Be thuyền: hai thanh dọc, đầu mút thò ra khỏi mũi và lái.
	for side: float in [-1.0, 1.0]:
		for lay: Array in [[1.0, 0.0, 0.034, NorthKit.C_WOOD], [0.90, -0.40, 0.022, NorthKit.C_WOOD_D], [0.66, -0.68, 0.022, NorthKit.C_WOOD_D]]:
			var pts := PackedVector3Array()
			var rr := PackedFloat32Array()
			for i in 23:
				var z := lerpf(-hl, hl, i / 22.0)
				var s := sheer(K, z)
				var k := keel(K, z)
				var y := s + 0.02 if float(lay[1]) == 0.0 else s + (s - k) * float(lay[1])
				pts.append(Vector3(side * (half(K, z) if float(lay[1]) == 0.0 else maxf(0.02, _inner(z, y) - 0.045)), y, z))
				rr.append(float(lay[2]))
			if float(lay[1]) == 0.0:
				var z2 := hl + 0.34
				pts.append(Vector3(side * 0.10, sheer(K, hl) + 0.10, z2))
				rr.append(0.026)
				pts.insert(0, Vector3(side * 0.12, sheer(K, hl) + 0.06, -z2 + 0.04))
				rr.insert(0, 0.026)
			pb.ink(lay[3], NorthKit.WOOD)
			pb.path(pts, rr, 6)
	# Dây buộc da vào be.
	pb.ink(NorthKit.C_ROPE)
	for side: float in [-1.0, 1.0]:
		for i in 34:
			var z := lerpf(-hl + 0.35, hl - 0.35, i / 33.0)
			var b := half(K, z)
			var s := sheer(K, z)
			pb.tube(Vector3(side * (b + 0.036), s + 0.02, z), Vector3(side * (b * 0.985 + 0.012), s - 0.13, z + 0.03), 0.007, 0.007, 3, false)
	# Xương ngang.
	var z := -hl + 0.62
	while z < hl - 0.5:
		var sec := _section(K, z)
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		for j in range(sec.size() - 1, 0, -1):
			pts.append(Vector3(-(sec[j] as Vector2).x + 0.025, (sec[j] as Vector2).y + 0.012, z))
		for j in range(1, sec.size()):
			pts.append(Vector3((sec[j] as Vector2).x - 0.025, (sec[j] as Vector2).y + 0.012, z))
		for j in pts.size():
			rr.append(0.019)
		pb.ink(pb.vary(NorthKit.C_CUT * 0.8, 0.12), NorthKit.WOOD)
		pb.path(pts, rr, 5, false)
		z += 0.46
	# Sàn ván: kín hai mép để nước ngoài không hiện lên trong lòng thuyền.
	var fy := float(FLOOR[K])
	var pz := -hl + 0.42
	while pz < hl - 0.40:
		var w := pb.rng.randf_range(0.20, 0.25)
		var zc := pz + w * 0.5
		var hw := minf(_inner(pz, fy - 0.026), _inner(pz + w, fy - 0.026)) - 0.012
		if hw < 0.08:
			pz += w
			continue
		pb.ink(pb.vary(NorthKit.C_WOOD, 0.13), NorthKit.WOOD)
		pb.box(Vector3(hw * 2.0, 0.026, w - 0.004), Transform3D(Basis(), Vector3(0, fy - 0.013, zc)))
		pz += w
	# Ván ngồi, chỗ người lái, sạp mũi.
	for q: Array in [[ROWS[0], 0.26], [ROWS[1], 0.26], [ROWS[2], 0.26], [-2.75, 0.30]]:
		var hw := minf(_inner(float(q[0]) - float(q[1]) * 0.5, SEAT_Y - 0.04), _inner(float(q[0]) + float(q[1]) * 0.5, SEAT_Y - 0.04)) - 0.012
		pb.ink(pb.vary(NorthKit.C_CUT, 0.08), NorthKit.WOOD)
		pb.box(Vector3(hw * 2.0, 0.04, float(q[1])), Transform3D(Basis(), Vector3(0, SEAT_Y - 0.02, float(q[0]))))
		pb.ink(NorthKit.C_WOOD_D, NorthKit.WOOD)
		pb.tube(Vector3(0, fy, float(q[0])), Vector3(0, SEAT_Y - 0.03, float(q[0])), 0.028, 0.028, 5)
	# Mũi và lái: thanh dựng.
	for sg: float in [-1.0, 1.0]:
		pb.ink(NorthKit.C_WOOD, NorthKit.WOOD)
		pb.path(PackedVector3Array([Vector3(0, keel(K, hl * 0.8) + 0.02, sg * hl * 0.80), Vector3(0, keel(K, hl) - 0.05, sg * (hl - 0.10)), Vector3(0, sheer(K, hl) + 0.06, sg * (hl + 0.03))]), PackedFloat32Array([0.03, 0.036, 0.034]), 6)
		pb.box(Vector3(0.36, 0.035, 0.18), Transform3D(Basis(), Vector3(0, sheer(K, hl) - 0.05, sg * (hl - 0.24))))
	# Cột buồm, xà, buồm da khâu.
	var mz := 0.95
	pb.ink(NorthKit.C_WOOD, NorthKit.WOOD)
	pb.tube(Vector3(0, fy, mz), Vector3(0, 3.95, mz), 0.048, 0.032, 7)
	pb.tube(Vector3(-1.22, 3.66, mz + 0.06), Vector3(1.22, 3.66, mz + 0.06), 0.028, 0.028, 6)
	pb.tube(Vector3(-1.10, 1.96, mz + 0.10), Vector3(1.10, 1.96, mz + 0.10), 0.022, 0.022, 6)
	var g: Array = []
	for i in 8:
		var f := i / 7.0
		var row: Array = []
		for j in 9:
			var u := j / 8.0 * 2.0 - 1.0
			var belly := 0.30 * sin(PI * clampf(f * 0.92 + 0.04, 0.0, 1.0)) * (1.0 - u * u * 0.75)
			row.append([Vector3(u * lerpf(1.16, 1.05, f), lerpf(3.64, 1.98, f), mz + 0.08 + belly), Vector2(u * 1.1 + 3.0, f * 1.66 + 12.0), Color(0, 0, 1, 1), 0.0])
		g.append(row)
	_skin(hb, g, func(_p: Vector3) -> Vector3: return Vector3(0, 0, 1))
	pb.ink(NorthKit.C_ROPE)
	for sg: float in [-1.0, 1.0]:
		pb.tube(Vector3(0, 3.86, mz), Vector3(sg * (half(K, -0.2)), sheer(K, -0.2) + 0.03, -0.2), 0.009, 0.009, 4, false)
		pb.tube(Vector3(0, 3.86, mz), Vector3(sg * (half(K, 1.9)), sheer(K, 1.9) + 0.03, 1.9), 0.009, 0.009, 4, false)
		pb.tube(Vector3(sg * 1.10, 1.96, mz + 0.10), Vector3(sg * 0.90, sheer(K, -1.9) + 0.03, -1.6), 0.007, 0.007, 4, false)
	# Đồ trong thuyền: cuộn dây, phao da, giỏ.
	for k in 4:
		pb.ink(pb.vary(NorthKit.C_ROPE, 0.1))
		NorthKit._ring(pb, 0.19 - 0.012 * k, fy + 0.025 + 0.032 * k, 0.018, 12, Vector3(0.18, 0, 2.35))
	pb.ink(NorthKit.C_HIDE, NorthKit.FUR)
	pb.blob(Vector3(-0.28, fy + 0.17, 2.30), Vector3(0.17, 0.16, 0.25), Basis.IDENTITY, 9, 6, 0.03)


## Nửa bề ngang lòng thuyền lớn ở độ cao y.
static func _inner(z: float, y: float) -> float:
	var sec := _section("thuyen", z)
	for j in range(1, sec.size()):
		var a: Vector2 = sec[j - 1]
		var b: Vector2 = sec[j]
		if y <= b.y:
			return lerpf(a.x, b.x, clampf((y - a.y) / maxf(0.001, b.y - a.y), 0.0, 1.0))
	return (sec[sec.size() - 1] as Vector2).x


## Mái chèo hai đầu: tâm ở gốc, dọc trục X.
static func paddle2() -> ArrayMesh:
	if not _cache.has("p2"):
		var b := NorthKit.B.new()
		b.snow = 0.0
		b.ink(NorthKit.C_WOOD, NorthKit.WOOD)
		b.tube(Vector3(-PAD1 * 0.5 + 0.40, 0, 0), Vector3(PAD1 * 0.5 - 0.40, 0, 0), 0.0165, 0.0165, 7)
		for sg: float in [-1.0, 1.0]:
			_blade(b, Vector3(sg * (PAD1 * 0.5 - 0.46), 0, 0), Vector3(sg, 0, 0), 0.46, 0.062)
			b.ink(NorthKit.C_BONE, NorthKit.BONE)
			b.tube(Vector3(sg * (PAD1 * 0.5 - 0.005), -0.03, 0), Vector3(sg * (PAD1 * 0.5 - 0.005), 0.03, 0), 0.010, 0.010, 5)
		_cache["p2"] = b.build(ArrayMesh.new(), NorthKit.prop_mat())
	return _cache["p2"]


## Mái dầm: đầu nắm chữ T ở gốc, lưỡi về -Y.
static func paddle1() -> ArrayMesh:
	if not _cache.has("p1"):
		var b := NorthKit.B.new()
		b.snow = 0.0
		b.ink(NorthKit.C_WOOD, NorthKit.WOOD)
		b.tube(Vector3(0, 0, 0), Vector3(0, -PAD2 + 0.50, 0), 0.0175, 0.0185, 7)
		b.tube(Vector3(0, 0, -0.06), Vector3(0, 0, 0.06), 0.017, 0.017, 6)
		_blade(b, Vector3(0, -PAD2 + 0.54, 0), Vector3(0, -1, 0), 0.54, 0.085)
		_cache["p1"] = b.build(ArrayMesh.new(), NorthKit.prop_mat())
	return _cache["p1"]


## Lưỡi chèo hình lá: từ a dọc hướng d, dài l, nửa rộng w (bề dẹt quay theo trục Z).
static func _blade(b: NorthKit.B, a: Vector3, d: Vector3, l: float, w: float) -> void:
	var side := d.cross(Vector3(0, 0, 1)).normalized()
	b.ink(NorthKit.C_CUT, NorthKit.WOOD)
	for f: float in [-1.0, 1.0]:
		var g: Array[PackedVector3Array] = []
		for q: Vector2 in [Vector2(0.0, 0.22), Vector2(0.18, 0.62), Vector2(0.45, 1.0), Vector2(0.75, 0.94), Vector2(0.93, 0.62), Vector2(1.0, 0.12)]:
			var c := a + d * l * q.x
			g.append(PackedVector3Array([c - side * w * q.y, c + Vector3(0, 0, f * 0.012), c + side * w * q.y]))
		b.sheet(g, Vector3(0, 0, f))


## Lao ném cá: đầu xương ngạnh ở +Z, dài 1,7 m, gốc ở chỗ cầm.
static func spear() -> ArrayMesh:
	if not _cache.has("lao"):
		var b := NorthKit.B.new()
		b.snow = 0.0
		b.ink(NorthKit.C_WOOD, NorthKit.WOOD)
		b.tube(Vector3(0, 0, -0.80), Vector3(0, 0, 0.72), 0.014, 0.014, 6)
		b.ink(NorthKit.C_BONE, NorthKit.BONE)
		b.tube(Vector3(0, 0, 0.70), Vector3(0, 0, 0.94), 0.014, 0.003, 6, false)
		for k in 2:
			b.tube(Vector3(0, 0, 0.84 - k * 0.06), Vector3(0, 0.030, 0.77 - k * 0.06), 0.006, 0.002, 4, false)
			b.tube(Vector3(0, 0, 0.84 - k * 0.06), Vector3(0, -0.030, 0.77 - k * 0.06), 0.006, 0.002, 4, false)
		b.ink(NorthKit.C_ROPE)
		for k in 4:
			NorthKit._ring(b, 0.017, 0.0, 0.004, 6, Vector3(0, 0, 0))
		_cache["lao"] = b.build(ArrayMesh.new(), NorthKit.prop_mat())
	return _cache["lao"]


## Cá vừa đánh được: thân bạc dài ~0,8 m, đầu về +Z.
static func catch_mesh() -> ArrayMesh:
	if not _cache.has("ca"):
		var b := NorthKit.B.new()
		b.snow = 0.0
		b.xf = Transform3D(Basis.from_scale(Vector3(0.75, 1.25, 1.0)))
		b.ink(Color(0.46, 0.53, 0.58), NorthKit.FISH)
		b.path(PackedVector3Array([Vector3(0, 0, 0.42), Vector3(0, 0.0, 0.33), Vector3(0, 0.005, 0.16), Vector3(0, 0, -0.08), Vector3(0, 0, -0.30)]), PackedFloat32Array([0.012, 0.062, 0.088, 0.075, 0.020]), 9)
		b.ink(Color(0.30, 0.36, 0.40), NorthKit.FISH)
		b.tri(Vector3(0, 0, -0.27), Vector3(0, 0.12, -0.44), Vector3(0, 0.0, -0.38), Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector2.ZERO, Vector2(0.1, 0), Vector2(0, 0.1))
		b.tri(Vector3(0, 0, -0.27), Vector3(0, -0.12, -0.44), Vector3(0, 0.0, -0.38), Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector2.ZERO, Vector2(0.1, 0), Vector2(0, 0.1))
		b.tri(Vector3(0, 0.07, 0.14), Vector3(0, 0.145, -0.02), Vector3(0, 0.06, -0.10), Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector2.ZERO, Vector2(0.1, 0), Vector2(0, 0.1))
		_cache["ca"] = b.build(ArrayMesh.new(), NorthKit.prop_mat())
	return _cache["ca"]


# ================= Chạy trên biển =================

const THROW_T := 1.15           # ngắm và ném
const REACH_FISH := 6.5         # ném xa chừng này mét

var world: Node
var tribe: Node                  # NorthTribe: chọn đường, hỏi độ sâu
var crowd: Node3D                # NorthCrowd
var kind := "xuong"
var crew: Array = []             # Folk theo chỗ ngồi (null = trống)
var home := Vector3.ZERO         # chỗ kéo lên bờ (tâm thuyền khi nằm bờ)
var home_yaw := 0.0
var lane: Array = []             # đường từ bờ ra bãi săn (Vector3), điểm đầu là chỗ quay mũi ngoài bờ
var state := "bai"               # bai | lui | ra | san | ve
var yaw := 0.0
var v := 0.0
var turn := 0.0
var fish := 0                    # số cá đang có trên thuyền
var trips := 0
var caught := 0                  # kiểm thử đọc
var hurry := 0.0                 # đang hoảng: chèo gấp về bờ
var _k := 0                      # điểm đang tới trên lane
var _phase := 0.0
var _stroke := 0.0
var _wait := 0.0
var _hunt_t := -1.0
var _hunt_n := 0
var _mark := Vector3.ZERO        # chỗ cá (toàn cục)
var _paddles: Array = []
var _spear: MeshInstance3D
var _line: MeshInstance3D
var _catch: MeshInstance3D
var _pile: Array = []
var _hull: BoatHull
var _pitch := 0.0
var _roll := 0.0
var _acc := 0.0
var _rng := RandomNumberGenerator.new()


func setup(w: Node, t: Node, cr: Node3D, k: String, at: Vector3, at_yaw: float, way: Array) -> void:
	world = w
	tribe = t
	crowd = cr
	kind = k
	home = at
	home_yaw = at_yaw
	yaw = at_yaw
	lane = way
	_rng.seed = hash("%s%.1f" % [k, at.x])
	crew.resize(1 if k == "xuong" else 6)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(k)
	mi.set_instance_shader_parameter("seed", float(_rng.randi() % 50))
	mi.visibility_range_end = 700.0
	add_child(mi)
	_hull = BoatHull.new()
	_hull.collision_layer = 1
	_hull.collision_mask = 0
	for q: Array in ([[0.0, 1.0, 1.0]] if k == "xuong" else [[0.0, 0.55, 1.0], [1.0, 0.45, 0.72], [-1.0, 0.45, 0.72]]):
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		var hl := float(SPEC[k]["hl"])
		var hb := float(SPEC[k]["hb"])
		if k == "xuong":
			bx.size = Vector3(hb * 1.7, 0.34, hl * 1.75)
			cs.position = Vector3(0, 0.05, 0)
		else:
			bx.size = Vector3(hb * 2.0 * float(q[2]), 0.72, hl * float(q[1]) * 1.15)
			cs.position = Vector3(0, 0.22, float(q[0]) * hl * 0.60)
		cs.shape = bx
		_hull.add_child(cs)
	_hull.on_hit = func(_p: Vector3) -> void: scare()
	add_child(_hull)
	for i in (1 if k == "xuong" else 5):
		var pm := MeshInstance3D.new()
		pm.mesh = paddle2() if k == "xuong" else paddle1()
		pm.visibility_range_end = 260.0
		if i == 4:
			pm.scale = Vector3.ONE * 1.32       # mái lái dài hơn
		add_child(pm)
		_paddles.append(pm)
	_spear = _extra(spear())
	_catch = _extra(catch_mesh())
	_line = MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.006
	cy.bottom_radius = 0.006
	cy.height = 1.0
	cy.radial_segments = 4
	cy.rings = 1
	_line.mesh = cy
	_line.material_override = Human.flat(NorthKit.C_ROPE, 0.95)
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.visible = false
	add_child(_line)
	_place(home, 0.0)


func _extra(m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.visibility_range_end = 220.0
	add_child(mi)
	return mi


func hunter() -> int:
	return 0 if kind == "xuong" else 5


## Gốc Human ở chỗ ngồi i (cục bộ thuyền).
func seat_xf(i: int) -> Transform3D:
	if kind == "xuong":
		return Transform3D(Basis(), Vector3(0, float(FLOOR[kind]) + 0.06 - SIT_H, PIT.x + 0.15 + HIP))
	if i < 4:
		return Transform3D(Basis(), Vector3(0.50 if i % 2 == 0 else -0.50, SEAT_Y - SIT_H, float(ROWS[i / 2]) - 0.02 + HIP))
	if i == 4:
		return Transform3D(Basis(), Vector3(-0.30, SEAT_Y - SIT_H, -2.77 + HIP))
	return Transform3D(Basis(), Vector3(0.0, float(FLOOR[kind]), 2.86))


## Chỗ hông người ngồi (cục bộ thuyền); người đứng mũi thì là chỗ chân đứng.
func _hip(i: int) -> Vector3:
	var s := seat_xf(i).origin
	return s if kind == "thuyen" and i == 5 else s - Vector3(0, 0, HIP)


## Chỗ bước lên / xuống bên mạn (cục bộ thuyền, mặt phẳng ngang).
func board_pt(i: int) -> Vector3:
	var s := seat_xf(i).origin
	var side := 1.0 if s.x >= 0.0 else -1.0
	return Vector3(side * (float(SPEC[kind]["hb"]) + 0.55), 0, s.z)


func full() -> bool:
	for f: Variant in crew:
		if f == null:
			return false
	return true


func empty() -> bool:
	for f: Variant in crew:
		if f != null:
			return false
	return true


func power() -> float:
	var n := 0
	var m := 1 if kind == "xuong" else 4
	for i in m:
		if crew[i] != null:
			n += 1
	return float(n) / m


## Súng nổ / bị bắn gần: bỏ săn, chèo gấp về bờ.
func scare() -> void:
	hurry = 25.0
	if state in ["ra", "san"]:
		_end_hunt()
		state = "ve"
		_k = clampi(_k, 0, lane.size() - 1)


# ---------- Mỗi khung ----------

func tick(delta: float, focus: Vector3, night: bool) -> void:
	var far := global_position.distance_to(focus)
	visible = far < 720.0
	# Ở xa: bốn khung mới tính một lần.
	_acc += delta
	if far > 260.0 and Engine.get_process_frames() % 4 != get_index() % 4:
		return
	delta = _acc
	_acc = 0.0
	hurry = maxf(0.0, hurry - delta)
	_steer(delta, night)
	if far < 170.0:
		_pose(delta)
	elif far < 420.0:
		_pose_far()
	for i in crew.size():
		if crew[i] != null and is_instance_valid(crew[i]):
			(crew[i] as Node3D).global_transform = global_transform * seat_xf(i)


func _steer(delta: float, night: bool) -> void:
	var pos := global_position
	pos.y = 0.0
	var goal := pos
	var want := 0.0
	var top := float(SPEC[kind]["v"]) * power() * (1.45 if hurry > 0.0 else 1.0)
	var back := false
	match state:
		"bai":
			v = 0.0
			_stroke = move_toward(_stroke, 0.0, delta)
			_wait -= delta
			if _wait <= 0.0 and full() and not night and hurry <= 0.0 and power() > 0.5:
				state = "lui"
				Sfx.play("splash", pos, -12.0)
			_place(home, delta)
			return
		"lui":
			back = true
			goal = lane[0]
			want = top * 0.6
			if _flat(goal, pos) < 1.2:
				state = "ra"
				_k = 1
		"ra":
			goal = lane[_k]
			want = top
			if _flat(goal, pos) < 3.0:
				_k += 1
				if _k >= lane.size():
					_k = lane.size() - 1
					state = "san"
					_hunt_n = 0
					_wait = _rng.randf_range(2.0, 4.0)
			if night:
				state = "ve"
		"san":
			goal = pos
			want = 0.0
			if _hunt_t < 0.0:
				_wait -= delta
				if _wait <= 0.0:
					if night or _hunt_n >= 2 or fish >= 3:
						state = "ve"
					else:
						_begin_hunt()
			else:
				_hunt_t += delta
				if _hunt_t > _hunt_len():
					_end_hunt()
					_hunt_n += 1
					_wait = _rng.randf_range(3.0, 6.0)
		"ve":
			goal = lane[_k] if _k > 0 else home
			want = top
			if _k > 0 and _flat(goal, pos) < 3.5:
				_k -= 1
			elif _k == 0 and (_flat(home, pos) < 0.45):
				state = "bai"
				trips += 1
				_wait = _rng.randf_range(16.0, 26.0)
				home_yaw = yaw
				Sfx.play("splash", pos, -10.0)
				if fish > 0 and crew[hunter()] != null:
					var n := fish
					fish = 0
					_show_pile()
					crowd.call("unload", crew[hunter()], self, n)
	var to := goal - pos
	to.y = 0.0
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var max_turn := 0.62 if kind == "xuong" else 0.38
	if want > 0.0 and to.length() > 0.05:
		var hy := atan2(to.x, to.z) + (PI if back else 0.0)
		# Vòng tránh tàu đang chắn phía trước.
		if not back:
			hy = _avoid(pos, hy)
		var off := angle_difference(yaw, hy)
		turn = lerpf(turn, clampf(off * 1.4, -max_turn, max_turn), 1.0 - exp(-2.5 * delta))
		want *= clampf(1.2 - absf(off) / 1.1, 0.10, 1.0) * clampf(to.length() / 3.0, 0.25, 1.0)
		if back:
			want = -want
	else:
		turn = lerpf(turn, 0.0, 1.0 - exp(-2.0 * delta))
	yaw += turn * delta * (power() if power() > 0.0 else 0.0)
	v = move_toward(v, want, delta * (0.9 if absf(want) > absf(v) else 0.45))
	_stroke = move_toward(_stroke, 1.0 if absf(want) > 0.05 and _hunt_t < 0.0 else 0.0, delta * 1.4)
	_phase += delta * (0.62 if kind == "xuong" else 0.50) * (1.4 if hurry > 0.0 else 1.0) * _stroke * (-1.0 if back else 1.0)
	var next := pos + fwd * v * delta
	# Không trườn lên đất, băng (trừ lúc vào bờ nhà).
	if state in ["ra", "san"] or (state == "ve" and _k > 0):
		var bow := next + fwd * float(SPEC[kind]["hl"])
		if float(tribe.call("sea_floor", bow)) > -0.5 and float(tribe.call("sea_floor", bow)) > float(tribe.call("sea_floor", pos + fwd * float(SPEC[kind]["hl"]))):
			next = pos
			v = 0.0
	next = _shove(next)
	_place(next, delta)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Có tàu chắn trong 40 m trước mũi: lái chếch sang phía thoáng hơn.
func _avoid(pos: Vector3, hy: float) -> float:
	for sh: Ship in world.call("nearby_ships", pos, 60.0):
		var rel := sh.global_position - pos
		rel.y = 0.0
		var ahead := Vector3(sin(hy), 0, cos(hy))
		var d := rel.length()
		if d < 1.0 or d > sh.half_len + 42.0 or rel.dot(ahead) < 0.0:
			continue
		var lat := rel.cross(ahead).y           # > 0: tàu lệch về một bên
		var room := sh.half_len + 6.0
		if absf(lat) < room:
			hy += (1.0 if lat >= 0.0 else -1.0) * lerpf(1.15, 0.25, absf(lat) / room)
	return hy


## Không bao giờ nằm lấn vào thân tàu hay thuyền khác.
func _shove(p: Vector3) -> Vector3:
	var hl := float(SPEC[kind]["hl"])
	for sh: Ship in world.call("nearby_ships", p, 70.0):
		var l := sh.to_local(p)
		var rel := yaw - sh.global_rotation.y
		var ex := sh.half_beam + 0.8 + (hl * absf(sin(rel)) + 1.5 * absf(cos(rel))) - absf(l.x)
		var ez := sh.half_len + 0.8 + (hl * absf(cos(rel)) + 1.5 * absf(sin(rel))) - absf(l.z)
		if ex <= 0.0 or ez <= 0.0:
			continue
		var out := sh.global_basis.x * (1.0 if l.x >= 0.0 else -1.0) if ex < ez else sh.global_basis.z * (1.0 if l.z >= 0.0 else -1.0)
		out.y = 0.0
		p += out.normalized() * minf(ex, ez)
		if state != "bai":
			hurry = maxf(hurry, 6.0)
	for o_v: Variant in tribe.get("boats"):
		var o := o_v as SkinBoat
		if o == self or not is_instance_valid(o):
			continue
		var gap := p - o.global_position
		gap.y = 0.0
		var room := (hl + float(SPEC[o.kind]["hl"])) * 0.5 + 1.2
		if gap.length() < room and gap.length() > 0.01 and (state != "bai"):
			p += gap.normalized() * minf(room - gap.length(), 0.03)
	return p


## Đặt thuyền lên mặt sóng (hoặc gác lên bờ), nghiêng theo sóng / theo dốc.
func _place(p: Vector3, delta: float) -> void:
	var hl := float(SPEC[kind]["hl"]) * 0.62
	var hb := float(SPEC[kind]["hb"])
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var rt := Vector3(cos(yaw), 0, -sin(yaw))
	var rest := 0.17 if kind == "xuong" else 0.24
	var y := func(q: Vector3, k: float) -> float:
		return maxf(Waves.height(q.x, q.z) + 0.02, float(tribe.call("sea_floor", q)) + k)
	var a: float = y.call(p + fwd * hl, rest)
	var b: float = y.call(p - fwd * hl, rest)
	var c: float = y.call(p + rt * hb, rest - 0.05)
	var d: float = y.call(p - rt * hb, rest - 0.05)
	var m: float = y.call(p, rest)
	var e := 1.0 if delta <= 0.0 else 1.0 - exp(-5.0 * delta)
	_pitch = lerpf(_pitch, atan2(a - b, hl * 2.0), e)
	_roll = lerpf(_roll, clampf(atan2(c - d, hb * 2.0), -0.16, 0.16) * (0.6 if kind == "xuong" else 0.8), e)
	var h := maxf((a + b) * 0.5, m)
	global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -_pitch) * Basis(Vector3.BACK, _roll), Vector3(p.x, h, p.z))


# ---------- Săn cá ----------

func _begin_hunt() -> void:
	if crew[hunter()] == null:
		_hunt_n += 1
		_wait = 2.0
		return
	# Cá ở chếch mạn chứ không ngay trước mũi: người săn kéo nó vào sát hông thuyền.
	var a := yaw + (1.0 if _rng.randf() < 0.5 else -1.0) * (_rng.randf_range(0.60, 0.95) if kind == "xuong" else _rng.randf_range(0.45, 0.80))
	_mark = global_position + Vector3(sin(a), 0, cos(a)) * (REACH_FISH + (3.0 if kind == "thuyen" else 0.0))
	if float(tribe.call("sea_floor", _mark)) > -1.0:
		_hunt_n += 1
		_wait = 2.0
		return
	_hunt_t = 0.0


func _hunt_len() -> float:
	return 9.2


func _end_hunt() -> void:
	if _hunt_t > 7.5:
		fish += 1
		caught += 1
		_show_pile()
	_hunt_t = -1.0
	_line.visible = false


func _show_pile() -> void:
	while _pile.size() > fish:
		(_pile.pop_back() as Node).queue_free()
	while _pile.size() < fish:
		var mi := _extra(catch_mesh())
		mi.transform = _pile_xf(_pile.size())
		_pile.append(mi)


## Chỗ nằm của con cá thứ i trên thuyền (cục bộ).
func _pile_xf(i: int) -> Transform3D:
	if kind == "xuong":
		return Transform3D(Basis(Vector3.UP, 0.12 * (i - 1)) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.09 * (i - 1), 0.30, -1.05 - 0.10 * i))
	return Transform3D(Basis(Vector3.UP, 0.5 + 0.35 * i) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.12 - 0.13 * i, float(FLOOR[kind]) + 0.07, 1.98))


# ---------- Dáng người ----------

func _pose_far() -> void:
	for i in _paddles.size():
		(_paddles[i] as Node3D).visible = false
	_spear.visible = false
	_catch.visible = false
	_line.visible = false


func _pose(delta: float) -> void:
	for i in _paddles.size():
		(_paddles[i] as Node3D).visible = true
	if kind == "xuong":
		_pose_kayak(delta)
	else:
		for i in 4:
			_pose_paddler(i, delta)
		_pose_steer()
	_pose_hunter()


func _pp(i: int) -> PaddlePose:
	var f: Variant = crew[i]
	return f.get("pose") if f != null and is_instance_valid(f) else null


func _grip(pp: PaddlePose, left: bool, at: Vector3, thumb: Vector3, fing: Vector3) -> void:
	var g := global_transform
	if left:
		pp.hand_l = g * at
		pp.axis_l = g.basis * thumb
		pp.fing_l = g.basis * fing
	else:
		pp.hand_r = g * at
		pp.axis_r = g.basis * thumb
		pp.fing_r = g.basis * fing


func _pose_kayak(_delta: float) -> void:
	var pad: Node3D = _paddles[0]
	var s := _hip(0)
	var hunting := _hunt_t >= 0.0
	var ph := _phase * TAU
	var k := _stroke
	var ry := 0.62 * cos(ph) * k
	var rr := -0.60 * sin(ph) * k
	var c := Vector3(0, 0.60, s.z + 0.44)
	var ax := Vector3(cos(rr) * cos(ry), sin(rr), sin(ry) * cos(rr)).normalized()
	var pp := _pp(0)
	if hunting or pp == null:
		# Gác mái chèo ngang mặt sàn trước mặt.
		c = Vector3(0.0, 0.33, PIT.y + 0.42)
		ax = Vector3(1, 0, 0.05).normalized()
	var z := ax.cross(Vector3.UP).normalized()
	pad.transform = Transform3D(Basis(ax, z.cross(ax).normalized(), z), c)
	if pp == null:
		return
	pp.stretch = true
	pp.use_l = true
	pp.use_r = true
	if hunting:
		return
	_grip(pp, true, c + ax * 0.33, -ax, Vector3(0, -0.35, 0.93))
	_grip(pp, false, c - ax * 0.33, ax, Vector3(0, -0.35, 0.93))
	pp.lean = 0.10 + 0.05 * absf(sin(ph)) * k
	pp.twist = 0.42 * cos(ph) * k
	if _delta > 0.0 and k > 0.4 and int(_phase * 2.0) != int(_phase * 2.0 - _delta * 1.24):
		Sfx.play("splash", global_position, -20.0)


func _pose_paddler(i: int, delta: float) -> void:
	var pad: Node3D = _paddles[i]
	var side := 1.0 if i % 2 == 0 else -1.0
	var s := _hip(i)
	var pp := _pp(i)
	# Cả thuyền chèo đều nhịp, hàng sau trễ một chút theo hàng trước.
	var p := fposmod(_phase - 0.02 * (i / 2), 1.0)
	var z := 0.0
	var lift := 0.0
	if p < 0.55:
		var q := smoothstep(0.0, 1.0, p / 0.55)
		z = lerpf(0.52, -0.12, q)
		lift = 0.10 * (1.0 - smoothstep(0.0, 0.10, p)) + 0.08 * smoothstep(0.46, 0.55, p)
	else:
		var q := smoothstep(0.0, 1.0, (p - 0.55) / 0.45)
		z = lerpf(-0.12, 0.52, q)
		lift = 0.08 + 0.02 * q + 0.24 * sin(PI * q)
	var k := _stroke
	var top := Vector3(s.x + side * 0.20, SEAT_Y + 0.70 + lift * 0.7, s.z + 0.12 + z * 0.55)
	var low := Vector3(s.x + side * 0.57, SEAT_Y + 0.20 + lift, s.z + z + 0.04)
	# Nghỉ: mái chèo gác lên be trước mặt.
	var top0 := Vector3(s.x - side * 0.06, SEAT_Y + 0.33, s.z + 0.34)
	var low0 := Vector3(s.x + side * 0.46, SEAT_Y + 0.30, s.z + 0.44)
	if pp == null:
		top0 = Vector3(s.x - side * 0.15, SEAT_Y + 0.055, s.z)
		low0 = Vector3(s.x - side * 0.15, SEAT_Y + 0.055, s.z + 0.5)
		k = 0.0
	top = top0.lerp(top, k)
	low = low0.lerp(low, k)
	if pp != null:
		var ve := global_transform.affine_inverse()
		top = ve * pp.trong_tam(side < 0.0, global_transform * top)
		low = ve * pp.trong_tam(side > 0.0, global_transform * low)
	var d := (low - top).normalized()
	var zc := Vector3(0, 0, 1) if absf(d.z) < 0.9 else Vector3(1, 0, 0)
	var xa := (-d).cross(zc).normalized()
	pad.transform = Transform3D(Basis(xa, -d, xa.cross(-d).normalized()), top)
	if pp == null:
		return
	var fwd := clampf((z + 0.12) / 0.64, 0.0, 1.0)
	var left_low := side > 0.0
	_grip(pp, left_low, low, -d, Vector3(side * 0.25, 0.0, 1.0))
	_grip(pp, not left_low, top, Vector3(side, 0, 0.2), Vector3(side * 0.35, -0.15, 0.9))
	pp.lean = lerpf(0.10, lerpf(0.08, 0.40, fwd), k)
	pp.twist = side * lerpf(-0.22, 0.34, fwd) * k
	pp.sole = global_transform * Vector3(s.x, float(FLOOR[kind]), s.z + 0.42)
	if i == 0 and delta > 0.0 and k > 0.5 and int(_phase) != int(_phase - delta * 0.5):
		Sfx.play("splash", global_position, -17.0)


func _pose_steer() -> void:
	var pad: Node3D = _paddles[4]
	var s := _hip(4)
	var sw := clampf(turn * 0.9, -0.28, 0.28)
	var top := Vector3(s.x - 0.16 - sw * 0.25, SEAT_Y + 0.59, s.z + 0.34)
	var low := Vector3(s.x - 0.52, SEAT_Y + 0.27, s.z + 0.06)
	var pp := _pp(4)
	if pp == null:
		top = Vector3(0.18, SEAT_Y + 0.06, s.z)
		low = Vector3(0.18, SEAT_Y + 0.06, s.z + 0.5)
	var d := (low - top).normalized()
	var xa := (-d).cross(Vector3(0, 0, 1)).normalized()
	pad.transform = Transform3D(Basis(xa, -d, xa.cross(-d).normalized()).scaled_local(Vector3.ONE * 1.32), top)
	if pp == null:
		return
	_grip(pp, false, low, -d, Vector3(-0.35, 0, 0.9))
	_grip(pp, true, top, Vector3(-1, 0, 0.1), Vector3(-0.3, -0.15, 0.9))
	pp.lean = 0.0
	pp.twist = 0.22 + sw
	pp.sole = global_transform * Vector3(s.x, float(FLOOR[kind]), s.z + 0.42)


## Người săn: cầm lao chờ, ngắm, ném, kéo dây tay này tay kia, nhấc cá lên thuyền.
func _pose_hunter() -> void:
	var i := hunter()
	var pp := _pp(i)
	var s := _hip(i)
	var small := kind == "xuong"
	var sh := (float(FLOOR[kind]) + 0.62) if small else (s.y + 1.42)      # ngang vai
	var hung := Vector3(-0.17, 0.27, 0.75) if small else Vector3(0.44, SEAT_Y + 0.32, 2.3)
	var hung_b := Basis(Vector3.UP, 0.02) if small else Basis(Vector3.UP, 0.10)
	_spear.visible = true
	_catch.visible = false
	_line.visible = false
	if pp == null:
		_spear.transform = Transform3D(hung_b, hung)
		return
	if not small:
		pp.stretch = false
		pp.sole = Vector3.INF
	var t := _hunt_t
	pp.look = 0.0
	if t < 0.0:
		if small:
			_spear.transform = Transform3D(hung_b, hung)
			return
		# Đứng mũi chống lao nhìn mặt nước.
		pp.use_l = false
		pp.use_r = true
		var g := Vector3(-0.34, s.y + 1.12, s.z + 0.26)
		_spear.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), g + Vector3(0, -0.12, 0))
		_grip(pp, false, g, Vector3.UP, Vector3(0.2, 0, 1))
		pp.lean = 0.03
		pp.twist = 0.0
		return
	var mk := global_transform.affine_inverse() * Vector3(_mark.x, Waves.height(_mark.x, _mark.z), _mark.z)
	var dir := (mk - Vector3(0, sh, s.z)).normalized()
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var rt := Vector3(-flat.z, 0, flat.x)          # bên phải người (mặt về mũi: phải = -X)
	var th := atan2(flat.x, flat.z)
	var sd := 1.0 if flat.x >= 0.0 else -1.0       # cá ở mạn trái (+X) hay mạn phải
	pp.use_l = true
	pp.use_r = true
	pp.look = th * 0.85
	var hold := Vector3(0, sh, s.z)
	if t < THROW_T:
		# Đưa lao ra sau vai rồi vung tới.
		var back := smoothstep(0.0, 0.75, t) * (1.0 - smoothstep(0.85, THROW_T, t))
		var go := smoothstep(0.85, THROW_T, t)
		var g := hold + rt * 0.26 + Vector3(0, 0.16 + 0.05 * go, 0) + flat * (lerpf(0.10, -0.26, back) + 0.42 * go)
		var ax := (dir + Vector3(0, 0.10, 0)).normalized()
		_spear.transform = Transform3D(Basis.looking_at(-ax, Vector3.UP), g)
		_grip(pp, false, g, -ax, (Vector3(0, 0.75, 0) + ax * 0.2 + rt * -0.5))
		_grip(pp, true, hold - rt * 0.24 + flat * lerpf(0.42, 0.18, go) + Vector3(0, lerpf(0.02, -0.25, go), 0), Vector3.UP, flat)
		pp.lean = lerpf(-0.10, 0.34, go)
		pp.twist = lerpf(0.42, -0.35, go) - th * 0.7
		return
	# Lao bay, cắm vào cá; kéo dây về sát mạn; dựng lao rút ra, gác lại chỗ cũ; rồi hai tay nhấc cá qua mạn.
	var fly := clampf((t - THROW_T) / 0.55, 0.0, 1.0)
	var pull := smoothstep(0.0, 1.0, clampf((t - 2.4) / 3.7, 0.0, 1.0))
	var stow := smoothstep(6.4, 7.3, t)
	var up := clampf((t - 7.4) / 1.3, 0.0, 1.0)
	var zn := s.z + (0.42 if small else 0.32)
	var near := Vector3(sd * (half(kind, zn) + (0.20 if small else 0.34)), 0.02, zn)
	var fish_at := mk
	var swim := -flat
	if fly < 1.0:
		var tail0 := hold + rt * 0.2 + flat * 0.5
		var at := tail0.lerp(mk, fly)
		at.y += sin(PI * fly) * 0.55
		var ax1 := (dir - Vector3(0, 0.30 * fly, 0)).normalized()
		_spear.transform = Transform3D(Basis.looking_at(-ax1, Vector3.UP), at)
	else:
		if t - get_process_delta_time() < THROW_T + 0.55:
			FX.splash(world, global_transform * mk, 0.55)
			Sfx.play("splash", global_transform * mk, -8.0)
		fish_at = mk.lerp(near, pull) + Vector3(0, -0.04, 0)
		# Còn xa thì cán lao nằm theo dây; tới mạn thì dựng đứng, ngả đầu cán vào tay người.
		var tow := (fish_at - (hold + Vector3(0, -0.34, 0) + flat * 0.3)).normalized()
		var ax2 := tow.lerp(Vector3(sd * (0.25 if small else 0.45), -1.0, 0.05), smoothstep(0.50, 0.95, pull)).normalized()
		var stuck := Transform3D(Basis.looking_at(-ax2, Vector3.BACK if absf(ax2.y) > 0.8 else Vector3.UP), fish_at - ax2 * 0.80)
		var rack := Transform3D(hung_b, hung)
		var q := stuck.basis.get_rotation_quaternion().slerp(rack.basis.get_rotation_quaternion(), stow)
		_spear.transform = Transform3D(Basis(q), stuck.origin.lerp(rack.origin, stow) + Vector3(sd * 0.10, 0.30, 0.12) * sin(PI * stow))
	if fly >= 1.0 and t > 2.2:
		var wig := sin(t * 11.0) * 0.35 * (1.0 - 0.75 * smoothstep(5.0, 7.4, t))
		var in_sea := Transform3D(Basis.looking_at(-swim.rotated(Vector3.UP, wig), Vector3.UP), fish_at)
		if up <= 0.0:
			_catch.transform = in_sea
		else:
			# Vòng qua mạn, tránh người: lên cao bên hông rồi hạ xuống chỗ để cá.
			var put := _pile_xf(fish)
			var u := smoothstep(0.0, 1.0, up)
			var over := Vector3(sd * 0.80, 0.78 if small else 2.15, s.z - (0.05 if small else 0.10))
			var p := fish_at.lerp(over, u).lerp(over.lerp(put.origin, u), u)
			var bq := in_sea.basis.get_rotation_quaternion().slerp(put.basis.get_rotation_quaternion(), smoothstep(0.35, 1.0, up))
			_catch.transform = Transform3D(Basis(bq), p)
		_catch.visible = true
	# Tay kéo dây luân phiên.
	var w := (t - 2.4) * 2.1
	var a := fposmod(w, 1.0)
	var b := fposmod(w + 0.5, 1.0)
	var busy := t > 2.3 and t < 5.9
	var base := hold + Vector3(0, -0.34, 0)
	var hz := func(q: float) -> float: return lerpf(0.50, 0.16, smoothstep(0.0, 0.62, q)) if q < 0.62 else lerpf(0.16, 0.50, smoothstep(0.62, 1.0, q))
	var lift := func(q: float) -> float: return 0.0 if q < 0.62 else 0.07 * sin(PI * (q - 0.62) / 0.38)
	var gl := base - rt * 0.06 + flat * (float(hz.call(a)) if busy else 0.40) + Vector3(0, float(lift.call(a)) if busy else 0.0, 0)
	var gr := base + rt * 0.06 + flat * (float(hz.call(b)) if busy else 0.30) + Vector3(0, float(lift.call(b)) if busy else 0.0, 0)
	var reach := 0.0                # nghiêng ra mạn
	var ax_n := rt * (1.0 if sd > 0.0 else -1.0)      # ngón cái của tay gần cá
	if t >= 5.6:
		# Tay gần cá: nắm cán lao -> gác lao -> luồn dưới mang cá -> thả khi cá đã nằm yên. Tay kia tựa vành / đùi.
		var on_shaft := smoothstep(5.6, 6.3, t) * (1.0 - smoothstep(6.95, 7.3, t))
		var on_fish := smoothstep(7.0, 7.45, t) * (1.0 - smoothstep(0.62 if small else 0.72, 0.95, up))
		var shaft := _spear.transform * Vector3(0, 0, 0.26 if small else -0.42)
		var gill := _catch.transform * Vector3(0, 0.02, 0.20)
		var rest := Vector3(sd * 0.17, sh - (0.26 if small else 0.40), s.z + (0.34 if small else 0.22))
		var hn := rest.lerp(shaft, on_shaft).lerp(gill, on_fish)
		var ho := Vector3(-sd * 0.17, rest.y, rest.z)
		var k := smoothstep(5.6, 6.1, t)
		if sd > 0.0:
			gl = gl.lerp(hn, k)
			gr = gr.lerp(ho, k)
		else:
			gr = gr.lerp(hn, k)
			gl = gl.lerp(ho, k)
		if on_shaft > on_fish:
			ax_n = ax_n.lerp(_spear.transform.basis.z * -1.0, on_shaft).normalized()
		reach = maxf(on_shaft * 0.45, on_fish)
	_grip(pp, true, gl, ax_n if sd > 0.0 and t >= 5.6 else rt, flat + Vector3(0, -0.3, 0))
	_grip(pp, false, gr, ax_n if sd < 0.0 and t >= 5.6 else -rt, flat + Vector3(0, -0.3, 0))
	pp.lean = 0.14 + (0.10 * sin(w * TAU) if busy else 0.0) + (0.20 if small else 0.42) * reach * (1.0 - 0.6 * up)
	pp.twist = (0.12 * sin(w * PI) if busy else 0.0) - th * 0.6 - sd * reach * 0.25
	if t < 6.4:
		_line.visible = true
		var la := (gl + gr) * 0.5 if t < 5.8 else (gl if sd > 0.0 else gr)
		var lb := _spear.transform.origin
		var ld := lb - la
		if ld.length() > 0.05:
			var y := ld.normalized()
			var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.UP).normalized()
			_line.transform = Transform3D(Basis(x, y * ld.length(), x.cross(y)), (la + lb) * 0.5)


## Một người trên thuyền bị giết: bỏ trống chỗ, thuyền chèo về với số người còn lại.
func lose(f: Node) -> void:
	var i := crew.find(f)
	if i >= 0:
		crew[i] = null
	scare()
