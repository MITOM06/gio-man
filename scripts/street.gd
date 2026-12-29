class_name Street
extends Node3D
## AF3 (27/12): vật dùng được ngoài phố và trên đường ở các nơi trên lục địa.
##   giếng    — múc nước uống: hồi sức, đỡ mệt (giếng có sẵn của phố và nơi ven đường, note_well()).
##   ghế dài  — ngồi nghỉ, hồi máu dần (trong phố và cạnh biển chỉ đường).
##   cáo thị  — lệnh truy nã của mình, tin giá, chuyện trong vùng; đang bị truy nã thì xé được tờ của mình.
##   chuông   — rung là lính tuần quanh đó chạy tới (dụ lính đi chỗ khác).
##   quầy ăn  — người bán nhào bột, khuấy nồi, bán bánh nhân thịt ăn tại chỗ.
##   xe ngựa  — đi nhờ tới nơi khác trên đất liền: lên ghế cạnh phu xe, xe lăn bánh rồi mới tối màn hình.
## Va chạm đặt sẵn lúc dựng thế giới; hình và người dựng dần khi tới gần, mỗi khung một món.

const LOAD_R := 85.0
const FREE_R := 125.0
const PIE := 8
const PIE_HEAL := 0.30
const WELL_HEAL := 0.12
const REST_HEAL := 0.02         # phần máu mỗi giây khi ngồi nghỉ
const TEAR := 0.5               # xé tờ truy nã: bớt nửa sao, mỗi ngày một lần
const BELL_R := 90.0
const COACH_BASE := 10
const COACH_PER_M := 0.012      # vàng mỗi mét đường
const COACH_KMH := 9.0

const TOWNS := {
	"kim_sa": {"bench": 3, "board": 1, "stall": 1, "bell": 1},
	"vong_hai": {"bench": 3, "board": 1, "stall": 1, "bell": 1},
	"lam_hai": {"bench": 3, "board": 1, "stall": 1, "bell": 1},
	"doi_che": {"bench": 2, "board": 1, "stall": 1, "bell": 0},
	"lo_gom": {"bench": 2, "board": 1, "stall": 0, "bell": 0},
	"ruong_muoi": {"bench": 1, "board": 1, "stall": 0, "bell": 0},
}
const COACHES := ["vong_hai", "lo_gom", "lam_hai", "doi_che", "kim_sa", "ruong_muoi"]
const BELL_T := 6.0            # chuông lắc bao lâu
const BELL_W := 6.4            # nhịp lắc (rad/s)
const BELL_STAND := Vector3(0, 0, 1.18)
const SIZE := {"bench": 1.35, "board": 1.3, "stall": 2.1, "bell": 0.95}

const TALES := [
	"Xe ngựa chở khách chạy đều giữa các phố trên đất liền. Hỏi phu xe ở đầu đường.",
	"Toà thị chính Kim Sa nhắc: tự tới nộp phạt thì rẻ hơn bị bắt, và rẻ hơn đút lót.",
	"Nhà hội thương nhân cần tàu chở hàng, trả tiền ngay khi cập bến.",
	"Cấm rung chuông báo động khi không có trộm cướp. Kẻ đùa giỡn sẽ bị ghi tên.",
	"Nhà thờ Vọng Hải mở cửa cả đêm. Xin đừng mang gươm tuốt trần vào.",
	"Ai nhặt được chai thư trôi dạt xin đem tới quán rượu, có người trả tiền để đọc.",
]

static var wells: Array = []    # [Island hoặc null, vị trí, bán kính]: phố và nơi ven đường ghi vào lúc dựng

var world: Node
var items: Array = []           # {kind, id, isl, xf, inv, ...}
var live := {}                  # chỉ số -> {root, kit, crowd, parts}
var _tick := 0.0
var _t := 0.0
var _sit := {}
var _act := {}                  # người chơi đang uống / ăn: {k, t, len, pose, prop, yaw}
var _drank := -1e9
var _bell_t := {}               # chỉ số chuông -> giây còn đu đưa
var riding := {}                # đang trên xe


## Giếng dựng cùng thị trấn / nơi ven đường: base = chân giếng (cục bộ đảo nếu có isl, toàn cục nếu không).
static func note_well(isl: Island, base: Vector3, r: float) -> void:
	wells.append([isl, base, r])


func setup(w: Node) -> void:
	world = w
	name = "Street"
	_take_wells()
	for isl: Island in w.get("islands"):
		var id := str(isl.def.get("id", ""))
		if TOWNS.has(id):
			_plan_town(isl, TOWNS[id])
	_plan_road()
	_number()


func _number() -> void:
	for i in items.size():
		items[i]["n"] = i
		items[i]["inv"] = (items[i]["xf"] as Transform3D).affine_inverse()


## Giếng phố ghi lúc dựng thế giới; giếng nông trại ven đường ghi khi nơi đó được dựng (có thể dựng lại nhiều lần).
func _take_wells() -> void:
	for q: Array in wells:
		if q[0] != null and not is_instance_valid(q[0]):
			continue
		var g: Vector3 = q[1] if q[0] == null else (q[0] as Island).global_transform * (q[1] as Vector3)
		if not items.any(func(it: Dictionary) -> bool: return it["kind"] == "well" and (it["xf"] as Transform3D).origin.distance_to(g) < 1.0):
			items.append({"kind": "well", "xf": Transform3D(Basis(), g), "r": float(q[2])})
	wells.clear()


# ---------- Chọn chỗ ----------

func _plan_town(isl: Island, want: Dictionary) -> void:
	var c: Vector2 = isl.walk_center if isl.walk_center != Vector2.ZERO else isl.town_center
	for kind: String in ["stall", "board", "bell", "bench"]:
		for i in int(want[kind]):
			var rad := float(SIZE[kind])
			var r0: float = {"stall": 7.0, "board": 5.0, "bell": 9.0, "bench": 6.0}[kind]
			var p := _spot(isl, c, r0, 34.0, rad, hash(str(isl.def["id"]) + kind + str(i)))
			if p == Vector2.INF:
				continue
			var d := c - p
			_put(isl, kind, p, atan2(d.x, d.y))


## Chỗ trống, phẳng, không chắn lối đi của dân, quay mặt vào giữa phố.
func _spot(isl: Island, c: Vector2, r0: float, r1: float, rad: float, seed_v: int) -> Vector2:
	var a0 := float(posmod(seed_v, 628)) / 100.0
	var r := r0
	while r < r1:
		for i in 20:
			var p := c + Vector2.from_angle(a0 + TAU * i / 20.0) * r
			if _good(isl, p, rad):
				return p
		r += 1.5
	return Vector2.INF


func _good(isl: Island, p: Vector2, rad: float) -> bool:
	var h := isl.height_local(p.x, p.y)
	if h < 1.0 or not isl.clear_at(p, rad + 0.25):
		return false
	for k in 8:
		var q := p + Vector2.from_angle(TAU * k / 8.0) * rad
		if absf(isl.height_local(q.x, q.y) - h) > 0.10:
			return false
	for q: Vector2 in isl.walk_pts:
		if q.distance_to(p) < rad + 0.55:
			return false
	for it: Dictionary in items:
		if it.get("isl") == isl and Vector2((it["lp"] as Vector3).x, (it["lp"] as Vector3).z).distance_to(p) < rad + 3.2:
			return false
	var g := isl.global_transform * Vector3(p.x, h, p.y)
	if (world.get("mainland") as Mainland).road_at(g.x, g.z).x < Mainland.ROAD_W + 0.8:
		return false
	for e: Dictionary in (world.get("halls") as Halls).places:
		if e["isl"] == isl:
			var l: Vector3 = (e["inv"] as Transform3D) * g
			var pl: Rect2 = e["plat"]
			if absf(l.x) < 3.2 and l.z > pl.position.y and l.z < pl.end.y + 9.0:
				return false      # chừa lối vào cửa chính
	return true


func _put(isl: Island, kind: String, p: Vector2, yaw: float) -> Dictionary:
	var lp := Vector3(p.x, isl.height_local(p.x, p.y), p.y)
	var it := {"kind": kind, "isl": isl, "lp": lp, "xf": isl.global_transform * Transform3D(Basis(Vector3.UP, yaw), lp)}
	isl.tag("af3_" + kind)
	for q: Array in SOLID.get(kind, []):
		isl._collide_box(lp + Basis(Vector3.UP, yaw) * (q[1] as Vector3), q[0], yaw)
	items.append(it)
	return it


## Khối va chạm của từng món: [cỡ, tâm] trong khung món (+Z = mặt trước).
const SOLID := {
	"bench": [[Vector3(1.7, 0.47, 0.42), Vector3(0, 0.235, 0.0)], [Vector3(1.7, 0.55, 0.08), Vector3(0, 0.72, -0.21)]],
	"board": [[Vector3(1.9, 2.3, 0.16), Vector3(0, 1.15, 0)]],
	"bell": [[Vector3(0.26, 2.6, 0.26), Vector3(0, 1.3, 0)], [Vector3(0.08, 1.0, 0.08), Vector3(0, 1.62, 0.74)]],
	"stall": [[Vector3(2.7, 1.0, 0.72), Vector3(0, 0.5, 0.42)], [Vector3(0.62, 1.0, 0.62), Vector3(0.95, 0.5, -1.05)], [Vector3(0.12, 2.2, 0.12), Vector3(-1.32, 1.1, -1.55)], [Vector3(0.12, 2.2, 0.12), Vector3(1.32, 1.1, -1.55)]],
	"coach": [[Vector3(1.62, 2.3, 3.3), Vector3(0, 1.25, 0.0)], [Vector3(1.0, 1.7, 2.3), Vector3(0, 0.85, 3.45)]],
}


