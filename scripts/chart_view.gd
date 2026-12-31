class_name ChartView
extends Control
## AQ5: ô vẽ hải đồ lớn. Ba lớp chồng nhau: giấy + biển + đất (_land), mây che (_cloud), dấu và chữ (_marks).
## Con lăn phóng quanh con trỏ, giữ chuột trái kéo để dời, bấm trái / phải báo ra ngoài bằng signal.
## Chỗ đặt dấu và chữ tính ở layout() (không cần vẽ), nên kịch bản thử không cửa sổ cũng kiểm được chữ có đè nhau không.

signal pressed(item: Dictionary)                 # bấm trái vào một dấu
signal course_wanted(at: Vector2, snap_m: float) # bấm phải: đặt điểm đến (toạ độ thế giới)
signal hovered(item: Dictionary)

const ZOOM_MAX := 16.0
const ZOOM_OPEN := 2.6
const STEP := 1.25
const DRAG_PX := 6.0
const PICK_PX := 15.0
const SEA := Color("#b9c4ad")
const SEA_DEEP := Color("#9fb0a0")
const LAND_IN := Color("#e3cb92")        # đảo đã đặt chân tới
const LAND_OUT := Color("#d6cbad")       # mới thấy từ xa
const LAND_ICE := Color("#f1efe6")
const ROAD := Color("#8a5f35")

static var _fonts := {}

var world: Node
var zoom := ZOOM_OPEN
var center := Vector2.ZERO        # toạ độ thế giới ở giữa ô vẽ
var shown: Array = []             # món đang hiện: {it, p: chỗ vẽ dấu}
var blocks: Array[Rect2] = []     # chỗ các mảnh giấy đè lên hải đồ (toạ độ ô vẽ): chữ phải né
var _big_names: Array[Rect2] = []   # tên vùng cỡ lớn: núi vẽ né ra
var texts: Array = []             # chữ đang hiện: {rect, text, p, fs, font, col}
var hover := {}
var picked := ""                  # nơi bí mật đang chọn trong sổ

var _items: Array = []
var _items_t := 0.0
var _z_to := ZOOM_OPEN
var _hold_px := Vector2.INF       # điểm ảnh đứng yên khi phóng, và chỗ nó chỉ vào
var _hold_w := Vector2.ZERO
var _fly := Vector2.INF           # tâm đang trôi tới (nút về tàu, bấm trong sổ)
var _down := Vector2.INF
var _drag := false
var _land: Control
var _cloud: ColorRect
var _marks: Control
var _sheets: Array = []           # [đường bờ, ArrayMesh, đảo hoặc null]
var _hills: Array = []            # [Vector2, cao]
var _last_mask: ImageTexture
var _last_ver := -1
var _dirty := true


func _init(w: Node) -> void:
	world = w
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_land = Control.new()
	_cloud = ColorRect.new()
	_marks = Control.new()
	for c: Control in [_land, _cloud, _marks]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	var paper := ShaderMaterial.new()
	paper.shader = load("res://shaders/chart_paper.gdshader")
	paper.set_shader_parameter("noise", Island._noise_tex(false))
	_land.material = paper
	_cloud.material = cloud_material()
	_land.draw.connect(_draw_land)
	_marks.draw.connect(_draw_marks)
	resized.connect(func() -> void: _dirty = true)
	mouse_exited.connect(func() -> void: _hover_at(Vector2.INF))


static func cloud_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/chart_cloud.gdshader")
	m.set_shader_parameter("noise", Island._noise_tex(false))
	m.set_shader_parameter("corner", ChartFog.corner())
	m.set_shader_parameter("span", Vector2(ChartFog.W, ChartFog.H) * ChartFog.CELL)
	return m


# ================= Toạ độ =================

## Mét trên một điểm ảnh ở mức phóng z (z = 1 vừa trọn hải đồ).
func mpp(z := zoom) -> float:
	return maxf(Game.WORLD_HALF.x * 2.0 / maxf(size.x, 1.0), Game.WORLD_HALF.y * 2.0 / maxf(size.y, 1.0)) / z


func to_px(w: Vector2) -> Vector2:
	return size * 0.5 + (w - center) / mpp()


func to_world(px: Vector2) -> Vector2:
	return center + (px - size * 0.5) * mpp()


func _xf() -> Transform2D:
	var k := 1.0 / mpp()
	return Transform2D(Vector2(k, 0), Vector2(0, k), size * 0.5 - center * k)


