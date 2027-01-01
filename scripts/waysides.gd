class_name Waysides
extends Node3D
## Nơi đáng ghé bên đường trên lục địa (ROADMAP AB3): nông trại, mỏ đá, trạm gác, chợ ven đường, đồn đổ.
## Mỗi nơi nằm cạnh một tuyến đường đất sẵn có (scripts/mainland.gd), được san nền và có lối đất nối ra đường,
## có người để hỏi chuyện và vài thứ để nhặt (mỗi thứ một lần, lưu ở Game.places).
## Chỗ đặt chọn lúc vào game; hình khối, người dựng khi tới gần (LOAD_R), huỷ khi đi xa (FREE_R).
## Toạ độ cục bộ mỗi nơi: gốc = tâm sân, +Z = hướng ra đường.
## AM1: các nơi mới trên đảo (IsleSites.spots) đã dựng hình cùng đảo; ở đây chỉ lo người, đồ nhặt, biển tên, hải đồ.

const LOAD_R := 420.0
const FREE_R := 560.0
const YARD := 17.0             # bán kính phần san phẳng hẳn
const FEAT_R := 27.0           # hết vùng san
const NPCScript := preload("res://scripts/npc.gd")

## leg: tuyến đường (chỉ số trong mainland.roads) — xem Mainland.ROUTE.
const SITES := {
	"nong_trai": {"name": "Nông trại Bờ Sồi", "leg": 3},
	"mo_da": {"name": "Mỏ đá Hang Dơi", "leg": 5},
	"tram_gac": {"name": "Trạm gác Đèo Gió", "leg": 1},
	"cho_duong": {"name": "Chợ ven đường Ba Ngả", "leg": 7},
	"don_do": {"name": "Đồn cổ đổ nát", "leg": 8},
	"nha_nguyen_da": {"name": "Nhà nguyện Ghềnh Đá", "leg": 2, "kind": "nha_nguyen"},      # AM1: dựng bằng scripts/isle_sites.gd
	"coi_xay_dc": {"name": "Cối xay Đồi Gió", "leg": 4, "kind": "coi_xay"},
	"trai_go_bd": {"name": "Trại gỗ Bãi Dài", "leg": 6, "kind": "trai_go"},
}

var world: Node
var spots := {}                # id -> {pos (toàn cục, mặt sân), yaw, road (XZ điểm trên đường)}
var _live := {}                # id -> {root, items, people, climbs}
var _tick := 0.0
# Đang dựng:
var _root: Node3D
var _body: StaticBody3D
var _kit: OutpostKit
var _L: Dictionary


func setup(w: Node) -> void:
	world = w
	name = "Waysides"
	var ml: Mainland = world.get("mainland")
	if ml == null:
		return
	for id: String in SITES:
		_place(ml, id)


func _place(ml: Mainland, id: String) -> void:
	var leg := int(SITES[id]["leg"])
	if leg >= ml.roads.size():
		return
	var pts: PackedVector2Array = ml.roads[leg]
	var best := {}
	var best_s := -1e9
	for k in 41:
		var t := 0.2 + 0.6 * k / 40.0
		var i := clampi(int(t * (pts.size() - 1)), 0, pts.size() - 2)
		var a := pts[i]
		var dir := (pts[i + 1] - a).normalized()
		for side: float in [-1.0, 1.0]:
			for off: float in [30.0, 36.0, 44.0]:
				var c := a + Vector2(-dir.y, dir.x) * side * off
				if ml._in_site(c.x, c.y, FEAT_R + 20.0) or ml.road_at(c.x, c.y).x < off - 4.0:
					continue
				var rh := ml.height(a.x, a.y)
				var lo := 1e9
				var hi := -1e9
				for j in 17:
					var q := c + (Vector2.ZERO if j == 16 else Vector2.from_angle(TAU * j / 16.0) * (YARD + 2.0))
					var h := ml.height(q.x, q.y)
					lo = minf(lo, h)
					hi = maxf(hi, h)
				var ch := ml.height(c.x, c.y)
				if lo < 2.4 or hi - lo > 8.0 or absf(ch - rh) > 4.5:
					continue
				var s := -(hi - lo) * 3.0 - absf(ch - rh) * 2.0 - absf(t - 0.5) * 6.0 - off * 0.05
				if s > best_s:
					best_s = s
					best = {"pos": Vector3(c.x, ch, c.y), "yaw": atan2(a.x - c.x, a.y - c.y), "road": a}
	if best.is_empty():
		push_warning("Waysides: không tìm được chỗ cho %s" % id)  # no-tr
		return
	spots[id] = best
	var p: Vector3 = best["pos"]
	var c2 := Vector2(p.x, p.z)
	# San nền + đất nện trong sân + lối đất ra đường, dùng chung cơ chế với các điểm trên bờ.
	ml._feat.append({"o": c2, "r": 40.0, "port": false, "isl": null, "flats": [[c2, FEAT_R, p.y]],
		"roads": [[c2, best["road"], 3.2]], "earth": [[c2, YARD, YARD * 0.55, Color(0.55, 0.47, 0.34), 0.8]]})
	ml.clear_zones.append([c2, FEAT_R + 2.0])


