extends Node3D
## Dân trên đảo: đứng (hoặc đi loanh quanh nếu là dân thường), quay mặt về phía người chơi khi lại gần.
## AB4: trúng đòn của người chơi thì bị thương rồi chết; người giữ việc (chủ quán, thợ đóng tàu...) chỉ gục bất tỉnh
## rồi tỉnh lại. Nghe súng / thấy chém người: dân thường bỏ chạy rồi quay về, người giữ việc thụp xuống tại chỗ.
## Truy nã và việc ai là người giữ việc do scripts/civilians.gd quyết.

const FLEE_SPEED := 4.4
const FLEE_MAX := 26.0        # chạy xa chỗ đứng chừng này thì thụp xuống nấp, không chạy mất hút
const RESPAWN_T := 90.0       # dân thường chết: chừng này giây sau, người chơi không ở gần thì có người khác tới thay
const RESPAWN_D := 60.0

var display_name := ""
var role := ""
var lines: Array = []
var human: Human
var look_target: Node3D = null
var hp := Civilians.HP
var _home := Vector3.ZERO
var _goal := Vector3.ZERO
var _wait := 0.0
var _island: Node = null
var _label: Label3D = null
var _hit_t := 0.0              # vừa trúng đòn: khựng lại
var _flee_t := 0.0
var _flee_dir := Vector3.ZERO
var _cower_t := 0.0
var _back := false             # đang đi về chỗ đứng cũ
var _down_t := 0.0             # > 0: đang nằm bất tỉnh (người giữ việc), cuối quãng thì bò dậy
var _dead_t := -1.0            # >= 0: đã chết, đã nằm bao lâu
var _slot := -1                # thứ tự cũ trong Island.npcs (lúc nằm thì rút khỏi danh sách: không ai nói chuyện được)
var _lay_from := Vector3.ZERO
var _lay_yaw := 0.0
var _lay_to: Dictionary = {}
var _lay_k := 0.0
var indoor_y := NAN            # người đứng trong nhà (chủ quán rượu): cao độ sàn, không xét khối nhà quanh mình
var indoor: Crowd = null       # đám khách cùng phòng, để tìm chỗ nằm khi gục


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
	var kid := display.begins_with("Cậu bé") or display.begins_with("Cô bé")  # no-tr
	if kid:
		o = "tre_em"
	var fem := 0
	for pre: String in ["Bà ", "Cô ", "Chị ", "Thím ", "Dì ", "Mợ ", "Mụ ", "Nàng "]:  # no-tr
		if display.begins_with(pre):
			fem = 1
	if display.contains(" gái"):  # no-tr
		fem = 1
	# Tuổi cũng theo cách gọi: "Cô con gái" không thể tóc bạc, "Ông lão" không thể trẻ măng.
	var who := {"ma": Human.OUTFITS.get(o, o)}
	if ["Cô ", "Cậu ", "Chị ", "Anh "].any(func(pre: String) -> bool: return display.begins_with(pre)):  # no-tr
		who["tuoi_max"] = 0.62
	elif display.contains(" lão") or display.contains(" già") or display.begins_with("Cụ "):  # no-tr
		who["tuoi_min"] = 0.8
	human = Human.create(HumanOutfit.linh_o(self) if o == "guard" else who, hash(display + str(global_position if is_inside_tree() else position)) & 0xffff, fem)
	if kid:
		human.scale = Vector3.ONE * 0.68
	add_child(human)
	human.play(Human.A_IDLE, 0.0)
	human.anim.seek(randf() * 2.0)
	if r == "guard":
		human.set_show_gun(false)
		human.set_arms("kiem_dai", "sung_ngan")
	var label := Label3D.new()
	label.text = tr(display)   # display_name giữ tiếng Việt (hash chọn ngoại hình), chỉ dịch lúc hiện
	label.font_size = 44
	label.pixel_size = 0.004
	label.outline_size = 12
	label.modulate = Color(1.0, 0.93, 0.7)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 1.5 if kid else 2.1, 0)
	add_child(label)
	_label = label
	rotation.y = randf() * TAU
	_home = position
	_goal = position
	_wait = randf() * 6.0
	_island = get_parent()