## Không kéo hải đồ trôi khỏi khung; chiều nào nhỏ hơn khung thì nằm giữa.
func _clamp_center() -> void:
	var mid := Vector2(Game.WORLD_CENTER.x, Game.WORLD_CENTER.z)
	var room := (Game.WORLD_HALF - size * 0.5 * mpp()).max(Vector2.ZERO)
	center = center.clamp(mid - room, mid + room)


## Phóng to (up) hay thu nhỏ, giữ nguyên chỗ dưới con trỏ. now: khỏi trôi dần.
func wheel(at: Vector2, up: bool, now := false) -> void:
	_fly = Vector2.INF
	_hold_px = at
	_hold_w = to_world(at)
	_z_to = clampf(_z_to * (STEP if up else 1.0 / STEP), 1.0, ZOOM_MAX)
	if now:
		_set_zoom(_z_to)


func _set_zoom(z: float) -> void:
	zoom = z
	if _hold_px != Vector2.INF:
		center = _hold_w - (_hold_px - size * 0.5) * mpp()
	_clamp_center()
	_dirty = true


## Đưa chỗ w vào giữa ô vẽ. now: nhảy thẳng, không trôi.
func look_at_world(w: Vector2, z := 0.0, now := false) -> void:
	_hold_px = Vector2.INF
	if z > 0.0:
		_z_to = clampf(z, 1.0, ZOOM_MAX)
	if now:
		zoom = _z_to
		center = w
		_fly = Vector2.INF
		_clamp_center()
	else:
		_fly = w
	_dirty = true


func ship_at() -> Vector2:
	var p: Vector3 = world.call("focus_position")
	return Vector2(p.x, p.z)


# ================= Mở / cập nhật =================

## Vừa mở hải đồ: mây tan từ lần xem trước tới bây giờ. Trả về số ô mây mới tan.
func open() -> int:
	if _sheets.is_empty():
		_build_sheets()
	var fresh := 0
	var fog: ChartFog = Game.fog
	var m := _cloud.material as ShaderMaterial
	m.set_shader_parameter("mask_b", fog.texture())
	if _last_mask != null and _last_ver != fog.ver:
		fresh = fog.opened - int(_last_mask.get_meta("opened", 0))
	# Ít hơn lần trước là vừa nạp bản lưu khác: hiện thẳng, không cho mây khép lại trước mắt.
	if fresh > 0:
		m.set_shader_parameter("mask_a", _last_mask)
		m.set_shader_parameter("turn", 0.0)
		create_tween().tween_property(m, "shader_parameter/turn", 1.0, 1.7).set_delay(0.25)
	else:
		m.set_shader_parameter("turn", 1.0)
	_items_t = 0.0
	look_at_world(ship_at(), 0.0, true)
	refresh()
	return maxi(fresh, 0)


## Lúc đóng: nhớ lại đã thấy tới đâu.
func close() -> void:
	_last_mask = Game.fog.snapshot()
	_last_mask.set_meta("opened", Game.fog.opened)
	_last_ver = Game.fog.ver
	_down = Vector2.INF
	_drag = false
	_hover_at(Vector2.INF)


func refresh() -> void:
	_items = ChartItems.collect(world)
	(_cloud.material as ShaderMaterial).set_shader_parameter("mask_b", Game.fog.texture())
	layout()
	_dirty = true


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if absf(zoom - _z_to) > 0.001 * zoom:
		_set_zoom(_z_to if absf(zoom - _z_to) < 0.004 * zoom else lerpf(zoom, _z_to, 1.0 - exp(-14.0 * delta)))
	if _fly != Vector2.INF:
		center = center.lerp(_fly, 1.0 - exp(-9.0 * delta))
		if center.distance_to(_fly) < mpp():
			_fly = Vector2.INF
		var was := center
		_clamp_center()
		if was.distance_to(center) > mpp():
			_fly = Vector2.INF
		_dirty = true
	_items_t -= delta
	if _items_t <= 0.0:
		_items_t = 0.5
		refresh()
	if _dirty:
		_dirty = false
		_push()


