class_name Halls
extends Node3D
## AF3 (27/12): những công trình vào được bên trong ở thành phố đất liền và cảng lớn: toà thị chính Kim Sa, nhà thờ Vọng Hải,
## nhà thờ Đồi Nho, nhà hội thương nhân Lam Hải, phường gốm Lò Gốm. Vỏ nhà dựng cùng thị trấn (scripts/hall_shell.gd ghi vào meta
## "halls" của đảo); ở đây lo cánh cửa, và khi người chơi tới gần thì dựng dần nội thất (scripts/hall_kit.gd), người trong nhà
## (scripts/hall_crowd.gd), đèn, ánh sáng nền trong phòng. Mỗi khung một miếng.
## Việc làm được: nộp phạt giảm truy nã, nhận lệnh truy bắt (toà thị chính); thắp nến, quyên góp, trốn trong toà giải tội (nhà
## thờ); tin giá các cảng, hợp đồng chở hàng (nhà hội). Dùng lại truy nã, nhuệ khí, hợp đồng của quests.gd.

const LOAD_R := 60.0
const FREE_R := 95.0
const OPEN_A := deg_to_rad(150.0)
const DOOR_R := 2.3
const FINE := 300              # vàng cho mỗi sao, tự tới nộp (hối lộ lính gác: Economy.BRIBE_PER_STAR = 350)
const CANDLE := 5
const CANDLE_MORALE := 4.0
const GIFTS := [[40, 6.0], [150, 14.0], [400, 24.0]]     # [vàng, nhuệ khí]: mỗi ngày một lần
const HIDE_DECAY := 45.0       # giây trốn trong toà giải tội cho một sao
const HIDE_FLOOR := 0.9        # trốn thì yên bớt chứ không sạch tội
const TRADE_K := 1.35          # hợp đồng chở hàng trả bấy nhiêu lần giá gốc

const NAMES := {
	"kim_sa/thi_chinh": "Toà thị chính Kim Sa",
	"vong_hai/nha_tho": "Nhà thờ Vọng Hải",
	"doi_che/nha_tho": "Nhà thờ Đồi Nho",
	"lam_hai/nha_hoi": "Nhà hội thương nhân Lam Hải",
	"lo_gom/nha_hoi": "Phường gốm Lò Gốm",
}

const ROBE := {"shirt": Color(0.12, 0.11, 0.12), "vest": Color(0.09, 0.08, 0.09), "sash": Color(0.32, 0.26, 0.18), "trousers": Color(0.09, 0.08, 0.09), "boots": Color(0.08, 0.06, 0.05), "tall_boots": false, "sleeves": true, "hat": "none"}
const COAT := {"shirt": Color(0.88, 0.86, 0.80), "vest": Color(0.34, 0.07, 0.09), "sash": Color(0.62, 0.48, 0.20), "trousers": Color(0.14, 0.12, 0.13), "boots": Color(0.08, 0.06, 0.05), "tall_boots": true, "sleeves": true, "hat": "none"}
const CLERK := {"shirt": Color(0.84, 0.82, 0.76), "vest": Color(0.20, 0.22, 0.26), "sash": Color(0.24, 0.18, 0.12), "trousers": Color(0.22, 0.20, 0.20), "boots": Color(0.12, 0.09, 0.07), "tall_boots": false, "sleeves": true, "hat": "none"}
const TRADER := {"shirt": Color(0.86, 0.82, 0.70), "vest": Color(0.22, 0.34, 0.30), "sash": Color(0.50, 0.38, 0.20), "trousers": Color(0.32, 0.26, 0.20), "boots": Color(0.18, 0.12, 0.08), "tall_boots": false, "sleeves": true, "hat": "none"}
const FOLK := {"shirt": Color(0.76, 0.70, 0.58), "vest": Color(0.36, 0.28, 0.20), "sash": Color(0.44, 0.28, 0.18), "trousers": Color(0.34, 0.28, 0.22), "boots": Color(0.20, 0.14, 0.10), "tall_boots": false, "sleeves": true, "hat": "none"}
const PORTER := {"shirt": Color(0.78, 0.72, 0.60), "vest": null, "sash": Color(0.32, 0.20, 0.14), "trousers": Color(0.30, 0.26, 0.24), "boots": Color(0.18, 0.12, 0.08), "tall_boots": false, "sleeves": false, "hat": "none"}

var world: Node
var places: Array = []         # xem setup()
var live := {}                 # id -> {root, kit, crowd, ...}
var stats := {}                # id -> {ms, peak, frames} (kịch bản thử)
var inside := {}               # công trình người chơi đang đứng trong ({} = ngoài trời)
var homes: Burglary            # AM2: nhà dân vào trộm được (scripts/burglary.gd)
var hiding := {}               # đang trốn trong toà giải tội: {e, from, yaw, cam, old, ui}
var _jobs := {}                # id -> việc đang dựng
var _tick := 0.0
var _day := -1
var _t := 0.0


# ---------- Save ----------

static func clean_save(v: Variant) -> Dictionary:
	var d: Dictionary = v if v is Dictionary else {}
	var out := {}
	for k: String in ["nen", "cong", "lenh_ngay", "cao_thi"]:
		if d.get(k) is float or d.get(k) is int:
			out[k] = int(d[k])
	var orders: Array = []
	if d.get("lenh") is Array:
		for q: Variant in d["lenh"]:
			if q is Dictionary and (q as Dictionary).get("kind") in ["assassinate", "ship"] and (q as Dictionary).has("id") and (q as Dictionary).has("reward"):
				orders.append(q)
	out["lenh"] = orders
	var trade := {}
	if d.get("buon") is Dictionary:
		for id: Variant in d["buon"]:
			var e: Variant = (d["buon"] as Dictionary)[id]
			if NAMES.has(str(id)) and e is Dictionary and (e as Dictionary).get("ngay") is float or e is Dictionary and (e as Dictionary).get("ngay") is int:
				var q: Variant = (e as Dictionary).get("q", {})
				var ok: bool = q is Dictionary and str((q as Dictionary).get("kind", "")) == "trade" and Economy.RES.has(str((q as Dictionary).get("res", "")))
				trade[str(id)] = {"ngay": int(e["ngay"]), "q": q if ok else {}}
	out["buon"] = trade
	return out


static func _done_today(k: String) -> bool:
	return int(Game.town.get(k, -1)) == int(Game.day_count)


# ---------- Khởi tạo ----------

func setup(w: Node) -> void:
	world = w
	name = "Halls"
	homes = Burglary.new()
	add_child(homes)
	homes.setup(w, self)
	for isl: Island in w.get("islands"):
		for e0: Dictionary in isl.get_meta("halls", []):
			var e := e0.duplicate(true)
			e["isl"] = isl
			e["xf"] = isl.global_transform * Transform3D(Basis(Vector3.UP, float(e["yaw"])), e["o"])
			e["inv"] = (e["xf"] as Transform3D).affine_inverse()
			var pl: Rect2 = e["plat"]
			e["rad"] = pl.size.length() * 0.5 + 3.0
			var c := pl.get_center()
			e["c"] = (e["xf"] as Transform3D) * Vector3(c.x, 1.0, c.y)
			var ap := float(e.get("apse", 0.0))
			var rm: Rect2 = e["room"]
			e["apse_rect"] = Rect2(-ap * 0.8, rm.position.y - HallShell.T - ap, ap * 1.6, ap + HallShell.T + 0.1) if ap > 0.0 else Rect2()
			places.append(e)
			for d: Dictionary in e["doors"]:
				_make_door(e, d)
	for e: Dictionary in places:
		_walls(e)


func place(id: String) -> Dictionary:
	for e: Dictionary in places:
		if str(e["id"]) == id:
			return e
	return {}


# ---------- Cánh cửa ----------

func _make_door(e: Dictionary, d: Dictionary) -> void:
	var hw := float(d["w"]) * 0.5
	var t := float(d.get("t", HallShell.T))
	var zi := float(d["z"]) - t * 0.5
	d["zi"] = zi
	d["a"] = 0.0
	d["want"] = 0.0
	d["idle"] = 0.0
	d["leaf"] = []
	for sx: float in [-1.0, 1.0]:
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		b.collision_layer = 1
		b.collision_mask = 0
		b.transform = (e["xf"] as Transform3D) * Transform3D(Basis(), Vector3(float(d["x"]) + sx * (hw - 0.005), 0.0, zi + 0.005))
		var mi := MeshInstance3D.new()
		mi.mesh = _leaf_mesh(hw - 0.012, float(d["h"]) - 0.01, sx)
		mi.visibility_range_end = 420.0
		b.add_child(mi)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(hw - 0.02, float(d["h"]) - hw * 0.35, 0.07)
		cs.shape = bx
		cs.position = Vector3(-sx * hw * 0.5, bx.size.y * 0.5 + 0.02, 0.04)
		b.add_child(cs)
		add_child(b)
		(d["leaf"] as Array).append([b, sx, (b.transform as Transform3D).basis])


