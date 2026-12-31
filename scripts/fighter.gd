class_name Fighter
extends Node3D
## Người do máy điều khiển: lính gác / hải tặc (team "enemy") và thuỷ thủ của người chơi (team "crew").
## Đứng trên đất liền (ship == null, toạ độ toàn cục) hoặc trên boong một con tàu (toạ độ cục bộ của ship.visual).

const WALK := 1.5
const RUN := 4.3
const HIT_AT := 0.5           # giây từ lúc vung tay tới lúc lưỡi chạm
const KNOCK_T := 0.85         # ngã do sức nổ
const GETUP_T := 1.5          # lồm cồm bò dậy
const EYE := Vector3(0, 1.6, 0)
const REACH_Y := 1.5        # chênh cao hơn chừng này thì kiếm không tới
const CLIMB_DH := 1.2       # áp mạn: boong đích cao hơn chừng này thì bám mạn trèo, thấp hơn thì đu dây / nhảy xuống
const MELEE_GUARD := 0.66   # trận đổ bộ: xác suất người máy đỡ được nhát của người máy (đánh nhau lâu, không trâu máu)
const MELEE_GUARD_CREW := 0.76   # thuỷ thủ mình đỡ giỏi hơn: họ chết là mất hẳn
const BATTLE_PISTOL := 0.4       # trận đổ bộ: người máy bắn súng ngắn vào nhau khó trúng (chen lấn)

var world: Node
var team := "enemy"
var alive := true
var hp := 80.0
var max_hp := 80.0
var display_name := "Hải tặc"
var human: Human
var ship: Ship = null
var flung := false             # đang bị kéo ngã khỏi mép / vào bụi: scripts/silent_kill.gd lo chuyển động
## Có mang súng: súng thấy được trên người. Một nửa số đó đeo súng dài, chia sẵn từ đầu (không đổi súng trước mắt).
var has_pistol := false:
	set(on):
		has_pistol = on
		if not on:
			_aim_t = -1.0          # đang giơ súng mà bị tước súng thì thôi bắn
		if human != null:
			if on:
				human.set_arms(human.melee_id, _own_gun())      # chọn súng trước rồi mới cho hiện: đồ đeo chỉ dựng một lần
			human.set_show_gun(on)
var _loaded := true             # súng đang có đạn; bắn xong phải nạp tay (_reload_step) mới bắn được phát nữa
var _load_left := 0.0           # còn nạp chừng này giây nữa
var _sway_t := randf() * 0.5
var state := "idle"          # idle | lure (đi xem chỗ có tiếng / xác) | combat | search | dead
var meter := 0.0             # mức phát hiện người chơi 0..1
var calm_t := 0.0            # còn chừng này giây không để ý người đứng sát sau lưng (vừa bị móc túi)
var home := Vector3.ZERO
var points: Array = []       # điểm tuần tra (cùng hệ toạ độ với position)
var job := "idle"            # việc khi rảnh: idle | helm | sit | fix | patrol
var loot := 30
var damage := 14.0

var _pt := 0
var _wait := 0.0
var _target: Node = null
var _last_seen := Vector3.ZERO
var _lure_at := Vector3.ZERO
var _lure_t := 0.0             # đã đứng ngó ở chỗ đó bao lâu
var _lure_run := false
var _rod: FishingRod = null    # cần câu, chỉ có khi đang đứng câu
var _scan_t := randf() * 0.4   # lúc ngó tìm xác đồng bọn lần tới
var _slide_side := 1.0          # đang men chướng ngại bên nào
var _chase: Array = []         # lộ trình đuổi trên tàu (qua cầu thang)
var _chase_t := 0.0
var _chase_stuck := 0.0
var _pace := 0.0               # tốc độ đuổi thật, trung bình khoảng 0,1 giây (m/s)
var _still_t := 0.0             # đuổi mà không nhích được bao lâu (để không chạy tại chỗ)
var _chase_goal := Vector3.INF # điểm đang nhắm, khoảng gần nhất đã đạt, và đã bao lâu không gần thêm
var _chase_best := INF
var _chase_noprog := 0.0
var _chase_tries := 0
var _atk_cd := 1.0
var _atk_t := -1.0
var _atk_hit := false
var _shoot_cd := 3.0
var _aim_t := -1.0
var _stagger := 0.0
var _search_t := 0.0
var _dead_t := 0.0
var trav: Dictionary = {}     # đang sang tàu khác: {kind: climb|swing|jump|hop, from, to, t, ...} (toạ độ cục bộ tàu đích)
var _cross: Dictionary = {}   # được lệnh sang tàu địch: {ship, rail, dest, tries} (đi ra lan can rồi mới sang)
var _rope: MeshInstance3D = null
var _fall_v := 0.0
var _alerted_sound := false
var _think_t := randf() * 0.3   # lúc chọn lại mục tiêu gần nhất (nhẹ máy khi đông người)
# Thuỷ thủ của người chơi (job "station"): bản ghi trong Game.crew, trạm đang giữ, lộ trình tới trạm.
var crew_id := -1
var station: Dictionary = {}
var route: Array = []
var _route_stuck := 0.0
var _way: DeckSearch = null      # đang dò đường vòng (DeckSearch), điểm nhắm lúc bắt đầu dò, đã thử tới lưới mịn thứ mấy
var _way_goal := Vector3.INF
var _way_chase := false          # đang dò cho lúc đuổi đánh (_chase_on_ship), không phải cho lộ trình về trạm
var _way_k := 0
var _way_near: Array = []        # không tới được đích thì đây là đường tới chỗ gần đích nhất
var _hold_t := 0.0               # không có lối: đứng chờ chừng này rồi mới dò lại
var _away := false              # đang tránh ra cho _aside đi qua (GiveWay); cờ riêng vì _aside có thể đã bị huỷ
var _aside: Fighter = null
static var way_asks := 0        # số lần có người nhường lối (kiểm thử đọc)
var _aside_t := 0.0
var _asked: Array = []          # những người đang tránh ra cho mình
var _ask_t := 0.0               # vừa xin đường xong thì chờ chừng này mới xin lại
var _wait_t := 0.0
var _trip_goal := Vector3.INF  # đích cuối đang đi, quãng còn lại ngắn nhất đã đạt, và bao lâu chưa ngắn thêm
var _trip_best := INF
var _trip_t := 0.0
var _queue_t := 0.0            # đã đứng chờ người phía trước bao lâu
var _route_goal := Vector3.INF
var _route_best := INF
static var parry_chance := 0.25
static var parry_boss := 0.45
var _parry_cd := 0.0
var _getup := false
var sleep_t := 0.0            # > 0: đang ngủ vì tiêu thuốc
var berserk_t := 0.0          # > 0: phát cuồng, đánh chính đồng bọn
var blind_t := 0.0            # > 0: sặc khói, không thấy gì
var _pocket: Array = []          # lần dò cuối cho thấy đang bị nhốt trong hốc này (DeckSearch.pocket)
var _squeeze := Vector3.INF      # đang nghiêng người lách qua khe tới đây
var _squeeze_via := Vector3.INF  # nhích vào giữa khe trước đã
var _squeeze_n := 0
var _around_goal := Vector3.INF   # điểm đã thử tìm đường vòng (khỏi tìm lại mãi)
var _around_at := Vector3.INF     # đứng ở đâu lúc dò
var _around_t := 0.0             # dò lần trước cách đây bao lâu
var _around_n := 0
var _wounds_loaded := false    # thuỷ thủ mình: đã lấy lại máu từ bản ghi chưa
var fresh := true              # vừa dựng (trạm xá đặt thẳng vào giường, khỏi đi bộ)
var _bed_t := -1.0             # trạm xá: >= 0 = đang ngả người / đã nằm trên giường
var _bed_from := Vector3.ZERO
var _bed_yaw := 0.0
const BED_LIE_T := 1.4
var side_now := 0              # pháo thủ: đang đứng ở mạn nào của cặp khẩu (0 trái, 1 phải)
var muster := false            # đã rời trạm lên boong đánh giáp lá cà
var spot: Dictionary = {}      # chỗ sinh hoạt đang tới / đang làm (lúc biển yên)
var _spot_t := 0.0             # còn làm bao lâu thì đổi việc
var _stand_to: Variant = null  # vừa đứng dậy khỏi ghế: bước ra chỗ này trước
var shooter := false           # được giao bắn súng sang tàu bên kia (từ lan can)
var dc: Variant = null         # đám cháy / lỗ thủng đang được giao xử lý (Dictionary trong Ship.hazards), hoặc việc sửa (Ship.repairs)
var repair_k := 0              # việc sửa: đứng ở chỗ thứ mấy trong job.spots
var _fetch := 1                # việc sửa: 0 = đang đi / đang lấy vật liệu ở hầm, 1 = mang tới chỗ làm
var _fetch_t := 0.0
var rail_yaw := 0.0
var musket_t := randf_range(1.0, 5.0)   # còn bao lâu thì nạp xong để bắn phát nữa
var _shoot_anim := 0.0
static var route_snaps := 0     # số lần phải bước thẳng vì kẹt (kiểm thử đọc)
static var musket_shots := 0     # số phát súng bắn qua tàu bên (kiểm thử đọc)
static var musket_hits := 0
const LAY_T := 0.4            # đổ người vào chỗ trống trong chừng này giây
var _lay_from := Vector3.ZERO
var _lay_yaw := 0.0
var _lay_to: Dictionary = {}
var _lay_k := 0.0


## man: người đã dựng và đeo đồ sẵn (CrewPrep.take), không có thì dựng tại chỗ.
static func spawn(w: Node, parent: Node3D, pos: Vector3, team_name: String, outfit: Variant, on_ship: Ship = null, made: Fighter = null, man: Human = null) -> Fighter:
	var f := made if made != null else Fighter.new()
	f.world = w
	f.team = team_name
	f.ship = on_ship
	parent.add_child(f)
	f.position = pos
	f.home = pos
	f.human = man if man != null else Human.create(outfit, randi() & 0xffff)
	f.add_child(f.human)
	if man == null:
		f.human.show_gun = false            # mặc định không súng; nơi dựng người đặt has_pistol
		f.human.pistol_at = "nguc" if randi() % 3 > 0 else "that_lung"
		f.human.set_arms(Weapons.random_melee(randi()), "sung_ngan")
	f.rotation.y = randf() * TAU
	f._wait = randf() * 4.0
	(w.get("combatants") as Array).append(f)
	return f


func _own_gun() -> String:
	return "sung_truong" if has_pistol and get_instance_id() % 2 == 0 else "sung_ngan"


## Trả lại súng riêng sau khi thôi giữ súng dài của tàu.
func _gun_back() -> void:
	if not has_pistol:
		human.set_show_gun(false)      # cất trước, khỏi dựng đồ đeo của khẩu sắp không mang
	human.set_arms(human.melee_id, _own_gun())
	human.set_show_gun(has_pistol)


func space_key() -> int:
	if ship == null:
		return 0
	if not trav.is_empty() or (muster and not route.is_empty() and ShipLayout.deck_of(ship.prof, position) > 0):
		return -get_instance_id()
	# Thuỷ thủ dưới boong hoặc trên chòi: không cùng chỗ với trận đánh trên boong.
	if job == "station" and (str(station.get("kind", "")) == "top" and route.is_empty() or ShipLayout.deck_of(ship.prof, position) > 0):
		return -ship.get_instance_id()
	return ship.get_instance_id()


## Đang đứng đúng trạm (đã đi tới nơi).
func at_station() -> bool:
	return job == "station" and alive and route.is_empty() and not _away and not station.is_empty() and spot.is_empty() and dc == null


## Pháo thủ và người dự bị được đi sinh hoạt khi tàu không báo động.
func _may_wander() -> bool:
	return str(station.get("kind", "")) in ["gun", "reserve"] and not ship.alarm and not muster and dc == null


## Lộ trình từ chỗ đang đứng; đang ngồi trên ghế thì đứng dậy bước ra lối đi trước.
func _route_from_here(to: Vector3) -> Array:
	if _stand_to == null:
		return Crew.route(ship.prof, position, to)
	var out: Array = [_stand_to]
	out.append_array(Crew.route(ship.prof, _stand_to, to))
	_stand_to = null
	return out


func _release_spot() -> void:
	if spot.is_empty():
		return
	if spot.has("seat") and position.distance_to(spot.seat) < position.distance_to(spot.pos) + 0.1:
		_stand_to = spot.pos
	if _nap >= 0.0:
		# Đang nằm võng: ngồi dậy, bước xuống cạnh võng rồi mới đi đâu thì đi.
		_nap = -1.0
		_stand_to = spot.pos
		human.wear_gear(true)
		if alive:
			_lay_to = {"pos": spot.pos, "yaw": rotation.y}
			_lay_from = position
			_lay_yaw = rotation.y
			_lay_k = 0.0
			_stagger = maxf(_stagger, GETUP_T)
			human.restart("u2/LayToIdle", 0.2)
	var claims: Dictionary = ship.get_meta("spot_claims", {})
	if claims.get(int(spot.idx)) == self:
		claims.erase(int(spot.idx))
	spot = {}


var _nap := -1.0             # >= 0: đang ngả người / đã nằm trên võng
var _nap_from := Vector3.ZERO
var _nap_yaw := 0.0


func _nap_step(delta: float) -> void:
	if _nap < 0.0:
		_nap = 0.0
		_nap_from = position
		_nap_yaw = rotation.y
		_spot_t = randf_range(70.0, 160.0)
		human.set_weapon("none", true)
		human.wear_gear(false)
		human.lie_down(BED_LIE_T)
	if _nap < BED_LIE_T:
		_nap = minf(BED_LIE_T, _nap + delta)
		var k := smoothstep(0.0, 1.0, _nap / BED_LIE_T)
		position = _nap_from.lerp(spot.lie, k) + Vector3(0, sin(PI * k) * 0.12, 0)
		rotation.y = lerp_angle(_nap_yaw, float(spot.yaw), k)
		return
	_spot_t -= delta
	if _spot_t <= 0.0:
		_release_spot()


## Chọn việc mới: chỗ còn trống, ưu tiên tầng đang đứng (pháo thủ thích boong, người dự bị thích dưới boong).
func _pick_spot() -> void:
	var spots: Array = ship.get_meta("spots", [])
	if spots.is_empty():
		return
	var claims: Dictionary = ship.get_meta("spot_claims", {})
	ship.set_meta("spot_claims", claims)
	var here := ShipLayout.deck_of(ship.prof, position)
	var night := Game.day_time > 19.5 or Game.day_time < 4.5
	var best := -1
	var best_score := -1e9
	for k in spots.size():
		var sp: Dictionary = spots[k]
		if claims.has(k) and is_instance_valid(claims[k]):
			continue
		if str(sp.act) == "dance" and not night:
			continue
		var score := randf() * 3.0 - absf(float(int(sp.level) - here)) * 1.2
		if str(sp.act) == "sleep":
			score += 4.0 if night else -0.6      # đêm thì gần hết anh em rảnh tay xuống ngủ
		if str(station.kind) == "gun" and int(sp.level) == 0:
			score += 1.5
		if str(station.kind) == "reserve" and int(sp.level) > 0:
			score += 1.0
		if score > best_score:
			best_score = score
			best = k
	if best < 0:
		return
	spot = (spots[best] as Dictionary).duplicate()
	spot["idx"] = best
	claims[best] = self
	route = _route_from_here(spot.pos)
	_spot_t = randf_range(18.0, 45.0)


