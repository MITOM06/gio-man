class_name Ship
extends CharacterBody3D
## Một con tàu: di chuyển, nổi theo sóng, bắn pháo mạn, nhận sát thương, chìm.
## Người chơi và AI đều điều khiển qua sail_level / rudder / fire().

signal sunk(ship: Ship, killer: Node)
signal damaged(ship: Ship, amount: float)

const Cannonball := preload("res://scripts/cannonball.gd")
const SAIL_FACTORS := [0.0, 0.5, 1.0]

var spec: Dictionary = {}
var faction := "player"
var nation := ""                  # quốc gia / băng (scripts/nations.gd); "" = không thuộc phe nào
var display_name := ""
var max_hp := 100.0
var hp := 100.0
var sail_level := 0
var pace := 1.0                 # đi trong đoàn: nới buồm cho vừa tốc độ tàu dẫn (EnemyAI)
var rudder := 0.0          # -1 = trái, +1 = phải
var speed := 0.0
var anchored := false
var sinking := false
# Quán tính: tàu càng dài càng ì (heft). Mũi quay theo đà (yaw_rate), thân còn trượt theo hướng cũ (slip).
var heft := 1.0
var yaw_rate := 0.0        # rad/giây, dương = rotation.y tăng
var slip := 0.0            # rad: hướng chạy lệch so với hướng mũi
var _accel := 0.0
var astern := false        # AR4: tàu máy mắc cạn trở buồm lùi ra (ship_pilot.gd)
var shove := Vector3.ZERO  # AR4: bị húc thì cả thân trôi ngang theo cú đâm, tắt dần
var _ground_t := 0.0       # vừa chạm đáy / cầu tàu: chống sào mà xoay được mũi
const ASTERN := 2.2        # m/s lùi nhanh nhất
const STEER_IDLE := 0.07   # đứng yên thì bánh lái gần như vô dụng: phần sức quay còn lại
const STEER_POLE := 0.22   # chạm đáy: thuỷ thủ chống sào, kéo neo mà xoay
var chase_reload := 0.0    # súng bắn đuổi ở mũi
var stern_reload := 0.0     # hai pháo đuôi (tàu đủ lớn)
var ports: GunPorts = null  # pháo tầng dưới đóng / mở theo chế độ chiến đấu (null: không có)
var mortar_reload := 0.0   # pháo cối
var chase_muzzles: Array = []   # miệng súng bắn đuổi đã đặt ở mũi (scripts/upgrade_props.gd)
var mortars: Array = []     # khẩu cối đã đặt trên boong (scripts/mortar.gd); trống thì đạn bay từ giữa boong
var ram_level := -1        # cấp mũi sắt: > 0 đâm đau hơn, mình đỡ hại hơn; <= 0 không có mũi sắt (scripts/ship_ram.gd)
var _ram_cd := 0.0
# AE5/AE6: tàu đang bị áp mạn hoặc đã chiếm (chờ nổ) thì không tự chìm vì cháy, thủng, va quệt, đạn lạc.
# world.gd / doomed_fuse.gd đặt; thùng thuốc nổ người chơi gài (keg_hit) thì bỏ giữ.
const HARBOR_DEPTH := 6.4       # đáy hộp va chạm không sâu quá chừng này (m)
var keeps_afloat := false
var keg_hit := false
const CHASE_TIME := 2.6
const STERN_TIME := 6.0
const STERN_ARC := 0.45      # rad: pháo đuôi xoay được mỗi bên
const MORTAR_TIME := 12.0
var reload_time := 4.0
var last_attacker: Node = null
var half_len := 8.0
var half_beam := 2.5
var visual: Node3D
var armory: Armory = null       # kho vũ khí trong phòng thuyền trưởng (scripts/armory.gd)
var built: Dictionary = {}
var loot_gold := 0
var prof: Dictionary = {}       # ShipBuilder.profile(spec)
var mast_list: Array = []       # ShipLayout.masts(...)
var obstacles: Array = []       # cột buồm + vật cản trên boong (cho người chơi; AI chỉ né cột buồm)
var boarded := false            # đang bị áp mạn: đứng yên, AI ngừng điều khiển
var crew: Array = []
# Tàu người chơi: buồm do thuỷ thủ ở trạm buồm kéo, lên / xuống từng nấc (sail_target = nấc người chơi muốn).
var crew_managed := false
var crew_max := 0
var sail_target := 0
var _sail_applied := 0
var _sail_t := 0.0
# Pháo mạn theo từng khẩu. Khẩu i mạn trái và khẩu i mạn phải là một cặp, một tổ hai người lo:
# bắn mạn nào thì tổ nạp lại mạn đó; mạn mình lo đã đầy thì chạy sang mạn kia.
var gun_loaded: Array = [[], []]   # [mạn][khẩu]
var gun_broken: Array = [[], []]
var gun_side: Array = []           # mạn mà tổ khẩu đang lo (0 trái, 1 phải)
var gun_prog: Array = []           # tiến độ nạp 0..1
var held_gun := Vector2i(-1, -1)    # (mạn, khẩu) thuyền trưởng đang đứng: không theo loạt, được nạp phụ
const CAPTAIN_LOAD := 1.0          # thuyền trưởng nạp bằng thêm một tổ đủ người
var crew_count := 0                # số người trên tàu khi chưa dựng người (tàu ở xa)
var crew_spawned := false          # đang có Fighter hiện hình cho từng người
var fire_t := 0.0                  # còn đang bị bắn (mới trúng đạn): chưa sửa được pháo
var _infirm_t := 0.0
var alarm := false                 # báo động: mọi người về trạm (không báo động thì sinh hoạt)
var work_rate := 1.0               # tốc độ làm việc theo nhuệ khí (World đặt cho tàu người chơi)
# Sức thuyền phó cộng thêm (World đặt cho tàu người chơi).
var mate_sail := 0.0
var mate_armor := 0.0
var mate_repair := 0.0
var bracing := false              # thuỷ thủ đang cúi nấp: đạn đánh bớt đau, không bắn được
var ammo := "round"                # round | chain | heavy (loại đạn pháo mạn đang nạp bắn)
var ammo_limited := false          # tàu người chơi: bắn trừ đạn trong kho (scripts/ammo.gd), hết loại nào im loại đó; tàu máy không giới hạn
var slow_t := 0.0                  # còn bao lâu bị chậm vì đạn xích
const AMMO_DAMAGE := {"round": 1.0, "chain": 0.4, "heavy": 1.5}
## AQ2: ván vỏ đỡ bớt đạn pháo, tàu càng dài vỏ càng dày: phần sát thương còn lại của tàu dài x m và của tàu dài y m
## (GM_SCENE=trau: tàu cùng hạng chịu chừng 5–7 loạt mạn trúng tốt; trước đó nâng pháo + đạn nặng thì 2 loạt là chìm).
const OAK_K := Vector2(0.9, 0.55)
const OAK_LEN := Vector2(18.0, 40.0)
const HEAVY_LIFE := 2.1            # đạn nặng bay ngắn
const CHAIN_SLOW := 12.0
const BRACE_TAKE := 0.4           # phần sát thương còn phải chịu khi nấp
# Cháy và thủng thân: {type: "fire"|"leak", pos (cục bộ), level, work, age, powder}. Thuỷ thủ tới dập / bịt.
var hazards: Array = []
var _hz_t := 0.0
const FIRE_WORK := 10.0          # người·giây để dập một đám cháy
const LEAK_WORK := 8.0
const POWDER_FUSE := 25.0        # cháy trong kho thuốc súng quá lâu thì nổ
signal hazard_started(kind: String)
var morale := 100.0              # nhuệ khí (tàu địch): tụt khi người chết, thuyền trưởng ngã, thân tàu nát
const SAIL_STEP := 1.2           # giây mỗi nấc khi đủ người ở mọi cột
const SAIL_STEP_ALONE := 7.0     # không ai ở trạm buồm
# Hư hại kéo dài và sửa chữa trên biển (scripts/ship_damage.gd).
var sail_tear := 0.0              # buồm rách 0..1: tốc độ tối đa giảm theo
var repairs := {}                 # việc sửa đang làm: "hull" | "sail" | "gun" -> việc (Fighter.dc trỏ vào)
var gun_fix := {}                 # mạn:khẩu -> {prog, paid}: tiến độ sửa pháo dở dang
var patches_used := 0             # số miếng vá thân đã dùng (kiểm thử đọc)
var _hull_left := 0.0             # người·giây còn lại của miếng vá đã trả vật liệu
var _sail_left := 0.0
var _rep_t := 0.0
var _short := {}                  # đã báo thiếu vật liệu cho việc nào
var _last_hit := Vector3.INF      # chỗ trúng đạn gần nhất (toạ độ visual)
var _tear_shown := 0.0
var _smoke_guns: Array = []       # khẩu vừa hỏng đang bốc khói: {pos, t, fx}

