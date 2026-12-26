class_name Sabotage
extends Node
## AF2: nhiệm vụ lén "phá tàu" (hợp đồng kind = "sabotage" của scripts/quests.gd, nút con của nó).
##
## Người thuê chỉ một vụng neo cạnh đảo hoang có ba con tàu có tên đang thả neo. Phần lớn thuỷ thủ của chúng đã
## lên bờ, trên mỗi tàu chỉ còn toán canh neo (WATCH người): một người trực lái, hai lính gác đổi chỗ dọc lan can,
## số còn lại nghỉ dưới khoang. Hai xuồng tuần tra chèo vòng quanh vụng, đêm treo đèn ở mũi (đèn bão trên boong
## tàu thì ShipBuilder đã có). Người chơi neo tàu ở xa, bơi vào (lặn khi xuồng đi ngang), bám mạn leo lên, xuống
## kho thuốc súng ở tầng dưới cùng rồi [F] gài thuốc nổ: trên tàu của nhiệm vụ ngòi cháy chậm SLOW_FUSE giây,
## thùng gài sau tự cắt ngòi cho nổ nối đuôi thùng đầu (nổ dây chuyền). Nổ thì dùng nguyên PowderKeg / ShipWreck.
##
## Ba mức: 0 = yên; 1 = cảnh giác (có tiếng nổ mà chưa ai thấy người: thuỷ thủ đổ lên trạm, tàu vẫn neo);
## 2 = báo động (thấy người / thấy tàu / thấy xác: lính xông tới, xuồng nổ súng, WEIGH_T giây sau ba tàu nhổ neo
## đi săn). Bị báo động thì mất phần thưởng thêm (q.seen), nhiệm vụ vẫn làm tiếp được bằng cách đánh.
##
## Lưu trong chính hợp đồng (Game.quests): island, seed, names, fac, nat, tiers, sunk, seen, lit, main. Chỗ neo tính
## lại từ đảo + seed mỗi lần chạy (đảo đổi hình thì tự tìm chỗ khác); tàu và lính dựng lại khi người chơi tới gần.

const NEED := 3                  # số tàu phải phá
const SLOW_FUSE := 240.0         # ngòi cháy chậm của thùng đầu tiên (giây): đủ gài tiếp hai tàu kia rồi bơi ra
const FUSE_MIN := 40.0           # thùng gài sau không ngắn hơn chừng này (kịp rời tàu)
const FUSE_STEP := 1.5           # thùng sau nổ chậm hơn thùng trước chừng này: nổ nối đuôi nhau
const WATCH := 7                 # toán canh neo trên mỗi tàu
const SPAWN_R := 1500.0          # người chơi tới gần vụng chừng này thì dựng tàu
const BOAT_R := 700.0            # ... chừng này thì dựng xuồng tuần tra
const SHIP_SEE_DAY := 260.0      # tàu người chơi vào gần vụng hơn chừng này là lính canh thấy
const SHIP_SEE_NIGHT := 150.0
const BOAT_SEE_DAY := 30.0       # xuồng tuần tra thấy người bơi nổi trong tầm này (lặn thì không thấy)
const BOAT_SEE_NIGHT := 17.0
const BOAT_SPEED := 1.7
const BOAT_SC := Vector3(0.65, 0.72, 0.72)
const TRACK_R := 36.0            # xuồng chèo cách dãy tàu chừng này
const SHOUT_T := 2.5             # lính thấy người chơi mà sau chừng này vẫn sống thì kịp hô báo động
const BODY_T := 1.5              # đứng nhìn xác đồng bọn chừng này thì báo động
const WEIGH_T := 25.0            # báo động xong chừng này giây thì nhổ neo
const BONUS := 0.6               # thưởng thêm khi không để báo động (phần của tiền thưởng)
const NAMES := ["Răng Sói", "Mắt Rắn", "Bão Đêm", "Cá Đuối", "Nanh Bạc", "Đầu Búa", "Gai Biển", "Lưỡi Hái", "Rùa Sắt", "Sóng Dữ", "Cua Đá", "Mực Đen"]   # no-tr (tên riêng)

## Bản chính viết tay: chủ quán Bến San Hô (Đông Lam) nhờ phá ba chiến thuyền Xích Thạch neo sau Đảo Đầu Lâu.
const MAIN := {
	"port": "san_ho", "island": "dau_lau", "fac": "navy", "nat": "xich_thach", "seed": 4171, "tiers": [3, 4, 3], "reward": 5000,
	"names": ["Xích Diệm", "Thạch Trụ", "Nanh Lửa"],   # no-tr (tên riêng)
	"title": "Ba ngọn đuốc ở vụng Đầu Lâu",
	"lines": [
		"Thuyền trưởng, khoan gọi rượu đã. Người của phủ trấn thủ Đông Lam nhờ tôi tìm một kẻ gan lì mà kín miệng.",
		"Ba chiến thuyền Xích Thạch đã lẻn vào neo ở vụng sau Đảo Đầu Lâu: Xích Diệm, Thạch Trụ và Nanh Lửa. Đủ gió là chúng kéo sang đánh úp Bến San Hô.",
		"Hạm đội Đông Lam còn ở tận phía nam, về không kịp. Đánh thẳng thì ba tàu ấy thừa pháo để nghiền nát bất cứ ai.",
		"Nhưng lúc neo, phần lớn lính của chúng lên bờ, trên tàu chỉ còn toán canh. Kho thuốc súng nằm ở tầng dưới cùng.",
		"Mang theo ba thùng thuốc nổ. Neo tàu ở xa, đợi đêm xuống rồi bơi vào, lặn khi xuồng tuần tra đi ngang. Leo lên từng tàu, xuống kho thuốc súng, gài ngòi cháy chậm rồi rút.",
		"Ba tàu chìm là có 5.000 vàng. Không để chúng kịp báo động thì phủ trấn thủ thưởng thêm, vì sẽ chẳng ai biết bàn tay Đông Lam nhúng vào.",
	],
	"busy": "Thuyền trưởng đang ôm nhiều việc quá. Xong bớt hợp đồng rồi quay lại, tôi có việc lớn muốn nhờ.",
	"after": "Chủ quán Bến San Hô nhắn: phủ trấn thủ Đông Lam gửi lời cảm ơn. Vụng Đầu Lâu giờ chỉ còn ba đống gỗ cháy.",
}

