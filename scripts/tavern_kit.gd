class_name TavernKit
extends RefCounted
## AN4 (27/12): ruột quán rượu cảng thế kỷ 18 (scripts/tavern.gd dựng dần như nhà dân AM2). Quán nào cũng cùng một vỏ 8 x 8 m hai tầng
## nên đồ đạc đặt theo toạ độ cố định: gốc ở giữa sàn, +Z ra cửa chính (cửa ở x = +1).
##   Trước (z > LZ)  : gian cao hai tầng, bàn dài, bàn xúc xắc, lò sưởi bên phải, đèn chùm.
##   Sau (z < LZ)    : quầy rượu, tủ chai, giá thùng nằm; trên đầu là gác lửng có lan can, thang sát vách -X.
## Ba kiểu (`theme`): 0 cảng nghèo (vữa bẩn, ván bạc, lưới, mái chèo), 1 phố lớn (ốp gỗ sẫm, tranh biển), 2 lục địa (gạch, đá, đồ thiếc).

const T := "res://assets/tavern/tex/"
const LZ := 0.0                          # mép gác lửng
const TOP := 5.79                        # trần gian trước, tính từ sàn trệt
const BAR := Rect2(-1.55, -2.46, 5.35, 0.62)
const BAR_H := 1.08
const KEEPER := Vector3(0.90, 0.0, -2.86)     # chủ quán đứng
const ORDER := Vector3(0.90, 0.0, -1.46)      # khách đứng gọi rượu
const DICE := Vector3(2.72, 0.0, 2.92)
const DICE_H := 0.76
const HEARTH_Z := 1.0
const FILES := ["ship_model", "stool_log"]
const TEX := ["wood_table_worn", "rough_wood", "medieval_red_brick", "red_brick_plaster_patch_02", "rough_plaster_brick_04", "plastered_wall_03", "old_wood_floor", "weathered_brown_planks"]

static var _mats := {}
static var _mesh := {}
static var _keep: Array = []
static var _want: Array = []
static var _asked := false


