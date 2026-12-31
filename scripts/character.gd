class_name PlayerCharacter
extends CharacterBody3D
## Nhân vật người chơi. Ba kiểu đứng:
##  - trên đất liền ("land"): dùng vật lý CharacterBody3D, toạ độ toàn cục;
##  - trên tàu ("deck" / "hold" / "top"): là con của ship.visual, đi bằng công thức boong tàu (ShipLayout);
##  - đang leo ("climb"): bám theo một đoạn thẳng (dây chằng cột buồm hoặc thang tháp);
##  - leo tự do: "wall" (tường nhà, vách đá, đá lớn — toàn cục, dò bằng tia), "hull" (thân tàu — cục bộ tàu),
##    "mantle" (đu người qua mép lên trên);
##  - bơi ("swim"), lao xuống biển ("dive").
## Lên / xuống / sang tàu đều bằng động tác: nhảy qua lan can, rơi xuống boong, bám mạn tàu trèo lên.

## Ba nhát nối nhau; nhát thứ ba địch không đỡ được.
const COMBO: Array[String] = ["u2/Sword_Regular_A", "u2/Sword_Regular_B", "u2/Sword_Regular_C"]
const COMBO_2: Array[String] = ["u2/Sword_Regular_A", "u2/Sword_Regular_A_Trai", "u2/Sword_Regular_B", "u2/Sword_Regular_B_Trai"]      # song kiếm: phải, trái luân phiên
const SPRINT_TIME := 12.0      # chạy nước rút liền được chừng này giây
const SWING_COST := 0.10
const ROLL_COST := 0.15
const JUMP_COST := 0.06
const WINDED_UNTIL := 0.35     # cạn hơi thì phải hồi tới chừng này mới chạy / lăn lại được
const REGEN_CAP := 0.4         # máu chỉ tự hồi tới chừng này; hơn nữa phải băng, uống thuốc, ăn hoặc ngủ
const SWING_HIT := 0.30       # thời điểm tính sát thương (theo _atk_t)
const WALK := 1.9
const JOG := 4.6
const SPRINT := 7.4
const CROUCH := 1.8
const JUMP := 6.2
const GRAV := 19.0
const SWORD_DMG := 36.0
const PISTOL_DMG := 70.0
const RELOAD := 2.6
const SWIM := 2.7
const SWIM_FAST := 4.4
const BREATH_TIME := 45.0
const CALM_T := 8.0            # rút kiếm vì đánh nhau: yên chừng này thì tự tra (tự tay rút bằng R thì cầm tới khi tra)
const CUT_R := 4.2             # kẻ đang đánh mình ở gần chừng này: bấm chém là rút chém luôn một nhịp
const LOAD_CLEAR := 3.5        # có kẻ đánh nhau gần hơn chừng này thì chưa cúi xuống nạp đạn (trừ khi vẫn giữ ngắm)

var world: Node
var active := false
var team := "player"
var alive := true
var display_name := "Thuyền trưởng"
var hp := 100.0
var max_hp := 100.0
var human: Human

var ship: Ship = null
var level := "land"
var local := Vector3.ZERO     # vị trí cục bộ khi ở trên tàu
var yaw := 0.0                # hướng mặt của model trong hệ toạ độ hiện tại
var cam_yaw := 0.0
var cam_pitch := -0.25
var crouching := false
var in_bush := false
var hidden := false            # đang nấp trong toà giải tội (scripts/halls.gd) / trong rơm (lurk.gd): không ai thấy, không ai nghe
var light := false             # AN1: đang móc túi: đi rón rén người đứng (vẫn tính là cúi), tay phải do lurk.gd điều khiển
var light_v := 0.0             # lúc đó đang được đưa đi nhanh chừng nào (m/s)
var tucked := false            # AN1: đang chui vào / nằm trong đống rơm, scripts/lurk.gd giữ chỗ và tư thế
var blend := 0.0               # AN1: 0..1 lẫn trong đám đông tới đâu (lurk.gd tính)
var work_anim := ""            # việc đang làm tại chỗ (vd nhồi đạn pháo): World đặt
var armed := false
var aiming := false
var blocking := false
var rolling := false
var reload_t := 0.0
var reload_full := RELOAD        # thời gian nạp của phát vừa bắn (để vẽ thanh)
var last_safe := Vector3.ZERO
var climb: Dictionary = {}
var sprit_s := 0.0             # đang đi trên xà mũi: quãng tính từ chỗ xà chui lên khỏi boong
var sprit_lean := 0.0          # nghiêng người -1..1 (dương = đổ sang phải); quá 1 là rơi
var _wob := 0.0
var underwater := false       # đang lặn (đầu chìm dưới mặt nước)
var _dived := false            # đang lặn có chủ ý (xem _do_swim)
var breath := 1.0             # lượng hơi còn lại 0..1
var _dive: Dictionary = {}    # cú nhảy từ tàu xuống biển đang diễn ra

var fists := Callable()        # hỏi trước khi rút kiếm: đang đánh tay không thì trả true (AN4)
var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D

var _vy := 0.0
var _on_floor := true
var _lay_to: Dictionary = {}     # đang đổ người vào chỗ trống (LayBody)
var _lay_from := Vector3.ZERO
var _lay_yaw := 0.0
var _lay_k := 0.0
var _fall_top := 0.0
var _speed := 0.0
var _moving := false
var _sprinting := false
var _atk_t := -1.0
var _combo := 0
var stamina := 1.0             # thể lực 0..1
var winded := false            # cạn thể lực
var _rest_t := 0.0             # đã ngừng gắng sức bao lâu
var _heal_id := ""
var _heal_t := 0.0
var _combo_t := 0.0
var _block_t := 0.0
var _down_t := 0.0
var _move_dir := Vector3.ZERO
var _atk_hit := false
var _act_t := 0.0             # thời gian còn lại của động tác một lần (bắn, hạ gục)
var _plunge: Dictionary = {}   # đang lao từ trên cao xuống: a, b, t 0..1, dur, targets
var _roll_t := -1.0
var _roll_dir := Vector3.ZERO
var _regen_cd := 0.0
var _calm_t := 0.0
var _step_t := 0.0
var _hop_t := -1.0
var _hop_from := Vector3.ZERO
var _hop_to := Vector3.ZERO
var _world_parent: Node
var _wall_n := Vector3.ZERO      # pháp tuyến tường đang bám
var _wall_cd := 0.0              # chống bám lại tường ngay sau khi vừa nhảy ra
var _jam_t := 0.0                # move_and_slide không nhích được tí nào mà vận tốc vẫn còn (kẹt trong địa hình)
var _jam_n := 0                  # kẹt liên tiếp mấy lần quanh một chỗ: lần sau thử nhấc sang chỗ khác
var _jam_at := Vector3.INF
var _climb_phase := 0.0
var _rungs: LadderLine = null    # đang bám tường ngay chỗ có thang thật
var _ease_from := Transform3D.IDENTITY   # vừa đổi kiểu bám: người trôi từ chỗ cũ sang chỗ mới, không nhảy cóc
var _ease_t := 0.0
var _on_stair := false
var _ease_n := 0.25              # cả đoạn chuyển dài chừng này giây
var _yank_t := -1.0            # đang kéo người khỏi mép: 0..1
var _mantle: Dictionary = {}
var _hull_side := 1.0
var _boost := 0.0                # lực bật lên khi nhảy trên tường
var _barrel := 0                 # súng hai nòng: đã bắn nòng thứ nhất
var _hull_tt := 0.5              # vị trí dọc thân tàu đang bám (0 = mũi, 1 = đuôi)
var _swing: Dictionary = {}      # đang đu dây sang tàu khác
var _rope: MeshInstance3D = null
var by_hand := false             # kiếm rút bằng phím R: không tự tra khi yên
var gun_out := false             # súng rút bằng phím 2, cầm sẵn trên tay (chuột trái: giơ lên bắn nhanh)
var _snap_t := 0.0               # đang giơ súng bắn nhanh: tính như đang giữ ngắm
var _slash_q := false            # bấm chém trong lúc đang rút: rút xong chém liền
var _shot_q := false             # bấm bắn trong lúc tay đang lấy súng
var _atk_hold := false           # nhát chém chờ tay phải cất súng, cầm lại kiếm
var loading := false             # đang diễn nạp đạn (đi chậm)
var _load_k0 := -1.0             # nạp đạn: phần thời gian đã trôi lúc bắt đầu diễn (-1 = chưa diễn)
var _load_a0 := 0.0
var deed: HandDeed               # việc tay đang làm: mở rương, nhặt đồ, mở cửa, cạy khoá...
var _load_wait := 0.0            # vừa bị ngắt: chờ yên chừng này mới cúi xuống nạp tiếp


func _ready() -> void:
	# Chạy sau tàu trong mỗi bước vật lý: tàu dời chỗ xong mới đẩy người ra khỏi vỏ.
	process_physics_priority = 10
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(58.0)   # đi được trên mái ngói
	floor_snap_length = 0.6
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)

	human = Human.create(Wardrobe.look())
	add_child(human)
	human.acts().sway(true)
	deed = HandDeed.new(self)

	pivot = Node3D.new()
	pivot.position = Vector3(0, 1.55, 0)
	add_child(pivot)
	arm = SpringArm3D.new()
	arm.spring_length = 4.6
	arm.collision_mask = 1
	arm.margin = 0.3
	pivot.add_child(arm)
	camera = Camera3D.new()
	camera.far = 7000.0
	camera.near = 0.12
	camera.fov = 65.0
	arm.add_child(camera)
	_world_parent = get_parent()
	set_active(false)


# ---------- Giao diện "chiến binh" dùng chung với Fighter ----------

## Dưới boong là một "không gian" khác: lính trên boong không thấy, không chém xuyên sàn.
func space_key() -> int:
	if ship == null:
		return 0
	# Còn bám ngoài mạn thì chưa ở "trong" tàu: lính trên boong không thấy, không chém tới.
	if level == "hull":
		return ship.get_instance_id() | (1 << 61)
	return -ship.get_instance_id() if level == "hold" else ship.get_instance_id()


func space_pos() -> Vector3:
	return local if ship != null else global_position


## Độ dễ bị nhìn thấy: 1 = bình thường; cúi thì khó thấy hơn; cúi trong bụi gần như vô hình.
func visibility() -> float:
	if hidden:
		return 0.0
	var k := Wardrobe.mult("kin", false)
	if crouching:
		return (0.1 if in_bush else 0.5) * k
	return (1.25 if _sprinting else 1.0) * k * (1.0 - 0.85 * blend)


## Bán kính tiếng động (mét).
func noise() -> float:
	if hidden:
		return 0.0
	if _atk_t >= 0.0:
		return 6.0
	if not _moving or crouching:
		return 0.0
	return 11.0 if _sprinting else 5.0


func facing_dir() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))


func hurt(dmg: float, attacker: Node, kind: String) -> void:
	if not alive or rolling:
		return
	if kind == "sword" and blocking and attacker != null:
		var to: Vector3 = (attacker.call("space_pos") as Vector3) - space_pos()
		to.y = 0.0
		if facing_dir().dot(to.normalized()) > 0.1:
			Sfx.play("sword_clash", global_position)
			attacker.call("stagger", 1.0)
			SwordFeel.jolt(human)
			FX.clang(world, global_position + Vector3(0, 1.3, 0) + to.normalized() * 0.55)
			FX.hit_stop(0.08)
			FX.kick(0.012, 0.022)
			return
	hp -= dmg
	_regen_cd = 7.0
	break_act()
	_next_act = Callable()
	if _throw_t > 0.0:
		_throw_t = 0.0
		_act_t = 0.0
	if _heal_t > 0.0:
		# Bị đánh giữa chừng: bỏ dở, món đồ còn nguyên.
		_heal_t = 0.0
		_act_t = 0.0
	Sfx.play("hurt", global_position)
	world.call("on_player_hurt", attacker, dmg, kind)
	if hp <= 0.0:
		hp = 0.0
		alive = false
		human.drop_weapon()
		_die_here()
		world.call("on_player_died")
	elif level == "swim":
		SwordFeel.jolt(human)           # đang nằm bơi: giật mình một nhịp, không đứng thẳng dậy ôm ngực
	elif _atk_t < 0.0 and _act_t <= 0.0:
		human.restart(Human.A_HIT, 0.05)
		_act_t = 0.25


func stagger(_t := 0.0) -> void:
	pass


## Camera không lắc theo cả thân tàu: khử gần hết độ nghiêng và một phần độ chúi. Chỉ xoay tại chỗ
## (không dời camera) nên không làm camera chui qua vách hay boong.
func _level_cam() -> void:
	if ship == null or level == "swim" or level == "land":
		return
	var tilt := ship.visual.global_basis
	var right_now := camera.global_basis.x
	camera.rotate_object_local(Vector3.BACK, -asin(clampf(right_now.y, -0.5, 0.5)) * 0.85)
	var look := Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch) * Vector3.FORWARD
	var up_err := asin(clampf((tilt * look).y, -1.0, 1.0)) - asin(clampf(look.y, -1.0, 1.0))
	camera.rotate_object_local(Vector3.RIGHT, -clampf(up_err, -0.3, 0.3) * 0.6)


## Sóng lớn đập: chao người lùi vài bước theo hướng nước xô (away: toạ độ thân tàu); heavy = ngã hẳn.
func sea_lurch(away: Vector3, k: float, heavy: bool) -> void:
	if not active or not alive or ship == null or not (level in ["deck", "hold"]) or not climb.is_empty() \
			or not _on_floor or rolling or _down_t > 0.0 or work_anim != "" or ship.bracing or bool(world.get("gun_aim_view")):
		return
	if heavy and level == "deck":
		blast_hit(ship.visual.to_global(local - away * 2.0), 0.0, 0.5)
		return
	var np := ShipLayout.walk(ship.prof, ship.obstacles, ship.built.get("obstacles_hold", []), local,
		Vector2(away.x, away.z) * 0.7 * clampf(k, 0.0, 1.0), true, false)
	local = Vector3(np.x, np.y, np.z)
	position = local
	if _atk_t < 0.0 and _act_t <= 0.0 and k > 0.35:
		human.restart(Human.A_HIT, 0.1)
		_act_t = 0.3


## Ngã sóng soài rồi lồm cồm bò dậy (sức nổ, sóng đánh, rơi quá cao).
func _knock_down() -> void:
	_down_t = Fighter.KNOCK_T + Fighter.GETUP_T
	_act_t = _down_t
	_atk_t = -1.0
	rolling = false
	break_act()
	human.set_weapon("none", false, true)
	human.set_upper("", 0.0)
	human.restart("u2/Hit_Knockback", 0.08)
	_lay(LayBody.DOWN)
	get_tree().create_timer(Fighter.KNOCK_T, false).timeout.connect(func() -> void:
		if alive and _down_t > 0.0:
			human.restart("u2/LayToIdle", 0.15))


## Sóng xung kích vụ nổ đánh tới (from: tâm nổ, toàn cục; k: 0..1, 1 = sát tâm nổ): bị thương và bị hất ra xa.
func blast_hit(from: Vector3, dmg: float, k: float) -> void:
	if not active or not alive:
		return
	if dmg >= 1.0:
		hurt(dmg, null, "blast")
	if not alive or k <= 0.05:
		return
	if k > 0.45 and level in ["deck", "hold", "land"]:
		_knock_down()
	var away := global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else facing_dir()
	if k > 0.45 and level in ["wall", "hull", "climb"] and str(climb.get("kind", "")) != "gangway":
		# Đang bám thang, vách, mạn tàu: sức nổ giật văng khỏi chỗ bám.
		if ship != null:
			_leave_ship(away * 4.0 * k + Vector3.UP * 1.5)
		else:
			_drop_off(away * 4.0 * k + Vector3.UP * 1.5)
		climb = {}
		_rungs = null
		_set_pose("")
		return
	match level:
		"deck", "hold":
			if ship == null:
				return
			var la := ship.visual.global_basis.inverse() * away
			var np := ShipLayout.walk(ship.prof, ship.obstacles, ship.built.get("obstacles_hold", []), local, Vector2(la.x, la.z) * 1.8 * k, true, false)
			local.x = np.x
			local.z = np.z
			if level == "deck" and _on_floor and ShipLayout.stair_at(ship.prof, local).is_empty() and not ShipLayout.in_cabin(ship.prof, local):
				# Bị hất bật lên khỏi boong (vẫn ở trong lan can).
				_vy = 2.5 + 3.5 * k
				_on_floor = false
				_fall_top = local.y
			else:
				local.y = np.y
			position = local
		"land":
			velocity += away * 8.0 * k + Vector3.UP * 4.0 * k
		"swim":
			velocity += away * 3.0 * k


# ---------- Vào / ra các không gian ----------

func set_active(on: bool) -> void:
	active = on
	visible = on
	set_physics_process(on)
	if not on:
		collision_layer = 0
		collision_mask = 0
		if ship != null:
			_to_world()
	else:
		camera.current = true


func _to_world() -> void:
	var g := global_position
	if get_parent() != _world_parent:
		reparent(_world_parent, false)
	ship = null
	level = "land"
	rotation = Vector3.ZERO
	global_position = g


# ---------- Chết ở chỗ không nằm được: đang bám thang, vách, mạn tàu, đu dây, đang nhảy, đang bơi ----------

var _corpse := ""              # "" = ngã nằm tại chỗ; "roi" = đang rơi; "noi" = nổi trên nước
var _corpse_v := 0.0


func _die_here() -> void:
	_corpse = ""
	_heal_t = 0.0
	_stab = {}
	_throw_t = 0.0
	human.set_upper("", 0.0)
	var on_ship := ship != null and is_instance_valid(ship)
	if level in ["swim", "dive"]:
		_corpse = "noi"
		_dive = {}
		level = "swim"
		_go_limp()
		return
	if level in ["deck", "hold", "land"] and _on_floor and _rail.is_empty() and _hop_t < 0.0 and _yank_t < 0.0:
		human.restart(Human.A_DEATH, 0.1, 1.2)
		_lay(LayBody.DEAD)
		return
	# Buông tay: ngả ra khỏi chỗ đang bám rồi rơi tự do.
	var back := -facing_dir()
	var hung := level in ["wall", "hull", "climb", "mantle"]
	if level == "swing":
		_let_go_rope()
	_yank_t = -1.0
	human.set_yank(0.0)
	_hop_t = -1.0
	_rail = {}
	_corpse = "roi"
	_corpse_v = _vy if on_ship and level == "deck" else (velocity.y if level == "land" else 0.0)
	if on_ship and level != "deck":
		back = (ship.visual.global_transform.basis * back).normalized()
		_leave_ship(back * (1.3 if hung else 0.3))
	elif not on_ship and level != "land":
		_drop_off(back * (1.3 if hung else 0.3))
	climb = {}
	_rungs = null
	_mantle = {}
	_swing = {}
	_plunge = {}
	_ease_t = 0.0
	_set_pose("")
	human.play(Human.A_JUMP, 0.25, 0.6)


