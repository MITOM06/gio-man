class_name Island
extends StaticBody3D
## Một hòn đảo: địa hình sinh bằng code; nhà, cây, trại, đạo cụ lấy từ các bộ asset CC0
## (Quaternius Medieval Village MegaKit, Kenney Nature / Survival / Pirate Kit).
##
## Dữ liệu cho lối chơi (toạ độ TOÀN CỤC):
##   camps  : [{ "pos": Vector3, "radius": float, "guards": Array[Vector3], "name": String }]
##   towers : [{ "base": Vector3, "top": Vector3, "name": String }]   (leo theo đoạn thẳng base → top)
##   bushes : [{ "pos": Vector3, "radius": float }]                    (bụi rậm ẩn nấp, không collision)

const NPCScript := preload("res://scripts/npc.gd")
const KIT := "res://assets/kenney_pirate/"
const VILLAGE := "res://assets/village/"
const NATURE := "res://assets/kenney_nature/"
const SURVIVAL := "res://assets/kenney_survival/"
const TOWN_H := 2.6
const TOWN_R := 62.0
const PIER_Y := 1.7
const ICE_Y := 2.2          # mặt biển đóng băng (cao hơn đỉnh sóng)
const TOWER_H := 9.0
const CAMP_R := 13.0

## Kenney Nature Kit dùng tông xanh ngọc, màu phẳng. Mỗi vật liệu được thay bằng shader có vân
## (shaders/nature_material.gdshader): [loại, màu sáng, màu tối]. Loại: 0 lá/cỏ, 1 vỏ cây, 2 đá, 3 gỗ, 4 đất, 5 màu trơn.
const NATURE_MATS := {
	"leafsGreen": [0, Color(0.27, 0.41, 0.17), Color(0.16, 0.29, 0.11)],
	"leafsDark": [0, Color(0.19, 0.31, 0.13), Color(0.11, 0.21, 0.09)],
	"grass": [0, Color(0.33, 0.46, 0.19), Color(0.22, 0.35, 0.14)],
	"leafsFall": [0, Color(0.55, 0.37, 0.15), Color(0.40, 0.25, 0.10)],
	"stone": [2, Color(0.58, 0.56, 0.52), Color(0.38, 0.37, 0.34)],
	"stoneDark": [2, Color(0.44, 0.43, 0.40), Color(0.28, 0.27, 0.26)],
	"woodBark": [1, Color(0.38, 0.28, 0.19), Color(0.19, 0.13, 0.09)],
	"woodBarkDark": [1, Color(0.28, 0.20, 0.14), Color(0.14, 0.10, 0.07)],
	"woodBirch": [1, Color(0.74, 0.70, 0.63), Color(0.40, 0.37, 0.33)],
	"wood": [3, Color(0.52, 0.37, 0.23), Color(0.36, 0.25, 0.15)],
	"woodDark": [3, Color(0.38, 0.26, 0.16), Color(0.25, 0.17, 0.10)],
	"woodInner": [3, Color(0.72, 0.58, 0.40), Color(0.56, 0.43, 0.28)],
	"dirt": [4, Color(0.42, 0.33, 0.23), Color(0.30, 0.23, 0.15)],
	"corn": [5, Color(0.78, 0.64, 0.34), Color(0.62, 0.50, 0.24)],
	"colorRed": [5, Color(0.55, 0.17, 0.13), Color(0.44, 0.12, 0.09)],
	"colorRedDark": [5, Color(0.42, 0.12, 0.10), Color(0.32, 0.09, 0.07)],
	"colorPurple": [5, Color(0.42, 0.31, 0.50), Color(0.32, 0.23, 0.40)],
	"colorYellow": [5, Color(0.78, 0.64, 0.26), Color(0.62, 0.50, 0.18)],
	"colorTan": [5, Color(0.64, 0.51, 0.36), Color(0.52, 0.40, 0.27)],
}
## Màu cũ (giữ lại cho code ngoài nếu có tham chiếu).
const NATURE_COLORS := {
	"leafsGreen": Color(0.24, 0.48, 0.16), "leafsDark": Color(0.15, 0.34, 0.13), "grass": Color(0.36, 0.58, 0.20),
	"stone": Color(0.60, 0.59, 0.56), "stoneDark": Color(0.45, 0.44, 0.42),
	"woodBark": Color(0.40, 0.28, 0.18), "woodBarkDark": Color(0.31, 0.21, 0.14), "wood": Color(0.56, 0.39, 0.24),
	"woodDark": Color(0.42, 0.28, 0.17), "dirt": Color(0.45, 0.35, 0.25), "woodBirch": Color(0.78, 0.70, 0.58),
}

static var _scene_cache := {}
static var _mats := {}
static var _piece_cache := {}
static var _merged_cache := {}
static var _house_cache := {}
## Đặt false để dựng đảo không có NPC (scene thử).
static var spawn_npcs := true
## Lục địa (mainland.gd): các điểm trên bờ (def "main") lấy độ cao gốc từ đây.
static var mainland: Mainland = null

## Dáng đảo (24/12): tự nhiên, hơi thuôn dài, bờ uốn thành vịnh và mũi đất; riêng đoạn trước cảng gần thẳng để làm bến.
const SHAPE_S := 1.25       # nửa dài x nửa rộng = (SHAPE_S * radius)^2
const QUAY_K := 0.42        # nửa chiều dài bến cảng, tính theo nửa trục dài

var def: Dictionary = {}
var radius := 200.0          # cỡ gốc (khoá "r"): dùng cho mật độ, tần số nhiễu; KHÔNG phải mép đảo
var bound := 200.0           # bán kính vòng tròn bao hết đảo
var axis := Vector2.RIGHT    # hướng cạnh dài
var half_a := 1.0            # nửa cạnh dài / radius
var half_b := 1.0            # nửa cạnh ngắn / radius
var quay_half := 0.0         # đảo cảng: nửa chiều dài bến dọc cạnh dài (m)
var _bay := FastNoiseLite.new()
var _lobes := Vector3.ZERO      # pha ba nhịp uốn bờ
var _quay_dir := Vector2.ZERO   # đảo cảng: hướng bến (bờ thẳng)
var has_port := false
var home_center := Vector2.ZERO   # căn cứ (biome "home"), toạ độ cục bộ
var home_out := Vector2(1, 0)     # hướng ra biển của căn cứ
var home_desk := Vector3.ZERO     # chỗ bàn sổ sách, toạ độ toàn cục
var port_dir := Vector2.RIGHT      # hướng từ tâm đảo ra biển tại cảng (toạ độ XZ)
var town_center := Vector2.ZERO    # toạ độ cục bộ
var shore_r := 0.0
var pier_end := Vector3.ZERO       # toàn cục: chỗ nhân vật lên/xuống tàu
var mooring := Transform3D()       # toàn cục: chỗ tàu neo
var npcs: Array = []
var chests: Array = []
var outline := PackedVector2Array()   # đường bờ biển (toàn cục XZ) cho bản đồ
var camps: Array = []
var towers: Array = []
var bushes: Array = []
var houses_built := 0
## Chỗ bám leo được ngoài vách đất: [Vector3 chân (toàn cục), bán kính, cao, là thang].
var holds: Array = []
## Kiểu đảo (khoá "kind" trong ISLANDS): "" thường | volcano | reef | ruins | cave | fort.
var biome := ""
## Chỗ dựng pháo đài (chỉ đảo kind = fort): {pos: Vector3 toàn cục, yaw, radius}; đảo khác để {}.
var fort_site: Dictionary = {}
var _flats: Array = []   # [Vector2 tâm cục bộ, bán kính, độ cao]: san phẳng nền
var _camp_yards: Array = []   # [Vector2 tâm trại cục bộ, hướng cổng]: tô đất nện
var _special := {}
var _hgrid := PackedFloat32Array()   # độ cao các đỉnh lưới địa hình
var _hn := Vector2i.ZERO
var _hext := Vector2.ZERO

var _noise := FastNoiseLite.new()
var _coast := FastNoiseLite.new()
var _forest := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _mm := {}            # đường dẫn model -> Array[Transform3D] (gom lại thành MultiMesh)
var _blocked: Array = [] # [Vector2 tâm cục bộ, bán kính]: chỗ không rải cây
var _roads: Array = []   # các đoạn đường [Vector2 a, Vector2 b] để tô màu đất
var _strips: Array = []  # đường lát đá đã dựng [Vector2 a, Vector2 b, nửa rộng] (pháo cảng né ra)
var _prop_body := RID()
var _shapes: Array = []  # giữ tham chiếu Shape3D đã đưa vào PhysicsServer
var _cyl_cache := {}
var _flames: Array = []  # lửa trại: {light, seed, base} — đèn chập chờn trong _process
var earth_zones: Array = []  # [Vector2 tâm cục bộ, bán kính ngoài, bán kính trong, màu, độ đậm]: sân đất (lục địa tô theo)
var _main := false       # điểm trên bờ lục địa: không có địa hình riêng
## O2 (scripts/towns.gd): cổng ra đường bộ, điểm đi lại cho đám đông (toạ độ cục bộ), tâm khu dân cư.
var gates: Array = []
var walk_pts: Array = []
var walk_center := Vector2.ZERO
## AM2: nhà dân vào trộm được (scripts/burglary.gd): {id, at (cục bộ), yaw, W, D, floors, brick, variant, city, col, core}.
var homes: Array = []
var _bare_homes: Array = []      # nhà lẻ mới dựng, chờ gom phần rời (HouseShell.put_cores)
var _last_shape: Variant = null  # khối va chạm vừa thêm: số thứ tự trong _prop_body, hoặc node
## Công trình thêm (scripts/settlement.gd): [Vector2 cục bộ, bán kính]. Kho báu không chôn vào đây.
var built_spots: Array = []
## Các cụm công trình đã dựng: [{kind, pos (toàn cục), dir}] (xóm chài, hải đăng, phế tích...).
var settle_sites: Array = []
var _occ: Array = []     # dấu chân collision đã đặt: [Vector2 tâm, Vector2 trục x, nửa rộng x, nửa rộng z]
var house_view := 1800.0          # tầm nhìn của nhà dựng bằng _house
var _town_batch: GeoKit.Batch = null   # khi dựng cảng: đèn, cầu tàu, công trình thêm gộp chung một mesh
## AF5: đảo lớn (scripts/big_isle.gd) lúc vào game chỉ lập kế hoạch, nhà cửa dựng dần khi tới gần; true = chưa dựng.
var deferred := false


## Cắt chi tiết ở xa: vật nào chưa đặt tầm nhìn thì ẩn ngoài ~1,3 km (sương mù đã che gần hết),
## cỏ / hoa / vật nhỏ ẩn sớm hơn. Gọi sau khi dựng xong đảo.
func apply_view_ranges() -> void:
	for n in find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi.name == "Terrain" or gi.name == "TerrainFar":
			continue
		var aabb := AABB()
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			aabb = (gi as MeshInstance3D).mesh.get_aabb()
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
			aabb = (gi as MultiMeshInstance3D).multimesh.get_aabb()
		var size := aabb.size.length()
		var limit := 1300.0
		if gi is GPUParticles3D or gi is CPUParticles3D:
			limit = 700.0
		elif size > 0.0 and size < 2.5:
			limit = 350.0      # vật nhỏ: thùng, chai, đèn, cỏ
		elif size > 60.0:
			limit = 2400.0     # cụm lớn (multimesh cây cả đảo): đo từ tâm cụm nên cho xa hơn
		if gi.visibility_range_end <= 0.0 or gi.visibility_range_end > limit:
			gi.visibility_range_end = limit
			gi.visibility_range_end_margin = 40.0
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


func setup(d: Dictionary) -> void:
	add_to_group("cam_land")
	def = d
	name = str(d["id"])
	radius = float(d["r"])
	position = Vector3(float(d["x"]), 0.0, float(d["z"]))
	collision_layer = 1
	collision_mask = 0
	_rng.seed = int(d["seed"])
	_main = bool(d.get("main", false)) and mainland != null
	_plan_shape()
	_noise.seed = int(d["seed"])
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0 / (radius * 0.42)
	_noise.fractal_octaves = 4
	_coast.seed = int(d["seed"]) + 77
	_coast.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_coast.frequency = 1.0 / (radius * 0.8)
	_forest.seed = int(d["seed"]) + 191
	_forest.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_forest.frequency = 1.0 / 55.0
	biome = str(d.get("kind", ""))
	if d.has("port"):
		has_port = true
		port_dir = Vector2.from_angle(deg_to_rad(float(d["port_angle"])))
		var raw := _find_shore(port_dir, true)
		town_center = port_dir * (raw - 42.0)
		shore_r = _find_shore(port_dir, false)
		_blocked.append([town_center, TOWN_R * 0.8])
		_roads.append([port_dir * (shore_r - 14.0), town_center - port_dir * 30.0])
		if not _main:
			# Chừa sẵn dải phố dọc bến để trại, tháp, rương, cây không mọc vào.
			var side := Vector2(-port_dir.y, port_dir.x)
			for sg: float in [-1.0, 1.0]:
				var b := 56.0
				while b <= quay_half:
					_blocked.append([town_center - port_dir * 6.0 + side * (b * sg), 30.0])
					b += 26.0
	_plan_biome()
	if bool(d.get("city", false)):
		_plan_city()
	if d.has("layout"):
		Towns.plan(self)
	# Chọn vị trí trước khi dựng địa hình để tô màu đất và chừa chỗ không rải cây.
	var want_tower := biome != "reef" and not _main
	var tower_spot := _pick_tower_spot() if want_tower else Vector2.ZERO
	var camp_spots: Array = _pick_camp_spots(tower_spot) if biome in ["", "snow", "ice"] and not _main else []
	Frost.plan(self)     # tàu kẹt băng, đền tuyết (scripts/frost.gd): chừa chỗ, san nền trước khi dựng đất
	NorthTribe.plan(self)     # trại du mục Sao Bắc (scripts/north_tribe.gd)
	# Điểm trên lục địa: mặt đất do mainland.gd dựng theo vùng, ở đây chỉ dựng nhà cửa.
	if not _main:
		_build_terrain()
		_build_outline()
	if has_port:
		_build_port()
		if bool(d.get("city", false)):
			_build_city()
	_build_biome()
	if d.has("layout"):
		Towns.build(self)
	if want_tower:
		_build_tower(tower_spot)
	for i in camp_spots.size():
		_build_camp(camp_spots[i], i, camp_spots.size())
	_place_chests()
	# Công trình thêm chạy SAU trại / rương / tháp nên không làm xê dịch chúng.
	Settlement.build(self)
	Ruins.reserve(self)   # công trình cổ (scripts/ruins.gd): chừa chỗ trước khi rải cây
	if has_port and not _main:
		_build_streets()     # sau Settlement: phố né triền đóng tàu, hải đăng, kho
	_scatter_props()
	_flush_multimeshes()
	Seabed.build(self)
	if biome == "home":
		build_home()
	_settle_npcs()


## Đồ dựng sau người (đèn, hàng, cây) có thể trùm lên chỗ đứng: dời người sang chỗ trống gần nhất.
func _settle_npcs() -> void:
	for n: Node3D in npcs:
		var at := Vector2(n.position.x, n.position.z)
		if clear_at(at, 0.3):
			continue
		var to := free_spot(at, 0.35)
		n.position = Vector3(to.x, height_local(to.x, to.y), to.y)
		n.set("_home", n.position)
		n.set("_goal", n.position)


# ---------- Dáng đảo ----------

## Chọn hướng trục dài, tỉ lệ và ba nhịp uốn bờ. Đảo cảng / pháo đài / hang / căn cứ: trục dài vuông góc
## hướng chính, nên bến, cổng, cửa hang nằm trên sườn dài. Điểm trên lục địa giữ hình tròn (chỉ dựng nhà).
func _plan_shape() -> void:
	bound = radius
	if _main:
		return
	var sd := int(def.get("seed", 1))
	var aspect := clampf(float(def.get("aspect", 1.2 + float((sd * 37) % 8) * 0.05)), 1.1, 2.4)
	half_a = SHAPE_S * sqrt(aspect)
	half_b = SHAPE_S / sqrt(aspect)
	var ang := float((sd * 47) % 180)
	for k: String in ["port_angle", "fort_angle", "cave_angle", "home_angle", "axis_angle"]:
		if def.has(k):
			ang = float(def[k]) + (0.0 if k == "axis_angle" else 90.0)
			break
	axis = Vector2.from_angle(deg_to_rad(ang))
	_lobes = Vector3(fmod(sd * 2.399, TAU), fmod(sd * 4.131, TAU), fmod(sd * 1.717, TAU))
	_quay_dir = Vector2.ZERO
	quay_half = 0.0
	if def.has("port"):
		_quay_dir = Vector2.from_angle(deg_to_rad(float(def.get("port_angle", 0.0))))
		quay_half = minf(radius * half_a * QUAY_K, 200.0)
	bound = 0.0
	for i in 96:
		bound = maxf(bound, extent(Vector2.from_angle(TAU * i / 96.0)))
	_bay.seed = sd + 313
	_bay.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bay.frequency = 1.0 / (radius * 0.45)


## Độ xa (m) của mép danh nghĩa theo hướng dir (đơn vị). Lấy mẫu trên đảo: điểm = dir * extent(dir) * tỉ lệ.
func extent(dir: Vector2) -> float:
	if _main:
		return radius
	var a := half_a * radius
	var b := half_b * radius
	var u := dir.x * axis.x + dir.y * axis.y
	var v := dir.y * axis.x - dir.x * axis.y
	var oval := 1.0 / sqrt(u * u / (a * a) + v * v / (b * b))
	var t := atan2(v, u)
	var r := oval * (1.0 + 0.13 * sin(2.0 * t + _lobes.x) + 0.11 * sin(3.0 * t + _lobes.y) + 0.06 * sin(5.0 * t + _lobes.z))
	if _quay_dir != Vector2.ZERO:
		# Trước cảng: mép đi theo đường thẳng vuông góc hướng bến, hai đầu chuyển dần về dáng tự nhiên.
		var face := dir.dot(_quay_dir)
		if face > 0.2:
			var qu := _quay_dir.x * axis.x + _quay_dir.y * axis.y
			var qv := _quay_dir.y * axis.x - _quay_dir.x * axis.y
			var depth := 1.0 / sqrt(qu * qu / (a * a) + qv * qv / (b * b))
			var line := depth / face
			var lateral := absf(dir.cross(_quay_dir)) * line
			r = lerpf(r, line, smoothstep(quay_half * 1.6, quay_half * 0.9, lateral))
	return r


func rim(angle: float) -> float:
	return extent(Vector2(cos(angle), sin(angle)))


## "Bán kính chuẩn hoá" của điểm cục bộ: 1 = trên mép đảo, 0 = giữa đảo. Ngoài mép đo theo khoảng cách thật
## (chia nửa trục ngắn) nên bãi cát rộng đều, mũi đất dài không thành cả sa mạc.
func shape_q(x: float, z: float) -> float:
	var d := sqrt(x * x + z * z)
	if _main:
		return d / radius
	if d < 0.01:
		return 0.0
	var e := extent(Vector2(x, z) / d)
	var t := d / e
	return lerpf(t, 1.0 + (d - e) / (half_b * radius), clampf(t, 0.0, 1.0))


## Điểm toàn cục p có nằm trong đảo (nới thêm margin mét) không.
func near(p: Vector3, margin := 0.0) -> bool:
	var l := Vector2(p.x - position.x, p.z - position.z)
	var d := l.length()
	if d > bound + margin:
		return false
	return d < 1.0 or d - extent(l / d) < margin


# ---------- Độ cao ----------

## Nhiễu uốn mép đảo (cộng vào shape_q).
func _rim_wob(x: float, z: float) -> float:
	var wob := _coast.get_noise_2d(x, z) * 0.16 + _bay.get_noise_2d(x, z) * 0.17
	if has_port:
		# Trước thị trấn bờ gần như thẳng để làm bến; vịnh và mũi đất nằm hai đầu, mặt sau.
		if x * port_dir.x + z * port_dir.y > 0.0:
			var across := absf(z * port_dir.x - x * port_dir.y)
			wob *= lerpf(0.15, 1.0, smoothstep(quay_half * 0.75, quay_half * 1.25, across))
	return wob


## Quãng (m) tính từ chân đảo (chỗ sườn chạm mức phẳng -10 m, lưới đất dừng ở đó) ra ngoài khơi; <= 0 là còn
## trong phần đảo tự dựng. scripts/sea_floor.gd nối đáy biển từ đây.
func past_lip(x: float, z: float) -> float:
	var q := shape_q(x, z)
	var lip := 1.05 if biome == "reef" else (1.07 if biome == "ice" else 1.0)
	return ((q + _rim_wob(x, z)) - lip) * half_b * radius


func _raw_height(x: float, z: float) -> float:
	if _main:
		return mainland.base_height(position.x + x, position.z + z)
	var q := shape_q(x, z)
	if q > 1.45:
		return -10.0
	var rr := q + _rim_wob(x, z)
	var r := sqrt(x * x + z * z) / radius     # tròn: chỉ cho miệng núi lửa
	if biome == "volcano":
		return _volcano_h(r, rr, x, z)
	if biome == "reef":
		return _reef_h(rr, x, z)
	if biome == "ice":
		return _ice_h(rr, x, z)
	var base := lerpf(-10.0, 3.0, smoothstep(1.0, 0.7, rr))
	var inland := smoothstep(0.66, 0.2, rr)
	var n := _noise.get_noise_2d(x, z) * 0.5 + 0.5
	return base + pow(n, 1.6) * float(def["h"]) * inland


## Đảo băng: cả đảo là một mặt băng phẳng; riêng phía đầu trục (bắc) nổi đồi tuyết.
func _ice_h(rr: float, x: float, z: float) -> float:
	var base := lerpf(-10.0, ICE_Y, smoothstep(1.07, 0.97, rr))
	var along := (x * axis.x + z * axis.y) / (half_a * radius)
	var hill := smoothstep(0.02, 0.5, along) * smoothstep(0.9, 0.45, rr)
	var n := _noise.get_noise_2d(x, z) * 0.5 + 0.5
	return base + pow(n, 1.4) * float(def["h"]) * hill


func height_local(x: float, z: float) -> float:
	var h := _raw_height(x, z)
	if has_port:
		var d := Vector2(x, z).distance_to(town_center)
		if d < TOWN_R:
			h = lerpf(h, TOWN_H, smoothstep(TOWN_R, TOWN_R * 0.55, d))
		if quay_half > 0.0:
			# Dải bằng dọc bến cho phố song song cạnh dài (phía biển giữ bãi tự nhiên).
			var lx := x - town_center.x
			var lz := z - town_center.y
			var a := lx * port_dir.x + lz * port_dir.y       # + = ra biển
			var b := absf(lz * port_dir.x - lx * port_dir.y)
			var out_d := Vector2(maxf(b - quay_half, 0.0), maxf(maxf(-36.0 - a, a - 22.0), 0.0)).length()
			if out_d < 24.0 and h > 0.6:
				h = lerpf(h, TOWN_H, smoothstep(24.0, 0.0, out_d) * smoothstep(0.6, 2.0, h))
	if not _flats.is_empty():
		h = _apply_flats(x, z, h)
	return h


## Độ cao địa hình tại toạ độ toàn cục; ngoài đảo trả về đáy biển sâu.
func height_at(gx: float, gz: float) -> float:
	var x := gx - position.x
	var z := gz - position.z
	if x * x + z * z > bound * bound * 1.8 or shape_q(x, z) > (1.18 if _main else 1.45):
		return -30.0
	return height_local(x, z)


func _find_shore(dir: Vector2, raw: bool) -> float:
	var e := extent(dir)
	var r := e * 1.3
	while r > 0.0:
		var h := _raw_height(dir.x * r, dir.y * r) if raw else height_local(dir.x * r, dir.y * r)
		if h > 0.25:
			return r
		r -= 1.0
	return e * 0.5


func surface_point(lx: float, lz: float) -> Vector3:
	return Vector3(position.x + lx, height_local(lx, lz), position.z + lz)


func _lp(l2: Vector2, dy := 0.0) -> Vector3:
	return Vector3(l2.x, height_local(l2.x, l2.y) + dy, l2.y)


func _gp(l2: Vector2, dy := 0.0) -> Vector3:
	return Vector3(position.x + l2.x, height_local(l2.x, l2.y) + dy, position.z + l2.y)


func _slope_at(x: float, z: float) -> float:
	var h := height_local(x, z)
	return maxf(absf(height_local(x + 2.0, z) - h), absf(height_local(x, z + 2.0) - h)) * 0.5


func _is_blocked(p: Vector2, margin := 0.0) -> bool:
	for b: Array in _blocked:
		if p.distance_to(b[0]) < float(b[1]) + margin:
			return true
	return false


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ---------- Địa hình ----------

## Màu mặt đất (sRGB) tại một điểm cục bộ: cát, cỏ, đá, đất nện, đường, theo kiểu đảo.
func _ground_color(x: float, z: float, h: float, slope: float) -> Color:
	var sand := Color(0.87, 0.80, 0.63)
	var wet := Color(0.64, 0.58, 0.45)
	var grass := Color(0.32, 0.44, 0.21)
	var grass2 := Color(0.22, 0.33, 0.15)
	var rock := Color(0.46, 0.44, 0.41)
	var dirt := Color(0.52, 0.42, 0.30)
	var earth := Color(0.55, 0.47, 0.35)    # đất nện trong thị trấn
	var c := wet.lerp(sand, smoothstep(-0.5, 0.8, h))
	var gmix := smoothstep(2.9, 4.6, h + _coast.get_noise_2d(x * 3.0, z * 3.0) * 1.2)
	c = c.lerp(grass.lerp(grass2, smoothstep(8.0, 30.0, h)), gmix)
	c = c.lerp(rock, smoothstep(0.16, 0.34, slope))
	var p2 := Vector2(x, z)
	if has_port:
		var dt := p2.distance_to(town_center)
		c = c.lerp(earth, smoothstep(TOWN_R * 0.72, TOWN_R * 0.45, dt) * 0.92)
	for rd: Array in _roads:
		c = c.lerp(dirt, smoothstep(float(rd[2]) if rd.size() > 2 else 7.0, 2.0, _seg_dist(p2, rd[0], rd[1])) * 0.85)
	if biome == "snow" or biome == "ice":
		return _camp_ground(_snow_color(h, slope, p2), p2)
	if biome != "":
		c = _biome_color(c, h, slope, p2)
	return _camp_ground(c, p2)


## Đất nện trong trại và lối mòn ra cổng. Alpha < 1 = lớp đất (shaders/terrain_material.gdshader).
func _camp_ground(c: Color, p2: Vector2) -> Color:
	for y: Array in _camp_yards:
		var o: Vector2 = y[0]
		if p2.distance_squared_to(o) > 2500.0:
			continue
		var g: Vector2 = y[1]
		var w := smoothstep(CAMP_R + 5.0, CAMP_R - 2.0, p2.distance_to(o))
		w = maxf(w, smoothstep(5.5, 1.5, _seg_dist(p2, o + g * CAMP_R, o + g * (CAMP_R + 22.0))))
		if w > 0.0:
			var a := minf(c.a, 1.0 - w * 0.92)
			c = c.lerp(Color(0.50, 0.40, 0.29), w * 0.9)
			c.a = a
	return c


