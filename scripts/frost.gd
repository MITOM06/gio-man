class_name Frost
extends Ruins
## Khu tuyết (ROADMAP AB2): ba tàu lớn mắc kẹt trong băng trên Đảo Băng Nguyên và hai ngôi đền trong tuyết
## trên Đảo Tuyết Sơn, Hòn Thông Trắng. Vào được boong / hầm / khoang, có nhật ký, rương, chìa khoá, ván giấu,
## dấu chân, đài quan sát phải trèo mới lên được. Dùng lại đồ nghề dựng hình của ruins.gd (tường đá, dốc,
## cửa, lửa, va chạm, gộp mesh); dựng khi tới gần, huỷ khi đi xa.
##
## Lưu: Game.frost = {id: [cờ]}: "seen", "n0"/"n1" (đã đọc ghi chép), "key", "solved", "chest", "relic",
## "sold", "extra" (hốc giấu thêm), "done"; khoá "_all" = đã nhận thưởng khám phá hết.

const FROST_GOLD := 4000         # khám phá hết cả năm nơi
const EXTRA_GOLD := 450          # hốc giấu thêm ở đền
const ICE_SEE := 260.0           # trên tàu: thấy cột buồm tàu kẹt từ xa

## isl: đảo đặt; at: vị trí cục bộ trên đảo (tàu nằm trên mặt băng phẳng); turn: hướng (độ); r: bán kính chừa đất.
const PLACES := {
	"tau_bach_nhan": {"name": "Tàu Bạch Nhạn kẹt băng", "kind": "ship_a", "isl": "bang_nguyen", "at": Vector2(-165, 205), "turn": 62.0, "r": 22.0,
		"gold": 1600, "relic": "La bàn bạc đóng băng", "relic_gold": 1200, "coast": true,
		"notes": [["Sổ kho trong hầm", [
				"Ngày thứ mười chín kẹt trong băng. Than còn một nửa, mỡ cá voi còn ba thùng. Thuyền trưởng khoá khoang lại và giấu chìa sau đống thùng cuối hầm, sợ có người làm loạn.",
				"Đêm nào cũng nghe băng ép vào mạn tàu, như có ai gõ xin vào."]],
			["Nhật ký thuyền trưởng", [
				"Ta đã lên đền trên núi tuyết phía tây. Ba bát lửa ở đó chỉ nghe đúng thứ tự: bát phía tây, rồi bát phía đông, sau cùng bát trước cửa trong.",
				"Nếu ai đọc được, chiếc la bàn trong rương là của con gái ta."]]]},
	"tau_gau_bien": {"name": "Tàu săn cá voi Gấu Biển", "kind": "ship_b", "isl": "bang_nguyen", "at": Vector2(185, 300), "turn": -38.0, "r": 19.0,
		"gold": 1400, "relic": "Răng kình khắc hải đồ", "relic_gold": 1000, "coast": true,
		"notes": [["Sổ của thợ mộc", [
				"Băng xé toạc mạn trái. Chúng tôi dọn xuống nửa sau. Phần lương thưởng tôi đã đóng ván giấu ở khoang mũi, sau tấm ván có hai đinh mới.",
				"Ai về được thì chia cho vợ con anh em."]],
			["Vết dao khắc trên sàn boong", [
				"Đền Gió Lạnh, đảo thông trắng phía đông. Ba người đá: khi cả ba quay lưng lại gió ngoài cửa mà nhìn vào trong, cửa mới mở."]]]},
	"tau_kim_quy": {"name": "Thương thuyền Kim Quy chìm trong băng", "kind": "ship_c", "isl": "bang_nguyen", "at": Vector2(-85, 500), "turn": 148.0, "r": 26.0,
		"gold": 1200, "relic": "Đồng hồ cát pha lê", "relic_gold": 1300, "coast": true,
		"notes": [["Bảng phân ca trên boong", [
				"Người gác đài quan sát ghi sổ trên đó. Đừng ai leo lên khi gió to: thang đóng băng trơn lắm."]],
			["Sổ người gác đài", [
				"Từ trên này tôi thấy rõ đống lều cháy phía trước mũi tàu, chỗ anh Ba Lữ chôn rương hàng trước khi đi tìm đường.",
				"Anh ấy không quay lại. Dấu chân của anh ấy dừng ở đó."]]]},
	"den_suong": {"name": "Đền Sương Giá", "kind": "temple_a", "isl": "tuyet_son", "r": 20.0,
		"gold": 2000, "relic": "Chuông bạc Sương Giá", "relic_gold": 2200, "puzzle": true,
		"notes": [["Bia đá phủ tuyết", [
				"Người Sóng Đá đi mãi về phương bắc thì gặp nước đứng yên. Họ dựng đền để xin biển thức dậy mỗi mùa.",
				"Lửa phải đi đúng đường của người giữ đền. Người đi biển xa từng biết đường ấy."]]]},
	"den_gio": {"name": "Đền Gió Lạnh", "kind": "temple_b", "isl": "thong_trang", "r": 20.0,
		"gold": 1800, "relic": "Ngọc lạnh trăm năm", "relic_gold": 2000, "puzzle": true,
		"notes": [["Bia đá trước đền gió", [
				"Gió Lạnh ngủ trong đền. Ba người giữ gió phải cùng làm một việc thì cửa trong mới mở.",
				"Sau lớp băng mỏng là phần của người đến sau."]]]},
}
const IDS := ["tau_bach_nhan", "tau_gau_bien", "tau_kim_quy", "den_suong", "den_gio"]

## Chỗ đã chọn: id -> {pos (toàn cục), yaw, isl}. Đảo ghi lúc dựng.
static var places := {}


# ================= Chọn chỗ =================

## Gọi từ Island.setup trước khi dựng địa hình: chừa chỗ, san nền cho đền.
static func plan(isl: Island) -> void:
	var iid := str(isl.def.get("id", ""))
	for id: String in IDS:
		var s: Dictionary = PLACES[id]
		if str(s["isl"]) != iid:
			continue
		var r := float(s["r"])
		var c := Vector2.ZERO
		var yaw := 0.0
		var y := Island.ICE_Y
		if s.has("at"):
			c = s["at"]
			yaw = deg_to_rad(float(s["turn"]))
		else:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(id)
			var best := 1e9
			for i in 700:
				var a := rng.randf() * TAU
				var q := Vector2.from_angle(a) * rng.randf_range(0.12, 0.62) * isl.rim(a)
				if isl._is_blocked(q, 18.0):
					continue
				var lo := 1e9
				var hi := -1e9
				var sum := 0.0
				for k in 17:
					var p := q + (Vector2.from_angle(TAU * k / 8.0) * (13.0 if k < 8 else 7.0) if k < 16 else Vector2.ZERO)
					var h := isl.height_local(p.x, p.y)
					lo = minf(lo, h)
					hi = maxf(hi, h)
					sum += h
				if lo < 2.4:
					continue
				var score := hi - lo + absf(sum / 17.0 - 8.0) * 0.08
				if score < best:
					best = score
					c = q
					y = sum / 17.0
			if best > 1e8:
				push_warning("Frost: không tìm được chỗ cho %s" % id)  # no-tr
				places.erase(id)
				continue
			# Cửa đền quay ra phía thấp (dốc bậc không đâm vào sườn đồi).
			var low := 1e9
			for k2 in 8:
				var a2 := TAU * k2 / 8.0
				var h2 := isl.height_local(c.x + sin(a2) * 24.0, c.y + cos(a2) * 24.0)
				if h2 < low:
					low = h2
					yaw = a2
			isl._flats.append([c, 30.0, y])
		isl.built_spots.append([c, r])
		isl._blocked.append([c, r + 2.0])
		places[id] = {"pos": Vector3(isl.position.x + c.x, y, isl.position.z + c.y), "yaw": yaw, "isl": iid}


