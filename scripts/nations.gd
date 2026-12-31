class_name Nations
extends RefCounted
## Quốc gia và băng hải tặc: tên, màu, cờ, ai đánh ai, vùng biển của nước nào.
## Thiết kế: docs/superpowers/specs/2026-11-30-quoc-gia-va-luc-dia-design.md
## Ship.faction vẫn là loại tàu (pirate / merchant / navy); Ship.nation là id ở đây.

const LIST := {
	"dong_lam": {"name": "Đông Lam", "kind": "nation", "map": Color(0.25, 0.45, 0.95)},   # no-tr (tên riêng)
	"xich_thach": {"name": "Xích Thạch", "kind": "nation", "map": Color(0.90, 0.22, 0.16)},   # no-tr
	"bach_hai": {"name": "Bạch Hải", "kind": "nation", "map": Color(0.35, 0.85, 0.55)},   # no-tr
	"dau_lau": {"name": "Băng Đầu Lâu", "kind": "gang", "map": Color(0.1, 0.1, 0.1)},
	"ran_luc": {"name": "Băng Rắn Lục", "kind": "gang", "map": Color(0.2, 0.6, 0.25)},
	"ca_nham": {"name": "Băng Cá Nhám", "kind": "gang", "map": Color(0.55, 0.58, 0.62)},
	"tho_san": {"name": "Thợ săn tiền thưởng", "kind": "hunter", "map": Color(0.60, 0.42, 0.12)},   # AQ2: scripts/bounty.gd
}
const NATIONS := ["dong_lam", "xich_thach", "bach_hai"]
const GANGS := ["dau_lau", "ran_luc", "ca_nham"]
## Cảng (id đảo) thuộc nước nào.
const PORT_NATION := {"binh_minh": "bach_hai", "san_ho": "dong_lam", "ca_voi": "xich_thach", "gio_bac": "xich_thach", "hoang_hon": "dong_lam",
	"lam_hai": "dong_lam", "kim_sa": "dong_lam", "vong_hai": "dong_lam", "thach_ban": "xich_thach", "ganh_hen": "bach_hai", "ngoc_bich": "dong_lam",
	"chu_sa": "xich_thach", "vanh_ngoc": "bach_hai", "vach_gio": "dong_lam", "vuon_nho": "xich_thach",
	"sao_mai": "xich_thach", "canh_buom": "dong_lam", "gio_tuyet": "bach_hai", "nang_vang": "dong_lam", "da_trang": "xich_thach", "chan_may": "bach_hai"}
const AT_WAR := [["dong_lam", "xich_thach"]]
const ZONE_R := 1800.0       # vùng biển quanh cảng tính là của nước đó


## Tên đã dịch (tên nước giữ nguyên, "Băng ..." dịch).
static func name_of(id: String) -> String:
	return Loc.t(str(LIST[id]["name"])) if LIST.has(id) else ""


static func at_war(a: String, b: String) -> bool:
	for pair: Array in AT_WAR:
		if (pair[0] == a and pair[1] == b) or (pair[0] == b and pair[1] == a):
			return true
	return false


## Tàu a có muốn đánh tàu b không (giữa các tàu máy; quan hệ với người chơi tính riêng ở enemy_ai).
static func hostile(a: Ship, b: Ship) -> bool:
	if a == b or a.faction == "merchant" or a.faction == "player" or b.faction == "player":
		return false
	if a.nation == "tho_san" or b.nation == "tho_san" or a.has_meta("spared") or b.has_meta("spared"):
		return false      # thợ săn chỉ nhắm cái đầu có thưởng; tàu vừa được tha thì lo chạy về báo tin
	if a.faction == "pirate":
		return not (b.faction == "pirate" and b.nation == a.nation)
	if a.faction == "navy":
		return b.faction == "pirate" or at_war(a.nation, b.nation)
	return false


## Nước làm chủ vùng biển tại pos ("" = biển xa, không nước nào).
## Bán kính lãnh hải quanh tâm một đảo cảng: đảo lớn (AF5) thì nới theo cỡ đảo, đảo thường vẫn ZONE_R.
static func zone_r(isl: Island) -> float:
	return ZONE_R + maxf(isl.bound - 600.0, 0.0)


static func zone(pos: Vector3, islands: Array) -> String:
	var best := ""
	var bd := ZONE_R
	for isl: Island in islands:
		var id := str(isl.def["id"])
		if not PORT_NATION.has(id):
			continue
		var d := Vector2(pos.x - isl.position.x, pos.z - isl.position.z).length() - (zone_r(isl) - ZONE_R)
		if d < bd:
			bd = d
			best = PORT_NATION[id]
	return best


## Cỡ tàu theo vùng biển, không theo tàu người chơi: [xa cảng xuất phát tối đa (m), trọng số từng cỡ 0..8].
## Quanh cảng đầu tiên chỉ toàn tàu nhỏ; càng ra xa càng hay gặp tàu lớn.
const TIER_BANDS := [
	[1800.0, [60, 28, 12]],
	[3500.0, [22, 28, 24, 17, 9]],
	[5500.0, [0, 8, 15, 24, 22, 18, 11, 2]],
	[1.0e9, [0, 0, 0, 10, 18, 20, 24, 18, 10]],
]
const HUNTER_TIER := [1, 2, 3, 5]      # tàu săn người bị truy nã: cỡ tối thiểu theo số sao
const NEAR_NAVY_MAX := 3               # hải quân quanh cảng nhà to nhất cỡ này


