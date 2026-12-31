class_name Burglary
extends Node3D
## AM2 (27/12): vào trộm nhà dân ở mọi cảng, phố, làng. Halls tạo node này và chuyển các câu hỏi chung (mặt sàn, tầm nhìn,
## đường qua cửa, phím F...) sang đây.
##   Ruột nhà : scripts/house_kit.gd (dựng dần khi người chơi đi bộ tới gần, bỏ khi đi xa); vỏ và lối vào: scripts/house_shell.gd.
##   Người ở  : scripts/home_crowd.gd. Ổ khoá: scripts/lockpick.gd.
## Lưu trong Game.burglary: rob {id: [ngày, [món đã lấy], [tủ đã lục]]}, open / broken {"id:lối": ngày}, sack [[món, đảo]], picks.

const LOAD_R := 8.5
const FREE_R := 20.0
const LOAD_BIG := 27.0
const FREE_BIG := 42.0
const MAX_LIVE := 4
const RESTOCK := 4                 # ngày sau nhà mới có đồ lại
const SACK_MAX := 16
const PICK_PRICE := 12
const PICK_MAX := 12
const OPEN_A := deg_to_rad(98.0)
const TOWN_CUT := 0.6              # bán ngay tại nơi lấy trộm thì bị ép giá
const BUDGET := [24, 100, 330, 640]     # tổng giá trị đồ trong nhà nghèo / thường / giàu / dinh thự

## Món lấy được: v = giá bán, at = chỗ để (tủ rương: "kin"), r = mức sống nào có.
const ITEMS := {
	"an": {"name": "Đồ ăn", "v": 5, "at": ["ban", "ke", "kin"], "r": [0, 1], "w": 2.0},
	"ruou": {"name": "Chai rượu vang", "v": 14, "at": ["ban", "ke", "kin"], "r": [0, 1, 2], "w": 1.2},
	"coc": {"name": "Cốc thiếc", "v": 8, "at": ["ban", "ke", "kin"], "r": [0, 1], "w": 1.6},
	"vai": {"name": "Xấp vải lanh", "v": 16, "at": ["tu", "kin"], "r": [0, 1], "w": 1.5},
	"dia": {"name": "Đĩa sứ", "v": 12, "at": ["ban", "tu", "ke", "kin"], "r": [1, 2], "w": 1.3},
	"binh": {"name": "Bình sứ men lam", "v": 26, "at": ["tu", "lo", "ke"], "r": [1, 2], "w": 1.2},
	"lua": {"name": "Cuộn lụa", "v": 38, "at": ["tu", "kin"], "r": [1, 2], "w": 1.0},
	"bat_bac": {"name": "Cốc bạc chân cao", "v": 44, "at": ["ban", "tu", "lo", "ke", "kin"], "r": [1, 2], "w": 1.2},
	"nen_bac": {"name": "Chân nến bạc", "v": 55, "at": ["ban", "tu", "lo"], "r": [2], "w": 1.3},
	"nhan": {"name": "Nhẫn vàng", "v": 62, "at": ["kin"], "r": [1, 2], "w": 0.8},
	"dong_ho": {"name": "Đồng hồ quả quýt", "v": 85, "at": ["tu", "lo", "kin"], "r": [2], "w": 0.8},
	"nu_trang": {"name": "Hộp nữ trang", "v": 110, "at": ["tu", "kin"], "r": [2], "w": 0.9},
	# Đồ hiếm (b = 1) và huyền thoại (b = 2): không rải theo ngân sách, xem _rare().
	"tuong_dong": {"name": "Tượng ngựa đồng cổ", "v": 170, "at": ["tu", "lo", "ke", "ban"], "r": [], "w": 1.2, "b": 1, "d": "Đồng đúc từ thời La Mã, lớp gỉ xanh còn nguyên."},
	"ong_nhom": {"name": "Ống nhòm chạm bạc", "v": 190, "at": ["tu", "lo", "ban", "kin"], "r": [], "w": 1.1, "b": 1, "d": "Đồ của một đô đốc, tên ông ta còn khắc quanh thân ống."},
	"ngoc_trai": {"name": "Chuỗi ngọc trai ba vòng", "v": 230, "at": ["kin", "tu"], "r": [], "w": 1.0, "b": 1, "d": "Hạt nào cũng tròn đều. Thợ lặn ở Caribe mất nhiều mùa mới gom đủ."},
	"dong_ho_bien": {"name": "Đồng hồ hàng hải", "v": 280, "at": ["tu", "lo", "ban", "kin"], "r": [], "w": 0.8, "b": 1, "d": "Máy chạy êm trong hộp gỗ gụ, thuyền trưởng nào cũng thèm."},
	"chen_vua": {"name": "Chén vàng nạm hồng ngọc", "v": 760, "at": ["tu", "lo", "kin"], "r": [], "w": 1.0, "b": 2, "d": "Chén rượu lễ đăng quang của một ông vua đã mất nước."},
	"vuong_mien": {"name": "Vương miện Nữ Bá Tước", "v": 980, "at": ["tu", "kin"], "r": [], "w": 0.7, "b": 2, "d": "Biến mất trong một đêm vũ hội ba mươi năm trước. Hoá ra nằm ở đây."},
	"kim_cuong": {"name": "Kim cương Nước Mắt Biển", "v": 1250, "at": ["kin", "tu"], "r": [], "w": 0.4, "b": 2, "d": "Viên đá xanh mà cả ba triều đình từng treo thưởng để tìm."},
}
const RARE := [0.012, 0.04, 0.12, 0.85]        # cơ may có một món hiếm trong nhà nghèo / thường / giàu / dinh thự
const LEGEND := [0.001, 0.004, 0.012, 0.14]
const CHART := [0.03, 0.06, 0.14, 0.55]        # cơ may có tờ giấy chỉ nơi bí mật
const EXTRA := {"tien": "Tiền lẻ", "thu": "Lá thư", "khoa": "Chìa khoá", "ban_do": "Mảnh bản đồ"}
const HOLD_NAME := {"ruong": "rương", "ruong_sat": "rương sắt", "ngan_keo": "ngăn kéo", "tu": "tủ", "ke": "kệ", "goi": "dưới gối", "gio": "giỏ", "vai": "chồng vải"}
const LETTERS := ["Anh đi chuyến hàng này chừng một tuần. Nhớ khoá cửa trước, cửa sau thì để cho thằng nhỏ.",
	"Bà chủ quán bảo dạo này trộm hay trèo cửa sổ phía sau. Tối nhớ cài then.",
	"Tiền công tháng này tôi để dưới gối, đừng cất trong rương như lần trước.",
	"Cha xứ hỏi thăm mẹ. Chủ nhật cả nhà mình đi lễ, tới trưa mới về."]

var world: Node
var halls: Node
var live := {}                  # id -> căn đã có ruột
var here := {}                  # căn người chơi đang đứng trong ({} = không)
var stats := {}                 # id -> {ms, peak, frames} (kịch bản thử)
var slow: Array = []            # bước dựng quá 6 ms (kịch bản thử)
var lock: Lockpick              # đang cạy
var log_: Array = []            # việc đã xảy ra (kịch bản thử đọc)
var _jobs := {}
var _tick := 0.0
var _see_t := 0.0
var _t := 0.0
var _act := {}                  # việc đang làm: {L, t, dur, call, at, kind, ...}
var _seen := {}                 # người -> mức chắc chắn 0..1
var _marks := {}                # người -> Label3D
var _crime := 0.0               # > 0: vừa làm việc khuất tất
var crime_why := ""             # việc đó là gì nếu không phải trộm nhà (scripts/lurk.gd): ghi vào lý do truy nã
var unaware: Node3D = null      # người đang bị móc túi, đứng quay lưng: không tính là nhân chứng
var _hot := {}                  # vụ đang bị hô hoán: {id, t, at}
var _ch: PlayerCharacter
var _warm := 0                  # 0 chưa cần, 1 đang nạp mô hình ở luồng phụ, 2 xong


func setup(w: Node, mgr: Node) -> void:
	world = w
	halls = mgr
	name = "Burglary"


static func book() -> Dictionary:
	if Game.burglary.is_empty():
		Game.burglary = clean_save({})
	return Game.burglary


static func clean_save(v: Variant) -> Dictionary:
	var d: Dictionary = v if v is Dictionary else {}
	var out := {"rob": {}, "open": {}, "broken": {}, "sack": [], "picks": 3, "clues": []}
	if d.get("clues") is Array:
		for c: Variant in d["clues"]:
			if c is Dictionary and c.has_all(["id", "x", "y", "z", "day"]):
				(out["clues"] as Array).append(c)
	if d.get("picks") is float or d.get("picks") is int:
		out["picks"] = clampi(int(d["picks"]), 0, PICK_MAX)
	for k: String in ["open", "broken"]:
		if d.get(k) is Dictionary:
			for id: Variant in d[k]:
				var q: Variant = d[k][id]
				if q is float or q is int:
					out[k][str(id)] = int(q)
	if d.get("rob") is Dictionary:
		for id: Variant in d["rob"]:
			var q: Variant = d["rob"][id]
			if q is Array and (q as Array).size() == 3 and (q[0] is float or q[0] is int) and q[1] is Array and q[2] is Array:
				out["rob"][str(id)] = [int(q[0]), _ints(q[1]), _ints(q[2])]
	if d.get("sack") is Array:
		for q: Variant in d["sack"]:
			if q is Array and (q as Array).size() == 2 and ITEMS.has(str(q[0])) and (out["sack"] as Array).size() < SACK_MAX:
				(out["sack"] as Array).append([str(q[0]), str(q[1])])
	return out


static func _ints(a: Array) -> Array:
	var out: Array = []
	for q: Variant in a:
		if q is float or q is int:
			out.append(int(q))
	return out


# ---------- Dựng dần ----------

func _process(delta: float) -> void:
	_t += delta
	_ch = world.get("character")
	if _warm < 2:
		_warm = 2 if _warm == 1 and HouseKit.warm() else _warm
	else:
		for id: String in _jobs.keys():
			_step_job(id)
			break
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.35
		_scan()
	here = _find_here()
	for id: String in live:
		_animate(live[id], delta)
	_crime = maxf(0.0, _crime - delta)
	if _crime <= 0.0:
		crime_why = ""
		unaware = null
	_see_t -= delta
	if _see_t <= 0.0:
		_see_t = 0.2
		_witness(0.2)
	_step_marks()


func on_foot() -> bool:
	return _ch != null and is_instance_valid(_ch) and _ch.active and _ch.alive and _ch.ship == null and _ch.level != "swim" and _ch.level != "dive"


static func usable(h: Dictionary) -> bool:
	return int(h["variant"]) < 41 or int(h["variant"]) > 43      # 41..43: kho của làng


func frame_of(isl: Island, h: Dictionary) -> Transform3D:
	return isl.global_transform * Transform3D(Basis(Vector3.UP, float(h["yaw"])), (h["at"] as Vector3) + Vector3(0, HouseShell.FLOOR_Y, 0))


static func _gap(l: Vector3, h: Dictionary) -> float:
	return Vector2(maxf(absf(l.x) - float(h["W"]) * 0.5, 0.0), maxf(absf(l.z) - float(h["D"]) * 0.5, 0.0)).length()


func _scan() -> void:
	var p: Vector3 = world.call("focus_position")
	for id: String in live.keys():
		var L: Dictionary = live[id]
		var d := _gap((L["inv"] as Transform3D) * p, L["h"])
		L["d"] = d
		if d > (FREE_BIG if L["big"] else FREE_R):
			_free(id)
	for id: String in _jobs.keys():
		if _gap((_jobs[id]["xf"] as Transform3D).affine_inverse() * p, _jobs[id]["h"]) > (FREE_BIG if HouseShell.manor(_jobs[id]["h"]) else FREE_R):
			_drop_job(id)
	yard = null
	if not on_foot():
		return
	for isl: Island in world.get("islands"):
		if isl.has_meta("manor") and isl.near(p, 14.0):
			ManorWatch.ensure(world, self, isl)
			if ManorWatch.yard_at(isl, p):
				yard = isl
	if not _jobs.is_empty() or _ch.velocity.length() > 9.0:
		return
	var best := {}
	var bd := LOAD_R
	for isl: Island in world.get("islands"):
		if isl.homes.is_empty() or not isl.near(p, 14.0):
			continue
		if _warm == 0:
			_warm = 1
		var q := p - isl.global_position
		for h: Dictionary in isl.homes:
			var a: Vector3 = h["at"]
			var big := HouseShell.manor(h)
			var rr := 44.0 if big else 17.5
			if absf(a.x - q.x) > rr or absf(a.z - q.z) > rr or live.has(h["id"]) or not usable(h):
				continue
			# Dinh thự nhiều phòng dựng lâu hơn: bắt đầu từ xa.
			var d := _gap((q - a).rotated(Vector3.UP, -float(h["yaw"])), h) - (LOAD_BIG - LOAD_R if big else 0.0)
			if d < bd:
				bd = d
				best = {"h": h, "isl": isl}
	if best.is_empty():
		return
	if live.size() >= MAX_LIVE:
		var far := ""
		for id: String in live:
			if (far == "" or float(live[id]["d"]) > float(live[far]["d"])) and live[id] != here:
				far = id
		if far == "" or float(live[far]["d"]) < bd + 3.0:
			return
		_free(far)
	_start_job(best["isl"], best["h"])


