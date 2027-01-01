class_name Lurk
extends Node3D
## AN1: trà trộn trong phố và quanh trại.
##  - Đống rơm / xe chở rơm (F): chui vào nấp, không ai thấy. Đang nấp trong đống rơm thì kéo được lính đi sát vào trong
##    (scripts/silent_kill.gd, kind "rom"). Huýt sáo từ trong rơm vẫn được.
##  - Lẫn vào đám đông: tay không, đi thong thả hoặc đứng giữa vài người dân (hay ngồi ghế nghỉ) thì lính phải tới sát
##    mới nhận ra. Không cần bấm gì.
##  - Móc túi (F, từ phía sau, đang cúi hoặc đang lẫn trong đám đông): ai nhìn thấy là hô hoán như trộm nhà.
##  - Nghe lỏm (F, đứng gần nhóm đang nói chuyện): tin có thật, chung sổ với quán rượu (scripts/tavern.gd).
## Hợp đồng bám theo người đưa tin: scripts/tail_job.gd.

const PLAN_R := 420.0            # tàu / người tới gần mép đảo chừng này thì chọn chỗ đặt rơm
const HALF := {"dun": Vector2(1.25, 1.25), "xe": Vector2(0.95, 1.75)}
const IN_T := 0.6
const CROWD_R := 2.7
const CROWD_N := 2
const PICK_T := 1.15
const PICK_R := 1.25
const EAR_T := 6.0
const EAR_R := 3.8

var world: Node
var piles: Array = []            # {isl, kind, xf, inv, half, floor}
var tuck := {}                   # đang nấp: {p, out, from, t, in, hp, at, pull}
var blend := 0.0
var _planned := {}
var _busy := false
var _tick := 0.0
var _near_n := 0
var _pick := {}
var _ear := {}
var _t0 := 0


func _init(w: Node) -> void:
	world = w
	name = "Lurk"
	process_physics_priority = 11     # sau người chơi (10), trước SilentKill (12)


func _ch() -> PlayerCharacter:
	return world.get("character")


func _homes() -> Burglary:
	var h: Halls = world.get("halls")
	return h.homes if h != null else null


func _on_foot(ch: PlayerCharacter) -> bool:
	return ch != null and ch.active and ch.alive and ch.ship == null and ch.level == "land"


# ================= Đặt rơm =================

func _breathe() -> bool:
	if Time.get_ticks_usec() - _t0 > 2500:
		await get_tree().process_frame
		_t0 = Time.get_ticks_usec()
	return is_inside_tree()


func _crowd_of(isl: Island) -> Crowd:
	for cr_v: Variant in world.get("crowds"):
		if is_instance_valid(cr_v) and not (cr_v is HallCrowd) and (cr_v as Crowd).isl == isl:
			return cr_v
	return null


## Chọn chỗ và dựng rơm trên một đảo: một đống cạnh cổng mỗi trại, một đống trong sân; phố thì một xe một đống.
func plan(isl: Island) -> void:
	var id := isl.get_instance_id()
	if _planned.has(id) or isl.deferred:
		return
	var cr := _crowd_of(isl)
	if cr != null and not cr.ready_done:
		return
	_planned[id] = true
	_busy = true
	_t0 = Time.get_ticks_usec()
	var r := RandomNumberGenerator.new()
	r.seed = hash(str(isl.def.get("id", "")) + "rom")
	for camp: Dictionary in isl.camps:
		if not camp.has("gate_dir"):
			continue
		var c := _l2(isl, camp["pos"])
		var gd := Vector2((camp["gate_dir"] as Vector3).x, (camp["gate_dir"] as Vector3).z)
		var spots: Array = []
		for a: float in [0.24, -0.24, 0.30, -0.30, 0.38, -0.38, PI + 0.26, PI - 0.26, 0.5, -0.5]:
			spots.append(c + gd.rotated(a) * (Island.CAMP_R + 2.7))
		await _place_first(isl, null, "dun", spots, r)
		spots = []
		for rr: float in [8.6, 7.4, 6.2, 9.6, 5.2]:
			for i in 12:
				spots.append(c + gd.rotated(TAU * i / 12.0 + 0.4) * rr)
		await _place_first(isl, null, "dun", spots, r)
	if cr != null and cr.nodes.size() > 5:
		var tc: Vector2 = isl.walk_center if isl.walk_center != Vector2.ZERO else isl.town_center
		for kind: String in ["xe", "dun"]:
			var spots2: Array = []
			var a0 := r.randf() * TAU
			for rr2 in range(11, 46, 3):
				for i in 16:
					spots2.append(tc + Vector2.from_angle(a0 + TAU * i / 16.0) * float(rr2))
			await _place_first(isl, cr, kind, spots2, r)
	_busy = false


func _l2(isl: Island, g: Vector3) -> Vector2:
	return Vector2(g.x - isl.position.x, g.z - isl.position.z)


func _place_first(isl: Island, cr: Crowd, kind: String, spots: Array, r: RandomNumberGenerator) -> void:
	for p: Vector2 in spots:
		if not await _breathe():
			return
		for k in (2 if kind == "xe" else 1):
			var yaw := r.randf() * TAU if kind == "dun" else p.angle() + PI * 0.5 * k
			if _good(isl, cr, p, kind, yaw):
				_build(isl, kind, p, yaw, r.randi())
				return


