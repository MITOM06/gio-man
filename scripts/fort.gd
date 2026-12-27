class_name Fort
extends Node3D
## Pháo đài ven biển: tường đá vuông, 4 tháp pháo ở góc bắn vào tàu người chơi.
## Bắn sập hết tháp → "breached" (đổ bộ vào được an toàn hơn); hạ chỉ huy + toàn bộ lính → "captured".
## Đã chiếm: cờ đổi màu, tháp không bắn nữa, lính mình đứng gác, tàu cập gần được sửa miễn phí.
## Hệ toạ độ cục bộ: gốc = tâm sân, +Z = hướng nhìn ra biển.

const Cannonball := preload("res://scripts/cannonball.gd")
const VILLAGE := "res://assets/village/"
const WALL_H := 7.5
const WALL_T := 2.4
const GUN_RANGE := 450.0
const GUN_TIME := 5.0
const MORTAR_TIME := 9.0
const GUARDS := 6
const DECK_Y := 9.9          # sàn pháo trên đỉnh tháp góc
const SENTRY_R := 420.0      # lính gác trên đỉnh tháp chỉ dựng khi người chơi ở gần

## Tháp pháo: nhận đạn pháo (cannonball gọi take_damage trên collider).
class Tower extends StaticBody3D:
	var fort: Node
	var hp := 420.0
	var max_hp := 420.0
	var alive := true
	var visual: Node3D
	var gun_t := 0.0
	var shape: CollisionShape3D
	var extras: Array = []          # va chạm của răng châu mai, pháo, bậc thang (tắt khi tháp sập)
	var flag: MeshInstance3D
	var sentry: Human = null
	var sentry_col: CollisionShape3D   # không đi xuyên người lính
	var post := Vector3.ZERO        # chỗ lính gác đứng trên sàn pháo (cục bộ tháp)
	var post_yaw := 0.0

	func take_damage(amount: float, pos: Vector3, attacker: Node) -> void:
		fort.call("_tower_hit", self, amount, pos, attacker)

	func top() -> Vector3:
		return global_position + Vector3(0, 10.6, 0)


## Khối tường / sân: đạn trúng tường làm rung chuyển tháp gần nhất (60% sát thương).
class WallBody extends StaticBody3D:
	var fort: Node

	func take_damage(amount: float, pos: Vector3, attacker: Node) -> void:
		fort.call("_wall_hit", amount, pos, attacker)


static var _stone: StandardMaterial3D
static var _dark: StandardMaterial3D

var world: Node
var island: Node3D
var fort_id := ""
var display_name := ""
var state := "hostile"
var half := 20.0
var floor_y := 0.0
var towers: Array = []
var fighters: Array = []
var commander: Fighter = null
var _flag: MeshInstance3D
var _mortar_t := 5.0
var _repaired := false
var _ever_spawned := false
var _rng := RandomNumberGenerator.new()


static func _stone_mat() -> StandardMaterial3D:
	if _stone == null:
		_stone = StandardMaterial3D.new()
		_stone.albedo_color = Color(0.78, 0.76, 0.72)
		_stone.roughness = 0.95
		var t: Texture2D = load(VILLAGE + "T_UnevenBrick_BaseColor.png")
		if t != null:
			_stone.albedo_texture = t
		var nm: Texture2D = load(VILLAGE + "T_UnevenBrick_Normal.png")
		if nm != null:
			_stone.normal_enabled = true
			_stone.normal_texture = nm
		_stone.uv1_triplanar = true
		_stone.uv1_world_triplanar = true
		_stone.uv1_scale = Vector3.ONE * 0.28
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = Color(0.22, 0.20, 0.18)
		_dark.roughness = 1.0
	return _stone


## site = {"pos": Vector3 toàn cục (mặt sân), "yaw": float, "radius": float}
func setup(w: Node, isl: Node3D, site: Dictionary, id: String, name_: String) -> void:
	Island.run_steps(setup_steps(w, isl, site, id, name_))


## Đặt pháo đài vào chỗ rồi trả về các bước dựng (đảo lớn rải mỗi bước một khung; phải đã ở trong cảnh).
func setup_steps(w: Node, isl: Node3D, site: Dictionary, id: String, name_: String) -> Array:
	world = w
	island = isl
	fort_id = id
	display_name = name_
	_rng.seed = hash(id)
	var pos: Vector3 = site["pos"]
	global_position = pos
	rotation.y = float(site.get("yaw", 0.0))
	half = clampf(float(site.get("radius", 35.0)) * 0.6, 14.0, 26.0)
	floor_y = pos.y + 0.1
	var out := _build_steps()
	out.append(func() -> void:
		if Game.forts.has(fort_id):
			_set_captured(false))
	return out


func is_hostile() -> bool:
	return state != "captured"


func alive_towers() -> int:
	var n := 0
	for t: Tower in towers:
		if t.alive:
			n += 1
	return n


## Độ cao mặt sân pháo đài tại p (toàn cục), hoặc -INF nếu ngoài pháo đài.
func floor_height(p: Vector3) -> float:
	var l := to_local(p)
	if absf(l.x) < half - 0.2 and absf(l.z) < half - 0.2:
		return floor_y
	return -INF


# ---------- Dựng hình ----------
## AA16: đồn lính thế kỷ 18. Tường đá chân thoải, gờ, châu mai; bốn pháo đài tròn mang pháo; cổng vòm hai cánh;
## trong sân có trại lính, nhà chỉ huy, kho thuốc súng, bãi pháo, bếp, giá súng; ngoài cổng có chông và gabion.
## Đồ vặt dựng bằng OutpostKit, sát tường để giữa sân (chỗ lính gác và thuỷ thủ đi theo) thông thoáng.

var _to_isl := Transform3D.IDENTITY     # toạ độ pháo đài -> toạ độ đảo (lưới chướng ngại cho người đi bộ)


## Thân va chạm đặc (đạn trúng tính vào pháo đài). `grid` = ghi cả vào lưới chướng ngại để lính không đi xuyên.
func _solid(pos: Vector3, size: Vector3, basis_ := Basis(), grid := true) -> void:
	var body := WallBody.new()
	body.fort = self
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = Transform3D(basis_, pos)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	if grid:
		_grid_only(pos, size, basis_)


func _grid_only(pos: Vector3, size: Vector3, basis_ := Basis()) -> void:
	var bs := BoxShape3D.new()
	bs.size = size
	(island as Island).tag("fort")
	(island as Island)._note_obstacle(bs, _to_isl * Transform3D(basis_, pos))


func _ground_local(at: Vector2) -> float:
	if absf(at.x) < half and absf(at.y) < half:
		return 0.1
	var g := to_global(Vector3(at.x, 0, at.y))
	return float(world.call("terrain_height", g)) - global_position.y


static func _m_wall() -> Material:
	return GeoKit.mat("stone_old", Color(1.3, 1.2, 1.04), 1.5)


