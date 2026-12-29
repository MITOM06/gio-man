class_name CrewOrders
extends Node
## Hô lệnh cho anh em trên bờ (con của Landing). Bấm Y mở bánh xe (scripts/order_wheel.gd): rê chuột chọn rồi bấm chuột
## trái, giữ Y rồi thả, hoặc bấm thẳng phím số. Lệnh cần chỗ (tấn công, phục kích; đứng lại / chia ra khi bấm chuột phải)
## thì nhìn vào người, tháp hay mặt đất rồi bấm chuột trái để chốt.
## Ở đây quyết người đi theo đi đâu / đánh ai / địch thấy họ từ bao xa; bước đi do Landing.follow lo.

const KEY := KEY_Y
const AREA_R := 9.0           # địch trong vòng này quanh điểm chỉ định thì đánh
const FORT_R := 17.0          # chỉ vào tháp pháo: cả sân quanh chân tháp
const AIM_MAX := 60.0         # chỉ định xa nhất (tính từ thuyền trưởng)
const SHOW := 8.0             # bánh xe tự đóng sau chừng này giây
const HOLD_T := 0.28          # giữ Y lâu hơn chừng này rồi thả thì phát lệnh đang chỉ
const TIP_T := 7.0            # gợi ý phím Y lúc vừa lên bờ
const CREEP := 1.9            # đi rón rén (m/s)
const POUNCE_R := 6.5         # địch tới gần người đang nấp chừng này thì cả nhóm bật dậy
const STRIKE_R := 16.0        # đã xông ra thì đánh kẻ trong vòng này quanh chỗ phục kích
const RINGS := {"attack": 4.5, "ambush": 7.0, "hold": 1.8, "spread": 9.0}
const LIST := [
	["follow", "Đi theo", "Theo sau tôi!", "order_follow", "Nối đuôi sau lưng bạn, bạn cúi thì họ cũng khom."],
	["hold", "Đứng lại", "Đứng yên tại chỗ!", "order_hold", "Dừng ngay, chỉ đánh kẻ áp sát.\nChuột phải: chỉ chỗ đứng."],
	["spread", "Chia ra\ngiữ các ngả", "Chia ra! Giữ lấy các ngả!", "order_spread", "Từng nhóm nhỏ, mỗi nhóm giữ một hướng.\nChuột phải: chỉ chỗ."],
	["attack", "Tấn công\nmục tiêu", "Đánh chỗ kia!", "order_attack", "Nhìn vào một tên lính, một cái tháp hay một chỗ rồi chốt."],
	["ambush", "Rón rén\nphục kích", "Rón rén thôi! Nấp hai bên, chờ lệnh tôi!", "order_ambush", "Khom người tới chỗ bạn chỉ, nấp im chờ địch tới."],
	["guard", "Bảo vệ\ntôi", "Bảo vệ thuyền trưởng!", "order_guard", "Vây quanh bạn, không đuổi theo địch."],
	["boat", "Rút về\nxuồng", "Rút về xuồng!", "order_boat", "Lui về chỗ để xuồng rồi chờ bạn."],
	["scatter", "Bỏ chạy", "Tản ra, chạy đi!", "order_scatter", "Thôi đánh, mỗi người chạy một ngả."],
]
## Câu hô khác tuỳ lúc: [câu, giọng].
const SAY := {
	"strike": ["Xông lên!", "order_strike"],
	"target": ["Hạ tên kia cho tôi!", "order_target"],
	"ship": ["Rút về tàu!", "order_ship"],
}
const DOING := {
	"follow": "Đi theo bạn", "hold": "Đứng giữ chỗ", "spread": "Chia nhóm giữ các ngả", "attack": "Đánh chỗ đã chỉ",
	"ambush": "Đang nấp chờ địch", "guard": "Vây quanh bảo vệ bạn", "boat": "Rút lui", "scatter": "Tản ra bỏ chạy",
}

var world: Node
var land: Landing
var order := "follow"
var point := Vector3.ZERO     # chỗ chỉ định (tấn công, phục kích, đứng lại, chia ra)
var target: Fighter = null    # tên lính bị chỉ mặt (lệnh tấn công)
var area_r := AREA_R
var phase := ""               # phục kích: "creep" đang tới chỗ nấp / nằm chờ, "strike" đang xông ra
var aiming := false
var aim_ok := false

var _aim_for := "attack"
var _aim_foe: Fighter = null
var _aim_r := AREA_R
var _wheel: OrderWheel = null
var _panel: PanelContainer    # dòng chữ lúc đang ngắm
var _box: VBoxContainer
var _left := 0.0
var _held := -1.0             # giữ phím Y được bao lâu (-1: không giữ)
var _mark: Node3D             # vòng đánh dấu trên đất / mũi nhọn trên đầu mục tiêu
var _mark_at := Vector3.INF
var _mark_ok := true
var _mark_r := 0.0
var _tip: Control = null
var _tip_t := 0.0
var _tick := 0.0
var _reload_was := 0.0
var _quiet := 0.0
var _back_t := 0.0
var _rest_at := Vector3.INF   # chỗ thuyền trưởng đang đứng yên
var _rest_t := 0.0
var _rest_id := 0