func _do_life(delta: float) -> void:
	if spot.is_empty():
		_pick_spot()
		if spot.is_empty():
			human.play(Human.A_IDLE)
		return
	if spot.has("lie"):
		_nap_step(delta)
		return
	_turn(float(spot.yaw), -5.0, delta)
	if spot.has("seat") and position.distance_to(spot.seat) > 0.03:
		# Bước vào ghế rồi mới ngồi xuống.
		_put(position.move_toward(spot.seat, 1.3 * delta))
		human.gait(Human.A_WALK, 1.3)
		return
	human.play(str(spot.anim), 0.25)
	_spot_t -= delta
	if _spot_t <= 0.0:
		_release_spot()
		_pick_spot()


## Nhận trạm mới và đi bộ tới đó (qua cầu thang, cửa vách).
## Bị gọi đi việc khác thì bỏ hẳn việc sửa; không thì vẫn bị tính là đang làm mà người ở chỗ khác.
func _forget_repair() -> void:
	if dc != null and (dc as Dictionary).has("job"):
		dc = null


func assign(st: Dictionary) -> void:
	_forget_repair()
	station = st
	route = []
	_away = false
	if str(st.kind) == "top":
		return
	if str(st.kind) == "gun":
		side_now = int(ship.gun_side[int(st.gun)])
	route = Crew.route(ship.prof, position, station_pos())
	_route_stuck = 0.0


func station_pos() -> Vector3:
	if str(station.get("kind", "")) == "gun" and side_now == 1:
		return station.pos_r
	return station.pos


## Lên boong chính (áp mạn): đi tới điểm to rồi đánh, không về trạm nữa.
func muster_to(to: Vector3) -> void:
	muster = true
	_away = false
	route = Crew.route(ship.prof, position, to)
	_route_stuck = 0.0


func _follow_route(delta: float) -> void:
	var goal: Vector3 = route[0]
	if _hold_t > 0.0:
		_hold_t -= delta
		human.play(Human.A_IDLE)
		return
	if _squeeze != Vector3.INF:
		_squeeze_step(delta)
		return
	if _search_way(goal):
		return
	_ask_t = maxf(0.0, _ask_t - delta)
	_around_t += delta
	if _wait_for_way(delta):
		return
	# Đồng đội chắn trong lối hẹp mà cứ dò lại, đổi điểm kế liên tục thì _route_stuck về 0 mãi, không bao giờ xin đường:
	# xét thêm quãng còn lại tới đích cuối.
	var last: Vector3 = route.back()
	var rest := Vector2(last.x - position.x, last.z - position.z).length()
	if not last.is_equal_approx(_trip_goal) or rest < _trip_best - 0.15:
		_trip_goal = last
		_trip_best = rest
		_trip_t = 0.0
	else:
		_trip_t += delta
	if _trip_t > 3.0 and rest < 4.0 and _ask_t <= 0.0 and not muster:
		_ask_t = 1.5
		_asked = GiveWay.ask(self)
		if not _asked.is_empty():
			_wait_t = 0.0
			_route_stuck = 0.0
			return
	# Điểm trung gian rơi vào chỗ có đồ (vòng cầu thang sát bệ pháo): dời ra chỗ trống sát đó.
	if route.size() > 1 and absf(goal.y - position.y) < 0.5 and absf((route[1] as Vector3).y - goal.y) < 0.5 and ShipLayout.stair_at(ship.prof, goal).is_empty():
		var lv := ShipLayout.deck_of(ship.prof, goal)
		var list: Array = ship.obstacles if lv == 0 and not ShipLayout.in_cabin(ship.prof, goal) else ship.built.get("obstacles_hold", [])
		if not ShipLayout.is_clear(ship.prof, list, goal):
			goal = ShipLayout.free_near(ship.prof, list, goal)
			route[0] = goal
	var to := goal - position
	to.y = 0.0
	var other_level := not _same_floor(goal)
	if to.length() < 0.3 and other_level:
		# Lệch tầng so với lộ trình (vd bị đẩy khỏi chỗ): tính lại từ chỗ đang đứng.
		route = [] if muster else Crew.route(ship.prof, position, route[route.size() - 1] if dc != null else station_pos())
		return
	# Đường vòng quanh đồ (các điểm sát nhau): phải tới gần hẳn mới sang điểm kế, không thì cắt góc rồi vướng.
	var dense := route.size() > 1 and goal.distance_to(route[1]) < 0.5
	# Đồng đội đang đứng đúng điểm đó: giữa đường thì bỏ qua điểm ấy, điểm cuối thì đứng ngay cạnh. Dò đường chỉ biết đồ
	# đạc, nên không xét thì cứ bị đẩy ra rồi dò lại đúng lối cũ mãi.
	# Bodies giữ mọi người cách nhau MIN_D, nên điểm nào sát đồng đội hơn chừng đó coi như có người chiếm.
	if _route_stuck > 0.3 and to.length() < Bodies.MIN_D + 0.2 and _mate_at(goal, Bodies.MIN_D - 0.04) != null:
		if route.size() > 1 and _same_floor(route[1]):
			route.pop_front()
			return
		if route.size() == 1:
			route = []
			_route_stuck = 0.0
			_around_goal = Vector3.INF
			return
	# Đầu thang: phải đặt chân đúng miệng thang rồi mới nhắm xuống tầng dưới. Có người đứng cạnh đẩy lệch ra mà vẫn tính là
	# tới thì sẽ đi thẳng dọc boong ngoài thành hầm, rồi quay lại, mãi không xuống được.
	var mouth := route.size() > 1 and not other_level and _route_stuck < 2.0 and not _same_floor(route[1])
	# Điểm cuối: bước tới tận nơi (trước đây còn 0,3 m là đặt thẳng người vào chỗ, có khi lấn vào người đứng cạnh); có
	# người chắn không tới sát được thì đứng ngay đó.
	var last_one := route.size() == 1 and not other_level and _route_stuck < 0.4
	if to.length() < (0.04 if last_one else (0.08 if dense else (0.12 if mouth else 0.3))):
		route.pop_front()
		_route_stuck = 0.0
		_squeeze_n = 0
		if route.is_empty():
			_around_goal = Vector3.INF
		return
	# Kẹt là 2,5 giây không tiến gần điểm kế (trượt dọc vách vẫn "đang đi" nên không xét quãng bước).
	if goal != _route_goal:
		_route_goal = goal
		_route_best = INF
		_route_stuck = 0.0
	# Chạy khi đi thế chỗ trạm quan trọng.
	var urgent: bool = spot.is_empty() and (ship.alarm or str(station.get("kind", "")) == "helm")
	var carrying := str(spot.get("act", "")) == "carry" or (dc != null and (dc as Dictionary).has("job") and _fetch == 1)
	# Khiêng đồ nặng thì đi chậm hơn.
	var spd := RUN if urgent else (WALK * 0.9 if carrying else WALK * 1.3)
	# Người phía trước đang chiếm lối (đầu thang, lối hẹp): chờ một nhịp rồi đi, không chồng lên nhau.
	# Đã kẹt tới lần hai ở đúng chỗ này: thôi chờ, thôi men qua men lại, xoay ngang đi thẳng.
	var squeeze := Bodies.now != null and is_instance_valid(Bodies.now) and Bodies.now.tight(self)
	if not squeeze and _must_queue(to.normalized()):
		_queue_t += delta
		human.play(Human.A_IDLE)
		return
	_queue_t = maxf(0.0, _queue_t - delta * 0.5)
	# Chỉ bước lên cầu thang khi điểm kế ở tầng khác.
	var dir := to.normalized()
	var by := _mate_at(position + dir * 0.35, Bodies.MIN_D, false) if _route_stuck > 0.15 and not squeeze else null
	if by != null:
		# Đứng cạnh thôi, không nằm trên đường tới điểm kế: cứ đi thẳng. Men theo thì đi vòng quanh người đó mãi.
		var rel := (by.position - position) * Vector3(1, 0, 1)
		if (rel - dir * clampf(rel.dot(dir), 0.0, to.length())).length() > Bodies.MIN_D - 0.06:
			by = null
	if by != null:
		# Đồng đội chắn lối (đứng đó, hoặc đang đi ngược chiều: mỗi người tránh về bên phải mình): men quanh, bên này vướng thì
		# sang bên kia.
		var off := (by.position - position) * Vector3(1, 0, 1)
		dir = (off.normalized().cross(Vector3.UP) * _slide_side + dir * 0.3).normalized()
		var was := position
		_step(dir, spd, delta, false)
		if position.distance_to(was) < spd * delta * 0.3:
			_slide_side = -_slide_side
	else:
		_step(dir, minf(spd, to.length() / maxf(delta, 0.001)) if dense or last_one else spd, delta, other_level)
	var walk_anim := "u2/Walk_Carry" if carrying else Human.A_WALK
	human.gait(Human.A_JOG if urgent else walk_anim, spd)
	var left := Vector2(goal.x - position.x, goal.z - position.z).length()
	if left < _route_best - 0.08:
		_route_best = left
		_route_stuck = 0.0
	else:
		_route_stuck += delta
		# Đồng đội đứng trạm ngay trong lối hẹp: xin đường trước, không ai chắn thì mới dò lối khác.
		if _route_stuck > 0.6 and _ask_t <= 0.0 and not muster:
			_ask_t = 1.5
			_asked = GiveWay.ask(self)
			if not _asked.is_empty():
				_wait_t = 0.0
				_route_stuck = 0.0
				return
		# Đồ đạc chắn lối: tìm đường vòng một lần cho mỗi điểm đến (dò rải ra vài khung, _search_way lo).
		# Đã đi khỏi chỗ dò lần trước rồi mà lại vướng thì là vật khác chắn: dò lại từ đây. Cùng chỗ cùng đích thì dò lại vài
		# lần: giữa chừng bị gọi đi chữa cháy rồi quay về là lối cũ đã mất.
		var fresh := _around_goal != goal or position.distance_to(_around_at) > 0.35
		if _route_stuck > 0.6 and not other_level and (fresh or (_around_t > 2.0 and _around_n < 3)):
			_around_n = 0 if fresh else _around_n + 1
			_around_t = 0.0
			_around_goal = goal
			_around_at = position
			_way_k = 0
			_way = DeckSearch.new(ship, position, goal, _own_ship())
			_way_goal = goal
			_way_chase = false
			_way_near = []
			return
		# Đã qua miệng hầm rồi bị đồng đội đẩy ra: điểm kế ở tầng khác nên đi thẳng thì đâm vào thành hầm. Tính lại từ chỗ đứng.
		if _route_stuck > 0.8 and other_level and _around_goal != goal and not muster and ShipLayout.stair_at(ship.prof, position).is_empty():
			_around_goal = goal
			route = Crew.route(ship.prof, position, route[route.size() - 1] if dc != null else station_pos())
			return
		if _route_stuck > 2.5:
			_no_way(goal)


## Đồng đội còn sống trong vòng r quanh điểm q, null nếu không có. still: chỉ tính người đang đứng yên (không đi đâu).
func _mate_at(q: Vector3, r: float, still := true) -> Fighter:
	for o_v: Variant in ship.crew:
		if not is_instance_valid(o_v) or o_v == self:
			continue
		var o := o_v as Fighter
		var op := o.position
		if absf(op.x - q.x) < r and absf(op.z - q.z) < r and absf(op.y - q.y) < 0.8 and o.alive and (o.route.is_empty() or not still) and o.trav.is_empty() \
				and Vector2(op.x - q.x, op.z - q.z).length() < r:
			return o
	return null


## Điểm q ở cùng mặt sàn, đi bộ tới được không qua thang miệng hầm. Boong lái, boong mũi tàu lớn cao hơn boong chính hơn
## 1,2 m nhưng nối bằng bậc bên mạn nên vẫn là một mặt; khoang thuyền trưởng nằm dưới boong lái thì không.
func _same_floor(q: Vector3) -> bool:
	if absf(q.y - position.y) < 1.2:
		return true
	var p: Dictionary = ship.prof
	return ShipLayout.deck_of(p, q) == 0 and ShipLayout.deck_of(p, position) == 0 \
			and not ShipLayout.in_cabin(p, q) and not ShipLayout.in_cabin(p, position)


## Đang đứng trạm mà rời vài giây được (tay lái và người trên chòi thì không).
func can_give_way() -> bool:
	return at_station() and not muster and not str(station.get("kind", "")) in ["helm", "mate", "top"]


func on_own_ship() -> bool:
	return _own_ship()


## Tránh ra cho who đi qua, theo lối way (GiveWay.ask gọi).
func step_aside(who: Fighter, way: Array) -> void:
	way_asks += 1
	_away = true
	_aside = who
	_aside_t = 0.0
	route = way
	_route_stuck = 0.0


## Đang đứng né: còn đợi thì true. Người kia qua hẳn (hoặc quá lâu) thì về trạm.
func _aside_wait(delta: float) -> bool:
	_aside_t += delta
	var home := station_pos()
	if _aside_t < 8.0 and is_instance_valid(_aside) and _aside.alive and _aside.ship == ship and not _aside.route.is_empty():
		var way := GiveWay.ahead(_aside, 3.0)
		if GiveWay.near(home, way, Bodies.MIN_D + 0.05) or GiveWay.near(position, way, Bodies.MIN_D + 0.3):
			human.play(Human.A_IDLE)
			return true
	_away = false
	route = _route_from_here(home)
	return false


## Người mình vừa xin đường còn đang bước ra khỏi lối: đứng đợi, đừng dồn lên lưng họ.
func _wait_for_way(delta: float) -> bool:
	if _asked.is_empty():
		return false
	_wait_t += delta
	var way := GiveWay.ahead(self, 1.5)
	for o_v: Variant in _asked:
		if _wait_t < 5.0 and is_instance_valid(o_v) and (o_v as Fighter)._away and (o_v as Fighter)._aside == self and (o_v as Fighter).alive \
				and GiveWay.near((o_v as Fighter).position, way, Bodies.MIN_D):
			human.play(Human.A_IDLE)
			return true
	_asked = []
	return false


## Đang trên tàu phe mình (được qua thang miệng hầm).
func _own_ship() -> bool:
	return (team == "crew") == (ship == world.get("player_ship"))


