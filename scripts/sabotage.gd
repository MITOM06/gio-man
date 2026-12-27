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
# AF6: báo động thì xuồng rời vòng chèo, đuổi theo người / tàu mình.
const BOAT_HASTE := 2.8          # chèo gấp (đủ hai tay chèo)
const BOAT_FIRE_R := 55.0        # tầm súng của lính trên xuồng
const BOAT_KEEP := 13.0          # tới cách người bơi chừng này thì dừng mà bắn
const BOAT_KEEP_SHIP := 34.0     # giữ cách mạn tàu mình chừng này
const BOAT_LEASH := 290.0        # không đuổi ra xa vụng hơn chừng này
const BOAT_LOST_T := 14.0        # mất dấu người lặn chừng này giây thì thôi, chèo về vòng tuần
const SNUFF_T := 4.0             # lính cúi dập ngòi chừng này giây mới tắt (người chơi còn kịp chặn)
const SNUFF_SOON := 5.0          # báo động rồi chừng này giây thì có người chạy xuống kho thuốc súng tàu có người chơi
const SNUFF_LATE := 20.0         # ... tàu khác: lùng khắp tàu mới thấy thùng
const SNUFF_AGAIN := 7.0         # người đi dập bị hạ: chừng này giây sau mới có người khác
const SNUFF_FLEE := 12.0         # ngòi còn ít hơn chừng này thì không ai dám lại gần nữa
const NOTICE_T := 1.5            # lính dưới khoang nhìn thấy ngòi cháy chừng này giây thì hô báo động
const RAM_V := 2.5               # tàu cán vào xuồng nhanh hơn chừng này là vỡ xuồng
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
	var lit := int(st.get("burn", 0))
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
			if not bool(b.sunk) and (b.node as Node3D).global_position.distance_to(focus) < 160.0:
				near.append(b.node)
	_mask(near)


func _step(dt: float) -> void:
	var qs := _quests()
	_any = not qs.is_empty()
	_top_up()
	_crew_fire(dt)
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
	_snuff_step(q, st, dt)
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
		if _hands(b, true) == 0:
			continue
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
		if is_instance_valid(b.eye):
			(b.eye as BoatGuard).meter = float(b.meter)      # HUD: vòng nghi ngờ trên đầu lính ngồi mũi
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
	for b: Dictionary in st.boats:
		_boat_think(b, st, s, dt)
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
		if is_instance_valid(k) and not (k as PowderKeg).exploded and not (k as PowderKeg).out:
			last = maxf(last, (k as PowderKeg).time_left())
	return SLOW_FUSE if last < 0.0 else maxf(FUSE_MIN, last + FUSE_STEP)


## Theo dõi các thùng đang cháy ngòi trên tàu của nhiệm vụ: ghi q.lit (số thùng còn nằm trên tàu, để trả lại nếu thoát game giữa chừng).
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
			burning += 0 if (kk as PowderKeg).out else 1
			continue
		kegs.erase(one)
		# Thùng mất mà tàu chưa chìm (tàu bị dọn khi người chơi bỏ đi rất xa): trả lại thùng.
		if not is_instance_valid(kk) and not _is_sunk(q, int(one.i)):
			Game.charges = mini(PowderKeg.MAX, Game.charges + 1)
	st["burn"] = burning
	# Thùng bị dập ngòi vẫn nằm đó: thoát game thì cũng trả lại như thùng đang cháy.
	if kegs.size() != int(q.get("lit", 0)):
		q["lit"] = kegs.size()
		Game.save_game()


