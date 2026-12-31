class_name ShipDamage
extends RefCounted
## Hư hại kéo dài của tàu và việc sửa chữa trên biển (ROADMAP M4–M6):
## - Vá thân: máu thân dưới 40% thì thuỷ thủ rảnh xuống hầm lấy Gỗ + Sắt rồi tới chỗ trúng đạn vá dần, tối đa về 40%.
## - Buồm rách: trúng đạn (đạn xích rách nhiều) làm buồm thủng, tàu chậm theo mức rách; thuỷ thủ vá bằng Vải.
## - Pháo hỏng: khẩu bị bắn hỏng thì nòng bật khỏi bệ, bệ vỡ cháy đen, bốc khói một lúc; mạn đó mất ô bắn.
##   Sửa ở xưởng cảng (vàng) hoặc thuỷ thủ sửa bằng Sắt khi không báo động.
## Tàu AI: buồm rách và pháo hỏng như tàu mình nhưng không tự sửa (trận ngắn, tự hồi làm trận dài lê thê và lệch
## mô hình kinh tế ở econ_model.gd vốn tính máu tàu địch cố định).

const HULL_FLOOR := 0.4          # thuỷ thủ chỉ vá thân tới mức này (phần còn lại phải vào xưởng)
const HULL_PATCH := 0.04         # một miếng vá: +4% máu tối đa
const PATCH_WORK := 30.0         # người·giây mỗi miếng vá
const PATCH_GO := 2              # vật liệu mỗi miếng vá
const PATCH_SAT := 1
const COMBAT_RATE := 0.5         # đang báo động thì vá chậm một nửa
const HULL_HANDS := 3
const SAIL_STEP := 0.1           # một lượt vá buồm bớt 10% rách
const SAIL_WORK := 15.0          # người·giây mỗi lượt
const SAIL_VAI := 1              # Vải mỗi lượt, nhân số cột buồm
const SAIL_HANDS := 2
const TEAR_SLOW := 0.45          # rách 100% còn 45% tốc độ tối đa
const GUN_WORK := 60.0           # người·giây sửa một khẩu
const GUN_SAT := 4
const UNDER_FIRE_T := 15.0       # trúng đạn rồi chừng này giây mới sửa pháo tiếp được
const GUN_FIX_GOLD := 60         # xưởng cảng: vàng mỗi khẩu
const SAIL_FIX_GOLD := 150       # xưởng cảng: vàng mỗi cột buồm khi rách 100%
const SMOKE_TIME := 20.0         # khẩu vừa hỏng bốc khói bao lâu
const CHAR := Color(0.10, 0.075, 0.055)
const SOOT := Color(0.045, 0.04, 0.035)


static func speed_factor(tear: float) -> float:
	return lerpf(1.0, TEAR_SLOW, clampf(tear, 0.0, 1.0))


# ---------- Buồm rách ----------

## Đạn trúng tàu: có thể làm rách buồm. Đạn xích (bắn vào cột buồm, dây) rách nhiều và gần như chắc chắn.
static func sail_hit(s: Ship, chain: bool) -> void:
	if s.sinking:
		return
	var add := 0.0
	if chain:
		if randf() < 0.85:
			add = randf_range(0.08, 0.15)
	elif randf() < 0.2:
		add = randf_range(0.03, 0.07)
	if add <= 0.0:
		return
	set_tear(s, s.sail_tear + add)


static func set_tear(s: Ship, v: float) -> void:
	s.sail_tear = clampf(v, 0.0, 1.0)
	if absf(s.sail_tear - s._tear_shown) >= 0.01 or (s.sail_tear == 0.0 and s._tear_shown != 0.0):
		show_tear(s)
	if s.crew_managed:
		Game.sail_tear = s.sail_tear


## Đặt mức rách cho từng tấm buồm (tham số riêng từng tấm, không nhân bản vật liệu).
static func show_tear(s: Ship) -> void:
	s._tear_shown = s.sail_tear
	var k := 0
	for sail: Dictionary in s.built.get("sails", []):
		var n: Node = sail["node"]
		if n is GeometryInstance3D:
			# Mỗi tấm rách lệch nhau một chút cho khỏi đều tăm tắp.
			var own := clampf(s.sail_tear * (0.8 + 0.4 * fmod(k * 0.618, 1.0)), 0.0, 1.0)
			(n as GeometryInstance3D).set_instance_shader_parameter("tear", Vector2(own, float(k) * 13.7 + float(s.get_instance_id() % 97)))
		k += 1


