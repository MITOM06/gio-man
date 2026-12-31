class_name Weapons
extends RefCounted
## Danh mục vũ khí của người (chỉ số, giá) và hình dựng bằng code.
##
## Hệ toạ độ khi dựng:
##   cận chiến — gốc ở lòng bàn tay, chuôi nằm dọc Z, lưỡi chĩa +Z, lưỡi dẹt trong mặt YZ;
##   súng      — gốc ở chỗ tay bóp cò, nòng hướng +Z, phía trên là +Y, ổ khoá đá lửa ở má phải (-X).
## Mỗi món một bề mặt, một lệnh vẽ (ArmsMesh). Chỗ đeo trên người: scripts/arms_rig.gd.

## rate: nhịp ra đòn (1 = kiếm cong). reach: tầm chém (m).
const MELEE := {
	"kiem_cong": {"name": "Kiếm cong", "desc": "Cân bằng giữa tầm, lực và nhịp chém", "price": 0, "dmg": 36.0, "reach": 2.5, "rate": 1.0},
	"dao": {"name": "Dao găm", "desc": "Đâm rất nhanh, tầm ngắn, vết nông", "price": 0, "dmg": 22.0, "reach": 1.8, "rate": 1.7},
	"riu": {"name": "Rìu đổ bộ", "desc": "Bổ chậm nhưng rất đau", "price": 600, "dmg": 64.0, "reach": 2.3, "rate": 0.72},
	"kiem_dai": {"name": "Kiếm dài", "desc": "Tầm xa nhất, đâm nhanh hơn kiếm cong", "price": 900, "dmg": 34.0, "reach": 3.1, "rate": 1.2},
	"kiem_ban": {"name": "Kiếm bản lớn", "desc": "Lưỡi to gấp đôi: chém chậm, trúng ai người đó lảo đảo", "price": 1900, "dmg": 62.0, "reach": 3.0, "rate": 0.82},
	"kiem_doi": {"name": "Song kiếm", "desc": "Hai thanh kiếm dài, chém luân phiên hai tay, nhanh và dồn dập", "price": 2600, "dmg": 33.0, "reach": 3.0, "rate": 1.5},
}
const MELEE_ORDER := ["kiem_cong", "dao", "riu", "kiem_dai", "kiem_ban", "kiem_doi"]

## AT3.6: món mới dùng chung chỗ đeo, động tác và cỡ đạn với món gốc.
const BASE := {"kiem_ban": "kiem_dai", "kiem_doi": "kiem_dai", "sung_hai_nong": "sung_ngan", "sung_ky_binh": "sung_truong"}


static func base(id: String) -> String:
	return str(BASE.get(id, id))


## Vũ khí một cặp: mỗi tay một thanh, hai vỏ đối xứng trên người.
static func pair(id: String) -> bool:
	return id == "kiem_doi"

## range: tầm đạn (m). pellets, spread (rad): súng bắn chùm. two: cầm hai tay.
const GUNS := {
	"sung_ngan": {"name": "Súng ngắn", "desc": "Một tay, nạp vừa phải", "price": 0, "dmg": 70.0, "range": 140.0, "reload": 2.6, "pellets": 1, "spread": 0.0, "two": false, "fov": 48.0},
	"sung_loe": {"name": "Súng loe", "desc": "Bắn chùm 8 viên: cực mạnh khi áp sát, vô dụng ở xa", "price": 1200, "dmg": 30.0, "range": 22.0, "reload": 4.0, "pellets": 8, "spread": 0.09, "two": true, "fov": 52.0},
	"sung_truong": {"name": "Súng trường kíp", "desc": "Hai tay, bắn xa và rất đau, nạp lâu", "price": 1800, "dmg": 150.0, "range": 230.0, "reload": 5.0, "pellets": 1, "spread": 0.0, "two": true, "fov": 36.0},
	"sung_hai_nong": {"name": "Súng hai nòng", "desc": "Một tay, bắn liền hai phát rồi mới phải nạp", "price": 1600, "dmg": 64.0, "range": 115.0, "reload": 3.8, "pellets": 1, "spread": 0.0, "two": false, "fov": 48.0},
	"sung_ky_binh": {"name": "Súng kỵ binh", "desc": "Hai tay, ngắn hơn súng trường: nạp nhanh hơn, tầm vừa", "price": 1400, "dmg": 108.0, "range": 170.0, "reload": 3.6, "pellets": 1, "spread": 0.0, "two": true, "fov": 42.0},
}
const GUN_ORDER := ["sung_ngan", "sung_hai_nong", "sung_loe", "sung_ky_binh", "sung_truong"]


static var _baked := {}        # id -> [ArrayMesh, meta]: dùng chung cho mọi người
static var _shapes := {}       # id -> ArmsMesh (mảng bên CPU, để ghép vào đồ đeo trên người)


static func _node(id: String, shape: ArmsMesh, meta: Dictionary) -> MeshInstance3D:
	if not _baked.has(id):
		_baked[id] = [shape.commit(), meta]
	var out := MeshInstance3D.new()
	out.mesh = _baked[id][0]
	# Món đồ nhỏ: bóng gần như không thấy mà tốn thêm mấy lượt vẽ cho mỗi người; xa thì khỏi vẽ.
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visibility_range_end = 80.0
	for k: String in (_baked[id][1] as Dictionary):
		out.set_meta(k, _baked[id][1][k])
	return out


static func build_melee(id: String) -> MeshInstance3D:
	return _node(id, melee_shape(id), {})


## Meta "muzzle": đầu nòng; "fore": chỗ tay trái đỡ (súng hai tay).
static func build_gun(id: String) -> MeshInstance3D:
	var g: Dictionary = GUN_POINTS[id]
	return _node(id, gun_shape(id), {"muzzle": g.muzzle, "fore": g.fore})


## Đồ cầm tay lúc nạp đạn, cạy khoá, uống...: "que_<súng>", "vien_dan", "que_cay", "que_do", "chai", "cuon_bang", "tui_tien", "to_giay", "banh".
static func build_prop(id: String) -> MeshInstance3D:
	return _node(id, prop_shape(id), {})