func reset() -> void:
	order = "follow"
	phase = ""
	target = null
	close()
	_drop_mark()
	_drop_tip()


func _can() -> bool:
	if not land.ashore or land.state != "" or world.mode != world.Mode.FOOT or world.hud.modal != "" \
			or get_tree().paused or bool(world.get("_dead")) or world.character.ship != null:
		return false
	return not _men().is_empty()


func is_open() -> bool:
	return _wheel != null or aiming


# ---------- Gợi ý phím ----------

## Vừa lên bờ có anh em đi cùng: gợi ý ngắn phím ra lệnh, tự tắt.
func tip() -> void:
	_drop_tip()
	land._ensure_ui()
	_tip = Control.new()
	_tip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_t = TIP_T
	var text := tr("Ra lệnh cho anh em")
	_tip.draw.connect(func() -> void:
		var f := UIStyle.font("medium")
		var kw := UIStyle.key_width("Y", 18)
		var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var w := kw + 10.0 + tw + 32.0
		var at := Vector2((_tip.size.x - w) * 0.5, _tip.size.y * 0.70)
		_tip.draw_style_box(UIStyle.box(UIStyle.INK_SOFT, UIStyle.LINE, 1, 0.0, 5), Rect2(at, Vector2(w, 44)))
		UIStyle.draw_key(_tip, at + Vector2(16, 8), "Y", 18)
		_tip.draw_string(f, at + Vector2(16 + kw + 10, 29), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UIStyle.BONE))
	land._ui.add_child(_tip)


func _drop_tip() -> void:
	if _tip != null and is_instance_valid(_tip):
		_tip.queue_free()
	_tip = null
	_tip_t = 0.0


# ---------- Bánh xe ----------

func open() -> void:
	if not _can():
		return
	close()
	_drop_tip()
	land._ensure_ui()
	_wheel = OrderWheel.new()
	_wheel.now = order
	_wheel.status = _status()
	for row: Array in LIST:
		var r := [row[0], tr(str(row[1])), tr(str(row[4]))]
		if str(row[0]) == "ambush" and order == "ambush" and phase == "creep":
			r = ["strike", tr("Xông lên!"), tr("Cả nhóm bật dậy đánh ngay.")]
		elif str(row[0]) == "boat" and land.boats.is_empty():
			r = ["boat", tr("Rút về\ntàu"), tr("Bơi về tàu, leo thang mạn lên boong.")]
		_wheel.rows.append(r)
	land._ui.add_child(_wheel)
	_left = SHOW


## Lệnh đang có, viết cho người đọc.
func _status() -> String:
	var men := _men()
	if order == "attack" and is_instance_valid(target):
		return tr("Đánh %s") % tr(target.display_name)
	if order == "ambush":
		var hid := men.filter(func(f: Fighter) -> bool: return f.has_meta("hid")).size()
		return tr("Đang xông ra đánh") if phase == "strike" else tr("Phục kích: %d/%d người đã nấp") % [hid, men.size()]
	return tr(str(DOING[order]))


