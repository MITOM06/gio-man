class_name TavernBrawl
extends Node3D
## AN4 (27/12): đánh nhau tay không trong quán (scripts/tavern.gd). Chuột trái khi chưa rút vũ khí là đấm (character.gd hỏi qua
## `fists`), Q giơ tay đỡ; đỡ đúng lúc đối thủ tung đòn thì hắn loạng choạng. Tối đa ba người vào cuộc, mỗi lúc một người ra đòn và đòn
## nào cũng có nhịp vung tay báo trước. Ai gục thì nằm đó, không ai chết. Người chơi gục thì tỉnh dậy ngoài cửa, mất ít tiền.
## Rút kiếm hay súng ra thì hết là ẩu đả: khách chạy, còn lại theo luật truy nã (scripts/civilians.gd).

signal over(win: bool)

const FOE_HP := 88.0
const MOVES := [["Punch_Jab", 14.0, 0.20, 0.42], ["Punch_Cross", 18.0, 0.24, 0.50], ["Punch_Cross", 27.0, 0.36, 0.78]]   # [hoạt cảnh, sát thương, giây chạm, giây cả đòn]
const HITS := {"Punch_Jab": 0.27, "Punch_Cross": 0.36}      # giây chạm trong hoạt cảnh gốc
const REACH := 1.30
const FOE_DMG := 9.0
const WIND := 0.48
const PARRY := 0.26
const DOWN_AT := 0.12              # còn chừng này máu là gục
const PRIZE := [10, 16, 25]
const PRIZES := 2                  # trận có thưởng mỗi ngày
const LOSS := 40                   # mất nhiều nhất
const HELP := 4.0                  # nhuệ khí thuỷ thủ khi thắng

var inn: Tavern
var on := false
var L := {}
var foes: Array = []               # Clerk đang đánh
var out: Array = []                # Clerk đã gục
var _s := {}                       # Clerk -> {hp, ph, t, cd, slot, act, dmg, hit}
var _turn: HallCrowd.Clerk
var _hit := {}                     # đòn của người chơi: {i, t, done}
var _combo := 0
var _combo_t := 0.0
var _block := 0.0
var _pose: PaddlePose
var _flung: Array = []             # [vật rơi, món gốc]
var _clean_t := 0.0
var _losing := false
var _snap_t := 0.0
# Khách say gây sự.
var _drunk := {}                   # {c, ph, t}
var _wait := 0.0


func setup(t: Tavern) -> void:
	inn = t


func _ch() -> PlayerCharacter:
	return inn.world.get("character")


## Hôm nay quán này có người say gây sự không.
func due(l: Dictionary) -> bool:
	var h := inn._hour()
	var port := Tavern.port_of(l)
	if h < 17.5 and h > 2.0 or int((Tavern.ledger()["say"] as Dictionary).get(port, -1)) == int(Game.day_count):
		return false
	return absi(hash("%s:say:%d" % [port, int(Game.day_count)])) % 100 < 45


func options(l: Dictionary, _p: Vector3) -> Array:
	if _drunk.is_empty() or _drunk["ph"] != "gay":
		return []
	var c: HallCrowd.Clerk = _drunk["c"]
	if not is_instance_valid(c):
		return []
	return [[-0.8, 3.0, {"type": "act", "text": tr("[F] Mời hắn một ly cho yên (%d vàng)") % (inn.rum_price(l) * 2), "call": treat.bind(l)}]]


# ---------- Khách say gây sự ----------

const TAUNTS := ["Nhìn cái gì? Quán này không tiếp loại cướp cạn.", "Ngươi giẫm lên giày ta. Xin lỗi mau.", "Bộ dạng này mà cũng đòi làm thuyền trưởng?"]


