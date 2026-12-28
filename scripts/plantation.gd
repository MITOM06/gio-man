class_name Plantation
extends Node3D
## AN3 (27/12): đồn điền có nhà kho khoá. Nơi dựng là loại "don_dien" của IsleSites (raise() dựng hình tĩnh cùng đảo);
## node này (world.estate) lo phần sống khi người chơi đi bộ tới gần: lính, cửa kho, dây chuông, hàng trong kho.
##
## Cách chơi: quản kho đeo chìa bên hông, đi vòng quanh sân. Cúi trong ruộng ngô thì lính gần như không thấy. Móc chìa từ sau
## lưng (F) hoặc hạ gã rồi nhặt chìa, mở cửa kho, khuân hàng xuống hầm tàu. Lính đang đánh mà còn sống thì có người chạy đi
## kéo chuông: chuông kêu là viện binh tới một lần. Cắt dây chuông trước thì không ai gọi được. Lấy hết mà chuông chưa kêu: thưởng.
##
## Lưu Game.estates {id: {d: ngày, key, open, got [chỗ đã khuân], rung}}; RESTOCK ngày sau kho đầy lại, lính đủ lại.
## Toạ độ cục bộ như IsleSites: gốc = tâm sân, +Z = cổng.

const R := 30.0
const LIVE_R := 150.0
const FREE_R := 230.0
const RESTOCK := 5
const STEAL_T := 1.2
const STEAL_R := 1.25
const CALL_T := 2.0              # đánh nhau chừng này giây thì có người chạy đi rung chuông
const BACKUP_T := 5.0            # chuông kêu chừng này giây thì viện binh tới
const BACKUP_N := 4
const QUIET_BONUS := 400

const WH := Vector3(0, 0, -17)   # tâm nhà kho
const WH_W := 11.0
const WH_D := 7.6
const WH_H := 3.6
const DOOR_W := 2.6
const DOOR_H := 2.7
const WALL := 0.3
const FRONT := -13.2             # z mặt trước nhà kho
## [chỗ treo chuông, hướng nhìn ra của người kéo]
const BELLS := [[Vector2(7.0, -10.6), Vector2(0, 1)], [Vector2(-5.6, 17.6), Vector2(1, 0)]]
const BELL_Y := 2.75
## Hàng trong kho: [chỗ, loại]
const STORES := [[Vector2(-3.7, -18.9), "thung_go"], [Vector2(3.6, -19.0), "thung_ruou"], [Vector2(-3.9, -15.2), "bao"], [Vector2(3.9, -15.3), "ket"]]
## Lính: [chỗ, việc, chỗ tuần tới, mặt quay về]. Người đầu là quản kho.
const GUARDS := [
	[Vector2(2.6, -10.2), "patrol", [Vector2(2.6, -10.2), Vector2(-7.4, -5.0), Vector2(-7.4, 11.0), Vector2(2.6, 9.0)], Vector2(0, 1)],
	[Vector2(-2.3, -11.9), "idle", [], Vector2(0, 1)],
	[Vector2(7.4, -6.0), "patrol", [Vector2(7.4, -6.0), Vector2(7.4, 16.5)], Vector2(0, 1)],
	[Vector2(-10.0, -11.6), "patrol", [Vector2(-10.0, -11.6), Vector2(-9.0, -22.6), Vector2(-10.0, -11.6), Vector2(-3.4, -11.0)], Vector2(1, 0)],
	[Vector2(2.9, 22.4), "idle", [], Vector2(0, 1)],
	[Vector2(-14.0, 23.2), "patrol", [Vector2(-14.0, 23.2), Vector2(14.0, 23.2)], Vector2(1, 0)],
]

var world: Node
var live := {}                   # id -> {root, xf, sp, guards, bells, leaves, block, stores, call, ringer, rung_t, wave, quiet}
var _steal := {}                 # đang móc chìa: {f, t, id}
var _t := 0.0


func _init(w: Node = null) -> void:
	world = w
	name = "Plantation"


static func clean_save(v: Variant) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for id: Variant in v:
			var e: Variant = v[id]
			if not (e is Dictionary):
				continue
			var got: Array = []
			if e.get("got") is Array:
				for g: Variant in e["got"]:
					if (g is float or g is int) and int(g) >= 0 and int(g) < STORES.size() and not got.has(int(g)):
						got.append(int(g))
			out[str(id)] = {"d": int(e.get("d", 0)), "key": bool(e.get("key", false)), "open": bool(e.get("open", false)), "got": got,
				"rung": bool(e.get("rung", false))}
	return out


## Sổ của một đồn điền; quá hạn thì kho đầy lại, cửa khoá lại.
static func book(id: String) -> Dictionary:
	var e: Dictionary = Game.estates.get(id, {})
	if e.is_empty() or int(Game.day_count) - int(e["d"]) >= RESTOCK or int(Game.day_count) < int(e["d"]):
		e = {"d": int(Game.day_count), "key": false, "open": false, "got": [], "rung": false}
		Game.estates[id] = e
	return e