## Dân đứng cách người chơi quá FAR mét chỉ xử lý 1 khung trong FAR_SKIP + 1 (thời gian dồn lại nên đi vẫn đúng
## tốc độ). Cả bản đồ ~160 người mà mỗi lúc chỉ vài chục người ở gần. Đang bị đánh / bỏ chạy thì không bỏ khung.
const FAR := 160.0
const FAR_SKIP := 7
var _skip := 0
var _owed := 0.0


func _process(delta: float) -> void:
	if _skip > 0 and _dead_t < 0.0 and _down_t <= 0.0 and _hit_t <= 0.0 and _flee_t <= 0.0 and _cower_t <= 0.0:
		_skip -= 1
		_owed += delta
		return
	delta += _owed
	_owed = 0.0
	if _dead_t >= 0.0:
		_dead_step(delta)
		return
	if _down_t > 0.0:
		_down_step(delta)
		return
	if hp < Civilians.HP:
		hp = minf(Civilians.HP, hp + Civilians.HEAL * delta)      # bị thương mà sống: tự lành dần
		human.set_wounds(1.0 - hp / Civilians.HP)
	if _hit_t > 0.0:
		_hit_t -= delta
		return
	if _flee_t > 0.0:
		_flee_step(delta)
		return
	if _cower_t > 0.0:
		_cower_t -= delta
		human.play(Human.A_CROUCH_IDLE, 0.2)
		return
	var near := false
	if look_target != null and is_instance_valid(look_target) and look_target.visible:
		var to := look_target.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d < 60.0:
			human.anim.active = true
		elif human.anim.active:
			human.anim.active = false
		if d > FAR:
			_skip = FAR_SKIP
		if d < 5.0 and d > 0.3:
			near = true
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 1.0 - exp(-5.0 * delta))
			if BladeFear.bare(look_target):
				_wary(to / d, d, delta)
			else:
				human.play(Human.A_TALK if d < 3.0 else Human.A_IDLE)
	elif look_target != null:
		# Người chơi đang lái tàu (nhân vật ẩn): xét theo camera.
		var cam := get_viewport().get_camera_3d()
		if cam != null and cam.global_position.distance_squared_to(global_position) > FAR * FAR:
			_skip = FAR_SKIP
	if near or not (role == "villager" or _back) or _island == null or not _island.has_method("height_local"):
		if not near:
			human.play(Human.A_IDLE)
		return
	# Dân thường đi dạo quanh chỗ đứng; người vừa hết hoảng / vừa tỉnh thì đi về chỗ cũ.
	var to_goal := _goal - position
	to_goal.y = 0.0
	if to_goal.length() < 0.4:
		_back = false
		human.play(Human.A_IDLE)
		if role != "villager":
			return
		_wait -= delta
		if _wait <= 0.0:
			_wait = randf_range(3.0, 9.0)
			var a := randf() * TAU
			_goal = _home + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 9.0)
		return
	var dir := to_goal.normalized()
	var np := position + dir * 1.3 * delta
	# Không đi xuyên nhà, tường, quầy (R2, 15/12: dân đi dạo không xét va chạm, cứ thế lọt vào trong nhà / chân tháp
	# chuông, người chơi đứng ngoài tường không tới gần nói chuyện được). Bước làm lún sâu thêm thì đứng lại, chọn hướng khác.
	if is_nan(indoor_y) and _blocked_step(position, np):
		_back = false
		_goal = position
		_wait = randf_range(1.0, 3.0)
		human.play(Human.A_IDLE)
		return
	position = np
	position.y = float(_island.call("height_local", position.x, position.z)) if is_nan(indoor_y) else indoor_y
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-6.0 * delta))
	human.gait(Human.A_WALK, 1.3)


## Người chơi cầm kiếm trần đứng gần: lính nhắc cất đi, dân thường lùi ra, người giữ việc đứng yên dè chừng.
func _wary(dir: Vector3, d: float, delta: float) -> void:
	if role == "guard":
		if BladeFear.warn(self, look_target):
			human.play(Human.A_TALK, 0.2)
			_wait = 3.0
		_wait -= delta
		if _wait <= 0.0:
			human.play(Human.A_IDLE, 0.25)
		return
	if role == "villager" and d < BladeFear.ROOM and _island != null and _island.has_method("height_local"):
		var np := position - dir * BladeFear.BACK_V * delta
		var h := float(_island.call("height_local", np.x, np.z))
		if not _blocked_step(position, np) and absf(h - position.y) < 0.4 and h > 0.5:
			position = Vector3(np.x, h, np.z)
			human.gait(Human.A_WALK, -BladeFear.BACK_V, 0.2)
			_back = true
			_goal = _home
			return
	human.play(Human.A_IDLE, 0.25)