func _drunk_step(delta: float) -> void:
	var ch := _ch()
	if on or inn.dice.on() or inn.busy() or inn.here.is_empty() or str(inn.world.get("hud").get("modal")) != "":
		return
	var l: Dictionary = inn.here
	if _drunk.is_empty():
		if inn.floor_of(l, ch.global_position) != 0:
			return
		_wait += delta
		if _wait < 14.0:
			return
		_wait = 0.0
		var cr := inn.crowd(l)
		if cr == null:
			return
		for c_v: Variant in cr.people:
			var c := c_v as HallCrowd.Clerk
			if is_instance_valid(c) and bool(c.row.get("say", false)) and c.state == "lam" and c.ko_t <= 0.0 and c.flee_t <= 0.0:
				c.row["say"] = false
				_enlist(cr, c)
				_drunk = {"c": c, "ph": "toi", "t": 0.0, "L": l, "cr": cr}
				(Tavern.ledger()["say"] as Dictionary)[Tavern.port_of(l)] = int(Game.day_count)
				return
		return
	var c2: HallCrowd.Clerk = _drunk["c"]
	_drunk["t"] = float(_drunk["t"]) + delta
	if not is_instance_valid(c2) or c2.dead or c2.state != "danh":
		_drunk = {}
		return
	var d := _flat(ch.global_position - c2.global_position)
	if inn.floor_of(l, ch.global_position) != 0 or d > 5.5 and _drunk["ph"] == "gay" or float(_drunk["t"]) > 25.0:
		_calm(c2)
		return
	if _drunk["ph"] == "toi" and d < 1.15:
		_drunk["ph"] = "gay"
		_drunk["t"] = 0.0
		c2.human.restart("Push", 0.12)
		(_s[c2] as Dictionary)["busy"] = 0.9
		Game.say(tr("Gã say: \"%s\"") % tr(str(TAUNTS[absi(hash(Tavern.port_of(l))) % TAUNTS.size()])))
		Sfx.play("hurt", c2.global_position, -10.0, 0.7)
		inn.world.call("hint", "ta4_dam", tr("Tay không: chuột trái đấm, giữ Q đỡ. Bỏ đi thì hắn thôi."))
	elif _drunk["ph"] == "gay" and float(_drunk["t"]) > 9.0:
		var cr2: TavernCrowd = _drunk["cr"]
		_drunk = {}
		start(l, cr2, c2)


func _calm(c: HallCrowd.Clerk) -> void:
	_drunk = {}
	_s.erase(c)
	if is_instance_valid(c) and c.state == "danh":
		c.state = "nghi"
		c.stay = 1.0


func treat(l: Dictionary) -> void:
	var cost := inn.rum_price(l) * 2
	if Game.gold < cost:
		Game.say(tr("Không đủ vàng (cần %d).") % cost)
		return
	Game.add_gold(-cost)
	Sfx.play("coin")
	var c: HallCrowd.Clerk = _drunk["c"]
	_calm(c)
	Game.say("Gã say cười hềnh hệch, vỗ vai bạn rồi quay lại quầy.")
	inn.log_.append(["moi", cost])


# ---------- Bắt đầu, kết thúc ----------

## Rời chỗ đang đứng / ngồi để vào cuộc.
func _enlist(cr: TavernCrowd, c: HallCrowd.Clerk) -> void:
	var s := {"hp": FOE_HP, "ph": "vao", "t": 0.0, "cd": 0.6, "busy": 0.0, "way": [], "wt": 0.0, "gd": 0.0}
	if c.state == "lam" and cr._seated(c.st):
		s["way"] = [cr.xf * (c.st["stand"] as Vector3)]
		s["busy"] = 0.45
	cr._drop(c)
	c.state = "danh"
	c.way = []
	c.greet_t = 0.0
	_s[c] = s


func start(l: Dictionary, cr: TavernCrowd, first: HallCrowd.Clerk) -> void:
	if on or cr == null:
		return
	on = true
	L = l
	_drunk = {}
	_losing = false
	foes = []
	out = []
	_turn = null
	if not _s.has(first):
		_enlist(cr, first)
	foes.append(first)
	# Thêm một hoặc hai người bạn nhậu gần đó, không lôi người ngồi kẹt trong băng.
	var near: Array = []
	for c_v: Variant in cr.people:
		var c := c_v as HallCrowd.Clerk
		if c != first and is_instance_valid(c) and c.jobs.has("dung") and not c.dead and c.ko_t <= 0.0 and c.flee_t <= 0.0 and not c.human.female():
			near.append(c)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(first.global_position) < b.global_position.distance_squared_to(first.global_position))
	var more := 1 + absi(hash("%s%d" % [Tavern.port_of(l), int(Game.day_count)])) % 2
	for c: HallCrowd.Clerk in near.slice(0, more):
		_enlist(cr, c)
		(_s[c] as Dictionary)["cd"] = randf_range(0.8, 1.8)
		foes.append(c)
	cr.gather(first.global_position)
	var up := inn.crowd(l, 1)
	if up != null:
		up.gather(first.global_position + Vector3(0, 0, 0))
	_guard_pose(true)
	inn.log_.append(["danh", foes.size()])
	Sfx.play("alert", first.global_position, -8.0)
	inn.world.call("hint", "ta4_dam", tr("Tay không: chuột trái đấm, giữ Q đỡ. Ra khỏi cửa là thôi."))