var world: Node
var quests: Node
var _sites := {}           # id nhiệm vụ -> chỗ neo (xem site())
var _live := {}            # id nhiệm vụ -> trạng thái đang chạy (xem live())
var _tick := 0.0
var _any := false          # đang có nhiệm vụ phá tàu
var _masked := false       # đang giữ mặt nạ nước trong lòng xuồng (Ocean.set_boat_mask)
var _hint_t := 0.0
var _busy_told := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 90417
	# Thoát game lúc ngòi đang cháy: thùng không còn nữa, trả lại cho người chơi (kẻo mất trắng, kẹt nhiệm vụ).
	var planted := false
	for k_v: Variant in world.get("kegs"):
		planted = planted or (is_instance_valid(k_v) and is_instance_valid((k_v as PowderKeg).ship) and (k_v as PowderKeg).ship.has_meta("sab"))
	for q: Dictionary in _quests():
		var lit := int(q.get("lit", 0))
		if lit > 0 and not planted:
			Game.charges = mini(PowderKeg.MAX, Game.charges + lit)
			q["lit"] = 0


func _exit_tree() -> void:
	for qid: String in _live:
		_free_boats(_live[qid])
	_unmask()


## Tàu neo của nhiệm vụ mà chưa ai trên đó thấy người chơi: chưa phải mối đe doạ, thuỷ thủ tàu mình không rung chuông,
## không tự bắn, không tự lái vào đánh (kẻo làm lộ thuyền trưởng đang bơi vào).
static func quiet(e: Ship) -> bool:
	return e.has_meta("sab") and (e.has_meta("sab_covert") or not bool(e.get_meta("sab_alarm", true)))


# ---------- Nhiệm vụ: tạo, chữ hiển thị ----------

func _quests() -> Array:
	var out: Array = []
	for q: Dictionary in (quests.get("data") as Dictionary).get("active", []):
		if str(q.get("kind", "")) == "sabotage":
			out.append(q)
	return out


func _quest(qid: String) -> Dictionary:
	for q: Dictionary in _quests():
		if str(q["id"]) == qid:
			return q
	return {}


## Điền các trường của một hợp đồng phá tàu ngẫu nhiên vào q. false = không tìm được vụng neo nào.
func fill(q: Dictionary, island_id := "") -> bool:
	var rng: RandomNumberGenerator = quests.get("_rng")
	var here: Island = world.get("_land_island")
	# Cảng của nước đang có chiến tranh thì có khi nhờ phá tàu hải quân nước kia; còn lại là tàu hải tặc.
	var hirer := str(Nations.PORT_NATION.get(str(here.def["id"]), "")) if here != null else ""
	var foe := ""
	for pair: Array in Nations.AT_WAR:
		if pair[0] == hirer:
			foe = pair[1]
		elif pair[1] == hirer:
			foe = pair[0]
	var navy := foe != "" and rng.randf() < 0.5
	var gang: String = Nations.GANGS[rng.randi() % Nations.GANGS.size()]
	var seed_v := rng.randi() % 100000
	var pool: Array = []
	if island_id != "":
		var one: Island = quests.call("_island", island_id)
		if one != null:
			pool.append(one)
	else:
		pool = quests.call("_wild_islands")
		if here != null:
			# Ưu tiên mấy đảo hoang gần cảng đang đứng (khỏi đi nửa hải đồ).
			pool.sort_custom(func(a: Island, b: Island) -> bool:
				return a.position.distance_squared_to(here.position) < b.position.distance_squared_to(here.position))
			pool = pool.slice(0, 5)
	var tier := 3 if Game.tier(Game.current) < 4 else 4
	var pick: Island = null
	var start := seed_v % maxi(1, pool.size())
	for k in pool.size():
		var isl: Island = pool[(start + k) % pool.size()]
		if bool(_find_site(isl, seed_v, float(Game.SHIPS[tier]["length"])).ok):
			pick = isl
			break
	if pick == null:
		return false
	var names: Array = []
	while names.size() < NEED:
		var nm: String = NAMES[rng.randi() % NAMES.size()]
		if not names.has(nm):
			names.append(nm)
	q["kind"] = "sabotage"
	q["island"] = str(pick.def["id"])
	q["seed"] = seed_v
	q["names"] = names
	q["fac"] = "navy" if navy else "pirate"
	q["nat"] = foe if navy else gang
	q["tiers"] = [tier, tier, tier]
	q["sunk"] = []
	q["seen"] = false
	q["lit"] = 0
	q["reward"] = 1500 + 600 * Game.tier(Game.current) + (400 if navy else 0) + rng.randi_range(0, 300)
	# title / desc lưu save bằng tiếng Việt; hiển thị qua title() / desc().
	q["title"] = "Phá tàu: %s" % str(quests.call("_isl_vi", q["island"]))
	q["desc"] = "Ba tàu đang neo ở vụng cạnh %s. Lẻn lên từng tàu, gài thuốc nổ vào kho thuốc súng." % str(quests.call("_isl_vi", q["island"]))   # no-tr (bản lưu)
	return true


## Bản chính đã nhận / đã xong chưa: 0 chưa, 1 đang làm, 2 xong.
func main_state() -> int:
	return int((quests.get("data") as Dictionary).get("sab_main", 0))


## Nhận bản chính (không qua lời thoại: kịch bản thử và talk() dùng chung).
func give_main() -> Dictionary:
	var data: Dictionary = quests.get("data")
	var q := {"id": str(quests.call("_next_id")), "kind": "sabotage", "story": false, "main": true,
		"island": MAIN.island, "seed": MAIN.seed, "names": (MAIN.names as Array).duplicate(), "fac": MAIN.fac, "nat": MAIN.nat,
		"tiers": (MAIN.tiers as Array).duplicate(), "sunk": [], "seen": false, "lit": 0, "reward": MAIN.reward,
		"title": MAIN.title, "desc": MAIN.lines[1]}
	(data["active"] as Array).append(q)
	data["sab_main"] = 1
	Sfx.play("coin")
	Game.say(tr("Nhận hợp đồng · %s") % title(q))
	Game.save_game()
	return q


## Nói chuyện với chủ quán: ở Bến San Hô, lần đầu (sau khi đã làm xong vài việc) ông ta giao bản chính bằng lời thoại.
## Trả về true nếu đã mở lời thoại (khỏi mở bảng hợp đồng lần này).
func talk(n: Node) -> bool:
	var here: Island = world.get("_land_island")
	var data: Dictionary = quests.get("data")
	if str(n.get("role")) != "tavern" or here == null or str(here.def["id"]) != str(MAIN.port) or main_state() != 0 \
			or int(data.get("done", 0)) < 2 or quests.call("_island", str(MAIN.island)) == null:
		return false
	var hud: Node = world.get("hud")
	var busy := 0
	for a: Dictionary in data["active"]:
		if not bool(a.get("story", false)):
			busy += 1
	if busy >= int(quests.MAX_CONTRACTS):
		# Đang ôm đủ hợp đồng: nhắc một lần mỗi phiên rồi mở bảng như thường.
		if _busy_told:
			return false
		_busy_told = true
		hud.call("show_dialogue", str(n.get("display_name")), [MAIN.busy], func() -> void: quests.call("_open_board"))
		return true
	hud.call("show_dialogue", str(n.get("display_name")), MAIN.lines, func() -> void: give_main())
	return true