static func _m_trim() -> Material:
	return GeoKit.mat("stone_wall", Color(1.0, 0.95, 0.86))


func _quad(b: GeoKit.Batch, m: Material, q: Array) -> void:
	var g := TownProps.Geo.new()
	var n: Vector3 = ((q[1] as Vector3) - (q[0] as Vector3)).cross((q[2] as Vector3) - (q[0] as Vector3)).normalized()
	if n.y < 0.0:
		n = -n
	var ln := (q[0] as Vector3).distance_to(q[1])
	var ht := (q[0] as Vector3).distance_to(q[3])
	g.quad(q[0], q[1], q[2], q[3], n, n, n, n, Vector2(0, 0), Vector2(ln, 0), Vector2(ln, ht), Vector2(0, ht))
	TownProps.put(b, m, [g.v, g.n, g.uv], Transform3D.IDENTITY)


## Một đoạn tường từ a tới b (mặt sân y = 0): thân, chân thoải, gờ giữa, lỗ châu mai ở mép ngoài.
func _wall(k: OutpostKit, a: Vector3, b: Vector3, outward: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 0.5:
		return
	var along := (b - a).normalized()
	var mid := (a + b) * 0.5
	var bs := Basis(Vector3.UP, atan2(along.x, along.z))     # z dọc tường
	var up := Vector3.UP
	_solid(mid + up * (WALL_H * 0.5 - 1.5), Vector3(WALL_T, WALL_H + 3.0, len), bs)
	k.bt.box(_m_wall(), Vector3(WALL_T, WALL_H + 3.0, len), Transform3D(bs, mid + up * (WALL_H * 0.5 - 1.5)), 0.06)
	var face := outward * (WALL_T * 0.5)
	_quad(k.bt, _m_wall(), [a + face + outward * 0.9 - up * 0.6, b + face + outward * 0.9 - up * 0.6, b + face + up * 2.6, a + face + up * 2.6])
	for y: float in [2.65, 6.5]:
		k.bt.box(_m_trim(), Vector3(0.36, 0.28, len), Transform3D(bs, mid + face + up * y), 0.08)
	# Lan can thấp + từng răng châu mai có mũ đá.
	var edge := outward * (WALL_T * 0.5 - 0.35)
	k.bt.box(_m_wall(), Vector3(0.7, 0.5, len), Transform3D(bs, mid + edge + up * (WALL_H + 0.25)), 0.05)
	var n := maxi(1, int(len / 2.7))
	for i in n:
		var c := a + along * ((i + 0.5) * len / n) + edge
		k.bt.box(_m_wall(), Vector3(0.7, 0.85, 1.7), Transform3D(bs, c + up * (WALL_H + 0.9)), 0.07)
		k.bt.box(_m_trim(), Vector3(0.9, 0.18, 1.86), Transform3D(bs, c + up * (WALL_H + 1.4)), 0.06)
	_solid(mid + edge + up * (WALL_H + 0.45), Vector3(0.7, 0.9, len), bs, false)


func _build_steps() -> Array:
	var isl := island as Island
	_to_isl = Transform3D(Basis(Vector3.UP, rotation.y), global_position - isl.position)
	var h := half
	var k := OutpostKit.new().setup(isl, self, _ground_local, Vector3.ZERO, hash(fort_id))
	k.to_isl = _to_isl
	k.solid = func(c: Vector3, size: Vector3, yaw: float) -> void: _solid(c, size, Basis(Vector3.UP, yaw))
	var c := [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)]
	return [
		func() -> void:
			# Sân đất nện (móng chìm xuống đất), lối lát đá từ cổng vào cột cờ.
			_solid(Vector3(0, -1.4, 0), Vector3(h * 2.0, 3.0, h * 2.0), Basis(), false)
			k.bt.box(GeoKit.mat("dirt", Color(0.95, 0.87, 0.74)), Vector3(h * 2.0, 3.0, h * 2.0), Transform3D(Basis(), Vector3(0, -1.4, 0)), 0.05)
			var pave := GeoKit.mat("stone_paving", Color(0.82, 0.76, 0.66))
			k.bt.box(pave, Vector3(4.2, 0.04, h - 3.0), Transform3D(Basis(), Vector3(0, 0.095, -(h + 3.0) * 0.5)), 0.01)
			TownProps.put(k.bt, pave, TownProps.lathe("fort_plaza", [Vector2(4.6, 0.0), Vector2(4.5, 0.03), Vector2(0.0, 0.03)], 28), Transform3D(Basis(), Vector3(0, 0.094, 0)))
			# 4 tường; tường phía đất liền (-Z) chừa cổng 7 m.
			_wall(k, c[1], c[2], Vector3(1, 0, 0))
			_wall(k, c[2], c[3], Vector3(0, 0, 1))
			_wall(k, c[3], c[0], Vector3(-1, 0, 0))
			_wall(k, c[0], Vector3(-3.5, 0, -h), Vector3(0, 0, -1))
			_wall(k, Vector3(3.5, 0, -h), c[1], Vector3(0, 0, -1))
			_build_gate(k)
			_build_stairs(k),
		func() -> void:
			for i in 4:
				_build_tower(c[i], i),
		func() -> void:
			_build_quarters(k, Vector2(-h + 3.8, -h * 0.15), Vector2(1, 0), h * 0.56, false)
			_build_quarters(k, Vector2(-h * 0.5, h - 3.8), Vector2(0, -1), h * 0.4, true),
		func() -> void:
			_build_yard(k)
			_build_flag(k)
			k.flush("Fort"),
	]