# ================= Tiến độ =================

static func fflags(id: String) -> Array:
	var v: Variant = Game.frost.get(id, [])
	return v if v is Array else []


static func fhas(id: String, f: String) -> bool:
	return fflags(id).has(f)


static func seen_count() -> int:
	var n := 0
	for id: String in IDS:
		if fhas(id, "seen"):
			n += 1
	return n


static func complete(id: String) -> bool:
	if not (fhas(id, "seen") and fhas(id, "chest")):
		return false
	for k in (PLACES[id]["notes"] as Array).size():
		if not fhas(id, "n%d" % k):
			return false
	return true


static func complete_count() -> int:
	var n := 0
	for id: String in IDS:
		if complete(id):
			n += 1
	return n


## Dọn dữ liệu nạp từ save (save cũ không có khoá này: {}).
static func clean_save(v: Variant) -> Dictionary:
	var out := {}
	if not v is Dictionary:
		return out
	for k: Variant in (v as Dictionary):
		var key := str(k)
		var arr: Variant = (v as Dictionary)[k]
		if (PLACES.has(key) or key == "_all") and arr is Array:
			var fl: Array = []
			for f: Variant in (arr as Array):
				if not fl.has(str(f)):
					fl.append(str(f))
			out[key] = fl
	return out


func _flag(id: String, f: String) -> void:
	var fl := fflags(id).duplicate()
	if fl.has(f):
		return
	fl.append(f)
	Game.frost[id] = fl


# ================= Vòng lặp =================

func setup(w: Node) -> void:
	world = w
	name = "Frost"


func _process(delta: float) -> void:
	if world == null:
		return
	_t += delta
	for id: String in _live:
		for fi: Dictionary in (_live[id]["fires"] as Array):
			var lt: OmniLight3D = fi["light"]
			if is_instance_valid(lt) and (fi["node"] as Node3D).visible:
				lt.light_energy = float(fi["e"]) * (0.85 + 0.15 * sin(_t * 11.0 + float(fi["k"])) * sin(_t * 7.3 + float(fi["k"]) * 2.0))
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	var p: Vector3 = world.call("focus_position")
	var on_foot: bool = not bool(world.call("player_aboard"))
	var built := false
	for id: String in IDS:
		if not places.has(id):
			continue
		var sp: Vector3 = places[id]["pos"]
		var d := Vector2(p.x - sp.x, p.z - sp.z).length()
		if d < LOAD_R and not _live.has(id) and not built:
			_build(id)
			built = true
		elif d > FREE_R and _live.has(id):
			_free(id)
		if not fhas(id, "seen"):
			var reach := SEE_FOOT if on_foot or not bool(PLACES[id].get("coast", false)) else ICE_SEE
			if d < reach:
				_flag(id, "seen")
				_say(tr("Phát hiện nơi bí ẩn trong băng tuyết: %s (%d/%d). Đã ghi lên hải đồ.") % [tr(str(PLACES[id]["name"])), seen_count(), IDS.size()])
				Sfx.play("bell", null, -10.0)
				Game.save_game()
	if bool(world.call("at_port")):
		_sell_frost()


func _sell_frost() -> void:
	var n := 0
	var g := 0
	for id: String in IDS:
		if fhas(id, "relic") and not fhas(id, "sold"):
			_flag(id, "sold")
			n += 1
			g += int(PLACES[id]["relic_gold"])
	if n == 0:
		return
	Game.add_gold(g)
	Sfx.play("coin")
	_say(tr("Thương hội mua %d món đồ tìm được trong băng: +%s vàng.") % [n, HUD.fmt(g)])
	Game.save_game()


# ================= Tương tác =================

func foot_option(p: Vector3) -> Dictionary:
	var best := {}
	var bd := 1e9
	for id: String in _live:
		var root: Node3D = _live[id]["root"]
		if Vector2(p.x - root.global_position.x, p.z - root.global_position.z).length() > 40.0:
			continue
		var items: Array = _live[id]["items"]
		for i in items.size():
			var it: Dictionary = items[i]
			if not _usable(id, it):
				continue
			var at := root.global_transform * (it["at"] as Vector3)
			var d := p.distance_to(at)
			var rr := float(it.get("r", 1.9))
			if d >= rr or d >= bd or not _seen_line(root, p + Vector3(0, 1.1, 0), at):
				continue
			bd = d
			best = {"type": "frost", "site": id, "idx": i, "dist": d, "radius": rr, "text": _text(id, it)}
	return best