# ================= Dựng hình tĩnh (IsleSites gọi, cùng lúc với đảo) =================

static func raise(s: IsleSites) -> void:
	var k := s.k
	_warehouse(s)
	for b: Array in BELLS:
		_bell_post(k, b[0], b[1])
	_corn(s, -1.0)
	_corn(s, 1.0)
	k.hut(Vector2(-14.6, -17.2), Vector2(0, 1), 5.0, 4.0)
	k.hut(Vector2(14.6, -17.2), Vector2(0, 1), 5.0, 4.0)
	k.campfire(Vector2(14.4, -11.6))
	k.log_seat(Vector2(12.3, -11.4), 0.0)
	k.cart(Vector2(-4.4, 3.0), 0.25)
	k.barrel(Vector2(6.0, -12.3))
	k.barrel(Vector2(6.8, -12.6))
	k.stack(Vector2(-4.4, -12.3), 0.05)
	k.sacks(Vector2(4.8, 12.4))
	k.lantern(k.p3(Vector2(-1.75, FRONT + 0.28), 2.5))
	k.torch(Vector2(4.2, 19.6))
	k.torch(Vector2(-4.2, 21.6))
	for e: Array in [[-21.0, -3.8], [3.8, 21.0]]:
		IsleSites._rail(k, Vector2(float(e[0]), 20.6), Vector2(float(e[1]), 20.6))
	Lurk.scatter(k, Vector2(0.4, -10.0), 0.3, 2.4, 40)
	IsleSites._person(s.out, Vector2(-1.6, 5.4), Vector2(0.7, 0.7), "villager", "Bác đánh xe ngô", [
		"Ngô bẻ xong chở hết vào kho. Kho khoá, chìa thì quản kho đeo bên hông, không rời người.",
		"Có chuyện là họ kéo chuông. Một cái cạnh kho, một cái gần cổng. Kêu lên là lính bên kia đồi chạy sang."])
	IsleSites._person(s.out, Vector2(4.4, 4.6), Vector2(-1.0, 0.1), "villager", "Chị bẻ ngô", [
		"Ngô cao quá đầu người, cúi xuống là chẳng ai thấy ai. Lũ trẻ hay trốn trong đó lắm.",
		"Quản kho đi vòng quanh sân cả ngày. Gã hay đi sát mép ruộng bên trái cho mát."])
	IsleSites._item(s.out, k.p3(Vector2(-4.4, 3.0), 0.7), "[F] Lục xe ngô", 180, "Dưới lớp ngô có túi tiền công: +%s vàng.")