func _push() -> void:
	layout()
	var m := _cloud.material as ShaderMaterial
	m.set_shader_parameter("origin", to_world(Vector2.ZERO))
	m.set_shader_parameter("area", size)
	m.set_shader_parameter("mpp", mpp())
	var pm := _land.material as ShaderMaterial
	pm.set_shader_parameter("view", get_viewport_rect().size)
	pm.set_shader_parameter("slide", global_position + to_px(Vector2(Game.WORLD_CENTER.x, Game.WORLD_CENTER.z)))
	pm.set_shader_parameter("frame", Vector4(global_position.x, global_position.y, size.x, size.y))
	_land.queue_redraw()
	_marks.queue_redraw()


# ================= Chuột =================

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					wheel(mb.position, mb.button_index == MOUSE_BUTTON_WHEEL_UP)
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_down = mb.position
					_drag = false
				else:
					if _down != Vector2.INF and not _drag:
						var it := at_px(mb.position)
						if not it.is_empty():
							pressed.emit(it)
					_down = Vector2.INF
					_drag = false
					mouse_default_cursor_shape = Control.CURSOR_ARROW
			MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					ask_course(mb.position)
		accept_event()
	elif event is InputEventMagnifyGesture:
		var g := event as InputEventMagnifyGesture
		_hold_px = g.position
		_hold_w = to_world(g.position)
		_z_to = clampf(_z_to * g.factor, 1.0, ZOOM_MAX)
		_set_zoom(_z_to)
		accept_event()
	elif event is InputEventPanGesture:
		pan((event as InputEventPanGesture).delta * -18.0)
		accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _down != Vector2.INF:
			if not _drag and mm.position.distance_to(_down) > DRAG_PX:
				_drag = true
				_hover_at(Vector2.INF)
				mouse_default_cursor_shape = Control.CURSOR_DRAG
				pan(mm.position - _down)
			elif _drag:
				pan(mm.relative)
		else:
			_hover_at(mm.position)


func pan(px: Vector2) -> void:
	_fly = Vector2.INF
	_hold_px = Vector2.INF
	_z_to = zoom
	center -= px * mpp()
	_clamp_center()
	_dirty = true


## Bấm phải ở điểm ảnh px: trúng dấu nào thì lấy đúng chỗ của dấu đó.
func ask_course(px: Vector2) -> void:
	var it := at_px(px)
	course_wanted.emit(it["at"] if not it.is_empty() else to_world(px), 14.0 * mpp())
	_dirty = true


func at_px(px: Vector2) -> Dictionary:
	var best := {}
	var bd := PICK_PX
	for s: Dictionary in shown:
		if str(s["it"]["icon"]) == "":
			continue
		var d: float = (s["p"] as Vector2).distance_to(px)
		if d < bd:
			bd = d
			best = s["it"]
	return best


func _hover_at(px: Vector2) -> void:
	var it := {} if px == Vector2.INF else at_px(px)
	if it.is_empty() and px != Vector2.INF:
		it = _isle_at(to_world(px))
	if str(it.get("id", "")) == str(hover.get("id", "")):
		return
	hover = it
	hovered.emit(it)
	_marks.queue_redraw()


## Rê chuột lên hòn đảo không có dấu nào: tên đảo và đã tới chưa.
func _isle_at(w: Vector2) -> Dictionary:
	if not Game.fog.seen(w.x, w.y):
		return {}
	for sh: Array in _sheets:
		var isl: Island = sh[2]
		if isl == null or not Geometry2D.is_point_in_polygon(w, sh[0]):
			continue
		var id := str(isl.def["id"])
		var known := Game.discovered.has(id)
		return {"id": "dat_" + id, "icon": "", "at": Vector2(isl.position.x, isl.position.z),
			"name": tr(str(isl.def["name"])) if known or Game.sighted.has(id) else tr("Đảo chưa rõ tên"),
			"info": [tr("Đã đặt chân tới") if known else tr("Chưa đặt chân tới")]}
	return {}


# ================= Xếp chỗ dấu và chữ =================

static func font(role: String) -> Font:
	if not _fonts.has(role):
		_fonts[role] = UIStyle.font(role)
	return _fonts[role]


