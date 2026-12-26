class_name HuntWreck
extends Node3D
## Xác xuồng săn sau cú đập cuối: hai nửa vỏ gãy, mái chèo, ván, lao văng ra, rơi xuống nước, trôi theo sóng rồi chìm dần.

const LIFE := 26.0

var bits: Array = []       # [{n, v, w, r (bán kính né người), off (độ nổi), flat (thế nằm trên nước), wet, half}]
var avoid: Array = []      # người đang bơi (Node3D): mảnh trôi dạt ra, không xuyên qua người
var at := Vector3.ZERO     # chỗ xuồng vỡ
var _t := 0.0


## Vỡ tại chỗ xuồng `boat` (thế đứng hiện tại); push = hướng cá đập (toàn cục, ngang).
static func burst(world: Node, boat: Node3D, push: Vector3, up := 0.0) -> HuntWreck:
	var w := HuntWreck.new()
	world.add_child(w)
	var xf := boat.global_transform
	w.at = xf.origin
	var fwd := -xf.basis.z.normalized()
	for sgn: float in [-1.0, 1.0]:
		var v := fwd * -sgn * 1.7 + push * 0.5 + Vector3.UP * (2.2 + up)
		w._bit(Whaleboat.wreck_half(sgn), xf, v, Vector3(0.7 * sgn, 0.25 * sgn, 0.9), 2.1, -0.12, Vector3(0.30 * sgn, 0.0, 0.42 * sgn), true)
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var z: float = Whaleboat.ROW_Z[i / 2] + Whaleboat.LOCK_DZ
		var at := xf * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * 1.2, 0.7, z))
		w._bit(Whaleboat.oar_mesh(), at, xf.basis.x * side * randf_range(1.5, 3.0) + push * 1.2 + Vector3.UP * randf_range(3.5, 6.0) + fwd * randf_range(-1.5, 1.5),
			Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-3, 3)), 1.4, 0.0, Vector3.ZERO)
	var m := Whaleboat.mats()
	for j in 7:
		var b := GeoKit.Batch.new()
		var size := Vector3(randf_range(1.0, 2.0), 0.05, randf_range(0.13, 0.27))
		b.box([m.deck, m.oak, m.red, m.inner][j % 4], size, Transform3D.IDENTITY, 0.01)
		var at2 := xf * Transform3D(Basis(Vector3.UP, randf() * TAU), Vector3(randf_range(-0.6, 0.6), 0.6, lerpf(-2.2, 2.2, j / 6.0)))
		w._bit(b.commit(), at2, (push * randf_range(0.5, 2.0) + fwd * randf_range(-3.0, 3.0)) + Vector3.UP * randf_range(4.0, 8.0 + up),
			Vector3(randf_range(-7, 7), randf_range(-4, 4), randf_range(-7, 7)), 0.9, 0.0, Vector3.ZERO)
	for k in 2:
		var at3 := xf * Whaleboat.rack_slot(k)
		w._bit(Whaleboat.harpoon_mesh(), at3, push * 1.5 + Vector3.UP * randf_range(3.0, 5.0), Vector3(2, 3, 1), 1.0, -0.05, Vector3.ZERO)
	return w


func _bit(mesh: Mesh, xf: Transform3D, v: Vector3, w: Vector3, r: float, off: float, flat: Vector3, half := false) -> void:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	add_child(n)
	n.global_transform = xf.orthonormalized()
	bits.append({"n": n, "v": v, "w": w, "r": r, "off": off, "flat": flat, "wet": false, "half": half, "sink": randf_range(LIFE * 0.55, LIFE * 0.85)})


## Tâm nổi: nửa vỏ có gốc ở giữa xuồng nên tâm nằm lệch ra phía đầu.
func _center(e: Dictionary) -> Vector3:
	var n: Node3D = e.n
	return n.global_transform * Vector3(0, 0, 2.2 * signf((e.flat as Vector3).x)) if e.half else n.global_position


func _process(delta: float) -> void:
	_t += delta
	if _t > LIFE:
		queue_free()
		return
	for e: Dictionary in bits:
		var n: Node3D = e.n
		var v: Vector3 = e.v
		var c := _center(e)
		var wave := Waves.height(c.x, c.z)
		if not e.wet:
			v.y -= 9.8 * delta
			var w: Vector3 = e.w
			if w.length() > 0.01:
				var rot := Basis(w.normalized(), w.length() * delta)
				var c0 := c
				n.global_transform.basis = (rot * n.global_transform.basis).orthonormalized()
				n.global_position += c0 - _center(e)
			n.global_position += v * delta
			if c.y < wave - 0.05 and v.y < 0.0:
				e.wet = true
				v.y = 0.0
				FX.plunk(get_parent(), Vector3(c.x, wave, c.z), 1.4 if e.half else 0.7)
		else:
			v = v.lerp(Vector3.ZERO, 1.0 - exp(-1.1 * delta))
			var off := float(e.off)
			if _t > float(e.sink):
				off -= (_t - float(e.sink)) * 0.7
			for a: Variant in avoid:
				if not is_instance_valid(a):
					continue
				var d := c - (a as Node3D).global_position
				d.y = 0.0
				var need := float(e.r) + 0.5
				if d.length() < need:
					n.global_position += d.normalized() * minf(need - d.length(), 2.5 * delta)
			# Nằm xuống theo mặt nước.
			var yaw := n.global_rotation.y
			var fl: Vector3 = e.flat
			var bob := sin(_t * 1.3 + yaw * 3.0) * 0.05
			var goal := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, fl.x + bob) * Basis(Vector3.BACK, fl.z + bob)
			var c1 := _center(e)
			n.global_transform.basis = Basis(n.global_transform.basis.get_rotation_quaternion().slerp(goal.get_rotation_quaternion(), 1.0 - exp(-2.2 * delta)))
			n.global_position += c1 - _center(e) + Vector3(v.x, 0, v.z) * delta
			c1 = _center(e)
			n.global_position.y += (wave + off - c1.y) * (1.0 - exp(-4.0 * delta))
		e.v = v