var _rud := 0.0
var _sink_t := 0.0
var sink_speed := 1.0              # > 1: chìm nhanh hơn (vd kho thuốc súng nổ tung, scripts/powder_keg.gd)
var _pending: Array = []
var motion := SeaMotion.new()
var _kick_roll := 0.0             # chao sau cú sóng độc, tắt dần
var _kick_pitch := 0.0
var _smoke_t := 0.0
# Cửa trên tàu (cửa hầm, cửa khoang thuyền trưởng): id -> {open 0..1, want (người chơi muốn mở), auto (giây
# còn tự mở vì thuỷ thủ đi qua)}. Gắn vào prof["doors"] để ShipLayout.walk biết cửa nào đang đóng.
var doors := {}
const DOOR_SPEED := 3.2
const DOOR_SWING := 1.48


## Tầm nhìn (m) của đồ bày, món vụn, bệ pháo, xuồng và dây buồm theo mức đồ hoạ Thấp / Vừa / Cao.
const DETAIL_REACH := {"Props": [80.0, 140.0, 200.0], "Fine": [60.0, 110.0, 170.0], "Guns": [70.0, 120.0, 180.0],
	"DeckBoat0": [100.0, 170.0, 260.0], "DeckBoat1": [100.0, 170.0, 260.0], "Ropes": [180.0, 300.0, 420.0]}


func _fit_detail() -> void:
	if not is_instance_valid(visual):
		return
	var q := clampi(Settings.quality, 0, 2)
	for nm: String in DETAIL_REACH:
		var n := visual.get_node_or_null(nm) as GeometryInstance3D
		if n != null:
			n.visibility_range_end = DETAIL_REACH[nm][q]


func setup(s: Dictionary, fac: String, nat := "") -> void:
	add_to_group("ships")
	spec = s
	faction = fac
	nation = nat
	max_hp = float(s["hp"])
	hp = max_hp
	reload_time = float(s["reload"])
	half_len = float(s["length"]) * 0.5
	heft = clampf(float(s["length"]) / 26.0, 0.7, 2.5)
	half_beam = float(s["beam"]) * 0.5
	collision_layer = 2
	collision_mask = 1 | 2
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	built = ShipBuilder.build(s, fac if nat == "" else fac + "@" + nat)
	visual = built["root"]
	add_child(visual)
	_fit_detail()
	Settings.changed.connect(_fit_detail)
	prof = built["profile"]
	mast_list = ShipLayout.masts(prof, int(s["masts"]))
	for id: String in ShipLayout.doors(prof):
		doors[id] = {"open": 0.0, "want": false, "vis": 0.0}
	prof["doors"] = doors
	obstacles = mast_list.duplicate()
	for ob: Dictionary in built.get("obstacles_deck", []):
		if float(ob.get("r", 0.0)) > 0.05:
			obstacles.append({"x": float(ob.get("x", 0.0)), "z": float(ob.get("z", 0.0)), "r": maxf(0.1, float(ob["r"]) - 0.25)})
	# Vật đặc đúng theo hình: hộp trên boong chính; khoang dưới (và cabin, tầng 0) ghi vào obstacles_hold.
	for box: Dictionary in ShipLayout.box_obstacles(built.get("footprints", [])):
		if int(box.level) == 0:
			obstacles.append(box)
		(built.obstacles_hold as Array).append(box)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var fb: float = s["freeboard"]
	var dr: float = s["draft"]
	# Mọi cảng được đào vừa cho Long Vương: tàu mớn sâu hơn thì hộp đụng đáy cũng chỉ sâu bằng nó, không thì ra vào cảng là
	# góc đuôi hộp cạ đáy rồi đứng im. Đường đi vẫn vẽ theo mớn thật.
	var foot := -minf(dr + 0.4, HARBOR_DEPTH)
	var top := fb + 1.6
	box.size = Vector3(half_beam * 1.75, top - foot, half_len * 1.8)
	cs.shape = box
	cs.position.y = (top + foot) * 0.5
	add_child(cs)
	for sail: Dictionary in built["sails"]:
		sail["f"] = 0.0
	_update_sails(1000.0)
	var n: int = (built["muzzles_l"] as Array).size()
	for side in 2:
		for i in n:
			(gun_loaded[side] as Array).append(true)
			(gun_broken[side] as Array).append(false)
	for i in n:
		gun_side.append(0)
		gun_prog.append(0.0)
	ports = GunPorts.make(self)
	armory = Armory.attach(self)


## Số thuỷ thủ đang đứng ở trạm buồm.
func sail_hands() -> int:
	var n := 0
	for c_v in crew:
		if is_instance_valid(c_v) and c_v.at_station() and str(c_v.station.kind) == "sail":
			n += 1
	return n


func _haul_sails(delta: float) -> void:
	# Chỗ khác đặt thẳng sail_level (cập bến, áp mạn, thả neo): coi như lệnh mới.
	if sail_level != _sail_applied:
		sail_target = sail_level
		_sail_applied = sail_level
	if sail_target == sail_level:
		_sail_t = 0.0
		return
	var hands := sail_hands()
	var masts: int = maxi(1, int(spec["masts"]))
	var step := SAIL_STEP_ALONE if hands == 0 else SAIL_STEP * float(masts) / float(mini(hands, masts))
	_sail_t += delta * work_rate * (1.0 + mate_sail)
	if _sail_t >= step:
		_sail_t = 0.0
		sail_level += signi(sail_target - sail_level)
		Sfx.play("sail_set", global_position, -3.0)
		_sail_applied = sail_level


## Mở / đóng cửa theo ý người chơi. instant = đặt ngay (kịch bản thử, nạp lại).
func set_door(id: String, open_it: bool, instant := false) -> void:
	if not doors.has(id):
		return
	var d: Dictionary = doors[id]
	d.want = open_it
	if instant:
		d.open = 1.0 if open_it else 0.0
		d.vis = d.open
		_pose_door(id)


func door_wanted(id: String) -> bool:
	return doors.has(id) and bool(doors[id].want)


## Tay nắm cửa nhìn từ chỗ from (toàn cục), cho HandDeed "cua": điểm nắm, hướng cánh cửa quay ra phía người đứng; cửa quay về
## phía người thì đứng né ra ngoài tầm quét của cánh. Đang mở (sắp khép) thì đứng nguyên chỗ mà với tay kéo.
func door_grip(id: String, from: Vector3) -> Dictionary:
	var rows: Array = (built.get("door_nodes", {}) as Dictionary).get(id, [])
	if rows.is_empty() or not is_instance_valid(rows[0][0]) or not (rows[0][0] as Node3D).has_meta("knob"):
		return {}
	var n: Node3D = rows[0][0]
	var kn: Vector3 = n.get_meta("knob")
	var side := 1.0 if n.to_local(from).z >= kn.z else -1.0
	var out := {"pt": n.to_global(kn + Vector3(0, 0, side * 0.065))}
	if door_wanted(id):
		out["stay"] = true
		out["pull"] = true
		return out
	out["normal"] = n.global_basis.z * side
	if -signf(float(rows[0][1]) * kn.x) == side:
		out["pull"] = true
		out["shift"] = n.global_basis.x * signf(kn.x) * 0.42
	return out