## Chọn món nào hiện ở mức phóng này và chữ nằm đâu. Món quan trọng giành chỗ trước; chữ hết chỗ thì thôi, không đè.
func layout() -> void:
	shown = []
	texts = []
	var frame := Rect2(Vector2.ZERO, size)
	var taken: Array[Rect2] = []
	var list := _items.filter(func(it: Dictionary) -> bool: return zoom >= float(it["z"]) or it["id"] == picked)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["prio"] > b["prio"] or (a["prio"] == b["prio"] and str(a["id"]) < str(b["id"])))
	# Tàu mình luôn thấy rõ: không chữ, không dấu nào đè lên.
	var me := to_px(ship_at())
	taken.append(Rect2(me - Vector2(14, 14), Vector2(28, 28)))
	taken.append_array(blocks)
	for it: Dictionary in list:
		var p := to_px(it["at"])
		var ring := float(it["ring"]) / mpp()
		if not frame.grow(ring + 20.0).has_point(p):
			continue
		if it["icon"] == "":
			shown.append({"it": it, "p": p})
			continue
		var box := Rect2(p - Vector2(9, 9), Vector2(18, 18))
		# Nhiệm vụ ở đúng cảng: treo dấu lên phía trên dấu cảng.
		if it["k"] == "nhiem_vu":
			for up: float in [0.0, 21.0, 42.0]:
				if not _hits(Rect2(box.position - Vector2(0, up), box.size), taken):
					p.y -= up
					break
			box = Rect2(p - Vector2(9, 9), Vector2(18, 18))
		elif it["prio"] < 80 and _hits(box.grow(-3.0), taken) and it["id"] != picked:
			continue
		taken.append(box)
		shown.append({"it": it, "p": p})
	for s: Dictionary in shown:
		_place_text(s, taken, frame)
	_big_names = []
	for t: Dictionary in texts:
		if int(t["fs"]) >= 18:
			_big_names.append(t["rect"])


static func _hits(r: Rect2, taken: Array[Rect2]) -> bool:
	for t: Rect2 in taken:
		if t.intersects(r):
			return true
	return false


func _place_text(s: Dictionary, taken: Array[Rect2], frame: Rect2) -> void:
	var it: Dictionary = s["it"]
	if (zoom < float(it["lz"]) and it["id"] != picked) or it.get("mute", false):
		return
	var f := font(it["font"])
	var fs := int(it["fs"])
	var w := f.get_string_size(it["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6.0
	var h := fs * 1.12
	var p: Vector2 = s["p"]
	var spots: Array[Vector2] = []
	if it["icon"] == "":
		for dy: float in [0.0, 1.0, -1.0, 2.0, -2.0]:
			spots.append(Vector2(-w * 0.5, -h * 0.5 + dy * h * 1.1))
	else:
		# Có vòng khoanh thì chữ nằm hẳn ngoài vòng.
		var r := maxf(12.0, float(it["ring"]) / mpp() + 4.0) if float(it["ring"]) / mpp() < 90.0 else 12.0
		spots.append_array([Vector2(r, -h * 0.5), Vector2(-r - w, -h * 0.5), Vector2(-w * 0.5, r - 1.0), Vector2(-w * 0.5, -r - h + 1.0),
			Vector2(r - 3.0, r - 6.0), Vector2(-r - w + 3.0, r - 6.0), Vector2(r - 3.0, -r - h + 6.0), Vector2(-r - w + 3.0, -r - h + 6.0),
			Vector2(-w * 0.5, 22.0), Vector2(-w * 0.5, -24.0 - h), Vector2(24.0, -h * 0.5), Vector2(-24.0 - w, -h * 0.5)])
	for o: Vector2 in spots:
		var rect := Rect2(p + o, Vector2(w, h))
		if frame.encloses(rect) and not _hits(rect, taken):
			taken.append(rect)
			texts.append({"rect": rect, "text": it["name"], "p": rect.position + Vector2(3.0, fs * 0.86), "fs": fs, "font": f, "col": it["col"]})
			return


# ================= Vẽ =================

func _build_sheets() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ml: Mainland = world.get("mainland")
	if ml != null:
		# Bờ lục địa kéo quá mép hải đồ, khỏi lộ chỗ cắt ở góc.
		var coast := PackedVector2Array()
		for i0 in range(-34000, 34001, 80):
			coast.append(Mainland.SW * ml.coast_u(i0) + Mainland.ALONG * i0)
		coast.append(Mainland.SW * 60000.0 + Mainland.ALONG * 34000.0)
		coast.append(Mainland.SW * 60000.0 + Mainland.ALONG * -34000.0)
		_sheets.append([coast, _sheet(coast), null])
	for isl: Island in world.get("islands"):
		if isl.outline.size() >= 3:
			_sheets.append([isl.outline, _sheet(isl.outline), isl])
		var n := clampi(int(isl.bound / 60.0), 3, 14)
		for i in n * n:
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * isl.rim(a) * 0.8
			var q := Vector2(isl.position.x + cos(a) * d, isl.position.z + sin(a) * d)
			_hill(q, isl.height_at(q.x, q.y), 34.0)
	if ml != null:
		for i2 in 420:
			var q2 := Mainland.SW * rng.randf_range(8600.0, 13500.0) + Mainland.ALONG * rng.randf_range(-13000.0, 13000.0)
			_hill(q2, ml.height(q2.x, q2.y), 60.0)
	_hills.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var keep: Array = []
	for hl: Array in _hills:
		var near := false
		for k: Array in keep:
			if (k[0] as Vector2).distance_to(hl[0]) < 130.0 + float(hl[1]) * 1.7:
				near = true
				break
		if not near:
			keep.append(hl)
	keep.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).y < (b[0] as Vector2).y)
	_hills = keep