func _process(delta: float) -> void:
	if world == null:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.3
	var p: Vector3 = world.call("focus_position")
	var built := false
	var every := all_spots()
	for id: String in every:
		var sp: Vector3 = every[id]["pos"]
		var d := Vector2(p.x - sp.x, p.z - sp.z).length()
		if d < LOAD_R and not _live.has(id) and not built:
			build(id)
			built = true
		elif d > FREE_R and _live.has(id):
			(_live[id]["root"] as Node).queue_free()
			_live.erase(id)
		if d < 45.0 and not Game.places.has(id) and not bool(world.call("player_aboard")):
			Game.places.append(id)
			Game.say(tr("Đã tới %s. Ghi lên hải đồ.") % tr(title(id)))
			Sfx.play("bell", null, -12.0)
			Game.save_game()


## Mọi nơi: ven đường trên lục địa và trên đảo.
func all_spots() -> Dictionary:
	return spots.merged(IsleSites.spots)


static func title(id: String) -> String:
	return str((SITES[id] if SITES.has(id) else IsleSites.SITES[id])["name"])


func build(id: String) -> void:
	var sp: Dictionary = all_spots().get(id, {})
	if _live.has(id) or sp.is_empty():
		return
	var isle: Island = sp.get("isle")
	var ml: Mainland = world.get("mainland")
	_root = Node3D.new()
	_root.name = "Wayside_" + id
	add_child(_root)
	_root.global_transform = Transform3D(Basis(Vector3.UP, float(sp["yaw"])), sp["pos"])
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	_root.add_child(_body)
	# OutpostKit cần một Island để gắn đèn lửa; va chạm thì đi hết vào _body.
	var dummy := Island.new()
	dummy.collision_layer = 0
	_root.add_child(dummy)
	var xf := _root.global_transform
	var ground := func(at: Vector2) -> float:
		var g := xf * Vector3(at.x, 0, at.y)
		return (isle.height_at(g.x, g.z) if isle != null else ml.height(g.x, g.z)) - xf.origin.y
	_kit = OutpostKit.new().setup(dummy, _root, ground, Vector3.ZERO, hash(id))
	_kit.solid = func(c: Vector3, size: Vector3, yaw: float) -> void: _col(c, size, yaw)
	_L = {"root": _root, "items": [], "people": [], "climbs": []}
	match id:
		"nong_trai":
			_farm()
		"mo_da":
			_mine()
		"tram_gac":
			_guard_post()
		"cho_duong":
			_market()
		"don_do":
			_ruined_fort()
		_:
			if isle != null:
				_people_of(id, sp, isle)
			else:
				var o := {"people": [], "items": []}
				match str(SITES[id]["kind"]):
					"coi_xay":
						IsleSites.windmill(_kit, o, hash(id))
					"nha_nguyen":
						IsleSites.chapel(_kit, o, hash(id))
					"trai_go":
						IsleSites.logging(_kit, o, hash(id))
				_people_of(id, o, null)
	_signpost(id, float(sp.get("r", 17.0)) - 1.5)
	_kit.flush("Wayside")
	_live[id] = _L
	_root = null
	_body = null
	_kit = null


## Người và đồ nhặt theo danh sách của IsleSites. Trên đảo: chỗ người đứng lỡ vướng đồ thì dời sang chỗ trống sát đó.
func _people_of(id: String, o: Dictionary, isle: Island) -> void:
	var xf := _root.global_transform
	for e: Array in o["people"]:
		var at: Vector2 = e[0]
		if isle != null:
			var g := xf * Vector3(at.x, 0, at.y)
			var l := isle.free_spot(Vector2(g.x - isle.position.x, g.z - isle.position.z), 0.4)
			var b := xf.affine_inverse() * Vector3(l.x + isle.position.x, 0, l.y + isle.position.z)
			at = Vector2(b.x, b.z)
		_npc(at, e[1], str(e[2]), str(e[3]), e[4])
	var n := 0
	for e: Array in o["items"]:
		_loot(id, n, e[0], str(e[1]), int(e[2]), str(e[3]), str(e[4]))
		n += 1


func _col(c: Vector3, size: Vector3, yaw: float, basis_ := Basis()) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(Basis(Vector3.UP, yaw) * basis_, c)
	_body.add_child(cs)


func _box(m: Material, size: Vector3, pos: Vector3, yaw := 0.0, solid := true, bevel := 0.04) -> void:
	_kit.bt.box(m, size, Transform3D(Basis(Vector3.UP, yaw), pos), bevel)
	if solid:
		_col(pos, size, yaw)


