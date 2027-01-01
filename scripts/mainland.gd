class_name Mainland
extends Node3D
## Lục địa tây nam của Đông Lam (ROADMAP J3, docs/superpowers/specs/2026-11-30-quoc-gia-va-luc-dia-design.md).
##
## Bờ biển chạy chéo theo hướng tây bắc ↔ đông nam, cách gốc toạ độ chừng 5 km về phía tây nam
## (tây = -X, nam = +Z), nằm ngoài vòng đảo cũ nên không đảo nào phải dời.
##
## Địa hình nạp theo vùng quanh camera:
##   - "khối" 1024 m: lưới thô 16 m, dựng hết một lần lúc vào game (chân trời), kèm rừng thưa nhìn từ xa;
##   - khối nào camera tới gần (< SPLIT_R) thì tách thành 16 ô 256 m: ô xa lưới 8 m, ô gần lưới 4 m
##     (bằng độ mịn của đảo) kèm cây chi tiết và va chạm cây; mọi ô có va chạm địa hình (HeightMapShape3D).
## Lưới, màu, vị trí cây được tính ở luồng phụ (WorkerThreadPool); luồng chính chỉ tạo mesh / shape,
## mỗi khung vài ô, nên không khựng. Mép ô có "váy" thả xuống che khe giữa hai độ mịn.
##
## Các điểm trên bờ (thủ phủ, đồn, làng) là Island bình thường (def "main": true) nối vào cuối
## danh sách đảo của world.gd; độ cao của chúng lấy từ lục địa, phần san nền (thị trấn, _flats)
## được chép sang đây để lưới lục địa trùng khớp với nhà cửa.

const SW := Vector2(-0.70710678, 0.70710678)      # hướng vào đất liền
const ALONG := Vector2(0.70710678, 0.70710678)    # dọc bờ (+ = về đông nam)
const DOCK_DEPTH := -9.3
const COAST_U := 4950.0          # khoảng cách trung bình từ gốc tới bờ, theo hướng SW
const COAST_MIN := 4300.0        # bờ không bao giờ gần gốc hơn mức này (lối tắt cho biển sâu)
const DEEP := -30.0
const TILE := 256.0
const SUPER := 1024.0
const PER_SUPER := 4
const FINE_N := 64               # ô gần: 4 m
const MID_N := 32                # ô xa: 8 m
const FAR_N := 64                # khối: 16 m
const FINE_R := 260.0            # ô cách camera dưới mức này thì dựng lưới mịn + cây chi tiết
const SPLIT_R := 1100.0          # khối cách camera dưới mức này thì tách ô
const HYST := 120.0
const MAX_RUNNING := 8
const TREE_MID := 700.0
const TREE_FAR := 4500.0
const SUNK := -130.0             # mặt va chạm chỗ không vẽ lưới
const DEEP_CUT := -12.0          # ô lưới sâu hơn mức này ở cả bốn góc thì bỏ, không vẽ

## Vịnh / mũi đất trên bờ: [vị trí dọc bờ v, độ lõm vào (+) / lồi ra (-), bề rộng].
const BAYS := [
	[-495.0, 700.0, 650.0],      # vịnh lớn: hang chiến hạm Bạch Cốt (legends.gd) nằm giữa vịnh
	[900.0, 170.0, 260.0],       # cảng thủ phủ
	[-2300.0, -260.0, 420.0],    # mũi đá có đồn
	[-1350.0, 70.0, 160.0],
	[2350.0, 80.0, 170.0],
	[3650.0, 60.0, 150.0],
	# O2: cảng hai thành phố mới, bãi làng muối (bản đồ to ra, bờ dài tới ±8700 m).
	[5600.0, 150.0, 240.0],
	[-4600.0, 130.0, 230.0],
	[7300.0, 70.0, 170.0],
]

## Các điểm trên bờ. v = vị trí dọc bờ, inland = tâm lùi vào đất liền bao xa.
## Thêm mới ở CUỐI để chỉ số trong world.islands (save: last_port) không đổi.
const SITES := [
	{"id": "lam_hai", "name": "Thành Lam Hải", "v": 900.0, "inland": 200.0, "r": 300.0, "h": 30.0, "seed": 263,
		"port": "Cảng Lam Hải", "city": true, "chests": 0,
		"rumor": "Lam Hải là kinh đô của Đông Lam. Thuyền Xích Thạch mà vào vịnh này thì đừng mong ra."},
	{"id": "ghenh_da", "name": "Mũi Ghềnh Đá", "v": -2300.0, "inland": 130.0, "r": 210.0, "h": 30.0, "seed": 271,
		"kind": "fort", "chests": 0},
	{"id": "rach_dua", "name": "Làng Rạch Dừa", "v": -1350.0, "inland": 95.0, "r": 150.0, "h": 20.0, "seed": 277,
		"kind": "village", "chests": 0},
	{"id": "bai_dai", "name": "Làng Bãi Dài", "v": 2350.0, "inland": 95.0, "r": 150.0, "h": 20.0, "seed": 281,
		"kind": "village", "chests": 0},
	{"id": "go_sim", "name": "Làng Gò Sim", "v": 3650.0, "inland": 95.0, "r": 150.0, "h": 20.0, "seed": 283,
		"kind": "village", "chests": 0},
	# --- O2 (30/11): hai thành phố cảng + làng mới, mỗi nơi bố cục riêng (scripts/towns.gd, khoá "layout"). ---
	{"id": "kim_sa", "name": "Phố Kim Sa", "v": 5600.0, "inland": 190.0, "r": 290.0, "h": 24.0, "seed": 307,
		"port": "Cảng Kim Sa", "kind": "town", "layout": "market", "chests": 0,
		"rumor": "Kim Sa là chợ lớn nhất bờ đông. Muối, gốm, rượu nho trong đất liền đều chở về đây rồi mới xuống tàu."},
	{"id": "vong_hai", "name": "Thành Vọng Hải", "v": -4600.0, "inland": 190.0, "r": 290.0, "h": 30.0, "seed": 311,
		"port": "Cảng Vọng Hải", "kind": "town", "layout": "citadel", "chests": 0,
		"rumor": "Thành Vọng Hải xây trên đồi, gác chuông nhìn thấy buồm từ cách nửa ngày đường."},
	{"id": "ruong_muoi", "name": "Làng Ruộng Muối", "v": 7300.0, "inland": 110.0, "r": 160.0, "h": 16.0, "seed": 313,
		"kind": "town", "layout": "salt", "chests": 0},
	{"id": "lo_gom", "name": "Làng Lò Gốm", "v": -3450.0, "inland": 420.0, "r": 140.0, "h": 24.0, "seed": 317,
		"kind": "town", "layout": "pottery", "chests": 0},
	{"id": "doi_che", "name": "Làng Đồi Nho", "v": 1750.0, "inland": 430.0, "r": 150.0, "h": 24.0, "seed": 331,
		"kind": "town", "layout": "tea", "chests": 0},
]

## Loại cây / đá rải trên lục địa: [tên cũ, true = cây (scripts/veg_lod.gd chọn loài: VEG_KIND), cỡ min, cỡ max, bán kính va chạm (cây: theo loài)].
const VEG := [
	["tree_default", true, 4.6, 7.0, 0.4],
	["tree_oak_dark", true, 4.6, 7.4, 0.4],
	["tree_palmTall", true, 5.0, 7.5, 0.3],
	["plant_bushLarge", true, 3.0, 4.6, 0.0],
	["rock_largeA", false, 2.6, 6.0, 1.6],
]
const VEG_KIND := [VegLod.TREE, VegLod.OAK, VegLod.PALM, VegLod.BUSH]
const NATURE := "res://assets/kenney_nature/"

## O2: thứ tự các điểm trên đường bộ dọc bờ (tây bắc -> đông nam), có rẽ vào làng trong đất liền.
const ROUTE := ["vong_hai", "lo_gom", "ghenh_da", "rach_dua", "lam_hai", "doi_che", "bai_dai", "go_sim", "kim_sa", "ruong_muoi"]
const ROAD_W := 3.0              # nửa bề rộng mặt đường
const ROAD_S := 170.0            # đường giữa hai nơi lùi vào đất liền ít nhất chừng này (tránh vách bờ)
const ROAD_GRADE := 0.22         # dốc tối đa của mặt đường
const ROAD_CELL := 64.0

