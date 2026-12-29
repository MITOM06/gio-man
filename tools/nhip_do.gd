extends Node
## Đo thời gian mọi _physics_process của một bước (AR1): hai nút, một chạy đầu tiên, một chạy cuối cùng. Dùng trong kịch bản:
## var m = load("res://tools/nhip_do.gd").start(world) ... print(m.report()). Chỉ có nghĩa khi so hai bản trên cùng máy.

var first: Node = null
var t0 := 0
var times := PackedFloat32Array()


static func start(w: Node) -> Node:
	var a: Node = new()
	var b: Node = new()
	a.process_physics_priority = -100000
	b.process_physics_priority = 100000
	b.first = a
	w.add_child(a)
	w.add_child(b)
	return b


func _physics_process(_delta: float) -> void:
	if first == null:
		t0 = Time.get_ticks_usec()
	else:
		times.append((Time.get_ticks_usec() - first.t0) * 0.001)


func report() -> String:
	var s := times.duplicate()
	s.sort()
	var sum := 0.0
	for t: float in s:
		sum += t
	var n := s.size()
	first.queue_free()
	queue_free()
	return "%d bước, trung bình %.2f ms, giữa %.2f, p95 %.2f, lâu nhất %.1f" % [n, sum / maxi(n, 1), s[n / 2], s[n * 95 / 100], s[n - 1]]   # no-tr
