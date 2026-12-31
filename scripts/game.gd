extends Node
## Trạng thái người chơi, danh mục thuyền và lưu game. (autoload: Game)

signal gold_changed(value: int)
signal toast(text: String)
signal ship_changed

const TITLE := "Gió Mặn"        # no-tr  tên game: màn vào, tên cửa sổ
const SLOTS := 3
var slot := 1                    # ô lưu đang dùng (1..3); ô 1 dùng file save.json cũ


## Đường dẫn file lưu của ô n (mặc định: ô đang dùng).
func save_path(n := -1) -> String:
	var k := slot if n < 1 else n
	return "user://save.json" if k == 1 else "user://save%d.json" % k


## Tóm tắt một ô lưu cho màn hình chọn hành trình: {} nếu trống.
func slot_summary(n: int) -> Dictionary:
	var p := save_path(n)
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	var dd: Dictionary = d
	return {
		"gold": int(dd.get("gold", 0)), "ship": tr(str(spec(str(dd.get("current", "thuyen_chai")))["name"])),
		"islands": (dd.get("discovered", []) as Array).size(), "day": int(dd.get("day_count", 0)) + 1,
		"time": FileAccess.get_modified_time(p),
	}


## Chuyển sang ô n: nạp hành trình trong đó (trống thì bắt đầu mới).
func use_slot(n: int) -> void:
	slot = clampi(n, 1, SLOTS)
	reset()
	load_game()
	var cf := ConfigFile.new()
	cf.load("user://settings.cfg")
	cf.set_value("game", "slot", slot)
	cf.save("user://settings.cfg")


func delete_slot(n: int) -> void:
	var p := save_path(n)
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
const BALL_SPEED := 95.0
const BALL_GRAV := 14.0
## Hải đồ là một hình chữ nhật (24/12: trước là hình tròn bán kính 13,5 km; giữ tâm nên đảo và save cũ không xê dịch,
## chỉ nới thêm hai phía đông, tây). WORLD_RADIUS = nửa cạnh ngắn.
## AF5 (26/12): nới thêm 4 km về phía ĐÔNG cho các đảo lớn (mép tây, bắc, nam giữ nguyên: tâm dời 2 km sang đông).
const WORLD_HALF := Vector2(19500.0, 13500.0)
const WORLD_RADIUS := 13500.0
const WORLD_CENTER := Vector3(2400.0, 0.0, -400.0)


## "Độ xa mép": > WORLD_RADIUS - m nghĩa là điểm p cách mép hải đồ chưa tới m mét (hoặc đã ra ngoài).
func edge_dist(p: Vector3) -> float:
	return maxf(absf(p.x - WORLD_CENTER.x) - (WORLD_HALF.x - WORLD_HALF.y), absf(p.z - WORLD_CENTER.z))


## Kéo điểm p vào trong hải đồ, cách mép ít nhất margin.
func clamp_world(p: Vector3, margin := 0.0) -> Vector3:
	return Vector3(clampf(p.x, WORLD_CENTER.x - WORLD_HALF.x + margin, WORLD_CENTER.x + WORLD_HALF.x - margin), p.y,
		clampf(p.z, WORLD_CENTER.z - WORLD_HALF.y + margin, WORLD_CENTER.z + WORLD_HALF.y - margin))


## Điểm ngẫu nhiên đều trong hải đồ, cách mép ít nhất margin.
func random_point(margin: float, rng: RandomNumberGenerator = null) -> Vector3:
	var u := (rng.randf() if rng != null else randf()) * 2.0 - 1.0
	var v := (rng.randf() if rng != null else randf()) * 2.0 - 1.0
	return WORLD_CENTER + Vector3(u * (WORLD_HALF.x - margin), 0.0, v * (WORLD_HALF.y - margin))

