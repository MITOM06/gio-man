class_name TavernDice
extends Node3D
## AN4 (27/12): xúc xắc nói dối ở bàn trong quán (scripts/tavern.gd). Hai người, mỗi người năm con giấu dưới cốc.
## Luật một câu: hô xem CẢ HAI cốc có ít nhất mấy con của một mặt, người sau phải hô cao hơn hoặc lật cốc; lật mà đủ số thì người
## hô thắng, thiếu thì người lật thắng.
##   Con mở màn lăn bằng vật lý thật (thế giới riêng phóng to 10 lần cho con 1,6 cm không lọt bàn, hình thu lại đặt lên bàn).
##   Đối thủ chỉ nhìn xúc xắc của chính mình (think() chỉ nhận con của hắn và câu hô vừa rồi).
## Tiền cược theo quán, túi đối thủ mỗi ngày có hạn (Game.tavern.xx) nên không thành máy in tiền.

signal ended(win: bool, bet: int)

const BETS := [[5, 10, 20], [10, 25, 50], [25, 50, 100]]
const PURSE := 5                   # túi đối thủ mỗi ngày = chừng này lần cược cao nhất
const N := 5
const S := 10.0                    # tỉ lệ thế giới vật lý
const TOP := TavernKit.DICE_H
const REST_ME := Vector3(-0.17, 0, 0.30)      # cốc của mình trên bàn, so với người ngồi
const REST_FOE := Vector3(-0.17, 0, 0.30)

var inn: Tavern
var phase := ""                    # "" | ngoi | cuoc | mo | lac | ho | nghi | lat | xong | dung
var L := {}
var bet_i := 0
var bet := 0
var mine: Array = []
var his: Array = []
var bid: Array = []                # [số con, mặt, của mình?]
var want := [1, 2]
var my_turn := true
var result := {}
var quick := false                 # kịch bản thử: bỏ khoảng chờ
var _t := 0.0
var _k := 0.0
var _foe: HallCrowd.Clerk
var _think := 1.0
var _pose: PaddlePose
var _seat := Vector3.ZERO
var _front := Vector3.ZERO
var _mid := Vector3.ZERO
var _from := Vector3.ZERO
var _yaw := 0.0
var _hp := 0.0
var _cam: Camera3D
var _ui: Board
var _layer: CanvasLayer
var _hud_on := true
var _sim: Dictionary = {}
var _sets: Array = []               # các cú thả đã lăn xong: {rec, me, foe}
var _set := {}                     # cú đang chiếu
var _throw := {}                   # ai ném: {who, t, val}
var _rng := RandomNumberGenerator.new()
var _style := 0.0
var _said := ""
var _said_t := 0.0
var _solo := 0.0


func setup(t: Tavern) -> void:
	inn = t
	_rng.randomize()


func on() -> bool:
	return phase != ""


# ---------- Đồ trên bàn ----------

## Hai cốc da úp sẵn trên bàn khi dựng quán.
func furnish(l: Dictionary) -> void:
	var root: Node3D = (l["rooms"][0] as HouseKit.Rm).root
	var d := {}
	for who: String in ["me", "foe"]:
		d[who] = _prop(root, "coc_xx")
		var ds: Array = []
		for i in N:
			var q := _prop(root, "xuc_xac")
			q.visible = false
			ds.append(q)
		d["d_" + who] = ds
	var co: Array = []
	for i in 10:
		var q := _prop(root, "xu")
		q.visible = false
		co.append(q)
	d["coin"] = co
	l["dice"] = d
	for who: String in ["me", "foe"]:
		(d[who] as Node3D).transform = _cup_rest(who)