## AF6: ngòi đang cháy trên tàu còn lính. Chưa báo động: ai ở cùng buồng nhìn thấy tia lửa thì hô. Đã báo động: một
## người gần nhất chạy tới dập, cúi xuống SNUFF_T giây là tắt. Hạ người đó (hoặc kéo người đó vào trận) thì ngòi
## cháy tiếp, một lúc sau mới có người khác xuống.
func _snuff_step(q: Dictionary, st: Dictionary, dt: float) -> void:
	var ch: Node = world.get("character")
	for one: Dictionary in st.kegs:
		if not is_instance_valid(one.keg):
			continue
		var k: PowderKeg = one.keg
		if k.exploded or k.out or not _ship_ok(k.ship) or not k.ship.crew_spawned:
			continue
		var e: Ship = k.ship
		if int(st.level) < 2:
			if _fuse_seen(e, k):
				one["seen_t"] = float(one.get("seen_t", 0.0)) + dt
				if float(one.seen_t) >= NOTICE_T:
					_raise(q, st, 2, tr("Lính dưới khoang thấy ngòi đang cháy: báo động!"))
					return
			else:
				one["seen_t"] = 0.0
			continue
		var man: Variant = one.get("man")
		var dc: Dictionary = one.get("dc", {})
		if is_instance_valid(man) and (man as Fighter).alive and is_same((man as Fighter).dc, dc) and k.time_left() > SNUFF_FLEE:
			var f: Fighter = man
			var near := Vector2(f.position.x - k.position.x, f.position.z - k.position.z).length() < 1.5 and absf(f.position.y - k.position.y) < 0.6
			if f.state != "idle" or f.sleep_t > 0.0 or f.blind_t > 0.0 or f._stagger > 0.0 or not f.route.is_empty() or not near:
				one["work"] = 0.0
				# Vừa đánh nhau xong ở chỗ khác: chạy tiếp tới thùng.
				if f.state == "idle" and f.sleep_t <= 0.0 and f.route.is_empty() and not near:
					f.go_snuff(dc, one.stand)
				continue
			one["work"] = float(one.work) + dt
			if float(one.work) >= SNUFF_T:
				dc["done"] = true
				one.erase("man")
				one["wait"] = SNUFF_SOON
				k.snuff()
				Game.say(tr("Lính trên %s đã dập ngòi! Quay lại chỗ thùng thuốc nổ, [F] châm lại.") % str((q.get("names", ["", "", ""]) as Array)[int(one.i)]))
			continue
		if man != null:
			# Người đi dập đã chết, bị gọi đi việc khác, hoặc ngòi sắp hết nên bỏ chạy.
			dc["done"] = true
			one.erase("man")
			one["wait"] = SNUFF_AGAIN
		if not one.has("wait"):
			one["wait"] = SNUFF_SOON if ch != null and ch.get("ship") == e else SNUFF_LATE
		one["wait"] = float(one.wait) - dt
		if float(one.wait) > 0.0 or k.time_left() <= SNUFF_FLEE + SNUFF_T:
			continue
		one["wait"] = 1.0
		var pick := _snuffer(e, k)
		var stand := _snuff_spot(e, k)
		if pick == null or stand == Vector3.INF:
			continue
		var job := {"type": "fuse", "pos": k.position}
		one["man"] = pick
		one["dc"] = job
		one["stand"] = stand
		one["work"] = 0.0
		pick.go_snuff(job, stand)
		if not one.has("told"):
			one["told"] = true
			Game.say(tr("Một tên lính trên %s chạy xuống dập ngòi thuốc nổ: chặn hắn lại!") % str((q.get("names", ["", "", ""]) as Array)[int(one.i)]))


## Có lính tỉnh táo cùng buồng đang nhìn về phía thùng cháy ngòi không.
func _fuse_seen(e: Ship, k: PowderKeg) -> bool:
	var room := ShipLayout.room_at(e.prof, k.position)
	for c_v: Variant in e.crew:
		if not is_instance_valid(c_v) or not (c_v as Fighter).alive or (c_v as Fighter).ship != e:
			continue
		var f: Fighter = c_v
		var to := k.position - f.position
		if absf(to.y) > 1.0 or f.sleep_t > 0.0 or f.blind_t > 0.0 or f.state != "idle":
			continue
		to.y = 0.0
		if to.length() < 4.5 and f.facing_dir().dot(to.normalized()) > 0.35 and ShipLayout.room_at(e.prof, f.position) == room:
			return true
	return false


## Người gần thùng nhất còn rảnh tay (đổi tầng tính thêm quãng cầu thang).
func _snuffer(e: Ship, k: PowderKeg) -> Fighter:
	var best: Fighter = null
	var bd := 1e9
	var lv := ShipLayout.deck_of(e.prof, k.position)
	for c_v: Variant in e.crew:
		if not is_instance_valid(c_v) or c_v is Sniper or not (c_v as Fighter).alive or (c_v as Fighter).ship != e:
			continue
		var f: Fighter = c_v
		if f.state != "idle" or f.sleep_t > 0.0 or f.blind_t > 0.0 or f.dc != null or f.shooter or f.muster or not f.trav.is_empty():
			continue
		var d := Vector2(f.position.x - k.position.x, f.position.z - k.position.z).length() + 9.0 * absi(ShipLayout.deck_of(e.prof, f.position) - lv)
		if d < bd:
			bd = d
			best = f
	return best


