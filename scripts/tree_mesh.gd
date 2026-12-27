class_name TreeMesh
extends RefCounted
## Cây, bụi đứng riêng (sân đền, chậu cây, cổng làng...): lấy lưới quét ảnh của scripts/veg_lod.gd, không đổi mức chi tiết.
## Cỡ như model Kenney cũ (cao ~1,4 đơn vị) nên thay vào giữ nguyên vị trí, tỉ lệ, va chạm.


## Mesh cho một tên model cũ (tree_*, plant_bush*), hoặc null nếu không phải cây / bụi. Mặt lưới cuối cùng luôn là lá.
static func for_model(name: String) -> ArrayMesh:
	var v := absi(hash(name))
	match VegLod.kind_of(name):
		VegLod.PALM:
			return VegLod.mesh(8 + v % 3, 3)
		VegLod.OAK:
			return VegLod.mesh(0, 3)
		VegLod.TREE:
			return VegLod.mesh([0, 2][v % 2], 3)
		VegLod.BUSH:
			return VegLod.mesh([13, 11][v % 2], 4)
	return null


## Một thẻ lá vuông cạnh size, pháp tuyến hướng ra khỏi tâm tán để sáng mềm như một khối lá.
static func _card(st: SurfaceTool, at: Vector3, size: float, crown: Vector3, rng: RandomNumberGenerator, shade: float) -> void:
	var out := (at - crown).normalized()
	var face := (out + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.2, 0.9), rng.randf_range(-0.7, 0.7))).normalized()
	var right := face.cross(Vector3.UP if absf(face.y) < 0.95 else Vector3.RIGHT).normalized().rotated(face, rng.randf() * TAU)
	var up := right.cross(face).normalized()
	var h := size * 0.5
	var pts := [[at - right * h - up * h, Vector2(0, 1)], [at + right * h - up * h, Vector2(1, 1)], [at + right * h + up * h, Vector2(1, 0)], [at - right * h + up * h, Vector2(0, 0)]]
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(shade, shade, shade))
		st.set_normal((out * 0.8 + Vector3(0, 0.55, 0)).normalized())
		st.set_uv(pts[k][1])
		st.add_vertex(pts[k][0])


## Ảnh cụm lá (cắt từ tấm lá quét ảnh) cho các thẻ _card ở nơi khác: vườn nho.
static func _leaf_tex() -> Texture2D:
	return load("res://assets/nature/trees/cum_la.webp")
