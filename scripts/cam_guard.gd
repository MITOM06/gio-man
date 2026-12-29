class_name CamGuard
extends RefCounted
## Camera không được chui qua hay nhìn xuyên vật thể (đi bộ, leo, bơi, trong khoang, cầm lái).
## Dò tia từ một điểm chắc chắn nằm ngoài vật thể (ngực / đầu người) ra chỗ camera muốn đứng, gặp gì
## thì dừng trước đó. Hai nguồn: va chạm vật lý lớp 1 (địa hình, nhà, đồn...) và đúng các tam giác
## đang vẽ của tàu (thân, lan can, boong, vách khoang, cửa, xuồng) và của vật trên đảo (mái nhà, lều,
## xe... nhiều thứ không có va chạm vật lý trùm hết hình).
## Buồm, dây, cờ và chi tiết nhỏ (tam giác bé) bỏ qua cho camera khỏi giật.

const RADIUS := 0.2             # khoảng hở quanh camera (near plane 0.12, fov 65)
const MIN_AREA := 0.02          # tam giác nhỏ hơn chừng này (m²) không chắn camera
const SKIP := ["Rigging", "Ropes", "Ladders", "Flag", "Oars", "Fine"]

static var _tm := {}            # id mesh -> TriangleMesh (null = không có tam giác đáng kể)
static var _tm_max := 64        # đông tới chừng này mục thì bỏ mục của mesh đã huỷ (tàu chìm, đổi cảnh)
static var _parts := {}         # id phần nhìn của tàu -> [khung quét, [MeshInstance3D]]
static var _land := {}          # id đảo -> [[AABB toàn cục, MeshInstance3D], ...] (đảo đứng yên, quét một lần)


## Camera đi được bao xa (m) từ from tới to.
static func clear_len(node: Node3D, from: Vector3, to: Vector3, radius := RADIUS, ships := true, land := true) -> float:
	var v := to - from
	var len := v.length()
	if len < 0.01 or not node.is_inside_tree():
		return len
	var dir := v / len
	var side := dir.cross(Vector3.UP)
	side = Vector3.RIGHT if side.length_squared() < 0.001 else side.normalized()
	var up := side.cross(dir)
	var meshes: Array = _ship_meshes(node, from, len) if ships else []
	if land:
		meshes.append_array(_land_meshes(node, from, to, radius))
	var space := node.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	var got := len
	# Tia giữa và bốn tia toả quanh chỗ camera: mép near plane cũng không ló qua vách sát bên.
	for off: Vector3 in [Vector3.ZERO, side, -side, up, -up]:
		var end := to + dir * radius + off * radius
		var ray_len := from.distance_to(end)
		q.from = from
		q.to = end
		var hit := space.intersect_ray(q)
		var near := ray_len
		if not hit.is_empty():
			near = from.distance_to(hit.position)
		for m: Array in meshes:
			var inv: Transform3D = m[1]
			var r: Dictionary = (m[0] as TriangleMesh).intersect_segment(inv * from, inv * end)
			if not r.is_empty():
				near = minf(near, from.distance_to((m[2] as Transform3D) * (r.position as Vector3)))
		if near < ray_len - 0.001:
			got = minf(got, maxf(near * len / ray_len - radius, 0.0))
	return got


## [TriangleMesh, nghịch đảo biến đổi, biến đổi] của mọi phần tàu nằm trong tầm.
static func _ship_meshes(node: Node3D, from: Vector3, len: float) -> Array:
	var out: Array = []
	for n: Node in node.get_tree().get_nodes_in_group("ships"):
		var s := n as Ship
		if s == null or s.visual == null or not s.visual.is_inside_tree():
			continue
		if s.visual.global_position.distance_to(from) > s.half_len + len + 6.0:
			continue
		_collect(s.visual, out, 0)
	return out


static func _collect(n: Node, out: Array, depth: int) -> void:
	# Danh sách phần tàu gần như không đổi: quét cây node lại mỗi 1/4 giây là đủ, chỗ đứng (biến đổi) thì vẫn lấy mỗi lần.
	var id := n.get_instance_id()
	var now := Engine.get_physics_frames()
	var had: Array = _parts.get(id, [])
	if had.is_empty() or now - int(had[0]) >= 15 or now < int(had[0]):
		var fresh: Array = []
		_solids(n, fresh, depth)
		had = [now, fresh]
		if _parts.size() > 12:
			_parts.clear()
		_parts[id] = had
	for m_v: Variant in had[1]:
		if not is_instance_valid(m_v) or not (m_v as MeshInstance3D).is_inside_tree() or not (m_v as MeshInstance3D).visible:
			continue
		var mi := m_v as MeshInstance3D
		var tm := _trimesh(mi.mesh)
		if tm != null:
			var xf := mi.global_transform
			if absf(xf.basis.determinant()) > 1e-5:
				out.append([tm, xf.affine_inverse(), xf])