## Chỗ quỳ cạnh thùng: cách một tầm tay, không lấn đồ đạc hay vách.
func _snuff_spot(e: Ship, k: PowderKeg) -> Vector3:
	var hold: Array = e.built.get("obstacles_hold", [])
	for r: float in [0.8, 1.0, 0.6]:
		for i in 12:
			var d := Vector2.from_angle(TAU * i / 12.0) * r
			var at := ShipLayout.walk(e.prof, e.obstacles, hold, k.position, d, true, false, true)
			var got := Vector2(at.x - k.position.x, at.z - k.position.z).length()
			if got > r - 0.1 and got < 1.3 and ShipLayout.is_clear(e.prof, hold if ShipLayout.deck_of(e.prof, at) > 0 else e.obstacles, at):
				return at
	return Vector3.INF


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
	var body := BoatHull.new()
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
	var oars: Array = []
	var men: Array = []
	for n in 3:
		var at := Vector3(0, sit_y, float(Whaleboat.ROW_Z[n]) * sc.z + 0.3) if n < 2 else Vector3(0, sit_y, -1.7 * sc.z - 0.3)
		var f := Fighter.spawn(world, root, at, "enemy", Crew.outfit(fac, int(q.get("seed", 0)) * 13 + k * 5 + n, str(q.get("nat", ""))), null, BoatGuard.new()) as BoatGuard
		f.sab = self
		f.qid = str(q["id"])
		f.seat = n
		f.hp = BoatGuard.HP
		f.max_hp = BoatGuard.HP
		f.loot = 0
		f.sit_at = at
		f.stand_at = Vector3(0, Whaleboat.BOW_Y * sc.y, -2.5 * sc.z)
		f.rotation.y = 0.0 if n < 2 else PI      # tay chèo quay mặt về lái, lính canh ngồi ván mũi nhìn về trước
		var legs := RowPose.new()
		legs.weight = 1.0
		legs.arms = n < 2
		f.pose = legs
		f.human.skeleton.add_child(legs)
		f.human.set_weapon("none")
		f.human.set_show_gun(n == 2)
		men.append(f)
		if n < 2:
			var zr: float = float(Whaleboat.ROW_Z[n]) + Whaleboat.LOCK_DZ
			for sx: float in [-1.0, 1.0]:
				var o := MeshInstance3D.new()
				o.mesh = Whaleboat.oar_mesh()
				o.scale = Vector3.ONE * sc.x
				o.position = Vector3(sx * (Whaleboat.half(zr) - 0.02) * sc.x, (Whaleboat.sheer(zr) + 0.12) * sc.y, zr * sc.z)
				root.add_child(o)
				oars.append({"node": o, "side": sx, "rower": n, "sweep": 0.0, "dip": 0.1})
		f.human.play(Human.A_SIT, 0.0)
		f.human.anim.seek(fmod(n * 0.37, 1.5))
	# Cọc đèn ở mũi, cắm lệch sang be trái: nòng súng của lính đứng mũi chĩa về trước không vướng cọc.
	var lz := -(Whaleboat.HL - 0.75) * sc.z
	var lx := -(Whaleboat.half(lz / sc.z) - 0.04) * sc.x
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
	pole.position = Vector3(lx, base_y + 0.5, lz)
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
	glass.position = Vector3(lx, base_y + 1.1, lz)
	root.add_child(glass)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(lx, base_y + 1.1, lz)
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
		"oars": oars, "men": men, "eye": men[2], "k": k, "body": body, "lamp": lamp, "stroke": 1.0, "v": 0.0, "yaw": 0.0, "turn": 0.0, "free": false,
		"way": Vector3.ZERO, "hold": 0.0, "face": Vector3.INF, "seen": Vector3.INF, "seen_t": 1e9, "sunk": false, "sink_t": 0.0}
	for f2: BoatGuard in men:
		f2.boat = b
	body.on_hit = func(at2: Vector3) -> void: _smash(b, at2)
	# Tàu va vào xuồng thì xuồng vỡ / dạt ra (_steer lo), không khựng lại như đụng đá.
	for sh_v: Variant in [world.get("player_ship")] + (world.get("enemies") as Array):
		if is_instance_valid(sh_v):
			(sh_v as Ship).add_collision_exception_with(body)
	_row(b, 0.0, false, world.call("focus_position"))
	return b