## Ghế nghỉ cạnh biển chỉ đường, xe ngựa đậu một bên lề ở đầu tuyến (cửa lên xe quay ra ngoài đường).
func _plan_road() -> void:
	var ml: Mainland = world.get("mainland")
	var by_id := {}
	for isl: Island in world.get("islands"):
		by_id[str(isl.def.get("id", ""))] = isl
	var parked := {}
	for li in ml.roads.size():
		var pts: PackedVector2Array = ml.roads[li]
		var n := pts.size() - 1
		for e in 2:
			var id := str(ml.road_ends[li][e])
			var isl: Island = by_id.get(id)
			if isl == null:
				continue
			var g: Vector2 = pts[0] if e == 0 else pts[n]
			var dir := ((pts[1] if e == 0 else pts[n - 1]) - g).normalized()
			var nrm := Vector2(-dir.y, dir.x)
			var off := Vector2(isl.position.x, isl.position.z)
			for k: float in [3.2, 5.0, 7.5]:
				var p := g + nrm * (Mainland.ROAD_W + 1.5) + dir * k
				var l := p - off
				var h := isl.height_local(l.x, l.y)
				var flat := isl.clear_at(l, 1.1)
				for t: float in [-0.8, 0.8]:
					flat = flat and absf(float(world.call("terrain_height", Vector3(p.x + dir.x * t, 0, p.y + dir.y * t))) - h) < 0.10
				if flat:
					_put(isl, "bench", l, atan2(-nrm.x, -nrm.y))
					break
			if COACHES.has(id) and not parked.has(id):
				for k: float in [9.0, 13.0, 18.0, 24.0, 31.0, 39.0, 48.0]:
					var p := g - nrm * 1.75 + dir * k
					var l := p - off
					if not isl.clear_at(l, 1.2) or not isl.clear_at(l + dir * 3.4, 1.0):
						continue
					var ha := float(world.call("terrain_height", Vector3(p.x - dir.x * 1.6, 0, p.y - dir.y * 1.6)))
					var hb := float(world.call("terrain_height", Vector3(p.x + dir.x * 4.6, 0, p.y + dir.y * 4.6)))
					if absf(hb - ha) > 0.9:
						continue
					var y := float(world.call("terrain_height", Vector3(p.x, 0, p.y)))
					var fwd := Vector3(dir.x * 6.2, hb - ha, dir.y * 6.2).normalized()
					var right := Vector3.UP.cross(fwd).normalized()
					var xf := Transform3D(Basis(right, fwd.cross(right), fwd), Vector3(p.x, y + 0.02, p.y))
					var it := {"kind": "coach", "isl": isl, "lp": Vector3(l.x, y - isl.position.y, l.y), "xf": xf, "leg": li, "end": e, "k": k, "id": id}
					isl.tag("af3_coach")
					for q: Array in SOLID["coach"]:
						isl._collide_box((it["lp"] as Vector3) + Basis(Vector3.UP, atan2(dir.x, dir.y)) * (q[1] as Vector3), q[0], atan2(dir.x, dir.y))
					items.append(it)
					parked[id] = true
					break


# ---------- Mỗi khung hình ----------

func _process(delta: float) -> void:
	_t += delta
	_tick -= delta
	var focus: Vector3 = world.call("focus_position")
	if _tick <= 0.0:
		_tick = 0.25
		if not wells.is_empty():
			_take_wells()
			_number()
		var made := false
		for it: Dictionary in items:
			if it["kind"] == "well":
				continue
			var n: int = it["n"]
			var d := focus.distance_to((it["xf"] as Transform3D).origin)
			if d < LOAD_R and not live.has(n) and not made:
				_build(it)
				made = true
			elif d > FREE_R and live.has(n) and riding.get("it") != it:
				_free(n)
	for n: int in live:
		var L: Dictionary = live[n]
		match str(items[n]["kind"]):
			"board":
				(L["wanted"] as Node3D).visible = Game.notoriety >= 0.25
			"bell":
				var left := maxf(0.0, float(_bell_t.get(n, 0.0)) - delta)
				_bell_t[n] = left
				var k := minf(1.0, left / 4.0) if left < BELL_T else 0.0
				var ph := (BELL_T - left) * BELL_W
				(L["bell"] as Node3D).rotation.x = 0.52 * k * sin(ph)
				(L["rope"] as Node3D).position.y = 2.18 - 0.16 * k * maxf(0.0, sin(ph))     # kéo xuống rồi thả lên
			"coach":
				_horse_idle(L, delta)
	# Sau khi nhân vật đã tính xong khung vật lý (nó đặt lại vị trí thân người mỗi khung).
	_hold_seat(delta)
	_hold_act(delta)
	_hold_ride(delta)


## Dựng ngay mọi món quanh p (kịch bản thử, xe vừa tới nơi).
func build_now(p: Vector3) -> void:
	for it: Dictionary in items:
		if it["kind"] != "well" and not live.has(it["n"]) and p.distance_to((it["xf"] as Transform3D).origin) < LOAD_R:
			_build(it)


func _free(n: int) -> void:
	var L: Dictionary = live[n]
	live.erase(n)
	if L["crowd"] != null:
		var cr: HallCrowd = L["crowd"]
		(world.get("crowds") as Array).erase(cr)
		cr._clear_corpses()
		for c_v: Variant in cr.people:
			Civilians.lying.erase(c_v)
		cr.queue_free()
	(L["root"] as Node).queue_free()


