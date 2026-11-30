class_name Paint
extends RefCounted
## Trang trí tàu người chơi: sơn thân, màu viền, màu buồm, cờ riêng. Mua ở cảng (bảng cảng, mục Trang trí).
## Lựa chọn lưu ở Game.paint ({hull, stripe, sail, flag}), món đã mua ở Game.paint_owned ("hull:do_tham"...).
## "goc" = giữ nguyên màu gốc của loại tàu (miễn phí). Áp cho mọi tàu của người chơi, đổi tàu vẫn giữ.
## ShipBuilder nhận phe "player~thân,viền,buồm,cờ" để mỗi kiểu sơn có khuôn dựng riêng, tàu máy không bị nhuộm theo.

const SLOTS := ["hull", "stripe", "sail", "flag"]
const SLOT_NAME := {"hull": "Sơn thân", "stripe": "Màu viền", "sail": "Màu buồm", "flag": "Cờ riêng"}

const HULLS := {
	"goc": {"name": "Nguyên bản", "price": 0},
	"go_moc": {"name": "Gỗ mộc sáng", "price": 400, "c": Color(0.47, 0.33, 0.19)},
	"den": {"name": "Đen hắc ín", "price": 600, "c": Color(0.07, 0.07, 0.08)},
	"do_tham": {"name": "Đỏ thẫm", "price": 900, "c": Color(0.38, 0.08, 0.06)},
	"lam_dam": {"name": "Lam đậm", "price": 900, "c": Color(0.08, 0.15, 0.32)},
	"luc_rung": {"name": "Lục rừng", "price": 900, "c": Color(0.08, 0.23, 0.13)},
	"xam_bac": {"name": "Xám bạc", "price": 1000, "c": Color(0.40, 0.42, 0.44)},
	"tim_than": {"name": "Tím than", "price": 1100, "c": Color(0.19, 0.10, 0.24)},
	"trang_nga": {"name": "Trắng ngà", "price": 1200, "c": Color(0.80, 0.76, 0.66)},
}
const HULL_ORDER := ["goc", "go_moc", "den", "do_tham", "lam_dam", "luc_rung", "xam_bac", "tim_than", "trang_nga"]

const STRIPES := {
	"goc": {"name": "Nguyên bản", "price": 0},
	"vang_kim": {"name": "Vàng kim", "price": 500, "c": Color(0.88, 0.70, 0.20)},
	"trang": {"name": "Trắng", "price": 300, "c": Color(0.90, 0.88, 0.82)},
	"do": {"name": "Đỏ son", "price": 300, "c": Color(0.72, 0.13, 0.10)},
	"lam": {"name": "Lam trời", "price": 300, "c": Color(0.22, 0.42, 0.80)},
	"den": {"name": "Đen", "price": 300, "c": Color(0.06, 0.06, 0.06)},
	"luc": {"name": "Lục ngọc", "price": 300, "c": Color(0.20, 0.56, 0.36)},
}
const STRIPE_ORDER := ["goc", "vang_kim", "trang", "do", "lam", "den", "luc"]

## Buồm sọc: c2 là màu sọc thứ hai, n là số cặp sọc trên mỗi cánh buồm.
const SAILS := {
	"goc": {"name": "Nguyên bản", "price": 0},
	"trang": {"name": "Trắng tinh", "price": 300, "c": Color(0.98, 0.98, 0.96)},
	"kem": {"name": "Vàng kem", "price": 300, "c": Color(0.93, 0.84, 0.64)},
	"nau": {"name": "Nâu đất", "price": 500, "c": Color(0.66, 0.45, 0.27)},
	"den": {"name": "Đen", "price": 800, "c": Color(0.13, 0.13, 0.14)},
	"do": {"name": "Đỏ", "price": 800, "c": Color(0.62, 0.12, 0.10)},
	"soc_do": {"name": "Sọc đỏ trắng", "price": 1500, "c": Color(0.95, 0.93, 0.88), "c2": Color(0.68, 0.13, 0.10), "n": 3.0},
	"soc_lam": {"name": "Sọc lam trắng", "price": 1500, "c": Color(0.95, 0.94, 0.90), "c2": Color(0.14, 0.28, 0.60), "n": 3.0},
}
const SAIL_ORDER := ["goc", "trang", "kem", "nau", "den", "do", "soc_do", "soc_lam"]

