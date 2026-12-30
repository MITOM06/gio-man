class_name BigIsle
extends Island
## AF5: ĐẢO LỚN ở vùng biển phía đông (rộng 2–2,5 km, gấp mấy lần đảo thường). Mỗi đảo một kiểu (theme):
##   trade   Đảo Chu Sa      cảng buôn lớn của Xích Thạch: thị trấn cảng, chợ lớn, xóm trên đồi, mỏ cũ, trại buôn lậu
##   jungle  Đảo Đại Ngàn    rừng núi: làng nhà sàn, thác, đền cổ có hải tặc canh, hang, đỉnh núi nhìn xa
##   volcano Đảo Hắc Thạch   núi lửa đá đen, sào huyệt hải tặc: pháo đài, ba trại, hang kho báu, bãi tàu đắm
##   atoll   Quần đảo Vành Ngọc  vành san hô quanh đầm nước nông: bến nhỏ của Bạch Hải, xóm ngọc trai, cồn cát giữa đầm
##   moor    Đảo Vách Gió    (AS1, tây bắc) cao nguyên thạch nam trên vách biển: cảng cá Đông Lam, vòng đá cổ, tu viện đổ, trạm cá voi
##   vine    Đảo Vườn Nho    (AS1, bắc) đồi thoải nắng gắt: cảng Xích Thạch, nhà truyền giáo, trang trại nho có hầm rượu, cối xay
##
## Khác đảo thường (island.gd) ở hai chỗ, cả hai để KHÔNG làm chậm lúc vào game:
##  1. Mặt đất không dựng một lưới cả đảo: BigTerrain (scripts/big_terrain.gd) chia ô, dựng dần ở luồng phụ khi camera
##     tới gần, ở xa chỉ có lưới thô.
##  2. Lúc vào game chỉ LẬP KẾ HOẠCH (dáng đảo, vị trí cảng / các nơi, chỗ san nền, lối mòn — vài chục ms). Nhà cửa,
##     cảng, trại, người… dựng dần từng bước khi tàu tới cách mép đảo BUILD_R; tới thẳng nơi (đi nhanh, hồi sinh)
##     thì dựng nốt ngay.
## Mọi thứ định hình mặt đất chốt ở bước kế hoạch nên hàm độ cao th() / màu tcol() chỉ đọc dữ liệu đã đóng băng,
## gọi được từ luồng phụ.

const BUILD_R := 2200.0          # camera cách mép đảo dưới mức này thì bắt đầu dựng nhà cửa
const SYNC_R := 450.0            # đã ở sát đảo mà chưa dựng xong (dịch chuyển tới): dựng nốt ngay
const GCELL := 64.0              # ô lưới tra nhanh chỗ san nền / chỗ chừa / lối mòn

## Nối vào CUỐI world.islands (sau ISLANDS_FAR): chỉ số đảo cũ trong save không đổi.
## Vị trí các nơi: "a" = góc (độ, 0 = đông, 90 = nam) nhìn từ tâm đảo; "f" = phần đường từ tâm ra bờ;
## "in" = cách bờ ngoài chừng ấy mét; "port" = [lùi vào sau thị trấn cảng, sang ngang].
const DEFS := [
	{"id": "chu_sa", "name": "Đảo Chu Sa", "x": 14500.0, "z": -1800.0, "r": 800.0, "h": 34.0, "seed": 601, "theme": "trade",  # no-tr
		"port": "Cảng Chu Sa", "port_angle": 180.0, "aspect": 1.35, "chests": 2, "chest_mult": 1.6,  # no-tr
		"rumor": "Muốn xem hàng Chu Sa thì lên Chợ Lớn sau cảng. Còn bọn buôn lậu thì dựng trại bên bờ đông, khuất mắt lính.",
		"peaks": [[-58.0, 0.45, 78.0, 230.0]],
		"pois": [
			{"id": "cho", "kind": "market", "name": "Chợ Lớn Chu Sa", "port": [196.0, 0.0], "map": true},  # no-tr
			{"id": "xom", "kind": "hamlet", "name": "Xóm Đồi Son", "a": 15.0, "f": 0.30, "h": [6.0, 40.0], "map": true},  # no-tr
			{"id": "dinh", "kind": "tower", "name": "Đỉnh Vọng Triều", "a": -58.0, "f": 0.45, "map": true},  # no-tr
			{"id": "mo", "kind": "cave", "name": "Mỏ Son Cũ", "a": 108.0, "f": 0.52, "h": [6.0, 40.0], "map": true},  # no-tr
			{"id": "trai1", "kind": "camp", "name": "Trại buôn lậu", "a": 8.0, "in": 120.0},  # no-tr
			{"id": "trai2", "kind": "camp", "name": "Trại buôn lậu", "a": -122.0, "in": 130.0},  # no-tr
		],
		"trails": [["port", "cho"], ["cho", "xom"], ["xom", "dinh"], ["xom", "mo"], ["xom", "trai1"], ["dinh", "trai2"], ["port", "hai_dang"]]},
	{"id": "dai_ngan", "name": "Đảo Đại Ngàn", "x": 17500.0, "z": 5200.0, "r": 820.0, "h": 46.0, "seed": 613, "theme": "jungle",  # no-tr
		"axis_angle": 20.0, "aspect": 1.3, "chests": 4, "chest_mult": 2.0, "wild": true,
		"peaks": [[-35.0, 0.22, 165.0, 300.0], [150.0, 0.5, 70.0, 210.0]],
		"pois": [
			{"id": "neo", "kind": "jetty", "name": "Bãi Neo Thuyền", "a": 182.0, "in": 4.0, "map": true},  # no-tr
			{"id": "ban", "kind": "stilt", "name": "Làng Nhà Sàn", "a": 182.0, "in": 150.0, "h": [4.0, 22.0], "map": true},  # no-tr
			{"id": "thac", "kind": "falls", "name": "Thác Bạc", "a": -92.0, "f": 0.36, "map": true},  # no-tr
			{"id": "den", "kind": "ruins", "name": "Đền Cổ Đại Ngàn", "a": 58.0, "f": 0.5, "h": [8.0, 46.0], "map": true},  # no-tr
			{"id": "trai1", "kind": "camp", "name": "Trại hải tặc", "a": 70.0, "f": 0.62, "h": [5.0, 40.0]},  # no-tr
			{"id": "hang", "kind": "cave", "name": "Hang Gió", "a": -150.0, "f": 0.42, "h": [8.0, 60.0], "map": true},  # no-tr
			{"id": "dinh", "kind": "tower", "name": "Đỉnh Mây Ngàn", "a": -35.0, "f": 0.22, "map": true},  # no-tr
			{"id": "trai2", "kind": "camp", "name": "Trại hải tặc", "a": 104.0, "in": 130.0},  # no-tr
		],
		"trails": [["neo", "ban"], ["ban", "hang"], ["ban", "thac"], ["thac", "dinh"], ["ban", "den"], ["den", "trai1"], ["den", "trai2"]]},
	{"id": "hac_thach", "name": "Đảo Hắc Thạch", "x": 16800.0, "z": -8800.0, "r": 740.0, "h": 210.0, "seed": 617, "theme": "volcano",  # no-tr
		"kind": "volcano", "axis_angle": 130.0, "aspect": 1.25, "chests": 5, "chest_mult": 2.2,
		"pois": [
			{"id": "dai", "kind": "fort", "name": "Pháo đài Hắc Thạch", "a": 140.0, "in": 46.0},  # no-tr
			{"id": "trai1", "kind": "camp", "name": "Trại hải tặc", "a": 20.0, "in": 150.0},  # no-tr
			{"id": "trai2", "kind": "camp", "name": "Trại hải tặc", "a": -100.0, "in": 160.0},  # no-tr
			{"id": "trai3", "kind": "camp", "name": "Trại hải tặc", "a": -172.0, "in": 140.0},  # no-tr
			{"id": "hang", "kind": "cave", "name": "Hang Hắc Thạch", "a": 72.0, "f": 0.62, "h": [6.0, 70.0], "map": true},  # no-tr
			{"id": "thap", "kind": "tower", "name": "Chòi Mắt Quạ", "a": -42.0, "f": 0.36, "map": true},  # no-tr
			{"id": "bai", "kind": "wreck", "name": "Bãi Tàu Đắm", "a": 100.0, "in": 16.0, "map": true},  # no-tr
			{"id": "mieng", "kind": "crater", "name": "Miệng Hắc Thạch", "at": [0.0, 0.0], "map": true},  # no-tr
		],
		"trails": [["bai", "hang"], ["hang", "trai1"], ["trai1", "thap"], ["thap", "trai2"], ["trai2", "trai3"], ["trai3", "dai"]]},
	{"id": "vanh_ngoc", "name": "Quần đảo Vành Ngọc", "x": 12500.0, "z": 10300.0, "r": 720.0, "h": 6.0, "seed": 619, "theme": "atoll",  # no-tr
		"port": "Bến Vành Ngọc", "port_angle": -112.0, "aspect": 1.2, "chests": 2, "chest_mult": 1.7,  # no-tr
		"rumor": "Trong đầm Vành Ngọc có cồn cát trắng, từ xóm bơi ra được. Người ta đồn cạnh xác tàu trên cồn còn một rương.",
		"passes": [38.0, 168.0],
		"pois": [
			{"id": "xom", "kind": "stilt", "name": "Xóm Ngọc Trai", "a": 72.0, "lag": 30.0, "shore": true, "map": true},  # no-tr
			{"id": "con", "kind": "cay", "name": "Cồn Cát Trắng", "at": [90.0, 40.0], "map": true},  # no-tr
			{"id": "trai1", "kind": "camp", "name": "Trại hải tặc", "a": 118.0, "mid": true},  # no-tr
			{"id": "mui", "kind": "view", "name": "Mũi Gió", "a": -8.0, "mid": true, "map": true},  # no-tr
		],
		"trails": [{"arc": [-112.0, -8.0]}, {"arc": [-8.0, 30.0]}, {"arc": [46.0, 160.0]}, {"arc": [-112.0, -186.0]}]},
	# AS1 (30/12): hai đảo lấp vùng biển trống phía tây bắc và bắc. "coves" = [góc, nửa rộng (độ)] những chỗ bờ thoải của đảo vách.
	{"id": "vach_gio", "name": "Đảo Vách Gió", "x": -11300.0, "z": -11300.0, "r": 790.0, "h": 15.0, "seed": 631, "theme": "moor",  # no-tr
		"port": "Cảng Vách Gió", "port_angle": 55.0, "aspect": 1.25, "chests": 3, "chest_mult": 1.9,  # no-tr
		"rumor": "Đảo Vách Gió bốn bề là vách đá, chỉ có hai chỗ lên bờ được: bến cá phía đông nam và vụng trạm cá voi. Người ta bảo dưới vòng đá trên cao nguyên có người xưa nằm.",
		"coves": [[142.0, 13.0]],
		"peaks": [[-108.0, 0.44, 62.0, 165.0], [-165.0, 0.40, 26.0, 130.0]],
		"pois": [
			{"id": "xom", "kind": "hamlet", "name": "Xóm Thạch Thảo", "a": 60.0, "f": 0.34, "h": [14.0, 60.0], "map": true},  # no-tr
			{"id": "vong", "kind": "circle", "name": "Vòng Đá Đứng", "a": 178.0, "f": 0.30, "h": [20.0, 90.0], "map": true},  # no-tr
			{"id": "tu_vien", "kind": "abbey", "name": "Tu Viện Đổ", "a": -14.0, "in": 165.0, "h": [18.0, 70.0], "map": true},  # no-tr
			{"id": "mui", "kind": "view", "name": "Mũi Hải Âu", "a": -58.0, "in": 62.0, "map": true},  # no-tr
			{"id": "dinh", "kind": "tower", "name": "Đỉnh Lộng Gió", "a": -108.0, "f": 0.44, "map": true},  # no-tr
			{"id": "tram", "kind": "whaling", "name": "Trạm Cá Voi", "a": 142.0, "in": 44.0, "map": true},  # no-tr
			{"id": "hang", "kind": "cave", "name": "Hang Sương Muối", "a": 160.0, "f": 0.62, "h": [16.0, 70.0], "map": true},  # no-tr
			{"id": "trai1", "kind": "camp", "name": "Trại hải tặc", "a": -150.0, "in": 170.0, "h": [18.0, 80.0]},  # no-tr
		],
		"trails": [["port", "xom"], ["xom", "tu_vien"], ["tu_vien", "mui"], ["xom", "vong"], ["vong", "dinh"], ["dinh", "mui"], ["vong", "hang"], ["hang", "tram"], ["vong", "trai1"], ["port", "hai_dang"]]},
	{"id": "vuon_nho", "name": "Đảo Vườn Nho", "x": 9800.0, "z": -11200.0, "r": 750.0, "h": 40.0, "seed": 641, "theme": "vine",  # no-tr
		"port": "Cảng Vườn Nho", "port_angle": 100.0, "aspect": 1.3, "chests": 3, "chest_mult": 1.7,  # no-tr
		"rumor": "Rượu Đảo Vườn Nho chở đi khắp ba nước. Bọn buôn lậu lấy trộm từng thùng, giấu ở trại bên bờ bắc.",
		"peaks": [[-150.0, 0.42, 72.0, 210.0], [-20.0, 0.50, 26.0, 170.0]],
		"pois": [
			{"id": "giao", "kind": "mission", "name": "Nhà Truyền Giáo Chuông Vàng", "port": [215.0, -30.0], "map": true},  # no-tr
			{"id": "nho", "kind": "winery", "name": "Trang Trại Nho Đồi Nắng", "a": 176.0, "f": 0.46, "h": [6.0, 50.0], "map": true},  # no-tr
			{"id": "coi", "kind": "mill", "name": "Cối Xay Đồi Gió", "a": -8.0, "f": 0.52, "h": [10.0, 70.0], "map": true},  # no-tr
			{"id": "xom", "kind": "hamlet", "name": "Xóm Ô Liu", "a": -62.0, "f": 0.42, "h": [6.0, 50.0], "map": true},  # no-tr
			{"id": "dinh", "kind": "tower", "name": "Đỉnh Nắng Gắt", "a": -150.0, "f": 0.42, "map": true},  # no-tr
			{"id": "trai1", "kind": "camp", "name": "Trại buôn lậu", "a": -98.0, "in": 130.0},  # no-tr
		],
		"trails": [["port", "giao"], ["giao", "nho"], ["giao", "coi"], ["coi", "xom"], ["giao", "xom"], ["nho", "dinh"], ["xom", "trai1"], ["port", "hai_dang"]]},
]

