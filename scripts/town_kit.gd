class_name TownKit
extends RefCounted
## Đồ vật phố, cảng, chợ, trại dựng từ model quét ảnh CC0 (assets/town/do, tools/town/props.py) + khối gỗ, vải, sắt dựng
## bằng code (AJ3). Thay các model low-poly Kenney / village: gọi theo TÊN MODEL CŨ, mesh trả về nằm trong khung toạ độ và
## cỡ của model cũ nên chỗ đặt, tỉ lệ, va chạm ở nơi gọi giữ nguyên.
## Island._pieces() / _place() / _home_prop() tự chuyển sang đây (tàu dùng Island.kit(), không đổi).

const DIR := "res://assets/town/do/"

## Tên model cũ -> hàm dựng. Hàm nhận Batch và dựng theo mét; số cuối = 1 mét bằng bao nhiêu đơn vị của model cũ.
const OLD := {
	"barrel": [1.40], "crate": [1.0], "crate-bottles": [1.0], "Prop_Crate": [1.0],
	"cannon": [1.12], "cannon-mobile": [1.30], "cannon-ball": [1.0], "tool-paddle": [1.0],
	"boat-row-small": [1.0], "boat-row-large": [1.0], "structure-platform-small": [1.0],
	"fish": [0.38], "fish-large": [0.42], "bucket": [0.36], "campfire-pit": [0.20], "campfire-fishing-stand": [0.20],
	"structure-canvas": [0.20], "workbench": [0.24], "workbench-anvil": [0.25], "resource-planks": [0.25],
	"tool-shovel": [0.26], "signpost": [0.20], "Door_1_Flat": [1.0], "Door_4_Flat": [1.0], "ship-wreck": [1.0], "statue_column": [1.0], "Prop_Wagon": [1.0], "Prop_WoodenFence_Single": [1.0],
}

static var _mesh := {}
static var _src := {}


static func has(path: String) -> bool:
	return OLD.has(path.get_file().get_basename())


## Xác tàu gỗ mắc cạn: sống tàu, sườn cong trơ ra, ván vỏ còn từng mảng, một cột buồm gãy. Cỡ như model Kenney cũ (4,8 x 10,6).
static func _wreck(b: GeoKit.Batch, rng: RandomNumberGenerator) -> void:
	var rot := GeoKit.mat("wood_old", Color(0.52, 0.46, 0.38))
	var dark := GeoKit.mat("beam", Color(0.44, 0.37, 0.30))
	# Nửa rộng và độ vểnh theo chiều dài t (-1 đuôi .. 1 mũi).
	var half := func(t: float) -> float: return 2.15 * pow(maxf(1.0 - pow(absf(t), 2.6), 0.0), 0.6)
	var keel := func(t: float) -> float: return 0.10 + 0.9 * pow(absf(t), 5.0)
	var pt := func(t: float, a: float, sx: float) -> Vector3:      # a: 0 sống tàu .. 1 mép boong
		var hw: float = half.call(t)
		var y0: float = keel.call(t)
		return Vector3(sx * hw * pow(sin(a * PI * 0.5), 0.72), y0 + (2.75 - y0 * 0.4) * (1.0 - cos(a * PI * 0.5)) + 0.25 * t * t, t * 5.0)
	for i in 10:
		var t0 := -0.98 + i * 0.196
		b.beam(dark, Vector3(0, keel.call(t0), t0 * 5.0), Vector3(0, keel.call(t0 + 0.196), (t0 + 0.196) * 5.0), 0.26, 0.30, 0.02)
	for i in 15:
		var t := -0.88 + i * 0.126
		for sx: float in [-1.0, 1.0]:
			var top := rng.randf_range(0.55, 1.05) if rng.randf() < 0.45 else 1.0
			var n := 6
			for k in n:
				var a0 := top * k / float(n)
				var a1 := top * (k + 1) / float(n)
				var p0: Vector3 = pt.call(t, a0, sx)
				var p1: Vector3 = pt.call(t, a1, sx)
				b.beam(dark, p0, p1 + (p1 - p0) * 0.06, 0.15, 0.17, 0.012, Vector3.BACK)
	# Ván vỏ: từng đoạn hai sườn, càng lên cao càng mất nhiều.
	for sx2: float in [-1.0, 1.0]:
		for r in 11:
			var a := 0.10 + r * 0.082
			for i in 7:
				if rng.randf() < 0.12 + 0.055 * r + (0.2 if sx2 > 0.0 else 0.0):
					continue
				var t1 := -0.88 + i * 0.252
				for h in 2:
					var q0: Vector3 = pt.call(t1 + h * 0.126, a, sx2)
					var q1: Vector3 = pt.call(t1 + (h + 1) * 0.126, a, sx2)
					var up: Vector3 = (pt.call(t1, a + 0.05, sx2) as Vector3) - (pt.call(t1, a - 0.05, sx2) as Vector3)
					var out := up.cross(q1 - q0).normalized() * (1.0 if sx2 < 0.0 else -1.0)
					if out.x * sx2 < 0.0:
						out = -out
					b.beam(rot, q0 + out * 0.10, q1 + out * 0.10 + (q1 - q0) * 0.02, 0.05, 0.285, 0.006, up)
	# Vài xà ngang boong, ván boong rơi, cột buồm gãy.
	for t2: float in [-0.62, -0.36, 0.14, 0.40]:
		b.beam(dark, pt.call(t2, 0.93, -1.0), pt.call(t2, 0.93, 1.0), 0.14, 0.16, 0.015)
	for i in 6:
		b.box(rot, Vector3(0.22, 0.045, rng.randf_range(1.6, 2.8)), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)), Vector3(rng.randf_range(-1.1, 1.1), rng.randf_range(0.8, 1.7), rng.randf_range(-2.8, 2.6))), 0.006)
	b.cyl(dark, Vector3(0.0, 0.3, 0.5), Vector3(0.25, 5.4, 0.1), 0.19, 0.15, 10)
	b.cyl(dark, Vector3(0.3, 5.1, 0.1), Vector3(2.9, 0.6, -1.9), 0.14, 0.09, 9)
	b.cyl(Settlement.m_rope(), Vector3(0.25, 5.2, 0.1), Vector3(-1.9, 2.7, 1.2), 0.018, 0.018, 5, false)


