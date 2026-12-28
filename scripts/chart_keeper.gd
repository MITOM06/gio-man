class_name ChartKeeper
extends Node3D
## AQ5: phần ngoài đời của hải đồ. Đi tới đâu mở mây tới đó, bày dấu chôn kho trên đảo hoang (ụ đất mới xới, cọc /
## chồng đá / gậy bắt chéo / xẻng bỏ quên) và đào hòm lên. Danh sách kho, trạng thái: scripts/charts.gd.
## Dấu ở tàu đắm do scripts/site_sign.gd lo (bọt khí, ván trôi, hải âu); di tích và hang thì tự nó thấy được.

const STEP := 0.25
const SHOW := 240.0            # dựng dấu khi camera cách chừng này
const DROP := 320.0            # xa hơn thì bỏ
const SEE := 14.0              # lại gần chừng này là coi như đã thấy dấu
const R := 1.2                 # bán kính ụ đất
const RINGS := 9
const SEG := 26
const SINK := 0.17             # đáy hòm sau khi đào nằm dưới mặt đất chừng này

var world: Node
var signs := {}                # id kho -> {node, mound: MeshInstance3D, base: độ cao đất từng đỉnh, k, chest}
var _t := 0.0


func _init(w: Node) -> void:
	world = w
	name = "ChartKeeper"


func _ready() -> void:
	Charts.setup(world)
	tick()


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = STEP
		tick()


func tick() -> void:
	var p: Vector3 = world.call("focus_position")
	Game.fog.reveal(p.x, p.z, Charts.view_r(world))
	for c: SmugglerCave in SmugglerCave.all:
		if c.inside(p):
			Charts.mark_found(str(c.def["id"]))
	if float(world.call("dig_distance")) < SEE:
		Charts.mark_found(Charts.hoard_near(p)["id"])
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else p
	for id: String in Charts.places:
		if Charts.places[id]["kind"] != "kho":
			continue
		var d := Vector2(eye.x, eye.z).distance_to(Charts.places[id]["at"])
		if d < SHOW and not signs.has(id):
			_build(id)
			break                      # mỗi nhịp dựng một chỗ thôi
		if d > DROP and signs.has(id):
			(signs[id]["node"] as Node).queue_free()
			signs.erase(id)


# ================= Dấu chôn kho =================

## Đất mới đào phải cùng màu với nền chỗ đó: 1 = bãi cát (cát ẩm), 0 = trong cỏ, trong rừng (đất nâu).
## Hỏi vòng quanh ụ, vì ngay tại ụ có thể vướng gốc cây hay chính cái dấu.
func _sandy(isl: Island, at: Vector2) -> float:
	var sum := 0.0
	for i in 8:
		var q := at + Vector2.from_angle(TAU * i / 8.0) * 2.2
		Island.cov_c = Color(0.5, 0.45, 0.35)
		isl.cover_prep(q.x, q.y)
		isl.cover_at(q.x, q.y)
		sum += smoothstep(0.52, 0.66, Island.cov_c.r)
	return snappedf(sum / 8.0, 0.25)