## Người ở từng nơi: [tên vai, [câu nói]]. Chữ hiện qua tr() ở npc.gd (msgid trong i18n/en_world.po).
const FOLK := {
	"chu_sa/cho": [
		["Lái buôn Chu Sa", ["Son đỏ, gốm, vải nhuộm: hàng Chu Sa đi khắp ba nước.", "Giá ở đây khác các cảng phía tây nhiều lắm. Chịu khó chở đường xa thì lãi to."]],
		["Bà bán vải", ["Vải nhuộm son Chu Sa, giặt trăm nước không phai.", "Chuông trên gác kia đổ là có tàu lớn vào cảng."]],
		["Thầy ký chợ", ["Chợ Lớn họp từ sáng tới tối. Thuế chợ nộp cho quan Xích Thạch.", "Muốn lên Đỉnh Vọng Triều thì theo lối mòn qua Xóm Đồi Son."]],
		["Phu gánh hàng", ["Từ cảng lên chợ có một quãng dốc thôi mà gánh ngày chục chuyến cũng rã vai."]],
	],
	"chu_sa/xom": [
		["Thợ gốm Đồi Son", ["Đất đồi này đỏ như son, nặn gì nung lên cũng đẹp.", "Mỏ Son Cũ phía nam bỏ hoang lâu rồi. Nghe nói thợ mỏ còn giấu đồ trong đó."]],
		["Bà cụ Đồi Son", ["Đêm đêm bên bờ đông có ánh lửa. Bọn buôn lậu đấy, đừng lại gần một mình."]],
		["Cậu bé chăn dê", ["Lên tháp trên đỉnh nhìn thấy cả tàu ngoài khơi, bé tí như cái lá."]],
	],
	"dai_ngan/ban": [
		["Già làng", ["Người Làng Nhà Sàn ở rừng này từ đời ông bà. Rừng cho gì thì lấy nấy.", "Đền cổ phía đông nam không phải của chúng tôi dựng. Nó có trước cả làng."]],
		["Thợ săn Đại Ngàn", ["Lợn rừng trên này dữ lắm, thấy nó cúi đầu là phải né.", "Hải tặc dựng trại cạnh đền cổ. Chúng đào bới tìm vàng suốt mấy tháng nay."]],
		["Cô dệt vải", ["Đi theo lối mòn phía bắc là tới Thác Bạc. Nước đổ trắng như dải lụa."]],
		["Cậu bé Đại Ngàn", ["Trên Đỉnh Mây Ngàn có cái chòi. Trời quang thì thấy cả Chu Sa."]],
	],
	"vanh_ngoc/xom": [
		["Thợ lặn ngọc trai", ["Nước đầm trong, lặn một hơi là thấy đáy. Ngọc thì phải có duyên.", "Cồn Cát Trắng giữa đầm có xác tàu cũ. Từ cầu gỗ bơi ra một quãng là tới."]],
		["Bà vá lưới", ["Tàu lớn không vào được đầm đâu, cửa đầm hẹp lắm. Neo ngoài bến rồi đi bộ sang."]],
		["Ông lão Vành Ngọc", ["Bọn hải tặc dựng trại ở dải cát phía nam. Dân xóm chẳng ai dám qua đó."]],
	],
	"vach_gio/xom": [
		["Bà chăn cừu", ["Trên này gió thổi quanh năm. Cây nào mọc cao quá đầu người là gió bẻ.", "Đi đêm thì theo lối mòn mà đi. Lạc ra mép vách là không có tiếng kêu đâu."]],
		["Thợ cắt than bùn", ["Than bùn cắt mùa hè, phơi tới thu mới đốt được. Khói nó ám cả vào áo.", "Vòng Đá Đứng có từ đời nào không ai biết. Cừu cũng chẳng chịu vào giữa vòng."]],
		["Cô đan áo len", ["Mỗi nhà một kiểu vặn thừng. Người đi biển có mệnh hệ gì, nhìn áo là biết con nhà ai."]],
	],
	"vach_gio/tram": [
		["Ông trưởng trạm cá voi", ["Mỡ cá voi nấu trong hai cái chảo kia. Đèn đường ở các cảng lớn đều thắp bằng dầu của trạm này.", "Hàng dầu nặng, đường mòn thì dốc. Tàu nhỏ vào vụng chở là tiện nhất."]],
		["Thợ phóng lao", ["Nó lặn thì đếm tới một nghìn. Nó nổi lên ngay dưới xuồng thì khỏi đếm.", "Cổng xương kia là hàm con cá lớn nhất tôi từng thấy."]],
		["Chị nấu mỡ", ["Mùi này ngửi ba ngày là quen. Người trên xóm thì mười năm vẫn chưa quen."]],
	],
	"vuon_nho/giao": [
		["Cha xứ Chuông Vàng", ["Chuông này đúc bằng đồng nhặt từ một tàu đắm. Tiếng nó ấm hơn chuông nhà thờ lớn.", "Cửa nhà nguyện không khoá. Ai mệt thì vào ngồi, không phải đọc kinh."]],
		["Chị trồng cam", ["Cam trong sân trồng cho thuỷ thủ. Đi biển lâu mà thiếu nó là rụng hết răng."]],
	],
	"vuon_nho/nho": [
		["Bà chủ trang trại", ["Nho đồi phía tây ngọt hơn vì nắng chiều. Rượu để hầm đủ ba năm mới được mở.", "Đồi này đất khô, rễ nho phải ăn sâu. Cây khổ thì rượu mới ngon."]],
		["Người coi hầm rượu", ["Vào hầm thì nhớ cúi đầu. Trong đó hè hay đông cũng mát như nhau.", "Tháng nào cũng thiếu vài thùng. Bọn ở trại bờ bắc lấy chứ ai."]],
		["Anh tỉa nho", ["Tỉa tay phải, giữ tay trái, mắt nhìn chồi. Cứ thế từ sáng tới chiều."]],
	],
	"vuon_nho/xom": [
		["Ông ép dầu ô liu", ["Cây ô liu sau nhà già hơn cả cái cảng. Năm nào cũng còn sai quả.", "Lên Đỉnh Nắng Gắt thì đi qua trang trại nho. Nhớ mang theo nước."]],
		["Bà nướng bánh", ["Bột lấy ở Cối Xay Đồi Gió, dầu lấy trong xóm. Bánh nóng chấm dầu là đủ bữa."]],
		["Cậu bé chăn dê", ["Dê nhà cháu hay chui vào ruộng nho. Bà chủ bên đó đuổi cả dê lẫn cháu."]],
	],
}

var theme := ""
var world: Node
var terrain: BigTerrain
var seed_i := 0
var land_ext := Vector2.ZERO     # nửa khung bao phần đất (cục bộ), cho BigTerrain
var pois: Array = []             # {id, kind, name, pos (Vector2 cục bộ), map, ...}
var trails: Array = []           # [Vector2 a, Vector2 b, nửa rộng]
var veg_n := 900                 # số điểm thử rải cây mỗi ô 256 m
var veg_scale := 1.0
var built_ms := 0                # tổng thời gian dựng nhà cửa (kịch bản thử in ra)
var step_log: Array = []         # [tên bước, ms] từng bước dựng (kịch bản thử in ra)
var plan_ms := 0

var _stage := 0
var _strict := false             # đang rải đá núi lửa: clear_at() chừa cả khu đã quy hoạch
var _jobs: Array = []            # mesh đang tính ở luồng phụ (GeoKit.async_jobs)
var _steps: Array = []
var _lazy_t := 0.0
var _falls_mats: Array = []      # vật liệu thác, vũng nước: tạo lúc nạp game vì biên dịch hai shader này mất ~55 ms
var _market_n := 0               # số căn nhà chợ đã dựng (biến thể nhà đánh số theo đó)
var rushing := false             # đang dựng nốt ngay (ensure_built): việc nối tiếp cũng làm một mạch
var _poi_t := 0.0
var _seen := {}
var _wob_m := 120.0
var _hill := 30.0
var _rough := 0.0
var _peaks: Array = []           # [Vector2 tâm, cao, 2 * sigma^2, tầm (bình phương)]
var _ridge := FastNoiseLite.new()
var _falls: Array = []           # [Vector2 chỗ nước đổ, hướng xuôi, độ hạ, khe dài tới đâu (m)]
var _passes: PackedFloat32Array = PackedFloat32Array()
var _coves: Array = []           # đảo vách (moor): [góc giữa (rad), nửa rộng, vành chuyển] những cung bờ thoải
var fields: Array = []           # đảo nho (vine): ruộng nho [Vector2 tâm, hướng luống, dài, rộng]
var cliff_most := 4              # số vách đá quét tối đa mỗi ô 256 m
var _plant_kind: Array = Mainland.VEG_KIND       # loại cây 0..3 của veg_kind() -> nhóm loài VegLod
var _ring_phase := Vector2.ZERO
var _cone_r := 600.0
var _gflat := {}
var _gclear := {}
var _groad := {}
var _gearth := {}
var _gyard := {}
var _glate := {}
var _late_ready := false
# Bảng màu đất (sRGB) theo kiểu đảo.
var _c_sand := Color(0.87, 0.80, 0.63)
var _c_wet := Color(0.64, 0.58, 0.45)
var _c_grass := Color(0.32, 0.44, 0.21)
var _c_grass2 := Color(0.22, 0.33, 0.15)
var _c_woods := Color(0.17, 0.27, 0.11)
var _c_rock := Color(0.46, 0.44, 0.41)
var _c_dirt := Color(0.52, 0.42, 0.30)
var _c_earth := Color(0.55, 0.47, 0.35)
var _grass_k := 1.0


# ---------- Kế hoạch (lúc vào game) ----------