## Nạp thêm ảnh và mô hình riêng của quán ở luồng phụ. true khi đủ.
static func warm() -> bool:
	if not _asked:
		_asked = true
		for n: String in TEX:
			for k: String in ["_a.jpg", "_n.jpg", "_o.jpg"]:
				_want.append(T + n + k)
		for n: String in FILES:
			_want.append(HouseKit.M + n + ".res")
		for q: String in _want:
			ResourceLoader.load_threaded_request(q)
	for i in 2:
		if _want.is_empty():
			return true
		if ResourceLoader.load_threaded_get_status(_want[0]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		_keep.append(ResourceLoader.load_threaded_get(_want.pop_front()))
	return _want.is_empty()


# ---------- Vật liệu ----------

static func tex(name: String, tile: float, tint := Color.WHITE) -> Material:
	var key := "%s_%.2f_%s" % [name, tile, tint.to_html()]
	if not _mats.has(key):
		var m := ORMMaterial3D.new()
		m.albedo_texture = load(T + name + "_a.jpg")
		m.normal_enabled = true
		m.normal_texture = load(T + name + "_n.jpg")
		m.orm_texture = load(T + name + "_o.jpg")
		m.albedo_color = tint
		m.uv1_scale = Vector3.ONE * (2.0 / tile)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats[key] = m
	return _mats[key]


static func glass(key: String, c: Color, back: Color) -> Material:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.10
		m.metallic_specular = 0.7
		m.backlight_enabled = true
		m.backlight = back
		_mats[key] = m
	return _mats[key]


## Vật liệu theo kiểu quán: tuong (trên), chan (ốp chân tường), san, go (đồ mộc), mat (mặt bàn mòn), xa (xà).
static func look(theme: int, part: String) -> Material:
	match part:
		"tuong":
			return [tex("plastered_wall_03", 2.6, Color(1.02, 0.94, 0.78)), HouseKit.tex("beige_wall_001", 2.4, Color(1.12, 1.00, 0.76)), tex("rough_plaster_brick_04", 2.4, Color(1.0, 0.95, 0.88))][theme]
		"chan":
			return [tex("weathered_brown_planks", 2.0, Color(0.95, 0.92, 0.88)), HouseKit.mt("vach_go"), tex("medieval_red_brick", 1.9, Color(0.92, 0.86, 0.80))][theme]
		"san":
			return [tex("old_wood_floor", 2.2, Color(0.92, 0.88, 0.82)), tex("old_wood_floor", 2.2, Color(0.74, 0.60, 0.48)), HouseKit.mt("gach")][theme]
		"san_gac":
			return tex("old_wood_floor", 2.2, Color(0.80, 0.72, 0.62))
		"go":
			return [tex("rough_wood", 1.3, Color(0.92, 0.84, 0.74)), HallKit.mt("wood_dark"), tex("rough_wood", 1.3, Color(0.62, 0.48, 0.36))][theme]
		"mat":
			return [tex("wood_table_worn", 1.6, Color(0.96, 0.88, 0.78)), tex("wood_table_worn", 1.6, Color(0.78, 0.58, 0.42)), tex("wood_table_worn", 1.6, Color(0.88, 0.72, 0.56))][theme]
		"tran":
			return [tex("weathered_brown_planks", 2.0, Color(0.78, 0.74, 0.70)), GeoKit.mat("wood_planks"), HouseKit.mt("voi")][theme]
	return [tex("rough_wood", 1.6, Color(0.60, 0.50, 0.42)), HallKit.mt("wood_dark"), tex("rough_wood", 1.6, Color(0.42, 0.32, 0.25))][theme]


static func pewter() -> Material:
	return GeoKit.flat("an4_thiec", Color(0.46, 0.46, 0.44), 0.42, 0.85)


# ---------- Một tầng ----------

class Rm extends HouseKit.Rm:
	var look := 0                    # kiểu quán
	var loose: Array = []            # đồ rời trên bàn, văng được: {n, r (bán kính), kind, t (bàn số)}

	func begin(h0: Dictionary, f: int) -> void:
		super(h0, f)
		look = int(h0.get("inn", 0))
		theme = "quan"
		# Cửa sổ phía sau nằm sau quầy: đóng then, coi như cửa sổ thường.
		keep = []
		need = []
		if f == 0:
			need = [Vector2(1.0, hz - 0.6), Vector2(-hx + 0.43, 0.02)]
		else:
			room = Rect2(-hx, -hz, hx * 2.0, hz + TavernKit.LZ)
			areas = [room]
			need = [Vector2(-hx + 0.43, -hz + 0.42)]
			mark(Rect2(-hx, TavernKit.LZ - 0.10, hx * 2.0, hz - TavernKit.LZ + 0.2), 1)

	## Vật cản hình chữ nhật (khung nhà) có va chạm cao ht.
	func thing(q: Rect2, ht: float, y := 0.0) -> void:
		block(q, true)
		HouseKit._bx(self, Vector3(q.size.x, ht, q.size.y), Vector3(q.get_center().x, y + ht * 0.5, q.get_center().y))

	## Đồ rời đứng trên mặt bàn số t.
	func put_loose(kind: String, f: HallKit.F, c: Vector3, turn: float, t: int) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = TavernKit.item(kind)
		mi.transform = Transform3D(f.bs * Basis(Vector3.UP, turn), f.p(c))
		mi.layers = 1 | HouseKit.LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 22.0
		root.add_child(mi)
		loose.append({"n": mi, "kind": kind, "t": t, "p": mi.position, "at": mi.transform})
		return mi


static func steps(r: Rm) -> Array:
	if r.fl > 0:
		return [HouseKit._solids.bind(r), _loft_floor.bind(r), _skin.bind(r, 0), _skin.bind(r, 1), _skin.bind(r, 2), _skin.bind(r, 3), _roof.bind(r), HouseKit._stairs.bind(r), _loft_rail.bind(r), _flue.bind(r), _loft.bind(r), _loft_walls.bind(r)]
	return [HouseKit._solids.bind(r), _floor.bind(r), _skin.bind(r, 0), _skin.bind(r, 1), _skin.bind(r, 2), _skin.bind(r, 3), _beams.bind(r), HouseKit._stairs.bind(r), _hearth.bind(r), _bar.bind(r), _bar_top.bind(r),
		_back_bar.bind(r), _casks.bind(r), _long_table.bind(r), _round.bind(r), _dice_table.bind(r), _stand_barrel.bind(r), _lamp.bind(r), _walls.bind(r), _around_bar.bind(r)]


# ---------- Vỏ trong ----------

static func _floor(r: Rm) -> void:
	r.b.box(look(r.look, "san"), Vector3(r.hx * 2.0, 0.02, r.hz * 2.0), Transform3D(Basis(), Vector3(0, -0.01, 0)), 0.0)
	_skirting(r)


static func _skirting(r: Rm) -> void:
	for s in 4:
		var L := r.hx if s < 2 else r.hz
		var at := -L
		for c: Array in HouseKit._door_cuts(r, s) + [[L + 1.0, 1.0]]:
			var b := minf(float(c[0]) - float(c[1]), L)
			if b > at + 0.05:
				r.wall_f(s, (at + b) * 0.5).box(look(r.look, "xa"), Vector3(b - at, 0.15, 0.035), Vector3(0, 0.075, 0.018), 0.006)
			at = float(c[0]) + float(c[1])


static func _loft_floor(r: Rm) -> void:
	for q: Rect2 in HouseKit._around(r, HouseKit.hole(r.home)):
		r.b.box(look(r.look, "san_gac"), Vector3(q.size.x, 0.02, q.size.y), Transform3D(Basis(), Vector3(q.get_center().x, -0.01, q.get_center().y)), 0.0)


## Mặt trong của tường: chân ốp (ván, gỗ sẫm hoặc gạch), trên là vữa. Gian trước cao suốt hai tầng nên trên lầu không ốp ở phía đó.
static func _skin(r: Rm, s: int) -> void:
	var yt := HouseShell.STOREY if r.fl == 0 else HouseKit.CEIL + 0.02
	var split := [1.12, 1.24, 0.98][r.look] as float if r.fl == 0 else 0.0
	var up := TownProps.Geo.new()
	var low := TownProps.Geo.new()
	for q: Array in r.segs:
		if int(q[1]) != s:
			continue
		var o := HouseShell.seg_xf(r.home["W"], r.home["D"], q).origin
		var u := o.x if s < 2 else o.z
		var L := r.hx if s < 2 else r.hz
		var a := maxf(u - 1.0, -L)
		var b := minf(u + 1.0, L)
		if split > 0.0:
			HouseKit._panel(r, low, s, a, b, u, q[3], 0.0, split, 0.014)
		HouseKit._panel(r, up, s, a, b, u, q[3], split, yt, 0.008)
		# Khung gỗ quanh cửa sổ, bậu cửa.
		if HouseKit.WIN.has(q[3]):
			var w: Array = HouseKit.WIN[q[3]]
			var f := r.wall_f(s, u)
			f.box(look(r.look, "xa"), Vector3(float(w[0]) * 2.0 - 0.02, 0.05, 0.13), Vector3(0, float(w[1]) - HouseShell.FLOOR_Y - 0.02, 0.045), 0.01)
	TownProps.put(r.b, look(r.look, "tuong"), up.arr(), Transform3D())
	if split > 0.0:
		TownProps.put(r.b, look(r.look, "chan"), low.arr(), Transform3D())
		var L2 := r.hx if s < 2 else r.hz
		# Nẹp trên hàng ốp, ngắt ở cửa và cửa sổ.
		var cuts: Array = []
		for o: Array in r.walls[s]:
			cuts.append([float(o[0]), 0.74 if o[4] in ["truoc", "sau"] else float(o[1]) - 0.06])
		cuts.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		var at := -L2
		for c: Array in cuts + [[L2 + 1.0, 1.0]]:
			var b := minf(float(c[0]) - float(c[1]), L2)
			if b > at + 0.05:
				r.wall_f(s, (at + b) * 0.5).box(look(r.look, "xa"), Vector3(b - at, 0.06, 0.045), Vector3(0, split, 0.022), 0.01)
			at = float(c[0]) + float(c[1])
	# Cột gỗ góc tường và giữa mặt dài (khung nhà), chạy suốt chiều cao.
	for sx: float in [-1.0, 1.0]:
		var L3 := r.hx if s < 2 else r.hz
		r.wall_f(s, sx * (L3 - 0.05)).box(look(r.look, "xa"), Vector3(0.13, yt, 0.10), Vector3(0, yt * 0.5, 0.05), 0.012)


## Trần gian quầy: ván sàn gác, dầm dọc, xà ngang lớn đỡ mép gác trên hai cột có chống chéo.
static func _beams(r: Rm) -> void:
	var y := HouseShell.STOREY - 0.15
	var hl := HouseKit.hole(r.home)
	var up := Rect2(-r.hx, -r.hz, r.hx * 2.0, r.hz + LZ)
	for q: Rect2 in [Rect2(hl.end.x, up.position.y, up.end.x - hl.end.x, up.size.y), Rect2(up.position.x, up.position.y, hl.size.x, hl.position.y - up.position.y), Rect2(up.position.x, hl.end.y, hl.size.x, up.end.y - hl.end.y)]:
		r.b.box(look(r.look, "tran"), Vector3(q.size.x, 0.12, q.size.y), Transform3D(Basis(), Vector3(q.get_center().x, y + 0.075, q.get_center().y)), 0.0)
	var xa := look(r.look, "xa")
	var x := hl.end.x + 0.05
	while x < r.hx:
		r.b.box(xa, Vector3(0.11, 0.14, r.hz + LZ - 0.1), Transform3D(Basis(), Vector3(x, y - 0.055, (-r.hz + LZ - 0.1) * 0.5)), 0.014)
		x += 0.66
	# Xà lớn ở mép gác và hai cột.
	r.b.box(xa, Vector3(r.hx * 2.0, 0.27, 0.22), Transform3D(Basis(), Vector3(0, y - 0.03, LZ - 0.11)), 0.02)
	for px: float in [-1.30, 1.72]:
		var f := r.at(px, LZ - 0.11)
		f.box(xa, Vector3(0.19, y - 0.16, 0.19), Vector3(0, (y - 0.16) * 0.5, 0), 0.022)
		f.box(xa, Vector3(0.27, 0.16, 0.27), Vector3(0, 0.08, 0), 0.02)
		for sx: float in [-1.0, 1.0]:
			f.beam(xa, Vector3(sx * 0.07, y - 0.78, 0), Vector3(sx * 0.58, y - 0.16, 0), 0.10, 0.10)
		r.thing(Rect2(px - 0.11, LZ - 0.22, 0.22, 0.22), y)
		# Móc sắt treo áo, mũ.
		f.cyl(HallKit.mt("iron"), Vector3(0, 1.72, 0.09), Vector3(0, 1.75, 0.17), 0.007, 0.006, 5, true)


## Trần gian trước và trần gác: ván, xà ngang.
static func _roof(r: Rm) -> void:
	var y := HouseKit.CEIL
	r.b.box(look(r.look, "tran"), Vector3(r.hx * 2.0, 0.04, r.hz * 2.0), Transform3D(Basis(), Vector3(0, y + 0.02, 0)), 0.0)
	for i in 6:
		r.b.box(look(r.look, "xa"), Vector3(r.hx * 2.0, 0.17, 0.14), Transform3D(Basis(), Vector3(0, y - 0.075, -r.hz + (i + 0.5) * r.hz * 2.0 / 6.0)), 0.016)


static func _loft_rail(r: Rm) -> void:
	var xa := look(r.look, "xa")
	var z := LZ - 0.07
	r.b.box(xa, Vector3(r.hx * 2.0 - 0.02, 0.07, 0.10), Transform3D(Basis(), Vector3(0, 1.0, z)), 0.018)
	r.b.box(xa, Vector3(r.hx * 2.0 - 0.02, 0.06, 0.07), Transform3D(Basis(), Vector3(0, 0.10, z)), 0.008)
	var n := 34
	for i in n:
		var x := -r.hx + (i + 0.5) * r.hx * 2.0 / n
		if i % 8 == 4:
			r.b.box(xa, Vector3(0.10, 1.08, 0.10), Transform3D(Basis(), Vector3(x, 0.54, z)), 0.014)
		else:
			r.at(x, z).lathe(xa, "an4_con_tien", [Vector2(0.020, 0.12), Vector2(0.024, 0.22), Vector2(0.034, 0.34), Vector2(0.018, 0.48), Vector2(0.026, 0.56), Vector2(0.018, 0.64), Vector2(0.024, 0.86), Vector2(0.020, 0.97)], 7, Vector3.ZERO)
	HouseKit._bx(r, Vector3(r.hx * 2.0, 1.05, 0.10), Vector3(0, 0.525, z))


# ---------- Lò sưởi ----------

static func _hearth(r: Rm) -> void:
	var w := 1.72
	var d := 0.56
	var f := r.wall_f(2, HEARTH_Z)
	var st: Material = [GeoKit.mat("stone_wall"), tex("medieval_red_brick", 1.9, Color(0.86, 0.78, 0.72)), GeoKit.mat("stone_wall", Color(1.05, 1.0, 0.92))][r.look]
	var br: Material = [look(0, "tuong"), look(1, "tuong"), tex("red_brick_plaster_patch_02", 2.2, Color(1.0, 0.94, 0.86))][r.look]
	var xa := look(r.look, "xa")
	var jw := 0.31
	for sx: float in [-1.0, 1.0]:
		f.box(st, Vector3(jw, 1.20, d), Vector3(sx * (w * 0.5 - jw * 0.5), 0.60, d * 0.5), 0.02)
	f.box(br, Vector3(w - 0.14, HouseShell.STOREY - 1.28, d - 0.12), Vector3(0, (HouseShell.STOREY + 1.28) * 0.5, (d - 0.12) * 0.5), 0.02)
	# Xà gỗ sồi trên miệng lò và bệ.
	f.box(xa, Vector3(w + 0.10, 0.25, 0.24), Vector3(0, 1.30, d - 0.06), 0.035)
	f.box(st, Vector3(w, 0.10, d - 0.1), Vector3(0, 1.24, (d - 0.1) * 0.5), 0.0)
	f.box(xa, Vector3(w + 0.26, 0.06, 0.34), Vector3(0, 1.455, d - 0.05), 0.014)
	var iw := w - jw * 2.0
	var so := HouseKit.mt("soot")
	f.box(so, Vector3(iw, 1.20, 0.03), Vector3(0, 0.60, 0.02), 0.0)
	for sx: float in [-1.0, 1.0]:
		f.box(so, Vector3(0.02, 1.18, d - 0.05), Vector3(sx * (iw * 0.5 - 0.008), 0.59, d * 0.5 - 0.02), 0.0)
	f.box(so, Vector3(iw, 0.03, d - 0.03), Vector3(0, 1.18, d * 0.5 - 0.02), 0.0)
	f.box(GeoKit.mat("stone_paving"), Vector3(w + 0.1, 0.05, 0.40), Vector3(0, 0.025, d + 0.20), 0.014)
	# Củi, than, vỉ sắt.
	for i in 4:
		f.cyl(HouseKit.mt("bark"), Vector3(-0.36, 0.15 + (0.10 if i > 1 else 0.0), 0.16 + (i % 2) * 0.16), Vector3(0.36, 0.16 + (0.11 if i > 1 else 0.0), 0.20 + (i % 2) * 0.14), 0.062, 0.055, 8)
	f.box(HouseKit.mt("ember"), Vector3(0.62, 0.04, 0.28), Vector3(0, 0.06, 0.26), 0.0)
	for sx: float in [-1.0, 1.0]:
		f.box(HallKit.mt("iron"), Vector3(0.03, 0.035, 0.42), Vector3(sx * 0.30, 0.10, 0.27), 0.0)
		f.box(HallKit.mt("iron"), Vector3(0.035, 0.34, 0.035), Vector3(sx * 0.30, 0.17, 0.49), 0.006)
	# Nồi hầm treo xích.
	f.cyl(HallKit.mt("iron"), Vector3(-iw * 0.5, 1.02, 0.30), Vector3(iw * 0.5, 1.02, 0.30), 0.014, 0.014, 6)
	f.cyl(HallKit.mt("iron"), Vector3(-0.10, 1.02, 0.30), Vector3(-0.10, 0.80, 0.30), 0.007, 0.007, 5, true)
	r.model_at("pot_tall", f, Vector3(-0.10, 0.50, 0.30), 0.4, Vector3.ONE * 1.1, false)
	r.thing(_wall_rect(r, 2, HEARTH_Z, w, 0.0, d), HouseShell.STOREY)
	# Gờ đá trước lò: người không đứng lên than hồng.
	r.mark(_wall_rect(r, 2, HEARTH_Z, iw, d, 0.10), 1)
	f.light(Vector3(0, 0.70, d + 0.45), 1.9, 6.4, "lua")
	r.pts["lua"] = f.p(Vector3(0, 0.17, 0.27))
	# Bệ lò: tàu mô hình (phố lớn), nến, vò, chai; trên cao là mái chèo, tranh hoặc đĩa thiếc.
	r.model_at("candle_one" if r.look > 0 else "candle_wood", f, Vector3(-0.78, 1.485, d - 0.04), 0.0, Vector3.ONE, false)
	if r.look == 0:
		HallKit.candle(f, Vector3(-0.78, 1.695, d - 0.04), 0.05, 0.012)
	r.model_at("candle_one" if r.look > 0 else "jar_white", f, Vector3(0.78, 1.485, d - 0.04), 0.0, Vector3.ONE * (1.0 if r.look > 0 else 0.8), false)
	match r.look:
		0:
			for sx: float in [-1.0, 1.0]:
				_oar(f, Vector3(sx * 0.62, 1.72, d - 0.10), Vector3(-sx * 0.55, 2.80, d - 0.10))
			_float(f, Vector3(0, 1.62, d - 0.02), 0.10)
			_float(f, Vector3(0.20, 1.59, d - 0.05), 0.075)
		1:
			r.model_at("ship_model", f, Vector3(0, 1.485, d - 0.06), PI * 0.5, Vector3.ONE * ship_scale(0.62), false)
		_:
			for i in 5:
				f.lathe(pewter(), "an4_dia", [Vector2(0.0, 0.0), Vector2(0.075, 0.004), Vector2(0.085, 0.016), Vector2(0.125, 0.022), Vector2(0.128, 0.026), Vector2(0.0, 0.012)], 20, Vector3(-0.56 + 0.28 * i, 1.63, d + 0.02 - 0.10), true, Basis(Vector3.RIGHT, PI * 0.5 - 0.16))
			r.model_at("ship_model", f, Vector3(0, 1.80, d - 0.12), PI * 0.5, Vector3.ONE * ship_scale(0.50), false)
			f.box(xa, Vector3(0.78, 0.035, 0.20), Vector3(0, 1.785, d - 0.04), 0.008)
	# Đống củi, kẹp lửa.
	for i in 6:
		f.cyl(HouseKit.mt("bark"), Vector3(1.0 + 0.10 * (i % 3), 0.06 + 0.10 * (i / 3), 0.06), Vector3(1.0 + 0.10 * (i % 3), 0.07 + 0.10 * (i / 3), 0.46), 0.052, 0.046, 7)
	r.thing(_wall_rect(r, 2, HEARTH_Z + 1.10, 0.36, 0.0, 0.48), 0.26)
	f.cyl(HallKit.mt("iron"), Vector3(-0.98, 0.02, 0.20), Vector3(-0.94, 0.86, 0.06), 0.009, 0.009, 5, true)
	f.cyl(HallKit.mt("iron"), Vector3(-1.04, 0.02, 0.22), Vector3(-0.99, 0.80, 0.06), 0.008, 0.008, 5, true)


## Mô hình tàu gốc dài bao nhiêu thì thu về `len` mét.
static func ship_scale(len: float) -> float:
	var s := HouseKit.mesh("ship_model").get_aabb().size
	return len / maxf(s.x, s.z)


static func _wall_rect(r: Rm, s: int, u: float, w: float, d0: float, d: float) -> Rect2:
	return r._rect(s, u, d0, w, d)


static func _oar(f: HallKit.F, a: Vector3, b: Vector3) -> void:
	var m := tex("rough_wood", 1.3, Color(0.92, 0.84, 0.74))
	var ax := (b - a).normalized()
	f.cyl(m, a, b, 0.020, 0.022, 8)
	f.box(m, Vector3(0.13, 0.46, 0.022), a - ax * 0.12, 0.008, Basis(Quaternion(Vector3.UP, ax)))


static func _float(f: HallKit.F, c: Vector3, rad: float) -> void:
	f.lathe(glass("an4_phao", Color(0.10, 0.22, 0.20), Color(0.10, 0.30, 0.25)), "an4_phao%.3f" % rad, [Vector2(0, -rad), Vector2(rad * 0.55, -rad * 0.83), Vector2(rad * 0.90, -rad * 0.42), Vector2(rad, 0), Vector2(rad * 0.90, rad * 0.42), Vector2(rad * 0.55, rad * 0.83), Vector2(0, rad)], 14, c, true)


## Ống khói thu nhỏ dần đi qua gác.
static func _flue(r: Rm) -> void:
	var f := r.wall_f(2, HEARTH_Z)
	var br: Material = [look(0, "tuong"), look(1, "tuong"), tex("red_brick_plaster_patch_02", 2.2, Color(1.0, 0.94, 0.86))][r.look]
	f.box(br, Vector3(1.30, 0.62, 0.42), Vector3(0, 0.25, 0.21), 0.02)
	f.box(br, Vector3(1.04, HouseKit.CEIL - 0.4, 0.36), Vector3(0, (HouseKit.CEIL + 0.4) * 0.5, 0.18), 0.02)
	HouseKit._bx(r, Vector3(0.40, 2.8, 1.2), f.p(Vector3(0, 1.4, 0.2)))


# ---------- Quầy rượu ----------

static func _bar(r: Rm) -> void:
	var c := BAR.get_center()
	var f := r.at(c.x, c.y)
	var w := BAR.size.x
	var go := look(r.look, "go")
	var mat_ := look(r.look, "mat")
	# Thân quầy: khung, ván ô, chân lùi vào; mặt gỗ dày chìa về phía khách.
	f.box(look(r.look, "xa"), Vector3(w, 0.12, 0.46), Vector3(0, 0.06, -0.05), 0.008)
	f.box(go, Vector3(w, BAR_H - 0.17, 0.50), Vector3(0, 0.12 + (BAR_H - 0.17) * 0.5, -0.05), 0.0)
	var n := 6
	for i in n + 1:
		f.box(look(r.look, "xa"), Vector3(0.10, BAR_H - 0.16, 0.05), Vector3(-w * 0.5 + 0.05 + i * (w - 0.10) / n, 0.12 + (BAR_H - 0.17) * 0.5, 0.215), 0.010)
	for y: float in [0.20, BAR_H - 0.13]:
		f.box(look(r.look, "xa"), Vector3(w, 0.10, 0.045), Vector3(0, y, 0.213), 0.010)
	if r.look == 0:
		# Quầy cảng nghèo: ván đứng ghép thô.
		for i in 26:
			f.box(tex("weathered_brown_planks", 2.0, Color(0.95, 0.92, 0.88)), Vector3(w / 26.0 - 0.012, BAR_H - 0.36, 0.018), Vector3(-w * 0.5 + (i + 0.5) * w / 26.0, 0.12 + (BAR_H - 0.17) * 0.5, 0.206), 0.003)
	else:
		for i in n:
			f.box(go, Vector3((w - 0.10) / n - 0.24, BAR_H - 0.52, 0.030), Vector3(-w * 0.5 + 0.05 + (i + 0.5) * (w - 0.10) / n, 0.12 + (BAR_H - 0.17) * 0.5, 0.206), 0.012)
	f.box(mat_, Vector3(w + 0.03, 0.065, 0.70), Vector3(-0.015, BAR_H - 0.0325, 0.03), 0.018)
	# Thanh gác chân.
	var rail := HallKit.mt("bronze") if r.look > 0 else HallKit.mt("iron")
	f.cyl(rail, Vector3(-w * 0.5 + 0.06, 0.17, 0.36), Vector3(w * 0.5 - 0.02, 0.17, 0.36), 0.019, 0.019, 8)
	for i in 5:
		f.cyl(rail, Vector3(-w * 0.5 + 0.3 + i * (w - 0.6) / 4.0, 0.17, 0.36), Vector3(-w * 0.5 + 0.3 + i * (w - 0.6) / 4.0, 0.17, 0.22), 0.011, 0.011, 6, true)
	r.thing(Rect2(BAR.position, Vector2(BAR.size.x, BAR.size.y)), BAR_H)


static func _bar_top(r: Rm) -> void:
	var c := BAR.get_center()
	var f := r.at(c.x, c.y)
	var y := BAR_H
	# Thùng nhỏ có vòi đặt trên giá ở đầu quầy.
	var k := f.sub(Vector3(2.05, 0, -0.06))
	for sx: float in [-1.0, 1.0]:
		k.box(look(r.look, "xa"), Vector3(0.05, 0.14, 0.34), Vector3(sx * 0.14, y + 0.07, 0), 0.008)
	_cask(k, Vector3(0, y + 0.27, 0), 0.19, 0.44, true)
	# Nến, chuông gọi, sổ nợ, khăn lau, đĩa bánh.
	for q: Array in [[-2.20, 0.0], [1.28, -0.12]]:
		r.model_at("candle_one" if r.look > 0 else "candle_wood", f, Vector3(q[0], y, q[1]), 0.0, Vector3.ONE, false)
		if r.look == 0:
			HallKit.candle(f, Vector3(q[0], y + 0.21, q[1]), 0.045, 0.012)
	f.light(Vector3(-1.9, y + 0.62, 0.25), 0.95, 4.4)
	f.light(Vector3(1.2, y + 0.62, 0.15), 0.95, 4.4)
	f.lathe(HallKit.mt("bronze"), "an4_chuong", [Vector2(0.050, 0.0), Vector2(0.044, 0.02), Vector2(0.030, 0.05), Vector2(0.014, 0.065), Vector2(0.007, 0.075), Vector2(0.010, 0.10), Vector2(0.0, 0.11)], 12, Vector3(0.62, y, 0.05), true)
	HallKit.book(f, Vector3(-0.92, y, -0.16), 1, true, PI)
	HallKit.inkwell(f, Vector3(-0.62, y, -0.20))
	f.box(HouseKit.mt("ga"), Vector3(0.26, 0.018, 0.16), Vector3(0.10, y + 0.009, -0.20), 0.008, Basis(Vector3.UP, 0.4))
	r.model_at("board", f, Vector3(-1.52, y, -0.02), 0.2, Vector3.ONE, false)
	r.model_at("bread", f, Vector3(-1.52, y + 0.03, -0.02), 0.8, Vector3.ONE * 1.5, false)
	for i in 6:
		r.put_loose("ca_thiec" if r.look != 0 else "ca_go", f, Vector3(-0.42 + 0.115 * (i % 3), y, -0.02 + 0.13 * (i / 3)), i * 2.1, 1)
	r.put_loose("chai_hanh", f, Vector3(0.86, y, -0.14), 0.4, 1)
	r.put_loose("binh_da", f, Vector3(1.02, y, -0.16), 1.4, 1)
	# Hai chỗ khách đứng quầy; giữa là chỗ gọi rượu.
	f.station("uong_dung", Vector3(-2.18, 0, 0.62), PI, Vector3(-2.18, 0, 0.72), {"job": "dung", "bar": true})
	f.station("uong_dung", Vector3(-1.30, 0, 0.62), PI, Vector3(-1.30, 0, 0.72), {"job": "dung", "bar": true})
	f.station("uong_dung", Vector3(0.90, 0, 0.62), PI, Vector3(0.90, 0, 0.72), {"job": "dung", "bar": true})
	# Người bưng đồ lấy khay ở đầu trái quầy.
	r.at(-1.97, c.y).station("lay", Vector3.ZERO, PI * 0.5, Vector3(0, 0, -0.06), {"job": "bung", "end": 0})
	r.pts["khay"] = Vector3(-1.34, BAR_H + 0.008, c.y)
	r.need.append(Vector2(ORDER.x, ORDER.z))


## Tủ thấp sau quầy, hàng chai trên mặt tủ, kệ treo giữa các cửa sổ, ca treo móc.
static func _back_bar(r: Rm) -> void:
	var x0 := -2.55
	var x1 := 2.12
	var f := r.at((x0 + x1) * 0.5, -r.hz)
	var w := x1 - x0
	var go := look(r.look, "go")
	f.box(go, Vector3(w, 0.80, 0.34), Vector3(0, 0.44, 0.17), 0.0)
	f.box(look(r.look, "mat"), Vector3(w + 0.04, 0.045, 0.40), Vector3(0, 0.865, 0.20), 0.012)
	f.box(look(r.look, "xa"), Vector3(w, 0.08, 0.32), Vector3(0, 0.04, 0.17), 0.0)
	var n := 7
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * w / n
		f.box(look(r.look, "xa"), Vector3(w / n - 0.05, 0.66, 0.02), Vector3(x, 0.46, 0.345), 0.006)
		f.box(go, Vector3(w / n - 0.19, 0.50, 0.02), Vector3(x, 0.46, 0.354), 0.010)
		f.cyl(HallKit.mt("bronze"), Vector3(x + 0.20, 0.50, 0.36), Vector3(x + 0.20, 0.50, 0.385), 0.010, 0.014, 7, true)
	r.thing(Rect2(x0, -r.hz, w, 0.36), 0.88)
	var rg := r.rng
	var x := -w * 0.5 + 0.09
	while x < w * 0.5 - 0.08:
		if rg.randf() > 0.16:
			_bottle(f, Vector3(x, 0.888, rg.randf_range(0.10, 0.17)), rg.randi() % 7)
			if rg.randf() < 0.45:
				_bottle(f, Vector3(x + 0.05, 0.888, 0.285), rg.randi() % 7)
		x += rg.randf_range(0.125, 0.19)
	# Kệ treo: khoảng tường đặc giữa các cửa sổ.
	for q: Array in [[-2.25, 1.00], [0.135, 0.76], [1.86, 0.74]]:
		var g := r.at(float(q[0]), -r.hz)
		var sw := float(q[1])
		for y: float in [1.42, 1.80]:
			g.box(go, Vector3(sw, 0.032, 0.24), Vector3(0, y, 0.12), 0.006)
			for sx: float in [-1.0, 1.0]:
				g.beam(look(r.look, "xa"), Vector3(sx * (sw * 0.5 - 0.07), y - 0.17, 0.02), Vector3(sx * (sw * 0.5 - 0.07), y - 0.02, 0.19), 0.03, 0.03)
			var bx := -sw * 0.5 + 0.07
			while bx < sw * 0.5 - 0.06:
				if y > 1.6 or rg.randf() < 0.8:
					_bottle(g, Vector3(bx, y + 0.016, 0.12), rg.randi() % 7)
				bx += rg.randf_range(0.11, 0.15)
		g.box(go, Vector3(sw, 0.03, 0.27), Vector3(0, 2.22, 0.135), 0.006)
		for i in int(sw / 0.24):
			var jx := -sw * 0.5 + 0.13 + i * 0.24
			TownProps.put(r.s, pewter() if r.look != 0 else tex("rough_wood", 1.3), _ca_arr(), Transform3D(g.bs * Basis(Vector3.UP, i * 1.9), g.p(Vector3(jx, 2.236, 0.13))))
	# Ca treo dưới dầm trên quầy.
	for i in 11:
		var hx := -1.25 + i * 0.44
		var hf := r.at(hx, -2.34, 0.3 * sin(i * 2.3))
		hf.cyl(HallKit.mt("iron"), Vector3(0, 2.72, 0), Vector3(0, 2.60, 0), 0.004, 0.004, 4, true)
		TownProps.put(r.s, pewter() if (i + r.look) % 3 != 0 else tex("rough_wood", 1.3, Color(0.8, 0.66, 0.5)), _ca_arr(), Transform3D(hf.bs * Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, 0.0), hf.p(Vector3(0.055, 2.515, 0))))
	r.b.box(look(r.look, "xa"), Vector3(5.1, 0.05, 0.06), Transform3D(Basis(), Vector3(1.0, 2.70, -2.34)), 0.008)


