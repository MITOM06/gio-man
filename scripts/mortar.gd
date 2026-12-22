class_name Mortar
extends Node3D
## Pháo cối đi biển thế kỷ 18 (nâng cấp "coi"): nòng ngắn miệng rộng trên bệ gỗ dày đai sắt, đặt trên mâm xoay,
## phía sau có giá đạn nổ và thùng thuốc. Gắn vào visual tàu người chơi lúc dựng tàu (không nằm trong khuôn dựng
## dùng chung vì tuỳ cấp nâng cấp của từng chiếc). Bắn: mâm xoay về mục tiêu, nòng giật lùi rồi trượt về.

const ELEV := 0.96              # rad (~55°): cùng góc đạn bay trong Ship.fire_mortar
const TRUNNION := Vector3(0.0, 0.66, 0.0)
const MUZZLE := Vector3(0.0, 0.0, -0.86)
const RECOIL := 0.22            # nòng giật lùi (m)
const RECOIL_TIME := 1.2
# Một vòng cản tròn ôm cả bệ lẫn giá đạn (chưa nhân cỡ). Hai vòng chồng nhau tạo hõm lõm làm người trượt vào kẹt.
const R_BLOCK := 0.98
const BLOCK_Z := 0.36
const AMMO_Z := 1.15            # giá đạn nằm sau bệ chừng này

var _turn: Node3D
var _barrel: Node3D
var _recoil_t := 0.0


## Đặt cối lên boong tàu theo cấp nâng cấp: cấp 1 một khẩu, cấp 2 một khẩu to hơn, cấp 3 hai khẩu.
## Thêm vật cản để người đi vòng; gọi trước khi xếp trạm cho thuỷ thủ.
static func mount_all(ship: Ship, level: int) -> Array:
	var out: Array = []
	if level < 1:
		return out
	var p: Dictionary = ship.prof
	# Trạm pháo / buồm / lái tính lúc chưa có cối: cối không được đè lên.
	var posts: Array = []
	for st: Dictionary in Crew.stations(ship):
		if int(st.level) != 0 or str(st.kind) in ["reserve", "top"]:
			continue
		posts.append(st.pos)
		if st.has("pos_r"):
			posts.append(st.pos_r)
	# Súng quay trên lan can (đã gắn trước đó): chừa chỗ cho người đứng bắn.
	for c: Node in ship.visual.get_children():
		if c is Swivel:
			posts.append((c as Swivel).position)
	# Cấp cao to hơn; tàu lớn đặt khẩu to hơn cho cân với boong.
	var want := (1.0 if level == 1 else (1.18 if level == 2 else 1.05)) * clampf(float(p.L) / 44.0, 1.0, 1.2)
	for i in (2 if level >= 3 else 1):
		var spot := _find_spot(p, ship.obstacles, posts, want)
		if spot.is_empty():
			break
		var sc: float = spot.sc
		var at: Vector3 = spot.at
		var m := Mortar.new()
		m.position = at
		m.scale = Vector3.ONE * sc
		ship.visual.add_child(m)
		ship.obstacles.append({"x": at.x, "z": at.z + BLOCK_Z * sc, "r": R_BLOCK * sc})
		out.append(m)
	return out


## Chỗ trống trên boong cho một khẩu: gần giữa tàu, phía trước cột buồm chính (như tàu ném bom thời đó).
## Luôn lệch đường giữa ít nhất 0,5 m: người đi dọc tàu đâm đúng tâm vật cản tròn thì không trượt vòng được.
## Chật quá thì thu nhỏ khẩu cối. {} nếu không còn chỗ.
## Khe tới vật bên cạnh không bao giờ dưới 0,75 m: người cần 0,6 m, hẹp hơn là thành hốc làm thuỷ thủ kẹt.
static func _find_spot(p: Dictionary, obstacles: Array, posts: Array, want: float) -> Dictionary:
	for pass_v: Array in [[1.0, 0.9], [0.85, 0.9], [1.0, 0.75], [0.85, 0.75], [0.72, 0.75], [0.6, 0.75]]:
		var sc: float = want * float(pass_v[0])
		var gap: float = pass_v[1]
		var best := {}
		var best_score := 1e9
		var t := 0.10
		while t < float(p.qs) - 0.02:
			var z := ShipLayout.z_of(p, t)
			for k in range(-12, 13):
				var x := k * 0.25
				var score := absf(absf(x) - 0.75) * 2.0 + absf(t - 0.3) * 6.0
				if absf(x) < 0.5 or score >= best_score:
					continue
				if _clear(p, obstacles, posts, x, z + BLOCK_Z * sc, R_BLOCK * sc, gap):
					best_score = score
					best = {"at": Vector3(x, ShipLayout.floor_y(p, x, z), z), "sc": sc}
			t += 0.01
		if not best.is_empty():
			return best
	return {}