func _start_job(isl: Island, h: Dictionary) -> void:
	if _jobs.has(h["id"]):
		_drop_job(h["id"])       # đang dựng dở: bỏ hẳn, kẻo sót một căn vô hình mà cửa vẫn chắn lối
	if live.has(h["id"]):
		_free(h["id"])
	_jobs[h["id"]] = {"isl": isl, "h": h, "xf": frame_of(isl, h), "i": 0, "ms": 0.0, "peak": 0.0}


## Dựng xong ngay (kịch bản thử).
func build_now(isl: Island, h: Dictionary) -> Dictionary:
	var id := str(h["id"])
	if not live.has(id):
		if not _jobs.has(id):
			_start_job(isl, h)
		while _jobs.has(id):
			_step_job(id)
	return live[id]


func _step_job(id: String) -> void:
	var J: Dictionary = _jobs[id]
	var t0 := Time.get_ticks_usec()
	var fin := _piece(J)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	J["ms"] = float(J["ms"]) + ms
	if ms > float(J["peak"]):
		J["peak"] = ms
		J["at"] = J.get("what", "")
	J["i"] = int(J["i"]) + 1
	if ms > 6.0:
		slow.append([snappedf(ms, 0.1), J.get("what", "")])
	if fin:
		stats[id] = {"ms": snappedf(J["ms"], 0.1), "peak": snappedf(J["peak"], 0.1), "at": J.get("at", ""), "frames": J["i"]}
		_jobs.erase(id)


func _piece(J: Dictionary) -> bool:
	if not J.has("L"):
		var h: Dictionary = J["h"]
		var root := Node3D.new()
		root.name = "Home_" + str(h["id"]).replace(":", "_").replace("-", "m")
		root.set_meta("home", h["id"])
		root.visible = false
		add_child(root)
		root.global_transform = J["xf"]
		var L := {"id": h["id"], "h": h, "isl": J["isl"], "xf": J["xf"], "inv": (J["xf"] as Transform3D).affine_inverse(), "root": root, "rank": HouseKit.rank(h), "rooms": [],
			"sto": HouseShell.storey(h["variant"]), "big": HouseShell.manor(h),
			"entries": [], "lamps": [], "probes": [], "flames": [], "crowds": [], "holds": [], "tops": [], "loot": [], "d": 0.0, "wake": 0.0, "owners": [], "day": int(Game.day_count), "alert": 0.0}
		J["L"] = L
		var st: Array = []
		for f in int(h["floors"]):
			st.append(_open_room.bind(J, L, f))
		st.append_array([_entries.bind(L), _lights.bind(L), _stock.bind(L), _people.bind(J, L)])
		J["steps"] = st
		return false
	var L: Dictionary = J["L"]
	if not (J["steps"] as Array).is_empty():
		var c := (J["steps"] as Array).pop_front() as Callable
		J["what"] = "%s %s" % [c.get_method(), c.get_bound_arguments().back() if c.get_method() == &"_item" else ""]
		c.call()
		return false
	if not (J.get("crowd", []) as Array).is_empty():
		var cr: HomeCrowd = J["crowd"][0]
		J["what"] = "nguoi"
		if cr.spawn_next():
			(J["crowd"] as Array).pop_front()
			(world.get("crowds") as Array).append(cr)
			(L["crowds"] as Array).append(cr)
		return false
	if GeoKit._jobs.size() > 0 and int(J["i"]) < 400:
		return false      # chờ mesh tính xong ở luồng phụ rồi mới mở vỏ, khỏi thấy nhà rỗng một nhịp
	HouseShell.show_core(L["h"], false)
	HouseVeil.rooms(L["h"], L["rooms"])
	(L["isl"] as Island).home_solid(L["h"], false)
	(L["root"] as Node3D).visible = true
	live[L["id"]] = L
	_day_light(L)
	return true


func _open_room(J: Dictionary, L: Dictionary, f: int) -> void:
	var h: Dictionary = L["h"]
	var r := HouseKit.Rm.new()
	r.root = Node3D.new()
	r.root.position.y = f * float(L["sto"])
	(L["root"] as Node3D).add_child(r.root)
	r.body = StaticBody3D.new()
	r.body.collision_layer = 1
	r.body.collision_mask = 0
	r.root.add_child(r.body)
	r.begin(h, f)
	(L["rooms"] as Array).append(r)
	var st := HouseKit.steps(r)
	st.append(_flush.bind(L, r))
	J["steps"] = st + (J["steps"] as Array)


func _flush(L: Dictionary, r: HouseKit.Rm) -> void:
	GeoKit.defer_begin()
	for q: Array in [[r.b, "Furniture", 46.0, true], [r.s, "Small", 18.0, false], [r.fire, "Flames", 40.0, false]]:
		var mi: MeshInstance3D = (q[0] as GeoKit.Batch).flush(r.root, q[1], q[2], q[3])
		if mi == null:
			continue
		mi.visibility_range_end_margin = 2.0
		mi.layers = 1 | HouseKit.LAYER
		if q[1] == "Flames":
			(L["flames"] as Array).append(mi)
	GeoKit.defer_stop()


func _drop_job(id: String) -> void:
	var J: Dictionary = _jobs[id]
	_jobs.erase(id)
	if J.has("L"):
		(J["L"]["root"] as Node).queue_free()
		for cr: HomeCrowd in J["L"]["crowds"]:
			_drop_crowd(cr)
		for cr: HomeCrowd in J.get("crowd", []):
			cr.queue_free()


func _drop_crowd(cr: HomeCrowd) -> void:
	(world.get("crowds") as Array).erase(cr)
	cr._clear_corpses()
	for c_v: Variant in cr.people:
		Civilians.lying.erase(c_v)
	cr.queue_free()


func _free(id: String) -> void:
	var L: Dictionary = live[id]
	if not _act.is_empty() and _act.get("L") == L:
		_stop_act()
	live.erase(id)
	for cr: HomeCrowd in L["crowds"]:
		_drop_crowd(cr)
	for f_v: Variant in L["owners"]:
		if is_instance_valid(f_v):
			(world.get("combatants") as Array).erase(f_v)
			(f_v as Node).queue_free()
	(L["root"] as Node).queue_free()
	if is_instance_valid(L["isl"]):
		HouseShell.show_core(L["h"], true)
		(L["isl"] as Island).home_solid(L["h"], true)


# ---------- Lối vào ----------

func _key(L: Dictionary, k: String) -> String:
	return str(L["id"]) + ":" + k


## Khoá của một lối trong ngày: "mo" | "khoa" | "he" (cửa sổ hé) | "chot" | "pha".
func _state_of(L: Dictionary, k: String) -> String:
	var B := book()
	var key := _key(L, k)
	if int(B["broken"].get(key, -99)) == int(Game.day_count):
		return "pha"
	if int(B["open"].get(key, -99)) >= int(Game.day_count):
		return "mo" if k in ["truoc", "sau"] else "he"
	var q := float(absi(hash(key + str(int(Game.day_count)))) % 1000) / 1000.0
	var rk := int(L["rank"])
	match k:
		"truoc":
			return "mo" if q < [0.42, 0.18, 0.04][rk] else "khoa"
		"sau":
			return "mo" if q < [0.40, 0.28, 0.12][rk] else "khoa"
	return "he" if q < [0.45, 0.35, 0.22][rk] else "chot"


func _level_of(L: Dictionary, k: String) -> int:
	return clampi(int(L["rank"]) + (1 if k == "truoc" else 0) + (1 if int(L["rank"]) == 2 or (L["h"]["city"] and k == "truoc") else 0), 1, 4)


func _entries(L: Dictionary) -> void:
	var h: Dictionary = L["h"]
	for q: Array in HouseShell.plan(h["W"], h["D"], h["floors"], h["brick"], h["variant"], h["city"]):
		var k := str(q[5])
		if k == "":
			continue
		var seg := HouseShell.seg_xf(h["W"], h["D"], q)
		seg.origin.y -= HouseShell.FLOOR_Y
		var e := {"k": k, "f": int(q[0]), "seg": seg, "inv": seg.affine_inverse(), "st": _state_of(L, k), "lv": _level_of(L, k), "a": 0.0, "want": 0.0, "leaf": [], "door": k in ["truoc", "sau"], "hits": 0, "chk": 0.0}
		if e["door"]:
			var ft: Vector2 = h.get("foot_" + k, Vector2(0.62, 0.0))
			e["foot"] = Vector2(maxf(ft.x, 0.62), ft.y - HouseShell.FLOOR_Y)
			_ramp(L, seg, e["foot"])
			_leaf(L, e, seg * HouseShell.DOOR_AT, Island._merged(HouseShell.door_part(HouseShell.front_door(h["variant"], h["city"]) if k == "truoc" else "Door_1_Flat", true)), Vector3.ZERO, Vector3(1.10, 2.08, 0.07), Vector3(0.51, 1.08, 0), 1.0)
		else:
			for sx: float in [-1.0, 1.0]:
				_leaf(L, e, seg * Vector3(sx * 0.53, 0, 0), Island._merged(HouseShell.window_part(true, int(sx), true)), Vector3(-sx * 0.53, 0, 0), Vector3(0.52, 1.32, 0.05), Vector3(-sx * 0.27, 1.745, 0), -sx)
		if e["st"] == "he":
			e["a"] = 0.16
			e["want"] = 0.16
		elif e["st"] == "pha":
			e["a"] = 0.7
			e["want"] = 0.7
		_set_leaf(e)
		(L["entries"] as Array).append(e)


func _leaf(L: Dictionary, e: Dictionary, at: Vector3, m: Mesh, off: Vector3, size: Vector3, c: Vector3, sg: float) -> void:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = 1
	b.collision_mask = 0
	b.transform = Transform3D((e["seg"] as Transform3D).basis, at)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = off
	mi.layers = 1 | HouseKit.LAYER
	mi.visibility_range_end = 60.0
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.position = c
	b.add_child(cs)
	(L["root"] as Node3D).add_child(b)
	(e["leaf"] as Array).append([b, b.transform.basis, sg])


func _set_leaf(e: Dictionary) -> void:
	for l: Array in e["leaf"]:
		(l[0] as Node3D).transform.basis = (l[1] as Basis) * Basis(Vector3.UP, float(l[2]) * OPEN_A * smoothstep(0.0, 1.0, float(e["a"])))


## Mặt dốc êm từ ngưỡng cửa xuống chân bậc (chân người lướt trên bậc đá, khỏi vấp).
## Bậc cuối còn hở mặt đất tới 24 cm (HouseShell.steps): vuốt thêm một đoạn xuống đất, không thì người chơi khựng ở thềm.
func _ramp(L: Dictionary, seg: Transform3D, ft: Vector2) -> void:
	var cs := CollisionShape3D.new()
	var cv := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for x: float in [-0.74, 0.74]:
		for q: Vector2 in [Vector2(-0.16, 0.0), Vector2(0.16, 0.0), Vector2(ft.x, ft.y), Vector2(ft.x + 0.36, ft.y - 0.27), Vector2(ft.x + 0.36, ft.y - 0.4), Vector2(-0.16, minf(-0.3, ft.y - 0.4))]:
			pts.append(seg * Vector3(x if q.x > 0.2 else x * 0.74, q.y - seg.origin.y, q.x))
	cv.points = pts
	cs.shape = cv
	((L["rooms"][0] as HouseKit.Rm).body).add_child(cs)


func entry(L: Dictionary, k: String) -> Dictionary:
	for e: Dictionary in L["entries"]:
		if e["k"] == k:
			return e
	return {}


## Điểm trên lối vào, z > 0 là phía ngoài. y theo sàn của tầng có lối đó.
func _ep(L: Dictionary, e: Dictionary, x: float, z: float, y := 0.0) -> Vector3:
	return (L["xf"] as Transform3D) * ((e["seg"] as Transform3D) * Vector3(x, y + HouseShell.FLOOR_Y, z))