## Giá thùng rượu nằm ở góc sau bên phải.
static func _casks(r: Rm) -> void:
	var f := r.at(2.96, -r.hz)
	for z: float in [0.18, 0.72]:
		f.box(look(r.look, "xa"), Vector3(1.46, 0.13, 0.12), Vector3(0, 0.065, z), 0.012)
	for sx: float in [-1.0, 1.0]:
		var g := f.sub(Vector3(sx * 0.37, 0, 0.47))
		r.model_at("barrel_wine", g, Vector3(0, 0.48, -0.43), 0.0).basis = g.bs * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, sx * 0.6)
		_tap(g, Vector3(0, 0.30, 0.46))
		r.model_at("bucket", g, Vector3(0.0, 0.0, 0.66), 0.5 * sx, Vector3.ONE * 0.62, false)
	r.thing(Rect2(2.24, -r.hz, 1.54, 0.94), 0.86)
	# Thùng nhỏ chồng lên, nằm giữa hai thùng lớn, sát tường cửa sổ.
	_cask(f, Vector3(0, 0.98, 0.36), 0.17, 0.42, false)


static func _tap(f: HallKit.F, c: Vector3) -> void:
	f.cyl(HallKit.mt("wood"), c, c + Vector3(0, -0.01, 0.10), 0.017, 0.014, 7, true)
	f.cyl(HallKit.mt("wood"), c + Vector3(0, -0.012, 0.085), c + Vector3(0, -0.055, 0.09), 0.012, 0.010, 7, true)
	f.cyl(HallKit.mt("wood"), c + Vector3(0, 0.0, 0.06), c + Vector3(0, 0.05, 0.06), 0.008, 0.008, 6, true)
	f.cyl(HallKit.mt("wood"), c + Vector3(-0.028, 0.055, 0.06), c + Vector3(0.028, 0.055, 0.06), 0.008, 0.008, 6, true)