static func melee_shape(id: String) -> ArmsMesh:
	if not _shapes.has(id):
		_shapes[id] = _make_melee(id)
	return _shapes[id]


static func gun_shape(id: String) -> ArmsMesh:
	if not _shapes.has(id):
		_shapes[id] = _make_gun(id)
	return _shapes[id]


static func prop_shape(id: String) -> ArmsMesh:
	if not _shapes.has(id):
		_shapes[id] = _make_prop(id)
	return _shapes[id]


## Vỏ (kiếm, dao) hay đai giữ (rìu), cùng hệ toạ độ với món vũ khí lúc đang cất.
static func sheath_shape(id: String) -> ArmsMesh:
	var key := "vo_" + id
	if not _shapes.has(key):
		_shapes[key] = _make_sheath(id)
	return _shapes[key]


static func info(id: String) -> Dictionary:
	return MELEE.get(id, GUNS.get(id, {}))


## Kiếm / rìu / dao cho lính và thuỷ thủ, cho mỗi người một kiểu.
static func random_melee(seed_v: int) -> String:
	var r := absi(seed_v * 2654435761) % 100
	if r < 50:
		return "kiem_cong"
	if r < 68:
		return "riu"
	if r < 84:
		return "dao"
	return "kiem_dai"


# ---------- Số đo dùng chung cho hình, chỗ đeo và động tác ----------

## mouth: miệng vỏ (z); tip: mũi (z); bow: độ cong lưỡi (m, ở mũi); out: +1 rút ngược chiều lưỡi, -1 rút theo chiều đầu rìu.
## hold: chỗ tay nắm lúc rút (z), khác 0 thì sau khi rút tay trượt về chuôi.
const BLADE := {
	"kiem_cong": {"mouth": 0.088, "tip": 0.822, "bow": 0.052, "out": 1.0, "hold": 0.0},
	"dao": {"mouth": 0.070, "tip": 0.315, "bow": 0.0, "out": 1.0, "hold": 0.0},
	"riu": {"mouth": 0.352, "tip": -0.105, "bow": 0.0, "out": -1.0, "hold": 0.412},
	"riu_lung": {"mouth": 0.405, "tip": 0.560, "bow": 0.0, "out": 1.0, "hold": 0.0},      # đeo lưng: đầu rìu nằm trong túi da
	"kiem_dai": {"mouth": 0.108, "tip": 1.015, "bow": 0.0, "out": 1.0, "hold": 0.0},
	"kiem_ban": {"mouth": 0.112, "tip": 0.985, "bow": 0.0, "out": 1.0, "hold": 0.0},
}

## Toạ độ các chỗ tay chạm trên súng. bore: trục nòng (y); rod: [y, z đầu trong, z đầu ngoài] của que thông;
## pan: chảo thuốc; cock: đầu mỏ cò lúc đã lên; butt: đế báng.
const GUN_POINTS := {
	"sung_ngan": {"muzzle": Vector3(0, 0.078, 0.230), "fore": Vector3.ZERO, "bore": 0.078, "rod": [0.0405, 0.030, 0.222],
		"pan": Vector3(-0.026, 0.074, 0.034), "cock": Vector3(-0.025, 0.100, -0.014), "butt": Vector3(0, -0.064, -0.024)},
	"sung_loe": {"muzzle": Vector3(0, 0.085, 0.500), "fore": Vector3(0, 0.028, 0.26), "bore": 0.085, "rod": [0.0365, 0.10, 0.430],
		"pan": Vector3(-0.028, 0.080, 0.036), "cock": Vector3(-0.027, 0.100, -0.014), "butt": Vector3(0, -0.030, -0.335)},
	"sung_truong": {"muzzle": Vector3(0, 0.083, 1.020), "fore": Vector3(0, 0.028, 0.30), "bore": 0.083, "rod": [0.0410, 0.20, 0.985],
		"pan": Vector3(-0.028, 0.080, 0.036), "cock": Vector3(-0.027, 0.100, -0.014), "butt": Vector3(0, -0.030, -0.335)},
	"sung_hai_nong": {"muzzle": Vector3(0, 0.080, 0.248), "fore": Vector3.ZERO, "bore": 0.080, "rod": [0.0405, 0.030, 0.232],
		"pan": Vector3(-0.026, 0.074, 0.034), "cock": Vector3(-0.025, 0.100, -0.014), "butt": Vector3(0, -0.064, -0.024)},
	"sung_ky_binh": {"muzzle": Vector3(0, 0.083, 0.700), "fore": Vector3(0, 0.028, 0.27), "bore": 0.083, "rod": [0.0410, 0.15, 0.668],
		"pan": Vector3(-0.028, 0.080, 0.036), "cock": Vector3(-0.027, 0.100, -0.014), "butt": Vector3(0, -0.030, -0.335)},
}


## Khoá số đo theo món và chỗ đeo.
static func blade_key(id: String, slot := "hong") -> String:
	if id == "kiem_doi":
		return "kiem_dai"
	return "riu_lung" if id == "riu" and slot == "lung" else id


## Độ võng của lưỡi cong ở z.
static func bow_at(id: String, z: float) -> float:
	var b: Dictionary = BLADE[blade_key(id)]
	var k := (z - float(b.mouth)) / (float(b.tip) - float(b.mouth))
	return float(b.bow) * k * absf(k)


# ---------- Cận chiến ----------

## Tiết diện lưỡi một lưỡi cắt: sống dày phía +Y, lưỡi mỏng phía -Y.
static func _cut(edge: float, spine: float, t: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0, -edge), Vector2(t, -edge * 0.1), Vector2(t * 0.9, spine), Vector2(-t * 0.9, spine), Vector2(-t, -edge * 0.1)])


static func _diamond(w: float, t: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0, -w), Vector2(t, 0), Vector2(0, w), Vector2(-t, 0)])