## Không với tay xuyên vách / sàn.
func _seen_line(root: Node3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return root.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _usable(id: String, it: Dictionary) -> bool:
	match str(it["t"]):
		"chest":
			return not fhas(id, "chest") and (fhas(id, "solved") or not bool(it.get("locked", false)))
		"dig":
			return not fhas(id, "chest") and fhas(id, "n1")
		"key":
			return not fhas(id, "key")
		"lock", "plank":
			return not fhas(id, "solved")
		"brazier":
			return not fhas(id, "solved") and not (_st(id)["seq"] as Array).has(int(it["i"]))
		"statue":
			return not fhas(id, "solved")
		"extra":
			return not fhas(id, "extra")
		"pane":
			return not fhas(id, "pane")
	return true


func _text(id: String, it: Dictionary) -> String:
	match str(it["t"]):
		"note":
			return tr("[F] Đọc: %s") % tr(str((PLACES[id]["notes"] as Array)[int(it["n"])][0]))
		"chest":
			return tr("[F] Mở rương")
		"dig":
			return tr("[F] Đào chỗ lều cháy")
		"key":
			return tr("[F] Lấy chìa khoá")
		"lock":
			return tr("[F] Mở khoá khoang") if fhas(id, "key") else tr("[F] Thử mở cửa khoang")
		"plank":
			return tr("[F] Cạy tấm ván đinh mới")
		"brazier":
			return tr("[F] Thắp lửa")
		"statue":
			return tr("[F] Xoay tượng")
		"extra":
			return tr("[F] Bới đống đá phủ băng")
		"pane":
			return tr("[F] Đập lớp băng mỏng")
		"up":
			return tr("[F] Leo thang dây lên")
		"down":
			return tr("[F] Leo thang xuống")
	return ""


func use(id: String, idx: int) -> void:
	if not _live.has(id):
		return
	var items: Array = _live[id]["items"]
	if idx < 0 or idx >= items.size():
		return
	var it: Dictionary = items[idx]
	if not _usable(id, it):
		return
	var root: Node3D = _live[id]["root"]
	match str(it["t"]):
		"note":
			_read_note(id, int(it["n"]))
		"chest", "dig":
			_take(id, it)
		"key":
			_flag(id, "key")
			(it["node"] as Node3D).queue_free()
			Sfx.play("coin")
			_say(tr("Lấy được chìa khoá khoang thuyền trưởng."))
			Game.save_game()
		"lock":
			if fhas(id, "key"):
				_open(id, tr("Chìa vặn ken két, cửa khoang trượt ra."))
			else:
				_say(tr("Cửa khoang khoá chặt. Chắc chìa khoá được giấu đâu đó trên tàu."))
		"plank":
			_open(id, tr("Tấm ván bung ra, sau nó là một ngăn giấu."))
		"brazier":
			_brazier(id, it)
		"statue":
			_turn(id, it)
		"extra":
			_flag(id, "extra")
			Game.add_gold(EXTRA_GOLD)
			Sfx.play("coin")
			(it["node"] as Node3D).visible = false
			_say(tr("Dưới lớp băng có một túi tiền cũ: +%s vàng.") % HUD.fmt(EXTRA_GOLD))
			Game.save_game()
		"pane":
			_flag(id, "pane")
			(it["node"] as Node3D).visible = false
			(it["shape"] as CollisionShape3D).disabled = true
			Sfx.play("creak2", (it["node"] as Node3D).global_position, -2.0)
			_say(tr("Lớp băng vỡ vụn, lộ ra một hốc tối."))
			Game.save_game()
		"up", "down":
			var ch: PlayerCharacter = world.get("character")
			var a := root.global_transform * (it["a"] as Vector3)
			var b := root.global_transform * (it["b"] as Vector3)
			var over := root.global_transform * (it["over"] as Vector3)
			if str(it["t"]) == "up":
				ch.start_climb(a, b, "tower", false, {"over": over})
			else:
				ch.climb_over_down(a, b, {"over": over})


func _read_note(id: String, k: int) -> void:
	var first := not fhas(id, "n%d" % k)
	_flag(id, "n%d" % k)
	Game.save_game()
	var note: Array = (PLACES[id]["notes"] as Array)[k]
	var hud: Node = world.get("hud")
	var after := func() -> void:
		if first:
			_finish(id)
	if str(hud.get("modal")) == "":
		hud.call("show_dialogue", str(note[0]), note[1], after)
	else:
		after.call()


func _take(id: String, it: Dictionary) -> void:
	_flag(id, "chest")
	_flag(id, "relic")
	var n: Node3D = it.get("node")
	if is_instance_valid(n):
		n.queue_free()
	var s: Dictionary = PLACES[id]
	var g := int(float(s["gold"]) * (1.0 + Mates.bonus("loot")))
	Game.add_gold(g)
	Sfx.play("chest_open")
	Sfx.play("coin")
	_say(tr("Mở rương ở %s: +%s vàng và «%s» (bán cho thương hội ở bất kỳ cảng nào).") % [tr(str(s["name"])), HUD.fmt(g), tr(str(s["relic"]))])
	match str(s["kind"]):
		"ship_a":
			var cap := int(Gadgets.HEALS["thuoc"]["max"])
			Game.kit["thuoc"] = mini(cap, Gadgets.count("thuoc") + 2)
			_say(tr("Trong rương còn hai lọ thuốc bổ."))
		"ship_c":
			world.call("maybe_map_piece", 1.0)
	_finish(id)
	Game.save_game()


func _finish(id: String) -> void:
	if not complete(id) or fhas(id, "done"):
		return
	_flag(id, "done")
	_say(tr("Đã khám phá hết %s (%d/%d nơi trong băng tuyết).") % [tr(str(PLACES[id]["name"])), complete_count(), IDS.size()])
	if complete_count() >= IDS.size() and not fhas("_all", "done"):
		_flag("_all", "done")
		Game.add_gold(FROST_GOLD)
		_say(tr("Đã lục hết bí mật của Băng Hải: +%s vàng.") % HUD.fmt(FROST_GOLD))
	Game.save_game()


func _open(id: String, line: String) -> void:
	_flag(id, "solved")
	_state.erase(id)
	_say(line)
	Sfx.play("creak1", null, -2.0)
	_open_doors(id, false)
	Game.save_game()


func _brazier(id: String, it: Dictionary) -> void:
	var seq: Array = _st(id)["seq"]
	var i := int(it["i"])
	seq.append(i)
	_fire_on(id, i, true)
	Sfx.play("fire", (it["node"] as Node3D).global_position, -6.0)
	for k in seq.size():
		if int(seq[k]) != k:        # bát 0 = tây, 1 = đông, 2 = trước cửa trong
			seq.clear()
			_say(tr("Gió thổi tắt cả ba bát: thứ tự chưa đúng."))
			for k2 in 3:
				_fire_on(id, k2, false)
			return
	if seq.size() >= 3:
		_open(id, tr("Ba ngọn lửa cùng bùng lên. Cửa trong của đền từ từ hạ xuống."))


func _turn(id: String, it: Dictionary) -> void:
	var rot: Array = _st(id)["rot"]
	var i := int(it["i"])
	rot[i] = (int(rot[i]) + 1) % 4
	var pv: Node3D = it["node"]
	pv.create_tween().tween_property(pv, "rotation:y", pv.rotation.y + PI * 0.5, 0.6).set_trans(Tween.TRANS_SINE)
	Sfx.play("creak1", pv.global_position, -4.0)
	for k in 3:
		if int(rot[k]) != 2:        # 2 = nhìn vào trong, quay lưng ra cửa
			return
	_open(id, tr("Ba người giữ gió cùng nhìn vào trong. Cửa đá hạ xuống."))


# ================= Hải đồ =================

func draw_map(ci: CanvasItem, c: Vector2, origin: Vector2, scale_m: float, rad: float, big: bool, font: Font) -> void:
	for id: String in IDS:
		if not fhas(id, "seen") or not places.has(id):
			continue
		var sp: Vector3 = places[id]["pos"]
		var v := (Vector2(sp.x, sp.z) - origin) / scale_m
		if absf(v.x) > rad - 5.0 or absf(v.y) > rad - 5.0:
			continue
		var at := c + v
		var col := Color(1.0, 0.82, 0.35) if complete(id) else Color(0.62, 0.86, 1.0)
		var ink := Color(0.05, 0.10, 0.18)
		ci.draw_circle(at, 8.5, ink)
		if str(PLACES[id]["kind"]).begins_with("ship"):
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-7, 1), at + Vector2(7, 1), at + Vector2(3, 6), at + Vector2(-3, 6)]), col)
			ci.draw_line(at + Vector2(0, 1), at + Vector2(0, -7), col, 2.0)
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(1, -7), at + Vector2(6, -2), at + Vector2(1, -2)]), col)
		else:
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-7, -1), at + Vector2(0, -7), at + Vector2(7, -1)]), col)
			ci.draw_rect(Rect2(at + Vector2(-5, 0), Vector2(3, 6)), col)
			ci.draw_rect(Rect2(at + Vector2(2, 0), Vector2(3, 6)), col)
	if big and seen_count() > 0:
		var p := Vector2(16, 38)     # góc trên trái của hải đồ (ci là khung bản đồ)
		var line := tr("Bí mật Băng Hải: đã tìm thấy %d/%d · khám phá hết %d") % [seen_count(), IDS.size(), complete_count()]
		ci.draw_string_outline(font, p, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.9))
		ci.draw_string(font, p, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.75, 0.90, 1.0))
		for id2: String in IDS:
			if not fhas(id2, "seen"):
				continue
			p.y += 17.0
			var nm := ("✓ " if complete(id2) else "• ") + tr(str(PLACES[id2]["name"]))
			var col2 := Color(1.0, 0.82, 0.35) if complete(id2) else Color(0.86, 0.90, 0.95)
			ci.draw_string_outline(font, p, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.9))
			ci.draw_string(font, p, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col2)


# ================= Dựng hình =================

static func _m_snow() -> Material:
	return GeoKit.flat("frost_snow", Color(0.86, 0.89, 0.95), 0.95)


static func _m_ice() -> Material:
	return GeoKit.flat("frost_ice", Color(0.55, 0.76, 0.90), 0.12)


static func _m_sail() -> Material:
	return GeoKit.flat("frost_sail", Color(0.62, 0.60, 0.53), 0.95, 0.0, 0.0, true)


static func _m_sack() -> Material:
	return GeoKit.flat("frost_sack", Color(0.34, 0.24, 0.14), 0.9)


static func _m_print() -> Material:
	return GeoKit.flat("frost_print", Color(0.34, 0.42, 0.55), 1.0)


