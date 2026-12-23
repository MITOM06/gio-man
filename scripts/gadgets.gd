class_name Gadgets
extends RefCounted
## Đồ lén lút mang theo (T3, T4): ống thổi tiêu (tiêu ngủ, tiêu cuồng), đạn khói, dao ném.
## Số lượng nằm trong Game.kit; phím 3 đổi món, E dùng (scripts/world.gd).

const PIPE := "ong_thoi"
const PIPE_PRICE := 500
const ORDER := ["tieu_ngu", "tieu_cuong", "khoi", "dao_nem"]
## range: tầm (m). pipe: cần có ống thổi.
const ITEMS := {
	"tieu_ngu": {"name": "Tiêu ngủ", "desc": "Trúng thì ngủ 40 giây; bị đánh là tỉnh. Đầu lĩnh không trúng thuốc.", "price": 40, "max": 10, "range": 25.0, "pipe": true},
	"tieu_cuong": {"name": "Tiêu phát cuồng", "desc": "Quay sang chém đồng bọn 15 giây rồi gục. Đầu lĩnh không trúng thuốc.", "price": 90, "max": 6, "range": 25.0, "pipe": true},
	"khoi": {"name": "Đạn khói", "desc": "Ném xuống chân: địch quanh đó sặc khói, mất dấu bạn để thoát vòng vây.", "price": 60, "max": 5, "range": 0.0, "pipe": false},
	"dao_nem": {"name": "Dao ném", "desc": "Địch chưa phát hiện thì hạ ngay; đang đánh thì bị thương.", "price": 30, "max": 10, "range": 16.0, "pipe": false},
}
## Đồ hồi máu (X1), phím 4. part: hồi bao nhiêu phần máu tối đa; time: thời gian băng / uống, bị đánh giữa chừng thì thôi.
const HEALS := {
	"bang": {"name": "Băng vải", "desc": "Quỳ xuống băng vết thương: hồi 30% máu.", "price": 25, "max": 8, "part": 0.3, "time": 1.6},
	"thuoc": {"name": "Thuốc bổ", "desc": "Uống cạn lọ: hồi đầy máu.", "price": 80, "max": 4, "part": 1.0, "time": 3.0},
}
const SLEEP_TIME := 40.0
const BERSERK_TIME := 15.0
const SMOKE_TIME := 8.0
const SMOKE_R := 6.0
const KNIFE_DMG := 55.0
const BOSS_HP := 200.0   # từ chừng này trở lên coi là đầu lĩnh, thuốc không ăn thua


static func count(id: String) -> int:
	return int(Game.kit.get(id, 0))


static func spec(id: String) -> Dictionary:
	return ITEMS[id] if ITEMS.has(id) else HEALS[id]


## Món hồi máu hợp nhất khi đang thiếu `missing` phần máu: thiếu ít thì băng, thiếu nhiều thì thuốc.
static func best_heal(missing: float) -> String:
	var order := ["bang", "thuoc"] if missing <= 0.35 else ["thuoc", "bang"]
	for id: String in order:
		if count(id) > 0:
			return id
	return ""


static func has_pipe() -> bool:
	return count(PIPE) > 0


## Mua thêm n món (hoặc ống thổi). Trả về false nếu không đủ tiền / đã đầy.
static func buy(id: String, n := 1) -> bool:
	var price := PIPE_PRICE if id == PIPE else int(spec(id).price)
	var cap := 1 if id == PIPE else int(spec(id).max)
	if n < 1 or count(id) + n > cap or Game.gold < price * n or (id != PIPE and bool(spec(id).get("pipe", false)) and not has_pipe()):
		return false
	Game.add_gold(-price * n)
	Game.kit[id] = count(id) + n
	return true


## Các món đang dùng được (còn hàng).
static func usable() -> Array:
	return ORDER.filter(func(id: String) -> bool: return count(id) > 0 and (not bool(ITEMS[id].pipe) or has_pipe()))


## Đám khói: mấy chục cục mờ nở ra rồi tan.
static func smoke_cloud(parent: Node3D, at: Vector3) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = at
	# Tấm phẳng luôn quay về máy quay, viền tan mềm (quả cầu đặc nhìn như bong bóng).
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var mesh := QuadMesh.new()
	mesh.size = Vector2(3.0, 3.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.60, 0.60, 0.58, 0.5)
	mat.render_priority = 1
	# Máy quay đứng trong đám khói thì phần sát ống kính trong dần, không trắng xoá cả màn hình.
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 1.0
	mat.distance_fade_max_distance = 4.5
	for i in 22:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := i * 2.39996
		var r := SMOKE_R * 0.8 * sqrt(i / 22.0)
		m.position = Vector3(0, 0.6, 0)
		m.scale = Vector3.ONE * 0.2
		root.add_child(m)
		var t := m.create_tween().set_parallel()
		t.tween_property(m, "position", Vector3(cos(a) * r, 0.7 + fmod(i * 0.37, 1.5), sin(a) * r), 0.7).set_ease(Tween.EASE_OUT)
		t.tween_property(m, "scale", Vector3.ONE * (1.0 + fmod(i * 0.29, 0.9)), 0.9)
	var fade := root.create_tween()
	fade.tween_interval(SMOKE_TIME - 2.0)
	fade.tween_property(mat, "albedo_color:a", 0.0, 2.0)
	fade.tween_callback(root.queue_free)
	return root


## Tiêu / dao bay thẳng tới đích rồi biến mất (kết quả tính ngay lúc bắn, hình chỉ để thấy).
static func fly(parent: Node3D, from: Vector3, to: Vector3, knife: bool) -> void:
	var n: Node3D
	if knife:
		n = Weapons.build_melee("dao")
	else:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.025, 0.025, 0.22)
		m.mesh = box
		m.material_override = Human.flat(Color(0.85, 0.8, 0.55), 0.6)
		n = m
	parent.add_child(n)
	n.global_position = from
	if from.distance_to(to) > 0.1:
		n.look_at(to, Vector3.UP, true)
	var t := n.create_tween()
	t.tween_property(n, "global_position", to, maxf(0.05, from.distance_to(to) / 40.0))
	t.tween_callback(n.queue_free)