## Danh mục thuyền. Kích thước tính bằng mét, tốc độ m/s, turn = độ/giây.
const SHIPS := [
	{
		"id": "thuyen_chai", "name": "Thuyền Chài", "cls": "Sloop · 1 cột buồm", "price": 0,
		"length": 18.0, "beam": 6.0, "draft": 2.0, "freeboard": 3.2, "decks": 1, "masts": 1, "guns": 2,
		"hp": 130.0, "speed": 15.0, "turn": 40.0, "reload": 4.0, "dmg": 10.0,
		"hull": Color(0.33, 0.22, 0.13), "stripe": Color(0.78, 0.62, 0.25), "sail": Color(0.93, 0.90, 0.80),
		"desc": "Nhỏ, rẻ, xoay trở nhanh. Đủ để bắt đầu.",
	},
	{
		"id": "en_bien", "name": "Én Biển", "cls": "Schooner · 2 cột buồm", "price": 1800,
		"length": 25.0, "beam": 6.8, "draft": 2.2, "freeboard": 3.3, "decks": 1, "masts": 2, "guns": 3,
		"hp": 180.0, "speed": 19.5, "turn": 38.0, "reload": 4.0, "dmg": 10.0,
		"hull": Color(0.16, 0.24, 0.30), "stripe": Color(0.86, 0.84, 0.78), "sail": Color(0.95, 0.94, 0.90),
		"desc": "Buồm dọc, chạy ngược gió giỏi. Vỏ mỏng, đánh rồi chạy.",
	},
	{
		"id": "hai_yen", "name": "Hải Yến", "cls": "Lugger · 2 cột buồm", "price": 3200,
		"length": 26.0, "beam": 7.2, "draft": 2.4, "freeboard": 3.4, "decks": 1, "masts": 2, "guns": 4,
		"hp": 230.0, "speed": 20.5, "turn": 36.0, "reload": 3.8, "dmg": 10.0,
		"hull": Color(0.38, 0.30, 0.20), "stripe": Color(0.18, 0.32, 0.28), "sail": Color(0.90, 0.80, 0.62),
		"desc": "Lướt nhanh hơn Én Biển, thêm hai khẩu pháo mỗi mạn.",
	},
	{
		"id": "song_bac", "name": "Sóng Bạc", "cls": "Brig · 2 cột buồm", "price": 5000,
		"length": 32.0, "beam": 8.8, "draft": 3.2, "freeboard": 4.0, "decks": 2, "masts": 2, "guns": 5,
		"hp": 300.0, "speed": 17.0, "turn": 30.0, "reload": 4.5, "dmg": 11.0,
		"hull": Color(0.12, 0.11, 0.10), "stripe": Color(0.80, 0.66, 0.22), "sail": Color(0.92, 0.89, 0.78),
		"desc": "Cân bằng giữa hoả lực và tốc độ.",
	},
	{
		"id": "manh_ho", "name": "Mãnh Hổ", "cls": "Corvette · 3 cột buồm", "price": 11000,
		"length": 38.0, "beam": 10.0, "draft": 3.6, "freeboard": 4.6, "decks": 2, "masts": 3, "guns": 7,
		"hp": 420.0, "speed": 18.0, "turn": 27.0, "reload": 4.5, "dmg": 12.0,
		"hull": Color(0.30, 0.12, 0.08), "stripe": Color(0.90, 0.80, 0.55), "sail": Color(0.94, 0.90, 0.80),
		"desc": "Tàu săn mồi: ba cột buồm, mười bốn khẩu pháo.",
	},
	{
		"id": "bao_tap", "name": "Bão Táp", "cls": "Corvette nhẹ · 3 cột buồm", "price": 16000,
		"length": 42.0, "beam": 10.4, "draft": 3.8, "freeboard": 5.0, "decks": 2, "masts": 3, "guns": 8,
		"hp": 500.0, "speed": 19.5, "turn": 26.0, "reload": 4.3, "dmg": 12.0,
		"hull": Color(0.20, 0.20, 0.24), "stripe": Color(0.70, 0.16, 0.12), "sail": Color(0.96, 0.95, 0.92),
		"desc": "Ba cột buồm mà vẫn nhanh như tàu nhỏ. Hợp người thích đuổi bắt.",
	},
	{
		"id": "than_phong", "name": "Thần Phong", "cls": "Frigate · 3 cột buồm", "price": 22000,
		"length": 48.0, "beam": 11.8, "draft": 4.6, "freeboard": 6.0, "decks": 3, "masts": 3, "guns": 10,
		"hp": 620.0, "speed": 17.5, "turn": 23.0, "reload": 5.0, "dmg": 12.0,
		"hull": Color(0.10, 0.10, 0.11), "stripe": Color(0.85, 0.74, 0.30), "sail": Color(0.95, 0.93, 0.86),
		"desc": "Chiến hạm hai tầng pháo. Ít đối thủ dám đấu mạn.",
	},
	{
		"id": "hoang_long", "name": "Hoàng Long", "cls": "Galleon · chiến hạm lớn", "price": 48000,
		"length": 54.0, "beam": 14.0, "draft": 5.4, "freeboard": 7.0, "decks": 3, "masts": 3, "guns": 14,
		"hp": 1000.0, "speed": 13.5, "turn": 17.0, "reload": 5.5, "dmg": 13.0,
		"hull": Color(0.24, 0.10, 0.07), "stripe": Color(0.88, 0.70, 0.18), "sail": Color(0.96, 0.92, 0.78),
		"desc": "Pháo đài nổi. Chậm, nhưng một loạt đạn là xong chuyện.",
	},
	{
		"id": "long_vuong", "name": "Long Vương", "cls": "Thuyền chiến ba tầng pháo", "price": 90000,
		"length": 64.0, "beam": 16.0, "draft": 6.0, "freeboard": 8.5, "decks": 4, "masts": 3, "guns": 18,
		"hp": 1500.0, "speed": 12.5, "turn": 14.0, "reload": 5.5, "dmg": 14.0,
		"hull": Color(0.08, 0.08, 0.10), "stripe": Color(0.92, 0.78, 0.30), "sail": Color(0.97, 0.94, 0.84),
		"desc": "Ba mươi sáu khẩu pháo. Ai thấy cờ của nó là tự hạ buồm.",
	},
	# ---- AL1: tàu thêm sau, luôn nối ở CUỐI bảng: hạm đội, hợp đồng, phá hoại trong save cũ nhớ tàu bằng số thứ tự.
	# grade = ngang cỡ tàu nào trong chín tàu đầu (0..8): chọn địch, chiến lợi phẩm, kho... tính theo cỡ này (grade_of).
	# sea_only = xưởng không bán, chỉ gặp trên biển. form = dáng thân (ShipBuilder.profile), rig = cách dựng cột và buồm.
	{
		"id": "cat_song", "name": "Cắt Sóng", "cls": "Cutter · 1 cột buồm", "price": 2600, "grade": 1,
		"length": 22.0, "beam": 7.0, "draft": 2.8, "freeboard": 3.25, "decks": 1, "masts": 1, "guns": 3,
		"hp": 170.0, "speed": 22.5, "turn": 42.0, "reload": 3.8, "dmg": 10.0, "rig": "cutter",
		"form": {"bluff": 0.86, "sf": 0.20, "sa": 0.12, "sw": 0.70, "qs": 0.78, "qh": 0.55, "rb": 0.6, "rs": 1.1, "sprit": 1.75},
		"hull": Color(0.13, 0.13, 0.14), "stripe": Color(0.74, 0.62, 0.36), "sail": Color(0.94, 0.92, 0.86),
		"desc": "Tàu hải quan: một cột, cánh buồm khổng lồ, nhanh nhất biển. Nhỏ quá, không chở nổi xuồng.",
	},
	{
		"id": "sam_dem", "name": "Sấm Đêm", "cls": "Ketch chở súng cối · 2 cột buồm", "price": 7500, "grade": 3,
		"length": 30.5, "beam": 9.0, "draft": 3.3, "freeboard": 4.0, "decks": 2, "masts": 2, "guns": 4,
		"hp": 360.0, "speed": 15.5, "turn": 28.0, "reload": 4.6, "dmg": 11.0, "rig": "ketch", "mortar": 1,
		"form": {"bluff": 0.52, "fore": 0.30, "sf": 0.17, "sa": 0.20, "sw": 0.74, "fe": -1.0, "fh": 0.0, "qs": 0.74, "qh": 1.3, "tum": 0.05},
		"hull": Color(0.20, 0.17, 0.14), "stripe": Color(0.60, 0.24, 0.14), "sail": Color(0.88, 0.84, 0.74),
		"desc": "Boong mũi bỏ trống để đặt súng cối, đóng sẵn từ xưởng. Đi chậm, nhưng pháo đài nào cũng ngán.",
	},
	{
		"id": "dieu_hau", "name": "Diều Hâu", "cls": "Brigantine · 2 cột buồm", "price": 8500, "grade": 3,
		"length": 34.5, "beam": 8.8, "draft": 3.2, "freeboard": 4.1, "decks": 2, "masts": 2, "guns": 6,
		"hp": 340.0, "speed": 19.0, "turn": 31.0, "reload": 4.4, "dmg": 11.0, "rig": "brigantine",
		"form": {"bluff": 0.80, "sf": 0.22, "sa": 0.16, "sw": 0.70, "qh": 1.2, "fh": 0.7, "sprit": 1.2},
		"hull": Color(0.26, 0.17, 0.10), "stripe": Color(0.80, 0.74, 0.58), "sail": Color(0.93, 0.89, 0.78),
		"desc": "Cột trước buồm vuông, cột sau buồm dọc: chạy ngược gió giỏi, rượt ai cũng kịp.",
	},
	{
		"id": "hai_thuong", "name": "Hải Thương", "cls": "Fluyt · tàu buôn bụng phệ", "price": 9500, "grade": 4,
		"length": 36.5, "beam": 11.4, "draft": 4.2, "freeboard": 4.6, "decks": 2, "masts": 3, "guns": 3,
		"hp": 480.0, "speed": 14.0, "turn": 21.0, "reload": 5.0, "dmg": 11.0, "rig": "fluyt", "cargo": 160,
		"form": {"bluff": 0.36, "fore": 0.24, "sf": 0.20, "sa": 0.34, "sw": 0.66, "tum": 0.20, "qs": 0.74, "qh": 1.7, "fh": 0.8, "rb": 0.9, "rs": 1.0, "sprit": 1.05},
		"hull": Color(0.40, 0.28, 0.17), "stripe": Color(0.34, 0.42, 0.34), "sail": Color(0.90, 0.85, 0.72),
		"desc": "Mạn phình như quả lê, hầm chứa thêm 160 món hàng. Ít pháo, nên đi có bạn.",
	},
	{
		"id": "mui_lao", "name": "Mũi Lao", "cls": "Xebec · 3 cột buồm tam giác", "price": 14000, "grade": 4,
		"length": 39.0, "beam": 9.0, "draft": 3.0, "freeboard": 4.0, "decks": 2, "masts": 3, "guns": 7,
		"hp": 380.0, "speed": 20.5, "turn": 32.0, "reload": 4.2, "dmg": 11.0, "rig": "xebec", "oars": 9,
		"form": {"bluff": 0.70, "fore": 0.42, "sf": 0.26, "sa": 0.22, "sw": 0.62, "fe": -1.0, "fh": 0.0, "qs": 0.76, "qh": 1.1, "rb": 4.2, "rs": 3.6, "sprit": 0.62},
		"hull": Color(0.34, 0.20, 0.11), "stripe": Color(0.70, 0.30, 0.16), "sail": Color(0.92, 0.86, 0.72),
		"desc": "Thân thon, ba buồm tam giác lớn. Đi nửa buồm thì ra chèo cho nhanh. Lắm pháo, nhưng vỏ mỏng.",
	},
	{
		"id": "kinh_ngu", "name": "Kình Ngư", "cls": "Tàu săn cá voi · 3 cột buồm", "price": 9000, "grade": 3, "sea_only": true,
		"length": 35.5, "beam": 9.9, "draft": 3.8, "freeboard": 4.7, "decks": 2, "masts": 3, "guns": 2,
		"hp": 440.0, "speed": 13.5, "turn": 22.0, "reload": 5.0, "dmg": 10.0, "rig": "bark", "whaler": true,
		"form": {"bluff": 0.42, "fore": 0.27, "sf": 0.16, "sa": 0.12, "sw": 0.80, "tum": 0.06, "qh": 0.9, "fh": 0.7, "rb": 1.1, "rs": 0.8, "sprit": 1.0},
		"hull": Color(0.11, 0.11, 0.11), "stripe": Color(0.78, 0.75, 0.66), "sail": Color(0.84, 0.79, 0.68),
		"desc": "Lò nấu mỡ xây ngay trên boong, xuồng săn gác trên giàn. Cả tàu ám khói và mùi dầu cá.",
	},
	{
		"id": "duoc_troi", "name": "Đuốc Trôi", "cls": "Tàu hoả công · 2 cột buồm", "price": 1500, "grade": 2, "sea_only": true, "fireship": true,
		"length": 28.0, "beam": 7.8, "draft": 2.9, "freeboard": 3.6, "decks": 1, "masts": 2, "guns": 2,
		"hp": 190.0, "speed": 21.5, "turn": 36.0, "reload": 5.0, "dmg": 10.0, "rig": "snow",
		"form": {"bluff": 0.62, "sf": 0.19, "sa": 0.22, "sw": 0.72, "qh": 1.1},
		"hull": Color(0.12, 0.10, 0.09), "stripe": Color(0.30, 0.16, 0.10), "sail": Color(0.50, 0.44, 0.36),
		"desc": "Tàu cũ nhồi nhựa thông và thuốc súng, lao thẳng vào đối thủ rồi nổ. Bắn chìm nó từ xa.",
	},
	{
		"id": "dong_an", "name": "Đông Ấn", "cls": "Tàu buôn viễn dương · 3 cột buồm", "price": 34000, "grade": 6, "sea_only": true,
		"length": 52.5, "beam": 13.8, "draft": 5.4, "freeboard": 6.5, "decks": 3, "masts": 3, "guns": 10,
		"hp": 900.0, "speed": 14.0, "turn": 17.0, "reload": 5.5, "dmg": 12.0, "rig": "ship", "loot": 1.2, "gallery": 2,
		"form": {"bluff": 0.46, "fore": 0.30, "sf": 0.19, "sa": 0.27, "sw": 0.72, "tum": 0.11, "qs": 0.70, "qh": 2.4, "fh": 1.1, "sprit": 1.05},
		"hull": Color(0.36, 0.25, 0.15), "stripe": Color(0.80, 0.68, 0.38), "sail": Color(0.94, 0.91, 0.82),
		"desc": "Chở trà, lụa, hạt tiêu nửa vòng trái đất. Thân to, pháo thật, hầm đầy hàng quý.",
	},
	{
		"id": "kho_vang", "name": "Kho Vàng", "cls": "Galleon chở kho báu · 4 cột buồm", "price": 60000, "grade": 7, "sea_only": true,
		"length": 50.5, "beam": 14.4, "draft": 5.5, "freeboard": 6.8, "decks": 3, "masts": 4, "guns": 12,
		"hp": 980.0, "speed": 12.5, "turn": 15.0, "reload": 5.8, "dmg": 13.0, "rig": "galleon", "loot": 1.6, "escorts": 2, "gallery": 2,
		"form": {"bluff": 0.44, "fore": 0.28, "sf": 0.26, "sa": 0.44, "sw": 0.62, "tum": 0.17, "qs": 0.66, "qh": 2.6, "fe": 0.17, "fh": 1.9, "rb": 3.0, "rs": 2.6, "beak": 1.5, "sprit": 0.95},
		"hull": Color(0.33, 0.19, 0.10), "stripe": Color(0.66, 0.46, 0.16), "sail": Color(0.93, 0.87, 0.72),
		"desc": "Lầu đuôi cao như toà nhà, bốn cột buồm, hầm chất vàng của cả một thuộc địa. Không bao giờ đi một mình.",
	},
	{
		"id": "thanh_tri", "name": "Thành Trì", "cls": "Thuyền chiến hai tầng pháo", "price": 80000, "grade": 8, "sea_only": true,
		"length": 60.0, "beam": 15.6, "draft": 5.9, "freeboard": 8.2, "decks": 4, "masts": 3, "guns": 16,
		"hp": 1350.0, "speed": 13.0, "turn": 14.5, "reload": 5.3, "dmg": 14.0, "rig": "line", "gallery": 2,
		"form": {"bluff": 0.50, "fore": 0.32, "sf": 0.13, "sa": 0.19, "sw": 0.74, "tum": 0.12, "qh": 2.0, "fh": 0.9, "sprit": 1.05},
		"hull": Color(0.10, 0.10, 0.11), "stripe": Color(0.84, 0.72, 0.42), "sail": Color(0.95, 0.94, 0.89),
		"desc": "Hai dải pháo sơn vàng chạy suốt mạn. Xương sống của hạm đội hoàng gia.",
	},
	# ---- AT4.5: lớn hơn Long Vương.
	{
		"id": "vien_duong", "name": "Viễn Dương", "cls": "Tàu buôn vũ trang khổng lồ · 4 cột buồm", "price": 75000, "grade": 8, "sea_only": true,
		"length": 69.0, "beam": 17.6, "draft": 6.6, "freeboard": 8.4, "decks": 4, "masts": 4, "guns": 13,
		"hp": 1450.0, "speed": 12.0, "turn": 13.0, "reload": 5.8, "dmg": 13.0, "rig": "ship", "loot": 1.7, "escorts": 1, "gallery": 2,
		"form": {"bluff": 0.44, "fore": 0.29, "sf": 0.16, "sa": 0.24, "sw": 0.72, "tum": 0.12, "qs": 0.71, "qh": 2.3, "fh": 1.1, "sprit": 1.0},
		"hull": Color(0.32, 0.21, 0.12), "stripe": Color(0.72, 0.66, 0.50), "sail": Color(0.93, 0.90, 0.80),
		"desc": "Bốn cột buồm, bốn tầng hầm hàng. Một chuyến của nó bằng cả năm buôn bán của một cảng nhỏ.",
	},
	{
		"id": "hai_de", "name": "Hải Đế", "cls": "Chiến hạm hạng nhất · ba tầng pháo", "price": 150000, "grade": 8,
		"length": 74.0, "beam": 18.6, "draft": 6.8, "freeboard": 9.6, "decks": 4, "masts": 3, "guns": 22,
		"hp": 1950.0, "speed": 12.0, "turn": 12.5, "reload": 5.5, "dmg": 14.0, "rig": "line", "gallery": 3,
		"form": {"bluff": 0.50, "fore": 0.32, "sf": 0.13, "sa": 0.20, "sw": 0.73, "tum": 0.13, "qh": 2.2, "fh": 1.0, "sprit": 1.05},
		"hull": Color(0.11, 0.10, 0.09), "stripe": Color(0.82, 0.60, 0.22), "sail": Color(0.96, 0.94, 0.88),
		"desc": "Bốn mươi bốn khẩu pháo. Mỗi nước chỉ đóng nổi vài chiếc, và chiếc nào cũng mang cờ đô đốc.",
	},
	{
		"id": "ngai_bien", "name": "Ngai Biển", "cls": "Chiến hạm bốn tầng pháo · 4 cột buồm", "price": 260000, "grade": 8,
		"length": 85.0, "beam": 21.0, "draft": 7.6, "freeboard": 11.6, "decks": 5, "masts": 4, "guns": 28,
		"hp": 2600.0, "speed": 11.0, "turn": 11.0, "reload": 5.8, "dmg": 14.5, "rig": "line", "gallery": 3,
		"form": {"bluff": 0.48, "fore": 0.31, "sf": 0.12, "sa": 0.20, "sw": 0.73, "tum": 0.14, "qh": 2.4, "fh": 1.1, "beak": 1.2, "sprit": 1.0},
		"hull": Color(0.26, 0.09, 0.07), "stripe": Color(0.90, 0.78, 0.44), "sail": Color(0.97, 0.95, 0.90),
		"desc": "Năm mươi sáu khẩu pháo trên bốn tầng. Không có con tàu nào lớn hơn trên vùng biển này.",
	},
]

