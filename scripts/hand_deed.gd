class_name HandDeed
extends RefCounted
## Việc tay của người chơi: bước tới đúng chỗ, quay mặt vào vật, cúi / quỳ, hai tay làm rồi đứng dậy. Kết quả (vàng, cửa
## mở...) tính ở mốc "hit", lúc tay thật sự chạm vật; bị đánh hay tự bước đi trước mốc đó thì coi như chưa làm.
##
##   ch.deed.start("ruong", {"node": rương}, on_hit)              mở rương (nắp quay theo tay)
##   ch.deed.start("nhat", {"at": điểm toàn cục}, on_hit)          nhặt đồ
##   ch.deed.pick_lock(điểm ổ khoá, giây, on_done, on_cancel)      cạy khoá, xem progress / rate / stop()
## Các việc khác: xem WORK. Dáng tay ở ActDefs.

## dist: đứng cách vật bao xa (m); body: "quy" quỳ một gối, "" đứng (cúi theo độ cao của vật); walk: bước tới tận nơi.
const WORK := {
	"ruong": {"dist": 0.56, "body": "quy", "walk": true},
	"cay": {"dist": 0.64, "body": "quy", "walk": true},
	"nhat": {"dist": 0.46, "walk": true},
	"cua": {"dist": 0.52, "walk": true},
	"den": {"dist": 0.50, "walk": true},
	"keo": {"dist": 0.46, "walk": true},
	"xoay": {"dist": 0.55, "walk": false},
	"go": {"dist": 0.55, "walk": true},
	"doc": {"dist": 0.9, "walk": false},
	"tien": {"dist": 1.0, "walk": false},
	"lam": {"dist": 0.52, "body": "quy", "walk": false},
	"dao": {"dist": 0.45, "body": "quy", "walk": false},
	"uong": {"dist": 0.6, "walk": false},
}
const SPEED := 2.6            # bước lại gần
const KNEEL := "Fixing_Kneeling"
const K_DOWN := 0.85          # animation: 0 → đây là khuỵu xuống, K_UP → hết là đứng dậy
const K_UP := 4.12
const RING := 1.25            # đi vòng ra trước rương ở bán kính này

static var instant := false    # kịch bản thử cũ gọi _interact() rồi xem kết quả liền: bỏ qua động tác

var ch: PlayerCharacter
var on := false
var kind := ""
var node: Node3D = null       # rương
var progress := 0.0           # cạy khoá: 0..1
var rate := 1.0               # cạy khoá: 1 = chạy đều theo dur, 0 = dừng chờ (trò cạy tự đẩy progress)
var acting := false           # đã tới nơi, đang diễn
var twist := 0.0              # cạy khoá: hai tay nghiêng quanh ổ khoá (rad), trò cạy đặt theo que

var _at := Vector3.ZERO       # điểm trên vật (cục bộ tàu nếu ở trên tàu)
var _stand := Vector3.ZERO
var _face := 0.0              # hướng mặt lúc làm (cùng hệ với ch.yaw)
var _front := Vector3.ZERO    # hướng mặt trước của rương
var _ship: Ship = null
var _t := 0.0
var _len := 0.0
var _hit := false
var _cb := Callable()
var _done := Callable()
var _cancel := Callable()
var _held := false            # phím đi đang giữ từ trước lúc bấm F: chưa tính là muốn bỏ
var _from := Vector3.ZERO
var _yaw0 := 0.0
var _opt := {}
var _up := false
var _stuck := 0.0
var _last := Vector3.INF
var _dur := 0.0


func _init(who: PlayerCharacter) -> void:
	ch = who


func _g() -> Transform3D:
	return _ship.visual.global_transform if is_instance_valid(_ship) else Transform3D.IDENTITY


func _pos() -> Vector3:
	return ch.local if _ship != null else ch.global_position


