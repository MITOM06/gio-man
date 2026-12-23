class_name Treasure
extends RefCounted
## Bản đồ kho báu: gom đủ mảnh thì hiện một bản đồ chỉ đảo hoang và vùng phải đào. Lưu trong:
##   Game.map_pieces (số mảnh), Game.map_spot ({} hoặc {isl, x, z}), Game.maps_dug (số kho đã đào)

const PIECES := 3
const CIRCLE := 42.0       # bán kính vùng khoanh trên hải đồ
const DIG_R := 3.0         # đứng trong chừng này thì đào được
const WARM_R := 14.0
## Vàng trong kho: GOLD_MIN..GOLD_MAX x (1 + TIER_GROW x cỡ tàu đang lái). ROADMAP I2: trước là 2.500–4.500
## tăng 25% mỗi kho đã đào (tới x2,5): đầu game một kho bằng 20 trận, đào càng nhiều càng giàu. Giờ theo cỡ tàu.
const GOLD_MIN := 600.0
const GOLD_MAX := 1000.0
const TIER_GROW := 0.8


## Vàng một kho khi đang lái tàu cỡ tier, roll 0..1 chọn trong khoảng.
static func dig_gold(tier: int, roll: float) -> float:
	return lerpf(GOLD_MIN, GOLD_MAX, roll) * (1.0 + TIER_GROW * tier)


## Thêm một mảnh; trả về câu thông báo.
static func add_piece() -> String:
	if not Game.map_spot.is_empty():
		return ""
	Game.map_pieces += 1
	return Loc.t("Nhặt được một mảnh bản đồ cũ (%d/%d).") % [Game.map_pieces, PIECES]


## Hướng (đã dịch) của một điểm so với tâm đảo.
static func direction(dx: float, dz: float) -> String:
	var names := ["đông", "đông nam", "nam", "tây nam", "tây", "tây bắc", "bắc", "đông bắc"]
	return Loc.t(names[posmod(int(round(atan2(dz, dx) / (PI / 4.0))), 8)])


## Chọn chỗ chôn trên một đảo hoang: đất khô, không quá dốc. Trả về {} nếu không tìm được.
static func pick(islands: Array, rng: RandomNumberGenerator) -> Dictionary:
	var wild: Array = islands.filter(func(i: Island) -> bool: return not i.has_port and not bool(i.def.get("main", false)) and not str(i.def.get("kind", "")) in ["reef", "volcano", "fort", "home"])
	for attempt in 60:
		var isl: Island = wild[rng.randi() % wild.size()]
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.2, 0.75) * isl.rim(a)
		var x := isl.position.x + cos(a) * d
		var z := isl.position.z + sin(a) * d
		var h := isl.height_at(x, z)
		if h < 3.0 or h > 22.0:
			continue
		if absf(isl.height_at(x + 3.0, z) - h) > 1.2 or absf(isl.height_at(x, z + 3.0) - h) > 1.2:
			continue
		if isl.is_built(x, z, 4.0):
			continue
		return {"isl": str(isl.def["id"]), "x": snappedf(x, 0.1), "z": snappedf(z, 0.1)}
	return {}


## Save cũ: dáng đảo / vị trí đã đổi, chỗ chôn có thể nằm dưới nước -> chọn lại trên đúng đảo đó.
static func repair(islands: Array) -> void:
	if Game.map_spot.is_empty():
		return
	for i: Island in islands:
		if str(i.def["id"]) != str(Game.map_spot.get("isl", "")):
			continue
		var x := float(Game.map_spot.get("x", 0.0))
		var z := float(Game.map_spot.get("z", 0.0))
		if i.height_at(x, z) >= 2.0 and not i.is_built(x, z, 2.0):
			return
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(i.def["id"]) + "_repair")
		for attempt in 200:
			var a := rng.randf() * TAU
			var d := rng.randf_range(0.2, 0.6) * i.rim(a)
			x = i.position.x + cos(a) * d
			z = i.position.z + sin(a) * d
			var h := i.height_at(x, z)
			if h >= 3.0 and h <= 22.0 and not i.is_built(x, z, 4.0):
				Game.map_spot = {"isl": str(i.def["id"]), "x": snappedf(x, 0.1), "z": snappedf(z, 0.1)}
				return


static func clue(islands: Array) -> String:
	for i: Island in islands:
		if str(i.def["id"]) == str(Game.map_spot.get("isl", "")):
			var dx := float(Game.map_spot.x) - i.position.x
			var dz := float(Game.map_spot.z) - i.position.z
			var far := Vector2(dx, dz).length() / i.extent(Vector2(dx, dz).normalized())
			return Loc.t("%s, phía %s, %s") % [Loc.t(str(i.def["name"])), direction(dx, dz), Loc.t("gần giữa đảo") if far < 0.38 else (Loc.t("lưng chừng") if far < 0.58 else Loc.t("ra gần bờ"))]
	return ""
