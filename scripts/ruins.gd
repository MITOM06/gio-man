class_name Ruins
extends Node
## Công trình cổ để khám phá (ROADMAP O3): dấu tích "người Sóng Đá", dân đi biển sống ở vùng này
## từ trước khi có ba nước. Họ thờ Bà Khơi (mẹ của biển), xếp đá gọi gió, dựng tượng canh Sóng Cả.
##
## Bảy nơi: đền trong rừng, hang triều ngập nước, lăng có cửa đá, xác tàu mắc cạn, tượng khổng lồ đổ
## (trên đảo); tháp canh đổ trên mỏm đá, vòng đá ba gió (trên lục địa). Nơi nào cũng có bia / chữ khắc
## (manh mối, đọc đủ 3 và 6 bia được mảnh bản đồ kho báu), một rương có đồ cổ (bán ở cảng); bốn nơi có
## câu đố: xoay 3 tượng, kéo 3 đòn bẩy đúng thứ tự, kéo cần mở song sắt, thắp 3 bát lửa theo mặt trời.
##
## Vị trí: tìm theo đảo (toạ độ tương đối với tâm đảo / bờ) lúc đảo dựng (Island.setup gọi reserve()),
## chừa chỗ để không mọc cây / dựng nhà đè lên; trên lục địa tìm theo vị trí dọc bờ. Hình khối dựng khi
## người chơi tới gần (LOAD_R) và huỷ khi đi xa (FREE_R); tường, đá, cửa đóng đều có va chạm.
##
## Lưu: Game.ruins = {id: [cờ]} với cờ "seen" (đã thấy, ghi hải đồ), "stele" (đã đọc bia), "solved",
## "chest", "relic" (đang giữ đồ cổ), "sold", "done"; khoá "_all" = đã nhận thưởng khám phá hết.

const LOAD_R := 650.0
const FREE_R := 850.0
const SEE_FOOT := 55.0          # đi bộ tới gần chừng này là phát hiện
const SEE_SEA := 200.0          # trên tàu: chỉ công trình ven biển, trong tầm này
const VIS := 900.0              # tầm nhìn của khối đá
const STELE_MAP := [3, 6]       # đọc đủ chừng này bia thì được một mảnh bản đồ kho báu
const MAP_FALLBACK := 800       # đang có bản đồ dở dang: thay bằng chừng này vàng
const ALL_GOLD := 3000          # khám phá hết cả bảy nơi

## isl: đảo đặt công trình (id trong world.ISLANDS); main_v: vị trí dọc bờ lục địa (mainland.gd).
## r: bán kính chừa đất. coast: thấy được từ tàu. guard: thú canh (wildlife.gd) [loài, số con].
const SITES := {
	"den_ba_khoi": {"name": "Đền Bà Khơi", "kind": "temple", "isl": "suong_mu", "r": 22.0, "gold": 900, "puzzle": true,
		"relic": "Mặt nạ đồng Bà Khơi", "relic_gold": 1400, "stele": "Bia đá trước đền",
		"text": ["Chúng ta là người Sóng Đá. Khi chưa có tàu, chưa có cờ, Bà Khơi đã thở ra biển này, và mỗi con sóng là một hơi thở của Bà.",
			"Ba người canh giữ đền phải cùng nhìn về lửa thờ thì Bà mới nghe lời khấn. Ai xoay họ quay lưng lại, Bà sẽ đóng cửa trong."]},
	"hang_trieu": {"name": "Hang Triều", "kind": "cave", "isl": "rua", "r": 16.0, "gold": 700, "puzzle": true, "coast": true,
		"relic": "Bình muối sứ cổ", "relic_gold": 900, "stele": "Vách đá khắc chữ", "guard": ["sau", 1],
		"text": ["Nước lên thì hang ngủ, nước xuống thì hang thức. Người Sóng Đá cất muối và thuyền ở đây, chờ mùa gió đổi.",
			"Song sắt cuối hang nghe lời một cái cần đồng. Ai kéo nó là người nhà, người lạ thì xin để lại chút muối."]},
	"lang_vua_bien": {"name": "Lăng Vua Biển", "kind": "tomb", "isl": "rung_thieng", "r": 16.0, "gold": 1300, "puzzle": true,
		"relic": "Nhẫn ấn Vua Thạch Hải", "relic_gold": 1800, "stele": "Bia trước lăng", "guard": ["ran", 2],
		"text": ["Đây là nơi Vua Thạch Hải nằm nghỉ, người đã dẫn dân Sóng Đá qua mùa Sóng Cả. Vua không mang vàng theo, chỉ mang theo tên của từng con thuyền.",
			"Muốn vào chào vua, hãy làm như đêm vua đi: trăng gọi trước, sóng thưa sau, gió tiễn cuối cùng."]},
	"xac_tau_can": {"name": "Xác tàu Cánh Diều", "kind": "wreck", "isl": "cat_trang", "r": 15.0, "gold": 800, "coast": true,
		"relic": "Bát đồng khắc sóng", "relic_gold": 800, "stele": "Nhật ký thuyền trưởng",
		"text": ["Ngày thứ mười hai: tàu Cánh Diều mắc cạn trên bãi trắng. Tôi, Lư Văn Khải, học giả của thương hội Bạch Hải, vẫn tin người Sóng Đá có thật.",
			"Tôi đã thấy bia của họ trên đảo sương mù và trong rừng thiêng. Họ thờ Bà Khơi, xếp đá thành vòng để gọi gió, và dựng một người đá khổng lồ canh biển ở phía đông nam.",
			"Thuỷ thủ bỏ đi hết rồi. Ai đọc được dòng này, xin mang cái bát đồng trong rương về cho thương hội, coi như chuyến đi của tôi không uổng."]},
	"nguoi_gac_bien": {"name": "Tượng Người Gác Biển", "kind": "colossus", "isl": "hoang_hon", "r": 17.0, "gold": 900, "coast": true,
		"relic": "Mảnh vương miện đá", "relic_gold": 1100, "stele": "Chữ khắc trên bệ tượng",
		"text": ["Người Gác Biển đứng đây ba trăm năm, mắt nhìn ra khơi để báo Sóng Cả. Đêm sóng tới, ông ngã xuống, nhưng dân trên đảo đã kịp lên núi.",
			"Đừng dựng ông lên nữa. Ông đã canh xong phần mình."]},
	"thap_mom_da": {"name": "Tháp Mỏm Đá", "kind": "tower", "main_v": -1750.0, "r": 9.0, "gold": 700, "coast": true,
		"relic": "Đèn hiệu đồng", "relic_gold": 1000, "stele": "Bia dưới chân tháp",
		"text": ["Lửa trên tháp này nhìn thấy được từ ba đảo. Khi biển rút xa bất thường, người canh đốt lửa đỏ, và cả vùng bờ bỏ thuyền chạy lên cao.",
			"Tháp đổ trong mùa Sóng Cả, người canh cuối cùng vẫn đứng trên đỉnh. Tên ông không ai nhớ, chỉ nhớ ngọn lửa."]},
	"vong_da_ba_gio": {"name": "Vòng Đá Ba Gió", "kind": "circle", "main_v": 1700.0, "r": 15.0, "gold": 1200, "puzzle": true,
		"relic": "Đĩa đồng ba gió", "relic_gold": 1500, "stele": "Bia đá phía bắc",
		"text": ["Ba gió nuôi người Sóng Đá: gió nồm đưa thuyền đi, gió bấc đưa thuyền về, gió lặng cho mẹ con ngủ yên.",
			"Lửa ở đây phải đi theo đường mặt trời: thắp nơi mặt trời mọc, rồi nơi mặt trời đứng bóng, cuối cùng nơi mặt trời lặn."]},
}
const ORDER := ["den_ba_khoi", "hang_trieu", "lang_vua_bien", "xac_tau_can", "nguoi_gac_bien", "thap_mom_da", "vong_da_ba_gio"]

## Thứ tự đúng của câu đố (chỉ số đòn bẩy / bát lửa).
const TOMB_ORDER := [1, 0, 2]      # đòn bẩy từ trái sang: sóng, trăng, gió -> trăng, sóng, gió
const FIRE_ORDER := [0, 1, 2]      # bát lửa: đông, nam, tây

## Chỗ đã chọn: id -> {pos (toàn cục, mặt đất tâm), yaw, isl ("" = lục địa)}. Đảo ghi lúc dựng.
static var spots := {}

var world: Node
var last_lines: Array = []       # thông báo gần nhất (kiểm thử đọc)
var build_ms_max := 0.0          # lần dựng chậm nhất (ms), kịch bản thử in ra
var _live := {}                  # id -> {root, body, items, doors, fires}
var _obs_done := {}              # id -> true: đã ghi vật cản cho thú
var _guarded := {}               # id -> true: đã thả thú canh lần nạp này
var _state := {}                 # id -> trạng thái câu đố chưa xong {rot, seq}
var _tick := 0.0
var _t := 0.0
# Đang dựng một nơi:
var _root: Node3D
var _body: StaticBody3D
var _b: GeoKit.Batch
var _sm: GeoKit.Batch
var _isl: Island
var _id := ""
var _L: Dictionary


# ================= Chọn chỗ =================

## Gọi từ Island.setup (sau trại / rương / xóm, trước khi rải cây): chọn chỗ cho công trình của đảo này.
static func reserve(isl: Island) -> void:
	var iid := str(isl.def.get("id", ""))
	for id: String in ORDER:
		var s: Dictionary = SITES[id]
		if str(s.get("isl", "")) != iid:
			continue
		var r := float(s["r"])
		var f := {}
		for relax: float in [1.0, 1.5, 2.2]:
			f = _pick_island(isl, str(s["kind"]), r, hash(id), relax)
			if not f.is_empty():
				break
		if f.is_empty():
			push_warning("Ruins: không tìm được chỗ cho %s trên %s" % [id, iid])  # no-tr
			spots.erase(id)
			continue
		var c: Vector2 = f["c"]
		isl.built_spots.append([c, r])
		isl._blocked.append([c, r + 2.0])
		spots[id] = {"pos": Vector3(isl.position.x + c.x, float(f["y"]), isl.position.z + c.y), "yaw": float(f["yaw"]), "isl": iid}


static func _shore(isl: Island, dir: Vector2) -> float:
	var r := isl.extent(dir) * 1.3
	while r > 0.0:
		if isl.height_local(dir.x * r, dir.y * r) > 0.25:
			var hi := r + 4.0
			while hi > r:
				if isl.height_local(dir.x * hi, dir.y * hi) > 0.25:
					return hi
				hi -= 0.5
			return r
		r -= 4.0
	return 0.0


## Chênh cao lớn nhất trong khung chữ nhật (toạ độ cục bộ đảo, trục theo yaw) — đo độ phẳng.
static func _spread(isl: Island, c: Vector2, yaw: float, hw: float, hd: float) -> Vector2:
	var lo := 1e9
	var hi := -1e9
	var ax := Vector2(cos(yaw), -sin(yaw))
	var az := Vector2(sin(yaw), cos(yaw))
	for i in 5:
		for j in 5:
			var p := c + ax * lerpf(-hw, hw, i / 4.0) + az * lerpf(-hd, hd, j / 4.0)
			var h := isl.height_local(p.x, p.y)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return Vector2(lo, hi)