func _npc(at: Vector2, face: Vector2, outfit: String, display: String, lines: Array) -> void:
	var n := Node3D.new()
	n.set_script(NPCScript)
	_root.add_child(n)
	n.position = _kit.p3(at)
	n.call("setup", outfit, display, "wayside", lines)
	n.rotation.y = atan2(face.x, face.y)
	n.set("look_target", world.get("character"))
	_col(n.position + Vector3(0, 0.9, 0), Vector3(0.5, 1.8, 0.5), 0.0)      # không đi xuyên người
	(_L["people"] as Array).append(n)


## Thứ nhặt được: n = số thứ tự trong nơi này; đã lấy thì gọi nơi dựng tự bỏ qua hình.
func _loot(id: String, n: int, at: Vector3, text: String, gold: int, say: String, extra := "") -> bool:
	var key := "%s_%d" % [id, n]
	if Game.places.has(key):
		return false
	var spark := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	spark.mesh = sm
	spark.material_override = GeoKit.flat("ws_glint", Color(1.0, 0.85, 0.3), 0.3, 0.6, 1.6)
	spark.position = at + Vector3(0, 0.2, 0)
	spark.visibility_range_end = 60.0
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(spark)
	(_L["items"] as Array).append({"key": key, "at": at, "text": text, "gold": gold, "say": say, "extra": extra, "node": spark})
	return true


func _signpost(id: String, z := 15.5) -> void:
	var at := Vector2(4.6, z)
	var b := _kit.p3(at)
	_kit.bt.cyl(OutpostKit.m_timber(), b - Vector3(0, 0.3, 0), b + Vector3(0, 2.3, 0), 0.09, 0.07, 7)
	_kit.bt.box(OutpostKit.m_plank(), Vector3(1.5, 0.45, 0.07), Transform3D(Basis(), b + Vector3(0, 1.95, 0)), 0.02)
	_col(b + Vector3(0, 1.1, 0), Vector3(0.2, 2.3, 0.2), 0.0)
	for s: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = tr(title(id))
		l.font_size = 40
		l.pixel_size = 0.0032
		l.outline_size = 4
		l.modulate = Color(0.96, 0.9, 0.72)
		l.double_sided = false
		l.width = 440.0
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.position = b + Vector3(0, 1.95, 0.045 * s)
		l.rotation.y = 0.0 if s > 0.0 else PI
		l.visibility_range_end = 60.0
		_root.add_child(l)


# ---------- Nông trại ----------

