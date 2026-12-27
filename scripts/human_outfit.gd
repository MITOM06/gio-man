class_name HumanOutfit
extends RefCounted
## Trang phục: MỖI BỘ ĐỒ = MỘT MÃ trong BO. Lưới quần áo ("kiểu") may sẵn trong assets/nguoi/than, ở đây chỉ chọn kiểu,
## màu, loại vải, độ cũ, mũ, tóc. Thêm một bộ mới = thêm một dòng vào BO, không cần dựng lưới.
##
## Các khoá của một bộ (thiếu thì lấy mặc định; giá trị là mảng thì mỗi người chọn một theo seed):
##   k     kiểu cắt của nam (khoá "kieu" trong assets/nguoi/dang.json): "linh", "si_quan", "cuop_gile"…
##   nu    kiểu cắt của nữ ("nu_dan", "nu_khan", "nu_giau", "nu_bien", "nu_ngan", "nu_long")
##   m     màu theo kênh: {"khoac": Color, "ve": Color, …}, tên kênh ở KENH
##   v     đổi loại vải theo kênh: {"khoac": "nhung"}, tên vải ở VAI
##   vien  viền mép theo kênh, bề rộng tính bằng phần của 5 cm: {"khoac": 0.3} = dải 1,5 cm, màu kênh "vien"
##   cu, ban, va   bạc màu / bẩn / vá, 0..1
##   mu    mũ: "ba_goc" | "hai_goc" | "rom" | "tron" | "khan_dau" | "mu_len" | "mu_chop" | "mu_long" | "mu_vai" | "mu_tru" | ""
##   mat   khuôn mặt bắt buộc ("mat_nu" cho nữ), tên trong "mat" của dang.json; không ghi thì chọn theo dáng, tông da
##   toc   kiểu tóc bắt buộc (nam); "gia" = tóc giả rắc phấn
##   rau   tỉ lệ có râu
##   nang  da rám nắng 0..1

const KENH := ["da", "so_mi", "ghi_le", "khoac", "ve", "quan", "tat", "giay", "day", "khan", "mu", "vien", "toc", "kim", "lot", "mat"]
const VAI := ["lanh", "len", "da_bong", "da_san", "bo", "nhung", "xuong_ca", "gam", "ni", "long", "rom", "kim", "caro", "soc"]

# Màu hay dùng (màu nhuộm thế kỷ 18: chàm, thiên thảo, nâu óc chó, vàng cúc, lanh mộc).
const LANH := Color(0.80, 0.76, 0.66)
const LANH_TRANG := Color(0.90, 0.88, 0.82)
const DA_NAU := Color(0.26, 0.16, 0.09)
const DA_DEN := Color(0.09, 0.075, 0.065)
const NI_DEN := Color(0.085, 0.08, 0.08)
const VANG_KIM := Color(0.83, 0.62, 0.26)
const BAC_KIM := Color(0.78, 0.78, 0.76)

## Viền theo bậc trang phục (tiệm trang phục, Wardrobe.LIST): trắng, lục, lam, tím, vàng.
const BAC := [Color(0.86, 0.85, 0.80), Color(0.22, 0.46, 0.24), Color(0.16, 0.32, 0.66), Color(0.44, 0.18, 0.56), Color(0.86, 0.62, 0.20)]

