class_name Swivel
extends Node3D
## Súng quay trên lan can: trụ sắt và nòng ngắn xoay được. Gắn vào visual của tàu.

const RELOAD := 5.0
const RANGE := 90.0
const ARC := 1.35            # rad: xoay được bao nhiêu về mỗi bên so với hướng ra ngoài mạn

var side := 1.0              # +1 mạn phải, -1 mạn trái
var reload_t := 0.0
var _head: Node3D


func _ready() -> void:
	var iron := Human.flat(Color(0.10, 0.10, 0.11), 0.45, 0.7)
	var post := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.bottom_radius = 0.09
	pm.top_radius = 0.055
	pm.height = 1.05
	pm.radial_segments = 8
	post.mesh = pm
	post.material_override = iron
	post.position.y = 0.52
	add_child(post)
	_head = Node3D.new()
	_head.position.y = 1.12
	add_child(_head)
	# Nòng nằm theo -Z của đầu súng.
	for part: Array in [[0.075, 0.11, 0.85, -0.18], [0.13, 0.13, 0.07, -0.60], [0.12, 0.12, 0.06, 0.22], [0.035, 0.035, 0.42, 0.44]]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = part[0]
		cm.bottom_radius = part[1]
		cm.height = part[2]
		cm.radial_segments = 10
		mi.mesh = cm
		mi.material_override = iron
		mi.rotation.x = -PI * 0.5
		mi.position.z = part[3]
		_head.add_child(mi)
	rotation.y = -side * PI * 0.5      # mặc định chĩa ra ngoài mạn


func _process(delta: float) -> void:
	reload_t = maxf(0.0, reload_t - delta)


## Xoay nòng theo hướng ngắm (hướng toàn cục).
func aim(dir: Vector3) -> void:
	if dir.length() > 0.1 and absf(dir.normalized().y) < 0.98:
		_head.look_at(_head.global_position + dir, Vector3.UP)


func muzzle() -> Vector3:
	return _head.global_transform * Vector3(0, 0, -0.72)


## Hai khẩu mũi, hai khẩu lái, sát lan can.
static func mount_all(ship: Ship) -> Array:
	var out: Array = []
	# Tàu nhỏ: gốc xà mũi nằm ngang hai súng mũi, bấm F cạnh súng lại thành bước lên xà. Lùi súng khỏi chỗ bước lên xà.
	var clear_z: float = (ShipLayout.bowsprit(ship.prof).out as Vector3).z + 1.15
	for t: float in [0.11, 0.91]:
		for sx: float in [-1.0, 1.0]:
			var z := maxf(ShipLayout.z_of(ship.prof, t), clear_z)
			var x := sx * (ShipLayout.deck_half_width(ship.prof, z) - 0.30)
			var s := Swivel.new()
			s.side = sx
			s.position = Vector3(x, ShipLayout.floor_y(ship.prof, x, z), z)
			ship.visual.add_child(s)
			# Mũi tàu hẹp (giữa hai nòng đuổi) thì không chặn thêm, kẻo bịt mất lối ra mũi.
			if ShipLayout.deck_half_width(ship.prof, z) > 1.8:
				ship.obstacles.append({"x": x, "z": z, "r": 0.1})     # trụ súng: người không đứng xuyên qua
			out.append(s)
	return out