## Chiều cao đúng trên mặt lưới đã dựng (cùng cách chia tam giác), để cỏ không lơ lửng hay chìm.
func _mesh_height(x: float, z: float) -> float:
	var fx := clampf((x + _hext.x) / (_hext.x * 2.0 / _hn.x), 0.0, _hn.x - 0.001)
	var fz := clampf((z + _hext.y) / (_hext.y * 2.0 / _hn.y), 0.0, _hn.y - 0.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var w := _hn.x + 1
	var h00 := _hgrid[j * w + i]
	var h11 := _hgrid[(j + 1) * w + i + 1]
	if u >= v:
		var h10 := _hgrid[j * w + i + 1]
		return h00 + (h10 - h00) * u + (h11 - h10) * v
	var h01 := _hgrid[(j + 1) * w + i]
	return h00 + (h11 - h01) * u + (h01 - h00) * v


# ---------- Chướng ngại cho thú (scripts/animal.gd) ----------
# Mọi khối va chạm tĩnh (thân cây, đá lớn, nhà, tường trại, tháp...) ghi thêm hình chiếu xuống đất vào lưới ô
# OBS_CELL mét: hình tròn [0, x, z, r] hoặc hộp xoay [1, x, z, nửa rộng, nửa dài, yaw] (toạ độ cục bộ).
# Thú hỏi theo ô nên rẻ; khối nằm cao hơn đầu thú (mái nhà, sàn tháp) thì bỏ qua.
const OBS_CELL := 8.0
const OBS_MARGIN := 1.0          # nới mỗi khối khi xếp vào ô (lớn hơn bán kính vòng thân thú lớn nhất)
var _ground_job: Array = []      # lưới mặt đất chờ nạp (_finish_ground)
var _plants := {}                # loài cây (VegLod.SP) -> mảng 16 số / cây, toạ độ cục bộ đảo
var _obs_grid := {}              # Vector2i -> Array các khối
var obstacles: Array = []        # toàn bộ khối (kịch bản thử đo độ lún); phần tử cuối = tên vật
var _tag := ""                   # vật đang dựng, để kiểm hai vật khác nhau có chồng nhau không
var _tag_n := 0
var _obs_near := {}              # Vector2i -> true: ô có khối trong vòng 3 m


func _note_obstacle(shape: Shape3D, xf: Transform3D) -> void:
	var o := xf.origin
	var ground := height_local(o.x, o.z)
	var ob: Array = []
	var reach := 0.0
	if shape is CylinderShape3D:
		var cy := shape as CylinderShape3D
		if o.y - cy.height * 0.5 > ground + 1.3:
			return
		ob = [0, o.x, o.z, cy.radius + 0.06]
		reach = cy.radius
	elif shape is BoxShape3D:
		var bx := shape as BoxShape3D
		if o.y - bx.size.y * 0.5 > ground + 1.3 or o.y + bx.size.y * 0.5 < ground + 0.15:
			return
		var ax := xf.basis.x
		ob = [1, o.x, o.z, bx.size.x * 0.5, bx.size.z * 0.5, atan2(ax.z, ax.x)]
		reach = Vector2(bx.size.x, bx.size.z).length() * 0.5
	else:
		return
	ob.append(_tag)
	obstacles.append(ob)
	# Ô "có khối trong tầm 3 m": thú cả con (cá sấu dài 4 m) hỏi một lần, ô trống thì khỏi xét từng vòng.
	var rr := reach + 3.0
	for ax2 in range(int(floor((o.x - rr) / OBS_CELL)), int(floor((o.x + rr) / OBS_CELL)) + 1):
		for az2 in range(int(floor((o.z - rr) / OBS_CELL)), int(floor((o.z + rr) / OBS_CELL)) + 1):
			_obs_near[Vector2i(ax2, az2)] = true
	var r := reach + OBS_MARGIN
	for cx in range(int(floor((o.x - r) / OBS_CELL)), int(floor((o.x + r) / OBS_CELL)) + 1):
		for cz in range(int(floor((o.z - r) / OBS_CELL)), int(floor((o.z + r) / OBS_CELL)) + 1):
			var k := Vector2i(cx, cz)
			if not _obs_grid.has(k):
				_obs_grid[k] = []
			(_obs_grid[k] as Array).append(ob)


## Quanh (gx, gz) trong ~3 m có khối nào không (lọc nhanh trước khi xét từng vòng thân).
func obstacles_near(gx: float, gz: float) -> bool:
	return _obs_near.has(Vector2i(int(floor((gx - position.x) / OBS_CELL)), int(floor((gz - position.z) / OBS_CELL))))


## Vector đẩy (toàn cục XZ) để vòng tròn tâm (gx, gz) bán kính r ra khỏi mọi khối; (0, 0) nếu không chạm.
func obstacle_push(gx: float, gz: float, r: float) -> Vector2:
	var p := Vector2(gx - position.x, gz - position.z)
	var list: Variant = _obs_grid.get(Vector2i(int(floor(p.x / OBS_CELL)), int(floor(p.y / OBS_CELL))))
	if list == null:
		return Vector2.ZERO
	var push := Vector2.ZERO
	for ob: Array in list:
		push += _ob_push(ob, p + push, r)
	return push


func _lamp_within(p: Vector2, r: float) -> bool:
	for ob: Array in obstacles:
		if str(ob[ob.size() - 1]).begins_with("lamp") and Vector2(float(ob[1]), float(ob[2])).distance_to(p) < r:
			return true
	return false


## Vòng tròn (tâm cục bộ, bán kính r) có trống không: không khối va chạm nào lấn vào.
func clear_at(p: Vector2, r: float) -> bool:
	var seen := {}
	for cx in range(int(floor((p.x - r) / OBS_CELL)), int(floor((p.x + r) / OBS_CELL)) + 1):
		for cz in range(int(floor((p.y - r) / OBS_CELL)), int(floor((p.y + r) / OBS_CELL)) + 1):
			for ob: Array in _obs_grid.get(Vector2i(cx, cz), []):
				if not seen.has(ob):
					seen[ob] = true
					if _ob_push(ob, p, r) != Vector2.ZERO:
						return false
	return true


## Chỗ trống gần p nhất cho vật bán kính r (xoáy dần ra ngoài); không tìm được thì trả p.
func free_spot(p: Vector2, r: float) -> Vector2:
	if clear_at(p, r):
		return p
	for k in range(1, 14):
		for i in 12:
			var q := p + Vector2.from_angle(TAU * i / 12.0 + k * 0.3) * (0.45 * k)
			if clear_at(q, r) and height_local(q.x, q.y) > 0.6:
				return q
	return p


## Độ lún sâu nhất của vòng tròn (gx, gz, r) vào các khối, duyệt toàn bộ danh sách (chỉ dùng để kiểm thử).
func obstacle_depth(gx: float, gz: float, r: float) -> float:
	var p := Vector2(gx - position.x, gz - position.z)
	var worst := 0.0
	for ob: Array in obstacles:
		worst = maxf(worst, _ob_push(ob, p, r).length())
	return worst


static func _ob_push(ob: Array, p: Vector2, r: float) -> Vector2:
	var c := Vector2(float(ob[1]), float(ob[2]))
	var d := p - c
	if int(ob[0]) == 0:
		var rr := float(ob[3]) + r
		var len := d.length()
		if len >= rr:
			return Vector2.ZERO
		return (d / len if len > 0.001 else Vector2.RIGHT) * (rr - len)
	# Hộp xoay: đổi về hệ trục của hộp, tìm điểm gần nhất.
	var yaw := float(ob[5])
	var l := d.rotated(-yaw)
	var hx := float(ob[3])
	var hz := float(ob[4])
	var q := Vector2(clampf(l.x, -hx, hx), clampf(l.y, -hz, hz))
	var off := l - q
	var dist := off.length()
	if dist > 0.0001:
		if dist >= r:
			return Vector2.ZERO
		return (off / dist * (r - dist)).rotated(yaw)
	# Tâm nằm trong hộp: đẩy ra cạnh gần nhất.
	var ex := hx - absf(l.x)
	var ez := hz - absf(l.y)
	var out := Vector2(signf(l.x) * (ex + r), 0.0) if ex < ez else Vector2(0.0, signf(l.y) * (ez + r))
	if out.x == 0.0 and out.y == 0.0:
		out = Vector2(hx + r, 0.0)
	return out.rotated(yaw)


## Độ cao đúng mặt lưới địa hình tại toạ độ toàn cục (thú đi trên đảo, scripts/animal.gd).
func ground_y(gx: float, gz: float) -> float:
	var x := gx - position.x
	var z := gz - position.z
	if _hgrid.is_empty() or absf(x) >= _hext.x or absf(z) >= _hext.y:
		return height_at(gx, gz)
	return _mesh_height(x, z)


## Độ rậm rừng tại toạ độ toàn cục (-1..1, > 0 là trong mảng rừng): khỉ, lợn rừng ở đây (scripts/wildlife.gd).
func wood_at(gx: float, gz: float) -> float:
	return _forest.get_noise_2d(gx - position.x, gz - position.z)


# ---------- Chỗ này mọc gì (scripts/grass_field.gd) ----------
static var cov_c := Color()          # màu đất ở điểm vừa hỏi (cover_at)
static var cov_stamp := 0          # tăng khi có nơi khác gọi cover_prep giữa chừng (grass_field.gd chuẩn bị lại)
static var cov_stone := 0.0          # độ dày sỏi đá ở điểm đó
var _cgrid := PackedColorArray()     # màu đỉnh lưới đất
var _shade := PackedByteArray()      # độ che tán từng đỉnh (4 byte / đỉnh, lấy byte đầu)
var _cov_near: Array = []


## Lọc sẵn vật chắn quanh ô 16 m có tâm (gx, gz).
func cover_prep(gx: float, gz: float) -> void:
	var p := Vector2(gx - position.x, gz - position.z)
	_cov_near = _blocked.filter(func(b: Array) -> bool: return p.distance_to(b[0]) < float(b[1]) + 13.0)


## Tại điểm toàn cục: (độ cao, độ dày cỏ, độ che tán, cỏ bãi cát); kèm cov_c, cov_stone. Độ cao < -900 = đất chỗ này chưa dựng.
func cover_at(gx: float, gz: float) -> Color:
	cov_stone = 0.0
	var x := gx - position.x
	var z := gz - position.z
	if _hgrid.is_empty():
		return Color(-999.0, 0, 0, 0)
	if absf(x) >= _hext.x or absf(z) >= _hext.y:
		return Color(-50.0, 0, 0, 0)
	var h := _mesh_height(x, z)
	if h < 0.35 or biome == "snow" or biome == "ice" or _cgrid.is_empty():
		return Color(h, 0, 0, 0)
	for b: Array in _cov_near:
		if Vector2(x, z).distance_to(b[0]) < float(b[1]) - 0.3:
			cov_c = Color(0.5, 0.45, 0.35)
			return Color(h, 0, 0, 0)
	var step := _hext.x * 2.0 / _hn.x
	return cover_mix(h, _cgrid, _shade, _hn.x + 1, clampf((x + _hext.x) / step, 0.0, _hn.x - 0.001), clampf((z + _hext.y) / (_hext.y * 2.0 / _hn.y), 0.0, _hn.y - 0.001), _hgrid, step)


## Chỗ này có cỏ không (toạ độ toàn cục): {h, color} hoặc {}. Cho thú ăn cỏ (scripts/wildlife.gd).
func grass_at(gx: float, gz: float) -> Dictionary:
	cov_stamp += 1
	cover_prep(gx, gz)
	var r := cover_at(gx, gz)
	return {"h": r.r, "color": cov_c} if r.g > 0.35 else {}


## Phần chung của đảo và lục địa: đọc lưới đỉnh (màu, tán, độ cao) ở toạ độ ô (fx, fz), suy ra mọc gì.
static func cover_mix(h: float, cols: PackedColorArray, shade: PackedByteArray, w: int, fx: float, fz: float, hs: PackedFloat32Array, step: float) -> Color:
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var k := j * w + i
	var c := cols[k].lerp(cols[k + 1], u).lerp(cols[k + w].lerp(cols[k + w + 1], u), v)
	cov_c = c
	var slope := maxf(absf(hs[k + 1] - hs[k]), absf(hs[k + w] - hs[k])) / step
	var sh := 0.0
	if shade.size() >= (k + w + 2) * 4:
		sh = lerpf(lerpf(shade[k * 4], shade[(k + 1) * 4], u), lerpf(shade[(k + w) * 4], shade[(k + w + 1) * 4], u), v) / 255.0
	var steep := 1.0 - smoothstep(0.42, 0.66, slope)
	var ground := smoothstep(0.55, 0.92, c.a)          # đất nện: đường, sân
	var g := smoothstep(-0.02, 0.05, c.g - c.r) * smoothstep(0.03, 0.09, c.g - c.b) * steep * ground * smoothstep(1.8, 3.2, h)
	var beach := 0.0
	if c.r > 0.6 and h > 1.5 and h < 7.0:
		beach = smoothstep(1.7, 2.9, h) * (1.0 - g) * steep * ground
	cov_stone = ground * (0.55 * smoothstep(1.9, 0.8, h) + 0.45 * smoothstep(0.22, 0.42, slope) * (1.0 - g * 0.6) + 0.10 * sh)
	return Color(h, g, sh * smoothstep(1.5, 3.0, h), beach)


func _build_terrain() -> void:
	# Lưới theo khung bao của dáng đảo; bước ~5,5 m.
	var ex := 0.0
	var ez := 0.0
	for i in 96:
		var d := Vector2.from_angle(TAU * i / 96.0)
		var e := extent(d)
		ex = maxf(ex, absf(d.x) * e)
		ez = maxf(ez, absf(d.y) * e)
	ex *= 1.18
	ez *= 1.18
	var nx := clampi(int(ex * 2.0 / 5.5), 60, 170)
	var nz := clampi(int(ez * 2.0 / 5.5), 60, 170)
	var w := nx + 1
	var sx := ex * 2.0 / float(nx)
	var sz := ez * 2.0 / float(nz)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize(w * (nz + 1))
	cols.resize(verts.size())
	norms.resize(verts.size())
	var heights := PackedFloat32Array()
	heights.resize(verts.size())
	for j in nz + 1:
		for i in w:
			heights[j * w + i] = height_local(-ex + i * sx, -ez + j * sz)
	for j in nz + 1:
		for i in w:
			var k := j * w + i
			var h := heights[k]
			var x := -ex + i * sx
			var z := -ez + j * sz
			verts[k] = Vector3(x, h, z)
			var hl := heights[k - 1] if i > 0 else h
			var hr := heights[k + 1] if i < nx else h
			var hd := heights[k - w] if j > 0 else h
			var hu := heights[k + w] if j < nz else h
			var nrm := Vector3((hl - hr) / sx, 2.0, (hd - hu) / sz).normalized()
			norms[k] = nrm
			cols[k] = _ground_color(x, z, h, 1.0 - nrm.y)
	_hgrid = heights
	_cgrid = cols
	_hn = Vector2i(nx, nz)
	_hext = Vector2(ex, ez)
	for j in nz:
		for i in nx:
			var a := j * w + i
			var b := a + 1
			var c2 := a + w
			var d2 := c2 + 1
			# Bỏ ô nằm hẳn dưới đáy sâu để nhẹ hơn.
			if heights[a] < -9.5 and heights[b] < -9.5 and heights[c2] < -9.5 and heights[d2] < -9.5:
				continue
			idx.append_array(PackedInt32Array([a, b, d2, a, d2, c2]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	_ground_job = [mi, arr]          # nạp lưới sau khi rải cây (_finish_ground): đỉnh mang thêm độ che tán
	mi.material_override = _terrain_mat()
	# Ở xa chỉ vẽ lưới thô (1/16 số tam giác, dùng chung đỉnh) — bản đồ 16 đảo nên đảo xa rất nhiều.
	var lod_d := bound + 1100.0
	mi.visibility_range_end = lod_d
	add_child(mi)
	# Lưới thô có bộ đỉnh riêng (1/16 số đỉnh), không mang theo cả lưới dày.
	var cidx := PackedInt32Array()
	var st4 := 4
	var cw := nx / st4 + 1
	var cv := PackedVector3Array()
	var cn := PackedVector3Array()
	var cc := PackedColorArray()
	for j in nz / st4 + 1:
		for i in cw:
			var k4 := j * st4 * w + i * st4
			cv.append(verts[k4])
			cn.append(norms[k4])
			cc.append(cols[k4])
			if i == cw - 1 or j == nz / st4:
				continue
			if heights[k4] < -9.5 and heights[k4 + st4] < -9.5 and heights[k4 + st4 * w] < -9.5 and heights[k4 + st4 * w + st4] < -9.5:
				continue
			var a4 := j * cw + i
			cidx.append_array(PackedInt32Array([a4, a4 + 1, a4 + cw + 1, a4, a4 + cw + 1, a4 + cw]))
	var arr2: Array = []
	arr2.resize(Mesh.ARRAY_MAX)
	arr2[Mesh.ARRAY_VERTEX] = cv
	arr2[Mesh.ARRAY_NORMAL] = cn
	arr2[Mesh.ARRAY_COLOR] = cc
	arr2[Mesh.ARRAY_INDEX] = cidx
	var far := MeshInstance3D.new()
	far.name = "TerrainFar"
	_ground_job.append_array([far, arr2, st4])
	far.material_override = mi.material_override
	far.visibility_range_begin = lod_d
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)
	var cs := CollisionShape3D.new()
	# Tự gom mặt va chạm: create_trimesh_shape() để lại trong mesh một cây tam giác vài MB mỗi đảo mà không ai dùng.
	var faces := PackedVector3Array()
	faces.resize(idx.size())
	for k in idx.size():
		faces[k] = verts[idx[k]]
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	cs.shape = shape
	add_child(cs)


## Nạp lưới mặt đất kèm độ che tán của cây vừa rải (đỉnh CUSTOM0.r): dưới cây là lá mục, đất tối hơn.
func _finish_ground(plants: Dictionary) -> void:
	if _ground_job.is_empty():
		return
	var w := _hn.x + 1
	var base := PackedFloat32Array()
	base.resize(w * (_hn.y + 1))
	var shade := VegLod.canopy(plants, base, w, _hext.x * 2.0 / _hn.x, _hext.y * 2.0 / _hn.y, _hext.x, _hext.y)
	_shade = shade
	var arr: Array = _ground_job[1]
	arr[Mesh.ARRAY_CUSTOM0] = shade
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, VegLod.CUSTOM_FMT)
	(_ground_job[0] as MeshInstance3D).mesh = m
	var st: int = _ground_job[4]
	var arr2: Array = _ground_job[3]
	var cw := _hn.x / st + 1
	var sh2 := PackedByteArray()
	sh2.resize((arr2[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4)
	for j in _hn.y / st + 1:
		for i in cw:
			sh2[(j * cw + i) * 4] = shade[(j * st * w + i * st) * 4]
	arr2[Mesh.ARRAY_CUSTOM0] = sh2
	var m2 := ArrayMesh.new()
	m2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2, [], {}, VegLod.CUSTOM_FMT)
	(_ground_job[2] as MeshInstance3D).mesh = m2
	_ground_job = []


static func _terrain_mat() -> ShaderMaterial:
	if _mats.has("terrain"):
		return _mats["terrain"]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/terrain_material.gdshader")
	m.set_shader_parameter("noise_a", _noise_tex(false))
	for k: String in ["sand", "pebble", "grass", "litter", "rock", "mossrock", "scree", "dirt", "snow", "lava"]:
		m.set_shader_parameter(k + "_c", load("res://assets/nature/ground/%s_c.webp" % k))
		m.set_shader_parameter(k + "_n", load("res://assets/nature/ground/%s_n.jpg" % k))
	m.set_shader_parameter("caustic", DiveSite.caustic_tex())
	_mats["terrain"] = m
	return m


func _build_outline() -> void:
	for i in 96:
		var a := TAU * i / 96.0
		var dir := Vector2(cos(a), sin(a))
		# Dò thô 4 m rồi tinh 1 m (96 hướng x đảo dài: dò từng mét tốn lúc nạp).
		var r := extent(dir) * 1.3
		while r > 8.0 and height_local(dir.x * r, dir.y * r) <= 0.25:
			r -= 4.0
		for k in [3.0, 2.0, 1.0]:
			if height_local(dir.x * (r + k), dir.y * (r + k)) > 0.25:
				r += k
				break
		outline.append(Vector2(position.x + dir.x * r, position.z + dir.y * r))


# ---------- Nạp và ghép asset ----------

## Nạp PackedScene của một model (có cache). Model Kenney Pirate / Survival được đổi vật liệu
## sang chất liệu thật ngay lần nạp đầu (đổi trên chính mesh nên mọi bản sao đều dùng chung).
static func scene(path: String) -> PackedScene:
	if not _scene_cache.has(path):
		var ps: PackedScene = load(path)
		_scene_cache[path] = ps
		if ps != null and (path.begins_with(KIT) or path.begins_with(SURVIVAL)):
			var stone := false
			for k: String in ["tower", "castle", "rock", "campfire-pit", "stone", "hole"]:
				if path.get_file().contains(k):
					stone = true
			var n := ps.instantiate()
			_patch_colormap(n, stone)
			n.free()
	return _scene_cache[path]


static func _patch_colormap(n: Node, stone: bool) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh := (n as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			var mt := mesh.surface_get_material(si)
			if mt is BaseMaterial3D and (mt as BaseMaterial3D).albedo_texture != null:
				var tex := (mt as BaseMaterial3D).albedo_texture
				if tex.resource_path.contains("colormap"):
					mesh.surface_set_material(si, _prop_mat(tex, stone))
	for c in n.get_children():
		_patch_colormap(c, stone)


## Nhiễu dùng chung cho các shader chất liệu (ảnh xám và bản pháp tuyến).
static func _noise_tex(normal: bool) -> Texture2D:
	var key := "noise_n" if normal else "noise_a"
	if _mats.has(key):
		return _mats[key]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_octaves = 4
	n.seed = 1234
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	if normal:
		t.as_normal_map = true
		t.bump_strength = 5.0
	_mats[key] = t
	return t


## Vật liệu thật cho đạo cụ Kenney dùng bảng màu "colormap": gỗ, sắt, vải, đồng (stone = màu xám là đá).
static func _prop_mat(atlas: Texture2D, stone: bool) -> ShaderMaterial:
	var key := "prop_%s_%s" % [atlas.resource_path, stone]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/prop_material.gdshader")
	m.set_shader_parameter("atlas", atlas)
	m.set_shader_parameter("noise_a", _noise_tex(false))
	m.set_shader_parameter("noise_n", _noise_tex(true))
	m.set_shader_parameter("stone_mode", 1.0 if stone else 0.0)
	m.set_shader_parameter("scale", 1.6)
	_mats[key] = m
	return m


static func _nature_mat(name: String) -> ShaderMaterial:
	var key := "nat_" + name
	if _mats.has(key):
		return _mats[key]
	var d: Array = NATURE_MATS[name]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/nature_material.gdshader")
	m.set_shader_parameter("kind", int(d[0]))
	m.set_shader_parameter("color_a", d[1])
	m.set_shader_parameter("color_b", d[2])
	m.set_shader_parameter("noise_a", _noise_tex(false))
	m.set_shader_parameter("noise_n", _noise_tex(true))
	if int(d[0]) == 2:
		m.set_shader_parameter("rock_d", load("res://assets/polyhaven/rock_detail.jpg"))
		m.set_shader_parameter("rock_n", load("res://assets/polyhaven/rock_normal.jpg"))
	_mats[key] = m
	return m


## Model của Kenney Pirate Kit (giữ cho code cũ ở world.gd dùng). "chest" trả về rương dựng bằng code.
static func kit(model: String) -> Node3D:
	if model == "chest":
		return chest_node()
	var n: Node3D = scene(KIT + model + ".glb").instantiate()
	return n


## Rương kho báu: thân ván gỗ vát cạnh, nắp vòm, đai sắt, ke góc, quai, khoá đồng. Cỡ ~1,2 x 0,8 x 1,05 m.
static func chest_node() -> Node3D:
	var n := Node3D.new()
	n.name = "Chest"
	n.set_meta("chest", {"w": 1.16, "d": 0.78, "h": 0.58})
	chest_mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _house_cache["chest"]
	n.add_child(mi)
	# Nắp là nút riêng, bản lề ở mép sau miệng rương (scripts/chest_act.gd quay nó).
	var lid := MeshInstance3D.new()
	lid.name = "Lid"
	lid.mesh = _house_cache["chest_lid"]
	lid.position = Vector3(0, 0.58, -0.39)
	n.add_child(lid)
	return n


static func chest_mesh() -> void:
	if _house_cache.has("chest"):
		return
	var b := GeoKit.Batch.new()
	var l := GeoKit.Batch.new()
	var hinge := Transform3D(Basis(), Vector3(0, -0.58, 0.39))      # hình nắp vẽ theo toạ độ rương rồi dời gốc về bản lề
	var wood := _plank_mat("chest_wood", Color(0.50, 0.31, 0.17))
	var iron := GeoKit.flat("iron", Color(0.12, 0.12, 0.13), 0.5, 0.65)
	var gold := GeoKit.flat("chest_gold", Color(0.86, 0.64, 0.26), 0.35, 0.9)
	var W := 1.16
	var D := 0.78
	var H := 0.58
	# Thân rỗng: bốn vách, mỗi vách 3 tấm ván (khe nhỏ), đáy, gờ chân.
	const T := 0.05
	for i in 3:
		var y := 0.06 + (i + 0.5) * (H - 0.06) / 3.0
		var th := (H - 0.06) / 3.0 - 0.012
		for sz: float in [-1.0, 1.0]:
			b.box(wood, Vector3(W, th, T), Transform3D(Basis(), Vector3(0, y, sz * (D - T) * 0.5)), 0.012)
			b.box(wood, Vector3(T, th, D - T * 2.0 + 0.004), Transform3D(Basis(), Vector3(sz * (W - T) * 0.5, y, 0)), 0.012)
	b.box(wood, Vector3(W + 0.06, 0.07, D + 0.06), Transform3D(Basis(), Vector3(0, 0.035, 0)), 0.02)
	# Nắp vòm: nửa trụ dọc trục X ghép từ các thanh ván.
	var R := D * 0.5
	var segs := 9
	for i in segs:
		var a0 := PI * i / segs
		var a1 := PI * (i + 1) / segs
		var am := (a0 + a1) * 0.5
		var pa := Vector3(0, H + sin(a0) * R, cos(a0) * R)
		var pb := Vector3(0, H + sin(a1) * R, cos(a1) * R)
		var nrm := Vector3(0, sin(am), cos(am))
		var xf := Transform3D(Basis(Vector3.RIGHT, nrm, Vector3.RIGHT.cross(nrm)), (pa + pb) * 0.5 - nrm * 0.03)
		l.box(wood, Vector3(W, 0.06, pa.distance_to(pb) + 0.012), hinge * xf, 0.012)
	# Hai đầu nắp (bán nguyệt) ghép từ các nan dọc.
	for sx: float in [-1.0, 1.0]:
		for k in 5:
			var z := -R + (k + 0.5) * (2.0 * R / 5.0)
			var hh := sqrt(maxf(R * R - z * z, 0.0)) - 0.02
			l.box(wood, Vector3(0.05, hh, 2.0 * R / 5.0 - 0.01), hinge * Transform3D(Basis(), Vector3(sx * (W * 0.5 - 0.025), H + hh * 0.5, z)), 0.008)
	# Đai sắt quanh thân và vòng qua nắp
	for bx: float in [-0.42, 0.42]:
		for sz: float in [-1.0, 1.0]:
			b.box(iron, Vector3(0.07, H - 0.02, 0.022), Transform3D(Basis(), Vector3(bx, H * 0.5 + 0.02, sz * (D * 0.5 + 0.006))), 0.006)
		for i in segs:
			var a0 := PI * i / segs
			var a1 := PI * (i + 1) / segs
			var am := (a0 + a1) * 0.5
			var pa := Vector3(bx, H + sin(a0) * (R + 0.012), cos(a0) * (R + 0.012))
			var pb := Vector3(bx, H + sin(a1) * (R + 0.012), cos(a1) * (R + 0.012))
			var nrm := Vector3(0, sin(am), cos(am))
			l.box(iron, Vector3(0.075, 0.025, pa.distance_to(pb) + 0.02), hinge * Transform3D(Basis(Vector3.RIGHT, nrm, Vector3.RIGHT.cross(nrm)), (pa + pb) * 0.5), 0.006)
	# Nẹp mép (khung rỗng): một vòng trên miệng thân, một vòng dưới nắp.
	for part: Array in [[b, -0.0125, Transform3D.IDENTITY], [l, 0.0135, hinge]]:
		for sz: float in [-1.0, 1.0]:
			(part[0] as GeoKit.Batch).box(iron, Vector3(W + 0.03, 0.025, 0.045), (part[2] as Transform3D) * Transform3D(Basis(), Vector3(0, H + float(part[1]), sz * (D * 0.5 - 0.0075))), 0.006)
			(part[0] as GeoKit.Batch).box(iron, Vector3(0.045, 0.025, D - 0.06), (part[2] as Transform3D) * Transform3D(Basis(), Vector3(sz * (W * 0.5 - 0.0075), H + float(part[1]), 0)), 0.006)
	# Ke góc (chữ L ôm ngoài, không choán lòng rương)
	for sx2: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for q: Array in [[0.12, 0.16], [H - 0.09, 0.12]]:
				b.box(iron, Vector3(0.12, q[1], 0.022), Transform3D(Basis(), Vector3(sx2 * (W * 0.5 - 0.045), q[0], sz * (D * 0.5 + 0.006))), 0.006)
				b.box(iron, Vector3(0.022, q[1], 0.12), Transform3D(Basis(), Vector3(sx2 * (W * 0.5 + 0.006), q[0], sz * (D * 0.5 - 0.045))), 0.006)
		# Quai hai bên
		b.cyl(iron, Vector3(sx2 * (W * 0.5 + 0.03), H * 0.62, -0.13), Vector3(sx2 * (W * 0.5 + 0.08), H * 0.5, 0.0), 0.018, 0.018, 5)
		b.cyl(iron, Vector3(sx2 * (W * 0.5 + 0.08), H * 0.5, 0.0), Vector3(sx2 * (W * 0.5 + 0.03), H * 0.62, 0.13), 0.018, 0.018, 5)
	# Khoá đồng phía trước (+Z); lưỡi gà theo nắp
	b.box(gold, Vector3(0.15, 0.15, 0.035), Transform3D(Basis(), Vector3(0, H - 0.105, D * 0.5 + 0.018)), 0.012)
	l.box(gold, Vector3(0.06, 0.13, 0.025), hinge * Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, H + 0.07, D * 0.5 + 0.02)), 0.008)
	b.box(GeoKit.flat("win_dark", Color(0.06, 0.06, 0.08), 0.3), Vector3(0.03, 0.06, 0.01), Transform3D(Basis(), Vector3(0, H - 0.10, D * 0.5 + 0.038)), 0.0)
	_house_cache["chest"] = b.commit()
	_house_cache["chest_lid"] = l.commit()


static func _collect(n: Node, xf: Transform3D, out: Array) -> void:
	if n is Node3D:
		xf = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out.append([(n as MeshInstance3D).mesh, xf])
	for c in n.get_children():
		_collect(c, xf, out)


## Danh sách [Mesh, Transform3D] của một file model (đường dẫn res:// đầy đủ).
static func _pieces(path: String) -> Array:
	if _piece_cache.has(path):
		return _piece_cache[path]
	var out: Array = RockKit.small(path.get_file().get_basename()) if path.begins_with(NATURE) else []
	if not out.is_empty():
		_piece_cache[path] = out
		return out
	var ps: PackedScene = scene(path)
	if ps == null:
		push_warning("Island: thiếu asset " + path)  # no-tr
	else:
		var n := ps.instantiate()
		_collect(n, Transform3D.IDENTITY, out)
		n.free()
	_piece_cache[path] = out
	return out


## Vật liệu bộ village (Quaternius) đổi sang ảnh chụp CC0 (ROADMAP O4b): vôi, đá chân tường,
## gạch, ngói. Viền gỗ / đá viền (ảnh "trim sheet") giữ nguyên. Số mét / 1 đơn vị UV đo trên model.
const VILLAGE_PHOTO := {
	"MI_Plaster": ["plaster", Color(0.98, 0.95, 0.90), 2.2],
	"MI_UnevenBrick": ["stone_old", Color(0.98, 0.96, 0.92), 2.05],
	"MI_Brick": ["brick", Color(1.0, 1.0, 1.0), 2.05],
	"MI_RoundTiles": ["roof_tile", Color(1.1, 1.03, 0.98), 4.1],
}


static func _village_remap(m: Material) -> Material:
	if m == null or not VILLAGE_PHOTO.has(m.resource_name):
		return m
	var e: Array = VILLAGE_PHOTO[m.resource_name]
	var two := m is BaseMaterial3D and (m as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED
	return GeoKit.mat(str(e[0]), e[1], 1.0, float(e[2]), two)


## AG5: bộ gom một bề mặt, cho ra đúng hình như SurfaceTool.append_from rồi commit, nhưng dữ liệu đỉnh của mỗi model chỉ
## đọc một lần rồi giữ ở CPU. append_from đọc ngược từ GPU ở MỖI lần gọi: sáu căn nhà mới của khu chợ mất ~270 ms.
class Parts:
	static var _src := {}      # mã mesh:mặt -> [đỉnh, pháp tuyến, tiếp tuyến, chiều tiếp tuyến, màu, uv, uv2, chỉ số]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector3Array()
	var tw := PackedFloat32Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	var has := {}

	static func source(mesh: Mesh, s: int) -> Array:
		var key := "%d:%d" % [mesh.get_instance_id(), s]
		if not _src.has(key):
			_src[key] = unpack(mesh.surface_get_arrays(s))
		return _src[key]

	static func unpack(a: Array) -> Array:
		var tan := PackedVector3Array()
		var sg := PackedFloat32Array()
		if a[Mesh.ARRAY_TANGENT] != null:
			var raw: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
			var cnt := raw.size() / 4
			tan.resize(cnt)
			sg.resize(cnt)
			for i in cnt:
				tan[i] = Vector3(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2])
				sg[i] = raw[i * 4 + 3]
		return [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], tan, sg, a[Mesh.ARRAY_COLOR], a[Mesh.ARRAY_TEX_UV], a[Mesh.ARRAY_TEX_UV2], a[Mesh.ARRAY_INDEX]]

	## Như BoxMesh cỡ `size`: hộp cỡ 1 đọc một lần (get_mesh_arrays cũng đọc ngược từ GPU), chỉ kéo đỉnh theo cỡ.
	static func box(size: Vector3) -> Array:
		if not _src.has("box"):
			_src["box"] = unpack(BoxMesh.new().get_mesh_arrays())
		var a: Array = (_src["box"] as Array).duplicate()
		a[0] = Transform3D(Basis.from_scale(size), Vector3.ZERO) * (a[0] as PackedVector3Array)
		return a

	func add(a: Array, xf: Transform3D) -> void:
		var from := v.size()
		var src: PackedVector3Array = a[0]
		var turn := Transform3D(xf.basis, Vector3.ZERO)
		v.append_array(xf * src)
		# Mặt nào thiếu một loại dữ liệu mà mặt khác có thì để giá trị mặc định, như SurfaceTool.
		if a[1] != null:
			n.resize(from)
			n.append_array(turn * (a[1] as PackedVector3Array))
			has["n"] = true
		if not (a[2] as PackedVector3Array).is_empty():
			t.resize(from)
			t.append_array(turn * (a[2] as PackedVector3Array))
			while tw.size() < from:
				tw.append(1.0)
			tw.append_array(a[3])
			has["t"] = true
		if a[4] != null:
			while c.size() < from:
				c.append(Color())
			c.append_array(a[4])
			has["c"] = true
		if a[5] != null:
			uv.resize(from)
			uv.append_array(a[5])
			has["uv"] = true
		if a[6] != null:
			uv2.resize(from)
			uv2.append_array(a[6])
			has["uv2"] = true
		if a[7] != null:
			var add_ix: PackedInt32Array = a[7]
			var at := ix.size()
			ix.resize(at + add_ix.size())
			for i in add_ix.size():
				ix[at + i] = add_ix[i] + from

	func commit(mesh: ArrayMesh) -> void:
		var cnt := v.size()
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		if has.has("n"):
			n.resize(cnt)
			arr[Mesh.ARRAY_NORMAL] = n
		if has.has("t"):
			var raw := PackedFloat32Array()
			raw.resize(cnt * 4)
			t.resize(cnt)
			while tw.size() < cnt:
				tw.append(1.0)
			for i in cnt:
				var q := t[i]
				raw[i * 4] = q.x
				raw[i * 4 + 1] = q.y
				raw[i * 4 + 2] = q.z
				raw[i * 4 + 3] = tw[i]
			arr[Mesh.ARRAY_TANGENT] = raw
		if has.has("c"):
			while c.size() < cnt:
				c.append(Color())
			arr[Mesh.ARRAY_COLOR] = c
		if has.has("uv"):
			uv.resize(cnt)
			arr[Mesh.ARRAY_TEX_UV] = uv
		if has.has("uv2"):
			uv2.resize(cnt)
			arr[Mesh.ARRAY_TEX_UV2] = uv2
		if not ix.is_empty():
			arr[Mesh.ARRAY_INDEX] = ix
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