func _build(id: String) -> void:
	var t0 := Time.get_ticks_usec()
	var sp: Dictionary = places[id]
	_id = id
	_isl = null
	for isl: Island in world.get("islands"):
		if str(isl.def["id"]) == str(sp["isl"]):
			_isl = isl
	_root = Node3D.new()
	_root.name = "Frost_" + id
	add_child(_root)
	_root.global_transform = Transform3D(Basis(Vector3.UP, float(sp["yaw"])), sp["pos"])
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	_root.add_child(_body)
	_b = GeoKit.Batch.new()
	_sm = GeoKit.Batch.new()
	_L = {"root": _root, "body": _body, "items": [], "doors": [], "fires": []}
	_state.erase(id)      # câu đố dở dang làm lại từ đầu (đền gió đặt góc tượng ban đầu khi dựng)
	match str(PLACES[id]["kind"]):
		"ship_a":
			_b_ship_a()
		"ship_b":
			_b_ship_b()
		"ship_c":
			_b_ship_c()
		"temple_a":
			_b_hall(false)
		"temple_b":
			_b_hall(true)
	GeoKit.defer_begin()      # tangent tính ở luồng phụ, mesh hiện sau vài khung: tới gần khỏi khựng
	_b.flush(_root, "Frost", VIS, true)
	_sm.flush(_root, "FrostDetail", 260.0, false)
	GeoKit.defer_stop()
	_live[id] = _L
	_obs_done[id] = true
	if fhas(id, "solved"):
		_open_doors(id, true)
		for fi: Dictionary in (_L["fires"] as Array):
			(fi["node"] as Node3D).visible = true
	_root = null
	_body = null
	_isl = null
	build_ms_max = maxf(build_ms_max, (Time.get_ticks_usec() - t0) / 1000.0)


func _lamp(pos: Vector3, col: Color, energy := 1.1, rng := 9.0) -> void:
	var lt := OmniLight3D.new()
	lt.light_color = col
	lt.light_energy = energy
	lt.omni_range = rng
	lt.shadow_enabled = false
	lt.distance_fade_enabled = true
	lt.distance_fade_begin = 60.0
	lt.distance_fade_length = 20.0
	lt.position = pos
	_root.add_child(lt)


func _barrel(pos: Vector3, s := 1.0) -> void:
	var wood := Settlement.m_old()
	_b.cyl(wood, pos, pos + Vector3(0, 1.0 * s, 0), 0.38 * s, 0.38 * s, 9)
	for y: float in [0.2, 0.8]:
		_sm.cyl(Settlement.m_iron(), pos + Vector3(0, y * s, 0), pos + Vector3(0, (y + 0.07) * s, 0), 0.40 * s, 0.40 * s, 9, false)
	_cyl_col(pos, 0.4 * s, 1.0 * s)


func _crate(pos: Vector3, s: float, yaw := 0.0) -> void:
	_box(Settlement.m_wood(), Vector3(s, s, s), pos + Vector3(0, s * 0.5, 0), yaw)
	_box(Settlement.m_dark(), Vector3(s + 0.02, 0.07, s + 0.02), pos + Vector3(0, s * 0.5, 0), yaw, false, 0.01, true)


## Ghi chép: thùng kê, tờ giấy / cuốn sổ trên mặt; đứng ở phía `stand` mà đọc.
func _note(pos: Vector3, k: int, stand: Vector3) -> void:
	_crate(pos, 0.6, 0.3)
	_b.box(_m_snow(), Vector3(0.34, 0.03, 0.26), Transform3D(Basis(Vector3.UP, 0.7), pos + Vector3(0, 0.63, 0)), 0.0)
	for j in 3:
		_sm.box(_m_ink(), Vector3(0.22, 0.004, 0.02), Transform3D(Basis(Vector3.UP, 0.7), pos + Vector3(0, 0.648, -0.06 + j * 0.06)), 0.0)
	_item("note", pos + stand + Vector3(0, 0.9, 0), {"n": k, "r": 1.8})


func _fchest(pos: Vector3, yaw: float, stand: Vector3, locked := false) -> void:
	if fhas(_id, "chest"):
		return
	var n := Island.chest_node()
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * 1.1
	_root.add_child(n)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.9, 0.7, 0.6)
	cs.shape = bs
	cs.position.y = 0.35
	body.add_child(cs)
	n.add_child(body)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.82, 0.35)
	glow.light_energy = 1.0
	glow.omni_range = 4.0
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 60.0
	glow.position = Vector3(0, 1.2, 0)
	n.add_child(glow)
	_item("chest", pos + stand + Vector3(0, 0.9, 0), {"node": n, "locked": locked, "r": 1.9})


## Vệt dấu chân trên tuyết từ a tới b (chỉ là hình).
func _trail(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var n := int(d.length() / 0.75)
	var yaw := atan2(d.x, d.z)
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	for i in n:
		var p := a + d * (float(i) / maxf(1.0, n)) + side * (0.16 if i % 2 == 0 else -0.16) + side * sin(i * 0.35) * 0.3
		p.y = _gy(p.x, p.z) + 0.012
		_sm.box(_m_print(), Vector3(0.14, 0.012, 0.3), Transform3D(Basis(Vector3.UP, yaw), p), 0.0)


## Lều cháy bỏ lại: hố lửa nguội, cọc gãy, xe trượt.
func _burnt_camp(c: Vector3) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		_rock(c + Vector3(cos(a) * 0.8, 0.0, sin(a) * 0.8), 0.17, i, false)
	_b.cyl(_m_ink(), c, c + Vector3(0, 0.035, 0), 0.66, 0.62, 11)     # tro than tròn
	var dark := Settlement.m_dark()
	_b.beam(dark, c + Vector3(-2.2, 0.0, -1.6), c + Vector3(-1.5, 1.5, -1.3), 0.1, 0.1)
	_cyl_col(c + Vector3(-1.85, 0, -1.45), 0.2, 1.4)
	_b.beam(dark, c + Vector3(-1.2, 0.05, 1.8), c + Vector3(1.0, 0.1, 2.2), 0.1, 0.1)
	for sx: float in [-0.35, 0.35]:
		_b.beam(Settlement.m_old(), c + Vector3(2.2 + sx, 0.08, -1.4), c + Vector3(2.2 + sx, 0.08, 0.7), 0.08, 0.14)
	_box(Settlement.m_wood(), Vector3(0.9, 0.3, 1.5), c + Vector3(2.2, 0.3, -0.4))


## Cụm băng nhọn đẩy quanh mạn tàu (có va chạm).
func _ice_ridge(c: Vector3, n: int, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in n:
		var p := c + Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-2.4, 2.4))
		var s := rng.randf_range(0.6, 1.3)
		var bs := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4))
		_b.box(_m_ice(), Vector3(s * 0.9, s * 1.6, s * 0.45), Transform3D(bs, p + Vector3(0, s * 0.35, 0)), 0.12)
		_cyl_col(p, s * 0.45, s * 1.1)


# ---------- Thân tàu kẹt băng (dọc trục Z, +Z = mũi, mặt băng ở y = 0) ----------

static func _hw(z: float, length: float, w: float) -> float:
	var t := z / (length * 0.5)
	if t > 0.3:
		return w * (1.0 - 0.86 * pow((t - 0.3) / 0.7, 2.0))
	if t < -0.6:
		return w * (1.0 - 0.25 * pow((-t - 0.6) / 0.4, 2.0))
	return w


static func _inside(list: Array, side: float, z: float) -> bool:
	for g: Array in list:
		if float(g[0]) == side and z > float(g[1]) and z < float(g[2]):
			return true
	return false