func _good(isl: Island, cr: Crowd, p: Vector2, kind: String, yaw: float) -> bool:
	var rad := (HALF[kind] as Vector2).length() * (0.85 if kind == "dun" else 1.0)
	var h := isl.height_local(p.x, p.y)
	if h < 1.0 or not isl.clear_at(p, rad + (0.3 if cr != null else 1.0)):      # trong trại chừa chỗ cho camera và lối chui ra
		return false
	var tol := 0.42 if kind == "dun" else 0.16
	for k in 8:
		var q := p + Vector2.from_angle(TAU * k / 8.0) * rad
		if absf(isl.height_local(q.x, q.y) - h) > tol:
			return false
	for b: Dictionary in isl.bushes:
		if _l2(isl, b["pos"]).distance_to(p) < rad + float(b["radius"]) + 0.2:
			return false
	for e: Dictionary in piles:
		if e["isl"] == isl and _l2(isl, (e["xf"] as Transform3D).origin).distance_to(p) < 9.0:
			return false
	for camp: Dictionary in isl.camps:
		for g: Vector3 in camp["guards"]:
			if _l2(isl, g).distance_to(p) < rad + 0.7:
				return false
		for cs: Vector2 in camp.get("chest_spots", []):
			if cs.distance_to(p) < rad + 1.2:
				return false
		# Chừa lối giữa hai cổng.
		var c := _l2(isl, camp["pos"])
		var gd := Vector2((camp["gate_dir"] as Vector3).x, (camp["gate_dir"] as Vector3).z)
		if absf((p - c).dot(Vector2(-gd.y, gd.x))) < rad + 1.1 and (p - c).length() < Island.CAMP_R + 6.0:
			return false
	for tw: Dictionary in isl.towers:
		if _l2(isl, tw["base"]).distance_to(p) < rad + 1.4:
			return false
	for n: Node3D in isl.npcs:
		if is_instance_valid(n) and not (n is Crowd.Citizen) and _l2(isl, n.global_position).distance_to(p) < rad + 1.0:
			return false
	for q2: Vector2 in isl.walk_pts:
		if q2.distance_to(p) < rad + 0.6:
			return false
	var g3 := Vector3(isl.position.x + p.x, h, isl.position.z + p.y)
	if cr != null:
		# Đường dân đi: không đặt lên nút, không chắn đoạn nối hai nút.
		for i in cr.nodes.size():
			var a := cr.nodes[i] as Vector3
			var a2 := Vector2(a.x, a.z)
			var gp := Vector2(g3.x, g3.z)
			if a2.distance_to(gp) > 14.0:
				continue
			if a2.distance_to(gp) < rad + 0.6:
				return false
			for j: int in cr.links[i]:
				var b3 := cr.nodes[j] as Vector3
				if Geometry2D.get_closest_point_to_segment(gp, a2, Vector2(b3.x, b3.z)).distance_to(gp) < rad + 0.45:
					return false
		for c_v: Variant in cr.people + (cr.life.indoors if cr.life != null else []):
			if is_instance_valid(c_v) and (c_v as Crowd.Citizen).kind in ["talker", "buyer", "sitter"] \
					and Vector2((c_v as Node3D).global_position.x - g3.x, (c_v as Node3D).global_position.z - g3.z).length() < rad + 1.2:
				return false
		for so: Array in cr.solids:
			if Vector2((so[0] as Vector3).x - g3.x, (so[0] as Vector3).z - g3.z).length() < rad + float(so[1]) + 0.3:
				return false
	var st: Street = world.get("street")
	if st != null:
		for it: Dictionary in st.items:
			if (it["xf"] as Transform3D).origin.distance_to(g3) < rad + 3.0:
				return false
	var ml: Mainland = world.get("mainland")
	if ml != null and ml.road_at(g3.x, g3.z).x < Mainland.ROAD_W + rad + 0.3:
		return false
	for e2: Dictionary in (world.get("halls") as Halls).places:
		if e2["isl"] == isl:
			var l: Vector3 = (e2["inv"] as Transform3D) * g3
			var pl: Rect2 = e2["plat"]
			if absf(l.x) < 3.4 and l.z > pl.position.y and l.z < pl.end.y + 9.0:
				return false
	# Không nằm trong khối va chạm nào khác (nhà, thềm, tường rào).
	var box := BoxShape3D.new()
	var hf: Vector2 = HALF[kind]
	box.size = Vector3(hf.x * 2.0 + 0.3, 1.2, hf.y * 2.0 + 0.3)
	var q3 := PhysicsShapeQueryParameters3D.new()
	q3.shape = box
	q3.transform = Transform3D(Basis(Vector3.UP, yaw), g3 + Vector3(0, 1.25, 0))
	q3.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q3, 1).is_empty()


func _build(isl: Island, kind: String, p: Vector2, yaw: float, seed_: int) -> Dictionary:
	var root := Node3D.new()
	root.name = "Rom_%s_%d" % [str(isl.def.get("id", "")), piles.size()]
	add_child(root)
	root.global_transform = isl.global_transform
	var lp := Vector3(p.x, isl.height_local(p.x, p.y), p.y)
	var kit := OutpostKit.new().setup(isl, root, func(at: Vector2) -> float: return isl.height_local(at.x, at.y), lp, seed_)
	isl.tag("rom")
	if kind == "dun":
		hay_pile(kit, p, yaw)
	else:
		hay_wagon(kit, p, yaw)
	kit.flush("Rom")
	var xf := isl.global_transform * Transform3D(Basis(Vector3.UP, yaw), lp)
	var e := {"isl": isl, "kind": kind, "xf": xf, "inv": xf.affine_inverse(), "half": HALF[kind], "floor": 0.0 if kind == "dun" else 0.82}
	piles.append(e)
	return e


# ---------- Hình ----------

static func m_hay(i := 0) -> Material:
	return GeoKit.mat("thatch", [Color(1.12, 1.0, 0.66), Color(1.02, 0.90, 0.58), Color(1.22, 1.08, 0.74)][i % 3], 0.7)


static var _shapes := {}         # khoá -> [mảng khối, [mảng cọng theo màu]]