func _guard_pose(yes: bool) -> void:
	if yes and _pose == null:
		_pose = PaddlePose.new()
		_pose.weight = 0.0
		_ch().human.skeleton.add_child(_pose)
	elif not yes and _pose != null:
		_pose.queue_free()
		_pose = null


func _stop() -> void:
	on = false
	_guard_pose(false)
	_hit = {}
	var ch := _ch()
	if ch != null and is_instance_valid(ch):
		ch.remove_meta("tay_khong")
	for c_v: Variant in foes:
		if is_instance_valid(c_v) and (c_v as HallCrowd.Clerk).state == "danh":
			(c_v as HallCrowd.Clerk).state = "nghi"
			(c_v as HallCrowd.Clerk).stay = 1.2
	foes = []
	_s = {}
	_turn = null
	_clean_t = 25.0


func closing(l: Dictionary) -> void:
	if on and L == l:
		_stop()
	if not _drunk.is_empty():
		_drunk = {}
	for q: Array in _flung:
		if is_instance_valid(q[0]):
			(q[0] as Node).queue_free()
	_flung = []
	_s = {}


func _win() -> void:
	var day: Array = Tavern.ledger()["danh"]
	if int(day[0]) != int(Game.day_count):
		day[0] = int(Game.day_count)
		day[1] = 0
	_stop()
	var g := 0
	if int(day[1]) < PRIZES:
		day[1] = int(day[1]) + 1
		g = PRIZE[int(L["h"]["inn"])]
		Game.add_gold(g)
		Game.morale = clampf(Game.morale + HELP, 0.0, 100.0)
		Game.say(tr("Cả quán đập bàn hò reo. Tiền cá cược: +%d vàng, anh em trên tàu nghe chuyện cũng phấn chấn.") % g)
		Sfx.play("coin")
	else:
		Game.say("Cả quán đập bàn hò reo. Hôm nay hết người dám đặt cược vào bạn.")
	inn.log_.append(["thang", g])
	Game.save_game()
	over.emit(true)


## Gục: tối mắt, tỉnh dậy trước cửa quán.
func _lose() -> void:
	if _losing:
		return
	_losing = true
	var ch := _ch()
	var l := L
	ch.hp = maxf(1.0, ch.hp)
	ch._knock_down()
	_guard_pose(false)
	var hud: Node = inn.world.get("hud")
	var tm := get_tree()
	await tm.create_timer(1.1, false).timeout
	hud.call("fade", 1.0, 0.7)
	await tm.create_timer(1.1, false).timeout
	if not is_instance_valid(ch) or not inn.live.has(l["id"]):
		hud.call("fade", 0.0, 0.5)
		_losing = false
		_stop()
		return
	_stop()
	var lost := mini(LOSS, int(ceil(Game.gold * 0.08)))
	Game.add_gold(-lost)
	var e := inn.entry(l, "truoc")
	var p := inn._ep(l, e, 1.5, (e["foot"] as Vector2).x + 1.5)
	p.y = inn.world.call("terrain_height", p)
	var door := inn._ep(l, e, 0.0, 0.0)
	ch.place(p + Vector3(0, 0.05, 0), atan2(p.x - door.x, p.z - door.z))
	ch.hp = maxf(ch.hp, ch.max_hp * 0.4)
	TavernCrowd.ground(ch.human, false, 0.0)
	ch.set("_down_t", Fighter.GETUP_T + 0.9)
	ch.set("_act_t", Fighter.GETUP_T + 0.9)
	ch.human.restart("u2/LayToIdle", 0.0)
	hud.call("fade", 0.0, 1.2)
	Game.say(tr("Tỉnh dậy trước cửa quán, đầu ong ong. Túi vơi mất %d vàng.") % lost)
	inn.log_.append(["thua", lost])
	_losing = false
	Game.save_game()
	over.emit(false)


## Chỗ đang đánh nhau.
func centre() -> Vector3:
	var ch := _ch()
	return ch.global_position if ch != null else Vector3.ZERO


## Khoảng cách từ p tới người gần nhất đang đánh.
func gap(p: Vector3) -> float:
	var d := _flat(p - centre())
	for c_v: Variant in foes:
		if is_instance_valid(c_v):
			d = minf(d, _flat(p - (c_v as Node3D).global_position))
	return d


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


# ---------- Người chơi đấm ----------

