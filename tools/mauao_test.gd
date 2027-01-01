extends RefCounted
## Kịch bản GM_SCENE=mauao (1/1/2027): áo không tự đổi màu. Mỗi người giữ một hàng trong bảng màu của HumanBody;
## gặp thêm hàng nghìn người (đi qua nhiều cảng, đánh nhiều tàu) thì hàng của người còn sống vẫn phải nguyên.
## In "MAUAO OK" / "MAUAO FAIL [...]".

const EXTRA := 2600          # số người lạ gặp thêm, gấp mấy lần cỡ bảng ban đầu


static func run(w: Node) -> void:
	await w.get_tree().process_frame
	var bad: Array = []
	var keep: Array = []
	for h: Human in w.get_tree().get_nodes_in_group("humans"):
		keep.append([h, _row(h)])
	if keep.is_empty():
		bad.append("không có ai để đo")   # no-tr
	await _snap(w, "truoc")
	# Người lạ đến rồi đi.
	for i in EXTRA:
		Human.create("pirate", 100000 + i).free()
		if i % 200 == 199:
			await w.get_tree().process_frame
	bad.append_array(_check(keep, "sau khi %d người đến rồi đi" % EXTRA))   # no-tr
	var size_gone := HumanBody._anh_bang().get_height()
	# Người lạ ở lại hết: bảng phải nới ra chứ không đè lên ai.
	var crowd: Array = []
	for i in 1500:
		var h := Human.create("pirate", 500000 + i)
		crowd.append([h, _row(h)])
		if i % 200 == 199:
			await w.get_tree().process_frame
	bad.append_array(_check(keep, "khi có thêm 1500 người đứng đó"))   # no-tr
	bad.append_array(_check(crowd, "1500 người mới"))   # no-tr
	await w.get_tree().process_frame
	await _snap(w, "sau")
	print("MAUAO đo %d người, bảng %d hàng rồi %d hàng" % [keep.size(), size_gone, HumanBody._anh_bang().get_height()])   # no-tr
	if HumanBody._anh_bang().get_height() != HumanBody._bang_anh.get_height():
		bad.append("ảnh trên card hình chưa nới theo")   # no-tr
	for e: Array in crowd:
		(e[0] as Node).free()
	print("MAUAO OK" if bad.is_empty() else "MAUAO FAIL " + str(bad))


static func _snap(w: Node, tag: String) -> void:
	var dir := OS.get_environment("GM_SHOT")
	if dir == "":
		return
	await w._wait(1.0)
	await RenderingServer.frame_post_draw
	w.get_viewport().get_texture().get_image().save_png("%s/mauao_%s.png" % [dir, tag])


## Hàng màu mà shader đang đọc cho người này.
static func _row(h: Human) -> PackedByteArray:
	var r := int(h.body.get_instance_shader_parameter("hang"))
	return HumanBody._bang_anh.get_region(Rect2i(0, r, HumanBody.COT, 1)).get_data()


static func _check(list: Array, when: String) -> Array:
	var n := 0
	for e: Array in list:
		if is_instance_valid(e[0]) and _row(e[0]) != e[1]:
			n += 1
	return ["%s: %d trên %d người bị đổi màu" % [when, n, list.size()]] if n > 0 else []   # no-tr