## Khối rơm: mặt tròn xoay gồ ghề theo nhiễu, phủ cọng rơm chĩa xuống như chất tay. kind "dun" (đống trên đất) / "xe".
## Đơn vị: bán kính 1, cao 1. Cọng dài tính theo mét nên truyền luôn cỡ thật.
static func _shape(kind: String, v: int, size: Vector3) -> Array:
	var key := "%s%d_%.2f_%.2f_%.2f" % [kind, v, size.x, size.y, size.z]
	if _shapes.has(key):
		return _shapes[key]
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	var nz := FastNoiseLite.new()
	nz.seed = r.randi()
	nz.frequency = 0.55
	nz.fractal_octaves = 3
	const SEG := 40
	const ROW := 16
	var at := func(iu: int, iv: int) -> Vector3:
		var t := float(iv) / ROW
		var a := TAU * (iu % SEG) / SEG
		var h: float
		var rr: float
		if kind == "dun":
			# Chân xoè, thân thon dần, chóp tù: đống rơm phơi ngoài đồng.
			h = t
			rr = 1.06 * pow(1.0 - pow(t, 1.55), 0.62) + 0.10 * maxf(0.0, 1.0 - t * 5.0)
		else:
			h = sin(t * PI * 0.5)
			rr = pow(cos(t * PI * 0.5), 0.55) * (0.90 + 0.14 * sin(minf(1.0, t * 2.4) * PI * 0.5))
		var d := Vector3(cos(a), 0, sin(a))
		if kind == "xe":
			# Mặt bằng gần chữ nhật cho đầy thùng xe.
			d /= pow(pow(absf(d.x), 4.0) + pow(absf(d.z), 4.0), 0.25)
			d *= 0.93
		var n1 := nz.get_noise_3d(d.x * 2.2, h * 2.6, d.z * 2.2)
		var n2 := nz.get_noise_3d(d.x * 8.0 + 40.0, h * 7.0, d.z * 8.0)
		var k := 1.0 + n1 * 0.26 + n2 * 0.10
		return Vector3(d.x * rr * k * size.x, (h + n1 * 0.10 * t) * size.y, d.z * rr * k * size.z)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uv := PackedVector2Array()
	var pt: Array = []
	var nm: Array = []
	for iv in ROW + 1:
		var row: Array = []
		for iu in SEG:
			row.append(at.call(iu, iv))
		pt.append(row)
	for iv in ROW + 1:
		var row2: Array = []
		for iu in SEG:
			var du: Vector3 = (pt[iv][(iu + 1) % SEG] as Vector3) - (pt[iv][(iu + SEG - 1) % SEG] as Vector3)
			var dv: Vector3 = (pt[mini(iv + 1, ROW)][iu] as Vector3) - (pt[maxi(iv - 1, 0)][iu] as Vector3)
			var n := dv.cross(du)
			row2.append(n.normalized() if n.length() > 1e-6 and iv < ROW else Vector3.UP)
		nm.append(row2)
	for iv in ROW:
		for iu in SEG:
			var u2 := (iu + 1) % SEG
			for q: Array in [[iv, iu, 0], [iv, u2, 1], [iv + 1, u2, 1], [iv, iu, 0], [iv + 1, u2, 1], [iv + 1, iu, 0]]:
				vs.append(pt[q[0]][q[1]])
				ns.append(nm[q[0]][q[1]])
				uv.append(Vector2(float(iu + int(q[2])) / SEG * 4.0, float(q[0]) / ROW * 1.6))
	# Cọng rơm: dải mỏng hai mặt, gốc nằm trong khối, ngọn chĩa ra và rũ xuống.
	var tufts: Array = []
	var each := 260 if kind == "dun" else 330
	for m in 3:
		var tv := PackedVector3Array()
		var tn := PackedVector3Array()
		var tu := PackedVector2Array()
		for i in each:
			var iv2 := int(pow(r.randf(), 1.25) * (ROW - 0.5))
			var iu3 := r.randi() % SEG
			var p0: Vector3 = (pt[iv2][iu3] as Vector3).lerp(pt[mini(iv2 + 1, ROW)][(iu3 + 1) % SEG], r.randf())
			var n0: Vector3 = nm[iv2][iu3]
			var side := n0.cross(Vector3.UP)
			side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU)
			var down := side.cross(n0).normalized()
			if down.y > 0.0:
				down = -down
			var dir := (down * r.randf_range(0.35, 1.0) + n0 * r.randf_range(0.10, 0.55) + side * r.randf_range(-0.75, 0.75)).normalized()
			var ln := r.randf_range(0.16, 0.44)
			var w := n0.cross(dir).normalized() * r.randf_range(0.005, 0.011)
			var a0 := p0 - n0 * 0.03
			var a1 := a0 + dir * ln
			var u0 := r.randf()
			for c: Array in [[a0 - w, 0.0], [a1 + w, 1.0], [a0 + w, 0.0], [a0 - w, 0.0], [a1 - w, 1.0], [a1 + w, 1.0],
					[a0 - w, 0.0], [a0 + w, 0.0], [a1 + w, 1.0], [a0 - w, 0.0], [a1 + w, 1.0], [a1 - w, 1.0]]:
				tv.append(c[0])
				tn.append(n0)
				tu.append(Vector2(u0, float(c[1]) * 0.3))
		tufts.append([tv, tn, tu])
	_shapes[key] = [[vs, ns, uv], tufts]
	return _shapes[key]


## Đặt một khối rơm vào kit (dùng chung với nông trại, cối xay ven đường).
static func hay_shape(kit: OutpostKit, base: Vector3, yaw: float, size: Vector3, kind := "dun") -> void:
	var sh := _shape(kind, absi(kit.rng.randi()) % 3, size)
	var xf := Transform3D(Basis(Vector3.UP, yaw), base)
	TownProps.put(kit.bt, m_hay(), sh[0], xf)
	for i in 3:
		TownProps.put(kit.sm, m_hay(i), sh[1][i], xf)


## Rơm vãi trên mặt đất quanh p.
static func scatter(kit: OutpostKit, at: Vector2, r0: float, r1: float, n: int) -> void:
	for i in n:
		var q := at + Vector2.from_angle(kit.rng.randf() * TAU) * kit.rng.randf_range(r0, r1)
		var d := Vector2.from_angle(kit.rng.randf() * TAU) * kit.rng.randf_range(0.08, 0.19)
		kit.sm.cyl(m_hay(i), kit.p3(q - d, 0.012), kit.p3(q + d, 0.012), 0.006, 0.005, 3, false)