var world: Node
var site_defs: Array = []        # def đầy đủ (x, z, port_angle...) cho world dựng Island
var clear_zones: Array = []      # [Vector2 tâm, bán kính]: chỗ không rải cây (công trình cổ, scripts/ruins.gd)
var proxy: Island                # "đảo" đại diện cho đất liền khi thả neo ở bãi biển ngoài các điểm  # no-tr
var _bay_v := PackedFloat32Array()
var _bay_d := PackedFloat32Array()
var _bay_w := PackedFloat32Array()
var _calm: Array = []            # [Vector2 tâm, r]: quanh các điểm trên bờ đất phẳng hơn, không vách đá
var _feat: Array = []            # đặc điểm các điểm trên bờ (san nền, đường, sân đất), toạ độ toàn cục

var _coast := FastNoiseLite.new()
var _coast2 := FastNoiseLite.new()
var _cliff := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _forest := FastNoiseLite.new()
var _detail := FastNoiseLite.new()

var _supers := {}                # Vector2i -> {node, far_veg, built, split, ready_tiles}
var _tiles := {}                 # Vector2i -> {lvl, node, body, veg, det, tree_body, heights, n, step, pending}
var _running := {}               # task id -> job
var _done: Array = []            # job đã xong, chờ đưa vào cảnh
var _focus := Vector2(INF, INF)
var _last_focus := Vector2(INF, INF)
var _tick := 0.0
var _meshes: Array = []          # mesh cho loại không phải cây (đá), theo VEG
var _shapes: Array = []          # shape va chạm cho từng loại (hoặc null)
var _mat: Material
var _outline := PackedVector2Array()
## O2: đường đất nối các thành phố / làng (dựng ở register_sites). Mỗi đoạn: a, b (XZ toàn cục), độ cao a, b.
var _sa := PackedVector2Array()
var _sb := PackedVector2Array()
var _sha := PackedFloat32Array()
var _shb := PackedFloat32Array()
var _sgrid := {}                 # Vector2i (ô ROAD_CELL) -> PackedInt32Array chỉ số đoạn
var roads: Array = []            # mỗi tuyến một PackedVector2Array (vẽ hải đồ, kịch bản thử)
var road_report := {}            # đào / đắp lớn nhất so với đất gốc (kịch bản thử)
var road_ends: Array = []        # [id đầu, id cuối] của từng tuyến trong roads
var _disc_t := 0.0
var stats := {"jobs": 0, "apply_ms_max": 0.0, "job_ms_max": 0.0}


func _init() -> void:
	_coast.seed = 9001
	_coast.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_coast.frequency = 1.0 / 1800.0
	_coast.fractal_octaves = 3
	_coast2.seed = 9002
	_coast2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_coast2.frequency = 1.0 / 260.0
	_coast2.fractal_octaves = 2
	_cliff.seed = 9003
	_cliff.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cliff.frequency = 1.0 / 900.0
	_cliff.fractal_type = FastNoiseLite.FRACTAL_NONE
	_hills.seed = 9004
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.frequency = 1.0 / 650.0
	_hills.fractal_octaves = 4
	_ridge.seed = 9005
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge.frequency = 1.0 / 1500.0
	_ridge.fractal_octaves = 4
	_forest.seed = 9006
	_forest.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_forest.frequency = 1.0 / 520.0
	_forest.fractal_octaves = 2
	_detail.seed = 9007
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail.frequency = 1.0 / 30.0
	_detail.fractal_octaves = 2
	for b: Array in BAYS:
		_bay_v.append(float(b[0]))
		_bay_d.append(float(b[1]))
		_bay_w.append(float(b[2]))
	for sd: Dictionary in SITES:
		var d := sd.duplicate(true)
		var v := float(sd["v"])
		var inland := _inland_dir(v)
		var u := coast_u(v)
		var coast := SW * u + ALONG * v
		var c := coast + inland * float(sd["inland"])
		d["x"] = snappedf(c.x, 0.1)
		d["z"] = snappedf(c.y, 0.1)
		d["main"] = true
		var out_deg := rad_to_deg(atan2(-inland.y, -inland.x))
		if d.has("port"):
			d["port_angle"] = out_deg
		elif str(d.get("kind", "")) == "fort":
			d["fort_angle"] = out_deg
		else:
			d["shore_angle"] = out_deg
		d.erase("v")
		d.erase("inland")
		site_defs.append(d)
		_calm.append([c, float(sd["r"])])


func setup(w: Node) -> void:
	world = w
	name = "Mainland"
	proxy = Island.new()
	proxy.name = "dat_lien"
	proxy.def = {"id": "dat_lien", "name": "Đất liền Đông Lam", "r": 400.0}
	proxy.collision_layer = 0
	add_child(proxy)
	proxy.position = Vector3(SW.x * COAST_U, 0.0, SW.y * COAST_U)
	_mat = Island._terrain_mat()
	VegLod.warm()
	RockKit.warm()
	for vg: Array in VEG:
		var path := NATURE + str(vg[0]) + ".glb"
		_meshes.append(null if bool(vg[1]) else Island._merged(path))
		var cr := float(vg[4])
		if cr > 0.0:
			var cyl := CylinderShape3D.new()
			cyl.radius = cr
			cyl.height = 3.0 if cr < 1.0 else 2.4
			_shapes.append(cyl)
		else:
			_shapes.append(null)
	# Khối thô: mọi khối có đất hoặc bãi cạn, trong vòng thế giới + một dải chân trời.
	var c := Vector2(Game.WORLD_CENTER.x, Game.WORLD_CENTER.z)
	var reach := 2200.0
	var world_rect := Rect2(c - Game.WORLD_HALF, Game.WORLD_HALF * 2.0).grow(reach)
	var lo := Vector2i(int(floor(world_rect.position.x / SUPER)), int(floor(world_rect.position.y / SUPER)))
	var hi := Vector2i(int(floor(world_rect.end.x / SUPER)), int(floor(world_rect.end.y / SUPER)))
	for sy in range(lo.y, hi.y + 1):
		for sx in range(lo.x, hi.x + 1):
			var r := Rect2(sx * SUPER, sy * SUPER, SUPER, SUPER)
			if not world_rect.intersects(r):
				continue
			var any := false
			for j in 9:
				for i in 9:
					if base_height(r.position.x + i * SUPER / 8.0, r.position.y + j * SUPER / 8.0) > -16.0:
						any = true
						break
				if any:
					break
			if any:
				_supers[Vector2i(sx, sy)] = {"node": null, "far": [], "built": false, "pending": false, "split": false, "shown": false}
	_build_roads()
	print("Lục địa: ", _supers.size(), " khối, đường ", road_report)  # no-tr


## Chép đặc điểm san nền của các điểm trên bờ (gọi sau khi các Island đó đã dựng xong).
func register_sites(list: Array) -> void:
	for isl: Island in list:
		var o := Vector2(isl.position.x, isl.position.z)
		var f := {"o": o, "r": isl.radius, "port": isl.has_port, "tc": o + isl.town_center, "flats": [], "roads": [], "earth": [], "isl": isl, "dock": Vector2(isl.mooring.origin.x, isl.mooring.origin.z)}
		for fl: Array in isl.get("_flats"):
			(f["flats"] as Array).append([o + (fl[0] as Vector2), float(fl[1]), float(fl[2])])
		for rd: Array in isl.get("_roads"):
			(f["roads"] as Array).append([o + (rd[0] as Vector2), o + (rd[1] as Vector2), float(rd[2]) if rd.size() > 2 else 7.0])
		for ez: Array in isl.earth_zones:
			(f["earth"] as Array).append([o + (ez[0] as Vector2), float(ez[1]), float(ez[2]), ez[3], float(ez[4])])
		if isl.biome == "fort" and not isl.fort_site.is_empty():
			var fp: Vector3 = isl.fort_site["pos"]
			(f["earth"] as Array).append([Vector2(fp.x, fp.z), Island.FORT_R + 4.0, Island.FORT_R * 0.7, Color(0.55, 0.50, 0.42), 0.85])
		_feat.append(f)
	_place_signposts(list)


# ---------- Đường bộ (O2) ----------

## Cổng ra đường của một điểm trên bờ (toàn cục XZ), tính từ def trước khi dựng nhà (scripts/towns.gd).
func _gates(d: Dictionary) -> Array:
	var o := Vector2(float(d["x"]), float(d["z"]))
	var out: Array = []
	for g: Vector2 in Towns.gates(self, d):
		out.append(o + g)
	return out