## Bắt đầu một việc. opt: node (rương), at (điểm toàn cục), prop, to... Trả về false nếu không diễn (on_hit đã gọi luôn).
func start(k: String, opt: Dictionary, on_hit := Callable(), on_done := Callable(), on_cancel := Callable()) -> bool:
	if on:
		return true
	var swim := ch.level == "swim"
	if instant or not WORK.has(k) or not ch.alive or not (ch.level in ["land", "deck", "hold", "top"] or swim and k == "ruong") or not ch.climb.is_empty():
		_spring(opt)
		if on_hit.is_valid():
			on_hit.call()
		if on_done.is_valid():
			on_done.call()
		return false
	kind = k
	node = opt.get("node")
	_opt = opt
	_ship = ch.ship if ch.level in ["deck", "hold", "top"] else null
	var inv := _g().affine_inverse()
	var here := _pos()
	var w: Dictionary = WORK[k]
	var at: Vector3 = opt.get("at", Vector3.INF)
	_front = Vector3.ZERO
	if k == "ruong":
		var d := ChestAct.dims(node)
		at = node.global_transform * Vector3(0, float(d.h), float(d.d) * 0.5)
		_front = (inv.basis * node.global_basis.z).normalized()
		_front = Vector3(_front.x, 0, _front.z).normalized()
	elif at == Vector3.INF:
		at = _g() * (here + ch.facing_dir() * float(w.dist) + Vector3(0, float(opt.get("h", 1.0)), 0))
	_at = inv * at
	var to := Vector3(_at.x - here.x, 0, _at.z - here.z)
	var dir := to.normalized() if to.length() > 0.12 else ch.facing_dir()
	if opt.has("normal"):
		_front = inv.basis * (opt.normal as Vector3)
		_front = Vector3(_front.x, 0, _front.z).normalized()
	if _front != Vector3.ZERO:
		dir = -_front
	_face = atan2(dir.x, dir.z)
	_stand = Vector3(_at.x, here.y, _at.z) - dir * float(w.dist)
	if opt.has("shift"):
		_stand += inv.basis * (opt.shift as Vector3)
	if not (bool(w.walk) or opt.has("go")) or opt.has("stay"):
		_stand = here
		# Vật ở xa tay (bảng treo cao, người đứng đối diện): làm về hướng đó, tay chỉ với tới tầm của mình.
		if to.length() > float(w.dist):
			_at = Vector3(here.x, _at.y, here.z) + dir * float(w.dist)
	_cb = on_hit
	_done = on_done
	_cancel = on_cancel
	_hit = false
	_t = 0.0
	_stuck = 0.0
	_last = Vector3.INF
	_up = false
	acting = false
	progress = 0.0
	rate = 1.0
	twist = 0.0
	ch.crouching = false
	ch.free_hands()
	on = true
	_held = _wish() > 0.3
	return true


func _spring(opt: Dictionary) -> void:
	var n: Variant = opt.get("node")
	if ChestAct.is_chest(n):
		ChestAct.spring(n, instant)


## Cạy khoá ở điểm at (toàn cục), normal = hướng cánh cửa quay ra phía người đứng. Quỳ xuống, hai tay hai que, nghiêng đầu
## nghe, đủ dur giây (nhân rate) thì xoay ổ và gọi on_done. Đọc progress (0..1) để vẽ thanh; đặt rate = 0 và tự đẩy progress
## nếu muốn làm trò cạy khoá. Bỏ dở: stop(), tự bước đi, bị đánh → on_cancel.
func pick_lock(at: Vector3, normal: Vector3, dur: float, on_done := Callable(), on_cancel := Callable()) -> bool:
	_dur = maxf(0.5, dur)
	return start("cay", {"at": at, "normal": normal}, on_done, Callable(), on_cancel)


## Bỏ dở. Chưa tới mốc chạm thì gọi on_cancel; rồi thì chỉ cắt phần đứng dậy.
func stop() -> void:
	if not on:
		return
	var act := ch.human.act
	_finish()
	if act != null and act.busy() and str(act.def.get("kind", "")) == "deed":
		act.cancel(0.16)
	if not _hit and kind == "ruong" and is_instance_valid(node):
		ChestAct.fall_shut(node)
	if not _hit and _cancel.is_valid():
		_cancel.call()


