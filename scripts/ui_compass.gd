extends Control
## La bàn dải ở đỉnh màn hình: hướng đang nhìn / hướng tàu + mốc nhiệm vụ, điểm đến, cảng gần, tàu địch.

const W := 520.0
const H := 46.0
const SPAN := 140.0       # số độ hiện trên dải

var world: Node
var heading := 0.0        # độ, 0 = Bắc, theo chiều kim đồng hồ
var readout := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, H)


static func bearing(from: Vector3, to: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(to.x - from.x, -(to.z - from.z))), 360.0)


func _marks() -> Array:
	var out: Array = []     # [độ, màu, hình: "diamond"|"ring"|"dot"|"anchor"]
	var focus: Vector3 = world.call("focus_position")
	var qs: Node = world.get("quests")
	if qs != null and qs.has_method("markers"):
		for mk: Dictionary in qs.call("markers"):
			out.append([bearing(focus, mk["pos"]), UIStyle.BRASS if bool(mk["story"]) else UIStyle.BONE, "diamond"])
	for cl: Dictionary in Burglary.clues():
		if (cl["pos"] as Vector3).distance_to(focus) < 400.0:
			out.append([bearing(focus, cl["pos"]), UIStyle.GREEN, "diamond"])
	var goal: Variant = world.get("course_goal")
	if goal != null:
		out.append([bearing(focus, goal), UIStyle.GREEN, "ring"])
	var best: Island = null
	var bd := 2400.0
	for isl: Island in world.get("islands"):
		if isl.has_port:
			var d := isl.pier_end.distance_to(focus)
			if d < bd and d > 60.0:
				bd = d
				best = isl
	if best != null:
		out.append([bearing(focus, best.pier_end), Color(1.0, 0.85, 0.3), "anchor"])
	for e: Variant in world.get("enemies"):
		if is_instance_valid(e) and (e as Ship).is_target() and (e as Ship).faction != "merchant" and (e as Ship).global_position.distance_to(focus) < 700.0:
			out.append([bearing(focus, (e as Ship).global_position), UIStyle.RED, "dot"])
	return out


func _draw() -> void:
	if world == null:
		return
	var bold := UIStyle.font("bold")
	var mid := W * 0.5
	# Nền mờ hai đầu.
	var bg := UIStyle.INK_SOFT
	var fade := Color(bg, 0.0)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(90, 0), Vector2(90, 26), Vector2(0, 26)]), PackedColorArray([fade, bg, bg, fade]))
	draw_rect(Rect2(90, 0, W - 180, 26), bg)
	draw_polygon(PackedVector2Array([Vector2(W - 90, 0), Vector2(W, 0), Vector2(W, 26), Vector2(W - 90, 26)]), PackedColorArray([bg, fade, fade, bg]))
	draw_line(Vector2(60, 26), Vector2(W - 60, 26), UIStyle.LINE, 1.0)
	var names := {0: "Bắc", 45: "ĐB", 90: "Đông", 135: "ĐN", 180: "Nam", 225: "TN", 270: "Tây", 315: "TB"}   # no-tr  (dịch bên dưới)
	var first := int(floor((heading - SPAN * 0.5) / 15.0)) * 15
	for k in int(SPAN / 15.0) + 2:
		var d := first + k * 15
		var off := wrapf(d - heading, -180.0, 180.0)
		var x := mid + off / SPAN * W
		if x < 24.0 or x > W - 24.0:
			continue
		var a := clampf((mid - absf(x - mid)) / 90.0, 0.0, 1.0)
		var nd := posmod(d, 360)
		if names.has(nd):
			var t := tr(str(names[nd]))
			var tw := bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(bold, Vector2(x - tw * 0.5, 19), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(UIStyle.BRASS if nd == 0 else UIStyle.BONE, a))
		else:
			draw_line(Vector2(x, 10), Vector2(x, 17), Color(UIStyle.MUTED, a * 0.8), 1.0)
	# Gió thổi về hướng nào: mũi tên xanh nhạt trên dải (AT2.1).
	if bool(world.call("player_at_sea")):
		var w: Vector2 = Waves.wind_dir()
		var off := wrapf(rad_to_deg(atan2(w.x, -w.y)) - heading, -180.0, 180.0)
		var x := mid + clampf(off / SPAN * W, -mid + 40.0, mid - 40.0)
		var col := Color(0.62, 0.82, 0.95)
		if absf(off) <= SPAN * 0.5 - 6.0:
			draw_line(Vector2(x, 41), Vector2(x, 31), col, 1.6, true)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 4.5, 33), Vector2(x + 4.5, 33), Vector2(x, 26)]), col)
		else:
			var s := signf(off)
			draw_colored_polygon(PackedVector2Array([Vector2(x + 6 * s, 28.5), Vector2(x + 6 * s, 37.5), Vector2(x + 14 * s, 33)]), col)
	for m: Array in _marks():
		var off := wrapf(float(m[0]) - heading, -180.0, 180.0)
		var x := mid + clampf(off / SPAN * W, -mid + 40.0, mid - 40.0)
		var col: Color = m[1]
		var p := Vector2(x, 33)
		match str(m[2]):
			"diamond":
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -6), p + Vector2(5, 0), p + Vector2(0, 6), p + Vector2(-5, 0)]), col)
			"ring":
				draw_arc(p, 5.0, 0.0, TAU, 16, col, 2.0, true)
			"anchor":
				draw_arc(p + Vector2(0, -4), 2.2, 0.0, TAU, 10, col, 1.4, true)
				draw_line(p + Vector2(0, -2), p + Vector2(0, 6), col, 1.6)
				draw_arc(p + Vector2(0, 1), 5.0, 0.15 * PI, 0.85 * PI, 10, col, 1.6, true)
			_:
				draw_circle(p, 3.5, col, true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(mid - 5, 0), Vector2(mid + 5, 0), Vector2(mid, 7)]), UIStyle.BRASS)


func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()
