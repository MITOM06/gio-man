class_name LayBody
extends RefCounted
## Người ngã nằm xuống không xuyên đồ, tường, lan can, bậc boong hay xác khác (23/12): biết trước dáng nằm của
## hoạt cảnh, thử các hướng ngã và chỗ xê dịch gần đó, lấy chỗ lấn ít nhất (thường là không lấn chút nào).

# Dáng nằm so với gốc người (mặt nhìn +Z), đo từ xương ở khung cuối hoạt cảnh: [vị trí, bán kính], theo thứ tự
# đầu, ngực, hông, gối trái / phải, bàn chân trái / phải, bàn tay trái / phải. Đổi thân người hay hoạt cảnh thì đo lại:
# GM_SCENE=noclip GM_PART=dang GM_DANG=1 (28/12: bảng cũ lệch 10-13 cm nên xác vẫn chồng nhau dù tính là không).
const DEAD := [
	[Vector3(-0.02, 0.25, -1.22), 0.13], [Vector3(0.01, 0.08, -0.81), 0.17], [Vector3(0.01, 0.06, -0.57), 0.17],
	[Vector3(0.21, 0.16, -0.17), 0.1], [Vector3(-0.29, 0.12, -0.20), 0.1], [Vector3(0.25, 0.07, 0.27), 0.07],
	[Vector3(-0.39, 0.06, 0.23), 0.07], [Vector3(0.39, 0.14, -1.30), 0.05], [Vector3(-0.51, 0.14, -1.48), 0.05],
]
const DOWN := [     # bị sức nổ hất ngã (u2/Hit_Knockback)
	[Vector3(0.02, 0.20, -0.92), 0.13], [Vector3(0.01, 0.09, -0.49), 0.17], [Vector3(0.0, 0.05, -0.24), 0.17],
	[Vector3(0.20, 0.09, 0.17), 0.1], [Vector3(-0.17, 0.17, 0.16), 0.1], [Vector3(0.29, 0.06, 0.60), 0.07],
	[Vector3(-0.19, 0.07, 0.59), 0.07], [Vector3(0.32, 0.10, -0.23), 0.05], [Vector3(-0.44, 0.13, -0.29), 0.05],
]
const OK := 0.04        # tổng lấn chừng này coi như không lấn
const STANDING_R := 0.17 # chỗ hai bàn chân của người đang đứng cạnh
const REACH := 4.8      # xét đồ / xác trong tầm này quanh người (tính cả chỗ xê dịch xa nhất)