# ---------- Pháo hỏng: hình ----------

## Nòng bật khỏi bệ (đổi một ô MultiMesh "Barrels") và đống bệ vỡ cháy đen; broken = false thì trả lại như cũ.
static func show_gun(s: Ship, side: int, i: int, broken: bool) -> void:
	var key := "Wreck%d_%d" % [side, i]
	var old := s.visual.get_node_or_null(key)
	if old != null:
		old.queue_free()
	var mmi := s.visual.get_node_or_null("Barrels") as MultiMeshInstance3D
	var bl: Array = s.built.get("barrels_l" if side == 0 else "barrels_r", [])
	if mmi != null and i < bl.size():
		if not s.has_meta("own_barrels"):
			# Khuôn dựng dùng chung MultiMesh cho mọi tàu cùng kiểu: tách riêng trước khi đổi.
			s.set_meta("own_barrels", true)
			var src := mmi.multimesh
			var own := MultiMesh.new()
			own.transform_format = MultiMesh.TRANSFORM_3D
			own.mesh = src.mesh
			own.instance_count = src.instance_count
			for k in src.instance_count:
				own.set_instance_transform(k, src.get_instance_transform(k))
			mmi.multimesh = own
		var bi: int = bl[i]
		var base := _barrel_base(s, side, i)
		mmi.multimesh.set_instance_transform(bi, _barrel_broken(s, side, i, base) if broken else base)
	if broken:
		s.visual.add_child(_wreck_node(s, side, i, key))
	if s.ports != null:
		s.ports.apply()      # khẩu tầng dưới đang thu thì nằm lùi vào


static func _barrel_base(s: Ship, side: int, i: int) -> Transform3D:
	var m: Vector3 = s._muzzles(side)[i]
	var sx := -1.0 if side == 0 else 1.0
	return Transform3D(Basis.IDENTITY if sx > 0.0 else Basis(Vector3.UP, PI), Vector3(m.x - 0.75 * sx, m.y, m.z))


## Mặt sàn dưới khẩu pháo (boong chính hoặc sàn tầng pháo).
static func _gun_floor(s: Ship, side: int, i: int) -> float:
	var m: Vector3 = s._muzzles(side)[i]
	var lv := ShipLayout.deck_of(s.prof, m - Vector3(0, 0.5, 0))
	var sx := -1.0 if side == 0 else 1.0
	var bx := m.x - 1.7 * sx
	return ShipLayout.floor_y(s.prof, bx, m.z) if lv == 0 else ShipLayout.level_y(s.prof, lv)


## Nòng giật lùi vào trong, lệch ngang, chúc mũi xuống bệ vỡ.
static func _barrel_broken(s: Ship, side: int, i: int, base: Transform3D) -> Transform3D:
	var yd := _gun_floor(s, side, i)
	var yaw := deg_to_rad(20.0 if i % 2 == 0 else -20.0)
	var b := base.basis * Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, deg_to_rad(-9.0))
	var o := base.origin + base.basis * Vector3(-0.55, 0, 0)
	o.y = yd + 0.40
	return Transform3D(b, o)