## Một cánh cửa gỗ ván đứng đầu cong, đai sắt, vòng tay nắm cả hai mặt. Bản lề ở gốc, cánh vươn về phía -sx.
static func _leaf_mesh(hw: float, h: float, sx: float) -> ArrayMesh:
	var b := GeoKit.Batch.new()
	var sp := h - hw
	var n := 4
	var pw := hw / n
	for i in n:
		var g := TownProps.Geo.new()
		var x0 := pw * i + 0.004
		var x1 := pw * (i + 1) - 0.004
		var seg := 3
		var top := func(x: float) -> float: return sp + sqrt(maxf(0.0, hw * hw - (hw - x) * (hw - x)))
		for z: float in [0.012, 0.068]:
			var nz := Vector3(0, 0, -1) if z < 0.04 else Vector3(0, 0, 1)
			for k in seg:
				var a := lerpf(x0, x1, float(k) / seg)
				var c := lerpf(x0, x1, float(k + 1) / seg)
				EuroProps.fq(g, Vector3(-sx * a, 0.015, z), Vector3(-sx * c, 0.015, z), Vector3(-sx * c, top.call(c), z), Vector3(-sx * a, top.call(a), z), nz)
		for k in seg:
			var a := lerpf(x0, x1, float(k) / seg)
			var c := lerpf(x0, x1, float(k + 1) / seg)
			EuroProps.fq(g, Vector3(-sx * a, top.call(a), 0.012), Vector3(-sx * c, top.call(c), 0.012), Vector3(-sx * c, top.call(c), 0.068), Vector3(-sx * a, top.call(a), 0.068), Vector3.UP)
		for e: Array in [[x0, sx], [x1, -sx]]:
			var x: float = e[0]
			EuroProps.fq(g, Vector3(-sx * x, 0.015, 0.012), Vector3(-sx * x, 0.015, 0.068), Vector3(-sx * x, top.call(x), 0.068), Vector3(-sx * x, top.call(x), 0.012), Vector3(e[1], 0, 0))
		TownProps.put(b, EuroProps.mat("wood_dark"), g.arr(), Transform3D.IDENTITY)
	for z: float in [0.006, 0.074]:
		for y: float in [0.38, h * 0.5, sp - 0.06]:
			b.box(EuroProps.mat("iron"), Vector3(hw * 0.86, 0.055, 0.012), Transform3D(Basis(), Vector3(-sx * hw * 0.44, y, z)), 0.0)
		var c := Vector3(-sx * (hw - 0.11), 1.05, z + signf(z - 0.04) * 0.012)
		b.cyl(EuroProps.mat("iron"), c + Vector3(0, 0.05, 0), c + Vector3(0, 0.05, signf(z - 0.04) * 0.016), 0.02, 0.02, 7)
		var prev := c + Vector3(0.05, 0, 0)
		for i in 10:
			var a := TAU * (i + 1) / 10.0
			var q := c + Vector3(cos(a) * 0.05, sin(a) * 0.05, 0)
			b.beam(EuroProps.mat("iron"), prev, q, 0.011, 0.011, 0.0)
			prev = q
	return b.commit()


func door_open(e: Dictionary, i := 0) -> bool:
	return float((e["doors"] as Array)[i]["a"]) > 0.45


func set_door(e: Dictionary, on: bool, i := 0) -> void:
	var d: Dictionary = (e["doors"] as Array)[i]
	var w := 1.0 if on else 0.0
	if float(d["want"]) == w:
		return
	d["want"] = w
	d["idle"] = 0.0
	Sfx.play("creak", (e["xf"] as Transform3D) * Vector3(float(d["x"]), 1.2, float(d["z"])), -5.0, 0.85)


func _physics_process(delta: float) -> void:
	var focus: Vector3 = world.call("focus_position")
	for e: Dictionary in places:
		var d2 := focus.distance_squared_to(e["c"])
		for d: Dictionary in e["doors"]:
			if float(d["want"]) == 0.0 and float(d["a"]) == 0.0:
				if d2 < 70.0 * 70.0:
					_chased(e, d, delta)
				continue
			if d2 > 200.0 * 200.0:
				d["want"] = 0.0
				d["a"] = 0.0
				_set_leaf(d)
				continue
			_swing(e, d, delta)
	_hold_hide(delta)


## Lính đang đuổi tới cửa đóng thì đẩy cửa vào.
func _chased(e: Dictionary, d: Dictionary, delta: float) -> void:
	d["chk"] = float(d.get("chk", 0.0)) - delta
	if float(d["chk"]) > 0.0:
		return
	d["chk"] = 0.2
	var at: Vector3 = (e["xf"] as Transform3D) * Vector3(float(d["x"]), 0.0, float(d["z"]))
	for f_v: Variant in world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter:
			var f := f_v as Fighter
			if f.alive and f.ship == null and f.state in ["combat", "search"] and f.global_position.distance_to(at) < 1.9:
				set_door(e, true)
				return


## Vòng tay nắm gần chỗ đứng l (cục bộ nhà) nhất, cho HandDeed "cua" (cửa mở vào trong; xem Ship.door_grip).
func _grip(e: Dictionary, d: Dictionary, l: Vector3, on: bool) -> Dictionary:
	var side := 1.0 if l.z > float(d["zi"]) else -1.0
	var at := Vector3.INF
	for lf: Array in d["leaf"]:
		var ring := (lf[0] as Node3D).global_transform * Vector3(-float(lf[1]) * (float(d["w"]) * 0.5 - 0.122), 1.05, 0.04 + side * 0.05)
		var from: Vector3 = (e["xf"] as Transform3D) * l
		if at == Vector3.INF or ring.distance_squared_to(from) < at.distance_squared_to(from):
			at = ring
	if at == Vector3.INF:
		return {}
	if on:
		return {"pt": at, "stay": true, "pull": true}
	var out := {"pt": at, "normal": (e["xf"] as Transform3D).basis.z * side}
	if side < 0.0:
		out["pull"] = true
	return out


func _set_leaf(d: Dictionary) -> void:
	var k := smoothstep(0.0, 1.0, float(d["a"]))
	for l: Array in d["leaf"]:
		(l[0] as Node3D).transform.basis = (l[2] as Basis) * Basis(Vector3.UP, -float(l[1]) * OPEN_A * k)


func _swing(e: Dictionary, d: Dictionary, delta: float) -> void:
	var want := float(d["want"])
	var a := float(d["a"])
	var folk := _around(e, d)
	if a != want:
		var na := move_toward(a, want, delta / 1.15)
		if _clear_swing(e, d, na, folk, delta):
			d["a"] = na
			_set_leaf(d)
		return
	if want <= 0.0:
		return
	# Tự khép khi không còn ai quanh cửa một lúc.
	d["idle"] = float(d["idle"]) + delta if folk.is_empty() else 0.0
	if float(d["idle"]) > 6.0:
		set_door(e, false)


## Người đứng gần cửa: [[node, vị trí cục bộ, bán kính]].
func _around(e: Dictionary, d: Dictionary) -> Array:
	var out: Array = []
	var inv: Transform3D = e["inv"]
	var at := Vector3(float(d["x"]), 0.0, float(d["zi"]))
	var ch: Node3D = world.get("character")
	if ch != null and bool(ch.get("active")) and hiding.is_empty():
		var l := inv * ch.global_position
		if Vector2(l.x - at.x, l.z - at.z).length() < 2.9 and absf(l.y) < 2.5:
			out.append([ch, l, 0.40])
	for f_v: Variant in world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter and (f_v as Fighter).ship == null:
			var l := inv * (f_v as Node3D).global_position
			if Vector2(l.x - at.x, l.z - at.z).length() < 2.6 and absf(l.y) < 2.5:
				out.append([f_v, l, 0.32])
	if live.has(str(e["id"])):
		for c_v: Variant in (live[e["id"]]["crowd"] as HallCrowd).people:
			var l := inv * (c_v as Node3D).global_position
			if Vector2(l.x - at.x, l.z - at.z).length() < 1.5:
				out.append([c_v, l, 0.30])
	return out


## Cánh cửa quay tới góc mới có đụng ai không. Đụng người chơi thì đẩy nhẹ người chơi ra, cửa đợi.
func _clear_swing(e: Dictionary, d: Dictionary, na: float, folk: Array, delta: float) -> bool:
	var hw := float(d["w"]) * 0.5
	var k := smoothstep(0.0, 1.0, na)
	var ok := true
	for l: Array in d["leaf"]:
		var sx: float = l[1]
		var h := Vector2(float(d["x"]) + sx * hw, float(d["zi"]))
		var dir3 := Basis(Vector3.UP, -sx * OPEN_A * k) * Vector3(-sx, 0, 0)
		var dir := Vector2(dir3.x, dir3.z)
		for q: Array in folk:
			var p := Vector2((q[1] as Vector3).x, (q[1] as Vector3).z)
			var near := h + dir * clampf((p - h).dot(dir), 0.0, hw)
			var r := float(q[2]) + 0.05
			if p.distance_to(near) >= r:
				continue
			ok = false
			if q[0] is PlayerCharacter:
				var out := (p - near).normalized() if p.distance_to(near) > 0.01 else Vector2(0, -1)
				(q[0] as PlayerCharacter).move_and_collide((e["xf"] as Transform3D).basis * Vector3(out.x, 0, out.y) * delta * 1.6)
	return ok