static func mat() -> ShaderMaterial:
	if not Island._mats.has("town_do"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/town_prop.gdshader")
		m.set_shader_parameter("c_tex", load("res://assets/town/do_c.webp"))
		m.set_shader_parameter("n_tex", load("res://assets/town/do_n.jpg"))
		m.set_shader_parameter("noise_a", Island._noise_tex(false))
		Island._mats["town_do"] = m
	return Island._mats["town_do"]


## Mảng đỉnh của một món quét ảnh.
static func scan(id: String) -> Array:
	if not _src.has(id):
		_src[id] = (load(DIR + id + ".res") as Resource).get_meta("cpu")
	return _src[id]


## Đặt một món quét ảnh vào bộ gom (xf được phép có tỉ lệ).
static func put(b: GeoKit.Batch, id: String, xf: Transform3D) -> void:
	b._add("town_do", mat(), scan(id), xf)


static func at(p: Vector3, yaw := 0.0, s := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p)


## Mesh của một món theo tên model cũ. variant: vài món có hơn một dáng.
static func mesh(path: String, variant := 0) -> ArrayMesh:
	var nm := path.get_file().get_basename()
	var key := nm + (":%d" % variant if variant > 0 else "")
	if _mesh.has(key):
		return _mesh[key]
	var b := GeoKit.Batch.new()
	_build(b, nm, variant)
	# Đưa về đơn vị của model cũ.
	var k: float = OLD[nm][0]
	if k != 1.0:
		for c: String in b.chunks:
			var ch: Array = b.chunks[c]
			ch[0] = Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO) * (ch[0] as PackedVector3Array)
	var m := b.commit()
	# Batch khác gộp món này vào thì lấy mảng ở CPU, khỏi đọc ngược từ GPU.
	var s := 0
	for c2: String in b.chunks:
		var ch2: Array = b.chunks[c2]
		if (ch2[0] as PackedVector3Array).is_empty():
			continue
		GeoKit._cpu["%d:%d" % [m.get_instance_id(), s]] = [ch2[0], ch2[1], ch2[2], ch2[3]]
		s += 1
	_mesh[key] = m
	return m