const BO := {
	# ---------- Người chơi và thuyền viên ----------
	"player": {"k": "cuop_gile", "nu": "nu_bien", "m": {"so_mi": Color(0.84, 0.81, 0.72), "ghi_le": Color(0.13, 0.17, 0.27), "khan": Color(0.52, 0.09, 0.08), "quan": Color(0.20, 0.17, 0.15), "giay": Color(0.19, 0.12, 0.075), "day": Color(0.24, 0.15, 0.09), "mu": NI_DEN, "vien": VANG_KIM},
		"v": {"ghi_le": "len"}, "vien": {"ghi_le": 0.10}, "cu": 0.25, "ban": 0.10, "mu": "ba_goc", "rau": 0.0, "nang": 0.85},
	"player_khoac": {"k": "truong", "m": {"so_mi": Color(0.84, 0.81, 0.72), "ghi_le": Color(0.34, 0.24, 0.14), "khoac": Color(0.10, 0.15, 0.27), "ve": Color(0.52, 0.10, 0.09), "khan": Color(0.52, 0.09, 0.08), "quan": Color(0.20, 0.17, 0.15), "giay": Color(0.19, 0.12, 0.075), "mu": NI_DEN, "vien": VANG_KIM, "lot": Color(0.40, 0.10, 0.09)},
		"vien": {"khoac": 0.10, "ve": 0.12}, "cu": 0.2, "ban": 0.08, "mu": "ba_goc", "rau": 0.0, "nang": 0.85},
	# Tiệm trang phục (Wardrobe.LIST): màu viền do bậc quyết định, bề rộng viền tối thiểu cũng theo bậc.
	"player_boong": {"k": "tt_gile", "m": {"so_mi": Color(0.80, 0.80, 0.76), "ghi_le": Color(0.17, 0.23, 0.34), "quan": Color(0.70, 0.66, 0.56), "tat": LANH, "giay": DA_NAU, "day": DA_NAU, "khan": Color(0.52, 0.10, 0.09), "mu": Color(0.52, 0.10, 0.09)},
		"v": {"so_mi": "soc", "quan": "bo", "vien": "lanh"}, "cu": 0.3, "ban": 0.12, "mu": "khan_dau", "rau": 0.0, "nang": 0.85},
	"player_tho": {"k": "tho", "m": {"so_mi": Color(0.62, 0.55, 0.42), "ghi_le": Color(0.30, 0.20, 0.13), "quan": Color(0.27, 0.27, 0.28), "day": Color(0.32, 0.20, 0.12), "giay": Color(0.17, 0.11, 0.07), "khan": Color(0.60, 0.54, 0.42), "mu": Color(0.30, 0.26, 0.22)},
		"v": {"vien": "lanh"}, "cu": 0.35, "ban": 0.2, "mu": "mu_len", "rau": 0.0, "nang": 0.85},
	"player_san": {"k": "dan_khoac", "m": {"so_mi": LANH, "ghi_le": Color(0.42, 0.29, 0.16), "khoac": Color(0.23, 0.26, 0.15), "quan": Color(0.33, 0.25, 0.17), "tat": Color(0.44, 0.40, 0.32), "giay": DA_NAU, "day": DA_NAU, "khan": Color(0.60, 0.52, 0.34), "mu": Color(0.22, 0.16, 0.11), "lot": Color(0.36, 0.28, 0.18)},
		"v": {"khoac": "da_san", "ghi_le": "da_san"}, "cu": 0.3, "ban": 0.12, "mu": "tron", "rau": 0.0, "nang": 0.85},
	"player_lan": {"k": "cuop_xan", "m": {"so_mi": Color(0.76, 0.78, 0.74), "ghi_le": Color(0.13, 0.33, 0.33), "khoac": Color(0.13, 0.33, 0.33), "quan": Color(0.62, 0.56, 0.44), "day": Color(0.14, 0.34, 0.34), "khan": Color(0.14, 0.38, 0.38), "mu": Color(0.14, 0.38, 0.38)},
		"v": {"so_mi": "lanh", "quan": "bo"}, "cu": 0.35, "ban": 0.05, "mu": "khan_dau", "rau": 0.0, "nang": 1.0},
	"player_buon": {"k": "dan_khoac", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.56, 0.42, 0.18), "khoac": Color(0.33, 0.17, 0.10), "quan": Color(0.23, 0.19, 0.16), "tat": LANH_TRANG, "giay": DA_DEN, "khan": LANH_TRANG, "mu": NI_DEN, "lot": Color(0.48, 0.36, 0.18)},
		"v": {"ghi_le": "gam", "khoac": "len"}, "cu": 0.08, "ban": 0.04, "mu": "ba_goc", "rau": 0.0, "nang": 0.7},
	"player_tuan": {"k": "linh", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.82, 0.79, 0.70), "khoac": Color(0.11, 0.19, 0.27), "ve": Color(0.68, 0.70, 0.70), "quan": Color(0.74, 0.71, 0.62), "tat": Color(0.13, 0.12, 0.12), "giay": DA_DEN, "day": DA_NAU, "lot": Color(0.68, 0.70, 0.70), "mu": NI_DEN},
		"cu": 0.08, "ban": 0.05, "mu": "ba_goc", "rau": 0.0, "nang": 0.75},
	"player_dem": {"k": "cuop_gile", "m": {"so_mi": Color(0.105, 0.11, 0.125), "ghi_le": Color(0.055, 0.06, 0.07), "quan": Color(0.075, 0.075, 0.085), "giay": Color(0.05, 0.045, 0.04), "day": Color(0.10, 0.07, 0.05), "khan": Color(0.07, 0.08, 0.11), "mu": Color(0.06, 0.065, 0.08)},
		"v": {"ghi_le": "da_san"}, "cu": 0.15, "ban": 0.05, "mu": "khan_dau", "rau": 0.0, "nang": 0.7},
	"player_kiem": {"k": "cuop_khoac", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.13, 0.11, 0.11), "khoac": Color(0.36, 0.07, 0.07), "ve": Color(0.12, 0.10, 0.10), "quan": Color(0.12, 0.11, 0.11), "giay": DA_DEN, "day": DA_DEN, "khan": Color(0.12, 0.10, 0.10), "mu": NI_DEN, "lot": Color(0.12, 0.10, 0.10)},
		"v": {"khoac": "len"}, "cu": 0.1, "ban": 0.05, "mu": "ba_goc", "rau": 0.0, "nang": 0.8},
	"player_long_ky": {"k": "ngu_lam", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.78, 0.68, 0.44), "khoac": Color(0.11, 0.20, 0.15), "ve": Color(0.78, 0.68, 0.44), "quan": Color(0.80, 0.76, 0.66), "giay": DA_DEN, "day": DA_DEN, "lot": Color(0.78, 0.68, 0.44), "mu": Color(0.09, 0.08, 0.07)},
		"cu": 0.05, "ban": 0.03, "mu": "mu_chop", "rau": 0.0, "nang": 0.7},
	"player_quy_toc": {"k": "thong_doc", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.76, 0.72, 0.62), "khoac": Color(0.23, 0.07, 0.17), "ve": Color(0.76, 0.72, 0.62), "quan": Color(0.23, 0.07, 0.17), "tat": LANH_TRANG, "giay": DA_DEN, "lot": Color(0.76, 0.72, 0.62), "mu": NI_DEN, "khan": LANH_TRANG},
		"v": {"khoac": "nhung", "ghi_le": "gam", "ve": "gam"}, "cu": 0.0, "ban": 0.0, "mu": "ba_goc", "rau": 0.0, "nang": 0.5},
	"player_do_doc": {"k": "si_quan", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.88, 0.86, 0.79), "khoac": Color(0.035, 0.05, 0.13), "ve": Color(0.88, 0.86, 0.79), "quan": Color(0.88, 0.86, 0.79), "giay": DA_DEN, "day": Color(0.62, 0.45, 0.14), "lot": Color(0.55, 0.06, 0.07), "mu": NI_DEN},
		"v": {"khoac": "nhung"}, "vien": {"khoac": 0.40, "ve": 0.34, "ghi_le": 0.22}, "cu": 0.0, "ban": 0.0, "mu": "hai_goc", "rau": 0.0, "nang": 0.6},
	"player_chua_bien": {"k": "truong", "m": {"so_mi": Color(0.10, 0.09, 0.09), "ghi_le": Color(0.42, 0.05, 0.05), "khoac": Color(0.06, 0.055, 0.06), "ve": Color(0.42, 0.05, 0.05), "khan": Color(0.46, 0.05, 0.05), "quan": Color(0.08, 0.075, 0.075), "giay": DA_DEN, "day": Color(0.16, 0.10, 0.06), "mu": NI_DEN, "lot": Color(0.42, 0.05, 0.05)},
		"v": {"khoac": "nhung", "ghi_le": "gam"}, "vien": {"khoac": 0.36, "ve": 0.30, "ghi_le": 0.20}, "cu": 0.05, "ban": 0.03, "mu": "ba_goc", "rau": 0.0, "nang": 0.85},
	"sailor": {"k": ["tt_xan", "tt_ho", "tt_gile", "dan_ao", "tt_ngan"], "nu": ["nu_bien", "nu_ngan"],
		"m": {"so_mi": [LANH, Color(0.86, 0.84, 0.78), Color(0.36, 0.44, 0.56), Color(0.60, 0.50, 0.34), Color(0.52, 0.28, 0.22), Color(0.66, 0.66, 0.64), Color(0.26, 0.32, 0.44)], "ghi_le": [Color(0.32, 0.21, 0.13), Color(0.16, 0.20, 0.28), Color(0.34, 0.12, 0.10), Color(0.24, 0.28, 0.20)],
			"khoac": [Color(0.16, 0.22, 0.34), Color(0.30, 0.22, 0.15), Color(0.26, 0.28, 0.28)], "ve": [Color(0.16, 0.22, 0.34), Color(0.30, 0.22, 0.15)], "quan": [Color(0.72, 0.68, 0.58), Color(0.34, 0.36, 0.40), Color(0.40, 0.32, 0.23), Color(0.24, 0.24, 0.25), Color(0.52, 0.48, 0.40)],
			"day": [DA_NAU, Color(0.44, 0.12, 0.10), Color(0.16, 0.24, 0.40), Color(0.52, 0.42, 0.18)], "khan": [Color(0.54, 0.11, 0.09), Color(0.14, 0.20, 0.36), Color(0.62, 0.50, 0.20), Color(0.10, 0.10, 0.10)], "mu": [Color(0.50, 0.12, 0.10), Color(0.15, 0.21, 0.38), Color(0.72, 0.68, 0.58), Color(0.22, 0.30, 0.22)]},
		"v": {"so_mi": ["lanh", "lanh", "lanh", "soc", "caro"], "quan": ["bo", "bo", "soc", "lanh"]},
		"cu": 0.42, "ban": 0.28, "va": 0.35, "mu": ["khan_dau", "khan_dau", "", "rom", "", "mu_len", "tron"], "rau": 0.5, "nang": 0.8},
	"chieu_mo": {"k": ["tt_ho", "tt_gile"], "nu": ["nu_bien"], "m": {"so_mi": LANH, "ghi_le": Color(0.16, 0.20, 0.28), "quan": Color(0.52, 0.48, 0.40)}, "cu": 0.3, "ban": 0.15, "mu": ["khan_dau", "tron"], "rau": 0.4, "nang": 0.7},

	# ---------- Hải tặc ----------
	# Đầu Lâu: đen than, xám xương, khăn đỏ máu.
	"cuop_dau_lau": {"k": ["cuop_gile", "cuop_tran", "cuop_khoac", "cuop_xan", "cuop_ngan"], "nu": ["nu_bien", "nu_ngan"], "gu": "rach",
		"m": {"so_mi": [Color(0.62, 0.58, 0.49), Color(0.20, 0.19, 0.18), Color(0.46, 0.42, 0.36)], "ghi_le": [Color(0.09, 0.085, 0.08), Color(0.17, 0.13, 0.10), Color(0.24, 0.05, 0.05)], "khoac": [Color(0.10, 0.095, 0.095), Color(0.15, 0.12, 0.10)], "ve": [Color(0.24, 0.05, 0.05), Color(0.10, 0.095, 0.095)], "quan": [Color(0.13, 0.12, 0.11), Color(0.26, 0.22, 0.18), Color(0.55, 0.51, 0.43)],
			"giay": Color(0.10, 0.075, 0.06), "day": Color(0.15, 0.10, 0.07), "khan": [Color(0.42, 0.05, 0.05), Color(0.34, 0.04, 0.05), Color(0.08, 0.08, 0.08)], "mu": [Color(0.07, 0.07, 0.07), Color(0.40, 0.05, 0.05)], "vien": Color(0.62, 0.58, 0.49), "lot": Color(0.24, 0.05, 0.05)},
		"v": {"quan": ["bo", "soc", "bo"]}, "cu": 0.80, "ban": 0.55, "va": 0.7, "mu": ["khan_dau", "khan_dau", "", "ba_goc", "khan_dau"], "rau": 0.7, "nang": 0.9},
	"truong_dau_lau": {"k": "truong", "nu": "nu_ngan", "m": {"so_mi": Color(0.50, 0.46, 0.40), "ghi_le": Color(0.36, 0.05, 0.05), "khoac": Color(0.075, 0.07, 0.07), "ve": Color(0.36, 0.05, 0.05), "khan": Color(0.42, 0.05, 0.05), "quan": Color(0.10, 0.09, 0.09), "giay": Color(0.08, 0.06, 0.05), "day": Color(0.12, 0.08, 0.06), "mu": Color(0.05, 0.05, 0.05), "vien": Color(0.66, 0.62, 0.54), "lot": Color(0.36, 0.05, 0.05)},
		"v": {"ghi_le": "gam", "vien": "lanh"}, "vien": {"khoac": 0.16, "ve": 0.14}, "cu": 0.5, "ban": 0.30, "mu": "ba_goc", "toc": ["dai", "buoc"], "rau": 1.0, "nang": 0.8},
	# Rắn Lục: xanh rêu, ô-liu, khăn vàng nghệ.
	"cuop_ran_luc": {"k": ["cuop_ngan", "cuop_tran", "cuop_gile", "cuop_xan", "cuop_khoac"], "nu": ["nu_ngan", "nu_bien"], "gu": "rach",
		"m": {"so_mi": [Color(0.66, 0.62, 0.48), Color(0.42, 0.44, 0.28), Color(0.56, 0.48, 0.32)], "ghi_le": [Color(0.16, 0.25, 0.13), Color(0.30, 0.30, 0.15), Color(0.25, 0.17, 0.10)], "khoac": [Color(0.14, 0.24, 0.14), Color(0.27, 0.28, 0.15)], "ve": [Color(0.60, 0.46, 0.14), Color(0.14, 0.24, 0.14)], "quan": [Color(0.32, 0.29, 0.19), Color(0.20, 0.22, 0.15), Color(0.48, 0.42, 0.30)],
			"giay": Color(0.20, 0.13, 0.08), "day": Color(0.23, 0.15, 0.09), "khan": [Color(0.68, 0.49, 0.11), Color(0.60, 0.42, 0.10), Color(0.18, 0.30, 0.15)], "mu": [Color(0.68, 0.49, 0.11), Color(0.16, 0.27, 0.14)], "vien": Color(0.60, 0.46, 0.14), "lot": Color(0.42, 0.34, 0.18)},
		"v": {"so_mi": ["lanh", "caro", "lanh"]}, "cu": 0.75, "ban": 0.50, "va": 0.6, "mu": ["khan_dau", "khan_dau", "", "rom", "mu_len"], "rau": 0.55, "nang": 1.0},
	"truong_ran_luc": {"k": "truong", "nu": "nu_ngan", "m": {"so_mi": Color(0.70, 0.66, 0.52), "ghi_le": Color(0.62, 0.45, 0.12), "khoac": Color(0.07, 0.19, 0.10), "ve": Color(0.62, 0.45, 0.12), "khan": Color(0.68, 0.49, 0.11), "quan": Color(0.18, 0.17, 0.11), "giay": Color(0.17, 0.11, 0.07), "day": Color(0.20, 0.13, 0.08), "mu": Color(0.09, 0.13, 0.08), "vien": Color(0.72, 0.54, 0.18), "lot": Color(0.42, 0.34, 0.14)},
		"v": {"ghi_le": "gam", "khoac": "nhung"}, "vien": {"khoac": 0.14, "ve": 0.12}, "cu": 0.45, "ban": 0.25, "mu": "ba_goc", "toc": ["lon", "buoc"], "rau": 0.8, "nang": 0.9},
	# Cá Nhám: xám xanh biển, sọc bạc muối, khăn đỏ gạch.
	"cuop_ca_nham": {"k": ["cuop_xan", "cuop_tran", "cuop_ngan", "cuop_gile", "tt_xan"], "nu": ["nu_bien", "nu_ngan"], "gu": "rach",
		"m": {"so_mi": [Color(0.44, 0.52, 0.56), Color(0.64, 0.66, 0.64), Color(0.30, 0.38, 0.43)], "ghi_le": [Color(0.20, 0.29, 0.34), Color(0.33, 0.32, 0.30), Color(0.40, 0.18, 0.10)], "khoac": [Color(0.22, 0.32, 0.37), Color(0.34, 0.37, 0.38)], "ve": [Color(0.52, 0.22, 0.11), Color(0.22, 0.32, 0.37)], "quan": [Color(0.38, 0.43, 0.45), Color(0.60, 0.60, 0.56), Color(0.24, 0.29, 0.32)],
			"giay": Color(0.16, 0.12, 0.09), "day": Color(0.21, 0.15, 0.11), "khan": [Color(0.58, 0.22, 0.09), Color(0.50, 0.19, 0.09), Color(0.62, 0.62, 0.58)], "mu": [Color(0.56, 0.21, 0.09), Color(0.24, 0.33, 0.38)], "vien": Color(0.62, 0.62, 0.58), "lot": Color(0.30, 0.30, 0.30)},
		"v": {"so_mi": ["soc", "lanh", "soc"], "quan": ["bo", "soc", "bo"]}, "cu": 0.85, "ban": 0.40, "va": 0.55, "mu": ["mu_len", "khan_dau", "", "mu_len", "tron"], "rau": 0.65, "nang": 0.9},
	"truong_ca_nham": {"k": "truong", "nu": "nu_ngan", "m": {"so_mi": Color(0.66, 0.67, 0.64), "ghi_le": Color(0.50, 0.21, 0.10), "khoac": Color(0.17, 0.25, 0.30), "ve": Color(0.50, 0.21, 0.10), "khan": Color(0.58, 0.22, 0.09), "quan": Color(0.26, 0.28, 0.29), "giay": Color(0.12, 0.09, 0.07), "day": Color(0.17, 0.12, 0.09), "mu": Color(0.13, 0.16, 0.18), "vien": BAC_KIM, "lot": Color(0.50, 0.21, 0.10)},
		"vien": {"khoac": 0.12, "ve": 0.12}, "cu": 0.6, "ban": 0.25, "mu": "hai_goc", "toc": ["buoc", "dai"], "rau": 0.9, "nang": 0.85},

	# ---------- Quân các nước ----------
	# Đông Lam: áo xanh chàm, ve kem, dây trắng chéo. Xích Thạch: áo đỏ thiên thảo, ve vàng đất, dây đen. Bạch Hải: áo xám trắng, ve lục biển, dây nâu.
	"linh_dong_lam": {"k": "linh", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.84, 0.81, 0.72), "khoac": Color(0.055, 0.105, 0.29), "ve": Color(0.82, 0.74, 0.55), "quan": Color(0.84, 0.81, 0.72), "tat": LANH_TRANG, "giay": DA_DEN, "day": DA_DEN, "lot": Color(0.86, 0.84, 0.78), "mu": NI_DEN, "vien": Color(0.88, 0.86, 0.80)},
		"v": {"vien": "len"}, "cu": 0.10, "ban": 0.10, "mu": "ba_goc", "toc": ["buoc", "ngan2", "chai"], "rau": 0.1, "nang": 0.4},
	"linh_xich_thach": {"k": "linh", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.78, 0.66, 0.40), "khoac": Color(0.42, 0.045, 0.04), "ve": Color(0.76, 0.54, 0.16), "quan": Color(0.74, 0.66, 0.50), "tat": Color(0.13, 0.12, 0.12), "giay": DA_DEN, "day": DA_DEN, "lot": Color(0.12, 0.10, 0.09), "mu": NI_DEN, "vien": VANG_KIM},
		"cu": 0.10, "ban": 0.12, "mu": "ba_goc", "toc": ["buoc", "ngan2", "ngan1"], "rau": 0.35, "nang": 0.6},
	"linh_bach_hai": {"k": "linh", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.10, 0.29, 0.24), "khoac": Color(0.74, 0.74, 0.70), "ve": Color(0.08, 0.30, 0.24), "quan": Color(0.46, 0.47, 0.45), "tat": Color(0.80, 0.79, 0.75), "giay": DA_DEN, "day": Color(0.30, 0.19, 0.11), "lot": Color(0.42, 0.28, 0.16), "mu": NI_DEN, "vien": BAC_KIM},
		"cu": 0.10, "ban": 0.14, "mu": "tron", "toc": ["buoc", "ngan3", "chai"], "rau": 0.15, "nang": 0.3},
	"ngu_lam_dong_lam": {"k": "ngu_lam", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.86, 0.84, 0.77), "khoac": Color(0.035, 0.065, 0.20), "ve": Color(0.55, 0.05, 0.06), "quan": Color(0.86, 0.84, 0.77), "giay": DA_DEN, "day": DA_DEN, "lot": Color(0.88, 0.86, 0.80), "mu": Color(0.075, 0.06, 0.05), "vien": VANG_KIM},
		"vien": {"khoac": 0.16, "ve": 0.18}, "cu": 0.0, "ban": 0.0, "mu": "mu_long", "toc": ["buoc"], "rau": 0.25, "nang": 0.2},
	"ngu_lam_xich_thach": {"k": "ngu_lam", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.80, 0.60, 0.20), "khoac": Color(0.36, 0.025, 0.035), "ve": Color(0.06, 0.055, 0.06), "quan": Color(0.10, 0.09, 0.09), "giay": DA_DEN, "day": DA_DEN, "lot": Color(0.80, 0.60, 0.20), "mu": Color(0.36, 0.025, 0.035), "vien": VANG_KIM},
		"vien": {"khoac": 0.18, "ve": 0.20}, "cu": 0.0, "ban": 0.0, "mu": "mu_chop", "toc": ["buoc"], "rau": 0.7, "nang": 0.4},
	"ngu_lam_bach_hai": {"k": "ngu_lam", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.82, 0.81, 0.77), "khoac": Color(0.85, 0.84, 0.80), "ve": Color(0.05, 0.25, 0.20), "quan": Color(0.05, 0.25, 0.20), "giay": DA_DEN, "day": Color(0.05, 0.25, 0.20), "lot": Color(0.05, 0.25, 0.20), "mu": Color(0.05, 0.25, 0.20), "vien": BAC_KIM},
		"vien": {"khoac": 0.16, "ve": 0.20}, "cu": 0.0, "ban": 0.0, "mu": "mu_chop", "toc": ["buoc"], "rau": 0.1, "nang": 0.1},
	"si_quan_dong_lam": {"k": "si_quan", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.86, 0.84, 0.77), "khoac": Color(0.045, 0.085, 0.25), "ve": Color(0.84, 0.77, 0.58), "quan": Color(0.86, 0.84, 0.77), "giay": DA_DEN, "day": Color(0.50, 0.05, 0.06), "lot": Color(0.84, 0.77, 0.58), "mu": NI_DEN, "vien": VANG_KIM},
		"vien": {"khoac": 0.34, "ve": 0.30, "ghi_le": 0.18}, "cu": 0.0, "ban": 0.0, "mu": "hai_goc", "toc": ["gia", "buoc"], "rau": 0.0, "nang": 0.2},
	"si_quan_xich_thach": {"k": "si_quan", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.80, 0.60, 0.20), "khoac": Color(0.38, 0.03, 0.035), "ve": Color(0.07, 0.06, 0.06), "quan": Color(0.76, 0.70, 0.56), "giay": DA_DEN, "day": Color(0.80, 0.60, 0.20), "lot": Color(0.80, 0.60, 0.20), "mu": NI_DEN, "vien": VANG_KIM},
		"vien": {"khoac": 0.34, "ve": 0.34, "ghi_le": 0.18}, "cu": 0.0, "ban": 0.0, "mu": "ba_goc", "toc": ["buoc", "gia"], "rau": 0.4, "nang": 0.4},
	"si_quan_bach_hai": {"k": "si_quan", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.08, 0.30, 0.24), "khoac": Color(0.82, 0.81, 0.77), "ve": Color(0.08, 0.30, 0.24), "quan": Color(0.82, 0.81, 0.77), "giay": DA_DEN, "day": Color(0.08, 0.30, 0.24), "lot": Color(0.08, 0.30, 0.24), "mu": NI_DEN, "vien": BAC_KIM},
		"vien": {"khoac": 0.32, "ve": 0.30, "ghi_le": 0.18}, "cu": 0.0, "ban": 0.0, "mu": "hai_goc", "toc": ["gia", "chai"], "rau": 0.0, "nang": 0.1},
	"thuy_binh_dong_lam": {"k": ["tt_ngan", "tt_ngan", "tt_ho"], "m": {"so_mi": [LANH_TRANG, Color(0.70, 0.76, 0.84)], "khoac": Color(0.07, 0.125, 0.31), "ve": Color(0.82, 0.74, 0.55), "quan": Color(0.82, 0.80, 0.73), "giay": DA_DEN, "day": Color(0.07, 0.125, 0.31), "khan": Color(0.50, 0.07, 0.07), "mu": NI_DEN, "vien": Color(0.07, 0.125, 0.31)},
		"v": {"so_mi": ["lanh", "soc"], "vien": "lanh"}, "cu": 0.15, "ban": 0.12, "mu": "tron", "toc": ["buoc", "ngan1", "roi"], "rau": 0.2, "nang": 0.7},
	"thuy_binh_xich_thach": {"k": ["tt_ngan", "tt_ho", "tt_ngan"], "m": {"so_mi": [Color(0.80, 0.72, 0.56), Color(0.78, 0.60, 0.50)], "khoac": Color(0.40, 0.055, 0.045), "ve": Color(0.74, 0.52, 0.16), "quan": Color(0.62, 0.50, 0.32), "giay": DA_DEN, "day": Color(0.12, 0.10, 0.10), "khan": Color(0.09, 0.085, 0.085), "mu": Color(0.42, 0.06, 0.05), "vien": Color(0.74, 0.52, 0.16)},
		"v": {"quan": ["soc", "bo"], "vien": "lanh"}, "cu": 0.18, "ban": 0.15, "mu": ["mu_len", "khan_dau"], "toc": ["ngan2", "ngan1", "roi", "xoan"], "rau": 0.5, "nang": 0.8},
	"thuy_binh_bach_hai": {"k": ["tt_ngan", "tt_gile", "tt_ngan"], "m": {"so_mi": Color(0.84, 0.83, 0.78), "ghi_le": Color(0.10, 0.30, 0.25), "khoac": Color(0.66, 0.67, 0.64), "ve": Color(0.10, 0.30, 0.25), "quan": [Color(0.42, 0.45, 0.44), Color(0.72, 0.71, 0.67)], "tat": Color(0.66, 0.66, 0.62), "giay": DA_DEN, "day": Color(0.28, 0.18, 0.11), "khan": Color(0.10, 0.32, 0.26), "mu": Color(0.72, 0.60, 0.36), "vien": Color(0.10, 0.32, 0.26)},
		"v": {"vien": "lanh", "ghi_le": "len"}, "cu": 0.15, "ban": 0.12, "mu": "rom", "toc": ["ngan3", "buoc", "roi"], "rau": 0.25, "nang": 0.5},
	"thong_doc_dong_lam": {"k": "thong_doc", "nu": "nu_giau", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.74, 0.62, 0.36), "khoac": Color(0.05, 0.09, 0.28), "ve": Color(0.74, 0.62, 0.36), "quan": Color(0.05, 0.09, 0.28), "tat": LANH_TRANG, "giay": DA_DEN, "lot": Color(0.74, 0.62, 0.36), "mu": NI_DEN, "vien": VANG_KIM, "khan": LANH_TRANG},
		"v": {"khoac": "nhung", "ghi_le": "gam", "ve": "gam"}, "vien": {"khoac": 0.55, "ve": 0.40, "ghi_le": 0.30}, "cu": 0.0, "ban": 0.0, "mu": "", "toc": ["gia"], "rau": 0.0, "nang": 0.0},
	"thong_doc_xich_thach": {"k": "thong_doc", "nu": "nu_giau", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.80, 0.62, 0.26), "khoac": Color(0.30, 0.02, 0.05), "ve": Color(0.80, 0.62, 0.26), "quan": Color(0.09, 0.075, 0.08), "tat": LANH_TRANG, "giay": DA_DEN, "lot": Color(0.80, 0.62, 0.26), "mu": NI_DEN, "vien": VANG_KIM, "khan": LANH_TRANG},
		"v": {"khoac": "nhung", "ghi_le": "gam", "ve": "gam"}, "vien": {"khoac": 0.60, "ve": 0.45, "ghi_le": 0.30}, "cu": 0.0, "ban": 0.0, "mu": "", "toc": ["gia"], "rau": 0.3, "nang": 0.1},
	"thong_doc_bach_hai": {"k": "thong_doc", "nu": "nu_giau", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.80, 0.80, 0.76), "khoac": Color(0.05, 0.22, 0.18), "ve": Color(0.80, 0.80, 0.76), "quan": Color(0.80, 0.80, 0.76), "tat": LANH_TRANG, "giay": DA_DEN, "lot": Color(0.80, 0.80, 0.76), "mu": NI_DEN, "vien": BAC_KIM, "khan": LANH_TRANG},
		"v": {"khoac": "nhung", "ghi_le": "gam", "ve": "gam"}, "vien": {"khoac": 0.50, "ve": 0.40, "ghi_le": 0.30}, "cu": 0.0, "ban": 0.0, "mu": "", "toc": ["gia"], "rau": 0.0, "nang": 0.0},

	# ---------- Dân cảng ----------
	"villager": {"k": ["dan_ao", "dan_gile", "tt_gile", "dan_ao", "dan_khoac"], "nu": ["nu_dan", "nu_khan", "nu_dan"],
		"m": {"so_mi": [LANH, Color(0.86, 0.84, 0.76), Color(0.70, 0.64, 0.52), Color(0.62, 0.66, 0.68)], "ghi_le": [Color(0.34, 0.23, 0.14), Color(0.24, 0.30, 0.22), Color(0.42, 0.17, 0.13), Color(0.22, 0.27, 0.36), Color(0.50, 0.40, 0.22)], "khoac": [Color(0.36, 0.27, 0.18), Color(0.28, 0.30, 0.26), Color(0.24, 0.27, 0.34)],
			"quan": [Color(0.38, 0.30, 0.22), Color(0.30, 0.28, 0.25), Color(0.26, 0.30, 0.34), Color(0.46, 0.38, 0.28), Color(0.40, 0.20, 0.16)], "tat": [Color(0.70, 0.67, 0.58), Color(0.42, 0.40, 0.36), Color(0.76, 0.74, 0.68)], "giay": [Color(0.20, 0.13, 0.08), Color(0.11, 0.09, 0.075)], "day": Color(0.24, 0.16, 0.10),
			"khan": [Color(0.82, 0.80, 0.73), Color(0.46, 0.16, 0.12), Color(0.24, 0.32, 0.44), Color(0.62, 0.54, 0.36)], "mu": [Color(0.76, 0.64, 0.38), Color(0.80, 0.70, 0.46)], "vien": [Color(0.42, 0.13, 0.11), Color(0.16, 0.21, 0.32), Color(0.22, 0.15, 0.10), Color(0.20, 0.28, 0.20)]},
		"v": {"quan": ["len", "xuong_ca", "len", "soc"], "so_mi": ["lanh", "lanh", "lanh", "caro"], "ghi_le": ["len", "xuong_ca", "len"], "vien": "lanh"}, "cu": 0.40, "ban": 0.25, "va": 0.25, "mu": ["rom", "", "rom", "", "ba_goc"], "mu_nu": ["mu_vai", "", "rom", "mu_vai"], "rau": 0.35, "nang": 0.5},
	"tre_em": {"k": ["dan_ao", "tt_xan"], "nu": "nu_dan", "mat": ["m16", "m17"], "mat_nu": ["f03", "f03", "f04"],
		"m": {"so_mi": [LANH, Color(0.74, 0.68, 0.56), Color(0.52, 0.58, 0.64)], "ghi_le": [Color(0.42, 0.17, 0.13), Color(0.22, 0.27, 0.36), Color(0.34, 0.30, 0.18)], "quan": [Color(0.38, 0.30, 0.22), Color(0.26, 0.30, 0.34), Color(0.46, 0.38, 0.28)], "tat": Color(0.62, 0.59, 0.50), "giay": Color(0.20, 0.13, 0.08), "khan": [Color(0.80, 0.77, 0.69), Color(0.46, 0.16, 0.12)], "mu": [Color(0.76, 0.64, 0.38), Color(0.30, 0.26, 0.22)]},
		"cu": 0.5, "ban": 0.45, "va": 0.5, "mu": ["", "", "mu_len", "rom"], "mu_nu": ["", "", "mu_vai"], "toc": ["roi", "ngan3", "chai", "ngan1"], "rau": 0.0, "nang": 0.5},
	"ngheo": {"k": ["tt_xan", "dan_ao", "tt_gile"], "nu": ["nu_dan", "nu_khan"], "gu": "rach",
		"m": {"so_mi": [Color(0.60, 0.55, 0.44), Color(0.50, 0.46, 0.38)], "ghi_le": [Color(0.28, 0.21, 0.14), Color(0.27, 0.27, 0.22)], "quan": [Color(0.33, 0.27, 0.20), Color(0.26, 0.24, 0.21)], "tat": Color(0.46, 0.43, 0.36), "giay": Color(0.17, 0.12, 0.08), "khan": [Color(0.50, 0.46, 0.37), Color(0.36, 0.20, 0.15)], "mu": Color(0.60, 0.50, 0.32)}, "v": {"vien": "lanh"},
		"cu": 0.75, "ban": 0.65, "va": 0.9, "mu": ["", "rom", "mu_len"], "mu_nu": ["", "mu_vai"], "rau": 0.6, "nang": 0.7},
	"merchant": {"k": ["dan_khoac", "dan_gile"], "nu": ["nu_giau", "nu_dan"], "m": {"so_mi": LANH_TRANG, "ghi_le": [Color(0.52, 0.40, 0.18), Color(0.40, 0.12, 0.12), Color(0.20, 0.32, 0.26)], "khoac": [Color(0.16, 0.27, 0.20), Color(0.30, 0.18, 0.12), Color(0.18, 0.20, 0.30)], "quan": [Color(0.30, 0.24, 0.18), Color(0.20, 0.19, 0.20), Color(0.24, 0.12, 0.16)], "tat": LANH_TRANG, "giay": DA_DEN, "khan": LANH_TRANG, "mu": NI_DEN, "vien": [VANG_KIM, Color(0.60, 0.56, 0.46)], "lot": Color(0.44, 0.34, 0.20)},
		"v": {"ghi_le": ["gam", "len"], "khoac": "len"}, "vien": {"khoac": 0.06}, "cu": 0.12, "ban": 0.06, "mu": ["ba_goc", "", "ba_goc"], "mu_nu": ["mu_vai", "", "rom"], "toc": ["buoc", "chai", "gia"], "rau": 0.3, "nang": 0.25},
	"shipwright": {"k": "tho", "nu": "nu_dan", "m": {"so_mi": [Color(0.66, 0.59, 0.46), Color(0.42, 0.46, 0.50)], "quan": Color(0.30, 0.26, 0.22), "day": Color(0.30, 0.19, 0.11), "giay": Color(0.17, 0.11, 0.07), "ghi_le": Color(0.30, 0.21, 0.14), "khan": Color(0.60, 0.54, 0.42), "mu": Color(0.30, 0.26, 0.22)}, "cu": 0.5, "ban": 0.5, "va": 0.2, "mu": ["", "", "mu_len"], "mu_nu": ["", "mu_vai"], "rau": 0.8, "nang": 0.5},
	"tavern": {"k": ["dan_gile", "tt_gile"], "nu": ["nu_dan", "nu_dan", "nu_khan"], "m": {"so_mi": [LANH_TRANG, LANH], "ghi_le": [Color(0.40, 0.12, 0.12), Color(0.22, 0.26, 0.20), Color(0.42, 0.30, 0.14)], "quan": [Color(0.22, 0.20, 0.20), Color(0.30, 0.22, 0.17), Color(0.22, 0.28, 0.34)], "tat": Color(0.78, 0.75, 0.68), "giay": DA_DEN, "khan": [Color(0.84, 0.82, 0.75), Color(0.76, 0.72, 0.62)], "mu": Color(0.86, 0.84, 0.78), "vien": Color(0.40, 0.12, 0.12)}, "v": {"vien": "lanh"}, "cu": 0.25, "ban": 0.22, "mu": "", "mu_nu": ["mu_vai", "", "mu_vai"], "rau": 0.4, "nang": 0.2},
	"thu_lai": {"k": ["dan_gile", "dan_khoac"], "nu": ["nu_khan", "nu_dan"], "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.17, 0.18, 0.21), "khoac": Color(0.13, 0.135, 0.15), "quan": Color(0.17, 0.155, 0.155), "tat": Color(0.80, 0.78, 0.72), "giay": DA_DEN, "khan": LANH_TRANG, "lot": Color(0.17, 0.155, 0.155), "vien": Color(0.17, 0.18, 0.21), "mu": LANH_TRANG}, "v": {"vien": "lanh"}, "cu": 0.12, "ban": 0.04, "mu": "", "toc": ["buoc", "gia", "chai"], "rau": 0.1, "nang": 0.0},
	"quan_toa": {"k": "thong_doc", "nu": "nu_giau", "m": {"so_mi": LANH_TRANG, "ghi_le": Color(0.30, 0.055, 0.075), "khoac": Color(0.075, 0.065, 0.07), "ve": Color(0.30, 0.055, 0.075), "quan": Color(0.11, 0.095, 0.10), "tat": LANH_TRANG, "giay": DA_DEN, "lot": Color(0.30, 0.055, 0.075), "vien": VANG_KIM, "khan": LANH_TRANG, "mu": NI_DEN}, "v": {"khoac": "nhung", "ghi_le": "gam"}, "vien": {"khoac": 0.14, "ve": 0.16}, "cu": 0.0, "ban": 0.0, "mu": "", "toc": ["gia"], "rau": 0.0, "nang": 0.0},
	"phu_xe": {"k": "dan_khoac", "nu": "nu_ngan", "m": {"so_mi": LANH, "ghi_le": Color(0.40, 0.12, 0.10), "khoac": Color(0.24, 0.17, 0.12), "quan": Color(0.22, 0.20, 0.18), "tat": Color(0.40, 0.37, 0.32), "giay": DA_DEN, "mu": NI_DEN, "vien": Color(0.40, 0.34, 0.24)}, "v": {"vien": "len"}, "cu": 0.35, "ban": 0.25, "mu": "ba_goc", "rau": 0.6, "nang": 0.5},
	# ---------- Bộ tộc Sao Bắc: áo da lông (màu từng người trong HumanFur.VARIANTS) ----------
	"north": {"k": "long", "nu": "nu_long", "gu": "rach", "m": {"khoac": Color(0.55, 0.41, 0.27), "vien": Color(0.74, 0.69, 0.60), "quan": Color(0.42, 0.33, 0.25), "giay": Color(0.36, 0.27, 0.19), "day": Color(0.26, 0.15, 0.10), "mu": Color(0.45, 0.33, 0.22), "lot": Color(0.62, 0.55, 0.45), "kim": Color(0.72, 0.68, 0.58)}, "v": {"kim": "da_san", "giay": "da_san"}, "cu": 0.30, "ban": 0.25, "mu": "mu_tru", "rau": 0.4, "nang": 0.35},
}