## character.gd gọi khi bấm đánh. true = đã xử lý thành cú đấm.
func punch() -> bool:
	var ch := _ch()
	if ch == null or ch.armed or inn.here.is_empty() or inn.dice.on() or _losing:
		return false
	if not _hit.is_empty():
		return true
	_combo = (_combo + 1) % MOVES.size() if _combo_t > 0.0 else 0
	var m: Array = MOVES[_combo]
	_hit = {"i": _combo, "t": 0.0, "done": false}
	ch.crouching = false
	ch.set("_act_t", float(m[3]))
	ch.human.set_weapon("none")
	ch.human.restart(m[0], 0.06, float(HITS[m[0]]) / float(m[2]))
	Sfx.play("sword_swing", ch.global_position, -8.0, 0.8)
	var f := _aim(ch, 2.3)
	if f != null:
		var to := f.global_position - ch.global_position
		ch.yaw = atan2(to.x, to.z)
	return true


## Người gần nhất trước mặt (đang đánh thì chỉ xét kẻ đang đánh).
func _aim(ch: PlayerCharacter, r: float) -> HallCrowd.Clerk:
	var best: HallCrowd.Clerk = null
	var bd := r
	if inn.here.is_empty():
		return null
	var cr := inn.crowd(inn.here, inn.floor_of(inn.here, ch.global_position))
	if cr == null:
		return null
	for c_v: Variant in (foes if on else cr.people):
		var c := c_v as HallCrowd.Clerk
		if not is_instance_valid(c) or c.ko_t > 0.0 or c.dead or absf(c.global_position.y - ch.global_position.y) > 1.0:
			continue
		var to := c.global_position - ch.global_position
		var d := _flat(to)
		var k := d + (0.9 if d > 0.5 and ch.facing_dir().dot(Vector3(to.x, 0, to.z).normalized()) < 0.3 else 0.0)
		if k < bd:
			bd = k
			best = c
	return best


func _punch_step(delta: float) -> void:
	_combo_t -= delta
	if _hit.is_empty():
		return
	var ch := _ch()
	var m: Array = MOVES[int(_hit["i"])]
	_hit["t"] = float(_hit["t"]) + delta
	if float(_hit["t"]) < float(m[2]) and on:
		# Lấn tới nửa bước.
		var f := _aim(ch, 2.3)
		if f != null and _flat(f.global_position - ch.global_position) > 0.85:
			ch.move_and_collide(ch.facing_dir() * delta * 1.7)
	if float(_hit["t"]) >= float(m[2]) and not bool(_hit["done"]):
		_hit["done"] = true
		_land(ch, m)
		if _hit.is_empty():
			return          # cú vừa rồi hạ người cuối cùng
	if float(_hit["t"]) >= float(m[3]):
		_hit = {}
		_combo_t = 0.55


func _land(ch: PlayerCharacter, m: Array) -> void:
	var c := _aim(ch, REACH)
	if c == null:
		return
	var to := c.global_position - ch.global_position
	if ch.facing_dir().dot(Vector3(to.x, 0, to.z).normalized()) < 0.35:
		return
	var cr := c.get_parent() as TavernCrowd
	if not on:
		if cr.fl != 0 or not c.jobs.has("dung"):
			# Người ngồi trong băng, người bưng đồ, trên gác: chỉ giật mình.
			cr.startle(c, ch.global_position)
			Sfx.play("punch", c.global_position, -8.0, 1.1)
			return
		if not _drunk.is_empty() and _drunk["c"] != c:
			_calm(_drunk["c"])
		start(inn.here, cr, c)
	_strike(cr, c, float(m[1]), ch.global_position)