## Cánh cửa đứng quay quanh trục Y; nắp hầm (leaf[2] == "x") lật quanh bản lề nằm ngang (trục X).
## Hình theo "vis" (cảnh phim lên / xuống hầm tự đặt), còn chặn đi theo "open".
func _pose_door(id: String) -> void:
	var k: float = doors[id].vis
	var e := k * k * (3.0 - 2.0 * k)
	for leaf: Array in (built.get("door_nodes", {}) as Dictionary).get(id, []):
		var n: Node3D = leaf[0]
		if not is_instance_valid(n):
			continue
		n.rotation.y = float(leaf[1]) * DOOR_SWING * e


## Cửa quay dần về trạng thái người chơi muốn.
func _update_doors(delta: float) -> void:
	if doors.is_empty():
		return
	for id: String in doors:
		var d: Dictionary = doors[id]
		var target := 1.0 if bool(d.want) else 0.0
		if float(d.open) != target:
			d.open = move_toward(float(d.open), target, DOOR_SPEED * delta)
		var vt := float(d.open)
		if float(d.vis) != vt:
			d.vis = move_toward(float(d.vis), vt, DOOR_SPEED * delta)
			_pose_door(id)


func forward() -> Vector3:
	return -global_transform.basis.z


func right() -> Vector3:
	return global_transform.basis.x


func max_speed() -> float:
	return float(spec["speed"])


## Gió với hướng mũi tàu: 1 = xuôi gió, 0 = gió ngang, -1 = ngược gió.
func wind_along() -> float:
	var f := forward()
	return Vector2(f.x, f.z).normalized().dot(Waves.wind_dir())


## AT2.1: xuôi gió chạy nhanh, ngược gió chạy chậm; tàu càng to (nhiều buồm, nặng) càng chịu gió. Buồm dọc đi ngược gió
## đỡ hơn buồm vuông. Trời lặng ít khác, gió to khác nhiều.
func wind_factor() -> float:
	var a := wind_along()
	var k := remap(heft, 0.7, 2.5, 0.20, 0.46) * (0.7 + 0.5 * clampf(Waves.wind, 0.0, 1.0))
	if a >= 0.0:
		return 1.0 + a * k * 0.65
	return 1.0 + a * k * (1.0 if _square() else 0.6)


var _rig := -1


func _square() -> bool:
	if _rig < 0:
		_rig = 1 if (built["sails"] as Array).any(func(s: Dictionary) -> bool: return s["kind"] == "square") else 0
	return _rig == 1


func _physics_process(delta: float) -> void:
	_update_guns(delta)
	if not sinking:
		_update_hazards(delta)
	else:
		_hazard_fx(delta)
	chase_reload = maxf(0.0, chase_reload - delta)
	stern_reload = maxf(0.0, stern_reload - delta)
	if ports != null:
		ports.step(delta)
	mortar_reload = maxf(0.0, mortar_reload - delta)
	_ram_cd = maxf(0.0, _ram_cd - delta)
	_process_pending(delta)
	if crew_managed:
		_haul_sails(delta)
	ShipDamage.update(self, delta)
	Infirmary.update(self, delta)
	if sinking:
		speed = move_toward(speed, 0.0, 3.0 * delta)
		velocity = forward() * speed
		move_and_slide()
		_sink_clear(delta)
		return
	var target: float = 0.0 if (anchored or boarded) else max_speed() * float(SAIL_FACTORS[sail_level]) * pace
	target *= wind_factor()
	# Tàu hỏng nặng thì chậm lại.
	target *= lerpf(0.6, 1.0, clampf(hp / max_hp * 2.0, 0.0, 1.0))
	# Buồm rách: hứng gió kém.
	target *= ShipDamage.speed_factor(sail_tear)
	target *= lerpf(1.0, OAR_PUSH, _oar_row)
	if slow_t > 0.0:
		slow_t = maxf(0.0, slow_t - delta)
		target *= 0.55
	# Thủng thân: nước vào, tàu nặng và chậm.
	for h: Dictionary in hazards:
		if h.type == "leak":
			target *= 0.85
	# Bão: căng hết buồm thì gió giật làm tàu chậm lại (phải rút bớt buồm), nửa buồm chịu ít hơn.
	if Waves.storm > 0.0 and sail_level > 0:
		target *= lerpf(1.0, 0.72 if sail_level == 2 else 0.9, Waves.storm)
	var stopped := anchored or boarded
	if astern and not stopped:
		target = -minf(ASTERN, max_speed() * 0.16)
	# Đang bẻ lái thì mất bớt đà.
	var turn_max := deg_to_rad(float(spec["turn"]))
	target *= 1.0 - 0.22 * clampf(absf(yaw_rate) / turn_max, 0.0, 1.0)
	var before := speed
	if target > speed:
		# Lấy đà chậm, càng gần tốc độ tối đa càng lâu.
		var room := clampf(1.0 - speed / maxf(target, 0.1), 0.0, 1.0)
		speed = move_toward(speed, target, 2.6 / pow(heft, 0.8) * (0.35 + 0.65 * room) * delta)
	elif stopped:
		speed = move_toward(speed, target, 3.0 / pow(heft, 0.4) * delta)
	else:
		# Cản nước: chạy nhanh thì hãm mạnh, gần đứng thì còn trôi lâu.
		speed = move_toward(speed, target, (0.45 + absf(speed) * 0.065) / pow(heft, 0.5) * delta)
	_accel = lerpf(_accel, (speed - before) / maxf(delta, 0.001), 1.0 - exp(-3.0 * delta))
	# Bánh lái nặng: tàu lớn quay bánh lâu hơn; thân tàu đáp lại chậm và còn đà quay khi đã trả lái.
	_rud = move_toward(_rud, 0.0 if stopped else rudder, 1.4 / heft * delta)
	_ground_t = maxf(0.0, _ground_t - delta)
	var turn_f := clampf(absf(speed) / (max_speed() * 0.45), STEER_POLE if _ground_t > 0.0 or astern else STEER_IDLE, 1.0)
	var want_yaw := -_rud * turn_max * turn_f
	yaw_rate = lerpf(yaw_rate, want_yaw, 1.0 - exp(-delta / (0.55 * heft)))
	var turned := yaw_rate * delta
	rotation.y += turned
	# Mũi quay trước, đà vẫn kéo theo hướng cũ rồi sống tàu mới ăn nước.
	slip = clampf(slip - turned, -0.5, 0.5) * exp(-delta / (0.7 * heft))
	if stopped and absf(speed) < 0.3:
		yaw_rate = 0.0
		slip = 0.0
	velocity = forward().rotated(Vector3.UP, slip) * speed
	if shove != Vector3.ZERO:
		velocity += Vector3.ZERO if stopped else shove
		shove *= exp(-delta * 0.9)
		if shove.length_squared() < 0.02:
			shove = Vector3.ZERO
	var dash := velocity
	move_and_slide()
	if get_slide_collision_count() > 0:
		if _ram_cd <= 0.0:
			for i in get_slide_collision_count():
				var other := get_slide_collision(i).get_collider() as Ship
				if other == null:
					_ground_t = 2.0
				elif ShipRam.crash(self, other, dash, get_slide_collision(i)):
					break
		# Vẫn giữ đà quay: chạm bờ rồi còn phải quay mũi ra được.
		speed = move_toward(speed, 0.0, 9.0 * delta)
		slip = 0.0
	global_position.y = 0.0