## Chỗ và hướng để ngã: { pos, yaw, pts: [[điểm, r]], score }. Toạ độ cục bộ tàu (trên đất: toàn cục).
## extra(at, yaw) -> float: độ lấn tính thêm của nơi gọi (vd khối của đảo, bàn ghế quán, mép cầu tàu cho dân thị trấn).
static func find(world: Node, who: Node3D, ship: Ship, pos: Vector3, yaw: float, pose: Array, extra := Callable()) -> Dictionary:
	var near: Array = []      # vật đặc quanh đây (tàu)
	var bodies: Array = []    # điểm thân của những người đang nằm
	var lv := 0
	if ship != null:
		lv = ShipLayout.deck_of(ship.prof, pos)
		var list: Array = ship.obstacles if lv == 0 and not ShipLayout.in_cabin(ship.prof, pos) else ship.built.get("obstacles_hold", [])
		# Đồ vật lấy theo hình khối thật (kể cả gờ hầm thấp mà người đứng bước qua được), cột thì lấy vòng tròn.
		for a: Dictionary in ship.built.get("footprints", []):
			var lo: Vector3 = a.lo
			var hi: Vector3 = a.hi
			if int(a.l) != lv or hi.y < pos.y - 0.3 or lo.y > pos.y + 0.6:
				continue
			if Vector2(maxf(0.0, maxf(lo.x - pos.x, pos.x - hi.x)), maxf(0.0, maxf(lo.z - pos.z, pos.z - hi.z))).length() < REACH:
				near.append({"lo": lo, "hi": hi})
		for m: Dictionary in list:
			if m.has("hx") or int(m.get("level", lv)) != lv:
				continue
			var half := maxf(float(m.get("hx", 0.0)), float(m.get("hz", m.get("half", 0.0))))
			if Vector2(float(m.get("x", 0.0)) - pos.x, float(m.z) - pos.z).length() < REACH + half + float(m.get("r", 0.0)):
				near.append(m)
	for o_v: Variant in world.get("combatants"):
		if not is_instance_valid(o_v) or o_v == who or not (o_v is Node3D):
			continue
		if not (o_v as Node).has_meta("lay"):
			# Người đang đứng cạnh đó: đừng đổ trúng chân họ (AR1).
			if ship != null and (o_v is Fighter or o_v is PlayerCharacter) and o_v.get("ship") == ship and bool(o_v.get("alive")):
				var at0: Vector3 = o_v.call("space_pos")
				if at0.distance_to(pos) < 2.6:
					bodies.append([at0 + Vector3(0, 0.1, 0), STANDING_R])
			continue
		var o := o_v as Node3D
		if o.get("ship") != ship or (o.position if ship != null else o.global_position).distance_to(pos) > REACH + 1.0:
			continue
		bodies.append_array(o.get_meta("lay"))
	if ship == null:
		# Dân thường đang nằm trên đất (chết / gục, scripts/civilians.gd).
		for n_v: Variant in Civilians.lying:
			if is_instance_valid(n_v) and n_v != who and (n_v as Node3D).has_meta("lay") and (n_v as Node3D).global_position.distance_to(pos) <= REACH + 1.0:
				bodies.append_array((n_v as Node3D).get_meta("lay"))
	var y := pos.y
	if ship != null:
		y = ShipLayout.floor_y(ship.prof, pos.x, pos.z) if lv == 0 and not ShipLayout.in_cabin(ship.prof, pos) else pos.y
	var best := {}
	var tries := 0      # boong chật đầy người: thử đủ nhiều thì lấy chỗ đỡ nhất, không để khựng khung hình
	for k in 9:       # xê dịch 0 -> 2,8 m (xa dần; chỗ gần quá chật mới được xuống / lên bậc boong)
		var step_ok := 0.4 if k < 5 else 1.6
		for i in (1 if k == 0 else 8):
			var a := TAU * i / 8.0
			var at := Vector3(pos.x + cos(a) * 0.35 * k, y, pos.z + sin(a) * 0.35 * k)
			if ship == null:
				if k > 0:
					var th: float = world.call("terrain_height", at)
					if absf(pos.y - float(world.call("terrain_height", pos))) < 0.2:
						if th < -0.3 or absf(th - pos.y) > 0.6:
							continue
						at.y = th
					if _ray(who, pos + Vector3(0, 0.5, 0), at + Vector3(0, 0.5, 0)):
						continue
			elif lv == 0 and not ShipLayout.in_cabin(ship.prof, pos):
				at.y = ShipLayout.floor_y(ship.prof, at.x, at.z)
				if absf(at.y - y) > step_ok or ShipLayout.in_hole(ship.prof, at.x, at.z):
					continue
			for j in 16:
				var turn := (j + 1) / 2 * (1 if j % 2 == 1 else -1)
				var w := yaw + PI * 0.125 * turn
				tries += 1
				var s := _score(world, who, ship, lv, at, w, pose, near, bodies, float(best.get("score", INF)))
				if extra.is_valid() and (best.is_empty() or s < float(best.score)):
					s += float(extra.call(at, w))
				if best.is_empty() or s < float(best.score):
					best = {"pos": at, "yaw": w, "score": s}
					if s <= OK:
						break
			if _enough(best, tries):
				break
		if _enough(best, tries):
			break
	var pts: Array = []
	var b := Basis(Vector3.UP, float(best.yaw))
	for q: Array in pose:
		pts.append([(best.pos as Vector3) + b * (q[0] as Vector3), q[1]])
	# Thêm điểm giữa để người nằm sau không lọt vào khe giữa hai khớp.
	for e: Array in [[0, 1], [1, 2], [2, 3], [2, 4]]:
		pts.append([((pts[e[0]][0] as Vector3) + (pts[e[1]][0] as Vector3)) * 0.5, 0.13])
	best["pts"] = pts
	return best