## Cỡ một con tàu sinh ra ở pos. home: cảng xuất phát. Hải quân hay đi tàu to hơn một cỡ.
static func tier_at(pos: Vector3, home: Vector3, fac: String) -> int:
	var d := Vector2(pos.x - home.x, pos.z - home.z).length()
	var band := 0
	while d > float(TIER_BANDS[band][0]):
		band += 1
	var w: Array = TIER_BANDS[band][1]
	var total := 0
	for v: int in w:
		total += v
	var r := randi() % total
	var t := 0
	while r >= int(w[t]):
		r -= int(w[t])
		t += 1
	if fac == "navy" and randf() < 0.6:
		t += 1
		if band == 0:
			t = mini(t, NEAR_NAVY_MAX)
	return mini(t, Game.TOP_TIER)


## Bộ tàu riêng của mỗi nước / mỗi băng (AL1): cỡ (0..8) -> các loại tàu hay dùng, chọn đều tay. Cỡ không ghi thì
## dùng tàu gốc của cỡ đó. Nhìn dáng buồm từ xa là đoán được của ai: Đông Lam cutter và thuyền chiến hai tầng pháo,
## Xích Thạch galleon chở vàng, Bạch Hải fluyt và tàu săn cá voi; Đầu Lâu chuộng tàu to, Rắn Lục tàu nhanh buồm
## tam giác, Cá Nhám vớ được gì đi nấy, kể cả tàu hoả công.
const FLEETS := {
	"navy": {
		"dong_lam": {1: ["cat_song"], 2: ["cat_song", "hai_yen"], 3: ["dieu_hau", "song_bac"], 7: ["thanh_tri", "hoang_long"], 8: ["thanh_tri", "thanh_tri", "hai_de"]},
		"xich_thach": {3: ["song_bac", "sam_dem"], 8: ["long_vuong", "thanh_tri", "ngai_bien"]},
		"bach_hai": {1: ["cat_song", "en_bien"], 3: ["dieu_hau", "sam_dem"], 7: ["thanh_tri", "than_phong"], 8: ["thanh_tri", "long_vuong", "hai_de"]},
	},
	"merchant": {
		"dong_lam": {3: ["kinh_ngu", "song_bac"], 4: ["hai_thuong", "manh_ho"], 5: ["hai_thuong"], 6: ["dong_an"], 7: ["dong_an"], 8: ["dong_an", "vien_duong"]},
		"xich_thach": {4: ["hai_thuong", "manh_ho"], 6: ["dong_an", "than_phong"], 7: ["kho_vang"], 8: ["kho_vang", "vien_duong"]},
		"bach_hai": {2: ["hai_yen", "kinh_ngu"], 3: ["kinh_ngu"], 4: ["hai_thuong"], 5: ["hai_thuong"], 6: ["dong_an"], 7: ["dong_an", "hoang_long"], 8: ["dong_an", "vien_duong"]},
	},
	"pirate": {
		"dau_lau": {2: ["hai_yen", "duoc_troi"], 5: ["bao_tap", "manh_ho"], 7: ["hoang_long", "kho_vang"]},
		"ran_luc": {1: ["cat_song", "en_bien"], 3: ["dieu_hau"], 4: ["mui_lao"], 5: ["mui_lao", "bao_tap"], 6: ["mui_lao", "than_phong"]},
		"ca_nham": {2: ["duoc_troi", "hai_yen"], 3: ["sam_dem", "kinh_ngu"], 4: ["mui_lao", "hai_thuong"], 5: ["bao_tap", "hai_thuong"], 6: ["than_phong", "dong_an"]},
	},
}


## Vị trí trong Game.SHIPS của con tàu cỡ grade mà phe này đưa ra biển.
static func ship_for(fac: String, nat: String, grade: int) -> int:
	var set_v: Dictionary = (FLEETS.get(fac, {}) as Dictionary).get(nat, {})
	var ids: Array = set_v.get(grade, [])
	if ids.is_empty():
		return grade
	return Game.ship_index(str(ids[randi() % ids.size()]))


## Chọn loại tàu + phe cho tàu sinh ra ở pos. kind: "" = tuỳ vùng, hoặc ép loại.
static func pick(pos: Vector3, islands: Array, kind: String) -> Array:
	var z := zone(pos, islands)
	var fac := kind
	if fac == "":
		var r := randf()
		if z != "":
			fac = "merchant" if r < 0.45 else ("navy" if r < 0.70 else "pirate")
		else:
			fac = "pirate" if r < 0.6 else ("merchant" if r < 0.88 else "navy")
	var nat: String
	if fac == "pirate":
		nat = GANGS[randi() % GANGS.size()]
	elif z != "" and randf() < 0.8:
		nat = z
	else:
		nat = NATIONS[randi() % NATIONS.size()]
	return [fac, nat]


