class_name Charts
extends RefCounted
## AQ5: nơi bí mật trên hải đồ (kho báu chôn, tàu đắm, di tích, hang buôn lậu) và chuyện người chơi biết tới chúng từ đâu.
##
## Mỗi nơi có một trong bốn trạng thái: UNKNOWN chưa biết, HEARD nghe tin (khoanh vùng trên hải đồ), FOUND đã tới,
## DONE đã lấy hết đồ. Tàu đắm, di tích, đền tuyết, đền trong núi, hang: tới / xong đọc từ cờ sẵn có của chúng
## (Game.wrecks, Game.ruins, Game.frost, Game.places, Game.chests_opened). Phần riêng của file này nằm trong Game.charts:
##   heard  id -> {src, day, late}   manh mối đã có; late = tới sau khi đã xong nơi đó ("đã giải")
##   dug    id -> ngày               kho báu đã đào
##   found  [id]                     kho / hang tình cờ thấy dấu
##   extra  id -> {isl, x, z}        kho chôn thêm (ghép đủ mảnh lúc đã biết hết kho có sẵn, kho của save cũ)
## Không cần manh mối vẫn đào, vẫn khám phá được: dấu ngoài đời do scripts/chart_keeper.gd bày.

enum { UNKNOWN, HEARD, FOUND, DONE }

## Nguồn tin -> tỉ lệ hạng 1, 2, 3 và tỉ lệ kho / tàu đắm / di tích.
const SOURCES := {
	"nha": {"rank": [70, 28, 2], "kind": {"kho": 55, "dam": 25, "co": 20}},
	"nha_giau": {"rank": [10, 45, 45], "kind": {"kho": 50, "dam": 20, "co": 30}},
	"tau": {"rank": [45, 45, 10], "kind": {"kho": 35, "dam": 45, "co": 20}},
	"thuyen_truong": {"rank": [5, 35, 60], "kind": {"kho": 40, "dam": 35, "co": 25}},
}
const LATE_CHANCE := 0.3        # mỗi lần có tin mới: có khi lẫn cả tin về một nơi mình đã tự xong
const NEAR := 3500.0            # cách cảng nhà dưới chừng này: hạng 1
const FAR := 7500.0             # xa hơn chừng này: hạng 3
const RING := {"kho": 42.0, "dam": 300.0, "co": 110.0}      # vùng khoanh lúc mới nghe tin (m)

static var places := {}         # id -> {id, kind, name, at: Vector2, rank, isl: Island hoặc null, chests: [id rương]}
static var islands: Array = []


# ================= Dựng danh sách =================

## Gọi sau khi đảo, di tích, hang, đền đã có chỗ (cuối world._ready).
static func setup(world: Node) -> void:
	places = {}
	islands = world.get("islands")
	for isl: Island in Treasure.wild(islands):
		var s := Treasure.site(isl)
		if not s.is_empty():
			_add_hoard("kho_" + str(isl.def["id"]), s)
	var extra: Dictionary = Game.charts["extra"]
	for id: String in extra.keys():
		var fixed := Treasure.repair(extra[id], islands)
		if fixed.is_empty():
			extra.erase(id)
			(Game.charts["heard"] as Dictionary).erase(id)
			continue
		extra[id] = fixed
		_add_hoard(id, fixed)
	for site: Node3D in world.get("dive_sites"):
		var d: Dictionary = site.get("def")
		var chests: Array = []
		for k in int(d.get("chests", 1)):
			chests.append("%s_%d" % [d["id"], k])
		_add(str(d["id"]), "dam", str(d["name"]), Vector2(float(d["x"]), float(d["z"])), chests)
	for rid: String in Ruins.ORDER:
		if Ruins.spots.has(rid):
			_add(rid, "co", str(Ruins.SITES[rid]["name"]), _flat(Ruins.spots[rid]["pos"]))
	for fid: String in Frost.IDS:
		if Frost.places.has(fid):
			_add(fid, "co", str(Frost.PLACES[fid]["name"]), _flat(Frost.places[fid]["pos"]), [], 3)
	for c: SmugglerCave in SmugglerCave.all:
		_add(str(c.def["id"]), "co", "", _flat(c.position), [str(c.def["id"])], 3)
	var inl: Variant = world.get("inland")
	if inl != null and (inl as Inland).temple != null:
		_add("den_thuyen_da", "co", "Đền Thuyền Đá", (inl as Inland).temple.center, [], 3)
	_open_fog(world)


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


