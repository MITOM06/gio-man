class_name Mates
extends RefCounted
## Thuyền phó ("tướng"): danh sách, sức mạnh, nâng cấp, mảnh, quán rượu. Tiến độ nằm trong Game:
##   Game.mates  = {id: {"lv": 1..10, "star": 1..5}}  (người đã chiêu mộ)
##   Game.shards = {id: số mảnh}                       Game.mate = id đang mang ("" = chưa có)
## Thiết kế: docs/superpowers/specs/2026-11-29-chien-dau-va-thuyen-pho-design.md

const RARITY := [
	{"name": "Thường", "color": Color(0.80, 0.78, 0.72), "base": 0.04, "price": 600, "lv_mult": 1},
	{"name": "Hiếm", "color": Color(0.45, 0.70, 1.0), "base": 0.06, "price": 2500, "lv_mult": 2},
	{"name": "Sử thi", "color": Color(0.80, 0.52, 1.0), "base": 0.08, "price": 9000, "lv_mult": 3},
	{"name": "Huyền thoại", "color": Color(1.0, 0.68, 0.22), "base": 0.10, "price": 0, "lv_mult": 5},
]
const MAX_LEVEL := 10
const MAX_STAR := 5
const UNLOCK_SHARDS := 10
const STAR_SHARDS := [10, 20, 40, 80]        # lên sao 2, 3, 4, 5
const STARTER := "tu_don"

const SKILLS := {
	"reload": "nạp pháo nhanh", "sails": "kéo buồm nhanh", "turn": "bẻ lái lanh", "speed": "tàu chạy nhanh",
	"damage": "pháo đánh đau", "armor": "thân tàu chịu đòn", "repair": "dập lửa, bịt lỗ nhanh",
	"morale": "giữ nhuệ khí", "board": "giáp lá cà mạnh", "loot": "vớt được nhiều vàng",
}

## r: độ hiếm; pitch: độ trầm bổng khi hô (giọng máy dùng chung).
const LIST := {
	"tu_don": {"name": "Tư Đờn", "r": 0, "skills": ["sails"], "pitch": 0.96, "bio": "Vừa đờn vừa giục anh em kéo dây cho đều nhịp."},
	"bay_rua": {"name": "Bảy Rựa", "r": 0, "skills": ["board"], "pitch": 0.86, "bio": "Thợ rừng bỏ núi xuống biển, xông lên trước."},
	"ut_luoi": {"name": "Út Lưới", "r": 0, "skills": ["repair"], "pitch": 1.08, "bio": "Dân chài vá lưới giỏi thì vá ván cũng giỏi."},
	"hai_ghe": {"name": "Hai Ghe", "r": 0, "skills": ["turn"], "pitch": 1.0, "bio": "Lớn lên trên ghe, lách lạch nào cũng qua."},
	"co_gay": {"name": "Cò Gầy", "r": 0, "skills": ["loot"], "pitch": 1.05, "bio": "Mắt tinh: thùng nào trôi cũng vớt được."},
	"chin_muoi": {"name": "Chín Muối", "r": 0, "skills": ["morale"], "pitch": 0.90, "bio": "Già dặn, một câu nói là anh em yên lòng."},
	"sau_phao": {"name": "Sáu Thần Công", "r": 1, "skills": ["damage"], "pitch": 0.84, "bio": "Đúc súng mười năm, biết đạn rơi chỗ nào."},
	"nam_buom": {"name": "Năm Buồm Đỏ", "r": 1, "skills": ["speed"], "pitch": 0.98, "bio": "Chưa ai đuổi kịp lá buồm đỏ của ông."},
	"mac_thiet": {"name": "Mạc Thiết", "r": 1, "skills": ["armor"], "pitch": 0.82, "bio": "Thợ rèn đóng đai sắt quanh mạn tàu."},
	"lam_hoa": {"name": "Lâm Hoả", "r": 1, "skills": ["reload"], "pitch": 1.10, "bio": "Nhồi thuốc nhanh hơn người khác đếm."},
	"ba_tam_ben": {"name": "Bà Tám Bến", "r": 1, "skills": ["loot"], "pitch": 1.14, "bio": "Bến nào cũng có người quen, giá nào cũng ép được."},
	"ho_loi": {"name": "Hồ Lôi", "r": 2, "skills": ["reload", "damage"], "pitch": 0.80, "bio": "Pháo thủ cũ của hải quân, đổi cờ vì một lời hứa."},
	"diep_phong": {"name": "Diệp Phong", "r": 2, "skills": ["speed", "turn"], "pitch": 1.12, "bio": "Đọc gió như đọc chữ."},
	"dinh_thach": {"name": "Đinh Thạch", "r": 2, "skills": ["armor", "repair"], "pitch": 0.84, "bio": "Ba lần đắm tàu, ba lần đóng lại."},
	"hai_nguyet": {"name": "Hải Nguyệt", "r": 3, "skills": ["speed", "reload"], "pitch": 1.06, "bio": "Nữ chúa một vùng đảo, chỉ theo người thắng được mình."},
	"lao_kinh": {"name": "Lão Kình", "r": 3, "skills": ["damage", "board"], "pitch": 0.76, "bio": "Người ta bảo lão từng một mình chiếm một chiến hạm."},
}


static func info(id: String) -> Dictionary:
	return LIST.get(id, {})


static func owned(id: String) -> bool:
	return Game.mates.has(id)


static func level(id: String) -> int:
	return int((Game.mates.get(id, {}) as Dictionary).get("lv", 1))


