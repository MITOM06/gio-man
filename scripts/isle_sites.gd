class_name IsleSites
extends RefCounted
## AM1 (27/12): thêm làng, trại, công trình, tàn tích trên các đảo đang có: xóm nhà (nhà thật, cạy cửa vào được), cối xay
## gió, nhà nguyện hoang có nghĩa địa, trại đốn gỗ, vườn cam, lò gốm, ruộng muối.
## - plan(isl): gọi từ Island.setup trước khi dựng đất. Chọn khoảnh phẳng còn trống, san nền, chừa chỗ, vạch lối mòn.
## - build(isl): dựng hình một lần cùng đảo (đảo lo va chạm, lưới chướng ngại nên thú, người, cỏ cây đều né).
## - Người và đồ nhặt: Waysides dựng khi người chơi tới gần, dùng chung với các nơi ven đường trên lục địa.
## Cối xay, nhà nguyện, trại gỗ chỉ dùng OutpostKit nên Waysides dựng được cả trên lục địa (windmill, chapel, logging).
## Toạ độ cục bộ mỗi nơi: gốc = tâm sân, +Z = cổng vào.

const FLAT_K := 0.62          # Island._apply_flats phẳng hẳn trong chừng này phần bán kính san
const SITES := {
	"lang_may_trang": {"name": "Làng Mây Trắng", "isl": "may_trang", "kind": "lang", "r": 26.0},
	"lang_doi_sao": {"name": "Làng Đồi Sao", "isl": "sao_hom", "kind": "lang", "r": 26.0},
	"lang_chan_troi": {"name": "Làng Chân Trời", "isl": "chan_troi", "kind": "lang", "r": 26.0},
	"coi_xay_bm": {"name": "Cối xay Bình Minh", "isl": "binh_minh", "kind": "coi_xay", "r": 17.0},
	"coi_xay_tb": {"name": "Cối xay Thạch Bàn", "isl": "thach_ban", "kind": "coi_xay", "r": 17.0},
	"coi_xay_nb": {"name": "Cối xay Ngọc Bích", "isl": "ngoc_bich", "kind": "coi_xay", "r": 17.0},
	"nha_nguyen_bm": {"name": "Nhà nguyện Ba Mỏm", "isl": "ba_mom", "kind": "nha_nguyen", "r": 16.0},
	"nha_nguyen_hy": {"name": "Nhà nguyện Hải Yến", "isl": "hai_yen", "kind": "nha_nguyen", "r": 16.0},
	"nha_nguyen_gb": {"name": "Nhà nguyện Gió Bấc", "isl": "gio_bac", "kind": "nha_nguyen", "r": 16.0},
	"trai_go_cv": {"name": "Trại gỗ Cá Voi", "isl": "ca_voi", "kind": "trai_go", "r": 17.0},
	"trai_go_cb": {"name": "Trại gỗ Cột Buồm", "isl": "cot_buom", "kind": "trai_go", "r": 17.0},
	"vuon_cam_sh": {"name": "Vườn cam San Hô", "isl": "san_ho", "kind": "vuon_cam", "r": 17.0},
	"vuon_cam_hh": {"name": "Vườn cam Hoàng Hôn", "isl": "hoang_hon", "kind": "vuon_cam", "r": 17.0},
	"lo_gom_gh": {"name": "Lò gốm Gành Hến", "isl": "ganh_hen", "kind": "lo_gom", "r": 17.0},
	"ruong_muoi_ce": {"name": "Ruộng muối Chim Én", "isl": "chim_en", "kind": "ruong_muoi", "r": 17.0, "coast": true},
	"ruong_muoi_dx": {"name": "Ruộng muối Dừa Xiêm", "isl": "dua_xiem", "kind": "ruong_muoi", "r": 17.0, "coast": true},
	# AN3: đồn điền có kho khoá (scripts/plantation.gd)
	"don_dien_cv": {"name": "Đồn điền Cá Voi", "isl": "ca_voi", "kind": "don_dien", "r": 30.0},
	"don_dien_tb": {"name": "Đồn điền Thạch Bàn", "isl": "thach_ban", "kind": "don_dien", "r": 30.0},
	"don_dien_mt": {"name": "Đồn điền Mây Trắng", "isl": "may_trang", "kind": "don_dien", "r": 30.0},
	"don_dien_sm": {"name": "Đồn điền Sương Mù", "isl": "suong_mu", "kind": "don_dien", "r": 30.0},
	# AT4.6: cảng mới, mỗi đảo một nghề
	"nha_nguyen_sm": {"name": "Nhà nguyện Sao Mai", "isl": "sao_mai", "kind": "nha_nguyen", "r": 16.0},
	"coi_xay_cb": {"name": "Cối xay Cánh Buồm", "isl": "canh_buom", "kind": "coi_xay", "r": 17.0},
	"vuon_cam_nv": {"name": "Vườn cam Nắng Vàng", "isl": "nang_vang", "kind": "vuon_cam", "r": 17.0},
	"trai_go_dt": {"name": "Trại gỗ Đá Trắng", "isl": "da_trang", "kind": "trai_go", "r": 17.0},
	"lo_gom_cm": {"name": "Lò gốm Chân Mây", "isl": "chan_may", "kind": "lo_gom", "r": 17.0},
	# AS2: mỗi đảo nhỏ một nơi riêng, dựng ở scripts/small_isles.gd. cape = trên gờ đất cao y mét sát biển, cổng quay vào đảo.
	"tram_den": {"name": "Trạm đèn Đảo Đèn Khuya", "isl": "den_khuya", "kind": "small", "r": 19.0, "cape": 10.0},
	"nha_cach_ly": {"name": "Nhà cách ly Cờ Vàng", "isl": "co_vang", "kind": "small", "r": 27.0},
	"mo_da_phien": {"name": "Mỏ đá phiến", "isl": "da_phien", "kind": "small", "r": 26.0, "hill": 9.0},
	"xom_vo_tau": {"name": "Xóm Vỏ Tàu", "isl": "mac_can", "kind": "small", "r": 24.0, "coast": true, "inward": true},
	"thap_gay": {"name": "Tháp canh gãy", "isl": "thap_gay", "kind": "small", "r": 17.0, "cape": 14.0},
	"xom_khoi_ca": {"name": "Xóm Hun Khói", "isl": "khoi_ca", "kind": "small", "r": 26.0, "coast": true},
}

## Chỗ đã chọn: id -> {pos (toàn cục, mặt sân), yaw, isle, c, r, people, items}. Ghi lại mỗi lần đảo dựng.
static var spots := {}

var isl: Island
var id := ""
var k: OutpostKit               # dựng theo khung của nơi này
var ib: GeoKit.Batch            # khối lớn, toạ độ đảo (cho EuroProps, TownProps)
var sb: GeoKit.Batch            # đồ vặt, toạ độ đảo
var c := Vector2.ZERO
var yaw := 0.0
var rng := RandomNumberGenerator.new()
var out := {"people": [], "items": []}


# ================= Chọn chỗ =================

