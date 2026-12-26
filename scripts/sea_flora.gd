class_name SeaFlora
extends RefCounted
## Thảm sống dưới đáy biển khơi (AH14): san hô, tảo bẹ, cỏ biển, đá tảng, bọt biển, sinh vật phát sáng...
## plan() chạy ở luồng phụ: rải cây đá của MỘT ô (scripts/sea_floor.gd) theo sinh cảnh, seed cố định theo ô, trả về
## buffer MultiMesh + danh sách khối đặc + kế hoạch thả sinh vật. build() ở luồng chính: chỉ tạo node.

const TOP_LIMIT := -7.5          # ngoài khơi không gì mọc cao hơn mức này (sống tàu lớn nhất ở -6 m)
const ROCK_STEP := 0.25          # cỡ đá làm tròn để dùng chung khối va chạm
const FAR := 96.0

## loại -> [vật liệu, tầm nhìn (m)]
const KINDS := {
	"brain": ["coral", 80.0], "stag": ["coral", 72.0], "tube": ["coral", 72.0], "table": ["coral", 84.0],
	"fan": ["fan", 72.0], "anemone": ["anemone", 52.0], "star": ["coral", 42.0], "shell": ["coral", 36.0],
	"conch": ["coral", 36.0], "sponge": ["coral", 84.0], "urchin": ["coral", 46.0], "clam": ["coral", 60.0],
	"soft": ["soft", 72.0], "whip": ["soft", 76.0], "tuft": ["grass", 56.0], "kelp": ["kelp", 110.0],
	"pen": ["glow", 90.0], "worms": ["glow", 84.0], "bulb": ["glow", 90.0], "smoker": ["coral", 100.0],
	"anchor": ["coral", 90.0], "amphora": ["coral", 60.0], "cannon": ["coral", 80.0], "timber": ["coral", 84.0],
	"shade": ["shade", 40.0],
}

## Bán kính quầng tối sát chân (m, ở cỡ 1): thiếu nó thì cây đá trông như dán lên cát.
const SHADE := {
	"brain": 0.95, "stag": 0.60, "tube": 0.60, "table": 0.90, "fan": 0.50, "anemone": 0.80, "sponge": 0.75, "clam": 0.80,
	"soft": 0.45, "whip": 0.40, "urchin": 0.35, "kelp": 0.55, "pen": 0.30, "worms": 0.60, "bulb": 0.25, "smoker": 1.30,
	"anchor": 1.0, "amphora": 0.45, "cannon": 0.8, "timber": 0.7, "star": 0.24, "conch": 0.20,
}

const PAL := {
	"sponge": [Color(0.72, 0.44, 0.26), Color(0.62, 0.36, 0.50), Color(0.78, 0.66, 0.30), Color(0.50, 0.44, 0.40)],
	"soft": [Color(0.94, 0.90, 0.86), Color(0.94, 0.62, 0.36), Color(0.88, 0.52, 0.60), Color(0.80, 0.30, 0.32)],
	"whip": [Color(0.86, 0.40, 0.22), Color(0.80, 0.72, 0.30), Color(0.60, 0.26, 0.42)],
	"urchin": [Color(0.13, 0.09, 0.15), Color(0.34, 0.14, 0.26), Color(0.42, 0.40, 0.30)],
	"clam": [Color(0.78, 0.74, 0.66)],
	"pen": [Color(0.30, 0.80, 1.0), Color(0.52, 0.44, 1.0), Color(0.24, 1.0, 0.76)],
	"bulb": [Color(0.26, 0.92, 1.0), Color(0.90, 0.46, 1.0), Color(0.40, 1.0, 0.62)],
	"worms": [Color(1.0, 1.0, 1.0)],
}

static var _meshes := {}
static var _mats := {}
static var _shapes := {}         # "biến thể:cỡ" -> ConvexPolygonShape3D  # no-tr


# ---------- Luồng phụ ----------