static func star(id: String) -> int:
	return int((Game.mates.get(id, {}) as Dictionary).get("star", 1))


static func shards(id: String) -> int:
	return int(Game.shards.get(id, 0))


## Sức của một kỹ năng (0.04 = 4%) ở cấp / sao cho trước.
static func power(id: String, lv: int, st: int) -> float:
	var base: float = RARITY[int(LIST[id].r)].base
	return base * (1.0 + 0.08 * (lv - 1) + 0.2 * (st - 1))


## Mức thuyền phó đang mang cộng vào một kỹ năng (0 nếu không có).
static func bonus(skill: String) -> float:
	var id := Game.mate
	if id == "" or not owned(id) or not (LIST[id].skills as Array).has(skill):
		return 0.0
	return power(id, level(id), star(id))


static func skill_text(id: String, lv: int, st: int) -> String:
	var parts: Array = []
	for k: String in LIST[id].skills:
		parts.append("%s +%d%%" % [Loc.t(str(SKILLS[k])), int(round(power(id, lv, st) * 100.0))])
	return "  ·  ".join(parts)


static func level_cost(id: String) -> int:
	return 300 * level(id) * int(RARITY[int(LIST[id].r)].lv_mult)


static func star_cost(id: String) -> int:
	var s := star(id)
	return 0 if s >= MAX_STAR else int(STAR_SHARDS[s - 1])


static func price(id: String) -> int:
	return int(RARITY[int(LIST[id].r)].price)


static func recruit(id: String) -> void:
	if not LIST.has(id) or owned(id):
		return
	Game.mates[id] = {"lv": 1, "star": 1}
	if Game.mate == "":
		Game.mate = id


static func level_up(id: String) -> bool:
	if not owned(id) or level(id) >= MAX_LEVEL or Game.gold < level_cost(id):
		return false
	Game.add_gold(-level_cost(id))
	(Game.mates[id] as Dictionary)["lv"] = level(id) + 1
	return true


static func star_up(id: String) -> bool:
	var need := star_cost(id)
	if not owned(id) or need == 0 or shards(id) < need:
		return false
	Game.shards[id] = shards(id) - need
	(Game.mates[id] as Dictionary)["star"] = star(id) + 1
	return true


## Ghép đủ mảnh thành người.
static func unlock_with_shards(id: String) -> bool:
	if owned(id) or shards(id) < UNLOCK_SHARDS:
		return false
	Game.shards[id] = shards(id) - UNLOCK_SHARDS
	recruit(id)
	return true


static func add_shards(id: String, n: int) -> void:
	Game.shards[id] = shards(id) + n


## Ba người đang chờ ở quán rượu hôm nay (chưa có, không có hạng Huyền thoại).
static func tavern_offers(day: int, port_index: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 131 + port_index * 17 + 5
	var weights := [60, 30, 10, 0]
	var out: Array = []
	for slot in 3:
		var pool: Array = []
		var total := 0
		for id: String in LIST:
			var w: int = weights[int(LIST[id].r)]
			if w > 0 and not owned(id) and not out.has(id):
				pool.append([id, w])
				total += w
		if pool.is_empty():
			break
		var pick := rng.randi() % total
		for e: Array in pool:
			pick -= int(e[1])
			if pick < 0:
				out.append(e[0])
				break
	return out


## Người mà "tàu tướng" kế tiếp sẽ mang (Hiếm trở lên, chưa đầy sao); "" nếu đã đủ cả.
static func next_general(rng: RandomNumberGenerator) -> String:
	var pool: Array = []
	for id: String in LIST:
		var r := int(LIST[id].r)
		if r >= 1 and not (owned(id) and star(id) >= MAX_STAR):
			for i in ([0, 5, 3, 1][r]):
				pool.append(id)
	return "" if pool.is_empty() else str(pool[rng.randi() % pool.size()])


## Cộng sức thuyền phó đang mang vào tàu (tính lại từ thông số gốc, gọi bao nhiêu lần cũng được).
static func apply_ship(s: Ship, base: Dictionary) -> void:
	s.spec["dmg"] = float(base["dmg"]) * (1.0 + bonus("damage"))
	s.spec["turn"] = float(base["turn"]) * (1.0 + bonus("turn"))
	s.spec["speed"] = float(base["speed"]) * (1.0 + bonus("speed"))
	s.reload_time = float(base["reload"]) * (1.0 - bonus("reload"))
	s.mate_sail = bonus("sails")
	s.mate_armor = bonus("armor")
	s.mate_repair = bonus("repair")


## Trang phục thuyền phó: màu áo theo độ hiếm, người bậc cao mặc áo khoác dài, viền kim tuyến.
static func outfit(id: String) -> Dictionary:
	var r := int(LIST[id].r)
	var ao: Color = [Color(0.34, 0.24, 0.14), Color(0.11, 0.19, 0.38), Color(0.24, 0.10, 0.29), Color(0.40, 0.06, 0.05)][r]
	var de := {"khan": Color(0.70, 0.50, 0.16) if r >= 2 else Color(0.48, 0.10, 0.09), "vien": Color(0.83, 0.62, 0.26) if r >= 2 else Color(0.74, 0.74, 0.72)}
	de["khoac" if r >= 2 else "ghi_le"] = ao
	return {"ma": "player_khoac" if r >= 2 else ("player" if r == 1 else "chieu_mo"), "de": de, "female": id in ["ba_tam_ben", "hai_nguyet"], "hair_style": "nu_bim" if id == "ba_tam_ben" else ("nu_buoc" if id == "hai_nguyet" else "")}