## Bánh lái cần đặt để quay thêm angle_error rad (dương = rotation.y phải tăng), có trừ hao đà quay
## để không lố qua lố lại. Dùng cho người giữ lái và tàu địch.
func helm_for(angle_error: float, gain := 2.2) -> float:
	var coast := yaw_rate * (0.55 * heft + 0.36 * heft)
	return clampf(-(angle_error - coast) * gain, -1.0, 1.0)


const WHEEL_MAX := HelmPose.FULL   # bẻ hết lái thì bánh quay chừng này (rad)
var wheel_angle := 0.0           # dương = bẻ phải


## Bánh lái quay theo tay: nhích nhẹ thì quay chậm và ít, giữ mạnh thì quay nhanh, quay sâu; buông thì tự trả về.
func _update_wheel(delta: float) -> void:
	var want := 0.0 if sinking else rudder * WHEEL_MAX
	var rate := 1.2 + 2.6 * absf(rudder)
	if absf(want) < absf(wheel_angle) or want * wheel_angle < 0.0:
		rate = maxf(rate, 2.4)
	wheel_angle = move_toward(wheel_angle, want, rate * delta)
	var w: Node3D = built.get("wheel")
	if w != null:
		w.rotation.z = -wheel_angle


## Xebec có mái chèo dài: chạy nửa buồm hoặc quay trở thì ra chèo, căng hết buồm / neo / áp mạn thì kéo chèo vào.
const OAR_PUSH := 1.18           # nửa buồm + chèo: nhanh thêm chừng này
var _oar_row := 0.0
var _oar_ph := 0.0


func _update_oars(delta: float) -> void:
	var o := visual.get_node_or_null("Oars") as MeshInstance3D
	if o == null:
		return
	var out := not (sinking or anchored or boarded) and sail_level == 1
	_oar_row = move_toward(_oar_row, 1.0 if out else 0.0, delta * 0.5)
	o.visible = _oar_row > 0.01
	if o.visible:
		if _oar_ph + delta * (1.5 + 0.10 * absf(speed)) >= TAU:
			Sfx.play("oar", global_position, -7.0)
		_oar_ph = fposmod(_oar_ph + delta * (1.5 + 0.10 * absf(speed)), TAU)
		o.set_instance_shader_parameter("row", smoothstep(0.0, 1.0, _oar_row))
		o.set_instance_shader_parameter("phase", _oar_ph)


func _process(delta: float) -> void:
	_update_sails(delta)
	_update_yards(delta)
	_update_oars(delta)
	_update_wheel(delta)
	# Đồ đạc và đèn dưới boong chỉ cần khi camera ở gần.
	var cam := get_viewport().get_camera_3d()
	var hold: Node3D = built.get("hold")
	if cam != null and hold != null:
		hold.visible = cam.global_position.distance_to(global_position) < half_len + 25.0
	_update_doors(delta)
	var pit := visual.get_node_or_null("HatchDark") as Node3D
	if pit != null and hold != null:
		pit.visible = not hold.visible
	var p := global_position
	if sinking:
		_sink_t += delta * sqrt(sink_speed)
		if _sink_t > 11.0:
			queue_free()
			return
	_kick_roll = move_toward(_kick_roll, 0.0, delta * 0.22)
	_kick_pitch = move_toward(_kick_pitch, 0.0, delta * 0.12)
	# Nhấp nhô, chúi ngửa, lắc, sóng đập (scripts/sea_motion.gd).
	motion.update(self, delta)
	# Khói khi tàu sắp chìm.
	if not sinking and hp < max_hp * 0.3:
		_smoke_t -= delta
		if _smoke_t <= 0.0:
			_smoke_t = 0.7
			FX.burst(get_parent(), p + Vector3(0, float(spec["freeboard"]) + 2.0, 0), Color(0.15, 0.14, 0.14, 0.6), 4,
				Vector3.UP, 20.0, 1.5, 3.5, 3.0, 4.0, 3.0, Vector3(0, 1.5, 0))


# ---------- Xoay xà lúc áp mạn (AR1, ShipRig.pose_yards) ----------

var brace := 0.0                # góc xà đang xoay (rad)
var _brace_to := 0.0
var _brace_t := 0.0


## Áp mạn thì kéo xà chếch gần dọc thân để không đâm vào cột, xà, dây tàu bên kia. Hết trận mà còn nằm sát nhau thì giữ
## nguyên, tách ra rồi mới xoay về.
func _update_yards(delta: float) -> void:
	_brace_t -= delta
	if _brace_t <= 0.0:
		_brace_t = 0.4
		_brace_to = 0.0
		if boarded or brace > 0.0 and _yards_close():
			_brace_to = ShipRig.brace_angle(built.get("yards", []), half_beam)
	if brace != _brace_to:
		brace = move_toward(brace, _brace_to, delta * ShipRig.BRACE_RATE)
		ShipRig.pose_yards(self, brace)


## Đặt ngay (hai tàu được đặt sát nhau chứ không kéo móc vào).
func brace_now() -> void:
	_brace_to = ShipRig.brace_angle(built.get("yards", []), half_beam)
	_brace_t = 0.4
	brace = _brace_to
	ShipRig.pose_yards(self, brace)


func _yards_close() -> bool:
	var out := 0.0
	for y: Dictionary in built.get("yards", []):
		out = maxf(out, float(y.w) * 0.5 - half_beam)
	for n: Node in get_tree().get_nodes_in_group("ships"):
		var o := n as Ship
		if o != null and o != self and is_instance_valid(o) and not o.sinking and overlap_with(o, out * 2.0) != Vector3.ZERO:
			return true
	return false


func _update_sails(delta: float) -> void:
	var fill := 0.85 + 0.4 * clampf(Waves.wind, 0.0, 1.0)
	for sail: Dictionary in built["sails"]:
		var want := 1.0 if (sail_level >= int(sail["level"]) and not sinking) else 0.0
		var f: float = move_toward(float(sail["f"]), want, delta * 1.2)
		sail["f"] = f
		var n: Node3D = sail["node"]
		if sail["kind"] == "square":
			n.scale = Vector3(1.0, lerpf(0.05, 1.0, f), lerpf(0.3, 1.0, f))
		else:
			(n as GeometryInstance3D).set_instance_shader_parameter("furl", 1.0 - f)      # cuốn: vải dồn dần về cột / dây chằng
		# Gió càng mạnh, neo đã nhổ thì buồm càng căng.
		(n as GeometryInstance3D).set_instance_shader_parameter("fill", fill * (0.7 if anchored else 1.0))


# ---------- Pháo ----------

## Còn là mục tiêu đáng nhắm không (AH5): tàu đang chìm hoặc đã chiếm xong, đang cháy bỏ trống thì thôi.
func is_target() -> bool:
	return not sinking and not has_meta("doomed")


## Góc bắn trên mặt phẳng ngang miệng nòng (tàu máy). Tàu mình tính cả độ cao miệng pháo: scripts/gun_lay.gd.
static func ballistic_elev(dist: float) -> float:
	var s := clampf(Game.BALL_GRAV * dist / (Game.BALL_SPEED * Game.BALL_SPEED), 0.0, 1.0)
	return 0.5 * asin(s)


func can_fire(side: int) -> bool:
	if sinking or (ammo_limited and Ammo.count(ammo) <= 0):
		return false
	for i in gun_side.size():
		if gun_loaded[side][i] and not gun_broken[side][i] and held_gun != Vector2i(side, i):
			return ports == null or ports.ready()
	return false


