extends Node
## Nhiệm vụ: hợp đồng nhận ở quán rượu (ám sát, cướp tàu, kho báu, do thám) và chuỗi cốt truyện hai hồi
## ("Tấm hải đồ rách", "Người Sóng Đá"). world.gd tạo node này sau HUD và gọi các hàm on_* qua quest_event(...).
## Tiến độ lưu trong Game.quests: {"active": [...], "story": int, "done": int, "seq": int, "board": [...]}.

const MAX_CONTRACTS := 3

const CAPTAIN_NAMES := ["Râu Sắt Bảy Ngón", "Ba Sẹo", "Lão Mắt Chột", "Cá Nhám Đen", "Tư Móc Câu", "Năm Thùng Rượu",   # no-tr
	"Bà Chúa Sóng", "Hai Lưỡi Dao", "Sáu Răng Vàng", "Gã Không Tai"]   # no-tr
const SHIP_NAMES := ["Bạch Hạc", "Hắc Ưng", "Gió Nồm", "Rồng Xám", "Sao Bắc", "Cánh Diều", "Hải Mã", "Kim Ngư"]   # no-tr

## Chuỗi cốt truyện hai hồi. Mỗi bước là một mục tiêu:
##   "talk"        nói chuyện với chủ quán ở cảng chỉ định ("npc" = tên người khác ở đó, vd. người giữ gác chuông;
##                 nếu không có người đó thì vẫn hỏi chủ quán).
##   "scout" / "assassinate" / "ship" / "treasure" như hợp đồng ("island" rỗng = chọn đảo có trại xa người chơi).
##   "ruin"        xong khi Game.ruins[site] có cờ "flag" (ruins.gd báo qua on_ruin_flag); có sẵn lúc bắt đầu thì xong ngay.
##   "legend"      xong khi chiến hạm huyền thoại "legend" bị đánh chìm / chiếm (world._award_legend báo on_legend_down);
##                 đã hạ từ trước thì nó vẫn hiện lại cho bước này (không thưởng lần hai, chỉ thưởng nhiệm vụ).
## "after": câu hiện thêm khi xong bước (manh mối dẫn sang bước sau). "%s" trong desc = tên đảo của bước.
## Hồi 1 "Tấm hải đồ rách" = bước 0–5, hồi 2 "Người Sóng Đá" = bước 6–13 (thiết kế: build/work/q-hoi2-design.md).
const ACT2 := 6
const STORY := [
	{"kind": "talk", "island": "binh_minh", "title": "Tấm hải đồ rách",
		"desc": "Lão chủ quán ở Cảng Bình Minh có chuyện muốn nói riêng với bạn.",
		"lines": ["Thuyền trưởng, ngồi xuống đây. Lão giữ nửa tấm hải đồ của Kho vàng Mắt Bão.",
			"Ba mảnh còn lại nằm trong tay bọn hải tặc ở các đảo hoang phía xa.",
			"Trước hết, leo tháp quan sát trên Đảo Rùa. Từ đó nhìn ra khói hiệu của chúng."]},
	{"kind": "scout", "island": "rua", "title": "Khói hiệu trên biển",
		"desc": "Leo lên tháp quan sát trên Đảo Rùa để dò xem bọn hải tặc đóng trại ở đâu."},
	{"kind": "assassinate", "island": "suong_mu", "name": "Râu Sắt Bảy Ngón", "title": "Mảnh thứ nhất",
		"desc": "Râu Sắt Bảy Ngón giữ mảnh hải đồ đầu tiên, đóng trại trên Đảo Sương Mù. Hạ hắn."},
	{"kind": "ship", "name": "Bạch Hạc", "zone": [1700.0, 1100.0], "title": "Chuyến hàng muối",
		"desc": "Tàu Bạch Hạc chở mảnh thứ hai, lảng vảng giữa Đảo Núi Lửa và Đảo Rùa. Đánh chìm hoặc chiếm nó."},
	{"kind": "assassinate", "island": "nui_lua", "name": "Bà Chúa Sóng", "title": "Mảnh cuối cùng",
		"desc": "Bà Chúa Sóng cầm mảnh cuối, trại của mụ trên Đảo Núi Lửa canh gác dày. Đi lén thì hơn."},
	{"kind": "treasure", "island": "cat_trang", "title": "Kho vàng Mắt Bão",
		"desc": "Ghép đủ bốn mảnh: kho vàng chôn trên Bãi Cát Trắng. Đào lên!", "reward": 6000},
	# ----- Hồi 2: Người Sóng Đá -----
	{"kind": "talk", "island": "kim_sa", "title": "Ấn đồng khắc sóng",
		"desc": "Dưới đáy Kho vàng Mắt Bão có một cái ấn đồng khắc sóng, không giống đồ hải tặc. Chủ quán ở Cảng Kim Sa buôn đồ cổ khắp bờ đông, mang tới hỏi.",
		"lines": ["Để lão xem... Sóng chồng lên đá thế này không phải dấu hải tặc. Đây là ấn của người Sóng Đá.",
			"Họ đi biển ở vùng này từ trước khi có ba nước. Mà Mắt Bão là tên một cửa biển của họ, không phải tên kho vàng đâu.",
			"Chữ sau lưng ấn thì lão chịu. Lên Thành Vọng Hải hỏi người giữ gác chuông. Cả bờ này chỉ ông ấy còn đọc được chữ cổ."]},
	{"kind": "talk", "island": "vong_hai", "npc": "Người giữ gác chuông", "title": "Chữ trên gác chuông",
		"desc": "Người giữ gác chuông ở Thành Vọng Hải đọc được chữ của người Sóng Đá. Mang ấn đồng tới hỏi ông.",
		"lines": ["Ông nội tôi khắc lại mấy chữ này lên xà gác chuông. Không ai hiểu, chỉ biết giữ cho khỏi mòn.",
			"Dòng trên ấn của anh đây: \"Ba ngọn lửa gọi gió, Mắt Bão mở.\"",
			"Người Sóng Đá đốt lửa báo nhau trên Tháp Mỏm Đá, dọc bờ về phía Làng Rạch Dừa. Dưới chân tháp có bia. Đọc nó trước đã."]},
	{"kind": "ruin", "site": "thap_mom_da", "flag": "stele", "title": "Ngọn lửa không tên",
		"desc": "Tìm Tháp Mỏm Đá trên bờ lục địa và đọc bia dưới chân tháp.",
		"after": "Mặt sau bia khắc một hình nhỏ: ngôi đền giữa sương, trước cửa ba người đá đứng canh. Đó là Đền Bà Khơi trên Đảo Sương Mù."},
	{"kind": "ruin", "site": "den_ba_khoi", "flag": "solved", "title": "Mặt nạ Bà Khơi",
		"desc": "Đền Bà Khơi trên Đảo Sương Mù giữ mặt nạ đồng của Bà. Xoay ba người canh đền cho cùng nhìn về lửa thờ để mở cửa trong.",
		"after": "Dưới chân bàn thờ có dấu cuốc còn mới và một mảnh giấy ai đó đánh rơi: lời chỉ tới Vòng Đá Ba Gió, đã bị xé mất nửa."},
	{"kind": "assassinate", "island": "", "name": "Lão Đào Mộ", "hp": 320.0, "title": "Lão Đào Mộ",
		"desc": "Một băng đào mộ đi trước bạn một bước. Thủ lĩnh của chúng, Lão Đào Mộ, giữ nửa kia của lời chỉ và đang đóng trại trên %s. Hạ lão."},
	{"kind": "ruin", "site": "vong_da_ba_gio", "flag": "solved", "title": "Ba ngọn lửa gọi gió",
		"desc": "Đủ lời chỉ rồi: tới Vòng Đá Ba Gió trên lục địa, thắp ba bát lửa theo đường mặt trời.",
		"after": "Ba ngọn lửa cháy cùng lúc. Gió đổi chiều, và ngoài khơi phía bắc sương trắng kéo về như có ai gọi."},
	{"kind": "legend", "legend": "suong_ma", "title": "Mắt Bão mở",
		"desc": "Cửa biển Mắt Bão đã mở trong sương phía bắc, và Sương Ma canh ở đó. Đánh chìm hoặc chiếm nó.",
		"after": "Sương tan dần. Giữa biển lộ ra một vòng đá ngầm hình con mắt, mũi nhọn chỉ về Đảo Mây Trắng."},
	{"kind": "treasure", "island": "may_trang", "title": "Kho của người Sóng Đá",
		"desc": "Lời chỉ cuối cùng dẫn tới Đảo Mây Trắng. Kho của người Sóng Đá chôn ở đó. Đào lên!",
		"reward": 12000, "shards": ["hai_nguyet", 5]},
]