## AG5: tính sẵn lưới tam giác của các tàu quanh `at`, mỗi lần gọi một mesh, trong lúc còn cầm lái. Để tới lúc rời tàu
## mới tính thì cả con tàu dồn vào một khung (~15 ms).
static func warm(node: Node3D, at: Vector3, reach: float) -> void:
	for n: Node in node.get_tree().get_nodes_in_group("ships"):
		var s := n as Ship
		if s == null or s.has_meta("cam_warm") or s.visual == null or not s.visual.is_inside_tree() \
				or s.visual.global_position.distance_to(at) > s.half_len + reach:
			continue
		var list: Array = []
		_solids(s.visual, list, 0)
		for mi: MeshInstance3D in list:
			if not _tm.has(mi.mesh.get_instance_id()):
				_trimesh(mi.mesh)
				return
		s.set_meta("cam_warm", true)


## Các phần tàu chắn được camera.
static func _solids(n: Node, out: Array, depth: int) -> void:
	for ch: Node in n.get_children():
		var nm := str(ch.name)
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			if not mi.visible or not (mi.mesh is ArrayMesh) or nm in SKIP or nm.begins_with("Sail"):
				continue
			out.append(mi)
		# Chỉ đi vào khoang, xuồng trên boong, cánh cửa: người (con của tàu) không phải vật chắn.
		if depth < 3 and ch is Node3D and (ch as Node3D).visible \
				and (nm == "Hold" or nm.begins_with("DeckBoat") or nm.ends_with("Door") or (depth > 0 and str(n.name) != "Hold")):
			_solids(ch, out, depth + 1)


## Như _ship_meshes, cho vật đứng yên trên đảo: chỉ lấy những khối có hộp bao cắt đường camera.
static func _land_meshes(node: Node3D, from: Vector3, to: Vector3, radius: float) -> Array:
	var out: Array = []
	var seg := AABB(from, Vector3.ZERO).expand(to).grow(radius * 2.0 + 0.1)
	for n: Node in node.get_tree().get_nodes_in_group("cam_land"):
		var id := n.get_instance_id()
		if not _land.has(id):
			# Đảo ở xa thì chưa quét (đỡ khựng lúc vào game).
			if n.has_method("near") and not bool(n.call("near", from, 60.0)):
				continue
			var list: Array = []
			_scan(n, list, 0)
			_land[id] = list
		for e: Array in _land[id]:
			if not seg.intersects(e[0]) or not is_instance_valid(e[1]):
				continue
			var mi := e[1] as MeshInstance3D
			if not mi.is_visible_in_tree():
				continue
			var tm := _trimesh(mi.mesh)
			if tm != null:
				var xf := mi.global_transform
				out.append([tm, xf.affine_inverse(), xf])
	return out


static func _scan(n: Node, out: Array, depth: int) -> void:
	for ch: Node in n.get_children():
		if ch is CharacterBody3D or ch is Human:
			continue
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			if mi.mesh is ArrayMesh and mi.skin == null and absf(mi.global_transform.basis.determinant()) > 1e-5:
				var box: AABB = mi.global_transform * mi.mesh.get_aabb()
				var sz := box.size
				var big := maxf(sz.x, maxf(sz.y, sz.z))
				var mid := sz.x + sz.y + sz.z - big - minf(sz.x, minf(sz.y, sz.z))
				# Bỏ địa hình / mặt nước (đã có va chạm, quá to) và đồ lặt vặt, cọc mảnh.
				if big < 70.0 and mid > 1.0:
					out.append([box, mi])
		if depth < 3:
			_scan(ch, out, depth + 1)


static func _trimesh(mesh: Mesh) -> TriangleMesh:
	var key := mesh.get_instance_id()
	if _tm.has(key):
		return _tm[key]
	var f := mesh.get_faces()
	var keep := PackedVector3Array()
	for i in range(0, f.size() - 2, 3):
		if (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).length() * 0.5 >= MIN_AREA:
			keep.append(f[i])
			keep.append(f[i + 1])
			keep.append(f[i + 2])
	var tm: TriangleMesh = null
	if not keep.is_empty():
		tm = TriangleMesh.new()
		tm.create_from_faces(keep)
	if _tm.size() >= _tm_max:
		for d: Dictionary in [_tm, _land]:
			for id: int in d.keys():
				if not is_instance_id_valid(id):
					d.erase(id)
		_tm_max = _tm.size() + 64
	_tm[key] = tm
	return tm