## Tên cũ trong mã game → mã bộ đồ.
const TEN_CU := {"pirate": "cuop_dau_lau", "pirate_captain": "truong_dau_lau", "guard": "linh_dong_lam"}


## Quân của một nước: bac = "linh" | "ngu_lam" | "si_quan" | "thuy_binh" | "thong_doc".
static func quan(nuoc: String, bac: String) -> String:
	return "%s_%s" % [bac, nuoc if Nations.NATIONS.has(nuoc) else "dong_lam"]


## Lính gác ở chỗ n đang đứng: quân phục của nước làm chủ hòn đảo chứa n.
static func linh_o(n: Node, bac := "linh") -> String:
	while n != null:
		if "def" in n and n.get("def") is Dictionary:
			return quan(str(Nations.PORT_NATION.get(str((n.get("def") as Dictionary).get("id", "")), "")), bac)
		n = n.get_parent()
	return quan("", bac)


## Người của một băng cướp.
static func cuop(bang: String, truong := false) -> String:
	return ("truong_" if truong else "cuop_") + (bang if Nations.GANGS.has(bang) else "dau_lau")


static func co(ma: String) -> bool:
	return BO.has(ma) or TEN_CU.has(ma)


static func _mot(v: Variant, rng: RandomNumberGenerator) -> Variant:
	if v is Array:
		return (v as Array)[rng.randi() % (v as Array).size()]
	return v


