class_name EconModel
extends RefCounted
## ROADMAP I2: mô hình kinh tế. Ước lượng vàng mỗi giờ chơi của từng nguồn ở ba chặng (đầu / giữa / cuối),
## và thời gian gom đủ tiền lên Long Vương nâng cấp đủ. Đọc đúng hằng số / hàm của game (Economy, Fleet, Home,
## Treasure, Legends, Bottles, Mates, Hunt, quests.make_contract, Economy.price, đảo / điểm lặn đang dựng);
## phần tự giả định chỉ là thời gian chơi (hằng số dưới đây) và thời gian một trận (FIGHT, robot đo).
## Chạy: GM_NOSAVE=1 GM_SCENE=econ tools/run.sh 120 <log> --headless --path .
##
## Mục tiêu nhịp (I2): ~8–12 giờ chơi thật thì lên Long Vương nâng cấp đủ; thu nhập thụ động (hạm đội + quán)
## <= ~30% thu nhập khi chơi; không nguồn chủ động nào gấp > 2 lần trung vị các nguồn khác cùng chặng;
## đồ sưu tầm (chai thư, rương, trùm) là phần thưởng một lần, không cày được.

## Chặng chơi. tier = tàu đang lái; upg = cấp các nâng cấp tàu chính; home = cấp quán + bến hạm đội;
## fleet = số tàu hạm đội; cash = vốn buôn điển hình.
const STAGES := [
	{"id": "early", "name": "Đầu · Én Biển", "tier": 1, "upg": 0, "home": 0, "fleet": 3, "cash": 1500},  # no-tr
	{"id": "mid", "name": "Giữa · Mãnh Hổ", "tier": 4, "upg": 1, "home": 1, "fleet": 6, "cash": 8000},  # no-tr
	{"id": "late", "name": "Cuối · Hoàng Long", "tier": 7, "upg": 3, "home": 3, "fleet": 9, "cash": 30000},  # no-tr
]

## Đấu pháo mạn đứng yên cách 150 m (world._econ_broadside, GM_ECON_SIM=1, 4 trận mỗi ô, 30/11): giây tới lúc tàu
## địch chìm và phần máu thân mình mất. tier -> [giây, máu mất]; tier giữa các mốc thì nội suy.
## AQ2 (29/12): tàu trâu hơn. Đo trước / sau cùng một kịch bản (3 trận mỗi ô) thấy trận dài chừng 1,6 lần, máu mất gần như
## cũ (thắng 11/18 trước, 9/18 sau): nhân số của 30/11 theo tỉ lệ đó.
## Trận thật = APPROACH_S + MANEUVER x số giây này (phải áp sát, xoay mạn, chỉ bắn được lúc mạn hướng vào địch).
const FIGHT := {
	"pirate": {1: [38.0, 0.35], 4: [34.0, 0.26], 7: [19.0, 0.24]},
	"merchant": {1: [37.0, 0.26], 4: [27.0, 0.20], 7: [19.0, 0.14]},
}
const APPROACH_S := 30.0
const MANEUVER := 3.0

# --- Giả định thời gian chơi ---
const CRUISE := 0.8           # tốc độ đi biển thực tế / tốc độ tối đa (bẻ lái, gió, né đảo)
const SEEK_M := 900.0         # mét phải đi để gặp mục tiêu kế (tàu thường hiện cách 750–1500 m, hải tặc tự lao tới)
const SEEK_MERCHANT_M := 1300.0   # tàu buôn bỏ chạy, phải đuổi
const PICKUP_S := 25.0        # vớt thùng sau trận
const PORT_S := 150.0         # ghé cảng bán hàng, vá tàu, hối lộ
const PORT_EVERY := 5         # trận giữa hai lần ghé cảng
const BOARD_S := 80.0         # áp mạn + đánh giáp lá cà
const CAPTURE_FIGHT := 0.7    # muốn áp mạn chỉ cần bắn tàu địch tơi tả (chưa chìm): phần thời gian trận
const DOCK_S := 90.0          # buôn: cập cảng, mua bán, rời bến
const CONTRACT_M := 2000.0    # hợp đồng: quãng đi tới chỗ làm
const CONTRACT_S := 150.0     # ... và thời gian làm (đánh trại, đào, leo tháp, đuổi tàu)
## Săn cá lớn: giây để hạ một con theo loài (GM_SCENE=sanca GM_PART=moi GM_KEM=1: người chơi ngắm lệch, tay chậm),
## cộng cảnh mở đầu, cá nổi, kéo lên tàu, chọn tiếp. Một chuyến đi hết các nấc của bãi (Hunt.ladder).
const FISH_FIGHT := {"white": 80.0, "ray": 74.0, "orca": 101.0, "humpback": 98.0, "sperm": 140.0}      # đo lại 01/01/2027
const FISH_EXTRA := 25.0
const DIG_S := 240.0          # một bản đồ kho báu: rẽ qua đảo, lên bờ, tìm dấu, đào
const BOTTLE_S := 150.0       # một chai thư (có tin đồn khoanh vùng)
const PLAY_EFFICIENCY := 0.6  # lộ trình: phần giờ chơi thật sự kiếm tiền (còn lại: đi bộ, khám phá, cốt truyện, chết, menu)
const PASSIVE_UTIL := 0.5     # khi đang chơi, hạm đội chỉ được cử lại lúc ghé cảng: chừng nửa thời gian có việc