## Vòng tròn (x, z, r) có đặt đồ được không: trên sàn phẳng, chừa lối sát mạn, xa miệng hầm, vật cản, trạm, cửa.
static func _clear(p: Dictionary, obstacles: Array, posts: Array, x: float, z: float, r: float, gap: float) -> bool:
	var t := ShipLayout.t_of(p, z)
	var rng := ShipLayout.deck_range(p)
	if t < rng.x + 0.02 or t > rng.y or absf(x) + r + minf(gap, 0.45) > ShipLayout.deck_half_width(p, z):
		return false
	# Sàn phẳng (không đè bậc lên lầu lái / boong mũi).
	var y := ShipLayout.floor_y(p, x, z)
	for i in 8:
		var a := TAU * i / 8.0
		if absf(ShipLayout.floor_y(p, x + cos(a) * (r + 0.2), z + sin(a) * (r + 0.2)) - y) > 0.08:
			return false
	# Không đặt ngang hàng miệng hầm: thuỷ thủ đi vòng hầm băng ngang boong ở hai đầu hầm (Crew._detour),
	# cối đè lên đường đó thì điểm đi vòng rơi vào trong vật cản và người bị kẹt.
	var s: Dictionary = ShipLayout.stairs(p)[0]
	if z + r + 0.35 > minf(s.z_top, s.z_bot) - 0.55 and z - r - 0.35 < maxf(s.z_top, s.z_bot) + 0.55:
		return false
	# Cửa khoang thuyền trưởng ở vách lầu lái.
	if absf(x) - r < 1.0 and z + r > ShipLayout.z_of(p, float(p.qs)) - 1.6:
		return false
	# Chỗ lên xuống tàu ở hai mạn.
	for side: float in [1.0, -1.0]:
		var g := ShipLayout.gangway(p, side)
		if Vector2(x - g.x, z - g.z).length() < r + 0.9:
			return false
	for o: Dictionary in obstacles:
		if Vector2(x - float(o.get("x", 0.0)), z - float(o.z)).length() < r + float(o.r) + gap:
			return false
	for q: Vector3 in posts:
		if Vector2(x - q.x, z - q.z).length() < r + minf(gap, 0.45) + 0.1:
			return false
	return true