func _build(it: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "St_%s_%d" % [it["kind"], it["n"]]
	root.transform = it["xf"]
	add_child(root)
	var r := HallKit.R.new()
	r.root = root
	r.body = StaticBody3D.new()      # va chạm đã đặt lúc dựng thế giới: thân này chỉ để hứng rồi bỏ
	r.rng.seed = int(it["n"]) * 77 + 5
	var L := {"root": root, "kit": r, "crowd": null}
	var f := r.at(0, 0)
	match str(it["kind"]):
		"bench":
			HallKit.bench(r.at(0, 0.32), 1.7, true, "wood")
		"board":
			_board(L, f)
		"bell":
			_bell(L, f)
		"stall":
			_stall(L, f)
		"coach":
			_coach(L, f)
	r.body.free()
	r.body = null
	GeoKit.defer_begin()
	Halls._flush(r.b, root, "Big", 110.0, true)
	Halls._flush(r.s, root, "Small", 45.0, false)
	Halls._flush(r.fire, root, "Fire", 60.0, false)
	GeoKit.defer_stop()
	live[it["n"]] = L
	if it["kind"] == "stall":
		_staff(it, L, [{"job": "ban", "jobs": ["ban"], "title": "Người bán bánh", "fit": COOK, "seed": 21 + int(it["n"]), "fem": 1, "lines": ["Bánh nhân thịt mới ra lò, tám vàng một cái."]}],
			Rect2(-1.3, -1.6, 2.6, 1.75))
	elif it["kind"] == "coach":
		_staff(it, L, [{"job": "xe", "jobs": ["xe"], "title": "Phu xe ngựa", "fit": DRIVER, "seed": 40 + int(it["n"]), "fem": 0, "lines": ["Trả tiền rồi leo lên."]}],
			Rect2(0.85, -0.6, 1.5, 5.4))


const COOK := {"shirt": Color(0.90, 0.88, 0.82), "vest": Color(0.80, 0.78, 0.72), "sash": Color(0.86, 0.84, 0.78), "trousers": Color(0.30, 0.24, 0.20), "boots": Color(0.20, 0.14, 0.10), "tall_boots": false, "sleeves": false, "hat": "none"}
const DRIVER := "phu_xe"


## Một người đứng quầy / phu xe: dùng chung bộ máy người trong nhà (HallCrowd), sân đi lại là khoảng nhỏ quanh món đồ.
func _staff(it: Dictionary, L: Dictionary, roster: Array, area: Rect2) -> void:
	var r: HallKit.R = L["kit"]
	r.room = area
	r.areas = [area]
	var e := {"id": "st%d" % int(it["n"]), "isl": it["isl"], "xf": it["xf"], "inv": it["inv"], "room": area, "doors": [], "h": 3.0}
	L["e"] = e
	var g := AStarGrid2D.new()
	g.cell_size = Vector2(0.2, 0.2)
	g.region = Rect2i(0, 0, int(ceilf(area.size.x / 0.2)), int(ceilf(area.size.y / 0.2)))
	g.offset = area.position + Vector2(0.1, 0.1)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	for q: Array in r.rects:
		Halls._mark(g, q[0], q[1], float(q[2]), HallCrowd.BODY_R - 0.03, true)
	var cr := HallCrowd.new()
	cr.name = "StreetCrowd_%d" % int(it["n"])
	add_child(cr)
	L["crowd"] = cr
	cr.begin(world, self, e, r, g, roster)
	while not cr.spawn_next():
		pass
	(world.get("crowds") as Array).append(cr)


func in_room(_e: Dictionary, _p: Vector3) -> bool:
	return false


func move_crate(_e: Dictionary, _end: int, _on: bool) -> void:
	pass


# ---------- Hình ----------

func _board(L: Dictionary, f: HallKit.F) -> void:
	var wd := HallKit.mt("wood_dark")
	for sx: float in [-1.0, 1.0]:
		f.box(wd, Vector3(0.13, 2.5, 0.13), Vector3(sx * 0.88, 1.05, 0), 0.015)
	f.box(HallKit.mt("wood"), Vector3(1.66, 1.12, 0.05), Vector3(0, 1.48, 0), 0.008)
	for y: float in [0.90, 2.06]:
		f.box(wd, Vector3(1.72, 0.09, 0.09), Vector3(0, y, 0), 0.012)
	for sz: float in [-1.0, 1.0]:
		f.box(wd, Vector3(2.15, 0.035, 0.36), Vector3(0, 2.33, sz * 0.14), 0.006, Basis(Vector3.RIGHT, sz * 0.62))
	f.box(wd, Vector3(2.18, 0.05, 0.07), Vector3(0, 2.44, 0), 0.01)
	var spots := [[-0.55, 1.68, 0.05, 0.30, 0.40], [0.02, 1.74, -0.04, 0.26, 0.34], [-0.20, 1.24, 0.08, 0.34, 0.26], [0.60, 1.22, -0.06, 0.28, 0.36], [-0.62, 1.20, -0.03, 0.22, 0.30]]
	for q: Array in spots:
		HallKit.sheet(f, Vector3(q[0], q[1], 0.032), Basis(Vector3.BACK, q[2]), q[3], q[4], false)
	# Tờ truy nã của mình: có mặt người, hiện khi đang bị truy nã.
	var w := HallKit.R.new()
	HallKit.sheet(w.at(0, 0), Vector3.ZERO, Basis(), 0.34, 0.46, true)
	var n := Node3D.new()
	n.position = Vector3(0.52, 1.70, 0.045)
	(L["root"] as Node3D).add_child(n)
	Halls._flush(w.s, n, "Wanted", 45.0, false)
	Halls._flush(w.b, n, "WantedB", 45.0, false)
	L["wanted"] = n


func _bell(L: Dictionary, f: HallKit.F) -> void:
	var wd := HallKit.mt("wood_dark")
	f.box(HallKit.mt("stone"), Vector3(0.62, 0.30, 0.62), Vector3(0, 0.05, 0), 0.03)
	f.box(wd, Vector3(0.20, 2.95, 0.20), Vector3(0, 1.45, 0), 0.02)
	f.box(wd, Vector3(0.13, 0.13, 0.98), Vector3(0, 2.72, 0.36), 0.015)
	f.beam(wd, Vector3(0, 2.18, 0.08), Vector3(0, 2.68, 0.42), 0.09, 0.09)
	for sx: float in [-1.0, 1.0]:
		f.box(wd, Vector3(0.44, 0.03, 1.25), Vector3(sx * 0.18, 2.98, 0.30), 0.006, Basis(Vector3.BACK, -sx * 0.55))
	var piv := Node3D.new()
	piv.position = Vector3(0, 2.64, 0.74)
	(L["root"] as Node3D).add_child(piv)
	var b := HallKit.R.new()
	var g := b.at(0, 0)
	g.box(HallKit.mt("iron"), Vector3(0.05, 0.10, 0.05), Vector3(0, -0.03, 0), 0.0)
	g.lathe(HallKit.mt("bronze"), "af3_bell", [Vector2(0.0, -0.06), Vector2(0.05, -0.06), Vector2(0.10, -0.10), Vector2(0.12, -0.20), Vector2(0.14, -0.32), Vector2(0.20, -0.41), Vector2(0.205, -0.43), Vector2(0.17, -0.43), Vector2(0.11, -0.30), Vector2(0.0, -0.12)], 16, Vector3.ZERO)
	g.cyl(HallKit.mt("iron"), Vector3(0, -0.14, 0), Vector3(0, -0.44, 0), 0.008, 0.012, 5)
	g.lathe(HallKit.mt("iron"), "af3_clap", [Vector2(0, -0.5), Vector2(0.03, -0.47), Vector2(0.03, -0.44), Vector2(0, -0.42)], 8, Vector3.ZERO)
	b.b.flush(piv, "Bell", 110.0, true)
	var rope := Node3D.new()
	rope.position = Vector3(0, 2.18, 0.74)
	(L["root"] as Node3D).add_child(rope)
	var rr := HallKit.R.new()
	rr.at(0, 0).cyl(HallKit.mt("rope"), Vector3.ZERO, Vector3(0, -1.0, 0), 0.011, 0.011, 6)
	rr.at(0, 0).cyl(HallKit.mt("rope"), Vector3(0, -0.92, 0), Vector3(0, -1.06, 0), 0.026, 0.02, 7)
	rr.b.flush(rope, "Rope", 60.0, false)
	L["bell"] = piv
	L["rope"] = rope


func _stall(L: Dictionary, f: HallKit.F) -> void:
	var wd := HallKit.mt("wood_dark")
	var wl := HallKit.mt("wood")
	for sx: float in [-1.0, 1.0]:
		f.box(wd, Vector3(0.10, 2.36, 0.10), Vector3(sx * 1.32, 1.18, 0.72), 0.012)
		f.box(wd, Vector3(0.10, 2.62, 0.10), Vector3(sx * 1.32, 1.31, -1.55), 0.012)
		f.beam(wd, Vector3(sx * 1.32, 2.34, 0.76), Vector3(sx * 1.32, 2.60, -1.6), 0.08, 0.08)
	f.box(wl, Vector3(2.7, 0.06, 0.72), Vector3(0, 0.95, 0.42), 0.012)
	f.box(wl, Vector3(2.54, 0.91, 0.04), Vector3(0, 0.475, 0.74), 0.008)
	f.box(wl, Vector3(2.5, 0.04, 0.6), Vector3(0, 0.35, 0.42), 0.006)
	for sx: float in [-1.0, 1.0]:
		f.box(wl, Vector3(0.05, 0.92, 0.62), Vector3(sx * 1.28, 0.46, 0.42), 0.008)
	# Bạt sọc võng nhẹ, diềm rủ trước.
	for i in 9:
		var x := -1.44 + 0.32 * i + 0.16
		var m := HallKit.mt("linen") if i % 2 == 0 else GeoKit.flat("af3_awning", Color(0.52, 0.12, 0.10), 0.95, 0.0, 0.0, true)
		var g := TownProps.Geo.new()
		var prev := Vector3(x, 2.68, -1.72)
		for k in 6:
			var t := (k + 1) / 6.0
			var q := Vector3(x, lerpf(2.68, 2.38, t) - 0.10 * sin(PI * t), lerpf(-1.72, 1.12, t))
			EuroProps.fq(g, prev - Vector3(0.16, 0, 0), prev + Vector3(0.16, 0, 0), q + Vector3(0.16, 0, 0), q - Vector3(0.16, 0, 0), Vector3.UP)
			prev = q
		EuroProps.fq(g, prev - Vector3(0.16, 0, 0), prev + Vector3(0.16, 0, 0), prev + Vector3(0.12, -0.22, 0.03), prev + Vector3(-0.12, -0.22, 0.03), Vector3(0, 0, 1))
		f.put(m, g)
	# Bánh nhân thịt trên khay gỗ, ổ bánh mì, giỏ, xúc xích treo.
	var crust := GeoKit.flat("af3_crust", Color(0.72, 0.44, 0.18), 0.7)
	f.box(wd, Vector3(1.05, 0.025, 0.42), Vector3(-0.62, 0.993, 0.46), 0.006)
	for i in 8:
		f.lathe(crust, "af3_pie", [Vector2(0.0, 0.0), Vector2(0.065, 0.0), Vector2(0.082, 0.035), Vector2(0.088, 0.04), Vector2(0.078, 0.052), Vector2(0.0, 0.066)], 12, Vector3(-1.02 + 0.26 * (i % 4), 1.006, 0.36 + 0.20 * int(i / 4.0)), true)
	for i in 3:
		f.lathe(crust, "af3_loaf", [Vector2(0.0, -0.17), Vector2(0.05, -0.13), Vector2(0.075, 0.0), Vector2(0.05, 0.13), Vector2(0.0, 0.17)], 10, Vector3(0.98, 1.05, 0.28 + 0.15 * i), true, Basis(Vector3.BACK, PI * 0.5))
	f.lathe(HallKit.mt("linen"), "af3_dough", [Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.16, 0.03), Vector2(0.10, 0.075), Vector2(0.0, 0.085)], 12, Vector3(0.28, 0.982, 0.30))
	# Vòng xúc xích vắt qua thanh treo.
	for i in 4:
		var cx := -1.02 + 0.19 * i
		var prev2 := Vector3(cx - 0.055, 2.225, 0.70)
		for k in 8:
			var a := PI * (k + 1) / 8.0
			var q := Vector3(cx - 0.055 * cos(a), 2.225 - 0.24 * sin(a), 0.70 + 0.012 * sin(a * 2.0 + i))
			f.cyl(GeoKit.flat("af3_sausage", Color(0.46, 0.17, 0.11), 0.55), prev2, q, 0.016, 0.016, 7, true)
			prev2 = q
	f.box(wd, Vector3(2.6, 0.05, 0.05), Vector3(0, 2.20, 0.70), 0.008)
	# Bếp: kiềng sắt, nồi gang, than hồng.
	var pot := Vector3(0.95, 0, -1.05)
	f.lathe(HallKit.mt("stone"), "af3_hearth", [Vector2(0.0, 0.10), Vector2(0.24, 0.10), Vector2(0.24, 0.26), Vector2(0.33, 0.26), Vector2(0.34, 0.0)], 10, pot)
	f.box(HallKit.mt("ember"), Vector3(0.30, 0.05, 0.30), pot + Vector3(0, 0.13, 0), 0.0)
	f.lathe(HallKit.mt("iron"), "af3_pot", [Vector2(0.0, 0.40), Vector2(0.16, 0.42), Vector2(0.26, 0.54), Vector2(0.27, 0.68), Vector2(0.23, 0.80), Vector2(0.26, 0.83), Vector2(0.235, 0.83), Vector2(0.21, 0.79), Vector2(0.0, 0.76)], 14, pot)
	f.cyl(GeoKit.flat("af3_stew", Color(0.40, 0.20, 0.09), 0.3), pot + Vector3(0, 0.755, 0), pot + Vector3(0, 0.77, 0), 0.215, 0.215, 14)
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		f.cyl(HallKit.mt("iron"), pot + Vector3(cos(a) * 0.24, 0.0, sin(a) * 0.24), pot + Vector3(cos(a) * 0.19, 0.46, sin(a) * 0.19), 0.013, 0.013, 5)
	(world.get("north") as NorthTribe)._flame(L["root"], pot + Vector3(0, 0.16, 0), 0.32, 45.0)
	(world.get("north") as NorthTribe)._smoke(L["root"], pot + Vector3(0, 0.95, 0), 0.35, 45.0)
	HallKit.barrel(f, Vector3(-1.02, 0, -1.28), 0.62)
	HallKit.sack(f, Vector3(-0.55, 0, -1.42), 0.7, 0.4)
	for q: Array in [[Vector3(2.7, 1.0, 0.72), Vector3(0, 0.5, 0.42)], [Vector3(0.66, 1.0, 0.66), pot + Vector3(0, 0.5, 0)], [Vector3(0.55, 1.0, 0.5), Vector3(-1.02, 0.5, -1.28)], [Vector3(0.45, 0.6, 0.4), Vector3(-0.55, 0.3, -1.42)]]:
		f.solid(q[0], q[1])
	f.station("nhao", Vector3(0.28, 0, -0.26), 0.0, Vector3(0.28, 0, -0.36), {"job": "ban"})
	f.station("khuay", Vector3(0.34, 0, -1.02), PI * 0.5, Vector3(0.30, 0, -0.95), {"job": "ban"})
	(L["kit"] as HallKit.R).pts["mua"] = Vector3(0.0, 0, 1.35)