func setup(d: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	add_to_group("cam_land")
	def = d
	deferred = true
	name = str(d["id"])
	radius = float(d["r"])
	position = Vector3(float(d["x"]), 0.0, float(d["z"]))
	collision_layer = 1
	collision_mask = 0
	seed_i = int(d["seed"])
	_rng.seed = seed_i
	theme = str(d.get("theme", "trade"))
	biome = str(d.get("kind", ""))
	_plan_shape()
	_noise.seed = seed_i
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0 / 340.0
	_noise.fractal_octaves = 4
	_coast.seed = seed_i + 77
	_coast.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_coast.frequency = 1.0 / 620.0
	_bay.frequency = 1.0 / 330.0
	_forest.seed = seed_i + 191
	_forest.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_forest.frequency = 1.0 / 130.0
	_ridge.seed = seed_i + 233
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge.frequency = 1.0 / 170.0
	_plan_theme()
	if d.has("port"):
		has_port = true
		port_dir = Vector2.from_angle(deg_to_rad(float(d["port_angle"])))
		var raw := _find_shore(port_dir, true)
		town_center = port_dir * (raw - 42.0)
		shore_r = _find_shore(port_dir, false)
		var p1 := shore_r + 42.0
		var pe := port_dir * (p1 - 2.0)
		pier_end = Vector3(position.x + pe.x, PIER_Y, position.z + pe.y)
		var mo := port_dir * (p1 + 10.0)
		var side := Vector2(-port_dir.y, port_dir.x)
		mooring = Transform3D(Basis(Vector3.UP, atan2(side.x, side.y) + PI), Vector3(position.x + mo.x, 0.0, position.z + mo.y))
		_blocked.append([town_center, TOWN_R * 0.8])
		_roads.append([port_dir * (shore_r - 14.0), town_center - port_dir * 30.0])
		_clear(town_center, TOWN_R + 46.0)
		_clear(port_dir * (shore_r + 10.0), 40.0)
		_gadd_seg(_groad, port_dir * (shore_r - 14.0), town_center - port_dir * 30.0, 7.0)
		var b := 30.0
		while b <= quay_half + 30.0:
			for sg: float in [-1.0, 1.0]:
				_clear(town_center - port_dir * 6.0 + side * (b * sg), 62.0)
				if b >= 56.0 and b <= quay_half:
					_blocked.append([town_center - port_dir * 6.0 + side * (b * sg), 30.0])
			b += 26.0
	_plan_pois()
	for p: Dictionary in pois:
		if p["kind"] == "falls" and _falls_mats.is_empty():
			_make_falls_mats()
	if has_port:
		_plan_light()
	_plan_trails()
	Manor.plan(self)         # dinh thự ngoài phố (scripts/manor.gd): né phố, các nơi và lối mòn vừa xếp
	_build_outline()
	# Mặt đất là nút anh em (không phải con của đảo): apply_view_ranges / camera của đảo không đụng tới nó.
	terrain = BigTerrain.new()
	var host := get_parent() if get_parent() != null else (self as Node)
	host.add_child(terrain)
	terrain.position = position
	terrain.setup(self)
	plan_ms = int((Time.get_ticks_usec() - t0) / 1000.0)


func _plan_theme() -> void:
	_hill = float(def.get("h", 30.0))
	match theme:
		"trade":
			_wob_m = 125.0
			veg_n = 800
			_c_grass = Color(0.36, 0.45, 0.20)
			_c_grass2 = Color(0.30, 0.38, 0.16)
			_c_dirt = Color(0.60, 0.36, 0.25)
			_c_earth = Color(0.62, 0.42, 0.30)
			_c_rock = Color(0.50, 0.40, 0.36)
		"jungle":
			_wob_m = 135.0
			_rough = 26.0
			veg_n = 1250
			veg_scale = 1.15
			_c_grass = Color(0.24, 0.40, 0.17)
			_c_grass2 = Color(0.16, 0.30, 0.12)
			_c_woods = Color(0.11, 0.22, 0.09)
			_c_rock = Color(0.40, 0.41, 0.38)
		"volcano":
			_wob_m = 105.0
			_hill = 0.0
			veg_n = 620
			_grass_k = 0.0
			_c_sand = Color(0.30, 0.28, 0.27)
			_c_wet = Color(0.21, 0.20, 0.20)
			_c_rock = Color(0.13, 0.12, 0.12)
			_c_dirt = Color(0.24, 0.21, 0.19)
			_c_earth = Color(0.27, 0.24, 0.22)
			# Chân nón núi lửa dừng trước bờ ở mọi hướng.
			_cone_r = 1e9
			for i in 48:
				_cone_r = minf(_cone_r, extent(Vector2.from_angle(TAU * i / 48.0)))
			_cone_r = (_cone_r - _wob_m * 1.6) * 0.94
			_blocked.append([Vector2.ZERO, radius * 0.17])
			_clear(Vector2.ZERO, radius * 0.17)
		"atoll":
			_wob_m = 70.0
			_hill = 0.0
			veg_n = 700
			veg_scale = 1.1
			_grass_k = 0.55
			_c_sand = Color(0.93, 0.89, 0.76)
			_c_wet = Color(0.80, 0.76, 0.62)
			_c_grass = Color(0.42, 0.50, 0.24)
			_c_grass2 = Color(0.34, 0.44, 0.20)
			_ring_phase = Vector2(fmod(seed_i * 1.37, TAU), fmod(seed_i * 2.11, TAU))
			for a: float in def.get("passes", []):
				_passes.append(deg_to_rad(a))
		"moor":
			_wob_m = 120.0
			_rough = 9.0
			veg_n = 1500
			cliff_most = 9
			_plant_kind = [VegLod.PINE, VegLod.PINE, VegLod.PINE, VegLod.HEATH]
			_c_sand = Color(0.60, 0.57, 0.50)
			_c_wet = Color(0.40, 0.39, 0.36)
			_c_grass = Color(0.36, 0.41, 0.21)
			_c_grass2 = Color(0.35, 0.37, 0.215)
			_c_woods = Color(0.33, 0.30, 0.235)      # mảng thạch nam
			_c_rock = Color(0.40, 0.40, 0.39)
			_c_dirt = Color(0.40, 0.34, 0.26)
			_c_earth = Color(0.43, 0.38, 0.29)
			# Bờ thoải: trước bến (rộng hơn dãy phố) và các vụng khai trong "coves".
			if has_port or def.has("port"):
				_coves.append([deg_to_rad(float(def["port_angle"])), atan2(quay_half + 90.0, radius * 0.72), 0.24])
			for cv: Array in def.get("coves", []):
				_coves.append([deg_to_rad(float(cv[0])), deg_to_rad(float(cv[1])), 0.16])
		"vine":
			_wob_m = 120.0
			veg_n = 900
			_plant_kind = [VegLod.OLIVE, VegLod.CYPRESS, VegLod.CYPRESS, VegLod.BUSH]
			_c_sand = Color(0.88, 0.79, 0.61)
			_c_wet = Color(0.64, 0.56, 0.42)
			_c_grass = Color(0.43, 0.46, 0.22)
			_c_grass2 = Color(0.41, 0.43, 0.20)
			_c_woods = Color(0.36, 0.39, 0.19)
			_c_rock = Color(0.54, 0.49, 0.41)
			_c_dirt = Color(0.62, 0.48, 0.33)
			_c_earth = Color(0.60, 0.47, 0.32)
	for pk: Array in def.get("peaks", []):
		var dir := Vector2.from_angle(deg_to_rad(float(pk[0])))
		var c := dir * (extent(dir) * float(pk[1]))
		var sg := float(pk[3])
		_peaks.append([c, float(pk[2]), 2.0 * sg * sg, sg * sg * 9.0])
	# Khung bao phần đất: mép danh nghĩa + phần bờ uốn ra.
	var ex := 0.0
	var ez := 0.0
	for i in 96:
		var dr := Vector2.from_angle(TAU * i / 96.0)
		var e := extent(dr) + _wob_m * 0.2
		ex = maxf(ex, absf(dr.x) * e)
		ez = maxf(ez, absf(dr.y) * e)
	land_ext = Vector2(ex, ez)


# ---------- Độ cao ----------

## Khoảng cách (m) từ điểm cục bộ vào trong bờ ngoài: > 0 là trong đất, < 0 là ngoài biển. d = độ dài (x, z).
## Bờ uốn quanh mức extent - _wob_m nên đất luôn nằm trong extent(): near() / is_open_sea của world vẫn đúng.
func _sd(x: float, z: float, d: float) -> float:
	var e := extent(Vector2(x, z) / d) if d > 0.01 else radius
	var wob := (_coast.get_noise_2d(x, z) * 0.5 + _bay.get_noise_2d(x, z) * 0.7) * _wob_m
	if has_port and x * port_dir.x + z * port_dir.y > 0.0:
		var across := absf(z * port_dir.x - x * port_dir.y)
		wob *= lerpf(0.12, 1.0, smoothstep(quay_half * 1.0, quay_half * 1.55, across))
	return e - _wob_m + wob - d


## Điểm toàn cục cách bờ ngoài bao nhiêu mét về phía biển (> 0 là ngoài biển): cho người tìm đường (navigator.gd).
func sea_dist(gx: float, gz: float) -> float:
	var x := gx - position.x
	var z := gz - position.z
	return -_sd(x, z, sqrt(x * x + z * z))


func _raw_height(x: float, z: float) -> float:
	var d := sqrt(x * x + z * z)
	if d > bound + 150.0:
		return -10.0
	var s := _sd(x, z, d)
	if s <= -64.0:
		return -10.0
	if theme == "atoll":
		return _atoll_h(x, z, s)
	if s <= 0.0:
		return 0.3 - 10.3 * smoothstep(0.0, 64.0, -s)
	var h := 0.3 + 2.9 * smoothstep(0.0, 42.0, s)
	if theme == "volcano":
		return h + _cone_h(x, z, d, s)
	if theme == "moor":
		h = _cliff_h(x, z, s)
	var n := _noise.get_noise_2d(x, z) * 0.5 + 0.5
	h += pow(n, 1.6) * _hill * smoothstep(50.0, 400.0, s)
	if _rough > 0.0:
		var rg := 1.0 - absf(_ridge.get_noise_2d(x, z))
		h += rg * rg * _rough * smoothstep(110.0, 480.0, s)
	for pk: Array in _peaks:
		var c: Vector2 = pk[0]
		var dd := (x - c.x) * (x - c.x) + (z - c.y) * (z - c.y)
		if dd < float(pk[3]):
			h += float(pk[1]) * exp(-dd / float(pk[2])) * smoothstep(20.0, 260.0, s)
	if not _falls.is_empty():
		var f: Vector2 = _falls[0]
		var vx := x - f.x
		var vz := z - f.y
		var d2 := vx * vx + vz * vz
		var ft: float = _falls[3]
		if d2 < ft * ft:
			var fd: Vector2 = _falls[1]
			var along := vx * fd.x + vz * fd.y
			var across := vx * fd.y - vz * fd.x
			var k := exp(-across * across / 3600.0) * smoothstep(ft, 70.0, sqrt(d2))
			h -= float(_falls[2]) * smoothstep(-4.5, 4.5, along) * k
	return h


## Đảo vách: bờ dựng đứng từ mép nước lên cao nguyên (24-38 m); riêng cung trước bến và các vụng thì thoải thành thung lũng.
func _cliff_h(x: float, z: float, s: float) -> float:
	var top := 24.0 + 14.0 * (_forest.get_noise_2d(x * 0.35, z * 0.35) * 0.5 + 0.5)
	var h := 0.3 + top * smoothstep(1.0, 25.0, s)
	var k := _cove_k(atan2(z, x))
	if k > 0.0:
		h = lerpf(h, 0.3 + 2.9 * smoothstep(0.0, 42.0, s) + (top - 2.9) * smoothstep(52.0, 330.0, s), k)
	return h


## 1 = giữa cung bờ thoải, 0 = vách.
func _cove_k(ang: float) -> float:
	var k := 0.0
	for c: Array in _coves:
		var da := absf(wrapf(ang - float(c[0]), -PI, PI)) - float(c[1])
		k = maxf(k, smoothstep(float(c[2]), 0.0, da))
	return k


## Nón núi lửa quanh tâm đảo: miệng tròn (bán kính 0,13 r) lõm xuống hồ dung nham, sườn sần sùi.
func _cone_h(x: float, z: float, d: float, s: float) -> float:
	var H := float(def["h"])
	var rim_r := radius * 0.13
	var cone := pow(clampf(1.0 - d / _cone_r, 0.0, 1.0), 1.3) * H
	if d < rim_r:
		var rim_h := pow(1.0 - rim_r / _cone_r, 1.3) * H
		cone = rim_h - smoothstep(0.0, 0.65, 1.0 - d / rim_r) * H * 0.2
	var n := _noise.get_noise_2d(x, z) * 7.0 * smoothstep(rim_r * 1.2, rim_r * 2.6, d)
	var rg := 1.0 - absf(_ridge.get_noise_2d(x, z))
	return (cone + n + rg * rg * 9.0 * smoothstep(rim_r * 1.5, rim_r * 3.0, d)) * smoothstep(0.0, 170.0, s)


## Bề rộng dải đất của vành san hô theo góc (m): chỗ rộng chỗ hẹp, phình ra quanh bến.
func _ring_w(ang: float) -> float:
	var w := 170.0 + 60.0 * sin(2.0 * ang + _ring_phase.x) + 34.0 * sin(5.0 * ang + _ring_phase.y)
	if has_port:
		var da := absf(wrapf(ang - port_dir.angle(), -PI, PI))
		w = lerpf(w, 350.0, smoothstep(0.62, 0.30, da))
	return w


func _atoll_h(x: float, z: float, s: float) -> float:
	if s <= 0.0:
		return 0.3 - 10.3 * smoothstep(0.0, 64.0, -s)
	var ang := atan2(z, x)
	var w := _ring_w(ang)
	var h: float
	if s >= w:
		# Trong đầm: nông ven bờ, giữa đầm sâu hơn.
		h = 0.3 - 3.6 * smoothstep(0.0, 60.0, s - w) - 2.6 * smoothstep(130.0, 420.0, s - w)
	else:
		var u := minf(s, w - s)
		h = 0.3 + 2.7 * smoothstep(0.0, 38.0, u)
		h += (_noise.get_noise_2d(x * 2.0, z * 2.0) * 0.5 + 0.5) * float(def["h"]) * smoothstep(30.0, 95.0, u)
	# Cửa đầm: lạch sâu cắt ngang vành.
	for pa: float in _passes:
		var da := absf(wrapf(ang - pa, -PI, PI))
		if da < 0.16:
			h = minf(h, lerpf(-5.2, h, smoothstep(0.055, 0.15, da)))
	return h


## Độ cao mặt đất tại điểm cục bộ (đã san nền). Chỉ đọc dữ liệu đã chốt: gọi được từ luồng phụ.
func th(x: float, z: float) -> float:
	var h := _raw_height(x, z)
	if has_port:
		var lx := x - town_center.x
		var lz := z - town_center.y
		if lx * lx + lz * lz < 90000.0:
			var d := sqrt(lx * lx + lz * lz)
			if d < TOWN_R:
				h = lerpf(h, TOWN_H, smoothstep(TOWN_R, TOWN_R * 0.55, d))
			var a := lx * port_dir.x + lz * port_dir.y
			var b := absf(lz * port_dir.x - lx * port_dir.y)
			var out_d := Vector2(maxf(b - quay_half, 0.0), maxf(maxf(-36.0 - a, a - 22.0), 0.0)).length()
			if out_d < 24.0 and h > 0.6:
				h = lerpf(h, TOWN_H, smoothstep(24.0, 0.0, out_d) * smoothstep(0.6, 2.0, h))
	var fl: Variant = _gflat.get(Vector2i(floori(x / GCELL), floori(z / GCELL)))
	if fl != null:
		for f: Array in fl:
			var c: Vector2 = f[0]
			var R: float = f[1]
			var dd := (x - c.x) * (x - c.x) + (z - c.y) * (z - c.y)
			if dd < R * R:
				h = lerpf(h, float(f[2]), smoothstep(R, float(f[3]), sqrt(dd)))
	return h


func height_local(x: float, z: float) -> float:
	return th(x, z)


func height_at(gx: float, gz: float) -> float:
	var x := gx - position.x
	var z := gz - position.z
	if x * x + z * z > (bound + 160.0) * (bound + 160.0):
		return -30.0
	return th(x, z)


func _mesh_height(x: float, z: float) -> float:
	return th(x, z)


func ground_y(gx: float, gz: float) -> float:
	return terrain.surface_height(gx - position.x, gz - position.z)


## Chỗ này mọc gì (scripts/grass_field.gd): như Island nhưng lưới đất do big_terrain.gd dựng dần.
func cover_prep(_gx: float, _gz: float) -> void:
	pass


func cover_at(gx: float, gz: float) -> Color:
	Island.cov_stone = 0.0
	var x := gx - position.x
	var z := gz - position.z
	var r := terrain.cover_mix(x, z)
	if r.r < 0.35:
		Island.cov_stone = 0.0
		return Color(r.r, 0, 0, 0)
	if veg_blocked(x, z, 0.3, true):
		Island.cov_stone = 0.0
		return Color(r.r, 0, 0, 0)
	if _grass_k <= 0.0:
		r.g = 0.0
		r.a = 0.0
	return r


## Bán kính bờ ngoài theo một hướng (giải lặp, không dò từng mét): chỗ độ cao ~0,3.
func coast_r(dir: Vector2) -> float:
	var r := extent(dir)
	for i in 5:
		r += _sd(dir.x * r, dir.y * r, r)
	return r


func _build_outline() -> void:
	for i in 160:
		var dir := Vector2.from_angle(TAU * i / 160.0)
		var r := coast_r(dir)
		outline.append(Vector2(position.x + dir.x * r, position.z + dir.y * r))


# ---------- Lưới tra nhanh ----------

static func _gadd(grid: Dictionary, c: Vector2, r: float, item: Variant) -> void:
	for cx in range(floori((c.x - r) / GCELL), floori((c.x + r) / GCELL) + 1):
		for cz in range(floori((c.y - r) / GCELL), floori((c.y + r) / GCELL) + 1):
			var k := Vector2i(cx, cz)
			if not grid.has(k):
				grid[k] = []
			(grid[k] as Array).append(item)


static func _gadd_seg(grid: Dictionary, a: Vector2, b: Vector2, half_w: float) -> void:
	_gadd(grid, (a + b) * 0.5, a.distance_to(b) * 0.5 + half_w + 6.0, [a, b, half_w])


## San phẳng quanh c: phẳng hẳn trong bán kính r_in (mặc định 0,62 r), hoà dần vào đất tự nhiên tới r.
## Trên sườn dốc thì cho vành hoà rộng (r lớn hơn r_in nhiều) để mép nền thoai thoải, người đi bộ lên được.
func _flat(c: Vector2, r: float, h: float, r_in := -1.0) -> void:
	_gadd(_gflat, c, r, [c, r, h, r_in if r_in > 0.0 else r * 0.62])


func _clear(c: Vector2, r: float) -> void:
	_gadd(_gclear, c, r, [c, r])


## Chỗ không rải cây / cỏ: khu đã chừa lúc lập kế hoạch, lối mòn; late = cả nhà cửa đã dựng (ô 256 m).
func veg_blocked(x: float, z: float, r: float, late := false) -> bool:
	var k := Vector2i(floori(x / GCELL), floori(z / GCELL))
	var lst: Variant = _gclear.get(k)
	if lst != null:
		for c: Array in lst:
			var o: Vector2 = c[0]
			var rr := float(c[1]) + r
			if (x - o.x) * (x - o.x) + (z - o.y) * (z - o.y) < rr * rr:
				return true
	var rl: Variant = _groad.get(k)
	if rl != null:
		var p := Vector2(x, z)
		for sg: Array in rl:
			if _seg_dist(p, sg[0], sg[1]) < float(sg[2]) + r + 0.8:
				return true
	if late and _late_ready:
		var ll: Variant = _glate.get(k)
		if ll != null:
			for c2: Array in ll:
				var o2: Vector2 = c2[0]
				var r2 := float(c2[1]) + r
				if (x - o2.x) * (x - o2.x) + (z - o2.y) * (z - o2.y) < r2 * r2:
					return true
	return false


## Ghi thân cây của một ô địa hình vào lưới chướng ngại của đảo (thú, dân, kịch bản thử xuyên vật thể).
func note_tree(shape: Shape3D, xf: Transform3D) -> void:
	var keep := _tag
	_tag = "cay_rung"
	_note_obstacle(shape, xf)
	_tag = keep


# ---------- Màu đất, cây ----------

## Màu mặt đất (sRGB, alpha < 1 = lớp đất nện) tại điểm cục bộ. Gọi được từ luồng phụ.
func tcol(x: float, z: float, h: float, slope: float) -> Color:
	var dn := _coast.get_noise_2d(x * 9.0, z * 9.0)
	var c := _c_wet.lerp(_c_sand, smoothstep(-0.5, 0.8, h))
	if _grass_k > 0.0:
		var g := _c_grass.lerp(_c_grass2, smoothstep(8.0, 30.0, h))
		g = g.lerp(_c_woods, smoothstep(0.02, 0.32, _forest.get_noise_2d(x, z)) * smoothstep(4.0, 9.0, h) * 0.75)
		c = c.lerp(g, smoothstep(2.9, 4.6, h + dn * 1.2) * _grass_k)
	c = c.lerp(_c_rock, smoothstep(0.16, 0.34, slope))
	match theme:
		"jungle":
			c = c.lerp(_c_rock, smoothstep(150.0, 200.0, h + dn * 10.0) * 0.8)
		"volcano":
			var kv := smoothstep(4.0, 16.0, h)
			c = c.lerp(Color(0.20, 0.18, 0.17).lerp(Color(0.12, 0.11, 0.11), smoothstep(0.2, 0.5, slope)), kv)
			var rv := sqrt(x * x + z * z) / radius
			c = c.lerp(Color(0.38, 0.12, 0.06), smoothstep(0.24, 0.13, rv) * 0.7)
		"atoll":
			if h < 0.4:
				c = Color(0.94, 0.90, 0.78).lerp(Color(0.80, 0.78, 0.66), smoothstep(-1.0, -5.0, h))
		"moor":
			# Chỗ gió quật trơ đá, đỉnh cao nhiều đá hơn.
			c = c.lerp(_c_rock, smoothstep(0.30, 0.62, _ridge.get_noise_2d(x * 1.3 + 90.0, z * 1.3)) * smoothstep(18.0, 60.0, h) * 0.85)
		"vine":
			# Đất vàng lộ ra từng khoảnh, ruộng nho xới đất.
			c = c.lerp(_c_dirt, smoothstep(0.30, 0.62, _ridge.get_noise_2d(x * 0.8, z * 0.8)) * smoothstep(5.0, 12.0, h) * 0.40)
			for fd: Array in fields:
				var q: Vector2 = Vector2(x, z) - (fd[0] as Vector2)
				var fx: Vector2 = fd[1]
				var fe := maxf(absf(q.dot(fx)) - float(fd[2]) * 0.5, absf(q.dot(fx.orthogonal())) - float(fd[3]) * 0.5)
				if fe < 3.0:
					c = c.lerp(_c_dirt, smoothstep(3.0, -1.5, fe) * 0.6)
		"trade":
			# Đất đồi đỏ lộ ra từng mảng.
			c = c.lerp(_c_dirt, smoothstep(0.25, 0.6, _ridge.get_noise_2d(x * 0.7, z * 0.7)) * smoothstep(5.0, 12.0, h) * 0.45)
	var dw := 0.0
	var p2 := Vector2(x, z)
	if has_port:
		var wt := smoothstep(TOWN_R * 0.72, TOWN_R * 0.45, p2.distance_to(town_center)) * 0.92
		if wt > 0.0:
			c = c.lerp(_c_earth, wt)
			dw = wt
	var k2 := Vector2i(floori(x / GCELL), floori(z / GCELL))
	var el: Variant = _gearth.get(k2)
	if el != null:
		for ez: Array in el:
			var we := smoothstep(float(ez[1]), float(ez[2]), p2.distance_to(ez[0])) * float(ez[3])
			if we > 0.0:
				c = c.lerp(_c_earth, we)
				dw = maxf(dw, we)
	var rl: Variant = _groad.get(k2)
	if rl != null:
		for sg: Array in rl:
			var wd := smoothstep(float(sg[2]) + 1.6, float(sg[2]) - 0.6, _seg_dist(p2, sg[0], sg[1])) * 0.85
			if wd > 0.0:
				c = c.lerp(_c_dirt, wd)
				dw = maxf(dw, wd)
	var yl: Variant = _gyard.get(k2)
	if yl != null:
		for y: Array in yl:
			var o: Vector2 = y[0]
			var g2: Vector2 = y[1]
			var w := smoothstep(CAMP_R + 5.0, CAMP_R - 2.0, p2.distance_to(o))
			w = maxf(w, smoothstep(5.5, 1.5, _seg_dist(p2, o + g2 * CAMP_R, o + g2 * (CAMP_R + 22.0))))
			if w > 0.0:
				c = c.lerp(_c_dirt, w * 0.9)
				dw = maxf(dw, w * 0.92)
	c.a = 1.0 - dw
	return c


func _ground_color(x: float, z: float, h: float, slope: float) -> Color:
	return tcol(x, z, h, slope)


## Chỗ (cục bộ) có trống bán kính r cho một vách đá không (big_terrain.gd, luồng phụ).
func cliff_ok(x: float, z: float, r: float) -> bool:
	return not veg_blocked(x, z, r, true)


## Độ che nền của rừng (0..1), liền mạch giữa các ô (big_terrain.gd). Gọi được từ luồng phụ.
func wood_shade(x: float, z: float, h: float) -> float:
	if _grass_k <= 0.0 or h < 4.0 or theme == "moor" or veg_blocked(x, z, 2.0, true):
		return 0.0
	return smoothstep(0.02, 0.32, _forest.get_noise_2d(x, z)) * 0.5


## Nhóm loài (VegLod) của một loại cây 0..3 do veg_kind() trả về.
func plant_of(kind: int) -> int:
	return _plant_kind[kind]


## Loại cây / đá (chỉ số trong Mainland.VEG: 0, 1 cây lá; 2 dừa; 3 bụi; 4 đá) cho một điểm thử, -1 = không.
func veg_kind(x: float, z: float, h: float, slope: float, roll: float) -> int:
	var fk := smoothstep(0.02, 0.32, _forest.get_noise_2d(x, z))
	match theme:
		"volcano":
			if roll > 0.9 and h > 1.5:
				return 4
			if h < 9.0 and h > 2.2 and roll < 0.025:
				return 3
			return -1
		"atoll":
			if h < 1.7 or slope > 0.5:
				return -1
			if roll < 0.2:
				return 2
			if roll < 0.3 and h > 2.4:
				return 3
			return 4 if roll > 0.992 else -1
		"moor":
			if h < 3.2:
				return 4 if roll > 0.985 else -1
			# Thông lùn chỉ mọc thành khoảnh trong thung lũng khuất gió; còn lại là thạch nam và đá.
			if slope < 0.5 and h < 34.0 and _cove_k(atan2(z, x)) > 0.6 and _ridge.get_noise_2d(x * 0.9, z * 0.9 + 400.0) > 0.22 and roll < 0.16:
				return 0
			if roll > 0.975:
				return 4
			return 3 if slope < 0.7 and roll < lerpf(0.03, 0.50, fk) else -1
		"vine":
			if h > 4.6 and slope < 0.55:
				if roll < lerpf(0.012, 0.20, fk):
					return 0
				if roll > 0.988:
					return 1
			if h > 2.6 and slope < 0.7 and roll > 0.90 and roll < 0.95:
				return 3
			return 4 if roll > 0.975 and roll < 0.988 and (slope > 0.2 or h < 3.0 or h > 60.0) else -1
	if h < 12.0 and h > 1.5 and slope < 0.45 and roll < (0.1 if h < 5.0 else 0.03):
		return 2
	if h > 3.6 and slope < 0.62:
		var p_tree := lerpf(0.26, 0.74, fk) if theme == "jungle" else lerpf(0.03, 0.5, fk)
		if roll < p_tree:
			return 0 if _ridge.get_noise_2d(x * 1.7, z * 1.7) > -0.1 + (fk - 0.5) * 0.6 else 1
		if roll < p_tree + 0.05 + fk * 0.1:
			return 3
	if roll > 0.968 and (slope > 0.22 or h > 110.0 or h < 2.4):
		return 4
	return -1


## Cây thô nhìn từ xa (khối 1024 m): chỉ loại 0..2.
func veg_far(x: float, z: float, h: float, slope: float, roll: float) -> int:
	if slope > 0.6:
		return -1
	match theme:
		"volcano":
			return -1
		"atoll":
			return 2 if h > 1.7 and roll < 0.3 else -1
		"moor":
			return 0 if h > 3.2 and h < 34.0 and slope < 0.5 and _cove_k(atan2(z, x)) > 0.6 and _ridge.get_noise_2d(x * 0.9, z * 0.9 + 400.0) > 0.22 and roll < 0.7 else -1
		"vine":
			if h < 4.6 or slope > 0.55:
				return -1
			return 1 if roll > 0.95 else (0 if roll < lerpf(0.05, 0.75, smoothstep(0.02, 0.32, _forest.get_noise_2d(x, z))) else -1)
	var fk := smoothstep(0.02, 0.32, _forest.get_noise_2d(x, z))
	if h > 3.6 and roll < fk * 0.95 + (0.3 if theme == "jungle" else 0.04):
		return 0 if _ridge.get_noise_2d(x * 1.7, z * 1.7) > -0.1 + (fk - 0.5) * 0.6 else 1
	if h < 12.0 and roll < 0.14:
		return 2
	return -1


# ---------- Vị trí các nơi ----------

func poi(id: String) -> Dictionary:
	for p: Dictionary in pois:
		if p["id"] == id:
			return p
	return {}


## Vị trí toàn cục (trên mặt đất) của một nơi; Vector3.ZERO nếu không có.
func poi_pos(id: String) -> Vector3:
	var p := poi(id)
	if p.is_empty():
		return Vector3.ZERO
	var l: Vector2 = p["pos"]
	return Vector3(position.x + l.x, th(l.x, l.y), position.z + l.y)


func _spec_pos(sp: Dictionary) -> Vector2:
	if sp.has("port"):
		var pr: Array = sp["port"]
		return _cp(float(pr[0]), float(pr[1]))
	if sp.has("at"):
		var at: Array = sp["at"]
		return Vector2(float(at[0]), float(at[1]))
	var ang := deg_to_rad(float(sp.get("a", 0.0)))
	var dir := Vector2.from_angle(ang)
	var cr := coast_r(dir)
	if sp.has("in"):
		return dir * (cr - float(sp["in"]))
	if sp.has("lag"):
		return dir * (cr - _ring_w(ang) + float(sp["lag"]))
	if bool(sp.get("mid", false)):
		return dir * (cr - _ring_w(ang) * 0.5)
	return dir * (cr * float(sp.get("f", 0.5)))


## Dời p tới chỗ gần đó có độ cao gốc trong khoảng cho phép và thoải nhất.
func _settle(p: Vector2, lo: float, hi: float) -> Vector2:
	var best := p
	var best_s := -1e9
	for k in 4:
		for i in (1 if k == 0 else 8):
			var q := p + Vector2.from_angle(TAU * i / 8.0 + k * 0.4) * (k * 26.0)
			var h := _raw_height(q.x, q.y)
			if h < lo or h > hi:
				continue
			var sl := maxf(absf(_raw_height(q.x + 8.0, q.y) - h), absf(_raw_height(q.x, q.y + 8.0) - h)) / 8.0
			var s := -sl * 60.0 - k * 1.5
			if s > best_s:
				best_s = s
				best = q
		if best_s > -6.0:
			break
	return best


## Chỗ đặt thác: điểm gần p nhất có sườn thoải vừa phải (đủ dốc cho nước đổ xuôi, đủ thoải để người đi bộ
## từ dưới lên tới chân thác), không gồ ghề, chưa có nơi nào khác. Trả [mép vách, hướng nước đổ, độ dốc].
func _falls_site(p: Vector2) -> Array:
	var best: Array = []
	var best_s := 1e9
	for k in 12:
		for i in (1 if k == 0 else 12):
			var q := p + Vector2.from_angle(TAU * i / 12.0 + k * 0.37) * (k * 24.0)
			var h := _raw_height(q.x, q.y)
			if h < 38.0 or h > 150.0 or veg_blocked(q.x, q.y, 60.0):
				continue
			var dir := Vector2.RIGHT
			var lo := 1e9
			var rough := 0.0
			for j in 12:
				var d := Vector2.from_angle(TAU * j / 12.0)
				var hj := _raw_height(q.x + d.x * 34.0, q.y + d.y * 34.0)
				if hj < lo:
					lo = hj
					dir = d
				rough = maxf(rough, absf(_raw_height(q.x + d.x * 14.0, q.y + d.y * 14.0) - h) / 14.0)
			var s := (h - lo) / 34.0
			# Đoạn hạ lưu kế tiếp và hai bên vũng nước cũng phải thoải.
			var s2 := (lo - _raw_height(q.x + dir.x * 64.0, q.y + dir.y * 64.0)) / 30.0
			var sd := dir.orthogonal()
			var pc := q + dir * 17.0
			var hp := _raw_height(pc.x, pc.y)
			var cross := maxf(absf(_raw_height(pc.x + sd.x * 22.0, pc.y + sd.y * 22.0) - hp), absf(_raw_height(pc.x - sd.x * 22.0, pc.y - sd.y * 22.0) - hp)) / 22.0
			var pen := maxf(s - 0.24, 0.0) + maxf(0.09 - s, 0.0) + maxf(rough - 0.34, 0.0) + maxf(s2 - 0.30, 0.0) + maxf(-0.04 - s2, 0.0) + maxf(cross - 0.28, 0.0)
			var sc := pen * 400.0 + k
			if sc < best_s:
				best_s = sc
				best = [q, dir, s]
		if best_s < 12.0:
			break          # đã có chỗ đạt mọi điều kiện ở vòng này hoặc vòng trong
	if best.is_empty():
		return [p, Vector2.RIGHT, 0.2]
	return best


func _avg_h(p: Vector2, r: float) -> float:
	var sum := _raw_height(p.x, p.y)
	for i in 8:
		var q := p + Vector2.from_angle(TAU * i / 8.0) * r
		sum += _raw_height(q.x, q.y)
	return sum / 9.0


func _plan_pois() -> void:
	var camp_i := 0
	for sp: Dictionary in def.get("pois", []):
		var kind := str(sp["kind"])
		var p := _spec_pos(sp)
		if sp.has("h"):
			var hr: Array = sp["h"]
			p = _settle(p, float(hr[0]), float(hr[1]))
		var e := {"id": str(sp["id"]), "kind": kind, "name": str(sp.get("name", "")), "pos": p, "map": bool(sp.get("map", false)), "spec": sp, "r": 20.0}
		match kind:
			"market":
				var hm := clampf(_avg_h(p, 40.0), 3.6, 16.0)
				_flat(p, 70.0, hm)
				_clear(p, 68.0)
				_gadd(_gearth, p, 60.0, [p, 54.0, 34.0, 0.8])
				_blocked.append([p, 56.0])
				e["r"] = 60.0
			"hamlet":
				_flat(p, 52.0, clampf(_avg_h(p, 28.0), 3.6, 60.0))
				_clear(p, 50.0)
				_gadd(_gearth, p, 40.0, [p, 36.0, 20.0, 0.7])
				_blocked.append([p, 42.0])
				e["r"] = 45.0
			"stilt":
				if not bool(sp.get("shore", false)):
					_flat(p, 40.0, clampf(_avg_h(p, 22.0), 3.2, 60.0))
					_gadd(_gearth, p, 30.0, [p, 26.0, 14.0, 0.6])
				_clear(p, 40.0)
				_blocked.append([p, 34.0])
				e["r"] = 38.0
			"camp":
				_flat(p, CAMP_R * 1.7, maxf(_avg_h(p, CAMP_R * 0.75), 2.9))
				_clear(p, CAMP_R + 13.0)
				_blocked.append([p, CAMP_R + 3.5])
				_camp_yards.append([p, _camp_gate(p)])
				_gadd(_gyard, p, CAMP_R + 30.0, [p, _camp_gate(p)])
				e["camp"] = camp_i
				camp_i += 1
			"tower":
				# Đỉnh đồi: lấy chỗ cao nhất quanh đó rồi san một khoảnh nhỏ.
				var top := p
				var top_h := _raw_height(p.x, p.y)
				for i in 16:
					var q := p + Vector2.from_angle(TAU * i / 16.0) * (30.0 if i % 2 == 0 else 60.0)
					var hq := _raw_height(q.x, q.y)
					if hq > top_h:
						top_h = hq
						top = q
				p = top
				e["pos"] = p
				_flat(p, 12.0, _raw_height(p.x, p.y) - 0.6)
				_clear(p, 11.0)
				_blocked.append([p, 8.0])
			"ruins":
				_flat(p, 58.0, _avg_h(p, 14.0), 20.0)
				# Chỗ tường hở làm cổng quay về nơi đầu tiên có lối mòn nối tới (mặc định: về phía tâm đảo).
				var gd := -p.normalized()
				for t: Variant in def.get("trails", []):
					if t is Array and (str(t[0]) == str(sp["id"]) or str(t[1]) == str(sp["id"])):
						var o := poi(str(t[1]) if str(t[0]) == str(sp["id"]) else str(t[0]))
						if not o.is_empty():
							gd = ((o["pos"] as Vector2) - p).normalized()
							break
				e["dir"] = gd
				_clear(p, 30.0)
				_blocked.append([p, 24.0])
				e["r"] = 30.0
			"cave":
				# Cửa hang quay xuống dốc.
				var dir := Vector2.RIGHT
				var low := 1e9
				for i in 12:
					var dq := Vector2.from_angle(TAU * i / 12.0)
					var hq2 := _raw_height(p.x + dq.x * 16.0, p.y + dq.y * 16.0)
					if hq2 < low:
						low = hq2
						dir = dq
				e["dir"] = dir
				_flat(p, 20.0, _avg_h(p, 6.0))
				_clear(p, 20.0)
				_blocked.append([p, 16.0])
			"fort":
				_flat(p, FORT_R + 12.0, FORT_H)
				_clear(p, FORT_R + 10.0)
				_blocked.append([p, FORT_R + 4.0])
				_gadd(_gearth, p, FORT_R + 6.0, [p, FORT_R + 4.0, FORT_R * 0.7, 0.85])
				e["dir"] = p.normalized()
				e["r"] = FORT_R
			"falls":
				# Tìm sườn thoải gần đó; nước đổ xuôi theo sườn (hướng dốc xuống), người đi bộ từ dưới lên tới chân thác.
				var fs := _falls_site(p)
				p = fs[0]
				e["pos"] = p
				var fdir: Vector2 = fs[1]
				e["dir"] = fdir
				# Khe thác khoét sâu 21 m, nông dần về phía hạ lưu: sườn càng thoải thì khe càng dài, để đáy khe luôn
				# xuôi xuống chứ không thành lòng chảo kín.
				_falls = [p, fdir, 21.0, clampf(70.0 + 21.0 / maxf(float(fs[2]), 0.07) * 1.25, 160.0, 320.0)]
				_flat(p + fdir * 17.0, 26.0, _raw_height(p.x + fdir.x * 17.0, p.y + fdir.y * 17.0), 9.5)
				_clear(p + fdir * 12.0, 24.0)
				_blocked.append([p + fdir * 12.0, 22.0])
				e["r"] = 30.0
			"cay":
				_flat(p, 44.0, 1.9)
				_clear(p, 14.0)
				_blocked.append([p, 14.0])
				e["r"] = 26.0
			"wreck":
				_clear(p, 34.0)
				_blocked.append([p, 30.0])
				e["r"] = 30.0
			"view":
				_flat(p, 10.0, maxf(_raw_height(p.x, p.y), 2.6))
				_clear(p, 9.0)
				_blocked.append([p, 8.0])
			"jetty":
				_clear(p, 16.0)
				e["dir"] = p.normalized()
			"crater":
				e["r"] = radius * 0.16
			"circle":
				_flat(p, 46.0, _avg_h(p, 14.0), 17.0)
				_clear(p, 19.0)
				_blocked.append([p, 17.0])
				e["r"] = 20.0
			"abbey", "mission", "winery", "mill":
				# [bán kính phẳng, vành hoà, chừa cây, r]
				var z4: Array = {"abbey": [29.0, 62.0, 33.0, 32.0], "mission": [30.0, 62.0, 34.0, 33.0], "winery": [31.0, 64.0, 33.0, 32.0], "mill": [18.5, 46.0, 22.0, 21.0]}[kind]
				_flat(p, z4[1], clampf(_avg_h(p, 20.0), 3.6, 90.0), z4[0])
				_clear(p, z4[2])
				_blocked.append([p, float(z4[0]) + 2.0])
				e["r"] = z4[3]
				e["dir"] = _first_dir(p, str(sp["id"]))
				if kind != "abbey":
					_gadd(_gearth, p, z4[0], [p, z4[0], float(z4[0]) * 0.55, 0.6])
				if kind == "winery":
					_plan_fields(p, e["dir"])
			"whaling":
				_flat(p, 52.0, 2.9, 25.0)
				_clear(p, 34.0)
				_blocked.append([p, 29.0])
				_gadd(_gearth, p, 30.0, [p, 28.0, 14.0, 0.7])
				e["dir"] = p.normalized()
				e["r"] = 31.0
		pois.append(e)


## Hướng từ p về nơi đầu tiên có lối mòn nối tới (cảng hoặc nơi đã xếp trước đó); không có thì về tâm đảo.
func _first_dir(p: Vector2, id: String) -> Vector2:
	for t: Variant in def.get("trails", []):
		if t is Array and (str(t[0]) == id or str(t[1]) == id):
			var o := str(t[1]) if str(t[0]) == id else str(t[0])
			if o == "port":
				return (_cp(52.0, 0.0) - p).normalized()
			if not poi(o).is_empty():
				return ((poi(o)["pos"] as Vector2) - p).normalized()
	return -p.normalized()


## Ruộng nho quanh sân trang trại: sáu thửa chữ nhật, luống chạy xuôi về phía sân, chừa đường xe giữa các thửa.
func _plan_fields(c: Vector2, dir: Vector2) -> void:
	for k in 6:
		var u := dir.rotated(PI / 3.0 * (k + 0.5))
		var q := c + u * 66.0
		var lo := 1e9
		var hi := -1e9
		for j in 8:
			var p := q + Vector2.from_angle(TAU * j / 8.0) * 26.0
			lo = minf(lo, _raw_height(p.x, p.y))
			hi = maxf(hi, _raw_height(p.x, p.y))
		if lo < 3.4 or hi - lo > 20.0:
			continue
		fields.append([q, u, 44.0, 40.0])
		_clear(q, 30.0)
		_blocked.append([q, 29.0])


## Mũi đất cho hải đăng của cảng: chọn chỗ bờ nhô ra nhất hai bên cảng rồi đắp một ụ đất cao sát mép nước
## (Settlement._lighthouse_site chỉ nhận chỗ cao trên 2,2 m cách bờ 10 m; bãi cát thoải của đảo lớn không có).
func _plan_light() -> void:
	var oa := port_dir.angle()
	var best := Vector2.ZERO
	var best_s := -1e9
	for i in 48:
		var da := lerpf(0.42, 1.25, float(i / 2) / 23.0) * (1.0 if i % 2 == 0 else -1.0)
		var dir := Vector2.from_angle(oa + da)
		var r := coast_r(dir)
		var c := dir * (r - (46.0 if theme == "moor" else 11.0))      # đảo vách: đèn đứng trên mép vách, không đục bờ
		if theme == "moor" and _cove_k(dir.angle()) > 0.0:
			continue
		if c.distance_to(town_center) < quay_half + 90.0 or _raw_height(c.x, c.y) < 0.3:
			continue
		var clash := false
		for p: Dictionary in pois:
			if c.distance_to(p["pos"]) < float(p["r"]) + 40.0:
				clash = true
		if clash:
			continue
		var s := r - (coast_r(dir.rotated(0.09)) + coast_r(dir.rotated(-0.09))) * 0.5 - absf(da) * 12.0
		if s > best_s:
			best_s = s
			best = c
	if best_s < -1e8:
		return
	_flat(best, 24.0, _avg_h(best, 9.0) if theme == "moor" else 4.2, 13.0 if theme == "moor" else -1.0)
	_clear(best, 22.0)
	pois.append({"id": "hai_dang", "kind": "light", "name": "", "pos": best, "map": false, "spec": {}, "r": 14.0})


## Đầu lối mòn ở nơi id; toward = vị trí đầu kia của lối (để biết lối tới từ hướng nào).
func _trail_end(id: String, toward := Vector2.INF) -> Vector2:
	if id == "port":
		return _cp(52.0, 0.0)
	var p := poi(id)
	if p.is_empty():
		return Vector2.ZERO
	var c: Vector2 = p["pos"]
	if p["kind"] == "camp":
		return c + _camp_gate(c) * (CAMP_R + 20.0)
	# Lối mòn dừng trước cửa hang / cổng pháo đài (phía đất liền) / vũng thác, không đâm vào lưng công trình.
	match str(p["kind"]):
		"cave":
			return c + (toward - c).normalized() * CAVE_R if _behind_cave(p, toward) else c + (p["dir"] as Vector2) * 15.0
		"fort":
			return c - (p["dir"] as Vector2) * (FORT_R + 2.0)
		"falls":
			return c + (p["dir"] as Vector2) * 32.0
		"ruins":
			# Lối tới từ phía cổng thì dẫn tới trước cổng; lối từ phía khác dừng ngoài vòng tường đổ.
			var gd: Vector2 = p["dir"]
			var td := gd if toward == Vector2.INF else (toward - c).normalized()
			return c + (gd if td.dot(gd) > 0.5 else td) * 21.0
		"circle", "winery":
			return c + ((toward - c).normalized() if toward != Vector2.INF else Vector2.RIGHT) * (15.0 if str(p["kind"]) == "circle" else 27.0)
		"abbey", "mission", "mill":
			# Dừng ở vòng ngoài; _ring_way() nối vòng quanh tới trước cổng, không cắt qua công trình.
			return c + ((toward - c).normalized() if toward != Vector2.INF else p["dir"]) * (float(p["r"]) + 3.0)
		"whaling":
			return c - (p["dir"] as Vector2) * 27.0
		"light":
			# Nhà gác đèn đứng ngay cuối lối: dừng trước sân.
			return c + (toward - c).normalized() * 17.0 if theme == "vine" and toward != Vector2.INF else c
		"view":
			return c + (toward - c).normalized() * 3.5 if toward != Vector2.INF else c      # dừng trước cột cờ
	return c


## Sân dinh thự không lấn nơi nào, không chắn lối mòn, không nằm trong dãy phố dọc bến.
func manor_ok(c: Vector2, r: float) -> bool:
	for p: Dictionary in pois:
		if c.distance_to(p["pos"]) < r + float(p["r"]) + 6.0:
			return false
	for fd: Array in fields:
		if c.distance_to(fd[0]) < r + 32.0:
			return false
	for t: Array in trails:
		if _seg_dist(c, t[0], t[1]) < r + float(t[2]) + 3.0:
			return false
	var d := c - town_center
	return absf(d.dot(port_dir.orthogonal())) > quay_half + 62.0 + r or absf(d.dot(port_dir)) > 74.0 + r


func manor_ground(c: Vector2, r: float, y: float) -> void:
	_flat(c, (r + 0.5) / 0.62, y, r + 0.5)
	_clear(c, r + 2.0)
	_gadd(_gearth, c, r, [c, r - 2.0, r - 9.0, 0.45])


## Đoạn lối vòng ngoài một công trình từ điểm lối mòn tới (`at`) về trước cổng.
func _ring_way(id: String, at: Vector2) -> void:
	var p := poi(id)
	var cave := not p.is_empty() and str(p["kind"]) == "cave"
	if p.is_empty() or not (str(p["kind"]) in ["abbey", "mission", "mill"] or cave and _behind_cave(p, at)):
		return
	var c: Vector2 = p["pos"]
	var gd: Vector2 = p["dir"]
	var R := CAVE_R if cave else float(p["r"]) + 3.0
	var gate := c + gd * (15.0 if cave else R - 10.0)
	var a0 := (at - c).angle()
	var da := wrapf(gd.angle() - a0, -PI, PI)
	var n := maxi(1, int(ceil(absf(da) / 0.4)))
	var prev := at
	for i in n:
		var q := c + Vector2.from_angle(a0 + da * (i + 1) / n) * R
		if prev.distance_to(q) > 0.5:
			trails.append([prev, q, 1.7])
			_gadd_seg(_groad, prev, q, 1.7)
		prev = q
	trails.append([prev, gate, 1.7])
	_gadd_seg(_groad, prev, gate, 1.7)


## Nơi tới nằm phía lưng hang: đi thẳng từ cửa hang là xuyên qua gò đá, phải vòng bên hông.
const CAVE_R := 18.0

func _behind_cave(p: Dictionary, toward: Vector2) -> bool:
	if toward == Vector2.INF:
		return false
	var c: Vector2 = p["pos"]
	return Geometry2D.get_closest_point_to_segment(c, c + (p["dir"] as Vector2) * 15.0, toward).distance_to(c) < 13.5


## Dãy nhà ven bến không đè lên lối ra hải đăng. Chỉ hai đảo AS1: phố các đảo cũ giữ nguyên như trong save.
func lot_ok(at: Vector2, r: float) -> bool:
	return not theme in ["moor", "vine"] or not trails.any(func(t: Array) -> bool: return _seg_dist(at, t[0], t[1]) < r + float(t[2]) + 0.6)


func _plan_trails() -> void:
	for t: Variant in def.get("trails", []):
		var pts: Array = []
		if t is Dictionary:
			# Lối đi dọc giữa dải đất của vành san hô.
			var arc: Array = (t as Dictionary)["arc"]
			var a0 := float(arc[0])
			var a1 := float(arc[1])
			var n := maxi(2, int(absf(a1 - a0) / 4.0))
			for i in n + 1:
				var ang := deg_to_rad(lerpf(a0, a1, float(i) / n))
				var dir := Vector2.from_angle(ang)
				pts.append(dir * (coast_r(dir) - _ring_w(ang) * 0.5))
		else:
			var ends: Array = t
			if (str(ends[0]) != "port" and poi(str(ends[0])).is_empty()) or (str(ends[1]) != "port" and poi(str(ends[1])).is_empty()):
				continue
			var a := _trail_end(str(ends[0]), _trail_end(str(ends[1])))
			var b := _trail_end(str(ends[1]), a)
			_ring_way(str(ends[0]), a)
			_ring_way(str(ends[1]), b)
			var n2 := maxi(1, int(a.distance_to(b) / 70.0))
			var nrm := (b - a).normalized().orthogonal()
			for i in n2 + 1:
				var f := float(i) / n2
				var q := a.lerp(b, f)
				q += nrm * _ridge.get_noise_2d(q.x * 0.6 + 31.0, q.y * 0.6) * 46.0 * sin(f * PI)
				pts.append(q)
		for i in pts.size() - 1:
			var sa: Vector2 = pts[i]
			var sb: Vector2 = pts[i + 1]
			trails.append([sa, sb, 1.7])
			_gadd_seg(_groad, sa, sb, 1.7)


# ---------- Dựng dần ----------

func _process(delta: float) -> void:
	if deferred:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var away := Vector2(cam.global_position.x - position.x, cam.global_position.z - position.z).length() - bound
			if away < SYNC_R:
				ensure_built()
			elif away < BUILD_R:
				_lazy_t -= delta
				if not _jobs.is_empty():
					# Mesh của bước trước đang tính ở luồng phụ: mỗi khung gắn một cái, xong hết mới sang bước sau.
					if WorkerThreadPool.is_task_completed(_jobs[0]["id"]):
						GeoKit.finish_job(_jobs.pop_front())
				elif _lazy_t <= 0.0:
					_lazy_t = 0.12
					GeoKit.async_jobs = _jobs
					_step()
					GeoKit.async_jobs = null
	else:
		_poi_t -= delta
		if _poi_t <= 0.0:
			_poi_t = 0.5
			_check_arrival()
	if not _flames.is_empty():
		super._process(delta)


## Dựng nốt mọi thứ ngay (chặn luồng chính): tới thẳng đảo bằng đi nhanh / hồi sinh / kịch bản thử.
func ensure_built() -> void:
	if not deferred:
		return
	var t0 := Time.get_ticks_msec()
	_finish_jobs()
	rushing = true
	while deferred:
		_step()
	rushing = false
	print("Đảo lớn ", name, ": dựng nốt ngay mất ", Time.get_ticks_msec() - t0, " ms")  # no-tr


func _finish_jobs() -> void:
	while not _jobs.is_empty():
		GeoKit.finish_job(_jobs.pop_front())


func _exit_tree() -> void:
	_finish_jobs()
	super()      # Island trả lại thân va chạm của đồ đạc


## Kịch bản đo (noclip): dựng nốt nhà cửa và đưa mọi ô đất mịn vào cảnh một lượt, để thân cây cả đảo có trong
## lưới chướng ngại (bình thường chỉ ô quanh camera mới có).
func build_all_for_test() -> void:
	ensure_built()
	var x := -land_ext.x
	while x <= land_ext.x:
		var z := -land_ext.y
		while z <= land_ext.y:
			if th(x, z) > -2.0:
				terrain.prepare(Vector2(x, z))
			z += 380.0
		x += 380.0


func _step() -> void:
	if not deferred:
		return
	if _steps.is_empty():
		_plan_steps()
	var t0 := Time.get_ticks_usec()
	if _stage < _steps.size():
		var step: Callable = _steps[_stage]
		var more: Variant = step.call()
		_stage += 1
		if more is Array:      # bước tự chia nhỏ: các phần sau của nó chạy tiếp ngay sau nó (Island.run_steps)
			for i in (more as Array).size():
				_steps.insert(_stage + i, more[i])
		var nm := str(step.get_method())
		if not step.get_bound_arguments().is_empty() and step.get_bound_arguments()[0] is Dictionary:
			nm = str((step.get_bound_arguments()[0] as Dictionary).get("id", nm))
		elif nm.begins_with("<") and not step_log.is_empty():
			nm = str(step_log[-1][0]).trim_suffix("+") + "+"      # phần tiếp của bước trước
		step_log.append([nm, int((Time.get_ticks_usec() - t0) / 1000.0)])
		built_ms += int((Time.get_ticks_usec() - t0) / 1000.0)
		return
	# Lần gọi sau cùng (mesh ở luồng phụ của bước cuối cũng đã gắn xong): báo cho các hệ khác.
	if deferred:
		GeoKit.async_jobs = null
		print("Đảo lớn ", name, ": dựng xong nhà cửa, tổng ", built_ms, " ms qua ", _steps.size(), " bước")  # no-tr
		_steps.clear()
		deferred = false
		if world != null and world.has_method("big_isle_built"):
			world.call("big_isle_built", self)


func _plan_steps() -> void:
	if has_port:
		_steps.append(_build_port)
		_steps.append_array(Settlement.steps(self))
		_steps.append_array(_street_steps())
	elif bool(def.get("wild", false)):
		_steps.append_array(Settlement.steps(self))
	for p: Dictionary in pois:
		_steps.append(_build_poi.bind(p))
	if has_meta("manor"):
		_steps.append_array(Manor.steps(self))
	if theme == "volcano":
		_steps.append(_crater_step)      # sau các nơi: đá rải trên sườn né công trình
	_steps.append(_place_chests)
	_steps.append(_flush_multimeshes)
	_steps.append_array(Seabed.steps(self))
	_steps.append(_finish)
	if has_port and world != null and world.has_method("add_port_battery"):
		_steps.append(func() -> void: world.call("add_port_battery", self))      # trước khi cây mọc (deferred còn bật)


func _crater_step() -> void:
	_strict = true
	_build_volcano()
	_strict = false


## Chỗ có người ở (dãy phố dọc bến, chợ, xóm, làng nhà sàn, bến neo, pháo đài): thú hoang không sinh ra và không đi vào
## (scripts/wildlife.gd hỏi; vòng quanh tâm thị trấn và các trại thì nó đã tự chừa). x, z cục bộ.
func settled(x: float, z: float) -> bool:
	if has_port:
		# Dãy phố dọc bến dài hơn vòng TOWN_R mà wildlife.gd chừa quanh tâm thị trấn.
		var d := Vector2(x, z) - (town_center - port_dir * 6.0)
		if absf(d.dot(Vector2(-port_dir.y, port_dir.x))) < quay_half + 92.0 and absf(d.dot(port_dir)) < 74.0:
			return true
	if has_meta("manor") and Vector2(x, z).distance_to(get_meta("manor")["c"]) < Manor.R + 12.0:
		return true
	for p: Dictionary in pois:
		if str(p["kind"]) in ["market", "hamlet", "stilt", "jetty", "fort", "mission", "winery", "mill", "whaling"] and Vector2(x, z).distance_to(p["pos"]) < float(p["r"]) + 12.0:
			return true
	return false


## Đảo chưa dựng (built_spots còn rỗng) thì hỏi bản quy hoạch: kho báu, hàng nhiệm vụ không rơi vào chỗ sắp có nhà, trại, lối mòn.
func is_built(gx: float, gz: float, margin := 2.0) -> bool:
	return veg_blocked(gx - position.x, gz - position.z, margin) or super.is_built(gx, gz, margin)


## Đá đen base _build_volcano rải trên sườn cũng phải chừa sân trại, sân pháo đài, lối mòn.
func clear_at(p: Vector2, r: float) -> bool:
	if _strict and veg_blocked(p.x, p.y, r):
		return false
	return super.clear_at(p, r)


func _finish() -> void:
	_settle_npcs()
	apply_view_ranges()
	# Chốt chỗ đã dựng để cây của các ô địa hình né ra (các ô chỉ bắt đầu dựng sau bước này).
	for o: Array in _occ:
		var orr := Vector2(float(o[2]), float(o[3])).length() + 1.2
		_gadd(_glate, o[0], orr, [o[0], orr])
	for bs: Array in built_spots:
		_gadd(_glate, bs[0], float(bs[1]), [bs[0], float(bs[1])])
	for bl: Array in _blocked:
		if float(bl[1]) < 40.0:
			_gadd(_glate, bl[0], float(bl[1]), [bl[0], float(bl[1])])
	for st: Array in _strips:
		var sa: Vector2 = st[0]
		var sb: Vector2 = st[1]
		var sn := maxi(1, int(sa.distance_to(sb) / 6.0))
		for i in sn + 1:
			var q := sa.lerp(sb, float(i) / sn)
			_gadd(_glate, q, float(st[2]) + 3.0, [q, float(st[2]) + 3.0])
	for ch: Dictionary in chests:
		if is_instance_valid(ch["node"]):
			var cn: Node3D = ch["node"]
			var cp := Vector2(cn.position.x, cn.position.z)
			_gadd(_glate, cp, 2.5, [cp, 2.5])
	for nn: Node3D in npcs:
		var np := Vector2(nn.position.x, nn.position.z)
		_gadd(_glate, np, 2.0, [np, 2.0])
	_late_ready = true


## Trả về các phần còn lại nếu nơi đó tự chia thành nhiều bước.
func _build_poi(p: Dictionary) -> Variant:
	var c: Vector2 = p["pos"]
	match str(p["kind"]):
		"camp":
			var total := 0
			for q: Dictionary in pois:
				if q["kind"] == "camp":
					total += 1
			return _camp_steps(c, int(p["camp"]), total)
		"tower":
			_build_tower(c)
		"ruins":
			_build_ruins(c, fposmod(atan2((p["dir"] as Vector2).x, (p["dir"] as Vector2).y), TAU))
		"cave":
			_build_cave(c, p["dir"])
		"market":
			return _market_steps(c)
		"hamlet":
			return _hamlet_steps(p)
		"stilt":
			_build_stilt(p)
		"falls":
			_build_falls(c, p["dir"])
		"fort":
			return _fort_steps(p)
		"cay":
			_build_cay(p)
		"wreck":
			_build_wrecks(p)
		"view":
			_build_view(c)
		"jetty":
			_build_jetty(c, p["dir"])
		"circle", "abbey", "mission", "winery", "mill", "whaling":
			return IsleNorth.steps(self, p)
		"light":
			# Settlement tự tìm được mũi đất thì thôi, không thì đặt lên ụ đất đã đắp.
			if not settle_sites.any(func(q: Dictionary) -> bool: return q.get("kind", "") == "lighthouse"):
				var sb := Settlement.new()
				sb.isl = self
				sb.rng.seed = seed_i + 51
				sb._lighthouse(c, c.normalized())
				settle_sites.append_array(sb.sites)
	return null


func _folk(key: String, spots: Array) -> void:
	var list: Array = FOLK.get(str(def["id"]) + "/" + key, [])
	for i in mini(list.size(), spots.size()):
		var at := free_spot(spots[i], 0.4)
		_add_npc(at, "villager", str(list[i][0]), "villager", list[i][1])


# ---------- Công trình kiểu thuộc địa châu Âu ở biển nhiệt đới ----------
# AH15 (26/12): bối cảnh châu Âu - châu Mỹ. Bốn đảo lớn không dùng mái cong đầu đao, cột sơn son, cổng nhiều
# gian mái, giếng mái cong, cây đa rễ phụ của TownProps; các hình dưới đây thay vào (vật liệu, khối cơ bản vẫn
# lấy từ TownProps).

## Nhà chợ kiểu Âu: hàng cột gỗ mộc trên nền lát đá, vì kèo gỗ, mái ngói hai dốc thẳng.
func _market_hall(bt: GeoKit.Batch, at: Vector2, face: Vector2, W: float, D: float, col_h: float) -> void:
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var fl := Vector3(at.x, TownProps.ground_max(self, at, yaw, W, D) + 0.1, at.y)
	TownProps.paving(bt, self, at, yaw, W + 3.0, D + 3.0, 3.3)
	var wood := TownProps.mat("wood_dark")
	var nz := int(round(D / 3.4)) + 1
	var rise := 3.2
	var eave := col_h - 0.45          # mái vươn ra 1,3 m nên mép mái thấp hơn đầu cột
	for iz in nz:
		var lz := -D * 0.5 + D * iz / (nz - 1)
		for ix in 3:
			if ix == 1 and iz != 0 and iz != nz - 1:
				continue
			TownProps.column(self, bt, fl + bs * Vector3(-W * 0.5 + W * ix / 2.0, 0, lz), col_h, 0.2, wood)
		# Vì kèo: quá giang + trụ giữa đỡ nóc.
		bt.box(wood, Vector3(W + 0.5, 0.3, 0.24), Transform3D(bs, fl + bs * Vector3(0, col_h - 0.1, lz)), 0.03)
		bt.box(wood, Vector3(0.2, eave + rise - col_h, 0.2), Transform3D(bs, fl + bs * Vector3(0, (col_h + eave + rise) * 0.5, lz)), 0.02)
	for sx: float in [-0.5, 0.5]:
		bt.box(wood, Vector3(0.24, 0.3, D + 0.5), Transform3D(bs, fl + bs * Vector3(W * sx, col_h - 0.1, 0)), 0.03)
	TownProps.gable_roof(self, bt, TownProps.mat("roof_tile"), fl + Vector3(0, eave, 0), yaw, W + 2.6, D + 1.8, rise, 0.24)


## Tháp chuông kiểu Âu: thân đá vuông có gờ, khe cửa vòm, tầng chuông bốn vòm cuốn, chuông đồng treo xà,
## mái chóp ngói bốn mặt thẳng, thánh giá sắt trên chóp.
func _bell_tower(bt: GeoKit.Batch, at: Vector2, face: Vector2, H := 12.5) -> void:
	tag("bell_tower")
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var base := Vector3(at.x, TownProps.ground_max(self, at, yaw, 7.0, 7.0), at.y)
	var st := TownProps.mat("stone_wall")
	var stone := TownProps.mat("stone")
	bt.box(stone, Vector3(7.2, 1.6, 7.2), Transform3D(bs, base), 0.06)
	bt.box(st, Vector3(6.0, H, 6.0), Transform3D(bs, base + Vector3(0, H * 0.5, 0)), 0.06)
	_collide_box(base + Vector3(0, H * 0.5, 0), Vector3(6.2, H + 1.0, 6.2), yaw)
	for yy: float in [H * 0.36, H * 0.7, H - 0.15]:
		bt.box(stone, Vector3(6.4, 0.32, 6.4), Transform3D(bs, base + Vector3(0, yy, 0)), 0.04)
	for s4 in 4:
		var rb := Basis(Vector3.UP, yaw + s4 * PI * 0.5)
		for lv: float in [H * 0.53, H * 0.84]:
			TownProps._arch_slot(bt, rb, base + rb * Vector3(0, lv, 3.0), 0.55, 1.5, TownProps.mat("hole"), stone)
	TownProps._arch_slot(bt, bs, base + bs * Vector3(0, 1.45, 3.0), 1.5, 2.6, TownProps.mat("wood_dark"), stone)
	# Tầng chuông: bốn trụ góc, vòm cuốn mỗi mặt, lan can.
	var B := base + Vector3(0, H, 0)
	bt.box(stone, Vector3(6.2, 0.3, 6.2), Transform3D(bs, B + Vector3(0, 0.15, 0)), 0.04)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			bt.box(st, Vector3(1.15, 4.0, 1.15), Transform3D(bs, B + bs * Vector3(cx * 2.45, 2.0, cz * 2.45)), 0.05)
			_collide_box(B + bs * Vector3(cx * 2.45, 2.0, cz * 2.45), Vector3(1.15, 4.0, 1.15), yaw)
	for s5 in 4:
		var rb2 := Basis(Vector3.UP, yaw + s5 * PI * 0.5)
		for k in 9:
			var ang := PI * k / 8.0
			var vp := B + rb2 * Vector3(cos(ang) * 1.95, 2.55 + sin(ang) * 1.0, 2.45)
			bt.box(st, Vector3(0.55, 0.5, 1.0), Transform3D(rb2 * Basis(Vector3.FORWARD, ang - PI * 0.5), vp), 0.03)
		bt.box(st, Vector3(4.6, 0.7, 1.0), Transform3D(rb2, B + rb2 * Vector3(0, 3.75, 2.45)), 0.04)
		bt.box(stone, Vector3(3.8, 0.9, 0.35), Transform3D(rb2, B + rb2 * Vector3(0, 0.75, 2.6)), 0.04)
	bt.box(stone, Vector3(6.5, 0.35, 6.5), Transform3D(bs, B + Vector3(0, 4.2, 0)), 0.04)
	bt.box(TownProps.mat("wood_dark"), Vector3(5.2, 0.32, 0.32), Transform3D(bs, B + Vector3(0, 3.45, 0)), 0.03)
	TownProps.put(bt, TownProps.mat("bronze"), TownProps.bell_arrays(), Transform3D(bs, B + Vector3(0, 1.6, 0)))
	var iron := TownProps.mat("iron")
	bt.cyl(iron, B + Vector3(0, 3.1, 0), B + Vector3(0, 3.3, 0), 0.12, 0.12, 6, true)
	# Mái chóp bốn mặt thẳng (không vểnh góc, không bờ dải, không hồ lô) + thánh giá.
	var rise := 4.0
	EuroProps.hip_roof(self, bt, B + Vector3(0, 4.3, 0), yaw, 5.6, 5.6, rise, 0.6)
	var tip := B + Vector3(0, 4.3 + rise, 0)
	bt.cyl(iron, tip - Vector3(0, 0.4, 0), tip + Vector3(0, 1.5, 0), 0.07, 0.05, 6, true)
	bt.box(iron, Vector3(0.8, 0.1, 0.1), Transform3D(bs, tip + Vector3(0, 1.0, 0)), 0.0)


## Giếng đá kiểu Âu: thành giếng tròn, hai trụ gỗ đỡ trục quay, mái che hai dốc nhỏ, gầu.
func _well(bt: GeoKit.Batch, small: GeoKit.Batch, at: Vector2, yaw: float) -> void:
	var base := Vector3(at.x, TownProps.ground_min(self, at, yaw, 3.0, 3.0), at.y)
	var bs := Basis(Vector3.UP, yaw)
	bt.box(TownProps.mat("paving"), Vector3(3.6, 0.3, 3.6), Transform3D(bs, base + Vector3(0, -0.02, 0)), 0.04)
	TownProps.put(bt, TownProps.mat("stone"), TownProps.lathe("well_ring", [Vector2(1.05, -0.2), Vector2(1.05, 0.8), Vector2(1.05, 0.8), Vector2(1.12, 0.86), Vector2(1.12, 0.95),
		Vector2(0.8, 0.95), Vector2(0.8, 0.95), Vector2(0.8, 0.3), Vector2(0.0, 0.3)], 14), Transform3D(bs, base))
	bt.cyl(TownProps.mat("water"), base + Vector3(0, 0.38, 0), base + Vector3(0, 0.4, 0), 0.78, 0.78, 14, true)
	var wood := TownProps.mat("wood_dark")
	for sx: float in [-1.0, 1.0]:
		var cp := base + bs * Vector3(sx * 1.35, 0, 0)
		bt.box(wood, Vector3(0.16, 2.6, 0.16), Transform3D(bs, cp + Vector3(0, 1.3, 0)), 0.02)
		_collide_cyl(cp, 0.12, 2.6)
	bt.cyl(wood, base + bs * Vector3(-1.35, 1.75, 0), base + bs * Vector3(1.35, 1.75, 0), 0.09, 0.09, 8, true)
	bt.cyl(TownProps.mat("rope"), base + Vector3(0, 0.95, 0), base + Vector3(0, 1.7, 0), 0.015, 0.015, 4, false)
	small.model(SURVIVAL + "bucket.glb", Transform3D(bs.scaled(Vector3.ONE * 2.2), base + Vector3(0, 0.62, 0)))
	TownProps.gable_roof(self, bt, TownProps.mat("roof_tile"), base + Vector3(0, 2.5, 0), yaw + PI * 0.5, 2.3, 3.5, 0.8, 0.12, false)
	_collide_cyl(base - Vector3(0, 0.2, 0), 1.12, 1.15)


## Cây cổ thụ che bóng giữa chợ, giữa xóm: một thân thẳng, vài cành lớn, tán rộng.
func _shade_tree(bt: GeoKit.Batch, at: Vector2, s: float, rng: RandomNumberGenerator) -> void:
	tag("shade_tree")
	var base := Vector3(at.x, TownProps.ground_min(self, at, 0.0, 3.0, 3.0), at.y)
	var bark := TownProps.mat("bark")
	bt.cyl(bark, base - Vector3(0, 0.3, 0), base + Vector3(0, 5.4 * s, 0), 0.75 * s, 0.5 * s, 10, true)
	for k in 5:
		var a := TAU * k / 5.0 + rng.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a), 0, sin(a))
		bt.beam(bark, base + Vector3(0, 4.4 * s, 0), base + d * (3.4 + rng.randf()) * s + Vector3(0, (6.0 + rng.randf()) * s, 0), 0.32 * s, 0.32 * s, 0.08)
	TownProps._leaf_tree(self, "tree_fat", base + Vector3(0, 1.2 * s, 0), rng.randf() * TAU, 5.2 * s, true)
	for k3 in 5:
		var a3 := TAU * k3 / 5.0 + 0.3 + rng.randf_range(-0.25, 0.25)
		var off := Vector3(cos(a3), 0.0, sin(a3)) * (3.2 + rng.randf() * 1.2) * s
		TownProps._leaf_tree(self, "tree_oak_dark" if k3 % 2 == 0 else "tree_default", base + off + Vector3(0, (2.2 + rng.randf()) * s, 0), rng.randf() * TAU, (3.6 + rng.randf() * 0.8) * s, true)     # chỉ lấy tán: thân của cây mẫu sẽ treo lơ lửng
	_collide_cyl(base - Vector3(0, 0.3, 0), 0.95 * s, 5.0 * s)


