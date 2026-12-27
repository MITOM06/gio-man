class_name HallShell
extends RefCounted
## AF3 (27/12): vỏ rỗng của những công trình vào được bên trong (toà thị chính, nhà thờ, nhà hội). Dựng cùng lúc với
## thị trấn (scripts/euro_props.gd, town_props.gd gọi): tường dày có lỗ cửa và lỗ cửa sổ thật, mặt ngoài và mặt trong
## khác vật liệu, va chạm từng mảng tường. Đồ đạc, người, đèn, cánh cửa do scripts/halls.gd dựng khi người chơi tới gần.
##
## Khung toạ độ: EuroProps.K của mặt tường (k.side(q)); mặt ngoài ở z = zo, mặt trong ở z = zi < zo.
## Lỗ: {"x", "w", "y0", "y1", "arch": đầu vòm, "door": lối đi, "glass": "" | "clear" | "stained", "frame": Material}.

const T := 0.35                 # bề dày tường

static var _glass: StandardMaterial3D
static var _stained: ShaderMaterial


## Vữa quét vôi trong nhà: cùng ảnh vữa ngoài trời nhưng sạch, ít loang.
static func inner(tint: Color) -> Material:
	var key := "af3_in_" + tint.to_html()
	if not Island._mats.has(key):
		var m := GeoKit.mat("plaster", tint).duplicate() as ShaderMaterial
		m.set_shader_parameter("gain", 0.9)
		m.set_shader_parameter("age", 0.0)
		m.set_shader_parameter("moss", 0.0)
		m.set_shader_parameter("macro_amount", 0.07)
		m.set_shader_parameter("normal_depth", 0.45)
		Island._mats[key] = m
	return Island._mats[key]


static func glass() -> Material:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.62, 0.72, 0.70, 0.30)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.roughness = 0.12
		_glass.metallic_specular = 0.6
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass


static func stained() -> ShaderMaterial:
	if _stained == null:
		_stained = ShaderMaterial.new()
		_stained.shader = load("res://shaders/stained_glass.gdshader")
	return _stained


static func hole(x: float, w: float, y0: float, y1: float, arch := true, kind := "clear") -> Dictionary:
	return {"x": x, "w": w, "y0": y0, "y1": y1, "arch": arch, "door": kind == "door", "glass": "" if kind == "door" else kind}