## Mỗi bước vật lý khi đã chết: rơi cho tới lúc chạm đất / boong / nước, hoặc nổi lềnh bềnh.
func _corpse_step(delta: float) -> void:
	if _corpse == "roi":
		_corpse_v = maxf(_corpse_v - GRAV * delta, -30.0)
		human.rotation.x = move_toward(human.rotation.x, -0.55, delta * 0.9)
		if ship != null:
			# Bị hạ lúc đang nhảy trên boong.
			var fy := ShipLayout.floor_y(ship.prof, local.x, local.z)
			local.y = maxf(fy, local.y + _corpse_v * delta)
			position = local
			if local.y <= fy:
				_corpse_down()
			return
		velocity.y = _corpse_v
		move_and_slide()
		var p := global_position
		if _catch_deck() or is_on_floor():
			_corpse_down()
		elif p.y < Waves.height(p.x, p.z) - 0.6:
			_corpse = "noi"
			level = "swim"
			_corpse_v *= 0.35
			FX.splash(world, Vector3(p.x, Waves.height(p.x, p.z), p.z), clampf(-velocity.y / 14.0, 0.3, 1.0))
			Sfx.play("splash", p, 0.0)
			_go_limp()
	elif _corpse == "noi":
		# Nằm ngửa, dập dềnh theo sóng; đang chìm sâu thì nổi lên dần.
		var q := global_position
		var goal := Waves.height(q.x, q.z) - 0.24
		_corpse_v = lerpf(_corpse_v, clampf((goal - q.y) * 1.6, -1.2, 1.2), 1.0 - exp(-2.5 * delta))
		global_position.y = q.y + _corpse_v * delta
		human.rotation.x = lerp_angle(human.rotation.x, sin(Time.get_ticks_msec() * 0.0011) * 0.05, 1.0 - exp(-1.8 * delta))
		human.position = human.position.lerp(Vector3.ZERO, 1.0 - exp(-1.8 * delta))


static var afloat := Vector4.ZERO         # đang bơi / lội: giữa thân và bán kính, cho mặt nước (ocean.gdshader)
static var afloat_floor := -100.0


func _mark_afloat() -> void:
	afloat = Vector4.ZERO
	if ship != null or not level in ["swim", "land"]:
		return
	var p := global_position
	if p.y > Waves.height(p.x, p.z):
		return
	afloat = Vector4(p.x, p.y + 1.0, p.z, 1.3)
	afloat_floor = float(world.call("terrain_height", p)) + 0.12


## Chết dưới nước: buông xuôi lật ngửa ra ngay từ dáng đang bơi, không đứng dậy rồi mới ngã.
func _go_limp() -> void:
	human.restart(Human.A_DEATH, 1.3, 1.0)
	human.anim.seek(human.length(Human.A_DEATH) * 0.92, true)


func _corpse_down() -> void:
	_corpse = ""
	_on_floor = true
	velocity = Vector3.ZERO
	yaw = human.rotation.y
	_ease_human(0.18)
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO
	Sfx.play("body_fall", global_position, 0.0)
	human.restart(Human.A_DEATH, 0.12, 1.5)
	human.anim.seek(human.length(Human.A_DEATH) * 0.35, true)       # đã đổ người giữa không trung: chỉ còn phần đập xuống
	_lay(LayBody.DEAD)


## Sắp nằm xuống: chọn hướng và chỗ không lấn đồ, tường, xác khác.
func _lay(pose: Array) -> void:
	if not (level in ["deck", "hold", "land"]):
		return
	var at := local if ship != null else global_position
	var r := LayBody.find(world, self, ship if level != "land" else null, at, human.rotation.y, pose)
	set_meta("lay", r.pts)
	_lay_to = r
	_lay_from = at
	_lay_yaw = human.rotation.y
	_lay_k = 0.0


func _lay_step(delta: float) -> void:
	if _lay_to.is_empty():
		return
	_lay_k = minf(1.0, _lay_k + delta / Fighter.LAY_T)
	var at := _lay_from.lerp(_lay_to.pos, _lay_k)
	if level == "land":
		global_position = at
	else:
		local = at
		position = at
	human.rotation.y = lerp_angle(_lay_yaw, float(_lay_to.yaw), _lay_k)
	if _lay_k >= 1.0:
		_lay_to = {}


func revive() -> void:
	_lay_to = {}
	_corpse = ""
	_rail = {}
	_stab = {}
	_throw_t = 0.0
	_heal_t = 0.0
	_sink_t = 0.0
	if has_meta("lay"):
		remove_meta("lay")
	alive = true
	hp = max_hp
	armed = false
	aiming = false
	rolling = false
	crouching = false
	underwater = false
	breath = 1.0
	_dive = {}
	_mantle = {}
	_swing = {}
	if _rope != null:
		_rope.visible = false
	_set_pose("")
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO
	_atk_t = -1.0
	_act_t = 0.0
	by_hand = false
	human.drop_act()
	human.set_weapon("none", true)
	human.play(Human.A_IDLE, 0.0)


## Đặt nhân vật xuống đất liền.
func place(pos: Vector3, look_yaw: float) -> void:
	_to_world()
	collision_layer = 4
	collision_mask = 1
	global_position = pos
	velocity = Vector3.ZERO
	cam_yaw = look_yaw
	cam_pitch = -0.25
	yaw = look_yaw + PI
	last_safe = pos
	_fall_top = pos.y
	climb = {}
	_apply_cam(1.0)


## Thả nhân vật xuống nước tại pos (toàn cục) và chuyển sang bơi.
func enter_water(pos: Vector3, look_yaw := 0.0, keep_cam := false) -> void:
	_to_world()
	collision_layer = 4
	collision_mask = 1
	level = "swim"
	global_position = pos
	velocity = Vector3.ZERO
	armed = false
	aiming = false
	crouching = false
	rolling = false
	climb = {}
	_dive = {}
	free_hands()
	if not keep_cam:
		cam_yaw = look_yaw
		cam_pitch = -0.2
		yaw = look_yaw + PI


## Nhảy từ tàu xuống biển: bay theo đường cong tới điểm to (toàn cục, trên mặt nước) rồi chuyển sang bơi.
func dive_to(to: Vector3) -> void:
	var g := global_position
	var cam_g := pivot.global_rotation.y
	_to_world()
	collision_layer = 0
	collision_mask = 0
	level = "dive"
	cam_yaw = cam_g
	var h := maxf(0.0, g.y - to.y)
	_dive = {"from": g, "to": to, "t": 0.0, "dur": 0.45 + sqrt(h) * 0.22, "arc": 1.2 + h * 0.08}
	var flat := to - g
	flat.y = 0.0
	if flat.length() > 0.1:
		yaw = atan2(flat.x, flat.z)
	human.play(Human.A_JUMP, 0.1)


## Đưa nhân vật lên một con tàu, tại vị trí cục bộ lpos.
func enter_ship(s: Ship, lpos: Vector3, lvl := "deck", look_yaw := 0.0) -> void:
	collision_layer = 0
	collision_mask = 0
	if get_parent() != s.visual:
		reparent(s.visual, false)
	ship = s
	level = lvl
	if lvl == "deck":
		lpos = ShipLayout.off_hole(s.prof, lpos)
	local = lpos
	position = lpos
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	_vy = 0.0
	_on_floor = true
	_fall_top = lpos.y
	cam_yaw = look_yaw
	yaw = look_yaw + PI
	climb = {}
	_apply_cam(1.0)


## Gắn vào tàu (đáp xuống boong / bám mạn) mà vẫn giữ hướng camera đang nhìn.
func _attach_ship(s: Ship, lpos: Vector3, lvl: String) -> void:
	var wc := pivot.global_rotation.y
	var wyaw := yaw + (ship.visual.global_rotation.y if ship != null else 0.0)
	collision_layer = 0
	collision_mask = 0
	if get_parent() != s.visual:
		reparent(s.visual, false)
	ship = s
	level = lvl
	if lvl == "deck":
		lpos = ShipLayout.off_hole(s.prof, lpos)
	local = lpos
	position = lpos
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	_vy = 0.0
	var sy := s.visual.global_rotation.y
	cam_yaw = wc - sy
	yaw = wyaw - sy
	climb = {}
	world.call("on_boarded_ship", s)


## Rời tàu (nhảy qua lan can, buông tay khỏi mạn): bay ra ngoài với vận tốc toàn cục vel.
func _leave_ship(vel: Vector3) -> void:
	var s := ship
	var g := global_position
	var wc := pivot.global_rotation.y
	var wyaw := yaw + (s.visual.global_rotation.y if s != null else 0.0)
	_to_world()
	global_position = g
	collision_layer = 4
	collision_mask = 1
	cam_yaw = wc
	yaw = wyaw
	velocity = vel + (s.velocity if s != null else Vector3.ZERO)
	level = "land"
	_on_floor = false
	_fall_top = g.y
	_wall_cd = 0.25
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO
	if s != null:
		world.call("on_left_ship", s)


## Nhảy sang boong tàu khác (áp mạn).
func hop_to_ship(s: Ship, dest: Vector3) -> void:
	var g := global_position
	var cam_g := pivot.global_rotation.y
	reparent(s.visual, false)
	ship = s
	level = "deck"
	rotation = Vector3.ZERO
	_hop_from = s.visual.to_local(g)
	_hop_to = dest
	_hop_t = 0.0
	local = _hop_from
	position = local
	cam_yaw = cam_g - s.visual.global_rotation.y
	cam_pitch = -0.65   # nhìn từ trên cao để lan can hai tàu không che mất nhân vật
	human.play(Human.A_JUMP, 0.1)


## Bắt đầu leo thang. kind = "mast" (dây chằng cột buồm, toạ độ cục bộ tàu), "tower" (toàn cục), "gangway" (cầu ván ra bến).
## a, b: chân và đầu thang; extra.ladder: bản ghi bậc thang (LadderLine), extra.over / exit_top / exit_base: chỗ bước ra.
func start_climb(a: Vector3, b: Vector3, kind: String, from_top := false, extra := {}) -> void:
	climb = {"a": a, "b": b, "kind": kind, "u": 1.0 if from_top else 0.0, "extra": extra, "moves": [], "stage": "in", "v": 0.0}
	climb["u0"] = climb["u"]
	if kind == "tower":
		_to_world()
		collision_layer = 0
		collision_mask = 0
		velocity = Vector3.ZERO
	level = "climb"
	armed = false
	aiming = false
	crouching = false
	free_hands()
	if kind == "gangway":
		var flat := b - a
		yaw = atan2(flat.x, flat.z) + (PI if from_top else 0.0)
		return
	var line := LadderLine.of(a, b, kind, extra, ship.prof if ship != null else {})
	climb["line"] = line
	climb["moves"] = _climb_in(line, from_top)
	# Thang trong hải đăng: mặt người quay vào vách, camera đứng phía giữa phòng.
	if extra.has("face"):
		cam_yaw = float(extra.face) + PI


## Bước lên xà mũi: đi dọc xà ra quá mũi tàu, hẹp và chòng chành, A/D giữ thăng bằng, nghiêng quá thì rơi xuống biển.
func start_sprit() -> void:
	level = "sprit"
	sprit_s = 0.35
	sprit_lean = 0.0
	_wob = 0.0
	armed = false
	aiming = false
	crouching = false
	rolling = false
	free_hands()
	Game.say(Loc.t("Xà mũi hẹp: W/S đi, A/D giữ thăng bằng."))


func _do_sprit(delta: float, move: Vector3, blocked: bool) -> void:
	var p: Dictionary = ship.prof
	var b := ShipLayout.bowsprit(p)
	var out: Vector3 = b.out
	var dir: Vector3 = b.dir
	var end := out.distance_to(b.cap) - 0.5
	var walking := absf(move.z) > 0.3
	sprit_s = minf(sprit_s - move.z * (1.7 if _sprinting else 1.1) * delta, end)
	if sprit_s <= 0.0:
		level = "deck"
		local = ShipLayout.move_on_deck(p, ship.obstacles, Vector3(0.7, out.y, out.z + 0.3), Vector2.ZERO)
		position = local
		human.rotation = Vector3(0, yaw, 0)
		_vy = 0.0
		_on_floor = true
		_fall_top = local.y
		return
	# Đứng yên thì tự lấy lại thăng bằng; đang đi (nhất là chạy, tàu chạy nhanh) thì dễ đổ.
	_wob = lerpf(_wob, randf_range(-1.0, 1.0) * 2.2, minf(1.0, delta * 3.0))
	var rough := 0.25 + absf(ship.speed) / maxf(ship.max_speed(), 1.0) * 0.35
	if walking:
		rough += 1.0 if _sprinting else 0.5
	sprit_lean += (sprit_lean * (0.6 if walking else -0.8) + _wob * rough) * delta + move.x * 1.8 * delta
	local = out + dir * sprit_s + Vector3(0.0, float(b.r), 0.0)
	position = local
	_on_floor = true
	_fall_top = local.y
	if absf(sprit_lean) > 1.0 or (not blocked and Input.is_action_just_pressed("jump")):
		var side := signf(sprit_lean) if sprit_lean != 0.0 else 1.0
		if absf(sprit_lean) > 1.0:
			Game.say(Loc.t("Trượt chân rơi khỏi xà mũi!"))
		var away := (ship.visual.global_transform.basis.x * side).normalized()
		local.x = side * (float(b.r) + 0.45)
		position = local
		_leave_ship(away * 1.8 + Vector3.UP * 1.2)


func look(dx: float, dy: float) -> void:
	var ls: Vector2 = Settings.look_scale()
	dx *= ls.x
	dy *= ls.y
	var sens := 0.0020 if aiming else 0.0032
	cam_yaw -= dx * sens
	cam_pitch = clampf(cam_pitch - dy * sens, -1.25, 0.9)


# ---------- Hành động ----------

## Tay đang rảnh để rút / tra vũ khí.
func can_arm() -> bool:
	return alive and _down_t <= 0.0 and _heal_t <= 0.0 and work_anim == "" and not deed.on and level in ["land", "deck", "hold", "top"]


## Phím R: rút kiếm ra cầm sẵn / tra vào vỏ.
func toggle_blade() -> void:
	if not can_arm() or _atk_t >= 0.0 or rolling:
		return
	break_act()
	armed = not armed
	by_hand = armed
	if armed:
		crouching = false
	_calm_t = 0.0


## Phím 2: rút súng đang mang ra cầm sẵn / cất đi.
func toggle_gun() -> void:
	if not can_arm() or _atk_t >= 0.0 or rolling or aiming:
		return
	break_act()
	gun_out = not gun_out
	if gun_out:
		armed = false
		by_hand = false


## Có kẻ đang đánh nhau với mình trong tầm r.
func foe_fighting(r: float) -> bool:
	for c_v in world.call("foes_of", self):
		if is_instance_valid(c_v) and (not (c_v is Fighter) or (c_v as Fighter).state == "combat") \
				and space_pos().distance_to((c_v as Node).call("space_pos")) < r:
			return true
	return false


## Chuột trái khi không ngắm: kiếm còn trong vỏ thì rút (kẻ địch áp sát thì rút chém luôn một nhịp), đang cầm thì chém.
## Bấm tiếp trong lúc đang rút: rút xong là chém.
func slash() -> void:
	if gun_out and can_arm() and (reload_t <= 0.0 or not foe_fighting(CUT_R)):
		if reload_t <= 0.0:
			_snap_t = 0.55
			_shot_q = true
	elif not can_arm():
		attack()
	elif human.armed_now() == "sword" and not human.swapping() or foe_fighting(CUT_R):
		attack()
	elif human.weapon == "sword" and human.swapping():
		_slash_q = true
	elif _act_t <= 0.0 and not rolling:
		break_act()
		armed = true
		crouching = false
		_calm_t = 0.0
		human.set_weapon("sword")


## Chuột trái khi đang ngắm: súng chưa lên tới tay thì đợi, vừa lên là nổ.
func trigger() -> void:
	if human.armed_now() == "pistol" and not human.swapping():
		shoot()
	elif reload_t <= 0.0:
		_shot_q = true


func attack() -> void:
	if not alive or _atk_t >= 0.0 or rolling or level in ["swim", "climb", "dive", "wall", "hull", "mantle", "swing"] or _act_t > 0.0:
		return
	if not armed and fists.is_valid() and fists.call():
		return       # trong quán, tay không: đấm (scripts/tavern_brawl.gd)
	break_act()
	armed = true
	aiming = false
	crouching = false
	_calm_t = 0.0
	_atk_t = 0.0
	_atk_hit = false
	_slash_q = false
	_combo = (_combo + 1) % _moves().size() if _combo_t > 0.0 else 0
	_combo_t = 1.15
	spend(SWING_COST)
	# Kiếm còn trong vỏ: tay kéo kiếm ra ngay trong đà vung (lưỡi ra khỏi vỏ trước lúc chạm). Đang cầm súng: cất súng đã.
	_atk_hold = human.armed_now() == "pistol"
	human.set_weapon("sword", false, true)
	if human.swapping():
		human.act.speed = 1.9
	_swing_anim()
	# Tự xoay về phía kẻ địch gần nhất.
	var foe := _nearest_foe(3.6)
	if foe != null:
		var to: Vector3 = (foe.call("space_pos") as Vector3) - space_pos()
		yaw = atan2(to.x, to.z)


func _swing_anim() -> void:
	var swing := _moves()[mini(_combo, _moves().size() - 1)]
	human.restart(swing, 0.08, float(Human.STRIKE[swing]) / SWING_HIT * float(_blade().rate))


## Đà, trọng tâm, mắt nhìn đối thủ lúc cầm kiếm (SwordFeel).
func _sword_feel(delta: float) -> void:
	if _atk_t >= 0.0 and not _atk_hold and alive:
		SwordFeel.strike(human, _atk_t / SWING_HIT, _moves()[mini(_combo, _moves().size() - 1)], 0.0 if _moving else 1.0)
	elif blocking and alive and human.armed_now() == "sword":
		SwordFeel.brace(human, 0.0 if _moving else 1.0)
	else:
		SwordFeel.rest(human)
	_eye_t -= delta
	if _eye_t <= 0.0:
		_eye_t = 0.2
		_eye = _nearest_foe(8.0) as Node3D if alive and _down_t <= 0.0 and human.armed_now() == "sword" and level in ["land", "deck", "hold"] else null
		if _eye is Fighter and (_eye as Fighter).state in ["surrender", "sleep"]:
			_eye = null
	SwordFeel.eye(human, _eye)


var _eye: Node3D = null
var _eye_t := 0.0