func _build(id: String) -> void:
	var at: Vector2 = Charts.places[id]["at"]
	var isl: Island = Charts.places[id]["isl"]
	if isl == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id + "dau")
	var n := Node3D.new()
	n.name = id
	add_child(n)
	n.global_position = Vector3(at.x, isl.height_at(at.x, at.y), at.y)
	var base := PackedFloat32Array()
	for v: Vector2 in _spots():
		base.append(isl.height_at(at.x + v.x, at.y + v.y) - n.global_position.y)
	var mound := MeshInstance3D.new()
	mound.name = "Mound"
	mound.mesh = ArrayMesh.new()
	mound.material_override = GeoKit.mat("dirt", Color(0.45, 0.46, 0.38).lerp(Color(0.90, 0.87, 0.77), _sandy(isl, at)), 0.6)
	mound.visibility_range_end = SHOW
	n.add_child(mound)
	var s := {"node": n, "mound": mound, "base": base, "seed": rng.randi() % 1000, "chest": null}
	signs[id] = s
	var body := StaticBody3D.new()
	n.add_child(body)
	_marker(n, body, rng, isl)
	if (Game.charts["dug"] as Dictionary).has(id):
		_shape(s, 1.0)
		_put_chest(s, rng.randf() * TAU)
		ChestAct.set_angle(s["chest"], ChestAct.OPEN)
		return
	_shape(s, 0.0)
	var cs := CollisionShape3D.new()
	cs.name = "Mound"
	var hull := ConvexPolygonShape3D.new()
	hull.points = (mound.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	cs.shape = hull
	body.add_child(cs)


static func _spots() -> PackedVector2Array:
	var out := PackedVector2Array([Vector2.ZERO])
	for i in range(1, RINGS + 1):
		for j in SEG:
			out.append(Vector2.from_angle(TAU * j / SEG) * (R * i / RINGS))
	return out


## Nặn ụ đất. k = 0: ụ mới lấp; k = 1: đã đào, đất hất thành vành quanh hố.
func _shape(s: Dictionary, k: float) -> void:
	var spots := _spots()
	var base: PackedFloat32Array = s["base"]
	var verts := PackedVector3Array()
	for i in spots.size():
		var q := spots[i]
		var u := q.length() / R
		var lump := 0.55 + 0.45 * sin(q.x * 9.0 + float(s["seed"])) * sin(q.y * 8.0 - float(s["seed"]) * 0.7)
		var heap := 0.17 * (1.0 - u * u) * (0.75 + 0.35 * lump)
		var ring := 0.015 + 0.20 * exp(-pow((u - 0.78) / 0.13, 2.0)) * (0.55 + 0.6 * lump)
		var edge := -0.07 if u > 0.99 else 0.0      # mép cắm xuống đất, khỏi hở
		verts.append(Vector3(q.x, base[i] + lerpf(heap, ring, k) + edge, q.y))
	var idx := PackedInt32Array()
	for j in SEG:
		idx.append_array([0, 1 + j, 1 + (j + 1) % SEG])
	for i2 in range(1, RINGS):
		for j2 in SEG:
			var a := 1 + (i2 - 1) * SEG + j2
			var b := 1 + (i2 - 1) * SEG + (j2 + 1) % SEG
			idx.append_array([a, a + SEG, b, b, a + SEG, b + SEG])
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for t in range(0, idx.size(), 3):
		var f := (verts[idx[t + 2]] - verts[idx[t]]).cross(verts[idx[t + 1]] - verts[idx[t]])
		for c in 3:
			norms[idx[t + c]] += f
	for m in norms.size():
		norms[m] = norms[m].normalized()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = spots
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = (s["mound"] as MeshInstance3D).mesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


## Thứ người chôn để lại cho dễ tìm, cách ụ đất một sải tay.
func _marker(n: Node3D, body: StaticBody3D, rng: RandomNumberGenerator, isl: Island) -> void:
	var a := rng.randf() * TAU
	var at := Vector3(cos(a), 0, sin(a)) * (R + 0.35)
	at.y = isl.height_at(n.global_position.x + at.x, n.global_position.z + at.z) - n.global_position.y
	var b := GeoKit.Batch.new()
	var wood := GeoKit.mat("wood_old")
	var tall := 1.0
	match rng.randi() % 4:
		0:
			# Cọc gỗ trôi, buộc mảnh vải đỏ bạc màu.
			tall = 1.25
			var top := at + Vector3(rng.randf_range(-0.12, 0.12), tall, rng.randf_range(-0.12, 0.12))
			b.cyl(wood, at - Vector3(0, 0.4, 0), top, 0.045, 0.034, 9)
			var knot := at.lerp(top, 0.86)
			var red := GeoKit.mat("cloth", Color(0.52, 0.15, 0.11), 1.0, 0.0, true)
			b.cyl(red, knot - Vector3(0, 0.03, 0), knot + Vector3(0, 0.03, 0), 0.052, 0.052, 9)
			for i in 2:
				var out := Vector3.RIGHT.rotated(Vector3.UP, a + 0.6 + i * 0.5)
				b.beam(red, knot + out * 0.045, knot + out * 0.13 - Vector3(0, 0.30 + 0.06 * i, 0), 0.075, 0.006, 0.0, out)
		1:
			# Chồng đá: năm hòn nhỏ dần.
			tall = 0.62
			var y := -0.08
			for i2 in 5:
				var sz := 0.26 - 0.042 * i2
				b.mesh(GeoKit.rock_mesh(rng.randi() % 3, true), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sz, sz * 0.62, sz)), at + Vector3(rng.randf_range(-0.03, 0.03), y + sz * 0.3, rng.randf_range(-0.03, 0.03))), GeoKit.rock_mat("kho", Color(0.72, 0.70, 0.66)))
				y += sz * 0.62
		2:
			# Hai khúc gỗ bắt chéo.
			tall = 1.0
			var side := Vector3(-sin(a), 0, cos(a))
			b.cyl(wood, at - side * 0.42 - Vector3(0, 0.3, 0), at + side * 0.40 + Vector3(0, 1.0, 0), 0.04, 0.032, 8)
			b.cyl(wood, at + side * 0.42 - Vector3(0, 0.3, 0) + at.normalized() * 0.075, at - side * 0.38 + Vector3(0, 0.95, 0) + at.normalized() * 0.075, 0.042, 0.03, 8)
			b.cyl(TownProps.mat("rope"), at + Vector3(0, 0.30, 0) - at.normalized() * 0.03, at + Vector3(0, 0.40, 0) + at.normalized() * 0.10, 0.062, 0.062, 8)
		_:
			# Xẻng bỏ quên, cắm nghiêng.
			tall = 0.9
			TownKit.put(b, "xeng", Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.2), at + Vector3(0, 0.40, 0)))
	var mi := b.flush(n, "Marker", SHOW, true)
	if mi != null:
		mi.name = "Marker"
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.13
	cyl.height = tall
	cs.shape = cyl
	cs.position = at + Vector3(0, tall * 0.5, 0)
	body.add_child(cs)