static func _warehouse(s: IsleSites) -> void:
	var k := s.k
	k.isl.tag("nha_kho")
	var stone := GeoKit.mat("stone_wall", Color(0.92, 0.90, 0.86), 1.0)
	var wood := OutpostKit.m_plank()
	var post := OutpostKit.m_timber()
	var hw := WH_W * 0.5
	var hd := WH_D * 0.5
	var side := (WH_W - DOOR_W) * 0.5
	# Bốn mặt tường: [tâm x, tâm z, dài x, dài z]. Chân đá 0,95 m, trên là ván.
	for w: Array in [[0.0, -hd, WH_W, WALL], [-hw, 0.0, WALL, WH_D], [hw, 0.0, WALL, WH_D],
			[-(DOOR_W + side) * 0.5, hd, side, WALL], [(DOOR_W + side) * 0.5, hd, side, WALL]]:
		var c := WH + Vector3(float(w[0]), 0, float(w[1]))
		var lx := float(w[2])
		var lz := float(w[3])
		var thin := 0.10
		k.bt.box(stone, Vector3(lx + thin, 1.25, lz + thin), Transform3D(Basis(), c + Vector3(0, 0.325, 0)), 0.04)
		k.bt.box(wood, Vector3(lx, WH_H - 0.9, lz), Transform3D(Basis(), c + Vector3(0, 0.9 + (WH_H - 0.9) * 0.5, 0)), 0.02)
		k.col_box(c + Vector3(0, WH_H * 0.5, 0), Vector3(lx + thin, WH_H, lz + thin), 0.0)
	# Cột góc, cột cửa, xà trên cửa.
	for x: float in [-hw, hw]:
		for z: float in [-hd, hd]:
			k.bt.box(post, Vector3(0.42, WH_H + 0.3, 0.42), Transform3D(Basis(), WH + Vector3(x, WH_H * 0.5 - 0.15, z)), 0.03)
	for sx: float in [-1.0, 1.0]:
		k.bt.box(post, Vector3(0.24, DOOR_H + 0.3, 0.46), Transform3D(Basis(), WH + Vector3(sx * (DOOR_W * 0.5 + 0.06), DOOR_H * 0.5 - 0.15, hd)), 0.02)
	k.bt.box(post, Vector3(DOOR_W + 0.7, 0.28, 0.48), Transform3D(Basis(), WH + Vector3(0, DOOR_H + 0.14, hd)), 0.02)
	k.bt.box(wood, Vector3(DOOR_W + 0.2, WH_H - DOOR_H - 0.2, WALL), Transform3D(Basis(), WH + Vector3(0, (WH_H + DOOR_H + 0.2) * 0.5, hd)), 0.02)
	k.col_box(WH + Vector3(0, (WH_H + DOOR_H) * 0.5, hd), Vector3(DOOR_W + 0.2, WH_H - DOOR_H, WALL), 0.0)
	# Nền ván (chỉ là hình, mặt đi vẫn là mặt sân).
	k.bt.box(wood, Vector3(WH_W - 0.3, 0.2, WH_D - 0.1), Transform3D(Basis(), WH + Vector3(0, -0.075, 0)), 0.01)
	# Xà ngang trong nhà, đầu hồi, mái (khối va chạm của mái do đảo giữ, toạ độ đảo).
	for z: float in [-2.2, 0.0, 2.2]:
		k.bt.beam(post, WH + Vector3(-hw, WH_H - 0.12, z), WH + Vector3(hw, WH_H - 0.12, z), 0.2, 0.24)
	const RISE := 2.5
	for z2: float in [-hd, hd]:
		var gt := TownProps.Geo.new()
		var nz := Vector3(0, 0, signf(z2))
		for face: float in [1.0, -1.0]:
			var zz := z2 + nz.z * 0.1 * face
			gt.tri(Vector3(-hw, WH_H - 0.05, zz), Vector3(hw, WH_H - 0.05, zz), Vector3(0, WH_H + RISE * 0.93, zz), nz * face, nz * face, nz * face,
				Vector2(0, 0), Vector2(WH_W, 0), Vector2(hw, RISE))
		TownProps.put(k.bt, wood, [gt.v, gt.n, gt.uv], Transform3D(Basis(), WH))
		k.bt.beam(post, WH + Vector3(-hw, WH_H - 0.06, z2), WH + Vector3(hw, WH_H - 0.06, z2), 0.36, 0.2)
		k.bt.beam(post, WH + Vector3(0, WH_H, z2 + nz.z * 0.14), WH + Vector3(0, WH_H + RISE * 0.85, z2 + nz.z * 0.14), 0.16, 0.1)
	TownProps.gable_roof(s.isl, s.ib, GeoKit.mat("wood_old", Color(0.62, 0.58, 0.54), 1.0), k.to_isl * (WH + Vector3(0, WH_H, 0)), s.yaw,
		WH_W + 1.1, WH_D + 1.0, RISE, 0.16, true)


## Khung treo chuông: hai cột, xà ngang, chuông đồng. Dây kéo dựng riêng (cắt được).
static func _bell_post(k: OutpostKit, at: Vector2, face: Vector2) -> void:
	k.isl.tag("chuong_bao")
	var bs := Basis(Vector3.UP, atan2(face.x, face.y))
	var b := k.p3(at)
	var m := OutpostKit.m_timber()
	for sx: float in [-0.62, 0.62]:
		var p := b + bs * Vector3(sx, 0, 0)
		k.bt.cyl(m, p - Vector3(0, 0.4, 0), p + Vector3(0, 3.2, 0), 0.09, 0.08, 8)
		k.col_post(p, 0.1, 3.2)
		k.bt.beam(m, p + Vector3(0, 2.6, 0), b + bs * Vector3(sx * 0.35, 3.1, 0), 0.07, 0.07)
	k.bt.beam(m, b + bs * Vector3(-0.85, 3.16, 0), b + bs * Vector3(0.85, 3.16, 0), 0.14, 0.16)
	TownProps.put(k.bt, TownProps.mat("bronze"), TownProps.bell_arrays(), Transform3D(bs.scaled(Vector3.ONE * 0.27), b + Vector3(0, BELL_Y - 0.06, 0)))
	k.bt.box(m, Vector3(1.9, 0.08, 0.5), Transform3D(bs * Basis(Vector3.RIGHT, 0.45), b + bs * Vector3(0, 3.42, 0.2)), 0.01)
	k.bt.box(m, Vector3(1.9, 0.08, 0.5), Transform3D(bs * Basis(Vector3.RIGHT, -0.45), b + bs * Vector3(0, 3.42, -0.2)), 0.01)


