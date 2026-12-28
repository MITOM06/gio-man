class_name OrderWheel
extends Control
## Bánh xe ra lệnh cho anh em trên bờ (AQ6), chỉ hiện khi bấm Y. Rê chuột chọn, chuột trái (hoặc giữ Y rồi thả) là phát;
## phím số bấm thẳng. Giữa bánh xe ghi lệnh đang có. Game vẫn chạy, W A S D vẫn đi. Quyết định lệnh: scripts/crew_orders.gd.

const R0 := 104.0             # lòng bánh xe
const R1 := 236.0             # vành ngoài
const DEAD := 30.0            # rê chuột chưa quá chừng này thì chưa chọn gì

var rows: Array = []          # [id, tên, mô tả]
var now := ""                 # lệnh đang có
var status := ""              # dòng chữ về lệnh đang có
var pointer := Vector2.ZERO   # chuột rê từ lúc mở (kẹp trong vành)
var _show := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_show = minf(1.0, _show + delta / maxf(Engine.time_scale, 0.05) * 9.0)
	queue_redraw()


func nudge(d: Vector2) -> void:
	pointer = (pointer + d).limit_length(120.0)


## Ô đang chỉ tới (-1 = chưa).
func hovered() -> int:
	if pointer.length() < DEAD:
		return -1
	return posmod(roundi((pointer.angle() + PI * 0.5) / (TAU / rows.size())), rows.size())


static func _wedge(c: Vector2, a0: float, a1: float, r0: float, r1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 13:
		out.append(c + Vector2.from_angle(lerpf(a0, a1, k / 12.0)) * r1)
	for k in 13:
		out.append(c + Vector2.from_angle(lerpf(a1, a0, k / 12.0)) * r0)
	return out


func _draw() -> void:
	var n := rows.size()
	if n == 0:
		return
	var c := size * 0.5
	var k := 0.94 + 0.06 * _show
	modulate.a = _show
	var step := TAU / n
	var hot := hovered()
	draw_circle(c, (R0 - 5.0) * k, UIStyle.INK, true, -1.0, true)
	draw_arc(c, (R0 - 5.0) * k, 0.0, TAU, 72, UIStyle.LINE, 1.2, true)
	for i in n:
		var mid := -PI * 0.5 + step * i
		var on := i == hot
		var cur: bool = str(rows[i][0]) == now
		var w := _wedge(c, mid - step * 0.5 + 0.014, mid + step * 0.5 - 0.014, R0 * k, (R1 + (8.0 if on else 0.0)) * k)
		draw_colored_polygon(w, UIStyle.BRASS if on else UIStyle.INK_SOFT)
		var edge := w.duplicate()
		edge.append(w[0])
		draw_polyline(edge, UIStyle.BRASS if cur and not on else UIStyle.LINE, 2.4 if cur else 1.0, true)
		var ink := Color(0.10, 0.07, 0.03) if on else UIStyle.BONE
		var at := c + Vector2.from_angle(mid) * (R0 + R1) * 0.5 * k
		icon(self, str(rows[i][0]), at + Vector2(0, -20), ink if on else (UIStyle.BRASS if cur else UIStyle.BONE))
		var lines := str(rows[i][1]).split("\n")
		for j in lines.size():
			var f := UIStyle.font("bold")
			var tw := f.get_string_size(lines[j], HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.T_BODY).x
			draw_string(f, at + Vector2(-tw * 0.5, 16 + j * 17.0), lines[j], HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.T_BODY, ink)
		# Số phím: nằm sát lòng bánh xe.
		var num := str(i + 1)
		var fn := UIStyle.font("bold")
		var np := c + Vector2.from_angle(mid) * (R1 + 22.0) * k
		draw_circle(np, 12.0, UIStyle.INK_SOFT, true, -1.0, true)
		draw_string(fn, np + Vector2(-fn.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x * 0.5, 5), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIStyle.BONE)
	# Lòng bánh xe: mô tả ô đang chỉ, hoặc lệnh đang có.
	var head := tr("Đang làm")
	var body := status
	if hot >= 0:
		head = str(rows[hot][1]).replace("\n", " ")
		body = str(rows[hot][2])
	var ft := UIStyle.font("bold")
	var fb := UIStyle.font("body")
	var hs := ft.get_multiline_string_size(head, HORIZONTAL_ALIGNMENT_CENTER, 158, UIStyle.T_BODY)
	var bs := fb.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_CENTER, 162, UIStyle.T_SMALL)
	var y := c.y - (hs.y + 4.0 + bs.y) * 0.5
	draw_multiline_string(ft, Vector2(c.x - 79, y + ft.get_ascent(UIStyle.T_BODY)), head, HORIZONTAL_ALIGNMENT_CENTER, 158, UIStyle.T_BODY, -1, UIStyle.BRASS)
	draw_multiline_string(fb, Vector2(c.x - 81, y + hs.y + 4.0 + fb.get_ascent(UIStyle.T_SMALL)), body, HORIZONTAL_ALIGNMENT_CENTER, 162, UIStyle.T_SMALL, -1, UIStyle.BONE)
	if pointer.length() > 4.0:
		var tip := c + pointer.normalized() * (R0 - 13.0) * k
		draw_circle(tip, 4.0, UIStyle.BRASS, true, -1.0, true)


