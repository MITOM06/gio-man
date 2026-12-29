class_name HouseKit
extends RefCounted
## AM2 (27/12): ruột nhà dân kiểu Âu thế kỷ 18 (scripts/burglary.gd dựng dần khi người chơi tới gần, bỏ khi đi xa).
## Mỗi tầng là một Rm: gốc ở giữa mặt sàn tầng đó, +Z ra cửa chính. Đồ đạc không ghi toạ độ cứng: mỗi kiểu phòng là một danh
## sách món (THEMES), từng món tự tìm chỗ dọc tường hoặc giữa phòng sao cho không che cửa, không chắn cửa sổ, không đè nhau và
## người vẫn đi được tới mọi lối vào, chân thang, tủ rương. Nhờ vậy một kiểu dùng được cho mọi cỡ nhà và mọi kiểu cửa sổ.

const M := "res://assets/house/"
const T := "res://assets/house/tex/tex_"
const LAYER := 1 << 11           # lớp hiển thị riêng của ruột nhà: đèn trong nhà không hắt ra phố khi người chơi ở ngoài
const CELL := 0.15
const PAD := 0.31
const STAIR_W := 0.86
const CEIL := 2.79               # trần tầng trên cùng
const SLAB := 0.15
const WIN := {"Window_Wide_Flat": [0.72, 0.93, 2.53], "Window_Wide_Round": [0.70, 1.00, 2.76], "Window_Thin_Round": [0.46, 1.00, 2.64]}

## Kiểu phòng: [món, ...]. Tầng trệt "t", tầng lầu "l"; số = mức sống (0 nghèo, 1 thường, 2 giàu).
const THEMES := {
	"ngu_phu": ["bep", "giuong_don", "ban_an", "ruong_go", "luoi", "thung", "ke_treo", "xo", "do_treo"],
	"tho_det": ["bep", "giuong_don", "guong_keo", "ban_thap", "gio", "tu_thap", "ke_treo", "ghe_dau", "vai_cuon"],
	"nha_nong": ["bep", "ban_an", "giuong_don", "ruong_go", "thung", "bao_tai", "ke_do", "xo", "do_treo"],
	"bep_an": ["bep", "ban_an", "tu_bat", "ghe_dai", "ke_treo", "tu_trang", "thung", "chau", "tranh"],
	"tho_moc": ["ban_tho", "bep", "ke_cu", "van_go", "ruong_go", "ban_an", "ke_treo", "thung"],
	"tap_hoa": ["quay", "ke_hang", "ke_cu", "thung", "bao_tai", "bep_lo", "gio", "ruong_go"],
	"phong_khach": ["lo_suoi", "sofa", "tu_ngan", "ban_goc", "dong_ho", "ghe_banh", "tu_thap", "tranh", "tranh", "guong"],
	"phong_an": ["lo_suoi", "ban_tron", "tu_bat", "ban_goc", "dong_ho", "tu_thap", "tranh", "tranh", "nen_tuong"],
	"thu_phong": ["lo_suoi", "ban_viet", "ke_sach", "tu_ao", "ghe_banh", "dong_ho", "tu_ngan", "tranh", "nen_tuong"],
	"gac_xep": ["giuong_don", "giuong_don", "ruong_go", "bao_tai", "thung", "gio", "ghe_dau", "do_treo"],
	"phong_ngu": ["giuong_doi", "tu_trang", "tu_dau", "ruong_go", "ghe_xanh", "guong", "tranh", "ke_treo"],
	"phong_con": ["giuong_don", "giuong_don", "ruong_go", "guong_keo", "ke_do", "ghe_dau", "tu_dau", "tranh"],
	"ngu_giau": ["giuong_lon", "tu_dau", "tu_ao", "tu_ngan", "ruong_sat", "ghe_banh", "guong", "tranh", "nen_tuong"],
	"phong_viec": ["ban_viet", "giuong_doi", "ke_sach", "ruong_sat", "tu_ao", "ghe_banh", "tranh", "dong_ho"],
	# Dinh thự (AQ1).
	"m_sanh": ["den_chum", "ban_goc", "tu_ngan", "dong_ho", "ghe_dai", "guong", "tranh", "tranh", "tranh", "tranh", "nen_tuong", "tham"],
	"m_khach": ["lo_suoi", "den_chum", "sofa", "ban_tron", "tu_ngan", "dong_ho", "ghe_banh", "ghe_banh", "sofa", "ban_goc", "tu_dau", "guong", "tranh", "tranh", "tranh", "rem", "tham"],
	"m_an": ["lo_suoi", "ban_dai", "den_chum", "tu_bat", "ban_goc", "tu_bat", "tu_ngan", "tranh", "tranh", "tranh", "nen_tuong", "rem", "tham"],
	"m_sach": ["lo_suoi", "ban_viet", "ke_sach", "ke_sach", "ke_sach", "tu_ngan", "ghe_banh", "ghe_banh", "dong_ho", "tranh", "tranh", "nen_tuong", "rem", "tham"],
	"m_kho": ["ke_cu", "thung", "ruong_go", "bao_tai", "thung", "ke_hang", "gio", "bao_tai"],
	"m_bep": ["bep", "ban_an", "ke_cu", "ke_hang", "bep_lo", "tu_thap", "chau", "thung", "bao_tai", "gio", "xo", "ke_treo", "ke_treo"],
	"m_gac": ["ban_goc", "den_chum", "sofa", "tu_ngan", "ghe_banh", "dong_ho", "tranh", "tranh", "tranh", "tranh", "tranh", "nen_tuong", "tham"],
	"m_thu_vien": ["ke_sach", "ke_sach", "ke_sach", "ban_viet", "ke_sach", "ghe_banh", "ghe_banh", "ban_goc", "tranh", "nen_tuong", "rem", "tham"],
	"m_chinh": ["giuong_lon", "lo_suoi", "tu_ao", "tu_dau", "tu_dau", "tu_ngan", "sofa", "ghe_banh", "guong", "tranh", "tranh", "nen_tuong", "rem", "tham"],
	"m_ngu": ["giuong_doi", "lo_suoi", "tu_ao", "tu_dau", "tu_trang", "ghe_banh", "ruong_go", "guong", "tranh", "tranh", "nen_tuong", "rem", "tham"],
	"m_con": ["giuong_doi", "giuong_don", "tu_trang", "tu_dau", "ke_sach", "ruong_go", "ghe_xanh", "ghe_xanh", "guong", "tranh", "tranh", "nen_tuong", "rem", "tham"],
	"m_bau": ["ruong_sat", "ruong_sat", "ruong_sat", "tu_ngan", "ban_goc", "tu_dau", "nen_tuong", "tham"],
}
const GROUND := [["ngu_phu", "tho_det", "nha_nong"], ["bep_an", "tho_moc", "tap_hoa", "bep_an"], ["phong_khach", "phong_an", "thu_phong"]]
const UPPER := [["gac_xep", "phong_con"], ["phong_ngu", "phong_con"], ["ngu_giau", "phong_viec"]]

const ROOMY := [["thung", "ke_do", "ruong_go", "gio"], ["ghe_xanh", "tu_dau", "ke_cu", "tranh", "guong"], ["ghe_banh", "tu_dau", "tranh", "nen_tuong"]]
const WIDE := [["thung", "gio", "ghe_dau", "bao_tai", "do_treo"], ["ghe_dai", "ke_do", "tu_thap", "ghe_xanh", "tranh", "ruong_go"], ["ban_goc", "sofa", "ghe_banh", "tu_ngan", "dong_ho", "tranh"]]

const FILES := ["apple armchair barrel_wine basket_tall basket bed_gothic board bread bucket bust cabinet_gothic",
	"cabinet_white candle_big candle_one candle_three candle_wood chair_blue chair_carved chair_green chest_iron",
	"chest_wood clock_tall commode console cup cupboard_low dresser_blue frame_a frame_b goblet hutch jar_white",
	"lantern mirror nightstand_blue nightstand_dark onion pan plate_china plate_wood pot_low pot_tall rocker",
	"settle shelf_red shelf_worn side_table sofa spinning_wheel spoon stool_white stool sugar table_blue",
	"table_low table_round teapot tub vase_blue vase_white watch"]      # mô hình trong assets/house, nạp trước ở luồng phụ
const PAINTINGS := 8
const FLOORS := ["herringbone_parquet", "old_wooden_floor_02", "terracotta_floor_tiles", "dark_paneled_wood", "rough_linen", "floral_jacquard", "beige_wall_001"]

static var _mats := {}
static var _meshes := {}


# ---------- Vật liệu, mô hình ----------

static func tex(name: String, tile: float, tint := Color.WHITE, two := false) -> Material:
	var key := "%s_%.2f_%s_%s" % [name, tile, tint.to_html(), two]
	if _mats.has(key):
		return _mats[key]
	var m := ORMMaterial3D.new()
	m.albedo_texture = load(T + name + "_a.jpg")
	m.normal_enabled = true
	m.normal_texture = load(T + name + "_n.jpg")
	m.orm_texture = load(T + name + "_o.jpg")
	m.albedo_color = tint
	m.uv1_scale = Vector3.ONE * (2.0 / tile)        # UV của GeoKit: 0,5 cho mỗi mét
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if two:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


static func mt(kind: String) -> Material:
	match kind:
		"parquet":
			return tex("herringbone_parquet", 1.6, Color(0.92, 0.88, 0.84))
		"san_go":
			return tex("old_wooden_floor_02", 2.2, Color(1.25, 1.38, 1.45))
		"gach":
			return tex("terracotta_floor_tiles", 1.7, Color(1.75, 2.0, 1.9))
		"vach_go":
			return tex("dark_paneled_wood", 1.9, Color(1.5, 1.95, 2.0))
		"son_xanh":
			return GeoKit.mat("wood_planks", Color(0.40, 0.55, 0.55))
		"son_kem":
			return GeoKit.mat("wood_planks", Color(1.35, 1.22, 1.00))
		"voi":
			return GeoKit.mat("plaster", Color(1.02, 0.95, 0.82))
		"voi_sach":
			return tex("beige_wall_001", 2.4, Color(1.18, 1.25, 1.34))
		"tran":
			return tex("beige_wall_001", 2.4, Color(1.34, 1.46, 1.66))
		"phao":
			return GeoKit.flat("am2_phao", Color(0.66, 0.61, 0.51), 0.55)
		"chan":
			return tex("rough_linen", 0.6, Color(0.55, 0.32, 0.22))
		"chan_xanh":
			return tex("rough_linen", 0.6, Color(1.05, 0.80, 0.60))
		"ga":
			return tex("rough_linen", 0.6, Color(1.45, 1.22, 0.92))
	return HallKit.mt(kind)


## Giấy dán tường gấm hoa của nhà giàu.
static func paper(k: int) -> Material:
	var c: Color = [Color(1.75, 1.95, 1.50), Color(2.7, 2.25, 1.50), Color(1.95, 1.08, 0.96), Color(1.45, 1.70, 1.92)][posmod(k, 4)]
	return tex("floral_jacquard", 0.95, c)


static func mesh(name: String) -> ArrayMesh:
	if not _meshes.has(name):
		_meshes[name] = _two_faced(load(M + name + ".res"))
	return _meshes[name]


## Nắp rương, cánh tủ mở ra thì thấy mặt trong: vẽ cả hai mặt.
static func _two_faced(m: ArrayMesh) -> ArrayMesh:
	for p: Dictionary in m.get_meta("parts", []):
		var q: Mesh = p["mesh"]
		for i in q.get_surface_count() if p["kind"] != "drawer" else 0:
			var mat := q.surface_get_material(i) as BaseMaterial3D
			if mat != null:
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static var _want: Array = []
static var _asked := false


## Nạp mô hình và ảnh ở luồng phụ khi người chơi tới gần một nơi có nhà dân; gọi mỗi khung, true khi đủ.
static func warm() -> bool:
	if not _asked:
		_asked = true
		for row: String in FILES:
			for n: String in row.split(" "):
				_want.append(M + n + ".res")
		for n: String in FLOORS:
			for k: String in ["_a.jpg", "_n.jpg", "_o.jpg"]:
				_want.append(T + n + k)
		for i in PAINTINGS:
			_want.append(T + "tranh_%d_a.jpg" % i)
		for q: String in _want:
			ResourceLoader.load_threaded_request(q)
	for i in 2:
		if _want.is_empty():
			return true
		var q: String = _want[0]
		if ResourceLoader.load_threaded_get_status(q) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		_want.pop_front()
		var res := ResourceLoader.load_threaded_get(q)
		if q.ends_with(".res"):
			_meshes[q.get_file().get_basename()] = _two_faced(res)
		else:
			_keep.append(res)
	return _want.is_empty()


static var _keep: Array = []


# ---------- Mức sống, kiểu phòng ----------

## 0 nghèo, 1 thường, 2 giàu: nhà to, nhiều tầng, trong thành phố thì khá giả hơn.
static func rank(h: Dictionary) -> int:
	if h.has("rank"):
		return h["rank"]
	var noise := float(absi(hash(str(h["id"]) + "giau")) % 1000) / 1000.0
	var v := float(h["W"]) * float(h["D"]) * float(h["floors"]) / 170.0 + (0.18 if h["city"] else 0.0) + (noise - 0.5) * 0.36
	h["rank"] = 0 if v < 0.40 else (1 if v < 0.80 else 2)
	if HouseShell.manor(h):
		h["rank"] = 2
	return h["rank"]


static func theme(h: Dictionary, f: int) -> String:
	var k := absi(hash(str(h["id"]) + "phong%d" % f))
	var list: Array = GROUND[rank(h)] if f == 0 else UPPER[rank(h)]
	return list[k % list.size()]


## Cầu thang gỗ sát vách -X. dir = 1: chân thang phía cửa chính (+Z), -1: phía sau. {} nếu nhà một tầng.
static func stair(h: Dictionary) -> Dictionary:
	if int(h["floors"]) < 2:
		return {}
	var hz := float(h["D"]) * 0.5 - 0.2
	var hx := float(h["W"]) * 0.5 - 0.2
	if HouseShell.manor(h):
		# Dinh thự: thang rộng trong sảnh, sát vách phòng khách, đi từ phía cửa chính vào trong.
		return {"x0": -HouseRooms.HALL, "x1": -HouseRooms.HALL + 1.5, "z0": 1.35, "z1": -3.25, "run": 4.6}
	var run := 2.15 if int(h["D"]) == 4 else 2.45
	var gap := (hz * 2.0 - run) * 0.5 if int(h["D"]) == 4 else 0.86
	return {"x0": -hx, "x1": -hx + STAIR_W, "z0": -hz + gap + run, "z1": -hz + gap, "run": run}