func title(q: Dictionary) -> String:
	if bool(q.get("main", false)):
		return tr(str(MAIN.title))
	return tr("Phá tàu: %s") % str(quests.call("_isl_name", str(q.get("island", ""))))


func desc(q: Dictionary) -> String:
	var nm: Array = q.get("names", ["", "", ""])
	var s := site(q)
	var d: Vector3 = s.dir
	var side := tr("bắc") if d.z < -0.7 else (tr("nam") if d.z > 0.7 else (tr("đông") if d.x > 0.0 else tr("tây")))
	var who := Nations.label(str(q.get("fac", "pirate")), str(q.get("nat", "")))
	var text := tr("Ba tàu %s (%s, %s, %s) đang thả neo ở vụng phía %s của %s, phần lớn thuỷ thủ đã lên bờ.") \
		% [who, str(nm[0]), str(nm[1]), str(nm[2]), side, str(quests.call("_isl_name", str(q.get("island", ""))))]
	text += " " + tr("Neo tàu mình ở xa rồi bơi vào (đêm tối dễ lọt hơn, lặn khi xuồng tuần tra đi ngang). Bám mạn leo lên từng tàu, xuống kho thuốc súng ở tầng dưới cùng, [F] gài thuốc nổ ngòi cháy chậm rồi rút ra xa.")
	text += " " + tr("Cần %d thùng thuốc nổ gài tàu (mua ở cảng). Không để chúng báo động thì thưởng thêm %d%%.") % [NEED, int(BONUS * 100.0)]
	return text


func objective(q: Dictionary) -> String:
	var st: Dictionary = _live.get(str(q["id"]), {})
	var sunk := (q.get("sunk", []) as Array).size()
	var lit := int(q.get("lit", 0))
	if int(st.get("level", 0)) >= 2:
		return tr("Bị lộ! Đánh chìm cả ba tàu: %d/%d") % [sunk, NEED]
	return tr("Gài thuốc nổ kho thuốc súng  ·  chìm %d/%d  ·  đang cháy ngòi %d  ·  mang %d thùng") % [sunk, NEED, lit, Game.charges]


func target(q: Dictionary) -> Dictionary:
	var s := site(q)
	return {"pos": (s.c as Vector3) + Vector3(0, 12, 0), "r": float(s.gap) + 110.0}


# ---------- Chỗ neo ----------

## Chỗ neo của nhiệm vụ q: {ok, c (tâm dãy tàu), dir (từ đảo ra khơi), along (dọc dãy tàu), gap (khoảng cách hai
## tàu liền nhau), L (chiều dài tàu lớn nhất), yaw (hướng mũi)}. Tính từ đảo + seed, không lưu toạ độ vào save.
func site(q: Dictionary) -> Dictionary:
	var qid := str(q["id"])
	if _sites.has(qid):
		return _sites[qid]
	var L := 0.0
	for t: Variant in q.get("tiers", [3, 3, 3]):
		L = maxf(L, float(Game.SHIPS[clampi(int(t), 0, Game.SHIPS.size() - 1)]["length"]))
	var isl: Island = quests.call("_island", str(q.get("island", "")))
	var s := _find_site(isl, int(q.get("seed", 0)), L) if isl != null else {}
	if s.is_empty():
		# Đảo không còn trên hải đồ: neo giữa biển trống.
		s = _site_at(quests.call("_open_sea_point", int(q.get("seed", 0))), Vector3(1, 0, 0), L, false)
	_sites[qid] = s
	return s


func _site_at(c: Vector3, dir: Vector3, L: float, ok: bool) -> Dictionary:
	var along := Vector3(-dir.z, 0, dir.x)
	return {"ok": ok, "c": Vector3(c.x, 0, c.z), "dir": dir, "along": along, "gap": L + 26.0, "L": L, "yaw": atan2(-along.x, -along.z)}


## Dò quanh đảo một chỗ nước đủ sâu cho ba tàu nằm thành dãy dọc bờ, xuồng tuần tra chèo vòng quanh không mắc cạn,
## không nằm trước cảng. Không có thì lùi hẳn ra ngoài vòng bao của đảo (ok = false).
func _find_site(isl: Island, seed_v: int, L: float) -> Dictionary:
	var a0 := float(seed_v % 360) * TAU / 360.0
	for offs: Array in [[90.0, 130.0, 170.0], [220.0, 280.0]]:
		for k in 36:
			var a := a0 + TAU * k / 36.0
			var d2 := Vector2(cos(a), sin(a))
			if isl.has_port and d2.dot(isl.port_dir) > 0.25:
				continue
			var dir := Vector3(d2.x, 0, d2.y)
			var edge := isl.extent(d2)
			for off: float in offs:
				var s := _site_at(isl.position + dir * (edge + off), dir, L, true)
				if _site_ok(s):
					return s
	var dir0 := Vector3(cos(a0), 0, sin(a0))
	return _site_at(isl.position + dir0 * (isl.bound + 220.0), dir0, L, false)


func _site_ok(s: Dictionary) -> bool:
	var c: Vector3 = s.c
	var dir: Vector3 = s.dir
	var along: Vector3 = s.along
	var gap: float = s.gap
	var L: float = s.L
	if Game.edge_dist(c) > Game.WORLD_RADIUS - 500.0:
		return false
	for o: Island in world.get("islands"):
		if o.has_port and Vector2(o.pier_end.x - c.x, o.pier_end.z - c.z).length() < 420.0:
			return false
	# Dưới ba thân tàu phải đủ sâu (tàu máy coi nước nông hơn 4,5 m là bãi cạn).
	for j in 3:
		var at := c + along * ((j - 1) * gap)
		for o2: Vector3 in [Vector3.ZERO, along * (L * 0.5 + 6.0), -along * (L * 0.5 + 6.0), dir * 9.0, -dir * 9.0]:
			if float(world.call("terrain_height", at + o2)) > -6.5:
				return false
	# Vòng chèo của xuồng tuần tra: nước sâu quá đầu người (xuồng không leo lên bãi).
	var tr_ := _track(s)
	for i in 24:
		var p: Vector3 = _track_at(tr_, float(tr_.len) * i / 24.0)[0]
		if float(world.call("terrain_height", p)) > -1.6:
			return false
	return true


## Vòng chèo quanh dãy tàu: hai đoạn thẳng dọc hai bên, hai nửa vòng tròn ở hai đầu.
func _track(s: Dictionary) -> Dictionary:
	var a := float(s.gap) + float(s.L) * 0.5 + 22.0
	return {"c": s.c, "dir": s.dir, "along": s.along, "a": a, "len": 4.0 * a + TAU * TRACK_R}