## Đống rơm chất tay ngoài trời, có chĩa ba cắm bên.
static func hay_pile(kit: OutpostKit, at: Vector2, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var base := kit.p3(at, -0.22)
	hay_shape(kit, base, yaw, Vector3(1.28, 2.05, 1.22))
	for i in 3:
		var a := TAU * i / 3.0 + kit.rng.randf_range(-0.5, 0.5)
		var s := kit.rng.randf_range(0.9, 1.2)
		hay_shape(kit, kit.p3(at + Vector2.from_angle(a) * 0.98, -0.10), a, Vector3(0.46 * s, 0.42 * s, 0.40 * s))
	scatter(kit, at, 1.25, 2.3, 60)
	# Chĩa ba cắm nghiêng bên hông.
	var f0 := base + bs * Vector3(0.45, 1.20, 0.52)
	var up := (bs * Vector3(0.30, 1.0, 0.36)).normalized()
	kit.bt.cyl(OutpostKit.m_timber(), f0, f0 + up * 1.35, 0.018, 0.016, 7)
	kit.isl._collide_cyl(kit.p3(at, -0.2), 1.12, 1.6)


## Xe bốn bánh thành thang chở rơm (kiểu châu Âu). Rơm phủ kín thùng, người chui vào từ bên hông.
static func hay_wagon(kit: OutpostKit, at: Vector2, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var base := kit.p3(at)
	var tim := OutpostKit.m_timber()
	kit._bx(kit.bt, OutpostKit.m_plank(), base, bs, Vector3(0, 0.74, 0), Vector3(1.30, 0.08, 3.10))
	for s: float in [-1.0, 1.0]:
		kit._bx(kit.bt, tim, base, bs, Vector3(s * 0.42, 0.64, 0), Vector3(0.10, 0.12, 3.20))
		# Thành thang nghiêng ra ngoài: hai thanh dọc, các nan đứng.
		for y: float in [0.0, 1.0]:
			kit.bt.beam(tim, base + bs * Vector3(s * lerpf(0.66, 0.90, y), 0.80 + 0.62 * y, -1.62), base + bs * Vector3(s * lerpf(0.66, 0.90, y), 0.80 + 0.62 * y, 1.62), 0.07, 0.07)
		for i in 7:
			var z := lerpf(-1.5, 1.5, i / 6.0)
			kit.bt.cyl(tim, base + bs * Vector3(s * 0.66, 0.80, z), base + bs * Vector3(s * 0.91, 1.46, z), 0.022, 0.022, 6)
		for zc: float in [-1.05, 1.08]:
			var rr := 0.46 if zc < 0.0 else 0.54
			var c := base + bs * Vector3(s * 0.80, rr + 0.02, zc)
			for k in 16:
				var a := TAU * k / 16.0
				var b := TAU * (k + 1) / 16.0
				kit.bt.beam(tim, c + bs * Vector3(0, sin(a), cos(a)) * (rr - 0.04), c + bs * Vector3(0, sin(b), cos(b)) * (rr - 0.04), 0.08, 0.08)
			for k in 5:
				var d := bs * Vector3(0, sin(PI * k / 5.0), cos(PI * k / 5.0)) * (rr - 0.06)
				kit.sm.cyl(OutpostKit.m_plank(), c - d, c + d, 0.026, 0.026, 6)
			kit.bt.cyl(tim, c - bs * Vector3(0.09, 0, 0), c + bs * Vector3(0.09, 0, 0), 0.085, 0.085, 10)
	for zc2: float in [-1.05, 1.08]:
		kit.bt.cyl(tim, base + bs * Vector3(-0.84, 0.48 if zc2 < 0.0 else 0.56, zc2), base + bs * Vector3(0.84, 0.48 if zc2 < 0.0 else 0.56, zc2), 0.045, 0.045, 8)
	# Càng xe gác xuống đất.
	kit.bt.beam(tim, base + bs * Vector3(0, 0.55, -1.55), base + bs * Vector3(0, 0.05, -3.30), 0.09, 0.09)
	hay_shape(kit, base + Vector3(0, 0.76, 0), yaw, Vector3(0.80, 1.42, 1.60), "xe")
	scatter(kit, at, 0.9, 2.4, 44)
	kit.isl._collide_box(base + Vector3(0, 1.0, 0), Vector3(1.75, 2.0, 3.30), yaw)


# ================= Nấp trong rơm =================

## Từ tâm đống rơm ra mép theo hướng ngang dir (toàn cục): cách bao xa.
func _edge(e: Dictionary, dir: Vector3) -> float:
	var d := (e["inv"] as Transform3D).basis * dir
	var hf: Vector2 = e["half"]
	if str(e["kind"]) == "dun":
		return hf.x
	return minf(hf.x / maxf(absf(d.x), 0.001), hf.y / maxf(absf(d.z), 0.001))


func gap(e: Dictionary, p: Vector3) -> float:
	var to := (p - (e["xf"] as Transform3D).origin) * Vector3(1, 0, 1)
	return to.length() - _edge(e, to.normalized())


func _spot_out(e: Dictionary, dir: Vector3, off := 0.55) -> Vector3:
	var c := (e["xf"] as Transform3D).origin
	var q := c + dir * (_edge(e, dir) + off)
	q.y = float(world.call("terrain_height", q))
	return q


## Có kẻ đang đánh nhau với mình nhìn thấy mình ngay lúc này không.
func _watched() -> bool:
	var ch := _ch()
	for f_v: Variant in world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter:
			var f := f_v as Fighter
			if f.alive and f.team == "enemy" and f.ship == null and f.state == "combat" and f.global_position.distance_to(ch.global_position) < 28.0 \
					and bool(world.call("line_clear", f.global_position + Vector3(0, 1.6, 0), ch.global_position + Vector3(0, 1.0, 0))) \
					and not bool(world.call("_solid_between", f.global_position + Vector3(0, 1.6, 0), ch.global_position + Vector3(0, 1.2, 0))):
				return true
	return false


func enter(e: Dictionary) -> bool:
	var ch := _ch()
	if not _on_foot(ch) or not tuck.is_empty() or ch._act_t > 0.0 or ch.deed.on:
		return false
	if _watched():
		Game.say(tr("Chúng đang nhìn thấy bạn, chui vào lúc này vô ích. Cắt đuôi trước đã."))
		return false
	_stop_small()
	var c := (e["xf"] as Transform3D).origin
	tuck = {"p": e, "from": ch.global_position, "out": ch.global_position, "t": 0.0, "in": false, "hp": ch.hp, "at": c + Vector3(0, float(e["floor"]), 0), "pull": false}
	ch.tucked = true
	ch.crouching = true
	ch.armed = false
	ch.velocity = Vector3.ZERO
	ch.break_act()
	ch.human.set_weapon("none")
	ch.human.set_upper("", 0.0)
	var to := c - ch.global_position
	ch.yaw = atan2(to.x, to.z)
	Sfx.play("step_grass", ch.global_position, 0.0)
	return true


static var _straw: Mesh


## Rơm tung lên rồi rơi xuống.
func _puff(at: Vector3, n := 46) -> void:
	if _straw == null:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.012, 0.24, 0.008)
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.80, 0.66, 0.34)
		mt.roughness = 0.95
		bm.material = mt
		_straw = bm
	var p := CPUParticles3D.new()
	p.mesh = _straw
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = n
	p.lifetime = 1.15
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.55
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 1.4
	p.initial_velocity_max = 3.6
	p.gravity = Vector3(0, -6.5, 0)
	p.damping_min = 0.6
	p.damping_max = 1.6
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.8).timeout.connect(p.queue_free)
	Sfx.play("step_grass", at, 3.0)
	Sfx.play("step_grass", at, 0.0, 0.8)