func _hill(q: Vector2, h: float, least: float) -> void:
	if h > least:
		_hills.append([q, h])


static func _sheet(pts: PackedVector2Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	var idx := Geometry2D.triangulate_polygon(pts)
	if idx.is_empty():
		return m
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _draw_land() -> void:
	var ci := _land
	ci.draw_rect(Rect2(Vector2.ZERO, size), SEA)
	var xf := _xf()
	var k := 1.0 / mpp()
	_rhumbs(ci, xf)
	if ChartItems.on("lanh_hai"):
		for isl0: Island in world.get("islands"):
			var nid: String = Nations.PORT_NATION.get(str(isl0.def["id"]), "")
			if nid != "":
				var nc: Color = Nations.LIST[nid]["map"]
				var at := xf * Vector2(isl0.position.x, isl0.position.z)
				ci.draw_circle(at, Nations.zone_r(isl0) * k, Color(nc, 0.10))
				ChartIcons.dashed_ring(ci, at, Nations.zone_r(isl0) * k, Color(nc.darkened(0.25), 0.7), 1.5)
	var lines: Array = []
	for sh: Array in _sheets:
		var line: PackedVector2Array = xf * (sh[0] as PackedVector2Array)
		line.append(line[0])
		lines.append(line)
		if _is_reef(sh[2]):
			continue
		# Biển sẫm dần vào bờ như nét khắc.
		ci.draw_polyline(line, Color(SEA_DEEP, 0.55), 15.0)
		ci.draw_polyline(line, Color(SEA_DEEP.darkened(0.12), 0.6), 8.0)
	for i in _sheets.size():
		var isl: Island = _sheets[i][2]
		if _is_reef(isl):
			_reef(ci, isl, xf, k)
			continue
		var col := LAND_IN
		if not Game.discovered.has("dat_lien" if isl == null else str(isl.def["id"])):
			col = LAND_OUT
		elif isl != null and isl.biome in ["snow", "ice"]:
			col = LAND_ICE
		ci.draw_mesh(_sheets[i][1], null, xf, col)
		if isl is BigIsle and (isl as BigIsle).theme == "atoll":
			_lagoon(ci, isl, xf, k)
		ci.draw_polyline(lines[i], ChartIcons.INK, clampf(1.0 + zoom * 0.10, 1.1, 2.2), true)
	if ChartItems.on("lang"):
		_roads(ci, xf)
	if zoom >= 1.7:
		_draw_hills(ci, xf, k)


static func _is_reef(isl: Island) -> bool:
	return isl != null and str(isl.def.get("kind", "")) == "reef"


## Rạn đá: vòng chấm và mấy dấu cộng, ký hiệu chỗ nguy hiểm trên hải đồ.
func _reef(ci: CanvasItem, isl: Island, xf: Transform2D, k: float) -> void:
	var at := xf * Vector2(isl.position.x, isl.position.z)
	var r := maxf(isl.bound * k, 9.0)
	ci.draw_circle(at, r, Color(SEA_DEEP, 0.55), true, -1.0, true)
	ChartIcons.dashed_ring(ci, at, r, Color(ChartIcons.INK, 0.7), 1.3)
	var arm := clampf(r * 0.16, 2.6, 7.0)
	for i in 6:
		var q := at + (Vector2.ZERO if i == 0 else Vector2.from_angle(TAU * i / 5.0 + isl.position.x) * r * 0.56)
		ci.draw_line(q - Vector2(arm, 0), q + Vector2(arm, 0), ChartIcons.INK, 1.3, true)
		ci.draw_line(q - Vector2(0, arm), q + Vector2(0, arm), ChartIcons.INK, 1.3, true)


## Lưới đường gió: từ ba hoa gió toả ra mười sáu hướng, nét rất nhạt.
func _rhumbs(ci: CanvasItem, xf: Transform2D) -> void:
	for c: Vector2 in [Vector2(-2600, -2400), Vector2(9800, 5200), Vector2(6400, -9000)]:
		var at := xf * c
		for i in 16:
			var d := Vector2.from_angle(TAU * i / 16.0)
			ci.draw_line(at, at + d * 9000.0, Color(ChartIcons.INK, 0.10 if i % 4 == 0 else 0.055), 1.0)


func _lagoon(ci: CanvasItem, isl: BigIsle, xf: Transform2D, k: float) -> void:
	var o := Vector2(isl.position.x, isl.position.z)
	var pts := PackedVector2Array()
	for i in 72:
		var dir := Vector2.from_angle(TAU * i / 72.0)
		pts.append(xf * (o + dir * maxf(isl.coast_r(dir) - isl._ring_w(TAU * i / 72.0), 20.0)))
	ci.draw_colored_polygon(pts, SEA.lightened(0.16))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(ChartIcons.INK, 0.7), 1.2, true)
	for pa: float in isl._passes:
		var d2 := Vector2.from_angle(pa)
		var cr := isl.coast_r(d2)
		ci.draw_line(xf * (o + d2 * (cr - isl._ring_w(pa) - 10.0)), xf * (o + d2 * (cr + 30.0)), SEA, maxf(120.0 * k, 2.0))