static func _add(id: String, kind: String, name: String, at: Vector2, chests: Array = [], rank := 0) -> void:
	var isl: Island = null
	for i: Island in islands:
		if i.near(Vector3(at.x, 0.0, at.y), 120.0):
			isl = i
			break
	if rank == 0:
		var home := _flat((islands[0] as Island).position)
		var d := at.distance_to(home)
		rank = 1 if d < NEAR else (2 if d < FAR else 3)
	places[id] = {"id": id, "kind": kind, "name": name, "at": at, "rank": rank, "isl": isl, "chests": chests}


static func _add_hoard(id: String, s: Dictionary) -> void:
	_add(id, "kho", "", Vector2(float(s["x"]), float(s["z"])))
	var isl: Island = places[id]["isl"]
	if isl != null:
		isl._blocked.append([places[id]["at"] - _flat(isl.position), 1.5])      # cỏ không mọc lên ụ đất mới xới


## Mây: chơi mới thì mở quanh cảng nhà; save cũ thì mở thêm mọi nơi đã tới, đã thấy, và lối đi giữa các đảo đã ghé.
static func _open_fog(world: Node) -> void:
	var fog: ChartFog = Game.fog
	var home := _flat((islands[0] as Island).position)
	fog.reveal(home.x, home.y, 1500.0)
	if not fog.legacy:
		return
	fog.legacy = false
	var last := Vector2.INF
	for id: Variant in Game.discovered:
		for isl: Island in islands:
			if str(isl.def["id"]) == str(id):
				var p := _flat(isl.position)
				fog.reveal(p.x, p.y, isl.bound + SEA_R)
				if last != Vector2.INF and last.distance_to(p) < 6000.0:
					fog.reveal_line(last, p, SEA_R * 0.7)
				last = p
	for isl2: Island in islands:
		var iid := str(isl2.def["id"])
		if Game.sighted.has(iid):
			fog.reveal(isl2.position.x, isl2.position.z, isl2.bound + 200.0)
		if Game.viewpoints.has(iid):
			fog.reveal(isl2.position.x, isl2.position.z, float(world.get("SIGHT_TOWER")))
	for pid: String in places:
		if state(pid) >= FOUND:
			fog.reveal(places[pid]["at"].x, places[pid]["at"].y, 600.0)


# ================= Đi tới đâu mây tan tới đó =================

const SEA_R := 900.0            # đứng trên tàu nhìn quanh được chừng này (bản đồ tròn lúc đi biển rộng 1.100 m)
const FOOT_R := 320.0


## Tầm mở mây quanh người chơi. Sương mù thì thấy gần hơn, nhưng vẫn đủ xa để không mắc cạn vì mù.
static func view_r(world: Node) -> float:
	if not bool(world.call("player_aboard")) and not bool(world.call("hunting")):
		return FOOT_R
	var fog := clampf(float((world.get("weather").get("cur") as Dictionary).get("fog", 0.0)), 0.0, 1.0)
	return SEA_R * lerpf(1.0, 0.6, fog)


## Đứng trên cao nhìn ra (world.sight_from): mở cả vùng tầm nhìn và trọn những đảo thấy được.
static func saw(at: Vector3, r: float) -> void:
	var fog: ChartFog = Game.fog
	var got := fog.reveal(at.x, at.z, r)
	for isl: Island in islands:
		if Vector2(isl.position.x - at.x, isl.position.z - at.z).length() - isl.bound <= r:
			got += fog.reveal(isl.position.x, isl.position.z, isl.bound + 150.0)
	if got > 40:
		Sfx.play("map_reveal")


# ================= Trạng thái =================