## [vị trí, hướng đi] tại quãng u trên vòng chèo.
func _track_at(t: Dictionary, u: float) -> Array:
	var c: Vector3 = t.c
	var dir: Vector3 = t.dir
	var along: Vector3 = t.along
	var a: float = t.a
	var r := TRACK_R
	u = fposmod(u, float(t.len))
	if u < 2.0 * a:
		return [c + along * (u - a) + dir * r, along]
	u -= 2.0 * a
	if u < PI * r:
		var w := u / r
		return [c + along * (a + sin(w) * r) + dir * (cos(w) * r), along * cos(w) - dir * sin(w)]
	u -= PI * r
	if u < 2.0 * a:
		return [c + along * (a - u) - dir * r, -along]
	var w2 := (u - 2.0 * a) / r
	return [c - along * (a + sin(w2) * r) - dir * (cos(w2) * r), -along * cos(w2) + dir * sin(w2)]


# ---------- Trạng thái đang chạy ----------

## Trạng thái đang chạy của nhiệm vụ q: {ships: [Ship x3], boats, level, t, weighed, warned, grace, spot_t, body_t, kegs}.
func live(q: Dictionary) -> Dictionary:
	var qid := str(q["id"])
	if not _live.has(qid):
		_live[qid] = {"ships": [null, null, null], "boats": [], "level": 0, "t": 0.0, "weighed": false, "warned": false,
			"grace": false, "spot_t": 0.0, "body_t": 0.0, "kegs": []}
	return _live[qid]


func _is_sunk(q: Dictionary, i: int) -> bool:
	for v: Variant in q.get("sunk", []):
		if int(v) == i:
			return true
	return false


func _night() -> float:
	var dn: Variant = world.get("daynight")
	if dn != null and is_instance_valid(dn):
		return clampf(float((dn as Node).get("night")), 0.0, 1.0)
	return 1.0 if Game.day_time > 19.5 or Game.day_time < 4.5 else 0.0


func _ship_ok(e: Variant) -> bool:
	return e != null and is_instance_valid(e) and not (e as Ship).sinking


func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		var dt := 0.25 - _tick
		_tick = 0.25
		_step(dt)
	if not _any:
		return
	_hint_t = maxf(0.0, _hint_t - delta)
	# Xuồng tuần tra: chèo mỗi khung (chỉ khi người chơi ở gần mới dựng).
	var focus: Vector3 = world.call("focus_position")
	var near: Array = []
	for qid: String in _live:
		var st: Dictionary = _live[qid]
		for b: Dictionary in st.boats:
			_row(b, delta, int(st.level) >= 2, focus)
			if (b.node as Node3D).global_position.distance_to(focus) < 160.0:
				near.append(b.node)
	_mask(near)


func _step(dt: float) -> void:
	var qs := _quests()
	_any = not qs.is_empty()
	_top_up()
	var keep := {}
	for q: Dictionary in qs:
		keep[str(q["id"])] = true
		_step_quest(q, dt)
	for qid: String in _live.keys():
		if not keep.has(qid):
			_release(qid)


## Kho tàu mình có thùng thuốc nổ dự trữ (Ammo "keg", mua ở tab Đạn pháo): lên tàu là tự lấy cho đủ số mang theo.
func _top_up() -> void:
	if Game.charges >= PowderKeg.MAX or Ammo.count("keg") <= 0 or not bool(world.call("player_captain_aboard")):
		return
	var n := Ammo.spend("keg", PowderKeg.MAX - Game.charges)
	Game.charges += n
	Game.say(tr("Lấy %d thùng thuốc nổ từ kho tàu (mang %d/%d, kho còn %d).") % [n, Game.charges, PowderKeg.MAX, Ammo.count("keg")])


func _step_quest(q: Dictionary, dt: float) -> void:
	var st := live(q)
	var s := site(q)
	var c: Vector3 = s.c
	var focus: Vector3 = world.call("focus_position")
	var d := Vector2(focus.x - c.x, focus.z - c.z).length()
	var ships: Array = st.ships
	var have := 0
	for i in NEED:
		if not _ship_ok(ships[i]):
			ships[i] = null
		else:
			have += 1
	if have == 0 and int(st.level) != 0:
		# Cả ba đã đi khuất (người chơi bỏ đi xa): lần sau quay lại chúng đã về neo như cũ.
		st.level = 0
		st.t = 0.0
		st.weighed = false
		st.spot_t = 0.0
		st.body_t = 0.0
	if d < SPAWN_R and int(st.level) < 2:
		for i in NEED:
			if ships[i] == null and not _is_sunk(q, i):
				ships[i] = _adopt(q, i)
				if ships[i] == null:
					ships[i] = _make_ship(q, i, s)
					var ps0: Ship = world.get("player_ship")
					# Tàu mình đã nằm sẵn trong tầm thấy lúc chúng hiện ra (đọc save ngay cạnh vụng): chưa tính là bị lộ.
					if is_instance_valid(ps0) and Vector2(ps0.global_position.x - c.x, ps0.global_position.z - c.z).length() < SHIP_SEE_DAY * 1.2:
						st.grace = true
	if d < BOAT_R and (st.boats as Array).is_empty() and have > 0 and bool(s.ok):
		for k in 2:
			(st.boats as Array).append(_make_boat(q, k, s))
	elif (d > BOAT_R + 250.0 or have == 0) and not (st.boats as Array).is_empty():
		_free_boats(st)
	_track_kegs(q, st)
	if have == 0:
		return
	for i in NEED:
		if ships[i] != null:
			_walk_sentries(ships[i], dt)
	if int(st.level) < 2:
		_detect(q, st, s, dt)
	else:
		_alarm_step(q, st, s, dt)


# ---------- Tàu neo và toán canh ----------

## Dựng lại nút Sabotage giữa chừng (đọc lại save trong cùng phiên): nhận lại tàu của nhiệm vụ còn trên biển.
func _adopt(q: Dictionary, i: int) -> Ship:
	for e_v: Variant in world.get("enemies"):
		if _ship_ok(e_v) and str((e_v as Ship).get_meta("sab", "")) == str(q["id"]) and int((e_v as Ship).get_meta("sab_i", -1)) == i:
			var st := live(q)
			if not (e_v as Ship).has_meta("sab_alarm"):
				st.level = 2
				st.weighed = true
			elif bool((e_v as Ship).get_meta("sab_alarm")):
				st.level = maxi(int(st.level), 2 if bool(q.get("seen", false)) else 1)
			return e_v
	return null


