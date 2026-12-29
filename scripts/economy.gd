class_name Economy
extends RefCounted
## Tài nguyên, giá theo cảng, nâng cấp tàu và nhân vật. Dữ liệu lưu trong Game (res, upgrades, gear).

## Loại tài nguyên. trade = hàng buôn (bán lấy lời); còn lại là vật liệu nâng cấp.
const RES := {
	"go": {"name": "Gỗ", "base": 18, "trade": false},
	"sat": {"name": "Sắt", "base": 30, "trade": false},
	"vai": {"name": "Vải", "base": 24, "trade": false},
	"duong": {"name": "Đường", "base": 40, "trade": true},
	"rum": {"name": "Rượu rum", "base": 65, "trade": true},
	"da": {"name": "Da cá", "base": 55, "trade": false},
	"dau": {"name": "Dầu cá", "base": 70, "trade": true},
	"rang": {"name": "Răng cá mập", "base": 95, "trade": true},
	# Săn thú trên đảo (scripts/wildlife.gd): thịt ăn / nấu, da may đồ ở mục Trang bị.
	"thit": {"name": "Thịt thú", "base": 12, "trade": true},
	"da_thu": {"name": "Da thú", "base": 30, "trade": false},
	"da_ran": {"name": "Da rắn", "base": 48, "trade": false},
	"da_sau": {"name": "Da cá sấu", "base": 110, "trade": true},
}
const RES_ORDER := ["go", "sat", "vai", "duong", "rum", "da", "dau", "rang", "thit", "da_thu", "da_ran", "da_sau"]

## Nâng cấp tàu: mỗi cấp tăng hiệu ứng; chi phí nhân theo cấp kế tiếp.
const SHIP_UPGRADES := {
	"giap": {"name": "Giáp thân tàu", "desc": "+15% độ bền thân mỗi cấp", "max": 3, "cost": {"gold": 900, "go": 20, "sat": 12}},
	"phao": {"name": "Pháo mạn nặng", "desc": "+12% sát thương pháo mỗi cấp", "max": 3, "cost": {"gold": 1100, "sat": 25}},
	"nap": {"name": "Đội nạp đạn", "desc": "-10% thời gian nạp pháo mỗi cấp", "max": 3, "cost": {"gold": 900, "go": 10, "sat": 14}},
	"buom": {"name": "Buồm tốt", "desc": "+7% tốc độ mỗi cấp", "max": 3, "cost": {"gold": 700, "vai": 25}},
	"kho": {"name": "Kho chứa", "desc": "+40 chỗ chứa hàng mỗi cấp", "max": 3, "cost": {"gold": 600, "go": 30}},
	"duoi": {"name": "Súng bắn đuổi", "desc": "+30% sát thương súng ở mũi mỗi cấp (bắn khi nhìn về phía trước)", "max": 2, "cost": {"gold": 800, "sat": 15}},
	"coi": {"name": "Pháo cối", "desc": "Cấp 1 mở khoá pháo cối (phím T), mỗi cấp thêm 1 quả đạn", "max": 3, "cost": {"gold": 2500, "sat": 30, "go": 10}},
	"hup": {"name": "Mũi húc gia cố", "desc": "Húc tàu địch mạnh hơn, tàu mình ít hỏng hơn", "max": 2, "cost": {"gold": 1500, "sat": 25, "go": 20}},
}
const SHIP_UPG_ORDER := ["giap", "phao", "nap", "buom", "kho", "duoi", "coi", "hup"]