## Ô trống trên sàn tầng trên cho người đi lên khỏi đụng đầu.
static func hole(h: Dictionary) -> Rect2:
	var s := stair(h)
	if s.is_empty():
		return Rect2()
	var z1 := float(s["z1"])
	return Rect2(float(s["x0"]), z1, float(s["x1"]) - float(s["x0"]) + 0.04, float(s["run"]) * 0.85)


# ---------- Một tầng ----------

class Rm extends HallKit.R:
	var home := {}
	var fl := 0
	var rank := 1
	var theme := ""
	var hx := 1.8
	var hz := 1.8
	var walls := [[], [], [], []]    # mỗi mặt tường: [u, nửa bề ngang, y0, y1, "" | lối vào]
	var segs: Array = []
	var grid: AStarGrid2D
	var cnt := PackedInt32Array()
	var need: Array = []             # Vector2 phải đi tới được
	var keep: Array = []             # Rect2 không đặt đồ
	var blocks: Array = []           # Rect2 đồ đã đặt
	var hangs: Array = [[], [], [], []]   # quãng tường đã treo đồ: [u0, u1, y0, y1]
	var holds: Array = []            # chỗ lục được: {kind, p (chỗ đứng), at (chỗ thò tay), yaw, parts: [[node, kiểu, bề ngang]], tier}
	var tops: Array = []             # chỗ để đồ thấy được: {p, k: "ban" | "tu" | "ke" | "lo", used}
	var beds: Array = []             # {lie, yaw, stand, user}
	var stair := {}
	var flames: Array = []
	var win_f: Array = []
	# AQ1: một tầng có thể chia nhiều phòng (scripts/house_rooms.gd). Lưới đi, chỗ lục, chỗ để đồ, giường vẫn chung cả tầng; lúc
	# bày đồ thì vào từng phòng một (enter): hx, hz, zc, walls... là của phòng đó; xong hết thì trả lại cỡ cả tầng (leave).
	var sto := 3.0                   # cao một tầng
	var zc := Vector2.ZERO           # tâm phòng đang bày
	var zi := 0                      # phòng thứ mấy
	var zones: Array = []            # {"r": Rect2, "t": kiểu phòng}
	var parts: Array = []            # vách ngăn {"x": chạy dọc Z?, "at", "a", "b", "gaps": [[tâm, nửa rộng]]}
	var fires: Array = []            # lửa trong các lò sưởi
	var _full := {}

	func begin(h: Dictionary, f: int) -> void:
		home = h
		fl = f
		rank = HouseKit.rank(h)
		theme = HouseKit.theme(h, f)
		sto = HouseShell.storey(h["variant"])
		hx = float(h["W"]) * 0.5 - 0.2
		hz = float(h["D"]) * 0.5 - 0.2
		room = Rect2(-hx, -hz, hx * 2.0, hz * 2.0)
		areas = [room]
		self.h = CEIL + sto - HouseShell.STOREY if f == int(h["floors"]) - 1 else sto - SLAB
		rng.seed = hash(str(h["id"]) + "tang%d" % f)
		stair = HouseKit.stair(h)
		for q: Array in HouseShell.plan(h["W"], h["D"], h["floors"], h["brick"], h["variant"], h["city"]):
			if int(q[0]) != f:
				continue
			segs.append(q)
			var o := HouseShell.seg_xf(h["W"], h["D"], q).origin
			var s := int(q[1])
			var u := o.x if s < 2 else o.z
			if q[3] == "Door_Flat":
				(walls[s] as Array).append([u, 0.80, -1.0, 2.35, q[5]])
			elif WIN.has(q[3]):
				var w: Array = WIN[q[3]]
				(walls[s] as Array).append([u, w[0], float(w[1]) - HouseShell.FLOOR_Y, float(w[2]) - HouseShell.FLOOR_Y, q[5]])
				win_f.append([s, u, w[0], q[5]])
			if q[5] != "":
				# Trước mỗi lối vào để trống (cánh cửa mở vào trong, người trèo qua cửa sổ đặt chân xuống).
				var d := 1.14 if q[3] == "Door_Flat" else 0.85
				var c := inward(s, u, d * 0.5)
				var half := Vector2(0.64, d * 0.5) if s < 2 else Vector2(d * 0.5, 0.64)
				keep.append(Rect2(c - half, half * 2.0))
				need.append(inward(s, u, 0.55))
		grid = AStarGrid2D.new()
		grid.region = Rect2i(0, 0, int(ceil(hx * 2.0 / CELL)), int(ceil(hz * 2.0 / CELL)))
		grid.cell_size = Vector2(CELL, CELL)
		grid.offset = Vector2(-hx, -hz) + Vector2(CELL, CELL) * 0.5
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		cnt.resize(grid.region.size.x * grid.region.size.y)
		for x in grid.region.size.x:
			for y in grid.region.size.y:
				var p := grid.get_point_position(Vector2i(x, y)).abs()
				if p.x > hx - PAD or p.y > hz - PAD:
					_add(Vector2i(x, y), 1)
		if not stair.is_empty():
			var z0 := float(stair["z0"])
			var z1 := float(stair["z1"])
			var x0 := float(stair["x0"])
			var sw := float(stair["x1"]) - x0
			if f < int(h["floors"]) - 1:
				block(Rect2(x0, z1, sw, z0 - z1), true)
				keep.append(Rect2(x0, z0, sw + 0.1, minf(0.85, hz - z0)))
				need.append(Vector2(x0 + sw * 0.5, minf(z0 + 0.42, hz - PAD - 0.05)))
			if f > 0:
				var hl := HouseKit.hole(h)
				block(hl, true)
				keep.append(Rect2(x0, maxf(-hz, z1 - 2.0), sw + 0.1, z1 - maxf(-hz, z1 - 2.0)))
				need.append(Vector2(x0 + sw * 0.5, maxf(z1 - 0.42, -hz + PAD + 0.05)))
		var lay := HouseRooms.of(h, f)
		zones = lay["zones"]
		parts = lay["parts"]
		for p: Dictionary in parts:
			for q: Rect2 in HouseRooms.solid(p):
				block(q, true)
			for g: Array in p["gaps"]:
				# Hai bên khung cửa để trống cho người đi qua.
				var hf := Vector2(0.85, float(g[1])) if p["x"] else Vector2(float(g[1]), 0.85)
				keep.append(Rect2((Vector2(p["at"], g[0]) if p["x"] else Vector2(g[0], p["at"])) - hf, hf * 2.0))
		_full = {"hx": hx, "hz": hz, "walls": walls, "segs": segs, "win_f": win_f, "need": need, "room": room, "stair": stair, "theme": theme}

	## Bắt đầu bày phòng thứ i.
	func enter(i: int) -> void:
		zi = i
		if zones.size() < 2:
			return
		var q: Rect2 = zones[i]["r"]
		theme = zones[i]["t"]
		zc = q.get_center()
		hx = q.size.x * 0.5
		hz = q.size.y * 0.5
		room = q
		walls = [[], [], [], []]
		hangs = [[], [], [], []]
		segs = []
		win_f = []
		need = []
		var FX := float(_full["hx"])
		var FZ := float(_full["hz"])
		for s in 4:
			var edge: float = [q.end.y, q.position.y, q.end.x, q.position.x][s]
			var lo := q.position.x if s < 2 else q.position.y
			var hi := q.end.x if s < 2 else q.end.y
			if absf(absf(edge) - (FZ if s < 2 else FX)) < 0.02:
				for o: Array in _full["walls"][s]:
					if float(o[0]) > lo and float(o[0]) < hi:
						(walls[s] as Array).append(o)
						if o[4] != "":
							need.append(inward(s, o[0], 0.55))
				for g: Array in _full["segs"]:
					if int(g[1]) == s:
						segs.append(g)
				for g: Array in _full["win_f"]:
					if int(g[0]) == s and float(g[1]) > lo and float(g[1]) < hi:
						win_f.append(g)
				continue
			for p: Dictionary in parts:
				if bool(p["x"]) == (s < 2) or absf(absf(float(p["at"]) - edge) - HouseRooms.T * 0.5) > 0.02:
					continue
				for g: Array in p["gaps"]:
					if float(g[0]) > lo and float(g[0]) < hi:
						(walls[s] as Array).append([g[0], float(g[1]) + 0.10, -1.0, HouseRooms.HEAD + 0.12, "trong"])
						need.append(inward(s, g[0], 0.55))
		var st: Dictionary = _full["stair"]
		stair = st if not st.is_empty() and q.grow(0.05).has_point(Vector2((float(st["x0"]) + float(st["x1"])) * 0.5, float(st["z0"]))) else {}
		if not stair.is_empty():
			for n: Vector2 in _full["need"]:
				if absf(n.x - (float(st["x0"]) + float(st["x1"])) * 0.5) < 0.05:
					need.append(n)

	func leave() -> void:
		if zones.size() < 2:
			return
		zc = Vector2.ZERO
		for k: String in _full:
			set(k, _full[k])

	func inward(s: int, u: float, d: float) -> Vector2:
		match s:
			0:
				return Vector2(u, zc.y + hz - d)
			1:
				return Vector2(u, zc.y - hz + d)
			2:
				return Vector2(zc.x + hx - d, u)
		return Vector2(zc.x - hx + d, u)

	## Mép phòng dọc theo mặt tường s: tâm quãng tường.
	func along(s: int) -> float:
		return zc.x if s < 2 else zc.y

	func wall_f(s: int, u: float, d := 0.0) -> HallKit.F:
		var p := inward(s, u, d)
		return at(p.x, p.y, [PI, 0.0, -PI * 0.5, PI * 0.5][s])

	func _add(c: Vector2i, k: int) -> void:
		var i := c.y * grid.region.size.x + c.x
		cnt[i] += k
		if (cnt[i] > 0) != grid.is_point_solid(c):
			grid.set_point_solid(c, cnt[i] > 0)

	## Đánh dấu / bỏ dấu một ô chữ nhật bị chiếm (nới nửa thân người).
	func mark(q: Rect2, k: int) -> void:
		var g := q.grow(PAD)
		var lo := Vector2i(((g.position - grid.offset) / CELL).ceil())
		var hi := Vector2i(((g.end - grid.offset) / CELL).floor())
		for x in range(maxi(lo.x, 0), mini(hi.x + 1, grid.region.size.x)):
			for y in range(maxi(lo.y, 0), mini(hi.y + 1, grid.region.size.y)):
				var p := grid.get_point_position(Vector2i(x, y))
				if p.distance_to(p.clamp(q.position, q.end)) < PAD:
					_add(Vector2i(x, y), k)

	func block(q: Rect2, walk := true) -> void:
		blocks.append(q)
		if walk:
			mark(q, 1)

	func near_cell(p: Vector2, reach := 2) -> Vector2i:
		var c := Vector2i(((p - grid.offset) / CELL).round())
		var best := Vector2i(-1, -1)
		var bd := 1e9
		for dx in range(-reach, reach + 1):
			for dy in range(-reach, reach + 1):
				var q := c + Vector2i(dx, dy)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q):
					var d := grid.get_point_position(q).distance_squared_to(p)
					if d < bd:
						bd = d
						best = q
		return best

	## Mọi điểm cần tới còn thông nhau không (kèm điểm thêm).
	func joined(extra: Array) -> bool:
		var list := need + extra
		if list.is_empty():
			return true
		var a := near_cell(list[0])
		if a.x < 0:
			return false
		for i in range(1, list.size()):
			var b := near_cell(list[i])
			if b.x < 0 or a != b and grid.get_id_path(a, b).is_empty():
				return false
		return true

	func free_rect(q: Rect2, gap := 0.03) -> bool:
		if q.position.x < zc.x - hx - 0.01 or q.position.y < zc.y - hz - 0.01 or q.end.x > zc.x + hx + 0.01 or q.end.y > zc.y + hz + 0.01:
			return false
		var g := q.grow(gap)
		for k: Rect2 in keep:
			if g.intersects(k):
				return false
		for b0: Rect2 in blocks:
			if g.intersects(b0):
				return false
		return true

	func _rect(s: int, u: float, d0: float, w: float, d: float) -> Rect2:
		var c := inward(s, u, d0 + d * 0.5)
		var half := Vector2(w, d) * 0.5 if s < 2 else Vector2(d, w) * 0.5
		return Rect2(c - half, half * 2.0)

	## Quãng tường [u - w/2, u + w/2] cao tới y1 (từ y0) có vướng cửa sổ, cửa không.
	func wall_clear(s: int, u: float, w: float, y0: float, y1: float) -> bool:
		for o: Array in walls[s]:
			if absf(u - float(o[0])) < w * 0.5 + float(o[1]) and y1 > float(o[2]) and y0 < float(o[3]):
				return false
		return true

	## Tìm chỗ sát tường cho món rộng w sâu d cao ht. front = khoảng trống phía trước để đứng; side = đứng bên hông (giường).
	## Trả khung có gốc trên mặt tường, +Z ra phòng; null nếu hết chỗ.
	func spot(w: float, d: float, ht: float, front := 0.6, pref := "", sides := [0, 1, 2, 3], side := false) -> HallKit.F:
		var list: Array = []
		for s: int in sides:
			var L := hx if s < 2 else hz
			var room_u := L - w * 0.5 - 0.02
			if room_u < 0.0:
				continue
			var n := maxi(1, int(room_u * 2.0 / 0.12))
			for i in n + 1:
				var u := lerpf(-room_u, room_u, float(i) / n)
				var k := rng.randf() * 0.6
				if pref == "goc":
					k += (room_u - absf(u)) * 1.2
				elif pref == "giua":
					k += absf(u) * 1.2
				list.append([k + 0.4 * sides.find(s) * (1.0 if pref == "thu_tu" else 0.0), s, u + along(s)])
		list.sort_custom(func(a: Array, c: Array) -> bool: return a[0] < c[0])
		var tried := 0
		for q: Array in list:
			var s: int = q[1]
			var u: float = q[2]
			if not wall_clear(s, u, w, 0.0, ht):
				continue
			for hg: Array in hangs[s]:
				if ht > float(hg[2]) and u - w * 0.5 < float(hg[1]) and u + w * 0.5 > float(hg[0]):
					u = INF
					break
			if u == INF:
				continue
			var rc := _rect(s, u, 0.0, w, d)
			if not free_rect(rc):
				continue
			var acc: Array = []
			if side:
				for sx: float in [-1.0, 1.0]:
					var L := hx if s < 2 else hz
					if absf(u - along(s) + sx * (w * 0.5 + 0.36)) < L - 0.3:
						acc.append(inward(s, u + sx * (w * 0.5 + 0.36), minf(d * 0.62, 1.2)))
				acc.append(inward(s, u, d + 0.36))
			elif front < 0.0:
				# Món dài kê dọc tường: đứng chỗ nào dọc mép ngoài cũng được.
				for k: float in [0.0, 0.3, -0.3, 0.6, -0.6]:
					acc.append(inward(s, u + k * w * 0.5 / 0.6, d + 0.36))
			elif front > 0.0:
				if _hits(_rect(s, u, d + 0.02, minf(w, 0.62), front)):
					continue
				acc.append(inward(s, u, d + 0.36))
			tried += 1
			if tried > 14:
				return null
			mark(rc, 1)
			var ok := false
			var go := Vector2.INF
			for p: Vector2 in acc:
				if joined([p]):
					ok = true
					go = p
					break
			if acc.is_empty():
				ok = joined([])
			mark(rc, -1)
			if ok:
				block(rc)
				if go != Vector2.INF:
					need.append(go)
				var f := wall_f(s, u)
				f.r.pts["_dung"] = go
				f.r.pts["_mat"] = s
				f.r.pts["_u"] = u
				return f
		return null

	func _hits(q: Rect2) -> bool:
		for b0: Rect2 in blocks:
			if q.intersects(b0):
				return true
		return q.position.x < zc.x - hx or q.position.y < zc.y - hz or q.end.x > zc.x + hx or q.end.y > zc.y + hz

	## Chỗ giữa phòng cho bàn w x d, chừa lối đi quanh.
	func middle(w: float, d: float, around := 0.5) -> HallKit.F:
		var list: Array = []
		for turn in 2:
			var half := Vector2(w, d) * 0.5 if turn == 0 else Vector2(d, w) * 0.5
			var x := -hx + half.x
			while x <= hx - half.x:
				var z := -hz + half.y
				while z <= hz - half.y:
					var rc := Rect2(zc + Vector2(x, z) - half, half * 2.0)
					if free_rect(rc, 0.05):
						var gap := minf(minf(hx - half.x - absf(x), hz - half.y - absf(z)), 1.4)
						for b0: Rect2 in blocks:
							gap = minf(gap, maxf(maxf(b0.position.x - rc.end.x, rc.position.x - b0.end.x), maxf(b0.position.y - rc.end.y, rc.position.y - b0.end.y)))
						if gap > 0.0:
							list.append([-minf(gap, around * 1.6) + rng.randf() * 0.12 + 0.05 * Vector2(x, z).length(), rc, turn])
					z += 0.2
				x += 0.2
		list.sort_custom(func(a: Array, c: Array) -> bool: return a[0] < c[0])
		for i in mini(list.size(), 14):
			var rc: Rect2 = list[i][1]
			mark(rc, 1)
			var ok := joined([])
			mark(rc, -1)
			if ok:
				block(rc)
				return at(rc.get_center().x, rc.get_center().y, 0.0 if int(list[i][2]) == 0 else PI * 0.5)
		return null

	## Chỗ treo trên tường (tranh, gương, kệ): quãng w, từ y0 tới y1.
	func hang(w: float, y0: float, y1: float) -> HallKit.F:
		var list: Array = []
		for s in 4:
			var L := hx if s < 2 else hz
			var u := along(s) - L + w * 0.5 + 0.12
			while u <= along(s) + L - w * 0.5 - 0.12:
				if wall_clear(s, u, w + 0.06, y0, y1):
					list.append([s, u])
				u += 0.15
		for i in list.size():
			var j := rng.randi() % list.size()
			var t: Array = list[i]
			list[i] = list[j]
			list[j] = t
		for q: Array in list:
			var s: int = q[0]
			var u: float = q[1]
			var bad := s == 3 and not stair.is_empty()
			for hg: Array in hangs[s]:
				if u - w * 0.5 < float(hg[1]) + 0.05 and u + w * 0.5 > float(hg[0]) - 0.05 and y0 < float(hg[3]) and y1 > float(hg[2]):
					bad = true
			if bad:
				continue
			(hangs[s] as Array).append([u - w * 0.5, u + w * 0.5, y0, y1])
			return wall_f(s, u)
		return null

	## Món cao đã kê sát tường: không treo đồ đè lên.
	func tall(w: float, ht: float) -> void:
		var u: float = pts["_u"]
		(hangs[int(pts["_mat"])] as Array).append([u - w * 0.5, u + w * 0.5, 0.0, ht])

	func model_at(name: String, f: HallKit.F, c: Vector3, turn := 0.0, sc := Vector3.ONE, shadow := true, lit := true) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var m := HouseKit.mesh(name)
		mi.mesh = m
		mi.transform = Transform3D(f.bs * Basis(Vector3.UP, turn) * Basis.from_scale(sc), f.p(c))
		_dress(mi, shadow)
		root.add_child(mi)
		for p: Dictionary in m.get_meta("parts", []):
			var q := MeshInstance3D.new()
			q.mesh = p["mesh"]
			q.transform = p["at"]
			_dress(q, false)
			mi.add_child(q)
		if lit:
			for v: Vector3 in m.get_meta("flames", []):
				TownProps.put(fire, HallKit.mt("flame"), TownProps.lathe("af3_flame", [Vector2(0, 0), Vector2(0.007, 0.006), Vector2(0.0085, 0.016), Vector2(0.005, 0.034), Vector2(0, 0.052)], 6), Transform3D(Basis(), mi.transform * v))
		return mi

	func _dress(mi: MeshInstance3D, shadow: bool) -> void:
		mi.layers = 1 | LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	## Món lục được. f = khung của món, at = chỗ thò tay.
	func hold(kind: String, f: HallKit.F, at0: Vector3, tier: int, mi: MeshInstance3D = null) -> void:
		var go: Vector2 = pts.get("_dung", Vector2.INF)
		if go == Vector2.INF:
			return
		var parts: Array = []
		if mi != null:
			var defs: Array = mi.mesh.get_meta("parts", [])
			for i in defs.size():
				parts.append([mi.get_child(i), defs[i]["kind"], float(defs[i]["w"]), (mi.get_child(i) as Node3D).transform])
		var p := f.p(at0)
		holds.append({"kind": kind, "p": Vector3(go.x, 0, go.y), "at": p, "yaw": atan2(p.x - go.x, p.z - go.y), "parts": parts, "tier": tier, "i": holds.size()})

	func top(f: HallKit.F, c: Vector3, k: String) -> void:
		tops.append({"p": f.p(c), "yaw": f.yaw + rng.randf_range(-0.6, 0.6), "k": k})