static func _pick_island(isl: Island, kind: String, r: float, seed_v: int, relax := 1.0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var best := {}
	var best_s := -1e9
	var off := rng.randf() * TAU
	for i in 120:
		var dir := Vector2.from_angle(off + TAU * i / 120.0)
		var sh := _shore(isl, dir)
		if sh <= 0.0:
			continue
		var yaw := atan2(dir.x, dir.y)
		var cands: Array = []
		match kind:
			"cave":
				cands = [dir * (sh - 10.0), dir * (sh - 13.0)]
			"wreck":
				cands = [dir * (sh - 3.0), dir * (sh - 5.0)]
			"colossus":
				cands = [dir * (sh * 0.62), dir * (sh * 0.7), dir * (sh * 0.78)]
			_:
				for fr: float in [0.22, 0.3, 0.38, 0.46, 0.54, 0.62]:
					cands.append(dir * (sh * fr))
		for cv: Vector2 in cands:
			var c: Vector2 = cv
			var h := isl.height_local(c.x, c.y)
			if isl._is_blocked(c, r) or not isl.is_free(c, r):
				continue
			if isl.has_port:
				if c.distance_to(isl.town_center) < Island.TOWN_R + r + 50.0:
					continue
				if Vector2(isl.position.x + c.x - isl.pier_end.x, isl.position.z + c.y - isl.pier_end.z).length() < 90.0 + r:
					continue
			var s := -1e9
			match kind:
				"cave":
					var sp := _spread(isl, c + dir * -6.0, yaw, 4.0, 11.0)
					var mouth := isl.height_local(c.x + dir.x * 6.0, c.y + dir.y * 6.0)
					if h < 0.8 or h > 4.5 or mouth < 0.3 or sp.y - sp.x > 3.0 * relax:
						continue
					s = -(sp.y - sp.x) * 3.0 - absf(h - 2.0)
				"wreck":
					var sp2 := _spread(isl, c, yaw, 11.0, 4.0)
					if h < 0.35 or h > 2.4 or sp2.x < -0.8 or sp2.y > 3.2:
						continue
					s = -(sp2.y - sp2.x) * 2.0
				"colossus":
					var sp3 := _spread(isl, c, yaw, 9.0, 12.0)
					if h < 4.0 or h > 26.0 or sp3.y - sp3.x > 5.5 * relax or sp3.x < 1.5:
						continue
					s = -(sp3.y - sp3.x) * 2.0 + minf(h, 16.0) * 0.3
				_:
					var sp4 := _spread(isl, c, yaw, r * 0.8, r * 0.8)
					if h < 4.0 or h > 30.0 or sp4.y - sp4.x > 3.5 * relax or sp4.x < 2.5:
						continue
					s = -(sp4.y - sp4.x) * 3.0 + rng.randf()
			if s > best_s:
				best_s = s
				best = {"c": c, "y": h, "yaw": yaw}
	return best


## Lục địa: chọn chỗ theo vị trí dọc bờ (tương đối với bờ, không cứng toạ độ). Chừa chỗ không rải cây.
func _reserve_mainland() -> void:
	var ml: Mainland = world.get("mainland")
	if ml == null:
		return
	for id: String in ORDER:
		var s: Dictionary = SITES[id]
		if not s.has("main_v"):
			continue
		var v0 := float(s["main_v"])
		var r := float(s["r"])
		var best := {}
		var best_s := -1e9
		var dists: Array = [16.0, 24.0, 34.0, 46.0, 60.0, 80.0] if str(s["kind"]) == "tower" else [200.0, 260.0, 320.0, 380.0, 440.0, 520.0]
		for k in 81:
			var v := v0 + (k - 40) * 20.0
			var inl := ml.inland_at(Mainland.ALONG.x * v, Mainland.ALONG.y * v)
			var coast := Mainland.SW * ml.coast_u(v) + Mainland.ALONG * v
			for dv: float in dists:
				var c: Vector2 = coast + inl * dv
				if ml._in_site(c.x, c.y, r + 90.0) or _near_site(c, r + 90.0):
					continue
				var h := ml.height(c.x, c.y)
				var lo := 1e9
				var hi := -1e9
				for j in 12:
					var q := c + Vector2.from_angle(TAU * j / 12.0) * r * (0.5 if j % 2 == 0 else 1.0)
					var hq := ml.height(q.x, q.y)
					lo = minf(lo, hq)
					hi = maxf(hi, hq)
				var sc := -1e9
				if str(s["kind"]) == "tower":
					if h < 4.0 or h > 45.0 or hi - lo > 4.5:
						continue
					sc = h * 0.5 - (hi - lo) * 3.0 - absf(v - v0) * 0.004
				else:
					if h < 3.0 or h > 90.0 or hi - lo > 3.0:
						continue
					sc = -(hi - lo) * 5.0 - absf(v - v0) * 0.004
				if sc > best_s:
					best_s = sc
					var yaw := atan2(-inl.x, -inl.y) if str(s["kind"]) == "tower" else 0.0
					best = {"c": c, "y": h, "yaw": yaw}
		if best.is_empty():
			push_warning("Ruins: không tìm được chỗ trên lục địa cho %s" % id)  # no-tr
			continue
		var cc: Vector2 = best["c"]
		spots[id] = {"pos": Vector3(cc.x, float(best["y"]), cc.y), "yaw": float(best["yaw"]), "isl": ""}
		if "clear_zones" in ml:
			(ml.get("clear_zones") as Array).append([cc, r + 6.0])


## Xa các điểm trên bờ lục địa (thành, làng, đồn).
func _near_site(c: Vector2, margin: float) -> bool:
	for isl: Island in world.get("islands"):
		if bool(isl.def.get("main", false)) and c.distance_to(Vector2(isl.position.x, isl.position.z)) < isl.radius + margin:
			return true
	return false


# ================= Tiến độ =================

static func flags(id: String) -> Array:
	var v: Variant = Game.ruins.get(id, [])
	return v if v is Array else []


static func has_flag(id: String, f: String) -> bool:
	return flags(id).has(f)


static func found_count() -> int:
	var n := 0
	for id: String in ORDER:
		if has_flag(id, "seen"):
			n += 1
	return n


static func explored(id: String) -> bool:
	return has_flag(id, "seen") and has_flag(id, "stele") and has_flag(id, "chest")


static func done_count() -> int:
	var n := 0
	for id: String in ORDER:
		if explored(id):
			n += 1
	return n


static func steles_read() -> int:
	var n := 0
	for id: String in ORDER:
		if has_flag(id, "stele"):
			n += 1
	return n


## Dọn dữ liệu nạp từ save (save cũ không có khoá này: {}).
static func clean(v: Variant) -> Dictionary:
	var out := {}
	if not v is Dictionary:
		return out
	for k: Variant in (v as Dictionary):
		var key := str(k)
		var arr: Variant = (v as Dictionary)[k]
		if (SITES.has(key) or key == "_all") and arr is Array:
			var fl: Array = []
			for f: Variant in (arr as Array):
				if not fl.has(str(f)):
					fl.append(str(f))
			out[key] = fl
	return out


func _flag(id: String, f: String) -> void:
	var fl := flags(id).duplicate()
	if fl.has(f):
		return
	fl.append(f)
	Game.ruins[id] = fl
	if world != null:
		world.call("quest_event", "on_ruin_flag", [id, f])   # Q1: bước cốt truyện kiểu "ruin" (quests.gd)


# ================= Vòng lặp =================

func setup(w: Node) -> void:
	world = w
	name = "Ruins"
	_reserve_mainland()


func _process(delta: float) -> void:
	if world == null:
		return
	_t += delta
	for id: String in _live:
		for fi: Dictionary in (_live[id]["fires"] as Array):
			var lt: OmniLight3D = fi["light"]
			if is_instance_valid(lt) and (fi["node"] as Node3D).visible:
				lt.light_energy = float(fi["e"]) * (0.85 + 0.15 * sin(_t * 11.0 + float(fi["k"])) * sin(_t * 7.3 + float(fi["k"]) * 2.0))
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	var p: Vector3 = world.call("focus_position")
	var at_sea: bool = bool(world.call("player_at_sea"))
	var on_foot: bool = not bool(world.call("player_aboard"))
	var built := false
	for id: String in ORDER:
		if not spots.has(id):
			continue
		var sp: Vector3 = spots[id]["pos"]
		var d := Vector2(p.x - sp.x, p.z - sp.z).length()
		if d < LOAD_R and not _live.has(id) and not built:
			_build(id)
			built = true        # mỗi lượt dựng tối đa một nơi cho khỏi khựng
		elif d > FREE_R and _live.has(id):
			_free(id)
		if not has_flag(id, "seen"):
			var coast := bool(SITES[id].get("coast", false))
			if (on_foot and d < SEE_FOOT) or (at_sea and coast and d < SEE_SEA) or (not at_sea and not on_foot and d < SEE_FOOT):
				_discover(id)
		if on_foot and d < 80.0 and _live.has(id):
			_guards(id)
	if bool(world.call("at_port")):
		_sell_relics()


func _discover(id: String) -> void:
	_flag(id, "seen")
	_say(tr("Phát hiện công trình cổ: %s (%d/%d). Đã ghi lên hải đồ.") % [tr(str(SITES[id]["name"])), found_count(), ORDER.size()])
	Sfx.play("bell", null, -10.0)
	Game.save_game()


func _say(text: String) -> void:
	last_lines.append(text)
	if last_lines.size() > 8:
		last_lines.pop_front()
	Game.say(text)


## Thú canh: thả một lần mỗi lần nạp nơi đó (rương chưa mở).
func _guards(id: String) -> void:
	if _guarded.has(id) or has_flag(id, "chest") or not SITES[id].has("guard"):
		return
	_guarded[id] = true
	var wl: Variant = world.get("wildlife")
	var isl := _island_of(id)
	if wl == null or isl == null or not bool((wl as Wildlife).enabled):
		return
	var g: Array = SITES[id]["guard"]
	var root: Node3D = _live[id]["root"]
	var at := root.global_transform * (Vector3(0, 0, 11.0) if str(SITES[id]["kind"]) == "cave" else Vector3(5.5, 0, 10.0))
	(wl as Wildlife).spawn_herd(isl, str(g[0]), at, int(g[1]))


func _island_of(id: String) -> Island:
	var iid := str(spots.get(id, {}).get("isl", ""))
	if iid == "":
		return null
	for isl: Island in world.get("islands"):
		if str(isl.def["id"]) == iid:
			return isl
	return null


func _sell_relics() -> void:
	var n := 0
	var g := 0
	for id: String in ORDER:
		if has_flag(id, "relic") and not has_flag(id, "sold"):
			_flag(id, "sold")
			n += 1
			g += int(SITES[id]["relic_gold"])
	if n == 0:
		return
	Game.add_gold(g)
	Sfx.play("coin")
	var isl: Island = world.get("_land_island")
	var port := tr(str(isl.def.get("port", isl.def.get("name", "")))) if isl != null else ""
	_say(tr("Thương hội ở %s mua %d món đồ cổ: +%s vàng.") % [port, n, HUD.fmt(g)])
	Game.save_game()


# ================= Tương tác =================

## Lựa chọn đi bộ cho world._update_foot: vật gần nhất trong tầm.
func foot_option(p: Vector3) -> Dictionary:
	var best := {}
	var bd := 1e9
	for id: String in _live:
		var root: Node3D = _live[id]["root"]
		if Vector2(p.x - root.global_position.x, p.z - root.global_position.z).length() > 40.0:
			continue
		var items: Array = _live[id]["items"]
		for i in items.size():
			var it: Dictionary = items[i]
			if not _usable(id, it):
				continue
			var at := root.global_transform * (it["at"] as Vector3)
			var d := p.distance_to(at)
			var rr := float(it.get("r", 2.4))
			if d < rr and d < bd:
				bd = d
				best = {"type": "ruin", "site": id, "idx": i, "dist": d, "radius": rr, "text": _text(id, it)}
				best.merge(HandDeed.item(it, p))
	return best


func _usable(id: String, it: Dictionary) -> bool:
	match str(it["t"]):
		"chest":
			return not has_flag(id, "chest") and (has_flag(id, "solved") or not bool(SITES[id].get("puzzle", false)) or bool(it.get("free", false)))
		"lid":
			return not has_flag(id, "solved")
		"statue":
			return not has_flag(id, "solved")
		"lever":
			if has_flag(id, "solved"):
				return false
			return not (_st(id)["seq"] as Array).has(int(it["i"]))
		"fire":
			return not has_flag(id, "solved") and not (_st(id)["seq"] as Array).has(int(it["i"]))
	return true


func _text(id: String, it: Dictionary) -> String:
	match str(it["t"]):
		"stele":
			return tr("[F] Đọc: %s") % tr(str(SITES[id]["stele"]))
		"chest":
			return tr("[F] Mở rương")
		"statue":
			return tr("[F] Xoay tượng")
		"lever":
			return tr("[F] Kéo đòn bẩy")
		"fire":
			return tr("[F] Thắp lửa")
		"lid":
			return tr("[F] Xem bàn đá")
	return ""


## Dùng vật idx ở nơi id (world._interact gọi; kịch bản thử gọi thẳng).
func use(id: String, idx: int) -> void:
	if not _live.has(id):
		return
	var items: Array = _live[id]["items"]
	if idx < 0 or idx >= items.size():
		return
	var it: Dictionary = items[idx]
	if not _usable(id, it):
		return
	match str(it["t"]):
		"stele":
			_read(id)
		"chest":
			_open_chest(id, it)
		"statue":
			_turn_statue(id, it)
		"lever":
			_pull_lever(id, it)
		"fire":
			_light_fire(id, it)
		"lid":
			_say(tr("Nắp đá nặng trịch, không nhấc nổi. Quanh vòng có ba bát lửa nguội."))


func interact(opt: Dictionary) -> void:
	use(str(opt.get("site", "")), int(opt.get("idx", -1)))


## Chỉ số vật kiểu t (thứ i) ở nơi id, -1 nếu không có. Kịch bản thử dùng.
func item_index(id: String, t: String, i := 0) -> int:
	if not _live.has(id):
		return -1
	var items: Array = _live[id]["items"]
	for k in items.size():
		if str(items[k]["t"]) == t and int(items[k].get("i", 0)) == i:
			return k
	return -1


## Chỗ đứng để dùng vật (toàn cục).
func item_pos(id: String, idx: int) -> Vector3:
	var root: Node3D = _live[id]["root"]
	return root.global_transform * ((_live[id]["items"] as Array)[idx]["at"] as Vector3)


func is_live(id: String) -> bool:
	return _live.has(id)


func _st(id: String) -> Dictionary:
	if not _state.has(id):
		_state[id] = {"rot": [3, 0, 0], "seq": []}
	return _state[id]


func _read(id: String) -> void:
	var first := not has_flag(id, "stele")
	_flag(id, "stele")
	# Tính thưởng ngay, không đợi đọc hết: đóng hội thoại (Esc) hay thoát game giữa chừng vẫn không mất.
	if first:
		_stele_reward()
		_check_done(id)
	Game.save_game()
	var hud: Node = world.get("hud")
	if str(hud.get("modal")) == "":
		hud.call("show_dialogue", str(SITES[id]["stele"]), SITES[id]["text"])


func _stele_reward() -> void:
	var n := steles_read()
	if not STELE_MAP.has(n):
		return
	if Game.map_spot.is_empty():
		_say(tr("Các lời khắc đã đọc (%d) chỉ ra một góc bản đồ cũ.") % n)
		world.call("maybe_map_piece", 1.0)
	else:
		Game.add_gold(MAP_FALLBACK)
		_say(tr("Các lời khắc đã đọc (%d) dẫn tới một hũ vàng chôn: +%s vàng.") % [n, HUD.fmt(MAP_FALLBACK)])
	Game.save_game()


func _open_chest(id: String, it: Dictionary) -> void:
	_flag(id, "chest")
	_flag(id, "relic")
	var n: Node3D = it.get("node")
	if is_instance_valid(n):
		ChestAct.spring(n, HandDeed.instant)      # rương rỗng nằm lại, nắp mở
	var g := int(float(SITES[id]["gold"]) * (1.0 + Mates.bonus("loot")))
	Game.add_gold(g)
	Sfx.play("chest_open")
	Sfx.play("coin")
	_say(tr("Mở rương ở %s: +%s vàng và đồ cổ «%s» (bán cho thương hội ở bất kỳ cảng nào).") % [tr(str(SITES[id]["name"])), HUD.fmt(g), tr(str(SITES[id]["relic"]))])
	_check_done(id)
	Game.save_game()


func _check_done(id: String) -> void:
	if not explored(id) or has_flag(id, "done"):
		return
	_flag(id, "done")
	_say(tr("Đã khám phá hết %s (%d/%d công trình cổ).") % [tr(str(SITES[id]["name"])), done_count(), ORDER.size()])
	if done_count() >= ORDER.size() and not has_flag("_all", "done"):
		_flag("_all", "done")
		Game.add_gold(ALL_GOLD)
		_say(tr("Khám phá hết mọi công trình cổ của người Sóng Đá: +%s vàng.") % HUD.fmt(ALL_GOLD))
	Game.save_game()


func _turn_statue(id: String, it: Dictionary) -> void:
	var st := _st(id)
	var rot: Array = st["rot"]
	var i := int(it["i"])
	rot[i] = (int(rot[i]) + 1) % 4
	var pv: Node3D = it["node"]
	# Góc đích cộng dồn, huỷ tween cũ: bấm F liên tiếp tượng vẫn dừng đúng hướng.
	var yaw := float(it.get("yaw", pv.rotation.y)) + PI * 0.5
	it["yaw"] = yaw
	var old: Tween = it.get("tween")
	if old != null:
		old.kill()
	var tw := pv.create_tween()
	tw.tween_property(pv, "rotation:y", yaw, 0.6).set_trans(Tween.TRANS_SINE)
	it["tween"] = tw
	Sfx.play("creak1", pv.global_position, -4.0)
	var ok := true
	for k in 3:
		if int(rot[k]) != int((_live[id]["items"] as Array)[item_index(id, "statue", k)]["want"]):
			ok = false
	if ok:
		_solve(id, tr("Ba tượng cùng nhìn về lửa thờ. Cửa đá trong đền từ từ hạ xuống."))


func _pull_lever(id: String, it: Dictionary) -> void:
	var st := _st(id)
	var seq: Array = st["seq"]
	var i := int(it["i"])
	seq.append(i)
	_lever_pose(it, true, false)
	Sfx.play("creak2", (it["node"] as Node3D).global_position, -4.0)
	if str(SITES[id]["kind"]) == "cave":
		_solve(id, tr("Song sắt cuối hang kéo lên."))
		return
	for k in seq.size():
		if int(seq[k]) != int(TOMB_ORDER[k]):
			seq.clear()
			_say(tr("Các đòn bẩy bật ngược lên: thứ tự chưa đúng."))
			for it2: Dictionary in (_live[id]["items"] as Array):
				if str(it2["t"]) == "lever":
					_lever_pose(it2, false, false, 0.5)
			return
	if seq.size() >= TOMB_ORDER.size():
		_solve(id, tr("Cửa đá của lăng mở ra."))


func _lever_pose(it: Dictionary, down: bool, instant: bool, delay := 0.0) -> void:
	var pv: Node3D = it["node"]
	var to := 0.75 if down else -0.75
	if instant:
		pv.rotation.x = to
		return
	var tw := pv.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(pv, "rotation:x", to, 0.35)


func _light_fire(id: String, it: Dictionary) -> void:
	var st := _st(id)
	var seq: Array = st["seq"]
	var i := int(it["i"])
	seq.append(i)
	_fire_on(id, i, true)
	Sfx.play("fire", (it["node"] as Node3D).global_position, -6.0)
	for k in seq.size():
		if int(seq[k]) != int(FIRE_ORDER[k]):
			seq.clear()
			_say(tr("Lửa tắt phụt cả ba bát: thứ tự chưa đúng."))
			var tw := create_tween()
			tw.tween_interval(0.7)
			tw.tween_callback(func() -> void:
				if _live.has(id) and not has_flag(id, "solved"):
					for k2 in 3:
						if not (_st(id)["seq"] as Array).has(k2):
							_fire_on(id, k2, false))
			return
	if seq.size() >= FIRE_ORDER.size():
		_solve(id, tr("Nắp bàn đá trượt ra. Bên dưới khắc: \"Khi đá không giữ nổi sóng, chúng ta sẽ ra khơi. Biển không có chủ.\""))


func _fire_on(id: String, i: int, on: bool) -> void:
	for fi: Dictionary in (_live[id]["fires"] as Array):
		if int(fi.get("i", -1)) == i:
			(fi["node"] as Node3D).visible = on


func _solve(id: String, line: String) -> void:
	_flag(id, "solved")
	_state.erase(id)
	_say(line)
	Sfx.play("creak1", null, -2.0)
	_open_doors(id, false)
	Game.save_game()


func _open_doors(id: String, instant: bool) -> void:
	for dr: Dictionary in (_live[id]["doors"] as Array):
		var n: Node3D = dr["node"]
		var to: Vector3 = n.position + (dr["move"] as Vector3)
		var cs: CollisionShape3D = dr["shape"]
		if instant:
			n.position = to
			cs.disabled = true
			continue
		var tw := n.create_tween()
		tw.tween_property(n, "position", to, 2.2).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void: cs.set_deferred("disabled", true))