static func plan(island: Island) -> void:
	var iid := str(island.def.get("id", ""))
	for sid: String in SITES:
		var s: Dictionary = SITES[sid]
		if str(s["isl"]) != iid:
			continue
		spots.erase(sid)
		var f := {}
		for relax: float in [1.0, 1.5, 2.2]:
			f = _pick_cape(island, float(s["r"]), float(s["cape"]), relax) if s.has("cape") else _pick(island, float(s["r"]), bool(s.get("coast", false)), relax)
			if not f.is_empty():
				break
		if f.is_empty():
			push_warning("IsleSites: không tìm được chỗ cho %s trên %s" % [sid, iid])  # no-tr
			continue
		var r := float(s["r"])
		var at: Vector2 = f["c"]
		var y := float(f["y"])
		var front := at.normalized() if at.length() > 1.0 else Vector2.RIGHT
		if island.has_port:
			front = (island.town_center - at).normalized()
		elif s.has("cape") or bool(s.get("inward", false)):
			front = -front
		if s.has("cape"):          # dốc thoải từ trong đảo lên gờ đất, phía biển để dốc đứng
			island._flats.append([at + front * r * 1.5, r * 2.1, lerpf(float(f["in"]), y, 0.5)])
		island._flats.append([at, r * 1.02 / FLAT_K, y])
		if s.has("hill"):          # sườn đồi sau lưng, dốc đứng ngay mép sân (mỏ đá khoét vào đây)
			# Hai gò kề nhau cho đủ bề ngang; chân dốc nằm trong lòng vách bậc thang, không thì tầng trên treo lơ lửng phía sau.
			for sx: float in [-11.0, 11.0]:
				island._flats.append([at - front * 59.5 + front.orthogonal() * sx, 42.0, y + float(s["hill"]), 0.726])
		island._blocked.append([at, r + 5.0])
		# Lối mòn: đảo có cảng thì nối về phía phố, đảo hoang thì ra tới bìa rừng.
		var end := at + front * (r + 24.0)
		if island.has_port and at.distance_to(island.town_center) < 230.0:
			end = island.town_center - front * (Island.TOWN_R * 0.6)
		island._roads.append([at + front * (r * 0.4), end, 4.0])
		if str(s["kind"]) not in ["nha_nguyen", "ruong_muoi"]:
			island._camp_yards.append([at, front])
		spots[sid] = {"pos": Vector3(island.position.x + at.x, y, island.position.z + at.y), "yaw": atan2(front.x, front.y),
			"isle": island, "c": at, "r": r, "people": [], "items": []}


static func _pick(island: Island, r: float, coast: bool, relax: float) -> Dictionary:
	var best := {}
	var best_s := -1e9
	for i in 48:
		var dir := Vector2.from_angle(TAU * i / 48.0)
		var sh := island._find_shore(dir, true)
		var dists: Array = [sh - r - 5.0, sh - r - 9.0, sh - r - 14.0] if coast else []
		if not coast:
			for fr: float in [0.0, 0.2, 0.32, 0.44, 0.56, 0.68]:
				dists.append(minf(sh * fr, sh - r - 14.0))
		for d: float in dists:
			var at := dir * d
			if d < 0.0 or island._is_blocked(at, r * (1.5 if relax < 1.4 else 1.15) + 3.0):
				continue
			if island.has_port and at.distance_to(island.town_center) < Island.TOWN_R + r + 14.0:
				continue
			var h := island.height_local(at.x, at.y)
			if h < (1.6 if coast else 3.6) or h > 26.0:
				continue
			var lo := h
			var hi := h
			var sum := h
			var ok := true
			for j in 12:
				var q := at + Vector2.from_angle(TAU * j / 12.0) * r * (1.0 if j % 3 != 0 else 0.55)
				var hq := island.height_local(q.x, q.y)
				lo = minf(lo, hq)
				hi = maxf(hi, hq)
				sum += hq
				if hi - lo > 5.0 * relax or lo < (0.7 if coast else 2.4):
					ok = false
					break
			if not ok:
				continue
			var s := -(hi - lo) * 2.0 - absf(h - (2.4 if coast else 9.0)) * (1.0 if coast else 0.12)
			if island.has_port:
				s -= at.distance_to(island.town_center) * 0.015
			if s > best_s:
				best_s = s
				best = {"c": at, "y": maxf(sum / 13.0, 1.9 if coast else 3.0)}
	return best


## Gờ đất cao sát biển (hải đăng, tháp canh): đất phía trong đảo thoải, phía biển đổ dốc.
static func _pick_cape(island: Island, r: float, y: float, relax: float) -> Dictionary:
	var best := {}
	var best_s := -1e9
	for i in 48:
		var dir := Vector2.from_angle(TAU * i / 48.0)
		var sh := island._find_shore(dir, true)
		var at := dir * (sh - r * 1.45)
		if island._is_blocked(at, r + 3.0):
			continue
		var lo := 99.0
		var hi := -99.0
		var sum := 0.0
		for j in 7:
			var q := at - dir.rotated((j - 3) * 0.3) * r * 2.4
			var h := island.height_local(q.x, q.y)
			lo = minf(lo, h)
			hi = maxf(hi, h)
			sum += h / 7.0
		if lo < 2.0 or hi - lo > 7.0 * relax:
			continue
		var prom := sh - (island._find_shore(dir.rotated(0.2), true) + island._find_shore(dir.rotated(-0.2), true)) * 0.5
		var s := prom * 0.4 - (hi - lo) - absf(sum - y * 0.6)
		if s > best_s:
			best_s = s
			best = {"c": at, "y": y, "in": sum}
	return best


# ================= Dựng =================

static func build(island: Island) -> void:
	var iid := str(island.def.get("id", ""))
	for sid: String in SITES:
		if str(SITES[sid]["isl"]) == iid and spots.has(sid):
			var b := IsleSites.new()
			b._go(island, sid)


func _go(island: Island, sid: String) -> void:
	isl = island
	id = sid
	var sp: Dictionary = spots[sid]
	c = sp["c"]
	yaw = float(sp["yaw"])
	rng.seed = hash(sid)
	var y := float((sp["pos"] as Vector3).y)
	var root := Node3D.new()
	root.name = "Noi_" + sid
	isl.add_child(root)
	root.position = Vector3(c.x, y, c.y)
	root.rotation.y = yaw
	var xf := root.transform
	k = OutpostKit.new().setup(isl, root, func(at: Vector2) -> float:
		var q := xf * Vector3(at.x, 0, at.y)
		return isl._mesh_height(q.x, q.z) - y, Vector3.ZERO, hash(sid))
	k.to_isl = xf
	k.solid = func(at: Vector3, size: Vector3, yw: float) -> void: isl._collide_box(xf * at, size, yw + yaw)
	ib = GeoKit.Batch.new(root.position)
	sb = GeoKit.Batch.new(root.position)
	match str(SITES[sid]["kind"]):
		"lang":
			_village()
		"coi_xay":
			windmill(k, out, hash(sid))
		"nha_nguyen":
			chapel(k, out, hash(sid))
		"trai_go":
			logging(k, out, hash(sid))
		"vuon_cam":
			_grove()
		"lo_gom":
			_pottery()
		"ruong_muoi":
			_salt()
		"don_dien":
			Plantation.raise(self)
		"small":
			SmallIsles.raise(self)
	k.flush("Noi")
	# Nét riêng của đảo nhỏ (tháp, vỏ tàu, cần cẩu) phải thấy được từ ngoài biển.
	ib.flush(isl, "Noi_" + sid + "_lon", 1300.0 if str(SITES[sid]["kind"]) == "small" else 620.0, true)
	sb.flush(isl, "Noi_" + sid + "_nho", 160.0, false)
	sp["people"] = out["people"]
	sp["items"] = out["items"]
	isl.built_spots.append([c, float(sp["r"]) + 1.0])


## Điểm, hướng cục bộ -> toạ độ đảo.
func _p(x: float, z: float) -> Vector2:
	return c + Vector2(x, z).rotated(-yaw)


func _d(x: float, z: float) -> Vector2:
	return Vector2(x, z).rotated(-yaw)


static func _person(o: Dictionary, at: Vector2, face: Vector2, outfit: String, nm: String, lines: Array) -> void:
	(o["people"] as Array).append([at, face, outfit, nm, lines])


static func _item(o: Dictionary, at: Vector3, text: String, gold: int, say: String, extra := "") -> void:
	(o["items"] as Array).append([at, text, gold, say, extra])