func _make_ship(q: Dictionary, i: int, s: Dictionary) -> Ship:
	var tiers: Array = q.get("tiers", [3, 3, 3])
	var prev: int = world.get("spawn_tier")
	world.set("spawn_tier", clampi(int(tiers[i]), 0, Game.SHIPS.size() - 1))
	# Tàu máy chỉ sinh được giữa biển trống: sinh ngoài khơi rồi đặt vào chỗ neo.
	var off: Vector3 = quests.call("_open_sea_point", int(q.get("seed", 0)) * 7 + i)
	var e: Ship = world.call("_spawn_enemy", true, str(q.get("fac", "pirate")), off, str(q.get("nat", "")))
	world.set("spawn_tier", prev)
	if e == null:
		return null
	var at: Vector3 = (s.c as Vector3) + (s.along as Vector3) * ((i - 1) * float(s.gap))
	e.global_position = Vector3(at.x, 0, at.z)
	e.rotation.y = float(s.yaw)
	e.anchored = true
	e.sail_level = 0
	e.sail_target = 0
	e.speed = 0.0
	e.velocity = Vector3.ZERO
	var names: Array = q.get("names", ["", "", ""])
	e.display_name = "%s  ·  %s" % [str(names[i]), Nations.label(e.faction, e.nation)]
	e.set_meta("sab", str(q["id"]))
	e.set_meta("sab_i", i)
	e.set_meta("sab_alarm", false)          # world._update_enemy_crews: báo động của tàu này do đây quyết
	if not bool(q.get("seen", false)):
		e.set_meta("sab_covert", true)      # chìm mà chưa ai thấy mặt: không ai biết là mình (world._on_enemy_sunk)
	var ai: Node = e.get_meta("ai", null)
	if ai != null:
		ai.process_mode = Node.PROCESS_MODE_DISABLED
	# Toán canh neo thay cho đủ trạm (người còn lại coi như đã lên bờ).
	var full: Array = e.get_meta("stations", [])
	e.set_meta("sab_sts", full)
	var watch := _watch_stations(e, full)
	e.set_meta("stations", watch)
	e.crew_count = watch.size()
	return e


## Trạm của toán canh neo: [trực lái, gác mạn trái, gác mạn phải, người nghỉ dưới khoang...]. Hai lính gác đổi chỗ
## giữa các chỗ tựa lan can có sẵn (Crew.activity_spots, đã kiểm đứng được), mặt quay ra biển.
func _watch_stations(e: Ship, full: Array) -> Array:
	var out: Array = []
	if full.is_empty():
		return out
	out.append((full[0] as Dictionary).duplicate())
	var posts := [[], []]
	var spots: Array = e.get_meta("spots", [])
	for k in spots.size():
		var sp: Dictionary = spots[k]
		if str(sp.act) == "rail":
			(posts[0 if (sp.pos as Vector3).x < 0.0 else 1] as Array).append({"pos": sp.pos, "yaw": sp.yaw, "spot": k})
	e.set_meta("sab_posts", posts)
	for side in 2:
		var list: Array = posts[side]
		if list.is_empty():
			continue
		var p0: Dictionary = list[0 if side == 0 else list.size() - 1]
		out.append({"kind": "watch", "pos": p0.pos, "yaw": p0.yaw, "level": 0, "gun": -1, "side": side,
			"k": 0 if side == 0 else list.size() - 1, "step": 1 if side == 0 else -1, "wait": _rng.randf_range(4.0, 10.0)})
	# Người nghỉ: lấy chỗ của người dự bị dưới khoang (phòng ngủ, bếp), thiếu thì dự bị trên boong.
	for below: bool in [true, false]:
		for st: Dictionary in full:
			if out.size() < WATCH and str(st.kind) == "reserve" and (int(st.level) > 0) == below:
				out.append(st.duplicate())
	for i in out.size():
		(out[i] as Dictionary)["idx"] = i
	return out


## Lính gác đứng một lúc ở lan can rồi sang chỗ kế (đi bằng đường đi có sẵn của thuỷ thủ, không xuyên đồ).
func _walk_sentries(e: Ship, dt: float) -> void:
	if not e.crew_spawned or not e.has_meta("sab_alarm") or bool(e.get_meta("sab_alarm")):
		return
	var posts: Array = e.get_meta("sab_posts", [[], []])
	var claims: Dictionary = e.get_meta("spot_claims", {})
	for c_v: Variant in e.crew:
		if not is_instance_valid(c_v):
			continue
		var f: Fighter = c_v
		if not f.alive or str(f.station.get("kind", "")) != "watch" or f.state != "idle" or not f.route.is_empty():
			continue
		var st: Dictionary = f.station
		var list: Array = posts[int(st.side)]
		if list.size() < 2:
			continue
		st["wait"] = float(st.wait) - dt
		if float(st.wait) > 0.0:
			continue
		var k := int(st.k) + int(st.step)
		if k < 0 or k >= list.size():
			st["step"] = -int(st.step)
			k = int(st.k) + int(st.step)
		var old: Dictionary = list[int(st.k)]
		if claims.get(int(old.spot)) == f:
			claims.erase(int(old.spot))
		var nxt: Dictionary = list[k]
		claims[int(nxt.spot)] = f       # người đang sinh hoạt không ra tựa đúng chỗ này
		e.set_meta("spot_claims", claims)
		st["k"] = k
		st["pos"] = nxt.pos
		st["yaw"] = nxt.yaw
		st["wait"] = _rng.randf_range(9.0, 15.0)
		f.assign(st)


## Báo động / cảnh giác: bỏ toán canh, ai còn sống chạy về trạm chiến đấu (lái, pháo, buồm).
func _to_stations(e: Ship) -> void:
	if not e.has_meta("sab_sts"):
		return
	var full: Array = e.get_meta("sab_sts")
	e.remove_meta("sab_sts")
	e.set_meta("stations", full)
	e.set_meta("spot_claims", {})
	var k := 0
	for c_v: Variant in e.crew:
		if not is_instance_valid(c_v) or not (c_v as Fighter).alive:
			continue
		while k < full.size() and str((full[k] as Dictionary).kind) == "top":
			k += 1
		if k >= full.size():
			break
		(c_v as Fighter).assign(full[k])
		k += 1


# ---------- Bị phát hiện ----------