## Gộp một model vào bộ gom theo vật liệu (để cả căn nhà chỉ còn vài draw call).
static func _append(sts: Dictionary, mats: Dictionary, path: String, xf: Transform3D) -> void:
	for e: Array in _pieces(path):
		var mesh: Mesh = e[0]
		for s in mesh.get_surface_count():
			var m: Material = mesh.surface_get_material(s)
			var key := "mat%d" % s
			if m != null and m.resource_name != "":
				key = m.resource_name
				m = _village_remap(m)
				# Model đá của Kenney tô thân bằng "đất" (nâu trơn): coi là đá thật để có vân.
				if key == "dirt" and path.get_file().begins_with("rock_"):
					key = "stone"
				if path.begins_with(NATURE) and NATURE_MATS.has(key):
					m = _nature_mat(key)
					key = "nat_" + key
			if not sts.has(key):
				sts[key] = Parts.new()
				mats[key] = m
			(sts[key] as Parts).add(Parts.source(mesh, s), xf * (e[1] as Transform3D))


static func _append_box(sts: Dictionary, mats: Dictionary, key: String, mat: Material, size: Vector3, xf: Transform3D) -> void:
	if not sts.has(key):
		sts[key] = Parts.new()
		mats[key] = mat
	(sts[key] as Parts).add(Parts.box(size), xf)


static func _commit(sts: Dictionary, mats: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key: String in sts:
		(sts[key] as Parts).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[key])
	return mesh


## Một model gộp thành một mesh duy nhất (dùng cho MultiMesh).
static func _merged(path: String) -> ArrayMesh:
	var scan := RockKit.for_model(path.get_file().get_basename())      # đá, gốc cây: bản quét ảnh
	if scan == null:
		scan = TreeMesh.for_model(path.get_file().get_basename())      # cây, bụi đứng riêng
	if scan != null:
		return scan
	if _merged_cache.has(path):
		return _merged_cache[path]
	if path.get_file().begins_with("crops_"):
		_merged_cache[path] = _crop_mesh("lua" if path.contains("wheat") else "ngo")
		return _merged_cache[path]
	var sts := {}
	var mats := {}
	_append(sts, mats, path, Transform3D.IDENTITY)
	var m := _commit(sts, mats)
	_merged_cache[path] = m
	return m


## Khóm ngô / đám lúa mì (tools/nature/crop.py), cỡ như model Kenney cũ.
static func _crop_mesh(id: String) -> ArrayMesh:
	var m: ArrayMesh = ResourceLoader.load("res://assets/nature/cover/tham_%s_0.res" % id, "", ResourceLoader.CACHE_MODE_IGNORE)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/crop.gdshader")
	mat.set_shader_parameter("tex", load("res://assets/nature/cover/tham_%s.webp" % id))
	m.surface_set_material(0, mat)
	return m


func _mm_add(path: String, lpos: Vector3, yaw: float, s: float) -> void:
	_mm_add_xf(path, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), lpos))


func _mm_add_xf(path: String, xf: Transform3D) -> void:
	if not _mm.has(path):
		_mm[path] = []
	(_mm[path] as Array).append(xf)


## Một tấm rào chạy dọc trục X của model, "xô lệch" theo dốc để chân từng cọc bám mặt đất
## (cọc vẫn đứng thẳng, không nghiêng như khi xoay cả tấm). half_w = nửa chiều dài tấm (m).
func _mm_add_slope(path: String, lpos: Vector3, yaw: float, s: float, half_w: float, sink := 0.2) -> void:
	var b := Basis(Vector3.UP, yaw)
	var t := b.x
	var h0 := height_local(lpos.x - t.x * half_w, lpos.z - t.z * half_w)
	var h1 := height_local(lpos.x + t.x * half_w, lpos.z + t.z * half_w)
	var slope := (h1 - h0) / (2.0 * half_w)
	var bx := (t + Vector3.UP * slope) * s
	var xf := Transform3D(Basis(bx, Vector3.UP * s, b.z * s), Vector3(lpos.x, (h0 + h1) * 0.5 - sink, lpos.z))
	_mm_add_xf(path, xf)


const TREE_CELL := 110.0


## Loài và bán kính thân (va chạm) của cây sẽ đứng ở điểm cục bộ này.
func _tree_r(model: String, x: float, z: float, h: float, s: float) -> float:
	return VegLod.trunk_r(VegLod.pick(VegLod.kind_of(model), position.x + x, position.z + z, h), s)


func _flush_multimeshes() -> void:
	for path: String in _mm:
		var xfs: Array = _mm[path]
		var base := path.get_file().get_basename()
		# Cỏ, hoa, nấm lẻ của Kenney: thảm thực vật quanh máy quay (grass_field.gd) mọc thay.
		if base.begins_with("grass") or base.begins_with("flower") or base.begins_with("mushroom") or base.begins_with("plant_flat"):
			continue
		var kind := VegLod.kind_of(base)
		if kind < 0:
			var stony := RockKit.MAP.has(base)
			var mesh := RockKit.mesh(RockKit.MAP[base], "lava" if biome == "volcano" else "") if stony else _merged(path)
			if mesh.get_surface_count() == 0:
				continue
			if not stony:
				_add_multimesh(mesh, xfs, Vector3.ZERO, 0.0, radius + 2600.0, true)
				continue
			# Đá chia ô: mức chi tiết tự động của Godot tính theo khoảng cách tới từng ô.
			var by_cell := {}
			for xf0: Transform3D in xfs:
				# Tảng to trên sườn: hạ thêm cho phía chân dốc khỏi hở đáy.
				if base.begins_with("rock_large") or base.begins_with("rock_tall"):
					xf0.origin.y -= minf(_slope_at(xf0.origin.x, xf0.origin.z) * xf0.basis.y.length() * 0.22, 0.7)
				var rc := Vector2i(floori(xf0.origin.x / TREE_CELL), floori(xf0.origin.z / TREE_CELL))
				if not by_cell.has(rc):
					by_cell[rc] = []
				(by_cell[rc] as Array).append(xf0)
			for rc2: Vector2i in by_cell:
				_add_multimesh(mesh, by_cell[rc2], Vector3((rc2.x + 0.5) * TREE_CELL, 0, (rc2.y + 0.5) * TREE_CELL), 0.0, radius + (500.0 if base.begins_with("rock_small") else 2600.0), true)
			continue
		for xf: Transform3D in xfs:
			var sp := VegLod.pick(kind, position.x + xf.origin.x, position.z + xf.origin.z, xf.origin.y)
			if not _plants.has(sp):
				_plants[sp] = []
			VegLod.put_xf(_plants[sp], sp, xf)
	_mm.clear()
	_finish_ground(_plants)
	# Chia theo ô để tầm nhìn tính theo từng cụm, không phải theo cả đảo.
	for sp2: int in _plants:
		var all: Array = _plants[sp2]
		var cells := {}
		for i in range(0, all.size(), VegLod.N_FLOAT):
			var c := Vector2i(floori(float(all[i + 3]) / TREE_CELL), floori(float(all[i + 11]) / TREE_CELL))
			if not cells.has(c):
				cells[c] = []
			(cells[c] as Array).append_array(all.slice(i, i + VegLod.N_FLOAT))
		var bush: bool = VegLod.SP[sp2].has("bush")
		for c2: Vector2i in cells:
			var mid := Vector3((c2.x + 0.5) * TREE_CELL, 0.0, (c2.y + 0.5) * TREE_CELL)
			var buf := PackedFloat32Array(cells[c2])
			for i2 in range(0, buf.size(), VegLod.N_FLOAT):
				buf[i2 + 3] -= mid.x
				buf[i2 + 11] -= mid.z
			VegLod.add(self, mid, sp2, buf, radius + (500.0 if bush else 2900.0))
	_plants.clear()


func _add_multimesh(mesh: Mesh, xfs: Array, origin: Vector3, from: float, to: float, shadows: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		var xf: Transform3D = xfs[i]
		mm.set_instance_transform(i, Transform3D(xf.basis, xf.origin - origin))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = origin
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Collision cho cây, đá, nhà… được thêm thẳng vào PhysicsServer3D (một body tĩnh riêng của đảo),
## nên hàng nghìn vật cản không tốn node nào. Tia đạn pháo vẫn nhận "collider" là chính đảo này.
func _prop_body_rid() -> RID:
	if _prop_body.is_valid():
		return _prop_body
	_prop_body = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(_prop_body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(_prop_body, get_world_3d().space)
	PhysicsServer3D.body_set_collision_layer(_prop_body, 1)
	PhysicsServer3D.body_set_collision_mask(_prop_body, 0)
	PhysicsServer3D.body_set_state(_prop_body, PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
	PhysicsServer3D.body_attach_object_instance_id(_prop_body, get_instance_id())
	return _prop_body


func _add_shape(shape: Shape3D, xf: Transform3D) -> void:
	_note_obstacle(shape, xf)
	_record_occ(shape, xf)
	if not is_inside_tree():
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = xf
		add_child(cs)
		_last_shape = cs
		return
	_shapes.append(shape)
	PhysicsServer3D.body_add_shape(_prop_body_rid(), shape.get_rid(), xf)
	_last_shape = PhysicsServer3D.body_get_shape_count(_prop_body) - 1


## AM2: ghi một căn nhà dân vừa dựng (ngay sau _collide_box của thân nhà).
func _note_home(at: Vector3, yaw: float, W: int, D: int, floors: int, brick: bool, variant: int, city: bool) -> Dictionary:
	var h := {"id": "%s:%d:%d" % [str(def.get("id", "")), int(roundf(at.x)), int(roundf(at.z))], "at": at, "yaw": yaw, "W": W, "D": D,
		"floors": floors, "brick": brick, "variant": variant, "city": city, "col": _last_shape, "core": []}
	homes.append(h)
	return h


## AM2: bật / tắt khối va chạm đặc của một căn (tắt khi đã có tường thật với lỗ cửa).
func home_solid(h: Dictionary, on: bool) -> void:
	if h["col"] is int:
		PhysicsServer3D.body_set_shape_disabled(_prop_body, int(h["col"]), not on)
	elif is_instance_valid(h["col"]):
		(h["col"] as CollisionShape3D).set_deferred("disabled", not on)


func _flush_bare_homes() -> void:
	if not _bare_homes.is_empty():
		HouseShell.put_cores(self, _bare_homes, Vector3.ZERO, house_view + bound)
		_bare_homes = []


## Ghi dấu chân (hình chữ nhật trên mặt phẳng XZ) của một collision để công trình sau không đè lên.
func _record_occ(shape: Shape3D, xf: Transform3D) -> void:
	var hx := 0.0
	var hz := 0.0
	var cx := 0.0
	var cz := 0.0
	if shape is BoxShape3D:
		var sz := (shape as BoxShape3D).size
		hx = sz.x * 0.5
		hz = sz.z * 0.5
		# Hộp nghiêng (dốc, mái): chiều dài trên mặt đất ngắn lại theo độ nghiêng.
		var bz := xf.basis.z.normalized()
		hz *= maxf(Vector2(bz.x, bz.z).length(), 0.05)
	elif shape is CylinderShape3D:
		hx = (shape as CylinderShape3D).radius
		hz = hx
	elif shape is ConvexPolygonShape3D:
		var lo := Vector2(1e9, 1e9)
		var hi := Vector2(-1e9, -1e9)
		for v: Vector3 in (shape as ConvexPolygonShape3D).points:
			lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.z))
			hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.z))
		hx = (hi.x - lo.x) * 0.5
		hz = (hi.y - lo.y) * 0.5
		cx = (hi.x + lo.x) * 0.5
		cz = (hi.y + lo.y) * 0.5
	else:
		return
	var ax := Vector2(xf.basis.x.x, xf.basis.x.z)
	ax = ax.normalized() if ax.length() > 0.01 else Vector2.RIGHT
	var c3 := xf * Vector3(cx, 0, cz)
	_occ.append([Vector2(c3.x, c3.z), ax, hx, hz])


## Khoảnh đất tròn (cục bộ) có trống không: không đè collision, bụi rậm, rương, NPC, đường chính, công trình thêm.
func is_free(p: Vector2, r: float) -> bool:
	for o: Array in _occ:
		var d: Vector2 = p - (o[0] as Vector2)
		var ax: Vector2 = o[1]
		var lx := absf(d.dot(ax)) - float(o[2])
		var lz := absf(d.dot(Vector2(-ax.y, ax.x))) - float(o[3])
		var ex := maxf(lx, 0.0)
		var ez := maxf(lz, 0.0)
		if ex * ex + ez * ez < r * r:
			return false
	for bsh: Dictionary in bushes:
		var bp: Vector3 = bsh["pos"]
		if p.distance_to(Vector2(bp.x - position.x, bp.z - position.z)) < float(bsh["radius"]) + r:
			return false
	for ch: Dictionary in chests:
		if is_instance_valid(ch["node"]):
			var cn: Node3D = ch["node"]
			if p.distance_to(Vector2(cn.position.x, cn.position.z)) < r + 1.5:
				return false
	for n: Node in npcs:
		if is_instance_valid(n):
			var np: Vector3 = (n as Node3D).position
			if p.distance_to(Vector2(np.x, np.z)) < r + 1.2:
				return false
	for rd: Array in _roads:
		if _seg_dist(p, rd[0], rd[1]) < r + 3.0:
			return false
	for bs: Array in built_spots:
		if p.distance_to(bs[0]) < r + float(bs[1]):
			return false
	return true


## Điểm (toàn cục) có nằm trên công trình thêm không (xóm chài, phế tích, hải đăng...).
func is_built(gx: float, gz: float, margin := 2.0) -> bool:
	var p := Vector2(gx - position.x, gz - position.z)
	for bs: Array in built_spots:
		if p.distance_to(bs[0]) < float(bs[1]) + margin:
			return true
	return false


func _exit_tree() -> void:
	if _prop_body.is_valid():
		PhysicsServer3D.free_rid(_prop_body)
		_prop_body = RID()


## AG5: việc dựng một cụm nhà chia thành nhiều bước chạy lần lượt (đảo lớn rải mỗi bước một khung, scripts/big_isle.gd).
## Bước nào trả về mảng thì đó là các phần tiếp của chính nó, chạy ngay sau nó. Hàm này chạy hết một mạch.
static func run_steps(steps: Array) -> void:
	for st: Callable in steps:
		var more: Variant = st.call()
		if more is Array:
			run_steps(more)


## Bắt đầu một vật mới: mọi khối va chạm thêm sau đây thuộc về nó (chỉ để kiểm xuyên nhau).
func tag(nm: String) -> void:
	_tag_n += 1
	_tag = "%s#%d" % [nm, _tag_n]


func _collide_cyl(lpos: Vector3, r: float, h: float) -> void:
	var key := "%.2f_%.2f" % [r, h]
	if not _cyl_cache.has(key):
		var cyl := CylinderShape3D.new()
		cyl.radius = r
		cyl.height = h
		_cyl_cache[key] = cyl
	_add_shape(_cyl_cache[key], Transform3D(Basis(), lpos + Vector3(0, h * 0.5, 0)))


func _collide_box(lpos: Vector3, size: Vector3, yaw: float) -> void:
	var bs := BoxShape3D.new()
	bs.size = size
	_add_shape(bs, Transform3D(Basis(Vector3.UP, yaw), lpos))


## Đặt một model riêng lẻ (đạo cụ lớn, ít). path = res:// đầy đủ.
func _place(path: String, lpos: Vector3, yaw: float, s: float, collide_r := 0.0, collide_h := 0.0) -> Node3D:
	tag(path.get_file().get_basename())
	if path.begins_with(NATURE):
		var mi := MeshInstance3D.new()
		mi.mesh = _merged(path)
		mi.position = lpos
		mi.rotation.y = yaw
		mi.scale = Vector3.ONE * s
		add_child(mi)
		if collide_r > 0.0:
			_collide_cyl(lpos, collide_r, collide_h)
		return mi
	var ps: PackedScene = scene(path)
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	n.position = lpos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	add_child(n)
	if collide_r > 0.0:
		_collide_cyl(lpos, collide_r, collide_h)
	return n


func _add_prop(model: String, lpos: Vector3, yaw: float, s: float, collide_r := 0.0, collide_h := 0.0) -> Node3D:
	return _place(KIT + model + ".glb", lpos, yaw, s, collide_r, collide_h)


static func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var key := c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		_mats[key] = m
	return _mats[key]


## Vật liệu có texture lấy từ bộ village (gỗ, đá), phủ kiểu triplanar.
static func _tex_mat(key: String, tex: String, tint: Color, scale: float) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.9
	var t: Texture2D = load(VILLAGE + tex)
	if t != null:
		m.albedo_texture = t
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
	_mats[key] = m
	return m


static func _plank_mat(key: String, tint: Color) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load("res://assets/polyhaven/deck_detail.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/polyhaven/deck_normal.jpg")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.42
	m.roughness = 0.88
	_mats[key] = m
	return m


static func _wood_mat() -> StandardMaterial3D:
	return _plank_mat("wood", Color(0.52, 0.38, 0.24))


