class_name Ammo
extends RefCounted
## Kho đạn của tàu người chơi (AB1). Số lượng từng loại nằm trong Game.ammo (lưu theo hành trình): mua ở bảng cảng
## (tab Đạn pháo), bắn thì trừ đúng số nòng đã nổ, hết loại nào thì không bắn được loại đó.
## Tàu máy (địch, hạm đội, trùm), pháo đài và pháo cảng không dùng kho này (Ship.ammo_limited = false).

## price = vàng mỗi viên (unit = cách gọi một đơn vị); lot = số viên mỗi lần bấm mua; sức chứa = base + gun x số khẩu pháo mạn + tier x cỡ tàu.
## Đạn tròn: kho đầy đủ cho chừng 5 phút nã liên tục một mạn. Đạn xích / nặng: chừng 12 đến 17 loạt một mạn.
const INFO := {
	"round": {"name": "Đạn tròn", "unit": "viên", "price": 1, "lot": 20, "base": 100, "gun": 45, "tier": 0,
		"desc": "Đạn thường của pháo mạn, súng mũi và pháo đuôi. Rẻ, cảng nào cũng bán."},
	"chain": {"name": "Đạn xích", "unit": "viên", "price": 3, "lot": 10, "base": 16, "gun": 8, "tier": 0,
		"desc": "Làm tàu địch chậm 12 giây và rách buồm, sát thương còn 40%. Phím X để đổi loại đạn."},
	"heavy": {"name": "Đạn nặng", "unit": "viên", "price": 4, "lot": 10, "base": 16, "gun": 8, "tier": 0,
		"desc": "Sát thương gấp rưỡi nhưng bay ngắn. Phím X để đổi loại đạn."},
	"bomb": {"name": "Đạn pháo cối", "unit": "quả", "price": 12, "lot": 4, "base": 16, "gun": 0, "tier": 2,
		"desc": "Mỗi loạt pháo cối (phím T) tốn số quả bằng cấp pháo cối + 1."},
	"barrel": {"name": "Thùng thuốc nổ thả đuôi", "unit": "thùng", "price": 20, "lot": 1, "base": 6, "gun": 0, "tier": 1,
		"desc": "Thả sau đuôi tàu (phím B): tàu địch cán vào hoặc bị bắn trúng thì nổ."},
	# AF2: thùng thuốc nổ gài tàu để dành trong kho (giá bằng PowderKeg.PRICE). Lên tàu mình là tự lấy cho đủ số mang
	# theo người (scripts/sabotage.gd _top_up). Kho ban đầu không có: mua ở cảng.
	"keg": {"name": "Thùng thuốc nổ gài tàu", "unit": "thùng", "price": 240, "lot": 1, "base": 3, "gun": 0, "tier": 1,
		"desc": "Dự trữ trong kho tàu: lên tàu mình là tự lấy cho đủ 3 thùng mang theo người. Gài lên tàu địch bằng phím G, hoặc [F] trong kho thuốc súng."},
}
const ORDER := ["round", "chain", "heavy", "bomb", "barrel", "keg"]
const RELIEF := 40               # kho đạn tròn dưới chừng này mà không đủ vàng mua: cảng cho không cho đủ
const LOOT_ROUND := 8            # chiếm tàu: lấy chừng này viên đạn tròn cho mỗi khẩu pháo của nó


## Sức chứa một loại đạn của tàu đang dùng.
static func cap(kind: String) -> int:
	var i: Dictionary = INFO[kind]
	return int(i.base) + int(i.gun) * int(Game.current_spec()["guns"]) * 2 + int(i.tier) * Game.tier(Game.current)


## Kho đạn cấp sẵn cho hành trình chưa có trường đạn (chơi mới và save cũ): đầy đạn tròn và thùng thả đuôi,
## nửa kho các loại còn lại (loại chưa mở khoá thì để dành tới lúc nâng cấp).
static func starter() -> Dictionary:
	return {"round": cap("round"), "chain": cap("chain") / 2, "heavy": cap("heavy") / 2, "bomb": cap("bomb") / 2, "barrel": cap("barrel")}