const UPG_BY_TIER := [0, 0, 1, 1, 1, 2, 2, 3, 3]
const HOME_BY_TIER := [0, 0, 0, 1, 1, 1, 2, 3, 3]
const FLEET_BY_TIER := [0, 2, 3, 4, 6, 6, 7, 9, 9]
const CASH_BY_TIER := [800, 1500, 2500, 4000, 8000, 12000, 20000, 30000, 45000]

## Lộ trình mua: tàu (tier) hoặc nâng cấp {id: cấp đích}.
const PLAN := [
	{"ship": 2},
	{"upg": {"giap": 1, "phao": 1, "nap": 1, "buom": 1, "kho": 1}},
	{"ship": 4},
	{"upg": {"giap": 2, "phao": 2, "nap": 2, "buom": 2, "kho": 2, "duoi": 1}},
	{"ship": 6},
	{"upg": {"giap": 3, "phao": 3, "nap": 3, "buom": 3, "kho": 3, "coi": 1, "hup": 1}},
	{"ship": 7},
	{"upg": {"duoi": 2, "coi": 3, "hup": 2}},
	{"ship": 8},
]

## Kết quả mô hình TRƯỚC khi cân bằng (chạy kịch bản này với hằng số gốc ở d4a449a, 30/11), để in so sánh trước / sau.
const BEFORE := {
	"early": {"pirate_sink": 11604, "pirate_capture": 21025, "merchant_sink": 12107, "merchant_capture": 26502, "trade": 2468, "contract": 12898, "hunt": 18482, "general": 11399, "treasure_addon": 9346, "fleet": 11733, "tavern": 0, "passive": 5866},
	"mid": {"pirate_sink": 37409, "pirate_capture": 65036, "merchant_sink": 47165, "merchant_capture": 86871, "trade": 10268, "contract": 20863, "hunt": 18401, "general": 37643, "treasure_addon": 8946, "fleet": 62634, "tavern": 1200, "passive": 32517},
	"late": {"pirate_sink": 95157, "pirate_capture": 211860, "merchant_sink": 127934, "merchant_capture": 260409, "trade": 19773, "contract": 27062, "hunt": 17299, "general": 114465, "treasure_addon": 8813, "fleet": 296115, "tavern": 4800, "passive": 152857},
	"hours": 4.4, "hours_best": 2.5, "legends_sink": 86800, "legends_capture": 148800, "bottles": 14400, "bottle_shards": 10,
}

static var _w: Node
static var _sell := {}        # giá bán trung bình mỗi loại hàng (mọi cảng, 30 ngày)
static var _cargo_cache := {}


static func _wconst(name: String) -> Variant:
	return (_w.get_script() as Script).get_script_constant_map()[name]


static func _ports() -> Array:
	var out: Array = []
	var isl: Array = _w.get("islands")
	for i in isl.size():
		if (isl[i] as Island).has_port:
			out.append(i)
	return out


## Đặt trạng thái Game theo chặng (tàu, nâng cấp, căn cứ).
static func _set_stage(tier: int, upg: int, home: int) -> void:
	Game.current = str(Game.SHIPS[tier]["id"])
	Game.upgrades = {}
	for id: String in Economy.SHIP_UPG_ORDER:
		Game.upgrades[id] = mini(upg, int(Economy.SHIP_UPGRADES[id]["max"]))
	Game.home = {"quan": home, "ben": home, "xuong": home, "lo": home}


static func _res_value(r: Dictionary) -> float:
	var v := 0.0
	for k: String in r:
		v += float(r[k]) * float(_sell.get(k, 0.0))
	return v