## Bộ rải của một ô: giữ mảng độ cao và luật "chỗ này có được mọc không".
class Bed:
	var o: Vector2
	var hs: PackedFloat32Array
	var bio: PackedVector2Array
	var reg: Dictionary
	var rng := RandomNumberGenerator.new()
	var mm := {}                 # loại -> PackedFloat32Array (16 số / cây)
	var rocks := {}              # biến thể -> PackedFloat32Array
	var rock_list: Array = []    # [biến thể, cỡ, Transform3D] cho va chạm
	var solids: Array = []
	var fauna: Array = []
	var base_v := 0

	func h(lx: float, lz: float) -> float:
		return SeaFloor.grid_h(hs, lx, lz)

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
				if bool(e[5]) and p.distance_to(Vector2(e[1], e[2])) < float(e[3]) * 1.5:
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

	func put(kind: String, xf: Transform3D, c: Color) -> void:
		_push(mm, kind, SeaFlora._row(xf, c))

	## Packed*Array là kiểu giá trị: lấy ra, nối, gán lại (nối thẳng qua "as" là nối vào bản sao rồi mất).
	func _push(d: Dictionary, k: Variant, row: PackedFloat32Array) -> void:
		var a: PackedFloat32Array = d.get(k, PackedFloat32Array())
		d[k] = null
		a.append_array(row)
		d[k] = a

	## Đặt một cây ở (lx, lz) trên đáy. tall = chiều cao mesh ở cỡ 1.
	func plant(kind: String, lx: float, lz: float, s: Vector3, c: Color, sink := 0.05, tall := 1.2, tilt := 0.12) -> bool:
		if not open_at(lx, lz):
			return false
		var y := h(lx, lz)
		var room := top_limit(lx, lz) - y
		if tall * s.y > room:
			var k := room / (tall * s.y)
			if k < 0.35:
				return false
			s *= k
		var bs := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-tilt, tilt))
		put(kind, Transform3D(bs.scaled_local(s), local(lx, y - sink * s.y, lz)), c)
		shade(lx, lz, float(SeaFlora.SHADE.get(kind, 0.0)) * s.x)
		return true

	## Quầng tối sát chân, nằm theo mặt đáy.
	func shade(lx: float, lz: float, r: float, dark := 0.62) -> void:
		if r <= 0.0:
			return
		var n := Vector3(h(lx - 0.6, lz) - h(lx + 0.6, lz), 1.2, h(lx, lz - 0.6) - h(lx, lz + 0.6))
		put("shade", SeaFlora.shade_xf(local(lx, h(lx, lz), lz), n, r), Color(dark, dark, dark))

	## Cụm san hô cao: con bơi lẻ phải vòng qua (không có va chạm vật lý với người).
	func block(lx: float, lz: float, up_y: float, r: float) -> void:
		if r > 0.4:
			solids.append([Vector3(o.x + lx, h(lx, lz) + up_y, o.y + lz), r])

	func local(lx: float, y: float, lz: float) -> Vector3:
		return Vector3(lx - SeaFloor.TILE * 0.5, y, lz - SeaFloor.TILE * 0.5)

	## Đá tảng (khối đặc). Trả tâm toạ độ cục bộ ô, hoặc INF nếu không đặt được.
	func rock(lx: float, lz: float, s: float, lift := 0.0, squash := 1.0) -> Vector3:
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
		if lift < 0.3:
			shade(lx, lz, s * 1.55, 0.8)
		return c

	func col(kind: String) -> Color:
		var list: Array = SeaFlora.PAL.get(kind, DiveSite.PAL.get(kind, [Color.WHITE]))
		var c: Color = list[rng.randi() % list.size()]
		c.h = fposmod(c.h + rng.randf_range(-0.04, 0.04), 1.0)
		c.v = clampf(c.v * rng.randf_range(0.82, 1.06), 0.0, 1.0)
		c.s *= 0.80
		if kind != "urchin":
			c.v = maxf(c.v, 0.46)          # vật liệu đổi sang màu tuyến tính: tối hơn nữa là thành cục đen
		return c


static func shade_xf(p: Vector3, n: Vector3, r: float) -> Transform3D:
	n = n.normalized()
	var x := n.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(x * r, n, x.cross(n) * r), p + n * 0.02)


static func _row(xf: Transform3D, c: Color) -> PackedFloat32Array:
	var b := xf.basis
	return PackedFloat32Array([b.x.x, b.y.x, b.z.x, xf.origin.x, b.x.y, b.y.y, b.z.y, xf.origin.y,
		b.x.z, b.y.z, b.z.z, xf.origin.z, c.r, c.g, c.b, 1.0])


static func _row12(xf: Transform3D) -> PackedFloat32Array:
	var b := xf.basis
	return PackedFloat32Array([b.x.x, b.y.x, b.z.x, xf.origin.x, b.x.y, b.y.y, b.z.y, xf.origin.y,
		b.x.z, b.y.z, b.z.z, xf.origin.z])


static func plan(_fl: SeaFloor, key: Vector2i, o: Vector2, hs: PackedFloat32Array, bio: PackedVector2Array, reg: Dictionary) -> Dictionary:
	var bed := Bed.new()
	bed.o = o
	bed.hs = hs
	bed.bio = bio
	bed.reg = reg
	bed.rng.seed = hash("day_%d_%d" % [key.x, key.y])
	bed.base_v = bed.rng.randi() % 8
	var rng := bed.rng
	var T := SeaFloor.TILE
	# Chia ô thành 9 khoảnh, mỗi khoảnh một cụm theo sinh cảnh ngay chỗ đó: vùng chuyển tiếp tự trộn vào nhau.
	var count := {}
	for gz in 3:
		for gx in 3:
			var lx := (gx + rng.randf_range(0.2, 0.8)) * T / 3.0
			var lz := (gz + rng.randf_range(0.2, 0.8)) * T / 3.0
			var b := bed.b(lx, lz)
			var kind := int(b.x)
			if rng.randf() > lerpf(0.25, 1.0, b.y):
				kind = SeaFloor.SAND
			count[kind] = int(count.get(kind, 0)) + 1
			if not bed.open_at(lx, lz):
				continue
			match kind:
				SeaFloor.REEF: _reef(bed, lx, lz)
				SeaFloor.KELP: _kelp_bed(bed, lx, lz)
				SeaFloor.GRASS: _meadow(bed, lx, lz)
				SeaFloor.ROCK: _crag(bed, lx, lz)
				SeaFloor.COLD: _cold(bed, lx, lz)
				SeaFloor.DEEP: _deep(bed, lx, lz)
				_: _sand(bed, lx, lz)
	var top := SeaFloor.SAND
	for k: int in count:
		if int(count[k]) > int(count.get(top, 0)):
			top = k
	SeaFauna.plan(bed, top)
	return {"mm": bed.mm, "rocks": bed.rocks, "rock_list": bed.rock_list, "solids": bed.solids, "fauna": bed.fauna, "biome": top}