func _roads(ci: CanvasItem, xf: Transform2D) -> void:
	var ml: Mainland = world.get("mainland")
	if ml != null and zoom >= 1.6 and Game.discovered.has("dat_lien"):
		for pts: PackedVector2Array in ml.roads:
			var line := PackedVector2Array()
			for i in range(0, pts.size(), 4):
				line.append(xf * pts[i])
			line.append(xf * pts[pts.size() - 1])
			if line.size() >= 2:
				ci.draw_polyline(line, Color(ROAD, 0.85), clampf(zoom * 0.35, 1.0, 2.4), true)
	if zoom < 3.0:
		return
	for isl: Island in world.get("islands"):
		if isl is BigIsle and Game.discovered.has(str(isl.def["id"])):
			var o := Vector2(isl.position.x, isl.position.z)
			for sg: Array in (isl as BigIsle).trails:
				ci.draw_dashed_line(xf * (o + (sg[0] as Vector2)), xf * (o + (sg[1] as Vector2)), Color(ROAD, 0.75), 1.3, 5.0, true, true)


## Đồi núi vẽ kiểu bản đồ khắc: một đỉnh tròn lưng, một vai thấp, vài nét gạch bên sườn đông. Mỗi ngọn mỗi dáng.
func _draw_hills(ci: CanvasItem, xf: Transform2D, k: float) -> void:
	var frame := Rect2(Vector2.ZERO, size).grow(20.0)
	var ink := Color(ChartIcons.INK, 0.55)
	for hl: Array in _hills:
		var p := xf * (hl[0] as Vector2)
		var h := clampf(float(hl[1]) * k * 1.3, 0.0, 21.0)
		if h < 4.5 or not frame.has_point(p) or _hits(Rect2(p - Vector2(h * 1.3, h * 0.8), Vector2(h * 2.6, h * 1.5)), _big_names):
			continue
		var v := fposmod((hl[0] as Vector2).x * 0.0137 + (hl[0] as Vector2).y * 0.0091, 1.0)
		var w := h * (1.05 + v * 0.45)
		var lean := (v - 0.5) * 0.5
		var line := PackedVector2Array()
		for i in 17:
			var u := i / 8.0 - 1.0
			var y := exp(-pow((u - lean) / 0.40, 2.0)) + 0.42 * exp(-pow((u - lean - (0.62 if v > 0.5 else -0.62)) / 0.26, 2.0))
			line.append(p + Vector2(u * w, h * (0.35 - y * (1.0 - u * u * u * u))))
		var fill := line.duplicate()
		ci.draw_colored_polygon(fill, Color("#dcc48f"))
		ci.draw_polyline(line, ink, 1.2, true)
		var n := 3 if h < 12.0 else 5
		for i2 in n:
			var a := line[9 + i2 + int(round(lean * 6.0))]
			var foot := p.y + h * 0.35
			ci.draw_line(a + Vector2(0.6, 1.6), Vector2(a.x + h * 0.10, lerpf(a.y, foot, 0.62)), Color(ink, 0.36), 1.0, true)