## Bệ vỡ cháy đen, bánh xe văng, mảnh gỗ, vệt cháy trên sàn. Toạ độ cục bộ của visual, một mesh.
static func _wreck_node(s: Ship, side: int, i: int, nm: String) -> MeshInstance3D:
	var m: Vector3 = s._muzzles(side)[i]
	var sx := -1.0 if side == 0 else 1.0
	var hx := absf(m.x) - 0.75
	var z := m.z
	var yd := _gun_floor(s, side, i)
	var bed := yd + 0.24
	var g := ShipBuilder.Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = side * 1000 + i * 37 + 11
	# Vệt cháy: đa giác méo trên sàn, bám theo độ cong boong.
	var cx := (hx - 0.95) * sx
	var seg := 12
	var ctr := Vector3(cx, _floor_at(s, yd, cx, z) + 0.025, z)
	var pts: Array = []
	for k in seg:
		var a := TAU * k / seg
		var r := rng.randf_range(0.75, 1.15)
		var px := cx + cos(a) * r * 0.95
		var pz := z + sin(a) * r * 0.85
		# Không tràn ra ngoài mạn.
		if absf(px) > hx - 0.05:
			px = signf(px) * (hx - 0.05)
		pts.append(Vector3(px, _floor_at(s, yd, px, pz) + 0.025, pz))
	for k in seg:
		g.tri(ctr, pts[k], pts[(k + 1) % seg], SOOT)
	# Bệ gãy làm hai nửa: nửa ngoài sụp xuống, nửa trong chổng lên.
	g.box(Vector3((hx - 0.70) * sx, bed - 0.06, z + 0.02), Vector3(0.55, 0.14, 0.60), CHAR, Basis(Vector3.BACK, deg_to_rad(-14.0 * sx)))
	g.box(Vector3((hx - 1.25) * sx, bed + 0.02, z - 0.03), Vector3(0.55, 0.14, 0.60), CHAR.lightened(0.06), Basis(Vector3.BACK, deg_to_rad(18.0 * sx)) * Basis(Vector3.UP, 0.12))
	for sz: float in [1.0, -1.0]:
		g.box(Vector3((hx - 1.05) * sx, bed + 0.17, z + 0.25 * sz), Vector3(0.90, 0.28, 0.12), CHAR, Basis(Vector3.RIGHT, deg_to_rad(10.0 * sz)) * Basis(Vector3.BACK, deg_to_rad(rng.randf_range(-12.0, 12.0))))
	# Một bánh xe văng nằm nghiêng trên sàn.
	var wp := Vector3((hx - 1.7) * sx, 0.0, z + 0.62)
	wp.y = _floor_at(s, yd, wp.x, wp.z) + 0.06
	g.cyl(wp, wp + Vector3(0.0, 0.10, 0.0), 0.16, 0.16, CHAR.lightened(0.04), 8, true)
	# Mảnh gỗ vỡ.
	for k2 in 6:
		var a2 := rng.randf() * TAU
		var d2 := rng.randf_range(0.5, 1.2)
		var sp := Vector3(cx + cos(a2) * d2, 0.0, z + sin(a2) * d2)
		if absf(sp.x) > hx - 0.15:
			sp.x = signf(sp.x) * (hx - 0.15)
		sp.y = _floor_at(s, yd, sp.x, sp.z) + 0.03
		g.box(sp, Vector3(rng.randf_range(0.25, 0.5), 0.04, 0.06), CHAR.lightened(rng.randf() * 0.15), Basis(Vector3.UP, rng.randf() * TAU))
	var mi := g.node(nm, ShipBuilder._detail_mat(), false)
	return mi


static func _floor_at(s: Ship, yd: float, x: float, z: float) -> float:
	# Sàn tầng dưới phẳng; boong chính cong nhẹ theo mặt boong.
	var top := ShipLayout.floor_y(s.prof, x, z)
	return top if absf(top - yd) < 0.6 else yd


# ---------- Mỗi khung ----------

static func update(s: Ship, delta: float) -> void:
	if not s._smoke_guns.is_empty():
		_wreck_smoke(s, delta)
	if not s.crew_managed or not s.crew_spawned:
		return
	if s.sinking or s.boarded:
		for kind: String in s.repairs.keys():
			end_job(s, kind)
		return
	s.fire_t = maxf(0.0, s.fire_t - delta)
	s._rep_t -= delta
	var tick := s._rep_t <= 0.0
	if tick:
		s._rep_t = 0.5
		_plan(s)
	_work_hull(s, delta)
	_work_sail(s, delta)
	_work_gun(s, delta)


## Khẩu vừa hỏng bốc khói nhẹ một lúc (chỉ khi camera ở gần).
static func _wreck_smoke(s: Ship, delta: float) -> void:
	var cam := s.get_viewport().get_camera_3d()
	var near := cam != null and cam.global_position.distance_to(s.global_position) < 160.0
	for e: Dictionary in s._smoke_guns.duplicate():
		e.t = float(e.t) - delta
		e.fx = float(e.fx) - delta
		if float(e.t) <= 0.0:
			s._smoke_guns.erase(e)
			continue
		if near and float(e.fx) <= 0.0 and s.is_inside_tree():
			e.fx = 0.45
			var at: Vector3 = s.visual.global_transform * (e.pos as Vector3)
			var k := clampf(float(e.t) / SMOKE_TIME, 0.3, 1.0)
			FX.burst(s.get_parent(), at, Color(0.16, 0.15, 0.14, 0.55 * k), 2, Vector3.UP, 18.0, 0.5, 1.2, 1.8, 0.7, 1.6, Vector3(0, 0.6, 0))