## Khung chữ lúc đang ngắm chỗ.
func _fill() -> void:
	if _panel == null:
		land._ensure_ui()
		_panel = PanelContainer.new()
		_panel.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.INK_SOFT, UIStyle.LINE, 1, 12.0, 5))
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box = VBoxContainer.new()
		_box.add_theme_constant_override("separation", 2)
		_panel.add_child(_box)
		land._ui.add_child(_panel)
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var what := ""
	if not aim_ok:
		what = tr("Nhìn vào chỗ tới được, trong tầm %d m") % int(AIM_MAX)
	elif _aim_foe != null:
		what = tr("Đánh %s") % tr(_aim_foe.display_name)
	else:
		what = {"attack": tr("Đánh quanh chân tháp") if _aim_r == FORT_R else tr("Đánh khu này"), "ambush": tr("Phục kích quanh chỗ này"),
			"hold": tr("Ra đứng giữ chỗ này"), "spread": tr("Chia nhóm quanh chỗ này")}[_aim_for]
	for l: Label in [UIStyle.label(what, UIStyle.T_BODY, UIStyle.BRASS if aim_ok else UIStyle.MUTED, "bold"), UIStyle.label(tr("Chuột trái: chốt  ·  Chuột phải: thôi"), UIStyle.T_SMALL)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_box.add_child(l)
	_panel.reset_size()
	_place()


func _place() -> void:
	if _panel != null:
		var view := get_viewport().get_visible_rect().size
		_panel.position = Vector2((view.x - _panel.get_combined_minimum_size().x) * 0.5, view.y * 0.66)


func close() -> void:
	aiming = false
	_aim_foe = null
	_held = -1.0
	if _wheel != null:
		_wheel.queue_free()
		_wheel = null
	if _panel != null:
		_panel.queue_free()
		_panel = null
		_box = null


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var mb := event as InputEventMouseButton
	var mm := event as InputEventMouseMotion
	if key != null and not key.echo:
		var code := key.physical_keycode
		if code == KEY and not key.pressed:
			# Giữ Y rê chuột rồi thả: phát luôn. Bấm nhả nhanh thì bánh xe ở lại chờ chọn.
			if _wheel != null and _held > HOLD_T and _wheel.hovered() >= 0:
				_choose(_wheel.hovered(), false)
			_held = -1.0
			return
		if not key.pressed:
			return
		if code == KEY:
			if is_open():
				_cancel()
			elif _can():
				open()
				_held = 0.0
			else:
				return
			get_viewport().set_input_as_handled()
		elif is_open() and code == KEY_ESCAPE:
			_cancel()
			get_viewport().set_input_as_handled()
		elif _wheel != null and code >= KEY_1 and code < KEY_1 + LIST.size():
			get_viewport().set_input_as_handled()
			_choose(code - KEY_1, key.shift_pressed)
	elif _wheel != null and mm != null:
		_wheel.nudge(mm.relative)
		get_viewport().set_input_as_handled()
	elif _wheel != null and mb != null and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		get_viewport().set_input_as_handled()
		if mb.pressed:
			if _wheel.hovered() >= 0:
				_choose(_wheel.hovered(), mb.button_index == MOUSE_BUTTON_RIGHT)
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				_cancel()
	elif aiming and mb != null and mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		get_viewport().set_input_as_handled()
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
		else:
			confirm()


func _choose(i: int, aimed: bool) -> void:
	give(str(_wheel.rows[i][0]), aimed)


func _cancel() -> void:
	var was := aiming
	close()
	if was:
		_drop_mark()
		_order_mark()


## Chọn một lệnh. "attack", "ambush" (và "hold", "spread" khi aimed) chưa phát ngay: chuyển sang ngắm chỗ.
func give(id: String, aimed := false) -> void:
	if id in ["attack", "ambush"] or aimed and id in ["hold", "spread"]:
		close()
		_drop_mark()
		aiming = true
		aim_ok = false
		_aim_for = id
		_fill()
		return
	_drop_mark()
	if id == "strike":
		strike(true)
		return
	point = world.character.global_position
	target = null
	_issue(id, false)


func confirm() -> void:
	if not aiming or not aim_ok:
		return
	if _aim_foe != null and is_instance_valid(_aim_foe):
		attack_foe(_aim_foe)
		return
	point = _mark_at
	target = null
	area_r = _aim_r
	_issue(_aim_for, true)


## Ra lệnh tấn công thẳng vào một điểm (kịch bản thử).
func attack_at(at: Vector3) -> void:
	point = at
	target = null
	area_r = AREA_R
	_issue("attack", true)


## Chỉ mặt một tên: cả nhóm lao vào đúng tên đó, hạ xong thì tự về theo thuyền trưởng.
func attack_foe(f: Fighter) -> void:
	target = f
	point = f.global_position
	area_r = AREA_R
	_issue("attack", true)


## Ra lệnh có chỗ chỉ định mà không cần ngắm (kịch bản thử).
func send(id: String, at: Vector3) -> void:
	point = at
	target = null
	_issue(id, true)


func _issue(id: String, placed: bool) -> void:
	close()
	order = id
	phase = "creep" if id == "ambush" else ""
	_quiet = 0.0
	_back_t = 0.0
	var line: Array = []
	for row: Array in LIST:
		if str(row[0]) == id:
			line = [row[2], row[3]]
	if id == "attack" and target != null:
		line = SAY.target
	elif id == "boat" and land.boats.is_empty():
		line = SAY.ship
	_shout(line)
	var men := _men()
	var from := _danger()
	for f: Fighter in men:
		_free(f)
	match id:
		"hold":
			for i in men.size():
				(men[i] as Fighter).set_meta("post", _rank_spot(i, men.size()) if placed else (men[i] as Fighter).position)
		"scatter":
			for i in men.size():
				(men[i] as Fighter).set_meta("flee", _flee_spot(men[i], from, i, men.size()))
		"spread":
			_split(men)
		"ambush":
			_hide(men)
	_order_mark()


func _shout(line: Array) -> void:
	Game.say(tr("Bạn hô: %s") % tr(str(line[0])))
	Sfx.shout(str(line[1]), 1.0)


## Bỏ việc đang làm (kể cả đang đánh) để theo lệnh mới.
func _free(f: Fighter) -> void:
	if f.state == "combat":
		f.state = "idle"
	f._target = null
	f._atk_t = -1.0
	f._aim_t = -1.0
	f.has_pistol = false
	f.human.set_weapon("none")
	for m: String in ["trail_s", "flee", "side", "best", "post", "look", "hid", "nest", "volley", "prone", "cover"]:
		if f.has_meta(m):
			f.remove_meta(m)


func _men() -> Array:
	return land.party.filter(func(f: Variant) -> bool: return is_instance_valid(f) and (f as Fighter).alive)


func _enemies() -> Array:
	return (world.combatants as Array).filter(func(o: Variant) -> bool:
		return is_instance_valid(o) and o is Fighter and (o as Fighter).team == "enemy" and (o as Fighter).alive \
				and (o as Fighter).ship == null and (o as Fighter).state != "surrender")


## Chỗ cần tránh xa: giữa đám địch quanh đó, không có thì chỗ thuyền trưởng.
func _danger() -> Vector3:
	var ch: Vector3 = world.character.global_position
	var sum := Vector3.ZERO
	var n := 0
	for e: Fighter in _enemies():
		if e.global_position.distance_to(ch) < 40.0:
			sum += e.global_position
			n += 1
	return sum / n if n > 0 else ch


func _dry(p: Vector3) -> bool:
	return float(world.terrain_height(p)) > -0.3


func _on_ground(p: Vector3) -> Vector3:
	p = land.unblock(p)
	p.y = float(world.terrain_height(p))
	return p


func _flee_spot(f: Fighter, from: Vector3, i: int, n: int) -> Vector3:
	var away := f.global_position - from
	away.y = 0.0
	if away.length() < 0.5:
		away = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / maxf(n, 1))
	away = away.normalized().rotated(Vector3.UP, (i - (n - 1) * 0.5) * 0.55)
	for dist: float in [18.0, 14.0, 10.0, 6.0]:
		for deg: float in [0.0, 40.0, -40.0, 90.0, -90.0]:
			var q := f.position + away.rotated(Vector3.UP, deg_to_rad(deg)) * dist
			if _dry(q):
				return _on_ground(q)
	return f.position