## Cổng: hai trụ cao, vòm đá, hai cánh gỗ đai sắt mở vào sân, song sắt đã kéo lên.
func _build_gate(k: OutpostKit) -> void:
	var z := -half
	for sx: float in [-1.0, 1.0]:
		var p := Vector3(4.3 * sx, WALL_H * 0.5 + 0.3, z)
		_solid(p, Vector3(1.8, WALL_H + 3.4, WALL_T + 0.9))
		k.bt.box(_m_wall(), Vector3(1.8, WALL_H + 3.4, WALL_T + 0.9), Transform3D(Basis(), p), 0.1)
		k.bt.box(_m_trim(), Vector3(2.2, 0.4, WALL_T + 1.3), Transform3D(Basis(), p + Vector3(0, WALL_H * 0.5 + 1.9, 0)), 0.1)
		k.bt.box(_m_trim(), Vector3(2.1, 0.7, WALL_T + 1.2), Transform3D(Basis(), Vector3(4.3 * sx, 0.3, z)), 0.1)
		# Cánh cổng.
		var hx := 3.3 * sx
		var z0 := z + WALL_T * 0.5
		for i in 10:
			k.bt.box(OutpostKit.m_timber(), Vector3(0.18, 4.4, 0.31), Transform3D(Basis(), Vector3(hx, 2.3, z0 + 0.16 + i * 0.32)), 0.02)
		for y: float in [0.6, 2.3, 4.0]:
			k.bt.box(Settlement.m_iron(), Vector3(0.24, 0.16, 3.15), Transform3D(Basis(), Vector3(hx, y, z0 + 1.58)), 0.02)
			for i in 6:
				k.sm.box(Settlement.m_iron(), Vector3(0.3, 0.08, 0.08), Transform3D(Basis(), Vector3(hx, y, z0 + 0.35 + i * 0.5)), 0.03)
		_solid(Vector3(hx, 2.3, z0 + 1.6), Vector3(0.24, 4.4, 3.2))
		k.torch(Vector2(5.9 * sx, z - 2.6), 2.2)
		k.chevaux(Vector2(9.5 * sx, z - 7.5), -0.3 * sx, 4.0)
		for j in 3:
			k.gabion(Vector2((6.6 + j * 1.05) * sx, z - 3.6 - j * 0.25))
		var fp := Vector3(2.75 * sx, 5.0, z - WALL_T * 0.5 - 0.1)
		k.sm.box(GeoKit.flat("fort_banner", Color(0.10, 0.18, 0.45), 0.9), Vector3(0.9, 1.9, 0.05), Transform3D(Basis(), fp + Vector3(1.55 * sx, 1.0, -0.45)), 0.0)
	# Vòm cuốn.
	var top := WALL_H + 0.3
	k.bt.box(_m_wall(), Vector3(7.0, top - 5.0, WALL_T), Transform3D(Basis(), Vector3(0, (top + 5.0) * 0.5, z)), 0.05)
	_solid(Vector3(0, (top + 5.0) * 0.5, z), Vector3(7.0, top - 5.0, WALL_T), Basis(), false)
	for i in 13:
		var a := PI * (i + 0.5) / 13.0
		var p := Vector3(-cos(a) * 3.45, 3.55 + sin(a) * 1.6, z)
		k.bt.box(_m_trim(), Vector3(0.62, 0.55, WALL_T + 0.3), Transform3D(Basis(Vector3.BACK, atan(-cos(a) / (sin(a) * 2.2 + 0.001)) * -1.0), p), 0.07)
	for i in 4:
		k.bt.box(_m_wall(), Vector3(1.3, 0.8, 0.7), Transform3D(Basis(), Vector3(-2.7 + i * 1.8, top + 0.4, z - WALL_T * 0.5 + 0.35)), 0.07)
	for i in 11:
		k.sm.cyl(Settlement.m_iron(), Vector3(-2.5 + i * 0.5, 4.35, z - 0.4), Vector3(-2.5 + i * 0.5, 5.3, z - 0.4), 0.02, 0.04, 6)
	k.sm.box(Settlement.m_iron(), Vector3(5.6, 0.08, 0.1), Transform3D(Basis(), Vector3(0, 4.75, z - 0.4)), 0.01)
	k.lantern(Vector3(0, 4.5, z + 0.6))


## Cầu thang đá lên mặt tường phía biển (người chơi đi lên được: va chạm là một dốc phẳng).
func _build_stairs(k: OutpostKit) -> void:
	var x0 := half * 0.08
	var run := 10.0
	var z := half - WALL_T * 0.5 - 0.95
	var n := 26
	for i in n:
		var y := (i + 1) * WALL_H / n
		k.bt.box(_m_trim(), Vector3(run / n + 0.04, y, 1.8), Transform3D(Basis(), Vector3(x0 + (i + 0.5) * run / n, y * 0.5, z)), 0.03)
	var ang := atan2(WALL_H, run)
	var ln := Vector2(run, WALL_H).length()
	var nrm := Vector3(-sin(ang), cos(ang), 0)
	_solid(Vector3(x0 + run * 0.5, WALL_H * 0.5, z) - nrm * 0.15, Vector3(ln, 0.3, 1.8), Basis(Vector3.BACK, ang), false)
	_grid_only(Vector3(x0 + run * 0.62, 1.0, z), Vector3(run * 0.78, 1.8, 1.8))
	# Đầu thang nối bằng chiếu nghỉ.
	k.bt.box(_m_trim(), Vector3(1.6, 0.3, 1.8), Transform3D(Basis(), Vector3(x0 + run + 0.8, WALL_H - 0.15, z)), 0.04)
	_solid(Vector3(x0 + run + 0.8, WALL_H - 0.15, z), Vector3(1.6, 0.3, 1.8), Basis(), false)


