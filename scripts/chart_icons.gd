class_name ChartIcons
extends RefCounted
## AQ5: dấu vẽ tay trên hải đồ, nét mực nâu trên giấy cũ. p = tâm, s = cỡ (1 = chừng 18 điểm ảnh).

const INK := Color("#2b2019")
const RED := Color("#8f2a1c")
const TEAL := Color("#2f5f5c")
const GOLD := Color("#b07c1c")
const PAPER := Color("#ecdcb8")
const PALE := Color("#8d7d63")


static func draw(ci: CanvasItem, kind: String, p: Vector2, s := 1.0, ink := INK, fill := PAPER) -> void:
	var w := 1.5 * s
	match kind:
		"cang":
			# Mỏ neo.
			ci.draw_circle(p, 9.0 * s, fill, true, -1.0, true)
			ci.draw_arc(p, 9.0 * s, 0, TAU, 28, ink, w, true)
			ci.draw_arc(p + Vector2(0, -4.6) * s, 1.5 * s, 0, TAU, 10, ink, 1.2 * s, true)
			ci.draw_line(p + Vector2(0, -3) * s, p + Vector2(0, 5.4) * s, ink, 1.7 * s, true)
			ci.draw_line(p + Vector2(-2.8, -1.4) * s, p + Vector2(2.8, -1.4) * s, ink, 1.4 * s, true)
			ci.draw_arc(p + Vector2(0, 0.6) * s, 4.8 * s, PI * 0.12, PI * 0.88, 12, ink, 1.7 * s, true)
		"nha":
			# Cảng nhà: cờ trên cột.
			ci.draw_line(p + Vector2(-3, 9) * s, p + Vector2(-3, -10) * s, ink, 1.8 * s, true)
			_shape(ci, p, s, [[-3, -10], [9, -6.5], [-3, -2]], RED, ink, w)
		"phao":
			_shape(ci, p, s, [[-7, 7], [-6, -3], [-7, -3], [-7, -8], [-4, -8], [-4, -5.5], [-1.6, -5.5], [-1.6, -8], [1.6, -8], [1.6, -5.5], [4, -5.5], [4, -8], [7, -8], [7, -3], [6, -3], [7, 7]], fill, ink, w)
			ci.draw_rect(Rect2(p + Vector2(-1.7, 1) * s, Vector2(3.4, 6) * s), ink)
		"dam":
			# Xác tàu nghiêng, cột gãy, mặt nước lượn phía trên.
			_shape(ci, p, s, [[-9, 0], [7, 4], [4.5, 9], [-4, 7]], fill, ink, w)
			ci.draw_line(p + Vector2(-2, 1.6) * s, p + Vector2(1.6, -8) * s, ink, 1.7 * s, true)
			ci.draw_line(p + Vector2(-3.2, -5) * s, p + Vector2(5, -3) * s, ink, 1.3 * s, true)
			ci.draw_line(p + Vector2(3.6, 3) * s, p + Vector2(5.2, -1.6) * s, ink, 1.5 * s, true)
		"kho":
			ci.draw_line(p + Vector2(-6.5, -6) * s, p + Vector2(6.5, 6.5) * s, PAPER, 6.0 * s, true)
			ci.draw_line(p + Vector2(-6, 6.5) * s, p + Vector2(6.5, -6.5) * s, PAPER, 6.0 * s, true)
			ci.draw_line(p + Vector2(-6.5, -6) * s, p + Vector2(6.5, 6.5) * s, ink, 3.4 * s, true)
			ci.draw_line(p + Vector2(-6, 6.5) * s, p + Vector2(6.5, -6.5) * s, ink, 3.0 * s, true)
		"co":
			# Hai cột đá còn đội mảnh mi cửa.
			_shape(ci, p, s, [[-8, -7], [4, -7], [6, -4.6], [-8, -4]], fill, ink, w)
			_shape(ci, p, s, [[-6.4, -4], [-3, -4.2], [-3.2, 7], [-6.6, 7]], fill, ink, w)
			_shape(ci, p, s, [[2, -4.4], [5, -4.6], [5.4, 7], [2, 7]], fill, ink, w)
			ci.draw_line(p + Vector2(-9, 7.4) * s, p + Vector2(9, 7.4) * s, ink, 1.5 * s, true)
		"hang":
			_shape(ci, p, s, [[-9, 7], [-7, -3], [-3, -8], [3, -7], [7, -2], [9, 7]], fill, ink, w)
			_shape(ci, p, s, [[-4, 7], [-3.4, 1], [0, -2.6], [3.4, 1], [4, 7]], ink, ink, 1.0)
		"den":
			_shape(ci, p, s, [[-9, 7], [-9, 3.5], [-6, 3.5], [-6, 0], [-3.6, 0], [-3.6, -3.4], [-2, -3.4], [-2, -7.5], [2, -7.5], [2, -3.4], [3.6, -3.4], [3.6, 0], [6, 0], [6, 3.5], [9, 3.5], [9, 7]], fill, ink, w)
		"den_bien":
			_shape(ci, p, s, [[-3.8, 8], [-2.2, -4], [2.2, -4], [3.8, 8]], fill, ink, w)
			_shape(ci, p, s, [[-3, -4], [-2.4, -8], [2.4, -8], [3, -4]], GOLD, ink, w)
			for d: float in [-1.0, 1.0]:
				ci.draw_line(p + Vector2(4.6 * d, -6.4) * s, p + Vector2(9 * d, -8.4) * s, ink, 1.2 * s, true)
				ci.draw_line(p + Vector2(4.6 * d, -4.8) * s, p + Vector2(9 * d, -3.6) * s, ink, 1.2 * s, true)
		"lang":
			_shape(ci, p, s, [[-5, 6], [-5, -0.5], [5, -0.5], [5, 6]], fill, ink, w)
			_shape(ci, p, s, [[-6.6, 0], [0, -6.4], [6.6, 0]], RED.lerp(PAPER, 0.25), ink, w)
		"trai":
			_shape(ci, p, s, [[-7, 6.5], [0, -5], [7, 6.5]], fill, ink, w)
			ci.draw_line(p + Vector2(0, -5) * s, p + Vector2(-2, -8.4) * s, ink, 1.4 * s, true)
			ci.draw_line(p + Vector2(0, -5) * s, p + Vector2(2, -8.4) * s, ink, 1.4 * s, true)
			_shape(ci, p, s, [[-1.8, 6.5], [0, 1], [1.8, 6.5]], ink, ink, 1.0)
		"cho":
			ci.draw_circle(p, 3.0 * s, fill, true, -1.0, true)
			ci.draw_arc(p, 3.0 * s, 0, TAU, 14, ink, 1.3 * s, true)
		"san":
			# Con cá nhìn ngang.
			_shape(ci, p, s, [[-8.5, 0.4], [-5, -3.2], [0, -4.2], [4.6, -1.6], [9, -4.6], [8, 0], [9, 4.6], [4.6, 1.8], [0, 4.2], [-5, 3.4]], fill, ink, w)
			ci.draw_circle(p + Vector2(-5.2, -0.6) * s, 0.9 * s, ink, true, -1.0, true)
		"chai":
			_shape(ci, p, s, [[-7, 3], [1.5, -5.5], [3.2, -5], [6.6, -8.4], [8.4, -6.6], [5, -3.2], [5.5, -1.5], [-3, 7]], fill, ink, w)
		"tuong":
			var star := PackedVector2Array()
			for i in 10:
				star.append(p + Vector2.from_angle(-PI * 0.5 + PI * i / 5.0) * (9.5 if i % 2 == 0 else 4.0) * s)
			ci.draw_colored_polygon(star, GOLD)
			star.append(star[0])
			ci.draw_polyline(star, ink, 1.4 * s, true)
		"ham":
			ci.draw_circle(p + Vector2(0, -1.6) * s, 6.6 * s, fill, true, -1.0, true)
			ci.draw_rect(Rect2(p + Vector2(-3.4, 3) * s, Vector2(6.8, 4.6) * s), fill)
			ci.draw_arc(p + Vector2(0, -1.6) * s, 6.6 * s, PI * 0.78, PI * 2.22, 24, ink, w, true)
			ci.draw_polyline(PackedVector2Array([p + Vector2(-4.6, 3) * s, p + Vector2(-3.4, 7.6) * s, p + Vector2(3.4, 7.6) * s, p + Vector2(4.6, 3) * s]), ink, w, true)
			for d2: float in [-1.0, 1.0]:
				ci.draw_circle(p + Vector2(2.7 * d2, -1.4) * s, 1.9 * s, ink, true, -1.0, true)
			for x: float in [-1.4, 0.0, 1.4]:
				ci.draw_line(p + Vector2(x, 4.4) * s, p + Vector2(x, 7.4) * s, ink, 0.9 * s, true)
		"viec":
			_shape(ci, p, s, [[0, -9], [6, 0], [0, 9], [-6, 0]], GOLD.lightened(0.12), ink, w)
			ci.draw_line(p + Vector2(0, -4.4) * s, p + Vector2(0, 1.0) * s, ink, 1.9 * s, true)
			ci.draw_circle(p + Vector2(0, 3.8) * s, 1.1 * s, ink, true, -1.0, true)
		"tau":
			ci.draw_circle(p, 3.6 * s, fill, true, -1.0, true)
			ci.draw_arc(p, 3.6 * s, 0, TAU, 14, ink, 1.2 * s, true)
		"vong":
			dashed_ring(ci, p, 8.0 * s, ink, 1.6 * s)
		"xong":
			ci.draw_polyline(PackedVector2Array([p + Vector2(-5, 0.6) * s, p + Vector2(-1.4, 4.4) * s, p + Vector2(5.6, -5) * s]), ink, 2.4 * s, true)