# ---------- Các bước dựng ----------

## Việc của một tầng, mỗi khung hình chạy một việc.
static func steps(r: Rm) -> Array:
	var out: Array = [_solids.bind(r)]
	if not r.parts.is_empty():
		out.append(_inner.bind(r))
	if not r.stair.is_empty():
		out.append(_stairs.bind(r))
	for i in r.zones.size():
		out.append(r.enter.bind(i))
		out.append(_floor.bind(r))
		for s in 4:
			out.append(_skin.bind(r, s))
		out.append(_ceiling.bind(r))
		for k: String in _list_of(r, r.zones[i]):
			out.append(_item.bind(r, k))
		out.append(_last_candle.bind(r))
	out.append(r.leave)
	return out


## Các món của một phòng, theo thứ tự kê.
static func _list_of(r: Rm, zone: Dictionary) -> Array:
	var list: Array = (THEMES[zone["t"]] as Array).duplicate()
	if HouseShell.manor(r.home):
		return list
	if r.fl == 0 and int(r.home["floors"]) == 1 and r.zones.size() < 2:
		# Nhà một phòng: giường kê trước, còn chỗ nào kê đồ khác chỗ đó.
		list.erase("giuong_don")
		list.insert(0, "giuong_doi" if r.rank > 0 else "giuong_don")
	if r.fl > 0 and r.rank == 1 and int(r.home["W"]) >= 6:
		list.append("rem")
	if (zone["r"] as Rect2).get_area() > 21.0:
		list.append_array(WIDE[r.rank] as Array)
	if (zone["r"] as Rect2).get_area() > 40.0:
		list.append_array(ROOMY[r.rank] as Array)
	if r.rank == 2:
		list.append("rem")
	if r.rank > 0:
		list.append("tham")
	return list


## Phòng nào chưa có ngọn đèn nào thì treo một chân nến, khỏi có người thức mà ngồi trong tối.
static func _last_candle(r: Rm) -> void:
	for q: Dictionary in r.lights:
		var lp: Vector3 = q["p"]
		if r.room.grow(0.05).has_point(Vector2(lp.x, lp.z)):
			return
	var f := r.hang(0.26, 1.60, 2.25)
	if f != null:
		HallKit.sconce(f, 1.82)
		f.light(Vector3(0, 1.98, 0.30), 0.8, 4.6)


static func _item(r: Rm, k: String) -> void:
	r.pts["_dung"] = Vector2.INF
	match k:
		"bep", "lo_suoi": _hearth(r, k == "lo_suoi")
		"bep_lo": _stove(r)
		"giuong_don": _bed_poor(r)
		"giuong_doi": _bed_double(r)
		"giuong_lon": _bed_gothic(r)
		"ban_an": _dining(r)
		"ban_tron": _round_table(r)
		"ban_dai": _long_table(r)
		"den_chum": _chandelier(r)
		"ban_thap": _low_table(r)
		"ban_viet": _desk(r)
		"ban_tho": _workbench(r)
		"quay": _shop_counter(r)
		"ruong_go": _case(r, "chest_wood", "ruong", 0.86, 0.48, 0.40, 1)
		"ruong_sat": _case(r, "chest_iron", "ruong_sat", 0.92, 0.71, 0.62, 3)
		"tu_ngan": _case(r, "commode", "ngan_keo", 1.22, 0.60, 1.22, 2)
		"tu_trang": _case(r, "cabinet_white", "tu", 1.20, 0.60, 1.19, 1)
		"tu_ao": _case(r, "cabinet_gothic", "tu", 1.70, 0.92, 2.37, 2)
		"tu_thap": _case(r, "cupboard_low", "tu", 0.86, 0.54, 0.50, 1)
		"tu_dau": _case(r, "nightstand_dark" if r.rank == 2 else "nightstand_blue", "ngan_keo", 0.58, 0.52, 0.72, 1)
		"tu_bat": _hutch(r)
		"dong_ho": _case(r, "clock_tall", "", 0.64, 0.44, 2.2, 0)
		"ke_cu": _shelf(r)
		"ke_do": _case(r, "shelf_red", "", 0.52, 0.38, 1.14, 0)
		"ke_hang": _goods(r)
		"ke_sach": _books(r)
		"ke_treo": _wall_shelf(r)
		"ban_goc": _console(r)
		"sofa": _sofa(r)
		"ghe_banh": _armchair(r)
		"ghe_dai": _settle(r)
		"ghe_xanh": _side_chair(r, "chair_blue")
		"ghe_dau": _side_chair(r, "stool")
		"guong_keo": _spinning(r)
		"thung": _barrels(r)
		"bao_tai": _sacks(r)
		"gio": _baskets(r)
		"xo": _bucket(r)
		"chau": _tub(r)
		"luoi": _nets(r)
		"vai_cuon": _cloth(r)
		"van_go": _planks(r)
		"do_treo": _hung(r)
		"tranh": _picture(r)
		"guong": _mirror(r)
		"nen_tuong": _sconces(r)
		"rem": _curtains(r)
		"tham": _rug(r)


# ---------- Vỏ trong: va chạm, sàn, tường, trần, thang ----------

static func _bx(r: Rm, size: Vector3, c: Vector3, rot := Basis()) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.transform = Transform3D(rot, c)
	r.body.add_child(cs)


## Tường có lỗ cửa, sàn có lỗ thang. Toạ độ tầng: mặt sàn = 0, chân đoạn tường = -FLOOR_Y.
static func _solids(r: Rm) -> void:
	var W := float(r.home["W"])
	var D := float(r.home["D"])
	var y0 := -HouseShell.FLOOR_Y
	var y1 := y0 + r.sto
	for s in 4:
		var L := (W if s < 2 else D) * 0.5 + 0.15
		var cuts: Array = []
		for o: Array in r.walls[s]:
			if o[4] == "":
				continue
			var door: bool = o[4] in ["truoc", "sau"]
			cuts.append([float(o[0]), 0.56 if door else 0.53, y0 if door else y0 + 1.07, y0 + (2.14 if door else 2.41)])
		cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var at := -L
		for c: Array in cuts + [[L + 1.0, 1.0, 0.0, 0.0]]:
			var a := float(c[0]) - float(c[1])
			if a > at + 0.01:
				_wall(r, s, at, a, y0, y1)
			if float(c[0]) < L:
				_wall(r, s, a, float(c[0]) + float(c[1]), float(c[3]), y1)
				if float(c[2]) > y0 + 0.01:
					_wall(r, s, a, float(c[0]) + float(c[1]), y0, float(c[2]))
			at = float(c[0]) + float(c[1])
	var hl := HouseKit.hole(r.home) if r.fl > 0 else Rect2()
	for q: Rect2 in _around(r, hl):
		_bx(r, Vector3(q.size.x, 0.16, q.size.y), Vector3(q.get_center().x, -0.08, q.get_center().y))
	if r.fl > 0:
		# Lan can quanh lỗ thang.
		_bx(r, Vector3(0.06, 1.0, hl.size.y), Vector3(hl.end.x + 0.02, 0.5, hl.get_center().y))
		if r.fl == int(r.home["floors"]) - 1:      # tầng giữa: chỗ này là chân thang lên tiếp
			_bx(r, Vector3(hl.size.x, 1.0, 0.06), Vector3(hl.get_center().x, 0.5, hl.end.y + 0.02))
	if not r.stair.is_empty() and r.fl < int(r.home["floors"]) - 1:
		var x0 := float(r.stair["x0"])
		var x1 := float(r.stair["x1"])
		var z0 := float(r.stair["z0"])
		var z1 := float(r.stair["z1"])
		var cs := CollisionShape3D.new()
		var cv := ConvexPolygonShape3D.new()
		var dn := Vector3(0, -0.24, 0)
		cv.points = PackedVector3Array([Vector3(x0 - 0.1, 0, z0), Vector3(x1, 0, z0), Vector3(x0 - 0.1, r.sto, z1), Vector3(x1, r.sto, z1), Vector3(x0 - 0.1, 0, z0) + dn, Vector3(x1, 0, z0) + dn, Vector3(x0 - 0.1, r.sto, z1) + dn, Vector3(x1, r.sto, z1) + dn]) if r.fl > 0 else PackedVector3Array([Vector3(x0 - 0.1, 0, z0), Vector3(x1, 0, z0), Vector3(x0 - 0.1, 0, z1), Vector3(x1, 0, z1), Vector3(x0 - 0.1, r.sto, z1), Vector3(x1, r.sto, z1)])
		cs.shape = cv
		r.body.add_child(cs)