# ---------- Dựng dần ----------

func _process(delta: float) -> void:
	_t += delta
	var focus: Vector3 = world.call("focus_position")
	inside = _find_inside()
	for id: String in _jobs.keys():
		_step_job(id)
		break
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.4
		for e: Dictionary in places:
			var id := str(e["id"])
			var d := focus.distance_to(e["c"])
			if d < LOAD_R and not live.has(id) and not _jobs.has(id):
				_jobs[id] = {"e": e, "i": 0, "ms": 0.0, "peak": 0.0}
			elif d > FREE_R:
				if live.has(id):
					_free(id)
				elif _jobs.has(id):
					_drop_job(id)
		_daylight()
	for id: String in live:
		_animate(live[id], delta)


## Dựng xong ngay (kịch bản thử, đi nhanh tới nơi).
func build_now(e: Dictionary) -> void:
	var id := str(e["id"])
	if live.has(id):
		return
	if not _jobs.has(id):
		_jobs[id] = {"e": e, "i": 0, "ms": 0.0, "peak": 0.0}
	while _jobs.has(id):
		_step_job(id)


func _step_job(id: String) -> void:
	var J: Dictionary = _jobs[id]
	var t0 := Time.get_ticks_usec()
	var done := _piece(J)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	J["ms"] = float(J["ms"]) + ms
	if ms > float(J["peak"]):
		J["peak"] = ms
		J["at"] = J["i"]
	J["i"] = int(J["i"]) + 1
	if done:
		stats[id] = {"ms": snappedf(J["ms"], 0.1), "peak": snappedf(J["peak"], 0.1), "at": J.get("at", 0), "frames": J["i"]}
		_jobs.erase(id)


func _piece(J: Dictionary) -> bool:
	var e: Dictionary = J["e"]
	if not J.has("L"):
		var root := Node3D.new()
		root.name = "Hall_" + str(e["id"]).replace("/", "_")
		root.transform = e["xf"]
		add_child(root)
		var r := HallKit.R.new()
		r.root = root
		r.room = e["room"]
		r.h = e["h"]
		r.areas = [e["room"]]
		r.rng.seed = hash(str(e["id"])) + int(Game.day_count)
		r.body = StaticBody3D.new()
		r.body.collision_layer = 1
		r.body.collision_mask = 0
		root.add_child(r.body)
		J["L"] = {"e": e, "root": root, "kit": r, "crowd": null, "lamps": [], "probes": []}
		J["steps"] = HallKit.steps(e)
		return false
	var L: Dictionary = J["L"]
	var r: HallKit.R = L["kit"]
	var root: Node3D = L["root"]
	if not (J["steps"] as Array).is_empty():
		((J["steps"] as Array).pop_front() as Callable).call(r, e)
		return false
	if not J.has("mesh"):
		# Phần nặng (tiếp tuyến, gộp đỉnh) tính ở luồng phụ, GeoKit.pump() gắn mesh sau vài khung.
		J["mesh"] = true
		GeoKit.defer_begin()
		_flush(r.b, root, "Furniture", 80.0, true)
		_flush(r.s, root, "Small", 32.0, false)
		_flush(r.fire, root, "Flames", 60.0, false)
		GeoKit.defer_stop()
		return false
	if not J.has("grid"):
		J["grid"] = _grid(e, r)
		return false
	if r.movers.any(func(m: Dictionary) -> bool: return m["k"] == "map") and not _draw_map():
		return false
	if not J.has("fx"):
		J["fx"] = true
		_lights(L)
		_movers(L)
		return false
	if L["crowd"] == null:
		var cr := HallCrowd.new()
		cr.name = "HallCrowd_" + str(e["id"]).replace("/", "_")
		add_child(cr)
		L["crowd"] = cr
		cr.begin(world, self, e, r, J["grid"], _roster(e))
		return false
	var cr: HallCrowd = L["crowd"]
	if not cr.spawn_next():
		return false
	(world.get("crowds") as Array).append(cr)
	live[str(e["id"])] = L
	_fill_boards(L)
	_day = -1
	_daylight()
	return true


## flush() để lề ẩn hiện 30 m (cho nhà cửa ngoài trời): đồ trong nhà chỉ hiện khi đứng gần nên lề phải hẹp.
static func _flush(b: GeoKit.Batch, root: Node3D, nm: String, far: float, shadows: bool) -> void:
	var mi := b.flush(root, nm, far, shadows)
	if mi != null:
		mi.visibility_range_end_margin = 3.0


func _drop_job(id: String) -> void:
	var J: Dictionary = _jobs[id]
	_jobs.erase(id)
	if J.has("L"):
		if J["L"]["crowd"] != null:
			(J["L"]["crowd"] as Node).queue_free()
		(J["L"]["root"] as Node).queue_free()


func _free(id: String) -> void:
	var L: Dictionary = live[id]
	live.erase(id)
	var cr: HallCrowd = L["crowd"]
	(world.get("crowds") as Array).erase(cr)
	cr._clear_corpses()
	for c_v: Variant in cr.people:
		Civilians.lying.erase(c_v)
	cr.queue_free()
	(L["root"] as Node).queue_free()


## Lưới đường đi trong phòng: ô 0,2 m, trừ tường và đồ đạc nới thêm nửa thân người.
func _grid(e: Dictionary, r: HallKit.R) -> AStarGrid2D:
	var g := AStarGrid2D.new()
	var all: Rect2 = r.areas[0]
	for a: Rect2 in r.areas:
		all = all.merge(a)
	g.cell_size = Vector2(0.2, 0.2)
	g.region = Rect2i(0, 0, int(ceil(all.size.x / 0.2)), int(ceil(all.size.y / 0.2)))
	g.offset = all.position + Vector2(0.1, 0.1)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	g.fill_solid_region(g.region, true)
	for a: Rect2 in r.areas:
		var q := a.grow(-HallCrowd.BODY_R)
		if a != r.areas[0]:
			q = Rect2(q.position, q.size + Vector2(0, HallCrowd.BODY_R * 2.0))      # hậu cung thông với gian chính
		_mark(g, q.get_center(), q.size * 0.5, 0.0, 0.0, false)
	var rects := r.rects.duplicate()
	for d: Dictionary in e["doors"]:
		rects.append([Vector2(float(d["x"]), float(d["zi"]) - 0.5), Vector2(float(d["w"]) * 0.5 + 0.45, 0.55), 0.0])
	for q: Array in rects:
		_mark(g, q[0], q[1], float(q[2]), HallCrowd.BODY_R - 0.02, true)
	return g


static func _mark(g: AStarGrid2D, c: Vector2, half: Vector2, yaw: float, pad: float, solid: bool) -> void:
	var rad := half.length() + pad
	var lo := Vector2i(((c - Vector2(rad, rad) - g.offset) / g.cell_size).floor())
	var hi := Vector2i(((c + Vector2(rad, rad) - g.offset) / g.cell_size).ceil())
	var ca := cos(yaw)
	var sa := sin(yaw)
	for x in range(maxi(lo.x, 0), mini(hi.x + 1, g.region.size.x)):
		for y in range(maxi(lo.y, 0), mini(hi.y + 1, g.region.size.y)):
			var d := g.get_point_position(Vector2i(x, y)) - c
			var l := Vector2(d.x * ca - d.y * sa, d.x * sa + d.y * ca).abs() - half
			if maxf(l.x, l.y) <= 0.0 or Vector2(maxf(l.x, 0.0), maxf(l.y, 0.0)).length() < pad:
				g.set_point_solid(Vector2i(x, y), solid)


# ---------- Đèn, ánh sáng nền ----------