## Ruộng ngô một bên sân (sx = -1 trái, 1 phải): luống đất, khóm ngô cao quá đầu, đi lẫn vào được (cúi là khuất).
static func _corn(s: IsleSites, sx: float) -> void:
	var k := s.k
	var x := 9.6
	while x < 25.0:
		var z0 := -7.2
		var z1 := minf(17.6, sqrt(maxf(0.0, 27.6 * 27.6 - x * x)))
		k.bt.box(OutpostKit.m_dirt(), Vector3(0.62, 0.2, z1 - z0 + 0.6), Transform3D(Basis(), Vector3(sx * x, -0.02, (z0 + z1) * 0.5)), 0.08)
		var z := z0
		while z < z1:
			var at := Vector2(sx * x + s.rng.randf_range(-0.12, 0.12), z)
			var g := s._p(at.x, at.y)
			s.isl._mm_add(Island.NATURE + "crops_cornStageD.glb", Vector3(g.x, s.isl._mesh_height(g.x, g.y) + 0.04, g.y), s.rng.randf() * TAU,
				s.rng.randf_range(2.9, 3.5))
			z += s.rng.randf_range(0.72, 0.9)
		x += 1.3
	for ix in 4:
		for iz in 7:
			var c := Vector2(11.2 + ix * 3.9, -5.6 + iz * 3.7)
			if c.length() > 25.6:
				continue
			var gc := s._p(sx * c.x, c.y)
			s.isl.bushes.append({"pos": Vector3(s.isl.position.x + gc.x, s.isl.position.y + s.isl._mesh_height(gc.x, gc.y), s.isl.position.z + gc.y), "radius": 2.6})


# ================= Sống / dọn =================

func _physics_process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = 0.4
		_refresh()
	for id: String in live:
		_alarm_step(id, live[id], dt)
	_steal_step(dt)


func _ch() -> PlayerCharacter:
	return world.get("character")


func _refresh() -> void:
	var ch := _ch()
	var on := ch != null and ch.active and ch.ship == null
	for id: String in IsleSites.spots:
		if str(IsleSites.SITES[id]["kind"]) != "don_dien":
			continue
		var d := 1e9
		if on:
			var c: Vector3 = IsleSites.spots[id]["pos"]
			d = Vector2(ch.global_position.x - c.x, ch.global_position.z - c.z).length()
		if not live.has(id) and d < LIVE_R:
			_wake(id)
			return
		if live.has(id) and (d > FREE_R or not on):
			_sleep(id)
			return


func _wake(id: String) -> void:
	var sp: Dictionary = IsleSites.spots[id]
	var isl: Island = sp["isle"]
	if isl.deferred:
		return
	var bk := book(id)
	var root := Node3D.new()
	root.name = "DonDien_" + id
	add_child(root)
	root.global_transform = Transform3D(Basis(Vector3.UP, float(sp["yaw"])), sp["pos"])
	var L := {"root": root, "xf": root.global_transform, "isl": isl, "guards": [], "bells": [], "leaves": [], "block": null, "stores": {},
		"call": 0.0, "ringer": null, "rung_t": -1.0, "wave": false, "fight": false}
	live[id] = L
	_door(L, bool(bk["open"]))
	for i in BELLS.size():
		_rope(L, i)
	for i in STORES.size():
		if not (bk["got"] as Array).has(i):
			_store(L, i)
	var sacked := not (bk["got"] as Array).is_empty()
	for i in GUARDS.size():
		if bool(bk["key"]) and i == 0 or sacked and i % 2 == 1:
			continue      # chìa đã mất thì quản kho không còn ở đó; vừa bị trộm thì vãn người
		_guard(id, L, i)


func _sleep(id: String) -> void:
	var L: Dictionary = live[id]
	for f_v: Variant in L["guards"]:
		if is_instance_valid(f_v):
			(world.get("combatants") as Array).erase(f_v)
			(f_v as Node).queue_free()
	(L["root"] as Node).queue_free()
	live.erase(id)
	if str(_steal.get("id", "")) == id:
		_drop_steal()


func _w(L: Dictionary, p: Vector2) -> Vector3:
	var g: Vector3 = (L["xf"] as Transform3D) * Vector3(p.x, 0, p.y)
	g.y = float(world.call("terrain_height", g))
	return g


func _face(L: Dictionary, d: Vector2) -> float:
	var g: Vector3 = (L["xf"] as Transform3D).basis * Vector3(d.x, 0, d.y)
	return atan2(g.x, g.z)


func _guard(id: String, L: Dictionary, i: int) -> Fighter:
	var e: Array = GUARDS[i]
	var f := _man(L, _w(L, e[0]))
	f.rotation.y = _face(L, e[3])
	if i == 0:
		f.display_name = tr("Quản kho")
		f.hp = 120.0
		f.max_hp = 120.0
		f.set_meta("kho", id)
		var ring := MeshInstance3D.new()
		ring.mesh = _key_mesh()
		_hang(f, ring)
	f.job = str(e[1])
	for p: Vector2 in e[2]:
		f.points.append(_w(L, p))
	return f


func _man(L: Dictionary, at: Vector3) -> Fighter:
	var isl: Island = L["isl"]
	var nat := isl.has_port
	var f := Fighter.spawn(world, world as Node3D, at, "enemy", HumanOutfit.linh_o(isl) if nat else "pirate")
	f.display_name = tr("Lính đồn điền")
	f.hp = 85.0
	f.max_hp = 85.0
	f.loot = randi_range(20, 45)
	f.has_pistol = randf() < 0.3
	(L["guards"] as Array).append(f)
	return f


