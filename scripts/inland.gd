class_name Inland
extends Node3D
## Đất liền phía trong (ROADMAP AF4 + AF1): đường Thung Mây rẽ từ đường ven biển sau thành Lam Hải, leo qua
## đồi và rừng chừng 1,2 km vào một thung lũng kín, tới Đền Thuyền Đá (scripts/temple.gd). Dọc đường có
## quán nước ở ngã ba, lán thợ săn, miếu Sơn Thần, trại lò than: mỗi nơi có người để hỏi chuyện và vài thứ
## để làm. Đường đăng ký vào Mainland (mặt đường san sẵn, không rải cây, hải đồ tự vẽ), các nơi dừng chân
## san nền như waysides.gd và chỉ dựng hình / người khi tới gần (LOAD_R), huỷ khi đi xa (FREE_R).
## world.gd chỉ gọi vào đây (floor_at, push_out, sight_clear, hold_at, in_bush, foot_options...), phần đền
## chuyển tiếp sang Temple.

const LOAD_R := 420.0
const FREE_R := 560.0
const YARD := 15.0             # bán kính sân san phẳng hẳn
const FEAT_R := 26.0           # hết vùng san
const NPCScript := preload("res://scripts/npc.gd")
const LEG := ["rach_dua", "lam_hai"]        # tuyến ven biển có ngã ba
const JUNCTION_V := 470.0                   # ngã ba ở chừng này dọc bờ (ngoài vòng thành Lam Hải)
## Các điểm lái đường (v dọc bờ, s lùi vào đất liền): men lòng thung thoải nhất sau thành.
const TRAIL := [[560.0, 330.0], [630.0, 470.0], [645.0, 600.0], [640.0, 720.0], [650.0, 820.0],
	[690.0, 900.0], [715.0, 1000.0], [735.0, 1080.0]]
## at: vị trí dọc đường (0 = ngã ba, 1 = cổng đền).
const STOPS := {
	"dl_nga_ba": {"name": "Quán nước Ngã Ba Núi", "at": 0.045},
	"dl_lan_san": {"name": "Lán thợ săn", "at": 0.36},
	"dl_mieu": {"name": "Miếu Sơn Thần", "at": 0.61},
	"dl_lo_than": {"name": "Trại lò than Thung Mây", "at": 0.83},
}

var world: Node
var temple: Temple
var trail := PackedVector2Array()      # đường Thung Mây (toàn cục XZ), ngã ba -> cổng đền
var trail_h := PackedFloat32Array()
var junction := Vector3.ZERO
var spots := {}                # id -> {pos, yaw, road, k (chỉ số điểm đường gần nhất)}
var report := {}               # số liệu đường (kịch bản thử)
var _live := {}                # id -> {root, items, people, acts}
var _tick := 0.0
# Đang dựng:
var _root: Node3D
var _body: StaticBody3D
var _kit: OutpostKit
var _L: Dictionary


