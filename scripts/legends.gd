class_name Legends
extends RefCounted
## Chiến hạm huyền thoại: ba trùm có hang riêng ở rìa hải đồ, mỗi chiếc một lối đánh, hạ một lần là xong.
## Game.legends = danh sách id đã hạ.

const APPEAR := 1500.0      # lại gần hang chừng này thì nó ra
const LEAVE := 2600.0       # đi xa chừng này thì nó rút (đầy máu trở lại)
## Trùm nào có "appear" thì dùng số riêng: Bạch Cốt để Tháp Mỏm Đá (cốt truyện, cách hang ~1300 m) nằm ngoài (R3).
## gold: thưởng khi hạ (I2: 14k / 20k / 28k -> 8k / 12k / 16k; chiếm được còn nhận thêm chừng đó lần nữa).

const LIST := {
	"bach_cot": {"name": "Bạch Cốt", "style": "ram", "pos": Vector2(-3900, 3200), "tier": 6, "hp": 1.05, "dmg": 1.0, "speed": 1.15,   # no-tr (tên riêng)
		"gold": 8000, "mate": "lao_kinh", "appear": 1100.0, "rumor": "Mũi sắt trắng như xương, chuyên lao thẳng vào mạn người ta."},
	"lua_do": {"name": "Hỏa Long Đỏ", "style": "bomb", "pos": Vector2(4100, -700), "tier": 7, "hp": 1.3, "dmg": 1.05, "speed": 1.0,   # no-tr (tên riêng)
		"gold": 12000, "mate": "lao_kinh", "rumor": "Rải thùng thuốc nổ sau đuôi và nã pháo cối không ngớt."},
	"suong_ma": {"name": "Sương Ma", "style": "ghost", "pos": Vector2(-600, -4400), "tier": 8, "hp": 1.15, "dmg": 1.12, "speed": 1.35,   # no-tr (tên riêng)
		"gold": 16000, "mate": "hai_nguyet", "rumor": "Chỉ hiện trong sương, giữ khoảng cách mà nã rất trúng."},
}


static func lair(id: String) -> Vector3:
	var p: Vector2 = LIST[id].pos
	return Vector3(p.x, 0.0, p.y)


static func appear_r(id: String) -> float:
	return float(LIST[id].get("appear", APPEAR))


static func beaten(id: String) -> bool:
	return Game.legends.has(id)
