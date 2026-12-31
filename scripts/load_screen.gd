class_name LoadScreen
extends CanvasLayer
## Màn nạp (AT4.1): hải đồ thật của game. Con tàu chạy theo hải trình, viền chia độ ở đáy đầy dần theo phần thế giới đã
## dựng xong, đảo nào dựng xong thì hiện lên hải đồ.
##
## Dựng thế giới chiếm hẳn luồng chính (World._ready) nên _process và _draw không chạy trong lúc đó: mọi thứ ở đây vẽ thẳng
## bằng RenderingServer rồi tự đẩy khung ra màn hình (force_draw), gọi từ at() / tick() rải trong các bước dựng.

const FRAME_US := 40000          # vẽ nhiều nhất 25 khung một giây, khỏi chiếm giờ của việc dựng
const MPP := 27.0                # mét mỗi điểm ảnh (khung logic 1600x900)
const CENTER := Vector2(5200.0, -900.0)
const EDGE := 30.0
const INK := Color("#2b2118")
const SEA := Color("#b9c4ad")
const DEEP := Color("#1d4652")
const LAND := Color("#e3cb92")
const ICE := Color("#f1efe6")
const TRACK := Color("#8f2f22")
## Hải trình qua vùng nước trống (toạ độ thế giới XZ).
const ROUTE := [Vector2(-3900, 2950), Vector2(-1200, 3050), Vector2(2600, 2550), Vector2(6100, 2550), Vector2(8000, -100), Vector2(11500, -350),
	Vector2(12400, -4600), Vector2(15000, -6100), Vector2(18600, -2600), Vector2(21800, -1500)]
const TIPS := [
	"Xuôi gió tàu chạy nhanh hơn hẳn; tàu càng to càng ăn gió.",
	"Đạn dây xích xé buồm: tàu địch chậm lại thì đuổi hay chạy đều dễ.",
	"Bẻ khoá êm hơn phá cửa. Lính đứng gần thì cả hai đều bị ngăn.",
	"Thắng áp mạn rồi còn một phút để sang lục đồ trước khi tàu địch nổ.",
	"Giao lái cho thuyền phó thì dặn trước: đánh trên đường đi, hay né từ xa.",
	"Đạn súng cầm tay mua ở cảng, tab Vũ khí. Mỗi súng có ba loại đạn.",
	"Cá nhà táng lặn xuống là sắp húc: bẻ lái ngay, đừng đợi nó nổi lên.",
	"Thoát game ở đâu cũng được: lần sau bạn vào lại ở cảng gần đó nhất.",
]

static var me: LoadScreen

var _root: Control
var _rid := {}                   # tên lớp -> RID canvas item
var _size := Vector2(1600, 900)
var _path: Curve2D
var _shown := 0.0                # phần đang vẽ
var _from := 0.0                 # đầu và cuối chặng đang làm, thời gian ước tính của chặng
var _to := 0.0
var _span := 1.0
var _step_us := 0
var _last := 0
var _t := 0.0
var _text := ""
var _tip := ""
var _inked: Array = []           # [đường bờ, màu, lúc hiện]
var _done := -1                  # số khung đã qua từ lúc dựng xong
var _shots: Array = []
var _log: Array = []
var _frames := 0
var _worst := 0


static func start(tree: SceneTree) -> void:
	if me != null:
		return
	me = LoadScreen.new()
	me.layer = 100
	me.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(me)


## Sang chặng mới: phần đã xong là `from`, chặng này kết thúc ở `to`, thường mất `ms`.
static func at(from: float, to: float, ms: float, text: String) -> void:
	if me != null:
		me._at(from, to, ms, text)


## Gọi giữa một việc dài: tới lúc thì vẽ một khung.
static func tick() -> void:
	if me != null and me._done < 0 and Time.get_ticks_usec() - me._last >= FRAME_US:
		me._frame()


## Một đảo vừa dựng xong.
static func ink(outline: PackedVector2Array, ice := false) -> void:
	if me != null and outline.size() >= 3:
		# Rạn đá ngầm: đường bờ lởm chởm quanh vài mỏm, vẽ thành dấu đá ngầm như hải đồ.
		var area := 0.0
		var rim := 0.0
		for i in outline.size():
			var b := outline[(i + 1) % outline.size()]
			area += outline[i].cross(b) * 0.5
			rim += outline[i].distance_to(b)
		me._inked.append([outline, ICE if ice else LAND, me._t, [], absf(area) * 12.0 < rim * rim * 0.25])