# ---------- Việc sửa: lên kế hoạch, gọi người ----------

static func _plan(s: Ship) -> void:
	# Vá thân.
	var cap := s.max_hp * HULL_FLOOR
	if s.hp < cap - 0.5 and not s.repairs.has("hull"):
		if s._hull_left > 0.0 or _has(PATCH_GO, PATCH_SAT, 0):
			s._short.erase("hull")
			_open(s, "hull", _hull_job(s))
		else:
			_warn(s, "hull", "Hết gỗ / sắt trong kho: thuỷ thủ không vá được thân tàu.")
	elif s.hp >= cap - 0.001 and s.repairs.has("hull"):
		end_job(s, "hull")
	# Vá buồm.
	var masts := maxi(1, int(s.spec["masts"]))
	if s.sail_tear > 0.001 and not s.repairs.has("sail"):
		if s._sail_left > 0.0 or _has(0, 0, SAIL_VAI * masts):
			s._short.erase("sail")
			_open(s, "sail", _sail_job(s))
		else:
			_warn(s, "sail", "Hết vải trong kho: không vá được buồm.")
	# Sửa pháo: chỉ ngừng khi đang bị bắn. Chuông còn đổ (địch ở gần, chưa bấm V thôi) thì người dự bị và tổ pháo
	# hết việc vẫn sửa, chậm một nửa (trước đây chặn hẳn theo báo động nên gần như không bao giờ sửa được).
	if s.fire_t > 0.0:
		if s.repairs.has("gun"):
			end_job(s, "gun")
	elif not s.repairs.has("gun"):
		for side in 2:
			for i in s.gun_side.size():
				if s.repairs.has("gun") or not s.gun_broken[side][i]:
					continue
				var fx: Dictionary = s.gun_fix.get("%d:%d" % [side, i], {})
				if bool(fx.get("paid", false)) or _has(0, GUN_SAT, 0):
					s._short.erase("gun")
					_open(s, "gun", _gun_job(s, side, i))
				else:
					_warn(s, "gun", "Hết sắt trong kho: thuỷ thủ không sửa được pháo hỏng.")
	for kind: String in s.repairs.keys():
		_staff(s, s.repairs[kind])


static func _warn(s: Ship, kind: String, text: String) -> void:
	if s._short.has(kind):
		return
	s._short[kind] = true
	Game.say(text)


static func _has(go: int, sat: int, vai: int) -> bool:
	return int(Game.res.get("go", 0)) >= go and int(Game.res.get("sat", 0)) >= sat and int(Game.res.get("vai", 0)) >= vai


static func _pay(go: int, sat: int, vai: int) -> bool:
	if not _has(go, sat, vai):
		return false
	Game.res["go"] = int(Game.res.get("go", 0)) - go
	Game.res["sat"] = int(Game.res.get("sat", 0)) - sat
	Game.res["vai"] = int(Game.res.get("vai", 0)) - vai
	return true


## AT2.7: việc sửa ăn vào kho thì phải thấy. Miếng đầu báo lấy gì, xong việc báo tốn tổng bao nhiêu.
static func _bill(job: Dictionary, what: String, go: int, sat: int, vai: int) -> void:
	var b: Array = job.get("bill", [0, 0, 0])
	var first := not job.has("bill")
	job["bill"] = [int(b[0]) + go, int(b[1]) + sat, int(b[2]) + vai]
	if first:
		Game.say(Loc.t("%s: lấy %s trong kho (còn %s).") % [Loc.t(what), _mats([go, sat, vai]), _mats([int(Game.res["go"]) if go > 0 else 0, int(Game.res["sat"]) if sat > 0 else 0, int(Game.res["vai"]) if vai > 0 else 0], true)])


