extends Node
## Sóng biển: một công thức dùng chung cho shader (GPU) và độ nổi của tàu (CPU). (autoload: Waves)

## Sáu con sóng toả quanh hướng gió, bước sóng so le nhau: chồng lên thành từng đợt cao thấp, nhìn xa không thành sọc đều.
const DEFS := [
	# hướng x, hướng z, bước sóng (m), biên độ (m)
	[1.0, 0.3, 74.0, 0.40],
	[0.84, 0.62, 58.0, 0.29],
	[0.55, 0.83, 43.0, 0.23],
	[1.0, -0.22, 33.0, 0.15],
	[-0.25, 1.0, 24.0, 0.12],
	[0.9, -0.55, 15.0, 0.06],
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


## Hướng gió đang thổi TỚI (xz). Đổi chậm quanh hướng sóng, lệch nhiều nhất chừng 50 độ (AT2.1).
func wind_dir() -> Vector2:
	return main_dir().rotated(sin(time * 0.0071) * 0.62 + sin(time * 0.0029 + 1.3) * 0.26)


func height(x: float, z: float) -> float:
	var h := 0.0
	for i in _a.size():
		h += _a[i] * sin(_k[i] * (_dx[i] * x + _dz[i] * z - _c[i] * time))
	return h * amp_scale


func apply_to(mat: ShaderMaterial) -> void:
	var w := PackedVector4Array()
	for i in _a.size():
		w.append(Vector4(_dx[i], _dz[i], _k[i], _a[i]))
	mat.set_shader_parameter("waves", w)
	mat.set_shader_parameter("wave_c", _c)