var world: Node
var data: Dictionary = {}
var _spawned: Dictionary = {}      # id nhiệm vụ -> Node đã dựng (lính mục tiêu, tàu, rương)
var _ship_check := 0.0
var _rng := RandomNumberGenerator.new()
var tail: TailJob                 # AN1: bám theo người đưa tin (kind "tail", scripts/tail_job.gd)
var sab: Sabotage                  # AF2: nhiệm vụ lén phá ba tàu neo (kind "sabotage", scripts/sabotage.gd)


func _ready() -> void:
	data = Game.quests
	if data.is_empty():
		data = {"active": [], "story": 0, "done": 0, "seq": 0, "board": []}
	for k: String in ["active", "board"]:
		if not data.has(k):
			data[k] = []
	for k2: String in ["story", "done", "seq"]:
		if not data.has(k2):
			data[k2] = 0
	Game.quests = data
	_repair_positions()
	if not InputMap.has_action("journal"):
		InputMap.add_action("journal")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_J
		InputMap.action_add_event("journal", ev)
	_rng.seed = hash("gioman") + int(data["seq"])
	sab = Sabotage.new()
	sab.world = world
	sab.quests = self
	add_child(sab)
	tail = TailJob.new(world, self)
	add_child(tail)
	world.set("tail", tail)
	var s := int(data["story"])
	if _find_story() == null and s < STORY.size():
		# Save cũ đã xong hồi 1 (story = 6, chưa có bước nào đang làm): mở hồi 2 kèm thông báo.
		if s == ACT2:
			_say(tr("Hồi 2 · Người Sóng Đá: trong Kho vàng Mắt Bão còn sót một cái ấn đồng khắc sóng."))
		_start_story_step(s, s == ACT2)


## Save cũ (đảo tròn, hải đồ nhỏ): điểm đào lưu toạ độ toàn cục có thể rơi xuống biển -> chọn lại trên đảo đó;
## điểm ngoài khơi nay trúng đất -> chọn lại chỗ biển trống.
func _repair_positions() -> void:
	for key: String in ["active", "board"]:
		for q: Dictionary in data[key]:
			# Đảo đổi hình / dời chỗ: vùng tàu mục tiêu lọt vào đất thì chọn lại.
			if q.has("zone") and not bool(world.call("is_open_sea", _v3(q["zone"]), 200.0)):
				var np := _open_sea_point(hash(str(q.get("id", ""))))
				q["zone"] = [snappedf(np.x, 1.0), snappedf(np.z, 1.0)]
			if not q.has("pos"):
				continue
			var p := _v3(q["pos"])
			var isl := _island(str(q.get("island", "")))
			if str(q.get("kind", "")) == "treasure" and isl != null:
				if isl.height_at(p.x, p.z) < 2.0 or isl.is_built(p.x, p.z, 2.0):
					q["pos"] = _arr(_treasure_spot(isl, hash(str(q.get("id", "")))))
			elif isl == null and not bool(world.call("is_open_sea", p, 120.0)):
				q["pos"] = _arr(_open_sea_point(hash(str(q.get("id", "")))))