## Thùng gỗ nhỏ nằm ngang, trục theo Z.
static func _cask(f: HallKit.F, c: Vector3, rad: float, len: float, tap: bool) -> void:
	var rot := Basis(Vector3.RIGHT, PI * 0.5)
	var h := len * 0.5
	f.lathe(tex("rough_wood", 0.9, Color(0.78, 0.60, 0.42)), "an4_thung%.2f" % rad, [Vector2(0.0, -h + 0.02), Vector2(rad * 0.80, -h + 0.02), Vector2(rad * 0.84, -h), Vector2(rad * 0.88, -h), Vector2(rad * 0.97, -h * 0.4), Vector2(rad, 0), Vector2(rad * 0.97, h * 0.4), Vector2(rad * 0.88, h), Vector2(rad * 0.84, h), Vector2(rad * 0.80, h - 0.02), Vector2(0.0, h - 0.02)], 18, c, false, rot)
	for z: float in [-0.88, -0.42, 0.42, 0.88]:
		var rr := rad * (1.0 - 0.12 * z * z) + 0.004
		f.cyl(HallKit.mt("iron"), c + Vector3(0, 0, z * h - 0.013), c + Vector3(0, 0, z * h + 0.013), rr, rr, 18)
	if tap:
		_tap(f, c + Vector3(0, -rad * 0.62, h - 0.02))


