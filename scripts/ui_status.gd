extends Control
## Góc dưới trái: bảng tàu (đang cầm lái) hoặc bảng thuyền trưởng (đi bộ), vẽ tay cho gọn.
## HUD đổ dữ liệu vào `d`; chỉ vẽ phần có ý nghĩa lúc này.

const W := 344.0
const PAD := 14.0

var mode := "sea"      # "sea" | "foot"
var d := {}
var _sig := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, 60)


func put(m: String, data: Dictionary) -> void:
	var s := m + var_to_str(data)
	if s == _sig:
		return
	_sig = s
	mode = m
	d = data
	var h := _paint(false)
	if absf(h - custom_minimum_size.y) > 0.5:
		custom_minimum_size = Vector2(W, h)
		size = Vector2(W, h)
	queue_redraw()


func _draw() -> void:
	if not d.is_empty():
		draw_style_box(UIStyle.box(UIStyle.INK_SOFT, UIStyle.LINE, 1, 0.0, 6), Rect2(Vector2.ZERO, size))
		_paint(true)


func _txt(go: bool, at: Vector2, text: String, size_ := UIStyle.T_SMALL, col := UIStyle.BONE, role := "body", w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if go:
		draw_string(UIStyle.font(role), at, text, align, w, size_, col)


## Đoạn chữ tự xuống dòng; trả về y mới.
func _para(go: bool, y: float, text: String, col: Color, size_ := UIStyle.T_SMALL) -> float:
	var f := UIStyle.font("body")
	var inner := W - PAD * 2.0
	var h := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, inner, size_).y
	if go:
		draw_multiline_string(f, Vector2(PAD, y + f.get_ascent(size_)), text, HORIZONTAL_ALIGNMENT_LEFT, inner, size_, -1, col)
	return y + h + 2.0


func _paint(go: bool) -> float:
	return _sea(go) if mode == "sea" else _foot(go)


