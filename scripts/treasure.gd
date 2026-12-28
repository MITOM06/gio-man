class_name Treasure
extends RefCounted
## Kho báu chôn: luật chỗ chôn, mảnh bản đồ, vàng trong kho. Danh sách kho và trạng thái từng kho ở scripts/charts.gd,
## dấu ngoài đời (đất mới xới, cọc) ở scripts/chart_keeper.gd. Game.maps_dug = số kho đã đào.

const PIECES := 3          # đủ chừng này mảnh (Game.map_pieces) thì ghép ra chỗ một kho
const CIRCLE := 42.0       # bán kính vùng khoanh trên hải đồ
const DIG_R := 3.0         # đứng trong chừng này thì đào được
const WARM_R := 14.0
## Vàng trong kho: GOLD_MIN..GOLD_MAX x (1 + TIER_GROW x cỡ tàu đang lái). ROADMAP I2: trước là 2.500–4.500
## tăng 25% mỗi kho đã đào (tới x2,5): đầu game một kho bằng 20 trận, đào càng nhiều càng giàu. Giờ theo cỡ tàu.
const GOLD_MIN := 600.0
const GOLD_MAX := 1000.0
const TIER_GROW := 0.8
const RANK_GOLD := [0.8, 1.2, 1.8]      # kho hạng 1, 2, 3 (càng xa cảng nhà càng lớn)


## Vàng một kho khi đang lái tàu cỡ tier, roll 0..1 chọn trong khoảng.
static func dig_gold(tier: int, roll: float) -> float:
	return lerpf(GOLD_MIN, GOLD_MAX, roll) * (1.0 + TIER_GROW * tier)


## Thêm một mảnh bản đồ; đủ bộ thì chỉ ra một kho (hết kho có sẵn thì chôn thêm kho mới). Trả câu thông báo.
static func add_piece(world: Node) -> String:
	Game.map_pieces += 1
	if Game.map_pieces < PIECES:
		return Loc.t("Nhặt được một mảnh bản đồ cũ (%d/%d).") % [Game.map_pieces, PIECES]
	var id := Charts.hear_hoard(world, "manh")
	if id == "":
		return ""
	Game.map_pieces = 0
	return Loc.t("Ghép xong bản đồ! Kho chôn ở %s. Đã khoanh trên hải đồ.") % Charts.where(id)


## Hướng (đã dịch) của một điểm so với tâm đảo.
static func direction(dx: float, dz: float) -> String:
	var names := ["đông", "đông nam", "nam", "tây nam", "tây", "tây bắc", "bắc", "đông bắc"]
	return Loc.t(names[posmod(int(round(atan2(dz, dx) / (PI / 4.0))), 8)])


## Đảo hoang chôn được kho (trên băng thì không có đất mà đào).
static func wild(islands: Array) -> Array:
	return islands.filter(func(i: Island) -> bool: return not i.has_port and i.biome != "ice" and not bool(i.def.get("main", false)) and not str(i.def.get("kind", "")) in ["reef", "volcano", "fort", "home"])


## Chôn ở (x, z) trên đảo isl được không: đất khô, không quá dốc, không vướng công trình hay cây đá.
static func fits(isl: Island, x: float, z: float) -> bool:
	var h := isl.height_at(x, z)
	if h < 3.0 or h > 22.0:
		return false
	if absf(isl.height_at(x + 3.0, z) - h) > 1.2 or absf(isl.height_at(x, z + 3.0) - h) > 1.2:
		return false
	return not isl.is_built(x, z, 4.0) and isl.clear_at(Vector2(x - isl.position.x, z - isl.position.z), 1.8)


static func _roll(isl: Island, rng: RandomNumberGenerator, tries: int) -> Dictionary:
	for attempt in tries:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.2, 0.75) * isl.rim(a)
		var x := isl.position.x + cos(a) * d
		var z := isl.position.z + sin(a) * d
		if fits(isl, x, z):
			return {"isl": str(isl.def["id"]), "x": snappedf(x, 0.1), "z": snappedf(z, 0.1)}
	return {}


## Kho có sẵn của một đảo: lần nào vào game cũng ra đúng chỗ đó. {} nếu đảo không có chỗ chôn.
static func site(isl: Island) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("kho_" + str(isl.def["id"]))
	return _roll(isl, rng, 120)


## Chỗ chôn ngẫu nhiên trên một đảo hoang bất kỳ. {} nếu không tìm được.
static func pick(islands: Array, rng: RandomNumberGenerator) -> Dictionary:
	var list := wild(islands)
	for attempt in 8:
		var got := _roll(list[rng.randi() % list.size()], rng, 12)
		if not got.is_empty():
			return got
	return {}


## Save cũ: dáng đảo / vị trí đã đổi, chỗ chôn có thể nằm dưới nước hay trong nhà -> chọn lại trên đúng đảo đó.
static func repair(spot: Dictionary, islands: Array) -> Dictionary:
	for i: Island in islands:
		if str(i.def["id"]) != str(spot.get("isl", "")):
			continue
		var x := float(spot.get("x", 0.0))
		var z := float(spot.get("z", 0.0))
		if i.height_at(x, z) >= 2.0 and not i.is_built(x, z, 2.0):
			return spot
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(i.def["id"]) + "_repair")
		return _roll(i, rng, 200)
	return {}