## Cỡ lớn nhất (Long Vương). Mọi phép tính theo cỡ kẹp ở đây, không theo Game.SHIPS.size().
const TOP_TIER := 8

## Tàu dài từ chừng này (m) mới chở được xuồng (đặt trên giá giữa boong). Thuyền Chài (18 m) không chở nổi.
const BOAT_MIN_LENGTH := 25.0


static func carries_boat(spec: Dictionary) -> bool:
	return float(spec.get("length", 0.0)) >= BOAT_MIN_LENGTH


## Xuồng của một con tàu: {count: số chiếc, seats: chỗ mỗi chiếc (tính cả người chơi), scale: cỡ so với
## Whaleboat (bề ngang, cao, dài)}. count = 0: tàu nhỏ quá, muốn lên bờ phải bơi.
static func boats(spec: Dictionary) -> Dictionary:
	var L := float(spec.get("length", 0.0))
	if L < BOAT_MIN_LENGTH:
		return {"count": 0, "seats": 0, "scale": Vector3.ZERO}
	if L < 29.0:
		return {"count": 1, "seats": 4, "scale": Vector3(0.527, 0.62, 0.62)}
	if L < 40.0:
		return {"count": 1, "seats": 6, "scale": Vector3(0.65, 0.72, 0.72)}
	return {"count": 2 if L >= 50.0 else 1, "seats": 7, "scale": Vector3(0.85, 0.85, 0.85)}