func _sea(go: bool) -> float:
	var inner := W - PAD * 2.0
	var y := 10.0
	_txt(go, Vector2(PAD, y + 18), str(d.name), 19, UIStyle.BONE, "title")
	_txt(go, Vector2(PAD, y + 18), str(d.hp_text), 16, UIStyle.MUTED, "medium", inner, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 26.0
	var frac: float = d.hp
	if go:
		UIStyle.draw_gauge(self, Rect2(PAD, y, inner, 7), frac, UIStyle.GREEN if frac > 0.6 else (UIStyle.BRASS if frac > 0.3 else UIStyle.RED))
	y += 18.0
	# Buồm: ba nấc + tốc độ lớn bên phải.
	_txt(go, Vector2(PAD, y + 15), str(d.sail_label), UIStyle.T_SMALL, UIStyle.MUTED, "medium")
	if go:
		for i in 3:
			var x := PAD + 56.0 + i * 24.0
			var tri := PackedVector2Array([Vector2(x, y + 18), Vector2(x + 18, y + 18), Vector2(x + 18, y + 2)])
			if i < int(d.sail) + 1:
				draw_colored_polygon(tri, UIStyle.MUTED if i == 0 else UIStyle.BONE)
			else:
				draw_polyline(tri + PackedVector2Array([tri[0]]), Color(UIStyle.MUTED, 0.6), 1.0, true)
			if i == int(d.target) and int(d.target) != int(d.sail):
				draw_line(Vector2(x, y + 22), Vector2(x + 18, y + 22), UIStyle.BRASS, 2.0)
	_txt(go, Vector2(PAD, y + 20), str(d.speed), 28, UIStyle.BONE, "bold", inner - 50.0, HORIZONTAL_ALIGNMENT_RIGHT)
	_txt(go, Vector2(PAD, y + 20), str(d.unit), 14, UIStyle.MUTED, "body", inner, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 25.0
	if str(d.sail_state) != "":
		_txt(go, Vector2(PAD, y + 14), str(d.sail_state), UIStyle.T_SMALL, d.sail_col, "body", inner)
		y += 22.0
	# Vũ khí: mỗi ổ một ô có phím, trạng thái và thanh sẵn sàng.
	var guns: Array = d.guns       # [phím, tên, giá trị, tỉ lệ sẵn sàng]
	var cw := (inner - 6.0 * (guns.size() - 1)) / maxf(1.0, guns.size())
	for i in guns.size():
		var g: Array = guns[i]
		var x := PAD + i * (cw + 6.0)
		var ready: float = g[3]
		if go:
			draw_style_box(UIStyle.box(Color(0, 0, 0, 0.34), Color(UIStyle.BRASS, 0.55) if ready >= 1.0 else Color(UIStyle.MUTED, 0.2), 1, 0.0, 4), Rect2(x, y, cw, 46))
			UIStyle.draw_key(self, Vector2(x + 5, y + 5), str(g[0]), 13)
			draw_rect(Rect2(x + 5, y + 39, (cw - 10.0) * clampf(ready, 0.0, 1.0), 3), UIStyle.GREEN if ready >= 1.0 else UIStyle.BRASS)
		_txt(go, Vector2(x + 4, y + 19), str(g[2]), 16, UIStyle.BONE if ready >= 1.0 else UIStyle.BRASS, "bold", cw - 10.0, HORIZONTAL_ALIGNMENT_RIGHT)
		_txt(go, Vector2(x + 6, y + 35), str(g[1]), 14, UIStyle.MUTED, "body", cw - 10.0)
	if not guns.is_empty():
		y += 54.0
	for line: Array in d.lines:    # [chữ, màu]
		y = _para(go, y, str(line[0]), line[1])
	return y + 8.0


func _foot(go: bool) -> float:
	var inner := W - PAD * 2.0
	var y := 10.0
	if str(d.title) != "":
		_txt(go, Vector2(PAD, y + 18), str(d.title), 19, UIStyle.BONE, "title")
		_txt(go, Vector2(PAD, y + 18), str(d.hp_text), 16, UIStyle.MUTED, "medium", inner, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 26.0
	var frac: float = d.hp
	if go:
		UIStyle.draw_gauge(self, Rect2(PAD, y, inner, 10), frac, UIStyle.GREEN if frac > 0.5 else (UIStyle.BRASS if frac > 0.25 else UIStyle.RED))
	y += 16.0
	if float(d.stamina) < 0.999:
		if go:
			UIStyle.draw_gauge(self, Rect2(PAD, y, inner, 5), float(d.stamina), UIStyle.RED if bool(d.winded) else UIStyle.BLUE)
		y += 10.0
	y += 4.0
	for s: Array in ([["1", d.melee, 1.0], ["2", d.gun, d.reload]] if bool(d.weapons) else []):
		var ready: float = s[2]
		if go:
			UIStyle.draw_key(self, Vector2(PAD, y), str(s[0]), 13)
		_txt(go, Vector2(PAD + 32, y + 17), str(s[1]), 16, UIStyle.BONE, "medium", inner - 130.0)
		if str(s[0]) == "2":
			_txt(go, Vector2(PAD, y + 17), str(d.ready_text) if ready >= 1.0 else str(d.load_text), 14, UIStyle.GREEN if ready >= 1.0 else UIStyle.BRASS, "medium", inner, HORIZONTAL_ALIGNMENT_RIGHT)
			if go and ready < 1.0:
				draw_rect(Rect2(PAD + 32, y + 22, (inner - 32.0) * ready, 3), UIStyle.BRASS)
		y += 28.0
	for line: Array in d.lines:
		y = _para(go, y, str(line[0]), line[1])
	if float(d.breath) >= 0.0:
		_txt(go, Vector2(PAD, y + 14), str(d.breath_label), 14, UIStyle.BLUE, "medium")
		if go:
			UIStyle.draw_gauge(self, Rect2(PAD + 70, y + 5, inner - 70.0, 7), float(d.breath), UIStyle.BLUE if float(d.breath) > 0.25 else UIStyle.RED)
		y += 22.0
	return y + 8.0