## Giá trị trung bình (theo giá bán) của Economy.loot_cargo(fac, tier, mult): gọi thật nhiều lần.
static func _cargo(fac: String, tier: int, mult: float) -> float:
	var key := "%s|%d|%s" % [fac, tier, mult]
	if _cargo_cache.has(key):
		return float(_cargo_cache[key])
	var keep_cur := Game.current
	var keep_upg := Game.upgrades.duplicate()
	Game.current = str(Game.SHIPS[Game.TOP_TIER]["id"])
	Game.upgrades = {"kho": 3}
	var tot := 0.0
	var units := 0.0
	for i in 200:
		Game.res = {}
		Economy.loot_cargo(fac, tier, mult)
		tot += _res_value(Game.res)
		units += Economy.cargo()
	Game.res = {}
	Game.current = keep_cur
	Game.upgrades = keep_upg
	_cargo_cache[key] = tot / 200.0
	_cargo_cache[key + "|n"] = units / 200.0
	return tot / 200.0


## Số đơn vị hàng trung bình của Economy.loot_cargo(fac, tier, mult).
static func _cargo_units(fac: String, tier: int, mult: float) -> float:
	_cargo(fac, tier, mult)
	return float(_cargo_cache["%s|%d|%s|n" % [fac, tier, mult]])


## Kho tàu có hạn: hàng mỗi trận nhiều thì phải về cảng bán sớm hơn PORT_EVERY trận. Trả [giá trị giữ được, giây ghé cảng mỗi trận].
static func _fit_cargo(units: float, value: float) -> Array:
	var cap := float(Economy.capacity())
	var per_port := clampf(cap / maxf(units, 0.01), 1.0, float(PORT_EVERY))
	var kept := minf(units, cap / per_port)
	return [value * kept / maxf(units, 0.01), PORT_S / per_port]


## Trung bình trên các cỡ tàu địch quanh tàu mình (world.ENEMY_TIER_STEPS): f.call(tier địch).
static func _over_foes(pt: int, f: Callable) -> float:
	var steps: Array = _wconst("ENEMY_TIER_STEPS")
	var s := 0.0
	for d: int in steps:
		s += float(f.call(clampi(pt + d, 0, Game.TOP_TIER)))
	return s / steps.size()


static func _fight(fac: String, tier: int) -> Array:
	var r := _fight_raw(fac, tier)
	return [APPROACH_S + MANEUVER * float(r[0]), float(r[1])]


static func _fight_raw(fac: String, tier: int) -> Array:
	var tbl: Dictionary = FIGHT[fac]
	var keys: Array = tbl.keys()
	keys.sort()
	if tier <= int(keys[0]):
		return tbl[keys[0]]
	for i in keys.size() - 1:
		var a := int(keys[i])
		var b := int(keys[i + 1])
		if tier <= b:
			var u := float(tier - a) / float(b - a)
			return [lerpf(tbl[a][0], tbl[b][0], u), lerpf(tbl[a][1], tbl[b][1], u)]
	return tbl[keys[keys.size() - 1]]


static func _dist(i: int, j: int) -> float:
	var isl: Array = _w.get("islands")
	return (isl[i] as Island).position.distance_to((isl[j] as Island).position)