const FLAGS := {
	"goc": {"name": "Mặt Trời Đỏ", "price": 0},
	"song_kiem": {"name": "Song Kiếm", "price": 1200},
	"mo_neo": {"name": "Mỏ Neo", "price": 1200},
	"binh_minh": {"name": "Bình Minh", "price": 1500},
	"ba_song": {"name": "Ba Lớp Sóng", "price": 1000},
	"qua_den": {"name": "Quạ Đen", "price": 2000},
	"la_ban": {"name": "La Bàn", "price": 2000},
}
const FLAG_ORDER := ["goc", "song_kiem", "mo_neo", "binh_minh", "ba_song", "qua_den", "la_ban"]


static func table(slot: String) -> Dictionary:
	match slot:
		"hull":
			return HULLS
		"stripe":
			return STRIPES
		"sail":
			return SAILS
	return FLAGS


static func order(slot: String) -> Array:
	match slot:
		"hull":
			return HULL_ORDER
		"stripe":
			return STRIPE_ORDER
		"sail":
			return SAIL_ORDER
	return FLAG_ORDER


static func default_look() -> Dictionary:
	return {"hull": "goc", "stripe": "goc", "sail": "goc", "flag": "goc"}


## Làm sạch một bộ lựa chọn (id lạ / thiếu -> "goc").
static func clean(v: Variant) -> Dictionary:
	var out := default_look()
	if v is Dictionary:
		for s: String in SLOTS:
			var id := str((v as Dictionary).get(s, "goc"))
			if table(s).has(id):
				out[s] = id
	return out


static func owns(slot: String, id: String) -> bool:
	return id == "goc" or Game.paint_owned.has(slot + ":" + id)


static func price(slot: String, id: String) -> int:
	return int(table(slot)[id]["price"]) if table(slot).has(id) else 0


## Tổng tiền phải trả để dùng bộ lựa chọn (chỉ tính món chưa có).
static func cost(look: Dictionary) -> int:
	var c := 0
	for s: String in SLOTS:
		var id := str(look.get(s, "goc"))
		if not owns(s, id):
			c += price(s, id)
	return c


## Chuỗi phe đưa vào ShipBuilder cho bộ lựa chọn (mặc định: bộ đang dùng), dạng "player~thân,viền,buồm,cờ".
static func faction(look: Variant = null) -> String:
	var lk := clean(Game.paint if look == null else look)
	return "player~%s,%s,%s,%s" % [lk.hull, lk.stripe, lk.sail, lk.flag]


## Đọc bộ lựa chọn từ chuỗi phe ("player" trần = bộ đang dùng trong Game).
static func look_of(fac: String) -> Dictionary:
	if not fac.contains("~"):
		return clean(Game.paint)
	var parts := fac.get_slice("~", 1).split(",")
	var d := {}
	for i in mini(parts.size(), SLOTS.size()):
		d[SLOTS[i]] = parts[i]
	return clean(d)