func _prop(root: Node3D, id: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = TavernKit.item(id)
	mi.layers = 1 | HouseKit.LAYER
	mi.visibility_range_end = 16.0
	if id != "coc_xx":
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## Khung của người ngồi (gốc ở chỗ ngồi, mặt nhìn +Z) trong hệ của căn nhà.
static func seat_xf(who: String) -> Transform3D:
	var sx := -1.0 if who == "me" else 1.0
	return Transform3D(Basis(Vector3.UP, PI * 0.5 * -sx), TavernKit.DICE + Vector3(sx * 0.46, 0, 0))


static func _cup_rest(who: String) -> Transform3D:
	return seat_xf(who) * Transform3D(Basis(), REST_ME + Vector3(0, TOP + 0.001, 0))


# ---------- Vào bàn, rời bàn ----------

func purse(l: Dictionary) -> int:
	var port := Tavern.port_of(l)
	var q: Array = (Tavern.ledger()["xx"] as Dictionary).get(port, [int(Game.day_count), 0])
	var lost := int(q[1]) if int(q[0]) == int(Game.day_count) else 0
	var b: Array = BETS[int(l["h"]["inn"])]
	return maxi(0, int(b[2]) * PURSE - lost)


func _pay(l: Dictionary, lost: int) -> void:
	var xx: Dictionary = Tavern.ledger()["xx"]
	var port := Tavern.port_of(l)
	var q: Array = xx.get(port, [int(Game.day_count), 0])
	if int(q[0]) != int(Game.day_count):
		q = [int(Game.day_count), 0]
	q[1] = int(q[1]) + lost
	xx[port] = q


func foe_of(l: Dictionary) -> HallCrowd.Clerk:
	var cr := inn.crowd(l)
	if cr == null:
		return null
	for c_v: Variant in cr.people:
		var c := c_v as HallCrowd.Clerk
		if is_instance_valid(c) and c.job == "xuc_xac" and c.state == "lam" and c.ko_t <= 0.0 and c.flee_t <= 0.0:
			return c
	return null


func options(l: Dictionary, p: Vector3) -> Array:
	var at := (l["xf"] as Transform3D) * TavernKit.DICE
	var d := Vector2(p.x - at.x, p.z - at.z).length()
	if d > 1.75:
		return []
	var c := foe_of(l)
	if c == null:
		return []
	return [[d - 0.6, 1.75, {"type": "act", "text": tr("[F] Ngồi chơi xúc xắc với %s") % tr(c.title), "call": sit.bind(l)}]]


func sit(l: Dictionary) -> bool:
	var ch: PlayerCharacter = inn.world.get("character")
	_foe = foe_of(l)
	if on() or _foe == null or ch == null or not ch.alive or inn.brawl.on:
		return false
	L = l
	var xf: Transform3D = l["xf"]
	_seat = xf * seat_xf("me").origin
	_front = xf * (TavernKit.DICE + Vector3(-1.10, 0, -0.58))
	_mid = xf * (TavernKit.DICE + Vector3(-0.52, 0, -0.56))
	_from = ch.global_position
	_yaw = xf.basis.get_euler().y + PI * 0.5
	_hp = ch.hp
	_k = 0.0
	ch.armed = false
	ch.aiming = false
	ch.crouching = false
	ch.human.set_weapon("none")
	_pose = PaddlePose.new()
	_pose.weight = 0.0
	ch.human.skeleton.add_child(_pose)
	_style = float(absi(hash(Tavern.port_of(l))) % 100) / 100.0
	bet_i = mini(bet_i, 2)
	_go("ngoi")
	return true


func leave() -> void:
	if not on() or phase == "dung":
		return
	if phase in ["mo", "lac", "ho", "nghi"]:
		_finish(false, "bo")      # đứng dậy giữa ván là mất tiền cược
	_go("dung")
	_drop_ui()


## Quán bị gỡ, nhân vật bị đưa đi chỗ khác: dọn sạch, không để kẹt máy quay.
func closing(l: Dictionary) -> void:
	if on() and L == l:
		_end()


func _end() -> void:
	_drop_ui()
	var ch: PlayerCharacter = inn.world.get("character")
	if is_instance_valid(_pose):
		_pose.queue_free()
	_pose = null
	if ch != null and is_instance_valid(ch):
		ch.human.position = Vector3.ZERO
		ch.human.play(Human.A_IDLE, 0.3)
	if L.has("dice"):
		for who: String in ["me", "foe"]:
			if is_instance_valid(L["dice"][who]):
				(L["dice"][who] as Node3D).transform = _cup_rest(who)
				for q: Node3D in L["dice"]["d_" + who]:
					q.visible = false
		for q_v: Variant in L["dice"]["coin"]:
			if is_instance_valid(q_v):
				(q_v as Node3D).visible = false
	phase = ""
	_foe = null
	L = {}


func _drop_ui() -> void:
	if _layer != null:
		_layer.queue_free()
		_layer = null
		_ui = null
	if _cam != null:
		var ch: PlayerCharacter = inn.world.get("character")
		if ch != null and is_instance_valid(ch):
			ch.camera.current = true
		_cam.queue_free()
		_cam = null
		(inn.world.get("hud") as CanvasLayer).visible = _hud_on
	_sim_free()


func _raise_ui() -> void:
	_sim_make()
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_ui = Board.new()
	_ui.game = self
	_layer.add_child(_ui)
	var hud := inn.world.get("hud") as CanvasLayer
	_hud_on = hud.visible
	hud.visible = false
	_cam = Camera3D.new()
	_cam.fov = 52.0
	_cam.near = 0.03
	add_child(_cam)
	_cam.global_transform = (get_viewport().get_camera_3d() as Camera3D).global_transform
	_cam.current = true


func _go(p: String) -> void:
	phase = p
	_t = 0.0


# ---------- Mỗi khung hình ----------

func _physics_process(_delta: float) -> void:
	# Nhân vật tự đặt lại dáng đứng mỗi bước vật lý: giữ tay chân nó bận.
	if on():
		var ch: PlayerCharacter = inn.world.get("character")
		if ch != null and is_instance_valid(ch):
			ch.set("_act_t", 0.25)
		_sim_step()


func _process(delta: float) -> void:
	if not on():
		return
	var ch: PlayerCharacter = inn.world.get("character")
	if ch == null or not ch.alive or not ch.active or ch.ship != null or ch.hp < _hp - 0.5 or not is_instance_valid(_foe) or _foe.flee_t > 0.0 or _foe.ko_t > 0.0 or _foe.dead:
		if phase in ["mo", "lac", "ho", "nghi"]:
			Game.add_gold(bet)       # có chuyện xảy ra trong quán, ván huỷ: trả lại tiền
		_end()
		return
	_hp = ch.hp
	_t += delta
	_said_t -= delta
	_hold(ch, delta)
	match phase:
		"ngoi":
			if _k >= 1.0:
				_raise_ui()
				_go("cuoc")
				_say(tr("Đặt bao nhiêu?") if purse(L) > 0 else tr("Hết sạch tiền rồi. Mai quay lại."))
		"mo":
			_open_roll(delta)
		"lac":
			if _t > _w(2.3):
				_go("ho")
				bid = []
				want = [1, 2]
				if not my_turn:
					_go("nghi")
					_think = _rng.randf_range(1.0, 1.7)
		"nghi":
			if _t > _w(_think):
				_foe_move()
		"lat":
			if _t > _w(3.4):
				_go("xong")
		"dung":
			if _k <= 0.0:
				_end()
				return
	_props(delta)
	_camera(delta)
	if _ui != null:
		_ui.queue_redraw()


func _w(s: float) -> float:
	return s * (0.05 if quick else 1.0)


## Ngồi vào ghế: bước tới cạnh bàn, lách vào giữa ghế và bàn rồi ngồi xuống. Thân va chạm vẫn đứng cạnh bàn.
func _hold(ch: PlayerCharacter, delta: float) -> void:
	_k = clampf(_k + delta / 2.3 * (-1.3 if phase == "dung" else 1.0), 0.0, 1.0)
	var k := _k
	ch.velocity = Vector3.ZERO
	var walk := clampf(k / 0.40, 0.0, 1.0)
	var a := clampf((k - 0.40) / 0.20, 0.0, 1.0)
	var b := clampf((k - 0.60) / 0.18, 0.0, 1.0)
	var side := (a + b) * 0.5
	if phase != "dung" or walk < 1.0:
		ch.global_position = Vector3(lerpf(_from.x, _front.x, walk), ch.global_position.y, lerpf(_from.z, _front.z, walk)) if phase != "dung" else ch.global_position
	var step := _front - _from
	var face := atan2(step.x, step.z) if walk < 1.0 and Vector2(step.x, step.z).length() > 0.25 else _yaw
	ch.yaw = lerp_angle(ch.yaw, face if phase != "dung" else _yaw, 1.0 - exp(-10.0 * delta))
	ch.human.rotation = Vector3(0, ch.yaw, 0)
	var at := ch.global_position.lerp(_mid, a) if b <= 0.0 else _mid.lerp(_seat, b)
	ch.human.position = (at - ch.global_position) * Vector3(1, 0, 1)
	if k > 0.76:
		ch.human.play(Human.A_SIT, 0.45)
	elif walk < 1.0 and phase != "dung" and Vector2(step.x, step.z).length() > 0.25 or side > 0.05 and side < 0.95:
		ch.human.play(Human.A_WALK, 0.2)
	else:
		ch.human.play(Human.A_IDLE, 0.3)
	_pose.weight = move_toward(_pose.weight, 1.0 if k >= 1.0 else 0.0, delta * 3.0)


# ---------- Diễn tiến ván ----------

func start(i: int) -> bool:
	if phase != "cuoc" and phase != "xong":
		return false
	var b := int(BETS[int(L["h"]["inn"])][i])
	if Game.gold < b or purse(L) < b:
		return false
	bet_i = i
	bet = b
	Game.add_gold(-b)
	Sfx.play("coin", _seat, -6.0)
	result = {}
	_throw = {"who": "me", "t": 0.0, "me": 0, "foe": 0, "out": false}
	mine = []
	his = []
	bid = []
	_go("mo")
	return true


## Mỗi bên thả một con: ai cao hơn hô trước, bằng nhau thì thả lại.
func _open_roll(delta: float) -> void:
	_throw["t"] = float(_throw["t"]) + delta
	var who := str(_throw["who"])
	if not bool(_throw["out"]):
		if float(_throw["t"]) > _w(0.75):
			if _set.is_empty():
				if _sets.is_empty():
					return          # còn lắc con xúc xắc trong tay
				_set = _sets.pop_front()
			_throw["out"] = true
			_throw["t"] = 0.0
			Sfx.play("ui", _seat, -10.0, 1.5)
		return
	if float(_throw["t"]) < _roll_time(who):
		return
	_throw[who] = int(_set[who])
	if who == "me":
		_throw.merge({"who": "foe", "t": 0.0, "out": false}, true)
		return
	if float(_throw["t"]) < _roll_time(who) + _w(1.1):
		return
	var tie := int(_throw["me"]) == int(_throw["foe"])
	_set = {}
	if tie:
		_throw = {"who": "me", "t": 0.0, "me": 0, "foe": 0, "out": false}
		_say(tr("Bằng nhau. Thả lại."))
		return
	my_turn = int(_throw["me"]) > int(_throw["foe"])
	_say(tr("Cậu hô trước.") if my_turn else tr("Ta hô trước."))
	_shake()


func _shake() -> void:
	mine = roll()
	his = roll()
	_place("me", mine)
	_place("foe", his)
	_go("lac")
	Sfx.play("reload", _seat, -12.0, 1.9)


func roll() -> Array:
	var out: Array = []
	for i in N:
		out.append(_rng.randi_range(1, 6))
	return out


static func higher(a: Array, b: Array) -> bool:
	return b.is_empty() or int(a[0]) > int(b[0]) or int(a[0]) == int(b[0]) and int(a[1]) > int(b[1])


func call_bid(n: int, f: int) -> bool:
	if phase != "ho" or not higher([n, f], bid) or n < 1 or n > N * 2 or f < 1 or f > 6:
		return false
	bid = [n, f, true]
	Sfx.play("ui", _seat, -10.0)
	_go("nghi")
	_think = _rng.randf_range(1.1, 2.3)
	return true


func open_cups() -> bool:
	if phase != "ho" or bid.is_empty():
		return false
	_reveal(true)
	return true


func _foe_move() -> void:
	var mv := think(his, bid, _style, _rng)
	if mv.is_empty():
		_say(tr("Nói dối! Lật ra!"))
		_reveal(false)
		return
	bid = [mv[0], mv[1], false]
	_say(tr("%d con %d.") % [mv[0], mv[1]])
	want = _next_bid(bid)
	_go("ho")


static func _next_bid(b: Array) -> Array:
	return [b[0], int(b[1]) + 1] if int(b[1]) < 6 else [mini(int(b[0]) + 1, N * 2), 1]


func _reveal(by_me: bool) -> void:
	var n := count(mine, int(bid[1])) + count(his, int(bid[1]))
	var honest := n >= int(bid[0])
	var bidder_me := bool(bid[2])
	result = {"n": n, "by_me": by_me}
	_finish(honest == bidder_me, "lat")
	_go("lat")
	Sfx.play("barrel", _seat, -4.0, 1.3)


static func count(d: Array, f: int) -> int:
	var n := 0
	for v: int in d:
		if v == f:
			n += 1
	return n


func _finish(win: bool, why: String) -> void:
	result["win"] = win
	result["why"] = why
	if win:
		Game.add_gold(bet * 2)
		_pay(L, bet)
	inn.log_.append(["xx", win, bet, why])
	Game.save_game()
	ended.emit(win, bet)


# ---------- Đối thủ nghĩ ----------

## Xác suất có ít nhất k con đúng mặt trong n con chưa biết.
static func chance(k: int, n: int) -> float:
	if k <= 0:
		return 1.0
	var p := 0.0
	for i in range(k, n + 1):
		var c := 1.0
		for j in i:
			c *= float(n - j) / float(j + 1)
		p += c * pow(1.0 / 6.0, i) * pow(5.0 / 6.0, n - i)
	return p


## Nước đi của đối thủ: [] = lật, [số, mặt] = hô. Chỉ dựa trên năm con của hắn và câu hô vừa rồi. style 0 thận trọng .. 1 liều.
static func think(own: Array, last: Array, style: float, rng: RandomNumberGenerator) -> Array:
	var cand: Array = []
	var lo := 1 if last.is_empty() else int(last[0])
	for n in range(lo, mini(lo + 2, N * 2) + 1):
		for f in range(1, 7):
			if higher([n, f], last):
				cand.append([n, f])
	var best: Array = []
	var bv := -1.0
	for c: Array in cand:
		var p := chance(int(c[0]) - count(own, c[1]), N)
		# Hô chắc thì an toàn, hô cao hơn chút thì ép được người kia; thỉnh thoảng nói bừa.
		var v := p + (0.55 - 0.25 * p) * (1.0 - p) * (0.5 + 0.35 * style) + rng.randf_range(-0.05, 0.05) * (0.6 + style)
		if last.is_empty():
			v -= 0.10 * absf(p - 0.62)
		if v > bv:
			bv = v
			best = c
	if last.is_empty():
		return best
	# Người hô thường có sẵn con mặt đó: cho họ thêm chút tin cậy.
	var need := int(last[0]) - count(own, last[1])
	var truth := 0.55 * chance(need, N) + 0.45 * chance(need - 1, N - 1)
	if need > N:
		truth = 0.0
	if 1.0 - truth > bv * (0.92 + 0.12 * style) + rng.randf_range(-0.04, 0.04) or best.is_empty():
		return []
	return best


# ---------- Xúc xắc lăn thật ----------

## Con xúc xắc 1,6 cm rơi ở 60 nhịp vật lý một giây thì rung mãi không đứng yên. Nên cú thả được lăn trước, chậm 1/SLOW lần (trọng
## lực giảm theo bình phương), ghi lại từng nhịp, tới lúc thả thì chiếu lại đúng tốc độ thật. Kết quả do vật lý, không ai chọn.
const SLOW := 0.35
const READY := 2                   # số cú thả lăn sẵn

func _sim_make() -> void:
	var vp := SubViewport.new()
	vp.world_3d = World3D.new()
	vp.size = Vector2i(2, 2)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	_sim = {"vp": vp, "rec": {}, "n": 0}
	var body := StaticBody3D.new()
	var mt := PhysicsMaterial.new()
	mt.friction = 0.5
	mt.bounce = 0.32
	body.physics_material_override = mt
	vp.add_child(body)
	# Mặt bàn, gờ quanh bàn, hai cốc, chân nến, ca bia: đúng chỗ trên bàn thật.
	for q: Array in [[Vector3(9, 1, 9), Vector3(0, -0.5, 0)], [Vector3(1, 6, 9), Vector3(4.28, 2.5, 0)], [Vector3(1, 6, 9), Vector3(-4.28, 2.5, 0)], [Vector3(9, 6, 1), Vector3(0, 2.5, 4.28)], [Vector3(9, 6, 1), Vector3(0, 2.5, -4.28)],
			[Vector3(1.2, 1.3, 1.2), _flat(_cup_rest("me")) + Vector3(0, 0.6, 0)], [Vector3(1.2, 1.3, 1.2), _flat(_cup_rest("foe")) + Vector3(0, 0.6, 0)], [Vector3(1.4, 3.0, 1.4), Vector3(-0.5, 1.5, -3.1)], [Vector3(1.2, 1.4, 1.2), Vector3(2.2, 0.7, 3.1)]]:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = q[0]
		cs.shape = bx
		cs.position = q[1]
		body.add_child(cs)
	PhysicsServer3D.area_set_param(vp.world_3d.space, PhysicsServer3D.AREA_PARAM_GRAVITY, 9.8 * S * SLOW * SLOW)
	for who: String in ["me", "foe"]:
		var b := RigidBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3.ONE * TavernKit.DIE * S
		cs.shape = bx
		b.add_child(cs)
		b.mass = 0.05
		b.can_sleep = false
		b.angular_damp = 0.4
		b.physics_material_override = mt
		b.continuous_cd = true
		vp.add_child(b)
		_sim[who] = b
	_sim_throw()


## Vị trí trên bàn (hệ nhà) sang thế giới vật lý.
static func _flat(t: Transform3D) -> Vector3:
	return (t.origin - TavernKit.DICE) * Vector3(S, 0, S)


## Ném cả hai con, mỗi con từ phía người ném.
func _sim_throw() -> void:
	_sim["rec"] = {"me": [], "foe": []}
	_sim["n"] = 0
	for who: String in ["me", "foe"]:
		var b: RigidBody3D = _sim[who]
		var sx := -1.0 if who == "me" else 1.0
		b.global_transform = Transform3D(Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU), Vector3(sx * 2.2, 1.5, -sx * 0.9 + _rng.randf_range(-0.3, 0.3)))
		b.linear_velocity = Vector3(-sx * _rng.randf_range(7.0, 12.0), -2.0, _rng.randf_range(-4.0, 4.0)) * SLOW
		b.angular_velocity = Vector3(_rng.randf_range(-24, 24), _rng.randf_range(-24, 24), _rng.randf_range(-24, 24)) * SLOW