## Vàng mỗi giờ của từng nguồn khi chơi ở tàu tier (đã đặt chặng bằng _set_stage).
static func rates(tier: int, fleet_n: int, cash: float) -> Dictionary:
	var sp := Economy.apply_ship(Game.SHIPS[tier])
	var v := float(sp["speed"]) * CRUISE
	var max_hp := float(sp["hp"])
	var out := {}
	# --- Đánh tàu: chìm (vớt 3 thùng = loot_gold, mỗi thùng loot_cargo x0,5) hoặc áp mạn chiếm (vét sạch). ---
	for fac: String in ["pirate", "merchant"]:
		var ft: Array = _fight(fac, tier)
		var seek := (SEEK_MERCHANT_M if fac == "merchant" else SEEK_M) / v
		var repair := float(ft[1]) * max_hp * Economy.REPAIR_PER_HP
		var noto := 1.0 if fac == "merchant" else 0.0
		var bribe := 0.0
		if noto > 0.0:
			bribe = ceilf(minf(4.0, noto * PORT_EVERY)) * Economy.BRIBE_PER_STAR / PORT_EVERY
		var loot := _over_foes(tier, func(t: int) -> float: return Economy.ship_loot(t, fac))
		var f_sink := _fit_cargo(_over_foes(tier, func(t: int) -> float: return 3.0 * _cargo_units(fac, t, Economy.CRATE_CARGO)),
			_over_foes(tier, func(t: int) -> float: return 3.0 * _cargo(fac, t, Economy.CRATE_CARGO)))
		var f_cap := _fit_cargo(
			_over_foes(tier, func(t: int) -> float: return _cargo_units(fac, t, Economy.CAPTURE_CARGO) + _cargo_units(fac, t, Economy.PLUNDER_CARGO)),
			_over_foes(tier, func(t: int) -> float: return _cargo(fac, t, Economy.CAPTURE_CARGO) + _cargo(fac, t, Economy.PLUNDER_CARGO)))
		var g_sink := loot + float(f_sink[0]) - repair - bribe
		var t_sink := seek + float(ft[0]) + PICKUP_S + float(f_sink[1])
		# AQ2: phần vét thêm theo cỡ tàu bại so với tàu mình (Spoils.share).
		var more := _over_foes(tier, func(t: int) -> float: return Economy.ship_loot(t, fac) * Spoils.share(fac, Game.grade_of(t), Game.grade_of(tier)))
		var g_cap := (loot + more) * Economy.CAPTURE_MULT + float(f_cap[0]) - repair - bribe
		var t_cap := seek + float(ft[0]) * CAPTURE_FIGHT + BOARD_S + float(f_cap[1])
		# Hoặc chọn "gửi về hạm đội" rồi bán tàu ở cảng (Fleet.sell_price) thay cho vét sạch.
		var f_cap2 := _fit_cargo(_over_foes(tier, func(t: int) -> float: return _cargo_units(fac, t, Economy.CAPTURE_CARGO)),
			_over_foes(tier, func(t: int) -> float: return _cargo(fac, t, Economy.CAPTURE_CARGO)))
		var g_sell := loot * Economy.CAPTURE_MULT + float(f_cap2[0]) - repair - bribe \
			+ _over_foes(tier, func(t: int) -> float: return Fleet.sell_price({"tier": t}))
		var t_sell := seek + float(ft[0]) * CAPTURE_FIGHT + BOARD_S + float(f_cap2[1])
		var nm := "pirate" if fac == "pirate" else "merchant"
		out[nm + "_sink"] = g_sink * 3600.0 / t_sink
		out[nm + "_capture"] = maxf(g_cap * 3600.0 / t_cap, g_sell * 3600.0 / t_sell)
		out["_" + nm + "_capture_how"] = "vét sạch" if g_cap * 3600.0 / t_cap >= g_sell * 3600.0 / t_sell else "bán tàu"  # no-tr
		if fac == "pirate":
			out["_fights_h_capture"] = 3600.0 / t_cap
			out["_fights_h_sink"] = 3600.0 / t_sink
	# --- Buôn: biết giá mọi cảng, mỗi chuyến chọn cặp cảng + món lãi nhất mỗi giây (cận trên). ---
	var ports := _ports()
	var cap := Economy.capacity()
	var keep_day := Game.day_count
	var sum := 0.0
	var n := 0
	for d in 30:
		Game.day_count = d
		for a: int in ports:
			var best := 0.0
			for b: int in ports:
				if b == a:
					continue
				var tt := _dist(a, b) / v + DOCK_S
				for r: String in Economy.RES_ORDER:
					var buy := Economy.price(r, a, false)
					var units := mini(cap, int(cash / buy))
					best = maxf(best, units * (Economy.price(r, b, true) - buy) / tt)
			sum += best
			n += 1
	Game.day_count = keep_day
	out["trade"] = sum / maxf(n, 1) * 3600.0
	# --- Hợp đồng ở quán (quests.make_contract thật). ---
	var q: Node = _w.get("quests")
	if q != null:
		var rew := 0.0
		var taken := 0
		while taken < 100:
			var job: Dictionary = q.call("make_contract")
			# Bảng ghi rõ cỡ tàu mục tiêu: người chơi không nhận việc đánh tàu to hơn mình quá một bậc.
			if str(job.get("kind", "")) == "ship" and int(job.get("tier", 0)) > tier + 1:
				continue
			rew += float(job.get("reward", 0))
			taken += 1
		out["contract"] = rew / 100.0 * 3600.0 / (CONTRACT_M / v + CONTRACT_S)
	# --- Săn cá lớn (Hunt / BigFish). ---
	var fish_g := 0.0       # trung bình một chuyến (đi hết các nấc của một bãi)
	var fish_s := 0.0
	for hz: Dictionary in Hunt.ZONES:
		for st: Array in Hunt.ladder(hz):
			var kd: Dictionary = BigFish.KINDS[st[0]]
			var up := float(st[1])
			var mats := {}
			for m: String in kd["loot"]:
				mats[m] = (float(kd["loot"][m][0]) + float(kd["loot"][m][1])) * 0.5 * (1.0 + BigFish.TIER_LOOT * up)
			fish_g += float(kd["hp"]) * (1.0 + BigFish.TIER_HP * up) * Hunt.GOLD_PER_HP + _res_value(mats)
			fish_s += float(FISH_FIGHT[st[0]]) * (1.0 + BigFish.TIER_HITS * up) + FISH_EXTRA
	fish_g /= Hunt.ZONES.size()
	fish_s /= Hunt.ZONES.size()
	var zone_d := 0.0
	for z: Dictionary in Hunt.ZONES:
		var near := 1e9
		for a2: int in ports:
			near = minf(near, ((_w.get("islands") as Array)[a2] as Island).position.distance_to(z["pos"]))
		zone_d += near
	zone_d /= Hunt.ZONES.size()
	if Game.carries_boat(Game.SHIPS[tier]):
		out["hunt"] = fish_g * 3600.0 / (fish_s + 2.0 * zone_d / v)
	# --- Tàu tướng: hiện lại sau GENERAL_RESPAWN giây, máu / vàng nhân theo độ hiếm. Tính lúc đang đánh nó. ---
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var r_avg := 0.0
	for i in 200:
		var gid := Mates.next_general(rng)
		r_avg += float(Mates.info(gid).get("r", 1)) if gid != "" else 1.0
	r_avg /= 200.0
	var ghp: Vector2 = _wconst("GENERAL_HP")
	var glo: Vector2 = _wconst("GENERAL_LOOT")
	var fp: Array = _fight("pirate", tier)
	var f_gen := _fit_cargo(_over_foes(tier, func(t: int) -> float: return 3.0 * _cargo_units("pirate", t, Economy.CRATE_CARGO)),
		_over_foes(tier, func(t: int) -> float: return 3.0 * _cargo("pirate", t, Economy.CRATE_CARGO)))
	var t_gen := SEEK_M / v + float(fp[0]) * (ghp.x + ghp.y * r_avg) + PICKUP_S + float(f_gen[1])
	var g_gen := _over_foes(tier, func(t: int) -> float: return Economy.ship_loot(t, "pirate")) * (glo.x + glo.y * r_avg) \
		+ float(f_gen[0]) - float(fp[1]) * (ghp.x + ghp.y * r_avg) * max_hp * Economy.REPAIR_PER_HP
	out["general"] = g_gen * 3600.0 / t_gen
	out["_general_per_h"] = 3600.0 / (float(_wconst("GENERAL_RESPAWN")) + t_gen)
	# --- Kho báu: mảnh rơi khi chiếm tàu (0,4), ghép PIECES mảnh thành bản đồ; tính phần cộng thêm mỗi giờ săn. ---
	var dig := Treasure.dig_gold(tier, 0.5)
	var maps_h := float(out["_fights_h_capture"]) * 0.4 / Treasure.PIECES
	out["treasure_addon"] = maps_h * dig
	out["_treasure_rate"] = dig * 3600.0 / DIG_S
	# --- Thùng trôi: tàu máy đánh chìm nhau, chạy qua là vớt (vàng mỗi tàu chìm, không tính giờ: tuỳ may). ---
	out["_flotsam_each"] = _over_foes(tier, func(t: int) -> float: return Economy.ship_loot(t, "merchant") * Economy.FLOTSAM_SHARE + _cargo("merchant", t, Economy.FLOTSAM_CARGO))
	out["_pirate_kill"] = _over_foes(tier, func(t: int) -> float: return Economy.ship_loot(t, "pirate"))
	# --- Thụ động: hạm đội (tàu nhỏ hơn tàu mình một bậc), quán căn cứ. ---
	var e := {"tier": maxi(0, tier - 1), "mission": "", "left": 0.0}
	var ships := mini(fleet_n, Fleet.cap())
	var best_m := ""
	var best_v := 0.0
	for m: String in Fleet.MISSION_ORDER:
		var per := 60.0 / float(Fleet.MISSIONS[m].minutes)
		var risk := Fleet.risk(e, m)
		var g := Fleet.expected_gold(e, m) * 1.025
		if m == "raid":
			g += _cargo("merchant", int(e.tier), Fleet.RAID_CARGO)
		var val := per * ((1.0 - risk) * g - risk * Fleet.sell_price(e))
		out["fleet_" + m] = val * ships
		if val > best_v:
			best_v = val
			best_m = m
	out["fleet"] = best_v * ships
	out["_fleet_mission"] = best_m
	out["_fleet_ships"] = ships
	out["tavern"] = float(Home.RATE[Home.level("quan")]) * 60.0
	return out