func shoot() -> void:
	if not alive or reload_t > 0.0 or not aiming or _act_t > 0.0 or level == "swim" or level == "dive":
		return
	if human.armed_now() != "pistol":
		human.set_weapon("pistol", true)       # gọi thẳng từ mã (kịch bản): khỏi đợi động tác lấy súng
	_shot_q = false
	if not Bullets.spend(Game.gun):
		_act_t = 0.3
		Sfx.play("load_cock", global_position, -4.0)
		var other := Bullets.next(Game.gun)
		if other != "":
			Game.say(tr("Hết đạn loại này: chuyển sang %s (còn %d viên).") % [tr(str(Bullets.INFO[other].name)).to_lower(), Bullets.count(other)])
		else:
			Game.say(tr("Hết sạch đạn cho %s. Ghé cảng, tab Vũ khí mua thêm.") % tr(str(_gun().name)).to_lower())
		return
	var gun := _gun()
	var load := Bullets.stats(Game.gun, gun)
	if (Game.gun == "sung_hai_nong" or Game.gun == "sung_ngan" and Economy.level("gear", "sung") >= 1) and _barrel == 0:
		_barrel = 1
		reload_full = 0.35
	else:
		_barrel = 0
		reload_full = float(gun.reload) * Economy.reload_mult()
	reload_t = reload_full
	_load_k0 = -1.0
	_load_a0 = 0.0
	_load_wait = 0.0
	_act_t = 0.45
	human.set_lock(false)
	human.restart(Human.A_PISTOL_SHOOT, 0.03)
	human.kick()
	var dir := -camera.global_transform.basis.z
	FX.pistol_smoke(world, human.muzzle_position(), dir)
	FX.kick(0.03 if bool(gun.two) else 0.022, randf_range(-0.008, 0.008))
	Sfx.play("musket" if bool(gun.two) else "pistol", global_position, 1.0)
	for i in int(load.pellets):
		var d := dir
		var spread: float = load.spread
		if spread > 0.0:
			d = d.rotated(camera.global_transform.basis.x, randf_range(-spread, spread)).rotated(Vector3.UP, randf_range(-spread, spread))
		# Camera đứng sau lưng vài mét nên cộng thêm vào tầm.
		var end: Vector3 = world.call("player_shot", camera.global_position, d.normalized(), float(load.dmg) * Wardrobe.mult("sung"), float(load.range) + 2.0)
		FX.tracer(world, human.muzzle_position(), end)


## Đổi súng: khẩu mới phải lên cò (hoặc nạp nốt phần còn thiếu) rồi mới bắn được.
func gun_changed() -> void:
	break_act()
	# Đổi súng không bỏ qua được thời gian nạp.
	reload_full = maxf(reload_t, 1.2)
	reload_t = reload_full
	_load_k0 = -1.0
	_load_a0 = 0.87 if reload_full < 1.25 else 0.0
	_barrel = 0


## Cần rảnh cả hai tay (leo, bơi, đu dây, băng bó...): tra kiếm / cất súng thật nhanh, việc đang làm dở thì bỏ.
func free_hands() -> void:
	armed = false
	aiming = false
	by_hand = false
	_slash_q = false
	_shot_q = false
	break_act()
	human.set_weapon("none", false, true)


## Bỏ dở việc tay đang làm (nạp đạn, mở rương, cạy khoá). Rút / tra vũ khí thì cứ làm nốt.
func break_act() -> void:
	loading = false
	_load_wait = 0.6
	if deed.on:
		deed.stop()
	if human.act != null and human.act.busy() and not human.swapping():
		human.act.cancel(0.12)


## Nạp đạn bằng tay: chỉ tính giờ khi thật sự đang nạp. Đứng yên hoặc đi chậm thì tự nạp; chạy, lăn, chém, đỡ, bị đánh thì
## ngừng, yên lại thì làm tiếp từ chỗ dở. Giữ ngắm khi súng rỗng là ưu tiên nạp dù địch ở gần.
func _do_load(delta: float, moving: bool) -> void:
	if reload_t <= 0.0:
		loading = false
		return
	if _load_k0 < 0.0 and _act_t > 0.0 and aiming:
		reload_t = maxf(0.0, reload_t - delta)        # súng còn đang giật: tính vào thời gian nạp như cũ
		if reload_t <= 0.0:
			human.set_lock(true)
		return
	if not _on_floor or rolling or _atk_t >= 0.0 or blocking or _sprinting or _act_t > 0.0 or not can_arm():
		if loading:
			break_act()
		_load_wait = 0.6
		return
	if not loading:
		_load_wait = maxf(0.0, _load_wait - delta)
		if not aiming and (_load_wait > 0.0 or armed or moving and _load_k0 >= 0.0 or foe_fighting(LOAD_CLEAR)):
			return
		loading = true
	if human.weapon != "pistol" or human.armed_now() != "pistol" or human.swapping():
		return                                          # _update_anim đang cho tay lấy súng
	if human.arms().melee_at == "L":
		armed = false
		human.stow_left()
		return
	var k := 1.0 - reload_t / reload_full
	if _load_k0 < 0.0:
		_load_k0 = k
	var act := human.acts()
	var at := _load_a0 + (1.0 - _load_a0) * (k - _load_k0) / maxf(0.01, 1.0 - _load_k0)
	# Khom xuống / đứng dậy giữa chừng thì đổi thế cầm rồi làm tiếp đúng chỗ đang dở.
	if act.name() != "reload" or bool(act.def.get("low", false)) != crouching:
		act.start(ActDefs.load_gun(human, reload_full, crouching))
		act.paused = true
		if at > 0.01:
			act.def["in"] = 0.22
			act.mute = true
			act.seek(at)
			act.mute = false
	reload_t = maxf(0.0, reload_t - delta)
	act.seek(at + (1.0 - _load_a0) * delta / (reload_full * maxf(0.01, 1.0 - _load_k0)))
	if reload_t <= 0.0:
		act.seek(1.0)
		act.paused = false
		loading = false


func _moves() -> Array[String]:
	return COMBO_2 if Weapons.pair(Game.melee) else COMBO


func _blade() -> Dictionary:
	return Weapons.MELEE[Game.melee]


func _gun() -> Dictionary:
	return Weapons.GUNS[Game.gun]


## Lao từ trên cao xuống hạ gục (T1): bay theo cung tới sau lưng mục tiêu, không mất máu vì rơi.
func drop_kill(targets: Array) -> void:
	if not alive or level == "plunge" or targets.is_empty():
		return
	var to: Vector3 = (targets[0] as Node3D).global_position - global_position
	var flat := Vector3(to.x, 0, to.z).normalized()
	yaw = atan2(flat.x, flat.z)
	_plunge = {"a": global_position, "b": (targets[0] as Node3D).global_position - flat * 0.5, "t": 0.0,
		"dur": clampf(0.3 + absf(to.y) * 0.035, 0.35, 0.7), "targets": targets}
	level = "plunge"
	climb = {}
	velocity = Vector3.ZERO
	collision_layer = 4
	collision_mask = 1
	armed = false
	aiming = false
	blocking = false
	crouching = false
	rolling = false
	_atk_t = -1.0
	break_act()
	human.set_weapon("sword", false, true)
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO
	human.restart(Human.A_SWORD_ATTACK, 0.1, 0.9)


func _do_plunge(delta: float) -> void:
	_plunge["t"] = float(_plunge["t"]) + delta / float(_plunge["dur"])
	var k := clampf(float(_plunge["t"]), 0.0, 1.0)
	var a: Vector3 = _plunge["a"]
	var b: Vector3 = _plunge["b"]
	# Ngang đi đều, dọc rơi nhanh dần sau một nhịp bật lên.
	var p := a.lerp(b, k)
	p.y = lerpf(a.y, b.y, k * k) + sin(k * PI) * 0.7
	global_position = p
	if k < 1.0:
		return
	level = "land"
	_on_floor = true
	_fall_top = p.y
	_act_t = 0.5
	Sfx.play("jump_land", p, -4.0)
	for t_v in _plunge["targets"]:
		if is_instance_valid(t_v):
			(t_v as Node).call("hurt", 9999.0, self, "stealth")
	_plunge = {}


const STAB_T := 0.30           # từ lúc bấm tới lúc lưỡi kiếm tới người (s)
var _stab: Dictionary = {}     # đang đâm lén: {f, t, low}


## Hạ gục lén một kẻ địch chưa phát hiện mình: bước tới sát sau lưng rồi đâm; nó chỉ gục khi lưỡi kiếm tới nơi.
func stealth_kill(target: Node) -> void:
	if not alive or _act_t > 0.0 or not _stab.is_empty():
		return
	var to: Vector3 = (target.call("space_pos") as Vector3) - space_pos()
	yaw = atan2(to.x, to.z)
	var low := crouching
	crouching = false
	break_act()
	human.set_weapon("sword", false, true)
	if human.swapping():
		human.act.speed = 2.2
	if HandDeed.instant:
		_act_t = 0.7
		human.restart(Human.A_SWORD_ATTACK, 0.05, 2.4)
		target.call("hurt", 9999.0, self, "stealth")
		return
	_act_t = 0.85
	human.restart(Human.A_SWORD_ATTACK, 0.08, float(Human.STRIKE[Human.A_SWORD_ATTACK]) / STAB_T)
	_stab = {"f": target, "t": 0.0, "low": low}


## Trả hướng bước (dài 1 = đi với tốc độ _stab_v).
func _do_stab(delta: float) -> Vector3:
	var f: Variant = _stab["f"]
	var t0: float = _stab["t"]
	_stab["t"] = t0 + delta
	var out := Vector3.ZERO
	_stab_v = 0.0
	if t0 < STAB_T and is_instance_valid(f) and bool((f as Node).get("alive")):
		var to: Vector3 = ((f as Node).call("space_pos") as Vector3) - space_pos()
		to.y = 0.0
		yaw = lerp_angle(yaw, atan2(to.x, to.z), 1.0 - exp(-20.0 * delta))
		if to.length() > 0.95:
			_stab_v = minf((to.length() - 0.95) / maxf(STAB_T * 0.8 - t0, delta), 6.5)
			out = to.normalized()
		if float(_stab["t"]) >= STAB_T:
			(f as Node).call("hurt", 9999.0, self, "stealth")
	if float(_stab["t"]) >= 0.85:
		crouching = bool(_stab["low"])         # đang rón rén thì đâm xong lại rón rén
		_stab = {}
	return out


var _stab_v := 0.0


## Kẻ đang đánh nhau với mình gần nhất (lúc giơ kiếm đỡ). Dò lại 0,2 giây một lần.
func _guard_foe() -> Node:
	if _guard_ms + 200 > Time.get_ticks_msec() and (_guard == null or is_instance_valid(_guard)):
		return _guard
	_guard_ms = Time.get_ticks_msec()
	var had: Variant = _guard
	_guard = null
	var bd := 6.0
	for c_v: Variant in world.call("foes_of", self):
		if not is_instance_valid(c_v) or c_v is Fighter and (c_v as Fighter).state != "combat":
			continue
		var to: Vector3 = ((c_v as Node).call("space_pos") as Vector3) - space_pos()
		if to.length() < (bd if c_v != had else maxf(bd, 9.0)) and absf(to.y) < 1.6 and Vector2(to.x, to.z).length() > 0.2:
			bd = to.length()
			_guard = c_v
	return _guard


var _guard: Variant = null
var _guard_ms := -9999


func _nearest_foe(max_d: float) -> Node:
	var best: Node = null
	var bd := max_d
	for c_v in world.call("foes_of", self):
		if not is_instance_valid(c_v):
			continue
		var c: Node = c_v
		var d := space_pos().distance_to(c.call("space_pos"))
		if d < bd:
			bd = d
			best = c
	return best


# ---------- Vòng lặp ----------

func _physics_process(delta: float) -> void:
	if not active:
		return
	_act_t = maxf(0.0, _act_t - delta)
	_combo_t = maxf(0.0, _combo_t - delta)
	_down_t = maxf(0.0, _down_t - delta)
	_block_t = _block_t + delta if blocking else 0.0
	_lay_step(delta)
	_sword_feel(delta)
	if alive and _down_t <= 0.0 and has_meta("lay"):
		remove_meta("lay")
		_lay_to = {}
	_mark_afloat()
	if not alive:
		_corpse_step(delta)
		_apply_cam(delta)
		return
	_regen_cd = maxf(0.0, _regen_cd - delta)
	if _regen_cd <= 0.0 and hp < max_hp * REGEN_CAP:
		hp = minf(max_hp * REGEN_CAP, hp + 9.0 * delta)
	human.set_wounds(1.0 - hp / max_hp)
	if _heal_t > 0.0:
		_heal_t -= delta
		if _heal_t <= 0.0:
			_finish_heal()
	if tucked:
		_moving = false
		_sprinting = false
		_apply_cam(delta)
		return

	if _hop_t >= 0.0:
		_hop_t += delta / 0.6
		var k := clampf(_hop_t, 0.0, 1.0)
		local = _hop_from.lerp(_hop_to, k) + Vector3(0, sin(k * PI) * 1.7, 0)
		position = local
		if k >= 1.0:
			_hop_t = -1.0
			_vy = 0.0
		_apply_cam(delta)
		return

	if not _rail.is_empty():
		_do_rail(delta)
		_apply_cam(delta)
		return

	# Đang nằm vì sức nổ thì coi như không bấm được gì.
	var blocked: bool = bool(world.call("ui_blocked")) or _down_t > 0.0
	var ix := 0.0
	var iy := 0.0
	if not blocked:
		ix = Input.get_axis("move_left", "move_right")
		iy = Input.get_axis("move_back", "move_fwd")
	var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var rgt := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var move := rgt * ix + fwd * iy
	if move.length() > 1.0:
		move = move.normalized()

	if deed.on:
		if level in ["land", "deck", "hold", "top", "swim"]:
			move = deed.steer(delta, not blocked)
			ix = 0.0
			iy = 0.0
			blocked = blocked or deed.on
		else:
			deed.stop()

	if level == "plunge":
		_do_plunge(delta)
		_apply_cam(delta)
		return
	if level == "climb":
		_do_climb(delta, iy)
		_apply_cam(delta)
		return
	if level == "dive":
		_do_dive(delta)
		_apply_cam(delta)
		return
	_wall_cd = maxf(0.0, _wall_cd - delta)
	if _yank_t >= 0.0:
		_do_yank(delta)
		ix = 0.0
		iy = 0.0
		blocked = true
	if level == "wall":
		_do_wall(delta, ix, iy, blocked)
		_apply_cam(delta)
		return
	if level == "hull":
		_do_hull(delta, ix, iy, blocked)
		_apply_cam(delta)
		return
	if level == "mantle":
		_do_mantle(delta)
		_apply_cam(delta)
		return
	if level == "swing":
		_do_swing(delta)
		_apply_cam(delta)
		return
	if level == "swim":
		_do_swim(delta, ix, iy, move, blocked)
		if deed.on and deed.acting and level == "swim":
			deed.float_pose(delta)
		_do_stamina(delta)
		_apply_cam(delta)
		return
	underwater = false
	breath = minf(1.0, breath + delta * 0.5)
	# Từ chòi quan sát: Space là lao xuống biển.
	if level == "top" and not blocked and Input.is_action_just_pressed("jump"):
		world.call("on_mast_dive")
		return

	# Trạng thái theo phím giữ.
	var can_fight := level != "hold" or true
	_snap_t = maxf(0.0, _snap_t - delta)
	# Đang quỳ băng bó, uống thuốc, đâm lén, ném đồ thì hai tay bận: không ngắm, đỡ, nhảy, lăn, cúi.
	var busy := _wait_free() or _heal_t > 0.0 or not _stab.is_empty() or _throw_t > 0.0
	if busy:
		blocked = true
	aiming = not blocked and (Input.is_action_pressed("aim") or _snap_t > 0.0) and _atk_t < 0.0 and not rolling and can_fight
	blocking = not blocked and Input.is_action_pressed("block") and not aiming and _atk_t < 0.0 and not rolling
	if blocking and not has_meta("tay_khong"):
		armed = true
		_calm_t = 0.0
	if not blocked and Input.is_action_just_pressed("crouch") and level != "top":
		crouching = not crouching
		if crouching:
			armed = false
			by_hand = false
	gun_out = gun_out and can_arm() and not (armed or blocking)
	_sprinting = not blocked and Input.is_action_pressed("sprint") and move.length() > 0.2 and not crouching and not aiming and not blocking and level != "hold" and not winded
	_do_stamina(delta)
	_do_load(delta, move.length() > 0.1)
	if _shot_q:
		if not aiming or reload_t > 0.0:
			_shot_q = false
		elif human.armed_now() == "pistol" and not human.swapping():
			shoot()
	if _slash_q and not human.swapping():
		_slash_q = false
		if armed:
			attack()

	# Lăn né: Space khi đang cầm kiếm và di chuyển.
	if not blocked and Input.is_action_just_pressed("jump") and armed and move.length() > 0.2 and not rolling and _atk_t < 0.0 and _on_floor and not winded and not _rail_outward(move):
		rolling = true
		spend(ROLL_COST)
		_roll_t = 0.0
		_roll_dir = move.normalized()
		yaw = atan2(_roll_dir.x, _roll_dir.z)
		human.restart(Human.A_ROLL, 0.05, 2.0)
	if rolling:
		_roll_t += delta
		if _roll_t > 0.62:
			rolling = false

	# Đòn chém đang ra.
	if _atk_hold:
		_atk_hold = _atk_t >= 0.0 and human.armed_now() != "sword"
		if not _atk_hold and _atk_t >= 0.0:
			_swing_anim()
	if _atk_t >= 0.0 and not _atk_hold:
		_atk_t += delta * float(_blade().rate) * (0.7 if winded else 1.0)     # đuối sức thì chém chậm
		if not _atk_hit and _atk_t >= SWING_HIT:
			_atk_hit = true
			Sfx.play("sword_swing", global_position, -3.0)
			var hit_any := false
			var parried := false
			for c_v in world.call("foes_of", self):
				if not is_instance_valid(c_v):
					continue
				var c: Node = c_v
				var to: Vector3 = (c.call("space_pos") as Vector3) - space_pos()
				if absf(to.y) > Fighter.REACH_Y:
					continue
				to.y = 0.0
				if to.length() < float(_blade().reach) and (to.length() < 0.8 or facing_dir().dot(to.normalized()) > 0.25):
					if c is Fighter and (c as Fighter).try_parry(self, _combo == _moves().size() - 1):
						parried = true
						continue
					c.call("hurt", float(_blade().dmg) * Economy.melee_mult() * (0.7 if winded else 1.0), self, "sword")
					hit_any = true
			# AB4: trên bờ, lưỡi kiếm trúng dân thường thì họ bị thương / chết; hụt thì chỉ giật mình (scripts/civilians.gd).
			var civ := world.get("civ") as Civilians
			if civ != null and ship == null and level == "land" \
					and civ.swing(self, float(_blade().reach), float(_blade().dmg) * Economy.melee_mult() * (0.7 if winded else 1.0)):
				hit_any = true
			if hit_any:
				SwordFeel.hitch(human)
				Sfx.play("sword_hit", global_position)
				FX.hit_stop(0.065)
				FX.kick(-0.018, 0.012)
			if parried:
				# Bị đỡ: dội tay, đứt combo.
				_atk_t = -1.0
				_act_t = 0.35
				_combo_t = 0.0
				human.set_upper("", 0.0)
				human.restart(Human.A_SWORD_IDLE, 0.2)
				SwordFeel.jolt(human, 1.2)
				FX.kick(0.012, 0.022)
		if _atk_t >= 0.72:
			_atk_t = -1.0

	var spd := JOG
	if rolling:
		spd = 7.5
		move = _roll_dir
	elif crouching:
		spd = CROUCH
	elif deed.on:
		spd = HandDeed.SPEED
	elif aiming or blocking:
		spd = WALK * (0.72 if aiming and bool(_gun().two) else 1.0)
	elif loading:
		spd = WALK
	elif _sprinting:
		spd = SPRINT
	if level == "land":
		# Lội nước: ngập tới gối còn chạy được, tới ngực thì chỉ bước chậm.
		var wet := Waves.height(global_position.x, global_position.z) - global_position.y
		if wet > 0.3:
			var most := lerpf(JOG, WALK * 0.7, clampf((wet - 0.3) / 0.7, 0.0, 1.0))
			if spd > most:
				spd = most
				_sprinting = false
	if _next_act.is_valid() or peering():
		spd = minf(spd, WALK)             # đang cất kiếm để làm việc khác: đi chậm lại
	elif _heal_t > 0.0 and _heal_id != "bang":
		spd = WALK * 0.75                 # vừa uống vừa bước chậm
	elif _heal_t > 0.0:
		move = Vector3.ZERO               # đang quỳ băng bó: chân không rời chỗ
	elif not _stab.is_empty():
		move = _do_stab(delta)
		spd = _stab_v
	elif _throw_t > 0.0:
		spd = minf(spd, WALK)
	elif _atk_t >= 0.0 or _act_t > 0.0:
		spd *= 0.25
	_moving = move.length() > 0.1
	_move_dir = move
	# Cầu thang tàu dốc: bước từng nấc, không ai chạy 5 m/giây trên đó.
	if _on_stair and not rolling:
		spd = minf(spd, 2.7 if _sprinting else 1.9)
	_speed = spd if _moving else 0.0

	if level == "land":
		_move_land(delta, move, spd, blocked)
	elif level == "sprit":
		_do_sprit(delta, move, blocked)
	else:
		_move_ship(delta, move, spd, blocked)
	_wriggle(delta, move)

	# Hướng mặt.
	if aiming:
		yaw = lerp_angle(yaw, cam_yaw + PI, 1.0 - exp(-18.0 * delta))
	elif _throw_t > 0.0 and not is_nan(_throw_yaw):
		yaw = lerp_angle(yaw, _throw_yaw, 1.0 - exp(-18.0 * delta))
	elif blocking and _guard_foe() != null:
		# Đang đỡ thì mặt hướng về kẻ đang đánh mình, chân bước ngang / lùi, không quay lưng lại lưỡi kiếm.
		var to: Vector3 = (_guard_foe().call("space_pos") as Vector3) - space_pos()
		yaw = lerp_angle(yaw, atan2(to.x, to.z), 1.0 - exp(-12.0 * delta))
	elif _moving and _atk_t < 0.0:
		yaw = lerp_angle(yaw, atan2(move.x, move.z), 1.0 - exp(-12.0 * delta))
	if level != "land" and level != "deck" and level != "hold" and level != "top" and level != "sprit":
		_apply_cam(delta)
		return
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO
	_set_pose("")
	if level == "sprit":
		human.basis = Basis(Vector3.BACK, -sprit_lean * 0.55) * human.basis      # thấy được mình sắp đổ bên nào

	# Tự tra kiếm khi yên ổn.
	if armed and not aiming and not blocking and _atk_t < 0.0:
		_calm_t += delta
		if _nearest_foe(14.0) != null:
			_calm_t = 0.0
		if _calm_t > CALM_T and not by_hand:
			armed = false
	_update_anim()
	_apply_cam(delta)

	if _moving and _on_floor and not crouching:
		_step_t -= delta * (spd / JOG)
		if _step_t <= 0.0:
			_step_t = 0.36
			Sfx.play(GroundSound.step(world, self), global_position, -7.0)