## Vách ngăn giữa các phòng: lõi vách, khung cửa gỗ, ngưỡng cửa.
static func _inner(r: Rm) -> void:
	var y1 := (r.sto - SLAB if r.fl < int(r.home["floors"]) - 1 else r.h) + 0.03
	var wd := mt("wood_dark") if r.rank != 1 else mt("wood")
	var t := HouseRooms.T
	for p: Dictionary in r.parts:
		for q: Rect2 in HouseRooms.solid(p):
			_bx(r, Vector3(q.size.x, y1, q.size.y), Vector3(q.get_center().x, y1 * 0.5, q.get_center().y))
		var along: bool = p["x"]
		var bs := Basis(Vector3.UP, PI * 0.5) if along else Basis()
		for g: Array in p["gaps"]:
			var c := Vector3(p["at"], 0, g[0]) if along else Vector3(g[0], 0, p["at"])
			var hw := float(g[1])
			var put := func(size: Vector3, u: float, y: float, bev: float) -> void:
				r.b.box(wd, size, Transform3D(bs, c + bs * Vector3(u, y, 0)), bev)
			_bx(r, Vector3(hw * 2.0, y1 - HouseRooms.HEAD, t), c + Vector3(0, (y1 + HouseRooms.HEAD) * 0.5, 0), bs)
			for sx: float in [-1.0, 1.0]:
				put.call(Vector3(0.11, HouseRooms.HEAD + 0.05, t + 0.07), sx * (hw + 0.025), (HouseRooms.HEAD + 0.05) * 0.5, 0.01)
			put.call(Vector3(hw * 2.0 + 0.26, 0.13, t + 0.09), 0.0, HouseRooms.HEAD + 0.055, 0.015)
			if r.rank == 2:
				put.call(Vector3(hw * 2.0 + 0.36, 0.05, t + 0.16), 0.0, HouseRooms.HEAD + 0.145, 0.012)
			put.call(Vector3(hw * 2.0, 0.02, t + 0.02), 0.0, -0.006, 0.0)


static func _wall(r: Rm, s: int, a: float, b: float, y0: float, y1: float) -> void:
	var p := r.inward(s, (a + b) * 0.5, -0.175)
	_bx(r, Vector3(b - a, y1 - y0, 0.35) if s < 2 else Vector3(0.35, y1 - y0, b - a), Vector3(p.x, (y0 + y1) * 0.5, p.y))


## Mặt sàn trừ lỗ thang, thành vài hình chữ nhật.
static func _around(r: Rm, hl: Rect2) -> Array:
	var all := r.room
	if hl.size == Vector2.ZERO or not all.intersects(hl):
		return [all]
	var out: Array = [Rect2(hl.end.x, all.position.y, all.end.x - hl.end.x, all.size.y),
		Rect2(hl.position.x, all.position.y, hl.size.x, hl.position.y - all.position.y),
		Rect2(hl.position.x, hl.end.y, hl.size.x, all.end.y - hl.end.y)]
	if hl.position.x > all.position.x + 0.01:
		out.append(Rect2(all.position.x, all.position.y, hl.position.x - all.position.x, all.size.y))
	return out


static func floor_kind(r: Rm) -> String:
	if r.theme in ["m_sanh", "m_bep", "m_kho"]:
		return "gach" if r.theme != "m_sanh" else "marble"
	if r.fl > 0:
		return ["wood_old", "san_go", "parquet"][r.rank]
	if r.theme in ["ngu_phu", "nha_nong", "tho_moc"]:
		return "stone_paving"
	if r.theme in ["bep_an", "tap_hoa", "tho_det"]:
		return "gach"
	return "parquet"


static func _floor(r: Rm) -> void:
	var k := floor_kind(r)
	if k == "marble":
		for q: Rect2 in _around(r, HouseKit.hole(r.home) if r.fl > 0 else Rect2()):
			HallKit.tiles(r.at(0, 0), q, 0.58, "marble_w", "marble_b", 0.0)
	var m := mt("marble_b") if k == "marble" else GeoKit.mat(k) if k in ["wood_old", "stone_paving"] else mt(k)
	for q: Rect2 in _around(r, HouseKit.hole(r.home) if r.fl > 0 else Rect2()):
		r.b.box(m, Vector3(q.size.x, 0.02, q.size.y), Transform3D(Basis(), Vector3(q.get_center().x, -0.01 if k != "marble" else -0.014, q.get_center().y)), 0.0)
	# Gờ chân tường.
	var sk := mt(["wood_old", "wood_dark", "phao"][r.rank]) if r.rank > 0 else GeoKit.mat("wood_old")
	for s in 4:
		var L := r.along(s) + (r.hx if s < 2 else r.hz)
		var at := r.along(s) - (r.hx if s < 2 else r.hz)
		for c: Array in _door_cuts(r, s) + [[L + 1.0, 1.0]]:
			var b := float(c[0]) - float(c[1])
			if b > at + 0.05:
				var f := r.wall_f(s, (at + minf(b, L)) * 0.5)
				f.box(sk, Vector3(minf(b, L) - at, 0.13, 0.03), Vector3(0, 0.065, 0.015), 0.0)
			at = float(c[0]) + float(c[1])


static func _door_cuts(r: Rm, s: int) -> Array:
	var out: Array = []
	for o: Array in r.walls[s]:
		if o[4] in ["truoc", "sau"]:
			out.append([o[0], 0.74])
		elif o[4] == "trong":
			out.append([o[0], float(o[1]) - 0.02])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


## Mặt tường phía trong của một mặt nhà: phần dưới ốp gỗ (nhà thường, nhà giàu), phần trên vôi hoặc giấy gấm, chừa lỗ cửa.
static func _skin(r: Rm, s: int) -> void:
	var yt := r.sto - SLAB if r.fl < int(r.home["floors"]) - 1 else (2.91 if _open_roof(r) else r.h + 0.02)
	var up := TownProps.Geo.new()
	var low := TownProps.Geo.new()
	var split := 0.0 if r.rank == 0 or r.theme == "tho_moc" else 0.86
	for q: Array in r.segs:
		if int(q[1]) != s:
			continue
		var o := HouseShell.seg_xf(r.home["W"], r.home["D"], q).origin
		var u := o.x if s < 2 else o.z
		var L := r.hx if s < 2 else r.hz
		var a := maxf(u - 1.0, r.along(s) - L)
		var b := minf(u + 1.0, r.along(s) + L)
		if b < a + 0.01:
			continue
		if split > 0.0:
			_panel(r, low, s, a, b, u, q[3], 0.0, split, 0.012)
		_panel(r, up, s, a, b, u, q[3], split, yt, 0.008)
	if not r.segs.any(func(g: Array) -> bool: return int(g[1]) == s):
		# Vách ngăn: mặt phẳng, chừa khung cửa.
		var e1 := r.along(s) + (r.hx if s < 2 else r.hz)
		var e0 := r.along(s) - (r.hx if s < 2 else r.hz)
		for c: Array in (r.walls[s] as Array) + [[e1 + 1.0, 1.0]]:
			var hw := float(c[1]) - (0.10 if c.size() > 2 else 0.0)
			var e2 := minf(float(c[0]) - hw, e1)
			if split > 0.0 and e2 > e0 + 0.01:
				_panel(r, low, s, e0, e2, 0.0, "Straight", 0.0, split, 0.012)
			if e2 > e0 + 0.01:
				_panel(r, up, s, e0, e2, 0.0, "Straight", split, yt, 0.008)
			if c.size() > 2:
				_panel(r, up, s, float(c[0]) - hw, float(c[0]) + hw, 0.0, "Straight", HouseRooms.HEAD, yt, 0.008)
			e0 = float(c[0]) + hw
	var hue := absi(hash(str(r.home["id"]) + "mau%d" % (r.fl + r.zi * 7)))
	var top: Material = mt("voi") if r.rank == 0 else (paper(hue) if r.rank == 2 else tex("beige_wall_001", 2.4, [Color(1.22, 1.29, 1.36), Color(1.20, 1.14, 1.00), Color(0.92, 1.14, 1.22), Color(1.20, 1.08, 1.12)][hue % 4]))
	TownProps.put(r.b, top, up.arr(), Transform3D())
	if split > 0.0:
		TownProps.put(r.b, mt("vach_go") if r.rank == 2 and hue % 3 != 0 else mt(["son_kem", "son_xanh", "wood"][hue % 3]), low.arr(), Transform3D())
		var rail := mt("wood_dark") if r.rank == 2 else mt("wood")
		var L := r.along(s) + (r.hx if s < 2 else r.hz)
		var at := r.along(s) - (r.hx if s < 2 else r.hz)
		for c: Array in _door_cuts(r, s) + [[L + 1.0, 1.0]]:
			var b := minf(float(c[0]) - float(c[1]), L)
			if b > at + 0.05:
				r.wall_f(s, (at + b) * 0.5).box(rail, Vector3(b - at, 0.05, 0.035), Vector3(0, split, 0.017), 0.008)
			at = float(c[0]) + float(c[1])
	if r.rank == 2:
		var L2 := r.hx if s < 2 else r.hz
		var f := r.wall_f(s, r.along(s))
		f.box(mt("phao"), Vector3(L2 * 2.0, 0.10, 0.09), Vector3(0, yt - 0.05, 0.045), 0.02)
		f.box(mt("phao"), Vector3(L2 * 2.0, 0.05, 0.05), Vector3(0, yt - 0.13, 0.025), 0.012)


## Một đoạn tường 2 m chừa lỗ cửa / cửa sổ. y theo sàn tầng.
static func _panel(r: Rm, g: TownProps.Geo, s: int, a: float, b: float, u: float, kind: String, y0: float, y1: float, z: float) -> void:
	var face := r.inward(s, 0.0, 1.0) - r.inward(s, 0.0, 0.0)
	var n := Vector3(face.x, 0, face.y)
	var quad := func(x0: float, x1: float, ya0: float, ya1: float, yb0: float, yb1: float) -> void:
		if x1 - x0 < 0.001 or maxf(yb0 - ya0, yb1 - ya1) < 0.001:
			return
		var p0 := r.inward(s, x0, z)
		var p1 := r.inward(s, x1, z)
		var A := Vector3(p0.x, ya0, p0.y)
		var B := Vector3(p1.x, ya1, p1.y)
		var C := Vector3(p1.x, yb1, p1.y)
		var E := Vector3(p0.x, yb0, p0.y)
		g.quad(A, B, C, E, n, n, n, n, Vector2(x0, -ya0) * 0.5, Vector2(x1, -ya1) * 0.5, Vector2(x1, -yb1) * 0.5, Vector2(x0, -yb0) * 0.5)
	var fy := HouseShell.FLOOR_Y
	var hw := 0.0
	var lo := 0.0
	var spring := 0.0
	var rise := 0.0
	match kind:
		"Door_Flat":
			hw = 0.70
			lo = -1.0
			spring = 2.24 - fy
		"Window_Wide_Flat":
			hw = 0.62
			lo = 0.98 - fy
			spring = 2.46 - fy
		"Window_Wide_Round":
			hw = 0.62
			lo = 1.05 - fy
			spring = 2.2 - fy
			rise = 0.5
		"Window_Thin_Round":
			hw = 0.39
			lo = 1.05 - fy
			spring = 2.2 - fy
			rise = 0.36
	if hw == 0.0:
		quad.call(a, b, y0, y0, y1, y1)
		return
	quad.call(a, u - hw, y0, y0, y1, y1)
	quad.call(u + hw, b, y0, y0, y1, y1)
	if lo > y0:
		quad.call(u - hw, u + hw, y0, y0, minf(lo, y1), minf(lo, y1))
	var nseg := 8 if rise > 0.0 else 1
	for i in nseg:
		var t0 := -1.0 + 2.0 * i / nseg
		var t1 := -1.0 + 2.0 * (i + 1) / nseg
		var h0 := maxf(y0, spring + rise * sqrt(maxf(0.0, 1.0 - t0 * t0)))
		var h1 := maxf(y0, spring + rise * sqrt(maxf(0.0, 1.0 - t1 * t1)))
		if minf(h0, h1) < y1:
			quad.call(u + t0 * hw, u + t1 * hw, h0, h1, y1, y1)


## Nhà ngoài thành phố, không giàu: tầng trên cùng để hở, thấy kèo mái.
static func _open_roof(r: Rm) -> bool:
	return not r.home["city"] and r.rank < 2 and r.fl == int(r.home["floors"]) - 1


static func _ceiling(r: Rm) -> void:
	var W := r.hx * 2.0
	var D := r.hz * 2.0
	if r.fl < int(r.home["floors"]) - 1:
		# Mặt dưới sàn tầng trên: ván + dầm, chừa lỗ thang.
		var hl := HouseKit.hole(r.home)
		var y := r.sto - SLAB
		var m := mt("tran") if r.rank == 2 else GeoKit.mat("wood_old" if r.rank == 0 else "wood_planks")
		for q: Rect2 in _around(r, hl):
			r.b.box(m, Vector3(q.size.x, SLAB - 0.02, q.size.y), Transform3D(Basis(), Vector3(q.get_center().x, y + (SLAB - 0.02) * 0.5, q.get_center().y)), 0.0)
		if r.rank < 2:
			var n := maxi(3, int(round(D / 0.85)))
			for i in n:
				var z := r.zc.y - r.hz + (i + 0.5) * D / n
				var x1 := r.zc.x + r.hx
				var x0 := hl.end.x if r.room.intersects(hl) and z > hl.position.y - 0.06 and z < hl.end.y + 0.06 else r.zc.x - r.hx
				r.b.box(mt("wood_dark"), Vector3(x1 - x0, 0.13, 0.11), Transform3D(Basis(), Vector3((x1 + x0) * 0.5, y - 0.06, z)), 0.012)
		elif HouseShell.manor(r.home):
			_rosette(r, y)
		return
	if _open_roof(r):
		# Dầm ngang và nóc phụ: chỗ treo cá khô, hành, áo.
		var n := maxi(2, int(D / 1.5))
		for i in n:
			var z := r.zc.y - r.hz + (i + 0.5) * D / n
			r.b.box(mt("wood_dark"), Vector3(W + 0.1, 0.17, 0.15), Transform3D(Basis(), Vector3(r.zc.x, 2.86, z)), 0.02)
			r.b.beam(mt("wood_dark"), Vector3(r.zc.x, 2.9, z), Vector3(r.zc.x, 2.9 + HouseSkin._rise(int(r.home["W"])) - 0.75, z), 0.12, 0.12, 0.012)
		return
	var cm := mt("tran") if r.rank == 2 else GeoKit.mat("wood_planks")
	r.b.box(cm, Vector3(W, 0.04, D), Transform3D(Basis(), Vector3(r.zc.x, r.h + 0.02, r.zc.y)), 0.0)
	if r.rank < 2:
		var n := maxi(3, int(D / 1.0))
		for i in n:
			r.b.box(mt("wood_dark"), Vector3(W, 0.12, 0.10), Transform3D(Basis(), Vector3(r.zc.x, r.h - 0.05, r.zc.y - r.hz + (i + 0.5) * D / n)), 0.012)
	else:
		_rosette(r, r.h)