## Bước từ a tới b (toạ độ cục bộ của đảo) có lún vào chướng ngại của đảo hơn chỗ đang đứng không.
func _blocked_step(a: Vector3, b: Vector3) -> bool:
	var isl := _island as Island
	if isl == null:
		return false
	var o := isl.position
	return isl.obstacle_push(o.x + b.x, o.z + b.z, 0.3).length() > isl.obstacle_push(o.x + a.x, o.z + a.z, 0.3).length() + 0.001


# ---------- AB4: trúng đòn, hoảng loạn ----------

## Trúng đòn của người chơi (scripts/civilians.gd gọi). essential = người giữ việc: hết máu thì gục chứ không chết.
## Trả "hurt" | "dead" | "down" | "" (đang nằm sẵn).
## Còn đứng (chưa chết, chưa gục).
func civ_up() -> bool:
	return _dead_t < 0.0 and _down_t <= 0.0


func civ_hit(w: Node, dmg: float, from: Vector3, kind: String, essential: bool) -> String:
	if _dead_t >= 0.0 or _down_t > 0.0:
		return ""
	var at := global_position + Vector3(0, 1.2, 0)
	var dir := global_position - from
	dir.y = 0.0
	FX.blood(w, at, dir)
	if kind == "sword":
		FX.impact(w, at - dir.normalized() * 0.3, -dir)
	hp -= dmg
	human.anim.active = true
	human.set_wounds(1.0 - maxf(hp, 0.0) / Civilians.HP)
	if hp > 0.0:
		Sfx.play("hurt", global_position, -2.0, Civilians.voice_pitch(self))
		_hit_t = 0.45
		human.restart(Human.A_HIT, 0.05)
		civ_scare(from, randf_range(9.0, 13.0), essential)
		return "hurt"
	_fall(w, from, essential)
	return "down" if essential else "dead"


## Hoảng trong t giây vì tiếng súng / kiếm vung sát người / thấy người bị chém. Dân thường chạy khỏi src rồi quay
## về; người giữ việc (stay) thụp xuống tại chỗ để người chơi vẫn tìm thấy họ ở chỗ cũ; lính gác đứng yên.
func civ_scare(src: Vector3, t: float, stay := false) -> void:
	if _dead_t >= 0.0 or _down_t > 0.0 or role == "guard":
		return
	human.anim.active = true
	if role == "villager" and not stay and _island != null and _island.has_method("height_local"):
		if _flee_t <= 0.0:
			var away := global_position - src
			away.y = 0.0
			_flee_dir = (away.normalized() if away.length() > 0.1 else Vector3.RIGHT).rotated(Vector3.UP, randf_range(-0.5, 0.5))
		_flee_t = maxf(_flee_t, t)
	else:
		_cower_t = maxf(_cower_t, t)


func _flee_step(delta: float) -> void:
	_flee_t -= delta
	var np := position + _flee_dir * FLEE_SPEED * delta
	var h := float(_island.call("height_local", np.x, np.z))
	if Vector2(np.x - _home.x, np.z - _home.z).length() > FLEE_MAX:
		# Đủ xa rồi: thụp xuống nấp cho hết cơn hoảng.
		_cower_t = maxf(_cower_t, _flee_t)
		_flee_t = 0.0
	elif _blocked_step(position, np) or h < 0.35 or absf(h - position.y) > 0.6:      # vướng nhà / xuống nước / bậc quá cao: rẽ
		_flee_dir = _flee_dir.rotated(Vector3.UP, 1.2)
	else:
		position = Vector3(np.x, h, np.z)
	rotation.y = lerp_angle(rotation.y, atan2(_flee_dir.x, _flee_dir.z), 1.0 - exp(-12.0 * delta))
	human.gait(Human.A_SPRINT, FLEE_SPEED)
	_back = true
	_goal = _home
	_wait = randf_range(2.0, 5.0)


