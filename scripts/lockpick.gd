class_name Lockpick
extends Control
## AM2 (27/12): cạy khoá bằng cảm giác tay (scripts/burglary.gd mở). Rê chuột đưa que dò quanh ổ khoá, tới gần đúng chỗ thì que
## rung càng mạnh; giữ chuột trái để xoay ổ. Xoay đúng chỗ thì chốt lên, sai chỗ thì ổ kẹt, que cong dần rồi gãy.
## Chỉ vẽ một vòng nhỏ dưới giữa màn hình, không bảng, không khung.

signal done(ok: bool)      # true: mở được khoá; false: bỏ dở / hết que
signal pin_set
signal pick_broken

const PINS := [1, 2, 3, 4]
const TOL := [0.26, 0.20, 0.155, 0.125]      # nửa bề rộng vùng đúng (rad)
const SWEEP := 1.45                          # que quay được từ -SWEEP tới SWEEP
const R := 44.0

var level := 1                 # 1 dễ .. 4 khó
var pin := 0
var target := 0.0
var angle := 0.0
var turn := 0.0                # ổ đã xoay 0..1
var strain := 0.0
var holding := false
var picks_left: Callable       # trả số que còn lại
var _t := 0.0
var _flash := 0.0
var _snd := 0.0
var _rng := RandomNumberGenerator.new()


func start(lv: int, seed_: int) -> void:
	level = clampi(lv, 1, 4)
	_rng.seed = seed_
	pin = 0
	_next()


func _next() -> void:
	var old := target
	target = _rng.randf_range(-SWEEP + 0.15, SWEEP - 0.15)
	if absf(target - old) < 0.5:
		target = wrapf(target + 1.3, -SWEEP + 0.15, SWEEP - 0.15)
	turn = 0.0
	strain = 0.0


func tol() -> float:
	return TOL[level - 1]


func pins() -> int:
	return PINS[level - 1]


## 0 = xa, 1 = đúng chỗ.
func near() -> float:
	return clampf(1.0 - (absf(angle - target) - tol()) / 0.55, 0.0, 1.0)


func sweep(dx: float) -> void:
	if turn < 0.05:
		angle = clampf(angle + dx, -SWEEP, SWEEP)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 2.5)
	_snd -= delta
	var off := absf(angle - target)
	if holding:
		# Ổ chỉ xoay tới mức độ gần đúng cho phép.
		var most := 1.0 if off <= tol() else clampf(1.0 - (off - tol()) / 0.45, 0.0, 0.92)
		if turn < most:
			turn = minf(most, turn + delta / 0.65)
			if _snd <= 0.0:
				_snd = 0.16
				Sfx.play("lock_pick", null, -12.0, 0.7 + 0.3 * turn)
		elif most < 1.0:
			strain += delta * (0.75 + 0.22 * level)
			if _snd <= 0.0:
				_snd = 0.11
				Sfx.play("lock_pick", null, -9.0, 1.35)
			if strain >= 1.0:
				_break()
		if turn >= 1.0:
			_flash = 1.0
			pin += 1
			Sfx.play("lock_open", null, -7.0, 1.2)
			pin_set.emit()
			if pin >= pins():
				holding = false
				done.emit(true)
			else:
				_next()
	else:
		turn = move_toward(turn, 0.0, delta * 3.0)
		strain = move_toward(strain, 0.0, delta * 0.35)
		if near() > 0.05 and _snd <= 0.0:
			_snd = lerpf(0.34, 0.09, near())
			Sfx.play("ui", null, lerpf(-36.0, -21.0, near()), 1.8)
	queue_redraw()


func _break() -> void:
	strain = 0.0
	turn = 0.0
	holding = false
	Sfx.play("load_cock", null, -2.0, 1.5)
	pick_broken.emit()
	if int(picks_left.call()) <= 0:
		done.emit(false)


func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.80)
	var ink := Color(0, 0, 0, 0.55)
	draw_circle(c, R + 7.0, Color(0.05, 0.06, 0.07, 0.42))
	draw_arc(c, R, 0.0, TAU, 48, ink, 5.0, true)
	draw_arc(c, R, 0.0, TAU, 48, UIStyle.LINE.lerp(UIStyle.BRASS, 0.5 + 0.5 * _flash), 1.6, true)
	# Lỗ khoá xoay theo ổ.
	var a := turn * PI * 0.5
	var jam := 0.05 * sin(_t * 70.0) * clampf(strain * 1.4, 0.0, 1.0) if holding else 0.0
	var ax := Vector2.from_angle(a + jam)
	var ay := ax.orthogonal()
	draw_circle(c, 13.0, Color(0.02, 0.02, 0.02, 0.9))
	draw_colored_polygon([c - ay * 24.0 - ax * 5.0, c - ay * 24.0 + ax * 5.0, c + ax * 7.0, c - ax * 7.0], Color(0.02, 0.02, 0.02, 0.9))
	draw_arc(c, 17.5, a + 0.3, a + TAU - 0.3, 24, UIStyle.BRASS, 1.2, true)
	# Que dò: rung khi gần đúng chỗ, đỏ dần khi sắp gãy.
	var shake := near() * near() * 0.055 * sin(_t * 47.0) * (0.5 + 0.5 * sin(_t * 31.0))
	var d := Vector2.from_angle(-PI * 0.5 + angle + shake)
	var col := UIStyle.BONE.lerp(UIStyle.RED, clampf(strain * 1.2, 0.0, 1.0))
	draw_line(c, c + d * (R + 15.0), ink, 5.0, true)
	draw_line(c, c + d * (R + 15.0), col, 2.2, true)
	# Chốt đã lên.
	var n := pins()
	for i in n:
		var p := c + Vector2((i - (n - 1) * 0.5) * 16.0, R + 20.0)
		draw_circle(p, 4.5, ink)
		draw_circle(p, 3.2, UIStyle.BRASS if i < pin else Color(0.4, 0.42, 0.42, 0.7))
	var f := UIStyle.font("body")
	var t := tr("Rê chuột tìm chỗ rung  ·  giữ chuột trái xoay khoá  ·  [F] thôi") + "   " + tr("que cạy: %d") % int(picks_left.call())
	draw_string_outline(f, Vector2(c.x - 500.0, c.y + R + 50.0), t, HORIZONTAL_ALIGNMENT_CENTER, 1000.0, 18, 7, Color(0, 0, 0, 0.75))
	draw_string(f, Vector2(c.x - 500.0, c.y + R + 50.0), t, HORIZONTAL_ALIGNMENT_CENTER, 1000.0, 18, UIStyle.BONE)