static func _nearest(pts: Array, to: Vector2) -> Vector2:
	var best: Vector2 = pts[0]
	for p: Vector2 in pts:
		if p.distance_to(to) < best.distance_to(to):
			best = p
	return best


## Dựng đường từ def các điểm (gọi cuối setup, TRƯỚC khi world dựng các điểm: đảo con khỏi rải cây lên đường).
func _build_roads() -> void:
	var by_id := {}
	for sd: Dictionary in site_defs:
		by_id[str(sd["id"])] = sd
	var max_cut := 0.0
	var max_fill := 0.0
	var max_grade := 0.0
	for i in ROUTE.size() - 1:
		if not by_id.has(ROUTE[i]) or not by_id.has(ROUTE[i + 1]):
			continue
		var A: Dictionary = by_id[ROUTE[i]]
		var B: Dictionary = by_id[ROUTE[i + 1]]
		var ga := _nearest(_gates(A), Vector2(float(B["x"]), float(B["z"])))
		var gb := _nearest(_gates(B), Vector2(float(A["x"]), float(A["z"])))
		var va := along(ga.x, ga.y)
		var vb := along(gb.x, gb.y)
		var sa := inward(ga.x, ga.y) - coast_u(va)
		var sb := inward(gb.x, gb.y) - coast_u(vb)
		var n := maxi(8, int(ceil(absf(vb - va) / 16.0)))
		var pts := PackedVector2Array()
		for k in n + 1:
			var t := k / float(n)
			var v := lerpf(va, vb, t)
			var sl := lerpf(sa, sb, t)
			var w := smoothstep(0.0, 0.2, t) * smoothstep(1.0, 0.8, t)
			var sd := lerpf(sl, maxf(sl, ROAD_S), w)
			pts.append(SW * (coast_u(v) + sd) + ALONG * v)
		pts[0] = ga
		pts[n] = gb
		# Độ cao mặt đường: đất gốc làm mượt rồi giới hạn dốc; hai đầu ghim vào cổng.
		var hs := PackedFloat32Array()
		var h0 := PackedFloat32Array()
		for p: Vector2 in pts:
			var hh := maxf(height(p.x, p.y), 1.6)
			hs.append(hh)
			h0.append(hh)
		for pass_i in 3:
			var sm := hs.duplicate()
			for k2 in range(1, n):
				var acc := 0.0
				var cnt := 0
				for j in range(maxi(0, k2 - 4), mini(n, k2 + 4) + 1):
					acc += hs[j]
					cnt += 1
				sm[k2] = acc / cnt
			hs = sm
		for it in 30:
			for k3 in range(1, n + 1):
				var d := pts[k3].distance_to(pts[k3 - 1])
				hs[k3] = clampf(hs[k3], hs[k3 - 1] - ROAD_GRADE * d, hs[k3 - 1] + ROAD_GRADE * d)
			hs[n] = h0[n]
			for k4 in range(n - 1, -1, -1):
				var d2 := pts[k4].distance_to(pts[k4 + 1])
				hs[k4] = clampf(hs[k4], hs[k4 + 1] - ROAD_GRADE * d2, hs[k4 + 1] + ROAD_GRADE * d2)
			hs[0] = h0[0]
		for k5 in n:
			var seg := _sa.size()
			_sa.append(pts[k5])
			_sb.append(pts[k5 + 1])
			_sha.append(hs[k5])
			_shb.append(hs[k5 + 1])
			max_cut = maxf(max_cut, h0[k5] - hs[k5])
			max_fill = maxf(max_fill, hs[k5] - h0[k5])
			max_grade = maxf(max_grade, absf(hs[k5 + 1] - hs[k5]) / maxf(pts[k5].distance_to(pts[k5 + 1]), 0.1))
			var lo := Vector2i(int(floor((minf(pts[k5].x, pts[k5 + 1].x) - 16.0) / ROAD_CELL)), int(floor((minf(pts[k5].y, pts[k5 + 1].y) - 16.0) / ROAD_CELL)))
			var hi := Vector2i(int(floor((maxf(pts[k5].x, pts[k5 + 1].x) + 16.0) / ROAD_CELL)), int(floor((maxf(pts[k5].y, pts[k5 + 1].y) + 16.0) / ROAD_CELL)))
			for gy in range(lo.y, hi.y + 1):
				for gx in range(lo.x, hi.x + 1):
					var key := Vector2i(gx, gy)
					var arr: PackedInt32Array = _sgrid.get(key, PackedInt32Array())
					arr.append(seg)
					_sgrid[key] = arr
		roads.append(pts)
		road_ends.append([str(A["id"]), str(B["id"])])
	road_report = {"legs": roads.size(), "segs": _sa.size(), "max_cut": snappedf(max_cut, 0.1), "max_fill": snappedf(max_fill, 0.1), "max_grade": snappedf(max_grade, 0.001)}


## Biển chỉ đường ở hai đầu mỗi tuyến (có va chạm), gắn vào điểm trên bờ tương ứng.
func _place_signposts(list: Array) -> void:
	var by_id := {}
	for isl: Island in list:
		by_id[str(isl.def["id"])] = isl
	for li in roads.size():
		var pts: PackedVector2Array = roads[li]
		var n := pts.size() - 1
		for e in 2:
			var isl_e: Island = by_id.get(str(road_ends[li][e]))
			if isl_e == null:
				continue
			var g: Vector2 = pts[0] if e == 0 else pts[n]
			var nx: Vector2 = pts[1] if e == 0 else pts[n - 1]
			var dir := (nx - g).normalized()
			var spot := g + Vector2(-dir.y, dir.x) * (ROAD_W + 2.2)
			var l2 := spot - Vector2(isl_e.position.x, isl_e.position.z)
			isl_e._place(Island.SURVIVAL + "signpost.glb", Vector3(l2.x, isl_e.height_local(l2.x, l2.y) - 0.05, l2.y), atan2(dir.x, dir.y), 2.4, 0.18, 2.2)


## Đoạn đường gần nhất quanh (x, z): Vector2(khoảng cách, độ cao mặt đường); x = INF nếu không có.
## An toàn khi gọi từ luồng phụ (chỉ đọc).
func road_at(x: float, z: float) -> Vector2:
	var best := Vector2(INF, 0.0)
	if _sa.is_empty():
		return best
	var arr: Variant = _sgrid.get(Vector2i(int(floor(x / ROAD_CELL)), int(floor(z / ROAD_CELL))))
	if arr == null:
		return best
	var p := Vector2(x, z)
	for i: int in arr:
		var a := _sa[i]
		var ab := _sb[i] - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best.x:
			best = Vector2(d, lerpf(_sha[i], _shb[i], t))
	return best


# ---------- Hình dáng ----------

static func along(x: float, z: float) -> float:
	return (x + z) * 0.70710678


static func inward(x: float, z: float) -> float:
	return (z - x) * 0.70710678


## Bờ biển: khoảng cách (theo hướng SW) từ gốc tới bờ tại vị trí dọc bờ v.
func coast_u(v: float) -> float:
	var c := COAST_U + _coast.get_noise_1d(v) * 240.0 + _coast2.get_noise_1d(v) * 55.0 + v * v * 0.00001
	for i in _bay_v.size():
		var t := (v - _bay_v[i]) / _bay_w[i]
		if t > -3.0 and t < 3.0:
			c += _bay_d[i] * exp(-t * t)
	return c


## Hướng vào đất liền (pháp tuyến bờ) tại vị trí dọc bờ v.
func _inland_dir(v: float) -> Vector2:
	var k := (coast_u(v + 20.0) - coast_u(v - 20.0)) / 40.0
	return (SW - ALONG * k).normalized()


## Khoảng cách gần đúng tới bờ: dương = trong đất liền, âm = ngoài biển.
func sdist(x: float, z: float) -> float:
	var u := inward(x, z)
	if u < COAST_MIN - 1200.0:
		return u - COAST_U
	return u - coast_u(along(x, z))


## Hướng vào đất liền tại một điểm (toàn cục XZ).
func inland_at(x: float, z: float) -> Vector2:
	return _inland_dir(along(x, z))