func _box(lpos: Vector3, size: Vector3, yaw: float, mat: Variant, solid := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(mat) if mat is Color else (mat as Material)
	mi.position = lpos
	mi.rotation.y = yaw
	add_child(mi)
	if solid:
		_collide_box(lpos, size, yaw)
	return mi


# ---------- Nhà (ghép từ Medieval Village MegaKit) ----------

## Dựng một căn nhà W x D mét (bội số 2), mái dốc dọc trục Z, mặt tiền có cửa ở +Z. Gốc toạ độ ở tâm nền.
static func house_mesh(W: int, D: int, floors: int, brick_ground: bool, variant: int, hollow := false) -> ArrayMesh:
	var key := "%d_%d_%d_%s_%d" % [W, D, floors, brick_ground, variant]
	var ck := key + ("_rong" if hollow else "")      # hollow: bỏ cánh cửa, cánh cửa sổ, khối tối (HouseShell.put_cores lo)
	if _house_cache.has(ck):
		return _house_cache[ck]
	var sts := {}
	var mats := {}
	var V := VILLAGE
	for q: Array in HouseShell.plan(W, D, floors, brick_ground, variant):
		var brick := brick_ground and int(q[0]) == 0
		var xf := HouseShell.seg_xf(W, D, q)
		var kind: String = q[3]
		_append(sts, mats, V + ("Wall_UnevenBrick_" if brick else "Wall_Plaster_") + kind + ".gltf", xf)
		if kind == "Door_Flat":
			_append(sts, mats, V + ("DoorFrame_Flat_Brick" if brick else "DoorFrame_Flat_WoodDark") + ".gltf", xf)
			if not hollow:
				_append(sts, mats, V + (HouseShell.front_door(variant, false) if q[5] == "truoc" else "Door_1_Flat") + ".gltf", xf * Transform3D(Basis(), HouseShell.DOOR_AT))
		elif kind.begins_with("Window"):
			_append(sts, mats, HouseShell.window_part(false) if hollow and q[5] != "" else V + kind + "1.gltf", xf)
			if q[4]:
				_append(sts, mats, V + "WindowShutters_" + kind.trim_prefix("Window_") + "_Open.gltf", xf)
	for f in floors:
		for cx: float in [-1.0, 1.0]:
			for cz: float in [-1.0, 1.0]:
				_append(sts, mats, V + "Corner_Exterior_Wood.gltf", Transform3D(Basis(), Vector3(cx * W * 0.5, f * 3.0, cz * D * 0.5)))
	var top := floors * 3.0
	_append(sts, mats, V + "Roof_RoundTiles_%dx%d.gltf" % [W, D], Transform3D(Basis(), Vector3(0, top, 0)))
	_append(sts, mats, V + "Roof_Front_Brick%d.gltf" % W, Transform3D(Basis(), Vector3(0, top, D * 0.5)))
	_append(sts, mats, V + "Roof_Front_Brick%d.gltf" % W, Transform3D(Basis(Vector3.UP, PI), Vector3(0, top, -D * 0.5)))
	if variant % 3 != 1:
		_append(sts, mats, V + "Prop_Chimney.gltf", Transform3D(Basis(), Vector3(W * 0.24, top + W * 0.18, -D * 0.2)))
	# Khối tối bên trong (để nhìn qua cửa sổ không thấy xuyên nhà).
	if not hollow:
		_append_box(sts, mats, "inside", _mat(Color(0.05, 0.04, 0.04), 1.0),
			Vector3(W - 0.7, top - 0.1, D - 0.7), Transform3D(Basis(), Vector3(0, top * 0.5, 0)))
	var mesh := _commit(sts, mats)
	# Chi tiết dựng bằng code (I6): móng đá vát cạnh + gờ, bậc cửa, mái che cửa, bồn hoa dưới cửa sổ.
	var b := GeoKit.Batch.new()
	var stone := Settlement.m_stone()
	var dark := Settlement.m_dark()
	b.box(stone, Vector3(W + 0.7, 2.4, D + 0.7), Transform3D(Basis(), Vector3(0, -1.15, 0)), 0.12)
	b.box(stone, Vector3(W + 0.86, 0.14, D + 0.86), Transform3D(Basis(), Vector3(0, 0.0, 0)), 0.05)
	var nd: int = W / 2
	var door_x := -nd + 1.0 + 2.0 * (nd / 2)
	b.box(stone, Vector3(1.5, 0.22, 0.75), Transform3D(Basis(), Vector3(door_x, -0.06, D * 0.5 + 0.72)), 0.05)
	b.box(stone, Vector3(1.8, 0.2, 0.55), Transform3D(Basis(), Vector3(door_x, -0.26, D * 0.5 + 1.25)), 0.05)
	var hood_y := 2.75
	var hood := Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(door_x, hood_y, D * 0.5 + 0.5))
	b.box(GeoKit.mat("roof_tile"), Vector3(1.8, 0.08, 0.95), hood, 0.02)
	b.box(dark, Vector3(1.9, 0.12, 0.12), Transform3D(Basis(), Vector3(door_x, hood_y - 0.17, D * 0.5 + 0.93)), 0.02)
	for sx: float in [-0.75, 0.75]:
		b.beam(dark, Vector3(door_x + sx, hood_y - 0.75, D * 0.5 + 0.08), Vector3(door_x + sx, hood_y - 0.12, D * 0.5 + 0.85), 0.08, 0.1)
	var r2 := RandomNumberGenerator.new()
	r2.seed = hash(key + "_box")
	var flowers := ["flower_redA", "flower_yellowA", "flower_purpleA", "flower_redB"]
	for f2 in floors:
		for i in nd:
			var off := -nd + 1.0 + 2.0 * i
			if (f2 == 0 and i == nd / 2) or r2.randf() < 0.55:
				continue
			var y2 := f2 * 3.0 + 0.92
			b.box(dark, Vector3(1.15, 0.24, 0.26), Transform3D(Basis(), Vector3(off, y2, D * 0.5 + 0.28)), 0.03)
			b.box(Island._mat(Color(0.20, 0.14, 0.09), 1.0), Vector3(1.05, 0.04, 0.2), Transform3D(Basis(), Vector3(off, y2 + 0.11, D * 0.5 + 0.28)), 0.0)
			for k in 3:
				b.model(NATURE + flowers[(i + k + f2) % flowers.size()] + ".glb", Transform3D(Basis(Vector3.UP, r2.randf() * TAU).scaled(Vector3.ONE * 1.3), Vector3(off - 0.35 + k * 0.35, y2 + 0.1, D * 0.5 + 0.28)))
	b.commit(mesh)
	_house_cache[ck] = mesh
	return mesh


## Tháp đá 4 x 4 m cao 4 tầng, mái chóp ngói. Cửa ở +Z.
static func fort_tower_mesh() -> ArrayMesh:
	if _house_cache.has("fort"):
		return _house_cache["fort"]
	var sts := {}
	var mats := {}
	var V := VILLAGE
	for f in 4:
		var y := f * 3.0
		for side in 4:
			for i in 2:
				var off := -1.0 + 2.0 * i
				var xf: Transform3D
				match side:
					0:
						xf = Transform3D(Basis(), Vector3(off, y, 2.0))
					1:
						xf = Transform3D(Basis(Vector3.UP, PI), Vector3(-off, y, -2.0))
					2:
						xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(2.0, y, -off))
					_:
						xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-2.0, y, off))
				var kind := "Straight"
				if f == 0 and side == 0 and i == 1:
					kind = "Door_Round"
				elif f >= 1 and i == (f + side) % 2:
					kind = "Window_Thin_Round"
				_append(sts, mats, V + "Wall_UnevenBrick_" + kind + ".gltf", xf)
				if kind == "Door_Round":
					_append(sts, mats, V + "DoorFrame_Round_Brick.gltf", xf)
					_append(sts, mats, V + "Door_1_Round.gltf", xf * Transform3D(Basis(), Vector3(-0.51, 0.0, -0.08)))
				elif kind == "Window_Thin_Round":
					_append(sts, mats, V + "Window_Thin_Round1.gltf", xf)
		for cx: float in [-1.0, 1.0]:
			for cz: float in [-1.0, 1.0]:
				_append(sts, mats, V + "Corner_Exterior_Wood.gltf", Transform3D(Basis(), Vector3(cx * 2.0, y, cz * 2.0)))
	_append(sts, mats, V + "Roof_Tower_RoundTiles.gltf", Transform3D(Basis(), Vector3(0, 12.0, 0)))
	_append_box(sts, mats, "foundation", Settlement.m_stone(),
		Vector3(4.8, 3.0, 4.8), Transform3D(Basis(), Vector3(0, -1.45, 0)))
	_append_box(sts, mats, "inside", _mat(Color(0.05, 0.04, 0.04), 1.0), Vector3(3.3, 11.9, 3.3), Transform3D(Basis(), Vector3(0, 6.0, 0)))
	var mesh := _commit(sts, mats)
	_house_cache["fort"] = mesh
	return mesh


## Đặt nhà tại vị trí cục bộ l2, mặt tiền quay về hướng yaw. Trả về false nếu đất quá dốc / quá sát nước.
static var _ladder_meshes := {}


## Đảo tuyết: rừng thông và đá phủ tuyết. Mặt băng phẳng để trống.
func _scatter_snow() -> void:
	var n_pine := 0
	var stones: Array[Transform3D] = []
	var min_h := ICE_Y + 0.8 if biome == "ice" else 2.0
	for t in int(radius * 14.0):
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * rim(a) * 0.92
		var x := cos(a) * r
		var z := sin(a) * r
		var h := height_local(x, z)
		var p2 := Vector2(x, z)
		if h < min_h or _is_blocked(p2) or _slope_at(x, z) > 0.45:
			continue
		var s := _rng.randf_range(0.8, 1.5)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s)
		if n_pine < int(radius * 1.5) and _forest.get_noise_2d(x, z) > -0.15 and clear_at(p2, 0.6):
			tag("cay")
			n_pine += 1
			var sp := VegLod.pick(VegLod.TREE, position.x + x, position.z + z, h, true)
			if not _plants.has(sp):
				_plants[sp] = []
			VegLod.put_xf(_plants[sp], sp, Transform3D(basis.scaled(Vector3.ONE * 3.6), Vector3(x, h - 0.15, z)), 1.0, 0.0)
			_collide_cyl(Vector3(x, h - 0.2, z), 0.3, 3.0)
		elif stones.size() < int(radius * 0.2) and _rng.randf() < 0.08 and clear_at(p2, 1.0):
			tag("da")
			stones.append(Transform3D(basis.scaled(Vector3.ONE * 2.1), Vector3(x, h - 0.15, z)))
			_collide_cyl(Vector3(x, h - 0.3, z), 0.75, 1.2)
			holds.append([position + Vector3(x, h - 0.3, z), 1.4, 1.8, false])
	var stone := RockKit.mesh("da_lon_b", "snow")
	for set_v: Array in [[stone, stones]]:
		var list: Array[Transform3D] = set_v[1]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = set_v[0]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = bound + 1400.0
		add_child(mi)


## Thang gỗ dựa tường: hai thanh dọc + bậc, cao tới mép mái.
func _house_ladder(at: Vector2, yaw: float, base_y: float, top: float) -> void:
	var tall := top - 0.3
	var foot := minf(height_local(at.x, at.y), base_y)
	var h := base_y - foot + tall
	var key := snappedf(h, 0.25)
	if not _ladder_meshes.has(key):
		var st := SurfaceTool.new()
		var rail := BoxMesh.new()
		rail.size = Vector3(0.07, key, 0.07)
		var rung := BoxMesh.new()
		rung.size = Vector3(0.06, 0.05, 0.62)
		for z: float in [-0.3, 0.3]:
			st.append_from(rail, 0, Transform3D(Basis(), Vector3(0, key * 0.5, z)))
		var y := 0.3
		while y < key - 0.1:
			st.append_from(rung, 0, Transform3D(Basis(), Vector3(0, y, 0)))
			y += 0.32
		var m := st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.50, 0.35, 0.20)
		mat.roughness = 0.95
		m.surface_set_material(0, mat)
		_ladder_meshes[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _ladder_meshes[key]
	mi.position = Vector3(at.x, foot, at.y)
	mi.rotation.y = yaw
	mi.visibility_range_end = 260.0
	add_child(mi)
	holds.append([position + Vector3(at.x, foot, at.y), 0.75, h + 0.6, true])


func _house(l2: Vector2, yaw: float, W: int, D: int, floors: int, brick_ground: bool, variant: int) -> bool:
	tag("house")
	var fz := Vector2(sin(yaw), cos(yaw))
	var fx := Vector2(cos(yaw), -sin(yaw))
	var lo := 999.0
	var hi := -999.0
	for cx: float in [-0.5, 0.0, 0.5]:
		for cz: float in [-0.5, 0.0, 0.5]:
			var q := l2 + fx * (W * cx) + fz * (D * cz)
			var h := height_local(q.x, q.y)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	if lo < 1.3 or hi - lo > 1.9:
		return false
	# Mỗi căn một MeshInstance dùng chung mesh đã cache (không nhân bản dữ liệu đỉnh).
	var mi := MeshInstance3D.new()
	mi.mesh = house_mesh(W, D, floors, brick_ground, variant, true)
	mi.position = Vector3(l2.x, hi + 0.05, l2.y)
	mi.rotation.y = yaw
	mi.visibility_range_end = house_view
	add_child(mi)
	var top := floors * 3.0
	_collide_box(Vector3(l2.x, hi + (top - 1.5) * 0.5, l2.y), Vector3(W + 0.3, top + 1.5, D + 0.3), yaw)
	if _bare_homes.is_empty():
		_flush_bare_homes.call_deferred()
	_bare_homes.append(_note_home(mi.position, yaw, W, D, floors, brick_ground, variant, false))
	_home_steps(_bare_homes[-1])
	# Một phần số nhà dựng thang bên hông: muốn lên mái phải đi thang, tường trơn không leo được.
	if HouseShell.ladder(variant, false):
		_house_ladder(l2 + fx * (W * 0.5 + 0.2) + fz * HouseShell.ladder_z(D), yaw, hi, top)
	# Mái: lăng trụ tam giác dọc theo Z cục bộ (đầu hồi ở hai đầu Z), đứng / chạy được trên mái.
	var rh := 0.57 * W + 1.45
	var hw := W * 0.5 + 0.7
	var hd := D * 0.5 + 0.3
	var pts := PackedVector3Array([
		Vector3(-hw, top - 0.45, -hd), Vector3(hw, top - 0.45, -hd), Vector3(0, top + rh, -hd),
		Vector3(-hw, top - 0.45, hd), Vector3(hw, top - 0.45, hd), Vector3(0, top + rh, hd),
	])
	var roof := ConvexPolygonShape3D.new()
	roof.points = pts
	_add_shape(roof, Transform3D(Basis(Vector3.UP, yaw), Vector3(l2.x, hi + 0.05, l2.y)))
	return true


## AM2: bậc đá trước cửa chính, cửa sau của một căn (đất trước cửa thấp hơn sàn): [[biến đổi trong khung nhà, cỡ]].
func _step_boxes(h: Dictionary) -> Array:
	var out: Array = []
	for q: Array in HouseShell.plan(h["W"], h["D"], h["floors"], h["brick"], h["variant"], h["city"]):
		if not q[5] in ["truoc", "sau"]:
			continue
		var fixed: bool = q[5] == "truoc" and not h["city"]      # house_mesh đã có sẵn hai bậc
		var st := HouseShell.steps(self, h["at"], h["yaw"], HouseShell.seg_xf(h["W"], h["D"], q), 1.52 if fixed else 0.43, -0.16 if fixed else 0.07)
		out.append_array(st["boxes"])
		h["foot_" + str(q[5])] = Vector2(st["z"], st["y"])
	return out


func _home_steps(h: Dictionary) -> void:
	var boxes := _step_boxes(h)
	if boxes.is_empty():
		return
	var b := GeoKit.Batch.new(h["at"])
	for sb: Array in boxes:
		b.box(Settlement.m_stone(), sb[1], Transform3D(Basis(Vector3.UP, float(h["yaw"])), h["at"]) * (sb[0] as Transform3D), 0.03)
	b.flush(self, "HomeSteps", 160.0, false)


# ---------- Căn cứ của người chơi ----------

## Dựng (lại) căn cứ theo cấp công trình. Mọi thứ nằm dưới một nút "Home" để thay được.
func build_home() -> void:
	var old := get_node_or_null("Home")
	if old != null:
		remove_child(old)
		old.queue_free()
	var root := StaticBody3D.new()
	root.name = "Home"
	root.collision_layer = 1
	root.collision_mask = 0
	add_child(root)
	var out := home_out
	var side := Vector2(-out.y, out.x)
	var c := home_center
	# Bàn sổ sách, cờ, thùng hàng: có ngay từ đầu.
	home_desk = Vector3(position.x + c.x, height_local(c.x, c.y), position.z + c.y)
	_home_prop(root, "flag-pirate-high", c - side * 2.6, 0.0, 1.8)
	_home_prop(root, "crate", c + Vector2(0.0, 0.0), 0.4, 0.9)
	_home_prop(root, "barrel", c + side * 1.3 + out * 0.5, 0.0, 0.75)
	_home_prop(root, "crate-bottles", c - side * 1.1 - out * 0.7, 1.9, 0.75)
	# [công trình, lệch ra biển, lệch ngang, rộng, sâu, tầng gạch, biến thể]
	for lot: Array in [["quan", -15.0, 0.0, 6, 8, true, 2], ["xuong", -2.0, 14.0, 4, 8, true, 5], ["lo", -2.0, -14.0, 4, 6, true, 9]]:
		var id := str(lot[0])
		var lv := Home.level(id)
		var at: Vector2 = c + out * float(lot[1]) + side * float(lot[2])
		var face := (c - at).normalized()
		if lv == 0:
			# Nền đất đã đánh dấu: chờ xây.
			_home_prop(root, "crate", at, 0.7, 1.0)
			continue
		var w := int(lot[3])
		var d := int(lot[4])
		var floors := 2 if lv >= 3 else 1
		var mi := MeshInstance3D.new()
		mi.mesh = house_mesh(w, d, floors, bool(lot[5]), int(lot[6]))
		mi.position = Vector3(at.x, height_local(at.x, at.y) + 0.05, at.y)
		mi.rotation.y = atan2(face.x, face.y)
		mi.visibility_range_end = 1800.0
		root.add_child(mi)
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(w + 0.3, floors * 3.0 + 1.5, d + 0.3)
		col.shape = box
		col.position = mi.position + Vector3(0, floors * 1.5 - 0.75, 0)
		col.rotation.y = mi.rotation.y
		root.add_child(col)
		# Đồ bày trước cửa nhiều dần theo cấp.
		var front := at + face * (d * 0.5 + 1.4)
		var across := Vector2(-face.y, face.x)
		for k in lv:
			var spot := front + across * (k - (lv - 1) * 0.5) * 1.7
			match id:
				"quan":
					_home_prop(root, "barrel", spot, k * 1.1, 0.75)
				"xuong":
					_home_prop(root, "structure-platform-small" if k == 0 else "crate", spot, 0.2 * k, 0.8)
				"lo":
					_home_prop(root, "cannon", spot, atan2(face.x, face.y), 1.0)
	# Bến hạm đội: sàn gỗ vươn ra biển, dài thêm theo cấp.
	var ben := Home.level("ben")
	if ben > 0:
		var shore := _find_shore(out, false)
		var from := shore - 10.0
		var to := shore + 14.0 + ben * 10.0
		var yaw := atan2(out.x, out.y)
		var mid := out * ((from + to) * 0.5)
		var deck := MeshInstance3D.new()
		var plank := BoxMesh.new()
		plank.size = Vector3(4.0, 0.35, to - from)
		deck.mesh = plank
		deck.material_override = _wood_mat()
		deck.position = Vector3(mid.x, PIER_Y - 0.2, mid.y)
		deck.rotation.y = yaw
		root.add_child(deck)
		var dc := CollisionShape3D.new()
		var db := BoxShape3D.new()
		db.size = plank.size
		dc.shape = db
		dc.position = deck.position
		dc.rotation.y = yaw
		root.add_child(dc)
		var k2 := from + 4.0
		while k2 <= to:
			for sx: float in [-1.0, 1.0]:
				var pp := out * k2 + side * (1.8 * sx)
				var post := MeshInstance3D.new()
				var pm := BoxMesh.new()
				pm.size = Vector3(0.4, 9.0, 0.4)
				post.mesh = pm
				post.material_override = _wood_mat()
				post.position = Vector3(pp.x, PIER_Y - 4.6, pp.y)
				root.add_child(post)
			k2 += 7.0
		for k3 in ben:
			_home_prop(root, "barrel", out * (from + 8.0 + k3 * 6.0) + side * 1.2, 0.0, 0.75, PIER_Y)


func _home_prop(root: Node3D, model: String, l2: Vector2, yaw: float, s: float, y := -999.0) -> void:
	var n := kit(model)
	n.position = Vector3(l2.x, height_local(l2.x, l2.y) if y < -900.0 else y, l2.y)
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	root.add_child(n)


# ---------- Cây, đá, cỏ ----------

## Vách đá quét ảnh áp vào các sườn dốc, đá tảng bờ biển ở chỗ bờ dốc. Bộ số ngẫu nhiên riêng, tránh nhà, đường, vật đã đặt.
func _scatter_cliffs() -> void:
	if _main or biome == "reef" or biome == "ice":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(def.get("id", name)) + "_cliffs")
	var kind := "snow" if biome == "snow" else ("lava" if biome == "volcano" else "")
	var hf := func(x: float, z: float) -> float: return height_local(x, z)
	var want := clampi(int(radius * 0.09), 4, 26)
	var shore := clampi(int(radius * 0.05), 3, 14)
	var sets := {}
	var put: Array = []            # [tâm, bán kính] vách đã đặt
	tag("vach")
	for t in int(radius * 14.0):
		if want <= 0 and shore <= 0:
			break
		var a := rng.randf() * TAU
		var p := Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * rim(a)
		var r1 := rng.randf()
		var r2 := rng.randf()
		var h := height_local(p.x, p.y)
		if shore > 0 and h > -0.3 and h < 0.9 and _slope_at(p.x, p.y) > 0.16:
			var id := "da_bo_b" if r1 < 0.6 else "da_bo_a"
			var rr := 2.6 if id == "da_bo_b" else 5.4
			if _is_blocked(p, rr + 4.0) or not clear_at(p, rr) or put.any(func(e: Array) -> bool: return p.distance_to(e[0]) < rr + float(e[1])):
				continue
			var n := Vector3(height_local(p.x - 2.0, p.y) - height_local(p.x + 2.0, p.y), 4.0, height_local(p.x, p.y - 2.0) - height_local(p.x, p.y + 2.0)).normalized()
			var b := Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, r2 * TAU)
			var at := Vector3(p.x, h - 0.22, p.y)
			var k := lerpf(0.8, 1.25, r2)
			_cliff_put(sets, id, Transform3D(b, at), Vector3.ONE * k)
			var foot := CylinderShape3D.new()        # khối thô cho thú, dân, xuồng tìm bãi tránh ra
			foot.radius = rr * 0.9 * k
			foot.height = 1.5
			_note_obstacle(foot, Transform3D(Basis(), at + Vector3(0, 0.6, 0)))
			put.append([p, rr])
			shore -= 1
			continue
		if want <= 0 or h < 1.5:
			continue
		var c := RockKit.fit_cliff(hf, p, r1, r2)
		if c.is_empty():
			continue
		var sz: Vector3 = c["size"]
		var side: Vector2 = c["side"]
		var bad := false
		for i in 5:
			var q := p + side * sz.x * 0.25 * (i - 2)
			if _is_blocked(q, sz.z * 0.5 + 3.0) or not clear_at(q, sz.z * 0.5 + 0.5):
				bad = true
				break
			for rd: Array in _roads:
				if _seg_dist(q, rd[0], rd[1]) < sz.z * 0.5 + 6.0:
					bad = true
			for e: Array in put:
				if q.distance_to(e[0]) < sz.z * 0.4 + float(e[1]) * 0.75:
					bad = true
		if bad:
			continue
		put.append([p, sz.x * 0.5])
		want -= 1
		var yaw: float = c["yaw"]
		var at2: Vector3 = c["at"]
		_cliff_put(sets, c["id"], Transform3D(Basis(Vector3.UP, yaw), at2), c["k"])
		var box := BoxShape3D.new()
		box.size = Vector3(sz.x * 0.92, sz.y, sz.z * 0.8)
		_note_obstacle(box, Transform3D(Basis(Vector3.UP, yaw), at2 + Vector3(0, sz.y * 0.5, 0)))
		for hd: Array in RockKit.cliff_holds(c):
			hd[0] = position + (hd[0] as Vector3)
			holds.append(hd)
	for key: String in sets:
		for e2: Array in sets[key]:
			_add_multimesh(RockKit.mesh(key, kind), [e2[0]], (e2[0] as Transform3D).origin, 0.0, radius + 2600.0, true)


func _cliff_put(sets: Dictionary, id: String, xf: Transform3D, k: Vector3) -> void:
	if not sets.has(id):
		sets[id] = []
	(sets[id] as Array).append([Transform3D(xf.basis * Basis.from_scale(k), xf.origin)])
	_add_shape(RockKit.cliff_shape(id, k), xf)


func _scatter_props() -> void:
	_scatter_cliffs()
	if biome == "snow" or biome == "ice":
		_scatter_snow()
		return
	var palms := ["tree_palmDetailedTall", "tree_palmTall", "tree_palmBend", "tree_palmDetailedTall"]
	var rocks := ["rock_largeA", "rock_largeB", "rock_largeC", "rock_largeD", "rock_largeE", "rock_largeF", "rock_tallA", "rock_tallB", "rock_tallC", "rock_tallD"]
	var trees := ["tree_default", "tree_oak", "tree_detailed", "tree_fat", "tree_default_dark", "tree_oak_dark", "tree_detailed_dark", "tree_tall", "tree_thin", "tree_plateau"]
	var shrubs := ["plant_bush", "plant_bushDetailed", "plant_bushLarge", "plant_bushSmall", "plant_bushTriangle"]
	var tufts := ["grass_large", "grass", "grass_leafsLarge", "plant_flatTall", "plant_flatShort"]
	var flowers := ["flower_redA", "flower_yellowA", "flower_purpleA", "flower_redB", "flower_yellowB", "flower_purpleB"]
	var extras := ["stump_old", "stump_round", "log", "log_stack", "mushroom_redGroup", "mushroom_tanGroup", "rock_smallA", "rock_smallB"]
	# Mật độ theo kiểu đảo: núi lửa trơ trụi, rạn đá gần như không cây, phế tích là rừng rậm.
	var k_tree := 1.0
	var k_palm := 1.0
	var k_try := 1.0
	match biome:
		"volcano":
			k_tree = 0.06
			k_palm = 0.3
			k_try = 0.45
		"reef":
			k_tree = 0.0
			k_palm = 0.5
			k_try = 0.5
		"ruins":
			k_tree = 1.8
			k_try = 1.35
	var cap_palm := int(radius * 0.85 * k_palm)     # đảo thuôn, đất rộng hơn đảo tròn cũ
	var cap_tree := int(radius * 1.9 * k_tree)
	var cap_rock := int(radius * 0.27)
	var n_palm := 0
	var n_tree := 0
	var n_rock := 0
	var tries := int(radius * 26.0 * k_try)
	for t in tries:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * rim(a) * 0.95
		var x := cos(a) * r
		var z := sin(a) * r
		var h := height_local(x, z)
		if h < 0.6:
			continue
		if biome == "volcano" and h > 10.0 and _rng.randf() < 0.92:
			continue
		var p2 := Vector2(x, z)
		if _is_blocked(p2):
			continue
		if _main and mainland.road_at(position.x + x, position.z + z).x < Mainland.ROAD_W + 3.0:
			continue
		var slope := _slope_at(x, z)
		var roll := _rng.randf()
		var yaw := _rng.randf() * TAU
		var wood := _forest.get_noise_2d(x, z)
		if roll < 0.14:
			# Cọ ở dải bờ biển
			if h > 1.3 and h < 9.0 and slope < 0.45 and n_palm < cap_palm:
				var s := _rng.randf_range(5.0, 7.5)
				var pm: String = palms[_rng.randi() % palms.size()]
				var trunk := _tree_r(pm, x, z, h - 0.12, s)
				if clear_at(p2, maxf(0.35, trunk)):
					_mm_add(NATURE + pm + ".glb", Vector3(x, h - 0.12, z), yaw, s)
					tag("cay")
					_collide_cyl(Vector3(x, h, z), trunk, 3.0)
					n_palm += 1
		elif roll < 0.42:
			# Cây rừng mọc thành mảng phía trong
			if h > 4.6 and slope < 0.5 and wood > -0.1 and n_tree < cap_tree:
				var s2 := _rng.randf_range(4.2, 6.8) * (1.0 + maxf(wood, 0.0) * 0.5)
				var tm: String = trees[_rng.randi() % trees.size()]
				var tr2 := _tree_r(tm, x, z, h - 0.1, s2)
				if clear_at(p2, maxf(0.45, tr2)):
					_mm_add(NATURE + tm + ".glb", Vector3(x, h - 0.1, z), yaw, s2)
					tag("cay")
					_collide_cyl(Vector3(x, h, z), tr2, 3.0)
					n_tree += 1
		elif roll < 0.47:
			if n_rock < cap_rock and (h < 2.2 or slope > 0.12 or h > 12.0):
				var s3 := _rng.randf_range(2.6, 6.5)
				var m: String = rocks[_rng.randi() % rocks.size()]
				var rr := (0.33 if m.begins_with("rock_tall") else 0.42) * s3
				if clear_at(p2, snappedf(rr, 0.25)):
					_mm_add(NATURE + m + ".glb", Vector3(x, h - 0.2, z), yaw, s3)
					tag("da")
					_collide_cyl(Vector3(x, h - 0.3, z), snappedf(rr, 0.25), snappedf((0.75 if m.begins_with("rock_tall") else 0.3) * s3 + 0.3, 0.5))
					holds.append([position + Vector3(x, h - 0.3, z), rr + 0.7, (0.75 if m.begins_with("rock_tall") else 0.3) * s3 + 0.8, false])
					n_rock += 1
		elif roll < 0.60:
			if h > 3.2 and slope < 0.6:
				_mm_add(NATURE + shrubs[_rng.randi() % shrubs.size()] + ".glb", Vector3(x, h - 0.05, z), yaw, _rng.randf_range(2.6, 4.2))
		elif roll < 0.90:
			if h > 3.0 and slope < 0.7:
				var tuft: String = tufts[_rng.randi() % tufts.size()]
				var ts := _rng.randf_range(2.2, 3.6)
				# Cỏ khối của Kenney đã có thảm cỏ quanh camera thay thế; giữ lại cây lá bẹt.
				if tuft.begins_with("plant"):
					_mm_add(NATURE + tuft + ".glb", Vector3(x, h - 0.02, z), yaw, ts)
		elif roll < 0.97:
			if h > 3.2 and slope < 0.5:
				_mm_add(NATURE + flowers[_rng.randi() % flowers.size()] + ".glb", Vector3(x, h - 0.02, z), yaw, _rng.randf_range(2.4, 3.4))
		else:
			if h > 3.5 and slope < 0.4 and wood > -0.2:
				_mm_add(NATURE + extras[_rng.randi() % extras.size()] + ".glb", Vector3(x, h - 0.03, z), yaw, _rng.randf_range(2.6, 3.8))
	_scatter_clumps(trees, shrubs, palms, k_tree, k_palm)