static func _ring(rng: RandomNumberGenerator, lx: float, lz: float, r0: float, r1: float) -> Vector2:
	var a := rng.randf() * TAU
	var r := sqrt(rng.randf_range(r0 * r0 / maxf(r1 * r1, 0.01), 1.0)) * r1
	return Vector2(lx + cos(a) * r, lz + sin(a) * r)


static func _coral(bed: Bed, kind: String, lx: float, lz: float, k := 1.0) -> void:
	var rng := bed.rng
	var s := rng.randf_range(0.7, 1.8) * k
	match kind:
		"brain":
			s = rng.randf_range(0.8, 2.5) * k
			if bed.plant(kind, lx, lz, Vector3(s, s * rng.randf_range(0.7, 1.1), s), bed.col(kind), 0.12, 0.42) and s > 1.4:
				bed.solids.append([Vector3(bed.o.x + lx, bed.h(lx, lz) - 0.1, bed.o.y + lz), s * 0.55])
		"fan":
			s = rng.randf_range(0.9, 2.2) * k
			if bed.plant(kind, lx, lz, Vector3.ONE * s, bed.col(kind), 0.05, 1.05):
				bed.block(lx, lz, s * 0.55, s * 0.5)
		"anemone":
			s = rng.randf_range(0.35, 0.65) * k
			bed.plant(kind, lx, lz, Vector3.ONE * s, bed.col(kind))
		"table":
			s = rng.randf_range(0.8, 2.0) * k
			if bed.plant(kind, lx, lz, Vector3(s, s * rng.randf_range(0.8, 1.2), s), (bed.col("brain") as Color).lerp(Color(0.70, 0.62, 0.48), 0.35), 0.05, 0.6, 0.06):
				bed.block(lx, lz, s * 0.15, s * 0.65)
		"sponge":
			s = rng.randf_range(0.6, 1.5) * k
			if bed.plant(kind, lx, lz, Vector3(s, s * rng.randf_range(0.8, 1.3), s), bed.col(kind)):
				bed.block(lx, lz, s * 0.35, s * 0.5)
		_:
			if bed.plant(kind, lx, lz, Vector3(s, s * rng.randf_range(0.8, 1.2), s), bed.col(kind)) and s > 0.8:
				bed.block(lx, lz, s * 0.3, s * 0.45)


## Rắc đồ nhỏ trên cát.
static func _bits(bed: Bed, lx: float, lz: float, r: float, n: int, kinds: Array) -> void:
	for i in n:
		var q := _ring(bed.rng, lx, lz, 0.5, r)
		var k: String = kinds[bed.rng.randi() % kinds.size()]
		var s := bed.rng.randf_range(0.8, 1.5)
		var c := Color(0.92, 0.80, 0.68).lerp(Color(0.86, 0.68, 0.60), bed.rng.randf()) if k in ["shell", "conch"] else bed.col(k)
		bed.plant(k, q.x, q.y, Vector3.ONE * s, c, -0.015, 0.2, 0.15)