func set_entry(L: Dictionary, e: Dictionary, on: bool) -> void:
	var w := (1.0 if on else 0.0) if e["st"] != "pha" else 0.7
	if float(e["want"]) == w:
		return
	e["want"] = w
	Sfx.play(("door_open" if on else "door_close") if e["door"] else "creak", _ep(L, e, 0, 0, 1.2), -5.0, 1.0 if e["door"] else 1.35)


func _physics_process(delta: float) -> void:
	if world == null or _ch == null or not is_instance_valid(_ch):
		return
	for id: String in live:
		var L: Dictionary = live[id]
		for e: Dictionary in L["entries"]:
			_chased(L, e, delta)
			if float(e["a"]) != float(e["want"]):
				_swing(L, e, delta)
	_step_act(delta)


## Lính, chủ nhà đang đuổi tới cửa đóng thì đẩy cửa.
func _chased(L: Dictionary, e: Dictionary, delta: float) -> void:
	if not e["door"] or float(e["want"]) > 0.5 or float(L["d"]) > 12.0:
		return
	e["chk"] = float(e["chk"]) - delta
	if float(e["chk"]) > 0.0:
		return
	e["chk"] = 0.2
	var at := _ep(L, e, 0, 0)
	for f_v: Variant in world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter:
			var f := f_v as Fighter
			if f.alive and f.ship == null and f.state in ["combat", "search"] and f.global_position.distance_to(at) < 1.8:
				set_entry(L, e, true)
				return


func _swing(L: Dictionary, e: Dictionary, delta: float) -> void:
	var na := move_toward(float(e["a"]), float(e["want"]), delta / (1.0 if e["door"] else 0.8))
	if e["door"] and not _clear_swing(L, e, na, delta):
		return
	e["a"] = na
	_set_leaf(e)


func _clear_swing(L: Dictionary, e: Dictionary, na: float, delta: float) -> bool:
	var ang := OPEN_A * smoothstep(0.0, 1.0, na)
	var hg := Vector2(HouseShell.DOOR_AT.x, HouseShell.DOOR_AT.z)
	var dir := Vector2(cos(ang), -sin(ang))
	var ang0 := OPEN_A * smoothstep(0.0, 1.0, float(e["a"]))
	var dir0 := Vector2(cos(ang0), -sin(ang0))
	var inv := (e["inv"] as Transform3D) * (L["inv"] as Transform3D)
	var ok := true
	for q: Array in _folk(L):
		var l := inv * ((q[0] as Node3D).global_position)
		if absf(l.y) > 2.2 or Vector2(l.x, l.z).length() > 2.6:
			continue
		var p := Vector2(l.x, l.z)
		var near := hg + dir * clampf((p - hg).dot(dir), 0.0, 1.07)
		if p.distance_to(near) >= float(q[1]) + 0.05:
			continue
		if p.distance_to(near) >= p.distance_to(hg + dir0 * clampf((p - hg).dot(dir0), 0.0, 1.07)) - 0.0005:
			continue           # cánh đang quay ra xa người này: đứng áp cửa phía ngoài không làm cửa kẹt
		ok = false
		if q[0] is PlayerCharacter and _act.is_empty():
			var out := (p - near).normalized() if p.distance_to(near) > 0.01 else Vector2(0, -1)
			_ch.move_and_collide(((L["xf"] as Transform3D).basis * (e["seg"] as Transform3D).basis) * Vector3(out.x, 0, out.y) * delta * 1.7)
	return ok


## Người ở quanh nhà: [[node, bán kính]].
func _folk(L: Dictionary) -> Array:
	var out: Array = [[_ch, 0.38]]
	for f_v: Variant in world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter and (f_v as Fighter).ship == null and (f_v as Fighter).alive:
			out.append([f_v, 0.30])
	for cr: HomeCrowd in L["crowds"]:
		for c_v: Variant in cr.people:
			out.append([c_v, 0.28])
	return out


# ---------- Trong nhà / ngoài nhà ----------

## Tầng của điểm p trong căn L, -1 = ở ngoài.
func floor_of(L: Dictionary, p: Vector3) -> int:
	var l := (L["inv"] as Transform3D) * p
	var h: Dictionary = L["h"]
	if absf(l.x) > float(h["W"]) * 0.5 - 0.12 or absf(l.z) > float(h["D"]) * 0.5 - 0.12 or l.y < -0.7 or l.y > int(h["floors"]) * float(L["sto"]) + 0.4:
		return -1
	return clampi(int(floorf((l.y + 0.45) / float(L["sto"]))), 0, int(h["floors"]) - 1)


func _find_here() -> Dictionary:
	if not on_foot():
		return {}
	for id: String in live:
		if float(live[id]["d"]) < 2.0 and floor_of(live[id], _ch.global_position) >= 0:
			return live[id]
	return {}


## Mặt sàn, cầu thang, dốc bậc cửa (world.land_height).
func floor_at(p: Vector3, best: float) -> float:
	for id: String in live:
		var L: Dictionary = live[id]
		var l := (L["inv"] as Transform3D) * p
		var h: Dictionary = L["h"]
		var hx := float(h["W"]) * 0.5
		var hz := float(h["D"]) * 0.5
		if absf(l.x) > hx + 6.0 or absf(l.z) > hz + 6.0:
			continue
		var y0 := (L["xf"] as Transform3D).origin.y
		if absf(l.x) < hx + 0.05 and absf(l.z) < hz + 0.05:
			return y0 + _level(L, l)
		for e: Dictionary in L["entries"]:
			if not e["door"]:
				continue
			var q := (e["inv"] as Transform3D) * l
			var ft: Vector2 = e["foot"]
			if absf(q.x) < 0.75 and q.z > 0.0 and q.z < ft.x:
				return maxf(best, y0 + lerpf(0.0, ft.y, clampf((q.z - 0.16) / (ft.x - 0.16), 0.0, 1.0)))
	return best


func _level(L: Dictionary, l: Vector3) -> float:
	var h: Dictionary = L["h"]
	var st := HouseKit.stair(h)
	var hl := HouseKit.hole(h)
	var top := 0.0
	for f in int(h["floors"]):
		var b := f * float(L["sto"])
		if f > 0 and not hl.has_point(Vector2(l.x, l.z)) and b <= l.y + 0.55:
			top = maxf(top, b)
		if f < int(h["floors"]) - 1 and l.x < float(st["x1"]) and l.x > float(st["x0"]) - 0.12 and l.z < float(st["z0"]) and l.z > float(st["z1"]) - 0.02:
			var y := b + float(L["sto"]) * (float(st["z0"]) - l.z) / float(st["run"])
			if y <= l.y + 0.55:
				top = maxf(top, y)
	return top


## Tường che mắt: trong với ngoài chỉ thấy nhau qua lối đang mở, khác tầng thì không thấy.
func sight_clear(a: Vector3, b: Vector3) -> bool:
	for id: String in live:
		var L: Dictionary = live[id]
		var fa := floor_of(L, a - Vector3(0, 1.2, 0))
		var fb := floor_of(L, b - Vector3(0, 1.2, 0))
		if fa < 0 and fb < 0:
			continue
		var la := (L["inv"] as Transform3D) * a
		var lb := (L["inv"] as Transform3D) * b
		if fa == fb:
			if HouseRooms.hides(L["h"], fa, Vector2(la.x, la.z), Vector2(lb.x, lb.z)):
				return false
			continue
		if fa >= 0 and fb >= 0:
			return false
		var ok := false
		for e: Dictionary in L["entries"]:
			if float(e["a"]) < 0.35 or int(e["f"]) != maxi(fa, fb):
				continue
			var qa := (e["inv"] as Transform3D) * la
			var qb := (e["inv"] as Transform3D) * lb
			if qa.z * qb.z >= 0.0:
				continue
			var q := qa.lerp(qb, qa.z / (qa.z - qb.z))
			if absf(q.x) < 0.54 and q.y < 2.4 and q.y > (0.0 if e["door"] else 1.05):
				ok = true
				break
		if not ok:
			return false
	return true


## Điểm kế tiếp trên đường từ a tới b trong một tầng (toạ độ tầng), né đồ đạc.
func _step_to(r: HouseKit.Rm, a: Vector2, b: Vector2) -> Vector2:
	var ca := r.near_cell(a, 4)
	var cb := r.near_cell(b, 5)
	if ca.x < 0 or cb.x < 0:
		return b
	var pts := r.grid.get_point_path(ca, cb)
	if pts.size() < 2:
		return b
	var i := mini(pts.size() - 1, 16)
	while i > 1:
		var ok := true
		var n := int(a.distance_to(pts[i]) / 0.12) + 1
		for k in range(1, n):
			var c := Vector2i(((a.lerp(pts[i], float(k) / n) - r.grid.offset) / HouseKit.CELL).round())
			if r.grid.is_in_boundsv(c) and r.grid.is_point_solid(c):
				ok = false
				break
		if ok:
			break
		i -= 1
	return pts[i] if i < pts.size() - 1 else b


## Người máy đi qua tường nhà: vòng ra cửa, qua phòng, lên xuống thang.
func via(from: Vector3, to: Vector3) -> Vector3:
	for id: String in live:
		var L: Dictionary = live[id]
		var h: Dictionary = L["h"]
		var inv: Transform3D = L["inv"]
		var lf := inv * from
		var lt := inv * to
		if _gap(lf, h) > 16.0 and _gap(lt, h) > 16.0:
			continue
		var fa := floor_of(L, from + Vector3(0, 0.1, 0))
		var fb := floor_of(L, to + Vector3(0, 0.1, 0))
		if fa < 0 and fb < 0:
			continue
		var xf: Transform3D = L["xf"]
		var out := {}
		var bd := 1e9
		var ref := lf if fa < 0 else lt
		for e: Dictionary in L["entries"]:
			if e["door"]:
				var d := ((e["seg"] as Transform3D) * Vector3(0, 0, 1.0)).distance_to(ref) + (0.0 if float(e["a"]) > 0.5 else 5.0) + (0.0 if e["k"] == "truoc" else 1.0)
				if d < bd:
					bd = d
					out = e
		var seg: Transform3D = out["seg"]
		var ft: Vector2 = out["foot"]
		if fa < 0:
			var q := (out["inv"] as Transform3D) * lf
			if absf(q.x) < 0.42 and q.z > -0.4:
				return xf * (seg * Vector3(0, HouseShell.FLOOR_Y, -1.0))
			if q.z > 0.1 and q.z < ft.x + 0.6 and absf(q.x) < 3.0:
				return xf * (seg * Vector3(0, HouseShell.FLOOR_Y, maxf(q.z, 0.7)))
			return xf * (seg * Vector3(0, HouseShell.FLOOR_Y, ft.x + 0.9))
		var st := HouseKit.stair(h)
		# Đang ở giữa thang thì đi hết thang đã.
		var sx := (float(st["x0"]) + float(st["x1"])) * 0.5 if not st.is_empty() else 0.0
		if not st.is_empty() and lf.x < float(st["x1"]) + 0.12 and lf.x > float(st["x0"]) - 0.12 and lf.z < float(st["z0"]) + 0.05 and lf.z > float(st["z1"]) - 0.05:
			var sto := float(L["sto"])
			var part := lf.y / sto - floorf((lf.y + 0.02) / sto)
			if part > 0.02 and part < 0.98:
				var up := fb >= 0 and fb * sto > lf.y
				return xf * Vector3(clampf(lf.x, sx - 0.45, sx + 0.45) if L["big"] else sx, lf.y, float(st["z1"]) - 0.5 if up else float(st["z0"]) + 0.5)
		var r: HouseKit.Rm = L["rooms"][fa]
		var me := Vector2(lf.x, lf.z)
		var goal := Vector2(lt.x, lt.z)
		if fb != fa:
			if fb > fa or fa > 0:
				var up := fb > fa
				goal = Vector2(sx, float(st["z0"]) + 0.38 if up else float(st["z1"]) - 0.38)
				if me.distance_to(goal) < 0.22 or absf(me.x - goal.x) < 0.16 and absf(me.y - goal.y) < 0.6:
					return xf * Vector3(goal.x, lf.y, float(st["z1"]) if up else float(st["z0"]))
			else:
				var q := (out["inv"] as Transform3D) * lf
				if absf(q.x) < 0.42 and q.z > -1.25:
					return xf * (seg * Vector3(0, HouseShell.FLOOR_Y, ft.x + 0.9))
				var g3 := seg * Vector3(0, 0, -0.95)
				goal = Vector2(g3.x, g3.z)
		elif me.distance_to(goal) < 0.9:
			return to
		var n := _step_to(r, me, goal)
		return xf * Vector3(n.x, lf.y, n.y)
	return to