## Chợ lớn sau cảng: nhà chợ mái ngói hai dốc, cổng đá vòm, đài nước, tháp chuông, hai dãy nhà buôn, sạp, đèn.
## Mặt chợ quay về cảng; đường lát đá nối từ thị trấn cảng lên.
func _market_steps(c: Vector2) -> Array:
	var f := port_dir                     # hướng về cảng
	var s := Vector2(-f.y, f.x)
	var at := func(a: float, b: float) -> Vector2: return c + f * a + s * b
	var bt := GeoKit.Batch.new(Vector3(c.x, 0.0, c.y))
	var small := GeoKit.Batch.new(bt.origin)
	var fyaw := atan2(f.x, f.y)
	var sb := Settlement.new()
	sb.isl = self
	sb.rng.seed = seed_i + 9
	return [
		func() -> void:
			tag("market")
			_market_hall(bt, c, f, 12.0, 20.0, 4.2)
			TownProps.stone_arch(self, bt, at.call(40.0, 0.0), f, 3.0)
			TownProps.fountain(self, bt, at.call(24.0, 0.0), 3.0)
			_plaza(at.call(24.0, 0.0), 9.0)
			_bell_tower(bt, at.call(-28.0, 24.0), f)
			TownProps.flag_pole(self, bt, at.call(31.0, 14.0), fyaw)
			TownProps.monument(self, bt, at.call(31.0, -14.0), fyaw)
			_well(bt, small, at.call(-20.0, -22.0), fyaw),
		_market_house.bind(at, s, -1.0, 0),
		_market_house.bind(at, s, -1.0, 1),
		_market_house.bind(at, s, -1.0, 2),
		_market_house.bind(at, s, 1.0, 0),
		_market_house.bind(at, s, 1.0, 1),
		_market_house.bind(at, s, 1.0, 2),
		func() -> void:
			var goods := ["veg", "pots", "fish", "veg"]
			var gi := 0
			for sp: Array in [[10.0, 13.0], [-4.0, 13.0], [10.0, -13.0], [-4.0, -13.0]]:
				var q: Vector2 = at.call(float(sp[0]), float(sp[1]))
				var fc := s * signf(float(sp[1]))
				sb.stall(bt, small, q, atan2(fc.x, fc.y), gi, str(goods[gi]))
				gi += 1
			for lp: Array in [[36.0, 6.0], [36.0, -6.0], [14.0, 22.0], [14.0, -22.0], [-14.0, 10.0], [-14.0, -10.0]]:
				var lq: Vector2 = at.call(float(lp[0]), float(lp[1]))
				sb.lamp(bt, free_spot(lq, 0.3))
			_shade_tree(bt, at.call(-34.0, -6.0), 1.25, sb.rng)
			var cg: Vector2 = at.call(4.0, -24.0)
			sb.cargo(small, cg, fyaw, 4)
			bt.flush(self, "Market", 1300.0, true)
			small.flush(self, "MarketProps", 350.0, false)
			var gate: Vector2 = at.call(44.0, 0.0)
			var inner: Vector2 = at.call(28.0, 0.0)
			_road_strip([_cp(56.0, 0.0), _cp(100.0, 0.0), gate], 4.0)
			_road_strip([gate, inner], 4.0)
			_folk("cho", [at.call(18.0, 9.0), at.call(8.0, -9.5), at.call(-18.0, 4.0), at.call(30.0, -5.0)]),
	]