# ---------- Chai, ca, đồ nhỏ ----------

static func _bottle(f: HallKit.F, c: Vector3, k: int) -> void:
	var g := bottle(k)
	f.lathe(g[0], g[1], g[2], 14, c, true)
	if k != 3 and k != 6:
		f.cyl(HallKit.mt("sack"), c + Vector3(0, float((g[2] as Array)[-1].y) - 0.008, 0), c + Vector3(0, float((g[2] as Array)[-1].y) + 0.014, 0), 0.010, 0.011, 7, true)


## Dáng chai thế kỷ 17-18: chai củ hành, chai trụ thổi khuôn, chai vuông vai, bình sành.
static func bottle(k: int) -> Array:
	var xanh := glass("an4_xanh", Color(0.045, 0.085, 0.035), Color(0.10, 0.26, 0.06))
	var nau := glass("an4_nau", Color(0.13, 0.055, 0.015), Color(0.40, 0.16, 0.03))
	match k:
		0, 5:
			return [xanh, "an4_c0", [Vector2(0.0, 0.004), Vector2(0.050, 0.0), Vector2(0.072, 0.018), Vector2(0.078, 0.050), Vector2(0.066, 0.086), Vector2(0.034, 0.112), Vector2(0.019, 0.138), Vector2(0.0145, 0.178), Vector2(0.018, 0.182), Vector2(0.018, 0.190), Vector2(0.013, 0.194), Vector2(0.0, 0.194)]]
		1:
			return [xanh, "an4_c1", [Vector2(0.0, 0.0), Vector2(0.041, 0.0), Vector2(0.044, 0.012), Vector2(0.043, 0.150), Vector2(0.034, 0.184), Vector2(0.017, 0.206), Vector2(0.0135, 0.268), Vector2(0.017, 0.272), Vector2(0.017, 0.280), Vector2(0.0, 0.282)]]
		2:
			return [nau, "an4_c2", [Vector2(0.0, 0.0), Vector2(0.046, 0.0), Vector2(0.050, 0.014), Vector2(0.052, 0.110), Vector2(0.040, 0.146), Vector2(0.018, 0.166), Vector2(0.015, 0.212), Vector2(0.019, 0.216), Vector2(0.018, 0.226), Vector2(0.0, 0.228)]]
		3:
			return [GeoKit.flat("an4_sanh", Color(0.44, 0.36, 0.26), 0.38), "an4_c3", [Vector2(0.0, 0.0), Vector2(0.048, 0.0), Vector2(0.066, 0.034), Vector2(0.074, 0.090), Vector2(0.062, 0.148), Vector2(0.030, 0.186), Vector2(0.024, 0.212), Vector2(0.029, 0.226), Vector2(0.020, 0.230), Vector2(0.0, 0.222)]]
		4:
			return [glass("an4_ho_phach", Color(0.20, 0.10, 0.02), Color(0.62, 0.30, 0.05)), "an4_c4", [Vector2(0.0, 0.0), Vector2(0.036, 0.0), Vector2(0.038, 0.010), Vector2(0.040, 0.160), Vector2(0.032, 0.178), Vector2(0.014, 0.190), Vector2(0.012, 0.226), Vector2(0.018, 0.230), Vector2(0.018, 0.236), Vector2(0.0, 0.238)]]
	return [GeoKit.flat("an4_sanh2", Color(0.26, 0.17, 0.11), 0.32), "an4_c6", [Vector2(0.0, 0.0), Vector2(0.044, 0.0), Vector2(0.056, 0.030), Vector2(0.060, 0.080), Vector2(0.046, 0.124), Vector2(0.026, 0.150), Vector2(0.024, 0.176), Vector2(0.030, 0.184), Vector2(0.0, 0.180)]]


static var _ca: Array = []


## Ca có quai (lưới chung cho ca treo). Gốc ở đáy.
static func _ca_arr() -> Array:
	if _ca.is_empty():
		var g := TownProps.Geo.new()
		var pr := [Vector2(0.0, 0.004), Vector2(0.047, 0.0), Vector2(0.050, 0.008), Vector2(0.044, 0.020), Vector2(0.041, 0.112), Vector2(0.044, 0.118), Vector2(0.040, 0.118), Vector2(0.036, 0.098), Vector2(0.0, 0.096)]
		for i in pr.size() - 1:
			for k in 14:
				var a0 := TAU * k / 14.0
				var a1 := TAU * (k + 1) / 14.0
				var p: Vector2 = pr[i]
				var q: Vector2 = pr[i + 1]
				var t := (q - p).normalized()
				var n := Vector2(t.y, -t.x)
				var d0 := Vector3(cos(a0), 0, sin(a0))
				var d1 := Vector3(cos(a1), 0, sin(a1))
				var n0 := d0 * n.x + Vector3(0, n.y, 0)
				var n1 := d1 * n.x + Vector3(0, n.y, 0)
				g.quad(d0 * p.x + Vector3(0, p.y, 0), d1 * p.x + Vector3(0, p.y, 0), d1 * q.x + Vector3(0, q.y, 0), d0 * q.x + Vector3(0, q.y, 0), n0, n1, n1, n0, Vector2(k * 0.2, p.y * 4.0), Vector2(k * 0.2 + 0.2, p.y * 4.0), Vector2(k * 0.2 + 0.2, q.y * 4.0), Vector2(k * 0.2, q.y * 4.0))
		var prev := Vector3(0.041, 0.100, 0)
		for i in 6:
			var a := lerpf(1.25, -1.35, (i + 1) / 6.0)
			var c := Vector3(0.044 + 0.040 * cos(a), 0.062 + 0.040 * sin(a), 0) if i < 5 else Vector3(0.042, 0.026, 0)
			g.tube(prev, c, 0.0065, 0.0065, 6)
			prev = c
		_ca = g.arr()
	return _ca


## Lưới riêng của đồ rời và đồ cầm tay: "ca_thiec" | "ca_go" | "ca_bia" (ca đầy) | "chai_hanh" | "binh_da" | "dia" | "ban_do" (khay ca) | "coc_xx" (cốc lắc) | "xuc_xac".
static func item(id: String) -> ArrayMesh:
	if _mesh.has(id):
		return _mesh[id]
	var b := GeoKit.Batch.new()
	var r := HallKit.R.new()
	r.b = b
	r.s = b
	var f := r.at(0, 0)
	match id:
		"ca_thiec", "ca_go", "ca_bia":
			TownProps.put(b, pewter() if id != "ca_go" else tex("rough_wood", 1.3, Color(0.80, 0.64, 0.46)), _ca_arr(), Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.0) * (1.0 if id != "ca_go" else 1.12)), Vector3.ZERO))
			b.cyl(GeoKit.flat("an4_bot", Color(0.83, 0.74, 0.56), 0.9), Vector3(0, 0.099, 0), Vector3(0, 0.106, 0), 0.0395, 0.0385, 14, true)
			if id == "ca_go":
				for y: float in [0.030, 0.100]:
					b.cyl(HallKit.mt("iron"), Vector3(0, y - 0.006, 0), Vector3(0, y + 0.006, 0), 0.0510 - 0.03 * y, 0.0505 - 0.03 * y, 14, true)
		"chai_hanh":
			_bottle(f, Vector3.ZERO, 0)
		"chai_cao":
			_bottle(f, Vector3.ZERO, 1)
		"binh_da":
			_bottle(f, Vector3.ZERO, 3)
		"dia":
			f.lathe(pewter(), "an4_dia", [Vector2(0.0, 0.0), Vector2(0.075, 0.004), Vector2(0.085, 0.016), Vector2(0.125, 0.022), Vector2(0.128, 0.026), Vector2(0.0, 0.012)], 20, Vector3.ZERO)
			f.box(GeoKit.flat("an4_banh", Color(0.52, 0.33, 0.15), 0.9), Vector3(0.09, 0.035, 0.06), Vector3(-0.02, 0.030, 0.01), 0.014, Basis(Vector3.UP, 0.5))
			f.box(GeoKit.flat("an4_pho_mai", Color(0.80, 0.62, 0.26), 0.7), Vector3(0.05, 0.028, 0.035), Vector3(0.045, 0.027, -0.02), 0.005, Basis(Vector3.UP, 1.1))
		"khay":
			b.box(tex("rough_wood", 1.3, Color(0.72, 0.55, 0.38)), Vector3(0.44, 0.016, 0.30), Transform3D(), 0.006)
			for sx: float in [-1.0, 1.0]:
				b.box(tex("rough_wood", 1.3, Color(0.62, 0.46, 0.31)), Vector3(0.018, 0.034, 0.30), Transform3D(Basis(), Vector3(sx * 0.212, 0.014, 0)), 0.005)
				b.box(tex("rough_wood", 1.3, Color(0.62, 0.46, 0.31)), Vector3(0.44, 0.034, 0.018), Transform3D(Basis(), Vector3(0, 0.014, sx * 0.142)), 0.005)
		"coc_xx":
			# Cốc da lắc xúc xắc, miệng ở gốc, đáy ở trên (tư thế úp).
			f.lathe(GeoKit.flat("an4_da", Color(0.23, 0.11, 0.055), 0.62), "an4_coc", [Vector2(0.040, 0.004), Vector2(0.047, 0.0), Vector2(0.049, 0.006), Vector2(0.045, 0.016), Vector2(0.040, 0.092), Vector2(0.041, 0.100), Vector2(0.037, 0.108), Vector2(0.0, 0.108)], 18, Vector3.ZERO)
			f.lathe(GeoKit.flat("an4_da_trong", Color(0.10, 0.05, 0.03), 0.9, 0.0, 0.0, true), "an4_coc_trong", [Vector2(0.041, 0.004), Vector2(0.036, 0.092), Vector2(0.0, 0.094)], 18, Vector3.ZERO)
			for y: float in [0.022, 0.086]:
				b.cyl(HallKit.mt("rope"), Vector3(0, y - 0.0015, 0), Vector3(0, y + 0.0015, 0), 0.0462 - 0.06 * (y - 0.016), 0.0458 - 0.06 * (y - 0.016), 18, true)
		"xuc_xac":
			_die(b)
		"xu":
			b.cyl(HallKit.mt("gold"), Vector3.ZERO, Vector3(0, 0.0022, 0), 0.0135, 0.0135, 12, true)
	_mesh[id] = b.commit()
	return _mesh[id]