## Chuôi quấn da: các vòng dây lồi nhẹ.
static func _grip(m: ArmsMesh, z0: float, z1: float, rx: float, ry: float, mat: Array, wraps := 9) -> void:
	m.use(mat)
	var pts: Array = []
	var sh: Array = []
	var k := wraps * 2
	for i in k + 1:
		var f := float(i) / k
		var belly := 1.0 + 0.13 * sin(f * PI) - (0.05 if i % 2 == 1 else 0.0)
		pts.append(Vector3(0, 0, lerpf(z0, z1, f)))
		sh.append(ArmsMesh.oval(rx * belly, ry * belly, 10))
	m.sweep(pts, sh)


## Bát che tay: vỏ mỏng hai mặt.
static func _bowl(m: ArmsMesh, z: float, r: float, depth: float, oval_y: float, shift: float) -> void:
	var xf := Transform3D(Basis.IDENTITY, Vector3(0, shift, 0))
	var outer := [[z - depth, r], [z - depth * 0.55, r * 0.93], [z - depth * 0.18, r * 0.66], [z, r * 0.28], [z + 0.001, 0.004]]
	m.lathe(outer, xf, 18, oval_y, true, false, false)
	var inner: Array = []
	for p: Array in outer:
		inner.append([float(p[0]) - 0.0022, maxf(float(p[1]) - 0.0016, 0.003)])
	m.lathe(inner, xf, 18, oval_y, true, true, false)
	m.lathe([[z - depth - 0.002, r - 0.0014], [z - depth - 0.0012, r + 0.0012], [z - depth + 0.0022, r + 0.0008]], xf, 18, oval_y, true, false, false)