# ---------- Tiện ích ----------

func _island(id: String) -> Island:
	for isl: Island in world.get("islands"):
		if str(isl.def["id"]) == id:
			return isl
	return null


func _isl_name(id: String) -> String:
	var isl := _island(id)
	if isl == null:
		return id
	return tr(str(isl.def["port"]) if isl.has_port else str(isl.def["name"]))


## Tên đảo / cảng tiếng Việt (để ghép chữ lưu vào save).
func _isl_vi(id: String) -> String:
	var isl := _island(id)
	if isl == null:
		return id
	return str(isl.def["port"]) if isl.has_port else str(isl.def["name"])


func _v3(a: Variant) -> Vector3:
	if a is Array and (a as Array).size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	if a is Array and (a as Array).size() == 2:
		return Vector3(float(a[0]), 0.0, float(a[1]))
	return Vector3.ZERO


func _arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


func _next_id() -> String:
	data["seq"] = int(data["seq"]) + 1
	return "q%d" % int(data["seq"])


func _find_story() -> Variant:
	for q: Dictionary in data["active"]:
		if bool(q.get("story", false)):
			return q
	return null


func _say(t: String) -> void:
	Game.say(t)


## Đảo hoang có trại hải tặc.
func _camp_islands() -> Array:
	var out: Array = []
	for isl: Island in world.get("islands"):
		if not isl.has_port and not (isl.get("camps") as Array).is_empty():
			out.append(isl)
	return out


func _wild_islands() -> Array:
	var out: Array = []
	for isl: Island in world.get("islands"):
		if not isl.has_port and str(isl.def["id"]) != Home.ISLAND and not bool(isl.def.get("main", false)):
			out.append(isl)
	return out


## Một chỗ đất cao, phẳng trên đảo để chôn kho báu (toạ độ toàn cục).
func _treasure_spot(isl: Island, seed_v: int) -> Vector3:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	for attempt in 120:
		var a := r.randf() * TAU
		var d := r.randf_range(0.2, 0.55) * isl.rim(a)
		var x := cos(a) * d
		var z := sin(a) * d
		var h := isl.height_local(x, z)
		if h < 3.0:
			continue
		var h2 := isl.height_local(x + 2.0, z)
		var h3 := isl.height_local(x, z + 2.0)
		if absf(h2 - h) > 0.9 or absf(h3 - h) > 0.9:
			continue
		var bad := false
		for c: Dictionary in isl.get("camps"):
			if Vector2(isl.position.x + x - (c["pos"] as Vector3).x, isl.position.z + z - (c["pos"] as Vector3).z).length() < 25.0:
				bad = true
		if bad or isl.is_built(isl.position.x + x, isl.position.z + z, 4.0):
			continue
		return Vector3(isl.position.x + x, h, isl.position.z + z)
	return isl.surface_point(0.0, 0.0)


func _open_sea_point(seed_v: int) -> Vector3:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	for attempt in 80:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * 8800.0     # không trải tới tận mép hải đồ cho khỏi đi quá lâu
		var p := Game.WORLD_CENTER + Vector3(cos(a) * d, 0, sin(a) * d)
		if bool(world.call("is_open_sea", p, 350.0)):
			return p
	return Vector3(600, 0, -900)


# ---------- Tạo nhiệm vụ ----------

## Hợp đồng ngẫu nhiên. kind = "" thì chọn ngẫu nhiên. Thưởng tăng theo cỡ tàu (I2: phần theo cỡ tàu x2,
## kẻo cuối game hợp đồng chỉ bằng nửa đánh tàu thường).
func make_contract(kind := "", island_id := "") -> Dictionary:
	var kinds := ["assassinate", "ship", "treasure", "scout"]
	if kind == "":
		kind = kinds[_rng.randi() % kinds.size()]
		if int(data["seq"]) % 6 == 5:
			kind = "sabotage"      # cứ sáu hợp đồng thì một cái là phá tàu neo
		elif int(data["seq"]) % 6 == 2:
			kind = "tail"          # và một cái là bám theo người đưa tin
	var q := {"id": _next_id(), "kind": kind, "story": false}
	var tier := Game.tier(Game.current)
	match kind:
		"sabotage":
			if not sab.fill(q, island_id):
				return make_contract("scout")
		"tail":
			if not tail.fill(q, _rng, island_id):
				return make_contract("scout")
		"assassinate":
			var camps := _camp_islands()
			var isl: Island = _island(island_id) if island_id != "" else (camps[_rng.randi() % camps.size()] if not camps.is_empty() else null)
			if isl == null:
				return make_contract("scout")
			var nm: String = CAPTAIN_NAMES[_rng.randi() % CAPTAIN_NAMES.size()]
			q["island"] = str(isl.def["id"])
			q["name"] = nm
			# title / desc lưu save bằng tiếng Việt; hiển thị qua title_of / desc_of.
			q["title"] = "Ám sát: %s" % nm
			q["desc"] = "%s cầm đầu một trại hải tặc trên %s. Hạ hắn. Không để ai phát hiện thì được thưởng thêm." % [nm, _isl_vi(q["island"])]
			q["reward"] = 600 + tier * 500 + _rng.randi_range(0, 200)
		"ship":
			var nm2: String = SHIP_NAMES[_rng.randi() % SHIP_NAMES.size()]
			var p := _open_sea_point(_rng.randi())
			q["name"] = nm2
			q["zone"] = [snappedf(p.x, 1.0), snappedf(p.z, 1.0)]
			q["title"] = "Cướp tàu: %s" % nm2
			q["desc"] = "Tàu %s đang chở hàng quý quanh vùng đánh dấu trên hải đồ. Đánh chìm hoặc áp mạn chiếm lấy." % nm2
			# Cỡ mục tiêu theo vùng biển chỗ nó đang chạy (không theo tàu mình); thưởng theo đúng cỡ đó.
			var home: Vector3 = (world.get("islands")[0] as Island).position
			q["tier"] = Nations.tier_at(p, home, "merchant")
			q["reward"] = 800 + int(q["tier"]) * 700 + _rng.randi_range(0, 250)
		"treasure":
			var wild := _wild_islands()
			var isl2: Island = _island(island_id) if island_id != "" else wild[_rng.randi() % wild.size()]
			q["island"] = str(isl2.def["id"])
			q["pos"] = _arr(_treasure_spot(isl2, _rng.randi()))
			q["title"] = "Bản đồ kho báu: %s" % _isl_vi(q["island"])
			q["desc"] = "Tấm bản đồ chỉ một chỗ chôn rương trên %s. Tới gần dấu X rồi đào lên." % _isl_vi(q["island"])
			q["reward"] = 500 + tier * 400 + _rng.randi_range(0, 300)
		_:
			var list: Array = []
			for isl3: Island in world.get("islands"):
				if not (isl3.get("towers") as Array).is_empty() and not Game.viewpoints.has(str(isl3.def["id"])):
					list.append(isl3)
			if list.is_empty():
				# Đã leo hết: báo lại một tháp cũ (đảo không có tháp thì hợp đồng không bao giờ xong được).
				list = (world.get("islands") as Array).filter(func(i: Island) -> bool: return not (i.get("towers") as Array).is_empty())
			var isl4: Island = _island(island_id) if island_id != "" else list[_rng.randi() % list.size()]
			q["kind"] = "scout"
			q["island"] = str(isl4.def["id"])
			q["title"] = "Do thám: %s" % _isl_vi(q["island"])
			q["desc"] = "Leo lên tháp quan sát trên %s và báo lại tình hình." % _isl_vi(q["island"])
			q["reward"] = 350 + tier * 200
	return q


