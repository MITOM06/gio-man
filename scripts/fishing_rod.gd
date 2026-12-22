class_name FishingRod
extends Node3D
## Cần câu của thuỷ thủ: cần chìa qua lan can, dây thả thẳng xuống nước, có phao. Con của Fighter nên quay theo người
## (+Z là phía trước mặt). Toạ độ theo dáng tựa lan can.

const GRIP := Vector3(0.12, 1.02, 0.30)
const TIP := Vector3(0.12, 1.85, 1.95)

var _line: MeshInstance3D
var _float: MeshInstance3D


func _init() -> void:
	var rod := CylinderMesh.new()
	rod.top_radius = 0.016
	rod.bottom_radius = 0.035
	rod.height = GRIP.distance_to(TIP) + 0.3
	var dir := (TIP - GRIP).normalized()
	var stick := _part(rod, Color(0.42, 0.28, 0.14))
	stick.position = (GRIP - dir * 0.3 + TIP) * 0.5
	stick.quaternion = Quaternion(Vector3.UP, dir)
	var thread := CylinderMesh.new()
	thread.top_radius = 0.006
	thread.bottom_radius = 0.006
	thread.height = 1.0
	thread.radial_segments = 4
	_line = _part(thread, Color(0.85, 0.85, 0.8))
	var ball := SphereMesh.new()
	ball.radius = 0.06
	ball.height = 0.12
	_float = _part(ball, Color(0.85, 0.18, 0.12))


func _part(mesh: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = 90.0
	add_child(mi)
	return mi


## Thả dây từ ngọn cần xuống đúng mặt sóng.
func update_line() -> void:
	var tip := global_transform * TIP
	var drop := maxf(0.3, tip.y - Waves.height(tip.x, tip.z))
	var end := tip + Vector3.DOWN * drop
	_line.global_transform = Transform3D(Basis().scaled(Vector3(1.0, drop, 1.0)), (tip + end) * 0.5)
	_float.global_position = end