## Trang bị nhân vật (mua một lần, có cấp).
const GEAR := {
	"mau": {"name": "Áo da dày", "desc": "+25 máu mỗi cấp", "max": 3, "cost": {"gold": 700}},
	"sung": {"name": "Súng hai nòng", "desc": "Súng ngắn bắn hai phát trước khi nạp lại", "max": 1, "cost": {"gold": 2200, "sat": 10}},
	"lan": {"name": "Đồ lặn", "desc": "+50% thời gian nín thở mỗi cấp", "max": 2, "cost": {"gold": 900, "vai": 10}},
	"nhom": {"name": "Ống nhòm", "desc": "Hải đồ hiện tàu địch xa hơn gấp đôi", "max": 1, "cost": {"gold": 1500}},
	"ao_ca": {"name": "Áo da cá mập", "desc": "+20 máu mỗi cấp, may từ da cá săn được", "max": 2, "cost": {"gold": 500, "da": 12, "rang": 3}},
	"lao": {"name": "Lao móc sắc", "desc": "+35% sát thương lao móc mỗi cấp", "max": 2, "cost": {"gold": 400, "rang": 5, "sat": 8}},
	"ao_thu": {"name": "Áo da thú", "desc": "+15 máu mỗi cấp, may từ da thú săn trên đảo", "max": 2, "cost": {"gold": 250, "da_thu": 8}},
	"tui_dan": {"name": "Túi đạn da", "desc": "Nạp súng nhanh hơn 12% mỗi cấp", "max": 2, "cost": {"gold": 400, "da_thu": 6, "sat": 4}},
	"bao_kiem": {"name": "Bao kiếm da rắn", "desc": "+10% sát thương cận chiến mỗi cấp", "max": 2, "cost": {"gold": 350, "da_ran": 3, "da_thu": 2}},
}
const GEAR_ORDER := ["mau", "sung", "lan", "nhom", "ao_ca", "lao", "ao_thu", "tui_dan", "bao_kiem"]


## Hệ số thời gian nạp súng theo Túi đạn da và trang phục đang mặc.
static func reload_mult() -> float:
	return (1.0 - 0.12 * level("gear", "tui_dan")) * Wardrobe.mult("nap", false)


## Hệ số sát thương cận chiến theo Bao kiếm da rắn và trang phục đang mặc.
static func melee_mult() -> float:
	return (1.0 + 0.10 * level("gear", "bao_kiem")) * Wardrobe.mult("chem")


## Tên hàng đã dịch theo ngôn ngữ đang chơi.
static func res_name(id: String) -> String:
	return Loc.t(str(RES[id]["name"]))


static func level(kind: String, id: String) -> int:
	var d: Dictionary = Game.upgrades if kind == "ship" else Game.gear
	var lv := int(d.get(id, 0))
	# Ketch chở súng cối: khẩu cối cấp 1 đóng sẵn theo tàu.
	if kind == "ship" and id == "coi" and lv == 0:
		return int(Game.current_spec().get("mortar", 0))
	return lv


## Chi phí lên cấp kế tiếp: {gold, go, sat, ...}.
static func cost(kind: String, id: String) -> Dictionary:
	var tbl: Dictionary = SHIP_UPGRADES if kind == "ship" else GEAR
	var lv := level(kind, id) + 1
	var out := {}
	for k: String in (tbl[id]["cost"] as Dictionary):
		out[k] = int(tbl[id]["cost"][k]) * lv
	return out


static func cost_text(c: Dictionary) -> String:
	var parts: Array = []
	if c.has("gold"):
		parts.append(Loc.t("%s vàng") % HUD.fmt(int(c["gold"])))
	for r: String in RES_ORDER:
		if c.has(r):
			parts.append("%d %s" % [int(c[r]), res_name(r).to_lower()])
	return "  ·  ".join(parts)


static func can_pay(c: Dictionary) -> bool:
	if Game.gold < int(c.get("gold", 0)):
		return false
	for r: String in RES_ORDER:
		if int(Game.res.get(r, 0)) < int(c.get(r, 0)):
			return false
	return true


static func pay(c: Dictionary) -> void:
	Game.add_gold(-int(c.get("gold", 0)))
	for r: String in RES_ORDER:
		if c.has(r):
			Game.res[r] = int(Game.res.get(r, 0)) - int(c[r])


## Tàu đang đi không lắp được nâng cấp này thì trả lý do, "" nếu lắp được.
static func upgrade_block(kind: String, id: String) -> String:
	if kind == "ship" and id == "duoi" and float(Game.current_spec()["length"]) < ShipLayout.MID_L:
		return Loc.t("Tàu nhỏ quá, mũi không đặt được súng đuổi (cần tàu từ Sóng Bạc).")
	return ""