func _refill_board() -> void:
	var board: Array = data["board"]
	while board.size() < 3:
		board.append(make_contract())


func _start_story_step(i: int, announce := true) -> void:
	if i >= STORY.size():
		return
	var st: Dictionary = (STORY[i] as Dictionary).duplicate(true)
	st["id"] = "story%d" % i
	st["story"] = true
	st["step"] = i
	if st["kind"] == "treasure":
		var isl := _island(str(st["island"]))
		if isl != null:
			st["pos"] = _arr(_treasure_spot(isl, 777))
	if st["kind"] == "assassinate" and str(st.get("island", "")) == "":
		st["island"] = _far_camp()
	if not st.has("reward"):
		st["reward"] = 500 + i * 250
	data["active"].append(st)
	Game.save_game()
	if announce:
		Sfx.play("ui")
		_say(tr("Nhiệm vụ mới · %s: %s") % [title_of(st), desc_of(st)])
	if st["kind"] == "ruin" and Ruins.has_flag(str(st["site"]), str(st["flag"])):
		_complete(st)       # đã làm việc này từ trước: tính xong ngay
		return
	var isl2 := _island(str(st.get("island", "")))
	if isl2 != null and isl2 == world.get("_here_island"):
		on_island_arrive(isl2)


## Đảo có trại hải tặc cho bước ám sát không chỉ định đảo: chọn ngẫu nhiên trong các đảo cách người chơi
## từ 1500 m (không có thì đảo xa nhất).
func _far_camp() -> String:
	var camps := _camp_islands()
	if camps.is_empty():
		return "suong_mu"
	var at := Vector3.ZERO
	var ps: Variant = world.get("player_ship")
	if ps != null and is_instance_valid(ps):
		at = world.call("focus_position")
	var far: Array = []
	var best: Island = camps[0]
	var bd := -1.0
	for isl: Island in camps:
		var d := Vector2(isl.position.x - at.x, isl.position.z - at.z).length()
		if d >= 1500.0:
			far.append(isl)
		if d > bd:
			bd = d
			best = isl
	var pick: Island = far[_rng.randi() % far.size()] if not far.is_empty() else best
	return str(pick.def["id"])


func accept(q: Dictionary) -> void:
	var n := 0
	for a: Dictionary in data["active"]:
		if not bool(a.get("story", false)) and not bool(a.get("side", false)):
			n += 1
	if n >= MAX_CONTRACTS:
		_say(tr("Đã nhận đủ %d hợp đồng. Làm xong hoặc huỷ bớt (phím J).") % MAX_CONTRACTS)
		return
	(data["board"] as Array).erase(q)
	data["active"].append(q)
	_refill_board()
	Sfx.play("coin")
	_say(tr("Nhận hợp đồng · %s") % title_of(q))
	Game.save_game()
	var hud: Node = world.get("hud")
	if hud != null and str(hud.get("modal")) == "contracts":
		hud.call("open_contracts", _board_title(), data["board"], accept)
	var isl := _island(str(q.get("island", "")))
	if isl != null and isl == world.get("_here_island"):
		on_island_arrive(isl)


func abandon(q: Dictionary) -> void:
	if bool(q.get("story", false)) or bool(q.get("side", false)):
		return
	if str(q["kind"]) == "sabotage":
		sab.drop(q)
	(data["active"] as Array).erase(q)
	_despawn(str(q["id"]))
	_say(tr("Đã huỷ hợp đồng · %s") % title_of(q))
	Game.save_game()