func _move_land(delta: float, move: Vector3, spd: float, blocked: bool) -> void:
	var was_floor := is_on_floor()
	var jump_now := not blocked and Input.is_action_just_pressed("jump")
	# Leo tự do: giữ Shift (chạy) hoặc nhấn Space khi đang lao vào tường.
	if not blocked and was_floor and move.length() > 0.3 and (Input.is_action_pressed("sprint") or jump_now) and not rolling and _atk_t < 0.0:
		if _try_wall_start(move.normalized(), false):
			return
	if not blocked and move.length() > 0.3 and was_floor and _try_hull_start(move.normalized()):
		return
	if was_floor:
		velocity.x = move_toward(velocity.x, move.x * spd, 45.0 * delta)
		velocity.z = move_toward(velocity.z, move.z * spd, 45.0 * delta)
	elif move.length() > 0.1:
		# Trên không chỉ chỉnh hướng được chút ít, giữ đà nhảy.
		velocity.x = move_toward(velocity.x, move.x * spd, 6.0 * delta)
		velocity.z = move_toward(velocity.z, move.z * spd, 6.0 * delta)
	if was_floor:
		if jump_now and not rolling and not armed:
			spend(JUMP_COST)
			velocity.y = JUMP
			if _sprinting and move.length() > 0.3:
				# Nhảy xa khi đang chạy nhanh: đủ qua khe giữa hai mái nhà.
				velocity.y = JUMP * 1.08
				var fwd2 := move.normalized() * SPRINT * 1.2
				velocity.x = fwd2.x
				velocity.z = fwd2.z
			crouching = false
		_fall_top = global_position.y
	else:
		velocity.y -= GRAV * delta
		_fall_top = maxf(_fall_top, global_position.y)
	var before := global_position
	move_and_slide()
	_on_floor = is_on_floor()
	_unjam(delta, before, move * spd)
	if not _on_floor:
		# Đang bay: đáp xuống boong tàu, bám lan can / mạn tàu, hoặc chụp lấy tường trước mặt.
		if _try_ship_catch():
			return
		var hv := Vector3(velocity.x, 0, velocity.z)
		var dir := hv.normalized() if hv.length() > 0.5 else facing_dir()
		if _wall_cd <= 0.0 and (move.length() > 0.3 or hv.length() > 2.0) and _try_wall_start(dir, true):
			return
	# Lội / rơi sát tàu: phần thân tàu dưới mặt boong là vật đặc.
	_push_out_of_hulls(true)
	if _on_floor and not was_floor:
		_land_from(_fall_top - global_position.y)
	var p := global_position
	var th: float = world.call("terrain_height", p)
	in_bush = bool(world.call("in_bush", p))
	if _on_floor and th > 0.4:
		last_safe = p
	if p.y < Waves.height(p.x, p.z) - 1.25:
		level = "swim"
		if velocity.y < -4.0:
			_go_under(Vector3(velocity.x * 0.5, maxf(velocity.y * 0.75, -11.0), velocity.z * 0.5))
		else:
			velocity.y = 0.0
		armed = false
		crouching = false
		free_hands()
		# Lao từ trên cao xuống thì nước bắn tung, càng cao càng mạnh.
		var drop_w := _fall_top - p.y
		Sfx.play("splash", p, -4.0 + clampf(drop_w * 0.8, 0.0, 8.0))
		if drop_w > 2.0:
			FX.splash(world, Vector3(p.x, Waves.height(p.x, p.z), p.z), clampf(drop_w / 10.0, 0.3, 1.0))
		world.call("on_enter_water")


## Kẹt cứng (R2, 15/12): ở Làng Đồi Nho, chạy / nhảy sát luống nho (hộp va chạm 1 x 0,75 m) thì thân nhân vật
## lấn vào luống, move_and_slide báo 6 lần chạm mặt đất (pháp tuyến hướng lên) mà không nhích được tí nào. 26/12: đi
## ngang đường nối hai tam giác của sườn dốc cũng vậy (khoảng 1 trên 100 lượt), và ở đó vận tốc bị triệt về 0, nên
## phải xét theo hướng người chơi ĐANG BẤM (want) chứ không theo vận tốc còn lại. Bị tường thật chặn thì is_on_wall().
## Bấm đi mà 0,2 giây không nhích, không chạm tường: nhấc người tới chỗ trống gần nhất phía trước.
func _unjam(delta: float, before: Vector3, want: Vector3) -> void:
	if global_position.distance_to(before) > 0.0005 or maxf(velocity.length(), want.length()) < 1.0 or is_on_wall():
		_jam_t = 0.0
		return
	_jam_t += delta
	if _jam_t < 0.2:
		return
	_jam_t = 0.0
	_jam_n = _jam_n + 1 if global_position.distance_to(_jam_at) < 0.6 else 0
	_jam_at = global_position
	var cs: CollisionShape3D = null
	for c in get_children():
		if c is CollisionShape3D:
			cs = c
			break
	if cs == null:
		return
	var ss := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	var fwd := Vector3(want.x, 0, want.z) if want.length() > 0.1 else Vector3(velocity.x, 0, velocity.z)
	fwd = fwd.normalized() if fwd.length() > 0.1 else facing_dir()
	var offs: Array[Vector3] = [fwd * 0.12 + Vector3(0, 0.15, 0), Vector3(0, 0.35, 0), fwd * 0.4 + Vector3(0, 0.35, 0), -fwd * 0.5 + Vector3(0, 0.2, 0),
			fwd.cross(Vector3.UP) * 0.5 + Vector3(0, 0.2, 0), -fwd.cross(Vector3.UP) * 0.5 + Vector3(0, 0.2, 0), Vector3(0, 0.8, 0)]
	for k in offs.size():
		var off := offs[(k + _jam_n) % offs.size()]
		q.transform = cs.global_transform.translated(off)
		if ss.intersect_shape(q, 1).is_empty():
			global_position += off
			velocity = Vector3(want.x, 0.0, want.z)
			_on_floor = false
			_fall_top = global_position.y
			return
	velocity = Vector3.ZERO


func _move_ship(delta: float, move: Vector3, spd: float, blocked: bool) -> void:
	var p: Dictionary = ship.prof
	var d := Vector2(move.x, move.z) * spd * delta
	in_bush = false
	match level:
		"deck", "hold":
			var base_y: float = local.y if _on_floor else ShipLayout.floor_y(p, local.x, local.z)
			# Xuống hầm được cả trên tàu địch (F ở miệng hầm), vd để gài thuốc nổ vào kho thuốc súng.
			var np := ShipLayout.walk(p, ship.obstacles, ship.built.get("obstacles_hold", []), Vector3(local.x, base_y, local.z), d, true)
			local.x = np.x
			local.z = np.z
			level = "hold" if ShipLayout.deck_of(p, np) > 0 else "deck"
			# Trên cầu thang, dưới boong và trong khoang thuyền trưởng: bám mặt sàn, không nhảy.
			if level == "hold" or not ShipLayout.stair_at(p, np).is_empty() or ShipLayout.in_cabin(p, np):
				local.y = np.y
				_vy = 0.0
				_on_floor = true
				_fall_top = np.y
				position = local
				return
			var side := signf(local.x) if absf(local.x) > 0.05 else 1.0
			var at_rail := ShipLayout.deck_half_width(p, local.z) - absf(local.x) < 0.55
			var outward := move.x * side > 0.35
			if _on_floor and not blocked and Input.is_action_just_pressed("jump") and at_rail and outward and not rolling:
				# Dây chằng ngay đây thì leo dây; không thì nhảy qua lan can.
				for m: Dictionary in ship.mast_list:
					if local.distance_to(ShipLayout.shroud_foot(p, m, side)) < 0.9:
						var path := ShipLayout.shroud_path(p, m, side)
						start_climb(path[0], path[1], "mast", false, m)
						return
				var partner: Variant = world.call("boarding_partner", ship, side)
				if partner != null:
					_mount_rail(side, _cross_if.bind(partner, side))
				else:
					_vault(side, move)
				return
			if _on_floor and not blocked and Input.is_action_just_pressed("jump") and not rolling and not armed:
				_vy = JUMP * 0.85
				_on_floor = false
				_fall_top = local.y
			# Đang đi xuống dốc / bậc thấp thì dính sàn, khỏi giật động tác rơi.
			if _on_floor and local.y - np.y > 0.0 and local.y - np.y < 0.4:
				local.y = np.y
			_vy -= GRAV * delta
			local.y += _vy * delta
			_fall_top = maxf(_fall_top, local.y)
			if local.y <= np.y:
				if not _on_floor:
					_land_from(_fall_top - np.y)
				local.y = np.y
				_vy = 0.0
				_on_floor = true
				_fall_top = np.y
			else:
				_on_floor = false
		"top":
			var m: Dictionary = climb.get("extra", {})
			var c := Vector3(0.0, float(m.get("top_y", local.y)) + 0.12, float(m.get("z", local.z)))
			var off := Vector3(local.x + d.x, 0, local.z + d.y) - Vector3(c.x, 0, c.z)
			var lim: float = float(m.get("top_r", 1.0)) - 0.3
			var mr: float = float(m.get("r", 0.2)) + 0.3
			if off.length() > lim:
				off = off.normalized() * lim
			elif off.length() < mr:
				off = (off.normalized() if off.length() > 0.01 else Vector3(1, 0, 0)) * mr
			local = Vector3(c.x + off.x, c.y, c.z + off.z)
			_on_floor = true
	position = local


func _land_from(drop: float) -> void:
	if drop > 2.0:
		Sfx.play("jump_land", global_position, -6.0)
	if drop > 6.0:
		hurt((drop - 6.0) * 11.0, null, "fall")
	# Rơi từ rất cao mà còn sống thì không đứng phắt dậy được.
	if drop > 8.0 and alive:
		_knock_down()


## Hệ toạ độ của thang đang leo.
func _climb_space() -> Transform3D:
	return Transform3D.IDENTITY if str(climb["kind"]) == "tower" else ship.visual.global_transform


func _climb_at(u: float) -> Transform3D:
	var line: LadderLine = climb["line"]
	return line.frame(lerpf(line.lo(), line.hi(), u))


## Đặt người vào khung xf (gốc ở bàn chân, +Z là hướng mặt) trong hệ của thang.
func _climb_put(xf: Transform3D) -> void:
	if str(climb["kind"]) == "tower":
		global_position = xf.origin
	else:
		local = xf.origin
		position = local
	yaw = atan2(xf.basis.z.x, xf.basis.z.z)
	human.transform = Transform3D(xf.basis, Vector3.ZERO)


static func _facing_xf(at: Vector3, face: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, face), at)


## Các đoạn chuyển từ chỗ đang đứng vào thang: bước tới, trèo qua lan can, hoặc từ sàn trên quay lưng thả chân xuống.
func _climb_in(line: LadderLine, from_top: bool) -> Array:
	var now := _climb_space().affine_inverse() * human.global_transform
	now = _facing_xf(now.origin, atan2(now.basis.z.x, now.basis.z.z))
	var on := _climb_at(1.0 if from_top else 0.0)
	var face := atan2(on.basis.z.x, on.basis.z.z)
	var out: Array = []
	if from_top:
		var edge := _facing_xf(_climb_top_spot(line), face)
		out.append(_move("step", now, edge))
		out.append(_move("vault" if (climb["extra"] as Dictionary).has("vault") else "down", edge, on))
		return out
	if str(climb["kind"]) == "mast":
		# Dây chằng nằm ngoài lan can: trèo lên lan can, lách qua khe dây rồi quay người lại bám phía ngoài.
		var p: Dictionary = ship.prof
		var r0 := line.rungs[0]
		var side := signf(r0.x)
		var hw := ShipLayout.deck_half_width(p, r0.z) - 0.12
		var foot := _facing_xf(Vector3(hw * side, ShipLayout.floor_y(p, hw * side, r0.z), r0.z), PI * 0.5 * side)
		var rail := _facing_xf(r0 - Vector3(0.16 * side, 0, 0), PI * 0.5 * side)
		out.append(_move("step", now, foot))
		out.append(_move("up", foot, rail))
		out.append(_move("round", rail, on))
		return out
	# Đang đứng phía sau mặt thang thì đi vòng qua cạnh thang.
	var rel := now.origin - line.at(line.lo())
	if rel.dot(line.out) < 0.12 and Vector2(rel.x, rel.z).length() > 0.05:
		var lat := Vector3.UP.cross(line.out)
		var sd := 1.0 if rel.dot(lat) >= 0.0 else -1.0
		var by := line.at(line.lo()) + lat * sd * 0.8 + line.out * 0.25
		by.y = lerpf(now.origin.y, on.origin.y, 0.5)
		var mid := _facing_xf(by, atan2(line.out.x, line.out.z))
		out.append(_move("step", now, mid))
		now = mid
	out.append(_move("step", now, on))
	return out


## Chỗ đứng trên sàn ngay cạnh đầu thang.
func _climb_top_spot(line: LadderLine) -> Vector3:
	var ex: Dictionary = climb["extra"]
	if str(climb["kind"]) == "mast":
		var sd := signf(line.rungs[0].x)
		return Vector3((float(ex.top_r) - 0.42) * sd, float(ex.top_y) + 0.02, float(ex.z) + 0.12)
	return ex.get("over", ex.get("exit_top", climb["b"]))


func _move(style: String, from: Transform3D, to: Transform3D) -> Dictionary:
	var d := from.origin.distance_to(to.origin)
	var dur := 0.75
	match style:
		"step":
			var turn := absf(angle_difference(atan2(from.basis.z.x, from.basis.z.z), atan2(to.basis.z.x, to.basis.z.z)))
			dur = clampf(maxf(d / 1.7, turn / 5.5), 0.22, 1.3)
		"round":
			dur = 0.6
		"down":
			dur = 0.95
		"vault":
			dur = 0.9
		"hop":
			dur = 0.42
	return {"style": style, "a": from, "b": to, "dur": dur, "t": 0.0}


## Một đoạn chuyển. Trả true khi xong.
func _do_move(delta: float, m: Dictionary, into: bool) -> bool:
	m["t"] = float(m["t"]) + delta / float(m["dur"])
	var k := clampf(float(m["t"]), 0.0, 1.0)
	var a: Transform3D = m["a"]
	var b: Transform3D = m["b"]
	var ya := atan2(a.basis.z.x, a.basis.z.z)
	var yb := atan2(b.basis.z.x, b.basis.z.z)
	var pos: Vector3
	var line: LadderLine = climb["line"]
	match str(m["style"]):
		"step":
			var e := smoothstep(0.0, 1.0, k)
			pos = a.origin.lerp(b.origin, e)
			_climb_put(_facing_xf(pos, lerp_angle(ya, yb, smoothstep(0.0, 0.75, k))))
			var flat := Vector2(b.origin.x - a.origin.x, b.origin.z - a.origin.z).length()
			_set_pose("")
			if flat > 0.12:
				human.play(Human.A_WALK, 0.12, clampf(flat / float(m["dur"]) / float(Human.STRIDE[Human.A_WALK]), 0.6, 1.6))
			else:
				human.play(Human.A_IDLE, 0.12)
		"up", "down":
			# Chống tay đu qua mép; đi xuống là đúng động tác ấy chạy ngược: quay lưng ra ngoài, thả chân xuống bậc.
			var rev := str(m["style"]) == "down"
			var kk := 1.0 - k if rev else k
			var lowp := b.origin if rev else a.origin
			var high := a.origin if rev else b.origin
			var up_k := smoothstep(0.0, 0.6, kk)
			var fw_k := smoothstep(0.35, 1.0, kk)
			pos = Vector3(lerpf(lowp.x, high.x, fw_k), lerpf(lowp.y, high.y, up_k), lerpf(lowp.z, high.z, fw_k))
			_climb_put(Transform3D(a.basis.slerp(b.basis, smoothstep(0.0, 1.0, k)), pos))
			_set_pose("mantle", kk)
		"vault":
			var e2 := smoothstep(0.15, 0.9, k)
			pos = a.origin.lerp(b.origin, e2) + Vector3(0, 0.85 * sin(clampf(k, 0.0, 1.0) * PI), 0)
			_climb_put(_facing_xf(pos, lerp_angle(ya, yb, smoothstep(0.0, 1.0, k))))
			_set_pose("mantle", 0.25 + 0.7 * k if not into else 0.95 - 0.7 * k)
		"round":
			# Lách qua khe dây ra phía ngoài rồi xoay người lại, tay với bám dần.
			var e3 := smoothstep(0.0, 1.0, k)
			pos = a.origin.lerp(b.origin, smoothstep(0.0, 0.8, k))
			var turned := Basis(Vector3.UP, PI * (1.0 - e3))
			_climb_put(Transform3D(turned * b.basis, pos))
			if k > 0.5:
				human.set_ladder(line, _climb_s(), 0.0, _climb_space(), delta)
			else:
				_set_pose("")
				human.play(Human.A_IDLE, 0.12)
		"hop":
			pos = a.origin.lerp(b.origin, smoothstep(0.0, 1.0, k))
			pos.y = lerpf(a.origin.y, b.origin.y, k * k) + 0.10 * sin(k * PI)
			_climb_put(_facing_xf(pos, lerp_angle(ya, yb, k)))
			_set_pose("")
			human.play(Human.A_JUMP if k < 0.7 else Human.A_IDLE, 0.12)
	if k >= 1.0 and str(m["style"]) in ["up", "vault"] and not into:
		_set_pose("")
	return k >= 1.0