## Số khẩu sẵn sàng / tổng số khẩu còn dùng được của một mạn.
func guns_ready(side: int) -> Vector2i:
	var ready := 0
	var ok := 0
	for i in gun_side.size():
		if not gun_broken[side][i]:
			ok += 1
			if gun_loaded[side][i]:
				ready += 1
	return Vector2i(ready, ok)


func _needs(side: int, g: int) -> bool:
	return not gun_loaded[side][g] and not gun_broken[side][g]


## Số người đang đứng nạp khẩu g (ở đúng mạn tổ đang lo). Tàu chưa dựng người: tính từ số người.
func gun_hands(g: int) -> int:
	if crew_spawned:
		var n := 0
		for c_v in crew:
			if is_instance_valid(c_v) and c_v.at_station() and str(c_v.station.kind) == "gun" \
					and int(c_v.station.gun) == g and int(c_v.side_now) == int(gun_side[g]):
				n += 1
		return n
	return clampi(crew_count - 1 - 2 * g, 0, 2)


func _update_guns(delta: float) -> void:
	for g in gun_side.size():
		var side: int = gun_side[g]
		# Khẩu thuyền trưởng đang đứng còn trống: tổ chạy sang nạp cùng.
		var helped := g == held_gun.y and _needs(held_gun.x, g)
		if helped and side != held_gun.x:
			side = held_gun.x
			gun_side[g] = side
			gun_prog[g] = 0.0
		if not _needs(side, g):
			if _needs(1 - side, g):
				gun_side[g] = 1 - side
				gun_prog[g] = 0.0
			continue
		var h := gun_hands(g)
		var rate := (1.0 if h >= 2 else (0.5 if h == 1 else 0.0)) * work_rate
		if helped:
			rate += CAPTAIN_LOAD
		if rate <= 0.0:
			continue
		gun_prog[g] = float(gun_prog[g]) + delta * rate / reload_time
		if float(gun_prog[g]) >= 1.0:
			gun_loaded[side][g] = true
			gun_prog[g] = 0.0


## Đạn trúng tàu ở pos (toàn cục): người quanh đó bị thương / chết, khẩu pháo gần đó có thể hỏng.
func hit_people(pos: Vector3, amount: float, break_chance := 0.6, shard := 25.0) -> int:
	var killed := 0
	var r := 2.6
	if crew_spawned:
		for c_v in crew:
			if not is_instance_valid(c_v) or not c_v.alive:
				continue
			var d: float = (c_v as Node3D).global_position.distance_to(pos)
			if d < r:
				c_v.hurt((shard + amount * 9.0 * (1.0 - d / r)) * (BRACE_TAKE if bracing else 1.0), null, "cannon")
				if not c_v.alive:
					killed += 1
	elif crew_count > 0 and randf() < clampf(amount / 30.0, 0.1, 0.6):
		crew_count -= 1
		killed = 1
	var best := 2.2
	var bs := -1
	var bi := -1
	for side in 2:
		var ms := _muzzles(side)
		for i in ms.size():
			var d2 := (visual.global_transform * (ms[i] as Vector3)).distance_to(pos)
			if d2 < best:
				best = d2
				bs = side
				bi = i
	# Trúng sát khẩu nào thì khẩu đó dễ hỏng (ngay bệ: break_chance, cách 2,2 m: gần như không).
	if bs >= 0 and not gun_broken[bs][bi] and randf() < break_chance * clampf(1.4 - best / 2.2, 0.0, 1.0):
		break_gun(bs, bi)
	return killed


## Khẩu bị bắn hỏng: không bắn được, hình nòng bật khỏi bệ, bốc khói một lúc.
func break_gun(side: int, i: int, fresh := true) -> void:
	gun_broken[side][i] = true
	gun_loaded[side][i] = false
	ShipDamage.show_gun(self, side, i, true)
	if fresh:
		var m: Vector3 = _muzzles(side)[i]
		_smoke_guns.append({"pos": m - Vector3(signf(m.x) * 1.4, 0.0, 0.0), "t": ShipDamage.SMOKE_TIME, "fx": 0.0})
		if crew_managed:
			Game.say(Loc.t("Một khẩu pháo mạn %s bị bắn hỏng!") % Loc.t("trái" if side == 0 else "phải"))
	ShipDamage._store_guns(self)


func fix_gun(side: int, i: int) -> void:
	if not gun_broken[side][i]:
		return
	gun_broken[side][i] = false
	ShipDamage.show_gun(self, side, i, false)
	ShipDamage._store_guns(self)


func _muzzles(side: int) -> Array:
	return built["muzzles_l"] if side == 0 else built["muzzles_r"]


## Bắn một loạt mạn. aim_point = điểm ngắm (Vector3) hoặc null để bắn thẳng ngang mạn.
func fire(side: int, aim_point: Variant = null, err_deg := 1.2) -> bool:
	if not can_fire(side):
		return false
	var sgn := -1.0 if side == 0 else 1.0
	var side_dir := (right() * sgn)
	side_dir.y = 0.0
	side_dir = side_dir.normalized()
	var yaw_off := 0.0
	var elev := deg_to_rad(4.5)
	if aim_point != null:
		var to: Vector3 = (aim_point as Vector3) - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > 1.0:
			yaw_off = clampf(side_dir.signed_angle_to(to / dist, Vector3.UP), -0.5, 0.5)
			elev = ballistic_elev(maxf(dist - half_beam, 5.0))
	# AH1: tàu mình thì từng khẩu tự đặt góc theo độ cao của nó lúc nổ (_shoot), cả loạt cùng rơi vào điểm ngắm.
	var laid: Variant = aim_point if faction == "player" else null
	if laid != null:
		yaw_off = clampf(GunLay.yaw_to(self, side_dir, laid), -0.5, 0.5)
	var ms := _muzzles(side)
	var k := 0
	# Kho còn ít hơn số khẩu đã nạp thì chỉ nổ chừng đó khẩu, các khẩu còn lại giữ nguyên.
	var left := Ammo.count(ammo) if ammo_limited else ms.size()
	for i in ms.size():
		if k >= left:
			break
		if not gun_loaded[side][i] or gun_broken[side][i] or held_gun == Vector2i(side, i):
			continue
		gun_loaded[side][i] = false
		_pending.append({"t": k * 0.07 + randf() * 0.05, "m": ms[i], "dir": side_dir, "yaw": yaw_off, "elev": elev, "err": err_deg, "ammo": ammo, "aim": laid})
		k += 1
	if ammo_limited:
		Ammo.spend(ammo, k)
	return true


## Một khẩu riêng (thuyền trưởng tự bắn): yaw_off lệch so với hướng vuông mạn, elev góc ngóc nòng.
func fire_gun(side: int, i: int, yaw_off: float, elev: float) -> bool:
	if sinking or not gun_loaded[side][i] or gun_broken[side][i] or (ports != null and not ports.ready()):
		return false
	if ammo_limited and Ammo.spend(ammo, 1) < 1:
		return false
	gun_loaded[side][i] = false
	var side_dir := right() * (-1.0 if side == 0 else 1.0)
	side_dir.y = 0.0
	_pending.append({"t": 0.0, "m": _muzzles(side)[i], "dir": side_dir.normalized(), "yaw": yaw_off, "elev": elev, "err": 0.3, "ammo": ammo})
	return true


func _process_pending(delta: float) -> void:
	if _pending.is_empty():
		return
	var keep: Array = []
	for s: Dictionary in _pending:
		s["t"] = float(s["t"]) - delta
		if float(s["t"]) > 0.0:
			keep.append(s)
			continue
		_shoot(s)
	_pending = keep