## Nhãn hiện trên đầu tàu.
static func label(fac: String, nat: String, fast := false) -> String:
	match fac:
		"pirate":
			return name_of(nat) if nat != "" else Loc.t("Hải tặc")
		"navy":
			return (Loc.t("Tuần tra hoàng gia %s") if fast else Loc.t("Tàu hoàng gia %s")) % name_of(nat)
		"merchant":
			return Loc.t("Tàu buôn %s") % name_of(nat)
	return ""


## Màu thân / viền / buồm riêng của từng phe ({} = dùng màu mặc định theo loại tàu).
static func ship_colors(fac: String, nat: String) -> Dictionary:
	match nat:
		"dong_lam":
			if fac == "navy":
				return {"hull": Color(0.09, 0.15, 0.32), "stripe": Color(0.86, 0.82, 0.64), "sail": Color(0.96, 0.96, 0.93)}
			return {"stripe": Color(0.24, 0.33, 0.50)}
		"xich_thach":
			if fac == "navy":
				return {"hull": Color(0.27, 0.07, 0.06), "stripe": Color(0.82, 0.63, 0.22), "sail": Color(0.94, 0.88, 0.76)}
			return {"stripe": Color(0.52, 0.17, 0.12), "sail": Color(0.84, 0.74, 0.58)}
		"bach_hai":
			if fac == "navy":
				return {"hull": Color(0.30, 0.30, 0.28), "stripe": Color(0.92, 0.92, 0.88), "sail": Color(0.97, 0.97, 0.95)}
			return {"stripe": Color(0.33, 0.44, 0.35), "hull": Color(0.30, 0.215, 0.14)}
		"ran_luc":
			return {"hull": Color(0.06, 0.12, 0.07), "stripe": Color(0.17, 0.28, 0.17), "sail": Color(0.31, 0.33, 0.255)}
		"tho_san":
			return {"hull": Color(0.20, 0.145, 0.095), "stripe": Color(0.50, 0.34, 0.10), "sail": Color(0.62, 0.56, 0.45)}
		"ca_nham":
			return {"hull": Color(0.17, 0.18, 0.19), "stripe": Color(0.47, 0.475, 0.47), "sail": Color(0.47, 0.455, 0.43)}
	return {}


## Màu một điểm ảnh của cờ (W×H = 96×64). Trả null nếu phe này dùng cờ mặc định theo loại tàu.
static func flag_pixel(nat: String, x: int, y: int, W: int, H: int) -> Variant:
	var p := Vector2(x, y)
	var white := Color(0.93, 0.92, 0.88)
	match nat:
		"dong_lam":
			# Nền lam, sao năm cánh trắng lệch trái.
			var c := Vector2(32, 32)
			var v := p - c
			var a := atan2(v.y, v.x) + PI * 0.5
			var k := cos(PI / 5.0) / cos(fmod(fposmod(a, TAU / 5.0), TAU / 5.0) - PI / 5.0)
			var r := lerpf(6.0, 15.0, clampf((k - 0.809) / 0.191, 0.0, 1.0))
			if v.length() < r:
				return white
			return Color(0.10, 0.25, 0.62) if y > 3 and y < H - 4 else white
		"xich_thach":
			if (y >= 14 and y < 20) or (y >= 44 and y < 50):
				return Color(0.88, 0.68, 0.18)
			return Color(0.70, 0.08, 0.07)
		"bach_hai":
			var wave := 32.0 + 7.0 * sin(x * 0.2)
			if absf(y - wave) < 4.0:
				return Color(0.15, 0.55, 0.35)
			if absf(y - wave - 12.0) < 2.0:
				return Color(0.25, 0.65, 0.45)
			return white
		"tho_san":
			# Nền nâu đỏ, đồng tiền vàng đục lỗ đạn giữa cờ.
			var dc := p.distance_to(Vector2(48, 32))
			if dc < 16.0 and dc > 4.0 and not (dc > 12.0 and dc < 13.6):
				return Color(0.80, 0.58, 0.18)
			return Color(0.26, 0.07, 0.05)
		"ran_luc":
			var sy := 32.0 + 12.0 * sin((x - 18.0) * 0.12)
			if x > 16 and x < 74 and absf(y - sy) < 3.2:
				return Color(0.04, 0.05, 0.04)
			if p.distance_to(Vector2(76, 32.0 + 12.0 * sin(58.0 * 0.12))) < 5.5:
				return Color(0.04, 0.05, 0.04)
			return Color(0.12, 0.40, 0.16)
		"ca_nham":
			var d := p.distance_to(Vector2(48, 32))
			var ang := atan2(y - 32.0, x - 48.0)
			if d > 15.0 and d < 18.5:
				return white
			if d > 9.0 and d <= 15.0 and int(floor((ang + PI) / (PI / 7.0))) % 2 == 0 and (d - 9.0) < 6.0 * (1.0 - absf(fmod((ang + PI) / (PI / 7.0), 1.0) - 0.5) * 2.0):
				return white
			return Color(0.33, 0.35, 0.38)
	return null