func _free_boats(st: Dictionary) -> void:
	for b: Dictionary in st.get("boats", []):
		for f_v: Variant in b.men:
			if is_instance_valid(f_v) and (f_v as BoatGuard).alive:
				(world.get("combatants") as Array).erase(f_v)
		if is_instance_valid(b.node):
			(b.node as Node).queue_free()
	st["boats"] = []


## Số người còn làm việc được trên xuồng (all = tính cả lính súng, không thì chỉ hai tay chèo).
func _hands(b: Dictionary, all := false) -> int:
	var n := 0
	for i in (3 if all else 2):
		var f: Variant = b.men[i]
		if is_instance_valid(f) and (f as BoatGuard).fit():
			n += 1
	return n


## Mỗi khung: xuồng theo vòng chèo (đang yên) hoặc đuổi tới chỗ _boat_think chọn (báo động); mái chèo quạt theo nhịp,
## tay người chèo nắm đúng cán (như cảnh đổ bộ). Tay chèo chết thì mái chèo của người đó buông trôi dọc mạn.
func _row(b: Dictionary, delta: float, hurry: bool, focus: Vector3) -> void:
	var node: Node3D = b.node
	if not is_instance_valid(node):
		return
	if bool(b.sunk):
		_sink_boat(b, delta)
		return
	var sc := BOAT_SC
	var at: Vector3
	if hurry:
		at = _steer(b, delta)
		if bool(b.sunk):
			return
	else:
		var power: float = [0.0, 0.55, 1.0][_hands(b)]
		b.v = BOAT_SPEED * power
		b.u = fposmod(float(b.u) + float(b.v) * delta, float((b.track as Dictionary).len))
		var pose: Array = _track_at(b.track, float(b.u))
		at = pose[0]
		var dir: Vector3 = pose[1]
		b.yaw = atan2(-dir.x, -dir.z)
		b.stroke = 1.0 if power > 0.0 else 0.0
	at.y = maxf(Waves.height(at.x, at.z) + 0.10, float(world.call("terrain_height", at)) + 0.34 * sc.y)
	node.global_position = at
	node.rotation.y = float(b.yaw)
	var dist := at.distance_to(focus)
	node.visible = dist < 420.0
	if dist > 150.0:
		return
	b.t = float(b.t) + delta * (1.25 if hurry else 1.0) * float(b.stroke)
	var phase := float(b.t) * 3.3
	var k: float = b.stroke
	var sweep := -0.46 * cos(phase) * k
	var dip := lerpf(0.04, 0.11 + 0.15 * clampf(sin(phase) * 2.0, -0.2, 1.0), k)
	var grips := [[Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO]]
	for o: Dictionary in b.oars:
		var sx: float = o.side
		var who: Variant = b.men[int(o.rower)]
		var gone: bool = not is_instance_valid(who) or not (who as BoatGuard).alive
		var idle: bool = not gone and not (who as BoatGuard).fit()
		if gone:
			o.sweep = move_toward(float(o.sweep), 1.25, delta * 1.4)      # buông tay: nước kéo mái chèo xuôi về lái
			o.dip = move_toward(float(o.dip), 0.13, delta * 0.3)
		else:
			o.sweep = 0.0 if idle else sweep
			o.dip = 0.04 if idle else dip
		var sw: float = o.sweep
		var dp: float = o.dip
		var u := Vector3(sx * cos(sw) * cos(dp), -sin(dp), sin(sw) * cos(dp))
		var oar: Node3D = o.node
		oar.basis = Basis.looking_at(u, Vector3.UP, true).scaled_local(Vector3.ONE * sc.x)
		# Người chèo quay mặt về lái: tay trái ở mạn +X.
		grips[int(o.rower)][0 if sx > 0.0 else 1] = node.global_transform * (oar.position - u * (Whaleboat.OAR_IN - 0.02) * sc.x)
	for i in 3:
		var f_v: Variant = b.men[i]
		if not is_instance_valid(f_v) or not (f_v as BoatGuard).alive:
			continue
		var f: BoatGuard = f_v
		f.pose.sole = node.global_transform * Vector3(f.position.x, Whaleboat.FLOOR_Y * sc.y, f.position.z)
		if i < 2:
			f.pose.hand_l = grips[i][0]
			f.pose.hand_r = grips[i][1]
			f.pose.lean = 0.12 - sin(sweep) * 0.75 if f.fit() else 0.6      # ngủ vì tiêu thuốc: gục xuống cán chèo
	if delta > 0.0 and dist < 90.0 and k > 0.5 and int(phase / TAU) != int((phase - delta * 3.3) / TAU):
		Sfx.play("splash", at, -14.0)