var gold := 600
var owned: Array = ["thuyen_chai"]
var current := "thuyen_chai"
var hp_frac := 1.0
var sail_tear := 0.0             # buồm tàu đang dùng rách bao nhiêu 0..1 (scripts/ship_damage.gd)
var guns_broken: Array = []      # pháo hỏng của tàu đang dùng, dạng mạn:khẩu (vd 0:3)
var gun_fix: Dictionary = {}     # việc sửa dở từng khẩu, khoá mạn:khẩu -> {prog, paid}
var chests_opened: Array = []
var places: Array = []        # nơi bên đường đã ghé và đồ đã nhặt ở đó (scripts/waysides.gd)
var last_port := 0
var mate_order := "danh"          # AT3.3: thuyền phó cầm lái mà gặp địch: "danh" = đánh trên đường đi, "ne" = tránh từ xa
var exit_port := -1              # cảng gần chỗ đang đứng nhất: thoát game rồi vào lại thì ra ở đây (AT2.10)
var sunk_count := 0
var wanted: Dictionary = {}      # AQ2: mức truy nã 0..4 ở từng nước (id trong Nations.NATIONS)
var wanted_at := ""              # đang ở vùng của nước nào ("" = biển xa); scripts/bounty.gd cập nhật, không lưu
## Một con số cho chỗ gọi cũ. Đọc: mức ở nước tại chỗ, giữa biển xa thì mức cao nhất. Ghi: đặt mọi nước bằng nhau.
## Tăng / giảm lúc chơi thì dùng world._add_notoriety(...) và ease_wanted(...) để chỉ đụng tới một nước.
var notoriety: float:
	get:
		return wanted_by(wanted_at)
	set(v):
		for n: String in Nations.NATIONS:
			wanted[n] = clampf(v, 0.0, 4.0)