func _own(L: Dictionary, p: Vector3) -> bool:
	if floor_of(L, p + Vector3(0, 0.1, 0)) >= 0:
		return true
	var l := (L["inv"] as Transform3D) * p
	for e: Dictionary in L["entries"]:
		if e["door"]:
			var q := (e["inv"] as Transform3D) * l
			if absf(q.x) < 0.85 and q.z > -0.5 and q.z < (e["foot"] as Vector2).x + 0.45 and absf(l.y) < 3.2:
				return true
	return false


func owns(p: Vector3) -> bool:
	for id: String in live:
		if _own(live[id], p):
			return true
	return false


## Đẩy người máy ra khỏi tường, đồ đạc, cánh cửa đang đóng.
func push_out(at: Vector3) -> Vector3:
	for id: String in live:
		var L: Dictionary = live[id]
		if not _own(L, at):
			continue
		var l := (L["inv"] as Transform3D) * at
		var R := Landing.BODY
		for e: Dictionary in L["entries"]:
			if not e["door"]:
				continue
			var q := (e["inv"] as Transform3D) * l
			if absf(q.y) < 2.0 and q.z > -0.24 - R and absf(q.x) < 0.9:
				# Trong khung cửa: không lệch vào má tường; cánh chưa mở thì chưa qua được.
				if q.z < 0.2 + R:
					q.x = clampf(q.x, -0.56 + R, 0.56 - R)
				if float(e["a"]) < 0.55 and absf(q.z + 0.08) < R + 0.06:
					q.z = -0.08 + (R + 0.06) * (1.0 if q.z > -0.08 else -1.0)
				l = (e["seg"] as Transform3D) * q
				return (L["xf"] as Transform3D) * l
		var h: Dictionary = L["h"]
		l.x = clampf(l.x, -float(h["W"]) * 0.5 + 0.2 + R, float(h["W"]) * 0.5 - 0.2 - R)
		l.z = clampf(l.z, -float(h["D"]) * 0.5 + 0.2 + R, float(h["D"]) * 0.5 - 0.2 - R)
		var f := floor_of(L, at + Vector3(0, 0.1, 0))
		var st := HouseKit.stair(h)
		if f < 0 or not st.is_empty() and l.x < float(st["x1"]) and l.x > float(st["x0"]) - 0.12 and l.z < float(st["z0"]) + 0.3 and l.z > float(st["z1"]) - 0.3:
			return (L["xf"] as Transform3D) * l
		for b: Rect2 in (L["rooms"][f] as HouseKit.Rm).blocks:
			var c := b.get_center()
			var push := Island._ob_push([1, c.x, c.y, b.size.x * 0.5, b.size.y * 0.5, 0.0], Vector2(l.x, l.z), R)
			l.x += push.x
			l.z += push.y
		return (L["xf"] as Transform3D) * l
	return at


## HomeCrowd hỏi: nguồn hoảng loạn có ở trong nhà này không.
func in_room(place: Dictionary, src: Vector3) -> bool:
	return live.has(place["home"]) and floor_of(live[place["home"]], src) >= 0


func move_crate(_e: Dictionary, _end: int, _put: bool) -> void:
	pass


# ---------- Đèn, ánh sáng ----------

func _lights(L: Dictionary) -> void:
	var main := true
	for r: HouseKit.Rm in L["rooms"]:
		for q: Dictionary in r.lights:
			var lt := OmniLight3D.new()
			lt.light_color = Color(1.0, 0.60, 0.29) if q["k"] == "lua" else Color(1.0, 0.75, 0.46)
			lt.omni_range = q["r"]
			lt.omni_attenuation = 1.3
			lt.light_energy = 0.0
			lt.light_specular = 0.3
			lt.light_cull_mask = HouseKit.LAYER
			lt.distance_fade_enabled = true
			lt.distance_fade_begin = 16.0
			lt.distance_fade_length = 8.0
			lt.shadow_bias = 0.06
			lt.position = q["p"]
			r.root.add_child(lt)
			(L["lamps"] as Array).append([lt, float(q["e"]), q["k"], (L["lamps"] as Array).size() * 1.9, main])
			main = false
		for fire: Vector3 in r.fires:
			var n := r.root.get_child_count()
			(world.get("north") as NorthTribe)._flame(r.root, fire, 0.30, 22.0)
			for i in range(n, r.root.get_child_count()):
				(L["flames"] as Array).append(r.root.get_child(i))
		var pr := ReflectionProbe.new()
		var tall := r.h + (HouseSkin._rise(int(r.home["W"])) - 0.6 if HouseKit._open_roof(r) else 0.0)
		pr.position = Vector3(0, tall * 0.5, 0)
		pr.size = Vector3(r.hx * 2.0 + 0.24, tall + 0.12, r.hz * 2.0 + 0.24)
		pr.interior = true
		pr.box_projection = true
		pr.enable_shadows = false
		pr.update_mode = ReflectionProbe.UPDATE_ONCE
		pr.max_distance = 12.0
		pr.intensity = 0.45
		if "blend_distance" in pr:
			pr.set("blend_distance", 0.04)
		pr.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		r.root.add_child(pr)
		(L["probes"] as Array).append(pr)


func _hour() -> float:
	return float(world.get("daynight").get("hour"))


## Đèn nến chỉ thắp khi trời tối mà trong nhà có người còn thức; đêm khuya lò còn than hồng.
func _day_light(L: Dictionary) -> void:
	var h := _hour()
	var day := smoothstep(5.2, 7.5, h) * (1.0 - smoothstep(17.3, 19.4, h))
	var up := awake(L)
	L["dark"] = 1.0 - day
	L["lit"] = up and day < 0.6
	for i in (L["probes"] as Array).size():
		var pr: ReflectionProbe = L["probes"][i]
		pr.ambient_color = Color(0.29, 0.31, 0.40).lerp(Color(0.66, 0.63, 0.58), day)
		pr.ambient_color_energy = lerpf(lerpf(0.32, 0.95, float(L.get("eye", 0.0))), 1.05 if not L["big"] else 1.5, day)
	for n: Node3D in L["flames"]:
		n.visible = L["lit"] or n is GPUParticles3D and up


func awake(L: Dictionary) -> bool:
	for cr: HomeCrowd in L["crowds"]:
		if cr.any_awake():
			return true
	return false


func _animate(L: Dictionary, _delta: float) -> void:
	L["lt"] = float(L.get("lt", 0.0)) - _delta
	# Mắt quen tối: vào nhà tối chừng hai giây thì nhìn ra đồ đạc; đứng ngoài phố thì trong nhà vẫn tối om.
	var eye0 := float(L.get("eye", 0.0))
	var eye := move_toward(eye0, 1.0 if here == L else 0.0, _delta * 0.5)
	L["eye"] = eye
	if float(L["lt"]) <= 0.0 or eye != eye0:
		L["lt"] = 1.0
		_day_light(L)
	var inside := here == L
	var up := bool(L["lit"])
	var hearth := up or float(L["dark"]) > 0.5 or awake(L)
	for q: Array in L["lamps"]:
		var lt: OmniLight3D = q[0]
		var lua: bool = q[2] == "lua"
		lt.visible = up or lua and hearth
		if not lt.visible:
			continue
		var ph := float(q[3])
		var fl := 1.0 + (0.14 if lua else 0.06) * sin(_t * 7.7 + ph) + (0.09 if lua else 0.05) * sin(_t * 13.1 + ph * 1.9)
		lt.light_energy = float(q[1]) * fl * (lerpf(0.45, 1.1, float(L["dark"])) if up or not lua else 0.35)
		lt.light_cull_mask = 0xFFFFF if inside else HouseKit.LAYER
		lt.shadow_enabled = inside and bool(q[4])


# ---------- Đồ trong nhà ----------

func _rob(L: Dictionary) -> Array:
	var rob: Dictionary = book()["rob"]
	var id := str(L["id"])
	if rob.has(id) and int(Game.day_count) - int(rob[id][0]) >= RESTOCK:
		rob.erase(id)
	return rob.get(id, [int(Game.day_count), [], []])


func _mark_rob(L: Dictionary, slot: int, i: int) -> void:
	var q := _rob(L)
	q[0] = int(Game.day_count)
	if not (q[slot] as Array).has(i):
		(q[slot] as Array).append(i)
	book()["rob"][str(L["id"])] = q


## Rải đồ: chọn món tới khi đủ tổng giá trị của mức sống, để lên bàn tủ hoặc giấu trong chỗ lục được.
func _stock(L: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(L["id"]) + "do")
	var rk := int(L["rank"])
	var got := _rob(L)
	for r: HouseKit.Rm in L["rooms"]:
		for t: Dictionary in r.tops:
			(L["tops"] as Array).append({"f": r.fl, "p": t["p"], "yaw": t["yaw"], "k": t["k"], "used": false})
		for q: Dictionary in r.holds:
			var i := (L["holds"] as Array).size()
			(L["holds"] as Array).append({"f": r.fl, "h": q, "items": [], "done": (got[2] as Array).has(i), "i": i})
	var holds: Array = L["holds"]
	var lux := 3 if L["big"] else rk          # hàng trong BUDGET, RARE, LEGEND, CHART
	var rest := float(BUDGET[lux]) * rng.randf_range(0.75, 1.25)
	var loot: Array = L["loot"]
	if not holds.is_empty():
		for k in 1 + lux / 2 + lux / 3:
			var n := rng.randi_range([3, 8, 18][rk], [8, 18, 40][rk])
			rest -= n
			_hide(L, rng, {"id": "tien", "n": n})
		if rng.randf() < [0.05, 0.25, 0.45][rk]:
			_hide(L, rng, {"id": "thu", "n": rng.randi() % LETTERS.size()})
		if rng.randf() < [0.04, 0.12, 0.10][rk]:
			_hide(L, rng, {"id": "khoa", "n": 0})
		if rng.randf() < CHART[lux]:
			_hide(L, rng, {"id": "ban_do", "n": 0})
	for turn in 34 if L["big"] else 22:
		var list: Array = []
		var sum := 0.0
		for id: String in ITEMS:
			var it: Dictionary = ITEMS[id]
			if not (it["r"] as Array).has(rk) or float(it["v"]) > rest * 1.15:
				continue
			# Còn nhiều ngân sách thì ưu tiên món quý, khỏi ra hai chục cái đĩa.
			var w := float(it["w"]) * clampf(float(it["v"]) / maxf(rest * 0.16, 4.0), 0.15, 2.0)
			list.append([id, w])
			sum += w
		if list.is_empty():
			break
		var x := rng.randf() * sum
		var id := str(list[-1][0])
		for q: Array in list:
			x -= float(q[1])
			if x <= 0.0:
				id = q[0]
				break
		var spots: Array = ITEMS[id]["at"]
		var free: Array = (L["tops"] as Array).filter(func(t: Dictionary) -> bool: return not t["used"] and spots.has(t["k"]))
		if not free.is_empty() and (rng.randf() < 0.62 or not spots.has("kin")):
			var t: Dictionary = free[rng.randi() % free.size()]
			t["used"] = true
			var q := {"id": id, "n": 1, "i": loot.size(), "f": t["f"], "p": t["p"], "node": null}
			loot.append(q)
			if not (got[1] as Array).has(q["i"]):
				q["node"] = _show_item(L, q, float(t["yaw"]))
		elif spots.has("kin") and not holds.is_empty():
			_hide(L, rng, {"id": id, "n": 1})
		else:
			rest -= 3.0
			continue
		rest -= float(ITEMS[id]["v"])
	_rare(L, lux, got[1])
	for q: Dictionary in holds:
		if q["done"]:
			_open_parts(q, 1.0)