# ================= Hải đồ =================

## Gọi từ minimap._draw: công trình đã thấy, và tiến độ (hải đồ lớn).
func draw_map(ci: CanvasItem, c: Vector2, origin: Vector2, scale_m: float, rad: float, big: bool, font: Font) -> void:
	for id: String in ORDER:
		if not has_flag(id, "seen") or not spots.has(id):
			continue
		var sp: Vector3 = spots[id]["pos"]
		var v := (Vector2(sp.x, sp.z) - origin) / scale_m
		if absf(v.x) > rad - 5.0 or absf(v.y) > rad - 5.0:
			continue
		var at := c + v
		var col := Color(1.0, 0.82, 0.35) if explored(id) else Color(0.86, 0.84, 0.76)
		var ink := Color(0.10, 0.08, 0.06)
		# Cổng đá: hai trụ + mi cửa
		ci.draw_rect(Rect2(at + Vector2(-7, -6), Vector2(14, 13)), ink)
		ci.draw_rect(Rect2(at + Vector2(-6, -5), Vector2(12, 3)), col)
		ci.draw_rect(Rect2(at + Vector2(-5, -2), Vector2(3, 8)), col)
		ci.draw_rect(Rect2(at + Vector2(2, -2), Vector2(3, 8)), col)
		if big:
			var nm := tr(str(SITES[id]["name"]))
			ci.draw_string_outline(font, at + Vector2(-90, 20), nm, HORIZONTAL_ALIGNMENT_CENTER, 180, 13, 4, Color(0, 0, 0, 0.9))
			ci.draw_string(font, at + Vector2(-90, 20), nm, HORIZONTAL_ALIGNMENT_CENTER, 180, 13, col)
	if big and found_count() > 0:
		var line := tr("Công trình cổ: đã tìm thấy %d/%d · khám phá hết %d") % [found_count(), ORDER.size(), done_count()]
		var p := c + Vector2(-rad + 14, -rad + 26)
		ci.draw_string_outline(font, p, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.9))
		ci.draw_string(font, p, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.95, 0.88, 0.70))


# ================= Dựng hình =================

static func _m_stone() -> Material:
	return Settlement.m_ruin()


static func _m_block() -> Material:
	return Settlement.m_stone()


static func _m_cave() -> Material:
	return Island._tex_mat("cave_rock", "T_RockTrim_BaseColor.png", Color(0.42, 0.40, 0.37), 0.18)


static func _m_bronze() -> Material:
	return GeoKit.flat("ruin_bronze", Color(0.42, 0.30, 0.14), 0.45, 0.75)


static func _m_ink() -> Material:
	return GeoKit.flat("ruin_carve", Color(0.08, 0.08, 0.07), 0.95)


static func _m_moss() -> Material:
	return GeoKit.flat("ruin_moss", Color(0.18, 0.30, 0.10), 1.0)


static func _m_fire() -> Material:
	return GeoKit.flat("ruin_fire", Color(1.0, 0.55, 0.15), 0.9, 0.0, 3.0)


static func _m_water() -> Material:
	if Island._mats.has("ruin_water"):
		return Island._mats["ruin_water"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.10, 0.30, 0.32, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.04
	m.metallic_specular = 0.9
	Island._mats["ruin_water"] = m
	return m


## Độ cao mặt đất (so với gốc công trình) tại toạ độ cục bộ (x, z).
func _gy(x: float, z: float) -> float:
	var g := _root.global_transform * Vector3(x, 0, z)
	var h: float
	if _isl != null:
		h = _isl.height_at(g.x, g.z)
	else:
		h = (world.get("mainland") as Mainland).height(g.x, g.z)
	return h - _root.global_position.y


## Thấp / cao nhất trong khung chữ nhật cục bộ (tâm c, nửa rộng hw x nửa sâu hd).
func _range(c: Vector2, hw: float, hd: float) -> Vector2:
	var lo := 1e9
	var hi := -1e9
	for i in 6:
		for j in 6:
			var h := _gy(c.x + lerpf(-hw, hw, i / 5.0), c.y + lerpf(-hd, hd, j / 5.0))
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return Vector2(lo, hi)


func _col(shape: Shape3D, xf: Transform3D) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	_body.add_child(cs)
	if _isl != null and not _obs_done.has(_id):
		var gx := _root.global_transform * xf
		_isl._note_obstacle(shape, Transform3D(gx.basis, gx.origin - _isl.position))
	return cs


## Khối hộp đá (có va chạm nếu solid). yaw quay quanh trục đứng.
func _box(mat: Material, size: Vector3, pos: Vector3, yaw := 0.0, solid := true, bevel := 0.06, small := false) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	_box_xf(mat, size, xf, solid, bevel, small)


func _box_xf(mat: Material, size: Vector3, xf: Transform3D, solid := true, bevel := 0.06, small := false) -> void:
	(_sm if small else _b).box(mat, size, xf, bevel)
	if solid:
		var bs := BoxShape3D.new()
		bs.size = size
		_col(bs, xf)


## Dốc đi được: mặt trên từ a tới b (toạ độ cục bộ), rộng w.
func _ramp(mat: Material, a: Vector3, b: Vector3, w: float, th := 0.5, sink := true) -> void:
	var d := (b - a)
	var flat := Vector3(d.x, 0, d.z).normalized()
	var a2 := a - flat * 0.05
	if sink:
		a2 = a - flat * 0.8
		a2.y = minf(a.y, _gy(a2.x, a2.z)) - 0.25      # đầu dốc chìm dưới đất: không có gờ chặn chân
		th = maxf(th, 2.5)                            # dày tới đất: không chui được xuống gầm dốc
	var b2 := b + flat * 0.05
	var xf := GeoKit.beam_xf(a2, b2)
	xf.origin -= xf.basis.y * (th * 0.5)
	_box_xf(mat, Vector3(w, th, a2.distance_to(b2)), xf, true, 0.04)
	# Chiếu nghỉ bằng ở đầu trên: b nằm ngoài mép bệ, chiếu nghỉ phủ qua mép nên không có gờ.
	_box_xf(mat, Vector3(w, 0.5, 1.3), Transform3D(Basis(Vector3.UP, atan2(flat.x, flat.z)), b + flat * 0.65 - Vector3(0, 0.25, 0)), true, 0.03)


func _cyl_col(pos: Vector3, r: float, h: float) -> void:
	var cy := CylinderShape3D.new()
	cy.radius = r
	cy.height = h
	_col(cy, Transform3D(Basis(), pos + Vector3(0, h * 0.5, 0)))


func _rock(pos: Vector3, s: float, variant: int, solid := true) -> void:
	_b.mesh(GeoKit.rock_mesh(variant % 6), Transform3D(Basis(Vector3.UP, variant * 1.7).scaled(Vector3.ONE * s), pos), Settlement.m_rock())
	if solid:
		_cyl_col(pos - Vector3(0, s * 0.3, 0), s * 0.55, s * 0.9)


func _model(name_glb: String, pos: Vector3, yaw: float, s: float) -> void:
	_sm.model(Island.NATURE + name_glb + ".glb", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos))


func _item(t: String, at: Vector3, extra := {}) -> Dictionary:
	var it := {"t": t, "at": at, "r": 2.4}
	it.merge(extra, true)
	(_L["items"] as Array).append(it)
	return it


## Rương: Island.chest_node + ánh vàng. free = mở được không cần giải đố.
func _chest(pos: Vector3, yaw: float, free := false) -> void:
	var n := Island.chest_node()
	n.position = pos - Vector3(0, 0.05, 0)
	n.rotation.y = yaw
	n.scale = Vector3.ONE * 1.1
	_root.add_child(n)
	_cyl_col(pos, 0.5, 0.9)
	if has_flag(_id, "chest"):
		ChestAct.set_angle(n, ChestAct.OPEN)
		return
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.82, 0.35)
	glow.light_energy = 1.2
	glow.omni_range = 5.0
	glow.position = Vector3(0, 1.3, 0)
	n.add_child(glow)
	var front := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.2)
	_item("chest", pos + front + Vector3(0, 0.9, 0), {"node": n, "free": free, "r": 2.6})