static func finish() -> void:
	if me != null:
		me._finish()


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_size = get_viewport().get_visible_rect().size
	_tip = tr(TIPS[randi() % TIPS.size()])
	_path = Curve2D.new()
	for i in ROUTE.size():
		var a: Vector2 = ROUTE[maxi(i - 1, 0)]
		var b: Vector2 = ROUTE[mini(i + 1, ROUTE.size() - 1)]
		var h := (_px(b) - _px(a)) / 6.0
		_path.add_point(_px(ROUTE[i]), -h, h)
	for k: String in ["sheet", "land", "live"]:
		_rid[k] = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(_rid[k], _root.get_canvas_item())
	_draw_sheet()
	_last = Time.get_ticks_usec()
	_step_us = _last
	_draw_live()


func _exit_tree() -> void:
	for k: String in _rid:
		RenderingServer.free_rid(_rid[k])
	if me == self:
		me = null


func _px(w: Vector2) -> Vector2:
	return _size * 0.5 + (w - CENTER) / MPP


func _at(from: float, to: float, ms: float, text: String) -> void:
	var now := Time.get_ticks_usec()
	_log.append([_text, (now - _step_us) / 1000])
	_step_us = now
	_from = maxf(from, _from)
	_to = to
	_span = maxf(ms, 1.0) * 1000.0
	_text = text
	_frame()


func _frame() -> void:
	var now := Time.get_ticks_usec()
	var dt := minf((now - _last) / 1e6, 0.25)
	_frames += 1
	_worst = maxi(_worst, now - _last)
	_last = now
	_t += dt
	# Trong một chặng: chạy theo giờ ước tính, lố giờ thì chậm dần lại chứ không đứng hẳn và không vượt cuối chặng.
	var u := (now - _step_us) / _span
	var goal := lerpf(_from, _to, u * 0.8 if u < 1.0 else 1.0 - 0.2 / u)
	_shown = maxf(_shown, lerpf(_shown, goal, 1.0 - exp(-7.0 * dt)))
	_draw_live()
	DisplayServer.force_process_and_drop_events()      # luồng chính bận lâu: vẫn trả lời hệ điều hành, khỏi hiện con trỏ quay
	RenderingServer.force_draw(true, dt)
	_shoot()


func _finish() -> void:
	_at(1.0, 1.0, 1.0, tr("Nhổ neo"))
	_shown = 1.0
	_draw_live()
	_done = 0
	get_viewport().disable_3d = false
	if OS.get_environment("GM_LOADING") != "":
		for r: Array in _log:
			print("NAP ", r[1], " ms  ", r[0])   # no-tr
		print("NAP khung ", _frames, " trong ", snappedf(_t, 0.1), " s, lau nhat ", _worst / 1000, " ms")   # no-tr


func _process(delta: float) -> void:
	_t += delta
	if _done < 0:
		_draw_live()
		return
	# Mấy khung đầu máy còn dựng shader nên khựng: giữ hải đồ thêm chút rồi mới mờ đi.
	_done += 1
	_draw_live()
	if _done > 8:
		_root.modulate.a -= minf(delta, 0.05) / 0.7
		if _root.modulate.a <= 0.0:
			if OS.get_environment("GM_LOADING") != "" and OS.get_environment("GM_SHOT") != "":
				get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT").replace(".png", "_vao.png"))
				get_tree().quit()
			queue_free()


# ---------- Vẽ ----------

func _poly(layer: String, pts: PackedVector2Array, col: Color) -> void:
	RenderingServer.canvas_item_add_polygon(_rid[layer], pts, PackedColorArray([col]))


func _line(layer: String, pts: PackedVector2Array, col: Color, w: float) -> void:
	RenderingServer.canvas_item_add_polyline(_rid[layer], pts, PackedColorArray([col]), w, true)


func _rect(layer: String, r: Rect2, col: Color) -> void:
	RenderingServer.canvas_item_add_rect(_rid[layer], r, col)