static func node(path: String, variant := 0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = path.get_file().get_basename()
	mi.mesh = mesh(path, variant)
	return mi


## Như Island.kit(): một Node3D bọc ngoài (nơi gọi đổi cỡ, dò AABB các con).
static func wrap(nm: String) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.add_child(node(nm))
	return n


static func _wood() -> Material:
	return GeoKit.mat("wood_planks", Color(0.66, 0.57, 0.46))


static func _dark() -> Material:
	return GeoKit.mat("wood_planks", Color(0.44, 0.35, 0.26))


static func _beam() -> Material:
	return GeoKit.mat("beam", Color(0.70, 0.60, 0.48))


static func _build(b: GeoKit.Batch, nm: String, variant: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(nm) + variant
	match nm:
		"barrel":
			put(b, "thung", Transform3D())
		"crate":
			if variant == 1:
				for x: float in [-0.29, 0.29]:
					put(b, "hom_dai", at(Vector3(x, 0.01, rng.randf_range(-0.04, 0.04)), rng.randf_range(-0.04, 0.04), 1.05))
				put(b, "hom_dai", at(Vector3(0.02, 0.48, 0.0), 0.35, 1.0))
			elif variant == 2:
				crate(b, Vector3(1.0, 0.62, 1.0), Transform3D(), true)
				_produce(b, rng, Vector3(0, 0.50, 0), 0.40, 0.40, ["tao", "chanh", "luu"][rng.randi() % 3], 26)
				put(b, "gio", at(Vector3(0.74, 0.0, 0.35), 0.4, 1.5))
			else:
				crate(b, Vector3(1.04, 0.77, 1.26), Transform3D(), false)
		"Prop_Crate":
			crate(b, Vector3(1.06, 1.04, 1.06), Transform3D(), false)
		"crate-bottles":
			crate(b, Vector3(1.0, 0.60, 1.2), Transform3D(), true)
			b.box(GeoKit.mat("thatch"), Vector3(0.88, 0.05, 1.08), Transform3D(Basis(), Vector3(0, 0.36, 0)), 0.0)
			var glass := GeoKit.flat("chai_xanh", Color(0.030, 0.055, 0.030), 0.12, 0.0)
			for i in 3:
				for j in 4:
					if rng.randf() < 0.15:
						continue
					var p := Vector3(-0.29 + i * 0.29, 0.30, -0.40 + j * 0.27) + Vector3(rng.randf_range(-0.02, 0.02), 0, rng.randf_range(-0.02, 0.02))
					TownProps.put(b, glass, TownProps.lathe("chai", [Vector2(0.095, 0.0), Vector2(0.10, 0.02), Vector2(0.10, 0.30), Vector2(0.085, 0.38), Vector2(0.036, 0.46), Vector2(0.032, 0.60), Vector2(0.040, 0.61), Vector2(0.040, 0.635), Vector2(0.0, 0.64)], 10),
						Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.08, 0.08)), p))
		"cannon", "cannon-mobile":
			put(b, "phao", at(Vector3(0, 0, -0.42)))
		"cannon-ball":
			b.mesh(_ball(), Transform3D(), GeoKit.flat("gang", Color(0.09, 0.09, 0.095), 0.55, 0.75))
		"tool-paddle":
			b.cyl(_beam(), Vector3(0, 0.62, 0), Vector3(0, 2.32, 0), 0.034, 0.028, 8)
			b.box(_beam(), Vector3(0.17, 0.72, 0.03), Transform3D(Basis(), Vector3(0, 0.38, 0)), 0.012)
			b.box(_beam(), Vector3(0.22, 0.05, 0.05), Transform3D(Basis(), Vector3(0, 2.33, 0)), 0.015)
		"boat-row-small", "boat-row-large":
			var L := 0.315 if nm == "boat-row-small" else 0.37
			b.mesh(Whaleboat.mesh(), Transform3D(Basis.from_scale(Vector3(0.44, 0.48, L)), Vector3(0, 0.17, 0)))
			for sx: float in [-1.0, 1.0]:
				b.mesh(Whaleboat.oar_mesh(), _oar_xf(sx, L))
		"structure-platform-small":
			for i in 8:
				b.box(_wood(), Vector3(1.84, 0.05, 0.29), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.01, 0.01)), Vector3(rng.randf_range(-0.03, 0.03), 0.87, -1.10 + i * 0.314)), 0.008)
			for sx2: float in [-0.8, 0.8]:
				b.beam(_beam(), Vector3(sx2, 0.80, -1.22), Vector3(sx2, 0.80, 1.22), 0.10, 0.12)
				for sz: float in [-1.05, 1.05]:
					b.box(_beam(), Vector3(0.12, 0.86, 0.12), Transform3D(Basis(), Vector3(sx2, 0.40, sz)), 0.012)
				b.beam(_beam(), Vector3(sx2, 0.10, -1.0), Vector3(sx2, 0.72, 1.0), 0.06, 0.08)
			b.box(_wood(), Vector3(0.5, 0.05, 1.5), Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.2, 0.93, 0.1)), 0.008)
			put(b, "bua", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, 0.7), Vector3(-0.4, 0.915, 0.4)))
			put(b, "cua_tay", Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.1, 0.97, -0.3)))
		"fish", "fish-large":
			fish(b, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.035, 0)), 0.5 if nm == "fish" else 0.72)
		"bucket":
			put(b, "xo", Transform3D())
		"campfire-pit":
			put(b, "bep_lua", Transform3D(Basis(), Vector3(0, 0.06, 0)))
			var coal := GeoKit.mat("beam", Color(0.13, 0.11, 0.10))
			for i in 7:
				var a := TAU * i / 7.0 + rng.randf_range(-0.2, 0.2)
				var d := Vector3(cos(a), 0, sin(a))
				b.cyl(coal, d * rng.randf_range(0.36, 0.46) + Vector3(0, 0.03, 0), d * -0.06 + Vector3(0, rng.randf_range(0.26, 0.40), 0), 0.05, 0.035, 6)
			b.cyl(GeoKit.mat("dirt", Color(0.16, 0.15, 0.14)), Vector3(0, 0.0, 0), Vector3(0, 0.05, 0), 0.5, 0.42, 12)
		"campfire-fishing-stand":
			for sx3: float in [-0.85, 0.85]:
				for s: float in [-1.0, 1.0]:
					b.cyl(_beam(), Vector3(sx3, -0.05, s * 0.42), Vector3(sx3 * 0.98, 1.38, s * -0.06), 0.035, 0.026, 6)
			b.cyl(_beam(), Vector3(-1.0, 1.24, 0), Vector3(1.0, 1.26, 0), 0.028, 0.024, 6)
			for i in 5:
				fish(b, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.62 + i * 0.31, 0.98 + rng.randf_range(-0.02, 0.02), 0)), rng.randf_range(0.42, 0.55))
		"structure-canvas":
			awning(b, 2.4, 2.2, 2.35, 1)
		"workbench", "workbench-anvil":
			bench(b, rng, nm == "workbench-anvil")
		"resource-planks":
			for r in 3:
				for i in 4:
					b.box(_wood(), Vector3(0.30, 0.06, 2.4 + rng.randf_range(-0.12, 0.12)), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.02, 0.02)), Vector3(-0.50 + i * 0.335, 0.10 + r * 0.11, rng.randf_range(-0.05, 0.05))), 0.006)
				if r < 3:
					for z: float in [-0.8, 0.8]:
						b.box(_dark(), Vector3(1.30, 0.045, 0.07), Transform3D(Basis(), Vector3(0, 0.048 + r * 0.11, z)), 0.0)
		"tool-shovel":
			put(b, "xeng", Transform3D(Basis(), Vector3(0, 0.52, 0)))
		"signpost":
			b.box(_beam(), Vector3(0.13, 2.35, 0.13), Transform3D(Basis(Vector3.UP, 0.1), Vector3(0, 1.1, 0)), 0.02)
			for e: Array in [[1.0, 1.98, 0.16], [-1.0, 1.62, -0.22]]:
				var r2 := Basis(Vector3.UP, float(e[2]))
				var c := Vector3(0, float(e[1]), 0) + r2 * Vector3(float(e[0]) * 0.30, 0, 0.085)
				b.box(_wood(), Vector3(0.82, 0.22, 0.035), Transform3D(r2, c), 0.01)
				b.box(_wood(), Vector3(0.155, 0.155, 0.034), Transform3D(r2 * Basis(Vector3.BACK, PI * 0.25), c + r2 * Vector3(float(e[0]) * 0.41, 0, 0)), 0.008)
		"statue_column":
			var st := GeoKit.mat("stone_wall")
			b.box(st, Vector3(0.34, 0.10, 0.34), Transform3D(Basis(), Vector3(0, 0.03, 0)), 0.015)
			TownProps.put(b, st, TownProps.lathe("cot_da", [Vector2(0.15, 0.08), Vector2(0.15, 0.12), Vector2(0.115, 0.15), Vector2(0.105, 0.17), Vector2(0.100, 0.40), Vector2(0.088, 0.66), Vector2(0.10, 0.68), Vector2(0.10, 0.70), Vector2(0.14, 0.73), Vector2(0.0, 0.73)], 18), Transform3D())
			b.box(st, Vector3(0.30, 0.045, 0.30), Transform3D(Basis(), Vector3(0, 0.75, 0)), 0.01)
			TownProps.put(b, st, TownProps.lathe("cau_da", [Vector2(0.05, 0.77), Vector2(0.045, 0.79), Vector2(0.085, 0.82), Vector2(0.10, 0.865), Vector2(0.085, 0.91), Vector2(0.045, 0.94), Vector2(0.0, 0.95)], 16), Transform3D())
		"ship-wreck":
			_wreck(b, rng)
		"Prop_Wagon":
			wagon(b, rng)
		"Door_1_Flat", "Door_4_Flat":
			door_leaf(b, nm == "Door_4_Flat")
		"Prop_WoodenFence_Single":
			b.box(_beam(), Vector3(0.12, 1.12, 0.12), Transform3D(Basis(Vector3.UP, 0.12), Vector3(-0.99, 0.40, 0)), 0.02)
			for i in 2:
				var y := 0.36 + i * 0.36
				b.beam(_beam(), Vector3(-1.10, y + 0.02, 0.05), Vector3(1.10, y - 0.02, 0.05), 0.045, 0.12, 0.014)