func _strike(cr: TavernCrowd, c: HallCrowd.Clerk, dmg: float, from: Vector3) -> void:
	var s: Dictionary = _s.get(c, {})
	if s.is_empty():
		return
	var dir := (c.global_position - from) * Vector3(1, 0, 1)
	var at := c.global_position + Vector3(0, 1.45, 0) - dir.normalized() * 0.15
	if float(s["gd"]) > 0.0 and s["ph"] != "vung":
		dmg *= 0.3
		Sfx.play("punch", at, -8.0, 0.8)
	else:
		# Đang vung tay mà chỉ dính cú thoi nhẹ thì hắn vẫn đấm tiếp.
		if s["ph"] == "vung" and dmg < 16.0:
			s["hp"] = float(s["hp"]) - dmg
			Sfx.play("punch", at, -4.0, 1.1)
			FX.kick(0.006, randf_range(-0.008, 0.008))
			return
		s["ph"] = "dau"
		s["t"] = 0.0
		if _turn == c:
			_turn = null
		c.human.restart("Hit_Head" if dmg > 16.0 else "Hit_Chest", 0.04, 1.25)
		Sfx.play("punch", at, 0.0, randf_range(0.9, 1.05))
		FX.hit_stop(0.05)
		FX.kick(0.010, randf_range(-0.012, 0.012))
		_shove(cr, c, dir.normalized() * 0.22)
	s["hp"] = float(s["hp"]) - dmg
	if randf() < 0.55:
		scatter(c.global_position, dir, 1.15)
	if float(s["hp"]) > 0.0:
		return
	foes.erase(c)
	out.append(c)
	_s.erase(c)
	if _turn == c:
		_turn = null
	scatter(c.global_position, dir, 1.5)
	cr.knock_out(c, from)
	FX.hit_stop(0.09)
	if foes.is_empty():
		_win()


func _shove(cr: TavernCrowd, c: Node3D, v: Vector3) -> void:
	var np := c.global_position + v
	if not cr.grid.is_point_solid(cr._cell(cr._lp(np))):
		c.set_meta("day", v)


# ---------- Người chơi trúng đòn ----------

func _take(c: HallCrowd.Clerk) -> void:
	var ch := _ch()
	var to := (c.global_position - ch.global_position) * Vector3(1, 0, 1)
	var at := ch.global_position + Vector3(0, 1.45, 0) + to.normalized() * 0.2
	if _block > 0.0 and ch.facing_dir().dot(to.normalized()) > 0.1:
		Sfx.play("punch", at, -7.0, 0.75)
		FX.kick(0.006, 0.010)
		if _block < PARRY:
			# Đỡ đúng nhịp: hắn hụt đà, hở người.
			var s: Dictionary = _s[c]
			s["ph"] = "dau"
			s["t"] = -0.8
			c.human.restart("Hit_Chest", 0.05, 0.7)
			inn.log_.append(["do"])
		else:
			ch.hp = maxf(1.0, ch.hp - FOE_DMG * 0.2)
		return
	ch.hp -= FOE_DMG * ch.max_hp / 100.0
	ch.set("_regen_cd", 7.0)
	Sfx.play("punch", at, 0.0, 0.95)
	Sfx.play("hurt", ch.global_position, -7.0)
	FX.shake(0.10, 0.18)
	FX.kick(0.02, randf_range(-0.03, 0.03))
	if ch.hp <= ch.max_hp * DOWN_AT:
		scatter(ch.global_position, -to, 1.5)
		_lose()
		return
	if _hit.is_empty():
		ch.human.restart("Hit_Head" if randf() < 0.5 else "Hit_Chest", 0.05, 1.3)
		ch.set("_act_t", 0.28)
	if randf() < 0.4:
		scatter(ch.global_position, -to, 1.1)


# ---------- Mỗi bước ----------

func _process(delta: float) -> void:
	if _losing and _ch() != null and inn.here == L:
		TavernCrowd.ground(_ch().human, true, delta)


func _physics_process(delta: float) -> void:
	var ch := _ch()
	if ch == null or not is_instance_valid(ch) or inn == null:
		return
	if not ch.fists.is_valid():
		ch.fists = punch
	_punch_step(delta)
	_drunk_step(delta)
	_tidy(delta)
	if not on:
		return
	ch.set_meta("tay_khong", true)
	_block = _block + delta if ch.blocking and not _losing else 0.0
	if _losing:
		return
	if not ch.alive or inn.here != L or inn.floor_of(L, ch.global_position) < 0:
		_stop()
		inn.log_.append(["bo_di"])
		return
	if ch.armed or ch.aiming:
		# Có vũ khí thì không ai đánh tay không nữa.
		var cr := inn.crowd(L)
		var p := ch.global_position
		_stop()
		inn.log_.append(["rut_vu_khi"])
		if cr != null:
			cr.panic(p, 12.0, false)
		return
	_player_pose(ch, delta)
	if _turn == null or not is_instance_valid(_turn) or not foes.has(_turn):
		_turn = null
		var bd := 1e9
		for c: HallCrowd.Clerk in foes:
			var s: Dictionary = _s[c]
			if float(s["cd"]) <= 0.0 and s["ph"] == "thu":
				var d := _flat(c.global_position - ch.global_position)
				if d < bd:
					bd = d
					_turn = c


