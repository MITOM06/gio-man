class_name Bounty
extends RefCounted
## AQ2 (28/12): truy nã theo từng nước và treo tiền thưởng.
##  - Mỗi nước giữ mức truy nã riêng (Game.wanted). Nước nào truy nã thì tàu hoàng gia nước đó săn, sang vùng biển của
##    nước không truy nã mình là thoát. Yên ổn thì mức giảm dần, đã treo thưởng thì giảm chậm hơn.
##  - Từ 2 sao: treo tiền thưởng, ai cũng muốn cái đầu mình. Biển: tàu thợ săn tiền thưởng, từ 3 sao tàu cướp gần đó cũng
##    đổi hướng tới. Phố: người đi đường nhận ra mặt thì ngờ ngợ ("?"), rồi chạy đi báo lính hoặc liều lao vào ("!");
##    thợ săn lùng quanh phố.
##  - Công bằng: ai săn mình cũng hiện ra ngoài tầm mắt và có báo trước; chạy khỏi tầm một lúc thì mất dấu; người chỉ điểm
##    chặn lại được (giơ súng doạ là bỏ chạy); lẫn vào đám đông, nấp, rời phố thì không ai nhận ra.
## Hết sao: đút tiền lính gác cảng, nộp phạt, hoặc thắng một tàu hoàng gia của nước đó rồi tha cho về báo tin
## (scripts/spoils.gd).

const POST := 2                         # từ chừng này sao thì treo thưởng
const PRICE := [[1.25, 1000.0], [2.25, 3000.0], [3.25, 6500.0], [4.0, 10000.0]]    # mức truy nã -> tiền thưởng
const DECAY := 150.0                    # giây để tự bớt một sao
const DECAY_POSTED := 240.0             # đã dán cáo thị treo thưởng thì quên chậm hơn
const HOT_R := 700.0

# ---- Trên biển ----
const NAVY := [0, 1, 1, 1, 2]           # số tàu hoàng gia cùng săn, theo sao
const MERC := [0, 0, 1, 1, 1]           # số tàu thợ săn tiền thưởng
const NAVY_REST := 80.0
const SHAKEN := 150.0                   # vừa cắt đuôi xong: chừng này giây không ai được phái tới nữa (AT2.3)
## Tội càng nặng thì mỗi sao sau càng khó lên (AT2.2): phần cộng thêm khi đang ở mức 0–1, 1–2, 2–3, 3–4.
const CLIMB := [1.0, 0.55, 0.4, 0.28]
const MERC_REST := 110.0
const SPOT := Vector2(1000.0, 1450.0)   # hiện ra cách mình chừng này
const SIGHT := 750.0                    # còn thấy buồm
const LOSE_T := 45.0                    # khuất chừng này giây thì mất dấu
const GANG_R := Vector2(650.0, 1700.0)

# ---- Trên bờ ----
const GRACE := 30.0                     # vừa lên bờ: chưa ai để ý
const KNOW_R := 8.0
const KNOW_T := 2.4                     # nhìn chừng này giây thì nhận ra
const INCIDENT_REST := Vector2(50.0, 80.0)
const DARE := [0.0, 0.0, 0.2, 0.4, 0.55]     # phần người liều lao vào thay vì đi báo lính
const DARE_MAX := 2
const FOOT := [0, 0, 1, 2, 3]           # số thợ săn cùng lùng trong phố
const FOOT_REST := 120.0
const TELL_T := 30.0

var world: Node
var sea := true                         # kiểm thử tắt từng phần
var land := true
var stats := {"navy": 0, "merc": 0, "gang": 0, "know": 0, "tell": 0, "told": 0, "dare": 0, "foot": 0, "lost": 0}   # kiểm thử đọc