## Mỗi nhịp vật lý: ghi chỗ của hai con; cả hai đứng yên thì cất cú thả này, lăn cú kế.
func _sim_step() -> void:
	if _sim.is_empty() or _sets.size() >= READY:
		return
	var rec: Dictionary = _sim["rec"]
	var still := true
	for who: String in ["me", "foe"]:
		var b: RigidBody3D = _sim[who]
		var q: Array = rec[who]
		q.append(Transform3D(b.global_basis.orthonormalized(), b.global_position))
		if q.size() < 40:
			still = false
			continue
		var old: Transform3D = q[q.size() - 16]
		if old.origin.distance_to(b.global_position) > 0.012 or old.basis.get_rotation_quaternion().angle_to(b.global_basis.get_rotation_quaternion()) > 0.03:
			still = false
	_sim["n"] = int(_sim["n"]) + 1
	if not still and int(_sim["n"]) < 900:
		return
	var a: Transform3D = (rec["me"] as Array).back()
	var c: Transform3D = (rec["foe"] as Array).back()
	# Con dựng nghiêng vào gờ, hai con chồng nhau: ném lại, như ngoài đời.
	var fine := still and absf(a.origin.x) < 3.8 and absf(c.origin.x) < 3.8 and absf(a.origin.z) < 3.8 and absf(c.origin.z) < 3.8
	for t: Transform3D in [a, c]:
		fine = fine and (t.basis * TavernKit.die_up(TavernKit.die_face(t.basis))).y > 0.985 and absf(t.origin.y - TavernKit.DIE * S * 0.5) < 0.03
	if fine:
		_sets.append({"rec": rec, "me": TavernKit.die_face(a.basis), "foe": TavernKit.die_face(c.basis)})
	_sim_throw()