func _climb_s() -> float:
	var line: LadderLine = climb["line"]
	return lerpf(line.lo(), line.hi(), clampf(float(climb["u"]), 0.0, 1.0))


func _do_climb(delta: float, iy: float) -> void:
	if climb.is_empty():
		return
	if str(climb["kind"]) == "gangway":
		_do_gangway(delta, iy)
		return
	var line: LadderLine = climb["line"]
	var moves: Array = climb["moves"]
	var into: bool = climb["stage"] == "in"
	if into and absf(float(climb["u"]) - float(climb["u0"])) > 0.01:
		moves.clear()             # kịch bản thử đặt thẳng vào giữa thang
	if not moves.is_empty():
		if _do_move(delta, moves[0], into):
			moves.pop_front()
			if moves.is_empty() and not into:
				_end_climb(climb["stage"] == "top")
		return
	climb["stage"] = "on"
	var length := maxf(line.hi() - line.lo(), 0.1)
	var want := iy * line.speed(Input.is_action_pressed("sprint"))
	climb["v"] = move_toward(float(climb["v"]), want, delta * 7.0)
	var v: float = climb["v"]
	var u: float = float(climb["u"]) + v / length * delta
	climb["u"] = clampf(u, 0.0, 1.0)
	_climb_put(_climb_at(float(climb["u"])))
	var stopped := (u >= 1.0 and v > 0.0) or (u <= 0.0 and v < 0.0)
	if human.set_ladder(line, _climb_s(), 0.0 if stopped else v, _climb_space(), delta) > 0:
		Sfx.play("ladder_step", global_position, -8.0)
	# Chỉ rời thang khi đang đi về phía đó: bấm F leo xuống thì bắt đầu ở u = 1, không được coi là vừa lên tới.
	if u >= 1.0 and iy > 0.0:
		_leave_climb(line, true)
	elif u <= 0.0 and iy < 0.0:
		_leave_climb(line, false)


## Tới đầu / chân thang: chống tay đu lên sàn, hoặc bước lùi xuống đất.
func _leave_climb(line: LadderLine, at_top: bool) -> void:
	var on := _climb_at(1.0 if at_top else 0.0)
	var face := atan2(on.basis.z.x, on.basis.z.z)
	var ex: Dictionary = climb["extra"]
	climb["stage"] = "top" if at_top else "bottom"
	if at_top:
		var to := _facing_xf(_climb_top_spot(line), face)
		if ex.has("vault"):
			var fl := to.origin - on.origin
			to = _facing_xf(to.origin, atan2(fl.x, fl.z))
		climb["moves"] = [_move("vault" if ex.has("vault") else "up", on, to)]
		Sfx.play("climb", global_position, -6.0)
	elif str(climb["kind"]) == "mast":
		var p: Dictionary = ship.prof
		var side := signf(line.rungs[0].x)
		var rail := _facing_xf(line.rungs[0] - Vector3(0.16 * side, 0, 0), face)
		var hw := maxf(ShipLayout.deck_half_width(p, rail.origin.z) - 0.35, 0.0)
		var deck := ShipLayout.move_on_deck(p, ship.obstacles, Vector3(hw * side, 0, rail.origin.z), Vector2.ZERO)
		climb["moves"] = [_move("step", on, rail), _move("hop", rail, _facing_xf(deck, face))]
	else:
		var base: Vector3 = ex.get("exit_base", climb["a"])
		if Vector2(base.x - on.origin.x, base.z - on.origin.z).length() > 0.9 or not ex.has("exit_base"):
			base = Vector3(on.origin.x, base.y, on.origin.z) + line.out * 0.15
		climb["moves"] = [_move("step", on, _facing_xf(base, face))]


func _end_climb(at_top: bool) -> void:
	var ex: Dictionary = climb.get("extra", {})
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO
	_set_pose("")
	if str(climb["kind"]) == "tower":
		level = "land"
		collision_layer = 4
		collision_mask = 1
		global_position += Vector3(0, 0.05, 0)
		velocity = Vector3.ZERO
		_fall_top = global_position.y
		last_safe = ex.get("exit_base", climb["a"])
		climb = {}
		if at_top and not ex.has("over"):
			world.call("on_tower_top", ex)
		return
	_vy = 0.0
	_on_floor = true
	if at_top:
		level = "top"                 # climb giữ lại: chòi cần extra (cột nào) và b (mạn nào)
		local = Vector3(local.x, float(ex.top_y) + 0.12, local.z)
		world.call("on_mast_top")
	else:
		level = "deck"
		_fall_top = local.y
		climb = {}
	position = local


## Cầu ván có bậc từ mạn tàu xuống bến: đi bộ, mặt nhìn về phía đang đi, chân đặt trên từng nấc, tay lần dây vịn.
func _do_gangway(delta: float, iy: float) -> void:
	var a: Vector3 = climb["a"]
	var b: Vector3 = climb["b"]
	var length := a.distance_to(b)
	var want := iy * (2.0 if Input.is_action_pressed("sprint") else 1.35)
	climb["v"] = move_toward(float(climb["v"]), want, delta * 6.0)
	var v: float = climb["v"]
	var u: float = float(climb["u"]) + v / length * delta
	climb["u"] = clampf(u, 0.0, 1.0)
	local = a.lerp(b, clampf(u, 0.0, 1.0))
	position = local
	if absf(iy) > 0.1:
		var flat := (b - a) * signf(iy)
		yaw = lerp_angle(yaw, atan2(flat.x, flat.z), 1.0 - exp(-10.0 * delta))
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO
	_set_pose("")
	human.set_steps(_gang_step)
	if absf(v) > 0.1:
		human.play(Human.A_WALK, 0.2, absf(v) / float(Human.STRIDE[Human.A_WALK]))
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.42
			Sfx.play("ladder_step", global_position, -9.0)
	else:
		human.play(Human.A_IDLE, 0.2)
	if u >= 1.0 and iy > 0.0:
		_end_gangway(true)
	elif u <= 0.0 and iy < 0.0:
		_end_gangway(false)


## Cao độ (toàn cục) mặt nấc cầu thang trên tàu dưới điểm at.
func _stair_step(at: Vector3) -> float:
	if ship == null:
		return NAN
	var l := ship.visual.to_local(at)
	var y := ShipLayout.step_y(ship.prof, l)
	return at.y if is_nan(y) else ship.visual.to_global(Vector3(l.x, y, l.z)).y


## Cao độ (toàn cục) mặt nấc cầu ván dưới điểm at.
func _gang_step(at: Vector3) -> float:
	if not climb.has("a") or ship == null:
		return NAN
	var l := ship.visual.to_local(at)
	var a: Vector3 = climb["a"]
	var b: Vector3 = climb["b"]
	var n := int(a.distance_to(b) / 0.32)
	var f := (l.x - a.x) / (b.x - a.x) if absf(b.x - a.x) > 0.05 else 0.0
	f = clampf(roundf(f * n) / n, 0.0, 1.0)
	return ship.visual.to_global(Vector3(l.x, lerpf(a.y, b.y, f) + 0.025, l.z)).y


func _end_gangway(at_top: bool) -> void:
	var side := signf((climb["b"] as Vector3).x)
	climb = {}
	if at_top:
		level = "deck"
		local = ShipLayout.move_on_deck(ship.prof, ship.obstacles, Vector3(side * (ShipLayout.deck_half_width(ship.prof, local.z) - 0.2), 0, local.z), Vector2.ZERO)
		position = local
		_vy = 0.0
		_on_floor = true
		_fall_top = local.y
	else:
		# Chân thang nằm trên mặt cầu tàu.
		var foot: Vector3 = ship.visual.to_global(local)
		_leave_ship(Vector3.ZERO)
		global_position = foot + Vector3(0, 0.05, 0)
		velocity = Vector3.ZERO
		_fall_top = global_position.y


func _do_dive(delta: float) -> void:
	_dive["t"] = float(_dive["t"]) + delta / float(_dive["dur"])
	var k := clampf(float(_dive["t"]), 0.0, 1.0)
	var a: Vector3 = _dive["from"]
	var b: Vector3 = _dive["to"]
	global_position = a.lerp(b, k) + Vector3(0, sin(k * PI) * float(_dive["arc"]) * (1.0 - k * 0.5), 0)
	human.rotation = Vector3(k * 1.9, yaw, 0)   # chúi đầu dần
	human.position = Vector3(0, 1.0, 0) - human.basis * Vector3(0, 1.0, 0)
	if k >= 1.0:
		var p := global_position
		FX.splash(world, Vector3(p.x, Waves.height(p.x, p.z), p.z))
		FX.splash(world, Vector3(p.x + 0.4, Waves.height(p.x, p.z), p.z))
		Sfx.play("splash", p, 2.0)
		# Cắm đầu xuống theo đà rồi chậm dần, không hiện thẳng ở độ sâu 3 m.
		enter_water(p, 0.0, true)
		_go_under(facing_dir() * 2.5 + Vector3.DOWN * 13.0)
		world.call("on_enter_water")


var _sink_t := 0.0             # vừa rơi / lao xuống nước: còn chìm theo đà chừng này giây rồi mới tự nổi


## Vừa chạm nước với vận tốc v: đà rơi đưa người chìm xuống rồi mới bơi được.
func _go_under(v: Vector3) -> void:
	velocity = v
	_sink_t = 0.55
	_dived = true


## Bơi và lặn. Trên mặt nước đi theo hướng camera (ngang); khi đã chìm thì W bơi theo đúng hướng nhìn.
func _do_swim(delta: float, ix: float, iy: float, move: Vector3, blocked: bool) -> void:
	var p := global_position
	var wave := Waves.height(p.x, p.z)
	var moving := move.length() > 0.1
	var float_y := wave - (1.04 if moving else 1.42)     # cao độ chân khi nổi (nằm bơi: lưng ngang mặt nước, không nằm trên nước)
	var depth := float_y - p.y
	var vert := 0.0
	var fast := false
	if not blocked:
		vert = (1.0 if Input.is_action_pressed("jump") else 0.0) - (1.0 if Input.is_action_pressed("crouch") else 0.0)
		fast = Input.is_action_pressed("sprint") and not winded
	var want := move
	# Chỉ coi là đang lặn khi chủ động lặn (C) hoặc đã chìm sâu: sóng dềnh lên quá đầu thì vẫn là đang nổi, không thì bấm W
	# là chúi theo hướng nhìn xuống đáy.
	if vert < 0.0 or depth > 1.2:
		_dived = true
	elif depth < 0.3 and _sink_t <= 0.0:
		if _dived and breath < 0.45:
			Sfx.play("gasp", p, -4.0)
		_dived = false
	var sub := depth > 0.5 and _dived
	_step_t -= delta if moving or sub else 0.0
	if _step_t <= 0.0:
		_step_t = 2.4 if sub else (0.75 if fast else 1.05)
		Sfx.play("bubbles" if sub else "swim", p, -9.0)
	if sub:
		var cf := -camera.global_transform.basis.z
		var cr := camera.global_transform.basis.x
		want = cf * iy + cr * ix
	want.y += vert
	if sub and vert == 0.0 and absf(iy) < 0.1:
		want.y += 0.12   # thả lỏng thì nổi dần lên
	if want.length() > 1.0:
		want = want.normalized()
	var spd := SWIM_FAST if fast else SWIM
	velocity = velocity.lerp(want * spd, 1.0 - exp(-4.0 * delta))
	if _sink_t > 0.0:
		_sink_t -= delta
		if p.y < float(world.call("terrain_height", p)) + 0.6:
			velocity.y = maxf(velocity.y, 0.0)
	elif not sub and vert >= 0.0 and want.y >= -0.2:
		# Nổi: bám mặt sóng.
		velocity.y = (float_y - p.y) * 4.0
	move_and_slide()
	p = global_position
	if p.y > float_y:
		p.y = lerpf(p.y, float_y, 1.0 - exp(-8.0 * delta))
		global_position = p
	underwater = (wave - 1.42 - p.y) > 0.45
	# Bơi vào mạn thì bám trèo (thân người bị vỏ giữ lại cách mạn tới ~1 m nên với xa hơn lúc đi bộ).
	if not underwater and moving and _try_hull_start(move.normalized(), 1.3):
		return
	_push_out_of_hulls(false)
	p = global_position
	_moving = velocity.length() > 0.5
	_sprinting = fast and _moving      # bơi gấp cũng tốn sức như chạy
	in_bush = false

	if underwater and bool(world.call("in_air_pocket", global_position + Vector3(0, 1.62, 0))):
		breath = minf(1.0, breath + delta * 0.35)      # túi khí dưới tàu úp (AH12)
	elif underwater:
		breath -= delta / (BREATH_TIME * (1.0 + 0.5 * Economy.level("gear", "lan")) * Wardrobe.mult("lan"))
		if breath <= 0.0:
			breath = 0.0
			hp -= 14.0 * delta
			_regen_cd = 5.0
			if int(Time.get_ticks_msec() / 700.0) != int((Time.get_ticks_msec() - delta * 1000.0) / 700.0):
				world.call("on_player_hurt")
			if hp <= 0.0:
				hurt(1.0, null, "drown")
				return
	else:
		breath = minf(1.0, breath + delta * 0.6)

	# Đang bơi / lặn thì không đánh được (AE4): đòn vung dở từ trên cạn cũng bỏ.
	if _atk_t >= 0.0:
		_atk_t = -1.0
		free_hands()
		armed = false

	# Hình: thân nằm ngang khi bơi, chúi theo hướng lặn.
	var hv := Vector3(velocity.x, 0, velocity.z)
	if hv.length() > 0.4:
		yaw = lerp_angle(yaw, atan2(hv.x, hv.z), 1.0 - exp(-8.0 * delta))
	var pitch := 0.0
	if _moving and underwater:
		pitch = -asin(clampf(velocity.y / maxf(velocity.length(), 0.01), -1.0, 1.0))
	human.rotation = Vector3(lerp_angle(human.rotation.x, pitch, 1.0 - exp(-6.0 * delta)), yaw, 0)
	human.position = Vector3(0, 1.0, 0) - human.basis * Vector3(0, 1.0, 0)
	if _moving:
		human.play(Human.A_SWIM, 0.25, 1.5 if fast else 1.0)
	else:
		human.play(Human.A_CLIMB, 0.3, 1.0)

	# Vào chỗ nông thì đứng dậy đi bộ.
	var th: float = world.call("terrain_height", p)
	if th > wave - 1.15 and not underwater and _sink_t <= 0.0:
		_ease_human(0.45)            # đang nằm bơi thì chống chân đứng dậy, không bật thẳng người lên
		level = "land"
		global_position = Vector3(p.x, th + 0.05, p.z)
		velocity = Vector3.ZERO
		human.rotation = Vector3(0, yaw, 0)
		human.position = Vector3.ZERO
		last_safe = global_position
		_fall_top = global_position.y
		world.call("on_reach_land")


# ================= LEO TỰ DO =================

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)


## Còn cách đất chừng này mà hết chỗ bám thì buông tay xuống luôn (m).
const LET_GO := 2.4


## Mặt đủ dốc để leo (không đứng được).
static func _climbable(n: Vector3) -> bool:
	return n.y < 0.5 and n.y > -0.3


func _set_pose(mode: String, progress := 0.0) -> void:
	if human.has_method("set_climb"):
		human.call("set_climb", mode, _climb_phase, progress)


## Có tường leo được ngay trước mặt (để HUD gợi ý)?
func wall_ahead() -> bool:
	if level != "land" or not _on_floor:
		return false
	var p := global_position + Vector3(0, 1.0, 0)
	var hit := _ray(p, p + facing_dir() * 1.1)
	return not hit.is_empty() and _climbable(hit["normal"]) and _holdable(hit["position"], hit["normal"])


## Chỗ này có chỗ bám không: vách đất / đá tự nhiên, đá tảng, thang. Tường nhà trơn, thùng, rào thì không.
func _holdable(at: Vector3, n: Vector3) -> bool:
	var inside := at - Vector3(n.x, 0, n.z).normalized() * 0.25
	if absf(float(world.call("land_height", inside, true)) - at.y) < 0.8:
		return true
	return bool(world.call("hold_at", at))


## Thử bám tường theo hướng dir. in_air = đang rơi / nhảy (bám ở tầm tay).
func _try_wall_start(dir: Vector3, in_air: bool) -> bool:
	var base := global_position
	var heights := [1.55, 1.9] if in_air else [0.9, 1.4]
	for hgt: float in heights:
		var a := base + Vector3(0, hgt, 0)
		var hit := _ray(a, a + dir * (0.75 if in_air else 0.95))
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		if not _climbable(n) or not _holdable(hit["position"], n):
			continue
		var nh := Vector3(n.x, 0, n.z).normalized()
		if dir.dot(-nh) < 0.45:
			continue
		var hp: Vector3 = hit["position"]
		var y := base.y if not in_air else hp.y - hgt + 0.1
		# Bám rồi thì ngực áp vào chỗ thấp hơn tay: chỗ đó trơn thì không bám, không thì treo cứng, lên xuống đều không được.
		var chest := Vector3(hp.x, y + 1.1, hp.z)
		var ch := _ray(chest + nh * 0.6, chest - nh * 0.9)
		if not ch.is_empty() and _climbable(ch["normal"]) and not _holdable(ch["position"], ch["normal"]):
			continue
		_ease_human(0.22)
		_wall_n = nh
		_rungs = world.call("ladder_at", hit["position"])
		if _rungs != null and (not _rungs.ok() or _rungs.out.dot(nh) < 0.6):
			_rungs = null
		level = "wall"
		collision_layer = 0
		collision_mask = 0
		velocity = Vector3.ZERO
		armed = false
		aiming = false
		crouching = false
		free_hands()
		global_position = Vector3(hp.x, y, hp.z) + nh * 0.34
		yaw = atan2(-nh.x, -nh.z)
		# Đang chạy nhanh lao vào tường thì chạy thẳng lên vài bước (như parkour).
		_boost = 0.42 if (not in_air and _sprinting) else 0.0
		Sfx.play("climb", global_position, -6.0)
		return true
	return false