## Pháo đài tròn ở góc: thân đá xây thoải chân, lỗ châu mai, công xôn đỡ gờ, sàn pháo đi lại được (hai khẩu,
## đống đạn, thùng thuốc, cờ, lính gác), bậc đá từ mặt tường lên sàn, cửa nhỏ quay vào sân.
func _build_tower(at: Vector3, i: int) -> void:
	var t := Tower.new()
	t.fort = self
	t.collision_layer = 1
	t.collision_mask = 0
	t.position = at
	t.max_hp = 420.0
	t.hp = t.max_hp
	t.gun_t = _rng.randf_range(0.0, GUN_TIME)
	add_child(t)
	var vis := Node3D.new()
	t.add_child(vis)
	t.visual = vis
	var tk := OutpostKit.new().setup(island as Island, vis, func(_p: Vector2) -> float: return DECK_Y, Vector3.ZERO, hash(fort_id) + i)
	tk.solid = func(c: Vector3, size: Vector3, yaw: float) -> void: _tower_col(t, c, size, Basis(Vector3.UP, yaw))
	TownProps.put(tk.bt, _m_wall(), TownProps.lathe("fort_drum", [Vector2(4.0, -3.0), Vector2(3.95, -0.3), Vector2(3.15, 2.6), Vector2(3.0, 9.2)], 20), Transform3D.IDENTITY)
	TownProps.put(tk.bt, _m_trim(), TownProps.lathe("fort_cornice", [Vector2(3.0, 9.1), Vector2(3.35, 9.45), Vector2(3.35, 9.75), Vector2(3.1, 9.9), Vector2(3.1, 9.9), Vector2(0.0, 9.9)], 20), Transform3D.IDENTITY)
	TownProps.put(tk.bt, _m_trim(), TownProps.lathe("fort_string", [Vector2(3.1, 2.5), Vector2(3.36, 2.7), Vector2(3.1, 2.9)], 20), Transform3D.IDENTITY)
	var outdir := Vector3(at.x, 0, at.z).normalized()
	var oa := atan2(outdir.x, outdir.z)
	# Đá hộc xây nổi: hàng so le, mỗi viên lồi ra một chút, hai sắc đá xen nhau.
	for row in 10:
		var y := 3.25 + row * 0.6
		var r := lerpf(3.15, 3.0, (y - 2.6) / 6.6)
		for j in 14:
			if (j * 7 + row * 3) % 5 == 0:
				continue
			var a := TAU * (j + 0.5 * (row % 2)) / 14.0
			var d := Vector3(sin(a), 0, cos(a))
			tk.bt.box(_m_trim() if (j + row * 2) % 6 == 0 else _m_wall(), Vector3(0.95 + 0.25 * float((j + row) % 3 == 0), 0.5, 0.16),
					Transform3D(Basis(Vector3.UP, a), d * (r + 0.01) + Vector3(0, y, 0)), 0.06)
	# Lỗ châu mai nửa ngoài: khe tối, khung đá (lanh tô, bệ, hai má).
	var dark := GeoKit.flat("fort_slit", Color(0.02, 0.02, 0.02), 1.0)
	for row in 2:
		var y := 4.3 + row * 2.6
		var r := lerpf(3.15, 3.0, (y - 2.6) / 6.6) + 0.11
		for j in 5:
			var a := oa + (j - 2) * 0.62 + row * 0.31 - 0.15
			var mb := Basis(Vector3.UP, a)
			var c := mb.z * r + Vector3(0, y, 0)
			tk.bt.box(dark, Vector3(0.17, 0.95, 0.1), Transform3D(mb, c + mb.z * 0.02), 0.01)
			for sx: float in [-1.0, 1.0]:
				tk.bt.box(_m_trim(), Vector3(0.2, 1.0, 0.18), Transform3D(mb, c + mb.x * sx * 0.19), 0.04)
				tk.bt.box(_m_trim(), Vector3(0.66, 0.18, 0.24), Transform3D(mb, c + Vector3(0, sx * 0.58, 0)), 0.05)
	# Công xôn đỡ gờ.
	for j in 22:
		var a := TAU * j / 22.0
		var mb := Basis(Vector3.UP, a)
		tk.bt.box(_m_trim(), Vector3(0.34, 0.3, 0.45), Transform3D(mb, mb.z * 3.08 + Vector3(0, 9.0, 0)), 0.05)
		tk.sm.box(_m_wall(), Vector3(0.26, 0.24, 0.3), Transform3D(mb, mb.z * 3.02 + Vector3(0, 8.74, 0)), 0.04)
	# Bậc đá từ mặt tường (tường x = ±half) lên sàn pháo; chừa răng châu mai ở lối vào.
	var sz := signf(at.z)
	var walk_x := at.x - signf(at.x) * 0.35
	var s_low := Vector3(walk_x, WALL_H, at.z - sz * 6.4) - at
	var s_top := Vector3(walk_x, DECK_Y, at.z - sz * 3.1) - at
	var entry := atan2(s_top.x, s_top.z)
	var n_step := 9
	for j in n_step:
		var p := s_low.lerp(s_top, (j + 0.5) / n_step)
		var h := (j + 1) * (DECK_Y - WALL_H) / n_step
		tk.bt.box(_m_trim(), Vector3(1.35, h, (s_top.z - s_low.z) * sz / n_step + 0.03), Transform3D(Basis(), Vector3(p.x, s_low.y + h * 0.5, p.z)), 0.03)
	var ramp := GeoKit.beam_xf(s_low - (s_top - s_low).normalized() * 0.15, s_top + (s_top - s_low).normalized() * 0.15)
	ramp.origin -= ramp.basis.y * 0.15
	_tower_col(t, ramp.origin, Vector3(1.35, 0.3, s_low.distance_to(s_top) + 0.3), ramp.basis)
	# Răng châu mai + mũ đá (có va chạm: đứng trên sàn không đi xuyên ra ngoài).
	for j in 14:
		var a := oa + TAU * j / 14.0 + TAU / 28.0
		var d := Vector3(sin(a), 0, cos(a))
		if absf(wrapf(a - oa - 0.45, -PI, PI)) < 0.25 or absf(wrapf(a - oa + 0.45, -PI, PI)) < 0.25 or absf(wrapf(a - entry, -PI, PI)) < 0.34:
			continue
		var mb := Basis(Vector3.UP, a)
		tk.bt.box(_m_wall(), Vector3(0.95, 0.95, 0.5), Transform3D(mb, d * 2.95 + Vector3(0, 10.35, 0)), 0.07)
		tk.bt.box(_m_trim(), Vector3(1.08, 0.16, 0.66), Transform3D(mb, d * 2.95 + Vector3(0, 10.9, 0)), 0.05)
		_tower_col(t, d * 2.95 + Vector3(0, 10.45, 0), Vector3(1.0, 1.1, 0.55), mb)
	for off: float in [-0.45, 0.45]:
		var d := Vector3(sin(oa + off), 0, cos(oa + off))
		var cmb := Basis(Vector3.UP, oa + off)
		tk.bt.box(OutpostKit.m_plank(), Vector3(1.3, 0.05, 2.0), Transform3D(cmb, d * 1.9 + Vector3(0, DECK_Y + 0.025, 0)), 0.01)
		tk.cannon_shape(d * 2.05 + Vector3(0, DECK_Y, 0), oa + off)
		_tower_col(t, d * 2.05 + Vector3(0, DECK_Y + 0.5, 0), Vector3(0.95, 0.95, 1.9), cmb)
		var mb := Basis(Vector3.UP, oa + off * 0.4)
		tk.sm.box(Settlement.m_iron(), Vector3(0.14, 0.9, 0.2), Transform3D(mb, mb.z * 3.0 + Vector3(0, 6.2, 0)), 0.02)
		tk.sm.box(_m_trim(), Vector3(0.34, 1.1, 0.12), Transform3D(mb, mb.z * 3.0 + Vector3(0, 6.2, 0)), 0.02)
	# Đống đạn, thùng thuốc trên sàn.
	var bp := Vector3(sin(oa + 1.35), 0, cos(oa + 1.35)) * 2.15
	tk.balls(Vector2(bp.x, bp.z), oa + 1.35)
	var kg := Vector3(sin(oa - 1.35), 0, cos(oa - 1.35)) * 2.2
	tk.barrel_shape(tk.bt, kg + Vector3(0, DECK_Y, 0), 0.68)
	_tower_col(t, kg + Vector3(0, DECK_Y + 0.33, 0), Vector3(0.55, 0.66, 0.55), Basis())
	# Cửa nhỏ quay vào sân: khối cổng đá, cánh gỗ đai sắt, hai bậc.
	var ib := Basis(Vector3.UP, oa + PI)
	tk.bt.box(_m_wall(), Vector3(1.7, 2.7, 0.9), Transform3D(ib, ib.z * 3.45 + Vector3(0, 1.3, 0)), 0.1)
	tk.bt.box(_m_trim(), Vector3(2.0, 0.3, 1.05), Transform3D(ib, ib.z * 3.47 + Vector3(0, 2.75, 0)), 0.07)
	tk.bt.box(OutpostKit.m_timber(), Vector3(1.0, 2.05, 0.08), Transform3D(ib, ib.z * 3.92 + Vector3(0, 1.1, 0)), 0.02)
	for y: float in [0.5, 1.7]:
		tk.sm.box(Settlement.m_iron(), Vector3(0.95, 0.09, 0.05), Transform3D(ib, ib.z * 3.97 + Vector3(0, y, 0)), 0.01)
	tk.sm.box(Settlement.m_iron(), Vector3(0.08, 0.08, 0.07), Transform3D(ib, ib * Vector3(0.3, 1.1, 3.98)), 0.02)
	_tower_col(t, ib.z * 3.45 + Vector3(0, 1.3, 0), Vector3(1.7, 2.7, 0.95), ib)
	# Cờ hiệu trên sàn.
	tk.bt.cyl(OutpostKit.m_timber(), Vector3(0, DECK_Y, 0), Vector3(0, DECK_Y + 3.6, 0), 0.08, 0.05, 8)
	_tower_col(t, Vector3(0, DECK_Y + 1.2, 0), Vector3(0.16, 2.4, 0.16), Basis())
	t.flag = ShipBuilder._flag_mesh(1.5, 0.95, ShipBuilder._flag_mat("navy"))
	t.flag.position = Vector3(0, DECK_Y + 3.55, 0)
	t.flag.rotation.y = PI * 0.5
	t.flag.visibility_range_end = 450.0
	vis.add_child(t.flag)
	tk.flush("Tower")
	t.post = Vector3(sin(oa), 0, cos(oa)) * 1.5 + Vector3(0, DECK_Y, 0)
	t.post_yaw = oa
	_tower_col(t, t.post + Vector3(0, 0.9, 0), Vector3(0.5, 1.8, 0.5), Basis())
	t.sentry_col = t.extras.back()
	t.sentry_col.disabled = true
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 3.2
	cyl.height = DECK_Y
	cs.shape = cyl
	cs.position.y = cyl.height * 0.5
	t.add_child(cs)
	t.shape = cs
	(island as Island).tag("fort_tower")
	(island as Island)._note_obstacle(cyl, _to_isl * Transform3D(Basis(), at + Vector3(0, DECK_Y * 0.5, 0)))
	towers.append(t)