## breach: [[mạn, z0, z1]] lỗ toác sát băng (đi vào hầm được); gaps: chỗ hở lan can; hatch: Vector2(z0, z1) miệng hầm.
func _hull(length: float, w: float, h: float, breach: Array, gaps: Array, hatch := Vector2.ZERO) -> void:
	var wood := Settlement.m_old()
	var dark := Settlement.m_dark()
	var plank := Settlement.m_wood()
	var cuts: Array = []
	var z := -length * 0.5
	while z < length * 0.5 - 1.2:
		cuts.append(z)
		z += 2.6
	cuts.append(length * 0.5)
	for g: Array in breach + gaps:
		cuts.append(float(g[1]))
		cuts.append(float(g[2]))
	if hatch != Vector2.ZERO:
		cuts.append(hatch.x)
		cuts.append(hatch.y)
	cuts.sort()
	for i in cuts.size() - 1:
		var z0: float = cuts[i]
		var z1: float = cuts[i + 1]
		if z1 - z0 < 0.05:
			continue
		var zm := (z0 + z1) * 0.5
		var w0 := _hw(z0, length, w)
		var w1 := _hw(z1, length, w)
		for s: float in [-1.0, 1.0]:
			var a := Vector3(s * w0, 0, z0)
			var b := Vector3(s * w1, 0, z1)
			var bot := h - 0.35 if _inside(breach, s, zm) else -0.5
			var top := h if _inside(gaps, s, zm) else h + 1.0
			var bs := BoxShape3D.new()
			bs.size = Vector3(0.36, top - bot, a.distance_to(b) + 0.04)
			var up := Vector3(0, (top + bot) * 0.5, 0)
			_col(bs, GeoKit.beam_xf(a + up, b + up))
			var y := bot
			var k := 0
			while y < top - 0.02:
				var sh := minf(0.45, top - y)
				var yy := Vector3(0, y + sh * 0.5, 0)
				_b.box(wood if k % 4 != 1 else dark, Vector3(0.38 + (0.04 if k % 2 == 0 else 0.0), sh - 0.02, a.distance_to(b) + 0.04), GeoKit.beam_xf(a + yy, b + yy), 0.03)
				y += sh
				k += 1
			var cap := Vector3(0, top + 0.05, 0)
			_b.beam(dark, a + cap, b + cap, 0.5, 0.1)
			if i % 2 == 0:
				_sm.beam(_m_snow(), a + cap + Vector3(0, 0.08, 0), b + cap + Vector3(0, 0.08, 0), 0.4, 0.09)
			var out := Vector3(s * 0.3, 0, 0)
			for j in 3:
				var q := a.lerp(b, 0.2 + j * 0.3) + out + Vector3(0, top - 0.02, 0)
				_sm.cyl(_m_ice(), q, q - Vector3(0, 0.25 + float((i + j * 3) % 4) * 0.14, 0), 0.06, 0.0, 5, false)
		# Sàn boong (chừa miệng hầm)
		var wd := (w0 + w1) * 0.5
		var in_hatch := hatch != Vector2.ZERO and zm > hatch.x and zm < hatch.y
		if in_hatch:
			for s2: float in [-1.0, 1.0]:
				_box(plank, Vector3(wd - 1.15, 0.3, z1 - z0), Vector3(s2 * (1.15 + (wd - 1.15) * 0.5), h - 0.15, zm), 0.0, true, 0.02)
		else:
			_box(plank, Vector3(wd * 2.0, 0.3, z1 - z0), Vector3(0, h - 0.15, zm), 0.0, true, 0.02)
		var px := -wd + 0.6
		while px < wd - 0.3:
			if not (in_hatch and absf(px) < 1.2):
				_sm.box(_m_ink(), Vector3(0.03, 0.006, z1 - z0), Transform3D(Basis(), Vector3(px, h + 0.004, zm)), 0.0)
			px += 0.6
		if i % 3 == 1:
			_sm.box(_m_snow(), Vector3(1.1, 0.02, z1 - z0 - 0.3), Transform3D(Basis(), Vector3((wd - 0.8) * (1.0 if i % 2 == 0 else -1.0), h + 0.012, zm)), 0.0)
	# Vách đuôi, vách mũi
	for e: float in [-0.5, 0.5]:
		var ez := e * length
		var ew := _hw(ez, length, w)
		_box(dark, Vector3(ew * 2.0 + 0.36, h + 1.5, 0.36), Vector3(0, (h + 1.0 - 0.5) * 0.5, ez), 0.0, true, 0.05)
	_b.beam(dark, Vector3(0, h + 0.7, length * 0.5), Vector3(0, h + 3.2, length * 0.5 + 4.5), 0.3, 0.3)      # xà mũi
	if hatch != Vector2.ZERO:
		# Cầu thang xuống hầm: đỉnh ở phía đuôi (hatch.x), chân ở hatch.x + 4.6
		_ramp(plank, Vector3(0, 0.0, hatch.x + 4.6), Vector3(0, h, hatch.x), 2.0, 0.3, false)
		var steps := 9
		for k2 in steps:
			var f := (k2 + 0.5) / steps
			_sm.box(dark, Vector3(1.9, 0.07, 0.16), Transform3D(Basis(), Vector3(0, h * f + 0.03, hatch.x + 4.6 * (1.0 - f))), 0.01)
		for s3: float in [-1.0, 1.0]:
			_box(dark, Vector3(0.1, 0.8, hatch.y - hatch.x), Vector3(s3 * 1.2, h + 0.4, (hatch.x + hatch.y) * 0.5), 0.0, true, 0.02)
		_box(dark, Vector3(2.5, 0.8, 0.1), Vector3(0, h + 0.4, hatch.y + 0.05), 0.0, true, 0.02)


func _mast(z: float, h: float, top: float, torn: bool) -> void:
	var dark := Settlement.m_dark()
	_b.cyl(dark, Vector3(0, -0.2, z), Vector3(0, h + top, z), 0.32, 0.2, 10)
	_cyl_col(Vector3(0, -0.2, z), 0.3, h + top + 0.2)
	var yy := h + top * 0.78
	_b.beam(dark, Vector3(-4.2, yy, z + 0.3), Vector3(4.2, yy + 0.5, z + 0.3), 0.16, 0.16)
	_sm.beam(_m_snow(), Vector3(-4.2, yy + 0.12, z + 0.3), Vector3(4.2, yy + 0.62, z + 0.3), 0.14, 0.08)
	for i in 14:
		var x := -3.8 + i * 0.58
		var len := 0.4 + float((i * 7) % 5) * (0.45 if torn else 0.1)
		_b.box(_m_sail(), Vector3(0.56, len, 0.04), Transform3D(Basis(Vector3.BACK, 0.05), Vector3(x, yy + x * 0.06 - len * 0.5, z + 0.36)), 0.0)
		_sm.cyl(_m_ice(), Vector3(x, yy + x * 0.06 - len, z + 0.36), Vector3(x, yy + x * 0.06 - len - 0.3, z + 0.36), 0.04, 0.0, 4, false)


## Thang dây dựng đứng tại (x, z) từ y0 lên y1, mặt thang vuông góc trục `across`.
func _rope_ladder(x: float, z: float, y0: float, y1: float, across: Vector3) -> void:
	var rope := Settlement.m_rope()
	var base := Vector3(x, 0, z)
	for s: float in [-0.3, 0.3]:
		_b.cyl(rope, base + across * s + Vector3(0, y0, 0), base + across * s + Vector3(0, y1 + 0.25, 0), 0.035, 0.035, 5, false)
	var y := y0 + 0.3
	while y < y1:
		_b.beam(Settlement.m_old(), base + across * -0.34 + Vector3(0, y, 0), base + across * 0.34 + Vector3(0, y, 0), 0.07, 0.05)
		y += 0.32


# ---------- Tàu Bạch Nhạn: leo thang dây, xuống hầm lấy chìa, mở khoang thuyền trưởng ----------