func _lights(L: Dictionary) -> void:
	var r: HallKit.R = L["kit"]
	var e: Dictionary = L["e"]
	var root: Node3D = L["root"]
	var shadow := true
	for q: Dictionary in r.lights:
		var lt := OmniLight3D.new()
		lt.light_color = Color(1.0, 0.62, 0.30) if q["k"] == "lua" else Color(1.0, 0.76, 0.48)
		lt.omni_range = q["r"]
		lt.omni_attenuation = 1.25
		lt.light_energy = q["e"]
		lt.light_specular = 0.35
		lt.distance_fade_enabled = true
		lt.distance_fade_begin = 28.0
		lt.distance_fade_length = 12.0
		if q["k"] == "chum" and shadow:
			shadow = false
			lt.shadow_enabled = true
			lt.distance_fade_shadow = 14.0
			lt.shadow_bias = 0.06
		lt.position = q["p"]
		root.add_child(lt)
		(L["lamps"] as Array).append([lt, q["e"], q["k"], (L["lamps"] as Array).size() * 1.7])
		if q["k"] == "lua":
			var f := (q["p"] as Vector3)
			f = f.move_toward(Vector3(r.room.position.x if f.x < 0.0 else r.room.end.x, f.y, f.z), 0.50)
			(world.get("north") as NorthTribe)._flame(root, Vector3(f.x, 0.20, f.z), 0.55, 40.0)
	# Ánh trời ngoài trời không lọt đều vào nhà: ánh sáng nền trong phòng do đầu dò quyết định.
	var rm: Rect2 = e["room"]
	var boxes: Array = [[Vector3(rm.get_center().x, float(e["h"]) * 0.5 + 0.1, rm.get_center().y), Vector3(rm.size.x + 0.24, float(e["h"]) + 0.5, rm.size.y + 0.24)]]
	var ap := float(e.get("apse", 0.0))
	if ap > 0.0:
		var far := HallShell.T + ap + 0.12
		boxes.append([Vector3(0, float(e["h"]) * 0.5, rm.position.y - far * 0.5 + 0.05), Vector3(ap * 2.0 + 0.24, float(e["h"]) + 0.4, far + 0.1)])
	for bx: Array in boxes:
		var pr := ReflectionProbe.new()
		pr.position = bx[0]
		pr.size = bx[1]
		pr.interior = true
		pr.box_projection = true
		pr.enable_shadows = false
		pr.update_mode = ReflectionProbe.UPDATE_ONCE
		pr.max_distance = 24.0
		pr.intensity = 0.55
		if "blend_distance" in pr:
			pr.set("blend_distance", 0.05)
		pr.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		root.add_child(pr)
		(L["probes"] as Array).append(pr)


func _daylight() -> void:
	var h := float(world.get("daynight").get("hour"))
	var day := smoothstep(5.2, 7.5, h) * (1.0 - smoothstep(17.3, 19.4, h))
	HallShell.stained().set_shader_parameter("day", day)
	for id: String in live:
		var L: Dictionary = live[id]
		var church := str(L["e"]["kind"]) == "church"
		for pr: ReflectionProbe in L["probes"]:
			pr.ambient_color = Color(0.30, 0.22, 0.17).lerp(Color(0.62, 0.62, 0.62) if not church else Color(0.56, 0.54, 0.60), day)
			pr.ambient_color_energy = lerpf(0.34, 0.95, day)
		L["dark"] = 1.0 - day
	if int(Game.day_count) != _day:
		_day = int(Game.day_count)
		for id: String in live:
			_fill_boards(live[id])


func _animate(L: Dictionary, _delta: float) -> void:
	var ch_near := (world.call("focus_position") as Vector3).distance_to(L["e"]["c"]) < 34.0
	if not ch_near:
		return
	var dark := float(L.get("dark", 0.0))
	for q: Array in L["lamps"]:
		var ph := float(q[3])
		var fl := 1.0 + 0.07 * sin(_t * 7.3 + ph) + 0.05 * sin(_t * 12.7 + ph * 2.1)
		if q[2] == "lua":
			fl = 1.0 + 0.14 * sin(_t * 8.1 + ph) + 0.10 * sin(_t * 13.9 + ph * 1.7)
		(q[0] as OmniLight3D).light_energy = float(q[1]) * fl * lerpf(0.75, 1.15, dark)
	var hour := float(world.get("daynight").get("hour"))
	for m: Dictionary in L.get("moving", []):
		match str(m["k"]):
			"clock":
				(m["pend"] as Node3D).rotation.z = 0.10 * sin(_t * PI)
				(m["hh"] as Node3D).rotation.z = -TAU * fposmod(hour, 12.0) / 12.0
				(m["mm"] as Node3D).rotation.z = -TAU * fposmod(hour, 1.0)
			"scale":
				var a := 0.10 * sin(_t * 0.9) * (0.4 + 0.6 * absf(sin(_t * 0.13)))
				(m["beam"] as Node3D).rotation.z = a
				for i in 2:
					var sx := -1.0 if i == 0 else 1.0
					(m["pans"][i] as Node3D).position = Vector3(sx * 0.24 * cos(a), sx * 0.24 * sin(a), 0)


func _movers(L: Dictionary) -> void:
	var r: HallKit.R = L["kit"]
	var root: Node3D = L["root"]
	var out: Array = []
	for m: Dictionary in r.movers:
		match str(m["k"]):
			"clock":
				var g := Node3D.new()
				g.transform = m["xf"]
				root.add_child(g)
				var hands: Array = []
				for q: Array in [[0.085, 0.014], [0.135, 0.009]]:
					var piv := Node3D.new()
					g.add_child(piv)
					_bit(piv, Vector3(q[1], q[0], 0.003), Vector3(0, float(q[0]) * 0.42, 0.002 * (hands.size() + 1)), HallKit.mt("ink"))
					hands.append(piv)
				var p := Node3D.new()
				p.transform = m["pend"]
				root.add_child(p)
				_bit(p, Vector3(0.012, 0.74, 0.006), Vector3(0, -0.37, 0), HallKit.mt("bronze"))
				var bob := MeshInstance3D.new()
				var cy := CylinderMesh.new()
				cy.top_radius = 0.062
				cy.bottom_radius = 0.062
				cy.height = 0.016
				cy.radial_segments = 16
				bob.mesh = cy
				bob.material_override = HallKit.mt("gold")
				bob.rotation.x = PI * 0.5
				bob.position = Vector3(0, -0.76, 0)
				p.add_child(bob)
				out.append({"k": "clock", "pend": p, "hh": hands[0], "mm": hands[1]})
			"scale":
				var g := Node3D.new()
				g.transform = m["xf"]
				root.add_child(g)
				var beam := Node3D.new()
				g.add_child(beam)
				_bit(beam, Vector3(0.50, 0.018, 0.012), Vector3.ZERO, HallKit.mt("bronze"))
				var pans: Array = []
				for i in 2:
					var pn := MeshInstance3D.new()
					pn.mesh = _pan_mesh()
					g.add_child(pn)
					pans.append(pn)
				out.append({"k": "scale", "beam": beam, "pans": pans})
			"map":
				var mi := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = m["s"]
				mi.mesh = qm
				mi.material_override = _map
				mi.transform = m["xf"]
				mi.position += (mi.transform.basis.z) * 0.03
				root.add_child(mi)
				for q: Array in [[Vector3(qm.size.x + 0.12, 0.06, 0.04), Vector3(0, qm.size.y * 0.5 + 0.02, 0)], [Vector3(qm.size.x + 0.12, 0.06, 0.04), Vector3(0, -qm.size.y * 0.5 - 0.02, 0)],
						[Vector3(0.06, qm.size.y + 0.1, 0.04), Vector3(qm.size.x * 0.5 + 0.03, 0, 0)], [Vector3(0.06, qm.size.y + 0.1, 0.04), Vector3(-qm.size.x * 0.5 - 0.03, 0, 0)]]:
					_bit(mi, q[0], q[1], HallKit.mt("wood_dark"))
	L["moving"] = out
	# Thùng trên hai chồng cho phu khuân.
	var tops := {}
	for st: Dictionary in r.stations:
		if str(st["kind"]) == "khuan":
			var mi := MeshInstance3D.new()
			mi.mesh = HallKit.tool_mesh("thung")
			mi.position = st["top"]
			root.add_child(mi)
			mi.visible = int(st["end"]) == 0
			tops[int(st["end"])] = mi
	L["tops"] = tops
	(L["e"] as Dictionary)["crate"] = 0