static func _make_melee(id: String) -> ArmsMesh:
	var m := ArmsMesh.new()
	match id:
		"dao":
			_grip(m, -0.058, 0.048, 0.0115, 0.0145, ArmsMesh.DARK_HIDE, 8)
			m.use(ArmsMesh.BRASS)
			m.lathe([[-0.074, 0.006], [-0.070, 0.0135], [-0.062, 0.0155], [-0.056, 0.012]])
			m.sweep([Vector3(0, -0.050, 0.064), Vector3(0, -0.030, 0.058), Vector3(0, 0, 0.055), Vector3(0, 0.030, 0.058), Vector3(0, 0.050, 0.064)],
				[ArmsMesh.oval(0.0045, 0.0045, 8), ArmsMesh.oval(0.0055, 0.0055, 8), ArmsMesh.oval(0.010, 0.0085, 8), ArmsMesh.oval(0.0055, 0.0055, 8), ArmsMesh.oval(0.0045, 0.0045, 8)])
			m.use(ArmsMesh.STEEL)
			m.sweep([Vector3(0, 0, 0.060), Vector3(0, 0, 0.17), Vector3(0, 0, 0.26), Vector3(0, 0, 0.315)],
				[_diamond(0.0165, 0.0032), _diamond(0.0150, 0.0028), _diamond(0.0095, 0.0022), _diamond(0.0006, 0.0005)], false)
		"riu":
			# Cán gỗ tần bì hơi cong, đuôi loe cho khỏi tuột tay.
			m.use(ArmsMesh.ASH)
			var pts: Array = []
			var sh: Array = []
			for e: Array in [[-0.105, 0.004, 0.0165, 0.0225], [-0.085, 0.002, 0.0150, 0.0200], [-0.03, 0.0, 0.0135, 0.0175], [0.08, -0.002, 0.0130, 0.0170],
					[0.24, -0.004, 0.0130, 0.0175], [0.40, -0.002, 0.0125, 0.0180], [0.535, 0.0, 0.0110, 0.0175]]:
				pts.append(Vector3(0, e[1], e[0]))
				sh.append(ArmsMesh.oval(e[2], e[3], 12))
			m.sweep(pts, sh)
			_grip(m, -0.060, 0.050, 0.0142, 0.0185, ArmsMesh.DARK_HIDE, 8)
			# Đầu rìu: ống tra cán, má mỏng dần, lưỡi xoè cong, mỏ nhọn phía sau.
			var head := func(rows: Array) -> void:
				var rings: Array = []
				for r: Array in rows:
					rings.append(ArmsMesh.ring(Transform3D(Basis(Vector3.RIGHT, Vector3(0, 0, 1), Vector3(0, -1, 0)), Vector3(0, r[0], r[1])), ArmsMesh.slab(r[2], r[3], r[4])))
				m.loft(rings, false)
			m.use(ArmsMesh.IRON)
			head.call([[0.030, 0.495, 0.0165, 0.036, 0.006], [-0.022, 0.495, 0.0165, 0.034, 0.006], [-0.050, 0.494, 0.0085, 0.032, 0.004],
				[-0.095, 0.490, 0.0055, 0.050, 0.003], [-0.120, 0.486, 0.0040, 0.072, 0.002]])
			m.use(ArmsMesh.EDGE)
			head.call([[-0.120, 0.486, 0.0040, 0.072, 0.002], [-0.136, 0.484, 0.0022, 0.078, 0.001], [-0.146, 0.483, 0.0005, 0.070, 0.0002]])
			m.use(ArmsMesh.IRON)
			head.call([[0.105, 0.470, 0.0015, 0.0020, 0.0005], [0.070, 0.484, 0.0055, 0.0095, 0.002], [0.028, 0.495, 0.0095, 0.0190, 0.003]])
		"kiem_ban":
			# Kiếm bản lớn: chuôi dài, bát che nhỏ, hai càng ngang chúc về phía lưỡi, lưỡi rộng có rãnh.
			_grip(m, -0.078, 0.064, 0.0130, 0.0160, ArmsMesh.HIDE, 13)
			m.use(ArmsMesh.IRON)
			m.lathe([[-0.114, 0.006], [-0.108, 0.0170], [-0.094, 0.0215], [-0.082, 0.0160], [-0.076, 0.011]])
			m.sweep([Vector3(0, -0.108, 0.112), Vector3(0, -0.070, 0.090), Vector3(0, 0.0, 0.082), Vector3(0, 0.070, 0.090), Vector3(0, 0.108, 0.112)],
				[ArmsMesh.oval(0.0075, 0.0075, 8), ArmsMesh.oval(0.0060, 0.0060, 8), ArmsMesh.oval(0.0110, 0.0100, 8), ArmsMesh.oval(0.0060, 0.0060, 8), ArmsMesh.oval(0.0075, 0.0075, 8)])
			_bowl(m, 0.092, 0.040, 0.030, 1.0, 0.0)
			m.use(ArmsMesh.STEEL)
			m.sweep([Vector3(0, 0, 0.084), Vector3(0, 0, 0.14), Vector3(0, 0, 0.62), Vector3(0, 0, 0.87), Vector3(0, 0, 0.945), Vector3(0, 0, 0.985)],
				[_diamond(0.0265, 0.0050), _diamond(0.0268, 0.0044), _diamond(0.0240, 0.0036), _diamond(0.0205, 0.0028), _diamond(0.0120, 0.0020), _diamond(0.0006, 0.0005)], false)
		"kiem_dai", "kiem_doi":
			_grip(m, -0.062, 0.062, 0.0115, 0.0140, ArmsMesh.DARK_HIDE, 11)
			m.use(ArmsMesh.STEEL)
			m.lathe([[-0.092, 0.005], [-0.088, 0.0125], [-0.076, 0.0165], [-0.066, 0.0125], [-0.060, 0.009]])
			_bowl(m, 0.104, 0.056, 0.046, 1.0, 0.0)
			# Càng ngang chữ S và quai che đốt ngón.
			m.sweep([Vector3(0, -0.092, 0.070), Vector3(0, -0.060, 0.076), Vector3(0, 0.0, 0.080), Vector3(0, 0.060, 0.084), Vector3(0, 0.095, 0.094)],
				[ArmsMesh.oval(0.0050, 0.0050, 8), ArmsMesh.oval(0.0038, 0.0038, 8), ArmsMesh.oval(0.0048, 0.0048, 8), ArmsMesh.oval(0.0038, 0.0038, 8), ArmsMesh.oval(0.0052, 0.0052, 8)])
			m.sweep([Vector3(0, -0.054, 0.066), Vector3(0, -0.063, 0.030), Vector3(0, -0.058, -0.025), Vector3(0, -0.036, -0.062), Vector3(0, -0.010, -0.077)],
				[ArmsMesh.oval(0.0034, 0.0026, 8)])
			m.use(ArmsMesh.STEEL)
			m.sweep([Vector3(0, 0, 0.084), Vector3(0, 0, 0.13), Vector3(0, 0, 0.60), Vector3(0, 0, 0.955), Vector3(0, 0, 1.015)],
				[_diamond(0.0130, 0.0048), _diamond(0.0128, 0.0042), _diamond(0.0105, 0.0032), _diamond(0.0070, 0.0022), _diamond(0.0005, 0.0005)], false)
		_:
			# Kiếm cong thuỷ thủ: bát sắt sơn xỉn, quai che tay, lưỡi vênh, mũi vát.
			_grip(m, -0.060, 0.062, 0.0125, 0.0160, ArmsMesh.DARK_HIDE, 10)
			m.use(ArmsMesh.BRASS)
			m.lathe([[-0.086, 0.005], [-0.082, 0.0140], [-0.070, 0.0180], [-0.060, 0.0135]])
			_bowl(m, 0.084, 0.060, 0.034, 0.86, -0.012)
			m.sweep([Vector3(0, -0.058, 0.052), Vector3(0, -0.068, 0.022), Vector3(0, -0.062, -0.030), Vector3(0, -0.040, -0.064), Vector3(0, -0.010, -0.078)],
				[ArmsMesh.oval(0.0095, 0.0022, 10), ArmsMesh.oval(0.0080, 0.0022, 10), ArmsMesh.oval(0.0065, 0.0022, 10)])
			m.use(ArmsMesh.STEEL)
			var bp: Array = []
			var bs: Array = []
			for e2: Array in [[0.076, 0.0175, 0.0165, 0.0040], [0.20, 0.0175, 0.0165, 0.0036], [0.36, 0.0180, 0.0160, 0.0032], [0.52, 0.0190, 0.0155, 0.0028],
					[0.66, 0.0195, 0.0150, 0.0024], [0.745, 0.0165, 0.0140, 0.0020], [0.795, 0.0080, 0.0125, 0.0014], [0.822, -0.0085, 0.0100, 0.0005]]:
				bp.append(Vector3(0, bow_at("kiem_cong", e2[0]), e2[0]))
				bs.append(_cut(e2[1], e2[2], e2[3]))
			m.sweep(bp, bs, false)
	return m


# ---------- Vỏ ----------

