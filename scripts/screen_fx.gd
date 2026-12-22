extends CanvasLayer
## Hiệu ứng trên màn hình (dưới HUD): viền đỏ khi trúng đòn, cung đỏ chỉ hướng bị đánh, viền đập theo nhịp
## khi sắp gục. Chỉ một ColorRect + shader; không có gì thì ẩn (không tốn gì).

const HITS := 3
const HIT_TIME := 1.4

var world: Node
var _rect: ColorRect
var _mat: ShaderMaterial
var _flash := 0.0
var _hits: Array = []        # [vị trí nguồn (Vector3), thời gian còn lại, độ mạnh]
var strength := 0.0          # mức đang vẽ (cho kịch bản thử)
var arrows := 0
var last_dir := Vector2.ZERO  # hướng cung mới nhất trên màn hình (x phải, y xuống)


func _ready() -> void:
	layer = 9                 # HUD là 10
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/hurt_screen.gdshader")
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)
	set_process(FX.juice)


## from: vị trí kẻ đánh (toàn cục) hoặc null (nổ / lửa / chết đuối: chỉ viền đỏ).
func hurt(from: Variant, dmg: float) -> void:
	_flash = maxf(_flash, clampf(0.35 + dmg / 60.0, 0.4, 1.0))
	if from != null:
		if _hits.size() >= HITS:
			_hits.pop_front()
		_hits.append([from, HIT_TIME, clampf(0.55 + dmg / 50.0, 0.6, 1.0)])


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 1.7)
	var low := 0.0
	var ch: Node = world.get("character")
	if ch != null and bool(ch.get("active")) and bool(ch.get("alive")):
		var k := float(ch.get("hp")) / maxf(1.0, float(ch.get("max_hp")))
		if k < 0.35:
			var beat := pow(maxf(0.0, sin(Time.get_ticks_msec() * 0.0052)), 6.0)
			low = (1.0 - k / 0.35) * (0.55 + 0.45 * beat)
	var cam := get_viewport().get_camera_3d()
	var data := PackedVector3Array()
	# Hướng tính từ người chơi (không phải từ máy quay đứng sau lưng vài mét), so với hướng máy quay nhìn.
	var origin := Vector3.ZERO
	if cam != null:
		origin = (ch as Node3D).global_position if ch != null and bool(ch.get("active")) else cam.global_position
	var keep: Array = []
	for h: Array in _hits:
		h[1] = float(h[1]) - delta
		if float(h[1]) <= 0.0 or cam == null:
			continue
		keep.append(h)
		# Góc trên màn hình: 0 = trước mặt (cung ở trên), PI = sau lưng (cung ở dưới).
		var l := cam.global_basis.inverse() * ((h[0] as Vector3) - origin)
		var a := atan2(l.x, -l.z)
		data.append(Vector3(sin(a), -cos(a), float(h[2]) * minf(1.0, float(h[1]) / 0.5)))
	_hits = keep
	arrows = data.size()
	last_dir = Vector2(data[-1].x, data[-1].y) if arrows > 0 else Vector2.ZERO
	while data.size() < HITS:
		data.append(Vector3.ZERO)
	strength = maxf(_flash, low)
	_rect.visible = strength > 0.004 or arrows > 0
	if not _rect.visible:
		return
	_mat.set_shader_parameter("flash", _flash)
	_mat.set_shader_parameter("low_hp", low)
	_mat.set_shader_parameter("hits", data)
	var sz := get_viewport().get_visible_rect().size
	_mat.set_shader_parameter("aspect", sz.x / maxf(1.0, sz.y))