static func _bit(parent: Node3D, size: Vector3, at: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = size
	mi.mesh = bx
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static var _pan: ArrayMesh


static func _pan_mesh() -> ArrayMesh:
	if _pan == null:
		var b := GeoKit.Batch.new()
		TownProps.put(b, HallKit.mt("bronze"), TownProps.lathe("af3_pan", [Vector2(0.0, -0.34), Vector2(0.06, -0.335), Vector2(0.10, -0.31), Vector2(0.104, -0.31), Vector2(0.06, -0.342), Vector2(0.0, -0.348)], 14), Transform3D.IDENTITY)
		for i in 3:
			var a := TAU * i / 3.0
			b.cyl(HallKit.mt("bronze"), Vector3(cos(a) * 0.10, -0.31, sin(a) * 0.10), Vector3.ZERO, 0.002, 0.002, 4)
		_pan = b.commit()
	return _pan


static var _map: StandardMaterial3D
static var _map_img: Image
static var _map_y := 0
const MAP_W := 384
const MAP_H := 248


## Bản đồ biển treo tường: vẽ từ chính vị trí các đảo và bờ lục địa trong game. Mỗi khung vài hàng điểm ảnh; trả true khi xong.
func _draw_map() -> bool:
	if _map != null:
		return true
	var ink := Color(0.26, 0.17, 0.10)
	var land := Color(0.60, 0.47, 0.30)
	var sc := Game.WORLD_RADIUS * 2.1 / MAP_W
	var ml: Mainland = world.get("mainland")
	if _map_img == null:
		_map_img = Image.create(MAP_W, MAP_H, false, Image.FORMAT_RGB8)
		_map_img.fill(Color(0.80, 0.71, 0.52))
		_map_y = 0
	if _map_y < MAP_H:
		for y in range(_map_y, mini(_map_y + 10, MAP_H)):
			for x in MAP_W:
				var gx := Game.WORLD_CENTER.x + (x - MAP_W * 0.5) * sc
				var gz := Game.WORLD_CENTER.z + (y - MAP_H * 0.5) * sc
				var sd := ml.sdist(gx, gz) if ml != null else -1.0
				if sd > 0.0:
					_map_img.set_pixel(x, y, land if sd > sc * 1.5 else ink)
				elif (x % 48 == 0 or y % 48 == 0) and (x + y) % 3 == 0:
					_map_img.set_pixel(x, y, Color(0.66, 0.56, 0.40))
		_map_y += 10
		return false
	for isl: Island in world.get("islands"):
		var c := Vector2((isl.position.x - Game.WORLD_CENTER.x) / sc + MAP_W * 0.5, (isl.position.z - Game.WORLD_CENTER.z) / sc + MAP_H * 0.5)
		if ml != null and ml.sdist(isl.position.x, isl.position.z) > -200.0:
			for k in 9:
				_map_img.set_pixelv((c + Vector2(k % 3 - 1, int(k / 3.0) - 1)).clamp(Vector2.ZERO, Vector2(MAP_W - 1, MAP_H - 1)), Color(0.62, 0.10, 0.07))
			continue
		var r := maxf(2.0, isl.radius / sc)
		for y in range(maxi(0, int(c.y - r - 1)), mini(MAP_H, int(c.y + r + 2))):
			for x in range(maxi(0, int(c.x - r - 1)), mini(MAP_W, int(c.x + r + 2))):
				var d := Vector2(x, y).distance_to(c) + 0.8 * sin(atan2(y - c.y, x - c.x) * 5.0 + isl.position.x)
				if d < r:
					_map_img.set_pixel(x, y, land if d < r - 1.0 else ink)
	_map_img.generate_mipmaps()
	_map = StandardMaterial3D.new()
	_map.albedo_texture = ImageTexture.create_from_image(_map_img)
	_map.roughness = 0.95
	_map_img = null
	return true


func move_crate(e: Dictionary, end: int, put: bool) -> void:
	e["crate"] = end if put else -1
	var L: Dictionary = live.get(str(e["id"]), {})
	if L.is_empty():
		return
	var tops: Dictionary = L["tops"]
	if tops.has(end):
		(tops[end] as Node3D).visible = put


# ---------- Người trong nhà ----------

func _roster(e: Dictionary) -> Array:
	var h := float(world.get("daynight").get("hour"))
	var night := h < 6.0 or h > 20.5
	var out: Array = []
	match str(e["kind"]):
		"town_hall":
			out.append({"job": "thu_ky", "fit": COAT, "ess": true, "title": "Thẩm phán Kim Sa", "seed": 11, "fem": 0, "lines": [
				"Toà thị chính mở cho mọi người, kể cả kẻ đang bị truy nã. Nộp phạt xong thì ngươi là dân lương thiện.",
				"Cần nộp phạt hay muốn nhận lệnh truy bắt?"]})
			out.append({"job": "thu_lai", "fit": CLERK, "seed": 23})
			if not night:
				out.append({"job": "thu_lai", "fit": CLERK, "seed": 31, "fem": 1})
				out.append({"job": "quet", "fit": FOLK, "seed": 42})
				for i in 3:
					out.append({"job": "dan", "fit": [FOLK, TRADER, "villager"][i] if i < 2 else FOLK, "seed": 50 + i, "fem": i % 2})
		"guild":
			var big := (e["room"] as Rect2).size.x > 9.0
			out.append({"job": "chu_hoi", "fit": TRADER, "ess": true, "title": "Hội trưởng nhà hội" if big else "Trưởng phường gốm", "seed": 12 if big else 17, "fem": 0 if big else 1, "lines": [
				"Hàng vào hàng ra đều ghi ở đây. Bảng đá trên tường là giá hôm nay.",
				"Ngươi có tàu, ta có mối. Xem qua đi."]})
			if not night:
				out.append({"job": "can", "fit": CLERK, "seed": 27})
				out.append({"job": "khach", "fit": TRADER, "seed": 33, "fem": 0})
				if big:
					out.append({"job": "phu", "jobs": ["phu", "khach"], "fit": PORTER, "seed": 44, "fem": 0})
					out.append({"job": "khach", "fit": COAT, "seed": 36, "fem": 1})
					out.append({"job": "khach", "fit": TRADER, "seed": 39, "fem": 0})
		"church":
			var big := (e["room"] as Rect2).size.y > 12.0
			out.append({"job": "linh_muc", "fit": ROBE, "ess": true, "title": "Cha xứ Vọng Hải" if big else "Thầy giữ nến Đồi Nho", "seed": 14 if big else 19, "fem": 0, "lines": [
				"Cửa nhà thờ không khoá. Ai mỏi chân thì ngồi, ai nặng lòng thì thắp một ngọn nến.",
				"Anh em trên tàu của con có khoẻ không? Của quyên góp ở đây nuôi vợ goá con côi của người đi biển."]})
			for i in ((5 if big else 2) if not night else 1):
				out.append({"job": "tin_do", "fit": FOLK if i % 2 == 0 else TRADER, "seed": 60 + i * 7, "fem": (i + 1) % 2})
			if big and not night:
				out.append({"job": "quet", "fit": FOLK, "seed": 71})
	return out


# ---------- Trong nhà / ngoài trời ----------

func in_room(e: Dictionary, p: Vector3) -> bool:
	var l: Vector3 = (e["inv"] as Transform3D) * p
	if l.y < -0.6 or l.y > float(e["h"]) + 0.3:
		return false
	return (e["room"] as Rect2).has_point(Vector2(l.x, l.z)) or (e["apse_rect"] as Rect2).has_point(Vector2(l.x, l.z))


func _find_inside() -> Dictionary:
	var ch: Node3D = world.get("character")
	if ch == null or not bool(ch.get("active")) or ch.get("ship") != null:
		return {}
	return room_at(ch.global_position)


func room_at(p: Vector3) -> Dictionary:
	for e: Dictionary in places:
		if p.distance_squared_to(e["c"]) < float(e["rad"]) * float(e["rad"]) and in_room(e, p):
			return e
	return {}


## Mặt nền đá, bậc thềm và bục trong nhà (world.land_height): người máy đi lên bậc, vào nhà đúng độ cao.
func floor_at(p: Vector3, best: float) -> float:
	for e: Dictionary in places:
		var c: Vector3 = e["c"]
		var dx := p.x - c.x
		var dz := p.z - c.z
		if dx * dx + dz * dz > float(e["rad"]) * float(e["rad"]):
			continue
		var l: Vector3 = (e["inv"] as Transform3D) * p
		var pl: Rect2 = e["plat"]
		var top := (e["xf"] as Transform3D).origin.y
		if pl.has_point(Vector2(l.x, l.z)) or (e["apse_rect"] as Rect2).has_point(Vector2(l.x, l.z)):
			var L: Dictionary = live.get(str(e["id"]), {})
			return maxf(best, top + ((L["kit"] as HallKit.R).level(l.x, l.z) if not L.is_empty() else 0.0))
		var ph := float(e["ph"])
		var run: float = 0.38 * ceilf(ph / 0.17)
		if l.z > pl.end.y and l.z < pl.end.y + run and absf(l.x) < float(e["sw"]) * 0.5:
			return maxf(best, top - ph * (l.z - pl.end.y) / run)
	return homes.floor_at(p, best)


## Tường nhà che tầm nhìn: một người trong, một người ngoài thì chỉ thấy nhau qua cửa đang mở.
func sight_clear(a: Vector3, b: Vector3) -> bool:
	for e: Dictionary in places:
		var c: Vector3 = e["c"]
		var rr := float(e["rad"]) * float(e["rad"])
		if a.distance_squared_to(c) > rr and b.distance_squared_to(c) > rr:
			continue
		var ia := in_room(e, a)
		if ia == in_room(e, b):
			continue
		if not _through_door(e, a, b):
			return false
	return homes.sight_clear(a, b)


func _through_door(e: Dictionary, a: Vector3, b: Vector3) -> bool:
	var la: Vector3 = (e["inv"] as Transform3D) * a
	var lb: Vector3 = (e["inv"] as Transform3D) * b
	for d: Dictionary in e["doors"]:
		if float(d["a"]) < 0.4 or absf(lb.z - la.z) < 0.01:
			continue
		var t := (float(d["z"]) - la.z) / (lb.z - la.z)
		var q := la.lerp(lb, t)
		if t > 0.0 and t < 1.0 and absf(q.x - float(d["x"])) < float(d["w"]) * 0.5 and q.y < float(d["h"]):
			return true
	return false


## Đường của người máy khi mục tiêu ở bên kia tường: qua cửa. Trả điểm phải tới trước.
func via(from: Vector3, to: Vector3) -> Vector3:
	for e: Dictionary in places:
		var c: Vector3 = e["c"]
		var rr := pow(float(e["rad"]) + 14.0, 2.0)
		if from.distance_squared_to(c) > rr and to.distance_squared_to(c) > rr:
			continue
		var ia := in_room(e, from)
		if ia == in_room(e, to):
			continue
		var xf: Transform3D = e["xf"]
		var l: Vector3 = (e["inv"] as Transform3D) * from
		var d: Dictionary = (e["doors"] as Array)[0]
		var dx := float(d["x"])
		var out_z := (e["plat"] as Rect2).end.y + 1.6
		if ia:
			if absf(l.x - dx) > 0.35 and l.z < float(d["zi"]) - 0.9 or l.z < float(d["zi"]) - 2.0:
				return xf * Vector3(dx, 0, float(d["zi"]) - 1.2)
			return xf * Vector3(dx, 0, out_z)
		var zi := float(d["zi"]) - 0.2      # đang đứng giữa bề dày tường (trong khung cửa) cũng tính là ở ngoài, đi tiếp vào
		if l.z > zi and absf(l.x - dx) < 0.45:
			return xf * Vector3(dx, 0, float(d["zi"]) - 1.3)
		if l.z > zi and l.z < out_z - 0.4 and absf(l.x - dx) < 3.0:
			return xf * Vector3(dx, 0, l.z)
		return xf * Vector3(dx, 0, out_z)
	return homes.via(from, to)


## Đang đứng trong nhà (mưa không rơi, tiếng phố nhỏ đi).
func sheltered() -> bool:
	return not inside.is_empty() or not homes.here.is_empty()


# ---------- Vật cản cho người máy ----------

## Tường, cột của công trình (bỏ khối nền và bậc: người đi trên đó được), lấy từ danh sách vật cản của đảo.
func _walls(e: Dictionary) -> void:
	var isl: Island = e["isl"]
	var o: Vector3 = e["o"]
	var li := Transform3D(Basis(Vector3.UP, float(e["yaw"])), o).affine_inverse()
	var pl := (e["plat"] as Rect2).grow(2.6)
	var out: Array = []
	for ob: Array in isl.obstacles:
		var l := li * Vector3(float(ob[1]), o.y, float(ob[2]))
		if not pl.has_point(Vector2(l.x, l.z)):
			continue
		if int(ob[0]) == 1 and minf(float(ob[3]), float(ob[4])) > 0.42:
			continue
		out.append(ob)
	e["walls"] = out


## Đứng trên nền, bậc thềm hoặc trong nhà: đẩy theo tường và đồ đạc thật thay vì cả khối nhà (Landing.unblock).
func owns(p: Vector3) -> bool:
	for e: Dictionary in places:
		if p.distance_squared_to(e["c"]) < float(e["rad"]) * float(e["rad"]) and _on_plat(e, p):
			return true
	return homes.owns(p)


func _on_plat(e: Dictionary, p: Vector3) -> bool:
	var l: Vector3 = (e["inv"] as Transform3D) * p
	if absf(l.y) > 2.5:
		return false
	var pl: Rect2 = e["plat"]
	if pl.has_point(Vector2(l.x, l.z)) or (e["apse_rect"] as Rect2).has_point(Vector2(l.x, l.z)):
		return true
	return l.z >= pl.end.y and l.z < pl.end.y + 0.38 * ceil(float(e["ph"]) / 0.17) + 0.8 and absf(l.x) < float(e["sw"]) * 0.5 - 0.1


func push_out(at: Vector3) -> Vector3:
	for e: Dictionary in places:
		if at.distance_squared_to(e["c"]) > float(e["rad"]) * float(e["rad"]) or not _on_plat(e, at):
			continue
		var isl: Island = e["isl"]
		var p := Vector2(at.x - isl.position.x, at.z - isl.position.z)
		for ob: Array in e["walls"]:
			p += Island._ob_push(ob, p, Landing.BODY)
		var g := Vector3(p.x + isl.position.x, at.y, p.y + isl.position.z)
		var l: Vector3 = (e["inv"] as Transform3D) * g
		for d: Dictionary in e["doors"]:
			# Cánh cửa chưa mở hẳn thì lối vào còn bít.
			if float(d["a"]) < 0.7 and absf(l.x - float(d["x"])) < float(d["w"]) * 0.5:
				var dz := l.z - float(d["zi"]) - 0.05
				if absf(dz) < Landing.BODY + 0.05:
					l.z = float(d["zi"]) + 0.05 + signf(dz) * (Landing.BODY + 0.05)
		if live.has(str(e["id"])) and in_room(e, g):
			for q: Array in (live[str(e["id"])]["kit"] as HallKit.R).rects:
				var h: Vector2 = q[1]
				var c: Vector2 = q[0]
				var push := Island._ob_push([1, c.x, c.y, h.x, h.y, -float(q[2])], Vector2(l.x, l.z), Landing.BODY)
				l.x += push.x
				l.z += push.y
		return (e["xf"] as Transform3D) * l
	return homes.push_out(at)


# ---------- Phím F ----------

func foot_options(p: Vector3) -> Array:
	var out: Array = []
	if not hiding.is_empty():
		return [[-1.0, 99.0, {"type": "act", "text": tr("[F] Ra khỏi toà giải tội"), "call": leave_booth}]]
	out.append_array(homes.foot_options(p))
	for e: Dictionary in places:
		if p.distance_squared_to(e["c"]) > float(e["rad"]) * float(e["rad"]):
			continue
		var xf: Transform3D = e["xf"]
		var l: Vector3 = (e["inv"] as Transform3D) * p
		for i in (e["doors"] as Array).size():
			var d: Dictionary = e["doors"][i]
			var dist := Vector2(l.x - float(d["x"]), l.z - float(d["z"])).length()
			if dist < DOOR_R and absf(l.y) < 1.5:
				var on := float(d["want"]) > 0.5
				var label := tr("[F] Khép cửa") if on else (tr("[F] Mở cửa · %s") % tr(str(NAMES.get(str(e["id"]), "")))) if not in_room(e, p) else tr("[F] Mở cửa")
				var opt := {"type": "act", "text": label, "call": set_door.bind(e, not on, i), "do": "cua"}
				opt.merge(_grip(e, d, l, on))
				out.append([dist + (0.8 if on else 0.0), DOOR_R + 0.8, opt])
		if not live.has(str(e["id"])) or not in_room(e, p):
			continue
		var L: Dictionary = live[str(e["id"])]
		for c_v: Variant in (L["crowd"] as HallCrowd).people:
			var c := c_v as HallCrowd.Clerk
			if c.title == "" or not c.can_talk():
				continue
			var dist := p.distance_to(c.global_position)
			if dist < 2.9:
				out.append([dist - 0.6, 2.9, {"type": "act", "text": tr("[F] Nói chuyện với %s") % tr(c.title), "call": _talk.bind(e, c)}])
		var pts: Dictionary = (L["kit"] as HallKit.R).pts
		for k: String in pts:
			if not pts[k] is Vector3:
				continue
			var dist := p.distance_to(xf * (pts[k] as Vector3))
			if dist > 1.3:
				continue
			match k:
				"nen":
					out.append([dist, 1.3, {"type": "act", "text": tr("[F] Thắp một ngọn nến (%d vàng)") % CANDLE, "call": light_candle.bind(e), "do": "den"}])
				"hom":
					out.append([dist, 1.3, {"type": "act", "text": tr("[F] Bỏ tiền vào hòm quyên góp"), "call": open_gifts, "do": "tien"}])
				"toa":
					out.append([dist, 1.3, {"type": "act", "text": tr("[F] Nấp vào toà giải tội"), "call": enter_booth.bind(e)}])
				"bang":
					out.append([dist, 1.3, {"type": "act", "text": tr("[F] Đọc bảng lệnh truy bắt"), "call": open_warrants, "do": "doc"}])
				"bang_gia":
					out.append([dist, 1.3, {"type": "act", "text": tr("[F] Đọc bảng giá"), "call": price_news, "do": "doc"}])
	return out


func _talk(e: Dictionary, c: HallCrowd.Clerk) -> void:
	c.greet()
	var hud: HUD = world.get("hud")
	match str(e["kind"]):
		"town_hall":
			var lines := c.lines.duplicate()
			if Game.wanted_stars() >= 1:
				lines[0] = "Ta biết mặt ngươi. Trong toà này không ai rút gươm, nhưng tiền phạt thì phải nộp."
			hud.show_dialogue(c.title, lines, open_hall_desk)
		"guild":
			hud.show_dialogue(c.title, c.lines, open_guild.bind(e))
		_:
			hud.show_dialogue(c.title, c.lines, open_gifts)


# ---------- Toà thị chính ----------

## Tự tới nộp phạt: rẻ hơn hối lộ lính gác, nộp được từng sao.
func pay_fine(all: bool) -> bool:
	if Game.notoriety <= 0.01:
		return false
	var stars := int(ceil(Game.notoriety)) if all else 1
	var cost := stars * FINE
	if Game.gold < cost:
		Game.say(tr("Không đủ %s vàng nộp phạt.") % HUD.fmt(cost))
		return false
	Game.add_gold(-cost)
	Game.notoriety = 0.0 if all else maxf(0.0, Game.notoriety - 1.0)
	Sfx.play("coin")
	Game.say(tr("Đã nộp phạt %s vàng. Lệnh truy nã được xoá.") % HUD.fmt(cost) if Game.notoriety <= 0.01 else tr("Đã nộp phạt %s vàng. Truy nã giảm một sao.") % HUD.fmt(cost))
	Game.save_game()
	return true


func open_hall_desk() -> void:
	var rows: Array = []
	var stars := int(ceil(Game.notoriety))
	if stars > 0:
		if stars > 1:
			rows.append({"title": tr("Nộp phạt một sao"), "desc": tr("%s vàng. Truy nã giảm một sao.") % HUD.fmt(FINE), "ok": Game.gold >= FINE, "act": func() -> void:
				if pay_fine(false):
					open_hall_desk()})
		rows.append({"title": tr("Nộp phạt xoá lệnh truy nã"), "desc": tr("%s vàng cho %d sao. Rẻ hơn đút tiền cho lính gác cảng.") % [HUD.fmt(stars * FINE), stars], "ok": Game.gold >= stars * FINE, "act": func() -> void:
			if pay_fine(true):
				open_hall_desk()})
	else:
		rows.append({"title": tr("Không có lệnh truy nã nào mang tên bạn"), "desc": tr("Toà không thu gì của người lương thiện."), "ok": false, "act": func() -> void: pass})
	rows.append_array(_warrant_rows())
	(world.get("hud") as HUD).open_offers("TOÀ THỊ CHÍNH KIM SA", rows, tr("Chọn"))


## Hai lệnh truy bắt mỗi ngày, làm bằng chính hợp đồng của quán rượu (dùng chung giới hạn ba hợp đồng).
func warrants() -> Array:
	var q: Node = world.get("quests")
	if q == null:
		return []
	if not _done_today("lenh_ngay"):
		Game.town["lenh_ngay"] = int(Game.day_count)
		Game.town["lenh"] = [q.call("make_contract", "assassinate"), q.call("make_contract", "ship")]
	return Game.town.get("lenh", [])


func _warrant_rows() -> Array:
	var rows: Array = []
	var q: Node = world.get("quests")
	var clean := Game.wanted_stars() < 1
	for w: Dictionary in warrants():
		var ww := w
		rows.append({"title": tr("Lệnh truy bắt · %s") % str(q.call("title_of", w)), "desc": str(q.call("desc_of", w)) + " " + (tr("Thưởng: %s vàng.") % HUD.fmt(int(w["reward"])) if clean else tr("Toà không giao lệnh cho người đang bị truy nã.")), "ok": clean, "act": take_warrant.bind(ww)})
	return rows


func open_warrants() -> void:
	var rows := _warrant_rows()
	if rows.is_empty():
		Game.say(tr("Hôm nay không còn lệnh truy bắt nào."))
		return
	(world.get("hud") as HUD).open_offers("LỆNH TRUY BẮT", rows, tr("Nhận"))


func take_warrant(w: Dictionary) -> bool:
	if not _accept(w):
		return false
	(Game.town["lenh"] as Array).erase(w)
	Game.save_game()
	return true


func _accept(q: Dictionary) -> bool:
	(world.get("hud") as HUD).close_modal()
	var qs: Node = world.get("quests")
	qs.call("accept", q)
	return ((qs.get("data") as Dictionary)["active"] as Array).has(q)


# ---------- Nhà hội ----------

func open_guild(e: Dictionary) -> void:
	var rows: Array = [{"title": tr("Tin giá các cảng"), "desc": tr("Hội ghi giá mua bán ở mọi bến trong ngày. Nghe miễn phí."), "ok": true, "act": func() -> void:
		(world.get("hud") as HUD).close_modal()
		price_news()}]
	var q := trade_offer(e)
	var qs: Node = world.get("quests")
	if not q.is_empty():
		rows.append({"title": str(qs.call("title_of", q)), "desc": str(qs.call("desc_of", q)) + " " + tr("Thưởng: %s vàng.") % HUD.fmt(int(q["reward"])), "ok": true, "act": take_trade.bind(e)})
	else:
		rows.append({"title": tr("Hôm nay hết hàng cần chở"), "desc": tr("Mai quay lại, hội luôn có người cần gửi hàng."), "ok": false, "act": func() -> void: pass})
	(world.get("hud") as HUD).open_offers(str(NAMES[str(e["id"])]), rows, tr("Chọn"))


## Hợp đồng chở hàng của ngày (mỗi nhà hội một chuyến mỗi ngày). Rỗng nếu hôm nay đã nhận.
func trade_offer(e: Dictionary) -> Dictionary:
	var id := str(e["id"])
	if not Game.town.get("buon") is Dictionary:
		Game.town["buon"] = {}
	var all: Dictionary = Game.town["buon"]
	if not all.has(id) or int(all[id]["ngay"]) != int(Game.day_count):
		all[id] = {"ngay": int(Game.day_count), "q": make_trade(e)}
	return all[id]["q"]


func make_trade(e: Dictionary) -> Dictionary:
	var here: Island = e["isl"]
	var ports: Array = []
	for isl: Island in world.get("islands"):
		if isl.has_port and isl != here and Game.discovered.has(str(isl.def["id"])) and isl.position.distance_to(here.position) > 900.0:
			ports.append(isl)
	if ports.is_empty():
		for isl: Island in world.get("islands"):
			if isl.has_port and isl != here and isl.position.distance_to(here.position) > 900.0:
				ports.append(isl)
	if ports.is_empty():
		return {}
	var rg := RandomNumberGenerator.new()
	rg.seed = hash(str(e["id"]) + str(Game.day_count))
	var dest: Island = ports[rg.randi() % ports.size()]
	var res := str(["duong", "rum", "dau", "vai"][rg.randi() % 4])
	var n := mini(rg.randi_range(10, 18), maxi(8, int(Economy.capacity() * 0.35)))
	var qs: Node = world.get("quests")
	return {"id": str(qs.call("_next_id")), "kind": "trade", "story": false, "island": str(dest.def["id"]), "res": res, "n": n,
		"title": "Chở hàng: %d %s tới %s" % [n, Economy.RES[res]["name"], str(dest.def["port"])], "desc": "",  # no-tr
		"reward": int(round(n * int(Economy.RES[res]["base"]) * TRADE_K / 10.0)) * 10}


func take_trade(e: Dictionary) -> bool:
	var q := trade_offer(e)
	if q.is_empty() or not _accept(q):
		return false
	((Game.town["buon"] as Dictionary)[str(e["id"])] as Dictionary)["q"] = {}
	Game.save_game()
	return true


## Mỗi món lời nhất hôm nay: mua rẻ ở đâu, bán đắt ở đâu.
func price_best() -> Array:
	var out: Array = []
	var isls: Array = world.get("islands")
	for id: String in ["duong", "rum", "dau", "rang", "vai", "da"]:
		var lo := [1 << 30, null]
		var hi := [0, null]
		for i in isls.size():
			var isl := isls[i] as Island
			if not isl.has_port:
				continue
			var b := Economy.price(id, i, false)
			var s := Economy.price(id, i, true)
			if b < int(lo[0]):
				lo = [b, isl]
			if s > int(hi[0]):
				hi = [s, isl]
		if lo[1] != null:
			out.append({"id": id, "buy": lo[0], "at": lo[1], "sell": hi[0], "to": hi[1]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["sell"]) - int(a["buy"]) > int(b["sell"]) - int(b["buy"]))
	return out


func price_news() -> void:
	var lines: Array = []
	for r: Dictionary in price_best().slice(0, 3):
		lines.append(tr("%s: mua rẻ nhất ở %s (%d vàng), bán cao nhất ở %s (%d vàng).") % [Economy.res_name(r["id"]), tr(str((r["at"] as Island).def["port"])), r["buy"], tr(str((r["to"] as Island).def["port"])), r["sell"]])
	(world.get("hud") as HUD).show_dialogue("Tin giá hôm nay", lines)


func _fill_boards(L: Dictionary) -> void:
	for l: Label3D in (L["kit"] as HallKit.R).labels:
		var best := price_best()
		var t := tr("GIÁ HÔM NAY") + "\n"
		for i in mini(5, best.size()):
			var r: Dictionary = best[i]
			t += "%s   %d · %s\n" % [Economy.res_name(r["id"]), r["sell"], tr(str((r["to"] as Island).def["port"]))]
		l.text = t.strip_edges()
		var fo := l.font if l.font != null else ThemeDB.fallback_font
		var sz := fo.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size)
		var bs: Vector2 = l.get_meta("board", Vector2(1.3, 0.9))
		l.pixel_size = minf(0.0034, minf(bs.x / maxf(sz.x, 1.0), bs.y / maxf(sz.y, 1.0)))


