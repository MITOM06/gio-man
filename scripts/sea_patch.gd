class_name SeaPatch
extends MeshInstance3D
## Mảng phẳng bám mặt sóng: vũng máu loang quanh cá bị thương / cá chết, bóng cá lớn đang lặn (AH7, AH8, AH11).

const BLOOD := 0
const SHADOW := 1
const SHADOW_RAY := 2

static var _noise: NoiseTexture2D
static var _planes := {}

var ttl := -1.0                  # > 0: còn sống chừng này giây rồi tan (< 0: nơi tạo tự dọn)
var grow := 0.0                  # mét bán kính nở thêm mỗi giây
var size_max := 1e9
var half := Vector2.ONE          # nửa bề ngang, nửa chiều dài
var alpha := 1.0
var _mat: ShaderMaterial
var _tint := Color.WHITE
var _fade := 0.0


static func create(shape: int, half_size: Vector2, tint: Color) -> SeaPatch:
	var p := SeaPatch.new()
	p.half = half_size
	p._tint = tint
	if not _planes.has(shape):
		var pm := PlaneMesh.new()
		pm.size = Vector2(2, 2)
		pm.subdivide_width = 14
		pm.subdivide_depth = 14
		_planes[shape] = pm
	p.mesh = _planes[shape]
	if _noise == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.02
		fn.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.noise = fn
	p._mat = ShaderMaterial.new()
	p._mat.shader = load("res://shaders/sea_patch.gdshader")
	p._mat.render_priority = 1          # vẽ sau mặt biển
	p._mat.set_shader_parameter("shape", shape)
	p._mat.set_shader_parameter("noise", _noise)
	p._mat.set_shader_parameter("seed", randf() * 7.0)
	Waves.apply_to(p._mat)
	p.material_override = p._mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.custom_aabb = AABB(Vector3(-1.2, -30, -1.2), Vector3(2.4, 60, 2.4))
	p.top_level = true
	return p


static func release() -> void:
	_noise = null
	_planes.clear()


## Đặt mảng ở p (chỉ lấy x, z), đầu cá quay theo yaw (mặt nhìn +Z).
func put(p: Vector3, yaw := 0.0) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(half.x, 1.0, half.y)), Vector3(p.x, 0.0, p.z))


func set_sway(v: float) -> void:
	_mat.set_shader_parameter("sway", v)


func _process(delta: float) -> void:
	_fade = move_toward(_fade, 1.0, delta / 0.7)
	if grow > 0.0 and half.x < size_max:
		half += Vector2.ONE * grow * delta
		global_transform.basis = Basis(Vector3.UP, global_rotation.y).scaled_local(Vector3(half.x, 1.0, half.y))
	var k := _fade * alpha
	if ttl > 0.0:
		ttl -= delta
		k *= clampf(ttl / 4.0, 0.0, 1.0)
		if ttl <= 0.0:
			queue_free()
			return
	visible = k > 0.01
	_mat.set_shader_parameter("tint", Color(_tint.r, _tint.g, _tint.b, _tint.a * k))
	Ocean.cut_into(_mat)
	_mat.set_shader_parameter("wave_time", Waves.time)
	_mat.set_shader_parameter("amp_scale", Waves.amp_scale)


## Đánh dấu một vùng biển hở: mặt nước (ocean.gd) không coi xuồng vỡ, ván trôi, người bơi sát mặt là bãi cạn mà nổi bọt trắng.
class OpenSea extends Node3D:
	var length := 80.0      # bán kính vùng = 0,75 lần số này

	func _init() -> void:
		add_to_group("sea_beast")