## Đứng dò đường vòng: nhắm điểm kế, rồi điểm sau nó (điểm trung gian có khi rơi vào chỗ sát vật, không ai đứng được),
## lưới thô trước, lưới mịn sau. Trả về true khi còn đang dò.
func _search_way(goal: Vector3) -> bool:
	if _way == null:
		return false
	if _way_goal != goal or _way_chase:
		_way = null           # được giao đi chỗ khác giữa chừng
		_way_goal = Vector3.INF
		_around_goal = Vector3.INF
		return false
	if not _way.step():
		human.play(Human.A_IDLE)
		return true
	var via := _way.result()
	var two := route.size() > 1 and _same_floor(route[1])
	if _way.exact:
		route = via + route.slice((_way_k % 2) + 1)
		_route_stuck = 0.0
	else:
		if _way_k == 0 and not via.is_empty():
			_way_near = via
		_way_k += 1 if two else 2
		if _way_k < 4:
			_way = DeckSearch.new(ship, position, route[_way_k % 2], _own_ship(), _way_k > 1)
			return true
		if route.size() == 1 and not _way_near.is_empty() and Vector2(_way_near.back().x - goal.x, _way_near.back().z - goal.z).length() < 0.9:
			route = _way_near           # chỗ đó đứng không lọt: đứng ngay cạnh
			_route_stuck = 0.0
		else:
			_pocket = _way.pocket()
			_no_way(goal)
			_pocket = []
	_way = null
	_way_goal = Vector3.INF
	return true


## Bị nhốt trong hốc giữa đồ đạc (đồng đội đẩy lách vào khe hẹp hơn lối đi một chút: tầng pháo Thần Phong): chỗ đứng
## được gần nhất ngoài hốc mà người nghiêng vai lọt qua được, không chạm vật nào. INF = không có.
const SQUEEZE_R := 0.18
func _squeeze_out() -> Vector3:
	var p: Dictionary = ship.prof
	var hold: Array = ship.built.get("obstacles_hold", [])
	var list: Array = ship.obstacles if ShipLayout.deck_of(p, position) == 0 and not ShipLayout.in_cabin(p, position) else hold
	_squeeze_via = Vector3.INF
	var out := _squeeze_line(p, list, hold, position)
	if out != Vector3.INF:
		return out
	# Đứng lệch một bên khe (giữa hai bệ pháo sát mạn) thì đi thẳng hướng nào cũng chạm: nhích vào giữa khe đã.
	for r: float in [0.05, 0.1, 0.15, 0.2]:
		for i in 16:
			var c := position + Vector3(sin(TAU * i / 16.0), 0.0, cos(TAU * i / 16.0)) * r
			if ShipLayout.room_around(p, list, c) < SQUEEZE_R or not Crew._standable(p, ship.obstacles, hold, c):
				continue
			out = _squeeze_line(p, list, hold, c)
			if out != Vector3.INF:
				_squeeze_via = c
				return out
	return Vector3.INF


## Từ at đi thẳng một hướng tới chỗ đứng được ngoài hốc, cả quãng không gần vật nào hơn SQUEEZE_R.
func _squeeze_line(p: Dictionary, list: Array, hold: Array, at: Vector3) -> Vector3:
	for k in range(2, 13):
		for i in 16:
			var d := Vector3(sin(TAU * i / 16.0), 0.0, cos(TAU * i / 16.0)) * 0.1 * k
			var q := at + d
			if _pocket.any(func(n: Vector3) -> bool: return n.distance_to(q) < 0.25) or not Crew._standable(p, ship.obstacles, hold, q):
				continue
			var ok := true
			for j in range(1, k * 2 + 1):
				if ShipLayout.room_around(p, list, at + d * (j / (k * 2.0))) < SQUEEZE_R:
					ok = false
					break
			if ok and _opens_out(at, q):
				return q
	return Vector3.INF


## Từ q đi bộ thường ra tiếp được, càng lúc càng xa hốc: đúng là lối ra (chỗ sát be tàu cũng "đứng được" mà không đi đâu nữa).
func _opens_out(at: Vector3, q: Vector3) -> bool:
	for i in 8:
		var want := q + Vector3(sin(TAU * i / 8.0), 0.0, cos(TAU * i / 8.0)) * 0.5
		if want.distance_to(at) < q.distance_to(at) + 0.1:
			continue
		var c := q
		for k in ceili(0.5 / DeckSearch.HOP) + 1:
			c = ShipLayout.walk(ship.prof, ship.obstacles, ship.built.get("obstacles_hold", []), c, Vector2(want.x - c.x, want.z - c.z).limit_length(DeckSearch.HOP), _own_ship(), false, true)
		if Vector2(want.x - c.x, want.z - c.z).length() < 0.1:
			return true
	return false


func _squeeze_step(delta: float) -> void:
	if _squeeze_via != Vector3.INF:
		var v := (_squeeze_via - position) * Vector3(1, 0, 1)
		if v.length() > 0.02 and v.length() < 0.4:
			_put(position + v.limit_length(WALK * 0.4 * delta))
			human.gait(Human.A_WALK, WALK * 0.4)
			return
		_squeeze_via = Vector3.INF
	var d := _squeeze - position
	var gone := absf(d.y) > 0.5
	d.y = 0.0
	if d.length() < 0.02 or d.length() > 1.3 or gone:      # tới nơi, hoặc giữa chừng đã bị điều đi chỗ khác
		_squeeze = Vector3.INF
		_route_stuck = 0.0
		_around_goal = Vector3.INF
		return
	_put(position + d.limit_length(WALK * 0.5 * delta))
	_face(d.normalized(), delta)
	human.gait(Human.A_WALK, WALK * 0.5)


## Không có lối nào tới điểm kế. Đã sát chỗ thì coi như tới; chỗ nghỉ ngơi thì chọn chỗ khác; chữa cháy thì làm từ chỗ
## đang đứng. Còn lại (trạm chiến đấu): chỉ dời chỗ khi người chơi không nhìn thấy, không thì đứng chờ rồi dò lại.
func _no_way(goal: Vector3) -> void:
	_route_stuck = 0.0
	_around_goal = Vector3.INF
	if not _pocket.is_empty() and _squeeze_n < 4:
		_squeeze = _squeeze_out()
		if _squeeze != Vector3.INF:
			_squeeze_n += 1
			if OS.has_environment("GM_SCENE"):
				print("  LACH ", ship.spec.get("id", "?"), " ", position, " -> ", _squeeze)
			return
	if route.size() == 1 and Vector2(goal.x - position.x, goal.z - position.z).length() < 0.9 and absf(goal.y - position.y) < 0.6:
		route = []
		return
	# Điểm trung gian rơi vào hốc không tới được (sau bệ pháo tàu nhỏ): bỏ nó, dò thẳng tới điểm kế cùng tầng.
	if route.size() > 1 and absf((route[1] as Vector3).y - position.y) < 0.6 and ShipLayout.stair_at(ship.prof, goal).is_empty():
		route.pop_front()
		return
	route_snaps += 1
	if OS.has_environment("GM_SCENE"):
		print("  SNAP ", ship.spec.get("id", "?"), " lv", ShipLayout.deck_of(ship.prof, position), " ", position, " -> ", goal, " stair=", not ShipLayout.stair_at(ship.prof, position).is_empty(), " tram=", station.get("kind", "?"), " con=", route.size())
	if not spot.is_empty():
		_release_spot()
		route = []
	elif dc != null and str((dc as Dictionary).get("type", "")) in ["fire", "leak"] and position.distance_to(dc.pos) < 6.0:
		route = []
	elif not _in_view(goal) and Bodies.now.is_free(self, ship, goal):
		position = goal
		route.pop_front()
	else:
		_queue_t = 0.0
		_hold_t = 2.0
		var last: Vector3 = route.back()
		route = Crew.route(ship.prof, position, last)