static func _total(job: Dictionary) -> String:
	return " " + Loc.t("Tốn %s.") % _mats(job["bill"]) if job.has("bill") else ""


static func _mats(n: Array, zero := false) -> String:
	var out: Array = []
	var ids := ["go", "sat", "vai"]
	for i in 3:
		if int(n[i]) > 0:
			out.append("%d %s" % [int(n[i]), Economy.res_name(ids[i]).to_lower()])
	return ", ".join(out) if not out.is_empty() else ("0" if zero else "")


static func _open(s: Ship, kind: String, job: Dictionary) -> void:
	if (job.spots as Array).is_empty():
		return
	job["job"] = kind
	job["type"] = "repair"
	s.repairs[kind] = job


static func end_job(s: Ship, kind: String) -> void:
	if not s.repairs.has(kind):
		return
	var job: Dictionary = s.repairs[kind]
	job["done"] = true
	s.repairs.erase(kind)


static func workers(s: Ship, job: Dictionary) -> Array:
	return s.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.alive and c.ship == s and is_same(c.dc, job))


## Số người đang thực sự làm (đã mang vật liệu tới chỗ).
static func _working(s: Ship, job: Dictionary) -> int:
	var n := 0
	for c: Variant in workers(s, job):
		if c.repair_working():
			n += 1
	return n


## Ai được rút đi sửa: lúc yên thì người dự bị rồi pháo thủ; lúc báo động chỉ người dự bị và tổ pháo đã mất cả hai khẩu.
static func _may_take(s: Ship, c: Variant) -> bool:
	if not is_instance_valid(c) or not c.alive or c.ship != s or c.shooter or c.muster or str(c.state) != "idle" or str(c.job) != "station":
		return false
	var kind := str(c.station.get("kind", ""))
	if kind == "reserve":
		return true
	if kind != "gun":
		return false
	if not s.alarm:
		return true
	var g: int = c.station.gun
	return s.gun_broken[0][g] and s.gun_broken[1][g]


static func _staff(s: Ship, job: Dictionary) -> void:
	var gang := workers(s, job)
	# Báo động: pháo thủ về khẩu, chỉ người được phép ở lại làm.
	for c: Variant in gang.duplicate():
		if s.alarm and not _may_take(s, c) and str(c.station.get("kind", "")) != "reserve":
			c.drop_repair()
			gang.erase(c)
	var need: int = mini(int(job.need), (job.spots as Array).size())
	if gang.size() >= need:
		return
	var used := {}
	for c2: Variant in gang:
		used[int(c2.repair_k)] = true
	var picks: Array = []
	for c3: Variant in s.crew:
		if _may_take(s, c3) and c3.dc == null:
			picks.append(c3)
	# Sửa pháo: tổ của chính khẩu đó trước; còn lại: người dự bị trước.
	picks.sort_custom(func(a: Variant, b: Variant) -> bool: return _rank(job, a) < _rank(job, b))
	for c4: Variant in picks:
		if gang.size() >= need:
			break
		var k := 0
		while used.has(k):
			k += 1
		used[k] = true
		c4.go_repair(job, k)
		gang.append(c4)


static func _rank(job: Dictionary, c: Variant) -> int:
	var kind := str(c.station.get("kind", ""))
	if str(job.job) == "gun" and kind == "gun" and int(c.station.gun) == int(job.gun):
		return 0
	return 1 if kind == "reserve" else 2


# ---------- Chỗ làm ----------

## Chỗ lấy vật liệu: kho dưới hầm (không có kho thì tầng hầm thấp nhất); null nếu không tìm được chỗ đứng.
static func _fetch_spot(s: Ship) -> Variant:
	var p := s.prof
	var deck_ob: Array = s.obstacles
	var hold_ob: Array = s.built.get("obstacles_hold", [])
	var rooms: Array = ShipLayout.rooms(p).filter(func(r: Dictionary) -> bool: return str(r.kind) == "kho")
	if rooms.is_empty():
		rooms = ShipLayout.rooms(p).duplicate()
		rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.level) > int(b.level))
	for r: Dictionary in rooms:
		var y := ShipLayout.level_y(p, int(r.level))
		for f: float in [0.5, 0.35, 0.65, 0.2, 0.8]:
			var z: float = lerpf(float(r.z0) + 0.8, float(r.z1) - 0.8, f)
			for x: float in [0.6, -0.6, 1.1, -1.1, 0.0]:
				var at := Vector3(x, y, z)
				if Crew._standable(p, deck_ob, hold_ob, at) and Crew._reachable(p, deck_ob, hold_ob, at):
					return at
	return null