## Hoa thạch cao giữa trần.
static func _rosette(r: Rm, y: float) -> void:
	r.at(r.zc.x, r.zc.y, 0, y - 0.02).lathe(mt("tran"), "am2_hoa", [Vector2(0.0, -0.05), Vector2(0.10, -0.05), Vector2(0.14, -0.02), Vector2(0.30, -0.035), Vector2(0.36, -0.01), Vector2(0.42, 0.02)], 18, Vector3.ZERO)


static func _stairs(r: Rm) -> void:
	var x0 := float(r.stair["x0"])
	var x1 := float(r.stair["x1"])
	var z0 := float(r.stair["z0"])
	var z1 := float(r.stair["z1"])
	var wd := mt("wood_dark")
	var st := mt("wood") if r.rank < 2 else mt("wood_dark")
	var H := r.sto
	var sw := x1 - x0
	var cx := (x0 + x1) * 0.5
	if r.fl < int(r.home["floors"]) - 1:
		var n := int(roundf(H / 0.21))
		for i in n:
			var y := H * (i + 1) / n
			var z := lerpf(z0, z1, (i + 0.5) / n)
			if i < n - 1:
				r.b.box(st, Vector3(sw - 0.06, 0.035, (z0 - z1) / n + 0.05), Transform3D(Basis(), Vector3(cx, y - 0.018, z)), 0.008)
			r.b.box(mt("wood") if r.rank > 0 else GeoKit.mat("wood_old"), Vector3(sw - 0.07, H / n, 0.02), Transform3D(Basis(), Vector3(cx, y - H / n * 0.5 - 0.02, z + (z0 - z1) / n * 0.5 - 0.01)), 0.0)
		for x: float in [x0 + 0.02, x1 - 0.02]:
			r.b.beam(wd, Vector3(x, 0.02, z0 + 0.03), Vector3(x, H - 0.08, z1 + 0.04), 0.045, 0.25, 0.008)
		if r.fl == 0:
			# Vách ván bịt gầm thang.
			var g := TownProps.Geo.new()
			g.tri(Vector3(x1 - 0.03, 0, z0), Vector3(x1 - 0.03, 0, z1), Vector3(x1 - 0.03, H - 0.12, z1), Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector2(z0, 0) * 0.5, Vector2(z1, 0) * 0.5, Vector2(z1, -H) * 0.5)
			EuroProps.fq(g, Vector3(x0, 0, z1), Vector3(x1 - 0.03, 0, z1), Vector3(x1 - 0.03, H - 0.12, z1), Vector3(x0, H - 0.12, z1), Vector3.FORWARD)
			TownProps.put(r.b, GeoKit.mat("wood_planks") if r.rank < 2 else mt("vach_go"), g.arr(), Transform3D())
		# Tay vịn bên phía phòng.
		var a := Vector3(x1 - 0.03, 0.94, z0 - 0.04)
		var b := Vector3(x1 - 0.03, 0.94 + H * 0.60, lerpf(z0, z1, 0.60) - 0.04)
		r.b.box(wd, Vector3(0.09, 1.12, 0.09), Transform3D(Basis(), Vector3(x1 - 0.03, 0.56, z0 + 0.02)), 0.012)
		r.b.beam(wd, a, b, 0.06, 0.05, 0.012)
		var nb := maxi(5, int((z0 - z1) * 0.60 / 0.29))
		for i in nb:
			var t := (i + 0.6) / nb * 0.60
			var p := Vector3(x1 - 0.03, H * t, lerpf(z0, z1, t))
			r.b.box(wd, Vector3(0.035, 0.90, 0.035), Transform3D(Basis(), p + Vector3(0, 0.46, 0)), 0.0)
	if r.fl > 0:
		var hl := HouseKit.hole(r.home)
		var y := 0.0
		for q: Array in [[Vector3(hl.end.x + 0.02, y, hl.position.y), Vector3(hl.end.x + 0.02, y, hl.end.y + 0.02)], [Vector3(hl.end.x + 0.02, y, hl.end.y + 0.02), Vector3(hl.position.x, y, hl.end.y + 0.02)]].slice(0, 2 if r.fl == int(r.home["floors"]) - 1 else 1):
			var A: Vector3 = q[0]
			var B: Vector3 = q[1]
			r.b.beam(wd, A + Vector3(0, 0.97, 0), B + Vector3(0, 0.97, 0), 0.07, 0.05, 0.012)
			r.b.box(wd, Vector3(0.09, 1.04, 0.09), Transform3D(Basis(), A + Vector3(0, 0.52, 0)), 0.012)
			var n := maxi(3, int(A.distance_to(B) / 0.19))
			for i in range(1, n):
				r.b.box(wd, Vector3(0.032, 0.95, 0.032), Transform3D(Basis(), A.lerp(B, float(i) / n) + Vector3(0, 0.48, 0)), 0.0)


# ---------- Bếp, lò sưởi ----------

static func _hearth(r: Rm, fine: bool) -> void:
	var w := 1.56
	var d := 0.52
	var f := r.spot(w, d, r.h, 0.75, "giua", [2, 1, 3, 0])
	if f == null:
		_stove(r)
		return
	r.tall(w + 0.1, 3.0)
	var h := r.h if not _open_roof(r) else 2.92
	var st: Material = tex("beige_wall_001", 1.2, Color(1.28, 1.34, 1.44)) if fine else GeoKit.mat("stone_wall")
	var br: Material = mt("voi_sach") if r.rank > 0 else GeoKit.mat("stone_wall")
	var jw := 0.28
	for sx: float in [-1.0, 1.0]:
		f.box(st, Vector3(jw, 1.12, d), Vector3(sx * (w * 0.5 - jw * 0.5), 0.56, d * 0.5), 0.02)
	f.box(br, Vector3(w - 0.12, h - 1.2, d - 0.10), Vector3(0, (h + 1.2) * 0.5, (d - 0.10) * 0.5), 0.02)
	if fine:
		f.box(st, Vector3(w, 0.22, d + 0.02), Vector3(0, 1.17, (d + 0.02) * 0.5), 0.02)
		f.box(mt("marble_w"), Vector3(w + 0.22, 0.06, d + 0.14), Vector3(0, 1.31, (d + 0.14) * 0.5), 0.02)
	else:
		f.box(mt("wood_dark"), Vector3(w + 0.10, 0.20, 0.18), Vector3(0, 1.22, d - 0.04), 0.03)
		f.box(mt("wood_dark"), Vector3(w + 0.22, 0.05, 0.27), Vector3(0, 1.345, d - 0.02), 0.012)
		f.box(st, Vector3(w, 0.10, d - 0.1), Vector3(0, 1.17, (d - 0.1) * 0.5), 0.0)
	var iw := w - jw * 2.0
	f.box(mt("soot"), Vector3(iw, 1.12, 0.03), Vector3(0, 0.56, 0.02), 0.0)
	for sx: float in [-1.0, 1.0]:
		f.box(mt("soot"), Vector3(0.02, 1.10, d - 0.05), Vector3(sx * (iw * 0.5 - 0.008), 0.55, d * 0.5 - 0.02), 0.0)
	f.box(mt("soot"), Vector3(iw, 0.03, d - 0.03), Vector3(0, 1.10, d * 0.5 - 0.02), 0.0)
	f.box(GeoKit.mat("stone_paving"), Vector3(w, 0.045, 0.36), Vector3(0, 0.022, d + 0.18), 0.012)
	for i in 3:
		f.cyl(mt("bark"), Vector3(-0.30, 0.12 + (0.09 if i == 2 else 0.0), 0.16 + i * 0.10 - (0.15 if i == 2 else 0.0)), Vector3(0.30, 0.13 + (0.10 if i == 2 else 0.0), 0.19 + i * 0.09 - (0.15 if i == 2 else 0.0)), 0.05, 0.045, 7)
	f.box(mt("ember"), Vector3(0.5, 0.04, 0.22), Vector3(0, 0.05, 0.24), 0.0)
	for sx: float in [-1.0, 1.0]:
		f.box(mt("iron"), Vector3(0.025, 0.03, 0.38), Vector3(sx * 0.24, 0.09, 0.25), 0.0)
		f.box(mt("iron"), Vector3(0.025, 0.26, 0.025), Vector3(sx * 0.24, 0.13, 0.44), 0.0)
	f.solid(Vector3(w, h, d), Vector3(0, h * 0.5, d * 0.5), false)
	f.light(Vector3(0, 0.62, d + 0.42), 1.15, 5.0, "lua")
	r.fires.append(f.p(Vector3(0, 0.14, 0.26)))
	if fine:
		r.model_at("candle_one", f, Vector3(-w * 0.42, 1.34, 0.36), 0.0, Vector3.ONE, false)
		r.model_at("candle_one", f, Vector3(w * 0.42, 1.34, 0.36), 0.0, Vector3.ONE, false)
		r.top(f, Vector3(-0.30, 1.34, 0.36), "lo")
		r.top(f, Vector3(0.26, 1.34, 0.36), "lo")
	else:
		# Nồi treo trên lửa, móc sắt, chảo treo cạnh lò.
		f.cyl(mt("iron"), Vector3(-iw * 0.5, 0.96, 0.30), Vector3(iw * 0.5, 0.96, 0.30), 0.012, 0.012, 6)
		f.cyl(mt("iron"), Vector3(0, 0.96, 0.30), Vector3(0, 0.72, 0.30), 0.008, 0.008, 5, true)
		r.model_at("pot_tall", f, Vector3(0, 0.44, 0.30), 0.4, Vector3.ONE, false)
		r.model_at("candle_wood", f, Vector3(-0.62, 1.37, 0.46), 0.3, Vector3.ONE, false)
		r.model_at("jar_white", f, Vector3(0.62, 1.37, 0.46), 0.0, Vector3.ONE * 0.7, false)
		r.model_at("pan", f, Vector3(0.0, 1.30, d + 0.075), 0.0, Vector3.ONE * 0.9, false).basis = f.bs * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI)
		r.top(f, Vector3(-0.22, 1.37, 0.46), "ke")
		r.top(f, Vector3(0.22, 1.37, 0.46), "ke")
		f.station("khuay", Vector3(0, 0, 0.94), PI, Vector3(0, 0, 0.98), {"job": "bep"})


## Bếp thấp xây gạch: hai lỗ than, dưới có ngăn củi. Kê được dưới cửa sổ.
static func _stove(r: Rm) -> void:
	var f := r.spot(1.30, 0.60, 0.84, 0.7, "goc")
	if f == null:
		return
	var br := GeoKit.mat("brick")
	f.box(br, Vector3(1.28, 0.30, 0.58), Vector3(0, 0.67, 0.29), 0.02)
	for x: float in [-0.56, 0.0, 0.56]:
		f.box(br, Vector3(0.16, 0.52, 0.56), Vector3(x, 0.26, 0.28), 0.015)
	f.box(mt("soot"), Vector3(1.2, 0.52, 0.02), Vector3(0, 0.26, 0.03), 0.0)
	f.box(mt("gach"), Vector3(1.32, 0.035, 0.62), Vector3(0, 0.835, 0.31), 0.01)
	for x: float in [-0.32, 0.32]:
		f.cyl(mt("iron"), Vector3(x, 0.835, 0.30), Vector3(x, 0.862, 0.30), 0.15, 0.15, 14)
		f.cyl(mt("ember"), Vector3(x, 0.85, 0.30), Vector3(x, 0.866, 0.30), 0.12, 0.12, 12, true)
	r.model_at("pot_low", f, Vector3(-0.32, 0.865, 0.30), 0.3, Vector3.ONE, false)
	r.model_at("pan", f, Vector3(0.32, 0.868, 0.42), PI * 0.9, Vector3.ONE, false)
	for i in 5:
		f.cyl(mt("bark"), Vector3(-0.44, 0.06 + 0.07 * (i / 3), 0.10 + 0.13 * (i % 3) + 0.06 * (i / 3)), Vector3(-0.10, 0.06 + 0.07 * (i / 3), 0.12 + 0.13 * (i % 3) + 0.06 * (i / 3)), 0.045, 0.04, 6)
	r.model_at("bucket", f, Vector3(0.28, 0, 0.30), 0.7, Vector3.ONE * 0.8, false)
	f.solid(Vector3(1.30, 0.85, 0.60), Vector3(0, 0.425, 0.30), false)
	f.light(Vector3(0, 1.05, 0.45), 0.7, 3.4, "lua")
	r.top(f, Vector3(0.0, 0.855, 0.16), "ban")


# ---------- Giường ----------

## Nệm, gối, chăn trên khung w x d, đầu giường ở phía -Z của khung (gốc giữa giường, trên mặt giường y).
static func _bedding(f: HallKit.F, w: float, d: float, y: float, col: String, pillows: int) -> void:
	f.box(mt("ga"), Vector3(w, 0.13, d), Vector3(0, y + 0.065, 0), 0.045)
	for i in pillows:
		var x := 0.0 if pillows == 1 else (-0.25 + 0.5 * i) * w
		f.box(mt("linen"), Vector3(minf(0.56, w * 0.72 / pillows), 0.12, 0.34), Vector3(x, y + 0.18, -d * 0.5 + 0.22), 0.05, Basis(Vector3.RIGHT, 0.12))
	f.box(mt(col), Vector3(w + 0.05, 0.10, d * 0.60), Vector3(0, y + 0.10, d * 0.195), 0.04)
	f.box(mt("linen"), Vector3(w + 0.055, 0.055, 0.16), Vector3(0, y + 0.135, -d * 0.085), 0.025)


static func _note_bed(r: Rm, f: HallKit.F, y: float, x: float) -> void:
	var go: Vector2 = r.pts["_dung"]
	var gc := r.near_cell(go, 5)
	if gc.x >= 0 and r.grid.is_point_solid(Vector2i(((go - r.grid.offset) / CELL).round())):
		go = r.grid.get_point_position(gc)
	r.beds.append({"lie": f.p(Vector3(x, y + 0.12, 0.14)), "yaw": f.yaw, "stand": Vector3(go.x, 0, go.y), "user": null, "f": f, "y": y})