func _tower_col(t: Tower, pos: Vector3, size: Vector3, basis_: Basis) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(basis_, pos)
	t.add_child(cs)
	t.extras.append(cs)


## Lính gác đứng trên sàn pháo (chỉ để nhìn), dựng khi người chơi tới gần, dọn khi đi xa / tháp sập / đã chiếm.
var _sentry_on := false


func _update_sentries(dist: float) -> void:
	# Vùng đệm 60 m: đứng / neo tàu ngay mép tầm thì không dựng rồi dọn lính liên tục.
	_sentry_on = state != "captured" and dist < (SENTRY_R + 60.0 if _sentry_on else SENTRY_R)
	var want := _sentry_on
	for t: Tower in towers:
		var has := is_instance_valid(t.sentry)
		if want and t.alive and not has:
			t.sentry = Human.create("guard", hash(fort_id) + t.get_index(), 0)
			t.visual.add_child(t.sentry)
			t.sentry.position = t.post
			t.sentry.rotation.y = t.post_yaw
			t.sentry.play(Human.A_IDLE, 0.0)
			t.sentry.set_arms("kiem_cong", "sung_truong")
			t.sentry_col.disabled = false
		elif has and (not want or not t.alive):
			t.sentry.queue_free()
			t.sentry = null
			t.sentry_col.disabled = true


## Dãy nhà dựa lưng vào tường (`face` = hướng nhìn ra sân): trại lính có giường tầng, hoặc nhà chỉ huy.
func _build_quarters(k: OutpostKit, at: Vector2, face: Vector2, ln: float, officer: bool) -> void:
	var yaw := OutpostKit.yaw_of(face)
	var bs := Basis(Vector3.UP, yaw)
	var base := Vector3(at.x, 0.1, at.y)
	var D := 5.2
	var back := -(half - WALL_T * 0.5 - (at.x * -face.x + at.y * -face.y))   # z cục bộ của mặt trong tường
	var front := back + D
	var H := 3.0
	var wall_m: Material = GeoKit.mat("plaster", Color(0.92, 0.86, 0.72)) if officer else OutpostKit.m_plank()
	var frame := OutpostKit.m_timber()
	# Mặt trước: chừa hai cửa (trại lính) hoặc một cửa (chỉ huy), cửa sổ giữa.
	var doors: Array = [0.0] if officer else [-ln * 0.25, ln * 0.25]
	var x := -ln * 0.5
	var cuts: Array = []
	for d: float in doors:
		cuts.append([x, d - 0.8])
		x = d + 0.8
	cuts.append([x, ln * 0.5])
	for e: Array in cuts:
		var w := float(e[1]) - float(e[0])
		var mx := (float(e[0]) + float(e[1])) * 0.5
		k.bt.box(wall_m, Vector3(w, H, 0.22), Transform3D(bs, base + bs * Vector3(mx, H * 0.5, front)), 0.02)
		_solid(base + bs * Vector3(mx, H * 0.5, front), Vector3(w, H, 0.22), bs)
		if w > 2.0:
			k.sm.box(GeoKit.flat("fort_window", Color(0.06, 0.05, 0.05), 0.6), Vector3(0.9, 0.8, 0.05), Transform3D(bs, base + bs * Vector3(mx, 1.7, front + 0.11)), 0.01)
			for o: Array in [[0.0, 0.44, 1.1, 0.1], [0.0, -0.44, 1.1, 0.1], [0.5, 0.0, 0.1, 0.9], [-0.5, 0.0, 0.1, 0.9], [0.0, 0.0, 0.06, 0.85]]:
				k.sm.box(frame, Vector3(o[2], o[3], 0.07), Transform3D(bs, base + bs * Vector3(mx + float(o[0]), 1.7 + float(o[1]), front + 0.14)), 0.01)
		for px: float in [float(e[0]), float(e[1])]:
			k.bt.box(frame, Vector3(0.2, H, 0.32), Transform3D(bs, base + bs * Vector3(px, H * 0.5, front)), 0.03)
	for s: float in [-1.0, 1.0]:
		var p := base + bs * Vector3(s * ln * 0.5, H * 0.5, (back + front) * 0.5)
		k.bt.box(wall_m, Vector3(0.22, H, D), Transform3D(bs, p), 0.02)
		_solid(p, Vector3(0.22, H, D), bs)
		_quad(k.bt, wall_m, [base + bs * Vector3(s * ln * 0.5, H, back), base + bs * Vector3(s * ln * 0.5, H, front), base + bs * Vector3(s * ln * 0.5, H + 0.02, front), base + bs * Vector3(s * ln * 0.5, H + 1.3, back)])
		var tri := TownProps.Geo.new()
		var nx := Vector3(s, 0, 0)
		tri.tri(Vector3(s * ln * 0.5, H, back), Vector3(s * ln * 0.5, H, front), Vector3(s * ln * 0.5, H + 1.3, back), nx, nx, nx, Vector2(0, 0), Vector2(D, 0), Vector2(0, 1.3))
		TownProps.put(k.bt, wall_m, [tri.v, tri.n, tri.uv], Transform3D(bs, base))
	k.bt.beam(frame, base + bs * Vector3(-ln * 0.5 - 0.2, H + 0.02, front), base + bs * Vector3(ln * 0.5 + 0.2, H + 0.02, front), 0.24, 0.2)
	# Mái dốc một phía từ tường thành ra hiên.
	var r0 := base + bs * Vector3(0, H + 1.45, back)
	var r1 := base + bs * Vector3(0, H - 0.1, front + 0.55)
	k.bt.beam(GeoKit.mat("roof_tile", Color(0.90, 0.72, 0.62)) if officer else Settlement.m_thatch(), r0, r1, ln + 0.7, 0.16)
	var fy := 0.0
	if officer:
		var tb := base + bs * Vector3(ln * 0.18, fy, back + 2.0)
		k.table(tb, bs, 1.8, 0.95)
		k.stool(tb + bs * Vector3(0.3, 0, -0.85))
		_solid(tb + Vector3(0, 0.4, 0), Vector3(1.8, 0.8, 0.95), bs)
		var bed := base + bs * Vector3(-ln * 0.5 + 0.9, fy, back + 1.3)
		k.bt.box(frame, Vector3(1.2, 0.4, 2.1), Transform3D(bs, bed + Vector3(0, 0.2, 0)), 0.04)
		k.bedroll(bed + Vector3(0, 0.4, 0), bs, 2)
		_solid(bed + Vector3(0, 0.3, 0), Vector3(1.2, 0.6, 2.1), bs)
		k.crate_shape(base + bs * Vector3(ln * 0.5 - 0.6, fy, back + 0.6), yaw, 0.7)
	else:
		var n := int((ln - 0.6) / 1.5)
		for i in n:
			var bx := -ln * 0.5 + 0.3 + (i + 0.5) * (ln - 0.6) / n
			var bp := base + bs * Vector3(bx, fy, back + 1.15)
			for y: float in [0.35, 1.45]:
				k.bt.box(frame, Vector3(0.95, 0.1, 2.0), Transform3D(bs, bp + Vector3(0, y, 0)), 0.02)
				k.bedroll(bp + Vector3(0, y + 0.02, 0), bs, i)
			for sx: float in [-0.47, 0.47]:
				for sz: float in [-0.97, 0.97]:
					k.sm.box(frame, Vector3(0.09, 1.8, 0.09), Transform3D(bs, bp + bs * Vector3(sx, 0.9, sz)), 0.01)
		_solid(base + bs * Vector3(0, 0.9, back + 1.15), Vector3(ln - 0.6, 1.8, 2.0), bs)
	for d: float in doors:
		k.lantern(base + bs * Vector3(d, 2.35, front + 0.35))
		k.barrel_shape(k.bt, base + bs * Vector3(d + 1.25, 0, front + 0.55), 0.85)
		_solid(base + bs * Vector3(d + 1.25, 0.4, front + 0.55), Vector3(0.6, 0.8, 0.6), bs)