func _shoot(s: Dictionary) -> void:
	var err := deg_to_rad(float(s["err"]))
	var yaw: float = float(s["yaw"]) + randf_range(-err, err) * 1.6
	var m: Vector3 = visual.global_transform * (s["m"] as Vector3)
	var elev: float = float(s["elev"])
	if s.get("aim") != null:
		elev = GunLay.lay(m, s["dir"], s["yaw"], s["aim"], float(s.get("down", GunLay.MAX_DOWN)))
	elev += randf_range(-err, err) * 0.5
	var d: Vector3 = (s["dir"] as Vector3).rotated(Vector3.UP, yaw)
	var dir := (d * cos(elev) + Vector3.UP * sin(elev)).normalized()
	var ball := Node3D.new()
	ball.set_script(Cannonball)
	ball.set("vel", dir * Game.BALL_SPEED)
	ball.set("shooter", self)
	var kind := str(s.get("ammo", "round"))
	ball.set("dmg", float(spec["dmg"]) * float(s.get("dmg_mult", 1.0)) * float(AMMO_DAMAGE[kind]))
	if kind == "heavy":
		ball.set("life", HEAVY_LIFE)
	elif kind == "chain":
		ball.set("chain", true)
	get_parent().add_child(ball)
	ball.global_position = m + dir * 0.6
	FX.muzzle_blast(get_parent(), m, dir, 1.0)
	Sfx.play("cannon_big" if float(spec["dmg"]) >= 13.0 else "cannon", m, 0.0, 1.0 if float(spec["dmg"]) >= 12.0 else 1.06)
	if faction == "player":
		# Tàu mình nã loạt mạn: màn hình giật nhẹ.
		FX.shake(0.16, 0.22)


# ---------- Súng bắn đuổi, pháo cối ----------

## Hai khẩu súng ở mũi bắn thẳng về phía trước (hoặc về điểm ngắm trong góc ±30°).
func fire_chase(aim_point: Variant, dmg_mult := 1.0) -> bool:
	if sinking or chase_reload > 0.0 or (ammo_limited and Ammo.count("round") <= 0):
		return false
	chase_reload = CHASE_TIME
	var f := forward()
	f.y = 0.0
	f = f.normalized()
	var yaw_off := 0.0
	var elev := deg_to_rad(3.0)
	if aim_point != null:
		var to: Vector3 = (aim_point as Vector3) - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > 1.0:
			yaw_off = clampf(f.signed_angle_to(to / dist, Vector3.UP), -0.52, 0.52)
			elev = ballistic_elev(maxf(dist - half_len, 5.0))
	var p: Dictionary = built["profile"]
	var y: float = ShipBuilder.deck_y(p, 0.06) + 0.6
	var z: float = ShipBuilder.z_at(p, 0.06, y) - 0.3
	var from: Array = chase_muzzles if not chase_muzzles.is_empty() else [Vector3(-0.45, y, z), Vector3(0.45, y, z)]
	for i in (Ammo.spend("round", from.size()) if ammo_limited else from.size()):
		_pending.append({"t": 0.12 * i, "m": from[i], "dir": f, "yaw": yaw_off, "elev": elev, "err": 0.8, "dmg_mult": 0.8 * dmg_mult,
			"aim": aim_point if faction == "player" else null, "down": GunLay.END_DOWN})
	return true


## Hai pháo đuôi bắn về phía sau: về điểm ngắm (kẹp trong cung) hoặc thẳng ra sau.
func fire_stern(aim_point: Variant = null, err_deg := 0.9) -> bool:
	var ms: Array = built.get("stern_muzzles", [])
	if sinking or stern_reload > 0.0 or ms.is_empty() or (ammo_limited and Ammo.count("round") <= 0):
		return false
	var f := -forward()
	f.y = 0.0
	f = f.normalized()
	var yaw_off := 0.0
	var elev := deg_to_rad(3.5)
	if aim_point != null:
		var to: Vector3 = (aim_point as Vector3) - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > 1.0:
			yaw_off = clampf(f.signed_angle_to(to / dist, Vector3.UP), -STERN_ARC, STERN_ARC)
			elev = ballistic_elev(maxf(dist - half_len, 5.0))
	stern_volley(f, yaw_off, elev, err_deg, aim_point if faction == "player" else null)
	return true


func stern_volley(dir: Vector3, yaw_off: float, elev: float, err_deg: float, aim: Variant = null) -> void:
	stern_reload = STERN_TIME
	var ms: Array = built.get("stern_muzzles", [])
	for i in (Ammo.spend("round", ms.size()) if ammo_limited else ms.size()):
		_pending.append({"t": 0.15 * i, "m": ms[i], "dir": dir, "yaw": yaw_off, "elev": elev, "err": err_deg, "aim": aim, "down": GunLay.END_DOWN})


## Pháo cối: n quả đạn bắn vòng cung cao, nổ lan bán kính 12 m quanh điểm rơi.
func fire_mortar(target: Vector3, shells: int, dmg_mult := 1.0) -> bool:
	if sinking or mortar_reload > 0.0:
		return false
	if ammo_limited:
		shells = Ammo.spend("bomb", shells)
		if shells <= 0:
			return false
	var to := target - global_position
	to.y = 0.0
	var dist := clampf(to.length(), 60.0, 520.0)
	var dir := to.normalized() if to.length() > 1.0 else forward()
	mortar_reload = MORTAR_TIME
	var th := deg_to_rad(55.0)
	var p: Dictionary = built["profile"]
	var mid := visual.global_transform * Vector3(0, ShipBuilder.deck_y(p, 0.5) + 1.0, ShipLayout.z_of(p, 0.5))
	for m: Mortar in mortars:
		m.fire(dir)
		FX.muzzle_blast(get_parent(), m.muzzle(), m.muzzle_dir(), 1.3)
	for i in shells:
		var origin := mid + Vector3(0, 0.5 * i, 0)
		var aim := dir
		var range_h := dist
		if not mortars.is_empty():
			# Đạn ra từ miệng cối (chia đều cho các khẩu), tính lại hướng và tầm từ đó.
			var m2: Mortar = mortars[i % mortars.size()]
			origin = m2.muzzle() + Vector3(0, 0.12 * floorf(i / float(mortars.size())), 0)
			var to2 := target - origin
			to2.y = 0.0
			range_h = clampf(to2.length(), 60.0, 520.0)
			aim = to2.normalized() if to2.length() > 1.0 else dir
		var v := sqrt(Game.BALL_GRAV * range_h / sin(2.0 * th))
		var spread := Vector3(randf_range(-6.0, 6.0), 0, randf_range(-6.0, 6.0)) / range_h
		var d2 := (aim + spread).normalized()
		var vel := d2 * cos(th) * v * randf_range(0.97, 1.03) + Vector3.UP * sin(th) * v
		var ball := Node3D.new()
		ball.set_script(Cannonball)
		ball.set("vel", vel)
		ball.set("shooter", self)
		ball.set("dmg", float(spec["dmg"]) * 3.0 * dmg_mult)
		ball.set("splash_radius", 12.0)
		ball.set("life", 20.0)
		get_parent().add_child(ball)
		ball.global_position = origin
	if mortars.is_empty():
		FX.muzzle_blast(get_parent(), mid + Vector3(0, 1.0, 0), Vector3.UP, 1.3)
	Sfx.play("cannon_big", mid, 3.0)
	if faction == "player":
		FX.shake(0.25, 0.3)
	return true


# ---------- Sát thương ----------

func _lose_hp(amount: float) -> void:
	hp = maxf(minf(hp, 1.0) if keeps_afloat else 0.0, hp - amount)


## Một viên đạn pháo xuyên được vỏ tàu này bao nhiêu phần (cannonball.gd nhân vào sát thương; dùng cho mọi phe).
func oak() -> float:
	return lerpf(OAK_K.x, OAK_K.y, clampf((half_len * 2.0 - OAK_LEN.x) / (OAK_LEN.y - OAK_LEN.x), 0.0, 1.0))