const DIE := 0.0165

## Con xúc xắc xương: khối vát cạnh, chấm lõm sẫm. Mặt 1 ở +Y, 6 ở -Y, 2 ở +Z, 5 ở -Z, 3 ở +X, 4 ở -X.
static func _die(b: GeoKit.Batch) -> void:
	# box() làm tròn cỡ tới 1 cm nên dựng khối 1 m rồi thu nhỏ.
	b.box(GeoKit.flat("an4_xuong", Color(0.86, 0.80, 0.66), 0.42), Vector3.ONE, Transform3D(Basis.from_scale(Vector3.ONE * DIE), Vector3.ZERO), 0.12)
	var ink := GeoKit.flat("an4_cham", Color(0.05, 0.035, 0.03), 0.7)
	for n in range(1, 7):
		var up := die_up(n)
		var u := Vector3(up.y, up.z, up.x)
		var v := up.cross(u)
		for q: Vector2 in pips(n):
			var c := up * (DIE * 0.5 - 0.0002) + (u * q.x + v * q.y) * DIE * 0.27
			b.cyl(ink, c, c + up * 0.00035, DIE * 0.088, DIE * 0.082, 8, true)


## Lửa trong lò: hai tấm trước sau, mỗi tấm một nhịp. `at` là mặt than.
static func fire(root: Node3D, at: Vector3, out: Vector3) -> Array:
	var ls: Array = []
	for i in 2:
		var q := QuadMesh.new()
		q.size = [Vector2(0.74, 0.62), Vector2(0.52, 0.44)][i]
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/hearth_fire.gdshader")
		m.set_shader_parameter("seed", 1.7 + 4.1 * i)
		m.render_priority = i
		q.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.position = at + Vector3(0, q.size.y * 0.5 - 0.09, 0) + out * (-0.03 + 0.10 * i)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 24.0
		root.add_child(mi)
		ls.append(mi)
	return ls


static func die_up(n: int) -> Vector3:
	return [Vector3.UP, Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN][n - 1]


## Mặt đang ngửa của con xúc xắc có hướng b.
static func die_face(b: Basis) -> int:
	var best := 1
	var bd := -2.0
	for n in range(1, 7):
		var d := (b * die_up(n)).normalized().y
		if d > bd:
			bd = d
			best = n
	return best


static func pips(n: int) -> Array:
	var o := Vector2.ZERO
	var a := Vector2(-1, -1)
	var b := Vector2(1, 1)
	var c := Vector2(-1, 1)
	var d := Vector2(1, -1)
	match n:
		1: return [o]
		2: return [a, b]
		3: return [a, o, b]
		4: return [a, b, c, d]
		5: return [a, b, c, d, o]
	return [a, b, c, d, Vector2(-1, 0), Vector2(1, 0)]


# ---------- Bàn ghế ----------

## Bàn ván dày trên hai chân chữ X.
static func _trestle(r: Rm, f: HallKit.F, w: float, d: float, h: float) -> void:
	for i in 3:
		f.box(look(r.look, "mat"), Vector3(w - 0.03 * (i % 2), 0.055, d / 3.0 - 0.006), Vector3(0.01 * (i - 1), h - 0.0275, (i - 1) * d / 3.0), 0.010)
	var go := look(r.look, "go")
	for sx: float in [-1.0, 1.0]:
		var x := sx * (w * 0.5 - 0.26)
		for sz: float in [-1.0, 1.0]:
			f.beam(go, Vector3(x, 0.02, sz * (d * 0.5 - 0.06)), Vector3(x, h - 0.06, -sz * (d * 0.5 - 0.20)), 0.075, 0.055)
		f.box(go, Vector3(0.09, 0.05, d - 0.14), Vector3(x, h - 0.08, 0), 0.008)
	f.box(go, Vector3(w - 0.5, 0.075, 0.05), Vector3(0, h * 0.5, 0), 0.008)


static func _long_table(r: Rm) -> void:
	# Trục dài theo Z của nhà. Người ngồi trong bàn này không đứng dậy (kẹt giữa băng và bàn): "fix".
	var f := r.at(-2.52, 2.02, PI * 0.5)
	var w := 2.36
	var d := 0.74
	var h := 0.76
	_trestle(r, f, w, d, h)
	r.thing(Rect2(-2.52 - d * 0.5, 2.02 - w * 0.5, d, w), h)
	var id := 2
	for sz: float in [-1.0, 1.0]:
		var g := f.sub(Vector3(0, 0, sz * (d * 0.5 + 0.06)), PI if sz > 0.0 else 0.0)
		g.box(look(r.look, "mat"), Vector3(w - 0.06, 0.05, 0.31), Vector3(0, 0.435, -0.32), 0.012)
		for sx: float in [-1.0, 1.0]:
			g.box(look(r.look, "go"), Vector3(0.055, 0.42, 0.27), Vector3(sx * (w * 0.5 - 0.28), 0.21, -0.32), 0.010)
		g.box(look(r.look, "go"), Vector3(w - 0.6, 0.07, 0.04), Vector3(0, 0.24, -0.32), 0.006)
		var c := g.p(Vector3(0, 0, -0.32))
		r.thing(Rect2(c.x - 0.17, c.z - w * 0.5 + 0.02, 0.34, w - 0.04), 0.46)
		for i in 3:
			g.station("uong", Vector3((i - 1) * 0.74, 0, 0), 0.0, Vector3((i - 1) * 0.74, 0, -0.95), {"job": "bang", "fix": true, "top": h, "tb": id})
	# Bữa ăn dở: đĩa, bình, nến; ca là đồ rời.
	for q: Array in [["dia", -0.74, 0.24], ["dia", 0.74, -0.235], ["binh_da", 0.0, 0.0], ["chai_hanh", -0.37, 0.02], ["chai_cao", -0.60, -0.07], ["ca_thiec", -1.02, 0.05], ["ca_go", 0.40, 0.22], ["ca_thiec", -0.02, -0.26]]:
		r.put_loose(q[0], f, Vector3(q[1], h, q[2]), float(q[1]) * 5.0, id)
	r.model_at("candle_big" if r.look == 2 else ("candle_one" if r.look == 1 else "candle_wood"), f, Vector3(0.33, h, -0.03), 0.0, Vector3.ONE * (0.8 if r.look == 2 else 1.0), false)
	if r.look == 0:
		HallKit.candle(f, Vector3(0.33, h + 0.21, -0.03), 0.05, 0.012)
	f.light(Vector3(0.30, h + 0.62, 0), 1.0, 4.6)
	r.pts["ban_dai"] = f.p(Vector3(0, 0, 0))


static func _chair_name(r: Rm) -> String:
	return ["stool", "ghe_go", "chair_carved"][r.look]


## Ghế ngồi có người dùng: gốc người ở c quay `turn`; ghế ở sau lưng 0,30 m; `side` = chỗ bước ra (khung của ghế).
static func _seat(r: Rm, f: HallKit.F, c: Vector3, turn: float, name: String, kind: String, side: Vector3, extra: Dictionary) -> Dictionary:
	var g := f.sub(c, turn)
	match name:
		"ghe_go":
			HouseKit._plain_chair(g)
		"stool":
			r.model_at("stool_log", g, Vector3(0, 0, -0.30), r.rng.randf() * TAU, Vector3.ONE * stool_scale())
		_:
			r.model_at(name, g, Vector3(0, 0, -0.30), 0.0, Vector3.ONE)
	var p := g.p(Vector3(0, 0, -0.30))
	r.thing(Rect2(p.x - 0.22, p.z - 0.22, 0.44, 0.44), 0.45)
	return g.station(kind, Vector3.ZERO, 0.0, side, extra)


static func stool_scale() -> float:
	return 0.45 / HouseKit.mesh("stool_log").get_aabb().end.y


static func _round(r: Rm) -> void:
	var f := r.at(2.50, 0.92)
	r.model_at("table_round", f, Vector3.ZERO, 0.4, Vector3(0.88, 0.77, 0.88))
	r.thing(Rect2(2.50 - 0.42, 0.92 - 0.42, 0.84, 0.84), 0.77)
	var nm := _chair_name(r)
	_seat(r, f, Vector3(-0.580, 0, 0.155), PI * 0.583, nm, "uong", Vector3(0.62, 0, -0.30), {"job": "ngoi", "top": 0.772, "tb": 3})
	_seat(r, f, Vector3(0.0, 0, 0.60), PI, nm, "uong", Vector3(0.62, 0, -0.30), {"job": "ngoi", "top": 0.772, "tb": 3})
	for q: Array in [["ca_go", -0.22, -0.10], ["dia", 0.20, -0.17], ["chai_cao", 0.10, 0.03]]:
		r.put_loose(q[0], f, Vector3(q[1], 0.772, q[2]), float(q[2]) * 9.0, 3)
	r.model_at("candle_one" if r.look > 0 else "candle_wood", f, Vector3(-0.09, 0.772, 0.0), 0.0, Vector3.ONE, false)
	if r.look == 0:
		HallKit.candle(f, Vector3(-0.09, 0.98, 0.0), 0.04, 0.012)
	f.light(Vector3(-0.05, 1.30, 0.05), 0.7, 3.8)