## Căn thứ k của dãy nhà ba căn một bên chợ.
func _market_house(at: Callable, s: Vector2, sg: float, k: int) -> void:
	var face := -s * sg
	var hp: Vector2 = at.call(-12.0 + 14.0 * k, 35.0 * sg)
	if _house(hp, atan2(face.x, face.y), 8 if k % 2 == 0 else 6, 8, 2 if k != 1 else 1, k != 2, 50 + _market_n):
		_market_n += 1
		houses_built += 1


## Xóm trên đồi: sáu nhà quanh giếng, cây cổ thụ, rào, vài sạp.
func _hamlet_steps(p: Dictionary) -> Array:
	var c: Vector2 = p["pos"]
	var bt := GeoKit.Batch.new(Vector3(c.x, 0.0, c.y))
	var small := GeoKit.Batch.new(bt.origin)
	var sb := Settlement.new()
	sb.isl = self
	sb.rng.seed = seed_i + 21
	return [
		func() -> void:
			tag("hamlet")
			_well(bt, small, c, 0.3)
			_hamlet_house(c, 0),
		func() -> void: _hamlet_house(c, 1),
		func() -> void: _hamlet_house(c, 2),
		func() -> void: _hamlet_house(c, 3),
		func() -> void: _hamlet_house(c, 4),
		func() -> void: _hamlet_house(c, 5),
		func() -> void:
			_shade_tree(bt, c + Vector2.from_angle(1.35) * 11.0, 1.1, sb.rng)
			sb.stall(bt, small, c + Vector2.from_angle(3.4) * 9.5, 3.4 - PI * 0.5, 1, "pots")
			sb.lamp(bt, free_spot(c + Vector2.from_angle(5.2) * 8.0, 0.3))
			sb.lamp(bt, free_spot(c + Vector2.from_angle(2.3) * 13.0, 0.3))
			sb.cargo(small, c + Vector2.from_angle(4.3) * 12.0, 0.6, 3)
			bt.flush(self, "Hamlet", 1100.0, true)
			small.flush(self, "HamletProps", 350.0, false)
			_folk(str(p["id"]), [c + Vector2.from_angle(3.9) * 6.5, c + Vector2.from_angle(0.9) * 7.0, c + Vector2.from_angle(5.6) * 12.0]),
	]