## Đồ hiếm, huyền thoại: xếp sau cùng để không xê dịch số thứ tự các món thường (sổ trộm ghi theo số). Đổi theo từng đợt đồ mới.
func _rare(L: Dictionary, lux: int, got: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s hiem %d" % [L["id"], int(Game.day_count) / RESTOCK])
	var tiers: Array = []
	if rng.randf() < LEGEND[lux]:
		tiers.append(2)
	if rng.randf() < RARE[lux]:
		tiers.append(1)
		if lux == 3 and rng.randf() < 0.35:
			tiers.append(1)
	var used: Array = []
	for b: int in tiers:
		var ids: Array = ITEMS.keys().filter(func(k: String) -> bool: return int(ITEMS[k].get("b", 0)) == b and not used.has(k))
		var sum := 0.0
		for k: String in ids:
			sum += float(ITEMS[k]["w"])
		var x := rng.randf() * sum
		var id := str(ids[-1])
		for k: String in ids:
			x -= float(ITEMS[k]["w"])
			if x <= 0.0:
				id = k
				break
		used.append(id)
		var spots: Array = ITEMS[id]["at"]
		var free: Array = (L["tops"] as Array).filter(func(t: Dictionary) -> bool: return not t["used"] and spots.has(t["k"]))
		if not free.is_empty() and (rng.randf() < 0.5 or not spots.has("kin")):
			var t: Dictionary = free[rng.randi() % free.size()]
			t["used"] = true
			var q := {"id": id, "n": 1, "i": (L["loot"] as Array).size(), "f": t["f"], "p": t["p"], "node": null}
			(L["loot"] as Array).append(q)
			if not got.has(q["i"]):
				q["node"] = _show_item(L, q, float(t["yaw"]))
		elif not (L["holds"] as Array).is_empty():
			_hide(L, rng, {"id": id, "n": 1})


func _hide(L: Dictionary, rng: RandomNumberGenerator, q: Dictionary) -> void:
	var holds: Array = L["holds"]
	var best: Dictionary = {}
	var bs := -1.0
	for hd: Dictionary in holds:
		var s := rng.randf() + 0.25 * float(hd["h"]["tier"]) - 0.5 * (hd["items"] as Array).size()
		if s > bs or best.is_empty():
			bs = s
			best = hd
	q["i"] = (L["loot"] as Array).size()
	(L["loot"] as Array).append(q)
	(best["items"] as Array).append(q)


func _show_item(L: Dictionary, q: Dictionary, yaw: float) -> Node3D:
	var n := item_node(str(q["id"]))
	n.position = q["p"]
	n.rotation.y = yaw
	((L["rooms"][int(q["f"])] as HouseKit.Rm).root).add_child(n)
	return n


static var _item_mesh := {}


static func item_node(id: String) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.layers = 1 | HouseKit.LAYER
	mi.visibility_range_end = 14.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mdl := {"an": ["bread", 1.2], "coc": ["cup", 1.0], "dia": ["plate_china", 1.15], "binh": ["vase_blue", 0.72], "bat_bac": ["goblet", 0.8], "nen_bac": ["candle_three", 0.8], "dong_ho": ["watch", 1.6]}
	if mdl.has(id):
		mi.mesh = HouseKit.mesh(mdl[id][0])
		mi.scale = Vector3.ONE * float(mdl[id][1])
		if id in ["coc", "bat_bac", "nen_bac"]:
			mi.material_override = GeoKit.flat("am2_thiec", Color(0.50, 0.50, 0.48), 0.45, 0.8) if id == "coc" else GeoKit.flat("am2_bac", Color(0.86, 0.85, 0.81), 0.24, 1.0)
		return mi
	if not _item_mesh.has(id):
		var b := GeoKit.Batch.new()
		match id:
			"ruou":
				TownProps.put(b, GeoKit.flat("am2_chai", Color(0.05, 0.10, 0.05), 0.12), TownProps.lathe("am2_chai", [Vector2(0.0, 0.0), Vector2(0.045, 0.0), Vector2(0.048, 0.02), Vector2(0.047, 0.15), Vector2(0.030, 0.19), Vector2(0.015, 0.22), Vector2(0.014, 0.29), Vector2(0.017, 0.295), Vector2(0.0, 0.30)], 14), Transform3D())
				b.cyl(HallKit.mt("sack"), Vector3(0, 0.29, 0), Vector3(0, 0.312, 0), 0.011, 0.012, 8, true)
			"vai", "lua":
				var m := HallKit.mt("linen") if id == "vai" else GeoKit.flat("am2_lua", Color(0.52, 0.12, 0.20), 0.32)
				if id == "vai":
					for i in 3:
						b.box(m, Vector3(0.30 - 0.01 * i, 0.028, 0.21), Transform3D(Basis(Vector3.UP, 0.05 * i), Vector3(0, 0.014 + 0.028 * i, 0)), 0.01)
				else:
					b.cyl(m, Vector3(-0.17, 0.055, 0), Vector3(0.17, 0.055, 0), 0.055, 0.055, 14, true)
					b.cyl(HallKit.mt("wood"), Vector3(-0.20, 0.055, 0), Vector3(0.20, 0.055, 0), 0.012, 0.012, 8, true)
			"nu_trang":
				b.box(HallKit.mt("leather"), Vector3(0.17, 0.07, 0.12), Transform3D(Basis(), Vector3(0, 0.035, 0)), 0.008)
				b.box(HallKit.mt("velvet"), Vector3(0.155, 0.004, 0.105), Transform3D(Basis(), Vector3(0, 0.071, 0)), 0.0)
				b.box(HallKit.mt("leather"), Vector3(0.17, 0.10, 0.02), Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.115, -0.07)), 0.006)
				for i in 9:
					var a := TAU * i / 9.0
					b.cyl(GeoKit.flat("am2_ngoc", Color(0.92, 0.89, 0.82), 0.2), Vector3(cos(a) * 0.035 - 0.02, 0.073, sin(a) * 0.028), Vector3(cos(a) * 0.035 - 0.02, 0.083, sin(a) * 0.028), 0.006, 0.005, 6, true)
				b.cyl(HallKit.mt("gold"), Vector3(0.045, 0.073, 0.01), Vector3(0.045, 0.080, 0.01), 0.017, 0.017, 10, true)
			"tuong_dong", "ong_nhom", "ngoc_trai", "dong_ho_bien", "chen_vua", "vuong_mien", "kim_cuong":
				RareLoot.build(b, id)
			_:
				b.cyl(HallKit.mt("gold"), Vector3.ZERO, Vector3(0, 0.01, 0), 0.013, 0.013, 10, true)
		_item_mesh[id] = b.commit()
	mi.mesh = _item_mesh[id]
	return mi


func _open_parts(q: Dictionary, k: float) -> void:
	for p: Array in q["h"]["parts"]:
		var n := p[0] as Node3D
		if not is_instance_valid(n):
			continue
		var base: Transform3D = p[3]
		match str(p[1]):
			"door":
				n.transform = base * Transform3D(Basis(Vector3.UP, -signf(float(p[2])) * 1.75 * k), Vector3.ZERO)
			"lid":
				n.transform = base * Transform3D(Basis(Vector3.RIGHT, -1.45 * k), Vector3.ZERO)
			"drawer":
				n.transform = base.translated(Vector3(0, 0, (0.24 - 0.05 * fmod(base.origin.y * 7.0, 1.0)) * k))


# ---------- Người ở ----------

## Ai ở nhà lúc này: [{f, row}].
func _household(L: Dictionary) -> Array:
	if L["big"]:
		return _manor_folk(L)
	var id := str(L["id"])
	var q := absi(hash(id + "ho"))
	var h := _hour()
	var dq := float(absi(hash(id + "ngay%d" % int(Game.day_count))) % 1000) / 1000.0
	var night := h >= 21.5 or h < 6.0
	var rk := int(L["rank"])
	var adults := 1 + (1 if q % 10 < 6 else 0)
	var kid := (q / 10) % 10 < 4 and int(L["h"]["W"]) * int(L["h"]["D"]) >= 24
	var out: Array = []
	if night:
		if dq < 0.12:
			return []          # đi biển, đi xa
	elif h < 18.0:
		# Ban ngày người đi làm, đi chợ: hơn nửa số nhà vắng.
		if dq < 0.56:
			return []
		adults = 1
	elif dq < 0.25:
		return []              # tối ra quán
	var beds: Array = []
	for r: HouseKit.Rm in L["rooms"]:
		for b: Dictionary in r.beds:
			beds.append([r.fl, b])
	beds.reverse()             # ngủ trên lầu trước
	var folk: Variant = [Halls.FOLK, Halls.TRADER, Halls.COAT][rk]      # mã bộ đồ trong HumanOutfit
	for i in adults + (1 if kid else 0):
		var small := i == adults
		var row := {"job": "ngoi", "jobs": ["ngoi", "bep", "viet", "dung"] if not small else ["choi"], "fit": folk if not small else "villager", "seed": (q / 7 + i * 13) % 60, "fem": (q / 3 + i) % 2 if not small else -1,
			"kid": small, "brave": not small and (q / 100 + i) % 10 < 4}
		if night:
			if beds.is_empty():
				continue
			var b: Array = beds.pop_front()
			row["bed"] = b[1]
			out.append({"f": b[0], "row": row})
		else:
			var f := 0
			if int(L["h"]["floors"]) > 1 and (q / 17 + i) % 3 == 0:
				f = 1
			out.append({"f": f, "row": row})
	return out


## Dinh thự lúc nào cũng có người: hai lính tuần tầng trệt, một lính trên lầu, người giúp việc; đêm ông bà chủ ngủ trên lầu.
func _manor_folk(L: Dictionary) -> Array:
	var q := absi(hash(str(L["id"]) + "ho"))
	var h := _hour()
	var night := h >= 21.5 or h < 6.0
	var out: Array = []
	for i in 3:
		out.append({"f": i / 2, "row": {"job": "tuan", "jobs": ["tuan"], "fit": HumanOutfit.linh_o(L["isl"]), "seed": (q / 5 + i * 17) % 60, "fem": -1, "kid": false, "brave": true, "guard": true}})
	if not night:
		out.append({"f": 0, "row": {"job": "bep", "jobs": ["bep", "dung"], "fit": "villager", "seed": q % 60, "fem": 1, "kid": false, "brave": false}})
	var beds: Array = []
	for b: Dictionary in (L["rooms"][-1] as HouseKit.Rm).beds:
		beds.append(b)
	var busy := absi(hash(str(L["id"]) + "ngay%d" % int(Game.day_count))) % 10 < 5 and not night and h < 18.0
	for i in 2:
		var row := {"job": "ngoi", "jobs": ["ngoi", "viet", "dung"], "fit": Halls.COAT, "seed": (q / 7 + i * 13) % 60, "fem": i, "kid": false, "brave": i == 0 and q % 3 == 0}
		if night:
			if beds.is_empty():
				break
			row["bed"] = beds.pop_front()
			out.append({"f": int(L["h"]["floors"]) - 1, "row": row})
		elif not (busy and i == 0):
			out.append({"f": 1, "row": row})
	return out


func _people(J: Dictionary, L: Dictionary) -> void:
	J["crowd"] = []
	var by := {}
	for q: Dictionary in L.get("roster", _household(L)):
		if not by.has(q["f"]):
			by[q["f"]] = []
		(by[q["f"]] as Array).append(q["row"])
	for f: int in by:
		var cr := HomeCrowd.new()
		cr.name = "HomeCrowd"
		add_child(cr)
		var xf := (L["xf"] as Transform3D) * Transform3D(Basis(), Vector3(0, f * float(L["sto"]), 0))
		cr.home = L
		cr.fl = f
		cr.begin(world, self, {"id": "%s/%d" % [L["id"], f], "home": L["id"], "isl": L["isl"], "xf": xf, "inv": xf.affine_inverse()}, L["rooms"][f], (L["rooms"][f] as HouseKit.Rm).grid, by[f])
		(J["crowd"] as Array).append(cr)


# ---------- Tiếng động, đánh thức ----------

## Tiếng ồn tại p nghe được trong bán kính r: người ngủ thức, người ngoài phố ngoái lại, lính chạy tới xem nếu r lớn.
func noise(p: Vector3, r: float, wake := 1.0) -> void:
	for id: String in live:
		var L: Dictionary = live[id]
		for cr: HomeCrowd in L["crowds"]:
			cr.hear(p, r, wake)
	if r < 14.0:
		return
	for cr_v: Variant in world.get("crowds"):
		var cr := cr_v as Crowd
		if cr is HallCrowd or not cr.visible or not cr.ready_done:
			continue
		cr.call_guards(p, r * 1.6)
		for c_v: Variant in cr.people:
			if is_instance_valid(c_v) and (c_v as Crowd.Citizen).flee_t <= 0.0 and (c_v as Node3D).global_position.distance_to(p) < r:
				var z := c_v as Crowd.Citizen
				if z.kind in ["talker", "buyer", "sitter"]:
					_face(z, p)
				elif not z.homing:
					z.eye_at = p              # đang đi thì dừng lại ngoái nhìn (trước đây quay đầu rồi vẫn đi tiếp)
					z.eye_t = 2.6


