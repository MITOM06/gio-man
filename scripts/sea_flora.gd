class_name SeaFlora
extends RefCounted
## Thảm sống dưới đáy biển khơi (AH14, làm lại ở AM3): san hô, tảo bẹ, cỏ biển, đá tảng, khối đá lớn (vòm, hang, vách), đồ người xưa
## để lại, bọt biển, sinh vật phát sáng... Hình lấy từ scripts/sea_kit.gd.
## plan() chạy ở luồng phụ: rải cây đá của MỘT ô (scripts/sea_floor.gd) theo sinh cảnh, độ sâu, độ dốc, seed cố định theo ô; trả về
## buffer MultiMesh theo góc phần tư ô + danh sách khối đặc + kế hoạch thả sinh vật. steps() ở luồng chính: từng bước nhỏ để rải nhiều khung.

const TOP_LIMIT := -7.5          # ngoài khơi không gì mọc cao hơn mức này (sống tàu lớn nhất ở -6 m)
const ROCK_STEP := 0.25          # cỡ đá làm tròn để dùng chung khối va chạm
const FAR := 96.0
const FORM_FAR := 150.0
const HARD_MIN := 0.42           # san hô cứng từ bán kính này trở lên là vật cản thật (người lặn, cá)

## Loại còn vẽ bằng sea_prop (màu đỉnh sRGB): loại -> [vật liệu, tầm nhìn (m)]
const KINDS := {
	"shell": ["coral", 30.0], "clam": ["coral", 60.0], "pen": ["glow", 90.0], "worms": ["glow", 84.0], "bulb": ["glow", 90.0], "smoker": ["coral", 100.0],
	"shade": ["shade", 34.0],
}

## Bán kính quầng tối sát chân (m, ở cỡ 1) của loại cũ; loại trong SeaKit xem SeaKit.KIT.
const SHADE := {"clam": 0.80, "pen": 0.30, "worms": 0.60, "bulb": 0.25, "smoker": 1.30, "kelp": 0.55}

const PAL := {
	"clam": [Color(0.78, 0.74, 0.66)], "shell": [Color(0.86, 0.78, 0.68), Color(0.80, 0.66, 0.58), Color(0.74, 0.70, 0.62)],
	"pen": [Color(0.30, 0.80, 1.0), Color(0.52, 0.44, 1.0), Color(0.24, 1.0, 0.76)],
	"bulb": [Color(0.26, 0.92, 1.0), Color(0.90, 0.46, 1.0), Color(0.40, 1.0, 0.62)],
	"worms": [Color(1.0, 1.0, 1.0)],
}

## Lớp phủ mịn khắp ô theo sinh cảnh: [xác suất mỗi ô 1,6 m, {loại: trọng số}].
const CARPET := {
	SeaFloor.REEF: [0.80, {"stag": 3.0, "brain": 3.2, "leaf": 1.6, "horn": 0.9, "table": 0.9, "tube": 1.0, "sponge": 0.4, "finger": 1.3, "whip": 2.2, "fan": 2.2, "anemone": 0.3, "soft": 0.4, "brown": 1.0, "red": 0.7}],
	SeaFloor.KELP: [0.50, {"brown": 4.0, "red": 3.0, "finger": 0.8, "anemone": 0.5, "urchin": 1.0, "star": 0.3, "whip": 0.5}],
	SeaFloor.GRASS: [0.07, {"tuft": 2.0, "star": 0.5, "conch": 0.8, "urchin": 0.5, "finger": 0.8, "sponge": 0.2}],
	SeaFloor.ROCK: [0.55, {"brown": 2.6, "red": 2.0, "whip": 2.0, "fan": 1.8, "finger": 1.5, "sponge": 0.4, "brain": 0.8, "urchin": 1.2, "star": 0.4}],
	SeaFloor.COLD: [0.58, {"brown": 3.2, "red": 2.6, "soft": 1.8, "anemone": 1.2, "finger": 1.2, "star": 1.0, "urchin": 1.4}],
	SeaFloor.DEEP: [0.035, {"star": 1.0, "urchin": 1.0, "whip": 1.0, "pen": 0.6}],
	SeaFloor.SAND: [0.10, {"tuft": 2.0, "star": 1.2, "shell": 1.4, "conch": 0.5, "whip": 0.7, "urchin": 0.4, "brown": 0.7, "finger": 0.3}],
}

const FILL := {"finger": 2.0, "red": 1.6, "brown": 1.4, "stag": 1.4, "brain": 1.2, "leaf": 0.8, "whip": 1.0, "fan": 0.8, "soft": 0.6, "tuft": 0.6, "anemone": 0.3, "urchin": 0.4}
const SHORE_WARM := {"brain": 2.4, "stag": 1.8, "horn": 1.0, "leaf": 1.0, "finger": 1.4, "fan": 1.4, "whip": 1.6, "tube": 0.6, "brown": 2.2, "red": 1.0, "urchin": 1.0, "anemone": 0.3, "table": 0.4}
const SHORE_COLD := {"brown": 4.0, "red": 2.4, "urchin": 1.6, "star": 0.8, "anemone": 1.0, "soft": 0.8}

static var _meshes := {}
static var _mats := {}
static var _shapes := {}         # "biến thể:cỡ" -> ConvexPolygonShape3D  # no-tr


# ---------- Luồng phụ ----------