static func _enough(best: Dictionary, tries: int) -> bool:
	if best.is_empty():
		return false
	var s := float(best.score)
	return s <= OK or (tries >= 160 and s < 0.2) or tries >= 320


static func _ray(who: Node3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return not who.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Tổng độ lấn của dáng nằm đặt tại at, hướng yaw. Vượt limit thì bỏ sớm.
static func _score(world: Node, who: Node3D, ship: Ship, lv: int, at: Vector3, yaw: float, pose: Array, near: Array,
		bodies: Array, limit: float) -> float:
	var b := Basis(Vector3.UP, yaw)
	var sum := 0.0
	for q: Array in pose:
		var p: Vector3 = at + b * (q[0] as Vector3)
		var r: float = q[1]
		var pt := Vector2(p.x, p.z)
		for m: Dictionary in near:
			if m.has("lo"):
				var lo: Vector3 = m.lo
				var hi: Vector3 = m.hi
				if hi.y > at.y + 0.04 and lo.y < p.y + r:
					var dx := maxf(lo.x - p.x, p.x - hi.x)
					var dz := maxf(lo.z - p.z, p.z - hi.z)
					var d := Vector2(maxf(dx, 0.0), maxf(dz, 0.0)).length() if maxf(dx, dz) > 0.0 else maxf(dx, dz)
					sum += maxf(0.0, r - d)
			else:
				var half := float(m.get("half", 0.0))
				var c := Vector2(float(m.get("x", 0.0)), clampf(pt.y, float(m.z) - half, float(m.z) + half))
				sum += maxf(0.0, r + float(m.r) + 0.05 - c.distance_to(pt))
		for o: Array in bodies:
			var d: Vector3 = p - (o[0] as Vector3)
			sum += maxf(0.0, r + float(o[1]) - d.length() - 0.05) * 0.6
		if ship != null:
			var prof: Dictionary = ship.prof
			if lv == 0 and not ShipLayout.in_cabin(prof, at):
				sum += maxf(0.0, absf(p.x) + r - (ShipLayout.deck_half_width(prof, p.z) + 0.3))
				var dy := ShipLayout.floor_y(prof, p.x, p.z) - at.y
				if ShipLayout.in_hole(prof, p.x, p.z):
					sum += 0.3
				elif absf(dy) > 0.12:      # đâm vào vách bậc boong, hoặc thò ra khoảng không
					sum += minf(absf(dy), 0.5)
			elif lv > 0:
				sum += maxf(0.0, absf(p.x) + r - (ShipLayout.hold_half_width(prof, p.z, lv) + 0.3))
				for w: Dictionary in ShipLayout.walls(prof):
					if int(w.level) == lv and (p.z - float(w.z)) * (at.z - float(w.z)) < 0.0:
						sum += 0.3
				if not ShipLayout.stair_at(prof, Vector3(p.x, at.y, p.z)).is_empty():
					sum += 0.3
			else:
				var cb := ShipLayout.cabin(prof)
				sum += maxf(0.0, absf(p.x) + r - (ShipLayout.cabin_half(prof, p.z) + 0.3))
				sum += maxf(0.0, float(cb.z0) + r - p.z) + maxf(0.0, p.z + r - float(cb.z1))
		else:
			var chest := at + Vector3(0, 0.35, 0)
			var end := Vector3(p.x, at.y + 0.35, p.z)
			var out := (end - chest).normalized() * r
			if _ray(who, chest, end + out):
				sum += 0.3
			var th: float = world.call("terrain_height", p)
			if absf(at.y - float(world.call("terrain_height", at))) < 0.2:
				sum += maxf(0.0, th - at.y - 0.12)
		if sum >= limit:
			return sum
	return sum