func _b_ship_a() -> void:
	var L := 30.0
	var W := 5.0
	var H := 3.1
	_hull(L, W, H, [], [[1.0, 2.4, 4.0]], Vector2(-4.0, -0.4))
	_mast(5.0, H, 13.0, true)
	_mast(-7.0, H, 10.0, true)
	# Thang dây mạn phải
	var lx := W + 0.42
	_rope_ladder(lx, 3.2, 0.0, H, Vector3(0, 0, 1))
	var a := Vector3(lx + 0.12, 0.0, 3.2)
	var b := Vector3(lx, H, 3.2)
	var over := Vector3(W - 0.9, H, 3.2)
	_item("up", Vector3(lx + 0.6, 0.9, 3.2), {"a": a, "b": b, "over": over, "r": 1.6})
	_item("down", over + Vector3(0, 0.9, 0), {"a": a, "b": b, "over": over, "r": 1.4})
	# Khoang thuyền trưởng ở đuôi
	var wood := Settlement.m_dark()
	var z1 := -9.4
	var z0 := -L * 0.5 + 0.2
	var wc := 3.5
	var zc := (z0 + z1) * 0.5
	for s: float in [-1.0, 1.0]:
		_box(wood, Vector3(0.25, 2.6, z1 - z0), Vector3(s * wc, H + 1.3, zc))
		_box(wood, Vector3(wc - 0.7, 2.6, 0.25), Vector3(s * (0.7 + (wc - 0.7) * 0.5), H + 1.3, z1))
		_sm.box(_m_ice(), Vector3(0.04, 0.7, 0.9), Transform3D(Basis(), Vector3(s * (wc + 0.14), H + 1.6, zc)), 0.0)
	_box(wood, Vector3(1.4, 0.4, 0.25), Vector3(0, H + 2.4, z1))
	_box(Settlement.m_old(), Vector3(wc * 2.0 + 0.5, 0.25, z1 - z0 + 0.5), Vector3(0, H + 2.72, zc))
	_b.box(_m_snow(), Vector3(wc * 2.0 + 0.3, 0.16, z1 - z0 + 0.3), Transform3D(Basis(), Vector3(0, H + 2.93, zc)), 0.08)
	_door(Settlement.m_old(), Vector3(1.4, 2.2, 0.14), Vector3(0, H + 1.1, z1 - 0.2), 0.0, Vector3(1.45, 0, 0))
	_item("lock", Vector3(0, H + 0.9, z1 + 0.7), {"r": 1.5})
	_note(Vector3(-2.4, H, -11.6), 1, Vector3(1.0, 0, 0))
	_fchest(Vector3(1.6, H, -13.6), 0.0, Vector3(0, 0, 1.2))
	_box(Settlement.m_wood(), Vector3(1.0, 0.45, 2.1), Vector3(-2.6, H + 0.23, -13.5))       # giường
	_box(Settlement.m_canvas(1), Vector3(0.9, 0.12, 1.5), Vector3(-2.6, H + 0.52, -13.3), 0.0, false, 0.05)
	_lamp(Vector3(0, H + 2.2, -12.0), Color(0.75, 0.86, 1.0), 0.9, 6.0)
	# Hầm: thùng, võng, sổ kho, chìa khoá
	for p: Vector3 in [Vector3(3.9, 0, 9.0), Vector3(3.9, 0, 8.0), Vector3(-4.2, 0, -2.0), Vector3(-4.2, 0, -3.0), Vector3(4.2, 0, -4.0), Vector3(4.2, 0, -9.5), Vector3(3.3, 0, -10.0)]:
		_barrel(p)
	_crate(Vector3(2.6, 0, -12.6), 1.1, 0.4)
	_crate(Vector3(1.3, 0, -13.2), 0.9, -0.2)
	_crate(Vector3(-3.8, 0, 6.6), 0.9, 0.1)
	for hz: float in [-7.0, 2.0]:
		_box(_m_sail(), Vector3(1.0, 0.1, 2.2), Vector3(-3.6, 1.4, hz), 0.0, true, 0.02, true)
		for ez: float in [-1.05, 1.05]:
			_sm.cyl(Settlement.m_rope(), Vector3(-3.6, 1.42, hz + ez), Vector3(-3.6, H - 0.3, hz + ez * 1.25), 0.02, 0.02, 4, false)
	_note(Vector3(-3.0, 0, 8.6), 0, Vector3(1.0, 0, 0))
	if not fhas(_id, "key"):
		var key := Node3D.new()
		key.position = Vector3(3.3, 1.04, -10.0)
		_root.add_child(key)
		var kb := GeoKit.Batch.new()
		var gold := GeoKit.flat("frost_key", Color(1.0, 0.8, 0.3), 0.3, 0.8, 0.5)
		kb.cyl(gold, Vector3(-0.12, 0.02, 0), Vector3(0.14, 0.02, 0), 0.025, 0.025, 6)
		kb.cyl(gold, Vector3(-0.18, 0.0, 0), Vector3(-0.18, 0.04, 0), 0.08, 0.08, 8)
		kb.box(gold, Vector3(0.04, 0.03, 0.1), Transform3D(Basis(), Vector3(0.12, 0.02, 0.05)), 0.0)
		kb.flush(key, "Key", 80.0, false)
		_item("key", Vector3(2.4, 0.9, -10.4), {"node": key, "r": 1.7})
	_lamp(Vector3(0, 2.4, 5.0), Color(1.0, 0.72, 0.45), 0.8, 9.0)
	_lamp(Vector3(0, 2.4, -9.0), Color(0.65, 0.80, 1.0), 0.9, 9.0)
	_ice_ridge(Vector3(-8.0, 0, -2.0), 9, 11)
	_ice_ridge(Vector3(7.8, 0, -10.0), 6, 12)
	_trail(Vector3(lx + 0.8, 0, 4.0), Vector3(16.0, 0, 16.0))
	_burnt_camp(Vector3(17.5, _gy(17.5, 17.5), 17.5))


# ---------- Tàu Gấu Biển: chui qua mạn toác vào hầm, cạy ván giấu, leo thang lên boong ----------

func _b_ship_b() -> void:
	var L := 24.0
	var W := 4.4
	var H := 3.1
	_hull(L, W, H, [[-1.0, -1.5, 3.5]], [], Vector2(-7.0, -3.4))
	_mast(-9.8, H, 11.0, true)
	# Cột buồm trước gãy đổ xuống băng
	_b.cyl(Settlement.m_dark(), Vector3(5.2, 0.35, 2.0), Vector3(14.0, 0.3, 8.0), 0.34, 0.2, 9)
	var fa := Vector3(5.2, 0.3, 2.0)
	var fb := Vector3(14.0, 0.3, 8.0)
	var log_s := BoxShape3D.new()
	log_s.size = Vector3(0.6, 0.6, fa.distance_to(fb))
	_col(log_s, GeoKit.beam_xf(fa, fb))
	# Ván gãy quanh chỗ toác
	for i in 5:
		var q := Vector3(-W - 1.2 - float(i % 3) * 0.6, 0.08, -2.6 + i * 1.6)
		if absf(q.z - 1.0) < 1.2:
			q.x -= 1.6
		_sm.box(Settlement.m_old(), Vector3(0.3, 0.1, 1.6), Transform3D(Basis(Vector3.UP, i * 1.1), q), 0.02)
	# Vách ngăn khoang mũi + tấm ván giấu
	var zb := 5.5
	var wb := _hw(zb, L, W)
	var dark := Settlement.m_dark()
	for s: float in [-1.0, 1.0]:
		_box(dark, Vector3(wb - 0.65, H - 0.3, 0.24), Vector3(s * (0.65 + (wb - 0.65) * 0.5), (H - 0.3) * 0.5, zb))
	_door(Settlement.m_old(), Vector3(1.3, H - 0.3, 0.16), Vector3(0, (H - 0.3) * 0.5, zb), 0.0, Vector3(1.3, 0, 0.22))
	for y: float in [0.9, 2.0]:
		_b.box(_m_ink(), Vector3(0.07, 0.07, 0.02), Transform3D(Basis(), Vector3(-0.45, y, zb - 0.135)), 0.0)
	_item("plank", Vector3(0, 0.9, zb - 0.9), {"r": 1.6})
	_fchest(Vector3(0, 0, 8.4), PI, Vector3(0, 0, -1.2))
	_crate(Vector3(1.6, 0, 7.2), 0.8, 0.5)
	_lamp(Vector3(0, 2.4, 7.5), Color(1.0, 0.8, 0.45), 0.8, 5.0)
	_note(Vector3(2.6, 0, -8.4), 0, Vector3(-1.0, 0, 0))
	for p: Vector3 in [Vector3(-3.0, 0, -9.0), Vector3(-2.2, 0, -10.4), Vector3(3.6, 0, 1.0), Vector3(3.6, 0, 2.0)]:
		_barrel(p)
	_crate(Vector3(2.2, 0, -10.6), 1.0, 0.2)
	_lamp(Vector3(0, 2.4, -6.0), Color(0.65, 0.80, 1.0), 0.9, 9.0)
	_lamp(Vector3(-2.5, 2.2, 1.0), Color(0.75, 0.86, 1.0), 0.8, 7.0)
	# Vết khắc trên sàn boong gần mũi
	for k in 7:
		_sm.box(_m_ink(), Vector3(1.1 if k % 3 != 2 else 0.6, 0.01, 0.05), Transform3D(Basis(Vector3.UP, 0.06 * (k % 2)), Vector3(1.4, H + 0.012, 3.0 + k * 0.18)), 0.0)
	_item("note", Vector3(1.4, H + 0.9, 3.5), {"n": 1, "r": 1.6})
	_crate(Vector3(-2.6, H, 4.0), 0.9, 0.3)
	_barrel(Vector3(2.8, H, -1.0))
	_ice_ridge(Vector3(7.2, 0, -6.0), 8, 21)
	_ice_ridge(Vector3(-2.0, 0, 15.5), 5, 22)
	_trail(Vector3(-W - 0.8, 0, 1.0), Vector3(-15.0, 0, -9.0))
	_burnt_camp(Vector3(-16.5, _gy(-16.5, -10.0), -10.0))