## Bộ rải của một ô: giữ mảng độ cao và luật "chỗ này có được mọc không".
class Bed:
	var fl: SeaFloor
	var o: Vector2
	var hs: PackedFloat32Array
	var bio: PackedVector2Array
	var reg: Dictionary
	var rng := RandomNumberGenerator.new()
	var mm := {}                 # "lưới:góc phần tư" -> PackedFloat32Array (16 số / cây)  # no-tr
	var rocks := {}              # biến thể -> PackedFloat32Array
	var rock_list: Array = []    # [biến thể, cỡ, Transform3D] cho va chạm
	var things: Array = []       # [lưới, cỡ, Transform3D]: khối đá lớn, đồ chìm
	var hard: Array = []         # [Vector3 cục bộ, bán kính]: san hô cứng to
	var solids: Array = []
	var fauna: Array = []
	var near := {}               # ô 4 m -> [[Vector3 cục bộ, r]]: phần đặc của khối đá lớn, cây không mọc xuyên vào
	var base_v := 0
	var shore: Island = null     # đang trồng trên thềm của đảo này
	var shore_o := Vector2.ZERO

	func h(lx: float, lz: float) -> float:
		return SeaFloor.grid_h(hs, lx, lz)

	## Thềm nông quanh bờ đảo do lưới đất của đảo lo (scripts/seabed.gd chỉ trồng cụm lớn): đảo ở đó, hoặc null.
	func shore_at(lx: float, lz: float) -> Island:
		var y := h(lx, lz)
		if y < -9.9 or y > -1.3 or not inside(lx, lz):
			return null
		var p := o + Vector2(lx, lz)
		for q: Vector2 in reg["ports"]:
			if p.distance_to(q) < 110.0:
				return null
		for e: Array in reg["isl"]:
			if SeaFloor.carpeted(e, p):
				return e[0]
		return null

	## Độ cao mặt đất thật: trên thềm của đảo thì hỏi đảo (lưới ô 2,4 m quá thô cho sườn bãi).
	func y_at(lx: float, lz: float) -> float:
		return shore.height_local(o.x + lx - shore_o.x, o.y + lz - shore_o.y) if shore != null else h(lx, lz)

	func b(lx: float, lz: float) -> Vector2:
		var i := clampi(roundi(lx / SeaFloor.STEP), 0, SeaFloor.N)
		var j := clampi(roundi(lz / SeaFloor.STEP), 0, SeaFloor.N)
		return bio[j * (SeaFloor.N + 1) + i]

	func inside(lx: float, lz: float) -> bool:
		return lx >= 0.0 and lz >= 0.0 and lx < SeaFloor.TILE and lz < SeaFloor.TILE

	## Chỗ trống trong biển khơi: không trên đất, không trong điểm lặn, không trước cảng, không chỗ Seabed đã lo.
	func open_at(lx: float, lz: float, r := 0.0) -> bool:
		if not inside(lx, lz):
			return false
		var y := h(lx, lz)
		if y > -1.6:
			return false
		var p := o + Vector2(lx, lz)
		if y > -9.7:
			for e: Array in reg["isl"]:
				if SeaFloor.carpeted(e, p):
					return false
		for s: Dictionary in reg["sites"]:
			if p.distance_to(s["c"]) < float(s["r"]) * 0.80 + r:
				return false
		for q: Vector2 in reg["ports"]:
			if p.distance_to(q) < 110.0 + r:
				return false
		return true

	func top_limit(lx: float, lz: float) -> float:
		return SeaFlora.TOP_LIMIT if h(lx, lz) < -11.0 else -0.7

	## id: lưới của SeaKit hoặc loại cũ trong KINDS. Mỗi góc phần tư ô một MultiMesh để mức chi tiết và tầm nhìn chọn sát hơn.
	func put(id: String, xf: Transform3D, c: Color) -> void:
		var q := (1 if xf.origin.x > 0.0 else 0) + (2 if xf.origin.z > 0.0 else 0)
		_push(mm, "%s:%d" % [id, q], SeaFlora._row(xf, c))

	## Packed*Array là kiểu giá trị: lấy ra, nối, gán lại (nối thẳng qua "as" là nối vào bản sao rồi mất).
	func _push(d: Dictionary, k: Variant, row: PackedFloat32Array) -> void:
		var a: PackedFloat32Array = d.get(k, PackedFloat32Array())
		d[k] = null
		a.append_array(row)
		d[k] = a

	func in_solid(p: Vector3, r := 0.0) -> bool:
		for e: Array in near.get(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)), []):
			if p.distance_to(e[0]) < float(e[1]) + r:
				return true
		return false

	func pick(kind: String) -> Array:
		if SeaKit.VAR.has(kind):
			return SeaKit.pick(kind, rng)
		return [kind, col(kind)]

	## Đặt một cây ở (lx, lz) trên đáy. s = cỡ (đã tính theo lưới mới), sink = lún (theo cỡ).
	func plant(kind: String, lx: float, lz: float, s: float, sink := 0.05, tilt := 0.12) -> bool:
		if shore == null and not open_at(lx, lz):
			return false
		var y := y_at(lx, lz)
		if in_solid(local(lx, y + 0.15, lz), 0.05):
			return false
		var p := pick(kind)
		var kit: Array = SeaKit.KIT.get(p[0], [])
		var tall := float(kit[3]) if not kit.is_empty() else 0.8
		var room := top_limit(lx, lz) - y if shore == null else -0.45 - y
		if tall * s > room:
			var k := room / (tall * s)
			if k < 0.35:
				return false
			s *= k
		# Nghiêng theo mặt đáy một phần, còn lại vươn thẳng lên.
		var n := Vector3(y_at(lx - 0.5, lz) - y_at(lx + 0.5, lz), 1.0, y_at(lx, lz - 0.5) - y_at(lx, lz + 0.5))
		var up := (n.normalized() + Vector3.UP * (0.4 if tall < 0.3 else 1.4)).normalized()
		var x := up.cross(Vector3(0.0, 0.0, 1.0)).normalized()
		var bs := Basis(x, up, x.cross(up)) * Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-tilt, tilt))
		var sq := rng.randf_range(0.85, 1.15)
		put(p[0], Transform3D(bs.scaled_local(Vector3(s, s * sq, s)), local(lx, y - sink * s, lz)), p[1])
		if not kit.is_empty():
			shade(lx, lz, float(kit[1]) * s * 1.35)
			var r := float(kit[2]) * s
			if r >= SeaFlora.HARD_MIN:
				var c := local(lx, y + minf(tall * s * 0.45, r * 0.6), lz)
				hard.append([c, r * 0.9])
				solids.append([Vector3(o.x + lx, c.y, o.y + lz), r])
			elif tall * s > 0.75:
				solids.append([Vector3(o.x + lx, y + tall * s * 0.55, o.y + lz), tall * s * 0.42])      # mềm nhưng cao: cá vòng qua
		else:
			shade(lx, lz, float(SeaFlora.SHADE.get(kind, 0.0)) * s)
		return true

	## Quầng tối sát chân, nằm theo mặt đáy.
	func shade(lx: float, lz: float, r: float, dark := 0.62) -> void:
		if r < 0.28:
			return
		var n := Vector3(y_at(lx - 0.6, lz) - y_at(lx + 0.6, lz), 1.2, y_at(lx, lz - 0.6) - y_at(lx, lz + 0.6))
		put("shade", SeaFlora.shade_xf(local(lx, y_at(lx, lz), lz), n, r), Color(dark, dark, dark))

	func local(lx: float, y: float, lz: float) -> Vector3:
		return Vector3(lx - SeaFloor.TILE * 0.5, y, lz - SeaFloor.TILE * 0.5)

	## Đá tảng (khối đặc). Trả tâm toạ độ cục bộ ô, hoặc INF nếu không đặt được.
	func rock(lx: float, lz: float, s: float, lift := 0.0) -> Vector3:
		s = maxf(SeaFlora.ROCK_STEP, snappedf(s, SeaFlora.ROCK_STEP))
		if not open_at(lx, lz, s):
			return Vector3.INF
		var y := h(lx, lz) + lift
		if y + s * 0.8 > top_limit(lx, lz):
			s = snappedf((top_limit(lx, lz) - y) / 0.8 - 0.12, SeaFlora.ROCK_STEP)
			if s < SeaFlora.ROCK_STEP:
				return Vector3.INF
		var v := (base_v + rng.randi() % 3) % 8
		var bs := Basis(Vector3.UP, rng.randf() * TAU)
		if lift > 0.3:
			bs = bs * Basis(Vector3.RIGHT, rng.randf() * TAU)
		var c := local(lx, y - 0.12 * s, lz)
		var xf := Transform3D(bs.scaled(Vector3.ONE * s), c)
		_push(rocks, v, SeaFlora._row12(xf))
		if s >= 0.5:
			rock_list.append([v, s, Transform3D(bs, c)])
			solids.append([Vector3(o.x + lx, c.y, o.y + lz), s * 1.12])
			_near([c, s * 0.85])
		if lift < 0.3:
			shade(lx, lz, s * 1.55, 0.8)
		return c

	func _near(e: Array) -> void:
		var c: Vector3 = e[0]
		var r := float(e[1]) + 0.3
		for kz in range(floori((c.z - r) / 4.0), floori((c.z + r) / 4.0) + 1):
			for kx in range(floori((c.x - r) / 4.0), floori((c.x + r) / 4.0) + 1):
				var k := Vector2i(kx, kz)
				if not near.has(k):
					near[k] = []
				(near[k] as Array).append(e)

	## Khối đá lớn hoặc đồ chìm ở (lx, lz): xf.origin tính theo ô. Ghi luôn phần đặc.
	func thing(id: String, k: float, xf: Transform3D) -> void:
		things.append([id, k, xf])
		var bl := SeaKit.balls(id)
		for i in range(0, bl.size(), 4):
			var c := xf * (Vector3(bl[i], bl[i + 1], bl[i + 2]) * k)
			var r := bl[i + 3] * k
			_near([c, r])
			if r > 0.22:
				solids.append([Vector3(o.x + SeaFloor.TILE * 0.5 + c.x, c.y, o.y + SeaFloor.TILE * 0.5 + c.z), r])

	## Thấp nhất, cao nhất của đáy trong vòng r.
	func span(lx: float, lz: float, r: float) -> Vector2:
		var lo := h(lx, lz)
		var hi := lo
		for i in 8:
			var a := TAU * i / 8.0
			var y := h(lx + cos(a) * r, lz + sin(a) * r)
			lo = minf(lo, y)
			hi = maxf(hi, y)
		return Vector2(lo, hi)

	func col(kind: String) -> Color:
		var list: Array = SeaFlora.PAL.get(kind, [Color.WHITE])
		var c: Color = list[rng.randi() % list.size()]
		c.v = clampf(c.v * rng.randf_range(0.82, 1.06), 0.0, 1.0)
		return c


static func shade_xf(p: Vector3, n: Vector3, r: float) -> Transform3D:
	n = n.normalized()
	var x := n.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(x * r, n, x.cross(n) * r), p + n * 0.02)


static func _row(xf: Transform3D, c: Color) -> PackedFloat32Array:
	var b := xf.basis
	return PackedFloat32Array([b.x.x, b.y.x, b.z.x, xf.origin.x, b.x.y, b.y.y, b.z.y, xf.origin.y,
		b.x.z, b.y.z, b.z.z, xf.origin.z, c.r, c.g, c.b, c.a])


static func _row12(xf: Transform3D) -> PackedFloat32Array:
	var b := xf.basis
	return PackedFloat32Array([b.x.x, b.y.x, b.z.x, xf.origin.x, b.x.y, b.y.y, b.z.y, xf.origin.y,
		b.x.z, b.y.z, b.z.z, xf.origin.z])