func _farm() -> void:
	var k := _kit
	k.hut(Vector2(-9.5, -7.0), Vector2(0, 1), 4.6, 3.8)
	k.awning(Vector2(8.5, -9.0), 0.0, 4.6, 3.4, 1)
	k.stack(Vector2(7.6, -9.4), 0.3)
	k.sacks(Vector2(10.0, -8.6))
	k.cart(Vector2(9.5, -3.5), -0.5)
	# Ruộng rau có rào, ba luống cách nhau đủ đi.
	var soil := GeoKit.mat("dirt", Color(0.55, 0.40, 0.28))
	var leaf := GeoKit.flat("ws_leaf", Color(0.20, 0.42, 0.12), 0.9)
	var head := GeoKit.flat("ws_cabbage", Color(0.42, 0.56, 0.24), 0.85)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for row in 4:
		var x := -11.5 + row * 2.1
		var z0 := -0.5
		k.bt.box(soil, Vector3(1.0, 0.22, 8.0), Transform3D(Basis(), k.p3(Vector2(x, z0 + 4.0), 0.02)), 0.08)
		for j in 14:
			var p := k.p3(Vector2(x + rng.randf_range(-0.2, 0.2), z0 + 0.4 + j * 0.54), 0.16)
			if row % 2 == 0:
				k.sm.mesh(GeoKit.rock_mesh(j), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.16, 0.14, 0.16)), p + Vector3(0, 0.05, 0)), head)
			else:
				for l in 4:
					var d := Vector3(cos(l * 1.6), 1.6, sin(l * 1.6)).normalized()
					k.sm.cyl(leaf, p, p + d * rng.randf_range(0.35, 0.55), 0.035, 0.0, 5, false)
	var rail := func(a: Vector2, b: Vector2) -> void:
		var n := int(a.distance_to(b) / 2.2) + 1
		for i in n + 1:
			var q := a.lerp(b, float(i) / n)
			k.bt.cyl(OutpostKit.m_bark(), k.p3(q, -0.3), k.p3(q, 1.0), 0.08, 0.07, 7)
		for y: float in [0.5, 0.88]:
			k.bt.beam(OutpostKit.m_timber(), k.p3(a, y), k.p3(b, y), 0.07, 0.1)
		var d := b - a
		_col(k.p3((a + b) * 0.5, 0.55), Vector3(0.12, 1.1, d.length()), atan2(d.x, d.y))
	rail.call(Vector2(-13.0, -1.2), Vector2(-4.0, -1.2))
	rail.call(Vector2(-13.0, -1.2), Vector2(-13.0, 8.3))
	rail.call(Vector2(-13.0, 8.3), Vector2(-7.6, 8.3))       # chừa cổng ruộng phía đường
	rail.call(Vector2(-4.0, -1.2), Vector2(-4.0, 8.3))
	# Ụ rơm.
	for e: Array in [[3.5, -11.0, 1.3], [1.0, -12.5, 1.0], [12.0, 3.0, 1.15]]:
		var at := Vector2(float(e[0]), float(e[1]))
		var r: float = e[2]
		Lurk.hay_shape(k, k.p3(at, -0.12), r * 5.0, Vector3(r * 1.05, r * 1.8, r * 1.05))
		Lurk.scatter(k, at, r * 1.05, r * 1.8, 40)
		_col(k.p3(at, 0.6 * r), Vector3(1.6 * r, 1.2 * r, 1.6 * r), 0.0)
	# Giếng.
	var wb := k.p3(Vector2(3.0, -4.0))
	Street.note_well(null, _root.global_transform * wb, 0.9)
	TownProps.put(k.bt, Settlement.m_stone(), TownProps.lathe("ws_well", [Vector2(0.9, 0), Vector2(0.9, 0.85), Vector2(0.65, 0.85), Vector2(0.65, 0.3), Vector2(0.0, 0.3)], 14), Transform3D(Basis(), wb))
	for s: float in [-1.0, 1.0]:
		k.bt.cyl(OutpostKit.m_timber(), wb + Vector3(0.82 * s, 0.7, 0), wb + Vector3(0.82 * s, 2.2, 0), 0.07, 0.06, 7)
	k.bt.cyl(OutpostKit.m_timber(), wb + Vector3(-1.0, 2.05, 0), wb + Vector3(1.0, 2.05, 0), 0.07, 0.07, 8)
	k.bucket(wb + Vector3(0.1, 0.9, 0))
	_col(wb + Vector3(0, 0.45, 0), Vector3(1.7, 0.9, 1.7), 0.0)
	_npc(Vector2(-2.0, 2.5), Vector2(0, 1), "villager", "Bác nông dân", [
		"Đất ven đường này tốt lắm, rau cải bán xuống cảng mỗi tuần hai chuyến.",
		"Nghe nói mỏ đá phía đông nam vừa đào trúng một mạch lạ. Thợ ở đó kín miệng lắm."])
	_npc(Vector2(6.0, -6.0), Vector2(-0.4, 1), "villager", "Cô gái vắt sữa", [
		"Đêm nào đèn hải đăng ngoài mũi cũng quét qua sân nhà tôi. Quen rồi, tắt đi lại khó ngủ."])
	_loot("nong_trai", 0, k.p3(Vector2(11.0, 3.8), 0.5), "[F] Bới ụ rơm", 260, "Trong ụ rơm có một túi tiền cũ ai giấu từ lâu: +%s vàng.")
	_loot("nong_trai", 1, k.p3(Vector2(4.1, -4.0), 0.9), "[F] Kéo gàu giếng", 180, "Gàu kéo lên lẫn mấy đồng bạc dưới đáy giếng: +%s vàng.")


# ---------- Mỏ đá ----------