## Đi thẳng a → b được không: toàn đất, không vướng tường / đá / xuồng.
func clear_path(a: Vector3, b: Vector3) -> bool:
	var n := int(ceil(Vector2(b.x - a.x, b.z - a.z).length() / 0.8))
	var last := a
	for k in range(1, n + 1):
		var q := a.lerp(b, k / float(n))
		if not _dry(q):
			return false
		q = _on_ground(q) if k < n else b
		if land.unblock(q).distance_to(q) > 0.2 or land.blocked(last, q):
			return false
		last = q
	return true


## Chỗ đứng cạnh xuồng cho người thứ i (tàu không xuồng: chỗ đặt chân lúc lên bờ).
func boat_spot(i: int) -> Vector3:
	if land.boats.is_empty():
		var q := land.shore_at + Vector3(float(i % 3) - 1.0, 0, float(i / 3)) * 1.1
		return _on_ground(q) if _dry(q) else _on_ground(land.shore_at)
	var b: Dictionary = land.boats[i % land.boats.size()]
	var k := i / land.boats.size()
	var dir: Vector3 = b.dir
	var right := dir.cross(Vector3.UP)
	return _on_ground((b.at as Vector3) + dir * (float(b.half) + 1.2 + 1.1 * (k / 3)) + right * (float(k % 3) - 1.0) * 1.1)


## Chỗ quanh thuyền trưởng cho người thứ i (vòng trong 6 người, còn lại vòng ngoài).
func guard_spot(i: int, n: int) -> Vector3:
	var ch: PlayerCharacter = world.character
	var inner := mini(n, 6)
	var a := ch.yaw + (TAU * i / inner if i < 6 else TAU * (i - 6) / maxi(n - 6, 1) + 0.4) + PI / maxf(inner, 1.0)
	return _on_ground(ch.global_position + Vector3(sin(a), 0, cos(a)) * (1.7 if i < 6 else 2.9))


## Thuyền trưởng đứng yên một lúc thì người đi theo thứ i dạt ra đây (hai bên, hơi lùi). INF = cứ nối đuôi như thường:
## đang đi, đang cúi (rón rén thì nằm gọn sau lưng), hoặc chỗ đó vướng.
func rest_spot(f: Fighter, i: int) -> Vector3:
	var ch: PlayerCharacter = world.character
	if _rest_t < 0.9 or ch.crouching:
		return Vector3.INF
	var had: Array = f.get_meta("rest", [-1, Vector3.INF])
	if int(had[0]) == _rest_id:
		return had[1]
	var back := Vector3(sin(ch.cam_yaw), 0, cos(ch.cam_yaw))
	var row := i / 2
	var q := _rest_at + back * (0.5 + 0.9 * row) + back.cross(Vector3.UP) * (1.7 + 0.35 * row) * (1.0 if i % 2 == 0 else -1.0)
	q = _on_ground(q) if _dry(q) else Vector3.INF
	if q != Vector3.INF and (f.position.distance_to(q) > 12.0 or not clear_path(f.position, q)):
		q = Vector3.INF
	f.set_meta("rest", [_rest_id, q])
	return q