## Giấy, đường gió, khung chia độ.
func _draw_sheet() -> void:
	_rect("sheet", Rect2(Vector2.ZERO, _size), LAND.lightened(0.25))
	var inner := Rect2(EDGE, EDGE, _size.x - EDGE * 2.0, _size.y - EDGE * 2.0 - 34.0)
	_rect("sheet", inner, SEA)
	# Đường gió: 16 hướng toả từ một tâm, như hải đồ portolan.
	var hub := _px(Vector2(9500.0, 6200.0))
	RenderingServer.canvas_item_set_clip(_rid["sheet"], false)
	for i in 16:
		var d := Vector2.from_angle(TAU * i / 16.0)
		var far := 1e9
		for e: Array in [[inner.position.x, 0], [inner.end.x, 0], [inner.position.y, 1], [inner.end.y, 1]]:
			var k: int = e[1]
			if absf(d[k]) > 0.001:
				var t := (float(e[0]) - hub[k]) / d[k]
				if t > 0.0:
					far = minf(far, t)
		_line("sheet", PackedVector2Array([hub, hub + d * far]), Color(INK, 0.16 if i % 2 == 0 else 0.09), 1.0)
	# Khung chia độ: ba cạnh mảnh, cạnh đáy là thanh tiến độ (vẽ ở lớp live).
	for side: Array in [[Vector2(EDGE, EDGE - 7.0), Vector2(1, 0), inner.size.x], [Vector2(EDGE - 7.0, EDGE), Vector2(0, 1), inner.size.y], [Vector2(inner.end.x, EDGE), Vector2(0, 1), inner.size.y]]:
		var n := roundi(float(side[2]) / 38.0)
		for i2 in n:
			var p: Vector2 = side[0] + side[1] * (float(side[2]) * i2 / n)
			var s: Vector2 = side[1] * (float(side[2]) / n) + Vector2(side[1].y, side[1].x) * 7.0
			if i2 % 2 == 0:
				_rect("sheet", Rect2(p, s), Color(INK, 0.78))
	_line("sheet", PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y), inner.position]), Color(INK, 0.8), 1.2)


func _draw_land() -> void:
	RenderingServer.canvas_item_clear(_rid["land"])
	var inner := PackedVector2Array([Vector2(EDGE + 1.0, EDGE + 1.0), Vector2(_size.x - EDGE - 1.0, EDGE + 1.0), Vector2(_size.x - EDGE - 1.0, _size.y - EDGE - 35.0), Vector2(EDGE + 1.0, _size.y - EDGE - 35.0)])
	for r: Array in _inked:
		if bool(r[4]):
			var mid := Vector2.ZERO
			for q0: Vector2 in r[0]:
				mid += _px(q0) / float((r[0] as PackedVector2Array).size())
			for o: Vector2 in [Vector2(-7, -3), Vector2(3, -7), Vector2(7, 4), Vector2(-3, 6)]:
				for d: Vector2 in [Vector2(3, 0), Vector2(0, 3)]:
					_line("land", PackedVector2Array([mid + o - d, mid + o + d]), Color(INK, 0.8), 1.4)
			continue
		if (r[3] as Array).is_empty():
			var pts := PackedVector2Array()
			for q: Vector2 in r[0]:
				pts.append(_px(q))
			r[3] = Geometry2D.intersect_polygons(pts, inner)
		var k := clampf((_t - float(r[2])) / 0.5, 0.0, 1.0)
		for part: PackedVector2Array in r[3]:
			var ring := part.duplicate()
			ring.append(part[0])
			_line("land", ring, Color(INK, 0.13 * k), 11.0 - 5.0 * k)      # mực loang ra lúc vừa vẽ
			_poly("land", part, Color(r[1], k))
			_line("land", ring, Color(INK, 0.85 * k), 1.5)


func _draw_live() -> void:
	_draw_land()
	RenderingServer.canvas_item_clear(_rid["live"])
	var len := _path.get_baked_length()
	var at := len * lerpf(0.05, 0.93, _shown)
	# Đường sắp đi: nét đứt mờ; đường đã đi: mực đỏ.
	var d := at + 30.0
	while d < len:
		_line("live", PackedVector2Array([_path.sample_baked(d), _path.sample_baked(minf(d + 8.0, len))]), Color(INK, 0.42), 1.6)
		d += 17.0
	var run := PackedVector2Array()
	d = 0.0
	while d < at - 26.0:
		run.append(_path.sample_baked(d))
		d += 9.0
	if run.size() > 1:
		_line("live", run, TRACK, 2.4)
	_ship(_path.sample_baked(at))
	_bar()