func _mine() -> void:
	var k := _kit
	var rock := GeoKit.rock_mat("ws_cliff", Color(0.56, 0.47, 0.37))
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	# Vách núi đá sau lưng: chồng tảng, chừa cửa hầm ở giữa (x trong [-1.7, 1.7]).
	for i in 46:
		var x := rng.randf_range(-13.0, 13.0)
		var z := rng.randf_range(-16.0, -11.5)
		var s := rng.randf_range(2.4, 4.6) * (1.0 - absf(x) / 30.0)
		var y := rng.randf_range(0.0, 3.2) * (1.0 - absf(x) / 16.0)
		if absf(x) < 1.7 + s * 0.62 and y < 3.6 and z > -15.0:
			x = signf(x + 0.001) * (1.9 + s * 0.62)
		var p := k.p3(Vector2(x, z), y)
		k.bt.mesh(GeoKit.rock_mesh(i), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p), rock)
		_col(p, Vector3(s * 0.95, s * 0.95, s * 0.95), 0.0)
	for i in 5:
		var p := k.p3(Vector2(-3.0 + i * 1.5, -13.0), 4.5 + rng.randf_range(-0.2, 0.4))
		k.bt.mesh(GeoKit.rock_mesh(i + 2), Transform3D(Basis(Vector3.UP, i * 1.9).scaled(Vector3(2.6, 2.0, 3.6)), p), rock)
	_col(k.p3(Vector2(0, -13.0), 4.4), Vector3(6.5, 1.4, 4.0), 0.0)
	# Cửa hầm chống gỗ, đoạn hầm cụt 4 m.
	var dark := GeoKit.flat("ws_adit", Color(0.03, 0.025, 0.02), 1.0)
	_box(dark, Vector3(3.6, 3.4, 0.4), k.p3(Vector2(0, -14.8), 1.6))
	for z: float in [-10.6, -12.2, -13.8]:
		for s: float in [-1.0, 1.0]:
			_box(OutpostKit.m_timber(), Vector3(0.3, 3.0, 0.3), k.p3(Vector2(1.6 * s, z), 1.4))
		_box(OutpostKit.m_timber(), Vector3(3.8, 0.3, 0.34), k.p3(Vector2(0, z), 3.05))
	k.lantern(k.p3(Vector2(-1.25, -12.2), 2.3))
	k.lantern(k.p3(Vector2(1.25, -13.8), 2.3))
	# Đường ray + xe goòng đầy quặng.
	var iron := Settlement.m_iron()
	for s: float in [-0.45, 0.45]:
		k.bt.beam(iron, k.p3(Vector2(s, -13.8), 0.09), k.p3(Vector2(s, 3.0), 0.09), 0.08, 0.08)
	for i in 20:
		k.bt.box(OutpostKit.m_timber(), Vector3(1.35, 0.07, 0.22), Transform3D(Basis(), k.p3(Vector2(0, -13.4 + i * 0.85), 0.04)), 0.02)
	var cb := k.p3(Vector2(0, -1.5), 0.0)
	_box(OutpostKit.m_plank(), Vector3(1.2, 0.7, 1.5), cb + Vector3(0, 0.75, 0))
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.5, 0.5]:
			k.bt.cyl(iron, cb + Vector3(s * 0.45 - 0.06, 0.3, z), cb + Vector3(s * 0.45 + 0.06, 0.3, z), 0.24, 0.24, 12)
	var ore := GeoKit.flat("ws_ore", Color(0.55, 0.42, 0.16), 0.35, 0.8)
	for i in 14:
		k.sm.mesh(GeoKit.rock_mesh(i), Transform3D(Basis(Vector3.UP, i * 2.1).scaled(Vector3.ONE * rng.randf_range(0.18, 0.32)),
				cb + Vector3(rng.randf_range(-0.4, 0.4), 1.15 + rng.randf_range(0.0, 0.18), rng.randf_range(-0.55, 0.55))), ore if i % 3 == 0 else rock)
	# Đống đá đã đẽo, giá tời.
	for i in 4:
		for j in 3 - i / 2:
			_box(Settlement.m_stone(), Vector3(1.2, 0.6, 0.8), k.p3(Vector2(7.0 + j * 1.25, -4.0 + (i % 2) * 0.9), 0.3 + (i / 2) * 0.62), 0.05 * (i + j), true, 0.08)
	var m := k.p3(Vector2(-8.0, -5.0))
	k.bt.cyl(OutpostKit.m_bark(), m - Vector3(0, 0.3, 0), m + Vector3(0, 4.6, 0), 0.18, 0.13, 8)
	k.bt.beam(OutpostKit.m_timber(), m + Vector3(0, 4.3, 0), m + Vector3(2.8, 3.9, 0.6), 0.16, 0.18)
	k.bt.beam(OutpostKit.m_timber(), m + Vector3(0, 2.4, 0), m + Vector3(1.5, 4.1, 0.32), 0.1, 0.1)
	k.sm.cyl(Settlement.m_rope(), m + Vector3(2.8, 3.9, 0.6), m + Vector3(2.8, 1.5, 0.6), 0.015, 0.015, 5)
	_box(Settlement.m_stone(), Vector3(0.9, 0.6, 0.7), m + Vector3(2.8, 1.2, 0.6))
	_col(m + Vector3(0, 2.0, 0), Vector3(0.36, 4.6, 0.36), 0.0)
	k.tent(Vector2(11.0, 5.0), Vector2(-1, 0), 0)
	k.campfire(Vector2(6.5, 5.5))
	k.barrel(Vector2(9.0, 8.0))
	_npc(Vector2(3.0, -6.0), Vector2(0, 1), "shipwright", "Cai mỏ", [
		"Đá ở đây chở đi xây pháo đài suốt dọc bờ. Xe goòng nặng, đừng đứng chắn đường ray.",
		"Trong hầm còn sót ít quặng vàng thợ đánh rơi. Ai nhặt được thì của người đó."])
	_npc(Vector2(-6.0, 1.0), Vector2(0.6, 1), "villager", "Phu đá", [
		"Trạm gác trên đường phía tây bắc dạo này tăng lính. Chắc sợ cướp biển lên bờ."])
	_loot("mo_da", 0, k.p3(Vector2(-0.9, -13.7), 0.4), "[F] Nhặt quặng vàng", 520, "Mấy cục quặng óng ánh trong góc hầm: +%s vàng.")
	_loot("mo_da", 1, k.p3(Vector2(8.2, -2.2), 0.5), "[F] Lục hòm đồ nghề", 240, "Hòm đồ nghề giấu sau đống đá: +%s vàng.", "cargo")