## Chùm chìa đeo bên hông trái quản kho.
static func _key_mesh() -> Mesh:
	var bt := GeoKit.Batch.new()
	var iron := TownProps.mat("bronze")
	for i in 10:
		var a0 := TAU * i / 10.0
		var a1 := TAU * (i + 1) / 10.0
		bt.cyl(iron, Vector3(cos(a0), sin(a0), 0) * 0.035, Vector3(cos(a1), sin(a1), 0) * 0.035, 0.004, 0.004, 5)
	for i in 3:
		var a := -PI * 0.5 + (i - 1) * 0.35
		var d := Vector3(cos(a), sin(a), 0)
		var p := d * 0.035
		bt.cyl(iron, p, p + d * 0.10, 0.005, 0.005, 6)
		bt.box(iron, Vector3(0.024, 0.018, 0.005), Transform3D(Basis(), p + d * 0.092 + Vector3(0.012, 0, 0)), 0.001)
	var n := Node3D.new()
	var mi := bt.flush(n, "Chia", 40.0, false)
	var m := mi.mesh
	n.free()
	return m


static func _hang(f: Fighter, n: MeshInstance3D) -> void:
	var at := BoneAttachment3D.new()
	at.name = "ChumChia"
	f.human.skeleton.add_child(at)
	at.bone_name = "DEF-hips"
	at.add_child(n)
	# Đặt theo hệ toạ độ của người (không theo trục xương): bên hông trái, ngay dưới thắt lưng.
	var bone := f.human.skeleton.get_bone_global_rest(f.human.skeleton.find_bone(at.bone_name))
	n.transform = bone.affine_inverse() * Transform3D(Basis(Vector3.UP, PI * 0.5), bone.origin + Vector3(0.205, -0.02, 0.03))


# ---------- Cửa kho, dây chuông, hàng ----------

func _door(L: Dictionary, open: bool) -> void:
	var root: Node3D = L["root"]
	for sx: float in [-1.0, 1.0]:
		var piv := Node3D.new()
		root.add_child(piv)
		piv.position = Vector3(sx * DOOR_W * 0.5, 0, FRONT)
		var bt := GeoKit.Batch.new()
		var w := DOOR_W * 0.5 - 0.02
		for i in 5:
			bt.box(OutpostKit.m_plank(), Vector3(w / 5.0 - 0.008, DOOR_H - 0.06, 0.06), Transform3D(Basis(), Vector3(-sx * (i + 0.5) * w / 5.0, DOOR_H * 0.5 + 0.02, 0)), 0.008)
		for y: float in [0.45, 1.35, 2.25]:
			bt.box(OutpostKit.m_timber(), Vector3(w - 0.06, 0.14, 0.05), Transform3D(Basis(), Vector3(-sx * w * 0.5, y, -0.05)), 0.008)
			bt.box(OutpostKit.m_gun(), Vector3(w * 0.7, 0.05, 0.012), Transform3D(Basis(), Vector3(-sx * w * 0.36, y, 0.036)), 0.003)
		if sx > 0.0:
			bt.box(OutpostKit.m_gun(), Vector3(0.16, 0.2, 0.05), Transform3D(Basis(), Vector3(-w + 0.12, 1.12, 0.05)), 0.01)
		bt.flush(piv, "CanhCua", 160.0, true)
		(L["leaves"] as Array).append(piv)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(DOOR_W, DOOR_H, 0.24)
	cs.shape = bx
	body.add_child(cs)
	root.add_child(body)
	body.position = Vector3(0, DOOR_H * 0.5, FRONT)
	L["block"] = body
	if open:
		_swing(L, 0.0)


func _swing(L: Dictionary, dur: float) -> void:
	var lv: Array = L["leaves"]
	for i in 2:
		var a := deg_to_rad(96.0) * (1.0 if i == 0 else -1.0)
		if dur <= 0.0:
			(lv[i] as Node3D).rotation.y = a
		else:
			(lv[i] as Node3D).create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(lv[i], "rotation:y", a, dur)
	if is_instance_valid(L["block"]):
		(L["block"] as Node).queue_free()
	L["block"] = null


func _rope(L: Dictionary, i: int) -> void:
	var bt := GeoKit.Batch.new()
	bt.cyl(GeoKit.mat("sack"), Vector3(0, 1.15, 0), Vector3(0, BELL_Y, 0), 0.013, 0.013, 6)
	bt.cyl(GeoKit.mat("sack"), Vector3(0, 1.08, 0), Vector3(0, 1.2, 0), 0.03, 0.026, 7)
	var n := Node3D.new()
	(L["root"] as Node3D).add_child(n)
	n.global_position = _w(L, BELLS[i][0])
	bt.flush(n, "DayChuong", 120.0, false)
	(L["bells"] as Array).append({"rope": n, "cut": false, "at": n.global_position, "i": i})