## Chỗ của con xúc xắc `t` giây sau khi rời tay (hệ nhà).
func _die_at(who: String, t: float) -> Transform3D:
	var q: Array = _set["rec"][who]
	var k := clampf(t * 60.0 / SLOW, 0.0, q.size() - 1.0)
	var i := mini(int(k), q.size() - 1)
	var x: Transform3D = (q[i] as Transform3D).interpolate_with(q[mini(i + 1, q.size() - 1)], k - i)
	return Transform3D(x.basis, TavernKit.DICE + Vector3(0, TOP, 0) + x.origin / S)


func _roll_time(who: String) -> float:
	return (_set["rec"][who] as Array).size() * SLOW / 60.0


func _sim_free() -> void:
	if not _sim.is_empty():
		(_sim["vp"] as Node).queue_free()
	_sim = {}
	_sets = []
	_set = {}


# ---------- Đặt đồ, dáng tay ----------

## Năm con nằm gọn trong miệng cốc: một con giữa, bốn con quanh, xoay lệch ngẫu nhiên.
func _place(who: String, vals: Array) -> void:
	var base := _cup_rest(who).origin
	var ds: Array = L["dice"]["d_" + who]
	var a0 := _rng.randf() * TAU
	for i in N:
		var off := Vector3.ZERO if i == 0 else Vector3(cos(a0 + i * TAU / 4.0), 0, sin(a0 + i * TAU / 4.0)) * 0.0235
		var q := Quaternion(TavernKit.die_up(vals[i]), Vector3.UP) if TavernKit.die_up(vals[i]) != Vector3.DOWN else Quaternion(Vector3.RIGHT, PI)
		(ds[i] as Node3D).transform = Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.25, 0.25) + a0) * Basis(q), base + off + Vector3(0, TavernKit.DIE * 0.5, 0))