## Tìm mặt đứng được phía sau điểm tường p (pháp tuyến n), không cao quá max_y. Trả {pos, normal} hoặc {}.
func _find_ledge(p: Vector3, n: Vector3, max_y: float) -> Dictionary:
	var top := Vector3(p.x, max_y + 0.6, p.z) - n * 0.45
	var hit := _ray(top, top - Vector3(0, max_y - p.y + 1.6, 0))
	if hit.is_empty():
		return {}
	var nn: Vector3 = hit["normal"]
	if nn.y < 0.55:
		return {}
	var pos: Vector3 = hit["position"]
	# Đủ chỗ đứng: không có gì chắn ngang đầu.
	if not _ray(pos + Vector3(0, 0.3, 0), pos + Vector3(0, 1.7, 0)).is_empty():
		return {}
	return {"pos": pos, "normal": nn}


func _do_wall(delta: float, ix: float, iy: float, blocked: bool) -> void:
	var n := _wall_n
	var right := Vector3(n.z, 0, -n.x)       # bên phải khi mặt quay vào tường
	var spd_up := 2.4 if Input.is_action_pressed("sprint") else 1.7
	if _rungs != null:
		if absf(ix) > 0.6 and absf(iy) < 0.1 and _on_house_wall(right * ix):
			_ease_human(0.2)
			_rungs = null                    # nhoài sang vách đá bên cạnh thì thôi thang
		else:
			ix = 0.0
			_boost = 0.0
			spd_up = _rungs.speed(Input.is_action_pressed("sprint"))
	var d := Vector3.UP * iy * spd_up + right * ix * 1.8
	if _boost > 0.0:
		d += Vector3.UP * 5.0
		_boost = maxf(0.0, _boost - delta)
	var moving := d.length() > 0.05
	if moving:
		_climb_phase += d.length() * delta * 2.2
	var pos := global_position
	var want := pos + d * delta
	# Bám theo bề mặt ở tầm ngực.
	var chest := want + Vector3(0, 1.1, 0)
	var hit := _ray(chest + n * 0.6, chest - n * 0.9)
	var grip := not hit.is_empty() and _climbable(hit["normal"])
	var smooth := grip and not _holdable(hit["position"], hit["normal"])
	if iy < 0.0 and (smooth or not grip):
		# Leo xuống mà hết chỗ bám: đất ngay dưới chân thì buông tay đứng xuống, còn cao thì bám yên (C / Space để nhảy ra).
		var under := _ray(pos + Vector3(0, 0.4, 0) + n * 0.2, pos + Vector3(0, -LET_GO, 0) + n * 0.2)
		if not under.is_empty() and (under["normal"] as Vector3).y > 0.6:
			_drop_off(n * 0.6)
			return
	if smooth:
		moving = false      # hết chỗ bám về phía đó: đứng yên tại chỗ
	elif grip:
		var nn: Vector3 = hit["normal"]
		nn = Vector3(nn.x, 0, nn.z).normalized()
		_wall_n = n.lerp(nn, 0.35).normalized()
		var hp: Vector3 = hit["position"]
		global_position = Vector3(hp.x, want.y, hp.z) + _wall_n * 0.34
	elif iy > 0.0 or _boost > 0.0:
		# Hết tường ở tầm ngực khi đang leo lên: tìm mép để đu qua.
		var ledge := _find_ledge(pos + Vector3(0, 1.1, 0) - n * 0.3, n, pos.y + 2.6)
		if not ledge.is_empty():
			_start_mantle(global_position, ledge["pos"], "world", "land")
			return
		_boost = 0.0
	# Chân chạm đất khi leo xuống thì đứng lại.
	if iy < 0.0:
		var g := _ray(global_position + Vector3(0, 0.4, 0) + n * 0.2, global_position + Vector3(0, -0.25, 0) + n * 0.2)
		if not g.is_empty() and (g["normal"] as Vector3).y > 0.6:
			_drop_off(Vector3.ZERO)
			return
	yaw = atan2(-_wall_n.x, -_wall_n.z)
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO
	if _rungs != null:
		_on_rungs(_rungs, Transform3D.IDENTITY, global_position, iy * spd_up if moving else 0.0, delta)
	else:
		_wall_pose(moving)
	if moving and _rungs == null:
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.55
			Sfx.play("climb", global_position, -12.0)
	if blocked:
		return
	if Input.is_action_just_pressed("jump"):
		if iy > 0.1:
			_boost = 0.22       # bật người lên với tay cao hơn
			Sfx.play("climb", global_position, -6.0)
		else:
			_drop_off(n * 4.2 + Vector3.UP * 4.0)
			yaw = atan2(n.x, n.z)
	elif Input.is_action_just_pressed("crouch"):
		_drop_off(n * 1.2)


## Đang bám thang (thang nhà, thang mạn): dời phần người cho mặt áp đúng vào thang rồi để tay chân tự bám bậc.
## at: chỗ gốc nhân vật trong hệ của thang.
func _on_rungs(line: LadderLine, space: Transform3D, at: Vector3, v: float, delta: float) -> void:
	var s := line.s_at_y(at.y)
	var fr := line.frame(s)
	yaw = atan2(fr.basis.z.x, fr.basis.z.z)
	human.transform = Transform3D(fr.basis, fr.origin - at)
	if human.set_ladder(line, s, v, space, delta) > 0:
		Sfx.play("ladder_step", global_position, -8.0)


## Bên cạnh thang có vách bám được không (nhà thì tường trơn: không).
func _on_house_wall(d: Vector3) -> bool:
	var c := global_position + Vector3(0, 1.1, 0) + d.normalized() * 0.9
	var hit := _ray(c + _wall_n * 0.6, c - _wall_n * 0.9)
	return not hit.is_empty() and _climbable(hit["normal"]) and _holdable(hit["position"], hit["normal"]) and world.call("ladder_at", hit["position"]) == null


## Giữ dáng chuyển mượt khi vừa đổi chỗ bám: secs giây tới người trôi từ chỗ đang hiện sang chỗ mới.
func _ease_human(secs: float) -> void:
	var sp := ship.visual.global_transform if ship != null else Transform3D.IDENTITY
	_ease_from = sp.affine_inverse() * human.global_transform
	_ease_t = secs
	_ease_n = secs


## Đứng sang chỗ khác ngay gần đó trên tàu (sau đuôi pháo): bước qua chứ không hiện sang.
func slide_to(at: Vector3) -> void:
	_ease_human(clampf(local.distance_to(at) / 3.0, 0.15, 0.6))
	local = at
	position = at


## Lọt vào góc hẹp không ra được (AT1.6). Giữ lại vết các chỗ vừa đi qua; bấm đi từ ba hướng trở lên mà hơn một giây vẫn chỉ
## quanh quẩn một chỗ thì bước lui theo vết ra chỗ thoáng gần nhất. Đứng đẩy vào một bức tường thì chỉ một hướng: không tính.
const PEN_R := 0.3
const PEN_T := 1.1
var _trail: Array = []           # [[tàu hoặc null, tầng, vị trí]] mới nhất ở cuối
var _pen_at := Vector3.ZERO
var _pen_t := 0.0
var _pen_dirs := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])


func _wriggle(delta: float, move: Vector3) -> void:
	if level not in ["land", "deck", "hold"]:
		_trail.clear()
		return
	var here := local if ship != null else global_position
	var lv := ShipLayout.deck_of(ship.prof, local) if ship != null else 0
	if not _trail.is_empty() and _trail.back()[0] != ship:
		_trail.clear()
	if _trail.is_empty() or (_on_floor and here.distance_to(_trail.back()[2]) > 0.7):
		_trail.append([ship, lv, here])
		if _trail.size() > 12:
			_trail.pop_front()
	if here.distance_to(_pen_at) > PEN_R or not _on_floor:
		_pen_at = here
		_pen_t = 0.0
		_pen_dirs.fill(0.0)
		return
	if move.length() < 0.3 or rolling or _atk_t >= 0.0 or _act_t > 0.0:
		return
	_pen_t += delta
	_pen_dirs[posmod(roundi(atan2(move.x, move.z) / (PI * 0.25)), 8)] += delta
	if _pen_t < PEN_T:
		return
	var ways := 0
	for t: float in _pen_dirs:
		ways += 1 if t > 0.12 else 0
	if ways < 3:
		return
	for i in range(_trail.size() - 1, -1, -1):
		var at: Vector3 = _trail[i][2]
		if int(_trail[i][1]) == lv and here.distance_to(at) > 0.6 and here.distance_to(at) < 6.0 and _roomy(at):
			_trail.resize(i + 1)
			_pen_t = 0.0
			_pen_dirs.fill(0.0)
			if ship != null:
				slide_to(at)
			else:
				_ease_human(clampf(here.distance_to(at) / 3.0, 0.15, 0.6))
				global_position = at + Vector3(0, 0.05, 0)
				velocity = Vector3.ZERO
			return


## Chỗ đứng tại at có đi được ít nhất hai hướng không.
func _roomy(at: Vector3) -> bool:
	var open := 0
	for k in 8:
		var d := Vector2.from_angle(TAU * k / 8.0) * 0.3
		if ship != null:
			var q := ShipLayout.walk(ship.prof, ship.obstacles, ship.built.get("obstacles_hold", []), at, d, true)
			open += 1 if Vector2(q.x - at.x, q.z - at.z).length() > 0.2 else 0
		else:
			open += 0 if test_move(Transform3D(global_basis, at + Vector3(0, 0.12, 0)), Vector3(d.x, 0, d.y)) else 1
	return open >= 2


## Đang tự tay nạp khẩu pháo có lỗ mồi ở vent; on = false: thôi.
func prime_gun(vent: Transform3D, on: bool) -> void:
	if human.act == null and not on:
		return
	var act := human.acts()
	var doing := act.name() == "phao"
	if not on:
		if doing:
			act.cancel(0.25)
		return
	act.obj = vent
	if not doing and not human.swapping() and human.armed_now() == "none":
		act.start(FootActs.prime(human))


func _do_ease(delta: float) -> void:
	if _ease_t <= 0.0:
		return
	var k := clampf(1.0 - _ease_t / _ease_n, 0.0, 1.0)
	_ease_t -= delta
	var sp := ship.visual.global_transform if ship != null else Transform3D.IDENTITY
	var from := sp * _ease_from
	if from.origin.distance_to(human.global_position) > 3.0:
		_ease_t = 0.0
		return
	human.global_transform = from.interpolate_with(human.global_transform, smoothstep(0.0, 1.0, k))


func _drop_off(vel: Vector3) -> void:
	_rungs = null
	level = "land"
	collision_layer = 4
	collision_mask = 1
	velocity = vel
	_on_floor = false
	_fall_top = global_position.y
	_wall_cd = 0.35
	_set_pose("")


## Một tay với lên mép kéo người đứng trên ngã ra ngoài (scripts/silent_kill.gd). side > 0: sang bên phải mình.
func yank(side: float) -> void:
	_yank_t = 0.0
	_act_t = 1.1
	_set_pose("wall" if level == "wall" else "hang")
	human.set_yank(0.001, "R" if side > 0.0 else "L")


func _do_yank(delta: float) -> void:
	if _yank_t < 0.0:
		return
	_yank_t += delta / 1.1
	human.set_yank(clampf(_yank_t, 0.001, 1.0) if _yank_t < 1.0 else 0.0)
	if _yank_t >= 1.0:
		_yank_t = -1.0


func _wall_pose(moving: bool) -> void:
	if human.has_method("set_climb"):
		_set_pose("wall")
	else:
		human.play(Human.A_CLIMB, 0.2, 3.0 if moving else 0.25)


func _start_mantle(from: Vector3, to: Vector3, space: String, then: String) -> void:
	_ease_human(0.2)
	_rungs = null
	_mantle = {"from": from, "to": to, "t": 0.0, "space": space, "then": then}
	level = "mantle"
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	var flat := to - from
	flat.y = 0.0
	if flat.length() > 0.05:
		yaw = atan2(flat.x, flat.z)
	Sfx.play("climb", global_position, -4.0)


func _do_mantle(delta: float) -> void:
	_mantle["t"] = float(_mantle["t"]) + delta / 0.6
	var k := clampf(float(_mantle["t"]), 0.0, 1.0)
	var a: Vector3 = _mantle["from"]
	var b: Vector3 = _mantle["to"]
	# Nâng người lên trước, rồi đẩy qua mép.
	var up_k := smoothstep(0.0, 0.6, k)
	var fw_k := smoothstep(0.35, 1.0, k)
	var pos := Vector3(lerpf(a.x, b.x, fw_k), lerpf(a.y, b.y + 0.05, up_k), lerpf(a.z, b.z, fw_k))
	if str(_mantle["space"]) == "ship":
		local = pos
		position = pos
	else:
		global_position = pos
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO
	if human.has_method("set_climb"):
		_set_pose("mantle", k)
	else:
		human.play(Human.A_JUMP_LAND, 0.1)
	if k >= 1.0:
		_set_pose("")
		var then := str(_mantle["then"])
		level = then
		_mantle = {}
		_on_floor = true
		_vy = 0.0
		if then == "land":
			collision_layer = 4
			collision_mask = 1
			velocity = Vector3.ZERO
			_fall_top = global_position.y
		else:
			_fall_top = local.y
			# Vừa vắt qua lan can tàu địch giữa trận thì rút kiếm luôn.
			if ship != null and world != null and bool(world.call("battle_on", ship)):
				armed = true


## Đang đứng trên sàn muốn leo xuống thang áp ngoài mép: quay lưng ra ngoài, chống tay thả người xuống đầu thang rồi leo xuống.
func climb_over_down(a: Vector3, b: Vector3, extra: Dictionary) -> void:
	start_climb(a, b, "tower", true, extra)


# ---------- Tàu: bám mạn, trèo lên, nhảy qua lan can, đáp xuống boong ----------

## Tham số t (0 = mũi, 1 = đuôi) của điểm cục bộ l trên thân tàu, tính cả độ vát mũi / đuôi (z_at).
static func _hull_t(p: Dictionary, l: Vector3) -> float:
	return ShipLayout.hull_t(p, l)


const HULL_R := 0.32     # bán kính mỗi quả cầu thân người khi va vỏ tàu


## Vỏ tàu là vật đặc, không ai bơi / lặn / lội xuyên qua được. Thân người = vài quả cầu (giữa, đầu, chân,
## trước, sau theo hướng đang bơi); quả nào lọt vào khối vỏ (hệ toạ độ visual: theo cả nhấp nhô, chòng chành)
## thì đẩy cả người ra mặt vỏ gần nhất và bỏ phần vận tốc đâm vào vỏ — tính tương đối với tàu, nên tàu chạy
## tới thì đẩy người đi chứ không lướt xuyên qua. Lặn xuống dưới sống tàu sang mạn kia vẫn được.
## on_land: chỉ tính phần vỏ dưới mặt boong (đang đi bộ / nhảy: lên boong là việc của _try_ship_catch).
func _push_out_of_hulls(on_land: bool) -> void:
	if world == null:
		return
	var offs: Array = [Vector3.ZERO, Vector3(0, 0.55, 0), Vector3(0, -0.55, 0)]
	if not on_land:
		var f := velocity
		f = f.normalized() if f.length() > 0.5 else facing_dir()
		offs.append(f * 0.7)
		offs.append(-f * 0.7)
	for s_v: Variant in world.call("nearby_ships", global_position, 12.0):
		var s: Ship = s_v
		var xf := s.visual.global_transform
		var inv := xf.affine_inverse()
		var total := Vector3.ZERO
		for _pass in 3:
			var c := global_position + Vector3(0, 1.0, 0)
			var pts: Array = []
			for o: Vector3 in offs:
				pts.append(inv * (c + o))
			# Đang lặn thì có thể trượt xuống dọc đáy tàu; nổi trên mặt / lội thì chỉ bị đẩy sang ngang, trước, sau.
			var push := ShipLayout.hull_push_body(s.prof, pts, HULL_R, on_land, 2.0 if underwater and not on_land else 1000.0)
			if push == Vector3.ZERO:
				break
			var g := xf.basis * push
			global_position += g
			total += g
		if total.length() > 0.0001:
			var n := total.normalized()
			var rel := velocity - s.velocity
			var vn := rel.dot(n)
			if vn < 0.0:
				velocity -= n * vn


## Điểm trên mặt thân tàu (đã lùi ra ngoài 0,3 m) và pháp tuyến ngang hướng ra ngoài, tại t, độ cao y, mạn side.
static func _hull_point(p: Dictionary, t: float, y: float, side: float) -> Array:
	var keel := ShipBuilder.keel_y(p, t)
	var top: float = ShipBuilder.deck_y(p, t) + float(p.bul)
	var yy := clampf(y, keel, top)
	var dt := 0.01
	var a := Vector2(side * ShipBuilder.half_breadth(p, maxf(t - dt, 0.0), yy), ShipBuilder.z_at(p, maxf(t - dt, 0.0), yy))
	var b := Vector2(side * ShipBuilder.half_breadth(p, minf(t + dt, 1.0), yy), ShipBuilder.z_at(p, minf(t + dt, 1.0), yy))
	var tan := (b - a).normalized()
	var n := Vector2(tan.y, -tan.x)
	if n.x * side < 0.0:
		n = -n
	var c := Vector2(side * ShipBuilder.half_breadth(p, t, yy), ShipBuilder.z_at(p, t, yy))
	var q := c + n * 0.3
	return [Vector3(q.x, y, q.y), Vector3(n.x, 0, n.y)]


## Đang lao vào thân một con tàu (từ cầu tàu, bãi cạn hoặc dưới nước) thì bám vào trèo.
func _try_hull_start(dir: Vector3, reach := 0.6) -> bool:
	for s: Ship in world.call("nearby_ships", global_position, 70.0):
		var p: Dictionary = s.prof
		var l := s.visual.to_local(global_position + Vector3(0, 0.9, 0))
		var t := _hull_t(p, l)
		if t < 0.03 or t > 0.97:
			continue
		var top: float = ShipBuilder.deck_y(p, t) + float(p.bul)
		var keel := ShipBuilder.keel_y(p, t)
		if l.y > top or l.y < keel:
			continue
		var side := signf(l.x) if absf(l.x) > 0.05 else 1.0
		var hp := _hull_point(p, t, l.y, side)
		var surf: Vector3 = hp[0]
		var n: Vector3 = hp[1]
		var off := Vector2(l.x - surf.x, l.z - surf.z).dot(Vector2(n.x, n.z))
		if off < -0.7 or off > reach:
			continue
		var dl := s.visual.global_transform.basis.inverse() * dir
		if Vector2(dl.x, dl.z).dot(-Vector2(n.x, n.z)) < 0.45:
			continue
		var lt := ShipLayout.ladder_at(p, t)
		if lt < 0.0:
			continue        # vỏ trơn: phải tới đúng chỗ có thang
		_start_hull(s, lt, l.y - 0.9, side)
		return true
	return false