func _finish() -> void:
	on = false
	acting = false
	ch.human.anim.speed_scale = 1.0
	if ch.level != "swim":
		ch.human.play(Human.A_IDLE, 0.22)


func _wish() -> float:
	return absf(Input.get_axis("move_left", "move_right")) + absf(Input.get_axis("move_back", "move_fwd"))


## Gọi mỗi bước vật lý thay cho phím đi. Trả về hướng bước (đang lại gần) hoặc ZERO (đang làm).
func steer(delta: float, free: bool) -> Vector3:
	if not ch.alive or ch._down_t > 0.0 or _ship != null and ch.ship != _ship or kind == "ruong" and not is_instance_valid(node):
		stop()
		return Vector3.ZERO
	var wish := _wish() if free else 0.0
	if wish < 0.2:
		_held = false
	if wish > 0.3 and (not _held or _hit) or free and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("aim")) \
			or acting and _pos().distance_to(_stand) > 2.0 and ch.level != "swim":
		stop()
		return Vector3.ZERO
	_t += delta
	if not acting:
		var here := _pos()
		var goal := _way(here)
		var to := Vector3(goal.x - here.x, 0, goal.z - here.z)
		var left := Vector2(_stand.x - here.x, _stand.z - here.z).length()
		if _last != Vector3.INF and here.distance_to(_last) < delta * 0.5:
			_stuck += delta
		_last = here
		if ch.human.swapping() and (left < 0.45 or ch.level == "swim"):
			return Vector3.ZERO           # đang tra kiếm nốt
		if left < 0.09 or left < 0.45 and _stuck > 0.15 or ch.level == "swim":
			_begin()
		elif _t > 3.2 or _stuck > 0.5:
			# Không lách tới được (vướng tường, đồ): làm thẳng, khỏi diễn sai chỗ.
			var hit := _cb
			var fin := _done
			_spring(_opt)
			_hit = true
			_finish()
			if hit.is_valid():
				hit.call()
			if fin.is_valid():
				fin.call()
			return Vector3.ZERO
		else:
			return to.normalized() * clampf(to.length() / 0.25, 0.35, 1.0)
	_work(delta)
	return Vector3.ZERO


## Đường tới chỗ đứng: rương thì vòng ra mặt trước, không đi xuyên qua nó.
func _way(here: Vector3) -> Vector3:
	if kind != "ruong":
		return _stand
	var c := (_g().affine_inverse() * node.global_transform).origin
	var v := Vector2(here.x - c.x, here.z - c.z)
	var a := atan2(_front.x, _front.z)
	var cur := atan2(v.x, v.y)
	var diff := angle_difference(cur, a)
	if absf(diff) < 0.45:
		return _stand
	var nx := cur + clampf(diff, -0.6, 0.6)
	return Vector3(c.x + sin(nx) * RING, here.y, c.z + cos(nx) * RING)


func _begin() -> void:
	acting = true
	_t = 0.0
	_from = _pos()
	_yaw0 = ch.yaw
	var h := ch.human
	var act := h.acts()
	var d := {}
	match kind:
		"ruong":
			d = ActDefs.chest(h, node)
		"cay":
			d = ActDefs.lockpick(h)
		_:
			d = ActDefs.work(h, kind, _at.y - _pos().y, _opt)
	d["kind"] = "deed"
	_len = float(d.dur)
	h.set_upper("", 0.0)
	act.obj = _frame()
	act.start(d, Callable(), _on_event)
	if ch.level != "swim":
		if _kneels():
			h.restart(KNEEL, 0.15, K_DOWN / float(d.get("down", 0.5)))
		else:
			h.play(Human.A_IDLE, 0.15)


func _kneels() -> bool:
	return str((WORK[kind] as Dictionary).get("body", "")) == "quy" and ch.level != "swim"


## Khung "o" của động tác: gốc ở điểm trên vật, +Z = hướng người nhìn, +X = bên trái người.
func _frame() -> Transform3D:
	var g := _g()
	return Transform3D(g.basis.orthonormalized() * Basis(Vector3.UP, _face) * Basis(Vector3(0, 0, 1), twist), g * _at)