static func _make_sheath(id: String) -> ArmsMesh:
	var m := ArmsMesh.new()
	match id:
		"riu_lung":
			# Túi da bọc đầu rìu, miệng hở phía cán.
			m.use(ArmsMesh.HIDE)
			m.sweep([Vector3(0, -0.022, 0.418), Vector3(0, -0.022, 0.430), Vector3(0, -0.022, 0.545), Vector3(0, -0.022, 0.566)],
				[ArmsMesh.slab(0.0215, 0.128, 0.016), ArmsMesh.slab(0.0225, 0.132, 0.016), ArmsMesh.slab(0.0220, 0.134, 0.016), ArmsMesh.slab(0.0150, 0.120, 0.010)], false)
			m.use(ArmsMesh.DARK_HIDE)
			m.sweep([Vector3(0, -0.022, 0.424), Vector3(0, -0.022, 0.442)], [ArmsMesh.slab(0.0242, 0.1335, 0.016)], false)
			m.use([Color(0.03, 0.025, 0.02), 0.95, 0.0, ArmsMesh.LEATHER])
			m.sweep([Vector3(0, -0.022, 0.4170), Vector3(0, -0.022, 0.4185)], [ArmsMesh.slab(0.0185, 0.120, 0.012)], false)
		"riu":
			# Dải da móc từ thắt lưng xuống, hai vòng da bản to luồn cán, đinh đồng.
			m.use(ArmsMesh.HIDE)
			m.sweep([Vector3(0.0205, -0.003, 0.385), Vector3(0.0212, -0.003, 0.330), Vector3(0.0212, -0.003, 0.235), Vector3(0.0200, -0.003, 0.170)],
				[ArmsMesh.slab(0.0022, 0.0170, 0.0008), ArmsMesh.slab(0.0022, 0.0185, 0.0008), ArmsMesh.slab(0.0022, 0.0185, 0.0008), ArmsMesh.slab(0.0022, 0.0130, 0.0008)], false)
			for z: float in [0.330, 0.205]:
				var r0 := ArmsMesh.oval(0.0195, 0.0250, 14)
				var r1 := ArmsMesh.oval(0.0160, 0.0215, 14)
				m.sweep([Vector3(0, -0.003, z - 0.022), Vector3(0, -0.003, z + 0.022)], [r0], true, Vector3.RIGHT, false, false)
				m.sweep([Vector3(0, -0.003, z - 0.022), Vector3(0, -0.003, z + 0.022)], [r1], true, Vector3.RIGHT, false, false, true)
				for s: float in [-1.0, 1.0]:
					m.sweep([Vector3(0, -0.003, z + 0.022 * s), Vector3(0, -0.003, z + 0.0225 * s)], [r0], true, Vector3.RIGHT, true, true)
		_:
			var b: Dictionary = BLADE[id]
			var wide: Array = {"kiem_cong": [0.0265, 0.0250, 0.0090], "dao": [0.0215, 0.0130, 0.0080], "kiem_dai": [0.0185, 0.0120, 0.0085], "kiem_ban": [0.0325, 0.0230, 0.0095]}[id]
			var z0 := float(b.mouth) - 0.002
			var z1 := float(b.tip) + 0.016
			var ps: Array = []
			var ss: Array = []
			for i in 9:
				var f := i / 8.0
				var z := lerpf(z0, z1, f)
				var w := lerpf(wide[0], wide[1], f) * (1.0 if i < 8 else 0.55)
				ps.append(Vector3(0, bow_at(id, z) if id == "kiem_cong" else 0.0, z))
				ss.append(ArmsMesh.oval(float(wide[2]) * (1.0 - 0.25 * f), w, 12))
			m.use(ArmsMesh.DARK_HIDE if id != "dao" else ArmsMesh.HIDE)
			m.sweep(ps, ss)
			# Khâu miệng, khâu giữa, bịt mũi bằng đồng.
			m.use(ArmsMesh.BRASS)
			var ln := z1 - z0
			var bands := [[0.0, 0.055 / ln * 1.0], [0.36, 0.36 + 0.018 / ln], [1.0 - 0.075 / ln, 1.004]] if id != "dao" else [[0.0, 0.025 / ln], [1.0 - 0.035 / ln, 1.01]]
			for bd: Array in bands:
				var q: Array = []
				var qs: Array = []
				for i2 in 4:
					var f2 := lerpf(bd[0], bd[1], i2 / 3.0)
					var zz := lerpf(z0, z1, f2)
					var ww := lerpf(wide[0], wide[1], clampf(f2, 0.0, 1.0)) + 0.0014
					if f2 > 0.99:
						ww *= 0.62
					q.append(Vector3(0, bow_at(id, zz) if id == "kiem_cong" else 0.0, zz))
					qs.append(ArmsMesh.oval(float(wide[2]) * (1.0 - 0.25 * f2) + 0.0013, ww, 12))
				m.sweep(q, qs)
			# Lòng vỏ tối ở miệng (thấy khi kiếm đã rút).
			m.use([Color(0.02, 0.018, 0.015), 0.95, 0.0, ArmsMesh.LEATHER])
			m.sweep([Vector3(0, 0, z0 - 0.0006), Vector3(0, 0, z0 + 0.002)], [ArmsMesh.oval(float(wide[2]) * 0.62, float(wide[0]) * 0.80, 12)])
	return m


# ---------- Súng ----------

