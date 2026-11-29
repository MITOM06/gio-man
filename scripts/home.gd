class_name Home
extends RefCounted
## Căn cứ trên Đảo Mỏ Neo: bốn công trình, mỗi cái ba cấp. Lưu trong Game.home:
##   {"quan": 0..3, "xuong": 0..3, "lo": 0..3, "ben": 0..3, "chest": vàng đang chờ thu}

const ISLAND := "can_cu"
const MAX_LEVEL := 3
const RATE := [0, 20, 45, 80]        # vàng mỗi phút của quán theo cấp
const CHEST_MINUTES := 30.0          # hòm quán chứa tối đa chừng này phút
const ORDER := ["quan", "xuong", "lo", "ben"]
const BUILDINGS := {
	"quan": {"name": "Quán rượu bến nhà", "desc": "Sinh vàng khi bạn đang chơi (20 / 45 / 80 mỗi phút, hòm chứa 30 phút). Ghé căn cứ để thu.", "cost": [3000, 7000, 15000]},
	"xuong": {"name": "Xưởng đóng tàu", "desc": "+5% máu thân tàu mỗi cấp. Ghé căn cứ thì tàu được vá đầy, không mất tiền.", "cost": [4000, 9000, 18000]},
	"lo": {"name": "Lò đúc súng", "desc": "+4% sát thương pháo mỗi cấp.", "cost": [5000, 11000, 22000]},
	"ben": {"name": "Bến hạm đội", "desc": "Mỗi cấp thêm 1 chỗ trong hạm đội và +10% vàng mỗi chuyến.", "cost": [3500, 8000, 16000]},
}


static func level(id: String) -> int:
	return clampi(int(Game.home.get(id, 0)), 0, MAX_LEVEL)


static func cost(id: String) -> int:
	var lv := level(id)
	return 0 if lv >= MAX_LEVEL else int(BUILDINGS[id]["cost"][lv])


static func build(id: String) -> bool:
	var c := cost(id)
	if c == 0 or Game.gold < c:
		return false
	Game.add_gold(-c)
	Game.home[id] = level(id) + 1
	return true


static func chest() -> int:
	return int(Game.home.get("chest", 0.0))


static func tick(dt: float) -> void:
	var lv := level("quan")
	if lv == 0:
		return
	var cap := float(RATE[lv]) * CHEST_MINUTES
	var have := float(Game.home.get("chest", 0.0))
	Game.home["chest"] = maxf(have, minf(cap, have + float(RATE[lv]) / 60.0 * dt))


static func collect() -> int:
	var n := chest()
	if n > 0:
		Game.home["chest"] = float(Game.home.get("chest", 0.0)) - n
		Game.add_gold(n)
	return n