## Mảng tường x0..x1, y0..y1 với các lỗ `ops`. plinth = cao chân tường đá phía ngoài (0 = không có).
static func wall(k: EuroProps.K, x0: float, x1: float, y0: float, y1: float, zi: float, zo: float, ops: Array,
		m_out: Material, m_in: Material, trim: Material, plinth := 0.0, m_plinth: Material = null) -> void:
	var list := ops.duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["x"]) < float(b["x"]))
	var go := TownProps.Geo.new()
	var gi := TownProps.Geo.new()
	var gr := TownProps.Geo.new()
	var both := func(a: float, b: float, c: float, d: float) -> void:      # mảng phẳng x a..b, y c..d ở cả hai mặt
		if b - a < 0.001 or d - c < 0.001:
			return
		EuroProps.fq(go, Vector3(a, c, zo), Vector3(b, c, zo), Vector3(b, d, zo), Vector3(a, d, zo), Vector3(0, 0, 1))
		EuroProps.fq(gi, Vector3(a, c, zi), Vector3(b, c, zi), Vector3(b, d, zi), Vector3(a, d, zi), Vector3(0, 0, -1))
	var at := x0
	var solid_from := x0
	for op: Dictionary in list:
		var x: float = op["x"]
		var hw: float = float(op["w"]) * 0.5
		var a := x - hw
		var b := x + hw
		var c: float = op["y0"]
		var d: float = op["y1"]
		var sp := d - hw if bool(op["arch"]) else d
		both.call(at, a, y0, y1)
		both.call(a, b, y0, c)
		if bool(op["arch"]):
			var n := 10
			for i in n:
				var t0 := PI - PI * i / n
				var t1 := PI - PI * (i + 1) / n
				var p := Vector2(x + cos(t0) * hw, sp + sin(t0) * hw)
				var q := Vector2(x + cos(t1) * hw, sp + sin(t1) * hw)
				EuroProps.fq(go, Vector3(p.x, p.y, zo), Vector3(q.x, q.y, zo), Vector3(q.x, y1, zo), Vector3(p.x, y1, zo), Vector3(0, 0, 1))
				EuroProps.fq(gi, Vector3(p.x, p.y, zi), Vector3(q.x, q.y, zi), Vector3(q.x, y1, zi), Vector3(p.x, y1, zi), Vector3(0, 0, -1))
				var tm := (t0 + t1) * 0.5
				EuroProps.fq(gr, Vector3(p.x, p.y, zi), Vector3(q.x, q.y, zi), Vector3(q.x, q.y, zo), Vector3(p.x, p.y, zo), Vector3(-cos(tm), -sin(tm), 0))
		else:
			both.call(a, b, d, y1)
			EuroProps.fq(gr, Vector3(a, d, zi), Vector3(b, d, zi), Vector3(b, d, zo), Vector3(a, d, zo), Vector3.DOWN)
		for e: Array in [[a, 1.0], [b, -1.0]]:
			EuroProps.fq(gr, Vector3(e[0], c, zi), Vector3(e[0], c, zo), Vector3(e[0], sp, zo), Vector3(e[0], sp, zi), Vector3(e[1], 0, 0))
		if c > y0 + 0.01:
			EuroProps.fq(gr, Vector3(a, c, zi), Vector3(b, c, zi), Vector3(b, c, zo), Vector3(a, c, zo), Vector3.UP)
		_trim(k, op, sp, zi, zo, trim)
		if str(op["glass"]) != "":
			_pane(k, op, sp, zi, zo)
		if bool(op["door"]):
			_block(k, solid_from, a, y0, y1, zi, zo)
			_block(k, a, b, d - hw * 0.4 if bool(op["arch"]) else d, y1, zi, zo)
			solid_from = b
		if plinth > 0.0:
			_plinth(k, at, a, y0, plinth, zo, m_plinth)
			if not bool(op["door"]):
				_plinth(k, a, b, y0, minf(plinth, c - y0), zo, m_plinth)
		at = b
	both.call(at, x1, y0, y1)
	_block(k, solid_from, x1, y0, y1, zi, zo)
	if plinth > 0.0:
		_plinth(k, at, x1, y0, plinth, zo, m_plinth)
	k.put(m_out, go)
	k.put(m_in, gi)
	k.put(trim, gr)


static func _block(k: EuroProps.K, a: float, b: float, y0: float, y1: float, zi: float, zo: float) -> void:
	if b - a > 0.02 and y1 - y0 > 0.02:
		k.col(Vector3(b - a, y1 - y0, zo - zi), Vector3((a + b) * 0.5, (y0 + y1) * 0.5, (zi + zo) * 0.5))


static func _plinth(k: EuroProps.K, a: float, b: float, y0: float, h: float, zo: float, m: Material) -> void:
	if b - a > 0.05 and h > 0.05:
		k.box(m, Vector3(b - a, h, 0.12), Vector3((a + b) * 0.5, y0 + h * 0.5, zo + 0.02), 0.02)