func _start_hull(s: Ship, t: float, y: float, side: float) -> void:
	_hull_side = side
	_hull_tt = t
	var hp := _hull_point(s.prof, t, y + 1.2, side)
	var pos: Vector3 = hp[0]
	var was := human.global_transform
	_attach_ship(s, Vector3(pos.x, y, pos.z), "hull")
	_ease_from = s.visual.global_transform.affine_inverse() * was
	# Thang cách chỗ đang đứng / bơi một quãng thì với người sang trong chừng ấy thời gian, không nhảy cóc tới.
	_ease_n = clampf(was.origin.distance_to(global_position) / 3.0, 0.25, 0.7)
	_ease_t = _ease_n
	armed = false
	aiming = false
	crouching = false
	free_hands()
	Sfx.play("climb", global_position, -4.0)


## Đang bay trong không trung: rơi trúng boong thì đáp xuống; chạm lan can / mạn thì bám.
func _try_ship_catch() -> bool:
	if velocity.y > 1.0:
		return false
	if _catch_deck():
		return true
	for s: Ship in world.call("nearby_ships", global_position, 70.0):
		var p: Dictionary = s.prof
		var l := s.visual.to_local(global_position)
		var th := _hull_t(p, l + Vector3(0, 1.2, 0))
		if th < 0.03 or th > 0.97:
			continue
		var top: float = ShipBuilder.deck_y(p, th) + float(p.bul)
		var keel := ShipBuilder.keel_y(p, th)
		var chest_y := l.y + 1.2
		if chest_y < keel or l.y > top + 0.2:
			continue
		var side := signf(l.x) if absf(l.x) > 0.05 else 1.0
		var hp := _hull_point(p, th, chest_y, side)
		var surf: Vector3 = hp[0]
		var n: Vector3 = hp[1]
		var off := Vector2(l.x - surf.x, l.z - surf.z).dot(Vector2(n.x, n.z))
		var lt := ShipLayout.ladder_at(p, th)
		if off > -0.75 and off < 0.35 and lt >= 0.0:
			_start_hull(s, lt, minf(l.y, top - 1.75), side)
			return true
	return false


## Đang rơi mà chân chạm mặt boong một con tàu thì đứng lên boong đó.
func _catch_deck() -> bool:
	for s: Ship in world.call("nearby_ships", global_position, 70.0):
		var p: Dictionary = s.prof
		var l := s.visual.to_local(global_position)
		var t := l.z / float(p.L) + 0.5
		var rng := ShipLayout.deck_range(p)
		if t < rng.x or t > rng.y:
			continue
		var fy := ShipLayout.floor_y(p, l.x, l.z)
		var hw := ShipLayout.deck_half_width(p, l.z)
		if absf(l.x) <= hw and l.y <= fy + 0.12 and l.y >= fy - 1.4:
			var drop := _fall_top - global_position.y
			var spot := ShipLayout.move_on_deck(p, s.obstacles, Vector3(l.x, fy, l.z), Vector2.ZERO)
			_attach_ship(s, spot, "deck")
			_on_floor = true
			_fall_top = spot.y
			_land_from(drop)
			return true
	return false


func _do_hull(delta: float, ix: float, iy: float, blocked: bool) -> void:
	var p: Dictionary = ship.prof
	var side := _hull_side
	var line := LadderLine.hull(p, _hull_tt, side)
	var spd_up := line.speed(Input.is_action_pressed("sprint"))
	local.y += iy * spd_up * delta
	# Đang bám thang: chỉ lên xuống, vỏ hai bên không có chỗ bám.
	var t := _hull_tt
	var top: float = ShipBuilder.deck_y(p, t) + float(p.bul)
	var keel := ShipBuilder.keel_y(p, t)
	local.y = maxf(local.y, keel)
	var hp := _hull_point(p, t, local.y + 1.2, side)
	var pos: Vector3 = hp[0]
	var n: Vector3 = hp[1]
	local.x = pos.x
	local.z = pos.z
	position = local
	yaw = atan2(-n.x, -n.z)
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO
	# Tay chạm lan can: đu qua lên boong.
	if local.y + 1.8 >= top:
		if iy > 0.0:
			var rng := ShipLayout.deck_range(p)
			var tz := ShipLayout.z_of(p, clampf(t, rng.x + 0.01, rng.y - 0.01))
			var hw := ShipLayout.deck_half_width(p, tz)
			var dest := ShipLayout.move_on_deck(p, ship.obstacles, Vector3(side * maxf(hw - 0.45, 0.0), 0.0, tz), Vector2.ZERO)
			_start_mantle(local, dest, "ship", "deck")
			return
	_on_rungs(line, ship.visual.global_transform, local, iy * spd_up, delta)
	# Xuống tới mặt nước thì buông tay bơi.
	var g := global_position
	if iy < 0.0 and g.y < Waves.height(g.x, g.z) - 0.9:
		_leave_ship(Vector3.ZERO)
		level = "swim"
		_set_pose("")
		return
	if blocked:
		return
	var out := (ship.visual.global_transform.basis * n).normalized()
	if Input.is_action_just_pressed("jump"):
		_leave_ship(out * 4.2 + Vector3.UP * 3.5)
		_set_pose("")
		yaw = atan2(out.x, out.z)
	elif Input.is_action_just_pressed("crouch"):
		_leave_ship(out * 1.0)
		_set_pose("")


func _cross_if(other: Variant, side: float) -> void:
	if is_instance_valid(other) and not (other as Ship).sinking:
		_cross_to(other as Ship, side)
	else:
		_off_rail(side)


## Sang tàu đang áp mạn: tàu kia cao hơn hẳn thì nhảy bám mạn rồi trèo, không thì đu dây sang (xuống).
func _cross_to(other: Ship, side: float) -> void:
	if BoardBattle.rise(ship, other) <= Fighter.CLIMB_DH:
		_start_swing(other, side)
		return
	var p: Dictionary = ship.prof
	var t := ShipLayout.t_of(p, local.z)
	var rail := ShipBuilder.deck_y(p, t) + float(p.bul)
	var start := ship.visual.to_global(Vector3(side * (ShipBuilder.half_breadth(p, t, rail) + 0.1), rail, local.z))
	var lo := other.visual.to_local(start)
	var op: Dictionary = other.prof
	var rng := ShipLayout.deck_range(op)
	var ot := clampf(ShipLayout.t_of(op, lo.z), rng.x + 0.05, rng.y - 0.05)
	var oside := signf(lo.x) if absf(lo.x) > 0.05 else -side
	var y := clampf(lo.y - 0.3, ShipBuilder.keel_y(op, ot) + 0.6, ShipBuilder.deck_y(op, ot) + float(op.bul) - 1.9)
	ot = ShipLayout.ladder_near(op, ot)
	var hp: Array = _hull_point(op, ot, y + 1.2, oside)
	var grab_l := Vector3((hp[0] as Vector3).x, y, (hp[0] as Vector3).z)
	var home := ship
	var wc := pivot.global_rotation.y
	_to_world()
	global_position = start
	cam_yaw = wc
	collision_layer = 0
	collision_mask = 0
	level = "swing"
	armed = false
	free_hands()
	var grab := other.visual.to_global(grab_l)
	var flat := grab - start
	flat.y = 0.0
	yaw = atan2(flat.x, flat.z)
	# Đu dây rồi mới bám được thành: dây buộc cao hơn mép mạn tàu kia.
	var lip: float = other.visual.to_global(Vector3(grab_l.x, ShipBuilder.deck_y(op, ot) + float(op.bul), grab_l.z)).y
	var mid := (start + grab) * 0.5
	_swing = {"from": start, "to_l": grab_l, "ship": other, "home": home, "anchor": Vector3(mid.x, maxf(lip, start.y) + 6.0, mid.z),
		"t": 0.0, "dur": 0.75 + flat.length() * 0.06, "grab": true, "oside": oside, "gt": ot}
	_show_swing_rope()
	Sfx.play("sail", global_position, -2.0)
	Sfx.play("rope", global_position, -2.0)


func _show_swing_rope() -> void:
	if _rope == null:
		_rope = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.025
		cm.bottom_radius = 0.025
		cm.height = 1.0
		cm.radial_segments = 5
		cm.rings = 1
		_rope.mesh = cm
		_rope.material_override = Human.flat(Color(0.35, 0.27, 0.17), 1.0)
		_world_parent.add_child(_rope)
	_rope.visible = true


## Độ cao tối thiểu để bàn chân không đi xuyên be tàu s khi bay ngang qua mép mạn.
static func _over_rail(s: Ship, at: Vector3) -> float:
	if not is_instance_valid(s):
		return -INF
	var p: Dictionary = s.prof
	var l := s.visual.to_local(at)
	var t := ShipLayout.t_of(p, l.z)
	if t <= 0.0 or t >= 1.0:
		return -INF
	var rail := ShipBuilder.deck_y(p, t) + float(p.bul)
	var out := absf(l.x) - ShipBuilder.half_breadth(p, t, rail)
	return s.visual.to_global(Vector3(l.x, rail, l.z)).y + 0.15 - maxf(out, 0.0) * 1.3


## Đu dây sang tàu đang áp mạn: đường cong con lắc từ lan can tàu mình tới boong tàu kia.
func _start_swing(other: Ship, side: float) -> void:
	var p: Dictionary = ship.prof
	var t := ShipLayout.t_of(p, local.z)
	var rail := ShipBuilder.deck_y(p, t) + float(p.bul)
	var hb := ShipBuilder.half_breadth(p, t, rail)
	var start := ship.visual.to_global(Vector3(side * (hb + 0.1), rail + 0.1, local.z))
	# Chỗ đáp: boong tàu kia, ngang vị trí hiện tại, lùi vào trong lan can.
	var lo := other.visual.to_local(start)
	var op: Dictionary = other.prof
	var rng := ShipLayout.deck_range(op)
	var oz := clampf(lo.z, ShipLayout.z_of(op, rng.x + 0.1), ShipLayout.z_of(op, rng.y - 0.1))
	var oside := signf(lo.x) if absf(lo.x) > 0.05 else -side
	var ohw := ShipLayout.deck_half_width(op, oz)
	var dest_l := ShipLayout.move_on_deck(op, other.obstacles, Vector3(oside * ohw * 0.45, 0.0, oz), Vector2.ZERO)
	var dest := other.visual.to_global(dest_l)
	# Điểm buộc dây: trên cao giữa hai tàu (ngang xà buồm).
	var mid := (start + dest) * 0.5
	var anchor := Vector3(mid.x, maxf(start.y, dest.y) + 7.0, mid.z)
	var home := ship
	var wc := pivot.global_rotation.y
	_to_world()
	global_position = start
	cam_yaw = wc
	collision_layer = 0
	collision_mask = 0
	level = "swing"
	var flat := dest - start
	flat.y = 0.0
	yaw = atan2(flat.x, flat.z)
	_swing = {"from": start, "to": dest, "to_l": dest_l, "ship": other, "home": home, "anchor": anchor, "t": 0.0, "dur": 0.75 + flat.length() * 0.06}
	_show_swing_rope()
	Sfx.play("sail", global_position, -2.0)
	Sfx.play("rope", global_position, -2.0)


func _do_swing(delta: float) -> void:
	var other: Ship = _swing["ship"]
	if not is_instance_valid(other) or other.sinking:
		_end_swing_fall()
		return
	_swing["t"] = float(_swing["t"]) + delta / float(_swing["dur"])
	var k := clampf(float(_swing["t"]), 0.0, 1.0)
	var a: Vector3 = _swing["from"]
	# Đích di chuyển theo tàu kia (sóng, trôi).
	var b := other.visual.to_global(_swing["to_l"])
	var pos := a.lerp(b, k)
	var grab := _swing.has("grab")
	pos.y -= sin(k * PI) * (1.2 if grab else 1.6)          # võng xuống giữa đường như con lắc
	if not grab:
		pos.y += smoothstep(0.75, 0.88, k) * (1.0 - smoothstep(0.88, 1.0, k)) * 0.4      # co chân lên rồi hạ hẳn xuống boong, khỏi rơi cái một 0,4 m
	# Không quệt xuyên be: nhấc chân qua mép mạn hai tàu (đáp xuống boong thì cuối đường mới hạ vào trong).
	var home: Variant = _swing.get("home")
	if is_instance_valid(home):
		pos.y = maxf(pos.y, _over_rail(home, pos))
	if not grab:
		var need := _over_rail(other, pos)
		if need > pos.y:
			pos.y = lerpf(need, pos.y, smoothstep(0.82, 1.0, k))
	global_position = pos
	var anchor: Vector3 = _swing["anchor"]
	# Người ngả theo sợi dây, hai tay nắm đúng dây; đuôi dây thòng xuống dưới tay một đoạn.
	var fwd := facing_dir()
	var over := anchor - (pos + ROPE_GRIP)
	var tilt := 0.7 * atan2(over.dot(fwd), over.y) * sin(k * PI)
	human.rotation = Vector3(tilt, yaw, 0)
	var stand := Basis(Vector3.UP, yaw) * ROPE_GRIP
	human.position = stand - human.basis * ROPE_GRIP
	var hand := pos + stand
	var d := anchor - hand
	var cp := human.climb_pose()
	if cp != null:
		cp.rope_at = ROPE_GRIP
		cp.rope_dir = (human.global_basis.orthonormalized().inverse() * d).normalized()
	var tail := hand - d.normalized() * 0.55
	_rope.global_position = (anchor + tail) * 0.5
	var up := d.normalized()
	var x := up.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		x = up.cross(Vector3.RIGHT)
	x = x.normalized()
	_rope.global_basis = Basis(x, up, x.cross(up).normalized()).scaled_local(Vector3(1, d.length() + 0.55, 1))
	if human.has_method("set_climb"):
		_set_pose("hang")
	else:
		human.play(Human.A_JUMP, 0.1)
	if k >= 1.0:
		_let_go_rope()
		human.rotation = Vector3(0, yaw, 0)
		human.position = Vector3.ZERO
		if grab:
			var g: Dictionary = _swing
			_swing = {}
			_start_hull(other, float(g.gt), (g.to_l as Vector3).y, float(g.oside))
			return
		var dest_l: Vector3 = _swing["to_l"]
		_swing = {}
		_attach_ship(other, dest_l, "deck")
		_on_floor = true
		_fall_top = dest_l.y
		armed = true
		Sfx.play("jump_land", global_position, -4.0)


const ROPE_GRIP := Vector3(0, 1.93, 0.21)      # chỗ tay trên nắm dây, so với bàn chân


func _let_go_rope() -> void:
	if _rope != null:
		_rope.visible = false
	var cp := human.climb_pose()
	if cp != null:
		cp.rope_dir = Vector3.ZERO
	_set_pose("")


func _end_swing_fall() -> void:
	_let_go_rope()
	_swing = {}
	human.position = Vector3.ZERO
	human.rotation = Vector3(0, yaw, 0)
	level = "land"
	collision_layer = 4
	collision_mask = 1
	velocity = Vector3.ZERO
	_on_floor = false


## Đang đứng sát lan can và hướng ra ngoài (Space lúc này là nhảy qua lan can, không phải lăn).
func _rail_outward(move: Vector3) -> bool:
	if ship == null or level != "deck" or ShipLayout.in_cabin(ship.prof, local):
		return false
	var side := signf(local.x) if absf(local.x) > 0.05 else 1.0
	return ShipLayout.deck_half_width(ship.prof, local.z) - absf(local.x) < 0.55 and move.x * side > 0.35


var _rail: Dictionary = {}       # đang chống tay trèo lên mép lan can: {a, b, t, dur, then}


## Chống tay lên lan can, co chân đứng lên mép, xong mới bật ra ngoài / bắt dây (trước đây người hiện thẳng lên mép).
func _mount_rail(side: float, then: Callable) -> void:
	var p: Dictionary = ship.prof
	var t := ShipLayout.t_of(p, local.z)
	var rail := ShipBuilder.deck_y(p, t) + float(p.bul)
	var top := Vector3(side * (ShipBuilder.half_breadth(p, t, rail) + 0.05), rail + 0.05, local.z)
	break_act()
	armed = false
	gun_out = false
	crouching = false
	human.set_weapon("none", false, true)
	yaw = PI * 0.5 * side
	_rail = {"a": local, "b": top, "t": 0.0, "dur": clampf(0.22 + 0.22 * (top.y - local.y), 0.30, 0.55), "then": then, "yaw": human.rotation.y, "ship": ship}
	Sfx.play("climb", global_position, -8.0)


func _do_rail(delta: float) -> void:
	if ship != _rail["ship"]:
		_rail = {}
		_set_pose("")
		return
	_rail["t"] = float(_rail["t"]) + delta / float(_rail["dur"])
	var k := clampf(float(_rail["t"]), 0.0, 1.0)
	var a: Vector3 = _rail["a"]
	var b: Vector3 = _rail["b"]
	var fw := smoothstep(0.30, 1.0, k)
	local = Vector3(lerpf(a.x, b.x, fw), lerpf(a.y, b.y, smoothstep(0.0, 0.72, k)), a.z)
	position = local
	human.rotation = Vector3(0, lerp_angle(float(_rail["yaw"]), yaw, smoothstep(0.0, 0.5, k)), 0)
	human.position = Vector3.ZERO
	_set_pose("mantle", 0.08 + 0.84 * k)
	if k >= 1.0:
		var then: Callable = _rail["then"]
		_rail = {}
		_set_pose("")
		then.call()


## Nhảy qua lan can ra ngoài (sang tàu bên cạnh, xuống cầu tàu, xuống biển).
func _vault(side: float, _move: Vector3) -> void:
	_mount_rail(side, _off_rail.bind(side))


func _off_rail(side: float) -> void:
	var out := (ship.visual.global_transform.basis.x * side).normalized()
	_leave_ship(out * 5.2 + Vector3.UP * 4.8)
	yaw = atan2(out.x, out.z)
	human.restart(Human.A_JUMP_START, 0.05, 1.4)
	Sfx.play("jump_land", global_position, -8.0)


var _air_t := 0.0      # thời gian đang ở trên không (để chọn động tác đáp đất)
var _land_t := 0.0     # còn bao lâu thì hết động tác khuỵu gối khi đáp đất mạnh


## Chân dưới khi đang ngắm / đỡ: đứng, bước, hoặc cúi.
func _legs_anim() -> String:
	if crouching:
		return Human.A_CROUCH_WALK if _moving else Human.A_CROUCH_IDLE
	return Human.A_WALK if _moving else Human.A_IDLE