func _calm_at(x: float, z: float) -> float:
	var k := 1.0
	for c: Array in _calm:
		var p: Vector2 = c[0]
		var r: float = c[1]
		var dx := x - p.x
		var dz := z - p.y
		var d2 := dx * dx + dz * dz
		if d2 < r * r * 1.6:
			k = minf(k, smoothstep(r * 0.55, r * 1.25, sqrt(d2)))
	return k


## Đỉnh thứ i của lưới (n + 1) × (n + 1) có chạm ô nào được vẽ không (ô vẽ khi có một góc từ DEEP_CUT trở lên).
static func _shown(hs: PackedFloat32Array, n: int, i: int) -> bool:
	if hs[i] >= DEEP_CUT:
		return true
	var x := i % (n + 1)
	@warning_ignore("integer_division")
	var z := i / (n + 1)
	for dz in range(maxi(z - 1, 0), mini(z + 1, n) + 1):
		for dx in range(maxi(x - 1, 0), mini(x + 1, n) + 1):
			if hs[dz * (n + 1) + dx] >= DEEP_CUT:
				return true
	return false


## Độ cao lục địa gốc (chưa san nền chỗ thị trấn). An toàn khi gọi từ luồng phụ.
func base_height(x: float, z: float) -> float:
	var u := inward(x, z)
	if u < COAST_MIN - 800.0:
		return DEEP
	var v := along(x, z)
	var s := u - coast_u(v)
	if s < -720.0:
		return DEEP
	var calm := _calm_at(x, z)
	var cl := smoothstep(0.22, 0.55, _cliff.get_noise_1d(v)) * calm
	if s < 0.0:
		var gentle := 0.5 - 30.0 * (1.0 - exp(s / 170.0))
		var steep := 0.5 - 30.0 * (1.0 - exp(s / 50.0))
		return maxf(DEEP, lerpf(gentle, steep, cl * 0.7))
	var h := 0.5 + lerpf(2.6 * smoothstep(0.0, 45.0, s), 13.0 * smoothstep(0.0, 18.0, s), cl)
	h += minf(s, 700.0) * 0.008 * calm      # đồng bằng ven biển cao dần vào trong
	var hn := _hills.get_noise_2d(x, z) * 0.5 + 0.5
	h += pow(hn, 1.6) * 80.0 * smoothstep(25.0, 520.0, s) * calm
	var mk := smoothstep(650.0, 1800.0, s)
	if mk > 0.0:
		var r := 1.0 - absf(_ridge.get_noise_2d(x, z))
		h += (r * r * 300.0 + 30.0) * mk * lerpf(0.4, 1.0, calm)
	return h


## Độ cao mặt đất (kể cả san nền thị trấn, đồn, làng). An toàn khi gọi từ luồng phụ.
func height(x: float, z: float) -> float:
	var h := base_height(x, z)
	if h <= DEEP:
		return h
	if not _sa.is_empty():
		var rd := road_at(x, z)
		if rd.x < ROAD_W + 8.0:
			h = lerpf(h, rd.y, 1.0 - smoothstep(ROAD_W, ROAD_W + 8.0, rd.x))
	for f: Dictionary in _feat:
		var o: Vector2 = f["o"]
		var r: float = f["r"]
		var dx := x - o.x
		var dz := z - o.y
		if dx * dx + dz * dz > r * r * 1.3:
			continue
		var p := Vector2(x, z)
		if f["port"]:
			var d := p.distance_to(f["tc"])
			if d < Island.TOWN_R:
				h = lerpf(h, Island.TOWN_H, smoothstep(Island.TOWN_R, Island.TOWN_R * 0.55, d))
		for fl: Array in f["flats"]:
			var d2 := p.distance_to(fl[0])
			var R: float = fl[1]
			if d2 < R:
				h = lerpf(h, float(fl[2]), smoothstep(R, R * 0.62, d2))
		if f["port"] and h < -2.5:
			# Nạo vét trước cầu tàu: tàu lớn nhất (mớn 7,6 m) vẫn đậu được.
			h = dredge(h, p.distance_to(f["dock"]))
		break
	return h


## Đáy biển chỗ cách cầu tàu d mét sau khi nạo vét (island.gd cũng dùng cho thị trấn trên bờ lục địa).
static func dredge(h: float, d: float) -> float:
	return minf(h, lerpf(h, DOCK_DEPTH, smoothstep(100.0, 62.0, d) * smoothstep(-2.5, -5.5, h)))


## Độ cao đúng trên lưới đã dựng (nếu ô đó đang có), không thì theo công thức.
func surface_height(x: float, z: float) -> float:
	var k := Vector2i(int(floor(x / TILE)), int(floor(z / TILE)))
	var t: Variant = _tiles.get(k)
	if t != null and not (t["heights"] as PackedFloat32Array).is_empty():
		return _grid_h(t, x - k.x * TILE, z - k.y * TILE)
	return height(x, z)


func _grid_h(t: Dictionary, lx: float, lz: float) -> float:
	var n: int = t["n"]
	var step: float = t["step"]
	var hs: PackedFloat32Array = t["heights"]
	var fx := clampf(lx / step, 0.0, n - 0.001)
	var fz := clampf(lz / step, 0.0, n - 0.001)
	var i := int(fx)
	var j := int(fz)
	var a := fx - i
	var b := fz - j
	var h00 := hs[j * (n + 1) + i]
	var h11 := hs[(j + 1) * (n + 1) + i + 1]
	if a >= b:
		var h10 := hs[j * (n + 1) + i + 1]
		return h00 + (h10 - h00) * a + (h11 - h10) * b
	var h01 := hs[(j + 1) * (n + 1) + i]
	return h00 + (h11 - h01) * a + (h01 - h00) * b


func _forest_k(x: float, z: float) -> float:
	return smoothstep(0.02, 0.32, _forest.get_noise_2d(x, z))


## Có thuộc khu một điểm trên bờ (thị trấn / làng / đồn tự rải cây riêng) không.
func _in_site(x: float, z: float, margin: float) -> bool:
	for c: Array in _calm:
		var p: Vector2 = c[0]
		var r: float = c[1] * 0.95 + margin
		if (x - p.x) * (x - p.x) + (z - p.y) * (z - p.y) < r * r:
			return true
	for cz: Array in clear_zones:
		if Vector2(x, z).distance_to(cz[0]) < float(cz[1]) + margin:
			return true
	return false


## Màu mặt đất (sRGB), cùng bảng màu với đảo (island.gd _ground_color). An toàn khi gọi từ luồng phụ.
func ground_color(x: float, z: float, h: float, slope: float) -> Color:
	var sand := Color(0.87, 0.80, 0.63)
	var wet := Color(0.64, 0.58, 0.45)
	var grass := Color(0.32, 0.44, 0.21)
	var grass2 := Color(0.22, 0.33, 0.15)
	var woods := Color(0.17, 0.27, 0.11)
	var dry := Color(0.47, 0.45, 0.31)
	var rock := Color(0.46, 0.44, 0.41)
	var dirt := Color(0.52, 0.42, 0.30)
	var earth := Color(0.55, 0.47, 0.35)
	var c := wet.lerp(sand, smoothstep(-0.5, 0.8, h))
	var dn := _detail.get_noise_2d(x, z)
	var s := inward(x, z) - coast_u(along(x, z))
	# Cát chỉ ở dải sát biển (hoặc chỗ thấp), vào trong là cỏ.
	var gmix := maxf(smoothstep(2.9, 4.6, h + dn * 1.2), smoothstep(28.0, 60.0, s + dn * 12.0) * smoothstep(1.2, 2.4, h))
	var g := grass.lerp(grass2, smoothstep(8.0, 30.0, h))
	g = g.lerp(woods, _forest_k(x, z) * smoothstep(4.0, 9.0, h) * 0.75)
	g = g.lerp(dry, smoothstep(110.0, 230.0, h) * 0.7)
	c = c.lerp(g, gmix)
	c = c.lerp(rock, smoothstep(0.16, 0.34, slope))
	c = c.lerp(rock.lerp(Color(0.52, 0.50, 0.47), 0.5), smoothstep(230.0, 330.0, h) * 0.8)
	# dw: trọng số lớp đất (đường, sân làng) -> alpha màu đỉnh, shader địa hình phủ ảnh đất Poly Haven.
	var dw := 0.0
	if not _sa.is_empty():
		var rd := road_at(x, z)
		if rd.x < ROAD_W + 2.0:
			var wr := (1.0 - smoothstep(ROAD_W - 0.8, ROAD_W + 1.6, rd.x)) * 0.9
			c = c.lerp(dirt.lerp(Color(0.60, 0.50, 0.36), smoothstep(-0.4, 0.6, dn) * 0.5), wr)
			dw = maxf(dw, wr)
	for f: Dictionary in _feat:
		var o: Vector2 = f["o"]
		var r: float = f["r"]
		if (x - o.x) * (x - o.x) + (z - o.y) * (z - o.y) > r * r * 1.3:
			continue
		var p := Vector2(x, z)
		if f["port"]:
			var dt := p.distance_to(f["tc"])
			var wt := smoothstep(Island.TOWN_R * 0.72, Island.TOWN_R * 0.45, dt) * 0.92
			c = c.lerp(earth, wt)
			dw = maxf(dw, wt)
		for ez: Array in f["earth"]:
			var de := p.distance_to(ez[0])
			var we := smoothstep(float(ez[1]), float(ez[2]), de) * float(ez[4])
			c = c.lerp(ez[3], we)
			dw = maxf(dw, we)
		for rd: Array in f["roads"]:
			var wd := smoothstep(float(rd[2]), 2.0, Island._seg_dist(p, rd[0], rd[1])) * 0.85
			c = c.lerp(dirt, wd)
			dw = maxf(dw, wd)
		break
	c.a = 1.0 - dw
	return c