## Mua một cấp nâng cấp. Trả "" nếu được, hoặc lý do.
static func buy_upgrade(kind: String, id: String) -> String:
	var tbl: Dictionary = SHIP_UPGRADES if kind == "ship" else GEAR
	if level(kind, id) >= int(tbl[id]["max"]):
		return Loc.t("Đã đạt cấp cao nhất.")
	var why := upgrade_block(kind, id)
	if why != "":
		return why
	var c := cost(kind, id)
	if not can_pay(c):
		return Loc.t("Thiếu vàng hoặc vật liệu.")
	pay(c)
	var d: Dictionary = Game.upgrades if kind == "ship" else Game.gear
	d[id] = level(kind, id) + 1
	Game.save_game()
	return ""


# ---------- Chiến lợi phẩm tàu địch ----------

## Vàng chở trên tàu thường (loot_gold): đánh chìm vớt được cả chừng này (3 thùng), áp mạn chiếm được x CAPTURE_MULT.
## Tàu buôn chở nhiều vàng nhất, tàu tuần tra hơn hải tặc một chút. Cân bằng ở ROADMAP I2 (kịch bản econ).
const LOOT_BASE := 175.0          # AQ2: +17–20% vì tàu trâu hơn, một trận dài chừng 1,6 lần (150 / 0,03 trước đó)
const LOOT_PRICE := 0.036         # phần giá tàu cùng loại (I2: 0,055 -> 0,03, tàu lớn chở ít vàng hơn so với giá)
const LOOT_FACTION := {"pirate": 1.0, "navy": 1.2, "merchant": 1.05}   # I2: tàu buôn 1,7 -> 1,15 (vỏ mỏng, đánh nhanh, hàng nhiều)
const CAPTURE_MULT := 2.0        # áp mạn chiếm tàu: vàng = loot_gold x chừng này (I2: 2,5 -> 2,0)
const FLOTSAM_SHARE := 0.2       # tàu máy đánh chìm nhau: thùng trôi chứa chừng này loot_gold (I2: 0,4 -> 0,2)
const FLOTSAM_CARGO := 0.3       # ... và một thùng hàng loot_cargo x chừng này (I2: 0,6 -> 0,3)
const CRATE_CARGO := 0.35        # đánh chìm: mỗi thùng trong 3 thùng vớt được có loot_cargo x chừng này (I2: 0,5 -> 0,35)
const CAPTURE_CARGO := 1.0       # áp mạn chiếm: chuyển hàng loot_cargo x chừng này (I2: 1,6 -> 1,0)
const PLUNDER_CARGO := 0.8       # chọn "vét sạch": thêm loot_cargo x chừng này (I2: 1,0 -> 0,8)  no-tr
const CARGO_TIER := 0.25         # loot_cargo: lượng hàng mỗi lượt x (1 + cỡ tàu x chừng này) (I2: 0,4 -> 0,25)
const REPAIR_PER_HP := 1.5       # xưởng ở cảng vá tàu: vàng mỗi điểm máu thân
const BRIBE_PER_STAR := 350      # hối lộ lính gác cảng xoá truy nã: vàng mỗi sao


static func ship_loot(tier: int, faction: String) -> int:
	var base: Dictionary = Game.SHIPS[clampi(tier, 0, Game.SHIPS.size() - 1)]
	return int((LOOT_BASE + float(base["price"]) * LOOT_PRICE) * float(LOOT_FACTION.get(faction, 1.0)) * float(base.get("loot", 1.0)))


# ---------- Kho hàng ----------

static func capacity() -> int:
	return 40 + Game.tier(Game.current) * 20 + level("ship", "kho") * 40 + int(Game.current_spec().get("cargo", 0))


static func cargo() -> int:
	var n := 0
	for r: String in RES_ORDER:
		n += int(Game.res.get(r, 0))
	return n


## Thêm hàng vào kho (cắt bớt nếu đầy). Trả về số thực nhận.
static func add_res(id: String, amount: int) -> int:
	var room := maxi(0, capacity() - cargo())
	var got := mini(amount, room)
	if got > 0:
		Game.res[id] = int(Game.res.get(id, 0)) + got
	return got