# ---------- Khối dùng chung (cũng gọi thẳng từ settlement.gd, towns.gd) ----------

## Mặt cầu gỗ trong đúng khối hộp sz (tâm ở gốc): ván ngang hở khe, so le, ba dầm dọc bên dưới.
static func deck(sz: Vector3) -> ArrayMesh:
	var key := "_cau%.1f_%.1f" % [sz.x, sz.z]
	if _mesh.has(key):
		return _mesh[key]
	var b := GeoKit.Batch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var n := int(sz.z / 0.27)
	var w := _wood()
	for i in n:
		b.box(w, Vector3(sz.x + rng.randf_range(-0.10, 0.08), 0.055, sz.z / n - rng.randf_range(0.012, 0.03)), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.008, 0.008)), Vector3(rng.randf_range(-0.03, 0.03), sz.y * 0.5 - 0.028 - rng.randf_range(0.0, 0.008), -sz.z * 0.5 + (i + 0.5) * sz.z / n)), 0.0)
	for x: float in [-0.42, 0.0, 0.42]:
		b.box(_beam(), Vector3(0.22, sz.y - 0.07, sz.z), Transform3D(Basis(), Vector3(x * sz.x, -0.035, 0)), 0.0)
	_mesh[key] = b.commit()
	return _mesh[key]


## Hòm ván đóng nẹp cỡ sz, đáy ở y = 0 của xf; open = không nắp.
static func crate(b: GeoKit.Batch, sz: Vector3, xf: Transform3D, open: bool) -> void:
	var w := _wood()
	var h := sz * 0.5
	var t := 0.028
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sz)
	var rows := maxi(2, int(round(sz.y / 0.21)))
	var rh := sz.y / rows
	for i in rows:
		var y := (i + 0.5) * rh
		for s: float in [-1.0, 1.0]:
			b.box(w, Vector3(sz.x - 0.02, rh - 0.012, t), xf * Transform3D(Basis(), Vector3(0, y, s * (h.z - 0.045 + rng.randf_range(-0.003, 0.003)))), 0.004)
			b.box(w, Vector3(t, rh - 0.012, sz.z - 0.10), xf * Transform3D(Basis(), Vector3(s * (h.x - 0.045 + rng.randf_range(-0.003, 0.003)), y, 0)), 0.004)
	var d := _beam()
	for sx: float in [-1.0, 1.0]:
		for sz2: float in [-1.0, 1.0]:
			b.box(d, Vector3(0.09, sz.y, 0.032), xf * Transform3D(Basis(), Vector3(sx * (h.x - 0.045), h.y, sz2 * (h.z - 0.016))), 0.006)
			b.box(d, Vector3(0.032, sz.y, 0.09), xf * Transform3D(Basis(), Vector3(sx * (h.x - 0.016), h.y, sz2 * (h.z - 0.075))), 0.006)
	for s3: float in [-1.0, 1.0]:
		var dg := Vector2(sz.x - 0.18, sz.y - 0.02)
		b.box(d, Vector3(dg.length() - 0.06, 0.085, 0.026), xf * Transform3D(Basis(Vector3.BACK, atan2(dg.y, dg.x) * s3), Vector3(0, h.y, s3 * (h.z - 0.018))), 0.005)
	b.box(w, Vector3(sz.x - 0.1, 0.03, sz.z - 0.1), xf * Transform3D(Basis(), Vector3(0, 0.04, 0)), 0.0)
	if not open:
		var n := maxi(3, int(round(sz.x / 0.24)))
		for i2 in n:
			b.box(w, Vector3(sz.x / n - 0.012, t, sz.z), xf * Transform3D(Basis(), Vector3(-h.x + (i2 + 0.5) * sz.x / n, sz.y - t * 0.5 + rng.randf_range(-0.002, 0.003), 0)), 0.004)
		for s4: float in [-1.0, 1.0]:
			b.box(d, Vector3(sz.x, 0.026, 0.09), xf * Transform3D(Basis(), Vector3(0, sz.y + 0.012, s4 * (h.z - 0.14))), 0.005)


