extends Node3D
## AR5: bộ xương của người đứng yên tốn bao nhiêu mỗi khung. Skeleton3D nào có bộ sửa dáng (kể cả PhysicalBoneSimulator3D mà
## Godot tự gắn) thì tính lại cả khung xương MỖI khung hình, dù hoạt cảnh không chạy, người ẩn hay ở đảo khác.
## Chạy: tools/run.sh 200 <log> --headless --path . res://tools/xuong_test.tscn

func _ready() -> void:
	var men: Array[Human] = []
	for i in 300:
		var h := Human.create("sailor", i)
		h.position = Vector3(i % 20, 0, i / 20)
		add_child(h)
		men.append(h)
		if i % 20 == 0:
			await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	print("XUONG con cua khung xuong: ", men[0].skeleton.get_children(true).map(func(n: Node) -> String: return n.get_class()))
	await _run("hoat canh chay moi khung")
	for h: Human in men:
		h.anim.process_mode = Node.PROCESS_MODE_DISABLED
	await _run("hoat canh tat")
	for h: Human in men:
		h.skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	await _run("hoat canh tat, bo sua dang goi tay")
	for h: Human in men:
		h.visible = false
	await _run("nhu tren, an")
	for h: Human in men:
		h.visible = true
		h.anim.process_mode = Node.PROCESS_MODE_INHERIT
		h.set_manual(true)
	step = men
	await _run("moi nguoi 4 khung mot lan, bo sua dang di cung")
	get_tree().quit()


var step: Array = []
var n := 0

func _process(delta: float) -> void:
	n += 1
	for h: Human in step:
		if (n + h.phase) % 4 == 0:
			h.anim.advance(delta * 4.0)
			h.skeleton.advance(delta * 4.0)


func _run(what: String) -> void:
	await get_tree().create_timer(2.5).timeout
	print("XUONG %s: %.2f ms / khung (300 nguoi)" % [what, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