## Khung đá ôm quanh lỗ, nhô ra 5 cm ở cả hai mặt tường.
static func _trim(k: EuroProps.K, op: Dictionary, sp: float, zi: float, zo: float, m: Material) -> void:
	var x: float = op["x"]
	var hw: float = float(op["w"]) * 0.5
	var c: float = op["y0"]
	var zc := (zi + zo) * 0.5
	var dp := zo - zi + 0.1
	var t := 0.16 if bool(op["door"]) else 0.12
	for s: float in [-1.0, 1.0]:
		k.box(m, Vector3(t, sp - c, dp), Vector3(x + s * (hw + t * 0.5 - 0.01), (sp + c) * 0.5, zc), 0.015)
	if bool(op["arch"]):
		var n := 10
		var r := hw + t * 0.5 - 0.01
		for i in n:
			var a0 := PI * i / n
			var a1 := PI * (i + 1) / n
			k.beam(m, Vector3(x + cos(a0) * r, sp + sin(a0) * r, zc), Vector3(x + cos(a1) * r, sp + sin(a1) * r, zc), dp, t)
	else:
		k.box(m, Vector3(hw * 2.0 + t * 2.0, t, dp), Vector3(x, float(op["y1"]) + t * 0.5 - 0.01, zc), 0.015)
	if not bool(op["door"]):
		k.box(m, Vector3(hw * 2.0 + 0.4, 0.1, dp + 0.14), Vector3(x, c - 0.05, zc), 0.02)


## Tấm kính giữa bề dày tường + nẹp gỗ (kính trong) hoặc thanh sắt (kính màu).
static func _pane(k: EuroProps.K, op: Dictionary, sp: float, zi: float, zo: float) -> void:
	var g := TownProps.Geo.new()
	var x: float = op["x"]
	var hw: float = float(op["w"]) * 0.5
	var c: float = op["y0"]
	var zc := (zi + zo) * 0.5
	pane_geo(g, x, c, sp, hw, zc, bool(op["arch"]))
	var tinted := str(op["glass"]) == "stained"
	k.put(stained() if tinted else glass(), g)
	var top := float(op["y1"])
	var bar := EuroProps.mat("iron") if tinted else EuroProps.mat("wood_dark")
	var w := 0.03 if tinted else 0.055
	k.box(bar, Vector3(w, top - c, 0.05), Vector3(x, (top + c) * 0.5, zc))
	var rows := maxi(2, int(round((sp - c) / (0.7 if tinted else 0.45))))
	for i in range(1, rows + 1):
		k.box(bar, Vector3(hw * 2.0, w, 0.05), Vector3(x, lerpf(c, sp, float(i) / rows), zc))


static func pane_geo(g: TownProps.Geo, x: float, c: float, sp: float, hw: float, z: float, arch: bool) -> void:
	var n := Vector3(0, 0, 1)
	EuroProps.fq(g, Vector3(x - hw, c, z), Vector3(x + hw, c, z), Vector3(x + hw, sp, z), Vector3(x - hw, sp, z), n)
	if arch:
		for i in 10:
			var a0 := PI * i / 10.0
			var a1 := PI * (i + 1) / 10.0
			var p := Vector3(x + cos(a0) * hw, sp + sin(a0) * hw, z)
			var q := Vector3(x + cos(a1) * hw, sp + sin(a1) * hw, z)
			var m := Vector3(x, sp, z)
			g.tri(m, p, q, n, n, n, Vector2(0, sp) * 0.5, Vector2(p.x - x, p.y) * 0.5, Vector2(q.x - x, q.y) * 0.5)


## Ghi lại một công trình vào được để Halls dựng ruột và cánh cửa. room = lòng nhà (x, z), h = trần, plat = mặt nền đá cao ph, bậc thềm rộng sw.
static func register(k: EuroProps.K, id: String, kind: String, room: Rect2, h: float, doors: Array, plat: Rect2, ph: float, sw: float, extra := {}) -> void:
	var list: Array = k.I.get_meta("halls", [])
	var e := {"id": str(k.I.def.get("id", "")) + "/" + id, "kind": kind, "o": k.o, "yaw": k.yaw, "room": room, "h": h, "doors": doors, "plat": plat, "ph": ph, "sw": sw}
	e.merge(extra)
	list.append(e)
	k.I.set_meta("halls", list)