func _on_event(e: Variant) -> void:
	if str(e) == "hit" and not _hit:
		_hit = true
		if _cb.is_valid():
			_cb.call()


func _work(delta: float) -> void:
	var h := ch.human
	var act := h.acts()
	var k := smoothstep(0.0, 1.0, minf(1.0, _t / 0.22))
	act.obj = _frame()
	ch.yaw = lerp_angle(_yaw0, _face, k)
	if ch.level != "swim":
		# Nốt vài phân cuối cùng: trượt theo bước chân, không nhảy chỗ.
		var p := _from.lerp(Vector3(_stand.x, _from.y, _stand.z), k)
		if _ship != null:
			ch.local.x = p.x
			ch.local.z = p.z
			ch.position = ch.local
		else:
			ch.global_position.x = p.x
			ch.global_position.z = p.z
			ch.velocity = Vector3(0, ch.velocity.y, 0)
	if str(act.def.get("kind", "")) != "deed":
		_end()
		return
	if kind == "cay":
		if act.t >= 0.62 and progress < 1.0:
			progress = minf(1.0, progress + delta * rate / _dur)
		if progress >= 1.0 and not act.def.has("turned"):
			act.def["turned"] = true
			act.def.erase("loop")
			act.t = float(act.def.turn)
	if _kneels():
		_kneel(act)
	if kind == "cay" and act.def.has("loop"):
		return
	if act.t >= _len - 0.02:
		_end()


func _end() -> void:
	_finish()
	if not _hit:
		_hit = true
		if _cb.is_valid():
			_cb.call()
	if _done.is_valid():
		_done.call()


## Giữ dáng quỳ bao lâu tuỳ việc: khuỵu xuống, nhấp nhô nhẹ tại chỗ, tới mốc "up" thì đứng dậy.
func _kneel(act: HumanAct) -> void:
	var an := ch.human.anim
	if ch.human._cur != KNEEL:
		return
	var p := an.current_animation_position
	var up := float(act.def.get("up", _len - 0.6))
	if act.def.has("loop"):
		up = INF
	if act.t >= up:
		if not _up:
			_up = true
			an.seek(K_UP, true)
		an.speed_scale = (an.current_animation_length - 0.12 - K_UP) / maxf(0.2, _len - up)
	elif p >= K_DOWN + 0.05:
		if p > 3.6:
			an.speed_scale = -0.35
		elif p < 1.2 or an.speed_scale > 0.5:
			an.speed_scale = 0.35


## Dưới nước: người lơ lửng chúi đầu về rương, hai tay với xuống nắp.
func float_pose(delta: float) -> void:
	var h := ch.human
	var dir := Vector3(sin(_face), 0, cos(_face))
	var goal := _at - dir * 0.62 + Vector3(0, -0.52 + sin(_t * 2.2) * 0.03, 0)
	goal.y = maxf(goal.y, float(ch.world.call("terrain_height", goal)) - 0.25)
	ch.global_position = ch.global_position.lerp(goal, 1.0 - exp(-4.5 * delta))
	ch.velocity = Vector3.ZERO
	h.rotation = Vector3(lerp_angle(h.rotation.x, 0.75, 1.0 - exp(-5.0 * delta)), ch.yaw, 0)
	h.position = Vector3(0, 1.0, 0) - h.basis * Vector3(0, 1.0, 0)


# ---------- Việc nào cho lựa chọn phím F nào ----------

const VERBS := {"Đọc": "doc", "Xem": "doc", "Kéo": "keo", "Thắp": "den", "Uống": "uong", "Lục": "nhat", "Lấy": "nhat", "Nhặt": "nhat", "Mở": "nhat", "Đẩy": "xoay", "Cạy": "nhat", "Gom": "nhat"}      # no-tr


## Đoán việc theo chữ gốc "[F] Đọc ..." của các vật dựng sẵn (đền, đường núi).
static func verb(text: String) -> String:
	return str(VERBS.get(text.trim_prefix("[F] ").get_slice(" ", 0), ""))