static func plan(fl: SeaFloor, key: Vector2i, o: Vector2, hs: PackedFloat32Array, bio: PackedVector2Array, reg: Dictionary) -> Dictionary:
	var bed := Bed.new()
	bed.fl = fl
	bed.o = o
	bed.hs = hs
	bed.bio = bio
	bed.reg = reg
	bed.rng.seed = hash("day_%d_%d" % [key.x, key.y])
	bed.base_v = bed.rng.randi() % 8
	var rng := bed.rng
	var T := SeaFloor.TILE
	var top := _main_biome(bed)
	_cliffs(bed)
	_forms(bed, top)
	_relics(bed, top)
	# Chia ô thành 9 khoảnh, mỗi khoảnh một cụm theo sinh cảnh ngay chỗ đó: vùng chuyển tiếp tự trộn vào nhau.
	for gz in 3:
		for gx in 3:
			var lx := (gx + rng.randf_range(0.2, 0.8)) * T / 3.0
			var lz := (gz + rng.randf_range(0.2, 0.8)) * T / 3.0
			var b := bed.b(lx, lz)
			var kind := int(b.x)
			if rng.randf() > lerpf(0.25, 1.0, b.y):
				kind = SeaFloor.SAND
			if not bed.open_at(lx, lz) or bed.in_solid(bed.local(lx, bed.h(lx, lz), lz), 1.0):
				continue
			match kind:
				SeaFloor.REEF: _reef(bed, lx, lz)
				SeaFloor.KELP: _kelp_bed(bed, lx, lz)
				SeaFloor.GRASS: _meadow(bed, lx, lz)
				SeaFloor.ROCK: _crag(bed, lx, lz)
				SeaFloor.COLD: _cold(bed, lx, lz)
				SeaFloor.DEEP: _deep(bed, lx, lz)
				_: _sand(bed, lx, lz)
	_carpet(bed)
	SeaFauna.plan(bed, top)
	return {"mm": bed.mm, "rocks": bed.rocks, "rock_list": bed.rock_list, "things": bed.things, "hard": bed.hard, "solids": bed.solids, "fauna": bed.fauna, "biome": top}


static func _main_biome(bed: Bed) -> int:
	var count := {}
	for k: Vector2 in bed.bio:
		var b := int(k.x) if k.y > 0.4 else SeaFloor.SAND
		count[b] = int(count.get(b, 0)) + 1
	var top := SeaFloor.SAND
	for b2: int in count:
		if int(count[b2]) > int(count.get(top, 0)):
			top = b2
	return top


static func _ring(rng: RandomNumberGenerator, lx: float, lz: float, r0: float, r1: float) -> Vector2:
	var a := rng.randf() * TAU
	var r := sqrt(rng.randf_range(r0 * r0 / maxf(r1 * r1, 0.01), 1.0)) * r1
	return Vector2(lx + cos(a) * r, lz + sin(a) * r)


## Cỡ của một cây san hô / bọt biển theo loại.
static func _size(kind: String, rng: RandomNumberGenerator) -> float:
	match kind:
		"brain": return rng.randf_range(0.5, 1.9) * (1.35 if rng.randf() < 0.12 else 1.0)
		"stag": return rng.randf_range(0.7, 1.6)
		"horn": return rng.randf_range(0.8, 1.7)
		"table": return rng.randf_range(0.8, 1.9)
		"leaf": return rng.randf_range(0.6, 1.6)
		"tube": return rng.randf_range(0.7, 1.8)
		"sponge": return rng.randf_range(0.5, 1.5)
		"finger", "soft": return rng.randf_range(0.7, 1.7)
		"fan": return rng.randf_range(0.7, 2.0)
		"whip": return rng.randf_range(0.6, 1.5)
		"anemone": return rng.randf_range(0.4, 0.85)
		"star": return rng.randf_range(0.8, 1.7)
		"urchin": return rng.randf_range(0.8, 1.5)
		"tuft": return rng.randf_range(0.8, 1.5)
		"grass": return rng.randf_range(0.8, 1.3)
		"brown": return rng.randf_range(0.7, 1.7)
		"red": return rng.randf_range(0.8, 1.9)
		"conch": return rng.randf_range(1.2, 2.2)
		"crust": return rng.randf_range(0.6, 1.6)
	return rng.randf_range(0.8, 1.5)


static func _weighted(w: Dictionary, r: float) -> String:
	var sum := 0.0
	for k: String in w:
		sum += float(w[k])
	r *= sum
	for k2: String in w:
		r -= float(w[k2])
		if r <= 0.0:
			return k2
	return w.keys()[0]


# ---------- Khối đá lớn ----------

## Vách đá áp vào sườn dốc: lưng chìm vào sườn, mặt trước nhìn xuống vực.
static func _cliffs(bed: Bed) -> void:
	var rng := bed.rng
	var got: Array = []
	for t in 40:
		var lx := rng.randf_range(5.0, SeaFloor.TILE - 5.0)
		var lz := rng.randf_range(5.0, SeaFloor.TILE - 5.0)
		var g := Vector2(bed.h(lx + 2.4, lz) - bed.h(lx - 2.4, lz), bed.h(lx, lz + 2.4) - bed.h(lx, lz - 2.4)) / 4.8
		var s := g.length()
		if s < 0.42 or bed.h(lx, lz) > -12.5 or got.size() >= 5:
			continue
		if got.any(func(q: Vector2) -> bool: return q.distance_to(Vector2(lx, lz)) < 8.5) or not bed.open_at(lx, lz, 5.0):
			continue
		var d := -g / s
		var id: String = "vach_a" if rng.randf() < 0.45 else "vach_b"
		var k: float = SeaKit.SIZES[rng.randi() % 4]
		var foot := bed.h(clampf(lx + d.x * 2.6 * k, 0.0, SeaFloor.TILE - 0.1), clampf(lz + d.y * 2.6 * k, 0.0, SeaFloor.TILE - 0.1))
		if foot + 8.6 * k > bed.top_limit(lx, lz) and id == "vach_a" or foot + 6.3 * k > bed.top_limit(lx, lz):
			continue
		# Cao hơn sườn sau lưng quá nhiều thì lưng phẳng lộ ra.
		var back := bed.h(clampf(lx - d.x * 3.4 * k, 0.0, SeaFloor.TILE - 0.1), clampf(lz - d.y * 3.4 * k, 0.0, SeaFloor.TILE - 0.1))
		if back - foot < (4.0 if id == "vach_a" else 2.8) * k:
			continue
		got.append(Vector2(lx, lz))
		_form(bed, id, k, Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), bed.local(lx, foot, lz)))


## Vòm, hang bơi qua, mái đá, cột đá, mô đá: tuỳ sinh cảnh.
static func _forms(bed: Bed, top: int) -> void:
	var rng := bed.rng
	var want: Array = []
	match top:
		SeaFloor.ROCK:
			want = [["hang_a", 0.34], ["vom_a", 0.30], ["mai_a", 0.45], ["cot_a", 0.45], ["cot_b", 0.55], ["mo_c", 0.7], ["mo_a", 0.8], ["vom_b", 0.25]]
		SeaFloor.REEF:
			want = [["mo_c", 0.75], ["mo_a", 0.85], ["mo_b", 0.85], ["mai_a", 0.24], ["hang_a", 0.14], ["vom_b", 0.20], ["cot_b", 0.25]]
		SeaFloor.COLD:
			want = [["mo_c", 0.6], ["mo_a", 0.6], ["cot_a", 0.32], ["cot_b", 0.30], ["mai_a", 0.24], ["vom_a", 0.12], ["hang_a", 0.10]]
		SeaFloor.KELP:
			want = [["mo_a", 0.6], ["mo_b", 0.6], ["cot_b", 0.20], ["mai_a", 0.12]]
		SeaFloor.DEEP:
			want = [["cot_a", 0.35], ["mo_c", 0.4], ["cot_b", 0.3], ["vom_a", 0.10]]
		SeaFloor.GRASS:
			want = [["mo_b", 0.35]]
		_:
			want = [["mo_b", 0.20], ["mo_a", 0.12], ["vom_b", 0.05], ["mai_a", 0.06], ["cot_b", 0.05]]
	for w: Array in want:
		if rng.randf() > float(w[1]):
			continue
		var id: String = w[0]
		var k: float = SeaKit.SIZES[rng.randi() % 4]
		var dim: Array = SeaKit.FORMS[id]
		var r := float(dim[0]) * k
		for t in 6:
			var m := minf(r * 0.9, 9.0)
			var lx := rng.randf_range(m, SeaFloor.TILE - m)
			var lz := rng.randf_range(m, SeaFloor.TILE - m)
			if not bed.open_at(lx, lz, r) or bed.h(lx, lz) > -12.6:
				continue
			var sp := bed.span(lx, lz, r * 0.75)
			var y := sp.x + 0.25
			if sp.y - sp.x > 1.9 * k + 0.4 or y + float(dim[1]) * k > bed.top_limit(lx, lz):
				continue
			if _taken(bed, lx, lz, r):
				continue
			_form(bed, id, k, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), bed.local(lx, y, lz)))
			break