func _props(_delta: float) -> void:
	var ch: PlayerCharacter = inn.world.get("character")
	var d: Dictionary = L["dice"]
	var root := (L["xf"] as Transform3D)
	for who: String in ["me", "foe"]:
		var hm: Human = ch.human if who == "me" else _foe.human
		var ps: PaddlePose = _pose if who == "me" else _foe.pose
		var fr := seat_xf(who)
		var cup := _cup_pose(who)
		var cx := root * (fr * cup)
		(d[who] as Node3D).global_transform = cx
		_hand(hm, ps, cx, who)
		for q: Node3D in d["d_" + who]:
			q.visible = phase in ["ho", "nghi", "lat", "xong"] and not mine.is_empty() or phase == "lac" and _t > 1.75
	var coins: Array = d["coin"]
	var show := phase in ["mo", "lac", "ho", "nghi", "lat"]
	for i in coins.size():
		var c: Node3D = coins[i]
		c.visible = show
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := TavernKit.DICE + Vector3(side * 0.028, TOP + 0.0023 * (i / 2), 0.17 + 0.004 * sin(i * 2.1))
		if phase == "lat" and result.has("win"):
			var k := smoothstep(2.2, 3.0, _t)
			at = at.lerp(TavernKit.DICE + Vector3(-0.27 if result["win"] else 0.27, TOP + 0.0023 * (i / 2), 0.20 + 0.012 * (i % 2)), k)
		c.transform = Transform3D(Basis(Vector3.UP, i * 0.7), at)
	# Con mở màn: chiếu lại cú lăn.
	if phase == "mo":
		for who: String in ["me", "foe"]:
			var m: Node3D = d["d_" + who][0]
			var going: bool = bool(_throw["out"]) and str(_throw["who"]) == who
			m.visible = not _set.is_empty() and (int(_throw[who]) > 0 or going)
			if m.visible:
				m.transform = _die_at(who, float(_throw["t"]) if going else 99.0)