## Thế thủ: hai nắm tay trước mặt; giữ Q thì khép tay che đầu.
func _player_pose(ch: PlayerCharacter, delta: float) -> void:
	if _pose == null:
		return
	var free := _hit.is_empty() and float(ch.get("_act_t")) <= 0.0
	if not _hit.is_empty() and int(_hit["i"]) == 2:
		_heavy(_pose, float(_hit["t"]), delta)
	else:
		_pose.weight = move_toward(_pose.weight, 1.0 if free else 0.0, delta * (9.0 if free else 16.0))
		_fists(ch.human, _pose, 1.0 if ch.blocking else 0.0, inn._t)
	_snap_t -= delta
	# Đứng yên thì mặt hướng về đối thủ.
	if ch.velocity.length() < 0.4 and free:
		var f := _aim(ch, 3.0)
		if f != null:
			var to := f.global_position - ch.global_position
			ch.yaw = lerp_angle(ch.yaw, atan2(to.x, to.z), 1.0 - exp(-7.0 * delta))


## Đòn thứ ba: cú đấm dồn sức. Tay theo hoạt cảnh, thân tự vặn lấy đà rồi đổ người vào đòn.
static func _heavy(p: PaddlePose, t: float, delta: float) -> void:
	var hit: float = MOVES[2][2]
	var a := smoothstep(0.0, hit * 0.55, t)
	var b := smoothstep(hit * 0.50, hit, t)
	var c := 1.0 - smoothstep(hit + 0.12, float(MOVES[2][3]), t)
	p.use_l = false
	p.use_r = false
	p.twist = lerpf(0.55 * a, -0.50, b) * c
	p.lean = lerpf(-0.05 * a, 0.26, b) * c
	p.look = 0.0
	p.weight = move_toward(p.weight, 1.0, delta * 12.0)


static func _fists(hm: Human, p: PaddlePose, cover: float, t: float) -> void:
	var g := hm.global_transform
	p.use_l = true
	p.use_r = true
	var b := 0.012 * sin(t * 5.0)
	var l := Vector3(0.13, 1.40 + b, 0.40).lerp(Vector3(0.075, 1.56, 0.24), cover)
	var r := Vector3(-0.12, 1.36 - b, 0.27).lerp(Vector3(-0.075, 1.54, 0.23), cover)
	p.hand_l = g * l
	p.hand_r = g * r
	p.axis_l = g.basis * Vector3(-0.35, 0.55, -0.75)
	p.axis_r = g.basis * Vector3(0.35, 0.55, -0.75)
	p.fing_l = g.basis * Vector3(-0.35, 0.80, 0.42)
	p.fing_r = g.basis * Vector3(0.35, 0.80, 0.42)
	p.lean = 0.12 + 0.10 * cover
	p.twist = 0.20 * (1.0 - cover)
	p.look = 0.0