func _put_chest(s: Dictionary, yaw: float) -> void:
	var c := SalvageKit.chest(0.12)
	(s["node"] as Node3D).add_child(c)
	c.position = Vector3(0, -SINK, 0)
	c.rotation = Vector3(0.05, yaw, -0.07)
	s["chest"] = c


## Đào kho id: đất hất ra thành vành, hòm trồi lên giữa hố rồi bật nắp.
func dig(id: String) -> void:
	Charts.dig(id)
	if not signs.has(id):
		_build(id)                 # chưa kịp bày dấu (kịch bản thử dịch chuyển tới thẳng chỗ): dựng luôn dạng đã đào
		return
	var s: Dictionary = signs[id]
	var n: Node3D = s["node"]
	var mound := n.find_child("Mound", true, false)
	for c: Node in n.find_children("*", "CollisionShape3D", true, false):
		if c.name == "Mound":
			c.queue_free()
	if mound == null:
		return
	var to: Vector3 = (world.get("character") as Node3D).global_position - n.global_position
	_put_chest(s, atan2(to.x, to.z))
	var chest: Node3D = s["chest"]
	chest.position.y = -0.66
	var t := n.create_tween()
	t.tween_method(func(k: float) -> void: _shape(s, k), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(chest, "position:y", -SINK, 0.7).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(SalvageKit.CHEST_W, SalvageKit.CHEST_H, SalvageKit.CHEST_D)
		cs.shape = box
		cs.position.y = SalvageKit.CHEST_H * 0.5
		body.add_child(cs)
		chest.add_child(body)
		SalvageKit.open_chest(chest))