## Ngã xuống: chọn chỗ nằm không lấn tường, đồ, xác khác (Civilians.lay), rút khỏi danh sách nói chuyện.
func _fall(w: Node, from: Vector3, knocked: bool) -> void:
	_flee_t = 0.0
	_cower_t = 0.0
	_hit_t = 0.0
	_back = false
	var isl := _island as Island
	if isl != null:
		_slot = isl.npcs.find(self)
		isl.npcs.erase(self)
	var to := from - global_position
	to.y = 0.0
	if to.length() > 0.2:
		rotation.y = atan2(to.x, to.z)      # quay mặt về phía đòn, ngã ngửa ra sau
	if w != null and w.has_method("terrain_height"):
		var pose: Array = LayBody.DOWN if knocked else LayBody.DEAD
		var r: Dictionary = (indoor as TavernCrowd).lay_in(self, global_position, rotation.y, pose) if is_instance_valid(indoor) else Civilians.lay(w, self, isl, Civilians.crowd_of(w, isl), global_position, rotation.y, pose)
		set_meta("lay", r.pts)
		_lay_from = global_position
		_lay_yaw = rotation.y
		_lay_to = r
		_lay_k = 0.0
		Civilians.lying.append(self)
	if _label != null:
		_label.visible = false
	if knocked:
		_down_t = Civilians.KO_T
		human.restart(Human.A_KNOCKBACK, 0.08)
		Sfx.play("hurt", global_position, -2.0, Civilians.voice_pitch(self))
	else:
		_dead_t = 0.0
		human.restart(Human.A_DEATH, 0.1, 1.3)
		Sfx.play("death", global_position, -3.0, Civilians.voice_pitch(self))


func _lay_step(delta: float) -> void:
	if _lay_to.is_empty():
		return
	_lay_k = minf(1.0, _lay_k + delta / Fighter.LAY_T)
	global_position = _lay_from.lerp(_lay_to.pos, _lay_k)
	rotation.y = lerp_angle(_lay_yaw, float(_lay_to.yaw), _lay_k)
	if _lay_k >= 1.0:
		_lay_to = {}


func _unlay() -> void:
	_lay_to = {}
	if has_meta("lay"):
		remove_meta("lay")
	Civilians.lying.erase(self)


## Về lại danh sách dân của đảo (đúng thứ tự cũ) để nói chuyện được.
func _rejoin() -> void:
	var isl := _island as Island
	if isl != null and not isl.npcs.has(self):
		isl.npcs.insert(clampi(_slot, 0, isl.npcs.size()), self)
	if _label != null:
		_label.visible = true


## Người giữ việc nằm bất tỉnh, cuối quãng thì lồm cồm bò dậy, đi về chỗ cũ.
func _down_step(delta: float) -> void:
	_lay_step(delta)
	var before := _down_t
	_down_t -= delta
	if before > Fighter.GETUP_T and _down_t <= Fighter.GETUP_T:
		human.restart(Human.A_LIE, 0.15)
	if _down_t > 0.0:
		return
	_down_t = 0.0
	_unlay()
	hp = Civilians.HP
	human.set_wounds(0.0)
	human.play(Human.A_IDLE, 0.3)
	_rejoin()
	_back = true
	_goal = _home


## Dân thường đã chết: xác nằm lại một lúc; vắng người chơi thì có người khác tới thay ở chỗ cũ.
func _dead_step(delta: float) -> void:
	_lay_step(delta)
	_dead_t += delta
	if visible and _dead_t > Civilians.BODY_T and (_dead_t > Civilians.BODY_T * 6.0 or StreetLife.off_screen(self, global_position)):      # không biến mất trước mắt
		visible = false
		_unlay()
	if _dead_t < RESPAWN_T:
		return
	var isl := _island as Island
	var home_g := _home + isl.position if isl != null else (get_parent() as Node3D).to_global(_home)
	if look_target != null and is_instance_valid(look_target) and look_target.visible \
			and look_target.global_position.distance_to(home_g) < RESPAWN_D:
		return
	_unlay()
	_dead_t = -1.0
	position = _home
	hp = Civilians.HP
	human.set_wounds(0.0)
	human.play(Human.A_IDLE, 0.0)
	visible = true
	_goal = _home
	_rejoin()
