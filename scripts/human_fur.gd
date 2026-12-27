class_name HumanFur
extends RefCounted
## Trang phục bộ tộc Sao Bắc (AH16): áo da lông dài, quần da, ủng, mũ lông. Lưới may sẵn (kiểu "long" / "nu_long" trong
## assets/nguoi/than), ở đây chỉ còn bảng màu từng người. KINDS, ready_*, arrays, store giữ lại cho nơi dựng trại cũ
## (NorthTribe) gọi: áo có sẵn nên không còn gì phải tính.

const KINDS := ["len", "xuong"]

## Các bộ áo của bộ tộc: màu đất, màu lông thú, đỏ gạch từ đất son. Tự phối, không theo hoa văn của dân tộc nào.
const VARIANTS := [
	{"khoac": Color(0.55, 0.41, 0.27), "vien": Color(0.80, 0.75, 0.66), "day": Color(0.26, 0.15, 0.10), "quan": Color(0.42, 0.33, 0.25), "giay": Color(0.44, 0.34, 0.25)},
	{"khoac": Color(0.36, 0.26, 0.18), "vien": Color(0.62, 0.52, 0.39), "day": Color(0.52, 0.20, 0.12), "quan": Color(0.52, 0.45, 0.36), "giay": Color(0.31, 0.23, 0.17)},
	{"khoac": Color(0.66, 0.59, 0.48), "vien": Color(0.32, 0.25, 0.19), "day": Color(0.24, 0.17, 0.13), "quan": Color(0.34, 0.28, 0.23), "giay": Color(0.54, 0.47, 0.37)},
	{"khoac": Color(0.46, 0.24, 0.15), "vien": Color(0.82, 0.78, 0.70), "day": Color(0.20, 0.14, 0.11), "quan": Color(0.46, 0.38, 0.29), "giay": Color(0.40, 0.30, 0.22)},
	{"khoac": Color(0.42, 0.39, 0.35), "vien": Color(0.74, 0.72, 0.68), "day": Color(0.40, 0.19, 0.12), "quan": Color(0.30, 0.28, 0.27), "giay": Color(0.36, 0.34, 0.32)},
	{"khoac": Color(0.51, 0.41, 0.29), "vien": Color(0.27, 0.20, 0.15), "day": Color(0.47, 0.20, 0.12), "quan": Color(0.47, 0.37, 0.27), "giay": Color(0.28, 0.20, 0.15)},
]


## Ngồi trong lỗ xuồng thì vạt áo nhét dưới vành: giấu phần dưới thắt lưng để không thò qua mặt boong.
static func tuck(h: Human, on: bool) -> void:
	h.body.set_instance_shader_parameter("nhet", 1.0 if on else 0.0)


## Trang phục (dict cho Human.create) số i của bộ tộc. female: 0 nam, 1 nữ. hood: "len" đội mũ, "xuong" để đầu trần, "" theo bộ.
static func outfit(i: int, female: int, hood := "") -> Dictionary:
	var v: Dictionary = VARIANTS[i % VARIANTS.size()]
	if hood == "":
		hood = "xuong" if i % 6 in [3, 4] else "len"
	return {
		"ma": "north", "de": v.merged({"mu": (v["khoac"] as Color).darkened(0.12)}), "fur": {"hood": hood}, "female": female == 1,
		"skin": [1, 2, 0, 2, 1, 3][i % 6], "hair": [0, 1, 0, 3, 1, 0][i % 6], "beard": female == 0 and i % 3 != 2,
		"mu": "mu_tru" if hood == "len" else "", "hair_style": "nu_bim" if female == 1 else ["dai", "lon", "buoc"][i % 3],
	}


static func ready_for(_d: Dictionary, _hood: String) -> bool:
	return true


static func ready_all(_female: int) -> bool:
	return true


static func arrays(_d: Dictionary, _hood: String) -> Array:
	return []


static func store(_key: String, _surf: Array) -> void:
	pass