static func _solid(kit: OutpostKit, m: Material, size: Vector3, pos: Vector3, yw := 0.0, bevel := 0.04, solid := true) -> void:
	kit.bt.box(m, size, Transform3D(Basis(Vector3.UP, yw), pos), bevel)
	if solid:
		kit.col_box(pos, size, yw)


## Rào gỗ hai thanh từ a tới b.
static func _rail(kit: OutpostKit, a: Vector2, b: Vector2) -> void:
	kit.isl.tag("rao_go")
	var n := int(a.distance_to(b) / 2.2) + 1
	for i in n + 1:
		var q := a.lerp(b, float(i) / n)
		kit.bt.cyl(OutpostKit.m_bark(), kit.p3(q, -0.3), kit.p3(q, 1.0), 0.08, 0.07, 7)
	for y: float in [0.5, 0.88]:
		kit.bt.beam(OutpostKit.m_timber(), kit.p3(a, y), kit.p3(b, y), 0.07, 0.1)
	var d := b - a
	kit.col_box(kit.p3((a + b) * 0.5, 0.55), Vector3(0.12, 1.1, d.length()), atan2(d.x, d.y))


## Gốc cây đã đốn.
static func _stump(kit: OutpostKit, at: Vector2, r: float, h: float) -> void:
	kit.isl.tag("goc_cay")
	kit.bt.cyl(OutpostKit.m_bark(), kit.p3(at, -0.25), kit.p3(at, h), r * 1.18, r, 9)
	kit.bt.cyl(OutpostKit.m_cut(), kit.p3(at, h), kit.p3(at, h + 0.012), r * 0.93, r * 0.93, 9)
	kit.col_box(kit.p3(at, h * 0.5), Vector3(r * 1.8, h, r * 1.8), 0.0)


## Khúc gỗ tròn nằm từ a tới b, hai đầu lộ mặt cưa.
static func _log(kit: OutpostKit, a: Vector3, b: Vector3, r: float) -> void:
	var d := (b - a).normalized()
	kit.bt.cyl(OutpostKit.m_bark(), a, b, r, r * 0.94, 10)
	kit.bt.cyl(OutpostKit.m_cut(), a - d * 0.012, a, r * 0.92, r * 0.92, 10)
	kit.bt.cyl(OutpostKit.m_cut(), b, b + d * 0.012, r * 0.87, r * 0.87, 10)


# ---------- Cối xay gió ----------

## Bốn cánh quay chậm quanh trục Z của chính nó.
class Sails extends Node3D:
	func _process(delta: float) -> void:
		rotate_object_local(Vector3.BACK, delta * 0.42)