## Dây xuống lên theo tay người đang kéo (cùng nhịp với động tác keo_chuong trong Fighter._ring). Đầu trên nằm yên trong chuông.
func _pull_rope(L: Dictionary, f: Fighter) -> void:
	for b: Dictionary in L["bells"]:
		if bool(b["cut"]) or not is_instance_valid(b["rope"]) or (b["at"] as Vector3).distance_to(f._bell) > 0.1:
			continue
		var u := f._bell_t - 0.25
		var y := 0.0
		if u > 0.0 and u < 2.1:
			var k := fmod(u, 0.7)
			y = 0.30 * (smoothstep(0.0, 0.32, k) if k < 0.32 else 1.0 - smoothstep(0.32, 0.7, k))
		var n := b["rope"] as Node3D
		var s := 1.0 + y / (BELL_Y - 1.08)
		n.scale = Vector3(1.0, s, 1.0)
		n.position.y = float(b["at"].y) - (L["root"] as Node3D).global_position.y + BELL_Y * (1.0 - s)


## Chỗ đứng kéo chuông thứ i.
func _stand(L: Dictionary, i: int) -> Vector3:
	return _w(L, (BELLS[i][0] as Vector2) + (BELLS[i][1] as Vector2) * 0.47)


func _store(L: Dictionary, i: int) -> void:
	var root: Node3D = L["root"]
	var n := Node3D.new()
	root.add_child(n)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	n.add_child(body)
	var dummy := Island.new()
	dummy.collision_layer = 0
	n.add_child(dummy)
	var k := OutpostKit.new().setup(dummy, n, func(_at: Vector2) -> float: return 0.025, Vector3.ZERO, 31 + i)
	k.solid = func(c: Vector3, size: Vector3, yaw: float) -> void:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = size
		cs.shape = bx
		cs.transform = Transform3D(Basis(Vector3.UP, yaw), c)
		body.add_child(cs)
	var at: Vector2 = STORES[i][0]
	match str(STORES[i][1]):
		"thung_go":
			k.stack(at, 0.0)
			k.stack(at + Vector2(0.0, 1.1), 0.12)
		"thung_ruou":
			for j in 5:
				k.barrel(at + Vector2(-0.9 + (j % 3) * 0.85, 0.0 if j < 3 else 0.85), 1.0)
		"bao":
			k.sacks(at)
			k.sacks(at + Vector2(0.2, -0.95))
		"ket":
			k.table(k.p3(at), Basis(Vector3.UP, PI * 0.5), 1.3, 0.7)
			k.col_box(k.p3(at, 0.4), Vector3(0.7, 0.8, 1.3), 0.0)
			k.crate_shape(k.p3(at, 0.78), 0.1, 0.42)
	k.flush("Hang")
	(L["stores"] as Dictionary)[i] = n


# ================= Chuông báo động =================

func _alive(L: Dictionary) -> Array:
	return (L["guards"] as Array).filter(func(f: Variant) -> bool: return is_instance_valid(f) and (f as Fighter).alive)


func _alarm_step(id: String, L: Dictionary, dt: float) -> void:
	var men := _alive(L)
	for f: Fighter in men:
		if f.state == "ring" and f._bell_t >= 0.0:
			_pull_rope(L, f)
	var fight := men.any(func(f: Fighter) -> bool: return f.state == "combat")
	L["fight"] = fight or L["ringer"] != null
	if float(L["rung_t"]) >= 0.0:
		var t0 := float(L["rung_t"])
		L["rung_t"] = t0 + dt
		if t0 < 9.0 and int(t0 / 0.75) != int((t0 + dt) / 0.75):
			Sfx.play("bell", (L["bell_at"] as Vector3) + Vector3(0, BELL_Y, 0), 3.0, randf_range(1.25, 1.32))
		if t0 >= BACKUP_T and not bool(L["wave"]):
			L["wave"] = true
			_backup(L)
		return
	var r_v: Variant = L["ringer"]
	if r_v != null:
		if is_instance_valid(r_v) and (r_v as Fighter).alive and (r_v as Fighter).state == "ring":
			return
		L["ringer"] = null
		L["call"] = -1.5                  # người đi kéo chuông gục: lát sau mới có người khác nghĩ tới
	if not fight:
		L["call"] = 0.0
		return
	L["call"] = float(L["call"]) + dt
	if float(L["call"]) < CALL_T:
		return
	L["call"] = 0.0
	var pl := _ch()
	var best: Fighter = null
	var bi := -1
	var bd := 60.0
	for b: Dictionary in L["bells"]:
		if bool(b["cut"]) or pl.global_position.distance_to(b["at"]) < 4.0:
			continue
		for f: Fighter in men:
			if f.state in ["sleep", "ring"] or f.flung or f.blind_t > 0.0 or f.has_meta("lay") or f.global_position.distance_to(pl.global_position) < 2.6:
				continue
			var d := f.global_position.distance_to(b["at"])
			if d < bd:
				bd = d
				best = f
				bi = int(b["i"])
	if best == null:
		return
	L["ringer"] = best
	best.go_ring(_stand(L, bi), (L["bells"][bi] as Dictionary)["at"], func() -> bool: return _ring(id, bi))
	Game.say(tr("Một tên chạy đi kéo chuông báo động! Chặn nó lại."))