func take_damage(amount: float, pos: Vector3, attacker: Node) -> void:
	if sinking:
		return
	amount *= 1.0 - mate_armor
	if bracing:
		amount *= BRACE_TAKE
	_lose_hp(amount)
	# Tự trúng thùng thuốc nổ mình rải (Hỏa Long Đỏ) thì giữ người bắn trước đó: không thì nó chìm vì lửa / thủng
	# do người chơi gây ra mà không ai được tính (R2, 15/12: hạ Hỏa Long Đỏ mà không ghi đã hạ, không thưởng).
	if attacker != self:
		last_attacker = attacker if is_instance_valid(attacker) else null
		fire_t = ShipDamage.UNDER_FIRE_T
	if has_meta("doomed"):
		DoomedFuse.stray_hit(self, attacker if is_instance_valid(attacker) else null)
	_last_hit = visual.to_local(pos)
	# Tàu chịu được nhiều đạn hơn thì mỗi viên cũng bớt giết người, hỏng pháo: cả trận mất người như trước.
	hit_people(pos, amount, 0.6 * oak(), 25.0 * oak())
	_maybe_hazard(pos, amount)
	morale = maxf(0.0, morale - amount / max_hp * 30.0)
	FX.hull_hit(get_parent(), pos, self, amount)
	damaged.emit(self, amount)
	if hp <= 0.0:
		_start_sinking()


## Thời tiết đánh vào tàu: không tính là bị địch bắn (không báo động chiến đấu).
func weather_damage(amount: float, pos: Vector3) -> void:
	if sinking:
		return
	amount *= 1.0 - mate_armor
	if bracing:
		amount *= BRACE_TAKE
	_lose_hp(amount)
	hit_people(pos, amount * 0.5)
	morale = maxf(0.0, morale - amount / max_hp * 30.0)
	FX.hull_hit(get_parent(), pos, self, amount)
	if hp <= 0.0:
		last_attacker = null
		_start_sinking()


func kick(roll: float, pitch: float) -> void:
	var k := clampf(1.3 - half_len / 50.0, 0.45, 1.0)     # tàu lớn chao ít hơn
	_kick_roll = roll * k
	_kick_pitch = pitch * k


## Nước vỡ ván: thêm một lỗ thủng ở hầm.
func add_leak() -> void:
	if sinking or hazards.size() >= 6:
		return
	var n: int = prof.n
	var r := ShipLayout.level_range(prof, n)
	var z := randf_range(r.x + 1.0, r.y - 1.0)
	var side := 1.0 if randf() < 0.5 else -1.0
	add_hazard("leak", Vector3(side * (ShipLayout.hold_half_width(prof, z, n) - 0.35), ShipLayout.level_y(prof, n), z), n)


func _maybe_hazard(pos: Vector3, amount: float) -> void:
	if hazards.size() >= 6:
		return
	var local := visual.to_local(pos)
	var k := clampf(amount / 12.0, 0.4, 1.6)
	var z := clampf(local.z, -half_len * 0.6, half_len * 0.6)
	var side := 1.0 if local.x >= 0.0 else -1.0
	if local.y < 1.6 and randf() < 0.22 * k:
		var n: int = prof.n
		var r := ShipLayout.level_range(prof, n)
		var lz := clampf(z, r.x + 1.0, r.y - 1.0)
		add_hazard("leak", Vector3(side * (ShipLayout.hold_half_width(prof, lz, n) - 0.35), ShipLayout.level_y(prof, n), lz), n)
	elif randf() < 0.14 * k:
		# Gần kho thuốc súng thì lửa có thể bén xuống đó.
		for room: Dictionary in ShipLayout.rooms(prof):
			if str(room.kind) == "thuoc_sung" and z > float(room.z0) - 2.0 and z < float(room.z1) + 2.0 and randf() < 0.35:
				var pz := clampf(z, float(room.z0) + 1.0, float(room.z1) - 1.0)
				add_hazard("fire", Vector3(0.8 * side, ShipLayout.level_y(prof, int(room.level)), pz), int(room.level), true)
				return
		var dz := clampf(z, ShipLayout.z_of(prof, 0.2), ShipLayout.z_of(prof, 0.7))
		var x := side * ShipLayout.deck_half_width(prof, dz) * 0.4
		add_hazard("fire", ShipLayout.off_hole(prof, Vector3(x, ShipLayout.floor_y(prof, x, dz), dz)), 0)


func add_hazard(kind: String, at: Vector3, level: int, powder := false) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.15) if kind == "fire" else Color(0.4, 0.7, 1.0)
	light.light_energy = 3.0 if kind == "fire" else 0.8
	light.omni_range = 5.0
	light.position = at + Vector3(0, 0.6, 0)
	visual.add_child(light)
	hazards.append({"type": kind, "pos": at, "level": level, "work": 0.0, "age": 0.0, "powder": powder, "light": light, "fx": 0.0})
	hazard_started.emit("powder" if powder else kind)


func _remove_hazard(h: Dictionary) -> void:
	h["done"] = true
	_stop_fire_fx(h)
	if is_instance_valid(h.light):
		(h.light as Node).queue_free()
	hazards.erase(h)


func _stop_fire_fx(h: Dictionary) -> void:
	var n: Variant = h.get("fxn")
	if is_instance_valid(n):
		FX.fire_stop(n)


func _hazard_workers(h: Dictionary) -> Array:
	return crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.alive and c.ship == self and is_same(c.dc, h))


func _update_hazards(delta: float) -> void:
	if hazards.is_empty():
		return
	_hz_t -= delta
	var tick := _hz_t <= 0.0
	if tick:
		_hz_t = 0.5
	for h: Dictionary in hazards.duplicate():
		if not (keeps_afloat and bool(h.powder)):      # đang bị giữ không cho nổ thì ngòi không cháy dồn
			h.age = float(h.age) + delta
		var fire: bool = h.type == "fire"
		_lose_hp(max_hp * (0.0025 if fire else 0.00125) * delta)      # AQ2: trận dài hơn nên cháy, thủng rút chậm lại bấy nhiêu
		var working := 0
		if crew_spawned:
			var gang := _hazard_workers(h)
			for c: Variant in gang:
				if c.route.is_empty():
					working += 1
			if tick:
				if gang.size() < 3:
					_send_damage_control(h, 3 - gang.size())
				if fire:
					for c_v: Variant in crew:
						if is_instance_valid(c_v) and c_v.alive and c_v.ship == self and c_v.position.distance_to(h.pos) < 1.3:
							c_v.hurt(4.0, null, "fire")
		else:
			working = 2 if crew_count > 4 else 0
		h.work = float(h.work) + delta * working * (1.0 + mate_repair)
		_one_hazard_fx(h, delta)
		if float(h.work) >= (FIRE_WORK if fire else LEAK_WORK):
			_remove_hazard(h)
		elif bool(h.powder) and float(h.age) >= POWDER_FUSE and not keeps_afloat:
			var at: Vector3 = visual.global_transform * (h.pos as Vector3)
			_remove_hazard(h)
			_lose_hp(max_hp * 0.4)
			hit_people(at, 40.0, 0.8)
			# Kho thuốc nằm dưới boong: quả cầu lửa trồi lên khỏi mặt boong.
			FX.explosion(get_parent(), visual.global_transform * Vector3(0, ShipBuilder.deck_y(prof, ShipLayout.t_of(prof, (h.pos as Vector3).z)), (h.pos as Vector3).z), 1.6)
			Sfx.play("cannon_big", at, 5.0)
			hazard_started.emit("blast")
	if hp <= 0.0 and not sinking:
		_start_sinking()


