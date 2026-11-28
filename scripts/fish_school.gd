class_name FishSchool
extends Node3D
## Một đàn cá: một MultiMesh, từng con bơi vòng quanh tâm đàn hoàn toàn bằng shader (không tốn CPU theo từng con).
## Script chỉ lo: tâm đàn trôi chậm, né người bơi lại gần, và ẩn khi camera ở xa.

const KINDS := {
	# cỡ cá (m), tốc độ bơi (m/s), bảng màu
	"reef": {"size": 0.30, "speed": 1.3, "colors": [Color(1.0, 0.55, 0.12), Color(1.0, 0.85, 0.20), Color(0.25, 0.55, 1.0), Color(0.95, 0.35, 0.45)]},
	"silver": {"size": 0.38, "speed": 2.2, "colors": [Color(0.72, 0.80, 0.88), Color(0.60, 0.72, 0.85), Color(0.80, 0.86, 0.90)]},
	"tuna": {"size": 0.85, "speed": 3.0, "colors": [Color(0.30, 0.42, 0.58), Color(0.36, 0.48, 0.62)]},
	"angel": {"size": 0.45, "speed": 1.0, "colors": [Color(0.95, 0.90, 0.30), Color(0.20, 0.20, 0.25), Color(0.95, 0.95, 0.95)]},
}
const HIDE_DIST := 150.0

var target: Node3D = null
var home := Vector3.ZERO
var radius := 5.0
var height := 1.5
var count := 30
var kind := "reef"
var mmi: MultiMeshInstance3D
var _mat: ShaderMaterial
var _flee := Vector3.ZERO
var _phase := 0.0
var _check := 0.0


static func create(center: Vector3, r: float, n: int, seed_v: int, k := "") -> FishSchool:
	var s := FishSchool.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	if k == "" or not KINDS.has(k):
		k = (["reef", "silver", "reef", "angel"] as Array)[rng.randi() % 4]
	s.kind = k
	s.home = center
	s.position = center
	s.radius = r
	s.count = n
	s.height = clampf(r * 0.35, 0.6, 3.0)
	s._phase = rng.randf() * TAU
	s._build(rng)
	return s


func _build(rng: RandomNumberGenerator) -> void:
	var info: Dictionary = KINDS[kind]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = SeaLife.fish_mesh("fish")
	mm.instance_count = count
	var cols: Array = info["colors"]
	var base: Color = cols[rng.randi() % cols.size()]
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		var c: Color = base if rng.randf() < 0.8 else (cols[rng.randi() % cols.size()] as Color)
		c = c.lerp(Color(rng.randf(), rng.randf(), rng.randf()), 0.06)
		mm.set_instance_color(i, Color(c.r, c.g, c.b, rng.randf()))
		mm.set_instance_custom_data(i, Color(rng.randf(), sqrt(rng.randf()), rng.randf(), rng.randf()))
	mmi = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/fish_school.gdshader")
	mmi.material_override = _mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	apply_params()


## Hộp vật cản (xác tàu) để cá né: box = (tâm x, y, z, yaw) toàn cục; half = (nửa rộng, nửa cao, nửa dài, bật).
func set_avoid(box: Vector4, half: Vector4) -> void:
	_mat.set_shader_parameter("avoid_box", box)
	_mat.set_shader_parameter("avoid_half", half)


## Gọi lại sau khi đổi radius / height.
func apply_params() -> void:
	var info: Dictionary = KINDS[kind]
	_mat.set_shader_parameter("radius", radius)
	_mat.set_shader_parameter("height", height)
	_mat.set_shader_parameter("swim_speed", float(info["speed"]))
	_mat.set_shader_parameter("fish_size", float(info["size"]))
	var e := radius * 1.25 + 1.5
	mmi.custom_aabb = AABB(Vector3(-e, -height - 1.5, -e), Vector3(e * 2.0, height * 2.0 + 3.0, e * 2.0))


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		var cam := get_viewport().get_camera_3d()
		var near := cam != null and cam.global_position.distance_to(global_position) < HIDE_DIST
		mmi.visible = near
		if not near:
			return
	if not mmi.visible:
		return
	# Tâm đàn trôi chậm quanh chỗ ở.
	_phase += delta * 0.12
	var drift := Vector3(cos(_phase), 0.0, sin(_phase * 1.3)) * radius * 0.35
	# Né người bơi lại gần.
	var want := Vector3.ZERO
	if target != null and is_instance_valid(target):
		var d := global_position - target.global_position
		var dist := d.length()
		if dist < radius + 5.0 and dist > 0.01:
			want = d / dist * (radius + 5.0 - dist) * 1.2
			want.y *= 0.3
	_flee = _flee.lerp(want, 1.0 - exp(-(2.5 if want != Vector3.ZERO else 0.5) * delta))
	position = home + drift + _flee