var forts: Array = []            # id các pháo đài đã chiếm (scripts/fort.gd)
var res: Dictionary = {}         # tài nguyên trong kho tàu: go, sat, vai, duong, rum (xem scripts/economy.gd)
var ship_upgrades: Dictionary = {}   # id tàu -> {nâng cấp: cấp}; mỗi chiếc nâng riêng
var upgrades: Dictionary:             # cấp nâng cấp của tàu đang lái
	get:
		return ship_upgrades.get_or_add(current, {})
	set(v):
		ship_upgrades[current] = v
var gear: Dictionary = {}        # cấp trang bị nhân vật
var hints: Array = []            # các gợi ý lần đầu đã hiện (id)
var day_count := 0               # số ngày đã trôi qua trong game (giá chợ đổi theo ngày)
var discovered: Array = []
var viewpoints: Array = []
var sighted: Array = []          # AN5: đảo mới nhìn thấy từ trên cao: có tên trên hải đồ, chưa ghé nên chưa đi nhanh tới được
var wrecks: Array = []
## Lịch giả định: hành trình bắt đầu 1/3/1716, lúc hải tặc và hải quân hoàng gia đều đang thịnh.
const START_DATE := [1, 3, 1716]


func date_text(days := -1) -> String:
	var d: int = START_DATE[0] + (day_count if days < 0 else days)
	var m: int = START_DATE[1]
	var y: int = START_DATE[2]
	while true:
		var leap := y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)
		var len: int = [31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1]
		if d <= len:
			break
		d -= len
		m += 1
		if m > 12:
			m = 1
			y += 1
	return tr("Ngày %d tháng %d năm %d") % [d, m, y]