## Lửa / nước phụt ở một chỗ cháy / thủng (mỗi 0,25 / 0,6 giây một đợt hạt).
func _one_hazard_fx(h: Dictionary, delta: float) -> void:
	var fire: bool = h.type == "fire"
	h.fx = float(h.fx) - delta
	if float(h.fx) > 0.0 or not is_inside_tree():
		return
	h.fx = 0.25 if fire else 0.6
	var g: Vector3 = visual.global_transform * (h.pos as Vector3)
	if fire:
		# Tàu đang chìm: chỗ cháy đã ngập thì tắt.
		if sinking and g.y < Waves.height(g.x, g.z) + 0.1:
			_stop_fire_fx(h)
			return
		if FX.juice:
			if not h.has("fxn"):
				h["fxn"] = FX.fire_emitter(visual, h.pos)
			return
		FX.burst(get_parent(), g + Vector3(0, 0.2, 0), Color(1.0, 0.35, 0.05, 0.95), 18, Vector3.UP, 24.0, 0.8, 2.6, 0.8, 1.9, 0.8, Vector3(0, 1.6, 0))
		FX.burst(get_parent(), g + Vector3(0, 0.5, 0), Color(1.0, 0.75, 0.2, 0.9), 8, Vector3.UP, 14.0, 1.0, 2.4, 0.6, 1.1, 0.6, Vector3(0, 1.4, 0))
		FX.burst(get_parent(), g + Vector3(0, 1.8, 0), Color(0.10, 0.09, 0.08, 0.7), 4, Vector3.UP, 30.0, 1.0, 2.2, 2.5, 3.0, 2.2, Vector3(0, 1.2, 0))
	elif not sinking:
		FX.burst(get_parent(), g + Vector3(0, 0.4, 0), Color(0.55, 0.75, 0.9, 0.8), 5, Vector3.UP, 40.0, 1.0, 2.5, 0.4, 0.7, 0.5, Vector3(0, -6.0, 0))


## Tàu đang chìm: lửa vẫn cháy (chỉ hình, không còn ai dập, không trừ máu nữa) cho tới khi ngập.
func _hazard_fx(delta: float) -> void:
	for h: Dictionary in hazards:
		_one_hazard_fx(h, delta)


## Gọi người tới chỗ cháy / thủng: trước hết dự bị và người kéo buồm; tàu thiếu người thì rút
## pháo thủ, cùng đường mới tới người lái (để cháy tới chìm thì còn lái gì nữa).
func _send_damage_control(h: Dictionary, n: int) -> void:
	var busy := _hazard_workers(h).size()
	for kinds: Array in [["reserve", "sail"], ["gun"], ["helm"]]:
		# Đã có người đang làm thì không rút thêm pháo thủ, người lái.
		if kinds[0] != "reserve" and busy > 0:
			return
		for c_v: Variant in crew:
			if n <= 0:
				return
			# Người đang sửa chữa (vá thân, buồm, pháo) bỏ việc đó đi dập lửa / bịt thủng trước.
			if not is_instance_valid(c_v) or not c_v.alive or c_v.ship != self or (c_v.dc != null and not (c_v.dc as Dictionary).has("job")) or c_v.shooter or c_v.muster:
				continue
			if str(c_v.station.get("kind", "")) in kinds:
				c_v.go_damage_control(h, n)
				n -= 1
				busy += 1


func repair_full() -> void:
	for h: Dictionary in hazards.duplicate():
		_remove_hazard(h)
	hp = max_hp
	for side in 2:
		for i in gun_side.size():
			fix_gun(side, i)
	gun_fix.clear()
	ShipDamage.set_tear(self, 0.0)
	for kind: String in repairs.keys():
		ShipDamage.end_job(self, kind)
	_hull_left = 0.0
	_sail_left = 0.0
	FX.clear_marks(self)


func _sink_blast() -> void:
	if not is_instance_valid(visual) or not is_inside_tree() or has_meta("founder"):      # founder: thủng rồi chìm êm (AH4)
		return
	FX.explosion(get_parent(), visual.global_transform * Vector3(0, ShipBuilder.deck_y(prof, 0.5) - 0.5, ShipLayout.z_of(prof, 0.45)), clampf(half_len / 16.0, 0.9, 1.6))
	Sfx.play("cannon_big", global_position, 4.0)
	Sfx.play("wood_break", global_position, 4.0, 0.8)
	# Vật thể văng lên trời, thân gãy đôi hoặc toác một lỗ lớn (scripts/ship_wreck.gd).
	ShipWreck.blow(self)
	# Tàu nào nổ cũng tạt sang tàu và người đứng gần (tàu máy đánh nhau cũng vậy).
	var w := get_parent()
	if w != null and w.has_method("focus_position") and not has_meta("no_splash"):
		Blast.splash(w, self, global_position + Vector3.UP * 3.0, 1.0)


## Khoảng chừa giữa thân tàu đang chìm và tàu khác.
const SINK_GAP := 1.5


## Vectơ (toàn cục, ngang) phải dời tàu này để thân nó (hình chữ nhật trên mặt nước, kể cả mũi vát,
## nở thêm gap) hết chồng lên tàu o. ZERO nếu hai tàu không chồng nhau.
func overlap_with(o: Ship, gap: float) -> Vector3:
	var d := Vector2(global_position.x - o.global_position.x, global_position.z - o.global_position.z)
	var fa := Vector2(forward().x, forward().z).normalized()
	var fb := Vector2(o.forward().x, o.forward().z).normalized()
	var ra := Vector2(-fa.y, fa.x)
	var rb := Vector2(-fb.y, fb.x)
	var la := half_len * 1.1
	var lb := o.half_len * 1.1
	var best := INF
	var axis := Vector2.ZERO
	for ax: Vector2 in [fa, ra, fb, rb]:
		var pa := la * absf(fa.dot(ax)) + half_beam * absf(ra.dot(ax))
		var pb := lb * absf(fb.dot(ax)) + o.half_beam * absf(rb.dot(ax))
		var dist := d.dot(ax)
		var ov := pa + pb + gap - absf(dist)
		if ov <= 0.0:
			return Vector3.ZERO
		if ov < best:
			best = ov
			axis = ax * (signf(dist) if absf(dist) > 0.001 else 1.0)
	return Vector3(axis.x, 0.0, axis.y) * best


## Tàu đang chìm nhường chỗ: tàu khác nằm sát / lấn vào thì đẩy tàu chìm ra xa (lấn vào trong 0,9 m cuối
## thì dời ngay, phần khoảng chừa còn lại thì trôi ra từ từ). Tàu đang chìm không còn va chạm vật lý nên phải tự làm.
func _sink_clear(delta: float) -> void:
	for o_v: Variant in get_tree().get_nodes_in_group("ships"):
		if not is_instance_valid(o_v) or o_v == self:
			continue
		var o := o_v as Ship
		if o == null:
			continue
		var mtv := overlap_with(o, SINK_GAP)
		var need := mtv.length()
		if need <= 0.0:
			continue
		# Hai tàu cùng chìm: mỗi tàu nhường một nửa.
		var share := 0.5 if o.sinking else 1.0
		var step := minf(need, maxf(need - SINK_GAP * 0.4, 0.0) + 1.2 * delta) * share
		global_position += mtv / need * step


func _start_sinking() -> void:
	sinking = true
	sail_level = 0
	collision_layer = 0
	collision_mask = 1
	Sfx.play("sink", global_position, 3.0)
	# Tàu vỡ: một tiếng nổ lớn giữa thân (lửa bén kho thuốc) ngay sau khi bắt đầu chìm.
	get_tree().create_timer(randf_range(0.35, 0.8)).timeout.connect(_sink_blast)
	# Kẻ bắn có thể đã chìm và biến mất trước (vd tàu mình chìm vì cháy): không chuyền đối tượng đã huỷ đi.
	sunk.emit(self, last_attacker if is_instance_valid(last_attacker) else null)