static func _bed_poor(r: Rm) -> void:
	# Kê dọc theo tường.
	var f := r.spot(1.94, 0.92, 0.66, -1.0, "goc")
	if f == null:
		return
	var u: float = r.pts["_u"]
	var g := f.sub(Vector3(0, 0, 0.47), PI * 0.5 if u < 0.0 else -PI * 0.5)
	var wd := GeoKit.mat("wood_old")
	for sx: float in [-1.0, 1.0]:
		g.box(wd, Vector3(0.05, 0.18, 1.86), Vector3(sx * 0.42, 0.27, 0), 0.01)
		g.box(wd, Vector3(0.08, 0.66, 0.08), Vector3(sx * 0.41, 0.33, -0.90), 0.012)
		g.box(wd, Vector3(0.08, 0.46, 0.08), Vector3(sx * 0.41, 0.23, 0.90), 0.012)
	g.box(wd, Vector3(0.80, 0.26, 0.04), Vector3(0, 0.50, -0.90), 0.008)
	g.box(wd, Vector3(0.80, 0.14, 0.04), Vector3(0, 0.34, 0.90), 0.008)
	g.box(wd, Vector3(0.82, 0.03, 1.80), Vector3(0, 0.30, 0), 0.0)
	_bedding(g, 0.80, 1.76, 0.31, "chan" if r.rng.randf() < 0.6 else "chan_xanh", 1)
	f.solid(Vector3(1.94, 0.50, 0.92), Vector3(0, 0.25, 0.46), false)
	_note_bed(r, g, 0.31, 0.0)
	r.hold("goi", g, Vector3(0, 0.55, -0.62), 0)


static func _bed_double(r: Rm) -> void:
	var f := r.spot(1.36, 2.02, 0.92, 0.0, "", [1, 2, 3, 0], true)
	if f == null:
		_bed_poor(r)
		return
	r.tall(1.36, 1.0)
	var g := f.sub(Vector3(0, 0, 1.01))
	var wd := mt("wood") if r.rank < 2 else mt("wood_dark")
	for sx: float in [-1.0, 1.0]:
		g.box(wd, Vector3(0.05, 0.20, 1.90), Vector3(sx * 0.65, 0.33, 0), 0.012)
		for q: Array in [[-0.96, 0.92], [0.96, 0.66]]:
			g.box(wd, Vector3(0.08, float(q[1]), 0.08), Vector3(sx * 0.64, float(q[1]) * 0.5, q[0]), 0.015)
	g.box(wd, Vector3(1.22, 0.46, 0.045), Vector3(0, 0.64, -0.96), 0.015)
	g.box(wd, Vector3(1.22, 0.24, 0.045), Vector3(0, 0.46, 0.96), 0.015)
	g.box(wd, Vector3(1.26, 0.03, 1.86), Vector3(0, 0.36, 0), 0.0)
	_bedding(g, 1.24, 1.84, 0.375, "chan_xanh" if r.rng.randf() < 0.5 else "chan", 2)
	f.solid(Vector3(1.36, 0.58, 2.02), Vector3(0, 0.29, 1.01), false)
	for sx: float in [-1.0, 1.0]:
		_note_bed(r, g, 0.375, sx * 0.31)
	r.hold("goi", g, Vector3(0.31, 0.6, -0.68), 1)


static func _bed_gothic(r: Rm) -> void:
	var f := r.spot(1.50, 2.06, 1.54, 0.0, "", [1, 2, 3, 0], true)
	if f == null:
		_bed_double(r)
		return
	r.tall(1.5, 1.6)
	r.model_at("bed_gothic", f, Vector3(-0.03, 0, 1.07))
	var g := f.sub(Vector3(0, 0, 1.05))
	f.solid(Vector3(1.50, 0.70, 2.04), Vector3(0, 0.35, 1.03), false)
	_note_bed(r, g, 0.52, 0.0)
	r.hold("goi", g, Vector3(0.2, 0.7, -0.6), 2)


# ---------- Bàn ----------

static func _seat(r: Rm, f: HallKit.F, c: Vector3, turn: float, name: String, job := "ngoi", kind := "ngoi", extra := {}) -> bool:
	# c = gốc người ngồi trong khung f, quay mặt theo turn. Ghế nằm phía sau lưng 0,3 m.
	var g := f.sub(c, turn)
	var ctr := g.p(Vector3(0, 0, -0.30))
	var q := Rect2(Vector2(ctr.x, ctr.z) - Vector2(0.24, 0.24), Vector2(0.48, 0.48))
	if not r.free_rect(q, 0.0):
		return false
	r.mark(q, 1)
	var side := Vector3.INF
	for v: Vector3 in [Vector3(0.62, 0, -0.30), Vector3(-0.62, 0, -0.30), Vector3(0, 0, -0.95)]:
		var p := g.p(v)
		if r.joined([Vector2(p.x, p.z)]):
			side = v
			break
	if side == Vector3.INF:
		r.mark(q, -1)
		return false
	r.blocks.append(q)
	match name:
		"ghe_go":
			_plain_chair(g)
		"stool", "stool_white":
			r.model_at(name, g, Vector3(0, 0, -0.30), r.rng.randf() * TAU, Vector3(1, 1.0 if name == "stool" else 0.78, 1))
		"chair_blue":
			r.model_at(name, g, Vector3(0, 0, -0.32), 0.0, Vector3.ONE * 0.86)
		_:
			r.model_at(name, g, Vector3(0, 0, -0.30), 0.0, Vector3.ONE)
	g.solid(Vector3(0.44, 0.46, 0.42), Vector3(0, 0.23, -0.30), false)
	var e := {"job": job}
	e.merge(extra)
	g.station(kind, Vector3.ZERO, 0.0, side, e)
	return true


static func _plain_chair(f: HallKit.F) -> void:
	var wd := mt("wood")
	var cz := -0.30
	for sx: float in [-1.0, 1.0]:
		f.box(wd, Vector3(0.04, 0.43, 0.04), Vector3(sx * 0.18, 0.215, cz + 0.17), 0.006)
		f.box(wd, Vector3(0.04, 0.92, 0.04), Vector3(sx * 0.18, 0.46, cz - 0.18), 0.006, Basis(Vector3.RIGHT, -0.05))
	f.box(wd, Vector3(0.42, 0.035, 0.40), Vector3(0, 0.445, cz), 0.012)
	for y: float in [0.62, 0.76, 0.88]:
		f.box(wd, Vector3(0.36, 0.055, 0.018), Vector3(0, y, cz - 0.19 - 0.05 * (y - 0.46)), 0.004)


## Đồ bày trên bàn ăn: đĩa, cốc, bánh, nến.
static func _laid(r: Rm, f: HallKit.F, y: float, places: Array, fine: bool) -> void:
	for p: Vector3 in places:
		r.model_at("plate_china" if fine else "plate_wood", f, p + Vector3(0, y, 0), r.rng.randf() * TAU, Vector3.ONE * (1.15 if fine else 0.85), false)
		if not fine and r.rng.randf() < 0.6:
			r.model_at("spoon", f, p + Vector3(0.17, y + 0.022, 0), 0.2, Vector3.ONE * 0.7, false)


static func _dining(r: Rm) -> void:
	var small := r.hx < 2.0 or r.hz < 2.0
	var w := 1.10 if small else 1.60
	var d := 0.72 if small else 0.80
	var f := r.middle(w, d)
	if f == null:
		w = 0.90
		d = 0.62
		f = r.middle(w, d, 0.3)
		if f == null:
			return
	if w > 1.5 and r.rank == 1 and r.rng.randf() < 0.5:
		r.model_at("table_blue", f, Vector3.ZERO, 0.0, Vector3(0.67, 0.79, 0.72))
		f.solid(Vector3(w, 0.76, d), Vector3(0, 0.38, 0), false)
	else:
		HallKit.table(f, w, d, 0.76, "", "wood" if r.rank > 0 else "wood_old")
	var ch := "ghe_go" if r.rank > 0 and r.rng.randf() < 0.6 else ("chair_blue" if r.rank == 1 else "stool")
	var nx := 1 if w < 1.3 else 2
	for sz: float in [1.0, -1.0]:
		for i in nx:
			var x := 0.0 if nx == 1 else (-0.4 + 0.8 * i)
			_seat(r, f, Vector3(x, 0, sz * (d * 0.5 + 0.06)), PI if sz > 0.0 else 0.0, ch)
	_laid(r, f, 0.76, [Vector3(-0.32 if nx == 2 else 0.0, 0, d * 0.28), Vector3(0.38 if nx == 2 else 0.05, 0, -d * 0.28)], false)
	r.model_at("bread", f, Vector3(0.06, 0.765, 0.02), 0.6, Vector3.ONE * 1.5, false)
	r.model_at("candle_wood" if r.rank == 0 else "candle_one", f, Vector3(-w * 0.38, 0.76, 0), 0.0, Vector3.ONE, false)
	if r.rank == 0:
		HallKit.candle(f, Vector3(-w * 0.38, 0.97, 0), 0.03, 0.012)
	f.light(Vector3(-w * 0.2, 1.25, 0), 0.9, 4.2)
	r.top(f, Vector3(w * 0.40, 0.76, 0.06), "ban")
	r.top(f, Vector3(-0.12, 0.76, -d * 0.30), "ban")


static func _round_table(r: Rm) -> void:
	var f := r.middle(1.24, 1.24, 0.7)
	if f == null:
		_dining(r)
		return
	r.model_at("table_round", f, Vector3.ZERO, 0.0, Vector3(0.88, 0.77, 0.88))
	f.solid(Vector3(1.05, 0.77, 1.05), Vector3(0, 0.385, 0), false)
	for i in 4:
		var a := i * PI * 0.5
		_seat(r, f, Vector3(sin(a), 0, cos(a)) * 0.68, a + PI, "chair_green")
	_laid(r, f, 0.772, [Vector3(0.38, 0, 0), Vector3(-0.38, 0, 0), Vector3(0, 0, 0.38), Vector3(0, 0, -0.38)], true)
	r.model_at("candle_three", f, Vector3(0, 0.772, 0), 0.4, Vector3.ONE, false)
	f.light(Vector3(0, 1.35, 0), 1.1, 4.8)
	r.top(f, Vector3(0.20, 0.772, 0.22), "ban")
	r.top(f, Vector3(-0.22, 0.772, -0.20), "ban")


## Bàn tiệc dài của dinh thự: khăn trải, sáu ghế, chân nến bạc.
static func _long_table(r: Rm) -> void:
	var w := 2.7
	var d := 1.0
	var f := r.middle(w, d, 0.8)
	if f == null:
		_round_table(r)
		return
	HallKit.table(f, w, d, 0.77, "", "wood_dark")
	f.box(mt("linen"), Vector3(w - 0.5, 0.008, 0.42), Vector3(0, 0.773, 0), 0.0)
	for sz: float in [1.0, -1.0]:
		for i in 3:
			_seat(r, f, Vector3(-0.86 + 0.86 * i, 0, sz * (d * 0.5 + 0.06)), PI if sz > 0.0 else 0.0, "chair_green")
	_laid(r, f, 0.772, [Vector3(-0.86, 0, 0.32), Vector3(0, 0, 0.32), Vector3(0.86, 0, 0.32), Vector3(-0.86, 0, -0.32), Vector3(0, 0, -0.32), Vector3(0.86, 0, -0.32)], true)
	r.model_at("candle_three", f, Vector3(-0.62, 0.777, 0), 0.4, Vector3.ONE, false)
	r.model_at("candle_three", f, Vector3(0.62, 0.777, 0), 1.1, Vector3.ONE, false)
	r.model_at("teapot", f, Vector3(0.28, 0.777, 0.05), 0.7, Vector3.ONE, false)
	f.light(Vector3(0, 1.35, 0), 1.1, 5.0)
	r.top(f, Vector3(-0.30, 0.777, 0.04), "ban")
	r.top(f, Vector3(1.12, 0.777, -0.05), "ban")
	r.top(f, Vector3(-1.12, 0.777, 0.08), "ban")


## Đèn chùm giữa trần, cao hơn đầu người.
static func _chandelier(r: Rm) -> void:
	var c := r.zc
	if not r.stair.is_empty():
		c += Vector2(0.75, 2.4 if r.fl == 0 else 0.0)
	var top := (r.sto - SLAB if r.fl < int(r.home["floors"]) - 1 else r.h) - 0.02
	HallKit.chandelier(r.at(c.x, c.y), 2.42, top, 0.46, 6)


static func _low_table(r: Rm) -> void:
	var f := r.middle(1.30, 0.62, 0.4)
	if f == null:
		return
	r.model_at("table_low", f, Vector3.ZERO, 0.0, Vector3(0.72, 1.25, 0.92))
	f.solid(Vector3(1.30, 0.69, 0.62), Vector3(0, 0.345, 0), false)
	_seat(r, f, Vector3(0, 0, 0.37), PI, "stool")
	for k in 3:
		f.box(mt(["cloth_b", "linen", "cloth_g"][k]), Vector3(0.34, 0.05, 0.26), Vector3(-0.38, 0.715 + 0.05 * k, 0.02 * k), 0.015, Basis(Vector3.UP, 0.1 * k))
	r.model_at("candle_wood", f, Vector3(0.46, 0.69, -0.10), 0.0, Vector3.ONE, false)
	HallKit.candle(f, Vector3(0.46, 0.90, -0.10), 0.03, 0.012)
	f.light(Vector3(0.3, 1.15, 0), 0.8, 3.8)
	r.top(f, Vector3(0.10, 0.69, 0.05), "ban")


static func _desk(r: Rm) -> void:
	var f := r.spot(1.40, 0.68, 0.80, 1.0, "giua", [1, 3, 2, 0])
	if f == null:
		return
	var g := f.sub(Vector3(0, 0, 0.36))
	HallKit.table(g, 1.36, 0.64, 0.76, "", "wood_dark")
	# Hai hộc bàn.
	for sx: float in [-1.0, 1.0]:
		g.box(mt("wood_dark"), Vector3(0.36, 0.46, 0.50), Vector3(sx * 0.46, 0.46, 0), 0.01)
		for y: float in [0.34, 0.57]:
			g.box(mt("wood"), Vector3(0.30, 0.19, 0.015), Vector3(sx * 0.46, y, 0.255), 0.004)
			g.cyl(mt("bronze"), Vector3(sx * 0.46, y, 0.26), Vector3(sx * 0.46, y, 0.285), 0.014, 0.018, 7, true)
	HallKit.book(g, Vector3(0.02, 0.76, 0.06), 1, true, PI)
	HallKit.book(g, Vector3(-0.50, 0.76, -0.12), 2, false, 0.3)
	HallKit.book(g, Vector3(-0.50, 0.81, -0.12), 0, false, 0.1)
	HallKit.inkwell(g, Vector3(0.30, 0.76, -0.06))
	HallKit.papers(g, Vector3(0.48, 0.76, 0.12), 3)
	r.model_at("candle_one", g, Vector3(-0.28, 0.76, -0.18), 0.0, Vector3.ONE, false)
	g.light(Vector3(-0.1, 1.25, 0), 0.9, 4.2)
	_seat(r, g, Vector3(0, 0, 0.42), PI, "chair_carved", "viet", "viet", {"hand": Vector3(0, 0.80, 0.33), "slope": 0.0})
	for x: float in [0.62, -0.62, 0.5, -0.5]:
		var go := g.p(Vector3(x, 0, 0.72))
		if r.joined([Vector2(go.x, go.z)]):
			r.need.append(Vector2(go.x, go.z))
			r.pts["_dung"] = Vector2(go.x, go.z)
			r.hold("ngan_keo", g, Vector3(0.46 * signf(x), 0.5, 0.2), 2)
			break
	r.top(g, Vector3(0.56, 0.76, -0.14), "ban")