## Người chơi có thể đang nhìn thấy chỗ đang đứng hoặc chỗ at (cục bộ tàu).
func _in_view(at: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not visible:
		return false
	var pl: Node = world.get("character") if world != null else null
	var pl_lv := -1                  # tầng người chơi đang đứng trên chính tàu này
	if pl != null and bool(pl.get("active")) and pl.get("ship") == ship:
		pl_lv = ShipLayout.deck_of(ship.prof, pl.get("local"))
	for q: Vector3 in [position, at]:
		# Dưới khoang có sàn boong che: chỉ người đứng cùng tầng mới thấy.
		var lv := ShipLayout.deck_of(ship.prof, q)
		if lv > 0 and lv != pl_lv:
			continue
		var g := (get_parent() as Node3D).to_global(q)
		if cam.global_position.distance_to(g) < 90.0 and cam.is_position_in_frustum(g + Vector3(0, 1.0, 0)):
			return true
	return false


func _station_idle(delta: float) -> void:
	if ship.bracing and dc == null:
		human.play("Crouch_Idle", 0.12)
		return
	if dc != null and (dc as Dictionary).has("job"):
		_repair_step(delta)
		return
	if dc != null:
		_away = false
		# Đồ đạc chắn lối thì đứng ngay đó mà làm, không cần chui tới đúng điểm.
		# (Dập ngòi thuốc nổ thì phải tới tận thùng.)
		if route.size() == 1 and position.distance_to(dc.pos) < 3.6 and str(dc.type) != "fuse":
			route = []
		if dc.has("done"):
			dc = null
			route = _route_from_here(station_pos())
		elif route.is_empty():
			var to: Vector3 = (dc.pos as Vector3) - position
			rotation.y = atan2(to.x, to.z)
			human.play({"fire": "u2/Farm_Watering", "fuse": "Fixing_Kneeling"}.get(str(dc.type), "u2/TreeChopping"), 0.2)
			return
		else:
			_follow_route(delta)
			return
	# Báo động khi đang sinh hoạt: bỏ việc, chạy về trạm.
	if not spot.is_empty() and not _may_wander():
		_release_spot()
		route = _route_from_here(station_pos())
	if not route.is_empty():
		_follow_route(delta)
		return
	if _away and _aside_wait(delta):
		return
	if str(station.get("kind", "")) in ["helm", "mate"] and position.distance_to(ShipLayout.wheel_stand(ship.prof)) < 0.3:
		rotation.y = PI
		human.play(Human.A_IDLE)
		human.set_helm(ship.built.get("wheel"), ship.wheel_angle)
		return
	if _may_wander():
		_do_life(delta)
		return
	if station.is_empty() or muster:
		human.play(Human.A_IDLE)
		return
	var yaw: float = station.yaw
	if str(station.kind) == "gun":
		var g: int = station.gun
		var want: int = ship.gun_side[g]
		if want != side_now:
			# Tổ chạy sang mạn bên kia nạp.
			side_now = want
			route = Crew.route(ship.prof, position, station_pos())
			return
		if side_now == 1:
			yaw = -yaw
		_turn(yaw, -6.0, delta)
		var loading: bool = ship._needs(side_now, g)
		human.play(Human.A_INTERACT if loading else Human.A_IDLE, 0.2)
		return
	_turn(yaw, -6.0, delta)
	match str(station.kind):
		"chaser":
			human.play(Human.A_INTERACT if ship.alarm and ship.stern_reload > 0.0 else Human.A_IDLE, 0.2)
		"sail":
			human.play(Human.A_INTERACT if ship.sail_target != ship.sail_level else Human.A_IDLE, 0.2)
		"reserve":
			human.play("u2/Idle_FoldArms" if crew_id % 2 == 0 else Human.A_IDLE)
		_:
			human.play(Human.A_IDLE)


func space_pos() -> Vector3:
	return position


func facing_dir() -> Vector3:
	return Vector3(sin(rotation.y), 0, cos(rotation.y))


func head_global() -> Vector3:
	return global_transform * Vector3(0, 2.05, 0)


# ---------- Di chuyển ----------

func _ground(p: Vector3) -> float:
	if ship != null:
		return ShipLayout.floor_y(ship.prof, p.x, p.z)
	return float(world.call("walk_height", p, p.y))


const APART := 0.42      # hai người cùng tàu không đứng gần hơn chừng này


## Đứng / đi lấn vào đồng đội thì dịch ra, qua đúng luật đi trên boong nên không bị đẩy vào đồ. Chỉ một người
## trong cặp nhường (người đang đi, hoặc người vào sau) để không đẩy qua đẩy lại.
func _keep_apart(delta: float) -> void:
	if (not spot.is_empty() and route.is_empty()) or _bed_t >= 0.0:
		return      # đang ngồi / nằm đúng chỗ
	if not visible:
		return
	for o_v: Variant in ship.crew:
		if not is_instance_valid(o_v) or o_v == self:
			continue
		var o := o_v as Fighter
		# Cả tàu mấy chục người mà mỗi lúc chỉ vài người ở sát: loại người ở xa trước, bằng phép so rẻ nhất.
		var op := o.position
		var d := Vector2(position.x - op.x, position.z - op.z)
		if absf(d.x) >= APART or absf(d.y) >= APART:
			continue
		if not o.alive or not o.trav.is_empty() or absf(op.y - position.y) > 0.8:
			continue
		var l := d.length()
		if l >= APART:
			continue
		if route.is_empty() and not o.route.is_empty():
			continue
		if route.is_empty() == o.route.is_empty() and get_instance_id() < o.get_instance_id():
			continue
		var push := (d / l if l > 0.01 else Vector2.from_angle(float(get_instance_id() % 360))) * minf(APART - l, 1.2 * delta)
		var mine: bool = team == "crew" and ship == world.get("player_ship")
		position = _ship_move(push, mine, false)


func _must_queue(dir: Vector3) -> bool:
	if ship == null or not visible or _queue_t > 1.2:
		return false      # chờ lâu quá (kẹt đối đầu) thì cứ đi
	for o_v: Variant in ship.crew:
		if not is_instance_valid(o_v) or o_v == self:
			continue
		var o := o_v as Fighter
		var op := o.position
		var d := Vector2(op.x - position.x, op.z - position.z)
		if absf(d.x) >= APART or absf(d.y) >= APART:
			continue
		if not o.alive or o.route.is_empty() or not o.trav.is_empty() or absf(op.y - position.y) > 0.8:
			continue
		if d.length() < APART and get_instance_id() > o.get_instance_id() and (d.length() < 0.05 or d.normalized().dot(Vector2(dir.x, dir.z)) > -0.2):
			return true
	return false


func _step(dir: Vector3, speed: float, delta: float, stairs_ok := true) -> void:
	if dir.length() < 0.01:
		return
	if ship != null:
		# Trên tàu phe mình (thuỷ thủ trên tàu người chơi, lính địch trên tàu địch) thì lên xuống cầu thang được; người sang
		# áp mạn tàu khác thì không tự chui xuống hầm. Trước đây lính địch không bao giờ bước được vào thang tàu mình:
		# đứng kẹt ở chân thang 2,5 giây rồi bị nhấc thẳng lên boong (xuyên sàn).
		var mine: bool = (team == "crew") == (ship == world.get("player_ship"))
		_put(_free_step(Vector2(dir.x, dir.z) * speed * delta, mine, stairs_ok, delta))
	else:
		var np := position + dir * speed * delta
		var land := world.get("landing") as Landing
		if job == "follow":
			np = land.unblock(np)
			if land.blocked(position, np):
				_face(dir, delta)
				return
		elif land != null:
			np = _slide(land, dir * speed * delta)
		var gy := _ground(np)
		if gy < -0.5:
			return   # không lội xuống biển
		position = Vector3(np.x, gy, np.z)
	if ship != null and state == "idle" and Bodies.now != null and is_instance_valid(Bodies.now) and Bodies.now.thin(self):
		# Lối hẹp có người ngược chiều: xoay ngang vai mà lách, chân bước ngang.
		_face(dir.rotated(Vector3.UP, PI * 0.5), delta)
		human.set_side(angle_difference(rotation.y, atan2(dir.x, dir.z)))
		return
	_face(dir, delta)


# ---------- Không đi xuyên người, không giẫm lên xác (Bodies.limit) ----------

const OVER_WAIT := 0.35      # bị người nằm chắn hẳn lối chừng này giây thì bước qua
var over_t := -1.0           # đang nhảy qua người nằm: đã được bao nhiêu phần (âm = không)
var over_to := Vector3.ZERO
var _over_from := Vector3.ZERO
var _over_dur := 0.5
var _over_wait := 0.0
var _round_side := 1.0


## Dời theo d trên tàu, qua vật cản của tàu rồi qua phần cứng của người khác.
func _ship_move(d: Vector2, mine: bool, stairs_ok: bool, hit: Array = []) -> Vector3:
	var hold: Array = ship.built.get("obstacles_hold", [])
	var to := ShipLayout.walk(ship.prof, ship.obstacles, hold, position, d, mine, stairs_ok, true)
	var bd := Bodies.now
	if bd == null or not is_instance_valid(bd):
		return to
	var q := bd.limit(self, ship, position, to, hit)
	if not is_nan(q.y):
		return q
	# Đã trượt quanh người khác: chỗ trượt tới phải không vướng đồ, không vướng ai nữa.
	q = ShipLayout.walk(ship.prof, ship.obstacles, hold, position, Vector2(q.x - position.x, q.z - position.z), mine, stairs_ok, true)
	return q if q.is_equal_approx(bd.limit(self, ship, position, q)) else position


func _free_step(d: Vector2, mine: bool, stairs_ok: bool, delta: float) -> Vector3:
	var hit: Array = []
	var to := _ship_move(d, mine, stairs_ok, hit)
	if hit.is_empty():
		_over_wait = maxf(0.0, _over_wait - delta)
		return to
	var want := d.length()
	if Vector2(to.x - position.x, to.z - position.z).dot(d) > 0.3 * want * want:
		return to
	# Người nằm chắn thẳng trước mặt: men quanh một bên; cả hai bên đều vướng hoặc men mãi không qua thì bước hẳn qua.
	_over_wait += delta
	if _over_wait > OVER_WAIT and step_over(Vector3(d.x, 0.0, d.y).normalized()):
		return position
	for side: float in [_round_side, -_round_side]:
		var q := _ship_move(d.rotated(side * 1.2), mine, stairs_ok)
		if Vector2(q.x - position.x, q.z - position.z).length() > want * 0.5:
			_round_side = side
			return q
	return to


## Nhấc chân bước qua người nằm tới chỗ trống gần nhất phía dir (dir = 0: phía nào cũng được). false = không có chỗ.
func step_over(dir: Vector3) -> bool:
	if ship == null or over_t >= 0.0 or not trav.is_empty() or has_meta("lay") or _atk_t >= 0.0 or _aim_t >= 0.0 or not spot.is_empty() and route.is_empty():
		return false
	var hold: Array = ship.built.get("obstacles_hold", [])
	var mine := _own_ship()
	var turns: Array = [0.0, 0.5, -0.5, 1.0, -1.0] if dir != Vector3.ZERO else [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, PI]
	var face := dir if dir != Vector3.ZERO else facing_dir()
	for k in range(5, 17):
		for a: float in turns:
			var at := position + face.rotated(Vector3.UP, a) * 0.1 * k
			if not Bodies.now.is_free(self, ship, at):
				continue
			var q := position
			var ok := true
			for i in ceili(0.1 * k / DeckSearch.HOP) + 1:
				var m := Vector2(at.x - q.x, at.z - q.z)
				if m.length() < 0.02:
					break
				q = ShipLayout.walk(ship.prof, ship.obstacles, hold, q, m.limit_length(DeckSearch.HOP), mine, false, true)
				if i % 4 == 3 and Bodies.now.anyone(self, ship, q, Bodies.CORE):
					ok = false
					break
			if not ok or Vector2(at.x - q.x, at.z - q.z).length() > 0.05 or absf(q.y - position.y) > 0.5 or not ShipLayout.stair_at(ship.prof, q).is_empty():
				continue
			_over_from = position
			over_to = q
			_over_dur = 0.34 + 0.02 * k
			over_t = 0.0
			_over_wait = 0.0
			steps_over += 1
			human.play(Human.A_JUMP, 0.1)
			return true
	return false


static var steps_over := 0


## Chỗ người này đang chiếm trên mặt boong: đang bước qua xác hay sắp nhảy tới nơi thì là chỗ sẽ đặt chân.
## Còn ở ngoài mạn (bám thang trèo lên) thì INF.
func foothold() -> Vector3:
	if over_t >= 0.0:
		return over_to
	if trav.is_empty():
		return position
	return trav.to if str(trav.kind) != "climb" or int(trav.stage) == 2 else Vector3.INF


## Chỗ đáp dest trên tàu s có người đứng hoặc nằm rồi thì lấy chỗ trống sát đó (không có thì vẫn dest).
func _clear_spot(s: Ship, dest: Vector3) -> Vector3:
	var bd := Bodies.now
	if bd == null or not is_instance_valid(bd) or bd.is_free(self, s, dest):
		return dest
	for r: float in [0.4, 0.7, 1.0, 1.4]:
		for i in 10:
			var at := dest + Vector3(sin(TAU * i / 10.0), 0.0, cos(TAU * i / 10.0)) * r
			var sp := ShipLayout.move_on_deck(s.prof, s.obstacles, at, Vector2.ZERO)
			if Vector2(sp.x - at.x, sp.z - at.z).length() < 0.05 and absf(sp.y - dest.y) < 0.5 and bd.is_free(self, s, sp):
				return sp
	return dest


## Trúng đòn giữa lúc đang nhấc chân: rơi xuống ngay đó.
func _land_now() -> void:
	if over_t >= 0.0:
		position.y = lerpf(_over_from.y, over_to.y, over_t)
		over_t = -1.0


func _over_step(delta: float) -> void:
	over_t = minf(1.0, over_t + delta / _over_dur)
	position = _over_from.lerp(over_to, over_t) + Vector3(0.0, sin(over_t * PI) * 0.45, 0.0)
	_face((over_to - _over_from) * Vector3(1, 0, 1), delta)
	if over_t >= 1.0:
		over_t = -1.0


## Trong khu đền có nhiều tầng, nhiều gian: điểm phải đi qua trước để tới goal (cổng, bậc, cửa). Chỗ khác: chính goal.
func _via(goal: Vector3) -> Vector3:
	var hs := world.get("halls") as Halls if ship == null else null
	if hs != null:
		goal = hs.via(position, goal)      # nhà lớn vào được: qua cửa chứ không đâm tường
	var inl := world.get("inland") as Inland if ship == null else null
	if inl != null:
		goal = inl.via(position, goal)
	return _round(goal) if ship == null else goal


## Đi trên đất mà mãi không tới gần đích thêm vì có vật dài chắn ngang (hàng rào, dãy nhà): dò đường vòng rồi trả điểm kế.
var _lw: LandSearch = null
var _lway: Array = []
var _lw_goal := Vector3.INF
var _lw_best := INF
var _lw_t := 0.0
var _lw_f := -99
func _round(goal: Vector3) -> Vector3:
	var fr := Engine.get_physics_frames()
	var flat := Vector2(goal.x - position.x, goal.z - position.z).length()
	if fr - _lw_f > 10 or Vector2(goal.x - _lw_goal.x, goal.z - _lw_goal.z).length() > 2.5:
		_lw = null
		_lway = []
		_lw_goal = goal
		_lw_best = flat
		_lw_t = 0.0
	_lw_f = fr
	if _lw != null:
		if not _lw.step():
			return goal
		_lway = _lw.way
		_lw = null
		_lw_t = 0.0 if not _lway.is_empty() else -6.0      # không có lối: lát nữa hẵng dò lại
		_lw_best = INF
	while not _lway.is_empty():
		var q: Vector3 = _lway[0]
		var d := Vector2(q.x - position.x, q.z - position.z).length()
		if d >= 0.3:
			flat = d
			goal = q
			break
		_lway.pop_front()
		_lw_best = INF
	if flat < _lw_best - 0.25:
		_lw_best = flat
		_lw_t = minf(_lw_t, 0.0)
		return goal
	_lw_t += get_physics_process_delta_time()
	if _lw_t > 0.9 and flat > 1.0:
		_lw_t = 0.0
		_lway = []
		var land := world.get("landing") as Landing
		if land != null and land.blocked(position, position.move_toward(Vector3(goal.x, position.y, goal.z), 1.2)):
			_lw = LandSearch.new(land, position, _lw_goal)
	return goal


## Đi trên bờ không xuyên rào, lều, thùng (AA16): bị chặn thì men theo một bên, vẫn kẹt thì đổi bên.
func _slide(land: Landing, step: Vector3) -> Vector3:
	var np := land.unblock(position + step)
	var ln := step.length()
	if (np - position).dot(step) >= ln * ln * 0.35:
		return np
	for a: float in [0.9, 1.6, -0.9, -1.6]:
		var q := land.unblock(position + step.rotated(Vector3.UP, a * _slide_side))
		if q.distance_to(position) > ln * 0.6:
			if a < 0.0:
				_slide_side = -_slide_side
			return q
	return np


func _face(dir: Vector3, delta: float) -> void:
	_turn(atan2(dir.x, dir.z), -10.0, delta)


## Gán position / rotation là engine cập nhật lại cả cây mảnh của người đó (kể cả gán đúng giá trị cũ). Trận
## đông trăm người thì đó là phần tốn nhất, nên đứng yên / quay xong rồi thì không ghi.
func _turn(yaw: float, rate: float, delta: float) -> void:
	var r := rotation.y
	if absf(angle_difference(r, yaw)) > 0.002:
		rotation.y = lerp_angle(r, yaw, 1.0 - exp(rate * delta))


func _put(to: Vector3) -> void:
	if not to.is_equal_approx(position):
		position = to
		# Đi trên cầu thang gần máy quay: từng bàn chân đặt đúng nấc.
		if not _far_off and ship != null and not is_nan(ShipLayout.step_y(ship.prof, position)):
			human.set_steps(_stair_step)


func _stair_step(at: Vector3) -> float:
	if ship == null:
		return NAN
	var l := ship.visual.to_local(at)
	var y := ShipLayout.step_y(ship.prof, l)
	return at.y if is_nan(y) else ship.visual.to_global(Vector3(l.x, y, l.z)).y


func _exit_tree() -> void:
	if _rope != null and is_instance_valid(_rope):
		_rope.queue_free()
		_rope = null


## Lệnh sang tàu to_ship: đi ra lan can (rail, toạ độ tàu đang đứng) rồi trèo / đu / nhảy sang chỗ dest.
func order_cross(to_ship: Ship, rail: Vector3, dest: Vector3) -> void:
	_release_spot()
	_cross = {"ship": to_ship, "rail": rail, "dest": dest, "tries": 0, "hp": hp}
	muster = true
	shooter = false
	_drop_load()
	human.set_weapon("none", false, true)
	_gun_back()
	route = _route_from_here(rail)
	_route_stuck = 0.0


func crossing() -> bool:
	return not _cross.is_empty() or not trav.is_empty()


## Áp mạn mà boong đã đủ người (BoardBattle.DECK_MAX): đợi dưới hầm tới lượt, không vẽ, không tính gì. at = chỗ đợi cho
## người có trạm trên boong; người có trạm ở tầng dưới thì đợi ngay tại trạm.
var stowed := false
var stow_away := false      # đang đợi ở chỗ không phải trạm của mình: người chơi có xuống hầm cũng không hiện

func stow(at: Vector3) -> void:
	if stowed or not alive:
		return
	_release_spot()
	_forget_repair()
	stowed = true
	stow_away = int(station.get("level", 0)) <= 0
	muster = false
	state = "idle"
	route = []
	_cross = {}
	position = at if stow_away else station_pos()
	nap(true)


## Tới lượt lên boong, hoặc bị gọi đi dập lửa, sửa tàu.
func rouse() -> void:
	if stowed:
		stowed = false
		stow_away = false
		nap(false)


func nap(on: bool) -> void:
	process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	visible = not on
	human.anim.active = not on


## Trả true khi khung này đã dùng để đi ra lan can (đã trúng đòn mà địch còn áp sát thì quay lại đánh trước).
func _step_cross(delta: float) -> bool:
	var to_ship: Ship = _cross.ship if is_instance_valid(_cross.ship) else null
	if to_ship == null or to_ship.sinking or to_ship == ship:
		_cross = {}
		return false
	var near := _nearest(_foes())
	if near != null and hp < float(_cross.hp) and position.distance_to(near.call("space_pos")) < 1.8:
		return false
	_atk_t = -1.0
	_aim_t = -1.0
	state = "idle"
	if _cross_stuck(to_ship, delta):
		return not _cross.is_empty()
	if not route.is_empty():
		_follow_route(delta)
		return true
	var rail: Vector3 = _cross.rail
	if Vector2(position.x - rail.x, position.z - rail.z).length() > 1.2 and int(_cross.tries) < 3:
		_cross.tries = int(_cross.tries) + 1
		route = _route_from_here(rail)
		return true
	var dest: Vector3 = _cross.dest
	# Đang có người ở khúc dưới thang thì đợi ở lan can, khỏi trèo chồng lên nhau.
	if _ladder_busy(to_ship):
		state = "idle"
		human.play(Human.A_IDLE, 0.2)
		return true
	_cross = {}
	job = "boarder"
	hop_to(to_ship, dest)
	return true


## Đường ra lan can bị đồng đội chắn trong lối hẹp (AS4: thuyền chài, năm người kẹt nhau hơn ba phút). 2,5 giây không tới gần
## thêm được thì sang ngay khúc lan can gần chỗ đang đứng; quá 12 giây thì bỏ lệnh, BoardBattle thấy lặng sẽ giao lại.
## Trả true khi vừa đổi lệnh trong khung này.
func _cross_stuck(to_ship: Ship, delta: float) -> bool:
	var rail: Vector3 = _cross.rail
	var d := Vector2(position.x - rail.x, position.z - rail.z).length()
	if d < float(_cross.get("best", INF)) - 0.2:
		_cross["best"] = d
		_cross["still"] = 0.0
		return false
	_cross["still"] = float(_cross.get("still", 0.0)) + delta
	if route.is_empty() or ShipLayout.deck_of(ship.prof, position) > 0:
		return false      # đã tới lan can (đợi thang), hoặc còn dưới hầm chờ lối thang
	if float(_cross.still) > 12.0:
		_cross = {}
		route = []
		return true
	if float(_cross.still) < 2.5 or _cross.has("moved") or BoardBattle.rise(ship, to_ship) > CLIMB_DH:
		return false
	_cross["moved"] = true
	var p: Dictionary = ship.prof
	var side := signf(rail.x)
	var half := minf(ship.half_len, to_ship.half_len) * 0.55
	var z := clampf(position.z, -half, half)
	var x := side * (ShipLayout.deck_half_width(p, z) - 0.4)
	var at := ShipLayout.rail_near(p, ship.obstacles, Vector3(x, ShipLayout.floor_y(p, x, z), z))
	if signf(at.x) != side or absf(at.z) > half + 0.5:
		return false
	_cross["rail"] = at
	_cross["dest"] = world.call("_land_spot", to_ship, -side, at.z)
	_cross["best"] = INF
	_cross["still"] = 0.0
	route = _route_from_here(at)
	_route_stuck = 0.0
	return true


## Thang mạn của tàu to_ship mà người này sẽ trèo: [t dọc thân, mạn]; [] nếu không phải trèo lên.
func _ladder_for(to_ship: Ship, from_local: Vector3) -> Array:
	var p: Dictionary = to_ship.prof
	var side := signf(from_local.x) if absf(from_local.x) > 0.05 else 1.0
	return [ShipLayout.ladder_near(p, ShipLayout.t_of(p, from_local.z)), side]


func _ladder_busy(to_ship: Ship) -> bool:
	var from := to_ship.visual.to_local(global_position)
	if BoardBattle.rise(ship, to_ship) <= CLIMB_DH:
		return false
	var lad := _ladder_for(to_ship, from)
	var all: Variant = world.get("combatants")
	for o_v: Variant in all:
		if o_v == self or not is_instance_valid(o_v) or not (o_v is Fighter):
			continue
		var o: Fighter = o_v
		if o.alive and o.ship == to_ship and str(o.trav.get("kind", "")) == "climb" and float(o.trav.side) == float(lad[1]) \
				and is_equal_approx(float(o.trav.tz), float(lad[0])) and (int(o.trav.stage) == 0 or float(o.trav.y) - float(o.trav.y0) < 1.7):
			return true
	return false


## Sang boong tàu khác. Cách sang theo độ chênh boong: thấp sang cao thì bám mạn trèo tay rồi vắt qua lan can,
## cao sang thấp thì đu dây hoặc nhảy xuống, ngang nhau thì nhảy qua.
func hop_to(new_ship: Ship, dest: Vector3) -> void:
	dest = _clear_spot(new_ship, dest)
	var g := global_position
	ship = new_ship
	reparent(new_ship.visual, true)
	var from := new_ship.visual.to_local(g)
	rotation = Vector3(0, rotation.y, 0)
	home = dest
	_release_spot()
	route = []
	shooter = false
	_stand_to = null
	state = "idle"
	_target = null
	_atk_t = -1.0
	_aim_t = -1.0
	var dh := dest.y - from.y
	var flat := Vector2(dest.x - from.x, dest.z - from.z)
	rotation.y = atan2(flat.x, flat.y)
	_drop_load()
	human.set_weapon("none", false, true)      # trèo, đu dây cần cả hai tay
	trav = {"kind": "hop", "from": from, "to": dest, "t": 0.0, "dur": 0.85}
	var p: Dictionary = new_ship.prof
	var side := signf(from.x) if absf(from.x) > 0.05 else 1.0
	var rng := ShipLayout.deck_range(p)
	var t := clampf(ShipLayout.t_of(p, from.z), rng.x + 0.02, rng.y - 0.02)
	var top: float = ShipBuilder.deck_y(p, t) + float(p.bul)
	if dh > CLIMB_DH:
		# Chỉ trèo theo thang gỗ mạn tàu (ShipLayout.ladders).
		t = float(_ladder_for(new_ship, from)[0])
		top = ShipBuilder.deck_y(p, t) + float(p.bul)
		var y := clampf(from.y, ShipBuilder.keel_y(p, t) + 0.6, top - 1.75)
		var hp: Array = PlayerCharacter._hull_point(p, t, y + 1.2, side)
		var n: Vector3 = hp[1]
		# Vắt qua lan can thì đặt chân ngay trong mạn, thẳng trên chỗ đang trèo (không bay ngang boong);
		# home giữ chỗ được giao để người sau không đứng chồng lên người trước ở đầu thang.
		var z := ShipLayout.z_of(p, t)
		dest = ShipLayout.move_on_deck(p, new_ship.obstacles, Vector3(side * maxf(ShipLayout.deck_half_width(p, z) - 0.55, 0.0), 0.0, z), Vector2.ZERO)
		trav = {"kind": "climb", "from": from, "to": dest, "t": 0.0, "tz": t, "side": side, "y": y, "y0": y, "top": top,
			"grab": _rung_spot(p, t, side, y), "stage": 0}
		rotation.y = atan2(-n.x, -n.z)
		human.play(Human.A_JUMP, 0.1)
		Sfx.play("climb", global_position, -8.0)
	elif dh < -CLIMB_DH:
		if get_instance_id() % 2 == 0:
			trav["kind"] = "swing"
			trav["dur"] = 0.9 + flat.length() * 0.06
			trav["anchor"] = Vector3((from.x + dest.x) * 0.5, maxf(from.y, dest.y) + 6.0, (from.z + dest.z) * 0.5)
			_rope = MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.025
			cm.bottom_radius = 0.025
			cm.height = 1.0
			cm.radial_segments = 5
			cm.rings = 1
			_rope.mesh = cm
			_rope.material_override = Human.flat(Color(0.35, 0.27, 0.17), 1.0)
			new_ship.visual.add_child(_rope)
			Sfx.play("rope", global_position, -5.0)
		else:
			# Bật lên qua lan can rồi rơi theo trọng lực xuống boong thấp.
			trav["kind"] = "jump"
			trav["dur"] = (5.0 + sqrt(25.0 - 19.6 * dh)) / 9.8
			human.play(Human.A_JUMP, 0.1)
	else:
		human.play(Human.A_JUMP, 0.1)


## Chỗ gốc người khi bám thang mạn ở độ cao y.
static func _rung_spot(p: Dictionary, t: float, side: float, y: float) -> Vector3:
	var line := LadderLine.hull(p, t, side)
	return line.frame(line.s_at_y(y)).origin


func _do_trav(delta: float) -> void:
	var from: Vector3 = trav["from"]
	var to: Vector3 = trav["to"]
	if str(trav.kind) == "climb":
		_do_trav_climb(delta, from, to)
		return
	trav.t = float(trav.t) + delta / float(trav.dur)
	var k := clampf(float(trav.t), 0.0, 1.0)
	var pos := from.lerp(to, k)
	match str(trav.kind):
		"hop":
			pos.y += sin(k * PI) * 1.6
		"jump":
			var s := k * float(trav.dur)
			pos.y = from.y + 5.0 * s - 4.9 * s * s
		"swing":
			pos.y += -sin(k * PI) * 1.2 + smoothstep(0.75, 1.0, k) * 0.4
			human.set_climb("hang", 0.0)
			var hand := pos + Vector3(0, 2.05, 0)
			var d: Vector3 = (trav.anchor as Vector3) - hand
			var up := d.normalized()
			var x := up.cross(Vector3.FORWARD)
			if x.length() < 0.01:
				x = up.cross(Vector3.RIGHT)
			x = x.normalized()
			_rope.transform = Transform3D(Basis(x, up * d.length(), x.cross(up).normalized()), hand + d * 0.5)
	position = pos
	if k >= 1.0:
		var kind := str(trav.kind)
		_end_trav()
		if kind != "hop":
			Sfx.play("jump_land", global_position, -8.0)
			_stagger = 0.4
			human.restart(Human.A_JUMP_LAND, 0.1)


## Nhảy bám mạn (0,55 s), trèo hai tay xen kẽ lên tới lan can, rồi chống tay vắt qua.
func _do_trav_climb(delta: float, from: Vector3, to: Vector3) -> void:
	var p: Dictionary = ship.prof
	var grab: Vector3 = trav.grab
	var top: float = trav.top
	if int(trav.stage) == 0:
		trav.t = float(trav.t) + delta / 0.55
		var k := clampf(float(trav.t), 0.0, 1.0)
		position = from.lerp(grab, k) + Vector3(0, sin(k * PI) * 0.8, 0)
		if k >= 1.0:
			trav.stage = 1
	elif int(trav.stage) == 1:
		trav.y = float(trav.y) + 1.5 * delta
		var line := LadderLine.hull(p, float(trav.tz), float(trav.side))
		var sq := line.s_at_y(float(trav.y))
		var fr := line.frame(sq)
		position = fr.origin
		rotation.y = atan2(fr.basis.z.x, fr.basis.z.z)
		human.basis = basis.inverse() * fr.basis
		if human.set_ladder(line, sq, 1.5, ship.visual.global_transform, delta) > 0:
			Sfx.play("ladder_step", global_position, -12.0)
		if float(trav.y) >= top - 1.75:
			trav.stage = 2
			trav.t = 0.0
			trav.over = position
			human.basis = Basis.IDENTITY
			var inward := to - position
			rotation.y = atan2(inward.x, inward.z)
	else:
		trav.t = float(trav.t) + delta / 0.8
		var k2 := clampf(float(trav.t), 0.0, 1.0)
		var a: Vector3 = trav.over
		var up_k := smoothstep(0.0, 0.55, k2)
		var fw_k := smoothstep(0.35, 0.85, k2)
		var y := lerpf(a.y, top - 0.15, up_k) if k2 < 0.7 else lerpf(top - 0.15, to.y, (k2 - 0.7) / 0.3)
		position = Vector3(lerpf(a.x, to.x, fw_k), y, lerpf(a.z, to.z, fw_k))
		human.set_climb("mantle", 0.0, k2)
		if k2 >= 1.0:
			_end_trav()


## Đặt chân lên boong bên kia: thấy địch thì vào đánh luôn.
func _end_trav() -> void:
	position = trav.to
	human.basis = Basis.IDENTITY
	if human.has_method("set_climb"):
		human.set_climb("", 0.0)
	if _rope != null:
		_rope.queue_free()
		_rope = null
	trav = {}
	var f := _nearest(_foes())
	if f != null:
		alert(f, false)


## Chết giữa chừng lúc đang trèo / đu: rơi thẳng xuống biển chứ không treo lơ lửng.
func _fall_dead(delta: float) -> void:
	if _rope != null:
		_rope.queue_free()
		_rope = null
		human.set_climb("", 0.0)
	_fall_v += 9.8 * delta
	var g := global_position
	if g.y > Waves.height(g.x, g.z) - 1.6:
		global_position.y -= _fall_v * delta
		if global_position.y <= Waves.height(g.x, g.z) - 0.3 and not trav.has("splash"):
			trav["splash"] = true
			FX.splash(world, Vector3(g.x, Waves.height(g.x, g.z), g.z), 0.8)


## Người máy đỡ được nhát của người máy trong trận đổ bộ.
func guard_against(from: Node) -> void:
	if _atk_t >= 0.0 or _stagger > 0.0 or not trav.is_empty():
		return
	human.set_weapon("sword", human.armed_now() != "sword")
	human.restart("u2/Sword_Block", 0.05, 1.6)
	var to: Vector3 = (from.call("space_pos") as Vector3) - position
	rotation.y = atan2(to.x, to.z)
	var at := global_transform * Vector3(0, 1.3, 0.55)
	Sfx.play("sword_clash", at, -8.0)
	FX.clang(world, at)
	SwordFeel.jolt(human)
	if from is Fighter:
		SwordFeel.hitch((from as Fighter).human)


## Chạy tới dập lửa / bịt lỗ thủng, đứng cách tâm một bước.
func go_damage_control(h: Dictionary, k: int) -> void:
	rouse()
	_release_spot()
	dc = h
	var at: Vector3 = h.pos
	var off := Vector3(-signf(at.x) if absf(at.x) > 0.3 else 1.0, 0, (k - 2) * 0.7) * Vector3(1.0, 0, 1.0)
	route = _route_from_here(Vector3(at.x + off.x * 0.9, at.y, at.z + off.z))
	_route_stuck = 0.0


## Lính địch chạy tới dập ngòi thùng thuốc nổ (scripts/sabotage.gd): đứng ở at, quay mặt vào h.pos.
func go_snuff(h: Dictionary, at: Vector3) -> void:
	rouse()
	_release_spot()
	dc = h
	route = _route_from_here(at)
	_route_stuck = 0.0


## Đi sửa (scripts/ship_damage.gd): xuống hầm lấy vật liệu rồi mang tới chỗ thứ k của việc.
func go_repair(job: Dictionary, k: int) -> void:
	rouse()
	_release_spot()
	dc = job
	repair_k = k
	_fetch_t = 0.0
	_fetch = 1 if job.get("fetch") == null else 0
	route = _route_from_here(job.fetch if _fetch == 0 else _repair_spot()[0])
	_route_stuck = 0.0


## Thôi việc sửa, về trạm.
func drop_repair() -> void:
	dc = null
	route = _route_from_here(station_pos())


## Đang thực sự làm (đã mang vật liệu tới chỗ).
func repair_working() -> bool:
	return dc != null and _fetch == 1 and route.is_empty() and alive


func _repair_spot() -> Array:
	var spots: Array = dc.spots
	return spots[repair_k % spots.size()]


func _repair_step(delta: float) -> void:
	if dc.has("done"):
		drop_repair()
		return
	if not route.is_empty():
		_follow_route(delta)
		return
	if _fetch == 0:
		# Ở kho: cúi bê gỗ / sắt / vải.
		_fetch_t += delta
		human.play("PickUp_Table", 0.2)
		if _fetch_t > 1.6:
			_fetch = 1
			route = _route_from_here(_repair_spot()[0])
			_route_stuck = 0.0
		return
	var to: Vector3 = (_repair_spot()[1] as Vector3) - position
	_turn(atan2(to.x, to.z), -6.0, delta)
	human.play("Fixing_Kneeling" if str(dc.job) == "sail" else "u2/TreeChopping", 0.2)


## Buông vũ khí: không còn là mục tiêu, cũng không đánh nữa.
func surrender() -> void:
	state = "surrender"
	team = "surrendered"
	shooter = false
	dc = null
	route = []
	_cross = {}
	_atk_t = -1.0
	_aim_t = -1.0
	meter = 0.0
	human.drop_weapon(true)       # quăng vũ khí xuống sàn


## Ra lan can phía tàu kia mà bắn.
func take_rail(at: Vector3, yaw_out: float) -> void:
	_release_spot()
	_forget_repair()
	human.set_arms(human.melee_id, "sung_truong")
	human.set_show_gun(true)
	shooter = true
	rail_yaw = yaw_out
	route = _route_from_here(at)
	_route_stuck = 0.0


## Thôi bắn, về trạm.
func leave_rail() -> void:
	shooter = false
	_drop_load()
	human.set_weapon("none", false, true)
	_gun_back()
	if job == "station" and not muster:
		route = _route_from_here(station_pos())


## Bắn một phát sang tàu kia (world quyết mục tiêu và trúng hay trượt).
func shoot_across(target: Node3D, hit: bool) -> void:
	var to: Vector3 = (get_parent() as Node3D).to_local(target.global_position) - position
	rotation.y = atan2(to.x, to.z)
	_drop_load()
	human.set_arms(human.melee_id, "sung_truong")
	human.set_weapon("pistol", true)
	human.set_lock(false)
	human.aim_pitch(clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.6))
	human.kick()
	human.restart(Human.A_PISTOL_SHOOT, 0.05)
	_shoot_anim = 0.5
	_loaded = false
	_load_left = clampf(musket_t - 0.9, 2.4, float(Weapons.GUNS["sung_truong"].reload))
	musket_shots += 1
	var dir := (target.global_position - global_position).normalized()
	FX.pistol_smoke(world, human.muzzle_position(), dir)
	var miss := Vector3.ZERO if hit else Vector3(randf_range(-1.2, 1.2), randf_range(-0.5, 1.0), randf_range(-1.2, 1.2))
	FX.tracer(world, human.muzzle_position(), target.global_position + Vector3(0, 1.1, 0) + miss)
	Sfx.play("musket", global_position, -4.0)
	if hit:
		musket_hits += 1
		target.call("hurt", 28.0, null, "pistol")