## Lượt rải thêm (O4g, 15/12): cây rừng mọc thành cụm kèm bụi dưới tán, cọ mọc nhóm 2–3 cây dọc bờ, cho đảo
## nhìn từ biển bớt cảnh "từng cây lẻ". Dùng bộ số ngẫu nhiên riêng và chạy sau lượt chính nên không xê dịch
## rương, trại, đồ vật đã rải. Cây xa vẽ bằng model thô sẵn có (TREE_NEAR), nên chủ yếu tốn ở tầm gần.
func _scatter_clumps(trees: Array, shrubs: Array, palms: Array, k_tree: float, k_palm: float) -> void:
	if _main:
		return   # lục địa có lớp cây riêng (mainland.gd); điểm thị trấn / ruộng muối / vườn nho không rải thêm
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(def.get("id", name)) + "_clumps")
	var placed: Array[Vector2] = []
	var tries := int(radius * 8.0)
	var want_forest := int(radius * 0.28 * k_tree)
	var want_palm := int(radius * 0.14 * k_palm)
	var n_forest := 0
	var n_palm := 0
	for t in tries:
		if n_forest >= want_forest and n_palm >= want_palm:
			break
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * rim(a) * 0.92
		var c := Vector2(cos(a) * r, sin(a) * r)
		var h := height_local(c.x, c.y)
		var wood := _forest.get_noise_2d(c.x, c.y)
		var forest := n_forest < want_forest and h > 5.0 and wood > -0.05
		var shore := not forest and n_palm < want_palm and h > 1.4 and h < 6.0
		if not (forest or shore) or _slope_at(c.x, c.y) > 0.45:
			continue
		var count := rng.randi_range(4, 7) if forest else rng.randi_range(2, 3)
		var spread := 9.0 if forest else 4.5
		for i in count:
			var q := c + Vector2.from_angle(rng.randf() * TAU) * (0.0 if i == 0 else rng.randf_range(2.6, spread))
			var qh := height_local(q.x, q.y)
			if _is_blocked(q, 1.0) or _slope_at(q.x, q.y) > 0.5 or not clear_at(q, 0.45):
				continue
			var crowded := false
			for o: Vector2 in placed:
				if o.distance_squared_to(q) < 6.0:
					crowded = true
					break
			if crowded:
				continue
			if forest and qh > 4.6:
				var s := rng.randf_range(4.4, 7.2) * (1.0 + maxf(wood, 0.0) * 0.5)
				var tm: String = trees[rng.randi() % trees.size()]
				var trunk := _tree_r(tm, q.x, q.y, qh - 0.1, s)
				if not clear_at(q, trunk):
					continue
				_mm_add(NATURE + tm + ".glb", Vector3(q.x, qh - 0.1, q.y), rng.randf() * TAU, s)
				tag("cay")
				_collide_cyl(Vector3(q.x, qh, q.y), trunk, 3.0)
				placed.append(q)
				# Bụi thấp dưới tán, không va chạm.
				if rng.randf() < 0.6:
					var b := q + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.6, 3.2)
					_mm_add(NATURE + shrubs[rng.randi() % shrubs.size()] + ".glb", Vector3(b.x, height_local(b.x, b.y) - 0.05, b.y), rng.randf() * TAU, rng.randf_range(2.8, 4.4))
			elif shore and qh > 1.3 and qh < 9.0:
				_mm_add(NATURE + palms[rng.randi() % palms.size()] + ".glb", Vector3(q.x, qh - 0.12, q.y), rng.randf() * TAU, rng.randf_range(4.8, 7.6))
				tag("cay")
				_collide_cyl(Vector3(q.x, qh, q.y), 0.3, 3.0)
				placed.append(q)
		if forest:
			n_forest += 1
		else:
			n_palm += 1


## Một bụi rậm ẩn nấp: cụm bụi cao ngang ngực, không collision; ghi vào `bushes`.
func _hide_bush(l2: Vector2, r: float) -> void:
	tag("hide_bush")
	var h := height_local(l2.x, l2.y)
	if h < 1.0:
		return
	bushes.append({"pos": Vector3(position.x + l2.x, h, position.z + l2.y), "radius": r})
	_blocked.append([l2, r + 0.5])
	var count := int(4.0 + r * 2.5)
	# Đảo tuyết: bụi khô trụi lá phủ tuyết (AH16) thay cho bụi xanh, cùng chỗ cùng cỡ nên vẫn nấp được.
	var snowy := biome == "snow" or biome == "ice"
	var dry: Array = []
	for i in count:
		var a := TAU * i / float(count) + _rng.randf() * 0.6
		var d := (0.0 if i == 0 else _rng.randf_range(0.35, 0.9) * r)
		var q := l2 + Vector2(cos(a), sin(a)) * d
		var s := _rng.randf_range(4.2, 5.4)
		var m := "plant_bushDetailed" if i % 3 != 2 else "plant_bushLarge"
		if m == "plant_bushLarge":
			s *= 1.5
		var at := Vector3(q.x, height_local(q.x, q.y) - 0.1, q.y)
		var yaw := _rng.randf() * TAU
		if snowy:
			dry.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * (s / 4.8 if m == "plant_bushDetailed" else s / 6.4)), at))
		else:
			_mm_add(NATURE + m + ".glb", at, yaw, s)
	if snowy:
		_add_multimesh(NorthKit.dry_bush(), dry, Vector3.ZERO, 0.0, 380.0, true)


# ---------- Cảng ----------

func _add_npc(l2: Vector2, outfit: String, display: String, role: String, lines: Array) -> void:
	if not spawn_npcs:
		return
	var n := Node3D.new()
	n.set_script(NPCScript)
	add_child(n)
	n.position = Vector3(l2.x, height_local(l2.x, l2.y), l2.y)
	n.call("setup", outfit, display, role, lines)
	npcs.append(n)


func _lamp(l2: Vector2) -> void:
	l2 = free_spot(l2, 0.25)      # không cắm cột đèn vào vách nhà / đồ vật
	tag("lamp")
	if _town_batch != null:
		var sb := Settlement.new()
		sb.isl = self
		sb.lamp(_town_batch, l2, -999.0, _rng_free_yaw(l2))
		return
	var g := _lp(l2)
	_box(g + Vector3(0, 1.5, 0), Vector3(0.16, 3.0, 0.16), 0.0, _wood_mat(), false)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.34, 0.42, 0.34)
	mi.mesh = bm
	if not _mats.has("lamp"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.85, 0.5)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.78, 0.4)
		m.emission_energy_multiplier = 1.6
		_mats["lamp"] = m
	mi.material_override = _mats["lamp"]
	mi.position = g + Vector3(0, 3.15, 0)
	add_child(mi)
	_collide_cyl(g, 0.15, 3.0)


## Hướng tay đèn (không dùng _rng để khỏi xê dịch thứ tự ngẫu nhiên): quay về phía tâm thị trấn.
func _rng_free_yaw(l2: Vector2) -> float:
	var v := (town_center - l2).normalized()
	return atan2(-v.y, v.x)


func _stall(l2: Vector2, yaw: float, goods: String) -> void:
	tag("stall")
	var g := _lp(l2)
	_place(SURVIVAL + "structure-canvas.glb", g, yaw, 5.0)
	_collide_box(g + Vector3(0, 0.6, 0), Vector3(2.4, 1.2, 1.2), yaw)
	_place(SURVIVAL + "workbench.glb", g, yaw, 4.2)
	var fx := Vector3(cos(yaw), 0, -sin(yaw))
	_place(NATURE + goods + ".glb", g + fx * 0.9 + Vector3(0, 0.02, 0.5), yaw, 3.0)
	_place(KIT + "crate.glb", g - fx * 1.7, yaw + 0.3, 0.9)


func _fence_line(a: Vector2, b: Vector2) -> void:
	tag("fence_line")
	var d := b - a
	var n := int(d.length() / 2.06)
	var dir := d.normalized()
	var yaw := atan2(-dir.y, dir.x)
	for i in n:
		var q := a + dir * (1.03 + i * 2.06)
		_mm_add_slope(VILLAGE + "Prop_WoodenFence_Single.gltf", _lp(q), yaw, 1.0, 1.03, 0.05)
	if n > 0:
		var mid := (a + b) * 0.5
		_collide_box(_lp(mid, 0.45), Vector3(n * 2.06, 0.9, 0.15), yaw)


func _build_port() -> void:
	var out := port_dir
	var side := Vector2(-out.y, out.x)
	var yaw_out := atan2(out.x, out.y)     # yaw sao cho +Z cục bộ trỏ ra biển
	_town_batch = GeoKit.Batch.new(Vector3(town_center.x, 0.0, town_center.y))

	# Cầu tàu: collision một khối; phần nhìn (ván, dầm, cọc tròn, giằng) gộp vào mesh thị trấn.
	var p0 := shore_r - 16.0
	var p1 := shore_r + 42.0
	var mid := out * ((p0 + p1) * 0.5)
	tag("cau_tau")
	_collide_box(Vector3(mid.x, PIER_Y - 0.2, mid.y), Vector3(5.0, 0.4, p1 - p0), yaw_out)
	var sb := Settlement.new()
	sb.isl = self
	sb.rng.seed = int(def["seed"]) + 5
	sb.pier(_town_batch, out * p0, out, p1 - p0, 5.0, PIER_Y, 8.0, false, false)
	var pe := out * (p1 - 2.0)
	pier_end = Vector3(position.x + pe.x, PIER_Y, position.z + pe.y)
	var mo := out * (p1 + 10.0)
	var ship_yaw := atan2(side.x, side.y) + PI   # mũi tàu (-Z) song song với bờ
	mooring = Transform3D(Basis(Vector3.UP, ship_yaw), Vector3(position.x + mo.x, 0.0, position.z + mo.y))
	for i in 5:
		var q := out * (p0 + 14.0 + i * 6.5) + side * (1.6 if i % 2 == 0 else -1.6)
		var m := ["barrel", "crate", "crate-bottles", "barrel", "crate"][i] as String
		_add_prop(m, Vector3(q.x, PIER_Y, q.y), _rng.randf() * TAU, 0.9, 0.6, 1.2)

	var tc := town_center
	# Đường lát đá từ chân cầu tàu qua quảng trường tới quán rượu.
	_road_strip([out * (shore_r - 12.0), tc + out * 8.0, tc - out * 22.0], 4.2)

	# Lô đất: [dọc (ra biển +), ngang, rộng, sâu, tầng, tầng trệt gạch, biến thể, hướng mặt tiền]
	# hướng: 0 = quay vào trục đường (theo dấu của "ngang"), 1 = quay ra biển.
	var lots := [
		[-36.0, 0.0, 6, 8, 2, true, 0, 1],      # quán rượu cuối đường
		[26.0, 15.0, 4, 8, 1, true, 1, 0],      # xưởng tàu sát bờ
		[26.0, -15.0, 4, 8, 1, true, 2, 0],     # kho hàng
		[10.0, 13.0, 6, 6, 2, false, 3, 0],
		[10.0, -13.0, 4, 6, 1, false, 4, 0],
		[-8.0, 14.0, 4, 6, 1, false, 5, 0],
		[-8.0, -14.0, 6, 8, 2, true, 6, 0],
		[-24.0, 14.0, 4, 4, 1, false, 7, 0],
		[-24.0, -14.0, 4, 6, 2, false, 8, 0],
		[4.0, 30.0, 4, 6, 1, false, 9, 0],
		[4.0, -30.0, 4, 4, 1, false, 10, 0],
		[-14.0, 31.0, 4, 4, 1, true, 11, 0],
		[-14.0, -31.0, 4, 6, 1, false, 12, 0],
		[-38.0, 20.0, 4, 6, 1, false, 13, 1],
	]
	var built := 0
	var tavern_door := tc - out * 30.0
	for lot: Array in lots:
		var hp2: Vector2 = tc + out * float(lot[0]) + side * float(lot[1])
		var face := out
		if int(lot[7]) == 0:
			face = -side * signf(float(lot[1]))
		var yaw := atan2(face.x, face.y)
		if _house(hp2, yaw, int(lot[2]), int(lot[3]), int(lot[4]), bool(lot[5]), int(lot[6])):
			built += 1
			if float(lot[0]) == -36.0 or int(lot[6]) in [1, 2]:
				homes.pop_back()      # quán rượu, xưởng tàu, kho hàng: không phải nhà dân
			if float(lot[0]) == -36.0:
				tavern_door = hp2 + face * (float(lot[3]) * 0.5 + 1.6)
	houses_built = built
	_plaza(tc, 12.5)
	for lot2: Array in lots:
		var lt: float = float(lot2[1])
		if lt == 0.0 or int(lot2[7]) != 0:
			continue
		var hp3: Vector2 = tc + out * float(lot2[0]) + side * lt
		var face2 := -side * signf(lt)
		var door := hp3 + face2 * (float(lot2[2]) * 0.5 + 0.4)
		var road := tc + out * float(lot2[0]) + side * (signf(lt) * 1.8)
		if height_local(door.x, door.y) > 1.3:
			_road_strip([door, road], 2.0)

	# Quảng trường: cột cờ, đèn, chợ nhỏ, xe kéo.
	var fl := tc + out * 2.0
	_add_prop("flag-high", _lp(fl), yaw_out, 2.2, 0.25, 6.0)
	for sx: float in [-1.0, 1.0]:
		_lamp(tc + out * 14.0 + side * (4.0 * sx))
		_lamp(tc - out * 16.0 + side * (4.0 * sx))
		_lamp(out * (shore_r - 13.0) + side * (3.4 * sx))
	_stall(tc + out * 0.5 + side * 6.5, yaw_out - PI * 0.5, "crop_pumpkin")
	_stall(tc - out * 5.0 - side * 6.5, yaw_out + PI * 0.5, "pot_large")
	_stall(tc + out * 6.0 - side * 6.5, yaw_out + PI * 0.5, "crops_cornStageD")
	var wg := tc - out * 12.0 + side * 6.0
	_place(VILLAGE + "Prop_Wagon.gltf", _lp(wg), yaw_out + 0.5, 1.0)
	tag("xe")
	_collide_box(_lp(wg, 0.7), Vector3(2.0, 1.4, 3.6), yaw_out + 0.5)
	for i in 8:
		var a := _rng.randf() * TAU
		var q2 := free_spot(tc + Vector2(cos(a), sin(a)) * _rng.randf_range(5.5, 9.0), 0.65)
		var m2 := ["barrel", "crate", "crate-bottles", "barrel", "crate", "chest", "barrel", "crate"][i] as String
		if m2 == "crate" and i % 2 == 0:
			_place(VILLAGE + "Prop_Crate.gltf", _lp(q2), _rng.randf() * TAU, 0.9, 0.6, 1.0)
		elif m2 == "chest":
			var cn := chest_node()
			cn.position = _lp(q2)
			cn.rotation.y = _rng.randf() * TAU
			add_child(cn)
			tag("ruong")
			_collide_cyl(_lp(q2), 0.6, 1.2)
		else:
			_add_prop(m2, _lp(q2), _rng.randf() * TAU, 0.95, 0.6, 1.2)
	# Hàng rào sau dãy nhà
	_fence_line(tc + out * 2.0 + side * 40.0, tc - out * 26.0 + side * 40.0)
	_fence_line(tc + out * 2.0 - side * 40.0, tc - out * 26.0 - side * 40.0)

	# Xưởng đóng tàu: xuồng đang đóng dở + gỗ + pháo cạnh chân cầu tàu.
	var yard := out * (shore_r - 20.0) + side * 9.0
	_add_prop("boat-row-large", _lp(yard, 0.3), yaw_out + 0.4, 1.8)
	_place(NATURE + "log_stackLarge.glb", _lp(free_spot(yard + side * 4.0 - out * 2.0, 1.6)), yaw_out, 4.0, 1.2, 1.2)
	_add_prop("cannon-mobile", _lp(out * (shore_r - 17.0) - side * 7.0), yaw_out, 1.0, 0.8, 1.2)
	_add_prop("cannon-mobile", _lp(out * (shore_r - 17.0) - side * 11.0), yaw_out, 1.0, 0.8, 1.2)

	# Tháp đá canh cảng (ghép từ bộ village) trên mỏm đất cạnh bờ.
	var tw := tc + side * 50.0 + out * 22.0
	var fort := MeshInstance3D.new()
	fort.name = "Lighthouse"
	fort.mesh = fort_tower_mesh()
	fort.position = _lp(tw, 0.1)
	fort.rotation.y = atan2(-side.x, -side.y)
	fort.visibility_range_end = 2500.0
	add_child(fort)
	tag("thap_cang")
	_collide_box(_lp(tw, 6.0), Vector3(4.4, 14.0, 4.4), fort.rotation.y)

	# Bụi rậm ở rìa thị trấn (chỗ ẩn nấp).
	for ang: float in [0.6, 1.5, 2.4, -0.6, -1.5, -2.4]:
		var dirb := (-out).rotated(ang)
		_hide_bush(tc + dirb * (TOWN_R * 0.72), _rng.randf_range(1.8, 2.6))

	var port_name := str(def["port"])
	_add_npc(out * (shore_r - 20.0) + side * 5.0, "shipwright", "Thợ đóng tàu", "shipwright", [
		tr("Chào thuyền trưởng. Xưởng %s đóng tàu tốt nhất vùng này.") % tr(port_name),
		"Muốn mua tàu mới, đổi tàu hay sửa vỏ thì cứ nói.",
	])
	_add_npc(tavern_door + side * 1.5, "tavern", "Chủ quán rượu", "tavern", [
		"Rượu rum thì có, tin đồn cũng có.",
		str(def.get("rumor", "Nghe nói mấy đảo hoang phía xa có rương kho báu, nhưng hải tặc dựng trại canh cả rồi.")),
	])
	_add_npc(tc + side * 44.0 + out * 20.0, "guard", "Lính gác cảng", "guard", [
		"Cờ đen ngoài khơi là hải tặc. Chúng nổ súng trước, hỏi sau.",
		"Tàu buôn treo cờ xanh thì hiền, nhưng bắn chúng nó thì đừng mong ai thương.",
	])
	_add_npc(tc + out * 9.0 - side * 3.0, "sailor", "Thuỷ thủ già", "sailor", [
		"Giữ buồm nửa chừng khi vào bờ, kẻo mắc cạn.",
		"Xoay ngang mạn rồi hãy bắn. Pháo nằm ở hai bên sườn, không phải ở mũi.",
	])
	var folk := [
		[tc + out * 1.5 + side * 4.2, "Bà bán rau", ["Bí đỏ mới hái sáng nay đấy, thuyền trưởng.", "Dạo này tàu buôn ít ghé, chắc sợ hải tặc."]],
		[tc - out * 5.0 - side * 4.2, "Thợ gốm", ["Vò này đựng nước ngọt đi biển cả tháng không hỏng."]],
		[tc - out * 13.0 + side * 2.5, "Phu khuân vác", ["Hàng về thì có việc, hàng không về thì ngồi chơi.", "Trên đồi có cái tháp canh, leo lên nhìn được cả vùng biển."]],
		[tc + out * 16.0 - side * 2.0, "Ngư dân", ["Cá đi theo dòng nước ấm. Hải tặc thì đi theo tàu buôn."]],
		[tc - out * 24.0 - side * 3.0, "Cô hầu rượu", ["Mấy gã trong quán kháo nhau về trại hải tặc trên đảo hoang.", "Chúng canh rương kỹ lắm. Lẻn vào từ bụi rậm thì may ra."]],
	]
	for fk: Array in folk:
		_add_npc(fk[0], "villager", str(fk[1]), "villager", fk[2])


## Bến cảng dọc cạnh dài (23/12): hai phố song song bờ nối dài từ thị trấn cũ ra hai đầu, nhà quay mặt vào
## phố, đường lát đá chạy ven nước có kè đá, cọc buộc tàu và đèn. Chạy sau Settlement nên né công trình đã có.
const STREET_FRONT := 8.0       # phố trước, tính từ tâm thị trấn ra biển (m)
const STREET_BACK := -24.0      # phố sau

func _build_streets() -> void:
	run_steps(_street_steps())


func _street_steps() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(def["seed"]) * 13 + 7
	var lots: Array = []
	return [_street_lots.bind(lots, rng), _flush_city.bind(lots), _street_shore.bind(rng)]


## Hai cánh phố: chọn lô, va chạm nhà, đường, đèn (hình nhà gộp ở _flush_city).
func _street_lots(lots: Array, rng: RandomNumberGenerator) -> void:
	var out := port_dir
	var side := Vector2(-out.y, out.x)
	var tc := town_center
	var P := func(a: float, b: float) -> Vector2: return tc + out * a + side * b
	var rows := [[STREET_FRONT, -1.0], [STREET_BACK, -1.0], [STREET_BACK, 1.0]]   # [phố, phía nhà]
	for sg: float in [-1.0, 1.0]:
		var b := 58.0
		while b <= quay_half - 4.0:
			for row: Array in rows:
				var street: float = row[0]
				var s: float = row[1]
				var W: int = [4, 4, 6][rng.randi() % 3]
				var D: int = [6, 6, 8][rng.randi() % 3]
				# Lô lệch nhau, thỉnh thoảng bỏ trống làm sân / vườn cho phố khỏi đều tăm tắp.
				var gap := rng.randf() < 0.16
				var hp: Vector2 = P.call(street + s * (D * 0.5 + rng.randf_range(2.6, 4.4)), b * sg + rng.randf_range(-2.2, 2.2))
				if not is_free(hp, maxf(W, D) * 0.55):
					continue
				if gap:
					if rng.randf() < 0.6:
						_add_prop(["barrel", "crate", "crate-bottles"][rng.randi() % 3], _lp(hp), rng.randf() * TAU, 0.9, 0.6, 1.2)
					else:
						_mm_add(NATURE + "tree_oak.glb", _lp(hp, -0.1), rng.randf() * TAU, rng.randf_range(4.0, 5.5))
						tag("cay")
						_collide_cyl(_lp(hp), 0.4, 3.0)
					built_spots.append([hp, 2.0])
					continue
				var face := -out * s
				if _lamp_within(hp, Vector2(W, D).length() * 0.5):      # không xây nhà trùm lên cột đèn đã cắm
					continue
				if _merge_house(lots, hp, atan2(face.x, face.y) + rng.randf_range(-0.07, 0.07), W, D, 1 + rng.randi() % 2, rng.randf() < 0.4, rng.randi() % 2):     # ít biến thể: dựng mesh mẫu tốn lúc nạp
					built_spots.append([hp, maxf(W, D) * 0.6])
					_blocked.append([hp, maxf(W, D) * 0.75 + 1.0])
			b += 13.0
		for street2: float in [STREET_FRONT, STREET_BACK]:
			_road_strip([P.call(street2, 34.0 * sg), P.call(street2, quay_half * sg)], 3.6)
		_road_strip([P.call(STREET_BACK, quay_half * sg), P.call(STREET_FRONT, quay_half * sg)], 3.0)
		var lb := 66.0
		while lb < quay_half:
			var lp: Vector2 = P.call(STREET_FRONT + 2.6, lb * sg)
			if (is_free(lp - out * 0.2, 0.2) or height_local(lp.x, lp.y) > 1.3) and clear_at(lp, 0.2):
				_lamp(lp)
			lb += 39.0


## Người đi lại trên hai cánh phố, đường ven bến, kè đá.
func _street_shore(rng: RandomNumberGenerator) -> void:
	var out := port_dir
	var side := Vector2(-out.y, out.x)
	var tc := town_center
	var P := func(a: float, b: float) -> Vector2: return tc + out * a + side * b
	# Người đi lại trên hai cánh phố mới, không thì dãy nhà dài mà vắng tanh. Tối đa 4 người một đảo cho nhẹ máy.
	var strollers := [
		["sailor", "Phu khuân vác", ["Bến dài ra, hàng nhiều hơn, lưng cũng mỏi hơn."]],
		["villager", "Ngư dân", ["Phố mới này hồi trước toàn bãi phơi lưới."]],
		["villager", "Bà bán rau", ["Đi bộ từ đầu bến tới cuối bến là hết buổi sáng rồi đó."]],
		["sailor", "Thuỷ thủ già", ["Đứng ở bến mà ngửi gió là biết mai có giông hay không."]],
	]
	var who := 0
	for off: float in [72.0, 116.0]:
		for sg2: float in [-1.0, 1.0]:
			if off > quay_half - 6.0 or who >= strollers.size():
				continue
			var at: Vector2 = free_spot(P.call(STREET_FRONT + rng.randf_range(-1.0, 1.0), off * sg2), 0.35)
			var st: Array = strollers[who]
			_add_npc(at, str(st[0]), str(st[1]), "villager", st[2])
			who += 1

	# Đường ven bến + kè đá theo đúng mép nước.
	var line: Array = []
	var bq := -quay_half
	while bq <= quay_half + 0.1:
		var a := 48.0 + 20.0
		while a > -10.0:
			var p: Vector2 = P.call(a, bq)
			if height_local(p.x, p.y) > 1.25:
				break
			a -= 1.0
		line.append([bq, a])
		bq += 9.0
	var stone := Settlement.m_stone()
	var gb := GeoKit.Batch.new(Vector3(tc.x, 0.0, tc.y))
	var road: Array = []
	var yaw := atan2(out.x, out.y)
	for i in line.size() - 1:
		var b0: float = line[i][0]
		var b1: float = line[i + 1][0]
		var p0: Vector2 = P.call(float(line[i][1]), b0)
		var p1: Vector2 = P.call(float(line[i + 1][1]), b1)
		# Chừa cầu tàu chính và chỗ triền đóng tàu / công trình đã dựng.
		var mid := (p0 + p1) * 0.5
		# Đoạn bờ lui sâu vào trong thì không xây kè giữa nước.
		var wet := minf(height_local(p0.x, p0.y), height_local(p1.x, p1.y)) < 0.3
		if absf((b0 + b1) * 0.5) < 42.0 or wet or not _quay_clear(mid, 3.0):
			if road.size() >= 2:
				_road_strip(road, 3.2)
			road.clear()
			continue
		var d := p1 - p0
		var wy := atan2(d.x, d.y)
		var top := minf(height_local(p0.x, p0.y), height_local(p1.x, p1.y)) + 0.15
		var m := mid + out * 1.4
		gb.box(stone, Vector3(1.1, top + 1.6, d.length() + 0.4), Transform3D(Basis(Vector3.UP, wy), Vector3(m.x, (top - 1.6) * 0.5, m.y)), 0.06)
		tag("quay")
		_collide_box(Vector3(m.x, (top - 1.6) * 0.5, m.y), Vector3(1.1, top + 1.6, d.length() + 0.4), wy)
		if road.is_empty():
			road.append(p0 - out * 1.6)
		road.append(p1 - out * 1.6)
		if i % 2 == 0:
			var bp := p0 + out * 0.2
			gb.cyl(Settlement.m_iron(), Vector3(bp.x, top - 0.3, bp.y), Vector3(bp.x, top + 0.5, bp.y), 0.22, 0.16, 8)
			tag("quay")
			_collide_cyl(_lp(bp, top - height_local(bp.x, bp.y) - 0.3), 0.22, 0.8)
		if i % 4 == 1 and height_local(mid.x - out.x * 3.6, mid.y - out.y * 3.6) > 1.3:
			var cp := mid - out * 3.6
			_add_prop(["barrel", "crate", "crate-bottles"][rng.randi() % 3], _lp(cp), yaw + rng.randf(), 0.9, 0.6, 1.2)
	if road.size() >= 2:
		_road_strip(road, 3.2)
	gb.flush(self, "Quay", 900.0, false)