## Sân: bãi pháo, kho thuốc súng, bếp ăn, giá súng, giếng, chồng hàng làm chỗ nấp.
func _build_yard(k: OutpostKit) -> void:
	var h := half
	var inner := h - WALL_T * 0.5
	for i in 3:
		var z := -5.0 + i * 4.0
		k.cannon(Vector2(inner - 3.0, z), Vector2(-1, 0))
		if i < 2:
			k.balls(Vector2(inner - 2.0, z + 2.0))
	k.kegs(Vector2(inner - 1.0, 7.0), 3)
	k.stack(Vector2(inner - 1.3, -10.5), PI * 0.5)
	k.barrel(Vector2(inner - 0.7, -13.0))
	k.barrel(Vector2(inner - 1.4, -13.4), 0.85)
	# Kho thuốc súng: nhà đá nhỏ, cửa gỗ đai sắt.
	var mg := Vector3(inner - 3.4, 0.1, inner - 3.4)
	_solid(mg + Vector3(0, 1.2, 0), Vector3(3.6, 2.4, 3.6))
	k.bt.box(_m_trim(), Vector3(3.6, 2.4, 3.6), Transform3D(Basis(), mg + Vector3(0, 1.2, 0)), 0.1)
	TownProps.put(k.bt, _m_wall(), TownProps.lathe("fort_mag_roof", [Vector2(2.75, 0), Vector2(2.4, 0.55), Vector2(1.4, 1.15), Vector2(0.0, 1.4)], 4), Transform3D(Basis(Vector3.UP, PI * 0.25), mg + Vector3(0, 2.35, 0)))
	k.bt.box(OutpostKit.m_timber(), Vector3(0.14, 1.85, 1.15), Transform3D(Basis(), mg + Vector3(-1.84, 0.95, 0)), 0.02)
	for y: float in [0.45, 1.45]:
		k.sm.box(Settlement.m_iron(), Vector3(0.18, 0.1, 1.05), Transform3D(Basis(), mg + Vector3(-1.85, y, 0)), 0.01)
	k.kegs(Vector2(mg.x - 2.7, mg.z + 1.0), 4)
	# Bếp ăn gần cổng.
	var mess := Vector2(-inner * 0.62, -inner * 0.74)
	k.campfire(mess)
	for i in 3:
		var a := 0.4 + i * 1.9
		k.log_seat(mess + Vector2.from_angle(a) * 2.2, OutpostKit.yaw_of(Vector2.from_angle(a)))
	var tb := Vector3(-inner + 2.0, 0.1, -inner * 0.66)
	k.table(tb, Basis(Vector3.UP, PI * 0.5), 2.2, 0.95)
	for s: float in [-0.7, 0.7]:
		k.stool(tb + Vector3(0.85, 0, s))
	_solid(tb + Vector3(0, 0.4, 0), Vector3(0.95, 0.8, 2.2))
	k.sacks(Vector2(-inner + 1.0, -inner * 0.82))
	for s: float in [-1.0, 1.0]:
		k.musket_rack(Vector2(8.0 * s, -inner + 0.8), Vector2(0, 1))
	# Giếng.
	var wl := Vector2(-inner * 0.5, inner * 0.4)
	var wb := k.p3(wl)
	TownProps.put(k.bt, _m_trim(), TownProps.lathe("fort_well", [Vector2(1.0, 0), Vector2(1.0, 0.9), Vector2(0.75, 0.9), Vector2(0.75, 0.3), Vector2(0.0, 0.3)], 14), Transform3D(Basis(), wb))
	for s: float in [-1.0, 1.0]:
		k.bt.cyl(OutpostKit.m_timber(), wb + Vector3(0.9 * s, 0.8, 0), wb + Vector3(0.9 * s, 2.3, 0), 0.07, 0.06, 7)
	k.bt.cyl(OutpostKit.m_timber(), wb + Vector3(-1.1, 2.15, 0), wb + Vector3(1.1, 2.15, 0), 0.08, 0.08, 8)
	k.sm.cyl(Settlement.m_rope(), wb + Vector3(0.1, 2.15, 0), wb + Vector3(0.1, 1.25, 0), 0.012, 0.012, 4)
	k.bucket(wb + Vector3(0.1, 0.95, 0))
	k.col_post(wb, 1.0, 1.1)
	# Chỗ nấp giữa sân.
	for e: Array in [[7.2, -3.6], [8.2, -3.3], [-4.2, 4.4], [-5.1, 4.9]]:
		k.gabion(Vector2(float(e[0]), float(e[1])))
	k.cart(Vector2(-6.4, -7.0), 0.9)
	k.stack(Vector2(4.6, -9.4), 0.5)
	k.stack(Vector2(4.2, 8.2), -0.4)
	for e2: Array in [[-13.2, 8.0], [12.5, 11.0], [-6.5, -12.5]]:
		k.torch(Vector2(float(e2[0]), float(e2[1])))
	k.clutter(Vector2.ZERO, 5.0, inner - 0.8, 170)