## Một người đang đánh (TavernCrowd gọi mỗi khung).
func step(c: HallCrowd.Clerk, delta: float) -> void:
	var cr := c.get_parent() as TavernCrowd
	var ch := _ch()
	var s: Dictionary = _s.get(c, {})
	if s.is_empty() or ch == null:
		c.state = "nghi"
		c.stay = 1.0
		return
	c.kind = "walker"
	s["t"] = float(s["t"]) + delta
	s["cd"] = float(s["cd"]) - delta
	s["gd"] = float(s["gd"]) - delta
	var to := (ch.global_position - c.global_position) * Vector3(1, 0, 1)
	var d := to.length()
	# Bị xô lùi.
	if c.has_meta("day"):
		var v: Vector3 = c.get_meta("day")
		var st := v * minf(1.0, delta * 12.0)
		if not cr.grid.is_point_solid(cr._cell(cr._lp(c.global_position + st))):
			c.global_position += st
		v -= st
		if v.length() < 0.02:
			c.remove_meta("day")
		else:
			c.set_meta("day", v)
	if float(s["busy"]) > 0.0:
		s["busy"] = float(s["busy"]) - delta
		cr._relax(c, delta)
		if s["ph"] == "vao":
			c.human.play(Human.A_IDLE, 0.4)
		return
	# Khách say đang tới gây sự: chưa đánh.
	if not on:
		cr._relax(c, delta)
		if not (s["way"] as Array).is_empty() or d > 1.05 and str(_drunk.get("ph", "")) == "toi":
			_walk(cr, c, s, ch.global_position, 1.15, delta)
		else:
			cr._face_to(c, to, delta, 6.0)
			c.human.play(Human.A_TALK, 0.35)
		return
	match str(s["ph"]):
		"vao":
			if (s["way"] as Array).is_empty():
				s["ph"] = "thu"
			else:
				cr._relax(c, delta)
				_walk(cr, c, s, ch.global_position, 1.9, delta)
		"dau":
			c.pose.weight = move_toward(c.pose.weight, 0.0, delta * 14.0)
			if float(s["t"]) > 0.42:
				s["ph"] = "thu"
				s["cd"] = maxf(float(s["cd"]), randf_range(0.3, 0.9))
				s["gd"] = 0.9 if randf() < 0.5 else 0.0
		"thu":
			_circle(cr, c, s, to, d, delta)
		"vung":
			# Kéo tay ra sau lấy đà: nhìn là biết sắp có đòn.
			cr._face_to(c, to, delta, 10.0)
			c.pose.weight = move_toward(c.pose.weight, 1.0, delta * 10.0)
			_fists(c.human, c.pose, 0.0, c.t)
			var k := smoothstep(0.0, 0.3, float(s["t"]))
			var g := c.human.global_transform
			c.pose.hand_r = g * Vector3(-0.12, 1.36, 0.27).lerp(Vector3(-0.42, 1.42, -0.10), k)
			c.pose.twist = 0.20 + 0.40 * k
			c.human.play(Human.A_IDLE, 0.2)
			if float(s["t"]) >= WIND:
				s["ph"] = "dam"
				s["t"] = 0.0
				s["done"] = false
				var m: Array = MOVES[1 if randf() < 0.6 else 2]
				s["m"] = m
				c.human.restart(m[0], 0.05, float(HITS[m[0]]) / float(m[2]))
		"dam":
			var m: Array = s["m"]
			if m == MOVES[2]:
				_heavy(c.pose, float(s["t"]), delta)
			else:
				c.pose.weight = move_toward(c.pose.weight, 0.0, delta * 18.0)
			if float(s["t"]) < float(m[2]):
				cr._face_to(c, to, delta, 5.0)
				if d > 0.80:
					_nudge(cr, c, to.normalized() * delta * 1.9)
			elif not bool(s["done"]):
				s["done"] = true
				if d < REACH + 0.05 and c.global_basis.z.dot(to.normalized()) > 0.5:
					_take(c)
					if not on:
						return
			if float(s["t"]) >= float(m[3]) + 0.12:
				s["ph"] = "thu"
				s["t"] = 0.0
				s["cd"] = randf_range(0.9, 1.7)
				if _turn == c:
					_turn = null


func _nudge(cr: TavernCrowd, c: Node3D, v: Vector3) -> void:
	if not cr.grid.is_point_solid(cr._cell(cr._lp(c.global_position + v))):
		c.global_position += v


## Chưa tới lượt: vòng quanh, giữ khoảng. Tới lượt: áp vào rồi vung tay.
func _circle(cr: TavernCrowd, c: HallCrowd.Clerk, s: Dictionary, to: Vector3, d: float, delta: float) -> void:
	c.pose.weight = move_toward(c.pose.weight, 1.0, delta * 7.0)
	_fists(c.human, c.pose, 1.0 if float(s["gd"]) > 0.0 else 0.0, c.t)
	var mine := _turn == c
	var ch := _ch()
	if mine and d < 1.12:
		s["ph"] = "vung"
		s["t"] = 0.0
		return
	var goal := ch.global_position
	if not mine:
		var i := foes.find(c)
		var a := atan2(-to.x, -to.z) + (0.55 if i % 2 == 0 else -0.55)
		goal += Vector3(sin(a), 0, cos(a)) * 1.75
		if d > 1.45 and d < 2.2:
			cr._face_to(c, to, delta, 8.0)
			c.human.play(Human.A_IDLE, 0.25)
			return
	_walk(cr, c, s, goal, 2.1 if mine or d > 2.6 else 1.2, delta, to)