static func _make_gun(id: String) -> ArmsMesh:
	var m := ArmsMesh.new()
	var g: Dictionary = GUN_POINTS[id]
	var bore: float = g.bore
	var mz: float = (g.muzzle as Vector3).z
	var small := base(id) == "sung_ngan"
	if small:
		# Báng cong ôm lòng bàn tay, bịt đồng; ốp gỗ ôm nòng.
		m.use(ArmsMesh.WALNUT)
		m.sweep([Vector3(0, 0.060, 0.030), Vector3(0, 0.030, 0.006), Vector3(0, 0.004, -0.004), Vector3(0, -0.026, -0.012), Vector3(0, -0.056, -0.021)],
			[ArmsMesh.oval(0.0150, 0.022, 12), ArmsMesh.oval(0.0145, 0.0195, 12), ArmsMesh.oval(0.0140, 0.0175, 12), ArmsMesh.oval(0.0145, 0.0175, 12), ArmsMesh.oval(0.0170, 0.0205, 12)])
		m.sweep([Vector3(0, 0.060, -0.050), Vector3(0, 0.058, -0.034), Vector3(0, 0.055, -0.008), Vector3(0, 0.055, 0.085), Vector3(0, 0.060, 0.185), Vector3(0, 0.062, 0.196)],
			[ArmsMesh.oval(0.006, 0.006, 12), ArmsMesh.oval(0.0140, 0.0150, 12), ArmsMesh.oval(0.0170, 0.0200, 12), ArmsMesh.oval(0.0165, 0.0185, 12), ArmsMesh.oval(0.0140, 0.0145, 12), ArmsMesh.oval(0.0115, 0.0110, 12)])
		m.use(ArmsMesh.BRASS)
		m.sweep([Vector3(0, -0.050, -0.019), Vector3(0, -0.062, -0.0225), Vector3(0, -0.072, -0.0255), Vector3(0, -0.077, -0.027)],
			[ArmsMesh.oval(0.0178, 0.0212, 12), ArmsMesh.oval(0.0190, 0.0225, 12), ArmsMesh.oval(0.0145, 0.0170, 12), ArmsMesh.oval(0.004, 0.005, 12)])
		m.use(ArmsMesh.IRON)
		for bx: float in ([-0.0108, 0.0108] if id == "sung_hai_nong" else [0.0]):      # súng hai nòng: hai nòng nằm cạnh nhau
			m.lathe([[-0.030, 0.0100], [-0.026, 0.0135], [0.070, 0.0125], [0.074, 0.0112], [mz - 0.014, 0.0100], [mz - 0.011, 0.0112], [mz, 0.0112]], Transform3D(Basis.IDENTITY, Vector3(bx, bore, 0)), 12, 1.0, false)
	else:
		var loe := id == "sung_loe"
		var short := id == "sung_ky_binh"
		var end := 0.31 if loe else (0.55 if short else 0.86)
		m.use(ArmsMesh.WALNUT)
		m.sweep([Vector3(0, -0.028, -0.322), Vector3(0, -0.020, -0.245), Vector3(0, -0.004, -0.165), Vector3(0, 0.012, -0.095), Vector3(0, 0.026, -0.045), Vector3(0, 0.046, 0.0),
				Vector3(0, 0.054, 0.05), Vector3(0, 0.055, 0.16), Vector3(0, 0.058, end - 0.05), Vector3(0, 0.060, end)],
			[ArmsMesh.oval(0.0215, 0.0590, 14), ArmsMesh.oval(0.0215, 0.0510, 14), ArmsMesh.oval(0.0200, 0.0370, 14), ArmsMesh.oval(0.0165, 0.0235, 14), ArmsMesh.oval(0.0165, 0.0215, 14), ArmsMesh.oval(0.0195, 0.0270, 14),
				ArmsMesh.oval(0.0200, 0.0250, 14), ArmsMesh.oval(0.0180, 0.0230, 14), ArmsMesh.oval(0.0150, 0.0175, 14), ArmsMesh.oval(0.0130, 0.0140, 14)])
		m.use(ArmsMesh.BRASS)
		m.sweep([Vector3(0, -0.0285, -0.336), Vector3(0, -0.0282, -0.330), Vector3(0, -0.0270, -0.314)],
			[ArmsMesh.oval(0.0195, 0.0570, 14), ArmsMesh.oval(0.0228, 0.0602, 14), ArmsMesh.oval(0.0226, 0.0600, 14)])
		var at := Transform3D(Basis.IDENTITY, Vector3(0, bore, 0))
		if loe:
			m.lathe([[-0.031, 0.0010], [-0.030, 0.0150], [-0.025, 0.0205], [0.110, 0.0185], [0.116, 0.0170], [0.300, 0.0180], [0.380, 0.0235], [0.450, 0.0370], [0.486, 0.0490], [0.494, 0.0520], [mz, 0.0515], [mz + 0.0006, 0.0478]], at, 16, 1.0, true, false, false)
			m.use([Color(0.05, 0.045, 0.04), 0.9, 0.2, ArmsMesh.METAL])
			m.lathe([[mz + 0.0006, 0.0480], [0.470, 0.0420], [0.400, 0.0220], [0.330, 0.0140]], at, 16, 1.0, true, true, false)
			m.sweep([Vector3(0, bore, 0.329), Vector3(0, bore, 0.331)], [ArmsMesh.oval(0.0141, 0.0141, 16)])
		else:
			m.use(ArmsMesh.IRON)
			m.lathe([[-0.030, 0.0130], [-0.025, 0.0165], [0.130, 0.0150], [0.136, 0.0138], [mz * 0.68, 0.0120 if short else 0.0116], [mz - 0.012, 0.0112 if short else 0.0106], [mz - 0.010, 0.0124 if short else 0.0114], [mz, 0.0124 if short else 0.0114]], at, 12, 1.0, false)
			m.box(Vector3(0.0035, 0.008, 0.012), Vector3(0, bore + 0.0145, mz - 0.035), Vector3.ZERO, 0.001)     # đầu ruồi
			m.use(ArmsMesh.BRASS)
			for z: float in ([0.26, 0.50] if short else [0.34, 0.58, 0.82]):
				m.sweep([Vector3(0, 0.067, z - 0.009), Vector3(0, 0.067, z + 0.009)], [ArmsMesh.oval(0.0185 - z * 0.004, 0.0300 - z * 0.005, 14)])
	if id != "sung_loe":
		m.use([Color(0.02, 0.02, 0.02), 0.95, 0.0, ArmsMesh.METAL])
		for hx: float in ([-0.0108, 0.0108] if id == "sung_hai_nong" else [0.0]):
			m.sweep([Vector3(hx, bore, mz - 0.002), Vector3(hx, bore, mz + 0.0006)], [ArmsMesh.oval(0.0072, 0.0072, 12)])
	# Ổ khoá đá lửa ở má phải: bệ, chảo thuốc, nắp chảo, mỏ cò kẹp đá.
	var k := (0.0215 if id == "sung_hai_nong" else 0.0165) if small else 0.0190
	m.use(ArmsMesh.IRON)
	m.box(Vector3(0.0055, 0.026, 0.092), Vector3(-k - 0.0012, 0.056, 0.008), Vector3(-0.05, 0, 0), 0.0018)
	m.box(Vector3(0.0105, 0.0060, 0.020), Vector3(-k - 0.0075, 0.0705, 0.035), Vector3.ZERO, 0.0018)
	m.box(Vector3(0.0120, 0.0240, 0.0042), Vector3(-k - 0.0075, 0.0870, 0.0455), Vector3(0.24, 0, 0), 0.0012)
	m.lathe([[0.0, 0.0050], [0.0040, 0.0050], [0.0052, 0.0030]], Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3.LEFT), Vector3(-k - 0.0110, 0.058, 0.0)), 10)
	m.use(ArmsMesh.IRON, ArmsMesh.COCK)
	var cx := -k - 0.0085
	m.sweep([Vector3(cx, 0.0540, -0.002), Vector3(cx, 0.0660, -0.004), Vector3(cx, 0.0780, -0.001), Vector3(cx, 0.0890, 0.007), Vector3(cx, 0.0925, 0.017)],
		[ArmsMesh.slab(0.0030, 0.0062, 0.0015), ArmsMesh.slab(0.0028, 0.0050, 0.0015), ArmsMesh.slab(0.0028, 0.0042, 0.0015), ArmsMesh.slab(0.0040, 0.0042, 0.0015), ArmsMesh.slab(0.0052, 0.0046, 0.0015)], false)
	m.sweep([Vector3(cx, 0.0880, 0.010), Vector3(cx, 0.0980, 0.006), Vector3(cx, 0.1060, 0.0005)], [ArmsMesh.oval(0.0020, 0.0024, 8)])
	m.use([Color(0.30, 0.27, 0.24), 0.45, 0.0, ArmsMesh.METAL], ArmsMesh.COCK)
	m.box(Vector3(0.0080, 0.0040, 0.0120), Vector3(cx, 0.0925, 0.0245), Vector3.ZERO, 0.0008)
	# Vòng cò, cò.
	m.use(ArmsMesh.BRASS)
	var dy := 0.0 if small else -0.004
	m.sweep([Vector3(0, 0.038 + dy, 0.092), Vector3(0, 0.016 + dy, 0.080), Vector3(0, 0.004 + dy, 0.058), Vector3(0, 0.005 + dy, 0.034), Vector3(0, 0.016 + dy, 0.018)], [ArmsMesh.slab(0.0052, 0.0016, 0.0008)], false)
	m.use(ArmsMesh.IRON)
	m.sweep([Vector3(0, 0.038 + dy, 0.044), Vector3(0, 0.024 + dy, 0.045), Vector3(0, 0.013 + dy, 0.050)], [ArmsMesh.slab(0.0026, 0.0024, 0.0008)], false)
	# Que thông nòng luồn dưới ốp gỗ (shader giấu đi khi đang cầm trên tay).
	var rod: Array = g.rod
	m.use(ArmsMesh.ASH if id != "sung_truong" else ArmsMesh.IRON, ArmsMesh.ROD)
	_rod(m, Vector3(0, rod[0], rod[1]), Vector3(0, rod[0], rod[2]))
	m.use(ArmsMesh.BRASS)
	for f: float in ([0.45, 0.80] if small else ([0.35, 0.75] if id == "sung_loe" else [0.30, 0.60, 0.85])):
		var zz := lerpf(rod[1], rod[2], f)
		m.sweep([Vector3(0, float(rod[0]) + 0.002, zz - 0.007), Vector3(0, float(rod[0]) + 0.002, zz + 0.007)], [ArmsMesh.oval(0.0062, 0.0075, 10)])
	return m