static func _shape(ci: CanvasItem, p: Vector2, s: float, pts: Array, fill: Color, ink: Color, w: float) -> void:
	var v := PackedVector2Array()
	for q: Array in pts:
		v.append(p + Vector2(float(q[0]), float(q[1])) * s)
	ci.draw_colored_polygon(v, fill)
	v.append(v[0])
	ci.draw_polyline(v, ink, w, true)


static func dashed_ring(ci: CanvasItem, p: Vector2, r: float, col: Color, w := 1.8) -> void:
	var n := clampi(int(r * TAU / 11.0), 8, 90)
	for i in n:
		ci.draw_arc(p, r, TAU * i / n, TAU * (i + 0.58) / n, 5, col, w, true)


## Tàu mình nhìn từ trên xuống, mũi quay theo dir.
static func vessel(ci: CanvasItem, p: Vector2, dir: Vector2, s := 1.0) -> void:
	var side := Vector2(-dir.y, dir.x)
	var v := PackedVector2Array()
	for q: Vector2 in [Vector2(14, 0), Vector2(6, 5), Vector2(-8, 5), Vector2(-10, 3), Vector2(-10, -3), Vector2(-8, -5), Vector2(6, -5)]:
		v.append(p + (dir * q.x + side * q.y) * s)
	var halo := v.duplicate()
	halo.append(halo[0])
	ci.draw_polyline(halo, Color(PAPER, 0.95), 5.0 * s, true)
	ci.draw_colored_polygon(v, RED)
	ci.draw_polyline(halo, INK, 1.5 * s, true)
	ci.draw_line(p + (dir * 3 - side * 6.5) * s, p + (dir * 3 + side * 6.5) * s, PAPER, 2.0 * s, true)
	ci.draw_line(p + (dir * -4 - side * 5.5) * s, p + (dir * -4 + side * 5.5) * s, PAPER, 2.0 * s, true)


## Hoa gió: tám cánh, chữ B (Bắc) ở trên.
static func rose(ci: CanvasItem, p: Vector2, r: float, north: String, font: Font) -> void:
	ci.draw_arc(p, r * 0.62, 0, TAU, 40, INK, 1.0, true)
	for i in 8:
		var a := -PI * 0.5 + TAU * i / 8.0
		var tip := p + Vector2.from_angle(a) * r * (1.0 if i % 2 == 0 else 0.62)
		var l := p + Vector2.from_angle(a - PI / 8.0) * r * 0.22
		var q := p + Vector2.from_angle(a + PI / 8.0) * r * 0.22
		ci.draw_colored_polygon(PackedVector2Array([p, l, tip]), RED if i == 0 else INK)
		ci.draw_colored_polygon(PackedVector2Array([p, tip, q]), PAPER)
		ci.draw_polyline(PackedVector2Array([l, tip, q]), INK, 1.0, true)
	var tw := font.get_string_size(north, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	ci.draw_string(font, p + Vector2(-tw * 0.5, -r - 5.0), north, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