static func state(id: String) -> int:
	var p: Dictionary = places.get(id, {})
	if p.is_empty():
		return UNKNOWN
	var c: Dictionary = Game.charts
	var done := false
	var found: bool = (c["found"] as Array).has(id)
	if (c["dug"] as Dictionary).has(id):
		done = true
	elif id == "den_thuyen_da":
		done = Game.places.has("dc:bau")
		found = Game.places.has("dc:toi")
	elif Ruins.SITES.has(id):
		done = Ruins.explored(id)
		found = Ruins.has_flag(id, "seen")
	elif Frost.PLACES.has(id):
		done = Frost.complete(id)
		found = Frost.fhas(id, "seen")
	elif not (p["chests"] as Array).is_empty():
		done = (p["chests"] as Array).all(func(k: String) -> bool: return Game.chests_opened.has(k))
		found = found or Game.wrecks.has(id)
	if done:
		return DONE
	if found:
		return FOUND
	return HEARD if has_clue(id) else UNKNOWN


static func has_clue(id: String) -> bool:
	return (Game.charts["heard"] as Dictionary).has(id) or (id == "den_thuyen_da" and Game.places.has("dc:tin"))


## Mọi nơi đã biết, theo trạng thái rồi theo lúc có tin (sổ bí mật trên hải đồ).
static func known() -> Array:
	return places.keys().filter(func(id: String) -> bool: return state(id) != UNKNOWN)


## [đã xong, tổng số] của một loại.
static func tally(kind: String) -> Array:
	var ids := places.keys().filter(func(id: String) -> bool: return places[id]["kind"] == kind)
	return [ids.filter(func(id: String) -> bool: return state(id) == DONE).size(), ids.size()]


# ================= Có tin =================

## Người chơi vừa có tin về một nơi chưa biết. source: "nha" (nhà dân), "nha_giau" (dinh thự), "tau" (tàu thường),
## "thuyen_truong" (phòng thuyền trưởng tàu lớn / hoàng gia): nguồn xịn thì nơi xịn hơn.
## Trả về câu thông báo đã dịch, "" nếu không còn gì mới để biết. Tin về nơi mình đã tự xong chỉ là phần kèm: ghi vào sổ,
## báo riêng một dòng, không tính là phần thưởng.
static func learn(_world: Node, source: String) -> String:
	var id := _choose(source)
	if id == "" or randf() < LATE_CHANCE:
		_late_clue(source)
	if id != "":
		_hear(id, source)
	Game.save_game()
	if id == "":
		return ""
	return "%s %s" % [_intro(source), _told(id)]


## Tin về một kho báu chưa biết (ghép đủ mảnh bản đồ). Biết hết rồi thì có kho mới được chôn. Trả id, "" nếu chịu.
static func hear_hoard(world: Node, source: String) -> String:
	var left := places.keys().filter(func(id: String) -> bool: return places[id]["kind"] == "kho" and state(id) == UNKNOWN)
	var pick := ""
	if left.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var s := Treasure.pick(world.get("islands"), rng)
		if s.is_empty():
			return ""
		var extra: Dictionary = Game.charts["extra"]
		var n := extra.size()
		while extra.has("kho_x%d" % n):
			n += 1
		pick = "kho_x%d" % n
		extra[pick] = s
		_add_hoard(pick, s)
	else:
		# Gần cảng nhà trước: đầu game khỏi phải vượt cả hải đồ mới đào được kho đầu tiên.
		left.sort_custom(func(a: String, b: String) -> bool: return int(places[a]["rank"]) < int(places[b]["rank"]))
		var low := int(places[left[0]]["rank"])
		left = left.filter(func(id: String) -> bool: return int(places[id]["rank"]) == low)
		pick = left[randi() % left.size()]
	_hear(pick, source)
	return pick


static func _hear(id: String, source: String, late := false) -> void:
	(Game.charts["heard"] as Dictionary)[id] = {"src": source, "day": Game.day_count, "late": late}