# ---------- Nhà thờ ----------

func light_candle(e: Dictionary) -> bool:
	if Game.gold < CANDLE:
		Game.say(tr("Không đủ vàng mua nến."))
		return false
	Game.add_gold(-CANDLE)
	var ch: PlayerCharacter = world.get("character")
	var L: Dictionary = live[str(e["id"])]
	var free: Array = (L["kit"] as HallKit.R).pts.get("nen_trong", [])
	if not free.is_empty():
		var at: Vector3 = free.pop_front()
		var to := (e["xf"] as Transform3D) * at - ch.global_position
		ch.yaw = atan2(to.x, to.z)
		ch.human.restart(Human.A_INTERACT, 0.15)
		ch.set("_act_t", 1.1)
		get_tree().create_timer(0.7).timeout.connect(_new_candle.bind(L["root"], at))
	Sfx.play("coin", null, -10.0)
	if _done_today("nen"):
		Game.say(tr("Thêm một ngọn nến cháy trên giá."))
	else:
		Game.town["nen"] = int(Game.day_count)
		world.call("add_morale", CANDLE_MORALE)
		Game.say(tr("Một ngọn nến cho người ngoài khơi. Anh em nghe kể thì ấm lòng (+%d nhuệ khí).") % int(CANDLE_MORALE))
	Game.save_game()
	return true


