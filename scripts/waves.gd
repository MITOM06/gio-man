extends Node
## Sóng biển: một công thức dùng chung cho shader (GPU) và độ nổi của tàu (CPU). (autoload: Waves)

const DEFS := [
	# hướng x, hướng z, bước sóng (m), biên độ (m)
	[1.0, 0.3, 74.0, 0.50],
	[0.6, 0.8, 43.0, 0.30],
	[-0.4, 1.0, 24.0, 0.16],
	[0.9, -0.5, 13.0, 0.07],
]

var time := 0.0
## Thời tiết (scripts/weather.gd ghi vào): hệ số biên độ sóng, mức mưa, mức bão, gió.
var amp_scale := 1.0
var rain := 0.0
var storm := 0.0
var wind := 0.2
var _dx := PackedFloat32Array()
var _dz := PackedFloat32Array()
var _k := PackedFloat32Array()
var _c := PackedFloat32Array()
var _a := PackedFloat32Array()


func _ready() -> void:
	process_priority = -100
	for w in DEFS:
		var d := Vector2(w[0], w[1]).normalized()
		var k: float = TAU / float(w[2])
		_dx.append(d.x)
		_dz.append(d.y)
		_k.append(k)
		_c.append(sqrt(9.8 / k))
		_a.append(float(w[3]))


func _process(delta: float) -> void:
	time += delta


## Hướng con sóng lớn nhất đang chạy (xz).
func main_dir() -> Vector2:
	return Vector2(_dx[0], _dz[0])


func height(x: float, z: float) -> float:
	var h := 0.0
	for i in 4:
		h += _a[i] * sin(_k[i] * (_dx[i] * x + _dz[i] * z - _c[i] * time))
	return h * amp_scale


func apply_to(mat: ShaderMaterial) -> void:
	for i in 4:
		mat.set_shader_parameter("wave%d" % i, Vector4(_dx[i], _dz[i], _k[i], _a[i]))
	mat.set_shader_parameter("wave_c", Vector4(_c[0], _c[1], _c[2], _c[3]))