## {} = không cần động tác (mở bảng, leo, cầm lái...).
static func for_option(world: Node, o: Dictionary) -> Dictionary:
	var c: PlayerCharacter = world.get("character")
	match str(o["type"]):
		"chest", "sea_chest":
			var n: Variant = (o["chest"] as Dictionary)["node"]
			return {"k": "ruong", "node": n} if ChestAct.is_chest(n) else {}
		"quest":
			var qn: Variant = o.get("node")
			return {"k": "ruong", "node": qn} if ChestAct.is_chest(qn) else {"k": "dao", "h": 0.05}
		"dig":
			# Bước tới mép ụ đất rồi mới quỳ xuống bới.
			var hoard: Vector2 = Charts.places[Charts.hoard_near(c.global_position)["id"]]["at"]
			var edge := Vector2(c.global_position.x, c.global_position.z) - hoard
			hoard += (edge.normalized() if edge.length() > 0.1 else Vector2.RIGHT) * 0.75
			return {"k": "dao", "at": Vector3(hoard.x, c.global_position.y + 0.05, hoard.y), "go": true}
		"wayside":
			return {"k": "nhat", "at": _of(o["item"], c), "prop": "tui_tien"}
		"bottle":
			return {"k": "nhat", "at": o["pt"], "prop": "chai"} if o.has("pt") else {}
		"door":
			return _door(o) if o.has("pt") else {}
		"skin":
			return {"k": "lam", "at": (o["animal"] as Node3D).global_position + Vector3(0, 0.25, 0)}
		"plant_powder":
			return {"k": "lam", "h": 0.15}
		"relight":
			return {"k": "den", "at": (o["keg"] as Node3D).global_position + Vector3(0, 0.45, 0)}
		"chart":
			return {"k": "doc"}
		"ruin", "frost", "act":
			var act: Dictionary = o
			var node_v: Variant = act.get("node")
			if str(act.get("do", "")) == "ruong":
				return {"k": "ruong", "node": node_v} if ChestAct.is_chest(node_v) else {}
			if str(act.get("do", "")) == "":
				return {}
			if str(act["do"]) == "cua" and act.has("pt"):
				return _door(act)
			var r := {"k": act["do"]}
			if act.has("pt"):
				r["at"] = act["pt"]
			if act.has("prop"):
				r["prop"] = act["prop"]
			if act.has("late"):
				r["late"] = true
			return r
	return {}


static func _door(o: Dictionary) -> Dictionary:
	var r := {"k": "cua", "at": o["pt"]}
	for k: String in ["normal", "shift", "stay", "pull"]:
		if o.has(k):
			r[k] = o[k]
	return r


static func _of(it: Dictionary, c: Node3D) -> Vector3:
	var n: Variant = it.get("node")
	return (n as Node3D).global_position if is_instance_valid(n) else c.global_position + Vector3(0, 0.5, 0)


## Vật dựng sẵn ở phế tích / vùng băng: loại → [việc, tay chạm cao hơn gốc nút bao nhiêu (INF = ngang ngực người)].
const ITEM := {"stele": ["doc", INF], "note": ["doc", INF], "lid": ["doc", INF], "chest": ["ruong", 0.0], "dig": ["dao", 0.05], "statue": ["xoay", INF], "lever": ["keo", INF],
	"fire": ["den", 0.05], "brazier": ["den", 0.05], "key": ["nhat", 0.02], "extra": ["nhat", 0.05], "lock": ["cua", INF], "plank": ["keo", INF], "pane": ["xoay", INF]}


## Phần thêm vào lựa chọn phím F của một vật có {"t", "node"}.
static func item(it: Dictionary, feet: Vector3) -> Dictionary:
	if not ITEM.has(str(it["t"])):
		return {}
	var row: Array = ITEM[str(it["t"])]
	var out := {"do": row[0]}
	var n: Variant = it.get("node")
	if is_instance_valid(n) and n is Node3D:
		out["node"] = n
		var p := (n as Node3D).global_position
		out["pt"] = Vector3(p.x, feet.y + 1.10, p.z) if float(row[1]) == INF else p + Vector3(0, float(row[1]), 0)
	return out