## Xạ thủ: đi ra lan can rồi giữ súng chờ.
func _shooter_step(delta: float) -> void:
	_shoot_anim = maxf(0.0, _shoot_anim - delta)
	if not route.is_empty():
		_follow_route(delta)
		return
	if _shoot_anim > 0.0:
		return
	_turn(rail_yaw, -6.0, delta)
	human.set_weapon("pistol")
	if not _loaded:
		human.play(Human.A_IDLE, 0.25)
		_reload_step(delta)
		return
	human.play(Human.A_PISTOL_AIM, 0.2)


## Nạp đạn bằng tay (ở xa camera thì chỉ tính giờ).
func _reload_step(delta: float) -> void:
	if human.armed_now() == "pistol" and not human.swapping() and not human.reloading():
		human.start_reload(_load_left)
	_load_left -= delta
	if _load_left <= 0.0:
		_loaded = true
		human.set_lock(true)


## Ngừng nạp giữa chừng (bị áp sát, trúng đòn); lúc yên lại nạp tiếp phần còn thiếu.
func _drop_load() -> void:
	if human != null and human.reloading():
		human.act.cancel(0.12)


# ---------- Nhận biết ----------

## AF6: hai chỗ trên cùng một tàu có nhìn / bắn thẳng sang nhau được không. Khác tầng (trừ khi một người đang ở trên
## cầu thang), cách nhau một vách khoang mà không đúng khung cửa, hoặc trong / ngoài phòng thuyền trưởng thì không.
static func open_line(p: Dictionary, a: Vector3, b: Vector3) -> bool:
	var lv := ShipLayout.deck_of(p, a)
	if lv != ShipLayout.deck_of(p, b):
		return not ShipLayout.stair_at(p, a).is_empty() or not ShipLayout.stair_at(p, b).is_empty()
	if lv == 0:
		if ShipLayout.in_cabin(p, a) == ShipLayout.in_cabin(p, b):
			return true
		var c := ShipLayout.cabin(p)
		if (a.z - float(c.z0)) * (b.z - float(c.z0)) >= 0.0:
			return false          # người kia đứng trên nóc phòng (lầu lái)
		for id: String in ShipLayout.doors(p):
			if id != "hatch" and not ShipLayout.door_open(p, id):
				return false
		return absf(lerpf(a.x, b.x, (float(c.z0) - a.z) / (b.z - a.z))) < float(c.door)
	for w: Dictionary in ShipLayout.walls(p):
		if int(w.level) == lv and (a.z - float(w.z)) * (b.z - float(w.z)) < 0.0 \
				and absf(lerpf(a.x, b.x, (float(w.z) - a.z) / (b.z - a.z))) > float(w.door):
			return false
	var bay := ShipLayout.sick_bay(p)
	if not bay.is_empty() and int(bay.level) == lv:
		var bz: float = bay.z0
		if (a.z - bz) * (b.z - bz) < 0.0 and absf(absf(lerpf(a.x, b.x, (bz - a.z) / (b.z - a.z))) - ShipLayout.BAY_DOOR_X) > ShipLayout.BAY_DOOR_HW:
			return false
		if minf(a.z, b.z) > bz and a.x * b.x < 0.0:
			return false
	return true