## Cốc của `who` lúc này, trong khung người ngồi.
func _cup_pose(who: String) -> Transform3D:
	var rest := Transform3D(Basis(), REST_ME + Vector3(0, TOP + 0.001, 0))
	match phase:
		"lac":
			return _shake_pose(_t if who == "me" else _t - 0.12)
		"lat", "xong":
			var k := smoothstep(0.15 if who == "me" else 0.4, 0.75 if who == "me" else 1.0, _t) if phase == "lat" else 1.0
			return Transform3D(Basis(Vector3.RIGHT, 0.0), rest.origin + Vector3(0.02 * k, 0.16 * sin(k * PI * 0.5) * (1.0 - smoothstep(0.75, 1.0, k)), 0).lerp(Vector3(-0.13, 0.0, -0.10), smoothstep(0.55, 1.0, k)))
		"ho", "nghi":
			if who == "me" and _t < 1.4 and phase == "ho" and bid.is_empty() or who == "me" and _ui != null and _ui.peek > 0.0:
				# Hé mép cốc xem con của mình.
				var h := maxf(smoothstep(0.1, 0.5, _t) * (1.0 - smoothstep(1.0, 1.4, _t)) if bid.is_empty() and phase == "ho" else 0.0, _ui.peek if _ui != null else 0.0)
				var a := 0.62 * h
				return Transform3D(Basis(Vector3.RIGHT, a), rest.origin + Vector3(0, 0.046 * sin(a), 0.046 * (1.0 - cos(a))))
	return rest


## Nhấc cốc (ngửa miệng lên), lắc, úp mạnh xuống bàn.
func _shake_pose(t: float) -> Transform3D:
	var up := smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(1.55, 1.75, t))
	var flip := smoothstep(0.10, 0.40, t) * (1.0 - smoothstep(1.45, 1.70, t))
	var sh := smoothstep(0.35, 0.5, t) * (1.0 - smoothstep(1.35, 1.5, t))
	var at := (REST_ME + Vector3(0, TOP + 0.001, 0)).lerp(Vector3(-0.17, TOP + 0.30, 0.26), up)
	at += Vector3(0.012 * sin(t * 31.0), 0.035 * sin(t * 27.0), 0.018 * cos(t * 29.0)) * sh
	var b := Basis(Vector3.RIGHT, -PI * 0.86 * flip + 0.12 * sin(t * 27.0) * sh)
	return Transform3D(b, at + b * Vector3(0, 0.054, 0) * -1.0 + Vector3(0, 0.054, 0))


func _hand(hm: Human, p: PaddlePose, cup: Transform3D, who: String) -> void:
	var g := hm.global_transform
	p.use_r = true
	p.use_l = true
	var mid := cup * Vector3(0, 0.062, 0)
	var loc := g.affine_inverse() * mid
	p.lean = 0.16 + clampf(loc.z - 0.30, -0.1, 0.2) * 0.5
	p.twist = 0.0
	p.look = 0.0
	# Tay phải ôm cốc từ bên phải; tay trái đặt hờ trên mép bàn.
	var away := g.basis * Vector3(-1, 0, 0)
	p.hand_r = mid + away * 0.050
	p.axis_r = cup.basis.y
	p.fing_r = g.basis * Vector3(0.45, 0, 0.9)
	p.hand_l = g * Vector3(0.20, TOP / hm.scale.y + 0.028, 0.24)
	p.axis_l = g.basis * Vector3(-0.75, 0.25, 0.5)
	p.fing_l = g.basis * Vector3(-0.45, -0.08, 0.9)
	if phase == "mo" and _throw.get("who", "") == who and not bool(_throw.get("out", false)):
		# Nắm con xúc xắc, lắc cổ tay rồi thả ra giữa bàn.
		var k := clampf(float(_throw["t"]) / maxf(_w(0.75), 0.01), 0.0, 1.0)
		p.hand_l = g * Vector3(0.12 + 0.02 * sin(k * 25.0), TOP / hm.scale.y + 0.10 + 0.05 * sin(k * PI) + 0.012 * sin(k * 31.0), 0.24 + 0.12 * k)
		p.axis_l = g.basis * Vector3(-0.9, 0.3, 0.2)
		p.fing_l = g.basis * Vector3(-0.15, 0.1, 0.95)


