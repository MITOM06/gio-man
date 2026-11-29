class_name Fleet
extends RefCounted
## Hạm đội: tàu chiếm được gửi về, cử đi chuyến tính theo phút chơi. Lưu trong Game.fleet:
##   [{tier, mission: "" | "trade" | "raid" | "scout", left: giây còn lại}]

const MAX_SHIPS := 6
## minutes: thời gian chuyến; pay: hệ số vàng; risk: khả năng mất tàu (giảm theo cỡ tàu).
const MISSIONS := {
	"trade": {"name": "Chuyến buôn", "minutes": 5.0, "pay": 1.0, "risk": 0.0, "desc": "An toàn, lãi vừa phải"},
	"raid": {"name": "Đi cướp", "minutes": 10.0, "pay": 2.6, "risk": 0.28, "desc": "Lãi lớn kèm hàng, có thể mất tàu"},
	"scout": {"name": "Dò la tin tức", "minutes": 8.0, "pay": 0.3, "risk": 0.08, "desc": "Đem về 2 mảnh thuyền phó"},
}
const MISSION_ORDER := ["trade", "raid", "scout"]


static func ship_name(e: Dictionary) -> String:
	return str(Game.SHIPS[clampi(int(e.tier), 0, Game.SHIPS.size() - 1)]["name"])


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
	return 220 + int(float(Game.SHIPS[clampi(tier, 0, Game.SHIPS.size() - 1)]["price"]) * 0.035)


static func expected_gold(e: Dictionary, mission: String) -> int:
	return int(base_pay(int(e.tier)) * float(MISSIONS[mission].pay) * (1.0 + 0.1 * Home.level("ben")))


static func risk(e: Dictionary, mission: String) -> float:
	# Tàu càng lớn càng khó mất.
	return float(MISSIONS[mission].risk) * clampf(1.0 - int(e.tier) * 0.09, 0.3, 1.0)


static func sell_price(e: Dictionary) -> int:
	return 150 + int(float(Game.SHIPS[clampi(int(e.tier), 0, Game.SHIPS.size() - 1)]["price"]) * 0.12)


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
			news.append("%s đi %s không về: mất tàu." % [who, str(MISSIONS[m].name).to_lower()])
			continue
		var gold := int(expected_gold(e, m) * rng.randf_range(0.85, 1.2))
		Game.add_gold(gold)
		var extra := ""
		if m == "raid":
			var cargo := Economy.loot_cargo("merchant", int(e.tier), 1.0)
			if cargo != "":
				extra = ", " + cargo
		elif m == "scout":
			var id := Mates.next_general(rng)
			if id != "":
				Mates.add_shards(id, 2)
				extra = ", 2 mảnh %s" % str(Mates.info(id).name)
		e["mission"] = ""
		e["left"] = 0.0
		news.append("%s đã về: +%d vàng%s." % [who, gold, extra])
	return news