func _foes() -> Array:
	if berserk_t > 0.0:
		var key := space_key()
		return (world.get("combatants") as Array).filter(func(o: Variant) -> bool:
			return is_instance_valid(o) and o is Fighter and o != self and (o as Fighter).alive \
					and (o as Fighter).team == team and (o as Fighter).space_key() == key)
	return world.call("foes_cached", space_key(), team == "enemy", null)


func _nearest(list: Array) -> Node:
	var best: Node = null
	var bd := 1e9
	for c: Node in list:
		var d := position.distance_to(c.call("space_pos"))
		if d < bd:
			bd = d
			best = c
	return best


## Tốc độ đầy thanh phát hiện (mỗi giây) với người chơi; 0 = không thấy, không nghe.
func _sense_player(pl: Node) -> float:
	if blind_t > 0.0 or bool(world.call("in_smoke", global_position, (pl as Node3D).global_position)):
		return 0.0
	var to: Vector3 = (pl.call("space_pos") as Vector3) - position
	var dist := to.length()
	var vis: float = pl.call("visibility")
	var rng := 26.0 * vis * float(world.get("vision_scale"))
	to.y = 0.0
	var dot := facing_dir().dot(to.normalized()) if dist > 0.1 else 1.0
	var seen := dist < rng and dot > 0.35
	if seen and ship != null:
		seen = open_line(ship.prof, position, pl.call("space_pos"))      # không nhìn xuyên sàn, xuyên vách khoang
	elif seen:
		seen = bool(world.call("line_clear", global_position + EYE, (pl as Node3D).global_position + Vector3(0, 0.75 if bool(pl.get("crouching")) else 1.2, 0)))      # cúi sau rào, thùng thì khuất
	if seen:
		return lerpf(2.4, 0.4, dist / rng)
	if (bool(pl.get("light")) or calm_t > 0.0) and dist < 3.0:
		return 0.0      # đang rón rén thò tay vào hông chính người này, hoặc vừa móc xong đang lùi ra: chỉ quay lại nhìn mới biết
	if float(pl.call("noise")) > dist:
		return 0.7
	if dist < 1.2 and vis > 0.3:
		return 1.5
	return 0.0


## Trúng tiêu ngủ: nằm xuống tới khi hết thuốc hoặc bị đánh.
func fall_asleep(time: float) -> void:
	if not alive:
		return
	sleep_t = time
	_getup = false
	state = "sleep"
	meter = 0.0
	_atk_t = -1.0
	_aim_t = -1.0
	human.drop_weapon(true)
	human.restart(Human.A_DEATH, 0.2, 0.8)


func wake() -> void:
	if state != "sleep":
		return
	sleep_t = 0.0
	state = "idle"
	human.recover_weapon()
	# Tỉnh dậy còn phải lồm cồm bò dậy.
	_stagger = GETUP_T
	human.restart("u2/LayToIdle", 0.2)


## Trúng tiêu phát cuồng: quay sang chém đồng bọn, hết giờ thì gục.
func go_berserk(time: float) -> void:
	if not alive:
		return
	wake()
	berserk_t = time
	state = "combat"
	meter = 1.0
	_target = null
	human.set_weapon("sword")


## Khói: đứng ho, mất dấu mục tiêu.
func blind(time: float) -> void:
	if not alive or state == "sleep" or state == "surrender":
		return
	blind_t = time
	meter = 0.0
	_atk_t = -1.0
	_aim_t = -1.0
	if ship == null and state != "idle":
		state = "search"
		_search_t = 0.0
		_last_seen = position
		_target = null


func alert(target: Node, spread := true) -> void:
	if not alive or state == "combat" or state == "sleep" or state == "ring" or blind_t > 0.0:
		return
	state = "combat"
	meter = 1.0
	_target = target
	# Có súng nạp sẵn mà địch còn ngoài tầm chém thì với súng trước, không rút kiếm rồi lại đổi.
	if has_pistol and _loaded and _shoot_cd < 1.0 and target is Node3D and global_position.distance_to((target as Node3D).global_position) > 7.0:
		human.set_weapon("pistol")
	else:
		human.set_weapon("sword")
	if not _alerted_sound:
		_alerted_sound = true
		Sfx.play("alert", global_position, -4.0)
	if spread:
		world.call("alert_near", self, 20.0, target)


var _swing := ""


## Sát camera: thêm đà, dồn trọng tâm, mắt nhìn đối thủ (SwordFeel).
func _feel() -> void:
	var fight := alive and state == "combat" and _stagger <= 0.0 and trav.is_empty()
	if fight and _atk_t >= 0.0:
		SwordFeel.strike(human, _atk_t / HIT_AT, _swing, 1.0)
	else:
		SwordFeel.rest(human)
	var see: bool = fight and human.armed_now() == "sword" and _target != null and is_instance_valid(_target)
	SwordFeel.eye(human, _target as Node3D if see else null)


## Đỡ nhát chém của người chơi: chỉ khi đang đánh, quay mặt về phía đó và không bận tay. Nhát thứ ba của combo không đỡ được.
func try_parry(attacker: Node, finisher: bool) -> bool:
	if not alive or finisher or team != "enemy" or state != "combat" or _stagger > 0.0 or _atk_t >= 0.0 or blind_t > 0.0 \
			or berserk_t > 0.0 or _parry_cd > 0.0 or ship != null and not human.anim.active:
		return false
	var to: Vector3 = (attacker.call("space_pos") as Vector3) - position
	to.y = 0.0
	if facing_dir().dot(to.normalized()) < 0.3:
		return false
	if randf() >= (parry_boss if max_hp >= Gadgets.BOSS_HP else parry_chance):
		return false
	_parry_cd = 1.6
	_aim_t = -1.0
	_stagger = 0.45
	_drop_load()
	human.set_weapon("sword", human.armed_now() != "sword")
	human.restart("u2/Sword_Block", 0.05, 1.6)
	SwordFeel.jolt(human)
	var at := global_transform * Vector3(0, 1.3, 0.55)
	Sfx.play("sword_clash", at)
	FX.clang(world, at)
	return true


## Sức nổ hất ngã: nằm vật ra rồi mới bò dậy, trong lúc đó không làm gì được.
func knock_down() -> void:
	if not alive or state == "surrender":
		return
	_atk_t = -1.0
	_aim_t = -1.0
	_land_now()
	_stagger = KNOCK_T + GETUP_T
	_getup = true
	_drop_load()
	human.restart("u2/Hit_Knockback", 0.08)
	_lay(LayBody.DOWN)


## Sắp nằm xuống: chọn hướng và chỗ không lấn đồ, tường, xác khác, rồi đổ người vào đó trong lúc ngã.
func _lay(pose: Array) -> void:
	if not trav.is_empty():
		return
	var r := LayBody.find(world, self, ship, position, rotation.y, pose)
	set_meta("lay", r.pts)
	set_meta("lay_score", r.score)
	_lay_to = r
	_lay_from = position
	_lay_yaw = rotation.y
	_lay_k = 0.0


func _lay_step(delta: float) -> void:
	if _lay_to.is_empty():
		return
	_lay_k = minf(1.0, _lay_k + delta / LAY_T)
	position = _lay_from.lerp(_lay_to.pos, _lay_k)
	rotation.y = lerp_angle(_lay_yaw, float(_lay_to.yaw), _lay_k)
	if _lay_k >= 1.0:
		_lay_to = {}


func stagger(time := 0.8) -> void:
	_stagger = time
	_atk_t = -1.0
	_aim_t = -1.0
	_drop_load()
	human.restart(Human.A_HIT, 0.05)


# ---------- Vết thương, trạm xá (scripts/infirmary.gd) ----------

func _is_mine() -> bool:
	return team == "crew" and crew_id >= 0


## Lấy lại máu đã mất từ bản ghi (một lần, sau khi người dựng đặt xong hp tối đa).
func load_wounds() -> void:
	if _wounds_loaded or not _is_mine():
		return
	_wounds_loaded = true
	var k := Crew.hp_frac(crew_id)
	if k < 0.999:
		hp = max_hp * k
		human.set_wounds(1.0 - k)