## Đối thủ khi không ai chơi: úp cốc ngồi chờ, thỉnh thoảng lắc chơi một mình. Trả trọng số dáng.
func foe_step(c: HallCrowd.Clerk, delta: float) -> float:
	c.human.play(Human.A_SIT, 0.5)
	if on() and _foe == c:
		if _said_t > 0.0 and phase in ["cuoc", "xong", "ho"]:
			c.human.play("Sitting_Talking", 0.4)
		return 1.0
	var l: Dictionary = (c.get_parent() as TavernCrowd).home
	if not l.has("dice"):
		return 0.0
	_solo = fposmod(_solo + delta, 13.0)
	var cup := seat_xf("foe") * (_shake_pose(_solo) if _solo < 2.0 else Transform3D(Basis(), REST_FOE + Vector3(0, TOP + 0.001, 0)))
	var cx := (l["xf"] as Transform3D) * cup
	(l["dice"]["foe"] as Node3D).global_transform = cx
	_hand(c.human, c.pose, cx, "")
	return 1.0


func _camera(delta: float) -> void:
	if _cam == null:
		return
	var xf: Transform3D = L["xf"]
	var c := TavernKit.DICE
	var eye := c + Vector3(-0.86, 1.52, 0.52)
	var at := c + Vector3(0.22, 0.92, -0.02)
	var fov := 50.0
	match phase:
		"mo", "lat":
			eye = c + Vector3(-0.44, 1.42, 0.36)
			at = c + Vector3(0.02, TOP + 0.02, 0.02)
			fov = 46.0
		"lac":
			eye = c + Vector3(-0.72, 1.46, 0.50)
			at = c + Vector3(0.12, 0.88, 0.02)
		"xong":
			eye = c + Vector3(-0.52, 1.42, 0.42)
			at = c + Vector3(0.06, 0.80, 0.02)
	if _ui != null and _ui.peek > 0.0 and phase in ["ho", "nghi"]:
		eye = eye.lerp(c + Vector3(-0.42, 1.12, 0.26), _ui.peek * 0.6)
		at = at.lerp(_cup_rest("me").origin, _ui.peek * 0.8)
	var want := Transform3D(Basis.looking_at(xf.basis * (at - eye), Vector3.UP), xf * eye)
	var k := 1.0 - exp(-4.5 * delta)
	_cam.global_transform = Transform3D(Basis(_cam.global_basis.get_rotation_quaternion().slerp(want.basis.get_rotation_quaternion(), k)), _cam.global_position.lerp(want.origin, k))
	_cam.fov = lerpf(_cam.fov, fov, k)


func _say(t: String) -> void:
	_said = t
	_said_t = 3.4


# ---------- Phím ----------

func key(event: InputEvent) -> bool:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		return true
	if not event is InputEventKey:
		return false
	if not event.is_pressed() or phase in ["ngoi", "dung"]:
		return true
	if event.is_action("pause") or event.is_action("interact") and phase in ["cuoc", "xong"] and _stuck():
		leave()
		return true
	match phase:
		"cuoc", "xong":
			if event.is_action("move_left"):
				bet_i = maxi(0, bet_i - 1)
			elif event.is_action("move_right"):
				bet_i = mini(2, bet_i + 1)
			elif event.is_action("interact") and not event.is_echo():
				start(bet_i)
			elif event.is_action("plant"):
				leave()
		"ho":
			if event.is_action("move_fwd"):
				want[0] = mini(N * 2, int(want[0]) + 1)
			elif event.is_action("move_back"):
				want[0] = maxi(1, int(want[0]) - 1)
			elif event.is_action("move_left"):
				want[1] = wrapi(int(want[1]) - 1, 1, 7)
			elif event.is_action("move_right"):
				want[1] = wrapi(int(want[1]) + 1, 1, 7)
			elif event.is_action("interact") and not event.is_echo():
				call_bid(want[0], want[1])
			elif event.is_action("plant") and not event.is_echo():
				open_cups()
	return true


## Hết tiền hoặc đối thủ hết tiền: F chỉ còn là đứng dậy.
func _stuck() -> bool:
	var b := int(BETS[int(L["h"]["inn"])][0])
	return Game.gold < b or purse(L) < b


# ---------- Hình trên màn hình ----------