func _despawn(id: String) -> void:
	if _spawned.has(id):
		var n: Variant = _spawned[id]
		if ChestAct.is_chest(n) and ChestAct.angle(n) < -1.0:
			ChestAct.leave(n)          # vừa lấy xong: rương mở nằm lại tới khi người chơi đi xa
		elif is_instance_valid(n) and n is Node3D and not (n is Fighter) and not (n is Ship):
			(n as Node3D).queue_free()
		_spawned.erase(id)


func _complete(q: Dictionary, bonus := 0, note := "") -> void:
	if not (data["active"] as Array).has(q):
		return
	(data["active"] as Array).erase(q)
	_despawn(str(q["id"]))
	var reward := int(q.get("reward", 300)) + bonus
	Game.add_gold(reward)
	data["done"] = int(data["done"]) + 1
	Sfx.play("coin")
	Sfx.play("chest_open")
	var sh: Variant = q.get("shards")
	if sh is Array and (sh as Array).size() == 2:
		Mates.add_shards(str(sh[0]), int(sh[1]))
		note += tr("  (+%d mảnh thuyền phó %s)") % [int(sh[1]), tr(str(Mates.info(str(sh[0])).get("name", "")))]
	_say(tr("Hoàn thành · %s: +%s vàng%s") % [title_of(q), HUD.fmt(reward), note])
	if bool(q.get("story", false)):
		if q.has("after"):
			_say(tr(str(q["after"])))
		var nxt := int(q.get("step", 0)) + 1
		data["story"] = nxt
		if nxt == ACT2:
			_say(tr("Cốt truyện Tấm hải đồ rách đã xong. Kho vàng Mắt Bão là của bạn!"))
			_say(tr("Hồi 2 · Người Sóng Đá: trong Kho vàng Mắt Bão còn sót một cái ấn đồng khắc sóng."))
		if nxt >= STORY.size():
			_say(tr("Hồi 2 · Người Sóng Đá đã xong. Cửa biển Mắt Bão đã mở, và kho của người Sóng Đá là của bạn."))
		else:
			_start_story_step(nxt)
	Game.save_game()


# ---------- Hook từ world.gd ----------

func on_npc_talk(n: Node) -> bool:
	var hud: Node = world.get("hud")
	var here: Island = world.get("_land_island")
	var st: Variant = _find_story()
	if st != null and str(st["kind"]) == "talk" and here != null and str(here.def["id"]) == str(st["island"]) \
			and _talk_npc(st, here) == n:
		var q: Dictionary = st
		var lines: Array = []
		for ln: Variant in q.get("lines", [q["desc"]]):
			lines.append(tr(str(ln)))
		hud.call("show_dialogue", str(n.get("display_name")), lines, func() -> void: _complete(q))
		return true
	if str(n.get("role")) != "tavern":
		return false
	if sab.talk(n):
		return true
	_open_board()
	return true


func _open_board() -> void:
	_refill_board()
	(world.get("hud") as Node).call("open_contracts", _board_title(), data["board"], accept)


## Người cần nói chuyện ở bước "talk": người có tên q["npc"] trên đảo, không có thì chủ quán. null nếu đảo chưa có dân.
func _talk_npc(q: Dictionary, isl: Island) -> Node3D:
	var tav: Node3D = null
	for n: Node3D in isl.npcs:
		if not is_instance_valid(n):
			continue
		if q.has("npc") and str(n.get("display_name")) == str(q["npc"]):
			return n
		if tav == null and str(n.get("role")) == "tavern":
			tav = n
	return tav


func _board_title() -> String:
	var here: Island = world.get("_land_island")
	return tr("HỢP ĐỒNG  ·  Quán rượu %s") % (tr(str(here.def["port"])) if here != null and here.has_port else "")


func on_island_arrive(isl: Island) -> void:
	var id := str(isl.def["id"])
	for q: Dictionary in data["active"]:
		if str(q.get("island", "")) != id:
			continue
		var qid := str(q["id"])
		if str(q["kind"]) == "trade":
			_deliver.call_deferred(q)
		if str(q["kind"]) == "assassinate" and not (_spawned.has(qid) and is_instance_valid(_spawned[qid])):
			_spawn_target(q, isl)


## Hợp đồng chở hàng của nhà hội (AF3): tới đúng cảng với đủ hàng thì giao.
func _deliver(q: Dictionary) -> void:
	if not (data["active"] as Array).has(q):
		return
	var id := str(q["res"])
	var n := int(q["n"])
	var have := int(Game.res.get(id, 0))
	if have < n:
		_say(tr("Hợp đồng chở hàng: mới có %d/%d %s.") % [have, n, Economy.res_name(id)])
		return
	Game.res[id] = have - n
	_complete(q)


## Tới cảng còn thiếu rồi mua bù ngay tại đó: đóng bảng mua bán là giao, khỏi phải chạy đi rồi quay lại.
func _check_trade() -> void:
	var here: Island = world.get("_here_island")
	if here == null or bool(world.call("ui_blocked")):
		return
	for q: Dictionary in (data["active"] as Array).duplicate():
		if str(q["kind"]) == "trade" and str(q["island"]) == str(here.def["id"]) and int(Game.res.get(str(q["res"]), 0)) >= int(q["n"]):
			_deliver(q)


func _spawn_target(q: Dictionary, isl: Island) -> void:
	var camps: Array = isl.get("camps")
	var pos := isl.surface_point(0, 0)
	if not camps.is_empty():
		var camp: Dictionary = camps[abs(hash(str(q["id"]))) % camps.size()]
		var c: Vector3 = camp["pos"]
		var off := Vector3(2.5, 0, -1.5)
		pos = c + off
	pos.y = float(world.call("terrain_height", pos))
	var f := Fighter.spawn(world, world, pos, "enemy", "pirate_captain")
	f.display_name = str(q["name"])
	f.hp = float(q.get("hp", 230.0))
	f.max_hp = f.hp
	f.damage = 18.0
	f.loot = 120
	f.has_pistol = true
	f.job = "idle"
	f.set_meta("quest_id", str(q["id"]))
	(world.get("_island_fighters") as Array).append(f)
	_spawned[str(q["id"])] = f