## Chỗ đặt kè: không đè collision / công trình đã có (không tính đường và vùng chừa cây).
func _quay_clear(p: Vector2, r: float) -> bool:
	for o: Array in _occ:
		var d: Vector2 = p - (o[0] as Vector2)
		var ax: Vector2 = o[1]
		var lx := maxf(absf(d.dot(ax)) - float(o[2]), 0.0)
		var lz := maxf(absf(d.dot(Vector2(-ax.y, ax.x))) - float(o[3]), 0.0)
		if lx * lx + lz * lz < r * r:
			return false
	return true


## Dải đường lát đá bám theo địa hình.
func _road_strip(pts: Array, width: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var have := false
	var dist := 0.0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var dir := (b - a).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		_strips.append([a, b, width * 0.5])
		var steps := int(ceil(a.distance_to(b) / 1.5))
		for s in steps + 1:
			var p := a.lerp(b, s / float(steps))
			var l := _lp(p + nrm * width * 0.5, 0.09)
			var r := _lp(p - nrm * width * 0.5, 0.09)
			if have:
				var seg := prev_l.distance_to(l)
				# UV theo mét * 0.5 (quy ước GeoKit) + UV2.x = 1 để shader phủ ảnh theo UV.
				var u0 := dist * 0.5
				var u1 := (dist + seg) * 0.5
				var wv := width * 0.5
				for q: Array in [[prev_l, Vector2(0, u0)], [r, Vector2(wv, u1)], [l, Vector2(0, u1)], [prev_l, Vector2(0, u0)], [prev_r, Vector2(wv, u0)], [r, Vector2(wv, u1)]]:
					st.set_normal(Vector3.UP)
					st.set_uv(q[1])
					st.set_uv2(Vector2.RIGHT)
					st.add_vertex(q[0])
				dist += seg
			prev_l = l
			prev_r = r
			have = true
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	if not _mats.has("cobble"):
		_mats["cobble"] = _cobble_mat()
	mi.material_override = _mats["cobble"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Cách mép đường lát đá dưới r mét.
func near_strip(p: Vector2, r: float) -> bool:
	for st: Array in _strips:
		if _seg_dist(p, st[0], st[1]) < r + float(st[2]):
			return true
	return false


# ---------- Tháp quan sát ----------

func _pick_tower_spot() -> Vector2:
	var best := Vector2.ZERO
	var best_score := -999.0
	for i in 500:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * rim(a) * 0.55
		var p := Vector2(cos(a), sin(a)) * r
		if _is_blocked(p, 12.0):
			continue
		var h := height_local(p.x, p.y)
		var sl := _slope_at(p.x, p.y)
		if h < 5.0 or sl > 0.3:
			continue
		var score := h - sl * 40.0
		if score > best_score:
			best_score = score
			best = p
	_blocked.append([best, 6.0])
	return best


func _build_tower(c: Vector2) -> void:
	tag("build_tower")
	var wood := _wood_mat()
	var g := height_local(c.x, c.y)
	# Thang quay về phía dốc xuống (để chỗ đứng dưới chân thang không bị vùi vào sườn đồi).
	var best_dir := Vector2.RIGHT
	var low := 999.0
	for i in 8:
		var d := Vector2.from_angle(TAU * i / 8.0)
		var hh := height_local(c.x + d.x * 3.0, c.y + d.y * 3.0)
		if hh < low:
			low = hh
			best_dir = d
	var yaw := atan2(best_dir.x, best_dir.y)   # +Z cục bộ của tháp = hướng thang
	var fz := Vector3(best_dir.x, 0, best_dir.y)
	var fx := Vector3(cos(yaw), 0, -sin(yaw))
	var o := Vector3(c.x, g, c.y)
	var top_y := g + TOWER_H
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(o + fx * (1.5 * sx) + fz * (1.5 * sz) + Vector3(0, TOWER_H * 0.5 - 1.0, 0), Vector3(0.3, TOWER_H + 2.0, 0.3), yaw, wood)
			_box(o + fx * (1.7 * sx) + fz * (1.7 * sz) + Vector3(0, TOWER_H + 1.3, 0), Vector3(0.16, 2.4, 0.16), yaw, wood, false)
	for lvl: float in [0.33, 0.66]:
		for s: float in [-1.0, 1.0]:
			_box(o + fx * (1.5 * s) + Vector3(0, TOWER_H * lvl, 0), Vector3(0.16, 0.16, 3.0), yaw, wood, false)
			_box(o + fz * (1.5 * s) + Vector3(0, TOWER_H * lvl, 0), Vector3(3.0, 0.16, 0.16), yaw, wood, false)
	# Sàn (đứng được) + lan can 3 mặt, chừa mặt có thang.
	_box(o + Vector3(0, TOWER_H - 0.125, 0), Vector3(3.8, 0.25, 3.8), yaw, wood)
	for s: float in [-1.0, 1.0]:
		_box(o + fx * (1.8 * s) + Vector3(0, TOWER_H + 0.55, 0), Vector3(0.1, 1.0, 3.7), yaw, wood)
	_box(o - fz * 1.8 + Vector3(0, TOWER_H + 0.55, 0), Vector3(3.7, 1.0, 0.1), yaw, wood)
	for s: float in [-1.0, 1.0]:
		_box(o + fz * 1.8 + fx * (1.25 * s) + Vector3(0, TOWER_H + 0.55, 0), Vector3(1.2, 1.0, 0.1), yaw, wood)
	# Mái che
	var roof := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 3.1
	cm.height = 1.6
	cm.radial_segments = 4
	roof.mesh = cm
	roof.material_override = GeoKit.mat("thatch", Color(-1, -1, -1), 1.0, 0.0, true)
	roof.position = o + Vector3(0, TOWER_H + 3.3, 0)
	roof.rotation.y = yaw + PI * 0.25
	add_child(roof)
	# Thang: hai thanh dọc + bậc ngang, từ mặt đất lên mép sàn.
	var foot := o + fz * 2.9
	foot.y = height_local(foot.x, foot.z)
	var head := o + fz * 1.95 + Vector3(0, TOWER_H + 0.05, 0)
	var along := head - foot
	var ln := along.length()
	var up := along / ln
	for s: float in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09, ln + 1.0, 0.09)
		rail.mesh = bm
		rail.material_override = wood
		var bx := fx
		var bz := bx.cross(up).normalized()
		rail.transform = Transform3D(Basis(bx, up, bz), foot + along * 0.5 + up * 0.4 + fx * (0.3 * s))
		add_child(rail)
	var rung := 0.35
	while rung < ln:
		var rg := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.6, 0.06, 0.06)
		rg.mesh = rb
		rg.material_override = wood
		rg.position = foot + up * rung
		rg.rotation.y = yaw
		add_child(rg)
		rung += 0.38
	var base := foot + fz * 0.45
	base.y = height_local(base.x, base.z)
	var top := o + fz * 1.2 + Vector3(0, TOWER_H, 0)
	towers.append({
		"base": Vector3(position.x + base.x, base.y, position.z + base.z),
		"top": Vector3(position.x + top.x, top.y, position.z + top.z),
		"name": tr("Tháp canh %s") % tr(str(def["name"])),
	})
	# Cờ trên nóc
	_add_prop("flag-pennant", o + Vector3(0, TOWER_H + 3.9, 0), yaw, 1.4)


# ---------- Trại hải tặc ----------

func _pick_camp_spots(tower_spot: Vector2) -> Array:
	var out: Array = []
	if has_port:
		return out
	var want := 2 if radius >= 200.0 else 1
	for attempt in 1200:
		if out.size() >= want:
			break
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.18, 0.55) * rim(a)
		var p := Vector2(cos(a), sin(a)) * r
		var h := height_local(p.x, p.y)
		if h < 3.2 or h > 20.0:
			continue
		if p.distance_to(tower_spot) < 34.0:
			continue
		var ok := true
		for q: Vector2 in out:
			if p.distance_to(q) < 70.0:
				ok = false
		# Cần một khoảnh đất tương đối phẳng.
		var lo := h
		var hi := h
		for i in 8:
			var d := Vector2.from_angle(TAU * i / 8.0) * CAMP_R
			var hh := height_local(p.x + d.x, p.y + d.y)
			lo = minf(lo, hh)
			hi = maxf(hi, hh)
		var limit := 3.2 if attempt < 700 else 5.5
		if not ok or hi - lo > limit or lo < 2.0:
			continue
		out.append(p)
		_blocked.append([p, CAMP_R + 3.5])
		# San nền trại (độ cao trung bình) và tô đất nện từ sân ra cổng.
		var sum := h
		for i in 8:
			var d2 := Vector2.from_angle(TAU * i / 8.0) * CAMP_R * 0.75
			sum += height_local(p.x + d2.x, p.y + d2.y)
		_flats.append([p, CAMP_R * 1.7, maxf(sum / 9.0, 2.8)])
		_camp_yards.append([p, _camp_gate(p)])
	return out


func _build_camp(c: Vector2, index: int, total: int) -> void:
	run_steps(_camp_steps(c, index, total))


func _camp_steps(c: Vector2, index: int, total: int) -> Array:
	var gate_dir := _camp_gate(c)      # cổng chính quay về phía bờ biển gần nhất (hướng ra xa tâm đảo), cổng phụ đối diện
	var side := Vector2(-gate_dir.y, gate_dir.x)
	var box: Array = []                # [OutpostKit] dùng chung giữa các bước
	return [
		func() -> void:
			tag("build_camp")
			box.append(OutpostKit.new().setup(self, self, func(at: Vector2) -> float: return _mesh_height(at.x, at.y),
					_lp(c), int(def["seed"]) * 31 + index))
			_camp_fence(box[0], c, gate_dir, side),
		func() -> void: _camp_tents(box[0], c, gate_dir, side),
		func() -> void: _camp_goods(box[0], c, gate_dir, side),
		func() -> void:
			(box[0] as OutpostKit).flush("Camp%d" % index)
			_camp_finish(c, gate_dir, side, index, total),
	]


func _camp_finish(c: Vector2, gate_dir: Vector2, side: Vector2, index: int, total: int) -> void:
	var names := ["Trại Cá Mập", "Trại Đầu Lâu", "Trại Dao Găm", "Trại Quạ Đen"]
	var cname: String = names[(int(def["seed"]) + index) % names.size()]
	# Chỗ lính đứng / tuần
	var guards: Array = [
		_gp(c + gate_dir * 2.8 + side * 1.2),
		_gp(c + gate_dir * (CAMP_R + 2.5)),
		_gp(c - gate_dir * (CAMP_R + 2.5)),
		_gp(c - gate_dir * 4.5 - side * 3.0),
	]
	if float(def.get("chest_mult", 1.0)) > 1.2 or total == 1:
		guards.append(_gp(c + side * (CAMP_R + 7.0)))
	camps.append({
		"pos": _gp(c), "radius": CAMP_R, "guards": guards, "name": cname,
		"gate_dir": Vector3(gate_dir.x, 0, gate_dir.y), "chest_spots": [
			c - gate_dir * 5.8 + side * 2.6, c - gate_dir * 6.0 - side * 2.6, c + side * 6.5,
		],
	})
	# Bụi rậm trên các hướng tiếp cận: hai bên mỗi cổng và hai bên sườn.
	for ang: float in [0.55, -0.55, PI - 0.5, PI + 0.5, PI * 0.5, -PI * 0.5]:
		var d5 := gate_dir.rotated(ang)
		_hide_bush(c + d5 * (CAMP_R + _rng.randf_range(4.5, 9.0)), _rng.randf_range(1.7, 2.8))


static func _camp_gate(c: Vector2) -> Vector2:
	return c.normalized() if c.length() > 1.0 else Vector2.RIGHT


## Bố cục đồn cướp (AA16): rào cọc hai cổng, ụ pháo gabion, tháp canh, lều và chòi thủ lĩnh ở nửa sau,
## bếp giữa sân. Lối giữa hai cổng, chỗ rương và chỗ lính đứng để trống.
func _camp_fence(k: OutpostKit, c: Vector2, g: Vector2, sd: Vector2) -> void:
	var at := func(f: float, s: float) -> Vector2: return c + g * f + sd * s
	var ga := g.angle()
	var gate_half := 0.233
	var back_half := 0.2
	# Rào: ba cung, chừa hai cổng và một quãng làm ụ pháo (0,33 - 0,62 rad bên +s).
	for arc: Array in [[gate_half, 0.32], [0.63, PI - back_half], [-(PI - back_half), -gate_half]]:
		var a0: float = arc[0]
		var a1: float = arc[1]
		var n := maxi(1, ceili((a1 - a0) * CAMP_R / 2.2))
		for i in n:
			var p := c + Vector2.from_angle(ga + lerpf(a0, a1, float(i) / n)) * CAMP_R
			var q := c + Vector2.from_angle(ga + lerpf(a0, a1, float(i + 1) / n)) * CAMP_R
			k.palisade(p, q, (c - (p + q) * 0.5).normalized())
	k.gate(c + g * (CAMP_R * cos(gate_half)), -g, 2.0 * CAMP_R * sin(gate_half) - 0.4)
	k.gate(c - g * (CAMP_R * cos(back_half)), g, 2.0 * CAMP_R * sin(back_half) - 0.4, false)
	# Ụ pháo: gabion hai bên, pháo ló ra giữa.
	for e: Array in [[0.35, CAMP_R], [0.6, CAMP_R], [0.3, CAMP_R - 0.85], [0.65, CAMP_R - 0.85]]:
		k.gabion(c + Vector2.from_angle(ga + float(e[0])) * float(e[1]))
	var gd := Vector2.from_angle(ga + 0.475)
	k.cannon(c + gd * 11.6, gd)
	k.balls(at.call(8.4, 5.8), OutpostKit.yaw_of(g))
	k.kegs(at.call(7.4, 8.4), 3)
	for p: Vector2 in [at.call(8.2, 3.7), at.call(7.3, 4.0)]:
		k.gabion(p, 0.46, 1.2)


func _camp_tents(k: OutpostKit, c: Vector2, g: Vector2, sd: Vector2) -> void:
	var at := func(f: float, s: float) -> Vector2: return c + g * f + sd * s
	var face := func(p: Vector2) -> Vector2: return (c - p).normalized()
	var ga := g.angle()
	# Tháp canh, cờ.
	var tw: Vector2 = at.call(6.8, -7.8)
	k.watchtower(tw, face.call(tw))
	k.flag(at.call(10.2, -4.6), "pirate", 7.5, OutpostKit.yaw_of(sd))
	# Bếp giữa sân, khúc gỗ ngồi.
	k.campfire(c)
	for i in 3:
		var a2 := ga + 1.1 + i * 1.9
		k.log_seat(c + Vector2.from_angle(a2) * 2.35, OutpostKit.yaw_of(Vector2.from_angle(a2)))
	# Lều ở nửa sau, chòi thủ lĩnh.
	var ci := 0
	for p: Vector2 in [at.call(-3.5, -9.3), at.call(-8.3, -6.0), at.call(-10.4, 3.9)]:
		k.tent(p, face.call(p), ci)
		ci += 1
	var h: Vector2 = at.call(-6.6, 7.5)
	k.hut(h, face.call(h))


func _camp_goods(k: OutpostKit, c: Vector2, g: Vector2, sd: Vector2) -> void:
	var at := func(f: float, s: float) -> Vector2: return c + g * f + sd * s
	var face := func(p: Vector2) -> Vector2: return (c - p).normalized()
	var ga := g.angle()
	# Bàn ăn, giá súng, kho hàng.
	var tb: Vector2 = at.call(-1.2, 9.7)
	var tbs := Basis(Vector3.UP, OutpostKit.yaw_of(face.call(tb)))
	k.table(k.p3(tb), tbs, 1.5, 0.8)
	k.stool(k.p3(tb) + tbs * Vector3(-0.35, 0, 0.7))
	k.stool(k.p3(tb) + tbs * Vector3(0.45, 0, 0.66))
	_collide_box(k.p3(tb, 0.4), Vector3(1.5, 0.8, 0.8), OutpostKit.yaw_of(face.call(tb)))
	var mr: Vector2 = at.call(3.5, 10.0)
	k.musket_rack(mr, face.call(mr))
	k.stack(at.call(2.0, -10.8), OutpostKit.yaw_of(sd))
	k.sacks(at.call(0.4, -9.5))
	k.barrel(at.call(4.0, -10.4))
	k.barrel(at.call(4.6, -9.8), 0.85)
	# Đuốc ở cổng, chông ngoài cổng.
	for s: float in [-1.0, 1.0]:
		k.torch(at.call(13.5, 3.9 * s))
		k.chevaux(at.call(16.8, 5.8 * s), OutpostKit.yaw_of(g))
	k.torch(at.call(-11.7, -3.3))
	# Góc sinh hoạt: mái bạt che kho rượu, giá phơi cá, võng, đá mài, đống củi.
	var aw: Vector2 = at.call(1.4, -9.6)
	k.awning(aw, OutpostKit.yaw_of(face.call(aw)), 3.6, 2.4, 1)
	var mt: Vector2 = at.call(-4.6, -4.9)
	k.meat_rack(mt, OutpostKit.yaw_of(face.call(mt)))
	var hm: Vector2 = at.call(1.6, 8.0)
	k.hammock(hm, OutpostKit.yaw_of(g), 2)
	k.grindstone(at.call(5.0, 6.9), OutpostKit.yaw_of(g))
	TownProps.woodpile(self, k.bt, at.call(-9.0, -3.6), OutpostKit.yaw_of(g) + PI * 0.5, 2.0, 0.6, 4, k.rng)
	for i in 14:
		var a5 := ga + TAU * i / 14.0 + 0.11
		if absf(wrapf(a5 - ga, -PI, PI)) > 0.45 and absf(wrapf(a5 - ga, -PI, PI)) < PI - 0.35:
			k.tuft(c + Vector2.from_angle(a5) * (CAMP_R - 0.55))
	k.clutter(c, 1.4, CAMP_R - 0.8, 130)
	k.clutter(c + g * (CAMP_R + 4.0), 0.0, 5.0, 30)


# ---------- Rương kho báu ----------

func _add_chest(l2: Vector2, cid: String, yaw: float, y_at := -1000.0) -> void:
	tag("add_chest")
	var h := height_local(l2.x, l2.y) if y_at < -999.0 else y_at
	var n := kit("chest")
	n.position = Vector3(l2.x, h - 0.05, l2.y)
	n.rotation.y = yaw
	n.scale = Vector3.ONE * 1.1
	add_child(n)
	_collide_box(Vector3(l2.x, h + 0.4, l2.y), Vector3(1.24, 0.95, 0.88), yaw)
	if Game.chests_opened.has(cid):
		ChestAct.set_angle(n, ChestAct.OPEN)      # đã lấy từ trước: rương rỗng, nắp mở
		return
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.82, 0.35)
	glow.light_energy = 1.6
	glow.omni_range = 7.0
	glow.position = Vector3(0, 1.4, 0)
	n.add_child(glow)
	var value := int(_rng.randf_range(450.0, 1400.0) * float(def.get("chest_mult", 1.0)))
	chests.append({"id": cid, "node": n, "gold": value})


func _place_chests() -> void:
	var count := int(def.get("chests", 0))
	if count <= 0:
		return
	# Đảo hoang: rương nằm trong trại hải tặc, chia đều cho các trại.
	if not camps.is_empty():
		for i in count:
			var camp: Dictionary = camps[i % camps.size()]
			var spots: Array = camp["chest_spots"]
			var l2: Vector2 = spots[(i / camps.size()) % spots.size()]
			var gd: Vector3 = camp["gate_dir"]
			_add_chest(l2, "%s_%d" % [str(def["id"]), i], atan2(gd.x, gd.z))
		return
	# Đảo có cảng (không có trại): rương giấu ở chỗ khuất trên đồi.
	var placed := 0
	var guard := 0
	while placed < count and guard < 400:
		guard += 1
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.15, 0.6) * rim(a)
		var p := Vector2(cos(a), sin(a)) * r
		if height_local(p.x, p.y) < 3.0 or _slope_at(p.x, p.y) > 0.4 or _is_blocked(p, 4.0):
			continue
		_add_chest(p, "%s_%d" % [str(def["id"]), placed], _rng.randf() * TAU)
		_blocked.append([p, 2.0])
		placed += 1


# ---------- Lửa trại, đường lát, vật liệu phụ ----------

## Đá lát quảng trường / phố: ảnh chụp CC0 (GeoKit.mat "stone_paving"). Mesh đường và sân có
## UV theo mét + dấu UV2 nên chỉ lấy mẫu một lần (triplanar tốn gấp ba trên mảng đất lớn).
static func _cobble_mat() -> Material:
	return GeoKit.mat("stone_paving", Color(0.84, 0.80, 0.74))


static func _soft_dot() -> GradientTexture2D:
	if _mats.has("soft_dot"):
		return _mats["soft_dot"]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	_mats["soft_dot"] = gt
	return gt


static func _particle_quad(key: String, size: float, additive: bool) -> QuadMesh:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = m
	_mats[key] = q
	return q


static func _ramp(stops: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array()
	g.colors = PackedColorArray()
	for st: Array in stops:
		g.add_point(float(st[0]), st[1])
	# Gradient mới có sẵn 2 điểm mặc định ở 0 và 1: bỏ đi.
	while g.get_point_count() > stops.size():
		g.remove_point(0)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func _curve(a: float, b: float) -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0.0, a))
	c.add_point(Vector2(1.0, b))
	var t := CurveTexture.new()
	t.curve = c
	return t


## Lửa trại thật: ngọn lửa (hạt cộng sáng), tàn lửa bay, khói, đèn chập chờn.
func _campfire(at: Vector3) -> void:
	tag("campfire")
	var root := Node3D.new()
	root.name = "Campfire"
	root.position = at
	add_child(root)
	# Ngọn lửa
	var fire := GPUParticles3D.new()
	fire.amount = 56
	fire.lifetime = 0.75
	fire.randomness = 0.4
	fire.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 4, 3))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.32
	pm.direction = Vector3.UP
	pm.spread = 10.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.3
	pm.gravity = Vector3(0, 2.2, 0)
	pm.damping_min = 0.5
	pm.damping_max = 1.0
	pm.scale_min = 0.7
	pm.scale_max = 1.2
	pm.scale_curve = _curve(1.0, 0.15)
	pm.color_ramp = _ramp([[0.0, Color(1.0, 0.85, 0.45, 0.0)], [0.12, Color(1.0, 0.75, 0.30, 0.9)], [0.5, Color(1.0, 0.42, 0.10, 0.75)], [1.0, Color(0.6, 0.12, 0.04, 0.0)]])
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 2.5
	fire.process_material = pm
	fire.draw_pass_1 = _particle_quad("pq_fire", 0.75, true)
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fire)
	# Tàn lửa
	var sparks := GPUParticles3D.new()
	sparks.amount = 14
	sparks.lifetime = 1.6
	sparks.visibility_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 6, 4))
	var sm := ParticleProcessMaterial.new()
	sm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sm.emission_sphere_radius = 0.25
	sm.direction = Vector3.UP
	sm.spread = 25.0
	sm.initial_velocity_min = 1.2
	sm.initial_velocity_max = 2.6
	sm.gravity = Vector3(0, 0.6, 0)
	sm.scale_min = 0.08
	sm.scale_max = 0.14
	sm.color_ramp = _ramp([[0.0, Color(1.0, 0.8, 0.4, 1.0)], [1.0, Color(1.0, 0.3, 0.05, 0.0)]])
	sm.turbulence_enabled = true
	sm.turbulence_noise_strength = 1.4
	sparks.process_material = sm
	sparks.draw_pass_1 = _particle_quad("pq_spark", 0.6, true)
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sparks)
	# Khói
	var smoke := GPUParticles3D.new()
	smoke.amount = 18
	smoke.lifetime = 4.0
	smoke.visibility_aabb = AABB(Vector3(-4, 0, -4), Vector3(8, 9, 8))
	var km := ParticleProcessMaterial.new()
	km.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	km.emission_sphere_radius = 0.3
	km.direction = Vector3.UP
	km.spread = 12.0
	km.initial_velocity_min = 0.6
	km.initial_velocity_max = 1.0
	km.gravity = Vector3(0.25, 0.35, 0.1)
	km.scale_min = 0.8
	km.scale_max = 1.2
	km.scale_curve = _curve(0.5, 2.6)
	km.color_ramp = _ramp([[0.0, Color(0.35, 0.33, 0.32, 0.0)], [0.15, Color(0.35, 0.33, 0.32, 0.38)], [1.0, Color(0.55, 0.55, 0.55, 0.0)]])
	smoke.process_material = km
	smoke.draw_pass_1 = _particle_quad("pq_smoke", 1.4, false)
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.position = Vector3(0, 0.9, 0)
	root.add_child(smoke)
	# Đèn chập chờn (cập nhật trong _process)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.56, 0.22)
	light.light_energy = 2.2
	light.omni_range = 11.0
	light.position = Vector3(0, 0.8, 0)
	root.add_child(light)
	_flames.append({"light": light, "seed": _rng.randf() * 100.0, "base": 2.2})
	set_process(true)


func _process(_delta: float) -> void:
	if _flames.is_empty():
		set_process(false)
		return
	var t := Time.get_ticks_msec() * 0.001
	for f: Dictionary in _flames:
		var l: OmniLight3D = f["light"]
		if not is_instance_valid(l):
			continue
		var sd: float = f["seed"]
		var k := 0.82 + 0.10 * sin(t * 7.3 + sd) + 0.07 * sin(t * 13.1 + sd * 1.7) + 0.05 * sin(t * 23.7 + sd * 0.3)
		l.light_energy = float(f["base"]) * k
		l.position.y = 0.8 + 0.06 * sin(t * 9.1 + sd)


## Quảng trường lát đá (đĩa bám địa hình) quanh tâm thị trấn.
func _plaza(c: Vector2, r: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 6
	var segs := 28
	var pts: Array = []
	for i in rings + 1:
		var row: Array = []
		var rr := r * i / float(rings)
		for j in segs:
			var a := TAU * j / float(segs)
			var q := c + Vector2(cos(a), sin(a)) * rr
			row.append(_lp(q, 0.1))
		pts.append(row)
	for i in rings:
		for j in segs:
			var j2 := (j + 1) % segs
			var a0: Vector3 = pts[i][j]
			var a1: Vector3 = pts[i][j2]
			var b0: Vector3 = pts[i + 1][j]
			var b1: Vector3 = pts[i + 1][j2]
			for v: Vector3 in [a0, b0, b1, a0, b1, a1]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v.x, v.z) * 0.5)
				st.set_uv2(Vector2.RIGHT)
				st.add_vertex(v)
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _cobble_mat_cached()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _cobble_mat_cached() -> Material:
	if not _mats.has("cobble"):
		_mats["cobble"] = _cobble_mat()
	return _mats["cobble"]


# ---------- Kiểu đảo đặc biệt: núi lửa, rạn đá ngầm, phế tích, hang, pháo đài ----------

const FORT_H := 4.5
const FORT_R := 35.0


func _volcano_h(r: float, rr: float, x: float, z: float) -> float:
	var base := lerpf(-10.0, 3.0, smoothstep(1.0, 0.72, rr))
	var H := float(def["h"])
	var rim := 0.13
	# Gần đỉnh dùng bán kính thật (không nhiễu bờ) để vành miệng núi tròn, liền mạch.
	var q := lerpf(r, rr, smoothstep(0.3, 0.7, r))
	var cone := pow(clampf(1.0 - q / 0.86, 0.0, 1.0), 1.25) * H
	if r < rim:
		var rim_h := pow(1.0 - rim / 0.86, 1.25) * H
		var t := 1.0 - r / rim
		cone = rim_h - smoothstep(0.0, 0.65, t) * H * 0.24
	var n := _noise.get_noise_2d(x, z) * 5.0 * smoothstep(0.95, 0.35, rr) * smoothstep(0.06, 0.2, r)
	return base + cone + n