static func _dice_table(r: Rm) -> void:
	var f := r.at(DICE.x, DICE.z)
	var w := 0.80
	var h := DICE_H
	var go := look(r.look, "go")
	f.box(look(r.look, "mat"), Vector3(w, 0.05, w), Vector3(0, h - 0.025, 0), 0.012)
	f.box(go, Vector3(w - 0.12, 0.08, w - 0.12), Vector3(0, h - 0.09, 0), 0.006)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			f.box(go, Vector3(0.065, h - 0.06, 0.065), Vector3(sx * (w * 0.5 - 0.09), (h - 0.06) * 0.5, sz * (w * 0.5 - 0.09)), 0.010)
	# Gờ thấp quanh mép giữ xúc xắc khỏi rơi.
	for sx: float in [-1.0, 1.0]:
		f.box(go, Vector3(0.022, 0.024, w), Vector3(sx * (w * 0.5 - 0.011), h + 0.010, 0), 0.005)
		f.box(go, Vector3(w, 0.024, 0.022), Vector3(0, h + 0.010, sx * (w * 0.5 - 0.011)), 0.005)
	r.thing(Rect2(DICE.x - w * 0.5, DICE.z - w * 0.5, w, w), h)
	var nm := _chair_name(r)
	# Đối thủ ngồi lưng vào tường, người chơi ngồi phía cửa.
	_seat(r, f, Vector3(w * 0.5 + 0.06, 0, 0), -PI * 0.5, nm, "tro", Vector3(-0.72, 0, 0.16), {"job": "xuc_xac", "fix": true, "top": h, "tb": 4})
	var st := _seat(r, f, Vector3(-w * 0.5 - 0.06, 0, 0), PI * 0.5, nm, "nguoi_choi", Vector3(0.66, 0, -0.30), {"job": "-", "top": h, "tb": 4})
	r.pts["ghe_choi"] = st["pos"]
	r.put_loose("ca_thiec", f, Vector3(0.22, h, 0.31), 0.6, 4)
	r.model_at("candle_one" if r.look > 0 else "candle_wood", f, Vector3(-0.05, h, -0.31), 0.0, Vector3.ONE, false)
	if r.look == 0:
		HallKit.candle(f, Vector3(-0.05, h + 0.21, -0.31), 0.05, 0.012)
	f.light(Vector3(-0.05, h + 0.55, -0.20), 1.05, 3.6)
	r.need.append(Vector2(DICE.x - 0.66, DICE.z - 0.78))


## Thùng rượu dựng đứng làm bàn cho người đứng uống.
static func _stand_barrel(r: Rm) -> void:
	var f := r.at(3.02, -0.92)
	r.model_at("barrel_wine", f, Vector3.ZERO, 0.8)
	f.cyl(look(r.look, "mat"), Vector3(0, 0.885, 0), Vector3(0, 0.925, 0), 0.40, 0.40, 22)
	r.thing(Rect2(3.02 - 0.34, -0.92 - 0.34, 0.68, 0.68), 0.92)
	for q: Array in [["ca_go", -0.16, -0.06], ["ca_thiec", 0.02, 0.14], ["chai_hanh", 0.12, -0.12]]:
		r.put_loose(q[0], f, Vector3(q[1], 0.925, q[2]), float(q[1]) * 7.0, 5)
	f.station("uong_dung", Vector3(-0.70, 0, 0.04), PI * 0.5, Vector3(-0.72, 0, 0.06), {"job": "dung", "tb": 5})
	f.station("uong_dung", Vector3(0.02, 0, 0.70), PI, Vector3(-0.06, 0, 0.72), {"job": "dung", "tb": 5})


# ---------- Đèn, tường ----------

static func _lamp(r: Rm) -> void:
	var f := r.at(-0.35, 1.95)
	var y := 2.62
	if r.look == 0:
		# Bánh lái cũ treo dây làm đèn.
		var m := look(0, "xa")
		for i in 16:
			var a := TAU * i / 16.0
			var b := TAU * (i + 1) / 16.0
			f.beam(m, Vector3(cos(a) * 0.52, y, sin(a) * 0.52), Vector3(cos(b) * 0.52, y, sin(b) * 0.52), 0.05, 0.075)
		for i in 8:
			var a := TAU * i / 8.0
			f.cyl(m, Vector3(cos(a) * 0.06, y, sin(a) * 0.06), Vector3(cos(a) * 0.72, y, sin(a) * 0.72), 0.018, 0.020, 7)
			var c := Vector3(cos(a + 0.39) * 0.52, y + 0.038, sin(a + 0.39) * 0.52)
			f.cyl(HallKit.mt("iron"), c, c + Vector3(0, 0.012, 0), 0.040, 0.044, 8, true)
			HallKit.candle(f, c + Vector3(0, 0.012, 0), 0.05 + 0.02 * (i % 3), 0.015)
		f.cyl(m, Vector3(0, y - 0.06, 0), Vector3(0, y + 0.06, 0), 0.085, 0.085, 12)
		for i in 4:
			var a := TAU * i / 4.0 + 0.2
			f.cyl(HallKit.mt("rope"), Vector3(cos(a) * 0.52, y + 0.03, sin(a) * 0.52), Vector3(0, y + 1.0, 0), 0.009, 0.009, 5, true)
		f.cyl(HallKit.mt("rope"), Vector3(0, y + 1.0, 0), Vector3(0, TOP, 0), 0.014, 0.014, 6)
		f.light(Vector3(0, y - 0.1, 0), 1.7, 7.4, "chum")
	else:
		HallKit.chandelier(f, y, TOP, 0.60 if r.look == 1 else 0.68, 8)