## Chỗ này mọc gì (scripts/grass_field.gd), như Island.cover_prep / cover_at nhưng đọc lưới lục địa.
var _cov_feat: Array = []


func cover_prep(gx: float, gz: float) -> void:
	_cov_feat = []
	var p := Vector2(gx, gz)
	for f: Dictionary in _feat:
		if p.distance_to(f["o"]) < float(f["r"]) + 13.0:
			if f["isl"] != null:
				(f["isl"] as Island).cover_prep(gx, gz)
			_cov_feat.append(f)


func cover_at(x: float, z: float) -> Color:
	Island.cov_stone = 0.0
	var k := Vector2i(int(floor(x / TILE)), int(floor(z / TILE)))
	var t: Variant = _tiles.get(k)
	if t == null or int(t["lvl"]) != 0 or (t["heights"] as PackedFloat32Array).is_empty():
		return Color(-999.0, 0, 0, 0)
	var lx := x - k.x * TILE
	var lz := z - k.y * TILE
	var h := _grid_h(t, lx, lz)
	if h < 0.35:
		return Color(h, 0, 0, 0)
	for f: Dictionary in _cov_feat:
		var o: Vector2 = f["o"]
		var d2 := (x - o.x) * (x - o.x) + (z - o.y) * (z - o.y)
		if d2 < float(f["r"]) * float(f["r"]):
			var isl: Island = f["isl"]
			if isl == null:        # sân các nơi bên đường (waysides.gd): đất nện, không mọc cỏ
				if d2 < Waysides.YARD * Waysides.YARD:
					Island.cov_c = Color(0.5, 0.45, 0.35)
					return Color(h, 0, 0, 0)
				continue
			for b: Array in isl._cov_near:
				if Vector2(x - o.x, z - o.y).distance_to(b[0]) < float(b[1]) - 0.3:
					Island.cov_c = Color(0.5, 0.45, 0.35)
					return Color(h, 0, 0, 0)
	var n: int = t["n"]
	var step: float = t["step"]
	return Island.cover_mix(h, t["cols"], t["shade"], n + 1, clampf(lx / step, 0.0, n - 0.001), clampf(lz / step, 0.0, n - 0.001), t["heights"], step)


## Đường bờ cho hải đồ (toàn cục XZ): dải bờ rồi vòng ra xa khép lại.
func map_outline() -> PackedVector2Array:
	if not _outline.is_empty():
		return _outline
	var v := -19000.0
	while v <= 19000.0:
		var u := coast_u(v)
		_outline.append(SW * u + ALONG * v)
		v += 60.0
	_outline.append(SW * 30000.0 + ALONG * 19000.0)
	_outline.append(SW * 30000.0 + ALONG * -19000.0)
	return _outline


## Vẽ đường bộ và dấu các thành phố / làng lên bản đồ tròn (minimap.gd gọi).
func draw_map(cv: CanvasItem, c: Vector2, origin: Vector2, scale_m: float, rad: float) -> void:
	if not Game.discovered.has("dat_lien"):
		return
	var road_col := Color(0.50, 0.36, 0.22, 0.9)
	for pts: PackedVector2Array in roads:
		var line := PackedVector2Array()
		for pt: Vector2 in pts:
			line.append(c + (pt - origin) / scale_m)
		var any := false
		for q: Vector2 in line:
			if absf(q.x - c.x) < rad and absf(q.y - c.y) < rad:
				any = true
				break
		if any:
			cv.draw_polyline(line, road_col, 3.0)
	for fd: Dictionary in _feat:
		var isl: Island = fd["isl"]
		if isl == null or not isl.fort_site.is_empty():
			continue
		var pv: Vector2 = (fd["tc"] if isl.has_port else (fd["o"] as Vector2)) - origin
		pv /= scale_m
		if absf(pv.x) > rad - 6.0 or absf(pv.y) > rad - 6.0:
			continue
		var at := c + pv + (Vector2(0, -12) if isl.has_port else Vector2.ZERO)
		var city: bool = isl.has_port
		var wall := Color(0.30, 0.22, 0.16)
		if city:
			cv.draw_rect(Rect2(at - Vector2(7, 4), Vector2(14, 9)), Color(0.86, 0.80, 0.70))
			cv.draw_rect(Rect2(at - Vector2(7, 4), Vector2(14, 9)), wall, false, 1.4)
			cv.draw_rect(Rect2(at + Vector2(-2, -10), Vector2(4, 6)), Color(0.86, 0.80, 0.70))
			cv.draw_rect(Rect2(at + Vector2(-2, -10), Vector2(4, 6)), wall, false, 1.2)
		else:
			cv.draw_colored_polygon(PackedVector2Array([at + Vector2(-6, 0), at + Vector2(0, -6), at + Vector2(6, 0)]), Color(0.70, 0.28, 0.18))
			cv.draw_rect(Rect2(at + Vector2(-4.5, 0), Vector2(9, 5)), Color(0.90, 0.84, 0.70))