func on_fighter_died(f: Fighter, kind: String) -> void:
	if not f.has_meta("quest_id"):
		return
	var qid := str(f.get_meta("quest_id"))
	for q: Dictionary in (data["active"] as Array).duplicate():
		if str(q["id"]) != qid:
			continue
		var unseen := kind == "stealth"
		for o: Variant in world.get("_island_fighters"):
			if is_instance_valid(o) and (o as Fighter).alive and (o as Fighter).state == "combat":
				unseen = false
		var bonus := int(int(q.get("reward", 0)) * 0.5) if unseen else 0
		_complete(q, bonus, tr("  (thưởng thêm vì không bị phát hiện)") if unseen else "")


func on_tower_top(isl: Island, _extra: Dictionary) -> void:
	if isl == null:
		return
	for q: Dictionary in (data["active"] as Array).duplicate():
		if str(q["kind"]) == "scout" and str(q.get("island", "")) == str(isl.def["id"]):
			_complete(q)


func on_enemy_sunk(ship: Ship, _killer: Node) -> void:
	sab.on_sunk(ship)
	_ship_done(ship)


func on_boarding_won(ship: Ship) -> void:
	sab.on_sunk(ship)
	_ship_done(ship)


## AF6: đang bơi sát xuồng tuần tra: kéo lính xuống nước.
func swim_option(p: Vector3) -> Dictionary:
	return sab.swim_option(p)


func pull_down(opt: Dictionary) -> void:
	sab.pull_down(opt)


## world.plant_keg: ngòi của thùng gài trong kho thuốc súng tàu s (0 = ngòi thường).
func keg_fuse(s: Ship, powder: bool) -> float:
	return sab.keg_fuse(s, powder)


func _ship_done(ship: Ship) -> void:
	if not ship.has_meta("quest_id"):
		return
	var qid := str(ship.get_meta("quest_id"))
	ship.remove_meta("quest_id")
	for q: Dictionary in (data["active"] as Array).duplicate():
		if str(q["id"]) == qid:
			_complete(q)


func on_chest_opened(_id: String) -> void:
	pass


## ruins.gd vừa ghi cờ mới f cho công trình cổ site (đọc bia, giải câu đố...).
func on_ruin_flag(site: String, f: String) -> void:
	for q: Dictionary in (data["active"] as Array).duplicate():
		if str(q["kind"]) == "ruin" and str(q.get("site", "")) == site and str(q.get("flag", "")) == f:
			_complete(q)


## world._award_legend: chiến hạm huyền thoại id vừa bị đánh chìm / chiếm (cả khi đã hạ từ trước).
func on_legend_down(id: String) -> void:
	for q: Dictionary in (data["active"] as Array).duplicate():
		if str(q["kind"]) == "legend" and str(q.get("legend", "")) == id:
			_complete(q)


## world._update_legends hỏi: có bước nào cần trùm id hiện ra (kể cả khi nó đã bị hạ trước đó)?
func wants_legend(id: String) -> bool:
	for q: Dictionary in data["active"]:
		if str(q["kind"]) == "legend" and str(q.get("legend", "")) == id:
			return true
	return false


## Lựa chọn F khi đi bộ trên đảo (đào kho báu). Trả {} nếu không có.
func foot_option(p: Vector3) -> Dictionary:
	for q: Dictionary in data["active"]:
		if str(q["kind"]) != "treasure":
			continue
		var tp := _v3(q.get("pos", []))
		var d := Vector2(p.x - tp.x, p.z - tp.z).length()
		if d < 3.2 and absf(p.y - tp.y) < 3.0:
			return {"type": "quest", "quest": q, "dist": d, "radius": 3.2, "text": tr("[F] Đào kho báu"), "node": _spawned.get(str(q["id"]))}
	return {}


func on_quest_interact(opt: Dictionary) -> void:
	var q: Dictionary = opt.get("quest", {})
	if q.is_empty():
		return
	Sfx.play("chest_open")
	_complete(q)


# ---------- Vòng lặp: dựng rương kho báu, tàu mục tiêu ----------

func _process(delta: float) -> void:
	var focus: Vector3 = world.call("focus_position")
	for q: Dictionary in data["active"]:
		var qid := str(q["id"])
		match str(q["kind"]):
			"treasure":
				var tp := _v3(q.get("pos", []))
				var near := Vector2(focus.x - tp.x, focus.z - tp.z).length() < 60.0
				if near and not (_spawned.has(qid) and is_instance_valid(_spawned[qid])):
					var chest := Island.kit("chest")
					chest.scale = Vector3.ONE * 1.1
					world.add_child(chest)
					chest.global_position = tp + Vector3(0, -0.35, 0)
					chest.rotation = Vector3(0.12, randf() * TAU, 0.08)
					var glow := OmniLight3D.new()
					glow.light_color = Color(1.0, 0.8, 0.3)
					glow.light_energy = 2.0
					glow.omni_range = 6.0
					glow.position = Vector3(0, 1.2, 0)
					chest.add_child(glow)
					_spawned[qid] = chest
				elif not near and _spawned.has(qid):
					_despawn(qid)
	_ship_check -= delta
	if _ship_check <= 0.0:
		_ship_check = 1.0
		_check_ships(focus)
		_check_trade()