## Bộ đồ cụ thể cho một người: {k, mau[16], vai[16], so[16], mu, rach, toc, rau, nang}.
static func may(ma: String, seed_v: int, nu: bool) -> Dictionary:
	ma = TEN_CU.get(ma, ma)
	var b: Dictionary = BO.get(ma, BO["villager"])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 7919 + 101
	var kieu := str(_mot(b.get("nu", "nu_dan") if nu else b["k"], rng))
	var d := {"ma": ma, "k": kieu, "rach": str(b.get("gu", "")) == "rach"}
	var cu := float(b.get("cu", 0.2)) * lerpf(0.7, 1.25, rng.randf())
	var ban := float(b.get("ban", 0.1)) * lerpf(0.6, 1.35, rng.randf())
	var va := float(b.get("va", 0.0)) if rng.randf() < 0.6 else 0.0
	var mau := []
	var vai := []
	var so := []
	for i in 16:
		var t: String = KENH[i]
		var c: Color = _mot((b["m"] as Dictionary).get(t, _mac_dinh(t)), rng)
		# Lệch màu nhẹ: thuốc nhuộm mỗi mẻ một khác, phai mỗi người một kiểu.
		var lech := 0.02 + 0.05 * clampf(cu * 2.0, 0.0, 1.0)
		c = Color.from_hsv(fposmod(c.h + rng.randf_range(-0.4, 0.4) * lech, 1.0), clampf(c.s * (1.0 + rng.randf_range(-1.0, 1.0) * lech * 2.0), 0.0, 1.0), clampf(c.v * (1.0 + rng.randf_range(-1.0, 1.0) * lech * 2.0), 0.0, 1.0))
		mau.append(c)
		var vt := str(_mot((b.get("v", {}) as Dictionary).get(t, ""), rng))
		vai.append(VAI.find(vt) + 1)
		var bong := t in ["kim", "mu", "vien"]
		var v := float((b.get("vien", {}) as Dictionary).get(t, 0.0))
		so.append(Color(clampf(cu * (0.5 if bong else 1.0), 0.0, 1.0), clampf(ban * (0.4 if bong else 1.0), 0.0, 1.0), va if t in ["so_mi", "ghi_le", "khoac", "quan"] else 0.0, clampf(v, 0.0, 1.0)))
	d["mau"] = mau
	d["vai"] = vai
	d["so"] = so
	d["mu"] = str(_mot(b.get("mu_nu", b.get("mu", "")) if nu else b.get("mu", ""), rng))
	d["toc"] = "" if nu else str(_mot(b.get("toc", ""), rng))
	d["mat0"] = str(_mot(b.get("mat_nu" if nu else "mat", ""), rng))
	d["rau"] = float(b.get("rau", 0.35))
	d["nang"] = float(b.get("nang", 0.4))
	return d