# ---------- Trạm gác ----------

func _guard_post() -> void:
	var k := _kit
	k.watchtower(Vector2(-8.0, -6.0), Vector2(1, 0))
	var deck_y := 5.0 + maxf(k.y_of(Vector2(-8.0, -6.0)), 0.0)
	var base := k.p3(Vector2(-6.4 + 0.45, -6.0))
	(_L["climbs"] as Array).append({"a": k.p3(Vector2(-6.2, -6.0)), "b": Vector3(-6.45, deck_y, -6.0),
		"base": base, "top": Vector3(-7.4, deck_y + 0.05, -6.0),
		"ladder": {"foot": k.p3(Vector2(-6.4, -6.0)), "up": Vector3.UP, "first": 0.3, "gap": 0.32, "len": deck_y - k.p3(Vector2(-6.4, -6.0)).y,
			"out": Vector3.RIGHT, "rad": 0.028, "deep": 0.028, "ground": base.y, "top": deck_y, "rail_up": 0.85}})
	k.palisade(Vector2(-13.0, -12.5), Vector2(13.0, -12.5), Vector2(0, 1), 2.6)
	k.palisade(Vector2(-13.0, -12.5), Vector2(-13.0, 3.0), Vector2(1, 0), 2.6)
	k.palisade(Vector2(13.0, -12.5), Vector2(13.0, 3.0), Vector2(-1, 0), 2.6)
	k.hut(Vector2(7.0, -8.0), Vector2(0, 1), 4.4, 3.4)
	k.campfire(Vector2(1.0, -3.0))
	for i in 3:
		var a := 1.2 + i * 1.9
		k.log_seat(Vector2(1.0, -3.0) + Vector2.from_angle(a) * 2.2, OutpostKit.yaw_of(Vector2.from_angle(a)))
	k.musket_rack(Vector2(-1.5, -10.8), Vector2(0, 1))
	k.kegs(Vector2(10.5, -2.0), 3)
	k.flag(Vector2(-3.0, 6.0), "navy", 8.0, 0.4)
	k.chevaux(Vector2(-9.0, 9.0), 0.25, 4.0)
	k.chevaux(Vector2(10.0, 9.0), -0.25, 4.0)
	k.torch(Vector2(-5.0, 11.0))
	k.torch(Vector2(2.0, 11.0))
	_npc(Vector2(-1.0, 9.0), Vector2(0, 1), "guard", "Đội trưởng trạm gác", [
		"Đường này qua là tới thành. Đi đứng đàng hoàng thì chẳng ai làm khó.",
		"Muốn nhìn xa thì leo lên chòi. Trời trong thấy được cả đèn hải đăng ngoài mũi."])
	_npc(Vector2(3.5, -4.5), Vector2(-0.6, 0.6), "guard", "Lính gác đường", [
		"Phu mỏ kể dưới đồn đổ phía đông còn hầm tiền của quân cũ. Tôi thì chẳng dám ra đó ban đêm."])
	_loot("tram_gac", 0, k.p3(Vector2(9.2, -4.6), 0.4), "[F] Lục rương trực", 300, "Rương trực bỏ quên, có cả một mảnh giấy vẽ tay: +%s vàng.", "map")


# ---------- Chợ ven đường ----------