## Đặt máu theo phần (0..1) và ghi vào bản ghi.
func set_health(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	hp = max_hp * k
	human.set_wounds(1.0 - k)
	if _is_mine():
		Crew.set_hp(crew_id, k)


func is_sick() -> bool:
	return str(station.get("kind", "")) == "sick"


## Đã nằm hẳn trên giường (đang hồi máu).
func in_bed() -> bool:
	return is_sick() and _bed_t >= BED_LIE_T


## Đi nằm: st là trạm "sick" (pos = chỗ đứng cạnh giường, lie = gốc người khi nằm). now = đặt thẳng vào giường.
func lie_in(st: Dictionary, now: bool) -> void:
	_release_spot()
	_stand_to = null
	dc = null
	_bed_t = -1.0
	station = st
	route = []
	_route_stuck = 0.0
	if now:
		position = st.pos
		_start_lying()
		_bed_t = BED_LIE_T
		_bed_pose(1.0)
		human.lie_down(0.0)
	else:
		route = Crew.route(ship.prof, position, st.pos)


func _start_lying() -> void:
	_bed_t = 0.0
	_bed_from = position
	_bed_yaw = rotation.y
	human.set_weapon("none", true)
	human.wear_gear(false)
	human.lie_down(BED_LIE_T)
	# Người khác ngã gần đó tính chỗ này là có người nằm.
	var pts: Array = []
	var b := Basis(Vector3.UP, float(station.yaw))
	for q: Array in LayBody.DOWN:
		pts.append([(station.lie as Vector3) + b * (q[0] as Vector3), q[1]])
	set_meta("lay", pts)


func _bed_pose(k: float) -> void:
	position = _bed_from.lerp(station.lie, k)
	rotation.y = lerp_angle(_bed_yaw, float(station.yaw), k)


func _sick_step(delta: float) -> void:
	if _bed_t < 0.0:
		if not route.is_empty():
			_follow_route(delta)
			return
		_start_lying()
		return
	if _bed_t < BED_LIE_T:
		_bed_t = minf(BED_LIE_T, _bed_t + delta)
		_bed_pose(smoothstep(0.0, 1.0, _bed_t / BED_LIE_T))


## Khỏi: ngồi dậy bước xuống cạnh giường rồi đi về trạm st.
func get_up(st: Dictionary) -> void:
	var stand: Vector3 = station.pos
	var lying := _bed_t >= 0.0
	_bed_t = -1.0
	human.wear_gear(true)
	station = st
	if has_meta("lay"):
		remove_meta("lay")
	route = []
	if lying:
		_lay_to = {"pos": stand, "yaw": rotation.y}
		_lay_from = position
		_lay_yaw = rotation.y
		_lay_k = 0.0
		_stagger = GETUP_T
		human.restart("u2/LayToIdle", 0.2)
	if str(st.kind) == "gun":
		side_now = int(ship.gun_side[int(st.gun)])
	route = Crew.route(ship.prof, stand if lying else position, station_pos())
	_route_stuck = 0.0


func hurt(dmg: float, attacker: Node, kind: String) -> void:
	if not alive:
		return
	load_wounds()
	var was_asleep := state == "sleep"
	wake()
	hp -= dmg
	_hit_fx(attacker, kind)
	human.set_wounds(1.0 - hp / max_hp)
	if _is_mine() and hp > 0.0:
		Crew.set_hp(crew_id, hp / max_hp)
	if hp <= 0.0:
		_die(kind)
		return
	if in_bed():
		return      # đang nằm giường: chịu đòn, không bật dậy
	if kind == "cannon" or kind == "blast":
		knock_down()
	elif kind != "stealth" and not was_asleep and _stagger <= 0.8:     # đang nằm / bò dậy thì trúng đòn không bật dậy
		stagger(0.35)
	if attacker != null and state != "combat":
		alert(attacker)


## Hình ảnh trúng đòn: máu văng theo hướng đòn, loé người, chớp chỗ lưỡi kiếm chạm.
func _hit_fx(attacker: Node, kind: String) -> void:
	if flung and kind == "stealth":
		return      # bị kéo bằng tay không (vách, mạn, bụi, rơm): không có vết chém
	var at := global_transform * Vector3(0, 1.2, 0)
	var from := attacker as Node3D
	var dir := (global_position - from.global_position) if from != null else Vector3.ZERO
	dir.y = 0.0
	FX.blood(world, at, dir)
	if kind == "sword":
		FX.impact(world, at - dir.normalized() * 0.3, -dir)


func _die(kind: String) -> void:
	if ship != null:
		_release_spot()
	var abed := _bed_t >= 0.0 and is_sick()
	alive = false
	_land_now()
	_lay_to = {}
	# Chết lúc đang sang tàu mà chân đã ở trên boong bên kia thì ngã xuống boong đó, không rơi xuyên ván.
	if not trav.is_empty() and ship != null:
		var p: Dictionary = ship.prof
		var rng := ShipLayout.deck_range(p)
		var t := ShipLayout.t_of(p, position.z)
		if t > rng.x and t < rng.y and absf(position.x) < ShipLayout.deck_half_width(p, position.z) - 0.15:
			var fy := ShipLayout.floor_y(p, position.x, position.z)
			if position.y > fy - 0.4:
				position.y = fy
				trav = {}
				human.set_climb("", 0.0)
				if _rope != null:
					_rope.queue_free()
					_rope = null
	# Chết trên giường thì nằm yên tại đó.
	if has_meta("lay") and not abed:
		remove_meta("lay")
	state = "dead"
	meter = 0.0
	human.drop_weapon()
	if not abed:
		human.restart(Human.A_DEATH, 0.1, 1.3)
	Sfx.play("stealth_kill" if kind == "stealth" else "death", global_position, -3.0)
	world.call("on_fighter_died", self, kind)


# ---------- Vòng lặp ----------

## Đang đứng ở chỗ câu thì cầm cần, rời đi thì cất.
func _update_rod() -> void:
	var on := alive and state == "idle" and str(spot.get("act", "")) == "fish" and route.is_empty() \
			and Vector2(position.x - (spot.pos as Vector3).x, position.z - (spot.pos as Vector3).z).length() < 0.6
	if on and _rod == null:
		_rod = FishingRod.new()
		add_child(_rod)
	if _rod != null:
		_rod.visible = on
		if on:
			_rod.update_line()


const HALF_R := 26.0      # xa chỗ đang nhìn hơn chừng này thì tính cách khung, khung sau bù giờ khung trước
var _owed := 0.0
var _far_off := false


func _physics_process(delta: float) -> void:
	if flung:
		return
	if _far_off and trav.is_empty() and (Engine.get_physics_frames() + get_instance_id()) % 2 == 0:
		_owed += delta
		return
	# AR5: người đang ẩn (đứng dưới hầm, máy quay ở trên boong) mà chỉ giữ trạm: 4 khung tính một lần.
	if not human.visible and state == "idle" and (Engine.get_physics_frames() + get_instance_id()) % 4 != 0 and at_station():
		_owed += delta
		return
	delta += _owed
	_owed = 0.0
	_update_rod()
	load_wounds()
	if not alive:
		if not trav.is_empty():
			_fall_dead(delta)
		else:
			# Xạ thủ rơi khỏi chòi chạm boong rồi mới tới đây, nên chỗ nằm tính từ chỗ tiếp đất.
			if not has_meta("lay"):
				_lay(LayBody.DEAD)
			_lay_step(delta)
		_dead_t += delta
		if _dead_t > 30.0:
			(world.get("combatants") as Array).erase(self)
			queue_free()
		return
	if not trav.is_empty():
		var at: Vector3 = world.call("focus_position")
		human.anim.active = global_position.distance_to(at) <= 90.0
		visible = global_position.distance_to(at) < 170.0
		_do_trav(delta)
		return
	if over_t >= 0.0:
		_over_step(delta)
		return
	# Tính 1/3 số khung cho nhẹ (như _separate), bù bằng quãng dịch gấp ba.
	if ship != null and state == "idle" and (Engine.get_physics_frames() + get_instance_id()) % 3 == 0:
		_keep_apart(delta * 3.0)
	# Ở xa người chơi thì đứng yên cho nhẹ máy.
	var focus: Vector3 = world.call("focus_position")
	var off := global_position.distance_to(focus)
	var far := off > 90.0
	_far_off = off > HALF_R
	human.anim.active = not far
	# Người ở xa không vẽ: mỗi người hơn chục mảnh (mũ, mặt, vũ khí) nên rất tốn khi cả đội tàu cùng hiện.
	visible = off < 170.0
	_sway_t -= delta
	if _sway_t <= 0.0:
		_sway_t = 0.5
		human.sway_near()
	if human.act != null and human.act.sway_on:
		_feel()
	# Người giữ trạm trên tàu vẫn làm việc khi ở xa (nạp pháo, kéo buồm), chỉ không chạy hoạt cảnh.
	if far and state == "idle" and job != "station" and job != "follow":
		return
	_atk_cd = maxf(0.0, _atk_cd - delta)
	_shoot_cd = maxf(0.0, _shoot_cd - delta)
	# Trạng thái bị đổi từ ngoài (vd cả tàu đầu hàng) thì thuốc coi như hết.
	if sleep_t > 0.0 and state != "sleep":
		sleep_t = 0.0
	if sleep_t > 0.0:
		sleep_t -= delta
		if sleep_t <= 0.0:
			wake()
		return
	if state == "surrender":
		berserk_t = 0.0
	if berserk_t > 0.0:
		berserk_t -= delta
		if berserk_t <= 0.0:
			hurt(9999.0, null, "stealth")
			return
	if blind_t > 0.0:
		blind_t -= delta
		human.play(Human.A_CROUCH_IDLE, 0.2)
		return
	_parry_cd = maxf(0.0, _parry_cd - delta)
	if _stagger > 0.0:
		_stagger -= delta
		_lay_step(delta)
		if _getup and _stagger <= GETUP_T:
			_getup = false
			human.restart("u2/LayToIdle", 0.15)
			remove_meta("lay")
		return
	_getup = false
	if is_sick():
		if _bed_t < 0.0 and has_meta("lay"):
			remove_meta("lay")      # bị hất ngã trên đường xuống, đã dậy
			_lay_to = {}
		_sick_step(delta)
		return
	if has_meta("lay"):
		remove_meta("lay")
		_lay_to = {}
	# Xạ thủ giữ lan can, trừ khi bị địch áp sát thì rút kiếm đánh.
	if shooter:
		var near_foe := _nearest(_foes())
		if near_foe == null or position.distance_to(near_foe.call("space_pos")) > 5.0:
			_shooter_step(delta)
			return
	if not _cross.is_empty() and state != "surrender" and _step_cross(delta):
		return
	match state:
		"surrender":
			human.play(Human.A_CROUCH_IDLE, 0.3)
		"idle":
			_idle(delta)
		"lure":
			_lure(delta)
		"combat":
			_combat(delta)
		"search":
			_search(delta)
		"ring":
			_ring(delta)


## Lính địch canh chừng: thấy người chơi (đầy thanh thì báo động), thấy đồng minh của người chơi, thấy xác.
## Trả về true khi đang bận vì chuyện đó, khỏi làm việc khác.
func _watch(delta: float) -> bool:
	calm_t = maxf(0.0, calm_t - delta)
	var pl: Node = world.get("character")
	if pl != null and bool(pl.get("alive")) and bool(pl.get("active")) and int(pl.call("space_key")) == space_key():
		var rate := _sense_player(pl)
		if rate > 0.0:
			meter = minf(1.0, meter + rate * delta)
			_last_seen = pl.call("space_pos")
			if meter > 0.25:
				_face(_last_seen - position, delta)
				human.play(Human.A_IDLE)
				if meter >= 1.0:
					alert(pl)
				return true
		else:
			meter = maxf(0.0, meter - 0.25 * delta)
	# Có đồng minh của người chơi trên cùng boong (áp mạn) thì vào trận luôn.
	for c_v in _foes():
		if not is_instance_valid(c_v):
			continue
		var c: Node = c_v
		# Trên đất: phải thấy được người đó ở gần (trên boong thì cùng boong là thấy).
		if str(c.get("team")) == "crew" and (ship != null or position.distance_to(c.call("space_pos")) < (world.get("landing") as Landing).orders.seen_from(self, c) \
				and bool(world.call("line_clear", global_position + EYE, (c as Node3D).global_position + EYE))):
			alert(c, false)
			return true
	if ship == null:
		_scan_bodies(delta)
	return state != "idle" and state != "lure"


func _idle(delta: float) -> void:
	if team == "enemy":
		if _watch(delta) or state == "lure":
			return
	elif bool(world.call("battle_on", ship)):
		var foes := _foes()
		if not foes.is_empty():
			state = "combat"
			_target = _nearest(foes)
			human.set_weapon("sword")
			return
	# Việc thường ngày.
	match job:
		"patrol":
			if points.is_empty():
				human.play(Human.A_IDLE)
				return
			var goal: Vector3 = points[_pt % points.size()]
			var to := goal - position
			to.y = 0.0
			if to.length() < 0.6:
				_wait -= delta
				human.play(Human.A_IDLE)
				if _wait <= 0.0:
					_wait = randf_range(2.0, 6.0)
					_pt += 1
			else:
				to = _via(goal) - position
				to.y = 0.0
				_step(to.normalized(), WALK, delta)
				human.gait(Human.A_WALK, WALK)
		"helm":
			human.play(Human.A_IDLE)
		"station":
			_station_idle(delta)
		"follow":
			(world.get("landing") as Landing).follow(self, delta)
		"sit":
			human.play(Human.A_SIT)
		"boarder" when not route.is_empty():
			_follow_route(delta)      # viện binh từ hầm lên giữ tàu
		_:
			human.play(Human.A_IDLE)


## Đứng sát đồng đội quá thì dạt ra, khỏi dồn chồng một chỗ (tính 1/3 số khung cho nhẹ).
func _separate(delta: float) -> void:
	if ship == null or (Engine.get_physics_frames() + get_instance_id()) % 3 != 0:
		return
	var push := Vector2.ZERO
	for o_v in world.call("foes_cached", space_key(), team != "enemy", null):
		if not is_instance_valid(o_v) or o_v == self or not (o_v is Fighter) or not o_v.alive:
			continue
		var d := Vector2(position.x - o_v.position.x, position.z - o_v.position.z)
		var len := d.length()
		if len < 0.75:
			push += (d / len if len > 0.01 else Vector2.from_angle(randf() * TAU)) * (0.75 - len)
	if push != Vector2.ZERO:
		var mine: bool = team == "crew" and ship == world.get("player_ship")
		position = _ship_move(push.limit_length(1.0) * delta * 6.0, mine, false)


func _combat(delta: float) -> void:
	# Người đi theo lên bờ chỉ đánh kẻ đang đánh gần đó, hết thì quay lại theo, không chạy đi gây sự khắp đảo.
	if job == "follow":
		var th: Node = (world.get("landing") as Landing).threat(self)
		if th == null and _atk_t < 0.0:
			state = "idle"
			_aim_t = -1.0
			human.set_weapon("none")
			remove_meta("trail_s")
			return
		var obeying: bool = not (world.get("landing") as Landing).orders.order in ["follow", "guard"]
		if _target == null or not is_instance_valid(_target) or not bool(_target.get("alive")) or (obeying and th != null):
			_target = th
	_separate(delta)
	var foes := _foes()
	_think_t -= delta
	if _target == null or not is_instance_valid(_target) or not bool(_target.get("alive")) or int(_target.call("space_key")) != space_key():
		_target = _nearest(foes)
		_think_t = randf_range(0.25, 0.4)
	if _target == null:
		_atk_t = -1.0
		if team == "enemy" and ship == null:
			state = "search"
			_search_t = 0.0
		else:
			state = "idle"
			human.set_weapon("none")
		return
	# Ưu tiên kẻ gần nhất nếu nó áp sát.
	if _think_t <= 0.0:
		_think_t = randf_range(0.25, 0.4)
		var near := _nearest(foes)
		if near != null and near != _target and position.distance_to(near.call("space_pos")) < 2.2:
			_target = near
	var tp: Vector3 = _target.call("space_pos")
	_last_seen = tp
	var to := tp - position
	to.y = 0.0
	var dist := to.length()
	var dir := to.normalized() if dist > 0.01 else facing_dir()
	var dy := absf(tp.y - position.y)

	if _atk_t >= 0.0:
		_atk_t += delta
		_face(dir, delta)
		if not _atk_hit and _atk_t >= HIT_AT:
			_atk_hit = true
			Sfx.play("sword_swing", global_position, -6.0)
			if dist < 2.4 and dy <= REACH_Y and facing_dir().dot(dir) > 0.3:
				if _target is Fighter and ship != null and bool(world.call("battle_on", ship)) and randf() < (MELEE_GUARD_CREW if (_target as Fighter).team == "crew" else MELEE_GUARD):
					(_target as Fighter).guard_against(self)
				else:
					_target.call("hurt", damage, self, "sword")
					SwordFeel.hitch(human)
		if _atk_t >= 1.15:
			_atk_t = -1.0
			_atk_cd = randf_range(0.5, 1.3)
		return
	if _aim_t >= 0.0:
		_aim_t += delta
		_face(dir, delta)
		human.play(Human.A_PISTOL_AIM)
		if _aim_t >= 1.1:
			_aim_t = -1.0
			_shoot_cd = randf_range(5.0, 8.0)
			human.set_weapon("pistol", true)
			human.restart(Human.A_PISTOL_SHOOT, 0.05)
			human.kick()
			human.set_lock(false)
			_loaded = false
			_load_left = float(Weapons.GUNS[human.gun_id].reload)
			FX.pistol_smoke(world, human.muzzle_position(), global_transform.basis * Vector3(0, 0, 1))
			var aim_at: Vector3 = (_target as Node3D).global_position + Vector3(0, 1.1, 0)
			Sfx.play("pistol", global_position, 2.0)
			var chance := clampf(0.75 - dist * 0.028, 0.2, 0.7)
			if _target is Fighter and ship != null and bool(world.call("battle_on", ship)):
				chance *= BATTLE_PISTOL
			if _target.get("rolling") == true:
				chance = 0.0
			var struck := randf() < chance
			if not struck:
				aim_at += Vector3(randf_range(-0.9, 0.9), randf_range(-0.4, 0.8), randf_range(-0.9, 0.9))
			FX.tracer(world, human.muzzle_position(), aim_at)
			if struck:
				_target.call("hurt", 22.0, self, "pistol")
			_stagger = 0.6
		return
	# Súng rỗng mà địch còn xa: vừa tiến chậm vừa nạp (nạp xong trong lúc chờ _shoot_cd nên số phát bắn không đổi).
	if has_pistol and not _loaded and dist < 24.0 and dist > (4.5 if human.reloading() else 6.5):
		human.set_weapon("pistol")
		_face(dir, delta)
		if dist > 9.0 and ship == null:
			var on := _via(tp) - position
			on.y = 0.0
			_step(on.normalized(), WALK, delta)
			human.gait(Human.A_WALK, WALK)
		elif dist > 7.0 and ship != null:
			_chase_on_ship(tp, delta, true)
		else:
			human.play(Human.A_IDLE, 0.2)
		_reload_step(delta)
		return
	_drop_load()
	if has_pistol and _loaded and _shoot_cd <= 0.0 and dist > 5.0 and dist < 22.0 and (ship == null or open_line(ship.prof, position, tp)):
		_aim_t = 0.0
		human.set_weapon("pistol", false, true)
		return
	if dist > 1.75 or dy > REACH_Y:
		if not (human.weapon == "pistol" and has_pistol and _loaded and _shoot_cd < 1.0 and dist > 7.0):
			human.set_weapon("sword", false, dist < 6.0)
		if ship != null:
			_chase_on_ship(tp, delta)
		elif dist > 1.2:
			var way := _via(tp) - position
			way.y = 0.0
			_step(way.normalized(), RUN, delta)
			human.gait(Human.A_JOG, RUN)
		else:
			# Ngay dưới chân mà người ta ở trên cao: đứng ngửa mặt chờ.
			_face(dir, delta)
			human.play(Human.A_SWORD_IDLE)
	else:
		_face(dir, delta)
		human.set_weapon("sword", false, true)
		if _atk_cd <= 0.0 and human.armed_now() == "sword" and bool(world.call("take_attack_slot", self, _target)):
			_atk_t = 0.0
			_atk_hit = false
			var swing: String = ["Sword_Attack", "u2/Sword_Regular_C"][randi() % 2]
			_swing = swing
			# Lưỡi tới đúng lúc tính sát thương (HIT_AT), khỏi "chém xong mới đau".
			human.restart(swing, 0.12, float(Human.STRIKE[swing]) / HIT_AT)
		else:
			human.play(Human.A_SWORD_IDLE)


## Đi tới xem chỗ có tiếng huýt sáo hay xác đồng bọn (T2); vẫn canh chừng như thường, xem xong thì về chỗ.
func lure(at: Vector3, run := false) -> void:
	if not alive or team != "enemy" or ship != null or state == "combat" or state == "sleep":
		return
	state = "lure"
	_lure_at = at
	_lure_t = 0.0
	_lure_run = run


## AN3: bỏ đánh, chạy tới at, quay mặt vào chuông ở bell rồi kéo dây. Kéo xong gọi done (scripts/plantation.gd).
var _bell := Vector3.ZERO
var _bell_t := -1.0
var _bell_w := 0.0             # đã loay hoay sát chỗ đứng bao lâu
var _bell_cb := Callable()
const BELL_PULL := 2.4


func go_ring(at: Vector3, bell: Vector3, done: Callable) -> void:
	state = "ring"
	_lure_at = at
	_bell = bell
	_bell_t = -1.0
	_bell_w = 0.0
	_bell_cb = done
	_atk_t = -1.0
	_aim_t = -1.0
	human.set_weapon("none")


func _ring(delta: float) -> void:
	var to := (_lure_at - position) * Vector3(1, 0, 1)
	if _bell_t < 0.0:
		# Phải đứng đúng chỗ thì tay mới với tới dây; có người chen vào mà không vào hẳn được thì sau một giây cứ kéo.
		_bell_w = _bell_w + delta if to.length() < 0.6 else 0.0
		if to.length() > 0.06 and _bell_w < 1.0:
			to = (_via(_lure_at) - position) * Vector3(1, 0, 1)
			var near := _bell_w > 0.0
			_step(to.normalized(), minf(WALK if near else RUN, to.length() / maxf(delta, 0.001)), delta)
			human.gait(Human.A_WALK if near else Human.A_JOG, WALK if near else RUN)
			return
	_face((_bell - position) * Vector3(1, 0, 1), delta)
	human.play(Human.A_IDLE, 0.2)
	if _bell_t < 0.0:
		_bell_t = 0.0
		var act: HumanAct = human.acts()
		if act != null:
			var r: Array = [ActDefs.a(0.0)]
			var l: Array = [ActDefs.a(0.0)]
			for i in 3:
				var t0 := 0.25 + i * 0.7
				for e: Array in [[t0, 1.50], [t0 + 0.32, 1.08]]:
					r.append(ActDefs.k(float(e[0]), "c", Vector3(-0.03, float(e[1]), 0.46), Vector3(0.75, 0.1, 0.4), Vector3(0.3, 0.0, 0.9), 0.95))
					l.append(ActDefs.k(float(e[0]), "c", Vector3(0.03, float(e[1]) - 0.13, 0.46), Vector3(-0.75, 0.1, 0.4), Vector3(-0.3, 0.0, 0.9), 0.95))
			r.append(ActDefs.a(BELL_PULL))
			l.append(ActDefs.a(BELL_PULL))
			act.start({"name": "keo_chuong", "dur": BELL_PULL, "in": 0.15, "out": 0.2, "kind": "deed", "R": r, "L": l,
				"spine": [[0.0, 0, 0, 0], [0.25, -0.05, 0, 0], [0.57, 0.22, 0, 0], [0.95, -0.05, 0, 0], [1.27, 0.22, 0, 0], [1.65, -0.05, 0, 0], [1.97, 0.22, 0, 0], [BELL_PULL, 0, 0, 0]]})
	_bell_t += delta
	if _bell_t >= BELL_PULL * 0.4 and _bell_cb.is_valid():
		var cb := _bell_cb
		_bell_cb = Callable()
		cb.call()
	if _bell_t >= BELL_PULL:
		state = "idle"
		var pl: Node = world.get("character")
		if pl != null and bool(pl.get("alive")) and int(pl.call("space_key")) == space_key():
			alert(pl, false)


func _lure(delta: float) -> void:
	if _watch(delta):
		return
	var back := _lure_t >= 4.0
	var goal := home if back else _lure_at
	var to := goal - position
	to.y = 0.0
	if to.length() > 1.1:
		var run := _lure_run and not back
		to = _via(goal) - position
		to.y = 0.0
		_step(to.normalized(), RUN if run else WALK, delta)
		human.gait(Human.A_JOG if run else Human.A_WALK, RUN if run else WALK)
		return
	if back:
		state = "idle"
		return
	_lure_t += delta
	human.play(Human.A_IDLE)


## Thấy xác đồng bọn chưa ai soát: chạy tới xem, gọi mấy tên gần đó.
func _scan_bodies(delta: float) -> void:
	_scan_t -= delta
	if _scan_t > 0.0:
		return
	_scan_t = 0.4
	for c_v in (world.get("combatants") as Array):
		if not is_instance_valid(c_v) or not (c_v is Fighter):
			continue
		var c := c_v as Fighter
		if c.alive or c.team != "enemy" or c.ship != null or c.has_meta("found"):
			continue
		var to := c.position - position
		to.y = 0.0
		var d := to.length()
		if d > 12.0 * float(world.get("vision_scale")) or (d > 1.5 and facing_dir().dot(to / d) < 0.35):
			continue
		if not bool(world.call("line_clear", global_position + EYE, c.global_position + Vector3(0, 0.6, 0))):
			continue
		c.set_meta("found", true)
		meter = maxf(meter, 0.6)
		lure(c.position, true)
		world.call("on_body_found", self, c)
		return


## Đuổi trên tàu: đi thẳng khi cùng mặt sàn và còn nhích được, không thì theo lộ trình qua cầu thang.
var _chase_was := Vector3.INF     # chỗ đứng ở khung đuổi trước, và khung đó
var _chase_f := -99
func _chase_on_ship(tp: Vector3, delta: float, slow := false) -> void:
	_chase_t -= delta
	if _chase_t <= 0.0:
		_chase_t = 0.6
		# Đang theo lộ trình mà đích chưa dời và không kẹt thì giữ nguyên: tính lại giữa thang là bị chỉ quay về chân thang.
		var stale := _chase.is_empty() or (_chase.back() as Vector3).distance_to(tp) > 1.5 or _chase_stuck > 0.6
		if stale:
			var need := absf(tp.y - position.y) > 0.6 or _chase_stuck > 0.3
			_chase = Crew.route(ship.prof, position, tp) if need else []
			_chase_stuck = 0.0
	# Bị đồ chắn hẳn: đứng thủ thế vài khung dò đường vòng, không nhảy xuyên qua đồ.
	if _way != null and not _way_chase:
		_way = null
		_around_goal = Vector3.INF      # dò dở cho lộ trình về trạm: lát nữa về thì phải dò lại, không thì bị nhấc thẳng tới
	if _way != null:
		human.play(Human.A_SWORD_IDLE)
		if _way.step():
			var via := _way.result()
			if not via.is_empty():
				_chase = via + _chase
				_chase_t = 2.0
			elif not _chase.is_empty() and not _in_view(_chase[0]) and Bodies.now.is_free(self, ship, _chase[0]):
				position = _chase[0]
			_way = null
			_way_goal = Vector3.INF
		return
	# Đường vòng quanh đồ (các điểm sát nhau): tới gần hẳn mới sang điểm kế, không thì cắt góc rồi lại vướng đúng chỗ cũ.
	var dense := false
	while not _chase.is_empty():
		dense = _chase.size() > 1 and (_chase[0] as Vector3).distance_to(_chase[1]) < 0.5
		if Vector2((_chase[0] as Vector3).x - position.x, (_chase[0] as Vector3).z - position.z).length() >= (0.1 if dense else 0.35):
			break
		_chase.pop_front()
		dense = false
	var goal: Vector3 = _chase[0] if not _chase.is_empty() else tp
	# Đi chéo bị chắn hẳn (vd từ boong mũi xuống đầu thang bên mạn, kẹp giữa cột buồm và miệng hầm): dò đường vòng;
	# không ra thì thử đi hai cạnh vuông góc rồi dò lại.
	var left := Vector2(goal.x - position.x, goal.z - position.z).length()
	if goal.distance_to(_chase_goal) > 0.5:
		_chase_goal = goal
		_chase_best = left
		_chase_noprog = 0.0
	elif left < _chase_best - 0.1:
		_chase_best = left
		_chase_noprog = 0.0
		_chase_tries = 0
	else:
		_chase_noprog += delta
	if _chase_noprog > 0.5 and not _chase.is_empty():
		_chase_noprog = 0.0
		_chase_tries += 1
		if _chase_tries == 2:
			_chase.push_front(Vector3(goal.x, position.y, position.z))
		elif _chase_tries == 3:
			_chase.push_front(Vector3(position.x, position.y, goal.z))
		else:
			_chase_tries = 1
			_way = DeckSearch.new(ship, position, goal, _own_ship())
			_way_goal = goal
			_way_chase = true
		_chase_t = 1.0
		return
	var to := goal - position
	var climbs := absf(to.y) > 0.6
	to.y = 0.0
	var spd := WALK if slow else RUN      # slow: vừa đi vừa nạp đạn
	if to.length() < (0.05 if dense else 0.2):
		human.play(Human.A_IDLE if slow else Human.A_SWORD_IDLE)
		return
	# Tốc độ thật lấy trung bình: kẹt giữa hai vật thì cứ ba khung lại giật được 1 cm, xét từng khung sẽ tưởng còn đi được
	# và phát động tác chạy tại chỗ. Đo từ chỗ đứng khung trước, tức là tính cả phần bị đồng đội đẩy lùi: cả đám dồn vào
	# chân cột buồm thì ai cũng bước tới 7 cm rồi bị đẩy về 7 cm (28/12).
	var frame := Engine.get_physics_frames()
	var went := position.distance_to(_chase_was) / maxf(delta, 0.001) if frame - _chase_f <= 2 else spd
	_chase_was = position
	_chase_f = frame
	_pace = lerpf(_pace, minf(went, spd), 1.0 - exp(-10.0 * delta))
	_step(to.normalized(), minf(spd, to.length() / maxf(delta, 0.001)) if dense else spd, delta, climbs or not _chase.is_empty())
	var still := _pace < spd * 0.3
	_chase_stuck = _chase_stuck + delta if still else 0.0
	_still_t = _still_t + delta if still else 0.0
	# Bị chắn (đồng đội, góc đồ) thì đứng thủ thế, không chạy tại chỗ.
	if _still_t > 0.25:
		human.play(Human.A_IDLE if slow else Human.A_SWORD_IDLE)
	else:
		human.gait(Human.A_WALK if slow else Human.A_JOG, spd)


func _search(delta: float) -> void:
	meter = maxf(0.3, meter - 0.05 * delta)
	var pl: Node = world.get("character")
	if pl != null and bool(pl.get("alive")) and int(pl.call("space_key")) == space_key() and _sense_player(pl) > 0.0:
		state = "combat"
		_target = pl
		return
	_search_t += delta
	var goal := _last_seen if _search_t < 12.0 else home
	var to := goal - position
	to.y = 0.0
	if to.length() > 1.0:
		to = _via(goal) - position
		to.y = 0.0
		_step(to.normalized(), RUN if _search_t < 12.0 else WALK, delta)
		human.gait(Human.A_JOG if _search_t < 12.0 else Human.A_WALK, RUN if _search_t < 12.0 else WALK)
	else:
		human.play(Human.A_IDLE)
		if _search_t >= 12.0:
			state = "idle"
			meter = 0.0
			_alerted_sound = false
			human.set_weapon("none")