static func _rod(m: ArmsMesh, a: Vector3, b: Vector3) -> void:
	var d := (b - a).normalized()
	m.sweep([a, a + d * 0.004, b - d * 0.022, b - d * 0.012, b], [ArmsMesh.oval(0.0030, 0.0030, 8), ArmsMesh.oval(0.0034, 0.0034, 8), ArmsMesh.oval(0.0036, 0.0036, 8), ArmsMesh.oval(0.0058, 0.0058, 8), ArmsMesh.oval(0.0058, 0.0058, 8)])


# ---------- Đồ cầm tay trong động tác (gốc = chỗ tay cầm, +Z = hướng đầu món đồ) ----------

static func _make_prop(id: String) -> ArmsMesh:
	var m := ArmsMesh.new()
	if id.begins_with("que_sung"):
		# Que thông rút ra khỏi súng: gốc ở đầu loe (chỗ tay cầm), thân chạy về -Z.
		var g: Dictionary = GUN_POINTS[id.substr(4)]
		m.use(ArmsMesh.ASH if id != "que_sung_truong" else ArmsMesh.IRON)
		_rod(m, Vector3(0, 0, -(float(g.rod[2]) - float(g.rod[1]))), Vector3.ZERO)
		return m
	match id:
		"vien_dan":
			# Vỏ đạn giấy xoắn hai đầu.
			m.use(ArmsMesh.PAPER)
			m.lathe([[-0.030, 0.0035], [-0.024, 0.0050], [-0.020, 0.0078], [0.018, 0.0082], [0.024, 0.0070], [0.031, 0.0022]], Transform3D.IDENTITY, 10)
		"que_cay":
			# Que cạy: thép mảnh, đầu bẻ móc, cán quấn dây.
			m.use(ArmsMesh.STEEL)
			m.sweep([Vector3(0, 0, -0.030), Vector3(0, 0, 0.070), Vector3(0, 0, 0.104), Vector3(0, 0.0065, 0.112)], [ArmsMesh.oval(0.0016, 0.0016, 6)])
			m.use(ArmsMesh.DARK_HIDE)
			m.sweep([Vector3(0, 0, -0.045), Vector3(0, 0, 0.022)], [ArmsMesh.oval(0.0042, 0.0042, 8)])
		"que_do":
			# Thanh vặn chữ L.
			m.use(ArmsMesh.IRON)
			m.sweep([Vector3(0, 0, -0.055), Vector3(0, 0, 0.060), Vector3(0, 0, 0.082), Vector3(0, 0.018, 0.088)], [ArmsMesh.oval(0.0030, 0.0014, 6)])
		"chai":
			# Lọ thuốc / chai rượu nhỏ, miệng ở +Z.
			m.use([Color(0.12, 0.17, 0.09), 0.16, 0.0, ArmsMesh.METAL])
			m.lathe([[-0.085, 0.026], [-0.080, 0.032], [0.030, 0.033], [0.052, 0.026], [0.066, 0.0135], [0.108, 0.0115], [0.111, 0.0140], [0.120, 0.0138]], Transform3D.IDENTITY, 14)
		"cuon_bang":
			m.use([Color(0.72, 0.68, 0.58), 0.95, 0.0, ArmsMesh.LEATHER])
			m.lathe([[-0.034, 0.018], [-0.032, 0.026], [0.032, 0.026], [0.034, 0.018]], Transform3D.IDENTITY, 12)
			m.sweep([Vector3(0.0, -0.024, 0), Vector3(0.0, -0.075, 0.004), Vector3(0.002, -0.125, 0.0)], [ArmsMesh.slab(0.030, 0.0012, 0.0005)], false, Vector3(0, 0, 1))
		"tui_tien":
			m.use(ArmsMesh.HIDE)
			m.lathe([[-0.062, 0.006], [-0.056, 0.026], [-0.034, 0.038], [-0.008, 0.033], [0.012, 0.014], [0.018, 0.0125], [0.034, 0.022]], Transform3D.IDENTITY, 12)
			m.use([Color(0.55, 0.45, 0.25), 0.9, 0.0, ArmsMesh.LEATHER])
			m.lathe([[0.012, 0.0155], [0.019, 0.0155]], Transform3D.IDENTITY, 12)
		"to_giay":
			m.use(ArmsMesh.PAPER)
			var pts: Array = []
			for i in 7:
				var f := i / 6.0 - 0.5
				pts.append(Vector3(f * 0.21, 0.010 * cos(f * 7.0), 0))
			m.sweep(pts, [ArmsMesh.slab(0.0007, 0.145, 0.0003)], true, Vector3(0, 1, 0))
		"banh":
			m.use([Color(0.48, 0.30, 0.15), 0.9, 0.0, ArmsMesh.LEATHER])
			m.lathe([[-0.062, 0.010], [-0.052, 0.026], [-0.015, 0.036], [0.030, 0.034], [0.055, 0.022], [0.062, 0.008]], Transform3D.IDENTITY, 12, 0.8)
		"thit":
			# Đùi thịt nướng cầm đầu xương: xương ở -Z, thịt ở +Z.
			m.use([Color(0.80, 0.74, 0.62), 0.7, 0.0, ArmsMesh.LEATHER])
			m.lathe([[-0.075, 0.006], [-0.070, 0.012], [-0.058, 0.011], [-0.050, 0.007], [0.030, 0.0065]], Transform3D.IDENTITY, 10)
			m.use([Color(0.30, 0.155, 0.075), 0.62, 0.0, ArmsMesh.LEATHER])
			m.lathe([[0.012, 0.009], [0.030, 0.019], [0.058, 0.032], [0.088, 0.036], [0.112, 0.029], [0.128, 0.013]], Transform3D.IDENTITY, 12, 0.86)
		"ong_nhom":
			# Ống nhòm đồng kéo ba khúc: mắt nhìn ở z = 0, vật kính ở +Z, thân giữa bọc da.
			m.use(ArmsMesh.BRASS)
			m.lathe([[0.000, 0.0125], [0.006, 0.0150], [0.014, 0.0120], [0.130, 0.0120], [0.132, 0.0150], [0.142, 0.0150], [0.144, 0.0145], [0.265, 0.0145], [0.267, 0.0185], [0.279, 0.0185]], Transform3D.IDENTITY, 14)
			m.use(ArmsMesh.DARK_HIDE)
			m.lathe([[0.279, 0.0180], [0.400, 0.0190]], Transform3D.IDENTITY, 14)
			m.use(ArmsMesh.BRASS)
			m.lathe([[0.400, 0.0205], [0.414, 0.0215], [0.440, 0.0215], [0.440, 0.0170]], Transform3D.IDENTITY, 14)
		"ong_thoi":
			# Ống thổi tiêu: trúc hun khói, quấn dây hai chỗ. Miệng ống ở z = 0.
			m.use([Color(0.33, 0.24, 0.13), 0.55, 0.0, ArmsMesh.LEATHER])
			m.lathe([[0.000, 0.0110], [0.004, 0.0135], [0.012, 0.0105], [0.300, 0.0102], [0.303, 0.0112], [0.306, 0.0102], [0.620, 0.0100], [0.623, 0.0110], [0.626, 0.0100], [0.840, 0.0098]], Transform3D.IDENTITY, 10)
			m.use(ArmsMesh.HIDE)
			m.lathe([[0.150, 0.0118], [0.235, 0.0118]], Transform3D.IDENTITY, 10)
		"qua_khoi":
			# Đạn khói: bầu sành quấn dây, ngòi ngắn.
			m.use([Color(0.24, 0.19, 0.15), 0.9, 0.0, ArmsMesh.LEATHER])
			m.lathe([[-0.040, 0.010], [-0.032, 0.029], [-0.010, 0.040], [0.014, 0.039], [0.032, 0.025], [0.040, 0.013]], Transform3D.IDENTITY, 12)
			m.use(ArmsMesh.ASH)
			m.lathe([[-0.004, 0.0415], [0.004, 0.0415]], Transform3D.IDENTITY, 12)
			m.sweep([Vector3(0, 0, 0.038), Vector3(0.004, 0.002, 0.058), Vector3(0.012, 0.004, 0.068)], [ArmsMesh.oval(0.003, 0.003, 6)])
		"da_lua":
			# Bùi nhùi / que mồi: sợi thừng ngắn, đầu cháy đỏ.
			m.use(ArmsMesh.ASH)
			m.sweep([Vector3(0, 0, -0.06), Vector3(0, 0, 0.13)], [ArmsMesh.oval(0.005, 0.005, 8), ArmsMesh.oval(0.0035, 0.0035, 8)])
			m.use([Color(1.0, 0.42, 0.12), 0.9, 0.0, ArmsMesh.LEATHER])
			m.lathe([[0.128, 0.0036], [0.136, 0.0052], [0.146, 0.0020]], Transform3D.IDENTITY, 8)
	return m