## Rải n quả / củ thành lớp đầy trong khay nửa cỡ hx, hz (tâm p).
static func _produce(b: GeoKit.Batch, rng: RandomNumberGenerator, p: Vector3, hx: float, hz: float, id: String, n: int, s := 1.35) -> void:
	for i in n:
		var u := fposmod(i * 0.7549, 1.0) * 2.0 - 1.0
		var v := fposmod(i * 0.5698, 1.0) * 2.0 - 1.0
		var hump := (1.0 - u * u) * (1.0 - v * v) * 0.09
		put(b, id, Transform3D(Basis(Vector3(rng.randf() - 0.5, rng.randf(), rng.randf() - 0.5).normalized(), rng.randf() * TAU).scaled(Vector3.ONE * s * rng.randf_range(0.9, 1.1)), p + Vector3(u * hx, hump, v * hz)))


## Hàng rau quả trên quầy: ba khay gỗ / giỏ đầy.
static func greens(b: GeoKit.Batch, xf: Transform3D, width: float, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var kinds := ["tao", "chanh_xanh", "hanh", "khoai", "luu", "chanh"]
	var o := rng.randi() % kinds.size()
	var nb := GeoKit.Batch.new()
	for i in 3:
		var x := (i - 1) * width / 3.0
		crate(nb, Vector3(width / 3.0 - 0.06, 0.16, 0.52), Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(x, 0.0, 0.0)), true)
		_produce(nb, rng, Vector3(x, 0.13, 0.0), width / 6.0 - 0.09, 0.19, kinds[(o + i) % kinds.size()], 22, 1.25)
	put(nb, "chuoi", Transform3D(Basis(Vector3.BACK, 1.4), Vector3(width * 0.44, 0.14, -0.30)))
	add_batch(b, nb, xf)


## Chép mọi khối của bộ gom nb (dựng quanh gốc 0) vào b với biến đổi xf.
static func add_batch(b: GeoKit.Batch, nb: GeoKit.Batch, xf: Transform3D) -> void:
	for k: String in nb.chunks:
		b._add(k, nb.mats[k], nb.chunks[k], xf)


## Con cá nằm / treo dài L mét, đầu về +Z của xf.
static func fish(b: GeoKit.Batch, xf: Transform3D, L: float) -> void:
	var m := SeaLife.fish_mesh("fish")
	b.mesh(m, xf * Transform3D(Basis.from_scale(Vector3.ONE * L), Vector3.ZERO), GeoKit.flat("ca_ban", Color(0.40, 0.44, 0.47), 0.32, 0.25, 0.0, true))


static func _ball() -> Mesh:
	if not _mesh.has("_ball"):
		var s := SphereMesh.new()
		s.radius = 0.31
		s.height = 0.62
		s.radial_segments = 14
		s.rings = 8
		_mesh["_ball"] = s
	return _mesh["_ball"]


static func _oar_xf(sx: float, L: float) -> Transform3D:
	var m: AABB = Whaleboat.oar_mesh().get_aabb()
	var ax := m.get_longest_axis_index()
	var bs := Basis()
	if ax == 0:
		bs = Basis(Vector3.UP, PI * 0.5)
	elif ax == 1:
		bs = Basis(Vector3.RIGHT, PI * 0.5)
	var k := Whaleboat.HL * L * 1.45 / m.size[ax]
	bs = Basis(Vector3.UP, sx * 0.05) * bs * Basis.from_scale(Vector3.ONE * k)
	return Transform3D(bs, Vector3(sx * 0.17, 0.42, 0.0) - bs * m.get_center())


## Mái vải bốn cột cỡ W x D, cao H: vải võng, diềm răng cưa phía trước (+Z). ci = màu vải (Settlement.m_canvas).
static func awning(b: GeoKit.Batch, W: float, D: float, H: float, ci: int) -> void:
	var d := _beam()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(d, Vector3(0.09, H + (0.0 if sz > 0.0 else 0.18), 0.09), Transform3D(Basis(), Vector3(sx * (W * 0.5 - 0.05), H * 0.5 + (0.0 if sz > 0.0 else 0.09), sz * (D * 0.5 - 0.05))), 0.012)
		b.beam(d, Vector3(sx * (W * 0.5 - 0.05), H + 0.14, -D * 0.5), Vector3(sx * (W * 0.5 - 0.05), H - 0.04, D * 0.5), 0.05, 0.06, 0.008)
	for sz2: float in [-1.0, 1.0]:
		b.box(d, Vector3(W, 0.06, 0.06), Transform3D(Basis(), Vector3(0, H + (-0.05 if sz2 > 0.0 else 0.13), sz2 * (D * 0.5 - 0.05))), 0.008)
	cloth_roof(b, Vector3(-W * 0.5 - 0.08, H + 0.19, -D * 0.5 - 0.06), Vector3(W * 0.5 + 0.08, H + 0.01, D * 0.5 + 0.12), ci, 0.07, true)