var day_time := 9.0              # giờ trong ngày (0..24), do scripts/daynight.gd cập nhật
var sleep_ready := 0.0           # giờ tuyệt đối (day_count * 24 + day_time) từ lúc đó mới ngủ được (scripts/rest.gd)
var quests: Dictionary = {}      # tiến độ nhiệm vụ, do scripts/quests.gd quản lý
var weather: Dictionary = {}     # trạng thái thời tiết {state, t}, do scripts/weather.gd quản lý
var crew: Array = []             # thuỷ thủ của mình, mỗi người một bản ghi {id, name} (scripts/crew.gd)
var crew_seq := 0                # mã thuỷ thủ kế tiếp
var crew_fill := true            # chơi mới / save cũ chưa có thuỷ thủ: lần dựng tàu đầu tiên tặng đủ người
var crew_boost := false          # đã tặng phần 30% thuỷ thủ tăng thêm chưa
var prisoners: Array = []        # tù binh trong buồng giam, mỗi người {id, name}
var morale := 75.0               # nhuệ khí thuỷ thủ mình 0..100
var arms_owned: Array = ["kiem_cong", "dao", "sung_ngan"]   # vũ khí đã có (id trong Weapons)
var kit := {"bang": 3}  # đồ hồi máu + đồ lén lút đang mang: id -> số lượng (scripts/gadgets.gd)
var kit_tool := ""     # món đang chọn (phím 3)
var melee := "kiem_cong"         # đang mang
var gun := "sung_ngan"
var wear := {"kiem": "hong", "sung": "nguc"}      # chỗ đeo kiếm dài / rìu và súng ngắn (ArmsRig.WEAR)
var mates: Dictionary = {}       # thuyền phó đã chiêu mộ: id -> {lv, star} (scripts/mates.gd)
var shards: Dictionary = {}      # mảnh thuyền phó: id -> số mảnh
var mate := ""                   # đang mang
var fleet: Array = []            # tàu gửi về hạm đội (scripts/fleet.gd)
var legends: Array = []           # chiến hạm huyền thoại đã hạ (scripts/legends.gd)
var map_pieces := 0               # mảnh bản đồ kho báu (scripts/treasure.gd)
var charts := Charts.blank()      # nơi bí mật: manh mối, kho đã đào (scripts/charts.gd)
var fog := ChartFog.new()         # mây che hải đồ (scripts/chart_fog.gd)
var maps_dug := 0
var home: Dictionary = {}         # công trình ở căn cứ (scripts/home.gd)
var paint: Dictionary = {"hull": "goc", "stripe": "goc", "sail": "goc", "flag": "goc"}   # trang trí tàu đang dùng (scripts/paint.gd)
var paint_owned: Array = []       # món trang trí đã mua, dạng "hull:do_tham"
var outfit := "goc"               # trang phục đang mặc (Wardrobe.LIST)
var outfits_owned: Array = []     # trang phục đã mua
var bottles: Array = []           # chai thư đã nhặt (id, scripts/bottles.gd)
var bottle_arcs: Array = []       # bộ thư đã nhận thưởng ("all" = đủ 16)
var bottle_hints: Array = []      # chai đã nghe tin đồn ở quán (khoanh trên hải đồ)
var ruins: Dictionary = {}        # công trình cổ: id -> [cờ] (scripts/ruins.gd)
var frost: Dictionary = {}        # tàu kẹt băng, đền tuyết: id -> [cờ] (scripts/frost.gd)
var north: Dictionary = {}        # trại du mục đã phát hiện: {"seen": [id]} (scripts/north_tribe.gd)
var town: Dictionary = {}         # việc trong toà thị chính, nhà thờ, nhà hội theo ngày (scripts/halls.gd)
var estates: Dictionary = {}      # đồn điền: chìa, cửa kho, hàng đã khuân (scripts/plantation.gd)
var burglary: Dictionary = {}     # nhà đã trộm, cửa đã cạy / phá, bao đồ, que cạy (scripts/burglary.gd)
var tavern: Dictionary = {}       # quán rượu: tiền xúc xắc trong ngày, trận đánh, tin nghe lỏm (scripts/tavern.gd)
var charges := 1                  # thùng thuốc nổ gài tàu đang mang (scripts/powder_keg.gd, tối đa PowderKeg.MAX)
var bullets: Dictionary = {}      # đạn súng tay: loại -> số viên (scripts/bullets.gd)
var bullet_sel: Dictionary = {}   # súng -> loại đạn đang nạp
var ammo: Dictionary = {}         # kho đạn của tàu: loại -> số viên (scripts/ammo.gd); rỗng = chưa cấp kho ban đầu


func _ready() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://settings.cfg") == OK:
		slot = clampi(int(cf.get_value("game", "slot", 1)), 1, SLOTS)
	load_game()


## Về trạng thái ban đầu (chơi mới). Nạp lại script để lấy giá trị mặc định của mọi biến.
func reset() -> void:
	var fresh: Node = (get_script() as Script).new()
	for prop: Dictionary in get_property_list():
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and prop["name"] != "slot":
			set(prop["name"], fresh.get(prop["name"]))
	fresh.free()
	gold_changed.emit(gold)


func spec(id: String) -> Dictionary:
	for s in SHIPS:
		if s["id"] == id:
			return s
	return SHIPS[0]


## Cỡ 0..8 của một loại tàu (sức mạnh, sức chở). Muốn vị trí trong SHIPS thì dùng ship_index().
func tier(id: String) -> int:
	return grade_of(ship_index(id))


## Vị trí trong SHIPS (thứ được lưu ở hạm đội, meta "tier" của tàu máy).
func ship_index(id: String) -> int:
	for i in SHIPS.size():
		if SHIPS[i]["id"] == id:
			return i
	return 0


## Cỡ 0..8 của tàu thứ i trong bảng. Chín tàu đầu trả về chính nó, nên gọi lại trên một cỡ vẫn đúng.
static func grade_of(i: int) -> int:
	i = clampi(i, 0, SHIPS.size() - 1)
	return int((SHIPS[i] as Dictionary).get("grade", i))


## Tàu xưởng có bán, xếp theo giá.
static func shop_ships() -> Array:
	var out: Array = SHIPS.filter(func(s: Dictionary) -> bool: return not bool(s.get("sea_only", false)))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["price"]) < int(b["price"]))
	return out


func current_spec() -> Dictionary:
	return spec(current)


## Số sao truy nã người chơi nhìn thấy (0..4). Mọi nơi dùng chung hàm này.
func wanted_stars() -> int:
	return stars_of(notoriety)


static func stars_of(level: float) -> int:
	return int(ceil(level - 0.25)) if level > 0.25 else 0


## Mức truy nã ở một nước; không phải tên nước ("" = biển xa) thì lấy nước truy nã gắt nhất.
func wanted_by(nat: String) -> float:
	if Nations.NATIONS.has(nat):
		return float(wanted.get(nat, 0.0))
	return float(wanted.get(wanted_most(), 0.0))


## Nước đang truy nã mình gắt nhất.
func wanted_most() -> String:
	var best: String = Nations.NATIONS[0]
	for n: String in Nations.NATIONS:
		if float(wanted.get(n, 0.0)) > float(wanted.get(best, 0.0)):
			best = n
	return best


## Bớt truy nã ở một nước ("" = nước tại chỗ, giữa biển xa thì nước gắt nhất). Trả về mức còn lại.
func ease_wanted(amount: float, nat := "") -> float:
	var n := nat if Nations.NATIONS.has(nat) else (wanted_at if Nations.NATIONS.has(wanted_at) else wanted_most())
	wanted[n] = clampf(float(wanted.get(n, 0.0)) - amount, 0.0, 4.0)
	return float(wanted[n])


func add_gold(amount: int) -> void:
	gold = max(0, gold + amount)
	gold_changed.emit(gold)


## Hiện thông báo. Tự dịch text (an toàn kể cả khi người gọi đã dịch: chữ không có msgid giữ nguyên).
func say(text: String) -> void:
	toast.emit(tr(text))