const WHEELS := [[-0.72, 0.56, -1.12], [0.72, 0.56, -1.12], [-0.70, 0.43, 1.18], [0.70, 0.43, 1.18]]
const BOX_SEAT := Vector3(0.32, 1.50, 1.22)        # mặt ghế xà ích: người chơi ngồi bên trái
const DRIVER_SEAT := Vector3(-0.32, 1.50, 1.22)
const HORSE_Z := 3.42


## Xe khách một ngựa: thùng gỗ sơn đỏ sẫm treo trên dây da, cửa kính hai bên, ghế xà ích phía trước, bốn bánh nan.
func _coach(L: Dictionary, f: HallKit.F) -> void:
	var red := GeoKit.flat("af3_coach", Color(0.30, 0.055, 0.05), 0.32)
	var gold := HallKit.mt("gold")
	var wd := HallKit.mt("wood_dark")
	var ir := HallKit.mt("iron")
	# Khung gầm.
	for sx: float in [-1.0, 1.0]:
		f.beam(wd, Vector3(sx * 0.34, 0.62, -1.40), Vector3(sx * 0.34, 0.62, 1.42), 0.09, 0.10)
	f.box(wd, Vector3(1.34, 0.11, 0.12), Vector3(0, 0.56, -1.12), 0.012)
	f.box(wd, Vector3(1.30, 0.11, 0.12), Vector3(0, 0.45, 1.18), 0.012)
	f.box(wd, Vector3(0.60, 0.14, 0.30), Vector3(0, 0.54, 1.18), 0.012)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			f.beam(ir, Vector3(sx * 0.46, 0.60, sz * 1.10 - 0.02), Vector3(sx * 0.52, 1.10, sz * 0.92 - 0.10), 0.035, 0.05)
			f.beam(HallKit.mt("leather"), Vector3(sx * 0.52, 1.08, sz * 0.92 - 0.10), Vector3(sx * 0.42, 0.84, sz * 0.62 - 0.10), 0.02, 0.07)
	# Thùng xe: đáy cong, thành dưới, trụ, mui.
	f.box(red, Vector3(1.16, 0.62, 1.72), Vector3(0, 1.10, -0.10), 0.05)
	f.box(red, Vector3(1.02, 0.16, 1.40), Vector3(0, 0.79, -0.10), 0.05)
	for sx: float in [-1.0, 1.0]:
		for z: float in [-0.92, -0.36, 0.16, 0.72]:
			f.box(red, Vector3(0.07, 0.72, 0.08), Vector3(sx * 0.545, 1.74, z), 0.012)
		f.box(red, Vector3(0.05, 0.10, 1.72), Vector3(sx * 0.55, 2.06, -0.10), 0.01)
		for q: Array in [[-0.64, 0.48], [-0.10, 0.44], [0.44, 0.48]]:
			f.box(HallKit.mt("velvet"), Vector3(0.012, 0.56, 0.10), Vector3(sx * 0.53, 1.74, float(q[0]) - float(q[1]) * 0.34), 0.0)
			f.box(HallShell.glass(), Vector3(0.008, 0.58, q[1]), Vector3(sx * 0.548, 1.72, q[0]), 0.0)
		# Cửa: viền vàng, tay nắm, bậc lên.
		f.box(gold, Vector3(0.012, 0.02, 0.50), Vector3(sx * 0.588, 1.36, -0.10), 0.0)
		f.box(gold, Vector3(0.012, 0.02, 0.50), Vector3(sx * 0.588, 0.86, -0.10), 0.0)
		for z: float in [-0.35, 0.15]:
			f.box(gold, Vector3(0.012, 0.50, 0.02), Vector3(sx * 0.588, 1.11, z), 0.0)
		f.box(HallKit.mt("bronze"), Vector3(0.03, 0.03, 0.10), Vector3(sx * 0.60, 1.26, 0.06), 0.006)
		f.box(ir, Vector3(0.20, 0.025, 0.30), Vector3(sx * 0.66, 0.52, -0.10), 0.005)
		f.beam(ir, Vector3(sx * 0.58, 0.52, -0.10), Vector3(sx * 0.50, 0.76, -0.10), 0.02, 0.03)
		# Đèn hai bên ghế xà ích.
		f.box(ir, Vector3(0.12, 0.20, 0.12), Vector3(sx * 0.66, 1.72, 0.80), 0.01)
		f.box(HallKit.mt("flame"), Vector3(0.07, 0.11, 0.07), Vector3(sx * 0.66 + sx * 0.03, 1.72, 0.80), 0.0)
	f.box(red, Vector3(1.10, 0.72, 0.05), Vector3(0, 1.74, -0.93), 0.01)
	f.box(red, Vector3(1.10, 0.72, 0.05), Vector3(0, 1.74, 0.73), 0.01)
	f.box(HallKit.mt("leather"), Vector3(1.24, 0.07, 1.86), Vector3(0, 2.13, -0.10), 0.03)
	f.box(HallKit.mt("leather"), Vector3(0.96, 0.06, 1.60), Vector3(0, 2.18, -0.10), 0.03)
	for sx: float in [-1.0, 1.0]:
		f.beam(ir, Vector3(sx * 0.50, 2.30, -0.90), Vector3(sx * 0.50, 2.30, 0.66), 0.018, 0.018)
		for z: float in [-0.9, -0.1, 0.66]:
			f.beam(ir, Vector3(sx * 0.50, 2.16, z), Vector3(sx * 0.50, 2.30, z), 0.018, 0.018)
	HallKit.crate(f, Vector3(-0.18, 2.21, -0.42), 0.42, 0.2)
	f.box(HallKit.mt("leather"), Vector3(0.62, 0.26, 0.38), Vector3(0.10, 2.34, 0.22), 0.04)
	# Rương sau xe.
	f.box(HallKit.mt("leather"), Vector3(0.98, 0.46, 0.40), Vector3(0, 0.93, -1.20), 0.04)
	for sx: float in [-1.0, 1.0]:
		f.box(ir, Vector3(0.05, 0.48, 0.42), Vector3(sx * 0.30, 0.93, -1.20), 0.004)
	# Ghế xà ích: đệm da, tựa thấp, ván để chân.
	f.box(wd, Vector3(1.10, 0.34, 0.46), Vector3(0, 1.26, 1.00), 0.02)
	f.box(HallKit.mt("leather"), Vector3(1.12, 0.09, 0.46), Vector3(0, 1.455, 1.04), 0.03)
	f.box(HallKit.mt("leather"), Vector3(1.12, 0.34, 0.07), Vector3(0, 1.66, 0.80), 0.025)
	f.beam(wd, Vector3(0, 0.98, 1.12), Vector3(0, 1.02, 1.86), 1.04, 0.05)
	f.beam(wd, Vector3(0, 1.02, 1.84), Vector3(0, 1.32, 1.98), 1.04, 0.04)
	for sx: float in [-1.0, 1.0]:
		f.beam(wd, Vector3(sx * 0.40, 0.64, 1.30), Vector3(sx * 0.40, 1.00, 1.50), 0.06, 0.06)
	# Càng xe hai bên ngựa, dây kéo.
	for sx: float in [-1.0, 1.0]:
		f.beam(wd, Vector3(sx * 0.36, 0.60, 1.35), Vector3(sx * 0.44, 1.02, 2.45), 0.06, 0.06)
		f.beam(wd, Vector3(sx * 0.44, 1.02, 2.45), Vector3(sx * 0.42, 1.10, HORSE_Z + 0.72), 0.055, 0.055)
	# Bánh xe quay được.
	L["wheels"] = []
	for q: Array in WHEELS:
		var piv := Node3D.new()
		piv.position = Vector3(q[0], q[1], q[2])
		(L["root"] as Node3D).add_child(piv)
		var mi := MeshInstance3D.new()
		mi.mesh = _wheel(q[1])
		mi.visibility_range_end = 120.0
		piv.add_child(mi)
		(L["wheels"] as Array).append([piv, float(q[1])])
	# Ngựa.
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/animal.gdshader")
	hm.set_shader_parameter("bob", 0.03)
	var hs := MeshInstance3D.new()
	hs.mesh = _horse_mesh()
	hs.material_override = hm
	hs.position = Vector3(0, 0, HORSE_Z)
	hs.visibility_range_end = 120.0
	(L["root"] as Node3D).add_child(hs)
	L["horse"] = hm
	L["wag"] = 0.0
	L["graze"] = 0.0
	L["phase"] = 0.0
	# Đèn đêm.
	var lt := OmniLight3D.new()
	lt.position = Vector3(0.85, 1.75, 0.95)
	lt.light_color = Color(1.0, 0.74, 0.44)
	lt.omni_range = 6.0
	lt.light_energy = 0.0
	lt.distance_fade_enabled = true
	lt.distance_fade_begin = 30.0
	lt.distance_fade_length = 15.0
	(L["root"] as Node3D).add_child(lt)
	L["lamp"] = lt
	f.solid(Vector3(1.62, 1.6, 3.3), Vector3(0, 0.8, 0))
	f.solid(Vector3(1.0, 1.6, 2.3), Vector3(0, 0.8, HORSE_Z))
	f.station("chai", Vector3(0.92, 0, HORSE_Z + 0.10), -PI * 0.5, Vector3(1.05, 0, HORSE_Z + 0.10), {"job": "xe"})
	f.station("chai", Vector3(0.92, 0, HORSE_Z - 0.55), -PI * 0.5, Vector3(1.05, 0, HORSE_Z - 0.55), {"job": "xe"})
	f.station("dung", Vector3(1.45, 0, 1.9), PI * 0.5, Vector3(1.45, 0, 1.9), {"job": "xe"})
	(L["kit"] as HallKit.R).pts["xe"] = Vector3(1.35, 0, 0.7)