func setup(w: Node) -> void:
	world = w
	name = "Inland"
	var ml: Mainland = world.get("mainland")
	if ml == null:
		return
	var t0 := Time.get_ticks_usec()
	temple = Temple.new()
	add_child(temple)
	temple.setup(w, self)
	if not _build_trail(ml):
		return
	for id: String in STOPS:
		_place(ml, id)
	print("Đất liền phía trong: chuẩn bị %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))  # no-tr


## Điểm toàn cục (XZ) ở vị trí dọc bờ v, lùi vào đất liền s mét.
static func at_vs(ml: Mainland, v: float, s: float) -> Vector2:
	return Mainland.SW * (ml.coast_u(v) + s) + Mainland.ALONG * v


# ---------- Đường ----------

func _build_trail(ml: Mainland) -> bool:
	var li := ml.road_ends.find(LEG)
	if li < 0:
		push_warning("Inland: không thấy tuyến ven biển để rẽ")  # no-tr
		return false
	var leg: PackedVector2Array = ml.roads[li]
	var jk := 0
	var best := 1e9
	for k in leg.size():
		var d := absf(Mainland.along(leg[k].x, leg[k].y) - JUNCTION_V)
		if d < best:
			best = d
			jk = k
	var J := leg[jk]
	var jh := ml.road_at(J.x, J.y).y
	junction = Vector3(J.x, jh, J.y)
	var ctrl := PackedVector2Array([J])
	for e: Array in TRAIL:
		ctrl.append(at_vs(ml, float(e[0]), float(e[1])))
	ctrl.append(temple.road_end())
	# Đường cong mềm qua các điểm lái, mỗi khúc chừng 12 m.
	var pts := PackedVector2Array()
	for i in ctrl.size() - 1:
		var a := ctrl[i]
		var b := ctrl[i + 1]
		var pre := ctrl[maxi(i - 1, 0)]
		var post := ctrl[mini(i + 2, ctrl.size() - 1)]
		var n := maxi(2, int(ceil(a.distance_to(b) / 12.0)))
		for k in n:
			pts.append(a.cubic_interpolate(b, pre, post, k / float(n)))
	pts.append(ctrl[ctrl.size() - 1])
	var n2 := pts.size() - 1
	# Độ cao mặt đường như Mainland._build_roads: đất gốc làm mượt rồi giới hạn dốc, hai đầu ghim.
	var hs := PackedFloat32Array()
	var h0 := PackedFloat32Array()
	for p: Vector2 in pts:
		var hh := maxf(ml.height(p.x, p.y), 1.6)
		hs.append(hh)
		h0.append(hh)
	h0[0] = jh
	# Sân đền san phẳng ra ngoài cổng chừng 40 m: mặt đường phải lên tới độ cao sân từ mép đó.
	var flat_c := temple.to_g2(Vector2(0, 22.0))
	var ne := n2
	while ne > 1 and pts[ne - 1].distance_to(flat_c) < 64.0:
		ne -= 1
	for k0 in range(ne, n2 + 1):
		hs[k0] = temple.h0
		h0[k0] = temple.h0
	for pass_i in 3:
		var sm := hs.duplicate()
		for k2 in range(1, ne):
			var acc := 0.0
			var cnt := 0
			for j in range(maxi(0, k2 - 4), mini(n2, k2 + 4) + 1):
				acc += hs[j]
				cnt += 1
			sm[k2] = acc / cnt
		hs = sm
	for it in 30:
		hs[0] = h0[0]
		for k3 in range(1, ne + 1):
			var d2 := pts[k3].distance_to(pts[k3 - 1])
			hs[k3] = clampf(hs[k3], hs[k3 - 1] - Mainland.ROAD_GRADE * d2, hs[k3 - 1] + Mainland.ROAD_GRADE * d2)
		hs[ne] = h0[ne]
		for k4 in range(ne - 1, -1, -1):
			var d3 := pts[k4].distance_to(pts[k4 + 1])
			hs[k4] = clampf(hs[k4], hs[k4 + 1] - Mainland.ROAD_GRADE * d3, hs[k4 + 1] + Mainland.ROAD_GRADE * d3)
	hs[0] = h0[0]
	var max_cut := 0.0
	var max_fill := 0.0
	var max_grade := 0.0
	var length := 0.0
	for k5 in n2:
		var seg := ml._sa.size()
		ml._sa.append(pts[k5])
		ml._sb.append(pts[k5 + 1])
		ml._sha.append(hs[k5])
		ml._shb.append(hs[k5 + 1])
		var dl := pts[k5].distance_to(pts[k5 + 1])
		length += dl
		max_cut = maxf(max_cut, h0[k5] - hs[k5])
		max_fill = maxf(max_fill, hs[k5] - h0[k5])
		max_grade = maxf(max_grade, absf(hs[k5 + 1] - hs[k5]) / maxf(dl, 0.1))
		var lo := Vector2i(int(floor((minf(pts[k5].x, pts[k5 + 1].x) - 16.0) / Mainland.ROAD_CELL)), int(floor((minf(pts[k5].y, pts[k5 + 1].y) - 16.0) / Mainland.ROAD_CELL)))
		var hi := Vector2i(int(floor((maxf(pts[k5].x, pts[k5 + 1].x) + 16.0) / Mainland.ROAD_CELL)), int(floor((maxf(pts[k5].y, pts[k5 + 1].y) + 16.0) / Mainland.ROAD_CELL)))
		for gy in range(lo.y, hi.y + 1):
			for gx in range(lo.x, hi.x + 1):
				var key := Vector2i(gx, gy)
				var arr: PackedInt32Array = ml._sgrid.get(key, PackedInt32Array())
				arr.append(seg)
				ml._sgrid[key] = arr
	ml.roads.append(pts)
	ml.road_ends.append(["nga_ba_nui", "den_thuyen_da"])
	trail = pts
	trail_h = hs
	report = {"len": snappedf(length, 1.0), "segs": n2, "rise": snappedf(temple.h0 - jh, 0.1), "max_cut": snappedf(max_cut, 0.1),
		"max_fill": snappedf(max_fill, 0.1), "max_grade": snappedf(max_grade, 0.001)}
	print("Đường Thung Mây: ", report)  # no-tr
	return true


## Chọn chỗ bằng cạnh đường cho một nơi dừng chân (cùng cách với Waysides._place), san nền + lối đất ra đường.
func _place(ml: Mainland, id: String) -> void:
	var t0 := float(STOPS[id]["at"])
	var best := {}
	var best_s := -1e9
	# Lượt đầu đòi chỗ khá bằng; không có (sườn dốc) thì lượt hai nới ra, vùng san sẽ bạt sườn nhiều hơn.
	for pass_i in 2:
		var max_span := 9.0 if pass_i == 0 else 15.0
		var max_dh := 4.5 if pass_i == 0 else 6.5
		for k in 41:
			var t := t0 + (k - 20) * 0.004
			var i := clampi(int(t * (trail.size() - 1)), 1, trail.size() - 2)
			var a := trail[i]
			var dir := (trail[i + 1] - a).normalized()
			for side: float in [-1.0, 1.0]:
				for off: float in [25.0, 30.0, 37.0]:
					var c := a + Vector2(-dir.y, dir.x) * side * off
					if ml._in_site(c.x, c.y, FEAT_R + 16.0) or ml.road_at(c.x, c.y).x < off - 4.0:
						continue
					if Vector2(c.x - temple.center.x, c.y - temple.center.y).length() < Temple.FEAT_R * 1.2 + FEAT_R * 2.0:
						continue
					var rh := trail_h[i]
					var lo := 1e9
					var hi := -1e9
					for j in 17:
						var q := c + (Vector2.ZERO if j == 16 else Vector2.from_angle(TAU * j / 16.0) * (YARD + 2.0))
						var h := ml.height(q.x, q.y)
						lo = minf(lo, h)
						hi = maxf(hi, h)
					var ch := ml.height(c.x, c.y)
					if lo < 2.4 or hi - lo > max_span or absf(ch - rh) > max_dh:
						continue
					var s := -(hi - lo) * 3.0 - absf(ch - rh) * 2.0 - absf(t - t0) * 60.0 - off * 0.05
					if s > best_s:
						best_s = s
						best = {"pos": Vector3(c.x, ch, c.y), "yaw": atan2(a.x - c.x, a.y - c.y), "road": a, "k": i, "span": snappedf(hi - lo, 0.1)}
		if not best.is_empty():
			break
	if best.is_empty():
		push_warning("Inland: không tìm được chỗ cho %s" % id)  # no-tr
		return
	spots[id] = best
	var p: Vector3 = best["pos"]
	var c2 := Vector2(p.x, p.z)
	ml._feat.append({"o": c2, "r": 38.0, "port": false, "isl": null, "flats": [[c2, FEAT_R, p.y]],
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
	for id: String in spots:
		var sp: Vector3 = spots[id]["pos"]
		var d := Vector2(p.x - sp.x, p.z - sp.z).length()
		if d < LOAD_R and not _live.has(id) and not built:
			build(id)
			built = true
		elif d > FREE_R and _live.has(id):
			(_live[id]["root"] as Node).queue_free()
			_live.erase(id)
		if d < 40.0 and not Game.places.has(id) and not bool(world.call("player_aboard")):
			Game.places.append(id)
			Game.say(tr("Đã tới %s. Ghi lên hải đồ.") % tr(str(STOPS[id]["name"])))
			Sfx.play("bell", null, -12.0)
			Game.save_game()


# ---------- Dựng một nơi ----------

func build(id: String) -> void:
	if _live.has(id) or not spots.has(id):
		return
	var sp: Dictionary = spots[id]
	var ml: Mainland = world.get("mainland")
	_root = Node3D.new()
	_root.name = "Inland_" + id
	add_child(_root)
	_root.global_transform = Transform3D(Basis(Vector3.UP, float(sp["yaw"])), sp["pos"])
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	_root.add_child(_body)
	var dummy := Island.new()       # OutpostKit cần một Island để gắn đèn lửa; va chạm đi hết vào _body
	dummy.collision_layer = 0
	_root.add_child(dummy)
	var xf := _root.global_transform
	var ground := func(at: Vector2) -> float:
		var g := xf * Vector3(at.x, 0, at.y)
		return ml.height(g.x, g.z) - xf.origin.y
	_kit = OutpostKit.new().setup(dummy, _root, ground, Vector3.ZERO, hash(id))
	_kit.solid = func(c: Vector3, size: Vector3, yaw: float) -> void: _col(c, size, yaw)
	_L = {"root": _root, "items": [], "people": [], "acts": []}
	match id:
		"dl_nga_ba":
			_tea_stall()
		"dl_lan_san":
			_hunter_lodge()
		"dl_mieu":
			_shrine()
		"dl_lo_than":
			_charcoal_camp()
	_name_board(id)
	_trail_props(id, int(sp["k"]))
	_kit.flush("Inland")
	_live[id] = _L
	_root = null
	_body = null
	_kit = null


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


func _npc(at: Vector2, face: Vector2, outfit: String, display: String, lines: Array) -> Node3D:
	var n := Node3D.new()
	n.set_script(NPCScript)
	_root.add_child(n)
	n.position = _kit.p3(at)
	n.call("setup", outfit, display, "wayside", lines)
	n.rotation.y = atan2(face.x, face.y)
	n.set("look_target", world.get("character"))
	_col(n.position + Vector3(0, 0.9, 0), Vector3(0.5, 1.8, 0.5), 0.0)      # không đi xuyên người
	(_L["people"] as Array).append(n)
	return n


## Thứ nhặt được một lần (lưu ở Game.places).
func _loot(key: String, at: Vector3, text: String, gold: int, say: String) -> void:
	if Game.places.has(key):
		return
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
	(_L["items"] as Array).append({"key": key, "at": at, "text": text, "gold": gold, "say": say, "node": spark})


## Việc làm được nhiều lần tại chỗ (uống nước, thắp nhang, đọc biển...): fn tự lo kết quả.
func _act(at: Vector3, r: float, text: String, fn: Callable) -> void:
	(_L["acts"] as Array).append({"at": at, "r": r, "text": text, "fn": fn})


func _board(b: Vector3, yaw: float, text: String, w := 1.7) -> void:
	var bs := Basis(Vector3.UP, yaw)
	_kit.bt.cyl(OutpostKit.m_timber(), b - Vector3(0, 0.4, 0), b + Vector3(0, 2.3, 0), 0.09, 0.07, 7)
	_kit.bt.box(OutpostKit.m_plank(), Vector3(w, 0.45, 0.07), Transform3D(bs, b + Vector3(0, 1.95, 0)), 0.02)
	_col(b + Vector3(0, 1.1, 0), Vector3(0.2, 2.3, 0.2), 0.0)
	for s: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = text
		l.font_size = 40
		l.pixel_size = 0.0032
		l.outline_size = 4
		l.modulate = Color(0.96, 0.9, 0.72)
		l.double_sided = false
		l.width = w * 290.0
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.position = b + Vector3(0, 1.95, 0) + bs * Vector3(0, 0, 0.045 * s)
		l.rotation.y = yaw + (0.0 if s > 0.0 else PI)
		l.visibility_range_end = 60.0
		_root.add_child(l)


func _name_board(id: String) -> void:
	_board(_kit.p3(Vector2(4.4, 13.6)), 0.0, tr(str(STOPS[id]["name"])))


## Chỗ ngồi đơn sơ: thân gỗ xẻ đôi kê trên hai khúc.
func _bench(at: Vector2, yaw: float, ln := 1.8) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var b := _kit.p3(at)
	_kit.bt.box(OutpostKit.m_plank(), Vector3(ln, 0.09, 0.34), Transform3D(bs, b + Vector3(0, 0.45, 0)), 0.02)
	for s: float in [-1.0, 1.0]:
		_kit.bt.cyl(OutpostKit.m_bark(), b + bs * Vector3(s * (ln * 0.5 - 0.22), -0.1, 0), b + bs * Vector3(s * (ln * 0.5 - 0.22), 0.41, 0), 0.13, 0.12, 8)
	_col(b + Vector3(0, 0.25, 0), Vector3(ln, 0.5, 0.36), yaw)


## Cột mốc đá khắc ba vạch sóng (dấu của người Sóng Đá), cao ngang hông.
func _milestone(at: Vector2, yaw: float) -> void:
	var st := Settlement.m_ruin()
	var b := _kit.p3(at, -0.3)
	var bs := Basis(Vector3.UP, yaw)
	_kit.bt.box(st, Vector3(0.46, 1.35, 0.34), Transform3D(bs * Basis(Vector3.RIGHT, 0.05), b + Vector3(0, 0.67, 0)), 0.08)
	_kit.bt.box(st, Vector3(0.62, 0.2, 0.5), Transform3D(bs, b + Vector3(0, 0.22, 0)), 0.05)
	var dark := GeoKit.flat("dl_carve", Color(0.16, 0.15, 0.14), 0.95)
	for i in 3:
		for j in 3:
			var q := b + bs * Vector3(-0.13 + j * 0.13, 0.78 + i * 0.16 + (0.03 if j == 1 else 0.0), 0.176)
			_kit.sm.box(dark, Vector3(0.12, 0.03, 0.02), Transform3D(bs * Basis(Vector3.FORWARD, 0.5 if j != 1 else -0.5), q), 0.0)
	_col(b + Vector3(0, 0.67, 0), Vector3(0.5, 1.35, 0.4), yaw)


## Đồ dọc đường gần nơi này: cột mốc đá mỗi chừng 110 m, biển lớn ở ngã ba, cổng đá ở cửa thung.
func _trail_props(id: String, k: int) -> void:
	var inv := _root.global_transform.affine_inverse()
	var n := trail.size() - 1
	var ids := spots.keys()
	var step := 9
	var i := step
	while i < n - 2:
		# Mỗi cột mốc thuộc nơi dừng chân gần nó nhất (theo chỉ số điểm đường).
		var owner := ""
		var bd := 1 << 30
		for sid: String in ids:
			var dk := absi(int(spots[sid]["k"]) - i)
			if dk < bd:
				bd = dk
				owner = sid
		if owner == id:
			var a := trail[i]
			var dir := (trail[i + 1] - a).normalized()
			var side := 1.0 if (i / step) % 2 == 0 else -1.0
			var g := a + Vector2(-dir.y, dir.x) * side * (Mainland.ROAD_W + 1.4)
			var l := inv * Vector3(g.x, 0, g.y)
			var ld := inv.basis * Vector3(dir.x, 0, dir.y)
			_milestone(Vector2(l.x, l.z), atan2(ld.x, ld.z) + PI * 0.5 * side + PI * 0.5)
		i += step
	if id == "dl_nga_ba":
		# Biển chỉ đường ở đúng ngã ba, mũi tên chỉ lên núi.
		var dir0 := (trail[2] - trail[0]).normalized()
		var g0 := trail[0] + dir0 * 7.0 + Vector2(-dir0.y, dir0.x) * (Mainland.ROAD_W + 2.0)
		var l0 := inv * Vector3(g0.x, 0, g0.y)
		var ld0 := inv.basis * Vector3(dir0.x, 0, dir0.y)
		var b := _kit.p3(Vector2(l0.x, l0.z))
		_board(b, atan2(ld0.x, ld0.z) + PI * 0.5, tr("Đường Thung Mây ↑ Đền Thuyền Đá"), 2.3)
		_act(b + Vector3(0, 1.2, 0), 2.6, "[F] Đọc biển chỉ đường", func() -> void:
			Game.say(tr("Biển gỗ cũ: «Đường Thung Mây. Lán thợ săn, miếu Sơn Thần, lò than. Cuối đường: Đền Thuyền Đá, %d m.»") % int(float(report.get("len", 1200.0))))
			temple.mark("dc:nga_ba"))
	if id == "dl_lo_than":
		# Cổng đá cửa thung: hai trụ đá dựng và một phiến gác ngang, đường chui qua giữa.
		var gi := clampi(int(0.925 * n), 1, n - 1)
		var a2 := trail[gi]
		var d2 := (trail[gi + 1] - a2).normalized()
		var st := Settlement.m_ruin()
		var tops: Array = []
		for side2: float in [-1.0, 1.0]:
			var g2 := a2 + Vector2(-d2.y, d2.x) * side2 * (Mainland.ROAD_W + 1.3)
			var l2 := inv * Vector3(g2.x, 0, g2.y)
			var b2 := _kit.p3(Vector2(l2.x, l2.z), -0.5)
			var yaw2 := atan2((inv.basis * Vector3(d2.x, 0, d2.y)).x, (inv.basis * Vector3(d2.x, 0, d2.y)).z)
			_box(st, Vector3(1.3, 5.6, 1.1), b2 + Vector3(0, 2.8, 0), yaw2 + 0.06 * side2, true, 0.16)
			tops.append(b2 + Vector3(0, 5.6, 0))
		var mid: Vector3 = ((tops[0] as Vector3) + (tops[1] as Vector3)) * 0.5
		var span := (tops[0] as Vector3).distance_to(tops[1])
		var lxf := GeoKit.beam_xf(tops[0], tops[1])
		lxf.origin = mid + Vector3(0, 0.35, 0)
		_kit.bt.box(st, Vector3(1.25, 0.9, span + 2.0), lxf, 0.14)
		var cs := CollisionShape3D.new()
		var bsh := BoxShape3D.new()
		bsh.size = Vector3(1.25, 0.9, span + 2.0)
		cs.shape = bsh
		cs.transform = lxf
		_body.add_child(cs)


# ---------- Quán nước ngã ba ----------

func _tea_stall() -> void:
	var k := _kit
	k.awning(Vector2(-4.0, -4.5), 0.0, 5.2, 3.6, 2)
	var t := k.p3(Vector2(-4.0, -4.2))
	k.table(t, Basis(), 2.6, 0.9)
	_col(t + Vector3(0, 0.42, 0), Vector3(2.6, 0.84, 0.9), 0.0)
	for i in 4:
		k.mug(t + Vector3(-0.9 + i * 0.6, 0.86, 0.1 * (i % 2)))
	# Ấm đất trên bếp ba ông đầu rau.
	var clay := GeoKit.flat("dl_clay", Color(0.50, 0.30, 0.20), 0.9)
	var hb := k.p3(Vector2(-7.6, -5.2))
	for i in 3:
		var a := TAU * i / 3.0
		k.bt.mesh(GeoKit.rock_mesh(i + 3), Transform3D(Basis().scaled(Vector3(0.22, 0.26, 0.22)), hb + Vector3(cos(a) * 0.3, 0.1, sin(a) * 0.3)), clay)
	TownProps.put(k.bt, clay, TownProps.lathe("dl_pot", [Vector2(0.0, 0.0), Vector2(0.26, 0.04), Vector2(0.32, 0.2), Vector2(0.24, 0.38), Vector2(0.12, 0.42), Vector2(0.14, 0.48)], 10), Transform3D(Basis(), hb + Vector3(0, 0.3, 0)))
	_col(hb + Vector3(0, 0.3, 0), Vector3(0.8, 0.7, 0.8), 0.0)
	_bench(Vector2(-4.0, -2.6), 0.0, 2.4)
	_bench(Vector2(1.5, -4.0), 1.2)
	k.kegs(Vector2(-0.6, -7.2), 2)
	k.sacks(Vector2(-8.6, -2.4))
	k.cart(Vector2(6.5, -5.5), 0.7)
	k.torch(Vector2(-0.2, 2.5))
	# Gánh hàng của người phu đặt cạnh ghế.
	for s: float in [-0.7, 0.7]:
		TownProps.put(k.bt, OutpostKit.m_wicker(), TownProps.lathe("dl_basket", [Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.38, 0.32), Vector2(0.34, 0.34)], 10), Transform3D(Basis(), k.p3(Vector2(3.4 + s, -1.6))))
	k.bt.cyl(OutpostKit.m_timber(), k.p3(Vector2(2.6, -1.6), 0.4), k.p3(Vector2(4.2, -1.6), 0.4), 0.03, 0.03, 6)
	_col(k.p3(Vector2(3.4, -1.6), 0.2), Vector3(1.9, 0.4, 0.8), 0.0)
	var foe := temple.foe_people()
	var ba := _npc(Vector2(-4.0, -5.6), Vector2(0, 1), "villager", "Bà bán nước chè", [
		"Chè Đồi Chè đấy, uống một bát cho mát ruột rồi hẵng leo dốc.",
		"Đường này lên Thung Mây. Cuối thung có ngôi đền đá cổ lắm, hình như dựng từ trước cả thời có thành Lam Hải.",
		tr("Mấy hôm trước có một toán %s kéo lên đó, mang cả cuốc xẻng. Chưa thấy đứa nào quay xuống.") % foe])
	ba.set_meta("inland_rumor", true)
	_npc(Vector2(2.2, -2.9), Vector2(-1, 0.3), "sailor", "Phu gánh hàng", [
		"Tôi gánh gạo lên lò than rồi về trong ngày. Quá miếu Sơn Thần là không ai dám đi tiếp nữa.",
		"Thợ săn trên lán bảo có người lạ vào đền một mình hồi năm ngoái, để lại cả tay nải, không thấy ra."])
	_act(t + Vector3(0.9, 0.9, 0.3), 2.4, "[F] Uống bát nước chè (5 vàng)", func() -> void:
		var ch: Node = world.get("character")
		if Game.gold < 5:
			Game.say(tr("Không đủ 5 vàng."))
			return
		Game.add_gold(-5)
		ch.set("hp", minf(float(ch.get("max_hp")), float(ch.get("hp")) + 30.0))
		Sfx.play("coin", null, -8.0)
		Game.say(tr("Bát chè nóng, chát rồi ngọt dần. Đỡ mỏi hẳn (+30 máu).")))
	_loot("dl_nga_ba_0", k.p3(Vector2(6.9, -4.3), 0.5), "[F] Nhặt túi rơi cạnh xe", 140, "Một túi tiền lẻ ai đánh rơi cạnh bánh xe: +%s vàng.")


# ---------- Lán thợ săn ----------

func _hunter_lodge() -> void:
	var k := _kit
	k.hut(Vector2(-6.5, -6.5), Vector2(0.3, 1), 4.6, 3.6)
	k.meat_rack(Vector2(5.5, -7.5), 0.3)
	k.hammock(Vector2(7.5, -1.5), 1.2, 1)
	k.campfire(Vector2(0.5, -2.5))
	for i in 3:
		var a := 0.9 + i * 2.0
		k.log_seat(Vector2(0.5, -2.5) + Vector2.from_angle(a) * 2.3, OutpostKit.yaw_of(Vector2.from_angle(a)))
	k.barrel(Vector2(-2.6, -8.4), 0.9)
	k.grindstone(Vector2(-10.0, -1.5), 0.6)
	# Da thú căng trên khung gỗ.
	var hide := GeoKit.flat("dl_hide", Color(0.47, 0.34, 0.22), 0.95, 0.0, 0.0, true)
	for e: Array in [[-10.5, 4.0, 0.5], [10.5, 5.0, -0.6]]:
		var b := k.p3(Vector2(float(e[0]), float(e[1])))
		var bs := Basis(Vector3.UP, float(e[2]))
		for s: float in [-1.0, 1.0]:
			k.bt.cyl(OutpostKit.m_bark(), b + bs * Vector3(s * 0.9, -0.3, 0), b + bs * Vector3(s * 0.9, 2.0, 0), 0.06, 0.05, 6)
		for y: float in [0.35, 1.9]:
			k.bt.beam(OutpostKit.m_bark(), b + bs * Vector3(-1.0, y, 0), b + bs * Vector3(1.0, y, 0), 0.05, 0.05)
		k.sm.box(hide, Vector3(1.35, 1.15, 0.02), Transform3D(bs, b + Vector3(0, 1.12, 0)), 0.0)
		_col(b + Vector3(0, 1.0, 0), Vector3(2.0, 2.0, 0.2), float(e[2]))
	# Bia tập bắn: khúc gỗ dựng có vòng sơn.
	var tb := k.p3(Vector2(11.0, -9.5))
	k.bt.cyl(OutpostKit.m_cut(), tb + Vector3(0, 0.9, -0.12), tb + Vector3(0, 0.9, 0.12), 0.55, 0.55, 14)
	k.bt.cyl(OutpostKit.m_bark(), tb - Vector3(0, 0.3, 0), tb + Vector3(0, 0.5, 0), 0.1, 0.09, 6)
	k.sm.cyl(GeoKit.flat("dl_red", Color(0.62, 0.14, 0.10), 0.8), tb + Vector3(0, 0.9, 0.12), tb + Vector3(0, 0.9, 0.135), 0.2, 0.2, 12)
	_col(tb + Vector3(0, 0.75, 0), Vector3(1.1, 1.5, 0.3), 0.0)
	_npc(Vector2(-1.8, 0.8), Vector2(0.2, 1), "shipwright", "Lão thợ săn", [
		"Rừng này lợn lòi nhiều hơn người. Đi đường thì cứ giữa lối mà đi, đừng rẽ bậy.",
		"Năm ngoái có một ông khách lạ ngủ nhờ lán tôi một đêm, sáng ra lên đền, từ đó biệt tăm. Tay nải ông ấy còn treo trong vách kia.",
		"Đền có hai lớp: bọn đào bới chỉ vào được lớp ngoài. Cửa đá phía trong chưa ai mở nổi."])
	_act(k.p3(Vector2(-6.2, -4.3), 1.2), 2.4, "[F] Xem tay nải treo vách", func() -> void: temple.read_note(1))
	_loot("dl_lan_san_0", k.p3(Vector2(9.3, 2.6), 0.3), "[F] Gỡ bẫy thú bỏ quên", 180, "Cái bẫy cũ kẹp một túi da, bên trong còn tiền: +%s vàng.")


# ---------- Miếu Sơn Thần ----------

func _shrine() -> void:
	var k := _kit
	var st := Settlement.m_stone()
	var old := Settlement.m_ruin()
	var c := k.p3(Vector2(0, -6.0))
	# Nền đá ba bậc, am thờ nhỏ lợp ngói, lư hương, hai cột đèn đá.
	for i in 3:
		_box(st, Vector3(7.0 - i * 1.0, 0.25, 5.4 - i * 0.9), c + Vector3(0, 0.12 + i * 0.25, 0), 0.0, true, 0.05)
	var top := c + Vector3(0, 0.75, 0)
	for s: float in [-1.0, 1.0]:
		_box(old, Vector3(0.3, 1.7, 2.0), top + Vector3(s * 1.2, 0.85, -0.4))
	_box(old, Vector3(2.7, 1.7, 0.3), top + Vector3(0, 0.85, -1.4))
	var tile := GeoKit.mat("roof_tile", Color(0.62, 0.42, 0.36))
	for s: float in [-1.0, 1.0]:
		k.bt.box(tile, Vector3(1.9, 0.12, 2.8), Transform3D(Basis(Vector3.FORWARD, -0.5 * s), top + Vector3(s * 0.78, 2.05, -0.4)), 0.03)
	k.bt.beam(OutpostKit.m_timber(), top + Vector3(0, 2.45, -1.8), top + Vector3(0, 2.45, 1.0), 0.14, 0.14)
	# Tượng Sơn Thần ngồi (khối đá mòn) trong am.
	var idol := GeoKit.rock_mat("dl_idol", Color(0.50, 0.48, 0.44))
	k.bt.mesh(GeoKit.rock_mesh(4), Transform3D(Basis().scaled(Vector3(0.5, 0.62, 0.42)), top + Vector3(0, 0.55, -0.8)), idol)
	k.bt.mesh(GeoKit.rock_mesh(7), Transform3D(Basis().scaled(Vector3(0.26, 0.28, 0.26)), top + Vector3(0, 1.22, -0.8)), idol)
	var urn := TownProps.lathe("dl_urn", [Vector2(0.0, 0.0), Vector2(0.22, 0.0), Vector2(0.18, 0.1), Vector2(0.34, 0.32), Vector2(0.38, 0.5), Vector2(0.3, 0.56), Vector2(0.0, 0.5)], 12)
	TownProps.put(k.bt, Settlement.m_iron(), urn, Transform3D(Basis(), top + Vector3(0, 0.0, 0.9)))
	_col(top + Vector3(0, 0.3, 0.9), Vector3(0.8, 0.6, 0.8), 0.0)
	for i in 5:
		k.sm.cyl(GeoKit.flat("dl_incense", Color(0.60, 0.20, 0.14), 0.9), top + Vector3(-0.12 + i * 0.06, 0.5, 0.9), top + Vector3(-0.14 + i * 0.07, 0.95, 0.9 + (i % 2) * 0.03), 0.008, 0.008, 4, false)
	for s: float in [-1.0, 1.0]:
		var lb := k.p3(Vector2(s * 4.6, -2.5), -0.1)
		_box(st, Vector3(0.5, 0.3, 0.5), lb + Vector3(0, 0.15, 0))
		k.bt.cyl(st, lb + Vector3(0, 0.3, 0), lb + Vector3(0, 1.4, 0), 0.13, 0.11, 8)
		k.bt.box(st, Vector3(0.5, 0.42, 0.5), Transform3D(Basis(), lb + Vector3(0, 1.62, 0)), 0.06)
		k.bt.box(st, Vector3(0.74, 0.12, 0.74), Transform3D(Basis(), lb + Vector3(0, 1.9, 0)), 0.04)
		_col(lb + Vector3(0, 1.0, 0), Vector3(0.5, 2.0, 0.5), 0.0)
		k.lantern(lb + Vector3(0, 1.62, 0.0), s > 0.0)
	# Cây cổ thụ sau miếu, dây vải đỏ buộc quanh gốc.
	var tree := k.p3(Vector2(-6.5, -10.0), -0.2)
	_root.add_child(_tree(tree, 9.5))
	_col(tree + Vector3(0, 2.0, 0), Vector3(1.1, 4.0, 1.1), 0.0)
	k.sm.cyl(GeoKit.flat("dl_red", Color(0.62, 0.14, 0.10), 0.8), tree + Vector3(0, 1.3, 0), tree + Vector3(0, 1.5, 0), 0.5, 0.5, 12, false)
	_bench(Vector2(6.5, -1.0), 1.3)
	k.bucket(k.p3(Vector2(4.8, -6.6)))
	var foe := temple.foe_people()
	var tu := _npc(Vector2(4.0, 1.5), Vector2(-0.3, 1), "merchant", "Ông từ giữ miếu", [
		"Người Sóng Đá chạy cơn Sóng Cả lên tới thung này, khiêng theo cả con thuyền của vua họ. Thuyền hoá đá, họ dựng đền quanh nó.",
		"Trong đền có lệ: muốn vào chỗ thuyền nằm thì chỉ được bước trên sóng. Tôi nghe các cụ kể vậy, chứ chưa ai dám thử.",
		tr("Toán %s lên đó hôm kia ồn ào lắm. Sơn Thần không ưa kẻ đào bới. Ngươi lên thì đi cho khẽ.") % foe])
	tu.set_meta("inland_rumor", true)
	_act(top + Vector3(0, 0.6, 1.6), 2.2, "[F] Thắp nén nhang", func() -> void:
		var ch: Node = world.get("character")
		var day := Game.day_count
		if int(get_meta("incense_day", -99)) == day:
			Game.say(tr("Nén nhang lúc nãy còn cháy dở."))
			return
		set_meta("incense_day", day)
		ch.set("hp", float(ch.get("max_hp")))
		Sfx.play("bell", null, -10.0)
		Game.say(tr("Khói nhang bay thẳng lên tán cây. Người nhẹ hẳn (hồi đầy máu).")))
	_loot("dl_mieu_0", k.p3(Vector2(-8.6, -8.2), 0.3), "[F] Nhặt vật trong hốc rễ cây", 160, "Trong hốc rễ có gói vải dầu ai gửi Sơn Thần giữ hộ rồi quên: +%s vàng.")


## Một cây to (model Kenney Nature đã có trong repo), dùng lại mesh gộp sẵn của Mainland.
func _tree(base: Vector3, scale_k: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var near := TreeMesh.for_model("tree_oak_dark")
	mi.mesh = near if near != null else Island._merged(Mainland.NATURE + "tree_oak_dark.glb")
	mi.transform = Transform3D(Basis(Vector3.UP, 1.3).scaled(Vector3.ONE * scale_k), base)
	mi.visibility_range_end = 600.0
	return mi


# ---------- Trại lò than ----------

func _charcoal_camp() -> void:
	var k := _kit
	var earth := GeoKit.mat("dirt", Color(0.36, 0.30, 0.25))
	var soot := GeoKit.flat("dl_soot", Color(0.07, 0.065, 0.06), 1.0)
	# Ba lò than đắp đất hình vòm, một lò đang om khói.
	var kiln := TownProps.lathe("dl_kiln", [Vector2(1.0, 0.0), Vector2(1.02, 0.35), Vector2(0.86, 0.75), Vector2(0.5, 1.0), Vector2(0.16, 1.08), Vector2(0.0, 1.08)], 14)
	var at_k := [Vector2(-8.0, -7.0), Vector2(-2.5, -9.5), Vector2(3.5, -8.0)]
	for i in at_k.size():
		var b := k.p3(at_k[i], -0.15)
		var r := 2.2 - i * 0.15
		TownProps.put(k.bt, earth, kiln, Transform3D(Basis().scaled(Vector3(r, 1.9, r)), b))
		k.bt.box(soot, Vector3(0.7, 0.8, 0.3), Transform3D(Basis(), b + Vector3(0, 0.4, r * 0.98)), 0.05)
		_col(b + Vector3(0, 1.0, 0), Vector3(r * 1.7, 2.0, r * 1.7), 0.0)
		if i == 1:
			_root.add_child(_smoke(b + Vector3(0, 2.1, 0)))
	# Đống gỗ xẻ chờ vào lò, đống than đã ra lò.
	for row in 3:
		for j in 5 - row:
			var a := k.p3(Vector2(7.5 + j * 0.42 + row * 0.21, -3.6), 0.2 + row * 0.36)
			k.bt.cyl(OutpostKit.m_bark(), a + Vector3(0, 0, -1.1), a + Vector3(0, 0, 1.1), 0.2, 0.19, 7)
	_col(k.p3(Vector2(8.4, -3.6), 0.55), Vector3(2.3, 1.1, 2.3), 0.0)
	var coal := k.p3(Vector2(-11.0, 0.5), -0.1)
	TownProps.put(k.bt, soot, TownProps.lathe("dl_heap", [Vector2(1.0, 0.0), Vector2(0.7, 0.4), Vector2(0.3, 0.72), Vector2(0.0, 0.8)], 10), Transform3D(Basis().scaled(Vector3(1.6, 1.3, 1.6)), coal))
	_col(coal + Vector3(0, 0.45, 0), Vector3(2.2, 0.9, 2.2), 0.0)
	k.sacks(Vector2(-8.8, 3.0))
	k.tent(Vector2(8.5, 4.5), Vector2(-1, -0.2), 1)
	k.campfire(Vector2(2.0, 1.5))
	k.log_seat(Vector2(2.0, 1.5) + Vector2(2.2, 0.6), 0.3)
	k.log_seat(Vector2(2.0, 1.5) + Vector2(-1.4, 1.9), 2.2)
	k.cart(Vector2(-3.5, 6.0), 1.4)
	k.stack(Vector2(11.0, -7.5), 0.4)
	var foe := temple.foe_people()
	_npc(Vector2(-4.5, -3.5), Vector2(0.3, 1), "shipwright", "Thợ đốt than", [
		tr("Từ đây vào cổng đền chưa tới hai trăm bước. Toán %s dựng trại ngay sân ngoài, đêm đốt lửa sáng cả thung.") % foe,
		"Chúng đào tung sân lên tìm vàng, có thằng chỉ huy đứng suốt trong chính điện, ngó cái cửa đá mà chửi.",
		"Muốn vào mà không chạm mặt lính gác cổng thì vòng sang tường phía đông: có một mảng sập, bọn trẻ làng vẫn chui qua đó."])
	_npc(Vector2(5.0, 3.0), Vector2(-1, 0.4), "villager", "Cô gánh củi", [
		"Hồi bé tôi trèo lên gác chính điện bằng mấy dây leo ở vách bên. Trên đó có cái cần đá to lắm, bọn tôi kéo không nổi.",
		"Sau đền có lối ra kín, ông tôi bảo thế. Nhưng mở từ trong ra chứ ngoài vào thì chịu."])
	_act(k.p3(Vector2(2.0, 1.5), 0.6) + Vector3(1.1, 0, 0.3), 2.3, "[F] Ngồi nghỉ bên bếp lửa", func() -> void:
		var ch: Node = world.get("character")
		if float(ch.get("hp")) >= float(ch.get("max_hp")) - 0.5:
			Game.say(tr("Bếp than hồng ấm, mùi khoai nướng. Người vẫn còn khoẻ, chưa cần nghỉ."))
			return
		ch.set("hp", minf(float(ch.get("max_hp")), float(ch.get("hp")) + 60.0))
		Game.say(tr("Thợ than dúi cho củ khoai nướng. Ngồi một lúc bên bếp, đỡ mệt hẳn (+60 máu).")))
	_loot("dl_lo_than_0", k.p3(Vector2(-10.2, 1.9), 0.3), "[F] Bới đống than vụn", 150, "Lẫn trong than vụn là mấy đồng bạc cháy sém: +%s vàng.")


func _smoke(at: Vector3) -> CPUParticles3D:
	var s := CPUParticles3D.new()
	s.amount = 14
	s.lifetime = 4.5
	s.mesh = Island._particle_quad("pq_smoke_dl", 1.4, false)
	s.direction = Vector3.UP
	s.spread = 12.0
	s.gravity = Vector3(0.25, 0.5, 0)
	s.initial_velocity_min = 0.5
	s.initial_velocity_max = 1.0
	s.scale_amount_min = 0.5
	s.scale_amount_max = 1.3
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([Color(0.75, 0.74, 0.72, 0.0), Color(0.7, 0.69, 0.67, 0.42), Color(0.8, 0.8, 0.8, 0.0)])
	s.color_ramp = g
	s.position = at
	s.visibility_range_end = 320.0
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


## Người đang có mặt ở các nơi đã dựng (Civilians gọi: đánh / bắn trúng được như dân khác).
func live_people() -> Array:
	var out: Array = []
	for id: String in _live:
		out.append_array(_live[id]["people"])
	return out


# ---------- Tương tác ----------

## Lựa chọn F quanh các nơi dừng chân và trong đền (world._update_foot gọi): [khoảng cách, tầm, opt].
func foot_options(p: Vector3) -> Array:
	var out: Array = temple.foot_options(p) if temple != null else []
	for id: String in _live:
		var L: Dictionary = _live[id]
		var root: Node3D = L["root"]
		if Vector2(p.x - root.global_position.x, p.z - root.global_position.z).length() > 60.0:
			continue
		var xf := root.global_transform
		for n: Node3D in L["people"]:
			if not bool(n.call("civ_up")):
				continue      # đang gục / đã chết: không nói chuyện được
			var txt := tr("[F] Nói chuyện với %s") % tr(str(n.get("display_name")))
			if n.has_meta("inland_rumor"):
				out.append([p.distance_to(n.global_position), 3.0, {"type": "act", "text": txt, "call": _talk.bind(n)}])
			else:
				out.append([p.distance_to(n.global_position), 3.0, {"type": "npc", "npc": n, "text": txt}])
		for it: Dictionary in L["items"]:
			out.append([p.distance_to(xf * (it.at as Vector3)), 2.2, {"type": "act", "text": tr(str(it.text)), "call": take.bind(it)}])
		for a: Dictionary in L["acts"]:
			out.append([p.distance_to(xf * (a.at as Vector3)), float(a.r), {"type": "act", "text": tr(str(a.text)), "call": a["fn"]}])
	return out


## Người kể tin đồn về đền: nghe xong thì nhiệm vụ khám phá vào sổ.
func _talk(n: Node3D) -> void:
	var hud: Node = world.get("hud")
	hud.call("show_dialogue", str(n.get("display_name")), n.get("lines"), func() -> void: temple.hear_rumor())


func take(it: Dictionary) -> void:
	if Game.places.has(it.key):
		return
	Game.places.append(it.key)
	Game.add_gold(int(it.gold))
	Sfx.play("coin")
	Game.say(tr(str(it.say)) % HUD.fmt(int(it.gold)))
	if is_instance_valid(it.node):
		(it.node as Node).queue_free()
	for id: String in _live:
		(_live[id]["items"] as Array).erase(it)
	Game.save_game()


## Chủ quán rượu ở cảng trên lục địa kể tin đồn về đền (một lần), rồi mới mở bảng hợp đồng như thường.
func on_npc_talk(n: Node) -> bool:
	if temple == null or temple.has("dc:tin") or str(n.get("role")) != "tavern":
		return false
	var here: Island = world.get("_land_island")
	if here == null or not bool(here.def.get("main", false)):
		return false
	var hud: Node = world.get("hud")
	hud.call("show_dialogue", str(n.get("display_name")), temple.rumor_lines(), func() -> void:
		temple.hear_rumor()
		world.call("quest_event", "on_npc_talk", [n]))
	return true


# ---------- Chuyển tiếp cho world.gd (phần đền) ----------

func floor_at(p: Vector3, base: float) -> float:
	return temple.floor_at(p, base) if temple != null and temple.built else base


func push_out(at: Vector3) -> Vector3:
	return temple.push_out(at) if temple != null and temple.built else at


func via(from: Vector3, to: Vector3) -> Vector3:
	return temple.via(from, to) if temple != null and temple.built else to


func sight_clear(a: Vector3, b: Vector3) -> bool:
	return temple.sight_clear(a, b) if temple != null and temple.built else true


func hold_at(at: Vector3) -> bool:
	return temple != null and temple.built and temple.hold_at(at)


func in_bush(p: Vector3) -> bool:
	return temple != null and temple.built and temple.in_bush(p)


func quest_objective() -> String:
	return temple.quest_objective() if temple != null else ""


func quest_target() -> Dictionary:
	return temple.quest_target() if temple != null else {}


## Hải đồ: nơi dừng chân đã ghé (dấu chấm) và đền (biết tin đồn là hiện dấu, tới nơi rồi mới hiện tên rõ).
## Con đường do Mainland.draw_map vẽ chung với đường ven biển.
func draw_map(ci: CanvasItem, c: Vector2, origin: Vector2, scale_m: float, rad: float, big: bool, _font: Font) -> void:
	for id: String in spots:
		if not Game.places.has(id):
			continue
		var p: Vector3 = spots[id]["pos"]
		var v := (Vector2(p.x, p.z) - origin) / scale_m
		if absf(v.x) > rad - 6.0 or absf(v.y) > rad - 6.0:
			continue
		var at := c + v
		ci.draw_circle(at, 4.0, Color(0.18, 0.12, 0.08))
		ci.draw_circle(at, 2.6, Color(0.55, 0.85, 0.45))
	if temple != null:
		temple.draw_map(ci, c, origin, scale_m, rad, big)