static func _taken(bed: Bed, lx: float, lz: float, r: float) -> bool:
	var p := bed.local(lx, 0.0, lz)
	for t: Array in bed.things:
		var q: Vector3 = (t[2] as Transform3D).origin
		var r2 := float((SeaKit.FORMS[t[0]] as Array)[0]) * float(t[1]) if SeaKit.FORMS.has(t[0]) else 3.0
		if Vector2(p.x - q.x, p.z - q.z).length() < (r + r2) * 0.85:
			return true
	return false


## Đặt khối đá và cho sinh vật bám lên những chỗ đã đánh dấu sẵn trên mặt nó.
static func _form(bed: Bed, id: String, k: float, xf: Transform3D) -> void:
	bed.thing(id, k, xf)
	var c := xf.origin
	bed.shade(c.x + SeaFloor.TILE * 0.5, c.z + SeaFloor.TILE * 0.5, float((SeaKit.FORMS[id] as Array)[0]) * k * 1.15, 0.7)
	_overgrow(bed, id, k, xf, 0.55)


const ON_TOP := {
	SeaFloor.REEF: {"brain": 3.0, "stag": 2.0, "leaf": 2.0, "tube": 1.2, "fan": 2.2, "whip": 2.0, "finger": 1.4, "crust": 2.0, "sponge": 0.5, "horn": 0.7, "table": 0.8, "brown": 0.6},
	SeaFloor.ROCK: {"fan": 1.6, "whip": 1.8, "finger": 1.4, "crust": 2.4, "brown": 2.4, "red": 2.0, "brain": 0.8, "tube": 0.6, "urchin": 0.8},
	SeaFloor.COLD: {"brown": 2.6, "red": 2.6, "crust": 2.4, "anemone": 1.0, "soft": 1.8, "finger": 1.0, "urchin": 1.0, "star": 0.8, "barnacle": 2.0},
	SeaFloor.KELP: {"brown": 3.0, "red": 3.0, "crust": 2.0, "finger": 1.0, "urchin": 1.0, "anemone": 0.6},
	SeaFloor.DEEP: {"crust": 1.0, "whip": 1.0, "finger": 0.6, "bulb": 0.5},
	SeaFloor.GRASS: {"brown": 2.0, "crust": 2.0, "finger": 1.4, "whip": 1.0, "brain": 0.7},
	SeaFloor.SAND: {"crust": 2.0, "whip": 1.6, "finger": 1.4, "brown": 1.6, "fan": 1.2, "brain": 0.6},
}
const ON_SIDE := {"crust": 3.0, "finger": 1.8, "fan": 1.6, "red": 1.2, "whip": 0.8, "tube": 0.8, "leaf": 0.8}
const UNDER := {"crust": 4.0, "finger": 2.0, "red": 0.6}


static func _overgrow(bed: Bed, id: String, k: float, xf: Transform3D, p: float) -> void:
	var rng := bed.rng
	var sp := SeaKit.spots(id)
	var bio := int(bed.b(clampf(xf.origin.x + SeaFloor.TILE * 0.5, 0.0, 47.9), clampf(xf.origin.z + SeaFloor.TILE * 0.5, 0.0, 47.9)).x)
	p *= SeaKit.dens * (0.35 if bio == SeaFloor.DEEP else (0.7 if bio in [SeaFloor.SAND, SeaFloor.GRASS] else 1.0))
	for i in range(0, sp.size(), 7):
		if rng.randf() > p:
			continue
		var at := xf * (Vector3(sp[i], sp[i + 1], sp[i + 2]) * k)
		var n := xf.basis * Vector3(sp[i + 3], sp[i + 4], sp[i + 5])
		var lx := at.x + SeaFloor.TILE * 0.5
		var lz := at.z + SeaFloor.TILE * 0.5
		if at.y < bed.h(lx, lz) - 0.05:
			continue
		var t := int(sp[i + 6])
		var kind := _weighted(ON_TOP[bio] if t == 0 else (ON_SIDE if t == 1 else UNDER), rng.randf())
		if bio in [SeaFloor.COLD, SeaFloor.KELP, SeaFloor.DEEP] and kind in ["fan", "tube", "leaf"]:
			kind = "crust"
		var s := _size(kind, rng) * (0.62 if t == 0 else 0.5)
		if kind == "crust":
			s = rng.randf_range(0.6, 1.5)
		var pk := bed.pick(kind)
		var up := n if kind in ["crust", "barnacle", "star", "urchin", "bulb"] else (n + Vector3.UP * (0.7 if t == 0 else 0.35)).normalized()
		var x := up.cross(Vector3(0.31, 0.17, 0.93)).normalized()
		var bs := Basis(x, up, x.cross(up)) * Basis(Vector3.UP, rng.randf() * TAU)
		bed.put(pk[0], Transform3D(bs.scaled_local(Vector3.ONE * s), at - n * 0.05 * s), pk[1])


# ---------- Dấu vết con người ----------

static func _relics(bed: Bed, top: int) -> void:
	var rng := bed.rng
	var r := rng.randf()
	var lx := rng.randf_range(11.0, SeaFloor.TILE - 11.0)
	var lz := rng.randf_range(11.0, SeaFloor.TILE - 11.0)
	if not bed.open_at(lx, lz, 9.0) or bed.h(lx, lz) > -11.6:
		return
	var sp := bed.span(lx, lz, 6.0)
	var flat := sp.y - sp.x < 2.2
	if r < 0.045 and flat:
		_hulk(bed, lx, lz)
	elif r < 0.080 and flat and top != SeaFloor.DEEP:
		_ruin(bed, lx, lz)
	elif r < 0.105 and flat and top != SeaFloor.DEEP:
		_fort(bed, lx, lz)
	elif r < 0.125 and flat and top != SeaFloor.DEEP:
		for i in 4:
			_drop(bed, "v_ong", lx + (i - 1.5) * 7.6, lz + rng.randf_range(-0.5, 0.5), 0.0 + rng.randf_range(-0.07, 0.07), 0.12)
	elif r < 0.135:
		_drop(bed, "v_chuong", lx, lz, rng.randf() * TAU, 0.05)
	elif r < 0.215:
		_cargo(bed, lx, lz, rng.randi_range(4, 9), 4.5)
	elif r < 0.255:
		_drop(bed, "v_neo", lx, lz, rng.randf() * TAU, 0.05)
	elif r < 0.290:
		for i2 in rng.randi_range(1, 3):
			var q := _ring(rng, lx, lz, 0.0, 4.0)
			_drop(bed, "v_nong" if i2 > 0 else "v_phao", q.x, q.y, rng.randf() * TAU, 0.12)


## Đặt một món đồ chìm nằm theo mặt đáy, lún sink (m).
static func _drop(bed: Bed, id: String, lx: float, lz: float, yaw: float, sink := 0.1, lay := 0.0, k := 1.0) -> bool:
	if not bed.open_at(lx, lz, 1.0) or lx < 1.0 or lz < 1.0 or lx > SeaFloor.TILE - 1.0 or lz > SeaFloor.TILE - 1.0:
		return false
	var y := bed.h(lx, lz)
	var c := bed.local(lx, y, lz)
	if bed.in_solid(c + Vector3(0.0, 0.3, 0.0), 0.35):
		return false
	var n := Vector3(bed.h(lx - 1.2, lz) - bed.h(lx + 1.2, lz), 2.4, bed.h(lx, lz - 1.2) - bed.h(lx, lz + 1.2)).normalized()
	var x := n.cross(Vector3.BACK).normalized()
	var bs := Basis(x, n, x.cross(n)) * Basis(Vector3.UP, yaw)
	var lift := 0.0
	if lay != 0.0:
		var b := SeaKit.mesh(id).get_aabb()
		bs = bs * Basis(Vector3.RIGHT, lay)
		lift = b.size.z * 0.5 * k * absf(sin(lay))
	var xf := Transform3D(bs, c + n * (lift - sink))
	bed.thing(id, k, xf)
	var bb := SeaKit.mesh(id).get_aabb()
	bed.shade(lx, lz, maxf(bb.size.x, bb.size.z) * 0.55 * k, 0.72)
	if id.begins_with("v_cot") or id.begins_with("v_tuong") or id.begins_with("v_suon") or id in ["v_cong", "v_ong", "v_buom", "v_thap_canh", "v_chuong", "v_neo"]:
		_overgrow(bed, id, k, xf, 0.30)
	return true