## Bia đá dựng đứng, mặt khắc quay về +Z cục bộ của bia.
func _stele(pos: Vector3, yaw: float, h := 1.9) -> void:
	var st := _m_block()
	var bs := Basis(Vector3.UP, yaw)
	_box_xf(st, Vector3(1.6, 0.5, 0.9), Transform3D(bs, pos + Vector3(0, 0.1, 0)))
	_box_xf(st, Vector3(1.2, h, 0.32), Transform3D(bs, pos + Vector3(0, 0.35 + h * 0.5, 0)))
	_box_xf(st, Vector3(1.36, 0.22, 0.42), Transform3D(bs, pos + Vector3(0, 0.35 + h + 0.1, 0)), false)
	for k in 6:
		var w := 0.8 if k % 3 != 2 else 0.5
		_b.box(_m_ink(), Vector3(w, 0.05, 0.02), Transform3D(bs, pos + bs * Vector3(-0.05 + (0.8 - w) * 0.4, 0.35 + h - 0.35 - k * 0.22, 0.165)), 0.0)
	_item("stele", pos + bs * Vector3(0, 0.9, 1.1))


## Bát lửa / lửa thờ: trả về nút lửa (ẩn khi chưa thắp).
func _fire(pos: Vector3, i: int, lit: bool, energy := 2.2) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	_root.add_child(n)
	for k in 3:
		var mi := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.28 - k * 0.06
		cone.height = 0.7 - k * 0.12
		cone.radial_segments = 6
		cone.rings = 1
		mi.mesh = cone
		mi.material_override = _m_fire()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3((k - 1) * 0.12, cone.height * 0.5, (k % 2) * 0.1 - 0.05)
		n.add_child(mi)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.62, 0.28)
	lt.light_energy = energy
	lt.omni_range = 8.0
	lt.shadow_enabled = false
	lt.position = Vector3(0, 0.8, 0)
	n.add_child(lt)
	n.visible = lit
	(_L["fires"] as Array).append({"node": n, "light": lt, "e": energy, "k": float(i) * 1.3 + randf(), "i": i})
	return n


## Cửa đá / song sắt di động: nút riêng có thân va chạm riêng (chạy theo khi cửa trượt).
func _door(mat: Material, size: Vector3, pos: Vector3, yaw: float, move: Vector3, bars := false) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	_root.add_child(n)
	var bb := GeoKit.Batch.new()
	if bars:
		var k := 0
		var x := -size.x * 0.5 + 0.15
		while x <= size.x * 0.5 - 0.1:
			bb.cyl(mat, Vector3(x, -size.y * 0.5, 0), Vector3(x, size.y * 0.5, 0), 0.05, 0.05, 6, false)
			x += 0.3
			k += 1
		for y: float in [-size.y * 0.3, size.y * 0.3]:
			bb.box(mat, Vector3(size.x, 0.1, 0.12), Transform3D(Basis(), Vector3(0, y, 0)), 0.02)
	else:
		bb.box(mat, size, Transform3D(), 0.05)
		# viền chạm khắc: hình sóng ba lớp
		for k2 in 3:
			bb.box(_m_ink(), Vector3(size.x * 0.6, 0.06, 0.02), Transform3D(Basis(), Vector3(0, size.y * 0.15 - k2 * 0.3, size.z * 0.5 + 0.005)), 0.0)
	bb.flush(n, "Door", VIS, true)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	n.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size.x, size.y, maxf(size.z, 0.3))
	cs.shape = bs
	body.add_child(cs)
	(_L["doors"] as Array).append({"node": n, "shape": cs, "move": move})
	return n


func _build(id: String) -> void:
	var t0 := Time.get_ticks_usec()
	var s: Dictionary = SITES[id]
	var sp: Dictionary = spots[id]
	_id = id
	_isl = _island_of(id)
	_root = Node3D.new()
	_root.name = "Ruin_" + id
	add_child(_root)
	_root.global_transform = Transform3D(Basis(Vector3.UP, float(sp["yaw"])), sp["pos"])
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	_root.add_child(_body)
	_b = GeoKit.Batch.new()
	_sm = GeoKit.Batch.new()
	_L = {"root": _root, "body": _body, "items": [], "doors": [], "fires": []}
	match str(s["kind"]):
		"temple":
			_b_temple()
		"tomb":
			_b_tomb()
		"cave":
			_b_cave()
		"wreck":
			_b_wreck()
		"colossus":
			_b_colossus()
		"tower":
			_b_tower()
		"circle":
			_b_circle()
	GeoKit.defer_begin()      # tangent tính ở luồng phụ, mesh hiện sau vài khung: tới gần khỏi khựng
	_b.flush(_root, "Stone", VIS, true)
	_sm.flush(_root, "Detail", 320.0, false)
	GeoKit.defer_stop()
	_live[id] = _L
	_obs_done[id] = true
	# Trạng thái đã lưu: câu đố đã giải thì cửa mở sẵn, tượng / cần / lửa ở đúng chỗ.
	if has_flag(id, "solved"):
		_open_doors(id, true)
		for it: Dictionary in (_L["items"] as Array):
			match str(it["t"]):
				"statue":
					(it["node"] as Node3D).rotation.y = int(it["want"]) * PI * 0.5
				"lever":
					_lever_pose(it, true, true)
		for fi: Dictionary in (_L["fires"] as Array):
			(fi["node"] as Node3D).visible = true
		for it2: Dictionary in (_L["items"] as Array):
			if str(it2["t"]) == "lid" and it2.has("node"):
				(it2["node"] as Node3D).position += it2["move"] as Vector3
	else:
		_state.erase(id)
	_root = null
	_body = null
	_isl = null
	build_ms_max = maxf(build_ms_max, (Time.get_ticks_usec() - t0) / 1000.0)


func _free(id: String) -> void:
	var L: Dictionary = _live[id]
	(L["root"] as Node).queue_free()
	_live.erase(id)
	_guarded.erase(id)


# ---------- Đền Bà Khơi ----------

func _b_temple() -> void:
	var blk := _m_block()
	var st := _m_stone()
	var r := _range(Vector2.ZERO, 12.5, 12.5)
	var base := r.y
	var lo := r.x - 0.8
	for t: Array in [[25.0, base + 0.6], [20.0, base + 1.2], [16.0, base + 1.8]]:
		var w := float(t[0])
		var y1 := float(t[1])
		_box(blk, Vector3(w, y1 - lo, w), Vector3(0, (y1 + lo) * 0.5, 0), 0.0, true, 0.08)
	var top := base + 1.8
	# Dốc bậc phía trước: đoạn trong nằm trên các bậc nền (lên sàn trên cùng), đoạn ngoài từ đất lên bậc dưới
	_ramp(blk, Vector3(0, base + 0.6, 12.9), Vector3(0, top, 8.3), 4.4, 0.5, false)
	var gz := 13.0
	var ry := base + 0.6
	while gz < 32.0 and ry > _gy(0, gz):
		gz += 0.5
		ry -= 0.5 * 0.45
	var gy0 := minf(ry, _gy(0, gz))
	_L["ramp_z"] = gz
	if base + 0.6 - _gy(0, 13.0) > 0.05:
		_ramp(blk, Vector3(0, gy0, gz), Vector3(0, base + 0.6, 13.0), 4.4)
	var steps := int((gz - 8.6) / 0.55)
	for k in steps:
		var z := 8.6 + k * 0.55
		var y := lerpf(top, gy0, (z - 8.3) / (gz - 8.3))
		_box(blk, Vector3(4.6, 0.12, 0.18), Vector3(0, y + 0.03, z + 0.2), 0.0, false, 0.02, true)
	# Tường sau + ô cửa vào điện trong
	var H := 5.0
	for sx: float in [-1.0, 1.0]:
		_box(st, Vector3(5.2, H, 1.0), Vector3(sx * 3.9, top + H * 0.5, -3.5))
	_box(st, Vector3(2.6, H - 3.3, 1.0), Vector3(0, top + 3.3 + (H - 3.3) * 0.5, -3.5))
	# Điện trong
	for sx2: float in [-1.0, 1.0]:
		_box(st, Vector3(0.9, 4.2, 4.4), Vector3(sx2 * 2.4, top + 2.1, -5.7))
	_box(st, Vector3(5.7, 4.2, 0.8), Vector3(0, top + 2.1, -7.6))
	_box(st, Vector3(6.2, 0.5, 4.9), Vector3(0, top + 4.45, -5.65))
	_door(blk, Vector3(2.6, 3.3, 0.5), Vector3(0, top + 1.65, -3.5), 0.0, Vector3(0, -3.35, 0))
	# Tường hai bên đổ nát + tường trước có cửa lớn
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	for sx3: float in [-1.0, 1.0]:
		var z := -3.0
		while z < 6.5:
			var hh := rng.randf_range(1.0, 4.2)
			if rng.randf() > 0.18:
				_box(st, Vector3(1.0, hh, 2.0), Vector3(sx3 * 6.5, top + hh * 0.5, z + 1.0), rng.randf_range(-0.03, 0.03))
				if hh > 2.5 and rng.randf() < 0.5:
					_box(_m_moss(), Vector3(1.05, 0.12, 1.6), Vector3(sx3 * 6.5, top + hh + 0.04, z + 1.0), 0.0, false, 0.03, true)
			z += 2.0
	for sx4: float in [-1.0, 1.0]:
		var x := 2.2
		while x < 6.4:
			var hh2 := rng.randf_range(1.6, 4.0)
			_box(st, Vector3(1.5, hh2, 1.0), Vector3(sx4 * (x + 0.75), top + hh2 * 0.5, 6.5), rng.randf_range(-0.03, 0.03))
			x += 1.5
	# Cột trước đền: hai đứng, một gãy, một đổ
	for k2 in 4:
		var cx := -7.0 + k2 * (14.0 / 3.0)
		var cz := 7.4
		if k2 == 2:
			_b.cyl(st, Vector3(cx, top, cz), Vector3(cx, top + 1.6, cz), 0.5, 0.48, 10)
			_cyl_col(Vector3(cx, top, cz), 0.5, 1.6)
		elif k2 == 3:
			var a := Vector3(cx + 0.4, top + 0.45, cz - 0.5)
			var b2 := Vector3(cx + 4.6, base + 1.2 + 0.45, cz + 3.8)
			_b.cyl(st, a, b2, 0.45, 0.45, 10)
			_box_xf(st, Vector3(0.7, 0.7, a.distance_to(b2)), GeoKit.beam_xf(a, b2), true, 0.0)
		else:
			_b.cyl(st, Vector3(cx, top, cz), Vector3(cx, top + 5.2, cz), 0.5, 0.44, 10)
			_box(st, Vector3(1.3, 0.35, 1.3), Vector3(cx, top + 5.35, cz), 0.0, false)
			_cyl_col(Vector3(cx, top, cz), 0.5, 5.2)
	# Bàn thờ + lửa thờ (luôn cháy)
	_box(blk, Vector3(1.8, 1.0, 1.2), Vector3(0, top + 0.5, 0.0))
	_b.cyl(_m_bronze(), Vector3(0, top + 1.0, 0), Vector3(0, top + 1.3, 0), 0.32, 0.5, 10)
	_fire(Vector3(0, top + 1.25, 0), 9, true, 1.6)
	# Ba tượng canh: phải cùng quay mặt về bàn thờ
	var spots3 := [Vector2(-3.4, 0.0), Vector2(3.4, 0.0), Vector2(0.0, 3.6)]
	var want := [1, 3, 2]
	var start := [3, 0, 0]
	for k3 in 3:
		var q: Vector2 = spots3[k3]
		var pv := _statue(Vector3(q.x, top, q.y), k3)
		var rot := int(want[k3]) if has_flag(_id, "solved") else int(start[k3])
		pv.rotation.y = rot * PI * 0.5
		var out := Vector3(q.x, 0, q.y).normalized() if q.length() > 0.1 else Vector3(0, 0, 1)
		_item("statue", Vector3(q.x, top + 0.9, q.y) + out * 1.3, {"node": pv, "i": k3, "want": want[k3], "r": 2.2})
	if not has_flag(_id, "solved"):
		_st(_id)["rot"] = start.duplicate()
	_chest(Vector3(0, top, -6.0), 0.0)
	# Bia trước dốc, bụi và đá đổ quanh nền
	var sz := maxf(gz - 0.5, 14.0)
	var sg := Vector3(-4.6, _gy(-4.6, sz), sz)
	_stele(sg, 0.0)
	for k4 in 10:
		var a2 := rng.randf() * TAU
		var d := rng.randf_range(13.5, 16.5)
		var q2 := Vector3(cos(a2) * d, 0, sin(a2) * d)
		if absf(q2.x) < 3.5 and q2.z > 8.0:
			continue
		q2.y = _gy(q2.x, q2.z)
		if k4 % 3 == 0:
			_rock(q2 - Vector3(0, 0.3, 0), rng.randf_range(0.8, 1.4), k4)
		else:
			_model("plant_bushLarge", q2, rng.randf() * TAU, rng.randf_range(3.0, 4.2))