## Người kéo tới nơi và kéo xong. false = dây đã bị cắt.
func _ring(id: String, i: int) -> bool:
	if not live.has(id):
		return false
	var L: Dictionary = live[id]
	L["ringer"] = null
	if bool((L["bells"][i] as Dictionary)["cut"]) or float(L["rung_t"]) >= 0.0:
		return false
	L["rung_t"] = 0.0
	L["bell_at"] = (L["bells"][i] as Dictionary)["at"]
	book(id)["rung"] = true
	Sfx.play("bell", (L["bell_at"] as Vector3) + Vector3(0, BELL_Y, 0), 3.0, 1.28)
	Game.say(tr("Chuông báo động! Viện binh đang kéo tới."))
	if (L["isl"] as Island).has_port:
		world.call("_add_notoriety", 0.6, tr("cướp đồn điền"))
	for f: Fighter in _alive(L):
		if f.state in ["idle", "lure", "search"]:
			f.lure(_ch().global_position, true)
	return true


## Viện binh tới từ phía khuất mắt người chơi.
func _backup(L: Dictionary) -> void:
	var pl := _ch()
	var cam := get_viewport().get_camera_3d()
	var spots: Array = []
	for i in 16:
		var a := TAU * i / 16.0
		var p := _w(L, Vector2(cos(a), sin(a)) * (R + 7.0))
		var isl: Island = L["isl"]
		if p.y < 0.8 or not isl.clear_at(Vector2(p.x - isl.position.x, p.z - isl.position.z), 0.4):
			continue
		var s := -absf(p.distance_to(pl.global_position) - 28.0)      # đủ xa để kịp thấy họ chạy tới, không phải vòng cả đồn điền
		if cam != null and (p - cam.global_position).normalized().dot(-cam.global_basis.z) > 0.55:
			s -= 200.0      # đang nằm trong khung hình
		spots.append([s, p])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in mini(BACKUP_N, spots.size()):
		var f := _man(L, (spots[i / 2] as Array)[1] + Vector3((i % 2) * 1.2, 0, 0))
		f.position.y = float(world.call("terrain_height", f.position))
		f.alert(pl, false)


# ================= Chìa khoá =================

func _keeper(id: String, L: Dictionary) -> Fighter:
	for f_v: Variant in L["guards"]:
		if is_instance_valid(f_v) and str((f_v as Fighter).get_meta("kho", "")) == id:
			return f_v
	return null


func _can_steal(f: Fighter) -> bool:
	var ch := _ch()
	if not f.alive or f.state in ["combat", "ring"] or f.flung or ch.armed or ch.aiming or not ch.crouching or ch._act_t > 0.0 or ch.level != "land":
		return false
	var to := ch.global_position - f.global_position
	return absf(to.y) < 0.8 and Vector2(to.x, to.z).length() < STEAL_R and (f.state == "sleep" or Lurk._front(f, ch.global_position) < -0.35)


func steal(id: String, f: Fighter) -> void:
	if not _steal.is_empty():
		return
	_steal = {"f": f, "t": 0.0, "id": id}
	Lurk.reach_in(_ch(), STEAL_T)


func _drop_steal() -> void:
	_steal = {}
	Lurk.reach_done(_ch())


func _steal_step(dt: float) -> void:
	if _steal.is_empty():
		return
	var ch := _ch()
	var f_v: Variant = _steal["f"]
	if not is_instance_valid(f_v) or ch == null or not ch.alive or not (f_v as Fighter).alive or ch.level != "land":
		_drop_steal()
		return
	var f := f_v as Fighter
	var d := Vector2(ch.global_position.x - f.global_position.x, ch.global_position.z - f.global_position.z).length()
	if f.state == "combat" or d > STEAL_R + 0.5 or ch.armed:
		_drop_steal()
		ch.break_act()
		return
	if f.state != "sleep":
		Lurk.shadow(ch, f, dt)
	_steal["t"] = float(_steal["t"]) + dt
	if float(_steal["t"]) < STEAL_T:
		return
	var id := str(_steal["id"])
	f.calm_t = 3.0
	_drop_steal()
	take_key(id)


func take_key(id: String) -> void:
	book(id)["key"] = true
	if live.has(id):
		var f := _keeper(id, live[id])
		if f != null and f.human.skeleton.has_node("ChumChia"):
			f.human.skeleton.get_node("ChumChia").queue_free()
	Sfx.play("coin", null, -10.0)
	Game.say(tr("Lấy được chìa khoá nhà kho."))
	Game.save_game()


# ================= F =================