func _market() -> void:
	var k := _kit
	var goods := [Color(0.85, 0.45, 0.10), Color(0.35, 0.55, 0.15), Color(0.62, 0.20, 0.14), Color(0.80, 0.72, 0.35)]
	var spots_ := [Vector2(-9.0, 2.0), Vector2(-3.0, -5.0), Vector2(5.0, -5.0), Vector2(10.0, 2.0)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in spots_.size():
		var at: Vector2 = spots_[i]
		k.awning(at, 0.0, 3.6, 2.8, i)
		var t := k.p3(at + Vector2(0, 0.7))
		k.table(t, Basis(), 2.4, 0.9)
		_col(t + Vector3(0, 0.42, 0), Vector3(2.4, 0.84, 0.9), 0.0)
		var gm := GeoKit.flat("ws_goods_%d" % i, goods[i], 0.8)
		for j in 26:
			var p := t + Vector3(rng.randf_range(-1.05, 1.05), 0.86, rng.randf_range(-0.33, 0.33))
			k.sm.mesh(GeoKit.rock_mesh(j), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 0.085), p), gm)
		k.sacks(at + Vector2(-1.2, -0.9))
	k.cart(Vector2(1.0, 3.0), 1.2)
	k.campfire(Vector2(1.0, -10.0))
	k.stack(Vector2(-8.0, -7.0), 0.6)
	k.barrel(Vector2(12.5, -4.0))
	_npc(Vector2(-9.0, 1.2), Vector2(0, 1), "villager", "Bà bán cam", [
		"Cam ngọt đây! Đi đường xa mua vài quả cho đỡ khát.",
		"Bờ này giờ có thêm mấy ngọn hải đăng, tàu đi đêm đỡ đâm đá."])
	_npc(Vector2(5.0, -6.0), Vector2(0, 1), "tavern", "Chủ quán nước", [
		"Ngồi nghỉ chân đi. Từ đây đi tiếp là tới phố Kim Sa.",
		"Đồn cổ đổ nát cạnh đường phía đông nam, bọn trẻ bảo trên đỉnh còn đồ chưa ai lấy."])
	_npc(Vector2(10.0, 1.2), Vector2(-0.3, 1), "villager", "Ông bán gốm", [
		"Gốm này từ Làng Lò Gốm chở xuống, gõ thử nghe tiếng là biết."])
	_loot("cho_duong", 0, k.p3(Vector2(1.9, 1.6), 0.5), "[F] Nhặt túi rơi dưới xe", 210, "Một túi tiền ai đánh rơi gầm xe: +%s vàng.")


# ---------- Đồn đổ ----------

func _ruined_fort() -> void:
	var k := _kit
	var st := Settlement.m_ruin()
	var blk := Settlement.m_stone()
	var rng := RandomNumberGenerator.new()
	rng.seed = 53
	# Tường đổ quanh sân: từng khối 2 m cao thấp khác nhau, chừa lối vào phía đường và các chỗ sập.
	for side: Array in [[Vector2(-11, -11), Vector2(11, -11)], [Vector2(-11, -11), Vector2(-11, 9)], [Vector2(11, -11), Vector2(11, 9)], [Vector2(-11, 9), Vector2(-3, 9)], [Vector2(3, 9), Vector2(11, 9)]]:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		var n := int(a.distance_to(b) / 2.0)
		var d := (b - a).normalized()
		for i in n:
			var h := rng.randf_range(0.3, 3.6)
			var q := a + d * (i + 0.5) * (a.distance_to(b) / n)
			if h < 0.8:
				for r in 3:
					var p := q + Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2))
					_box(st, Vector3(0.7, 0.45, 0.55), k.p3(p, 0.18), rng.randf() * TAU, false, 0.1)
				continue
			_box(st, Vector3(0.9, h + 0.6, a.distance_to(b) / n + 0.02), k.p3(q, (h - 0.6) * 0.5), atan2(d.x, d.y), true, 0.1)
	# Bệ tháp còn sót ở góc trong cùng + bậc đá đi lên.
	var top := 3.2
	var c := k.p3(Vector2(-6.0, -6.5))
	_box(blk, Vector3(6.0, top + 0.6, 5.0), c + Vector3(0, (top - 0.6) * 0.5, 0), 0.0, true, 0.1)
	var lo := c + Vector3(9.0, 0.0, 0.0)
	var hi := c + Vector3(3.0, top, 0.0)
	var n_step := 14
	for i in n_step:
		var h := (i + 1) * top / n_step
		var x := lerpf(lo.x, hi.x, (i + 0.5) / n_step)
		_kit.bt.box(blk, Vector3(6.0 / n_step + 0.03, h, 1.8), Transform3D(Basis(), Vector3(x, c.y + h * 0.5, c.z)), 0.03)
	var ramp := GeoKit.beam_xf(lo + (lo - hi).normalized() * 0.4, hi)
	ramp.origin -= ramp.basis.y * 0.15
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 0.3, lo.distance_to(hi) + 0.4)
	cs.shape = bs
	cs.transform = ramp
	_body.add_child(cs)
	# Răng tường còn lại trên bệ.
	for e: Array in [[-2.6, -2.1, 1.3], [-1.2, -2.1, 0.8], [1.6, -2.1, 1.1], [-2.6, 0.0, 0.7], [-2.6, 2.1, 1.5], [-0.4, 2.1, 0.6]]:
		_box(st, Vector3(0.9, float(e[2]), 0.6), c + Vector3(float(e[0]), top + float(e[2]) * 0.5, float(e[1])), 0.0, true, 0.1)
	# Cột cờ gãy và khẩu pháo gỉ.
	k.bt.cyl(OutpostKit.m_timber(), k.p3(Vector2(3.0, -3.0), -0.2), k.p3(Vector2(3.0, -3.0), 2.6), 0.16, 0.13, 8)
	_col(k.p3(Vector2(3.0, -3.0), 1.3), Vector3(0.32, 2.6, 0.32), 0.0)
	k.bt.cyl(OutpostKit.m_timber(), k.p3(Vector2(3.6, -2.2), 0.14), k.p3(Vector2(7.2, 0.4), 0.14), 0.13, 0.1, 8)
	k.cannon(Vector2(6.0, 5.5), Vector2(0, 1))
	k.balls(Vector2(8.3, 5.8))
	_npc(Vector2(1.0, 11.5), Vector2(0, 1), "villager", "Ông lão nhặt củi", [
		"Đồn này bỏ hoang từ hồi ông nội tôi còn trẻ. Lính rút đi vội lắm.",
		"Bệ tháp phía trong còn bậc đá đi lên được. Cẩn thận, đá rêu trơn."])
	_loot("don_do", 0, c + Vector3(-1.2, top + 0.3, 0.3), "[F] Cạy phiến đá lỏng", 650, "Dưới phiến đá là quỹ lương của lính đồn cũ: +%s vàng.")
	_loot("don_do", 1, k.p3(Vector2(-9.6, 6.8), 0.3), "[F] Bới đống gạch vụn", 220, "Vài đồng bạc kẹt trong gạch vụn: +%s vàng.")