# ---------- Xuồng đuổi theo (AF6) ----------

## Mỗi 0,25 giây lúc báo động: chọn chỗ chèo tới, mục tiêu của lính súng, và nổ súng khi đã chĩa đúng.
func _boat_think(b: Dictionary, st: Dictionary, s: Dictionary, dt: float) -> void:
	if bool(b.sunk) or not is_instance_valid(b.node):
		return
	var ch: Node3D = world.get("character")
	var ps: Ship = world.get("player_ship")
	var pos: Vector3 = (b.node as Node3D).global_position
	var on: bool = ch != null and bool(ch.get("active")) and bool(ch.get("alive"))
	var lvl := str(ch.get("level")) if on else ""
	var wet: bool = lvl in ["swim", "hull"]
	var exposed: bool = wet and not bool(ch.get("underwater"))
	var gun: BoatGuard = b.eye if is_instance_valid(b.eye) else null
	var armed: bool = gun != null and gun.fit()
	b.seen_t = float(b.seen_t) + dt
	if exposed and pos.distance_to(ch.global_position) < 160.0:
		b.seen = ch.global_position
		b.seen_t = 0.0
	var goal := Vector3.INF
	var hold := 2.0
	var target: Node3D = null
	b.face = Vector3.INF
	var on_ship: Ship = ch.get("ship") if on else null
	if not armed:
		# Hết người bắn: tay chèo quay xuồng chạy ra xa người chơi.
		var away: Vector3 = pos - (world.call("focus_position") as Vector3)
		away.y = 0.0
		if away.length() < 140.0:
			goal = pos + away.normalized() * 40.0
	elif wet and float(b.seen_t) < BOAT_LOST_T:
		goal = b.seen
		hold = BOAT_KEEP if exposed else 4.0      # lặn mất: chèo tới đúng chỗ vừa thấy mà soi
		b.face = b.seen
		if exposed and pos.distance_to(ch.global_position) < BOAT_FIRE_R:
			target = ch
	elif is_instance_valid(on_ship) and (st.ships as Array).has(on_ship) and on_ship.anchored:
		# Người chơi đang trên một tàu trong vụng: mỗi xuồng chặn một bên mạn, chờ nhảy xuống nước là bắn.
		var side := 1.0 if int(b.k) == 0 else -1.0
		goal = on_ship.to_global(Vector3(side * (on_ship.half_beam + 15.0), 0, side * 6.0))
		hold = 3.0
		b.face = on_ship.global_position
	elif is_instance_valid(ps) and not ps.sinking and bool(world.call("player_ship_engaged")) and pos.distance_to(ps.global_position) < 260.0:
		var off := pos - ps.global_position
		off.y = 0.0
		goal = ps.global_position + off.normalized() * (ps.half_beam + BOAT_KEEP_SHIP)
		hold = 4.0
		b.face = ps.global_position
		if off.length() - ps.half_beam < BOAT_FIRE_R:
			target = _deck_target(ps, on_ship == ps and lvl == "deck")
	if goal == Vector3.INF or Vector2(goal.x - s.c.x, goal.z - s.c.z).length() > BOAT_LEASH:
		# Không thấy ai (hoặc đã ra quá xa vụng): chèo về vòng tuần.
		b.face = Vector3.INF
		hold = 0.0
		for i in 12:
			goal = _track_at(b.track, float(b.u) + 9.0)[0]
			if Vector2(goal.x - pos.x, goal.z - pos.z).length() > 9.0:
				break
			b.u = float(b.u) + 2.0
	# Chỗ tới mà là bãi cạn thì dừng ở mép nước sâu.
	for i in 8:
		if float(world.call("terrain_height", goal)) < -1.6:
			break
		goal = goal.lerp(pos, 0.2)
	b.way = _way_round(pos, goal)
	b.hold = hold if (b.way as Vector3).is_equal_approx(goal) else 0.0
	# Lính súng.
	b.shoot_t = float(b.shoot_t) - dt
	if gun == null or not gun.alive:
		return
	gun.meter = 0.0
	gun.aiming = target != null and armed
	gun.state = "combat" if gun.aiming else "idle"
	if not gun.aiming:
		return
	gun.aim_at = target.global_position + Vector3(0, 0.3 if target == ch and wet else 1.2, 0)
	if float(b.shoot_t) > 0.0 or not gun.ready_to_fire() or not _clear_shot(b, gun, target):
		return
	b.shoot_t = _rng.randf_range(4.0, 6.5)
	var d := pos.distance_to(target.global_position)
	var hit := _rng.randf() < clampf(0.55 - d * 0.008, 0.12, 0.5)
	gun.fire(gun.aim_at + (Vector3.ZERO if hit else Vector3(_rng.randf_range(-1.5, 1.5), 0.2, _rng.randf_range(-1.5, 1.5))))
	b.shots = int(b.shots) + 1
	if hit:
		b.hits = int(b.hits) + 1
		target.call("hurt", 16.0 if target == ch else 22.0, null, "pistol")