## Tấm vải căng từ mép sau (z nhỏ, cao a.y) tới mép trước (cao b_.y), võng sag; flap = diềm rủ ở mép trước.
static func cloth_roof(b: GeoKit.Batch, a: Vector3, b_: Vector3, ci: int, sag: float, flap: bool) -> void:
	var nx := 10
	var nz := 5
	var pt := func(i: int, j: int) -> Vector3:
		var u := i / float(nx)
		var v := j / float(nz)
		var y := lerpf(a.y, b_.y, v) - sag * sin(PI * u) * (0.35 + 0.65 * sin(PI * v)) + 0.012 * sin(u * 23.0 + v * 9.0)
		return Vector3(lerpf(a.x, b_.x, u), y, lerpf(a.z, b_.z, v))
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uv := PackedVector2Array()
	var quad := func(p: Array, up: Vector3) -> void:
		var n := ((p[1] as Vector3) - (p[0] as Vector3)).cross((p[3] as Vector3) - (p[0] as Vector3)).normalized()
		if n.dot(up) < 0.0:
			n = -n
		var o := [0, 1, 2, 0, 2, 3] if ((p[1] as Vector3) - (p[0] as Vector3)).cross((p[2] as Vector3) - (p[0] as Vector3)).dot(n) < 0.0 else [0, 2, 1, 0, 3, 2]
		for q: int in o:
			vs.append(p[q])
			ns.append(n)
			uv.append(Vector2(p[q].x, p[q].z + p[q].y) * 0.5)
	for i in nx:
		for j in nz:
			quad.call([pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)], Vector3.UP)
		if flap:
			var p0: Vector3 = pt.call(i, nz)
			var p1: Vector3 = pt.call(i + 1, nz)
			var m := (p0 + p1) * 0.5
			var out := Vector3(0, 0, 0.03)
			quad.call([p0, p1, p1 + Vector3(0, -0.12, 0) + out, p0 + Vector3(0, -0.12, 0) + out], Vector3.BACK)
			quad.call([p0 + Vector3(0, -0.12, 0) + out, p1 + Vector3(0, -0.12, 0) + out, m + Vector3(0.03, -0.21, 0.035), m + Vector3(-0.03, -0.21, 0.035)], Vector3.BACK)
	var cm := Settlement.m_canvas(ci)
	b._add("p%d" % cm.get_instance_id(), cm, [vs, ns, uv], Transform3D.IDENTITY, 1)


## Khung sạp chợ: bốn cột, mái vải võng, quầy ván (mặt quầy cao 0,95 m, mặt trước +Z).
static func stall_frame(ci: int) -> GeoKit.Batch:
	if not _src.has("_sap%d" % ci):
		var b := GeoKit.Batch.new()
		awning(b, 2.7, 2.1, 2.30, ci)
		var w := _wood()
		for i in 4:
			b.box(w, Vector3(2.5 - 0.03 * (i % 2), 0.04, 0.22), Transform3D(Basis(Vector3.UP, 0.004 * (i - 1.5)), Vector3(0, 0.93, 0.02 + i * 0.226)), 0.006)
			b.box(w, Vector3(2.44, 0.195, 0.03), Transform3D(Basis(), Vector3(0.01 * (i % 2), 0.14 + i * 0.205, 0.75)), 0.006)
		for sx: float in [-1.14, 0.0, 1.14]:
			for z: float in [0.0, 0.69]:
				b.box(_beam(), Vector3(0.08, 0.91, 0.08), Transform3D(Basis(), Vector3(sx, 0.455, z)), 0.01)
		_src["_sap%d" % ci] = b
	return _src["_sap%d" % ci]


## Hàng gốm bày trên quầy và dưới đất cạnh sạp.
static func pots() -> GeoKit.Batch:
	if not _src.has("_gom"):
		var b := GeoKit.Batch.new()
		var kinds := ["jug", "crock", "bowl", "jug", "amphora", "bowl"]
		for i in 6:
			TownProps.jar(b, kinds[i], ["terracotta", "glaze_brown", "glaze_cream"][i % 3], Vector3(-0.98 + i * 0.39, 0.95, 0.28 + 0.14 * (i % 2)), i * 1.7, 0.42)
		TownProps.jar(b, "amphora", "terracotta", Vector3(1.62, 0.0, 0.40), 0.4, 0.95)
		TownProps.jar(b, "crock", "glaze_brown", Vector3(1.66, 0.0, -0.35), 1.0, 0.75)
		put(b, "chum", at(Vector3(-1.72, 0.0, 0.25), 0.7, 1.15))
		_src["_gom"] = b
	return _src["_gom"]


## Sạp chợ có mái vải: quầy ván, hàng theo `goods` (tên model hàng cũ ở nơi gọi), hòm và sọt hai bên.
static func stall(goods: String, ci: int) -> ArrayMesh:
	var key := "stall_%s_%d" % [goods, ci]
	if _mesh.has(key):
		return _mesh[key]
	var b := GeoKit.Batch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	add_batch(b, stall_frame(ci), Transform3D.IDENTITY)
	match goods:
		"pot_large":
			add_batch(b, pots(), Transform3D.IDENTITY)
		"vai":
			for i in 6:
				var c := GeoKit.mat("cloth", [Color(0.55, 0.16, 0.13), Color(0.86, 0.80, 0.66), Color(0.17, 0.27, 0.42), Color(0.62, 0.46, 0.20), Color(0.30, 0.38, 0.27), Color(0.78, 0.72, 0.60)][i])
				b.cyl(c, Vector3(-0.98 + i * 0.36, 1.035, 0.02), Vector3(-0.94 + i * 0.36, 1.035, 0.69), 0.085, 0.085, 12)
				if i < 5:
					b.cyl(c, Vector3(-0.80 + i * 0.36, 1.18, 0.06), Vector3(-0.77 + i * 0.36, 1.18, 0.66), 0.08, 0.08, 12)
			put(b, "gio", at(Vector3(1.55, 0.0, 0.2), 0.5, 1.7))
		_:
			greens(b, Transform3D(Basis(), Vector3(0, 0.95, 0.35)), 2.3, hash(goods) + ci)
			for i in 2:
				put(b, "gio", at(Vector3(1.55, 0.0, -0.30 + i * 0.62), 0.3 + i, 1.55))
				_produce(b, rng, Vector3(1.55, 0.10, -0.30 + i * 0.62), 0.16, 0.12, ["khoai", "tao"][i], 14, 1.4)
			sack(b, Transform3D(Basis(Vector3.UP, 1.2), Vector3(0.4, 0.0, -0.75)), 1.0)
	put(b, "hom_dai", at(Vector3(-1.62, 0.01, -0.45), 0.12, 0.95))
	put(b, "ghe", at(Vector3(-0.5, 0.0, -0.62), 0.6))
	_mesh[key] = b.commit()
	return _mesh[key]