func _check_ships(focus: Vector3) -> void:
	for q: Dictionary in data["active"]:
		if str(q["kind"]) != "ship":
			continue
		var qid := str(q["id"])
		if _spawned.has(qid) and is_instance_valid(_spawned[qid]) and not (_spawned[qid] as Ship).sinking:
			continue
		var z := _v3(q.get("zone", []))
		if Vector2(focus.x - z.x, focus.z - z.z).length() > 1600.0:
			continue
		var prev: int = world.get("spawn_tier")
		if q.has("tier"):
			world.set("spawn_tier", clampi(int(q["tier"]), 0, Game.TOP_TIER))
		# Lấy đúng tàu vừa sinh: tàu buôn lớn kéo theo tàu hộ tống đứng cuối danh sách.
		var e: Ship = world.call("_spawn_enemy", true, "", z)
		world.set("spawn_tier", prev)
		if e == null:
			continue
		var p := z + Vector3(_rng.randf_range(-150, 150), 0, _rng.randf_range(-150, 150))
		if bool(world.call("is_open_sea", p, 200.0)):
			e.global_position = Vector3(p.x, 0, p.z)
		e.display_name = tr("Mục tiêu  ·  %s") % str(q["name"])
		e.loot_gold = int(e.loot_gold * 1.5)
		e.set_meta("quest_id", qid)
		_spawned[qid] = e


# ---------- Cho HUD / bản đồ ----------

## Vị trí mục tiêu của một nhiệm vụ (toàn cục) và bán kính vùng (0 = điểm).
func target_of(q: Dictionary) -> Dictionary:
	var qid := str(q["id"])
	match str(q["kind"]):
		"talk":
			var isl := _island(str(q["island"]))
			if isl != null:
				var n := _talk_npc(q, isl)
				if n != null:
					return {"pos": n.global_position + Vector3(0, 2.4, 0), "r": 0.0}
				var tc := isl.surface_point(isl.town_center.x, isl.town_center.y) if isl.has_port else isl.surface_point(0, 0)
				return {"pos": tc + Vector3(0, 3, 0), "r": 30.0}
		"assassinate":
			if _spawned.has(qid) and is_instance_valid(_spawned[qid]):
				return {"pos": (_spawned[qid] as Node3D).global_position + Vector3(0, 2.3, 0), "r": 0.0}
			var isl2 := _island(str(q["island"]))
			if isl2 != null:
				var camps: Array = isl2.get("camps")
				if not camps.is_empty():
					var camp: Dictionary = camps[abs(hash(qid)) % camps.size()]
					return {"pos": (camp["pos"] as Vector3) + Vector3(0, 3, 0), "r": 30.0}
				return {"pos": isl2.surface_point(0, 0) + Vector3(0, 3, 0), "r": isl2.radius * 0.6}
		"ship":
			if _spawned.has(qid) and is_instance_valid(_spawned[qid]):
				var s: Ship = _spawned[qid]
				return {"pos": s.global_position + Vector3(0, float(s.spec["length"]) + 8.0, 0), "r": 0.0}
			var z := _v3(q.get("zone", []))
			return {"pos": z + Vector3(0, 8, 0), "r": 450.0}
		"treasure":
			return {"pos": _v3(q.get("pos", [])) + Vector3(0, 1.5, 0), "r": 0.0}
		"sabotage":
			return sab.target(q)
		"tail":
			var tt := tail.target(q)
			if not tt.is_empty():
				return tt
			var isl6 := _island(str(q["island"]))
			if isl6 != null:
				var tc6: Vector2 = isl6.walk_center if isl6.walk_center != Vector2.ZERO else isl6.town_center
				return {"pos": isl6.surface_point(tc6.x, tc6.y) + Vector3(0, 3, 0), "r": 30.0}
		"trade":
			var isl5 := _island(str(q["island"]))
			if isl5 != null:
				return {"pos": isl5.surface_point(isl5.town_center.x, isl5.town_center.y) + Vector3(0, 3, 0), "r": 30.0}
		"scout":
			var isl3 := _island(str(q["island"]))
			if isl3 != null:
				var tws: Array = isl3.get("towers")
				if not tws.is_empty():
					return {"pos": (tws[0]["top"] as Vector3) + Vector3(0, 2.5, 0), "r": 0.0}
				return {"pos": isl3.surface_point(0, 0) + Vector3(0, 3, 0), "r": 0.0}
		"ruin":
			var sp: Dictionary = Ruins.spots.get(str(q.get("site", "")), {})
			if not sp.is_empty():
				return {"pos": (sp["pos"] as Vector3) + Vector3(0, 4, 0), "r": 0.0}
			var isl4 := _island(str(Ruins.SITES.get(str(q.get("site", "")), {}).get("isl", "")))
			if isl4 != null:
				return {"pos": isl4.surface_point(0, 0) + Vector3(0, 3, 0), "r": isl4.radius * 0.6}
		"legend":
			var lid := str(q.get("legend", ""))
			var b: Variant = (world.get("bosses") as Dictionary).get(lid)
			if b != null and is_instance_valid(b) and not (b as Ship).sinking:
				return {"pos": (b as Ship).global_position + Vector3(0, float((b as Ship).spec["length"]) + 8.0, 0), "r": 0.0}
			if Legends.LIST.has(lid):
				return {"pos": Legends.lair(lid) + Vector3(0, 8, 0), "r": 450.0}
		"temple":
			var inl: Variant = world.get("inland")
			if inl != null:
				return (inl as Node).call("quest_target")
	return {}


## Danh sách mục tiêu để vẽ: [{pos, r, label, story}]
func markers() -> Array:
	var out: Array = []
	for q: Dictionary in data["active"]:
		var t := target_of(q)
		if t.is_empty():
			continue
		out.append({"pos": t["pos"], "r": t["r"], "label": str(q["name"]) if q.has("name") else title_of(q), "story": bool(q.get("story", false))})
	return out