## Người lộ trên boong tàu mình: thuyền trưởng (nếu đang đứng trên boong) hoặc một thuỷ thủ.
func _deck_target(ps: Ship, captain: bool) -> Node3D:
	if captain and _rng.randf() < 0.35:
		return world.get("character")
	var list: Array = []
	for c_v: Variant in ps.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).alive and (c_v as Fighter).ship == ps and not (c_v is Sniper) \
				and ShipLayout.deck_of(ps.prof, (c_v as Fighter).position) == 0 and not ShipLayout.in_cabin(ps.prof, (c_v as Fighter).position):
			list.append(c_v)
	return null if list.is_empty() else list[_rng.randi() % list.size()]


## Giữa nòng súng và mục tiêu không có thân tàu / đá chắn (mạn của chính tàu mục tiêu đang đứng thì không tính).
func _clear_shot(b: Dictionary, gun: BoatGuard, target: Node3D) -> bool:
	var from := gun.global_position + Vector3(0, 1.4, 0)
	var q := PhysicsRayQueryParameters3D.create(from, gun.aim_at, 1 | 2)
	var skip: Array[RID] = [(b.body as BoatHull).get_rid()]
	var ts: Variant = target.get("ship")
	if is_instance_valid(ts):
		skip.append((ts as Ship).get_rid())
	q.exclude = skip
	var hit := gun.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(gun.aim_at) < 1.5


func _ships_near(pos: Vector3, r: float) -> Array:
	return world.call("nearby_ships", pos, r)


## Đoạn a -> b (cục bộ tàu, mặt phẳng xz) có cắt hộp nửa cạnh h không.
static func _cuts(a: Vector2, b: Vector2, h: Vector2) -> bool:
	return Rect2(-h, h * 2.0).has_point(a.lerp(b, 0.5)) or Rect2(-h, h * 2.0).has_point(b) \
		or Geometry2D.segment_intersects_segment(a, b, -h, h) != null \
		or Geometry2D.segment_intersects_segment(a, b, Vector2(-h.x, h.y), Vector2(h.x, -h.y)) != null


## Điểm kế trên đường tới goal: có tàu chắn ngang thì vòng qua góc của nó.
func _way_round(pos: Vector3, goal: Vector3) -> Vector3:
	var first: Ship = null
	var best_d := 1e9
	for sh: Ship in _ships_near((pos + goal) * 0.5, pos.distance_to(goal) * 0.5 + 12.0):
		var inv := sh.global_transform.affine_inverse()
		var a3 := inv * pos
		var b3 := inv * goal
		if _cuts(Vector2(a3.x, a3.z), Vector2(b3.x, b3.z), Vector2(sh.half_beam + 3.5, sh.half_len + 4.0)) and a3.length() < best_d:
			best_d = a3.length()
			first = sh
	if first == null:
		return goal
	var inv2 := first.global_transform.affine_inverse()
	var a := Vector2((inv2 * pos).x, (inv2 * pos).z)
	var g := Vector2((inv2 * goal).x, (inv2 * goal).z)
	var h := Vector2(first.half_beam + 3.5, first.half_len + 4.0)
	var pick := Vector2.INF
	var cost := 1e9
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := Vector2(sx * (h.x + 3.5), sz * (h.y + 3.5))
			if a.distance_to(c) < 2.5:
				continue       # đang ở đúng góc này rồi
			var v := a.distance_to(c) + c.distance_to(g) + (1000.0 if _cuts(a, c, h) else 0.0) + (300.0 if _cuts(c, g, h) else 0.0)
			if v < cost:
				cost = v
				pick = c
	return first.to_global(Vector3(pick.x, 0, pick.y)) * Vector3(1, 0, 1)