## Mua thuyền mới hoặc chuyển sang thuyền đã có. Trả về "" nếu được, hoặc lý do.
func buy_or_switch(id: String) -> String:
	var s := spec(id)
	if id == current:
		return tr("Bạn đang dùng thuyền này.")
	if not owned.has(id):
		if bool(s.get("sea_only", false)):
			return tr("Xưởng không đóng loại tàu này.")
		var price: int = s["price"]
		if gold < price:
			return tr("Không đủ vàng (thiếu %d).") % (price - gold)
		add_gold(-price)
		owned.append(id)
	current = id
	hp_frac = 1.0
	sail_tear = 0.0
	guns_broken = []
	gun_fix = {}
	save_game()
	ship_changed.emit()
	return ""


func _int_dict(v: Variant) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for k: Variant in (v as Dictionary):
			out[str(k)] = int((v as Dictionary)[k])
	return out


func repair_cost(max_hp: float) -> int:
	return int(ceil((1.0 - hp_frac) * max_hp * 1.5))


var where := Callable()          # world.nearest_port khi đang trong game


func save_game() -> void:
	if where.is_valid():
		exit_port = int(where.call())
	if OS.get_environment("GM_NOSAVE") != "":
		return
	var f := FileAccess.open(save_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save_data()))


## Toàn bộ dữ liệu của hành trình đang chơi (tách khỏi việc ghi file để kiểm thử soát được cả khi GM_NOSAVE).
func save_data() -> Dictionary:
	return {
		"gold": gold, "owned": owned, "current": current, "hp_frac": hp_frac,
		"chests": chests_opened, "last_port": last_port, "exit_port": exit_port, "mate_order": mate_order, "sunk": sunk_count, "notoriety": wanted_by(""), "wanted": wanted, "forts": forts, "res": res, "ship_upgrades": ship_upgrades, "gear": gear, "day_count": day_count, "hints": hints,
		"discovered": discovered, "viewpoints": viewpoints, "sighted": sighted, "wrecks": wrecks, "day_time": day_time, "quests": quests, "weather": weather,
		"crew": crew, "crew_seq": crew_seq, "prisoners": prisoners, "morale": morale, "crew_boost": crew_boost, "arms": arms_owned, "melee": melee, "gun": gun, "wear": wear, "mates": mates, "shards": shards, "mate": mate, "fleet": fleet, "legends": legends, "map_pieces": map_pieces, "charts": charts, "fog": fog.encode(), "maps_dug": maps_dug, "home": home,
		"paint": paint, "paint_owned": paint_owned, "outfit": outfit, "outfits_owned": outfits_owned,
		"bottles": bottles, "bottle_arcs": bottle_arcs, "bottle_hints": bottle_hints,
		"charges": charges, "ruins": ruins, "frost": frost, "north": north, "town": town, "burglary": burglary, "estates": estates, "tavern": tavern, "kit": kit, "kit_tool": kit_tool,
		"places": places, "sail_tear": sail_tear, "guns_broken": guns_broken, "gun_fix": gun_fix, "sleep_ready": sleep_ready,
		"ammo": Ammo.stock(), "bullets": Bullets.stock(), "bullet_sel": bullet_sel,
	}