## Dòng hiển thị ở khung theo dõi.
func tracker_lines() -> Array:
	var out: Array = []
	var focus: Vector3 = world.call("focus_position")
	for q: Dictionary in data["active"]:
		var t := target_of(q)
		var dist := -1
		if not t.is_empty():
			var p: Vector3 = t["pos"]
			dist = int(Vector2(p.x - focus.x, p.z - focus.z).length())
		out.append({"title": title_of(q), "obj": _objective(q), "dist": dist, "story": bool(q.get("story", false))})
	return out


func _objective(q: Dictionary) -> String:
	match str(q["kind"]):
		"talk":
			var isl := _island(str(q["island"]))
			var tn: Node3D = _talk_npc(q, isl) if isl != null else null
			if q.has("npc") and (tn == null or str(tn.get("display_name")) == str(q["npc"])):
				return tr("Nói chuyện với %s · %s") % [tr(str(q["npc"])), _isl_name(str(q["island"]))]
			return tr("Nói chuyện với chủ quán · %s") % _isl_name(str(q["island"]))
		"ruin":
			var site := str(q.get("site", ""))
			var nm := tr(str(Ruins.SITES.get(site, {}).get("name", site)))
			if str(q.get("flag", "")) == "stele":
				return tr("Đọc bia · %s") % nm
			return tr("Giải câu đố · %s") % nm
		"legend":
			return tr("Đánh chìm / chiếm tàu %s") % tr(str(Legends.LIST.get(str(q.get("legend", "")), {}).get("name", "")))
		"assassinate":
			return tr("Hạ %s · %s") % [str(q["name"]), _isl_name(str(q["island"]))]
		"ship":
			return tr("Đánh chìm / chiếm tàu %s") % str(q["name"])
		"treasure":
			return tr("Đào kho báu · %s") % _isl_name(str(q["island"]))
		"scout":
			return tr("Leo tháp quan sát · %s") % _isl_name(str(q["island"]))
		"temple":
			var inl: Variant = world.get("inland")
			return str((inl as Node).call("quest_objective")) if inl != null else ""
		"sabotage":
			return sab.objective(q)
		"tail":
			return tail.objective(q, isl_port(q))
		"trade":
			return tr("Giao %d/%d %s · %s") % [mini(int(Game.res.get(str(q["res"]), 0)), int(q["n"])), int(q["n"]), Economy.res_name(str(q["res"])), _isl_name(str(q["island"]))]
	return ""


## Tiêu đề nhiệm vụ theo ngôn ngữ đang chơi. q["title"] trong save giữ tiếng Việt; hợp đồng ngẫu nhiên
## dựng lại từ mẫu + tên, bước cốt truyện dịch thẳng (msgid là tiêu đề trong STORY).
func title_of(q: Dictionary) -> String:
	if not bool(q.get("story", false)):
		match str(q.get("kind", "")):
			"assassinate":
				return tr("Ám sát: %s") % str(q.get("name", ""))
			"ship":
				return tr("Cướp tàu: %s") % str(q.get("name", ""))
			"treasure":
				return tr("Bản đồ kho báu: %s") % _isl_name(str(q.get("island", "")))
			"scout":
				return tr("Do thám: %s") % _isl_name(str(q.get("island", "")))
			"sabotage":
				return sab.title(q)
			"tail":
				return tail.title(q)
			"trade":
				return tr("Chở hàng: %d %s tới %s") % [int(q["n"]), Economy.res_name(str(q["res"])), isl_port(q)]
	return tr(str(q.get("title", "")))


func isl_port(q: Dictionary) -> String:
	var isl := _island(str(q.get("island", "")))
	return tr(str(isl.def["port"])) if isl != null and isl.has_port else _isl_name(str(q.get("island", "")))


## Mô tả nhiệm vụ theo ngôn ngữ đang chơi (như title_of).
func desc_of(q: Dictionary) -> String:
	if not bool(q.get("story", false)):
		var isl := _isl_name(str(q.get("island", "")))
		match str(q.get("kind", "")):
			"assassinate":
				return tr("%s cầm đầu một trại hải tặc trên %s. Hạ hắn. Không để ai phát hiện thì được thưởng thêm.") % [str(q.get("name", "")), isl]
			"ship":
				var sd := tr("Tàu %s đang chở hàng quý quanh vùng đánh dấu trên hải đồ. Đánh chìm hoặc áp mạn chiếm lấy.") % str(q.get("name", ""))
				if q.has("tier"):
					sd += " " + tr("Tàu cỡ %s.") % tr(str(Game.SHIPS[clampi(int(q["tier"]), 0, Game.TOP_TIER)]["name"]))
				return sd
			"treasure":
				return tr("Tấm bản đồ chỉ một chỗ chôn rương trên %s. Tới gần dấu X rồi đào lên.") % isl
			"scout":
				return tr("Leo lên tháp quan sát trên %s và báo lại tình hình.") % isl
			"sabotage":
				return sab.desc(q)
			"tail":
				return tail.desc(q, isl_port(q))
			"trade":
				return tr("Nhà hội nhận tiền trước của khách. Gom đủ %d %s rồi cập cảng %s là giao xong.") % [int(q["n"]), Economy.res_name(str(q["res"])), isl_port(q)]
	var d := tr(str(q.get("desc", "")))
	if d.contains("%s"):
		d = d % _isl_name(str(q.get("island", "")))
	return d


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("journal"):
		return
	var hud: Node = world.get("hud")
	var m := str(hud.get("modal"))
	if m == "journal":
		hud.call("close_modal")
	elif m == "":
		hud.call("open_journal", data["active"], abandon)
	get_viewport().set_input_as_handled()


func _physics_process(_d: float) -> void:
	var hud: Node = world.get("hud")
	if hud != null and hud.has_method("set_tracker"):
		hud.call("set_tracker", tracker_lines())