func _statue(pos: Vector3, k: int) -> Node3D:
	var pv := Node3D.new()
	pv.position = pos
	_root.add_child(pv)
	var st := _m_block()
	var bb := GeoKit.Batch.new()
	bb.box(st, Vector3(1.1, 0.5, 1.1), Transform3D(Basis(), Vector3(0, 0.25, 0)), 0.05)
	bb.box(st, Vector3(0.82, 1.3, 0.58), Transform3D(Basis(), Vector3(0, 1.15, 0)), 0.08)
	bb.box(st, Vector3(1.0, 0.36, 0.62), Transform3D(Basis(), Vector3(0, 1.95, 0)), 0.1)
	bb.box(st, Vector3(0.46, 0.52, 0.46), Transform3D(Basis(), Vector3(0, 2.4, 0)), 0.08)
	bb.box(st, Vector3(0.6, 0.16, 0.52), Transform3D(Basis(), Vector3(0, 2.72, -0.02)), 0.04)
	bb.box(st, Vector3(0.14, 0.26, 0.4), Transform3D(Basis(Vector3.RIGHT, -0.4), Vector3(0, 2.88, -0.05)), 0.03)
	# mặt: mũi + hai mắt khắc (biết tượng đang nhìn hướng nào)
	bb.box(st, Vector3(0.09, 0.16, 0.12), Transform3D(Basis(), Vector3(0, 2.38, 0.27)), 0.02)
	for sx: float in [-1.0, 1.0]:
		bb.box(_m_ink(), Vector3(0.1, 0.05, 0.02), Transform3D(Basis(), Vector3(sx * 0.1, 2.48, 0.235)), 0.0)
	# hai tay nâng bát
	bb.box(st, Vector3(0.74, 0.16, 0.42), Transform3D(Basis(), Vector3(0, 1.5, 0.42)), 0.04)
	bb.cyl(_m_bronze(), Vector3(0, 1.58, 0.6), Vector3(0, 1.78, 0.6), 0.14, 0.24, 8)
	bb.flush(pv, "Statue%d" % k, VIS, true)
	_cyl_col(pos, 0.62, 2.9)
	return pv


# ---------- Lăng Vua Biển ----------

func _b_tomb() -> void:
	var st := _m_stone()
	var blk := _m_block()
	var rin := _range(Vector2(0, -2.5), 4.5, 5.2)
	var F := rin.y + 0.05
	var lo := _range(Vector2(0, -2.0), 6.5, 6.5).x - 0.8
	var front := 2.5
	# Sàn + bốn tường dày, mái phiến đá
	_box(blk, Vector3(10.0, F - lo, 10.6), Vector3(0, (F + lo) * 0.5, -2.8), 0.0, true, 0.05)
	_box(st, Vector3(1.4, 4.4, 10.6), Vector3(-4.3, F + 2.2, -2.8))
	_box(st, Vector3(1.4, 4.4, 10.6), Vector3(4.3, F + 2.2, -2.8))
	_box(st, Vector3(10.0, 4.4, 1.4), Vector3(0, F + 2.2, -7.4))
	for sx: float in [-1.0, 1.0]:
		_box(st, Vector3(3.6, 4.4, 1.2), Vector3(sx * 3.0, F + 2.2, front - 0.6))
	_box(st, Vector3(2.4, 1.3, 1.2), Vector3(0, F + 3.75, front - 0.6))
	_box(blk, Vector3(10.4, 0.8, 11.0), Vector3(0, F + 4.8, -2.8))
	# Gò lăng bậc cấp: bờ đất hai bên + phía sau, các bậc chồng trên mái (không lấn vào lòng lăng)
	for sx3: float in [-1.0, 1.0]:
		_box(blk, Vector3(2.2, F + 2.8 - lo, 10.0), Vector3(sx3 * 6.1, (F + 2.8 + lo) * 0.5, -3.1), 0.0, true, 0.1)
	_box(blk, Vector3(14.4, F + 2.8 - lo, 2.2), Vector3(0, (F + 2.8 + lo) * 0.5, -9.2), 0.0, true, 0.1)
	var tiers := [[11.6, 10.6, F + 5.2, F + 6.0], [8.6, 8.0, F + 6.0, F + 6.8], [5.4, 5.0, F + 6.8, F + 7.5]]
	for t: Array in tiers:
		var w := float(t[0])
		var d := float(t[1])
		_box(blk, Vector3(w, float(t[3]) - float(t[2]), d), Vector3(0, (float(t[2]) + float(t[3])) * 0.5, front - 0.2 - d * 0.5), 0.0, false, 0.1)
	_box(_m_moss(), Vector3(5.2, 0.15, 4.8), Vector3(0, F + 7.55, front - 0.2 - 2.5), 0.0, false, 0.05, true)
	# Cổng: hai trụ, mi cửa, cửa đá
	for sx2: float in [-1.0, 1.0]:
		_box(blk, Vector3(0.8, 3.8, 0.8), Vector3(sx2 * 1.75, F + 1.9, front + 0.45))
	_box(blk, Vector3(4.6, 0.7, 1.1), Vector3(0, F + 4.15, front + 0.45))
	_door(blk, Vector3(2.4, 3.1, 0.45), Vector3(0, F + 1.55, front - 0.4), 0.0, Vector3(0, -3.15, 0))
	# Dốc từ sân vào cửa
	var gz := front + 4.0
	var gy := _gy(0, gz)
	_ramp(blk, Vector3(0, minf(gy, F), gz), Vector3(0, F, front + 1.4), 2.6)
	# Trong lăng: quan tài đá, rương, đèn
	_box(blk, Vector3(1.3, 1.0, 2.5), Vector3(0, F + 0.5, -3.0))
	_box(st, Vector3(1.45, 0.25, 2.65), Vector3(0, F + 1.12, -3.0), 0.0, false)
	_box(blk, Vector3(0.5, 0.25, 1.6), Vector3(0, F + 1.35, -3.1), 0.0, false, 0.08, true)
	_box(blk, Vector3(0.4, 0.3, 0.35), Vector3(0, F + 1.4, -2.0), 0.0, false, 0.08, true)
	_chest(Vector3(-2.3, F, -5.5), 0.0)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.7, 0.4)
	lt.light_energy = 0.9
	lt.omni_range = 7.0
	lt.shadow_enabled = false
	lt.position = Vector3(0, F + 3.0, -3.0)
	_root.add_child(lt)
	# Sân trước + ba đòn bẩy: sóng, trăng, gió
	var lz := 8.0
	for k in 3:
		var lx := -3.0 + k * 3.0
		var g := _gy(lx, lz)
		_box(blk, Vector3(0.6, 1.2, 0.6), Vector3(lx, g + 0.4, lz))
		_symbol(k, Vector3(lx, g + 0.7, lz + 0.31))
		var pv := Node3D.new()
		pv.position = Vector3(lx, g + 1.05, lz)
		_root.add_child(pv)
		var hb := GeoKit.Batch.new()
		hb.cyl(_m_bronze(), Vector3(-0.32, 0, 0), Vector3(0.32, 0, 0), 0.07, 0.07, 6)
		hb.cyl(_m_bronze(), Vector3(0, 0, 0), Vector3(0, 0.75, 0), 0.05, 0.04, 6)
		hb.box(_m_ink(), Vector3(0.14, 0.14, 0.14), Transform3D(Basis(), Vector3(0, 0.8, 0)), 0.03)
		hb.flush(pv, "Lever%d" % k, 300.0, false)
		var it := _item("lever", Vector3(lx, g + 0.9, lz + 1.2), {"node": pv, "i": k, "r": 1.9})
		_lever_pose(it, has_flag(_id, "solved"), true)
	for k2 in 5:
		var z := front + 1.5 + k2 * 2.2
		_box(blk, Vector3(3.2, 0.2, 2.0), Vector3(0, _gy(0, z) + 0.02, z), 0.0, false, 0.03, true)
	_stele(Vector3(-6.0, _gy(-6.0, 6.0), 6.0), 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k3 in 8:
		var a := rng.randf() * TAU
		var q := Vector3(cos(a) * 11.0, 0, sin(a) * 9.5 - 2.0)
		if q.z > 3.0 and absf(q.x) < 7.0:
			continue
		q.y = _gy(q.x, q.z)
		_model("plant_bushLarge", q, rng.randf() * TAU, rng.randf_range(3.0, 4.0))


## Hình khắc đồng trên trụ đòn bẩy: 0 = sóng, 1 = trăng, 2 = gió.
func _symbol(k: int, c: Vector3) -> void:
	var m := _m_bronze()
	match k:
		0:
			for i in 4:
				var y := 0.08 if i % 2 == 0 else -0.08
				_b.box(m, Vector3(0.12, 0.05, 0.03), Transform3D(Basis(Vector3.BACK, 0.8 if i % 2 == 0 else -0.8), c + Vector3(-0.15 + i * 0.1, y * 0.5, 0)), 0.0)
		1:
			for i2 in 6:
				var a := PI * 0.5 + (i2 - 2.5) * 0.42
				_b.box(m, Vector3(0.07, 0.07, 0.03), Transform3D(Basis(), c + Vector3(cos(a) * 0.16 - 0.04, sin(a) * 0.16, 0)), 0.0)
		_:
			for i3 in 3:
				_b.box(m, Vector3(0.34 - i3 * 0.08, 0.04, 0.03), Transform3D(Basis(), c + Vector3(-0.02 + i3 * 0.03, 0.1 - i3 * 0.1, 0)), 0.0)


# ---------- Hang Triều (cửa hang quay ra biển = +Z) ----------

func _b_cave() -> void:
	var rk := _m_cave()
	var rin := _range(Vector2(0, -7.0), 3.4, 10.6)
	var F := rin.y + 0.05
	var lo := minf(rin.x, _range(Vector2(0, 4.0), 3.0, 2.0).x) - 1.2
	var pool := F - 0.55
	# Sàn: bằng ở cửa, dốc xuống vũng nước, dốc lên, bằng tới cuối hang
	_box(rk, Vector3(6.4, F - lo, 4.5), Vector3(0, (F + lo) * 0.5, 1.25), 0.0, true, 0.04)
	_ramp(rk, Vector3(0, F, -1.0), Vector3(0, pool, -3.2), 6.4, 0.4, false)
	_box(rk, Vector3(6.4, pool - lo, 5.0), Vector3(0, (pool + lo) * 0.5, -5.7), 0.0, true, 0.04)
	_ramp(rk, Vector3(0, pool, -8.2), Vector3(0, F, -10.2), 6.4, 0.4, false)
	_box(rk, Vector3(6.4, F - lo, 8.0), Vector3(0, (F + lo) * 0.5, -14.2), 0.0, true, 0.04)
	var wm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.2, 7.6)
	wm.mesh = pm
	wm.material_override = _m_water()
	wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wm.position = Vector3(0, pool + 0.38, -5.7)
	_root.add_child(wm)
	# Vách hai bên, vách cuối, mái
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for sx: float in [-1.0, 1.0]:
		var z := 3.6
		while z > -18.6:
			var hh := rng.randf_range(6.2, 7.4)
			var th := rng.randf_range(2.2, 2.8)
			_box(rk, Vector3(th, hh - lo + F, 3.2), Vector3(sx * (3.0 + th * 0.5), (lo + F + hh) * 0.5, z - 1.5), rng.randf_range(-0.05, 0.05), true, 0.15)
			z -= 3.0
	_box(rk, Vector3(9.0, 7.5 - lo + F, 2.4), Vector3(0, (lo + F + 7.5) * 0.5, -19.0), 0.0, true, 0.15)
	for k in 7:
		var z2 := 2.0 - k * 3.2
		_box(rk, Vector3(rng.randf_range(10.5, 12.0), 1.3, 3.8), Vector3(rng.randf_range(-0.4, 0.4), F + 5.9 + rng.randf() * 0.4, z2), rng.randf_range(-0.08, 0.08), true, 0.2)
	# Đá phủ ngoài thành gò
	for k2 in 14:
		var side := -1.0 if k2 % 2 == 0 else 1.0
		var z3 := 2.0 - (k2 / 2) * 3.0
		var s := rng.randf_range(2.6, 3.8)
		_rock(Vector3(side * rng.randf_range(6.8, 8.0), F + rng.randf_range(0.5, 3.0), z3), s, k2)
	for k3 in 6:
		_rock(Vector3(rng.randf_range(-3.5, 3.5), F + 7.0 + rng.randf(), 1.0 - k3 * 3.4), rng.randf_range(2.6, 3.6), k3 + 3, false)
	# Song sắt + tường chắn, cần đồng mở song
	var gz := -11.6
	for sx2: float in [-1.0, 1.0]:
		_box(rk, Vector3(1.9, 5.8, 0.9), Vector3(sx2 * 2.15, F + 2.9, gz))
	_box(rk, Vector3(2.6, 2.5, 0.9), Vector3(0, F + 4.55, gz))
	_door(Settlement.m_iron(), Vector3(2.4, 3.3, 0.12), Vector3(0, F + 1.65, gz), 0.0, Vector3(0, 2.6, 0), true)
	var pv := Node3D.new()
	pv.position = Vector3(-2.75, F + 1.3, gz + 1.3)
	pv.rotation.y = PI * 0.5
	_root.add_child(pv)
	_box(rk, Vector3(0.4, 1.6, 0.7), Vector3(-2.85, F + 0.8, gz + 1.3), 0.0, true, 0.05)
	var hb := GeoKit.Batch.new()
	hb.cyl(_m_bronze(), Vector3(0, 0, 0), Vector3(0, 0.8, 0), 0.06, 0.05, 6)
	hb.box(_m_ink(), Vector3(0.16, 0.16, 0.16), Transform3D(Basis(), Vector3(0, 0.85, 0)), 0.03)
	hb.flush(pv, "Lever", 300.0, false)
	var it := _item("lever", Vector3(-1.6, F + 0.9, gz + 1.4), {"node": pv, "i": 0, "r": 1.9})
	_lever_pose(it, has_flag(_id, "solved"), true)
	_chest(Vector3(0, F, -15.8), 0.0)
	# Vách khắc chữ ở bên phải, sau cửa hang
	_box(_m_block(), Vector3(0.2, 1.4, 1.8), Vector3(2.95, F + 1.6, -0.2), 0.0, false, 0.03)
	for k4 in 5:
		_b.box(_m_ink(), Vector3(0.02, 0.05, 1.2), Transform3D(Basis(), Vector3(2.84, F + 2.1 - k4 * 0.22, -0.2)), 0.0)
	_item("stele", Vector3(1.8, F + 0.9, -0.2))
	for p: Vector3 in [Vector3(0, F + 3.6, -4.5), Vector3(0, F + 2.4, -15.0)]:
		var lt := OmniLight3D.new()
		lt.light_color = Color(0.55, 0.75, 0.95) if p.z > -10.0 else Color(1.0, 0.8, 0.45)
		lt.light_energy = 1.1
		lt.omni_range = 9.0
		lt.shadow_enabled = false
		lt.position = p
		_root.add_child(lt)
	# Dốc cát từ bãi lên cửa hang
	var mz := 7.0
	var mg := _gy(0, mz)
	if OS.get_environment("GM_RUIN_TRACE") != "":
		print("  cave F=", snappedf(F, 0.01), " mouth ground=", snappedf(mg, 0.01), " lo=", snappedf(lo, 0.01))
	_ramp(rk, Vector3(0, minf(mg, F), mz), Vector3(0, F, 3.8), 5.4, 0.6)