func _detect(q: Dictionary, st: Dictionary, s: Dictionary, dt: float) -> void:
	var ch: Node3D = world.get("character")
	var night := _night()
	var ships: Array = st.ships
	# 1) Lính trên tàu thấy người chơi và còn sống đủ lâu để hô; 2) lính thấy xác đồng bọn.
	var spotted := false
	var body := false
	for e_v: Variant in ships:
		if e_v == null:
			continue
		var e: Ship = e_v
		var dead: Array = []
		for c_v: Variant in e.crew:
			if is_instance_valid(c_v) and not (c_v as Fighter).alive:
				dead.append(c_v)
		for c_v: Variant in e.crew:
			if not is_instance_valid(c_v) or not (c_v as Fighter).alive:
				continue
			var f: Fighter = c_v
			spotted = spotted or f.state == "combat"
			if f.state != "idle" or f.sleep_t > 0.0:
				continue
			for b: Fighter in dead:
				var to := b.position - f.position
				if absf(to.y) < 1.2 and Vector2(to.x, to.z).length() < 6.5 and f.facing_dir().dot(Vector3(to.x, 0, to.z).normalized()) > 0.1:
					body = true
		# 3) Tàu neo bị bắn / bị nổ trên boong.
		var ai: Node = e.get_meta("ai", null)
		if ai != null and float(ai.get("aggro")) > 0.0:
			ai.set("aggro", 0.0)
			if Time.get_ticks_msec() - int(world.get("_last_fire_ms")) < 6000:
				_raise(q, st, 2, tr("Pháo nổ giữa vụng neo: cả ba tàu báo động!"))
				return
			_raise(q, st, 1, "")
	st.spot_t = float(st.spot_t) + dt if spotted else 0.0
	st.body_t = float(st.body_t) + dt if body else 0.0
	if float(st.spot_t) >= SHOUT_T:
		_raise(q, st, 2, tr("Lính gác hô báo động! Cả vụng neo đã biết có kẻ lẻn vào."))
		return
	if float(st.body_t) >= BODY_T:
		_raise(q, st, 2, tr("Lính gác thấy xác đồng bọn: báo động!"))
		return
	# 4) Xuồng tuần tra thấy người đang bơi nổi / đang bám mạn (lặn thì khuất).
	var exposed: bool = ch != null and bool(ch.get("active")) and bool(ch.get("alive")) and not bool(ch.get("underwater")) \
		and str(ch.get("level")) in ["swim", "hull"]
	var see_r := lerpf(BOAT_SEE_DAY, BOAT_SEE_NIGHT, night) * (1.5 if int(st.level) == 1 else 1.0)
	for b: Dictionary in st.boats:
		var bd := (b.node as Node3D).global_position.distance_to(ch.global_position) if ch != null else 1e9
		if exposed and bd < see_r:
			b.meter = float(b.meter) + dt / lerpf(0.9, 2.4, bd / see_r)
			if float(b.meter) > 0.25 and _hint_t <= 0.0:
				_hint_t = 25.0
				Game.say(tr("Xuồng tuần tra đang soi về phía bạn: giữ C lặn xuống cho khuất!"))
			if float(b.meter) >= 1.0:
				_raise(q, st, 2, tr("Xuồng tuần tra thấy bạn dưới nước: báo động!"))
				return
		else:
			b.meter = maxf(0.0, float(b.meter) - dt * 0.35)
	# 5) Tàu người chơi vào quá gần vụng.
	var ps: Ship = world.get("player_ship")
	if is_instance_valid(ps) and not ps.sinking:
		var c: Vector3 = s.c
		var dps := Vector2(ps.global_position.x - c.x, ps.global_position.z - c.z).length()
		var r := lerpf(SHIP_SEE_DAY, SHIP_SEE_NIGHT, night)
		if bool(st.grace):
			st.grace = dps < r * 1.15
		elif dps < r:
			_raise(q, st, 2, tr("Lính canh thấy tàu bạn tiến vào vụng neo: báo động!"))
			return
		if dps < r * 1.7 and not bool(st.warned) and bool(world.call("player_captain_aboard")):
			st.warned = true
			Game.say(tr("Vụng neo ở ngay phía trước. Tàu vào gần hơn %d m nữa là lính canh thấy: thả neo ở đây rồi bơi vào.") % int(maxf(0.0, dps - r)))
		elif dps > r * 2.2:
			st.warned = false


## Nâng mức báo động của cả vụng. level 1 = cảnh giác (nghe nổ), 2 = báo động (bị lộ).
func _raise(q: Dictionary, st: Dictionary, level: int, why: String) -> void:
	if level <= int(st.level):
		return
	var calm := int(st.level) == 0
	st.level = level
	var ch: Node = world.get("character")
	for e_v: Variant in st.ships:
		if e_v == null:
			continue
		var e: Ship = e_v
		if e.has_meta("sab_alarm"):
			e.set_meta("sab_alarm", true)
		e.alarm = true
		_to_stations(e)
		if level >= 2:
			if e.has_meta("sab_covert"):
				e.remove_meta("sab_covert")
			# Người chơi đang ở trên tàu này: cả tàu xông tới.
			if ch != null and ch.get("ship") == e:
				for c_v: Variant in e.crew:
					if is_instance_valid(c_v) and (c_v as Fighter).alive:
						(c_v as Fighter).alert(ch, false)
	if level >= 2:
		st.t = 0.0
		for e_v: Variant in st.ships:
			if e_v != null:
				Sfx.play("combat_bell", (e_v as Ship).global_position, 2.0)
				break
		Sfx.play("alert")
		Game.say(why)
		if not bool(q.get("seen", false)):
			q["seen"] = true
			Game.say(tr("Mất phần thưởng giữ kín. Chúng sắp nhổ neo: phá nốt hoặc đánh chìm cả ba!"))
			Game.save_game()
	elif calm:
		Game.say(tr("Tiếng nổ làm cả vụng choàng dậy: thuỷ thủ các tàu còn lại đổ lên boong canh chừng."))


## Đang báo động: xuồng nổ súng, hết WEIGH_T giây thì ba tàu nhổ neo, quanh quẩn gần vụng mà săn.
func _alarm_step(q: Dictionary, st: Dictionary, s: Dictionary, dt: float) -> void:
	st.t = float(st.t) + dt
	var ch: Node3D = world.get("character")
	var exposed: bool = ch != null and bool(ch.get("active")) and bool(ch.get("alive")) and not bool(ch.get("underwater")) \
		and str(ch.get("level")) in ["swim", "hull"]
	for b: Dictionary in st.boats:
		b.shoot_t = float(b.shoot_t) - dt
		var from: Vector3 = (b.node as Node3D).global_position + Vector3(0, 1.1, 0)
		if exposed and float(b.shoot_t) <= 0.0 and from.distance_to(ch.global_position) < 55.0:
			b.shoot_t = _rng.randf_range(4.0, 6.5)
			var hit := _rng.randf() < clampf(0.55 - from.distance_to(ch.global_position) * 0.008, 0.12, 0.5)
			var aim := ch.global_position + Vector3(0, 0.3, 0) + (Vector3.ZERO if hit else Vector3(_rng.randf_range(-1.5, 1.5), 0.2, _rng.randf_range(-1.5, 1.5)))
			FX.pistol_smoke(world, from, (aim - from).normalized())
			FX.tracer(world, from, aim)
			Sfx.play("pistol", from, -3.0)
			b.shots = int(b.shots) + 1
			if hit:
				b.hits = int(b.hits) + 1
				ch.call("hurt", 16.0, null, "pistol")
	if not bool(st.weighed) and float(st.t) >= WEIGH_T:
		st.weighed = true
		var left := 0
		for e_v: Variant in st.ships:
			if e_v != null:
				_weigh(e_v)
				left += 1
		if left > 0 and (world.call("focus_position") as Vector3).distance_to(s.c) < 900.0:
			Sfx.shout("combat_on", 6.0)
			Game.say(tr("Các tàu trong vụng nhổ neo, giương buồm đi lùng kẻ phá hoại!"))
	if bool(st.weighed):
		for e_v: Variant in st.ships:
			if e_v == null:
				continue
			var e: Ship = e_v
			var ai: Node = e.get_meta("ai", null)
			if ai == null:
				continue
			ai.set("aggro", maxf(float(ai.get("aggro")), 120.0))
			# Không bỏ vụng đi mất: lang thang thì quay về quanh chỗ neo.
			if e.global_position.distance_to(s.c) > 600.0:
				ai.set("waypoint", (s.c as Vector3) + (s.dir as Vector3) * 220.0)
				ai.set("wp_timer", 60.0)