# ---------- Thương thuyền Kim Quy: theo dốc tuyết lên boong, trèo đài quan sát, đào rương ----------

func _b_ship_c() -> void:
	var L := 34.0
	var W := 5.4
	var H := 1.9
	_hull(L, W, H, [], [[1.0, -5.2, -2.8]])
	_ramp(_m_snow(), Vector3(W + 4.4, 0.0, -4.0), Vector3(W + 0.25, H, -4.0), 2.2, 0.5, false)
	_mast(4.0, H, 12.0, false)
	_mast(-6.0, H, 9.0, true)
	# Đài quan sát: sàn phía mũi của cột; mép sàn lùi 0,35 m khỏi người đang leo thang (không lún vào ván)
	var py := H + 7.0
	var dark := Settlement.m_dark()
	_box(Settlement.m_wood(), Vector3(2.4, 0.2, 1.6), Vector3(0, py - 0.1, 6.15), 0.0, true, 0.02)
	_b.beam(dark, Vector3(1.0, py - 1.8, 4.1), Vector3(1.0, py - 0.2, 6.4), 0.16, 0.16)
	_b.beam(dark, Vector3(-1.0, py - 1.8, 4.1), Vector3(-1.0, py - 0.2, 6.4), 0.16, 0.16)
	_b.beam(dark, Vector3(-1.1, py - 1.8, 4.1), Vector3(1.1, py - 1.8, 4.1), 0.14, 0.14)
	for s: float in [-1.0, 1.0]:
		_box(dark, Vector3(0.1, 0.9, 1.6), Vector3(s * 1.15, py + 0.45, 6.15), 0.0, true, 0.02)
	_box(dark, Vector3(2.4, 0.9, 0.1), Vector3(0, py + 0.45, 6.9), 0.0, true, 0.02)
	_rope_ladder(0.0, 4.72, H, py, Vector3(1, 0, 0))
	var a := Vector3(0, H, 4.9)
	var b := Vector3(0, py, 4.8)
	var over := Vector3(0, py, 5.95)
	_item("up", Vector3(0, H + 0.9, 5.4), {"a": a, "b": b, "over": over, "r": 1.6})
	_item("down", over + Vector3(0, 0.9, 0), {"a": a, "b": b, "over": over, "r": 1.2})
	_b.box(_m_snow(), Vector3(0.34, 0.04, 0.26), Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.75, py + 0.03, 6.5)), 0.0)
	_item("note", Vector3(0.65, py + 0.9, 6.4), {"n": 1, "r": 1.3})
	_note(Vector3(-3.2, H, -9.0), 0, Vector3(1.0, 0, 0))
	for p: Vector3 in [Vector3(3.6, H, 8.0), Vector3(-3.8, H, 1.0), Vector3(-3.8, H, 0.0), Vector3(2.8, H, -11.0)]:
		_barrel(p)
	_crate(Vector3(3.0, H, -9.6), 1.2, 0.2)
	_crate(Vector3(-2.0, H, 11.0), 1.0, 0.7)
	_ice_ridge(Vector3(-8.6, 0, 2.0), 12, 31)
	_ice_ridge(Vector3(8.6, 0, 6.0), 7, 32)
	# Lều cháy phía mũi + chỗ đào
	var cz := L * 0.5 + 11.0
	var camp := Vector3(3.0, _gy(3.0, cz), cz)
	_burnt_camp(camp)
	_trail(Vector3(W + 5.2, 0, -3.5), camp + Vector3(1.0, 0, -2.0))
	var dig := camp + Vector3(-2.2, 0, 0.6)
	if fhas(_id, "chest"):
		_b.box(_m_ink(), Vector3(1.3, 0.02, 0.9), Transform3D(Basis(Vector3.UP, 0.3), dig + Vector3(0, 0.02, 0)), 0.0)
	else:
		var mark := Node3D.new()
		mark.position = dig
		_root.add_child(mark)
		var mb := GeoKit.Batch.new()
		for j in 7:
			var q := Vector3(cos(j * 2.4) * 0.09 * j, 0.0, sin(j * 2.4) * 0.07 * j)
			mb.mesh(GeoKit.rock_mesh(j % 6), Transform3D(Basis(Vector3.UP, j * 1.3).scaled(Vector3(0.42, 0.09, 0.36)), q), _m_snow())
		mb.box(_m_ink(), Vector3(0.5, 0.012, 0.34), Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.05, 0.075, 0)), 0.0)
		mb.flush(mark, "Mound", 200.0, false)
		_item("dig", dig + Vector3(0, 0.9, 0), {"node": mark, "r": 1.8})


# ---------- Đền trong tuyết: bậc đá, tiền điện (câu đố), cửa trong, điện trong có rương ----------