## Con tàu nhìn ngang, nhấp nhô theo sóng, buồm phập phồng, vệt nước chạy về sau.
func _ship(at: Vector2) -> void:
	var bob := sin(_t * 3.1) * 2.2
	var xf := Transform2D(sin(_t * 2.3 + 0.6) * 0.055, at + Vector2(0, bob))
	var puff := 1.0 + 0.13 * sin(_t * 4.3)
	var put := func(pts: Array, col: Color, line := 0.0) -> void:
		var out := PackedVector2Array()
		for p: Vector2 in pts:
			out.append(xf * p)
		if line > 0.0:
			_line("live", out, col, line)
		else:
			_poly("live", out, col)
	for i in 5:
		var u := fmod(_t * 0.9 + i / 5.0, 1.0)
		var x := -22.0 - 46.0 * u
		_line("live", PackedVector2Array([at + Vector2(x, 11.0 + sin(_t * 3.0 + i) * 1.2), at + Vector2(x - 9.0 * (1.0 - u * 0.5), 11.0)]), Color(DEEP, 0.75 * (1.0 - u)), 2.0)
	put.call([Vector2(-7, 5), Vector2(-7, -34)], INK, 1.8)
	put.call([Vector2(9, 5), Vector2(9, -31)], INK, 1.8)
	put.call([Vector2(22, 2), Vector2(36, -8)], INK, 1.6)
	for s: Array in [[-7.0, -31.0, 9.0, 8.0], [-7.0, -20.0, 17.0, 11.0], [9.0, -28.0, 9.0, 7.0], [9.0, -18.0, 15.0, 10.0]]:
		var bx := float(s[0])
		var y := float(s[1])
		var h := float(s[2])
		var w := float(s[3]) * puff
		var sail: Array = [Vector2(bx - 3.0, y)]
		for j in 7:
			var v := j / 6.0
			sail.append(Vector2(bx - 1.0 + sin(PI * (0.15 + 0.75 * v)) * w, y + h * v))
		sail.append(Vector2(bx - 3.5, y + h))
		put.call(sail, Color("#f3ecd8"))
		sail.append(sail[0])
		put.call(sail, INK, 1.2)
	put.call([Vector2(10, -27), Vector2(34, -7), Vector2(13, -5)], Color("#f3ecd8"))
	put.call([Vector2(10, -27), Vector2(34, -7), Vector2(13, -5), Vector2(10, -27)], INK, 1.1)
	put.call([Vector2(-24, -4), Vector2(-15, -3), Vector2(-13, 1), Vector2(14, 1), Vector2(27, -2), Vector2(20, 9), Vector2(13, 12), Vector2(-17, 12), Vector2(-22, 7)], INK)
	put.call([Vector2(-21, 4), Vector2(23, 4)], Color(LAND, 0.9), 1.6)
	var f := sin(_t * 7.0) * 1.6
	put.call([Vector2(-7, -35), Vector2(-20, -38 + f), Vector2(-7, -41)], TRACK)


## Cạnh đáy của khung: thước chia độ đầy dần.
func _bar() -> void:
	var y := _size.y - EDGE - 34.0
	var w := _size.x - EDGE * 2.0
	var n := 40
	_rect("live", Rect2(EDGE, y, w, 12.0), LAND.lightened(0.45))
	for i in n:
		if i % 2 == 0:
			_rect("live", Rect2(EDGE + w * i / n, y, w / n, 6.0), Color(INK, 0.35))
		else:
			_rect("live", Rect2(EDGE + w * i / n, y + 6.0, w / n, 6.0), Color(INK, 0.35))
	var full := w * _shown
	_rect("live", Rect2(EDGE, y, full, 12.0), DEEP)
	# Gợn sáng chạy dọc phần đã đầy.
	var u := fmod(_t * 0.55, 1.0) * (w * 0.5 + 180.0) + maxf(full - w * 0.5, 0.0) - 90.0
	for j in 18:
		var x := u + j * 5.0
		if x > 0.0 and x < full - 5.0:
			_rect("live", Rect2(EDGE + x, y, 5.0, 12.0), Color(1, 1, 1, 0.20 * sin(PI * j / 17.0)))
	_line("live", PackedVector2Array([Vector2(EDGE, y), Vector2(EDGE + w, y), Vector2(EDGE + w, y + 12.0), Vector2(EDGE, y + 12.0), Vector2(EDGE, y)]), INK, 1.2)
	var body := UIStyle.font("medium")
	var base := _size.y - 17.0
	body.draw_string(_rid["live"], Vector2(EDGE, base), _text, HORIZONTAL_ALIGNMENT_LEFT, 460.0, 18, INK)
	body.draw_string(_rid["live"], Vector2(EDGE + 470.0, base), _tip, HORIZONTAL_ALIGNMENT_RIGHT, w - 470.0 - 74.0, 18, Color(INK, 0.78))
	UIStyle.font("bold").draw_string(_rid["live"], Vector2(EDGE + w - 60.0, base), "%d%%" % floori(_shown * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 60.0, 20, INK)


## Kịch bản chụp ảnh (GM_LOADING=1 + GM_SHOT): vài mốc trong lúc nạp.
func _shoot() -> void:
	if OS.get_environment("GM_LOADING") == "" or OS.get_environment("GM_SHOT") == "":
		return
	for m: float in [0.12, 0.5, 0.88]:
		if _shown >= m and not _shots.has(m):
			_shots.append(m)
			get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT").replace(".png", "_nap%d.png" % int(m * 100.0)))
