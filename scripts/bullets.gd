class_name Bullets
extends RefCounted
## Đạn súng tay của người chơi (AT2.8). Mỗi khẩu có ba loại đạn riêng; bắn phát nào trừ phát đó, mua ở cảng (tab Vũ khí),
## nhặt thêm khi chiếm tàu. Số lượng ở Game.bullets, loại đang nạp ở Game.bullet_sel. Lính và thuỷ thủ không dùng kho này.

## Hệ số nhân với số gốc của khẩu súng (Weapons.GUNS): dmg, range; pellets và spread thì thay hẳn.
const INFO := {
	"chi_ngan": {"name": "Đạn chì", "gun": "sung_ngan", "price": 2, "lot": 10, "cap": 60, "dmg": 1.0, "range": 1.0, "pellets": 1, "spread": 0.0,
		"desc": "Viên chì tròn, rẻ, dùng việc gì cũng được."},
	"doi_ngan": {"name": "Đạn đôi", "gun": "sung_ngan", "price": 4, "lot": 10, "cap": 40, "dmg": 0.68, "range": 0.55, "pellets": 2, "spread": 0.018,
		"desc": "Hai viên nhỏ một phát: gần thì đau hơn, xa thì toè."},
	"thep_ngan": {"name": "Đạn thép", "gun": "sung_ngan", "price": 9, "lot": 6, "cap": 30, "dmg": 1.45, "range": 1.25, "pellets": 1, "spread": 0.0,
		"desc": "Lõi thép, đau và bay xa. Đắt."},
	"chum": {"name": "Đạn chùm", "gun": "sung_loe", "price": 4, "lot": 8, "cap": 40, "dmg": 1.0, "range": 1.0, "pellets": 8, "spread": 0.09,
		"desc": "Tám viên bi chì toả đều."},
	"mieng": {"name": "Mảnh sắt vụn", "gun": "sung_loe", "price": 2, "lot": 8, "cap": 40, "dmg": 0.62, "range": 0.7, "pellets": 14, "spread": 0.16,
		"desc": "Đinh, mảnh sắt nhồi đầy nòng: quét rộng cả đám ở sát bên."},
	"dac": {"name": "Đạn đặc", "gun": "sung_loe", "price": 10, "lot": 5, "cap": 24, "dmg": 5.2, "range": 2.6, "pellets": 1, "spread": 0.012,
		"desc": "Một viên to bằng quả trứng: biến súng loe thành súng bắn tầm trung."},
	"chi_truong": {"name": "Đạn chì dài", "gun": "sung_truong", "price": 3, "lot": 10, "cap": 50, "dmg": 1.0, "range": 1.0, "pellets": 1, "spread": 0.0,
		"desc": "Đạn chuẩn của súng trường."},
	"bi_truong": {"name": "Đạn kèm bi", "gun": "sung_truong", "price": 6, "lot": 8, "cap": 32, "dmg": 0.42, "range": 0.4, "pellets": 4, "spread": 0.03,
		"desc": "Một viên lớn kèm ba viên bi: dễ trúng ở gần, ra xa thì yếu."},
	"thep_truong": {"name": "Đạn thép dài", "gun": "sung_truong", "price": 12, "lot": 5, "cap": 24, "dmg": 1.45, "range": 1.3, "pellets": 1, "spread": 0.0,
		"desc": "Lõi thép cho phát bắn tỉa từ rất xa."},
}
const ORDER := ["chi_ngan", "doi_ngan", "thep_ngan", "chum", "mieng", "dac", "chi_truong", "bi_truong", "thep_truong"]
const START_KINDS := ["chi_ngan", "chum", "chi_truong"]
const START := 30                # khẩu nào cũng có sẵn chừng này viên loại thường


## Súng cùng cỡ nòng dùng chung đạn (Weapons.BASE).
static func kinds(gun: String) -> Array:
	var b := Weapons.base(gun)
	return ORDER.filter(func(k: String) -> bool: return str(INFO[k].gun) == b)


## Đang có khẩu nào bắn được loại đạn này không.
static func usable(kind: String) -> bool:
	return Weapons.GUN_ORDER.any(func(g: String) -> bool: return Game.arms_owned.has(g) and Weapons.base(g) == str(INFO[kind].gun))


static func stock() -> Dictionary:
	if Game.bullets.is_empty():
		Game.bullets = {"chi_ngan": START, "chum": START, "chi_truong": START}
	return Game.bullets


static func count(kind: String) -> int:
	return int(stock().get(kind, 0))


## Loại đang nạp cho khẩu súng.
static func pick(gun: String) -> String:
	var k := str(Game.bullet_sel.get(Weapons.base(gun), ""))
	return k if INFO.has(k) and str(INFO[k].gun) == Weapons.base(gun) else str(kinds(gun)[0])


static func left(gun: String) -> int:
	return count(pick(gun))


## Số đo thật của khẩu súng với loại đạn đang nạp.
static func stats(gun: String, base: Dictionary) -> Dictionary:
	var i: Dictionary = INFO[pick(gun)]
	return {"dmg": float(base.dmg) * float(i.dmg), "range": float(base.range) * float(i.range), "pellets": int(i.pellets), "spread": float(i.spread)}


## Trừ một viên. false = hết sạch loại này.
static func spend(gun: String) -> bool:
	var k := pick(gun)
	if count(k) <= 0:
		return false
	Game.bullets[k] = count(k) - 1
	return true


## Chuyển sang loại kế tiếp còn đạn. "" = không còn loại nào khác.
static func next(gun: String) -> String:
	var all := kinds(gun)
	var at := all.find(pick(gun))
	for i in range(1, all.size()):
		var k: String = all[(at + i) % all.size()]
		if count(k) > 0:
			Game.bullet_sel[Weapons.base(gun)] = k
			return k
	return ""


static func can_buy(kind: String, n: int) -> int:
	return maxi(0, mini(mini(n, int(INFO[kind].cap) - count(kind)), Game.gold / int(INFO[kind].price)))


static func buy(kind: String, n: int) -> int:
	var k := can_buy(kind, n)
	if k > 0:
		Game.add_gold(-k * int(INFO[kind].price))
		Game.bullets[kind] = count(kind) + k
	return k


## Lục được trên tàu vừa chiếm: đạn thường cho các khẩu mình có. Trả câu mô tả ("" nếu túi đã đầy).
static func loot(men: int) -> String:
	var parts: Array = []
	for k: String in START_KINDS:
		if not usable(k):
			continue
		var got := clampi(4 + men / 2, 0, maxi(0, int(INFO[k].cap) - count(k)))
		if got > 0:
			Game.bullets[k] = count(k) + got
			parts.append("%s × %d" % [Loc.t(str(INFO[k].name)).to_lower(), got])
	return ", ".join(parts)


static func clean(v: Variant) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for k: String in ORDER:
			if (v as Dictionary).has(k):
				out[k] = clampi(int(v[k]), 0, int(INFO[k].cap))
	return out