func _watch_rest(delta: float) -> void:
	var at: Vector3 = world.character.global_position
	if at.distance_to(_rest_at) > 0.8:
		_rest_at = at
		_rest_t = 0.0
		_rest_id += 1
	else:
		_rest_t += delta


func attack_spot(i: int) -> Vector3:
	if i == 0:
		return _on_ground(point)
	var a := i * 2.4
	var q := point + Vector3(cos(a), 0, sin(a)) * (0.9 + 0.55 * sqrt(float(i)))
	return _on_ground(q) if _dry(q) else _on_ground(point)


## Đứng thành hàng ba người ở chỗ chỉ định, mặt nhìn theo hướng thuyền trưởng đang chỉ.
func _rank_spot(i: int, n: int) -> Vector3:
	var to := point - (world.character as Node3D).global_position
	to.y = 0.0
	var dir := to.normalized() if to.length() > 1.0 else Vector3.FORWARD
	var row := i / 3
	var wide := mini(n - row * 3, 3)
	var q := point + dir.cross(Vector3.UP) * (float(i % 3) - (wide - 1) * 0.5) * 1.3 - dir * row * 1.3
	return _on_ground(q) if _dry(q) else _on_ground(point)


## Chia nhóm: mỗi nhóm hai, ba người ra giữ một ngả, quay mặt ra ngoài.
func _split(men: Array) -> void:
	var n := men.size()
	if n == 0:
		return
	var groups := clampi(ceili(n / 3.0), mini(n, 2), 4)
	var a0: float = world.character.yaw
	var c := _on_ground(point)
	for g in groups:
		var a := a0 + TAU * g / groups
		var spot := c
		var out := Vector3(sin(a), 0, cos(a))
		var got := false
		for r: float in [RINGS.spread, 7.0, 5.0]:
			for da: float in [0.0, 0.3, -0.3, 0.6, -0.6]:
				var d := Vector3(sin(a + da), 0, cos(a + da))
				var q := c + d * r
				if not got and _dry(q) and absf(float(world.terrain_height(q)) - c.y) < 2.5 and clear_path(c, _on_ground(q)):
					spot = _on_ground(q)
					out = d
					got = true
		if not got:
			spot = _on_ground(c + out * 2.5)
		var side := out.cross(Vector3.UP)
		var mine: Array = range(g, n, groups)
		for k in mine.size():
			var f: Fighter = men[mine[k]]
			f.set_meta("post", _on_ground(spot + side * (k - (mine.size() - 1) * 0.5) * 1.35 - out * (0.5 if k % 2 == 1 else 0.0)))
			f.set_meta("look", out)
			f.set_meta("grp", g)


# ---------- Phục kích ----------

## Chọn chỗ nấp quanh chỗ chỉ định (bụi rậm trước, rồi tới sau gốc cây, đá, tường), cách nhau, chia hai bên.
func _hide(men: Array) -> void:
	var cands: Array = CoverSpot.find(world, world._land_island, point)
	var base := float(world.terrain_height(point))
	# Đất trống quanh điểm phục kích: chỉ dùng khi hết chỗ che, và phải nằm rạp xuống. Đủ người thì thôi dò.
	var need := maxi(0, men.size() - cands.size() / 3) * 3
	for r: float in [6.5, 8.0, 5.0, 9.5, 11.0]:
		for k in 9:
			if need <= 0:
				break
			var a := TAU * float(k * 4 % 9) / 9.0 + r
			var q := point + Vector3(cos(a), 0, sin(a)) * r
			if not _dry(q) or absf(float(world.terrain_height(q)) - base) > 3.0:
				continue
			q = _on_ground(q)
			if _dry(q) and not world.halls.owns(q) and CoverSpot.can_lie(world, q, point - q):
				cands.append({"at": q, "score": -2.5 - absf(r - 6.5) * 0.12, "kind": "rap"})
				need -= 1
	cands.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["score"]) > float(y["score"]))
	var nests: Array = []
	for gap: float in [2.0, 1.2]:
		for c: Dictionary in cands:
			if gap < 2.0 and str(c["kind"]) == "rap":
				continue
			if nests.size() < men.size() and nests.all(func(o: Dictionary) -> bool: return (o["at"] as Vector3).distance_to(c["at"]) > (2.0 if str(o["kind"]) == "rap" else gap)):
				nests.append(c)
	var left := men.duplicate()
	for n: Dictionary in nests:
		if left.is_empty():
			break
		var q2: Vector3 = n["at"]
		left.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.position.distance_to(q2) < y.position.distance_to(q2))
		_nest(left.pop_front(), q2, str(n["kind"]))
	for f: Fighter in left:
		_nest(f, _on_ground(point), "")


