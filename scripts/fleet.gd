class_name Fleet
extends RefCounted
## Hạm đội: tàu chiếm được gửi về, cử đi chuyến tính theo phút chơi. Lưu trong Game.fleet:
##   [{tier, mission: "" | "trade" | "raid" | "scout", left: giây còn lại}]

const MAX_SHIPS := 6
## minutes: thời gian chuyến; pay: hệ số vàng; risk: khả năng mất tàu (giảm theo cỡ tàu).
## I2: hạm đội từng sinh vàng hơn cả tự đi đánh (đi cướp 6 tàu lớn ~ 300k / giờ). Giờ là phần thưởng thêm, chừng 15–35%
## thu nhập lúc chơi: trade 5 -> 15 phút, raid 10 -> 25 phút (x2,6 -> x2,0, hàng x1 -> x0,25), scout 8 -> 20 phút và 2 -> 1 mảnh.
const MISSIONS := {
	"trade": {"name": "Chuyến buôn", "minutes": 15.0, "pay": 1.0, "risk": 0.0, "desc": "An toàn, lãi vừa phải"},
	"raid": {"name": "Đi cướp", "minutes": 25.0, "pay": 2.0, "risk": 0.28, "desc": "Lãi lớn kèm hàng, có thể mất tàu"},
	"scout": {"name": "Dò la tin tức", "minutes": 20.0, "pay": 0.3, "risk": 0.08, "desc": "Đem về 1 mảnh thuyền phó"},
}
const SCOUT_SHARDS := 1
const RAID_CARGO := 0.25         # đi cướp về kèm loot_cargo x chừng này
const PAY_BASE := 100            # vàng một chuyến = PAY_BASE + giá tàu x PAY_PRICE (I2: 220 + 3,5% -> 100 + 1%)
const PAY_PRICE := 0.01
const SELL_BASE := 100           # bán tàu hạm đội = SELL_BASE + giá tàu x SELL_PRICE (I2: 150 + 12% -> 100 + 4%)
const SELL_PRICE := 0.04
const MISSION_ORDER := ["trade", "raid", "scout"]


static func ship_name(e: Dictionary) -> String:
	return Loc.t(str(Game.SHIPS[clampi(int(e.tier), 0, Game.SHIPS.size() - 1)]["name"]))


static func cap() -> int:
	return MAX_SHIPS + Home.level("ben")


static func has_room() -> bool:
	return Game.fleet.size() < cap()


static func add(tier: int) -> bool:
	if not has_room():
		return false
	Game.fleet.append({"tier": tier, "mission": "", "left": 0.0})
	return true


static func base_pay(tier: int) -> int:
	return PAY_BASE + int(float(Game.SHIPS[clampi(tier, 0, Game.SHIPS.size() - 1)]["price"]) * PAY_PRICE)


static func expected_gold(e: Dictionary, mission: String) -> int:
	return int(base_pay(int(e.tier)) * float(MISSIONS[mission].pay) * (1.0 + 0.1 * Home.level("ben")))


static func risk(e: Dictionary, mission: String) -> float:
	# Tàu càng lớn càng khó mất.
	return float(MISSIONS[mission].risk) * clampf(1.0 - Game.grade_of(int(e.tier)) * 0.09, 0.3, 1.0)


static func sell_price(e: Dictionary) -> int:
	return SELL_BASE + int(float(Game.SHIPS[clampi(int(e.tier), 0, Game.SHIPS.size() - 1)]["price"]) * SELL_PRICE)


static func send(i: int, mission: String) -> bool:
	if i < 0 or i >= Game.fleet.size() or not MISSIONS.has(mission) or str((Game.fleet[i] as Dictionary).mission) != "":
		return false
	(Game.fleet[i] as Dictionary)["mission"] = mission
	(Game.fleet[i] as Dictionary)["left"] = float(MISSIONS[mission].minutes) * 60.0
	return true


static func sell(i: int) -> void:
	if i >= 0 and i < Game.fleet.size() and str((Game.fleet[i] as Dictionary).mission) == "":
		Game.add_gold(sell_price(Game.fleet[i]))
		Game.fleet.remove_at(i)


## Trôi thời gian; trả về danh sách thông báo của các chuyến vừa xong.
static func tick(dt: float, rng: RandomNumberGenerator) -> Array:
	var news: Array = []
	for i in range(Game.fleet.size() - 1, -1, -1):
		var e: Dictionary = Game.fleet[i]
		var m := str(e.mission)
		if m == "":
			continue
		e["left"] = float(e.left) - dt
		if float(e.left) > 0.0:
			continue
		var who := ship_name(e)
		if rng.randf() < risk(e, m):
			Game.fleet.remove_at(i)
			news.append(Loc.t("%s đi %s không về: mất tàu.") % [who, Loc.t(str(MISSIONS[m].name)).to_lower()])
			continue
		var gold := int(expected_gold(e, m) * rng.randf_range(0.85, 1.2))
		Game.add_gold(gold)
		var extra := ""
		if m == "raid":
			var cargo := Economy.loot_cargo("merchant", int(e.tier), RAID_CARGO)
			if cargo != "":
				extra = ", " + cargo
		elif m == "scout":
			var id := Mates.next_general(rng)
			if id != "":
				Mates.add_shards(id, SCOUT_SHARDS)
				extra = Loc.t(", %d mảnh %s") % [SCOUT_SHARDS, Loc.t(str(Mates.info(id).name))]
		e["mission"] = ""
		e["left"] = 0.0
		news.append(Loc.t("%s đã về: +%d vàng%s.") % [who, gold, extra])
	return news
