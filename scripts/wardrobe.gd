class_name Wardrobe
extends RefCounted
## Tiệm trang phục (AK4): người chơi mua và thay đồ ở cảng (bảng cảng, mục Trang phục). Mỗi bộ thuộc một bậc và tăng
## ĐÚNG MỘT chỉ số, chỉ khi đang mặc. Bậc nhìn ra ở màu viền áo: trắng, lục, lam, tím, vàng (HumanOutfit.BAC).
## Đang mặc: Game.outfit; đã mua: Game.outfits_owned. Hình của bộ đồ: mã "player_<id>" trong HumanOutfit.BO.
## Thêm một bộ = một dòng ở LIST + một dòng ở HumanOutfit.BO, không cần dựng lưới.

const START := "goc"
const SEED := 7      # một seed cố định: cùng một bộ thì lần nào mặc, cảnh phim nào cũng ra đúng màu ấy

## Màu chữ và viền thẻ theo bậc (sáng hơn HumanOutfit.BAC vì nằm trên nền tối).
const TIERS := [
	{"name": "Cơ bản", "color": Color(0.90, 0.89, 0.85)},
	{"name": "Khá", "color": Color(0.49, 0.77, 0.47)},
	{"name": "Hiếm", "color": Color(0.45, 0.70, 1.0)},
	{"name": "Sử thi", "color": Color(0.80, 0.52, 1.0)},
	{"name": "Huyền thoại", "color": Color(1.0, 0.68, 0.22)},
]

## Chỉ số: câu hiện ở thẻ (%d = số của bộ đồ).
const STATS := {
	"mau": "+%d máu",
	"suc": "Chạy nhanh bền hơn %d%%",
	"nap": "Nạp súng nhanh hơn %d%%",
	"chem": "+%d%% sát thương cận chiến",
	"sung": "+%d%% sát thương súng",
	"lan": "Nín thở lâu hơn %d%%",
	"kin": "Khó bị nhìn thấy hơn %d%%",
	"gia": "Mua hàng ở chợ rẻ hơn %d%%",
}

const LIST := {
	"goc": {"name": "Đồ đi biển cũ", "tier": 0, "stat": "", "v": 0, "cost": {}},
	"boong": {"name": "Đồ thuỷ thủ", "tier": 0, "stat": "suc", "v": 15, "cost": {"gold": 350, "vai": 4}},
	"tho": {"name": "Đồ thợ đóng tàu", "tier": 0, "stat": "mau", "v": 12, "cost": {"gold": 400, "vai": 5}},
	"san": {"name": "Áo thợ săn", "tier": 1, "stat": "nap", "v": 10, "cost": {"gold": 1200, "da_thu": 4}},
	"lan": {"name": "Đồ mò ngọc trai", "tier": 1, "stat": "lan", "v": 40, "cost": {"gold": 1100, "da": 4}},
	"buon": {"name": "Áo lái buôn", "tier": 1, "stat": "gia", "v": 5, "cost": {"gold": 1500, "vai": 8}},
	"tuan": {"name": "Áo lính tuần biển", "tier": 2, "stat": "mau", "v": 35, "cost": {"gold": 3600, "vai": 14}},
	"dem": {"name": "Áo đạo chích", "tier": 2, "stat": "kin", "v": 30, "cost": {"gold": 3200, "da_thu": 6}},
	"kiem": {"name": "Áo kiếm khách", "tier": 2, "stat": "chem", "v": 15, "cost": {"gold": 3800, "da_ran": 3}},
	"khoac": {"name": "Áo khoác thuyền trưởng", "tier": 3, "stat": "sung", "v": 20, "cost": {"gold": 9500, "vai": 24}},
	"long_ky": {"name": "Áo long kỵ binh", "tier": 3, "stat": "suc", "v": 60, "cost": {"gold": 9000, "da_thu": 14}},
	"quy_toc": {"name": "Áo nhung quý tộc", "tier": 3, "stat": "gia", "v": 12, "cost": {"gold": 12000, "vai": 30}},
	"do_doc": {"name": "Lễ phục đô đốc", "tier": 4, "stat": "mau", "v": 75, "cost": {"gold": 27000, "vai": 45}},
	"chua_bien": {"name": "Áo chúa biển", "tier": 4, "stat": "chem", "v": 35, "cost": {"gold": 30000, "da_ran": 10}},
}
const ORDER := ["goc", "boong", "tho", "san", "lan", "buon", "tuan", "dem", "kiem", "khoac", "long_ky", "quy_toc", "do_doc", "chua_bien"]


static func owns(id: String) -> bool:
	return id == START or Game.outfits_owned.has(id)


static func tier(id: String) -> int:
	return int(LIST[id]["tier"])


static func cost(id: String) -> Dictionary:
	return LIST[id]["cost"]


static func stat_text(id: String) -> String:
	var s := str(LIST[id]["stat"])
	return Loc.t("Không tăng chỉ số nào") if s == "" else Loc.t(str(STATS[s])) % int(LIST[id]["v"])


## Số của bộ đang mặc cho chỉ số này, 0 nếu bộ đó không tăng nó.
static func value(stat: String) -> int:
	var d: Dictionary = LIST.get(Game.outfit, LIST[START])
	return int(d["v"]) if str(d["stat"]) == stat else 0


## Hệ số nhân: 1 + v% (up) hoặc 1 - v%.
static func mult(stat: String, up := true) -> float:
	return 1.0 + (0.01 if up else -0.01) * value(stat)


## Mua (nếu chưa có) rồi mặc. Trả "" nếu được, hoặc lý do.
static func wear(id: String) -> String:
	if not LIST.has(id):
		return Loc.t("Không có bộ này.")
	if not owns(id):
		if not Economy.can_pay(cost(id)):
			return Loc.t("Thiếu vàng hoặc vật liệu.")
		Economy.pay(cost(id))
		Game.outfits_owned.append(id)
	Game.outfit = id
	Game.save_game()
	return ""


## Lọc danh sách đã mua đọc từ file lưu.
static func clean(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for one: Variant in (v as Array):
			if LIST.has(str(one)) and str(one) != START and not out.has(str(one)):
				out.append(str(one))
	return out


## Người chơi mặc bộ này (mặc định: bộ đang mặc), đưa thẳng vào Human.create(). Luôn cùng một khuôn mặt.
static func look(id := "") -> Dictionary:
	if id == "":
		id = Game.outfit
	var me := Human.resolve_outfit("player", SEED)
	return me if id == START or not LIST.has(id) else Human.redress(me, "player_" + id, SEED, tier(id))