func _build_flag(k: OutpostKit) -> void:
	for i in 2:
		var sz := 2.0 - i * 0.6
		k.bt.box(_m_trim(), Vector3(sz, 0.35, sz), Transform3D(Basis(), Vector3(0, 0.25 + i * 0.35, 0)), 0.06)
	_solid(Vector3(0, 0.45, 0), Vector3(2.0, 0.8, 2.0))
	k.bt.cyl(OutpostKit.m_timber(), Vector3(0, 0.6, 0), Vector3(0, 13.0, 0), 0.19, 0.1, 10)
	_flag = ShipBuilder._flag_mesh(3.4, 2.2, ShipBuilder._flag_mat("navy"))
	_flag.position = Vector3(0, 12.9, 0)
	_flag.rotation.y = PI * 0.5
	add_child(_flag)


# ---------- Chiến đấu ----------

func _tower_hit(t: Tower, amount: float, pos: Vector3, attacker: Node) -> void:
	if not t.alive or state == "captured":
		return
	if attacker == t or attacker is Tower:
		return
	t.hp = maxf(0.0, t.hp - amount)
	FX.stone_hit(world, pos)
	Sfx.play("hit", pos, 2.0)
	if t.hp <= 0.0:
		_collapse(t)


func _wall_hit(amount: float, pos: Vector3, attacker: Node) -> void:
	var best: Tower = null
	var bd := 26.0
	for t: Tower in towers:
		if t.alive and t.global_position.distance_to(pos) < bd:
			bd = t.global_position.distance_to(pos)
			best = t
	if best != null:
		_tower_hit(best, amount * 0.6, pos, attacker)
	else:
		FX.dust(world, pos)


func _collapse(t: Tower) -> void:
	t.alive = false
	Sfx.play("sink", t.global_position, 6.0)
	Game.say(tr("%s: một tháp pháo đã sập (%d/%d còn lại).") % [title(), alive_towers(), towers.size()])
	FX.explosion(world, t.global_position + Vector3(0, 10.5, 0), 1.3)
	for k in 3:
		FX.burst(world, t.global_position + Vector3(0, 4.0 + k * 3.0, 0), Color(0.55, 0.50, 0.44, 0.85), 16, Vector3.UP, 80.0, 2.0, 7.0, 3.0, 5.0, 3.0, Vector3(0, -1.0, 0))
	FX.stone_hit(world, t.global_position + Vector3(0, 9.0, 0))
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(t.visual, "position:y", -6.0, 2.6).set_ease(Tween.EASE_IN)
	tw.tween_property(t.visual, "rotation", Vector3(randf_range(-0.14, 0.14), randf_range(-0.2, 0.2), randf_range(-0.14, 0.14)), 2.6)
	for cs: CollisionShape3D in t.extras:
		cs.set_deferred("disabled", true)
	if is_instance_valid(t.sentry):
		t.sentry.queue_free()
		t.sentry = null
	t.flag.visible = false
	var cyl := t.shape.shape as CylinderShape3D
	cyl.height = DECK_Y - 6.0      # sàn pháo đã tụt xuống 6 m
	t.shape.position.y = cyl.height * 0.5
	if alive_towers() == 0 and state == "hostile":
		state = "breached"
		Game.say(tr("%s đã mất hết tháp pháo! Đổ bộ vào, hạ chỉ huy để chiếm pháo đài.") % title())
		world.call("quest_event", "on_fort_breached", [self])


func _fire_gun(t: Tower, ship: Ship) -> void:
	var from := t.top()
	var lead := ship.global_position + ship.velocity * (from.distance_to(ship.global_position) / Game.BALL_SPEED)
	var to := lead - from
	to.y = 0.0
	var dist := to.length()
	var dir := to / maxf(dist, 1.0)
	var err := deg_to_rad(1.6)
	dir = dir.rotated(Vector3.UP, _rng.randf_range(-err, err) * 1.5)
	var elev := _solve_elev(dist, lead.y + 1.5 - from.y) + _rng.randf_range(-err, err) * 0.5
	var v := (dir * cos(elev) + Vector3.UP * sin(elev)).normalized() * Game.BALL_SPEED
	var ball := Node3D.new()
	ball.set_script(Cannonball)
	ball.set("vel", v)
	ball.set("shooter", t)
	ball.set("dmg", 10.0)
	world.add_child(ball)
	ball.global_position = from + dir * 3.0
	if OS.get_environment("GM_DEBUG") != "":
		print("  fort gun from=", from.snapped(Vector3.ONE), " dist=", int(dist), " elev=", snappedf(rad_to_deg(elev), 0.1))
	FX.cannon_smoke(world, from + dir * 2.5, dir)
	Sfx.play("cannon", from, 2.0)


## Góc bắn thấp để trúng điểm cách `x` m theo phương ngang, cao hơn nòng `y` m.
static func _solve_elev(x: float, y: float) -> float:
	var v := Game.BALL_SPEED
	var g := Game.BALL_GRAV
	var disc := v * v * v * v - g * (g * x * x + 2.0 * y * v * v)
	if disc < 0.0:
		return deg_to_rad(45.0)
	return atan((v * v - sqrt(disc)) / (g * x))