func _reef_h(rr: float, x: float, z: float) -> float:
	var base := lerpf(-10.0, -3.2, smoothstep(1.05, 0.78, rr))
	var n := _noise.get_noise_2d(x * 2.4, z * 2.4) * 0.5 + 0.5
	var inner := smoothstep(1.0, 0.55, rr)
	var ridge := (n - 0.45) * 2.4 * inner
	var bump := maxf(0.0, n - 0.62) * 24.0 * inner
	return base + ridge + bump


## Chọn chỗ đặc biệt trước khi dựng địa hình: san phẳng (_flats) và chừa chỗ (_blocked).
func _plan_biome() -> void:
	match biome:
		"fort":
			var dir := Vector2.from_angle(deg_to_rad(float(def.get("fort_angle", 0.0))))
			var shore := _find_shore(dir, true)
			var c := dir * (shore - 34.0)
			_flats.append([c, FORT_R + 10.0, FORT_H])
			_blocked.append([c, FORT_R + 4.0])
			fort_site = {
				"pos": Vector3(position.x + c.x, FORT_H, position.z + c.y),
				"yaw": atan2(dir.x, dir.y),
				"radius": FORT_R,
			}
		"ruins":
			var best := Vector2.ZERO
			var best_s := -1e9
			for i in 300:
				var a := _rng.randf() * TAU
				var p := Vector2(cos(a), sin(a)) * _rng.randf_range(0.15, 0.4) * rim(a)
				var h := _raw_height(p.x, p.y)
				if h < 5.0 or h > 28.0:
					continue
				var s := -_slope_raw(p) * 30.0 - absf(h - 12.0) * 0.3
				if s > best_s:
					best_s = s
					best = p
			var hf := clampf(_raw_height(best.x, best.y), 5.0, 26.0)
			_flats.append([best, 30.0, hf])
			_blocked.append([best, 22.0])
			_special["ruins"] = best
		"cave":
			var dir2 := Vector2.from_angle(deg_to_rad(float(def.get("cave_angle", 0.0))))
			var shore2 := _find_shore(dir2, true)
			var c2 := dir2 * (shore2 - 20.0)
			_flats.append([c2, 18.0, 2.8])
			_blocked.append([c2, 16.0])
			_special["cave"] = [c2, dir2]
		"volcano":
			_blocked.append([Vector2.ZERO, radius * 0.17])
		"village":
			var vdir := Vector2.from_angle(deg_to_rad(float(def.get("shore_angle", 0.0))))
			var vshore := _find_shore(vdir, true)
			var vc := vdir * (vshore - 36.0)
			_flats.append([vc, 38.0, 2.9])
			_blocked.append([vc, 30.0])
			earth_zones.append([vc, 27.0, 15.0, Color(0.55, 0.47, 0.35), 0.75])
			_roads.append([vc + vdir * 6.0, vdir * (vshore - 4.0), 4.0])
			_special["village"] = [vc, vdir, vshore]
		"home":
			home_out = Vector2.from_angle(deg_to_rad(float(def.get("home_angle", 0.0))))
			home_center = home_out * (_find_shore(home_out, false) - 40.0)
			_flats.append([home_center, 34.0, 3.0])
			_blocked.append([home_center, 28.0])


func _slope_raw(p: Vector2) -> float:
	var h := _raw_height(p.x, p.y)
	return maxf(absf(_raw_height(p.x + 3.0, p.y) - h), absf(_raw_height(p.x, p.y + 3.0) - h)) / 3.0


func _apply_flats(x: float, z: float, h: float) -> float:
	for f: Array in _flats:
		var d := Vector2(x, z).distance_to(f[0])
		var R: float = f[1]
		if d < R:
			h = lerpf(h, float(f[2]), smoothstep(R, R * 0.62, d))
	return h


## Màu đất theo kiểu đảo (gọi trong _build_terrain). Trả về màu đã chỉnh.
## Tuyết phủ trắng, vách dốc lộ đá; mặt biển đóng băng xanh nhạt có vân nứt.
func _snow_color(h: float, slope: float, p2: Vector2) -> Color:
	var drift := _coast.get_noise_2d(p2.x * 4.0, p2.y * 4.0)
	var c := Color(0.80, 0.83, 0.88).lerp(Color(0.68, 0.74, 0.85), smoothstep(-0.2, 0.5, drift))
	c = c.lerp(Color(0.36, 0.39, 0.45), smoothstep(0.22, 0.42, slope))
	if biome == "ice" and h < ICE_Y + 0.25:
		c = Color(0.50, 0.70, 0.82).lerp(Color(0.68, 0.80, 0.89), smoothstep(-0.3, 0.4, drift))
		if absf(_forest.get_noise_2d(p2.x * 2.5, p2.y * 2.5)) < 0.025:
			c = Color(0.30, 0.50, 0.66)
	return c.lerp(Color(0.36, 0.56, 0.70), smoothstep(0.6, -1.0, h))


func _biome_color(c: Color, h: float, slope: float, p2: Vector2) -> Color:
	match biome:
		"volcano":
			var ash := Color(0.20, 0.18, 0.17)
			var basalt := Color(0.12, 0.11, 0.11)
			var black_sand := Color(0.30, 0.28, 0.27)
			var k := smoothstep(4.0, 14.0, h)
			c = c.lerp(black_sand, 0.75 * (1.0 - k))
			c = c.lerp(ash.lerp(basalt, smoothstep(0.2, 0.5, slope)), k)
			# Vệt đỏ quanh miệng núi
			var r := p2.length() / radius
			c = c.lerp(Color(0.38, 0.12, 0.06), smoothstep(0.22, 0.13, r) * 0.7)
		"reef":
			if h < 0.5:
				c = Color(0.93, 0.88, 0.74).lerp(Color(0.80, 0.74, 0.60), smoothstep(-0.5, -3.0, h))
		"ruins":
			c = c.lerp(Color(0.16, 0.30, 0.12), smoothstep(4.0, 9.0, h) * 0.55)
		"cave":
			if _special.has("cave"):
				var cc: Vector2 = _special["cave"][0]
				c = c.lerp(Color(0.26, 0.24, 0.22), smoothstep(10.0, 6.0, p2.distance_to(cc)))
		"fort":
			if not fort_site.is_empty():
				var fp: Vector3 = fort_site["pos"]
				var fc := Vector2(fp.x - position.x, fp.z - position.z)
				c = c.lerp(Color(0.55, 0.50, 0.42), smoothstep(FORT_R + 4.0, FORT_R * 0.7, p2.distance_to(fc)) * 0.85)
	return c


## Dựng phần đặc biệt sau địa hình.
func _build_biome() -> void:
	match biome:
		"volcano":
			_build_volcano()
		"reef":
			_build_reef()
		"ruins":
			_build_ruins(_special["ruins"])
		"cave":
			_build_cave(_special["cave"][0], _special["cave"][1])
		"village":
			_build_village()


func _build_volcano() -> void:
	tag("build_volcano")
	var floor_y := height_local(0.0, 0.0)
	var lava_r := radius * 0.13 * 0.78
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = lava_r
	cm.bottom_radius = lava_r * 0.8
	cm.height = 3.0
	cm.radial_segments = 32
	cm.rings = 1
	mi.mesh = cm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/lava.gdshader")
	sm.set_shader_parameter("noise_tex", _noise_tex(false))
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, floor_y + 1.2, 0)
	add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.15)
	light.light_energy = 8.0
	light.omni_range = lava_r * 3.2
	light.position = Vector3(0, floor_y + 8.0, 0)
	light.shadow_enabled = false
	add_child(light)
	# Cột khói lớn bốc lên từ miệng núi
	var smoke := GPUParticles3D.new()
	smoke.amount = 22
	smoke.lifetime = 16.0
	smoke.preprocess = 16.0
	smoke.visibility_aabb = AABB(Vector3(-160, -10, -160), Vector3(320, 330, 320))
	var km := ParticleProcessMaterial.new()
	km.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	km.emission_sphere_radius = lava_r * 0.6
	km.direction = Vector3.UP
	km.spread = 10.0
	km.initial_velocity_min = 7.0
	km.initial_velocity_max = 11.0
	km.gravity = Vector3(2.5, 1.5, 1.0)
	km.damping_min = 0.3
	km.damping_max = 0.6
	km.scale_min = 0.8
	km.scale_max = 1.3
	km.scale_curve = _curve(0.5, 3.5)
	# Khói mỏng, bắt đầu trong suốt ở miệng núi rồi mới đặc dần, để vẫn thấy dung nham bên dưới.
	km.color_ramp = _ramp([[0.0, Color(0.25, 0.22, 0.21, 0.0)], [0.25, Color(0.32, 0.29, 0.28, 0.32)], [1.0, Color(0.55, 0.55, 0.56, 0.0)]])
	km.initial_velocity_min = 10.0
	km.initial_velocity_max = 14.0
	smoke.process_material = km
	smoke.draw_pass_1 = _particle_quad("pq_volcano_smoke", 16.0, false)
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.position = Vector3(0, floor_y + 4.0, 0)
	add_child(smoke)
	# Đá đen rải trên sườn
	for i in int(radius * 0.25):
		var a := _rng.randf() * TAU
		var p := Vector2(cos(a), sin(a)) * _rng.randf_range(0.18, 0.8) * radius
		var h := height_local(p.x, p.y)
		if h < 1.0:
			continue
		var s := _rng.randf_range(2.5, 6.0)
		var m: String = ["rock_largeA", "rock_largeC", "rock_largeE", "rock_tallA", "rock_tallC"][_rng.randi() % 5]
		var yaw := _rng.randf() * TAU
		if not clear_at(p, snappedf(0.4 * s, 0.25)):
			continue
		_mm_add(NATURE + m + ".glb", Vector3(p.x, h - 0.4, p.y), yaw, s)
		tag("da")
		_collide_cyl(Vector3(p.x, h - 0.3, p.y), snappedf(0.4 * s, 0.25), snappedf(0.5 * s + 0.3, 0.5))


func _build_reef() -> void:
	tag("build_reef")
	var tall := ["rock_tallA", "rock_tallB", "rock_tallC", "rock_tallD"]
	var big := ["rock_largeA", "rock_largeB", "rock_largeD", "rock_largeF"]
	var placed := 0
	for i in int(radius * 9.0):
		if placed > int(radius * 0.45):
			break
		var a := _rng.randf() * TAU
		var p := Vector2(cos(a), sin(a)) * sqrt(_rng.randf()) * rim(a) * 0.95
		var h := height_local(p.x, p.y)
		# Mỏm đá nhô lên quanh rìa nông và trên đảo nhỏ
		if h < -3.6 or h > 6.0:
			continue
		if _rng.randf() > 0.35:
			continue
		var s := _rng.randf_range(2.2, 5.5)
		var is_tall := _rng.randf() < 0.5
		var m: String = (tall if is_tall else big)[_rng.randi() % 4]
		var y := minf(h, 0.0) - 0.6
		var yaw := _rng.randf() * TAU
		if not clear_at(p, snappedf((0.33 if is_tall else 0.42) * s, 0.25)):
			continue
		_mm_add(NATURE + m + ".glb", Vector3(p.x, y, p.y), yaw, s)
		var hh := (0.75 if is_tall else 0.3) * s + 1.2
		tag("da")
		_collide_cyl(Vector3(p.x, y, p.y), snappedf((0.33 if is_tall else 0.42) * s, 0.25), snappedf(hh, 0.5))
		placed += 1


func _stone_mat() -> Material:
	return Settlement.m_ruin()


func _cave_mat() -> StandardMaterial3D:
	return _tex_mat("cave_rock", "T_RockTrim_BaseColor.png", Color(0.42, 0.40, 0.37), 0.18)


func _build_ruins(c: Vector2, gate_yaw := NAN) -> void:
	tag("build_ruins")
	var st := _stone_mat()
	var g := height_local(c.x, c.y)
	var o := Vector3(c.x, g, c.y)
	var yaw := _rng.randf() * TAU
	if not is_nan(gate_yaw):
		yaw = gate_yaw          # đảo lớn (big_isle.gd): chỗ hở làm cổng quay về phía lối mòn
	var fx := Vector3(cos(yaw), 0, -sin(yaw))
	var fz := Vector3(sin(yaw), 0, cos(yaw))
	# Nền đền 3 bậc
	var steps := [[16.0, 0.4], [12.0, 1.2], [8.0, 2.0]]
	for sd: Array in steps:
		_box(o + Vector3(0, float(sd[1]) - 0.3, 0), Vector3(float(sd[0]), 0.8 + 0.6, float(sd[0])), yaw, st)
	var top_y := g + 2.4
	# Bệ thờ
	_box(Vector3(o.x, top_y + 0.5, o.z) - fz * 1.8, Vector3(2.4, 1.0, 1.2), yaw, st)
	# Tường đổ quanh sân 30 x 30
	var half := 15.0
	for side in 4:
		var n_dir := [fz, -fz, fx, -fx][side] as Vector3
		var t_dir := [fx, fx, fz, fz][side] as Vector3
		var k := -half + 2.0
		while k < half - 1.0:
			var r := _rng.randf()
			if r < 0.25 or (side == 0 and absf(k) < 4.0):
				k += 4.0
				continue
			var hgt := _rng.randf_range(1.2, 5.5)
			var q := o + n_dir * half + t_dir * k
			q.y = height_local(q.x, q.z)
			_box(q + Vector3(0, hgt * 0.5 - 0.3, 0), Vector3(4.0 if side < 2 else 1.0, hgt, 1.0 if side < 2 else 4.0), yaw, st)
			k += 4.0
	# Cột: đứng / gãy / đổ
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		var q2 := o + (fx * cos(a) + fz * sin(a)) * 12.0
		q2.y = height_local(q2.x, q2.z)
		var roll := _rng.randf()
		var col := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.6
		cy.bottom_radius = 0.7
		cy.radial_segments = 10
		cy.rings = 1
		col.mesh = cy
		col.material_override = st
		add_child(col)
		if roll < 0.7:
			var hc := _rng.randf_range(2.0, 7.0)
			cy.height = hc
			col.position = q2 + Vector3(0, hc * 0.5, 0)
			_collide_cyl(q2, 0.7, hc)
			# đầu cột
			_box(q2 + Vector3(0, hc + 0.2, 0), Vector3(1.8, 0.4, 1.8), yaw, st)
		else:
			cy.height = 6.0
			col.position = q2 + Vector3(0, 0.6, 0)
			col.rotation = Vector3(PI * 0.5, a, 0)
			_collide_box(q2 + Vector3(0, 0.6, 0), Vector3(1.3, 1.3, 6.0), a)
	# Rương trên nền đền
	var cp := o - fz * 2.6 + fx * 2.2
	_add_chest(Vector2(cp.x, cp.z), "%s_ruin" % str(def["id"]), yaw, top_y)
	# Bụi rậm quanh phế tích để lẻn vào
	for i in 6:
		var a2 := TAU * i / 6.0 + 0.4
		_hide_bush(c + Vector2(cos(a2), sin(a2)) * 19.0, _rng.randf_range(1.8, 2.6))


func _build_cave(c: Vector2, dir: Vector2) -> void:
	tag("build_cave")
	var rk := _cave_mat()
	var g := height_local(c.x, c.y)
	var o := Vector3(c.x, g, c.y)
	var d3 := Vector3(dir.x, 0, dir.y)
	var inner := 6.5
	var wall_h := 6.0
	var segs := 14
	var entrance := atan2(dir.y, dir.x)
	for i in segs:
		var a := TAU * i / float(segs)
		if absf(wrapf(a - entrance, -PI, PI)) < 0.42:
			continue
		var dv := Vector3(cos(a), 0, sin(a))
		var q := o + dv * (inner + 1.2)
		var yaw := atan2(dv.x, dv.z)
		var hgt := wall_h + _rng.randf_range(0.0, 2.0)
		_box(q + Vector3(0, hgt * 0.5 - 0.5, 0), Vector3(3.6, hgt + 1.0, 2.6), yaw, rk)
	# Mái: vài phiến đá lớn chồng lên nhau
	for i in 5:
		var off := Vector3(_rng.randf_range(-2.5, 2.5), 0, _rng.randf_range(-2.5, 2.5))
		var sz := Vector3(_rng.randf_range(9.0, 12.0), 2.2, _rng.randf_range(9.0, 12.0))
		var rb := _box(o + off + Vector3(0, wall_h + 1.2 + i * 0.4, 0), sz, _rng.randf() * TAU, rk)
		rb.rotation.x = _rng.randf_range(-0.08, 0.08)
	# Đá lớn phủ ngoài và trên nóc để khối tường thành một gò đá tự nhiên
	var rock_m := ["rock_largeA", "rock_largeB", "rock_largeD", "rock_largeE", "rock_tallB"]
	for i in 16:
		var a := TAU * i / 16.0 + _rng.randf_range(-0.08, 0.08)
		if absf(wrapf(a - entrance, -PI, PI)) < 0.55:
			continue
		var dv2 := Vector3(cos(a), 0, sin(a))
		var q2 := o + dv2 * (inner + 3.2)
		q2.y = height_local(q2.x, q2.z)
		_mm_add(NATURE + rock_m[_rng.randi() % rock_m.size()] + ".glb", q2 - Vector3(0, 0.8, 0), _rng.randf() * TAU, _rng.randf_range(8.0, 11.5))
	for i in 4:
		var off2 := Vector3(_rng.randf_range(-3.0, 3.0), 0, _rng.randf_range(-3.0, 3.0)) - d3 * 1.5
		_mm_add(NATURE + rock_m[_rng.randi() % 4] + ".glb", o + off2 + Vector3(0, wall_h + 1.0, 0), _rng.randf() * TAU, _rng.randf_range(7.0, 9.5))
	# Hai mỏm đá hai bên cửa hang
	var side := Vector3(-dir.y, 0, dir.x)
	for sx: float in [-1.0, 1.0]:
		var q3 := o + d3 * (inner + 1.5) + side * (3.6 * sx)
		q3.y = height_local(q3.x, q3.z)
		_mm_add(NATURE + "rock_tallC.glb", q3 - Vector3(0, 0.3, 0), _rng.randf() * TAU, 4.5)
		_collide_cyl(q3, 1.4, 6.0)
	# Bên trong: ánh sáng lờ mờ + rương ở cuối hang
	var lt := OmniLight3D.new()
	lt.light_color = Color(0.55, 0.65, 0.85)
	lt.light_energy = 1.2
	lt.omni_range = 9.0
	lt.position = o + Vector3(0, 3.5, 0)
	lt.shadow_enabled = false
	add_child(lt)
	var cp := o - d3 * 4.2
	_add_chest(Vector2(cp.x, cp.z), "%s_cave" % str(def["id"]), atan2(dir.x, dir.y))
	_special["cave_inside"] = Vector3(position.x + o.x, g, position.z + o.z)


# ---------- Lục địa (mainland.gd): thủ phủ, làng chài ----------

## Toạ độ cục bộ quanh thị trấn cảng: a = lùi vào đất liền tính từ tâm thị trấn, b = sang ngang.
func _cp(a: float, b: float) -> Vector2:
	var side := Vector2(-port_dir.y, port_dir.x)
	return town_center - port_dir * a + side * b


## Thủ phủ: san nền khu phố trên (sau thị trấn cảng) trước khi dựng gì khác.
func _plan_city() -> void:
	for f: Array in [[100.0, -55.0, 72.0, 3.4], [100.0, 55.0, 72.0, 3.4], [140.0, 0.0, 62.0, 3.9],
			[175.0, -52.0, 70.0, 4.4], [175.0, 52.0, 70.0, 4.4], [215.0, 0.0, 52.0, 4.6]]:
		_flats.append([_cp(f[0], f[1]), float(f[2]), float(f[3])])
	_blocked.append([_cp(125.0, 0.0), 122.0])
	_blocked.append([_cp(20.0, 70.0), 28.0])
	_blocked.append([_cp(20.0, -70.0), 28.0])
	earth_zones.append([_cp(130.0, 0.0), 118.0, 96.0, Color(0.55, 0.47, 0.35), 0.8])
	_roads.append([_cp(44.0, 0.0), _cp(236.0, 0.0), 5.0])


## Nhà trong thủ phủ: kiểm đất như _house, thêm va chạm, ghi lại để _flush_city gộp theo cụm.
func _merge_house(lots: Array, l2: Vector2, yaw: float, W: int, D: int, floors: int, brick: bool, variant: int) -> bool:
	tag("merge_house")
	var fz := Vector2(sin(yaw), cos(yaw))
	var fx := Vector2(cos(yaw), -sin(yaw))
	var lo := 999.0
	var hi := -999.0
	for cx: float in [-0.5, 0.0, 0.5]:
		for cz: float in [-0.5, 0.0, 0.5]:
			var q := l2 + fx * (W * cx) + fz * (D * cz)
			var h := height_local(q.x, q.y)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	if lo < 1.3 or hi - lo > 1.9:
		return false
	var at := Vector3(l2.x, hi + 0.05, l2.y)
	lots.append([at, yaw, W, D, floors, brick, variant])
	var top := floors * 3.0
	_collide_box(Vector3(l2.x, hi + (top - 1.5) * 0.5, l2.y), Vector3(W + 0.3, top + 1.5, D + 0.3), yaw)
	(lots[-1] as Array).append(_note_home(at, yaw, W, D, floors, brick, variant, true))
	var rh := 0.57 * W + 1.45
	var hw := W * 0.5 + 0.7
	var hd := D * 0.5 + 0.3
	var roof := ConvexPolygonShape3D.new()
	roof.points = PackedVector3Array([
		Vector3(-hw, top - 0.45, -hd), Vector3(hw, top - 0.45, -hd), Vector3(0, top + rh, -hd),
		Vector3(-hw, top - 0.45, hd), Vector3(hw, top - 0.45, hd), Vector3(0, top + rh, hd),
	])
	_add_shape(roof, Transform3D(Basis(Vector3.UP, yaw), at))
	houses_built += 1
	return true


# ---------- Gộp mesh trên CPU ----------
# SurfaceTool.append_from đọc ngược dữ liệu đỉnh từ GPU mỗi lần gọi (rất chậm khi có cửa sổ: thủ phủ hơn
# trăm căn nhà mất ~2 giây). Ở đây mỗi model chỉ đọc một lần, "rã" thành tam giác rời trên CPU (soup),
# rồi ghép bằng phép nhân Transform3D * PackedVector3Array (chạy trong C++).
# Một soup = mảng bề mặt [khoá vật liệu, Material, đỉnh, pháp tuyến, uv].

static var _soup_cache := {}


static func _soup_from_arrays(arr: Array, xf: Transform3D, key: String, m: Material) -> Array:
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.deindex()
	var a := st.commit_to_arrays()
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nrm := PackedVector3Array()
	if a[Mesh.ARRAY_NORMAL] != null:
		nrm = a[Mesh.ARRAY_NORMAL]
	nrm.resize(verts.size())
	var uv := PackedVector2Array()
	if a[Mesh.ARRAY_TEX_UV] != null:
		uv = a[Mesh.ARRAY_TEX_UV]
	uv.resize(verts.size())
	return [key, m, xf * verts, Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * nrm, uv]


## Soup của một model (đọc GPU một lần rồi giữ lại). Khoá vật liệu như _append.
static func _piece_soup(path: String) -> Array:
	if _soup_cache.has(path):
		return _soup_cache[path]
	var out: Array = []
	for e: Array in _pieces(path):
		var mesh: Mesh = e[0]
		for s in mesh.get_surface_count():
			var m: Material = mesh.surface_get_material(s)
			var key := "mat%d" % s
			if m != null and m.resource_name != "":
				key = m.resource_name
				m = _village_remap(m)
				if path.begins_with(NATURE) and NATURE_MATS.has(key):
					m = _nature_mat(key)
					key = "nat_" + key
			out.append(_soup_from_arrays(mesh.surface_get_arrays(s), e[1], key, m))
	_soup_cache[path] = out
	return out


## Hộp không vát, UV theo mét * 0.5 (quy ước GeoKit) cho vật liệu GeoKit.mat(..., uv_m = 2).
static func _mbox_soup(key: String, mat: Material, size: Vector3, xf: Transform3D) -> Array:
	var src := GeoKit.box_arrays(size, 0.0)
	return [[key, mat, xf * (src[0] as PackedVector3Array), Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (src[1] as PackedVector3Array), src[2]]]


static func _box_soup(key: String, mat: Material, size: Vector3, xf: Transform3D) -> Array:
	var bm := BoxMesh.new()
	bm.size = size
	return [_soup_from_arrays(bm.get_mesh_arrays(), xf, key, mat)]


## Thêm soup vào bộ gom acc (khoá -> [Material, [mảng đỉnh...], [pháp tuyến...], [uv...]]).
static func _soup_add(acc: Dictionary, soup: Array, xf: Transform3D) -> void:
	var rot := Transform3D(xf.basis.orthonormalized(), Vector3.ZERO)
	for sf: Array in soup:
		var key: String = sf[0]
		if not acc.has(key):
			acc[key] = [sf[1], [], [], []]
		var a: Array = acc[key]
		(a[1] as Array).append(xf * (sf[2] as PackedVector3Array))
		(a[2] as Array).append(rot * (sf[3] as PackedVector3Array))
		(a[3] as Array).append(sf[4])


## Gộp bộ gom thành danh sách bề mặt (soup), để dùng lại như một model.
static func _soup_flatten(acc: Dictionary) -> Array:
	var out: Array = []
	for key: String in acc:
		var e: Array = acc[key]
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		for c: PackedVector3Array in e[1]:
			v.append_array(c)
		for c2: PackedVector3Array in e[2]:
			n.append_array(c2)
		for c3: PackedVector2Array in e[3]:
			uv.append_array(c3)
		out.append([key, e[0], v, n, uv])
	return out


## Dựng ArrayMesh từ bộ gom: mỗi vật liệu một bề mặt, gộp đỉnh trùng, tính tangent cho normal map.
static func _soup_commit(acc: Dictionary) -> ArrayMesh:
	return _soup_commit_many([acc])[0]


## Như _soup_commit cho nhiều bộ một lúc. Gộp đỉnh và tính tangent chiếm gần hết thời gian dựng phố lúc mở game,
## lại chỉ là tính toán trên mảng, nên chia cho các luồng phụ; tạo mesh vẫn ở luồng chính.
static func _soup_commit_many(accs: Array) -> Array:
	var meshes: Array = []
	var jobs: Array = []   # [thứ tự mesh, vật liệu, mảng đầu vào; luồng phụ thay bằng mảng đã gộp + tangent]
	for i in accs.size():
		meshes.append(ArrayMesh.new())
		for sf: Array in _soup_flatten(accs[i]):
			if (sf[2] as PackedVector3Array).is_empty():
				continue
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = sf[2]
			arr[Mesh.ARRAY_NORMAL] = sf[3]
			arr[Mesh.ARRAY_TEX_UV] = sf[4]
			jobs.append([i, sf[1], arr])
	if jobs.is_empty():
		return meshes
	var task := WorkerThreadPool.add_group_task(func(j: int) -> void:
		var st := SurfaceTool.new()
		st.create_from_arrays(jobs[j][2])
		st.index()
		st.generate_tangents()
		jobs[j][2] = st.commit_to_arrays(), jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	for job: Array in jobs:
		var mesh: ArrayMesh = meshes[int(job[0])]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, job[2])
		mesh.surface_set_material(mesh.get_surface_count() - 1, job[1])
	return meshes


## Như _soup_commit nhưng tính ở luồng phụ rồi gắn vào `mi` sau (GeoKit.async_jobs / finish_job).
static func _soup_later(mi: MeshInstance3D, acc: Dictionary) -> void:
	var job := {"mi": mi, "out": []}
	job["id"] = WorkerThreadPool.add_task(func() -> void:
		for sf: Array in _soup_flatten(acc):
			if (sf[2] as PackedVector3Array).is_empty():
				continue
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = sf[2]
			arr[Mesh.ARRAY_NORMAL] = sf[3]
			arr[Mesh.ARRAY_TEX_UV] = sf[4]
			var st := SurfaceTool.new()
			st.create_from_arrays(arr)
			st.index()
			st.generate_tangents()
			(job["out"] as Array).append([st.commit_to_arrays(), sf[1]]), false, "city_soup")
	(GeoKit.async_jobs as Array).append(job)