## Rạn san hô nhiệt đới: một mô đá phủ kín san hô, quanh chân là bãi sừng hươu, san hô bàn, quạt biển.
static func _reef(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	var s := rng.randf_range(1.4, 3.6)
	var c := bed.rock(lx, lz, s)
	var on_rock := ["brain", "stag", "tube", "fan", "soft", "sponge", "anemone", "table"]
	if c != Vector3.INF:
		s = snappedf(s, ROCK_STEP)
		for i in int(7 + s * 3.0):
			# Bám trên mặt đá (hơi lún vào đá cho liền).
			var a := rng.randf() * TAU
			var th := rng.randf_range(0.0, 1.05)
			var n := Vector3(cos(a) * sin(th), cos(th), sin(a) * sin(th))
			var p := c + Vector3(n.x * s * 0.96, n.y * s * 0.58, n.z * s * 0.96)
			var k: String = on_rock[rng.randi() % on_rock.size()]
			var ks := rng.randf_range(0.5, 1.15)
			if k == "anemone":
				ks *= 0.5
			if p.y + ks * 1.2 > bed.top_limit(lx, lz):
				continue
			var up := (n + Vector3.UP * 0.9).normalized()
			var x := up.cross(Vector3(sin(a), 0.0, cos(a) + 0.01)).normalized()
			bed.put(k, Transform3D(Basis(x, up, x.cross(up)).scaled_local(Vector3.ONE * ks), p - up * 0.08), bed.col("brain" if k == "table" else k))
	var near := ["stag", "stag", "brain", "table", "table", "tube", "fan", "sponge", "soft", "anemone"]
	for i2 in rng.randi_range(18, 28):
		var q := _ring(rng, lx, lz, s * 1.05, 9.0)
		_coral(bed, near[rng.randi() % near.size()], q.x, q.y)
	if rng.randf() < 0.35:
		var q2 := _ring(rng, lx, lz, s * 1.2, 7.0)
		bed.plant("clam", q2.x, q2.y, Vector3.ONE * rng.randf_range(0.8, 1.3), bed.col("clam"), 0.06, 0.5)
	_bits(bed, lx, lz, 9.0, 4, ["star", "shell", "conch", "urchin"])


## Rừng tảo bẹ: thân cao từ đáy lên gần mặt nước.
static func _kelp_bed(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	for i in rng.randi_range(16, 26):
		var q := _ring(rng, lx, lz, 0.0, 8.5)
		if not bed.open_at(q.x, q.y):
			continue
		var y := bed.h(q.x, q.y)
		var tall := minf(rng.randf_range(6.0, 17.0), TOP_LIMIT - y)
		if tall < 2.0:
			continue
		var w := rng.randf_range(1.0, 1.5)
		var c := Color(0.36, 0.37, 0.14).lerp(Color(0.48, 0.38, 0.16), rng.randf())
		bed.shade(q.x, q.y, float(SHADE["kelp"]) * w)
		bed.put("kelp", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(w, tall, w)), bed.local(q.x, y - 0.1, q.y)), c)
	for i2 in rng.randi_range(1, 3):
		var q2 := _ring(rng, lx, lz, 1.0, 8.0)
		bed.rock(q2.x, q2.y, rng.randf_range(0.5, 1.8))
	_bits(bed, lx, lz, 8.0, 5, ["urchin", "urchin", "star", "anemone"])
	for i3 in 6:
		var q3 := _ring(rng, lx, lz, 1.0, 9.0)
		bed.plant("tuft", q3.x, q3.y, Vector3(1.2, rng.randf_range(0.6, 1.3), 1.2), Color(0.38, 0.30, 0.16).lerp(Color(0.46, 0.20, 0.18), rng.randf()), 0.05, 1.0)