func _fire_mortar(ship: Ship) -> void:
	var t: Tower = null
	for tt: Tower in towers:
		if tt.alive:
			t = tt
			break
	if t == null:
		return
	var from := t.top() + Vector3(0, 2, 0)
	var target := ship.global_position + Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-8, 8))
	var to := target - from
	to.y = 0.0
	var dist := to.length()
	var th := deg_to_rad(58.0)
	var v := sqrt(Game.BALL_GRAV * dist / sin(2.0 * th))
	var ball := Node3D.new()
	ball.set_script(Cannonball)
	ball.set("vel", to.normalized() * cos(th) * v + Vector3.UP * sin(th) * v)
	ball.set("shooter", t)
	ball.set("dmg", 32.0)
	ball.set("splash_radius", 10.0)
	ball.set("life", 20.0)
	world.add_child(ball)
	ball.global_position = from
	FX.muzzle_blast(world, from, Vector3.UP, 1.3)
	Sfx.play("cannon", from, 6.0)
	Game.say(tr("%s đang nã pháo cối! Đừng đứng yên.") % title())


func _process(delta: float) -> void:
	if world == null:
		return
	var focus: Vector3 = world.call("focus_position")
	var dist := Vector2(focus.x - global_position.x, focus.z - global_position.z).length()
	_update_sentries(dist)
	# Lính gác: dựng khi người chơi tới gần, dọn khi đi xa.
	if state != "captured":
		if fighters.is_empty() and dist < 320.0:
			_spawn_guards()
		elif not fighters.is_empty() and dist > 750.0:
			_clear_guards()
		elif not fighters.is_empty():
			_check_capture()
	# Pháo bắn tàu người chơi.
	var ship: Ship = world.get("player_ship")
	if state == "hostile" or state == "breached":
		if is_instance_valid(ship) and not ship.sinking:
			for t: Tower in towers:
				if not t.alive:
					continue
				t.gun_t -= delta
				if t.gun_t <= 0.0:
					t.gun_t = GUN_TIME + _rng.randf_range(-0.6, 0.6)
					if t.global_position.distance_to(ship.global_position) < GUN_RANGE:
						_fire_gun(t, ship)
			_mortar_t -= delta
			if _mortar_t <= 0.0:
				_mortar_t = MORTAR_TIME
				if absf(ship.speed) < 3.0 and global_position.distance_to(ship.global_position) < GUN_RANGE and alive_towers() > 0:
					_fire_mortar(ship)
	# Đã chiếm: sửa tàu miễn phí khi neo gần.
	if state == "captured" and is_instance_valid(ship) and not ship.sinking:
		var sd := global_position.distance_to(ship.global_position)
		if sd < 180.0 and absf(ship.speed) < 2.0 and not _repaired:
			_repaired = true
			if ship.hp < ship.max_hp:
				ship.repair_full()
				Game.hp_frac = 1.0
				Sfx.play("coin")
				Game.say(tr("Lính ở %s đã sửa tàu cho bạn, không lấy tiền.") % title())
		elif sd > 400.0:
			_repaired = false


# ---------- Lính gác, chiếm pháo đài ----------

## Tên pháo đài để hiển thị, đã dịch. display_name giữ tiếng Việt "Pháo đài <tên riêng>" (không dịch ở nguồn).
func title() -> String:
	return tr("Pháo đài %s") % _short_name()


func _short_name() -> String:
	for pre: String in ["Pháo đài ", "Fort "]:  # no-tr  (cả save cũ lỡ lưu tên đã dịch)
		if display_name.begins_with(pre):
			return display_name.substr(pre.length())
	return display_name


func _court_point(r_frac: float, a: float) -> Vector3:
	var l := Vector3(cos(a), 0, sin(a)) * half * r_frac
	var g := to_global(l)
	return Vector3(g.x, floor_y, g.z)


func _spawn_guards() -> void:
	_ever_spawned = true
	commander = Fighter.spawn(world, world, _court_point(0.15, 0.3), "enemy", HumanOutfit.quan("", "si_quan"))
	commander.display_name = tr("Chỉ huy %s") % _short_name()
	commander.hp = 240.0
	commander.max_hp = 240.0
	commander.damage = 18.0
	commander.has_pistol = true
	commander.loot = 400
	fighters.append(commander)
	for i in GUARDS:
		var a := TAU * i / GUARDS + 0.2
		var f := Fighter.spawn(world, world, _court_point(0.55, a), "enemy", "guard")
		f.display_name = "Lính pháo đài"
		f.hp = 95.0
		f.max_hp = 95.0
		f.damage = 15.0
		f.has_pistol = i % 3 == 0
		f.loot = _rng.randi_range(30, 60)
		if i % 2 == 0:
			f.job = "patrol"
			f.points = [f.position, _court_point(0.55, a + PI * 0.6)]
		fighters.append(f)


func _clear_guards() -> void:
	for f_v in fighters:
		if is_instance_valid(f_v):
			(world.get("combatants") as Array).erase(f_v)
			(f_v as Node).queue_free()
	fighters = []
	commander = null


func _check_capture() -> void:
	for f_v in fighters:
		if is_instance_valid(f_v) and (f_v as Fighter).alive and (f_v as Fighter).team == "enemy":
			return
	_set_captured(true)


func _set_captured(announce: bool) -> void:
	state = "captured"
	_flag.material_override = ShipBuilder._flag_mat("player")
	for t: Tower in towers:
		t.alive = false
		t.flag.material_override = ShipBuilder._flag_mat("player")
		if is_instance_valid(t.sentry):
			t.sentry.queue_free()
			t.sentry = null
			t.sentry_col.set_deferred("disabled", true)
	if not Game.forts.has(fort_id):
		Game.forts.append(fort_id)
	# Lính của mình đứng gác.
	for f_v in fighters:
		if is_instance_valid(f_v) and not (f_v as Fighter).alive:
			continue
	for i in 3:
		var f := Fighter.spawn(world, world, _court_point(0.4, TAU * i / 3.0), "crew", "sailor")
		f.display_name = "Lính gác của bạn"
		f.loot = 0
	if not announce:
		return
	var cargo := Economy.loot_cargo("navy", 4, 2.0)
	Game.add_gold(3000)
	Sfx.play("coin")
	if cargo == "":
		Game.say(tr("Đã chiếm %s! +3.000 vàng. Tàu cập gần đây sẽ được sửa miễn phí.") % title())
	else:
		Game.say(tr("Đã chiếm %s! +3.000 vàng, %s. Tàu cập gần đây sẽ được sửa miễn phí.") % [title(), cargo])
	# Lộ rương trên đảo và các điểm lặn trong vùng lên hải đồ.
	if island != null and island.get("def") != null:
		var iid := str((island.get("def") as Dictionary)["id"])
		if not Game.viewpoints.has(iid):
			Game.viewpoints.append(iid)
	for site: Node3D in world.get("dive_sites"):
		var d: Dictionary = site.get("def")
		if Vector2(float(d["x"]) - global_position.x, float(d["z"]) - global_position.z).length() < 1600.0 and not Game.wrecks.has(str(d["id"])):
			Game.wrecks.append(str(d["id"]))
	world.call("quest_event", "on_fort_captured", [self])
	Game.save_game()