## Người đang có mặt ở các nơi đã dựng (Civilians gọi: đánh / bắn trúng được như dân khác).
func live_people() -> Array:
	var out: Array = []
	for id: String in _live:
		out.append_array(_live[id]["people"])
	return out


# ---------- Tương tác ----------

## Lựa chọn F quanh các nơi (world._update_foot gọi): [khoảng cách, tầm, opt].
func foot_options(p: Vector3) -> Array:
	var out: Array = []
	for id: String in _live:
		var L: Dictionary = _live[id]
		var root: Node3D = L["root"]
		if Vector2(p.x - root.global_position.x, p.z - root.global_position.z).length() > 40.0:
			continue
		var xf := root.global_transform
		for n: Node3D in L["people"]:
			if not bool(n.call("civ_up")):
				continue      # đang gục / đã chết: không nói chuyện được
			var fc: float = world.call("face_cost", n.global_position)
			out.append([p.distance_to(n.global_position) + fc, 3.0 + fc, {"type": "npc", "npc": n, "text": tr("[F] Nói chuyện với %s") % tr(str(n.get("display_name")))}])
		for it: Dictionary in L["items"]:
			out.append([p.distance_to(xf * (it.at as Vector3)), 2.2, {"type": "wayside", "item": it, "text": tr(str(it.text))}])
		for cl: Dictionary in L["climbs"]:
			var tw := {"a": xf * (cl.a as Vector3), "b": xf * (cl.b as Vector3), "base": xf * (cl.base as Vector3), "top": xf * (cl.top as Vector3),
				"exit_base": xf * (cl.base as Vector3), "exit_top": xf * (cl.top as Vector3), "name": tr("chòi gác"), "wayside": true,
				"ladder": LadderLine.moved(cl.ladder, xf)}
			out.append([p.distance_to(tw.base), 2.4, {"type": "tower_up", "tower": tw, "text": tr("[F] Leo lên %s") % tw.name}])
			out.append([p.distance_to(tw.top), 2.0, {"type": "tower_down", "tower": tw, "text": tr("[F] Leo xuống")}])
	return out


func take(it: Dictionary) -> void:
	if Game.places.has(it.key):
		return
	Game.places.append(it.key)
	Game.add_gold(int(it.gold))
	Sfx.play("coin")
	Game.say(tr(str(it.say)) % HUD.fmt(int(it.gold)))
	match str(it.extra):
		"map":
			world.call("maybe_map_piece", 1.0)
		"cargo":
			var c := Economy.loot_cargo("pirate", 1, 0.6)
			if c != "":
				Game.say(c)
	if is_instance_valid(it.node):
		(it.node as Node).queue_free()
	for id: String in _live:
		(_live[id]["items"] as Array).erase(it)
	Game.save_game()


## Dấu các nơi đã ghé trên hải đồ (chỉ dấu chấm: dải bờ đã kín chữ; tên có ở biển gỗ tại chỗ).
func draw_map(ci: CanvasItem, c: Vector2, origin: Vector2, scale_m: float, rad: float) -> void:
	var every := all_spots()
	for id: String in every:
		if not Game.places.has(id):
			continue
		var p: Vector3 = every[id]["pos"]
		var v := (Vector2(p.x, p.z) - origin) / scale_m
		if absf(v.x) > rad - 6.0 or absf(v.y) > rad - 6.0:
			continue
		var at := c + v
		ci.draw_circle(at, 4.0, Color(0.18, 0.12, 0.08))
		ci.draw_circle(at, 2.6, Color(0.55, 0.85, 0.45))