## kind: "bui" trong bụi, "vat" sau vật che, "rap" nằm rạp trên đất trống.
func _nest(f: Fighter, at: Vector3, kind: String) -> void:
	var look := (point - at) * Vector3(1, 0, 1)
	f.set_meta("nest", at)
	f.set_meta("look", look)
	f.set_meta("cover", kind)
	f._loaded = true
	if kind == "rap":
		var d := look.normalized()
		PronePose.lay(f, atan2(float(world.terrain_height(at + d * 0.8)) - float(world.terrain_height(at - d * 0.9)), 1.7))


## Cả nhóm bật dậy: bắn chụm một loạt rồi rút kiếm xông vào.
func strike(by_word := false) -> void:
	if order != "ambush" or phase == "strike":
		return
	phase = "strike"
	_quiet = 0.0
	if by_word:
		_shout(SAY.strike)
	else:
		Game.say(tr("Anh em bật dậy xông ra!"))
		Sfx.shout("order_strike", 1.0)
	for f: Fighter in _men():
		f.remove_meta("hid")
		f.has_pistol = f._loaded
		f._shoot_cd = 0.0
		f.set_meta("volley", 4.0)


## Lính địch e thấy người của mình (c) từ bao xa (m).
func seen_from(e: Fighter, c: Node) -> float:
	var low: bool = world.character.crouching
	var f := c as Fighter
	if f == null or order != "ambush" or phase != "creep" or not f in land.party:
		return 6.0 if low else 12.0
	var to := f.position - e.position
	to.y = 0.0
	var front := e.facing_dir().dot(to.normalized()) > 0.2
	var far: float
	if f.has_meta("hid"):
		far = 1.3 if world.in_bush(f.global_position) else (3.0 if front else 1.2)
		if str(f.get_meta("cover", "")) == "vat" and to.length() < far + 1.5:
			# Có vật che thật ở giữa thì không thấy; vòng ra sau vật mới thấy, và thấy rõ hơn người nằm rạp.
			far = 0.0 if world._solid_between(e.global_position + Fighter.EYE, f.global_position + Vector3(0, 0.7, 0)) else (4.0 if front else 1.2)
	else:
		far = 5.0 if front else 1.8
	return far * minf(1.0, float(world.vision_scale))


func _watch_ambush(delta: float) -> void:
	var ch: PlayerCharacter = world.character
	var shot: bool = ch.reload_t > _reload_was + 0.3      # thuyền trưởng vừa nổ súng
	_reload_was = ch.reload_t
	if order != "ambush":
		return
	if phase == "strike":
		var busy := false
		for f: Fighter in _men():
			if f.has_meta("volley"):
				var t: float = float(f.get_meta("volley")) - delta
				if t <= 0.0 or not f._loaded:
					f.has_pistol = false
					f.remove_meta("volley")
				else:
					f.set_meta("volley", t)
			if threat(f) != null:
				busy = true
		_quiet = 0.0 if busy else _quiet + delta
		if _quiet > 2.5:
			phase = "creep"
			for f2: Fighter in _men():
				f2._loaded = true
			Game.say(tr("Xong xuôi. Anh em lại lui về chỗ nấp."))
		return
	if shot:
		strike()
		return
	for e: Fighter in _enemies():
		var hot: bool = e.state == "combat" and (e.global_position.distance_to(point) < STRIKE_R + 6.0 or e.global_position.distance_to(ch.global_position) < 14.0)
		for f3: Fighter in _men():
			var d := e.global_position.distance_to(f3.global_position)
			if hot and d < 26.0 or d < (POUNCE_R if f3.has_meta("hid") else 2.5) and e.state != "sleep" and world.line_clear(f3.global_position + Vector3(0, 1.75, 0), e.global_position + Fighter.EYE):
				strike()
				return


# ---------- Đánh ai ----------