## Hình nhỏ của từng lệnh, vẽ nét.
static func icon(ci: CanvasItem, id: String, m: Vector2, col: Color) -> void:
	var w := 2.4
	var man := func(at: Vector2, s := 1.0) -> void:
		ci.draw_circle(at + Vector2(0, -7) * s, 3.4 * s, col, true, -1.0, true)
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-4.5, 8) * s, at + Vector2(-3.8, -2) * s, at + Vector2(3.8, -2) * s, at + Vector2(4.5, 8) * s]), col)
	var arrow := func(a: Vector2, b: Vector2) -> void:
		var d := (b - a).normalized()
		ci.draw_line(a, b, col, w, true)
		ci.draw_line(b, b - d.rotated(0.6) * 6.0, col, w, true)
		ci.draw_line(b, b - d.rotated(-0.6) * 6.0, col, w, true)
	match id:
		"follow":
			man.call(m + Vector2(10, -1), 1.05)
			man.call(m + Vector2(-2, 1), 0.8)
			man.call(m + Vector2(-12, 2), 0.65)
		"hold":
			man.call(m + Vector2(0, -2))
			ci.draw_line(m + Vector2(-13, 11), m + Vector2(13, 11), col, w, true)
		"spread":
			for a: float in [-PI * 0.5, PI * 0.17, PI * 0.83]:
				arrow.call(m + Vector2.from_angle(a) * 4.0, m + Vector2.from_angle(a) * 15.0)
		"attack":
			ci.draw_arc(m, 9.0, 0.0, TAU, 28, col, w, true)
			for a2 in 4:
				var d2 := Vector2.from_angle(a2 * PI * 0.5)
				ci.draw_line(m + d2 * 5.0, m + d2 * 14.0, col, w, true)
		"ambush":
			for x: float in [-11.0, 0.0, 11.0]:
				ci.draw_arc(m + Vector2(x, 9), 6.5, PI, TAU, 12, col, w, true)
			ci.draw_circle(m + Vector2(-4, -3), 2.6, col, true, -1.0, true)
			ci.draw_circle(m + Vector2(6, -3), 2.6, col, true, -1.0, true)
			ci.draw_line(m + Vector2(-15, 11), m + Vector2(17, 11), col, w, true)
		"strike":
			arrow.call(m + Vector2(-13, 6), m + Vector2(-2, -8))
			arrow.call(m + Vector2(-3, 9), m + Vector2(6, -8))
			arrow.call(m + Vector2(7, 10), m + Vector2(14, -6))
		"guard":
			ci.draw_polyline(PackedVector2Array([m + Vector2(-10, -11), m + Vector2(0, -14), m + Vector2(10, -11), m + Vector2(9, 3), m + Vector2(0, 13), m + Vector2(-9, 3), m + Vector2(-10, -11)]), col, w, true)
			ci.draw_line(m + Vector2(0, -8), m + Vector2(0, 7), col, w, true)
		"boat":
			ci.draw_polyline(PackedVector2Array([m + Vector2(-15, 1), m + Vector2(15, 1), m + Vector2(9, 10), m + Vector2(-9, 10), m + Vector2(-15, 1)]), col, w, true)
			ci.draw_line(m + Vector2(-3, -12), m + Vector2(5, 14), col, w, true)
		"scatter":
			arrow.call(m + Vector2(-3, 0), m + Vector2(-15, -9))
			arrow.call(m + Vector2(3, 0), m + Vector2(15, -9))
			arrow.call(m + Vector2(-3, 5), m + Vector2(-12, 12))
			arrow.call(m + Vector2(3, 5), m + Vector2(12, 12))