func _face(n: Node3D, p: Vector3) -> void:
	var d := p - n.global_position
	if Vector2(d.x, d.z).length() > 0.2:
		create_tween().tween_property(n, "rotation:y", n.rotation.y + angle_difference(n.rotation.y, atan2(d.x, d.z)), 0.4)


# ---------- Bị thấy ----------

## Đang làm việc mờ ám mà người khác nhìn thấy là biết ngay: cạy, phá, trèo cửa sổ, ở trong nhà người ta.
func guilty() -> bool:
	return _crime > 0.0 or not here.is_empty()


var yard: Island = null            # đang đứng trong sân dinh thự của đảo này (_scan)
var _scold_t := -99.0                 # lính vừa quát đuổi ra khỏi sân lúc nào
var _alerted: Array = []           # lính dinh thự đã nhận mặt trong vụ này (mỗi người cộng thêm truy nã một lần)

const HEAT_MANOR := 2.0            # bị bắt gặp trong dinh thự: truy nã tăng gấp đôi nhà thường
const HEAT_GUARD := 0.35           # thêm cho mỗi lính dinh thự nhận mặt


## Chỉ mới lảng vảng trong sân, chưa cạy phá gì.
func _loiter() -> bool:
	return yard != null and here.is_empty() and _crime <= 0.0


static func _is_guard(c: Crowd.Citizen) -> bool:
	return c.kind == "guard" or c is HallCrowd.Clerk and bool((c as HallCrowd.Clerk).row.get("guard", false))


## Lính quát người lạ vào sân. Trả true nếu mới là lần nhắc, chưa bắt.
func _warned(c: Crowd.Citizen) -> bool:
	if _t - _scold_t < 5.0:
		return true
	if _t - _scold_t < 40.0:
		return false
	_scold_t = _t
	c.look_target = _ch
	Game.say(tr("“Đất tư! Bước ra ngoài ngay, không thì đừng trách.”"))
	return true


func _witness(dt: float) -> void:
	var loiter := _loiter()
	if not on_foot() or _ch.hidden or not guilty() and not loiter:
		if not _seen.is_empty():
			_seen.clear()
		return
	var p := _ch.global_position
	var eye := p + Vector3(0, 0.9 if _ch.crouching else 1.4, 0)
	var dark := float(here.get("dark", 0.0)) if not here.is_empty() and not bool(here.get("lit", false)) else smoothstep(19.0, 21.0, _hour()) + 1.0 - smoothstep(4.5, 6.0, _hour())
	var now := {}
	for cr_v: Variant in world.get("crowds"):
		var cr := cr_v as Crowd
		if not cr.visible or not cr.ready_done or loiter and not cr is ManorWatch:
			continue
		for c_v: Variant in cr.people:
			if not is_instance_valid(c_v):
				continue
			var c := c_v as Crowd.Citizen
			if c == unaware or c.dead or c.flee_t > 0.0 or not c.visible or c is HallCrowd.Clerk and ((c as HallCrowd.Clerk).ko_t > 0.0 or (c as HallCrowd.Clerk).state in ["ngu", "day"]):
				continue
			var d := c.global_position.distance_to(p)
			var far := 20.0 if _is_guard(c) else 14.0
			if d > far * lerpf(1.0, 0.55, clampf(dark, 0.0, 1.0)) or absf(c.global_position.y - p.y) > 6.0:
				continue
			var to := (p - c.global_position) * Vector3(1, 0, 1)
			if d > 1.6 and Vector3(sin(c.rotation.y), 0, cos(c.rotation.y)).dot(to.normalized()) < 0.15:
				continue
			if not bool(world.call("line_clear", c.global_position + Vector3(0, 1.55 * c.human.scale.y, 0), eye)):
				continue
			var k := clampf(1.9 - d / 7.0, 0.35, 1.9) * _ch.visibility() * lerpf(1.0, 0.6, clampf(dark, 0.0, 1.0)) * (1.35 if cr is HomeCrowd else 1.0)
			now[c] = float(_seen.get(c, 0.0)) + dt * k * 1.15
			if float(now[c]) >= 1.0 and loiter and _warned(c):
				now[c] = 0.3
			elif float(now[c]) >= 1.0:
				_seen = now
				caught(c, cr)
				return
	for c: Variant in _seen:
		if is_instance_valid(c) and not now.has(c) and float(_seen[c]) > dt:
			now[c] = float(_seen[c]) - dt * 0.5
	_seen = now


## Có người thấy: la lên, lên truy nã, lính gần đó kéo tới.
func caught(who: Node3D, cr: Crowd) -> void:
	var p := _ch.global_position
	var L := _near_home(p)
	log_.append(["thay", str(who.get("kind")), cr is HomeCrowd])
	_mark(who, 1.0, true)
	if _hot.is_empty() or str(_hot["id"]) != str(L.get("id", "")):
		var rich := yard != null or bool(L.get("big", false))
		_alerted.clear()
		world.call("_add_notoriety", HEAT_MANOR if rich and not _loiter() else 1.0, crime_why if crime_why != "" else tr("đột nhập dinh thự") if rich else tr("trộm nhà dân"))
		_hot = {"id": str(L.get("id", "")), "t": 45.0, "rich": rich}
	_hot["t"] = 45.0
	_seen.clear()
	var c := who as Crowd.Citizen
	if _is_guard(c):
		_known(c, cr)
		if cr is HomeCrowd:
			Game.say(tr("“Có kẻ đột nhập! Bắt lấy nó!”"))
	else:
		(world.get("civ") as Civilians)._scream([who])
		Game.say(tr("“Trộm! Có trộm! Lính đâu!”"))
		if cr is HomeCrowd:
			(cr as HomeCrowd).react(c as HallCrowd.Clerk, _ch)
		else:
			cr._flee(c, p, 7.0)
	for o_v: Variant in world.get("crowds"):
		var o := o_v as Crowd
		if not (o is HallCrowd) and o.visible and o.ready_done:
			o.call_guards(p, 60.0)
		elif o is HomeCrowd and (o as HomeCrowd).home == L and o.ready_done:
			# Lính cùng tầng nghe la là chạy tới.
			for g_v: Variant in o.people.duplicate():
				if is_instance_valid(g_v) and _is_guard(g_v) and g_v != who and absf((g_v as Node3D).global_position.y - p.y) < 1.8:
					_known(g_v, o)
	if lock != null:
		_stop_act()


## Một lính nhận mặt kẻ trộm: rút kiếm; lính dinh thự thì mỗi người thêm một phần truy nã.
func _known(c: Crowd.Citizen, cr: Crowd) -> void:
	if (cr is ManorWatch or cr is HomeCrowd) and not _alerted.has(c.get_instance_id()):
		_alerted.append(c.get_instance_id())
		if _alerted.size() > 1:
			world.call("_add_notoriety", HEAT_GUARD, tr("lính dinh thự nhận mặt"))
	if cr is HomeCrowd:
		(cr as HomeCrowd).guard_up(c as HallCrowd.Clerk, _ch)
	else:
		cr._turn_hostile(c, _ch)


func _near_home(p: Vector3) -> Dictionary:
	if not here.is_empty():
		return here
	var best := {}
	var bd := 5.0
	for id: String in live:
		var d := _gap((live[id]["inv"] as Transform3D) * p, live[id]["h"])
		if d < bd:
			bd = d
			best = live[id]
	return best


## Lính tới nơi mà thấy kẻ bị hô hoán thì xông vào.
func _hunt_step(dt: float) -> void:
	if _hot.is_empty():
		return
	_hot["t"] = float(_hot["t"]) - dt
	if float(_hot["t"]) <= 0.0 or Game.notoriety < 0.4:
		_hot = {}
		return
	if not on_foot() or _ch.hidden or _ch.blend > 0.9:
		return
	var eye := _ch.global_position + Vector3(0, 1.2, 0)
	for cr_v: Variant in world.get("crowds"):
		var cr := cr_v as Crowd
		if cr is HallCrowd and not cr is HomeCrowd or not cr.visible or not cr.ready_done:
			continue
		for c_v: Variant in cr.people.duplicate():
			if is_instance_valid(c_v) and _is_guard(c_v) and (c_v as Node3D).global_position.distance_to(eye) < 16.0 \
					and bool(world.call("line_clear", (c_v as Node3D).global_position + Vector3(0, 1.6, 0), eye)):
				_known(c_v, cr)


func _mark(who: Node3D, k: float, hot := false) -> void:
	var l: Label3D = _marks.get(who)
	if l == null or not is_instance_valid(l):
		l = Label3D.new()
		l.font = UIStyle.font("bold")
		l.font_size = 64
		l.pixel_size = 0.0042
		l.outline_size = 14
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = false
		who.add_child(l)
		l.position.y = 2.05 * (who.get("human") as Node3D).scale.y
		_marks[who] = l
	l.text = "!" if hot else "?"
	l.modulate = Color(1.0, 0.28, 0.2) if hot else Color(1.0, 0.88, 0.35, clampf(k * 1.6, 0.25, 1.0))
	l.set_meta("till", _t + (2.5 if hot else 0.4))
	l.set_meta("hot", hot)


func _step_marks() -> void:
	_hunt_t -= get_process_delta_time()
	if _hunt_t <= 0.0:
		_hunt_t = 0.4
		_hunt_step(0.4)
	for c: Variant in _seen:
		if is_instance_valid(c) and float(_seen[c]) > 0.12 and not (_marks.has(c) and is_instance_valid(_marks[c]) and bool((_marks[c] as Node).get_meta("hot"))):
			_mark(c, _seen[c])
	for c: Variant in _marks.keys():
		if not is_instance_valid(c) or not is_instance_valid(_marks[c]):
			_marks.erase(c)
		elif float((_marks[c] as Node).get_meta("till")) < _t:
			(_marks[c] as Node).queue_free()
			_marks.erase(c)


var _hunt_t := 0.0


# ---------- Việc của người chơi ----------

## Đang bận tay (cạy khoá, lục đồ, trèo cửa sổ): world.ui_blocked() khoá phím đi lại.
func busy() -> bool:
	return not _act.is_empty()


## Dáng quỳ một gối trước ổ khoá, hai tay hai que (HandDeed "cay"). `lock_at`: ổ khoá (toạ độ thế giới), `sweep`: que nghiêng
## -1..1, `turn`: ổ đã xoay 0..1. Gọi mỗi khung hình khi đang cạy; on = false: bỏ dở, còn đã mở được thì tay xoay nốt rồi tự
## đứng dậy. Không diễn được (kịch bản thử, chỗ đứng bị vướng) thì dùng hoạt cảnh quỳ có sẵn.
func kneel_pick(ch: PlayerCharacter, on: bool, lock_at := Vector3.ZERO, sweep := 0.0, turn := 0.0) -> void:
	var deed := ch.deed
	if not on:
		if deed.on and deed.kind == "cay" and deed.progress < 1.0:
			deed.stop()
		if ch.work_anim == HandDeed.KNEEL:
			ch.work_anim = ""
		return
	if not deed.on and not _act.has("tay"):
		_act["tay"] = true
		if not HandDeed.instant:
			ch.work_anim = ""
			var out: Vector3 = _act.get("normal", ch.global_position - lock_at)
			if deed.pick_lock(lock_at, Vector3(out.x, 0, out.z).normalized(), 1e6):
				deed.rate = 0.0
	if deed.on:
		deed.twist = sweep * 0.30 + turn * 0.35
	elif ch.work_anim == "" and not (deed.progress >= 1.0 and deed.kind == "cay"):
		ch.work_anim = HandDeed.KNEEL


## Bắt đầu một việc mất `dur` giây tại chỗ, quay mặt về `at`.
func _begin(L: Dictionary, kind: String, dur: float, anim: String, at: Vector3, done: Callable, extra := {}) -> void:
	_act = {"L": L, "kind": kind, "t": 0.0, "dur": dur, "at": at, "done": done, "from": _ch.global_position, "hp": _ch.hp}
	_act.merge(extra)
	_ch.armed = false
	_ch.aiming = false
	_ch.velocity = Vector3.ZERO
	if anim != "":
		_ch.work_anim = anim
		_ch.human.restart(anim, 0.15)


## AT2.9: đang phá / cạy / nậy cửa mà lính đứng gần đó thì nó nghe thấy, tới ngăn: việc bị cắt ngang, lên truy nã. Phá cửa ồn
## nên lính ở xa hơn cũng biết; cạy khoá êm, phải sát bên mới nghe. Trả true nếu vừa bị ngăn.
const STOP_R := {"pha": 16.0, "cay": 6.0, "nay": 7.0}
var _stop_t := 0.0