func _hamlet_house(c: Vector2, i: int) -> void:
	var sizes := [[6, 8], [8, 8], [6, 6], [6, 8], [8, 10], [6, 8]]
	var a := TAU * i / 6.0 + 0.35
	var q := c + Vector2.from_angle(a) * (24.0 if i % 2 == 0 else 29.0)
	var face := (c - q).normalized()
	if _house(q, atan2(face.x, face.y), int(sizes[i][0]), int(sizes[i][1]), 1 if i % 3 != 1 else 2, i % 2 == 0, 60 + i):
		houses_built += 1
		var back := q - face * (float(sizes[i][1]) * 0.5 + 1.8)
		var sd := face.orthogonal()
		if is_free(back, 1.0):
			_fence_line(back - sd * 4.6, back + sd * 4.6)


## Làng nhà sàn: nhà sàn quây quanh bếp lửa, giàn phơi, lưới; xóm ven đầm thì thêm cầu gỗ ra nước.
func _build_stilt(p: Dictionary) -> void:
	tag("stilt_village")
	var c: Vector2 = p["pos"]
	var shore := bool((p["spec"] as Dictionary).get("shore", false))
	var sb := Settlement.new()
	sb.isl = self
	sb.rng.seed = seed_i + 33
	var b := GeoKit.Batch.new(Vector3(c.x, th(c.x, c.y), c.y))
	sb.small = GeoKit.Batch.new(b.origin)
	# Hướng "mặt tiền": ven đầm thì nhìn ra đầm (về tâm đảo), trong rừng thì nhìn ra biển.
	var front := -c.normalized() if shore else c.normalized()
	var tang := front.orthogonal()
	var huts := 0
	var spots: Array = []
	for i in 7:
		var q := c + tang * ((i - 3) * 11.5) - front * (4.0 + (i % 2) * 9.0)
		if not shore:
			q = c - front.rotated((i - 3) * 0.5) * (15.0 + (i % 2) * 7.0)
		var h := th(q.x, q.y)
		if h < 0.8 or h > 60.0 or not is_free(q, 4.2):
			continue
		if maxf(absf(th(q.x + 3.0, q.y) - h), absf(th(q.x, q.y + 3.0) - h)) > 1.6:
			continue
		var fc := front if shore else (c - q).normalized()
		sb._stilt_hut(b, q, atan2(fc.x, fc.y))
		sb._mark(q, 5.0)
		spots.append(q + fc * 6.2)
		huts += 1
	houses_built += huts
	var fp := c + front * (6.0 if shore else 2.0)
	if is_free(fp, 2.4) and th(fp.x, fp.y) > 1.0:
		sb.small.model(SURVIVAL + "campfire-pit.glb", Transform3D(Basis().scaled(Vector3.ONE * 5.0), _lp(fp)))
		_collide_cyl(_lp(fp), 0.9, 0.6)
		for k in 3:
			var a4 := k * 2.1 + 0.4
			var lq := fp + Vector2.from_angle(a4) * 2.4
			b.model(NATURE + "log.glb", Transform3D(Basis(Vector3.UP, -a4).scaled(Vector3.ONE * 4.0), _lp(lq, -0.05)))
		sb._mark(fp, 3.2)
	for k2 in 2:
		var rp := c + front * 9.0 + tang * (k2 * 9.0 - 4.5)
		if is_free(rp, 2.4) and th(rp.x, rp.y) > 0.9:
			sb._rack(b, rp, atan2(front.x, front.y) + PI * 0.5)
			sb._mark(rp, 2.6)
	var np := c + front * 5.0 - tang * 13.0
	if is_free(np, 2.2) and th(np.x, np.y) > 0.9:
		sb._net(b, np, atan2(front.x, front.y) + PI * 0.5)
		sb._mark(np, 2.4)
	if shore:
		# Cầu gỗ nhỏ ra đầm, xuồng buộc cạnh.
		var ja := c + front * 6.0 + tang * 6.0
		for t in 80:
			if th(ja.x, ja.y) <= 1.15:
				break
			ja += front * 0.5
		if is_free(ja + front * 3.0, 1.5):
			sb.pier(b, ja, front, 15.0, 2.2, 1.25, 3.0)
			sb._mark(ja + front * 5.0, 3.0)
			var bp := ja + front * 12.0 + tang * 2.4
			sb.small.model(KIT + "boat-row-small.glb", Transform3D(Basis(Vector3.UP, atan2(front.x, front.y) + PI * 0.5).scaled(Vector3.ONE * 1.5), Vector3(bp.x, -0.35, bp.y)))
	b.flush(self, "StiltVillage", 1000.0, true)
	sb.small.flush(self, "StiltProps", 350.0, false)
	_folk(str(p["id"]), spots)