static func _painting(r: Rm, s: int, u: float, y: float, k: int, sc := 1.0) -> void:
	var f := r.wall_f(s, u)
	r.model_at("frame_a", f, Vector3(0, y, 0.022), 0.0, Vector3.ONE * sc, false)
	var g := TownProps.Geo.new()
	var n := Vector3(0, 0, 1)
	var a := 0.265 * sc
	var b := 0.20 * sc
	var z := 0.022 + 0.005 * sc
	g.quad(Vector3(-a, y - 0.005 + b, z), Vector3(a, y - 0.005 + b, z), Vector3(a, y - 0.005 - b, z), Vector3(-a, y - 0.005 - b, z), n, n, n, n, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	f.put(HouseKit._canvas(k), g)


## Lưới cá vắt trên tường: dây chéo võng, phao gỗ.
static func _net(f: HallKit.F, w: float, y1: float, drop: float) -> void:
	var m := HallKit.mt("rope")
	var nx := int(w / 0.17)
	var at := func(u: float, v: float) -> Vector3:
		return Vector3((u - 0.5) * w, y1 - v * drop - 0.16 * sin(PI * u) * (0.4 + v), 0.035 + 0.02 * sin(u * 9.0 + v * 5.0))
	for i in nx + 1:
		for k in 5:
			for dir: float in [-1.0, 1.0]:
				var u0 := float(i) / nx + dir * k / float(nx) * 0.5
				var u1 := u0 + dir * 0.5 / nx
				if minf(u0, u1) < -0.001 or maxf(u0, u1) > 1.001:
					continue
				f.cyl(m, at.call(u0, k / 5.0), at.call(u1, (k + 1) / 5.0), 0.0035, 0.0035, 3, true)
	for i in 5:
		var c: Vector3 = at.call((i + 0.5) / 5.0, 1.0)
		f.cyl(HallKit.mt("wood"), c + Vector3(-0.045, 0, 0.02), c + Vector3(0.045, 0, 0.02), 0.032, 0.032, 8, true)


static func _walls(r: Rm) -> void:
	# Mặt -X: cửa sổ hẹp ở z = 1, tường đặc ở z = 3. Mặt trước: hai cửa sổ trái, một cửa sổ phải.
	match r.look:
		0:
			_net(r.wall_f(3, 2.72), 1.5, 2.66, 0.75)
			_oar(r.wall_f(3, 0.0), Vector3(0.0, 1.45, 0.07), Vector3(0.12, 2.86, 0.07))
			r.model_at("lantern", r.wall_f(0, 0.10), Vector3(0, 1.66, 0.14), 0.3, Vector3.ONE * 0.72, false)
		1:
			_painting(r, 3, 2.35, 1.98, 0, 1.15)
			_painting(r, 3, 3.22, 2.02, 5, 0.95)
			_painting(r, 3, 2.8, 3.55, 1, 1.5)
			HallKit.sconce(r.wall_f(3, 2.78), 1.80)
		_:
			_painting(r, 3, 2.80, 2.02, 3, 1.25)
			for i in 3:
				r.wall_f(3, 2.28 + 0.5 * i).lathe(pewter(), "an4_dia", [Vector2(0.0, 0.0), Vector2(0.075, 0.004), Vector2(0.085, 0.016), Vector2(0.125, 0.022), Vector2(0.128, 0.026), Vector2(0.0, 0.012)], 20, Vector3(0, 1.45, 0.05), true, Basis(Vector3.RIGHT, PI * 0.5))
			HallKit.sconce(r.wall_f(0, 0.10), 1.80)
	# Bảng tin cạnh cửa: giá rượu và mấy tờ rao.
	HallKit.notice(r.wall_f(2, -1.95), 0.74, 0.60, 1.62)
	# Áo choàng, mũ ba góc treo móc cạnh cửa.
	var f := r.wall_f(0, -0.02 if r.look != 0 else -0.05)
	f.box(look(r.look, "xa"), Vector3(0.44, 0.07, 0.03), Vector3(0, 2.02, 0.02), 0.008)
	for sx: float in [-1.0, 1.0]:
		f.cyl(HallKit.mt("iron"), Vector3(sx * 0.13, 2.02, 0.03), Vector3(sx * 0.13, 2.05, 0.10), 0.006, 0.006, 5, true)
	if r.look != 0:
		f.lathe(GeoKit.flat("an4_ao", Color(0.12, 0.13, 0.17), 0.95, 0.0, 0.0, true), "an4_ao", [Vector2(0.155, 0.0), Vector2(0.165, 0.10), Vector2(0.13, 0.55), Vector2(0.10, 0.92), Vector2(0.03, 1.04), Vector2(0.0, 1.05)], 13, Vector3(-0.13, 0.98, 0.085), false, Basis.from_scale(Vector3(1.0, 1.0, 0.42)))


static func _around_bar(r: Rm) -> void:
	# Góc dưới gầm thang: thùng, xô; hành, cá khô treo dưới dầm bên trái quầy.
	var f := r.at(-3.35, -3.42)
	r.model_at("bucket", r.at(-2.62, -0.30), Vector3(0, 0, 0), 0.4, Vector3.ONE * 0.9, false)
	HouseKit._bx(r, Vector3(0.28, 0.3, 0.28), Vector3(-2.62, 0.15, -0.30))
	r.block(Rect2(-2.76, -0.44, 0.28, 0.28), true)
	r.model_at("barrel_wine", f, Vector3(0.0, 0, 0.0), 0.5)
	r.thing(Rect2(-3.70, -3.77, 0.70, 0.70), 0.9)
	for i in 4:
		var h := r.at(-2.45 + 0.20 * i, -2.95)
		h.cyl(HallKit.mt("rope"), Vector3(0, 2.76, 0), Vector3(0, 2.50, 0), 0.004, 0.004, 4, true)
		if i % 2 == 0:
			for k in 4:
				r.model_at("onion", h, Vector3(0.028 * sin(k * 2.4), 2.50 - 0.055 * k, 0.028 * cos(k * 2.4)), k * 1.9, Vector3.ONE, false)
		else:
			h.lathe(GeoKit.flat("an4_giam_bong", Color(0.27, 0.15, 0.09), 0.62), "an4_giam_bong", [Vector2(0.0, 0.0), Vector2(0.03, -0.02), Vector2(0.026, -0.08), Vector2(0.075, -0.18), Vector2(0.085, -0.26), Vector2(0.055, -0.33), Vector2(0.0, -0.35)], 11, Vector3(0, 2.51, 0), true, Basis.from_scale(Vector3(1, 1, 0.75)))
	# Chỗ người bưng đồ đặt ca xuống, dọn ca về: đầu bàn dài, cạnh bàn tròn. "ca" = chỗ ca trên mặt bàn so với chỗ đứng.
	for q: Array in [[-2.52, 0.46, 0.0, 2, Vector3(-0.10, 0.76, 0.50)], [2.40, 0.17, 0.12, 3, Vector3(-0.10, 0.772, 0.43)]]:
		r.at(float(q[0]), float(q[1])).station("dat", Vector3.ZERO, float(q[2]), Vector3(0, 0, 0.04), {"job": "bung", "end": 1, "tb": q[3], "ca": q[4]})
	# Chỗ đứng nói chuyện giữa phòng và chỗ đứng xem.
	r.at(-0.95, 0.55).station("chuyen", Vector3.ZERO, PI * 0.42, Vector3(0, 0, 0.04), {"job": "dung", "pair": 1})
	r.at(-0.22, 0.88).station("chuyen", Vector3.ZERO, -PI * 0.62, Vector3(0, 0, 0.04), {"job": "dung", "pair": 1})


# ---------- Gác lửng ----------

static func _loft(r: Rm) -> void:
	var f := r.at(1.42, -1.95)
	_trestle(r, f, 1.40, 0.72, 0.76)
	r.thing(Rect2(1.42 - 0.70, -1.95 - 0.36, 1.40, 0.72), 0.76)
	var nm := _chair_name(r)
	_seat(r, f, Vector3(-0.34, 0, 0.42), PI, nm, "uong", Vector3(0.62, 0, -0.30), {"job": "ngoi", "top": 0.76, "tb": 6})
	_seat(r, f, Vector3(0.36, 0, -0.42), 0.0, nm, "uong", Vector3(0.62, 0, -0.30), {"job": "ngoi", "top": 0.76, "tb": 6})
	for q: Array in [["ca_go", -0.40, -0.18], ["chai_hanh", 0.02, 0.0], ["dia", 0.46, 0.15]]:
		r.put_loose(q[0], f, Vector3(q[1], 0.76, q[2]), float(q[1]) * 5.0, 6)
	r.model_at("candle_wood" if r.look == 0 else "candle_one", f, Vector3(-0.57, 0.76, -0.04), 0.0, Vector3.ONE, false)
	if r.look == 0:
		HallKit.candle(f, Vector3(-0.57, 0.97, -0.04), 0.05, 0.012)
	f.light(Vector3(-0.30, 1.40, 0), 0.95, 4.8)
	# Kho trên gác: thùng, bao, hòm sát tường sau.
	for q: Array in [[-2.05, -3.42, 0.3], [-1.32, -3.44, 1.1]]:
		r.model_at("barrel_wine", r.at(q[0], q[1]), Vector3.ZERO, q[2])
		r.thing(Rect2(float(q[0]) - 0.35, float(q[1]) - 0.35, 0.70, 0.70), 0.9)
	HallKit.crate(r.at(3.36, -3.38), Vector3.ZERO, 0.56, 0.12)
	r.thing(Rect2(3.05, -3.70, 0.62, 0.62), 0.56)
	for i in 2:
		HallKit.sack(r.at(2.58 + 0.10 * i, -3.42 + 0.02 * i), Vector3(0, 0.0, 0), 0.9, i * 1.1)
		break
	r.thing(Rect2(2.32, -3.68, 0.54, 0.50), 0.5)
	r.model_at("chest_wood", r.wall_f(2, -2.05), Vector3(0, 0, 0.26), 0.0)
	r.thing(_wall_rect(r, 2, -2.05, 0.86, 0.0, 0.48), 0.40)
	# Tựa lan can nhìn xuống.
	r.at(-0.55, LZ - 0.42).station("lan_can", Vector3.ZERO, 0.0, Vector3(0, 0, -0.12), {"job": "dung"})
	r.at(2.45, LZ - 0.42).station("lan_can", Vector3.ZERO, 0.0, Vector3(0, 0, -0.12), {"job": "dung"})


static func _loft_walls(r: Rm) -> void:
	match r.look:
		0:
			_net(r.wall_f(3, 2.6), 2.0, 2.35, 0.9)
			for i in 3:
				_float(r.wall_f(3, 1.9 + 0.5 * i), Vector3(0, 1.2 - 0.09 * (i % 2), 0.10), 0.09)
		1:
			_painting(r, 0, 0.0, 1.35, 2, 1.7)
		_:
			_painting(r, 0, 0.0, 1.35, 6, 1.7)
			HallKit.sconce(r.wall_f(1, 0.0), 1.7)


# ---------- Bảng hiệu ngoài cửa ----------

## Biển gỗ treo trên giá sắt cạnh cửa: khung nhà, dựng sẵn từ đầu (không hiện ra đột ngột).
static func sign_mesh(theme: int) -> ArrayMesh:
	var key := "bien%d" % theme
	if _mesh.has(key):
		return _mesh[key]
	var b := GeoKit.Batch.new()
	var r := HallKit.R.new()
	r.b = b
	r.s = b
	var f := r.at(0, 0)
	var ir := HallKit.mt("iron")
	# Tay sắt chìa ra 1,05 m, giằng chéo cong; bảng nằm trong mặt phẳng YZ.
	f.beam(ir, Vector3(0, 0, 0.0), Vector3(0, 0, 1.05), 0.028, 0.028)
	f.box(ir, Vector3(0.07, 0.34, 0.02), Vector3(0, -0.10, 0.01), 0.004)
	var prev := Vector3(0, -0.26, 0.02)
	for i in 7:
		var t := (i + 1) / 7.0
		var c := Vector3(0, -0.26 + 0.25 * t * t, 0.02 + 0.62 * t)
		f.cyl(ir, prev, c, 0.009, 0.009, 5, true)
		prev = c
	for z: float in [0.30, 0.90]:
		f.cyl(ir, Vector3(0, -0.01, z), Vector3(0, -0.10, z), 0.006, 0.006, 5, true)
	var wd := tex("rough_wood", 1.3, [Color(0.62, 0.55, 0.46), Color(0.40, 0.17, 0.13), Color(0.20, 0.28, 0.24)][theme])
	f.box(wd, Vector3(0.045, 0.56, 0.80), Vector3(0, -0.38, 0.60), 0.014)
	for sy: float in [-1.0, 1.0]:
		f.box(HallKit.mt("wood_dark"), Vector3(0.065, 0.045, 0.84), Vector3(0, -0.38 + sy * 0.27, 0.60), 0.010)
		f.box(HallKit.mt("wood_dark"), Vector3(0.065, 0.58, 0.045), Vector3(0, -0.38, 0.60 + sy * 0.40), 0.010)
	# Ca rượu chạm nổi hai mặt.
	var gold := GeoKit.flat("an4_son_vang", Color(0.62, 0.45, 0.16), 0.55, 0.2)
	for sx: float in [-1.0, 1.0]:
		f.box(gold, Vector3(0.016, 0.19, 0.14), Vector3(sx * 0.028, -0.30, 0.59), 0.006)
		f.box(GeoKit.flat("an4_son_kem", Color(0.80, 0.74, 0.60), 0.8), Vector3(0.018, 0.045, 0.16), Vector3(sx * 0.028, -0.195, 0.59), 0.008)
		f.box(gold, Vector3(0.014, 0.025, 0.06), Vector3(sx * 0.028, -0.25, 0.685), 0.004)
		f.box(gold, Vector3(0.014, 0.025, 0.06), Vector3(sx * 0.028, -0.35, 0.685), 0.004)
		f.box(gold, Vector3(0.014, 0.12, 0.022), Vector3(sx * 0.028, -0.30, 0.715), 0.004)
	_mesh[key] = b.commit()
	return _mesh[key]