const CITY_CELL := 56.0     # nhà thủ phủ gộp theo ô vuông cạnh này
const CITY_NEAR := 95.0     # gần hơn (tính từ tâm ô) thì vẽ nhà chi tiết, xa hơn vẽ khối giản lược


## Gộp nhà thủ phủ theo ô: mỗi ô một mesh chi tiết (gần) và một mesh khối giản lược (xa, rất nhẹ).
## Hơn trăm căn nhà mà chỉ vài chục draw call, và chỉ ô gần camera mới tốn nhiều tam giác.
func _flush_city(lots: Array) -> void:
	var cells := {}
	for lot: Array in lots:
		var at: Vector3 = lot[0]
		var k := Vector2i(int(floor(at.x / CITY_CELL)), int(floor(at.z / CITY_CELL)))
		if not cells.has(k):
			cells[k] = []
		(cells[k] as Array).append(lot)
	var mids: Array = []
	var accs: Array = []
	for k2: Vector2i in cells:
		var mid := Vector3((k2.x + 0.5) * CITY_CELL, 0.0, (k2.y + 0.5) * CITY_CELL)
		var near_acc := {}
		var far_acc := {}
		for lot2: Array in cells[k2]:
			var xf := Transform3D(Basis(Vector3.UP, float(lot2[1])), (lot2[0] as Vector3) - mid)
			_soup_add(near_acc, city_house_soup(int(lot2[2]), int(lot2[3]), int(lot2[4]), bool(lot2[5]), int(lot2[6])), xf)
			_soup_add(far_acc, house_proxy_soup(int(lot2[2]), int(lot2[3]), int(lot2[4]), bool(lot2[5])), xf)
			if int(lot2[4]) >= 2 and HouseShell.ladder(int(lot2[6]), true):
				# AM2: thang bên hông cạnh cửa sổ lầu, nếu hông nhà còn thoáng.
				var side := xf.basis * Vector3(int(lot2[2]) * 0.5 + 0.2, 0, HouseShell.ladder_z(int(lot2[3]))) + (lot2[0] as Vector3)
				if clear_at(Vector2(side.x, side.z) + Vector2(xf.basis.x.x, xf.basis.x.z) * 0.62, 0.42):
					_house_ladder(Vector2(side.x, side.z), float(lot2[1]), float((lot2[0] as Vector3).y) - 0.05, int(lot2[4]) * 3.0)
			for sb: Array in _step_boxes(lot2[7]):
				_soup_add(near_acc, _box_soup("foundation", Settlement.m_stone(), sb[1], sb[0]), xf)
		HouseShell.put_cores(self, (cells[k2] as Array).map(func(q: Array) -> Dictionary: return q[7]), mid, CITY_NEAR + 12.0)
		mids.append(mid)
		accs.append(near_acc)
		accs.append(far_acc)
	# Đảo lớn dựng dần: mesh gắn sau, mỗi khung một cái (BigIsle._process), không chờ luồng phụ.
	var later := GeoKit.async_jobs != null
	var meshes: Array = [] if later else _soup_commit_many(accs)
	for c in mids.size():
		var near := MeshInstance3D.new()
		near.name = "CityNear"
		near.position = mids[c]
		near.visibility_range_end = CITY_NEAR
		near.visibility_range_end_margin = 10.0
		add_child(near)
		var far := MeshInstance3D.new()
		far.name = "CityFar"
		if later:
			_soup_later(near, accs[c * 2])
			_soup_later(far, accs[c * 2 + 1])
		else:
			near.mesh = meshes[c * 2]
			far.mesh = meshes[c * 2 + 1]
		far.position = mids[c]
		far.visibility_range_begin = CITY_NEAR
		far.visibility_range_begin_margin = 10.0
		far.visibility_range_end = 2600.0
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(far)


## Mái ngói phẳng (lăng trụ tam giác, ảnh ngói lặp lại) thay cho mái ngói 3D: nhẹ hơn ~3 nghìn tam giác / căn.
## Mái ngói: ảnh chụp ngói đất nung (GeoKit "roof_tile"), UV của _roof_soup tính theo mét * 0.5.
static func _roof_tile_mat() -> Material:
	return GeoKit.mat("roof_tile", Color(1.1, 1.01, 0.95), 1.0, 2.0, true)


## Hai mái dốc của nhà W x D (đỉnh mái theo trục Z), cùng dáng với khối va chạm mái. Trả về soup.
static func _roof_far_mat() -> StandardMaterial3D:
	if _mats.has("roof_far"):
		return _mats["roof_far"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.66, 0.30, 0.20)
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["roof_far"] = m
	return m


static func _roof_soup(W: int, D: int, top: float, key: String) -> Array:
	var hw := W * 0.5 + 0.55
	var hd := D * 0.5 + 0.35
	var y0 := top - 0.35
	var y1 := top + 0.57 * W + 1.3
	var slope := Vector2(hw, y1 - y0).length()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	for sx: float in [-1.0, 1.0]:
		var nn := Vector3(sx * (y1 - y0), hw, 0.0).normalized()
		var quad := [[Vector3(0.0, y1, -hd), Vector2(-hd, 0.0)], [Vector3(sx * hw, y0, -hd), Vector2(-hd, slope)], [Vector3(sx * hw, y0, hd), Vector2(hd, slope)],
			[Vector3(0.0, y1, -hd), Vector2(-hd, 0.0)], [Vector3(sx * hw, y0, hd), Vector2(hd, slope)], [Vector3(0.0, y1, hd), Vector2(hd, 0.0)]]
		# Mặt trước (chiều kim đồng hồ trong Godot) hướng ra ngoài, để vật liệu hai mặt không lật
		# pháp tuyến vào trong (mái tối sẫm) khi nhìn từ trên.
		for t in 2:
			var p0: Vector3 = quad[t * 3][0]
			var p1: Vector3 = quad[t * 3 + 1][0]
			var p2: Vector3 = quad[t * 3 + 2][0]
			if (p1 - p0).cross(p2 - p0).dot(nn) > 0.0:
				var tmp: Array = quad[t * 3 + 1]
				quad[t * 3 + 1] = quad[t * 3 + 2]
				quad[t * 3 + 2] = tmp
		for q: Array in quad:
			v.append(q[0])
			n.append(nn)
			uv.append((q[1] as Vector2) * 0.5)   # mét * 0.5 (quy ước GeoKit)
	return [[key, _roof_far_mat() if key == "far_roof" else _roof_tile_mat(), v, n, uv]]


## Nhà thủ phủ bản nhẹ: cửa gỗ đơn giản, ít ô cửa sổ hơn, mái ngói phẳng. Cùng cỡ với house_mesh.
static func city_house_soup(W: int, D: int, floors: int, brick_ground: bool, variant: int) -> Array:
	var key := "city_%d_%d_%d_%s_%d" % [W, D, floors, brick_ground, variant % 4]
	if _soup_cache.has(key):
		return _soup_cache[key]
	var acc := {}
	var V := VILLAGE
	for q: Array in HouseShell.plan(W, D, floors, brick_ground, variant, true):
		var xf := HouseShell.seg_xf(W, D, q)
		var kind: String = q[3]
		_soup_add(acc, _piece_soup(V + ("Wall_UnevenBrick_" if brick_ground and int(q[0]) == 0 else "Wall_Plaster_") + kind + ".gltf"), xf)
		if kind == "Door_Flat":
			_soup_add(acc, _piece_soup(V + "DoorFrame_Flat_WoodDark.gltf"), xf)
		elif kind == "Window_Wide_Flat":
			_soup_add(acc, _piece_soup(HouseShell.window_part(false) if q[5] != "" else V + "Window_Wide_Flat1.gltf"), xf)
			if q[4]:
				_soup_add(acc, _piece_soup(V + "WindowShutters_Wide_Flat_Open.gltf"), xf)
	for f in floors:
		for cx: float in [-1.0, 1.0]:
			for cz: float in [-1.0, 1.0]:
				_soup_add(acc, _piece_soup(V + "Corner_Exterior_Wood.gltf"), Transform3D(Basis(), Vector3(cx * W * 0.5, f * 3.0, cz * D * 0.5)))
	var top := floors * 3.0
	_soup_add(acc, _roof_soup(W, D, top, "roof_tile"), Transform3D.IDENTITY)
	_soup_add(acc, _piece_soup(V + "Roof_Front_Brick%d.gltf" % W), Transform3D(Basis(), Vector3(0, top, D * 0.5)))
	_soup_add(acc, _piece_soup(V + "Roof_Front_Brick%d.gltf" % W), Transform3D(Basis(Vector3.UP, PI), Vector3(0, top, -D * 0.5)))
	if variant % 3 == 0:
		_soup_add(acc, _piece_soup(V + "Prop_Chimney.gltf"), Transform3D(Basis(), Vector3(W * 0.24, top + W * 0.18, -D * 0.2)))
	_soup_add(acc, _box_soup("foundation", Settlement.m_stone(),
		Vector3(W + 0.7, 2.4, D + 0.7), Transform3D(Basis(), Vector3(0, -1.15, 0))), Transform3D.IDENTITY)
	var soup := _soup_flatten(acc)
	_soup_cache[key] = soup
	return soup


## Khối giản lược của một căn nhà (nhìn từ xa): thân nhà + đầu hồi + mái, vài chục tam giác.
static func house_proxy_soup(W: int, D: int, floors: int, brick: bool) -> Array:
	var key := "proxy_%d_%d_%d_%s" % [W, D, floors, brick]
	if _soup_cache.has(key):
		return _soup_cache[key]
	var top := floors * 3.0
	# Cùng ảnh chụp với nhà ở gần (VILLAGE_PHOTO, móng Settlement.m_stone); hộp UV theo mét -> uv_m = 2.
	var plaster := GeoKit.mat("plaster", VILLAGE_PHOTO["MI_Plaster"][1], 1.0, 2.0)
	var stone := GeoKit.mat("stone_old", VILLAGE_PHOTO["MI_UnevenBrick"][1], 1.0, 2.0)
	var found := GeoKit.mat("stone_wall", Color(1.0, 0.96, 0.90), 1.0, 2.0)
	var acc := {}
	if brick:
		_soup_add(acc, _mbox_soup("far_stone", stone, Vector3(W, 3.0, D), Transform3D(Basis(), Vector3(0, 1.5, 0))), Transform3D.IDENTITY)
		if floors > 1:
			_soup_add(acc, _mbox_soup("far_plaster", plaster, Vector3(W, top - 3.0, D), Transform3D(Basis(), Vector3(0, 3.0 + (top - 3.0) * 0.5, 0))), Transform3D.IDENTITY)
	else:
		_soup_add(acc, _mbox_soup("far_plaster", plaster, Vector3(W, top, D), Transform3D(Basis(), Vector3(0, top * 0.5, 0))), Transform3D.IDENTITY)
	_soup_add(acc, _mbox_soup("far_found", found, Vector3(W + 0.7, 2.4, D + 0.7), Transform3D(Basis(), Vector3(0, -1.15, 0))), Transform3D.IDENTITY)
	# Hai đầu hồi tam giác, cả hai chiều quấn (khỏi phải đoán mặt trước).
	var gv := PackedVector3Array()
	var gn := PackedVector3Array()
	var guv := PackedVector2Array()
	var y1 := top + 0.57 * W + 1.3
	for sz: float in [-1.0, 1.0]:
		var tri := [Vector3(-W * 0.5, top, sz * D * 0.5), Vector3(W * 0.5, top, sz * D * 0.5), Vector3(0, y1 - 0.3, sz * D * 0.5)]
		for p: Vector3 in [tri[0], tri[2], tri[1], tri[0], tri[1], tri[2]]:
			gv.append(p)
			gn.append(Vector3(0, 0, sz))
			guv.append(Vector2(p.x, p.y) * 0.5)
	_soup_add(acc, [["far_plaster", plaster, gv, gn, guv]], Transform3D.IDENTITY)
	_soup_add(acc, _roof_soup(W, D, top, "far_roof"), Transform3D.IDENTITY)
	var soup := _soup_flatten(acc)
	_soup_cache[key] = soup
	return soup


## Một đoạn tường thành đá từ a tới b (toạ độ cục bộ), bám địa hình theo từng khúc ~10 m, có lỗ châu mai.
func _city_wall(acc: Dictionary, a: Vector2, b: Vector2) -> void:
	tag("city_wall")
	var stone := Fort._stone_mat()
	var d := b - a
	var n := maxi(1, int(ceil(d.length() / 10.0)))
	var dir := d.normalized()
	var yaw := atan2(dir.x, dir.y)
	var seg := d.length() / n
	for i in n:
		var p := a + dir * (seg * (i + 0.5))
		var h0 := height_local(a.x + dir.x * seg * i, a.y + dir.y * seg * i)
		var h1 := height_local(a.x + dir.x * seg * (i + 1), a.y + dir.y * seg * (i + 1))
		var hm := height_local(p.x, p.y)
		var lo := minf(minf(h0, h1), hm)
		if lo < 0.9:
			continue
		var top := maxf(maxf(h0, h1), hm) + 6.5
		var bottom := lo - 3.0
		var mid := Vector3(p.x, (top + bottom) * 0.5, p.y)
		_soup_add(acc, _box_soup("wall", stone, Vector3(2.4, top - bottom, seg + 0.25), Transform3D(Basis(Vector3.UP, yaw), mid)), Transform3D.IDENTITY)
		_collide_box(mid, Vector3(2.4, top - bottom, seg + 0.25), yaw)
		var k := 0
		var t := 1.0
		while t < seg - 0.5:
			if k % 2 == 0:
				var q := a + dir * (seg * i + t)
				_soup_add(acc, _box_soup("wall", stone, Vector3(2.4, 1.1, 1.3), Transform3D(Basis(Vector3.UP, yaw), Vector3(q.x, top + 0.55, q.y))), Transform3D.IDENTITY)
			t += 1.3
			k += 1


func _city_tower(l2: Vector2, face: Vector2) -> void:
	tag("city_tower")
	var tw := MeshInstance3D.new()
	tw.mesh = fort_tower_mesh()
	tw.position = _lp(l2, 0.1)
	tw.rotation.y = atan2(face.x, face.y)
	tw.scale = Vector3.ONE * 1.25
	tw.visibility_range_end = 2600.0
	add_child(tw)
	_collide_box(_lp(l2, 7.5), Vector3(5.5, 17.0, 5.5), tw.rotation.y)


## Thủ phủ Đông Lam: khu phố trên sau thị trấn cảng, đại lộ, hai phố ngang, quảng trường, dinh trấn thủ,
## tường thành có cổng, bến phụ. Gọi sau _build_port (thị trấn cảng là khu phố dưới).
func _build_city() -> void:
	var out := port_dir
	var side := Vector2(-out.y, out.x)
	var yaw_out := atan2(out.x, out.y)
	var lots: Array = []
	var walls_acc := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = int(def["seed"]) * 7 + 3
	# Đường: đại lộ từ sau quán rượu tới cổng thành, hai phố vòng qua quán, hai phố ngang.
	_road_strip([_cp(46.0, 0.0), _cp(238.0, 0.0)], 6.0)
	for sx: float in [-1.0, 1.0]:
		_road_strip([_cp(12.0, 9.0 * sx), _cp(46.0, 9.0 * sx), _cp(54.0, 2.5 * sx)], 3.2)
	_road_strip([_cp(130.0, -88.0), _cp(130.0, 88.0)], 4.5)
	_road_strip([_cp(192.0, -88.0), _cp(192.0, 88.0)], 4.5)
	_plaza(_cp(161.0, 0.0), 13.0)
	# Nhà dọc đại lộ, mặt tiền quay vào đường.
	var variant := 20
	var a := 62.0
	while a < 226.0:
		if absf(a - 130.0) < 9.0 or absf(a - 192.0) < 9.0 or absf(a - 161.0) < 17.0:
			a += 4.0
			continue
		for sx2: float in [-1.0, 1.0]:
			var W: int = [4, 4, 6][rng.randi() % 3]
			var D: int = [6, 8][rng.randi() % 2]
			var face := -side * sx2
			var hp := _cp(a, sx2 * (4.6 + D * 0.5))
			_merge_house(lots, hp, atan2(face.x, face.y), W, D, 1 + rng.randi() % 3, rng.randf() < 0.45, variant)
			variant += 1
		a += 9.0
	# Nhà dọc hai phố ngang, mặt tiền quay vào phố.
	for street: float in [130.0, 192.0]:
		for sb: float in [-1.0, 1.0]:
			var b := 17.0
			while b < 84.0:
				for sa: float in [-1.0, 1.0]:
					var W2: int = [4, 6][rng.randi() % 2]
					var face2 := out * sa
					var hp2 := _cp(street + sa * 6.6, sb * b)
					_merge_house(lots, hp2, atan2(face2.x, face2.y), W2, 6, 1 + rng.randi() % 2, rng.randf() < 0.4, variant)
					variant += 1
				b += 9.5
	# Phố sát tường thành hai bên, chạy từ gần bến vào tới cổng hông.
	for sw: float in [-1.0, 1.0]:
		_road_strip([_cp(10.0, sw * 64.0), _cp(124.0, sw * 64.0), _cp(130.0, sw * 70.0)], 3.6)
		var wa := 18.0
		while wa < 118.0:
			for inner: float in [-1.0, 1.0]:
				var W3: int = [4, 6][rng.randi() % 2]
				var face3 := side * sw * inner
				var hp3 := _cp(wa, sw * (64.0 - inner * 6.4))
				_merge_house(lots, hp3, atan2(face3.x, face3.y), W3, 6, 1 + rng.randi() % 2, rng.randf() < 0.5, variant)
				variant += 1
			wa += 10.5
	# Kho hàng ven bến, hai bên thị trấn cảng.
	for sx3: float in [-1.0, 1.0]:
		for k in 2:
			_merge_house(lots, _cp(-12.0 + k * 13.0, sx3 * 62.0), yaw_out, 6, 8, 1, true, variant)
			variant += 1
	# Nhà hội thương nhân bên quảng trường (AF3: vào được, scripts/halls.gd), hai tháp canh hai bên.
	var pface := -side
	var gb := GeoKit.Batch.new(_lp(_cp(161.0, 24.0)))
	EuroProps.guild_hall(self, gb, _cp(161.0, 24.5), pface, 12.0, 8.0)
	gb.flush(self, "GuildHall", 2600.0, true)
	_city_tower(_cp(148.0, 22.0), pface)
	_city_tower(_cp(174.0, 22.0), pface)
	_add_prop("flag-high", _lp(_cp(161.0, 13.0)), atan2(pface.x, pface.y), 2.6, 0.25, 7.0)
	# Chợ bên kia quảng trường.
	_stall(_cp(155.0, -18.0), atan2(side.x, side.y), "crop_pumpkin")
	_stall(_cp(167.0, -18.0), atan2(side.x, side.y), "crops_wheatStageB")
	_stall(_cp(161.0, -24.0), atan2(side.x, side.y), "pot_large")
	# Tường thành: hai cánh chạy từ gần bờ vào, tường sau có cổng; cổng hông ở phố ngang 130.
	var walls := [
		[_cp(-18.0, -92.0), _cp(122.0, -92.0)], [_cp(138.0, -92.0), _cp(236.0, -92.0)],
		[_cp(-18.0, 92.0), _cp(122.0, 92.0)], [_cp(138.0, 92.0), _cp(236.0, 92.0)],
		[_cp(236.0, -92.0), _cp(236.0, -9.0)], [_cp(236.0, 9.0), _cp(236.0, 92.0)],
	]
	for wl: Array in walls:
		_city_wall(walls_acc, wl[0], wl[1])
	for tp: Array in [[-18.0, -92.0], [-18.0, 92.0], [236.0, -92.0], [236.0, 92.0], [236.0, -11.0], [236.0, 11.0],
			[120.0, -92.0], [140.0, -92.0], [120.0, 92.0], [140.0, 92.0], [55.0, -92.0], [55.0, 92.0]]:
		var tl := _cp(tp[0], tp[1])
		if height_local(tl.x, tl.y) > 1.0:
			_city_tower(tl, -out)
	_flush_city(lots)
	var mi := MeshInstance3D.new()
	mi.name = "CityWalls"
	mi.mesh = _soup_commit(walls_acc)
	mi.visibility_range_end = 2600.0
	add_child(mi)
	# Đèn đường dọc đại lộ.
	var la := 60.0
	while la < 232.0:
		for sx4: float in [-1.0, 1.0]:
			_lamp(_cp(la, sx4 * 3.9))
		la += 26.0
	# Bến phụ hai bên cầu tàu chính: cầu gỗ ngắn, xuồng neo.
	var wood := _wood_mat()
	for sx5: float in [-1.0, 1.0]:
		var o0 := shore_r - 10.0
		var o1 := shore_r + 26.0
		var mid := out * ((o0 + o1) * 0.5) + side * (40.0 * sx5)
		_box(Vector3(mid.x, PIER_Y - 0.2, mid.y), Vector3(4.0, 0.4, o1 - o0), yaw_out, wood)
		var kk := o0 + 6.0
		while kk <= o1:
			for px: float in [-1.0, 1.0]:
				var pp := out * kk + side * (40.0 * sx5 + 1.8 * px)
				_box(Vector3(pp.x, -3.5, pp.y), Vector3(0.4, 11.5, 0.4), yaw_out, wood, false)
			kk += 8.0
		for j in 2:
			var bq := out * (o1 - 6.0 - j * 11.0) + side * (40.0 * sx5 + 4.6)
			_add_prop("boat-row-large", Vector3(bq.x, 0.25, bq.y), yaw_out + PI * 0.5 + rng.randf_range(-0.2, 0.2), 1.7)
		for j2 in 3:
			var cq := out * (o0 + 4.0 + j2 * 7.0) + side * (40.0 * sx5 - 1.0)
			_add_prop(["barrel", "crate", "crate-bottles"][j2], Vector3(cq.x, PIER_Y, cq.y), rng.randf() * TAU, 0.9, 0.6, 1.2)
	# Người trong thành.
	_add_npc(_cp(241.0, 6.5), "guard", "Lính gác cổng thành", "guard", [
		"Đây là cổng sau của Lam Hải. Ra ngoài là đồi núi, đi bộ thì cẩn thận.",
		"Thành có ba cổng. Đêm xuống đóng cổng hông, chỉ mở cổng sau.",
	])
	_add_npc(_cp(130.0, 96.0), "guard", "Lính gác cổng hông", "guard", [
		"Đường ven biển chạy về phía đông nam tới làng Bãi Dài.",
	])
	_add_npc(_cp(156.0, 12.0), "merchant", "Quan thị chính", "villager", [
		"Lam Hải là kinh đô của Đông Lam. Bến này đón cả tàu buôn Bạch Hải.",
		"Xích Thạch đang gây chiến ngoài khơi. Ai đánh chìm tàu Xích Thạch, triều đình đều ghi công.",
	])
	_add_npc(_cp(163.0, -13.0), "villager", "Bà bán vải", "villager", [
		"Vải lanh Lam Hải đi khắp các đảo. Ở đây rẻ hơn ngoài khơi nhiều.",
	])
	_add_npc(_cp(100.0, -4.0), "villager", "Cậu bé đưa thư", "villager", [
		"Trên núi phía sau thành có rừng sâu lắm. Cha cháu bảo đừng vào một mình.",
	])


## Làng chài trên bờ lục địa: vài căn nhà quanh sân, cầu gỗ, xuồng, giàn phơi cá, ruộng nhỏ.
func _build_village() -> void:
	var vc: Vector2 = _special["village"][0]
	var dir: Vector2 = _special["village"][1]
	var shore: float = _special["village"][2]
	var side := Vector2(-dir.y, dir.x)
	var yaw_out := atan2(dir.x, dir.y)
	var variant := int(def["seed"])
	var lots: Array = []
	for deg: float in [-105.0, -62.0, -22.0, 22.0, 62.0, 105.0]:
		var off := (-dir).rotated(deg_to_rad(deg)) * _rng.randf_range(16.5, 19.5)
		var p := vc + off
		var face := -off.normalized()
		_merge_house(lots, p, atan2(face.x, face.y), 4, [4, 6][_rng.randi() % 2], 1 + (1 if _rng.randf() < 0.25 else 0), _rng.randf() < 0.3, variant)
		variant += 1
	_flush_city(lots)
	_campfire(_lp(vc, 0.25))
	_place(SURVIVAL + "campfire-pit.glb", _lp(vc), 0.0, 5.0, 0.7, 0.5)
	for i in 3:
		var a2 := 0.6 + i * 2.1
		_place(NATURE + "log.glb", _lp(vc + Vector2(cos(a2), sin(a2)) * 2.7), -a2, 4.5)
	_lamp(vc + dir * 9.0 + side * 3.0)
	_lamp(vc - dir * 10.0 - side * 4.0)
	# Cầu gỗ ra biển + xuồng.
	var wood := _wood_mat()
	var p0 := shore - 10.0
	var p1 := shore + 24.0
	var mid := dir * ((p0 + p1) * 0.5) + side * 12.0
	_box(Vector3(mid.x, PIER_Y - 0.2, mid.y), Vector3(3.0, 0.4, p1 - p0), yaw_out, wood)
	var k := p0 + 5.0
	while k <= p1:
		for sx: float in [-1.0, 1.0]:
			var pp := dir * k + side * (12.0 + 1.3 * sx)
			_box(Vector3(pp.x, -3.5, pp.y), Vector3(0.35, 11.5, 0.35), yaw_out, wood, false)
		k += 7.0
	for j in 2:
		var bq := dir * (p1 - 4.0 - j * 9.0) + side * (15.5 + j * 0.6)
		_add_prop("boat-row-small", Vector3(bq.x, 0.3, bq.y), yaw_out + PI * 0.5 + _rng.randf_range(-0.3, 0.3), 1.8)
	var beach := dir * (shore - 3.0) - side * 10.0
	_add_prop("boat-row-large", _lp(beach, 0.15), yaw_out + 0.4, 1.6)
	# Giàn phơi cá, thùng.
	for i2 in 3:
		var q := vc + dir * 14.0 - side * (8.0 + i2 * 4.0)
		_place(SURVIVAL + "campfire-fishing-stand.glb", _lp(q), yaw_out, 4.5)
		_place(SURVIVAL + "fish-large.glb", _lp(q, 1.1), yaw_out + 0.5, 3.0)
	_add_prop("barrel", _lp(vc + dir * 12.0 + side * 5.0), 0.3, 1.0, 0.6, 1.2)
	_add_prop("crate", _lp(vc + dir * 12.5 + side * 6.6), 0.8, 0.95, 0.6, 1.2)
	# Ruộng ngô sau làng, rào gỗ.
	var field := vc - dir * 34.0
	if height_local(field.x, field.y) > 2.0:
		for r in 5:
			for c in 7:
				var fq := field + side * (c * 2.6 - 7.8) + dir * (r * 2.6 - 5.2)
				_mm_add(NATURE + ("crops_cornStageD" if r % 2 == 0 else "crops_wheatStageB") + ".glb", _lp(fq, -0.05), _rng.randf() * TAU, 3.2)
		_fence_line(field - side * 10.5 - dir * 7.5, field + side * 10.5 - dir * 7.5)
		_blocked.append([field, 13.0])
	var names := ["Ông lão chài", "Cô gái vá lưới", "Anh đóng xuồng"]
	var lines := [
		["Mùa này cá thu chạy gần bờ. Sáng sớm ra khơi là đầy thuyền.", "Hải quân Đông Lam ghé đây lấy nước ngọt mỗi tuần."],
		["Lưới rách vì đá ngầm ngoài mũi. Thuyền lớn đi qua đó phải coi chừng."],
		["Gỗ trên núi tốt lắm, nhưng vào rừng sâu thì dễ lạc.", "Đi dọc bờ biển là tới Lam Hải, kinh đô của Đông Lam."],
	]
	for i3 in 3:
		var np := vc + (-dir).rotated(deg_to_rad(-40.0 + i3 * 40.0)) * 8.0
		_add_npc(np, "sailor" if i3 == 2 else "villager", names[i3], "villager", lines[i3])