func _new_candle(root_v: Variant, at: Vector3) -> void:
	if not is_instance_valid(root_v):
		return
	var r := HallKit.R.new()
	HallKit.candle(r.at(0, 0), at, 0.12, 0.011)
	_flush(r.s, root_v, "Candle", 32.0, false)
	_flush(r.fire, root_v, "CandleF", 60.0, false)


func open_gifts() -> void:
	var rows: Array = []
	var done := _done_today("cong")
	for g: Array in GIFTS:
		var gg := g
		rows.append({"title": tr("Quyên góp %s vàng") % HUD.fmt(int(g[0])), "desc": tr("Hôm nay đã quyên góp rồi.") if done else tr("Nuôi vợ goá con côi của người đi biển. Anh em trên tàu nở mày nở mặt: +%d nhuệ khí.") % int(g[1]),
			"ok": not done and Game.gold >= int(g[0]), "act": func() -> void:
				if donate(gg):
					(world.get("hud") as HUD).close_modal()})
	(world.get("hud") as HUD).open_offers("Hòm quyên góp", rows, tr("Góp"))


func donate(g: Array) -> bool:
	if _done_today("cong") or Game.gold < int(g[0]):
		return false
	Game.add_gold(-int(g[0]))
	Game.town["cong"] = int(Game.day_count)
	world.call("add_morale", float(g[1]))
	Sfx.play("coin")
	Game.say(tr("Đã quyên góp %s vàng (+%d nhuệ khí).") % [HUD.fmt(int(g[0])), int(g[1])])
	Game.save_game()
	return true