var _where_t := 0.0
var _trail_t := 0.0
var _navy_t := 20.0
var _merc_t := 40.0
var _gang_t := 60.0
var _land_t := 0.0                      # đã ở trên bờ bao lâu
var _next := 0.0                        # bao lâu nữa mới có người để ý tiếp
var _foot_t := 45.0
var _eye := {}                          # người đang ngờ ngợ: {cr, c, k, face}
var _tell := {}                         # người đang đi báo lính: {cr, c, t, at, kind}
var _dares: Array = []                  # [Fighter, Crowd]
var _foot: Array = []                   # thợ săn trong phố
var _marks := {}


func _init(w: Node) -> void:
	world = w


# ================= Dùng chung =================

## Tàu này có coi mình là kẻ thù không (chưa kể chuyện vừa bị bắn).
static func foe(e: Ship) -> bool:
	if e.has_meta("spared"):
		return false
	if e.nation == "tho_san":
		return e.has_meta("hunter")
	return e.faction == "pirate" or (e.faction == "navy" and Game.wanted_by(e.nation) >= 0.25)


## Tiền thưởng trên đầu mình ở một mức truy nã (0 = chưa treo).
static func price(level: float) -> int:
	if Game.stars_of(level) < POST:
		return 0
	for i in range(1, PRICE.size()):
		if level <= float(PRICE[i][0]) or i == PRICE.size() - 1:
			var a: Array = PRICE[i - 1]
			var b: Array = PRICE[i]
			return int(roundf(lerpf(a[1], b[1], clampf((level - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)) / 50.0)) * 50
	return 0


static func price_now() -> int:
	return price(Game.notoriety)


## Nước đang săn mình ở chỗ này: vùng biển có chủ thì chỉ nước đó, biển xa thì nước truy nã gắt nhất.
static func hunter_nation() -> String:
	return Game.wanted_at if Game.wanted_at != "" else Game.wanted_most()


## Nước ghi tội cho việc làm ở chỗ này: vùng có chủ thì nước đó, không thì cảng gần nhất (tin rồi cũng tới).
func nation_here() -> String:
	var p: Vector3 = world.call("focus_position")
	var isls: Array = world.get("islands")
	var z := Nations.zone(p, isls)
	if z != "":
		return z
	var bd := INF
	for isl: Island in isls:
		var d := Vector2(isl.position.x - p.x, isl.position.z - p.z).length_squared()
		if d < bd and Nations.PORT_NATION.has(str(isl.def["id"])):
			bd = d
			z = Nations.PORT_NATION[str(isl.def["id"])]
	return z


func add(amount: float, why: String, nat := "") -> void:
	var n := nat if Nations.NATIONS.has(nat) else nation_here()
	var before := Game.stars_of(Game.wanted_by(n))
	Game.wanted[n] = climb(Game.wanted_by(n), amount)
	var after := Game.stars_of(Game.wanted_by(n))
	if after <= before:
		return
	Sfx.play("bounty", null, -4.0)
	var money := price(Game.wanted_by(n))
	if money > 0:
		Game.say(world.tr("%s treo thưởng %s vàng lấy đầu bạn (%d sao): %s. Ai cũng muốn món tiền này.") % [Nations.name_of(n), HUD.fmt(money), after, why])
	else:
		Game.say(world.tr("%s truy nã bạn, %d sao: %s. Tàu hoàng gia sẽ săn bạn.") % [Nations.name_of(n), after, why])
	_navy_t = minf(_navy_t, 8.0)


## Mức truy nã mới sau khi thêm một tội nặng `amount` vào mức `lv`.
static func climb(lv: float, amount: float) -> float:
	var left := amount
	while left > 0.0001 and lv < 4.0:
		var k: float = CLIMB[mini(int(lv), CLIMB.size() - 1)]
		var step := minf(left * k, floorf(lv) + 1.0 - lv)
		lv += step
		left -= step / k
	return clampf(lv, 0.0, 4.0)


## Tàu mình đắm: ai cũng tưởng mình chết rồi (AT2.4). Đang bị truy nã mức cao nhất ở đâu thì xoá sạch mọi nơi.
func drowned() -> bool:
	var top := false
	for n: String in Nations.NATIONS:
		top = top or Game.stars_of(Game.wanted_by(n)) >= 4
	if not top:
		return false
	for n: String in Nations.NATIONS:
		Game.wanted[n] = 0.0
	return true


func tick(delta: float) -> void:
	_where_t -= delta
	if _where_t <= 0.0:
		_where_t = 0.5
		_where()
	_decay(delta)
	if sea:
		_sea(delta)
	_trail_t -= delta
	if _trail_t <= 0.0:
		_trail_t = 0.5
		_trail(0.5)
	_land(delta)


func _where() -> void:
	var was := Game.wanted_at
	Game.wanted_at = Nations.zone(world.call("focus_position"), world.get("islands"))
	if Game.wanted_at != was and Game.wanted_at != "" and Game.wanted_stars() == 0 and Game.stars_of(Game.wanted_by("")) >= POST:
		Game.say(world.tr("Vùng biển %s không truy nã bạn. Tàu săn của %s không theo vào đây.") % [Nations.name_of(Game.wanted_at), Nations.name_of(Game.wanted_most())])


func _decay(delta: float) -> void:
	var hot := {}
	var p: Vector3 = world.call("focus_position")
	for e_v: Variant in world.get("enemies"):
		if is_instance_valid(e_v) and (e_v as Ship).faction == "navy" and (e_v as Ship).is_target() and not (e_v as Ship).has_meta("spared") \
				and (e_v as Ship).global_position.distance_to(p) < HOT_R:
			hot[(e_v as Ship).nation] = true
	for n: String in Nations.NATIONS:
		var lv := Game.wanted_by(n)
		if lv > 0.0 and not hot.has(n):
			Game.wanted[n] = maxf(0.0, lv - delta / (DECAY_POSTED if Game.stars_of(lv) >= POST else DECAY))


# ================= Trên biển =================

func _hunters(kind: String) -> int:
	var n := 0
	for e_v: Variant in world.get("enemies"):
		if is_instance_valid(e_v) and (e_v as Ship).is_target() and (e_v as Ship).has_meta("hunter") and str(((e_v as Ship).get_meta("hunter") as Dictionary)["kind"]) == kind:
			n += 1
	for plan: Dictionary in world.get("_spawn_queue"):
		if str(plan.get("hunter", "")) == kind:
			n += 1
	return n


func _sea(delta: float) -> void:
	_navy_t = maxf(0.0, _navy_t - delta)
	_merc_t = maxf(0.0, _merc_t - delta)
	_gang_t = maxf(0.0, _gang_t - delta)
	var nat := hunter_nation()
	var st := Game.stars_of(Game.wanted_by(nat))
	if st <= 0 or not bool(world.call("player_at_sea")) or bool(world.call("hunting")) or bool(world.call("at_port")):
		return
	if _navy_t <= 0.0:
		_navy_t = NAVY_REST
		if _hunters("navy") < NAVY[st]:
			_send("navy", nat, st)
	if st >= POST and _merc_t <= 0.0:
		_merc_t = MERC_REST
		if _hunters("merc") < MERC[st]:
			_send("merc", nat, st)
	if st >= 3 and _gang_t <= 0.0:
		_gang_t = 60.0 if st == 3 else 35.0
		if _hunters("gang") < 1:
			_turn_gang()


## Cỡ tàu đi săn: theo số sao, nhưng không quá xa cỡ tàu mình đang lái.
static func hunter_grade(st: int) -> int:
	var mine := Game.tier(Game.current)
	return clampi(clampi(int(Nations.HUNTER_TIER[clampi(st, 1, 4) - 1]), mine - 1, mine + (1 if st >= 4 else 0)), 0, Game.TOP_TIER)


## Thả một tàu săn ngoài khơi, tránh phía máy quay đang nhìn. false = không có chỗ.
func _send(kind: String, nat: String, st: int) -> bool:
	var p: Vector3 = world.call("focus_position")
	var cam := world.get_viewport().get_camera_3d()
	var look := -cam.global_basis.z if cam != null else Vector3.FORWARD
	look.y = 0.0
	look = look.normalized()
	var best := Vector3.INF
	for i in 40:
		var a := randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var q := p + dir * randf_range(SPOT.x, SPOT.y)
		q.y = 0.0
		if Game.edge_dist(q) > Game.WORLD_RADIUS - 400.0 or not bool(world.call("is_open_sea", q, 260.0)):
			continue
		best = q
		if look.dot(dir) < 0.45:
			break
	if best == Vector3.INF:
		return false
	var fac := "navy" if kind == "navy" else "pirate"
	var own := nat if kind == "navy" else "tho_san"
	world.set("spawn_tier", Nations.ship_for(fac, own, hunter_grade(st)))
	var ok: bool = world.call("_spawn_soon", false, fac, best, own, -1, {"hunter": kind, "for": nat})
	world.set("spawn_tier", -1)
	return ok


## Tàu săn vừa dựng xong ngoài khơi (world._pump_spawns gọi).
func joined(e: Ship, plan: Dictionary) -> void:
	var kind := str(plan["hunter"])
	var p: Vector3 = world.call("focus_position")
	_mark_hunter(e, kind, str(plan.get("for", "")))
	stats[kind] = int(stats[kind]) + 1
	var d := e.global_position - p
	var dir := Treasure.direction(d.x, d.z)
	if kind == "navy":
		Game.say(world.tr("%s đang tiến về phía bạn từ hướng %s.") % [e.display_name.get_slice("  ·  ", 0), dir])
	else:
		Game.say(world.tr("Thợ săn tiền thưởng đang tới từ hướng %s, vì %s vàng trên đầu bạn. Bỏ xa hoặc đánh trả.") % [dir, HUD.fmt(price(Game.wanted_by(str(plan.get("for", "")))))])


func _mark_hunter(e: Ship, kind: String, nat: String) -> void:
	e.set_meta("hunter", {"kind": kind, "for": nat, "at": world.call("focus_position"), "lost": 0.0, "ask": 25.0, "near": false})


## Từ 3 sao: một tàu cướp gần đó đổi hướng tới lấy thưởng.
func _turn_gang() -> void:
	var p: Vector3 = world.call("focus_position")
	for e_v: Variant in world.get("enemies"):
		if not is_instance_valid(e_v):
			continue
		var e: Ship = e_v
		var d := e.global_position - p
		if e.faction != "pirate" or not Nations.GANGS.has(e.nation) or not e.is_target() or e.boarded or d.length() < GANG_R.x or d.length() > GANG_R.y \
				or e.has_meta("general") or e.has_meta("legend") or e.has_meta("hunter") or Sabotage.quiet(e) or e.anchored or (e.get_meta("ai") as Node).get("lead") != null:
			continue
		_mark_hunter(e, "gang", hunter_nation())
		stats["gang"] = int(stats["gang"]) + 1
		Game.say(world.tr("Tàu %s ở hướng %s đổi buồm về phía bạn: chúng cũng muốn món tiền thưởng.") % [Nations.name_of(e.nation), Treasure.direction(d.x, d.z)])
		return


## Tàu săn còn bám được mình không.
func _trail(dt: float) -> void:
	var p: Vector3 = world.call("focus_position")
	var clean := Game.wanted_at != "" and Game.wanted_stars() == 0
	for e_v: Variant in world.get("enemies"):
		if not is_instance_valid(e_v):
			continue
		var e: Ship = e_v
		var d := e.global_position.distance_to(p)
		if not e.has_meta("hunter"):
			# Thợ săn đã mất dấu mà mình lại sáp tới gần: nhận ra ngay.
			if e.nation == "tho_san" and e.is_target() and d < 450.0 and price_now() > 0:
				_mark_hunter(e, "merc", hunter_nation())
			continue
		var h: Dictionary = e.get_meta("hunter")
		var lv := Game.wanted_by(str(h["for"]))
		if clean or Game.stars_of(lv) < (1 if str(h["kind"]) == "navy" else POST):
			e.remove_meta("hunter")
			continue
		if d < SIGHT:
			h["at"] = p
			h["lost"] = 0.0
			h["near"] = true
			continue
		h["lost"] = float(h["lost"]) + dt
		h["ask"] = float(h["ask"]) - dt
		if float(h["ask"]) <= 0.0:
			h["ask"] = 25.0
			h["at"] = p + Vector3(randf_range(-250, 250), 0, randf_range(-250, 250))
		if float(h["lost"]) > LOSE_T:
			e.remove_meta("hunter")
			stats["lost"] = int(stats["lost"]) + 1
			if bool(h["near"]) and _hunters("navy") + _hunters("merc") + _hunters("gang") == 0:
				Game.say(world.tr("Đã cắt đuôi tàu săn."))
				_navy_t = maxf(_navy_t, SHAKEN)
				_merc_t = maxf(_merc_t, SHAKEN)
				_gang_t = maxf(_gang_t, SHAKEN)


## Hướng chạy của tàu đi săn (tới chỗ mình) hoặc tàu vừa được tha (rời xa mình). ZERO = cứ đi như thường.
func heading(e: Ship) -> Vector3:
	var to := Vector3.ZERO
	if e.has_meta("hunter"):
		to = ((e.get_meta("hunter") as Dictionary)["at"] as Vector3) - e.global_position
		if Vector2(to.x, to.z).length() < 60.0:
			return Vector3.ZERO
	elif e.has_meta("spared"):
		to = e.global_position - (world.call("focus_position") as Vector3)
		if to.length() > 1800.0:
			return Vector3.ZERO
	to.y = 0.0
	return to.normalized()


# ================= Trên bờ =================

func _ch() -> PlayerCharacter:
	return world.get("character")


## Đang đi trong phố của một cảng, không bận hộp thoại, cạy khoá, nấp...
func _in_town() -> Crowd:
	var ch := _ch()
	if ch == null or not ch.active or not ch.alive or ch.ship != null or ch.level != "land" or bool(world.call("hunting")):
		return null
	for cr_v: Variant in world.get("crowds"):
		if is_instance_valid(cr_v) and not (cr_v is HallCrowd) and (cr_v as Crowd).visible and (cr_v as Crowd).ready_done and (cr_v as Crowd).isl.has_port:
			return cr_v
	return null


func _land(delta: float) -> void:
	_step_tell(delta)
	_step_dares()
	_step_foot(delta)
	_step_marks()
	var cr := _in_town()
	if cr == null:
		_land_t = 0.0
		_eye = {}
		return
	var st := Game.wanted_stars()
	_land_t += delta
	if not land or st < POST or _land_t < GRACE or bool(world.call("ui_blocked")):
		_eye = {}
		return
	_step_eye(cr, st, delta)
	_foot_t = maxf(0.0, _foot_t - delta)
	if _foot_t <= 0.0 and _foot.size() < FOOT[st]:
		_foot_t = FOOT_REST if _send_foot(cr, st) else 8.0


func _sees(c: Crowd.Citizen, reach: float) -> bool:
	var ch := _ch()
	if ch.hidden or ch.blend > 0.5 or ch.crouching and ch.in_bush:
		return false
	var to := ch.global_position - c.global_position
	if absf(to.y) > 3.0:
		return false
	to.y = 0.0
	return to.length() < reach and Vector3(sin(c.rotation.y), 0, cos(c.rotation.y)).dot(to.normalized()) > 0.35 \
			and bool(world.call("line_clear", c.global_position + Vector3(0, 1.6, 0), ch.global_position + Vector3(0, 1.2, 0)))


func _calm(c: Crowd.Citizen) -> bool:
	return not c.dead and c.flee_t <= 0.0 and c.hit_t <= 0.0 and not c.back and c.wary <= 0.0


## Người đi đường ngờ ngợ nhìn mình: "?" đậm dần, đủ lâu thì nhận ra. Quay đi, ra khỏi tầm, lẫn vào đám đông thì thôi.
func _step_eye(cr: Crowd, st: int, delta: float) -> void:
	if _eye.is_empty():
		_next = maxf(0.0, _next - delta)
		if _next > 0.0 or not _tell.is_empty() or _fighting():
			return
		_next = 0.4
		var best: Crowd.Citizen = null
		var bd := KNOW_R
		for c_v: Variant in cr.people:
			if not is_instance_valid(c_v):
				continue
			var c: Crowd.Citizen = c_v
			var d := c.global_position.distance_to(_ch().global_position)
			if c.kind in ["walker", "talker"] and d < bd and d > 1.5 and _calm(c) and _sees(c, KNOW_R):
				bd = d
				best = c
		if best != null:
			_eye = {"cr": cr, "c": best, "k": 0.0, "face": best.face}
		return
	var who: Variant = _eye["c"]
	if not is_instance_valid(who) or not _calm(who):
		_next = 6.0
		_eye = {}
		return
	var w: Crowd.Citizen = who
	var see := _sees(w, KNOW_R + 3.0)
	_eye["k"] = float(_eye["k"]) + (delta / KNOW_T if see else -delta / 1.5)
	if see:
		var to := _ch().global_position - w.global_position
		to.y = 0.0
		w.wait = maxf(w.wait, 0.35)
		w.face = to.normalized()
		cr._face_to(w, to, delta, 5.0)
	_mark(w, clampf(float(_eye["k"]), 0.0, 1.0))
	if float(_eye["k"]) <= 0.0:
		w.face = _eye["face"]
		_eye = {}
		_next = 10.0
	elif float(_eye["k"]) >= 1.0:
		var face: Vector3 = _eye["face"]
		_eye = {}
		_next = randf_range(INCIDENT_REST.x, INCIDENT_REST.y)
		stats["know"] = int(stats["know"]) + 1
		_mark(w, 1.0, true)
		Sfx.play("alert", w.global_position, -6.0)
		if randf() < DARE[st] and _dares.size() < DARE_MAX and not w.human.female():
			_dare(cr, w)
		else:
			_go_tell(cr, w, face)


func _fighting() -> bool:
	for f_v: Variant in world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter and (f_v as Fighter).alive and (f_v as Fighter).team == "enemy" and (f_v as Fighter).state == "combat" \
				and (f_v as Fighter).global_position.distance_to(_ch().global_position) < 60.0:
			return true
	return false


# ---------- Đi báo lính ----------

func _guard_near(cr: Crowd, p: Vector3) -> Crowd.Citizen:
	var best: Crowd.Citizen = null
	var bd := 140.0
	for c_v: Variant in cr.people:
		if is_instance_valid(c_v) and (c_v as Crowd.Citizen).kind == "guard":
			var d := (c_v as Crowd.Citizen).global_position.distance_to(p)
			if d < bd:
				bd = d
				best = c_v
	return best


func _go_tell(cr: Crowd, c: Crowd.Citizen, face: Vector3) -> void:
	var g := _guard_near(cr, c.global_position)
	if g == null:
		cr._flee(c, _ch().global_position, 5.0)      # không có lính nào để báo: thấy kẻ có tiền thưởng thì tránh xa
		return
	stats["tell"] = int(stats["tell"]) + 1
	_tell = {"cr": cr, "c": c, "t": 0.0, "re": 0.0, "at": _ch().global_position, "kind": c.kind, "face": face}
	c.kind = "walker"
	c.wait = 0.0
	c.at = cr._nearest_node(c.global_position)
	Game.say(world.tr("Có người nhận ra bạn, đang chạy đi báo lính. Giơ súng doạ là họ bỏ chạy, hoặc rời khỏi đây."))


func _step_tell(delta: float) -> void:
	if _tell.is_empty():
		return
	var c_v: Variant = _tell["c"]
	if not is_instance_valid(c_v) or (c_v as Crowd.Citizen).dead:
		_tell = {}
		return
	var c: Crowd.Citizen = c_v
	var cr: Crowd = _tell["cr"]
	_tell["t"] = float(_tell["t"]) + delta
	var g := _guard_near(cr, c.global_position)
	if c.flee_t > 0.0 or c.hit_t > 0.0 or g == null or float(_tell["t"]) > TELL_T:
		_end_tell()
		return
	c.alarm_t = 1.0            # chạy, không đi thong thả (Crowd._step)
	_mark(c, 1.0, true)
	if _sees(c, 30.0):
		_tell["at"] = _ch().global_position
	if c.global_position.distance_to(g.global_position) < 4.0:
		stats["told"] = int(stats["told"]) + 1
		var n := cr.call_guards(_tell["at"], 70.0)
		if n > 0:
			Game.say(world.tr("Lính tuần đã nghe chỉ điểm, đang chạy tới chỗ bạn vừa đứng."))
		_end_tell()
		return
	_tell["re"] = float(_tell["re"]) - delta
	if float(_tell["re"]) <= 0.0:
		_tell["re"] = 1.5
		c.path = cr._route(cr._nearest_node(c.global_position), cr._nearest_node(g.global_position))


## Xong chuyện: người đứng nói chuyện quay về chỗ cũ, người đi đường đi tiếp.
func _end_tell() -> void:
	var c: Crowd.Citizen = _tell["c"]
	var cr: Crowd = _tell["cr"]
	c.alarm_t = 0.0
	c.kind = str(_tell["kind"])
	c.face = _tell["face"]
	if c.kind == "talker" and c.flee_t <= 0.0:
		c.at = cr._nearest_node(c.global_position)
		c.path = cr._route(c.at, cr._nearest_node(c.spot))
		c.back = true
	_tell = {}


# ---------- Kẻ liều ----------

## Người đi đường rút dao lao vào: vẫn đúng người đó, đứng đúng chỗ đó.
func _dare(cr: Crowd, c: Crowd.Citizen) -> void:
	stats["dare"] = int(stats["dare"]) + 1
	var man := c.human
	var pos := c.global_position
	var yaw := c.rotation.y
	cr.people.erase(c)
	cr.isl.npcs.erase(c)
	if c.carry != null:
		c.carry.visible = false
	c.remove_child(man)
	man.show_gun = false
	var f := Fighter.spawn(world, world as Node3D, pos, "enemy", null, null, null, man)
	f.rotation.y = yaw
	f.home = pos
	f.display_name = "Kẻ ham tiền thưởng"
	f.hp = 42.0
	f.max_hp = 42.0
	f.damage = 9.0
	f.loot = 12
	man.set_arms("dao", "sung_ngan")
	f.alert(_ch(), false)
	c.queue_free()
	_dares.append([f, cr])
	Game.say(world.tr("Một kẻ ham tiền thưởng rút dao lao vào bạn!"))


func _step_dares() -> void:
	var ch := _ch()
	for one: Array in _dares.duplicate():
		var gone := not is_instance_valid(one[0]) or not (one[0] as Fighter).alive
		if not gone:
			var f: Fighter = one[0]
			# Mất dấu mình rồi thì thôi, về nhà (khuất mắt mới biến mất).
			if f.state == "idle" and f.global_position.distance_to(ch.global_position) > 28.0 and _unseen(f.global_position):
				(world.get("combatants") as Array).erase(f)
				f.queue_free()
				gone = true
		if gone:
			_dares.erase(one)
			(one[1] as Crowd)._missing += 1
			(one[1] as Crowd)._kill_ms = Time.get_ticks_msec()


## Chỗ p có khuất mắt người chơi không: ngoài khung hình hoặc có nhà che.
func _unseen(p: Vector3) -> bool:
	var cam := world.get_viewport().get_camera_3d()
	if cam == null:
		return true
	if cam.global_position.distance_to(p) > 170.0 or not cam.is_position_in_frustum(p + Vector3(0, 1.0, 0)):
		return true
	return not bool(world.call("line_clear", cam.global_position, p + Vector3(0, 1.7, 0))) and not bool(world.call("line_clear", cam.global_position, p + Vector3(0, 0.6, 0)))


# ---------- Thợ săn trong phố ----------

func _send_foot(cr: Crowd, st: int) -> bool:
	var ch := _ch()
	var p := ch.global_position
	var spots: Array = []
	for n: Vector3 in cr.nodes:
		var d := n.distance_to(p)
		if d > 38.0 and d < 85.0 and not cr._on_pier(n.x, n.z) and _unseen(n):
			spots.append(n)
	if spots.is_empty():
		return false
	var at: Vector3 = spots[randi() % spots.size()]
	var f := Fighter.spawn(world, world as Node3D, at, "enemy", Human.resolve_outfit({"ma": "player_san", "female": false}, randi()))
	f.display_name = "Thợ săn tiền thưởng"
	f.max_hp = 90.0 + 15.0 * st
	f.hp = f.max_hp
	f.damage = 13.0 + st
	f.loot = 60 + 30 * st
	f.has_pistol = randf() < 0.5
	f.set_meta("bounty", {"t": 0.0, "ask": 0.0})
	_foot.append(f)
	stats["foot"] = int(stats["foot"]) + 1
	Game.say(world.tr("Thợ săn tiền thưởng đang lùng bạn quanh phố. Lẫn vào đám đông, nấp kín hoặc rời phố là họ mất dấu."))
	return true


## Thợ săn hỏi thăm rồi lần tới gần chỗ mình (không biết chính xác), tự nhìn thấy mới đánh. Lùng mãi không thấy thì bỏ đi.
func _step_foot(delta: float) -> void:
	var ch := _ch()
	for f_v: Variant in _foot.duplicate():
		if not is_instance_valid(f_v) or not (f_v as Fighter).alive:
			_foot.erase(f_v)
			_foot_t = maxf(_foot_t, FOOT_REST)
			continue
		var f: Fighter = f_v
		var m: Dictionary = f.get_meta("bounty")
		var d := f.global_position.distance_to(ch.global_position)
		if f.state == "combat":
			m["t"] = 0.0
			continue
		m["t"] = float(m["t"]) + delta
		m["ask"] = float(m["ask"]) - delta
		var off := not ch.active or ch.ship != null or Game.wanted_stars() < POST or float(m["t"]) > 100.0
		if off:
			if d > 30.0 and _unseen(f.global_position):
				_foot.erase(f)
				(world.get("combatants") as Array).erase(f)
				f.queue_free()
			continue
		if float(m["ask"]) <= 0.0 and f.state in ["idle", "lure"]:
			m["ask"] = 14.0
			var a := randf() * TAU
			var r := randf_range(4.0, 14.0)
			f.lure(ch.global_position + Vector3(cos(a) * r, 0, sin(a) * r), d > 40.0)


# ---------- Dấu trên đầu ----------

func _mark(who: Node3D, k: float, hot := false) -> void:
	var l: Label3D = _marks.get(who)
	if l == null or not is_instance_valid(l):
		l = Label3D.new()
		l.font = UIStyle.font("bold")
		l.font_size = 64
		l.pixel_size = 0.0042
		l.outline_size = 14
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		who.add_child(l)
		l.position.y = 2.05 * (who.get("human") as Node3D).scale.y
		_marks[who] = l
	l.text = "!" if hot else "?"
	l.modulate = Color(1.0, 0.28, 0.2) if hot else Color(1.0, 0.88, 0.35, clampf(k * 1.6, 0.25, 1.0))
	l.set_meta("till", Time.get_ticks_msec() + (1500 if hot else 300))


func _step_marks() -> void:
	for c: Variant in _marks.keys():
		if not is_instance_valid(c) or not is_instance_valid(_marks[c]):
			_marks.erase(c)
		elif int((_marks[c] as Node).get_meta("till")) < Time.get_ticks_msec():
			(_marks[c] as Node).queue_free()
			_marks.erase(c)
