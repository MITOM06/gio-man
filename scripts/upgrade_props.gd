class_name UpgradeProps
extends RefCounted
## Hình trên tàu cho hai nâng cấp trước đây chỉ là con số: súng bắn đuổi ("duoi") ở mũi và mũi húc bọc sắt ("hup").
## Gắn vào visual tàu người chơi lúc dựng tàu (như Mortar), tuỳ cấp của từng chiếc. Toạ độ theo khuôn ShipBuilder.

const IRON := Color(0.11, 0.11, 0.12)
const BRONZE := Color(0.46, 0.34, 0.15)
const WOOD := Color(0.34, 0.22, 0.12)


static func mount(ship: Ship, chaser: int, ram: int) -> void:
	if chaser > 0:
		_chasers(ship, chaser)
	if ram > 0:
		_ram(ship, ram)


## Hai khẩu nòng dài chĩa qua lan can mũi; miệng nòng là chỗ đạn bay ra (Ship.fire_chase đọc ship.chase_muzzles).
static func _chasers(ship: Ship, level: int) -> void:
	var p: Dictionary = ship.prof
	var g := ShipBuilder.Geo.new()
	var sc := (1.0 if level == 1 else 1.3) * clampf(float(p.L) / 44.0, 0.85, 1.15)
	var deck: float = ShipBuilder.deck_y(p, 0.06)
	var y: float = deck + float(p.bul) + 0.16
	var muzzle_z: float = ShipBuilder.z_at(p, 0.06, y) - 0.55 * sc
	ship.chase_muzzles = []
	for sx: float in [-0.55, 0.55]:
		var muzzle := Vector3(sx, y, muzzle_z)
		var back := muzzle + Vector3(0, 0, 1.9 * sc)
		# Nòng đồng tiện, cùng dáng pháo mạn nhưng dài và thon hơn.
		var prof := ShipBuilder.GUN_PROF.map(func(v: Vector2) -> Vector2: return Vector2(v.x * 0.86, (v.y - 0.602) * 1.02) * sc)
		g.lathe(muzzle, Vector3.FORWARD, prof, ShipBuilder.mat_of(BRONZE, ShipBuilder.M_BRASS), 14)
		g.cyl(muzzle + Vector3(0, 0, 0.09), muzzle + Vector3(0, 0, 0.085), 0.058 * sc, 0.058 * sc, ShipBuilder.C_VOID, 12, true)
		# Bệ: hai má gỗ bậc thang, đà ngang, trục và bốn bánh.
		var cz: float = back.z - 0.45 * sc
		var floor_y: float = ShipLayout.floor_y(p, sx, cz)
		var h := y - floor_y - 0.1 * sc
		var oak := ShipBuilder.mat_of(WOOD, ShipBuilder.M_WOOD)
		for wx: float in [-0.17, 0.17]:
			g.box(Vector3(sx + wx * sc, floor_y + 0.14 * sc + (h - 0.14 * sc) * 0.5, cz - 0.14 * sc), Vector3(0.09 * sc, h - 0.14 * sc, 0.46 * sc), oak)
			g.box(Vector3(sx + wx * sc, floor_y + 0.14 * sc + (h - 0.14 * sc) * 0.36, cz + 0.22 * sc), Vector3(0.09 * sc, (h - 0.14 * sc) * 0.72, 0.30 * sc), oak)
			g.box(Vector3(sx + wx * sc, y - 0.07 * sc, cz - 0.14 * sc), Vector3(0.10 * sc, 0.03, 0.20 * sc), ShipBuilder.C_IRON)
		for wz: float in [-0.26, 0.26]:
			g.cyl(Vector3(sx - 0.27 * sc, floor_y + 0.13 * sc, cz + wz * sc), Vector3(sx + 0.27 * sc, floor_y + 0.13 * sc, cz + wz * sc), 0.035 * sc, 0.035 * sc, oak, 7, true)
			g.box(Vector3(sx, floor_y + 0.20 * sc, cz + wz * sc), Vector3(0.30 * sc, 0.09 * sc, 0.12 * sc), oak)
			for wx: float in [-0.255, 0.255]:
				var c := Vector3(sx + wx * sc, floor_y + 0.13 * sc, cz + wz * sc)
				g.cyl(c + Vector3(-0.035 * sc, 0, 0), c + Vector3(0.035 * sc, 0, 0), 0.13 * sc, 0.13 * sc, oak.darkened(0.2), 12, true)
		ship.chase_muzzles.append(muzzle)
	ship.visual.add_child(g.node("Chasers", ShipBuilder._detail_mat()))
	# Mỗi khẩu một vật cản dài dọc nòng ("half" = nửa chiều dài): không xuyên qua súng, vẫn lách giữa hai khẩu
	# ra tới đầu mũi được. Hai vật không chồng nhau nên không kẹt người.
	for sx2: float in [-0.55, 0.55]:
		ship.obstacles.append({"x": sx2, "z": muzzle_z + 1.05 * sc, "half": 0.7 * sc, "r": 0.1})


## Cấp 1: đai sắt ôm mũi trên mặt nước và thanh sắt chạy dọc sống mũi. Cấp 2: thêm mỏ sắt nhọn chìa ra, đinh tán.
static func _ram(ship: Ship, level: int) -> void:
	var p: Dictionary = ship.prof
	var g := ShipBuilder.Geo.new()
	var sc := clampf(float(p.L) / 44.0, 0.7, 1.4)
	var top: float = float(p.F) * 0.55
	var bands: Array = [0.25, top * 0.55, top] if level >= 2 else [0.25, top * 0.7]
	for y: float in bands:
		for sx: float in [1.0, -1.0]:
			var prev := Vector3(0.0, y, ShipBuilder.z_at(p, 0.0, y) - 0.14)
			for i in range(1, 7):
				var t := 0.022 * i
				var q := Vector3((ShipBuilder.half_breadth(p, t, y) + 0.06) * sx, y, ShipBuilder.z_at(p, t, y))
				g.cyl(prev, q, 0.09 * sc, 0.09 * sc, IRON, 6, true)
				if level >= 2:
					g.box(prev.lerp(q, 0.5) + Vector3(0.07 * sx, 0, 0), Vector3.ONE * 0.11 * sc, IRON.lightened(0.25))
				prev = q
	var last := Vector3(0, -0.6, ShipBuilder.z_at(p, 0.0, -0.6) - 0.12)
	for i in 6:
		var y := lerpf(-0.6, top + 0.35, (i + 1) / 6.0)
		var pt := Vector3(0, y, ShipBuilder.z_at(p, 0.0, y) - 0.12)
		g.cyl(last, pt, 0.19 * sc, 0.19 * sc, IRON, 8, true)
		last = pt
	if level >= 2:
		var base := Vector3(0, 0.35, ShipBuilder.z_at(p, 0.0, 0.35))
		var tip := base + Vector3(0, -0.1, -2.6 * sc)
		g.cyl(base + Vector3(0, 0, 0.4), tip, 0.42 * sc, 0.03, IRON, 8, true)
		for off: Vector3 in [Vector3(0.45, 0, 0), Vector3(-0.45, 0, 0), Vector3(0, 0.55, 0)]:
			g.cyl(base + off * sc + Vector3(0, 0, 0.5), base.lerp(tip, 0.55), 0.09 * sc, 0.05 * sc, IRON, 6)
	ship.visual.add_child(g.node("Ram", ShipBuilder._detail_mat()))