## Kẻ người này được phép đánh, theo lệnh đang có. null = không đánh ai.
func threat(f: Fighter) -> Node:
	var ch: Vector3 = world.character.global_position
	var best: Node = null
	var bd := 1e9
	for e: Fighter in _enemies():
		var d := f.global_position.distance_to(e.global_position)
		var hot: bool = e.state == "combat"
		var ok := false
		match order:
			"follow":
				ok = hot and minf(d, ch.distance_to(e.global_position)) < 16.0
			"guard":
				ok = hot and ch.distance_to(e.global_position) < 12.0
			"hold":
				ok = d < 2.3 or hot and e._target == f and d < 5.0
			"spread":
				ok = hot and d < 9.0 or d < 5.0 and e.state != "sleep"
			"attack":
				if target != null:
					ok = e == target and d < 16.0 or hot and d < 4.0
				else:
					ok = (Vector2(e.global_position.x - point.x, e.global_position.z - point.z).length() < area_r and d < area_r + 5.0) or hot and d < 4.0
			"ambush":
				ok = phase == "strike" and (e.global_position.distance_to(point) < STRIKE_R or hot) and d < 18.0
			"boat":
				ok = hot and d < 2.0 and f.global_position.distance_to(boat_spot(0)) < 8.0
		if not ok:
			continue
		var w := d - (6.0 if e == target else 0.0)      # bị chỉ mặt thì ưu tiên
		if w < bd and world.line_clear(f.global_position + Fighter.EYE, e.global_position + Fighter.EYE):
			bd = w
			best = e
	return best


# ---------- Ngắm chỗ chỉ định ----------

## Đang nhìn vào đâu: {at, foe, r}. Tên lính ở gần tâm nhìn trước, rồi tới tháp pháo, cuối cùng là mặt đất.
func _look() -> Dictionary:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return {}
	var mid := get_viewport().get_visible_rect().size * 0.5
	var from := cam.project_ray_origin(mid)
	var dir := cam.project_ray_normal(mid)
	if _aim_for == "attack":
		var best: Fighter = null
		var bs := 1.0
		for e: Fighter in _enemies():
			var c := e.global_position + Vector3(0, 1.1, 0)
			var t := (c - from).dot(dir)
			if t < 2.0 or t > AIM_MAX + 10.0:
				continue
			var off := (from + dir * t).distance_to(c) / (0.9 + 0.035 * t)
			if off < bs and world.line_clear(from, c):
				bs = off
				best = e
		if best != null:
			return {"at": best.global_position, "foe": best, "r": AREA_R}
		var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * (AIM_MAX + 15.0), 1))
		if not hit.is_empty() and hit.collider is Fort.Tower:
			var tw := hit.collider as Fort.Tower
			var foot := tw.global_position + ((from - tw.global_position) * Vector3(1, 0, 1)).normalized() * 6.0
			foot.y = float(world.terrain_height(foot))
			return {"at": _on_ground(foot), "foe": null, "r": FORT_R, "tower": tw}
	var t2 := 2.0
	while t2 < AIM_MAX + 20.0:
		var q := from + dir * t2
		if q.y <= float(world.terrain_height(q)):
			q.y = float(world.terrain_height(q))
			return {"at": q, "foe": null, "r": AREA_R}
		t2 += 0.4
	return {}


## Dấu của lệnh đang có: vòng ở chỗ chỉ định, mũi nhọn trên đầu tên bị chỉ mặt; đứng lại / chia ra thì hiện một lát rồi tắt.
func _order_mark() -> void:
	match order:
		"attack":
			_set_mark(point, true, 0.0 if target != null else RINGS.attack)
		"ambush":
			_set_mark(point, true, RINGS.ambush)
			_back_t = 6.0
		"hold", "spread":
			if order == "spread" or point.distance_to(world.character.global_position) > 2.5:
				_set_mark(point, true, RINGS[order])
				_back_t = 4.0


func _set_mark(at: Vector3, ok: bool, r: float) -> void:
	if _mark != null and is_instance_valid(_mark) and ok == _mark_ok and is_equal_approx(r, _mark_r):
		if at.distance_to(_mark_at) < 0.1:
			return
		_mark_at = at
		_lay_mark()
		return
	_drop_mark()
	_mark_at = at
	_mark_ok = ok
	_mark_r = r
	_mark = Node3D.new()
	world.add_child(_mark)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.90, 0.72, 0.38) if ok else Color(0.55, 0.55, 0.55)
	if ok and (_aim_for if aiming else order) == "attack":
		m.albedo_color = Color(0.92, 0.42, 0.20)
	if r > 0.0:
		var dash := BoxMesh.new()
		dash.size = Vector3(0.5, 0.05, 0.11)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = dash
		mm.instance_count = maxi(12, roundi(TAU * r / 1.0))
		var ring := MultiMeshInstance3D.new()
		ring.name = "Ring"
		ring.multimesh = mm
		ring.material_override = m
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.custom_aabb = AABB(Vector3(-r - 2, -30, -r - 2), Vector3(r * 2 + 4, 60, r * 2 + 4))
		_mark.add_child(ring)
	var tip := MeshInstance3D.new()
	tip.name = "Tip"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.16
	cone.bottom_radius = 0.0
	cone.height = 0.34
	cone.radial_segments = 4
	tip.mesh = cone
	tip.material_override = m
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.add_child(tip)
	_lay_mark()