# ---------- Trốn trong toà giải tội ----------

const PEEK := """
shader_type canvas_item;
void fragment() {
	vec2 p = UV - vec2(0.5, 0.5);
	float w = 0.30 + 0.035 * sin(UV.y * 5.0 + 0.6) + 0.02 * sin(UV.y * 13.0);
	float k = smoothstep(w, w + 0.05, abs(p.x));
	k = max(k, smoothstep(0.40, 0.46, abs(p.y)));
	float fold = 0.55 + 0.45 * sin(UV.x * 95.0 + 1.6 * sin(UV.y * 3.0));
	vec3 cloth = vec3(0.16, 0.02, 0.03) * (0.35 + 0.65 * fold);
	COLOR = vec4(cloth, k);
}
"""

## Có kẻ đang đánh mình mà nhìn thấy thì không nấp được.
func watched() -> bool:
	var ch: PlayerCharacter = world.get("character")
	var eye := ch.global_position + Vector3(0, 1.2, 0)
	for f_v: Variant in world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter:
			var f := f_v as Fighter
			if f.alive and f.ship == null and f.team == "enemy" and f.state == "combat" and f.global_position.distance_to(ch.global_position) < 26.0 \
					and bool(world.call("line_clear", f.global_position + Vector3(0, 1.6, 0), eye)):
				return true
	return false


func enter_booth(e: Dictionary) -> bool:
	if watched():
		Game.say(tr("Lính đang nhìn thấy bạn, nấp bây giờ vô ích."))
		return false
	var ch: PlayerCharacter = world.get("character")
	var r: HallKit.R = live[str(e["id"])]["kit"]
	var xf: Transform3D = e["xf"]
	var last := ch.global_position
	var out := xf * (r.pts["toa"] as Vector3)
	var at := xf * (r.pts["toa_trong"] as Vector3)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 62.0
	cam.near = 0.03
	cam.global_position = xf * (r.pts["toa_mat"] as Vector3)
	var dir := (out - at) * Vector3(1, 0, 1)
	var ui := CanvasLayer.new()
	ui.layer = 0
	var rc := ColorRect.new()
	rc.set_anchors_preset(Control.PRESET_FULL_RECT)
	rc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = PEEK
	rc.material = sm
	ui.add_child(rc)
	add_child(ui)
	hiding = {"e": e, "at": at, "out": out, "yaw": atan2(dir.x, dir.z), "cam": cam, "old": ch.camera, "ui": ui, "hp": ch.hp, "t": 0.0}
	ch.hidden = true
	ch.global_position = at
	ch.velocity = Vector3.ZERO
	ch.yaw = float(hiding["yaw"])
	ch.set("cam_yaw", float(hiding["yaw"]) + PI)
	ch.set("cam_pitch", 0.0)
	ch.visible = false
	cam.current = true
	Sfx.play("creak", at, -10.0, 1.2)
	# Kẻ đang tìm mất dấu: lục quanh chỗ thấy cuối cùng rồi thôi.
	for f_v: Variant in world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter:
			var f := f_v as Fighter
			if f.alive and f.ship == null and f.team == "enemy" and f.state == "combat" and f.global_position.distance_to(at) < 80.0:
				f.state = "search"
				f.set("_search_t", 0.0)
				f.set("_last_seen", last)
				f.set("_target", null)
	return true


func leave_booth() -> void:
	if hiding.is_empty():
		return
	var ch: PlayerCharacter = world.get("character")
	var h := hiding
	hiding = {}
	if is_instance_valid(h["cam"]):
		(h["cam"] as Node).queue_free()
	(h["ui"] as Node).queue_free()
	if ch != null:
		ch.hidden = false
		ch.visible = true
		ch.global_position = h["out"]
		if is_instance_valid(h["old"]):
			(h["old"] as Camera3D).current = true
	Sfx.play("creak", h["out"], -10.0, 1.1)


func _hold_hide(delta: float) -> void:
	if hiding.is_empty():
		return
	var ch: PlayerCharacter = world.get("character")
	if ch == null or not ch.active or not ch.alive or ch.ship != null or ch.hp < float(hiding["hp"]) - 0.5 or not live.has(str(hiding["e"]["id"])):
		leave_booth()
		return
	hiding["t"] = float(hiding["t"]) + delta
	hiding["hp"] = ch.hp
	ch.set("_act_t", 0.25)
	ch.velocity = Vector3.ZERO
	ch.global_position = hiding["at"]
	ch.visible = false
	var base := float(hiding["yaw"]) + PI
	var off := clampf(wrapf(float(ch.get("cam_yaw")) - base, -PI, PI), -0.75, 0.75)
	var pit := clampf(float(ch.get("cam_pitch")), -0.45, 0.35)
	ch.set("cam_yaw", base + off)
	ch.set("cam_pitch", pit)
	(hiding["cam"] as Camera3D).global_basis = Basis(Vector3.UP, base + off) * Basis(Vector3.RIGHT, pit)
	if Game.notoriety > HIDE_FLOOR:
		Game.notoriety = maxf(HIDE_FLOOR, Game.notoriety - delta / HIDE_DECAY)
	if absf(Input.get_axis("move_left", "move_right")) + absf(Input.get_axis("move_back", "move_fwd")) > 0.4 and float(hiding["t"]) > 0.6 and not bool(world.call("ui_blocked")):
		leave_booth()