## Bàn thợ: bàn gỗ + đồ nghề; anvil = đe sắt trên đôn gỗ.
static func bench(b: GeoKit.Batch, rng: RandomNumberGenerator, anvil: bool) -> void:
	if anvil:
		var iron := GeoKit.flat("de_sat", Color(0.10, 0.10, 0.11), 0.42, 0.8)
		b.cyl(_beam(), Vector3(0, -0.03, 0), Vector3(0, 0.55, 0), 0.31, 0.28, 14)
		b.box(iron, Vector3(0.20, 0.10, 0.30), Transform3D(Basis(), Vector3(0, 0.60, 0)), 0.03)
		b.box(iron, Vector3(0.11, 0.12, 0.18), Transform3D(Basis(), Vector3(0, 0.70, 0)), 0.03)
		b.box(iron, Vector3(0.15, 0.13, 0.44), Transform3D(Basis(), Vector3(0, 0.80, 0.02)), 0.02)
		b.cyl(iron, Vector3(0, 0.81, -0.18), Vector3(0, 0.84, -0.46), 0.062, 0.012, 10)
		put(b, "bua", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, 0.5), Vector3(0.0, 0.88, 0.1)))
		put(b, "xo", at(Vector3(0.62, 0, 0.2), 0.6))
		return
	put(b, "ban_cao", at(Vector3(0.05, 0, 0), 0.0, 1.12))
	put(b, "cua_tay", Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, 0.0), Vector3(-0.1, 0.925, -0.15)))
	put(b, "bua", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, 0.9), Vector3(0.30, 0.91, 0.1)))
	put(b, "gio", at(Vector3(-0.32, 0.895, 0.12), 0.3))
	put(b, "ghe", at(Vector3(0.35, 0, 0.62), rng.randf() * TAU))


## Cánh cửa nhà dân mở được (AM2: HouseShell.DOOR_AT, bản lề ở x = 0, cánh về +X): ván sơn, nẹp, bản lề sắt, vòng kéo.
static func door_leaf(b: GeoKit.Batch, braced: bool) -> void:
	var son := HouseSkin.mat("son")
	var iron := Settlement.m_iron()
	for i in 5:
		b.box(son, Vector3(0.218, 2.09, 0.045), Transform3D(Basis(), Vector3(0.066 + i * 0.222, 1.085, -0.03 + 0.002 * (i % 2))), 0.006)
	for y: float in [0.32, 1.08, 1.86]:
		b.box(son, Vector3(1.04, 0.14, 0.026), Transform3D(Basis(), Vector3(0.51, y, 0.004)), 0.007)
	if braced:
		for e: Array in [[0.70, 1.0], [1.47, -1.0]]:
			b.box(son, Vector3(1.16, 0.11, 0.022), Transform3D(Basis(Vector3.BACK, float(e[1]) * 0.55), Vector3(0.51, e[0], 0.0)), 0.006)
	for y2: float in [0.32, 1.86]:
		b.box(iron, Vector3(0.74, 0.042, 0.008), Transform3D(Basis(), Vector3(0.33, y2, 0.021)), 0.0)
	for z: float in [0.024, -0.062]:
		b.box(iron, Vector3(0.075, 0.20, 0.010), Transform3D(Basis(), Vector3(0.94, 1.02, z)), 0.0)
		b.box(iron, Vector3(0.022, 0.13, 0.022), Transform3D(Basis(), Vector3(0.94, 1.02, z * 1.0 + signf(z) * 0.03)), 0.006)
		for s: float in [-1.0, 1.0]:
			b.box(iron, Vector3(0.018, 0.018, 0.035), Transform3D(Basis(), Vector3(0.94, 1.02 + s * 0.058, z + signf(z) * 0.016)), 0.0)


## Bánh xe gỗ tám nan bán kính r, trục dọc X, tâm c.
static func wheel(b: GeoKit.Batch, c: Vector3, r: float) -> void:
	var w := _beam()
	var iron := Settlement.m_iron()
	var n := 14
	for i in n:
		var a := TAU * i / n
		var a2 := TAU * (i + 1) / n
		var p := c + Vector3(0, sin(a), cos(a)) * (r - 0.05)
		var q := c + Vector3(0, sin(a2), cos(a2)) * (r - 0.05)
		var mid := ((p + q) * 0.5 - c).normalized()
		b.beam(w, p - (q - p) * 0.04, q + (q - p) * 0.04, 0.07, 0.09, 0.008, mid)
		b.beam(iron, p + mid * 0.05 - (q - p) * 0.04, q + mid * 0.05 + (q - p) * 0.04, 0.065, 0.014, 0.0, mid)
		if i % 2 == 0:
			b.beam(w, c, c + (p - c) * 0.97, 0.04, 0.055, 0.006, Vector3.RIGHT)
	b.cyl(w, c - Vector3(0.12, 0, 0), c + Vector3(0.12, 0, 0), 0.10, 0.10, 10)
	b.cyl(iron, c - Vector3(0.135, 0, 0), c + Vector3(0.135, 0, 0), 0.045, 0.045, 8)