static func _cargo(bed: Bed, lx: float, lz: float, n: int, r: float) -> void:
	var rng := bed.rng
	var jars := rng.randf() < 0.4
	for i in n:
		var q := _ring(rng, lx, lz, 0.3, r)
		var id: String = (["v_binh_dai", "v_binh_dai", "v_binh_dai", "v_chum", "v_binh"] if jars else ["v_thung", "v_thung", "v_hom_a", "v_hom_b", "v_thung_vo", "v_chum"])[rng.randi() % (5 if jars else 6)]
		var lay := 0.0
		if id in ["v_binh_dai", "v_thung"] and rng.randf() < 0.75:
			lay = PI * 0.5
		_drop(bed, id, q.x, q.y, rng.randf() * TAU, rng.randf_range(0.04, 0.18), lay)


## Xác tàu mục trơ sườn: bộ sườn, cột buồm gãy bên cạnh, pháo, neo, hàng hoá vương vãi.
static func _hulk(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	var yaw := rng.randf() * TAU
	if not _drop(bed, "v_suon" if rng.randf() < 0.5 else "v_suon_b", lx, lz, yaw, 0.15):
		return
	var side := Vector2(cos(yaw), -sin(yaw))
	var along := Vector2(sin(yaw), cos(yaw))
	var q := Vector2(lx, lz) + side * 5.2
	_drop(bed, "v_buom", q.x, q.y, yaw + rng.randf_range(-0.5, 0.5), 0.05)
	for i in rng.randi_range(2, 5):
		var c := Vector2(lx, lz) + side * rng.randf_range(-6.0, 6.0) + along * rng.randf_range(-8.0, 8.0)
		_drop(bed, "v_nong" if rng.randf() < 0.7 else "v_phao", c.x, c.y, rng.randf() * TAU, 0.10)
	var a := Vector2(lx, lz) + along * 11.0
	_drop(bed, "v_neo", a.x, a.y, rng.randf() * TAU, 0.05)
	_cargo(bed, lx, lz, rng.randi_range(4, 8), 8.0)


## Tàn tích chìm kiểu Địa Trung Hải: hàng cột đứng, cột đổ, chân tường, tượng.
static func _ruin(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	var yaw := rng.randf() * TAU
	var u := Vector2(cos(yaw), -sin(yaw))
	var v := Vector2(sin(yaw), cos(yaw))
	for side: float in [-1.0, 1.0]:
		for i in 4:
			if rng.randf() < 0.25:
				continue
			var p := Vector2(lx, lz) + u * (i - 1.5) * 4.0 + v * side * 3.6
			_drop(bed, "v_cot_a" if rng.randf() < 0.45 else "v_cot_b", p.x, p.y, rng.randf() * TAU, 0.10)
	var f := Vector2(lx, lz) + v * rng.randf_range(-0.6, 0.6)
	_drop(bed, "v_cot_nga", f.x, f.y, yaw + rng.randf_range(-0.6, 0.6), 0.10)
	var st := Vector2(lx, lz) + u * 8.2
	_drop(bed, ["v_ban", "v_ngua", "v_vua"][rng.randi() % 3], st.x, st.y, yaw - PI * 0.5, 0.12)
	var w := Vector2(lx, lz) - u * 8.6
	_drop(bed, "v_tuong_b", w.x, w.y, yaw + PI * 0.5, 0.10)
	_cargo(bed, lx, lz, 3, 6.0)


## Góc pháo đài thuộc địa sụt xuống biển: tường, cổng, vọng gác, pháo đổ.
static func _fort(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	var yaw := rng.randf() * TAU
	var u := Vector2(cos(yaw), -sin(yaw))
	var v := Vector2(sin(yaw), cos(yaw))
	var c := Vector2(lx, lz)
	_drop(bed, "v_cong", c.x, c.y, yaw, 0.12)
	_drop(bed, "v_tuong_a", (c + u * 6.4).x, (c + u * 6.4).y, yaw + rng.randf_range(-0.12, 0.12), 0.12)
	_drop(bed, "v_tuong_b", (c - u * 5.6).x, (c - u * 5.6).y, yaw + rng.randf_range(-0.12, 0.12), 0.12)
	_drop(bed, "v_thap_canh", (c - u * 9.8).x, (c - u * 9.8).y, yaw, 0.15)
	for i in 3:
		var p := c + v * rng.randf_range(2.5, 6.0) + u * rng.randf_range(-6.0, 6.0)
		_drop(bed, "v_phao" if i == 0 else "v_nong", p.x, p.y, rng.randf() * TAU, 0.10)


# ---------- Cụm theo sinh cảnh ----------

## Rắc đồ nhỏ trên cát.
static func _bits(bed: Bed, lx: float, lz: float, r: float, n: int, kinds: Array) -> void:
	for i in n:
		var q := _ring(bed.rng, lx, lz, 0.5, r)
		var k: String = kinds[bed.rng.randi() % kinds.size()]
		bed.plant(k, q.x, q.y, _size(k, bed.rng), -0.01)


## Rạn san hô nhiệt đới: một tảng đá phủ kín san hô, quanh chân là bãi sừng hươu, san hô bàn, quạt biển.
static func _reef(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	var s := rng.randf_range(1.2, 3.0)
	var c := bed.rock(lx, lz, s)
	if c != Vector3.INF:
		s = snappedf(s, ROCK_STEP)
		for i in int((8 + s * 6.0) * SeaKit.dens):
			# Bám trên mặt đá (hơi lún vào đá cho liền).
			var a := rng.randf() * TAU
			var th := rng.randf_range(0.0, 1.15)
			var n := Vector3(cos(a) * sin(th), cos(th), sin(a) * sin(th))
			var p := c + Vector3(n.x * s * 0.96, n.y * s * 0.58, n.z * s * 0.96)
			var k := _weighted(ON_TOP[SeaFloor.REEF], rng.randf())
			var ks := _size(k, rng) * 0.6
			if p.y + ks * 1.2 > bed.top_limit(lx, lz):
				continue
			var up := (n + Vector3.UP * (0.2 if k == "crust" else 0.9)).normalized()
			var x := up.cross(Vector3(sin(a), 0.0, cos(a) + 0.01)).normalized()
			var pk := bed.pick(k)
			bed.put(pk[0], Transform3D(Basis(x, up, x.cross(up)).scaled_local(Vector3.ONE * ks), p - up * 0.08), pk[1])
	if rng.randf() < 0.35:
		var q2 := _ring(rng, lx, lz, s * 1.2, 7.0)
		bed.plant("clam", q2.x, q2.y, rng.randf_range(0.8, 1.3), 0.06)
	_bits(bed, lx, lz, 9.0, 3, ["star", "shell", "conch", "urchin"])


## Rừng tảo bẹ: thân cao từ đáy lên gần mặt nước, ghép từ các đốt 4 m.
static func _kelp_bed(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	for i in int(rng.randi_range(13, 20) * lerpf(0.6, 1.0, SeaKit.dens)):
		var q := _ring(rng, lx, lz, 0.0, 9.0)
		if not bed.open_at(q.x, q.y):
			continue
		var y := bed.h(q.x, q.y)
		if bed.in_solid(bed.local(q.x, y + 0.2, q.y), 0.2):
			continue
		kelp(bed, q.x, q.y, minf(rng.randf_range(7.0, 19.0), TOP_LIMIT - 0.4 - y))
	for i2 in rng.randi_range(1, 3):
		var q2 := _ring(rng, lx, lz, 1.0, 8.0)
		bed.rock(q2.x, q2.y, rng.randf_range(0.5, 1.8))
	_bits(bed, lx, lz, 8.0, 4, ["urchin", "urchin", "star", "anemone"])


static func kelp(bed: Bed, lx: float, lz: float, tall: float) -> void:
	if tall < 2.0:
		return
	var y := bed.h(lx, lz)
	var bs := Basis(Vector3.UP, bed.rng.randf() * TAU)
	var c := SeaKit.tint("tao_be_goc", bed.rng)
	for e: Array in SeaKit.kelp_parts(tall):
		var cc := c
		cc.a = float(e[1]) / 64.0
		bed.put(e[0], Transform3D(bs.scaled(Vector3.ONE * float(e[2])), bed.local(lx, y - 0.08 + float(e[1]), lz)), cc)
	bed.shade(lx, lz, 0.6)


## Đồng cỏ biển: lớp phủ mịn đã trải lá; ở đây chỉ thêm đồ lẻ.
static func _meadow(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	_bits(bed, lx, lz, 10.0, 3, ["star", "conch", "shell", "shell"])
	if rng.randf() < 0.3:
		var q2 := _ring(rng, lx, lz, 1.0, 9.0)
		bed.rock(q2.x, q2.y, rng.randf_range(0.5, 1.2))


## Bãi đá và khe: tảng chồng tảng.
static func _crag(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	var big := bed.rock(lx, lz, rng.randf_range(1.6, 3.6))
	for i2 in rng.randi_range(4, 8):
		var q := _ring(rng, lx, lz, 2.5, 8.0)
		bed.rock(q.x, q.y, rng.randf_range(0.5, 2.2))
	if big != Vector3.INF and rng.randf() < 0.6:
		bed.rock(lx + rng.randf_range(-1.5, 1.5), lz + rng.randf_range(-1.5, 1.5), rng.randf_range(1.0, 1.8), 1.8)
	_bits(bed, lx, lz, 9.0, 4, ["urchin", "urchin", "star", "anemone", "shell"])


## Vùng nước lạnh gần khu tuyết: đá nhạt màu phủ tảo nâu, tảo đỏ, hải quỳ, nhím biển; chỗ vừa tầm có tảo bẹ cao.
static func _cold(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	for i in rng.randi_range(3, 6):
		var q := _ring(rng, lx, lz, 0.0, 7.0)
		bed.rock(q.x, q.y, rng.randf_range(0.5, 2.4))
	var y := bed.h(lx, lz)
	if y > -31.0 and y < -14.0 and rng.randf() < 0.42:
		for i2 in int(rng.randi_range(7, 13) * lerpf(0.6, 1.0, SeaKit.dens)):
			var q2 := _ring(rng, lx, lz, 0.0, 6.5)
			if bed.open_at(q2.x, q2.y) and not bed.in_solid(bed.local(q2.x, bed.h(q2.x, q2.y) + 0.2, q2.y), 0.2):
				kelp(bed, q2.x, q2.y, minf(rng.randf_range(6.0, 15.0), TOP_LIMIT - 0.4 - bed.h(q2.x, q2.y)))
	_bits(bed, lx, lz, 9.0, 6, ["star", "urchin", "urchin", "anemone", "shell"])


## Vùng sâu tối: bút biển, chuông phát sáng, ống khói nóng có giun ống.
static func _deep(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	if rng.randf() < 0.16 and bed.open_at(lx, lz, 2.0):
		var y := bed.h(lx, lz)
		for i in rng.randi_range(2, 4):
			var q := _ring(rng, lx, lz, 0.0, 2.4)
			if not bed.open_at(q.x, q.y):
				continue
			var s := rng.randf_range(0.8, 1.8)
			bed.put("smoker", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(s, s * 1.3, s)), bed.local(q.x, bed.h(q.x, q.y) - 0.2, q.y)), Color(0.34, 0.31, 0.29))
			bed.solids.append([Vector3(bed.o.x + q.x, y + s, bed.o.y + q.y), s * 1.1])
			bed.shade(q.x, q.y, float(SHADE["smoker"]) * s)
			bed.fauna.append({"k": "smoke", "p": Vector3(bed.o.x + q.x, bed.h(q.x, q.y) + s * 3.4, bed.o.y + q.y)})
		for i2 in 14:
			var q2 := _ring(rng, lx, lz, 2.0, 5.0)
			bed.plant("worms", q2.x, q2.y, rng.randf_range(0.6, 1.5))
	for i3 in rng.randi_range(5, 10):
		var q3 := _ring(rng, lx, lz, 0.0, 9.0)
		var k: String = ["pen", "pen", "bulb"][rng.randi() % 3]
		bed.plant(k, q3.x, q3.y, rng.randf_range(0.6, 1.8))
	for i4 in rng.randi_range(0, 2):
		var q4 := _ring(rng, lx, lz, 1.0, 8.0)
		bed.rock(q4.x, q4.y, rng.randf_range(0.6, 2.6))
	_bits(bed, lx, lz, 9.0, 2, ["star", "urchin"])


## Bãi cát: thưa, vài tảng đá lẻ có sinh vật tụ quanh.
static func _sand(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	if rng.randf() < 0.45:
		var c := bed.rock(lx, lz, rng.randf_range(0.5, 1.8))
		if c != Vector3.INF:
			var q2 := _ring(rng, lx, lz, 1.5, 3.5)
			bed.rock(q2.x, q2.y, rng.randf_range(0.5, 1.0))
			for i in int(6 * SeaKit.dens):
				var q := _ring(rng, lx, lz, 0.8, 3.2)
				var k: String = ["whip", "finger", "brown", "red", "fan", "tuft"][rng.randi() % 6]
				bed.plant(k, q.x, q.y, _size(k, rng) * 0.85)


## Lớp phủ mịn: lưới 1,6 m có lệch ngẫu nhiên. San hô mọc thành đám cùng loài (nhiễu chọn loài trội), cỏ biển thành thảm.
static func _carpet(bed: Bed) -> void:
	var rng := bed.rng
	var fl := bed.fl
	var n := int(SeaFloor.TILE / 1.6)
	for j in n:
		for i in n:
			var lx := (i + rng.randf()) * 1.6
			var lz := (j + rng.randf()) * 1.6
			var b := bed.b(lx, lz)
			var kind := int(b.x)
			var roll := rng.randf()
			if rng.randf() > smoothstep(0.0, 0.55, b.y):
				kind = SeaFloor.SAND
			var x := bed.o.x + lx
			var z := bed.o.y + lz
			var patchy := fl._n_fine.get_noise_2d(x * 0.55 + 300.0, z * 0.55)          # đám ~25 m
			var clump := fl._n_fine.get_noise_2d(x * 1.7 - 90.0, z * 1.7)              # đám ~8 m
			var y := bed.h(lx, lz)
			if y > -9.9:
				var isl := bed.shore_at(lx, lz)
				if isl != null:
					bed.shore = isl
					for e2: Array in bed.reg["isl"]:
						if e2[0] == isl:
							bed.shore_o = Vector2(e2[1], e2[2])
					_shore(bed, lx, lz, roll, patchy, clump)
					bed.shore = null
					continue
			# Cỏ biển: thảm kín trong đồng cỏ, dải lẻ trên cát nông.
			var lawn := 0.0
			if kind == SeaFloor.GRASS:
				lawn = smoothstep(-0.42, -0.10, patchy) * 0.96
			elif kind == SeaFloor.SAND and y > -24.0 and float(bed.reg["cold"]) < 0.5:
				lawn = smoothstep(0.30, 0.55, patchy) * 0.8
			if lawn > 0.0 and roll < lawn * lerpf(0.55, 1.0, SeaKit.dens):
				_lawn(bed, lx, lz)
				continue
			var e: Array = CARPET[kind]
			var p := float(e[0]) * SeaKit.dens
			if kind in [SeaFloor.REEF, SeaFloor.ROCK, SeaFloor.COLD, SeaFloor.KELP]:
				p *= lerpf(0.25, 1.35, smoothstep(-0.35, 0.30, clump))          # chỗ dày chỗ lộ cát, vụn
			if roll > p:
				continue
			var k := _weighted(e[1], rng.randf())
			if kind == SeaFloor.REEF and rng.randf() < 0.5:
				# Loài trội của đám này.
				var u := fposmod(patchy * 3.7 + 0.5, 1.0)
				k = ["stag", "brain", "leaf", "horn" if y > -17.0 else "leaf", "fan", "whip"][int(u * 5.99)]
			if k == "horn" and y < -18.0:
				k = "brain"
			if k == "table" and y < -30.0:
				k = "crust"
			bed.plant(k, lx, lz, _size(k, rng))
			if kind == SeaFloor.REEF and rng.randf() < 0.75 * SeaKit.dens:
				# Kẽ hở giữa các cụm lớn cũng có thứ mọc.
				var k2 := _weighted(FILL, rng.randf())
				bed.plant(k2, lx + rng.randf_range(-0.8, 0.8), lz + rng.randf_range(-0.8, 0.8), _size(k2, rng) * 0.65)


## Một khoảnh cỏ biển kín.
static func _lawn(bed: Bed, lx: float, lz: float) -> void:
	bed.plant("grass", lx, lz, _size("grass", bed.rng), 0.02, 0.05)
	for i in 3 if SeaKit.dens > 0.9 else 1:
		bed.plant("grass", lx + bed.rng.randf_range(-0.8, 0.8), lz + bed.rng.randf_range(-0.8, 0.8), _size("grass", bed.rng), 0.02, 0.05)


## Thềm nông quanh bờ: vạt cỏ, rạn viền lác đác, cát có vỏ sò; càng sát mép nước (sóng đánh) càng trống.
static func _shore(bed: Bed, lx: float, lz: float, roll: float, patchy: float, clump: float) -> void:
	var rng := bed.rng
	var y := bed.y_at(lx, lz)
	if y > -1.5 or y < -9.95:
		return
	var deep := smoothstep(-1.6, -3.2, y)
	var cold := float(bed.reg["cold"]) > 0.5
	if not cold and roll < smoothstep(0.02, 0.24, patchy) * 0.9 * deep * lerpf(0.55, 1.0, SeaKit.dens):
		_lawn(bed, lx, lz)
		return
	var reef := smoothstep(0.05, -0.30, patchy) * lerpf(0.15, 1.0, smoothstep(-0.25, 0.25, clump)) * 0.55
	if roll < (reef * deep + 0.05) * SeaKit.dens:
		var k := _weighted(SHORE_COLD if cold else SHORE_WARM, rng.randf()) if roll < reef * deep * SeaKit.dens else _weighted(CARPET[SeaFloor.SAND][1], rng.randf())
		bed.plant(k, lx, lz, _size(k, rng) * lerpf(0.6, 0.95, deep))


# ---------- Luồng chính ----------

## Các bước nhỏ đưa cây đá của một ô vào cảnh (scripts/sea_floor.gd chạy dần, mỗi khung một ít). root = nút gốc của ô, tile giữ mọi RID để thả.
static func steps(root: Node3D, plan_d: Dictionary, tile: Dictionary) -> Array:
	var out: Array = []
	tile["rids"] = []
	tile["keep"] = []
	var bio := int(plan_d["biome"])
	# Vật cứng có va chạm trước, cây sau.
	out.append(_solid_body.bind(root, plan_d, tile))
	for t: Array in plan_d["things"]:
		out.append(_add_thing.bind(root, t, tile, bio))
	for v: int in plan_d["rocks"]:
		out.append(_add_rocks.bind(root, v, plan_d["rocks"][v], tile, bio))
	for key: String in plan_d["mm"]:
		out.append(_add_plants.bind(root, key, plan_d["mm"][key], tile))
	return out


static func _inst(root: Node3D, base: RID, xf: Transform3D, mat_rid: RID, far: float, layer: int, tile: Dictionary) -> RID:
	var r := RenderingServer.instance_create2(base, root.get_world_3d().scenario)
	RenderingServer.instance_set_transform(r, root.global_transform * xf)
	RenderingServer.instance_geometry_set_material_override(r, mat_rid)
	RenderingServer.instance_geometry_set_cast_shadows_setting(r, RenderingServer.SHADOW_CASTING_SETTING_OFF)
	RenderingServer.instance_set_layer_mask(r, layer)
	RenderingServer.instance_geometry_set_visibility_range(r, 0.0, far, 0.0, 14.0 if layer == 1 else 0.0,
		RenderingServer.VISIBILITY_RANGE_FADE_SELF if layer == 1 else RenderingServer.VISIBILITY_RANGE_FADE_DISABLED)
	RenderingServer.instance_set_visible(r, bool(tile.get("on", true)))
	(tile["rids"] as Array).append(r)
	return r


static func _add_thing(root: Node3D, t: Array, tile: Dictionary, bio: int) -> void:
	var xf: Transform3D = t[2]
	_inst(root, SeaKit.mesh(t[0]).get_rid(), Transform3D(xf.basis.scaled_local(Vector3.ONE * float(t[1])), xf.origin), SeaKit.mat_of(t[0], bio).get_rid(),
		FORM_FAR if SeaKit.FORMS.has(t[0]) else 110.0, 1, tile)


static func _add_rocks(root: Node3D, v: int, buf: PackedFloat32Array, tile: Dictionary, bio: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = GeoKit.rock_mesh(v)
	mm.instance_count = buf.size() / 12
	mm.buffer = buf
	(tile["keep"] as Array).append(mm)
	var kind := "da_tho_sau" if bio == SeaFloor.DEEP else ("da_tho_lanh" if bio == SeaFloor.COLD else "da_tho")
	_inst(root, mm.get_rid(), Transform3D.IDENTITY, SeaKit.solid_mat(kind).get_rid(), FORM_FAR, 1, tile)


static func _add_plants(root: Node3D, key: String, buf: PackedFloat32Array, tile: Dictionary) -> void:
	var id := key.get_slice(":", 0)
	var kit := SeaKit.KIT.has(id)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not kit
	mm.use_custom_data = kit
	mm.mesh = SeaKit.mesh(id) if kit else mesh(id)
	mm.instance_count = buf.size() / 16
	mm.buffer = buf
	(tile["keep"] as Array).append(mm)
	_inst(root, mm.get_rid(), Transform3D.IDENTITY, (SeaKit.plant_mat(id) if kit else mat(str(KINDS[id][0]))).get_rid(),
		(SeaKit.far_of(id) if kit else float(KINDS[id][1])) + SeaFloor.TILE * 0.30, 2, tile)


## Va chạm: một body tĩnh cho cả ô; đá tảng khối lồi theo (biến thể, cỡ), khối đá lớn / đồ chìm theo hình riêng, san hô cứng là cầu.
static func _solid_body(root: Node3D, plan_d: Dictionary, tile: Dictionary) -> void:
	var list: Array = plan_d["rock_list"]
	if list.is_empty() and (plan_d["things"] as Array).is_empty() and (plan_d["hard"] as Array).is_empty():
		return
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(body, 1)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	PhysicsServer3D.body_attach_object_instance_id(body, root.get_instance_id())
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis(), root.position))
	for e: Array in list:
		PhysicsServer3D.body_add_shape(body, _rock_shape(int(e[0]), float(e[1])).get_rid(), e[2])
	for t: Array in plan_d["things"]:
		if t[0] != "v_binh_dai":
			PhysicsServer3D.body_add_shape(body, SeaKit.shape(t[0], float(t[1])).get_rid(), t[2])
	for q: Array in plan_d["hard"]:
		PhysicsServer3D.body_add_shape(body, SeaKit.ball(float(q[1])).get_rid(), Transform3D(Basis(), q[0]))
	PhysicsServer3D.body_set_space(body, root.get_world_3d().space)
	tile["body"] = body


static func _rock_shape(v: int, s: float) -> ConvexPolygonShape3D:
	var key := "%d:%.2f" % [v, s]
	if not _shapes.has(key):
		var src: PackedVector3Array = GeoKit.cpu_arrays(GeoKit.rock_mesh(v), 0)[0]
		var pts := PackedVector3Array()
		var seen := {}
		for p: Vector3 in src:
			var k := p.snapped(Vector3.ONE * 0.05)
			if not seen.has(k):
				seen[k] = true
				pts.append(p * s)
		var sh := ConvexPolygonShape3D.new()
		sh.points = pts
		_shapes[key] = sh
	return _shapes[key]


static func mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	if key == "shade":
		m.shader = load("res://shaders/contact_shade.gdshader")
		_mats[key] = m
		return m
	m.shader = load("res://shaders/sea_prop.gdshader")
	m.set_shader_parameter("caustic", DiveSite.caustic_tex())
	if key == "glow":
		m.set_shader_parameter("sway", 0.7)
		m.set_shader_parameter("speed", 0.6)
		m.set_shader_parameter("glow", 2.6)
	_mats[key] = m
	return m


# ---------- Hình ----------

static func mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var m: Mesh
	match kind:
		"shade":
			var q := PlaneMesh.new()
			q.size = Vector2(2, 2)
			m = q
		"shell": m = Seabed._cached("shell", Callable(Seabed, "_scallop"))
		_: m = _make(kind)
	_meshes[kind] = m
	return m


## Dựng sẵn mesh từng loại (gọi mỗi khung một cái khi người chơi sắp xuống nước). Trả false khi đã đủ.
static func warm_one() -> bool:
	for k: String in KINDS:
		if not _meshes.has(k):
			mesh(k)
			return true
	return false


static func _make(kind: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"clam": _clam(st)
		"pen": _pen(st)
		"worms": _worms(st)
		"bulb": _bulb(st)
		"smoker": _smoker(st)
	return st.commit()


## Vật tròn xoay quanh trục (a -> hướng up): rows = [[cao, bán kính, độ sáng], ...]; pháp tuyến trơn.
static func lathe(st: SurfaceTool, xf: Transform3D, rows: Array, seg: int, c: Color, wob := 0.0, wn := 5.0, glow := 0.0) -> void:
	var n := rows.size()
	var pt := func(i: int, j: int) -> Vector3:
		var a := TAU * (j % seg) / float(seg)
		var r := float(rows[i][1]) * (1.0 + wob * sin(a * wn + i * 0.9))
		return Vector3(cos(a) * r, float(rows[i][0]), sin(a) * r)
	for i in n - 1:
		var dy := float(rows[i + 1][0]) - float(rows[i][0])
		var dr := float(rows[i + 1][1]) - float(rows[i][1])
		var ny := -dr
		for j in seg:
			var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
			for v: Array in q:
				var a2 := TAU * int(v[1]) / float(seg)
				var nrm := Vector3(cos(a2) * dy, ny, sin(a2) * dy).normalized()
				var k := float(rows[int(v[0])][2])
				st.set_normal(xf.basis.orthonormalized() * nrm)
				st.set_color(Color(c.r * k, c.g * k, c.b * k, glow))
				st.add_vertex(xf * (pt.call(int(v[0]), int(v[1])) as Vector3))


static func _bez(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	return a.lerp(b, t).lerp(b.lerp(c, t), t)


## Ống cong a -> b -> c thuôn dần.
static func _arm(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, r0: float, r1: float, c0: Color, c1: Color, n := 5, seg := 5) -> void:
	var p := a
	for i in n:
		var t0 := i / float(n)
		var t1 := (i + 1) / float(n)
		var q := _bez(a, b, c, t1)
		DiveSite._tube(st, p, q, lerpf(r0, r1, t0), lerpf(r0, r1, t1), c0.lerp(c1, t0), c0.lerp(c1, t1), seg)
		p = q


## Trai khổng lồ: hai mảnh vỏ gợn sóng hé miệng, mép áo xanh tím.
static func _clam(st: SurfaceTool) -> void:
	for side: float in [1.0, -1.0]:
		var n := 24
		var m := 6
		var g: Array = []
		for i in n + 1:
			var a := lerpf(-1.5, 1.5, i / float(n))
			var row: Array = []
			for j in m + 1:
				var t := j / float(m)
				var rib := 0.05 * sin(a * 9.0) * t
				var r := 0.55 * t * (1.0 + rib)
				row.append(Vector3(sin(a) * r, 0.05 + 0.42 * pow(t, 0.8) + rib * 0.5, side * (0.05 + 0.26 * sin(t * PI * 0.62) * cos(a * 0.7) + 0.04 * sin(a * 9.0) * t)))
			g.append(row)
		for i2 in n:
			for j2 in m:
				var k := 0.55 + 0.45 * j2 / float(m) + 0.12 * sin(i2 * 1.6)
				for v: Vector3 in [g[i2][j2], g[i2 + 1][j2], g[i2 + 1][j2 + 1], g[i2][j2], g[i2 + 1][j2 + 1], g[i2][j2 + 1]]:
					st.set_color(Color(k, k, k * 0.96))
					st.add_vertex(v)
		# Áo trai: dải thịt gợn trong miệng.
		for i3 in n:
			var p0: Vector3 = g[i3][m]
			var p1: Vector3 = g[i3 + 1][m]
			var q0 := Vector3(p0.x * 0.8, p0.y - 0.06, p0.z * 0.15)
			var q1 := Vector3(p1.x * 0.8, p1.y - 0.06, p1.z * 0.15)
			for e: Array in [[p0, 0], [p1, 0], [q1, 1], [p0, 0], [q1, 1], [q0, 1]]:
				st.set_color(Color(0.20, 0.55, 0.85) if e[1] == 0 else Color(0.34, 0.16, 0.52))
				st.add_vertex(e[0])
	st.generate_normals()


## Bút biển: cuống mảnh, hai hàng lông toả sáng.
static func _pen(st: SurfaceTool) -> void:
	_arm(st, Vector3(0, -0.1, 0), Vector3(0.0, 0.6, 0), Vector3(0.12, 1.3, 0), 0.035, 0.012, Color(0.35, 0.3, 0.36, 0.05), Color(0.8, 0.8, 0.8, 0.5), 7, 6)
	for i in 15:
		var t := 0.28 + 0.7 * i / 15.0
		var p := _bez(Vector3(0, -0.1, 0), Vector3(0.0, 0.6, 0), Vector3(0.12, 1.3, 0), t)
		var ln := 0.30 * sin(PI * clampf((t - 0.2) / 0.85, 0.0, 1.0)) + 0.04
		for sz: float in [-1.0, 1.0]:
			_arm(st, p, p + Vector3(0.02, 0.05, sz * ln * 0.6), p + Vector3(0.03, 0.18, sz * ln), 0.016, 0.006,
				Color(0.5, 0.5, 0.5, 0.4), Color(1, 1, 1, 1.0), 3, 4)


## Giun ống khổng lồ: ống trắng ngà, chùm lông đỏ (hơi sáng).
static func _worms(st: SurfaceTool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 9:
		var a := i * 2.4
		var b := Vector3(cos(a), 0, sin(a)) * sqrt(i / 9.0) * 0.34
		var tip := b * 1.7 + Vector3(0, rng.randf_range(0.5, 1.2), 0)
		_arm(st, b - Vector3(0, 0.1, 0), b + Vector3(0, 0.3, 0), tip, 0.035, 0.045, Color(0.62, 0.60, 0.54, 0.0), Color(0.92, 0.90, 0.82, 0.02), 4, 6)
		for k in 9:
			var u := Vector3(cos(k * 2.4), 1.6, sin(k * 2.4)).normalized()
			DiveSite._tube(st, tip, tip + u * 0.17, 0.018, 0.006, Color(0.62, 0.06, 0.05, 0.25), Color(0.95, 0.20, 0.14, 0.5), 3)


## Chuông phát sáng: cuống cong đeo chùm bầu tròn.
static func _bulb(st: SurfaceTool) -> void:
	for i in 5:
		var a := TAU * i / 5.0
		var d := Vector3(cos(a), 0, sin(a))
		var h := 0.55 + 0.22 * ((i * 3) % 5) / 4.0
		var tip := d * 0.24 + Vector3(0, h, 0)
		_arm(st, Vector3(0, -0.08, 0) + d * 0.03, d * 0.05 + Vector3(0, h * 0.9, 0), tip, 0.02, 0.010, Color(0.3, 0.32, 0.34, 0.0), Color(0.6, 0.6, 0.6, 0.3), 5, 5)
		lathe(st, Transform3D(Basis(), tip - Vector3(0, 0.05, 0)), [[-0.07, 0.0, 1.0], [-0.05, 0.05, 1.0], [0.0, 0.078, 1.0], [0.05, 0.05, 0.9], [0.07, 0.0, 0.8]], 8, Color.WHITE, 0.0, 5.0, 1.0)


## Ống khói đáy biển: cột khoáng sần sùi nhiều nhánh.
static func _smoker(st: SurfaceTool) -> void:
	var c := Color(1, 1, 1)
	lathe(st, Transform3D(), [[-0.3, 0.95, 0.6], [0.1, 0.70, 0.7], [0.7, 0.48, 0.85], [1.3, 0.40, 0.9], [1.9, 0.28, 1.0], [2.4, 0.22, 1.15],
		[2.42, 0.13, 0.5], [2.2, 0.0, 0.1]], 14, c, 0.16, 4.0)
	lathe(st, Transform3D(Basis(Vector3.FORWARD, -0.22), Vector3(0.5, 0.1, 0.2)), [[-0.2, 0.42, 0.6], [0.5, 0.28, 0.8], [1.1, 0.2, 1.0], [1.5, 0.14, 1.15],
		[1.51, 0.08, 0.5], [1.4, 0.0, 0.1]], 10, c, 0.18, 3.0)
	lathe(st, Transform3D(Basis(Vector3.RIGHT, 0.26), Vector3(-0.3, 0.1, 0.42)), [[-0.2, 0.36, 0.6], [0.4, 0.24, 0.8], [0.9, 0.15, 1.1], [0.91, 0.08, 0.5], [0.8, 0.0, 0.1]], 10, c, 0.18, 3.0)