func _go_in() -> void:
	var ch := _ch()
	tuck["in"] = true
	ch.visible = false
	ch.hidden = true
	ch.human.position = Vector3.ZERO
	var e: Dictionary = tuck["p"]
	_puff(ch.global_position + Vector3(0, 1.0, 0), 60)
	# Kẻ đang tìm mất dấu: lục quanh chỗ thấy cuối cùng rồi thôi.
	for f_v: Variant in world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter:
			var f := f_v as Fighter
			if f.alive and f.ship == null and f.team == "enemy" and f.state == "combat" and f.global_position.distance_to(ch.global_position) < 80.0:
				f.state = "search"
				f.set("_search_t", 0.0)
				f.set("_target", null)
	world.call("hint", "rom", tr("Trong rơm không ai thấy bạn. Lính đi sát đống rơm thì bấm F kéo vào; phím đi lại hoặc F để chui ra."))


## Chui ra về phía dir (ZERO = chỗ đã chui vào).
func leave(dir := Vector3.ZERO) -> void:
	if tuck.is_empty():
		return
	var ch := _ch()
	var e: Dictionary = tuck["p"]
	var was_in: bool = tuck["in"]
	var out: Vector3 = tuck["out"]
	tuck = {}
	if ch == null:
		return
	ch.tucked = false
	ch.hidden = false
	ch.visible = true
	ch.human.position = Vector3.ZERO
	if not was_in:
		return
	var c := (e["xf"] as Transform3D).origin
	if dir.length() > 0.1:
		for a: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
			var q := _spot_out(e, dir.normalized().rotated(Vector3.UP, a))
			var isl: Island = e["isl"]
			if absf(q.y - c.y) < 0.9 and isl.clear_at(_l2(isl, q), 0.35):
				out = q
				break
	ch.global_position = out + Vector3(0, 0.05, 0)
	ch.velocity = Vector3.ZERO
	var to := out - c
	ch.yaw = atan2(to.x, to.z)
	ch.human.rotation = Vector3(0, ch.yaw, 0)
	_puff(c + to.normalized() * _edge(e, to.normalized()) * 0.8 + Vector3(0, 0.8 + float(e["floor"]), 0), 40)


func _hold(delta: float) -> void:
	var ch := _ch()
	if ch == null or not ch.active or not ch.alive or ch.ship != null or ch.level != "land" or ch.global_position.distance_to((tuck["p"]["xf"] as Transform3D).origin) > 6.0:
		# Bị đưa đi chỗ khác (chết, nạp save, lên tàu): bỏ trạng thái, không kéo người về.
		tuck = {}
		if ch != null:
			ch.tucked = false
			ch.hidden = false
			ch.visible = true
		return
	tuck["t"] = float(tuck["t"]) + delta
	var t: float = tuck["t"]
	ch.velocity = Vector3.ZERO
	if not tuck["in"]:
		var u := clampf(t / IN_T, 0.0, 1.0)
		var q := (tuck["from"] as Vector3).lerp(tuck["at"], u * 0.72)
		q.y = lerpf((tuck["from"] as Vector3).y, (tuck["at"] as Vector3).y, smoothstep(0.1, 0.7, u)) + (sin(u * PI) * 0.75 if float(tuck["p"]["floor"]) > 0.1 else 0.0)
		ch.global_position = q
		ch.human.rotation = Vector3(0, ch.yaw, 0)
		if float(tuck["p"]["floor"]) > 0.1:
			ch.human.play(Human.A_JUMP, 0.1)
		else:
			ch.human.gait(Human.A_CROUCH_WALK, 2.2, 0.12)
		if ch.hp < float(tuck["hp"]) - 0.5:
			tuck["out"] = tuck["from"]
			leave()
			return
		if u >= 1.0:
			_go_in()
		return
	if tuck["pull"]:
		tuck["hp"] = ch.hp
		# Người đang bị kéo biến mất giữa chừng (đổi cảnh, bị dọn): thụt vào, không đứng kẹt ở mép.
		if not (world.get("silent") as SilentKill).flights.any(func(f: Dictionary) -> bool: return str(f["kind"]) == "rom"):
			pull_done()
		return
	ch.global_position = tuck["at"]
	if ch.hp < float(tuck["hp"]) - 0.5:
		leave()
		return
	tuck["hp"] = ch.hp
	if t > IN_T + 0.35 and not bool(world.call("ui_blocked")):
		var ix := Input.get_axis("move_left", "move_right")
		var iy := Input.get_axis("move_back", "move_fwd")
		if absf(ix) + absf(iy) > 0.5:
			var fwd := Vector3(-sin(ch.cam_yaw), 0, -cos(ch.cam_yaw))
			var rgt := Vector3(cos(ch.cam_yaw), 0, -sin(ch.cam_yaw))
			leave((rgt * ix + fwd * iy).normalized())