## Mỗi khung lúc báo động: chèo tới b.way, tới nơi thì xoay xuồng cho lính mũi có góc bắn. Trả về vị trí mới (mặt phẳng).
func _steer(b: Dictionary, delta: float) -> Vector3:
	var node: Node3D = b.node
	var pos := node.global_position
	if not bool(b.free):
		b.free = true
		b.way = _track_at(b.track, float(b.u) + 9.0)[0]
		b.hold = 0.0
		return pos
	var power: float = [0.0, 0.55, 1.0][_hands(b)]
	var yaw: float = b.yaw
	var to: Vector3 = (b.way as Vector3) - pos
	to.y = 0.0
	var d := to.length()
	var want_v := 0.0
	var want_yaw := yaw
	if d > float(b.hold) + (0.3 if float(b.v) > 0.4 else 2.0):
		want_yaw = atan2(-to.x, -to.z)
		var off := absf(angle_difference(yaw, want_yaw))
		want_v = BOAT_HASTE * power * clampf(1.15 - off / 1.2, 0.12, 1.0) * clampf((d - float(b.hold)) / 5.0, 0.25, 1.0)
	elif b.face != Vector3.INF:
		var tf: Vector3 = (b.face as Vector3) - pos
		want_yaw = atan2(-tf.x, -tf.z) + 0.6       # mục tiêu chếch mũi phải: cọc đèn ở be trái không vướng nòng
	var max_turn := 0.6 * power
	b.turn = lerpf(float(b.turn), clampf(angle_difference(yaw, want_yaw) * 1.3, -max_turn, max_turn), 1.0 - exp(-3.0 * delta))
	yaw += float(b.turn) * delta
	b.yaw = yaw
	b.v = move_toward(float(b.v), want_v, (1.3 if want_v > float(b.v) else 0.8) * delta)
	b.stroke = move_toward(float(b.stroke), 1.0 if power > 0.0 and (want_v > 0.3 or absf(float(b.turn)) > 0.1) else 0.0, delta * 1.5)
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var next := pos + fwd * float(b.v) * delta
	var bow := fwd * Whaleboat.HL * BOAT_SC.z
	if float(world.call("terrain_height", next + bow)) > maxf(-0.9, float(world.call("terrain_height", pos + bow))):
		b.v = 0.0
		next = pos
	# Không lấn vào thân tàu nào (tính cả mái chèo chìa ra); tàu đang chạy tông vào thì vỡ xuồng.
	for sh: Ship in _ships_near(next, 12.0):
		var l := sh.to_local(next)
		var rel := yaw - sh.global_rotation.y
		var ex := sh.half_beam + 0.3 + 2.4 * absf(cos(rel)) + 3.0 * absf(sin(rel)) - absf(l.x)
		var ez := sh.half_len + 0.3 + 2.4 * absf(sin(rel)) + 3.0 * absf(cos(rel)) - absf(l.z)
		if ex <= 0.0 or ez <= 0.0:
			continue
		var out := sh.global_basis.x * signf(l.x) if ex < ez else sh.global_basis.z * signf(l.z)
		if sh.velocity.dot(out) > RAM_V:
			_smash(b, next)
			return next
		next += out * minf(ex, ez)
		next.y = 0.0
	# Hai xuồng không chèo chồng lên nhau.
	for qid: String in _live:
		for o: Dictionary in _live[qid].boats:
			if o == b or bool(o.sunk) or not is_instance_valid(o.node):
				continue
			var gap: Vector3 = next - (o.node as Node3D).global_position
			gap.y = 0.0
			if gap.length() < 7.5 and gap.length() > 0.01:
				next += gap.normalized() * minf(7.5 - gap.length(), 1.5 * delta)
	return next


## Đạn pháo trúng / tàu cán: xuồng vỡ, người văng xuống biển, xác xuồng nghiêng rồi chìm.
func _smash(b: Dictionary, at: Vector3) -> void:
	if bool(b.sunk) or not is_instance_valid(b.node):
		return
	b.sunk = true
	(b.body as BoatHull).set_deferred("collision_layer", 0)
	for f_v: Variant in b.men:
		if is_instance_valid(f_v) and (f_v as BoatGuard).alive:
			(f_v as BoatGuard).hurt(9999.0, null, "blast")
	var lamp: OmniLight3D = b.lamp
	lamp.remove_from_group("ship_lamp")
	lamp.visible = false
	FX.hull_hit(world, at)
	FX.splash(world, (b.node as Node3D).global_position, 1.8)
	Sfx.play("hit", at, 2.0)