func _update_anim() -> void:
	var dt := get_physics_process_delta_time()
	# Đáp đất sau khi bay lâu (rơi cao): khuỵu gối một nhịp nếu không chạy tiếp.
	if not _on_floor and level != "hold":
		_air_t += dt
	elif _air_t > 0.0:
		if _air_t > 0.55 and not _moving and not rolling and _atk_t < 0.0:
			_land_t = 0.45
			human.restart(Human.A_JUMP_LAND, 0.06, 1.8)
		_air_t = 0.0
	_land_t = maxf(0.0, _land_t - dt)
	# Cầu thang trên tàu: người đi trên mặt dốc, từng bàn chân đặt đúng nấc.
	_on_stair = ship != null and _on_floor and level in ["deck", "hold"] and not is_nan(ShipLayout.step_y(ship.prof, local))
	if _on_stair:
		human.set_steps(_stair_step)
	if deed.acting:
		return
	if work_anim != "":
		armed = false
		human.set_weapon("none", false, true)
		human.play(work_anim, 0.2)
		return
	var aim_pitch := clampf(cam_pitch, -0.7, 0.7)
	# Đòn chém đang ra mà vẫn di chuyển: chân bước, thân trên chém.
	if _atk_t >= 0.0:
		if _moving or human.upper_active():
			if _moving:
				_play_legs(Human.A_WALK)
			else:
				human.play(Human.A_SWORD_IDLE, 0.12)
			var swing := _moves()[mini(_combo, _moves().size() - 1)]
			human.set_upper(swing, 1.0, 0.0, _atk_t * float(Human.STRIKE[swing]) / SWING_HIT)
		return
	# Phát bắn: thân trên giật súng, chân vẫn theo di chuyển.
	if _act_t > 0.0 and aiming:
		_play_legs()
		human.set_upper(Human.A_PISTOL_SHOOT, 1.0, aim_pitch, 0.45 - _act_t)
		human.aim_pitch(aim_pitch)
		return
	if (_next_act.is_valid() or _heal_t > 0.0 and _heal_id != "bang") and not rolling:
		_play_legs(Human.A_WALK if _moving else Human.A_IDLE)
		return
	if _throw_t > 0.0 and not rolling:
		_throw_t -= dt
		_play_legs()
		human.set_upper(_throw_anim, 1.0, 0.0, (_throw_len - _throw_t) * 1.2 if _throw_anim != Human.A_IDLE else -1.0)
		return
	if rolling or _act_t > 0.0:
		return
	human.set_weapon("pistol" if aiming or loading or gun_out else ("sword" if armed else "none"), false, blocking or aiming and armed)
	if gun_out and not aiming and bool(_gun().two):
		human.aim_pitch(-0.62)      # súng dài cầm sẵn: chúc nòng xuống đất, không kề vai
	if aiming:
		_play_legs()
		human.set_upper(Human.A_PISTOL_AIM, 1.0, aim_pitch)
		human.aim_pitch(aim_pitch)
		return
	if blocking:
		if _moving or crouching:
			_play_legs()
		else:
			human.play(Human.A_SWORD_IDLE, 0.15)
		human.set_upper("u2/Sword_Block", 1.0, 0.0, minf(_block_t * 1.6, 0.3))
		return
	if _land_t > 0.0 and _on_floor and not _moving:
		return
	if not _on_floor and level != "hold":
		human.play(Human.A_JUMP, 0.12)
	elif light:
		if _moving or light_v > 0.3:
			human.gait(Human.A_WALK, maxf(light_v, 0.9), 0.18)
		else:
			human.play(Human.A_IDLE)
	elif _moving:
		if crouching:
			human.gait(Human.A_CROUCH_WALK, _speed, 0.18)
		elif _on_stair:
			human.gait(Human.A_WALK, _speed, 0.15)
		elif _sprinting:
			human.gait(Human.A_SPRINT, _speed)
		else:
			human.gait(Human.A_JOG if _speed > 2.6 else Human.A_WALK, _speed)
	elif crouching:
		human.play(Human.A_CROUCH_IDLE)
	elif armed:
		human.play(Human.A_SWORD_IDLE)
	else:
		human.play(Human.A_IDLE)
	# Khom mà nạp đạn: thân trên dựng dậy (quỳ gối), súng và hai tay theo ngực ở tầm thấp.
	if crouching and loading and _on_floor:
		human.set_upper(Human.A_IDLE, 1.0)
	# Cạn hơi mà đứng lại: gập người thở dốc.
	if winded and _on_floor and not _moving and not crouching:
		human.set_upper(Human.A_CROUCH_IDLE, 0.4 + 0.08 * sin(Time.get_ticks_msec() * 0.008))


## Chân khi thân trên đang bận (ngắm, đỡ, chém): đi lùi thì bước lùi, đi ngang thì hông và chân xoay theo hướng đi (SideStep).
func _play_legs(a := "") -> void:
	if a == "":
		a = _legs_anim()
	if not _moving:
		human.play(a, 0.15)
		return
	var off := angle_difference(yaw, atan2(_move_dir.x, _move_dir.z)) if _move_dir.length() > 0.1 else 0.0
	_back_step = absf(off) > (deg_to_rad(80.0) if _back_step else deg_to_rad(105.0))
	if _back_step:
		off -= PI * signf(off)
	human.gait(a, -_speed if _back_step else _speed, 0.18)
	human.set_side(off)


var _back_step := false


func spend(cost: float) -> void:
	stamina = maxf(0.0, stamina - cost)
	_rest_t = 0.0
	if stamina <= 0.0 and not winded:
		winded = true
		world.call("on_winded")


## Chạy nước rút thì hao; ngừng gắng sức một nhịp thì hồi, đứng yên hồi nhanh hơn.
func _do_stamina(delta: float) -> void:
	if _sprinting:
		spend(delta / (SPRINT_TIME * Wardrobe.mult("suc")))
		return
	_rest_t += delta
	if _rest_t > 0.8:
		stamina = minf(1.0, stamina + delta * (0.14 if _moving else 0.24))
	if winded and stamina >= WINDED_UNTIL:
		winded = false


## Phím 4: quỳ băng vết thương hoặc uống thuốc. Trả về "" nếu bắt đầu được, không thì lý do.
func use_heal() -> String:
	if not alive or _act_t > 0.0 or _atk_t >= 0.0 or rolling or _down_t > 0.0 or not level in ["deck", "hold", "land", "top"] or not _on_floor:
		return " "
	if hp >= max_hp - 0.5:
		return "Máu đang đầy."
	var id := Gadgets.best_heal(1.0 - hp / max_hp)
	if id == "":
		return "Hết băng và thuốc. Mua ở cảng (mục Trang bị), ăn thịt, hoặc về giường ngủ."
	aiming = false
	blocking = false
	free_hands()
	human.set_upper("", 0.0)
	_once_free(_begin_heal.bind(id))
	return ""


func _begin_heal(id: String) -> void:
	_heal_id = id
	_heal_t = float(Gadgets.HEALS[id].time)
	_act_t = _heal_t
	if id == "bang":
		human.restart("Fixing_Kneeling", 0.2, 1.0)
	human.acts().start(ActDefs.heal(human, id, _heal_t))


## Hai tay và chân có rảnh để làm việc lặt vặt không (ăn, huýt sáo, giơ ống nhòm).
func idle_hands() -> bool:
	return alive and _act_t <= 0.0 and _atk_t < 0.0 and not rolling and _down_t <= 0.0 and _on_floor and work_anim == "" and not deed.on \
		and not _next_act.is_valid() and _rail.is_empty() and level in ["deck", "hold", "land", "top"]


## Ăn một miếng thịt cầm tay, bước chậm được. on_bite gọi lúc cắn miếng đầu; bị đánh trước đó thì chưa mất thịt.
func eat(on_bite: Callable) -> void:
	aiming = false
	blocking = false
	free_hands()
	human.set_upper("", 0.0)
	_once_free(func() -> void:
		_heal_id = "thit"
		_heal_t = FootActs.EAT_LEN
		_act_t = _heal_t
		human.acts().start(FootActs.eat(human, on_bite)))


## Huýt sáo: đưa tay lên môi rồi tiếng mới ra. Trả false nếu tay đang bận (đang bám vách...) thì nơi gọi tự kêu luôn.
func whistle(blow: Callable) -> bool:
	if HandDeed.instant or not idle_hands() or armed and human.swapping():
		return false
	human.acts().start(FootActs.whistle(blow))
	return true


func peering() -> bool:
	return human.act != null and human.act.name() == "nhom"


## Giơ ống nhòm lên mắt / hạ xuống. Trả true khi ống đã ở mắt.
func spyglass(on: bool) -> bool:
	if HandDeed.instant:
		return on
	if not on and human.act == null:
		return false
	var act := human.acts()
	var up := act.name() == "nhom"
	if on:
		if up:
			return act.t >= FootActs.SPY_IN
		if idle_hands() and not act.busy():
			if armed or gun_out or human.armed_now() != "none":
				free_hands()
				gun_out = false
			else:
				act.start(FootActs.spy(human))
		return false
	if up and act.def.has("loop"):
		if act.t < FootActs.SPY_IN - 0.05:
			act.cancel(0.2)
		else:
			act.def.erase("loop")
			act.t = FootActs.SPY_IN + 1.0
	return false


var _next_act := Callable()     # việc chờ tay rảnh: đang cầm kiếm / súng thì tra vào chỗ đeo xong mới làm


## Gọi job khi hai tay đã trống (món đang cầm cất xong). Trả số giây phải đợi.
func _once_free(job: Callable) -> float:
	if HandDeed.instant or not HumanAct.near(human):
		human.swap_now()
	if not human.swapping():
		job.call()
		return 0.0
	_next_act = job
	return maxf(0.0, float(human.act.def.dur) - human.act.t) / maxf(human.act.speed, 0.1) + 0.04


## Trả true khi vẫn đang cất vũ khí để làm việc kế.
func _wait_free() -> bool:
	if not _next_act.is_valid():
		return false
	if human.swapping():
		_act_t = maxf(_act_t, 0.05)
		return true
	var job := _next_act
	_next_act = Callable()
	job.call()
	return false


func _finish_heal() -> void:
	if _heal_id == "thit":
		return                  # máu đã lên lúc cắn miếng đầu
	if not alive or Gadgets.count(_heal_id) <= 0:
		return
	Game.kit[_heal_id] = Gadgets.count(_heal_id) - 1
	hp = minf(max_hp, hp + max_hp * float(Gadgets.HEALS[_heal_id].part))
	Sfx.play("coin", null, -10.0)


var _throw_t := 0.0            # còn đang vung tay ném / thổi tiêu
var _throw_len := 0.0
var _throw_anim := ""
var _throw_yaw := NAN


## Vung tay ném / đưa ống thổi lên miệng; trả về số giây tới lúc đồ rời tay. Chân vẫn đứng hoặc bước chậm, thân trên làm.
func throw_item(at: Vector3, blowpipe: bool, item := "") -> float:
	var to := at - space_pos()        # at theo cùng hệ toạ độ với space_pos (trên tàu là toạ độ trên tàu)
	_throw_yaw = NAN
	if Vector2(to.x, to.z).length() > 0.3:
		_throw_yaw = atan2(to.x, to.z)
	free_hands()
	var out := FootActs.BLOW_AT if blowpipe else float(Human.STRIKE["u2/OverhandThrow"]) / 1.2
	return _once_free(_begin_throw.bind(blowpipe, item, out)) + out


func _begin_throw(blowpipe: bool, item: String, out: float) -> void:
	_throw_len = 0.95 if blowpipe else 0.75
	_throw_t = _throw_len
	_act_t = _throw_len
	_throw_anim = Human.A_IDLE if blowpipe else "u2/OverhandThrow"
	human.acts().start(FootActs.blow(human) if blowpipe else FootActs.toss(human, item, out, _throw_len))


## Chỗ món đồ đang nằm trong tay phải (toàn cục), để nó bay ra từ đúng đó.
func hand_point() -> Vector3:
	return human.arms()._attach("R").global_transform * Vector3(-HumanAct.PALM, HumanAct.WRIST, 0.0)


## Dưới boong hoặc trên cầu thang: camera vẫn sau lưng, nhưng phải nằm trong lòng tàu.
func _indoors() -> bool:
	if ship == null or (level != "hold" and level != "deck"):
		return false
	return level == "hold" or not ShipLayout.stair_at(ship.prof, local).is_empty() or ShipLayout.in_cabin(ship.prof, local)


## Tay camera dài tối đa bao nhiêu mà không xuyên vách / trần.
func _indoor_len(height: float, side: float, want: float) -> float:
	var basis := Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch)
	var from := local + Vector3(0, height, 0) + basis.x * side
	var prev := from
	var got := 0.0
	var d := 0.15
	while d <= want + 0.01:
		var q := from + basis.z * d
		if not ShipLayout.cam_ok(ship.prof, local, prev, q):
			break
		got = d
		prev = q
		d += 0.15
	# Dò mịn trong nấc cuối: trả đúng nấc 15 cm thì tàu lắc nhẹ là chiều dài nhảy qua lại một nấc.
	var bad := minf(got + 0.15, want)
	for i in 4:
		var m := (got + bad) * 0.5
		if ShipLayout.cam_ok(ship.prof, local, prev, from + basis.z * m):
			got = m
		else:
			bad = m
	return got


## Đứng trên boong (ngoài trời): tay camera dài tối đa bao nhiêu mà camera không chui xuống dưới mặt boong.
func _deck_len(height: float, side: float, want: float) -> float:
	var p: Dictionary = ship.prof
	var basis := Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch)
	var from := local + Vector3(0, height, 0) + basis.x * side
	var got := 0.0
	var d := 0.15
	while d <= want + 0.01:
		var q := from + basis.z * d
		var t := ShipLayout.t_of(p, q.z)
		if t > 0.0 and t < 1.0 and absf(q.x) < ShipLayout.deck_half_width(p, q.z) + 0.6 \
				and q.y < ShipLayout.floor_y(p, clampf(q.x, -2.0, 2.0), q.z) + 0.35:
			break
		got = d
		d += 0.15
	return got


var _cut_t := 0.0           # > 0: tay máy vừa bị vật chặn, đang giữ / giãn chậm
var _house := -1.0          # HouseCam.reach(): > 0 khi đang ở trong nhà


func _apply_cam(delta: float) -> void:
	_do_ease(delta)
	var indoors := _indoors()
	var want_len := 4.6
	var want_y := 1.55
	var want_x := 0.0
	var want_fov := 65.0
	if aiming:
		want_len = 1.85
		want_x = 0.72
		want_y = 1.18 if crouching else 1.6
		want_fov = float(_gun().fov)
	elif crouching:
		want_y = 1.2
		want_len = 3.8
	elif level in ["climb", "top", "dive", "wall", "hull", "mantle", "swing"]:
		want_len = 5.5
	elif level == "swim":
		want_len = 4.2
		want_y = 1.15
	if world != null and bool(world.get("spying")):
		want_fov = 14.0
		if peering():               # mắt ghé vào ống: nhìn từ mắt, không nhìn qua gáy mình
			want_len = 0.0
			want_x = 0.0
			want_y = 1.62
	var k := 1.0 - exp(-10.0 * delta)
	arm.collision_mask = 0          # va chạm camera tính ở _guard_cam (CamGuard)
	_house = HouseCam.reach(self)   # trong nhà: phòng hẹp, máy quay đứng gần lại và đi êm (HouseCam)
	if _house > 0.0:
		want_len = minf(want_len, _house)
	if indoors:
		want_y = (1.18 if crouching else 1.6) if aiming else 1.75
		want_x = 0.45 if aiming else 0.0
		want_len = _indoor_len(want_y, want_x, 1.6 if aiming else 3.2)
	elif ship != null and level in ["deck", "top", "climb"] and cam_pitch > 0.0:
		want_len = minf(want_len, _deck_len(want_y, want_x, want_len))
	pivot.position = pivot.position.lerp(Vector3(0, want_y, 0), k)
	arm.position.x = lerpf(arm.position.x, want_x, k)
	camera.fov = lerpf(camera.fov, want_fov, k)
	pivot.rotation.y = cam_yaw
	arm.rotation.x = cam_pitch
	_guard_cam(want_len, k, delta)
	# Camera sát sau gáy quá thì giấu người cho khỏi che kín màn hình.
	var at_gun: Variant = world.get("swivel_at")          # đứng súng quay: góc nhìn thứ nhất
	human.visible = (HouseCam.fade(human, arm.spring_length, delta) if _house > 0.0 else arm.spring_length > (0.75 if human.visible else 0.95) and HouseCam.fade(human, 9.0, delta)) and (at_gun == null or int(at_gun) < 0) \
		and world.get("gun_aim_view") != true and world.get("stern_at") != true
	FX.apply_shake(camera, true)
	_level_cam()


var _ship_wide := 0.0       # đã thoáng liên tục bao lâu (giây)


## Tay máy trên tàu. Đo chỗ dừng ở đúng chiều dài muốn có (đo theo chiều dài đang có thì mỗi khung giãn ra một chút, chạm vách,
## bị kéo về: rung không dứt). Vướng thì thu vào ngay, lệch vài cm vì tàu lắc thì đứng yên, thoáng một nhịp rồi mới giãn êm.
func _ship_cam(head: Vector3, back: Vector3, want_len: float, delta: float) -> float:
	var was := arm.spring_length
	var goal := minf(want_len, CamGuard.clear_len(self, head, head + back * maxf(want_len, 0.0)))
	if goal < was:
		_ship_wide = 0.0
		if was - goal < 0.05:
			return was      # CamGuard chừa sẵn 20 cm quanh máy quay
		return maxf(goal, minf(lerpf(was, goal, 1.0 - exp(-16.0 * delta)), goal + 0.10))
	if goal - was < 0.05 and want_len - was > 0.05:
		return was
	_ship_wide += delta
	if _ship_wide < 0.25 and goal < want_len - 0.05:
		return was
	return minf(goal, was + minf((goal - was) * (1.0 - exp(-6.0 * delta)), 4.0 * delta))


## Đặt camera: từ ngực (chắc chắn ở ngoài vật) ra đầu, rồi ra sau lưng; gặp vật thì dừng trước nó.
## Vướng thì thu ngay, thoáng thì giãn ra từ từ.
func _guard_cam(want_len: float, k: float, delta: float) -> void:
	var up := Vector3.UP if ship == null else ship.visual.global_basis.y.normalized()
	var chest := global_position + up * 1.0
	if level in ["wall", "hull", "mantle"]:
		# Đang áp mặt vào vách / mạn tàu: lấy điểm dò lùi ra phía sau lưng.
		var face := facing_dir()
		if ship != null:
			face = ship.visual.global_basis * face
		chest -= face * 0.4
	var head := arm.global_position          # đầu (đã lệch vai khi ngắm)
	var head_d := chest.distance_to(head)
	var free := CamGuard.clear_len(self, chest, head, 0.15)
	if free < head_d - 0.01:
		head = chest.move_toward(head, free)
	var back := arm.global_basis.z.normalized()
	var len := lerpf(arm.spring_length, want_len, k)
	if ship != null:
		len = _ship_cam(head, back, want_len, delta)
	elif _house > 0.0:
		len = HouseCam.step(self, head, arm.global_basis, arm.spring_length, want_len, delta)
	else:
		# Trên bờ, vừa bị mái hiên / tường chặn: giữ một nhịp rồi giãn chậm, không giãn ra cắt vào liên tục.
		_cut_t = maxf(_cut_t - delta, 0.0)
		if _cut_t > 0.0:
			len = minf(len, arm.spring_length + (0.0 if _cut_t > 0.9 else delta * 1.2))
		var clear := CamGuard.clear_len(self, head, head + back * maxf(len, 0.0))
		if clear < len - 0.02:
			_cut_t = 1.2
		len = minf(len, clear)
	arm.spring_length = maxf(len, 0.0)
	camera.global_transform = Transform3D(arm.global_basis, head + back * arm.spring_length)
