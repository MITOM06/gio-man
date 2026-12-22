extends Control
## Lời nhắc thao tác ở giữa đáy: "[F] Cập bến  ·  [V] …" vẽ thành ô phím + chữ, mỗi mục một cụm.

const MAX_W := 920.0
const SIZE := 18

var text := "":
	set(v):
		if v != text:
			text = v
			_build()
			queue_redraw()

var _rows: Array = []    # mỗi dòng: {w, parts: [[key?, chuỗi, bề rộng]]}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(MAX_W, 0)


## Tách "[F] Cập bến" thành các mảnh: phím và chữ.
static func parts_of(chunk: String) -> Array:
	var out: Array = []
	var rest := chunk
	while rest != "":
		var a := rest.find("[")
		var b := rest.find("]", a + 1) if a >= 0 else -1
		if a < 0 or b < 0:
			out.append([false, rest])
			break
		if a > 0:
			out.append([false, rest.substr(0, a)])
		out.append([true, rest.substr(a + 1, b - a - 1)])
		rest = rest.substr(b + 1)
	return out


func _build() -> void:
	_rows = []
	var f := UIStyle.font("medium")
	for line: String in text.split("\n", false):
		var row := {"w": 0.0, "parts": []}
		for chunk: String in line.split("  ·  ", false):
			var parts: Array = []
			var cw := 0.0
			for p: Array in parts_of(chunk.strip_edges()):
				var s: String = p[1]
				var w := UIStyle.key_width(s) + 2.0 if p[0] else f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
				parts.append([p[0], s, w])
				cw += w
			if row.w > 0.0 and row.w + 24.0 + cw > MAX_W - 40.0:
				_rows.append(row)
				row = {"w": 0.0, "parts": []}
			if row.w > 0.0:
				row.parts.append([false, "", 24.0])
				row.w += 24.0
			row.parts.append_array(parts)
			row.w += cw
		if row.w > 0.0:
			_rows.append(row)
	var h := _rows.size() * 36.0
	custom_minimum_size = Vector2(MAX_W, h)
	size = Vector2(MAX_W, h)


## Vùng thật sự có chữ (để kiểm tra đè nhau).
func content_rect() -> Rect2:
	var w := 0.0
	for r: Dictionary in _rows:
		w = maxf(w, r.w + 24.0)
	return Rect2(position + Vector2((size.x - w) * 0.5, 0), Vector2(w, size.y))


func _draw() -> void:
	var f := UIStyle.font("medium")
	var y := 0.0
	for r: Dictionary in _rows:
		var x: float = (size.x - float(r.w)) * 0.5
		var bg := UIStyle.box(UIStyle.INK_SOFT, Color(UIStyle.LINE, 0.22), 1, 0.0, 16)
		draw_style_box(bg, Rect2(x - 14.0, y, float(r.w) + 28.0, 32.0))
		for p: Array in r.parts:
			if p[0]:
				UIStyle.draw_key(self, Vector2(x, y + 4.0), str(p[1]))
			elif p[1] != "":
				draw_string(f, Vector2(x, y + 22.0), str(p[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, UIStyle.BONE)
			else:
				draw_circle(Vector2(x + 12.0, y + 16.0), 2.0, UIStyle.BRASS)
			x += float(p[2])
		y += 36.0