class Board extends Control:
	var game: TavernDice
	var peek := 0.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		var hold := game.phase in ["ho", "nghi"] and Input.is_action_pressed("jump")
		peek = move_toward(peek, 1.0 if hold else 0.0, delta * 4.0)

	func _text(at: Vector2, t: String, size_: int, col: Color, role := "body") -> void:
		var f := UIStyle.font(role)
		draw_string_outline(f, at - Vector2(500, 0), t, HORIZONTAL_ALIGNMENT_CENTER, 1000.0, size_, 7, Color(0, 0, 0, 0.75))
		draw_string(f, at - Vector2(500, 0), t, HORIZONTAL_ALIGNMENT_CENTER, 1000.0, size_, col)

	func _die(at: Vector2, v: int, s: float, hot := false) -> void:
		var r := Rect2(at - Vector2(s, s) * 0.5, Vector2(s, s))
		draw_rect(r.grow(2.0), Color(0, 0, 0, 0.5))
		draw_rect(r, UIStyle.BRASS if hot else UIStyle.BONE)
		for q: Vector2 in TavernKit.pips(v):
			draw_circle(at + q * s * 0.27, s * 0.085, Color(0.08, 0.06, 0.05))

	## Hàng phím: [[phím, chữ]...] canh giữa.
	func _keys(y: float, list: Array) -> void:
		var f := UIStyle.font("body")
		var w := 0.0
		for q: Array in list:
			w += UIStyle.key_width(q[0]) + 8.0 + f.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 26.0
		var x := size.x * 0.5 - w * 0.5 + 13.0
		for q: Array in list:
			x += UIStyle.draw_key(self, Vector2(x, y), q[0]) + 8.0
			draw_string_outline(f, Vector2(x, y + 6.0), q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(0, 0, 0, 0.75))
			draw_string(f, Vector2(x, y + 6.0), q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UIStyle.BONE)
			x += f.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 26.0

	func _draw() -> void:
		var g := game
		var cx := size.x * 0.5
		var y := size.y - 60.0
		if g._said_t > 0.0 and g._said != "":
			_text(Vector2(cx, size.y * 0.20), "\"%s\"" % g._said, 26, UIStyle.BONE, "title")
		match g.phase:
			"cuoc", "xong":
				if g.phase == "xong":
					_verdict(cx, size.y * 0.30)
				var left := g.purse(g.L)
				if g._stuck():
					_keys(y, [["F", tr("Đứng dậy")]])
					_text(Vector2(cx, y - 44.0), tr("Hắn hết tiền rồi") if Game.gold >= int(BETS[int(g.L["h"]["inn"])][0]) else tr("Bạn không đủ vàng"), 19, UIStyle.MUTED)
					return
				for i in 3:
					var b := int(BETS[int(g.L["h"]["inn"])][i])
					var ok := Game.gold >= b and left >= b
					var at := Vector2(cx + (i - 1) * 96.0, y - 66.0)
					UIStyle.draw_coin(self, at + Vector2(-22, -6), 8.0)
					_num(at + Vector2(-8, 1), str(b), 24 if i == g.bet_i else 19, (UIStyle.BRASS if i == g.bet_i else UIStyle.BONE) if ok else UIStyle.MUTED)
					if i == g.bet_i:
						draw_line(at + Vector2(-32, 12), at + Vector2(34, 12), UIStyle.BRASS, 2.0)
				if g.phase == "cuoc":
					_text(Vector2(cx, y - 112.0), tr("Mỗi người năm con giấu dưới cốc. Hô xem cả hai cốc có ít nhất mấy con của một mặt; người sau hô cao hơn, hoặc lật."), 18, UIStyle.BONE)
				_keys(y, [["A D", tr("tiền cược")], ["F", tr("chơi")], ["G", tr("đứng dậy")]])
				_num(Vector2(cx + 210.0, y - 65.0), tr("hắn còn %d · bạn có %d") % [left, Game.gold], 16, UIStyle.MUTED)
			"mo":
				_text(Vector2(cx, y), tr("Ai thả cao hơn thì hô trước"), 19, UIStyle.BONE)
			"ho", "nghi":
				_mine(cx, y - 66.0)
				if not g.bid.is_empty():
					_bid(Vector2(cx, size.y * 0.27), g.bid, tr("Bạn hô") if g.bid[2] else tr("Hắn hô"), UIStyle.BONE)
				if g.phase == "ho":
					var ok := TavernDice.higher(g.want, g.bid)
					_bid(Vector2(cx, y - 128.0), g.want, "", UIStyle.BRASS if ok else UIStyle.MUTED)
					var ks: Array = [["W S", tr("số con")], ["A D", tr("mặt")], ["F", tr("hô") if ok else tr("phải cao hơn")]]
					if not g.bid.is_empty():
						ks.append(["G", tr("lật cốc")])
					_keys(y, ks)
			"lat":
				_mine(cx, y - 40.0)
				if g._t > 1.2:
					_verdict(cx, size.y * 0.24)

	func _num(at: Vector2, t: String, s: int, col: Color) -> void:
		var f := UIStyle.font("body")
		draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 6, Color(0, 0, 0, 0.75))
		draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)

	func _mine(cx: float, y: float) -> void:
		var d := game.mine.duplicate()
		d.sort()
		for i in d.size():
			_die(Vector2(cx + (i - 2) * 42.0, y), d[i], 32.0, not game.bid.is_empty() and d[i] == int(game.bid[1]))

	func _bid(at: Vector2, b: Array, who: String, col: Color) -> void:
		var f := UIStyle.font("title")
		var t := (who + "  " if who != "" else "") + "%d ×" % int(b[0])
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		var x := at.x - (w + 46.0) * 0.5
		draw_string_outline(f, Vector2(x, at.y + 10.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 8, Color(0, 0, 0, 0.75))
		draw_string(f, Vector2(x, at.y + 10.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, col)
		_die(Vector2(x + w + 28.0, at.y), int(b[1]), 34.0)

	func _verdict(cx: float, y: float) -> void:
		var r := game.result
		if not r.has("win"):
			return
		if r["why"] == "lat":
			_text(Vector2(cx, y), tr("Có %d con %d, câu hô là %d.") % [r["n"], game.bid[1], game.bid[0]], 21, UIStyle.BONE)
		_text(Vector2(cx, y + 38.0), (tr("Bạn thắng %d vàng") if r["win"] else tr("Bạn mất %d vàng")) % game.bet, 28, UIStyle.GREEN if r["win"] else UIStyle.RED, "title")