## Bốc một nơi chưa biết theo tỉ lệ hạng và loại của nguồn tin.
static func _choose(source: String) -> String:
	var src: Dictionary = SOURCES.get(source, SOURCES["nha"])
	var total := 0.0
	var pool: Array = []
	var size := {}
	for id: String in places:
		if state(id) == UNKNOWN:
			var k := "%s%d" % [places[id]["kind"], places[id]["rank"]]
			size[k] = int(size.get(k, 0)) + 1
	for id2: String in places:
		if state(id2) != UNKNOWN:
			continue
		var p: Dictionary = places[id2]
		# Chia cho số nơi cùng loại cùng hạng: nhiều tàu đắm hơn không có nghĩa là hay nghe về tàu đắm hơn.
		var w := float((src["rank"] as Array)[int(p["rank"]) - 1]) * float(src["kind"][p["kind"]]) / float(size["%s%d" % [p["kind"], p["rank"]]])
		total += w
		pool.append([id2, w])
	var r := randf() * total
	for e: Array in pool:
		r -= float(e[1])
		if r <= 0.0:
			return e[0]
	return "" if pool.is_empty() else str(pool[-1][0])


## Manh mối của một nơi đã tự xong từ trước: ghi vào sổ là đã giải.
static func _late_clue(source: String) -> void:
	var ids := places.keys().filter(func(id: String) -> bool: return state(id) == DONE and not has_clue(id))
	if ids.is_empty():
		return
	var id: String = ids[randi() % ids.size()]
	_hear(id, source, true)
	Game.say(Loc.t("Có cả mảnh giấy chỉ tới %s. Chỗ này bạn đã tự tìm ra, ghi vào sổ là đã giải.") % title(id))


static func _intro(source: String) -> String:
	match source:
		"nha_giau":
			return Loc.t("Trong tủ có tấm bản vẽ gấp kín.")
		"tau":
			return Loc.t("Sổ hàng hải trên tàu có ghi thêm một chỗ.")
		"thuyen_truong":
			return Loc.t("Hải đồ riêng của thuyền trưởng khoanh đỏ một chỗ.")
	return Loc.t("Trong nhà có lá thư cũ nhắc tới một chỗ.")


static func _told(id: String) -> String:
	match str(places[id]["kind"]):
		"kho":
			return Loc.t("Kho báu chôn ở %s. Đã khoanh trên hải đồ.") % where(id)
		"dam":
			return Loc.t("%s nằm dưới đáy biển, %s. Đã khoanh trên hải đồ.") % [title(id), where(id)]
	return Loc.t("%s, %s. Đã khoanh trên hải đồ.") % [title(id), where(id)]


## Tên hiển thị (đã dịch).
static func title(id: String) -> String:
	var p: Dictionary = places.get(id, {})
	if p.is_empty():
		return ""
	if str(p["name"]) != "":
		return Loc.t(str(p["name"]))
	var isl: Island = p["isl"] if p["isl"] != null else _nearest(p["at"])
	return Loc.t("Kho báu ở %s" if p["kind"] == "kho" else "Hang buôn lậu gần %s") % Loc.t(str(isl.def["name"]))


## Lời tả chỗ (đã dịch): trên đảo thì hướng và gần / xa bờ, ngoài khơi thì cách đảo gần nhất bao xa về phía nào.
static func where(id: String) -> String:
	var p: Dictionary = places[id]
	var at: Vector2 = p["at"]
	if id == "den_thuyen_da":
		return Loc.t("trong núi sau thành Lam Hải")
	var isl: Island = p["isl"]
	if isl != null and p["kind"] != "dam":
		var d := at - _flat(isl.position)
		var far := d.length() / isl.extent(d.normalized())
		return Loc.t("%s, phía %s, %s") % [Loc.t(str(isl.def["name"])), Treasure.direction(d.x, d.y), Loc.t("gần giữa đảo") if far < 0.38 else (Loc.t("lưng chừng") if far < 0.58 else Loc.t("ra gần bờ"))]
	var by := _nearest(at)
	var q := at - _flat(by.position)
	return Loc.t("cách %s chừng %s m về phía %s") % [Loc.t(str(by.def["name"])), HUD.fmt(int(roundf(q.length() / 100.0)) * 100), Treasure.direction(q.x, q.y)]