## Chiến lợi phẩm ngẫu nhiên theo phe tàu và cỡ tàu. Trả về chuỗi mô tả ("" nếu kho đầy / không có gì).
static func loot_cargo(faction: String, tier: int, mult := 1.0) -> String:
	return store(roll_cargo(faction, tier, mult))


## Hàng tìm được trên một con tàu (chưa cho vào kho): loại hàng -> số lượng.
static func roll_cargo(faction: String, tier: int, mult := 1.0) -> Dictionary:
	var weights := {"go": 3.0, "sat": 2.0, "vai": 2.0, "duong": 2.0, "rum": 1.0}
	if faction == "merchant":
		weights = {"go": 1.0, "sat": 1.0, "vai": 2.0, "duong": 4.0, "rum": 3.0}
	elif faction == "navy":
		weights = {"go": 3.0, "sat": 4.0, "vai": 2.0, "duong": 0.5, "rum": 0.5}
	var total := 0.0
	for k: String in weights:
		total += float(weights[k])
	tier = Game.grade_of(tier)
	var got_by: Dictionary = {}       # gộp theo loại hàng, khỏi in "7 đường, 7 đường" (no-tr)
	var picks := 2 + tier / 2
	for i in picks:
		var r := randf() * total
		var id := "go"
		for k: String in weights:
			r -= float(weights[k])
			if r <= 0.0:
				id = k
				break
		var amt := int(round(randf_range(3.0, 8.0) * (1.0 + tier * CARGO_TIER) * mult))
		if amt > 0:
			got_by[id] = int(got_by.get(id, 0)) + amt
	return got_by


## Phần hàng còn chỗ chứa trong kho (theo thứ tự lấy).
static func fits(goods: Dictionary) -> Dictionary:
	var room := maxi(0, capacity() - cargo())
	var out := {}
	for k: String in goods:
		var n := mini(int(goods[k]), room)
		if n > 0:
			out[k] = n
			room -= n
	return out


static func goods_text(goods: Dictionary) -> String:
	var parts: Array = []
	for k: String in goods:
		parts.append("%d %s" % [int(goods[k]), res_name(k).to_lower()])
	return ", ".join(parts)


## Cho hàng vào kho; trả về danh sách thứ thật sự lấy được ("" = kho đầy).
static func store(goods: Dictionary) -> String:
	var got := {}
	for k: String in goods:
		var n := add_res(k, int(goods[k]))
		if n > 0:
			got[k] = n
	return goods_text(got)


# ---------- Giá theo cảng ----------

## Giá một đơn vị tại cảng (port_index 0..n), dao động theo ngày trong game. sell = giá cảng mua của mình.
static func price(id: String, port_index: int, sell: bool) -> int:
	var base := float(RES[id]["base"])
	var day := int(Game.day_count)
	var h := hash(str(port_index) + id + str(day))
	var swing := 0.7 + float(h % 1000) / 1000.0 * 0.7          # 0,7 .. 1,4 theo cảng, theo ngày
	var p := base * swing
	return maxi(1, int(round(p * (0.8 if sell else 1.15 * Wardrobe.mult("gia", false)))))


## Tỉ lệ áp lên thông số tàu người chơi theo nâng cấp.
static func apply_ship(spec: Dictionary) -> Dictionary:
	var s := spec.duplicate()
	s["hp"] = float(s["hp"]) * (1.0 + 0.15 * level("ship", "giap"))
	s["dmg"] = float(s["dmg"]) * (1.0 + 0.12 * level("ship", "phao"))
	s["reload"] = float(s["reload"]) * (1.0 - 0.10 * level("ship", "nap"))
	s["speed"] = float(s["speed"]) * (1.0 + 0.07 * level("ship", "buom"))
	# Công trình ở căn cứ.
	s["hp"] = float(s["hp"]) * (1.0 + 0.05 * Home.level("xuong"))
	s["dmg"] = float(s["dmg"]) * (1.0 + 0.04 * Home.level("lo"))
	return s