func _b_hall(wind: bool) -> void:
	var blk := _m_block()
	var st := _m_stone()
	var r := _range(Vector2(0, -1.0), 8.0, 10.0)
	var F := r.y + 0.02
	var lo := _range(Vector2(0, -1.0), 9.0, 11.0).x - 1.0
	_box(blk, Vector3(16.0, F + 0.6 - lo, 20.0), Vector3(0, (F + 0.6 + lo) * 0.5, -1.0), 0.0, true, 0.08)
	_box(blk, Vector3(13.2, 0.7, 16.0), Vector3(0, F + 0.85, 0.0), 0.0, true, 0.06)
	var T := F + 1.2
	var gz := 15.0
	var gy := minf(_gy(0, gz), F)
	_ramp(blk, Vector3(0, gy, gz), Vector3(0, T, 7.8), 4.4)
	for k in 10:
		var f := (k + 0.5) / 10.0
		_sm.box(st, Vector3(4.5, 0.08, 0.2), Transform3D(Basis(), Vector3(0, lerpf(gy, T, f) + 0.03, lerpf(gz, 7.8, f))), 0.02)
	_L["ramp_z"] = gz
	_L["floor"] = T
	var H := 4.4
	for sx: float in [-1.0, 1.0]:
		_box(st, Vector3(0.8, H, 11.4), Vector3(sx * 5.8, T + H * 0.5, -1.7))
		_box(st, Vector3(4.6, H, 0.8), Vector3(sx * 3.9, T + H * 0.5, 3.8))          # mặt trước, cửa rộng 3,2
		_box(st, Vector3(3.9, H, 0.7), Vector3(sx * 3.45, T + H * 0.5, -3.3))        # vách trước điện trong
		for cz: float in [6.6]:
			_b.cyl(st, Vector3(sx * 4.6, T, cz), Vector3(sx * 4.6, T + 3.9, cz), 0.45, 0.38, 10)
			_cyl_col(Vector3(sx * 4.6, T, cz), 0.45, 3.9)
			_box(st, Vector3(1.1, 0.3, 1.1), Vector3(sx * 4.6, T + 4.05, cz), 0.0, false)
	_box(st, Vector3(3.2, H - 3.2, 0.8), Vector3(0, T + 3.2 + (H - 3.2) * 0.5, 3.8))
	_box(st, Vector3(3.0, H - 3.2, 0.7), Vector3(0, T + 3.2 + (H - 3.2) * 0.5, -3.3))
	_box(st, Vector3(12.4, H, 0.8), Vector3(0, T + H * 0.5, -7.0))
	_door(blk, Vector3(3.0, 3.2, 0.4), Vector3(0, T + 1.6, -3.3), 0.0, Vector3(0, -3.25, 0))
	# Mái ba tầng phủ tuyết
	_box(blk, Vector3(13.4, 0.5, 12.6), Vector3(0, T + H + 0.25, -1.6))
	_box(_m_snow(), Vector3(13.8, 0.3, 13.0), Vector3(0, T + H + 0.62, -1.6), 0.0, false, 0.14)
	_box(st, Vector3(8.6, 1.2, 8.0), Vector3(0, T + H + 1.3, -1.6), 0.0, false, 0.08)
	_box(_m_snow(), Vector3(9.6, 0.35, 9.0), Vector3(0, T + H + 2.05, -1.6), 0.0, false, 0.16)
	_box(st, Vector3(4.4, 1.0, 4.0), Vector3(0, T + H + 2.7, -1.6), 0.0, false, 0.08)
	_box(_m_snow(), Vector3(5.2, 0.3, 4.8), Vector3(0, T + H + 3.3, -1.6), 0.0, false, 0.14)
	_b.cyl(_m_bronze(), Vector3(0, T + H + 3.4, -1.6), Vector3(0, T + H + 4.6, -1.6), 0.35, 0.03, 8)
	for i in 22:
		var x := -6.4 + i * 0.61
		_sm.cyl(_m_ice(), Vector3(x, T + H, 4.75), Vector3(x, T + H - 0.2 - float((i * 5) % 4) * 0.16, 4.75), 0.06, 0.0, 5, false)
	_lamp(Vector3(0, T + 3.6, 0.3), Color(0.70, 0.84, 1.0), 1.0, 11.0)
	_lamp(Vector3(0, T + 3.4, -5.2), Color(1.0, 0.78, 0.45), 0.9, 6.0)
	# Điện trong: rương trên bệ
	_fchest(Vector3(-0.6, T, -5.8), 0.0, Vector3(0, 0, 1.1), true)
	if wind:
		_b_wind(T)
	else:
		_b_braziers(T)
	_stele(Vector3(-5.0, T, 6.4), 0.0, 1.5)
	var si: Dictionary = (_L["items"] as Array).back()
	si["t"] = "note"
	si["n"] = 0
	si["r"] = 1.7
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_id)
	for k2 in 12:
		var an := rng.randf() * TAU
		var q := Vector3(cos(an) * rng.randf_range(10.5, 13.0), 0, sin(an) * rng.randf_range(12.0, 14.5) - 1.0)
		if absf(q.x) < 4.0 and q.z > 6.0:
			continue
		q.y = _gy(q.x, q.z)
		_rock(q - Vector3(0, 0.25, 0), rng.randf_range(0.7, 1.3), k2)


func _b_braziers(T: float) -> void:
	var spots3 := [Vector3(-4.5, T, 0.6), Vector3(4.5, T, 0.6), Vector3(-2.7, T, -2.2)]
	var stand := [Vector3(1.1, 0.9, 0), Vector3(-1.1, 0.9, 0), Vector3(0.6, 0.9, 1.0)]
	for i in 3:
		var p: Vector3 = spots3[i]
		_b.cyl(_m_block(), p, p + Vector3(0, 0.8, 0), 0.3, 0.24, 9)
		_b.cyl(_m_bronze(), p + Vector3(0, 0.8, 0), p + Vector3(0, 1.1, 0), 0.26, 0.48, 10)
		_cyl_col(p, 0.46, 1.1)
		var fn := _fire(p + Vector3(0, 1.05, 0), i, false, 1.6)
		_item("brazier", p + (stand[i] as Vector3), {"i": i, "node": fn, "r": 1.5})
	# Hốc giấu: đống đá phủ băng sau lưng đền
	_cache(Vector3(3.0, _gy(3.0, -12.6), -12.6), Vector3(0, 0, -1.2))


func _b_wind(T: float) -> void:
	var spots3 := [Vector3(-4.0, T, 1.2), Vector3(4.0, T, 1.2), Vector3(-3.3, T, -1.6)]
	var stand := [Vector3(1.3, 0.9, 0), Vector3(-1.3, 0.9, 0), Vector3(1.3, 0.9, 0.2)]
	var start := [0, 1, 3]
	for i in 3:
		var p: Vector3 = spots3[i]
		var pv := _statue(p, i)
		var rot := 2 if fhas(_id, "solved") else int(start[i])
		pv.rotation.y = rot * PI * 0.5
		_item("statue", p + (stand[i] as Vector3), {"node": pv, "i": i, "r": 1.6})
	if not fhas(_id, "solved"):
		_st(_id)["rot"] = start.duplicate()
	# Ngăn sau lớp băng mỏng trong điện trong
	var st := _m_stone()
	_box(st, Vector3(0.4, 4.4, 1.3), Vector3(2.8, T + 2.2, -6.0))
	_box(st, Vector3(0.4, 1.9, 1.7), Vector3(2.8, T + 3.45, -4.5))
	var ice := Node3D.new()
	ice.position = Vector3(2.8, T + 1.25, -4.5)
	_root.add_child(ice)
	var ib := GeoKit.Batch.new()
	var clear := GeoKit.flat("frost_pane", Color(0.60, 0.82, 0.95), 0.08, 0.2, 0.25)
	ib.box(clear, Vector3(0.22, 2.5, 1.7), Transform3D(), 0.05)
	ib.flush(ice, "Pane", 200.0, false)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.3, 2.5, 1.7)
	cs.shape = bs
	body.add_child(cs)
	ice.add_child(body)
	_item("pane", Vector3(2.0, T + 0.9, -4.5), {"node": ice, "shape": cs, "r": 1.3})
	if fhas(_id, "pane"):
		ice.visible = false
		cs.disabled = true
	_cache(Vector3(4.3, T, -5.6), Vector3(-0.3, 0, 1.0))


## Đống đá phủ băng giấu túi tiền.
func _cache(pos: Vector3, stand: Vector3) -> void:
	_rock(pos + Vector3(0, 0.05, 0), 0.6, 4)
	var bag := Node3D.new()
	bag.position = pos + stand * 0.55
	_root.add_child(bag)
	var bb := GeoKit.Batch.new()
	bb.box(_m_sack(), Vector3(0.34, 0.16, 0.3), Transform3D(Basis(Vector3.UP, 0.6), Vector3(0, 0.09, 0)), 0.08)
	bb.flush(bag, "Cache", 120.0, false)
	bag.visible = not fhas(_id, "extra")
	_item("extra", pos + stand + Vector3(0, 0.9, 0), {"node": bag, "r": 1.5})