static func windmill(kit: OutpostKit, o: Dictionary, seed_: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var bt := kit.bt
	var isle := kit.isl
	const H := 9.0
	var base := kit.p3(Vector2(-6.0, -6.0))
	var white := Settlement.m_white()
	var dark := TownProps.mat("wood_dark")
	isle.tag("coi_xay")
	TownProps.put(bt, white, TownProps.lathe("am1_mill", [Vector2(3.3, -0.6), Vector2(3.3, 0.55), Vector2(3.3, 0.55), Vector2(3.1, 0.62), Vector2(2.25, H),
		Vector2(2.25, H), Vector2(2.5, H + 0.06), Vector2(2.5, H + 0.3), Vector2(2.5, H + 0.3), Vector2(0.0, H + 0.3)], 24), Transform3D(Basis(), base))
	TownProps.put(bt, dark, TownProps.lathe("am1_mill_cap", [Vector2(2.62, 0.0), Vector2(2.62, 0.22), Vector2(2.62, 0.22), Vector2(2.35, 0.95), Vector2(1.55, 1.9),
		Vector2(0.7, 2.5), Vector2(0.0, 2.7)], 20), Transform3D(Basis(), base + Vector3(0, H + 0.3, 0)))
	# Thân tròn: bốn hộp xoay chồng thành tám cạnh.
	for j in 4:
		kit.col_box(base + Vector3(0, H * 0.5, 0), Vector3(3.2 * 0.765, H + 1.0, 3.2 * 1.848), PI * 0.25 * j)
	var rad := func(y: float) -> float: return lerpf(3.1, 2.25, (y - 0.62) / (H - 0.62))
	# Cửa gỗ có khung đá, bậc đá.
	_solid(kit, Settlement.m_stone(), Vector3(1.6, 2.5, 0.5), base + Vector3(0, 1.1, 2.95), 0.0, 0.05)
	bt.box(TownProps.mat("wood_old"), Vector3(1.05, 2.1, 0.1), Transform3D(Basis(), base + Vector3(0, 1.1, 3.2)), 0.02)
	for y: float in [0.55, 1.65]:
		bt.box(Settlement.m_iron(), Vector3(0.95, 0.07, 0.04), Transform3D(Basis(), base + Vector3(0, y, 3.26)), 0.01)
	_solid(kit, Settlement.m_stone(), Vector3(1.8, 0.4, 0.8), base + Vector3(0, -0.08, 3.6), 0.0, 0.04)
	for e: Array in [[4.0, 0.0], [6.7, 0.0], [3.6, 1.9], [6.2, 2.6], [4.4, -1.7], [6.5, -2.4]]:
		var y: float = e[0]
		var bs := Basis(Vector3.UP, float(e[1]))
		var rr: float = rad.call(y)
		bt.box(Settlement.m_stone(), Vector3(0.95, 1.15, 0.3), Transform3D(bs, base + bs * Vector3(0, y, rr - 0.02)), 0.03)
		bt.box(TownProps.mat("glass"), Vector3(0.62, 0.82, 0.05), Transform3D(bs, base + bs * Vector3(0, y, rr + 0.13)), 0.0)
		bt.box(dark, Vector3(0.05, 0.82, 0.05), Transform3D(bs, base + bs * Vector3(0, y, rr + 0.15)), 0.0)
	# Trục và cánh: đầu cánh thấp nhất cách đất 3,9 m, không quệt vào ai.
	var hub := base + Vector3(0, H + 1.05, 3.5)
	bt.cyl(dark, base + Vector3(0, H + 1.05, 1.2), hub, 0.2, 0.17, 10)
	var sails := Sails.new()
	sails.name = "Canh"
	kit.parent.add_child(sails)
	sails.position = hub
	sails.rotation.z = r.randf() * TAU
	var sb_ := GeoKit.Batch.new()
	sb_.cyl(Settlement.m_iron(), Vector3(0, 0, -0.16), Vector3(0, 0, 0.2), 0.3, 0.24, 12)
	for q in 4:
		var bs := Basis(Vector3.BACK, PI * 0.5 * q)
		sb_.beam(dark, bs * Vector3(0, 0, 0.04), bs * Vector3(0, 6.1, 0.04), 0.17, 0.15)
		for i in 9:
			var y := 1.5 + i * 0.56
			sb_.beam(dark, bs * Vector3(-0.12, y, 0.07), bs * Vector3(1.5, y, 0.07), 0.045, 0.05, 0.0)
		for x: float in [0.72, 1.48]:
			sb_.beam(dark, bs * Vector3(x, 1.45, 0.1), bs * Vector3(x, 6.05, 0.1), 0.05, 0.05, 0.0)
		# Vải buồm căng trên khung, cuốn bớt phần sát trục.
		sb_.box(OutpostKit.m_cloth(0), Vector3(1.32, 3.5, 0.02), Transform3D(bs, bs * Vector3(0.79, 4.2, 0.03)), 0.0)
	sb_.flush(sails, "Canh", 900.0, true)
	# Đá cối cũ, bao bột, xe chở.
	isle.tag("da_coi")
	var ms := kit.p3(Vector2(-1.0, -9.6))
	bt.cyl(Settlement.m_stone(), ms - Vector3(0, 0.05, 0), ms + Vector3(0, 0.26, 0), 0.72, 0.72, 18)
	bt.cyl(Settlement.m_stone(), ms + Vector3(0.12, 0.26, 0.05), ms + Vector3(0.12, 0.54, 0.05), 0.66, 0.66, 18)
	bt.cyl(TownProps.mat("hole"), ms + Vector3(0.12, 0.541, 0.05), ms + Vector3(0.12, 0.545, 0.05), 0.12, 0.12, 10)
	kit.col_box(ms + Vector3(0, 0.27, 0), Vector3(1.3, 0.56, 1.3), 0.0)
	isle.tag("bao_bot")
	kit.sacks(Vector2(-3.0, -1.6))
	kit.sacks(Vector2(-8.6, -1.4))
	isle.tag("xe_bot")
	kit.cart(Vector2(1.6, -3.2), 0.5)
	isle.tag("nha_tho_xay")
	kit.hut(Vector2(8.6, -9.0), Vector2(0, 1), 4.6, 3.8)
	kit.barrel(Vector2(12.2, -7.6))
	# Ruộng đã gặt: luống rạ và các bó lúa dựng.
	var straw := GeoKit.mat("thatch", Color(1.12, 1.0, 0.66), 0.7)
	for i in 8:
		for n in 26:
			var at := Vector2(4.4 + i * 1.15 + r.randf_range(-0.05, 0.05), 0.2 + n * 0.35 + r.randf_range(-0.08, 0.08))
			var lean := Vector3(r.randf_range(-0.05, 0.05), r.randf_range(0.1, 0.19), r.randf_range(-0.05, 0.05))
			for q in 3:
				var o2 := Vector3(r.randf_range(-0.05, 0.05), 0, r.randf_range(-0.05, 0.05))
				kit.sm.cyl(straw, kit.p3(at, -0.03) + o2, kit.p3(at, 0) + o2 * 1.6 + lean, 0.016, 0.012, 4)
	for i in 3:
		for j in 3:
			isle.tag("bo_lua")
			var at := Vector2(5.5 + i * 3.2, 1.4 + j * 3.1) + Vector2(r.randf_range(-0.4, 0.4), r.randf_range(-0.4, 0.4))
			TownProps.put(bt, straw, TownProps.lathe("am1_stook", [Vector2(0.52, 0.0), Vector2(0.36, 0.5), Vector2(0.17, 0.86), Vector2(0.17, 0.86), Vector2(0.36, 1.2), Vector2(0.0, 1.28)], 9),
				Transform3D(Basis(Vector3.UP, r.randf() * TAU), kit.p3(at, -0.02)))
			kit.col_box(kit.p3(at, 0.55), Vector3(0.7, 1.1, 0.7), 0.0)
	_rail(kit, Vector2(3.4, -0.4), Vector2(13.6, -0.4))
	_rail(kit, Vector2(13.6, -0.4), Vector2(13.6, 9.6))
	_rail(kit, Vector2(3.4, 9.6), Vector2(10.4, 9.6))
	isle.tag("dong_rom")
	Lurk.hay_shape(kit, kit.p3(Vector2(-9.8, 5.4), -0.12), r.randf() * TAU, Vector3(1.30, 2.05, 1.25))
	Lurk.scatter(kit, Vector2(-9.8, 5.4), 1.3, 2.2, 40)
	kit.col_box(kit.p3(Vector2(-9.8, 5.4), 0.75), Vector3(2.0, 1.5, 2.0), 0.0)
	_person(o, Vector2(-3.4, 1.4), Vector2(0.4, 1.0), "villager", "Ông thợ xay", [
		"Gió lên thì cối chạy, gió lặng thì tôi ngủ. Nghề này hơn đi biển ở chỗ đó.",
		"Bột ở đây chở xuống cảng làm bánh cho thuỷ thủ. Bánh cứng, nhưng để được cả tháng."])
	_person(o, Vector2(9.2, -4.4), Vector2(-0.3, 1.0), "villager", "Chị gặt lúa", [
		"Đứng dưới cánh cối nhìn lên thì chóng mặt, chứ nó quay cao lắm, chẳng đụng tới ai.",
		"Bó lúa phải dựng cho khô rồi mới đập. Mưa xuống một trận là mất cả công."])
	_item(o, kit.p3(Vector2(-3.0, -1.6), 0.5), "[F] Lục bao bột", 190, "Trong bao bột giấu một gói tiền: +%s vàng.")
	_item(o, ms + Vector3(0, 0.55, 0), "[F] Nhấc đá cối cũ", 260, "Dưới thớt cối cũ có hũ tiền của đời thợ trước: +%s vàng.")


# ---------- Nhà nguyện hoang và nghĩa địa ----------

static func chapel(kit: OutpostKit, o: Dictionary, seed_: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var bt := kit.bt
	var isle := kit.isl
	var wall := Settlement.m_ruin()
	var blk := Settlement.m_stone()
	var g0 := kit.p3(Vector2(-3.0, -4.0))
	const X := 3.6             # nửa bề ngang tới giữa tường
	const Z0 := -7.0           # tường sau, mặt tiền (tính từ g0)
	const Z1 := 6.0
	isle.tag("nha_nguyen")
	# Nền lát đá, vỡ mất vài tấm.
	for i in 6:
		for j in 11:
			if r.randf() < 0.16:
				continue
			bt.box(TownProps.mat("paving"), Vector3(1.08, 0.12, 1.1), Transform3D(Basis(), g0 + Vector3(-2.75 + i * 1.1, -0.03, -6.0 + j * 1.12)), 0.02)
	# Mặt tiền: cửa vòm còn nguyên, đầu hồi sập một bên.
	var g := TownProps.Geo.new()
	var za := Z1 - 0.38
	var zb := Z1 + 0.38
	EuroProps.silhouette(g, [Vector2(-3.95, 4.0), Vector2(-3.2, 4.5), Vector2(-2.1, 5.7), Vector2(-0.95, 6.7)], -0.5, za, zb)
	EuroProps.silhouette(g, [Vector2(0.95, 5.2), Vector2(1.5, 4.9), Vector2(1.7, 3.9), Vector2(2.6, 3.5), Vector2(2.9, 2.6), Vector2(3.95, 2.2)], -0.5, za, zb)
	EuroProps.arch_wall(g, -0.95, 0.95, 2.3, 3.6, za, zb, 10)
	EuroProps.silhouette(g, [Vector2(-0.95, 6.7), Vector2(-0.4, 7.0), Vector2(0.1, 6.2), Vector2(0.5, 6.0), Vector2(0.95, 5.2)], 3.6, za, zb)
	TownProps.put(bt, wall, g.arr(), Transform3D(Basis(), g0))
	kit.col_box(g0 + Vector3(-2.45, 2.2, Z1), Vector3(3.0, 5.4, 0.76), 0.0)
	kit.col_box(g0 + Vector3(2.45, 1.4, Z1), Vector3(3.0, 3.8, 0.76), 0.0)
	kit.col_box(g0 + Vector3(0, 4.9, Z1), Vector3(1.9, 3.0, 0.76), 0.0)
	for sx: float in [-1.0, 1.0]:
		bt.box(blk, Vector3(0.24, 2.3, 0.9), Transform3D(Basis(), g0 + Vector3(sx * 1.05, 1.15, Z1)), 0.03)
	# Hai tường bên: trụ cao thấp, bậu cửa sổ còn giữa các trụ.
	for sx: float in [-1.0, 1.0]:
		for i in 6:
			var z := lerpf(Z0 + 0.4, Z1 - 0.85, i / 5.0)
			var h := r.randf_range(2.6, 4.6) * (1.0 if sx < 0.0 else 0.8)
			_solid(kit, wall, Vector3(0.7, h + 0.5, 0.95), g0 + Vector3(sx * X, (h - 0.5) * 0.5, z), 0.0, 0.08)
			if i < 5:
				var gap := (Z1 - 0.85 - Z0 - 0.4) / 5.0
				if i == 2 and sx > 0.0:
					continue      # chỗ tường sập, đi lọt
				_solid(kit, wall, Vector3(0.5, 1.7, gap - 0.9), g0 + Vector3(sx * X, 0.35, z + gap * 0.5), 0.0, 0.06)
	# Tường sau và bàn thờ đá.
	for e: Array in [[-2.7, 3.9], [-1.5, 5.0], [-0.3, 5.6], [0.9, 4.4], [2.1, 3.0], [3.1, 2.0]]:
		_solid(kit, wall, Vector3(1.22, float(e[1]) + 0.5, 0.7), g0 + Vector3(float(e[0]), (float(e[1]) - 0.5) * 0.5, Z0), 0.0, 0.08)
	isle.tag("ban_tho_da")
	_solid(kit, blk, Vector3(3.2, 0.3, 1.9), g0 + Vector3(0, 0.12, Z0 + 1.6), 0.0, 0.04)
	_solid(kit, blk, Vector3(1.9, 0.9, 0.8), g0 + Vector3(0, 0.7, Z0 + 1.35), 0.0, 0.05)
	bt.box(blk, Vector3(2.2, 0.14, 1.0), Transform3D(Basis(), g0 + Vector3(0, 1.2, Z0 + 1.35)), 0.03)
	# Ghế dài mục, xà mái rơi xuống nền.
	for e: Array in [[-1.75, 1.6, 0.05], [-1.7, 0.0, -0.09], [1.7, 1.3, 0.16]]:
		isle.tag("ghe_nha_nguyen")
		var bb := Basis(Vector3.UP, float(e[2]))
		var bp := g0 + Vector3(float(e[0]), 0, float(e[1]))
		bt.box(TownProps.mat("wood_old"), Vector3(2.0, 0.07, 0.4), Transform3D(bb, bp + Vector3(0, 0.46, 0)), 0.01)
		bt.box(TownProps.mat("wood_old"), Vector3(2.0, 0.4, 0.06), Transform3D(bb, bp + bb * Vector3(0, 0.75, -0.2)), 0.01)
		for sx: float in [-0.85, 0.85]:
			bt.box(TownProps.mat("wood_old"), Vector3(0.07, 0.46, 0.4), Transform3D(bb, bp + bb * Vector3(sx, 0.23, 0)), 0.01)
		kit.col_box(bp + Vector3(0, 0.45, -0.05), Vector3(2.0, 0.9, 0.5), float(e[2]))
	isle.tag("xa_mai_roi")
	bt.cyl(OutpostKit.m_timber(), g0 + Vector3(-2.6, 0.15, -3.4), g0 + Vector3(2.2, 0.17, -1.6), 0.14, 0.12, 8)
	# Gạch đá đổ quanh chân tường.
	for i in 26:
		var sx := -1.0 if r.randf() < 0.4 else 1.0
		var at := Vector2(sx * (X + r.randf_range(0.6, 1.7)), r.randf_range(Z0, Z1 - 1.0))
		var s := r.randf_range(0.13, 0.34)
		kit.sm.mesh(GeoKit.rock_mesh(i), Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s * 1.3, s, s)), kit.p3(Vector2(g0.x, g0.z) + at, s * 0.3)), wall)
	# Nghĩa địa: bia đá và thập tự, mô đất phủ cỏ.
	for i in 3:
		for j in 4:
			if r.randf() < 0.12:
				continue
			isle.tag("mo")
			var at := Vector2(5.6 + i * 2.9 + r.randf_range(-0.2, 0.2), -9.6 + j * 3.5 + r.randf_range(-0.2, 0.2))
			var p := kit.p3(at)
			var lean := Basis(Vector3.UP, r.randf_range(-0.14, 0.14)) * Basis(Vector3.RIGHT, r.randf_range(-0.09, 0.05)) * Basis(Vector3.BACK, r.randf_range(-0.08, 0.08))
			if r.randf() < 0.3:
				bt.box(blk, Vector3(0.17, 1.35, 0.15), Transform3D(lean, p + lean * Vector3(0, 0.55, 0)), 0.03)
				bt.box(blk, Vector3(0.74, 0.17, 0.14), Transform3D(lean, p + lean * Vector3(0, 0.88, 0)), 0.03)
			else:
				var h := r.randf_range(0.6, 0.9)
				bt.box(blk, Vector3(0.62, h + 0.3, 0.13), Transform3D(lean, p + lean * Vector3(0, (h - 0.3) * 0.5, 0)), 0.02)
				bt.cyl(blk, p + lean * Vector3(0, h, -0.065), p + lean * Vector3(0, h, 0.065), 0.31, 0.31, 16)
			kit.col_box(p + Vector3(0, 0.55, 0), Vector3(0.68, 1.1, 0.22), 0.0)
			bt.box(TownProps.mat("earth"), Vector3(0.85, 0.22, 1.8), Transform3D(Basis(), p + Vector3(0, 0.0, 1.15)), 0.1)
	# Tường thấp quanh nghĩa địa, có chỗ đã đổ.
	for e: Array in [[Vector2(4.2, -12.6), Vector2(13.0, -12.6)], [Vector2(13.4, -12.2), Vector2(13.4, 2.6)], [Vector2(7.4, 3.6), Vector2(13.0, 3.6)]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var n := int(a.distance_to(b) / 1.9)
		var dir := (b - a).normalized()
		for i in n:
			var h := r.randf_range(0.45, 1.05)
			isle.tag("tuong_thap")
			_solid(kit, wall, Vector3(0.48, h + 0.4, a.distance_to(b) / n + 0.02), kit.p3(a + dir * (i + 0.5) * (a.distance_to(b) / n), (h - 0.4) * 0.5), atan2(dir.x, dir.y), 0.07)
	kit.lantern(g0 + Vector3(-1.75, 1.9, Z1 + 0.62))
	bt.box(Settlement.m_iron(), Vector3(0.05, 0.05, 0.3), Transform3D(Basis(), g0 + Vector3(-1.75, 2.34, Z1 + 0.5)), 0.0)
	_person(o, Vector2(5.4, 6.6), Vector2(-0.5, 1.0), "villager", "Ông giữ nghĩa địa", [
		"Bão giật mất mái từ hồi tôi còn nhỏ. Chuông thì người ta gỡ xuống đúc thành đạn pháo rồi.",
		"Ở đây phần nhiều là mộ người đi biển. Có mộ chỉ chôn cái mũ, vì người không về."])
	_item(o, g0 + Vector3(0.0, 1.0, Z0 + 2.0), "[F] Tìm quanh bàn thờ đá", 420, "Sau phiến đá bàn thờ là hộp tiền công đức giấu từ mùa bão năm ấy: +%s vàng.", "map")
	_item(o, kit.p3(Vector2(12.6, 1.6), 0.3), "[F] Xem bó hoa khô", 150, "Dưới bó hoa có ai để lại mấy đồng bạc cho người đã khuất: +%s vàng.")


# ---------- Trại đốn gỗ ----------

static func logging(kit: OutpostKit, o: Dictionary, seed_: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var bt := kit.bt
	var isle := kit.isl
	# Đống gỗ tròn xếp hình chóp, cọc chặn hai bên.
	for e: Array in [[Vector2(-10.0, -6.5), 4], [Vector2(-10.4, 2.6), 3]]:
		isle.tag("dong_go")
		var at: Vector2 = e[0]
		var n: int = e[1]
		var rr := 0.33
		for ly in n:
			for i in n - ly:
				var x := (i - (n - ly - 1) * 0.5) * rr * 2.02
				var y := rr + ly * rr * 1.75
				var zz := r.randf_range(-0.18, 0.18)
				_log(kit, kit.p3(at, 0) + Vector3(x, y, -2.9 + zz), kit.p3(at, 0) + Vector3(x, y, 2.9 + zz), rr * r.randf_range(0.92, 1.0))
		for sx: float in [-1.0, 1.0]:
			for z: float in [-1.8, 1.8]:
				var q := kit.p3(at, 0) + Vector3(sx * (n * rr + 0.14), 0, z)
				bt.cyl(OutpostKit.m_timber(), q - Vector3(0, 0.3, 0), q + Vector3(0, 1.0, 0), 0.08, 0.07, 7)
		var hh := rr * 2.0 + (n - 1) * rr * 1.75
		kit.col_box(kit.p3(at, hh * 0.3), Vector3(n * rr * 2.0 + 0.4, hh * 0.6, 6.1), 0.0)
		kit.col_box(kit.p3(at, hh * 0.5), Vector3((n - 1) * rr * 1.5, hh, 5.9), 0.0)
	# Bệ xẻ: khúc gỗ gác trên hai giá chữ X, lưỡi cưa dọc cắm giữa thân, mùn cưa bên dưới.
	isle.tag("be_xe")
	var s0 := kit.p3(Vector2(6.0, -6.5))
	for sx: float in [-1.7, 1.7]:
		for sz: float in [-1.0, 1.0]:
			bt.beam(OutpostKit.m_timber(), s0 + Vector3(sx, -0.1, sz * 0.75), s0 + Vector3(sx, 1.55, -sz * 0.5), 0.14, 0.14)
		bt.beam(OutpostKit.m_timber(), s0 + Vector3(sx, 0.35, -0.7), s0 + Vector3(sx, 0.35, 0.7), 0.1, 0.1)
	_log(kit, s0 + Vector3(-2.9, 1.42, 0), s0 + Vector3(2.9, 1.42, 0), 0.36)
	bt.box(Settlement.m_iron(), Vector3(0.16, 1.9, 0.012), Transform3D(Basis(Vector3.BACK, 0.12), s0 + Vector3(0.5, 1.75, 0.05)), 0.0)
	for y: float in [0.86, 2.68]:
		bt.cyl(OutpostKit.m_cut(), s0 + Vector3(0.5 - (y - 1.75) * 0.12, y, -0.3), s0 + Vector3(0.5 - (y - 1.75) * 0.12, y, 0.4), 0.028, 0.028, 6)
	TownProps.put(kit.sm, GeoKit.mat("thatch", Color(1.6, 1.3, 0.8), 0.5), TownProps.lathe("am1_mun_cua", [Vector2(1.0, 0.0), Vector2(0.6, 0.55), Vector2(0.2, 0.92), Vector2(0.0, 1.0)], 12),
		Transform3D(Basis().scaled(Vector3(1.15, 0.36, 0.8)), s0 + Vector3(0.5, -0.03, 0.1)))
	kit.col_box(s0 + Vector3(0, 0.9, 0), Vector3(5.8, 1.8, 1.0), 0.0)
	# Ván đã xẻ xếp lớp có que kê cho khô.
	for e: Array in [[Vector2(11.6, -2.4), 7], [Vector2(11.6, 3.2), 5]]:
		isle.tag("van_xe")
		var at: Vector2 = e[0]
		for ly in int(e[1]):
			for z: float in [-1.6, 0.0, 1.6]:
				bt.box(OutpostKit.m_timber(), Vector3(1.5, 0.05, 0.08), Transform3D(Basis(), kit.p3(at, 0.05 + ly * 0.125) + Vector3(0, 0, z)), 0.0)
			for i in 5:
				bt.box(OutpostKit.m_cut(), Vector3(0.27, 0.06, 4.0 + r.randf_range(-0.15, 0.15)), Transform3D(Basis(), kit.p3(at, 0.107 + ly * 0.125) + Vector3(-0.6 + i * 0.3, 0, 0)), 0.006)
		var h: float = int(e[1]) * 0.125 + 0.08
		kit.col_box(kit.p3(at, h * 0.5), Vector3(1.55, h, 4.1), 0.0)
	# Gốc cây đã đốn quanh trại, rìu cắm trên một gốc.
	for i in 9:
		var a := TAU * (i + 0.5) / 9.0
		if absf(angle_difference(a, PI * 0.5)) < 0.5:
			continue             # chừa lối vào phía cổng
		var at := Vector2.from_angle(a) * r.randf_range(14.2, 16.2)
		if Rect2(-11.4, -9.6, 2.8, 6.2).grow(0.6).has_point(at):
			at = at.normalized() * 15.7      # góc đống gỗ thứ nhất: lùi ra ngoài
		_stump(kit, at, r.randf_range(0.26, 0.42), r.randf_range(0.3, 0.55))
	_stump(kit, Vector2(2.4, -1.6), 0.4, 0.55)
	var ax := kit.p3(Vector2(2.4, -1.6), 0.55)
	bt.cyl(OutpostKit.m_cut(), ax + Vector3(0.05, 0.08, 0), ax + Vector3(0.62, 0.62, 0.1), 0.022, 0.026, 6)
	bt.box(Settlement.m_iron(), Vector3(0.09, 0.24, 0.035), Transform3D(Basis(Vector3.BACK, -0.75), ax + Vector3(0.03, 0.05, 0)), 0.005)
	kit.hut(Vector2(-1.4, -12.0), Vector2(0, 1), 4.6, 3.6)
	kit.tent(Vector2(4.6, -13.0), Vector2(-0.2, 1).normalized(), 1)
	kit.campfire(Vector2(-3.2, -3.4))
	for i in 3:
		var a := 0.5 + i * 2.05
		kit.log_seat(Vector2(-3.2, -3.4) + Vector2.from_angle(a) * 2.2, OutpostKit.yaw_of(Vector2.from_angle(a)))
	kit.cart(Vector2(5.2, 4.6), -0.7)
	kit.grindstone(Vector2(1.2, -7.6), 0.4)
	kit.barrel(Vector2(2.2, -10.6))
	_person(o, Vector2(6.3, -4.4), Vector2(0.0, -1.0), "villager", "Bác thợ xẻ", [
		"Một người đứng trên, một người đứng dưới, kéo từ sáng tới trưa mới xong một khúc. Mùn cưa rơi hết vào mắt đứa đứng dưới.",
		"Gỗ thẳng thế này chỉ để làm cột buồm. Khúc cong mới dành cho sườn tàu."])
	_person(o, Vector2(-5.6, 0.6), Vector2(0.6, 1.0), "sailor", "Anh tiều phu", [
		"Nghe tiếng rắc thì nhìn lên trước đã, rồi hẵng chạy. Chạy bừa là chạy đúng vào chỗ cây đổ.",
		"Chủ tàu xuống tận đây chọn cột buồm. Họ gõ vào thân, nghe tiếng là biết ruột đặc hay rỗng."])
	_item(o, kit.p3(Vector2(5.2, 4.6), 0.7), "[F] Lục xe gỗ", 210, "Dưới tấm bạt trên xe có túi tiền công chưa phát: +%s vàng.")
	_item(o, kit.p3(Vector2(-10.0, -3.0), 0.5), "[F] Thò tay vào kẽ đống gỗ", 240, "Ai đó giấu tiền trong kẽ đống gỗ: +%s vàng.")


# ---------- Xóm nhà ----------

func _village() -> void:
	var variant := absi(hash(id)) % 1000
	var idx := {"lang_may_trang": 0, "lang_doi_sao": 1, "lang_chan_troi": 2}[id] as int
	# Nhà quanh sân, cửa quay vào giếng; chừa cổng phía trước, nhà nguyện nhỏ phía sau.
	var gardens: Array = []
	for deg: float in [-136.0, -92.0, -48.0, 48.0, 92.0, 136.0]:
		var dir := Vector2(0, 1).rotated(deg_to_rad(deg))
		var at := dir * rng.randf_range(17.4, 18.8)
		var g := _p(at.x, at.y)
		var face := _d(-dir.x, -dir.y)
		variant += 1
		if isl._house(g, atan2(face.x, face.y), 6, [6, 8][rng.randi() % 2], 1 + (1 if rng.randf() < 0.3 else 0), rng.randf() < 0.35, variant):
			gardens.append(dir)
	EuroProps.covered_well(isl, ib, sb, _p(0, 0), yaw)
	EuroProps.fisher_chapel(isl, ib, _p(0, -18.5), _d(0, 1))
	EuroProps.oak(isl, ib, _p(-6.6, -7.4), 0.85, rng)
	# Vườn rau cạnh vài căn nhà.
	for i in gardens.size():
		if i % 2 == 1:
			continue
		var dir: Vector2 = gardens[i]
		var tang := Vector2(-dir.y, dir.x)
		var at := dir * 13.0 + tang * 6.6
		for sg: float in [6.6, -6.6, 5.4, -5.4]:      # luống rau dài 3 m, không chờm vào nhà bên
			at = dir * 13.0 + tang * sg
			if range(-1, 2).all(func(m: int) -> bool: return isl.clear_at(_p((at + dir * 0.75 + tang * m).x, (at + dir * 0.75 + tang * m).y), 1.0)):
				break
		isl.tag("vuon_rau")
		for j in 2:
			var q := at + dir * (j * 1.5)
			var b := k.p3(q)
			var yw := atan2(tang.x, tang.y) + PI * 0.5
			k.bt.box(TownProps.mat("earth"), Vector3(3.0, 0.3, 0.9), Transform3D(Basis(Vector3.UP, yw), b + Vector3(0, 0.05, 0)), 0.08)
			for n in 8:
				var lp := b + Basis(Vector3.UP, yw) * Vector3(-1.3 + n * 0.37, 0.24, rng.randf_range(-0.15, 0.15))
				k.sm.mesh(GeoKit.rock_mesh(n), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.17, 0.14, 0.17)), lp), GeoKit.flat("ws_cabbage", Color(0.42, 0.56, 0.24), 0.85))
			k.col_box(b + Vector3(0, 0.1, 0), Vector3(3.0, 0.24, 0.9), yw)
	isl._stall(_p(6.2, 6.0), yaw - 0.5, ["fruit", "fish", "cloth"][idx])
	k.cart(Vector2(-7.0, 6.4), 0.9)
	k.stack(Vector2(8.4, -5.4), 0.4)
	k.barrel(Vector2(7.0, -7.2))
	k.log_seat(Vector2(-3.4, 2.6), 0.9)
	k.log_seat(Vector2(3.2, 3.4), -0.7)
	for e: Vector2 in [Vector2(-3.6, 12.6), Vector2(4.2, -9.6)]:
		isl._lamp(_p(e.x, e.y))
	var folk: Array = [
		[["Bà trưởng làng", ["Làng ở trên cao cho hải tặc ngại leo. Dưới bãi chúng muốn làm gì thì làm.",
			"Mây phủ kín đảo thì đốt đèn cả ban ngày. Đứng ngoài biển nhìn vào tưởng đảo bốc khói."]],
		["Cậu chăn dê", ["Dê nhà cháu leo được cả vách đá, còn cháu thì không.", "Trại trên đảo toàn người dữ. Cháu thấy họ khiêng rương vào đó."]]],
		[["Ông trưởng làng", ["Tổ tiên tôi dựng nhà theo ngôi sao mọc sớm nhất. Cửa nào cũng nhìn về phía nó.",
			"Đi biển về đêm cứ nhắm sao mà lái, thấy đèn làng là tới."]],
		["Cô thợ dệt", ["Vải ở đây dày, may buồm nhỏ được. Buồm lớn thì phải xuống cảng mà đặt."]]],
		[["Ông trưởng làng", ["Qua khỏi đảo này là hết hải đồ. Người đi thì có, người về kể lại thì hiếm.",
			"Mỗi nhà ở đây đều có một người đi biển. Tối nào giếng làng cũng đông, vì ai cũng ra ngóng."]],
		["Bà bán cá khô", ["Cá phơi gió đảo này để nửa năm không hỏng. Thuyền trưởng nào đi xa cũng ghé."]]],
	]
	var f: Array = folk[idx]
	_person(out, Vector2(-2.6, 5.4), Vector2(0.2, 1.0), "villager", str(f[0][0]), f[0][1])
	_person(out, Vector2(6.0, 3.8), Vector2(-0.4, 1.0), "villager", str(f[1][0]), f[1][1])
	_person(out, Vector2(4.4, -3.0), Vector2(-1.0, 0.3), "villager", "Người gánh nước", ["Giếng này chưa cạn bao giờ. Mùa khô cả đảo lên đây lấy nước."])
	_person(out, Vector2(-9.6, 2.0), Vector2(1.0, 0.2), "sailor", "Anh đi biển về", ["Trên bờ được nửa tháng là tôi nhớ tiếng sóng. Vợ tôi bảo tôi dở hơi."])
	_item(out, k.p3(Vector2(-7.0, 6.4), 0.7), "[F] Lục xe hàng", 170, "Dưới đáy xe có túi tiền lẻ ai bỏ quên: +%s vàng.")
	_item(out, k.p3(Vector2(0.0, -15.2), 0.5), "[F] Xem hòm công đức", 230, "Hòm công đức trước nhà nguyện không khoá: +%s vàng.")