static var _wheels := {}


static func _wheel(r: float) -> ArrayMesh:
	var key := "%.2f" % r
	if _wheels.has(key):
		return _wheels[key]
	var b := GeoKit.Batch.new()
	var wd := GeoKit.flat("af3_wheel", Color(0.58, 0.40, 0.12), 0.5)
	var ir := HallKit.mt("iron")
	var n := 20
	for i in n:
		var a := TAU * i / n
		var c := TAU * (i + 1) / n
		var p := Vector3(0, cos(a), sin(a))
		var q := Vector3(0, cos(c), sin(c))
		b.beam(wd, p * (r - 0.045), q * (r - 0.045), 0.055, 0.06, 0.0, (p + q).normalized())
		b.beam(ir, p * (r - 0.008), q * (r - 0.008), 0.06, 0.016, 0.0, (p + q).normalized())
	for i in 10:
		var a := TAU * (i + 0.5) / 10.0
		b.cyl(wd, Vector3(0, cos(a), sin(a)) * 0.06, Vector3(0, cos(a), sin(a)) * (r - 0.06), 0.022, 0.016, 6)
	b.cyl(wd, Vector3(-0.10, 0, 0), Vector3(0.10, 0, 0), 0.075, 0.075, 10)
	b.cyl(ir, Vector3(-0.115, 0, 0), Vector3(0.115, 0, 0), 0.035, 0.035, 8)
	_wheels[key] = b.commit()
	return _wheels[key]


static var _horse: ArrayMesh


## Ngựa kéo lông nâu, bờm đen, cao 1,55 m tới vai, có vòng cổ và dây cương.
static func _horse_mesh() -> ArrayMesh:
	if _horse != null:
		return _horse
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coat := Color(0.42, 0.25, 0.14)
	var belly := Color(0.36, 0.22, 0.13)
	var dark := Color(0.10, 0.07, 0.06)
	var sock := Color(0.16, 0.10, 0.07)
	var hoof := Color(0.14, 0.12, 0.11)
	var strap := Color(0.17, 0.08, 0.05)
	var no := Vector2.ZERO
	# Thân: ngực sâu, mông tròn, bụng thon, sống lưng hơi võng.
	Animal._ell(st, Vector3(0, 1.17, 0.02), Vector3(0.29, 0.33, 0.66), coat, 0, no, Basis(), belly, 10, 14)
	Animal._ell(st, Vector3(0, 1.21, 0.46), Vector3(0.265, 0.36, 0.36), coat, 0, no, Basis(), belly, 9, 13)
	Animal._ell(st, Vector3(0, 1.24, -0.50), Vector3(0.30, 0.34, 0.38), coat, 0, no, Basis(), belly, 9, 13)
	for sx: float in [-1.0, 1.0]:
		Animal._ell(st, Vector3(0.16 * sx, 1.06, -0.56), Vector3(0.14, 0.36, 0.23), coat, 0, no, Basis(Vector3.RIGHT, -0.12), Color(-1, 0, 0), 8, 10)
		Animal._ell(st, Vector3(0.15 * sx, 1.08, 0.52), Vector3(0.11, 0.33, 0.18), coat, 0, no, Basis(Vector3.RIGHT, 0.15), Color(-1, 0, 0), 8, 10)
	# Chân: đùi, gối, cẳng, cổ chân, móng (một khối quay quanh khớp háng / vai).
	for q: Array in [[1, -1.0, 0.54], [2, 1.0, 0.54], [3, -1.0, -0.56], [4, 1.0, -0.56]]:
		var part: int = q[0]
		var x: float = 0.155 * float(q[1])
		var z: float = q[2]
		var back := part >= 3
		var piv := Vector2(1.02, z)
		var knee := Vector3(x, 0.54, z + (-0.05 if back else 0.02))
		var fet := Vector3(x, 0.15, z + (-0.03 if back else 0.0))
		Animal._limb(st, Vector3(x, 1.0, z), knee, 0.105 if back else 0.088, 0.056, coat, part, piv, 9, sock)
		Animal._ell(st, knee, Vector3(0.056, 0.065, 0.062), sock, part, piv, Basis(), Color(-1, 0, 0), 6, 8)
		Animal._limb(st, knee, fet, 0.046, 0.036, sock, part, piv, 8)
		Animal._ell(st, fet, Vector3(0.048, 0.05, 0.055), sock, part, piv, Basis(), Color(-1, 0, 0), 5, 8)
		Animal._limb(st, fet, Vector3(x, 0.07, z + 0.035), 0.042, 0.05, sock, part, piv, 8)
		Animal._limb(st, Vector3(x, 0.08, z + 0.035), Vector3(x, 0.0, z + 0.05), 0.055, 0.07, hoof, part, piv, 9)
	# Cổ vạm vỡ cong lên, đầu dài, má, mũi, tai, mắt, bờm.
	var np := Vector2(1.32, 0.62)
	var neck := [Vector3(0, 1.30, 0.62), Vector3(0, 1.52, 0.82), Vector3(0, 1.72, 0.96), Vector3(0, 1.84, 1.02)]
	var nr := [0.215, 0.165, 0.128, 0.115]
	for i in 3:
		Animal._limb(st, neck[i], neck[i + 1], nr[i], nr[i + 1], coat, 5, np, 12)
		Animal._ell(st, neck[i + 1], Vector3.ONE * float(nr[i + 1]), coat, 5, np, Basis(), Color(-1, 0, 0), 7, 10)
	var hb := Basis(Vector3.RIGHT, 0.88)
	Animal._ell(st, Vector3(0, 1.83, 1.10), Vector3(0.105, 0.125, 0.17), coat, 5, np, hb, Color(-1, 0, 0), 8, 11)
	Animal._limb(st, Vector3(0, 1.81, 1.14), Vector3(0, 1.53, 1.40), 0.105, 0.062, coat, 5, np, 11, coat.darkened(0.25))
	Animal._ell(st, Vector3(0, 1.515, 1.415), Vector3(0.062, 0.068, 0.075), Color(0.20, 0.13, 0.10), 5, np, hb, Color(-1, 0, 0), 7, 10)
	for sx: float in [-1.0, 1.0]:
		Animal._ell(st, Vector3(0.055 * sx, 1.74, 1.13), Vector3(0.05, 0.10, 0.09), coat, 5, np, hb, Color(-1, 0, 0), 6, 8)
		Animal._limb(st, Vector3(0.055 * sx, 1.93, 1.04), Vector3(0.075 * sx, 2.06, 1.05), 0.034, 0.006, coat, 5, np, 7)
		Animal._ell(st, Vector3(0.094 * sx, 1.82, 1.17), Vector3(0.016, 0.022, 0.022), Color(0.02, 0.02, 0.02), 5, np, Basis(), Color(-1, 0, 0), 5, 7)
		Animal._ell(st, Vector3(0.034 * sx, 1.53, 1.47), Vector3(0.012, 0.014, 0.012), Color(0.05, 0.03, 0.03), 5, np, Basis(), Color(-1, 0, 0), 4, 6)
		# Đầu cương: dây má, vòng hàm thiếc.
		Animal._chain(st, [Vector3(0.108 * sx, 1.90, 1.06), Vector3(0.098 * sx, 1.72, 1.25), Vector3(0.070 * sx, 1.58, 1.37)], 0.009, 0.009, strap, 5, np, 5)
	for i in 9:
		var t := i / 8.0
		var a := (neck[0] as Vector3).lerp(neck[3], t) + Vector3(0, 0.12 - 0.02 * t, -0.13 + 0.03 * t)
		Animal._ell(st, a + Vector3(0.05, -0.05, 0), Vector3(0.05, 0.13, 0.055), dark, 5, np, Basis(Vector3.BACK, 0.35), Color(-1, 0, 0), 5, 7)
	Animal._ell(st, Vector3(0, 1.92, 1.13), Vector3(0.03, 0.08, 0.04), dark, 5, np, hb, Color(-1, 0, 0), 5, 6)
	# Đuôi dài.
	var tp := Vector2(1.4, -0.84)
	Animal._chain(st, [Vector3(0, 1.40, -0.82), Vector3(0, 1.24, -0.96), Vector3(0, 0.95, -1.00), Vector3(0, 0.62, -0.97)], 0.045, 0.06, dark, 6, tp, 8)
	Animal._ell(st, Vector3(0, 0.60, -0.97), Vector3(0.055, 0.14, 0.055), dark, 6, tp, Basis(), Color(-1, 0, 0), 6, 7)
	# Vòng cổ kéo xe, đai bụng, đai lưng.
	for i in 18:
		var a0 := TAU * i / 18.0
		var a1 := TAU * (i + 1) / 18.0
		var tilt := Basis(Vector3.RIGHT, 0.55)
		Animal._limb(st, Vector3(0, 1.30, 0.70) + tilt * Vector3(cos(a0) * 0.235, sin(a0) * 0.33, 0), Vector3(0, 1.30, 0.70) + tilt * Vector3(cos(a1) * 0.235, sin(a1) * 0.33, 0), 0.045, 0.045, strap, 0, no, 6)
		for q: Array in [[0.12, 0.305, 0.345, 1.17], [-0.30, 0.31, 0.345, 1.20]]:
			Animal._limb(st, Vector3(cos(a0) * float(q[1]), float(q[3]) + sin(a0) * float(q[2]), q[0]), Vector3(cos(a1) * float(q[1]), float(q[3]) + sin(a1) * float(q[2]), q[0]), 0.018, 0.018, strap, 0, no, 5)
	for sx: float in [-1.0, 1.0]:
		Animal._chain(st, [Vector3(0.25 * sx, 1.28, 0.62), Vector3(0.31 * sx, 1.18, 0.12), Vector3(0.32 * sx, 1.12, -0.30), Vector3(0.36 * sx, 1.02, -0.98)], 0.016, 0.016, strap, 0, no, 5)
	_horse = st.commit()
	return _horse