static func _hull_job(s: Ship) -> Dictionary:
	var p := s.prof
	var deck_ob: Array = s.obstacles
	var hold_ob: Array = s.built.get("obstacles_hold", [])
	var hit: Vector3 = s._last_hit if s._last_hit != Vector3.INF else Vector3(s.half_beam, 0.5, ShipLayout.z_of(p, 0.45))
	var side := 1.0 if hit.x >= 0.0 else -1.0
	var z := clampf(hit.z, ShipLayout.z_of(p, 0.2), ShipLayout.z_of(p, 0.75))
	var spots: Array = []
	# Trúng thấp (dưới mép boong) thì vá từ trong khoang tầng 1; trúng cao thì vá trên boong cạnh lan can.
	var low := int(p.n) >= 1 and hit.y < ShipBuilder.deck_y(p, ShipLayout.t_of(p, z)) - 0.3
	var face := Vector3.ZERO
	for pass_i in 2:
		var lv := 1 if (low and pass_i == 0) else 0
		if lv == 1:
			var r := ShipLayout.level_range(p, 1)
			z = clampf(z, r.x + 1.0, r.y - 1.0)
		for dz: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, 3.2, -3.2, 4.0, -4.0]:
			if spots.size() >= HULL_HANDS:
				break
			var zz := z + dz
			var w := ShipLayout.hold_half_width(p, zz, 1) if lv == 1 else ShipLayout.deck_half_width(p, zz)
			for inset: float in [0.7, 1.1, 1.5]:
				var x := side * (w - inset)
				var at := Vector3(x, ShipLayout.level_y(p, 1) if lv == 1 else ShipLayout.floor_y(p, x, zz), zz)
				if not Crew._standable(p, deck_ob, hold_ob, at):
					continue
				if lv == 1 and not Crew._reachable(p, deck_ob, hold_ob, at):
					continue
				if spots.any(func(q: Array) -> bool: return (q[0] as Vector3).distance_to(at) < 0.6):
					continue
				face = Vector3(side * w, at.y + 0.6, z)
				spots.append([at, Vector3(side * (w + 1.0), at.y + 0.6, zz)])
				break
		if not spots.is_empty():
			break
	return {"pos": face, "spots": spots, "fetch": _fetch_spot(s), "need": HULL_HANDS}


static func _sail_job(s: Ship) -> Dictionary:
	var spots: Array = []
	var p := s.prof
	for st: Dictionary in s.get_meta("stations", []):
		if str(st.kind) == "sail":
			var mz := _nearest_mast(s, (st.pos as Vector3).z)
			spots.append([st.pos, Vector3(0.0, (st.pos as Vector3).y + 1.0, mz)])
	for sp: Dictionary in s.get_meta("spots", []):
		if str(sp.act) == "repair":
			spots.append([sp.pos, Vector3(0.0, (sp.pos as Vector3).y + 1.0, _nearest_mast(s, (sp.pos as Vector3).z))])
	var masts := maxi(1, int(s.spec["masts"]))
	return {"pos": Vector3(0, ShipLayout.floor_y(p, 0.0, ShipLayout.z_of(p, 0.5)), ShipLayout.z_of(p, 0.5)), "spots": spots,
		"fetch": _fetch_spot(s), "need": mini(SAIL_HANDS, masts + 1)}


static func _nearest_mast(s: Ship, z: float) -> float:
	var best := z
	var bd := INF
	for m: Dictionary in s.mast_list:
		if absf(float(m.z) - z) < bd:
			bd = absf(float(m.z) - z)
			best = float(m.z)
	return best


static func _gun_job(s: Ship, side: int, i: int) -> Dictionary:
	var spots: Array = []
	var m: Vector3 = s._muzzles(side)[i]
	for st: Dictionary in s.get_meta("stations", []):
		if str(st.kind) == "gun" and int(st.gun) == i:
			spots.append([st.pos if side == 0 else st.pos_r, m])
	return {"pos": m, "spots": spots, "fetch": _fetch_spot(s), "need": 2, "side": side, "gun": i}


