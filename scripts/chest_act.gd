class_name ChestAct
extends RefCounted
## Rương mở được: nút "Lid" quay quanh bản lề phía sau, mặt trước là +Z, meta "chest" = {w, d, h} (h = miệng rương).
## Island.chest_node() và SalvageKit.chest() đều theo khuôn này. Động tác mở của người chơi ở HandDeed ("ruong").

const OPEN := -1.80           # nắp bật hết cỡ, ngả ra sau
const FULL := 0.10            # mặt đống vàng thấp hơn miệng rương


static func is_chest(n: Variant) -> bool:
	return is_instance_valid(n) and (n as Node).has_meta("chest") and (n as Node).has_node("Lid")


static func dims(n: Node3D) -> Dictionary:
	return n.get_meta("chest")


static func lid(n: Node3D) -> Node3D:
	return n.get_node("Lid") as Node3D


static func angle(n: Node3D) -> float:
	return lid(n).rotation.x


static func set_angle(n: Node3D, a: float) -> void:
	lid(n).rotation.x = a


## Đổ vàng vào lòng rương lúc nắp vừa hé.
static func fill(n: Node3D) -> void:
	if n.has_node("Coins"):
		return
	var d := dims(n)
	var c := MeshInstance3D.new()
	c.name = "Coins"
	c.mesh = SalvageKit.mesh("coins")
	c.material_override = SalvageKit._gold_mat()
	c.scale = Vector3(float(d.w) / SalvageKit.CHEST_W, 1.0, float(d.d) / SalvageKit.CHEST_D) * 0.96
	c.position = Vector3(0, float(d.h) - FULL - 0.03, 0)
	n.add_child(c)


## Vơ hết vàng: đống vàng xẹp xuống đáy rồi mất, đèn hắt tắt dần. Nắp vẫn mở.
static func empty(n: Node3D) -> void:
	for l: Node in n.find_children("*", "OmniLight3D", true, false):
		var t2 := n.create_tween()
		t2.tween_property(l, "light_energy", 0.0, 1.6)
		t2.tween_callback(l.queue_free)
	var c := n.get_node_or_null("Coins") as Node3D
	if c != null:
		var t := n.create_tween().set_parallel()
		t.tween_property(c, "position:y", 0.02, 0.7)
		t.tween_property(c, "scale:y", 0.05, 0.7)
		t.chain().tween_callback(c.queue_free)


## Mở hẳn không cần ai mở (kịch bản thử, chỗ đứng không tới được mặt trước rương). now = đặt thẳng.
static func spring(n: Node3D, now := false) -> void:
	empty(n)
	if now:
		set_angle(n, OPEN)
	elif angle(n) > OPEN + 0.1:
		n.create_tween().tween_property(lid(n), "rotation:x", OPEN, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Bỏ dở lúc nắp chưa qua điểm đứng: nắp rơi sập lại.
static func fall_shut(n: Node3D) -> void:
	if angle(n) < -1.35:
		return
	var t := n.create_tween()
	t.tween_property(lid(n), "rotation:x", 0.0, 0.12 + absf(angle(n)) * 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void: Sfx.play("barrel", n.global_position, -8.0, 1.2))


## Rương dựng riêng cho một nhiệm vụ, đã lấy xong: để nằm đó, camera đi xa 70 m mới dọn.
static func leave(n: Node3D) -> void:
	empty(n)
	var t := Timer.new()
	t.wait_time = 5.0
	t.autostart = true
	n.add_child(t)
	t.timeout.connect(func() -> void:
		var cam := n.get_viewport().get_camera_3d()
		if cam != null and cam.global_position.distance_to(n.global_position) > 70.0:
			n.queue_free())