func foot_options(p: Vector3) -> Array:
	var out: Array = []
	for id: String in live:
		var L: Dictionary = live[id]
		var xf: Transform3D = L["xf"]
		if p.distance_to(xf.origin) > R + 14.0:
			continue
		var bk := book(id)
		if not bool(bk["key"]) and _steal.is_empty():
			var f := _keeper(id, L)
			if f != null and f.alive and _can_steal(f):
				out.append([0.05, 1.0, {"type": "act", "first": true, "text": tr("[F] Móc chìa khoá  ·  chuột trái: Hạ gục"), "call": steal.bind(id, f)}])
			elif f != null and not f.alive and not f.flung:
				var fp := f.global_position
				if not f.visible or fp.y < 0.0:
					take_key(id)          # xác vùi trong rơm / rơi xuống nước: coi như đã giật được chìa lúc kéo
				else:
					out.append([p.distance_to(fp), 1.9, {"type": "act", "do": "nhat", "pt": fp + Vector3(0, 0.2, 0), "text": tr("[F] Lấy chìa khoá"), "call": take_key.bind(id)}])
		for b: Dictionary in L["bells"]:
			if not bool(b["cut"]):
				var at: Vector3 = b["at"]
				out.append([p.distance_to(at), 1.6, {"type": "act", "do": "lam", "pt": at + Vector3(0, 1.3, 0), "text": tr("[F] Cắt dây chuông"), "call": cut.bind(id, int(b["i"]))}])
		if not bool(bk["open"]):
			var dp := xf * Vector3(0, 0, FRONT + 0.5)
			out.append([p.distance_to(dp), 2.0, {"type": "act", "text": tr("[F] Mở khoá nhà kho") if bool(bk["key"]) else tr("[F] Xem cửa kho"), "call": unlock.bind(id)}])
		else:
			for i: int in L["stores"]:
				var sp: Vector2 = STORES[i][0]
				var toward := Vector2(signf(-sp.x) * 1.0, 0.4)
				var q := xf * Vector3(sp.x + toward.x, 0, sp.y + toward.y)
				var txt: String = tr("[F] Vét két tiền") if str(STORES[i][1]) == "ket" else tr("[F] Khuân hàng xuống tàu")
				out.append([p.distance_to(q), 2.0, {"type": "act", "do": "nhat", "pt": xf * Vector3(sp.x, 0.8, sp.y), "text": txt, "call": haul.bind(id, i)}])
	return out


func cut(id: String, i: int) -> void:
	if not live.has(id):
		return
	var b: Dictionary = (live[id] as Dictionary)["bells"][i]
	if bool(b["cut"]):
		return
	b["cut"] = true
	if is_instance_valid(b["rope"]):
		(b["rope"] as Node).queue_free()
	Sfx.play("rope", b["at"], -4.0, 1.3)
	var left := ((live[id] as Dictionary)["bells"] as Array).filter(func(x: Dictionary) -> bool: return not bool(x["cut"])).size()
	Game.say(tr("Đã cắt dây chuông. Không ai gọi được viện binh nữa.") if left == 0 else tr("Đã cắt dây chuông này. Còn một chuông nữa."))


func unlock(id: String) -> void:
	var bk := book(id)
	if not bool(bk["key"]):
		Game.say(tr("Cửa khoá bằng ổ sắt lớn, không cạy được. Quản kho đeo chìa bên hông."))
		return
	if bool(bk["open"]) or not live.has(id):
		return
	bk["open"] = true
	Sfx.play("creak", (live[id]["xf"] as Transform3D) * Vector3(0, 1.0, FRONT), -3.0, 0.85)
	_swing(live[id], 1.1)
	Game.save_game()


func haul(id: String, i: int) -> void:
	if not live.has(id):
		return
	var L: Dictionary = live[id]
	var bk := book(id)
	if (bk["got"] as Array).has(i):
		return
	if str(STORES[i][1]) == "ket":
		var g := randi_range(260, 380)
		Game.add_gold(g)
		Sfx.play("coin")
		Game.say(tr("Vét két tiền của đồn điền: +%s vàng.") % HUD.fmt(g))
		# Thưởng gắn với két chứ không đòi vét đủ hàng: tàu nhỏ hầm hẹp cũng có phần.
		if not bool(bk["rung"]):
			Game.add_gold(QUIET_BONUS)
			Game.say(tr("Vào tới két mà chuông chưa kêu tiếng nào: thưởng %d vàng.") % QUIET_BONUS)
	else:
		var got := Economy.loot_cargo("merchant", 2, 1.3)
		if got == "":
			Game.say(tr("Hầm tàu đã đầy, không chở thêm được."))
			return
		Game.say(tr("Thuỷ thủ chở xuống tàu: %s.") % got)
	(bk["got"] as Array).append(i)
	var n: Variant = (L["stores"] as Dictionary).get(i)
	if is_instance_valid(n):
		(n as Node).queue_free()
	(L["stores"] as Dictionary).erase(i)
	Game.save_game()


## Dòng trạng thái góc màn hình.
func state_line() -> String:
	if not _steal.is_empty():
		return tr("Đang gỡ chùm chìa · bám sát sau lưng")
	for id: String in live:
		if live[id]["ringer"] != null:
			return tr("Có kẻ đang chạy đi kéo chuông!")
	return ""