## Huýt sáo từ trong rơm: lính tới sát mép phía mình đã chui vào.
func lure_at() -> Vector3:
	var e: Dictionary = tuck["p"]
	var dir := (((tuck["out"] as Vector3) - (e["xf"] as Transform3D).origin) * Vector3(1, 0, 1)).normalized()
	return _spot_out(e, dir, 0.1)


## Lính đứng / đi sát đống rơm mình đang nấp (cả lính tuần trong phố). {} nếu không có.
func prey() -> Dictionary:
	if tuck.is_empty() or not tuck["in"] or tuck["pull"] or str(tuck["p"]["kind"]) != "dun":
		return {}
	var e: Dictionary = tuck["p"]
	var c := (e["xf"] as Transform3D).origin
	var best := {}
	var bd := 1.5
	var list: Array = []
	for f_v: Variant in world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter and (f_v as Fighter).ship == null and (world.get("silent") as SilentKill)._calm(f_v):
			list.append([f_v, null])
	for cr_v: Variant in world.get("crowds"):
		if is_instance_valid(cr_v) and not (cr_v is HallCrowd) and (cr_v as Crowd).visible:
			for c_v: Variant in (cr_v as Crowd).people:
				if is_instance_valid(c_v) and (c_v as Crowd.Citizen).kind == "guard" and not (c_v as Crowd.Citizen).dead:
					list.append([c_v, cr_v])
	for it: Array in list:
		var p := (it[0] as Node3D).global_position
		if absf(p.y - c.y) > 1.1:
			continue
		var g := gap(e, p)
		if g >= bd or g < -0.4:
			continue
		var dir := ((p - c) * Vector3(1, 0, 1)).normalized()
		if bool(world.call("_solid_between", c + dir * (_edge(e, dir) + 0.12) + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0))):
			continue
		bd = g
		best = {"f": it[0], "cr": it[1], "kind": "rom", "c": c, "text": tr("[F] hoặc chuột trái: Kéo vào đống rơm")}
	return best


## Thò người ra mép rơm về phía dir để túm. Trả chỗ người bị kéo sẽ nằm.
func reach_out(dir: Vector3) -> Vector3:
	var ch := _ch()
	var e: Dictionary = tuck["p"]
	var c := (e["xf"] as Transform3D).origin
	var perp := Vector3(dir.z, 0, -dir.x)
	tuck["pull"] = true
	ch.hidden = false
	ch.visible = true
	var at := c + dir * (_edge(e, dir) + 0.02) + perp * 0.42
	at.y = float(world.call("terrain_height", at))
	ch.global_position = at
	ch.yaw = atan2(dir.x, dir.z)
	ch.human.rotation = Vector3(0, ch.yaw, 0)
	ch.human.play(Human.A_CROUCH_IDLE, 0.0)
	_puff(at + Vector3(0, 0.9, 0), 40)
	var h := _homes()
	if h != null:
		h._crime = maxf(h._crime, 1.2)
		h.crime_why = tr("hạ lính cảng")
	return c - perp * 0.40


func pull_done() -> void:
	if tuck.is_empty():
		return
	var ch := _ch()
	tuck["pull"] = false
	ch.global_position = tuck["at"]
	ch.visible = false
	ch.hidden = true
	_puff((tuck["at"] as Vector3) + Vector3(0, 0.8, 0) + ((tuck["out"] as Vector3) - (tuck["at"] as Vector3)) * 0.5)


# ================= Lẫn vào đám đông =================

func _count_near(p: Vector3) -> int:
	var n := 0
	for cr_v: Variant in world.get("crowds"):
		if not is_instance_valid(cr_v) or not (cr_v as Crowd).visible or not (cr_v as Crowd).ready_done:
			continue
		for c_v: Variant in (cr_v as Crowd).people:
			if not is_instance_valid(c_v):
				continue
			var c := c_v as Crowd.Citizen
			if c.kind in ["guard", "kid", "tail"] or c.dead or c.flee_t > 0.0 or c.wary > 0.0 or not c.visible:
				continue
			var d := c.global_position - p
			if absf(d.y) < 1.2 and Vector2(d.x, d.z).length() < CROWD_R:
				n += 1
	return n


func _blend_step(dt: float) -> void:
	var ch := _ch()
	if ch == null:
		return
	var h := _homes()
	var calm := _on_foot(ch) and tuck.is_empty() and not ch.armed and not ch.aiming and not ch.blocking and not ch.crouching and not ch._sprinting \
			and not ch.rolling and ch._on_floor and (h == null or not h.guilty()) and _pick.is_empty()
	_near_n = 0
	if calm:
		var st: Street = world.get("street")
		if st != null and not st._sit.is_empty() and float(st._sit["k"]) >= 1.0:
			_near_n = 9
		else:
			_near_n = _count_near(ch.global_position)
	var want := 1.0 if _near_n >= CROWD_N else 0.0
	blend = move_toward(blend, want, dt / (1.2 if want > blend else 0.5))
	ch.blend = blend
	if blend >= 1.0 and Game.wanted_stars() >= 1:
		world.call("hint", "dam_dong", tr("Đang lẫn trong đám đông: lính phải tới sát mới nhận ra. Rút vũ khí hay chạy là lộ."))


# ================= Móc túi =================