## Thác nước: dải nước đổ từ mép vách xuống vũng, đá tảng hai bên, bụi nước.
func _make_falls_mats() -> void:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/waterfall.gdshader")
	sm.set_shader_parameter("noise_tex", _noise_tex(false))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.20, 0.42, 0.44, 0.78)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.06
	wm.metallic = 0.2
	wm.get_rid()      # biên dịch shader ngay bây giờ
	_falls_mats = [sm, wm]


func _build_falls(c: Vector2, dir: Vector2) -> void:
	tag("falls")
	var side := dir.orthogonal()
	var top := c - dir * 5.0
	var top_y := th(top.x, top.y)
	var foot := c + dir * 9.0
	var bot_y := th(foot.x, foot.y)
	var drop := maxf(top_y - bot_y, 4.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	var half_w := 2.6
	var rows: Array = []
	for i in segs + 1:
		var t := float(i) / segs
		var q := top + dir * (2.0 + 12.0 * t)
		var y := top_y + 0.25 - (drop + 0.1) * pow(t, 1.7)
		y = maxf(y, th(q.x, q.y) + 0.12)
		rows.append([Vector3(q.x + side.x * half_w, y, q.y + side.y * half_w), Vector3(q.x - side.x * half_w, y, q.y - side.y * half_w), t * (drop + 12.0)])
	var nrm := Vector3(dir.x, 0.6, dir.y).normalized()
	for i in segs:
		var r0: Array = rows[i]
		var r1: Array = rows[i + 1]
		for v: Array in [[r0[0], 0.0, r0[2]], [r1[1], 1.0, r1[2]], [r1[0], 0.0, r1[2]], [r0[0], 0.0, r0[2]], [r0[1], 1.0, r0[2]], [r1[1], 1.0, r1[2]]]:
			st.set_normal(nrm)
			st.set_uv(Vector2(float(v[1]), float(v[2]) * 0.12))
			st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.name = "Waterfall"
	mi.mesh = st.commit()
	mi.material_override = _falls_mats[0]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 1600.0
	add_child(mi)
	# Vũng nước dưới chân thác.
	var pc := c + dir * 17.0
	var pool := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 8.5
	cm.bottom_radius = 8.5
	cm.height = 0.3
	cm.radial_segments = 28
	cm.rings = 1
	pool.mesh = cm
	pool.material_override = _falls_mats[1]
	pool.position = Vector3(pc.x, th(pc.x, pc.y) - 0.09, pc.y)      # mặt nước chỉ nhô 6 cm khỏi nền, không thành cái đĩa nổi
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)
	# Đá tảng: hai bên mép vách và quanh vũng.
	var rocks := ["rock_largeA", "rock_largeB", "rock_largeD", "rock_tallB", "rock_largeE"]
	var ri := 0
	for e: Array in [[-6.0, 5.0, 6.5], [-6.0, -5.0, 7.0], [-1.0, 6.0, 5.5], [-1.0, -6.0, 5.0], [-10.5, 0.0, 6.0]]:
		var q2 := c + dir * float(e[0]) + side * float(e[1])
		var s := float(e[2])
		_mm_add(NATURE + str(rocks[ri % rocks.size()]) + ".glb", Vector3(q2.x, th(q2.x, q2.y) - 0.5, q2.y), _rng.randf() * TAU, s)
		tag("da")
		_collide_cyl(Vector3(q2.x, th(q2.x, q2.y) - 0.3, q2.y), snappedf(0.4 * s, 0.25), snappedf(0.5 * s + 0.3, 0.5))
		ri += 1
	for i in 7:
		var a := TAU * i / 7.0 + 0.5
		if absf(wrapf(a - (-dir).angle(), -PI, PI)) < 0.6 or absf(wrapf(a - dir.angle(), -PI, PI)) < 0.5:
			continue      # chừa phía chân thác và lối người đi vào (từ hạ lưu lên)
		var q3 := pc + Vector2.from_angle(a) * 10.2
		var s2 := _rng.randf_range(2.6, 4.2)
		_mm_add(NATURE + str(rocks[(ri + i) % rocks.size()]) + ".glb", Vector3(q3.x, th(q3.x, q3.y) - 0.4, q3.y), _rng.randf() * TAU, s2)
		tag("da")
		_collide_cyl(Vector3(q3.x, th(q3.x, q3.y) - 0.3, q3.y), snappedf(0.4 * s2, 0.25), snappedf(0.5 * s2 + 0.3, 0.5))
	# Bụi nước chân thác.
	var mist := GPUParticles3D.new()
	mist.amount = 26
	mist.lifetime = 2.6
	mist.preprocess = 2.6
	mist.visibility_aabb = AABB(Vector3(-12, -2, -12), Vector3(24, 14, 24))
	var km := ParticleProcessMaterial.new()
	km.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	km.emission_sphere_radius = 2.4
	km.direction = Vector3.UP
	km.spread = 40.0
	km.initial_velocity_min = 0.8
	km.initial_velocity_max = 1.8
	km.gravity = Vector3(0, -0.2, 0)
	km.scale_min = 0.7
	km.scale_max = 1.3
	km.scale_curve = _curve(0.5, 2.4)
	km.color_ramp = _ramp([[0.0, Color(1, 1, 1, 0.0)], [0.2, Color(0.95, 0.98, 1.0, 0.32)], [1.0, Color(0.95, 0.98, 1.0, 0.0)]])
	mist.process_material = km
	mist.draw_pass_1 = _particle_quad("pq_falls_mist", 3.6, false)
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.position = Vector3(foot.x + dir.x * 2.0, bot_y + 0.8, foot.y + dir.y * 2.0)
	add_child(mist)