# ---------- Vườn cam ----------

func _grove() -> void:
	for i in 3:
		for j in 4:
			isl.tag("cay_cam")
			var at := Vector2(-12.4 + i * 4.0 + rng.randf_range(-0.3, 0.3), -9.6 + j * 4.4 + rng.randf_range(-0.3, 0.3))
			var g := _p(at.x, at.y)
			var s := rng.randf_range(3.3, 4.0)
			var p := Vector3(g.x, isl._mesh_height(g.x, g.y) - 0.06, g.y)
			TownProps._leaf_tree(isl, "tree_small", p, rng.randf() * TAU, s)
			isl._collide_cyl(p, 0.22, 2.0)
			for n in 12:
				var a := TAU * n / 12.0 + rng.randf() * 0.4
				var rr := rng.randf_range(0.27, 0.35) * s
				var q := p + Vector3(cos(a) * rr, rng.randf_range(0.6, 0.98) * s, sin(a) * rr)
				sb.cyl(EuroProps.mat("orange"), q - Vector3(0, 0.05, 0), q, 0.025, 0.058, 7, true)
				sb.cyl(EuroProps.mat("orange"), q, q + Vector3(0, 0.05, 0), 0.058, 0.025, 7, true)
	_rail(k, Vector2(-14.6, -11.8), Vector2(-2.0, -11.8))
	_rail(k, Vector2(-14.6, -11.8), Vector2(-14.6, 6.4))
	_rail(k, Vector2(-14.6, 6.4), Vector2(-9.6, 6.4))
	k.hut(Vector2(8.6, -9.4), Vector2(0, 1), 5.0, 3.8)
	k.awning(Vector2(9.0, 0.2), 0.0, 4.4, 3.2, 1)
	# Bàn lựa cam dưới mái bạt, sọt cam chờ chở xuống cảng.
	isl.tag("ban_cam")
	var t := k.p3(Vector2(9.0, 0.5))
	k.table(t, Basis(), 2.6, 1.0)
	k.col_box(t + Vector3(0, 0.42, 0), Vector3(2.6, 0.84, 1.0), 0.0)
	for n in 44:
		k.sm.mesh(GeoKit.rock_mesh(n), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 0.075),
			t + Vector3(rng.randf_range(-1.1, 1.1), 0.88 + (0.09 if n > 30 else 0.0), rng.randf_range(-0.34, 0.34))), EuroProps.mat("orange"))
	for e: Array in [[4.0, -3.4, 0.2], [5.4, -3.0, -0.3], [4.5, -4.7, 0.6]]:
		isl.tag("sot_cam")
		var g := k.p3(Vector2(float(e[0]), float(e[1])))
		var bs := Basis(Vector3.UP, float(e[2]))
		TownKit.crate(k.bt, Vector3(1.0, 0.5, 0.7), Transform3D(bs, g + Vector3(0, 0.25, 0)), true)
		k.sm.box(EuroProps.mat("orange"), Vector3(0.9, 0.08, 0.6), Transform3D(bs, g + Vector3(0, 0.36, 0)), 0.03)
		for n in 20:
			k.sm.mesh(GeoKit.rock_mesh(n), Transform3D(Basis().scaled(Vector3.ONE * 0.075), g + bs * Vector3(rng.randf_range(-0.4, 0.4), 0.43, rng.randf_range(-0.26, 0.26))), EuroProps.mat("orange"))
		k.col_box(g + Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 0.7), float(e[2]))
	k.cart(Vector2(3.6, 6.2), 0.3)
	k.barrel(Vector2(-3.0, 1.6))
	k.barrel(Vector2(12.4, -7.4))
	_person(out, Vector2(9.0, 2.4), Vector2(-0.2, 1.0), "villager", "Bà chủ vườn", [
		"Cam chua mới giữ được răng cho thuỷ thủ. Cam ngọt để dành cho thuyền trưởng.",
		"Đi biển hai tháng mà không có quả tươi thì lợi chảy máu, răng lung lay. Mua một sọt mà mang theo."])
	_person(out, Vector2(-1.8, -4.0), Vector2(-1.0, 0.4), "villager", "Anh hái cam", [
		"Hái buổi sáng quả mới chắc. Để trưa nắng gắt là vỏ mềm, chở đi dập hết."])
	_item(out, k.p3(Vector2(3.6, 6.2), 0.7), "[F] Lục xe cam", 200, "Dưới lớp cam có túi tiền bán chợ: +%s vàng.")
	_item(out, k.p3(Vector2(-13.6, -10.8), 0.3), "[F] Bới gốc cam", 250, "Hũ tiền chôn dưới gốc cam: +%s vàng.")