static func _workbench(r: Rm) -> void:
	var f := r.spot(1.70, 0.66, 0.90, 0.75, "giua")
	if f == null:
		return
	var wd := GeoKit.mat("wood_planks")
	f.box(wd, Vector3(1.70, 0.09, 0.62), Vector3(0, 0.84, 0.33), 0.015)
	for sx: float in [-1.0, 1.0]:
		for z: float in [0.10, 0.56]:
			f.box(wd, Vector3(0.10, 0.80, 0.10), Vector3(sx * 0.72, 0.40, z), 0.012)
	f.box(wd, Vector3(1.40, 0.04, 0.44), Vector3(0, 0.24, 0.33), 0.008)
	# Ê tô, bào, búa, đục, phoi bào.
	f.box(mt("wood_dark"), Vector3(0.30, 0.22, 0.05), Vector3(-0.50, 0.78, 0.67), 0.01)
	f.cyl(mt("iron"), Vector3(-0.50, 0.76, 0.64), Vector3(-0.50, 0.76, 0.78), 0.016, 0.016, 7)
	f.box(mt("wood"), Vector3(0.26, 0.07, 0.07), Vector3(0.10, 0.925, 0.30), 0.012, Basis(Vector3.UP, 0.3))
	f.box(mt("iron"), Vector3(0.012, 0.09, 0.05), Vector3(0.08, 0.965, 0.30), 0.0, Basis(Vector3.BACK, 0.5))
	f.cyl(mt("wood"), Vector3(0.42, 0.90, 0.20), Vector3(0.66, 0.90, 0.36), 0.013, 0.015, 6, true)
	f.box(mt("iron"), Vector3(0.045, 0.045, 0.12), Vector3(0.68, 0.91, 0.375), 0.004, Basis(Vector3.UP, 0.6))
	for i in 5:
		f.cyl(mt("wood"), Vector3(-0.2 + i * 0.09, 1.30, 0.03), Vector3(-0.2 + i * 0.09, 1.42, 0.03), 0.012, 0.014, 6, true)
		f.sbox(mt("iron"), Vector3(0.014 + 0.004 * i, 0.13, 0.004), Vector3(-0.2 + i * 0.09, 1.235, 0.03))
	f.box(mt("wood"), Vector3(0.62, 0.05, 0.035), Vector3(-0.02, 1.36, 0.02), 0.004)
	(r.hangs[int(r.pts["_mat"])] as Array).append([float(r.pts["_u"]) - 0.4, float(r.pts["_u"]) + 0.4, 1.1, 1.5])
	r.model_at("bucket", f, Vector3(0.30, 0.26, 0.33), 0.3, Vector3.ONE * 0.7, false)
	f.solid(Vector3(1.70, 0.90, 0.64), Vector3(0, 0.45, 0.33), false)
	f.station("dung", Vector3(0.1, 0, 0.98), PI, Vector3(0.1, 0, 1.02), {"job": "dung"})
	r.model_at("lantern", f, Vector3(0.70, 0.885, 0.16), 0.3, Vector3.ONE * 0.7, false)
	f.light(Vector3(0.5, 1.4, 0.4), 0.8, 4.0)
	r.top(f, Vector3(-0.20, 0.885, 0.20), "ban")
	r.hold("gio", f, Vector3(0.30, 0.45, 0.33), 0)


static func _shop_counter(r: Rm) -> void:
	var f := r.middle(1.70, 0.60, 0.8)
	if f == null:
		return
	HallKit.counter(f, 1.68, 0.58, 0.96)
	r.model_at("jar_white", f, Vector3(-0.66, 0.96, -0.05), 0.0, Vector3.ONE * 0.9, false)
	r.model_at("basket", f, Vector3(0.52, 0.96, 0.0), 0.2, Vector3.ONE, false)
	for i in 5:
		r.model_at("apple" if i % 2 == 0 else "onion", f, Vector3(0.42 + 0.09 * (i % 3), 0.985, -0.05 + 0.10 * (i / 3)), i * 1.3, Vector3.ONE, false)
	HallKit.book(f, Vector3(-0.18, 0.96, -0.06), 3, true, PI)
	r.model_at("candle_one", f, Vector3(-0.42, 0.96, 0.10), 0.0, Vector3.ONE, false)
	f.light(Vector3(-0.2, 1.5, 0), 0.9, 4.4)
	var p := f.p(Vector3(0, 0, -0.68))
	if r.joined([Vector2(p.x, p.z)]):
		f.station("dung", Vector3(0, 0, -0.62), 0.0, Vector3(0, 0, -0.68), {"job": "dung"})
		r.pts["_dung"] = Vector2(p.x, p.z)
		r.need.append(Vector2(p.x, p.z))
		r.hold("ngan_keo", f, Vector3(0.3, 0.7, -0.25), 1)
	r.top(f, Vector3(0.12, 0.96, 0.08), "ban")


# ---------- Tủ, rương, kệ ----------

## Món một mô hình kê sát tường; kind != "" thì lục được.
static func _case(r: Rm, name: String, kind: String, w: float, d: float, ht: float, tier: int) -> void:
	var f := r.spot(w, d, ht, 0.0 if kind == "" else 0.66, "goc" if ht > 1.3 else "")
	if f == null:
		return
	if ht > 1.0:
		r.tall(w, ht)
	var bb: AABB = mesh(name).get_meta("size")
	var back: float = {"chest_iron": 0.19, "chest_wood": 0.06}.get(name, 0.02)      # chừa sau lưng cho nắp rương lật
	var mi := r.model_at(name, f, Vector3(-bb.get_center().x, 0, back - bb.position.z))
	f.solid(Vector3(w - 0.04, ht, d - 0.04), Vector3(0, ht * 0.5, d * 0.5), false)
	if kind != "":
		r.hold(kind, f, Vector3(0, minf(ht * 0.6, 1.0), d * 0.6), tier, mi)
	if ht < 1.3 and ht > 0.45:
		var z := d * 0.5
		match name:
			"commode":
				r.model_at("vase_blue" if r.rng.randf() < 0.5 else "bust", f, Vector3(-0.38, ht, z), 0.2, Vector3.ONE * 0.8, false)
			"cabinet_white":
				r.model_at("jar_white", f, Vector3(-0.36, ht, z), 0.0, Vector3.ONE * 0.8, false)
		if not kind.begins_with("ruong") and name != "shelf_red":
			r.top(f, Vector3(0.24 if w > 0.7 else 0.0, ht, z), "tu")
	if name == "shelf_red":
		for y: float in [0.30, 0.62]:
			r.model_at("plate_wood", f, Vector3(0, y, 0.10), 0.0, Vector3.ONE * 0.8, false).basis = f.bs * Basis(Vector3.RIGHT, 1.2)
		r.top(f, Vector3(0.0, 0.62, 0.22), "ke")


static func _hutch(r: Rm) -> void:
	var big := r.rank == 2
	var n := "hutch" if big else "dresser_blue"
	var w := 2.04 if big else 1.02
	var d := 0.64 if big else 0.68
	var ht := 2.24 if big else 2.57
	var f := r.spot(w, d, ht, 0.7, "goc")
	if f == null:
		if big:
			_case(r, "commode", "ngan_keo", 1.22, 0.60, 1.22, 2)
		else:
			_case(r, "cupboard_low", "tu", 0.86, 0.54, 0.50, 1)
		return
	r.tall(w, ht)
	var bb: AABB = mesh(n).get_meta("size")
	var mi := r.model_at(n, f, Vector3(-bb.get_center().x, 0, 0.02 - bb.position.z))
	f.solid(Vector3(w - 0.04, ht, d - 0.04), Vector3(0, ht * 0.5, d * 0.5), false)
	r.hold("tu", f, Vector3(0, 0.9, d * 0.6), 2 if big else 1, mi)
	if big:
		r.top(f, Vector3(0.0, 0.875, 0.44), "tu")
	else:
		for q: Array in [[-0.24, 1.42], [0.12, 1.42], [-0.10, 1.78], [0.24, 1.78]]:
			r.model_at("plate_china", f, Vector3(q[0], q[1], 0.16), 0.0, Vector3.ONE * 1.1, false).basis = f.bs * Basis(Vector3.RIGHT, 1.25)
		r.top(f, Vector3(0.0, 1.165, 0.30), "ke")


static func _shelf(r: Rm) -> void:
	var f := r.spot(1.38, 0.58, 2.06, 0.6, "goc")
	if f == null:
		_case(r, "cupboard_low", "tu", 0.86, 0.54, 0.50, 1)
		return
	r.tall(1.4, 2.1)
	r.model_at("shelf_worn", f, Vector3(0, 0, 0.30))
	f.solid(Vector3(1.36, 2.05, 0.56), Vector3(0, 1.02, 0.29), false)
	var ys := [0.13, 0.48, 0.83, 1.19, 1.55]
	for i in ys.size():
		var y: float = ys[i]
		match (i + r.rng.randi() % 3) % 4:
			0:
				r.model_at("basket", f, Vector3(-0.35, y, 0.30), 0.0, Vector3.ONE, false)
				r.model_at("pot_low", f, Vector3(0.30, y, 0.30), 0.0, Vector3.ONE * 0.9, false)
			1:
				for k in 3:
					r.model_at("jar_white", f, Vector3(-0.42 + k * 0.40, y, 0.30), k * 1.1, Vector3.ONE * 0.8, false)
			2:
				f.box(mt("wood"), Vector3(0.42, 0.22, 0.34), Vector3(-0.35, y + 0.11, 0.30), 0.01)
				f.box(mt("cloth_b"), Vector3(0.40, 0.16, 0.30), Vector3(0.30, y + 0.08, 0.30), 0.03)
			_:
				r.model_at("basket_tall", f, Vector3(-0.30, y, 0.30), 0.4, Vector3.ONE, false)
				r.model_at("teapot", f, Vector3(0.35, y, 0.30), 0.9, Vector3.ONE, false)
	r.hold("ke", f, Vector3(0, 1.1, 0.35), 0)


static func _goods(r: Rm) -> void:
	var f := r.spot(1.50, 0.44, 1.98, 0.6)
	if f == null:
		return
	r.tall(1.5, 2.0)
	HallKit.goods_shelf(f, 1.48, 1.95)
	r.hold("ke", f, Vector3(0, 1.1, 0.25), 1)
	f.station("ke", Vector3(0, 0, 0.92), PI, Vector3(0, 0, 0.96), {"job": "dung", "y": [1.0, 1.4]})


static func _books(r: Rm) -> void:
	var f := r.spot(1.30, 0.36, 2.15, 0.7)
	if f == null:
		return
	r.tall(1.4, 2.2)
	HallKit.bookcase(f, 1.28, 2.05)
	r.hold("ke", f, Vector3(0, 1.1, 0.2), 2)
	f.station("ke", Vector3(0, 0, 0.82), PI, Vector3(0, 0, 0.86), {"job": "dung", "y": [1.0, 1.4]})


static func _wall_shelf(r: Rm) -> void:
	var f := r.hang(0.96, 1.32, 1.80)
	if f == null:
		return
	var wd := mt("wood") if r.rank > 0 else GeoKit.mat("wood_old")
	f.box(wd, Vector3(0.94, 0.03, 0.20), Vector3(0, 1.45, 0.10), 0.006)
	for sx: float in [-1.0, 1.0]:
		f.beam(wd, Vector3(sx * 0.36, 1.30, 0.015), Vector3(sx * 0.36, 1.44, 0.16), 0.03, 0.03)
	r.model_at("jar_white", f, Vector3(-0.32, 1.465, 0.10), 0.0, Vector3.ONE * 0.6, false)
	r.model_at("cup", f, Vector3(-0.10, 1.465, 0.10), 1.0, Vector3.ONE, false)
	r.model_at("cup", f, Vector3(0.02, 1.465, 0.09), 2.0, Vector3.ONE, false)
	r.top(f, Vector3(0.30, 1.465, 0.10), "ke")


static func _console(r: Rm) -> void:
	var f := r.spot(1.56, 0.58, 0.92, 0.6, "giua")
	if f == null:
		return
	r.model_at("console", f, Vector3(0, 0, 0.33), 0.0, Vector3(1, 0.92, 0.9))
	f.solid(Vector3(1.5, 0.87, 0.54), Vector3(0, 0.435, 0.29), false)
	r.model_at("candle_big", f, Vector3(-0.50, 0.872, 0.28), 0.5, Vector3.ONE * 0.8, false)
	r.model_at("vase_blue", f, Vector3(0.52, 0.872, 0.26), 0.0, Vector3.ONE * 0.8, false)
	f.light(Vector3(-0.4, 1.75, 0.5), 1.1, 5.0)
	r.top(f, Vector3(-0.10, 0.872, 0.30), "tu")
	r.top(f, Vector3(0.20, 0.872, 0.34), "tu")


# ---------- Ghế ----------

static func _sofa(r: Rm) -> void:
	var f := r.spot(1.60, 0.70, 0.82, 0.55, "giua")
	if f == null:
		return
	r.model_at("sofa", f, Vector3(0, 0, 0.37))
	f.solid(Vector3(1.56, 0.44, 0.64), Vector3(0, 0.22, 0.35), false)
	for x: float in [-0.36, 0.36]:
		f.station("ngoi", Vector3(x, 0, 0.72), 0.0, Vector3(x, 0, 1.06), {"job": "ngoi"})


static func _armchair(r: Rm) -> void:
	var n := "armchair" if r.rng.randf() < 0.6 else "rocker"
	var f := r.spot(0.88, 0.84, 1.0, 0.5, "goc")
	if f == null:
		return
	r.model_at(n, f, Vector3(0, 0 if n == "armchair" else -0.10, 0.44), r.rng.randf_range(-0.25, 0.25))
	f.solid(Vector3(0.78, 0.44, 0.72), Vector3(0, 0.22, 0.42), false)
	if n == "armchair":
		f.station("ngoi", Vector3(0, 0, 0.80), 0.0, Vector3(0, 0, 1.22), {"job": "ngoi"})