static func _rect_dist(p: Vector2, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dz := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return sqrt(dx * dx + dz * dz)


# ---------- Nạp theo vùng ----------

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var f := Vector2(cam.global_position.x, cam.global_position.z)
	# Nhảy xa (đi nhanh, hồi sinh, kịch bản thử): dựng ngay vùng quanh chỗ mới, chờ xong mới chạy tiếp.
	if _last_focus.x != INF and f.distance_to(_last_focus) > 500.0:
		prepare(Vector3(f.x, 0.0, f.y))
	_last_focus = f
	_focus = f
	# Đi bộ / chạy tàu tới gần một thành phố, làng trên bờ thì hải đồ ghi nhận (làng trong đất liền chỉ tới bằng đường bộ).
	_disc_t -= delta
	if _disc_t <= 0.0 and world != null:
		_disc_t = 0.5
		for fd: Dictionary in _feat:
			var isl_d: Island = fd["isl"]
			if isl_d == null:
				continue
			if f.distance_to(fd["o"]) < isl_d.radius + 60.0 and not Game.discovered.has(str(isl_d.def["id"])):
				world.call("_discover", isl_d)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.15
		_update(false)
	_collect()
	var t0 := Time.get_ticks_usec()
	while not _done.is_empty():
		_apply(_done.pop_front())
		if Time.get_ticks_usec() - t0 > 3000:
			break


## Dựng ngay (chặn luồng chính) mọi thứ cần quanh pos. Gọi lúc vào game / sau khi dịch chuyển xa.
func prepare(pos: Vector3) -> void:
	_focus = Vector2(pos.x, pos.z)
	_last_focus = _focus
	var t0 := Time.get_ticks_msec()
	for round_i in 4:
		_update(true)
		if _running.is_empty() and _done.is_empty():
			break
		for tid: int in _running.keys():
			WorkerThreadPool.wait_for_task_completion(tid)
			_done.append(_running[tid])
		_running.clear()
		while not _done.is_empty():
			_apply(_done.pop_front())
	if Time.get_ticks_msec() - t0 > 50:
		print("Lục địa: dựng sẵn quanh ", Vector2i(_focus), " mất ", Time.get_ticks_msec() - t0, " ms")  # no-tr


func _collect() -> void:
	for tid: int in _running.keys():
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
			_done.append(_running[tid])
			_running.erase(tid)


func _busy(kind: String, key: Vector2i) -> bool:
	for job: Dictionary in _running.values():
		if job["kind"] == kind and job["key"] == key:
			return true
	for job2: Dictionary in _done:
		if job2["kind"] == kind and job2["key"] == key:
			return true
	return false


## Tính lại cần gì; giao việc cho luồng phụ (gần trước). all = không giới hạn số việc chạy cùng lúc.
func _update(all: bool) -> void:
	var want: Array = []     # [ưu tiên, kind, key, lvl]
	for sk: Vector2i in _supers:
		var s: Dictionary = _supers[sk]
		var r := Rect2(sk.x * SUPER, sk.y * SUPER, SUPER, SUPER)
		var d := _rect_dist(_focus, r)
		# Lúc dựng sẵn (all) chỉ chờ khối gần; khối xa (chân trời, bản đồ to O1) dựng dần ở luồng phụ.
		if not s["built"] and not s["pending"] and (not all or d < 2600.0):
			want.append([d * 0.5 + 400.0, "super", sk, 2])
		var split: bool = d < (SPLIT_R + HYST if s["split"] else SPLIT_R)
		if split and not s["split"]:
			s["split"] = true
			s["shown"] = false
			for ty in PER_SUPER:
				for tx in PER_SUPER:
					var tk := Vector2i(sk.x * PER_SUPER + tx, sk.y * PER_SUPER + ty)
					_tiles[tk] = {"lvl": -1, "node": null, "veg": null, "det": null, "tree_body": RID(), "holds": [], "cliff_sh": [], "shade": PackedByteArray(), "heights": PackedFloat32Array(), "n": 0, "step": 0.0, "super": sk}
		elif not split and s["split"]:
			s["split"] = false
			for ty in PER_SUPER:
				for tx in PER_SUPER:
					_free_tile(Vector2i(sk.x * PER_SUPER + tx, sk.y * PER_SUPER + ty))
			_show_super(sk, true)
		if s["split"]:
			for ty in PER_SUPER:
				for tx in PER_SUPER:
					var tk2 := Vector2i(sk.x * PER_SUPER + tx, sk.y * PER_SUPER + ty)
					var t: Dictionary = _tiles[tk2]
					var dt := _rect_dist(_focus, Rect2(tk2.x * TILE, tk2.y * TILE, TILE, TILE))
					var lvl := 0 if dt < (FINE_R + HYST * 0.5 if int(t["lvl"]) == 0 else FINE_R) else 1
					if int(t["lvl"]) != lvl and not _busy("tile", tk2):
						want.append([dt, "tile", tk2, lvl])
	want.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for w: Array in want:
		if not all and _running.size() >= MAX_RUNNING:
			break
		var job := {"kind": w[1], "key": w[2], "lvl": w[3], "out": {}}
		if w[1] == "super":
			(_supers[w[2]] as Dictionary)["pending"] = true
		var tid := WorkerThreadPool.add_task(_run_job.bind(job), false, "mainland")
		_running[tid] = job
	# Khối đã tách: khi mọi ô đã có lưới thì ẩn khối thô, hiện các ô.
	for sk2: Vector2i in _supers:
		var s2: Dictionary = _supers[sk2]
		if not s2["split"] or s2["shown"]:
			continue
		var ok := true
		for ty in PER_SUPER:
			for tx in PER_SUPER:
				if int((_tiles[Vector2i(sk2.x * PER_SUPER + tx, sk2.y * PER_SUPER + ty)] as Dictionary)["lvl"]) < 0:
					ok = false
		if ok:
			s2["shown"] = true
			_show_super(sk2, false)


func _show_super(sk: Vector2i, coarse: bool) -> void:
	var s: Dictionary = _supers[sk]
	if s["node"] != null:
		(s["node"] as Node3D).visible = coarse
	if not coarse:
		for ty in PER_SUPER:
			for tx in PER_SUPER:
				var t: Dictionary = _tiles[Vector2i(sk.x * PER_SUPER + tx, sk.y * PER_SUPER + ty)]
				if t["node"] != null:
					(t["node"] as Node3D).visible = true
				if t["veg"] != null:
					(t["veg"] as Node3D).visible = true
				if t["det"] != null:
					(t["det"] as Node3D).visible = true


func _free_tile(tk: Vector2i) -> void:
	var t: Variant = _tiles.get(tk)
	if t == null:
		return
	for k: String in ["node", "veg", "det"]:
		if t[k] != null:
			(t[k] as Node).queue_free()
	if (t["tree_body"] as RID).is_valid():
		PhysicsServer3D.free_rid(t["tree_body"])
	_tiles.erase(tk)


# ---------- Việc ở luồng phụ ----------

func _run_job(job: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	var key: Vector2i = job["key"]
	if job["kind"] == "super":
		_build_grid(job["out"], Vector2(key.x * SUPER, key.y * SUPER), SUPER, FAR_N, 28.0)
		_far_trees(job["out"], Vector2(key.x * SUPER, key.y * SUPER))
	else:
		var lvl: int = job["lvl"]
		var o := Vector2(key.x * TILE, key.y * TILE)
		_build_grid(job["out"], o, TILE, FINE_N if lvl == 0 else MID_N, 6.0 if lvl == 0 else 12.0)
		_tile_veg(job["out"], key, o, lvl == 0)
	job["ms"] = (Time.get_ticks_usec() - t0) / 1000.0


## Lưới độ cao + mesh arrays cho một ô vuông góc o, cạnh size, n ô. Đỉnh tính theo tâm ô.
func _build_grid(out: Dictionary, o: Vector2, size: float, n: int, skirt: float) -> void:
	var step := size / n
	var W := n + 3
	var hb := PackedFloat32Array()
	hb.resize(W * W)
	var maxh := -999.0
	for j in W:
		for i in W:
			var h := height(o.x + (i - 1) * step, o.y + (j - 1) * step)
			hb[j * W + i] = h
			maxh = maxf(maxh, h)
	out["maxh"] = maxh
	if maxh < DEEP_CUT:
		return
	var half := size * 0.5
	var V := n + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var heights := PackedFloat32Array()
	verts.resize(V * V)
	norms.resize(V * V)
	cols.resize(V * V)
	heights.resize(V * V)
	for j in V:
		for i in V:
			var k := j * V + i
			var b := (j + 1) * W + (i + 1)
			var h := hb[b]
			var x := i * step
			var z := j * step
			verts[k] = Vector3(x - half, h, z - half)
			heights[k] = h
			var nrm := Vector3(hb[b - 1] - hb[b + 1], 2.0 * step, hb[b - W] - hb[b + W]).normalized()
			norms[k] = nrm
			cols[k] = ground_color(o.x + x, o.y + z, h, 1.0 - nrm.y)
	var idx := PackedInt32Array()
	for j in n:
		for i in n:
			var a := j * V + i
			var b2 := a + 1
			var c2 := a + V
			var d2 := c2 + 1
			if heights[a] < DEEP_CUT and heights[b2] < DEEP_CUT and heights[c2] < DEEP_CUT and heights[d2] < DEEP_CUT:
				continue
			idx.append_array(PackedInt32Array([a, b2, d2, a, d2, c2]))
	# Váy mép: dải đứng thả xuống ở bốn cạnh, che khe với ô bên cạnh dựng thô hơn.
	var edges := [
		[range(0, V), Vector3(0, 0, -1)],                                   # z = 0
		[range(0, V).map(func(i: int) -> int: return n * V + i), Vector3(0, 0, 1)],
		[range(0, V).map(func(j: int) -> int: return j * V), Vector3(-1, 0, 0)],
		[range(0, V).map(func(j: int) -> int: return j * V + n), Vector3(1, 0, 0)],
	]
	var skirt_of := PackedInt32Array()       # đỉnh gốc của từng đỉnh váy
	for e: Array in edges:
		var ids: Array = e[0]
		var outn: Vector3 = e[1]
		var base := verts.size()
		for k2: int in ids:
			verts.append(verts[k2] - Vector3(0, skirt, 0))
			norms.append(norms[k2])
			cols.append(cols[k2])
			skirt_of.append(k2)
		# Chiều quấn: mặt trước theo chiều kim đồng hồ (như lưới địa hình), quay ra ngoài.
		var t0: Vector3 = verts[ids[0]]
		var t1: Vector3 = verts[ids[1]]
		var b0: Vector3 = verts[base]
		var flip := (t1 - t0).cross(b0 - t0).dot(outn) > 0.0
		for q in ids.size() - 1:
			var ta: int = ids[q]
			var tb: int = ids[q + 1]
			if heights[ta] < DEEP_CUT and heights[tb] < DEEP_CUT:
				continue
			var ba := base + q
			var bb := base + q + 1
			if flip:
				idx.append_array(PackedInt32Array([ta, ba, tb, tb, ba, bb]))
			else:
				idx.append_array(PackedInt32Array([ta, tb, ba, tb, bb, ba]))
	out["skirt"] = skirt_of
	out["verts"] = verts
	out["norms"] = norms
	out["cols"] = cols
	out["idx"] = idx
	out["heights"] = heights
	out["n"] = n
	out["step"] = step


## Vị trí cây / đá của một ô (cố định theo toạ độ ô). Mỗi loại một bộ buffer MultiMesh
## (12 số / cây, toạ độ tương đối tâm ô). detail = cũng xuất bản gần (chia 4 ô con 128 m).
func _tile_veg(out: Dictionary, key: Vector2i, o: Vector2, detail: bool) -> void:
	if not out.has("heights"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) ^ 0x5eed
	var tmp := {"heights": out["heights"], "n": out["n"], "step": out["step"]}
	var half := TILE * 0.5
	var plants := {}            # loài (VegLod.SP) -> mảng 16 số / cây
	var cliffs := RockKit.tile_cliffs(height, _cliff_ok, o, TILE, hash(key))
	out["cliffs"] = cliffs
	var rocks: Array = []       # 12 số / tảng
	var solids := PackedFloat32Array()    # x, y, z, kind (toạ độ toàn cục) cho va chạm
	for t in 1100:
		var lx := rng.randf() * TILE
		var lz := rng.randf() * TILE
		var roll := rng.randf()
		var yaw := rng.randf() * TAU
		var sk := rng.randf()
		var x := o.x + lx
		var z := o.y + lz
		var h := _grid_h(tmp, lx, lz)
		if h < 0.8 or h > 260.0:
			continue
		if _in_site(x, z, 0.0) or road_at(x, z).x < ROAD_W + 3.0:
			continue
		var step: float = tmp["step"]
		var slope := maxf(absf(_grid_h(tmp, lx + step, lz) - h), absf(_grid_h(tmp, lx, lz + step) - h)) / step
		var fk := _forest_k(x, z)
		var kind := -1
		var sd := inward(x, z) - coast_u(along(x, z))
		if h < 12.0 and h > 1.3 and slope < 0.45 and sd < 160.0:
			if roll < 0.12:
				kind = 2
		if kind < 0 and (h > 4.6 or (sd > 55.0 and h > 2.6)) and slope < 0.5:
			var p_tree := lerpf(0.06, 0.6, fk)
			if roll < p_tree:
				kind = 0 if _detail.get_noise_2d(x * 0.05, z * 0.05) > -0.1 + (fk - 0.5) * 0.6 else 1
			elif roll < p_tree + 0.05 + fk * 0.1:
				kind = 3
		if kind < 0 and roll > 0.965 and (slope > 0.2 or h > 60.0 or h < 2.4):
			kind = 4
		if kind < 0:
			continue
		var vg: Array = VEG[kind]
		var s := lerpf(float(vg[2]), float(vg[3]), sk) * (1.0 + (fk * 0.35 if kind < 2 else 0.0))
		var at := Vector3(lx - half, h - (0.12 if kind != 4 else 0.35), lz - half)
		if RockKit.in_cliff(cliffs, x, z, 1.0):
			continue
		if kind == 4:
			var cy := cos(yaw) * s
			var sy := sin(yaw) * s
			rocks.append_array([cy, 0.0, sy, at.x, 0.0, s, 0.0, at.y, -sy, 0.0, cy, at.z])
			if detail:
				solids.append_array(PackedFloat32Array([x, h, z, kind]))
			continue
		var sp := VegLod.pick(VEG_KIND[kind], x, z, h)
		if not plants.has(sp):
			plants[sp] = []
		VegLod.put(plants[sp], sp, at, yaw, s, 0.0, 0.35)
		if detail and kind != 3:
			solids.append_array(PackedFloat32Array([x, h, z, 100.0 + VegLod.trunk_r(sp, s)]))
	# Độ che tán: nền theo độ rậm của rừng, đậm thêm dưới từng cây.
	var n: int = out["n"]
	var st: float = out["step"]
	var base := PackedFloat32Array()
	base.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			base[j * (n + 1) + i] = _wood_shade(o.x + i * st, o.y + j * st, (out["heights"] as PackedFloat32Array)[j * (n + 1) + i])
	out["shade"] = VegLod.canopy(plants, base, n + 1, st, st, half, half, 7.0)
	var packed := {}
	for sp2: int in plants:
		packed[sp2] = PackedFloat32Array(plants[sp2])
	out["plants"] = packed
	out["veg"] = PackedFloat32Array(rocks)
	out["solids"] = solids


func _cliff_ok(x: float, z: float, r: float) -> bool:
	return not _in_site(x, z, r) and road_at(x, z).x > ROAD_W + r + 6.0


## Chỗ bám leo vách đá lục địa (world.hold_at).
func hold_at(at: Vector3) -> bool:
	var t: Variant = _tiles.get(Vector2i(int(floor(at.x / TILE)), int(floor(at.z / TILE))))
	if t == null:
		return false
	for h: Array in t["holds"]:
		var c: Vector3 = h[0]
		if Vector2(at.x - c.x, at.z - c.z).length() <= float(h[1]) and at.y >= c.y - 0.5 and at.y <= c.y + float(h[2]):
			return true
	return false


## Độ che nền của rừng (0..1) tại một điểm, liền mạch giữa các ô.
func _wood_shade(x: float, z: float, h: float) -> float:
	if h < 4.0 or h > 260.0 or _in_site(x, z, 0.0) or road_at(x, z).x < ROAD_W + 3.0:
		return 0.0
	return smoothstep(0.25, 0.85, _forest_k(x, z)) * 0.50


## Rừng thưa nhìn từ xa cho một khối 1024 m (chỉ cây thô, không bóng).
func _far_trees(out: Dictionary, o: Vector2) -> void:
	if not out.has("heights"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(o) ^ 0x7e3
	var tmp := {"heights": out["heights"], "n": out["n"], "step": out["step"]}
	var half := SUPER * 0.5
	var plants := {}
	var cell := 17.0
	var cells := int(SUPER / cell)
	for cj in cells:
		for ci in cells:
			var lx := (ci + rng.randf()) * cell
			var lz := (cj + rng.randf()) * cell
			var yaw := rng.randf() * TAU
			var roll := rng.randf()
			var sk := rng.randf()
			var x := o.x + lx
			var z := o.y + lz
			var h := _grid_h(tmp, lx, lz)
			if h < 1.3 or h > 240.0:
				continue
			if _in_site(x, z, 0.0) or road_at(x, z).x < ROAD_W + 3.0:
				continue
			var fk := _forest_k(x, z)
			var kind := -1
			var sd2 := inward(x, z) - coast_u(along(x, z))
			if (h > 4.6 or (sd2 > 55.0 and h > 2.6)) and roll < fk * 0.95 + 0.04:
				kind = 0 if _detail.get_noise_2d(x * 0.05, z * 0.05) > -0.1 + (fk - 0.5) * 0.6 else 1
			elif h < 12.0 and roll < 0.14 and sd2 < 160.0:
				kind = 2
			if kind < 0:
				continue
			var step: float = tmp["step"]
			var slope := maxf(absf(_grid_h(tmp, lx + step, lz) - h), absf(_grid_h(tmp, lx, lz + step) - h)) / step
			if slope > 0.55:
				continue
			var s := lerpf(5.4, 8.4, sk) * (1.0 + fk * 0.35)
			var sp := VegLod.pick(VEG_KIND[kind], x, z, h)
			if not plants.has(sp):
				plants[sp] = []
			VegLod.put(plants[sp], sp, Vector3(lx - half, h - 0.4, lz - half), yaw, s, 0.0, 0.35)
	for sp2: int in plants:
		plants[sp2] = PackedFloat32Array(plants[sp2])
	out["far"] = plants
	var n: int = out["n"]
	var st: float = out["step"]
	var base := PackedFloat32Array()
	base.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			base[j * (n + 1) + i] = _wood_shade(o.x + i * st, o.y + j * st, (out["heights"] as PackedFloat32Array)[j * (n + 1) + i])
	out["shade"] = VegLod.canopy({}, base, n + 1, st, st, half, half)


# ---------- Đưa vào cảnh (luồng chính) ----------

func _mesh_from(out: Dictionary) -> ArrayMesh:
	if not out.has("verts") or (out["idx"] as PackedInt32Array).is_empty():
		return null
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = out["verts"]
	arr[Mesh.ARRAY_NORMAL] = out["norms"]
	arr[Mesh.ARRAY_COLOR] = out["cols"]
	arr[Mesh.ARRAY_INDEX] = out["idx"]
	var fmt := 0
	if out.has("shade"):
		arr[Mesh.ARRAY_CUSTOM0] = VegLod.with_skirt(out["shade"], out["skirt"])
		fmt = VegLod.CUSTOM_FMT
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	return mesh


func _mm(mesh: Mesh, buf: PackedFloat32Array, at: Vector3, from: float, to: float, shadows: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = buf.size() / 12
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = at
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	mi.visibility_range_end_margin = 30.0
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _apply(job: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	stats["jobs"] = int(stats["jobs"]) + 1
	stats["job_ms_max"] = maxf(float(stats["job_ms_max"]), float(job.get("ms", 0.0)))
	var key: Vector2i = job["key"]
	var out: Dictionary = job["out"]
	if job["kind"] == "super":
		var s: Dictionary = _supers[key]
		s["pending"] = false
		s["built"] = true
		var root := Node3D.new()
		root.name = "Super_%d_%d" % [key.x, key.y]
		add_child(root)
		root.position = Vector3(key.x * SUPER + SUPER * 0.5, 0.0, key.y * SUPER + SUPER * 0.5)
		var mesh := _mesh_from(out)
		if mesh != null:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = _mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		if out.has("far"):
			for sp: int in out["far"]:
				var far_mi := VegLod.add(root, Vector3.ZERO, sp, out["far"][sp], TREE_FAR, false)
				far_mi.visibility_range_begin = TREE_MID
		s["node"] = root
		root.visible = not (s["split"] and s["shown"])
	else:
		var t: Variant = _tiles.get(key)
		if t == null:
			return
		var lvl: int = job["lvl"]
		var cen := Vector3(key.x * TILE + TILE * 0.5, 0.0, key.y * TILE + TILE * 0.5)
		var vis: bool = (_supers[t["super"]] as Dictionary)["shown"]
		if t["node"] != null:
			(t["node"] as Node).queue_free()
			t["node"] = null
		if t["det"] != null:
			(t["det"] as Node).queue_free()
			t["det"] = null
		if (t["tree_body"] as RID).is_valid():
			PhysicsServer3D.free_rid(t["tree_body"])
			t["tree_body"] = RID()
		var root2 := StaticBody3D.new()
		root2.collision_layer = 1
		root2.collision_mask = 0
		root2.name = "Tile_%d_%d" % [key.x, key.y]
		add_child(root2)
		root2.position = cen
		var mesh2 := _mesh_from(out)
		if mesh2 != null:
			var mi2 := MeshInstance3D.new()
			mi2.mesh = mesh2
			mi2.material_override = _mat
			# Mặt đất không đổ bóng (đồi thoải, bóng cây / nhà vẫn rơi lên đất): đỡ cả trăm nghìn tam giác ở lượt bóng.
			mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root2.add_child(mi2)
		if out.has("heights") and float(out["maxh"]) >= DEEP_CUT:
			var n: int = out["n"]
			var step: float = out["step"]
			var hm := HeightMapShape3D.new()
			hm.map_width = n + 1
			hm.map_depth = n + 1
			var hs: PackedFloat32Array = (out["heights"] as PackedFloat32Array).duplicate()
			# Ô không vẽ (sâu quá DEEP_CUT) thì dìm xuống dưới mọi đáy biển: đáy ở đó do SeaFloor lo, có chỗ sâu hơn 40 m.
			# (Đừng đặt NAN để khoét lỗ: bộ vật lý Godot không hiểu, pháp tuyến mặt đất cả ô thành NAN.)
			for i in hs.size():
				hs[i] = hs[i] / step if _shown(out["heights"], n, i) else SUNK / step
			hm.map_data = hs
			var cs := CollisionShape3D.new()
			cs.shape = hm
			cs.scale = Vector3.ONE * step
			root2.add_child(cs)
		root2.visible = vis
		t["node"] = root2
		t["heights"] = out.get("heights", PackedFloat32Array())
		t["cols"] = out.get("cols", PackedColorArray())
		t["shade"] = out.get("shade", PackedByteArray())
		t["n"] = int(out.get("n", 0))
		t["step"] = float(out.get("step", 0.0))
		t["lvl"] = lvl
		# Ô vừa lên lưới mịn: dựng lại cây theo độ cao mới cho gốc cây bám đất.
		if t["veg"] != null and lvl == 0 and out.has("plants") and int((t["veg"] as Node).get_meta("lvl", 0)) != 0:
			(t["veg"] as Node).queue_free()
			t["veg"] = null
		if t["veg"] == null and out.has("plants"):
			var vroot := Node3D.new()
			vroot.set_meta("lvl", lvl)
			add_child(vroot)
			vroot.position = cen
			vroot.visible = vis
			for sp2: int in out["plants"]:
				VegLod.add(vroot, Vector3.ZERO, sp2, out["plants"][sp2], TREE_MID)
			var rb: PackedFloat32Array = out["veg"]
			if rb.size() >= 12:
				vroot.add_child(_mm(_meshes[4], rb, Vector3.ZERO, 0.0, TREE_MID, true))
			for cl: Dictionary in out["cliffs"]:
				vroot.add_child(RockKit.cliff_node(cl, cen, TREE_MID + 900.0))
			t["veg"] = vroot
		t["holds"] = []
		t["cliff_sh"] = []
		if lvl == 0 and out.has("solids"):
			var solids: PackedFloat32Array = out["solids"]
			var cliffs: Array = out["cliffs"]
			if solids.size() > 0 or not cliffs.is_empty():
				var body := PhysicsServer3D.body_create()
				PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
				PhysicsServer3D.body_set_space(body, get_world_3d().space)
				PhysicsServer3D.body_set_collision_layer(body, 1)
				PhysicsServer3D.body_set_collision_mask(body, 0)
				PhysicsServer3D.body_attach_object_instance_id(body, root2.get_instance_id())
				for r2 in range(0, solids.size(), 4):
					var sh: Shape3D = _shapes[int(solids[r2 + 3])] if solids[r2 + 3] < 100.0 else VegLod.trunk_shape(snappedf(solids[r2 + 3] - 100.0, 0.05))
					if sh == null:
						continue
					var hh := (sh as CylinderShape3D).height
					PhysicsServer3D.body_add_shape(body, sh.get_rid(), Transform3D(Basis(), Vector3(solids[r2], solids[r2 + 1] + hh * 0.5 - 0.3, solids[r2 + 2])))
				for cl2: Dictionary in cliffs:
					var csh := RockKit.cliff_shape(cl2["id"], cl2["k"])
					(t["cliff_sh"] as Array).append(csh)          # giữ tham chiếu, không thì RID mất theo
					PhysicsServer3D.body_add_shape(body, csh.get_rid(), Transform3D(Basis(Vector3.UP, float(cl2["yaw"])), cl2["at"]))
					(t["holds"] as Array).append_array(RockKit.cliff_holds(cl2))
				t["tree_body"] = body
	stats["apply_ms_max"] = maxf(float(stats["apply_ms_max"]), (Time.get_ticks_usec() - t0) / 1000.0)


func _exit_tree() -> void:
	for tid: int in _running.keys():
		WorkerThreadPool.wait_for_task_completion(tid)
	_running.clear()
	for tk: Vector2i in _tiles.keys():
		var t: Dictionary = _tiles[tk]
		if (t["tree_body"] as RID).is_valid():
			PhysicsServer3D.free_rid(t["tree_body"])
			t["tree_body"] = RID()