# ---------- Lò gốm ----------

func _pottery() -> void:
	EuroProps.bottle_kiln(isl, ib, _p(-7.5, -8.0), _d(0.25, 1.0).normalized(), 0.9)
	TownProps.woodpile(isl, ib, _p(-13.2, -2.0), yaw, 5.0, 1.1, 6, rng)
	TownProps.drying_rack(isl, ib, sb, _p(4.0, -11.0), yaw + PI * 0.5, 8.0, rng)
	TownProps.clay_pit(isl, ib, sb, _p(-9.6, 6.4), 2.4, rng)
	k.hut(Vector2(11.0, -6.0), Vector2(-0.5, 1.0).normalized(), 4.6, 3.8)
	var kinds := ["crock", "amphora", "jug", "bowl"]
	var glaze := ["terracotta", "clay", "glaze_brown", "glaze_cream"]
	for i in 3:
		for j in 7:
			isl.tag("gom_%d_%d" % [i, j])
			var g := _p(4.4 + j * 1.05, 1.6 + i * 1.15)
			var s := rng.randf_range(0.85, 1.1)
			TownProps.jar(ib, kinds[(i + j) % 4], glaze[(i * 2 + j) % 4], Vector3(g.x, isl._mesh_height(g.x, g.y) - 0.03, g.y), rng.randf() * TAU, s)
	isl.tag("day_gom")
	k.col_box(k.p3(Vector2(7.55, 2.75), 0.35), Vector3(6.9, 0.7, 2.9), 0.0)
	# Bàn xoay của thợ.
	isl.tag("ban_xoay")
	var w := k.p3(Vector2(0.8, -4.6))
	k.bt.cyl(TownProps.mat("wood_dark"), w - Vector3(0, 0.1, 0), w + Vector3(0, 0.62, 0), 0.08, 0.08, 7)
	k.bt.cyl(TownProps.mat("wood"), w + Vector3(0, 0.62, 0), w + Vector3(0, 0.7, 0), 0.44, 0.44, 16)
	k.bt.cyl(TownProps.mat("wood"), w + Vector3(0, 0.12, 0), w + Vector3(0, 0.2, 0), 0.55, 0.55, 16)
	TownProps.jar(k.sm, "bowl", "clay", w + Vector3(0, 0.7, 0), 0.0, 0.7)
	k.col_box(w + Vector3(0, 0.4, 0), Vector3(1.0, 0.8, 1.0), 0.0)
	k.cart(Vector2(1.0, 7.4), -0.4)
	_person(out, Vector2(0.8, -3.4), Vector2(0.0, -1.0), "villager", "Thợ gốm già", [
		"Đất Gành Hến lẫn vỏ hến nghiền, nung lên trắng hơn đất nơi khác.",
		"Lò phải canh ba ngày ba đêm. Ngủ quên một giấc là nứt cả mẻ."])
	_person(out, Vector2(-3.4, -2.6), Vector2(-0.6, -1.0), "villager", "Chú đốt lò", [
		"Nhìn màu lửa mà biết nóng hay nguội. Đỏ sẫm là còn sớm, vàng rơm thì bịt cửa lò."])
	_item(out, k.p3(Vector2(1.0, 7.4), 0.7), "[F] Lục xe chở gốm", 220, "Trong cái bình lót rơm có tiền bán hàng: +%s vàng.")
	_item(out, k.p3(Vector2(-13.2, 1.6), 0.4), "[F] Lật đống củi", 210, "Sau đống củi có gói vải bọc mấy đồng vàng: +%s vàng.")