static func _mac_dinh(t: String) -> Color:
	match t:
		"so_mi", "khan": return LANH
		"tat": return Color(0.76, 0.74, 0.68)
		"giay": return DA_NAU
		"day": return DA_NAU
		"mu": return NI_DEN
		"vien", "kim": return Color(0.80, 0.62, 0.30)
		"lot": return Color(0.46, 0.40, 0.32)
		"quan": return Color(0.34, 0.28, 0.22)
	return Color(0.32, 0.25, 0.18)


## Dict kiểu cũ (shirt, vest, sash, trousers, tall_boots, sleeves, hat…) → mã + màu đè, để các bộ đồ khai báo trong
## mã game trước đây vẫn dùng được. Trả {ma, k, de {kênh: màu}, mu}.
static func tu_cu(o: Dictionary, nu: bool) -> Dictionary:
	var ghi: Variant = o.get("vest")
	var cao := bool(o.get("tall_boots", false))
	var dai := bool(o.get("sleeves", true))
	var r := {"ma": "villager", "de": {}}
	var de: Dictionary = r["de"]
	if o.has("shirt"):
		de["so_mi"] = o["shirt"]
	if o.has("trousers"):
		de["quan"] = o["trousers"]
	if o.has("boots"):
		de["giay"] = o["boots"]
	if ghi != null:
		de["ghi_le"] = ghi
	if o.has("sash"):
		de["day"] = o["sash"]
		de["khan"] = o["sash"]
	if o.has("hat_color"):
		de["mu"] = o["hat_color"]
	if o.has("trim"):
		de["vien"] = o["trim"]
	if nu:
		r["k"] = "nu_bien" if cao else "nu_dan"
		if not cao:
			de.erase("khan")
	elif cao:
		r["k"] = "cuop_gile" if ghi != null else "cuop_khoac"
		if ghi == null:
			de["khoac"] = (o.get("shirt", LANH) as Color).darkened(0.35)
			de["so_mi"] = LANH
		else:
			de["day"] = DA_NAU
	elif ghi != null:
		r["k"] = "dan_gile" if dai else "tt_gile"
		de["khan"] = LANH_TRANG
	else:
		r["k"] = "dan_ao" if dai else "tt_xan"
	r["mu"] = {"tricorn": "ba_goc", "bandana": "khan_dau", "straw": "rom", "none": ""}.get(str(o.get("hat", "none")), str(o.get("hat", "")))
	return r