## Ngựa đứng đợi: vẫy đuôi, thỉnh thoảng gật đầu xuống rồi ngẩng lên.
func _horse_idle(L: Dictionary, delta: float) -> void:
	var m: ShaderMaterial = L["horse"]
	L["wag"] = float(L["wag"]) + delta * 2.2
	m.set_shader_parameter("wag", L["wag"])
	var on: bool = not riding.is_empty() and riding.get("L") == L
	var u := fposmod(_t + float((L["root"] as Node).get_instance_id() % 13), 19.0)
	var want := 0.0 if on else 0.55 * smoothstep(9.0, 10.5, u) * (1.0 - smoothstep(14.0, 15.5, u))
	L["graze"] = lerpf(float(L["graze"]), want, 1.0 - exp(-4.0 * delta))
	m.set_shader_parameter("graze", L["graze"])
	if not on:
		m.set_shader_parameter("stride", 0.0)
	var h := float(world.get("daynight").get("hour"))
	(L["lamp"] as OmniLight3D).light_energy = 1.3 if h < 6.0 or h > 18.3 else 0.0


# ---------- Phím F ----------

func foot_options(p: Vector3) -> Array:
	var out: Array = []
	if not riding.is_empty() or not _act.is_empty():
		return out
	if not _sit.is_empty():
		return [[-0.5, 9.0, {"type": "act", "text": tr("[F] Đứng dậy"), "call": _stand}]]
	for it: Dictionary in items:
		var xf: Transform3D = it["xf"]
		var d := p.distance_to(xf.origin)
		if d > 7.0:
			continue
		var n: int = it["n"]
		match str(it["kind"]):
			"well":
				var gap := d - float(it["r"])
				if gap < 1.35:
					out.append([gap + 0.4, 2.0, {"type": "act", "text": tr("[F] Múc nước uống"), "call": drink.bind(it)}])
			"bench":
				for s: Dictionary in _seats(it):
					var ds := p.distance_to(s["front"])
					if ds < 1.2:
						out.append([ds, 1.2, {"type": "act", "text": tr("[F] Ngồi nghỉ"), "call": sit.bind(it, s)}])
			"board":
				var db := p.distance_to(xf * Vector3(0, 0, 0.9))
				if db < 1.7:
					out.append([db, 1.7, {"type": "act", "text": tr("[F] Đọc cáo thị"), "call": read_board, "do": "doc", "pt": xf * Vector3(0, 1.45, 0)}])
				var dw := p.distance_to(xf * Vector3(0.75, 0, 0.75))
				if Game.notoriety >= 0.25 and dw < 1.1:
					out.append([dw - 0.5, 1.1, {"type": "act", "text": tr("[F] Xé tờ truy nã của mình"), "call": tear_poster, "do": "nhat", "pt": xf * Vector3(0.75, 1.35, 0.10), "prop": "to_giay"}])
			"bell":
				var dc := p.distance_to(xf * BELL_STAND)
				if dc < 0.95:
					out.append([dc, 0.95, {"type": "act", "text": tr("[F] Rung chuông báo động"), "call": ring.bind(it)}])
			"stall":
				if live.has(n) and _keeper(n) != null:
					var ds := p.distance_to(xf * Vector3(0, 0, 1.35))
					if ds < 1.9:
						out.append([ds, 1.9, {"type": "act", "text": tr("[F] Mua bánh nhân thịt (%d vàng)") % PIE, "call": buy_pie.bind(it), "do": "tien", "late": true, "pt": _keeper(n).global_position + Vector3(0, 1.1, 0)}])
			"coach":
				if live.has(n) and _keeper(n) != null:
					var dx := minf(p.distance_to(xf * Vector3(1.35, 0, 0.7)), p.distance_to(_keeper(n).global_position) - 0.4)
					if dx < 1.9:
						out.append([dx, 1.9, {"type": "act", "text": tr("[F] Đi nhờ xe ngựa"), "call": open_coach.bind(it)}])
	return out


## Người đứng quầy / phu xe còn nói chuyện được (chưa bị đánh gục, không hoảng).
func _keeper(n: int) -> HallCrowd.Clerk:
	var cr: HallCrowd = live[n]["crowd"]
	if cr == null or cr.people.is_empty():
		return null
	var c := cr.people[0] as HallCrowd.Clerk
	return c if c != null and c.can_talk() else null


# ---------- Uống nước, ăn bánh ----------

func _begin_act(k: String, len: float, face: Vector3) -> bool:
	var ch: PlayerCharacter = world.get("character")
	if ch == null or not ch.alive or not _act.is_empty() or float(ch.get("_act_t")) > 0.0:
		return false
	var to := face - ch.global_position
	var pose := PaddlePose.new()
	pose.weight = 0.0
	ch.human.skeleton.add_child(pose)
	var prop := MeshInstance3D.new()
	prop.mesh = _prop(k)
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prop.visible = false
	ch.human.add_child(prop)
	ch.human.set_weapon("none")
	_act = {"k": k, "t": 0.0, "len": len, "pose": pose, "prop": prop, "yaw": atan2(to.x, to.z), "hp": ch.hp, "done": false}
	return true


static var _props := {}


static func _prop(k: String) -> ArrayMesh:
	if not _props.has(k):
		var b := GeoKit.Batch.new()
		if k == "uong":
			TownProps.put(b, HallKit.mt("wood"), TownProps.lathe("af3_cup", [Vector2(0.0, -0.045), Vector2(0.032, -0.045), Vector2(0.040, 0.045), Vector2(0.035, 0.045), Vector2(0.028, -0.036), Vector2(0.0, -0.036)], 12), Transform3D.IDENTITY)
		else:
			TownProps.put(b, GeoKit.flat("af3_crust", Color(0.72, 0.44, 0.18), 0.7), TownProps.lathe("af3_pie", [Vector2(0.0, 0.0), Vector2(0.065, 0.0), Vector2(0.082, 0.035), Vector2(0.088, 0.04), Vector2(0.078, 0.052), Vector2(0.0, 0.066)], 12), Transform3D(Basis(), Vector3(0, -0.03, 0)))
		_props[k] = b.commit()
	return _props[k]


func drink(it: Dictionary) -> void:
	if _begin_act("uong", 4.2, (it["xf"] as Transform3D).origin):
		Sfx.play("splash", (it["xf"] as Transform3D).origin + Vector3(0, 0.8, 0), -16.0, 1.5)


func buy_pie(it: Dictionary) -> bool:
	if Game.gold < PIE:
		Game.say(tr("Không đủ %d vàng.") % PIE)
		return false
	if not _begin_act("an", 5.6, (it["xf"] as Transform3D).origin):
		return false
	var c := _keeper(it["n"])
	if c != null:
		c.greet()
	Game.add_gold(-PIE)
	Sfx.play("coin", null, -8.0)
	return true


func _end_act() -> void:
	if _act.is_empty():
		return
	for k: String in ["pose", "prop"]:
		if is_instance_valid(_act[k]):
			(_act[k] as Node).queue_free()
	_act = {}


## Tay cầm cốc / bánh đưa lên miệng. Bấm đi hoặc bị đánh thì thôi.
func _hold_act(delta: float) -> void:
	if _act.is_empty():
		return
	var ch: PlayerCharacter = world.get("character")
	var t := float(_act["t"]) + delta
	_act["t"] = t
	if ch == null or not ch.active or not ch.alive or ch.hp < float(_act["hp"]) - 0.5 or ch.level != "land" \
			or (t > 0.4 and absf(Input.get_axis("move_left", "move_right")) + absf(Input.get_axis("move_back", "move_fwd")) > 0.4):
		_end_act()
		return
	ch.set("_act_t", 0.2)
	ch.yaw = lerp_angle(ch.yaw, float(_act["yaw"]), 1.0 - exp(-9.0 * delta))
	ch.human.play(Human.A_IDLE, 0.25)
	var pose: PaddlePose = _act["pose"]
	var prop: MeshInstance3D = _act["prop"]
	var len: float = _act["len"]
	pose.weight = smoothstep(0.05, 0.5, t) * (1.0 - smoothstep(len - 0.5, len - 0.05, t))
	var g := ch.human.global_transform
	if _act["k"] == "chuong":
		# Bước tới dưới dây, nắm đầu dây, kéo ba nhịp theo đúng nhịp chuông.
		if not live.has(_act["n"]):
			_end_act()
			return
		var a: Vector3 = _act["from"]
		var b: Vector3 = _act["to"]
		var u := clampf(t / 0.4, 0.0, 1.0)
		ch.global_position = Vector3(lerpf(a.x, b.x, u), ch.global_position.y, lerpf(a.z, b.z, u))
		if u < 1.0 and Vector2(a.x - b.x, a.z - b.z).length() > 0.15:
			ch.human.play(Human.A_WALK, 0.15)
		pose.use_l = false
		pose.hand_r = (live[_act["n"]]["rope"] as Node3D).global_transform * Vector3(0, -0.84, 0)
		pose.axis_r = Vector3.UP
		pose.fing_r = g.basis * Vector3(0.75, 0.0, 0.65)
		pose.lean = 0.04 + 0.10 * maxf(0.0, sin((t - 0.6) * BELL_W))
	elif _act["k"] == "uong":
		# Nhúng cốc vào thùng nước trên miệng giếng, nâng lên, ngửa cổ uống, hạ xuống.
		var up := smoothstep(1.0, 1.7, t) * (1.0 - smoothstep(3.3, 3.9, t))
		var tip := smoothstep(1.7, 2.1, t) * (1.0 - smoothstep(3.0, 3.4, t))
		var at := Vector3(-0.12, 0.98, 0.50).lerp(Vector3(-0.040, 1.592, 0.232), up)
		pose.use_l = false
		# Đưa lên miệng: bàn tay vòng phía trước cốc, cổ tay ở dưới và ngoài, không thì cẳng tay che ngang mặt.
		pose.hand_r = g * (at + Vector3(-0.055, -0.015, -0.015).lerp(Vector3(-0.042, -0.012, 0.022), up))
		pose.axis_r = g.basis * Vector3(0.25, 0.9, 0.1).lerp(Vector3(0.1, 0.95, 0.1), up)
		pose.fing_r = g.basis * Vector3(0.75, 0.0, 0.65).lerp(Vector3(0.85, 0.35, -0.05), up)
		pose.lean = lerpf(0.34 * smoothstep(0.1, 0.8, t), -0.06, up)
		prop.transform = Transform3D(Basis(Vector3.RIGHT, -0.95 * tip), at)
		if t > 2.4 and not bool(_act["done"]):
			_act["done"] = true
			ch.stamina = 1.0
			if _t - _drank > 25.0:
				ch.hp = minf(ch.max_hp, ch.hp + ch.max_hp * WELL_HEAL)
				_drank = _t
			_act["hp"] = ch.hp
	else:
		# Hai tay nâng bánh, cắn ba miếng.
		var bite := 0.0
		for b: float in [0.9, 2.3, 3.7]:
			bite = maxf(bite, smoothstep(b, b + 0.35, t) * (1.0 - smoothstep(b + 0.65, b + 1.0, t)))
		var at := Vector3(-0.02, 1.30, 0.30).lerp(Vector3(-0.035, 1.575, 0.288), bite)
		pose.use_l = true
		for sx: float in [-1.0, 1.0]:
			var h := g * (at + Vector3(sx * 0.085, -0.02, -0.02))
			# Lúc cắn: ngón hướng lên và vào trong, ngón cái phía mình, cổ tay nằm dưới bánh cho khuỷu buông xuống.
			var ax := g.basis * Vector3(-sx * 0.3, 0.85, 0.3).lerp(Vector3(-sx * 0.2, 0.5, -0.8), bite)
			var fi := g.basis * Vector3(-sx * 0.55, -0.1, 0.8).lerp(Vector3(-sx * 0.6, 0.7, 0.3), bite)
			if sx > 0.0:
				pose.hand_l = h
				pose.axis_l = ax
				pose.fing_l = fi
			else:
				pose.hand_r = h
				pose.axis_r = ax
				pose.fing_r = fi
		pose.lean = 0.05 + 0.05 * bite
		prop.transform = Transform3D(Basis(Vector3.RIGHT, -0.5 * bite).scaled(Vector3.ONE * lerpf(1.0, 0.62, smoothstep(1.3, 4.4, t))), at)
		if t > 4.5 and not bool(_act["done"]):
			_act["done"] = true
			ch.hp = minf(ch.max_hp, ch.hp + ch.max_hp * PIE_HEAL)
			_act["hp"] = ch.hp
	prop.visible = _act["k"] != "chuong" and pose.weight > 0.55 and not (_act["k"] == "an" and t > 4.7)
	if t >= len:
		_end_act()