## Pháo đài hải tặc trên bờ: world.add_fort dựng tường, tháp pháo, lính (scripts/fort.gd).
func _fort_steps(p: Dictionary) -> Array:
	if world == null or not world.has_method("fort_steps"):
		return []
	var c: Vector2 = p["pos"]
	var dir: Vector2 = p["dir"]
	var site := {"pos": Vector3(position.x + c.x, FORT_H, position.z + c.y), "yaw": atan2(dir.x, dir.y), "radius": FORT_R}
	return world.call("fort_steps", self, site, "fort_" + str(def["id"]), str(p["name"]))


## Cồn cát giữa đầm: xác tàu cũ nằm nghiêng, rương, vài thùng trôi dạt.
func _build_cay(p: Dictionary) -> void:
	tag("cay")
	var c: Vector2 = p["pos"]
	var wy := 0.9
	var w := _place(KIT + "ship-wreck.glb", Vector3(c.x - 5.0, th(c.x - 5.0, c.y) - 0.5, c.y + 2.0), wy, 2.2)
	if w != null:
		w.rotation.z = 0.16
	tag("xac_tau")
	_collide_box(Vector3(c.x - 5.0, th(c.x - 5.0, c.y) + 1.0, c.y + 2.0), Vector3(4.6, 3.0, 11.0), wy)
	_add_chest(c + Vector2(4.5, -3.0), "%s_cay" % str(def["id"]), 2.2)
	for e: Array in [["barrel", 7.5, 3.0], ["crate", 2.0, -7.5], ["barrel", -1.0, 9.0]]:
		var q := c + Vector2(float(e[1]), float(e[2]))
		_add_prop(str(e[0]), _lp(q, -0.15), _rng.randf() * TAU, 0.95, 0.6, 1.0)


## Bãi tàu đắm trên bờ cát đen: ba xác tàu, rương cạnh một chiếc.
func _build_wrecks(p: Dictionary) -> void:
	tag("wrecks")
	var c: Vector2 = p["pos"]
	var out := c.normalized()
	var side := out.orthogonal()
	var k := 0
	for e: Array in [[-10.0, -34.0, 0.5, 2.6], [-2.0, 0.0, -0.4, 3.0], [-12.0, 36.0, 1.9, 2.4]]:
		var q := c + out * float(e[0]) + side * float(e[1])
		var yaw := atan2(side.x, side.y) + float(e[2])
		var y := maxf(th(q.x, q.y), 0.2) - 0.6
		var sc := float(e[3])
		var w := _place(KIT + "ship-wreck.glb", Vector3(q.x, y, q.y), yaw, sc)
		if w != null:
			w.rotation.z = 0.12 * (1.0 if k % 2 == 0 else -1.0)
		tag("xac_tau")
		_collide_box(Vector3(q.x, y + 1.6, q.y), Vector3(2.1 * sc, 3.4, 5.0 * sc), yaw)
		k += 1
	var cq := c - out * 16.0 + side * 12.0
	if th(cq.x, cq.y) > 0.8:
		_add_chest(free_spot(cq, 0.8), "%s_wreck" % str(def["id"]), atan2(out.x, out.y))


## Mũi đất nhìn xa: cột cờ trên bệ đá, khúc gỗ ngồi.
func _build_view(c: Vector2) -> void:
	tag("view")
	var bt := GeoKit.Batch.new(Vector3(c.x, 0.0, c.y))
	TownProps.flag_pole(self, bt, c, atan2(c.x, c.y), 9.0)
	bt.flush(self, "Viewpoint", 1300.0, true)
	for i in 2:
		var a := c.angle() + PI + (i * 2 - 1) * 0.8
		var q := c + Vector2.from_angle(a) * 4.6
		_place(NATURE + "log.glb", _lp(q, -0.05), -a, 4.0)
		tag("ghe_go")
		_collide_box(_lp(q, 0.3), Vector3(2.0, 0.6, 0.6), -a)


## Cầu gỗ ở bãi neo: xuồng đổ bộ cập vào, có đèn và vài thùng hàng.
func _build_jetty(c: Vector2, dir: Vector2) -> void:
	tag("jetty")
	var sb := Settlement.new()
	sb.isl = self
	sb.rng.seed = seed_i + 41
	var b := GeoKit.Batch.new(Vector3(c.x, 0.0, c.y))
	sb.small = GeoKit.Batch.new(b.origin)
	var ja := c
	for t in 120:
		if th(ja.x, ja.y) <= 1.15:
			break
		ja += dir * 0.5
	sb.pier(b, ja, dir, 26.0, 3.0, 1.3, 3.5)
	sb._mark(ja + dir * 8.0, 4.0)
	sb.lamp(b, free_spot(ja - dir * 3.0 + dir.orthogonal() * 2.4, 0.3))
	sb.cargo(sb.small, free_spot(ja - dir * 6.0 - dir.orthogonal() * 3.0, 1.2), atan2(dir.x, dir.y), 3)
	b.flush(self, "Jetty", 900.0, true)
	sb.small.flush(self, "JettyProps", 350.0, false)


# ---------- Tới nơi, hải đồ ----------

## Lần đầu bước tới một nơi có tên thì báo một dòng (không thêm khung nào trên màn hình).
func _check_arrival() -> void:
	if world == null or not world.has_method("focus_position"):
		return
	var f: Vector3 = world.call("focus_position")
	var l := Vector2(f.x - position.x, f.z - position.z)
	if l.length() > bound + 100.0:
		return
	for p: Dictionary in pois:
		if not bool(p["map"]) or _seen.has(p["id"]):
			continue
		if l.distance_to(p["pos"]) < float(p["r"]) + 8.0:
			_seen[p["id"]] = true
			Game.say(tr("Đã tới %s.") % tr(str(p["name"])))


## Bản đồ tròn (scripts/minimap.gd gọi sau khi tô hình đảo): đầm nước của vành san hô, lối mòn, dấu các nơi.
func draw_map(ci: CanvasItem, c: Vector2, origin: Vector2, scale_m: float, rad: float, known: bool) -> void:
	var o := Vector2(position.x, position.z)
	if theme == "atoll":
		var sea := Color(0.07, 0.20, 0.30)
		var shallow := Color(0.16, 0.42, 0.50)
		var pts := PackedVector2Array()
		for i in 72:
			var ang := TAU * i / 72.0
			var dir := Vector2.from_angle(ang)
			pts.append(c + (o + dir * maxf(coast_r(dir) - _ring_w(ang), 20.0) - origin) / scale_m)
		ci.draw_colored_polygon(pts, shallow if known else sea)
		for pa: float in _passes:
			var dir2 := Vector2.from_angle(pa)
			var cr := coast_r(dir2)
			ci.draw_line(c + (o + dir2 * (cr - _ring_w(pa) - 10.0) - origin) / scale_m, c + (o + dir2 * (cr + 30.0) - origin) / scale_m, shallow if known else sea, maxf(120.0 / scale_m, 2.0))
	if not known:
		return
	var zoom := scale_m < 6.0        # bản đồ nhỏ lúc đi bộ
	if zoom:
		for sg: Array in trails:
			var a: Vector2 = c + (o + (sg[0] as Vector2) - origin) / scale_m
			var b: Vector2 = c + (o + (sg[1] as Vector2) - origin) / scale_m
			if maxf(absf(a.x - c.x), absf(a.y - c.y)) > rad or maxf(absf(b.x - c.x), absf(b.y - c.y)) > rad:
				continue
			ci.draw_line(a, b, Color(0.42, 0.30, 0.18, 0.75), 1.6)
	for p: Dictionary in pois:
		if not bool(p["map"]):
			continue
		var v := (o + (p["pos"] as Vector2) - origin) / scale_m
		if absf(v.x) > rad - 5.0 or absf(v.y) > rad - 5.0:
			continue
		var at := c + v
		ci.draw_circle(at, 2.6, Color(0.20, 0.13, 0.08))
		ci.draw_circle(at, 1.6, Color(0.98, 0.90, 0.62))