static func stock() -> Dictionary:
	if Game.ammo.is_empty():
		Game.ammo = starter()
	return Game.ammo


static func count(kind: String) -> int:
	return int(stock().get(kind, 0))


## Trừ đạn đã bắn. Trả về số thực trừ được (kho còn ít hơn thì chỉ bắn được chừng đó).
static func spend(kind: String, n: int) -> int:
	var k := clampi(n, 0, count(kind))
	Game.ammo[kind] = count(kind) - k
	return k


## Thêm đạn (cắt theo sức chứa). Trả về số thực nhận.
static func add(kind: String, n: int) -> int:
	var got := clampi(n, 0, maxi(0, cap(kind) - count(kind)))
	if got > 0:
		Game.ammo[kind] = count(kind) + got
	return got


## Tàu đang dùng đã bắn được loại này chưa: đạn xích / nặng cần "Pháo mạn nặng" cấp 1, đạn cối cần có pháo cối.
static func unlocked(kind: String) -> bool:
	match kind:
		"chain", "heavy":
			return Economy.level("ship", "phao") >= 1
		"bomb":
			return Economy.level("ship", "coi") >= 1
	return true


static func lock_reason(kind: String) -> String:
	if unlocked(kind):
		return ""
	return Loc.t("Cần có pháo cối (Nâng cấp tàu)") if kind == "bomb" else Loc.t("Cần \"Pháo mạn nặng\" cấp 1 (Nâng cấp tàu)")


## Số viên mua được lúc này nếu muốn mua n viên (theo chỗ trống trong kho và số vàng đang có).
static func can_buy(kind: String, n: int) -> int:
	if not unlocked(kind):
		return 0
	return maxi(0, mini(mini(n, cap(kind) - count(kind)), Game.gold / int(INFO[kind].price)))


## Mua ở cảng. Trả về số viên mua được.
static func buy(kind: String, n: int) -> int:
	var k := can_buy(kind, n)
	if k > 0:
		Game.add_gold(-k * int(INFO[kind].price))
		Game.ammo[kind] = count(kind) + k
	return k


## Cập cảng mà kho đạn tròn gần cạn, vàng không đủ mua cho tới mức RELIEF: cảng cho không phần còn thiếu,
## để hết tiền hết đạn cũng không kẹt cứng. Trả về câu báo ("" nếu không cho gì).
static func relief() -> String:
	var lack := mini(RELIEF, cap("round")) - count("round")
	if lack <= 0 or Game.gold >= lack * int(INFO.round.price):
		return ""
	Game.ammo["round"] = count("round") + lack
	return Loc.t("Kho đạn gần cạn mà túi rỗng: thợ cảng cho không %d viên đạn tròn.") % lack


## Thu đạn trong kho tàu vừa chiếm, theo số pháo mỗi mạn của nó. Trả về chuỗi mô tả ("" nếu kho mình đã đầy).
static func loot(guns: int) -> String:
	var n := maxi(1, guns) * 2
	var parts: Array = []
	for one: Array in [["round", n * LOOT_ROUND], ["chain", n], ["heavy", n], ["bomb", 2], ["barrel", 1]]:
		var kind: String = one[0]
		if not unlocked(kind):
			continue
		var got := add(kind, int(one[1]))
		if got > 0:
			parts.append("%s × %d" % [Loc.t(str(INFO[kind].name)).to_lower(), got])
	return ", ".join(parts)


## Đọc trường đạn trong file lưu. Save cũ không có (hoặc rỗng) thì trả {} để stock() cấp kho ban đầu.
static func clean(v: Variant) -> Dictionary:
	var out := {}
	if v is Dictionary and not (v as Dictionary).is_empty():
		for kind: String in ORDER:
			out[kind] = maxi(0, int((v as Dictionary).get(kind, 0)))
	return out