# ---------- Ngồi ghế ----------

func _seats(it: Dictionary) -> Array:
	var xf: Transform3D = it["xf"]
	var out: Array = []
	for x: float in [-0.42, 0.42]:
		out.append({"seat": xf * Vector3(x, 0, 0.32), "front": xf * Vector3(x, 0, 0.62), "yaw": xf.basis.get_euler().y})
	return out


func sit(it: Dictionary, s: Dictionary) -> void:
	var ch: PlayerCharacter = world.get("character")
	if ch == null or not ch.alive or not _sit.is_empty():
		return
	_sit = {"it": it, "s": s, "k": 0.0, "from": ch.global_position, "hp": ch.hp}
	ch.human.set_weapon("none")


func _stand() -> void:
	if _sit.is_empty():
		return
	_sit = {}
	var ch: PlayerCharacter = world.get("character")
	if ch != null:
		ch.human.position = Vector3.ZERO
		ch.human.play(Human.A_IDLE, 0.35)


func _hold_seat(delta: float) -> void:
	if _sit.is_empty():
		return
	var ch: PlayerCharacter = world.get("character")
	if ch == null or not ch.active or not ch.alive or ch.ship != null or ch.level != "land" or ch.hp < float(_sit["hp"]) - 0.5 or bool(ch.get("aiming")) \
			or (float(_sit["k"]) > 0.5 and absf(Input.get_axis("move_left", "move_right")) + absf(Input.get_axis("move_back", "move_fwd")) > 0.4):
		_stand()
		return
	var k := minf(1.0, float(_sit["k"]) + delta / 1.1)
	_sit["k"] = k
	ch.set("_act_t", 0.25)
	var s: Dictionary = _sit["s"]
	var front: Vector3 = s["front"]
	var from: Vector3 = _sit["from"]
	ch.yaw = lerp_angle(ch.yaw, float(s["yaw"]), 1.0 - exp(-9.0 * delta))
	ch.velocity = Vector3.ZERO
	var m := minf(1.0, k * 2.2)
	ch.global_position = Vector3(lerpf(from.x, front.x, m), ch.global_position.y, lerpf(from.z, front.z, m))
	ch.human.rotation = Vector3(0, ch.yaw, 0)
	var seat: Vector3 = s["seat"]
	ch.human.position = (seat - ch.global_position) * smoothstep(0.42, 1.0, k)
	ch.human.play(Human.A_SIT if k > 0.42 else Human.A_IDLE, 0.45)
	if k >= 1.0:
		ch.hp = minf(ch.max_hp, ch.hp + ch.max_hp * REST_HEAL * delta)
		ch.stamina = minf(1.0, ch.stamina + delta * 0.5)
	_sit["hp"] = ch.hp


# ---------- Cáo thị, chuông ----------

func read_board() -> void:
	var lines: Array = []
	var stars := int(ceil(Game.notoriety))
	if Game.notoriety >= 0.25:
		var head := Bounty.price_now()
		lines.append(tr("TRUY NÃ: thuyền trưởng cướp biển, %d sao. Bắt được hay lấy đầu đều thưởng %s vàng.") % [stars, HUD.fmt(head)] if head > 0 \
				else tr("TRUY NÃ: thuyền trưởng cướp biển, %d sao. Ai chỉ chỗ được thưởng %s vàng.") % [stars, HUD.fmt(stars * 200)])
	var best := (world.get("halls") as Halls).price_best()
	if not best.is_empty():
		var r: Dictionary = best[int(Game.day_count) % mini(3, best.size())]
		lines.append(tr("TIN BUÔN: %s đang được giá ở %s, %d vàng một phần.") % [Economy.res_name(r["id"]), tr(str((r["to"] as Island).def["port"])), r["sell"]])
	lines.append(tr(str(TALES[int(Game.day_count) % TALES.size()])))
	(world.get("hud") as HUD).show_dialogue("Bảng cáo thị", lines)


func tear_poster() -> bool:
	if Game.notoriety < 0.25:
		return false
	var ch: PlayerCharacter = world.get("character")
	Sfx.play("ui", null, -4.0, 0.7)
	if _guard_sees(18.0):
		world.call("_add_notoriety", 0.25, tr("xé cáo thị trước mặt lính"))
		return false
	if Halls._done_today("cao_thi"):
		Game.say(tr("Hôm nay đã xé rồi, tờ mới lại dán lên. Để mai."))
		return false
	Game.town["cao_thi"] = int(Game.day_count)
	Game.ease_wanted(TEAR)
	Game.say(tr("Xé tờ truy nã: bớt người nhận ra bạn."))
	Game.save_game()
	return true


func _guard_sees(reach: float) -> bool:
	var ch: PlayerCharacter = world.get("character")
	for cr_v: Variant in world.get("crowds"):
		if is_instance_valid(cr_v) and (cr_v as Crowd).visible and (cr_v as Crowd).guard_sees(ch.global_position, reach):
			return true
	return false


func ring(it: Dictionary) -> int:
	var n: int = it["n"]
	if float(_bell_t.get(n, 0.0)) > 0.0 or not live.has(n):
		return 0
	var xf: Transform3D = it["xf"]
	if not _begin_act("chuong", 3.9, xf * Vector3(0, 0, 0.74)):
		return 0
	var ch: PlayerCharacter = world.get("character")
	_act["n"] = n
	_act["from"] = ch.global_position
	_act["to"] = xf * BELL_STAND
	_act["yaw"] = xf.basis.get_euler().y + PI
	_bell_t[n] = BELL_T + 0.6         # tay với tới dây rồi chuông mới lắc
	var at := xf * Vector3(0, 2.4, 0.6)
	for i in 4:
		get_tree().create_timer(0.85 + i * TAU / BELL_W).timeout.connect(func() -> void: Sfx.play("combat_bell", at, 2.0, 0.92))
	var seen := _guard_sees(16.0)
	var called := 0
	for cr_v: Variant in world.get("crowds"):
		if is_instance_valid(cr_v) and (cr_v as Crowd).ready_done:
			called += (cr_v as Crowd).call_guards(at, BELL_R)
	if seen:
		world.call("_add_notoriety", 0.25, tr("rung chuông báo động giả"))
	elif called > 0:
		Game.say(tr("Lính tuần nghe chuông, đang chạy tới."))
	return called


# ---------- Xe ngựa ----------

func stops() -> Array:
	return items.filter(func(it: Dictionary) -> bool: return it["kind"] == "coach")


## Quãng đường bộ giữa hai trạm (m), cộng theo các tuyến nối nhau.
func road_len(a: String, b: String) -> float:
	var ml: Mainland = world.get("mainland")
	var ia := Mainland.ROUTE.find(a)
	var ib := Mainland.ROUTE.find(b)
	var sum := 0.0
	for li in ml.roads.size():
		var k := Mainland.ROUTE.find(str(ml.road_ends[li][0]))
		if k >= mini(ia, ib) and k < maxi(ia, ib):
			var pts: PackedVector2Array = ml.roads[li]
			for i in pts.size() - 1:
				sum += pts[i].distance_to(pts[i + 1])
	return sum


func fare(a: String, b: String) -> int:
	var f := COACH_BASE + road_len(a, b) * COACH_PER_M
	if Game.wanted_stars() >= 2:
		f *= 3.0
	return int(round(f / 5.0)) * 5