func _guard_stop(a: Dictionary, delta: float) -> bool:
	var r := float(STOP_R.get(str(a["kind"]), 0.0))
	if r <= 0.0 or _ch.hidden:
		return false
	var p := _ch.global_position
	for cr_v: Variant in world.get("crowds"):
		var cr := cr_v as Crowd
		if not cr.visible or not cr.ready_done:
			continue
		for c_v: Variant in cr.people:
			if not is_instance_valid(c_v) or not _is_guard(c_v):
				continue
			var c := c_v as Crowd.Citizen
			if c == unaware or c.dead or not c.visible or c is HallCrowd.Clerk and ((c as HallCrowd.Clerk).ko_t > 0.0 or (c as HallCrowd.Clerk).state in ["ngu", "day"]):
				continue
			if c.global_position.distance_to(p) > r or absf(c.global_position.y - p.y) > 2.5 \
					or not bool(world.call("line_clear", c.global_position + Vector3(0, 1.55, 0), p + Vector3(0, 1.2, 0))):
				continue
			if _stop_t <= 0.0:
				_face(c, p)               # quay lại nhìn trước khi quát
			_stop_t += delta
			if _stop_t < 0.7:
				return false
			_stop_t = 0.0
			_stop_act()
			Game.say(tr("“Dừng tay! Tránh xa cái cửa đó ra!”"))
			log_.append(["ngan", a["kind"]])
			caught(c, cr)
			return true
	_stop_t = 0.0
	return false


func _stop_act() -> void:
	var a := _act
	_act = {}
	if lock != null:
		lock.queue_free()
		lock = null
	if _ch == null or not is_instance_valid(_ch):
		return
	kneel_pick(_ch, false)
	_ch.work_anim = ""
	if str(a.get("kind", "")) == "treo" and _ch.level == "mantle":
		_ch._mantle = {"from": _ch.global_position, "to": _ch.global_position, "t": 1.0, "space": "world", "then": "land"}


func _step_act(delta: float) -> void:
	if _act.is_empty():
		return
	var a := _act
	# Chết, bị đánh, bị dời đi chỗ khác, rời bờ: bỏ dở.
	if not on_foot() or int(world.get("mode")) != 1 or _ch.hp < float(a["hp"]) - 0.5 or str(world.get("hud").get("modal")) != "" and lock != null \
			or a["kind"] != "treo" and _ch.global_position.distance_to(a["from"]) > 1.6:
		_stop_act()
		return
	a["t"] = float(a["t"]) + delta
	var t := float(a["t"])
	if a["kind"] == "treo":
		_step_climb(a, t)
		return
	if _guard_stop(a, delta):
		return
	var to := (a["at"] as Vector3) - _ch.global_position
	if _ch.deed.on:
		pass                      # HandDeed tự lo chỗ đứng và hướng mặt
	elif Vector2(to.x, to.z).length() > 0.1:
		_ch.yaw = lerp_angle(_ch.yaw, atan2(to.x, to.z), 1.0 - exp(-9.0 * delta))
	if a.has("slide") and not _ch.deed.on:
		# Nhích vào đúng chỗ đứng (dưới nửa mét), không nhảy cóc.
		var g: Vector3 = a["slide"]
		var d := Vector3(g.x - _ch.global_position.x, 0, g.z - _ch.global_position.z)
		if d.length() > 0.03 and t < 0.8:
			_ch.move_and_collide(d.limit_length(delta * 1.4))
	if a.has("tick"):
		(a["tick"] as Callable).call(a, t, delta)
		if _act != a:
			return
	if t >= float(a["dur"]):
		var c: Callable = a["done"]
		_stop_act()
		c.call()


func _input(event: InputEvent) -> void:
	if world == null or _ch == null or not is_instance_valid(_ch):
		return
	var hud: Node = world.get("hud")
	if lock != null:
		if event is InputEventMouseMotion:
			lock.sweep((event as InputEventMouseMotion).relative.x * 0.0042)
		elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			lock.holding = event.is_pressed()
		elif event.is_action_pressed("interact") or event.is_action_pressed("pause"):
			_stop_act()
		elif not (event is InputEventKey):
			return
		get_viewport().set_input_as_handled()
		return
	if _act.is_empty() and event.is_action_pressed("plant") and str(hud.get("modal")) == "" and on_foot():
		var q := _bash_target()
		if not q.is_empty():
			get_viewport().set_input_as_handled()
			bash(q["L"], q["e"])


## Cửa đang khoá ngay trước mặt (phím G).
func _bash_target() -> Dictionary:
	for id: String in live:
		var L: Dictionary = live[id]
		if float(L["d"]) > 2.5 or L == here:
			continue
		for e: Dictionary in L["entries"]:
			if e["door"] and e["st"] == "khoa" and _door_dist(L, e, _ch.global_position) < 1.5:
				return {"L": L, "e": e}
	return {}


func _door_dist(L: Dictionary, e: Dictionary, p: Vector3) -> float:
	var q := (e["inv"] as Transform3D) * ((L["inv"] as Transform3D) * p)
	if q.y < -1.6 or q.y > 1.4:
		return 99.0
	return Vector2(maxf(absf(q.x) - 0.35, 0.0), q.z).length()


func foot_options(p: Vector3) -> Array:
	var out: Array = []
	if busy():
		return out
	for id: String in live:
		var L: Dictionary = live[id]
		if float(L["d"]) > 4.0:
			continue
		var f := floor_of(L, p + Vector3(0, 0.1, 0))
		for e: Dictionary in L["entries"]:
			if e["door"]:
				var d := _door_dist(L, e, p)
				if d > 1.5 or e["st"] == "pha" or f > 0:
					continue
				if float(e["want"]) > 0.5:
					out.append([d + 0.8, 2.3, _opt(tr("[F] Khép cửa"), set_entry.bind(L, e, false))])
				elif f == 0 or e["st"] == "mo":
					out.append([d, 1.5, _opt(tr("[F] Mở cửa"), _open_door.bind(L, e))])
				else:
					out.append([d, 1.5, _opt(tr("[F] Cạy khoá  ·  [G] Phá cửa"), pick.bind(L, e))])
			elif e["k"] == "so" and f <= 0:
				var q := (e["inv"] as Transform3D) * ((L["inv"] as Transform3D) * p)
				var d := Vector2(maxf(absf(q.x) - 0.3, 0.0), q.z).length()
				if d > 1.35 or q.y < -1.4 or q.y > 1.2 or (f == 0) != (q.z < 0.0):
					continue
				if f == 0:
					out.append([d + 0.3, 1.65, _opt(tr("[F] Trèo ra cửa sổ"), climb.bind(L, e, false))])
				elif e["st"] == "chot":
					out.append([d, 1.35, _opt(tr("[F] Nậy then cửa sổ"), pry.bind(L, e))])
				else:
					out.append([d, 1.35, _opt(tr("[F] Trèo vào cửa sổ"), climb.bind(L, e, true))])
		if f < 0:
			continue
		var l := (L["inv"] as Transform3D) * p - Vector3(0, f * float(L["sto"]), 0)
		for q: Dictionary in L["holds"]:
			if q["done"] or int(q["f"]) != f:
				continue
			var hd: Dictionary = q["h"]
			var d := minf(l.distance_to(hd["p"]), Vector2(l.x - (hd["at"] as Vector3).x, l.z - (hd["at"] as Vector3).z).length() - 0.35)
			if d < 0.95:
				var what := tr(str(HOLD_NAME[hd["kind"]]))
				out.append([d + 0.25, 1.2, _opt((tr("[F] Cạy %s") if _hard(L, q) else tr("[F] Lục %s")) % what, search.bind(L, q))])
		for q: Dictionary in L["loot"]:
			if q.get("node") == null or int(q["f"]) != f:
				continue
			var d := Vector2(l.x - (q["p"] as Vector3).x, l.z - (q["p"] as Vector3).z).length()
			if d < 1.15:
				out.append([d, 1.15, _opt(tr("[F] Lấy %s") % tr(str(ITEMS[q["id"]]["name"])).to_lower(), grab.bind(L, q))])
	return out


## Đang bám thang bên hông: trèo vào cửa sổ lầu (world gọi khi ch.level == "wall").
func wall_options(p: Vector3) -> Array:
	var out: Array = []
	if busy():
		return out
	for id: String in live:
		var L: Dictionary = live[id]
		var e := entry(L, "so_tren")
		if e.is_empty() or float(L["d"]) > 2.0:
			continue
		var q := (e["inv"] as Transform3D) * ((L["inv"] as Transform3D) * p)
		if absf(q.x) < 1.6 and q.z > 0.0 and q.z < 1.3 and q.y > -0.6 and q.y < 1.9:
			out.append([0.0, 2.0, _opt(tr("[F] Nậy then cửa sổ"), pry.bind(L, e)) if e["st"] == "chot" else _opt(tr("[F] Trèo vào cửa sổ"), climb.bind(L, e, true))])
	return out


func _opt(text: String, c: Callable) -> Dictionary:
	return {"type": "act", "text": text, "call": c}


func _open_door(L: Dictionary, e: Dictionary) -> void:
	set_entry(L, e, true)
	if e["st"] == "khoa":
		e["st"] = "mo"           # rút then từ bên trong
		book()["open"][_key(L, e["k"])] = int(Game.day_count)


# ---------- Cạy, phá, nậy ----------

func pick(L: Dictionary, e: Dictionary) -> void:
	_pick_at(L, _ep(L, e, 0.40, 0.0, 1.0), int(e["lv"]), _ep(L, e, 0.30, 0.62), func() -> void:
		e["st"] = "mo"
		book()["open"][_key(L, e["k"])] = int(Game.day_count)
		log_.append(["cay", e["k"]])
		set_entry(L, e, true))


func _pick_at(L: Dictionary, at: Vector3, lv: int, stand: Vector3, done: Callable) -> void:
	if int(book()["picks"]) <= 0:
		Game.say(tr("Hết que cạy. Chợ ở cảng có bán."))
		return
	_begin(L, "cay", 1e9, HandDeed.KNEEL if HandDeed.instant else "", at, done, {"slide": stand, "normal": stand - at, "tick": _pick_tick})
	Sfx.play("lock_pick", at, -4.0)
	lock = Lockpick.new()
	lock.picks_left = func() -> int: return int(book()["picks"])
	lock.start(lv, hash(str(L["id"]) + str(int(Game.day_count))) + Time.get_ticks_msec())
	lock.pick_broken.connect(func() -> void:
		book()["picks"] = maxi(0, int(book()["picks"]) - 1)
		log_.append(["gay"])
		noise(_ch.global_position, 3.0, 0.25)
		for cr: Variant in world.get("crowds"):
			if not cr is HallCrowd and (cr as Crowd).visible and (cr as Crowd).ready_done:
				(cr as Crowd).call_guards(_ch.global_position, 10.0))      # que gãy kêu khẽ: chỉ lính sát đó nghe
	lock.done.connect(func(ok: bool) -> void:
		if not ok:
			Game.say(tr("Que cạy cuối cùng đã gãy."))
			_stop_act.call_deferred()
		elif not _act.is_empty():
			_ch.deed.progress = 1.0          # tay xoay nốt ổ khoá rồi đứng dậy
			_act["dur"] = float(_act["t"]) + (0.25 if HandDeed.instant else 0.6))
	(world.get("hud") as Node).add_child(lock)


func _pick_tick(a: Dictionary, _tt: float, _d: float) -> void:
	_crime = 0.5
	if lock != null:
		kneel_pick(_ch, true, a["at"], lock.angle / Lockpick.SWEEP, lock.turn)


func _axe() -> bool:
	return str(Game.melee) == "riu"


## Phá cửa: nhanh mà cả phố nghe. Rìu bổ hai ba nhát, vai thì phải húc nhiều hơn.
func bash(L: Dictionary, e: Dictionary) -> void:
	var at := _ep(L, e, 0.0, 0.0, 1.1)
	_begin(L, "pha", 0.95, "u2/TreeChopping" if _axe() else "Push", at, func() -> void:
		if e["st"] != "khoa":
			return
		e["hits"] = int(e["hits"]) + 1
		var need := 2 + int(e["lv"]) / 2 + (0 if _axe() else 1)
		log_.append(["huc", e["hits"], need])
		if int(e["hits"]) < need:
			return
		e["st"] = "pha"
		e["want"] = 0.7
		e["a"] = 0.25
		book()["broken"][_key(L, e["k"])] = int(Game.day_count)
		Sfx.play("wood_break", at, 2.0)
		FX.impact(world, at, (L["xf"] as Transform3D).basis * (e["seg"] as Transform3D).basis * Vector3(0, 0, 1))
		noise(at, 34.0, 2.0), {"slide": _ep(L, e, 0.0, 0.60), "tick": func(a: Dictionary, t: float, _d: float) -> void:
			_crime = 1.5
			if t > 0.5 and not a.has("bum"):
				a["bum"] = true
				Sfx.play("wood_break" if _axe() else "door_ram", at, 0.0, 0.85)
				FX.kick(-0.02, 0.01)
				noise(at, 26.0, 1.2)})