const ACTIVE := ["pirate_sink", "pirate_capture", "merchant_sink", "merchant_capture", "trade", "contract", "hunt", "general"]
const LABELS := {
	"pirate_sink": "Đánh chìm hải tặc", "pirate_capture": "Áp mạn chiếm tàu hải tặc", "merchant_sink": "Đánh chìm tàu buôn",  # no-tr
	"merchant_capture": "Chiếm tàu buôn", "trade": "Buôn hàng giữa cảng", "contract": "Hợp đồng ở quán",  # no-tr
	"hunt": "Săn cá lớn", "general": "Tàu tướng (lúc đánh)", "treasure_addon": "Kho báu (cộng khi chiếm tàu)",  # no-tr
	"fleet": "Hạm đội (AFK, đủ việc)", "tavern": "Quán căn cứ", "passive": "Thụ động khi chơi (50% hạm đội + quán)",  # no-tr
}


static func _median(a: Array) -> float:
	var b := a.duplicate()
	b.sort()
	if b.is_empty():
		return 0.0
	return float(b[b.size() / 2]) if b.size() % 2 == 1 else (float(b[b.size() / 2 - 1]) + float(b[b.size() / 2])) * 0.5


## Thu nhập "điển hình" mỗi giờ ở tàu tier: trung vị các nguồn chủ động + phần thụ động lúc chơi.
static func typical(r: Dictionary) -> float:
	var act: Array = []
	for k: String in ACTIVE:
		if r.has(k):
			act.append(float(r[k]))
	return _median(act) + float(r["passive"])