func _sink_boat(b: Dictionary, delta: float) -> void:
	b.sink_t = float(b.sink_t) + delta
	var node: Node3D = b.node
	var t: float = b.sink_t
	var p := node.global_position
	p.y = Waves.height(p.x, p.z) + 0.10 - t * t * 0.06 - t * 0.12
	node.global_position = p
	node.rotation.z = lerpf(0.0, 1.0, smoothstep(0.0, 4.0, t))
	node.visible = t < 12.0


## BoatGuard báo: có người trên xuồng vừa trúng đòn / thấy địch.
func boat_hit(qid: String) -> void:
	var q := _quest(qid)
	if not q.is_empty():
		_raise(q, live(q), 2, tr("Lính trên xuồng tuần tra trúng đòn, la vang cả vụng: báo động!"))


## Đang bơi sát be xuồng: [F] kéo người ngồi gần nhất xuống nước. {} nếu không với tới ai.
func swim_option(p: Vector3) -> Dictionary:
	for qid: String in _live:
		for b: Dictionary in _live[qid].boats:
			if bool(b.sunk) or not is_instance_valid(b.node):
				continue
			var l := (b.node as Node3D).to_local(p)
			if absf(l.x) > Whaleboat.BEAM * BOAT_SC.x + 1.3 or absf(l.z) > Whaleboat.HL * BOAT_SC.z + 0.6 or l.y < -3.2:
				continue
			var best: BoatGuard = null
			for f_v: Variant in b.men:
				if is_instance_valid(f_v) and (f_v as BoatGuard).alive and (best == null or absf((f_v as Node3D).position.z - l.z) < absf(best.position.z - l.z)):
					best = f_v
			if best != null and absf(best.position.z - l.z) < 1.6:
				return {"type": "boat_pull", "man": best, "side": 1.0 if l.x >= 0.0 else -1.0, "dist": 0.4, "radius": 2.0,
					"text": tr("[F] Kéo xuống nước")}
	return {}


func pull_down(opt: Dictionary) -> void:
	var f: Variant = opt.get("man")
	if not is_instance_valid(f) or not (f as BoatGuard).alive:
		return
	(f as BoatGuard).boat["fall_side"] = float(opt.side)
	(f as BoatGuard).hurt(9999.0, world.get("character"), "stealth")


## Thuỷ thủ tàu mình bắn trả xuồng đang tới gần (world._update_muskets chỉ lo tàu với tàu): tối đa 4 người rảnh tay.
var _gunners: Array = []

func _crew_fire(dt: float) -> void:
	var ps: Ship = world.get("player_ship")
	var foes: Array = []
	if is_instance_valid(ps) and not ps.sinking and not is_instance_valid(world.get("_musket_with")) and (world.get("_boarding") as Dictionary).is_empty():
		for qid: String in _live:
			if int(_live[qid].level) < 2:
				continue
			for b: Dictionary in _live[qid].boats:
				for f_v: Variant in b.men:
					if not bool(b.sunk) and is_instance_valid(f_v) and (f_v as BoatGuard).alive \
							and (f_v as Node3D).global_position.distance_to(ps.global_position) - ps.half_beam < BOAT_FIRE_R:
						foes.append(f_v)
	_gunners = _gunners.filter(func(c: Variant) -> bool: return is_instance_valid(c) and (c as Fighter).alive and (c as Fighter).shooter)
	if foes.is_empty():
		for c: Fighter in _gunners:
			c.leave_rail()
		_gunners.clear()
		return
	if _gunners.is_empty():
		var side := 1.0 if ((foes[0] as Node3D).global_position - ps.global_position).dot(ps.right()) > 0.0 else -1.0
		for c_v: Variant in ps.crew:
			if _gunners.size() >= 4:
				break
			if is_instance_valid(c_v) and (c_v as Fighter).alive and (c_v as Fighter).ship == ps and not (c_v as Fighter).shooter and (c_v as Fighter).dc == null \
					and not (c_v as Fighter).is_sick() and str((c_v as Fighter).station.get("kind", "")) in ["reserve", "sail"]:
				(c_v as Fighter).take_rail(world.call("_rail_spot", ps, side, _gunners.size() + 1), side * PI * 0.5)
				_gunners.append(c_v)
	for c: Fighter in _gunners:
		c.musket_t -= dt
		if c.musket_t > 0.0 or not c.route.is_empty():
			continue
		c.musket_t = _rng.randf_range(4.5, 7.5)
		var f: BoatGuard = foes[_rng.randi() % foes.size()]
		var d := c.global_position.distance_to(f.global_position)
		c.shoot_across(f, _rng.randf() < clampf(0.5 - d * 0.006, 0.08, 0.45))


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