func pry(L: Dictionary, e: Dictionary) -> void:
	var at := _ep(L, e, 0.0, 0.0, 1.6)
	var wall := _ch.level == "wall"
	_begin(L, "nay", 2.3, "" if wall else "Interact", at, func() -> void:
		e["st"] = "he"
		e["want"] = 0.16
		book()["open"][_key(L, e["k"])] = int(Game.day_count)
		Sfx.play("creak", at, -12.0, 1.4)
		noise(at, 4.0, 0.3)
		log_.append(["nay", e["k"]]), {"tick": func(a: Dictionary, t: float, _d: float) -> void:
			_crime = 0.5
			if int(t / 0.6) > int(a.get("n", 0)):
				a["n"] = int(t / 0.6)
				Sfx.play("lock_pick", at, -4.0, 0.85)
				if not wall:
					_ch.human.restart("Interact", 0.1)})


# ---------- Trèo cửa sổ ----------

func climb(L: Dictionary, e: Dictionary, into: bool) -> void:
	set_entry(L, e, true)
	var s := 1.0 if into else -1.0
	var a := _ch.global_position
	var out_y := -HouseShell.FLOOR_Y
	var b := _ep(L, e, 0.0, -s * 0.66)
	if not into:
		b = _ep(L, e, 0.0, 0.78)
		var isl: Island = L["isl"]
		b.y = isl.global_position.y + isl.height_local(b.x - isl.global_position.x, b.z - isl.global_position.z)
		b.y = maxf(b.y, (L["xf"] as Transform3D).origin.y + out_y - 3.0)
	_begin(L, "treo", 1.5, "", b, func() -> void: pass, {"a": a, "b": b, "m0": _ep(L, e, 0.0, s * 0.36, 0.52), "m1": _ep(L, e, 0.0, -s * 0.30, 0.52)})
	_ch._start_mantle(a, a, "world", "land")
	_ch.yaw = atan2(b.x - _ch.global_position.x, b.z - _ch.global_position.z)
	var fw := ((L["xf"] as Transform3D).basis * (e["seg"] as Transform3D).basis) * Vector3(0, 0, -s)
	_ch.yaw = atan2(fw.x, fw.z)
	_crime = 1.0
	noise(b, 3.0, 0.2)


## Đường người trèo: đu lên bệ, khom qua khung, thả chân xuống trong nhà.
func _step_climb(a: Dictionary, t: float) -> void:
	_crime = 0.6
	var k := clampf(t / float(a["dur"]), 0.0, 1.0)
	var p: Vector3
	var A: Vector3 = a["a"]
	var m0: Vector3 = a["m0"]
	var m1: Vector3 = a["m1"]
	var B: Vector3 = a["b"]
	if k < 0.45:
		var u := k / 0.45
		p = A.lerp(m0, smoothstep(0.3, 1.0, u))
		p.y = lerpf(A.y, m0.y, smoothstep(0.0, 0.9, u))
	elif k < 0.72:
		p = m0.lerp(m1, smoothstep(0.0, 1.0, (k - 0.45) / 0.27))
	else:
		var u := (k - 0.72) / 0.28
		p = m1.lerp(B, smoothstep(0.0, 0.7, u))
		p.y = lerpf(m1.y, B.y, smoothstep(0.1, 1.0, u))
	if k >= 1.0:
		_act = {}
		_ch._mantle = {"from": B, "to": B - Vector3(0, 0.05, 0), "t": 1.0, "space": "world", "then": "land"}
		log_.append(["treo", snappedf(B.y, 0.01)])
		return
	var pose := smoothstep(0.0, 0.45, k) * 0.62 + 0.36 * smoothstep(0.72, 1.0, k)
	_ch._mantle = {"from": p, "to": p - Vector3(0, 0.05, 0), "t": pose, "space": "world", "then": "land"}


# ---------- Lấy đồ ----------

func _hard(L: Dictionary, q: Dictionary) -> bool:
	return q["h"]["kind"] == "ruong_sat" and not q.has("mo") and int(book()["open"].get(_key(L, "ruong%d" % int(q["i"])), -99)) != int(Game.day_count)


func search(L: Dictionary, q: Dictionary) -> void:
	var hd: Dictionary = q["h"]
	var fx := (L["xf"] as Transform3D) * Transform3D(Basis(), Vector3(0, int(q["f"]) * float(L["sto"]), 0))
	var at := fx * (hd["at"] as Vector3)
	var stand := fx * (hd["p"] as Vector3)
	if _hard(L, q):
		_pick_at(L, at, 3, stand, func() -> void:
			q["mo"] = true
			search(L, q))
		return
	var low: bool = (hd["at"] as Vector3).y < 0.75
	_begin(L, "luc", 1.7 if hd["kind"] != "tu" else 2.0, "u2/Chest_Open" if low else "Interact", at, _found.bind(L, q), {"slide": stand, "tick": func(a: Dictionary, t: float, _d: float) -> void:
		if not a.has("mo") and t > 0.3:
			a["mo"] = true
			Sfx.play("chest_open" if str(hd["kind"]).begins_with("ruong") else "drawer", at, -8.0, 1.1)
			noise(at, 3.5, 0.22)
		_open_parts(q, smoothstep(0.3, 1.0, t))})


func _found(L: Dictionary, q: Dictionary) -> void:
	var got := _rob(L)
	var n := 0
	var full := false
	for it: Dictionary in q["items"]:
		if (got[1] as Array).has(it["i"]):
			continue
		if _take(L, it):
			n += 1
		else:
			full = true
	if not full:      # bao đầy thì món còn nằm lại, lúc khác quay lại lục tiếp
		q["done"] = true
		_mark_rob(L, 2, int(q["i"]))
	log_.append(["luc", q["h"]["kind"], n])
	if n == 0 and not full:
		Game.say(tr("Trống trơn."))


func grab(L: Dictionary, q: Dictionary) -> void:
	var at := (L["xf"] as Transform3D) * ((q["p"] as Vector3) + Vector3(0, int(q["f"]) * float(L["sto"]), 0))
	_begin(L, "lay", 0.62, "PickUp_Table" if (q["p"] as Vector3).y < 1.2 else "Interact", at, func() -> void:
		if q.get("node") != null and is_instance_valid(q["node"]) and _take(L, q):
			(q["node"] as Node).queue_free()
			q["node"] = null)


func _take(L: Dictionary, q: Dictionary) -> bool:
	var id := str(q["id"])
	if ITEMS.has(id) and (book()["sack"] as Array).size() >= SACK_MAX:
		Game.say(tr("Bao đồ đã đầy. Đem ra chợ ở cảng bán bớt."))
		return false
	_mark_rob(L, 1, int(q["i"]))
	Sfx.play("coin" if id == "tien" else "climb", _ch.global_position, -12.0, 1.2)
	match id:
		"tien":
			Game.add_gold(int(q["n"]))
			Game.say(tr("Tiền lẻ: +%d vàng") % int(q["n"]))
		"thu":
			(world.get("hud") as HUD).show_dialogue(tr(str(EXTRA["thu"])), [tr(str(LETTERS[int(q["n"])]))] + _tip(L, false))
		"khoa":
			(world.get("hud") as HUD).show_dialogue(tr(str(EXTRA["khoa"])), _tip(L, true))
		"ban_do":
			var tin := Charts.learn(world, "nha_giau" if L["big"] else "nha")
			Game.say(tin if tin != "" else tr("Tờ giấy cũ nhoè hết chữ."))
		_:
			(book()["sack"] as Array).append([id, str((L["isl"] as Island).def.get("id", ""))])
			var b := int(ITEMS[id].get("b", 0))
			if b > 0:
				Sfx.play("rare_loot")
				Game.say((tr("Đồ huyền thoại: %s, đáng %d vàng. %s") if b == 2 else tr("Đồ hiếm: %s, đáng %d vàng. %s")) % [tr(str(ITEMS[id]["name"])), int(ITEMS[id]["v"]), tr(str(ITEMS[id]["d"]))])
			else:
				Game.say(tr("Lấy được: %s") % tr(str(ITEMS[id]["name"])))
	log_.append(["lay", id])
	return true


## AT3.5: manh mối chỉ nhà nào thì đánh dấu đúng cái cửa đó: bản đồ tròn, la bàn, hải đồ và nhãn nổi ngay chỗ cửa.
func _add_clue(isl: Island, h: Dictionary, k: String, key: bool) -> void:
	var at := frame_of(isl, h).origin
	for q: Array in HouseShell.plan(h["W"], h["D"], h["floors"], h["brick"], h["variant"], h["city"]):
		if str(q[5]) == k:
			at = frame_of(isl, h) * (HouseShell.seg_xf(h["W"], h["D"], q).origin - Vector3(0, HouseShell.FLOOR_Y, 0))
	var list: Array = book()["clues"]
	for c: Dictionary in list.duplicate():
		if str(c["id"]) == str(h["id"]):
			list.erase(c)
	list.append({"id": str(h["id"]), "x": at.x, "y": at.y, "z": at.z, "day": int(Game.day_count) + 1, "key": key})


## Các manh mối còn dùng được: [{pos, text, id}]. Quá ngày hoặc đã vào nhà đó thì bỏ.
static func clues() -> Array:
	var list: Array = book()["clues"]
	for c: Dictionary in list.duplicate():
		if int(Game.day_count) > int(c["day"]) or book()["rob"].has(c["id"]):
			list.erase(c)
	return list.map(func(c: Dictionary) -> Dictionary: return {"id": c["id"], "pos": Vector3(float(c["x"]), float(c["y"]), float(c["z"])),
		"text": Loc.t("Cửa mở được bằng chìa") if bool(c.get("key", false)) else Loc.t("Cửa không khoá")})


## Thư hoặc chìa khoá chỉ sang một căn khác: căn đó không khoá trong hai ngày.
func _tip(L: Dictionary, key: bool) -> Array:
	var isl: Island = L["isl"]
	var best := {}
	var bs := -1e9
	for h: Dictionary in isl.homes:
		var d := (h["at"] as Vector3).distance_to(L["h"]["at"])
		if h == L["h"] or not usable(h) or d > 90.0 or book()["rob"].has(h["id"]):
			continue
		var s := HouseKit.rank(h) * 40.0 - d
		if s > bs:
			bs = s
			best = h
	if best.is_empty():
		return [tr("Không ghi gì thêm.")]
	var k := "truoc"
	for q: Array in HouseShell.plan(best["W"], best["D"], best["floors"], best["brick"], best["variant"], best["city"]):
		if not key and q[5] in ["sau", "so"]:
			k = q[5]
	book()["open"][str(best["id"]) + ":" + k] = int(Game.day_count) + 1
	_add_clue(isl, best, k, key)
	var to := (best["at"] as Vector3) - (L["h"]["at"] as Vector3)
	var dir := ["Bắc", "Đông Bắc", "Đông", "Đông Nam", "Nam", "Tây Nam", "Tây", "Tây Bắc"][posmod(int(roundf(atan2(to.x, -to.z) / (PI / 4.0))), 8)] as String
	var n := int(roundf(to.length() / 0.75))
	if key:
		return [tr("Chìa khoá cửa trước của một căn nhà cách đây chừng %d bước về hướng %s.") % [n, tr(dir)]]
	return [tr("Nhà cách đây chừng %d bước về hướng %s: phía sau không cài then, tới hết ngày mai.") % [n, tr(dir)]]


# ---------- Bán ở cảng ----------

static func price(item: String, from: String, port: String) -> int:
	return maxi(1, int(roundf(float(ITEMS[item]["v"]) * (TOWN_CUT if from == port else 1.0))))


static func sack_value(port: String) -> int:
	var n := 0
	for q: Array in book()["sack"]:
		n += price(q[0], q[1], port)
	return n


static func sell(port: String, item := "") -> int:
	var n := 0
	var keep: Array = []
	for q: Array in book()["sack"]:
		if item == "" or q[0] == item:
			n += price(q[0], q[1], port)
		else:
			keep.append(q)
	book()["sack"] = keep
	Game.add_gold(n)
	return n