# ---------- Ruộng muối ----------

func _salt() -> void:
	isl.tag("ruong_muoi")
	TownProps.salt_pans(isl, ib, _p(-1.5, -4.0), _d(0, 1), 3, 2, 7.6, rng)
	for e: Array in [[-9.6, 7.6, 1.5], [-6.0, 8.6, 1.2], [-8.4, 10.8, 1.0]]:
		isl.tag("dong_muoi")
		TownProps.salt_cone(isl, ib, _p(float(e[0]), float(e[1])), float(e[2]))
	EuroProps.barrow(isl, ib, _p(-3.0, 7.0), yaw + 1.2)
	k.hut(Vector2(9.4, 9.0), Vector2(-0.7, 0.7).normalized(), 4.2, 3.4)
	isl.tag("bao_muoi")
	k.sacks(Vector2(5.2, 7.4))
	k.barrel(Vector2(6.2, 11.6))
	k.cart(Vector2(-1.6, 11.6), 1.5)
	_person(out, Vector2(-5.6, 6.2), Vector2(-0.6, 1.0), "villager", "Bác diêm dân", [
		"Nước biển vào ruộng, nắng làm nốt phần còn lại. Mưa một trận là coi như chưa làm gì.",
		"Không có muối thì thịt cá trên tàu thối hết trong một tuần. Nhớ điều đó khi trả giá."])
	_person(out, Vector2(2.0, 8.6), Vector2(-0.2, 1.0), "villager", "Cô gánh muối", [
		"Đi trên bờ ruộng thôi nhé. Giẫm xuống là muối lẫn bùn, phải bỏ."])
	_item(out, k.p3(Vector2(5.2, 7.4), 0.5), "[F] Lục bao muối", 190, "Trong bao muối có gói tiền giấu cho khỏi ẩm: +%s vàng.")
	_item(out, k.p3(Vector2(-1.6, 11.6), 0.7), "[F] Lục xe muối", 180, "Túi tiền công kẹp dưới sàn xe: +%s vàng.")