static func _rates_at(tier: int) -> Dictionary:
	_set_stage(tier, UPG_BY_TIER[tier], HOME_BY_TIER[tier])
	var r := rates(tier, FLEET_BY_TIER[tier], CASH_BY_TIER[tier])
	r["passive"] = float(r["fleet"]) * PASSIVE_UTIL + float(r["tavern"])
	return r


## Giá trị (vàng) của vật liệu nâng cấp theo giá mua trung bình.
static func _cost_gold(c: Dictionary) -> float:
	var g := float(c.get("gold", 0))
	for k: String in c:
		if k != "gold":
			g += float(c[k]) * float(_sell.get(k, 0.0)) / 0.8 * 1.15
	return g


## Giờ chơi để mua hết PLAN với thu nhập điển hình (và với nguồn mạnh nhất).
static func progression() -> Dictionary:
	var tier := 0
	var upg := {}
	var hours := 0.0
	var hours_best := 0.0
	var steps: Array = []
	for st: Dictionary in PLAN:
		var cost := 0.0
		if st.has("ship"):
			cost = float(Game.SHIPS[int(st.ship)]["price"])
		else:
			for id: String in st.upg:
				for lv in range(int(upg.get(id, 0)) + 1, int(st.upg[id]) + 1):
					var c: Dictionary = Economy.SHIP_UPGRADES[id]["cost"]
					var cc := {}
					for k: String in c:
						cc[k] = int(c[k]) * lv
					cost += _cost_gold(cc)
				upg[id] = int(st.upg[id])
		var r := _rates_at(tier)
		var inc := typical(r)
		var best := 0.0
		for k: String in ACTIVE:
			best = maxf(best, float(r.get(k, 0.0)))
		hours += cost / (inc * PLAY_EFFICIENCY)
		hours_best += cost / ((best + float(r["passive"])) * PLAY_EFFICIENCY)
		steps.append({"what": ("tàu " + str(Game.SHIPS[int(st.ship)]["name"])) if st.has("ship") else "nâng cấp", "cost": int(cost), "inc": int(inc), "h": snappedf(hours, 0.01)})  # no-tr
		if st.has("ship"):
			tier = int(st.ship)
	return {"hours": hours, "hours_best": hours_best, "steps": steps}