# ---------- Xác tàu Cánh Diều (thân tàu dọc bờ theo X, +Z = biển) ----------

const W_HEEL := -0.32


func _hull_w(x: float) -> float:
	if x >= 0.0:
		return 3.3 * sqrt(maxf(0.04, 1.0 - pow(x / 12.2, 2.0)))
	return 3.3 * sqrt(maxf(0.42, 1.0 - pow(x / 13.0, 2.0)))


## Điểm trên mạn: x dọc thân, s = mạn (+1 biển / -1 bờ), u = 0 sống tàu .. 1 mép mạn.
func _hp(x: float, s: float, u: float, ho: Vector3) -> Vector3:
	var w := _hull_w(x)
	var y := -0.5 + 3.7 * u + 0.004 * x * x * u
	var z := s * w * (1.0 - pow(1.0 - u, 2.2))
	return ho + Basis(Vector3.RIGHT, W_HEEL) * Vector3(x, y, z)


func _b_wreck() -> void:
	var wood := Settlement.m_old()
	var dark := Settlement.m_dark()
	var ho := Vector3(0, -0.4, 0.6)
	var inside := _range(Vector2(0, 0.2), 8.5, 1.6)
	var H := inside.y + 0.08
	var hole_lo := -3.4
	var hole_hi := 3.4
	var xs: Array = []
	var x := -11.0
	while x <= 11.01:
		xs.append(x)
		x += 1.85
	var NS := 8
	for s: float in [-1.0, 1.0]:
		for k in NS:
			var u0 := float(k) / NS
			var u1 := float(k + 1) / NS
			var um := (u0 + u1) * 0.5
			for i in xs.size() - 1:
				var x0: float = xs[i]
				var x1: float = xs[i + 1]
				var xm := (x0 + x1) * 0.5
				var hole := s < 0.0 and xm > hole_lo and xm < hole_hi and k >= 3
				var broken := s > 0.0 and k >= 6 and (i == 3 or i == 7 or i == 8)
				if hole or broken:
					continue
				var a := _hp(x0 - 0.05, s, um, ho)
				var b := _hp(x1 + 0.05, s, um, ho)
				var tang := _hp(xm, s, u1, ho) - _hp(xm, s, u0, ho)
				var xf := GeoKit.beam_xf(a, b, tang.normalized())
				_b.box(wood if (k + i) % 4 != 0 else dark, Vector3(0.12, tang.length() + 0.04, a.distance_to(b)), xf, 0.02)
		# Va chạm mạn: mỗi khoang một tấm nghiêng
		for i2 in xs.size() - 1:
			var xm2 := (float(xs[i2]) + float(xs[i2 + 1])) * 0.5
			var hole2 := s < 0.0 and xm2 > hole_lo and xm2 < hole_hi
			var ua := 0.15
			var ub := 0.42 if hole2 else 1.0
			if hole2 and _hp(xm2, s, ub, ho).y < H + 0.3:
				continue
			var p0 := _hp(xm2, s, ua, ho)
			var p1 := _hp(xm2, s, ub, ho)
			var along := (_hp(float(xs[i2 + 1]), s, 0.6, ho) - _hp(float(xs[i2]), s, 0.6, ho))
			var zax := along.normalized()
			var yax := (p1 - p0).normalized()
			var xax := yax.cross(zax).normalized()
			yax = zax.cross(xax).normalized()
			var bs := BoxShape3D.new()
			bs.size = Vector3(0.35, p0.distance_to(p1), along.length() + 0.1)
			_col(bs, Transform3D(Basis(xax, yax, zax), (p0 + p1) * 0.5))
	# Sườn tàu lộ ra ở chỗ vỡ
	for i3 in xs.size():
		var xr: float = xs[i3]
		if xr < hole_lo - 1.0 or xr > hole_hi + 1.0:
			continue
		for s2: float in [-1.0, 1.0]:
			for k2 in 6:
				var a2 := _hp(xr, s2, k2 / 6.0, ho)
				var b2 := _hp(xr, s2, (k2 + 1) / 6.0, ho)
				_b.box(dark, Vector3(0.22, 0.2, a2.distance_to(b2) + 0.04), GeoKit.beam_xf(a2, b2), 0.03)
	# Sống mũi, đuôi tàu (vách ván), boong lái còn lại
	var stern_c := _hp(-11.0, 1.0, 0.5, ho).lerp(_hp(-11.0, -1.0, 0.5, ho), 0.5)
	_box_xf(dark, Vector3(0.3, 3.8, _hull_w(-11.0) * 2.0), Transform3D(Basis(Vector3.RIGHT, W_HEEL), stern_c + Vector3(-0.1, 0, 0)), true, 0.03)
	var bow := _hp(11.5, 1.0, 0.0, ho)
	_b.beam(dark, bow + Vector3(-0.5, 0, 0), _hp(12.6, 1.0, 1.0, ho).lerp(_hp(12.6, -1.0, 1.0, ho), 0.5) + Vector3(1.2, 0.6, 0), 0.35, 0.35)
	var deck_c := _hp(-8.4, 1.0, 1.0, ho).lerp(_hp(-8.4, -1.0, 1.0, ho), 0.5)
	_box_xf(wood, Vector3(5.0, 0.22, _hull_w(-8.4) * 2.0 - 0.3), Transform3D(Basis(Vector3.RIGHT, W_HEEL), deck_c - Basis(Vector3.RIGHT, W_HEEL) * Vector3(0, 0.12, 0)), true, 0.03)
	for k3 in 5:
		var dx := -5.5 + k3 * 0.9
		if k3 == 2:
			continue
		var dc := _hp(dx, 1.0, 1.0, ho).lerp(_hp(dx, -1.0, 1.0, ho), 0.5)
		_b.box(wood, Vector3(0.4, 0.12, _hull_w(dx) * 2.0 * (0.4 + 0.15 * k3)), Transform3D(Basis(Vector3.RIGHT, W_HEEL), dc + Basis(Vector3.RIGHT, W_HEEL) * Vector3(0, -0.1, 0.8)), 0.02)
	# Sàn khoang (bằng phẳng), dốc ván từ bãi qua chỗ vỡ
	var zc := ho.z + (H - ho.y) / cos(W_HEEL) * sin(W_HEEL)
	_box(wood, Vector3(18.0, maxf(0.3, H - inside.x + 0.4), 2.6), Vector3(-0.5, H - maxf(0.3, H - inside.x + 0.4) * 0.5, zc), 0.0, true, 0.02)
	var oz := -5.6
	_ramp(wood, Vector3(0.0, _gy(0.0, oz), oz), Vector3(0.0, H, zc - 1.5), 2.2, 0.25)
	# Cột buồm gãy nằm trên cát
	var m0 := _hp(2.0, 1.0, 1.0, ho).lerp(_hp(2.0, -1.0, 1.0, ho), 0.5)
	var m1 := Vector3(13.5, _gy(13.5, -3.5) + 0.35, -3.5)
	_b.cyl(wood, m0, m1, 0.3, 0.24, 10)
	_box_xf(wood, Vector3(0.5, 0.5, m0.distance_to(m1)), GeoKit.beam_xf(m0, m1), true, 0.0)
	var yard_c := m0.lerp(m1, 0.6)
	_b.beam(wood, yard_c + Vector3(-1.2, 0.2, -3.2), yard_c + Vector3(1.4, 0.0, 3.0), 0.2, 0.2)
	# Nhật ký trên thùng, rương ở đuôi
	var crate := Vector3(-3.6, H, zc + 0.5)
	_box(dark, Vector3(0.8, 0.8, 0.8), crate + Vector3(0, 0.4, 0), 0.2)
	_box(GeoKit.flat("ruin_book", Color(0.45, 0.16, 0.10), 0.8), Vector3(0.42, 0.08, 0.3), crate + Vector3(0, 0.84, 0), 0.4, false, 0.01, true)
	_item("stele", crate + Vector3(0.0, 0.9, -1.1), {"r": 2.0})
	_chest(Vector3(-8.2, H, zc), PI * 0.5)
	# Thùng vỡ, ván rơi quanh xác
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for k4 in 9:
		var q := Vector3(rng.randf_range(-12.0, 12.0), 0, rng.randf_range(-7.0, -4.5))
		q.y = _gy(q.x, q.z)
		if absf(q.x) < 2.5:
			continue
		if k4 % 3 == 0:
			_box(dark, Vector3(0.8, 0.7, 0.8), q + Vector3(0, 0.25, 0), rng.randf() * TAU, true, 0.04)
		else:
			_box(wood, Vector3(0.3, 0.08, rng.randf_range(1.4, 2.6)), q + Vector3(0, 0.05, 0), rng.randf() * TAU, false, 0.01, true)


# ---------- Tượng Người Gác Biển (+Z = biển) ----------

func _b_colossus() -> void:
	var st := _m_block()
	var mos := _m_stone()
	var pr := _range(Vector2(0, -2.0), 3.6, 3.6)
	var top := pr.y + 2.6
	var lo := pr.x - 0.8
	_box(st, Vector3(7.2, top - lo, 7.2), Vector3(0, (top + lo) * 0.5, -2.0), 0.0, true, 0.1)
	_box(mos, Vector3(7.6, 0.4, 7.6), Vector3(0, top - 0.1, -2.0), 0.0, false, 0.08)
	# Hai bàn chân + cẳng chân gãy
	var legs := [[-1.6, 5.6], [1.6, 3.8]]
	for lg: Array in legs:
		var lx := float(lg[0])
		var lh := float(lg[1])
		_box(st, Vector3(1.5, 0.9, 2.7), Vector3(lx, top + 0.45, -2.0 + 0.2), 0.0, true, 0.15)
		_box(st, Vector3(1.25, lh, 1.4), Vector3(lx, top + 0.9 + lh * 0.5, -2.4), 0.0, true, 0.12)
		_box(st, Vector3(1.0, 0.6, 1.1), Vector3(lx + 0.1, top + 0.9 + lh + 0.2, -2.3), 0.4, false, 0.1)
	# Dốc đá vụn lên bệ (bên phải)
	var rz := 7.0
	_ramp(st, Vector3(2.8, _gy(2.8, rz), rz), Vector3(2.8, top, 1.9), 1.9, 0.6)
	# Thân đổ nằm nghiêng phía trái
	var tc := Vector3(-6.5, 0, 6.5)
	tc.y = _gy(tc.x, tc.z) + 0.9
	_box(st, Vector3(4.4, 2.8, 7.2), tc, 0.55, true, 0.3)
	_box(st, Vector3(6.4, 1.6, 2.2), tc + Basis(Vector3.UP, 0.55) * Vector3(0, 0.6, 3.0), 0.55, true, 0.3)
	var a0 := tc + Basis(Vector3.UP, 0.55) * Vector3(-3.2, 0.3, 3.4)
	var a1 := a0 + Basis(Vector3.UP, 0.55) * Vector3(-1.5, -0.6, 4.0)
	a1.y = _gy(a1.x, a1.z) + 0.6
	_b.cyl(st, a0, a1, 0.8, 0.7, 10)
	_box_xf(st, Vector3(1.4, 1.4, a0.distance_to(a1)), GeoKit.beam_xf(a0, a1), true, 0.0)
	_box(st, Vector3(1.6, 0.9, 1.8), a1 + Vector3(0.6, -0.1, 0.6), 0.9, true, 0.2)
	# Đầu nằm ngửa, mặt nhìn trời, vương miện sóng
	var hc := Vector3(7.5, 0, 11.5)
	hc.y = _gy(hc.x, hc.z) + 1.3
	var hb := Basis(Vector3.UP, -0.4)
	_box_xf(st, Vector3(3.8, 3.2, 4.4), Transform3D(hb, hc), true, 0.5)
	var fy := hc.y + 1.6
	_box_xf(st, Vector3(0.8, 0.7, 1.7), Transform3D(hb, hc + hb * Vector3(0, 1.9, 0.5)), false, 0.25)
	_box_xf(st, Vector3(3.0, 0.4, 0.5), Transform3D(hb, hc + hb * Vector3(0, 1.75, -0.6)), false, 0.15)
	for sx: float in [-1.0, 1.0]:
		_box_xf(_m_ink(), Vector3(0.8, 0.1, 0.45), Transform3D(hb, Vector3(0, fy + 0.02, 0) + Vector3(hc.x, 0, hc.z) + hb * Vector3(sx * 0.85, 0, -0.15)), false, 0.0)
	_box_xf(_m_ink(), Vector3(1.2, 0.1, 0.18), Transform3D(hb, Vector3(hc.x, fy + 0.02, hc.z) + hb * Vector3(0, 0, 1.55)), false, 0.0)
	for k in 5:
		var off := hb * Vector3(-1.6 + k * 0.8, -0.2, -2.6)
		_box_xf(mos, Vector3(0.55, 1.4 + (k % 2) * 0.5, 1.0), Transform3D(hb * Basis(Vector3.RIGHT, 0.3), hc + off), k % 2 == 0, 0.15)
	for k2 in 4:
		var bo := hb * Vector3(-1.2 + k2 * 0.8, -0.6, 2.6 + (k2 % 2) * 0.3)
		_box_xf(st, Vector3(0.6, 1.0, 1.1), Transform3D(hb * Basis(Vector3.RIGHT, -0.5), hc + bo), false, 0.2, true)
	_chest(Vector3(0, top, 0.6), 0.0)
	# Chữ khắc mặt trước bệ
	var pz := 1.62
	_box(_m_ink(), Vector3(2.6, 0.06, 0.02), Vector3(-1.4, top - 0.9, pz), 0.0, false, 0.0)
	_box(_m_ink(), Vector3(2.2, 0.06, 0.02), Vector3(-1.6, top - 1.2, pz), 0.0, false, 0.0)
	_box(_m_ink(), Vector3(2.4, 0.06, 0.02), Vector3(-1.5, top - 1.5, pz), 0.0, false, 0.0)
	var sz := 3.0
	_item("stele", Vector3(-1.5, _gy(-1.5, sz) + 0.9, sz), {"r": 2.4})
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	for k3 in 9:
		var q := Vector3(rng.randf_range(-11.0, 11.0), 0, rng.randf_range(-9.0, 13.0))
		if q.distance_to(Vector3(0, 0, -2)) < 6.0 or q.distance_to(Vector3(hc.x, 0, hc.z)) < 4.0 or q.distance_to(Vector3(tc.x, 0, tc.z)) < 5.0 or (absf(q.x - 2.8) < 2.0 and q.z > 0.0):
			continue
		q.y = _gy(q.x, q.z)
		_rock(q - Vector3(0, 0.2, 0), rng.randf_range(0.6, 1.3), k3, rng.randf() < 0.5)