## Đồng cỏ biển: thảm lá dày.
static func _meadow(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	for i in 80:
		var q := _ring(rng, lx, lz, 0.0, 10.5)
		var hg := rng.randf_range(0.55, 1.25)
		bed.plant("tuft", q.x, q.y, Vector3(1.6, hg, 1.6), Color(0.22, 0.44, 0.17).lerp(Color(0.42, 0.52, 0.18), rng.randf()), 0.05, 1.0, 0.05)
	_bits(bed, lx, lz, 10.0, 4, ["star", "conch", "shell", "shell"])
	if rng.randf() < 0.3:
		var q2 := _ring(rng, lx, lz, 1.0, 9.0)
		bed.rock(q2.x, q2.y, rng.randf_range(0.5, 1.2))


## Bãi đá và khe: tảng chồng tảng, đôi khi thành vòm bơi qua được.
static func _crag(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	if rng.randf() < 0.22 and bed.h(lx, lz) < -17.0:
		var a := rng.randf() * TAU
		var R := rng.randf_range(3.6, 4.8)
		for i in 9:
			var t := PI * i / 8.0
			var off := Vector2(cos(a), sin(a)) * cos(t) * R
			bed.rock(lx + off.x, lz + off.y, rng.randf_range(1.0, 1.5) + (0.6 if i in [0, 8] else 0.0), sin(t) * R * 1.05)
	else:
		var big := bed.rock(lx, lz, rng.randf_range(2.4, 5.2))
		for i2 in rng.randi_range(4, 7):
			var q := _ring(rng, lx, lz, 3.0, 8.0)
			bed.rock(q.x, q.y, rng.randf_range(0.6, 2.6))
		if big != Vector3.INF and rng.randf() < 0.6:
			bed.rock(lx + rng.randf_range(-1.5, 1.5), lz + rng.randf_range(-1.5, 1.5), rng.randf_range(1.2, 2.2), 2.2)
	for i3 in rng.randi_range(4, 8):
		var q3 := _ring(rng, lx, lz, 2.0, 9.0)
		_coral(bed, ["fan", "whip", "sponge", "soft", "tube"][rng.randi() % 5], q3.x, q3.y, 0.9)
	_bits(bed, lx, lz, 9.0, 6, ["urchin", "urchin", "star", "anemone", "shell"])


## Vùng nước lạnh gần khu tuyết: đá nhạt màu, san hô mềm trắng cam, hải quỳ lông to, cầu gai.
static func _cold(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	for i in rng.randi_range(2, 4):
		var q := _ring(rng, lx, lz, 0.0, 7.0)
		bed.rock(q.x, q.y, rng.randf_range(0.6, 2.6))
	for i2 in rng.randi_range(8, 14):
		var q2 := _ring(rng, lx, lz, 1.0, 8.5)
		var k: String = ["soft", "soft", "anemone", "sponge", "whip"][rng.randi() % 5]
		var s := rng.randf_range(0.7, 1.7) * (0.7 if k == "anemone" else 1.0)
		var c := bed.col(k)
		if k in ["anemone", "sponge"]:
			c = c.lerp(Color(0.92, 0.93, 0.95), 0.65)
		bed.plant(k, q2.x, q2.y, Vector3.ONE * s, c)
	_bits(bed, lx, lz, 9.0, 8, ["star", "urchin", "urchin", "star", "shell"])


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
			bed.plant("worms", q2.x, q2.y, Vector3.ONE * rng.randf_range(0.6, 1.5), Color.WHITE)
	for i3 in rng.randi_range(5, 10):
		var q3 := _ring(rng, lx, lz, 0.0, 9.0)
		var k: String = ["pen", "pen", "bulb"][rng.randi() % 3]
		bed.plant(k, q3.x, q3.y, Vector3.ONE * rng.randf_range(0.6, 1.8), bed.col(k))
	for i4 in rng.randi_range(0, 2):
		var q4 := _ring(rng, lx, lz, 1.0, 8.0)
		bed.rock(q4.x, q4.y, rng.randf_range(0.6, 2.6))
	_bits(bed, lx, lz, 9.0, 2, ["star", "urchin"])


## Bãi cát: thưa, thỉnh thoảng có đồ người đi biển đánh rơi.
static func _sand(bed: Bed, lx: float, lz: float) -> void:
	var rng := bed.rng
	_bits(bed, lx, lz, 9.0, 4, ["star", "shell", "shell", "conch", "urchin"])
	if rng.randf() < 0.5:
		for i in rng.randi_range(2, 5):
			var q := _ring(rng, lx, lz, 0.0, 7.0)
			_coral(bed, ["whip", "whip", "sponge", "soft", "anemone"][rng.randi() % 5], q.x, q.y, 0.9)
	if rng.randf() < 0.45:
		var c := bed.rock(lx, lz, rng.randf_range(0.5, 2.2))
		if c != Vector3.INF:
			var q2 := _ring(rng, lx, lz, 1.5, 3.5)
			bed.rock(q2.x, q2.y, rng.randf_range(0.5, 1.0))
	if rng.randf() < 0.05:
		var q3 := _ring(rng, lx, lz, 3.0, 7.0)
		var k: String = ["anchor", "amphora", "cannon", "timber", "amphora"][rng.randi() % 5]
		if k == "amphora":
			for i3 in rng.randi_range(3, 7):
				var q4 := _ring(rng, q3.x, q3.y, 0.0, 2.2)
				if bed.open_at(q4.x, q4.y):
					var bs := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(1.1, 1.6))
					bed.put(k, Transform3D(bs, bed.local(q4.x, bed.h(q4.x, q4.y) + 0.12, q4.y)), Color(0.74, 0.50, 0.36).darkened(rng.randf() * 0.3))
		else:
			bed.plant(k, q3.x, q3.y, Vector3.ONE, Color.WHITE, 0.0, 1.0, 0.1)


# ---------- Luồng chính ----------

static func build(root: Node3D, plan_d: Dictionary, tile: Dictionary) -> void:
	for kind: String in plan_d["mm"]:
		var buf: PackedFloat32Array = plan_d["mm"][kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh(kind)
		mm.instance_count = buf.size() / 16
		mm.buffer = buf
		var mi := MultiMeshInstance3D.new()
		mi.name = kind
		mi.multimesh = mm
		mi.material_override = mat(str(KINDS[kind][0]))
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = float(KINDS[kind][1]) + SeaFloor.TILE * 0.5
		root.add_child(mi)
	for v: int in plan_d["rocks"]:
		var buf2: PackedFloat32Array = plan_d["rocks"][v]
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.mesh = GeoKit.rock_mesh(v)
		mm2.instance_count = buf2.size() / 12
		mm2.buffer = buf2
		var mi2 := MultiMeshInstance3D.new()
		mi2.name = "rock%d" % v
		mi2.multimesh = mm2
		if int(plan_d["biome"]) == SeaFloor.DEEP:
			mi2.material_override = GeoKit.rock_mat("sea_rock_deep", Color(0.33, 0.36, 0.39))      # quá tối, rêu không mọc
		else:
			mi2.material_override = rock_mat()
			mi2.material_overlay = DiveSite.moss_stone()
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi2.visibility_range_end = 150.0
		root.add_child(mi2)
	var list: Array = plan_d["rock_list"]
	if list.is_empty():
		return
	# Va chạm của đá: một body tĩnh cho cả ô, khối lồi dùng chung theo (biến thể, cỡ).
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(body, root.get_world_3d().space)
	PhysicsServer3D.body_set_collision_layer(body, 1)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	PhysicsServer3D.body_attach_object_instance_id(body, root.get_instance_id())
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis(), root.position))
	for e: Array in list:
		PhysicsServer3D.body_add_shape(body, _rock_shape(int(e[0]), float(e[1])).get_rid(), e[2])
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


static func rock_mat() -> Material:
	return GeoKit.rock_mat("sea_rock", Color(0.60, 0.62, 0.58))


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
	match key:
		"fan":
			m.set_shader_parameter("sway", 0.6)
			m.set_shader_parameter("speed", 0.7)
		"anemone":
			m.set_shader_parameter("sway", 3.5)
			m.set_shader_parameter("speed", 1.8)
			m.set_shader_parameter("back", 0.3)
		"soft":
			m.set_shader_parameter("sway", 0.9)
			m.set_shader_parameter("speed", 0.8)
			m.set_shader_parameter("back", 0.25)
		"grass":
			m.set_shader_parameter("sway", 2.6)
			m.set_shader_parameter("speed", 0.9)
			m.set_shader_parameter("back", 0.45)
		"kelp":
			m.set_shader_parameter("sway", 9.0)
			m.set_shader_parameter("speed", 0.5)
			m.set_shader_parameter("back", 0.5)
		"glow":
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
		"brain": m = DiveSite._cached("brain", Callable(DiveSite, "_brain_coral"))
		"stag": m = DiveSite._cached("stag", Callable(DiveSite, "_stag_coral"))
		"tube": m = DiveSite._cached("tube", Callable(DiveSite, "_tube_coral"))
		"fan": m = DiveSite._cached("fan", Callable(DiveSite, "_fan_coral"))
		"anemone": m = DiveSite._cached("anemone", Callable(DiveSite, "_anemone"))
		"star": m = DiveSite._cached("star", Callable(DiveSite, "_starfish"))
		"table": m = Seabed._cached("table", Callable(Seabed, "_table_coral"))
		"shell": m = Seabed._cached("shell", Callable(Seabed, "_scallop"))
		"conch": m = Seabed._cached("conch", Callable(Seabed, "_conch"))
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
		"sponge": _sponge(st)
		"urchin": _urchin(st)
		"clam": _clam(st)
		"soft": _soft(st)
		"whip": _whip(st)
		"tuft": _tuft(st)
		"kelp": _kelp(st)
		"pen": _pen(st)
		"worms": _worms(st)
		"bulb": _bulb(st)
		"smoker": _smoker(st)
		"anchor": _anchor(st)
		"amphora": _amphora(st)
		"cannon": _cannon(st)
		"timber": _timber(st)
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


## Bọt biển hình thùng: miệng loe, lòng tối, thành có gờ dọc.
static func _sponge(st: SurfaceTool) -> void:
	var w := Color.WHITE
	lathe(st, Transform3D(), [[-0.1, 0.26, 0.45], [0.15, 0.36, 0.62], [0.5, 0.44, 0.78], [0.85, 0.42, 0.9], [1.02, 0.38, 1.0],
		[1.03, 0.30, 0.85], [0.8, 0.26, 0.3], [0.45, 0.2, 0.12], [0.4, 0.0, 0.08]], 22, w, 0.09, 9.0)
	lathe(st, Transform3D(Basis(Vector3.FORWARD, 0.35), Vector3(0.42, 0.0, 0.12)), [[-0.1, 0.16, 0.45], [0.2, 0.22, 0.7], [0.5, 0.23, 0.92],
		[0.6, 0.2, 1.0], [0.58, 0.14, 0.6], [0.3, 0.1, 0.12], [0.28, 0.0, 0.08]], 14, w, 0.09, 7.0)


static func _urchin(st: SurfaceTool) -> void:
	lathe(st, Transform3D(), [[-0.03, 0.05, 0.5], [0.03, 0.12, 0.7], [0.09, 0.12, 0.9], [0.14, 0.06, 1.0], [0.15, 0.0, 1.0]], 10, Color.WHITE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 64:
		var y := 1.0 - 1.15 * (i + 0.5) / 64.0
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var a := i * 2.39996
		var d := Vector3(cos(a) * r, y, sin(a) * r)
		var b := Vector3(0, 0.06, 0) + d * 0.09
		DiveSite._tube(st, b, b + d * rng.randf_range(0.16, 0.26), 0.007, 0.001, Color(0.8, 0.8, 0.8), Color(1.5, 1.4, 1.5), 3)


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


## San hô mềm: thân mập phân nhánh, đầu nhánh có chùm bông.
static func _soft(st: SurfaceTool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	DiveSite._tube(st, Vector3(0, -0.08, 0), Vector3(0, 0.38, 0), 0.13, 0.10, Color(0.6, 0.58, 0.58), Color(0.78, 0.76, 0.76), 8)
	for i in 8:
		var a := i * 2.4
		var d := Vector3(cos(a), 0, sin(a))
		var y := 0.18 + 0.03 * i
		var tip := Vector3(0, y, 0) + d * rng.randf_range(0.26, 0.44) + Vector3(0, rng.randf_range(0.30, 0.66), 0)
		_arm(st, Vector3(0, y, 0), Vector3(0, y, 0) + d * 0.28, tip, 0.06, 0.035, Color(0.72, 0.7, 0.7), Color(0.9, 0.9, 0.9), 4)
		for k in 7:
			var u := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1), rng.randf_range(-1, 1)).normalized()
			var c := tip + u * 0.075
			lathe(st, Transform3D(Basis(), c), [[-0.045, 0.0, 0.8], [-0.02, 0.04, 0.92], [0.02, 0.042, 1.05], [0.05, 0.0, 1.15]], 6, Color.WHITE)


## Roi biển (gorgonia): nhiều roi mảnh cong lên từ một gốc.
static func _whip(st: SurfaceTool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 11:
		var a := TAU * i / 11.0 + rng.randf() * 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var h := rng.randf_range(0.7, 1.35)
		_arm(st, d * 0.03 - Vector3(0, 0.05, 0), d * rng.randf_range(0.2, 0.4) + Vector3(0, 0.25, 0), d * rng.randf_range(0.22, 0.5) + Vector3(0, h, 0),
			0.028, 0.010, Color(0.6, 0.6, 0.6), Color(1.05, 1.05, 1.05), 7, 4)


## Khóm cỏ biển: 14 lá dẹt cong.
static func _tuft(st: SurfaceTool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 20:
		var a := i * 2.4 + rng.randf()
		var b := Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * 0.55
		var f := rng.randf() * TAU
		var side := Vector3(cos(f), 0, sin(f)) * 0.024
		var bend := Vector3(-side.z, 0, side.x) * rng.randf_range(4.0, 14.0)
		var h := rng.randf_range(0.6, 1.0)
		var seg := 3
		for k in seg:
			var t0 := k / float(seg)
			var t1 := (k + 1) / float(seg)
			var p0 := b + bend * t0 * t0 + Vector3(0, h * t0, 0)
			var p1 := b + bend * t1 * t1 + Vector3(0, h * t1, 0)
			var w0 := side * (1.0 - t0 * t0 * 0.7)
			var w1 := side * (1.0 - t1 * t1 * 0.7)
			for v: Array in [[p0 - w0, t0], [p0 + w0, t0], [p1 + w1, t1], [p0 - w0, t0], [p1 + w1, t1], [p1 - w1, t1]]:
				var s := lerpf(0.5, 1.1, float(v[1]))
				st.set_color(Color(s, s, s))
				st.set_normal((bend.normalized() + Vector3.UP * 0.7).normalized())
				st.add_vertex(v[0])


## Tảo bẹ cao: thân dây, lá dài gợn sóng rủ xuống, phao khí ở cuống lá. Cao 1 đơn vị, kéo dài theo từng cây.
static func _kelp(st: SurfaceTool) -> void:
	# Thân dây mảnh uốn lượn.
	var bend := func(y: float) -> Vector3: return Vector3(0.10 * sin(y * 7.0), y, 0.08 * sin(y * 5.3 + 1.0) - 0.067)
	for q in 8:
		var k0 := lerpf(0.42, 0.85, q / 8.0)
		var k1 := lerpf(0.42, 0.85, (q + 1) / 8.0)
		DiveSite._tube(st, bend.call(q / 8.0), bend.call((q + 1) / 8.0), lerpf(0.026, 0.012, q / 8.0), lerpf(0.026, 0.012, (q + 1) / 8.0), Color(k0, k0, k0), Color(k1, k1, k1), 5)
	var n := 58
	for i in n:
		var y := 0.05 + 0.95 * i / float(n)
		var a := i * 2.4
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		var ln := (0.74 + 0.22 * sin(i * 1.7)) * lerpf(0.75, 1.2, float(i) / n)
		var w := 0.052 + 0.014 * sin(i * 0.9)
		var o: Vector3 = bend.call(y)
		var k := 0.75 + 0.3 * float(i) / n
		lathe(st, Transform3D(Basis(), o + d * 0.05), [[-0.004, 0.0, k], [0.0, 0.028, k], [0.004, 0.028, k * 1.1], [0.008, 0.0, k * 1.1]], 5, Color.WHITE)
		var pl := o + d * 0.06
		var pr := pl
		for s in 6:
			var t := (s + 1) / 6.0
			# Lá có phao nên vươn chếch lên rồi mới ngả: đơn vị cao đã nhân ~10 m nên các số theo y nhỏ.
			var mid := o + Vector3(0, 0.062 * t - 0.022 * t * t, 0) + d * (0.06 + ln * t * (0.55 + 0.45 * t))
			var ww := w * sin(PI * minf(0.12 + t * 0.9, 1.0)) * (1.0 + 0.25 * sin(t * 11.0 + i))
			var l := mid + side * ww + Vector3(0, 0.004 * sin(t * 13.0), 0)
			var r := mid - side * ww - Vector3(0, 0.004 * sin(t * 13.0), 0)
			var c := k * lerpf(0.85, 1.12, t)
			for v: Vector3 in [pl, l, r, pl, r, pr]:
				st.set_color(Color(c, c, c))
				st.set_normal((Vector3.UP * 0.8 + d * 0.5).normalized())
				st.add_vertex(v)
			pl = l
			pr = r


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


## Mỏ neo sắt kiểu hải quân: thân, thanh ngang gỗ, hai càng, khoen. Cắm nghiêng xuống cát.
static func _anchor(st: SurfaceTool) -> void:
	var fe := Color(0.30, 0.22, 0.17)
	var fe2 := Color(0.42, 0.28, 0.20)
	var tilt := Transform3D(Basis(Vector3.FORWARD, 0.95), Vector3(0, 0.35, 0))
	var T := func(p: Vector3) -> Vector3: return tilt * p
	DiveSite._tube(st, T.call(Vector3(0, -0.4, 0)), T.call(Vector3(0, 2.1, 0)), 0.10, 0.07, fe, fe2, 8)
	DiveSite._tube(st, T.call(Vector3(0, 1.85, -1.1)), T.call(Vector3(0, 1.85, 1.1)), 0.09, 0.09, Color(0.30, 0.24, 0.17), Color(0.34, 0.27, 0.19), 7)
	for sx: float in [-1.0, 1.0]:
		var tip := Vector3(sx * 0.95, 0.35, 0)
		_arm(st, T.call(Vector3(0, -0.4, 0)), T.call(Vector3(sx * 0.7, -0.4, 0)), T.call(tip), 0.11, 0.06, fe, fe2, 6, 7)
		var a: Vector3 = T.call(tip + Vector3(0, 0.12, 0))
		var b: Vector3 = T.call(tip + Vector3(-sx * 0.12, -0.22, 0.2))
		var c: Vector3 = T.call(tip + Vector3(-sx * 0.12, -0.22, -0.2))
		var nr := (b - a).cross(c - a).normalized()
		for v: Vector3 in [a, b, c]:
			st.set_normal(nr)
			st.set_color(fe2)
			st.add_vertex(v)
	for i in 10:
		var a0 := TAU * i / 10.0
		var a1 := TAU * (i + 1) / 10.0
		DiveSite._tube(st, T.call(Vector3(0, 2.28 + sin(a0) * 0.18, cos(a0) * 0.18)), T.call(Vector3(0, 2.28 + sin(a1) * 0.18, cos(a1) * 0.18)), 0.028, 0.028, fe, fe, 5)


## Vò hai quai kiểu Hy Lạp / La Mã.
static func _amphora(st: SurfaceTool) -> void:
	lathe(st, Transform3D(Basis(), Vector3(0, -0.5, 0)), [[0.0, 0.0, 0.7], [0.04, 0.05, 0.75], [0.25, 0.14, 0.85], [0.5, 0.21, 0.95], [0.68, 0.19, 1.0], [0.78, 0.09, 1.0],
		[0.92, 0.065, 1.0], [0.96, 0.095, 1.05], [0.99, 0.09, 1.0], [0.98, 0.055, 0.3], [0.8, 0.0, 0.1]], 14, Color.WHITE)
	for sx: float in [-1.0, 1.0]:
		_arm(st, Vector3(sx * 0.07, 0.42, 0), Vector3(sx * 0.27, 0.45, 0), Vector3(sx * 0.16, 0.20, 0), 0.02, 0.02, Color(0.9, 0.9, 0.9), Color(0.85, 0.85, 0.85), 5, 5)


## Nòng đại bác rơi, nửa vùi trong cát.
static func _cannon(st: SurfaceTool) -> void:
	var xf := Transform3D(Basis(Vector3.RIGHT, 1.42), Vector3(0, 0.16, -1.0))
	lathe(st, xf, [[-0.22, 0.0, 0.8], [-0.2, 0.06, 0.8], [-0.1, 0.05, 0.8], [-0.04, 0.22, 0.9], [0.05, 0.24, 1.0], [0.6, 0.20, 0.95], [0.62, 0.225, 1.05], [0.70, 0.22, 1.05],
		[0.72, 0.19, 0.95], [1.7, 0.145, 0.95], [1.74, 0.18, 1.05], [1.86, 0.17, 1.05], [1.87, 0.09, 0.3], [1.5, 0.08, 0.08]], 14, Color(0.27, 0.25, 0.22))
	for sx: float in [-1.0, 1.0]:
		DiveSite._tube(st, xf * Vector3(sx * 0.15, 0.78, 0), xf * Vector3(sx * 0.32, 0.78, 0), 0.06, 0.06, Color(0.24, 0.22, 0.2), Color(0.3, 0.27, 0.24), 8)


## Sườn và ván tàu gãy nằm trên cát.
static func _timber(st: SurfaceTool) -> void:
	var w := Color(0.33, 0.26, 0.18)
	for i in 4:
		var z := -1.5 + i * 0.95
		_arm(st, Vector3(-0.3, -0.25, z), Vector3(1.4, -0.1, z), Vector3(1.75, 1.1 - 0.16 * i, z), 0.11, 0.07, w.darkened(0.2), w, 6, 5)
	DiveSite._tube(st, Vector3(-0.35, 0.02, -2.2), Vector3(-0.2, 0.1, 2.3), 0.15, 0.13, w.darkened(0.25), w.darkened(0.1), 6)
	DiveSite._tube(st, Vector3(1.0, 0.05, -2.0), Vector3(1.15, 0.12, 1.9), 0.07, 0.06, w, w.lightened(0.05), 4)