func load_game() -> void:
	if OS.get_environment("GM_NOSAVE") != "":
		return
	if not FileAccess.file_exists(save_path()):
		return
	var f := FileAccess.open(save_path(), FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	apply_save(parsed)


## Nạp một hành trình từ dữ liệu đã đọc (save cũ thiếu trường nào thì lấy giá trị hợp lý cho trường đó).
func apply_save(d: Dictionary) -> void:
	gold = int(d.get("gold", gold))
	owned = d.get("owned", owned)
	current = str(d.get("current", current))
	hp_frac = float(d.get("hp_frac", 1.0))
	sail_tear = clampf(float(d.get("sail_tear", 0.0)), 0.0, 1.0)
	guns_broken = []
	gun_fix = {}
	var gfv: Variant = d.get("gun_fix", {})
	if gfv is Dictionary:
		for fk: Variant in (gfv as Dictionary):
			var one_fix: Variant = (gfv as Dictionary)[fk]
			if one_fix is Dictionary:
				gun_fix[str(fk)] = {"prog": float((one_fix as Dictionary).get("prog", 0.0)), "paid": bool((one_fix as Dictionary).get("paid", false))}
	var gbv: Variant = d.get("guns_broken", [])
	if gbv is Array:
		for gk: Variant in (gbv as Array):
			if str(gk).count(":") == 1 and not guns_broken.has(str(gk)):
				guns_broken.append(str(gk))
	chests_opened = d.get("chests", [])
	places = d.get("places", [])
	last_port = int(d.get("last_port", 0))
	exit_port = int(d.get("exit_port", -1))
	mate_order = "ne" if str(d.get("mate_order", "")) == "ne" else "danh"
	sunk_count = int(d.get("sunk", 0))
	notoriety = float(d.get("notoriety", 0.0))      # save cũ chỉ có một con số: nước nào cũng truy nã chừng đó
	var wv: Variant = d.get("wanted", null)
	if wv is Dictionary:
		for wn: String in Nations.NATIONS:
			var one_w: Variant = (wv as Dictionary).get(wn, 0.0)
			wanted[wn] = clampf(float(one_w), 0.0, 4.0) if one_w is float or one_w is int else 0.0
	var fv: Variant = d.get("forts", [])
	forts = fv if fv is Array else []
	for key: String in ["res", "gear"]:
		var v: Variant = d.get(key, {})
		var dd := {}
		if v is Dictionary:
			for k: Variant in (v as Dictionary):
				dd[str(k)] = int((v as Dictionary)[k])
		set(key, dd)
	ship_upgrades = {}
	var su: Variant = d.get("ship_upgrades", null)
	if su is Dictionary:
		for sid: Variant in (su as Dictionary):
			ship_upgrades[str(sid)] = _int_dict((su as Dictionary)[sid])
	else:
		# Save cũ dùng chung một bảng cho mọi tàu: tàu đang có giữ nguyên cấp, tàu mua sau bắt đầu từ 0.
		for sid: Variant in owned:
			ship_upgrades[str(sid)] = _int_dict(d.get("upgrades", {}))
	day_count = int(d.get("day_count", 0))
	var hv: Variant = d.get("hints", [])
	hints = hv if hv is Array else []
	discovered = d.get("discovered", [])
	viewpoints = d.get("viewpoints", [])
	sighted = d.get("sighted", [])
	wrecks = d.get("wrecks", [])
	day_time = float(d.get("day_time", 9.0))
	sleep_ready = float(d.get("sleep_ready", 0.0))   # save cũ không có: ngủ được ngay
	var q: Variant = d.get("quests", {})
	quests = q if q is Dictionary else {}
	var wx: Variant = d.get("weather", {})
	weather = wx if wx is Dictionary else {}
	var cv: Variant = d.get("crew", null)
	crew = cv if cv is Array else []
	crew_fill = not (cv is Array)
	crew_seq = int(d.get("crew_seq", crew.size()))
	var pv: Variant = d.get("prisoners", [])
	prisoners = pv if pv is Array else []
	morale = clampf(float(d.get("morale", 75.0)), 0.0, 100.0)
	crew_boost = bool(d.get("crew_boost", false))
	mates = {}
	var mv: Variant = d.get("mates", {})
	if mv is Dictionary:
		for k: Variant in (mv as Dictionary):
			var one: Dictionary = (mv as Dictionary)[k]
			if Mates.LIST.has(str(k)):
				mates[str(k)] = {"lv": clampi(int(one.get("lv", 1)), 1, Mates.MAX_LEVEL), "star": clampi(int(one.get("star", 1)), 1, Mates.MAX_STAR)}
	shards = {}
	var shv: Variant = d.get("shards", {})
	if shv is Dictionary:
		for k2: Variant in (shv as Dictionary):
			shards[str(k2)] = int((shv as Dictionary)[k2])
	fleet = []
	var fl: Variant = d.get("fleet", [])
	if fl is Array:
		for one_v: Variant in (fl as Array):
			if one_v is Dictionary and fleet.size() < Fleet.MAX_SHIPS + Home.MAX_LEVEL:
				var m := str((one_v as Dictionary).get("mission", ""))
				fleet.append({"tier": int((one_v as Dictionary).get("tier", 0)), "mission": m if Fleet.MISSIONS.has(m) else "", "left": float((one_v as Dictionary).get("left", 0.0))})
	home = {}
	var base_v: Variant = d.get("home", {})
	if base_v is Dictionary:
		for hid: String in Home.ORDER:
			home[hid] = clampi(int((base_v as Dictionary).get(hid, 0)), 0, Home.MAX_LEVEL)
		home["chest"] = maxf(0.0, float((base_v as Dictionary).get("chest", 0.0)))
	paint_owned = []
	var po: Variant = d.get("paint_owned", [])
	if po is Array:
		for one: Variant in (po as Array):
			var k3 := str(one)
			if k3.contains(":") and Paint.SLOTS.has(k3.get_slice(":", 0)) and Paint.table(k3.get_slice(":", 0)).has(k3.get_slice(":", 1)) and not paint_owned.has(k3):
				paint_owned.append(k3)
	paint = Paint.clean(d.get("paint", {}))
	for ps: String in Paint.SLOTS:
		if not Paint.owns(ps, str(paint[ps])):
			paint[ps] = "goc"
	outfits_owned = Wardrobe.clean(d.get("outfits_owned", []))
	outfit = str(d.get("outfit", Wardrobe.START))
	if not Wardrobe.LIST.has(outfit) or not Wardrobe.owns(outfit):
		outfit = Wardrobe.START
	map_pieces = int(d.get("map_pieces", 0))
	charts = Charts.clean(d.get("charts", null), d.get("map_spot", null))
	fog = ChartFog.decode(d.get("fog", null))
	maps_dug = int(d.get("maps_dug", 0))
	for bk: String in ["bottles", "bottle_arcs", "bottle_hints"]:
		var bv: Variant = d.get(bk, [])
		var arr: Array = []
		if bv is Array:
			for x: Variant in (bv as Array):
				if not arr.has(str(x)):
					arr.append(str(x))
		set(bk, arr)
	charges = clampi(int(d.get("charges", 1)), 0, PowderKeg.MAX)
	ruins = Ruins.clean(d.get("ruins", {}))
	frost = Frost.clean_save(d.get("frost", {}))
	north = NorthTribe.clean_save(d.get("north", {}))
	town = Halls.clean_save(d.get("town", {}))
	burglary = Burglary.clean_save(d.get("burglary", {}))
	estates = Plantation.clean_save(d.get("estates", {}))
	tavern = Tavern.clean_save(d.get("tavern", {}))
	kit = {}
	var kv: Variant = d.get("kit", {})
	if kv is Dictionary:
		for k: Variant in (kv as Dictionary):
			if str(k) == Gadgets.PIPE or Gadgets.ITEMS.has(str(k)) or Gadgets.HEALS.has(str(k)):
				kit[str(k)] = clampi(int(kv[k]), 0, 1 if str(k) == Gadgets.PIPE else int(Gadgets.spec(str(k)).max))
	if not kit.has("bang"):
		kit["bang"] = 3     # hành trình cũ chưa có băng: tặng một lần
	kit_tool = str(d.get("kit_tool", ""))
	var lg: Variant = d.get("legends", [])
	legends = lg if lg is Array else []
	mate = str(d.get("mate", ""))
	if not mates.has(mate):
		mate = "" if mates.is_empty() else str(mates.keys()[0])
	var av: Variant = d.get("arms", null)
	if av is Array:
		arms_owned = av
	for base: String in ["kiem_cong", "dao", "sung_ngan"]:
		if not arms_owned.has(base):
			arms_owned.append(base)
	melee = str(d.get("melee", "kiem_cong"))
	gun = str(d.get("gun", "sung_ngan"))
	if not Weapons.MELEE.has(melee) or not arms_owned.has(melee):
		melee = "kiem_cong"
	if not Weapons.GUNS.has(gun) or not arms_owned.has(gun):
		gun = "sung_ngan"
	wear = ArmsRig.clean_wear(d.get("wear", null))
	if not owned.has(current):
		current = "thuyen_chai"
	bullets = Bullets.clean(d.get("bullets", null))      # save cũ chưa có: Bullets.stock() cấp sẵn mỗi khẩu một ít
	var bs: Variant = d.get("bullet_sel", {})
	bullet_sel = bs if bs is Dictionary else {}
	ammo = Ammo.clean(d.get("ammo", null))   # save cũ chưa có đạn: để rỗng, Ammo.stock() cấp kho theo tàu đang dùng