func _draw_marks() -> void:
	var ci := _marks
	# Đường người lái đang đi.
	var goal: Variant = world.get("course_goal")
	var ship: Ship = world.get("player_ship")
	if goal != null:
		if is_instance_valid(ship):
			var prev := to_px(Vector2(ship.global_position.x, ship.global_position.z))
			for wp: Vector3 in (world.get("course_path") if not (world.get("course_path") as Array).is_empty() else [goal]):
				var nx := to_px(Vector2(wp.x, wp.z))
				ci.draw_dashed_line(prev, nx, ChartIcons.PAPER, 4.5, 9.0, true, true)
				ci.draw_dashed_line(prev, nx, ChartIcons.RED, 2.2, 9.0, true, true)
				prev = nx
		var g := to_px(Vector2((goal as Vector3).x, (goal as Vector3).z))
		ci.draw_circle(g, 9.0, Color(ChartIcons.PAPER, 0.9), true, -1.0, true)
		ci.draw_arc(g, 9.0, 0, TAU, 24, ChartIcons.RED, 2.2, true)
		ci.draw_circle(g, 3.0, ChartIcons.RED, true, -1.0, true)
	for cl: Dictionary in Burglary.clues():
		var h0 := to_px(Vector2((cl["pos"] as Vector3).x, (cl["pos"] as Vector3).z))
		ci.draw_circle(h0, 7.0, Color(ChartIcons.PAPER, 0.9), true, -1.0, true)
		ci.draw_colored_polygon(PackedVector2Array([h0 + Vector2(-5, 0), h0 + Vector2(0, -5), h0 + Vector2(5, 0), h0 + Vector2(3, 4), h0 + Vector2(-3, 4)]), Color(0.15, 0.42, 0.18))
	for i in range(shown.size() - 1, -1, -1):
		var it: Dictionary = shown[i]["it"]
		var p: Vector2 = shown[i]["p"]
		var ring := float(it["ring"]) / mpp()
		if ring > 0.0:
			ring = maxf(ring, 11.0)
			ci.draw_circle(to_px(it["at"]), ring, Color(it["ink"], 0.10), true, -1.0, true)
			ChartIcons.dashed_ring(ci, to_px(it["at"]), ring, it["ink"], 2.0)
		if it["icon"] == "":
			continue
		var hot: bool = it["id"] == picked or it["id"] == hover.get("id", "")
		var s := 1.3 if hot else 1.0
		if hot:
			ci.draw_circle(p, 16.0, Color(ChartIcons.PAPER, 0.75), true, -1.0, true)
		if it["icon"] == "vong":
			# Mới nghe tin: dấu hỏi giữa vùng khoanh.
			var f := font("bold")
			var w := f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			ci.draw_string_outline(f, p + Vector2(-w * 0.5, 7), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, ChartIcons.PAPER)
			ci.draw_string(f, p + Vector2(-w * 0.5, 7), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, it["ink"])
		else:
			ChartIcons.draw(ci, it["icon"], p, s, it["ink"], it["fill"])
		if it.get("done", false):
			ChartIcons.draw(ci, "xong", p + Vector2(9, 8), 0.8, ChartIcons.TEAL)
	_draw_me(ci, ship)
	for t: Dictionary in texts:
		ci.draw_string_outline(t["font"], t["p"], t["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, t["fs"], 6, Color(ChartIcons.PAPER, 0.92))
	for t2: Dictionary in texts:
		ci.draw_string(t2["font"], t2["p"], t2["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, t2["fs"], t2["col"])


func _draw_me(ci: CanvasItem, ship: Ship) -> void:
	if is_instance_valid(ship):
		var f := ship.forward()
		ChartIcons.vessel(ci, to_px(Vector2(ship.global_position.x, ship.global_position.z)), Vector2(f.x, f.z).normalized())
	if not bool(world.call("player_at_sea")):
		var p := to_px(ship_at())
		ci.draw_circle(p, 6.5, ChartIcons.PAPER, true, -1.0, true)
		ci.draw_circle(p, 4.6, ChartIcons.RED, true, -1.0, true)
		ci.draw_arc(p, 6.5, 0, TAU, 20, ChartIcons.INK, 1.4, true)