func _weigh(e: Ship) -> void:
	if e.has_meta("sab_alarm"):
		e.remove_meta("sab_alarm")
	e.anchored = false
	e.sail_level = 1
	e.sail_target = 1
	var ai: Node = e.get_meta("ai", null)
	if ai != null:
		ai.process_mode = Node.PROCESS_MODE_INHERIT
		ai.set("aggro", 600.0)


# ---------- Thuốc nổ ----------

## world.plant_keg hỏi: gài trong kho thuốc súng của tàu s thì ngòi dài bao nhiêu giây (0 = ngòi thường).
func keg_fuse(s: Ship, powder: bool) -> float:
	if not powder or not s.has_meta("sab"):
		return 0.0
	var q := _quest(str(s.get_meta("sab")))
	if q.is_empty():
		return 0.0
	var last := -1.0
	for one: Dictionary in live(q).kegs:
		var k: Variant = one.keg
		if is_instance_valid(k) and not (k as PowderKeg).exploded:
			last = maxf(last, (k as PowderKeg).time_left())
	return SLOW_FUSE if last < 0.0 else maxf(FUSE_MIN, last + FUSE_STEP)


## Theo dõi các thùng đang cháy ngòi trên tàu của nhiệm vụ: ghi q.lit (để trả lại nếu thoát game giữa chừng).
func _track_kegs(q: Dictionary, st: Dictionary) -> void:
	var qid := str(q["id"])
	var kegs: Array = st.kegs
	for k_v: Variant in world.get("kegs"):
		if not is_instance_valid(k_v):
			continue
		var k: PowderKeg = k_v
		if k.exploded or not k.powder or not is_instance_valid(k.ship) or str(k.ship.get_meta("sab", "")) != qid:
			continue
		if kegs.any(func(o: Dictionary) -> bool: return o.keg == k):
			continue
		kegs.append({"keg": k, "i": int(k.ship.get_meta("sab_i", 0))})
		var left := NEED - (q.get("sunk", []) as Array).size() - kegs.size()
		if kegs.size() == 1:
			Game.say(tr("Ngòi cháy chậm: %d phút nữa mới nổ. Thùng gài sau sẽ nổ nối đuôi thùng này.") % int(round(k.fuse / 60.0)))
		if left > 0:
			Game.say(tr("Còn %d tàu chưa gài. Rời tàu này cho êm.") % left)
		else:
			Game.say(tr("Đã gài đủ. Bơi ra thật xa trước khi nổ!"))
	var burning := 0
	for one: Dictionary in kegs.duplicate():
		var kk: Variant = one.keg
		if is_instance_valid(kk) and not (kk as PowderKeg).exploded:
			burning += 1
			continue
		kegs.erase(one)
		# Thùng mất mà tàu chưa chìm (tàu bị dọn khi người chơi bỏ đi rất xa): trả lại thùng.
		if not is_instance_valid(kk) and not _is_sunk(q, int(one.i)):
			Game.charges = mini(PowderKeg.MAX, Game.charges + 1)
	if burning != int(q.get("lit", 0)):
		q["lit"] = burning
		Game.save_game()


## quests.on_enemy_sunk / on_boarding_won: một tàu của nhiệm vụ vừa chìm (hoặc bị chiếm).
func on_sunk(ship: Ship) -> void:
	if not ship.has_meta("sab"):
		return
	var q := _quest(str(ship.get_meta("sab")))
	var i := int(ship.get_meta("sab_i", 0))
	ship.remove_meta("sab")
	if q.is_empty() or _is_sunk(q, i):
		return
	var sunk: Array = q.get("sunk", [])
	sunk.append(i)
	q["sunk"] = sunk
	var st := live(q)
	(st.ships as Array)[i] = null
	if sunk.size() < NEED:
		Game.say(tr("%s đã xong. Còn %d tàu.") % [str((q.get("names", ["", "", ""]) as Array)[i]), NEED - sunk.size()])
		_raise(q, st, 1, "")
		Game.save_game()
		return
	var seen := bool(q.get("seen", false))
	var bonus := 0 if seen else int(round(float(q.get("reward", 0)) * BONUS))
	var note := "" if seen else tr("  (không để báo động: +%s vàng)") % HUD.fmt(bonus)
	var is_main := bool(q.get("main", false))
	drop(q)
	if is_main:
		(quests.get("data") as Dictionary)["sab_main"] = 2
	quests.call("_complete", q, bonus, note)
	if is_main:
		Game.say(tr(str(MAIN.after)))


## Huỷ / xong nhiệm vụ: dọn xuồng; tàu còn sót thì thành tàu địch thường (nhổ neo, đủ trạm).
func drop(q: Dictionary) -> void:
	if bool(q.get("main", false)) and main_state() == 1:
		(quests.get("data") as Dictionary)["sab_main"] = 0
	_release(str(q["id"]))


func _release(qid: String) -> void:
	_sites.erase(qid)
	if not _live.has(qid):
		return
	var st: Dictionary = _live[qid]
	_live.erase(qid)
	_free_boats(st)
	for e_v: Variant in st.ships:
		if not _ship_ok(e_v):
			continue
		var e: Ship = e_v
		_to_stations(e)
		_weigh(e)
		(e.get_meta("ai") as Node).set("aggro", 0.0)
		for m: String in ["sab", "sab_i", "sab_covert", "sab_posts"]:
			if e.has_meta(m):
				e.remove_meta(m)


# ---------- Xuồng tuần tra ----------