func _ready() -> void:
	var wood := Color(0.34, 0.22, 0.12)
	var oak := Color(0.45, 0.31, 0.17)
	var iron := Color(0.09, 0.09, 0.10)
	var bronze := Color(0.20, 0.19, 0.17)

	# Phần đứng yên: mâm xoay đai sắt, hai thanh kê, giá đạn nổ, thùng thuốc, nùi và thanh đốt ngòi.
	var st := ShipBuilder.Geo.new()
	for sz: float in [-0.42, 0.42]:
		st.box(Vector3(0, 0.05, sz), Vector3(1.24, 0.10, 0.18), wood.darkened(0.25))
	st.cyl(Vector3(0, 0.08, 0), Vector3(0, 0.17, 0), 0.66, 0.66, wood, 20, true)
	st.ring(Vector3(0, 0.17, 0), Vector3.RIGHT, Vector3.BACK, 0.64, 0.028, iron, 24)
	var z := AMMO_Z
	st.box(Vector3(-0.14, 0.035, z), Vector3(0.52, 0.07, 0.52), oak.darkened(0.2))
	for dx: float in [-0.40, 0.12]:
		st.box(Vector3(dx, 0.10, z), Vector3(0.05, 0.08, 0.56), oak)
	for dz: float in [-0.27, 0.27]:
		st.box(Vector3(-0.14, 0.10, z + dz), Vector3(0.57, 0.08, 0.05), oak)
	for c: Vector3 in [Vector3(-0.26, 0.19, -0.12), Vector3(-0.02, 0.19, -0.12), Vector3(-0.26, 0.19, 0.12), Vector3(-0.02, 0.19, 0.12), Vector3(-0.14, 0.37, 0.0)]:
		_shell(st, c + Vector3(0, 0, z), 0.12, iron)
	ShipBuilder._barrel(st, Vector3(0.32, 0.0, z), 0.6)
	st.cyl(Vector3(0.16, 0.02, z - 0.34), Vector3(0.52, 0.56, z - 0.1), 0.018, 0.018, oak.lightened(0.1), 5)
	st.cyl(Vector3(0.50, 0.53, z - 0.115), Vector3(0.54, 0.59, z - 0.085), 0.035, 0.03, Color(0.62, 0.52, 0.34), 6, true)
	add_child(st.node("Base", ShipBuilder._detail_mat()))

	# Phần xoay theo hướng bắn: bệ hai má gỗ, đà ngang, đai và bu-lông sắt, nêm kê nòng.
	_turn = Node3D.new()
	add_child(_turn)
	var bed := ShipBuilder.Geo.new()
	for sx: float in [-1.0, 1.0]:
		bed.box(Vector3(0.37 * sx, 0.31, 0.0), Vector3(0.19, 0.27, 1.20), oak)
		bed.box(Vector3(0.37 * sx, 0.52, 0.04), Vector3(0.19, 0.16, 0.62), oak)
		for bz: float in [-0.46, 0.46]:
			bed.box(Vector3(0.37 * sx, 0.455, bz), Vector3(0.21, 0.035, 0.10), iron)
			bed.box(Vector3(0.468 * sx, 0.31, bz), Vector3(0.02, 0.28, 0.10), iron)
			bed.cyl(Vector3(0.47 * sx, 0.31, bz), Vector3(0.50 * sx, 0.31, bz), 0.035, 0.03, iron.lightened(0.15), 6, true)
		# Nắp ổ trục nòng.
		bed.box(Vector3(0.37 * sx, TRUNNION.y + 0.07, 0.0), Vector3(0.20, 0.06, 0.24), iron)
		bed.cyl(Vector3(0.28 * sx, TRUNNION.y, 0), Vector3(0.50 * sx, TRUNNION.y, 0), 0.085, 0.085, bronze.darkened(0.3), 8, true)
	for bz2: float in [-0.48, 0.46]:
		bed.box(Vector3(0, 0.29, bz2), Vector3(0.58, 0.18, 0.22), wood)
	bed.box(Vector3(0, 0.40, -0.30), Vector3(0.40, 0.14, 0.22), wood.lightened(0.08), Basis(Vector3.RIGHT, 0.5))
	_turn.add_child(bed.node("Bed", ShipBuilder._detail_mat()))

	# Nòng: buồng thuốc hẹp, thân mập, miệng loe có lòng sâu. Nằm theo -Z, ngóc lên ELEV.
	_barrel = Node3D.new()
	_barrel.position = TRUNNION
	_barrel.rotation.x = ELEV
	_turn.add_child(_barrel)
	var g := ShipBuilder.Geo.new()
	g.cyl(Vector3(0, 0, 0.42), Vector3(0, 0, 0.33), 0.06, 0.09, bronze, 10, true)
	g.cyl(Vector3(0, 0, 0.34), Vector3(0, 0, 0.24), 0.14, 0.24, bronze, 14, true)
	g.cyl(Vector3(0, 0, 0.24), Vector3(0, 0, -0.14), 0.245, 0.255, bronze, 16)
	g.cyl(Vector3(0, 0, -0.14), Vector3(0, 0, -0.72), 0.30, 0.31, bronze, 16, true)
	g.cyl(Vector3(0, 0, -0.72), Vector3(0, 0, -0.85), 0.31, 0.37, bronze, 16, true)
	for band: Array in [[0.22, 0.262], [-0.14, 0.305], [-0.40, 0.31], [-0.84, 0.365]]:
		g.ring(Vector3(0, 0, band[0]), Vector3.RIGHT, Vector3.UP, band[1], 0.028, iron, 18)
	g.cyl(Vector3(0, 0, -0.845), Vector3(0, 0, -0.856), 0.235, 0.235, Color(0.008, 0.008, 0.008), 16, true)
	# Quai xách trên nòng.
	g.ring(Vector3(0, 0.33, -0.28), Vector3.BACK, Vector3.UP, 0.075, 0.022, bronze, 10)
	_barrel.add_child(g.node("Barrel", ShipBuilder._detail_mat()))
	set_process(false)


## Đạn nổ: quả cầu sắt có ngòi.
static func _shell(g: ShipBuilder.Geo, c: Vector3, r: float, col: Color) -> void:
	var n := 6
	for i in n:
		var a0 := PI * i / n - PI * 0.5
		var a1 := PI * (i + 1) / n - PI * 0.5
		g.cyl(c + Vector3(0, sin(a0) * r, 0), c + Vector3(0, sin(a1) * r, 0), maxf(0.005, cos(a0) * r), maxf(0.005, cos(a1) * r), col, 10, false, true)
	g.cyl(c + Vector3(0, r - 0.01, 0), c + Vector3(0, r + 0.045, 0), 0.022, 0.016, Color(0.55, 0.42, 0.24), 6, true)


## Xoay mâm về hướng bắn (toàn cục) và giật nòng.
func fire(dir: Vector3) -> void:
	var d := (get_parent() as Node3D).global_transform.basis.inverse() * dir
	_turn.rotation.y = atan2(-d.x, -d.z)
	_recoil_t = 1.0
	_pose()
	set_process(true)


## Miệng nòng (toạ độ toàn cục).
func muzzle() -> Vector3:
	return _barrel.global_transform * MUZZLE


## Hướng nòng (toàn cục).
func muzzle_dir() -> Vector3:
	return -_barrel.global_transform.basis.z.normalized()


## Nòng đang lùi bao nhiêu mét.
func recoil() -> float:
	return RECOIL * _recoil_t * _recoil_t


func _process(delta: float) -> void:
	_recoil_t = maxf(0.0, _recoil_t - delta / RECOIL_TIME)
	_pose()
	if _recoil_t <= 0.0:
		set_process(false)


func _pose() -> void:
	var k := recoil()
	_barrel.position = TRUNNION - Vector3(0.0, sin(ELEV), -cos(ELEV)) * k
	_turn.position.y = -k * 0.15