## Phần thưởng một lần (cả hành trình): trùm, chai thư, rương đảo / đáy biển, tháp quan sát, đồn.
static func one_time() -> Dictionary:
	var out := {}
	var leg := 0.0
	var leg_cap := 0.0
	for id: String in Legends.LIST:
		var g := float(Legends.LIST[id].gold)
		leg += g + g / Economy.CAPTURE_MULT
		leg_cap += g + g * (1.0 + float(Spoils.SHARE["pirate"]))
	out["legends_sink"] = leg
	out["legends_capture"] = leg_cap
	var bot := float(Bottles.GOLD_EACH * Bottles.LETTERS.size())
	var shards := 0
	for a: String in Bottles.ARCS:
		bot += float(Bottles.ARCS[a].get("gold", 0))
		if str(Bottles.ARCS[a].get("mate", "")) == "hai_nguyet":
			shards += int(Bottles.ARCS[a].get("shards", 0))
	bot += float(Bottles.ALL_REWARD.get("gold", 0))
	if str(Bottles.ALL_REWARD.get("mate", "")) == "hai_nguyet":
		shards += int(Bottles.ALL_REWARD.get("shards", 0))
	out["bottles"] = bot
	out["bottles_h"] = bot * 3600.0 / (BOTTLE_S * Bottles.LETTERS.size())
	out["bottle_shards"] = shards
	var ch := 0.0
	var towers := 0
	for isl: Island in _w.get("islands"):
		for c: Dictionary in isl.chests:
			ch += float(c["gold"])
		towers += isl.towers.size()
	out["island_chests"] = ch
	var dv := 0.0
	for site: Node in _w.get("dive_sites"):
		for c2: Dictionary in site.get("chests"):
			dv += float(c2["gold"])
		for p: Dictionary in site.get("pearls"):
			dv += float(p["gold"])
	out["dive"] = dv
	out["towers"] = towers * 100
	# O3: công trình cổ (vàng rương + bán đồ cổ + thưởng khám phá hết).
	var rg := float(Ruins.ALL_GOLD)
	for rid: String in Ruins.SITES:
		rg += float(Ruins.SITES[rid].get("gold", 0)) + float(Ruins.SITES[rid].get("relic_gold", 0))
	out["ruins"] = rg
	return out


static func _fmt(v: float) -> String:
	return HUD.fmt(int(round(v)))


