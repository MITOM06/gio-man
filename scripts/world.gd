extends Node3D
## Thế giới game: dựng biển, đảo, tàu; điều phối các chế độ (cầm lái / đi bộ trên bờ, trên boong);
## lính gác, thuỷ thủ, áp mạn.

const BossAI := preload("res://scripts/boss_ai.gd")
const EnemyAI := preload("res://scripts/enemy_ai.gd")
const MAX_ENEMIES := 9
const ENEMY_TIER_STEPS := [-1, -1, 0, 0, 0, 1]   # chỉ econ_model.gd dùng: giả định người chơi chọn mồi cỡ quanh tàu mình
var spawn_tier := -1                              # kiểm thử: ép cỡ tàu địch (-1 = theo vùng biển)
const SPAWN_EVERY := 6.0                          # giây giữa hai lần thả tàu thường (khi chưa đủ MAX_ENEMIES)

## Các đảo. x, z, r tính bằng mét; port_angle = hướng cảng nhìn ra biển (độ, 0 = +X, 90 = +Z).
const ISLANDS := [
	{"id": "binh_minh", "name": "Đảo Bình Minh", "x": -150.0, "z": 350.0, "r": 300.0, "h": 42.0, "seed": 11,  # no-tr
		"port": "Cảng Bình Minh", "port_angle": -67.0, "chests": 0,  # no-tr
		"rumor": "Đảo Đầu Lâu ở phía bắc có rương chôn trong trại hải tặc. Đi thẳng hướng Bắc là tới."},
	{"id": "san_ho", "name": "Đảo San Hô", "x": 1800.0, "z": -1100.0, "r": 260.0, "h": 58.0, "seed": 23,  # no-tr
		"port": "Bến San Hô", "port_angle": 149.0, "chests": 1,  # no-tr
		"rumor": "Đảo Núi Lửa phía đông giấu nhiều vàng nhất, nhưng lính canh đông và có súng."},
	{"id": "ca_voi", "name": "Đảo Cá Voi", "x": -2100.0, "z": -1500.0, "r": 340.0, "h": 78.0, "seed": 37,  # no-tr
		"port": "Vịnh Cá Voi", "port_angle": 35.0, "chests": 1,  # no-tr
		"rumor": "Leo lên tháp quan sát trước khi vào trại: từ trên cao thấy hết lính gác và rương."},
	{"id": "rua", "name": "Đảo Rùa", "x": 1150.0, "z": 1800.0, "r": 180.0, "h": 30.0, "seed": 41, "chests": 2},  # no-tr
	{"id": "suong_mu", "name": "Đảo Sương Mù", "x": -1650.0, "z": 1900.0, "r": 230.0, "h": 55.0, "seed": 53, "chests": 2},  # no-tr
	{"id": "dau_lau", "name": "Đảo Đầu Lâu", "x": 300.0, "z": -2350.0, "r": 170.0, "h": 36.0, "seed": 67, "chests": 2, "chest_mult": 1.3},  # no-tr
	{"id": "nui_lua", "name": "Đảo Núi Lửa", "x": 2900.0, "z": 850.0, "r": 210.0, "h": 72.0, "seed": 79, "chests": 3, "chest_mult": 1.8},  # no-tr
	{"id": "cat_trang", "name": "Bãi Cát Trắng", "x": -3000.0, "z": 300.0, "r": 150.0, "h": 22.0, "seed": 83, "chests": 2},  # no-tr
	# --- Vành ngoài (bản đồ mở rộng, bán kính 5000 m). kind: kiểu đảo đặc biệt, xem island.gd _plan_biome. ---
	{"id": "gio_bac", "name": "Đảo Gió Bấc", "x": -3850.0, "z": -3450.0, "r": 280.0, "h": 52.0, "seed": 131,  # no-tr
		"port": "Cảng Gió Bấc", "port_angle": 42.0, "chests": 1,  # no-tr
		"rumor": "Đồn Đá Xám ở phía tây có pháo canh biển. Đừng neo tàu trong tầm bắn của nó."},
	{"id": "hoang_hon", "name": "Đảo Hoàng Hôn", "x": 4100.0, "z": 3700.0, "r": 270.0, "h": 46.0, "seed": 149,  # no-tr
		"port": "Bến Hoàng Hôn", "port_angle": -138.0, "chests": 1,  # no-tr
		"rumor": "Rạn Răng Cưa phía tây nông lắm: tàu lớn vào là mắc cạn, nhưng dưới nước có rương."},
	{"id": "rung_thieng", "name": "Đảo Rừng Thiêng", "x": 4600.0, "z": -2300.0, "r": 260.0, "h": 48.0, "seed": 163,  # no-tr
		"kind": "ruins", "chests": 0, "chest_mult": 1.5},
	{"id": "hoa_son", "name": "Đảo Hoả Sơn", "x": -200.0, "z": 4500.0, "r": 380.0, "h": 160.0, "seed": 179,  # no-tr
		"kind": "volcano", "chests": 2, "chest_mult": 2.0},
	{"id": "rang_cua", "name": "Rạn Răng Cưa", "x": 2450.0, "z": 5050.0, "r": 220.0, "h": 0.0, "seed": 191,  # no-tr
		"kind": "reef", "chests": 0},
	{"id": "hang_doi", "name": "Đảo Hang Dơi", "x": -4600.0, "z": 1000.0, "r": 150.0, "h": 30.0, "seed": 211,  # no-tr
		"kind": "cave", "cave_angle": 20.0, "chests": 0, "chest_mult": 1.6},
	{"id": "mui_kiem", "name": "Đảo Mũi Kiếm", "x": 1300.0, "z": -5000.0, "r": 230.0, "h": 34.0, "seed": 223,  # no-tr
		"kind": "fort", "fort_angle": 90.0, "chests": 0},
	{"id": "da_xam", "name": "Đảo Đá Xám", "x": -5000.0, "z": -1000.0, "r": 240.0, "h": 40.0, "seed": 239,  # no-tr
		"kind": "fort", "fort_angle": 10.0, "chests": 0},
	# Căn cứ của người chơi (thêm cuối danh sách để không xê dịch đảo cũ).
	{"id": "can_cu", "name": "Đảo Mỏ Neo", "x": -1000.0, "z": 950.0, "r": 150.0, "h": 20.0, "seed": 251,  # no-tr
		"kind": "home", "home_angle": -45.0, "chests": 0},
]
## O1 (30/11): đảo ở vùng biển mới (hải đồ nới bán kính 6100 -> 9500 m). Dựng SAU các điểm trên lục địa
## (world.islands = ISLANDS + mainland.site_defs + ISLANDS_FAR) để chỉ số đảo cũ trong save (last_port) không đổi.
const ISLANDS_FAR := [
	{"id": "may_trang", "name": "Đảo Mây Trắng", "x": -1500.0, "z": -8900.0, "r": 300.0, "h": 64.0, "seed": 401, "chests": 2, "chest_mult": 1.6},  # no-tr
	{"id": "chim_en", "name": "Hòn Chim Én", "x": 4900.0, "z": -7200.0, "r": 190.0, "h": 40.0, "seed": 409, "chests": 2, "chest_mult": 1.5},  # no-tr
	{"id": "thach_ban", "name": "Đảo Thạch Bàn", "x": 8300.0, "z": -4150.0, "r": 300.0, "h": 50.0, "seed": 419,  # no-tr
		"port": "Bến Thạch Bàn", "port_angle": 200.0, "chests": 1,  # no-tr
		"rumor": "Ngoài khơi phía bắc có Rạn Vỏ Ốc, cạn tới mức sóng vỡ trắng giữa biển. Đi vòng thì hơn."},
	{"id": "rung_duoc", "name": "Đảo Rừng Đước", "x": 9800.0, "z": 2300.0, "r": 260.0, "h": 26.0, "seed": 421, "kind": "ruins", "chests": 0, "chest_mult": 1.8},  # no-tr
	{"id": "sao_hom", "name": "Đảo Sao Hôm", "x": 7200.0, "z": 6700.0, "r": 240.0, "h": 44.0, "seed": 431, "chests": 2, "chest_mult": 1.7},  # no-tr
	{"id": "ganh_hen", "name": "Đảo Gành Hến", "x": -8000.0, "z": -5950.0, "r": 280.0, "h": 46.0, "seed": 433,  # no-tr
		"port": "Cảng Gành Hến", "port_angle": 40.0, "chests": 1,  # no-tr
		"rumor": "Tàu buôn Bạch Hải ghé Gành Hến lấy nước rồi mới vượt sang vùng biển phía đông. Hải tặc biết thế."},
	{"id": "vo_oc", "name": "Rạn Vỏ Ốc", "x": 2300.0, "z": -8600.0, "r": 220.0, "h": 0.0, "seed": 439, "kind": "reef", "chests": 0},  # no-tr
	{"id": "mat_bao", "name": "Đảo Mắt Bão", "x": 9500.0, "z": -1800.0, "r": 160.0, "h": 34.0, "seed": 443,  # no-tr
		"kind": "cave", "cave_angle": 160.0, "chests": 0, "chest_mult": 1.9},
	# 23/12: hải đồ nới 9500 -> 13500 m, thêm đảo cho vùng biển mới (nối vào CUỐI, chỉ số đảo cũ không đổi).
	{"id": "dua_xiem", "name": "Cồn Dừa Xiêm", "x": 6300.0, "z": 1000.0, "r": 200.0, "h": 26.0, "seed": 449, "aspect": 2.4, "chests": 2, "chest_mult": 1.5},  # no-tr
	{"id": "ngoc_bich", "name": "Đảo Ngọc Bích", "x": 3200.0, "z": 8300.0, "r": 280.0, "h": 48.0, "seed": 457,  # no-tr
		"port": "Bến Ngọc Bích", "port_angle": -100.0, "chests": 1,  # no-tr
		"rumor": "Phía đông nam Bến Ngọc Bích còn Đảo Chân Trời. Đi hết buồm cũng phải một lúc lâu mới tới."},
	{"id": "chan_troi", "name": "Đảo Chân Trời", "x": 6800.0, "z": 9800.0, "r": 260.0, "h": 70.0, "seed": 461, "aspect": 2.2, "chests": 3, "chest_mult": 2.0},  # no-tr
	{"id": "cot_buom", "name": "Đảo Cột Buồm", "x": 9600.0, "z": -6300.0, "r": 230.0, "h": 58.0, "seed": 463, "chests": 2, "chest_mult": 1.9},  # no-tr
	{"id": "ba_mom", "name": "Hòn Ba Mỏm", "x": -5000.0, "z": -7400.0, "r": 220.0, "h": 44.0, "seed": 467, "aspect": 2.3, "chests": 2, "chest_mult": 1.8},  # no-tr
	{"id": "hai_yen", "name": "Hòn Hải Yến", "x": -7600.0, "z": -2300.0, "r": 190.0, "h": 36.0, "seed": 479, "chests": 2, "chest_mult": 1.6},  # no-tr
	# 24/12: Băng Hải ở cực bắc — tuyết phủ trắng; Băng Nguyên có mặt biển đóng băng đi bộ được (nối CUỐI danh sách).
	{"id": "bang_nguyen", "name": "Đảo Băng Nguyên", "x": 0.0, "z": -11850.0, "r": 520.0, "h": 62.0, "seed": 521,  # no-tr
		"kind": "ice", "aspect": 1.5, "axis_angle": 270.0, "chests": 2, "chest_mult": 1.9},
	{"id": "tuyet_son", "name": "Đảo Tuyết Sơn", "x": -2900.0, "z": -11300.0, "r": 300.0, "h": 84.0, "seed": 523,  # no-tr
		"kind": "snow", "chests": 2, "chest_mult": 1.8},
	{"id": "thong_trang", "name": "Hòn Thông Trắng", "x": 2900.0, "z": -11500.0, "r": 220.0, "h": 40.0, "seed": 541,  # no-tr
		"kind": "snow", "chests": 2, "chest_mult": 1.6},
]

## Điểm lặn giữa biển: xác tàu đắm, rương, cá, cá mập. depth = độ sâu đáy (mét).
const DIVE_SITES := [
	{"id": "wreck_hai_au", "name": "Xác tàu Hải Âu", "x": 600.0, "z": -500.0, "depth": 16.0, "seed": 101, "chests": 1, "sharks": 0, "radius": 70.0},
	{"id": "wreck_trang_khuyet", "name": "Rạn Trăng Khuyết", "x": -900.0, "z": -350.0, "depth": 18.0, "seed": 102, "chests": 2, "sharks": 1, "radius": 70.0},
	{"id": "wreck_kim_long", "name": "Xác tàu Kim Long", "x": 1200.0, "z": 300.0, "depth": 20.0, "seed": 103, "chests": 2, "sharks": 1, "radius": 70.0},
	{"id": "wreck_bao_to", "name": "Xác tàu Bão Tố", "x": 1900.0, "z": 1700.0, "depth": 22.0, "seed": 104, "chests": 2, "sharks": 2, "radius": 70.0},
	{"id": "wreck_ca_map", "name": "Vực Cá Mập", "x": -500.0, "z": 2300.0, "depth": 24.0, "seed": 105, "chests": 3, "sharks": 3, "radius": 70.0},
	{"id": "reef_rang_cua", "name": "Vườn San Hô Răng Cưa", "x": 2900.0, "z": 4600.0, "depth": 8.0, "seed": 106, "chests": 1, "sharks": 0, "radius": 70.0},
	{"id": "wreck_hac_ma", "name": "Xác tàu Hắc Mã", "x": 2600.0, "z": -3000.0, "depth": 22.0, "seed": 107, "chests": 2, "sharks": 1, "radius": 70.0},
	{"id": "wreck_ngoc_trai", "name": "Xác tàu Ngọc Trai", "x": -2600.0, "z": 3200.0, "depth": 18.0, "seed": 108, "chests": 2, "sharks": 1, "radius": 70.0},
	{"id": "wreck_rong_bien", "name": "Vực Rồng Biển", "x": 4300.0, "z": 400.0, "depth": 28.0, "seed": 109, "chests": 3, "sharks": 3, "radius": 70.0},
	# O1: vùng biển mới.
	{"id": "wreck_thuong_thuyen", "name": "Xác thương thuyền Ngọc Lan", "x": 4900.0, "z": -4300.0, "depth": 24.0, "seed": 110, "chests": 3, "sharks": 2, "radius": 70.0},
	{"id": "vuc_bac", "name": "Vực Bắc Hải", "x": 200.0, "z": -7600.0, "depth": 30.0, "seed": 111, "chests": 3, "sharks": 3, "radius": 70.0},
	{"id": "wreck_hong_ha", "name": "Xác tàu Hồng Hà", "x": 6800.0, "z": 3700.0, "depth": 20.0, "seed": 112, "chests": 2, "sharks": 1, "radius": 70.0},
	# 23/12: vành ngoài cùng.
	{"id": "wreck_bach_duong", "name": "Xác tàu Bạch Dương", "x": -3200.0, "z": -10400.0, "depth": 24.0, "seed": 113, "chests": 3, "sharks": 2, "radius": 70.0},
	{"id": "vuc_dong", "name": "Vực Đông Hải", "x": 11800.0, "z": -200.0, "depth": 30.0, "seed": 114, "chests": 3, "sharks": 3, "radius": 70.0},
	{"id": "wreck_hoang_yen", "name": "Xác tàu Hoàng Yến", "x": 5200.0, "z": 9600.0, "depth": 20.0, "seed": 115, "chests": 2, "sharks": 2, "radius": 70.0},
	# AH12: các kiểu chỗ lặn khác (scripts/sunken_kit.gd). Luôn thêm vào CUỐI danh sách: thứ tự và id cũ giữ nguyên cho save.
	{"id": "den_than_bien", "name": "Đền Thần Biển", "kind": "temple", "x": -1340.0, "z": -1320.0, "depth": 22.0, "seed": 201, "chests": 1, "gold": [900], "pearls": 5, "sharks": 0, "radius": 80.0, "flat": 22.0},
	{"id": "bai_xuong_ca_voi", "name": "Bãi Xương Cá Voi", "kind": "whale", "x": 2570.0, "z": -1440.0, "depth": 17.0, "seed": 202, "chests": 1, "gold": [600], "pearls": 5, "sharks": 1, "radius": 75.0, "flat": 20.0},
	{"id": "thuyen_dai_dau_ran", "name": "Thuyền Dài Đầu Rắn", "kind": "longship", "x": -4510.0, "z": -9290.0, "depth": 16.0, "seed": 203, "chests": 1, "gold": [700], "pearls": 4, "sharks": 0, "radius": 70.0, "flat": 16.0},
	{"id": "chien_ham_vuong_mien", "name": "Xác chiến hạm Vương Miện", "kind": "warship", "x": 7400.0, "z": -1980.0, "depth": 21.0, "seed": 204, "chests": 1, "gold": [1000], "pearls": 4, "sharks": 2, "radius": 85.0, "flat": 28.0},
	{"id": "cang_chim_clement", "name": "Cảng chìm Port Clement", "kind": "harbour", "x": -10570.0, "z": -4100.0, "depth": 24.0, "seed": 205, "chests": 2, "gold": [600, 600], "pearls": 5, "sharks": 0, "radius": 90.0, "flat": 30.0, "map": true},
	{"id": "den_ran_long_vu", "name": "Đền Bậc Rắn Lông Vũ", "kind": "pyramid", "x": 7760.0, "z": 7960.0, "depth": 22.0, "seed": 206, "chests": 1, "gold": [900], "pearls": 5, "sharks": 0, "radius": 85.0, "flat": 22.0, "map": true},
	{"id": "tau_up_rosalind", "name": "Tàu buôn lật úp Rosalind", "kind": "capsized", "x": 13440.0, "z": 6030.0, "depth": 17.0, "seed": 207, "chests": 1, "gold": [800], "pearls": 4, "sharks": 1, "radius": 75.0, "flat": 18.0},
	{"id": "hang_san_ho_xanh", "name": "Hang San Hô Xanh", "kind": "cave", "x": 4130.0, "z": 2590.0, "depth": 20.0, "seed": 208, "chests": 1, "gold": [700], "pearls": 8, "sharks": 0, "radius": 75.0, "flat": 20.0},
	{"id": "hang_den_bien", "name": "Hang Đèn Biển", "kind": "cave", "x": -12020.0, "z": -8710.0, "depth": 21.0, "seed": 209, "chests": 1, "gold": [500], "pearls": 6, "sharks": 0, "radius": 75.0, "flat": 20.0},
	{"id": "nghia_dia_ca_voi", "name": "Nghĩa Địa Cá Voi", "kind": "whale", "x": 20130.0, "z": 870.0, "depth": 18.0, "seed": 210, "chests": 1, "gold": [500], "pearls": 6, "sharks": 2, "radius": 75.0, "flat": 20.0},
	{"id": "tau_up_marigold", "name": "Tàu buôn lật úp Marigold", "kind": "capsized", "x": -8570.0, "z": -11380.0, "depth": 18.0, "seed": 211, "chests": 1, "gold": [600], "pearls": 4, "sharks": 1, "radius": 75.0, "flat": 18.0},
]

enum Mode { SAIL, FOOT }

var mode := Mode.SAIL
var islands: Array = []
var sea_floor: SeaFloor        # đáy biển kín hải đồ, sinh vật biển khơi (AH14)
var crowds: Array = []         # Crowd ở từng thị trấn cảng
var civ: Civilians             # dân thường trúng đòn của người chơi, truy nã, hoảng loạn (AB4)
var enemies: Array = []
var loot: Array = []
var combatants: Array = []      # mọi Fighter + nhân vật người chơi
var player_ship: Ship
var character: PlayerCharacter
var hud: HUD
var ocean: Ocean
var ship_cam: Camera3D
var _cam_pin: Variant = null          # kịch bản thử: ghim camera lái tại Transform3D này (null = bình thường)

var cam_yaw := 0.0
var cam_pitch := 0.32
var cam_dist := 60.0
var _sail_clear := 1.0               # phần tay camera lái còn đi được (vướng địa hình thì < 1)
var _sail_zoom := 0.84              # hệ số lùi camera theo nấc buồm
var _prev_heading := 0.0
# Góc nhìn rộng (kiểu AC4): bấm quá nấc buồm cuối thì camera lùi ra một chút; bấm ngược lại thì về.
var cam_wide := 0            # 0 thường; 1 kéo gần từ nấc căng hết; -1 kéo gần khi buồm đã hạ
var _wide_k := 0.0
var _follow_heading := 0.0
var _land_opt: Dictionary = {}
var _foot_opt: Dictionary = {}
var _board_opt: Ship = null
var _land_island: Island = null
var _here_island: Island = null      # đảo nhân vật đang đứng (để dựng lính gác, đổi nhạc)
var _island_fighters: Array = []
var _boarding: Dictionary = {}
var _dead := false
var _dead_t := 0.0
var _dead_kind := ""
var _edge_warn := 0.0
var _spawn_t := 3.0
var _testing := false
var chart_keeper: ChartKeeper      # mở mây hải đồ, dấu kho báu trên đảo (AQ5)
var cutscene: Cutscene            # scripts/cutscene.gd: cảnh địch đầu hàng + cảnh sau khi chọn chiến lợi phẩm
var rest: Rest                  # ngủ (AC6-AC8) và tự lưu ngầm
## Kịch bản thử tua nhanh (robot chơi thử): _process đặt Engine.time_scale bằng số này; bảng tạm dừng / cài đặt vẫn đứng hình.
var test_speed := 1.0
var _stealth_target: Fighter = null
var silent: SilentKill          # AN2: kéo ngã khỏi mép, kéo vào bụi
var estate: Plantation          # AN3: đồn điền, kho khoá, chuông báo động
var lurk: Lurk                  # AN1: nấp trong rơm, lẫn vào đám đông, móc túi, nghe lỏm
var tail: TailJob               # AN1: hợp đồng bám theo người đưa tin
var _pull := {}
var _drop_target: Fighter = null   # lính ở dưới, lao xuống hạ được (T1)
var _whistle_cd := 0.0
var screen_fx: CanvasLayer          # viền đỏ / mũi chỉ hướng khi trúng đòn (V1)
var _coin_buf := 0
var _coin_t := 0.0
var dive_sites: Array = []      # các DiveSite
var hunt: Node = null           # scripts/hunt.gd: săn cá lớn bằng xuồng
var landing: Landing             # scripts/landing.gd: đổ bộ lên bờ bằng xuồng / bơi, anh em đi theo
var wildlife: Wildlife = null   # scripts/wildlife.gd: thú hoang trên đảo
var forts: Array = []           # các Fort (scripts/fort.gd), dựng từ Island.fort_site
var _env: Environment
var atmos: Atmos               # trời, mây, màu nắng (scripts/atmos.gd)
var _sun: DirectionalLight3D
var _water_k := 0.0             # 0 = camera trên mặt nước, 1 = dưới nước
var _hold_k := 0.0              # 1 = đang ở khoang dưới
var _site_hint := 0.0
## Ánh sáng nền (trên mặt nước). Chu kỳ ngày đêm (scripts/daynight.gd) ghi vào đây; cảnh dưới nước pha từ đây.
var sky_base := {"sun": 1.25, "sun_color": Color(1.0, 0.96, 0.88), "fog_color": Color(0.66, 0.80, 0.92), "fog_density": 0.00028}
## Hệ số tầm nhìn của lính gác (đêm tối thì nhỏ hơn 1).
var vision_scale := 1.0
var quests: Node = null       # scripts/quests.gd (nếu có)
var daynight: Node = null     # scripts/daynight.gd (nếu có)
var weather: Node = null      # scripts/weather.gd (nếu có)
var ambience: Node = null     # scripts/ambience.gd (nếu có): âm nền theo vùng + tự chọn nhạc
var bottles: Node = null      # scripts/bottles.gd: chai thư trôi dạt (phím L)
var mainland: Mainland        # lục địa tây nam (scripts/mainland.gd)
var waysides: Waysides        # nơi đáng ghé bên đường trên lục địa (scripts/waysides.gd)
var inland: Inland            # đường Thung Mây vào sâu đất liền + Đền Thuyền Đá (scripts/inland.gd, temple.gd)
var crew_song: CrewSong       # AN5: thuỷ thủ hát trên tàu (scripts/crew_song.gd)
var plank: Plank              # AQ2: xử tù binh trên ván cầu (scripts/plank.gd)
var convoy: Convoy            # AN5: đoàn tàu chở hàng (scripts/convoy.gd)
var lighthouses: Lighthouses  # hải đăng (scripts/lighthouse.gd)
var ruins: Ruins              # công trình cổ để khám phá (scripts/ruins.gd)
var frost: Frost              # tàu kẹt băng và đền trong tuyết (scripts/frost.gd)
var north: NorthTribe         # trại du mục Sao Bắc (scripts/north_tribe.gd)
var street: Street            # giếng, ghế, cáo thị, chuông, quầy ăn, xe ngựa (scripts/street.gd)
var halls: Halls              # toà thị chính, nhà thờ, nhà hội vào được (scripts/halls.gd)
var _edge_foot_t := 0.0


func _ready() -> void:
	ship_guard = ShipGuard.new()
	ship_guard.w = self
	_testing = OS.get_environment("GM_SCENE") != ""
	foe_grapple = not _testing
	if OS.get_environment("GM_I18N") != "" or OS.get_environment("GM_SCENE") == "i18n":
		add_child((load("res://tools/i18n_dump.gd") as Script).new())   # soát chữ tiếng Việt còn sót (tools/i18n_dump.gd)
	get_window().title = Game.TITLE
	LoadScreen.at(0.0, 0.03, 500, tr("Trải hải đồ"))
	_setup_input()
	_setup_env()
	FX.prewarm()
	FX.warm_up(self)
	screen_fx = preload("res://scripts/screen_fx.gd").new()
	screen_fx.world = self
	add_child(screen_fx)
	var spray := preload("res://scripts/bow_spray.gd").new()
	spray.name = "BowSpray"
	spray.world = self
	add_child(spray)
	ocean = Ocean.new()
	add_child(ocean)
	var t0 := Time.get_ticks_msec()
	GeoKit.defer_begin()   # AG2: tangent / gộp đỉnh của các cụm công trình tính ở luồng phụ trong lúc dựng tiếp
	LoadScreen.at(0.03, 0.05, 460, tr("Dựng lục địa"))
	mainland = Mainland.new()
	add_child(mainland)
	mainland.setup(self)
	LoadScreen.ink(mainland.map_outline())
	Island.mainland = mainland
	# Các điểm trên bờ lục địa (thủ phủ, đồn, làng) nối vào CUỐI danh sách đảo: chỉ số đảo cũ không đổi.
	var t_main := Time.get_ticks_msec() - t0
	var t_sites := 0
	var all_defs: Array = ISLANDS + mainland.site_defs + ISLANDS_FAR
	for d: Dictionary in all_defs:
		var t1 := Time.get_ticks_msec()
		LoadScreen.at(lerpf(0.05, 0.70, islands.size() / float(all_defs.size())), lerpf(0.05, 0.70, (islands.size() + 1.0) / all_defs.size()), 250, tr("Dựng %s") % tr(str(d["name"])))
		var isl := Island.new()
		add_child(isl)
		isl.setup(d.duplicate(true))
		islands.append(isl)
		if bool(d.get("main", false)):
			t_sites += Time.get_ticks_msec() - t1
	LoadScreen.at(0.70, 0.71, 120, tr("Dựng nhà cửa"))
	GeoKit.join()
	for isl_v: Island in islands:
		isl_v.apply_view_ranges()   # đọc AABB của mesh nên phải sau join()
	mainland.register_sites(islands.filter(func(i: Island) -> bool: return bool(i.def.get("main", false))))
	# AF5: đảo lớn phía đông (scripts/big_isle.gd) nối vào CUỐI danh sách. Lúc này chỉ lập kế hoạch (dáng đảo, vị trí
	# cảng và các nơi); nhà cửa, người dựng dần khi tàu tới gần rồi báo lại qua big_isle_built().
	var t_big := Time.get_ticks_msec()
	for d_big: Dictionary in BigIsle.DEFS:
		var big := BigIsle.new()
		big.world = self
		add_child(big)
		big.setup(d_big.duplicate(true))
		islands.append(big)
		LoadScreen.ink(big.outline)
	t_big = Time.get_ticks_msec() - t_big
	# AS2: đảo nhỏ lấp vùng biển trống (scripts/small_isles.gd), nối SAU đảo lớn: chỉ số đảo cũ trong save không đổi.
	var t_small := Time.get_ticks_msec()
	var first := islands.size()
	GeoKit.defer_begin()
	for d_small: Dictionary in SmallIsles.DEFS:
		LoadScreen.at(lerpf(0.71, 0.77, (islands.size() - first) / float(SmallIsles.DEFS.size())), lerpf(0.71, 0.77, (islands.size() - first + 1) / float(SmallIsles.DEFS.size())), 200, tr("Dựng %s") % tr(str(d_small["name"])))
		var sm := Island.new()
		add_child(sm)
		sm.setup(d_small.duplicate(true))
		islands.append(sm)
	GeoKit.join()
	for sm2: Island in islands.slice(first):
		sm2.apply_view_ranges()
	t_small = Time.get_ticks_msec() - t_small
	print("Dựng đảo: ", Time.get_ticks_msec() - t0, " ms (lục địa ", t_main, " ms, các điểm trên bờ ", t_sites, " ms, đảo lớn ", t_big, " ms, đảo nhỏ ", t_small, " ms)")  # no-tr
	LoadScreen.at(0.77, 0.78, 50, tr("Gọi dân ra phố"))
	# Đám đông + lính tuần ở mọi thị trấn cảng (crowd.gd tự lo hoảng loạn / truy nã).
	for isl_c: Island in islands:
		if isl_c.deferred:
			continue          # đảo lớn chưa dựng nhà cửa: big_isle_built() lo
		if isl_c.has_port or not isl_c.walk_pts.is_empty():
			var cr := Crowd.new()
			cr.name = "Crowd_" + str(isl_c.def.get("id", isl_c.name))
			add_child(cr)
			cr.setup(self, isl_c)
			crowds.append(cr)
			LoadScreen.tick()

	LoadScreen.at(0.78, 0.90, 2400, tr("Thả cá, thả thú"))
	_build_sea_life()
	LoadScreen.tick()
	_build_forts()
	LoadScreen.tick()
	_build_port_flags()
	_build_batteries()
	LoadScreen.tick()
	if ResourceLoader.exists("res://scripts/hunt.gd"):
		hunt = (load("res://scripts/hunt.gd") as Script).new()
		add_child(hunt)
		hunt.call("setup", self)
	LoadScreen.tick()
	wildlife = Wildlife.new()
	add_child(wildlife)
	wildlife.setup(self)
	if ResourceLoader.exists("res://scripts/daynight.gd"):
		daynight = (load("res://scripts/daynight.gd") as Script).new()
		add_child(daynight)
		daynight.call("setup", self, _env, _sun)
	if ResourceLoader.exists("res://scripts/weather.gd"):
		weather = (load("res://scripts/weather.gd") as Script).new()
		add_child(weather)
		weather.call("setup", self, _env, _sun)
	if ResourceLoader.exists("res://scripts/ambience.gd"):
		ambience = (load("res://scripts/ambience.gd") as Script).new()
		add_child(ambience)
		ambience.call("setup", self)

	var snow := preload("res://scripts/snowfall.gd").new()
	snow.name = "Snow"
	snow.world = self
	add_child(snow)
	LoadScreen.tick()
	var grass := GrassField.new()
	add_child(grass)
	grass.setup(self)

	LoadScreen.at(0.90, 0.92, 290, tr("Gọi thuỷ thủ lên tàu"))
	character = PlayerCharacter.new()
	character.world = self
	add_child(character)
	combatants.append(character)
	add_child(Bodies.new(self))   # người không đi xuyên qua nhau (U2)
	silent = SilentKill.new(self)
	add_child(silent)
	lurk = Lurk.new(self)
	add_child(lurk)
	estate = Plantation.new(self)
	add_child(estate)
	civ = Civilians.new(self)
	add_child(civ)
	apply_gear()
	for isl: Island in islands:
		for n: Node in isl.npcs:
			n.set("look_target", character)

	ship_cam = Camera3D.new()
	ship_cam.far = 7000.0
	ship_cam.near = 0.4
	ship_cam.fov = 60.0
	add_child(ship_cam)

	hud = HUD.new()
	hud.world = self
	add_child(hud)
	cutscene = Cutscene.new()
	cutscene.world = self
	cutscene.enabled = not _testing
	add_child(cutscene)
	plank = Plank.new()
	plank.world = self
	plank.enabled = not _testing
	add_child(plank)
	rest = Rest.new()
	rest.world = self
	add_child(rest)
	landing = Landing.new()
	landing.world = self
	landing.enabled = not _testing
	add_child(landing)
	if ResourceLoader.exists("res://scripts/quests.gd"):
		quests = (load("res://scripts/quests.gd") as Script).new()
		quests.set("world", self)
		add_child(quests)
	if ResourceLoader.exists("res://scripts/bottles.gd"):
		bottles = (load("res://scripts/bottles.gd") as Script).new()
		add_child(bottles)
		bottles.call("setup", self)
	LoadScreen.at(0.92, 0.94, 350, tr("Dựng đường sá, công trình cổ"))
	ruins = Ruins.new()
	add_child(ruins)
	ruins.setup(self)
	lighthouses = Lighthouses.new()
	add_child(lighthouses)
	lighthouses.setup(self)
	convoy = Convoy.new()
	add_child(convoy)
	convoy.setup(self)
	crew_song = CrewSong.new()
	add_child(crew_song)
	crew_song.setup(self)
	# Trước waysides: đường Thung Mây phải có trong Mainland thì các nơi ven đường mới tránh nó.
	inland = Inland.new()
	add_child(inland)
	inland.setup(self)
	waysides = Waysides.new()
	add_child(waysides)
	waysides.setup(self)
	frost = Frost.new()
	add_child(frost)
	frost.setup(self)
	GeoKit.defer_end()
	north = NorthTribe.new()
	add_child(north)
	north.setup(self)
	halls = Halls.new()
	add_child(halls)
	halls.setup(self)
	street = Street.new()
	add_child(street)
	street.setup(self)
	chart_keeper = ChartKeeper.new(self)
	add_child(chart_keeper)

	LoadScreen.at(0.94, 1.0, 1100, tr("Dựng tàu"))
	Game.where = nearest_port
	var start: Island = _port_island(Game.exit_port if Game.exit_port >= 0 else Game.last_port)
	_spawn_player_ship(start.mooring)
	player_ship.global_transform = mooring_for(start, player_ship)      # tàu lớn thì đậu xa cầu hơn
	LoadScreen.tick()
	_land_island = start
	_enter_sail()
	LoadScreen.tick()
	mainland.prepare(player_ship.global_position)
	for i in MAX_ENEMIES - 2:
		LoadScreen.tick()
		_spawn_enemy(false)

	_music("music_main")
	Game.say(tr("Chào thuyền trưởng. Nhấn W để nhổ neo và kéo buồm."))
	LoadScreen.finish()
	if _testing:
		_run_scenario.call_deferred()


func _music(track: String) -> void:
	if ambience != null:
		return   # scripts/ambience.gd tự chọn nhạc theo vùng / trận đánh
	if Sfx.has_method("music"):
		Sfx.call("music", track)


# ---------- Khởi tạo ----------

func _add_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _add_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _setup_input() -> void:
	_add_key("move_fwd", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("fire_left", KEY_Q)
	_add_key("fire_right", KEY_E)
	_add_key("interact", KEY_F)
	_add_key("jump", KEY_SPACE)
	_add_key("sprint", KEY_SHIFT)
	_add_key("crouch", KEY_C)
	_add_key("block", KEY_Q)
	_add_key("leave_helm", KEY_R)
	_add_key("blade", KEY_R)       # cùng phím R: cầm lái thì rời lái, đi bộ thì rút / tra kiếm
	_add_key("board", KEY_G)
	_add_key("plant", KEY_G)       # cùng phím G: cầm lái thì áp mạn, đi bộ trên tàu địch thì gài thuốc nổ
	_add_key("mortar", KEY_T)
	_add_key("whistle", KEY_T)     # cùng phím T: cầm lái thì pháo cối, đi bộ thì huýt sáo
	_add_key("map", KEY_M)
	_add_key("combat", KEY_V)
	_add_key("mates", KEY_P)
	_add_key("spy", KEY_Z)
	_add_key("ammo", KEY_X)
	_add_key("barrel", KEY_B)
	_add_key("weapon_melee", KEY_1)
	_add_key("weapon_gun", KEY_2)
	_add_key("tool_next", KEY_3)
	_add_key("heal", KEY_4)
	_add_key("tool_use", KEY_E)     # đi bộ: dùng đồ lén lút (cầm lái thì E vẫn là bắn mạn phải)
	_add_key("help", KEY_H)
	_add_key("eat", KEY_X)          # trên bờ / boong: ăn thịt; ở bếp tàu: nấu thịt cho anh em (X lúc cầm lái vẫn là đổi đạn)
	_add_key("pause", KEY_ESCAPE)
	_add_mouse("aim", MOUSE_BUTTON_RIGHT)


func _exit_tree() -> void:
	ShipBuilder.drop_job()
	WornGear.drain()
	FX.release()
	SeaPatch.release()
	BigFish.release()
	PowderKeg.release()
	Island.mainland = null


func _setup_env() -> void:
	atmos = Atmos.new()
	add_child(atmos)
	_env = atmos.build()
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = Atmos.make_sun()
	add_child(_sun)
	Settings.apply_env(_env, _sun)
	Settings.changed.connect(func() -> void: Settings.apply_env(_env, _sun))


## Điểm lặn và cá ven đảo. Script của phần này có thể chưa có (đang phát triển) nên nạp động.
func _build_sea_life() -> void:
	sea_floor = SeaFloor.new()
	add_child(sea_floor)
	var caves := SmugglerCave.place_all(self)
	LoadScreen.tick()
	sea_floor.setup(self, DIVE_SITES + caves)
	LoadScreen.tick()
	SmugglerCave.build_all(self, caves)
	LoadScreen.tick()
	if ResourceLoader.exists("res://scripts/dive_site.gd"):
		var site_script: Script = load("res://scripts/dive_site.gd")
		for d: Dictionary in DIVE_SITES:
			var site: Node3D = site_script.new()
			add_child(site)
			site.call("setup", d.duplicate(true))
			dive_sites.append(site)
			LoadScreen.tick()
			for sh: Node in site.get("sharks"):
				combatants.append(sh)
	if ResourceLoader.exists("res://scripts/sealife.gd"):
		var sl: Variant = load("res://scripts/sealife.gd")
		var has := false
		if sl is Script:
			for m: Dictionary in (sl as Script).get_script_method_list():
				if m["name"] == "shore_schools":
					has = true
		if has:
			for isl: Island in islands:
				LoadScreen.tick()
				var schools: Variant = sl.shore_schools(isl, 2)
				if schools is Array:
					for sc: Node in schools:
						add_child(sc)


func _nearest_site(p: Vector3, extra := 0.0) -> Node3D:
	for site: Node3D in dive_sites:
		var d: Dictionary = site.get("def")
		if Vector2(p.x - float(d["x"]), p.z - float(d["z"])).length() < float(d["radius"]) + extra:
			return site
	return null


## Đầu người bơi ở p có đang trong túi khí dưới nước không (AH12: lòng tàu úp).
func in_air_pocket(p: Vector3) -> bool:
	if SmugglerCave.air_at(p):
		hint("cave_pocket", tr("Vòm hang còn đọng không khí: ngoi đầu lên đây là thở được."))
		return true
	if not DiveSite.air_at(dive_sites, p):
		return false
	hint("air_pocket", tr("Túi khí dưới lòng tàu úp: ngoi đầu lên đây là thở được."))
	return true


func _island_at(p: Vector3) -> Island:
	for isl: Island in islands:
		if isl.near(p, isl.radius * 0.2):
			return isl
	return null


## Gợi ý lần đầu: mỗi id chỉ hiện một lần trong cả hành trình (lưu trong Game.hints). Trả true nếu vừa hiện.
func hint(id: String, text: String) -> bool:
	if _testing and OS.get_environment("GM_HINTS") == "":
		return false
	if Game.hints.has(id):
		return false
	Game.hints.append(id)
	Game.say(text)
	Game.save_game()
	return true


## Người chơi vừa xuống nước (lội từ bờ hoặc nhảy từ tàu).
func on_enter_water() -> void:
	hud.dismiss_toast(tr("Điểm lặn ngay bên dưới"))
	for site: Node3D in dive_sites:
		site.call("set_target", character)
	if hint("water", tr("Dưới nước: giữ C để lặn, giữ Space để ngoi lên, Shift bơi nhanh. Coi chừng thanh hơi thở.")):
		return
	var site2 := _nearest_site(character.global_position, 40.0)
	if site2 != null:
		Game.say(tr("%s: giữ C để lặn xuống.") % tr(str((site2.get("def") as Dictionary)["name"])))


## Người chơi bơi vào bờ.
func on_reach_land() -> void:
	for site: Node3D in dive_sites:
		site.call("set_target", null)
	_update_presence()


## Các tàu ở gần (để nhân vật đáp xuống / bám mạn): tàu mình + tàu địch trong bán kính r.
func nearby_ships(pos: Vector3, r: float) -> Array:
	var out: Array = []
	for sh: Variant in [player_ship] + enemies:
		if not is_instance_valid(sh):
			continue
		var s := sh as Ship
		if s.sinking:
			continue
		if Vector2(s.global_position.x - pos.x, s.global_position.z - pos.z).length() < r + s.half_len:
			out.append(s)
	return out


## Đang áp mạn: con tàu nằm sát mạn `side` của tàu s (để đu dây sang), hoặc null.
func boarding_partner(s: Ship, side: float) -> Variant:
	if _boarding.is_empty():
		return _prize_partner(s, side)
	var e: Ship = _boarding["enemy"]
	var bside: float = _boarding["side"]
	# Đang kéo móc mà còn xa hay còn lệch hàng thì chưa đu dây sang được.
	if not is_instance_valid(e) or (hauling() and not (_boarding["grapple"] as Grapple).swingable()):
		return null
	if s == player_ship and side == bside:
		return e
	if s == e and side == -bside:
		return player_ship
	return null


## AT3.1: hết trận rồi, tàu vừa chiếm còn cháy sát mạn: vẫn leo qua leo lại được cho tới khi nó nổ.
func _prize_partner(s: Ship, side: float) -> Variant:
	var d := doomed_near()
	if d == null or (s != player_ship and s != d.ship):
		return null
	var to := (d.ship if s == player_ship else player_ship).global_position - s.global_position
	if signf(to.dot(s.right())) != side:
		return null
	return d.ship if s == player_ship else player_ship


## Tàu vừa chiếm đang cháy nằm sát mạn tàu mình (null nếu không có).
func doomed_near() -> DoomedFuse:
	for e_v: Variant in enemies:
		if is_instance_valid(e_v) and (e_v as Ship).has_meta("doomed"):
			var d := (e_v as Ship).get_meta("doomed") as DoomedFuse
			if d != null and d.beside(player_ship):
				return d
	return null


## Vừa phóng từ tàu cháy về: đứng trên boong tàu mình, sát mạn phía side.
func land_on_own_deck(side: float) -> void:
	var g := ShipLayout.gangway(player_ship.prof, side)
	_enter_deck(g - Vector3(side * 0.8, 0, 0), side * PI * 0.5)


## Nhân vật vừa lên một con tàu (đáp xuống boong / bám mạn).
func on_boarded_ship(s: Ship) -> void:
	for site: Node3D in dive_sites:
		site.call("set_target", null)
	mode = Mode.FOOT
	if s == player_ship and _here_island == null:
		_music("music_sea")


## Nhân vật vừa rời một con tàu (nhảy qua lan can, buông tay khỏi mạn).
func on_left_ship(s: Ship) -> void:
	# Thuyền trưởng rời tàu thì thuỷ thủ hạ buồm thả neo, tàu không trôi đi mất.
	if s == player_ship and _boarding.is_empty():
		s.sail_level = 0
		s.anchored = true


## Xem nhân vật đang ở đảo nào; đổi đảo thì dựng lính gác, ghi hải đồ, đổi nhạc.
func _update_presence() -> void:
	var ch := character
	var isl: Island = null
	if ch.active and ch.ship == null and ch.level != "swim" and ch.level != "dive":
		isl = _island_at(ch.global_position)
	if isl == null:
		# Đi xa đảo (lên tàu và tàu đã rời đi) thì dọn lính gác.
		if _here_island != null and is_instance_valid(player_ship):
			var far := not _here_island.near(player_ship.global_position, 300.0)
			if far and (ch.ship != null or not ch.active):
				_clear_island_fighters()
				_here_island = null
		return
	if isl == _here_island:
		return
	_here_island = isl
	_land_island = isl
	hint("land", tr("Trên bờ: C để cúi lén, chuột trái chém, giữ chuột phải ngắm súng. Giữ Shift chạy vào tường để leo."))
	_discover(isl)
	_spawn_island_fighters(isl)
	quest_event("on_island_arrive", [isl])
	if isl.has_port:
		Game.last_port = islands.find(isl)
		_music("music_town")
	else:
		_music("music_sea")


## Nhảy từ mạn tàu (hoặc từ chòi quan sát) xuống biển.## Nhảy từ mạn tàu (hoặc từ chòi quan sát) xuống biển.
func _dive_off_ship(side: float) -> void:
	var s := character.ship
	if s == null:
		return
	if s == player_ship:
		s.sail_level = 0
		s.anchored = true
	var lz := character.local.z
	var out := s.global_transform.basis.x * side
	var g := s.visual.to_global(Vector3(0, 0, lz))
	var to := g + out * (s.half_beam + 3.5)
	to.y = Waves.height(to.x, to.z)
	character.dive_to(to)


func on_mast_dive() -> void:
	var side := signf(character.local.x)
	_dive_off_ship(side if side != 0.0 else 1.0)
	Game.say(tr("Lao xuống biển!"))


# ---------- Truy vấn dùng chung ----------

## Đảo có cảng theo chỉ số trong `islands` (chỉ số sai / đảo không có cảng thì về Cảng Bình Minh).
func _port_island(idx: int) -> Island:
	if idx >= 0 and idx < islands.size() and (islands[idx] as Island).has_port:
		return islands[idx]
	return islands[0]


## Mặt đất tại p; ngoài khơi là đáy biển thật (scripts/sea_floor.gd).
func terrain_height(p: Vector3) -> float:
	var h := land_height(p)
	return h if h > -9.5 or sea_floor == null else sea_floor.at(p.x, p.z)


## Mặt đứng được của người đi bộ có độ cao chân `from`: đất, hoặc mặt cầu tàu nếu chân đang ngang tầm cầu (đứng dưới bãi
## cạnh cầu thì không nhảy vọt lên). Tàu thuyền không dùng hàm này: với tàu, cầu tàu không phải là cạn.
func walk_height(p: Vector3, from := INF) -> float:
	var h := terrain_height(p)
	if h >= Island.PIER_Y or from < Island.PIER_Y - 0.6:
		return h
	for isl: Island in islands:
		if isl.has_port and absf(isl.position.x - p.x) < isl.bound + 90.0 and absf(isl.position.z - p.z) < isl.bound + 90.0 and isl.on_pier(p.x, p.z):
			return Island.PIER_Y
	return h


## Như trên nhưng không tính đáy biển khơi (trả -30): đủ và rẻ cho việc lái tàu tránh cạn.
## bare: chỉ đất đá, bỏ sàn nhà / gác trong công trình (dò vách leo được: sàn gác sau tường không phải vách đất).
func land_height(p: Vector3, bare := false) -> float:
	var best := -30.0
	for isl: Island in islands:
		var dx := p.x - isl.position.x
		var dz := p.z - isl.position.z
		var lim := isl.bound * 1.35
		if dx * dx + dz * dz < lim * lim:
			best = maxf(best, isl.height_at(p.x, p.z))
	if mainland != null:
		best = maxf(best, mainland.surface_height(p.x, p.z))
	if inland != null:
		best = inland.floor_at(p, best)
	if halls != null and not bare:
		best = halls.floor_at(p, best)
	best = SmugglerCave.floor_at(p, best)
	return best


func is_open_sea(p: Vector3, margin: float) -> bool:
	for isl: Island in islands:
		if isl.near(p, margin):
			return false
	if mainland != null and mainland.sdist(p.x, p.z) > -margin - 60.0:
		return false
	return true


## Đang trên xuồng săn.
func on_shore() -> bool:
	return mode == Mode.FOOT and character.active and character.ship == null and character.level != "dive"


func hunting() -> bool:
	return hunt != null and bool(hunt.get("active"))


func hunt_set_panel(text: String) -> void:
	if hud.has_method("set_hunt"):
		hud.call("set_hunt", text)


## Thuyền trưởng xuống xuồng săn (đang cầm lái hay đang đứng trên boong đều được).
func hunt_leave_ship() -> void:
	mode = Mode.SAIL
	if character.active:
		character.set_active(false)


## Hết chuyến săn: về đúng trạng thái trước khi đi (from do hunt.gd ghi: đứng trên boong hay cầm lái, buồm, neo).
func hunt_finish_aboard(from := {}) -> void:
	if not is_instance_valid(player_ship):
		return
	if bool(from.get("foot", false)) and str(from.get("level", "")) == "deck":
		_enter_deck(from.local, float(from.yaw))
	elif bool(from.get("foot", false)):
		_enter_deck(ShipLayout.gangway(player_ship.prof, 1.0) - Vector3(0.8, 0, 0), -PI * 0.5)
	else:
		_enter_sail()
	player_ship.sail_level = int(from.get("sail", 0))
	player_ship.anchored = bool(from.get("anchored", true))


## Thuỷ thủ chèo xuồng săn bị cá cắn chết khi bơi về: cùng luật với thuỷ thủ tử trận.
func hunt_crew_lost(id: int) -> void:
	if id >= 0:
		add_morale(-60.0 / maxf(8.0, float(Game.crew.size())))
		Crew.remove(id)
	Game.say(tr("Một thuỷ thủ tử trận."))


## Xuồng săn vỡ: người rơi xuống nước và tự bơi.
func hunt_finish_in_water(pos: Vector3) -> void:
	mode = Mode.FOOT
	character.set_active(true)
	character.enter_water(pos, 0.0)
	on_enter_water()


func focus_position() -> Vector3:
	if hunting() and hunt.get("boat") != null:
		return (hunt.get("boat") as Node3D).global_position
	if mode == Mode.FOOT:
		return character.global_position
	if is_instance_valid(player_ship):
		return player_ship.global_position
	return Vector3.ZERO


func player_at_sea() -> bool:
	return mode == Mode.SAIL and not _dead


const ABSENT_R := 900.0          # đi xa tàu hơn chừng này thì địch để yên con tàu vắng chủ


## Địch có còn đánh tàu mình không: cầm lái, đang trên tàu (rời bánh lái địch không tha), đang áp mạn, hoặc
## thuyền trưởng ở gần đó trên bờ / dưới nước (AE8: tàu đậu vẫn bị đánh, thuỷ thủ và pháo cảng bắn trả).
func player_ship_engaged() -> bool:
	if _dead:
		return false
	if player_captain_aboard() or not _boarding.is_empty():
		return true
	return character.active and not hunting() and is_instance_valid(player_ship) and character.global_position.distance_to(player_ship.global_position) < ABSENT_R


func player_captain_aboard() -> bool:
	return mode == Mode.SAIL or (character.active and character.ship == player_ship)


## Người chơi đang ở trên một con tàu (cầm lái hoặc đi trên boong)?
func player_aboard() -> bool:
	return mode == Mode.SAIL or character.ship != null


func ui_blocked() -> bool:
	return hud.modal != "" or _dead or swivel_at >= 0 or gun_at.x >= 0 or stern_at or halls != null and (halls.homes.busy() or halls.inn.busy())


var _foe_cache := {}
var _foe_frame := -1


## Đối thủ trong cùng không gian (một tàu / đất liền), tính một lần mỗi khung vật lý cho mỗi (không gian, phe).
## is_enemy = người hỏi thuộc phe địch. asker = bỏ người này ra (null: khỏi xét, vì người hỏi vốn không nằm trong phe kia). Kết quả dùng chung: không được sửa mảng trả về.
func foes_cached(key: int, is_enemy: bool, asker: Node) -> Array:
	var f := Engine.get_physics_frames()
	if f != _foe_frame:
		_foe_frame = f
		_foe_cache.clear()
		for o_v in combatants:
			if not is_instance_valid(o_v):
				continue
			var o: Node = o_v
			if not bool(o.get("alive")) or (o == character and not character.active):
				continue
			var t := str(o.get("team"))
			var k := Vector2i(int(o.call("space_key")), 1 if t == "enemy" else 0)
			if not _foe_cache.has(k):
				_foe_cache[k] = []
			(_foe_cache[k] as Array).append(o)
	# Địch đánh phe không phải địch, và ngược lại.
	var out: Array = _foe_cache.get(Vector2i(key, 0 if is_enemy else 1), [])
	if asker != null and asker in out:
		out = out.filter(func(o: Node) -> bool: return o != asker)
	return out


func foes_of(c: Node) -> Array:
	var out: Array = foes_cached(int(c.call("space_key")), str(c.get("team")) == "enemy", null).filter(func(o: Variant) -> bool:
		return is_instance_valid(o) and o != c and bool(o.get("alive")) and (o != character or character.active))
	# Người chơi leo lên chòi: đánh được xạ thủ đứng trên đó (họ không chung "không gian" với người trên boong).
	if c == character and character.level == "top":
		for o2_v in combatants:
			if is_instance_valid(o2_v) and o2_v is Sniper and o2_v.alive and o2_v.team == "enemy" and o2_v.ship == character.ship \
					and o2_v.position.distance_to(character.space_pos()) < 3.0:
				out.append(o2_v)
	return out


func island_list(isl: Island, key: String) -> Array:
	if isl == null or not is_instance_valid(isl):
		return []
	var v: Variant = isl.get(key)
	return v if v is Array else []


func in_bush(p: Vector3) -> bool:
	if inland != null and inland.in_bush(p):
		return true
	for b: Dictionary in island_list(_land_island, "bushes"):
		var c: Vector3 = b["pos"]
		if Vector2(p.x - c.x, p.z - c.z).length() < float(b["radius"]):
			return true
	return false


## Đường nhìn có bị khói, đồi (lấy mẫu độ cao địa hình dọc đường), nhà cửa hay vật đặc che không.
func line_clear(a: Vector3, b: Vector3) -> bool:
	if in_smoke(a, b):
		return false
	if inland != null and not inland.sight_clear(a, b):
		return false
	if halls != null and not halls.sight_clear(a, b):
		return false
	for i in range(1, 7):
		var q := a.lerp(b, i / 7.0)
		if terrain_height(q) > q.y:
			return false
	# AR3: nhà, tường rào, đá tảng cũng che (trước đây lính ngoài phố nhìn xuyên cả dãy nhà). Dò sau cùng vì phần lớn đã bị loại ở trên.
	return not _solid_between(a, b)


func alert_near(src: Node, radius: float, target: Node) -> void:
	var key: int = src.call("space_key")
	var sp: Vector3 = src.call("space_pos")
	for c_v in combatants:
		if not is_instance_valid(c_v):
			continue
		var c: Node = c_v
		if c == src or not (c is Fighter) or not is_instance_valid(c):
			continue
		var f := c as Fighter
		if f.alive and f.team == "enemy" and f.space_key() == key and f.position.distance_to(sp) < radius:
			f.alert(target, false)


func battle_on(s: Ship) -> bool:
	return not _boarding.is_empty() and (s == player_ship or s == _boarding.get("enemy"))


## Kiểu đấu kiếm "từng người một": cùng lúc chỉ 2 kẻ được ra đòn vào người chơi, số còn lại chờ.
var _attack_times: Array = []


func take_attack_slot(_attacker: Node, target: Node) -> bool:
	if target != character:
		return true
	var now := Time.get_ticks_msec() * 0.001
	_attack_times = _attack_times.filter(func(t: float) -> bool: return now - t < 1.4)
	if _attack_times.size() >= 2:
		return false
	_attack_times.append(now)
	return true


func on_player_hurt(attacker: Variant = null, dmg := 10.0, kind := "") -> void:
	if not FX.juice:
		hud.flash_damage()
		return
	var from := attacker as Node3D if is_instance_valid(attacker) else null
	screen_fx.hurt(from.global_position if from != null else null, dmg)
	if kind != "drown" and kind != "fire":
		FX.kick(0.02, randf_range(-0.015, 0.015))
		FX.shake(clampf(dmg / 90.0, 0.1, 0.45), 0.22)


## Gọi sang hệ nhiệm vụ nếu có. Trả về kết quả của hàm (hoặc null).
func quest_event(fn: String, args: Array = []) -> Variant:
	if quests != null and quests.has_method(fn):
		return quests.callv(fn, args)
	return null


const LOOT_REACH := 40.0        # hạ lính xa hơn chừng này thì không nhặt được gì trong người hắn


func on_fighter_died(f: Fighter, _kind: String) -> void:
	quest_event("on_fighter_died", [f, _kind])
	if f.has_meta("home") and is_instance_valid(f.get_meta("home")):
		var home: Ship = f.get_meta("home")
		var share := 140.0 / maxf(1.0, float(home.crew.size()))
		var fighting: bool = not _boarding.is_empty() and _boarding.get("enemy") == home and _boarding.has("battle")
		if fighting:
			# Trận đổ bộ kéo dài: nhuệ khí tụt theo cả quân số gồm viện binh.
			share = 90.0 / maxf(1.0, float((_boarding["battle"] as BoardBattle).total))
		home.morale = maxf(0.0, home.morale - share)
		if str(f.station.get("kind", "")) == "helm" and not fighting:
			home.morale = maxf(0.0, home.morale - 25.0)
	if f.team == "enemy" and f.job == "station" and is_instance_valid(f.ship) and f.ship != player_ship and not f.ship.sinking:
		_reassign_crew(f.ship)
	if f.team == "crew" and f.crew_id >= 0:
		add_morale(-60.0 / maxf(8.0, float(Game.crew.size())))
		Crew.remove(f.crew_id)
		Game.say(tr("Một thuỷ thủ tử trận."))
		if is_instance_valid(player_ship):
			_reassign_crew(player_ship)
	# Lục được cuộn băng trong người lính.
	# (AF6: chỉ khi ở gần đó hoặc đang áp mạn tàu ấy; loot = 0 là chết vì tàu nổ / chìm xuống biển, không ai lục được.)
	var at_hand: bool = f.loot > 0 and ((not _boarding.is_empty() and f.ship != null and (f.ship == _boarding.get("enemy") or f.ship == player_ship)) \
		or (f.ship == null and landing != null and landing.ashore) or f.global_position.distance_to(focus_position()) < LOOT_REACH)
	if f.team == "enemy" and at_hand and randf() < 0.2 and Gadgets.count("bang") < int(Gadgets.HEALS.bang.max) and character.active:
		Game.kit["bang"] = Gadgets.count("bang") + 1
		Game.say(tr("Nhặt được một cuộn băng vải."))
	if f.team == "enemy" and at_hand:
		_coin_buf += f.loot
		_coin_t = 0.6
	if not _boarding.is_empty():
		_check_boarding()


func on_player_died() -> void:
	_dead = true
	_dead_t = 0.0
	_dead_kind = "foot"
	Game.say(tr("Bạn đã gục ngã."))
	hud.fade(1.0, 3.0)


const SIGHT_TOWER := 3200.0       # đứng trên tháp quan sát nhìn được chừng này mét
const SIGHT_LIGHT := 4200.0       # hải đăng cao hơn
const SIGHT_MAST := 2200.0        # chòi trên cột buồm


func on_tower_top(extra: Dictionary) -> void:
	if extra.has("lighthouse"):
		lighthouses.on_top(str(extra.lighthouse))
		return
	if extra.has("wayside"):
		# Chòi gác ven đường: không phải tháp quan sát của đảo (không thưởng, không tính hợp đồng do thám).
		return
	quest_event("on_tower_top", [_land_island, extra])
	var isl := _land_island
	if isl == null:
		return
	var id := str(isl.def["id"])
	if Game.viewpoints.has(id):
		if sight_from(character.global_position, SIGHT_TOWER) == 0:
			Game.say(tr("Từ đây thấy toàn bộ %s.") % tr(str(isl.def["name"])))
		return
	Game.viewpoints.append(id)
	Game.add_gold(100)
	Sfx.play("coin")
	Game.say(tr("%s: đã đánh dấu rương, lính gác và các nơi trên đảo vào bản đồ. +100 vàng.") % tr(str(extra.get("name", "Tháp quan sát"))))
	sight_from(character.global_position, SIGHT_TOWER)
	Game.save_game()


func on_mast_top() -> void:
	Game.say(tr("Chòi quan sát: [F] leo xuống, [Space] lao xuống biển."))
	sight_from(character.global_position, SIGHT_MAST)


## AF6: đạn súng tay không xuyên sàn, vách khoang, vỏ tàu: người trong hầm / trong phòng chỉ trúng khi người bắn ở
## cùng buồng (hoặc nhìn thẳng qua cửa), và ngược lại.
func _bullet_reaches(f: Fighter) -> bool:
	var ch := character
	if ch.ship != null and ch.ship == f.ship:
		return Fighter.open_line(f.ship.prof, ch.local, f.position)
	if ch.ship != null and (ch.level == "hold" or ShipLayout.in_cabin(ch.ship.prof, ch.local)):
		return false
	return f.ship == null or (ShipLayout.deck_of(f.ship.prof, f.position) == 0 and not ShipLayout.in_cabin(f.ship.prof, f.position))


## Người chơi bắn súng: tìm kẻ địch trúng tia ngắm.
func player_shot(origin: Vector3, dir: Vector3, dmg: float, max_range := 140.0) -> Vector3:
	var best: Fighter = null
	var best_t := max_range
	for c_v in combatants:
		if not is_instance_valid(c_v):
			continue
		var c: Node = c_v
		if not (c is Fighter) or not is_instance_valid(c):
			continue
		var f := c as Fighter
		if not f.alive or f.team != "enemy":
			continue
		var centre := f.global_transform * Vector3(0, 1.05, 0)
		var t := (centre - origin).dot(dir)
		if t < 0.5 or t > best_t:
			continue
		var miss := (origin + dir * t).distance_to(centre)
		if miss < 0.55 + t * 0.004 and _bullet_reaches(f):
			best = f
			best_t = t
	# Thú trên đảo: trúng con nào gần hơn lính thì tính con đó.
	var beast: Animal = null
	if wildlife != null:
		var bp: Array = wildlife.ray_pick(origin, dir, best_t)
		if not bp.is_empty():
			beast = bp[0]
			best = null
			best_t = float(bp[1])
		wildlife.on_gunshot(origin)
	# AB4: dân thường đứng trên đường đạn, gần hơn lính / thú thì trúng người đó.
	var folk: Array = civ.ray_pick(origin, dir, best_t)
	if not folk.is_empty():
		best = null
		beast = null
		best_t = float(folk[1])
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_range, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end := origin + dir * (best_t if best != null or beast != null or not folk.is_empty() else max_range)
	if not hit.is_empty():
		var hp3: Vector3 = hit["position"]
		if origin.distance_to(hp3) < origin.distance_to(end):
			end = hp3
		if origin.distance_to(hp3) < best_t:
			best = null
			beast = null
			folk = []
			FX.dust(self, hp3)
	# Thùng thuốc nổ trôi trên biển: trúng là nổ.
	var keg := FireBarrel.on_segment(get_tree(), origin, end)
	if keg != null:
		end = keg.centre()
		best = null
		beast = null
		folk = []
		keg.shot()
	civ.shot(character.global_position, folk, dmg)     # trúng thì bị thương / chết; tiếng súng làm dân quanh đó hoảng loạn
	if beast != null:
		beast.hurt(dmg, character, "pistol")
	if best != null:
		best.hurt(dmg, character, "pistol")      # máu văng do Fighter._hit_fx lo (trước đây còn văng cả dăm gỗ)
	# Tiếng súng báo động cả vùng.
	for c_v in combatants:
		if not is_instance_valid(c_v):
			continue
		var c: Node = c_v
		if c is Fighter and is_instance_valid(c):
			var f2 := c as Fighter
			if f2.alive and f2.team == "enemy" and f2.space_key() == character.space_key() and f2.position.distance_to(character.space_pos()) < 45.0:
				f2.alert(character, false)
	return end


## Dữ liệu cho bản đồ nhỏ khi ở trên bờ: lính gác gần và rương (nếu đã leo tháp quan sát).
func land_markers() -> Dictionary:
	var out := {"foes": [], "chests": [], "towers": [], "sites": []}
	if mode == Mode.FOOT and character.ship == null and character.level == "swim":
		var site := _nearest_site(character.global_position, 30.0)
		if site != null:
			for c: Dictionary in site.get("chests"):
				if is_instance_valid(c["node"]):
					(out["chests"] as Array).append((c["node"] as Node3D).global_position)
			for sh: Node in site.get("sharks"):
				if is_instance_valid(sh) and bool(sh.get("alive")):
					(out["foes"] as Array).append((sh as Node3D).global_position)
		return out
	if mode != Mode.FOOT or character.ship != null or not is_instance_valid(_land_island):
		return out
	var seen: bool = Game.viewpoints.has(str(_land_island.def["id"]))
	for f_v in _island_fighters:
		if not is_instance_valid(f_v):
			continue
		var f: Fighter = f_v
		if is_instance_valid(f) and f.alive and (seen or f.global_position.distance_to(character.global_position) < 35.0):
			(out["foes"] as Array).append(f.global_position)
	if seen:
		for c: Dictionary in _land_island.chests:
			if is_instance_valid(c["node"]):
				(out["chests"] as Array).append((c["node"] as Node3D).global_position)
		(out["sites"] as Array).append_array(_sites_on(_land_island))
	for tw: Dictionary in island_list(_land_island, "towers"):
		(out["towers"] as Array).append(tw["base"])
	return out


## Các nơi đáng ghé trên một đảo (làng, đồn điền, trại gỗ, lò gốm...).
func _sites_on(isl: Island) -> Array:
	var id := str(isl.def["id"])
	return IsleSites.spots.keys().filter(func(k: String) -> bool: return str(IsleSites.SITES[k]["isl"]) == id).map(func(k: String) -> Vector3: return IsleSites.spots[k]["pos"])


## AN5: từ trên cao nhìn ra các đảo chung quanh, ghi hình và tên vào hải đồ. Sương mù thì nhìn không xa.
## Chưa ghé thì vẫn chưa tính là đã tới (chưa đi nhanh tới được). Trả về số đảo mới thấy.
func sight_from(at: Vector3, r: float) -> int:
	var far := r * lerpf(1.0, 0.4, clampf(float((weather.get("cur") as Dictionary).get("fog", 0.0)), 0.0, 1.0))
	var names: Array = []
	Charts.saw(at, far)
	for isl: Island in islands:
		var id := str(isl.def["id"])
		if Game.discovered.has(id) or Game.sighted.has(id):
			continue
		if Vector2(isl.position.x - at.x, isl.position.z - at.z).length() - isl.bound > far:
			continue
		Game.sighted.append(id)
		names.append(tr(str(isl.def["name"])))
	if names.size() > 3:
		Game.say(tr("Nhìn ra xa thấy %s và %d đảo nữa. Đã ghi vào hải đồ.") % [", ".join(names.slice(0, 3)), names.size() - 3])
	elif not names.is_empty():
		Game.say(tr("Nhìn ra xa thấy %s. Đã ghi vào hải đồ.") % ", ".join(names))
	return names.size()


# ---------- Tàu ----------

## Dựng lại tàu người chơi tại chỗ (sau khi nâng cấp), giữ tỉ lệ máu.
func refresh_player_ship() -> void:
	if not is_instance_valid(player_ship):
		return
	Game.hp_frac = clampf(player_ship.hp / player_ship.max_hp, 0.05, 1.0)
	_spawn_player_ship(player_ship.global_transform)


## Áp trang bị nhân vật (máu tối đa...).
func apply_gear() -> void:
	var mh := 100.0 + 25.0 * Economy.level("gear", "mau") + 20.0 * Economy.level("gear", "ao_ca") + 15.0 * Economy.level("gear", "ao_thu") + Temple.hp_bonus() + Wardrobe.value("mau")
	character.hp = character.hp / character.max_hp * mh
	character.max_hp = mh
	var want := Wardrobe.look()
	if str(character.human.outfit["look"]["ma"]) != str(want["look"]["ma"]):
		character.human.wear_look(want)
	character.human.set_wear(Game.wear)
	character.human.set_arms(Game.melee, Game.gun)


## Đổi chỗ đeo vũ khí của mình (ArmsRig.WEAR).
func set_wear(kind: String, at: String) -> void:
	Game.wear[kind] = at
	character.human.set_wear(Game.wear)


## Phím 1 / 2: rút / cất kiếm, súng đang mang. Đổi sang món khác chỉ làm được ở kho vũ khí (Armory).
func draw_weapon(gun_slot: bool) -> void:
	if gun_at.x >= 0 or stern_at or swivel_at >= 0:
		return
	if gun_slot:
		character.toggle_gun()
	else:
		character.toggle_blade()
	hint("kho", tr("Trên người chỉ có một món cận chiến và một khẩu súng. Muốn đổi thì tới kho vũ khí trong phòng thuyền trưởng."))


## Mở kho vũ khí (giá trong phòng thuyền trưởng, hoặc ở căn cứ).
func open_armory() -> void:
	Sfx.play("armory", character.global_position)
	hud.open_armory()


func equip_weapon(id: String) -> void:
	if Weapons.GUNS.has(id):
		if id != Game.gun:
			Game.gun = id
			character.gun_changed()
	else:
		Game.melee = id
	character.human.change_arms(Game.melee, Game.gun)
	Sfx.play("sword_swing", character.global_position, -10.0)


func _spawn_player_ship(xf: Transform3D) -> void:
	ship_guard.reset()
	if is_instance_valid(player_ship):
		if character.ship == player_ship:
			character.set_active(false)
		for c_v in player_ship.crew:
			if not is_instance_valid(c_v):
				continue
			var c: Fighter = c_v
			combatants.erase(c)
		player_ship.queue_free()
	var s := Ship.new()
	add_child(s)
	var spec := Economy.apply_ship(Game.current_spec())
	s.setup(spec, "player")
	if s.armory != null:
		s.armory.mine = true
	swivels = Swivel.mount_all(s)
	s.mortars = Mortar.mount_all(s, Economy.level("ship", "coi"))
	if swivel_at >= 0:
		leave_swivel()
	if gun_at.x >= 0:
		leave_gun()
	if stern_at:
		leave_stern()
	s.global_transform = xf
	s.hp = maxf(1.0, s.max_hp * Game.hp_frac)
	s.anchored = true
	s.ram_level = Economy.level("ship", "hup")
	# Súng đuổi chỉ gắn lên tàu đủ lớn (AE2): tàu nhỏ thì mũi chỉ đủ chỗ cho xà mũi, cấp đã mua để dành cho tàu sau.
	UpgradeProps.mount(s, Economy.level("ship", "duoi") if bool(ShipLayout.amenities(s.prof).bow_guns) else 0, s.ram_level)
	s.display_name = tr(str(spec["name"]))
	s.sunk.connect(_on_player_sunk)
	s.hazard_started.connect(_on_hazard)
	s.damaged.connect(_on_player_damaged)
	combat_manual = false
	_hit_ms = -999999
	s.work_rate = Crew.work_rate(Game.morale)
	clear_course()
	player_ship = s
	cam_dist = clampf(float(spec["length"]) * 1.05, 22.0, 90.0)   # Khang 25/12: kiểu AC4, sát đuôi tàu
	_snap_cam_heading()
	s.crew_managed = true
	s.ammo_limited = true      # AB1: tàu mình bắn trừ đạn trong kho (scripts/ammo.gd)
	ShipDamage.load_from_game(s)
	if Game.mates.is_empty():
		Mates.recruit(Mates.STARTER)
	Mates.apply_ship(s, spec)
	_spawn_player_crew(s)


func _spawn_player_crew(s: Ship) -> void:
	landing.disband()
	for c_v in s.crew:
		if is_instance_valid(c_v):
			combatants.erase(c_v)
			(c_v as Node).queue_free()
	s.crew = []
	var sts := Crew.stations(s)
	for i in sts.size():
		(sts[i] as Dictionary)["idx"] = i
	s.set_meta("stations", sts)
	s.set_meta("spots", Crew.activity_spots(s))
	s.set_meta("spot_claims", {})
	s.crew_max = sts.size()
	s.crew_spawned = true
	if Game.crew_fill:
		Game.crew_fill = false
		Game.crew_boost = true
		Crew.hire(sts.size(), sts.size())
	elif not Game.crew_boost:
		# Tàu đông thêm 30%: hành trình đang có được tặng phần tăng thêm một lần.
		Game.crew_boost = true
		var more := Crew.hire(ceili(Game.crew.size() * (Crew.CREW_SCALE - 1.0)), sts.size())
		if more > 0:
			Game.say(tr("Thêm %d thuỷ thủ lên tàu.") % more)
	if Game.crew.size() > sts.size():
		var gone := Game.crew.size() - sts.size()
		Game.crew.resize(sts.size())
		Game.say(tr("%s chỉ đủ chỗ cho %d người: %d thuỷ thủ ở lại cảng.") % [tr(str(s.spec["name"])), sts.size(), gone])
	if Game.mate != "" and not sts.is_empty():
		# Thuyền phó đứng ở bánh lái, người lái phụ dịch sang bên.
		var aside: Vector3 = ShipLayout.helm_pos(s.prof) + Vector3(-1.1, 0, 0.45)
		(sts[0] as Dictionary)["pos"] = aside
	for i in Game.crew.size():
		var st: Dictionary = sts[i]
		_spawn_crew_member(s, Game.crew[i], st, st.pos)
	_own_prep = null
	_own_ids = {}
	_spawn_mate(s)
	_spawn_prisoners(s)


# ---------- Người đứng lái ----------

var _helm_man: Human            # bạn đứng ở bánh lái lúc đang lái (nhân vật thật bị ẩn trong chế độ lái)


func _helm_aside(s: Ship) -> Vector3:
	return ShipLayout.free_near(s.prof, s.obstacles, ShipLayout.helm_pos(s.prof) + Vector3(-1.1, 0, 0.45))


## Người lái phụ đứng ở bánh chỉ khi không có phó và bạn ở xa bánh lái; còn lại đứng nép sang bên.
func _update_helmsman(s: Ship) -> void:
	var away := mode == Mode.FOOT and (character.ship != s or character.local.distance_to(ShipLayout.helm_pos(s.prof)) > 3.0)
	var want := ShipLayout.wheel_stand(s.prof) if away and Game.mate == "" else _helm_aside(s)
	for c_v in combatants:
		if not is_instance_valid(c_v) or not (c_v is Fighter):
			continue
		var f := c_v as Fighter
		if f.team != "crew" or f.ship != s or str(f.station.get("kind", "")) != "helm":
			continue
		if (f.station.pos as Vector3).distance_to(want) > 0.1:
			var st: Dictionary = f.station.duplicate()
			st["pos"] = want
			f.assign(st)


## Đang lái thì thấy chính mình đứng giữ bánh.
func _update_helm_view() -> void:
	var s := player_ship
	var on := mode == Mode.SAIL and not _dead and is_instance_valid(s) and not s.sinking and not hunting() \
		and not cutscene.holding()
	if _helm_man != null and not is_instance_valid(_helm_man):
		_helm_man = null
	if not on:
		if _helm_man != null:
			_helm_man.visible = false
		return
	if _helm_man == null or _helm_man.get_parent() != s.visual:
		if _helm_man != null:
			_helm_man.queue_free()
		_helm_man = Human.create(character.human.outfit)
		s.visual.add_child(_helm_man)
		_helm_man.rotation.y = PI
		_helm_man.visible = false
	if not _helm_man.visible:
		_helm_man.visible = true
		_helm_man.position = ShipLayout.wheel_stand(s.prof)
		_helm_man.set_wear(Game.wear)
		_helm_man.set_arms(character.human.melee_id, character.human.gun_id)
		_update_helmsman(s)
		# Ai đang đứng ở bánh thì dạt ra ngay, khỏi chồng lên nhau.
		for c_v in combatants:
			if not is_instance_valid(c_v) or not (c_v is Fighter):
				continue
			var f := c_v as Fighter
			if f.team == "crew" and f.ship == s and f.position.distance_to(_helm_man.position) < 0.7:
				f.position = _helm_aside(s) if str(f.station.get("kind", "")) == "helm" else _mate_post(s, false)
	_helm_man.set_wounds(character.human.wounds() * 0.9)
	_helm_man.play(Human.A_IDLE)
	_helm_man.set_helm(s.built.get("wheel"), s.wheel_angle)


# ---------- Thuyền phó ----------

var mate_node: Fighter           # thuyền phó đang đứng trên tàu mình
var _mate_down_t := 0.0


func _mate_post(s: Ship, at_wheel: bool) -> Vector3:
	var helm := ShipLayout.helm_pos(s.prof)
	return ShipLayout.wheel_stand(s.prof) if at_wheel else ShipLayout.free_near(s.prof, s.obstacles, helm + Vector3(1.25, 0, 0.25))


func _spawn_mate(s: Ship) -> void:
	if mate_node != null and is_instance_valid(mate_node):
		combatants.erase(mate_node)
		mate_node.queue_free()
	mate_node = null
	if Game.mate == "":
		return
	var info := Mates.info(Game.mate)
	var at := _mate_post(s, false)
	var f := Fighter.spawn(self, s.visual, at, "crew", Mates.outfit(Game.mate), s)
	f.display_name = str(info.name)
	f.crew_id = -2
	f.hp = 260.0
	f.max_hp = 260.0
	f.damage = 26.0 * (1.0 + Mates.bonus("board"))
	f.loot = 0
	f.job = "station"
	f.rotation.y = PI
	f.human.set_arms("kiem_dai", "sung_ngan")
	f.assign({"kind": "mate", "pos": at, "level": 0, "yaw": PI, "gun": -1, "idx": -1})
	# Bảng tên trên đầu để nhận ra giữa đám thuỷ thủ.
	var tag := Label3D.new()
	tag.text = tr("Phó  %s") % tr(str(info.name))
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 40
	tag.pixel_size = 0.0042
	tag.outline_size = 12
	tag.modulate = Mates.RARITY[int(info.r)].color
	tag.position = Vector3(0, 2.15, 0)
	tag.visibility_range_end = 28.0
	f.add_child(tag)
	mate_node = f
	Sfx.voice_pitch = float(info.pitch)


func mate_ready() -> bool:
	return mate_node != null and is_instance_valid(mate_node) and mate_node.alive and mate_node.ship == player_ship


## Bạn rời bánh lái thì phó bước vào cầm lái; quay lại thì phó lùi sang bên. Gục thì hết trận lại dậy.
func _update_mate(delta: float) -> void:
	var s := player_ship
	if not is_instance_valid(s) or s.sinking or Game.mate == "":
		return
	if not mate_ready():
		_mate_down_t = _mate_down_t + delta if not in_combat else 0.0
		if _mate_down_t > 8.0:
			_mate_down_t = 0.0
			_spawn_mate(s)
		return
	if s.boarded or mate_node.station.is_empty():
		return
	var away := mode == Mode.FOOT and (character.ship != s or character.local.distance_to(ShipLayout.helm_pos(s.prof)) > 3.0)
	var want := _mate_post(s, away)
	if (mate_node.station.pos as Vector3).distance_to(want) > 0.1:
		mate_node.assign({"kind": "mate", "pos": want, "level": 0, "yaw": PI, "gun": -1, "idx": -1})


## Đổi người / lên cấp: tính lại sức cho tàu, đổi người đứng trên boong.
func on_mate_changed() -> void:
	var s := player_ship
	if not is_instance_valid(s):
		return
	Mates.apply_ship(s, Economy.apply_ship(Game.current_spec()))
	_spawn_mate(s)


func open_mates(tab := "mine") -> void:
	var at_town := mode == Mode.FOOT and character.ship == null and _land_island != null and _land_island.has_port
	var ashore := at_town or at_port()
	hud.open_mates(ashore, maxi(islands.find(_land_island), 0), tab)


# ---------- Thuyền trưởng tự đứng một khẩu pháo mạn ----------

const GUN_YAW := 0.48            # xoay nòng được bao nhiêu về mỗi bên so với vuông mạn (Ship.fire kẹp 0,5)
const GUN_PITCH := 0.25          # chuột lên / xuống trong khoảng này: tầm GUN_NEAR → GUN_FAR; kéo xuống nữa thì gần hơn (GunLay.pull)
const GUN_NEAR := GunLay.HAND_KNEE
const GUN_FAR := 300.0
var gun_land := Vector3.ZERO     # chỗ đạn rơi theo đường ngắm đang vẽ
var gun_at := Vector2i(-1, -1)   # (mạn, khẩu) đang đứng; x = -1: không
var gun_aim_view := false        # đang nhìn dọc nòng (giấu thân người)
var _gun_watch := 0.0            # vừa bắn: nhìn theo đạn một nhịp rồi mới quay lại nạp
var _gun_arc: MeshInstance3D


func _gun_muzzle(side: int, i: int) -> Vector3:
	return player_ship.built["muzzles_l" if side == 0 else "muzzles_r"][i]


## Tầng đặt khẩu pháo (0 = boong chính).
func _gun_level(side: int, i: int) -> int:
	var m := _gun_muzzle(side, i)
	return ShipLayout.deck_of(player_ship.prof, Vector3(m.x, m.y - 0.45, m.z))


## Chỗ ở đuôi nòng (để tính khoảng cách) và chỗ đứng nạp.
func _gun_spot(side: int, i: int, inset: float, dz := 0.0) -> Vector3:
	var p := player_ship.prof
	var m := _gun_muzzle(side, i)
	var x := (absf(m.x) - inset) * signf(m.x)
	var lv := _gun_level(side, i)
	var z := m.z + dz
	return Vector3(x, ShipLayout.floor_y(p, x, z) if lv == 0 else ShipLayout.level_y(p, lv), z)


## Khẩu pháo trong tầm với của thuyền trưởng: (mạn, khẩu), x = -1 nếu không có.
func gun_near() -> Vector2i:
	var none := Vector2i(-1, -1)
	var s := player_ship
	if mode != Mode.FOOT or character.ship != s or not (character.level == "deck" or character.level == "hold") \
			or s.sinking or guns_locked():
		return none
	var lv := ShipLayout.deck_of(s.prof, character.local)
	var best := none
	var bd := 1.5
	for side in 2:
		for i in s.gun_side.size():
			if s.gun_broken[side][i] or _gun_level(side, i) != lv:
				continue
			var d: Vector3 = character.local - _gun_spot(side, i, 2.1)
			var dd := Vector2(d.x, d.z).length()
			if dd < bd and absf(d.y) < 1.2:
				bd = dd
				best = Vector2i(side, i)
	return best


func man_gun(g: Vector2i) -> void:
	var s := player_ship
	if g.x < 0 or s.gun_broken[g.x][g.y]:
		return
	var lv := _gun_level(g.x, g.y)
	# Chỗ đứng sau đuôi nòng; vướng đồ thì lệch sang bên.
	var at := character.local
	var spots := [[2.55, 0.0], [2.4, 0.5], [2.4, -0.5], [2.1, 0.65], [2.1, -0.65]]
	if lv > 0:   # pháo tầng dưới: đứng sau cả chỗ bệ lùi vào khi thu pháo (GunPorts)
		spots = [[3.3, 0.0], [3.6, 0.0], [3.2, 0.5], [3.2, -0.5], [2.4, 0.75], [2.4, -0.75]]
	for c: Array in spots:
		var q := _gun_spot(g.x, g.y, c[0], c[1])
		if Crew._standable(s.prof, s.obstacles, s.built.get("obstacles_hold", []), q):
			at = q
			break
	gun_at = g
	s.held_gun = g
	_gun_watch = 0.0
	character.slide_to(at)
	character.level = "deck" if lv == 0 else "hold"
	character.crouching = false
	character.armed = false
	var out := s.right() * (-1.0 if g.x == 0 else 1.0)
	character.cam_yaw = atan2(-out.x, -out.z)
	character.yaw = atan2(-1.0 if g.x == 0 else 1.0, 0.0)
	# Kê sẵn tầm theo địch gần nhất trong cung bắn.
	var range_ := 130.0
	var best := GUN_FAR + 40.0
	var from := s.visual.to_global(_gun_muzzle(g.x, g.y))
	for e_v in enemies:
		if not is_instance_valid(e_v) or not (e_v as Ship).is_target():
			continue
		# Tính từ chính khẩu này: tàu dài, địch sát mạn thì nhìn từ giữa tàu lệch hẳn.
		var to := (e_v as Ship).global_position - from
		to.y = 0.0
		if to.length() < best and to.normalized().dot(out.normalized()) > cos(GUN_YAW):
			best = to.length()
			range_ = GunLay.reach(from.y, GunLay.elev(best, GunLay.hull(e_v, Vector3.ZERO).y - from.y))
			character.cam_yaw = atan2(-to.x, -to.z)
	character.cam_pitch = _pitch_for(minf(range_, GUN_FAR), GunLay.near(from.y))
	Sfx.play("gunport", character.global_position, -5.0)


func leave_gun() -> void:
	gun_at = Vector2i(-1, -1)
	gun_aim_view = false
	if is_instance_valid(player_ship):
		player_ship.held_gun = Vector2i(-1, -1)
	if _gun_arc != null:
		(_gun_arc.mesh as ImmediateMesh).clear_surfaces()
	if is_instance_valid(character) and character.human != null:
		character.work_anim = ""
		character.prime_gun(Transform3D.IDENTITY, false)
		character.human.visible = true
		character.camera.transform.basis = Basis.IDENTITY   # trả camera về tay đòn


## Miệng khẩu đang đứng (toàn cục); pháo đuôi: giữa hai khẩu.
func _aim_muzzle() -> Vector3:
	if stern_at:
		return _stern_mid()
	return player_ship.visual.to_global(_gun_muzzle(gun_at.x, gun_at.y))


## Tầm gần nhất của khẩu đang đứng: miệng pháo càng cao thì chúc hết cỡ vẫn rơi xa hơn.
func _gun_near() -> float:
	return GunLay.near(_aim_muzzle().y, GunLay.END_DOWN if stern_at else GunLay.MAX_DOWN)


func _pitch_for(range_: float, near: float) -> float:
	return -GUN_PITCH - GunLay.push(range_, GUN_NEAR, GunLay.HAND_SLOPE, GunLay.HAND_SPAN, near)


## Tầm (m, tính từ miệng nòng tới chỗ đạn chạm nước) theo độ ngước của chuột.
func _gun_range() -> float:
	return minf(GunLay.pull(-GUN_PITCH - character.cam_pitch, GUN_NEAR, GunLay.HAND_SLOPE, GunLay.HAND_SPAN, _gun_near()), GUN_FAR)


func _gun_elev() -> float:
	return GunLay.elev(_gun_range(), -_aim_muzzle().y, GunLay.END_DOWN if stern_at else GunLay.MAX_DOWN)


## Hướng nòng theo camera: lệch khỏi vuông mạn (yaw) và góc ngóc (elev).
func _gun_solution() -> Vector2:
	var out := player_ship.right() * (-1.0 if gun_at.x == 0 else 1.0)
	out.y = 0.0
	var look := Vector3(-sin(character.cam_yaw), 0, -cos(character.cam_yaw))
	var yaw_off := clampf(out.normalized().signed_angle_to(look, Vector3.UP), -GUN_YAW, GUN_YAW)
	return Vector2(yaw_off, _gun_elev())


func _gun_loaded() -> bool:
	return gun_at.x >= 0 and bool(player_ship.gun_loaded[gun_at.x][gun_at.y])


func gun_fire() -> bool:
	if gun_at.x < 0 or not _gun_loaded() or not _can_shoot() or not _ammo_ok():
		return false
	var sol := _gun_solution()
	if not player_ship.fire_gun(gun_at.x, gun_at.y, sol.x, sol.y):
		return false
	_gun_watch = 1.6
	_last_fire_ms = Time.get_ticks_msec()
	return true


func _update_gun(delta: float) -> void:
	if gun_at.x < 0:
		return
	var s := player_ship
	if not is_instance_valid(s) or mode != Mode.FOOT or character.ship != s or not character.alive or _dead \
			or s.sinking or guns_locked() or s.held_gun != gun_at \
			or character.level != ("deck" if _gun_level(gun_at.x, gun_at.y) == 0 else "hold"):
		leave_gun()
		return
	if s.gun_broken[gun_at.x][gun_at.y]:
		Game.say(tr("Khẩu pháo đang đứng bị bắn hỏng!"))
		leave_gun()
		return
	_gun_watch = maxf(0.0, _gun_watch - delta)
	var out := s.right() * (-1.0 if gun_at.x == 0 else 1.0)
	var base := atan2(-out.x, -out.z)
	character.cam_yaw = base + clampf(wrapf(character.cam_yaw - base, -PI, PI), -GUN_YAW, GUN_YAW)
	character.cam_pitch = clampf(character.cam_pitch, -GUN_PITCH - GunLay.HAND_SPAN, GUN_PITCH)
	var loaded := _gun_loaded()
	gun_aim_view = loaded or _gun_watch > 0.0
	character.work_anim = "" if loaded else Human.A_IDLE
	character.prime_gun(Transform3D.IDENTITY if loaded else _vent_at(gun_at), not loaded)
	character.human.visible = not gun_aim_view
	var m := _gun_muzzle(gun_at.x, gun_at.y)
	var sx := signf(m.x)
	var cam := character.camera
	var sol := _gun_solution()
	var od := out.normalized().rotated(Vector3.UP, sol.x)
	if gun_aim_view:
		# Nhìn dọc nòng từ trên miệng pháo (cả pháo tầng dưới: lỗ pháo quá hẹp để ngắm từ trong).
		var eye := s.visual.to_global(Vector3(m.x - sx * 0.35, m.y + 1.25, m.z))
		cam.global_position = eye
		cam.look_at(eye + od * 20.0 + Vector3.UP * _gun_look(sol.y))
	else:
		# Đang nạp: đứng sau nhìn mình nhồi đạn.
		var st := character.local
		var eye2 := s.visual.to_global(Vector3(st.x - sx * 0.55, st.y + 2.45, st.z + 0.75))
		cam.global_position = eye2
		cam.look_at(s.visual.to_global(Vector3(m.x - sx * 1.6, m.y - 0.1, m.z)))
	cam.fov = 65.0
	_draw_gun_arc(loaded, s.visual.to_global(m), od, sol.y)


## Lỗ mồi trên đuôi nòng (toàn cục): +Z theo hướng nòng, +X bên trái người đứng sau pháo.
func _vent_at(g: Vector2i) -> Transform3D:
	var k: int = player_ship.built["barrels_l" if g.x == 0 else "barrels_r"][g.y]
	var mmi := player_ship.visual.find_child("Barrels", true, false) as MultiMeshInstance3D
	var at := mmi.multimesh.get_instance_transform(k) if mmi != null else Transform3D.IDENTITY
	if at.origin == Vector3.ZERO:           # chạy không cửa sổ thì MultiMesh không giữ số: tính từ miệng nòng
		var m := _gun_muzzle(g.x, g.y)
		at = Transform3D(Basis.IDENTITY if g.x == 1 else Basis(Vector3.UP, PI), m - Vector3(0.75 * signf(m.x), 0, 0))
	return (player_ship.visual.global_transform * at * Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(-1.10, 0.205, 0)))


## Độ cao điểm nhìn cách 20 m phía trước: nòng chúc xuống thì nhìn theo xuống chỗ đạn rơi.
func _gun_look(elev: float) -> float:
	return -3.0 + (elev * 12.0 if elev >= 0.0 else tan(elev) * 20.0)


## Đường đạn dự tính từ đúng miệng khẩu đang đứng.
func _draw_gun_arc(on: bool, from: Vector3, dir: Vector3, elev: float) -> void:
	if _gun_arc == null:
		_gun_arc = MeshInstance3D.new()
		_gun_arc.mesh = ImmediateMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.85, 0.3, 0.8)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.no_depth_test = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_gun_arc.material_override = mat
		_gun_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_gun_arc)
	var im := _gun_arc.mesh as ImmediateMesh
	im.clear_surfaces()
	if not on:
		return
	# Bắn gần thì đường đạn ngắn: chia bước nhỏ hơn cho còn thấy nét đứt.
	var near := _gun_range() < 90.0
	var pts := GunLay.path(from, dir, elev, GunLay.life(player_ship), 0.012 if near else 0.05)
	var perp := Vector3(-dir.z, 0, dir.x) * (0.08 if near else 0.16)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(mini(2, pts.size() - 2), pts.size() - 1, 2):
		var q0: Vector3 = pts[i]
		var q1: Vector3 = pts[i + 1]
		for v: Vector3 in [q0 - perp, q0 + perp, q1 + perp, q0 - perp, q1 + perp, q1 - perp]:
			im.surface_add_vertex(v)
	var land: Vector3 = pts[pts.size() - 1]
	gun_land = land
	var ro := clampf(from.distance_to(land) * 0.06, 1.3, 4.0)      # vòng rơi nhỏ lại khi bắn gần, khỏi che tàu địch
	var ri := ro * 0.8
	for i in 32:
		var r0 := Vector3(cos(TAU * i / 32.0), 0, sin(TAU * i / 32.0))
		var r1 := Vector3(cos(TAU * (i + 1) / 32.0), 0, sin(TAU * (i + 1) / 32.0))
		for v: Vector3 in [land + r0 * ri, land + r0 * ro, land + r1 * ro, land + r0 * ri, land + r1 * ro, land + r1 * ri]:
			im.surface_add_vertex(v)
	im.surface_end()


# ---------- Súng quay ở lan can ----------

var swivels: Array = []
var swivel_at := -1             # đang đứng súng nào (-1 = không)


## Súng quay trong tầm với của thuyền trưởng (-1 nếu không có).
func swivel_near() -> int:
	if mode != Mode.FOOT or character.ship != player_ship or character.level != "deck":
		return -1
	# Súng GẦN NHẤT trong 1,6 m (tàu nhỏ: hai súng hai mạn chỉ cách nhau ~1,9 m, lấy cái đầu tiên là vào nhầm mạn).
	var best := -1
	var best_d := 1.6
	for i in swivels.size():
		if not is_instance_valid(swivels[i]):
			continue
		var sw: Swivel = swivels[i]
		var d: Vector3 = character.local - sw.position
		var dd := Vector2(d.x, d.z).length()
		if dd < best_d and absf(d.y) < 1.2:
			best = i
			best_d = dd
	return best


func man_swivel(i: int) -> void:
	if i < 0 or i >= swivels.size() or not is_instance_valid(swivels[i]):
		return
	swivel_at = i
	var sw: Swivel = swivels[i]
	character.local = sw.position + Vector3(-sw.side * 0.75, 0.0, 0.0)
	character.position = character.local
	var out := player_ship.right() * sw.side
	character.cam_yaw = atan2(-out.x, -out.z)
	character.cam_pitch = -0.06
	character.yaw = atan2(sw.side, 0.0)
	character.human.visible = false        # nhìn qua mắt người đứng súng


func leave_swivel() -> void:
	swivel_at = -1
	if is_instance_valid(character) and character.human != null:
		character.human.visible = true
		character.camera.transform.basis = Basis.IDENTITY


func _swivel_dir() -> Vector3:
	var y: float = character.cam_yaw
	var p: float = clampf(character.cam_pitch, -0.35, 0.3)
	return Vector3(-sin(y) * cos(p), sin(p), -cos(y) * cos(p))


func _update_swivel() -> void:
	if swivel_at < 0:
		return
	if swivel_at >= swivels.size() or not is_instance_valid(swivels[swivel_at]) or mode != Mode.FOOT \
			or character.ship != player_ship or character.level != "deck" or not character.alive or _dead or player_ship.sinking:
		leave_swivel()
		return
	var sw: Swivel = swivels[swivel_at]
	# Không quay quá cung cho phép.
	var out := player_ship.right() * sw.side
	var base := atan2(-out.x, -out.z)
	character.cam_yaw = base + clampf(wrapf(character.cam_yaw - base, -PI, PI), -Swivel.ARC, Swivel.ARC)
	character.cam_pitch = clampf(character.cam_pitch, -0.35, 0.3)
	var dir := _swivel_dir()
	sw.aim(dir)
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var eye := sw.global_position + Vector3(0, 1.62, 0) - flat * 0.92
	character.camera.global_position = eye
	character.camera.look_at(eye + dir * 20.0)


## Đạn ghém: quét người trên boong địch; trúng tàu thì thêm ít sát thương thân.
func swivel_fire() -> bool:
	if swivel_at < 0 or not _can_shoot():
		return false
	var sw: Swivel = swivels[swivel_at]
	if sw.reload_t > 0.0:
		return false
	sw.reload_t = Swivel.RELOAD
	var dir := _swivel_dir()
	var from := character.camera.global_position
	var muzzle := sw.muzzle()
	# Khói nhỏ, lệch xuống: không che mất mục tiêu.
	FX.pistol_smoke(self, muzzle + dir * 0.2, dir, false)
	FX.pistol_smoke(self, muzzle + dir * 1.1 + Vector3(0, -0.2, 0), dir, false)
	FX.muzzle_blast(self, muzzle, dir, 0.35, true)
	FX.shake(0.12, 0.18)
	Sfx.play("cannon_small", muzzle, -3.0)
	_grapeshot(from, dir)
	var keg := FireBarrel.on_segment(get_tree(), muzzle, muzzle + dir * Swivel.RANGE, 0.6)
	if keg != null:
		keg.shot()
	# Tàu địch gần nhất nằm trên đường ngắm.
	var best: Ship = null
	var best_t := Swivel.RANGE
	for e_v in enemies:
		if not is_instance_valid(e_v):
			continue
		var e: Ship = e_v
		if e.sinking:
			continue
		var t := _ray_ship(e, muzzle, dir)
		if t >= 0.0 and t < best_t:
			best = e
			best_t = t
	if best != null:
		var at := muzzle + dir * best_t
		var before := best.crew_count
		best.take_damage(best.max_hp * 0.012 + 6.0, at, player_ship)
		# Tàu chưa hiện người (ở xa): trừ thẳng quân số.
		if is_instance_valid(best) and not best.sinking and not best.crew_spawned:
			best.crew_count = maxi(0, mini(best.crew_count, before - randi_range(1, 3)))
		FX.hull_hit(self, at)
	return true


## Đạn ghém toả hình nón: hạ tối đa 3 lính địch gần đường ngắm nhất.
func _grapeshot(from: Vector3, dir: Vector3) -> int:
	var found: Array = []
	for c_v in combatants:
		if not is_instance_valid(c_v) or not (c_v is Fighter):
			continue
		var f: Fighter = c_v
		if not f.alive or f.team != "enemy":
			continue
		if f.ship != null and (ShipLayout.deck_of(f.ship.prof, f.position) > 0 or ShipLayout.in_cabin(f.ship.prof, f.position)):
			continue      # dưới boong / trong phòng: vỏ tàu che
		var centre := f.global_transform * Vector3(0, 1.05, 0)
		var t := (centre - from).dot(dir)
		if t < 1.0 or t > Swivel.RANGE:
			continue
		var miss := (from + dir * t).distance_to(centre)
		if miss < 1.0 + t * 0.045:
			found.append([miss, f])
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var n := mini(3, found.size())
	for i in n:
		(found[i][1] as Fighter).hurt(100.0, character, "cannon")
	return n


## Khoảng cách tới chỗ tia cắt hộp thân tàu (kể cả phần người đứng trên boong); -1 nếu trượt.
func _ray_ship(s: Ship, from: Vector3, dir: Vector3) -> float:
	var inv := s.global_transform.affine_inverse()
	var a := inv * from
	var b := inv * (from + dir * Swivel.RANGE)
	var box := AABB(Vector3(-s.half_beam, -1.0, -s.half_len), Vector3(s.half_beam * 2.0, float(s.spec["freeboard"]) + 5.0, s.half_len * 2.0))
	var hit: Variant = box.intersects_segment(a, b)
	return -1.0 if hit == null else (hit as Vector3).distance_to(a)


# ---------- Pháo đuôi (tàu dài từ ShipLayout.STERN_L) ----------

var stern_at := false           # thuyền trưởng đang đứng ngắm hai pháo đuôi


func _stern_muzzles() -> Array:
	return player_ship.built.get("stern_muzzles", []) if is_instance_valid(player_ship) else []


## Đứng trong tầm với của pháo đuôi (ngay sau hai bệ pháo).
func stern_near() -> bool:
	if mode != Mode.FOOT or character.ship != player_ship or character.level != "deck" or player_ship.sinking \
			or guns_locked():
		return false
	for m: Vector3 in _stern_muzzles():
		for x: float in [m.x, 0.0]:
			if Vector2(character.local.x - x, character.local.z - (m.z - 2.6)).length() < 1.1:
				return true
	return false


func man_stern() -> void:
	var ms := _stern_muzzles()
	if ms.is_empty():
		return
	stern_at = true
	var m: Vector3 = ms[0]
	var q := Vector3(0.0, 0.0, m.z - 2.6)
	q.y = ShipLayout.floor_y(player_ship.prof, q.x, q.z)
	character.local = ShipLayout.free_near(player_ship.prof, player_ship.obstacles, q)
	character.position = character.local
	character.crouching = false
	character.armed = false
	var aft := -player_ship.forward()
	character.cam_yaw = atan2(-aft.x, -aft.z)
	character.cam_pitch = 0.0
	character.yaw = 0.0
	character.human.visible = false
	Sfx.play("gunport", character.global_position, -5.0)


func leave_stern() -> void:
	stern_at = false
	if _gun_arc != null:
		(_gun_arc.mesh as ImmediateMesh).clear_surfaces()
	if is_instance_valid(character) and character.human != null:
		character.human.visible = true
		character.camera.transform.basis = Basis.IDENTITY


## [lệch so với hướng thẳng ra sau (rad), góc ngóc nòng] theo camera.
func _stern_solution() -> Vector2:
	var aft := -player_ship.forward()
	aft.y = 0.0
	var look := Vector3(-sin(character.cam_yaw), 0, -cos(character.cam_yaw))
	return Vector2(clampf(aft.normalized().signed_angle_to(look, Vector3.UP), -Ship.STERN_ARC, Ship.STERN_ARC), _gun_elev())


func _stern_dir() -> Vector3:
	var aft := -player_ship.forward()
	aft.y = 0.0
	return aft.normalized()


func stern_fire() -> bool:
	if not stern_at or not _can_shoot() or player_ship.stern_reload > 0.0 or not _ammo_ok("round"):
		return false
	var sol := _stern_solution()
	player_ship.stern_volley(_stern_dir(), sol.x, sol.y, 0.3)
	_last_fire_ms = Time.get_ticks_msec()
	Sfx.shout("fire_chase", 3.0)
	return true


func _update_stern() -> void:
	if not stern_at:
		return
	var s := player_ship
	if not is_instance_valid(s) or mode != Mode.FOOT or character.ship != s or character.level != "deck" \
			or not character.alive or _dead or s.sinking or guns_locked():
		leave_stern()
		return
	var aft := _stern_dir()
	var base := atan2(-aft.x, -aft.z)
	character.cam_yaw = base + clampf(wrapf(character.cam_yaw - base, -PI, PI), -Ship.STERN_ARC, Ship.STERN_ARC)
	character.cam_pitch = clampf(character.cam_pitch, -GUN_PITCH - GunLay.HAND_SPAN, GUN_PITCH)
	var ms := _stern_muzzles()
	var mid: Vector3 = ((ms[0] as Vector3) + (ms[1] as Vector3)) * 0.5
	var sol := _stern_solution()
	var od := aft.rotated(Vector3.UP, sol.x)
	var cam := character.camera
	# Ngắm từ ngay ngoài vách đuôi, trên hai miệng nòng (đèn đuôi, xà buồm không che).
	cam.global_position = s.visual.to_global(Vector3(0.0, mid.y + 1.7, mid.z + 1.4))
	cam.look_at(cam.global_position + od * 20.0 + Vector3.UP * _gun_look(sol.y))
	cam.fov = 65.0
	_draw_gun_arc(s.stern_reload <= 0.0, s.visual.to_global(Vector3(0.0, mid.y, mid.z)), od, sol.y)


## Thuyền trưởng không cầm lái, bị đuổi: hai người trực pháo đuôi tự bắn kẻ nằm trong cung sau.
func _mate_stern(s: Ship) -> void:
	if _mate_hold_fire or not in_combat or s.bracing or stern_at or s.stern_reload > 0.0 or _stern_muzzles().is_empty():
		return
	var manned := false
	for c_v in s.crew:
		manned = manned or (is_instance_valid(c_v) and (c_v as Fighter).at_station() and str(c_v.station.kind) == "chaser")
	if not manned:
		return
	for e_v in enemies:
		if not is_instance_valid(e_v) or (e_v as Ship).sinking or not _is_foe(e_v):
			continue
		var e: Ship = e_v
		var d := s.global_position.distance_to(e.global_position)
		if d < 20.0 or d > MATE_RANGE:
			continue
		var lead := e.global_position + e.velocity * (d / Game.BALL_SPEED)
		var tl := lead - s.global_position
		tl.y = 0.0
		if tl.normalized().dot(_stern_dir()) > cos(Ship.STERN_ARC):
			s.fire_stern(GunLay.hull(e, lead), 1.6)
			Sfx.shout("fire_chase", 3.0)
			return


# ---------- Hiểm hoạ biển trong giông ----------

var _sea_t := 20.0             # còn bao lâu tới hiểm hoạ kế
var spouts: Array = []
var waves_out: Array = []


func _update_sea_hazards(delta: float) -> void:
	if not is_instance_valid(player_ship):
		return
	spouts = spouts.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	waves_out = waves_out.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	if Waves.storm < 0.6 or not player_at_sea():
		_sea_t = maxf(_sea_t, 20.0)
		return
	_sea_t -= delta
	if _sea_t > 0.0:
		return
	_sea_t = randf_range(35.0, 70.0)
	if randf() < 0.5 and spouts.is_empty():
		spawn_spout()
	else:
		spawn_wave()


func spawn_spout(at := Vector3.ZERO) -> Waterspout:
	var c := player_ship.global_position
	if at == Vector3.ZERO:
		for i in 30:
			var p := c + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(220.0, 360.0)
			if is_open_sea(p, 60.0):
				at = p
				break
		if at == Vector3.ZERO:
			return null
	var s := Waterspout.new()
	s.world = self
	add_child(s)
	s.global_position = at
	s.velocity = (c - at).normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5)) * randf_range(5.0, 8.0)
	spouts.append(s)
	Game.say(tr("Vòi rồng! Tránh xa ra!"))
	Sfx.shout("spout", 6.0)
	return s


## dir: hướng sóng chạy; mặc định chọn ngẫu nhiên, sinh cách tàu 240 m phía đầu nguồn.
func spawn_wave(dir := Vector3.ZERO) -> RogueWave:
	if dir == Vector3.ZERO:
		dir = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	dir = dir.normalized()
	var s := RogueWave.new()
	s.dir = dir
	add_child(s)
	s.global_position = player_ship.global_position - dir * 240.0
	s.hit.connect(_on_wave_hit)
	waves_out.append(s)
	Game.say(tr("Sóng độc! Quay mũi hoặc đuôi đón sóng, giữ Space để nấp!"))
	Sfx.shout("rogue", 6.0)
	return s


func _on_wave_hit(s: Ship, head_on: bool) -> void:
	if s != player_ship:
		return
	Game.say(tr("Đón sóng đúng hướng, tàu chỉ chao nhẹ.") if head_on else tr("Sóng đánh ngang mạn!"))


## Có sóng độc đang lao tới gần tàu mình (cho phép nấp dù không đánh nhau).
func wave_coming() -> bool:
	for w_v in waves_out:
		if not is_instance_valid(w_v):
			continue
		var wv: RogueWave = w_v
		var d := (player_ship.global_position - wv.global_position).dot(wv.dir)
		if d > -5.0 and d < 130.0:
			return true
	return false


# ---------- Căn cứ ----------

func home_island() -> Island:
	for isl: Island in islands:
		if str(isl.def["id"]) == Home.ISLAND:
			return isl
	return null


## Đang đứng cạnh bàn sổ sách giữa căn cứ?
func at_home_desk() -> bool:
	var isl := home_island()
	if isl == null or mode != Mode.FOOT or character.ship != null or character.level != "land":
		return false
	return Vector2(character.global_position.x - isl.home_desk.x, character.global_position.z - isl.home_desk.z).length() < 4.0


func open_home() -> void:
	# Ghé nhà: thợ xưởng vá tàu, quán đãi rượu.
	# Pháo hỏng, buồm rách mà thân còn đầy máu cũng phải sửa (trước đây thợ xưởng chỉ nhìn máu thân).
	if Home.level("xuong") > 0 and is_instance_valid(player_ship) and ShipDamage.port_cost(player_ship) > 0:
		player_ship.repair_full()
		Game.say(tr("Thợ xưởng đã vá xong tàu."))
	if Home.level("quan") > 0 and Game.morale < 75.0:
		Game.morale = 75.0
		Game.say(tr("Quán đãi anh em một chầu: nhuệ khí lên lại."))
	hud.open_home()


func on_home_built() -> void:
	var isl := home_island()
	if isl != null:
		isl.build_home()
	refresh_player_ship()
	Game.save_game()


# ---------- Bản đồ kho báu ----------

## Nhặt được mảnh với xác suất chance; đủ mảnh thì vẽ ra chỗ chôn.
func maybe_map_piece(chance: float) -> void:
	if randf() > chance:
		return
	var line := Treasure.add_piece(self)
	if line != "":
		Game.say(line)
	Game.save_game()


## Khoảng cách từ chân người tới kho chưa đào gần nhất, có manh mối hay không (1e9 nếu không đứng trên bờ).
func dig_distance() -> float:
	if mode != Mode.FOOT or character.ship != null or character.level != "land":
		return 1e9
	return float(Charts.hoard_near(character.global_position).get("d", 1e9))


func dig_treasure() -> void:
	if dig_distance() > Treasure.DIG_R:
		return
	var at := character.global_position
	var hoard: String = Charts.hoard_near(at)["id"]
	chart_keeper.dig(hoard)
	Game.maps_dug += 1
	if HandDeed.instant:
		character.human.play("u2/Farm_Harvest", 0.1)      # tay thật thì đang quỳ bới dở (HandDeed "dao")
	for i in 3:
		FX.dust(self, at + Vector3(randf_range(-0.6, 0.6), 0.2, randf_range(-0.6, 0.6)))
	Sfx.play("dig")
	Sfx.play("chest_open", null, -6.0)
	var gold := int(Treasure.dig_gold(Game.tier(Game.current), randf()) * float(Treasure.RANK_GOLD[int(Charts.places[hoard]["rank"]) - 1]) * (1.0 + Mates.bonus("loot")))
	Game.add_gold(gold)
	Economy.add_res("rum", 6)
	var extra := ""
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var id := Mates.next_general(rng)
	if id != "" and randf() < 0.5:
		Mates.add_shards(id, 3)
		extra = tr(", 3 mảnh %s") % tr(str(Mates.info(id).name))
	Sfx.play("coins_big")
	Game.say(tr("Đào trúng kho! +%s vàng, 6 rượu rum%s.") % [HUD.fmt(gold), extra])
	Game.save_game()


# ---------- Chiến hạm huyền thoại ----------

var bosses := {}                 # id -> Ship đang ngoài khơi


func _update_legends() -> void:
	var at := focus_position()
	for id: String in Legends.LIST:
		var s: Ship = bosses.get(id) if bosses.get(id) != null and is_instance_valid(bosses.get(id)) else null
		var d := Vector2(at.x - Legends.lair(id).x, at.z - Legends.lair(id).z).length()
		if s == null:
			bosses.erase(id)
			# Q1: bước cốt truyện "Mắt Bão mở" gọi Sương Ma ra lần nữa dù đã hạ (không thưởng lần hai).
			if (not Legends.beaten(id) or quest_event("wants_legend", [id]) == true) and d < Legends.appear_r(id) and player_at_sea():
				if not _spawn_queue.any(func(q: Dictionary) -> bool: return str(q.get("boss", "")) == id):
					var plan := _boss_plan(id)
					plan["soon"] = true
					_spawn_queue.append(plan)      # AP2: tàu to nhất game, dựng dần chứ không dựng một khung
		elif not s.sinking and not s.boarded and d > Legends.LEAVE and at.distance_to(s.global_position) > Legends.LEAVE:
			enemies.erase(s)
			bosses.erase(id)
			s.queue_free()


## Dựng xong ngay (kịch bản thử). Lúc chơi thì qua _spawn_queue.
func spawn_boss(id: String) -> Ship:
	var plan := _boss_plan(id)
	_enemy_hull(plan)
	_enemy_stations(plan)
	return _boss_ready(plan)


func _boss_plan(id: String) -> Dictionary:
	var info: Dictionary = Legends.LIST[id]
	var base: Dictionary = Game.SHIPS[int(info.tier)]
	var spec: Dictionary = base.duplicate()
	spec["hp"] = float(base["hp"]) * float(info.hp)
	spec["dmg"] = float(base["dmg"]) * float(info.dmg)
	spec["speed"] = float(base["speed"]) * float(info.speed)
	spec["reload"] = float(base["reload"]) * 0.9
	var p := Legends.lair(id)
	for i in 30:
		if is_open_sea(p, 200.0):
			break
		p += Vector3(randf_range(-250, 250), 0, randf_range(-250, 250))
	return {"pos": p, "fac": "pirate", "nat": "", "tier": int(info.tier), "spec": spec, "fast": false, "boss": id}


func _boss_ready(plan: Dictionary) -> Ship:
	var id: String = plan["boss"]
	var info: Dictionary = Legends.LIST[id]
	var e: Ship = plan["ship"]
	e.display_name = tr("Chiến hạm huyền thoại  ·  %s") % tr(str(info.name))
	e.loot_gold = int(info.gold / Economy.CAPTURE_MULT)
	e.ram_level = 3 if str(info.style) == "ram" else 0
	UpgradeProps.mount(e, 0, mini(e.ram_level, 2))      # mũi sắt nhìn thấy được
	e.set_meta("legend", id)
	enemies.append(e)
	e.set_meta("spots", Crew.activity_spots(e))
	e.set_meta("spot_claims", {})
	e.crew_max = (e.get_meta("stations") as Array).size()
	e.crew_count = e.crew_max
	bosses[id] = e
	if str(info.style) == "ghost" and weather != null:
		weather.call("set_state", "fog", false)
	var warn := ""
	var mine := Game.tier(Game.current)
	if mine < int(info.tier) - 1:
		warn = tr(" Tàu bạn còn nhỏ hơn nó nhiều: đánh không lại thì chạy.")
	Game.say(tr("%s đang tới. %s%s") % [tr(str(info.name)), tr(str(info.rumor)), warn])
	return e


func _award_legend(e: Ship) -> void:
	if not e.has_meta("legend"):
		return
	var id := str(e.get_meta("legend"))
	e.remove_meta("legend")
	bosses.erase(id)
	quest_event("on_legend_down", [id])
	if Legends.beaten(id):
		return
	var info: Dictionary = Legends.LIST[id]
	Game.legends.append(id)
	Game.add_gold(int(info.gold))
	Mates.add_shards(str(info.mate), Mates.UNLOCK_SHARDS)
	Game.say(tr("Bạn đã hạ %s! Thưởng %s vàng và %d mảnh %s.") % [tr(str(info.name)), HUD.fmt(int(info.gold)), Mates.UNLOCK_SHARDS, tr(str(Mates.info(str(info.mate)).name))])
	Game.save_game()


# ---------- Tàu tướng: săn mảnh thuyền phó ----------

const GENERAL_RESPAWN := 240.0
const GENERAL_HP := Vector2(1.15, 0.15)       # máu tàu tướng x (x + y * độ hiếm)
const GENERAL_LOOT := Vector2(1.6, 0.4)     # vàng tàu tướng x (x + y * độ hiếm)
var general: Ship                # tàu tướng đang lang thang
var _general_t := 45.0


func _update_general(delta: float) -> void:
	if general != null and is_instance_valid(general) and not general.sinking:
		return
	_general_t -= delta
	if _general_t <= 0.0:
		_general_t = GENERAL_RESPAWN
		var who := _next_general("")
		if who != "" and not _spawn_soon(true, "pirate", null, "", -1, {"general": who}):
			_general_t = 20.0


func _next_general(id: String) -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return id if id != "" else Mates.next_general(rng)


## Dựng xong ngay (kịch bản thử). Lúc chơi thì qua _spawn_soon.
func spawn_general(id := "") -> Ship:
	var who := _next_general(id)
	if who == "":
		return null
	var e := _spawn_enemy(true, "pirate")
	if e == null:
		_general_t = 20.0
		return null
	return _make_general(e, who)


func _make_general(e: Ship, who: String) -> Ship:
	var r := int(Mates.info(who).r)
	e.max_hp *= GENERAL_HP.x + GENERAL_HP.y * r
	e.hp = e.max_hp
	e.reload_time *= 0.8
	e.spec["dmg"] = float(e.spec["dmg"]) * (1.05 + 0.08 * r)
	e.loot_gold = int(e.loot_gold * (GENERAL_LOOT.x + GENERAL_LOOT.y * r))
	e.set_meta("general", who)
	e.display_name = tr("Tàu tướng  ·  %s") % tr(str(Mates.info(who).name))
	general = e
	Game.say(tr("Có tin: %s đang cho tàu lảng vảng ngoài khơi (dấu sao vàng trên hải đồ).") % tr(str(Mates.info(who).name)))
	return e


## Hạ được tàu tướng (hay may mắn ở tàu hải tặc thường): nhận mảnh.
func _award_shards(e: Ship, captured: bool) -> void:
	if e.has_meta("general"):
		var who := str(e.get_meta("general"))
		var n := Mates.UNLOCK_SHARDS if captured else 4
		Mates.add_shards(who, n)
		e.remove_meta("general")
		general = null
		Game.say(tr("%s: nhận %d mảnh %s (đang có %d).") % [tr("Chiếm được tàu tướng") if captured else tr("Hạ được tàu tướng"), n, tr(str(Mates.info(who).name)), Mates.shards(who)])
		if not Mates.owned(who) and Mates.shards(who) >= Mates.UNLOCK_SHARDS:
			Game.say(tr("Đủ mảnh chiêu mộ %s: mở bảng thuyền phó (phím P).") % tr(str(Mates.info(who).name)))
	elif e.faction == "pirate" and randf() < 0.15:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var lucky := Mates.next_general(rng)
		if lucky != "":
			Mates.add_shards(lucky, 1)
			Game.say(tr("Trong đống đồ có 1 mảnh %s.") % tr(str(Mates.info(lucky).name)))


func _spawn_crew_member(s: Ship, rec: Dictionary, st: Dictionary, at: Vector3) -> Fighter:
	var top := str(st.kind) == "top"
	var cid := int(rec.get("id", 0))
	var made: Human = _own_prep.take(int(_own_ids[cid])) if _own_ids.has(cid) else null
	_own_ids.erase(cid)
	var f := Fighter.spawn(self, s.visual, at, "crew", Crew.outfit("player", cid) if made == null else {}, s, Sniper.new() if top else null, made)
	f.display_name = tr("Thuỷ thủ")
	f.human.set_arms(Weapons.random_melee(int(rec.get("id", 0))), "sung_ngan")
	f.crew_id = int(rec.get("id", -1))
	f.hp = 110.0
	f.max_hp = 110.0
	f.damage = 20.0 * (1.0 + Mates.bonus("board"))
	f.loot = 0
	f.job = "station"
	f.rotation.y = float(st.yaw)
	f.assign(st)
	if top:
		f.display_name = tr("Lính bắn tỉa")
		(f as Sniper).setup()
	s.crew.append(f)
	return f


var _own_prep: CrewPrep          # AR5: thuỷ thủ mình dựng sẵn trong 2,5 giây tàu địch xin hàng, hết trận chỉ việc nhận
var _own_ids := {}               # mã thuỷ thủ -> thứ tự trong _own_prep


func _prep_own_crew() -> void:
	_own_prep = CrewPrep.new()
	_own_ids = {}
	for rec: Dictionary in Game.crew:
		var cid := int(rec.get("id", 0))
		if _own_ids.has(cid):
			continue
		_own_ids[cid] = _own_prep.rows.size()
		_own_prep.add(Crew.outfit("player", cid), false)
		_own_prep.rows[-1]["melee"] = Weapons.random_melee(cid)


## Tàu địch lại gần thì dựng đủ người thật theo số đang có; ra xa thì cất người, chỉ giữ con số.
const CREW_SPAWN_R := 240.0
const CREW_DESPAWN_R := 330.0
const CREW_PREP_R := 310.0       # từ đây bắt đầu dựng dần người cho tàu đó (scripts/crew_prep.gd)
const CREW_NOW_R := 120.0        # gần cỡ này nhìn rõ boong trống: dựng gấp
const CREW_NOW_T := 0.35         # dựng gấp mà quá chừng này giây chưa xong thì làm nốt trong một khung
var _crew_lod_t := 0.0
var _crew_preps := {}            # id tàu -> {ship, prep: CrewPrep, ready: bool, t: đã dựng gấp mấy giây}


## Chọn sẵn từng người trên tàu e; _step_crew_preps dựng dần mỗi khung một ít.
func _prep_ship_crew(e: Ship) -> void:
	var sts: Array = e.get_meta("stations", [])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(e.get_instance_id()))
	var prep := CrewPrep.new()
	for i in mini(e.crew_count, sts.size()):
		var kind := str(sts[i].kind)
		var captain := kind == "helm"
		var outfit: Variant = Crew.captain_outfit(e.faction, rng.randi() & 0xffff, e.nation) if captain else Crew.outfit(e.faction, rng.randi() & 0xffff, e.nation)
		if kind == "top" and outfit is Dictionary:
			# Xạ thủ địch mặc áo đỏ, khăn đỏ cho dễ nhận từ xa.
			outfit["shirt"] = Color(0.78, 0.12, 0.08)
			outfit["hat"] = "bandana"
			outfit["hat_color"] = Color(0.75, 0.08, 0.06)
		var pistol := rng.randf() < 0.3
		prep.add(outfit, pistol, {"loot": 150 if captain else rng.randi_range(20, 45)})
	_crew_preps[e.get_instance_id()] = {"ship": e, "prep": prep, "ready": false, "t": 0.0}
	# Quân mình ra lan can cũng cầm súng dài: nhờ tính luôn từ giờ.
	if is_instance_valid(player_ship):
		for c_v: Variant in player_ship.crew:
			if is_instance_valid(c_v) and (c_v as Fighter).alive:
				(c_v as Fighter).human.ask_gear((c_v as Fighter).human.melee_id, "sung_truong")


func _step_crew_preps() -> void:
	WornGear.poll()
	if _own_prep != null and not _own_prep.step():
		return
	var next := {}
	for id: int in _crew_preps:
		var c: Dictionary = _crew_preps[id]
		var d := 0.0
		if is_instance_valid(c.ship):
			d = (c.ship as Ship).global_position.distance_to(focus_position())
		if not is_instance_valid(c.ship) or (c.ship as Ship).crew_spawned or (c.ship as Ship).sinking or d > CREW_DESPAWN_R:
			_crew_preps.erase(id)
			return
		if d < CREW_NOW_R:
			# Tàu hiện ra sát bên: làm gấp, mỗi khung 5 ms, xong là lên boong; quá hạn thì dựng nốt ngay.
			c.t = float(c.t) + get_process_delta_time()
			if (c.prep as CrewPrep).step(5000) or float(c.t) > CREW_NOW_T:
				_spawn_ship_crew(c.ship)
			return
		if next.is_empty() and not bool(c.ready):
			next = c
	if not next.is_empty():
		next.ready = (next.prep as CrewPrep).step()


func _update_enemy_crews(delta: float) -> void:
	_crew_lod_t -= delta
	if _crew_lod_t > 0.0:
		return
	_crew_lod_t = 0.5
	var focus := focus_position()
	_update_alarm()
	_update_morale(0.5)
	_update_mate(0.5)
	if is_instance_valid(player_ship) and not player_ship.sinking and not player_ship.boarded:
		_update_helmsman(player_ship)
	_update_general(0.5)
	_update_legends()
	for e_v in enemies:
		if not is_instance_valid(e_v):
			continue
		var e: Ship = e_v
		if e.sinking:
			continue
		var ai: Node = e.get_meta("ai", null)
		var hostile := Bounty.foe(e)
		var near_player := is_instance_valid(player_ship) and e.global_position.distance_to(player_ship.global_position) < 500.0
		e.alarm = e.boarded or (hostile and near_player) or (ai != null and float(ai.get("aggro")) > 0.0)
		if e.has_meta("sab_alarm"):      # AF2: tàu đang neo của nhiệm vụ phá tàu, báo động do scripts/sabotage.gd quyết
			e.alarm = e.boarded or bool(e.get_meta("sab_alarm"))
		var d := e.global_position.distance_to(focus)
		if not e.crew_spawned and d < CREW_PREP_R and not _crew_preps.has(e.get_instance_id()):
			_prep_ship_crew(e)
		if not e.crew_spawned and d < CREW_SPAWN_R:
			if bool(_crew_preps[e.get_instance_id()].ready):
				_spawn_ship_crew(e)
		elif e.crew_spawned and d > CREW_DESPAWN_R and not e.boarded:
			_despawn_ship_crew(e)


# ---------- Bắn súng qua lại giữa hai tàu (áp mạn hoặc ở rất gần) ----------

const MUSKET_RANGE := 60.0
var _musket_with: Ship = null
var _musket_t := 0.0
var _invaded := 0                # số địch đã nhảy sang tàu mình ở trận áp mạn này (kiểm thử đọc)


## Chỗ đứng sát lan can mạn side (-1 trái, +1 phải), rải dọc thân tàu theo k.
func _rail_spot(s: Ship, side: float, k: int) -> Vector3:
	var z := ShipLayout.z_of(s.prof, 0.24 + fmod(k * 0.137, 0.46))
	var x := side * (ShipLayout.deck_half_width(s.prof, z) - 0.4)
	return ShipLayout.rail_near(s.prof, s.obstacles, Vector3(x, ShipLayout.floor_y(s.prof, x, z), z))


## Tàu đang trong tầm súng: tàu đang áp mạn, hoặc tàu địch thù địch gần nhất dưới 60 m.
func _musket_target() -> Ship:
	if not _boarding.is_empty():
		return _boarding["enemy"]
	var best: Ship = null
	var bd := MUSKET_RANGE
	for e_v in enemies:
		if not is_instance_valid(e_v):
			continue
		var e: Ship = e_v
		var hostile := e.alarm and not e.has_meta("doomed") and (e.faction != "merchant" or Time.get_ticks_msec() - _last_fire_ms < 30000)
		var d := e.global_position.distance_to(player_ship.global_position) - e.half_beam - player_ship.half_beam
		if hostile and not e.sinking and e.crew_spawned and d < bd:
			bd = d
			best = e
	return best


## Đưa một phần người ra lan can (lúc chưa áp mạn: người dự bị và người kéo buồm; pháo thủ vẫn nạp pháo).
func _man_rail(s: Ship, other: Ship) -> void:
	var side := 1.0 if (other.global_position - s.global_position).dot(s.right()) > 0.0 else -1.0
	var k := 0
	for c_v in s.crew:
		if not is_instance_valid(c_v):
			continue
		var c: Fighter = c_v
		if c.alive and c.ship == s and str(c.station.get("kind", "")) in ["reserve", "sail"] and not c.shooter:
			k += 1
			c.take_rail(_rail_spot(s, side, k), side * PI * 0.5)


func _leave_rail(s: Ship) -> void:
	if not is_instance_valid(s):
		return
	for c_v in s.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).alive and (c_v as Fighter).shooter:
			(c_v as Fighter).leave_rail()


func _update_muskets(delta: float) -> void:
	if not is_instance_valid(player_ship) or player_ship.sinking:
		return
	_musket_t -= delta
	if _musket_t <= 0.0:
		_musket_t = 0.6
		var t := _musket_target()
		if t != _musket_with:
			if _boarding.is_empty():
				_leave_rail(player_ship)
				_leave_rail(_musket_with if is_instance_valid(_musket_with) else null)
				if t != null:
					_man_rail(player_ship, t)
					_man_rail(t, player_ship)
			_musket_with = t
	if not is_instance_valid(_musket_with) or _musket_with.sinking:
		return
	_volley(player_ship, _musket_with, delta)
	_volley(_musket_with, player_ship, delta)


## Xạ thủ của tàu a ở lan can (người trên chòi tự lo, xem scripts/sniper.gd) bắn vào người đang lộ trên tàu b.
func _volley(a: Ship, b: Ship, delta: float) -> void:
	var targets: Array = []
	var ready: Array = []
	for c_v in a.crew:
		if not is_instance_valid(c_v):
			continue
		var c: Fighter = c_v
		if not c.alive or c.ship != a or not c.route.is_empty() or not c.shooter:
			continue
		c.musket_t -= delta
		if c.musket_t <= 0.0:
			ready.append(c)
	if ready.is_empty():
		return
	for o_v in combatants:
		if not is_instance_valid(o_v) or not bool(o_v.get("alive")) or o_v == character:
			continue
		var o: Fighter = o_v as Fighter
		if o != null and o.ship == b and (o.team == "enemy") != (a.faction != "player") and ShipLayout.deck_of(b.prof, o.position) == 0 \
				and not ShipLayout.in_cabin(b.prof, o.position):
			targets.append(o)
	# Thuyền trưởng (người chơi) lộ trên boong cũng là mục tiêu của địch.
	var captain_exposed := a != player_ship and character.active and character.alive and character.ship != null \
		and character.level != "hold" and not ShipLayout.in_cabin(character.ship.prof, character.local)
	for c_v in ready:
		var f: Fighter = c_v
		f.musket_t = randf_range(4.5, 7.5) * (1.0 if _boarding.is_empty() or hauling() else 3.0)
		var tgt: Node3D = null
		if captain_exposed and (targets.is_empty() or randf() < 0.08):
			tgt = character
		elif not targets.is_empty():
			tgt = targets[randi() % targets.size()]
		if tgt == null:
			continue
		var d := f.global_position.distance_to(tgt.global_position)
		if d > MUSKET_RANGE + 20.0:
			continue
		var chance := clampf(0.5 - d * 0.006, 0.08, 0.45) * (0.5 if tgt == character else 1.0)
		f.shoot_across(tgt, randf() < chance)


## Chỗ đáp xuống boong tàu s ở phía side (rải ra, không dồn một điểm).
func _land_spot(s: Ship, side: float, near_z: float) -> Vector3:
	var z := clampf(near_z + randf_range(-3.5, 3.5), ShipLayout.z_of(s.prof, 0.22), ShipLayout.z_of(s.prof, 0.7))
	var x := ShipLayout.deck_half_width(s.prof, z) * side * randf_range(0.15, 0.8)
	return ShipLayout.move_on_deck(s.prof, s.obstacles, Vector3(x, 0, z), Vector2.ZERO)


func _on_hazard(kind: String) -> void:
	Sfx.shout("leak" if kind == "leak" else "fire", 8.0)
	Game.say({"fire": tr("Cháy trên boong!"), "leak": tr("Thủng thân tàu! Nước đang vào."),
		"powder": tr("Cháy KHO THUỐC SÚNG! Dập ngay kẻo nổ!"), "blast": tr("Kho thuốc súng phát nổ!")}.get(kind, ""))


# ---------- Đầu hàng và tù binh ----------

const SURRENDER_MORALE := 35.0


## Địch còn lại buông vũ khí: mỗi người ngẫu nhiên xin theo mình, bị giam, hoặc (hết chỗ) được thả.
func _surrender(left: Array) -> void:
	var joined := 0
	var jailed := 0
	var freed := 0
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cap := Crew.brig_cap(player_ship)
	for f_v in left:
		var f: Fighter = f_v
		f.surrender()
		if rng.randf() < 0.4 and Game.crew.size() < player_ship.crew_max:
			Crew.hire(1, player_ship.crew_max)
			joined += 1
		elif Game.prisoners.size() < cap:
			Game.crew_seq += 1
			Game.prisoners.append({"id": Game.crew_seq})
			jailed += 1
		else:
			freed += 1
	var parts: Array = []
	if joined > 0:
		parts.append(tr("%d người xin theo bạn") % joined)
	if jailed > 0:
		parts.append(tr("%d bị đưa vào buồng giam (%d/%d)") % [jailed, Game.prisoners.size(), cap])
	if freed > 0:
		parts.append(tr("%d được thả vì buồng giam đầy") % freed)
	Game.say(tr("Địch đầu hàng! %s.") % ", ".join(parts))
	Sfx.shout("surrender")


## Tù binh đứng trong xà lim (chỉ để nhìn).
func _spawn_prisoners(s: Ship) -> void:
	for n: Node in s.get_meta("prisoner_nodes", []):
		if is_instance_valid(n):
			n.queue_free()
	var nodes: Array = []
	var cells: Array = s.built.get("cells", [])
	for i in mini(Game.prisoners.size(), cells.size()):
		var c: Dictionary = cells[i]
		var h := Human.create(Crew.outfit("pirate", int((Game.prisoners[i] as Dictionary).get("id", i))), i)
		s.visual.add_child(h)
		h.position = c.pos
		h.rotation.y = float(c.yaw)
		h.play("u2/Idle_FoldArms" if i % 2 == 0 else Human.A_IDLE, 0.0)
		h.anim.seek(randf() * 2.0)
		nodes.append(h)
	s.set_meta("prisoner_nodes", nodes)


## Bán (ở cảng), xử lấy tiền thưởng, hoặc thả n tù binh.
func prisoner_action(kind: String, n: int) -> void:
	n = mini(n, Game.prisoners.size())
	if n <= 0:
		return
	var why := prisoner_block(kind)
	if why != "":
		Game.say(why)
		return
	for i in n:
		Game.prisoners.pop_back()
	match kind:
		"sell":
			Game.add_gold(n * Crew.PRISONER_PRICE)
			Game.say(tr("Đã bán %d tù binh, thu %d vàng.") % [n, n * Crew.PRISONER_PRICE])
		"execute":
			Game.add_gold(n * Crew.PRISONER_BOUNTY)
			Game.say(tr("Đã xử %d tù binh, nhận %d vàng tiền thưởng.") % [n, n * Crew.PRISONER_BOUNTY])
		_:
			Game.say(tr("Đã thả %d tù binh.") % n)
	_spawn_prisoners(player_ship)
	Game.save_game()
	if kind != "execute" or not plank.run(player_ship, n, n * Crew.PRISONER_BOUNTY):
		Sfx.play("coin")


## Vì sao lúc này không bán / không xử tù binh được ("" = được). Bán chỉ ở cảng, xử chỉ ngoài biển (AQ2).
func prisoner_block(kind: String) -> String:
	match kind:
		"sell":
			return "" if at_port() else tr("Chỉ bán được tù binh khi tàu đậu ở cảng.")
		"execute":
			if at_port():
				return tr("Xử người ngay bến cảng thì lính kéo tới. Ra biển đã.")
			if in_combat or not _boarding.is_empty():
				return tr("Đang đánh nhau, để sau.")
			if not is_instance_valid(player_ship) or player_ship.sinking or plank.site(player_ship).is_empty():
				return tr("Chỗ này cạn hoặc vướng, không bắc ván được. Cho tàu ra biển đã.")
	return ""


## Đang thật sự ở cảng: tàu mình nằm sát cầu tàu của cảng đang ghé.
func at_port() -> bool:
	if not is_instance_valid(_land_island) or not _land_island.has_port or not is_instance_valid(player_ship):
		return false
	var d := player_ship.global_position - _land_island.pier_end
	return Vector2(d.x, d.z).length() < player_ship.half_len + 60.0


var _last_fire_ms := -999999
var _force_alarm := false        # kiểm thử: giữ báo động


## Tàu thù thật sự (hải tặc; tàu tuần tra chỉ khi đang bị truy nã) trong bán kính r.
func _threats_near(r: float) -> bool:
	for e_v in enemies:
		if not is_instance_valid(e_v):
			continue
		var e: Ship = e_v
		var hostile := Bounty.foe(e)
		if hostile and not e.sinking and not e.has_meta("doomed") and not Sabotage.quiet(e) and e.global_position.distance_to(player_ship.global_position) < r:
			return true
	return false


## Tàu mình báo động: có tàu thù gần, đang áp mạn, hoặc vừa bắn (30 giây). Không báo động thì thuỷ thủ sinh hoạt.
func _update_alarm() -> void:
	var s := player_ship
	if not is_instance_valid(s):
		return
	# Lọt tầm địch thì vào; phải ra xa hơn một quãng mới thôi, khỏi chuông đổ liên tục ở mép tầm.
	var r := COMBAT_LEAVE_R if in_combat else COMBAT_ENTER_R
	var threat := s.boarded or not _boarding.is_empty() or _threats_near(r) or _fort_near(r) \
		or Time.get_ticks_msec() - _hit_ms < 30000
	var on := not _dead and not s.sinking and (_force_alarm or combat_manual or threat)
	if on != in_combat:
		in_combat = on
		if on:
			Sfx.play("combat_bell", null, -3.0)
			Sfx.shout("combat_on", 6.0)
			Game.say(tr("Chuông báo động! Thuỷ thủ về vị trí chiến đấu."))
		elif not _dead:
			Sfx.shout("combat_off", 6.0)
			Game.say(tr("Hết báo động."))
	s.alarm = on


# ---------- Hạm đội ----------

var _fleet_t := 0.0
var _fleet_rng := RandomNumberGenerator.new()


func _update_fleet(delta: float) -> void:
	_fleet_t += delta
	if _fleet_t < 1.0:
		return
	Home.tick(_fleet_t)
	var news := Fleet.tick(_fleet_t, _fleet_rng)
	_fleet_t = 0.0
	for line: String in news:
		Game.say(tr("Hạm đội: %s") % line)
		Sfx.play("coin")
	if not news.is_empty():
		Game.save_game()


# ---------- Đạn và thùng thuốc nổ ----------

const AMMO_ORDER := ["round", "chain", "heavy"]
const AMMO_NAMES := {"round": "đạn tròn", "chain": "đạn xích", "heavy": "đạn nặng", "bomb": "đạn pháo cối"}
const BARREL_MAX := 3            # số thùng bày sẵn ở đuôi; hết thì lăn thùng trong kho ra (Ammo "barrel")
const BARREL_RECHARGE := 12.0
var barrels := BARREL_MAX
var _barrel_t := 0.0
var _ammo_dry := false           # đã báo "hết sạch đạn pháo mạn" cho lần cạn kho này chưa  # no-tr
var _ammo_fallback := false      # đang bắn loại khác vì hết đạn tròn: có đạn tròn lại thì tự về đạn tròn


## Phím X: đổi loại đạn (cần nâng "Pháo mạn nặng" cấp 1). Loại nào trong kho đã hết thì bỏ qua.
func cycle_ammo() -> void:
	if Economy.level("ship", "phao") < 1:
		Game.say(tr("Đạn xích và đạn nặng mở sau khi nâng \"Pháo mạn nặng\" cấp 1 ở xưởng tàu."))
		return
	var s := player_ship
	var at := AMMO_ORDER.find(s.ammo)
	for k in range(1, AMMO_ORDER.size()):
		var kind: String = AMMO_ORDER[(at + k) % AMMO_ORDER.size()]
		if s.ammo_limited and Ammo.count(kind) <= 0:
			continue
		s.ammo = kind
		_ammo_fallback = false
		Sfx.shout("ammo_" + kind, 1.0)
		Game.say(tr("Nạp %s (còn %d viên).") % [tr(str(AMMO_NAMES[kind])), Ammo.count(kind)])
		return
	Game.say(tr("Trong kho không còn loại đạn nào khác."))


## Tàu mình còn đạn loại này không (bỏ trống = loại pháo mạn đang nạp); hết thì báo ngắn gọn.
func _ammo_ok(kind := "") -> bool:
	var s := player_ship
	var k: String = s.ammo if kind == "" else kind
	if not s.ammo_limited or Ammo.count(k) > 0:
		return true
	Game.say(tr("Hết %s. Ghé xưởng tàu ở cảng mua thêm (nút Đạn pháo).") % tr(str(AMMO_NAMES[k])))
	return false


## Loại đạn đang nạp vừa hết: tự chuyển sang loại còn trong kho (ưu tiên đạn tròn) và báo một lần.
## Đang bắn tạm loại khác mà có đạn tròn lại (mua, thu từ tàu chiếm được) thì về đạn tròn.
func _update_ammo() -> void:
	var s := player_ship
	if not is_instance_valid(s) or not s.ammo_limited:
		return
	# Lần đầu kho đạn tròn vơi quá nửa: nhắc một lần chỗ mua.
	if not Game.hints.has("ammo") and Ammo.count("round") * 2 < Ammo.cap("round"):
		hint("ammo", tr("Đạn pháo có hạn, kho đạn tròn đã vơi quá nửa. Mua thêm ở xưởng tàu của cảng (nút Đạn pháo)."))
	if _ammo_fallback and s.ammo != "round" and Ammo.count("round") > 0:
		s.ammo = "round"
		Game.say(tr("Nạp %s (còn %d viên).") % [tr(str(AMMO_NAMES["round"])), Ammo.count("round")])
	if Ammo.count(s.ammo) > 0:
		_ammo_dry = false
		_ammo_fallback = _ammo_fallback and s.ammo != "round"
		return
	for kind: String in ["round", "heavy", "chain"]:
		if kind != s.ammo and Ammo.count(kind) > 0 and Ammo.unlocked(kind):
			Game.say(tr("Hết %s: chuyển sang %s (còn %d viên).") % [tr(str(AMMO_NAMES[s.ammo])), tr(str(AMMO_NAMES[kind])), Ammo.count(kind)])
			_ammo_fallback = s.ammo == "round" or _ammo_fallback
			s.ammo = kind
			_ammo_dry = false
			Sfx.shout("ammo_" + kind, 1.0)
			return
	if not _ammo_dry:
		_ammo_dry = true
		Game.say(tr("Hết sạch đạn pháo mạn! Ghé xưởng tàu ở cảng mua thêm (nút Đạn pháo)."))


## Cập cảng lúc kho đạn tròn gần cạn mà không đủ vàng mua: cảng cho không một ít (AB1, khỏi kẹt cứng).
func _port_relief() -> void:
	var note := Ammo.relief()
	if note != "":
		Game.say(note)


## Phím B: thả một thùng thuốc nổ sau đuôi.
func drop_barrel() -> void:
	if not _can_shoot():
		return
	if barrels <= 0:
		Game.say(tr("Hết thùng thuốc nổ, đang lăn thùng mới ra.") if Ammo.count("barrel") > 0 else tr("Hết thùng thuốc nổ thả đuôi. Ghé xưởng tàu ở cảng mua thêm (nút Đạn pháo)."))
		return
	barrels -= 1
	Ammo.spend("barrel", 1)
	var s := player_ship
	var b := FireBarrel.new()
	b.owner_ship = s
	add_child(b)
	b.global_position = s.global_position - s.forward() * (s.half_len + 3.5)
	Sfx.shout("barrel", 2.0)
	Sfx.play("splash", b.global_position, -2.0, 0.85)


func _update_barrels(delta: float) -> void:
	# Số thùng bày ở đuôi không vượt số thùng còn trong kho.
	var top := mini(BARREL_MAX, Ammo.count("barrel"))
	barrels = mini(barrels, top)
	if barrels >= top:
		_barrel_t = 0.0
		return
	_barrel_t += delta
	if _barrel_t >= BARREL_RECHARGE:
		_barrel_t = 0.0
		barrels += 1


# ---------- Gài thuốc nổ lên tàu địch (L3, scripts/powder_keg.gd) ----------

var kegs: Array = []             # các PowderKeg đang cháy ngòi / đang nổ dây chuyền
var _sink_eject := false         # đã báo "tàu chìm dưới chân" cho lần này chưa  # no-tr


## Phím G (đi bộ trên tàu địch) hoặc [F] trong kho thuốc súng: đặt một thùng ngay trước mặt rồi châm ngòi.
## Phím G: quỳ xuống đặt thùng rồi châm ngòi (thùng chỉ hiện ra lúc tay đặt xuống).
func _plant_by_hand() -> void:
	var ch := character
	if ch.deed.on:
		return
	if ch.ship == null or ch.ship == player_ship or not (ch.ship in enemies) or Game.charges <= 0 or not ch.idle_hands():
		plant_keg()              # không gài được: để nó báo lý do
		return
	ch.deed.start("lam", {"h": 0.15}, func() -> void: plant_keg())


func plant_keg() -> PowderKeg:
	var ch := character
	var s := ch.ship
	if not ch.alive or s == null or not is_instance_valid(s) or s == player_ship or not (s in enemies) \
			or s.sinking or not (ch.level == "deck" or ch.level == "hold"):
		return null
	if Game.charges <= 0:
		Game.say(tr("Hết thùng thuốc nổ gài tàu. Mua ở cảng (tab Vũ khí) hoặc chiếm tàu địch để lấy."))
		return null
	var p := s.prof
	var fd := ch.facing_dir()
	var lp := ShipLayout.walk(p, s.obstacles, s.built.get("obstacles_hold", []), ch.local, Vector2(fd.x, fd.z) * 1.0, true, false)
	if ShipLayout.deck_of(p, lp) != ShipLayout.deck_of(p, ch.local):
		lp = ch.local
	lp = ShipLayout.off_hole(p, lp)
	Game.charges -= 1
	var k := PowderKeg.new()
	k.ship = s
	k.world = self
	k.powder = PowderKeg.near_powder(p, lp)
	# AF2: tàu neo của nhiệm vụ phá tàu thì ngòi cháy chậm (scripts/sabotage.gd).
	var slow: Variant = quest_event("keg_fuse", [s, k.powder])
	if slow != null and float(slow) > 0.0:
		k.fuse = float(slow)
	s.visual.add_child(k)
	k.position = lp
	k.rotation.y = randf() * TAU
	kegs.append(k)
	Sfx.play("barrel", k.global_position, 0.0)
	if k.powder:
		Game.say(tr("Gài thuốc nổ vào KHO THUỐC SÚNG! Ngòi %d giây: chạy khỏi tàu, nổ là cả tàu tung lên!") % int(k.fuse))
	else:
		Game.say(tr("Châm ngòi! %d giây nữa nổ: chạy khỏi tàu! (còn %d thùng)") % [int(k.fuse), Game.charges])
	return k


## Châm lại ngòi của thùng bị lính dập.
func relight_keg(k: Variant) -> void:
	if not is_instance_valid(k) or not (k as PowderKeg).out:
		return
	var slow: Variant = quest_event("keg_fuse", [(k as PowderKeg).ship, (k as PowderKeg).powder])
	(k as PowderKeg).relight(float(slow) if slow != null and float(slow) > 0.0 else PowderKeg.FUSE)
	Game.say(tr("Châm lại ngòi! %d giây nữa nổ: chạy khỏi tàu!") % int((k as PowderKeg).fuse))


## Mỗi khung: đếm ngược ngòi trên HUD; tàu địch chìm dưới chân thì người chơi rơi xuống biển (không kẹt theo xác tàu).
func _update_kegs() -> void:
	kegs = kegs.filter(func(k: Variant) -> bool: return is_instance_valid(k))
	var left := INF
	var aboard := false
	for k_v: Variant in kegs:
		var k: PowderKeg = k_v
		if k.exploded or k.out:
			continue
		left = minf(left, k.time_left())
		aboard = aboard or (is_instance_valid(k.ship) and character.ship == k.ship)
	if left == INF and not _dead and _boarding.is_empty():
		for e_v: Variant in enemies:
			if is_instance_valid(e_v) and (e_v as Ship).has_meta("doomed") and not (e_v as Ship).sinking:
				var df := (e_v as Ship).get_meta("doomed") as DoomedFuse
				if df != null and (character.ship == e_v or (e_v as Ship).global_position.distance_to(player_ship.global_position) < 260.0):
					var sec := int(ceilf(df.time_left()))
					hud.set_fuse(tr("Tàu địch nổ sau %d:%02d") % [sec / 60, sec % 60])
					_eject_from_sinking()
					return
	if left == INF or _dead:
		hud.set_fuse("")
	elif aboard:
		hud.set_fuse(tr("Châm ngòi: chạy khỏi tàu!  ·  %d") % int(ceilf(left)))
	else:
		hud.set_fuse(tr("Ngòi nổ: %d giây") % int(ceilf(left)))
	_eject_from_sinking()


func _eject_from_sinking() -> void:
	var ch := character
	var s := ch.ship
	if mode != Mode.FOOT or s == null or not is_instance_valid(s) or s == player_ship or not s.sinking:
		_sink_eject = false
		return
	# Dưới hầm: nước tràn vào gần như ngay; trên boong: khi mặt boong chỗ đứng ngập (hoặc tàu đã chìm sâu).
	var under := ch.global_position.y < Waves.height(ch.global_position.x, ch.global_position.z) + 0.2
	var wait := 1.0 if ch.level == "hold" else 3.5
	if s.has_meta("broken"):
		wait = 0.6   # thân gãy đôi dưới chân: rơi xuống biển luôn
	if not under and s._sink_t < wait:
		return
	var side := signf(ch.local.x) if absf(ch.local.x) > 0.05 else 1.0
	var out := s.visual.global_transform * Vector3(side * (s.half_beam + 2.5), 0.0, clampf(ch.local.z, -s.half_len * 0.8, s.half_len * 0.8))
	out.y = Waves.height(out.x, out.z) - 0.3
	var look := ch.pivot.global_rotation.y
	ch.climb = {}
	ch.enter_water(out, look)
	on_enter_water()
	if not _sink_eject:
		Game.say(tr("Tàu chìm dưới chân, bạn rơi xuống biển. Bơi về tàu mình!"))
	_sink_eject = true


# ---------- Nấp tránh đạn ----------

func _set_brace(on: bool) -> void:
	var s := player_ship
	if not is_instance_valid(s) or s.bracing == on:
		return
	s.bracing = on
	if on:
		Sfx.shout("brace", 4.0)


# ---------- Ống nhòm ----------

const SPY_RANGE := 700.0
var spying := false
var spy_target: Ship


## Giữ Z: phóng to theo hướng nhìn, soi tàu nằm giữa khung.
func _update_spy() -> void:
	var can := not _dead and not hunting() and hud.modal == "" and (mode == Mode.SAIL or (character.ship != null and character.level in ["deck", "top"]) or character.ship == null and character.level == "land")
	spying = can and Input.is_action_pressed("spy")
	if mode == Mode.FOOT:
		spying = character.spyglass(spying)      # ống tới mắt rồi mới nhìn được
	spy_target = null
	if spying:
		var cam := get_viewport().get_camera_3d()
		var look := -cam.global_transform.basis.z
		var flat := Vector2(look.x, look.z).normalized()
		var reach := SPY_RANGE * (2.0 if Economy.level("gear", "nhom") >= 1 else 1.0)
		var best := cos(deg_to_rad(9.0))
		for e_v in enemies:
			if not is_instance_valid(e_v) or (e_v as Ship).sinking:
				continue
			var to: Vector3 = (e_v as Ship).global_position - cam.global_position
			var d := Vector2(to.x, to.z).length()
			if d > reach or d < 1.0:
				continue
			var dot := flat.dot(Vector2(to.x, to.z) / d)
			if dot > best:
				best = dot
				spy_target = e_v
	hud.set_spy(spying, spy_text(spy_target))


func spy_text(e: Ship) -> String:
	if e == null:
		return tr("Chĩa vào một con tàu để soi")
	var men := e.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.alive).size() if e.crew_spawned else e.crew_count
	var lines: Array = ["%s  ·  %d m" % [e.display_name, int(e.global_position.distance_to(focus_position()))],
		tr("Thân %d / %d  ·  %d khẩu pháo  ·  %d người") % [int(e.hp), int(e.max_hp), int(e.spec["guns"]) * 2, men],
		tr("Chiếm được: khoảng %s vàng") % HUD.fmt(int(e.loot_gold * Economy.CAPTURE_MULT))]
	if e.has_meta("general"):
		lines.append(tr("Hạ được nhận mảnh %s") % tr(str(Mates.info(str(e.get_meta("general"))).name)))
	return "\n".join(lines)


# ---------- Chọn chiến lợi phẩm ----------

var _plunder := {}          # {reward, faction, tier} đang chờ chọn


func plunder_choose(kind: String) -> void:
	if _plunder.is_empty():
		return
	var info := Spoils.offer(_plunder, player_ship if is_instance_valid(player_ship) else null)
	_plunder = {}
	if kind == "quiet" and not Spoils.royal(info):
		kind = "repair"      # chỉ tàu hoàng gia mới tha cho về báo tin được
	if hud.modal == "plunder":
		hud.close_modal()
	match kind:
		"fleet":
			info["sent"] = Fleet.add(int(info.tier))
			if info.sent:
				Game.say(tr("Gửi %s về hạm đội (%d/%d). Cử đi chuyến ở bảng cảng, mục Hạm đội.") % [tr(str(Game.SHIPS[clampi(int(info.tier), 0, Game.SHIPS.size() - 1)]["name"])), Game.fleet.size(), Fleet.cap()])
			else:
				Game.say(tr("Hạm đội đã đủ tàu, đành bỏ lại."))
		_:
			if kind == "quiet" and not _boarding.is_empty():
				_boarding["spared"] = true
			Game.say(Spoils.take(kind, info, player_ship))
	Game.save_game()
	cutscene.chose(kind, info)


# ---------- Chế độ chiến đấu ----------

const COMBAT_ENTER_R := 450.0
const COMBAT_LEAVE_R := 560.0
var in_combat := false           # chỉ khi đang chiến đấu mới bắn được pháo
var combat_manual := false       # tự bấm phím V để rung chuông
var _hit_ms := -999999           # lần cuối tàu mình trúng đạn


func _fort_near(r: float) -> bool:
	for fo: Node3D in forts:
		if is_instance_valid(fo) and bool(fo.call("is_hostile")) and fo.global_position.distance_to(player_ship.global_position) < r:
			return true
	return false


## Phím V: rung chuông vào trận, hoặc thôi (khi không còn địch trong tầm).
func toggle_combat() -> void:
	_update_alarm()
	if combat_manual:
		combat_manual = false
		_update_alarm()
		if in_combat:
			Game.say(tr("Địch còn trong tầm, chưa nghỉ được."))
	elif in_combat:
		Game.say(tr("Đang chiến đấu rồi."))
	else:
		combat_manual = true
		_update_alarm()


## Muốn bắn pháo thì phải đang chiến đấu.
func _can_shoot() -> bool:
	if player_ship.bracing:
		return false
	_update_alarm()
	if in_combat:
		return true
	Sfx.shout("need_combat", 6.0)
	Game.say(tr("Chưa vào chiến đấu: nhấn V để rung chuông."))
	return false



func _spawn_ship_crew(e: Ship) -> void:
	var sts: Array = e.get_meta("stations", [])
	var pirate := e.faction == "pirate"
	var navy := e.faction == "navy"
	if not _crew_preps.has(e.get_instance_id()):
		_prep_ship_crew(e)      # cần người ngay (vừa áp mạn đã vào tầm): dựng hết tại chỗ
	var prep: CrewPrep = _crew_preps[e.get_instance_id()].prep
	_crew_preps.erase(e.get_instance_id())
	for i in mini(mini(e.crew_count, sts.size()), prep.rows.size()):
		var st: Dictionary = sts[i]
		var row: Dictionary = prep.rows[i]
		var captain := str(st.kind) == "helm"
		var top := str(st.kind) == "top"
		var f := Fighter.spawn(self, e.visual, st.pos, "enemy", row.outfit, e, Sniper.new() if top else null, prep.take(i))
		f.display_name = tr("Thuyền trưởng địch") if captain else (tr("Hải tặc") if pirate else (tr("Lính tuần tra") if navy else tr("Thuỷ thủ tàu buôn")))
		var weak := not pirate
		f.hp = (55.0 if weak else 85.0) * (1.7 if captain else 1.0)
		f.max_hp = f.hp
		f.damage = 9.0 if weak else 14.0
		f.has_pistol = row.pistol
		f.loot = row.loot
		f.job = "station"
		f.rotation.y = float(st.yaw)
		f.assign(st)
		if top:
			f.display_name = tr("Lính bắn tỉa địch")
			(f as Sniper).setup()
		f.set_meta("home", e)
		e.crew.append(f)
	e.crew_spawned = true


func _despawn_ship_crew(e: Ship) -> void:
	var alive_n := 0
	for c_v in e.crew:
		if not is_instance_valid(c_v):
			continue
		if (c_v as Fighter).alive:
			alive_n += 1
		combatants.erase(c_v)
		(c_v as Node).queue_free()
	e.crew = []
	e.crew_count = alive_n
	e.crew_spawned = false


## Có người chết / mới thuê: lấp trạm trống quan trọng nhất bằng người ở trạm kém quan trọng nhất (họ đi bộ sang).
func _reassign_crew(s: Ship) -> void:
	# Đang đổ bộ thì không ai bỏ trận đi thế trạm.
	if battle_on(s):
		return
	var sts: Array = s.get_meta("stations", [])
	var held := {}
	var people: Array = []
	for c_v in s.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).alive and (c_v as Fighter).ship == s and not (c_v as Fighter).station.is_empty():
			held[int((c_v as Fighter).station.idx)] = c_v
			people.append(c_v)
	for i in sts.size():
		var st: Dictionary = sts[i]
		if held.has(i) or str(st.kind) == "top":
			continue
		var donor: Fighter = null
		for f_v in people:
			var f: Fighter = f_v
			var fi := int(f.station.idx)
			if fi > i and str(f.station.kind) not in ["top", "sick"] and (donor == null or fi > int(donor.station.idx)):
				donor = f
		if donor == null:
			break
		held.erase(int(donor.station.idx))
		donor.assign(st)
		held[i] = donor


## Người mới thuê lên tàu ở chỗ lên xuống giữa mạn rồi tự đi về trạm trống.
## at: chỗ bước lên tàu (cục bộ), bỏ trống thì cửa mạn.
func on_crew_hired(at := Vector3.INF) -> void:
	var s := player_ship
	if not is_instance_valid(s):
		return
	var sts: Array = s.get_meta("stations", [])
	var known := {}
	var held := {}
	for c_v in s.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).alive:
			known[(c_v as Fighter).crew_id] = true
			if not (c_v as Fighter).station.is_empty():
				held[int((c_v as Fighter).station.idx)] = true
	for id: int in landing.ids_ashore():
		known[id] = true      # đang ở trên bờ, không dựng thêm một người nữa trên tàu
	for id2: int in (hunt.call("ids_away") as Array if hunt != null else []):
		known[id2] = true     # đang chèo xuồng săn / đang bơi về
	var gate := at if at != Vector3.INF else ShipLayout.gangway(s.prof, 1.0) - Vector3(0.6, 0, 0)
	for rec: Dictionary in Game.crew:
		if known.has(int(rec.get("id", -1))):
			continue
		# Ưu tiên trạm đi bộ tới được; hết rồi thì lên chòi (đứng sẵn trên đó, không leo cột từ mạn).
		var free := -1
		for top_ok: bool in [false, true]:
			for i in sts.size():
				if not held.has(i) and (top_ok or str((sts[i] as Dictionary).kind) != "top"):
					free = i
					break
			if free >= 0:
				break
		if free < 0:
			break
		held[free] = true
		var st: Dictionary = sts[free]
		_spawn_crew_member(s, rec, st, st.pos if str(st.kind) == "top" else gate)
	_reassign_crew(s)


var _auto_heading := 0.0
const MATE_RANGE := 240.0        # trong tầm này mà ngang mạn thì cho bắn
var _mate_foe: Ship = null       # địch người giữ lái đang bám đánh khi thuyền trưởng rời bánh lái
var _mate_scan := 0.0
var _mate_cd := [0.0, 0.0]       # nghỉ giữa hai loạt mỗi mạn
var _mate_hold_fire := false     # kiểm thử: không cho bắn


## Địch đáng đánh: hải tặc, tàu tuần tra khi đang bị truy nã, hoặc kẻ vừa bắn mình.
func _is_foe(e: Ship) -> bool:
	if e == null or not is_instance_valid(e) or e.sinking or e.boarded or Sabotage.quiet(e):
		return false
	if Bounty.foe(e):
		return true
	return e == player_ship.last_attacker and Time.get_ticks_msec() - _hit_ms < 30000


func _mate_pick_foe(delta: float) -> Ship:
	if not is_instance_valid(_mate_foe):
		_mate_foe = null      # tàu đã bị dọn khỏi biển: không đưa tham chiếu đã huỷ vào _is_foe
	_mate_scan -= delta
	if _mate_scan > 0.0 and _is_foe(_mate_foe):
		return _mate_foe
	_mate_scan = 1.0
	var at := player_ship.global_position
	var keep := _is_foe(_mate_foe) and at.distance_to(_mate_foe.global_position) < COMBAT_LEAVE_R
	var best: Ship = _mate_foe if keep else null
	# Chỉ đổi mục tiêu khi có kẻ gần hơn hẳn, khỏi xoay qua xoay lại.
	var bd := at.distance_to(best.global_position) - 60.0 if keep else COMBAT_ENTER_R
	for e_v in enemies:
		if not is_instance_valid(e_v) or not _is_foe(e_v):
			continue
		var d := at.distance_to((e_v as Ship).global_position)
		if d < bd:
			bd = d
			best = e_v
	return best


func _has_hands(s: Ship) -> bool:
	for c_v in s.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).alive:
			return true
	return false


## Pháo thủ tự bắn mạn nào đang chĩa trúng khi thuyền trưởng không cầm lái.
func _mate_fire(s: Ship, foe: Ship, delta: float) -> void:
	for side in 2:
		_mate_cd[side] = maxf(0.0, float(_mate_cd[side]) - delta)
	if _mate_hold_fire or not in_combat or s.bracing or not _has_hands(s):
		return
	for side in 2:
		if float(_mate_cd[side]) > 0.0 or not s.can_fire(side):
			continue
		var sd := s.right() * (-1.0 if side == 0 else 1.0)
		var aim: Variant = null
		if foe != null:
			var to := foe.global_position - s.global_position
			to.y = 0.0
			var d := to.length()
			if d < MATE_RANGE:
				var lead := foe.global_position + foe.velocity * (d / Game.BALL_SPEED)
				if GunLay.bears(s, sd, lead, 0.90):
					aim = GunLay.hull(foe, lead)
		if aim == null:
			aim = _fort_target(sd, 280.0)
		if aim == null:
			continue
		# Gom cho được nửa số khẩu rồi mới nổ một loạt.
		var ready := s.guns_ready(side)
		if ready.x * 2 < ready.y:
			continue
		s.fire(side, aim, 1.8)
		_mate_cd[side] = 2.5
		Sfx.shout("fire_right" if side == 1 else "fire_left", 3.0)


## Đánh nhau khi thuyền trưởng rời bánh lái: tới gần rồi xoay ngang mạn. Đất liền vẫn ưu tiên tránh trước.
func _mate_steer(s: Ship, foe: Ship) -> void:
	var p := s.global_position
	var fwd := s.forward()
	var to := foe.global_position + foe.velocity * (p.distance_to(foe.global_position) / Game.BALL_SPEED) - p
	to.y = 0.0
	var d := to.length()
	var dir := to / maxf(d, 0.01)
	var want := dir
	var sail := 2
	if d < 190.0:
		var a := dir.rotated(Vector3.UP, PI * 0.5)
		var b := -a
		want = a if fwd.dot(a) > fwd.dot(b) else b
		if d < 80.0:
			want = (want - dir * 0.6).normalized()
		elif d > 140.0:
			want = (want + dir * 0.3).normalized()
		sail = 1
	var look := maxf(1.0, s.heft)
	if terrain_height(p + fwd * 70.0 * look) > shoal(s) or terrain_height(p + fwd * 140.0 * look) > shoal(s):
		var l := terrain_height(p + fwd.rotated(Vector3.UP, 0.8) * 110.0)
		var r := terrain_height(p + fwd.rotated(Vector3.UP, -0.8) * 110.0)
		want = fwd.rotated(Vector3.UP, 0.8 if l < r else -0.8)
		sail = 1
	s.anchored = false
	s.sail_target = sail
	s.rudder = s.helm_for(fwd.signed_angle_to(want, Vector3.UP), 2.0)


## Đáy cao hơn mức này thì tàu s phải bẻ lái (tàu lớn mớn nước sâu hơn).
static func shoal(s: Ship) -> float:
	return minf(-4.5, -(float(s.spec["draft"]) + 0.8))


const SHUN_IN := 520.0           # né: địch vào gần chừng này là bẻ lái tránh...
const SHUN_OUT := 700.0          # ... ra xa hơn chừng này mới thôi
const SHUN_PLAN := 470.0         # vẽ hải trình vòng qua tàu địch cách ít nhất chừng này
var _shunning := false
var _resume := {}                # hải trình đang đi dở lúc rẽ vào đánh: đánh xong đi tiếp


## AT3.3, lệnh "né từ xa": tránh mọi tàu địch ở gần, vẫn cố đi về phía điểm đến. Trả false nếu không có gì phải né.
func _mate_shun(s: Ship) -> bool:
	var p := s.global_position
	var push := Vector3.ZERO
	var near := INF
	for e_v: Variant in enemies:
		if not is_instance_valid(e_v) or not _is_foe(e_v):
			continue
		var away := p - (e_v as Ship).global_position
		away.y = 0.0
		var d := maxf(away.length(), 1.0)
		if d < SHUN_OUT:
			near = minf(near, d)
			push += away / d * (1.0 - d / (SHUN_OUT + 60.0))
	if near > (SHUN_OUT if _shunning else SHUN_IN) or push.length() < 0.01:
		if _shunning:
			_shunning = false
			_auto_heading = s.rotation.y
			_course_t = 0.0           # vẽ lại đường từ chỗ mới
		return false
	if not _shunning:
		_shunning = true
		Game.say(tr("Thuyền phó bẻ lái né tàu địch."))
	var want := push.normalized()
	if course_goal != null:
		var to := (course_goal as Vector3) - p
		to.y = 0.0
		if near > 260.0 and to.length() > 1.0:
			want = (want + to.normalized() * 0.55).normalized()
	var fwd := s.forward()
	var look := maxf(1.0, s.heft)
	# Đất chắn hướng tránh: xoay dần sang hai bên tới khi thấy nước sâu.
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]:
		var w := want.rotated(Vector3.UP, turn)
		if terrain_height(p + w * 90.0 * look) < shoal(s) and terrain_height(p + w * 180.0 * look) < shoal(s):
			want = w
			break
	s.anchored = false
	s.sail_target = 2
	s.rudder = s.helm_for(fwd.signed_angle_to(want, Vector3.UP), 2.0)
	return true


var ship_guard: ShipGuard        # AE8: lo con tàu khi thuyền trưởng đi vắng


## Bạn rời bánh lái: người giữ lái đi theo điểm đã đặt trên hải đồ; không có thì giữ hướng cũ và tránh đất.
## Không ai ở bánh lái thì tàu trôi thẳng.
func _autopilot() -> void:
	var s := player_ship
	if ship_guard.update(get_process_delta_time()):
		return
	if mode != Mode.FOOT or not is_instance_valid(s) or s.sinking or s.boarded or _dead:
		_mate_foe = null
		return
	var foe: Ship = null
	if character.ship == s and _boarding.is_empty():
		var dt := get_process_delta_time()
		foe = _mate_pick_foe(dt)
		_mate_fire(s, foe, dt)
		_mate_stern(s)
		if Game.mate_order == "ne":
			foe = null
			_mate_foe = null
	if foe == null and _mate_foe != null:
		# Hết địch: giữ hướng đang chạy, không quay về hướng cũ.
		_auto_heading = s.rotation.y
		s.sail_target = mini(s.sail_target, 1)
		if character.ship == s:
			if _resume.is_empty():
				Game.say(tr("Hết địch trong tầm, người lái giữ hướng."))
			else:
				course_goal = _resume["goal"]
				course_name = str(_resume["name"])
				_goal_port = bool(_resume["port"])
				_course_t = 0.0
				Game.say(tr("Hết địch trong tầm, tàu đi tiếp tới %s.") % course_name)
		_resume = {}
		_mate_foe = null
	if course_goal != null and character.ship != s:
		clear_course()
		s.sail_target = 0
		Game.say(tr("Thuyền trưởng rời tàu: thuỷ thủ hạ buồm chờ."))
		return
	if s.anchored and course_goal == null:
		_mate_foe = null        # đã thả neo thì đứng yên, chỉ bắn
		return
	var helm_ok := mate_ready() and mate_node.at_station()
	for c_v in s.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).at_station() and str((c_v as Fighter).station.kind) == "helm":
			helm_ok = true
			break
	if not helm_ok:
		s.rudder = 0.0
		return
	if foe != null:
		if _mate_foe == null:
			_resume = {} if course_goal == null else {"goal": course_goal, "name": course_name, "port": _goal_port}
			clear_course()
			Game.say(tr("Thuyền phó cầm lái, đưa tàu vào đánh!") if mate_ready() else tr("Người lái đưa tàu vào đánh!"))
		_mate_foe = foe
		_mate_steer(s, foe)
		return
	if Game.mate_order == "ne" and character.ship == s and _mate_shun(s):
		return
	if course_goal != null:
		_follow_course(s, Game.mate_order == "ne")
		return
	var p := s.global_position
	var fwd := s.forward()
	if terrain_height(p + fwd * 70.0) > shoal(s) or terrain_height(p + fwd * 140.0) > shoal(s):
		var l := terrain_height(p + fwd.rotated(Vector3.UP, 0.8) * 110.0)
		var r := terrain_height(p + fwd.rotated(Vector3.UP, -0.8) * 110.0)
		_auto_heading = s.rotation.y + (0.6 if l < r else -0.6)
	s.rudder = s.helm_for(wrapf(_auto_heading - s.rotation.y, -PI, PI), 2.0)


# ---------- Hải trình: điểm đến đặt trên hải đồ ----------

const COURSE_ARRIVE := 35.0      # tới gần chừng này là xong
var course_goal: Variant = null  # Vector3 hoặc null
var course_name := ""
var course_path: Array = []      # các điểm rẽ còn lại
var _nav: Navigator
var _course_t := 0.0             # đến lúc vẽ lại đường
var _stuck_t := 0.0
var _stuck_n := 0
var _depart: Variant = null       # điểm đi thẳng cho thoát cầu tàu trước khi bẻ lái
var _depart_from := Vector3.ZERO  # chỗ tàu đậu lúc bắt đầu đi thẳng ra khỏi cầu tàu
var _warp := false                # tàu lớn: đang được kéo ngang ra khỏi cầu, chưa giong buồm
const WARP_LEN := 66.0            # tàu dài hơn chừng này thì kéo ngang ra
const WARP_SPEED := 2.2
var _goal_port := false


func clear_course() -> void:
	course_goal = null
	course_path = []
	course_name = ""
	_stuck_t = 0.0
	_stuck_n = 0
	_depart = null
	_warp = false


func _plan_course() -> Array:
	if _nav == null:
		_nav = Navigator.new()
		var lands: Array = []
		for isl0: Island in islands:
			lands.append({"pos": isl0.position, "r": isl0.bound * 1.15 + Navigator.CELL})
			if isl0 is BigIsle:
				lands[-1]["big"] = isl0
		_nav.setup(land_height, Game.WORLD_HALF, lands, Game.WORLD_CENTER, mainland)
	var avoid: Array = []
	for fo: Node3D in forts:
		if is_instance_valid(fo) and bool(fo.call("is_hostile")):
			avoid.append({"pos": fo.global_position, "r": Fort.GUN_RANGE + 40.0})
	if Game.mate_order == "ne":
		for e_v: Variant in enemies:
			if is_instance_valid(e_v) and _is_foe(e_v) and (e_v as Ship).global_position.distance_to(player_ship.global_position) > SHUN_PLAN + 30.0 \
					and (e_v as Ship).global_position.distance_to(course_goal) > SHUN_PLAN + 30.0:
				avoid.append({"pos": (e_v as Ship).global_position, "r": SHUN_PLAN})
	_course_t = 6.0
	var s := player_ship
	var from := s.global_position
	# Đang đậu sát đầu cầu tàu (cầu tàu không có trong lưới địa hình, quay ngay thì đuôi quệt vào):
	# đi thẳng, hơi chếch ra biển, thoát cầu rồi mới bẻ lái.
	_depart = null
	_warp = false
	for isl: Island in islands:
		if not isl.has_port:
			continue
		var rel := from - isl.mooring.origin
		rel.y = 0.0
		if rel.length() < 25.0:
			var out := Vector3(isl.port_dir.x, 0.0, isl.port_dir.y)
			_depart = from + s.forward() * (s.half_len + 45.0) + out * 18.0
			# Tàu lớn đi thẳng cả trăm mét mới thoát cầu thì đâm vào bãi cạn hai bên: xuồng kéo ngang ra đủ một nửa thân
			# tàu, xoay chỗ nào cũng không quệt cầu, rồi mới giong buồm.
			_warp = s.half_len * 2.0 > WARP_LEN
			if _warp:
				_depart = from + out * (s.half_len + 10.0)
			_depart_from = from
			break
	var start: Vector3 = from if _depart == null else _depart
	var rest: Array = _nav.path(start, course_goal, float(s.spec["draft"]), avoid)
	if rest.is_empty():
		return []
	# Cửa cảng nằm sát bờ, ô lưới có thể bị chặn: chặng cuối đi thẳng vào đúng chỗ.
	var goal: Vector3 = course_goal
	if _goal_port and (rest[rest.size() - 1] as Vector3).distance_to(goal) > 1.0:
		rest.append(goal)
	return ([] if _depart == null else [_depart]) + rest


## Chuột phải trên hải đồ. Bấm gần cảng thì đi tới cửa cảng đó; bấm lại vào dấu cũ thì huỷ.
func map_set_course(at: Vector3, snap_r: float) -> void:
	var s := player_ship
	var aboard := mode == Mode.SAIL or (is_instance_valid(s) and character.ship == s)
	if not is_instance_valid(s) or s.sinking or not aboard or hunting():
		Game.say(tr("Phải đang ở trên tàu mình mới đặt được điểm đến."))
		return
	if course_goal != null and Vector2(at.x - (course_goal as Vector3).x, at.z - (course_goal as Vector3).z).length() < snap_r:
		clear_course()
		_auto_heading = s.rotation.y
		Game.say(tr("Đã huỷ điểm đến."))
		return
	clear_course()
	var goal := Game.clamp_world(Vector3(at.x, 0.0, at.z), 100.0)
	var name_ := tr("điểm đã đánh dấu")
	_goal_port = false
	for isl: Island in islands:
		if isl.has_port and Vector2(at.x - isl.pier_end.x, at.z - isl.pier_end.z).length() < maxf(snap_r * 1.5, 90.0):
			goal = isl.mooring.origin + Vector3(isl.port_dir.x, 0.0, isl.port_dir.y) * 30.0
			goal.y = 0.0
			_goal_port = true
			if Game.discovered.has(str(isl.def["id"])):
				name_ = str(isl.def["port"])
			break
	course_goal = goal
	course_name = name_
	course_path = _plan_course()
	if course_path.is_empty():
		clear_course()
		Game.say(tr("Không có đường biển tới chỗ đó."))
		return
	# Bấm vào đất liền: điểm đến là chỗ nước sâu gần nhất.
	course_goal = course_path[course_path.size() - 1]
	if mode == Mode.SAIL:
		Game.say(tr("Đã đặt hướng tới %s. Đóng hải đồ, nhấn R rời bánh lái để thuỷ thủ đưa tàu đi.") % name_)
	else:
		Game.say(tr("Người lái nhận hướng tới %s.") % name_)


## through_foes: tàu đang về đón thuyền trưởng (AE8) thì có địch gần cũng đi tiếp.
func _follow_course(s: Ship, through_foes := false) -> void:
	var dt := get_process_delta_time()
	if not through_foes and _threats_near(300.0):
		clear_course()
		_auto_heading = s.rotation.y
		s.sail_target = mini(s.sail_target, 1)
		Game.say(tr("Có địch gần! Người lái bỏ hải trình, giữ hướng chờ lệnh."))
		return
	var p := s.global_position
	var goal: Vector3 = course_goal
	var left := Vector2(goal.x - p.x, goal.z - p.z).length()
	if left < COURSE_ARRIVE:
		Game.say(tr("Đã tới %s. Thuỷ thủ hạ buồm, thả neo.") % course_name)
		Sfx.shout("arrive")
		clear_course()
		_auto_heading = s.rotation.y
		s.sail_target = 0
		s.anchored = true
		s.rudder = 0.0
		return
	_course_t -= dt
	var departing: bool = _depart != null and not course_path.is_empty() and course_path[0] == _depart
	if course_path.is_empty() or (_course_t <= 0.0 and not departing):
		course_path = _plan_course()
		if course_path.is_empty():
			clear_course()
			s.sail_target = 0
			Game.say(tr("Người lái không tìm được đường, đã hạ buồm."))
			return
	var accept := maxf(60.0, s.half_len * 2.0)
	while course_path.size() > 1 and Vector2((course_path[0] as Vector3).x - p.x, (course_path[0] as Vector3).z - p.z).length() < ((4.0 if _warp else 25.0) if course_path[0] == _depart else accept):
		if course_path.pop_front() == _depart:
			_depart = null
			_warp = false
	var d: Vector3 = (course_path[0] as Vector3) - p
	if _warp:
		s.anchored = false
		s.rudder = 0.0
		s.sail_target = 0
		s.shove = Vector3(d.x, 0.0, d.z).normalized() * WARP_SPEED
		return
	var diff := wrapf(atan2(-d.x, -d.z) - s.rotation.y, -PI, PI)
	# Mạn tàu đang áp sát đầu cầu tàu: bẻ lái ngay thì đuôi quét vào cầu, kẹt (R2, 15/12: Bão Táp rời Bình Minh
	# đứng ì ~40 giây). Đi thẳng tới khi đuôi qua khỏi đầu cầu đã rồi mới nhắm điểm thoát.
	if _depart != null and course_path[0] == _depart and Vector2(p.x - _depart_from.x, p.z - _depart_from.z).length() < s.half_len + 6.0:
		diff = 0.0
	s.anchored = false
	s.rudder = s.helm_for(diff, 2.0)
	s.sail_target = 1 if absf(diff) > 0.9 or left < 220.0 or _depart != null else 2
	# Mắc cạn hoặc vướng tàu khác: vẽ lại đường; vướng mãi thì thôi.
	_stuck_t = _stuck_t + dt if s.sail_level > 0 and absf(s.speed) < 1.0 else 0.0
	if _stuck_t > 8.0:
		_stuck_t = 0.0
		_stuck_n += 1
		_course_t = 0.0
		if _testing:
			print("COURSE stuck at ", Vector2i(int(p.x), int(p.z)), " yaw=", int(rad_to_deg(s.rotation.y)), " next=", course_path[0], " h=", snappedf(terrain_height(p + s.forward() * (s.half_len + 8.0)), 0.1), " touching=", s.get_slide_collision_count(), " with=", s.get_slide_collision(0).get_collider() if s.get_slide_collision_count() > 0 else null)
		if _stuck_n >= 4:
			clear_course()
			s.sail_target = 0
			Game.say(tr("Tàu bị vướng, người lái hạ buồm. Bạn cầm lái gỡ ra nhé."))


# ---------- Nhuệ khí thuỷ thủ mình ----------

var _morale_warned := false


func add_morale(amount: float) -> void:
	if amount < 0.0:
		amount *= 1.0 - Mates.bonus("morale")
	Game.morale = clampf(Game.morale + amount, 0.0, 100.0)


func _on_player_damaged(ship: Ship, amount: float) -> void:
	if ship == player_ship:
		_hit_ms = Time.get_ticks_msec()
		# Đứng xa tàu (trên bờ) thì không rung màn hình.
		if player_captain_aboard() or character.global_position.distance_to(ship.global_position) < 80.0:
			FX.shake(clampf(0.15 + amount / 70.0, 0.15, 0.6), 0.35)
			Sfx.shout("hit", 14.0)
		add_morale(-25.0 * amount / ship.max_hp)


## Biển yên thì nhuệ khí hồi dần (tàu có bếp nhanh hơn); tốc độ làm việc theo nhuệ khí.
func _update_morale(dt: float) -> void:
	var s := player_ship
	if not is_instance_valid(s):
		return
	var galley := Crew.has_galley(s.prof)
	if not s.alarm and Game.morale < Crew.MORALE_CALM:
		Game.morale = minf(Crew.MORALE_CALM, Game.morale + dt * (0.1 if galley else 0.033))
	s.work_rate = Crew.work_rate(Game.morale)
	if Game.morale < 40.0 and not _morale_warned:
		_morale_warned = true
		Game.say(tr("Anh em đang nản: nạp pháo, kéo buồm chậm hẳn. %s") % (tr("Phát rượu ở bếp hoặc cập bến cho họ nghỉ.") if galley else tr("Cập bến cho họ nghỉ.")))
	elif Game.morale >= 55.0:
		_morale_warned = false


## Phát rượu ở bếp: tốn rum, nhuệ khí lên.
func feast() -> void:
	if not _boarding.is_empty() or player_ship.alarm:
		Game.say(tr("Đang báo động, rượu để sau."))
		return
	if Game.morale >= 99.0:
		Game.say(tr("Anh em đang hăng sẵn rồi."))
		return
	var need := Crew.feast_rum()
	var have := int(Game.res.get("rum", 0))
	if have < need:
		Game.say(tr("Không đủ rượu rum: cần %d, kho có %d. Mua ở chợ cảng.") % [need, have])
		return
	Game.res["rum"] = have - need
	add_morale(Crew.FEAST_GAIN)
	player_ship.work_rate = Crew.work_rate(Game.morale)
	Sfx.play("cheer", null, -4.0)
	Sfx.play("clink", null, -4.0)
	Game.say(tr("Rượu ra bàn! Nhuệ khí %d.") % int(round(Game.morale)))
	Game.save_game()


func on_winded() -> void:
	Sfx.play("hurt", character.global_position, -14.0)
	hint("stamina", tr("Hết hơi: đứng lại thở một lúc mới chạy và lăn né được."))


## Phím X khi đi bộ: ở bếp tàu thì nấu thịt cho anh em, chỗ khác thì ăn một miếng hồi máu.
func use_meat() -> void:
	var ch := character
	if not ch.alive or ch.level == "swim" or ch.level == "dive":
		return
	if ch.ship == player_ship and ch.level == "hold" and str(ShipLayout.room_at(player_ship.prof, ch.local).get("kind", "")) == "bep":
		wildlife.cook_meat()
	else:
		wildlife.eat_meat()


## Nút "Thuê thuỷ thủ" ở bảng hợp đồng của chủ quán rượu.
func open_crew_hire() -> void:
	var isl := _land_island
	var idx := maxi(islands.find(isl), 0)
	hud.open_crew_hire(idx, str(isl.def.get("port", tr("Cảng"))) if isl != null else tr("Cảng"))


## Tạo tàu địch. faction "" = ngẫu nhiên hải tặc / tàu buôn; "navy" = tàu tuần tra săn người bị truy nã.
## Cỡ tàu theo vùng biển chỗ nó sinh ra (Nations.tier_at), không theo tàu người chơi. min_tier: cỡ tối thiểu (tàu săn).
## Tàu có ngay trong khung này (nhiệm vụ, trùm, hạm đội, kịch bản thử, lúc mở thế giới); null = không có chỗ trên biển.
## Tàu tự sinh lúc đang chơi thì đi qua _spawn_soon() để khỏi khựng hình.
func _spawn_enemy(near_player: bool, faction := "", at: Variant = null, nat_override := "", min_tier := -1) -> Ship:
	var plan := _plan_enemy(near_player, faction, at, nat_override, min_tier)
	if plan.is_empty():
		return null
	_enemy_hull(plan)
	_enemy_stations(plan)
	return _enemy_ready(plan)


## Chọn chỗ, phe, loại tàu: {pos, fac, nat, tier, spec, fast} hoặc {} nếu không có chỗ.
func _plan_enemy(near_player: bool, faction: String, at: Variant, nat_override: String, min_tier: int) -> Dictionary:
	var origin := focus_position()
	var pos := Vector3.ZERO
	var found := false
	for attempt in 40:
		var a := randf() * TAU
		var p: Vector3
		if at != null:
			p = (at as Vector3) + Vector3(cos(a), 0, sin(a)) * randf_range(50.0, 90.0)
			p.y = 0.0
		elif near_player:
			p = origin + Vector3(cos(a), 0, sin(a)) * randf_range(750.0, 1500.0)
		else:
			p = Game.random_point(400.0)
			# O1: hải đồ rộng gấp 2,4 lần; tàu vẫn sinh quanh người chơi là chính cho biển khỏi vắng.
			if p.distance_to(origin) < 600.0 or (p.distance_to(origin) > 5200.0 and attempt < 30):
				continue
		if Game.edge_dist(p) > Game.WORLD_RADIUS - 300.0 or not is_open_sea(p, 220.0):
			continue
		pos = p
		found = true
		break
	if not found:
		return {}
	# Loại tàu và phe theo vùng biển (scripts/nations.gd).
	var who := Nations.pick(pos, islands, faction)
	var fac: String = who[0]
	var nat: String = nat_override if nat_override != "" else str(who[1])
	var pirate := fac == "pirate"
	var navy := fac == "navy"
	var t := spawn_tier if spawn_tier >= 0 else Nations.ship_for(fac, nat, maxi(Nations.tier_at(pos, islands[0].position, fac), min_tier))
	var base: Dictionary = Game.SHIPS[t]
	var s: Dictionary = base.duplicate()
	s["hp"] = float(base["hp"]) * (1.0 if navy else (0.8 if pirate else 0.65))
	s["reload"] = float(base["reload"]) * (1.25 if navy else (1.35 if pirate else 1.8))
	s["speed"] = float(base["speed"]) * (1.0 if navy else (0.9 if pirate else 0.8))
	# Một phần tàu tuần tra là loại nhanh (vỏ mỏng hơn).
	var fast_patrol := navy and randf() < 0.35
	if fast_patrol:
		s["speed"] = float(s["speed"]) * 1.2
		s["hp"] = float(s["hp"]) * 0.75
	return {"pos": pos, "fac": fac, "nat": nat, "tier": t, "spec": s, "fast": fast_patrol}


## Thân tàu và người lái của máy (khuôn tàu dựng ở đây nếu chưa có sẵn).
func _enemy_hull(plan: Dictionary) -> void:
	var fac: String = plan["fac"]
	var nat: String = plan["nat"]
	var t: int = plan["tier"]
	var e := Ship.new()
	plan["ship"] = e
	add_child(e)
	e.setup(plan["spec"], fac, nat)
	e.global_position = plan["pos"]
	e.rotation.y = randf() * TAU
	e.display_name = "%s  ·  %s" % [Nations.label(fac, nat, bool(plan["fast"])), tr(str((plan["spec"] as Dictionary)["name"]))]
	e.loot_gold = Economy.ship_loot(t, fac)
	e.damaged.connect(_on_enemy_damaged)
	e.sail_level = 1
	e.speed = e.max_speed() * 0.5
	e.set_meta("tier", t)
	var ai := Node.new()
	ai.set_script(BossAI if plan.has("boss") else EnemyAI)
	ai.set("world", self)
	if plan.has("boss"):
		ai.set("style", str(Legends.LIST[plan["boss"]].style))
	e.add_child(ai)
	e.sunk.connect(_on_enemy_sunk)
	e.set_meta("ai", ai)


func _enemy_stations(plan: Dictionary) -> void:
	var e: Ship = plan["ship"]
	var sts := Crew.stations(e)
	for i in sts.size():
		(sts[i] as Dictionary)["idx"] = i
	e.set_meta("stations", sts)


## Chỗ sinh hoạt, quân số; từ đây tàu mới vào danh sách tàu địch.
func _enemy_ready(plan: Dictionary) -> Ship:
	var e: Ship = plan["ship"]
	var fac: String = plan["fac"]
	var nat: String = plan["nat"]
	var sts: Array = e.get_meta("stations")
	enemies.append(e)
	e.set_meta("spots", Crew.activity_spots(e))
	e.set_meta("spot_claims", {})
	e.crew_max = sts.size()
	e.crew_count = int(round(sts.size() * randf_range(0.75, 1.0)))
	# Tàu buôn lớn thường đi thành đoàn có tàu tuần tra hộ tống.
	# Galleon chở kho báu thì luôn có hai chiếc đi kèm (Game.SHIPS "escorts").
	var guard := 0
	if fac == "merchant" and not plan.has("convoy"):
		guard = int((plan["spec"] as Dictionary).get("escorts", 0))
		if guard == 0 and Game.grade_of(int(plan["tier"])) >= 3 and randf() < 0.4:
			guard = 1
	for k in guard:
		if enemies.size() >= MAX_ENEMIES + 2:
			break
		var esc_nat := nat if nat != "" and Nations.LIST[nat]["kind"] == "nation" else ""
		if plan.has("soon"):
			_spawn_soon(false, "navy", e.global_position, esc_nat, -1, {"escort_of": e})
		else:
			var esc := _spawn_enemy(false, "navy", e.global_position, esc_nat)
			if esc != null:
				_mark_escort(esc, e)
	return e


func _mark_escort(esc: Ship, of: Ship) -> void:
	esc.set_meta("escort_of", of)
	var ai: Node = esc.get_meta("ai", null)
	if ai != null and ai.get("lead") == null:
		var x := Convoy.SIDE + of.half_beam + esc.half_beam
		var taken := enemies.any(func(o: Variant) -> bool: return is_instance_valid(o) and o != esc and (o as Ship).has_meta("escort_of") and (o as Ship).get_meta("escort_of") == of)
		ai.set("slot", Vector3(-x if taken else x, 0, 0))
		ai.set("lead", of)
	esc.display_name = tr("Hộ tống %s  ·  %s") % [tr(Nations.name_of(esc.nation)), tr(str(Game.SHIPS[int(esc.get_meta("tier", 0))]["name"]))]


# AG5: tàu tự sinh giữa biển lúc đang chơi (thả theo giờ, tàu săn truy nã, tàu hộ tống). Dựng khuôn một loại tàu mới mất
# 20-160 ms, nên chọn chỗ và loại trước rồi dựng dần: khuôn (ShipBuilder.prepare, vài ms mỗi khung), thân tàu, trạm thuỷ
# thủ, cuối cùng mới vào danh sách tàu địch. Cả quá trình chừng nửa giây, cách người chơi từ 750 m.
var _spawn_queue: Array = []


## Như _spawn_enemy nhưng tàu hiện ra sau vài chục khung. false = không có chỗ trên biển.
## more: "hunter" = báo cho người chơi khi tàu tới, "escort_of" = tàu buôn mà nó đi kèm.
func _spawn_soon(near_player: bool, faction := "", at: Variant = null, nat_override := "", min_tier := -1, more := {}) -> bool:
	var plan := _plan_enemy(near_player, faction, at, nat_override, min_tier)
	if plan.is_empty():
		return false
	plan["soon"] = true
	plan.merge(more)
	_spawn_queue.append(plan)
	return true


## Mỗi khung làm một phần việc của con tàu đầu hàng.
func _pump_spawns() -> void:
	if _spawn_queue.is_empty():
		return
	var plan: Dictionary = _spawn_queue[0]
	var hull: Variant = plan.get("ship")
	# Người chơi đã đi quá xa (hồi sinh, đi nhanh), tàu buôn cần hộ tống đã mất, hoặc việc tự thả tàu bị tắt: thôi.
	if (plan["pos"] as Vector3).distance_to(focus_position()) > 2700.0 or (plan.has("escort_of") and not is_instance_valid(plan["escort_of"])) \
			or (_spawn_t > SPAWN_EVERY and not ["hunter", "convoy", "general", "boss"].any(func(k: String) -> bool: return plan.has(k))) or (plan.has("ship") and not is_instance_valid(hull)):
		_drop_spawn(plan)
		_spawn_queue.pop_front()
		return
	if not plan.has("ship"):
		var nat: String = plan["nat"]
		if ShipBuilder.prepare(plan["spec"], str(plan["fac"]) + ("@" + nat if nat != "" else "")):
			if not plan.has("mold"):
				plan["mold"] = true      # khuôn vừa đóng xong ở khung này: chép ra ở khung sau
				return
			_enemy_hull(plan)
			# Chưa có trạm, chưa vào danh sách tàu địch: đứng yên, chưa va chạm.
			(plan["ship"] as Ship).process_mode = Node.PROCESS_MODE_DISABLED
	elif not Crew.warm_shut(hull):
		return
	elif not (hull as Ship).has_meta("stations"):
		_enemy_stations(plan)
	else:
		_spawn_queue.pop_front()
		(hull as Ship).process_mode = Node.PROCESS_MODE_INHERIT
		if plan.has("boss"):
			_boss_ready(plan)
			return
		var e := _enemy_ready(plan)
		if plan.has("general"):
			_make_general(e, plan["general"])
		if plan.has("escort_of"):
			_mark_escort(e, plan["escort_of"])
		if plan.has("convoy"):
			convoy.joined(e, plan)
		if plan.has("hunter"):
			bounty.joined(e, plan)


func _drop_spawn(plan: Dictionary) -> void:
	ShipBuilder.drop_job()
	if is_instance_valid(plan.get("ship")):
		(plan["ship"] as Node).queue_free()


# ---------- Mức chi tiết người ----------

var _lod_t := 0.0
var _lod_all: Array = []        # mọi người trong lượt đang xét, _lod_i = xét tới đâu
var _lod_i := 0
var _lod_near: Array = []


## Animation người là phần tốn CPU nhất (hàng trăm người trên 5 cảng, các tàu, trại).
## Cách camera > 80 m: dừng animation; > 220 m: ẩn hẳn. Dùng process_mode của AnimationPlayer
## nên không đụng tới cờ `active` mà fighter / npc / crowd tự bật tắt.
## AR5: hơn 700 người xét một lượt mất 2,2 ms, dồn vào một khung mỗi phần tư giây. Giờ chia đều một lượt ra cả phần tư giây đó
## (delta từ 0,25 trở lên thì xét hết ngay).
func _update_human_lod(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if delta >= 0.25 or _lod_i >= _lod_all.size():
		_lod_all = get_tree().get_nodes_in_group("humans")
		_lod_i = 0
		_lod_t = 0.0
		_lod_near = []
	_lod_t += delta
	var to := mini(_lod_all.size(), ceili(_lod_all.size() * _lod_t / 0.25))
	var cp := cam.global_position
	var near_list := _lod_near
	var inside := {}      # tàu -> máy quay đang ở dưới hầm tàu đó
	for k in range(_lod_i, to):
		var h_v: Variant = _lod_all[k]
		if not is_instance_valid(h_v) or not (h_v as Node).is_inside_tree():
			continue
		var h := h_v as Human
		if h == null or h.anim == null:
			continue
		var d := h.global_position.distance_to(cp)
		if d < 225.0 or h == character.human:
			near_list.append(h)
		# Người đứng yên dưới hầm mà máy quay ở trên boong: sàn che kín, khỏi vẽ, khỏi chạy hoạt cảnh.
		var under := false
		var man := h.get_parent() as Fighter
		if hide_below and man != null and man.ship != null and d > 7.0 and d < 220.0 and man.route.is_empty() and ShipLayout.deck_of(man.ship.prof, man.position) > 0:
			if not inside.has(man.ship):
				inside[man.ship] = _below_deck(man.ship, cp)
			under = not inside[man.ship]
		var near := d < 80.0 and not under
		var want := Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
		if h.anim.process_mode != want:
			h.anim.process_mode = want
		var show := d < 220.0 and not under or h == character.human
		if h.visible != show and h != character.human:      # người chơi ẩn / hiện do máy quay lo, bật lại ở đây là nháy
			h.visible = show
		# Bóng người chỉ đáng vẽ khi đứng gần.
		var shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d < 40.0 or h == character.human else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.set_shadow(shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		# Hoạt cảnh cập nhật thưa dần theo khoảng cách (người chơi luôn đủ nhịp).
		if h != character.human:
			h.tick_every = 1 if d < 14.0 else (2 if d < 35.0 else 4)
			if not h.manual:
				h.set_manual(true)
	_lod_i = to
	if to >= _lod_all.size():
		_near_humans = near_list
		_humans_n = _lod_all.size()


var hide_below := true       # kiểm thử va chạm tắt đi: nó chỉ xét người đang hiện

## Điểm at (ngang tầm mắt) nằm trong các tầng dưới boong của tàu s.
func _below_deck(s: Ship, at: Vector3) -> bool:
	var q := s.visual.to_local(at)
	return absf(q.z) < s.half_len and absf(q.x) < s.half_beam and ShipLayout.deck_of(s.prof, q - Vector3(0, 1.2, 0)) > 0


var _tick_frame := 0
var _near_humans: Array = []      # người trong tầm nhìn (220 m), dựng lại mỗi nhịp _update_human_lod
var _humans_n := -1


## Đẩy hoạt cảnh cho những người đang tự điều nhịp (Human.manual): người xa cập nhật cách 2–4 khung.
func _tick_humans(delta: float) -> void:
	_tick_frame += 1
	# Cả bản đồ có hơn 700 người, quanh đây chừng 90: chỉ đi qua người trong tầm. Vừa thêm / bớt người thì xét lại cả nhóm.
	var n := get_tree().get_node_count_in_group("humans")
	if n != _humans_n:
		_humans_n = n
		_near_humans = get_tree().get_nodes_in_group("humans")
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else Vector3.INF
	var fwd := -cam.global_basis.z if cam != null else Vector3.ZERO
	for h_v: Variant in _near_humans:
		if not is_instance_valid(h_v):
			continue
		var h := h_v as Human
		if h == null or not h.is_inside_tree():
			continue
		if (h.anim.active or h._leaning) and h.is_visible_in_tree():   # tắt hoạt cảnh mà còn nghiêng thì vẫn phải trả thẳng
			h.keep_balance()
		if not h.manual:
			continue
		h.acc += delta
		var every := h.tick_every
		if every < 4 and cam != null:
			# AR5: người ở ngoài khung hình (lệch hướng nhìn quá 75 độ) chỉ cần đủ cho cái bóng và cho lúc quay lại: thưa đi một nấc.
			var to := h.global_position - eye
			if to.dot(fwd) < 0.26 * to.length() and to.length_squared() > 16.0 and h != character.human:
				every *= 2
		if (_tick_frame + h.phase) % every == 0:
			if h.anim.process_mode != Node.PROCESS_MODE_DISABLED:
				if h.anim.active:
					h.anim.advance(h.acc)
				h.skeleton.advance(h.acc)
			h.acc = 0.0


# ---------- Truy nã ----------

var bounty := Bounty.new(self)      # AQ2: truy nã theo nước, tiền thưởng, ai săn mình (scripts/bounty.gd)
var _last_hour := 9.0


## nat: nước ghi tội ("" = nước làm chủ chỗ này, hoang vu thì cảng gần nhất).
func _add_notoriety(amount: float, why: String, nat := "") -> void:
	bounty.add(amount, why, nat)


func _on_enemy_damaged(ship: Ship, _amount: float) -> void:
	if ship.last_attacker != player_ship:
		return
	if ship.has_meta("spared"):
		ship.remove_meta("spared")      # đã tha mà lại bắn: nó thôi tin, đánh lại như thường
	if ship.faction == "merchant":
		# AT2.2: bắn một tàu thì cả trận chỉ tính tới 0,3, không phải mỗi viên đạn một tội.
		var shot := float(ship.get_meta("shot_heat", 0.0))
		if shot < 0.3:
			ship.set_meta("shot_heat", shot + 0.03)
			_add_notoriety(0.03, tr("bắn tàu buôn"), ship.nation)
		if convoy.ships.has(ship):
			for mate: Variant in convoy.ships:      # cả đoàn cùng hoảng, không chỉ chiếc trúng đạn
				if is_instance_valid(mate) and (mate as Ship).faction == "merchant":
					((mate as Ship).get_meta("ai") as Node).set("aggro", 70.0)
	# Đụng vào đoàn tàu thì tàu hộ tống / tuần tra gần đó trở mặt.
	for e_v in enemies:
		if not is_instance_valid(e_v):
			continue
		var o: Ship = e_v
		if o.faction == "navy" and o.global_position.distance_to(ship.global_position) < 500.0:
			var ai: Node = o.get_meta("ai", null)
			if ai != null:
				ai.set("aggro", 90.0)


## Mỗi khung hình: truy nã giảm dần khi yên ổn; còn sao thì có kẻ đi săn (scripts/bounty.gd).
func _update_wanted(delta: float) -> void:
	bounty.tick(delta)
	hud.call("set_wanted", Game.notoriety) if hud.has_method("set_wanted") else null


## Hối lộ lính gác cảng để xoá truy nã. Trả true nếu đã xử lý cuộc nói chuyện.
func _guard_talk(n: Node) -> bool:
	if Game.notoriety < 0.25:
		return false
	var stars := int(ceil(Game.notoriety))
	var price := stars * Economy.BRIBE_PER_STAR
	var lines: Array = [tr("Mặt ngươi đang dán khắp các bến cảng đấy, thuyền trưởng."), tr("%d vàng thì ta xé lệnh truy nã, coi như chưa từng gặp.") % price]
	var cb := func() -> void:
		if Game.gold >= price:
			Game.add_gold(-price)
			Game.ease_wanted(4.0)
			Sfx.play("coin")
			Game.say(tr("Đã hối lộ %s vàng. Lệnh truy nã được xoá.") % HUD.fmt(price))
			Game.save_game()
		else:
			Game.say(tr("Không đủ %s vàng để hối lộ.") % HUD.fmt(price))
	# Chìa túi tiền ra, người lính cầm thì lệnh mới xoá.
	hud.show_dialogue(str(n.get("display_name")), lines, func() -> void:
		if Game.gold < price or not is_instance_valid(n):
			cb.call()
		else:
			character.deed.start("tien", {"at": (n as Node3D).global_position + Vector3(0, 1.1, 0)}, cb))
	return true


# ---------- Đi nhanh giữa các cảng đã ghé ----------

## Có tàu địch thù địch trong bán kính r quanh tàu mình không.
func _hostiles_near(r: float) -> bool:
	for e_v in enemies:
		if not is_instance_valid(e_v):
			continue
		var e: Ship = e_v
		# AF6: tàu tuần tra không truy mình (cảng nào cũng có) và tàu neo chưa biết có mình thì không cản.
		var ai: Node = e.get_meta("ai", null)
		var hostile := Bounty.foe(e) or (e.faction == "navy" and ai != null and float(ai.get("aggro")) > 0.0)
		if hostile and not e.sinking and not e.boarded and not e.has_meta("doomed") and not Sabotage.quiet(e) and e.global_position.distance_to(player_ship.global_position) < r:
			return true
	return false


## Bấm vào một cảng trên hải đồ: tàu đi tới cảng đó (màn hình tối dần, thời gian trôi theo quãng đường).
func fast_travel_to(isl: Island) -> void:
	if isl == null or not isl.has_port or not Game.discovered.has(str(isl.def["id"])):
		Game.say(tr("Chưa ghé cảng này nên chưa đi nhanh tới được."))
		return
	if mode != Mode.SAIL or hunting() or not is_instance_valid(player_ship) or player_ship.sinking or not _boarding.is_empty():
		Game.say(tr("Phải đang cầm lái mới đi nhanh được."))
		return
	if _hostiles_near(600.0):
		Game.say(tr("Có tàu địch gần đây, không thể rời đi."))
		return
	hud.close_modal()
	hud.fade(1.0, 0.6)
	await get_tree().create_timer(0.7).timeout
	var dist := player_ship.global_position.distance_to(isl.mooring.origin)
	player_ship.global_transform = mooring_for(isl, player_ship)
	clear_course()
	player_ship.sail_level = 0
	player_ship.speed = 0.0
	player_ship.anchored = true
	Game.morale = maxf(Game.morale, 60.0)
	_snap_cam_heading()
	_land_island = isl
	Game.last_port = islands.find(isl)
	if daynight != null and daynight.has_method("set_hour"):
		var hours := dist / (player_ship.max_speed() * 3600.0) * 12.0   # hải trình rút gọn
		daynight.call("set_hour", fposmod(float(daynight.get("hour")) + maxf(0.5, hours), 24.0))
	for e_v in enemies.duplicate():
		if is_instance_valid(e_v) and (e_v as Ship).global_position.distance_to(player_ship.global_position) < 500.0 and not (e_v as Ship).boarded:
			(e_v as Ship).queue_free()
	await get_tree().create_timer(0.3).timeout
	hud.fade(0.0, 0.8)
	Game.say(tr("Đã tới %s.") % str(isl.def["port"]))
	Game.save_game()


# ---------- Cờ quốc gia ở cảng, xác hàng trôi ----------

func _build_port_flags() -> void:
	for isl: Island in islands:
		var nid: String = Nations.PORT_NATION.get(str(isl.def["id"]), "")
		if nid == "" or not isl.has_port:
			continue
		var out := Vector3(isl.pier_end.x - isl.position.x, 0, isl.pier_end.z - isl.position.z).normalized()
		var at := isl.pier_end + out.rotated(Vector3.UP, PI * 0.5) * 2.7 - out * 3.0
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.09
		pm.bottom_radius = 0.14
		pm.height = 11.0
		pole.mesh = pm
		pole.material_override = Human.flat(Color(0.35, 0.25, 0.16), 0.8)
		add_child(pole)
		pole.global_position = at + Vector3(0, 5.5, 0)
		var flag := ShipBuilder._flag_mesh(3.6, 2.4, ShipBuilder._flag_mat("navy@" + nid))
		add_child(flag)
		flag.global_position = at + Vector3(0, 10.8, 0)
		flag.rotation.y = atan2(out.x, out.z) + PI * 0.5


var flotsam: Array = []          # [{node, gold, tier, t}]


## Tàu máy đánh chìm nhau: để lại thùng hàng trôi, chạy tàu qua là vớt.
func _spawn_flotsam(at: Vector3, gold: int, tier: int) -> void:
	for i in 3:
		var n := SalvageKit.flotsam(["barrel", "bale", ["planks", "sail", "barrel"][randi() % 3]][i], randi())
		add_child(n)
		n.global_position = at + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
		flotsam.append({"node": n, "gold": int(gold / 3.0), "tier": tier, "t": 0.0, "cargo": i == 0})


func _update_flotsam(delta: float) -> void:
	if flotsam.is_empty():
		return
	var keep: Array = []
	for f: Dictionary in flotsam:
		var n: Node3D = f.node
		if not is_instance_valid(n):
			continue
		f["t"] = float(f.t) + delta
		var p := n.global_position
		SalvageKit.float_step(n, delta)
		if float(f.t) > 240.0:
			n.queue_free()
			continue
		if mode == Mode.SAIL and is_instance_valid(player_ship) and player_ship.global_position.distance_to(p) < player_ship.half_beam + 10.0:
			var line := tr("Vớt được thùng trôi: +%d vàng") % int(f.gold)
			Game.add_gold(int(f.gold))
			if bool(f.cargo):
				var got := Economy.loot_cargo("merchant", int(f.tier), Economy.FLOTSAM_CARGO)
				if got != "":
					line += ", " + got
			Game.say(line + ".")
			Sfx.play("coin")
			n.queue_free()
			continue
		keep.append(f)
	flotsam = keep


func _on_enemy_sunk(ship: Ship, killer: Node) -> void:
	quest_event("on_enemy_sunk", [ship, killer])
	if killer is Ship and killer != player_ship:
		_spawn_flotsam(ship.global_position, int(ship.loot_gold * Economy.FLOTSAM_SHARE), int(ship.get_meta("tier", 0)))
	enemies.erase(ship)
	for c0_v in ship.crew:
		if not is_instance_valid(c0_v):
			continue
		var c0: Fighter = c0_v
		combatants.erase(c0)
	if not _boarding.is_empty() and _boarding.get("enemy") == ship:
		ship.set_meta("spare_player", true)   # đang móc sát mạn: nổ không được kéo chìm tàu mình
		_end_boarding(false)
	if ship.has_meta("doomed"):
		return   # đã chiếm rồi: thưởng tính lúc chiếm, không tính chìm lần nữa
	if killer != player_ship:
		return
	if ship.faction == "merchant":
		_add_notoriety(1.0, tr("đánh chìm tàu buôn"), ship.nation)
	elif ship.faction == "navy" and not ship.has_meta("sab_covert"):      # phá tàu neo mà không ai thấy mặt: không ai biết là mình
		_add_notoriety(0.6, tr("đánh chìm tàu hoàng gia"), ship.nation)
	Game.sunk_count += 1
	_award_shards(ship, false)
	maybe_map_piece(0.18)
	_award_legend(ship)
	Sfx.shout("sunk")
	add_morale(8.0)
	Game.say(tr("Đã đánh chìm %s. Vớt hàng trôi trên mặt nước.") % ship.display_name)
	var share := int(ship.loot_gold / 3.0 * (1.0 + Mates.bonus("loot")))
	for i in 3:
		var n := SalvageKit.flotsam([["chest", "bale"][randi() % 2], "barrel", ["bale", "planks", "sail"][randi() % 3]][i], randi())
		add_child(n)
		var a := randf() * TAU
		n.global_position = ship.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(4.0, 12.0)
		loot.append({"node": n, "gold": share, "ttl": 180.0, "faction": ship.faction, "tier": int(ship.get_meta("tier", 0))})


func _on_player_sunk(_ship: Ship, _killer: Node) -> void:
	if hunting():
		hunt.call("abort")
		ship_cam.current = true
	if not _boarding.is_empty():
		_end_boarding(false)
	var away := mode == Mode.FOOT and character.ship != _ship
	ship_guard.reset()
	if mode == Mode.FOOT and character.ship != null:
		character.set_active(false)
		mode = Mode.SAIL
		ship_cam.current = true
	_dead = true
	_dead_t = 0.0
	_dead_kind = "ship"
	Game.say(tr("Tàu của bạn bị đánh chìm khi bạn vắng mặt.") if away else tr("Tàu của bạn đã chìm."))
	hud.fade(1.0, 4.0)


func _respawn() -> void:
	var lost := int(Game.gold * (0.2 if _dead_kind == "ship" else 0.1))
	Game.add_gold(-lost)
	_clear_island_fighters()
	if not _boarding.is_empty():
		_end_boarding(false)
	character.set_active(false)
	character.revive()
	if _dead_kind == "ship" or not is_instance_valid(player_ship) or player_ship.sinking:
		Game.hp_frac = 1.0
		Game.sail_tear = 0.0
		Game.guns_broken = []
		Game.gun_fix = {}
		Game.morale = 50.0
		var port: Island = _port_island(Game.last_port)
		_spawn_player_ship(port.mooring)
		player_ship.global_transform = mooring_for(port, player_ship)
		_land_island = port
		_shoo_enemies()
		Game.say(tr("Bạn dạt về %s. Mất %s vàng để trục vớt và sửa tàu.") % [str(port.def["port"]), HUD.fmt(lost)])
		if bounty.drowned():
			Game.say(tr("Ai cũng tin bạn đã chết theo tàu. Lệnh truy nã được gỡ hết."))
		_port_relief()
	else:
		Game.say(tr("Thuỷ thủ kéo bạn về tàu. Mất %s vàng.") % HUD.fmt(lost))
	_dead = false
	_enter_sail()
	_music("music_sea")
	Game.save_game()
	hud.fade(0.0, 1.5)


## Chìm ngay ngoài cảng thì tàu mới hiện ra trước họng súng kẻ vừa bắn chìm mình, chìm liền mấy lần. Lúc màn hình
## còn tối, dời tàu máy quanh đó ra ngoài tầm nhìn (không xoá: có thể là tàu của nhiệm vụ).
func _shoo_enemies() -> void:
	var c := player_ship.global_position
	for e_v: Variant in enemies:
		if not is_instance_valid(e_v) or (e_v as Ship).sinking or (e_v as Ship).boarded:
			continue
		var e: Ship = e_v
		var out := (e.global_position - c) * Vector3(1, 0, 1)
		if out.length() > 760.0:
			continue
		var a0 := atan2(out.z, out.x)
		for i in 48:
			# Thử đúng hướng nó đang đứng trước, rồi toả dần sang hai bên.
			var a := a0 + (i / 2) * 0.27 * (1.0 if i % 2 == 0 else -1.0)
			var q := c + Vector3(cos(a), 0, sin(a)) * randf_range(800.0, 1100.0)
			if Game.edge_dist(q) > Game.WORLD_RADIUS - 300.0 or not is_open_sea(q, 160.0):
				continue
			e.global_position = Vector3(q.x, e.global_position.y, q.z)
			break
		var ai: Node = e.get_meta("ai") if e.has_meta("ai") else null
		if ai != null:
			ai.set("aggro", 0.0)
			ai.set("target", null)
			ai.call("_pick_waypoint")


# ---------- Chuyển chế độ ----------

func _enter_sail() -> void:
	if hunting():
		hunt.call("abort")
	mode = Mode.SAIL
	character.set_active(false)
	ship_cam.current = true
	cam_wide = 0
	_wide_k = 0.0
	_snap_cam_heading()
	cam_pitch = 0.32


const ROOM_NAMES := {
	"ngu": "Phòng ngủ thuỷ thủ", "kho": "Kho hàng", "cabin": "Cabin thuyền trưởng", "bep": "Bếp",
	"thuoc_sung": "Kho thuốc súng", "giam": "Buồng giam", "phao": "Tầng pháo",
	"yte": "Trạm xá", "pho": "Phòng thuyền phó",
}
var _room_now := ""


## Xuống tới khoang nào thì gọi tên khoang ấy một lần.
func _update_room() -> void:
	var name_now := ""
	if mode == Mode.FOOT and character.ship != null and character.level == "hold":
		var r := ShipLayout.room_at(character.ship.prof, character.local)
		if not r.is_empty():
			var rname: String = tr(ROOM_NAMES[str(r.kind)])
			# Tàu có khoang thuyền trưởng dưới lầu lái thì phòng ở đuôi tầng 1 là phòng sĩ quan.
			if str(r.kind) == "cabin" and not ShipLayout.cabin(character.ship.prof).is_empty():
				rname = tr("Phòng sĩ quan")
			var side := ShipLayout.bay_side(character.ship.prof, character.local)
			if side != 0:
				rname = tr(ROOM_NAMES["yte" if side > 0 else "pho"])
			name_now = tr("%s · tầng %d") % [rname, int(r.level)]
	elif mode == Mode.FOOT and character.ship != null and character.level == "deck" and ShipLayout.in_cabin(character.ship.prof, character.local):
		name_now = tr("Cabin thuyền trưởng · dưới lầu lái")
	if name_now != "" and name_now != _room_now:
		Game.say(name_now)
	_room_now = name_now


func _near_cell(s: Ship, at: Vector3) -> bool:
	for c: Dictionary in s.built.get("cells", []):
		if at.distance_to(c.pos) < 2.2:
			return true
	return false


func _cargo_list() -> String:
	var parts: Array = []
	for k: String in Game.res.keys():
		if int(Game.res[k]) > 0:
			parts.append("%s %d" % [tr(str(Economy.RES.get(k, {}).get("name", k))), int(Game.res[k])])
	return tr("Kho đang trống.") if parts.is_empty() else ", ".join(parts) + "."


## bed = tâm giường (cục bộ tàu); bỏ trống thì lấy giường thuyền trưởng (kịch bản thử). Chờ được tới khi dậy.
func _sleep(bed := Vector3.INF, in_cabin := false) -> void:
	if bed == Vector3.INF:
		in_cabin = not ShipLayout.cabin(player_ship.prof).is_empty()
		bed = player_ship.built.get("cabin_bed" if in_cabin else "bed", Vector3.ZERO)
	if not _boarding.is_empty():
		Game.say(tr("Đang giáp lá cà, ngủ sao được."))
		return
	if rest.enemy_near(player_ship.global_position):
		Game.say(tr("Có tàu địch quanh đây, chưa ngủ được."))
		return
	rest.sleep(bed, in_cabin)
	while rest.busy:
		await get_tree().process_frame


## Rời bánh lái, đi lại trên boong tàu mình.
func _enter_deck(at: Vector3, look_yaw := 0.0) -> void:
	mode = Mode.FOOT
	player_ship.rudder = 0.0
	_auto_heading = player_ship.rotation.y
	character.set_active(true)
	character.enter_ship(player_ship, at, "deck", look_yaw)
	course_path = []      # vẽ lại đường từ chỗ tàu đang đứng
	Sfx.shout("course" if course_goal != null else "helm", 8.0)


## Chỗ neo cạnh mũi cầu tàu cho đúng cỡ tàu: mạn tàu sát đầu cầu tàu, nhảy qua lại được.
func mooring_for(isl: Island, s: Ship) -> Transform3D:
	return berth(isl, s.half_beam)


func berth(isl: Island, half_beam: float) -> Transform3D:
	var out := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
	var tip := Vector3(isl.pier_end.x, 0.0, isl.pier_end.z) + out * 2.0
	return Transform3D(isl.mooring.basis, tip + out * (half_beam + 0.55))


## Tàu mạn cao hơn mức này không nhảy xuống cầu tàu được (đau chân), phải thả thang.
const GANGWAY_MIN_F := 4.0
var _gangway: Dictionary = {}     # {node, foot, top, side, at}: thang mạn đang thả (toạ độ cục bộ của tàu)


func _drop_gangway(isl: Island, side: float) -> void:
	_remove_gangway()
	var p := player_ship.prof
	var pier := player_ship.to_local(isl.pier_end)
	var z := _gangway_z(player_ship.mast_list, clampf(pier.z, -1.5, 1.5), pier.z)
	var t := ShipLayout.t_of(p, z)
	var rail := ShipBuilder.deck_y(p, t) + float(p.bul)
	var top := Vector3(side * (ShipBuilder.half_breadth(p, t, rail) + 0.2), rail, z)
	var foot := Vector3(side * (absf(pier.x) + 0.35), Island.PIER_Y, z)
	var g := ShipBuilder.Geo.new()
	var wood := Color(0.40, 0.29, 0.18)
	var across := Vector3(0, 0, 0.42)
	for sz: float in [1.0, -1.0]:
		g.cyl(foot + across * sz, top + across * sz, 0.06, 0.06, wood, 6, true)
		g.cyl(foot + across * sz + Vector3(0, 0.9, 0), top + across * sz + Vector3(0, 0.9, 0), 0.03, 0.03, ShipBuilder.C_ROPE, 4)
		for f: float in [0.0, 0.5, 1.0]:
			var post := foot.lerp(top, f) + across * sz
			g.cyl(post, post + Vector3(0, 0.9, 0), 0.03, 0.03, wood, 4)
	var steps := int(foot.distance_to(top) / 0.32)
	for i in range(1, steps):
		g.box(foot.lerp(top, i / float(steps)), Vector3(0.18, 0.05, 0.86), wood.lightened(0.12))
	var node := g.node("Gangway", ShipBuilder._detail_mat())
	player_ship.visual.add_child(node)
	_gangway = {"node": node, "foot": foot, "top": top, "side": side, "at": player_ship.global_position}


## Chỗ thả thang (z cục bộ): gần giữa đầu cầu tàu nhưng tránh chân dây leo cột buồm (R2, 15/12: thang thả ngay
## cạnh chân dây cột giữa nên đứng đầu thang lời nhắc lại là "Leo dây lên chòi", không xuống được). Chân thang
## vẫn phải nằm trên mặt cầu tàu (rộng 5 m quanh pier_z).
func _gangway_z(masts: Array, z0: float, pier_z: float) -> float:
	var best := z0
	var best_s := -INF
	for k in 17:
		var zc := pier_z - 2.0 + k * 0.25
		var clear := 99.0
		for m: Dictionary in masts:
			clear = minf(clear, absf(zc - (float(m.z) + 1.5)))
		var sc := minf(clear, 2.6) * 2.0 - absf(zc - z0)
		if sc > best_s:
			best_s = sc
			best = zc
	return best


func _remove_gangway() -> void:
	if not _gangway.is_empty() and is_instance_valid(_gangway.node):
		(_gangway.node as Node).queue_free()
	_gangway = {}


## Nhổ neo, đổi thuyền hay đi nhanh thì cất thang.
func _update_gangway() -> void:
	if _gangway.is_empty():
		return
	if not is_instance_valid(_gangway.node) or not is_instance_valid(player_ship) or not player_ship.anchored \
			or player_ship.global_position.distance_to(_gangway.at) > 0.6:
		_remove_gangway()


## F khi cầm lái gần đất: cập cầu tàu (ở cảng) hoặc thả neo (bãi biển). Không dịch chuyển người:
## nhân vật đứng lên trên boong, tự nhảy sang cầu tàu hoặc xuống nước bơi vào bờ.
func _do_land(opt: Dictionary) -> void:
	var isl: Island = opt["island"]
	_land_island = isl
	clear_course()
	combat_manual = false
	Sfx.shout("anchor_down", 3.0)
	Sfx.play("anchor_down", null, -5.0)
	player_ship.sail_level = 0
	player_ship.speed = 0.0
	player_ship.anchored = true
	var side := 1.0
	if opt["type"] == "port":
		player_ship.global_transform = mooring_for(isl, player_ship)
		var to_pier := player_ship.to_local(isl.pier_end)
		side = signf(to_pier.x) if absf(to_pier.x) > 0.01 else 1.0
		Game.last_port = islands.find(isl)
		Game.morale = maxf(Game.morale, 60.0)   # anh em được lên bờ
		_port_relief()
		if float(player_ship.prof.F) >= GANGWAY_MIN_F:
			_drop_gangway(isl, side)
			Game.say(tr("Đã cập bến %s. Thang mạn đã thả: ra mạn tàu nhấn F để leo xuống cầu tàu.") % str(isl.def["port"]))
		else:
			Game.say(tr("Đã cập bến %s. Ra mạn tàu, nhấn Space để nhảy sang cầu tàu.") % str(isl.def["port"]))
	else:
		var to_land := player_ship.to_local(opt["point"])
		side = signf(to_land.x) if absf(to_land.x) > 0.01 else 1.0
		Game.say(tr("Đã thả neo. Ra mạn tàu nhấn Space nhảy xuống biển rồi bơi vào %s.") % tr(str(isl.def["name"])))
	_discover(isl)
	var g := ShipLayout.gangway(player_ship.prof, side)
	_enter_deck(g - Vector3(side * 0.8, 0, 0), -side * PI * 0.5)
	Game.hp_frac = player_ship.hp / player_ship.max_hp
	Game.save_game()


## Cứu hộ (menu tạm dừng): kẹt ở đâu thì thuỷ thủ chèo xuồng đón về bánh lái, tốn ít vàng.
func rescue_to_ship() -> void:
	if not is_instance_valid(player_ship) or player_ship.sinking or not _boarding.is_empty():
		return
	var fee := mini(Game.gold, 50)
	Game.add_gold(-fee)
	hud.close_modal()
	_do_board()
	Game.say(tr("Thuỷ thủ chèo xuồng đón bạn về tàu (-%d vàng).") % fee)


func _do_board() -> void:
	_clear_island_fighters()
	_here_island = null
	_enter_sail()
	_music("music_sea")
	Game.say(tr("Đã về tàu. Nhấn W để nhổ neo, R để rời bánh lái."))
	Game.save_game()


func _discover(isl: Island) -> void:
	var id := str(isl.def["id"])
	if Game.discovered.has(id):
		return
	Game.discovered.append(id)
	Game.say(tr("Hải đồ: đã ghi nhận %s.") % tr(str(isl.def["name"])))


# ---------- Lính gác trên đảo ----------

func _spawn_island_fighters(isl: Island) -> void:
	_clear_island_fighters()
	if isl.deferred:
		return               # đảo lớn chưa dựng xong: big_isle_built() gọi lại
	if isl.has_port and isl.camps.is_empty():
		return
	var camps := island_list(isl, "camps").duplicate()
	if camps.is_empty():
		# Đảo chưa có dữ liệu trại: dựng tạm lính gác quanh từng rương.
		for c: Dictionary in isl.chests:
			var cn: Node3D = c["node"]
			if not is_instance_valid(cn):
				continue
			var pts: Array = []
			for i in 3:
				var a := TAU * i / 3.0 + randf()
				var q := cn.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(4.0, 8.0)
				pts.append(Vector3(q.x, terrain_height(q), q.z))
			camps.append({"pos": cn.global_position, "radius": 10.0, "guards": pts, "name": tr("Trại hải tặc")})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(isl.def["id"]))
	for camp: Dictionary in camps:
		var pts2: Array = camp["guards"]
		for i in pts2.size():
			var gp: Vector3 = pts2[i]
			var f := Fighter.spawn(self, self, Vector3(gp.x, terrain_height(gp), gp.z), "enemy", "pirate_captain" if i == 0 else "pirate")
			f.display_name = tr("Thủ lĩnh trại") if i == 0 else tr("Hải tặc")
			f.hp = 140.0 if i == 0 else 80.0
			f.max_hp = f.hp
			f.loot = 140 if i == 0 else rng.randi_range(25, 55)
			f.has_pistol = i == 0 or rng.randf() < 0.3
			if i > 0 and i % 2 == 1 and pts2.size() > 2:
				f.job = "patrol"
				var other: Vector3 = pts2[(i + 1 + rng.randi() % (pts2.size() - 1)) % pts2.size()]
				f.points = [f.position, Vector3(other.x, terrain_height(other), other.z)]
			_island_fighters.append(f)


func _clear_island_fighters() -> void:
	for f_v in _island_fighters:
		if not is_instance_valid(f_v):
			continue
		var f: Fighter = f_v
		if is_instance_valid(f):
			combatants.erase(f)
			f.queue_free()
	_island_fighters = []


# ---------- Áp mạn ----------

func _find_board_target() -> Ship:
	var s := player_ship
	for e_v in enemies:
		if not is_instance_valid(e_v):
			continue
		var e: Ship = e_v
		if not is_instance_valid(e) or e.sinking or e.boarded or e.has_meta("spared"):
			continue
		if e.hp > e.max_hp * 0.5:
			continue
		if e.global_position.distance_to(s.global_position) < s.half_len + e.half_len + GRAPPLE_REACH:
			return e
	return null


## haul: quăng móc rồi kéo dần (phím G, và địch quăng sang mình: by_foe). Không thì áp sát ngay (kịch bản thử).
func _start_boarding(e: Ship, haul := false, by_foe := false) -> void:
	var s := player_ship
	var side := 1.0 if (e.global_position - s.global_position).dot(s.right()) > 0.0 else -1.0
	s.boarded = true
	s.speed = 0.0
	s.sail_level = 0
	e.boarded = true
	e.speed = 0.0
	e.sail_level = 0
	e.keeps_afloat = not haul
	_boarding = {"enemy": e, "side": side, "t": 0.0, "done": false, "foes": [], "haul": haul, "by_foe": by_foe}
	if not haul:
		e.rotation.y = s.rotation.y
		e.global_position = s.global_position + s.right() * side * (s.half_beam + e.half_beam + Grapple.JOIN_GAP)
		s.brace_now()
		e.brace_now()
	if not e.crew_spawned:
		_spawn_ship_crew(e)
	# Quân hai bên sang tàu nhau theo đợt (scripts/board_battle.gd).
	var battle := BoardBattle.new()
	battle.setup(self, e, side, by_foe)
	_boarding["battle"] = battle
	_boarding["foes"] = battle.foes
	Sfx.play("board")
	Sfx.shout("boarding")
	_music("music_combat")
	if haul:
		_start_haul(e, side, by_foe)
		cutscene.play_scene("hooked" if by_foe else "hook", e, side)
		return
	var g := ShipLayout.gangway(s.prof, side)
	_enter_deck(g - Vector3(side * 0.8, 0, 0), -side * PI * 0.5)
	character.armed = true
	var rise := BoardBattle.rise(s, e)
	if rise > Fighter.CLIMB_DH:
		Game.say(tr("Áp mạn! Tàu địch cao hơn: chạy ra mạn sát nó, hướng sang đó, nhấn Space để bám rồi giữ W trèo lên."))
	else:
		Game.say(tr("Áp mạn! Chạy ra mạn sát tàu địch, hướng sang đó rồi nhấn Space để đu dây qua."))


# ---------- Móc câu kéo hai tàu lại (scripts/grapple.gd) ----------

const GRAPPLE_REACH := 35.0      # hai tâm cách nhau quá tổng nửa chiều dài chừng này thì móc không tới
const GRAPPLE_WEAK := 0.3        # tàu mình còn dưới chừng này máu thì địch dám quăng móc
const GRAPPLE_STRONG := 0.35     # ... và địch phải còn hơn chừng này (yếu thì nó lo chạy)
const GRAPPLE_WAIT := 2.5        # địch ở trong tầm liên tục chừng này giây mới quăng
const GRAPPLE_REST := 90.0       # sau một trận áp mạn, địch không quăng móc lại trong chừng này
var foe_grapple := true          # kịch bản thử tắt đi (trừ grapple)
var _grapple_cd := 0.0
var _grapple_t := 0.0


## Đang quăng móc kéo nhau, hai mạn chưa sát.
func hauling() -> bool:
	return not _boarding.is_empty() and bool(_boarding.get("haul", false))


## Không tự đứng pháo được: đã giáp lá cà (đang kéo móc thì vẫn bắn được).
func guns_locked() -> bool:
	return not hauling() and (not _boarding.is_empty() or (is_instance_valid(player_ship) and player_ship.boarded))


func _start_haul(e: Ship, side: float, by_foe: bool) -> void:
	var s := player_ship
	e._pending.clear()                   # loạt đạn địch đang châm dở: thôi
	s.sail_target = 0
	if mode == Mode.SAIL:
		# Buông lái, đứng dậy ngay cạnh bánh lái.
		_enter_deck(ShipLayout.helm_pos(s.prof) + Vector3(0.9, 0, 0.3), -side * PI * 0.5)
	if gun_at.x < 0 and not stern_at and swivel_at < 0:
		character.armed = true
	var g := Grapple.new()
	add_child(g)
	g.setup(s, e, side, by_foe)
	_boarding["grapple"] = g
	_boarding["swing_told"] = false
	# Thêm người ra lan can bắn súng trong lúc hai tàu đang vào.
	var extra: Array = []
	for pair: Array in [[s, e], [e, s]]:
		var before: Array = (pair[0] as Ship).crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and (c as Fighter).shooter)
		_man_rail(pair[0], pair[1])
		for c_v in (pair[0] as Ship).crew:
			if is_instance_valid(c_v) and (c_v as Fighter).shooter and not before.has(c_v):
				extra.append(c_v)
	_boarding["extra_rail"] = extra
	if by_foe:
		Game.say(tr("Địch quăng móc sang tàu mình! Chúng đang kéo hai tàu lại để đánh giáp lá cà."))
	else:
		Game.say(tr("Quăng móc! Anh em đang kéo tàu địch lại. Tự đứng pháo vẫn bắn được."))


func _update_haul(e: Ship, delta: float) -> void:
	var g: Grapple = _boarding["grapple"]
	var joined := g.step(delta)
	if not bool(_boarding["swing_told"]) and g.swingable():
		_boarding["swing_told"] = true
		if not joined:
			Game.say(tr("Đủ gần rồi: ra mạn, hướng sang tàu địch, nhấn Space để đu dây qua."))
	if not joined:
		return
	_boarding["haul"] = false
	for f_v in _boarding["extra_rail"]:
		if is_instance_valid(f_v) and (f_v as Fighter).alive and (f_v as Fighter).shooter:
			(f_v as Fighter).leave_rail()
	leave_gun()
	leave_stern()
	if character.active and character.alive and character.ship == player_ship:
		character.armed = true
	if BoardBattle.rise(player_ship, e) > Fighter.CLIMB_DH:
		Game.say(tr("Áp mạn! Tàu địch cao hơn: chạy ra mạn sát nó, hướng sang đó, nhấn Space để bám rồi giữ W trèo lên."))
	else:
		Game.say(tr("Áp mạn! Chạy ra mạn sát tàu địch, hướng sang đó rồi nhấn Space để đu dây qua."))


## Tàu e có đang muốn áp vào quăng móc mình không (enemy_ai.gd hỏi để lái áp sát).
func wants_grapple(e: Ship) -> bool:
	var s := player_ship
	if not foe_grapple or _grapple_cd > 0.0 or not _boarding.is_empty() or _dead or hunting() \
			or not is_instance_valid(s) or s.sinking or s.boarded or not player_captain_aboard() or s.hp >= s.max_hp * GRAPPLE_WEAK:
		return false
	if e.sinking or e.boarded or e.has_meta("doomed") or e.hp <= e.max_hp * GRAPPLE_STRONG:
		return false
	# Đang hạ xuồng đổ bộ, hay đang đỗ ở cầu tàu trong cảng: để yên.
	if landing.state != "":
		return false
	for isl: Island in islands:
		if isl.has_port and Vector2(isl.pier_end.x - s.global_position.x, isl.pier_end.z - s.global_position.z).length() < s.half_len + 30.0:
			return false
	return Bounty.foe(e)


func _update_foe_grapple(delta: float) -> void:
	_grapple_cd = maxf(0.0, _grapple_cd - delta)
	var best: Ship = null
	for e_v in enemies:
		if not is_instance_valid(e_v):
			continue
		var e: Ship = e_v
		if wants_grapple(e) and e.global_position.distance_to(player_ship.global_position) < player_ship.half_len + e.half_len + GRAPPLE_REACH:
			best = e
			break
	if best == null:
		_grapple_t = 0.0
		return
	_grapple_t += delta
	if _grapple_t >= GRAPPLE_WAIT:
		_grapple_t = 0.0
		_start_boarding(best, true, true)


func _check_boarding() -> void:
	# Đang kéo móc thì chưa tính thắng (cảnh đầu hàng cần hai tàu sát nhau).
	if _boarding.is_empty() or bool(_boarding["done"]) or hauling():
		return
	var e: Ship = _boarding["enemy"]
	# Tàu đang nổ / chìm (vd thuốc nổ gài): không tính là chiếm được, phần thưởng đánh chìm do _on_enemy_sunk lo.
	if not is_instance_valid(e) or e.sinking or e.hp <= 0.0:
		return
	var left: Array = []
	for c_v in _boarding["foes"]:
		if is_instance_valid(c_v) and (c_v as Fighter).alive:
			left.append(c_v)
	var battle: BoardBattle = _boarding["battle"]
	var give_up := e.morale < SURRENDER_MORALE and battle.can_surrender(left.size())
	if not left.is_empty():
		if not give_up:
			return
		_surrender(left)
	elif battle.pending() > 0 and not give_up:
		return   # còn viện binh dưới hầm chưa lên
	_boarding["done"] = true
	_boarding["t"] = -2.5
	_prep_own_crew()
	quest_event("on_boarding_won", [e])
	if e.faction == "merchant":
		_add_notoriety(1.0, tr("cướp tàu buôn"), e.nation)
	elif e.faction == "navy":
		_add_notoriety(0.6, tr("chiếm tàu hoàng gia"), e.nation)
	var cargo2 := Economy.loot_cargo(e.faction, int(e.get_meta("tier", 0)), Economy.CAPTURE_CARGO)
	if cargo2 != "":
		Game.say(tr("Chuyển hàng từ tàu bị chiếm: %s.") % cargo2)
	elif Economy.cargo() >= Economy.capacity():
		Game.say(tr("Kho tàu đã đầy, không lấy thêm được hàng."))
	var reward := int(e.loot_gold * Economy.CAPTURE_MULT * (1.0 + Mates.bonus("loot")))
	_award_shards(e, true)
	Spoils.clue(self, e)
	_award_legend(e)
	Game.add_gold(reward)
	Game.sunk_count += 1
	Sfx.play("cheer", null, -3.0)
	Sfx.play("coins_big", null, -4.0)
	Game.say(tr("Chiếm tàu thành công: +%s vàng.") % HUD.fmt(reward))
	if Game.charges < PowderKeg.MAX:
		Game.charges += 1
		Game.say(tr("Lấy được một thùng thuốc nổ gài tàu từ kho địch (%d/%d, phím G).") % [Game.charges, PowderKeg.MAX])
	var shot := Ammo.loot(int(e.spec["guns"]))
	if shot != "":
		Game.say(tr("Thu đạn từ kho tàu địch: %s.") % shot)
	var small := Bullets.loot((_boarding.get("foes", []) as Array).size())
	if small != "":
		Game.say(tr("Nhặt đạn súng tay: %s.") % small)
	_plunder = {"reward": reward, "faction": e.faction, "nation": e.nation, "tier": int(e.get_meta("tier", 0))}
	cutscene.after_surrender()


func _end_boarding(victory: bool) -> void:
	if _boarding.is_empty():
		return
	var e: Ship = _boarding["enemy"]
	var foes: Array = _boarding["foes"]
	var to_fleet := bool(_boarding.get("to_fleet", false))
	var spared := bool(_boarding.get("spared", false))
	var grap: Variant = _boarding.get("grapple")
	if grap != null and is_instance_valid(grap):
		(grap as Node).queue_free()
	_grapple_cd = GRAPPLE_REST
	_boarding = {}
	for c_v in foes:
		if not is_instance_valid(c_v):
			continue
		var c: Fighter = c_v
		if is_instance_valid(c):
			combatants.erase(c)
			c.queue_free()
	if is_instance_valid(player_ship):
		player_ship.boarded = false
		# Thuỷ thủ đã nhảy sang tàu địch: dựng lại đội trên tàu mình.
		for c_v in player_ship.crew:
			if not is_instance_valid(c_v):
				continue
			var c: Fighter = c_v
			if is_instance_valid(c):
				combatants.erase(c)
				c.queue_free()
		player_ship.crew = []
		if not player_ship.sinking:
			_spawn_player_crew(player_ship)
	if victory:
		add_morale(15.0)
	if is_instance_valid(e):
		var left := 0
		for c_v in e.crew:
			if not is_instance_valid(c_v):
				continue
			if (c_v as Fighter).alive:
				left += 1
			combatants.erase(c_v)
			(c_v as Node).queue_free()
		e.crew = []
		e.crew_count = left
		e.crew_spawned = false
		e.boarded = false
		e.keeps_afloat = false
		if not victory:
			e.set_meta("spare_player", true)      # vừa buông tàu, còn sát mạn: nó nổ không được kéo chìm tàu mình
		if victory and not e.sinking:
			e.loot_gold = 0
			if to_fleet:
				# Đã giao thuyền trưởng mới đưa về hạm đội: rời khỏi mặt biển, không chìm.
				enemies.erase(e)
				e.queue_free()
			elif spared:
				Spoils.release(self, e)
			else:
				# Không nổ ngay: lửa lan dần, cho tàu mình kịp ra xa (scripts/doomed_fuse.gd).
				DoomedFuse.arm(self, e)
	_music("music_sea")


func _update_boarding(delta: float) -> void:
	if _boarding.is_empty():
		return
	var e: Ship = _boarding["enemy"]
	if not is_instance_valid(e) or not is_instance_valid(player_ship):
		_end_boarding(false)
		return
	var s := player_ship
	var side: float = _boarding["side"]
	if hauling():
		_update_haul(e, delta)
	else:
		# Giữ hai tàu áp sát nhau.
		e.rotation.y = s.rotation.y
		e.global_position = s.global_position + s.right() * side * (s.half_beam + e.half_beam + Grapple.JOIN_GAP)
	# AE6: đã sát mạn, hoặc mình đã đu sang trong lúc còn kéo, thì tàu địch không tự nổ.
	e.keeps_afloat = not e.keg_hit and (not hauling() or (character.active and character.ship == e))
	_boarding["t"] = float(_boarding["t"]) + delta
	if bool(_boarding["done"]):
		if float(_boarding["t"]) >= 0.0:
			_enter_sail()
			_end_boarding(true)
		return
	if hauling():
		return      # quân hai bên chỉ sang khi đã sát mạn
	var battle: BoardBattle = _boarding["battle"]
	battle.update(delta)
	_invaded = battle.invaded
	# Nhuệ khí tụt vì bị áp đảo thì không cần đợi thêm người chết mới xin hàng.
	if not _dead:
		_check_boarding()


# ---------- Vòng lặp ----------

func _process(delta: float) -> void:
	Engine.time_scale = 0.0 if (hud.modal == "pause" or hud.modal == "settings") else test_speed * FX.time_factor()
	if not _testing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if hud.modal != "" else Input.MOUSE_MODE_CAPTURED
	Sfx.listener = focus_position()
	GeoKit.pump()
	_step_crew_preps()
	if Engine.get_process_frames() % 30 == 0:
		# Cửa sổ và đèn tàu sáng dần lúc nhá nhem, cùng ngưỡng với đèn bão trong daynight.gd (sun_e < 0,8; hệ số nắng 1,6).
		ShipBuilder.set_night(clampf(1.0 - float(sky_base.sun) / 1.28, 0.0, 1.0))
	_whistle_cd = maxf(0.0, _whistle_cd - delta)
	combatants = combatants.filter(func(c: Variant) -> bool: return is_instance_valid(c))

	if _dead:
		_dead_t += delta
		hud.set_prompt("")
		if _dead_t > (6.0 if _dead_kind == "ship" else 4.0):
			_respawn()
	elif hunting():
		pass   # hunt.gd tự xử lý xuồng, camera, lời nhắc
	elif mode == Mode.SAIL:
		_update_sail(delta)
	else:
		_update_foot()

	_update_boarding(delta)
	_update_foe_grapple(delta)
	_update_loot(delta)
	_update_spy()
	_update_barrels(delta)
	_update_ammo()
	_update_kegs()
	_update_fleet(delta)
	_update_sea_hazards(delta)
	_update_swivel()
	_update_gun(delta)
	_update_stern()
	_update_flotsam(delta)
	if mode != Mode.SAIL:
		_set_brace(false)
	# Đóng bảng mà không chọn (Esc): coi như vá tàu.
	if not _plunder.is_empty() and hud.modal != "plunder" and not cutscene.holding():
		plunder_choose("repair")
	_update_enemies(delta)
	_update_camera()
	if _coin_buf > 0:
		_coin_t -= delta
		if _coin_t <= 0.0:
			Game.add_gold(_coin_buf)
			Game.say(tr("Nhặt được %s vàng.") % HUD.fmt(_coin_buf))
			_coin_buf = 0
	var cam := get_viewport().get_camera_3d()
	if cam:
		var ships: Array = [player_ship]
		ships.append_array(enemies)
		var in_hold := mode == Mode.FOOT and character.level == "hold" and is_instance_valid(character.ship) and not gun_aim_view
		FX.below = character.ship.half_len * 2.0 + 20.0 if in_hold else 0.0
		var busy := not _boarding.is_empty()
		if busy != ocean.busy:      # cả trăm người đánh nhau: bỏ bóng khe (~2 ms), hết trận thì trả lại
			_env.ssao_enabled = not busy and Settings.ssao_on()
		ocean.busy = busy
		atmos.busy = busy
		ocean.follow(cam.global_position, ships)
	_update_presence()
	_update_room()
	_update_enemy_crews(delta)
	_update_muskets(delta)
	_autopilot()
	_update_gangway()
	_update_human_lod(delta)
	_tick_humans(delta)
	_update_wanted(delta)
	if Game.day_time < _last_hour - 12.0:
		Game.day_count += 1
		Game.say(Game.date_text())
	_last_hour = Game.day_time
	_update_helm_view()
	_update_underwater(delta, cam)
	_update_sites(delta)
	_keep_on_map(delta)
	hud.update_sea(player_ship, mode == Mode.SAIL and not hunting())
	hud.update_foot(character, mode == Mode.FOOT)
	if hunting():
		hud.set_help_mode("hunt")
	elif mode == Mode.SAIL:
		hud.set_help_mode("sail")
	elif character.level == "swim" or character.level == "dive":
		hud.set_help_mode("swim")
	else:
		hud.set_help_mode("foot")


## Đi bộ / bơi ra ngoài mép hải đồ (chỉ có thể trên lục địa): đẩy lại vào trong.
func _keep_on_map(delta: float) -> void:
	_edge_foot_t -= delta
	if mode != Mode.FOOT or character.ship != null or not character.active:
		return
	var p := character.global_position
	var kept := Game.clamp_world(p)
	if kept.is_equal_approx(p):
		return
	character.global_position = kept
	if _edge_foot_t <= 0.0:
		_edge_foot_t = 8.0
		Game.say(tr("Hải đồ kết thúc ở đây. Núi rừng phía trước chưa ai vẽ được, quay lại thôi."))


## Camera chìm dưới mặt nước thì đổi sương, ánh sáng sang tông xanh tối dần theo độ sâu.
func _update_underwater(delta: float, cam: Camera3D) -> void:
	if cam == null:
		return
	var cp := cam.global_position
	var below := Waves.height(cp.x, cp.z) - cp.y
	# Khoang dưới mực nước vẫn khô: không phải đang lặn.
	if mode == Mode.FOOT and character.ship != null and character.level == "hold":
		below = -1.0
	_water_k = move_toward(_water_k, 1.0 if below > 0.05 else 0.0, delta * 6.0)
	var k := _water_k
	var deep := clampf(below / 26.0, 0.0, 1.0)
	_env.fog_density = lerpf(float(sky_base["fog_density"]), lerpf(0.026, 0.040, deep), k)
	# Màu nước theo ánh trời lúc đó: trưa xanh ngọc, hoàng hôn trầm, đêm gần như đen.
	var avg: Color = sky_base.get("avg", Color(0.1, 0.18, 0.3))
	var murk := Color(avg.r * 0.035, avg.g * 0.36, avg.b * 0.30) * lerpf(1.0, 0.36, deep)
	_env.fog_light_color = (sky_base["fog_color"] as Color).lerp(murk.linear_to_srgb(), k)
	_env.fog_aerial_perspective = lerpf(float(sky_base.get("aerial", 1.0)), 0.0, k)
	_env.fog_sky_affect = lerpf(float(sky_base.get("fog_sky", 0.0)), 1.0, k)
	var sun_e: float = sky_base["sun"]
	# Ánh sáng nền lấy từ trời; dưới nước đổi sang màu nước (ambient_light_energy chỉ nhân vào màu này, không vào phần trời).
	var wet := Color(avg.r * 0.95, avg.g * 1.15, avg.b * 1.1) * lerpf(1.7, 1.05, deep)      # shader dưới nước tự lọc màu theo độ sâu
	_env.ambient_light_sky_contribution = lerpf(0.8, 0.0, k)
	# Trong khoang kín, đèn hắt qua lại giữa các vách gỗ: thêm chút ánh ấm cho vách khuất đèn khỏi đen kịt ban đêm.
	var in_hold := mode == Mode.FOOT and character.ship != null and character.level == "hold"
	_hold_k = move_toward(_hold_k, 1.0 if in_hold else 0.0, delta * 1.5)
	_env.ambient_light_color = (avg * atmos.fill + Color(0.22, 0.14, 0.08) * _hold_k).lerp(wet, k).linear_to_srgb()
	_sun.light_energy = lerpf(sun_e, sun_e * lerpf(0.72, 0.42, deep), k)
	_sun.light_color = (sky_base["sun_color"] as Color).lerp(Color(0.80, 0.95, 1.0), k)
	hud.set_water_tint(k, deep)


func _update_sites(delta: float) -> void:
	var p := focus_position()
	for site: Node3D in dive_sites:
		var d: Dictionary = site.get("def")
		var dist := Vector2(p.x - float(d["x"]), p.z - float(d["z"])).length()
		if dist < 320.0 and not Game.wrecks.has(str(d["id"])) and player_aboard():
			Game.wrecks.append(str(d["id"]))
			Sfx.play("ui")
			Game.say(tr("Hoa tiêu thấy bóng dưới nước: %s. Đã ghi vào hải đồ.") % tr(str(d["name"])))
			Game.save_game()
	if mode == Mode.SAIL:
		_site_hint -= delta
		var site2 := _nearest_site(p, 10.0)
		if site2 != null and absf(player_ship.speed) < 4.0 and _site_hint <= 0.0:
			_site_hint = 25.0
			Game.say(tr("Điểm lặn ngay bên dưới: [R] rời bánh lái, ra lan can, hướng ra ngoài + Space để nhảy xuống."))


## Một lần bấm W (dir = 1) hoặc S (dir = -1) ở bánh lái.
func _sail_step(dir: int) -> void:
	var s := player_ship
	if cam_wide == -dir:
		cam_wide = 0          # đang nhìn rộng mà bấm ngược lại: chỉ trở về góc thường
		return
	if dir > 0:
		if not s.anchored and s.sail_target >= 2:
			cam_wide = 1
		else:
			if s.anchored:
				Sfx.shout("anchor_up", 3.0)
				Sfx.play("anchor_up", s.global_position, -5.0)
			else:
				Sfx.shout("sail_full" if s.sail_target >= 1 else "sail_half", 2.0)
			s.anchored = false
			s.sail_target = mini(2, s.sail_target + 1)
			if s.sail_target == 2:
				hint("wide", tr("Buồm căng hết: bấm W thêm lần nữa để kéo góc nhìn lại gần, S để về góc cũ."))
	elif s.sail_target <= 0:
		cam_wide = -1
	else:
		s.sail_target -= 1
		Sfx.shout("sail_down" if s.sail_target == 0 else "sail_half", 2.0)


func _update_sail(delta: float) -> void:
	var s := player_ship
	if not is_instance_valid(s) or s.sinking:
		return
	CamGuard.warm(self, s.global_position, 60.0)
	if ui_blocked():
		s.rudder = 0.0
		return
	s.rudder = Input.get_axis("move_left", "move_right")
	_set_brace((in_combat or wave_coming()) and Input.is_action_pressed("jump"))
	if Input.is_action_just_pressed("move_fwd"):
		_sail_step(1)
	if Input.is_action_just_pressed("move_back"):
		_sail_step(-1)
	if Input.is_action_just_pressed("fire_left"):
		_player_fire(0)
	if Input.is_action_just_pressed("fire_right"):
		_player_fire(1)

	# Ra khỏi hải đồ thì dòng chảy đẩy tàu quay lại.
	var p := s.global_position
	if Game.edge_dist(p) > Game.WORLD_RADIUS:
		var back := Game.WORLD_CENTER - p
		back.y = 0.0
		var ang := s.forward().signed_angle_to(back.normalized(), Vector3.UP)
		s.rotation.y += clampf(ang, -1.0, 1.0) * 0.7 * delta
		_edge_warn -= delta
		if _edge_warn <= 0.0:
			_edge_warn = 8.0
			Game.say(tr("Hải đồ kết thúc ở đây. Dòng chảy đang đẩy tàu quay lại."))

	for isl: Island in islands:
		if isl.near(p, 260.0):
			_discover(isl)
	if mainland.sdist(p.x, p.z) > -900.0:
		_discover(mainland.proxy)

	_aground_hint(s)
	_land_opt = _compute_land_option()
	_board_opt = _find_board_target()
	if not Game.hints.has("enemy"):
		for e_v in enemies:
			if is_instance_valid(e_v) and _is_foe(e_v) and (e_v as Ship).global_position.distance_to(s.global_position) < 450.0:
				hint("enemy", tr("Tàu địch! Xoay ngang mạn về phía nó rồi bấm chuột trái (hoặc Q / E) để bắn. Giữ chuột phải để ngắm tay."))
				break
	var lines: Array = []
	var dobo := landing.option() if _land_opt.get("type", "") != "port" else {}
	if _board_opt != null:
		lines.append(tr("[G] Quăng móc áp mạn %s") % _board_opt.display_name)
	if not dobo.is_empty():
		lines.append(tr("[F] Đổ bộ lên %s") % str(dobo.name))
		if s.anchored:
			lines.append(tr("[W] Nhổ neo, kéo buồm  ·  [R] Rời bánh lái"))
	elif _land_opt.is_empty():
		if s.anchored:
			lines.append(tr("[W] Nhổ neo, kéo buồm  ·  [R] Rời bánh lái"))
	elif _land_opt["type"] == "port":
		lines.append(tr("[F] Cập bến %s") % str((_land_opt["island"] as Island).def["port"]))
	else:
		lines.append(tr("[F] Thả neo gần %s (rồi nhảy xuống bơi vào bờ)") % tr(str((_land_opt["island"] as Island).def["name"])))
	if hunt != null and _land_opt.is_empty() and not (hunt.call("can_start") as Dictionary).is_empty():
		lines.append(tr("[F] Xuống xuồng săn ở %s") % tr(str((hunt.call("can_start") as Dictionary)["name"])))
	if hunt != null and _land_opt.is_empty() and not (hunt.call("blocked_zone") as Dictionary).is_empty():
		lines.append(tr("Bãi săn %s: tàu nhỏ quá, không chở được xuồng săn") % tr(str((hunt.call("blocked_zone") as Dictionary)["name"])))
	if in_combat:
		hint("combat_keys", tr("[Space] giữ để nấp tránh đạn  ·  [Z] ống nhòm  ·  [B] thùng thuốc nổ"))      # AF6: nhắc một lần, khỏi nằm lì trên màn hình suốt trận
	if course_goal != null:
		if Vector2(p.x - (course_goal as Vector3).x, p.z - (course_goal as Vector3).z).length() < COURSE_ARRIVE:
			clear_course()
		else:
			lines.append(tr("[R] Giao lái: thuỷ thủ đưa tàu tới %s") % course_name)
	if _land_opt.is_empty() and absf(s.speed) > 5.0:
		for isl2: Island in islands:
			if isl2.has_port and p.distance_to(isl2.mooring.origin) < 220.0:
				lines.append(tr("Sắp tới %s: hạ buồm (S) cho tàu chậm lại để cập bến") % str(isl2.def["port"]))
				break
	if hunt != null and not hunting() and absf(s.speed) > 4.0 and Game.carries_boat(s.spec):
		var zone: Dictionary = hunt.call("zone_at", p, 60.0)
		if not zone.is_empty():
			lines.append(tr("Bãi săn %s: hạ buồm (S) cho tàu chậm lại để xuống xuồng") % tr(str(zone.get("name", ""))))
	_update_cannon_aim()
	if _aim_point != null:
		var aim_text := tr("Chuột trái: bắn pháo mạn trái theo đường ngắm")
		if _aim_side == 1:
			aim_text = tr("Chuột trái: bắn pháo mạn phải theo đường ngắm")
		elif _aim_side == 2:
			aim_text = tr("Chuột trái: bắn pháo đuôi theo đường ngắm")
		lines = [aim_text]
		if in_combat:
			hint("aim_range", tr("Hạ / nâng camera để chỉnh tầm"))
		if not in_combat:
			lines = [tr("[V] rung chuông vào chiến đấu rồi mới bắn được")]
	hud.set_prompt("\n".join(lines))


var _aground_t := 0.0


## Đang căng buồm mà sống tàu chạm đáy: nói cho biết vì sao tàu đứng lại (tàu mớn sâu mắc cạn xa bờ hơn).
func _aground_hint(s: Ship) -> void:
	_aground_t -= get_process_delta_time()
	if _aground_t > 0.0 or s.sail_level == 0 or s.anchored or absf(s.speed) > 2.0:
		return
	for i in s.get_slide_collision_count():
		var hit := s.get_slide_collision(i).get_collider()
		if hit != null and not (hit is Ship):
			_aground_t = 30.0
			Game.say(tr("Đáy nông, tàu mắc cạn: không vào sâu hơn được. Hạ buồm (S) rồi đổ bộ."))
			return


func _compute_land_option() -> Dictionary:
	var s := player_ship
	if absf(s.speed) > 5.0:
		return {}
	var p := s.global_position
	for isl: Island in islands:
		if not isl.near(p, isl.radius * 0.25 + 70.0):
			continue
		if isl.has_port and p.distance_to(isl.mooring.origin) < 90.0:
			return {"type": "port", "island": isl}
		var dir := isl.position - p
		dir.y = 0.0
		dir = dir.normalized()
		var t := 6.0
		while t < 150.0:
			var q := p + dir * t
			var h := isl.height_at(q.x, q.z)
			if h > 0.7:
				return {"type": "beach", "island": isl, "point": Vector3(q.x, h, q.z), "dir": dir}
			t += 3.0
	# Bãi biển lục địa ngoài các điểm có tên: đi thẳng vào bờ.
	if mainland.sdist(p.x, p.z) > -220.0:
		var ind := mainland.inland_at(p.x, p.z)
		var d3 := Vector3(ind.x, 0.0, ind.y)
		var t2 := 6.0
		while t2 < 150.0:
			var q2 := p + d3 * t2
			var h2 := mainland.height(q2.x, q2.z)
			if h2 > 0.7:
				return {"type": "beach", "island": mainland.proxy, "point": Vector3(q2.x, h2, q2.z), "dir": d3}
			t2 += 3.0
	return {}


## Lính ở dưới thấp mà từ chỗ đang đứng (mái, tháp, vách) lao xuống hạ được: chưa vào trận, thấp hơn 2–12 m,
## trên đầu nó và giữa đường không có mái hay tường che.
func _find_drop_target() -> Fighter:
	var ch := character
	if ch.ship != null or not (ch.level == "land" or ch.level == "wall"):
		return null
	var best: Fighter = null
	var bd := 1e9
	for c_v in foes_of(ch):
		if not is_instance_valid(c_v) or not (c_v is Fighter):
			continue
		var f := c_v as Fighter
		if f.state == "combat" or f.ship != null:
			continue
		var to := f.global_position - ch.global_position
		var h := -to.y
		var d := Vector2(to.x, to.z).length()
		if h < 2.0 or h > 12.0 or d > minf(5.0, 2.0 + h * 0.35) or d >= bd:
			continue
		var over := Vector3(f.global_position.x, ch.global_position.y + 1.2, f.global_position.z)
		if _solid_between(ch.global_position + Vector3(0, 1.2, 0), over) or _solid_between(over, f.global_position + Vector3(0, 1.9, 0)):
			continue
		bd = d
		best = f
	return best


func _solid_between(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## AN2: đang mời kéo ai ngã thì kéo.
func _do_pull() -> bool:
	if _pull.is_empty() or not is_instance_valid(_pull["f"]):
		return false
	var t := _pull
	_pull = {}
	_stealth_target = null
	_drop_target = null
	silent.go(t)
	return true


## Lao xuống: hạ mục tiêu, tên đứng sát nó (chưa vào trận) cũng bị hạ.
func _do_drop() -> void:
	var list: Array = [_drop_target]
	for c_v in foes_of(character):
		if is_instance_valid(c_v) and c_v is Fighter and c_v != _drop_target and (c_v as Fighter).state != "combat" \
				and (c_v as Fighter).global_position.distance_to(_drop_target.global_position) < 1.8:
			list.append(c_v)
			break
	_drop_target = null
	_stealth_target = null
	character.drop_kill(list)


# ---------- Đồ lén lút (T3, T4) ----------

var _smokes: Array = []      # các đám khói còn đang che


## Đoạn nhìn a → b có đi qua đám khói nào không.
func in_smoke(a: Vector3, b: Vector3) -> bool:
	_smokes = _smokes.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	for n: Node3D in _smokes:
		var c := n.global_position + Vector3(0, 1.0, 0)
		var ab := b - a
		var k := clampf((c - a).dot(ab) / maxf(0.01, ab.length_squared()), 0.0, 1.0)
		if c.distance_to(a + ab * k) < Gadgets.SMOKE_R * 0.7:
			return true
	return false


func _tool_now() -> String:
	var mine := Gadgets.usable()
	if not mine.has(Game.kit_tool):
		Game.kit_tool = "" if mine.is_empty() else str(mine[0])
	return Game.kit_tool


func cycle_tool() -> void:
	var mine := Gadgets.usable()
	if mine.is_empty():
		Game.say(tr("Chưa có đồ ném. Mua ở cảng, mục Vũ khí."))
		return
	Game.kit_tool = str(mine[(mine.find(_tool_now()) + 1) % mine.size()])
	Game.say(tr("Chọn %s (còn %d).  E: dùng.") % [tr(str(Gadgets.ITEMS[Game.kit_tool].name)), Gadgets.count(Game.kit_tool)])


## Kẻ địch gần tâm ngắm nhất trong tầm, hướng nhìn dir.
func _tool_target(dir: Vector3, reach: float, drugged: bool) -> Fighter:
	var ch := character
	var eye := ch.global_position + Vector3(0, 1.4, 0)
	var best: Fighter = null
	var best_score := 0.90
	for c_v in foes_of(ch):
		if not is_instance_valid(c_v) or not (c_v is Fighter) or c_v is Sniper:
			continue
		var f := c_v as Fighter
		if drugged and (f.max_hp >= Gadgets.BOSS_HP or f.sleep_t > 0.0 or f.berserk_t > 0.0):
			continue
		var to := f.global_position - ch.global_position
		var rise := to.y
		to.y = 0.0
		var d := to.length()
		if d > reach or d < 0.3 or absf(rise) > 6.0:
			continue
		var score := dir.dot(to / d) - d * 0.001
		if score > best_score and line_clear(eye, f.global_position + Vector3(0, 1.2, 0)):
			best_score = score
			best = f
	return best


func use_tool(aim := Vector3.ZERO) -> void:
	var ch := character
	if not ch.alive or ch.ship == null and ch.level != "land" or swivel_at >= 0 or gun_at.x >= 0 or stern_at or ui_blocked() \
			or ch._act_t > 0.0 or ch._atk_t >= 0.0 or ch.rolling:
		return
	var id := _tool_now()
	if id == "":
		Game.say(tr("Chưa có đồ ném. Mua ở cảng, mục Vũ khí."))
		return
	var spec: Dictionary = Gadgets.ITEMS[id]
	var host: Node3D = ch.ship.visual if ch.ship != null else self
	var f: Fighter = null
	if id != "khoi":
		var dir := aim
		if dir == Vector3.ZERO:
			dir = -get_viewport().get_camera_3d().global_transform.basis.z
		dir.y = 0.0
		f = _tool_target(dir.normalized(), float(spec.range), bool(spec.pipe))
		if f == null:
			Game.say(tr("Không có mục tiêu trong tầm."))
			return
	Game.kit[id] = Gadgets.count(id) - 1
	if Gadgets.count(id) <= 0:
		Game.say(tr("Hết %s.") % tr(str(spec.name)))
	# Vung tay xong đồ mới rời tay.
	var delay := ch.throw_item(f.space_pos() if f != null else ch.space_pos(), bool(spec.pipe), str({"dao_nem": "dao", "khoi": "qua_khoi"}.get(id, "")))
	await get_tree().create_timer(delay, false).timeout
	if not ch.alive or ch._down_t > 0.0 or not is_instance_valid(host) or id != "khoi" and (not is_instance_valid(f) or not f.alive):
		return
	var from := ch.global_position + Vector3(0, 1.45, 0) if HandDeed.instant or bool(spec.pipe) else ch.hand_point()
	if id == "khoi":
		_smokes.append(Gadgets.smoke_cloud(host, ch.global_position))
		Sfx.play("fire", ch.global_position, -6.0, 1.3)
		for c_v in foes_of(ch):
			if is_instance_valid(c_v) and c_v is Fighter and (c_v as Fighter).global_position.distance_to(ch.global_position) < Gadgets.SMOKE_R + 3.0:
				(c_v as Fighter).blind(4.0)
	else:
		Gadgets.fly(host, from, f.global_position + Vector3(0, 1.2, 0), id == "dao_nem")
		Sfx.play("sword_swing", ch.global_position, -12.0)
		if not HandDeed.instant:
			# Dao / tiêu bay tới nơi rồi mới trúng.
			await get_tree().create_timer(maxf(0.05, from.distance_to(f.global_position + Vector3(0, 1.2, 0)) / 40.0), false).timeout
			if not is_instance_valid(f) or not f.alive:
				return
		match id:
			"tieu_ngu":
				f.fall_asleep(Gadgets.SLEEP_TIME)
			"tieu_cuong":
				f.go_berserk(Gadgets.BERSERK_TIME)
			_:
				var unaware := f.state != "combat" and f.max_hp < Gadgets.BOSS_HP
				f.hurt(9999.0 if unaware else Gadgets.KNIFE_DMG, ch, "stealth" if unaware else "sword")


## Huýt sáo (T2): chỉ tên gần nhất trong 18 m, chưa vào trận, đi tới xem.
func _whistle() -> void:
	var ch := character
	if _whistle_cd > 0.0 or mode != Mode.FOOT or ch.ship != null or not ch.level in ["land", "wall"] or not ch.alive or ui_blocked():
		return
	_whistle_cd = 2.0
	if not ch.whistle(_whistle_out):
		_whistle_out()


func _whistle_out() -> void:
	var ch := character
	# Bám dưới mép mà huýt: lính tới đúng mép phía trên.
	var call_at := silent.lure_spot()
	Sfx.play("whistle", ch.global_position, 0.0)
	var best: Fighter = null
	var bd := 18.0
	for c_v in foes_of(ch):
		if not is_instance_valid(c_v) or not (c_v is Fighter):
			continue
		var f := c_v as Fighter
		if f.state != "combat" and f.state != "sleep" and f.ship == null and f.global_position.distance_to(ch.global_position) < bd:
			bd = f.global_position.distance_to(ch.global_position)
			best = f
	if best != null:
		best.lure(call_at)


func on_body_found(seer: Fighter, body: Fighter) -> void:
	for c_v in combatants:
		if not is_instance_valid(c_v) or not (c_v is Fighter):
			continue
		var f := c_v as Fighter
		if f != seer and f.alive and f.team == "enemy" and f.state == "idle" and f.position.distance_to(seer.position) < 14.0:
			f.lure(body.position, true)
	Sfx.play("alert", seer.global_position, -10.0)
	if seer.global_position.distance_to(character.global_position) < 45.0:
		Game.say(tr("Lính phát hiện xác đồng bọn!"))


## Tìm kẻ địch có thể hạ gục lén: chưa vào trận, ở sát và mình đứng phía sau (hoặc nó chưa nghi ngờ).
func _find_stealth_target() -> Fighter:
	var best: Fighter = null
	var bd := 2.3
	for c_v in foes_of(character):
		if not is_instance_valid(c_v):
			continue
		var c: Node = c_v
		if not (c is Fighter):
			continue
		var f := c as Fighter
		if f.state == "combat":
			continue
		var to := character.space_pos() - f.position
		to.y = 0.0
		var d := to.length()
		if d > bd:
			continue
		var behind := f.facing_dir().dot(to.normalized()) < 0.25
		if behind or f.meter < 0.5:
			bd = d
			best = f
	return best


## Đổi loại đạn cho khẩu súng tay: viên đang nằm trong nòng phải lấy ra, nạp lại từ đầu.
func _next_bullet() -> void:
	var k := Bullets.next(Game.gun)
	if k == "":
		Game.say(tr("Không còn loại đạn nào khác cho %s.") % tr(str(Weapons.GUNS[Game.gun].name)).to_lower())
		return
	character.gun_changed()
	character.reload_full = float(Weapons.GUNS[Game.gun].reload) * Economy.reload_mult()
	character.reload_t = character.reload_full
	Game.say(tr("Nạp %s (còn %d viên).") % [tr(str(Bullets.INFO[k].name)).to_lower(), Bullets.count(k)])


## Quanh đây có địch chưa hay biết gì, và chưa ai đang đánh mình: lúc rình được (AT1.3).
func _unaware_near(r: float) -> bool:
	var seen := false
	for c_v: Variant in foes_of(character):
		var f := c_v as Fighter if is_instance_valid(c_v) else null
		if f == null or not f.alive or f.position.distance_to(character.space_pos()) > r:
			continue
		if f.state == "combat":
			return false
		if f.state in ["idle", "patrol", "suspicious"] and f.meter < 0.9:
			seen = true
	return seen


func _add_opt(best: Array, d: float, radius: float, opt: Dictionary) -> void:
	if d < radius and d < float(best[0]):
		best[0] = d
		best[1] = opt


## Hai người đứng sát nhau: lời mời nói chuyện chỉ vào người mình đang quay mặt tới, không phải ai gần hơn vài phân.
## Cộng vào khoảng cách lúc so, không làm hẹp tầm.
func face_cost(at: Vector3) -> float:
	var d := Vector2(at.x - character.global_position.x, at.z - character.global_position.z)
	if d.length() < 0.05:
		return 0.0
	# Đứng yên mà lia máy quay sang người khác cũng là muốn nói với người đó: lấy cả hướng thân lẫn hướng nhìn.
	var f := character.facing_dir()
	var c := character.cam_yaw
	return 0.9 * (1.0 - (Vector2(f.x, f.z) + Vector2(-sin(c), -cos(c))).normalized().dot(d.normalized()))


func _update_foot() -> void:
	_foot_opt = {}
	_stealth_target = null
	_drop_target = null
	_pull = {}
	var ch := character
	if not ch.alive or ch.deed.on:      # tay đang bận mở rương, nhặt đồ...: khỏi mời bấm gì
		hud.set_prompt("")
		return
	if swivel_at >= 0:
		var sw: Swivel = swivels[swivel_at]
		var state := tr("sẵn sàng") if sw.reload_t <= 0.0 else tr("đang nạp %.0f s") % ceilf(sw.reload_t)
		hud.set_prompt(tr("[Chuột trái] Bắn đạn ghém (%s)  ·  [F] Rời súng%s") % [state, "" if in_combat else tr("  ·  [V] vào chiến đấu mới bắn được")])
		return
	if gun_at.x >= 0:
		var gs := player_ship
		var what: String
		if _gun_loaded():
			what = tr("[Chuột trái] Khai hoả (tầm %d m)") % int(_gun_range())
		else:
			var prog := float(gs.gun_prog[gun_at.y]) if int(gs.gun_side[gun_at.y]) == gun_at.x else 0.0
			what = tr("Đang nhồi đạn %d%%") % int(prog * 100.0)
		hud.set_prompt(what + tr("  ·  [F] Rời pháo") + ("" if in_combat else tr("  ·  [V] vào chiến đấu mới bắn được")))
		return
	if stern_at:
		var sstate := tr("sẵn sàng") if player_ship.stern_reload <= 0.0 else tr("đang nạp %.0f s") % ceilf(player_ship.stern_reload)
		hud.set_prompt(tr("[Chuột trái] Bắn pháo đuôi (%s, tầm %d m)  ·  [F] Rời pháo") % [sstate, int(_gun_range())] + ("" if in_combat else tr("  ·  [V] vào chiến đấu mới bắn được")))
		return
	var best: Array = [99.0, {}]
	var si := swivel_near()
	if si >= 0:
		_add_opt(best, 0.4, 2.0, {"type": "swivel", "idx": si, "text": tr("[F] Đứng súng quay")})
	if stern_near():
		_add_opt(best, 0.45, 2.0, {"type": "stern", "text": tr("[F] Đứng pháo đuôi (bắn về sau)")})
	var gn := gun_near()
	if gn.x >= 0:
		# Cộng 0,5 m: cửa, giường, bánh lái ở gần thì được ưu tiên hơn pháo.
		var gd: Vector3 = ch.local - _gun_spot(gn.x, gn.y, 2.1)
		# Tàu nhỏ có khẩu đặt đúng chỗ bước lên khỏi cầu thang hầm, khoảng cách không phân biệt được: đứng sát pháo
		# và quay mặt ra mạn (nhìn khẩu pháo) thì F là đứng pháo, còn lại là xuống hầm.
		var gun_d := Vector2(gd.x, gd.z).length()
		var at_gun := gun_d <= 0.6 and ch.facing_dir().x * signf(_gun_muzzle(gn.x, gn.y).x) > 0.6   # hướng nhìn theo trục tàu
		_add_opt(best, -1.0 if at_gun else gun_d + 0.5, 2.1, {"type": "cannon", "gun": gn, "text": tr("[F] Đứng khẩu pháo (nạp đạn, tự bắn)")})
	if ch.ship == null and ch.level == "land":
		var p := ch.global_position
		_stealth_target = _find_stealth_target()
		if is_instance_valid(_land_island):
			for n: Node3D in _land_island.npcs:
				if halls.inn.keeps(n):
					continue       # chủ quán đứng trong quán: scripts/tavern.gd lo
				var fc := face_cost(n.global_position)
				_add_opt(best, p.distance_to(n.global_position) + fc, 3.2 + fc, {"type": "npc", "npc": n, "text": tr("[F] Nói chuyện với %s") % tr(str(n.get("display_name")))})
			for c: Dictionary in _land_island.chests:
				var cn: Node3D = c["node"]
				if is_instance_valid(cn):
					_add_opt(best, p.distance_to(cn.global_position), 3.6, {"type": "chest", "chest": c, "text": tr("[F] Mở rương")})
			for tw: Dictionary in island_list(_land_island, "towers"):
				_add_opt(best, p.distance_to(tw["base"]), 2.6, {"type": "tower_up", "tower": tw, "text": tr("[F] Leo lên %s") % tr(str(tw.get("name", "tháp quan sát")))})
				_add_opt(best, p.distance_to(tw["top"]), 2.4, {"type": "tower_down", "tower": tw, "text": tr("[F] Leo xuống")})
		if wildlife != null:
			var carc := wildlife.carcass_near(p)
			if carc != null:
				_add_opt(best, 0.5, 2.6, {"type": "skin", "animal": carc, "text": tr("[F] Lột da, xẻ thịt %s") % tr(carc.display_name).to_lower()})
		if at_home_desk():
			_add_opt(best, 0.0, 2.5, {"type": "home", "text": tr("[F] Quản lý căn cứ")})
		var ho_a := Armory.home_option(home_island(), p, open_armory)
		if not ho_a.is_empty():
			_add_opt(best, float(ho_a[0]), float(ho_a[1]), ho_a[2])
		var dd := dig_distance()
		if dd < Treasure.DIG_R:
			_add_opt(best, 0.0, 3.0, {"type": "dig", "text": tr("[F] Đào kho báu") if Charts.has_clue(Charts.hoard_near(p)["id"]) else tr("[F] Đào thử chỗ đất mới xới")})
		elif dd < Treasure.WARM_R:
			hint("warm", tr("Đất quanh đây có chỗ mới xới, cắm cọc đánh dấu. Lại gần đào thử xem."))
		if bottles != null:
			var bo: Dictionary = bottles.call("foot_option", p)
			if not bo.is_empty():
				_add_opt(best, float(bo["dist"]), float(Bottles.FOOT_R), bo)
		for lh: Array in lighthouses.foot_options(p):
			_add_opt(best, float(lh[0]), float(lh[1]), lh[2])
		for ws: Array in waysides.foot_options(p):
			_add_opt(best, float(ws[0]), float(ws[1]), ws[2])
		if inland != null:
			for io: Array in inland.foot_options(p):
				_add_opt(best, float(io[0]), float(io[1]), io[2])
		for ho: Array in halls.foot_options(p):
			_add_opt(best, float(ho[0]), float(ho[1]), ho[2])
		for co: Array in SmugglerCave.foot_options(p):
			_add_opt(best, float(co[0]), float(co[1]), co[2])
		for so: Array in street.foot_options(p):
			_add_opt(best, float(so[0]), float(so[1]), so[2])
		for uo: Array in lurk.foot_options(p):
			_add_opt(best, float(uo[0]), float(uo[1]), uo[2])
		for eo: Array in estate.foot_options(p):
			_add_opt(best, float(eo[0]), float(eo[1]), eo[2])
		var ro := ruins.foot_option(p)
		if not ro.is_empty():
			_add_opt(best, float(ro["dist"]), float(ro["radius"]), ro)
		var fo_ice := frost.foot_option(p)
		if not fo_ice.is_empty():
			_add_opt(best, float(fo_ice["dist"]), float(fo_ice["radius"]), fo_ice)
		var fo_north := north.foot_option(p)
		if not fo_north.is_empty():
			_add_opt(best, float(fo_north["dist"]), float(fo_north["radius"]), fo_north)
		var qo: Variant = quest_event("foot_option", [p])
		if qo is Dictionary and not (qo as Dictionary).is_empty():
			_add_opt(best, float(qo["dist"]), float(qo["radius"]), qo)
		var lo: Dictionary = landing.foot_option(p)
		if not lo.is_empty():
			_add_opt(best, float(lo.dist), float(lo.radius), lo)
		if not _gangway.is_empty():
			var foot_g: Vector3 = player_ship.visual.to_global(_gangway.foot)
			_add_opt(best, p.distance_to(foot_g), 2.2, {"type": "gang_up", "text": tr("[F] Leo thang lên tàu")})
	elif ch.ship == null and ch.level == "wall":
		for wo: Array in halls.homes.wall_options(ch.global_position):      # thang bên hông nhà, cạnh cửa sổ lầu
			_add_opt(best, float(wo[0]), float(wo[1]), wo[2])
	elif ch.ship == null and ch.level == "swim":
		var p2 := ch.global_position
		var lo2: Dictionary = landing.foot_option(p2 + Vector3(0, 1.0, 0))
		if not lo2.is_empty():
			_add_opt(best, float(lo2.dist), float(lo2.radius), lo2)
		var po: Variant = quest_event("swim_option", [p2])      # AF6: kéo lính trên xuồng tuần tra xuống nước
		if po is Dictionary and not (po as Dictionary).is_empty():
			_add_opt(best, float(po["dist"]), float(po["radius"]), po)
		var site := _nearest_site(p2, 20.0)
		if site != null:
			for c: Dictionary in site.get("chests"):
				var cn2: Node3D = c["node"]
				if is_instance_valid(cn2):
					_add_opt(best, (p2 + Vector3(0, 1.0, 0)).distance_to(cn2.global_position), 3.6, {"type": "sea_chest", "chest": c, "site": site, "text": tr("[F] Mở rương")})
			var pearls: Array = site.get("pearls")
			for pr2: Dictionary in pearls.duplicate():
				var pn: Node3D = pr2["node"]
				if is_instance_valid(pn) and (p2 + Vector3(0, 1.0, 0)).distance_to(pn.global_position) < 1.9:
					Game.add_gold(int(pr2["gold"]))
					Game.say(tr("Nhặt được ngọc trai: +%d vàng.") % int(pr2["gold"]))
					Sfx.play("coin")
					pn.queue_free()
					pearls.erase(pr2)
	elif ch.ship != null and ch.level != "climb":
		var s := ch.ship
		var lp := ch.local
		var pr := s.prof
		_stealth_target = _find_stealth_target()
		if ch.level == "deck":
			if s == player_ship:
				if _boarding.is_empty():
					_add_opt(best, lp.distance_to(ShipLayout.helm_pos(pr)), 2.2, {"type": "helm", "text": tr("[F] Cầm lái")})
				if mate_ready() and _boarding.is_empty():
					# Phó đang đứng bánh lái (cách tâm bánh lái 0,1 m) thì lùi sang bên khi mình lại gần, nhưng lúc đi
					# tới thì lời nhắc "Nói chuyện với phó" che mất "Cầm lái" (R2, 15/12). Cộng 0,6 m để bánh lái được ưu tiên.
					_add_opt(best, lp.distance_to(mate_node.position) + 0.6, 2.5, {"type": "mate", "text": tr("[F] Nói chuyện với phó %s") % tr(mate_node.display_name)})
				var ld: Dictionary = landing.deck_option(lp)
				if not ld.is_empty():
					_add_opt(best, float(ld.dist), float(ld.radius), ld)
				if not _gangway.is_empty():
					var gt: Vector3 = _gangway.top
					_add_opt(best, Vector2(lp.x - gt.x, lp.z - gt.z).length(), 2.0, {"type": "gang_down", "text": tr("[F] Xuống thang mạn")})
				var sprit_out: Vector3 = ShipLayout.bowsprit(pr).out
				# Đứng sát gốc xà thì ưu tiên hơn súng quay (0,4) ở mạn gần đó.
				_add_opt(best, Vector2(lp.x - sprit_out.x, lp.z - sprit_out.z).length() * 0.35, 0.35, {"type": "sprit", "text": tr("[F] Bước lên xà mũi")})
				for m: Dictionary in s.mast_list:
					for sd: float in [-1.0, 1.0]:
						_add_opt(best, lp.distance_to(ShipLayout.shroud_foot(pr, m, sd)), 1.7, {"type": "shroud", "mast": m, "side": sd, "text": tr("[F] Leo dây lên chòi quan sát")})
		elif ch.level == "hold" and s == player_ship:
			var room := ShipLayout.room_at(pr, lp)
			if lp.distance_to(s.built.get("bed", Vector3.ZERO)) < 1.9:
				_add_opt(best, 0.0, 2.2, rest.option(s.built.get("bed", Vector3.ZERO), false))
			elif str(room.get("kind", "")) == "kho" and not (int(pr.n) == 1 and _near_cell(s, lp)):
				_add_opt(best, 2.1, 2.2, {"type": "cargo", "text": tr("[F] Kiểm kho")})
			if str(room.get("kind", "")) == "bep":
				var cook := ""
				if int(Game.res.get("thit", 0)) > 0:
					cook = tr("  ·  [X] Nấu thịt (%d thịt, +%d nhuệ khí)") % [Wildlife.cook_meat_need(), int(Wildlife.COOK_GAIN)]
				_add_opt(best, 2.0, 2.2, {"type": "feast", "text": tr("[F] Phát rượu cho anh em (%d rum, +%d nhuệ khí)%s") % [Crew.feast_rum(), int(Crew.FEAST_GAIN), cook]})
			if str(room.get("kind", "")) == "giam" or (int(pr.n) == 1 and _near_cell(s, lp)):
				_add_opt(best, 1.0, 2.2, {"type": "brig", "text": tr("[F] Tù binh (%d/%d)") % [Game.prisoners.size(), Crew.brig_cap(s)]})
		elif ch.level == "top":
			best = [0.0, {"type": "top_down", "text": tr("[F] Leo xuống")}]
		if ch.level == "hold" and s != player_ship and Game.charges > 0 and not s.sinking and PowderKeg.near_powder(pr, lp):
			_add_opt(best, 0.5, 2.0, {"type": "plant_powder", "text": tr("[F] Gài thuốc nổ vào kho thuốc súng (còn %d)") % Game.charges})
		if s != player_ship and not s.sinking:
			# AF6: thùng đã bị lính dập ngòi: châm lại, không tốn thùng mới.
			for k_v: Variant in kegs:
				if is_instance_valid(k_v) and (k_v as PowderKeg).out and (k_v as PowderKeg).ship == s and absf((k_v as PowderKeg).position.y - lp.y) < 1.0:
					_add_opt(best, (k_v as PowderKeg).position.distance_to(lp) - 1.0, 0.8, {"type": "relight", "keg": k_v, "text": tr("[F] Châm lại ngòi")})
		if ch.level == "deck" or ch.level == "hold":
			# Miệng hầm (cả trên tàu địch): nắp luôn đóng, F diễn cảnh đi xuống / đi lên.
			_add_hatch_opt(best, ch, pr)
			# Cửa khoang thuyền trưởng: đứng ở ngưỡng cửa (trong hay ngoài) bấm F mở / đóng.
			for id: String in s.doors:
				if id == "hatch":
					continue
				var dc := ShipLayout.door_center(pr, id)
				var dd2 := lp.distance_to(dc - Vector3(0, 1.0, 0))
				var opened := s.door_wanted(id)
				var what := tr("cửa khoang thuyền trưởng")
				var dop := {"type": "door", "id": id, "text": "[F] %s %s" % [tr("Đóng") if opened else tr("Mở"), what]}
				dop.merge(s.door_grip(id, ch.global_position))
				_add_opt(best, dd2 - 0.3, 1.7, dop)
			if s == player_ship and ShipLayout.in_cabin(pr, lp) and lp.distance_to(s.built.get("cabin_bed", Vector3.ZERO)) < 1.9:
				_add_opt(best, 0.0, 2.2, rest.option(s.built.get("cabin_bed", Vector3.ZERO), true))
			if s == player_ship and _boarding.is_empty():
				var ao := Armory.option(s, lp, open_armory)
				if not ao.is_empty():
					_add_opt(best, float(ao[0]), float(ao[1]), ao[2])
			# Hải đồ trải trên bàn trong phòng thuyền trưởng: đứng sát bàn bấm F mở xem.
			if s == player_ship:
				for ct: Dictionary in s.built.get("chart_tables", []):
					var tp: Vector3 = ct.pos
					if absf(lp.y - tp.y) < 0.8 and (ShipLayout.in_cabin(pr, lp) if bool(ct.cabin) else ch.level == "hold"):
						_add_opt(best, Vector2(lp.x - tp.x, lp.z - tp.z).length() - float(ct.r), 0.85, {"type": "chart", "text": tr("[F] Xem hải đồ")})
	if ch.ship != null and ch.ship != player_ship:
		var pz := PrizeSearch.option(ch)
		if not pz.is_empty():
			_add_opt(best, float(pz["d"]), 1.0, pz)
	_foot_opt = best[1]
	# AH6: rời bánh lái, đứng đâu trên boong cũng bấm F đổ bộ / xuống xuồng săn được, miễn không sát việc nào khác.
	if _foot_opt.is_empty() and ch.level == "deck" and ch.ship == player_ship and not ShipLayout.in_cabin(player_ship.prof, ch.local):
		_foot_opt = deck_anywhere()
	_drop_target = _find_drop_target()
	_pull = silent.find()
	if ui_blocked():
		hud.set_prompt("")
	elif bool(_foot_opt.get("first", false)):
		hud.set_prompt(str(_foot_opt["text"]))      # F làm việc này trước, chuột trái vẫn là hạ gục
	elif not _pull.is_empty():
		hud.set_prompt(str(_pull["text"]))
	elif _drop_target != null:
		hud.set_prompt(tr("[F] hoặc chuột trái: Lao xuống hạ gục"))
	elif _stealth_target != null:
		hud.set_prompt(tr("[F] hoặc chuột trái: Hạ gục"))
	elif ch.level == "climb":
		hud.set_prompt(tr("W / S: leo lên / xuống"))
	elif ch.level == "hull":
		hud.set_prompt(tr("W / S: leo thang  ·  Space: nhảy ra  ·  C: buông tay"))
	elif ch.level == "wall" and _foot_opt.is_empty():
		hud.set_prompt(tr("W A S D: leo  ·  Space + W: bật lên  ·  Space: nhảy ra  ·  C: buông tay"))
	elif _foot_opt.is_empty() and ch.level == "swim" and not nearby_ships(ch.global_position, 8.0).is_empty():
		hud.set_prompt(tr("Bơi tới thang gỗ bên mạn tàu để leo lên"))
	elif ch.level == "mantle":
		hud.set_prompt("")
	elif (_foot_opt.is_empty() or _foot_opt.has("any")) and ch.level == "deck" and ch.ship != null and not ShipLayout.in_cabin(ch.ship.prof, ch.local) \
			and ShipLayout.deck_half_width(ch.ship.prof, ch.local.z) - absf(ch.local.x) < 0.55:
		var rside := signf(ch.local.x) if absf(ch.local.x) > 0.05 else 1.0
		if boarding_partner(ch.ship, rside) != null:
			if BoardBattle.rise(ch.ship, boarding_partner(ch.ship, rside)) > Fighter.CLIMB_DH:
				hud.set_prompt(tr("Hướng ra ngoài + Space: bám mạn tàu bên kia rồi trèo lên"))
			else:
				hud.set_prompt(tr("Hướng ra ngoài + Space: đu dây sang tàu bên kia"))
		elif hauling() and rside == (float(_boarding["side"]) if ch.ship == player_ship else -float(_boarding["side"])):
			hud.set_prompt(tr("Chờ dây kéo hai tàu gần thêm rồi mới đu sang được"))
		else:
			hud.set_prompt(tr("Hướng ra ngoài + Space: nhảy qua lan can") + ("" if _foot_opt.is_empty() else "\n" + str(_foot_opt["text"])))
	elif _foot_opt.is_empty() and ch.wall_ahead():
		hud.set_prompt(tr("Giữ Shift + W (hoặc Space): leo lên"))
		hint("wall", tr("Chỉ leo được chỗ có chỗ bám: thang, vách đá. Giữ Shift và chạy vào; W A S D di chuyển, C buông tay."))
	elif ch.level == "top":
		hud.set_prompt(tr("[F] Leo xuống  ·  [Space] Lao xuống biển"))
	else:
		var lines: Array = [] if _foot_opt.is_empty() else [str(_foot_opt["text"])]
		var note := _ship_note(ch)
		if note != "":
			lines.append(note)
		if not ch.crouching and _unaware_near(16.0):
			lines.append(tr("[C] Cúi rình tới gần  ·  tới sau lưng bấm F: hạ gục"))
		hud.set_prompt("\n".join(lines))


## Việc F của cả con tàu, bấm được ở bất cứ đâu trên boong chính (AH6): đổ bộ lên bãi, xuống xuồng săn cá. {} nếu không có.
func deck_anywhere() -> Dictionary:
	if not _boarding.is_empty() or hunting():
		return {}
	var beach := landing.option()
	if not beach.is_empty():
		return {"type": "dobo", "any": true, "text": tr("[F] Đổ bộ lên %s") % str(beach.name)}
	var zone: Dictionary = hunt.call("can_start") if hunt != null else {}
	if not zone.is_empty():
		return {"type": "hunt", "any": true, "text": tr("[F] Xuống xuồng săn ở %s") % tr(str(zone["name"]))}
	return {}


## Đứng cạnh giường bệnh: ai đang chữa, còn bao lâu. Đứng cạnh khẩu pháo hỏng: sửa tới đâu / vì sao chưa sửa.
func _ship_note(ch: PlayerCharacter) -> String:
	var s := player_ship
	if ch.ship != s or not is_instance_valid(s) or (ch.level != "deck" and ch.level != "hold"):
		return ""
	var lp := ch.local
	var lv := ShipLayout.deck_of(s.prof, lp)
	for cot: Dictionary in Infirmary.cots(s):
		if int(cot.level) == lv and Vector2(lp.x - float(cot.x), lp.z - float(cot.z)).length() < 2.6 and ShipLayout.bay_side(s.prof, lp) >= 0:
			var r := Infirmary.report(s)
			var empty := tr("Trạm xá: %d giường trống") if ShipLayout.amenities(s.prof).cots else tr("Chỗ nằm dưỡng thương: %d chiếu trống")
			return r if r != "" else empty % Infirmary.cots(s).size()
	for side in 2:
		var ms := s._muzzles(side)
		for i in ms.size():
			var m: Vector3 = ms[i]
			if s.gun_broken[side][i] and absf(lp.y - (m.y - 0.6)) < 1.3 and Vector2(lp.x - m.x, lp.z - m.z).length() < 3.8:
				return ShipDamage.gun_note(s)
	return ""


## [F] Xuống hầm (đứng quanh nắp trên boong) / [F] Lên boong (đứng ở chân thang tầng 1).
func _add_hatch_opt(best: Array, ch: PlayerCharacter, pr: Dictionary) -> void:
	var lp := ch.local
	var top := ShipLayout.hatch_pos(pr)
	var dir := signf(float(ShipLayout.stairs(pr)[0].z_bot) - float(ShipLayout.stairs(pr)[0].z_top))
	if ch.level == "deck":
		if absf(lp.y - top.y) > 0.9 or ShipLayout.in_cabin(pr, lp):
			return
		var along := clampf((lp.z - top.z) * dir, 0.0, ShipLayout.HATCH_TOP)
		var d := Vector2(lp.x - top.x, lp.z - top.z - along * dir).length()
		_add_opt(best, d - 0.4, 1.0, {"type": "hatch", "down": true, "text": tr("[F] Xuống hầm")})
	elif ShipLayout.deck_of(pr, lp) == 1:
		var foot := ShipLayout.hold_entry(pr)
		var bot: float = ShipLayout.stairs(pr)[0].z_bot
		var d2 := minf(Vector2(lp.x - foot.x, lp.z - foot.z).length(), Vector2(lp.x - foot.x, lp.z - bot).length())
		_add_opt(best, d2 - 0.4, 1.0, {"type": "hatch", "down": false, "text": tr("[F] Lên boong")})


func _interact() -> void:
	if _dead:
		return
	if swivel_at >= 0:
		leave_swivel()
		return
	if gun_at.x >= 0:
		leave_gun()
		return
	if stern_at:
		leave_stern()
		return
	if mode == Mode.SAIL:
		if _land_opt.get("type", "") != "port" and not landing.option().is_empty():
			landing.open_menu()
		elif not _land_opt.is_empty():
			_do_land(_land_opt)
		elif hunt != null and not hunting():
			var hz: Dictionary = hunt.call("can_start")
			if not hz.is_empty():
				hunt.call("start", hz)
			elif not (hunt.call("blocked_zone") as Dictionary).is_empty():
				Game.say("Tàu nhỏ quá, không chở được xuồng săn.")
		return
	if bool(_foot_opt.get("first", false)) and not character.deed.on:
		_interact_do(_foot_opt)
		return
	if _do_pull():
		return
	if _drop_target != null and is_instance_valid(_drop_target):
		_do_drop()
		return
	if _stealth_target != null and is_instance_valid(_stealth_target):
		character.stealth_kill(_stealth_target)
		return
	if _foot_opt.is_empty() or character.deed.on:
		return
	var opt := _foot_opt
	if str(opt.get("type", "")) in ["npc", "sleep", "chart", "mate", "feast", "skin", "home"] and not HandDeed.instant and character.foe_fighting(5.0):
		Game.say(tr("Địch đang áp sát, lo đánh đã."))
		return
	var g := HandDeed.for_option(self, opt)
	if g.is_empty():
		_interact_do(opt)
	elif g.has("late"):
		character.deed.start(str(g["k"]), g, Callable(), _interact_do.bind(opt))      # làm xong động tác mới tới (việc sau có dáng riêng)
	else:
		character.deed.start(str(g["k"]), g, _interact_do.bind(opt))      # kết quả tính lúc tay chạm vật


## Cúi lục đồ trên tàu vừa chiếm: mất PrizeSearch.DUR giây, bị đánh hay tàu nổ giữa chừng thì thôi.
func _search_prize(o: Dictionary) -> void:
	var ch := character
	var s := ch.ship
	var to: Vector3 = (o["spot"] as Vector3) - ch.local
	if Vector2(to.x, to.z).length() > 0.05:
		ch.yaw = atan2(to.x, to.z)
	ch.armed = false
	ch.work_anim = Human.A_INTERACT
	ch.human.restart(Human.A_INTERACT, 0.15)
	Sfx.play("drawer", ch.global_position, -4.0)
	var hp0 := ch.hp
	await get_tree().create_timer(PrizeSearch.DUR, false).timeout
	if ch.work_anim == Human.A_INTERACT:
		ch.work_anim = ""
	if not is_instance_valid(s) or s.sinking or ch.ship != s or not ch.alive or ch.hp < hp0 - 0.5:
		return
	var text := PrizeSearch.take(s, str(o["key"]), str(o["kind"]))
	if text != "":
		Sfx.play("coins_big", ch.global_position, -4.0)
		Game.say(text)


func _interact_do(opt: Dictionary) -> void:
	_foot_opt = opt
	var ch := character
	match str(_foot_opt["type"]):
		"dobo":
			if _foot_opt.has("any"):
				_land_opt = _compute_land_option()      # trên boong không ai tính lại chỗ thả neo
			landing.open_menu()
		"prize":
			_search_prize(_foot_opt)
		"hunt":
			var hz2: Dictionary = hunt.call("can_start")
			if not hz2.is_empty():
				hunt.call("start", hz2)      # tự ghi chỗ đang đứng để xong thì về lại đúng đó
		"dobo_back":
			landing.row_back()
		"npc":
			var n: Node = _foot_opt["npc"]
			var role := str(n.get("role"))
			var cb := Callable()
			if role == "shipwright":
				cb = func() -> void: hud.open_shop(str(_land_island.def["port"]))
			if role == "guard" and _guard_talk(n):
				return
			if inland != null and inland.on_npc_talk(n):
				return
			if quest_event("on_npc_talk", [n]) == true:
				return
			hud.show_dialogue(str(n.get("display_name")), n.get("lines"), cb)
		"quest":
			quest_event("on_quest_interact", [_foot_opt])
		"wayside":
			waysides.take(_foot_opt["item"])
		"act":
			(_foot_opt["call"] as Callable).call()
		"chest":
			var c: Dictionary = _foot_opt["chest"]
			var g: int = c["gold"]
			Game.add_gold(g)
			Game.chests_opened.append(c["id"])
			quest_event("on_chest_opened", [c["id"]])
			maybe_map_piece(0.35)
			if is_instance_valid(_land_island):
				_land_island.chests.erase(c)      # rương mở nằm lại, không biến mất trước mắt
			Sfx.play("chest_open")
			Sfx.play("coins_big")
			var cargo3 := Economy.loot_cargo("pirate", 1, 0.8)
			Game.say(tr("Rương kho báu: +%s vàng%s.") % [HUD.fmt(g), (", " + cargo3) if cargo3 != "" else ""])
			Game.save_game()
		"tower_up":
			var tw: Dictionary = _foot_opt["tower"]
			ch.start_climb(tw.get("a", tw["base"]), tw.get("b", tw["top"]), "tower", false, tw)
		"tower_down":
			var tw2: Dictionary = _foot_opt["tower"]
			ch.start_climb(tw2.get("a", tw2["base"]), tw2.get("b", tw2["top"]), "tower", true, tw2)
		"helm":
			_enter_sail()
		"gang_down":
			ch.start_climb(_gangway.foot, _gangway.top, "gangway", true)
			ch.climb["u"] = 0.97
		"gang_up":
			ch.call("_attach_ship", player_ship, _gangway.foot, "climb")
			ch.start_climb(_gangway.foot, _gangway.top, "gangway")
		"sleep":
			_sleep(_foot_opt.bed, bool(_foot_opt.cabin))
		"chart":
			hud.toggle_map()
		"hatch":
			cutscene.hatch(ch.ship, bool(_foot_opt["down"]))
		"door":
			var did: String = _foot_opt["id"]
			var sd2 := ch.ship
			sd2.set_door(did, not sd2.door_wanted(did))
			Sfx.play("door_open" if sd2.door_wanted(did) else "door_close", ch.global_position, -4.0)
		"brig":
			hud.open_prisoners()
		"mate":
			open_mates()
		"dig":
			dig_treasure()
		"bottle":
			bottles.call("collect", str(_foot_opt["id"]))
		"ruin":
			ruins.interact(_foot_opt)
		"frost":
			frost.interact(_foot_opt)
		"north":
			north.interact(_foot_opt)
		"home":
			open_home()
		"swivel":
			man_swivel(int(_foot_opt["idx"]))
		"stern":
			man_stern()
		"cannon":
			man_gun(_foot_opt["gun"])
		"plant_powder":
			plant_keg()
		"relight":
			if is_instance_valid(_foot_opt["keg"]):
				relight_keg(_foot_opt["keg"])
		"boat_pull":
			quest_event("pull_down", [_foot_opt])
		"feast":
			feast()
		"skin":
			if is_instance_valid(_foot_opt["animal"]):
				wildlife.loot(_foot_opt["animal"])
		"cargo":
			Sfx.play("chest_open")
			Game.say(tr("Kho hàng: %d / %d chỗ. %s") % [Economy.cargo(), Economy.capacity(), _cargo_list()])
		"sprit":
			ch.start_sprit()
		"shroud":
			var m: Dictionary = _foot_opt["mast"]
			var path := ShipLayout.shroud_path(ch.ship.prof, m, float(_foot_opt["side"]))
			ch.start_climb(path[0], path[1], "mast", false, m)
		"top_down":
			var m2: Dictionary = ch.climb.get("extra", {})
			var sd := signf((ch.climb["b"] as Vector3).x)
			var path2 := ShipLayout.shroud_path(ch.ship.prof, m2, sd if sd != 0.0 else 1.0)
			ch.start_climb(path2[0], path2[1], "mast", true, m2)
		"sea_chest":
			var c3: Dictionary = _foot_opt["chest"]
			var g3: int = c3["gold"]
			Game.add_gold(g3)
			Game.chests_opened.append(c3["id"])
			quest_event("on_chest_opened", [c3["id"]])
			((_foot_opt["site"] as Node).get("chests") as Array).erase(c3)
			Sfx.play("chest_open")
			Sfx.play("coins_big")
			Game.say(tr("Rương dưới đáy biển: +%s vàng.") % HUD.fmt(g3))
			if bool(c3.get("map", false)):
				maybe_map_piece(1.0)
			Game.save_game()


func _update_loot(delta: float) -> void:
	var keep: Array = []
	for l: Dictionary in loot:
		var n: Node3D = l["node"]
		l["ttl"] = float(l["ttl"]) - delta
		var p := n.global_position
		SalvageKit.float_step(n, delta)
		var got := false
		if is_instance_valid(player_ship) and not player_ship.sinking and player_aboard():
			if p.distance_to(player_ship.global_position) < player_ship.half_len + 9.0:
				got = true
				Game.add_gold(int(l["gold"]))
				Sfx.play("coin")
				var cargo := Economy.loot_cargo(str(l.get("faction", "pirate")), int(l.get("tier", 0)), Economy.CRATE_CARGO)
				Game.say(tr("Vớt được hàng: +%s vàng%s.") % [HUD.fmt(int(l["gold"])), (", " + cargo) if cargo != "" else ""])
				Game.save_game()
		if got or float(l["ttl"]) <= 0.0:
			n.queue_free()
		else:
			keep.append(l)
	loot = keep


func _update_enemies(delta: float) -> void:
	var origin := focus_position()
	var keep: Array = []
	for e_v in enemies:
		if not is_instance_valid(e_v):
			continue
		var e: Ship = e_v
		if not is_instance_valid(e):
			continue
		if e.global_position.distance_to(origin) > 2700.0 and not e.sinking and not e.boarded and not e.has_meta("general") and not e.has_meta("legend"):
			e.queue_free()
			continue
		keep.append(e)
	enemies = keep
	_spawn_t -= delta
	if _spawn_t <= 0.0 and enemies.size() + _spawn_queue.size() < MAX_ENEMIES:
		_spawn_t = SPAWN_EVERY
		_spawn_soon(true)
	_pump_spawns()


## Đặt camera lái ngay sau đuôi tàu (sau khi đổi tàu, đi nhanh, cầm lái lại): đặt đủ cả biến theo dõi,
## không thì camera lắc qua rồi lắc về.
func _snap_cam_heading() -> void:
	if not is_instance_valid(player_ship):
		return
	cam_yaw = player_ship.rotation.y
	_prev_heading = cam_yaw
	_follow_heading = cam_yaw


var _aim_lean := 0.0             # 0..1: ngắm tay sát mạn thì camera chồm qua lan can phía đó
var _aim_lean_dir := Vector3.ZERO


## Ngắm tay vào chỗ gần (AH1): thân tàu lớn che mất tàu nhỏ áp sát, nên dời điểm nhìn ra ngoài mạn đang ngắm.
func _aim_lean_offset(dt: float) -> Vector3:
	var s := player_ship
	var want := 0.0
	if _aim_point != null and _aim_side != 2:
		var sd := s.right() * (-1.0 if _aim_side == 0 else 1.0)
		var out := ((_aim_point as Vector3) - s.global_position).dot(sd) - s.half_beam
		want = 1.0 - smoothstep(14.0, 60.0, out)
		_aim_lean_dir = _aim_lean_dir.slerp(sd, 1.0 - exp(-8.0 * dt)).normalized() if _aim_lean_dir.dot(sd) > 0.0 else sd
	_aim_lean = lerpf(_aim_lean, want, 1.0 - exp(-4.0 * dt))
	if _aim_lean < 0.002:
		return Vector3.ZERO
	return (_aim_lean_dir * (s.half_beam + 11.0) + Vector3.DOWN * float(s.spec["freeboard"]) * 0.6) * _aim_lean


func _update_camera() -> void:
	if mode != Mode.SAIL or not is_instance_valid(player_ship) or hunting():
		return
	var ps := player_ship
	var dt := get_process_delta_time()
	# Camera đi sau mũi tàu một nhịp: thấy được thân tàu đang quay.
	if absf(wrapf(ps.rotation.y - _follow_heading, -PI, PI)) > 1.2:
		_follow_heading = ps.rotation.y
		_prev_heading = ps.rotation.y
	_follow_heading = lerp_angle(_follow_heading, ps.rotation.y, 1.0 - exp(-2.6 * dt))
	cam_yaw += wrapf(_follow_heading - _prev_heading, -PI, PI)
	_prev_heading = _follow_heading
	_wide_k = move_toward(_wide_k, 1.0 if cam_wide != 0 else 0.0, dt / 1.6)
	var e := smoothstep(0.0, 1.0, _wide_k)
	var target := ps.global_position + Vector3(0, float(ps.spec["freeboard"]) + 5.0 - e * 1.5, 0)
	# Kiểu AC4: camera lùi dần theo nấc buồm (neo / hạ buồm sát tàu nhất, căng hết thì xa nhất).
	var by_sail: float = 0.0 if ps.anchored else float(ps.sail_level)
	_sail_zoom = move_toward(_sail_zoom, 0.84 + 0.12 * by_sail, dt * 0.12)
	target += _aim_lean_offset(dt)
	var dist := cam_dist * _sail_zoom * (1.0 - 0.25 * e)   # bấm quá nấc buồm: kéo góc nhìn lại gần
	var off := Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)) * dist
	var pos := target + off
	pos.y = maxf(pos.y, Waves.height(pos.x, pos.z) + 1.5)
	# Không chui qua đảo, công trình trên bờ: vướng thì kéo camera lại ngay, qua rồi giãn ra từ từ.
	var reach := target.distance_to(pos)
	var clear := CamGuard.clear_len(self, target, pos, 0.8, false) / reach
	_sail_clear = minf(clear, lerpf(_sail_clear, clear, 1.0 - exp(-3.0 * dt)))
	pos = target.lerp(pos, _sail_clear)
	ship_cam.global_position = pos
	ship_cam.look_at(target)
	ship_cam.fov = 60.0 - 4.0 * e
	if spying:
		# Đứng trên cao, nhìn ra chân trời theo hướng camera đang quay.
		var look := Vector3(-sin(cam_yaw), -clampf(cam_pitch * 0.06, 0.0, 0.08), -cos(cam_yaw))
		# Điểm nhìn đưa ra khỏi thân tàu theo hướng soi, khỏi bị cột buồm của mình chắn.
		var eye := ps.global_position + Vector3(look.x, 0, look.z).normalized() * (ps.half_len + 4.0) + Vector3(0, float(ps.spec["freeboard"]) + 14.0, 0)
		ship_cam.global_position = eye
		ship_cam.look_at(eye + look * 100.0)
		ship_cam.fov = 13.0
	if _cam_pin != null:
		ship_cam.global_transform = _cam_pin
	FX.apply_shake(ship_cam)


# ---------- Bắn pháo ----------

var batteries: Array = []       # AE7: PortBattery ở mỗi cảng (scripts/port_battery.gd)


func _build_batteries() -> void:
	for isl: Island in islands:
		if isl.has_port and not isl.deferred:
			batteries.append(PortBattery.create(self, isl))


## Bước dựng của đảo lớn có cảng (scripts/big_isle.gd).
func add_port_battery(isl: Island) -> void:
	batteries.append(PortBattery.create(self, isl))


## AF5: một đảo lớn (scripts/big_isle.gd) vừa dựng xong nhà cửa (tàu tới gần): nối nó vào các hệ vốn chỉ quét
## đảo một lần lúc vào game (đám đông, pháo cảng, đèn đêm, đèn hải đăng, người nhìn theo nhân vật).
func big_isle_built(isl: Island) -> void:
	if halls != null:
		halls.add_isle(isl)
	if isl.has_port or not isl.walk_pts.is_empty():
		var cr := Crowd.new()
		cr.name = "Crowd_" + str(isl.def.get("id", isl.name))
		add_child(cr)
		cr.paced = isl is BigIsle and not (isl as BigIsle).rushing
		cr.setup(self, isl)
		crowds.append(cr)
	if character != null:
		for n: Node in isl.npcs:
			n.set("look_target", character)
	if daynight != null and daynight.has_method("collect_isle"):
		daynight.call("collect_isle", isl)
	if lighthouses != null:
		lighthouses.light_up("hd_" + str(isl.def["id"]))
	if _here_island == isl:
		_spawn_island_fighters(isl)


## Dựng pháo đài cho mọi đảo có fort_site (do island.gd cung cấp; đảo khác trả {} hoặc không có).
func _build_forts() -> void:
	for isl: Island in islands:
		var site: Variant = isl.get("fort_site")
		if site is Dictionary and not (site as Dictionary).is_empty():
			add_fort(isl, site, "fort_" + str(isl.def["id"]), "Pháo đài %s" % str(isl.def["name"]).replace("Đảo ", ""))  # no-tr: tên gốc tiếng Việt, hiển thị qua Fort.title()


func add_fort(isl: Island, site: Dictionary, id: String, name_: String) -> Fort:
	var f := Fort.new()
	add_child(f)
	f.setup(self, isl, site, id, name_)
	forts.append(f)
	return f


## Như add_fort nhưng trả về các bước dựng (đảo lớn dựng dần); dựng xong mới vào danh sách và chạy.
func fort_steps(isl: Island, site: Dictionary, id: String, name_: String) -> Array:
	var f := Fort.new()
	f.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(f)
	var out := f.setup_steps(self, isl, site, id, name_)
	out.append(func() -> void:
		f.process_mode = Node.PROCESS_MODE_INHERIT
		forts.append(f))
	return out


## Tháp pháo còn đứng gần nhất trong góc mạn `sd` (để pháo mạn tự ngắm), hoặc null.
func _fort_target(sd: Vector3, max_d: float) -> Variant:
	var s := player_ship
	var best: Variant = null
	var bd := max_d
	for f: Fort in forts:
		if not f.is_hostile():
			continue
		for t_v in f.towers:
			var t: Fort.Tower = t_v
			if not t.alive:
				continue
			var to := t.global_position - s.global_position
			to.y = 0.0
			var d := to.length()
			if d < bd and d > 1.0 and (to / d).dot(sd) > 0.70:
				bd = d
				best = t.global_position + Vector3(0, 6.0, 0)
	return best


func _find_target(side: int) -> Variant:
	var s := player_ship
	var sd := s.right() * (-1.0 if side == 0 else 1.0)
	var best: Ship = null
	var best_d := 320.0
	for e_v in enemies:
		if not is_instance_valid(e_v):
			continue
		if not is_instance_valid(e_v) or not (e_v as Ship).is_target():
			continue
		var e: Ship = e_v
		var to := e.global_position - s.global_position
		to.y = 0.0
		var d := to.length()
		if d > best_d or d < 1.0:
			continue
		if not GunLay.bears(s, sd, e.global_position, 0.70):
			continue
		best = e
		best_d = d
	if best == null:
		return _fort_target(sd, 420.0)
	return GunLay.hull(best, best.global_position + best.velocity * (best_d / Game.BALL_SPEED))


## Ngắm pháo bằng tay (giữ chuột phải khi cầm lái): hướng theo camera, tầm xa theo độ cao camera,
## vẽ đường bay của đạn và vòng điểm rơi.
var _aim_point: Variant = null
var _aim_side := 1
var _aim_mesh: MeshInstance3D
const HEAVY_FAR := 185.0         # đạn nặng bay ngắn (Ship.HEAVY_LIFE)


## Giữa hai miệng pháo đuôi (toàn cục).
func _stern_mid() -> Vector3:
	var ms := _stern_muzzles()
	return player_ship.visual.to_global(((ms[0] as Vector3) + (ms[1] as Vector3)) * 0.5)


func _update_cannon_aim() -> void:
	var s := player_ship
	var on := Input.is_action_pressed("aim") and is_instance_valid(s) and not s.sinking and not s.boarded and not ui_blocked()
	if _aim_mesh == null:
		_aim_mesh = MeshInstance3D.new()
		_aim_mesh.mesh = ImmediateMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.85, 0.3, 0.9)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_aim_mesh.material_override = m
		_aim_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_aim_mesh)
	var im := _aim_mesh.mesh as ImmediateMesh
	im.clear_surfaces()
	if not on:
		_aim_point = null
		return
	_aim_side = 2 if _camera_looks_aft() else _camera_side()
	var sd := s.right() * (-1.0 if _aim_side == 0 else 1.0)
	if _aim_side == 2:
		sd = -s.forward()
	sd.y = 0.0
	sd = sd.normalized()
	var look := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var arc := Ship.STERN_ARC if _aim_side == 2 else 0.5
	var ang := clampf(sd.signed_angle_to(look, Vector3.UP), -arc, arc)
	var dir := sd.rotated(Vector3.UP, ang)
	# Camera càng thấp thì bắn càng xa, càng cao thì càng gần, tới sát mạn (scripts/gun_lay.gd).
	var down := GunLay.END_DOWN if _aim_side == 2 else GunLay.MAX_DOWN
	var o := _stern_mid() if _aim_side == 2 else s.visual.to_global(GunLay.battery(s, _aim_side))
	var range_ := GunLay.helm_range(cam_pitch, GunLay.near(o.y, down))
	if s.ammo == "heavy" and _aim_side != 2:
		range_ = minf(range_, HEAVY_FAR)
	var elev := GunLay.elev(range_, -o.y, down)
	var near := range_ < 90.0
	var pts := GunLay.path(o, dir, elev, GunLay.life(s) if _aim_side != 2 else 7.0, 0.015 if near else 0.06)
	var land: Vector3 = pts[pts.size() - 1] + Vector3.UP * 0.2
	# Vẽ thành dải băng rộng (nhìn rõ từ xa), nét đứt.
	var perp := Vector3(-dir.z, 0, dir.x) * (0.2 if near else 0.35)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, pts.size() - 1, 2):
		var q0: Vector3 = pts[i]
		var q1: Vector3 = pts[i + 1]
		for vtx: Vector3 in [q0 - perp, q0 + perp, q1 + perp, q0 - perp, q1 + perp, q1 - perp]:
			im.surface_add_vertex(vtx)
	var ro := clampf(range_ * 0.08, 2.2, 6.4)
	for i in 32:
		var a0 := TAU * i / 32.0
		var a1 := TAU * (i + 1) / 32.0
		var r0 := Vector3(cos(a0), 0, sin(a0))
		var r1 := Vector3(cos(a1), 0, sin(a1))
		for vtx: Vector3 in [land + r0 * ro * 0.85, land + r0 * ro, land + r1 * ro, land + r0 * ro * 0.85, land + r1 * ro, land + r1 * ro * 0.85]:
			im.surface_add_vertex(vtx)
	im.surface_end()
	_aim_point = land - Vector3.UP * 0.2      # giữ độ cao mặt sóng chỗ đó: đạn đi đúng qua tâm vòng, không rơi hụt trước ngọn sóng


func _player_fire(side: int) -> void:
	var s := player_ship
	if not is_instance_valid(s) or s.boarded or not _can_shoot():
		return
	_last_fire_ms = Time.get_ticks_msec()
	if not _ammo_ok() or not s.can_fire(side):
		return
	Sfx.shout("fire_right" if side == 1 else "fire_left", 3.0)
	if _aim_point != null and side == _aim_side:
		s.fire(side, _aim_point, 0.7)
	else:
		s.fire(side, _find_target(side), 1.0)


## Camera đang nhìn về phía mũi tàu (thì chuột trái bắn súng bắn đuổi thay vì pháo mạn).
func _camera_looks_forward() -> bool:
	var look := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	return look.dot(player_ship.forward()) > 0.77


## Nhìn thẳng về phía đuôi trên tàu có pháo đuôi (chuột trái bắn pháo đuôi).
func _camera_looks_aft() -> bool:
	if _stern_muzzles().is_empty():
		return false
	var look := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	return look.dot(player_ship.forward()) < -0.77


func _fire_stern() -> void:
	var s := player_ship
	if not is_instance_valid(s) or s.boarded or not _can_shoot() or not _ammo_ok("round"):
		return
	_last_fire_ms = Time.get_ticks_msec()
	var aim: Variant = _aim_point if _aim_side == 2 else null
	if aim == null:
		var t := _nearest_hostile(320.0, -s.forward())
		if t != null:
			aim = GunLay.hull(t, t.global_position + t.velocity * (t.global_position.distance_to(s.global_position) / Game.BALL_SPEED))
	if s.fire_stern(aim):
		Sfx.shout("fire_chase", 3.0)


## Mục tiêu để pháo tự ngắm: kẻ địch (_is_foe) gần nhất. Có dir (mũi / đuôi) thì chỉ xét góc nón hẹp quanh hướng đó, và
## không có địch thì lấy tàu đang bị chĩa vào. AF6: trước đây lấy tàu gần nhất bất kể là ai: pháo cối bắn không ngắm rơi
## trúng tàu buôn, tàu tuần tra đi ngang.
func _nearest_hostile(max_d: float, dir := Vector3.ZERO) -> Ship:
	var s := player_ship
	var best: Ship = null
	var bd := max_d
	var best_foe := false
	for e_v in enemies:
		if not is_instance_valid(e_v):
			continue
		var e: Ship = e_v
		if not e.is_target() or e.boarded:
			continue
		var to := e.global_position - s.global_position
		to.y = 0.0
		var d := to.length()
		var foe := _is_foe(e)
		if d > max_d or d < 1.0 or (best_foe and not foe) or (d > bd and foe == best_foe):
			continue
		if dir == Vector3.ZERO and not foe or dir != Vector3.ZERO and (to / d).dot(dir) < 0.85:
			continue
		best = e
		bd = d
		best_foe = foe
	return best


## Tàu nhỏ không có súng đuổi ở mũi (AE2). Save cũ đã mua nâng cấp trên tàu nhỏ thì vẫn giữ súng đã trả tiền.
func has_bow_guns() -> bool:
	return is_instance_valid(player_ship) and bool(ShipLayout.amenities(player_ship.prof).bow_guns)


func _fire_chase() -> void:
	var s := player_ship
	if not is_instance_valid(s) or s.boarded or not has_bow_guns() or not _can_shoot() or not _ammo_ok("round"):
		return
	var aim: Variant = _aim_point
	if aim == null:
		var t := _nearest_hostile(320.0, s.forward())
		if t != null:
			aim = GunLay.hull(t, t.global_position + t.velocity * (t.global_position.distance_to(s.global_position) / Game.BALL_SPEED))
	if s.fire_chase(aim, 1.0 + 0.3 * Economy.level("ship", "duoi")):
		Sfx.play("cannon", s.global_position, 2.0)
		Sfx.shout("fire_chase", 3.0)


func _fire_mortar() -> void:
	var s := player_ship
	if not is_instance_valid(s) or s.boarded or s.sinking:
		return
	if not _can_shoot():
		return
	var lv := Economy.level("ship", "coi")
	if lv < 1:
		Game.say(tr("Chưa có pháo cối. Nâng cấp ở xưởng tàu (Chợ · nâng cấp)."))
		return
	if s.mortar_reload > 0.0:
		Game.say(tr("Pháo cối đang nạp: %d giây.") % int(ceil(s.mortar_reload)))
		return
	if not _ammo_ok("bomb"):
		return
	var target: Variant = _aim_point
	if target == null:
		var t := _nearest_hostile(520.0)
		if t == null:
			Game.say(tr("Không có mục tiêu trong tầm pháo cối (giữ chuột phải để tự ngắm)."))
			return
		target = t.global_position + t.velocity * 4.0
	s.fire_mortar(target, lv + 1)
	Sfx.shout("mortar", 3.0)


func _camera_side() -> int:
	var look := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	return 1 if look.dot(player_ship.right()) > 0.0 else 0


# ---------- Cửa hàng ----------

## Xưởng có làm được việc trên tàu lúc này không: "" nếu được, không thì lý do (tàu đang đánh nhau ngoài khơi khi
## thuyền trưởng ở trên bờ, hoặc tàu bỏ ở nơi khác).
func yard_block() -> String:
	if not is_instance_valid(player_ship) or mode != Mode.FOOT:
		return ""
	if ship_guard.state != ShipGuard.IDLE:
		return tr("Tàu của bạn đang đánh nhau, xưởng không làm gì được. Đợi tàu về đã.")
	if is_instance_valid(_land_island) and _land_island.has_port and player_ship.global_position.distance_to(_land_island.pier_end) > 500.0:
		return tr("Tàu của bạn không ở cảng này, xưởng không làm gì được.")
	return ""


func shop_buy(id: String) -> void:
	var no := yard_block()
	if no != "":
		Game.say(no)
		return
	var was_owned: bool = Game.owned.has(id)
	var err := Game.buy_or_switch(id)
	if err != "":
		Game.say(tr(err))
		return
	Sfx.play("coin")
	var xf := _land_island.mooring if is_instance_valid(_land_island) and _land_island.has_port else player_ship.global_transform
	_spawn_player_ship(xf)
	# Đang ở cảng: tàu mới neo đúng chỗ theo cỡ của nó, tàu cao thì thả thang.
	if is_instance_valid(_land_island) and _land_island.has_port and mode == Mode.FOOT:
		player_ship.global_transform = mooring_for(_land_island, player_ship)
		player_ship.anchored = true
		if float(player_ship.prof.F) >= GANGWAY_MIN_F:
			_drop_gangway(_land_island, signf(player_ship.to_local(_land_island.pier_end).x))
	var nm := tr(str(Game.current_spec()["name"]))
	Game.say((tr("Đã chuyển sang %s.") if was_owned else tr("Chúc mừng! %s giờ là của bạn.")) % nm)
	hud.refresh_shop()


func shop_repair() -> void:
	var no := yard_block()
	if no != "":
		Game.say(no)
		return
	var s := player_ship
	var cost := ShipDamage.port_cost(s)
	if cost <= 0 or Game.gold < cost:
		return
	Game.add_gold(-cost)
	s.repair_full()
	Game.hp_frac = 1.0
	Game.save_game()
	Sfx.play("coin")
	Game.say(tr("Tàu đã được sửa xong."))
	hud.refresh_shop()


func quit_to_menu() -> void:
	if is_instance_valid(player_ship):
		Game.hp_frac = clampf(player_ship.hp / player_ship.max_hp, 0.05, 1.0)
	Game.save_game()
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://menu.tscn")


## Cảng gần người chơi nhất (theo bến đậu). Ghi vào save mỗi lần lưu.
func nearest_port() -> int:
	var best := -1
	var bd := INF
	var p := focus_position()
	for i in islands.size():
		var isl: Island = islands[i]
		if isl.has_port and p.distance_to(isl.mooring.origin) < bd:
			bd = p.distance_to(isl.mooring.origin)
			best = i
	return best


func quit_game() -> void:
	if is_instance_valid(player_ship):
		Game.hp_frac = clampf(player_ship.hp / player_ship.max_hp, 0.05, 1.0)
	Game.save_game()
	Engine.time_scale = 1.0
	get_tree().quit()


# ---------- Phím, chuột ----------

func _unhandled_input(event: InputEvent) -> void:
	# Các cảnh cắt của chuyến săn nuốt mọi phím (Esc chỉ bỏ qua cảnh, không mở bảng tạm dừng).
	if hunting() and bool(hunt.call("in_scene")) and hud.modal == "" and not _dead:
		hunt.call("handle_input", event)
		return
	if hunting() and hud.modal == "" and not _dead and not event.is_action_pressed("pause") and not event.is_action_pressed("map"):
		if bool(hunt.call("handle_input", event)):
			return
	if event is InputEventMouseMotion and hud.modal == "" and not _dead:
		var mm := event as InputEventMouseMotion
		if mode == Mode.FOOT:
			character.look(mm.relative.x, mm.relative.y)
		else:
			var ls: Vector2 = Settings.look_scale()
			cam_yaw -= mm.relative.x * 0.004 * ls.x
			cam_pitch = clampf(cam_pitch + mm.relative.y * 0.003 * ls.y, 0.02, 1.25)
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if hud.modal == "dialogue" and mb.button_index == MOUSE_BUTTON_LEFT:
			hud.advance_dialogue()
		elif hud.modal == "" and not _dead:
			if mode == Mode.SAIL:
				if mb.button_index == MOUSE_BUTTON_LEFT:
					if _camera_looks_forward() and has_bow_guns():
						_fire_chase()
					elif _camera_looks_aft():
						_fire_stern()
					else:
						_player_fire(_camera_side())
				elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
					cam_dist = maxf(18.0, cam_dist * 0.9)
				elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					cam_dist = minf(280.0, cam_dist * 1.1)
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				_foot_attack()
		return
	if event.is_action_pressed("pause"):
		if hud.modal != "":
			hud.close_modal()
		elif hud.help_open():
			hud.set_help(false)
		else:
			hud.open_pause()
	elif event.is_action_pressed("interact") or (event.is_action_pressed("jump") and hud.modal == "dialogue"):
		if hud.modal == "dialogue":
			hud.advance_dialogue()
		elif hud.modal == "":
			_interact()
	elif event.is_action_pressed("map"):
		hud.toggle_map()
	elif event.is_action_pressed("help") and hud.modal == "":
		hud.toggle_help()
	elif event.is_action_pressed("mates") and not _dead and not hunting() and (hud.modal == "" or hud.modal == "mates"):
		if hud.modal == "mates":
			hud.close_modal()
		else:
			open_mates()
	elif event.is_action_pressed("combat") and hud.modal == "" and not _dead and not hunting() and (mode == Mode.SAIL or character.ship == player_ship):
		toggle_combat()
	elif hud.modal == "" and not _dead and mode == Mode.FOOT and (event.is_action_pressed("weapon_melee") or event.is_action_pressed("weapon_gun")):
		draw_weapon(event.is_action_pressed("weapon_gun"))
	elif hud.modal == "" and not _dead and mode == Mode.FOOT and event.is_action_pressed("blade") and gun_at.x < 0 and not stern_at and swivel_at < 0:
		character.toggle_blade()
	elif hud.modal == "" and not _dead and mode == Mode.FOOT and event.is_action_pressed("heal"):
		var why := character.use_heal()
		if why.strip_edges() != "":
			Game.say(tr(why))
	elif hud.modal == "" and not _dead and mode == Mode.FOOT and event.is_action_pressed("tool_next"):
		cycle_tool()
	elif hud.modal == "" and not _dead and mode == Mode.FOOT and event.is_action_pressed("tool_use"):
		use_tool()
	elif hud.modal == "" and not _dead and mode == Mode.FOOT and event.is_action_pressed("whistle"):
		_whistle()
	elif hud.modal == "" and not _dead and mode == Mode.FOOT and event.is_action_pressed("plant"):
		_plant_by_hand()
	elif hud.modal == "" and not _dead and mode == Mode.FOOT and gun_at.x >= 0 and event.is_action_pressed("ammo"):
		cycle_ammo()      # đang đứng pháo: X đổi loại đạn như lúc cầm lái (không ăn thịt giữa lúc nhồi đạn)
	elif hud.modal == "" and not _dead and mode == Mode.FOOT and event.is_action_pressed("ammo") and (character.aiming or character.human.weapon == "pistol"):
		_next_bullet()    # đang cầm súng tay: X đổi loại đạn
	elif hud.modal == "" and not _dead and mode == Mode.FOOT and event.is_action_pressed("eat") and wildlife != null:
		use_meat()
	elif hud.modal == "" and not _dead and mode == Mode.SAIL:
		if event.is_action_pressed("leave_helm") and is_instance_valid(player_ship) and not player_ship.sinking:
			_enter_deck(ShipLayout.helm_pos(player_ship.prof) + Vector3(0.9, 0, 0.3), 0.0)
			if not hint("deck", tr("Trên boong: F ở bánh lái để cầm lái lại, F ở miệng hầm xuống khoang, ra lan can hướng ra ngoài + Space để nhảy xuống biển.")):
				Game.say(tr("Rời bánh lái. Địch còn gần: thuyền phó lái và cho pháo bắn. F cạnh pháo để tự nạp, tự bắn.") if _threats_near(COMBAT_ENTER_R) else tr("Rời bánh lái. Tàu giữ nguyên buồm."))
		elif event.is_action_pressed("mortar"):
			_fire_mortar()
		elif event.is_action_pressed("ammo"):
			cycle_ammo()
		elif event.is_action_pressed("barrel"):
			drop_barrel()
		elif event.is_action_pressed("board") and _board_opt != null:
			_start_boarding(_board_opt, true)


func _foot_attack() -> void:
	if stern_at:
		stern_fire()
		return
	if swivel_at >= 0:
		swivel_fire()
		return
	if gun_at.x >= 0:
		gun_fire()
		return
	var ch := character
	if ch.aiming:
		ch.trigger()
	elif _do_pull():
		pass
	elif _drop_target != null and is_instance_valid(_drop_target):
		_do_drop()
	elif _stealth_target != null and is_instance_valid(_stealth_target):
		ch.stealth_kill(_stealth_target)
	else:
		ch.slash()


# ---------- Kịch bản kiểm thử (chỉ chạy khi đặt biến môi trường GM_SCENE) ----------

func _shot(suffix := "") -> void:
	var path := OS.get_environment("GM_SHOT")
	if path == "":
		return
	if suffix != "":
		path = path.replace(".png", "_" + suffix + ".png")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)


## Đường đi trên tàu (loang bằng chính hàm đi bộ) tới điểm đầu tiên thoả done.
func _ship_path(from: Vector3, done: Callable) -> Array:
	var p := player_ship.prof
	var hold_ob: Array = player_ship.built.get("obstacles_hold", [])
	var key := func(v: Vector3) -> Vector3i: return Vector3i(roundi(v.x / 0.25), roundi(v.y / 0.35), roundi(v.z / 0.25))
	var parent := {key.call(from): null}
	var queue: Array = [from]
	var head := 0
	while head < queue.size():
		var at: Vector3 = queue[head]
		head += 1
		if done.call(at):
			var path: Array = []
			var cur: Variant = at
			while cur != null:
				path.push_front(cur)
				cur = parent[key.call(cur)]
			return path
		for d: Vector2 in [Vector2(0.25, 0), Vector2(-0.25, 0), Vector2(0, 0.25), Vector2(0, -0.25)]:
			var to := ShipLayout.walk(p, player_ship.obstacles, hold_ob, at, d, true)
			# Đường thử đi giữa bậc thang, không men theo mép (người thật cũng đi giữa).
			var st := ShipLayout.stair_at(p, to)
			if not st.is_empty() and absf(to.x - (float(st.x0) + float(st.x1)) * 0.5) > 0.3:
				continue
			if st.is_empty() and _hugs_stair(p, to):
				continue
			if not parent.has(key.call(to)):
				parent[key.call(to)] = at
				queue.append(to)
	return []


## Sát hông cầu thang (ngoài ô thang nhưng chưa đầy 25 cm).
func _hugs_stair(p: Dictionary, v: Vector3) -> bool:
	for st: Dictionary in ShipLayout.stairs(p):
		if v.z > minf(st.z_top, st.z_bot) - 0.2 and v.z < maxf(st.z_top, st.z_bot) + 0.2 \
				and v.x > float(st.x0) - 0.25 and v.x < float(st.x1) + 0.25 \
				and (v.x < float(st.x0) or v.x > float(st.x1)) \
				and v.y > ShipLayout.level_y(p, int(st.i)) - 0.5 and v.y < ShipLayout.level_y(p, int(st.i)) + ShipLayout.DECK_H + 0.5:
			return true
	return false


## Kịch bản "mortarshow": nâng cấp pháo cối phải hiện ra trên boong, không chắn lối, đạn bay ra từ miệng cối.
func _test_mortarshow() -> void:
	var mbad: Array = []
	var mok := func(c: bool, what: String) -> void:
		print("MORTARSHOW ", what, " = ", c)
		if not c:
			mbad.append(what)
	var count := func() -> int: return (player_ship.get("mortars") as Array).size() if player_ship.get("mortars") != null else 0
	_test_ship()
	player_ship.global_position = Vector3(600, 0, -300)
	await _wait(0.5)
	var id := Game.current
	Game.upgrades.erase("coi")
	refresh_player_ship()
	await _wait(0.3)
	mok.call(count.call() == int(player_ship.spec.get("mortar", 0)), "chua_mua_khong_co")      # tàu súng cối có sẵn khẩu của nó
	# Đường đi trên boong trước khi có cối: chỗ nào tới được thì mua cối rồi vẫn phải tới được.
	var before: Array = _mortar_routes()
	Game.add_gold(99999)
	for r: String in Economy.RES_ORDER:
		Game.res[r] = 999
	var err := Economy.buy_upgrade("ship", "coi")
	refresh_player_ship()
	await _wait(0.5)
	mok.call(err == "" and count.call() == 1, "mua_cap1_hien_ngay")
	# Tàu khác không có; đổi về (dựng lại như lúc nạp game) thì vẫn còn.
	var other := "bao_tap" if id != "bao_tap" else "en_bien"
	Game.current = other
	_spawn_player_ship(player_ship.global_transform)
	mok.call(count.call() == 0, "tau_khac_khong_co")
	Game.current = id
	_spawn_player_ship(player_ship.global_transform)
	await _wait(0.3)
	mok.call(count.call() >= 1 and int((Game.ship_upgrades.get(id, {}) as Dictionary).get("coi", 0)) == 1 + int(player_ship.spec.get("mortar", 0)), "dung_lai_van_con")
	Economy.buy_upgrade("ship", "coi")
	Economy.buy_upgrade("ship", "coi")
	refresh_player_ship()
	await _wait(0.5)
	# Tàu nhỏ chật không đặt nổi hai khẩu mà vẫn chừa lối thì một khẩu cũng được (đạn vẫn đủ số).
	mok.call(count.call() == 2 or (count.call() == 1 and float(player_ship.prof.L) < 30.0), "cap3_hai_khau")
	if count.call() == 0:
		print("MORTARSHOW FAIL ", mbad)
		return
	var s := player_ship
	var p := s.prof
	var mortars: Array = s.get("mortars")
	var shown := true
	var clear := true
	for m: Node3D in mortars:
		var at := m.position
		print("MORTARSHOW cối ở ", at, " t=", snappedf(ShipLayout.t_of(p, at.z), 0.01), " half=", snappedf(ShipLayout.deck_half_width(p, at.z), 0.01))  # no-tr
		shown = shown and m.is_visible_in_tree() and absf(at.y - ShipLayout.floor_y(p, at.x, at.z)) < 0.05 and not ShipLayout.in_hole(p, at.x, at.z)
		shown = shown and not m.find_children("*", "MeshInstance3D", true, false).is_empty()
		# Không đè trạm (pháo, buồm, lái) nào.
		for st: Dictionary in s.get_meta("stations"):
			for key: String in ["pos", "pos_r"]:
				if st.has(key) and int(st.level) == 0 and str(st.kind) != "reserve":
					var q: Vector3 = st[key]
					if Vector2(q.x - at.x, q.z - at.z).length() < 0.85:
						clear = false
						print("MORTARSHOW đè trạm ", st.kind, " ", q)  # no-tr
	mok.call(shown, "nam_tren_boong")
	mok.call(clear, "khong_de_tram")
	var bad_st := 0
	for st2: Dictionary in s.get_meta("stations"):
		if str(st2.kind) != "top" and not Crew._standable(p, s.obstacles, s.built.get("obstacles_hold", []), st2.pos):
			bad_st += 1
	mok.call(bad_st == 0, "tram_dung_duoc")
	var after: Array = _mortar_routes()
	var routes := true
	var goals := _mortar_goals()
	for i in before.size():
		# Đích thử nằm đúng chỗ khẩu cối đang đứng thì dĩ nhiên không tới được.
		var taken: bool = s.obstacles.any(func(o: Dictionary) -> bool: return Vector2((goals[i] as Vector3).x - float(o.get("x", 0.0)), (goals[i] as Vector3).z - float(o.z)).length() < float(o.r) + 0.4)
		if before[i] and not after[i] and not taken:
			routes = false
			print("MORTARSHOW mất đường số ", i, " ", goals[i], " vật gần: ", s.obstacles.filter(func(o2: Dictionary) -> bool: return Vector2((goals[i] as Vector3).x - float(o2.get("x", 0.0)), (goals[i] as Vector3).z - float(o2.z)).length() < 2.0))  # no-tr
	mok.call(routes and before.count(true) >= 3, "khong_chan_loi_%d" % before.count(true))
	# Đi thẳng vào cối bằng phím: bị chặn, không xuyên qua.
	var m0: Node3D = mortars[0]
	var side := 1.0
	var start := m0.position + Vector3(1.7, 0, 0)
	if not Crew._standable(p, s.obstacles, s.built.get("obstacles_hold", []), start):
		side = -1.0
		start = m0.position + Vector3(-1.7, 0, 0)
	_enter_deck(start, side * PI * 0.5)
	character.cam_yaw = side * PI * 0.5
	await _wait(0.3)
	var near := 99.0
	var into := 99.0      # khoảng cách ít nhất tới mép vòng cản của khẩu cối (âm = lọt vào trong)
	var block: Dictionary = {}
	for o: Dictionary in s.obstacles:
		if absf(float(o.get("x", 0.0)) - m0.position.x) < 0.01 and absf(float(o.z) - m0.position.z) < 0.8:
			block = o
	Input.action_press("move_fwd")
	for f in 70:
		await get_tree().physics_frame
		near = minf(near, Vector2(character.local.x - m0.position.x, character.local.z - m0.position.z).length())
		into = minf(into, Vector2(character.local.x - float(block.get("x", 0.0)), character.local.z - float(block.z)).length() - float(block.r))
	Input.action_release("move_fwd")
	print("MORTARSHOW gần nhất ", snappedf(near, 0.01), " cách vòng cản ", snappedf(into, 0.01))  # no-tr
	mok.call(into > 0.25 and near < 1.8, "khong_di_xuyen")
	# Ảnh toàn boong + cận cảnh.
	if OS.get_environment("GM_SHOT") != "":
		var game_cam := get_viewport().get_camera_3d()
		var cam := Camera3D.new()
		add_child(cam)
		var L: float = p.L
		var mid := s.visual.global_transform * m0.position
		for view: Array in [["boong", Vector3(L * 0.22, L * 0.42, L * 0.28)], ["can", Vector3(2.6, 2.4, 2.8)]]:
			cam.look_at_from_position(mid + (view[1] as Vector3), mid + Vector3(0, 0.4, 0))
			cam.make_current()
			await _wait(0.6)
			await _shot(str(view[0]))
		cam.queue_free()
		game_cam.make_current()
		character.enter_ship(s, start, "deck", side * PI * 0.5)
		character.cam_pitch = -0.3
		await _wait(0.8)
		await _shot("nguoi_choi")
	# Bắn: đạn, lửa, khói ra từ miệng cối; nòng giật lùi rồi về chỗ.
	s.mortar_reload = 0.0
	var target := s.global_position + s.right() * 220.0
	var cam2: Camera3D = null
	if OS.get_environment("GM_SHOT") != "":
		# Đặt camera trước khi bắn để bắt được lửa và khói đầu nòng.
		cam2 = Camera3D.new()
		add_child(cam2)
		var mid2 := s.visual.global_transform * m0.position
		cam2.look_at_from_position(mid2 + s.global_transform.basis * Vector3(-4.5, 4.0, 7.0), mid2 + Vector3(0, 1.4, 0))
		cam2.make_current()
		await _wait(0.6)
	var old := get_children()
	s.fire_mortar(target, 4)
	var balls: Array = get_children().filter(func(c: Node) -> bool: return not old.has(c) and c.get("splash_radius") != null)
	var from_muzzle := balls.size() == 4
	var near_target := balls.size() == 4
	for b: Node3D in balls:
		var best := 99.0
		for m3: Node3D in mortars:
			best = minf(best, b.global_position.distance_to(m3.call("muzzle")))
		from_muzzle = from_muzzle and best < 0.8
		var vel: Vector3 = b.get("vel")
		var land := b.global_position + Vector3(vel.x, 0, vel.z) * (2.0 * vel.y / Game.BALL_GRAV)
		near_target = near_target and Vector2(land.x - target.x, land.z - target.z).length() < 30.0
	mok.call(from_muzzle, "dan_ra_tu_mieng_coi")
	mok.call(near_target, "dan_roi_dung_cho")
	await _wait(0.06)
	mok.call(float(m0.call("recoil")) > 0.05, "nong_giat_lui")
	if cam2 != null:
		await _shot("ban")
		cam2.queue_free()
	await _wait(1.6)
	mok.call(float(m0.call("recoil")) < 0.01, "nong_ve_cho")
	print("MORTARSHOW ", "OK" if mbad.is_empty() else "FAIL " + str(mbad))


## Các đường đi trên boong từ chỗ lên tàu: lái, miệng hầm, mạn bên kia, mũi, giữa boong hai bên.
func _mortar_routes() -> Array:
	var p := player_ship.prof
	var from := ShipLayout.gangway(p, 1.0) - Vector3(0.45, 0, 0)
	var out: Array = []
	for g: Vector3 in _mortar_goals():
		var path := _ship_path(from, func(v: Vector3) -> bool: return Vector2(v.x - g.x, v.z - g.z).length() < 0.4 and absf(v.y - g.y) < 0.8)
		if OS.get_environment("GM_TRACE") != "":
			print("  MORTAR đường tới ", g, " hết ở ", path.back() if not path.is_empty() else "-", " vật cản ", player_ship.obstacles.size())  # no-tr
		out.append(not path.is_empty())
	return out


func _mortar_goals() -> Array:
	var p := player_ship.prof
	var goals: Array = [ShipLayout.helm_pos(p) + Vector3(0.9, 0, 0.3), ShipLayout.gangway(p, -1.0) + Vector3(0.45, 0, 0)]
	for t: float in [0.14, 0.24, 0.35, 0.65]:
		for x: float in [0.9, -0.9]:
			var z := ShipLayout.z_of(p, t)
			goals.append(Vector3(x, ShipLayout.floor_y(p, x, z), z))
	goals.append(ShipLayout.hatch_pos(p) - Vector3(0, 0, 0.5 * signf(float(ShipLayout.stairs(p)[0].z_bot) - float(ShipLayout.stairs(p)[0].z_top))))
	return goals


## Đi theo đường bằng phím tiến thật (đổi hướng camera), như người chơi.
func _walk_path(path: Array) -> void:
	var k := 1
	var stuck := 0.0
	Input.action_press("move_fwd")
	while k < path.size() and stuck < 3.0:
		var to: Vector3 = (path[k] as Vector3) - character.local
		to.y = 0.0
		if to.length() < 0.2:
			if absf((path[k] as Vector3).y - character.local.y) > 0.7:
				break
			k += 1
			stuck = 0.0
			continue
		character.cam_yaw = atan2(-to.x, -to.z)
		await get_tree().physics_frame
		stuck += get_physics_process_delta_time()
	Input.action_release("move_fwd")
	if k < path.size():
		print("KẸT tại ", character.local, " đích ", path[k], " (", k, "/", path.size(), ")")  # no-tr
	elif path.is_empty():
		print("KHÔNG CÓ ĐƯỜNG từ ", character.local)  # no-tr
	await _wait(0.2)


## Kịch bản "helm": bánh lái quay theo tay (nhích nhẹ / giữ mạnh), người cầm lái bám được vành,
## và đi bộ ra tới tận mũi, tận lan can đuôi.
func _test_helm() -> void:
	var s := player_ship
	var p := s.prof
	var bad: Array = []
	var ok := func(c: bool, what: String) -> void:
		print("HELM ", what, " = ", c)
		if not c:
			bad.append(what)
	s.global_position = Vector3(600, 0, -300)
	daynight.call("set_hour", 14.0)
	weather.call("set_state", "clear", true)
	_enter_sail()
	await _wait(1.5)
	ok.call(_helm_man != null and _helm_man.visible and _helm_man.helm_pose() != null, "co_nguoi_cam_lai")
	ok.call(_helm_man.helm_pose().weight > 0.95 and _helm_man.helm_pose().gap < 0.03, "tay_cham_vanh_luc_thang (hụt %.3f)" % _helm_man.helm_pose().gap)  # no-tr
	var cam := Camera3D.new()
	s.visual.add_child(cam)
	cam.fov = 45.0
	var at := ShipLayout.wheel_stand(p)
	var shots := func(tag: String) -> void:
		if not OS.has_environment("GM_SHOT"):
			return
		for v: Array in [["sau", Vector3(0.7, 2.1, 2.3)], ["ben", Vector3(-2.3, 1.6, -0.15)], ["truoc", Vector3(0.9, 2.0, -2.4)]]:
			cam.position = at + (v[1] as Vector3)
			cam.look_at(s.visual.to_global(at + Vector3(0, 1.1, -0.2)), s.visual.global_basis.y)
			cam.current = true
			await _wait(0.1)
			await _shot(tag + "_" + str(v[0]))
		ship_cam.current = true
	await shots.call("thang")
	# Nhích nhẹ.
	Input.action_press("move_right")
	await _wait(0.22)
	var light_peak := s.wheel_angle
	Input.action_release("move_right")
	await _wait(1.5)
	ok.call(light_peak > 0.3 and light_peak < 1.6, "nhich_nhe (%.2f rad)" % light_peak)  # no-tr
	ok.call(absf(s.wheel_angle) < 0.05, "buong_thi_tra_ve (%.2f)" % s.wheel_angle)  # no-tr
	# Giữ mạnh.
	Input.action_press("move_right")
	var worst := 0.0
	for i in 20:
		await _wait(0.1)
		worst = maxf(worst, _helm_man.helm_pose().gap)
	var hard_peak := s.wheel_angle
	await shots.call("gat_phai")
	Input.action_release("move_right")
	await _wait(0.5)
	var easing := s.wheel_angle
	Input.action_press("move_left")
	for i in 30:
		await _wait(0.1)
		worst = maxf(worst, _helm_man.helm_pose().gap)
	await shots.call("gat_trai")
	var left_peak := s.wheel_angle
	Input.action_release("move_left")
	ok.call(hard_peak > 3.8 and hard_peak > light_peak * 2.5, "giu_manh (%.2f rad)" % hard_peak)  # no-tr
	ok.call(easing < hard_peak and easing > 0.5, "tra_ve_tu_tu (%.2f)" % easing)  # no-tr
	ok.call(left_peak < -3.8, "be_trai (%.2f)" % left_peak)  # no-tr
	ok.call(worst < 0.04, "tay_bam_vanh_khi_quay (hụt nhiều nhất %.3f)" % worst)  # no-tr
	await _wait(2.0)
	# Rời lái ra xa: người lái phụ (rồi tới thuyền phó) ra giữ bánh.
	Game.mate = ""
	on_mate_changed()
	_enter_deck(ShipLayout.helm_pos(p) + Vector3(0, 0, -7.0), 0.0)
	ok.call(not _helm_man.visible or mode != Mode.SAIL, "roi_lai_thi_an")
	await _wait(4.0)
	ok.call(_wheel_holder(s) == "helm", "lai_phu_cam_banh (%s)" % _wheel_holder(s))  # no-tr
	s.rudder = 0.5
	await _wait(1.0)
	await shots.call("lai_phu")
	Game.mates[Mates.STARTER] = {"lv": 1, "star": 1}
	Game.mate = Mates.STARTER
	on_mate_changed()
	await _wait(6.0)
	ok.call(_wheel_holder(s) == "mate", "pho_cam_banh (%s)" % _wheel_holder(s))  # no-tr
	await shots.call("pho")
	_enter_sail()
	await _wait(1.0)
	ok.call(_wheel_holder(s) == "", "dang_lai_thi_nguoi_khac_dat_ra (%s)" % _wheel_holder(s))  # no-tr
	# Đi bộ ra tận hai đầu, có cả hai khẩu súng bắn đuổi gắn ở mũi.
	Game.add_gold(99999)
	for r: String in Economy.RES_ORDER:
		Game.res[r] = 999
	# Súng đuổi theo cỡ tàu (AE2): tàu nhỏ không mua được, và dù save đã có cấp thì mũi cũng không gắn súng.
	var small := not bool(ShipLayout.amenities(s.prof).bow_guns)
	ok.call((Economy.buy_upgrade("ship", "duoi") != "") == small, "sung_duoi_theo_co_tau")
	Game.upgrades["duoi"] = 1
	refresh_player_ship()
	await _wait(0.5)
	s = player_ship
	p = s.prof
	ok.call(s.chase_muzzles.is_empty() == small, "tau_nho_khong_gan_sung_duoi (%d nòng)" % s.chase_muzzles.size())  # no-tr
	cam = Camera3D.new()
	s.visual.add_child(cam)
	cam.fov = 45.0
	var rng := ShipLayout.deck_range(p)
	var front := ShipLayout.z_of(p, rng.x)
	var back := ShipLayout.z_of(p, rng.y)
	_enter_deck(ShipLayout.gangway(p, -1.0) + Vector3(0.45, 0, 0), 0.0)
	await _wait(0.3)
	# Mũi: xà mũi nằm giữa, có súng đuổi thì hai nòng choán hai bên, nên đích là chỗ xa nhất còn đặt chân được.
	# Không súng: phải sát mép boong. Có súng: ít nhất phải qua chân xà mũi (chỗ bước lên xà).
	var far := [character.local.z]
	_ship_path(character.local, func(v: Vector3) -> bool:
		if ShipLayout.deck_of(p, v) == 0 and not ShipLayout.in_cabin(p, v):
			far[0] = minf(float(far[0]), v.z)
		return false)
	var sprit_foot := float((ShipLayout.bowsprit(p).out as Vector3).z)
	ok.call(float(far[0]) < (front + 0.4 if s.chase_muzzles.is_empty() else sprit_foot - 0.2),
		"mui_khong_bi_bit (tới được mép boong + %.2f m, chân xà mũi ở + %.2f m)" % [float(far[0]) - front, sprit_foot - front])  # no-tr
	front = float(far[0])
	for e: Array in [["mui", front], ["duoi", back]]:
		var z: float = e[1]
		if str(e[0]) == "duoi":
			# Lên lầu lái đi giữa cầu thang mạn trái (đường loang hay men mép thang).
			var tq := float(p.qs)
			var sx := -(ShipLayout.stair_inner(p, tq) + ShipLayout.deck_half_width(p, ShipLayout.z_of(p, tq))) * 0.5
			var foot_z := ShipLayout.z_of(p, tq) - ShipLayout.stair_len(p) - 0.4
			await _walk_path(_ship_path(character.local, func(v: Vector3) -> bool:
				return ShipLayout.deck_of(p, v) == 0 and Vector2(v.x - sx, v.z - foot_z).length() < 0.3))
			var climb: Array = [character.local]
			var cz := character.local.z
			while cz < ShipLayout.z_of(p, tq) + 0.5:
				cz += 0.25
				climb.append(Vector3(sx, ShipLayout.floor_y(p, sx, cz), cz))
			await _walk_path(climb)
		await _walk_path(_ship_path(character.local, func(v: Vector3) -> bool:
			return ShipLayout.deck_of(p, v) == 0 and absf(v.z - z) < 0.3 and not ShipLayout.in_cabin(p, v)))
		var here := character.local
		var edge := ShipBuilder.z_at(p, 0.0 if str(e[0]) == "mui" else 1.0, ShipBuilder.deck_y(p, 0.0 if str(e[0]) == "mui" else 1.0))
		ok.call(absf(here.z - z) < 0.55 and character.level == "deck" and absf(here.y - ShipLayout.floor_y(p, here.x, here.z)) < 0.1,
			"toi_%s (cách mép boong %.2f m)" % [e[0], absf(here.z - edge)])  # no-tr
		if OS.has_environment("GM_SHOT"):
			# Nhìn từ bên hông, hơi cao, thấy chân người đứng ở đầu tàu.
			var toward := -1.0 if str(e[0]) == "mui" else 1.0
			cam.position = here + Vector3(3.6, 3.0, -toward * 2.4)
			cam.look_at(s.visual.to_global(here + Vector3(0, 0.7, 0)), s.visual.global_basis.y)
			cam.current = true
			await _wait(0.2)
			await _shot("toi_" + str(e[0]))
			character.camera.current = true
	print("HELM OK" if bad.is_empty() else "HELM FAIL %s" % [bad])


## Ai đang đứng ở bánh lái ("helm" = lái phụ, "mate" = thuyền phó, "" = không ai).
func _wheel_holder(s: Ship) -> String:
	for c_v in combatants:
		if is_instance_valid(c_v) and c_v is Fighter and (c_v as Fighter).ship == s and (c_v as Fighter).team == "crew" \
				and (c_v as Fighter).position.distance_to(ShipLayout.wheel_stand(s.prof)) < 0.3:
			return str((c_v as Fighter).station.get("kind", ""))
	return ""


## Đi bộ từ boong xuống tầng sâu nhất (chụp mỗi khoang nếu có GM_SHOT) rồi quay lên.
func _test_decks() -> void:
	var p := player_ship.prof
	var top := ShipLayout.hatch_pos(p)
	var dir := signf(float(ShipLayout.stairs(p)[0].z_bot) - float(ShipLayout.stairs(p)[0].z_top))
	character.enter_ship(player_ship, top + Vector3(0, 0, -0.6 * dir), "deck", 0.0)
	await _wait(0.3)
	# Xuống hầm bằng F như người chơi (cảnh phim tắt trong kịch bản thử).
	_update_foot()
	var opt := str(_foot_opt.get("type", ""))
	_interact()
	await _wait(0.6)
	print("HATCH F=", opt, " level=", character.level)
	var n: int = p.n
	var reached := 0
	for r: Dictionary in ShipLayout.rooms(p):
		var i: int = r.level
		var zm: float = (float(r.z0) + float(r.z1)) * 0.5
		var path := _ship_path(character.local, func(v: Vector3) -> bool:
			return ShipLayout.deck_of(p, v) == i and absf(v.z - zm) < 1.0 and ShipLayout.stair_at(p, v).is_empty())
		await _walk_path(path)
		var here := ShipLayout.room_at(p, character.local)
		var ok: bool = character.level == "hold" and str(here.get("kind", "")) == str(r.kind)
		print("ROOM ", r.kind, " tầng ", i, " ", "ok" if ok else "TRƯỢT %s %s" % [character.level, character.local])  # no-tr
		if ok:
			reached = maxi(reached, i)
		if OS.has_environment("GM_SHOT"):
			character.cam_yaw = 0.0 if zm < 0.0 else PI
			character.cam_pitch = -0.2
			await _wait(0.8)
			await _shot("%d_%s" % [i, r.kind])
		if str(r.kind) == "cabin":
			var bed: Vector3 = player_ship.built.get("bed")
			await _walk_path(_ship_path(character.local, func(v: Vector3) -> bool:
				return ShipLayout.deck_of(p, v) == 1 and v.distance_to(bed) < 1.6))
			_update_foot()
			print("BED ", _foot_opt.get("type", "none"))
	print("BELOW %d/%d" % [reached, n])
	var foot := ShipLayout.hold_entry(p)
	await _walk_path(_ship_path(character.local, func(v: Vector3) -> bool:
		return ShipLayout.deck_of(p, v) == 1 and v.distance_to(foot) < 0.5))
	_update_foot()
	_interact()
	await _wait(0.6)
	print("UP ", character.level)


## Kịch bản "i18n": mở lần lượt mọi bảng (cảng từng tab, xưởng tàu, hải đồ, trợ giúp, thuyền phó, thư, nhật ký,
## hợp đồng, chiến lợi phẩm, hội thoại) với dữ liệu đầy đủ để tools/i18n_dump.gd in chữ tiếng Việt còn sót.
func _i18n_tour() -> void:
	var dump: Node = null
	for c in get_children():
		if c.get_script() != null and str((c.get_script() as Script).resource_path).ends_with("i18n_dump.gd"):
			dump = c
	var scan := func(what: String) -> void:
		print("I18N TOUR ", what)
		if dump != null:
			dump.call("scan")
	await _wait(0.5)
	Game.add_gold(200000)
	for id: String in Mates.LIST:
		Game.mates[id] = {"lv": 3, "star": 2}
		Game.shards[id] = 5
	Game.mate = Mates.STARTER
	for l: Dictionary in Bottles.LETTERS:
		if not Game.bottles.has(str(l["id"])):
			Game.bottles.append(str(l["id"]))
	Game.fleet = [{"tier": 2, "mission": "", "left": 0.0}, {"tier": 4, "mission": "trade", "left": 300.0}]
	_do_land({"type": "port", "island": islands[0]})
	await _wait(1.0)
	scan.call("land")
	var port_name := str(islands[0].def["port"])
	var pp: Node = hud.get("_port")
	for tab: String in ["market", "crew", "prisoners", "ship", "ammo", "arms", "gear", "outfit", "fleet", "paint", "home"]:
		hud.close_modal()
		pp.call("open", 0, port_name, tab, true)
		hud.set("modal", "port")
		await _wait(0.4)
		scan.call("port " + tab)
	hud.close_modal()
	hud.open_shop(port_name)
	await _wait(0.4)
	scan.call("shop")
	hud.close_modal()
	hud.toggle_map()
	await _wait(0.4)
	scan.call("map")
	hud.close_modal()
	hud.set_help(true)
	await _wait(0.3)
	scan.call("help")
	hud.set_help(false)
	for tab: String in ["mine", "shards", "tavern"]:
		hud.open_mates(true, 0, tab)
		await _wait(0.4)
		scan.call("mates " + tab)
	hud.open_letters()
	await _wait(0.4)
	scan.call("letters")
	for l: Dictionary in Bottles.LETTERS:
		hud.open_letter(str(l["id"]))
		await _wait(0.1)
		scan.call("letter " + str(l["id"]))
	hud.close_modal()
	if quests != null:
		var qd: Dictionary = quests.get("data")
		for kind: String in ["assassinate", "ship", "treasure", "scout"]:
			(qd["board"] as Array).append(quests.call("make_contract", kind))
		hud.open_contracts(str(quests.call("_board_title")), qd["board"], func(_q: Dictionary) -> void: pass)
		await _wait(0.4)
		scan.call("contracts")
		hud.close_modal()
		hud.open_journal(qd["active"] + qd["board"], func(_q: Dictionary) -> void: pass)
		await _wait(0.4)
		scan.call("journal")
		hud.close_modal()
	hud.open_plunder()
	await _wait(0.3)
	scan.call("plunder")
	hud.close_modal()
	hud.open_pause()
	scan.call("pause")          # soát ngay: bảng tạm dừng đặt time_scale = 0 nên không chờ timer được
	hud.close_modal()
	await get_tree().physics_frame
	var isl: Island = islands[0]
	for npc: Node in isl.npcs:
		var ln: Variant = npc.get("lines")
		hud.show_dialogue(str(npc.get("display_name")), ln if ln is Array else [], Callable())
		await _wait(0.1)
		scan.call("npc")
		hud.close_modal()
	_enter_sail()
	await _wait(1.0)
	scan.call("sail")
	print("I18N TOUR done, missing ", dump.get("count") if dump != null else -1)


## Tàu thử chở được xuồng săn.
func _test_hunt_ship() -> void:
	if not Game.carries_boat(player_ship.spec):
		Game.add_gold(99999)
		shop_buy("en_bien")


## Phóng lao gồng lực: thả ngay thì yếu, giữ đầy thì mạnh; ảnh lúc gồng, lúc vung, vòng ngắm.
func _test_charge(cam: Camera3D) -> void:
	var boat: Node3D = hunt.boat
	hunt.state = "hunting"
	hunt.boat_hp = Hunt.BOAT_HP
	hunt._done_t = -1.0
	hunt._throw_t = 0.0
	hunt._cam.current = true
	hunt._cam_yaw = hunt._yaw
	hunt._cam_pitch = 0.13
	var target: BigFish = hunt.call("spawn_test_fish", "sperm", boat.global_position - boat.global_transform.basis.z * 15.0)
	target.set_process(false)
	target.global_position = boat.global_position - boat.global_transform.basis.z * 14.0 + Vector3(0, -0.6, 0)
	target.global_transform.basis = Basis(Vector3.UP, boat.rotation.y + PI * 0.5)
	await _wait(0.3)
	var res := {}
	for mode_q: Array in [["tap", 0.04], ["full", 1.1], ["tired", 7.5]]:
		target.hp = target.max_hp
		hud.visible = true
		hunt.charge_start()
		await _wait(float(mode_q[1]))
		var q: float = hunt.charge()
		if mode_q[0] == "full":
			await _shot("ring_full")
			cam.current = true
			cam.fov = 45.0
			cam.global_position = boat.global_transform * Vector3(-4.0, 2.1, -1.0)
			cam.look_at(boat.global_transform * Vector3(0, 1.5, -2.55))
			await _wait(0.1)
			await _shot("windup")
			hunt._cam.current = true
		var hp0: float = target.hp
		hunt.charge_release()
		var v0: float = ((hunt._fly[-1] as Dictionary).vel as Vector3).length()
		await _wait(1.3)
		res[mode_q[0]] = [q, v0, hp0 - target.hp]
		print("WHALE charge ", mode_q[0], " q=", snappedf(q, 0.01), " speed=", snappedf(v0, 0.1), " dmg=", snappedf(hp0 - target.hp, 0.1))
	# Thả ngay vẫn trúng và có tác dụng, đầy lực thì mạnh hơn, giữ quá lâu thì tụt bớt.
	var good: bool = float(res.tap[0]) < 0.15 and float(res.full[0]) > 0.95 and float(res.tired[0]) < float(res.full[0]) - 0.1 \
		and float(res.tap[2]) > 0.0 and float(res.full[2]) > float(res.tap[2]) * 1.3 and target.sticks.size() == 3
	print("WHALE charge ok=", good)
	if not good:
		print("WHALE FAIL charge")
	target.queue_free()
	hunt.fish.clear()
	hud.visible = false
	await _wait(0.3)


## Săn cá voi và cá lớn: ảnh cận xuồng + từng loài, phóng lao tới chết, nhận hàng, ăn đòn quật đuôi.
func _test_whale() -> void:
	var z: Dictionary = Hunt.ZONES[1]
	_general_t = 1e9
	_sea_t = 1e9
	daynight.call("set_hour", 10.0)
	weather.call("set_state", "clear", true)
	player_ship.global_position = z["pos"]
	player_ship.rotation.y = 0.0
	player_ship.anchored = true
	player_ship.speed = 0.0
	_prev_heading = 0.0
	await _wait(0.6)
	var ok := true
	_test_hunt_ship()
	await _wait(0.8)
	_enter_sail()
	player_ship.global_position = z["pos"]
	player_ship.speed = 0.0
	player_ship.anchored = true
	await _wait(0.3)
	var cam := Camera3D.new()
	cam.far = 7000.0
	add_child(cam)
	# Đuôi tàu lớn có xuồng treo.
	for e_v in enemies.duplicate():
		(e_v as Node).queue_free()
	enemies.clear()
	hunt.call("start", z)
	await _wait(0.6)
	hunt._end_intro()
	await _wait(0.4)
	hunt._clear_fish()
	var boat: Node3D = hunt.boat
	boat.global_position = player_ship.global_position + Vector3(60, 0, 0)
	hunt._yaw = 0.0
	hud.visible = false
	await _wait(1.0)
	for view: Array in [["side", Vector3(7.5, 2.4, 0.5)], ["bow", Vector3(4.0, 3.2, -6.5)], ["top", Vector3(1.6, 7.5, 2.8)], ["close", Vector3(-3.4, 2.3, 3.6)]]:
		cam.current = true
		cam.fov = 55.0
		cam.global_position = boat.global_position + (view[1] as Vector3)
		cam.look_at(boat.global_position + Vector3(0, 0.5, 0))
		await _wait(0.15)
		await _shot("boat_" + str(view[0]))
	Input.action_press("move_fwd")
	for i in 3:
		await _wait(0.45)
		cam.global_position = boat.global_position + Vector3(6.0, 2.6, -2.5)
		cam.look_at(boat.global_position + Vector3(0, 0.4, 0))
		await _wait(0.05)
		await _shot("row_%d" % i)
	print("WHALE rowing speed=", snappedf(hunt._speed, 0.1))
	Input.action_release("move_fwd")
	await _wait(1.6)
	for kind: String in ["sperm", "humpback", "white", "orca", "ray"]:
		var len0 := float(BigFish.KINDS[kind]["len"])
		# Ảnh "phòng mẫu": nhấc cá lên khỏi nước để soi dáng.
		var model: BigFish = BigFish.create(kind, boat.global_position, 40.0, 7)
		add_child(model)
		model.set_process(false)
		model.global_position = boat.global_position + Vector3(0, 30, -40)
		model.global_transform.basis = Basis.IDENTITY
		model._mat.set_shader_parameter("amp", float(BigFish.KINDS[kind]["amp"]) * 0.7)
		model._mat.set_shader_parameter("phase", 1.0)
		var mid := model.global_position + Vector3(0, 0, -len0 * 0.03)
		for view2: Array in [["side", Vector3(1.0, 0.12, 0.02)], ["quarter", Vector3(0.62, 0.30, 0.62)], ["under", Vector3(0.6, -0.55, 0.25)], ["topf", Vector3(0.25, 0.95, 0.12)]]:
			cam.current = true
			cam.fov = 40.0
			cam.global_position = mid + (view2[1] as Vector3).normalized() * len0 * (1.55 if view2[0] == "side" else 1.5)
			cam.look_at(mid)
			await _wait(0.12)
			await _shot(kind + "_" + str(view2[0]))
		model.queue_free()
		# Ngoài biển, sát mặt nước.
		var sw: BigFish = hunt.call("spawn_test_fish", kind, boat.global_position + Vector3(-len0 * 0.5 - 6.0, 0, -len0 * 0.5 - 7.0))
		sw.boat = null
		sw.home = sw.global_position
		sw.radius = 60.0
		sw._spout_t = 1.4
		await _wait(2.3)
		cam.fov = 55.0
		cam.global_position = sw.global_position + Vector3(len0 * 0.75 + 4.0, 3.0 + len0 * 0.3, len0 * 0.4)
		cam.look_at(sw.global_position + Vector3(0, 1.0, 0))
		await _wait(0.1)
		await _shot(kind + "_sea")
		# Phóng lao tới chết.
		sw.set_process(false)
		var fwd := -boat.global_transform.basis.z
		sw.global_position = boat.global_position + Vector3(fwd.x, 0, fwd.z).normalized() * (len0 * 0.3 + 9.0) + Vector3(0, -0.5, 0)
		sw.global_transform.basis = Basis(Vector3.UP, boat.rotation.y + PI * 0.5)
		sw.boat = boat
		Game.res.clear()
		var gold0: int = Game.gold
		hunt.boat_hp = Hunt.BOAT_HP
		hunt.state = "hunting"
		hunt._cam.current = true
		hunt._cam_yaw = hunt._yaw
		hunt._cam_pitch = 0.13
		var throws := 0
		hud.visible = true
		while sw.alive and throws < 40:
			hunt._throw_t = 0.0
			hunt.call("throw_at", sw.global_position)
			throws += 1
			await _wait(1.15)
			if throws == 2:
				await _shot(kind + "_hunt")
		var got: Dictionary = Game.res.duplicate()
		var pay: bool = Game.gold - gold0 == int(sw.max_hp * Hunt.GOLD_PER_HP) and not got.is_empty()
		print("WHALE ", kind, " throws=", throws, " dead=", not sw.alive, " gold+", Game.gold - gold0, " loot=", got)
		ok = ok and not sw.alive and pay and throws <= ceili(sw.hits) + 1 and sw.sticks.size() >= int(sw.hits) - 1
		hud.visible = false
		hunt._done_t = -1.0
		sw.queue_free()
		hunt.fish.clear()
		await _wait(0.3)
	await _test_charge(cam)
	# Cá voi quật đuôi vào xuồng (để AI tự xoay, giơ, đập).
	for kind2: String in ["humpback", "sperm"]:
		hunt.boat_hp = Hunt.BOAT_HP
		hunt.state = "hunting"
		var wh: BigFish = hunt.call("spawn_test_fish", kind2, boat.global_position + Vector3(-16.0, -1.2, -12.0))
		wh.home = boat.global_position
		wh.radius = 100.0
		wh.state = "slap"
		wh._state_t = 0.0
		wh._dir = (boat.global_position - wh.global_position).slide(Vector3.UP).normalized()      # trong game cú quật bắt đầu khi đang lượn quanh xuồng, không phải quay lưng bỏ đi
		var shot_up := false
		var vet: Array = []      # [trạng thái, giây, cách xuồng, chóp đuôi cách xuồng] mỗi lần đổi
		var t := 0.0
		while t < 30.0 and hunt.boat_hp == Hunt.BOAT_HP:
			await _wait(0.1)
			t += 0.1
			if wh.state == "stalk":
				wh._go("slap")      # quật trượt (xuồng còn trôi) thì vòng lại quật nữa
			var now := "%s%s%s" % [wh.state, "+thang" if wh._pass else "", "+quat" if wh._lash >= 0.0 else ""]
			if vet.is_empty() or str(vet.back()[0]) != now:
				vet.append([now, snappedf(t, 0.1), snappedf(Vector2(wh.global_position.x - boat.global_position.x, wh.global_position.z - boat.global_position.z).length(), 0.1), snappedf(wh.tail_tip().distance_to(boat.global_position), 0.1)])
			if not shot_up and wh._lift > 0.85:
				shot_up = true
				cam.current = true
				cam.global_position = boat.global_position + Vector3(9.0, 4.0, 7.0)
				cam.look_at(boat.global_position.lerp(wh.tail_tip(), 0.6) + Vector3(0, 1.0, 0))
				await _wait(0.05)
				await _shot(kind2 + "_slap")
		print("WHALE slap ", kind2, " hit=", hunt.boat_hp == Hunt.BOAT_HP - 1, " attack=", wh.last_attack, " t=", snappedf(t, 0.1), " vet=", vet)
		ok = ok and hunt.boat_hp == Hunt.BOAT_HP - 1 and wh.last_attack == "slap"
		# Lặn một lúc (còn thấy bóng) rồi trồi lên lại trong tầm.
		wh._go("dive")
		await _wait(2.5)
		var deep := wh.global_position.y
		await _wait(6.0)
		print("WHALE dive ", kind2, " y=", snappedf(deep, 0.1), " roi noi y=", snappedf(wh.global_position.y, 0.1))
		ok = ok and deep < -3.0 and wh.global_position.y > -2.6
		wh.queue_free()
		hunt.fish.clear()
		await _wait(0.3)
	# Tàu lớn: xuồng nằm trên giá giữa boong.
	hunt.call("abort")
	Game.add_gold(999999)
	shop_buy("long_vuong")
	await _wait(1.0)
	var sh := player_ship
	cam.current = true
	cam.fov = 50.0
	var stern := sh.global_transform.basis.z
	var sb := sh.find_child("DeckBoat0", true, false) as Node3D
	var at := sb.global_position if sb != null else sh.global_position
	cam.global_position = at + stern * 9.0 + sh.right() * 6.0 + Vector3(0, 2.0, 0)
	cam.look_at(at)
	await _wait(0.5)
	await _shot("stern")
	print("WHALE deck boat=", sb != null)
	ok = ok and sb != null
	# Tàu nhỏ nhất chở được xuồng (Én Biển): xuồng không được che boong / bánh lái.
	shop_buy("en_bien")
	await _wait(1.0)
	sh = player_ship
	sb = sh.find_child("DeckBoat0", true, false) as Node3D
	ok = ok and sb != null
	if sb != null:
		at = sb.global_position
		stern = sh.global_transform.basis.z
		cam.global_position = at + stern * 8.0 + sh.right() * 7.0 + Vector3(0, 2.5, 0)
		cam.look_at(at)
		await _wait(0.3)
		await _shot("stern_small")
		cam.global_position = at - stern * 9.0 + sh.right() * 4.0 + Vector3(0, 9.0, 0)
		cam.look_at(at - stern * 1.5)
		await _wait(0.3)
		await _shot("stern_small_deck")
	print("WHALE ", "OK" if ok else "FAIL")
	get_tree().quit()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


## Khoảng hở nhỏ nhất (m, âm = lấn vào) từ thân tàu a tới thân tàu b, và độ lệch ngang lớn nhất của đỉnh cột buồm a
## so với mặt phẳng dọc giữa của a lúc đứng thẳng (dùng cho thử tàu chìm).
func _hull_clearance(a: Ship, b: Ship) -> float:
	var pa: Dictionary = a.prof
	var pb: Dictionary = b.prof
	var inv := b.visual.global_transform.affine_inverse()
	var best := INF
	for i in 21:
		var t := i / 20.0
		var ky := ShipBuilder.keel_y(pa, t)
		var dy := ShipBuilder.deck_y(pa, t)
		for y: float in [ky * 0.5, 0.0, dy * 0.5, dy, dy + float(pa.bul)]:
			for sx: float in [-1.0, 1.0]:
				var lp := Vector3(sx * ShipBuilder.half_breadth(pa, t, y), y, ShipBuilder.z_at(pa, t, y))
				var l := inv * (a.visual.global_transform * lp)
				var tb := ShipLayout.hull_t(pb, l)
				if l.y < ShipBuilder.keel_y(pb, tb) or l.y > ShipBuilder.deck_y(pb, tb) + float(pb.bul):
					continue
				if l.z < ShipBuilder.z_at(pb, 0.0, l.y) or l.z > ShipBuilder.z_at(pb, 1.0, l.y):
					continue
				best = minf(best, absf(l.x) - ShipBuilder.half_breadth(pb, tb, l.y))
	return best


## Độ lọt sâu nhất của thân người bơi vào vỏ các tàu: [lõi (trục thân, r = 0), da (r = HULL_R)].
func _hull_pen_now() -> Vector2:
	var out := Vector2.ZERO
	var c := character.global_position + Vector3(0, 1.0, 0)
	for sh: Variant in [player_ship] + enemies:
		if not is_instance_valid(sh) or (sh as Ship).sinking:
			continue
		var s := sh as Ship
		var inv := s.visual.global_transform.affine_inverse()
		for o: Vector3 in [Vector3.ZERO, Vector3(0, 0.55, 0), Vector3(0, -0.55, 0)]:
			var l := inv * (c + o)
			out.x = maxf(out.x, ShipLayout.hull_push(s.prof, l, 0.0).length())
			out.y = maxf(out.y, ShipLayout.hull_push(s.prof, l, PlayerCharacter.HULL_R).length())
	return out


## Thả người xuống nước ở điểm cục bộ lp của tàu sh, bơi theo hướng cục bộ dir (W giữ, camera nhìn theo dir)
## trong secs giây. Trả {pen (lõi), skin, end (cục bộ), hull (đã bám mạn), level}.
func _swim_run(sh: Ship, lp: Vector3, dir: Vector3, secs: float, pitch := 0.0, press := true) -> Dictionary:
	var g := sh.visual.to_global(lp)
	var wd := (sh.visual.global_transform.basis * dir)
	wd.y = 0.0
	wd = wd.normalized()
	character.set_active(true)
	mode = Mode.FOOT
	character.enter_water(g, atan2(-wd.x, -wd.z))
	character.cam_pitch = pitch
	if press:
		Input.action_press("move_fwd")
	var pen := 0.0
	var skin := 0.0
	var hull := false
	var frames := int(secs * Engine.physics_ticks_per_second)
	for i in frames:
		await get_tree().physics_frame
		if character.level == "swim":
			var pv := _hull_pen_now()
			pen = maxf(pen, pv.x)
			skin = maxf(skin, pv.y)
		hull = hull or character.level == "hull"
		if OS.get_environment("GM_DEBUG") != "" and i % 6 == 0:
			print("  t=", snappedf(i / float(Engine.physics_ticks_per_second), 0.01), " ", character.level, " local=", sh.visual.to_local(character.global_position).snapped(Vector3.ONE * 0.01), " v=", character.velocity.snapped(Vector3.ONE * 0.01), " uw=", character.underwater)
		if character.level != "swim" and character.level != "hull" and character.level != "mantle":
			break
	Input.action_release("move_fwd")
	var end := sh.visual.to_local(character.global_position)
	return {"pen": pen, "skin": skin, "end": end, "hull": hull, "level": character.level}


## 15/12: cpu_process / physics trước đây chỉ là mẫu của khung cuối (nhiễu, từng tưởng nhầm là nghẽn CPU);
## giờ là trung bình mọi khung đo, thêm gpu / render_cpu (thời gian dựng hình của viewport chính) để biết nghẽn ở đâu.
func _measure() -> String:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await _wait(0.6)
	var t0 := Time.get_ticks_usec()
	var frames := 0
	var dc := 0
	var prim := 0
	var tp := 0.0
	var tph := 0.0
	var gpu := 0.0
	var rcpu := 0.0
	var ms: Array[float] = []      # từng khung, để thấy khựng chứ không chỉ trung bình
	var last := t0
	while Time.get_ticks_usec() - t0 < 2000000:
		await get_tree().process_frame
		frames += 1
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
		dc += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		prim += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		tp += Performance.get_monitor(Performance.TIME_PROCESS)
		tph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		rcpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	var sec := (Time.get_ticks_usec() - t0) / 1000000.0
	var f := float(maxi(frames, 1))
	ms.sort()
	var tail := " p50=%.1f p95=%.1f max=%.1f" % [ms[ms.size() / 2], ms[int(ms.size() * 0.95)], ms[-1]] if not ms.is_empty() else ""
	return "fps=%.1f draw=%d prim=%dk nodes=%d cpu_process=%.1fms physics=%.1fms gpu=%.1fms render_cpu=%.1fms" % [frames / sec, dc / maxi(frames, 1), prim / maxi(frames, 1) / 1000, get_tree().get_node_count(),
		tp / f * 1000.0, tph / f * 1000.0, gpu / f, rcpu / f] + tail


## Đảo chữ nhật + hải đồ mở rộng: cảng nào cũng đi tàu tới được, điểm sinh nằm trên đất, không đảo nào đè nhau,
## điểm ngoài khơi vẫn là biển. GM_SHOT=<png> (chạy -w): chụp hải đồ và GM_ISLS="binh_minh,dua_xiem" nhìn từ trên.
func _bigmap_test() -> void:
	_general_t = 1e9
	_sea_t = 1e9
	await _wait(2.0)
	for isl_d: Island in islands:
		if isl_d.deferred:
			isl_d.call("ensure_built")     # đảo lớn dựng muộn: dựng hết để đếm trại, rương
	var bad: Array = []
	var t0 := Time.get_ticks_msec()
	course_goal = Vector3(600, 0, -300)
	_plan_course()
	course_goal = null
	var home_port: Island = islands[0]
	var from := home_port.mooring.origin + Vector3(home_port.port_dir.x, 0, home_port.port_dir.y) * 40.0
	var draft := 0.0
	for sd: Dictionary in Game.shop_ships():
		draft = maxf(draft, float(sd["draft"]))
	for isl: Island in islands:
		var id := str(isl.def["id"])
		var main := bool(isl.def.get("main", false))
		# Đường biển: cảng -> cửa cảng; đảo khác -> một điểm ngoài khơi cách bờ 120 m.
		var goals: Array = []
		if isl.has_port:
			goals.append(isl.mooring.origin + Vector3(isl.port_dir.x, 0, isl.port_dir.y) * 30.0)
		elif not main:
			var d := Vector2(-isl.axis.y, isl.axis.x)
			goals.append(isl.position + Vector3(d.x, 0, d.y) * (isl.extent(d) + 120.0))
		for g_v: Variant in goals:
			var goal: Vector3 = g_v
			goal.y = 0.0
			var path: Array = _nav.path(from, goal, draft) if id != str(home_port.def["id"]) else [goal]
			var last: Vector3 = path.back() if not path.is_empty() else from
			if path.is_empty() or last.distance_to(goal) > 160.0:
				bad.append("%s: không có đường biển (%d điểm, hụt %d m)" % [id, path.size(), int(last.distance_to(goal))])  # no-tr
		if isl.has_port and terrain_height(isl.mooring.origin) > -draft:
			bad.append("%s: chỗ neo cạn %.1f" % [id, terrain_height(isl.mooring.origin)])  # no-tr
		# Điểm sinh trên đất.
		var land_pts: Array = []
		for cp: Dictionary in isl.camps:
			for gp: Vector3 in cp["guards"]:
				land_pts.append(["lính trại", gp])  # no-tr
		for ch: Dictionary in isl.chests:
			land_pts.append(["rương", (ch["node"] as Node3D).global_position])  # no-tr
		for tw: Dictionary in isl.towers:
			land_pts.append(["tháp", tw["base"]])  # no-tr
		for n: Node in isl.npcs:
			land_pts.append(["dân", (n as Node3D).global_position])  # no-tr
		for lp: Array in land_pts:
			var q: Vector3 = lp[1]
			var on_pier := isl.has_port and absf(q.y - Island.PIER_Y) < 0.3     # người đứng trên cầu tàu / kè
			if not on_pier and terrain_height(q) < 0.3 and isl.biome != "reef" and not (main and mainland.surface_height(q.x, q.z) > 0.3):
				bad.append("%s: %s dưới nước (%.1f)" % [id, lp[0], terrain_height(q)])  # no-tr
		var want_chests := int(isl.def.get("chests", 0))
		if want_chests > 0 and isl.chests.size() < want_chests:
			bad.append("%s: thiếu rương %d/%d" % [id, isl.chests.size(), want_chests])  # no-tr
		if isl.biome == "" and not isl.has_port and not main and bool(isl.def.get("camp", true)) and isl.camps.is_empty():
			bad.append("%s: không dựng được trại" % id)  # no-tr
		if main:
			continue
		if Game.edge_dist(isl.position) + isl.bound > Game.WORLD_RADIUS - 300.0:
			bad.append("%s: ra mép hải đồ" % id)  # no-tr
		# Không đè đảo khác / lục địa; đo đất thật.
		var lo := Vector2(1e9, 1e9)
		var hi := Vector2(-1e9, -1e9)
		var side := Vector2(-isl.axis.y, isl.axis.x)
		for q2: Vector2 in isl.outline:
			var l := q2 - Vector2(isl.position.x, isl.position.z)
			var uv := Vector2(l.dot(isl.axis), l.dot(side))
			lo = lo.min(uv)
			hi = hi.max(uv)
			if mainland.sdist(q2.x, q2.y) > -200.0:
				bad.append("%s: chạm lục địa" % id)  # no-tr
				break
		for o: Island in islands:
			if o == isl:
				continue
			for q3: Vector2 in isl.outline:
				if o.near(Vector3(q3.x, 0, q3.y), 120.0):
					bad.append("%s đè %s" % [id, o.def["id"]])  # no-tr
					break
		var sz := hi - lo
		print("BIGMAP đảo ", id, " dài=", int(sz.x), " rộng=", int(sz.y), " tỉ lệ=", snappedf(sz.x / maxf(sz.y, 1.0), 0.01), " nhà=", isl.houses_built, " trại=", isl.camps.size(), " rương=", isl.chests.size())  # no-tr
	var sea_pts: Array = [["mốc thử 1", Vector3(600, 0, -300)], ["mốc thử 2", Vector3(600, 0, -1200)]]  # no-tr
	for sd2: Dictionary in DIVE_SITES:
		sea_pts.append([sd2["id"], Vector3(float(sd2["x"]), 0, float(sd2["z"]))])
	for hz: Dictionary in Hunt.ZONES:
		sea_pts.append([hz["id"], hz["pos"]])
	for l2: Dictionary in Bottles.LETTERS:
		if l2.has("sea"):
			sea_pts.append([l2["id"], Vector3((l2["sea"] as Vector2).x, 0, (l2["sea"] as Vector2).y)])
	for lid: String in ["bach_cot", "lua_do", "suong_ma"]:
		sea_pts.append([lid, Legends.lair(lid)])
	for sp: Array in sea_pts:
		var p: Vector3 = sp[1]
		if not is_open_sea(p, 100.0) or land_height(p) > -8.0 or Game.edge_dist(p) > Game.WORLD_RADIUS - 300.0:
			bad.append("%s: không phải biển trống (đáy %.1f)" % [sp[0], land_height(p)])  # no-tr
	for rid: String in Ruins.ORDER:
		if not Ruins.spots.has(rid):
			bad.append("công trình cổ %s không có chỗ" % rid)  # no-tr
	# Save cũ: chỗ đào phải nằm trên đất.
	var digs: Array = []
	for hid: String in Charts.places:
		if Charts.places[hid]["kind"] == "kho":
			digs.append([hid, Vector3(Charts.places[hid]["at"].x, 0, Charts.places[hid]["at"].y)])
	for q: Dictionary in Game.quests.get("active", []):
		if str(q.get("kind", "")) == "treasure" and q.has("pos"):
			var a3: Array = q["pos"]
			digs.append(["nhiệm vụ " + str(q.get("island", "")), Vector3(float(a3[0]), 0, float(a3[2]))])  # no-tr
	for dg: Array in digs:
		print("BIGMAP chỗ đào ", dg[0], " cao=", snappedf(terrain_height(dg[1]), 0.1))  # no-tr
		if terrain_height(dg[1]) < 1.5:
			bad.append("chỗ đào %s dưới nước" % dg[0])  # no-tr
	print("BIGMAP đảo=", islands.size(), " điểm biển=", sea_pts.size(), " cảng tới đích, tìm đường ", Time.get_ticks_msec() - t0, " ms, bán kính ", Game.WORLD_RADIUS)  # no-tr
	for b: String in bad:
		print("BIGMAP LỖI ", b)  # no-tr
	print("BIGMAP OK" if bad.is_empty() else "BIGMAP FAIL %d" % bad.size())
	if OS.get_environment("GM_SHOT") != "":
		for isl_k: Island in islands:
			Game.discovered.append(str(isl_k.def["id"]))
		Game.fog.reveal_all()
		hud.toggle_map()
		await _wait(0.6)
		await _shot("map")
		hud.toggle_map()
		hud.visible = false
		var cam := Camera3D.new()
		add_child(cam)
		cam.far = 7000.0
		cam.fov = 50.0
		var names := OS.get_environment("GM_ISLS") if OS.has_environment("GM_ISLS") else "binh_minh,dua_xiem"
		for nm: String in names.split(","):
			for isl_s: Island in islands:
				if str(isl_s.def["id"]) != nm:
					continue
				if daynight != null:
					daynight.call("set_hour", 11.0)
				weather.call("set_state", "clear", true)
				var up := Vector3(-isl_s.axis.y, 0, isl_s.axis.x)
				if isl_s.has_port:
					up = -Vector3(isl_s.port_dir.x, 0, isl_s.port_dir.y)
				var h := isl_s.bound * 2.0
				cam.look_at_from_position(isl_s.position + Vector3(0, h, 0), isl_s.position, up)
				cam.make_current()
				for v in isl_s.find_children("*", "GeometryInstance3D", true, false):
					(v as GeometryInstance3D).visibility_range_end = 0.0
					if v.name == "TerrainFar":
						(v as GeometryInstance3D).visible = false
					if v is MultiMeshInstance3D and (v as GeometryInstance3D).visibility_range_begin > 0.0:
						(v as GeometryInstance3D).visible = false
					else:
						(v as GeometryInstance3D).visibility_range_begin = 0.0
				_env.fog_enabled = false
				await _wait(1.5)
				await _shot(nm)
				if isl_s.has_port:
					# Nhìn bến và phố từ ngoài nước, tầm thấp.
					var o3 := Vector3(isl_s.port_dir.x, 0, isl_s.port_dir.y)
					var s3 := Vector3(-isl_s.port_dir.y, 0, isl_s.port_dir.x)
					var tc3 := isl_s.position + Vector3(isl_s.town_center.x, 3.0, isl_s.town_center.y)
					cam.look_at_from_position(tc3 + o3 * 105.0 + s3 * 40.0 + Vector3(0, 32.0, 0), tc3 + s3 * 110.0, Vector3.UP)
					await _wait(1.0)
					await _shot(nm + "_ben")
	get_tree().quit()


## FPS trung bình và khung hình tệ nhất (ms) trong secs giây.
func _frame_stats(secs: float) -> String:
	var t0 := Time.get_ticks_usec()
	var last := t0
	var frames := 0
	var worst := 0.0
	var over := 0
	while Time.get_ticks_usec() - t0 < int(secs * 1000000.0):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		frames += 1
		worst = maxf(worst, ms)
		if ms > 25.0:
			over += 1
			if OS.get_environment("GM_HITCH") != "" and over <= 12:
				print("  HITCH t=%.2fs %.1fms jobs=%d running=%d" % [(now - t0) / 1000000.0, ms, int(mainland.stats["jobs"]), mainland._running.size()])
	var sec := (Time.get_ticks_usec() - t0) / 1000000.0
	return "fps=%.1f worst=%.1fms frames>25ms=%d draw=%d prim=%dk" % [frames / sec, worst, over,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000]


## Kịch bản econ (I2): tàu mình và một tàu thường của phe fac neo song song cách dist m, hai bên nã hết mạn
## mỗi khi nạp xong. Trả về giây tới lúc tàu địch chìm và phần máu thân mình mất (đo sức pháo thật, cả tỉ lệ trúng).
## upg = cấp giáp / pháo / nạp / buồm, home = cấp xưởng / lò ở căn cứ.
func _econ_broadside(ship_id: String, upg: int, home: int, fac: String, arena: Vector3, dist := 150.0) -> Dictionary:
	for e_v in enemies.duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	enemies.clear()
	Game.upgrades = {}
	for u: String in ["giap", "phao", "nap", "buom"]:
		Game.upgrades[u] = upg
	Game.home = {"xuong": home, "lo": home}
	Game.current = ship_id
	Game.hp_frac = 1.0
	_spawn_player_ship(Transform3D(Basis.IDENTITY, arena))
	_enter_sail()
	var me := player_ship
	me.ammo_limited = false              # trận đo sức pháo (kiểm thử): không tính kho đạn
	me.anchored = true
	Game.crew = []
	Crew.hire(999, me.crew_max)
	on_crew_hired()
	Game.morale = 100.0
	spawn_tier = Game.ship_index(ship_id)      # đo cân bằng: địch ngang cỡ
	var foe := _spawn_enemy(true, fac)
	spawn_tier = -1
	if foe == null:
		return {"result": "no_spawn"}
	foe.global_position = me.global_position + me.right() * dist
	foe.rotation.y = me.rotation.y
	foe.anchored = true
	foe.sail_level = 0
	(foe.get_meta("ai") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	combat_manual = true      # tàu buôn chưa thù mình: không bật chiến đấu thì cửa pháo đóng, bắn được một loạt rồi thôi
	await _wait(1.0)
	var men0 := Game.crew.size()
	var t := 0.0
	while t < 400.0:
		await _wait(0.1)
		t += 0.1
		for e_v in enemies.duplicate():
			if is_instance_valid(e_v) and e_v != foe:
				enemies.erase(e_v)
				(e_v as Node).queue_free()
		if not is_instance_valid(foe) or foe.sinking or not is_instance_valid(me) or me.sinking:
			break
		foe.global_position = me.global_position + me.right() * dist
		if me.can_fire(1):
			me.fire(1, foe.global_position, 2.0)
		if foe.can_fire(0):
			foe.fire(0, me.global_position, 2.0)
	var out := {"t": snappedf(t, 0.1), "won": is_instance_valid(foe) and foe.sinking, "tier": int(foe.get_meta("tier", 0)) if is_instance_valid(foe) else -1,
		"lost": snappedf(1.0 - me.hp / me.max_hp, 0.01) if is_instance_valid(me) and not me.sinking else 1.0,
		"foe": snappedf(foe.hp / foe.max_hp, 0.01) if is_instance_valid(foe) else 0.0, "crew": "%d/%d" % [Game.crew.size(), men0]}
	if is_instance_valid(foe):
		enemies.erase(foe)
		foe.queue_free()
	await _wait(0.5)
	if float(out["lost"]) >= 1.0:
		# Mình chìm: chờ tàu mới hồi sinh xong, kẻo trận sau bị nó đè lên (thua oan ở giây thứ 4).
		for k in 300:
			if is_instance_valid(player_ship) and player_ship != me and not _dead:
				break
			await _wait(0.1)
		await _wait(1.0)
	return out


## Thử hiệu ứng: tàu mình đứng yên giữa biển, hai tàu địch neo hai bên mạn (cách dist m), không chìm.
func _fx_stage(dist: float) -> Array:
	_test_ship()
	await _wait(0.5)
	var sb := player_ship
	for e_v in enemies.duplicate():
		(e_v as Node).queue_free()
	enemies.clear()
	_general_t = 1e9
	_sea_t = 1e9
	weather.call("set_state", "clear", true)
	sb.global_position = Vector3(600, 0, -1200)
	sb.rotation.y = 0.0
	_enter_sail()
	sb.anchored = true
	sb.max_hp = 1e6
	sb.hp = 1e6
	var foes: Array = []
	for side: float in [-1.0, 1.0]:
		_spawn_enemy(true, "pirate")
		var en: Ship = enemies.back()
		en.max_hp = 1e6
		en.hp = 1e6
		en.global_position = sb.global_position + sb.right() * side * dist
		en.rotation.y = sb.rotation.y
		en.anchored = true
		en.sail_level = 0
		(en.get_meta("ai") as Node).process_mode = Node.PROCESS_MODE_DISABLED
		foes.append(en)
	cam_yaw = 0.7
	cam_pitch = 0.22
	cam_dist = 75.0
	await _wait(1.0)
	return foes


## Đo 2.5 giây: FPS, thời gian CPU dựng khung vẽ, thời gian _process trung bình, khung chậm nhất.
## AR5: hai chỗ đứng của dinh thự cho GM_SCENE=fps: ngoài sân nhìn vào nhà, và trong sảnh.
func _fps_manor(isl: Island) -> void:
	var h := {}
	for q: Dictionary in isl.homes:
		if HouseShell.manor(q):
			h = q
	if h.is_empty():
		return
	var xf := halls.homes.frame_of(isl, h)
	for q: Array in [["dinhthu_san", Vector3(-9, 0.1, 14), Vector3(0.6, 0, -1)], ["dinhthu", Vector3(0, 0.05, 5.6), Vector3(0, 0, -1)]]:
		character.place(xf * (q[1] as Vector3), 0.0)
		halls.homes.build_now(isl, h)
		var d := xf.basis * (q[2] as Vector3)
		character.cam_yaw = atan2(-d.x, -d.z)
		character.cam_pitch = -0.12
		await _wait(2.0)
		print("FPSCENE ", q[0], " ", await _measure())
		if OS.get_environment("GM_SHOT") != "":
			await _shot(str(q[0]))
	Game.notoriety = 0.0


func _fx_measure() -> String:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await _wait(0.3)
	var t0 := Time.get_ticks_usec()
	var frames := 0
	var cpu := 0.0
	var proc := 0.0
	var worst := 0.0
	var last := t0
	while Time.get_ticks_usec() - t0 < 2500000:
		await get_tree().process_frame
		frames += 1
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	var sec := (Time.get_ticks_usec() - t0) / 1000000.0
	return "fps=%.1f render_cpu=%.2fms process=%.2fms worst_frame=%.1fms draw=%d nodes=%d" % [frames / sec, cpu / frames, proc / frames, worst,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), get_tree().get_node_count()]


## Mọi tàu trong danh sách nạp đầy và bắn liên tục vào nhau trong secs giây (chạy song song, không cần await).
func _fx_barrage(ships: Array, secs: float) -> void:
	var t := 0.0
	var k := 0
	while t < secs:
		for i in ships.size():
			var s: Ship = ships[i]
			if not is_instance_valid(s):
				continue
			var tgt: Ship = ships[(i + 1 + k) % ships.size()]
			if tgt == s:
				tgt = ships[(i + 2 + k) % ships.size()]
			var side := 1 if s.to_local(tgt.global_position).x > 0.0 else 0
			for g in s.gun_side.size():
				s.gun_loaded[side][g] = true
				s.gun_broken[side][g] = false
			s.fire(side, tgt.global_position, 1.0)
			s.hp = s.max_hp
		k += 1
		await _wait(1.5)
		t += 1.5


func _tops(s: Ship) -> Array:
	return s.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.alive and str(c.station.get("kind", "")) == "top")


func _new_sniper_if_none(s: Ship) -> void:
	if not _tops(s).is_empty():
		return
	var st: Dictionary = (s.get_meta("stations") as Array).filter(func(q: Dictionary) -> bool: return str(q.kind) == "top")[0]
	var nf := Fighter.spawn(self, s.visual, st.pos, "enemy", HumanOutfit.quan(s.nation, "linh"), s, Sniper.new()) as Sniper
	nf.job = "station"
	nf.assign(st)
	nf.setup()
	nf.set_meta("home", s)
	s.crew.append(nf)


## Lính bắn tỉa trên cột buồm. Chạy với GM_SHIP=thuyen_chai (tàu nhỏ) và GM_SHIP=than_phong (tàu lớn).
func _test_snipers() -> void:
	_test_ship()
	await _wait(0.5)
	var sm := player_ship
	sm.global_position = Vector3(600, 0, -300)
	sm.rotation.y = 0.0
	Crew.hire(999, sm.crew_max)
	_spawn_player_crew(sm)
	for e_v in enemies.duplicate():
		(e_v as Node).queue_free()
	enemies.clear()
	var em := _spawn_enemy(true, "pirate")
	em.rotation.y = 0.0
	em.global_position = sm.global_position + Vector3(sm.half_beam + em.half_beam + 18.0, 0, 0)
	(em.get_meta("ai") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	em.sail_level = 0
	em.speed = 0.0
	_force_alarm = true
	await _wait(1.0)
	var bad: Array = []
	for sh: Ship in [sm, em]:
		var want := sh.mast_list.size() + (2 if int(sh.prof.n) >= 3 else 0)
		var tops := _tops(sh)
		var armed := tops.filter(func(c: Fighter) -> bool: return c.human.gun_id == "sung_truong" and c.human.weapon == "pistol" and c.position.y > ShipLayout.floor_y(sh.prof, c.position.x, c.position.z) + 4.0).size()
		print("SNIPERS ship=", sh.spec["id"], " n=", sh.prof.n, " masts=", sh.mast_list.size(), " tops=", tops.size(), " want=", want, " armed=", armed)
		if tops.size() != want or armed != want:
			bad.append("count " + str(sh.spec["id"]))
	var eye: Array = [sm, em]
	_mate_hold_fire = true   # U7: rời lái thì phó tự nã pháo; ở đây chỉ đo xạ thủ
	# Đứng xa 30 m: hai bên đều bắn.
	character.hp = 99999.0
	character.max_hp = 99999.0
	Sniper.shots_enemy = 0
	Sniper.shots_crew = 0
	Sniper.warnings = 0
	var foes0 := em.crew.filter(func(c: Fighter) -> bool: return c.alive).size()
	var mine0 := Game.crew.size()
	var deck_z := ShipLayout.z_of(sm.prof, 0.34)
	var deck_at := Vector3(0.9, ShipLayout.floor_y(sm.prof, 0.9, deck_z), deck_z)
	_enter_deck(deck_at, -PI * 0.5)
	# Phần này chỉ đo việc bắn: không cho xạ thủ chết.
	for sh0: Ship in eye:
		for c0: Fighter in _tops(sh0):
			c0.hp = 99999.0
	# Xạ thủ chọn ngẫu nhiên người chơi / thuỷ thủ: chờ tới khi đủ cả ba sự kiện, tối đa 80 giây.
	for i9 in 160:
		await _wait(0.5)
		if i9 >= 40 and Sniper.shots_enemy >= 1 and Sniper.shots_crew >= 1 and Sniper.warnings >= 1:
			break
	print("SNIPERS volley enemy_shots=", Sniper.shots_enemy, " crew_shots=", Sniper.shots_crew, " warnings=", Sniper.warnings,
		" foes ", foes0, "->", em.crew.filter(func(c: Fighter) -> bool: return c.alive).size(), " mine ", mine0, "->", Game.crew.size())
	if Sniper.shots_enemy < 1 or Sniper.shots_crew < 1 or Sniper.warnings < 1:
		bad.append("volley")
	if OS.get_environment("GM_SHOT") != "":
		var at_top: Fighter = _tops(em)[0]
		var cam := Camera3D.new()
		add_child(cam)
		# Nhìn từ trên tàu mình sang: các chòi bên địch.
		cam.fov = 55.0
		cam.global_position = sm.global_position + Vector3(-4.0, at_top.global_position.y * 0.6, 10.0)
		cam.look_at(Vector3(em.global_position.x, at_top.global_position.y * 0.8, em.global_position.z))
		cam.current = true
		await _wait(0.5)
		await _shot("xa")
		cam.fov = 40.0
		for view: Array in [["dich", em, -1.0], ["minh", sm, 1.0]]:
			var who: Fighter = _tops(view[1])[0]
			cam.global_position = who.global_position + Vector3(float(view[2]) * 7.0, 1.6, 3.0)
			cam.look_at(who.global_position + Vector3(0, 1.0, 0))
			cam.current = true
			await _wait(0.3)
			await _shot(str(view[0]))
		# Đang ngắm người chơi (ánh chớp cảnh báo), nhìn từ chỗ người chơi.
		for c: Fighter in em.crew:
			if c != at_top and c.station.get("kind", "") != "top":
				c.process_mode = Node.PROCESS_MODE_DISABLED
		(at_top as Sniper).aim_at(character)
		cam.global_position = character.global_position + Vector3(-2.5, 2.2, 1.2)
		cam.fov = 45.0
		cam.look_at(at_top.global_position + Vector3(0, 0.8, 0))
		await _wait(1.0)
		await _shot("ngam")
		cam.queue_free()
		character.camera.current = true
	# Tắt xạ thủ, thử từng tình huống né một.
	var all_tops: Array = []
	for sh2: Ship in eye:
		all_tops.append_array(_tops(sh2))
	for c2: Fighter in all_tops:
		(c2 as Sniper)._drop_aim()
		(c2 as Sniper).reload_t = 999.0
		c2.hp = c2.max_hp
	var sn: Sniper = _tops(em)[0]
	Sniper.sure_hit = true
	em.alarm = true
	# Lính bắn ở lan can không được chen vào phép đo né đạn.
	for sh3: Ship in eye:
		for c4: Fighter in sh3.crew:
			c4.musket_t = 9999.0
	var results: Array = []
	for how: String in ["dung", "lan", "nap", "chay"]:
		character.hp = 100.0
		character.max_hp = 100.0
		character.crouching = false
		var hw := ShipLayout.deck_half_width(sm.prof, deck_z)
		var x := hw - 0.4 if how == "nap" else 0.9
		character.local = Vector3(x, ShipLayout.floor_y(sm.prof, x, deck_z), deck_z)
		character.position = character.local
		await _wait(0.3)
		sn.reload_t = 999.0
		sn.aim_at(character)
		await _wait(Sniper.AIM_PLAYER - 0.25)
		if how == "nap":
			character.crouching = true
		if how == "chay":
			character.local += Vector3(0, 0, 2.0)
			character.position = character.local
		if how == "lan":
			character.rolling = true
			character.set("_roll_t", 0.0)
		await _wait(0.45)
		results.append(100.0 - character.hp)
		character.rolling = false
		await _wait(0.8)
	character.crouching = false
	print("SNIPERS dodge stand/roll/cover/run dmg=", results)
	if results != [Sniper.DMG_PLAYER, 0.0, 0.0, 0.0]:
		bad.append("dodge " + str(results))
	# Người chơi bắn hạ xạ thủ địch: xác rơi xuống boong.
	character.hp = 99999.0
	var vic: Sniper = sn
	var y0 := vic.position.y
	var from := vic.global_position + Vector3(-3.0, -1.0, 0.0)
	player_shot(from, (vic.global_position + Vector3(0, 1.05, 0) - from).normalized(), float(Weapons.GUNS["sung_ngan"].dmg), 140.0)
	await _wait(3.0)
	var floor_at := ShipLayout.floor_y(em.prof, vic.position.x, vic.position.z)
	print("SNIPERS shot alive=", vic.alive, " y ", snappedf(y0, 0.1), "->", snappedf(vic.position.y, 0.1), " floor=", snappedf(floor_at, 0.1))
	if vic.alive or vic.position.y > y0 - 4.0:
		bad.append("fall")
	# Leo lên chòi đánh tay đôi (tàu nhỏ: xạ thủ duy nhất vừa bị bắn nên dựng người khác).
	_new_sniper_if_none(em)
	var alive_tops := _tops(em)
	var duel: Sniper = alive_tops[0]
	var mast: Dictionary = em.mast_list[int(duel.station.mast)]
	mode = Mode.FOOT
	character.set_active(true)
	character.enter_ship(em, ShipLayout.shroud_foot(em.prof, mast, -1.0), "deck", 0.0)
	var path := ShipLayout.shroud_path(em.prof, mast, -1.0)
	character.start_climb(path[0], path[1], "mast", false, mast)
	character._end_climb(true)
	character.hp = 100.0
	duel.reload_t = 999.0
	await _wait(3.0)
	var seen := foes_of(character).has(duel)
	var stabbed := 100.0 - character.hp
	var swings := 0
	while duel.alive and swings < 6:
		character.attack()
		swings += 1
		await _wait(0.8)
	print("SNIPERS duel level=", character.level, " in_foes=", seen, " stabbed=", stabbed, " swings=", swings, " dead=", not duel.alive)
	if not seen or stabbed <= 0.0 or duel.alive:
		bad.append("duel")
	# Áp mạn: xạ thủ bắn thuỷ thủ đánh sang.
	_enter_sail()
	_new_sniper_if_none(em)
	all_tops = _tops(sm) + _tops(em)
	em.hp = em.max_hp * 0.3
	_start_boarding(em)
	for c3: Fighter in all_tops:
		if c3.alive:
			(c3 as Sniper).reload_t = 1.0
	em.morale = 100.0
	Sniper.shots_enemy = 0
	Sniper.shots_crew = 0
	await _wait(12.0)
	print("SNIPERS boarding enemy_shots=", Sniper.shots_enemy, " crew_shots=", Sniper.shots_crew, " enemy_tops=", _tops(em).size())
	if Sniper.shots_crew < 1 or (not _tops(em).is_empty() and Sniper.shots_enemy < 1):
		bad.append("boarding")
	# Địch đầu hàng thì xạ thủ buông súng.
	if not _boarding.is_empty():
		_boarding["done"] = true
		_boarding["t"] = -30.0
		await _wait(0.5)
		var armed_left := _tops(em).filter(func(c: Fighter) -> bool: return c.team == "enemy").size()
		print("SNIPERS surrender enemy_tops_armed=", armed_left)
		if armed_left > 0:
			bad.append("surrender")
	Sniper.sure_hit = false
	print("SNIPERS ", "OK" if bad.is_empty() else "FAIL " + str(bad))


func _test_ship() -> void:
	var id := OS.get_environment("GM_SHIP")
	if id != "":
		Game.add_gold(999999)
		shop_buy(id)


func _test_box(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	b.add_child(mi)
	add_child(b)
	b.global_position = at
	return b


func _test_guard(at: Vector3) -> Fighter:
	var f := Fighter.spawn(self, self, Vector3(at.x, terrain_height(at), at.z), "enemy", "pirate")
	f.rotation.y = 0.0
	_island_fighters.append(f)
	return f


func _test_land_wild() -> Island:
	var isl: Island = islands[5]
	player_ship.global_position = isl.position + Vector3(isl.extent(Vector2.RIGHT) + 40.0, 0, 0)
	player_ship.anchored = false
	await _wait(0.5)
	_land_opt = _compute_land_option()
	if not _land_opt.is_empty():
		var opt := _land_opt
		_do_land(opt)
		# (thay cho đoạn bơi vào bờ)
		var pt: Vector3 = opt["point"]
		var dir: Vector3 = opt["dir"]
		var q := pt + dir * 6.0
		character.place(Vector3(q.x, terrain_height(q) + 0.4, q.z), atan2(-dir.x, -dir.z))
	await _wait(0.5)
	return isl


## Thử thú hoang: điểm đất hợp với loài kind gần p (lan dần ra ngoài), có độ cao mặt đất.
func _wild_spot(isl: Island, p: Vector3, kind: String, min_r := 3.0) -> Vector3:
	for r in range(int(min_r), 80, 2):
		for k in 24:
			var a := TAU * k / 24.0
			var q := p + Vector3(cos(a), 0, sin(a)) * r
			if wildlife.ground_ok(isl, q, kind):
				return Vector3(q.x, isl.ground_y(q.x, q.z), q.z)
	return p


## Thử thú hoang: đặt nhân vật lên một chỗ đất bằng trên đảo (không qua bơi vào bờ).
func _test_stand_on(isl: Island) -> Vector3:
	var best := isl.position
	for k in 72:
		var a := TAU * k / 72.0
		for f: float in [0.35, 0.5, 0.25, 0.6]:
			var q := isl.position + Vector3(cos(a), 0, sin(a)) * isl.rim(a) * f
			var h := isl.ground_y(q.x, q.z)
			if h > 5.0 and h < 14.0 and wildlife.ground_ok(isl, q, "nai") and isl.grass_at(q.x, q.z).size() > 0:
				best = Vector3(q.x, h, q.z)
				break
		if best != isl.position:
			break
	_enter_deck(ShipLayout.gangway(player_ship.prof, 1.0), 0.0)
	character.place(best + Vector3(0, 0.4, 0), 0.0)
	await _wait(0.5)
	return best


## Thử thú hoang: xoay camera nhân vật nhìn thẳng vào điểm at.
func _look_at_point(at: Vector3) -> void:
	for i in 3:
		var d := (at - character.camera.global_position).normalized()
		character.cam_yaw = atan2(-d.x, -d.z)
		character.cam_pitch = asin(clampf(d.y, -0.9, 0.9))
		await _wait(0.15)


## Thử thú hoang: thả ~15 con vào chỗ dày khối nhất của đảo (trees = chỉ tính thân cây / đá tròn, không thì tính
## tường / nhà / bậc đá), làm chúng chạy tán loạn secs giây, in độ lún sâu nhất vào vật thể + chụp ảnh.
func _wild_run_through(wi: Island, trees: bool, secs: float, tag: String) -> void:
	wildlife.clear_all()
	await _wait(0.2)
	var grid: Dictionary = wi.get("_obs_grid")
	var fc := wi.position
	var best_n := -1
	for k0: Vector2i in grid:
		var cc0 := Vector3(wi.position.x + (k0.x + 0.5) * Island.OBS_CELL, 0, wi.position.z + (k0.y + 0.5) * Island.OBS_CELL)
		if not wildlife.ground_ok(wi, cc0, "nai"):
			continue
		var dens := 0
		for ox in range(-1, 2):
			for oz in range(-1, 2):
				for ob0: Array in grid.get(k0 + Vector2i(ox, oz), []):
					if (int(ob0[0]) == 0) == trees:
						dens += 1
		if dens > best_n:
			best_n = dens
			fc = cc0
	var trunks := 0
	for ob: Array in wi.obstacles:
		if Vector2(float(ob[1]) + wi.position.x - fc.x, float(ob[2]) + wi.position.z - fc.z).length() < 15.0:
			trunks += 1
	wildlife.enabled = true          # đàn thường quanh người vẫn sinh: đo chi phí với ~20 con
	var ppos := fc + Vector3(28, 0, 0)
	character.place(Vector3(ppos.x, terrain_height(ppos) + 0.3, ppos.z), 0.0)
	var forest: Array = []
	for fk: Array in [["nai", 4], ["lon", 3], ["khi", 3], ["de", 2], ["nai", 3]]:
		forest.append_array(wildlife.spawn_herd(wi, str(fk[0]), _wild_spot(wi, fc, str(fk[0]), 0.0), int(fk[1])))
	await _wait(0.2)
	forest = forest.filter(func(a: Variant) -> bool: return is_instance_valid(a))
	var start_pos := {}
	var last_pos := {}
	var path_len := 0.0
	var stuck := 0
	for a_v in forest:
		start_pos[a_v] = (a_v as Animal).global_position
		last_pos[a_v] = (a_v as Animal).global_position
	var worst_pen := 0.0
	var worst_kind := ""
	var touches := 0
	var buried := 0
	var overlap := 0.0
	var samples := 0
	var cost_max := 0.0
	var coll_max := 0.0
	var cost_sum := 0.0
	var coll_sum := 0.0
	var ticks := 0
	var t_f := 0.0
	var scare_t := 0.0
	var shot_done := false
	while t_f < secs:
		if t_f >= scare_t:
			scare_t += 2.5
			var a9 := randf() * TAU
			var from9 := fc + Vector3(cos(a9), 0, sin(a9)) * 12.0
			wildlife.on_gunshot(from9)
			for a_v in forest:
				if is_instance_valid(a_v) and (a_v as Animal).alive and (a_v as Animal).state != "flee":
					(a_v as Animal).flee_from(from9, 3.0)
		await _wait(0.25)
		t_f += 0.25
		cost_max = maxf(cost_max, wildlife.cost_us)
		coll_max = maxf(coll_max, wildlife.collide_us)
		cost_sum += wildlife.cost_us
		coll_sum += wildlife.collide_us
		ticks += 1
		for a_v in forest:
			if is_instance_valid(a_v) and last_pos.has(a_v):
				var step := (a_v as Animal).global_position.distance_to(last_pos[a_v])
				path_len += step
				if (a_v as Animal).alive and (a_v as Animal).state == "flee" and step < 0.15:
					stuck += 1
				last_pos[a_v] = (a_v as Animal).global_position
		for a_v in wildlife.animals:
			if not is_instance_valid(a_v):
				continue
			var an9: Animal = a_v
			var pen := an9.penetration()
			samples += 1
			# Đối chứng bằng va chạm vật lý thật: thả tia từ trên xuống tâm từng vòng thân; chạm một mặt
			# cao hơn đất 0,3–1,6 m (ngang thân thú, không tính đầu cột / sàn tháp ở trên cao) = thú lọt trong khối.
			for c8: Array in an9.body_circles():
				var cp8 := an9.global_position + an9.facing_dir() * float(c8[0])
				var q8 := PhysicsRayQueryParameters3D.create(cp8 + Vector3(0, 6.0, 0), cp8 + Vector3(0, -1.0, 0), 1)
				var h8 := get_world_3d().direct_space_state.intersect_ray(q8)
				var g8 := wi.ground_y(cp8.x, cp8.z)
				if not h8.is_empty() and (h8["position"] as Vector3).y > g8 + 0.3 and (h8["position"] as Vector3).y < g8 + 1.6:
					buried += 1
					break
			if pen > worst_pen:
				worst_pen = pen
				worst_kind = an9.kind
			if an9.alive and not an9.far:
				for b_v in wildlife.animals:
					if b_v == a_v or not is_instance_valid(b_v) or not (b_v as Animal).alive:
						continue
					var bn: Animal = b_v
					if bn.global_position.distance_to(an9.global_position) > 6.0:
						continue
					for c5: Array in an9.body_circles():
						for c6: Array in bn.body_circles():
							var dd := (an9.global_position + an9.facing_dir() * float(c5[0])) - (bn.global_position + bn.facing_dir() * float(c6[0]))
							dd.y = 0.0
							overlap = maxf(overlap, float(c5[1]) + float(c6[1]) - dd.length())
			for c9: Array in an9.body_circles(0.12):
				var cp9 := an9.global_position + an9.facing_dir() * float(c9[0])
				if wi.obstacle_depth(cp9.x, cp9.z, float(c9[1])) > 0.0:
					touches += 1
					break
		if not shot_done and t_f >= 1.5:
			# Chụp: đứng sau con thú gần chướng ngại nhất, nhìn qua nó.
			var tgt: Animal = null
			for a_v in forest:
				if is_instance_valid(a_v) and (a_v as Animal).alive:
					tgt = a_v
					break
			if tgt != null:
				shot_done = true
				if _photo_cam == null:
					_photo_cam = Camera3D.new()
					_photo_cam.fov = 60.0
					add_child(_photo_cam)
				var tp := tgt.global_position
				var away := (tp - fc)
				away.y = 0.0
				away = away.normalized() if away.length() > 0.5 else Vector3(1, 0, 0)
				var cpos := tp + away * 7.0 + Vector3(away.z, 0, -away.x) * 2.0
				_photo_cam.global_position = Vector3(cpos.x, maxf(terrain_height(cpos), tp.y) + 2.6, cpos.z)
				_photo_cam.look_at(Vector3(fc.x, tp.y + 0.6, fc.z))
				_photo_cam.current = true
				await _wait(0.1)
				await _shot(tag)
				_photo_done()
	var travelled := 0.0
	for a_v in forest:
		if is_instance_valid(a_v) and start_pos.has(a_v):
			travelled += (a_v as Animal).global_position.distance_to(start_pos[a_v])
	print("WILD ", tag, " obstacles_within15m=", trunks, " animals=", forest.size(), " samples=", samples, " near_obstacle(<12cm)=", touches,
		" max_penetration=", snappedf(worst_pen, 0.001), " m (", worst_kind, ") buried_by_physics_ray=", buried, " max_animal_overlap=", snappedf(overlap, 0.01), " m avg_travel=", snappedf(travelled / maxf(1.0, forest.size()), 0.1), " m avg_path=", snappedf(path_len / maxf(1.0, forest.size()), 0.1), " stuck_samples=", stuck,
		" wildlife_cpu avg/max=", snappedf(cost_sum / maxf(1.0, ticks) / 1000.0, 0.01), "/", snappedf(cost_max / 1000.0, 0.01),
		" ms/frame (chống xuyên avg/max ", snappedf(coll_sum / maxf(1.0, ticks) / 1000.0, 0.01), "/", snappedf(coll_max / 1000.0, 0.01), " ms) alive_total=", wildlife.animals.size())  # no-tr
	wildlife.enabled = false


## Thử thú hoang: con thú đứng yên cho chụp; camera riêng đặt chéo phía trước cách dist m (null để trả camera).
var _photo_cam: Camera3D = null


func _pose_animal(a: Animal, dist: float, side := 0.6, h := 1.4) -> void:
	a.tame = true
	a.set("_speed", 0.0)
	a.state = "idle"
	var fwd := a.facing_dir()
	var right := Vector3(fwd.z, 0, -fwd.x)
	var c := a.global_position + (fwd + right * side).normalized() * dist
	var back := c + (c - a.global_position).normalized() * 3.0
	character.place(Vector3(back.x, terrain_height(back) + 0.2, back.z), 0.0)
	if _photo_cam == null:
		_photo_cam = Camera3D.new()
		_photo_cam.fov = 55.0
		_photo_cam.near = 0.05
		_photo_cam.far = 3000.0
		add_child(_photo_cam)
	var cp := Vector3(c.x, maxf(terrain_height(c), 0.0) + h, c.z)
	_photo_cam.global_position = cp
	_photo_cam.look_at(a.global_position + Vector3(0, float(Animal.KINDS[a.kind]["h"]) * 0.7, 0))
	_photo_cam.current = true
	await _wait(0.5)


func _photo_done() -> void:
	if _photo_cam != null:
		_photo_cam.queue_free()
		_photo_cam = null
	character.camera.current = true


## Thử: đứng sát mạn tàu, hướng ra ngoài, giữ W và nhấn Space (nhảy qua lan can).
func _test_vault(side: float) -> void:
	var sh := character.ship
	if sh == null:
		return
	var z := character.local.z
	var hw := ShipLayout.deck_half_width(sh.prof, z)
	character.local = ShipLayout.move_on_deck(sh.prof, sh.obstacles, Vector3(side * (hw - 0.3), 0, z), Vector2.ZERO)
	character.position = character.local
	character.cam_yaw = -side * PI * 0.5
	Input.action_press("move_fwd")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_press("jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("jump")
	for i in 90:
		if i >= 16 and character.level not in ["swing", "hull", "mantle"]:
			break
		await _wait(0.1)
		if OS.get_environment("GM_DEBUG") != "":
			var who := "own" if character.ship == player_ship else ("none" if character.ship == null else "other")
			print("  vault t=", i, " level=", character.level, " ship=", who, " y=", snappedf(character.global_position.y, 0.01), " local=", character.local.snapped(Vector3.ONE * 0.01))
	Input.action_release("move_fwd")


# ---------- Thử móc câu áp mạn (GM_SCENE=grapple). GM_PART=low,high,raid,near ----------

## Máy quay nhìn hai tàu từ phía mũi, chếch trên.
func _gr_shot(e: Ship, suffix: String, at: Variant = null) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	var cam := _b2_cam(e, 30.0, 14.0)
	var mid := (player_ship.global_position + e.global_position) * 0.5 + Vector3.UP * 4.0
	var span := player_ship.global_position.distance_to(e.global_position) + player_ship.half_len
	if at == null:
		cam.look_at_from_position(mid + player_ship.forward() * (span * 0.9 + 12.0) + Vector3.UP * (span * 0.35 + 8.0), mid, Vector3.UP)
	else:
		cam.look_at_from_position((at as Vector3) + player_ship.forward() * 11.0 + Vector3.UP * 4.0, (at as Vector3) + Vector3.UP, Vector3.UP)
	await _b2_shot(cam, suffix)
	cam.queue_free()
	character.camera.current = true


## Ta quăng móc sang địch đang chéo hướng: kéo vào không đè nhau, tự đứng pháo, đu / bám sang, đánh tới thắng.
func _gr_attack(ok: Callable, mine_id: String, tier: int, th: float, tag: String) -> void:
	await _b2_reset(mine_id)
	if hud.modal == "plunder":
		plunder_choose("repair")
	var s := player_ship
	var e: Ship = await _b2_foe(tier)
	var far := s.half_beam + (e.half_len if absf(th) > 0.3 else e.half_beam) + 14.0
	e.global_position = s.global_position + s.right() * far + s.forward() * 10.0
	e.rotation.y = s.rotation.y + th
	await _wait(0.3)
	ok.call(_board_opt == e, tag + "_co_loi_moi_G")
	var ev := InputEventAction.new()
	ev.action = "board"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(0.1)
	ok.call(hauling() and mode == Mode.FOOT and character.ship == s and character.local.distance_to(ShipLayout.helm_pos(s.prof)) < 2.5, tag + "_buong_lai_dung_canh_banh_lai")
	if not hauling():
		return
	character.hp = 99999.0
	character.max_hp = 99999.0
	var g: Grapple = _boarding["grapple"]
	var side := float(_boarding["side"])
	for k in 2:
		_player_fire(k)
	_fire_mortar()
	ok.call(s._pending.is_empty(), tag + "_khong_ban_loat")
	var shots0 := Fighter.musket_shots
	# Tự đứng khẩu pháo mạn đang áp mà bắn.
	var gi := Vector2i(1 if side > 0.0 else 0, 0)
	man_gun(gi)
	s.gun_loaded[gi.x][gi.y] = true
	await _wait(0.3)
	# Pháo tầng dưới mở nắp mất một lúc mới bắn được.
	var shot_ok := false
	for i in 25:
		shot_ok = gun_at == gi and gun_fire()
		if shot_ok:
			break
		await _wait(0.2)
	ok.call(shot_ok, tag + "_tu_dung_phao_van_ban")
	await _wait(0.5)
	await _gr_shot(e, tag + "_1moc")
	var worst := 0.0
	var last := e.global_position
	var last_f := Engine.get_physics_frames()
	var overlapped := false
	var enemy_fired := false
	var t := 0.0
	var mid_shot := false
	while hauling() and not g.swingable() and t < 30.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var f := Engine.get_physics_frames()
		if f > last_f:
			worst = maxf(worst, e.global_position.distance_to(last) / float(f - last_f))
			last = e.global_position
			last_f = f
		overlapped = overlapped or g.overlap(g.pose(), 0.0)
		enemy_fired = enemy_fired or not e._pending.is_empty()
		if not mid_shot and t > 2.0:
			mid_shot = true
			await _gr_shot(e, tag + "_2keo")
			await _wait(0.3)
			last = e.global_position
			last_f = Engine.get_physics_frames()
	leave_gun()
	ok.call(g.swingable() and hauling(), tag + "_du_duoc_khi_chua_sat (gap=%.1f)" % g.gap())
	var gap_at := g.gap()
	# Đu sang khi còn hở.
	# Chỗ nhảy tránh chân dây chằng (nhấn Space ở đó là leo cột).
	var z := 0.0
	for k: float in [0.45, 0.4, 0.55, 0.35, 0.6]:
		z = ShipLayout.z_of(s.prof, k)
		var at := Vector3(side * (ShipLayout.deck_half_width(s.prof, z) - 0.3), 0, z)
		at.y = ShipLayout.floor_y(s.prof, at.x, z)
		if s.mast_list.all(func(m: Dictionary) -> bool: return at.distance_to(ShipLayout.shroud_foot(s.prof, m, side)) > 1.3):
			break
	_enter_deck(Vector3(side * (ShipLayout.deck_half_width(s.prof, z) - 0.8), ShipLayout.floor_y(s.prof, 0.0, z), z), -side * PI * 0.5)
	var levels := {}
	var swung := [false]
	var probe := func() -> void:
		var shot := false
		while is_inside_tree() and not swung[0]:
			await get_tree().physics_frame
			if not is_instance_valid(e):
				break
			levels[character.level] = true
			overlapped = overlapped or (hauling() and g.overlap(g.pose(), 0.0))
			if not shot and OS.get_environment("GM_SHOT") != "" and ((character.level == "hull") or (character.level == "swing" and float(character._swing.get("t", 0.0)) > 0.5)):
				shot = true
				await _gr_shot(e, tag + "_3du", character.global_position)
	probe.call()
	await _test_vault(side)
	swung[0] = true
	print("GRAPPLE ", tag, " gap_luc_du=", snappedf(gap_at, 0.1), " levels=", levels.keys(), " rise=", snappedf(BoardBattle.rise(s, e), 0.1))
	ok.call(character.ship == e and character.level == "deck", tag + "_sang_duoc_boong_dich")
	ok.call(levels.has("swing") and (BoardBattle.rise(s, e) <= Fighter.CLIMB_DH or levels.has("hull")), tag + "_du_day_roi_bam_leo")
	t = 0.0
	while hauling() and t < 30.0:
		await _wait(0.1)
		t += 0.1
		overlapped = overlapped or g.overlap(g.pose(), 0.0)
		enemy_fired = enemy_fired or not e._pending.is_empty()
	ok.call(not hauling() and absf(g.gap() - Grapple.JOIN_GAP) < 0.1, tag + "_keo_toi_sat")
	ok.call(not overlapped and worst < 0.25, tag + "_khong_de_nhau_keo_muot (buoc=%.3f)" % worst)
	ok.call(not enemy_fired, tag + "_dich_khong_ban_phao")
	ok.call(Fighter.musket_shots > shots0, tag + "_ban_sung_qua_lai")
	await _wait(4.0)
	await _gr_shot(e, tag + "_4sat")
	var battle: BoardBattle = _boarding["battle"]
	ok.call(battle.wave >= 1, tag + "_quan_bat_dau_sang")
	battle.release_all()
	t = 0.0
	while not _boarding.is_empty() and not bool(_boarding["done"]) and t < 60.0:
		for f_v in _boarding["foes"]:
			if is_instance_valid(f_v) and (f_v as Fighter).alive:
				(f_v as Fighter).hurt(999.0, null, "sword")
				break
		await _wait(0.1)
		t += 0.1
	await _wait(3.5)
	ok.call(_boarding.is_empty() and mode == Mode.SAIL and not player_ship.boarded and not is_instance_valid(g), tag + "_chiem_tau_thu_day")
	ok.call(is_instance_valid(e) and (e.has_meta("doomed") or not enemies.has(e)), tag + "_luat_cu_tau_chiem_cho_no")


## Địch quăng móc sang khi tàu mình sắp nổ.
func _gr_raid(ok: Callable, mine_id: String, tier: int, tag: String) -> void:
	await _b2_reset(mine_id)
	if hud.modal == "plunder":
		plunder_choose("repair")
	var s := player_ship
	var e: Ship = await _b2_foe(tier, 18.0)
	e.hp = e.max_hp
	foe_grapple = true
	_grapple_cd = 0.0
	await _wait(3.5)
	ok.call(_boarding.is_empty(), tag + "_tau_khoe_thi_khong")
	s.hp = s.max_hp * 0.2
	var t := 0.0
	while _boarding.is_empty() and t < 8.0:
		await _wait(0.1)
		t += 0.1
	ok.call(not _boarding.is_empty() and bool(_boarding["by_foe"]) and hauling(), tag + "_dich_quang_moc")
	if _boarding.is_empty():
		return
	foe_grapple = false
	character.hp = 99999.0
	character.max_hp = 99999.0
	ok.call(mode == Mode.FOOT and character.ship == s, tag + "_buong_lai")
	await _wait(0.6)
	await _gr_shot(e, tag + "_1moc")
	var g: Grapple = _boarding["grapple"]
	await _wait(0.8)
	ok.call(g.bites >= 2, tag + "_moc_can_vao_man (%d)" % g.bites)
	if OS.get_environment("GM_SHOT") != "":
		var at: Vector3 = s.visual.to_global(g._hooks[1].b)
		var cam := _b2_cam(e, 6.0, 3.0)
		cam.look_at_from_position(at - (e.global_position - s.global_position).normalized() * 3.5 + s.forward() * 3.0 + Vector3.UP * 2.2, at, Vector3.UP)
		await _b2_shot(cam, tag + "_1can")
		cam.queue_free()
		character.camera.current = true
	var overlapped := false
	t = 0.0
	while hauling() and t < 30.0:
		await _wait(0.1)
		t += 0.1
		overlapped = overlapped or g.overlap(g.pose(), 0.0)
	ok.call(not hauling() and not overlapped, tag + "_keo_sat_khong_de")
	await _wait(9.0)
	var over := 0
	var mine_over := 0
	for f_v in _boarding["foes"]:
		if is_instance_valid(f_v) and (f_v as Fighter).alive and (f_v as Fighter).ship == s:
			over += 1
	for c_v in s.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).alive and (c_v as Fighter).ship == e:
			mine_over += 1
	var battle: BoardBattle = _boarding["battle"]
	print("GRAPPLE ", tag, " invaded=", battle.invaded, " foes_on_mine=", over, " mine_on_foe=", mine_over, " wave=", battle.wave, " rise=", snappedf(BoardBattle.rise(s, e), 0.1))
	ok.call(battle.invaded > 0 and mine_over == 0, tag + "_dich_do_sang_quan_minh_giu_tau")
	await _gr_shot(e, tag + "_2do_bo")
	_end_boarding(false)
	_grapple_cd = GRAPPLE_REST
	s.hp = s.max_hp * 0.2
	foe_grapple = true
	await _wait(4.0)
	ok.call(_boarding.is_empty(), tag + "_nghi_roi_moi_quang_lai")
	foe_grapple = false


## Tàu địch máy tự lái áp vào khi tàu mình sắp nổ, rồi quăng móc.
func _gr_near(ok: Callable) -> void:
	await _b2_reset("thuyen_chai")
	var s := player_ship
	var e: Ship = await _b2_foe(3, 130.0)
	e.hp = e.max_hp
	e.anchored = false
	(e.get_meta("ai") as Node).process_mode = Node.PROCESS_MODE_INHERIT
	s.max_hp *= 8.0       # vẫn còn 25% nhưng loạt pháo đầu không đánh chìm luôn được, bài thử khỏi hên xui
	s.hp = s.max_hp * 0.25
	foe_grapple = true
	_grapple_cd = 0.0
	var t := 0.0
	while _boarding.is_empty() and t < 60.0 and not _dead:
		s.hp = s.max_hp * 0.25
		await _wait(0.2)
		t += 0.2
	ok.call(not _boarding.is_empty() and bool(_boarding.get("by_foe", false)), "may_tu_ap_vao_quang_moc (t=%.1f d=%.0f)" % [t, e.global_position.distance_to(s.global_position)])
	foe_grapple = false


## Tàu đang bị móc ở sát bên bị bắn chìm: vụ nổ làm tàu mình bị thương nặng nhưng không chìm theo.
func _gr_sink(ok: Callable) -> void:
	await _b2_reset("thuyen_chai")
	var e: Ship = await _b2_foe(3, 20.0)
	_start_boarding(e)
	await _wait(0.5)
	var s := player_ship
	s.hp = s.max_hp * 0.1
	e.keg_hit = true           # AE6: đang áp mạn thì chỉ thùng thuốc nổ gài mới đánh chìm được
	e.keeps_afloat = false
	e.weather_damage(e.hp * 10.0, e.global_position)
	await _wait(2.0)
	ok.call(not s.sinking and s.hp > 0.0 and s.hp < s.max_hp * 0.1, "no_tau_bi_moc_khong_keo_chim_tau_minh (hp=%.0f)" % s.hp)


func _test_grapple() -> void:
	var bad: Array = []
	var ok := func(c: bool, what: String) -> void:
		print("GRAPPLE ", what, " = ", c)
		if not c:
			bad.append(what)
	var parts := OS.get_environment("GM_PART")
	var run := func(n: String) -> bool: return parts == "" or parts.split(",").has(n)
	_general_t = 1e9
	_spawn_t = 1e9
	await _wait(0.5)
	if run.call("low"):
		await _gr_attack(ok, "thuyen_chai", 7, 1.75, "thap")
	if run.call("high"):
		await _gr_attack(ok, "than_phong", 0, -2.8, "cao")
	if run.call("raid"):
		await _gr_raid(ok, "thuyen_chai", 4, "bi_moc_thap")
		await _gr_raid(ok, "than_phong", 1, "bi_moc_cao")
	if run.call("near"):
		await _gr_near(ok)
	if run.call("sink"):
		await _gr_sink(ok)
	print("GRAPPLE OK" if bad.is_empty() else "GRAPPLE FAIL " + str(bad))


# ---------- Thử trận đổ bộ (GM_SCENE=boarding2). GM_PART=tier,climb,swing,long,blast; GM_TRIALS = số trận AI đo giờ ----------

func _b2_reset(ship_id: String) -> void:
	if not _boarding.is_empty():
		_end_boarding(false)
	for e_v in enemies.duplicate():
		if is_instance_valid(e_v):
			for c_v in (e_v as Ship).crew:
				combatants.erase(c_v)
			(e_v as Node).queue_free()
	enemies.clear()
	for c_v in combatants.duplicate():
		if is_instance_valid(c_v) and c_v is Fighter and (c_v as Fighter).ship != null:
			combatants.erase(c_v)
			(c_v as Node).queue_free()
	if character.active:
		character.set_active(false)
	Game.current = ship_id
	Game.hp_frac = 1.0
	Game.morale = 100.0
	Game.crew = []
	_spawn_player_ship(Transform3D(Basis.IDENTITY, Vector3(600, 0, -300)))
	_enter_sail()
	player_ship.anchored = true
	Crew.hire(999, player_ship.crew_max)
	on_crew_hired()
	_spawn_t = 1e9
	_general_t = 1e9
	await _wait(0.6)


func _b2_foe(tier: int, gap := 14.0) -> Ship:
	spawn_tier = tier
	var e := _spawn_enemy(true, "pirate")
	spawn_tier = -1
	if OS.has_environment("GM_QUAN"):      # quân số địch cố định (phần của sức chứa), để so hai bản mã
		e.crew_count = roundi(e.crew_max * float(OS.get_environment("GM_QUAN")))
	e.global_position = player_ship.global_position + Vector3(player_ship.half_beam + e.half_beam + gap, 0, 0)
	e.rotation.y = player_ship.rotation.y
	e.speed = 0.0
	e.sail_level = 0
	e.anchored = true
	(e.get_meta("ai") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(0.8)
	e.hp = e.max_hp * 0.4
	return e


## Máy quay đứng ngoài mũi tàu nhìn dọc khe giữa hai thân.
func _b2_cam(e: Ship, dist: float, up: float) -> Camera3D:
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 55.0
	var mid := (player_ship.global_position + e.global_position) * 0.5 + Vector3.UP * 4.0
	mid = mid.lerp(character.global_position, 0.5) if character.active else mid
	cam.look_at_from_position(mid + player_ship.forward() * dist + Vector3.UP * up, mid, Vector3.UP)
	cam.current = true
	return cam


func _b2_shot(cam: Camera3D, suffix: String) -> void:
	get_tree().paused = true
	cam.make_current()
	await get_tree().process_frame
	await _shot(suffix)
	get_tree().paused = false


## Đu / trèo qua: người chơi bám theo tới khi đứng trên boong địch, và quân hai bên sang tàu nhau bằng cách nào.
func _b2_cross(mine_id: String, foe_tier: int, tag: String) -> Dictionary:
	await _b2_reset(mine_id)
	var e: Ship = await _b2_foe(foe_tier)
	_start_boarding(e)
	character.hp = 99999.0
	character.max_hp = 99999.0
	var rise := BoardBattle.rise(player_ship, e)
	var side := float(_boarding["side"])
	await _wait(0.5)
	var seen := {}           # "mine climb" / "foe swing"...
	var levels := {}
	var landed_mine := 0
	var landed_foe := 0
	var last := {}
	var jumps := 0.0
	var worst := ""
	var shot_me := false
	var shot_ai := {}
	# Người chơi: ra mạn, hướng ra ngoài, Space (và giữ W để trèo).
	var z := character.local.z
	character.local = ShipLayout.move_on_deck(player_ship.prof, player_ship.obstacles, Vector3(side * (ShipLayout.deck_half_width(player_ship.prof, z) - 0.3), 0, z), Vector2.ZERO)
	character.position = character.local
	character.cam_yaw = -side * PI * 0.5
	Input.action_press("move_fwd")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_press("jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("jump")
	var t := 0.0
	while t < 22.0:
		await _wait(0.05)
		t += 0.05
		levels[character.level] = true
		if character.ship == e and character.level == "deck":
			Input.action_release("move_fwd")
		for f_v in combatants:
			if not is_instance_valid(f_v) or not (f_v is Fighter) or not (f_v as Fighter).alive:
				continue
			var f: Fighter = f_v
			f.hp = f.max_hp     # phần này chỉ xem cách sang tàu
			var who := "mine" if f.team == "crew" else "foe"
			if not f.trav.is_empty():
				seen[who + " " + str(f.trav.kind)] = true
				# Đo bước nhảy xa nhất trong một nhịp (không ai được dịch chuyển tức thời).
				var id := f.get_instance_id()
				# Bước xa nhất trong một khung vật lý (không ai được dịch chuyển tức thời).
				var at := f.ship.to_local(f.global_position)
				var frame := Engine.get_physics_frames()
				if last.has(id) and frame > int(last[id][1]):
					var step := (at - (last[id][0] as Vector3)).length() / float(frame - int(last[id][1]))
					if step > jumps:
						jumps = step
						worst = "%s %s" % [f.trav.kind, f.trav.get("stage", "")]
				last[id] = [at, frame]
				var key := who + "_" + str(f.trav.kind)
				if OS.get_environment("GM_SHOT") != "" and not shot_ai.has(key) and str(f.trav.kind) != "hop" and float(f.trav.get("t", 0.0)) > 0.3 and int(f.trav.get("stage", 1)) == 1:
					shot_ai[key] = true
					var cam := _b2_cam(e, 16.0, 3.0)
					cam.look_at_from_position(f.global_position + player_ship.forward() * 11.0 + Vector3.UP * 2.0, f.global_position + Vector3.UP, Vector3.UP)
					await _b2_shot(cam, tag + "_" + key)
					cam.queue_free()
					character.camera.current = true
		if OS.get_environment("GM_SHOT") != "" and not shot_me and ((character.level == "hull" and t > 1.2) or (character.level == "swing" and t > 0.5)):
			shot_me = true
			var cam2 := _b2_cam(e, 13.0, 3.0)
			cam2.look_at_from_position(character.global_position + player_ship.forward() * 10.0 + Vector3.UP * 2.0, character.global_position + Vector3.UP, Vector3.UP)
			await _b2_shot(cam2, tag + "_me")
			cam2.queue_free()
			character.camera.current = true
	Input.action_release("move_fwd")
	for f_v in combatants:
		if not is_instance_valid(f_v) or not (f_v is Fighter):
			continue
		var f2: Fighter = f_v
		if f2.team == "crew" and f2.ship == e:
			landed_mine += 1
		if f2.team == "enemy" and f2.ship == player_ship:
			landed_foe += 1
	if OS.get_environment("GM_SHOT") != "":
		var cam3 := _b2_cam(e, 30.0, 16.0)
		await _b2_shot(cam3, tag + "_tran")
		cam3.queue_free()
		character.camera.current = true
	var out := {"rise": snappedf(rise, 0.1), "me": levels.keys(), "me_on_enemy": character.ship == e and character.level == "deck",
		"kinds": seen.keys(), "mine_over": landed_mine, "foe_over": landed_foe, "max_step": snappedf(jumps, 0.01), "worst": worst}
	print("BOARD2 ", tag, " ", out)
	return out


## Trận AI đánh nhau không người chơi trên tàu ngang cỡ: tính giờ tới khi một bên hết người / đầu hàng.
func _b2_long(ship_id: String) -> Dictionary:
	await _b2_reset(ship_id)
	var e: Ship = await _b2_foe(Game.ship_index(ship_id))
	_start_boarding(e)
	# Người chơi đứng ngoài cuộc.
	character.set_active(false)
	var battle: BoardBattle = _boarding["battle"]
	var total := battle.total
	var mine0 := Game.crew.size()
	test_speed = float(OS.get_environment("GM_TOC")) if OS.has_environment("GM_TOC") else 4.0
	var who := "het gio"
	var alive_foe := 0
	var tally := {"danh": 0, "di": 0, "cho": 0}
	var fought := 0
	var quiet := 0
	var still := 0
	while battle.t < 600.0:
		await _wait(1.0)
		if _boarding.is_empty() or bool(_boarding.get("done", false)):
			who = "dia thua"
			break
		for f_v: Variant in combatants:      # AS4: từng giây mỗi người đang đánh / đang đi / đứng chờ
			if not is_instance_valid(f_v) or not f_v is Fighter or not (f_v as Fighter).alive or (f_v as Fighter).ship not in [player_ship, e] or str((f_v as Fighter).station.get("kind", "")) == "top":
				continue
			var fg: Fighter = f_v
			var was: Vector3 = fg.get_meta("do_at", fg.position)
			fg.set_meta("do_at", fg.position)
			var near := false
			for g_v: Variant in combatants:
				if is_instance_valid(g_v) and g_v is Fighter and (g_v as Fighter).alive and (g_v as Fighter).team != fg.team and (g_v as Fighter).global_position.distance_to(fg.global_position) < 2.3:
					near = true
					break
			tally["danh" if near else ("di" if was.distance_to(fg.position) > 0.35 else "cho")] += 1
		quiet += int(tally.danh == fought)
		still = still + 1 if tally.danh == fought else 0
		if still in [6, 14, 26, 40]:      # sáu giây không ai đánh ai: ai đang ở đâu, chờ gì
			print("BOARD2 dung t=", int(battle.t), " dai=", still, " wave=", battle.wave, " quiet=", battle._quiet)
			for f_v: Variant in combatants:
				if is_instance_valid(f_v) and f_v is Fighter and (f_v as Fighter).alive and (f_v as Fighter).ship in [player_ship, e]:
					var fd: Fighter = f_v
					print("BOARD2 dung   ", fd.team, " tau=", "ta" if fd.ship == player_ship else "dich", " tai=", fd.position.snapped(Vector3.ONE * 0.1), " tt=", fd.state, " qua=", fd.crossing(), " tap=", fd.muster, " route=", fd.route.size(), " tram=", fd.station.get("kind", ""), " ho=", fd.space_key(), " viec=", fd.job, " toc=", snappedf(fd._pace, 0.1), " xa_thu=", fd.shooter, " ket=", snappedf(float(fd._cross.get("still", -1.0)), 0.1), " hold=", snappedf(fd._hold_t, 0.1), " dich=", (str((fd._target as Node3D).global_position.distance_to(fd.global_position)).left(4) + " " + str(fd._target.get("station").get("kind", "") if fd._target is Fighter else "")) if fd._target != null and is_instance_valid(fd._target) else "-")
		fought = tally.danh
		alive_foe = battle.foes.filter(func(f: Variant) -> bool: return is_instance_valid(f) and (f as Fighter).alive).size()
		if Game.crew.filter(func(_r: Variant) -> bool: return true).size() <= player_ship.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and (c as Fighter).alive and str((c as Fighter).station.get("kind", "")) in ["top", "helm"]).size():
			who = "ta thua"
			break
		if int(battle.t) % 30 < 4:
			print("  t=", int(battle.t), " wave=", battle.wave, " foes=", alive_foe, "+", battle.pending(), " crew=", Game.crew.size(), " morale=", int(e.morale))
	var out := {"t": int(battle.t), "end": who, "enemy_total": total, "enemy_left": alive_foe + battle.pending(), "crew": "%d->%d" % [mine0, Game.crew.size()], "invaded": battle.invaded, "tally": tally, "giay_khong_ai_danh": quiet}
	test_speed = 1.0
	print("BOARD2 long ", out)
	return out


func _test_boarding2() -> void:
	var bad: Array = []
	var ok := func(c: bool, what: String) -> void:
		print("BOARD2 ", what, " = ", c)
		if not c:
			bad.append(what)
	var parts := OS.get_environment("GM_PART")
	var run := func(n: String) -> bool: return parts == "" or parts.split(",").has(n)
	_general_t = 1e9
	_spawn_t = 1e9
	await _wait(0.5)

	if run.call("tier"):
		var home := (islands[0] as Island).position
		var lists := {}
		for id: String in ["thuyen_chai", "long_vuong"]:
			Game.current = id
			seed(4242)
			var got: Array = []
			for dist: float in [900.0, 4500.0, 7500.0]:
				var tiers: Array = []
				for i in 40:
					var e := _spawn_enemy(false, "pirate", home + Vector3(0, 0, -dist))
					if e != null:
						tiers.append(Game.grade_of(int(e.get_meta("tier"))))
						enemies.erase(e)
						e.free()
				got.append(tiers)
			lists[id] = got
		Game.current = "thuyen_chai"
		print("BOARD2 tiers near/mid/far = ", lists["thuyen_chai"])
		ok.call(lists["thuyen_chai"] == lists["long_vuong"], "tier_khong_theo_tau_minh")
		var near: Array = lists["thuyen_chai"][0]
		var far: Array = lists["thuyen_chai"][2]
		ok.call(not near.is_empty() and int(near.max()) <= 2, "gan_cang_toan_tau_nho")
		ok.call(not far.is_empty() and int(far.min()) >= 3 and int(far.max()) >= 6, "xa_cang_co_tau_lon")
		var h := _spawn_enemy(false, "navy", home + Vector3(0, 0, -900), "", Nations.HUNTER_TIER[2])
		ok.call(h != null and Game.grade_of(int(h.get_meta("tier"))) >= Nations.HUNTER_TIER[2], "truy_na_cao_goi_tau_manh")

	if run.call("climb"):
		var up: Dictionary = await _b2_cross("thuyen_chai", 7, "leo")
		ok.call(up.me.has("hull") and up.me_on_enemy, "nguoi_choi_bam_man_treo_len")
		ok.call(up.kinds.has("mine climb") and (up.kinds.has("foe swing") or up.kinds.has("foe jump")), "len_cao_thi_treo_xuong_thap_thi_du_nhay")
		ok.call(up.mine_over > 0 and up.foe_over > 0, "hai_ben_sang_tau_nhau_1")
		ok.call(up.max_step < 0.6, "khong_ai_dich_chuyen_1")
	if run.call("swing"):
		var down: Dictionary = await _b2_cross("than_phong", 0, "du")
		ok.call(down.me.has("swing") and not down.me.has("hull") and down.me_on_enemy, "nguoi_choi_du_xuong")
		ok.call(down.kinds.has("foe climb") and (down.kinds.has("mine swing") or down.kinds.has("mine jump")), "dich_treo_len_ta_du_nhay_xuong")
		ok.call(down.mine_over > 0 and down.foe_over > 0, "hai_ben_sang_tau_nhau_2")
		ok.call(down.max_step < 0.6, "khong_ai_dich_chuyen_2")

	if run.call("long"):
		var trials := int(OS.get_environment("GM_TRIALS")) if OS.has_environment("GM_TRIALS") else 1
		var ship_id := OS.get_environment("GM_SHIP") if OS.has_environment("GM_SHIP") else "thuyen_chai"
		var sum := 0.0
		var least := 1e9
		for i in trials:
			var r: Dictionary = await _b2_long(ship_id)
			sum += float(r.t)
			least = minf(least, float(r.t))
		print("BOARD2 long average=", sum / trials, " min=", least, " trials=", trials, " ship=", ship_id)
		ok.call(sum / trials < 180.0, "tran_khong_phai_dung_doi")

	if run.call("blast"):
		await _b2_reset("thuyen_chai")
		var e: Ship = await _b2_foe(1)
		_start_boarding(e)
		(_boarding["battle"] as BoardBattle).release_all()
		await _wait(1.0)
		var near_s: Ship = await _b2_foe(1, 24.0)
		near_s.global_position = e.global_position + Vector3(e.half_beam + near_s.half_beam + 9.0, 0, 0)
		var far_s: Ship = await _b2_foe(1)
		far_s.global_position = e.global_position + Vector3(150.0, 0, 0)
		var g0 := Game.gold
		var sunk0 := Game.sunk_count
		_enter_sail()
		_end_boarding(true)
		_coin_buf = 0       # vàng nhặt từ xác địch lúc đánh, không tính vào phần thưởng của vụ nổ
		g0 = Game.gold
		var near0 := near_s.hp
		var far0 := far_s.hp
		var mine0 := player_ship.hp
		# AT3.1: chưa hết một phút thì đứng sát bên cũng không nổ; hết giờ là nổ, tàu mình ở sát mất máu mà không chìm.
		var fuse := e.get_meta("doomed") as DoomedFuse
		await _wait(8.0)
		ok.call(is_instance_valid(e) and not e.sinking and e.boarded, "chua_het_gio_chua_no")
		ok.call(player_ship.hp == mine0, "chua_no_thi_chua_mat_mau")
		ok.call(boarding_partner(player_ship, 1.0 if (e.global_position - player_ship.global_position).dot(player_ship.right()) > 0.0 else -1.0) == e, "con_leo_sang_duoc")
		if OS.get_environment("GM_SHOT") != "":
			var cam := _b2_cam(e, 34.0, 14.0)
			cam.look_at_from_position(e.global_position + Vector3(-36, 16, 30), e.global_position + Vector3.UP * 6.0, Vector3.UP)
			await _wait(0.3)
			await _shot("chay")
		var r := Blast.radius(e, DoomedFuse.BLAST_POWER)
		fuse.t = DoomedFuse.FUSE - 1.0
		var waited := 0.0
		while is_instance_valid(e) and not e.sinking and waited < 5.0:
			await _wait(0.1)
			waited += 0.1
		if OS.get_environment("GM_SHOT") != "":
			await _wait(0.12)
			await _shot("no")
		await _wait(0.5)
		print("BOARD2 blast r=", snappedf(r, 0.1), " after=", snappedf(waited, 0.1), "s mine ", int(mine0), "->", int(player_ship.hp), " near ", int(near0), "->", int(near_s.hp), " far ", int(far0), "->", int(far_s.hp))
		ok.call(waited > 0.5 and waited < 2.0, "het_gio_thi_no")
		ok.call(player_ship.hp < mine0 and player_ship.hp >= mine0 - player_ship.max_hp * DoomedFuse.MINE_CAP - 1.0 and not player_ship.sinking, "tau_minh_mat_mau_khong_chim")
		ok.call(near_s.hp < near0 and far_s.hp == far0, "gan_mat_mau_xa_khong_sao")
		# Vẫn có thể nhặt lẻ vài chục vàng từ lính chết vì sóng nổ; phần thưởng đánh chìm thì hàng trăm trở lên.
		ok.call(Game.gold - g0 < 100 and Game.sunk_count == sunk0, "no_khong_tinh_thuong_lan_hai")
		# Tàu máy đánh nhau: một chiếc chìm nổ cũng tạt chiếc bên cạnh.
		await _b2_reset("thuyen_chai")
		var a: Ship = await _b2_foe(4, 120.0)
		var b: Ship = await _b2_foe(1, 120.0)
		b.global_position = a.global_position + Vector3(a.half_beam + b.half_beam + 5.0, 0, 0)
		await _wait(0.3)
		var b0 := b.hp
		a.take_damage(99999.0, a.global_position, b)
		await _wait(1.5)
		ok.call(b.hp < b0, "tau_may_chim_no_tat_tau_ben")
		# Tàu đưa về hạm đội thì không nổ.
		await _b2_reset("thuyen_chai")
		var f: Ship = await _b2_foe(1)
		_start_boarding(f)
		_boarding["to_fleet"] = true
		_end_boarding(true)
		await _wait(0.3)
		ok.call(not is_instance_valid(f), "ve_ham_doi_khong_no")

	print("BOARD2 OK" if bad.is_empty() else "BOARD2 FAIL " + str(bad))


## Thử L3: tàu địch áp sát mạn phải tàu mình, vào áp mạn rồi đu dây sang boong nó. hp_k: phần máu còn lại của địch.
func _charge_stage(hp_k: float, faction: String, tough := false) -> Ship:
	# Mỗi phần thử bắt đầu với người chơi còn sống, đầy máu (phần trước để lại vết thương thì không tính).
	# tough: phần thử không đo máu người chơi thì cho máu thật dày, kẻo bị chém chết trong lúc đứng yên.
	if _dead:
		_respawn()
	character.revive()
	if tough:
		character.hp = 1000.0
	var cs := player_ship
	if not _boarding.is_empty():
		_end_boarding(false)
	_enter_sail()
	_cam_pin = null
	character.camera.current = false
	cs.global_position = Vector3(600, 0, -300)
	cs.rotation.y = 0.0
	cs.speed = 0.0
	cs.anchored = false
	cs.hp = cs.max_hp
	var e := _spawn_enemy(true, faction if faction != "" else "pirate")
	e.global_position = cs.global_position + Vector3(cs.half_beam + e.half_beam + 12.0, 0, 0)
	e.rotation.y = 0.0
	e.speed = 0.0
	e.hp = e.max_hp * hp_k
	await _wait(0.6)
	_start_boarding(e)
	await _wait(3.0)
	await _test_vault(float(_boarding["side"]))
	await _wait(0.3)
	return e


func _alive_crew(e: Ship) -> int:
	if not is_instance_valid(e):
		return 0
	var n := 0
	for c_v in e.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).alive:
			n += 1
	return n if e.crew_spawned else e.crew_count


## Thử L3: camera đứng yên nhìn tàu địch từ phía tàu mình (đang đi bộ nên camera lái rảnh, ghim tạm).
func _charge_cam(e: Ship, zoom: float) -> void:
	var sp := player_ship.global_position
	var ep := e.global_position
	var back := (sp - ep)
	back.y = 0.0
	back = back.normalized()
	# Đứng ngoài biển phía bên kia tàu địch (tàu mình nằm phía sau nó), chếch về mũi.
	var at := ep - back * 34.0 * zoom + player_ship.forward() * 30.0 * zoom + Vector3.UP * 12.0 * zoom
	ship_cam.global_transform = Transform3D.IDENTITY.translated(at).looking_at(ep + Vector3.UP * 3.0, Vector3.UP)
	ship_cam.current = true


func _bow_point(sh: Ship, t: float, y: float) -> Vector3:
	var hp: Array = PlayerCharacter._hull_point(sh.prof, t, y, 1.0)
	var n: Vector3 = hp[1]
	return sh.visual.to_global((hp[0] as Vector3) + n * 1.6)


## Chỗ bám ngoài vách đất (đá tảng, thang nhà) tại điểm at.
func hold_at(at: Vector3) -> bool:
	if inland != null and inland.hold_at(at):
		return true
	if mainland != null and mainland.hold_at(at):
		return true
	for isl: Island in islands:
		if not isl.near(at, 5.0):
			continue
		for h: Array in isl.holds:
			var c: Vector3 = h[0]
			if Vector2(at.x - c.x, at.z - c.z).length() <= float(h[1]) and at.y >= c.y - 0.5 and at.y <= c.y + float(h[2]):
				return true
	return false


## Cái thang (có bậc thật) ở điểm at, hoặc null.
func ladder_at(at: Vector3) -> LadderLine:
	for isl: Island in islands:
		if not isl.near(at, 5.0):
			continue
		for h: Array in isl.holds:
			var c: Vector3 = h[0]
			if h.size() > 4 and Vector2(at.x - c.x, at.z - c.z).length() <= float(h[1]) and at.y >= c.y - 0.5 and at.y <= c.y + float(h[2]):
				return LadderLine.straight(h[4])
	return null


## Thử: bơi sát mạn tàu mình, bơi vào thân tàu để bám rồi giữ W leo lên boong.
func _test_climb_aboard() -> void:
	var sh := player_ship
	sh.speed = 0.0
	var side := 1.0
	var lz := ShipLayout.z_of(sh.prof, float(ShipLayout.ladders(sh.prof)[0]))
	var p := sh.visual.to_global(Vector3(side * (sh.half_beam + 1.4), 0, lz))
	character.set_active(true)
	mode = Mode.FOOT
	character.enter_water(Vector3(p.x, Waves.height(p.x, p.z) - 1.0, p.z), 0.0)
	var to_ship := -(sh.right() * side)
	character.cam_yaw = atan2(-to_ship.x, -to_ship.z)
	Input.action_press("move_fwd")
	var seen_hull := false
	for i in 100:
		await _wait(0.1)
		seen_hull = seen_hull or character.level == "hull"
		if i == 18:
			await _shot("hull")
		if character.level == "deck":
			break
	Input.action_release("move_fwd")
	print("CLIMB ABOARD hull=", seen_hull, " level=", character.level, " on_ship=", character.ship == sh)


## Thử: tìm một bức tường nhà gần quảng trường, chạy vào giữ Shift + W để leo lên mái.
func _test_climb_house(isl: Island) -> void:
	# Thang nhà gần quảng trường nhất; chạy vào từ phía ngoài.
	var c := isl.surface_point(isl.town_center.x, isl.town_center.y)
	var lad: Vector3 = Vector3.INF
	for h: Array in isl.holds:
		if bool(h[3]) and (lad == Vector3.INF or c.distance_to(h[0]) < c.distance_to(lad)):
			lad = h[0]
	if lad == Vector3.INF:
		print("HOUSE none")
		return
	var space := get_world_3d().direct_space_state
	var best: Dictionary = {}
	for i in 16:
		var a := TAU * i / 16.0
		var from := lad + Vector3(cos(a) * 2.0, 1.2, sin(a) * 2.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, Vector3(lad.x, from.y, lad.z) - Vector3(cos(a), 0, sin(a)) * 0.6, 1))
		if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.2 and Vector2(cos(a), sin(a)).dot(Vector2(hit["normal"].x, hit["normal"].z)) > 0.9:
			best = hit
			break
	if best.is_empty():
		print("HOUSE no wall at ladder")
		return
	var n2: Vector3 = best["normal"]
	n2.y = 0.0
	n2 = n2.normalized()
	var start: Vector3 = (best["position"] as Vector3) + n2 * 3.0
	start.y = terrain_height(start) + 0.3
	character.place(start, atan2(n2.x, n2.z))
	await _wait(0.4)
	Input.action_press("sprint")
	Input.action_press("move_fwd")
	var seen_wall := false
	var top_y := -99.0
	for i in 90:
		await _wait(0.1)
		seen_wall = seen_wall or character.level == "wall"
		if i == 12:
			await _shot("wall")
		if character.level == "land" and seen_wall and character.is_on_floor():
			top_y = character.global_position.y
			break
	Input.action_release("move_fwd")
	Input.action_release("sprint")
	character.cam_pitch = -0.45
	await _wait(0.6)
	await _shot("roof")
	print("HOUSE wall=", seen_wall, " level=", character.level, " stand_y=", snappedf(top_y, 0.1), " ground=", snappedf(start.y, 0.1))


func _run_scenario() -> void:
	var scene := OS.get_environment("GM_SCENE")
	print("SCENARIO ", scene)
	# Kịch bản cũ gọi _interact() rồi xem kết quả ngay; GM_THAT=1 để chạy chúng với động tác thật.
	HandDeed.instant = scene != "dongtac" and OS.get_environment("GM_THAT") == ""
	hud.set_help(scene == "help")
	match scene:
		"phaocang":
			await load("res://scripts/coast_test.gd").run(self)
		"kho":
			await (load("res://tools/kho_test.gd") as Script).call("run", self)
		"lenh":
			await (load("res://tools/lenh_test.gd") as Script).call("run", self)
		"dondich":
			await load("res://tools/dondich_test.gd").run(self)
		"rabenh":
			await (load("res://tools/rabenh_test.gd") as Script).call("run", self)
		"quanh":
			await (load("res://tools/quanh_test.gd") as Script).call("run", self)
		"mauao":
			await (load("res://tools/mauao_test.gd") as Script).call("run", self)
		"trau":
			await (load("res://tools/trau_test.gd") as Script).call("run", self)
		"at1":
			await (load("res://tools/at1_test.gd") as Script).call("run", self)
		"truyna":
			await (load("res://tools/truyna_test.gd") as Script).call("run", self)
		"dongtac":
			await (load("res://tools/dongtac_test.gd") as Script).call("run", self)
		"aq3":
			await (load("res://tools/aq3_test.gd") as Script).call("run", self)
		"ar2":
			await (load("res://tools/ar2_test.gd") as Script).call("run", self)
		"trangphuc":
			await (load("res://tools/trangphuc_test.gd") as Script).call("run", self)
		"leo":
			await (load("res://tools/leo_test.gd") as Script).call("run", self)
		"haguc":
			await (load("res://tools/haguc_test.gd") as Script).call("run", self)
		"tratron":
			await (load("res://tools/tratron_test.gd") as Script).call("run", self)
		"diemcao":
			await (load("res://tools/diemcao_test.gd") as Script).call("run", self)
		"amthanh":
			await (load("res://tools/amthanh_test.gd") as Script).call("run", self)
		"haido":
			await (load("res://tools/haido_test.gd") as Script).call("run", self, OS.get_environment("GM_PART"))
		"hatthuyen":
			await (load("res://tools/hatthuyen_test.gd") as Script).call("run", self)
		"doantau":
			await (load("res://tools/doantau_test.gd") as Script).call("run", self)
		"dondien":
			await (load("res://tools/dondien_test.gd") as Script).call("run", self)
		"nepsong":
			await (load("res://tools/nepsong_test.gd") as Script).call("run", self)
		"loimoi":
			await (load("res://tools/loimoi_test.gd") as Script).call("run", self)
		"noidao":
			await (load("res://tools/noidao_test.gd") as Script).call("run", self)
		"juice":
			await load("res://scripts/juice_test.gd").run(self)
			get_tree().quit()
		"cutscene":
			await cutscene.run_test()
		"ngu":
			var rt: RestTest = RestTest.new()
			rt.world = self
			add_child(rt)
			await rt.run()
		"wreck":
			await load("res://scripts/wreck_test.gd").run(self)
		"camguard":
			await (load("res://tools/camguard_test.gd") as Script).call("run", self)
		"chua":
			await (load("res://scripts/infirmary_test.gd") as Script).call("run", self)
		"doboboat":
			await load("res://scripts/landing_test.gd").run(self)
		"frost":
			await (load("res://tools/frost_test.gd") as Script).call("run", self)
		"fps2":
			await (load("res://tools/fps2_test.gd") as Script).call("run", self)
		"aj2":
			await (load("res://tools/aj2_view.gd") as Script).call("run", self)
		"aj3":
			await (load("res://tools/aj3_view.gd") as Script).call("run", self)
		"canh":
			await (load("res://tools/canh_test.gd") as Script).call("run", self)
		"khung":
			await (load("res://tools/khung_test.gd") as Script).call("run", self)
		"botoc":
			await (load("res://tools/botoc_test.gd") as Script).call("run", self)
		"den":
			# AF1 + AF4: đường Thung Mây, các nơi dừng chân, Đền Thuyền Đá (chia phần bằng GM_PART).
			await (load("res://tools/temple_test.gd") as Script).call("run", self)
		"daolon":
			await (load("res://tools/big_isle_test.gd") as Script).call("run", self)
		"bang":
			# Băng Hải: đứng và đi trên mặt biển đóng băng; tàu lao vào thì mắc ở mép băng.
			var ice: Island = null
			for isl_i: Island in islands:
				if str(isl_i.def["id"]) == "bang_nguyen":
					ice = isl_i
			var south := Vector2(-ice.axis.x, -ice.axis.y)
			var at := ice.position + Vector3(south.x, 0, south.y) * ice.extent(south) * 0.55
			character.set_active(true)
			mode = Mode.FOOT
			character.place(Vector3(at.x, terrain_height(at) + 0.3, at.z), atan2(-south.x, -south.y))
			character.cam_yaw = atan2(south.x, south.y)
			await _wait(1.5)
			await _shot("tren_bang")
			var p0 := character.global_position
			Input.action_press("move_fwd")
			await _wait(3.0)
			Input.action_release("move_fwd")
			var walked := Vector2(character.global_position.x - p0.x, character.global_position.z - p0.z).length()
			print("BANG level=", character.level, " y=", snappedf(character.global_position.y, 0.01), " ground=", snappedf(terrain_height(p0), 0.01), " walked=", snappedf(walked, 0.1))
			var bad := character.level != "land" or walked < 5.0 or absf(character.global_position.y - Island.ICE_Y) > 0.6
			# Tàu ở ngoài mép, mũi hướng vào băng, kéo hết buồm.
			mode = Mode.SAIL
			character.set_active(false)
			var sh := player_ship
			sh.anchored = false
			var off := ice.position + Vector3(south.x, 0, south.y) * (ice.extent(south) + 90.0)
			sh.global_position = Vector3(off.x, 0, off.z)
			sh.rotation.y = atan2(south.x, south.y)
			sh.sail_target = 2
			ship_cam.current = true
			await _wait(25.0)
			await _shot("tau_vao_bang")
			var d := Vector2(sh.global_position.x - ice.position.x, sh.global_position.z - ice.position.z).length()
			print("BANG tàu cách tâm=", int(d), " mép=", int(ice.extent(south)), " đáy dưới tàu=", snappedf(terrain_height(sh.global_position), 0.1), " speed=", snappedf(sh.speed, 0.1))  # no-tr
			if terrain_height(sh.global_position) > -0.5:
				bad = true
			print("BANG ", "FAIL" if bad else "OK")
			get_tree().quit()
		"swimhull":
			# L1: bơi / lặn không xuyên thân tàu (tàu đứng yên và tàu đang chạy), vẫn lặn qua dưới sống tàu, vẫn bám mạn trèo lên.
			_test_ship()
			await _wait(0.5)
			var shh := player_ship
			shh.global_position = Vector3(600, 0, -300)
			shh.rotation.y = 0.3
			shh.anchored = true
			shh.speed = 0.0
			await _wait(1.0)
			var ph: Dictionary = shh.prof
			var hbm := shh.half_beam
			var hlh := shh.half_len
			var keel := ShipBuilder.keel_y(ph, 0.5)
			print("SWIMHULL ship=", shh.spec["id"], " L=", ph.L, " B=", ph.B, " draft=", ph.D)
			var worst := 0.0
			var worst_skin := 0.0
			var ok := true
			var runs: Array = [
				["side_mid_depth", Vector3(-(hbm + 3.0), -2.3, 0.0), Vector3(1, 0, 0), 3.0, 0.0],
				["side_fore_depth", Vector3(hbm + 3.0, -2.3, ShipLayout.z_of(ph, 0.25)), Vector3(-1, 0, 0), 3.0, 0.0],
				["side_deep", Vector3(hbm + 3.0, keel * 0.6 - 1.0, ShipLayout.z_of(ph, 0.55)), Vector3(-1, 0, 0), 3.0, 0.0],
				["side_aft_oblique", Vector3(hbm + 3.0, -2.3, ShipLayout.z_of(ph, 0.8)), Vector3(-1, 0, -0.9).normalized(), 4.0, 0.0],
				["surf_oblique", Vector3(-(hbm + 2.5), -1.0, ShipLayout.z_of(ph, 0.4)), Vector3(1, 0, 2.5).normalized(), 4.0, 0.0],
				["bow_surf", Vector3(0.0, -1.0, -hlh - 5.0), Vector3(0, 0, 1), 4.0, 0.0],
				["bow_on", Vector3(0.0, -2.3, -hlh - 5.0), Vector3(0, 0, 1), 4.0, 0.0],
				["stern_on", Vector3(0.0, -2.3, hlh + 5.0), Vector3(0, 0, -1), 4.0, 0.0],
				["stern_surf", Vector3(0.3, -1.0, hlh + 5.0), Vector3(0, 0, -1), 4.0, 0.0],
				["up_into_bottom", Vector3(0.0, keel - 3.5, 0.0), Vector3(0, 0, 1), 3.0, 1.35],
				["under_keel", Vector3(-(hbm + 3.0), keel - 2.6, 0.0), Vector3(1, 0, 0), (hbm * 2.0 + 7.0) / PlayerCharacter.SWIM, 0.0],
			]
			for r: Array in runs:
				var res := await _swim_run(shh, r[1], r[2], r[3], r[4])
				var e: Vector3 = res.end
				print("SWIMHULL ", r[0], " pen=", snappedf(res.pen, 0.001), " skin=", snappedf(res.skin, 0.001), " end=", e.snapped(Vector3.ONE * 0.01), " level=", res.level)
				worst = maxf(worst, res.pen)
				worst_skin = maxf(worst_skin, res.skin)
				if r[0] == "under_keel" and e.x < hbm:
					ok = false
					print("SWIMHULL FAIL under_keel không sang được mạn kia")  # no-tr
				await _wait(0.2)
			# Lặn sát mạn để chụp hình (người phải nằm ngoài vỏ).
			var g0 := shh.visual.to_global(Vector3(-(hbm + 3.0), -3.0, 0.0))
			character.enter_water(g0, 0.0)
			var to0 := shh.global_position - g0
			character.cam_yaw = atan2(-to0.x, -to0.z)
			character.cam_pitch = 0.0
			Input.action_press("move_fwd")
			await _wait(2.5)
			character.cam_yaw += 0.9
			character.cam_pitch = 0.15
			await _wait(0.4)
			await _shot("side")
			Input.action_release("move_fwd")
			# Tàu đang chạy lao vào người đứng yên dưới nước / trên mặt nước.
			for mv: Array in [["move_surf_center", 0.0, -1.0], ["move_depth_center", 0.0, -2.3], ["move_deep_off", 0.45, keel * 0.6 - 1.0], ["move_surf_off", 0.6, -1.0]]:
				shh.global_position = Vector3(600, 0, -300)
				shh.anchored = false
				shh.sail_level = 2
				shh.speed = minf(shh.max_speed(), 12.0)
				var lp: Vector3 = Vector3(float(mv[1]) * hbm, float(mv[2]), -hlh - 6.0)
				var res2 := await _swim_run(shh, lp, Vector3(0, 0, 1), (hlh * 2.0 + 12.0) / maxf(shh.speed, 1.0), 0.0, false)
				print("SWIMHULL ", mv[0], " speed=", snappedf(shh.speed, 0.1), " pen=", snappedf(res2.pen, 0.001), " skin=", snappedf(res2.skin, 0.001), " end=", (res2.end as Vector3).snapped(Vector3.ONE * 0.01), " level=", res2.level)
				worst = maxf(worst, res2.pen)
				worst_skin = maxf(worst_skin, res2.skin)
				shh.sail_level = 0
				shh.speed = 0.0
				shh.anchored = true
				await _wait(0.3)
			# Bơi thẳng vào mạn trên mặt nước: vẫn bám mạn và trèo lên boong.
			shh.global_position = Vector3(600, 0, -300)
			await _wait(0.5)
			await _test_climb_aboard()
			print("SWIMHULL MAX pen=", snappedf(worst, 0.001), " skin=", snappedf(worst_skin, 0.001), " ", "OK" if ok and worst < 0.01 else "FAIL")
			get_tree().quit()
		"sinkstraight":
			# L2: tàu địch chìm sát mạn tàu mình phải chìm thẳng xuống, không lật nghiêng đè sang, không lấn thân.
			_test_ship()
			await _wait(0.5)
			var ps := player_ship
			ps.global_position = Vector3(600, 0, -300)
			ps.rotation.y = 0.0
			ps.anchored = true
			ps.speed = 0.0
			# Camera lái nhìn từ phía trước bên phải (tàu địch nằm ở mạn phải, giữa camera và tàu mình).
			_snap_cam_heading()
			cam_yaw = ps.rotation.y + PI - 0.8
			cam_pitch = 0.18
			cam_dist = 70.0
			var sink_ok := true
			for cs: Array in [["alongside", 0.9], ["overlap", -0.6]]:
				_spawn_enemy(true)
				var es: Ship = enemies[enemies.size() - 1]
				es.rotation.y = 0.0
				es.global_position = ps.global_position + ps.right() * (ps.half_beam + es.half_beam + float(cs[1]))
				es.anchored = true
				es.boarded = true
				es.speed = 0.0
				await _wait(1.5)
				var c0 := _hull_clearance(es, ps)
				var right0 := ps.right()
				var mast_off0 := 0.0
				es.take_damage(es.max_hp * 3.0, es.global_position, ps)
				print("SINK ", cs[0], " ship=", es.spec["id"], " sinking=", es.sinking, " clear_before=", snappedf(c0, 0.01))
				var max_roll := 0.0
				var max_pitch := 0.0
				var min_clear := INF
				var max_lean := 0.0
				var n := 0
				while is_instance_valid(es) and n < 20 * 60:
					await get_tree().physics_frame
					n += 1
					if not is_instance_valid(es):
						break
					max_roll = maxf(max_roll, absf(es.visual.rotation.z))
					max_pitch = maxf(max_pitch, absf(es.visual.rotation.x))
					if n % 3 == 0:
						# Chỉ tính phần thân còn trên / gần mặt nước (đã chìm sâu thì không còn thấy).
						if es.visual.position.y > -float(es.spec["freeboard"]) - 2.0:
							min_clear = minf(min_clear, _hull_clearance(es, ps))
						for m: Dictionary in es.mast_list:
							var top := es.visual.global_transform * Vector3(0, float(m.top_y), float(m.z))
							var foot := es.visual.global_transform * Vector3(0, float(m.deck), float(m.z))
							max_lean = maxf(max_lean, absf((top - foot).dot(right0)))
					if n == 4 * 60 or n == 8 * 60:
						await _shot("%s_%d" % [cs[0], n / 60])
				print("SINK ", cs[0], " max_roll_deg=", snappedf(rad_to_deg(max_roll), 0.1), " max_pitch_deg=", snappedf(rad_to_deg(max_pitch), 0.1), " min_hull_clear=", snappedf(min_clear, 0.01), " max_mast_lean_sideways=", snappedf(max_lean, 0.01), " frames=", n)
				if max_roll > deg_to_rad(4.0) or min_clear < 0.0:
					sink_ok = false
			print("SINKSTRAIGHT ", "OK" if sink_ok else "FAIL")
			get_tree().quit()
		"sail":
			_test_ship()
			player_ship.anchored = false
			player_ship.sail_level = 2
			player_ship.rotation.y += 1.2
			await _wait(7.0)
			print("FPS ", Engine.get_frames_per_second())
			await _shot()
		"fxbench":
			# Đo FPS khi đấu pháo nặng: tàu mình kẹp giữa hai tàu địch, cả ba bắn liên tục.
			# Chạy -w --resolution 1920x1080 lúc máy rảnh, GM_SHIP=long_vuong.
			seed(4242)
			var foes := await _fx_stage(75.0)
			var sb := player_ship
			print("FXBENCH idle ", await _fx_measure())
			_fx_barrage([sb] + foes, 12.0)
			await _wait(1.0)
			print("FXBENCH barrage ", await _fx_measure())
			print("FXBENCH barrage2 ", await _fx_measure())
			print("FXBENCH barrage3 ", await _fx_measure())
			get_tree().quit()
		"fxshow":
			# K1/K2/L4: lửa nòng, mảnh gỗ, vụ nổ, rung màn hình. Chụp: -w --resolution 1600x900 + GM_SHOT.
			# GM_FXPART = muzzle | hits | boom | big (mặc định: tất cả).
			var part := OS.get_environment("GM_FXPART")
			var foes := await _fx_stage(60.0)
			var sh := player_ship
			var fl: Ship = foes[0]
			var fr: Ship = foes[1]
			if part in ["", "muzzle"]:
				# 1) Tàu mình nã loạt mạn phải: lửa phụt nòng, chớp sáng, khói dày.
				cam_yaw = PI * 0.5 + 0.8
				cam_pitch = 0.08
				cam_dist = 40.0
				await _wait(1.0)
				FX.shake_peak = 0.0
				for g in sh.gun_side.size():
					sh.gun_loaded[1][g] = true
				sh.fire(1, fr.global_position, 0.6)
				await _wait(0.1)
				await _shot("nong_a")
				await _wait(0.12)
				await _shot("nong_b")
				await _wait(0.8)
				await _shot("khoi")
				await _wait(2.0)
				await _shot("khoi_b")
				print("FXSHOW broadside shake_peak=", snappedf(FX.shake_peak, 0.01), " lights_live=", FX._lights)
			if part in ["", "hits"]:
				# 2) Cận cảnh mạn tàu địch trúng đạn: mảnh gỗ văng, rơi boong / nổi trên nước, vết cháy xém.
				var fr_side := fr.global_position - fr.right() * (fr.half_beam + 20.0)
				_cam_pin = Transform3D.IDENTITY.translated(fr_side + Vector3(0, 7.0, 12.0)).looking_at(fr.global_position + Vector3(-fr.half_beam, 2.5, 0), Vector3.UP)
				await _wait(2.5)
				for g in sh.gun_side.size():
					sh.gun_loaded[1][g] = true
				Splinters.peak = 0
				sh.fire(1, fr.global_position, 0.5)
				await _wait(0.8)
				await _shot("trung_a")
				await _wait(0.3)
				await _shot("trung_b")
				await _wait(2.0)
				await _shot("trung_c")
				print("FXSHOW hull hits splinters live=", Splinters.live_count(), " peak=", Splinters.peak, " marks=", (fr.get_meta("fx_marks", []) as Array).size())
				# Mảnh rơi trên boong tàu địch (nhìn từ trên cao).
				_cam_pin = Transform3D.IDENTITY.translated(fr.global_position + Vector3(-9.0, 16.0, 10.0)).looking_at(fr.global_position + Vector3(0, 3.0, 0), Vector3.UP)
				await _wait(0.3)
				await _shot("trung_boong")
				_cam_pin = null
				# 3) Tàu mình trúng đạn: màn hình giật.
				cam_yaw = PI * 0.5 - 0.45
				cam_pitch = 0.25
				cam_dist = 32.0
				await _wait(1.5)
				FX.shake_peak = 0.0
				for g in fr.gun_side.size():
					fr.gun_loaded[0][g] = true
				fr.fire(0, sh.global_position, 0.5)
				await _wait(0.8)
				await _shot("bitrung")
				await _wait(0.6)
				print("FXSHOW own ship hit shake_peak=", snappedf(FX.shake_peak, 0.01), " splinters live=", Splinters.live_count())
			if part == "ball":
				# Cận cảnh một vụ nổ giữa biển (để chỉnh quả cầu lửa / khói).
				var at := sh.global_position + sh.forward() * (sh.half_len + 45.0)
				_cam_pin = Transform3D.IDENTITY.translated(at + Vector3(40.0, 7.0, 6.0)).looking_at(at + Vector3(0, 7.0, 0), Vector3.UP)
				await _wait(1.0)
				if OS.get_environment("GM_SHOT") == "":
					# Khung chậm nhất quanh từng vụ nổ: có giật vì dựng shader / tạo nút không?
					for k in 3:
						var worst := 0.0
						var last := Time.get_ticks_usec()
						var t_spawn := Time.get_ticks_usec()
						FX.explosion(self, Vector3(at.x, Waves.height(at.x, at.z) + 0.5, at.z), 1.2)
						var spawn_ms := (Time.get_ticks_usec() - t_spawn) / 1000.0
						for f in 90:
							await get_tree().process_frame
							var now := Time.get_ticks_usec()
							worst = maxf(worst, (now - last) / 1000.0)
							last = now
						print("FXSHOW explosion%d spawn=%.2fms worst_frame=%.1fms" % [k, spawn_ms, worst])
				FX.explosion(self, Vector3(at.x, Waves.height(at.x, at.z) + 0.5, at.z), 1.0)
				var t_prev := 0.0
				for tt: float in [0.05, 0.15, 0.3, 0.55, 0.9, 1.5, 3.0, 6.0]:
					await _wait(tt - t_prev)
					t_prev = tt
					await _shot("ball_%d" % int(tt * 100))
				_cam_pin = null
			if part in ["", "boom"]:
				# 4) Thùng thuốc nổ trước mũi tàu mình: quả cầu lửa, sóng xung kích, cột khói.
				cam_yaw = PI - 0.75
				cam_pitch = 0.12
				cam_dist = 70.0
				await _wait(2.0)
				var bar := FireBarrel.new()
				bar.owner_ship = sh
				add_child(bar)
				bar.global_position = sh.global_position + sh.forward() * (sh.half_len + 12.0) + sh.right() * 6.0
				await _wait(0.4)
				FX.shake_peak = 0.0
				var bar_at := bar.global_position
				bar._blow()
				await _wait(0.06)
				print("FXSHOW barrel shake_now=", snappedf(FX.shake_amount(), 0.01), " cam_d=", int(get_viewport().get_camera_3d().global_position.distance_to(bar_at)))
				await _shot("no_a")
				await _wait(0.12)
				await _shot("no_b")
				await _wait(0.25)
				await _shot("no_song")
				await _wait(1.4)
				await _shot("no_khoi")
				await _wait(3.0)
				await _shot("no_khoi_b")
				print("FXSHOW barrel shake_peak=", snappedf(FX.shake_peak, 0.01))
			if part in ["", "big"]:
				# 5) Kho thuốc súng tàu địch phát nổ.
				_cam_pin = Transform3D.IDENTITY.translated(fl.global_position + Vector3(30.0, 16.0, 38.0)).looking_at(fl.global_position + Vector3(0, 4.0, 0), Vector3.UP)
				await _wait(2.0)
				for room: Dictionary in ShipLayout.rooms(fl.prof):
					if str(room.kind) == "thuoc_sung":
						fl.add_hazard("fire", Vector3(0.8, ShipLayout.level_y(fl.prof, int(room.level)), (float(room.z0) + float(room.z1)) * 0.5), int(room.level), true)
						break
				for hz: Dictionary in fl.hazards:
					if bool(hz.powder):
						hz.age = Ship.POWDER_FUSE - 0.05
				await _wait(0.2)
				await _shot("thuocsung_a")
				await _wait(0.4)
				await _shot("thuocsung_b")
				await _wait(2.0)
				await _shot("thuocsung_c")
				# 6) Pháo cối rơi xuống tàu địch.
				_cam_pin = Transform3D.IDENTITY.translated(fr.global_position + Vector3(-34.0, 14.0, 30.0)).looking_at(fr.global_position + Vector3(0, 3.0, 0), Vector3.UP)
				sh.mortar_reload = 0.0
				sh.fire_mortar(fr.global_position, 3)
				await _wait(3.55)
				await _shot("phaocoi")
				await _wait(1.5)
				# 7) Tàu địch chìm: nổ giữa thân.
				fr.max_hp = 100.0
				fr.hp = 1.0
				fr.take_damage(50.0, fr.global_position + Vector3(-fr.half_beam, 2.0, 0), sh)
				await _wait(0.9)
				await _shot("chim_a")
				await _wait(1.2)
				await _shot("chim_b")
				_cam_pin = null
			print("FXSHOW done splinter_peak=", Splinters.peak, " live=", Splinters.live_count(), " shake_peak=", snappedf(FX.shake_peak, 0.01), " fps=", Engine.get_frames_per_second())
			get_tree().quit()
		"battle":
			player_ship.global_position = Vector3(600, 0, -300)
			player_ship.rotation.y = 0.0
			player_ship.anchored = false
			player_ship.sail_level = 1
			_spawn_enemy(true)
			var e: Ship = enemies[enemies.size() - 1]
			e.global_position = player_ship.global_position + Vector3(95, 0, -20)
			e.rotation.y = 0.0
			_prev_heading = 0.0
			cam_yaw = -1.0
			cam_pitch = 0.22
			cam_dist = 75.0
			await _wait(1.5)
			_player_fire(1)
			await _wait(0.75)
			await _shot("a")
		"cabin":
			# Khoang thuyền trưởng dưới lầu lái: cửa đóng thì không vào được, mở F rồi đi vào, không xuyên vách / đồ đạc.
			_test_ship()
			await _wait(0.5)
			player_ship.global_position = Vector3(600, 0, -300)
			daynight.call("set_hour", 15.0)
			weather.call("set_state", "clear", true)
			await _wait(0.3)
			var pc := player_ship.prof
			var cb := ShipLayout.cabin(pc)
			print("CABIN ", str(player_ship.spec["id"]), " ", "có" if not cb.is_empty() else "không (lầu lái thấp)")  # no-tr
			if cb.is_empty():
				get_tree().quit()
				return
			var zq: float = cb.z0
			var out_at := Vector3(0.0, ShipLayout.floor_y(pc, 0.0, zq - 2.2), zq - 2.2)
			_enter_deck(out_at, PI)
			character.cam_yaw = PI
			character.cam_pitch = -0.12
			await _wait(1.0)
			await _shot("closed")
			Input.action_press("move_fwd")
			await _wait(2.0)
			Input.action_release("move_fwd")
			print("CLOSED blocked=", character.local.z < zq, " z=", snappedf(character.local.z - zq, 0.01))
			_update_foot()
			print("OPT ", _foot_opt.get("text", "none"))
			_interact()
			await _wait(0.8)
			print("OPEN ", ShipLayout.door_open(pc, "cabin"))
			character.cam_yaw = PI
			character.local = out_at
			character.position = out_at
			await _wait(0.6)
			await _shot("open")
			var hold_c: Array = player_ship.built.get("obstacles_hold", [])
			var clear := func() -> float:
				var m := 99.0
				for ob: Dictionary in hold_c:
					if int(ob.get("level", 1)) == 0:
						m = minf(m, Vector2(character.local.x - float(ob.x), character.local.z - float(ob.z)).length() - float(ob.r) - 0.3)
				return m
			await _walk_path(_ship_path(character.local, func(v: Vector3) -> bool:
				return ShipLayout.in_cabin(pc, v) and v.z > float(cb.z1) - 1.6 and absf(v.x) < 1.2))
			print("INSIDE in_cabin=", ShipLayout.in_cabin(pc, character.local), " level=", character.level, " y=", snappedf(character.local.y - float(cb.y), 0.01), " clear=", snappedf(clear.call(), 0.01))
			_update_room()
			print("ROOMNAME ", _room_now)
			character.cam_yaw = 0.0
			character.cam_pitch = -0.15
			await _wait(1.0)
			await _shot("fwd")
			# Nhìn về đuôi (cửa sổ): đứng giữa khoang.
			var mid := Vector3(0.0, float(cb.y), lerpf(float(cb.z0), float(cb.z1), 0.52))
			character.local = mid
			character.position = mid
			character.cam_yaw = PI
			character.cam_pitch = -0.1
			await _wait(1.0)
			await _shot("aft")
			# Đi thẳng vào vách mạn và vào bàn: không xuyên qua.
			var worst := 99.0
			for side: float in [1.0, -1.0]:
				character.local = mid + Vector3(0, 0, -1.6)
				character.position = character.local
				character.cam_yaw = atan2(-side, 0.0)
				var c0: float = minf(clear.call(), 0.0)
				Input.action_press("move_fwd")
				for f in 150:
					await get_tree().physics_frame
					worst = minf(worst, clear.call() - c0)
				Input.action_release("move_fwd")
				print("WALL side=", side, " x=", snappedf(character.local.x, 0.01), " limit=", snappedf(ShipLayout.cabin_half(pc, character.local.z), 0.01), " ok=", absf(character.local.x) <= ShipLayout.cabin_half(pc, character.local.z) + 0.01)
			for ob: Dictionary in hold_c:
				if int(ob.get("level", 1)) != 0:
					continue
				var from := Vector3(float(ob.x), float(cb.y), float(ob.z)) + Vector3(0, 0, -(float(ob.r) + 1.2))
				if not ShipLayout.in_cabin(pc, from) or from.z < float(cb.z0) + 0.5:
					continue
				character.local = from
				character.position = from
				if clear.call() < 0.0:
					continue
				character.cam_yaw = PI
				Input.action_press("move_fwd")
				for f2 in 30:
					await get_tree().physics_frame
					worst = minf(worst, clear.call())
				Input.action_release("move_fwd")
			print("FURNITURE min_clear=", snappedf(worst, 0.01), " ok=", worst > -0.06)
			var bed: Vector3 = player_ship.built.get("cabin_bed", Vector3.ZERO)
			await _walk_path(_ship_path(character.local, func(v: Vector3) -> bool:
				return ShipLayout.in_cabin(pc, v) and v.distance_to(bed) < 1.6))
			_update_foot()
			print("BED ", _foot_opt.get("type", "none"))
			character.cam_yaw = atan2(-(bed.x - character.local.x), -(bed.z - character.local.z))
			character.cam_pitch = -0.25
			await _wait(0.8)
			await _shot("bed")
			# Ra lại boong, đóng cửa, thử vào: bị chặn.
			await _walk_path(_ship_path(character.local, func(v: Vector3) -> bool:
				return ShipLayout.deck_of(pc, v) == 0 and not ShipLayout.in_cabin(pc, v) and v.z < zq - 1.0 and absf(v.x) < 0.5))
			_update_foot()
			print("OPT2 ", _foot_opt.get("text", "none"))
			_interact()
			await _wait(0.8)
			character.cam_yaw = PI
			Input.action_press("move_fwd")
			await _wait(2.0)
			Input.action_release("move_fwd")
			print("RECLOSED blocked=", not ShipLayout.in_cabin(pc, character.local), " open=", ShipLayout.door_open(pc, "cabin"))
			get_tree().quit()
		"hatchdoor":
			# Miệng hầm để mở: người chơi đi bộ không xuống / lên được, F diễn cảnh rồi sang đầu bên kia; thuỷ thủ đi
			# thẳng qua cầu thang, không ai bị ẩn hay kẹt.
			_test_ship()
			await _wait(0.5)
			player_ship.global_position = Vector3(600, 0, -300)
			daynight.call("set_hour", 15.0)
			weather.call("set_state", "clear", true)
			cutscene.enabled = true
			await _wait(0.3)
			var hbad: Array = []
			var hok := func(c: bool, what: String) -> void:
				print("HATCH_CUT ", "ok " if c else "FAIL ", what)
				if not c:
					hbad.append(what)
			var ph := player_ship.prof
			var s0: Dictionary = ShipLayout.stairs(ph)[0]
			var dh := signf(float(s0.z_bot) - float(s0.z_top))
			var xm2: float = (float(s0.x0) + float(s0.x1)) * 0.5
			var zt: float = s0.z_top
			var start2 := Vector3(xm2, ShipLayout.floor_y(ph, xm2, zt - 1.2 * dh), zt - 1.2 * dh)
			var face := atan2(0.0, -dh)
			_enter_deck(start2, face)
			character.cam_yaw = face + 0.35
			character.cam_pitch = -0.3
			await _wait(1.0)
			await cutscene._snap("closed")
			character.cam_yaw = face
			Input.action_press("move_fwd")
			await _wait(2.0)
			Input.action_release("move_fwd")
			hok.call(character.level == "deck" and (character.local.z - zt) * dh < 0.05, "di_bo_khong_xuong_duoc")
			_update_foot()
			hok.call(str(_foot_opt.get("text", "")) == tr("[F] Xuống hầm"), "nhac_xuong_ham (%s)" % _foot_opt.get("text", ""))
			for down: bool in [true, false]:
				_update_foot()
				_interact()
				var tag := "down" if down else "up"
				hok.call(cutscene.state == "hatch" and get_tree().paused, tag + "_dang_dien")
				var total: float = cutscene.get("_hatch_len")
				hok.call(total >= 4.0 and total <= 6.5, tag + "_dai_vua_phai (%.1f s)" % total)
				var marks: Array = [0.1, 0.24, 0.37, 0.5, 0.63, 0.76, 0.93]
				var t := 0.0
				var mi := 0
				var rail_cut := {}
				var worst := 0.0
				var samples := 0
				while cutscene.state == "hatch" and t < 12.0:
					await get_tree().process_frame
					if cutscene.state != "hatch":
						break
					t = float(cutscene.get("_t"))
					# Tay vịn (đoạn thẳng cao 0,9 m trên bậc) không cắt qua thân người.
					var hsk: Skeleton3D = cutscene.stair_hero.skeleton
					var rx: float = float(s0.x0) + 0.04 if xm2 > 0.0 else float(s0.x1) - 0.04
					var up0 := ShipBuilder.deck_y(ph, ShipLayout.t_of(ph, zt))
					var lo0 := ShipLayout.level_y(ph, 1)
					var f0 := clampf((0.9 - ShipLayout.COAMING_H + 0.1) / maxf(up0 - lo0, 0.1), 0.0, 0.4)
					var ra := Vector3(rx, lerpf(up0, lo0, f0) + 0.9, lerpf(zt, float(s0.z_bot), f0))
					var rb := Vector3(rx, lo0 + 0.9, float(s0.z_bot))
					for bone: String in ["hips", "spine.001", "spine.003", "thigh.L", "thigh.R", "upper_arm.L", "upper_arm.R", "head"]:
						var bp := player_ship.visual.to_local(hsk.global_transform * hsk.get_bone_global_pose(hsk.find_bone("DEF-" + bone)).origin)
						var br: float = {"hips": 0.14, "spine.001": 0.13, "spine.003": 0.14, "head": 0.11}.get(bone, 0.07)
						var cut := br + 0.045 - bp.distance_to(Geometry3D.get_closest_point_to_segment(bp, ra, rb))
						if cut > float(rail_cut.get("d", 0.0)):
							rail_cut = {"d": cut, "bone": bone, "t": t}
					# Chân trụ (bàn chân gần một chỗ đặt nhất) phải nằm đúng mặt bậc.
					var sk: Skeleton3D = cutscene.stair_hero.skeleton
					var best := 99.0
					for ankle: Vector3 in cutscene.stair_pose.solved:
						var w := sk.global_transform * ankle
						var l := player_ship.visual.to_local(w)
						l.y -= cutscene.stair_pose.ankle()
						for v: Vector3 in cutscene.stair_plants:
							if absf(l.z - v.z) < 0.06:
								best = minf(best, absf(l.y - v.y))
					if best < 99.0:
						worst = maxf(worst, best)
						samples += 1
					if mi < marks.size() and t >= float(marks[mi]) * total:
						print("DBGS ", tag, mi, " t=", t)
						await cutscene._snap("%s%d" % [tag, mi])
						print("DBGE ", cutscene.state, " ", cutscene.get("_t"))
						mi += 1
				hok.call(float(rail_cut.get("d", 0.0)) < 0.03, tag + "_tay_vin_khong_cat_nguoi %s" % rail_cut)
				hok.call(samples > 8 and worst < 0.07, tag + "_chan_dat_dung_bac (lech %.3f, %d khung)" % [worst, samples])
				await _wait(0.6)
				var want := "hold" if down else "deck"
				hok.call(cutscene.state == "" and not get_tree().paused and character.level == want and character.visible and hud.visible,
					"%s_toi_noi (%s)" % [tag, character.level])
				character.cam_pitch = -0.2
				await _wait(0.5)
				await cutscene._snap(tag + "_xong")
				if down:
					# Đi ngược lên thang thì bị chặn.
					character.cam_yaw = atan2(0.0, dh)
					Input.action_press("move_fwd")
					await _wait(2.0)
					Input.action_release("move_fwd")
					hok.call(ShipLayout.deck_of(ph, character.local) == 1, "di_bo_khong_len_duoc")
					character.local = ShipLayout.hold_entry(ph)
					character.position = character.local
					await _wait(0.2)
					_update_foot()
					hok.call(str(_foot_opt.get("text", "")) == tr("[F] Lên boong"), "nhac_len_boong (%s)" % _foot_opt.get("text", ""))
			# Bỏ qua bằng phím F.
			_update_foot()
			_interact()
			await _wait(0.5)
			for pressed: bool in [true, false]:
				var ev := InputEventAction.new()
				ev.action = "interact"
				ev.pressed = pressed
				Input.parse_input_event(ev)
				await get_tree().process_frame
			await _wait(0.2)
			hok.call(cutscene.state == "" and character.level == "hold", "bo_qua_bang_F")
			# Thuỷ thủ đi qua miệng hầm (người chơi đứng ngay cạnh): tới nơi, không dịch chuyển.
			_force_alarm = true
			hide_below = false      # ở đây ai không hiện nghĩa là kẹt
			Crew.hire(999, player_ship.crew_max)
			_spawn_player_crew(player_ship)
			var people2: Array = player_ship.crew.filter(func(c: Fighter) -> bool: return c.alive and str(c.station.kind) != "top")
			character.enter_ship(player_ship, start2, "deck", face + 0.35)
			await _wait(1.0)
			Fighter.route_snaps = 0
			for k in people2.size():
				(people2[k] as Fighter).assign((people2[(k + people2.size() / 2) % people2.size()] as Fighter).station)
			var t5 := 0.0
			var moving2 := 99
			var shot5 := false
			while moving2 > 0 and t5 < 60.0:
				await get_tree().physics_frame
				t5 += get_physics_process_delta_time()
				if t5 > 2.5 and not shot5:
					shot5 = true
					await cutscene._snap("crew_stair")
				moving2 = people2.filter(func(c: Fighter) -> bool: return not c.route.is_empty()).size()
			print("CREW_HATCH arrived_all=", moving2 == 0, " after ", snappedf(t5, 0.1), "s snaps=", Fighter.route_snaps)
			hok.call(people2.filter(func(c: Fighter) -> bool: return c.alive and not c.human.visible).is_empty(), "khong_ai_bi_an")
			hok.call(moving2 == 0, "thuy_thu_qua_cau_thang_toi_noi")
			print("HATCH_CUT ", "OK" if hbad.is_empty() else "FAIL " + str(hbad))
			get_tree().quit()
		"gundeck":
			# Tầng pháo dưới: mỗi lỗ pháo một khẩu, nòng thò ra ngoài nhìn từ xa vẫn thấy; tổ pháo đứng sau khẩu.
			_test_ship()
			await _wait(0.5)
			var sg2 := player_ship
			sg2.global_position = Vector3(600, 0, -300)
			sg2.rotation.y = 0.0
			daynight.call("set_hour", 15.0)
			weather.call("set_state", "clear", true)
			await _wait(0.3)
			var pg := sg2.prof
			var per := {}
			for m: Vector3 in sg2.built["muzzles_l"]:
				var lv := ShipLayout.deck_of(pg, m - Vector3(0, 0.5, 0))
				per[lv] = int(per.get(lv, 0)) + 1
			print("MUZZLES per_level=", per, " total_l=", (sg2.built["muzzles_l"] as Array).size(), " r=", (sg2.built["muzzles_r"] as Array).size())
			_force_alarm = true
			Crew.hire(999, sg2.crew_max)
			_spawn_player_crew(sg2)
			var tg := 0.0
			var manned2 := 0
			var need2 := 0
			while tg < 40.0:
				await _wait(0.5)
				tg += 0.5
				manned2 = 0
				need2 = 0
				for c_v in sg2.crew:
					var fg: Fighter = c_v
					if str(fg.station.kind) == "gun":
						need2 += 1
						if fg.at_station():
							manned2 += 1
				if manned2 == need2:
					break
			# Người ở trạm pháo tầng dưới đứng sau khẩu của mình: cùng tầng với lỗ pháo, lệch dọc tàu ít
			# (trạm sát miệng thang bị dời ra quá đầu thang nên có thể lệch tới ~2,5 m).
			var far := 0
			var lower_st := 0
			var max_dz := 0.0
			for st: Dictionary in sg2.get_meta("stations"):
				if str(st.kind) != "gun" or int(st.level) == 0:
					continue
				lower_st += 1
				var mz: Vector3 = (sg2.built["muzzles_l"] as Array)[int(st.gun)]
				var dzs := absf((st.pos as Vector3).z - mz.z)
				max_dz = maxf(max_dz, dzs)
				if dzs > 3.0 or ShipLayout.deck_of(pg, st.pos) != ShipLayout.deck_of(pg, mz - Vector3(0, 0.5, 0)):
					far += 1
			print("GUNCREW manned=", manned2, "/", need2, " lower_stations=", lower_st, " wrong=", far, " max_dz=", snappedf(max_dz, 0.01), " after ", tg, "s")
			var levels: Array = per.keys()
			levels.sort()
			for lv2: int in levels:
				if lv2 == 0:
					continue
				var zs: Array = []
				for m2: Vector3 in sg2.built["muzzles_l"]:
					if ShipLayout.deck_of(pg, m2 - Vector3(0, 0.5, 0)) == lv2:
						zs.append(m2.z)
				zs.sort()
				var at2 := Vector3(0.6, ShipLayout.level_y(pg, lv2), float(zs[0]) - 2.2)
				_enter_deck(at2, PI)
				character.enter_ship(sg2, at2, "hold", PI)
				character.cam_yaw = PI - 0.55
				character.cam_pitch = -0.12
				await _wait(1.2)
				await _shot("lv%d" % lv2)
			_enter_sail()
			cam_yaw = PI * 0.5
			cam_pitch = 0.06
			cam_dist = sg2.half_len + 30.0
			await _wait(1.5)
			print("HOLD visible from outside=", (sg2.built["hold"] as Node3D).visible)
			await _shot("outside")
			cam_yaw = 0.0
			cam_pitch = 0.06
			cam_dist = sg2.half_len + 16.0
			await _wait(1.2)
			await _shot("stern")
			get_tree().quit()
		"port":
			await _wait(0.5)
			_do_land({"type": "port", "island": islands[0]})
			await _wait(1.0)
			await _shot("pier")
			var isl: Island = islands[0]
			var npc: Node3D = isl.npcs[0]
			character.place(npc.global_position + Vector3(2.2, 0.3, 1.2), 0.9)
			await _wait(1.2)
			await _shot("npc")
			var tc := isl.surface_point(isl.town_center.x, isl.town_center.y)
			character.place(tc + Vector3(0, 0.4, 0), atan2(isl.port_dir.x, isl.port_dir.y))
			await _wait(1.2)
			await _shot("town")
		"shore":
			# J2: công trình trên bờ. GM_ISL = chỉ số đảo cảng (mặc định 0). Chạy có cửa sổ, đặt GM_SHOT.
			_test_ship()
			await _wait(0.5)
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			weather.call("set_state", "clear", true)
			daynight.call("set_hour", 10.0)
			var ti: Island = islands[int(OS.get_environment("GM_ISL")) if OS.get_environment("GM_ISL") != "" else 0]
			_do_land({"type": "port", "island": ti})
			await _wait(1.0)
			hud.visible = false
			var cs := Camera3D.new()
			cs.far = 7000.0
			cs.near = 0.2
			cs.fov = 60.0
			add_child(cs)
			cs.current = true
			for isl_s: Island in islands:
				var kinds_s: Array = []
				for st_s: Dictionary in isl_s.settle_sites:
					kinds_s.append(st_s["kind"])
				print("SHORE ", isl_s.def["id"], " houses=", isl_s.houses_built, " built=", isl_s.built_spots.size(), " sites=", kinds_s)
			var o3 := Vector3(ti.port_dir.x, 0, ti.port_dir.y)
			var s3 := Vector3(-o3.z, 0, o3.x)
			var tcg := ti.surface_point(ti.town_center.x, ti.town_center.y)
			var view := func(from: Vector3, at: Vector3, nm: String, wait_s := 1.5) -> void:
				character.place(from - Vector3(0, 1.0, 0) - (at - from).normalized() * 3.0 * Vector3(1, 0, 1), 0.0)
				cs.global_position = from
				cs.look_at(at)
				await _wait(wait_s)
				await _shot(nm)
			var gp := func(a: float, l: float, dy: float) -> Vector3:
				var q := ti.town_center + ti.port_dir * a + Vector2(-ti.port_dir.y, ti.port_dir.x) * l
				return ti.surface_point(q.x, q.y) + Vector3(0, dy, 0)
			cs.global_position = ti.position + o3 * (ti.shore_r + 150.0) + s3 * 30.0 + Vector3(0, 30.0, 0)
			cs.look_at(tcg + Vector3(0, 4.0, 0))
			await _wait(2.5)
			print("SHORE fps_sea ", await _measure())
			await _shot("town_sea")
			await view.call(gp.call(-36.0, 30.0, 1.7), gp.call(-55.0, 8.0, 3.0), "street_back")
			await view.call(gp.call(4.0, 36.0, 1.7), gp.call(-21.0, 49.0, 3.0), "street_side")
			await view.call(gp.call(-6.0, -34.0, 1.7), gp.call(-21.0, -49.0, 3.0), "street_side2")
			var pe := ti.pier_end
			await view.call(Vector3(ti.position.x, 0, ti.position.z) + o3 * (ti.shore_r - 14.0) + s3 * 1.2 + Vector3(0, Island.PIER_Y + 1.7, 0), pe + Vector3(0, 0.5, 0), "pier")
			await view.call(pe - o3 * 22.0 + s3 * 11.0 + Vector3(0, 0.2, 0), pe - o3 * 34.0 + Vector3(0, 0.2, 0), "pier_side")
			for st: Dictionary in ti.settle_sites:
				var sp: Vector3 = st["pos"]
				var sd: Vector3 = st["dir"]
				var tg := Vector3(-sd.z, 0, sd.x)
				match str(st["kind"]):
					"lighthouse":
						await view.call(sp + sd * 55.0 + tg * 25.0 - Vector3(0, sp.y - 8.0, 0), sp - Vector3(0, 6.0, 0), "lighthouse")
						await view.call(sp - sd * 14.0 + tg * 6.0 - Vector3(0, 16.0, 0), sp - Vector3(0, 10.0, 0), "lighthouse_near")
					"slipway":
						await view.call(sp + tg * 12.0 + sd * 6.0 + Vector3(0, 4.0, 0), sp + Vector3(0, 0.5, 0), "slipway")
					"quay":
						await view.call(sp + sd * 14.0 + tg * 10.0 + Vector3(0, 3.0, 0), sp - sd * 6.0 + Vector3(0, 1.0, 0), "quay")
			var done := {}
			for isl_w: Island in islands:
				for st2: Dictionary in isl_w.settle_sites:
					var k2 := str(st2["kind"])
					if not k2 in ["hamlet", "ruin"] or done.has(k2):
						continue
					done[k2] = true
					var p2: Vector3 = st2["pos"]
					var d2: Vector3 = st2["dir"]
					var t2 := Vector3(-d2.z, 0, d2.x)
					player_ship.global_position = p2 + d2 * 160.0
					player_ship.global_position.y = 0.0
					if k2 == "hamlet":
						await view.call(Vector3(p2.x, 0, p2.z) + d2 * 38.0 + t2 * 10.0 + Vector3(0, 7.0, 0), p2 + Vector3(0, 1.5, 0), "hamlet", 3.0)
						await view.call(p2 - d2 * 4.0 + t2 * 6.0 + Vector3(0, 2.2, 0), p2 + d2 * 6.0 + Vector3(0, 1.0, 0), "hamlet_near")
					else:
						await view.call(p2 + d2 * 20.0 + t2 * 8.0 + Vector3(0, 5.0, 0), p2 + Vector3(0, 2.5, 0), "ruin", 3.0)
			for isl_c: Island in islands:
				if not isl_c.chests.is_empty() and is_instance_valid(isl_c.chests[0]["node"]):
					var cn: Node3D = isl_c.chests[0]["node"]
					player_ship.global_position = Vector3(cn.global_position.x, 0, cn.global_position.z) + Vector3(isl_c.extent(Vector2.RIGHT) + 60.0, 0, 0)
					var fw := cn.global_transform.basis.z
					await view.call(cn.global_position + fw * 2.4 + Vector3(0.8, 1.4, 0), cn.global_position + Vector3(0, 0.5, 0), "chest", 2.0)
					break
			get_tree().quit()
		"seabed":
			# J2: đáy biển quanh đảo. Lặn ở 2 đảo (GM_ISLS="3,0"), chụp san hô / tảo bẹ / cá + một cảnh từ mặt nước.
			_test_ship()
			await _wait(0.5)
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			weather.call("set_state", "clear", true)
			daynight.call("set_hour", 11.0)
			hud.visible = false
			var cb := Camera3D.new()
			cb.far = 3000.0
			cb.near = 0.1
			cb.fov = 65.0
			add_child(cb)
			cb.current = true
			var ids := (OS.get_environment("GM_ISLS") if OS.get_environment("GM_ISLS") != "" else "3,0").split(",")
			for ii in ids.size():
				var isl_b: Island = islands[int(ids[ii])]
				var sb: Node = isl_b.get_meta("seabed")
				sb.call("materialize")
				var spots: Array = sb.get("spots")
				var kelps: Array = sb.get("kelp_spots")
				var sch: Array = sb.get("schools")
				print("SEABED ", isl_b.def["id"], " patches=", spots.size(), " kelp=", kelps.size(), " schools=", sch.size())
				if spots.is_empty():
					continue
				var best: Vector3 = spots[0]
				for sp2: Vector3 in spots:
					if sp2.y < best.y and sp2.y > -7.0:
						best = sp2
				var out_b := Vector3(best.x - isl_b.position.x, 0, best.z - isl_b.position.z).normalized()
				player_ship.global_position = Vector3(best.x, 0, best.z) + out_b * 80.0
				character.enter_water(Vector3(best.x, -1.0, best.z) + out_b * 5.0, 0.0)
				cb.global_position = best + out_b * 7.0 + Vector3(0, 1.6, 0)
				cb.global_position.y = minf(cb.global_position.y, -0.8)
				cb.look_at(best + Vector3(0, 0.4, 0))
				await _wait(2.0)
				print("SEABED fps_under ", await _measure())
				await _shot("coral_%s" % isl_b.def["id"])
				cb.global_position = best + out_b * 3.8 + Vector3(1.2, 1.9, 0)
				cb.global_position.y = minf(cb.global_position.y, -0.8)
				cb.look_at(best + Vector3(0, 0.2, 0))
				await _wait(1.0)
				await _shot("coral_near_%s" % isl_b.def["id"])
				if not kelps.is_empty():
					var kp: Vector3 = kelps[0]
					var ko := Vector3(kp.x - isl_b.position.x, 0, kp.z - isl_b.position.z).normalized()
					cb.global_position = kp + ko * 11.0 + Vector3(0, 1.2, 0)
					cb.look_at(kp + Vector3(0, 2.5, 0))
					await _wait(1.5)
					await _shot("kelp_%s" % isl_b.def["id"])
				if not sch.is_empty():
					var fs: Node3D = sch[0]
					cb.global_position = fs.global_position + Vector3(6.0, 0.6, 3.0)
					cb.global_position.y = minf(cb.global_position.y, -0.6)
					cb.look_at(fs.global_position)
					await _wait(1.2)
					await _shot("fish_%s" % isl_b.def["id"])
				if ii == 0:
					cb.global_position = best + out_b * 9.0 + Vector3(0, -best.y + 2.2, 0)
					cb.look_at(best)
					await _wait(1.5)
					print("SEABED fps_surface ", await _measure())
					await _shot("surface")
			cb.global_position = player_ship.global_position + Vector3(0, 25, 60)
			cb.look_at(player_ship.global_position)
			await _wait(1.0)
			print("SEABED fps_sail ", await _measure())
			get_tree().quit()
		"shop":
			await _wait(0.5)
			_do_land({"type": "port", "island": islands[0]})
			await _wait(0.5)
			Game.add_gold(60000)
			hud.open_shop("Cảng Bình Minh")  # no-tr
			await _wait(0.6)
			await _shot("a")
			hud.close_modal()
		"bigmap":
			await _bigmap_test()
		"map":
			await _wait(1.0)
			hud.toggle_map()
			await _wait(0.5)
			await _shot()
		"help":
			await _wait(1.0)
			await _shot()
		"hudshow":
			await preload("res://scripts/ui_test.gd").new().run(self)
		"i18n":
			# Soát bản dịch: GM_LANG=en GM_SCENE=i18n godot --headless --path .  → in "I18N-VI ..." cho chữ còn tiếng Việt.
			await _i18n_tour()
		"dat_lien_moi":
			await preload("res://scripts/land_test.gd").new().run(self)   # AB3/AB5/AB6
		"cities":
			# O2: đi qua từng thành phố / làng trên lục địa (in tên, số nhà, dân), rồi đi bộ trên đường đất giữa các nơi.
			# GM_SHOT=<ảnh.png> để chụp mỗi nơi; chạy -w --resolution 1600x900 (hoặc --headless chỉ để soát).
			_general_t = 1e9
			_sea_t = 1e9
			if weather != null:
				weather.call("set_state", "clear", true)
			if daynight != null:
				daynight.call("set_hour", 10.0)
			for e_c in enemies.duplicate():
				(e_c as Node).queue_free()
			enemies.clear()
			print("CITIES radius=", Game.WORLD_RADIUS, " islands=", islands.size(), " roads=", mainland.road_report)
			var bad_c := 0
			_enter_sail()
			_do_land({"type": "port", "island": islands[0]})
			await _wait(1.0)
			mode = Mode.FOOT
			character.set_active(true)
			for isl_c: Island in islands:
				if not bool(isl_c.def.get("main", false)) or not isl_c.fort_site.is_empty():
					continue
				var spot_l: Vector2 = isl_c.walk_center if not isl_c.walk_pts.is_empty() else (isl_c.town_center if isl_c.has_port else isl_c._special.get("village", [Vector2.ZERO])[0])
				var outd: Vector2 = (isl_c._special["town"]["out"] if isl_c._special.has("town") else (isl_c.port_dir if isl_c.has_port else Vector2.RIGHT))
				var stand := isl_c.surface_point(spot_l.x, spot_l.y)
				mainland.prepare(stand)
				character.place(stand + Vector3(0, 1.0, 0), atan2(outd.x, outd.y))
				await _wait(2.5)
				var people_n := 0
				for cr_v: Variant in crowds:
					if (cr_v as Crowd).isl == isl_c:
						people_n = (cr_v as Crowd).people.size()
				var cp := character.global_position
				var gnd := mainland.surface_height(cp.x, cp.z)
				var ok_c := isl_c.houses_built > 0 and absf(cp.y - gnd) < 3.0
				if not ok_c:
					bad_c += 1
				print("CITY ", isl_c.def["id"], " ", isl_c.def["name"], " port=", isl_c.def.get("port", "-"), " houses=", isl_c.houses_built, " npcs=", isl_c.npcs.size(), " crowd=", people_n, " walk_pts=", isl_c.walk_pts.size(), " y=", snappedf(cp.y, 0.1), " ground=", snappedf(gnd, 0.1), " ok=", ok_c)
				if OS.get_environment("GM_SHOT") != "":
					character.cam_yaw = atan2(outd.x, outd.y) + 0.35
					character.cam_pitch = -0.18
					await _wait(1.0)
					await _shot(str(isl_c.def["id"]))
				# O4c: đi thẳng vào công trình (lò, nhà thờ, toà thị chính, cổng...) phải bị chặn lại (không đi xuyên vật thể).
				for pr_v: Variant in isl_c.get_meta("o4c_probes", []):
					var pr: Array = pr_v
					var from_p: Vector3 = isl_c.position + (pr[1] as Vector3)
					var dir_p: Vector2 = pr[2]
					character.place(from_p + Vector3(0, 0.6, 0), atan2(-dir_p.x, -dir_p.y))
					character.cam_yaw = atan2(-dir_p.x, -dir_p.y)
					await _wait(0.6)
					var st_p := character.global_position
					Input.action_press("move_fwd")
					var top_y := st_p.y
					for _k in 30:
						await _wait(0.1)
						top_y = maxf(top_y, character.global_position.y)
					Input.action_release("move_fwd")
					await _wait(0.2)
					var mv := character.global_position - st_p
					var along := Vector2(mv.x, mv.z).dot(dir_p)
					# Có khối va chạm chắn trên đường (tia ngang ở tầm gối và ngực). Người có thể leo qua tường
					# (parkour), nên quãng đi được chỉ in ra để xem, còn đạt / không do tia quyết định.
					var sp3 := get_world_3d().direct_space_state
					var d3 := Vector3(dir_p.x, 0, dir_p.y) * float(pr[3])
					var hit_n := 0
					for hy: float in [0.35, 1.0]:
						var a3 := from_p + Vector3(0, hy, 0)
						var q3 := PhysicsRayQueryParameters3D.create(a3, a3 + d3, 1)
						if not sp3.intersect_ray(q3).is_empty():
							hit_n += 1
					var ok_p := hit_n > 0
					if not ok_p:
						bad_c += 1
					print("PROBE ", pr[0], " blocked=", hit_n, "/2 walked=", snappedf(along, 0.01), " climb=", snappedf(top_y - st_p.y, 0.01), " max=", pr[3], " ok=", ok_p)
				# O4c: góc chụp riêng từng công trình (camera rời, không bị cột / người che).
				if OS.get_environment("GM_SHOT") != "" and isl_c.has_meta("o4c_views"):
					var cam_v := Camera3D.new()
					cam_v.far = 4000.0
					cam_v.near = 0.1
					cam_v.fov = 62.0
					add_child(cam_v)
					cam_v.current = true
					hud.visible = false
					for vw_v: Variant in isl_c.get_meta("o4c_views"):
						var vw: Array = vw_v
						cam_v.global_position = isl_c.position + (vw[1] as Vector3)
						cam_v.look_at(isl_c.position + (vw[2] as Vector3))
						await _wait(1.2)
						await _shot(str(vw[0]))
					cam_v.queue_free()
					hud.visible = true
					if character.camera != null:
						character.camera.current = true
			# Đi bộ trên đường đất: giữa mỗi tuyến, đi 8 giây theo hướng đường.
			for li in mainland.roads.size():
				var pts: PackedVector2Array = mainland.roads[li]
				var mi := pts.size() / 2
				var a2: Vector2 = pts[mi]
				var b2: Vector2 = pts[mi + 3]
				var dir2 := (b2 - a2).normalized()
				var st3 := Vector3(a2.x, mainland.height(a2.x, a2.y) + 1.0, a2.y)
				mainland.prepare(st3)
				character.place(st3, atan2(-dir2.x, -dir2.y))
				await _wait(1.0)
				Input.action_press("move_fwd")
				await _wait(8.0)
				Input.action_release("move_fwd")
				var cp2 := character.global_position
				var moved := Vector2(cp2.x - a2.x, cp2.z - a2.y).length()
				var on_road := mainland.road_at(cp2.x, cp2.z).x
				if moved < 20.0:
					bad_c += 1
				print("ROAD ", mainland.road_ends[li], " moved=", int(moved), " off_road=", snappedf(on_road, 0.1), " y=", snappedf(cp2.y, 0.1), " ground=", snappedf(mainland.surface_height(cp2.x, cp2.z), 0.1))
				if OS.get_environment("GM_SHOT") != "" and li % 3 == 0:
					character.cam_yaw = atan2(-dir2.x, -dir2.y)
					character.cam_pitch = -0.1
					await _wait(0.8)
					await _shot("road%d" % li)
			if OS.get_environment("GM_SHOT") != "":
				_enter_sail()
				hud.toggle_map()
				await _wait(0.6)
				await _shot("map")
				hud.toggle_map()
			print("CITIES OK" if bad_c == 0 else "CITIES FAIL bad=%d" % bad_c)
			get_tree().quit()
		"mainland":
			# J3: lục địa tây nam. Đo FPS: chạy -w --resolution 1920x1080 lúc máy rảnh (tắt vsync ở đây).
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			_general_t = 1e9
			_sea_t = 1e9
			if weather != null:
				weather.call("set_state", "clear", true)
			if daynight != null:
				daynight.call("set_hour", 10.5)
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			var cap: Island = null
			for isl_m: Island in islands:
				if str(isl_m.def["id"]) == "lam_hai":
					cap = isl_m
			print("MAINLAND physics=", ProjectSettings.get_setting("physics/3d/physics_engine"), " supers=", mainland._supers.size())
			for isl_m2: Island in islands.slice(ISLANDS.size()):
				print("MAINLAND site ", isl_m2.def["id"], " at ", Vector2i(int(isl_m2.position.x), int(isl_m2.position.z)), " houses=", isl_m2.houses_built, " port=", isl_m2.has_port, " fort=", not isl_m2.fort_site.is_empty())
			var mland := mainland
			if OS.get_environment("GM_ML_AI") != "":
				# Tàu máy chạy dọc bờ lục địa 2 phút: có mắc cạn / chạy lên đất không (chạy --headless --fixed-fps 20).
				_test_ship()
				var pp0 := Mainland.SW * (mland.coast_u(1500.0) - 700.0) + Mainland.ALONG * 1500.0
				player_ship.global_position = Vector3(pp0.x, 0.0, pp0.y)
				player_ship.anchored = true
				_general_t = 1e9
				for iv in 10:
					var vv := -500.0 + iv * 450.0
					var pv := Mainland.SW * (mland.coast_u(vv) - 420.0) + Mainland.ALONG * vv
					_spawn_enemy(false, "", Vector3(pv.x, 0.0, pv.y))
				print("ML_AI spawned=", enemies.size())
				var aground := 0
				var deepest_in := -9999.0
				var stuck := {}
				var stuck_n := 0
				for step in 1200:
					await _wait(0.1)
					for e_v: Variant in enemies:
						if not is_instance_valid(e_v) or (e_v as Ship).sinking:
							continue
						var es: Ship = e_v
						var ep := es.global_position
						deepest_in = maxf(deepest_in, mland.sdist(ep.x, ep.z))
						if terrain_height(ep) > -float(es.spec["draft"]) * 0.8:
							aground += 1
						var eid := es.get_instance_id()
						if es.sail_level > 0 and absf(es.speed) < 1.0:
							stuck[eid] = float(stuck.get(eid, 0.0)) + 0.1
							if is_equal_approx(snappedf(float(stuck[eid]), 0.1), 8.0):
								stuck_n += 1
						else:
							stuck[eid] = 0.0
				print("ML_AI aground_samples=", aground, " closest_to_coast(sdist)=", int(deepest_in), " stuck_over_8s=", stuck_n, " alive=", enemies.filter(func(e: Variant) -> bool: return is_instance_valid(e)).size())
				get_tree().quit()
				return
			# 0) Thị trấn Bình Minh để so (cùng lần chạy, cùng cài đặt).
			_do_land({"type": "port", "island": islands[0]})
			await _wait(4.0)
			print("MAINLAND ref_town ", await _frame_stats(4.0))
			_enter_sail()
			# 1) Chạy dọc bờ cách ~380 m, buồm căng, đo FPS + khung tệ nhất.
			var sh := player_ship
			var v0 := -2900.0
			var u0 := mland.coast_u(v0) - 380.0
			var p0 := Mainland.SW * u0 + Mainland.ALONG * v0
			sh.global_position = Vector3(p0.x, 0.0, p0.y)
			sh.rotation.y = atan2(-Mainland.ALONG.x, -Mainland.ALONG.y)
			sh.anchored = false
			sh.sail_level = 2
			sh.speed = sh.max_speed() * 0.8
			_snap_cam_heading()
			cam_yaw = atan2(-Mainland.SW.x, -Mainland.SW.y) - 0.5
			cam_pitch = 0.12
			await _wait(1.0)
			var coast_stats: String = await _frame_stats(12.0)
			# Đo theo giờ thật: chạy kèm --fixed-fps thì 12 giây thành vài phút trong game, tàu có thể đã đổi / mất.
			if not is_instance_valid(sh):
				sh = player_ship
			print("MAINLAND sail_coast ", coast_stats, " pos=", Vector2i(int(sh.global_position.x), int(sh.global_position.z)), " sdist=", int(mland.sdist(sh.global_position.x, sh.global_position.z)), " jobs=", mland.stats)
			cam_yaw = atan2(-Mainland.SW.x, -Mainland.SW.y) - 0.25
			cam_pitch = 0.1
			await _wait(0.4)
			await _shot("sea")
			# Hướng thẳng vào thủ phủ từ ngoài khơi ~700 m.
			var out3 := Vector3(cap.port_dir.x, 0.0, cap.port_dir.y)
			sh.global_position = cap.mooring.origin + out3 * 650.0
			sh.rotation.y = atan2(out3.x, out3.z)
			sh.speed = 0.0
			sh.sail_level = 0
			sh.anchored = true
			_snap_cam_heading()
			cam_yaw = atan2(out3.x, out3.z)
			cam_pitch = 0.14
			await _wait(2.5)
			await _shot("approach")
			# 2) Hải đồ.
			hud.toggle_map()
			await _wait(0.6)
			await _shot("map")
			hud.toggle_map()
			# Va chạm địa hình khớp công thức?
			var probe := cap.position + Vector3(Mainland.SW.x, 0.0, Mainland.SW.y) * 420.0
			await _wait(0.5)
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(probe + Vector3(0, 600, 0), probe - Vector3(0, 100, 0), 1))
			print("MAINLAND probe h=", snappedf(mland.height(probe.x, probe.z), 0.01), " surf=", snappedf(mland.surface_height(probe.x, probe.z), 0.01), " ray=", snappedf((hit["position"] as Vector3).y, 0.01) if not hit.is_empty() else "MISS")
			# 3) Thả neo ở bãi biển ngoài các làng, bơi / lội vào, đi bộ vào trong.
			var vb := 200.0
			var ub := mland.coast_u(vb) - 110.0
			var pb := Mainland.SW * ub + Mainland.ALONG * vb
			sh.global_position = Vector3(pb.x, 0.0, pb.y)
			sh.rotation.y = atan2(-Mainland.ALONG.x, -Mainland.ALONG.y)
			sh.anchored = true
			sh.speed = 0.0
			await _wait(1.0)
			var opt := _compute_land_option()
			print("MAINLAND land_opt ", opt.get("type", "none"), " ", str((opt["island"] as Island).def["name"]) if opt.has("island") else "")
			if opt.has("point"):
				_do_land(opt)
				await _wait(0.5)
				var bp: Vector3 = opt["point"]
				var ind: Vector3 = opt["dir"]
				mode = Mode.FOOT
				character.set_active(true)
				character.place(bp + ind * 4.0 + Vector3(0, 1.0, 0), atan2(-ind.x, -ind.z))
				await _wait(0.5)
				Input.action_press("move_fwd")
				await _wait(9.0)
				Input.action_release("move_fwd")
				var cpos := character.global_position
				print("MAINLAND walk from ", Vector2i(int(bp.x), int(bp.z)), " to ", Vector2i(int(cpos.x), int(cpos.z)), " moved=", int(Vector2(cpos.x - bp.x, cpos.z - bp.z).length()), " y=", snappedf(cpos.y, 0.1), " ground=", snappedf(mland.surface_height(cpos.x, cpos.z), 0.1), " level=", character.level)
				character.cam_yaw = atan2(-ind.x, -ind.z) + 0.4
				character.cam_pitch = -0.08
				await _wait(0.6)
				await _shot("inland")
				print("MAINLAND walk_stats ", await _frame_stats(3.0))
			# 4) Cập cảng thủ phủ, đi lên phố.
			_enter_sail()
			_do_land({"type": "port", "island": cap})
			await _wait(1.5)
			await _shot("pier")
			var gp := func(l2: Vector2) -> Vector3: return cap.surface_point(l2.x, l2.y)
			var inl := -cap.port_dir
			mode = Mode.FOOT
			character.set_active(true)
			character.place(gp.call(cap._cp(52.0, 0.0)) + Vector3(0, 0.5, 0), atan2(-inl.x, -inl.y))
			await _wait(2.0)
			character.cam_pitch = -0.05
			await _shot("avenue")
			Input.action_press("move_fwd")
			print("MAINLAND city_walk ", await _frame_stats(8.0))
			Input.action_release("move_fwd")
			var side3 := Vector2(-cap.port_dir.y, cap.port_dir.x)
			character.place(gp.call(cap._cp(161.0, -9.0)) + Vector3(0, 0.5, 0), atan2(-side3.x, -side3.y))
			await _wait(1.5)
			character.cam_pitch = -0.02
			await _shot("palace")
			print("MAINLAND city ", await _measure())
			if OS.get_environment("GM_PERF") != "":
				var city_mi := cap.get_node_or_null("City") as MeshInstance3D
				if city_mi != null:
					var tri := 0
					for si in city_mi.mesh.get_surface_count():
						tri += (city_mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
					print("PERF city_tris=", tri, " surfaces=", city_mi.mesh.get_surface_count())
					city_mi.visible = false
					print("PERF -city ", await _frame_stats(2.0))
					city_mi.visible = true
				var groups := {"tiles": [], "veg": [], "det": [], "supers": []}
				for t_v: Dictionary in mland._tiles.values():
					for kk: String in ["node", "veg", "det"]:
						if t_v[kk] != null:
							(groups["tiles" if kk == "node" else kk] as Array).append(t_v[kk])
				for s_v: Dictionary in mland._supers.values():
					if s_v["node"] != null:
						(groups["supers"] as Array).append(s_v["node"])
				groups["islands_other"] = islands.filter(func(i: Island) -> bool: return i != cap)
				groups["cap_island"] = [cap]
				groups["crowds"] = crowds
				for gk: String in groups:
					var was: Array = []
					for n_v: Node3D in groups[gk]:
						was.append(n_v.visible)
						n_v.visible = false
					print("PERF -", gk, " ", await _frame_stats(2.0))
					for i_v in (groups[gk] as Array).size():
						(groups[gk][i_v] as Node3D).visible = was[i_v]
				_sun.shadow_enabled = false
				print("PERF -shadow ", await _frame_stats(2.0))
				_sun.shadow_enabled = true
			print("MAINLAND crowd ", crowds.filter(func(c: Crowd) -> bool: return c.isl == cap).map(func(c: Crowd) -> String: return "nodes=%d people=%d" % [c.nodes.size(), c.people.size()]))
			# Nhìn toàn thành từ trên cao.
			_enter_sail()
			_cam_pin = Transform3D.IDENTITY.translated(gp.call(cap._cp(-150.0, 160.0)) + Vector3(0, 120, 0)).looking_at(gp.call(cap._cp(110.0, 0.0)), Vector3.UP)
			await _wait(1.5)
			await _shot("aerial")
			# Làng chài và đồn trên bờ, nhìn từ biển.
			for sid: String in ["bai_dai", "ghenh_da"]:
				for isl_v: Island in islands:
					if str(isl_v.def["id"]) != sid:
						continue
					var sdir := mland.inland_at(isl_v.position.x, isl_v.position.z)
					var eye := isl_v.position - Vector3(sdir.x, 0.0, sdir.y) * (isl_v.extent(-sdir) + 110.0) + Vector3(-sdir.y, 0.0, sdir.x) * 60.0 + Vector3(0, 45, 0)
					_cam_pin = Transform3D.IDENTITY.translated(eye).looking_at(isl_v.position + Vector3(0, 4, 0), Vector3.UP)
					sh.global_position = eye + Vector3(0, -45, 0) - Vector3(sdir.x, 0.0, sdir.y) * 40.0
					await _wait(2.5)
					await _shot(sid)
			_cam_pin = null
			print("MAINLAND jobs ", mland.stats)
			get_tree().quit()
		"deck":
			# Đi trên boong, leo cột buồm, xuống khoang.
			_test_ship()
			await _wait(0.5)
			var pr := player_ship.prof
			_enter_deck(ShipLayout.helm_pos(pr) + Vector3(0.9, 0, 0.3), 0.0)
			await _wait(1.0)
			await _shot("helm")
			character.enter_ship(player_ship, ShipLayout.gangway(pr, 1.0) - Vector3(1.0, 0, 0), "deck", 0.6)
			await _wait(0.8)
			await _shot("mid")
			var m: Dictionary = player_ship.mast_list[0]
			var path := ShipLayout.shroud_path(pr, m, 1.0)
			character.start_climb(path[0], path[1], "mast", false, m)
			character.climb["u"] = 0.5
			character.cam_yaw = -1.2
			await _wait(0.6)
			await _shot("climb")
			character.climb["u"] = 0.999
			Input.action_press("move_fwd")
			await _wait(0.4)
			Input.action_release("move_fwd")
			character.cam_pitch = -0.5
			await _wait(0.6)
			print("LEVEL ", character.level)
			await _shot("top")
			character.enter_ship(player_ship, ShipLayout.hold_entry(pr), "hold", PI)
			await _wait(0.8)
			await _shot("hold_aft")
			character.cam_yaw = 0.0
			await _wait(0.5)
			await _shot("hold_fwd")
		"charge":
			# L3: gài thuốc nổ lên tàu địch. Chụp: -w --resolution 1600x900 + GM_SHOT. Nên chạy GM_SHIP=manh_ho.
			# A) gài trên boong rồi đu dây về tàu mình; B) gài trong kho thuốc súng (tàu đầy máu vẫn chìm nhanh);
			# C) ở lại trên tàu khi nó chìm (phải rơi xuống nước, còn sống); D) chiếm tàu được thêm thùng; E) mua ở cảng.
			_test_ship()
			spawn_tier = Game.ship_index(Game.current)   # kịch bản này cần địch ngang cỡ tàu mình
			await _wait(0.5)
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			_general_t = 1e9
			_sea_t = 1e9
			weather.call("set_state", "clear", true)
			var cgood := true
			# --- A ---
			var ea := await _charge_stage(0.45, "")
			print("CHARGE A ship=", ea.spec["id"], " decks=", ea.prof.n, " on_enemy=", character.ship == ea, " level=", character.level, " charges=", Game.charges)
			var hp_a0 := ea.hp
			var sunk_a0 := Game.sunk_count
			var crew_a0 := _alive_crew(ea)
			character.cam_yaw = character.yaw + PI + 0.9
			character.cam_pitch = -0.35
			var ka := plant_keg()
			print("CHARGE A planted=", ka != null, " powder=", ka.powder if ka != null else false, " charges=", Game.charges, " fuse_hud=", hud.get("_fuse").text)
			await _wait(1.2)
			await _shot("ngoi")
			print("CHARGE A fuse_hud=", hud.get("_fuse").text, " sparks=", ka.get("_sparks") != null)
			# Chạy: đu dây về tàu mình, quay lại nhìn tàu địch (camera người chơi: thấy cả rung màn hình).
			var aside := float(_boarding["side"])
			await _test_vault(-aside)
			print("CHARGE A escaped on_own=", character.ship == player_ship, " level=", character.level)
			character.cam_yaw = -aside * PI * 0.5
			character.cam_pitch = -0.22
			var own_a0 := player_ship.hp
			var me_a0 := character.hp
			print("CHARGE A player_dist_to_keg=", snappedf(character.global_position.distance_to(ka.global_position), 0.1))
			FX.shake_peak = 0.0
			while is_instance_valid(ka) and not ka.exploded:
				await get_tree().process_frame
			var sum_a: Dictionary = ka.summary()
			await _wait(0.08)
			await _shot("no_dau")
			await _wait(0.3)
			print("CHARGE A shake_peak_player_cam=", snappedf(FX.shake_peak, 0.01))
			_charge_cam(ea, 1.0)
			await _wait(0.25)
			await _shot("day_chuyen")
			await _wait(1.0)
			print("CHARGE A blast_own_dmg=", snappedf(float(sum_a.get("own_dmg", 0.0)), 0.1), " blast_player_dmg=", snappedf(float(sum_a.get("player_dmg", 0.0)), 0.1))
			print("CHARGE A enemy_hp ", int(hp_a0), " -> ", int(ea.hp) if is_instance_valid(ea) else -1, "/", int(ea.max_hp) if is_instance_valid(ea) else -1,
				" sank=", is_instance_valid(ea) and ea.sinking, " crew_alive ", crew_a0, " -> ", _alive_crew(ea), " killed=", sum_a.get("killed", 0),
				" fires=", ea.hazards.size() if is_instance_valid(ea) else -1, " own_hp ", int(own_a0), " -> ", int(player_ship.hp),
				" player_hp ", int(me_a0), " -> ", int(character.hp), " player_dmg=", snappedf(float(sum_a.get("player_dmg", 0.0)), 0.1),
				" shake_peak=", snappedf(FX.shake_peak, 0.01), " sunk_count=", Game.sunk_count, " boarding_over=", _boarding.is_empty())
			# Kiểm NGAY: chờ 3,5 s rồi mới kiểm thì lúc máy bận tàu đã chìm hẳn, bị xoá -> báo sai FAIL.
			# Tính cho người chơi = sunk_count tăng (last_attacker có thể bị lửa cháy trên tàu ghi đè thành null).
			var a_ok := is_instance_valid(ea) and ea.sinking and Game.sunk_count > sunk_a0
			await _wait(3.5)
			await _shot("chim")
			if not a_ok:
				cgood = false
				print("CHARGE FAIL A: tàu không chìm / không tính cho người chơi")  # no-tr
			await _wait(3.0)
			# --- B: kho thuốc súng ---
			Game.charges = PowderKeg.MAX
			var keep_tier := spawn_tier
			spawn_tier = maxi(spawn_tier, Game.ship_index("manh_ho"))      # tàu địch cỡ có kho thuốc súng
			var eb := await _charge_stage(1.0, "")
			spawn_tier = keep_tier
			var room_b := {}
			for r: Dictionary in ShipLayout.rooms(eb.prof):
				if str(r.kind) == "thuoc_sung":
					room_b = r
			print("CHARGE B ship=", eb.spec["id"], " decks=", eb.prof.n, " powder_room=", not room_b.is_empty(), " on_enemy=", character.ship == eb)
			if room_b.is_empty():
				cgood = false
			else:
				var zb := (float(room_b.z0) + float(room_b.z1)) * 0.5
				var lvb := int(room_b.level)
				character.enter_ship(eb, Vector3(ShipLayout.hold_half_width(eb.prof, zb, lvb) * 0.35, ShipLayout.level_y(eb.prof, lvb), zb), "hold", 0.0)
				await _wait(0.5)
				_update_foot()
				print("CHARGE B level=", character.level, " prompt='", str(_foot_opt.get("text", "")), "'")
				await _shot("kho_thuoc")
				var hp_b0 := eb.hp
				print("CHARGE B stealth_target_near=", _stealth_target != null, " (F ưu tiên hạ gục lén)")  # no-tr
				_stealth_target = null
				_interact()
				var kb: PowderKeg = kegs.back() if not kegs.is_empty() else null
				print("CHARGE B planted=", kb != null and kb.ship == eb, " powder=", kb.powder if kb != null else false, " charges=", Game.charges)
				if kb == null or not kb.powder:
					cgood = false
					kb = plant_keg()
				await _wait(0.6)
				await _shot("ngoi_kho")
				# Chạy lên boong rồi đu dây về.
				var bside := float(_boarding["side"])
				var gz := ShipLayout.z_of(eb.prof, 0.45)
				character.enter_ship(eb, Vector3(-bside * ShipLayout.deck_half_width(eb.prof, gz) * 0.5, ShipLayout.floor_y(eb.prof, 0.0, gz), gz), "deck", 0.0)
				await _wait(0.3)
				await _test_vault(-bside)
				print("CHARGE B escaped on_own=", character.ship == player_ship)
				_charge_cam(eb, 1.6)
				# Thử: dẹp mấy tên địch đã nhảy sang tàu mình (người chơi không đánh trả trong kịch bản) để đo riêng sóng nổ.
				for c_v in combatants:
					if c_v is Fighter and (c_v as Fighter).alive and (c_v as Fighter).team == "enemy" and (c_v as Fighter).ship == player_ship:
						(c_v as Fighter).hurt(999.0, null, "sword")
				character.hp = 1000.0     # thử: lính bắn tỉa trên lan can địch vẫn bắn người chơi, đừng để chết trước lúc nổ
				var own_b0 := player_ship.hp
				var me_b0 := character.hp
				print("CHARGE B player_dist_to_keg=", snappedf(character.global_position.distance_to(kb.global_position), 0.1))
				while is_instance_valid(kb) and not kb.exploded:
					await get_tree().process_frame
				var tb := Time.get_ticks_msec()
				var sum_b: Dictionary = kb.summary()
				await _wait(0.1)
				await _shot("kho_no")
				await _wait(1.6)
				await _shot("kho_chim")
				print("CHARGE B enemy_hp ", int(hp_b0), " -> ", int(eb.hp) if is_instance_valid(eb) else -1, " sank=", is_instance_valid(eb) and eb.sinking,
					" sink_speed=", eb.sink_speed if is_instance_valid(eb) else -1.0, " killed=", sum_b.get("killed", 0), " own_hp ", int(own_b0), " -> ", int(player_ship.hp),
					" player_hp ", int(me_b0), " -> ", int(character.hp), " blast_player_dmg=", snappedf(float(sum_b.get("player_dmg", 0.0)), 0.1),
					" blast_own_dmg=", snappedf(float(sum_b.get("own_dmg", 0.0)), 0.1), " sunk_count=", Game.sunk_count)
				while is_instance_valid(eb):
					await get_tree().process_frame
				character.hp = minf(character.hp, character.max_hp)
				print("CHARGE B gone_after=", snappedf((Time.get_ticks_msec() - tb) / 1000.0, 0.1), "s (chìm thường 11 s)")  # no-tr
			await _wait(1.0)
			# --- C: ở lại trên tàu (bơi lên tàu địch không qua áp mạn, tàu không người) ---
			character.hp = character.max_hp
			Game.charges = PowderKeg.MAX
			if not _boarding.is_empty():
				_end_boarding(false)
			_enter_sail()
			player_ship.global_position = Vector3(600, 0, -300)
			player_ship.hp = player_ship.max_hp
			var ec := _spawn_enemy(true, "pirate")
			ec.global_position = player_ship.global_position + Vector3(60.0, 0, 0)
			ec.rotation.y = 0.0
			ec.anchored = true
			ec.speed = 0.0
			ec.sail_level = 0
			ec.hp = ec.max_hp * 0.35
			ec.crew_count = 0
			(ec.get_meta("ai") as Node).process_mode = Node.PROCESS_MODE_DISABLED
			await _wait(0.5)
			var cz0 := ShipLayout.z_of(ec.prof, 0.5)
			character.set_active(true)
			mode = Mode.FOOT
			character.enter_ship(ec, Vector3(1.0, ShipLayout.floor_y(ec.prof, 1.0, cz0), cz0), "deck", 0.0)
			await _wait(0.4)
			var kc := plant_keg()
			var cz := ShipLayout.z_of(ec.prof, 0.2 if kc.position.z > 0.0 else 0.8)
			var cx := ShipLayout.deck_half_width(ec.prof, cz) * 0.3
			character.enter_ship(ec, Vector3(cx, ShipLayout.floor_y(ec.prof, cx, cz), cz), "deck", 0.0)
			print("CHARGE C stay dist_to_keg=", snappedf(character.global_position.distance_to(kc.global_position), 0.1))
			var me_c0 := character.hp
			while is_instance_valid(kc) and not kc.exploded:
				await get_tree().process_frame
			await _wait(0.2)
			print("CHARGE C blast player_hp ", int(me_c0), " -> ", int(character.hp), " sank=", is_instance_valid(ec) and ec.sinking, " level=", character.level)
			var sum_c: Dictionary = kc.summary() if is_instance_valid(kc) else {}
			var tc := 0.0
			while is_instance_valid(ec) and character.ship == ec and tc < 15.0:
				await _wait(0.1)
				tc += 0.1
			await _wait(0.5)
			print("CHARGE C blast_player_dmg_total=", snappedf(float(sum_c.get("player_dmg", 0.0)), 0.1))
			print("CHARGE C in_water=", character.level == "swim", " ship_null=", character.ship == null, " alive=", character.alive, " hp=", int(character.hp), " after=", snappedf(tc, 0.1), "s")
			if character.level != "swim" or not character.alive:
				cgood = false
				print("CHARGE FAIL C")
			while is_instance_valid(ec):
				await _wait(0.2)
			print("CHARGE C ship_gone char_valid=", is_instance_valid(character), " level=", character.level)
			# --- D: chiếm tàu thì được thêm một thùng ---
			Game.charges = 1
			var ed := await _charge_stage(0.3, "", true)
			(_boarding["battle"] as BoardBattle).release_all()
			# Thử: người chơi đứng yên giữa boong địch, không đánh trả. Tàu địch cỡ lớn (GM_SHIP=manh_ho: gần 30 người)
			# thì chém chết người chơi trước khi hạ xong cả tàu -> trận áp mạn bị huỷ, không ai chiếm tàu, không được
			# cấp thùng (bước D hỏng giả). Giữ máu như bước B để đo đúng việc cấp thùng khi chiếm tàu.
			var won_d := false
			for i in 60:
				character.hp = 1000.0
				won_d = won_d or bool(_boarding.get("done", false))
				if _boarding.is_empty() or bool(_boarding.get("done", false)):
					break
				for c_v in ed.crew:
					if is_instance_valid(c_v) and (c_v as Fighter).alive:
						(c_v as Fighter).hurt(999.0, character, "sword")
						break
				await _wait(0.2)
			character.hp = minf(character.hp, character.max_hp)
			print("CHARGE D boarding_won=", won_d, " alive=", character.alive, " charges=", Game.charges, " (trước 1)")  # no-tr
			if Game.charges != 2 or not won_d:
				cgood = false
			await _wait(4.0)
			hud.close_modal()
			# --- E: mua ở cảng ---
			Game.charges = 0
			Game.add_gold(1000 - Game.gold)
			_do_land({"type": "port", "island": islands[0]})
			await _wait(0.5)
			var pp: PortPanel = hud.get("_port")
			pp.open(0, "Cảng Bình Minh", "arms")  # no-tr
			hud.modal = "port"
			await _wait(0.4)
			await _shot("cang")
			pp.call("_buy_charges", 1)
			var after1 := Game.charges
			pp.call("_buy_charges", 9)
			print("CHARGE E buy1=", after1, " buy_all=", Game.charges, " gold=", Game.gold, " price=", PowderKeg.PRICE)
			if after1 != 1 or Game.charges != PowderKeg.MAX or Game.gold != 1000 - PowderKeg.MAX * PowderKeg.PRICE:
				cgood = false
			pp.call("_buy_charges", 1)
			print("CHARGE E over_max charges=", Game.charges, " gold=", Game.gold)
			hud.close_modal()
			print("CHARGE ", "OK" if cgood else "FAIL")
		"camp":
			var isl2: Island = await _test_land_wild()
			print("CAMPS ", island_list(isl2, "camps").size(), " TOWERS ", island_list(isl2, "towers").size(), " BUSHES ", island_list(isl2, "bushes").size(), " FIGHTERS ", _island_fighters.size())
			await _shot("beach")
			if not _island_fighters.is_empty():
				var f: Fighter = _island_fighters[0]
				var fd := f.facing_dir()
				var q := f.position - fd * 6.0
				character.place(Vector3(q.x, terrain_height(q) + 0.3, q.z), atan2(-fd.x, -fd.z))
				character.crouching = true
				await _wait(1.0)
				await _shot("sneak")
				q = f.position - f.facing_dir() * 1.4
				character.place(Vector3(q.x, terrain_height(q) + 0.3, q.z), atan2(-fd.x, -fd.z))
				await _wait(0.3)
				_update_foot()
				print("STEALTH TARGET ", _stealth_target != null)
				_interact()
				await _wait(0.5)
				await _shot("kill")
				await _wait(1.5)
				print("F0 ALIVE ", f.alive, " GOLD ", Game.gold)
				character.crouching = false
				for g_v in _island_fighters:
					if not is_instance_valid(g_v):
						continue
					var g: Fighter = g_v
					if g.alive:
						g.alert(character)
				await _wait(2.5)
				character.attack()
				await _wait(0.25)
				await _shot("fight")
				await _wait(4.0)
				print("PLAYER HP ", character.hp)
			var tws := island_list(isl2, "towers")
			if not tws.is_empty():
				var tw: Dictionary = tws[0]
				_dead = false
				hud.fade(0.0, 0.0)
				character.revive()
				_clear_island_fighters()
				character.place((tw["base"] as Vector3) + Vector3(0, 0.3, 0), 0.0)
				await _wait(0.5)
				await _shot("tower")
				character.start_climb(tw["base"], tw["top"], "tower", false, tw)
				character.climb["u"] = 0.999
				Input.action_press("move_fwd")
				await _wait(0.4)
				Input.action_release("move_fwd")
				await _wait(1.0)
				print("TOWER LEVEL ", character.level, " Y ", character.global_position.y, " VIEW ", Game.viewpoints)
				await _shot("tower_top")
		"noclip":
			# 23/12: người, vật, xác chết không xuyên qua nhau (scripts/noclip_test.gd). In "NOCLIP OK".
			await (load("res://scripts/noclip_test.gd") as Script).call("run", self)
			get_tree().quit()
		"ae46":
			# AE4-AE6: bơi không chém; tàu đã chiếm / đang áp mạn không tự nổ (tools/ae46_test.gd). In "AE46 OK".
			await (load("res://tools/ae46_test.gd") as Script).call("run", self)
			get_tree().quit()
		"alshot":
			# AL1/AL2/AJ4: ảnh tàu trong cảnh chơi thật kèm số lượt vẽ, tam giác (tools/alshot_test.gd, -w, GM_SHOT). In "ALSHOT OK".
			await (load("res://tools/alshot_test.gd") as Script).call("run", self)
			get_tree().quit()
		"tautour":
			# AL1: crew + decks cho mọi loại tàu trong một lượt (tools/tautour_test.gd, GM_SHIPS=id,...). In "TAUTOUR OK".
			await (load("res://tools/tautour_test.gd") as Script).call("run", self)
			get_tree().quit()
		"bao":
			# Khung hình dài trong bão (tools/bao_test.gd), có cửa sổ. In "BAO OK".
			await (load("res://tools/bao_test.gd") as Script).call("run", self)
			get_tree().quit()
		"apman":
			# AR1: xà ngang hai tàu cập sát mạn có cắt nhau không, mọi cặp cỡ tàu (tools/apman_test.gd; GM_SHOT chụp ảnh, cần -w). In "APMAN OK".
			await (load("res://tools/apman_test.gd") as Script).call("run", self)
			get_tree().quit()
		"boong":
			# Giới hạn người trên boong lúc áp mạn tàu lớn (tools/boong_test.gd). In "BOONG OK".
			await (load("res://tools/boong_test.gd") as Script).call("run", self)
			get_tree().quit()
		"tauhoa":
			# AL1: tàu hoả công lao vào nổ, mái chèo xebec (tools/tauhoa_test.gd). In "TAUHOA OK".
			await (load("res://tools/tauhoa_test.gd") as Script).call("run", self)
			get_tree().quit()
		"ahtau":
			# AH1-AH6: tầm bắn gần, đâm nhau, mảnh nổ, đạn lạc vào tàu đã chiếm, tự chọn mục tiêu, F trên boong (tools/ahtau_test.gd). In "AHTAU OK".
			await (load("res://tools/ahtau_test.gd") as Script).call("run", self)
			get_tree().quit()
		"ammo":
			# AB1: kho đạn của tàu mình, mua ở cảng, bắn trừ đạn, hết loại nào không bắn được loại đó (tools/ammo_test.gd). In "AMMO OK".
			await (load("res://tools/ammo_test.gd") as Script).call("run", self)
		"ab4":
			# AB4: đánh / bắn dân thường, truy nã chỉ khi trúng người, nổ súng thì dân hoảng loạn (tools/ab4_test.gd). In "AB4 OK".
			await (load("res://tools/ab4_test.gd") as Script).call("run", self)
			get_tree().quit()
		"daybien":
			# AH12–AH14: đáy biển kín hải đồ, sinh vật, chỗ lặn nhiều kiểu, hàng trôi (tools/daybien_test.gd, GM_PART=1..4). In "DAYBIEN OK".
			await (load("res://tools/daybien_test.gd") as Script).call("run", self)
			get_tree().quit()
		"bienanh":
			# AM3: ảnh đáy biển ở góc cố định để so trước / sau (tools/bienanh_test.gd; cần -w, GM_SHOT, GM_CAMS).
			await (load("res://tools/bienanh_test.gd") as Script).call("run", self)
		"hangbien":
			# AM3: hang buôn lậu dưới nước, bơi thật vào ra (tools/hangbien_test.gd). In "HANGBIEN OK".
			await (load("res://tools/hangbien_test.gd") as Script).call("run", self)
		"phatau":
			# AF2: nhiệm vụ lén phá ba tàu neo (tools/sabotage_test.gd, chia phần bằng GM_PART=a|b|c). In "PHATAU OK".
			await (load("res://tools/sabotage_test.gd") as Script).call("run", self)
			get_tree().quit()
		"halls":
			# AF3: vào nhà lớn, việc làm trong nhà, vật ngoài phố (tools/hall_test.gd, chia phần bằng GM_PART). In "HALLS OK".
			await (load("res://tools/hall_test.gd") as Script).call("run", self)
			get_tree().quit()
		"dinhthu":
			# AQ1: nhà dân, dinh thự không đè nhau, lính, phòng, đồ (tools/dinhthu_test.gd). In "DINHTHU OK".
			var dt: RefCounted = (load("res://tools/dinhthu_test.gd") as GDScript).new()
			await dt.call("run", self)
			get_tree().quit()
		"nhacam":
			# AQ1: máy quay trong nhà có giật, có lọt ra ngoài không (tools/nhacam_test.gd). In "NHACAM OK".
			await (load("res://tools/nhacam_test.gd") as Script).call("run", self)
			get_tree().quit()
		"trom":
			# AM2: vào trộm nhà dân (tools/trom_test.gd, chia phần bằng GM_PART). In "TROM OK".
			await (load("res://tools/trom_test.gd") as Script).call("run", self)
			get_tree().quit()
		"quan":
			# AN4: vào quán rượu: khách, xúc xắc, uống, ẩu đả, tin đồn (tools/quan_test.gd, chia phần bằng GM_PART). In "QUAN OK".
			await (load("res://tools/quan_test.gd") as Script).call("run", self)
			get_tree().quit()
		"hoply":
			# AF6: các chỗ chưa hợp lý đã sửa (tools/hoply_test.gd, chia phần bằng GM_PART). In "HOPLY OK".
			await (load("res://tools/hoply_test.gd") as Script).call("run", self)
			get_tree().quit()
		"grapple":
			await _test_grapple()
			get_tree().quit()
		"boarding2":
			await _test_boarding2()
			get_tree().quit()
		"board":
			_test_ship()
			player_ship.global_position = Vector3(600, 0, -300)
			player_ship.rotation.y = 0.0
			player_ship.anchored = false
			_spawn_enemy(true)
			var e2: Ship = enemies[enemies.size() - 1]
			e2.global_position = player_ship.global_position + Vector3(28, 0, 0)   # tàu nhỏ: tầm áp mạn chỉ ~36 m
			e2.hp = e2.max_hp * 0.3
			await _wait(0.5)
			_board_opt = _find_board_target()
			print("BOARD TARGET ", _board_opt != null)
			if _board_opt != null:
				_start_boarding(_board_opt)
				await _wait(1.0)
				await _shot("start")
				await _wait(2.5)
				await _test_vault(float(_boarding["side"]))
				print("ON ENEMY SHIP ", character.ship == e2, " level=", character.level)
				await _shot("fight")
				if not _boarding.is_empty():
					(_boarding["battle"] as BoardBattle).release_all()   # kiểm thử dọn trận nhanh
				for i in 40:
					if _boarding.is_empty():
						break
					for c_v in e2.crew:
						if not is_instance_valid(c_v):
							continue
						var c: Fighter = c_v
						if is_instance_valid(c) and c.alive and i > 6:
							c.hurt(60.0, character, "sword")
							break
					await _wait(0.4)
				print("BOARDING DONE ", _boarding.is_empty(), " GOLD ", Game.gold, " SAIL ", mode == Mode.SAIL, " HP ", character.hp)
				await _wait(1.0)
				await _shot("end")
		"paint":
			# I3: trang trí tàu (sơn thân, viền, buồm, cờ riêng) mua ở cảng. Chụp: -w --resolution 1600x900 + GM_SHOT.
			# Thử lưu / nạp lại chỉ chạy khi GM_NOSAVE rỗng và HOME là thư mục tạm (không đụng save thật).
			var pok := true
			var sea_xf := player_ship.global_transform
			var away := Vector3(sea_xf.origin.x - islands[0].position.x, 0, sea_xf.origin.z - islands[0].position.z).normalized()
			sea_xf.origin += away * 260.0
			# Tàu máy cùng loại để kiểm tra không bị nhuộm theo.
			var foe := Ship.new()
			add_child(foe)
			foe.setup(Game.current_spec(), "pirate", "dau_lau")
			foe.global_position = sea_xf.origin + sea_xf.basis.x * 70.0
			foe.anchored = true
			var foe_cols := ShipBuilder.colors(foe.spec, "pirate@dau_lau")
			var tint_of := func(sh: Ship) -> Color:
				var sn: MeshInstance3D = (sh.built["sails"] as Array)[0]["node"]
				return (sn.material_override as ShaderMaterial).get_shader_parameter("tint")
			var foe_tint: Color = tint_of.call(foe)
			# 1) Cảng: đứng trên cầu tàu, mở tab Trang trí.
			_do_land({"type": "port", "island": islands[0]})
			await _wait(0.5)
			var pisl: Island = islands[0]
			character.place((pisl.npcs[0] as Node3D).global_position + Vector3(2.2, 0.3, 1.2), 0.9)
			await _wait(0.6)
			Game.add_gold(60000)
			hud.open_paint(0, "Cảng Bình Minh")  # no-tr
			await _wait(1.2)
			await _shot("tab")
			var pp: PortPanel = hud.get("_port")
			var look1 := {"hull": "do_tham", "stripe": "vang_kim", "sail": "soc_do", "flag": "song_kiem"}
			for k: String in look1:
				pp.paint_pick(k, str(look1[k]))
			await _wait(1.2)
			await _shot("pick")
			var g_before := Game.gold
			var want_cost := Paint.cost(look1)
			pp.paint_buy()
			await _wait(1.0)
			await _shot("bought")
			print("PAINT buy cost=", want_cost, " paid=", g_before - Game.gold, " paint=", Game.paint, " owned=", Game.paint_owned)
			if g_before - Game.gold != want_cost or Game.paint != Paint.clean(look1) or Game.paint_owned.size() != 4:
				pok = false
				print("PAINT FAIL mua")
			# Dùng lại món đã có: không tốn tiền.
			pp.paint_pick("hull", "goc")
			var g2 := Game.gold
			pp.paint_buy()
			pp.paint_pick("hull", "do_tham")
			pp.paint_buy()
			if Game.gold != g2 or str(Game.paint["hull"]) != "do_tham":
				pok = false
				print("PAINT FAIL dùng lại món đã có tốn tiền: ", g2 - Game.gold)  # no-tr
			var ptint: Color = tint_of.call(player_ship)
			print("PAINT player sail tint=", ptint, " want=", Paint.SAILS["soc_do"]["c"])
			if not ptint.is_equal_approx(Paint.SAILS["soc_do"]["c"]):
				pok = false
				print("PAINT FAIL buồm tàu mình chưa đổi màu")  # no-tr
			hud.close_modal()
			_do_board()
			player_ship.global_transform = sea_xf
			player_ship.anchored = true
			await _wait(0.5)
			# 2) Ba bộ trang trí trên hai cỡ tàu, chụp từ biển.
			var combos: Array = [
				{"hull": "do_tham", "stripe": "vang_kim", "sail": "soc_do", "flag": "song_kiem"},
				{"hull": "trang_nga", "stripe": "lam", "sail": "kem", "flag": "mo_neo"},
				{"hull": "den", "stripe": "do", "sail": "den", "flag": "qua_den"},
			]
			for sid: String in ["thuyen_chai", "than_phong"]:
				if sid != str(Game.current):
					Game.add_gold(99999)
					shop_buy(sid)
					player_ship.global_transform = sea_xf
					player_ship.anchored = true
				if not is_instance_valid(foe) or str(foe.spec["id"]) != sid:
					if is_instance_valid(foe):
						foe.queue_free()
					foe = Ship.new()
					add_child(foe)
					foe.setup(Game.current_spec(), "pirate", "dau_lau")
					foe.global_position = sea_xf.origin + sea_xf.basis.x * 90.0
					foe.anchored = true
					foe_tint = tint_of.call(foe)
					foe_cols = ShipBuilder.colors(foe.spec, "pirate@dau_lau")
				for ci in combos.size():
					var lk: Dictionary = combos[ci]
					for k2: String in lk:
						var ok2 := "%s:%s" % [k2, lk[k2]]
						if not Game.paint_owned.has(ok2):
							Game.paint_owned.append(ok2)
					Game.paint = lk.duplicate()
					refresh_player_ship()
					player_ship.anchored = true
					player_ship.sail_level = 2
					var L := float(player_ship.spec["length"])
					cam_dist = clampf(L * 2.3, 40.0, 130.0)
					cam_pitch = 0.10
					cam_yaw = player_ship.rotation.y + PI * 0.5 + 0.55
					await _wait(1.5)
					await _shot("%s_%d" % [sid, ci + 1])
					var pt: Color = tint_of.call(player_ship)
					var want: Color = Paint.SAILS[str(lk["sail"])]["c"]
					if not pt.is_equal_approx(want):
						pok = false
						print("PAINT FAIL ", sid, " combo ", ci + 1, " buồm ", pt, " != ", want)  # no-tr
					# Tàu máy cùng loại: màu giữ nguyên, kể cả tàu mới sinh ra sau khi mình sơn.
					var foe2 := Ship.new()
					add_child(foe2)
					foe2.setup(Game.current_spec(), "pirate", "dau_lau")
					foe2.global_position = sea_xf.origin + sea_xf.basis.x * 400.0
					var same_cols := ShipBuilder.colors(foe2.spec, "pirate@dau_lau") == foe_cols
					var same_tint: bool = (tint_of.call(foe2) as Color).is_equal_approx(foe_tint) and (tint_of.call(foe) as Color).is_equal_approx(foe_tint)
					var foe_flag: Variant = (foe2.built["flag"] as MeshInstance3D).material_override
					var my_flag: Variant = (player_ship.built["flag"] as MeshInstance3D).material_override
					print("PAINT ", sid, " combo ", ci + 1, " ", lk, " foe_same_cols=", same_cols, " foe_same_tint=", same_tint, " flag_differs=", foe_flag != my_flag)
					if not same_cols or not same_tint or foe_flag == my_flag:
						pok = false
						print("PAINT FAIL tàu máy bị nhuộm theo")  # no-tr
					foe2.queue_free()
			# Màn hình chính vẫn dựng được tàu "player".
			var mb := ShipBuilder.build(Game.spec("than_phong"), "player")
			print("PAINT menu build ok=", is_instance_valid(mb["root"]))
			(mb["root"] as Node).free()
			# 3) Lưu rồi nạp lại (HOME tạm), và save cũ không có trường trang trí vẫn nạp được.
			var home_env := OS.get_environment("HOME")
			var udir := OS.get_user_data_dir()
			if OS.get_environment("GM_NOSAVE") == "" and home_env != "" and not home_env.begins_with("/Users/") and udir.begins_with(home_env):
				var keep := Game.paint.duplicate()
				var keep_owned := Game.paint_owned.duplicate()
				Game.save_game()
				Game.paint = Paint.default_look()
				Game.paint_owned = []
				Game.load_game()
				var rt_ok := Game.paint == keep and Game.paint_owned == keep_owned
				print("PAINT roundtrip ok=", rt_ok, " dir=", udir, " paint=", Game.paint, " owned=", Game.paint_owned.size(), "/", keep_owned.size())
				var fr := FileAccess.open(Game.save_path(), FileAccess.READ)
				var dd: Dictionary = JSON.parse_string(fr.get_as_text())
				fr.close()
				dd.erase("paint")
				dd.erase("paint_owned")
				var fw := FileAccess.open(Game.save_path(), FileAccess.WRITE)
				fw.store_string(JSON.stringify(dd))
				fw.close()
				Game.load_game()
				var old_ok := Game.paint == Paint.default_look() and Game.paint_owned.is_empty() and str(Game.current) == "than_phong"
				print("PAINT old save ok=", old_ok, " paint=", Game.paint)
				if not rt_ok or not old_ok:
					pok = false
				refresh_player_ship()
				await _wait(0.5)
			else:
				print("PAINT roundtrip bỏ qua (cần GM_NOSAVE rỗng và HOME tạm)")  # no-tr
			print("PAINT OK" if pok else "PAINT FAIL")
		"dive":
			_test_ship()
			var sd: Dictionary = DIVE_SITES[int(OS.get_environment("GM_SITE")) if OS.get_environment("GM_SITE") != "" else 1]
			player_ship.global_position = Vector3(float(sd["x"]) + 12.0, 0, float(sd["z"]))
			player_ship.rotation.y = 0.0
			await _wait(0.6)
			_enter_deck(ShipLayout.gangway(player_ship.prof, 1.0), -PI * 0.5)
			await _wait(0.5)
			print("SITES ", dive_sites.size())
			player_ship.speed = 0.0
			_test_vault(1.0)
			await _wait(0.35)
			await _shot("jump")
			await _wait(2.4)
			print("LEVEL ", character.level, " Y ", snappedf(character.global_position.y, 0.1))
			await _shot("surface")
			Input.action_press("crouch")
			await _wait(3.5)
			Input.action_release("crouch")
			print("UNDERWATER ", character.underwater, " Y ", snappedf(character.global_position.y, 0.1), " BREATH ", snappedf(character.breath, 0.01))
			character.cam_pitch = -0.1
			await _wait(0.5)
			await _shot("under")
			var site4 := _nearest_site(character.global_position, 40.0)
			if site4 != null:
				var chs: Array = site4.get("chests")
				print("SITE chests=", chs.size(), " pearls=", (site4.get("pearls") as Array).size(), " sharks=", (site4.get("sharks") as Array).size(), " floor=", site4.call("floor_y", float(sd["x"]), float(sd["z"])))
				if not chs.is_empty():
					var cn4: Node3D = chs[0]["node"]
					character.global_position = cn4.global_position + Vector3(1.6, 0.4, 1.3)
					character.cam_yaw = atan2(2.5, 2.0)
					await _wait(1.0)
					await _shot("wreck")
					_update_foot()
					print("SWIM OPT ", _foot_opt.get("type", "none"))
					_interact()
					print("GOLD ", Game.gold)
			Input.action_press("jump")
			await _wait(9.0)
			Input.action_release("jump")
			print("SURFACED ", not character.underwater, " BREATH ", snappedf(character.breath, 0.01))
			await _test_climb_aboard()
		"aim":
			player_ship.global_position = Vector3(600, 0, -300)
			player_ship.rotation.y = 0.0
			player_ship.anchored = true
			_spawn_enemy(true)
			var ea: Ship = enemies[enemies.size() - 1]
			ea.global_position = player_ship.global_position + Vector3(150, 0, 0)
			ea.anchored = true
			ea.sail_level = 0
			_prev_heading = 0.0
			cam_yaw = -PI * 0.5 + 0.02
			cam_pitch = 0.30
			cam_dist = 70.0
			Input.action_press("aim")
			await _wait(0.6)
			await _shot("arc")
			var hp0 := ea.hp
			# Chỉnh độ cao camera như người chơi: tới khi điểm rơi nằm ngay sau mạn gần của tàu địch.
			var want := player_ship.global_position.distance_to(ea.global_position) + 1.0
			for k in 40:
				var dcur := (_aim_point as Vector3).distance_to(player_ship.global_position * Vector3(1, 0, 1))
				if absf(dcur - want) < 1.5:
					break
				cam_pitch = clampf(cam_pitch + clampf((dcur - want) * 0.002, -0.03, 0.03), 0.02, 1.25)
				await get_tree().process_frame
				await get_tree().process_frame
			print("AIM dbg ship_rot=", snappedf(player_ship.rotation.y, 0.01), " cam_yaw=", snappedf(cam_yaw, 0.01), " enemy=", ea.global_position.snapped(Vector3.ONE), " ship=", player_ship.global_position.snapped(Vector3.ONE), " pitch=", snappedf(cam_pitch, 0.01))
			print("AIM point=", _aim_point, " dist_to_enemy=", (_aim_point as Vector3).distance_to(ea.global_position) if _aim_point != null else -1.0)
			_player_fire(_aim_side)
			Input.action_release("aim")
			await _wait(3.0)
			print("AIM HIT enemy hp ", hp0, " -> ", ea.hp)
		"bow":
			# Bơi tới mũi tàu, bám mũi tàu trèo lên.
			player_ship.speed = 0.0
			var shb := player_ship
			var pb := shb.prof
			var bt := 0.06
			var by := 0.6
			var bp := _bow_point(shb, bt, by)
			character.set_active(true)
			mode = Mode.FOOT
			character.enter_water(Vector3(bp.x, Waves.height(bp.x, bp.z) - 1.0, bp.z), 0.0)
			var tos := shb.visual.to_global(Vector3(0, 0, ShipLayout.z_of(pb, bt))) - character.global_position
			tos.y = 0.0
			tos = tos.normalized()
			character.cam_yaw = atan2(-tos.x, -tos.z)
			Input.action_press("move_fwd")
			var seen := false
			for i in 80:
				await _wait(0.1)
				seen = seen or character.level == "hull"
				if i == 15:
					await _shot("bow")
				if character.level == "deck":
					break
			Input.action_release("move_fwd")
			print("BOW climb hull=", seen, " level=", character.level, " t=", snappedf(character._hull_tt, 0.01))
		"wanted":
			player_ship.global_position = Vector3(600, 0, -300)
			player_ship.anchored = false
			var m3 := _spawn_enemy(true, "merchant")
			m3.global_position = player_ship.global_position + Vector3(60, 0, 0)
			await _wait(0.3)
			m3.last_attacker = player_ship
			m3.take_damage(99999.0, m3.global_position, player_ship)
			await _wait(0.5)
			print("WANTED after merchant sunk ", snappedf(Game.notoriety, 0.01))
			bounty.set("_navy_t", 0.0)
			await _wait(1.0)
			var nv := 0
			for e_v in enemies:
				if is_instance_valid(e_v) and (e_v as Ship).faction == "navy":
					nv += 1
					var hs := e_v as Ship
					hs.global_position = player_ship.global_position + Vector3(70, 0, 40)
			print("NAVY hunters ", nv)
			cam_yaw = -0.8
			cam_dist = 80.0
			await _wait(1.5)
			await _shot("navy")
			# Hối lộ lính gác ở cảng.
			Game.add_gold(5000)
			_do_land({"type": "port", "island": islands[0]})
			await _wait(0.3)
			var guard: Node = null
			for n7: Node in islands[0].npcs:
				if str(n7.get("role")) == "guard":
					guard = n7
			if guard != null:
				_guard_talk(guard)
				hud.advance_dialogue()
				hud.advance_dialogue()
			print("WANTED after bribe ", Game.notoriety)
			# Đi nhanh.
			_do_board()
			Game.discovered.append("ca_voi")
			await fast_travel_to(islands[2])
			await _wait(1.5)
			print("FAST TRAVEL dist_to_port ", snappedf(player_ship.global_position.distance_to(islands[2].mooring.origin), 0.1))
			await _shot("arrived")
		"economy":
			Game.add_gold(20000)
			var c0 := Economy.loot_cargo("merchant", 3, 1.0)
			print("LOOT ", c0, " cargo ", Economy.cargo(), "/", Economy.capacity())
			_do_land({"type": "port", "island": islands[0]})
			await _wait(0.3)
			hud.open_shop("Cảng Bình Minh")  # no-tr
			await _wait(0.3)
			hud._port.open(0, "Cảng Bình Minh", "market")  # no-tr
			hud.modal = "port"
			await _wait(0.4)
			await _shot("market")
			Game.res["go"] = 60
			Game.res["sat"] = 60
			Game.res["vai"] = 60
			var hp_before := player_ship.max_hp
			print("UPG giap ", Economy.buy_upgrade("ship", "giap"), " buom ", Economy.buy_upgrade("ship", "buom"), " kho ", Economy.buy_upgrade("ship", "kho"))
			refresh_player_ship()
			print("SHIP max_hp ", hp_before, " -> ", player_ship.max_hp, " speed ", player_ship.max_speed(), " cap ", Economy.capacity())
			print("GEAR mau ", Economy.buy_upgrade("gear", "mau"), " sung ", Economy.buy_upgrade("gear", "sung"))
			apply_gear()
			print("CHAR max_hp ", character.max_hp)
			hud._port.open(0, "Cảng Bình Minh", "ship")  # no-tr
			await _wait(0.4)
			await _shot("upgrades")
			var sell := Economy.price("rum", 0, true)
			var sell2 := Economy.price("rum", 1, true)
			print("PRICE rum port0 ", sell, " port1 ", sell2)
			hud.close_modal()
		"weapons":
			player_ship.global_position = Vector3(600, 0, -300)
			player_ship.rotation.y = 0.0
			player_ship.anchored = true
			_prev_heading = 0.0
			var tgt := _spawn_enemy(true, "pirate")
			tgt.global_position = player_ship.global_position + Vector3(4, 0, -140)
			tgt.anchored = true
			cam_yaw = 0.0
			cam_pitch = 0.25
			await _wait(0.5)
			var h0 := tgt.hp
			print("LOOK FWD ", _camera_looks_forward())
			_fire_chase()
			await _wait(2.5)
			print("CHASE hp ", h0, " -> ", tgt.hp)
			Game.upgrades["coi"] = 2
			var h1 := tgt.hp
			_fire_mortar()
			await _wait(0.8)
			await _shot("mortar")
			await _wait(5.0)
			print("MORTAR hp ", h1, " -> ", tgt.hp)
			# Húc
			var tgt2 := _spawn_enemy(true, "merchant")
			tgt2.global_position = player_ship.global_position + Vector3(0, 0, -45)
			tgt2.rotation.y = PI * 0.5
			tgt2.anchored = true
			tgt.global_position = Vector3(2000, 0, 2000)
			player_ship.anchored = false
			player_ship.sail_level = 2
			player_ship.speed = player_ship.max_speed()
			var h2 := tgt2.hp
			var me := player_ship.hp
			await _wait(4.5)
			print("RAM enemy ", h2, " -> ", tgt2.hp, " self ", me, " -> ", player_ship.hp)
		"ambience":
			# Kiểm âm nền / nhạc bằng số ở nhiều vùng.
			var amb := ambience
			var probe := func(tag: String) -> void:
				await _wait(2.6)
				var tg: Dictionary = amb.call("targets")
				var vols := []
				for k9: String in ["town", "forest", "night", "hold", "underwater"]:
					var pl: AudioStreamPlayer = (amb.get("_players") as Dictionary).get(k9)
					vols.append("%s %.0f" % [k9, pl.volume_db if pl != null else -99.0])
				print("AMB %-10s zone=%-10s music=%-13s ocean=%.0f dB  %s" % [tag, str(tg["zone"]), Sfx.current_music(), float(Sfx.get("_ambience").volume_db), "  ".join(vols)])
			daynight.call("set_hour", 11.0)
			weather.call("set_state", "clear", true)
			player_ship.global_position = Vector3(600, 0, -300)
			await probe.call("sea")
			_enter_deck(ShipLayout.gangway(player_ship.prof, 1.0), 0.0)
			await probe.call("deck")
			character.enter_ship(player_ship, ShipLayout.hold_entry(player_ship.prof), "hold", 0.0)
			await probe.call("hold")
			character.enter_water(player_ship.global_position + Vector3(20, -6, 0), 0.0)
			character.underwater = true
			Input.action_press("crouch")
			await probe.call("underwater")
			Input.action_release("crouch")
			_do_board()
			_do_land({"type": "port", "island": islands[0]})
			await probe.call("harbor")
			var tcp: Vector3 = islands[0].surface_point(islands[0].town_center.x, islands[0].town_center.y)
			character.place(tcp + Vector3(0, 0.4, 0), 0.0)
			await probe.call("town")
			var wild: Island = islands[5]
			var best := wild.position
			var bh := -99.0
			for k8 in 40:
				var a8 := TAU * k8 / 40.0
				var q8 := wild.position + Vector3(cos(a8), 0, sin(a8)) * wild.rim(a8) * 0.35
				var h8 := terrain_height(q8)
				if h8 > bh:
					bh = h8
					best = q8
			character.place(Vector3(best.x, bh + 0.4, best.z), 0.0)
			await probe.call("forest")
			daynight.call("set_hour", 22.5)
			await probe.call("night")
			daynight.call("set_hour", 11.0)
			weather.call("set_state", "storm", true)
			await probe.call("storm")
			weather.call("set_state", "clear", true)
			_do_board()
			player_ship.global_position = Vector3(600, 0, -300)
			var pe := _spawn_enemy(true, "pirate")
			pe.global_position = player_ship.global_position + Vector3(150, 0, 0)
			await probe.call("combat")
			pe.queue_free()
			enemies.erase(pe)
			await _wait(9.0)
			await probe.call("after")
		"wildlife":
			# I5: săn thú trên đảo hoang — sinh đàn, chém lợn rừng, bắn nai, bị rắn cắn, lột da, may đồ ở cảng, nấu thịt.
			_test_ship()
			await _wait(0.5)
			daynight.call("set_hour", 10.5)
			weather.call("set_state", "clear", true)
			var wi: Island = islands[10]          # Đảo Rừng Thiêng: rừng rậm, có cá sấu
			var stand := await _test_stand_on(wi)
			print("WILD island=", wi.def["id"], " stand=", stand.snappedf(0.1), " eligible=", Wildlife.eligible(wi), " port0=", Wildlife.eligible(islands[0]), " reef=", Wildlife.eligible(islands[12]))
			await _wait(9.0)
			var census := {}
			var dmin := 1e9
			for a_v in wildlife.animals:
				var an0: Animal = a_v
				census[an0.kind] = int(census.get(an0.kind, 0)) + 1
				dmin = minf(dmin, an0.global_position.distance_to(character.global_position))
			print("WILD spawned n=", wildlife.animals.size(), " kinds=", census, " nearest=", snappedf(dmin, 0.1), " in_combatants=", combatants.has(wildlife.animals[0]) if not wildlife.animals.is_empty() else false)
			await _shot("arrive")
			# Ảnh cận từng loài.
			for pk: String in ["lon", "nai", "de", "khi", "ran", "sau"]:
				var at := _wild_spot(wi, character.global_position + Vector3(12, 0, 0), pk, 2.0)
				var one: Animal = wildlife.spawn_herd(wi, pk, at, 1)[0]
				one.tame = true
				var dist: float = {"lon": 3.2, "nai": 4.2, "de": 3.0, "khi": 2.0, "ran": 1.7, "sau": 6.0}[pk]
				await _pose_animal(one, dist, 0.9, {"ran": 0.7, "khi": 0.9, "sau": 2.2}.get(pk, 1.3))
				await _shot("a_" + pk)
				if pk == "lon" or pk == "nai":
					one.state = "walk"
					one.set("_goal", one.global_position + one.facing_dir() * 50.0)
					await _wait(0.45)
					await _pose_animal(one, dist + 1.0, 1.6, 1.0)
					one.state = "walk"
					one.set("_speed", float(Animal.KINDS[pk]["run"]) * 0.6)
					await _wait(0.2)
					await _shot("run_" + pk)
				one.queue_free()
				await _wait(0.1)
			# Đàn nai ở xa.
			var hp0 := _wild_spot(wi, character.global_position + Vector3(0, 0, 18), "nai", 2.0)
			var herd: Array = wildlife.spawn_herd(wi, "nai", hp0, 4)
			for a_v in herd:
				(a_v as Animal).tame = true
			await _pose_animal(herd[0], 14.0, 0.3, 2.5)
			await _wait(1.5)
			await _shot("herd")
			for a_v in herd:
				(a_v as Node).queue_free()
			_photo_done()
			await _wait(0.3)
			wildlife.enabled = false
			wildlife.clear_all()
			await _wait(0.2)
			# Đàn thú chạy qua rừng rậm ~30 giây, rồi quanh phế tích (tường, bậc đá) 15 giây:
			# không được lún vào thân cây / đá / tường / nhà (độ lún sâu nhất phải ~0).
			await _wild_run_through(wi, true, 30.0, "forest")
			await _wild_run_through(wi, false, 15.0, "walls")
			# Kiểm tra lưới ô khớp với duyệt toàn bộ: một vòng tròn đặt sát mỗi khối thì đẩy ra phải hết lún.
			var bad := 0
			for ob2: Array in wi.obstacles:
				var gp := Vector3(float(ob2[1]) + wi.position.x + 0.05, 0, float(ob2[2]) + wi.position.z)
				for it in 4:
					var pu := wi.obstacle_push(gp.x, gp.z, 0.3)
					gp += Vector3(pu.x, 0, pu.y)
				if wi.obstacle_depth(gp.x, gp.z, 0.3) > 0.02:
					bad += 1
			print("WILD obstacle grid check: obstacles=", wi.obstacles.size(), " unresolved=", bad)
			if OS.get_environment("GM_WILDQUICK") != "":
				get_tree().quit()
				return
			wildlife.enabled = false
			wildlife.clear_all()
			character.place(stand + Vector3(0, 0.4, 0), 0.0)
			await _wait(0.2)
			# Lợn rừng: chém bằng kiếm, nó húc lại.
			character.revive()
			var bp := _wild_spot(wi, character.global_position + Vector3(0, 0, 6), "lon", 2.0)
			var boar: Animal = wildlife.spawn_herd(wi, "lon", bp, 1)[0]
			var hp_before := character.hp
			var swings := 0
			var t_b := 0.0
			var boar_states := {}
			while boar.alive and t_b < 25.0 and character.alive:
				var to_b := boar.global_position - character.global_position
				to_b.y = 0.0
				if to_b.length() > 1.9:
					var q := boar.global_position - to_b.normalized() * 1.5
					character.place(Vector3(q.x, terrain_height(q) + 0.2, q.z), atan2(-to_b.x, -to_b.z))
				character.yaw = atan2(to_b.x, to_b.z)
				character.attack()
				swings += 1
				if swings == 2:
					await _wait(0.2)
					await _shot("boar_fight")
				for i9 in 6:
					await _wait(0.14)
					boar_states[boar.state] = true
				t_b += 0.85
			print("WILD boar dead=", not boar.alive, " swings=", swings, " states=", boar_states.keys(), " player_hp ", snappedf(hp_before, 0.1), "->", snappedf(character.hp, 0.1))
			await _wait(1.0)
			await _shot("boar_dead")
			_update_foot()
			print("WILD carcass prompt: ", _foot_opt.get("text", "(none)"))
			var res0 := Game.res.duplicate()
			_interact()
			print("WILD boar loot thit ", int(res0.get("thit", 0)), "->", int(Game.res.get("thit", 0)), " da_thu ", int(res0.get("da_thu", 0)), "->", int(Game.res.get("da_thu", 0)))
			# Nai: bắn bằng súng từ 20 m.
			character.revive()
			# Chỗ đặt nai: cách 20 m, đường ngắm không vướng cây / đồi.
			var dp := _wild_spot(wi, character.global_position + Vector3(20, 0, 0), "nai", 2.0)
			for k7 in 16:
				var a7 := TAU * k7 / 16.0
				var c7 := _wild_spot(wi, character.global_position + Vector3(cos(a7), 0, sin(a7)) * 20.0, "nai", 0.0)
				var q7 := PhysicsRayQueryParameters3D.create(character.global_position + Vector3(0, 1.6, 0), c7 + Vector3(0, 1.0, 0), 1)
				if get_world_3d().direct_space_state.intersect_ray(q7).is_empty():
					dp = c7
					break
			var deer: Animal = wildlife.spawn_herd(wi, "nai", dp, 1)[0]
			deer.tame = true                     # đứng yên cho ngắm (phản xạ chạy thử ở dưới)
			Input.action_press("aim")
			await _wait(0.6)
			await _look_at_point(deer.hit_points()[1])
			await _wait(0.4)
			var dhp := deer.hp
			character.shoot()
			await _wait(0.1)
			await _shot("deer_shot")
			Input.action_release("aim")
			print("WILD deer shot hp ", dhp, "->", deer.hp, " dead=", not deer.alive, " dist=", snappedf(deer.global_position.distance_to(character.global_position), 0.1))
			if deer.alive:
				var o2 := character.global_position + Vector3(0, 1.5, 0)
				player_shot(o2, (deer.hit_points()[1] - o2).normalized(), 70.0)
				print("WILD deer direct shot hp=", deer.hp)
			var dq := deer.global_position + (character.global_position - deer.global_position).normalized() * 1.2
			character.place(Vector3(dq.x, terrain_height(dq) + 0.2, dq.z), 0.0)
			await _wait(0.6)
			_update_foot()
			print("WILD deer prompt: ", _foot_opt.get("text", "(none)"))
			res0 = Game.res.duplicate()
			_interact()
			print("WILD deer loot thit ", int(res0.get("thit", 0)), "->", int(Game.res.get("thit", 0)), " da_thu ", int(res0.get("da_thu", 0)), "->", int(Game.res.get("da_thu", 0)))
			# Phản xạ: tiếng súng làm cả đàn chạy; người đi tới gần thì nai chạy.
			var fp := _wild_spot(wi, character.global_position + Vector3(-30, 0, 0), "nai", 2.0)
			var shy: Array = wildlife.spawn_herd(wi, "nai", fp, 3)
			await _wait(0.5)
			var st0 := (shy[0] as Animal).state
			wildlife.on_gunshot(character.global_position)
			await _wait(1.5)
			var fled := 0
			for a_v in shy:
				if (a_v as Animal).state == "flee":
					fled += 1
			print("WILD deer herd state before=", st0, " fled_after_shot=", fled, "/", shy.size(), " moved=", snappedf((shy[0] as Animal).global_position.distance_to(fp), 0.1))
			var np2 := _wild_spot(wi, character.global_position + Vector3(0, 0, 30), "nai", 2.0)
			var near_deer: Animal = wildlife.spawn_herd(wi, "nai", np2, 1)[0]
			await _wait(0.3)
			var nd0 := near_deer.state
			var walk_to := near_deer.global_position + (character.global_position - near_deer.global_position).normalized() * 15.0
			character.place(Vector3(walk_to.x, terrain_height(walk_to) + 0.2, walk_to.z), 0.0)
			await _wait(0.6)
			print("WILD deer sees player at 15m: ", nd0, "->", near_deer.state)
			# Rắn: bước sát là bị cắn, trúng độc.
			character.revive()
			var sp := _wild_spot(wi, character.global_position + Vector3(0, 0, -5), "ran", 2.0)
			var snake: Animal = wildlife.spawn_herd(wi, "ran", sp, 1)[0]
			await _wait(0.2)
			var to_s := snake.global_position - character.global_position
			to_s.y = 0.0
			var sq := snake.global_position - to_s.normalized() * 1.2
			character.place(Vector3(sq.x, terrain_height(sq) + 0.2, sq.z), atan2(-to_s.x, -to_s.z))
			var shp := character.hp
			await _wait(1.0)
			var hp_bite := character.hp
			print("WILD snake bite hp ", shp, "->", snappedf(hp_bite, 0.1), " poison_t=", snappedf(wildlife.poison_t, 0.1))
			await _wait(4.0)
			print("WILD poison after 4s hp=", snappedf(character.hp, 0.1), " poison_t=", snappedf(wildlife.poison_t, 0.1), " state_text=", hud._foot_state.text)
			await _shot("poison")
			# Chém rắn, lột da rắn.
			var tsn := 0.0
			while snake.alive and tsn < 10.0:
				var ts2 := snake.space_pos() - character.global_position
				ts2.y = 0.0
				if ts2.length() > 1.6:
					var q2 := snake.global_position - ts2.normalized() * 1.0
					character.place(Vector3(q2.x, terrain_height(q2) + 0.2, q2.z), 0.0)
					ts2 = snake.global_position - character.global_position
					ts2.y = 0.0
				character.yaw = atan2(ts2.x, ts2.z)
				character.attack()
				await _wait(0.8)
				tsn += 0.8
			await _wait(0.5)
			_update_foot()
			res0 = Game.res.duplicate()
			_interact()
			print("WILD snake dead=", not snake.alive, " da_ran ", int(res0.get("da_ran", 0)), "->", int(Game.res.get("da_ran", 0)))
			await _wait(6.0)
			print("WILD poison end hp=", snappedf(character.hp, 0.1), " poison_t=", wildlife.poison_t)
			# Cá sấu ở bờ nước: đớp người lại gần, vài phát súng mới hạ.
			character.revive()
			var shore := wi.position
			var inland := Vector3.ZERO
			for k8 in 72:
				var a8 := TAU * k8 / 72.0
				var dir8 := Vector3(cos(a8), 0, sin(a8))
				var r8 := wi.bound
				while r8 > 20.0 and wi.ground_y(wi.position.x + dir8.x * r8, wi.position.z + dir8.z * r8) < 0.9:
					r8 -= 1.0
				var q8 := wi.position + dir8 * r8
				if wildlife.ground_ok(wi, q8, "sau") and wildlife.ground_ok(wi, q8 - dir8 * 6.0, "nai"):
					shore = q8
					inland = -dir8
					break
			var croc: Animal = wildlife.spawn_herd(wi, "sau", shore, 1)[0]
			croc.set("_dir", inland)
			var cq := shore + inland * 6.0
			character.place(Vector3(cq.x, terrain_height(cq) + 0.2, cq.z), 0.0)
			var chp := character.hp
			await _wait(3.0)
			print("WILD croc shore=", shore.snappedf(0.1), " state=", croc.state, " player_hp ", chp, "->", snappedf(character.hp, 0.1))
			await _shot("croc")
			var shots := 0
			while croc.alive and shots < 6:
				var o := character.global_position + Vector3(0, 1.5, 0)
				player_shot(o, (croc.hit_points()[1] - o).normalized(), 70.0)
				shots += 1
				await _wait(0.3)
			await _wait(0.8)
			var cc := croc.space_pos()
			character.place(Vector3(cc.x, terrain_height(cc) + 0.2, cc.z) + inland * 1.0, 0.0)
			await _wait(0.4)
			_update_foot()
			res0 = Game.res.duplicate()
			_interact()
			print("WILD croc shots=", shots, " dead=", not croc.alive, " da_sau ", int(res0.get("da_sau", 0)), "->", int(Game.res.get("da_sau", 0)), " thit ", int(res0.get("thit", 0)), "->", int(Game.res.get("thit", 0)))
			# Khỉ: không lột được gì.
			var mp := _wild_spot(wi, character.global_position + inland * 10.0, "khi", 2.0)
			var monkey: Animal = wildlife.spawn_herd(wi, "khi", mp, 1)[0]
			monkey.hurt(999.0, character, "pistol")
			await _wait(0.3)
			print("WILD monkey carcass lootable=", wildlife.carcass_near(monkey.global_position) != null)
			# Ăn thịt hồi máu.
			character.hp = 50.0
			var th0 := int(Game.res.get("thit", 0))
			use_meat()
			print("WILD eat hp 50->", character.hp, " thit ", th0, "->", int(Game.res.get("thit", 0)))
			use_meat()
			print("WILD eat again (cooldown) hp=", character.hp)
			# Lên cảng may đồ.
			Game.add_gold(5000)
			Game.res["da_thu"] = int(Game.res.get("da_thu", 0)) + 30
			Game.res["da_ran"] = int(Game.res.get("da_ran", 0)) + 6
			Game.res["sat"] = int(Game.res.get("sat", 0)) + 10
			_do_land({"type": "port", "island": islands[0]})
			var town: Vector3 = islands[0].surface_point(islands[0].town_center.x, islands[0].town_center.y)
			character.place(town + Vector3(0, 0.4, 0), 0.0)
			await _wait(0.4)
			var mh0 := character.max_hp
			var rl0 := Economy.reload_mult()
			var mm0 := Economy.melee_mult()
			hud.open_shop(str(islands[0].def["port"]))
			await _wait(0.2)
			hud._port.open(0, str(islands[0].def["port"]), "gear")
			hud.modal = "port"
			await _wait(0.4)
			var psc: ScrollContainer = hud._port.find_children("*", "ScrollContainer", true, false)[0]
			psc.scroll_vertical = 100000
			await _wait(0.3)
			await _shot("craft")
			var e1 := Economy.buy_upgrade("gear", "ao_thu")
			var e2 := Economy.buy_upgrade("gear", "tui_dan")
			var e3 := Economy.buy_upgrade("gear", "bao_kiem")
			apply_gear()
			print("WILD craft ao_thu='", e1, "' tui_dan='", e2, "' bao_kiem='", e3, "' max_hp ", mh0, "->", character.max_hp, " reload x", rl0, "->", Economy.reload_mult(), " melee x", mm0, "->", Economy.melee_mult())
			print("WILD price thit p0/p1=", Economy.price("thit", 0, true), "/", Economy.price("thit", 1, true), " da_sau p0/p1=", Economy.price("da_sau", 0, true), "/", Economy.price("da_sau", 1, true))
			hud._port.open(0, str(islands[0].def["port"]), "market")
			await _wait(0.3)
			await _shot("market")
			hud.close_modal()
			# Nấu thịt ở bếp tàu.
			var pr7 := player_ship.prof
			var galley := {}
			for r7: Dictionary in ShipLayout.rooms(pr7):
				if str(r7.kind) == "bep":
					galley = r7
			if galley.is_empty():
				print("WILD cook: tàu ", player_ship.spec["id"], " không có bếp")  # no-tr
			else:
				Crew.hire(999, player_ship.crew_max)
				on_crew_hired()
				await _wait(0.3)
				var gz := (float(galley.z0) + float(galley.z1)) * 0.5
				character.enter_ship(player_ship, Vector3(0.0, ShipLayout.level_y(pr7, int(galley.level)), gz), "hold", 0.0)
				await _wait(0.5)
				_update_foot()
				print("WILD galley prompt: ", _foot_opt.get("text", "(none)"))
				Game.morale = 40.0
				player_ship.alarm = false
				_force_alarm = false
				in_combat = false
				Game.res["thit"] = maxi(int(Game.res.get("thit", 0)), Wildlife.cook_meat_need())
				var t0c := int(Game.res["thit"])
				use_meat()
				print("WILD cook crew=", Game.crew.size(), " need=", Wildlife.cook_meat_need(), " thit ", t0c, "->", int(Game.res["thit"]), " morale 40->", snappedf(Game.morale, 0.1))
				await _shot("galley")
			print("WILD kills=", wildlife.kills, " res thit=", Game.res.get("thit", 0), " da_thu=", Game.res.get("da_thu", 0), " da_ran=", Game.res.get("da_ran", 0), " da_sau=", Game.res.get("da_sau", 0))
		"wildfps":
			# Đo FPS trên đảo hoang: tắt thú / bật thú (đủ đàn quanh người, thêm vài đàn ngay trước mặt).
			daynight.call("set_hour", 10.5)
			weather.call("set_state", "clear", true)
			var wf: Island = islands[int(OS.get_environment("GM_ISL")) if OS.get_environment("GM_ISL") != "" else 10]
			wildlife.enabled = false
			wildlife.clear_all()
			await _test_stand_on(wf)
			character.cam_pitch = -0.15
			await _wait(3.0)
			print("WILDFPS off ", await _measure(), " animals=", wildlife.animals.size())
			wildlife.enabled = true
			await _wait(10.0)
			for k9 in 3:
				var fwd9 := -character.camera.global_transform.basis.z
				fwd9.y = 0.0
				var at9 := character.global_position + fwd9.normalized() * (14.0 + k9 * 9.0) + Vector3(k9 * 4.0 - 4.0, 0, 0)
				wildlife.spawn_herd(wf, "nai" if k9 != 1 else "lon", _wild_spot(wf, at9, "nai", 0.0), 3)
			await _wait(1.0)
			print("WILDFPS on ", await _measure(), " animals=", wildlife.animals.size(), " wildlife_cpu=", snappedf(wildlife.cost_us / 1000.0, 0.001), " ms chống_xuyên=", snappedf(wildlife.collide_us / 1000.0, 0.001), " ms")  # no-tr
			# Cả đàn hoảng chạy (mọi con đều di chuyển, chống xuyên chạy nhiều nhất).
			wildlife.on_gunshot(character.global_position)
			for a_v in wildlife.animals:
				if is_instance_valid(a_v) and (a_v as Animal).alive:
					(a_v as Animal).flee_from(character.global_position, 8.0)
			print("WILDFPS flee ", await _measure(), " animals=", wildlife.animals.size(), " wildlife_cpu=", snappedf(wildlife.cost_us / 1000.0, 0.001), " ms chống_xuyên=", snappedf(wildlife.collide_us / 1000.0, 0.001), " ms")  # no-tr
			await _shot("fps")
		"fort":
			var isl8: Island = islands[6]
			# Tìm điểm phẳng sát bờ phía biển ngoài khơi để dựng pháo đài thử.
			var site8 := {}
			for k8 in 36:
				var a8 := TAU * k8 / 36.0
				var dir8 := Vector2(cos(a8), sin(a8))
				var r8 := isl8.radius * 1.0
				while r8 > 20.0 and isl8.height_local(dir8.x * r8, dir8.y * r8) < 2.5:
					r8 -= 2.0
				var c8 := dir8 * (r8 - 22.0)
				var h8 := isl8.height_local(c8.x, c8.y)
				var flat := true
				for o8: Vector2 in [Vector2(14, 0), Vector2(-14, 0), Vector2(0, 14), Vector2(0, -14)]:
					if absf(isl8.height_local(c8.x + o8.x, c8.y + o8.y) - h8) > 3.5:
						flat = false
				if flat and h8 > 1.5:
					site8 = {"pos": Vector3(isl8.position.x + c8.x, h8, isl8.position.z + c8.y), "yaw": atan2(dir8.x, dir8.y), "radius": 35.0}
					break
			print("FORT site ", site8)
			var fort := add_fort(isl8, site8, "fort_test", "Pháo đài Núi Lửa")  # no-tr
			var outw := Vector3(sin(float(site8["yaw"])), 0, cos(float(site8["yaw"])))
			player_ship.global_position = fort.global_position + outw * 300.0
			player_ship.global_position.y = 0.0
			player_ship.rotation.y = atan2(outw.x, outw.z) + PI * 0.5
			player_ship.anchored = true
			_prev_heading = player_ship.rotation.y
			cam_yaw = atan2(outw.x, outw.z)
			cam_pitch = 0.18
			cam_dist = 70.0
			await _wait(1.0)
			hud.close_modal()
			await _shot("sea")
			var hp8 := player_ship.hp
			await _wait(9.0)
			print("FORT return fire ship hp ", hp8, " -> ", player_ship.hp, " towers ", fort.alive_towers())
			player_ship.repair_full()
			# Bắn thật bằng pháo mạn vài loạt (tự ngắm tháp), rồi phá nốt bằng take_damage.
			var side8 := 1 if (fort.global_position - player_ship.global_position).dot(player_ship.right()) > 0.0 else 0
			print("FORT auto target ", _find_target(side8) != null)
			for k9 in 3:
				for sd9 in 2:
					for g9 in player_ship.gun_side.size():
						player_ship.gun_loaded[sd9][g9] = true
				_player_fire(side8)
				await _wait(2.5)
			var hits := 0
			for t9 in fort.towers:
				if (t9 as Fort.Tower).hp < (t9 as Fort.Tower).max_hp:
					hits += 1
			print("FORT towers damaged by real fire ", hits)
			for t9 in fort.towers:
				if (t9 as Fort.Tower).alive:
					(t9 as Fort.Tower).take_damage(9999.0, (t9 as Fort.Tower).global_position, player_ship)
			await _wait(3.0)
			print("FORT state ", fort.state)
			hud.close_modal()
			_prev_heading = player_ship.rotation.y
			cam_yaw = atan2(outw.x, outw.z)
			cam_pitch = 0.12
			cam_dist = 60.0
			await _wait(0.5)
			await _shot("ruins")
			# Đổ bộ: đặt nhân vật trong sân, hạ hết lính.
			mode = Mode.FOOT
			character.set_active(true)
			character.place(fort.global_position + Vector3(0, 0.6, 0), 0.0)
			character.cam_pitch = -0.35
			await _wait(2.0)
			print("FORT guards ", fort.fighters.size(), " commander ", fort.commander != null)
			await _shot("inside")
			var g0 := Game.gold
			for f9 in fort.fighters.duplicate():
				if is_instance_valid(f9) and (f9 as Fighter).alive:
					(f9 as Fighter).hurt(9999.0, character, "sword")
			await _wait(1.5)
			print("FORT state ", fort.state, " gold +", Game.gold - g0, " saved ", Game.forts)
			character.place(fort.global_position + Vector3(0, 0.6, 0) + outw * 10.0, atan2(outw.x, outw.z))
			character.cam_pitch = -0.05
			await _wait(1.0)
			await _shot("captured")
			_enter_sail()
			player_ship.hp = player_ship.max_hp * 0.5
			player_ship.global_position = fort.global_position + outw * 150.0
			player_ship.global_position.y = 0.0
			player_ship.speed = 0.0
			await _wait(1.0)
			print("FORT free repair ", player_ship.hp, "/", player_ship.max_hp)
		"crowd":
			# Đám đông + lính tuần: ảnh chợ / quảng trường / cầu tàu, đo FPS bật-tắt đám đông,
			# vung kiếm trúng dân -> dân chạy + truy nã (AB4: chém hụt thì không), 2 sao -> lính tuần đánh.
			var isl8: Island = islands[0]
			_do_land({"type": "port", "island": isl8})
			await _wait(2.0)
			var cr8: Crowd = null
			for c8_v in crowds:
				var c8: Crowd = c8_v
				print("CROWD ", c8.name, " people=", c8.people.size(), " nodes=", c8.nodes.size(), " ready=", c8.ready_done)
				if c8.isl == isl8:
					cr8 = c8
			var out8 := isl8.port_dir.normalized()
			var side8 := Vector2(-out8.y, out8.x)
			var tc8 := isl8.town_center
			var look8 := func(from_l: Vector2, to_l: Vector2) -> void:
				var a3 := isl8.surface_point(from_l.x, from_l.y)
				var d3 := (to_l - from_l).normalized()
				character.place(a3 + Vector3(0, 0.2, 0), atan2(-d3.x, -d3.y))
			var fps8 := func(sec: float) -> float:
				var f0 := Engine.get_process_frames()
				var t0 := Time.get_ticks_usec()
				await _wait(sec)
				return float(Engine.get_process_frames() - f0) / (float(Time.get_ticks_usec() - t0) / 1e6)
			# Quảng trường nhìn về phía quán rượu.
			look8.call(tc8 + out8 * 16.0, tc8 - out8 * 10.0)
			await _wait(1.5)
			await _shot("plaza")
			var on_fps: float = await fps8.call(4.0)
			for c8_v in crowds:
				(c8_v as Crowd).process_mode = Node.PROCESS_MODE_DISABLED
				(c8_v as Crowd).visible = false
			await _wait(0.5)
			var off_fps: float = await fps8.call(4.0)
			for c8_v in crowds:
				(c8_v as Crowd).process_mode = Node.PROCESS_MODE_INHERIT
			print("CROWD FPS on=", snappedf(on_fps, 0.1), " off=", snappedf(off_fps, 0.1), " drop=", snappedf((1.0 - on_fps / maxf(off_fps, 1.0)) * 100.0, 0.1), "%")
			# Chợ: đứng chéo nhìn vào dãy sạp.
			look8.call(tc8 + out8 * 3.0 + side8 * 14.0, tc8 - side8 * 4.0)
			await _wait(1.0)
			await _shot("market")
			# Cầu tàu: từ trong bờ nhìn ra.
			look8.call(out8 * (isl8.shore_r - 22.0) + side8 * 7.0, out8 * (isl8.shore_r + 34.0))
			await _wait(1.0)
			await _shot("pier")
			# Vung kiếm giữa quảng trường.
			Game.notoriety = 0.0
			look8.call(tc8 - out8 * 4.0 + side8 * 2.0, tc8 - out8 * 14.0)
			await _wait(0.5)
			for k8 in 4:
				character.attack()
				await _wait(0.7)
			var fleeing := 0
			for p8_v in cr8.people:
				if is_instance_valid(p8_v) and (p8_v as Crowd.Citizen).flee_t > 0.0:
					fleeing += 1
			print("PANIC fleeing=", fleeing, "/", cr8.people.size(), " notoriety=", snappedf(Game.notoriety, 0.01))
			await _shot("panic")
			# Truy nã 2 sao: đứng cạnh lính tuần.
			Game.notoriety = 2.4
			character.armed = false
			var gd8: Node3D = null
			for p8_v in cr8.people:
				if is_instance_valid(p8_v) and (p8_v as Crowd.Citizen).kind == "guard":
					gd8 = p8_v
					break
			if gd8 != null:
				var gl := Vector2(gd8.global_position.x - isl8.position.x, gd8.global_position.z - isl8.position.z)
				look8.call(gl + out8 * 3.5, gl)
			await _wait(2.5)
			var hostile := 0
			for f8_v in cr8.guards_fighting:
				if is_instance_valid(f8_v) and (f8_v as Fighter).state == "combat":
					hostile += 1
			print("GUARDS hostile=", hostile, " fighting=", cr8.guards_fighting.size(), " hp=", snappedf(float(character.get("hp")), 0.1))
			await _shot("guards")
		"ruins":
			await ruins.run_test()   # O3: công trình cổ (scripts/ruins.gd)
		"bottles":
			# Chai thư trôi dạt (scripts/bottles.gd): kiểm vị trí, vớt ở biển bằng tàu, nhặt trên bãi, thưởng bộ, lưu / nạp.
			_test_ship()
			await _wait(0.5)
			_general_t = 1e9
			_sea_t = 1e9
			_spawn_t = 1e9
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			if daynight != null:
				daynight.call("set_hour", 10.0)
			Game.bottles = []
			Game.bottle_arcs = []
			Game.bottle_hints = []
			while not bool(bottles.get("placed")):
				await get_tree().physics_frame
			var bspots: Dictionary = bottles.get("spots")
			var space := get_world_3d().direct_space_state
			var bad := 0
			var n_sea := 0
			var n_beach := 0
			for l: Dictionary in Bottles.LETTERS:
				var id := str(l["id"])
				if not bspots.has(id):
					print("BOTTLES BAD ", id, " không có chỗ")  # no-tr
					bad += 1
					continue
				var p: Vector3 = bspots[id]
				var why: Array = []
				if l.has("sea"):
					n_sea += 1
					if not is_open_sea(p, 80.0):
						why.append("gần đảo")  # no-tr
					if terrain_height(p) > -5.0:
						why.append("nước nông")  # no-tr
					if Game.edge_dist(p) > Game.WORLD_RADIUS - 300.0:
						why.append("rìa hải đồ")  # no-tr
					for d: Dictionary in DIVE_SITES:
						if Vector2(p.x - float(d["x"]), p.z - float(d["z"])).length() < float(d["radius"]) + 150.0:
							why.append("điểm lặn " + str(d["id"]))  # no-tr
					for hz: Dictionary in Hunt.ZONES:
						if Vector2(p.x - (hz["pos"] as Vector3).x, p.z - (hz["pos"] as Vector3).z).length() < float(hz["r"]) + 100.0:
							why.append("bãi săn " + str(hz["id"]))  # no-tr
					for lid: String in Legends.LIST:
						if Vector2(p.x - Legends.lair(lid).x, p.z - Legends.lair(lid).z).length() < Legends.appear_r(lid) + 100.0:
							why.append("hang " + lid)
					for fo: Node3D in forts:
						if Vector2(p.x - fo.global_position.x, p.z - fo.global_position.z).length() < 800.0:
							why.append("pháo đài")  # no-tr
					print("BOTTLES sea ", id, " at=(", int(p.x), ",", int(p.z), ") depth=", int(terrain_height(p)), " ok=", why.is_empty(), " ", why)
				else:
					n_beach += 1
					var th := terrain_height(p)
					var isl := _island_at(p)
					var shore := 999.0
					for k in 24:
						var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 24.0)
						var t := 2.0
						while t < 80.0:
							if terrain_height(p + dir * t) < 0.0:
								shore = minf(shore, t)
								break
							t += 1.0
					if th < 1.0 or th > 3.5:
						why.append("độ cao %.1f" % th)  # no-tr
					if shore > 45.0:
						why.append("xa mép nước")  # no-tr
					if isl == null or str(isl.def["id"]) != str(l["isl"]):
						why.append("sai đảo")  # no-tr
					elif not bool(bottles.call("clear_of_specials", isl, p)):
						why.append("gần chỗ đặc biệt")  # no-tr
					if not bool(bottles.call("_no_collider", space, p)):
						why.append("vướng vật")  # no-tr
					print("BOTTLES beach ", id, " ", str(l["isl"]), " h=", snappedf(th, 0.1), " shore=", int(shore), "m ok=", why.is_empty(), " ", why)
				if not why.is_empty():
					bad += 1
			print("BOTTLES positions sea=", n_sea, " beach=", n_beach, " bad=", bad, " items=", (bottles.get("items") as Array).size())
			# Mỗi chai trên bãi: thả người xuống cạnh chai, phải đứng được trên đất và hiện [F] Nhặt chai thư.
			var walk_ok := 0
			for l2: Dictionary in Bottles.LETTERS:
				if l2.has("sea") or not bspots.has(str(l2["id"])):
					continue
				var bp: Vector3 = bspots[str(l2["id"])]
				var bisl := _island_at(bp)
				var out := Vector3(bp.x - bisl.position.x, 0, bp.z - bisl.position.z).normalized()
				player_ship.global_position = bisl.position + out * (bisl.extent(Vector2(out.x, out.z)) + 60.0)
				_enter_sail()
				await _wait(0.2)
				_do_land({"type": "beach", "island": bisl, "point": bp})
				var stand := bp + out * 1.8
				character.place(Vector3(stand.x, terrain_height(stand) + 0.5, stand.z), atan2(out.x, out.z))
				await _wait(1.0)
				_update_foot()
				var ok2: bool = character.level == "land" and str(_foot_opt.get("type", "")) == "bottle"
				if ok2:
					walk_ok += 1
				print("BOTTLES stand ", str(l2["id"]), " level=", character.level, " prompt=", _foot_opt.get("text", "-"), " ok=", ok2)
			print("BOTTLES beach walkable=", walk_ok, "/", n_beach)
			# Vớt một chai ngoài biển bằng cách chạy tàu qua.
			var sea_id := "co1"
			var sp: Vector3 = bspots[sea_id]
			var sh := player_ship
			_enter_sail()
			var app := Vector3(1, 0, 0.35).normalized()
			sh.global_position = sp - app * 150.0
			sh.rotation.y = atan2(-app.x, -app.z)
			sh.speed = 0.0
			sh.anchored = true
			_snap_cam_heading()
			await _wait(1.0)
			if OS.get_environment("GM_SHOT") != "":
				# Nhìn từ sau đuôi về phía chai cách 150 m (lệch mũi tàu một chút): chỉ thấy ánh loé.
				sh.rotation.y = atan2(-app.x, -app.z) + 0.35
				_snap_cam_heading()
				cam_pitch = 0.10
				cam_dist = 30.0
				bottles.set("force_flash", true)
				await _wait(2.5)
				await _shot("chai_xa")
				bottles.set("force_flash", false)
				sh.rotation.y = atan2(-app.x, -app.z)
				_snap_cam_heading()
				var bn: Node3D = null
				for it: Dictionary in bottles.get("items"):
					if str(it["id"]) == sea_id:
						bn = it["node"]
				_cam_pin = Transform3D.IDENTITY.translated(bn.global_position + Vector3(-5.0, 2.2, 3.5)).looking_at(bn.global_position, Vector3.UP)
				await _wait(1.6)
				await _shot("chai_bien")
				_cam_pin = null
			var g0 := Game.gold
			sh.anchored = false
			sh.sail_target = 2
			var t0 := 0.0
			while not Game.bottles.has(sea_id) and t0 < 40.0:
				await _wait(0.25)
				t0 += 0.25
			print("BOTTLES sea collect=", Game.bottles.has(sea_id), " t=", t0, "s gold+", Game.gold - g0, " modal=", hud.modal, " lines=", bottles.get("last_lines"))
			sh.sail_target = 0
			sh.speed = 0.0
			sh.anchored = true
			if OS.get_environment("GM_SHOT") != "":
				await _wait(0.5)
				await _shot("thu")
			hud.close_modal()
			# Nhặt một chai trên bãi: thả neo, lên bờ, đi bộ tới, F.
			var beach_id := "hai_do4"
			var bp2: Vector3 = bspots[beach_id]
			var bisl2 := _island_at(bp2)
			var out2 := Vector3(bp2.x - bisl2.position.x, 0, bp2.z - bisl2.position.z).normalized()
			sh.global_position = bisl2.position + out2 * (bisl2.extent(Vector2(out2.x, out2.z)) + 60.0)
			_enter_sail()
			await _wait(0.3)
			_do_land({"type": "beach", "island": bisl2, "point": bp2})
			var from := bp2 + out2 * 7.0
			from.y = maxf(terrain_height(from), Waves.height(from.x, from.z)) + 0.5
			character.place(from, atan2(out2.x, out2.z))
			await _wait(1.2)
			if OS.get_environment("GM_SHOT") != "":
				character.cam_pitch = -0.32
				await _wait(0.5)
				await _shot("chai_bai")
			Input.action_press("move_fwd")
			var t1 := 0.0
			while str(_foot_opt.get("type", "")) != "bottle" and t1 < 6.0:
				await get_tree().physics_frame
				t1 += get_physics_process_delta_time()
			Input.action_release("move_fwd")
			print("BOTTLES beach walk t=", snappedf(t1, 0.1), "s level=", character.level, " prompt=", _foot_opt.get("text", "-"))
			var g1 := Game.gold
			_interact()
			await _wait(0.4)
			print("BOTTLES beach collect=", Game.bottles.has(beach_id), " gold+", Game.gold - g1, " modal=", hud.modal, " count=", Game.bottles.size())
			hud.close_modal()
			# Đủ bộ "Hai lá cờ": nhặt nốt 3 lá còn lại.
			var g2 := Game.gold
			var mp0 := Game.map_pieces
			for id3: String in ["co2", "co3", "co4"]:
				bottles.call("collect", id3)
				hud.close_modal()
			print("BOTTLES arc co done=", Game.bottle_arcs.has("co"), " gold+", Game.gold - g2, " map_pieces ", mp0, "->", Game.map_pieces, " lines=", bottles.get("last_lines"))
			var gg := Game.gold
			bottles.call("collect", "co2")
			print("BOTTLES twice no-op=", Game.gold == gg)
			# Tin đồn ở quán: phải đang cập cảng.
			var port := _port_island(0)
			sh.global_position = port.mooring.origin
			_land_island = port
			_enter_sail()
			await _wait(0.3)
			var gr := Game.gold
			print("BOTTLES rumor at_port=", at_port(), " -> ", bottles.call("buy_rumor"), " cost=", gr - Game.gold, " hints=", Game.bottle_hints)
			bottles.call("buy_rumor")
			sh.global_position = port.mooring.origin + Vector3(900, 0, 0)
			print("BOTTLES rumor away -> ", bottles.call("buy_rumor"))
			if OS.get_environment("GM_SHOT") != "":
				sh.global_position = port.mooring.origin
				hud.open_letters()
				await _wait(0.5)
				await _shot("danh_sach")
				hud.close_modal()
				hud.toggle_map()
				await _wait(0.6)
				await _shot("haido")
				hud.close_modal()
			# Đủ 16: thưởng lớn + mảnh Hải Nguyệt.
			var g3 := Game.gold
			var sh0 := Mates.shards("hai_nguyet")
			for l3: Dictionary in Bottles.LETTERS:
				bottles.call("collect", str(l3["id"]))
				hud.close_modal()
			print("BOTTLES all count=", Game.bottles.size(), " arcs=", Game.bottle_arcs, " gold+", Game.gold - g3, " hai_nguyet shards ", sh0, "->", Mates.shards("hai_nguyet"), " items_left=", (bottles.get("items") as Array).size())
			if OS.get_environment("GM_SHOT") != "":
				hud.open_letter("tau4", ["+150 vàng", "Đủ bộ «Ba bóng tàu»: +1.500 vàng, +4 mảnh Hải Nguyệt"])  # no-tr
				await _wait(0.4)
				await _shot("thu_bo")
				hud.close_modal()
				hud.toggle_map()
				await _wait(0.5)
				await _shot("haido_du")
				hud.close_modal()
			# Phím L mở / đóng bộ sưu tập.
			var lev := InputEventAction.new()
			lev.action = "letters"
			lev.pressed = true
			Input.parse_input_event(lev)
			await _wait(0.2)
			var m1 := hud.modal
			Input.parse_input_event(lev)
			await _wait(0.2)
			print("BOTTLES key L open=", m1, " then=", "'" + hud.modal + "'")
			if OS.get_environment("GM_NOSAVE") == "":
				Game.save_game()
				var want := [Game.bottles.size(), Game.bottle_arcs.size(), Game.bottle_hints.size()]
				Game.reset()
				Game.load_game()
				print("BOTTLES save roundtrip=", [Game.bottles.size(), Game.bottle_arcs.size(), Game.bottle_hints.size()] == want, " ", [Game.bottles.size(), Game.bottle_arcs.size(), Game.bottle_hints.size()])
				# Save cũ không có khoá chai thư: nạp vẫn được, danh sách rỗng.
				var f := FileAccess.open(Game.save_path(), FileAccess.READ)
				var dd: Dictionary = JSON.parse_string(f.get_as_text())
				f.close()
				for k: String in ["bottles", "bottle_arcs", "bottle_hints"]:
					dd.erase(k)
				var f2 := FileAccess.open(Game.save_path(), FileAccess.WRITE)
				f2.store_string(JSON.stringify(dd))
				f2.close()
				Game.reset()
				Game.load_game()
				print("BOTTLES old save ok=", Game.bottles.is_empty() and Game.bottle_arcs.is_empty() and Game.bottle_hints.is_empty(), " gold=", Game.gold)
			print("BOTTLES DONE")
			get_tree().quit()
		"hunt":
			var hz0: Dictionary = Hunt.ZONES[0]
			# Thuyền Chài không chở được xuồng: bấm F chỉ báo lý do.
			player_ship.global_position = hz0["pos"]
			player_ship.anchored = true
			player_ship.speed = 0.0
			await _wait(0.6)
			_update_sail(0.016)
			var small := not Game.carries_boat(player_ship.spec)
			_interact()
			print("HUNT small ship refused=", small and not hunting() and not (hunt.call("blocked_zone") as Dictionary).is_empty() and (hunt.call("can_start") as Dictionary).is_empty())
			_test_hunt_ship()
			await _wait(0.8)
			_enter_sail()
			player_ship.global_position = hz0["pos"]
			player_ship.rotation.y = 0.0
			player_ship.anchored = true
			player_ship.speed = 0.0
			_prev_heading = 0.0
			await _wait(0.6)
			_update_sail(0.016)
			print("HUNT can_start ", not (hunt.call("can_start") as Dictionary).is_empty())
			_interact()
			print("HUNT intro ", hunt.get("state") == "intro", " hud hidden ", not hud.visible)
			await _wait(1.0)
			await _shot("intro_a")
			await _wait(0.9)
			await _shot("intro_b")
			await _wait(1.4)
			await _shot("intro_c")
			await _wait(1.2)
			await _shot("intro_d")
			await _wait(0.8)
			print("HUNT state ", hunt.get("state"), " active ", hunting(), " hud ", hud.visible)
			var hb: Node3D = hunt.get("boat")
			var bf := -hb.global_transform.basis.z
			var ray: BigFish = hunt.call("spawn_test_fish", "ray", hb.global_position + Vector3(bf.x, 0, bf.z).normalized() * 13.0 + Vector3(0, -0.9, 0))
			ray.set_process(false)
			hunt.set("_cam_yaw", hb.rotation.y + 0.1)
			await _wait(0.3)
			hunt.call("throw_at", ray.global_position)
			await _wait(0.22)
			await _shot("throw")
			await _wait(1.0)
			print("HUNT stuck ", ray.sticks.size() == 1, " hp ", snappedf(ray.hp, 0.1), "/", ray.max_hp)
			ray.set_process(true)
			await _wait(3.0)
			await _shot("stuck")
			print("HUNT lance follows ", ray.sticks.size() == 1 and (ray.sticks[0].node as Node3D).global_position.distance_to(ray.global_position) < ray.length)
			var res0: Dictionary = Game.res.duplicate()
			for i in 12:
				if not ray.alive:
					break
				ray.set_process(false)
				ray.global_position.y = -0.8
				hunt.set("_throw_t", 0.0)
				hunt.call("throw_at", ray.global_position)
				await _wait(1.15)
			ray.set_process(true)
			print("HUNT ray alive ", ray.alive, " res da ", res0.get("da", 0), "->", Game.res.get("da", 0), " dau ", res0.get("dau", 0), "->", Game.res.get("dau", 0))
			# Cá nổi lên, cảnh kéo cá, bảng chọn: chọn thôi thì về lại bánh lái.
			for i in 60:
				if hunt.state == "choice":
					break
				await _wait(0.5)
			print("HUNT choice ", hunt.state == "choice")
			hunt.scenes.choose("stop")
			await _wait(1.0)
			print("HUNT back at helm ", mode == Mode.SAIL, " active ", hunting())
			# Lượt 2: cá mập trắng húc vỡ xuồng.
			player_ship.speed = 0.0
			await _wait(0.3)
			hunt.call("start", hz0)
			await _wait(0.6)
			# Bỏ qua cảnh mở đầu bằng phím F.
			var skip := InputEventAction.new()
			skip.action = "interact"
			skip.pressed = true
			hunt.call("handle_input", skip)
			print("HUNT intro skipped ", hunt.get("state") == "hunting")
			await _wait(0.5)
			hb = hunt.get("boat")
			var sh: BigFish = hunt.call("spawn_test_fish", "white", hb.global_position + Vector3(22, -1.0, 0))
			sh._go("runup")
			var hp_b: int = hunt.get("boat_hp")
			for i in 50:
				if int(hunt.get("boat_hp")) < hp_b:
					break
				await _wait(0.3)
			print("HUNT natural ram ", int(hunt.get("boat_hp")) < hp_b)
			while int(hunt.get("boat_hp")) > 0 and str(hunt.get("state")) == "hunting":
				sh.rammed.emit(sh)
				await _wait(0.2)
			print("HUNT finale ", hunt.state == "finale")
			for i in 40:
				if not hunting():
					break
				await _wait(0.25)
			print("HUNT swim ", character.level == "swim", " active ", hunting(), " men ", hunt.swim.men.size())
		"whale":
			await _test_whale()
		"sanca":
			# AH7 - AH11: săn cá lớn (tools/sanca_test.gd, chia phần bằng GM_PART). In "SANCA OK".
			await (load("res://tools/sanca_test.gd") as Script).call("run", self)
		"perf3":
			player_ship.anchored = true
			player_ship.sail_level = 0
			await _wait(2.0)
			print("P3 base ", await _measure())
			var mods := get_tree().root.find_children("*", "SkeletonModifier3D", true, false)
			for m_v in mods:
				(m_v as SkeletonModifier3D).active = false
			print("P3 -modifiers(", mods.size(), ") ", await _measure())
			for m_v in mods:
				(m_v as SkeletonModifier3D).active = true
			var aps := get_tree().root.find_children("*", "AnimationPlayer", true, false)
			var on := 0
			for a_v in aps:
				if (a_v as AnimationPlayer).active:
					on += 1
				(a_v as AnimationPlayer).active = false
			print("P3 -anim(", aps.size(), " active ", on, ") ", await _measure())
			for c_v in crowds:
				(c_v as Node).process_mode = Node.PROCESS_MODE_DISABLED
				(c_v as Node3D).visible = false
			print("P3 -crowd ", await _measure())
			var labels := get_tree().root.find_children("*", "Label3D", true, false)
			for l_v in labels:
				(l_v as Node3D).visible = false
			print("P3 -label3d(", labels.size(), ") ", await _measure())
			var skels := get_tree().root.find_children("*", "Skeleton3D", true, false)
			print("P3 skeletons ", skels.size(), " particles ", get_tree().root.find_children("*", "GPUParticles3D", true, false).size(), " lights ", get_tree().root.find_children("*", "Light3D", true, false).size())
		"perf2":
			player_ship.anchored = true
			player_ship.sail_level = 0
			for i in 8:
				var ships_near := 0
				for e_v in enemies:
					if is_instance_valid(e_v) and (e_v as Ship).global_position.distance_to(player_ship.global_position) < 600.0:
						ships_near += 1
				print("T", i, " ", await _measure(), " enemies_near=", ships_near)
		"perf":
			# Đo FPS / draw call khi tắt lần lượt từng phần, để biết phần nào nặng.
			player_ship.anchored = true
			player_ship.sail_level = 0
			cam_yaw = player_ship.rotation.y + 0.6
			cam_pitch = 0.25
			await _wait(3.0)
			print("PERF base ", await _measure())
			# Tắt xử lý (không ẩn) từng nhóm để đo phần tốn CPU.
			var groups := {
				"crowds": crowds, "combatants": combatants.duplicate(), "dive_sites": dive_sites, "forts": forts,
				"enemies": enemies.duplicate(), "islands": islands,
			}
			for key2: String in groups:
				for n_v in groups[key2]:
					if is_instance_valid(n_v):
						(n_v as Node).process_mode = Node.PROCESS_MODE_DISABLED
				print("CPU -", key2, " ", await _measure())
				for n_v in groups[key2]:
					if is_instance_valid(n_v):
						(n_v as Node).process_mode = Node.PROCESS_MODE_INHERIT
			for mm_v in hud.find_children("*", "Control", true, false):
				if mm_v.get_script() == load("res://scripts/minimap.gd"):
					(mm_v as Node).process_mode = Node.PROCESS_MODE_DISABLED
			print("CPU -minimaps ", await _measure())
			for mm_v in hud.find_children("*", "Control", true, false):
				if mm_v.get_script() == load("res://scripts/minimap.gd"):
					(mm_v as Node).process_mode = Node.PROCESS_MODE_INHERIT
			hud.get("_overlay").visible = false
			print("CPU -overlay ", await _measure())
			hud.get("_overlay").visible = true
			hud.set_process(false)
			print("CPU -hud_process ", await _measure())
			hud.set_process(true)
			hud.visible = false
			print("CPU -hud_hidden ", await _measure())
			hud.visible = true
			for nd: Node in [hud, ambience, quests, daynight, weather, ocean]:
				if nd == null:
					continue
				nd.process_mode = Node.PROCESS_MODE_DISABLED
				print("CPU -", nd.name, " ", await _measure())
				nd.process_mode = Node.PROCESS_MODE_INHERIT
			# Đếm node hiển thị theo loại, theo đảo
			for isl_v in islands:
				var isl: Island = isl_v
				var cnt := {"mesh": 0, "mm": 0, "inst": 0, "light": 0, "part": 0}
				for n in isl.find_children("*", "", true, false):
					if n is MeshInstance3D and (n as MeshInstance3D).is_visible_in_tree():
						cnt["mesh"] += 1
					elif n is MultiMeshInstance3D and (n as Node3D).is_visible_in_tree():
						cnt["mm"] += 1
						cnt["inst"] += (n as MultiMeshInstance3D).multimesh.visible_instance_count if (n as MultiMeshInstance3D).multimesh.visible_instance_count >= 0 else (n as MultiMeshInstance3D).multimesh.instance_count
					elif n is Light3D and (n as Node3D).is_visible_in_tree():
						cnt["light"] += 1
					elif (n is GPUParticles3D or n is CPUParticles3D) and (n as Node3D).is_visible_in_tree():
						cnt["part"] += 1
				print("ISL ", isl.def["id"], " dist=", int(isl.position.distance_to(player_ship.global_position)), " ", cnt)
			var parts := {
				"islands": islands, "dive_sites": dive_sites, "forts": forts,
				"crowds": crowds, "enemies": enemies,
			}
			print("PERF base ", await _measure())
			for key: String in parts:
				var arr: Array = parts[key]
				for n_v in arr:
					if is_instance_valid(n_v):
						(n_v as Node3D).visible = false
				print("PERF -", key, " ", await _measure())
				for n_v in arr:
					if is_instance_valid(n_v):
						(n_v as Node3D).visible = true
			if weather != null:
				weather.process_mode = Node.PROCESS_MODE_DISABLED
				for c in weather.get_children():
					if c is Node3D:
						(c as Node3D).visible = false
				print("PERF -weather ", await _measure())
			var vp := get_viewport()
			print("PERF res ", vp.get_visible_rect().size, " window ", get_window().size)
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = 0.77
			print("PERF fsr0.77 ", await _measure())
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 1.0
			_sun.shadow_enabled = false
			print("PERF -shadow ", await _measure())
			_env.ssao_enabled = false
			_env.glow_enabled = false
			print("PERF -ssao-glow ", await _measure())
			ocean.visible = false
			print("PERF -ocean ", await _measure())
		"parkour":
			_test_ship()
			await _wait(0.5)
			var isl5: Island = islands[0]
			_do_land({"type": "port", "island": isl5})
			await _wait(0.8)
			var side5 := signf(player_ship.to_local(isl5.pier_end).x)
			print("DOCKED level=", character.level, " side=", side5)
			# Phải chờ cú nhảy xong hẳn: _test_vault nhả phím đi lúc kết thúc, chạy chồng là bước leo sau đứng yên.
			var leapt := [false]
			(func() -> void:
				await _test_vault(side5)
				leapt[0] = true).call()
			await _wait(0.45)
			await _shot("leap")
			await _wait(1.5)
			while not leapt[0]:
				await get_tree().physics_frame
			print("ON PIER ship=", character.ship != null, " level=", character.level, " y=", snappedf(character.global_position.y, 0.1), " island=", _here_island == isl5)
			await _shot("pier")
			# Từ cầu tàu chạy vào thân tàu, bám mạn trèo lên.
			var to_ship5 := (player_ship.global_position - character.global_position)
			to_ship5.y = 0.0
			to_ship5 = to_ship5.normalized()
			character.cam_yaw = atan2(-to_ship5.x, -to_ship5.z)
			Input.action_press("move_fwd")
			var hull5 := false
			for i in 80:
				await _wait(0.1)
				hull5 = hull5 or character.level == "hull" or character.level == "mantle"
				if character.level == "deck":
					break
			Input.action_release("move_fwd")
			print("BACK ABOARD hull_or_mantle=", hull5, " level=", character.level, " ship=", character.ship == player_ship)
			# Leo nhà trong thị trấn.
			await _test_climb_house(isl5)
		"quest":
			# Hợp đồng ám sát nhận ở quán rượu: tới đảo, hạ mục tiêu bằng đòn lén.
			var isl6: Island = islands[0]
			_do_land({"type": "port", "island": isl6})
			await _wait(0.3)
			var tav: Node3D = null
			for n6: Node3D in isl6.npcs:
				if str(n6.get("role")) == "tavern":
					tav = n6
			character.place(halls.inn.front_of(isl6) + Vector3(0, 0.1, 0), 0.0)
			await _wait(0.6)
			print("STORY ", quests.get("data")["story"], " active=", (quests.get("data")["active"] as Array).size())
			_update_foot()
			_interact()   # bước cốt truyện đầu: nói chuyện với chủ quán
			print("MODAL ", hud.modal)
			await _shot("story")
			while hud.modal == "dialogue":
				hud.advance_dialogue()
			await _wait(0.3)
			_update_foot()
			_interact()   # lần hai: bảng hợp đồng
			await _wait(0.4)
			print("MODAL ", hud.modal, " board=", (quests.get("data")["board"] as Array).size())
			await _shot("board")
			var qc: Dictionary = quests.call("make_contract", "assassinate", "dau_lau")
			quests.call("accept", qc)
			hud.close_modal()
			await _wait(0.3)
			await _shot("tracker")
			var gold0 := Game.gold
			var isl7: Island = await _test_land_wild()
			await _wait(0.8)
			var tgt: Fighter = null
			for f7: Variant in _island_fighters:
				if is_instance_valid(f7) and (f7 as Fighter).has_meta("quest_id"):
					tgt = f7
			print("TARGET ", tgt != null, " island=", isl7.def["id"])
			if tgt != null:
				# Đưa các lính khác ra xa để thử riêng đòn lén vào mục tiêu.
				for g7: Variant in _island_fighters:
					if is_instance_valid(g7) and g7 != tgt:
						(g7 as Fighter).position += Vector3(120, 0, 120)
				tgt.state = "idle"
				tgt.meter = 0.0
				var fd7 := tgt.facing_dir()
				var q7 := tgt.position - fd7 * 6.0
				character.place(Vector3(q7.x, terrain_height(q7) + 0.3, q7.z), atan2(-fd7.x, -fd7.z))
				character.cam_pitch = -0.35
				await _wait(0.8)
				await _shot("target")
				print("TARGET STATE ", tgt.state, " meter=", snappedf(tgt.meter, 0.01))
				tgt.state = "idle"
				tgt.meter = 0.0
				q7 = tgt.position - tgt.facing_dir() * 1.3
				character.place(Vector3(q7.x, terrain_height(q7) + 0.3, q7.z), atan2(-fd7.x, -fd7.z))
				character.crouching = true
				await _wait(0.3)
				_update_foot()
				_interact()
				await _wait(1.5)
				print("TARGET DEAD ", not tgt.alive, " gold +", Game.gold - gold0, " active=", (quests.get("data")["active"] as Array).size())
				await _shot("done")
			# Kho báu: nhận hợp đồng, tới chỗ đào.
			var qt: Dictionary = quests.call("make_contract", "treasure", "dau_lau")
			quests.call("accept", qt)
			var tp: Vector3 = quests.call("_v3", qt["pos"])
			character.place(tp + Vector3(1.5, 0.4, 0), 0.0)
			await _wait(0.6)
			_update_foot()
			print("TREASURE OPT ", _foot_opt.get("type", "none"))
			await _shot("treasure")
			_interact()
			print("TREASURE DONE ", not (quests.get("data")["active"] as Array).has(qt))
			quests.call("accept", quests.call("make_contract", "ship"))
			var jev := InputEventAction.new()
			jev.action = "journal"
			jev.pressed = true
			Input.parse_input_event(jev)
			await _wait(0.5)
			print("JOURNAL ", hud.modal)
			await _shot("journal")
			hud.close_modal()
			_do_board()
			var qs9: Dictionary = {}
			for a9: Dictionary in quests.get("data")["active"]:
				if str(a9["kind"]) == "ship":
					qs9 = a9
			var z9: Vector3 = quests.call("_v3", qs9["zone"])
			player_ship.global_position = z9 + Vector3(300, 0, 0)
			await _wait(2.5)
			var tship: Variant = (quests.get("_spawned") as Dictionary).get(str(qs9["id"]))
			print("QUEST SHIP ", is_instance_valid(tship))
			if is_instance_valid(tship):
				var gold9 := Game.gold
				(tship as Ship).take_damage(99999.0, (tship as Ship).global_position, player_ship)
				await _wait(0.5)
				print("SHIP QUEST DONE ", not (quests.get("data")["active"] as Array).has(qs9), " gold +", Game.gold - gold9)
		"night":
			daynight.call("set_hour", 22.0)
			player_ship.anchored = false
			player_ship.sail_level = 1
			await _wait(2.0)
			print("VISION ", vision_scale, " CLOCK ", daynight.call("clock_text"))
			await _shot("sea")
			var isl8: Island = islands[0]
			var tc8 := isl8.surface_point(isl8.town_center.x, isl8.town_center.y)
			_do_land({"type": "port", "island": isl8})
			character.place(tc8 + Vector3(0, 0.4, 0), atan2(isl8.port_dir.x, isl8.port_dir.y))
			character.cam_pitch = -0.15
			await _wait(1.0)
			await _shot("town")
			await _test_land_wild()
			if not _island_fighters.is_empty():
				var f8: Fighter = _island_fighters[0]
				character.place(f8.position + Vector3(9, 0.5, 6), atan2(9, 6))
				character.cam_pitch = -0.2
			await _wait(1.0)
			await _shot("camp")
			daynight.call("set_hour", 18.4)
			_do_board()
			await _wait(1.0)
			await _shot("sunset")
			daynight.call("set_hour", 6.0)
			await _wait(1.0)
			await _shot("dawn")
		"decks":
			_test_ship()
			await _wait(0.5)
			player_ship.global_position = Vector3(600, 0, -300)
			await _wait(0.5)
			_enter_deck(ShipLayout.gangway(player_ship.prof, 1.0), 0.0)
			character.enter_ship(player_ship, ShipLayout.hatch_pos(player_ship.prof) + Vector3(-1.4, 0, -2.0), "deck", PI + 0.4)
			character.cam_pitch = -0.5
			await _wait(0.8)
			await _shot("0_boong")
			await _test_decks()
			get_tree().quit()
		"gangway":
			_test_ship()
			await _wait(0.5)
			if float(player_ship.prof.F) < GANGWAY_MIN_F:
				# Tàu nhỏ không có thang mạn: kịch bản này phải chạy với tàu lớn (GM_SHIP=bao_tap …).
				print("GANGWAY SKIP tàu ", player_ship.prof.get("id", "?"), " quá nhỏ, đặt GM_SHIP=bao_tap")  # no-tr
				get_tree().quit()
				return
			_do_land({"type": "port", "island": islands[0]})
			await _wait(1.0)
			var side_g: float = _gangway.get("side", 0.0)
			print("GANGWAY ", "thả" if side_g != 0.0 else "không")  # no-tr
			var gz: float = (_gangway.top as Vector3).z
			character.enter_ship(player_ship, Vector3(side_g * (ShipLayout.deck_half_width(player_ship.prof, gz) - 0.3), ShipBuilder.deck_y(player_ship.prof, ShipLayout.t_of(player_ship.prof, gz)), gz), "deck", 0.0)
			await _wait(0.3)
			_update_foot()
			print("OPT ", _foot_opt.get("type", "none"))
			_interact()
			Input.action_press("move_back")
			await _wait(2.0)
			await _shot("leo")
			while character.level == "climb":
				await get_tree().physics_frame
			Input.action_release("move_back")
			await _wait(1.0)
			print("PIER ", character.level, " hp=", character.hp, "/", character.max_hp, " y=", snappedf(character.global_position.y, 0.1))
			character.cam_yaw = atan2(character.global_position.x - player_ship.global_position.x, character.global_position.z - player_ship.global_position.z)
			character.cam_pitch = 0.1
			await _wait(0.8)
			await _shot("cau_tau")
			_update_foot()
			print("OPT ", _foot_opt.get("type", "none"))
			_interact()
			Input.action_press("move_fwd")
			await get_tree().physics_frame
			while character.level == "climb":
				await get_tree().physics_frame
			Input.action_release("move_fwd")
			await _wait(0.5)
			print("BACK ", character.level, " ship=", character.ship == player_ship)
			get_tree().quit()
		"life":
			_test_ship()
			await _wait(0.5)
			var sl := player_ship
			sl.global_position = Vector3(600, 0, -300)
			daynight.call("set_hour", 20.5 if OS.get_environment("GM_NIGHT") != "" else 15.0)
			weather.call("set_state", "clear", true)
			Crew.hire(999, sl.crew_max)
			_spawn_player_crew(sl)
			print("SPOTS ", (sl.get_meta("spots") as Array).size())
			await _wait(25.0)
			var acts := {}
			var walking := 0
			for c_v in sl.crew:
				var fl: Fighter = c_v
				if not fl.spot.is_empty():
					if fl.route.is_empty():
						acts[str(fl.spot.act)] = int(acts.get(str(fl.spot.act), 0)) + 1
					else:
						walking += 1
			print("LIFE alarm=", sl.alarm, " doing=", acts, " walking=", walking, " snaps=", Fighter.route_snaps)
			var qz := ShipLayout.z_of(sl.prof, float(sl.prof.qs) + 0.02)
			_enter_deck(Vector3(1.5, ShipBuilder.deck_y(sl.prof, float(sl.prof.qs) + 0.03), qz + 0.6), 0.0)
			character.cam_yaw = 0.15
			character.cam_pitch = -0.55
			await _wait(1.0)
			await _shot("boong")
			var seated := 0
			var shown := {}
			for c_v in sl.crew:
				var fs: Fighter = c_v
				if fs.spot.has("seat") and fs.position.distance_to(fs.spot.seat) < 0.05:
					seated += 1
					var act: String = fs.spot.act
					var side_v := Vector3(sin(float(fs.spot.yaw)), 0, cos(float(fs.spot.yaw)))
					var at: Vector3 = (fs.spot.seat as Vector3) + side_v * -1.4 + Vector3(0, 0, 2.2)
					var clear := true
					for m: Dictionary in sl.mast_list:
						if absf(float(m.z) - at.z) < 2.0:
							clear = false
					if not shown.has(act) and clear:
						shown[act] = true
						character.enter_ship(sl, at, "hold", 0.0)
						var to: Vector3 = fs.position - at
						character.cam_yaw = atan2(-to.x, -to.z)
						character.cam_pitch = -0.3
						await _wait(0.8)
						await _shot(act)
			print("SEATED ", seated, " seats=", (sl.built.get("seats", []) as Array).size(), " shown=", shown.keys())
			_enter_sail()
			_force_alarm = true
			var ta := 0.0
			var manned := 0
			var need := 0
			while ta < 40.0:
				await _wait(0.5)
				ta += 0.5
				manned = 0
				need = 0
				for c_v in sl.crew:
					var fa: Fighter = c_v
					if str(fa.station.kind) == "gun":
						need += 1
						if fa.at_station():
							manned += 1
				if manned == need:
					break
			print("ALARM gunners ", manned, "/", need, " after ", ta, "s")
			get_tree().quit()
		"snipers":
			await _test_snipers()
			get_tree().quit()
		"muskets":
			_test_ship()
			await _wait(0.5)
			var sm := player_ship
			sm.global_position = Vector3(600, 0, -300)
			sm.rotation.y = 0.0
			Crew.hire(999, sm.crew_max)
			_spawn_player_crew(sm)
			_spawn_enemy(true, "pirate")
			var em: Ship = enemies[enemies.size() - 1]
			em.rotation.y = 0.0
			em.global_position = sm.global_position + Vector3(sm.half_beam + em.half_beam + 18.0, 0, 0)
			var ai_m: Node = em.get_meta("ai")
			ai_m.process_mode = Node.PROCESS_MODE_DISABLED
			em.sail_level = 0
			em.speed = 0.0
			_force_alarm = true
			await _wait(1.0)
			Fighter.musket_shots = 0
			var crew0 := Game.crew.size()
			var foe0 := em.crew.filter(func(c: Fighter) -> bool: return c.alive).size()
			_enter_deck(ShipLayout.gangway(sm.prof, -1.0), -PI * 0.5)
			character.hp = 99999.0
			character.max_hp = 99999.0
			await _wait(18.0)
			character.cam_yaw = -PI * 0.5
			character.cam_pitch = -0.25
			await _wait(0.5)
			if OS.get_environment("GM_SHOT") != "":
				print("FPS sung ", await _measure())
			await _shot("sung")
			var shooters := sm.crew.filter(func(c: Fighter) -> bool: return c.alive and c.shooter).size()
			print("HITS ", Fighter.musket_hits, " hurt_mine=", sm.crew.filter(func(c: Fighter) -> bool: return c.alive and c.hp < c.max_hp).size(), " hurt_foes=", em.crew.filter(func(c: Fighter) -> bool: return c.alive and c.hp < c.max_hp).size())
			print("MUSKET shots=", Fighter.musket_shots, " my_shooters=", shooters, " my_crew ", crew0, "->", Game.crew.size(),
				" foes ", foe0, "->", em.crew.filter(func(c: Fighter) -> bool: return c.alive).size(), " enemy_ship=", em.spec["id"])
			if is_instance_valid(em) and not em.sinking:
				em.hp = em.max_hp * 0.3
				_enter_sail()
				_start_boarding(em)
				await _wait(9.0)
				var invaders := 0
				for f_v in _boarding.get("foes", []):
					if is_instance_valid(f_v) and (f_v as Fighter).alive and (f_v as Fighter).ship == sm:
						invaders += 1
				var crossed := sm.crew.filter(func(c: Fighter) -> bool: return is_instance_valid(c) and c.alive and c.ship == em).size()
				var stay := sm.crew.filter(func(c: Fighter) -> bool: return is_instance_valid(c) and c.alive and c.shooter).size()
				print("BOARD jumped=", _invaded, " invaders_alive=", invaders, " my_crossed=", crossed, " my_shooters=", stay, " foes=", (_boarding.get("foes", []) as Array).size())
				if OS.get_environment("GM_SHOT") != "":
					print("FPS apman ", await _measure())
				await _shot("apman")
				await _wait(9.0)
				print("WAVE2 my_on_enemy=", sm.crew.filter(func(c: Fighter) -> bool: return is_instance_valid(c) and c.alive and c.ship == em).size(), " waiting=", sm.crew.filter(func(c: Fighter) -> bool: return is_instance_valid(c) and c.alive and c.has_meta("wave2")).size(), " jumped_enemy=", _invaded)
				if OS.get_environment("GM_SHOT") != "":
					print("FPS apman2 ", await _measure())
				await _shot("apman2")
				if not _boarding.is_empty():
					(_boarding["battle"] as BoardBattle).release_all()   # kiểm thử dọn trận nhanh
				for i in 200:
					if _boarding.is_empty():
						break
					for f_v in _boarding["foes"]:
						if is_instance_valid(f_v) and (f_v as Fighter).alive:
							(f_v as Fighter).hurt(500.0, null, "sword")
							break
					await _wait(0.1)
				await _wait(3.0)
				print("BOARD over=", _boarding.is_empty(), " mode_sail=", mode == Mode.SAIL, " crew=", Game.crew.size(), " visible=", sm.crew.filter(func(c: Fighter) -> bool: return is_instance_valid(c) and c.alive).size())
			get_tree().quit()
		"fire":
			_test_ship()
			await _wait(0.5)
			var sf := player_ship
			sf.global_position = Vector3(600, 0, -300)
			_force_alarm = true
			Crew.hire(999, sf.crew_max)
			_spawn_player_crew(sf)
			await _wait(1.0)
			var deck_at := Vector3(1.5, ShipLayout.floor_y(sf.prof, 1.5, ShipLayout.z_of(sf.prof, 0.33)), ShipLayout.z_of(sf.prof, 0.33))
			sf.add_hazard("fire", deck_at, 0)
			var lv: int = sf.prof.n
			var rr := ShipLayout.level_range(sf.prof, lv)
			sf.add_hazard("leak", Vector3(ShipLayout.hold_half_width(sf.prof, (rr.x + rr.y) * 0.5, lv) - 0.35, ShipLayout.level_y(sf.prof, lv), (rr.x + rr.y) * 0.5), lv)
			for room: Dictionary in ShipLayout.rooms(sf.prof):
				if str(room.kind) == "thuoc_sung":
					sf.add_hazard("fire", Vector3(0.8, ShipLayout.level_y(sf.prof, int(room.level)), (float(room.z0) + float(room.z1)) * 0.5), int(room.level), true)
			print("HAZARDS ", sf.hazards.size())
			_enter_deck(Vector3(-1.0, ShipLayout.floor_y(sf.prof, -1.0, deck_at.z + 5.0), deck_at.z + 5.0), 0.0)
			character.cam_pitch = -0.4
			await _wait(4.0)
			await _shot("chay")
			var t0 := 4.0
			while not sf.hazards.is_empty() and t0 < 60.0:
				await _wait(1.0)
				t0 += 1.0
			for h: Dictionary in sf.hazards:
				var gang := sf._hazard_workers(h)
				print("  LEFT ", h.type, " powder=", h.powder, " lv", h.level, " at ", h.pos, " work=", h.work, " gang=", gang.map(func(c: Fighter) -> String: return "%s r%d d%.1f lv%d" % [c.station.kind, c.route.size(), c.position.distance_to(h.pos), ShipLayout.deck_of(sf.prof, c.position)]))
			print("FIRE all handled=", sf.hazards.is_empty(), " after ", t0, "s hp=", int(sf.hp), "/", int(sf.max_hp), " crew=", Game.crew.size(), "/", sf.crew_max)
			get_tree().quit()
		"course":
			# Người lái tự đi một vòng qua mọi cảng (chạy --headless --fixed-fps 20 cho nhanh).
			_test_ship()
			await _wait(0.5)
			var sc := player_ship
			Crew.hire(999, sc.crew_max)
			on_crew_hired()
			var ports: Array = islands.filter(func(i: Island) -> bool: return i.has_port)
			var order: Array = ports.slice(1)
			order.append(ports[0])
			if OS.get_environment("GM_PORTS") != "":      # chỉ vài cảng: GM_PORTS=chu_sa,vanh_ngoc
				order = order.filter(func(i: Island) -> bool: return str(i.def["id"]) in OS.get_environment("GM_PORTS").split(","))
			if OS.get_environment("GM_SHOT") != "":
				order = [order[1]]
			var reached := 0
			for dest: Island in order:
				_enter_sail()
				var t0 := Time.get_ticks_msec()
				map_set_course(dest.pier_end, 20.0)
				var plan_ms := Time.get_ticks_msec() - t0
				var aim: Variant = course_goal
				if aim == null:
					print("COURSE no path to ", dest.def["id"])
					continue
				_enter_deck(ShipLayout.helm_pos(sc.prof) + Vector3(0.9, 0, 0.3), 0.0)
				var tc := 0.0
				var stuck := 0
				var near_fort := 1e9
				var hp_seen := sc.hp
				var from := sc.global_position
				if OS.get_environment("GM_SHOT") != "":
					await _wait(6.0)
					hud.toggle_map()
					await _wait(0.6)
					await _shot("haido")
					hud.close_modal()
				while course_goal != null and tc < 1500.0:
					for e_v in enemies.duplicate():
						if is_instance_valid(e_v):
							(e_v as Node).queue_free()
					enemies.clear()
					await _wait(0.5)
					tc += 0.5
					stuck = maxi(stuck, _stuck_n)
					if not is_instance_valid(sc) or sc.sinking:
						break
					for fo: Node3D in forts:
						if bool(fo.call("is_hostile")):
							near_fort = minf(near_fort, Vector2(sc.global_position.x - fo.global_position.x, sc.global_position.z - fo.global_position.z).length())
					if sc.hp < hp_seen - 1.0:
						print("COURSE hp ", int(hp_seen), "->", int(sc.hp), " at ", Vector2i(int(sc.global_position.x), int(sc.global_position.z)), " fort=", int(near_fort), " hazards=", sc.hazards.size())
						hp_seen = sc.hp
				if not is_instance_valid(sc) or sc.sinking:
					print("COURSE SUNK on way to ", dest.def["id"])
					break
				var miss := Vector2(sc.global_position.x - (aim as Vector3).x, sc.global_position.z - (aim as Vector3).z).length()
				if miss < 90.0:
					reached += 1
				await _wait(8.0)
				print("COURSE ", sc.spec["id"], " -> ", dest.def["id"], " dist=", int(from.distance_to(aim)), " time=", int(tc), "s miss=", int(miss), " stuck=", stuck, " plan_ms=", plan_ms, " landopt=", _compute_land_option().get("type", "-"))
				if miss >= 90.0:
					sc.global_transform = mooring_for(dest, sc)
				_land_island = dest
			print("COURSE reached ", reached, "/", order.size())
			get_tree().quit()
		"morale":
			_test_ship()
			await _wait(0.5)
			var smo := player_ship
			smo.global_position = Vector3(600, 0, -300)
			_force_alarm = true
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			Crew.hire(999, smo.crew_max)
			on_crew_hired()
			await _wait(25.0)
			var times: Array = []
			for m0: float in [90.0, 75.0, 10.0]:
				Game.morale = m0
				_update_morale(0.0)
				for g in smo.gun_side.size():
					smo.gun_loaded[0][g] = false
					smo.gun_side[g] = 0
					smo.gun_prog[g] = 0.0
				var tm := 0.0
				while (smo.gun_loaded[0] as Array).count(false) > 0 and tm < 60.0:
					await _wait(0.1)
					tm += 0.1
				times.append(snappedf(tm, 0.1))
			print("MORALE reload at 90/75/10 = ", times, " s")
			Game.morale = 75.0
			var victim: Fighter = smo.crew[smo.crew.size() - 1]
			var n0 := Game.crew.size()
			victim.hurt(999.0, null, "cannon")
			print("MORALE death ", n0, "->", Game.crew.size(), " morale=", snappedf(Game.morale, 0.1))
			var m1 := Game.morale
			smo.take_damage(smo.max_hp * 0.2, smo.global_position + Vector3(0, 30, 0), null)
			print("MORALE hull -20% ", snappedf(m1, 0.1), "->", snappedf(Game.morale, 0.1))
			smo.repair_full()
			Game.morale = 30.0
			smo.alarm = false
			for i in 10:
				_update_morale(1.0)
			print("MORALE calm 10s galley=", Crew.has_galley(smo.prof), " 30->", snappedf(Game.morale, 0.01))
			Game.res["rum"] = 0
			var m2 := Game.morale
			feast()
			var no_rum := is_equal_approx(m2, Game.morale)
			Game.res["rum"] = 50
			_force_alarm = false
			smo.alarm = false
			feast()
			print("MORALE feast no_rum_blocked=", no_rum, " rum 50->", Game.res["rum"], " morale->", snappedf(Game.morale, 0.1))
			Game.morale = 5.0
			_do_land({"type": "port", "island": islands[0]})
			print("MORALE dock -> ", Game.morale)
			# Tàu neo xa, người ở trên bờ: bảng cảng vẫn đủ tab; bảng mở từ buồng giam giữa biển chỉ có tù binh.
			smo.global_position = Vector3(600, 0, -300)
			open_crew_hire()
			var tabs: Array = []
			for id: String in hud._port._tab_buttons:
				if (hud._port._tab_buttons[id] as Button).visible:
					tabs.append(id)
			print("PORT ashore far ship tabs=", tabs, " tab=", hud._port._tab)
			hud.close_modal()
			hud.open_prisoners()
			tabs = []
			for id2: String in hud._port._tab_buttons:
				if (hud._port._tab_buttons[id2] as Button).visible:
					tabs.append(id2)
			print("PORT brig at sea tabs=", tabs)
			hud.close_modal()
			# Bếp có lời nhắc phát rượu.
			for room: Dictionary in ShipLayout.rooms(smo.prof):
				if str(room.kind) == "bep":
					var mid := Vector3(0.9, ShipLayout.level_y(smo.prof, int(room.level)), (float(room.z0) + float(room.z1)) * 0.5)
					_enter_deck(ShipLayout.helm_pos(smo.prof), 0.0)
					character.enter_ship(smo, mid, "hold", 0.0)
					_update_foot()
					print("GALLEY prompt=", _foot_opt.get("text", "-"))
			# Tàu thiếu người (không còn dự bị, không ai kéo buồm) vẫn dập được lửa.
			_enter_sail()
			Game.crew.resize(6)
			_spawn_player_crew(smo)
			smo.repair_full()
			await _wait(3.0)
			var deck_z := ShipLayout.z_of(smo.prof, 0.45)
			smo.add_hazard("fire", ShipLayout.off_hole(smo.prof, Vector3(1.5, ShipLayout.floor_y(smo.prof, 1.5, deck_z), deck_z)), 0)
			var tf := 0.0
			while not smo.hazards.is_empty() and tf < 90.0:
				await _wait(0.5)
				tf += 0.5
			print("SHORT CREW fire out=", smo.hazards.is_empty(), " after ", tf, "s kinds=", smo.crew.map(func(c: Fighter) -> String: return str(c.station.get("kind", ""))))
			# Đạn đang bay mà tàu bắn đã biến mất: vẫn trúng, không lỗi.
			var gunner_ship := Node3D.new()
			add_child(gunner_ship)
			var ball: Node3D = load("res://scripts/cannonball.gd").new()
			ball.shooter = gunner_ship
			ball.dmg = 20.0
			ball.vel = Vector3(0, -30.0, 0)
			add_child(ball)
			ball.global_position = smo.global_position + Vector3(0, smo.half_len + 12.0, 0)
			gunner_ship.free()
			var hp_ball := smo.hp
			await _wait(4.0)
			print("BALL freed shooter hit=", smo.hp < hp_ball, " gone=", not is_instance_valid(ball))
			smo.repair_full()
			# Kẻ bắn biến mất trước khi tàu mình chìm: vẫn phải xử lý chìm.
			var ghost := Node.new()
			add_child(ghost)
			smo.last_attacker = ghost
			ghost.free()
			smo.hp = 0.0
			smo._start_sinking()
			print("SINK freed attacker handled=", _dead and _dead_kind == "ship")
			await _wait(7.0)
			print("RESPAWN dead=", _dead, " ship=", is_instance_valid(player_ship) and not player_ship.sinking, " morale=", snappedf(Game.morale, 0.1))
			if OS.get_environment("GM_SHOT") != "":
				Game.morale = 34.0
				await _wait(1.5)
				await _shot("hud")
				hud.open_contracts("HỢP ĐỒNG  ·  thử", [], func(_q: Dictionary) -> void: pass)  # no-tr
				await _wait(0.5)
				await _shot("quanruou")
			get_tree().quit()
		"gfx":
			# Các góc máy cố định để so đồ hoạ trước / sau và đo FPS (chạy có cửa sổ, đặt GM_SHOT).
			_test_ship()
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			await _wait(0.5)
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			var wx_name := OS.get_environment("GM_WX")
			weather.call("set_state", wx_name if wx_name != "" else "clear", true)
			daynight.call("set_hour", 10.0)
			hud.visible = false
			var sg := player_ship
			sg.global_position = Vector3(600, 0, -300)
			sg.rotation.y = 0.6
			sg.anchored = false
			sg.sail_level = 2
			sg.sail_target = 2
			var cam_g := Camera3D.new()
			cam_g.far = 7000.0
			cam_g.near = 0.2
			cam_g.fov = 60.0
			add_child(cam_g)
			cam_g.current = true
			var ship_view := func(off: Vector3, aim: Vector3) -> void:
				cam_g.global_position = sg.global_position + sg.global_transform.basis * off
				cam_g.look_at(sg.global_position + sg.global_transform.basis * aim)
			await _wait(6.0)
			# Tàu đang chạy: nhìn từ trên cao phía sau xem vệt nước sau đuôi và sóng mũi.
			ship_view.call(Vector3(14.0, 26.0, sg.half_len + 40.0), Vector3(0, 0.0, sg.half_len * 0.2))
			await _wait(0.3)
			print("GFX vet speed=", snappedf(sg.speed, 0.1), " ", await _measure())
			ship_view.call(Vector3(14.0, 26.0, sg.half_len + 40.0), Vector3(0, 0.0, sg.half_len * 0.2))
			await _shot("vet")
			sg.anchored = true
			sg.speed = 0.0
			sg.sail_level = 2
			ship_view.call(Vector3(sg.half_beam + 34.0, 11.0, 30.0), Vector3(0, 7.0, -6.0))
			await _wait(1.5)
			print("GFX bien ", await _measure())
			await _shot("bien")
			ship_view.call(Vector3(sg.half_beam + 6.0, 2.2, 9.0), Vector3(0, 1.2, -1.0))
			await _wait(1.0)
			print("GFX man ", await _measure())
			await _shot("man")
			daynight.call("set_hour", 17.7)
			ship_view.call(Vector3(-sg.half_beam - 45.0, 6.0, 20.0), Vector3(0, 8.0, -20.0))
			await _wait(1.5)
			print("GFX chieu ", await _measure())
			await _shot("chieu")
			# Đêm: mặt biển dưới trăng (O4f: trước quá tối).
			daynight.call("set_hour", 22.0)
			await _wait(1.5)
			await _shot("dem")
			var mz: Vector3 = (daynight.get("moon") as Node3D).global_transform.basis.z
			var mflat := Vector3(mz.x, 0.0, mz.z).normalized()
			cam_g.global_position = sg.global_position - mflat * 60.0 + Vector3(0, 7.0, 0)
			cam_g.look_at(cam_g.global_position + mflat * 100.0 + Vector3(0, -12.0, 0))
			await _wait(0.8)
			await _shot("dem_trang")
			daynight.call("set_hour", 10.0)
			ship_view.call(Vector3(2.2, sg.prof.F + 2.4, sg.half_len * 0.35), Vector3(-0.6, sg.prof.F + 0.4, -sg.half_len * 0.4))
			await _wait(1.0)
			print("GFX boong ", await _measure())
			await _shot("boong")
			var isl_p: Island = islands[0]
			_do_land({"type": "port", "island": isl_p})
			cam_g.current = true
			var tc := isl_p.surface_point(isl_p.town_center.x, isl_p.town_center.y)
			var sea_dir := Vector3(isl_p.port_dir.x, 0, isl_p.port_dir.y)
			character.place(tc + sea_dir * 26.0 + Vector3(0, 0.4, 0), atan2(sea_dir.x, sea_dir.z))
			cam_g.global_position = tc + sea_dir * 34.0 + Vector3(0, 6.0, 0)
			cam_g.look_at(tc + Vector3(0, 1.5, 0))
			await _wait(2.0)
			print("GFX pho ", await _measure())
			await _shot("pho")
			# Chỗ cỏ trên đảo hoang: dò từ tâm ra tới điểm cao 5..14 m.
			var isl_w: Island = islands[4]
			var spot := Vector3.ZERO
			for i in 400:
				var q := isl_w.position + Vector3(cos(i * 0.9), 0, sin(i * 0.9)) * (isl_w.rim(i * 0.9) * (0.75 - 0.6 * i / 400.0))
				var hq := terrain_height(q)
				if hq > 6.0 and hq < 16.0 and absf(terrain_height(q + Vector3(6, 0, 0)) - hq) < 1.0 and absf(terrain_height(q + Vector3(0, 0, 6)) - hq) < 1.0:
					spot = Vector3(q.x, hq, q.z)
					break
			character.place(spot + Vector3(0, 0.5, 0), 0.0)
			cam_g.global_position = spot + Vector3(0, 2.2, 4.5)
			cam_g.look_at(spot + Vector3(0, 0.8, -6.0))
			await _wait(3.0)
			print("GFX dao ", await _measure(), " spot=", spot)
			await _shot("dao")
			# Bờ biển nhìn chéo từ trên cao: nước nông trong, ngả ngọc, bọt sóng vỗ.
			cam_g.global_position = spot + Vector3(0, 26.0, -14.0)
			cam_g.look_at(spot + Vector3(0, 0.0, -70.0))
			await _wait(1.0)
			await _shot("bo")
			# Đảo hoang nhìn từ ngoài biển ~300 m (O4g: cây cối dày / thưa).
			var od := Vector3(cos(0.7), 0, sin(0.7))
			cam_g.global_position = isl_w.position + od * (isl_w.extent(Vector2(od.x, od.z)) + 140.0) + Vector3(0, 14.0, 0)
			cam_g.look_at(isl_w.position + Vector3(0, 14.0, 0))
			await _wait(1.5)
			print("GFX dao_xa ", await _measure())
			await _shot("dao_xa")
			print("GFX window ", get_window().size, " quality=", Settings.quality)
			get_tree().quit()
		"handling":
			# Đo cảm giác lái giữa biển trống (chạy --headless --fixed-fps 30).
			_test_ship()
			await _wait(0.5)
			var sh9 := player_ship
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			Crew.hire(999, sh9.crew_max)
			on_crew_hired()
			sh9.global_position = Vector3(600, 0, -1200)
			sh9.rotation.y = 0.0
			_enter_sail()
			sh9.anchored = false
			sh9.sail_level = 2
			var step := 1.0 / 30.0
			var t9 := 0.0
			while sh9.speed < sh9.max_speed() * 0.9 and t9 < 90.0:
				await _wait(step)
				t9 += step
			var t_acc := t9
			var h_start := sh9.rotation.y
			var turned := 0.0
			var last := sh9.rotation.y
			var slip := 0.0
			Input.action_press("move_right")
			t9 = 0.0
			var t_first := -1.0
			while turned < PI * 0.5 and t9 < 90.0:
				await _wait(step)
				t9 += step
				turned += absf(wrapf(sh9.rotation.y - last, -PI, PI))
				last = sh9.rotation.y
				if t_first < 0.0 and turned > deg_to_rad(5.0):
					t_first = t9
				if sh9.velocity.length() > 1.0:
					slip = maxf(slip, absf(rad_to_deg(sh9.forward().signed_angle_to(sh9.velocity.normalized(), Vector3.UP))))
			Input.action_release("move_right")
			var t_turn := t9
			var over := 0.0
			for i in 360:
				await _wait(step)
				over += absf(wrapf(sh9.rotation.y - last, -PI, PI))
				last = sh9.rotation.y
			sh9.sail_level = 0
			var from := sh9.global_position
			t9 = 0.0
			while sh9.speed > 1.0 and t9 < 120.0:
				await _wait(step)
				t9 += step
			print("HANDLING ", sh9.spec["id"], " acc90=", snappedf(t_acc, 0.1), "s turn5deg=", snappedf(t_first, 0.1), "s turn90=", snappedf(t_turn, 0.1), "s after_release=", int(rad_to_deg(over)), "deg slip=", int(slip), "deg coast=", int(from.distance_to(sh9.global_position)), "m/", int(t9), "s")
			get_tree().quit()
		"ai_sail":
			# Tàu địch đi quanh biển 4 phút (người chơi neo xa, rồi lại gần để địch giao chiến).
			_test_ship()
			await _wait(0.5)
			player_ship.global_position = Vector3(600, 0, -300)
			while enemies.size() < 8:
				_spawn_enemy(false)
			var stuck_t := {}
			var stuck_n := 0
			var flips := 0
			var last_r := {}
			var samples := 0
			var hp0 := player_ship.hp
			var shots := 0
			player_ship.hp = 1e9
			for i in 2400:
				if i == 1200:
					var k := 0
					for e_v in enemies:
						if is_instance_valid(e_v) and (e_v as Ship).faction == "pirate" and k < 3:
							(e_v as Ship).global_position = player_ship.global_position + Vector3(260.0 * cos(k * 2.0), 0, 260.0 * sin(k * 2.0))
							k += 1
				await _wait(0.1)
				for e_v2 in enemies:
					if not is_instance_valid(e_v2) or (e_v2 as Ship).sinking:
						continue
					var e: Ship = e_v2
					var id := e.get_instance_id()
					samples += 1
					if e.sail_level > 0 and absf(e.speed) < 1.0 and not e.boarded:
						stuck_t[id] = float(stuck_t.get(id, 0.0)) + 0.1
						if is_equal_approx(snappedf(float(stuck_t[id]), 0.1), 8.0):
							stuck_n += 1
					else:
						stuck_t[id] = 0.0
					if absf(e.rudder) > 0.6 and signf(e.rudder) != signf(float(last_r.get(id, e.rudder))):
						flips += 1
					if absf(e.rudder) > 0.6:
						last_r[id] = e.rudder
			print("AI stuck_over_8s=", stuck_n, " hard_rudder_flips_per_ship_min=", snappedf(flips / maxf(1.0, samples / 600.0), 0.01), " player_hit_damage=", int(1e9 - player_ship.hp))
			get_tree().quit()
		"helm":
			_test_ship()
			await _wait(0.5)
			await _test_helm()
			get_tree().quit()
		"helm_cam":
			_test_ship()
			await _wait(0.5)
			var sc9 := player_ship
			sc9.global_position = Vector3(600, 0, -300)
			_enter_sail()
			for key: String in ["move_fwd", "move_fwd", "move_fwd", "move_back", "move_back", "move_back", "move_back", "move_fwd", "move_fwd"]:
				_sail_step(1 if key == "move_fwd" else -1)
				await _wait(2.4)
				print("CAM ", "W" if key == "move_fwd" else "S", " -> sail=", sc9.sail_target, " wide=", cam_wide, " fov=", snappedf(ship_cam.fov, 0.1), " dist=", snappedf(ship_cam.global_position.distance_to(sc9.global_position), 0.1))
				if cam_wide == 1:
					await _shot("rong")
				elif key == "move_fwd" and sc9.sail_target == 2:
					await _shot("thuong")
			get_tree().quit()
		"arms":
			# Mọi món vũ khí: chém / bắn một tên đứng yên, đo sát thương; chụp dáng ngắm trong game.
			_test_ship()
			await _wait(0.5)
			Game.arms_owned = Weapons.MELEE_ORDER + Weapons.GUN_ORDER
			var sa := player_ship
			sa.global_position = Vector3(600, 0, -300)
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			_enter_deck(ShipLayout.helm_pos(sa.prof) + Vector3(0, 0, -4.0), 0.0)
			await _wait(1.0)
			var spawn_dummy := func(off: Vector3) -> Fighter:
				var d := Fighter.spawn(self, sa.visual, character.local + off, "enemy", "pirate", sa)
				d.hp = 9999.0
				d.max_hp = 9999.0
				d.process_mode = Node.PROCESS_MODE_DISABLED
				return d
			for id: String in Weapons.MELEE_ORDER:
				equip_weapon(id)
				var fwd := Vector3(sin(character.yaw), 0, cos(character.yaw))
				var res: Array = []
				for dist: float in [1.5, 2.15, 2.75]:
					var d: Fighter = spawn_dummy.call(fwd * dist)
					await _wait(0.2)
					character.attack()
					await _wait(1.5)
					res.append(int(9999.0 - d.hp))
					combatants.erase(d)
					d.queue_free()
					await _wait(0.2)
				print("ARMS ", id, " dmg at 1.5/2.15/2.75 m = ", res)
			for id2: String in Weapons.GUN_ORDER:
				equip_weapon(id2)
				var out: Array = []
				for dist2: float in [6.0, 18.0, 60.0]:
					character.reload_t = 0.0
					character._barrel = 0
					var from := character.camera.global_position
					var dir := -character.camera.global_transform.basis.z
					var d2 := Fighter.spawn(self, self, from + dir * dist2 - Vector3(0, 1.05, 0), "enemy", "pirate")
					d2.hp = 9999.0
					d2.max_hp = 9999.0
					d2.process_mode = Node.PROCESS_MODE_DISABLED
					Input.action_press("aim")
					await _wait(0.6)
					from = character.camera.global_position
					dir = -character.camera.global_transform.basis.z
					d2.global_position = from + dir * dist2 - Vector3(0, 1.05, 0)
					character.shoot()
					await _wait(0.15)
					out.append(int(9999.0 - d2.hp))
					if dist2 == 6.0 and OS.get_environment("GM_SHOT") != "":
						character.reload_t = 0.0
						combatants.erase(d2)
						d2.visible = false
						character.cam_yaw += 0.0
						await _wait(0.6)
						await _shot(id2)
					Input.action_release("aim")
					combatants.erase(d2)
					d2.queue_free()
					await _wait(0.6)
				print("ARMS ", id2, " dmg at 6/18/60 m = ", out, " reload=", character.reload_full, " muzzle_ok=", character.human.muzzle_position().distance_to(character.global_position) < 2.5)
			# AQ6: phím 1 / 2 chỉ rút / cất món đang mang, không nhảy sang món khác.
			equip_weapon("sung_ngan")
			equip_weapon("kiem_cong")
			await _wait(1.0)
			draw_weapon(true)
			await _wait(1.2)
			var h2 := character.human.armed_now()
			draw_weapon(false)
			await _wait(1.6)
			var h1 := character.human.armed_now()
			print("ARMS keys gun_drawn=", h2, " blade_drawn=", h1, " kept=", Game.gun == "sung_ngan" and Game.melee == "kiem_cong", " ", "OK" if h2 == "pistol" and h1 == "sword" and Game.gun == "sung_ngan" and Game.melee == "kiem_cong" else "FAIL")
			character.toggle_blade()
			var kinds := {}
			for c_v in sa.crew:
				if is_instance_valid(c_v):
					kinds[(c_v as Fighter).human.melee_id] = int(kinds.get((c_v as Fighter).human.melee_id, 0)) + 1
			print("ARMS crew blades ", kinds)
			hud._port.open(0, "Cảng Bình Minh", "arms")  # no-tr
			hud.modal = "port"
			await _wait(0.5)
			await _shot("shop")
			hud.close_modal()
			# Dáng ngắm ở bãi trống trên bờ, nhìn từ sau lưng.
			if OS.get_environment("GM_SHOT") != "":
				var isl_a: Island = islands[0]
				_do_land({"type": "port", "island": isl_a})
				var tc_a := isl_a.surface_point(isl_a.town_center.x, isl_a.town_center.y)
				var sea_a := Vector3(isl_a.port_dir.x, 0, isl_a.port_dir.y)
				character.place(tc_a + sea_a * 30.0 + Vector3(0, 0.5, 0), atan2(sea_a.x, sea_a.z))
				for id3: String in Weapons.GUN_ORDER:
					equip_weapon(id3)
					character.reload_t = 0.0
					Input.action_press("aim")
					await _wait(1.2)
					await _shot("bo_" + id3)
					Input.action_release("aim")
					await _wait(0.5)
				equip_weapon("riu")
				character.attack()
				await _wait(0.4)
				await _shot("bo_riu")
			get_tree().quit()
		"playtest":
			# R2: robot chơi thử dài theo lộ trình (tools/playtest.gd, không đóng vào app). Robot gắn vào gốc cây cảnh
			# để sống qua lần nạp lại cảnh (thử lưu / nạp như mở lại game); cảnh mới chỉ báo cho robot rồi trả quyền.
			var pt: Node = Engine.get_meta("playtest_bot") if Engine.has_meta("playtest_bot") else null
			if pt != null and is_instance_valid(pt):
				pt.call("attach", self)
				return
			pt = (load("res://tools/playtest.gd") as Script).new()
			Engine.set_meta("playtest_bot", pt)
			get_tree().root.add_child.call_deferred(pt)
			pt.call_deferred("run", self)
			return   # robot tự thoát game khi xong
		"soak":
			# Robot chơi thử (tools/soak.gd, không đóng vào app).
			var bot: Node = (load("res://tools/soak.gd") as Script).new()
			add_child(bot)
			bot.call_deferred("run", self)
			await bot.tree_exiting   # robot tự thoát game khi xong
		"hire":
			# Thuê người lúc tàu đang dở dang: thuê bao nhiêu phải thấy đủ bấy nhiêu.
			_test_ship()
			await _wait(0.5)
			var sh7 := player_ship
			for have: int in [0, 5, sh7.crew_max - 3]:
				Game.crew.clear()
				Crew.hire(have, sh7.crew_max)
				_spawn_player_crew(sh7)
				await _wait(0.3)
				Crew.hire(999, sh7.crew_max)
				on_crew_hired()
				await _wait(0.3)
				var seen := sh7.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.alive).size()
				var tops := sh7.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.alive and str(c.station.get("kind", "")) == "top").size()
				print("HIRE from ", have, " -> list=", Game.crew.size(), "/", sh7.crew_max, " visible=", seen, " on_tops=", tops)
			get_tree().quit()
		"rowback":
			# Xuồng săn ở nhiều chỗ quanh tàu rồi gọi về: lần nào cũng phải về được.
			_test_ship()
			_test_hunt_ship()
			await _wait(0.8)
			var z9: Dictionary = Hunt.ZONES[0]
			var times: Array = []
			var fails := 0
			for i in 16:
				_enter_sail()
				player_ship.global_position = Vector3(z9.pos.x, 0, z9.pos.z)
				player_ship.speed = 0.0
				player_ship.sail_level = 0
				player_ship.sail_target = 0
				await _wait(0.3)
				hunt.start(z9)
				await _wait(0.5)
				hunt._end_intro()
				var ang := TAU * i / 16.0
				var far := 8.0 if i % 2 == 0 else 45.0
				hunt.boat.global_position = player_ship.global_position + Vector3(cos(ang), 0, sin(ang)) * (player_ship.half_len + far)
				hunt._yaw = ang * 2.3
				hunt._speed = 3.0
				hunt.fish.map(func(f: Variant) -> void: if is_instance_valid(f): f.set_process(false); f.set_physics_process(false))
				hunt.return_to_ship()
				var t := 0.0
				while hunting() and t < 60.0:
					await _wait(0.25)
					t += 0.25
				if hunting():
					fails += 1
					var dock := player_ship.global_position + player_ship.right() * (player_ship.half_beam + 2.4)
					print("ROWBACK ship=", Vector2i(int(player_ship.global_position.x), int(player_ship.global_position.z)), " hp=", int(player_ship.hp), " dead=", _dead, " sinking=", player_ship.sinking, " foes=", enemies.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.global_position.distance_to(player_ship.global_position) < 600.0).size(), " zone=", Vector2i(int(z9.pos.x), int(z9.pos.z)), " hunt_active=", hunt.active)
					print("ROWBACK stuck trial=", i, " dist_to_dock=", snappedf(Vector2(dock.x - hunt.boat.global_position.x, dock.z - hunt.boat.global_position.z).length(), 0.1), " speed=", snappedf(hunt._speed, 0.1), " state=", hunt.state)
					hunt.go_home()
				times.append(int(t))
			print("ROWBACK fails=", fails, "/16 times=", times)
			# Tàu mẹ bị bắn chìm lúc đang trên xuồng.
			_enter_sail()
			player_ship.global_position = Vector3(z9.pos.x, 0, z9.pos.z)
			player_ship.speed = 0.0
			await _wait(0.3)
			hunt.start(z9)
			await _wait(3.0)
			player_ship.take_damage(999999.0, player_ship.global_position, null)
			await _wait(10.0)
			print("ROWBACK sunk_while_hunting: hunting=", hunting(), " dead=", _dead, " mode=", mode, " ship_cam=", ship_cam.current, " ship_ok=", is_instance_valid(player_ship) and not player_ship.sinking)
			# Được đón về và đi nhanh trong lúc đang săn.
			for way: String in ["rescue", "travel"]:
				_enter_sail()
				player_ship.global_position = Vector3(z9.pos.x, 0, z9.pos.z)
				player_ship.speed = 0.0
				await _wait(0.3)
				hunt.start(z9)
				await _wait(2.5)
				if way == "rescue":
					rescue_to_ship()
					await _wait(1.0)
					print("ROWBACK rescue: hunting=", hunting(), " mode=", mode)
				else:
					var at := player_ship.global_position
					Game.discovered.append(str(islands[0].def["id"]))
					fast_travel_to(islands[0])
					await _wait(2.0)
					print("ROWBACK travel blocked=", hunting() and player_ship.global_position.distance_to(at) < 5.0)
					hunt.abort()
			get_tree().quit()
		"combat":
			_test_ship()
			await _wait(0.5)
			var sc5 := player_ship
			print("CREW ", sc5.spec["id"], " max=", sc5.crew_max, " have=", Game.crew.size(), " visible=", sc5.crew.size(), " stations=", (sc5.get_meta("stations") as Array).size())
			var clear_foes := func() -> void:
				for e_v in enemies.duplicate():
					(e_v as Node).queue_free()
				enemies.clear()
			clear_foes.call()
			sc5.global_position = Vector3(600, 0, -1200)
			_enter_sail()
			await _wait(1.0)
			var loaded := func() -> int: return sc5.guns_ready(0).x
			var n0: int = loaded.call()
			_player_fire(0)
			await _wait(0.3)
			print("COMBAT peace fire blocked=", loaded.call() == n0, " in_combat=", in_combat)
			Sfx.shout_log.clear()
			toggle_combat()
			await _wait(0.3)
			print("COMBAT V -> ", in_combat, " alarm=", sc5.alarm, " shouts=", Sfx.shout_log)
			_player_fire(0)
			await _wait(0.6)
			print("COMBAT fire allowed=", loaded.call() < n0, " shouts=", Sfx.shout_log)
			if OS.get_environment("GM_SHOT") != "":
				await _shot("chiendau")
			toggle_combat()
			await _wait(0.6)
			print("COMBAT V off -> ", in_combat)
			_spawn_enemy(true, "merchant")
			(enemies.back() as Ship).global_position = sc5.global_position + Vector3(150, 0, 0)
			await _wait(1.2)
			print("COMBAT merchant 150m -> ", in_combat)
			clear_foes.call()
			_spawn_enemy(true, "pirate")
			var p9: Ship = enemies.back()
			p9.global_position = sc5.global_position + Vector3(430, 0, 0)
			p9.process_mode = Node.PROCESS_MODE_DISABLED
			await _wait(1.2)
			print("COMBAT pirate 430m -> ", in_combat)
			toggle_combat()
			await _wait(0.6)
			print("COMBAT try V with enemy near -> ", in_combat)
			p9.global_position = sc5.global_position + Vector3(520, 0, 0)
			await _wait(1.2)
			print("COMBAT pirate 520m (vùng đệm) -> ", in_combat)  # no-tr
			p9.global_position = sc5.global_position + Vector3(640, 0, 0)
			await _wait(1.2)
			print("COMBAT pirate 640m -> ", in_combat)
			Sfx.shout_log.clear()
			_sail_step(1)
			await _wait(2.2)
			_sail_step(1)
			await _wait(2.2)
			_sail_step(1)
			await _wait(2.2)
			_sail_step(-1)
			await _wait(2.2)
			_sail_step(-1)
			await _wait(2.2)
			_sail_step(-1)
			await _wait(2.2)
			print("SHOUT sails ", Sfx.shout_log)
			var voices := 0
			for key: String in ["sail_full", "sail_half", "sail_down", "anchor_up", "anchor_down", "fire_left", "fire_right", "fire_chase", "mortar", "combat_on", "combat_off", "boarding", "fire", "leak", "surrender", "sunk", "helm", "hit", "need_combat", "course", "arrive"]:
				if ResourceLoader.exists("res://audio/voice/%s.wav" % key):
					voices += 1
			print("VOICE files=", voices, "/21 bell=", ResourceLoader.exists("res://audio/combat_bell.wav"))
			get_tree().quit()
		"mates":
			_test_ship()
			await _wait(0.5)
			var sm9 := player_ship
			var base := Economy.apply_ship(Game.current_spec())
			var clear_e := func() -> void:
				for e_v in enemies.duplicate():
					(e_v as Node).queue_free()
				enemies.clear()
				general = null
			_general_t = 1e9
			clear_e.call()
			print("MATE start owned=", Game.mates.keys(), " active=", Game.mate, " on_ship=", mate_ready(), " sails+", snappedf(sm9.mate_sail, 0.001))
			sm9.global_position = Vector3(600, 0, -1200)
			_enter_sail()
			await _wait(1.0)
			var aside := mate_node.position.distance_to(ShipLayout.helm_pos(sm9.prof))
			_enter_deck(ShipLayout.helm_pos(sm9.prof) + Vector3(0, 0, -9.0), 0.0)
			for c_v in sm9.crew.duplicate():
				if is_instance_valid(c_v) and str((c_v as Fighter).station.get("kind", "")) == "helm":
					(c_v as Fighter).hurt(999.0, null, "sword")
			for c_v2 in sm9.crew:
				var f2: Fighter = c_v2
				if f2.alive and str(f2.station.get("kind", "")) == "helm":
					f2.process_mode = Node.PROCESS_MODE_DISABLED
					f2.station = {}
			await _wait(4.0)
			sm9.anchored = false
			sm9.sail_target = 2
			var h0 := 0.7
			sm9.rotation.y = h0
			_auto_heading = h0
			sm9.rotation.y = h0 + 0.6
			await _wait(14.0)
			print("MATE aside=", snappedf(aside, 0.1), " -> at_wheel=", snappedf(mate_node.position.distance_to(ShipLayout.helm_pos(sm9.prof)), 0.1), " steers_alone heading_err=", snappedf(absf(wrapf(sm9.rotation.y - h0, -PI, PI)), 0.02))
			if OS.get_environment("GM_SHOT") != "":
				character.local = ShipLayout.helm_pos(sm9.prof) + Vector3(1.6, 0, -2.4)
				character.position = character.local
				character.yaw = 0.0
				character.cam_yaw = PI * 0.92
				character.cam_pitch = -0.15
				await _wait(1.0)
				await _shot("pho")
			_enter_sail()
			Game.gold = 100000
			var cost := Mates.level_cost(Game.mate)
			var up := Mates.level_up(Game.mate)
			on_mate_changed()
			print("MATE level_up=", up, " cost=", cost, " lv=", Mates.level(Game.mate), " sails+", snappedf(sm9.mate_sail, 0.0001))
			var offers := Mates.tavern_offers(Game.day_count, 0)
			print("MATE tavern offers=", offers)
			Mates.add_shards("lao_kinh", 10)
			print("MATE unlock=", Mates.unlock_with_shards("lao_kinh"), " shards=", Mates.shards("lao_kinh"))
			Game.mate = "lao_kinh"
			on_mate_changed()
			print("MATE switch lao_kinh dmg ", base["dmg"], " -> ", snappedf(float(sm9.spec["dmg"]), 0.01), " on_ship=", mate_ready(), " name=", mate_node.display_name, " pitch=", Sfx.voice_pitch)
			Game.mates["hai_nguyet"] = {"lv": 10, "star": 5}
			Game.mate = "hai_nguyet"
			on_mate_changed()
			print("MATE max legend speed ", base["speed"], " -> ", snappedf(float(sm9.spec["speed"]), 0.01), " reload ", base["reload"], " -> ", snappedf(sm9.reload_time, 0.01))
			on_mate_changed()
			print("MATE applied twice speed=", snappedf(float(sm9.spec["speed"]), 0.01))
			Mates.add_shards("hai_nguyet", 10)
			print("MATE star at max=", Mates.star_up("hai_nguyet"))
			# Tàu tướng: đánh chìm được 4 mảnh, áp mạn chiếm được 10.
			var g1 := spawn_general("ho_loi")
			print("GENERAL spawned=", g1 != null, " name=", g1.display_name if g1 else "-", " hp=", int(g1.max_hp) if g1 else 0)
			g1.global_position = sm9.global_position + Vector3(150, 0, 0)
			await _wait(0.5)
			g1.take_damage(99999.0, g1.global_position, sm9)
			await _wait(1.0)
			print("GENERAL sunk shards ho_loi=", Mates.shards("ho_loi"))
			clear_e.call()
			var g2 := spawn_general("ho_loi")
			g2.global_position = sm9.global_position + sm9.right() * (sm9.half_beam + g2.half_beam + 10.0)
			await _wait(0.5)
			g2.hp = g2.max_hp * 0.3
			_start_boarding(g2)
			character.hp = 9999.0
			character.max_hp = 9999.0
			if not _boarding.is_empty():
				(_boarding["battle"] as BoardBattle).release_all()   # kiểm thử dọn trận nhanh
			var t5 := 0.0
			while not _boarding.is_empty() and t5 < 60.0:
				for f_v in _boarding.get("foes", []):
					if is_instance_valid(f_v) and (f_v as Fighter).alive:
						(f_v as Fighter).hurt(999.0, character, "sword")
						break
				await _wait(0.2)
				t5 += 0.2
			await _wait(2.0)
			print("GENERAL captured shards ho_loi=", Mates.shards("ho_loi"), " can_recruit=", not Mates.owned("ho_loi") and Mates.shards("ho_loi") >= Mates.UNLOCK_SHARDS)
			# Lưu / tải (chỉ khi được ghi save).
			if OS.get_environment("GM_NOSAVE") == "":
				Game.save_game()
				var before := [Game.mates.duplicate(true), Game.shards.duplicate(), Game.mate]
				Game.reset()
				Game.load_game()
				print("MATE save roundtrip=", Game.mates.size() == (before[0] as Dictionary).size() and Mates.shards("ho_loi") == int((before[1] as Dictionary).get("ho_loi", 0)) and Game.mate == before[2])
			if OS.get_environment("GM_SHOT") != "":
				clear_e.call()
				var g3 := spawn_general("diep_phong")
				g3.global_position = sm9.global_position + Vector3(500, 0, -300)
				_enter_sail()
				hud.toggle_map()
				await _wait(0.6)
				await _shot("haido")
				hud.close_modal()
				open_mates()
				hud._mates.ashore = true
				hud._mates._tab = "mine"
				hud._mates.refresh()
				await _wait(0.4)
				await _shot("bang")
				hud._mates._tab = "tavern"
				hud._mates.refresh()
				await _wait(0.4)
				await _shot("quan")
			get_tree().quit()
		"h1":
			_test_ship()
			await _wait(0.5)
			var sh := player_ship
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			_general_t = 1e9
			sh.global_position = Vector3(600, 0, -1200)
			sh.rotation.y = 0.0
			_enter_sail()
			_spawn_enemy(true, "pirate")
			var en: Ship = enemies.back()
			en.global_position = sh.global_position + Vector3(-220, 0, 0)
			en.process_mode = Node.PROCESS_MODE_DISABLED
			await _wait(1.0)
			var hp0 := sh.hp
			sh.take_damage(40.0, sh.global_position + Vector3(0, 30, 0), null)
			var open_dmg := hp0 - sh.hp
			Input.action_press("jump")
			await _wait(0.5)
			var hp1 := sh.hp
			sh.take_damage(40.0, sh.global_position + Vector3(0, 30, 0), null)
			var braced_dmg := hp1 - sh.hp
			var n0: int = sh.guns_ready(0).x
			_player_fire(0)
			await _wait(0.3)
			print("H1 brace dmg open=", snappedf(open_dmg, 0.1), " braced=", snappedf(braced_dmg, 0.1), " fire_blocked=", sh.guns_ready(0).x == n0, " shouts=", Sfx.shout_log.has("brace"))
			if OS.get_environment("GM_SHOT") != "":
				await _shot("nap")
			Input.action_release("jump")
			await _wait(0.4)
			print("H1 brace released=", not sh.bracing)
			cam_yaw = PI * 0.5
			Input.action_press("spy")
			await _wait(0.8)
			print("H1 spy target=", spy_target != null and spy_target == en, " fov=", snappedf(ship_cam.fov, 0.1), " text=", spy_text(spy_target).replace("\n", " | "))
			if OS.get_environment("GM_SHOT") != "":
				await _shot("ongnhom")
			Input.action_release("spy")
			await _wait(0.4)
			print("H1 spy off=", not spying, " fov=", snappedf(ship_cam.fov, 0.1))
			for kind: String in ["repair", "loot", "quiet", "esc"]:
				sh.hp = sh.max_hp * 0.3
				Game.notoriety = 2.0
				var g0 := Game.gold
				_plunder = {"reward": 1000, "faction": "navy" if kind == "quiet" else "pirate", "nation": "bach_hai" if kind == "quiet" else "", "tier": 1}
				hud.open_plunder()
				if kind == "repair" and OS.get_environment("GM_SHOT") != "":
					await _wait(0.4)
					await _shot("chienloipham")
				if kind == "esc":
					hud.close_modal()
					await _wait(0.4)
				else:
					plunder_choose(kind)
				print("H1 plunder ", kind, " hp=", snappedf(sh.hp / sh.max_hp, 0.01), " gold+", Game.gold - g0, " bach_hai=", Game.wanted_by("bach_hai"), " dong_lam=", Game.wanted_by("dong_lam"), " modal=", hud.modal)
			get_tree().quit()
		"h2":
			_test_ship()
			await _wait(0.5)
			var sh := player_ship
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			_general_t = 1e9
			sh.global_position = Vector3(600, 0, -1200)
			sh.rotation.y = 0.0
			_enter_sail()
			Game.upgrades.erase("phao")
			cycle_ammo()
			print("H2 locked ammo=", sh.ammo)
			Game.upgrades["phao"] = 1
			var got := {}
			for kind: String in ["round", "chain", "heavy"]:
				sh.ammo = kind
				_spawn_enemy(true, "pirate")
				var en: Ship = enemies.back()
				en.max_hp = 9000.0
				en.hp = 9000.0
				en.global_position = sh.global_position + sh.right() * 70.0
				en.rotation.y = sh.rotation.y
				# Đứng yên mà vẫn còn va chạm (tắt process_mode thì đạn bay xuyên).
				en.set_physics_process(false)
				(en.get_meta("ai") as Node).set_physics_process(false)
				_force_alarm = true
				_update_alarm()
				for i in sh.gun_side.size():
					sh.gun_loaded[1][i] = true
				await _wait(0.3)
				sh.fire(1, en.global_position, 0.0)
				await _wait(2.5)
				got[kind] = [int(9000.0 - en.hp), snappedf(en.slow_t, 0.1)]
				# Đạn nặng không tới được tàu ở xa.
				if kind == "heavy":
					en.global_position = sh.global_position + sh.right() * 320.0
					en.hp = 9000.0
					for i in sh.gun_side.size():
						sh.gun_loaded[1][i] = true
					sh.fire(1, en.global_position, 0.0)
					await _wait(5.0)
					got["heavy_far"] = int(9000.0 - en.hp)
				enemies.erase(en)
				en.queue_free()
				await _wait(0.3)
			print("H2 ammo [damage, slow] ", got)
			_spawn_enemy(true, "pirate")
			var e2: Ship = enemies.back()
			e2.global_position = sh.global_position - sh.forward() * (sh.half_len + 3.5 + e2.half_beam)
			e2.rotation.y = sh.rotation.y + PI * 0.5
			e2.process_mode = Node.PROCESS_MODE_DISABLED
			var eh := e2.hp
			var mh := sh.hp
			drop_barrel()
			var b0 := barrels
			if OS.get_environment("GM_SHOT") != "":
				cam_yaw = sh.rotation.y + PI
				cam_pitch = 0.4
				await _wait(0.8)
				await _shot("thung")
			await _wait(3.0)
			print("H2 barrel enemy hp -", int(eh - e2.hp), " own -", int(mh - sh.hp), " left=", b0, " later=", barrels)
			drop_barrel()
			drop_barrel()
			drop_barrel()
			drop_barrel()
			var empty := barrels
			await _wait(13.0)
			print("H2 barrels after spam=", empty, " recharged=", barrels)
			get_tree().quit()
		"fleet":
			_test_ship()
			await _wait(0.5)
			Game.fleet = []
			for i in 7:
				_plunder = {"reward": 100, "faction": "pirate", "tier": i % 5}
				plunder_choose("fleet")
			print("FLEET size=", Game.fleet.size(), "/", Fleet.MAX_SHIPS)
			Fleet.send(0, "trade")
			Fleet.send(1, "raid")
			Fleet.send(2, "scout")
			print("FLEET resend busy=", Fleet.send(0, "raid"))
			var g0 := Game.gold
			var sh0 := 0
			for v: Variant in Game.shards.values():
				sh0 += int(v)
			var rng := RandomNumberGenerator.new()
			rng.seed = 3
			var trade_s := float(Fleet.MISSIONS["trade"].minutes) * 60.0
			var news: Array = Fleet.tick(trade_s - 1.0, rng)
			var early := news.size()
			news = Fleet.tick(2.0, rng)
			print("FLEET at trade end (", int(trade_s / 60.0), "min) early=", early, " news=", news)
			news = Fleet.tick(float(Fleet.MISSIONS["raid"].minutes) * 60.0, rng)
			var sh1 := 0
			for v2: Variant in Game.shards.values():
				sh1 += int(v2)
			print("FLEET later news=", news, " gold+", Game.gold - g0, " shards+", sh1 - sh0, " ships=", Game.fleet.size())
			var lost := 0
			for n in 400:
				Game.fleet = [{"tier": 0, "mission": "raid", "left": 0.5}]
				Fleet.tick(1.0, rng)
				lost += 1 if Game.fleet.is_empty() else 0
			print("FLEET raid loss rate small ship=", snappedf(lost / 400.0, 0.01))
			var n1 := Game.fleet.size()
			Game.fleet = [{"tier": 3, "mission": "", "left": 0.0}, {"tier": 1, "mission": "trade", "left": 100.0}]
			var g1 := Game.gold
			Fleet.sell(1)
			Fleet.sell(0)
			print("FLEET sell busy kept=", Game.fleet.size() == 1, " gold+", Game.gold - g1)
			if OS.get_environment("GM_NOSAVE") == "":
				Game.fleet = [{"tier": 2, "mission": "raid", "left": 321.0}]
				Game.save_game()
				Game.reset()
				Game.load_game()
				print("FLEET save roundtrip=", Game.fleet.size() == 1 and int(Game.fleet[0].tier) == 2 and str(Game.fleet[0].mission) == "raid" and is_equal_approx(float(Game.fleet[0].left), 321.0))
			if OS.get_environment("GM_SHOT") != "":
				Game.fleet = [{"tier": 4, "mission": "", "left": 0.0}, {"tier": 2, "mission": "raid", "left": 421.0}]
				_do_land({"type": "port", "island": islands[0]})
				hud._port.open(0, "Cảng Bình Minh", "fleet")  # no-tr
				hud.modal = "port"
				await _wait(0.5)
				await _shot("hamdoi")
			get_tree().quit()
		"legends":
			_test_ship()
			await _wait(0.5)
			_general_t = 1e9
			var sh := player_ship
			for id: String in Legends.LIST:
				for e_v in enemies.duplicate():
					(e_v as Node).queue_free()
				enemies.clear()
				var lp := Legends.lair(id)
				_enter_sail()
				sh.global_position = lp + Vector3(0, 0, 700)
				sh.anchored = true
				for k in 60:      # trùm dựng dần nhiều khung (AP2)
					if bosses.get(id) != null:
						break
					await _wait(0.2)
				await _wait(0.5)
				var b: Ship = bosses.get(id)
				if b == null:
					print("LEGEND ", id, " did not appear; open_sea=", is_open_sea(lp, 200.0))
					continue
				print("LEGEND ", id, " appeared hp=", int(b.max_hp), " crew=", b.crew_count, " combat=", in_combat)
				b.global_position = sh.global_position + Vector3(240, 0, 0)
				b.tree_exiting.connect(func() -> void:
					if not Legends.beaten(id):
						print("LEGEND ", id, " GONE hp=", int(b.hp), " sinking=", b.sinking, " at=", b.global_position, " ground=", snappedf(terrain_height(b.global_position), 0.1), " player_d=", int(b.global_position.distance_to(sh.global_position)), " mode=", mode))
				var dealt := 0.0
				var start := b.global_position
				var t := 0.0
				var closest := 1e9
				var stuck := 0.0
				while t < 60.0:
					await _wait(0.5)
					t += 0.5
					# Giữ tàu mình sống, cộng dồn sát thương đã ăn.
					dealt += maxf(0.0, sh.max_hp - sh.hp)
					sh.repair_full()
					if not is_instance_valid(b):
						break
					closest = minf(closest, b.global_position.distance_to(sh.global_position))
					stuck = stuck + 0.5 if absf(b.speed) < 1.0 else 0.0
				if not is_instance_valid(b):
					continue
				print("LEGEND ", id, " 60s dmg_dealt=", int(dealt), " own_max=", int(sh.max_hp), " boss_hp=", int(b.hp), "/", int(b.max_hp), " closest=", int(closest), " stuck=", stuck, " hazards=", sh.hazards.size(), " moved=", int(start.distance_to(b.global_position)))
				if OS.get_environment("GM_SHOT") != "":
					cam_yaw = atan2(-(b.global_position.x - sh.global_position.x), -(b.global_position.z - sh.global_position.z))
					await _wait(0.5)
					await _shot(id)
				sh.repair_full()
				var g0 := Game.gold
				b.take_damage(999999.0, b.global_position, sh)
				await _wait(1.0)
				print("LEGEND ", id, " beaten=", Legends.beaten(id), " gold+", Game.gold - g0, " shards=", Mates.shards(str(Legends.LIST[id].mate)))
				sh.global_position = lp + Vector3(0, 0, 700)
				await _wait(1.5)
				print("LEGEND ", id, " stays dead=", not bosses.has(id))
			if OS.get_environment("GM_SHOT") != "":
				Game.legends = []
				_enter_sail()
				hud.toggle_map()
				await _wait(0.6)
				await _shot("haido")
			get_tree().quit()
		"treasure":
			await (load("res://tools/haido_test.gd") as Script).call("run", self, "kho")
		"home":
			_test_ship()
			await _wait(0.5)
			var isl := home_island()
			Game.home = {}
			Game.add_gold(200000)
			var hp0 := player_ship.max_hp
			var dmg0 := float(player_ship.spec["dmg"])
			player_ship.global_position = isl.position + Vector3(isl.home_out.x, 0, isl.home_out.y) * (isl.extent(isl.home_out) + 70.0)
			_enter_sail()
			player_ship.anchored = true
			await _wait(1.0)
			_do_land({"type": "beach", "island": isl, "point": isl.position + Vector3(isl.home_out.x, 0, isl.home_out.y) * (isl.extent(isl.home_out) - 20.0)})
			character.place(isl.home_desk + Vector3(isl.home_out.x, 0.6, isl.home_out.y) * 1.8, 0.0)
			await _wait(1.0)
			_update_foot()
			print("HOME desk prompt=", _foot_opt.get("text", "-"), " ground=", snappedf(isl.home_desk.y, 0.1), " camps=", isl.camps.size())
			# Camera quay mặt vào trong đảo (nhìn theo -Z sau khi xoay).
			var cam_look := atan2(isl.home_out.x, isl.home_out.y)
			if OS.get_environment("GM_SHOT") != "":
				character.cam_yaw = cam_look
				await _wait(0.6)
				await _shot("trong")
			player_ship.hp = player_ship.max_hp * 0.4
			_interact()
			await _wait(0.4)
			print("HOME modal=", hud.modal, " no-xuong hp=", snappedf(player_ship.hp / player_ship.max_hp, 0.01))
			var g0 := Game.gold
			var built := 0
			for bid: String in Home.ORDER:
				for k in 4:
					if Home.build(bid):
						built += 1
						on_home_built()
			print("HOME built=", built, " spent=", g0 - Game.gold, " levels=", Home.level("quan"), Home.level("xuong"), Home.level("lo"), Home.level("ben"))
			print("HOME ship hp x", snappedf(player_ship.max_hp / hp0, 0.001), " dmg x", snappedf(float(player_ship.spec["dmg"]) / dmg0, 0.001), " fleet cap=", Fleet.cap())
			Game.home["chest"] = 0.0
			Home.tick(60.0)
			var one := Home.chest()
			Home.tick(100000.0)
			var full := Home.chest()
			var g1 := Game.gold
			print("HOME chest 1min=", one, " full=", full, " collect=", Home.collect(), " gold+", Game.gold - g1, " after=", Home.chest())
			hud.close_modal()
			player_ship.hp = player_ship.max_hp * 0.4
			character.place(isl.home_desk + Vector3(isl.home_out.x, 0.6, isl.home_out.y) * 1.8, 0.0)
			await _wait(0.8)
			_update_foot()
			_interact()
			await _wait(0.4)
			print("HOME with-xuong hp=", snappedf(player_ship.hp / player_ship.max_hp, 0.01))
			if OS.get_environment("GM_SHOT") != "":
				await _shot("bang")
				hud.close_modal()
				character.place(isl.home_desk + Vector3(isl.home_out.x * 14.0, 0.6, isl.home_out.y * 14.0), cam_look)
				await _wait(1.0)
				await _shot("nha")
				_enter_sail()
				player_ship.global_position = isl.position + Vector3(isl.home_out.x, 0, isl.home_out.y) * (isl.extent(isl.home_out) + 130.0)
				cam_yaw = cam_look
				await _wait(1.0)
				await _shot("tubien")
			if OS.get_environment("GM_NOSAVE") == "":
				Game.save_game()
				Game.reset()
				Game.load_game()
				print("HOME save roundtrip=", Home.level("quan") == 3 and Home.level("ben") == 3)
			get_tree().quit()
		"storm2":
			# X11: giông làm tàu chúi ngửa, lắc, nhấp nhô theo sóng; tàu nhỏ mạnh hơn tàu lớn; có sóng đập.
			await _wait(0.5)
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			_general_t = 1e9
			_sea_t = 1e9
			var at := Vector3(600, 0, -1200)
			var res := {}
			var ok := true
			var wd: Vector2 = Waves.main_dir()
			var head := atan2(-wd.x, -wd.y)
			for wx: String in ["clear", "storm"]:
				weather.call("set_state", wx, true)
				for size: Array in [["nho", 0], ["lon", 8]]:
					for dir: Array in [["mui", 0.0], ["ngang", PI * 0.5]]:
						var t_sh := Ship.new()
						add_child(t_sh)
						t_sh.setup((Game.SHIPS[size[1]] as Dictionary).duplicate(), "player")
						t_sh.global_position = at + Vector3(300, 0, 0)
						t_sh.rotation.y = head + float(dir[1])
						await _wait(3.0)
						var mn := Vector3(9, 9, 9)
						var mx := Vector3(-9, -9, -9)
						var clear_min := 99.0
						for i in 400:
							t_sh.motion._next = 99.0     # đo riêng phần sóng thường, không tính cú đập
							await _wait(0.1)
							var v := Vector3(t_sh.visual.rotation.x, t_sh.visual.rotation.z, t_sh.visual.position.y)
							mn = mn.min(v)
							mx = mx.max(v)
							for lz: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
								for sx: float in [-1.0, 1.0]:
									var lp := Vector3(sx * t_sh.half_beam * (0.3 if absf(lz) > 0.8 else 1.0), float(t_sh.spec["freeboard"]), lz * t_sh.half_len)
									var wp := t_sh.visual.global_transform * lp
									clear_min = minf(clear_min, wp.y - Waves.height(wp.x, wp.z))
						var d := mx - mn
						var key := "%s_%s_%s" % [wx, size[0], dir[0]]
						res[key] = d
						print("STORM2 ", key, " pitch=", snappedf(rad_to_deg(d.x), 0.1), " roll=", snappedf(rad_to_deg(d.y), 0.1), " heave=", snappedf(d.z, 0.01), " deck_min=", snappedf(clear_min, 0.01))
						ok = ok and clear_min > 0.3
						# Một cú đập mỗi phía: đo cú chao lớn nhất.
						if wx == "storm":
							for side: Vector2 in [Vector2(1, 0), Vector2(0, 1)]:
								var r0 := t_sh.visual.rotation
								var peak := 0.0
								t_sh.motion._next = 99.0
								t_sh.motion.strike(t_sh, side, 1.0)
								for i in 30:
									t_sh.motion._next = 99.0
									await _wait(0.05)
									peak = maxf(peak, absf((t_sh.visual.rotation.z - r0.z) if side.x != 0.0 else (t_sh.visual.rotation.x - r0.x)))
								print("STORM2 ", key, " dap ", "man" if side.x != 0.0 else "mui", " chao=", snappedf(rad_to_deg(peak), 0.1))
						t_sh.queue_free()
						await _wait(0.2)
			# Bão lắc hơn trời quang, tàu nhỏ hơn tàu lớn, đầu sóng chúi ngửa hơn, ngang sóng lắc hơn.
			var sm: Vector3 = res["storm_nho_mui"]
			var sb: Vector3 = res["storm_nho_ngang"]
			var lm: Vector3 = res["storm_lon_mui"]
			var lb: Vector3 = res["storm_lon_ngang"]
			var checks := {
				"bao_hon_quang": sm.x > (res["clear_nho_mui"] as Vector3).x * 2.0 and sb.y > (res["clear_nho_ngang"] as Vector3).y * 2.0,
				"nho_hon_lon": sm.x > lm.x * 1.3 and sb.y > lb.y * 1.3,
				"mui_chui_ngang_lac": sm.x / sm.y > sb.x / sb.y and lm.x / lm.y > lb.x / lb.y,
			}
			print("STORM2 checks ", checks)
			for c: bool in checks.values():
				ok = ok and c
			# Y3: boong nghiêng 14° thì người đứng chỉ ngả chừng 7°, người đang chết nằm thì nằm theo sàn.
			var deck := Node3D.new()
			add_child(deck)
			deck.position = Vector3(0, 300, 0)
			deck.rotation.z = deg_to_rad(14.0)
			var lean: Array = []
			for an: String in [Human.A_IDLE, Human.A_DEATH]:
				var hm := Human.create("sailor", 3, 0)
				deck.add_child(hm)
				hm.play(an, 0.0)
				hm.keep_balance()
				lean.append(rad_to_deg((hm._model.global_basis.y.normalized()).angle_to(Vector3.UP)))
			var bal: bool = absf(lean[0] - 7.0) < 0.5 and absf(lean[1] - 14.0) < 0.5
			print("STORM2 thang_bang dung=", snappedf(lean[0], 0.1), " nam=", snappedf(lean[1], 0.1), " ", bal)   # no-tr
			ok = ok and bal
			deck.queue_free()
			# Đi trên boong giữa giông, ăn sóng đập: không lún, không lơ lửng, không văng khỏi lan can.
			Game.add_gold(999999)
			weather.call("set_state", "storm", true)
			for id: String in ["thuyen_chai", "long_vuong"]:
				shop_buy(id)
				var sh := player_ship
				sh.global_position = at
				sh.rotation.y = head
				sh.anchored = false
				_enter_deck(Vector3(0, ShipLayout.floor_y(sh.prof, 0.0, 1.0), 1.0))
				await _wait(3.0)
				var bad := 0
				var shook := 0.0
				var cam_roll := 0.0
				var hull_roll := 0.0
				var k0: int = sh.motion.knocked
				for i in 12:
					var side: Vector2 = [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)][i % 4]
					sh.motion._next = 99.0
					sh.motion.strike(sh, side, 1.2 if i % 3 == 0 else 0.9)
					shook = maxf(shook, FX.shake_amount())
					Input.action_press(["move_fwd", "move_left", "move_back", "move_right"][i % 4])
					await _wait(0.5)
					Input.action_release(["move_fwd", "move_left", "move_back", "move_right"][i % 4])
					for j in 25:
						await _wait(0.1)
						sh.motion._next = 99.0
						cam_roll = maxf(cam_roll, absf(character.camera.global_basis.x.y))
						hull_roll = maxf(hull_roll, absf(sh.visual.global_basis.x.y))
					var lp := character.local
					var off := lp.y - ShipLayout.floor_y(sh.prof, lp.x, lp.z)
					if character._on_floor and (absf(off) > 0.12 or absf(lp.x) > ShipLayout.deck_half_width(sh.prof, lp.z) + 0.05):
						bad += 1
						print("STORM2 lech ", id, " local=", lp, " off=", off)
				print("STORM2 boong ", id, " lech=", bad, " level=", character.level, " nga=", sh.motion.knocked - k0, " rung=", snappedf(shook, 0.01),
					" cam_roll=", snappedf(rad_to_deg(asin(cam_roll)), 0.1), " than_roll=", snappedf(rad_to_deg(asin(hull_roll)), 0.1), " dap=", sh.motion.strikes, " nguoi=", sh.crew.size())
				ok = ok and bad == 0 and character.level == "deck" and cam_roll < hull_roll * 0.6 + 0.02
				# Sóng đập tự đến theo nhịp.
				var s0: int = sh.motion.strikes
				sh.motion._next = 0.0
				await _wait(30.0)
				print("STORM2 tu_dap ", id, " ", sh.motion.strikes - s0, " lan/30s")
				ok = ok and sh.motion.strikes - s0 >= 1
				if OS.get_environment("GM_SHOT") != "":
					_enter_sail()
					sh.global_position = at
					sh.rotation.y = head + PI * 0.5
					cam_yaw = sh.rotation.y
					cam_pitch = 0.12
					await _wait(3.0)
					for i in 3:
						sh.motion._next = 99.0
						if i == 1:
							sh.motion.strike(sh, Vector2(1, 0), 1.2)
							await _wait(0.35)
						else:
							await _wait(1.7)
						await _shot("%s_tau%d" % [id, i])
					_enter_deck(Vector3(0, ShipLayout.floor_y(sh.prof, 0.0, 3.0), 3.0))
					await _wait(1.0)
					for i in 3:
						sh.motion._next = 99.0
						if i == 1:
							sh.motion.strike(sh, Vector2(-1, 0), 1.0)
							await _wait(0.35)
						else:
							await _wait(1.5)
						await _shot("%s_boong%d" % [id, i])
			weather.call("set_state", "clear", true)
			print("STORM2 ", "OK" if ok else "FAIL")
			get_tree().quit()
		"storm":
			_test_ship()
			await _wait(0.5)
			var sh := player_ship
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			_general_t = 1e9
			_sea_t = 1e9
			sh.global_position = Vector3(600, 0, -1200)
			sh.rotation.y = 0.0
			_enter_sail()
			sh.anchored = true
			weather.call("set_state", "storm", true)
			await _wait(1.0)
			var spout := spawn_spout(sh.global_position + Vector3(45, 0, 0))
			spout.velocity = Vector3.ZERO
			var p0 := sh.global_position
			var d0 := p0.distance_to(spout.global_position)
			await _wait(6.0)
			if OS.get_environment("GM_SHOT") != "":
				cam_yaw = -PI * 0.5
				cam_pitch = -0.08
				await _wait(0.6)
				await _shot("voirong")
			var d1 := sh.global_position.distance_to(spout.global_position)
			print("STORM spout pull ", int(d0), " -> ", int(d1), " combat=", in_combat)
			spout.velocity = Vector3.ZERO
			sh.global_position = Vector3(spout.global_position.x, 0, spout.global_position.z)
			var hp0 := sh.hp
			await _wait(5.0)
			print("STORM core 5s damage ", snappedf((hp0 - sh.hp) / sh.max_hp, 0.01), " combat=", in_combat)
			spout.queue_free()
			await _wait(0.3)
			var res := {}
			for case: Array in [["mui", Vector3(0, 0, 1), false], ["duoi", Vector3(0, 0, -1), false], ["ngang", Vector3(1, 0, 0), false], ["ngang_nap", Vector3(1, 0, 0), true]]:
				sh.repair_full()
				for hz: Dictionary in sh.hazards.duplicate():
					sh._remove_hazard(hz)
				sh.hazards.clear()
				sh.global_position = Vector3(600, 0, -1200)
				sh.rotation.y = 0.0
				sh.anchored = true
				var wv := spawn_wave(case[1])
				var t := 0.0
				var hp1 := sh.hp
				var shot := false
				while is_instance_valid(wv) and t < 18.0:
					if bool(case[2]):
						Input.action_press("jump")
					await _wait(0.1)
					t += 0.1
					if OS.get_environment("GM_SHOT") != "" and str(case[0]) == "ngang" and not shot and wv.travelled > 185.0:
						shot = true
						cam_yaw = PI * 0.5
						cam_pitch = -0.12
						await _wait(0.4)
						await _shot("songdoc")
					if is_instance_valid(wv) and wv.travelled > 300.0:
						break
				Input.action_release("jump")
				res[case[0]] = snappedf((hp1 - sh.hp) / sh.max_hp, 0.001)
				if is_instance_valid(wv):
					wv.queue_free()
				await _wait(0.3)
			print("STORM wave damage ", res, " combat=", in_combat, " shouts=", Sfx.shout_log.has("rogue"), Sfx.shout_log.has("spout"))
			# Tự xuất hiện khi giông, không xuất hiện khi trời quang.
			sh.repair_full()
			sh.global_position = Vector3(600, 0, -1200)
			var seen := 0
			_sea_t = 5.0
			for i in 300:
				await _wait(0.5)
				sh.repair_full()
				seen = maxi(seen, get_tree().get_nodes_in_group("sea_hazards").size())
			print("STORM natural seen=", seen, " next_in=", int(_sea_t))
			weather.call("set_state", "clear", true)
			await _wait(80.0)
			print("STORM clear leftover=", get_tree().get_nodes_in_group("sea_hazards").size())
			get_tree().quit()
		"gunner":
			# U7 / U8: rời bánh lái thì phó lái quay mạn đánh trả, địch không tha; thuyền trưởng tự nạp và bắn một khẩu.
			_test_ship()
			await _wait(0.5)
			var gsh := player_ship
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			_general_t = 1e9
			_sea_t = 1e9
			_spawn_t = 1e9
			gsh.global_position = Vector3(600, 0, -1200)
			gsh.rotation.y = 0.0
			gsh.anchored = false
			gsh.max_hp = 20000.0
			gsh.hp = 20000.0
			_spawn_enemy(true, "pirate")
			var foe: Ship = enemies.back()
			foe.max_hp = 20000.0
			foe.hp = 20000.0
			foe.global_position = gsh.global_position + gsh.forward() * 210.0
			_enter_sail()
			await _wait(0.5)
			_enter_deck(ShipLayout.helm_pos(gsh.prof) + Vector3(0.9, 0, 0.3), 0.0)
			var fails: Array = []
			var h0 := gsh.rotation.y
			var turned := 0.0
			var beam := 0.0
			var volleys := 0
			var last_ready := gsh.guns_ready(0).x + gsh.guns_ready(1).x
			var t_a := 0.0
			while t_a < 60.0:
				await _wait(0.5)
				t_a += 0.5
				var rd := gsh.guns_ready(0).x + gsh.guns_ready(1).x
				if rd < last_ready:
					volleys += 1
				last_ready = rd
				var to_f := (foe.global_position - gsh.global_position).normalized()
				beam = maxf(beam, absf(to_f.dot(gsh.right())))
				turned = maxf(turned, absf(wrapf(gsh.rotation.y - h0, -PI, PI)))
				if volleys >= 2 and foe.hp < 20000.0 and gsh.hp < 20000.0:
					break
			print("GUNNER mate t=", t_a, " turned=", snappedf(turned, 0.01), " beam=", snappedf(beam, 0.01), " volleys=", volleys, " foe -", int(20000.0 - foe.hp), " own -", int(20000.0 - gsh.hp), " combat=", in_combat)
			if turned < 0.3 or beam < 0.9:
				fails.append("tàu không quay mạn về phía địch")   # no-tr
			if volleys < 1 or foe.hp >= 20000.0:
				fails.append("pháo mình không bắn trúng địch")   # no-tr
			if gsh.hp >= 20000.0:
				fails.append("địch không bắn tiếp")   # no-tr
			# --- U8: đứng pháo ---
			_mate_hold_fire = true
			(foe.get_meta("ai") as Node).set_physics_process(false)
			foe.set_physics_process(false)
			gsh.anchored = true
			gsh.sail_level = 0
			gsh.sail_target = 0
			gsh.speed = 0.0
			gsh.yaw_rate = 0.0
			await _wait(3.0)
			print("GUNNER after fight broken=", gsh.gun_broken[1].count(true), " alive=", character.alive, " boarded=", gsh.boarded)
			gsh.repair_full()
			character.hp = character.max_hp
			var count := gsh.gun_side.size()
			var levels := {}
			for i in count:
				levels[_gun_level(1, i)] = i
			for lv: int in levels:
				var gi: int = levels[lv]
				var other := (gi + 1) % count
				var side := 1
				foe.global_position = gsh.global_position + gsh.right() * 110.0 + gsh.forward() * -_gun_muzzle(side, gi).z
				foe.hp = 20000.0
				var at := _gun_spot(side, gi, 2.45)
				# Quay mặt ra mạn như người thật đi tới khẩu pháo (facing_dir lấy theo hướng thân người).
				character.enter_ship(gsh, at, "deck" if lv == 0 else "hold", -PI * 0.5 * signf(_gun_muzzle(side, gi).x))
				await _wait(0.6)
				_update_foot()
				var opt := str(_foot_opt.get("type", "none"))
				var near := gun_near()
				_interact()
				await _wait(0.2)
				print("GUNNER gun lv=", lv, " i=", gi, " opt=", opt, " near=", near, " at=", gun_at, " blocked=", ui_blocked(), " level=", character.level, " pos=", character.local)
				if gun_at != Vector2i(side, gi):
					fails.append("không đứng được khẩu tầng %d" % lv)   # no-tr
					continue
				# Nạp: so với một khẩu cùng mạn không có thuyền trưởng.
				for j: int in [gi, other]:
					gsh.gun_loaded[side][j] = false
					gsh.gun_prog[j] = 0.0
					gsh.gun_side[j] = side
				var t_me := 0.0
				var t_other := 0.0
				var anim := ""
				var tt := 0.0
				while tt < 40.0 and (t_me == 0.0 or t_other == 0.0):
					await _wait(0.1)
					tt += 0.1
					if anim == "":
						anim = character.work_anim
						if anim != "" and OS.get_environment("GM_SHOT") != "":
							await _shot("nap%d" % lv)
					if t_me == 0.0 and gsh.gun_loaded[side][gi]:
						t_me = tt
					if t_other == 0.0 and gsh.gun_loaded[side][other]:
						t_other = tt
				var hands := gsh.gun_hands(gi)
				var full := gsh.reload_time / gsh.work_rate       # một tổ đủ hai người nạp mất chừng này
				print("GUNNER load me=", snappedf(t_me, 0.1), " other=", snappedf(t_other, 0.1), " full_team=", snappedf(full, 0.1), " hands=", hands, " anim=", anim)
				# Có tổ cùng nạp thì nhanh gấp đôi; chỉ một mình thì bằng cả một tổ.
				if t_me == 0.0 or t_me > full * (0.75 if hands >= 2 else 1.15) or anim == "":
					fails.append("nạp không nhanh hơn / không có động tác (tầng %d)" % lv)   # no-tr
				# Ngắm và bắn: đạn phải ra đúng miệng khẩu này.
				_force_alarm = true
				_update_alarm()
				var to := foe.global_position - gsh.global_position
				to.y = 0.0
				character.cam_yaw = atan2(-to.x, -to.z)
				await _wait(0.3)
				if OS.get_environment("GM_SHOT") != "":
					await _shot("ngam%d" % lv)
				var m_w := gsh.visual.to_global(_gun_muzzle(side, gi))
				var before := get_children()
				_foot_attack()
				await get_tree().physics_frame
				await get_tree().physics_frame
				var shot_d := 999.0
				var balls := 0
				for n: Node in get_children():
					if not before.has(n) and n.get_script() == Ship.Cannonball:
						balls += 1
						shot_d = minf(shot_d, (n as Node3D).global_position.distance_to(m_w))
				await _wait(2.5)
				print("GUNNER fire balls=", balls, " from_muzzle=", snappedf(shot_d, 0.1), " range=", int(_gun_range()), " foe -", int(20000.0 - foe.hp))
				if balls != 1 or shot_d > 6.0:
					fails.append("đạn không ra từ khẩu đang đứng (tầng %d)" % lv)   # no-tr
				if foe.hp >= 20000.0:
					fails.append("phát ngắm tay không trúng (tầng %d)" % lv)   # no-tr
				# Rời pháo: điều khiển lại bình thường.
				_interact()
				await _wait(0.4)
				# Thuỷ thủ đứng ngay sau lưng thì không lùi được (không đi xuyên người): thử cả hướng khác.
				var moved := 0.0
				for dir_i: String in ["move_back", "move_left", "move_right", "move_fwd"]:
					var p0 := character.local
					Input.action_press(dir_i)
					await _wait(0.5)
					Input.action_release(dir_i)
					moved = p0.distance_to(character.local)
					if moved >= 0.2:
						break
				print("GUNNER leave at=", gun_at, " blocked=", ui_blocked(), " visible=", character.human.visible, " anim='", character.work_anim, "' held=", gsh.held_gun, " moved=", snappedf(moved, 0.1), " cam=", character.camera.transform.basis.get_euler())
				if gun_at.x >= 0 or ui_blocked() or not character.human.visible or gsh.held_gun.x >= 0 or moved < 0.2 or character.camera.transform.basis.get_euler().length() > 0.1:   # tàu lắc thì camera nghiêng theo chút ít
					fails.append("rời pháo chưa trả lại điều khiển (tầng %d)" % lv)   # no-tr
			# Cầm lái trong lúc đang đứng pháo (kịch bản ép) thì tự rời; lái bình thường.
			man_gun(Vector2i(1, levels.values()[0]))
			await _wait(0.2)
			_enter_sail()
			await _wait(0.3)
			Input.action_press("move_left")
			await _wait(0.3)
			var rud := gsh.rudder
			Input.action_release("move_left")
			print("GUNNER helm at=", gun_at, " held=", gsh.held_gun, " rudder=", rud, " blocked=", ui_blocked())
			if gun_at.x >= 0 or gsh.held_gun.x >= 0 or rud == 0.0:
				fails.append("cầm lái lại chưa bình thường")   # no-tr
			print("GUNNER OK" if fails.is_empty() else "GUNNER FAIL %s" % [fails])
			get_tree().quit()
		"swivel":
			_test_ship()
			await _wait(0.5)
			var sh := player_ship
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			_general_t = 1e9
			_sea_t = 1e9
			sh.global_position = Vector3(600, 0, -1200)
			sh.rotation.y = 0.0
			sh.anchored = true
			print("SWIVEL count=", swivels.size())
			for i in swivels.size():
				var sw: Swivel = swivels[i]
				_enter_deck(sw.position + Vector3(-sw.side * 0.8, 0.05, 0), 0.0)
				await _wait(0.8)
				_update_foot()
				print("SWIVEL ", i, " near=", swivel_near(), " prompt=", _foot_opt.get("text", "-"), " pos=", sw.position)
			var s1: Swivel = swivels[1]
			_enter_deck(s1.position + Vector3(-s1.side * 0.8, 0.05, 0), 0.0)
			await _wait(0.8)
			_update_foot()
			_interact()
			await _wait(0.5)
			print("SWIVEL manned=", swivel_at, " blocked=", ui_blocked())
			_spawn_enemy(true, "pirate")
			var en: Ship = enemies.back()
			en.max_hp = 2000.0
			en.hp = 2000.0
			en.global_position = sh.global_position + sh.right() * s1.side * 45.0 + sh.forward() * -s1.position.z
			en.rotation.y = sh.rotation.y
			en.set_physics_process(false)
			(en.get_meta("ai") as Node).set_physics_process(false)
			await _wait(0.3)
			var to := en.global_position + Vector3(0, float(en.spec["freeboard"]), 0) - s1.muzzle()
			character.cam_yaw = atan2(-to.x, -to.z)
			character.cam_pitch = atan2(to.y, Vector2(to.x, to.z).length())
			in_combat = false
			combat_manual = false
			var hp0 := en.hp
			_update_alarm()
			var alive := func() -> int:
				return en.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.alive).size() if en.crew_spawned else en.crew_count
			var c0: int = alive.call()
			_force_alarm = true
			_update_alarm()
			await _wait(0.3)
			var f1 := swivel_fire()
			var f2 := swivel_fire()
			await _wait(0.5)
			print("SWIVEL fired=", f1, " while_reloading=", f2, " hull -", int(hp0 - en.hp), " crew ", c0, " -> ", alive.call(), " spawned=", en.crew_spawned)
			if OS.get_environment("GM_SHOT") != "":
				await _wait(4.8)
				swivel_fire()
				await _wait(0.12)
				await _shot("sung")
			await _wait(5.2)
			var before: int = alive.call()
			var shots := 0
			for n in 6:
				# Ngắm vào một người còn sống.
				for c_v in en.crew:
					if is_instance_valid(c_v) and c_v.alive:
						var aim: Vector3 = (c_v as Node3D).global_position + Vector3(0, 1.0, 0) - character.camera.global_position
						character.cam_yaw = atan2(-aim.x, -aim.z)
						character.cam_pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
						break
				await _wait(0.2)
				if swivel_fire():
					shots += 1
				await _wait(5.0)
			print("SWIVEL ", shots, " aimed shots, crew killed=", before - int(alive.call()), " left=", alive.call())
			# Quay quá cung thì bị chặn.
			var out := sh.right() * s1.side
			character.cam_yaw = atan2(out.x, out.z)
			await _wait(0.3)
			var now := _swivel_dir()
			print("SWIVEL arc ok=", now.dot(out) > cos(Swivel.ARC + 0.2))
			_interact()
			await _wait(0.4)
			print("SWIVEL left=", swivel_at, " blocked=", ui_blocked(), " visible=", character.human.visible)
			man_swivel(1)
			await _wait(0.3)
			_enter_sail()
			await _wait(0.3)
			print("SWIVEL forced off=", swivel_at, " visible=", character.human.visible)
			_enter_sail()
			await _wait(0.3)
			print("SWIVEL fire away from gun=", swivel_fire())
			get_tree().quit()
		"fps":
			# Bốn cảnh nặng; chạy -w --resolution 1920x1080 lúc máy rảnh, GM_SHIP=long_vuong.
			# Tắt vsync để thấy dư địa (không thì khoá 60).
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			_general_t = 1e9
			_sea_t = 1e9
			# Đủ quân như người chơi thật (Khang 70 người). Tới 0.57.0 đo với 12 người của save mới nên số áp mạn đẹp hơn thật.
			Crew.hire(999, player_ship.crew_max)
			on_crew_hired()
			var town: Island = islands[0]
			_do_land({"type": "port", "island": town})
			await _wait(8.0)
			print("FPSCENE town ", await _measure())
			await _fps_manor(town)
			if OS.get_environment("GM_PART") == "dinhthu":
				get_tree().quit()
				return
			_enter_sail()
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			var sh := player_ship
			sh.global_position = Vector3(600, 0, -1200)
			sh.rotation.y = 0.0
			sh.anchored = false
			var foe := spawn_boss("suong_ma")
			weather.call("set_state", "clear", true)
			foe.global_position = sh.global_position + Vector3(sh.half_beam + foe.half_beam + 6.0, 0, 0)
			foe.rotation.y = sh.rotation.y
			foe.hp = foe.max_hp * 0.3
			await _wait(1.0)
			_board_opt = _find_board_target()
			if _board_opt != null:
				_start_boarding(_board_opt)
			await _wait(6.0)
			print("FPSCENE boarding fighters=", combatants.size(), " ", await _measure())
			if OS.get_environment("GM_SHOT") != "":
				await _shot("apman")
			_end_boarding(false)
			enemies.erase(foe)
			foe.queue_free()
			bosses.clear()
			Game.legends = ["bach_cot", "lua_do", "suong_ma"]
			_enter_sail()
			sh.repair_full()
			sh.global_position = Vector3(600, 0, -1200)
			sh.anchored = true
			weather.call("set_state", "storm", true)
			await _wait(2.0)
			spawn_spout(sh.global_position + Vector3(60, 0, -40))
			spawn_wave(Vector3(1, 0, 0))
			await _wait(4.0)
			print("FPSCENE storm ", await _measure())
			weather.call("set_state", "clear", true)
			Game.home = {"quan": 3, "xuong": 3, "lo": 3, "ben": 3}
			var base := home_island()
			base.build_home()
			sh.global_position = base.position + Vector3(base.home_out.x, 0, base.home_out.y) * (base.extent(base.home_out) + 70.0)
			sh.anchored = true
			_do_land({"type": "beach", "island": base, "point": base.position + Vector3(base.home_out.x, 0, base.home_out.y) * (base.extent(base.home_out) - 20.0)})
			character.place(base.home_desk + Vector3(base.home_out.x * 14.0, 0.6, base.home_out.y * 14.0), atan2(base.home_out.x, base.home_out.y))
			await _wait(4.0)
			print("FPSCENE home ", await _measure())
			get_tree().quit()
		"duel":
			await (load("res://tools/duel_test.gd") as Script).call("run", self)
		"laitau":
			await (load("res://tools/laitau_test.gd") as Script).call("run", self)
		"nations":
			_test_ship()
			await _wait(0.5)
			_general_t = 1e9
			_sea_t = 1e9
			_spawn_t = 1e9
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			# Tỉ lệ loại tàu theo vùng.
			var mix := {}
			for isl: Island in islands:
				if Nations.PORT_NATION.has(str(isl.def["id"])):
					for k in 200:
						var r: Array = Nations.pick(isl.position + Vector3(900, 0, 0), islands, "")
						var key := "%s@%s" % [Nations.PORT_NATION[str(isl.def["id"])], r[0]]
						mix[key] = int(mix.get(key, 0)) + 1
						if r[1] != Nations.PORT_NATION[str(isl.def["id"])] and r[0] != "pirate":
							mix["foreign"] = int(mix.get("foreign", 0)) + 1
			print("NATIONS zone mix ", mix)
			var arena := Vector3.ZERO
			for k2 in 600:
				var cand := Vector3(randf_range(-4000, 4000), 0, randf_range(-4000, 4000))
				if cand.length() < 2800.0 and is_open_sea(cand + Vector3(1000, 0, 0), 900.0) and is_open_sea(cand, 200.0):
					arena = cand
					break
			var sh := player_ship
			sh.global_position = arena
			sh.anchored = true
			_enter_sail()
			await _wait(0.5)
			var pairs := [["navy", "dong_lam", "navy", "xich_thach", true], ["pirate", "ran_luc", "merchant", "bach_hai", true],
				["pirate", "dau_lau", "pirate", "ca_nham", true], ["pirate", "dau_lau", "pirate", "dau_lau", false],
				["navy", "bach_hai", "pirate", "ran_luc", true], ["navy", "dong_lam", "merchant", "xich_thach", true],
				["navy", "bach_hai", "merchant", "dong_lam", false]]
			# Từng cặp một, không có tàu nào khác, tàu mình đứng xa ngoài tầm nhìn của chúng.
			for i in (0 if OS.get_environment("GM_QUICK") != "" else pairs.size()):
				var pr: Array = pairs[i]
				for e_v in enemies.duplicate():
					if is_instance_valid(e_v):
						(e_v as Node).queue_free()
				enemies.clear()
				await _wait(0.3)
				var cen := arena + Vector3(1000, 0, 0)
				var a: Ship = _spawn_enemy(false, pr[0], cen, pr[1])
				var b: Ship = _spawn_enemy(false, pr[2], cen + Vector3(0, 0, 300), pr[3])
				if a == null or b == null:
					print("NATIONS pair ", i, " could not spawn")
					continue
				for x: Ship in [a, b]:
					x.max_hp *= 3.0
					x.hp = x.max_hp
				var b0 := b.global_position
				var t := 0.0
				var closest := 1e9
				while t < 90.0 and is_instance_valid(a) and is_instance_valid(b) and not a.sinking and not b.sinking:
					await _wait(1.0)
					t += 1.0
					if not is_instance_valid(a) or not is_instance_valid(b):
						break
					closest = minf(closest, a.global_position.distance_to(b.global_position))
				var da: float = 1.0 - a.hp / a.max_hp if is_instance_valid(a) else 1.0
				var db: float = 1.0 - b.hp / b.max_hp if is_instance_valid(b) else 1.0
				var moved := int((b.global_position - b0).length()) if is_instance_valid(b) else -1
				# Tàu buôn bỏ chạy thoát cũng là phản ứng đúng với kẻ thù.
				var fought: bool = da > 0.02 or db > 0.02 or (pr[2] == "merchant" and moved > 500 and bool(pr[4]))
				print("NATIONS ", pr[0], "@", pr[1], " vs ", pr[2], "@", pr[3], " dmg=", snappedf(da, 0.01), "/", snappedf(db, 0.01), " fought=", fought, " expected=", pr[4], " ok=", fought == bool(pr[4]), " closest=", int(closest), " b_moved=", moved, " t=", int(t))
			# Xác hàng: đánh chìm một tàu bằng tàu khác rồi vớt.
			var v1 := _spawn_enemy(false, "merchant", sh.global_position + Vector3(60, 0, 0), "dong_lam")
			var v2 := _spawn_enemy(false, "pirate", sh.global_position + Vector3(-300, 0, 0), "ca_nham")
			v1.take_damage(99999.0, v1.global_position, v2)
			await _wait(1.0)
			var fl := flotsam.size()
			var g0 := Game.gold
			var spots: Array = []
			for f: Dictionary in flotsam:
				if is_instance_valid(f.node):
					spots.append((f.node as Node3D).global_position)
			for at: Vector3 in spots:
				sh.global_position = Vector3(at.x, 0, at.z)
				await _wait(0.3)
			print("NATIONS flotsam spawned=", fl, " left=", flotsam.size(), " gold+", Game.gold - g0)
			if OS.get_environment("GM_SHOT") != "":
				for e_v in enemies.duplicate():
					(e_v as Node).queue_free()
				enemies.clear()
				sh.global_position = arena
				sh.rotation.y = 0.0
				if daynight != null:
					daynight.call("set_hour", 10.0)
				var row := [["navy", "dong_lam"], ["navy", "xich_thach"], ["navy", "bach_hai"], ["pirate", "dau_lau"], ["pirate", "ran_luc"], ["pirate", "ca_nham"]]
				for i in row.size():
					var e3 := _spawn_enemy(false, row[i][0], arena, row[i][1])
					e3.global_position = arena + Vector3(-190 + i * 76, 0, -230 - (i % 2) * 40)
					e3.rotation.y = PI * 0.5
					e3.set_physics_process(false)
					(e3.get_meta("ai") as Node).set_physics_process(false)
				cam_yaw = 0.0
				cam_pitch = 0.08
				cam_dist = 40.0
				await _wait(1.5)
				await _shot("hangtau")
				hud.toggle_map()
				await _wait(0.6)
				await _shot("haido")
				hud.toggle_map()
				var port: Island = islands[1]
				sh.global_position = port.pier_end + (port.pier_end - port.position).normalized() * 70.0
				sh.global_position.y = 0.0
				cam_yaw = atan2((port.pier_end - port.position).x, (port.pier_end - port.position).z)
				cam_pitch = 0.1
				await _wait(2.0)
				await _shot("cocang")
			get_tree().quit()
		"surrender":
			_test_ship()
			await _wait(0.5)
			var su := player_ship
			su.global_position = Vector3(600, 0, -300)
			Crew.hire(999, su.crew_max)
			while Game.crew.size() > su.crew_max - 6:
				Game.crew.pop_back()
			Game.prisoners = []
			_spawn_player_crew(su)
			_spawn_enemy(true, "pirate")
			var eu: Ship = enemies[enemies.size() - 1]
			eu.global_position = su.global_position + Vector3(su.half_beam + eu.half_beam + 20.0, 0, 0)
			await _wait(1.0)
			eu.hp = eu.max_hp * 0.3
			_start_boarding(eu)
			character.hp = 99999.0
			character.max_hp = 99999.0
			await _wait(1.0)
			var total: int = (_boarding.foes as Array).size()
			var before := Game.crew.size()
			var killed := 0
			if not _boarding.is_empty():
				(_boarding["battle"] as BoardBattle).release_all()   # kiểm thử dọn trận nhanh
			while not _boarding.is_empty() and not bool(_boarding["done"]):
				for f_v in _boarding["foes"]:
					if is_instance_valid(f_v) and (f_v as Fighter).alive:
						(f_v as Fighter).hurt(999.0, null, "sword")
						killed += 1
						break
				await _wait(0.15)
			print("SURRENDER foes=", total, " killed=", killed, " morale=", snappedf(eu.morale, 0.1), " crew ", before, "->", Game.crew.size(), "/", su.crew_max, " prisoners=", Game.prisoners.size(), "/", Crew.brig_cap(su))
			await _shot("dauhang")
			var t0 := 0.0
			while not _boarding.is_empty() and t0 < 10.0:
				await _wait(0.5)
				t0 += 0.5
			await _wait(0.5)
			print("AFTER boarding=", not _boarding.is_empty(), " cells=", (su.built.get("cells", []) as Array).size(), " prisoner_nodes=", (su.get_meta("prisoner_nodes", []) as Array).size())
			var cells: Array = su.built.get("cells", [])
			var c0: Dictionary = cells[0]
			_enter_deck(ShipLayout.helm_pos(su.prof), 0.0)
			var at: Vector3 = Vector3(0.0, (c0.pos as Vector3).y, (c0.pos as Vector3).z + 1.4)
			character.enter_ship(su, at, "hold", 0.0)
			var to: Vector3 = (c0.pos as Vector3) - at
			character.cam_yaw = atan2(-to.x, -to.z)
			character.cam_pitch = -0.25
			await _wait(1.0)
			_update_foot()
			print("BRIG opt=", _foot_opt.get("type", "none"))
			await _shot("giam")
			_interact()
			await _wait(0.5)
			await _shot("bang")
			print("PANEL modal=", hud.modal, " at_port=", at_port(), " market_tab_visible=", (hud._port._tab_buttons["market"] as Button).visible)
			hud.close_modal()
			var gold := Game.gold
			var held := Game.prisoners.size()
			prisoner_action("execute", held)
			print("EXECUTE ", held, " gold+", Game.gold - gold, " left=", Game.prisoners.size())
			get_tree().quit()
		"repair":
			# M4: máu thân dưới 40% thì thuỷ thủ lấy gỗ + sắt ở hầm đi vá, dừng đúng 40%; hết vật liệu thì ngừng.
			_test_ship()
			await _wait(0.5)
			var sr := player_ship
			for e_v in enemies.duplicate():      # tàu lạ đi ngang bắn vào thì máu thân không còn là do thợ vá
				(e_v as Node).queue_free()
			enemies.clear()
			_spawn_queue.clear()
			_general_t = 1e9
			_sea_t = 1e9
			_spawn_t = 1e9
			sr.global_position = Vector3(600, 0, -300)
			Crew.hire(999, sr.crew_max)
			_spawn_player_crew(sr)
			await _wait(1.0)
			Game.res["go"] = 20
			Game.res["sat"] = 20
			sr._last_hit = Vector3(sr.half_beam, 0.8, ShipLayout.z_of(sr.prof, 0.42))
			sr.hp = sr.max_hp * 0.3
			print("REPAIR start hp=", snappedf(sr.hp / sr.max_hp, 0.001), " go=", Game.res.go, " sat=", Game.res.sat)
			Engine.time_scale = 3.0
			var tr0 := 0.0
			var shot_done := false
			var hull_job: Dictionary = {}
			while tr0 < 150.0 and (sr.hp < sr.max_hp * ShipDamage.HULL_FLOOR - 0.001 or sr.repairs.has("hull")):
				await _wait(1.0)
				tr0 += 1.0
				if sr.repairs.has("hull"):
					hull_job = sr.repairs["hull"]
				if int(tr0) % 10 == 0 and not hull_job.is_empty():
					var gang := ShipDamage.workers(sr, hull_job)
					print("  t=", tr0, " hp=", snappedf(sr.hp / sr.max_hp, 0.001), " workers=", gang.size(), " working=", ShipDamage._working(sr, hull_job),
						" fetch=", hull_job.fetch, " at=", gang.map(func(c: Fighter) -> String: return "%s lv%d" % [c.station.kind, ShipLayout.deck_of(sr.prof, c.position)]))
				if not shot_done and not hull_job.is_empty() and ShipDamage._working(sr, hull_job) >= 2:
					shot_done = true
					Engine.time_scale = 1.0
					var hs: Vector3 = (hull_job.spots[0] as Array)[0]
					_enter_deck(Vector3(-hs.x * 0.3, ShipLayout.floor_y(sr.prof, -hs.x * 0.3, hs.z + 4.0), hs.z + 4.0), 0.0)
					character.cam_pitch = -0.35
					await _wait(1.5)
					await _shot("va_than")
					Engine.time_scale = 3.0
			var reached := sr.hp / sr.max_hp
			await _wait(10.0)
			var after := sr.hp / sr.max_hp
			var go_used := 20 - int(Game.res.go)
			var sat_used := 20 - int(Game.res.sat)
			print("REPAIR reached=", snappedf(reached, 0.0001), " after10s=", snappedf(after, 0.0001), " t=", tr0, "s patches=", sr.patches_used, " go_used=", go_used, " sat_used=", sat_used)
			var ok_hull := absf(reached - 0.4) < 0.002 and absf(after - 0.4) < 0.002 and go_used == sr.patches_used * ShipDamage.PATCH_GO and sat_used == sr.patches_used * ShipDamage.PATCH_SAT and sr.patches_used == 3
			# Đang báo động: vá chậm hơn.
			sr.hp = sr.max_hp * 0.3
			_force_alarm = true
			await _wait(25.0)
			var gain_alarm := sr.hp / sr.max_hp - 0.3
			_force_alarm = false
			sr.hp = sr.max_hp * 0.3
			await _wait(25.0)
			var gain_calm := sr.hp / sr.max_hp - 0.3
			print("REPAIR gain 25s alarm=", snappedf(gain_alarm, 0.001), " calm=", snappedf(gain_calm, 0.001))
			# Hết vật liệu: ngừng, máu đứng yên.
			Game.res["go"] = 1
			Game.res["sat"] = 0
			sr._hull_left = 0.0
			sr.hp = sr.max_hp * 0.25
			await _wait(15.0)
			var stuck := sr.hp / sr.max_hp
			print("REPAIR no-material hp=", snappedf(stuck, 0.001), " job=", sr.repairs.has("hull"), " warned=", sr._short.has("hull"))
			Engine.time_scale = 1.0
			if ok_hull and gain_alarm < gain_calm and gain_alarm > 0.0 and absf(stuck - 0.25) < 0.02 and not sr.repairs.has("hull"):
				print("REPAIR OK")
			get_tree().quit()
		"sailtear":
			# M5: đạn xích làm rách buồm, tàu chậm theo mức rách; thuỷ thủ vá bằng vải thì tốc độ hồi lại.
			_test_ship()
			await _wait(0.5)
			var st5 := player_ship
			# Không cho địch / sự kiện sinh ra: chạy x3 thời gian, máy bận thì tàu địch kịp tới đánh chìm tàu thử -> "previously freed".
			for e5 in enemies.duplicate():
				(e5 as Node).queue_free()
			enemies.clear()
			_spawn_t = 1e9
			_general_t = 1e9
			_sea_t = 1e9
			weather.call("set_state", "clear", true)
			st5.global_position = Vector3(600, 0, -300)
			Crew.hire(999, st5.crew_max)
			_spawn_player_crew(st5)
			await _wait(1.0)
			Game.res["vai"] = 0
			st5.anchored = false
			st5.sail_level = 2
			st5.rudder = 0.0
			Engine.time_scale = 3.0
			# Chạy thẳng tại chỗ: mỗi giây kéo tàu về điểm đầu (giữ nguyên tốc độ) cho khỏi đâm đảo / gặp địch.
			var home5 := st5.global_position
			var cruise := func(sec: float) -> void:
				for k5 in int(sec):
					await _wait(1.0)
					if is_instance_valid(st5):
						st5.global_position = home5
			await cruise.call(30.0)
			var v0 := st5.speed
			for k in 10:
				ShipDamage.sail_hit(st5, true)
			var tear := st5.sail_tear
			await cruise.call(30.0)
			var v1 := st5.speed
			print("SAILTEAR tear=", snappedf(tear, 0.01), " v0=", snappedf(v0, 0.01), " v1=", snappedf(v1, 0.01), " ratio=", snappedf(v1 / v0, 0.01), " want=", snappedf(ShipDamage.speed_factor(tear), 0.01), " warned=", st5._short.has("sail"))
			Engine.time_scale = 1.0
			hud.visible = true
			character.cam_pitch = 0.25
			await _wait(1.0)
			await _shot("buom_rach")
			Game.res["vai"] = 40
			Engine.time_scale = 3.0
			var t5 := 0.0
			while is_instance_valid(st5) and st5.sail_tear > 0.0 and t5 < 240.0:
				await cruise.call(1.0)
				t5 += 1.0
			if not is_instance_valid(st5):
				print("SAILTEAR FAIL tàu thử biến mất sau ", t5, "s")   # no-tr
				get_tree().quit()
				return
			var vai_used := 40 - int(Game.res.vai)
			await cruise.call(30.0)
			var v2 := st5.speed
			Engine.time_scale = 1.0
			var masts5 := maxi(1, int(st5.spec["masts"]))
			var steps := ceili(tear / ShipDamage.SAIL_STEP - 0.0001)
			print("SAILTEAR mended tear=", st5.sail_tear, " after ", t5, "s vai_used=", vai_used, " expect=", steps * masts5, " v2=", snappedf(v2, 0.01), " save=", Game.sail_tear)
			if absf(v1 / v0 - ShipDamage.speed_factor(tear)) < 0.04 and st5.sail_tear == 0.0 and absf(v2 - v0) < 0.1 and vai_used == steps * masts5:
				print("SAILTEAR OK")
			get_tree().quit()
		"aatau":
			# Giai đoạn AA (cấu trúc tàu): nắp pháo tầng dưới, pháo đuôi, xà mũi, miệng hầm để mở.
			_test_ship()
			await _wait(0.5)
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			_general_t = 1e9
			_sea_t = 1e9
			_spawn_t = 1e9
			var ash := player_ship
			UpgradeProps.mount(ash, 2, 0)
			ash.global_position = Vector3(600, 0, -1200)
			ash.rotation.y = 0.0
			ash.anchored = true
			daynight.call("set_hour", 13.0)
			weather.call("set_state", "clear", true)
			var afails: Array = []
			var aok := func(c: bool, what: String) -> void:
				print("AATAU ", "ok " if c else "FAIL ", what)
				if not c:
					afails.append(what)
			var ap := ash.prof
			var acam := Camera3D.new()
			acam.far = 20000.0
			add_child(acam)
			var asnap := func(tag: String, from: Vector3, look: Vector3, fov := 60.0) -> void:
				acam.fov = fov
				acam.global_position = ash.visual.to_global(from)
				acam.look_at(ash.visual.to_global(look))
				acam.current = true
				hud.visible = false
				await _wait(0.4)
				await cutscene._snap(tag)
				hud.visible = true
				character.camera.current = true
			var F: float = ap.F
			var L: float = ap.L
			var B: float = ap.B
			var bow := ShipBuilder.z_at(ap, 0.0, F + 1.0)
			var aft := ShipBuilder.z_at(ap, 1.0, F + 1.0)
			_enter_deck(ShipLayout.gangway(ap, -1.0) + Vector3(1.0, 0, 0), 0.0)
			await _wait(2.5)
			if ash.ports != null:
				aok.call(ash.ports.run == 0.0, "yen_thi_dong_nap")
				await asnap.call("port_dong", Vector3(B * 1.4, F * 0.8, -2.0), Vector3(0, F * 0.5, 0))
				_force_alarm = true
				await _wait(0.6)
				aok.call(ash.ports.run > 0.2 and ash.ports.run < 0.8 and not ash.can_fire(1), "dang_day_ra_chua_ban_duoc (%.2f)" % ash.ports.run)
				await _wait(1.4)
				aok.call(ash.ports.run == 1.0 and ash.can_fire(1), "day_ra_xong_ban_duoc")
				await asnap.call("port_mo", Vector3(B * 1.4, F * 0.8, -2.0), Vector3(0, F * 0.5, 0))
				_force_alarm = false
				await _wait(8.5)     # lần đòi bắn lúc đang đóng giữ nắp mở thêm GunPorts.WAKE giây
				aok.call(ash.ports.run == 0.0, "het_chien_thi_thu_vao (%.2f, alarm %s)" % [ash.ports.run, ash.alarm])
				_force_alarm = true
			# Mũi: nhìn ngang, từ trên boong, từ đầu mũi nhìn lại.
			ash.sail_level = 2
			ash.sail_target = 2
			ash._update_sails(100.0)
			await asnap.call("mui_ngang", Vector3(L * 0.75, F + 4.0, bow + 2.0), Vector3(0, F + 2.0, bow), 55.0)
			ash.sail_level = 0
			ash.sail_target = 0
			ash._update_sails(100.0)
			var hz: float = (ShipLayout.bowsprit(ap).out as Vector3).z
			await asnap.call("mui_boong", Vector3(1.9, F + 4.2, hz + 5.5), Vector3(0, F + 2.0, bow), 70.0)
			await asnap.call("mui_tren", Vector3(0.01, F + 14.0, bow + 5.0), Vector3(0, F, bow + 4.0), 60.0)
			# Đi bộ thật ra tới mũi (đi bên cạnh cột bitt và súng đuổi).
			var front_z := ShipLayout.z_of(ap, ShipLayout.deck_range(ap).x)
			var sx0 := ShipLayout.z_of(ap, 0.13)
			var queue: Array = [ShipLayout.free_near(ap, ash.obstacles, Vector3(1.0, ShipLayout.floor_y(ap, 1.0, sx0), sx0))]
			var seen9 := {}
			var best: float = (queue[0] as Vector3).z
			var head9 := 0
			while head9 < queue.size() and head9 < 4000:
				var cur: Vector3 = queue[head9]
				head9 += 1
				best = minf(best, cur.z)
				for d: Vector2 in [Vector2(0.12, 0), Vector2(-0.12, 0), Vector2(0, -0.12), Vector2(0, 0.12)]:
					var to := ShipLayout.walk(ap, ash.obstacles, ash.built.get("obstacles_hold", []), cur, d, true)
					var key := Vector2i(roundi(to.x / 0.12), roundi(to.z / 0.12))
					if to.z < sx0 and not seen9.has(key):
						seen9[key] = true
						queue.append(to)
			aok.call(best - front_z < 1.7, "di_toi_mui (con %.2f m)" % (best - front_z))
			# Bước lên xà mũi: giữ thăng bằng thì đi ra quá mũi được, nghiêng quá thì rơi xuống biển.
			var bsw := ShipLayout.bowsprit(ap)
			_enter_deck(ShipLayout.move_on_deck(ap, ash.obstacles, Vector3(0.55, F, (bsw.out as Vector3).z + 0.3), Vector2.ZERO), 0.0)
			await _wait(0.3)
			aok.call(str(_foot_opt.get("type", "")) == "sprit", "co_nhac_buoc_len_xa_mui (%s)" % str(_foot_opt.get("type", "")))
			character.start_sprit()
			character.cam_yaw = 0.0
			var tw9 := 0.0
			Input.action_press("move_fwd")
			while tw9 < 5.0 and character.level == "sprit":
				character.sprit_lean = clampf(character.sprit_lean, -0.6, 0.6)      # người chơi giữ thăng bằng
				await get_tree().physics_frame
				tw9 += get_physics_process_delta_time()
			Input.action_release("move_fwd")
			aok.call(character.level == "sprit" and character.local.z < float(bsw.front) - 0.8, "di_ra_qua_mui (con %.1f m qua song mui)" % (float(bsw.front) - character.local.z))
			character.sprit_lean = 0.7
			await asnap.call("xa_mui", Vector3(4.0, F + 4.0, float(bsw.front) + 2.0), character.local + Vector3(0, 0.8, 0), 55.0)
			character.sprit_lean = 1.2
			await _wait(4.0)
			aok.call(character.level == "swim", "nghieng_qua_thi_roi_xuong_bien (%s)" % character.level)
			character.set_active(false)
			_enter_sail()
			_enter_deck(ShipLayout.gangway(ap, -1.0) + Vector3(1.0, 0, 0), 0.0)
			await _wait(0.5)
			# Miệng hầm để mở.
			var hp0 := ShipLayout.hatch_pos(ap)
			var hdir := signf(float(ShipLayout.stairs(ap)[0].z_bot) - float(ShipLayout.stairs(ap)[0].z_top))
			await asnap.call("ham", hp0 + Vector3(-signf(hp0.x) * 1.6, 3.2, -hdir * 2.0), hp0 + Vector3(0, -0.4, hdir * 1.7), 62.0)
			# Đuôi.
			var sm: Array = ash.built.get("stern_muzzles", [])
			aok.call(sm.is_empty() == (L < ShipLayout.STERN_L), "co_phao_duoi_theo_co_tau (%d)" % sm.size())
			await asnap.call("duoi_ngoai", Vector3(B * 0.7, F + 4.0, aft + 9.0), Vector3(0, F + 1.0, aft - 2.0), 55.0)
			if not sm.is_empty():
				var mz: Vector3 = sm[0]
				await asnap.call("duoi_boong", Vector3(2.6, mz.y + 3.0, mz.z - 6.0), Vector3(-0.4, mz.y - 0.3, mz.z - 1.0), 65.0)
				var q := Vector3(0.0, 0.0, mz.z - 2.6)
				q.y = ShipLayout.floor_y(ap, 0.0, q.z)
				_enter_deck(q, 0.0)
				await _wait(0.5)
				_force_alarm = true
				await _wait(1.8)
				_update_foot()
				aok.call(str(_foot_opt.get("type", "")) == "stern", "nhac_dung_phao_duoi (%s)" % _foot_opt.get("text", ""))
				_interact()
				await _wait(0.6)
				aok.call(stern_at, "dung_phao_duoi")
				if OS.get_environment("GM_SHOT") != "":   # vẽ sau _update_stern, không để tay đòn camera ghi đè
					_update_stern()
					RenderingServer.force_draw()
					get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT").replace(".png", "_duoi_ngam.png"))
				_foot_attack()
				await _wait(0.12)
				var balls := get_children().filter(func(n: Node) -> bool: return n.get_script() == preload("res://scripts/cannonball.gd"))
				aok.call(not balls.is_empty() and ((balls[0] as Node3D).get("vel") as Vector3).dot(-ash.forward()) > 0.0, "dan_bay_ve_sau (%d)" % balls.size())
				await cutscene._snap("duoi_ban")
				_interact()
				aok.call(not stern_at and character.human.visible, "roi_phao")
				# Pháo thủ tự bắn kẻ đuổi theo khi thuyền trưởng không đứng pháo.
				_mate_hold_fire = false
				_spawn_enemy(true, "pirate")
				var foe2: Ship = enemies.back()
				foe2.max_hp = 20000.0
				foe2.hp = 20000.0
				(foe2.get_meta("ai") as Node).set_physics_process(false)
				foe2.set_physics_process(false)
				foe2.global_position = ash.global_position - ash.forward() * 130.0
				Crew.hire(999, ash.crew_max)
				_spawn_player_crew(ash)
				await _wait(1.0)
				ash.stern_reload = 0.0
				var t9 := 0.0
				while ash.stern_reload <= 0.0 and t9 < 20.0:
					foe2.global_position = ash.global_position - ash.forward() * 130.0
					await _wait(0.25)
					t9 += 0.25
				aok.call(ash.stern_reload > 0.0, "phao_thu_tu_ban_ke_duoi (%.1f s)" % t9)
				# Cầm lái nhìn về đuôi.
				_enter_sail()
				cam_yaw = atan2(ash.forward().x, ash.forward().z)
				cam_pitch = 0.25
				await _wait(0.6)
				aok.call(_camera_looks_aft(), "cam_lai_nhin_duoi")
				await cutscene._snap("duoi_cam_lai")
				ash.stern_reload = 0.0
				_fire_stern()
				aok.call(ash.stern_reload > 0.0, "cam_lai_ban_duoi")
			print("AATAU ", "OK" if afails.is_empty() else "FAIL " + str(afails))
			get_tree().quit()
		"gunbreak":
			# M6: pháo bị bắn hỏng thì không bắn, mạn đó ít phát hơn, có hình hỏng; thuỷ thủ sửa bằng sắt khi yên.
			_test_ship()
			await _wait(0.5)
			var sgb := player_ship
			sgb.global_position = Vector3(600, 0, -300)
			Crew.hire(999, sgb.crew_max)
			_spawn_player_crew(sgb)
			await _wait(1.0)
			var n6: int = sgb.gun_side.size()
			_force_alarm = true
			await _wait(2.0)      # pháo tầng dưới phải đẩy ra xong mới bắn được
			var shots_before := sgb.guns_ready(0).x
			sgb.fire(0)
			await _wait(0.6)
			# Đạn trúng sát khẩu 0 mạn trái (chắc chắn hỏng).
			var mz6: Vector3 = sgb.visual.global_transform * (sgb.built["muzzles_l"][0] as Vector3)
			sgb.hit_people(mz6 + sgb.visual.global_transform.basis.x * 0.3, 10.0, 1.0)
			var mmi6 := sgb.visual.get_node_or_null("Barrels") as MultiMeshInstance3D
			var bi6: int = sgb.built["barrels_l"][0]
			# Chạy không cửa sổ thì máy vẽ giả không đọc lại được vị trí trong MultiMesh: chỉ kiểm khi có cửa sổ.
			var headless := DisplayServer.get_name() == "headless"
			var moved: bool = headless or (mmi6 != null and mmi6.multimesh.get_instance_transform(bi6).origin.distance_to(ShipDamage._barrel_base(sgb, 0, 0).origin) > 0.3)
			var wreck := sgb.visual.get_node_or_null("Wreck0_0") != null
			var t6 := 0.0
			while sgb.guns_ready(0).y > 0 and sgb.guns_ready(0).x < sgb.guns_ready(0).y and t6 < 30.0:
				await _wait(0.5)
				t6 += 0.5
			var ready_after := sgb.guns_ready(0)
			await _wait(0.8)
			sgb.fire(0)
			var balls := sgb._pending.size()
			print("GUNBREAK n=", n6, " ready_before=", shots_before, " broken=", sgb.gun_broken[0][0], " ready_after=", ready_after, " volley=", balls, " barrel_moved=", moved, " wreck=", wreck, " save=", Game.guns_broken, " hud=", ShipDamage.status_text(sgb).replace("\n", " | "))
			# Tàu địch cũng hỏng pháo.
			_spawn_enemy(true)
			var eg6: Ship = enemies[enemies.size() - 1]
			eg6.global_position = sgb.global_position + Vector3(0, 0, 120)
			var en_before := eg6.guns_ready(1).y
			eg6.hit_people(eg6.visual.global_transform * (eg6.built["muzzles_r"][0] as Vector3), 10.0, 1.0)
			print("GUNBREAK enemy ok ", en_before, "->", eg6.guns_ready(1).y, " can_fire=", eg6.can_fire(1))
			eg6.queue_free()
			enemies.erase(eg6)
			# Ảnh: đứng trên boong nhìn khẩu hỏng.
			var g0: Vector3 = sgb.built["muzzles_l"][0]
			var lv6 := ShipLayout.deck_of(sgb.prof, g0 - Vector3(0, 0.5, 0))
			var stand := Vector3(g0.x + 3.6, 0.0, g0.z + 2.6)
			stand.y = ShipLayout.floor_y(sgb.prof, stand.x, stand.z) if lv6 == 0 else ShipLayout.level_y(sgb.prof, lv6)
			_enter_deck(stand, PI * 0.5 - 0.5)
			character.cam_pitch = -0.45
			await _wait(2.0)
			await _shot("phao_hong")
			# Đang báo động: không sửa.
			Game.res["sat"] = 10
			await _wait(8.0)
			var fixed_in_combat: bool = not sgb.gun_broken[0][0]
			_force_alarm = false
			Engine.time_scale = 3.0
			var t7 := 0.0
			while sgb.gun_broken[0][0] and t7 < 150.0:
				await _wait(1.0)
				t7 += 1.0
			Engine.time_scale = 1.0
			var sat_used6 := 10 - int(Game.res.sat)
			var back: bool = headless or mmi6.multimesh.get_instance_transform(bi6).origin.distance_to(ShipDamage._barrel_base(sgb, 0, 0).origin) < 0.01
			_force_alarm = true
			await _wait(0.5)
			t6 = 0.0
			while sgb.guns_ready(0).x < n6 and t6 < 30.0:
				await _wait(0.5)
				t6 += 0.5
			await _wait(0.8)
			sgb.fire(0)
			var balls2 := sgb._pending.size()
			print("GUNBREAK fixed_in_combat=", fixed_in_combat, " fixed after ", t7, "s sat_used=", sat_used6, " barrel_back=", back, " wreck_gone=", sgb.visual.get_node_or_null("Wreck0_0") == null or sgb.visual.get_node("Wreck0_0").is_queued_for_deletion(), " volley=", balls2, " save=", Game.guns_broken)
			if moved and wreck and balls == n6 - 1 and not fixed_in_combat and not sgb.gun_broken[0][0] and sat_used6 == ShipDamage.GUN_SAT and back and balls2 == n6 and Game.guns_broken.is_empty():
				print("GUNBREAK OK")
			get_tree().quit()
		"guns":
			_test_ship()
			await _wait(0.5)
			var sg := player_ship
			sg.global_position = Vector3(600, 0, -300)
			_force_alarm = true
			Crew.hire(999, sg.crew_max)
			_spawn_player_crew(sg)
			await _wait(1.0)
			var n: int = sg.gun_side.size()
			print("GUNS n=", n, " reload=", sg.reload_time, " ready L/R=", sg.guns_ready(0), sg.guns_ready(1))
			sg.fire(0)
			await _wait(0.2)
			print("FIRE L ready=", sg.guns_ready(0), " can_fire=", sg.can_fire(0))
			var tg := 0.0
			while sg.guns_ready(0).x < n and tg < 30.0:
				await _wait(0.5)
				tg += 0.5
			print("RELOAD L full after ", tg, "s")
			sg.fire(1)
			await _wait(0.5)
			var crossing := 0
			for c_v in sg.crew:
				var fg: Fighter = c_v
				if str(fg.station.kind) == "gun" and fg.side_now == 1 and not fg.route.is_empty():
					crossing += 1
			print("FIRE R ready=", sg.guns_ready(1), " gunners_crossing=", crossing)
			tg = 0.0
			while sg.guns_ready(1).x < n and tg < 45.0:
				await _wait(0.5)
				tg += 0.5
			print("RELOAD R full after ", tg, "s (gồm chạy sang mạn phải)")  # no-tr
			await _shot("nap")
			# Đạn trúng ngay cạnh khẩu 0 mạn phải: người quanh đó chết, pháo hỏng.
			var m0: Vector3 = sg.visual.global_transform * (sg.built["muzzles_r"][0] as Vector3)
			var before := Game.crew.size()
			var hp0 := m0 - sg.visual.global_transform.basis.x * 1.2
			var near_d := 99.0
			var near_f: Fighter = null
			for c_v in sg.crew:
				var dd: float = (c_v as Node3D).global_position.distance_to(hp0)
				if dd < near_d:
					near_d = dd
					near_f = c_v
			print("NEAREST d=", snappedf(near_d, 0.01), " kind=", near_f.station.kind, " gun=", near_f.station.get("gun", -1), " side=", near_f.side_now, " local=", near_f.position, " muzzle_local=", sg.built["muzzles_r"][0])
			var killed := sg.hit_people(hp0, 14.0, 1.0)
			print("HIT1 nearest hp=", near_f.hp, "/", near_f.max_hp, " killed=", killed)
			killed += sg.hit_people(hp0, 14.0, 1.0)
			await _wait(0.3)
			print("HIT killed=", killed, " crew ", before, "->", Game.crew.size(), " broken_r0=", sg.gun_broken[1][0], " ready R=", sg.guns_ready(1))
			sg.repair_full()
			print("REPAIR broken_r0=", sg.gun_broken[1][0])
			# Tàu địch: lại gần thì có người thật, ra xa thì chỉ giữ con số.
			_spawn_enemy(true)
			var eg: Ship = enemies[enemies.size() - 1]
			eg.global_position = sg.global_position + Vector3(150, 0, 0)
			await _wait(1.2)
			var vis := 0
			for c_v in eg.crew:
				if is_instance_valid(c_v) and (c_v as Fighter).alive:
					vis += 1
			print("ENEMY near spawned=", eg.crew_spawned, " people=", vis, " count=", eg.crew_count, "/", eg.crew_max)
			eg.global_position = sg.global_position + Vector3(450, 0, 0)
			await _wait(1.2)
			print("ENEMY far spawned=", eg.crew_spawned, " count=", eg.crew_count, " left_nodes=", eg.crew.size())
			get_tree().quit()
		"crew":
			_test_ship()
			await _wait(0.5)
			var s9 := player_ship
			s9.global_position = Vector3(600, 0, -300)
			_force_alarm = true
			Crew.hire(999, s9.crew_max)
			_spawn_player_crew(s9)
			await _wait(0.5)
			var bad := 0
			for c_v in s9.crew:
				var fb: Fighter = c_v
				if str(fb.station.kind) != "top" and not Crew._standable(s9.prof, s9.obstacles, s9.built.get("obstacles_hold", []), fb.position):
					bad += 1
					print("  BAD ", fb.station.kind, " đứng ", fb.position, " trạm ", fb.station.pos, " đường ", fb.route.size())  # no-tr
			print("STATIONS bad_spots=", bad)
			var kinds := {}
			for c_v in s9.crew:
				var k9: String = str((c_v as Fighter).station.get("kind", "?"))
				kinds[k9] = int(kinds.get(k9, 0)) + 1
			print("CREW ", Game.crew.size(), "/", s9.crew_max, " ", kinds)
			# Người nạp pháo ở tầng dưới chết: người dự bị phải đi tới thế chỗ.
			var victim: Fighter = null
			for c_v in s9.crew:
				var f9: Fighter = c_v
				if str(f9.station.kind) == "gun" and ShipLayout.deck_of(s9.prof, f9.position) == int(s9.prof.n) - 1 + (1 if int(s9.prof.n) == 1 else 0):
					victim = f9
					break
			if victim == null:
				for c_v in s9.crew:
					if str((c_v as Fighter).station.kind) == "gun":
						victim = c_v
						break
			var slot: int = victim.station.idx
			var spot: Vector3 = victim.station.pos
			victim.hurt(9999.0, null, "sword")
			await _wait(0.2)
			var who: Fighter = null
			for c_v in s9.crew:
				var f8: Fighter = c_v
				if f8.alive and int(f8.station.get("idx", -1)) == slot:
					who = f8
			print("REPLACE assigned=", who != null, " from_route=", who.route.size() if who else -1, " crew=", Game.crew.size())
			var t9 := 0.0
			while who != null and not who.at_station() and t9 < 40.0:
				await _wait(0.5)
				t9 += 0.5
			print("REPLACE arrived=", who != null and who.at_station(), " after ", t9, "s dist=", who.position.distance_to(spot) if who else -1.0, " at=", who.position if who else spot, " spot=", spot)
			# Cho cả tàu đổi trạm: mỗi người đi tới trạm của người khác (mọi tầng), đếm lần kẹt.
			Fighter.route_snaps = 0
			var people: Array = s9.crew.filter(func(c: Fighter) -> bool: return c.alive and str(c.station.kind) != "top")
			var sts9: Array = s9.get_meta("stations")
			for k in people.size():
				var tgt: Dictionary = (people[(k + people.size() / 2) % people.size()] as Fighter).station
				(people[k] as Fighter).assign(tgt)
			var t7 := 0.0
			var moving := 99
			while moving > 0 and t7 < 60.0:
				await _wait(1.0)
				t7 += 1.0
				moving = people.filter(func(c: Fighter) -> bool: return not c.route.is_empty()).size()
			print("SHUFFLE arrived_all=", moving == 0, " after ", t7, "s snaps=", Fighter.route_snaps, "/", people.size())
			for c_v in people:
				var fs: Fighter = c_v
				if not fs.route.is_empty():
					print("  STUCK lv", ShipLayout.deck_of(s9.prof, fs.position), " at ", fs.position, " next ", fs.route[0], " left ", fs.route.size(), " goal ", fs.station.kind, " ", fs.station.pos)
			for k in people.size():
				(people[k] as Fighter).assign(sts9[int((people[k] as Fighter).station.idx)])
			await _shot("thay")
			# Buồm do người kéo.
			s9.anchored = false
			s9.sail_target = 2
			var t8 := 0.0
			while s9.sail_level < 2 and t8 < 20.0:
				await _wait(0.25)
				t8 += 0.25
			print("SAIL level=", s9.sail_level, " after ", t8, "s hands=", s9.sail_hands())
			# Rời lái: người giữ lái giữ hướng.
			_enter_sail()
			await _wait(0.3)
			s9.rotation.y = 0.7
			_enter_deck(ShipLayout.helm_pos(s9.prof) + Vector3(0.9, 0, 0.3), 0.0)
			s9.rudder = 0.6
			await _wait(6.0)
			print("AUTOPILOT heading_err=", snappedf(absf(wrapf(s9.rotation.y - 0.7, -PI, PI)), 0.01))
			# Thuê thêm sau khi có người chết.
			var before := Game.crew.size()
			Game.add_gold(1000)
			var got := Crew.hire(5, s9.crew_max)
			on_crew_hired()
			await _wait(0.5)
			var alive9 := 0
			for c_v in s9.crew:
				if is_instance_valid(c_v) and (c_v as Fighter).alive:
					alive9 += 1
			print("HIRE got=", got, " crew ", before, "->", Game.crew.size(), " visible=", alive9)
			get_tree().quit()
		"story2":
			# Q1: cốt truyện hồi 2 "Người Sóng Đá" (scripts/quests.gd, bước 6–13). Đi qua từng bước bằng đúng hook
			# của game (nói chuyện NPC, cờ công trình cổ, lính chết, trùm chìm, đào kho), kiểm bước kế bắt đầu,
			# target_of hợp lệ, lưu / nạp giữa chừng (nạp = dựng lại node quests từ Game.quests qua JSON như save thật).
			_general_t = 1e9
			_sea_t = 1e9
			_spawn_t = 1e9
			for e_s in enemies.duplicate():
				(e_s as Node).queue_free()
			enemies.clear()
			var fails2: Array = []
			var msgs2: Array = []
			Game.toast.connect(func(t: String) -> void: msgs2.append(t))
			var chk2 := func(ok: bool, what: String) -> void:
				if not ok:
					fails2.append(what)
					print("STORY2 CHECK FAIL ", what)  # no-tr
			var reload2 := func() -> void:
				var txt := JSON.stringify(Game.quests)
				remove_child(quests)
				quests.free()
				Game.quests = JSON.parse_string(txt)
				quests = (load("res://scripts/quests.gd") as Script).new()
				quests.set("world", self)
				add_child(quests)
			var cur2 := func() -> Dictionary:
				var s2: Variant = quests.call("_find_story")
				return s2 if s2 != null else {}
			var tgt_ok := func(q2: Dictionary) -> bool:
				var t2: Dictionary = quests.call("target_of", q2)
				if t2.is_empty() or not (t2.get("pos") is Vector3):
					return false
				var p2: Vector3 = t2["pos"]
				return p2.is_finite() and Vector2(p2.x, p2.z).length() < 20000.0 and p2 != Vector3.ZERO
			var expect := func(step: int, kind: String) -> Dictionary:
				var q3: Dictionary = cur2.call()
				var ok3: bool = not q3.is_empty() and int(q3.get("step", -1)) == step and str(q3.get("kind", "")) == kind
				chk2.call(ok3, "bước %d (%s) chưa bắt đầu, đang có %s" % [step + 1, kind, str(q3.get("step", "-"))])  # no-tr
				if ok3:
					chk2.call(tgt_ok.call(q3), "target_of bước %d không hợp lệ: %s" % [step + 1, str(quests.call("target_of", q3))])  # no-tr
					print("STORY2 step ", step + 1, " ", kind, " · ", quests.call("title_of", q3), " · ", quests.call("_objective", q3), " · target=", quests.call("target_of", q3))
				return q3
			Game.ruins = {}
			Game.legends = []
			# (a) Đang giữa hồi 1: nạp không bị đụng tới, không có thông báo hồi 2.
			Game.quests = {"active": [], "story": 2, "done": 2, "seq": 0, "board": []}
			msgs2.clear()
			reload2.call()
			var q_a: Dictionary = cur2.call()
			chk2.call(int(q_a.get("step", -1)) == 2 and str(q_a.get("kind", "")) == "assassinate", "save hồi 1 (story 2) bị đổi")  # no-tr
			chk2.call(not str(msgs2).contains("Sóng Đá") and not str(msgs2).contains("Stonewave"), "save hồi 1 hiện thông báo hồi 2")  # no-tr
			# (b) Bước cuối hồi 1 (đào Kho vàng Mắt Bão) -> mở hồi 2.
			Game.quests = {"active": [], "story": 5, "done": 5, "seq": 0, "board": []}
			reload2.call()
			var q_b: Dictionary = cur2.call()
			chk2.call(str(q_b.get("kind", "")) == "treasure", "bước 6 hồi 1 không phải đào kho")  # no-tr
			if not q_b.is_empty():
				var ob: Dictionary = quests.call("foot_option", quests.call("_v3", q_b["pos"]))
				chk2.call(not ob.is_empty(), "không đào được kho bước 6")  # no-tr
				quests.call("on_quest_interact", ob)
			expect.call(6, "talk")
			# (c) Save cũ đã xong hồi 1 (story = 6, không có bước nào): nạp -> tự bắt đầu bước 7 kèm thông báo.
			Game.quests = {"active": [], "story": 6, "done": 6, "seq": 3, "board": []}
			msgs2.clear()
			reload2.call()
			chk2.call(str(msgs2).contains(tr("Hồi 2 · Người Sóng Đá: trong Kho vàng Mắt Bão còn sót một cái ấn đồng khắc sóng.")), "save cũ không có thông báo hồi 2: %s" % str(msgs2))  # no-tr
			# Bước 7: chủ quán Kim Sa.
			var q7s: Dictionary = expect.call(6, "talk")
			var talk2 := func(q4: Dictionary, want_tavern: bool) -> void:
				var isl4: Island = quests.call("_island", str(q4["island"]))
				var n4: Node3D = quests.call("_talk_npc", q4, isl4) if isl4 != null else null
				chk2.call(n4 != null, "không có người để nói chuyện ở %s" % str(q4["island"]))  # no-tr
				if n4 == null:
					return
				chk2.call((str(n4.get("role")) == "tavern") == want_tavern, "nói nhầm người ở %s: %s" % [str(q4["island"]), str(n4.get("display_name"))])  # no-tr
				_land_island = isl4
				if not want_tavern:
					# Chủ quán ở đây không mở bước này (chỉ bảng hợp đồng).
					for n5: Node3D in isl4.npcs:
						if str(n5.get("role")) == "tavern":
							quest_event("on_npc_talk", [n5])
							chk2.call(hud.modal == "contracts", "chủ quán Vọng Hải không mở bảng hợp đồng")  # no-tr
							hud.close_modal()
							break
					chk2.call(not (cur2.call() as Dictionary).is_empty() and int((cur2.call() as Dictionary)["step"]) == int(q4["step"]), "chủ quán làm xong bước của người giữ gác chuông")  # no-tr
				quest_event("on_npc_talk", [n4])
				chk2.call(hud.modal == "dialogue", "nói chuyện không mở hội thoại")  # no-tr
				var guard := 0
				while hud.modal == "dialogue" and guard < 10:
					hud.advance_dialogue()
					guard += 1
			if not q7s.is_empty():
				talk2.call(q7s, true)
			# Bước 8: người giữ gác chuông ở Vọng Hải.
			var q8s: Dictionary = expect.call(7, "talk")
			if not q8s.is_empty():
				talk2.call(q8s, false)
			# Bước 9: đọc bia Tháp Mỏm Đá. Lưu / nạp giữa chừng trước đã.
			var q9s: Dictionary = expect.call(8, "ruin")
			var id9 := str(q9s.get("id", ""))
			reload2.call()
			var q9r: Dictionary = cur2.call()
			chk2.call(str(q9r.get("id", "")) == id9 and int(q9r.get("step", -1)) == 8 and str(q9r.get("site", "")) == "thap_mom_da", "nạp lại mất bước 9: %s" % str(q9r))  # no-tr
			var g9 := Game.gold
			ruins.call("_flag", "thap_mom_da", "seen")
			chk2.call(int((cur2.call() as Dictionary).get("step", -1)) == 8, "cờ seen làm xong bước đọc bia")  # no-tr
			ruins.call("_read", "thap_mom_da")
			while hud.modal == "dialogue":
				hud.advance_dialogue()
			chk2.call(Game.gold > g9, "đọc bia không được thưởng")  # no-tr
			# Bước 10: câu đố Đền Bà Khơi (cờ "solved" do ruins._solve ghi).
			expect.call(9, "ruin")
			ruins.call("_flag", "den_ba_khoi", "solved")
			# Bước 11: Lão Đào Mộ. Đặt sẵn cờ Vòng Đá Ba Gió để thử "đã làm từ trước thì xong ngay".
			var q11: Dictionary = expect.call(10, "assassinate")
			Game.ruins["vong_da_ba_gio"] = ["seen", "solved"]
			if not q11.is_empty():
				var isl11: Island = quests.call("_island", str(q11["island"]))
				chk2.call(isl11 != null and not (isl11.get("camps") as Array).is_empty(), "đảo của Lão Đào Mộ không có trại: %s" % str(q11["island"]))  # no-tr
				reload2.call()
				chk2.call(str((cur2.call() as Dictionary).get("island", "")) == str(q11["island"]), "nạp lại đổi đảo của Lão Đào Mộ")  # no-tr
				if isl11 != null:
					quests.call("on_island_arrive", isl11)
					var f11: Variant = (quests.get("_spawned") as Dictionary).get(str(q11["id"]))
					chk2.call(f11 != null and is_instance_valid(f11), "Lão Đào Mộ không xuất hiện")  # no-tr
					if f11 != null and is_instance_valid(f11):
						chk2.call(str((f11 as Fighter).display_name) == "Lão Đào Mộ" and (f11 as Fighter).max_hp > 300.0, "Lão Đào Mộ sai tên / máu")  # no-tr
						print("STORY2 Lão Đào Mộ ở ", q11["island"], " pos=", (f11 as Fighter).global_position)  # no-tr
						(f11 as Fighter).hurt(99999.0, character, "sword")
			# Bước 12 xong ngay (cờ có sẵn) -> bước 13: Sương Ma. Đặt "đã hạ từ trước" để thử nó vẫn hiện lại.
			var q13: Dictionary = expect.call(12, "legend")
			chk2.call(int(Game.quests.get("story", 0)) == 12, "bước 12 (Vòng Đá có sẵn cờ) không xong ngay")  # no-tr
			if not q13.is_empty():
				Game.legends = ["suong_ma"]
				var lp2 := Legends.lair("suong_ma")
				_enter_sail()
				player_ship.global_position = lp2 + Vector3(0, 0, 700)
				player_ship.anchored = true
				var t13 := 0.0
				while t13 < 6.0 and (bosses.get("suong_ma") == null or not is_instance_valid(bosses.get("suong_ma"))):
					await _wait(0.5)
					t13 += 0.5
				var b13: Variant = bosses.get("suong_ma")
				chk2.call(b13 != null and is_instance_valid(b13), "Sương Ma không hiện ra cho bước 13")  # no-tr
				if b13 != null and is_instance_valid(b13):
					var tb: Dictionary = quests.call("target_of", cur2.call())
					chk2.call(not tb.is_empty() and (tb["pos"] as Vector3).distance_to((b13 as Ship).global_position) < 120.0, "target_of bước 13 không bám Sương Ma")  # no-tr
					var leg0 := Game.legends.size()
					(b13 as Ship).take_damage(999999.0, (b13 as Ship).global_position, player_ship)
					await _wait(1.0)
					chk2.call(Game.legends.size() == leg0, "hạ lại Sương Ma bị ghi / thưởng lần hai")  # no-tr
			# Bước 14: đào kho trên Đảo Mây Trắng.
			var q14: Dictionary = expect.call(13, "treasure")
			if not q14.is_empty():
				reload2.call()
				var g14 := Game.gold
				var sh14 := Mates.shards("hai_nguyet")
				var o14: Dictionary = quests.call("foot_option", quests.call("_v3", (cur2.call() as Dictionary).get("pos", [])))
				chk2.call(not o14.is_empty(), "không đào được kho bước 14")  # no-tr
				quests.call("on_quest_interact", o14)
				chk2.call(Game.gold - g14 >= 12000, "kho bước 14 thưởng thiếu: %d" % (Game.gold - g14))  # no-tr
				chk2.call(Mates.shards("hai_nguyet") == sh14 + 5, "kho bước 14 không cho mảnh thuyền phó")  # no-tr
			chk2.call(int(Game.quests.get("story", 0)) == 14 and (cur2.call() as Dictionary).is_empty(), "hồi 2 chưa xong: story=%s" % str(Game.quests.get("story")))  # no-tr
			reload2.call()
			chk2.call((cur2.call() as Dictionary).is_empty(), "nạp lại sau khi xong hồi 2 lại mở bước mới")  # no-tr
			for m2: Variant in msgs2.slice(maxi(0, msgs2.size() - 6)):
				print("STORY2 msg ", m2)
			if fails2.is_empty():
				print("STORY2 OK")
			else:
				print("STORY2 FAIL ", fails2)
			get_tree().quit()
		"crowding":
			# U2: người không đi xuyên qua nhau (scripts/crowding_test.gd).
			await (load("res://scripts/crowding_test.gd") as Script).call("run", self)
			get_tree().quit()
		"stealth":
			# T1/T2: lao từ trên cao xuống hạ gục, huýt sáo dụ lính, lính phát hiện xác. In "STEALTH OK".
			await _test_land_wild()
			_clear_island_fighters()
			var sbad: Array = []
			var sok := func(c: bool, what: String) -> void:
				print("STEALTH ", what, " = ", c)
				if not c:
					sbad.append(what)
			var base := character.global_position
			base.y = terrain_height(base) + 0.1
			# Bục cao 3,5 m đóng vai mái nhà.
			var roof := _test_box(base + Vector3(0, 3.3, 0), Vector3(3.0, 0.4, 3.0))
			var g1 := _test_guard(base + Vector3(2.8, 0, 0))
			var g2 := _test_guard(base + Vector3(3.6, 0, 0.6))
			character.place(base + Vector3(0.9, 3.7, 0), PI * 0.5)
			await _wait(0.8)
			_update_foot()
			sok.call(_drop_target == g1 or _drop_target == g2, "thay_muc_tieu_duoi_mai")
			await _shot("roof")
			var hp0 := character.hp
			_interact()
			await _wait(1.2)
			await _shot("drop")
			sok.call(not g1.alive and not g2.alive, "ha_ca_hai")
			sok.call(character.hp >= hp0 and character.level == "land" and character.global_position.y < base.y + 1.0, "tiep_dat_khong_mat_mau")
			roof.queue_free()
			_clear_island_fighters()
			# Lính đứng dưới mái che thì không lao xuống được.
			var roof2 := _test_box(base + Vector3(0, 3.3, 0), Vector3(8.0, 0.4, 8.0))
			var g3 := _test_guard(base + Vector3(2.0, 0, 0))
			character.place(base + Vector3(0, 3.7, 0), PI * 0.5)
			await _wait(0.8)
			_update_foot()
			sok.call(_drop_target == null, "co_mai_che_thi_khong")
			roof2.queue_free()
			_clear_island_fighters()
			# Huýt sáo: chỉ tên gần nhất đi tới xem rồi về chỗ cũ.
			character.place(base, 0.0)
			character.crouching = true
			var w1 := _test_guard(base + Vector3(0, 0, -10))
			var w2 := _test_guard(base + Vector3(0, 0, -15))
			w1.rotation.y = PI
			w2.rotation.y = PI
			await _wait(0.5)
			var z1 := w1.position.distance_to(base)
			var z2 := w2.position.distance_to(base)
			_whistle()
			character.place(base + Vector3(25, 1, 0), 0.0)   # huýt xong lẩn đi chỗ khác
			await _wait(1.0)
			await _wait(3.0)
			sok.call(w1.state == "lure" and w1.position.distance_to(base) < z1 - 2.0, "ten_gan_di_toi")
			sok.call(w2.state == "idle" and absf(w2.position.distance_to(base) - z2) < 0.5, "ten_xa_dung_yen")
			character.place(base + Vector3(40, 1, 0), 0.0)
			await _wait(22.0)
			sok.call(w1.state == "idle" and w1.position.distance_to(w1.home) < 1.5, "ve_cho_cu")
			_clear_island_fighters()
			# Thấy xác đồng bọn thì tới soát.
			character.place(base + Vector3(60, 1, 0), 0.0)
			var dead := _test_guard(base + Vector3(0, 0, -6))
			var seer := _test_guard(base)
			seer.rotation.y = PI
			dead.hurt(9999.0, null, "stealth")
			await _wait(1.0)
			await _wait(1.5)
			sok.call(seer.state == "lure" and seer.position.distance_to(dead.position) < 3.5, "phat_hien_xac")
			print("STEALTH ", "OK" if sbad.is_empty() else "FAIL " + str(sbad))
		"contract":
			# Hợp đồng cướp tàu: cỡ mục tiêu và thưởng không đổi theo tàu mình. In "CONTRACT OK".
			var cbad := 0
			var home: Vector3 = islands[0].position
			for k in 12:
				seed(100 + k)
				(quests.get("_rng") as RandomNumberGenerator).seed = 100 + k
				Game.current = str(Game.SHIPS[0]["id"])
				var a: Dictionary = quests.call("make_contract", "ship")
				seed(100 + k)
				(quests.get("_rng") as RandomNumberGenerator).seed = 100 + k
				Game.current = str(Game.SHIPS[Game.TOP_TIER]["id"])
				var b: Dictionary = quests.call("make_contract", "ship")
				var zx := Vector3(float(a["zone"][0]), 0, float(a["zone"][1]))
				if a["tier"] != b["tier"] or a["reward"] != b["reward"] or (zx.distance_to(home) < 1800.0 and int(a["tier"]) > 2):
					cbad += 1
				print("CONTRACT d=", int(zx.distance_to(home)), " tier=", a["tier"], " reward=", a["reward"], "/", b["reward"])
			Game.current = str(Game.SHIPS[0]["id"])
			var q: Dictionary = quests.call("make_contract", "ship")
			q["tier"] = 3
			quests.call("accept", q)
			var z := Vector3(float(q["zone"][0]), 0, float(q["zone"][1]))
			quests.call("_check_ships", z)
			var target: Ship = (quests.get("_spawned") as Dictionary).get(str(q["id"]))
			var ok3 := target != null and int(target.get_meta("tier")) == 3 and spawn_tier == -1
			print("CONTRACT target_tier_ok=", ok3)
			print("CONTRACT ", "OK" if cbad == 0 and ok3 else "FAIL %d" % cbad)
		"nightstorm":
			# Giông đêm: chụp boong để soát độ sáng. In độ sáng trung bình khung hình.
			_test_ship()
			await _wait(0.5)
			for e_v in enemies.duplicate():
				(e_v as Node).queue_free()
			enemies.clear()
			_general_t = 1e9
			_sea_t = 1e9
			player_ship.global_position = Vector3(600, 0, -1200)
			_enter_sail()
			player_ship.anchored = true
			weather.call("set_state", "storm", true)
			for hr: float in [23.0, 13.0]:
				daynight.call("set_hour", hr)
				await _wait(1.5)
				await _shot("h%d" % int(hr))
				var img := get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else null
				if img != null:
					img.resize(64, 36)
					var lum := 0.0
					for y in 36:
						for x in 64:
							lum += img.get_pixel(x, y).get_luminance()
					print("NIGHTSTORM h=", int(hr), " lum=", snappedf(lum / 2304.0, 0.001))
		"stamina":
			# Thể lực + lịch. In "STAMINA OK".
			await _test_land_wild()
			_clear_island_fighters()
			var tbad: Array = []
			var tok := func(c: bool, what: String) -> void:
				print("STAMINA ", what, " = ", c)
				if not c:
					tbad.append(what)
			var d0: bool = Game.date_text(0) == "Ngày 1 tháng 3 năm 1716"      # no-tr
			var d1: bool = Game.date_text(31) == "Ngày 1 tháng 4 năm 1716"     # no-tr
			var d2: bool = Game.date_text(306) == "Ngày 1 tháng 1 năm 1717"    # no-tr
			tok.call(d0 and d1 and d2, "lich")
			character.stamina = 1.0
			Input.action_press("move_fwd")
			Input.action_press("sprint")
			await _wait(3.0)
			tok.call(character.stamina < 0.85 and character.stamina > 0.6, "chay_hao_the_luc")
			character.stamina = 0.02
			await _wait(0.6)
			tok.call(character.winded and not character._sprinting, "can_hoi_het_nuoc_rut")
			Input.action_release("move_fwd")
			Input.action_release("sprint")
			await _wait(1.0)
			await _shot("winded")
			await _wait(1.6)
			tok.call(not character.winded and character.stamina >= PlayerCharacter.WINDED_UNTIL, "nghi_thi_hoi")
			var before := character.stamina
			character.attack()
			tok.call(character.stamina < before, "chem_ton_suc")
			# Rơi từ cao: 4 m thì đứng vững, 10 m thì ngã sóng soài.
			await _wait(1.0)
			var ground := character.global_position
			character.hp = character.max_hp
			character.global_position = ground + Vector3(0, 4.0, 0)
			character._fall_top = character.global_position.y
			character._on_floor = false
			await _wait(2.0)
			tok.call(character._down_t <= 0.0 and character.hp >= character.max_hp - 0.5, "roi_4m_khong_sao")
			character.global_position = ground + Vector3(0, 10.0, 0)
			character._fall_top = character.global_position.y
			character._on_floor = false
			await _wait(1.8)
			tok.call(character._down_t > 0.0 and character.hp < character.max_hp - 1.0, "roi_10m_nga")
			await _wait(3.0)
			# Bơi gấp cũng tốn sức.
			var sea := Vector3(3000, 0, -3000)
			character.enter_water(sea + Vector3(0, -1.2, 0), 0.0, true)
			await _wait(1.0)
			character.stamina = 1.0
			Input.action_press("move_fwd")
			Input.action_press("sprint")
			await _wait(3.0)
			Input.action_release("move_fwd")
			Input.action_release("sprint")
			tok.call(character.level == "swim" and character.stamina < 0.85, "boi_gap_ton_suc")
			print("STAMINA ", "OK" if tbad.is_empty() else "FAIL " + str(tbad))
		"wounds":
			# X2: ảnh vết thương ở bốn mức máu (trước, sau).
			var we := WorldEnvironment.new()
			var env := Environment.new()
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.45, 0.55, 0.65)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.55, 0.55, 0.55)
			var stage := Node3D.new()
			add_child(stage)
			stage.position = Vector3(0, 400, 0)
			for i in 8:
				var hm := Human.create("player" if i % 2 == 0 else "pirate", 3, 0)
				stage.add_child(hm)
				hm.position = Vector3(i * 1.25, 0, 0)
				hm.rotation.y = 0.0 if i < 6 else PI
				hm.set_wounds([0.0, 0.25, 0.5, 0.75, 0.9, 0.9, 0.5, 0.9][i])
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 5.6
			cam.environment = env
			stage.add_child(cam)
			cam.position = Vector3(4.4, 1.1, 8)
			cam.current = true
			hud.visible = false
			await _wait(1.0)
			await _shot("row")
			# Người được đặt nằm sẵn (giường bệnh, đọc save) phải nằm yên, không từ từ ngồi dậy theo _tick_humans.
			var abed := Human.create("sailor", 5, 0)
			stage.add_child(abed)
			abed.position = Vector3(12, 0, 0)
			abed.set_manual(true)
			abed.lie_down(0.0)
			await _wait(0.2)
			var head := abed.skeleton.find_bone("DEF-head")
			var y0: float = abed.skeleton.get_bone_global_pose(head).origin.y
			await _wait(4.0)
			var y1: float = abed.skeleton.get_bone_global_pose(head).origin.y
			print("WOUNDS nam_yen dau %.2f -> %.2f" % [y0, y1])
			abed.play(Human.A_IDLE)
			await _wait(0.6)
			var y2: float = abed.skeleton.get_bone_global_pose(head).origin.y
			print("WOUNDS OK" if absf(y1 - y0) < 0.05 and y2 > 1.2 else "WOUNDS FAIL nam_yen dung_day=%.2f" % y2)
		"heal":
			# X1: máu tự hồi dừng ở 40%, băng / thuốc, bị đánh thì bỏ dở. In "HEAL OK".
			await _test_land_wild()
			_clear_island_fighters()
			var hbad: Array = []
			var hok := func(c: bool, what: String) -> void:
				print("HEAL ", what, " = ", c)
				if not c:
					hbad.append(what)
			Game.kit = {"bang": 2, "thuoc": 1}
			Game.gold = 1000
			character.max_hp = 100.0
			character.hp = 20.0
			character._regen_cd = 0.0
			await _wait(4.0)
			hok.call(absf(character.hp - 40.0) < 0.5, "tu_hoi_toi_40")
			character.hp = 75.0
			hok.call(character.use_heal() == "", "bat_dau_bang")
			await _wait(0.8)
			await _shot("bandage")
			await _wait(1.3)
			hok.call(absf(character.hp - 100.0) < 0.5 and Gadgets.count("bang") == 1, "bang_xong_hoi_mau")
			character.hp = 30.0
			character.use_heal()
			await _wait(1.0)
			await _shot("drink")
			character.hurt(5.0, null, "fire")
			await _wait(2.5)
			hok.call(Gadgets.count("thuoc") == 1 and character.hp < 45.0, "bi_danh_thi_bo_do")
			character.use_heal()
			await _wait(3.4)
			hok.call(absf(character.hp - 100.0) < 0.5 and Gadgets.count("thuoc") == 0, "thuoc_hoi_day")
			hok.call(Gadgets.buy("bang") and Gadgets.count("bang") == 2, "mua_bang")
			print("HEAL ", "OK" if hbad.is_empty() else "FAIL " + str(hbad))
		"motion":
			# Động tác chân thật: nhịp chân, combo, lính đỡ đòn, ngã vì nổ, ngủ dậy. In "MOTION OK".
			await _test_land_wild()
			_clear_island_fighters()
			var mbad: Array = []
			var mok := func(c: bool, what: String) -> void:
				print("MOTION ", what, " = ", c)
				if not c:
					mbad.append(what)
			var mbase := character.global_position
			mbase.y = terrain_height(mbase) + 0.1
			# Nhịp chân: đang đi thì tốc độ hoạt cảnh tỉ lệ với tốc độ thật.
			var walker := _test_guard(mbase + Vector3(0, 0, -12))
			walker.rotation.y = PI
			character.place(mbase + Vector3(30, 1, 0), 0.0)   # đứng xa để nó không thấy mình
			walker.lure(mbase + Vector3(0, 0, -20))
			await _wait(0.6)
			mok.call(absf(walker.human.anim.speed_scale - Fighter.WALK / float(Human.STRIDE[Human.A_WALK])) < 0.05, "nhip_chan_linh")
			_clear_island_fighters()
			# Combo ba nhát, lính đỡ được hai nhát đầu, không đỡ được nhát thứ ba.
			Fighter.parry_chance = 1.0
			var duelist := _test_guard(mbase + Vector3(0, 0, -1.4))
			duelist.max_hp = 150.0
			duelist.hp = 150.0
			duelist.damage = 0.0
			character.place(mbase, PI)
			duelist.alert(character, false)
			await _wait(0.2)
			duelist._atk_cd = 30.0
			var seen: Array = []
			var hp_after: Array = []
			for i in 3:
				duelist._parry_cd = 0.0
				duelist._stagger = 0.0
				duelist._atk_t = -1.0
				duelist.position = mbase + Vector3(0, 0, -1.4)
				duelist.rotation.y = 0.0
				character._act_t = 0.0
				character._atk_t = -1.0
				if i == 2:
					character._combo = 1
					character._combo_t = 1.0
				character.attack()
				seen.append(character._combo)
				await _wait(0.55)
				hp_after.append(duelist.hp)
				await _shot("swing%d" % i)
				await _wait(0.4)
			mok.call(hp_after[0] == 150.0 and hp_after[1] == 150.0, "do_duoc_don_thuong")
			mok.call(seen[2] == 2 and hp_after[2] < 150.0, "nhat_thu_ba_khong_do_duoc")
			Fighter.parry_chance = 0.25
			_clear_island_fighters()
			# Sức nổ: ngã vật ra, một lúc sau mới đứng dậy đánh tiếp.
			var tough := _test_guard(mbase + Vector3(0, 0, -5))
			tough.max_hp = 500.0
			tough.hp = 500.0
			tough.hurt(20.0, null, "cannon")
			await _wait(0.6)
			await _shot("down")
			var down_pos := tough.position
			mok.call(tough._stagger > 1.0 and tough.human.current() == "u2/Hit_Knockback", "linh_nga_vi_no")
			await _wait(0.8)
			tough.hurt(5.0, null, "sword")
			mok.call(tough.human.current() == "u2/LayToIdle" and tough.position.distance_to(down_pos) < 0.05, "linh_bo_day")
			await _wait(1.6)
			mok.call(tough._stagger <= 0.0 and tough.human.current() != "u2/LayToIdle", "linh_dung_day_xong")
			_clear_island_fighters()
			# Ngủ dậy không bật thẳng lên đánh ngay.
			var sleeper := _test_guard(mbase + Vector3(0, 0, -5))
			sleeper.fall_asleep(0.5)
			await _wait(0.9)
			mok.call(sleeper.state == "idle" and sleeper._stagger > 0.0 and sleeper.human.current() == "u2/LayToIdle", "ngu_day_bo_day")
			_clear_island_fighters()
			# Người chơi bị nổ sát người cũng ngã, lúc nằm không chém được.
			character.place(mbase, 0.0)
			await _wait(0.5)
			character.blast_hit(mbase + Vector3(0, 0, 2), 5.0, 0.8)
			await _wait(0.5)
			await _shot("player_down")
			character.attack()
			mok.call(character._down_t > 0.0 and character._atk_t < 0.0, "nga_thi_khong_chem")
			await _wait(2.2)
			character.attack()
			mok.call(character._atk_t >= 0.0, "dung_day_chem_duoc")
			print("MOTION ", "OK" if mbad.is_empty() else "FAIL " + str(mbad))
		"gadgets":
			# T3/T4: tiêu ngủ, tiêu cuồng, khói, dao ném. In "GADGETS OK".
			await _test_land_wild()
			_clear_island_fighters()
			var gbad: Array = []
			var gok := func(c: bool, what: String) -> void:
				print("GADGETS ", what, " = ", c)
				if not c:
					gbad.append(what)
			Game.gold = 100000
			gok.call(not Gadgets.buy("tieu_ngu"), "mua_tieu_khi_chua_co_ong")
			Gadgets.buy(Gadgets.PIPE)
			for gid: String in Gadgets.ORDER:
				Gadgets.buy(gid, 3)
			gok.call(Gadgets.usable().size() == 4, "du_bon_mon")
			var gbase := character.global_position
			gbase.y = terrain_height(gbase) + 0.1
			var fwd := Vector3(0, 0, -1)
			character.place(gbase, 0.0)
			character.crouching = true
			var s1 := _test_guard(gbase + Vector3(0, 0, -9))
			s1.rotation.y = PI
			Game.kit_tool = "tieu_ngu"
			await get_tree().physics_frame      # danh sách đối thủ tính một lần mỗi khung: lính vừa thả phải qua khung sau mới có
			await get_tree().physics_frame
			use_tool(fwd)
			await _wait(1.5)
			print("  s1 state=", s1.state, " sleep_t=", s1.sleep_t, " alive=", s1.alive, " n=", Gadgets.count("tieu_ngu"), " hp=", s1.hp, "/", s1.max_hp, " d=", s1.global_position.distance_to(character.global_position), " tool=", Game.kit_tool)
			gok.call(s1.alive and s1.state == "sleep" and Gadgets.count("tieu_ngu") == 2, "ngu")
			await _shot("sleep")
			s1.lure(gbase)
			_whistle()
			gok.call(s1.state == "sleep", "huyt_sao_khong_dung_ten_ngu")
			s1.sleep_t = 0.3
			await _wait(0.8)
			gok.call(s1.state == "idle", "het_thuoc_thi_day")
			s1.fall_asleep(20.0)
			s1.hurt(5.0, null, "sword")
			gok.call(s1.state != "sleep", "bi_danh_thi_tinh")
			_clear_island_fighters()
			var b1 := _test_guard(gbase + Vector3(0, 0, -9))
			var b2 := _test_guard(gbase + Vector3(1.2, 0, -11))
			b1.rotation.y = PI
			b2.rotation.y = PI
			character.place(gbase, 0.0)
			Game.kit_tool = "tieu_cuong"
			await get_tree().physics_frame      # danh sách đối thủ tính một lần mỗi khung: lính vừa thả phải qua khung sau mới có
			await get_tree().physics_frame
			use_tool(fwd)
			var mad := b1 if b1.berserk_t > 0.0 else b2
			var other := b2 if mad == b1 else b1
			character.place(gbase + Vector3(30, 1, 0), 0.0)
			await _wait(8.0)
			gok.call(other.hp < other.max_hp, "chem_dong_bon")
			await _wait(Gadgets.BERSERK_TIME - 6.0)
			gok.call(not mad.alive, "het_thuoc_thi_guc")
			_clear_island_fighters()
			character.place(gbase, 0.0)
			character.crouching = false
			var k1 := _test_guard(gbase + Vector3(0, 0, -6))
			k1.alert(character)
			await _wait(0.3)
			Game.kit_tool = "khoi"
			use_tool()
			await _wait(1.0)
			await _shot("smoke")
			gok.call(k1.state != "combat" and k1.blind_t > 0.0, "mat_dau_vi_khoi")
			gok.call(in_smoke(gbase + Vector3(0, 1.4, 0), gbase + Vector3(0, 1.4, -15)), "khoi_che_tam_nhin")
			await _wait(Gadgets.SMOKE_TIME + 1.0)
			gok.call(not in_smoke(gbase + Vector3(0, 1.4, 0), gbase + Vector3(0, 1.4, -15)), "khoi_tan")
			_clear_island_fighters()
			character.place(gbase, 0.0)
			character.crouching = true
			var n1 := _test_guard(gbase + Vector3(0, 0, -8))
			n1.rotation.y = PI
			await _wait(0.2)
			Game.kit_tool = "dao_nem"
			use_tool(fwd)
			await _wait(0.5)
			gok.call(not n1.alive and Gadgets.count("dao_nem") == 2, "dao_ha_ten_chua_biet")
			print("GADGETS ", "OK" if gbad.is_empty() else "FAIL " + str(gbad))
		"mortarshow":
			# U9: mua pháo cối thì thấy khẩu cối trên boong, đạn bắn ra từ cối. In "MORTARSHOW OK".
			# Ảnh: GM_SHOT=<ảnh.png> GM_SHIP=<id> chạy -w --resolution 1600x900.
			await _test_mortarshow()
			get_tree().quit()
		"playfix":
			# Giai đoạn U: các lỗi Khang báo khi chơi thử. In "PLAYFIX OK".
			var ubad: Array = []
			var uok := func(c: bool, what: String) -> void:
				print("PLAYFIX ", what, " = ", c)
				if not c:
					ubad.append(what)
			_test_ship()
			player_ship.global_position = Vector3(600, 0, -300)
			await _wait(0.8)
			# U1: đứng ở chân thang bấm F là lên boong.
			var ph := player_ship.prof
			_enter_deck(ShipLayout.gangway(ph, -1.0), 0.0)
			character.enter_ship(player_ship, ShipLayout.hold_entry(ph), "hold", 0.0)
			await _wait(0.3)
			_update_foot()
			uok.call(str(_foot_opt.get("type", "")) == "hatch", "U1_duoi_thay_nut_len")
			_interact()
			await _wait(0.3)
			uok.call(ShipLayout.deck_of(ph, character.local) == 0 and character.level == "deck", "U1_len_duoc")
			# U3: nâng cấp tính riêng từng tàu.
			var keep_cur := Game.current
			Game.upgrades["coi"] = 2
			Game.current = "bao_tap" if keep_cur != "bao_tap" else "en_bien"
			uok.call(Economy.level("ship", "coi") == 0, "U3_tau_khac_khong_co")
			Game.current = keep_cur
			uok.call(Economy.level("ship", "coi") == 2, "U3_tau_cu_van_con")
			Game.upgrades.erase("coi")
			# U4: trên boong địch, người chơi đứng đâu lính cũng tìm đường tới được. GM_FOE=<id tàu>: thử đúng loại đó.
			if OS.get_environment("GM_FOE") != "":
				spawn_tier = Game.ship_index(OS.get_environment("GM_FOE"))
			_spawn_enemy(true)
			var e: Ship = enemies[enemies.size() - 1]
			e.global_position = player_ship.global_position + Vector3(e.half_beam + player_ship.half_beam + 40.0, 0, 0)
			e.set_physics_process(false)
			await _wait(1.5)
			var ep := e.prof
			character.ship = e
			character.reparent(e.visual, false)
			for z_t: float in [0.9, 0.12]:
				var z := ShipLayout.z_of(ep, z_t)
				var at := Vector3(0.9, ShipLayout.floor_y(ep, 0.9, z), z)
				character.local = at
				character.position = at
				character.level = "deck"
				for c_v in e.crew:
					if is_instance_valid(c_v) and c_v.alive:
						c_v.alert(character, false)
				var got := 0
				for k in 24:
					await _wait(0.5)
					character.hp = 9999.0
					character.alive = true
					got = 0
					for c_v in e.crew:
						if is_instance_valid(c_v) and c_v.alive and (c_v as Node3D).position.distance_to(character.local) < 2.6:
							got += 1
					if got >= 4:
						break
				await _wait(4.0)
				# Chạy tại chỗ = đang phát animation chạy mà không nhích. Cộng thời gian đó trong 2 giây; chụp một khung
				# cuối thì người vừa cất bước cũng bị tính oan.
				var was := {}
				var bad := {}
				for c_v in e.crew:
					if is_instance_valid(c_v) and c_v.alive:
						was[c_v] = (c_v as Node3D).position
				var t4 := 0.0
				while t4 < 2.0:
					await get_tree().physics_frame
					var dt := get_physics_process_delta_time()
					t4 += dt
					character.hp = 9999.0
					for c_v: Fighter in was:
						if is_instance_valid(c_v) and c_v.state == "combat" and str(c_v.human.anim.current_animation).begins_with("Jog") \
								and c_v.position.distance_to(character.local) > 4.0 and c_v.position.distance_to(was[c_v]) < dt:
							bad[c_v] = float(bad.get(c_v, 0.0)) + dt
						if is_instance_valid(c_v):
							was[c_v] = c_v.position
				var stuck := 0
				for c_v: Fighter in bad:
					if is_instance_valid(c_v) and float(bad[c_v]) > 0.8:
						stuck += 1
						print("PLAYFIX stuck ", c_v.position.snapped(Vector3.ONE * 0.1), " t=", snappedf(bad[c_v], 0.1), " goal=", c_v._chase.slice(0, 3), " pl=", character.local.snapped(Vector3.ONE * 0.1), " sh=", c_v.shooter, " job=", c_v.job)
				var song := e.crew.filter(func(q: Variant) -> bool: return is_instance_valid(q) and q.alive)
				print("PLAYFIX U4 tau ", e.spec.get("id", "?"), " phe ", e.get_meta("faction", "?"), " nguoi=", song.size(), " toi_noi=", got, " xa=", song.map(func(q: Fighter) -> String: return "%s/%s/%.1f/lv%d" % [q.state, q.job, q.position.distance_to(character.local), ShipLayout.deck_of(ep, q.position)]))  # no-tr
				uok.call(got >= 4 and stuck == 0, "U4_khong_ai_chay_tai_cho_zt_%.2f" % z_t)
			# U5: đứng cao hơn hẳn thì kiếm không với tới.
			var one: Fighter = null
			for c_v in e.crew:
				if is_instance_valid(c_v) and c_v.alive and ShipLayout.deck_of(ep, c_v.position) == 0:
					one = c_v
					break
			for c_v in e.crew:
				if is_instance_valid(c_v) and c_v != one:
					c_v.set_physics_process(false)
			one.has_pistol = false
			var zm := ShipLayout.z_of(ep, 0.5)
			one.position = Vector3(0.9, ShipLayout.floor_y(ep, 0.9, zm), zm)
			character.local = one.position + Vector3(0.6, 3.0, 0)
			character.position = character.local
			character.hp = 100.0
			character.set_physics_process(false)
			one.alert(character, false)
			await _wait(4.0)
			uok.call(character.hp >= 100.0, "U5_tren_cao_khong_mat_mau")
			# U6: còn bám ngoài mạn tàu địch thì trên boong không thấy.
			character.level = "hull"
			uok.call(character.space_key() != e.get_instance_id() and character.space_key() != -e.get_instance_id(), "U6_bam_man_khong_bi_thay")
			character.level = "deck"
			character.set_physics_process(true)
			print("PLAYFIX ", "OK" if ubad.is_empty() else "FAIL " + str(ubad))
		"fishing":
			# Thuỷ thủ câu cá: đứng sát mạn, có cần, ngọn cần và dây ở ngoài thân tàu. In "FISHING OK".
			_test_ship()
			await _wait(1.5)
			var fs := player_ship
			fs.global_position = Vector3(600, 0, -300)
			var fbad: Array = []
			var spots: Array = fs.get_meta("spots", [])
			var fish: Array = []
			for k in spots.size():
				if str(spots[k].act) == "fish":
					fish.append(k)
			if fish.is_empty():
				fbad.append("khong_co_cho_cau")
			var n := 0
			var claims: Dictionary = fs.get_meta("spot_claims", {})
			fs.set_meta("spot_claims", claims)
			for c_v in fs.crew:
				if n >= fish.size() or not is_instance_valid(c_v):
					break
				var f: Fighter = c_v
				if not f._may_wander():
					continue
				var k: int = fish[n]
				f._release_spot()
				f.spot = (spots[k] as Dictionary).duplicate()
				f.spot["idx"] = k
				claims[k] = f
				f.route = []
				f.position = f.spot.pos
				f.rotation.y = float(f.spot.yaw)
				f._spot_t = 600.0
				n += 1
			await _wait(1.0)
			var seen := 0
			for k2: int in fish:
				var f2: Variant = claims.get(k2)
				if not is_instance_valid(f2) or (f2 as Fighter)._rod == null or not (f2 as Fighter)._rod.visible:
					continue
				seen += 1
				var tip: Vector3 = fs.visual.to_local((f2 as Fighter)._rod.global_transform * FishingRod.TIP)
				var hw := ShipLayout.deck_half_width(fs.prof, tip.z)
				print("FISHING x=", snappedf((f2 as Fighter).position.x, 0.1), " tip_x=", snappedf(tip.x, 0.1), " nua_be_ngang=", snappedf(hw, 0.1))
				if absf(tip.x) < hw + 0.3:
					fbad.append("ngon_can_trong_tau")
			if seen == 0:
				fbad.append("khong_thay_can")
			if OS.get_environment("GM_SHOT") != "" and seen > 0:
				var who: Fighter = claims[fish[0]]
				var cam := Camera3D.new()
				add_child(cam)
				var side := signf(who.position.x)
				cam.global_position = fs.visual.to_global(who.position + Vector3(side * 4.5, 2.2, -5.0))
				cam.look_at(fs.visual.to_global(who.position + Vector3(side * 0.8, 0.8, 0)))
				cam.current = true
				await _wait(0.5)
				await _shot("cau")
			print("FISHING ", "OK" if fbad.is_empty() else "FAIL " + str(fbad), " cho=", fish.size(), " can=", seen)

		"auto":
			# Chạy lướt qua mọi luồng chính để bắt lỗi script.
			player_ship.anchored = false
			player_ship.sail_level = 2
			await _wait(3.0)
			_player_fire(0)
			_player_fire(1)
			await _wait(1.5)
			var pr2 := player_ship.prof
			_enter_deck(ShipLayout.helm_pos(pr2) + Vector3(0.9, 0, 0.3), 0.0)
			await _wait(0.5)
			Input.action_press("move_fwd")
			await _wait(1.0)
			Input.action_release("move_fwd")
			var m2: Dictionary = player_ship.mast_list[0]
			character.enter_ship(player_ship, ShipLayout.shroud_foot(pr2, m2, 1.0), "deck", 0.0)
			await _wait(0.2)
			_update_foot()
			print("DECK OPT ", _foot_opt.get("type", "none"))
			_interact()
			Input.action_press("move_fwd")
			await _wait(12.0)
			Input.action_release("move_fwd")
			print("AFTER CLIMB ", character.level)
			_update_foot()
			_interact()
			Input.action_press("move_back")
			await _wait(12.0)
			Input.action_release("move_back")
			print("AFTER DESCENT ", character.level)
			await _test_decks()
			character.enter_ship(player_ship, ShipLayout.helm_pos(pr2), "deck", 0.0)
			_update_foot()
			_interact()
			print("BACK AT HELM ", mode == Mode.SAIL)
			# Nhảy xuống biển, lặn, leo lên lại.
			player_ship.sail_level = 0
			player_ship.speed = 0.0
			_enter_deck(ShipLayout.gangway(pr2, 1.0), -PI * 0.5)
			await _test_vault(1.0)
			await _wait(1.0)
			Input.action_press("crouch")
			await _wait(1.5)
			Input.action_release("crouch")
			print("SWIM ", character.level, " under=", character.underwater)
			Input.action_press("jump")
			await _wait(3.0)
			Input.action_release("jump")
			await _test_climb_aboard()
			print("ABOARD ", character.ship == player_ship, " SITES ", dive_sites.size())
			# Cảng: nhảy sang cầu tàu, leo nhà.
			_do_land({"type": "port", "island": islands[0]})
			await _wait(0.4)
			_test_vault(signf(player_ship.to_local(islands[0].pier_end).x))
			await _wait(2.0)
			print("PIER ", character.ship == null, " ", character.level)
			await _test_climb_house(islands[0])
			character.enter_ship(player_ship, ShipLayout.helm_pos(pr2), "deck", 0.0)
			_update_foot()
			_interact()
			_do_land({"type": "port", "island": islands[0]})
			await _wait(0.6)
			var n2: Node3D = islands[0].npcs[0]
			character.place(n2.global_position + Vector3(1.5, 0.3, 0.5), 0.0)
			await _wait(0.4)
			_update_foot()
			print("FOOT OPT ", _foot_opt.get("type", "none"))
			_interact()
			hud.advance_dialogue()
			hud.advance_dialogue()
			print("MODAL ", hud.modal)
			Game.add_gold(90000)
			for s: Dictionary in Game.SHIPS:
				shop_buy(str(s["id"]))
				await _wait(0.3)
			hud.close_modal()
			character.attack()
			await _wait(1.0)
			_do_board()
			var isl3: Island = await _test_land_wild()
			# Hạ gục lén: một lính quay lưng, mình cúi sát phía sau.
			var solo := Fighter.spawn(self, self, character.global_position + Vector3(0, 0, 0), "enemy", "pirate")
			solo.rotation.y = 0.0
			character.place(solo.position - solo.facing_dir() * 1.4 + Vector3(0, 0.3, 0), 0.0)
			character.crouching = true
			var saved := _island_fighters
			_island_fighters = []
			for g0: Fighter in saved:
				combatants.erase(g0)
			await _wait(0.4)
			_update_foot()
			print("STEALTH TARGET ", _stealth_target == solo)
			_interact()
			await _wait(1.0)
			print("STEALTH KILL ", not solo.alive)
			character.crouching = false
			for g0: Fighter in saved:
				combatants.append(g0)
			_island_fighters = saved
			print("WILD fighters=", _island_fighters.size(), " camps=", island_list(isl3, "camps").size())
			for g2_v in _island_fighters:
				if not is_instance_valid(g2_v):
					continue
				var g2: Fighter = g2_v
				g2.alert(character)
			await _wait(3.0)
			character.attack()
			await _wait(1.0)
			Input.action_press("aim")
			await _wait(0.5)
			character.shoot()
			await _wait(0.5)
			Input.action_release("aim")
			for g3_v in _island_fighters:
				if not is_instance_valid(g3_v):
					continue
				var g3: Fighter = g3_v
				g3.hurt(999.0, character, "sword")
			await _wait(1.0)
			_dead = false
			character.revive()
			_do_board()
			player_ship.global_position = Vector3(600, 0, -300)
			_spawn_enemy(true)
			var e3: Ship = enemies[enemies.size() - 1]
			e3.global_position = player_ship.global_position + Vector3(40, 0, 0)
			e3.hp = e3.max_hp * 0.3
			await _wait(0.4)
			_board_opt = _find_board_target()
			if _board_opt != null:
				_start_boarding(_board_opt)
				await _wait(4.0)
				(_boarding["battle"] as BoardBattle).release_all()
				for c2: Variant in (_boarding["foes"] as Array).duplicate():
					if is_instance_valid(c2) and (c2 as Fighter).alive:
						(c2 as Fighter).hurt(999.0, character, "sword")
				await _wait(4.0)
			print("BOARDING CLEARED ", _boarding.is_empty(), " MODE SAIL ", mode == Mode.SAIL)
			player_ship.take_damage(99999.0, player_ship.global_position, null)
			await _wait(8.0)
			print("RESPAWNED dead=", _dead, " hp=", player_ship.hp)
			print("AUTO OK enemies=", enemies.size())
		"econ":
			# I2 cân bằng kinh tế: in bảng vàng mỗi giờ của từng nguồn theo chặng (scripts/econ_model.gd).
			# GM_ECON_SIM=1 (chạy --fixed-fps 20): tàu mình đấu pháo mạn với tàu thường từng phe để đo sức pháo thật,
			# kết quả chép vào EconModel.FIGHT. GM_ECON_SIM_RUNS = số trận mỗi ô (mặc định 3), GM_ECON_STAGE = chỉ một chặng.
			_general_t = 1e9
			_sea_t = 1e9
			if OS.get_environment("GM_ECON_SIM") != "":
				weather.call("set_state", "clear", true)
				var arena := Vector3.ZERO
				for k in 400:
					var cand := Vector3(randf_range(-4000, 4000), 0, randf_range(-4000, 4000))
					if Game.edge_dist(cand) < 4000.0 and is_open_sea(cand, 650.0):
						arena = cand
						break
				var runs := int(OS.get_environment("GM_ECON_SIM_RUNS")) if OS.get_environment("GM_ECON_SIM_RUNS") != "" else 3
				for st: Dictionary in EconModel.STAGES:
					if OS.get_environment("GM_ECON_STAGE") not in ["", str(st.id)]:
						continue
					for fac: String in ["pirate", "merchant"]:
						var tt := 0.0
						var lost := 0.0
						var won := 0
						for run in runs:
							var r: Dictionary = await _econ_broadside(str(Game.SHIPS[int(st.tier)]["id"]), int(st.upg), int(st.home), fac, arena)
							print("ECON SIM ", st.id, " ", fac, " run=", run, " ", r)
							if bool(r.get("won", false)):
								won += 1
								tt += float(r.t)
								lost += float(r.lost)
						print("ECON SIM ", st.id, " ", fac, " won=", won, "/", runs, " avg_t=", int(tt / maxf(won, 1)), " avg_hp_lost=", snappedf(lost / maxf(won, 1), 0.01))
			EconModel.report(self)
			get_tree().quit()
		"weather":
			# GM_WEATHER=<clear|cloudy|rain|storm|fog>: chụp trên biển, trong thị trấn, dưới nước; in FPS.
			var wx: Node = weather
			print("WEATHER ", wx.call("label") if wx != null else "none")
			player_ship.global_position = Vector3(600, 0, -300)
			player_ship.rotation.y = 0.3
			player_ship.anchored = false
			player_ship.sail_level = 2
			_prev_heading = player_ship.rotation.y
			cam_yaw = player_ship.rotation.y + 0.7
			cam_pitch = 0.16
			cam_dist = 55.0
			await _wait(5.0)
			if wx != null and OS.get_environment("GM_WEATHER") == "storm":
				wx.call("strike", 520.0)
				await get_tree().process_frame
				await get_tree().process_frame
				await _shot("strike")
				await _wait(2.0)
			print("WX FPS ", Engine.get_frames_per_second(), " amp=", Waves.amp_scale, " vision=", snappedf(vision_scale, 0.01), " fog=", snappedf(_env.fog_density, 0.0001), " speed=", snappedf(player_ship.speed, 0.1), " clock=", daynight.call("clock_text") if daynight != null else "")
			await _shot("sea")
			_do_land({"type": "port", "island": islands[0]})
			await _wait(0.5)
			var wisl: Island = islands[0]
			var wtc := wisl.surface_point(wisl.town_center.x, wisl.town_center.y)
			character.place(wtc + Vector3(0, 0.4, 0), atan2(wisl.port_dir.x, wisl.port_dir.y))
			character.cam_pitch = -0.12
			await _wait(1.5)
			await _shot("town")
			_do_board()
			var wsd: Dictionary = DIVE_SITES[1]
			player_ship.global_position = Vector3(float(wsd["x"]) + 12.0, 0, float(wsd["z"]))
			player_ship.sail_level = 0
			player_ship.speed = 0.0
			await _wait(0.5)
			character.set_active(true)
			mode = Mode.FOOT
			character.enter_water(Vector3(float(wsd["x"]), -9.0, float(wsd["z"]) + 8.0), 0.0)
			character.cam_pitch = 0.25
			await _wait(1.2)
			print("WX UNDER rain_emitting=", (wx.get("_rain") as GPUParticles3D).emitting if wx != null else false)
			await _shot("under")
	get_tree().quit()