## Đặt vòng theo mặt đất, mũi nhọn lơ lửng cao hơn đầu người.
func _lay_mark() -> void:
	_mark.global_position = _mark_at
	var ring := _mark.get_node_or_null("Ring") as MultiMeshInstance3D
	if ring != null:
		var n := ring.multimesh.instance_count
		for k in n:
			var a := TAU * k / n
			var q := _mark_at + Vector3(cos(a), 0, sin(a)) * _mark_r
			q.y = maxf(float(world.terrain_height(q)), -0.3) + 0.07
			ring.multimesh.set_instance_transform(k, Transform3D(Basis(Vector3.UP, -a + PI * 0.5), q - _mark_at))
	(_mark.get_node("Tip") as Node3D).position = Vector3(0, 2.45, 0)


func _drop_mark() -> void:
	if _mark != null and is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null
	_mark_at = Vector3.INF


# ---------- Mỗi khung ----------

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if _tip != null:
		_tip_t -= delta
		_tip.modulate.a = clampf(minf(_tip_t, (TIP_T - _tip_t) * 3.0), 0.0, 1.0)
		_tip.visible = str(world.hud.modal) == ""
		if _tip_t <= 0.0 or not _can() and _tip_t < TIP_T - 1.0 and str(world.hud.modal) == "":
			_drop_tip()
	if land.ashore and land.state == "":
		_tick -= delta
		if _tick <= 0.0:
			_tick = 0.1
			_watch_rest(0.1)
			_watch_ambush(0.1)
			_check_target()
			_boats_home(0.1)
			_flee_on()
		if order == "attack" and is_instance_valid(target) and not aiming:
			point = target.global_position
			_set_mark(point, true, 0.0)
		elif _back_t > 0.0 and not aiming:
			_back_t -= delta
			if _back_t <= 0.0:
				_drop_mark()
	if not is_open():
		return
	if not _can():
		_cancel()
		return
	if _wheel != null:
		if _held >= 0.0:
			_held += delta / maxf(Engine.time_scale, 0.05)
		_left -= delta
		if _left <= 0.0:
			close()
		return
	_place()
	var look := _look()
	var ok: bool = not look.is_empty() and _dry(look.at) and (look.at as Vector3).distance_to(world.character.global_position) <= AIM_MAX
	var foe: Fighter = look.get("foe")
	var r: float = look.get("r", AREA_R)
	if not look.is_empty():
		_set_mark(look.at, ok, 0.0 if foe != null else float(RINGS[_aim_for]))
	if ok != aim_ok or foe != _aim_foe or r != _aim_r:
		aim_ok = ok
		_aim_foe = foe
		_aim_r = r
		_fill()


## Tên bị chỉ mặt đã gục (hay bỏ chạy, đầu hàng): anh em báo rồi tự về theo.
func _check_target() -> void:
	if order != "attack" or target == null:
		return
	if is_instance_valid(target) and target.alive and target.state != "surrender":
		return
	var nm := tr(target.display_name) if is_instance_valid(target) else ""
	target = null
	order = "follow"
	for f: Fighter in _men():
		_free(f)
	if not aiming:
		_drop_mark()
	Game.say(tr("Đã hạ %s. Anh em quay về theo bạn.") % nm if nm != "" else tr("Xong. Anh em quay về theo bạn."))


## Bỏ chạy tới nơi mà địch vẫn bám sát thì chạy tiếp.
func _flee_on() -> void:
	if order != "scatter":
		return
	var men := _men()
	for i in men.size():
		var f: Fighter = men[i]
		if f.position.distance_to(f.get_meta("flee", f.position)) > 1.5:
			continue
		for e: Fighter in _enemies():
			if e.state == "combat" and e.global_position.distance_to(f.global_position) < 9.0:
				f.set_meta("flee", _flee_spot(f, e.global_position, 0, 1))
				if f.has_meta("best"):
					f.remove_meta("best")
				break


## Đã tụ đủ ở xuồng mà thuyền trưởng còn ở xa (khuất mắt): họ chèo về tàu trước, để lại một xuồng.
func _boats_home(delta: float) -> void:
	if order != "boat" or land.boats.is_empty():
		_home_t = 0.0
		return
	var men := _men()
	var at: Vector3 = land.boats[0].at
	var ready: bool = not men.is_empty() and world.character.global_position.distance_to(at) > 45.0 \
			and men.all(func(f: Fighter) -> bool: return f.position.distance_to(at) < 13.0 and f.state != "combat") \
			and not world.get_viewport().get_camera_3d().is_position_in_frustum(at)
	_home_t = _home_t + delta if ready else 0.0
	if _home_t > 3.0:
		land.send_home(men)
		Game.say(tr("%d anh em đã chèo về tàu, để lại xuồng cho bạn.") % men.size())
		order = "follow"


var _home_t := 0.0