## Xe kéo hai bánh có càng chìa về -Z, chở thùng, hòm và bao.
static func wagon(b: GeoKit.Batch, rng: RandomNumberGenerator) -> void:
	var w := _wood()
	var d := _beam()
	var fy := 0.74
	for i in 6:
		b.box(w, Vector3(0.21, 0.04, 2.02), Transform3D(Basis(), Vector3(-0.55 + i * 0.22, fy, -0.18 + rng.randf_range(-0.01, 0.01))), 0.005)
	for z: float in [-1.05, -0.2, 0.65]:
		b.box(d, Vector3(1.36, 0.09, 0.09), Transform3D(Basis(), Vector3(0, fy - 0.07, z)), 0.01)
	for sx: float in [-1.0, 1.0]:
		b.beam(d, Vector3(sx * 0.46, fy - 0.10, 0.80), Vector3(sx * 0.40, 0.42, -3.10), 0.08, 0.10, 0.015)
		for i in 5:
			b.box(d, Vector3(0.045, 0.46, 0.06), Transform3D(Basis(Vector3.BACK, -sx * 0.10), Vector3(sx * 0.69, fy + 0.23, -1.08 + i * 0.44)), 0.006)
		for y: float in [0.16, 0.36]:
			b.box(w, Vector3(0.028, 0.13, 2.02), Transform3D(Basis(Vector3.BACK, -sx * 0.10), Vector3(sx * (0.655 + y * 0.10), fy + y, -0.18)), 0.004)
		wheel(b, Vector3(sx * 0.86, 0.60, -0.10), 0.60)
	b.cyl(d, Vector3(-0.92, 0.60, -0.10), Vector3(0.92, 0.60, -0.10), 0.05, 0.05, 8)
	b.beam(d, Vector3(0, 0.42, -2.05), Vector3(0, 0.0, -2.0), 0.06, 0.06)
	put(b, "thung", at(Vector3(-0.28, fy + 0.02, 0.38), 0.4, 0.92))
	put(b, "hom_dai", at(Vector3(0.33, fy + 0.03, 0.12), 0.05, 0.9))
	sack(b, Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.25, fy + 0.02, -0.55)), 1.0)
	sack(b, Transform3D(Basis(Vector3.UP, 1.9), Vector3(0.28, fy + 0.02, -0.78)), 0.95)
	sack(b, Transform3D(Basis(Vector3.UP, 0.9), Vector3(0.0, fy + 0.22, -0.66)), 0.9)


## Bao đay đầy nằm ngang, dài ~0,75 m, đáy ở gốc xf.
static func sack(b: GeoKit.Batch, xf: Transform3D, s: float) -> void:
	if not _src.has("_bao"):
		var g := TownProps.Geo.new()
		var n := 12
		var seg := 12
		var p := func(i: int, j: int) -> Vector3:
			var t := i / float(n)
			var a := TAU * j / seg
			var fat := pow(sin(PI * clampf(t * 0.94 + 0.03, 0.0, 1.0)), 0.42)
			var y := sin(a) * 0.125 * fat
			var lump := 1.0 + 0.06 * sin(a * 3.0 + t * 11.0) + 0.04 * sin(t * 25.0 + a)
			y = maxf(y * lump, -0.085 * fat)
			return Vector3((t - 0.5) * 0.74, y + 0.085, cos(a) * 0.20 * fat * lump)
		for i in n:
			for j in seg:
				var a: Vector3 = p.call(i, j)
				var c: Vector3 = p.call(i + 1, j)
				var d: Vector3 = p.call(i + 1, j + 1)
				var e: Vector3 = p.call(i, j + 1)
				var nrm := func(q: Vector3) -> Vector3: return Vector3(q.x * 0.35, (q.y - 0.07) * 1.9, q.z).normalized()
				g.quad(a, c, d, e, nrm.call(a), nrm.call(c), nrm.call(d), nrm.call(e), Vector2(a.x, j * 0.09) * 0.5, Vector2(c.x, j * 0.09) * 0.5, Vector2(c.x, (j + 1) * 0.09) * 0.5, Vector2(a.x, (j + 1) * 0.09) * 0.5)
		_src["_bao"] = g.arr()
	var m := GeoKit.mat("sack")
	b._add("p%d" % m.get_instance_id(), m, _src["_bao"], xf * Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), 1)


## Cột cờ có cờ bay của nước / băng giữ nơi này. Khung như model Kenney flag-high (cao 3,6 đơn vị, cờ về +X).
static func flag(nm: String, nation: String) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	var tall := 2.05 if nm == "flag-pennant" else 3.55
	if not _mesh.has(nm):
		var b := GeoKit.Batch.new()
		b.cyl(_beam(), Vector3(0, -0.15, 0), Vector3(0, tall, 0), 0.052, 0.030, 10)
		b.cyl(Settlement.m_iron(), Vector3(0, tall, 0), Vector3(0, tall + 0.045, 0), 0.046, 0.030, 8)
		for s: float in [-1.0, 1.0]:
			b.box(_beam(), Vector3(0.05, 0.42, 0.05), Transform3D(Basis(), Vector3(s * 0.075, 0.16, 0)), 0.008)
		b.box(GeoKit.mat("stone_wall"), Vector3(0.36, 0.14, 0.36), Transform3D(Basis(), Vector3(0, 0.0, 0)), 0.02)
		_mesh[nm] = b.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh[nm]
	n.add_child(mi)
	var cl := cloth_flag(nation, 1.05, 0.66)
	cl.position = Vector3(0.035, tall - 0.06, 0)
	cl.rotation.y = PI * 0.5
	n.add_child(cl)
	return n


## Tấm vải cờ rộng w cao h bay theo +Z cục bộ, góc trên sát cột ở gốc.
static func cloth_flag(nation: String, w: float, h: float) -> MeshInstance3D:
	var key := "_co%.2f" % w
	if not _mesh.has(key):
		_mesh[key] = ShipBuilder._flag_mesh(w, h, null).mesh
	var cl := MeshInstance3D.new()
	cl.mesh = _mesh[key]
	cl.material_override = ShipBuilder._flag_mat(nation)
	return cl