## Một điểm ảnh của cờ riêng (W×H = 96×64). null = dùng cờ mặc định của người chơi.
static func flag_pixel(id: String, x: int, y: int, W: int, H: int) -> Variant:
	var p := Vector2(x, y)
	var ivory := Color(0.93, 0.90, 0.80)
	var gold := Color(0.86, 0.66, 0.20)
	match id:
		"song_kiem":
			# Hai thanh kiếm bắt chéo trên nền lam sẫm, viền vàng.
			if x < 2 or x > W - 3 or y < 2 or y > H - 3:
				return gold
			for sw: Array in [[Vector2(20, 56), Vector2(74, 9)], [Vector2(76, 56), Vector2(22, 9)]]:
				var h: Vector2 = sw[0]
				var t: Vector2 = sw[1]
				var dir := (t - h).normalized()
				var nrm := Vector2(-dir.y, dir.x)
				var rel := p - h
				var along := rel.dot(dir)
				var side := absf(rel.dot(nrm))
				var ln := (t - h).length()
				var guard := ln * 0.2
				if p.distance_to(h) < 3.0:
					return gold
				if along > 0.0 and along < guard and side < 1.6:
					return Color(0.48, 0.30, 0.14)
				if absf(along - guard) < 1.4 and side < 6.5:
					return gold
				if along > guard and along < ln and side < lerpf(2.6, 0.5, (along - guard) / (ln - guard)):
					return Color(0.84, 0.86, 0.90) if rel.dot(nrm) > 0.0 else Color(0.66, 0.69, 0.74)
			return Color(0.07, 0.13, 0.24)
		"mo_neo":
			# Mỏ neo trắng trên nền xanh lục lam.
			var bg := Color(0.05, 0.34, 0.38)
			var white := Color(0.94, 0.94, 0.90)
			if absf(p.distance_to(Vector2(48, 13)) - 4.5) < 1.7:
				return white
			if absf(x - 48.0) < 2.2 and y >= 17 and y <= 50:
				return white
			if absf(y - 22.5) < 1.8 and absf(x - 48.0) < 11.0:
				return white
			var d := p.distance_to(Vector2(48, 33))
			if absf(d - 17.0) < 2.0 and y > 36:
				return white
			for c: Vector2 in [Vector2(31.5, 38.0), Vector2(64.5, 38.0)]:
				var q := p - c
				if q.y > -6.0 and q.y < 2.0 and absf(q.x) < (q.y + 6.0) * 0.55:
					return white
			return bg
		"binh_minh":
			# Mặt trời mọc trên biển: trời cam, tia nắng, mặt biển lam có gợn trắng.
			if y >= 44:
				if absf(y - (50.0 + 1.6 * sin(x * 0.35))) < 1.0 or absf(y - (57.0 + 1.6 * sin(x * 0.35 + 1.7))) < 1.0:
					return Color(0.90, 0.92, 0.95)
				return Color(0.09, 0.22, 0.46)
			var c0 := Vector2(48, 44)
			var r := p.distance_to(c0)
			if r < 15.0:
				return Color(0.99, 0.93, 0.66)
			var ang := (p - c0).angle()
			if r > 18.0 and int(floor((ang + PI) / (PI / 9.0))) % 2 == 0:
				return Color(0.98, 0.74, 0.30)
			return Color(0.92, 0.48, 0.16).lerp(Color(0.96, 0.62, 0.22), float(y) / 44.0)
		"ba_song":
			# Ba lớp sóng bạc trên nền lam biển, mép trên dưới vàng.
			if y < 3 or y > H - 4:
				return gold
			for k in 3:
				var y0 := 17.0 + k * 15.0
				var wy := y0 + 4.5 * sin(x * 0.24 + k * 1.3)
				if absf(y - wy) < 2.1:
					return Color(0.92, 0.94, 0.96)
				if absf(y - wy - 4.0) < 0.9:
					return Color(0.55, 0.70, 0.86)
			return Color(0.08, 0.22, 0.48)
		"qua_den":
			# Con quạ đen sải cánh trên nền ngà, viền đỏ sẫm.
			if x < 4 or x > W - 5 or y < 4 or y > H - 5:
				return Color(0.45, 0.07, 0.06)
			var black := Color(0.05, 0.05, 0.06)
			if p.distance_to(Vector2(65, 27)) < 1.2:
				return ivory
			if p.distance_to(Vector2(64, 28)) < 5.5:
				return black
			# Mỏ: tam giác nhọn về phía trước.
			var bq := p - Vector2(68, 27)
			if bq.x > 0.0 and bq.x < 10.0 and absf(bq.y - bq.x * 0.25) < (10.0 - bq.x) * 0.22:
				return black
			# Thân: elip nghiêng.
			var b := (p - Vector2(49, 35)).rotated(-0.25)
			if (b.x * b.x) / (15.0 * 15.0) + (b.y * b.y) / (6.5 * 6.5) < 1.0:
				return black
			# Cánh: elip dài vươn lên phía sau, mép có răng lông.
			var w := (p - Vector2(40, 22)).rotated(0.55)
			var feather := 1.0 + 0.18 * sin(w.x * 1.1)
			if (w.x * w.x) / (20.0 * 20.0) + (w.y * w.y) / (5.0 * 5.0 * feather) < 1.0:
				return black
			# Đuôi: hình quạt sau thân.
			var tq := p - Vector2(36, 39)
			if tq.x < 0.0 and tq.x > -13.0 and absf(tq.y - tq.x * -0.35) < -tq.x * 0.4 + 1.0:
				return black
			return ivory
		"la_ban":
			# Hoa la bàn tám cánh trong vòng tròn vàng, nền đỏ thẫm.
			var c := Vector2(48, 32)
			var v := p - c
			var r := v.length()
			if absf(r - 25.0) < 1.3:
				return gold
			var a := v.angle()
			var g := absf(fposmod(a, PI * 0.5) - PI * 0.25) / (PI * 0.25)
			var g2 := absf(fposmod(a + PI * 0.25, PI * 0.5) - PI * 0.25) / (PI * 0.25)
			if r < 2.0:
				return Color(0.48, 0.06, 0.08)
			if r < 3.0 + 22.0 * pow(g, 4.0):
				# Cánh dài: một nửa sáng, một nửa tối cho ra khối.
				return ivory if fposmod(a, PI * 0.5) < PI * 0.25 else Color(0.74, 0.70, 0.60)
			if r < 3.0 + 12.0 * pow(g2, 4.0):
				return gold
			return Color(0.48, 0.06, 0.08)
	return null