# ---------- Tháp Mỏm Đá (lục địa, +Z = biển, cửa quay vào đất liền) ----------

func _b_tower() -> void:
	var st := _m_stone()
	var blk := _m_block()
	var R := 5.2
	var rin := _range(Vector2.ZERO, 3.8, 3.8)
	var F := rin.y + 0.05
	var lo := _range(Vector2.ZERO, R, R).x - 1.0
	_b.cyl(blk, Vector3(0, lo, 0), Vector3(0, F, 0), R - 0.4, R - 0.4, 18)
	var cy := CylinderShape3D.new()
	cy.radius = R - 0.4
	cy.height = F - lo
	_col(cy, Transform3D(Basis(), Vector3(0, (F + lo) * 0.5, 0)))
	var n := 22
	var door_a := atan2(-1.0, 0.0)          # cửa về -Z
	var fall_a := atan2(1.0, 0.25)          # phía sập: về biển
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in n:
		var a := TAU * (i + 0.5) / n
		var dv := Vector2(cos(a), sin(a))
		var p := dv * R
		var chord := 2.0 * R * sin(PI / n) + 0.14
		var yaw := atan2(dv.x, dv.y)
		var dd := absf(wrapf(a - door_a, -PI, PI))
		var df := absf(wrapf(a - fall_a, -PI, PI))
		var hgt := rng.randf_range(9.5, 11.5)
		if df < 0.8:
			hgt = lerpf(1.2, 6.0, df / 0.8) + rng.randf_range(-0.3, 0.5)
		var g := minf(_gy(p.x, p.y), F) - 0.8
		if dd < PI / n * 1.2:
			_box(st, Vector3(chord, F + hgt - (F + 3.0), 1.1), Vector3(p.x, F + 3.0 + (hgt - 3.0) * 0.5, p.y), yaw)
			_box(blk, Vector3(chord, F - g, 1.1), Vector3(p.x, (F + g) * 0.5, p.y), yaw)
			continue
		_box(st, Vector3(chord, F + hgt - g, 1.1), Vector3(p.x, (F + hgt + g) * 0.5, p.y), yaw, true, 0.07)
		if hgt > 5.0 and i % 4 == 1:
			_box(_m_ink(), Vector3(0.6, 1.0, 0.3), Vector3(p.x, F + hgt - 2.2, p.y) + Vector3(dv.x, 0, dv.y) * 0.45, yaw, false, 0.0)
	# Dốc xoắn men tường trong, lên sàn gác
	var rc := 3.45
	var a_s := door_a + 0.6
	var turns := 0.82
	var segs := 22
	var rise := 7.2
	var da := TAU * turns / segs
	for k in segs:
		var a0 := a_s + k * da
		var a1 := a0 + da
		var p0 := Vector3(cos(a0) * rc, F + rise * k / segs, sin(a0) * rc)
		var p1 := Vector3(cos(a1) * rc, F + rise * (k + 1) / segs, sin(a1) * rc)
		var xf := GeoKit.beam_xf(p0, p1)
		xf.origin -= xf.basis.y * 0.18
		_box_xf(blk, Vector3(1.6, 0.36, p0.distance_to(p1) + 0.12), xf, true, 0.03)
		if k % 3 == 0:
			var mid := (p0 + p1) * 0.5
			var pr := Vector3(mid.x, 0, mid.z).normalized() * 4.35
			_box(blk, Vector3(0.5, mid.y - F, 0.5), Vector3(pr.x, F + (mid.y - F) * 0.5, pr.z), 0.0, false, 0.03)
	var a_e := a_s + TAU * turns
	var top := F + rise
	var pc := Vector3(cos(a_e + 0.42), 0, sin(a_e + 0.42)) * 2.5
	_box(blk, Vector3(3.6, 0.4, 3.6), Vector3(pc.x, top - 0.2, pc.z), atan2(pc.x, pc.z), true, 0.05)
	_chest(Vector3(pc.x, top, pc.z) - pc.normalized() * 0.5, atan2(-pc.x, -pc.z))
	# Lửa hiệu nguội trên sàn gác
	var bz := Vector3(pc.x, top, pc.z) + pc.normalized() * 1.0
	_b.cyl(_m_bronze(), bz, bz + Vector3(0, 0.5, 0), 0.4, 0.6, 10)
	_stele(Vector3(-2.6, _gy(-2.6, -7.8), -7.8), PI)
	# Đá vụn đổ ra phía biển
	for k2 in 14:
		var fa := fall_a + rng.randf_range(-0.6, 0.6)
		var d := rng.randf_range(R + 0.6, R + 6.5)
		var q := Vector3(cos(fa) * d, 0, sin(fa) * d)
		q.y = _gy(q.x, q.z)
		var sz := Vector3(rng.randf_range(0.5, 1.1), rng.randf_range(0.35, 0.7), rng.randf_range(0.5, 1.0))
		_box(st, sz, q + Vector3(0, sz.y * 0.3, 0), rng.randf() * TAU, k2 % 3 == 0, 0.08, true)


# ---------- Vòng Đá Ba Gió (lục địa, yaw = 0: +X đông, +Z nam) ----------

