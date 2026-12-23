extends Node3D
## Dân trên đảo: đứng (hoặc đi loanh quanh nếu là dân thường), quay mặt về phía người chơi khi lại gần.

var display_name := ""
var role := ""
var lines: Array = []
var human: Human
var look_target: Node3D = null
var _home := Vector3.ZERO
var _goal := Vector3.ZERO
var _wait := 0.0
var _island: Node = null


## outfit = tên trang phục trong Human.OUTFITS (tên model cũ của KayKit được đổi sang trang phục tương ứng).
func setup(outfit: String, display: String, r: String, l: Array) -> void:
	display_name = display
	role = r
	lines = l
	var legacy := {"Barbarian": "shipwright", "Mage": "tavern", "Knight": "guard", "Rogue": "sailor", "Rogue_Hooded": "sailor"}
	var o: String = legacy.get(outfit, outfit)
	if not Human.OUTFITS.has(o):
		o = r if Human.OUTFITS.has(r) else "villager"
	# Giới theo cách gọi trong tên: "Bà bán rau", "Cô hầu rượu" là nữ; còn lại nam.
	var fem := 0
	for pre: String in ["Bà ", "Cô ", "Chị ", "Thím ", "Dì ", "Mợ ", "Mụ ", "Nàng "]:  # no-tr
		if display.begins_with(pre):
			fem = 1
	if display.contains(" gái"):  # no-tr
		fem = 1
	human = Human.create(o, hash(display + str(global_position if is_inside_tree() else position)) & 0xffff, fem)
	add_child(human)
	human.play(Human.A_IDLE, 0.0)
	human.anim.seek(randf() * 2.0)
	if r == "guard":
		human.set_weapon("sword")
	var label := Label3D.new()
	label.text = tr(display)   # display_name giữ tiếng Việt (hash chọn ngoại hình), chỉ dịch lúc hiện
	label.font_size = 44
	label.pixel_size = 0.004
	label.outline_size = 12
	label.modulate = Color(1.0, 0.93, 0.7)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 2.1, 0)
	add_child(label)
	rotation.y = randf() * TAU
	_home = position
	_goal = position
	_wait = randf() * 6.0
	_island = get_parent()


func _process(delta: float) -> void:
	var near := false
	if look_target != null and is_instance_valid(look_target) and look_target.visible:
		var to := look_target.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d < 60.0:
			human.anim.active = true
		elif human.anim.active:
			human.anim.active = false
		if d < 5.0 and d > 0.3:
			near = true
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 1.0 - exp(-5.0 * delta))
			human.play(Human.A_TALK if d < 3.0 else Human.A_IDLE)
	if near or role != "villager" or _island == null or not _island.has_method("height_local"):
		if not near:
			human.play(Human.A_IDLE)
		return
	# Dân thường đi dạo quanh chỗ đứng.
	var to_goal := _goal - position
	to_goal.y = 0.0
	if to_goal.length() < 0.4:
		_wait -= delta
		human.play(Human.A_IDLE)
		if _wait <= 0.0:
			_wait = randf_range(3.0, 9.0)
			var a := randf() * TAU
			_goal = _home + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 9.0)
		return
	var dir := to_goal.normalized()
	var np := position + dir * 1.3 * delta
	# Không đi xuyên nhà, tường, quầy (R2, 15/12: dân đi dạo không xét va chạm, cứ thế lọt vào trong nhà / chân tháp
	# chuông, người chơi đứng ngoài tường không tới gần nói chuyện được). Bước làm lún sâu thêm thì đứng lại, chọn hướng khác.
	if _blocked_step(position, np):
		_goal = position
		_wait = randf_range(1.0, 3.0)
		human.play(Human.A_IDLE)
		return
	position = np
	position.y = float(_island.call("height_local", position.x, position.z))
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-6.0 * delta))
	human.gait(Human.A_WALK, 1.3)


## Bước từ a tới b (toạ độ cục bộ của đảo) có lún vào chướng ngại của đảo hơn chỗ đang đứng không.
func _blocked_step(a: Vector3, b: Vector3) -> bool:
	var isl := _island as Island
	if isl == null:
		return false
	var o := isl.position
	return isl.obstacle_push(o.x + b.x, o.z + b.z, 0.3).length() > isl.obstacle_push(o.x + a.x, o.z + a.z, 0.3).length() + 0.001