static func report(w: Node) -> void:
	_w = w
	seed(12345)
	var keep := {"current": Game.current, "upgrades": Game.upgrades.duplicate(), "home": Game.home.duplicate(), "res": Game.res.duplicate(),
		"fleet": Game.fleet.duplicate(true), "day": Game.day_count, "mate": Game.mate}
	Game.mate = ""
	Game.fleet = []
	_sell = {}
	_cargo_cache = {}
	var ports := _ports()
	for r: String in Economy.RES_ORDER:
		var s := 0.0
		for d in 30:
			Game.day_count = d
			for p: int in ports:
				s += Economy.price(r, p, true)
		_sell[r] = s / (30.0 * ports.size())
	print("ECON sell price avg ", _sell)
	var now := {}
	for st: Dictionary in STAGES:
		_set_stage(int(st.tier), int(st.upg), int(st.home))
		var r := rates(int(st.tier), int(st.fleet), float(st.cash))
		r["passive"] = float(r["fleet"]) * PASSIVE_UTIL + float(r["tavern"])
		now[st.id] = r
	print("ECON ===== Vàng / giờ chơi theo nguồn (TRƯỚC -> SAU) =====")  # no-tr
	var head := "ECON %-34s" % "nguồn"  # no-tr
	for st: Dictionary in STAGES:
		head += " | %-22s" % str(st.name)
	print(head)
	for k: String in ACTIVE + ["treasure_addon", "fleet", "tavern", "passive"]:
		var line := "ECON %-34s" % str(LABELS[k])
		for st: Dictionary in STAGES:
			var b: Variant = (BEFORE.get(st.id, {}) as Dictionary).get(k)
			var cur := float((now[st.id] as Dictionary).get(k, 0.0))
			line += " | %22s" % (("%s -> %s" % [_fmt(float(b)), _fmt(cur)]) if b != null else _fmt(cur))
		print(line)
	for st: Dictionary in STAGES:
		var r: Dictionary = now[st.id]
		var act: Array = []
		var top := ""
		var top_v := 0.0
		for k: String in ACTIVE:
			act.append(float(r[k]))
			if float(r[k]) > top_v:
				top_v = float(r[k])
				top = k
		var rest: Array = []
		for k: String in ACTIVE:
			if k != top:
				rest.append(float(r[k]))
		var med := _median(act)
		print("ECON chặng ", st.id, ": trung vị chủ động=", _fmt(med), " mạnh nhất=", LABELS[top], " ", _fmt(top_v), " (gấp ", snappedf(top_v / maxf(_median(rest), 1.0), 0.01), " trung vị còn lại)",  # no-tr
			" · thụ động khi chơi=", _fmt(float(r["passive"])), " (", int(round(float(r["passive"]) / maxf(med, 1.0) * 100.0)), "% trung vị)",  # no-tr
			" · hạm đội AFK=", _fmt(float(r["fleet"])), " (", r["_fleet_ships"], " tàu, ", r["_fleet_mission"], ", ", int(round(float(r["fleet"]) / maxf(med, 1.0) * 100.0)), "%)",  # no-tr
			" · tàu tướng/giờ tối đa=", snappedf(float(r["_general_per_h"]), 0.1), " · một kho báu=", _fmt(Treasure.dig_gold(int(st.tier), 0.5)),  # no-tr
			" · thùng trôi mỗi tàu máy chìm=", _fmt(float(r["_flotsam_each"])), " (vàng một tàu hải tặc=", _fmt(float(r["_pirate_kill"])), ")",  # no-tr
			" · chiếm hải tặc lời nhất khi: ", r["_pirate_capture_how"])  # no-tr
	var pr := progression()
	for s: Dictionary in pr.steps:
		print("ECON lộ trình: ", s.what, " giá ", _fmt(float(s.cost)), " với thu nhập ", _fmt(float(s.inc)), "/giờ -> cộng dồn ", s.h, " giờ")  # no-tr
	print("ECON tới Long Vương nâng cấp đủ: ", snappedf(float(pr.hours), 0.1), " giờ (điển hình; trước: ", BEFORE.get("hours", "-"), ") · chỉ cày nguồn mạnh nhất: ",  # no-tr
		snappedf(float(pr.hours_best), 0.1), " giờ (trước: ", BEFORE.get("hours_best", "-"), ")")  # no-tr
	var ot := one_time()
	print("ECON một lần: trùm (đánh chìm) ", _fmt(float(BEFORE.get("legends_sink", 0))), " -> ", _fmt(float(ot.legends_sink)),  # no-tr
		" / (chiếm) ", _fmt(float(BEFORE.get("legends_capture", 0))), " -> ", _fmt(float(ot.legends_capture)),  # no-tr
		" · chai thư ", _fmt(float(ot.bottles)), " (", _fmt(float(ot.bottles_h)), "/giờ lúc nhặt) + mảnh Hải Nguyệt ", BEFORE.get("bottle_shards", "-"), " -> ", ot.bottle_shards,  # no-tr
		" (cần ", Mates.UNLOCK_SHARDS, ") · rương đảo ", _fmt(float(ot.island_chests)), " · đáy biển ", _fmt(float(ot.dive)), " · tháp ", _fmt(float(ot.towers)), " · công trình cổ ", _fmt(float(ot.ruins)))  # no-tr
	# Kiểm mục tiêu nhịp I2.
	var ok_dom := true
	var ok_pas := true
	for st: Dictionary in STAGES:
		var r: Dictionary = now[st.id]
		var act: Array = []
		for k: String in ACTIVE:
			act.append(float(r[k]))
		act.sort()
		var top := float(act.pop_back())
		ok_dom = ok_dom and top <= 2.0 * _median(act) + 1.0
		ok_pas = ok_pas and float(r["passive"]) <= 0.3 * _median(act + [top]) + 1.0 and float(r["fleet"]) + float(r["tavern"]) < _median(act + [top])
	var ok_h := float(pr.hours) >= 8.0 and float(pr.hours) <= 12.0
	var ok_sh := int(ot.bottle_shards) < Mates.UNLOCK_SHARDS
	print("ECON CHECK dominance<=2x=", ok_dom, " passive<=30%=", ok_pas, " hours_8_12=", ok_h, " bottle_shards<unlock=", ok_sh,
		" -> ", "ECON OK" if ok_dom and ok_pas and ok_h and ok_sh else "ECON FAIL")
	Game.current = keep.current
	Game.upgrades = keep.upgrades
	Game.home = keep.home
	Game.res = keep.res
	Game.fleet = keep.fleet
	Game.day_count = keep.day
	Game.mate = keep.mate