## Xuồng hai người chèo, một lính ngồi mũi, cọc đèn ở mũi (thắp khi trời tối như đèn bão trên tàu).
func _make_boat(q: Dictionary, k: int, s: Dictionary) -> Dictionary:
	var sc := BOAT_SC
	var root := Node3D.new()
	root.name = "SabBoat%d" % k
	var hull := MeshInstance3D.new()
	hull.mesh = Whaleboat.mesh(true)
	hull.scale = sc
	root.add_child(hull)
	world.add_child(root)
	# Vật cản: người bơi không xuyên qua xuồng.
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.3 * sc.x, 1.1 * sc.y, 7.0 * sc.z)
	cs.shape = box
	cs.position.y = 0.3 * sc.y
	body.add_child(cs)
	root.add_child(body)
	var sit_y := Whaleboat.SEAT_Y * sc.y - 0.46
	var fac := str(q.get("fac", "pirate"))
	var poses: Array = []
	var feet: Array = []
	var oars: Array = []
	for n in 3:
		var h := Human.create(Crew.outfit(fac, int(q.get("seed", 0)) * 13 + k * 5 + n), n)
		root.add_child(h)
		var legs := RowPose.new()
		legs.weight = 1.0
		feet.append([legs, h])
		if n < 2:
			var z: float = Whaleboat.ROW_Z[n]
			h.position = Vector3(0, sit_y, z * sc.z + 0.3)
			h.skeleton.add_child(legs)
			poses.append(legs)
			var zr := z + Whaleboat.LOCK_DZ
			for sx: float in [-1.0, 1.0]:
				var o := MeshInstance3D.new()
				o.mesh = Whaleboat.oar_mesh()
				o.scale = Vector3.ONE * sc.x
				o.position = Vector3(sx * (Whaleboat.half(zr) - 0.02) * sc.x, (Whaleboat.sheer(zr) + 0.12) * sc.y, zr * sc.z)
				root.add_child(o)
				oars.append({"node": o, "side": sx, "rower": n})
		else:
			# Lính canh ngồi ván mũi, mặt nhìn về phía trước.
			h.position = Vector3(0, sit_y, -1.7 * sc.z - 0.3)
			h.rotation.y = PI
			legs.arms = false
			h.skeleton.add_child(legs)
		h.play(Human.A_SIT, 0.0)
		h.anim.seek(fmod(n * 0.37, 1.5))
	# Cọc đèn ở mũi.
	var lz := -(Whaleboat.HL - 0.75) * sc.z
	var base_y := Whaleboat.sheer(lz / sc.z) * sc.y
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.018
	pm.bottom_radius = 0.022
	pm.height = 1.0
	pm.radial_segments = 6
	pm.rings = 1
	pm.material = Human.flat(Color(0.20, 0.15, 0.10), 0.8)
	pole.mesh = pm
	pole.position = Vector3(0, base_y + 0.5, lz)
	root.add_child(pole)
	var glass := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.15, 0.22, 0.15)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.82, 0.5)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.62, 0.25)
	gmat.emission_energy_multiplier = 1.2
	gm.material = gmat
	glass.mesh = gm
	glass.position = Vector3(0, base_y + 1.1, lz)
	root.add_child(glass)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, base_y + 1.1, lz)
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = 0.0
	lamp.visible = false
	lamp.omni_range = 11.0
	lamp.omni_attenuation = 0.8
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 160.0
	lamp.distance_fade_length = 40.0
	lamp.set_meta("base", 1.6)
	lamp.add_to_group("ship_lamp")
	root.add_child(lamp)
	var track := _track(s)
	var b := {"node": root, "track": track, "u": float(track.len) * (0.12 + 0.5 * k), "t": _rng.randf() * 3.0, "meter": 0.0, "shoot_t": 2.0 + k, "shots": 0, "hits": 0,
		"oars": oars, "poses": poses, "feet": feet, "sole": Whaleboat.FLOOR_Y * sc.y - sit_y}
	_row(b, 0.0, false, world.call("focus_position"))
	return b


func _free_boats(st: Dictionary) -> void:
	for b: Dictionary in st.get("boats", []):
		if is_instance_valid(b.node):
			(b.node as Node).queue_free()
	st["boats"] = []


## Mỗi khung: xuồng trôi theo vòng chèo, mái chèo quạt theo nhịp, tay người chèo nắm đúng cán (như cảnh đổ bộ).
func _row(b: Dictionary, delta: float, hurry: bool, focus: Vector3) -> void:
	var node: Node3D = b.node
	if not is_instance_valid(node):
		return
	var sc := BOAT_SC
	var speed := BOAT_SPEED * (1.6 if hurry else 1.0)
	b.u = fposmod(float(b.u) + speed * delta, float((b.track as Dictionary).len))
	var pose: Array = _track_at(b.track, float(b.u))
	var at: Vector3 = pose[0]
	var dir: Vector3 = pose[1]
	at.y = maxf(Waves.height(at.x, at.z) + 0.10, float(world.call("terrain_height", at)) + 0.34 * sc.y)
	node.global_position = at
	node.rotation.y = atan2(-dir.x, -dir.z)
	var dist := at.distance_to(focus)
	node.visible = dist < 420.0
	if dist > 150.0:
		return
	b.t = float(b.t) + delta * (1.25 if hurry else 1.0)
	var phase := float(b.t) * 3.3
	var sweep := -0.46 * cos(phase)
	var dip := 0.11 + 0.15 * clampf(sin(phase) * 2.0, -0.2, 1.0)
	var grips := [[Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO]]
	for o: Dictionary in b.oars:
		var sx: float = o.side
		var u := Vector3(sx * cos(sweep) * cos(dip), -sin(dip), sin(sweep) * cos(dip))
		var oar: Node3D = o.node
		oar.basis = Basis.looking_at(u, Vector3.UP, true).scaled_local(Vector3.ONE * sc.x)
		# Người chèo quay mặt về lái: tay trái ở mạn +X.
		grips[int(o.rower)][0 if sx > 0.0 else 1] = node.global_transform * (oar.position - u * (Whaleboat.OAR_IN - 0.02) * sc.x)
	for pair: Array in b.feet:
		(pair[0] as RowPose).sole = (pair[1] as Node3D).global_transform * Vector3(0, float(b.sole), 0)
	for i in (b.poses as Array).size():
		var rp: RowPose = b.poses[i]
		rp.hand_l = grips[i][0]
		rp.hand_r = grips[i][1]
		rp.lean = 0.12 - sin(sweep) * 0.75
	if delta > 0.0 and dist < 90.0 and int(phase / TAU) != int((phase - delta * 3.3) / TAU):
		Sfx.play("splash", at, -14.0)


## Bỏ mặt nước trong lòng hai xuồng gần nhất (cùng cách với xuồng đổ bộ); nhường khi đang có cảnh chèo / đi săn.
func _mask(near: Array) -> void:
	var land: Variant = world.get("landing")
	if near.is_empty() or bool(world.call("hunting")) or (land != null and str((land as Node).get("state")) != ""):
		if near.is_empty():
			_unmask()
		return
	var masks: Array = [Vector4.ZERO, Vector4.ZERO]
	for i in mini(near.size(), 2):
		var n: Node3D = near[i]
		masks[i] = Vector4(n.global_position.x, n.global_position.z, n.rotation.y, 1.0)
	(world.get("ocean") as Ocean).set_boat_mask(masks[0], Vector2(BOAT_SC.x, BOAT_SC.z) * 0.9, masks[1])
	_masked = true


func _unmask() -> void:
	if not _masked:
		return
	_masked = false
	var oc: Variant = world.get("ocean")
	if oc != null and is_instance_valid(oc):
		(oc as Ocean).set_boat_mask(Vector4.ZERO)