func open_coach(it: Dictionary) -> void:
	var c := _keeper(it["n"])
	if c != null:
		c.greet()
	var rows: Array = []
	for to: Dictionary in stops():
		if to == it:
			continue
		var km := road_len(it["id"], to["id"])
		var cost := fare(it["id"], to["id"])
		var tt := to
		var isl: Island = to["isl"]
		rows.append({"title": tr(str(isl.def["name"])), "desc": tr("%s vàng, chừng %.1f giờ đường.") % [HUD.fmt(cost), km / 1000.0 / COACH_KMH * 4.0] + ((" " + tr("Phu xe đòi gấp ba vì bạn đang bị truy nã.")) if Game.wanted_stars() >= 2 else ""),
			"ok": Game.gold >= cost, "act": func() -> void:
				(world.get("hud") as HUD).close_modal()
				ride(it, tt)})
	(world.get("hud") as HUD).open_offers("XE NGỰA", rows, tr("Lên xe"))


## Lên ghế cạnh phu xe, xe chạy một đoạn trên đường rồi tối màn hình, tới nơi thì xuống cạnh trạm bên kia.
func ride(from: Dictionary, to: Dictionary) -> bool:
	if not riding.is_empty() or not live.has(from["n"]):
		return false
	var ch: PlayerCharacter = world.get("character")
	if (world.get("halls") as Halls).watched():
		Game.say(tr("Đang bị đuổi đánh, phu xe không dám cho lên."))
		return false
	var cost := fare(from["id"], to["id"])
	if Game.gold < cost:
		return false
	var hud: HUD = world.get("hud")
	Game.add_gold(-cost)
	Sfx.play("coin")
	var L: Dictionary = live[from["n"]]
	var km := road_len(from["id"], to["id"])
	riding = {"it": from, "L": L, "s": 0.0, "v": 0.0, "go": false}
	hud.fade(1.0, 0.35)
	await get_tree().create_timer(0.45).timeout
	# Phu xe lên ghế: người đứng cạnh ngựa ẩn đi, người cầm cương hiện ra.
	(L["crowd"] as HallCrowd).set_process(false)
	(L["crowd"] as HallCrowd).visible = false
	var dr := Human.create(DRIVER, 40 + int(from["n"]), 0)
	(L["root"] as Node3D).add_child(dr)
	dr.position = DRIVER_SEAT + Vector3(0, -0.47, 0.32)
	dr.play(Human.A_SIT, 0.0)
	var dp := PaddlePose.new()
	dr.skeleton.add_child(dp)
	dp.weight = 1.0
	var reins: Array = []
	for sx: float in [-1.0, 1.0]:
		var rn := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.008
		cy.bottom_radius = 0.008
		cy.height = 1.0
		cy.radial_segments = 5
		rn.mesh = cy
		rn.material_override = HallKit.mt("leather")
		(L["root"] as Node3D).add_child(rn)
		var a := DRIVER_SEAT + Vector3(sx * 0.10, 0.36, 0.42)
		var b := Vector3(sx * 0.075, 1.60, HORSE_Z + 1.33)
		rn.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())).scaled_local(Vector3(1, a.distance_to(b), 1)), (a + b) * 0.5)
		reins.append(rn)
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 6000.0
	add_child(cam)
	riding.merge({"driver": dr, "pose": dp, "reins": reins, "cam": cam, "old": ch.camera, "path": _path_of(from), "home": from["xf"], "go": true}, true)
	ch.human.set_weapon("none")
	_hold_ride(0.0)
	cam.current = true
	hud.fade(0.0, 0.4)
	Sfx.play("whistle", (from["xf"] as Transform3D).origin, -6.0, 0.8)
	await get_tree().create_timer(6.2).timeout
	hud.fade(1.0, 0.7)
	await get_tree().create_timer(0.8).timeout
	# Xe về trạm cũ (chuyến sau), người chơi xuống ở trạm mới.
	riding["go"] = false
	(L["root"] as Node3D).transform = from["xf"]
	dr.queue_free()
	for rn_v: Variant in reins:
		(rn_v as Node).queue_free()
	(L["crowd"] as HallCrowd).set_process(true)
	(L["crowd"] as HallCrowd).visible = true
	ch.human.position = Vector3.ZERO
	ch.human.rotation = Vector3(0, ch.yaw, 0)
	var at := (to["xf"] as Transform3D) * Vector3(1.55, 0.0, 0.6)
	(world.get("mainland") as Mainland).prepare(at)
	at.y = float(world.call("terrain_height", at)) + 0.1
	var face := (to["xf"] as Transform3D).basis.z
	world.set("_land_island", to["isl"])
	ch.place(at, atan2(face.x, face.z) + PI)
	ch.set("cam_yaw", atan2(face.x, face.z))
	build_now(at)
	(ch.camera as Camera3D).current = true
	cam.queue_free()
	riding = {}
	var dn: Node = world.get("daynight")
	dn.call("set_hour", fposmod(float(dn.get("hour")) + km / 1000.0 / COACH_KMH * 4.0, 24.0))
	await get_tree().create_timer(0.4).timeout
	hud.fade(0.0, 0.8)
	Game.say(tr("Đã tới %s.") % tr(str((to["isl"] as Island).def["name"])))
	Game.save_game()
	return true


## Đường xe chạy: từ chỗ đậu dọc theo tuyến đường, giữ một bên lề.
func _path_of(it: Dictionary) -> PackedVector3Array:
	var ml: Mainland = world.get("mainland")
	var pts: PackedVector2Array = ml.roads[int(it["leg"])]
	var out := PackedVector3Array()
	var o := (it["xf"] as Transform3D).origin
	out.append(o)
	var n := pts.size()
	for i in range(1, mini(n - 1, 9)):
		var k := i if int(it["end"]) == 0 else n - 1 - i
		var kn := k + (1 if int(it["end"]) == 0 else -1)
		var dir := (pts[kn] - pts[k]).normalized()
		var p := pts[k] - Vector2(-dir.y, dir.x) * 1.4
		if (Vector2(p.x, p.y) - Vector2(o.x, o.z)).dot(dir) > 6.0:
			out.append(Vector3(p.x, 0, p.y))
	return out


func _on_path(path: PackedVector3Array, s: float) -> Vector3:
	for i in path.size() - 1:
		var a := Vector2(path[i].x, path[i].z)
		var b := Vector2(path[i + 1].x, path[i + 1].z)
		var l := a.distance_to(b)
		if s <= l or i == path.size() - 2:
			var q := a.lerp(b, s / maxf(l, 0.01))
			return Vector3(q.x, float(world.call("terrain_height", Vector3(q.x, 0, q.y))), q.y)
		s -= l
	return path[0]


func _hold_ride(delta: float) -> void:
	if riding.is_empty():
		return
	var ch: PlayerCharacter = world.get("character")
	ch.set("_act_t", 0.3)
	ch.velocity = Vector3.ZERO
	if not bool(riding["go"]):
		return
	var L: Dictionary = riding["L"]
	var root: Node3D = L["root"]
	var v := move_toward(float(riding["v"]), 2.9, delta * 1.1)
	riding["v"] = v
	var s := float(riding["s"]) + v * delta
	riding["s"] = s
	var path: PackedVector3Array = riding["path"]
	# Trục sau và chỗ ngựa đứng cùng nằm trên đường: thân xe quay theo.
	var a := _on_path(path, s)
	var b := _on_path(path, s + 4.6)
	if s < 0.01:
		b = root.transform * Vector3(0, 0, 4.6)
	var fwd := (b - a).normalized()
	var right := Vector3.UP.cross(fwd).normalized()
	var want := Basis(right, fwd.cross(right), fwd)
	root.basis = root.basis.slerp(want, 1.0 - exp(-3.0 * delta)) if delta > 0.0 else root.basis
	root.position = a + Vector3(0, 0.02, 0)
	for q: Array in L["wheels"]:
		(q[0] as Node3D).rotation.x = s / float(q[1])
	var m: ShaderMaterial = L["horse"]
	L["phase"] = float(L["phase"]) + v * delta * 2.35
	m.set_shader_parameter("phase", L["phase"])
	m.set_shader_parameter("stride", clampf(v / 2.6, 0.0, 1.0))
	# Người chơi ngồi ghế bên trái, phu xe cầm cương bên phải; cả hai lắc nhẹ theo xe.
	var bump := 0.012 * sin(s * 5.1) * minf(1.0, v)
	var seat := root.transform * (BOX_SEAT + Vector3(0, bump, 0))
	var yaw := atan2(fwd.x, fwd.z)
	ch.yaw = yaw
	ch.global_position = root.transform * (BOX_SEAT + Vector3(0, -0.47 + bump, 0.32))
	ch.human.position = Vector3.ZERO
	ch.human.rotation = Vector3(0, yaw, 0)
	ch.human.visible = true
	ch.human.play(Human.A_SIT, 0.0 if delta <= 0.0 else 0.3)
	var dp: PaddlePose = riding["pose"]
	var gx := root.global_transform
	for sx: float in [-1.0, 1.0]:
		var h := gx * (DRIVER_SEAT + Vector3(sx * 0.10, 0.36 + 0.012 * sin(s * 4.0), 0.40))
		if sx > 0.0:
			dp.hand_l = h
			dp.axis_l = gx.basis * Vector3(-0.2, 0.9, -0.2)
			dp.fing_l = gx.basis * Vector3(-0.5, -0.1, 0.85)
		else:
			dp.hand_r = h
			dp.axis_r = gx.basis * Vector3(0.2, 0.9, -0.2)
			dp.fing_r = gx.basis * Vector3(0.5, -0.1, 0.85)
	dp.lean = 0.10
	var cam: Camera3D = riding["cam"]
	var eye := seat + right * (3.9 - 0.1 * s * 0.3) + Vector3(0, 1.25, 0) - fwd * (1.6 + s * 0.10)
	eye.y = maxf(eye.y, float(world.call("terrain_height", eye)) + 0.7)
	cam.global_position = eye if delta <= 0.0 else cam.global_position.lerp(eye, 1.0 - exp(-4.0 * delta))
	cam.look_at(seat + fwd * 1.6 + Vector3(0, 0.35, 0))