func _b_circle() -> void:
	var st := _m_block()
	var mos := _m_stone()
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var R := 10.5
	var lintel_pairs := [2, 7]
	var tops: Array = []
	for i in 12:
		var a := TAU * i / 12.0 + 0.13
		var p := Vector3(cos(a) * R, 0, sin(a) * R)
		p.y = _gy(p.x, p.z)
		var h := rng.randf_range(3.2, 4.6)
		var yaw := atan2(p.x, p.z) + PI * 0.5
		if i == 5 or i == 10:
			# đá đổ nằm
			var lp := p + Vector3(cos(a + 0.4), 0, sin(a + 0.4)) * 1.2
			_box(st, Vector3(1.3, 0.9, h), lp + Vector3(0, 0.3, 0), yaw + 0.5, true, 0.12)
			tops.append(-1.0)
			continue
		var tilt := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, rng.randf_range(-0.06, 0.06))
		_box_xf(st, Vector3(1.4, h + 1.0, 0.9), Transform3D(tilt, p + Vector3(0, (h - 1.0) * 0.5, 0)), true, 0.14)
		if rng.randf() < 0.5:
			_box_xf(mos, Vector3(1.45, 0.14, 0.95), Transform3D(tilt, p + Vector3(0, h + 0.02, 0)), false, 0.04, true)
		tops.append(p.y + h)
	for li: int in lintel_pairs:
		var a0 := TAU * li / 12.0 + 0.13
		var a1 := TAU * (li + 1) / 12.0 + 0.13
		var y := minf(float(tops[li]), float(tops[li + 1]))
		if y < 0.0:
			continue
		var p0 := Vector3(cos(a0) * R, y + 0.35, sin(a0) * R)
		var p1 := Vector3(cos(a1) * R, y + 0.35, sin(a1) * R)
		_box_xf(st, Vector3(1.0, 0.7, p0.distance_to(p1) + 1.2), GeoKit.beam_xf(p0, p1), true, 0.1)
	# Bàn đá giữa vòng: hộp rỗng, nắp nặng trượt ra khi đủ ba lửa
	var g := _range(Vector2.ZERO, 1.6, 1.2).y
	var cw := 2.8
	var cd := 2.0
	var ch := 1.15
	_box(st, Vector3(cw, 0.4, cd), Vector3(0, g + 0.0, 0))
	for sx: float in [-1.0, 1.0]:
		_box(st, Vector3(0.3, ch, cd), Vector3(sx * (cw * 0.5 - 0.15), g + ch * 0.5, 0))
		_box(st, Vector3(cw, ch, 0.3), Vector3(0, g + ch * 0.5, sx * (cd * 0.5 - 0.15)))
	var lid := Node3D.new()
	lid.position = Vector3(0, g + ch + 0.17, 0)
	_root.add_child(lid)
	var lb := GeoKit.Batch.new()
	lb.box(st, Vector3(cw + 0.2, 0.34, cd + 0.2), Transform3D(), 0.06)
	for k in 3:
		lb.box(_m_ink(), Vector3(1.6 - k * 0.4, 0.02, 0.06), Transform3D(Basis(Vector3.UP, k * PI / 3.0), Vector3(0, 0.18, 0)), 0.0)
	lb.flush(lid, "Lid", VIS, true)
	var lbody := StaticBody3D.new()
	lbody.collision_layer = 1
	lbody.collision_mask = 0
	lid.add_child(lbody)
	var lcs := CollisionShape3D.new()
	var lbs := BoxShape3D.new()
	lbs.size = Vector3(cw + 0.2, 0.34, cd + 0.2)
	lcs.shape = lbs
	lbody.add_child(lcs)
	var move := Vector3(cw + 0.6, -(ch + 0.17) + 0.25, 0.4)
	(_L["doors"] as Array).append({"node": lid, "shape": lcs, "move": move})
	_item("lid", Vector3(0, g + 0.9, cd * 0.5 + 1.1), {"r": 2.6})
	_chest(Vector3(0, g + 0.2, 0), 0.0)
	# Ba bát lửa: đông, nam, tây
	var dirs := [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	for i2 in 3:
		var dv: Vector3 = dirs[i2]
		var bp := dv * 6.5
		bp.y = _gy(bp.x, bp.z)
		_box(st, Vector3(0.9, 1.1, 0.9), bp + Vector3(0, 0.45, 0))
		_b.cyl(_m_bronze(), bp + Vector3(0, 1.0, 0), bp + Vector3(0, 1.35, 0), 0.35, 0.58, 10)
		var fn := _fire(bp + Vector3(0, 1.3, 0), i2, has_flag(_id, "solved"), 2.4)
		_item("fire", bp - dv * 1.2 + Vector3(0, 0.9, 0), {"node": fn, "i": i2, "r": 2.0})
	if not has_flag(_id, "solved"):
		_st(_id)["seq"] = []
	# Bia phía bắc (-Z), mặt quay vào giữa vòng
	var sp := Vector3(0, 0, -7.2)
	sp.y = _gy(sp.x, sp.z)
	_stele(sp, 0.0)
	for k2 in 6:
		var a2 := rng.randf() * TAU
		var q := Vector3(cos(a2), 0, sin(a2)) * rng.randf_range(13.0, 15.0)
		q.y = _gy(q.x, q.z)
		_model("plant_bushLarge", q, rng.randf() * TAU, rng.randf_range(2.6, 3.6))


# ================= Kịch bản thử (GM_SCENE=ruins) =================

## Dịch chuyển tới từng nơi, kiểm phát hiện / đọc bia / giải đố / mở rương / va chạm, in RUINS OK x/y.
func run_test() -> void:
	var w := world
	var ch: PlayerCharacter = w.get("character")
	var hud: Node = w.get("hud")
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	var dn: Variant = w.get("daynight")
	if dn != null:
		(dn as Node).call("set_hour", 10.0)
	var wx: Variant = w.get("weather")
	if wx != null:
		(wx as Node).call("set_state", "clear", true)
	Game.ruins = {}
	Game.map_spot = {}
	Game.map_pieces = 0
	var bad := 0
	print("RUINS spots=", spots.size(), "/", ORDER.size())
	for id: String in ORDER:
		if not spots.has(id):
			print("RUINS MISSING ", id)
			bad += 1
	var g_all := Game.gold
	for id: String in ORDER:
		if not spots.has(id):
			continue
		var sp: Vector3 = spots[id]["pos"]
		var yaw := float(spots[id]["yaw"])
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		# Đưa tàu ra biển trước mặt công trình, lên bờ, đặt người ở cách 30 m.
		var sea := sp
		for k in 200:
			sea = sp + fwd * (60.0 + k * 10.0)
			if bool(w.call("is_open_sea", sea, 30.0)):
				break
		var ship: Ship = w.get("player_ship")
		ship.global_position = Vector3(sea.x, 0, sea.z)
		w.call("_enter_sail")
		await _wait(0.3)
		var isl := _island_of(id)
		var ml: Mainland = w.get("mainland")
		w.call("_do_land", {"type": "beach", "island": isl if isl != null else ml.proxy, "point": sp})
		var start := sp + fwd * 28.0
		start.y = float(w.call("terrain_height", start)) + 0.6
		if str(SITES[id]["kind"]) == "cave" or str(SITES[id]["kind"]) == "wreck":
			start = sp + fwd * 12.0 - Vector3(fwd.z, 0, -fwd.x) * 8.0
			start.y = maxf(float(w.call("terrain_height", start)), Waves.height(start.x, start.z)) + 0.6
		ch.place(start, atan2(-fwd.x, -fwd.z))
		var t0 := 0.0
		while not _live.has(id) and t0 < 5.0:
			await get_tree().process_frame
			t0 += get_process_delta_time()
		await _wait(0.8)
		var seen := has_flag(id, "seen")
		var near_tp := func(idx: int) -> void:
			var at := item_pos(id, idx)
			var q := at
			q.y = at.y - 0.9 + 0.15
			ch.place(q, 0.0)
		# Bia / chữ khắc: đứng tại chỗ, phải hiện đúng lời nhắc, F đọc.
		var si := item_index(id, "stele")
		var stele_ok := false
		if si >= 0:
			near_tp.call(si)
			await _wait(0.5)
			var fo: Dictionary = w.get("_foot_opt")
			stele_ok = str(fo.get("type", "")) == "ruin" and int(fo.get("idx", -1)) == si
			w.call("_interact")
			await _wait(0.2)
			for k2 in 4:
				if str(hud.get("modal")) == "dialogue":
					hud.call("advance_dialogue")
			stele_ok = stele_ok and has_flag(id, "stele")
		# Câu đố
		var kind := str(SITES[id]["kind"])
		var blocked_before := true
		if bool(SITES[id].get("puzzle", false)):
			var ci := item_index(id, "chest")
			if ci >= 0:
				blocked_before = not _usable(id, (_live[id]["items"] as Array)[ci])
			match kind:
				"temple":
					# Đi thẳng vào điện trong khi cửa đóng: phải bị chặn.
					var root: Node3D = _live[id]["root"]
					var a_in := root.global_transform * Vector3(0, 0, -1.6)
					a_in.y = (root.global_transform * Vector3(0, 0, 0)).y + 6.0
					var hit := root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a_in, a_in - Vector3(0, 12, 0), 1))
					if not hit.is_empty():
						ch.place((hit["position"] as Vector3) + Vector3(0, 0.3, 0), yaw)
						await _wait(0.3)
						Input.action_press("move_fwd")
						await _wait(1.6)
						Input.action_release("move_fwd")
						var lp := root.global_transform.affine_inverse() * ch.global_position
						print("RUINS temple door blocks: local_z=", snappedf(lp.z, 0.01), " ok=", lp.z > -3.9)
						if lp.z <= -3.9:
							bad += 1
						ch.cam_pitch = -0.35
						await _shot("ruin_temple_in")
					for k3 in 3:
						var idx := item_index(id, "statue", k3)
						var it: Dictionary = (_live[id]["items"] as Array)[idx]
						var guard := 0
						while int(_st(id)["rot"][k3]) != int(it["want"]) and guard < 4 and not has_flag(id, "solved"):
							use(id, idx)
							guard += 1
							await _wait(0.1)
				"tomb":
					use(id, item_index(id, "lever", 0))
					var reset := (_st(id)["seq"] as Array).is_empty()
					print("RUINS tomb wrong order resets=", reset)
					if not reset:
						bad += 1
					await _wait(0.7)
					for li: int in TOMB_ORDER:
						use(id, item_index(id, "lever", li))
						await _wait(0.1)
				"cave":
					use(id, item_index(id, "lever", 0))
				"circle":
					use(id, item_index(id, "fire", 2))
					print("RUINS circle wrong order resets=", (_st(id)["seq"] as Array).is_empty())
					await _wait(1.0)
					for fi: int in FIRE_ORDER:
						use(id, item_index(id, "fire", fi))
						await _wait(0.1)
			await _wait(2.6)
		var solved := has_flag(id, "solved") or not bool(SITES[id].get("puzzle", false))
		# Rương
		var g0 := Game.gold
		var ci2 := item_index(id, "chest")
		var chest_ok := false
		if ci2 >= 0:
			near_tp.call(ci2)
			await _wait(0.5)
			var fo2: Dictionary = w.get("_foot_opt")
			var prompt_ok := str(fo2.get("type", "")) == "ruin" and int(fo2.get("idx", -1)) == ci2
			if OS.get_environment("GM_SHOT") != "":
				var root2: Node3D = _live[id]["root"]
				ch.cam_yaw = atan2(ch.global_position.x - root2.global_position.x, ch.global_position.z - root2.global_position.z)
				ch.cam_pitch = -0.3
				await _wait(0.6)
				await _shot("ruin_" + id)
			w.call("_interact")
			await _wait(0.2)
			chest_ok = has_flag(id, "chest") and Game.gold > g0
			if not prompt_ok:
				print("RUINS chest prompt mismatch ", id, " opt=", fo2.get("text", "-"))
		var walk_ok: bool = await _walk_test(id)
		var fps := Engine.get_frames_per_second()
		var ok := seen and stele_ok and solved and chest_ok and explored(id) and blocked_before and walk_ok
		print("RUINS ", id, " seen=", seen, " stele=", stele_ok, " locked_before=", blocked_before, " solved=", solved, " chest=", chest_ok, " gold+", Game.gold - g0, " walk=", walk_ok, " fps=", fps, " ok=", ok)
		if not ok:
			bad += 1
	# Xa hẳn thì huỷ hình khối
	var ship2: Ship = w.get("player_ship")
	w.call("_enter_sail")
	ship2.global_position = Vector3(0, 0, 0)
	ship2.anchored = true
	await _wait(1.0)
	var near_live := 0
	for id2: String in _live:
		var sp2: Vector3 = spots[id2]["pos"]
		if Vector2(sp2.x, sp2.z).length() > FREE_R + 50.0:
			near_live += 1
	print("RUINS streaming live=", _live.size(), " stale=", near_live, " build_ms_max=", snappedf(build_ms_max, 0.1))
	if OS.get_environment("GM_SHOT") != "":
		hud.call("toggle_map")
		await _wait(0.5)
		await _shot("ruin_map")
		hud.call("close_modal")
	# Bán đồ cổ khi cập cảng
	var g1 := Game.gold
	var islands: Array = w.get("islands")
	w.call("_do_land", {"type": "port", "island": islands[0]})
	await _wait(0.8)
	var sold := 0
	for id3: String in ORDER:
		if has_flag(id3, "sold"):
			sold += 1
	print("RUINS relics sold=", sold, " gold+", Game.gold - g1, " total gold+", Game.gold - g_all, " map_pieces=", Game.map_pieces, " all=", has_flag("_all", "done"))
	# Lưu / nạp: Game.ruins đi qua JSON vẫn nguyên
	var before := JSON.stringify(Game.ruins)
	var back := clean(JSON.parse_string(before))
	print("RUINS save roundtrip=", JSON.stringify(back) == before)
	if OS.get_environment("GM_NOSAVE") == "":
		Game.save_game()
		Game.ruins = {}
		Game.load_game()
		print("RUINS file roundtrip=", JSON.stringify(Game.ruins) == before)
	print("RUINS OK %d/%d bad=%d" % [done_count(), ORDER.size(), bad] if bad == 0 else "RUINS FAIL %d/%d bad=%d" % [done_count(), ORDER.size(), bad])  # no-tr


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shot(suffix: String) -> void:
	var path := OS.get_environment("GM_SHOT")
	if path == "":
		return
	path = path.replace(".png", "_" + suffix + ".png")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)


## Đi bộ thật (bằng phím) qua lối chính sau khi đã giải đố: phải tới được chỗ cần tới, không kẹt, không xuyên.
func _walk_test(id: String) -> bool:
	var ch: PlayerCharacter = world.get("character")
	var root: Node3D = _live[id]["root"]
	var xf := root.global_transform
	var kind := str(SITES[id]["kind"])
	var from := Vector3.ZERO
	var dir := Vector3(0, 0, -1)
	var secs := 3.0
	var goal := func(_l: Vector3) -> bool: return true
	_root = root
	_isl = _island_of(id)
	var wreck_h := _range(Vector2(0, 0.2), 8.5, 1.6).y - 0.4
	var col_top := _range(Vector2(0, -2.0), 3.6, 3.6).y + 2.2
	var temple_top := _range(Vector2.ZERO, 12.5, 12.5).y + 2.2
	_root = null
	_isl = null
	match kind:
		"temple":
			from = Vector3(1.6, 0, float(_live[id].get("ramp_z", 17.0)) + 0.8)
			secs = 9.0
			goal = func(l: Vector3) -> bool: return l.z < -4.6
		"tomb":
			from = Vector3(0, 0, 7.1)
			secs = 3.5
			goal = func(l: Vector3) -> bool: return l.z < -0.5
		"cave":
			from = Vector3(0, 0, 7.5)
			secs = 7.0
			goal = func(l: Vector3) -> bool: return l.z < -13.0
		"wreck":
			from = Vector3(0, 0, -6.8)
			dir = Vector3(0, 0, 1)
			secs = 2.5
			goal = func(l: Vector3) -> bool: return l.z > -1.2 and l.y > wreck_h
		"colossus":
			from = Vector3(2.8, 0, 7.8)
			secs = 3.5
			goal = func(l: Vector3) -> bool: return l.y > col_top
		"tower":
			return await _walk_spiral(id)
		_:
			return true
	var g := xf * from
	var hit := root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(g + Vector3(0, 30, 0), g - Vector3(0, 30, 0), 1))
	g.y = maxf(float(world.call("terrain_height", g)), (hit["position"] as Vector3).y if not hit.is_empty() else -99.0) + 0.3
	var dg := xf.basis * dir
	ch.place(g, atan2(-dg.x, -dg.z))
	await _wait(0.3)
	Input.action_press("move_fwd")
	var t := 0.0
	var reached := false
	while t < secs:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if goal.call(xf.affine_inverse() * ch.global_position):
			reached = true
			break
		var lc := xf.affine_inverse() * ch.global_position
		if kind == "temple" and lc.z < -0.8:
			# qua bàn thờ rồi thì rẽ vào giữa ô cửa điện trong
			var dg2 := xf.basis * (Vector3(0, 0, -5.5) - Vector3(lc.x, 0, lc.z))
			ch.cam_yaw = atan2(-dg2.x, -dg2.z)
		if OS.get_environment("GM_RUIN_TRACE") != "" and int(t * 30.0) % 8 == 0:
			var lt := xf.affine_inverse() * ch.global_position
			print("  trace ", id, " t=", snappedf(t, 0.1), " ", Vector3(snappedf(lt.x, 0.01), snappedf(lt.y, 0.01), snappedf(lt.z, 0.01)), " floor=", ch.is_on_floor())
	Input.action_release("move_fwd")
	var l2 := xf.affine_inverse() * ch.global_position
	if not reached:
		print("RUINS walk ", id, " stuck at local ", Vector3(snappedf(l2.x, 0.1), snappedf(l2.y, 0.1), snappedf(l2.z, 0.1)), " level=", ch.level)
	return reached


## Tháp: lái theo dốc xoắn tới sàn gác.
func _walk_spiral(id: String) -> bool:
	var ch: PlayerCharacter = world.get("character")
	var root: Node3D = _live[id]["root"]
	var xf := root.global_transform
	_root = root
	_isl = null
	var F := _range(Vector2.ZERO, 3.8, 3.8).y + 0.05
	_root = null
	var a_s := atan2(-1.0, 0.0) + 0.6
	var rc := 3.45
	var start := xf * Vector3(cos(a_s - 0.25) * rc, F + 0.4, sin(a_s - 0.25) * rc)
	ch.place(start, 0.0)
	await _wait(0.3)
	Input.action_press("move_fwd")
	var t := 0.0
	var top := 0.0
	while t < 16.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var l := xf.affine_inverse() * ch.global_position
		var a := atan2(l.z, l.x)
		var r := Vector2(l.x, l.z).length()
		var d := Vector3(-sin(a), 0, cos(a)) + Vector3(cos(a), 0, sin(a)) * clampf(rc - r, -0.6, 0.6)
		var dg := xf.basis * d
		ch.cam_yaw = atan2(-dg.x, -dg.z)
		top = maxf(top, l.y - F)
		if l.y - F > 6.9:
			break
	Input.action_release("move_fwd")
	if top < 6.9:
		var l2 := xf.affine_inverse() * ch.global_position
		print("RUINS walk ", id, " spiral max rise ", snappedf(top, 0.1), " at ", Vector3(snappedf(l2.x, 0.1), snappedf(l2.y - F, 0.1), snappedf(l2.z, 0.1)))
	return top >= 6.9
