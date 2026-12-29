class_name Spoils
extends RefCounted
## AQ2 (28/12): chiến lợi phẩm sau trận áp mạn tính theo cỡ hai con tàu.
##  - Vá thân: gỗ tháo được tỉ lệ với con tàu bại; tàu nhỏ hạ tàu lớn thì thừa gỗ vá đầy, tàu lớn hạ xuồng thì chẳng được mấy.
##  - Vét hàng: phần vàng thêm theo loại tàu bại và nó lớn / nhỏ hơn tàu mình bao nhiêu.
##  - Tha tàu cho về báo tin: chỉ với tàu hoàng gia; nước đó thôi truy nã bớt, tàu càng lớn lời càng nặng.
## Mọi con số tính một lần lúc mở bảng (offer), nút ghi đúng con số đó, bấm là nhận đúng bấy nhiêu.

const WOOD := 0.45                      # phần độ bền gốc của tàu bại tháo ra vá được sang tàu mình
const SHARE := {"merchant": 0.28, "navy": 0.30, "pirate": 0.25}      # phần vàng thêm khi tàu bại cùng cỡ
const SHARE_GRADE := 0.09               # mỗi cỡ chênh lệch
const SHARE_MIN := 0.12
const SHARE_MAX := 0.85
const EASE := 1.5                       # tha tàu hoàng gia: bớt chừng này sao, cộng EASE_GRADE mỗi cỡ
const EASE_GRADE := 0.3
const CLUE := {"tau": 0.4, "thuyen_truong": 0.6}      # tỉ lệ lục được tin trên tàu vừa chiếm


## Phần thưởng thêm khi vét tàu, so với vàng cướp được lúc chiếm.
static func share(fac: String, foe_grade: int, my_grade: int) -> float:
	return clampf(float(SHARE.get(fac, 0.25)) + SHARE_GRADE * (foe_grade - my_grade), SHARE_MIN, SHARE_MAX)


## Tàu hoàng gia của một nước (hải tặc, tàu buôn, thợ săn tiền thưởng thì không).
static func royal(info: Dictionary) -> bool:
	return str(info.get("faction", "")) == "navy" and Nations.NATIONS.has(str(info.get("nation", "")))


static func ease_of(tier: int) -> float:
	return EASE + EASE_GRADE * Game.grade_of(tier)


## Tính đủ các con số cho bảng chọn (chỗ gọi chỉ cần reward, faction, tier, nation). Gọi lại không đổi kết quả.
static func offer(info: Dictionary, mine: Ship) -> Dictionary:
	var tier := clampi(int(info.get("tier", 0)), 0, Game.SHIPS.size() - 1)
	if not info.has("goods"):
		info["share"] = share(str(info["faction"]), Game.grade_of(tier), Game.tier(Game.current))
		info["extra"] = int(int(info["reward"]) * float(info["share"]))
		info["goods"] = Economy.roll_cargo(str(info["faction"]), tier, Economy.PLUNDER_CARGO)
		info["wood"] = float(Game.SHIPS[tier]["hp"]) * WOOD
	info["heal"] = minf(float(info["wood"]), mine.max_hp - mine.hp) if is_instance_valid(mine) else 0.0
	info["fits"] = Economy.fits(info["goods"])
	if royal(info):
		var nat := str(info["nation"])
		info["before"] = Game.stars_of(Game.wanted_by(nat))
		info["after"] = Game.stars_of(maxf(0.0, Game.wanted_by(nat) - ease_of(tier)))
	return info


static func _stars(n: int) -> String:
	return "★".repeat(n) if n > 0 else Loc.t("hết sao")


## Chữ trên nút.
static func text(kind: String, info: Dictionary, mine: Ship) -> String:
	match kind:
		"repair":
			var heal := float(info["heal"])
			if heal < 0.5:
				return Loc.t("Thân tàu đang lành, không cần vá.")
			return Loc.t("Gỗ tháo từ tàu bại vá được %d độ bền: %d%% lên %d%%.") % [int(roundf(heal)), int(roundf(mine.hp / mine.max_hp * 100.0)), int(roundf((mine.hp + heal) / mine.max_hp * 100.0))]
		"loot":
			var goods := Economy.goods_text(info["fits"])
			if goods == "":
				return Loc.t("Thêm %s vàng. Kho tàu đã đầy, không chở thêm được hàng.") % HUD.fmt(int(info["extra"]))
			return Loc.t("Thêm %s vàng và %s.") % [HUD.fmt(int(info["extra"])), goods]
		"quiet":
			return Loc.t("Họ về báo là bạn tha mạng. Truy nã ở %s: %s còn %s.") % [Nations.name_of(str(info["nation"])), _stars(int(info["before"])), _stars(int(info["after"]))]
	return ""


## Cộng phần thưởng đã chọn. Trả về câu báo cho người chơi.
static func take(kind: String, info: Dictionary, mine: Ship) -> String:
	match kind:
		"loot":
			Game.add_gold(int(info["extra"]))
			var got := Economy.store(info["goods"])
			return Loc.t("Vét sạch tàu địch: thêm %s vàng%s.") % [HUD.fmt(int(info["extra"])), (", " + got) if got != "" else ""]
		"quiet":
			var nat := str(info["nation"])
			var left := Game.stars_of(Game.ease_wanted(ease_of(int(info["tier"])), nat))
			return Loc.t("Tha tàu hoàng gia %s về báo tin: truy nã ở %s giờ là %s.") % [Nations.name_of(nat), Nations.name_of(nat), _stars(left)]
	if is_instance_valid(mine):
		mine.hp = minf(mine.max_hp, mine.hp + float(info["heal"]))
	return Loc.t("Lấy gỗ tàu địch vá thân tàu mình.")


## Tàu được tha: người còn sống lên lại boong, dập lửa, căng buồm chạy; không bắn, không bị coi là địch.
static func release(w: Node, e: Ship) -> void:
	for h: Dictionary in e.hazards.duplicate():
		e.call("_remove_hazard", h)
	e.set_meta("spared", true)
	e.remove_meta("hunter")
	e.crew_count = maxi(e.crew_count, maxi(2, int(e.crew_max * 0.3)))
	e.hp = maxf(e.hp, e.max_hp * 0.25)
	e.morale = 60.0
	e.loot_gold = 0
	e.sail_level = 1
	var ai: Node = e.get_meta("ai", null)
	if ai != null:
		ai.set("aggro", 0.0)
		ai.set("target", null)
		ai.set("grudge", null)
		ai.set("lead", null)
	w.set("_grapple_cd", 30.0)
	Game.say(Loc.t("%s căng buồm rời đi, mang tin về nước.") % e.display_name)


## Lục phòng thuyền trưởng tàu vừa chiếm: đôi khi có tin về kho báu, tàu đắm, di tích (scripts/charts.gd).
static func clue(w: Node, e: Ship) -> void:
	var source := "thuyen_truong" if e.faction == "navy" or Game.grade_of(int(e.get_meta("tier", 0))) >= 5 else "tau"
	if randf() > float(CLUE[source]):
		return
	var said := Charts.learn(w, source)
	if said != "":
		Game.say(said)
		w.call("join_map")