# ---------- Tiến độ ----------

static func _rate(s: Ship) -> float:
	return s.work_rate * (1.0 + s.mate_repair) * (COMBAT_RATE if s.alarm else 1.0)


static func _work_hull(s: Ship, delta: float) -> void:
	if not s.repairs.has("hull"):
		return
	var job: Dictionary = s.repairs["hull"]
	var w := float(_working(s, job)) * _rate(s) * delta
	if w <= 0.0:
		return
	var cap := s.max_hp * HULL_FLOOR
	while w > 0.0 and s.hp < cap:
		if s._hull_left <= 0.0:
			if not _pay(PATCH_GO, PATCH_SAT, 0):
				end_job(s, "hull")
				_warn(s, "hull", "Hết gỗ / sắt trong kho: thuỷ thủ không vá được thân tàu.")
				return
			s._hull_left = PATCH_WORK
			_bill(job, "Vá thân tàu", PATCH_GO, PATCH_SAT, 0)
			s.patches_used += 1
		var use := minf(w, s._hull_left)
		s._hull_left -= use
		w -= use
		s.hp = minf(cap, s.hp + s.max_hp * HULL_PATCH * use / PATCH_WORK)
	if s.hp >= cap - 0.001:
		end_job(s, "hull")
		Game.say(Loc.t("Thuỷ thủ đã vá thân tàu tạm được 40%. Vào xưởng ở cảng để sửa hết.") + _total(job))


static func _work_sail(s: Ship, delta: float) -> void:
	if not s.repairs.has("sail"):
		return
	var job: Dictionary = s.repairs["sail"]
	var w := float(_working(s, job)) * _rate(s) * delta
	if w <= 0.0:
		return
	var masts := maxi(1, int(s.spec["masts"]))
	while w > 0.0 and s.sail_tear > 0.0:
		if s._sail_left <= 0.0:
			if not _pay(0, 0, SAIL_VAI * masts):
				end_job(s, "sail")
				_warn(s, "sail", "Hết vải trong kho: không vá được buồm.")
				return
			s._sail_left = SAIL_WORK
			_bill(job, "Vá buồm", 0, 0, SAIL_VAI * masts)
		var use := minf(w, s._sail_left)
		s._sail_left -= use
		w -= use
		set_tear(s, s.sail_tear - SAIL_STEP * use / SAIL_WORK)
	if s.sail_tear <= 0.0:
		end_job(s, "sail")
		Game.say(Loc.t("Buồm đã vá lành.") + _total(job))


static func _work_gun(s: Ship, delta: float) -> void:
	if not s.repairs.has("gun"):
		return
	var job: Dictionary = s.repairs["gun"]
	var w := float(_working(s, job)) * _rate(s) * delta
	if w <= 0.0:
		return
	var key := "%d:%d" % [int(job.side), int(job.gun)]
	var fx: Dictionary = s.gun_fix.get(key, {"prog": 0.0, "paid": false})
	s.gun_fix[key] = fx
	if not bool(fx.paid):
		if not _pay(0, GUN_SAT, 0):
			end_job(s, "gun")
			_warn(s, "gun", "Hết sắt trong kho: thuỷ thủ không sửa được pháo hỏng.")
			return
		fx.paid = true
		_bill(job, "Sửa pháo", 0, GUN_SAT, 0)
	fx.prog = float(fx.prog) + w
	if float(fx.prog) >= GUN_WORK:
		s.gun_fix.erase(key)
		end_job(s, "gun")
		s.fix_gun(int(job.side), int(job.gun))
		Game.say(Loc.t("Đã sửa xong khẩu pháo mạn %s.") % Loc.t("trái" if int(job.side) == 0 else "phải"))


# ---------- Cảng, HUD, lưu ----------

## Giá xưởng ở cảng: thân + pháo hỏng + buồm rách.
static func port_cost(s: Ship) -> int:
	var broken := 0
	for side in 2:
		for i in s.gun_side.size():
			if s.gun_broken[side][i]:
				broken += 1
	var masts := maxi(1, int(s.spec["masts"]))
	return int(ceil((s.max_hp - s.hp) * Economy.REPAIR_PER_HP)) + broken * GUN_FIX_GOLD + int(ceil(s.sail_tear * SAIL_FIX_GOLD * masts))