func _mark_near() -> Dictionary:
	var ch := _ch()
	if not _on_foot(ch) or ch.armed or ch.aiming or not (ch.crouching or blend >= 0.9) or ch._act_t > 0.0:
		return {}
	var best := {}
	var bd := PICK_R
	for cr_v: Variant in world.get("crowds"):
		if not is_instance_valid(cr_v) or cr_v is HallCrowd or not (cr_v as Crowd).visible or not (cr_v as Crowd).ready_done:
			continue
		for c_v: Variant in (cr_v as Crowd).people:
			if not is_instance_valid(c_v):
				continue
			var c := c_v as Crowd.Citizen
			var to := ch.global_position - c.global_position
			if absf(to.y) > 0.8 or Vector2(to.x, to.z).length() >= bd:
				continue
			if c.kind in ["kid", "sitter", "tail"] or c.dead or c.flee_t > 0.0 or c.back or c.hit_t > 0.0 or c.wary > 0.0 or int(c.get_meta("picked", -1)) == int(Game.day_count):
				continue
			if _front(c, ch.global_position) > -0.35:
				continue
			bd = Vector2(to.x, to.z).length()
			best = {"c": c, "cr": cr_v, "d": bd}
	return best


## Cosin góc giữa hướng mặt của c và chỗ p: 1 = ngay trước mặt, -1 = sau lưng.
static func _front(c: Node3D, p: Vector3) -> float:
	var to := (p - c.global_position) * Vector3(1, 0, 1)
	return Vector3(sin(c.rotation.y), 0, cos(c.rotation.y)).dot(to.normalized())


func pick(m: Dictionary) -> void:
	var ch := _ch()
	if not _pick.is_empty() or not is_instance_valid(m["c"]):
		return
	_pick = {"c": m["c"], "cr": m["cr"], "t": 0.0}
	reach_in(ch, PICK_T)


## Tay phải chìa ra lần túi người đi trước, dur giây (dùng chung với scripts/plantation.gd).
static func reach_in(ch: PlayerCharacter, dur: float) -> void:
	ch.free_hands()
	ch.light = true
	var act: HumanAct = ch.human.acts()
	if act != null:
		var f := Vector3(0.10, -0.25, 0.96)
		var pm := Vector3(0.95, 0.0, 0.05)
		act.start({"name": "moc_tui", "dur": dur + 0.25, "in": 0.15, "out": 0.25, "kind": "deed",
			"R": [ActDefs.a(0.0), ActDefs.k(dur * 0.35, "c", Vector3(-0.12, 1.04, 0.46), f, pm, 0.25, true),
				ActDefs.k(dur * 0.68, "c", Vector3(-0.08, 1.00, 0.60), f, pm, 0.75, true),
				ActDefs.k(dur * 0.95, "c", Vector3(-0.22, 1.00, 0.24), f, pm, 0.95), ActDefs.a(dur + 0.25)],
			"spine": [[0.0, 0, 0, 0], [dur * 0.4, 0.20, 0.10, 0], [dur * 0.75, 0.24, 0.16, 0], [dur + 0.25, 0, 0, 0]]})


static func reach_done(ch: PlayerCharacter) -> void:
	if ch != null:
		ch.light = false
		ch.light_v = 0.0


func _drop_pick() -> void:
	_pick = {}
	reach_done(_ch())


func _pick_step(dt: float) -> void:
	if _pick.is_empty():
		return
	var ch := _ch()
	var c_v: Variant = _pick["c"]
	if not is_instance_valid(c_v) or not _on_foot(ch):
		_drop_pick()
		return
	var c := c_v as Crowd.Citizen
	var h := _homes()
	var to := (ch.global_position - c.global_position) * Vector3(1, 0, 1)
	if _front(c, ch.global_position) > 0.15:
		_drop_pick()
		ch.break_act()
		if h != null:
			h.crime_why = tr("móc túi")
			h.caught(c, _crowd_with(c))
		return
	if to.length() > PICK_R + 0.5 or c.dead or c.flee_t > 0.0 or ch.armed:
		_drop_pick()
		ch.break_act()
		return
	if h != null:
		h._crime = maxf(h._crime, 0.2)      # người khác nhìn thấy thì hô hoán (Burglary._witness)
		h.crime_why = tr("móc túi")
		h.unaware = c
	shadow(ch, c, dt)
	_pick["t"] = float(_pick["t"]) + dt
	if float(_pick["t"]) < PICK_T:
		return
	_drop_pick()
	c.set_meta("picked", int(Game.day_count))
	var r := RandomNumberGenerator.new()
	r.randomize()
	var g := r.randi_range(14, 34) if c.kind == "guard" else (r.randi_range(3, 9) if c.kind == "porter" else r.randi_range(5, 20))
	Game.add_gold(g)
	Sfx.play("coin", null, -8.0)
	if r.randf() < (0.22 if c.kind == "guard" else 0.10) and Gadgets.count("bang") < int(Gadgets.spec("bang").max):
		Game.kit["bang"] = Gadgets.count("bang") + 1
		Game.say(tr("Móc túi: %d vàng và một cuộn băng.") % g)
	else:
		Game.say(tr("Móc túi: %d vàng.") % g)


## Tự bám sát sau lưng cho tay chạm tới; người chơi bấm đi hướng khác thì vẫn rời ra được.
static func shadow(ch: PlayerCharacter, c: Node3D, dt: float) -> void:
	var f := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
	var want := (c.global_position - f * 0.64 - ch.global_position) * Vector3(1, 0, 1)
	var step := want.limit_length(2.5 * dt)
	if want.length() > 0.02:
		ch.move_and_collide(step)
	ch.light_v = lerpf(ch.light_v, step.length() / maxf(dt, 0.001), 0.2)
	ch.yaw = lerp_angle(ch.yaw, c.rotation.y, 1.0 - exp(-8.0 * dt))


func _crowd_with(c: Node3D) -> Crowd:
	for cr_v: Variant in world.get("crowds"):
		if is_instance_valid(cr_v) and (cr_v as Crowd).people.has(c):
			return cr_v
	return null


# ================= Nghe lỏm =================