static func _nearest(at: Vector2) -> Island:
	var best: Island = null
	var bd := INF
	for i: Island in islands:
		var d := _flat(i.position).distance_to(at) - i.bound
		if d < bd:
			bd = d
			best = i
	return best


## Vì sao biết chỗ này (sổ bí mật).
static func origin(id: String) -> String:
	var h: Dictionary = (Game.charts["heard"] as Dictionary).get(id, {})
	if h.is_empty():
		return Loc.t("Nghe tin đồn") if has_clue(id) else Loc.t("Tình cờ gặp, chưa có manh mối")
	if bool(h["late"]):
		return Loc.t("Đã giải trước khi có manh mối")
	var from: String = {"nha": "Thư trong nhà dân", "nha_giau": "Bản vẽ trong dinh thự", "tau": "Sổ hàng hải tàu địch",
		"thuyen_truong": "Hải đồ của thuyền trưởng", "manh": "Ghép mảnh bản đồ"}.get(h["src"], "")
	return Loc.t("Manh mối cũ") if from == "" else "%s. %s" % [Loc.t(from), Game.date_text(int(h["day"]))]


## Tâm vùng khoanh lúc mới nghe tin: lệch khỏi chỗ thật cho khỏi lộ.
static func ring_center(id: String) -> Vector2:
	var p: Dictionary = places[id]
	return (p["at"] as Vector2) + Vector2.from_angle(float(absi(hash(id + "khoanh")) % 628) / 100.0) * float(RING[p["kind"]]) * 0.55


# ================= Đào kho =================

## Kho chưa đào gần p nhất: {id, d}. {} nếu đã đào hết.
static func hoard_near(p: Vector3) -> Dictionary:
	var out := {}
	for id: String in places:
		if places[id]["kind"] != "kho" or (Game.charts["dug"] as Dictionary).has(id):
			continue
		var d := _flat(p).distance_to(places[id]["at"])
		if out.is_empty() or d < float(out["d"]):
			out = {"id": id, "d": d}
	return out


static func mark_found(id: String) -> void:
	if not (Game.charts["found"] as Array).has(id):
		(Game.charts["found"] as Array).append(id)


static func dig(id: String) -> void:
	(Game.charts["dug"] as Dictionary)[id] = Game.day_count


# ================= Lưu =================

static func blank() -> Dictionary:
	return {"heard": {}, "dug": {}, "found": [], "extra": {}}


## Lọc dữ liệu đọc từ save. old_spot: kho đang chờ đào của save trước AQ5 (Game.map_spot).
static func clean(v: Variant, old_spot: Variant) -> Dictionary:
	var out := blank()
	if v is Dictionary:
		var d: Dictionary = v
		if d.get("heard") is Dictionary:
			for id: Variant in d["heard"]:
				var h: Variant = d["heard"][id]
				if h is Dictionary:
					out["heard"][str(id)] = {"src": str(h.get("src", "")), "day": int(h.get("day", 0)), "late": bool(h.get("late", false))}
		if d.get("dug") is Dictionary:
			for id2: Variant in d["dug"]:
				out["dug"][str(id2)] = int(d["dug"][id2])
		if d.get("found") is Array:
			for id3: Variant in d["found"]:
				out["found"].append(str(id3))
		if d.get("extra") is Dictionary:
			for id4: Variant in d["extra"]:
				_keep_spot(out, str(id4), d["extra"][id4])
	if _keep_spot(out, "kho_cu", old_spot):
		out["heard"]["kho_cu"] = {"src": "", "day": 0, "late": false}
	return out


static func _keep_spot(out: Dictionary, id: String, s: Variant) -> bool:
	if not s is Dictionary or not (s as Dictionary).has_all(["isl", "x", "z"]):
		return false
	out["extra"][id] = {"isl": str(s["isl"]), "x": float(s["x"]), "z": float(s["z"])}
	return true