## Pháo hỏng đang tới đâu, hoặc vì sao chưa ai sửa ("" nếu không khẩu nào hỏng).
static func gun_note(s: Ship) -> String:
	var broken := 0
	for side in 2:
		for i in s.gun_side.size():
			if s.gun_broken[side][i]:
				broken += 1
	if broken == 0:
		return ""
	var head := Loc.t("Pháo hỏng %d") % broken
	if s.boarded:
		return head + ": " + Loc.t("chưa sửa, đang đánh giáp lá cà")
	var job: Dictionary = s.repairs.get("gun", {})
	if s.fire_t > 0.0:
		return head + ": " + Loc.t("chưa sửa, tàu đang bị bắn")
	if not job.is_empty():
		var fx: Dictionary = s.gun_fix.get("%d:%d" % [int(job.side), int(job.gun)], {})
		var pct := int(float(fx.get("prog", 0.0)) / GUN_WORK * 100.0)
		var side_name := Loc.t("trái" if int(job.side) == 0 else "phải")
		if _working(s, job) > 0:
			return head + ": " + Loc.t("đang sửa khẩu mạn %s %d%%%s") % [side_name, pct, Loc.t(" (chậm, đang báo động)") if s.alarm else ""]
		if not workers(s, job).is_empty():
			return head + ": " + Loc.t("thuỷ thủ đang mang sắt tới, mạn %s %d%%") % [side_name, pct]
		return head + ": " + Loc.t("chưa sửa, không còn ai rảnh")
	for side2 in 2:
		for i2 in s.gun_side.size():
			if s.gun_broken[side2][i2] and bool((s.gun_fix.get("%d:%d" % [side2, i2], {}) as Dictionary).get("paid", false)):
				return head + ": " + Loc.t("chưa sửa, không còn ai rảnh")
	if not _has(0, GUN_SAT, 0):
		return head + ": " + Loc.t("chưa sửa, thiếu sắt (cần %d, kho có %d)") % [GUN_SAT, int(Game.res.get("sat", 0))]
	return head + ": " + Loc.t("chưa sửa, không còn ai rảnh")


## Một dòng trạng thái cho bảng cầm lái: pháo còn dùng được mỗi mạn, buồm rách, đang vá gì.
static func status_text(s: Ship) -> String:
	var n := s.gun_side.size()
	var t := Loc.t("Pháo dùng được: trái %d/%d · phải %d/%d") % [s.guns_ready(0).y, n, s.guns_ready(1).y, n]
	if s.sail_tear > 0.005:
		t += "\n" + Loc.t("Buồm rách %d%% (tốc độ còn %d%%)") % [roundi(s.sail_tear * 100.0), roundi(speed_factor(s.sail_tear) * 100.0)]
	var doing: Array = []
	if s.repairs.has("hull"):
		doing.append(Loc.t("vá thân"))
	if s.repairs.has("sail"):
		doing.append(Loc.t("vá buồm"))
	if not doing.is_empty():
		t += "\n" + Loc.t("Thuỷ thủ đang: %s") % ", ".join(doing)
	var guns := gun_note(s)
	if guns != "":
		t += "\n" + guns
	return t


## Tàu người chơi vừa dựng: lấy lại buồm rách, pháo hỏng từ save.
static func load_from_game(s: Ship) -> void:
	set_tear(s, Game.sail_tear)
	# Sắt đã trả và công đã làm dở cho từng khẩu cũng vào save (dùng chung một từ điển).
	s.gun_fix = Game.gun_fix
	for key: Variant in Game.guns_broken:
		var parts := str(key).split(":")
		if parts.size() != 2:
			continue
		var side := int(parts[0])
		var i := int(parts[1])
		if side >= 0 and side < 2 and i >= 0 and i < s.gun_side.size():
			s.break_gun(side, i, false)
	_store_guns(s)


static func _store_guns(s: Ship) -> void:
	if not s.crew_managed:
		return
	var out: Array = []
	for side in 2:
		for i in s.gun_side.size():
			if s.gun_broken[side][i]:
				out.append("%d:%d" % [side, i])
	Game.guns_broken = out