func _walk(cr: TavernCrowd, c: HallCrowd.Clerk, s: Dictionary, goal: Vector3, spd: float, delta: float, face := Vector3.ZERO) -> void:
	s["wt"] = float(s["wt"]) - delta
	var fixed: bool = s["ph"] == "vao" and not (s["way"] as Array).is_empty()
	if not fixed and float(s["wt"]) <= 0.0:
		s["wt"] = 0.35
		s["way"] = []
		for p: Vector2 in cr.path(cr._lp(c.global_position), cr._lp(goal)):
			(s["way"] as Array).append(cr._gp(p))
	var way: Array = s["way"]
	if way.is_empty():
		c.human.play(Human.A_IDLE, 0.25)
		return
	var v := ((way[0] as Vector3) - c.global_position) * Vector3(1, 0, 1)
	if v.length() < 0.12:
		way.pop_front()
		return
	var step_ := v.normalized() * minf(spd * delta, v.length())
	c.global_position += step_
	var look := face if face != Vector3.ZERO else v
	cr._face_to(c, look, delta, 9.0)
	c.human.gait(Human.A_WALK, spd * (1.0 if c.global_basis.z.dot(v.normalized()) > -0.2 else -1.0), 0.2)


# ---------- Đồ trên bàn văng ----------

## Đồ rời trong tầm r quanh p văng theo hướng dir.
func scatter(p: Vector3, dir: Vector3, r: float) -> int:
	var l: Dictionary = L if on else inn.here
	if l.is_empty() or not l.has("loose"):
		return 0
	var n := 0
	for q: Dictionary in l["loose"]:
		var nd: Variant = q["n"]
		if not is_instance_valid(nd) or not (nd as Node3D).visible or n >= 5:
			continue
		var at := (nd as Node3D).global_position
		if _flat(at - p) > r or absf(at.y - p.y) > 1.6:
			continue
		if q.has("st") and (q["st"] as Dictionary)["user"] != null:
			continue       # đang có người cầm
		n += 1
		_fling(q, (dir.normalized() * randf_range(0.9, 2.2) + Vector3(randf_range(-0.7, 0.7), randf_range(1.4, 2.4), randf_range(-0.7, 0.7))))
	if n > 0:
		Sfx.play("wood_break", p, -2.0)
		Sfx.play("clink", p, -4.0)
	return n


const SHAPE := {"dia": [0.125, 0.03], "chai_hanh": [0.075, 0.19], "chai_cao": [0.045, 0.28], "binh_da": [0.072, 0.22], "khay": [0.17, 0.03]}


func _fling(q: Dictionary, v: Vector3) -> void:
	var src: MeshInstance3D = q["n"]
	var b := RigidBody3D.new()
	b.collision_layer = 0
	b.collision_mask = 1
	b.mass = 0.4
	b.angular_damp = 1.2
	b.linear_damp = 0.25
	var sz: Array = SHAPE.get(str(q["kind"]), [0.048, 0.118])
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = sz[0]
	cy.height = sz[1]
	cs.shape = cy
	cs.position.y = float(sz[1]) * 0.5
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = src.mesh
	mi.layers = src.layers
	b.add_child(mi)
	add_child(b)
	b.global_transform = Transform3D(src.global_basis.orthonormalized(), src.global_position + Vector3(0, 0.02, 0))
	b.linear_velocity = v
	b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
	src.visible = false
	if q.has("st"):
		(q["st"] as Dictionary)["lost"] = true
	_flung.append([b, q])


## Khay của người bưng đồ rơi.
func spill(l: Dictionary, cr: TavernCrowd) -> void:
	if cr.tray == null or not cr.tray.visible:
		return
	_fling({"n": cr.tray, "kind": "khay"}, Vector3(randf_range(-0.6, 0.6), 0.6, randf_range(-0.6, 0.6)))
	for m: MeshInstance3D in cr.tray_mugs:
		var b: Array = _flung.back()
		_fling({"n": m, "kind": "ca_bia", "khay": true}, Vector3(randf_range(-1.0, 1.0), 1.0, randf_range(-1.0, 1.0)))
		if b.is_empty():
			break
	inn.log_.append(["roi_khay", l["id"]])


## Yên rồi, không ai nhìn thì đồ được dọn lên bàn như cũ.
func _tidy(delta: float) -> void:
	if on or _flung.is_empty():
		return
	_clean_t -= delta
	if _clean_t > 0.0:
		return
	_clean_t = 0.5
	var cam := get_viewport().get_camera_3d()
	for q: Array in _flung.duplicate():
		var b: Node3D = q[0]
		var src: Variant = q[1]["n"]
		if not is_instance_valid(b) or not is_instance_valid(src):
			_flung.erase(q)
			continue
		if cam != null and (cam.is_position_in_frustum(b.global_position) or cam.is_position_in_frustum((src as Node3D).global_position)):
			continue
		(src as Node3D).visible = true
		if (q[1] as Dictionary).has("st"):
			(q[1]["st"] as Dictionary)["lost"] = false
		b.queue_free()
		_flung.erase(q)