func _group_near() -> Dictionary:
	var ch := _ch()
	if not _on_foot(ch) or ch.armed or not _ear.is_empty() or ch._act_t > 0.0:
		return {}
	var p := ch.global_position
	for cr_v: Variant in world.get("crowds"):
		if not is_instance_valid(cr_v) or cr_v is HallCrowd or not (cr_v as Crowd).visible or not (cr_v as Crowd).ready_done:
			continue
		var cr := cr_v as Crowd
		var by := {}
		for c_v: Variant in cr.people:
			if not is_instance_valid(c_v):
				continue
			var c := c_v as Crowd.Citizen
			if c.kind != "talker" or c.dead or c.flee_t > 0.0 or c.back or c.wary > 0.0 or c.global_position.distance_to(p) > EAR_R + 1.5:
				continue
			var ctr := c.spot + c.face
			var k := Vector2i(roundi(ctr.x), roundi(ctr.z))
			if not by.has(k):
				by[k] = [ctr, []]
			(by[k][1] as Array).append(c)
		for k: Vector2i in by:
			var ctr2: Vector3 = by[k][0]
			var d := Vector2(ctr2.x - p.x, ctr2.z - p.z).length()
			if (by[k][1] as Array).size() < 2 or d > EAR_R or absf(ctr2.y - p.y) > 1.5:
				continue
			var tb := 50 + absi(hash(k)) % 40
			if int((Tavern.ledger()["tin"] as Dictionary).get("%s:%d" % [str(cr.isl.def.get("id", "")), tb], -1)) == int(Game.day_count):
				continue
			return {"cr": cr, "ctr": ctr2, "tb": tb, "who": by[k][1], "d": d}
	return {}


func listen(g: Dictionary) -> void:
	_ear = g
	_ear["t"] = 0.0
	_ear["say"] = 0.0
	_ear["i"] = 0


func _ear_step(dt: float) -> void:
	if _ear.is_empty():
		return
	var ch := _ch()
	var ctr: Vector3 = _ear["ctr"]
	if not _on_foot(ch) or ch.armed or Vector2(ctr.x - ch.global_position.x, ctr.z - ch.global_position.z).length() > EAR_R + 0.7:
		_ear = {}
		return
	var who: Array = (_ear["who"] as Array).filter(func(c: Variant) -> bool: return is_instance_valid(c) and (c as Crowd.Citizen).flee_t <= 0.0 and not (c as Crowd.Citizen).dead)
	if who.size() < 2:
		_ear = {}
		return
	_ear["say"] = float(_ear["say"]) - dt
	if float(_ear["say"]) <= 0.0:
		# Thay phiên nhau nói.
		_ear["say"] = 1.7
		var i := int(_ear["i"])
		_ear["i"] = i + 1
		for j in who.size():
			var c := who[j] as Crowd.Citizen
			c.talk_t = 2.4
			c.human.play(Human.A_TALK if j == i % who.size() else Human.A_IDLE, 0.3)
	_ear["t"] = float(_ear["t"]) + dt
	if float(_ear["t"]) < EAR_T:
		return
	var e := _ear
	_ear = {}
	var inn: Tavern = (world.get("halls") as Halls).inn
	if inn == null or inn.overhear({"isl": (e["cr"] as Crowd).isl}, int(e["tb"])) == "":
		Tavern.ledger()["tin"]["%s:%d" % [str((e["cr"] as Crowd).isl.def.get("id", "")), int(e["tb"])]] = int(Game.day_count)
		Game.say(tr("Toàn chuyện giá cá với thời tiết, chẳng có gì đáng nghe."))


# ================= Mỗi khung hình, phím F =================

func _stop_small() -> void:
	_drop_pick()
	_ear = {}


func _physics_process(delta: float) -> void:
	if not tuck.is_empty():
		_hold(delta)
	_pick_step(delta)
	_ear_step(delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.15
	_blend_step(0.15)
	if not _busy:
		var at: Vector3 = world.call("focus_position")
		for isl: Island in world.get("islands"):
			if not _planned.has(isl.get_instance_id()) and not isl.deferred \
					and Vector2(isl.position.x - at.x, isl.position.z - at.z).length() < isl.radius + PLAN_R:
				plan(isl)
				break


func foot_options(p: Vector3) -> Array:
	if not tuck.is_empty():
		return [[-0.5, 9.0, {"type": "act", "text": tr("[F] Chui ra"), "call": leave}]] if tuck["in"] and not tuck["pull"] else []
	var out: Array = []
	for e: Dictionary in piles:
		var c := (e["xf"] as Transform3D).origin
		if absf(c.y - p.y) > 1.2 or absf(c.x - p.x) > 4.0 or absf(c.z - p.z) > 4.0:
			continue
		var g := gap(e, p)
		if g < 1.0:
			out.append([maxf(g, 0.0) + 0.5, 1.6, {"type": "act", "text": tr("[F] Nấp vào đống rơm") if str(e["kind"]) == "dun" else tr("[F] Nấp vào xe rơm"), "call": enter.bind(e)}])
	if _pick.is_empty():
		var m := _mark_near()
		if not m.is_empty():
			out.append([float(m["d"]) - 0.9, 1.3, {"type": "act", "text": tr("[F] Móc túi"), "call": pick.bind(m)}])
	var g2 := _group_near()
	if not g2.is_empty():
		# Người có tên đứng sát nhóm: quay mặt vào ai thì mời việc của người đó.
		var gc: float = world.call("face_cost", g2["ctr"])
		out.append([float(g2["d"]) + 0.2 + gc, 4.2 + gc, {"type": "act", "text": tr("[F] Nghe lỏm"), "call": listen.bind(g2)}])
	return out


## Dòng trạng thái dưới góc (hud.gd). Chỉ hiện lúc có ý nghĩa.
func state_line() -> String:
	if not tuck.is_empty():
		return tr("Đang nấp trong rơm") if tuck["in"] else ""
	if not _pick.is_empty():
		return tr("Đang lần túi · bám sát sau lưng")
	if not _ear.is_empty():
		return tr("Đang nghe lỏm · %d%%") % int(100.0 * float(_ear["t"]) / EAR_T)
	var tj: TailJob = world.get("tail")
	if tj != null and tj.state_line() != "":
		return tj.state_line()
	if blend >= 0.95 and (Game.wanted_stars() >= 1 or (tj != null and tj.running())):
		return tr("Đang lẫn trong đám đông")
	return ""