static func _settle(r: Rm) -> void:
	var f := r.spot(1.18, 0.52, 0.90, 0.5)
	if f == null:
		return
	r.model_at("settle", f, Vector3(0, 0, 0.27))
	f.solid(Vector3(1.14, 0.45, 0.48), Vector3(0, 0.225, 0.26), false)
	f.station("ngoi", Vector3(0, 0, 0.58), 0.0, Vector3(0, 0, 0.92), {"job": "ngoi"})
	r.model_at("basket_tall", f, Vector3(-0.36, 0.20, 0.26), 0.3, Vector3.ONE * 0.8, false)


static func _side_chair(r: Rm, n: String) -> void:
	var f := r.spot(0.54, 0.56, 0.9, 0.0, "goc")
	if f == null:
		return
	r.model_at(n, f, Vector3(0, 0, 0.30), 0.0 if n != "stool" else 0.8, Vector3.ONE * (0.86 if n == "chair_blue" else 1.0))
	f.solid(Vector3(0.44, 0.45, 0.42), Vector3(0, 0.225, 0.29), false)


static func _spinning(r: Rm) -> void:
	var f := r.middle(0.62, 1.10, 0.5)
	if f == null:
		return
	r.model_at("spinning_wheel", f, Vector3.ZERO)
	f.solid(Vector3(0.46, 0.95, 0.98), Vector3(0, 0.47, 0), false)
	_seat(r, f, Vector3(-0.42, 0, 0.2), PI * 0.5, "stool")
	r.model_at("basket", f, Vector3(0.42, 0, 0.30), 0.2, Vector3.ONE, false)


# ---------- Đồ lặt vặt ----------

static func _barrels(r: Rm) -> void:
	var f := r.spot(0.78, 0.78, 0.90, 0.0, "goc")
	if f == null:
		return
	r.model_at("barrel_wine", f, Vector3(0, 0, 0.40), r.rng.randf() * TAU)
	f.solid(Vector3(0.70, 0.88, 0.70), Vector3(0, 0.44, 0.40), false)


static func _sacks(r: Rm) -> void:
	var f := r.spot(0.98, 0.56, 0.62, 0.0, "goc")
	if f == null:
		return
	for i in 3:
		var x := [-0.24, 0.24, 0.02][i] as float
		var y := 0.0 if i < 2 else 0.13
		f.lathe(tex("rough_linen", 0.35, Color(0.78, 0.64, 0.48)), "am2_bao", [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.215, 0.05), Vector2(0.205, 0.20), Vector2(0.20, 0.36), Vector2(0.17, 0.46), Vector2(0.075, 0.53), Vector2(0.045, 0.555), Vector2(0.095, 0.62), Vector2(0.06, 0.60), Vector2(0, 0.57)], 14, Vector3(x, y, 0.28 if i < 2 else 0.34), false, (Basis(Vector3.UP, i * 1.1) if i < 2 else Basis(Vector3.RIGHT, 1.35) * Basis(Vector3.UP, 0.4)) * Basis.from_scale(Vector3(1.0, 1.0 if i < 2 else 0.8, 0.86)))
	f.solid(Vector3(0.92, 0.55, 0.50), Vector3(0, 0.275, 0.28), false)


static func _baskets(r: Rm) -> void:
	var f := r.spot(0.80, 0.42, 0.40, 0.45, "goc")
	if f == null:
		return
	r.model_at("basket_tall", f, Vector3(-0.18, 0, 0.22), 0.5, Vector3.ONE * 1.35)
	r.model_at("basket", f, Vector3(0.24, 0, 0.20), 1.4, Vector3.ONE, false)
	for i in 4:
		r.model_at("onion" if i % 2 == 0 else "apple", f, Vector3(0.18 + 0.08 * (i % 2), 0.03, 0.12 + 0.09 * (i / 2)), i * 1.7, Vector3.ONE, false)
	f.solid(Vector3(0.78, 0.26, 0.38), Vector3(0, 0.13, 0.21), false)
	r.hold("gio", f, Vector3(-0.1, 0.25, 0.25), 0)


static func _bucket(r: Rm) -> void:
	var f := r.spot(0.42, 0.42, 0.60, 0.0, "goc")
	if f == null:
		return
	r.model_at("bucket", f, Vector3(0, 0, 0.21), 0.8)
	f.solid(Vector3(0.34, 0.36, 0.34), Vector3(0, 0.18, 0.21), false)
	# Chổi dựng góc.
	f.cyl(mt("wood"), Vector3(-0.17, 0.02, 0.16), Vector3(-0.19, 1.25, 0.03), 0.012, 0.012, 6)
	f.lathe(GeoKit.flat("am2_rom", Color(0.55, 0.44, 0.24), 0.95), "am2_choi", [Vector2(0.075, 0), Vector2(0.06, 0.16), Vector2(0.022, 0.30), Vector2(0, 0.30)], 8, Vector3(-0.17, 0.0, 0.16))


static func _tub(r: Rm) -> void:
	var f := r.spot(0.66, 0.66, 0.40, 0.0, "goc")
	if f == null:
		return
	r.model_at("tub", f, Vector3(0, 0, 0.33))
	f.solid(Vector3(0.60, 0.34, 0.60), Vector3(0, 0.17, 0.33), false)


## Đống lưới chài, phao, mái chèo dựng vách.
static func _nets(r: Rm) -> void:
	var f := r.spot(0.90, 0.60, 0.55, 0.0, "goc")
	if f == null:
		return
	var m := mt("sack")
	for i in 3:
		f.lathe(m, "am2_luoi%d" % i, [Vector2(0.40 - 0.09 * i, 0.0), Vector2(0.42 - 0.09 * i, 0.07), Vector2(0.33 - 0.09 * i, 0.15), Vector2(0, 0.17)], 11, Vector3(0.03 * i, 0.12 * i, 0.31), false, Basis(Vector3.UP, i * 0.9) * Basis.from_scale(Vector3(1.0, 1.0, 0.68)))
	for i in 5:
		f.cyl(mt("wood"), Vector3(-0.30 + i * 0.14, 0.24 + 0.05 * (i % 2), 0.42 - 0.06 * (i % 3)), Vector3(-0.23 + i * 0.14, 0.27 + 0.05 * (i % 2), 0.45 - 0.06 * (i % 3)), 0.045, 0.045, 8, true)
	f.solid(Vector3(0.84, 0.36, 0.56), Vector3(0, 0.18, 0.30), false)


static func _cloth(r: Rm) -> void:
	var f := r.spot(0.94, 0.50, 0.62, 0.5)
	if f == null:
		return
	for i in 6:
		var x := -0.30 + 0.30 * (i % 3) + (0.0 if i < 3 else 0.02)
		var y := 0.09 + 0.17 * (i / 3)
		f.cyl(mt(["cloth_b", "velvet", "cloth_g", "linen", "sack", "cloth_b"][i]), Vector3(x, y, 0.03), Vector3(x, y, 0.47), 0.085, 0.085, 11)
	f.solid(Vector3(0.90, 0.36, 0.46), Vector3(0, 0.18, 0.25), false)
	r.hold("vai", f, Vector3(0, 0.4, 0.25), 1)


static func _planks(r: Rm) -> void:
	var f := r.spot(1.00, 0.30, 2.2, 0.0, "goc")
	if f == null:
		return
	r.tall(1.0, 2.2)
	for i in 5:
		f.box(GeoKit.mat("wood_planks"), Vector3(0.17, 2.0 + 0.1 * (i % 3), 0.03), Vector3(-0.36 + i * 0.18, 1.02 + 0.05 * (i % 3), 0.14 - 0.015 * (i % 2)), 0.004, Basis(Vector3.RIGHT, -0.09))
	f.solid(Vector3(0.96, 2.0, 0.26), Vector3(0, 1.0, 0.14), false)


## Cá khô, hành, thảo mộc treo dưới dầm; áo phơi trên dây.
static func _hung(r: Rm) -> void:
	var y := 2.77 if _open_roof(r) else r.h - 0.14
	var z := r.rng.randf_range(-0.3, 0.3) * r.hz
	var f := r.at(r.zc.x, r.zc.y + z, 0.0)
	f.cyl(mt("rope"), Vector3(-r.hx, y - 0.05, 0), Vector3(r.hx, y - 0.05, 0), 0.007, 0.007, 4, true)
	for i in 6:
		var x := lerpf(0.0, r.hx - 0.3, (i + 0.5) / 6.0)
		if i % 3 == 2:
			for k in 3:
				r.model_at("onion", f, Vector3(x + 0.03 * (k - 1), y - 0.17 - 0.06 * k, 0.02 * (k % 2)), k * 1.9, Vector3.ONE, false)
			continue
		f.cyl(mt("rope"), Vector3(x, y - 0.05, 0), Vector3(x, y - 0.12, 0), 0.004, 0.004, 4, true)
		f.lathe(GeoKit.flat("am2_ca", Color(0.50, 0.42, 0.30), 0.6), "am2_ca", [Vector2(0.0, 0.0), Vector2(0.045, -0.02), Vector2(0.012, -0.07), Vector2(0.034, -0.15), Vector2(0.028, -0.24), Vector2(0.0, -0.30)], 7, Vector3(x, y - 0.12, 0), true, Basis(Vector3.UP, 0.4 * i) * Basis.from_scale(Vector3(1, 1, 0.45)))


static func _picture(r: Rm) -> void:
	var big := r.rng.randf() < 0.6 and r.rank > 0
	var f := r.hang(0.74 if big else 0.66, 1.18 if big else 1.32, 2.05 if big else 1.86)
	if f == null:
		return
	if big:
		r.model_at("frame_b", f, Vector3(0, 1.62, 0.014), 0.0, Vector3.ONE, false)
		return
	r.model_at("frame_a", f, Vector3(0, 1.60, 0.014), 0.0, Vector3.ONE, false)
	# Tranh sơn dầu thật thế kỷ 17-18 (The Met, CC0), lồng sau khung.
	var g := TownProps.Geo.new()
	var n := Vector3(0, 0, 1)
	g.quad(Vector3(-0.265, 1.795, 0.019), Vector3(0.265, 1.795, 0.019), Vector3(0.265, 1.395, 0.019), Vector3(-0.265, 1.395, 0.019), n, n, n, n, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	f.put(_canvas(r.rng.randi() % PAINTINGS), g)


static func _canvas(i: int) -> Material:
	var key := "tranh%d" % i
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(T + "tranh_%d_a.jpg" % i)
		m.roughness = 0.42
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats[key] = m
	return _mats[key]


static func _mirror(r: Rm) -> void:
	var f := r.hang(0.54, 1.10, 2.0)
	if f != null:
		r.model_at("mirror", f, Vector3(0, 1.56, 0.012), 0.0, Vector3.ONE, false)


static func _sconces(r: Rm) -> void:
	for i in 2:
		var f := r.hang(0.26, 1.60, 2.25)
		if f != null:
			HallKit.sconce(f, 1.82)
			if i == 0:
				f.light(Vector3(0, 1.98, 0.30), 0.8, 4.2)


static func _curtains(r: Rm) -> void:
	var m := mt("velvet") if r.rank == 2 else mt("cloth_g" if absi(hash(str(r.home["id"]))) % 2 == 0 else "linen")
	for q: Array in r.win_f:
		var s: int = q[0]
		if q[3] != "" or s == 3 and not r.stair.is_empty() and not HouseShell.manor(r.home):
			continue
		var f := r.wall_f(s, float(q[1]))
		var hw := float(q[2])
		if absf(float(q[1]) - r.along(s)) + hw + 0.16 > (r.hx if s < 2 else r.hz):
			continue
		var y1 := minf(r.h - 0.14, 2.62)
		f.cyl(mt("bronze"), Vector3(-hw - 0.14, y1, 0.09), Vector3(hw + 0.14, y1, 0.09), 0.012, 0.012, 6)
		for sx: float in [-1.0, 1.0]:
			for i in 5:
				var x := sx * (hw + 0.10 - i * 0.055)
				var y0 := 0.80 + 0.012 * i
				f.box(m, Vector3(0.062, y1 - y0, 0.035), Vector3(x, (y0 + y1) * 0.5, 0.09 + 0.016 * (i % 2)), 0.014)


static func _rug(r: Rm) -> void:
	# Thảm nằm ở quãng sàn trống lớn nhất, không đội chân đồ đạc (mỏng 1 cm, đồ kê đè lên mép được).
	var big := HouseShell.manor(r.home)
	var w := minf(r.hx * (1.25 if big else 1.0), 3.6 if big else 2.2)
	var d := minf(r.hz * (1.25 if big else 0.9), 3.0 if big else 1.7)
	var c := r.zc + (Vector2(0.75 if big else 0.25, 1.9 if big else 0.0) if not r.stair.is_empty() else Vector2.ZERO)
	var hue := absi(hash(str(r.home["id"]) + "tham%d" % (r.fl + r.zi * 5)))
	var pal: Array = [[Color(1.35, 0.62, 0.52), Color(0.62, 0.70, 0.86)], [Color(0.72, 0.84, 1.02), Color(1.30, 0.72, 0.58)], [Color(1.55, 1.18, 0.78), Color(1.20, 0.60, 0.50)]][hue % 3]
	var f := r.at(c.x, c.y)
	var cream := tex("rough_linen", 0.5, Color(0.86, 0.70, 0.50))
	# Tua hai đầu, viền ngoài, đường chỉ kem, lòng thảm, hoa giữa: mỗi lớp nhô 1,5 mm.
	f.box(cream, Vector3(w + 0.14, 0.006, d - 0.04), Vector3(0, 0.003, 0), 0.0)
	f.box(tex("floral_jacquard", 0.5, pal[0]), Vector3(w, 0.010, d), Vector3(0, 0.005, 0), 0.0)
	f.box(cream, Vector3(w - 0.34, 0.0115, d - 0.34), Vector3(0, 0.00575, 0), 0.0)
	f.box(tex("floral_jacquard", 0.8, pal[1]), Vector3(w - 0.39, 0.013, d - 0.39), Vector3(0, 0.0065, 0), 0.0)
	var a := minf(w, d) * 0.34
	f.box(cream, Vector3(a + 0.05, 0.0145, a + 0.05), Vector3(0, 0.00725, 0), 0.0, Basis(Vector3.UP, PI * 0.25))
	f.box(tex("floral_jacquard", 0.45, pal[0]), Vector3(a, 0.016, a), Vector3(0, 0.008, 0), 0.0, Basis(Vector3.UP, PI * 0.25))
