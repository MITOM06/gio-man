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
	"tau_bach_nhan": {"name": "Tàu Bạch Nhạn kẹt băng", "kind": "ship_a", "isl": "bang_nguyen", "at": Vector2(-165, 205), "turn": 62.0, "r": 31.0,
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
	_next_frame.emit()      # cụm đang dựng dở (xem _pause) làm tiếp một lát
	if not _detail_wait.is_empty():
		var w: Array = _detail_wait.pop_front()
		if is_instance_valid(w[0]):
			GeoKit.defer_begin()
			(w[1] as GeoKit.Batch).flush(w[0], "FrostDetail", 260.0, false)
			GeoKit.defer_stop()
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
		if d < LOAD_R and not _live.has(id) and not built and not _busy:
			_staged = d > SPREAD_R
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
			best.merge(HandDeed.item(it, p))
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
			var ex := {"over": over, "ladder": LadderLine.moved(it["ladder"], root.global_transform)}
			if str(it["t"]) == "up":
				ch.start_climb(a, b, "tower", false, ex)
			else:
				ch.climb_over_down(a, b, ex)


func _read_note(id: String, k: int) -> void:
	_flag(id, "n%d" % k)
	# Tính thưởng ngay, không đợi đọc hết: đóng hội thoại (Esc) hay thoát game giữa chừng vẫn không mất.
	_finish(id)
	Game.save_game()
	var note: Array = (PLACES[id]["notes"] as Array)[k]
	var hud: Node = world.get("hud")
	if str(hud.get("modal")) == "":
		hud.call("show_dialogue", str(note[0]), note[1])


func _take(id: String, it: Dictionary) -> void:
	_flag(id, "chest")
	_flag(id, "relic")
	var n: Node3D = it.get("node")
	if ChestAct.is_chest(n):
		ChestAct.spring(n, HandDeed.instant)
	elif is_instance_valid(n):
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
	# Góc đích cộng dồn, huỷ tween cũ: bấm F liên tiếp tượng vẫn dừng đúng hướng.
	var yaw := float(it.get("yaw", pv.rotation.y)) + PI * 0.5
	it["yaw"] = yaw
	var old: Tween = it.get("tween")
	if old != null:
		old.kill()
	var tw := pv.create_tween()
	tw.tween_property(pv, "rotation:y", yaw, 0.6).set_trans(Tween.TRANS_SINE)
	it["tween"] = tw
	Sfx.play("creak1", pv.global_position, -4.0)
	for k in 3:
		if int(rot[k]) != 2:        # 2 = nhìn vào trong, quay lưng ra cửa
			return
	_open(id, tr("Ba người giữ gió cùng nhìn vào trong. Cửa đá hạ xuống."))


# ================= Tuyết không rơi xuyên mái =================

const MAX_COVER := 16
## Hạt tuyết (scripts/snowfall.gd, billboard) nằm trong một khối có mái thì không vẽ.
const SNOW_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 flake : source_color = vec3(0.97, 0.98, 1.0);
uniform int boxes = 0;
uniform vec3 box_c[16];
uniform vec3 box_h[16];
uniform vec2 box_r[16];
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	for (int i = 0; i < boxes; i++) {
		vec3 d = p - box_c[i];
		vec3 q = vec3(d.x * box_r[i].x - d.z * box_r[i].y, d.y, d.x * box_r[i].y + d.z * box_r[i].x);
		if (all(lessThan(abs(q), box_h[i]))) {
			VERTEX = vec3(0.0);
			break;
		}
	}
}
void fragment() {
	ALBEDO = flake;
}
"""

var _snow_mat: ShaderMaterial
var _detail_wait: Array = []


## Khối có mái (cục bộ cụm đang dựng): tâm và nửa kích thước.
func _cover(c: Vector3, half: Vector3) -> void:
	(_L["cover"] as Array).append([c, half])


## Nạp các khối có mái của những cụm đang dựng cho hạt tuyết.
func _shelter() -> void:
	var snow := world.get_node_or_null("Snow") as CPUParticles3D
	if snow == null:
		return
	if _snow_mat == null:
		var sh := Shader.new()
		sh.code = SNOW_SHADER
		_snow_mat = ShaderMaterial.new()
		_snow_mat.shader = sh
		var q := snow.mesh.duplicate() as PrimitiveMesh
		q.material = _snow_mat
		snow.mesh = q
	var cs := PackedVector3Array()
	var hs := PackedVector3Array()
	var rs := PackedVector2Array()
	for id: String in _live:
		var root: Node3D = _live[id]["root"]
		for cv: Array in (_live[id]["cover"] as Array):
			if cs.size() >= MAX_COVER:
				break
			cs.append(root.global_transform * (cv[0] as Vector3))
			hs.append(cv[1] as Vector3)
			var yaw := root.global_rotation.y
			rs.append(Vector2(cos(yaw), sin(yaw)))
	var n := cs.size()
	cs.resize(MAX_COVER)
	hs.resize(MAX_COVER)
	rs.resize(MAX_COVER)
	_snow_mat.set_shader_parameter("boxes", n)
	_snow_mat.set_shader_parameter("box_c", cs)
	_snow_mat.set_shader_parameter("box_h", hs)
	_snow_mat.set_shader_parameter("box_r", rs)


func _free(id: String) -> void:
	super(id)
	_shelter()


# ================= Hải đồ =================

func draw_map(ci: CanvasItem, c: Vector2, origin: Vector2, scale_m: float, rad: float) -> void:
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


# ================= Dựng hình =================

static func _m_snow() -> Material:
	return FrostKit.snow()


static func _m_ice() -> Material:
	return FrostKit.ice()


static func _m_sail() -> Material:
	return GeoKit.flat("frost_sail", Color(0.62, 0.60, 0.53), 0.95, 0.0, 0.0, true)


static func _m_sack() -> Material:
	return GeoKit.flat("frost_sack", Color(0.34, 0.24, 0.14), 0.9)


static func _m_print() -> Material:
	return GeoKit.flat("frost_print", Color(0.60, 0.67, 0.78), 1.0)


## AG2: tàu kẹt băng dựng một lèo mất 120-390 ms (khựng thấy rõ lúc đi tàu tới cách 650 m). Người chơi còn cách
## hơn SPREAD_R (chưa thể đứng trên cụm) thì chia ra: mỗi khung làm khoảng SLICE_MS rồi nghỉ tới khung sau (xem
## _pause); đang ở ngay đó mới dựng (đọc save, dịch chuyển) thì vẫn làm một lèo để có sàn dưới chân ngay.
signal _next_frame
const SLICE_MS := 5.0
const SPREAD_R := 60.0
var _busy := false          # đang dựng dở một cụm: chưa dựng cụm khác (chung _root, _b, _sm...)
var _staged := false
var _slice0 := 0


func _pause() -> void:
	if not _staged or Time.get_ticks_usec() - _slice0 < int(SLICE_MS * 1000.0):
		return
	build_ms_max = maxf(build_ms_max, (Time.get_ticks_usec() - _slice0) / 1000.0)
	await _next_frame
	_slice0 = Time.get_ticks_usec()


func _build(id: String) -> void:
	_busy = true
	_slice0 = Time.get_ticks_usec()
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
	_L = {"root": _root, "body": _body, "items": [], "doors": [], "fires": [], "cover": []}
	_state.erase(id)      # câu đố dở dang làm lại từ đầu (đền gió đặt góc tượng ban đầu khi dựng)
	match str(PLACES[id]["kind"]):
		"ship_a":
			await _b_ship_a()
		"ship_b":
			await _b_ship_b()
		"ship_c":
			await _b_ship_c()
		"temple_a":
			_b_hall(false)
		"temple_b":
			_b_hall(true)
	GeoKit.defer_begin()      # tangent tính ở luồng phụ, mesh hiện sau vài khung: tới gần khỏi khựng
	_b.flush(_root, "Frost", VIS, true)
	GeoKit.defer_stop()
	_detail_wait.append([_root, _sm])      # mesh chi tiết nhỏ (tầm 260 m) gộp ở khung hình sau cho đỡ khựng
	_live[id] = _L
	_obs_done[id] = true
	if fhas(id, "solved"):
		_open_doors(id, true)
		for fi: Dictionary in (_L["fires"] as Array):
			(fi["node"] as Node3D).visible = true
	_shelter()
	_root = null
	_body = null
	_isl = null
	_busy = false
	build_ms_max = maxf(build_ms_max, (Time.get_ticks_usec() - _slice0) / 1000.0)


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
	if fhas(_id, "chest"):
		ChestAct.set_angle(n, ChestAct.OPEN)
		return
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
		_sm.cyl(_m_print(), p, p + Vector3(0, 0.004, 0), 0.075, 0.07, 7)
		_sm.cyl(_m_print(), p + Vector3(sin(yaw), 0, cos(yaw)) * 0.13, p + Vector3(sin(yaw), 0, cos(yaw)) * 0.13 + Vector3(0, 0.004, 0), 0.085, 0.08, 7)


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


## Mép mạn vồng cao dần về mũi (và đuôi, ít hơn).
static func _sheer(z: float, length: float, amt: float) -> float:
	var t := z / (length * 0.5)
	var k := clampf((absf(t) - 0.3) / 0.7, 0.0, 1.0)
	return amt * k * k * (1.0 if t > 0.0 else 0.6)


static func _inside(list: Array, side: float, z: float) -> bool:
	for g: Array in list:
		if float(g[0]) == side and z > float(g[1]) and z < float(g[2]):
			return true
	return false


static func _m_hull(alt := false) -> Material:
	return FrostKit.hull2() if alt else FrostKit.hull()


static func _m_floe() -> Material:
	return FrostKit.floe()


static func _m_red() -> Material:
	return GeoKit.flat("frost_red", Color(0.42, 0.10, 0.08), 0.9, 0.0, 0.0, true)


func _icicle(p: Vector3, len: float, r := 0.06) -> void:
	FrostKit.icicle(_sm, p + Vector3(0, 0.02, 0), len, r * 0.62)


## Đống tuyết dồn rộng wid x dep, cao chừng hgt (m). solid: đủ cao thì chặn người.
func _heap(pos: Vector3, wid: float, hgt: float, dep: float, solid := false, v := 0) -> void:
	FrostKit.mound(_b, pos, wid, hgt, dep, v)
	if solid:
		_cyl_col(pos - Vector3(0, 0.1, 0), minf(wid, dep) * 0.42, hgt + 0.1)


## Vỏ tàu: ba tầng ván (đáy thu vào, hông phình, be gió thu nhẹ), va chạm đi đúng theo ván.
## breach: [[mạn, z0, z1]] lỗ toác sát băng (đi vào hầm được); gaps: chỗ hở be gió; hatch: Vector2(z0, z1)
## miệng hầm, cầu thang xuống dài `run` m.
func _hull(length: float, w: float, h: float, breach: Array, gaps: Array, hatch := Vector2.ZERO, sheer := 1.0, run := 4.6, roofed := -1e9) -> void:
	var dark := Settlement.m_dark()
	var plank := Settlement.m_wood()
	var planks := FrostKit.deck()
	_dim = [length, w, h]
	await _skin(length, w, h, breach, gaps, hatch, sheer, roofed)
	var cuts: Array = []
	var z := -length * 0.5
	while z < length * 0.5 - 1.2:
		cuts.append(z)
		z += 2.4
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
		await _pause()
		var zm := (z0 + z1) * 0.5
		var w0 := _hw(z0, length, w)
		var w1 := _hw(z1, length, w)
		for s: float in [-1.0, 1.0]:
			var a := Vector3(s * w0, 0, z0)
			var b := Vector3(s * w1, 0, z1)
			var len := a.distance_to(b) + 0.06
			var gap := _inside(gaps, s, zm)
			var bot := h - 0.35 if _inside(breach, s, zm) else -0.5
			var t0 := h if gap else h + 1.0 + _sheer(z0, length, sheer)
			var t1 := h if gap else h + 1.0 + _sheer(z1, length, sheer)
			# [đáy, đỉnh, thu vào]
			for band: Array in [[-0.5, h * 0.45, 0.24], [h * 0.45, h + 0.05, 0.0], [h + 0.05, (t0 + t1) * 0.5, 0.10]]:
				var lo := maxf(float(band[0]), bot)
				var hi := minf(float(band[1]), h) if gap else float(band[1])
				if hi - lo < 0.05:
					continue
				var off := Vector3(-s * float(band[2]), 0, 0)
				var bs := BoxShape3D.new()
				bs.size = Vector3(0.36, hi - lo, len)
				var up := Vector3(0, (hi + lo) * 0.5, 0)
				_col(bs, GeoKit.beam_xf(a + off + up, b + off + up))
		# Sàn boong (chừa miệng hầm)
		var wd := (w0 + w1) * 0.5
		var in_hatch := hatch != Vector2.ZERO and zm > hatch.x and zm < hatch.y
		if in_hatch:
			for s2: float in [-1.0, 1.0]:
				_box(planks, Vector3(wd - 1.15, 0.3, z1 - z0), Vector3(s2 * (1.15 + (wd - 1.15) * 0.5), h - 0.15, zm), 0.0, true, 0.0)
		else:
			_box(planks, Vector3(wd * 2.0, 0.3, z1 - z0), Vector3(0, h - 0.15, zm), 0.0, true, 0.0)
		if not breach.is_empty() or hatch != Vector2.ZERO:
			_b.box(GeoKit.mat("wood_old", Color(0.36, 0.28, 0.22)), Vector3(wd * 2.0 - 0.5, 0.02, z1 - z0), Transform3D(Basis(), Vector3(0, 0.008, zm)), 0.0)
		# Sườn gỗ trong khoang và xà boong trên đầu
		if i % 2 == 0 and absf(zm) < length * 0.46:
			for s4: float in [-1.0, 1.0]:
				if not _inside(breach, s4, zm):
					_box(dark, Vector3(0.14, h - 0.3, 0.2), Vector3(s4 * (wd - 0.52), (h - 0.3) * 0.5, zm), 0.0, true, 0.02, true)
			if not in_hatch:
				_sm.beam(dark, Vector3(-wd + 0.45, h - 0.42, zm), Vector3(wd - 0.45, h - 0.42, zm), 0.18, 0.22)
	# Vách đuôi, vách mũi
	for e: float in [-0.5, 0.5]:
		var ez := e * length
		var ew := _hw(ez, length, w)
		var th := h + 1.0 + _sheer(ez, length, sheer)
		_box(_m_hull(), Vector3(ew * 2.0 + 0.36, th + 0.5, 0.36), Vector3(0, (th - 0.5) * 0.5, ez), 0.0, true, 0.05)
		if e < 0.0 and roofed <= ez:      # đuôi có lầu lái: gờ tuyết sẽ thò vào trong khoang
			_b.box(_m_snow(), Vector3(ew * 2.0 + 0.3, 0.12, 0.42), Transform3D(Basis(), Vector3(0, th + 0.06, ez + signf(e) * 0.06)), 0.05)
	_bow(length, h, sheer)
	# Bánh lái
	var rz := -length * 0.5 - 0.42
	_box(dark, Vector3(0.22, h * 0.9 + 0.4, 0.5), Vector3(0, h * 0.45 - 0.2, rz), 0.0, true, 0.04)
	if hatch != Vector2.ZERO:
		# Cầu thang xuống hầm: đỉnh ở phía đuôi (hatch.x), chân ở hatch.x + run
		_ramp(plank, Vector3(0, 0.0, hatch.x + run), Vector3(0, h, hatch.x), 2.0, 0.3, false)
		var steps := int(run / 0.48)
		for k2 in steps:
			var f2 := (k2 + 0.5) / steps
			_sm.box(dark, Vector3(1.9, 0.07, 0.16), Transform3D(Basis(), Vector3(0, h * f2 + 0.03, hatch.x + run * (1.0 - f2))), 0.01)
		for s3: float in [-1.0, 1.0]:
			_box(dark, Vector3(0.1, 0.8, hatch.y - hatch.x), Vector3(s3 * 1.2, h + 0.4, (hatch.x + hatch.y) * 0.5), 0.0, true, 0.02)
		_box(dark, Vector3(2.5, 0.8, 0.1), Vector3(0, h + 0.4, hatch.y + 0.05), 0.0, true, 0.02)
	for g2: Array in breach:
		var gs := float(g2[0])
		for j2 in 3:
			var gz := lerpf(float(g2[1]), float(g2[2]), 0.2 + j2 * 0.3)
			_heap(Vector3(gs * (_hw(gz, length, w) - 0.7 - float(j2 % 2) * 0.5), 0.0, gz), 1.5, 0.22, 1.4, false, j2)
	if hatch != Vector2.ZERO:
		for s5: float in [-1.0, 1.0]:
			_heap(Vector3(s5 * 1.5, 0.0, hatch.x + run - 0.6), 0.9, 0.12, 1.3, false, int(s5) + 2)
	_cover(Vector3(0, (h - 0.12) * 0.5, 0), Vector3(w, (h - 0.12) * 0.5, length * 0.5))


## Phần nhìn thấy của vỏ (va chạm vẫn là các khối trong _hull): vỏ cong liền, đai gỗ, tay vịn, gờ tuyết, băng nhũ.
var _dim: Array = [1.0, 1.0, 1.0]

func _skin(length: float, w: float, h: float, breach: Array, gaps: Array, hatch: Vector2, sheer: float, roofed: float) -> void:
	var end := length * 0.5
	var th := h + 1.0 + sheer
	var rail_y := func(z: float) -> float: return h + 1.0 + _sheer(z, length, sheer)
	for s: float in [-1.0, 1.0]:
		# cắt vỏ ở chỗ hở be gió và chỗ toác
		var cuts: Array = [-end, end]
		for g: Array in breach + gaps:
			if float(g[0]) == s:
				cuts.append(float(g[1]))
				cuts.append(float(g[2]))
		cuts.sort()
		for i in cuts.size() - 1:
			var z0: float = cuts[i]
			var z1: float = cuts[i + 1]
			if z1 - z0 < 0.05:
				continue
			await _pause()
			var zm := (z0 + z1) * 0.5
			var gap := _inside(gaps, s, zm)
			var torn := _inside(breach, s, zm)
			var bot := h - 0.35 if torn else -0.5
			var top: Callable = (func(_z: float) -> float: return h) if gap else rail_y
			FrostKit.skin(_b, s, z0, z1, length, w, h, bot, top, false)
			FrostKit.skin(_b, s, z0, z1, length, w, h, bot, top, true)
			var last := z1 > end - 0.01
			if not torn:
				FrostKit.rail(_b, FrostKit.wale(), s, z0, z1, length, w, h, 0.17, func(_z: float) -> float: return h * 0.45, FrostKit.rect(0.20, 0.24), true, last, th)
				FrostKit.rail(_sm, _m_snow(), s, z0, z1, length, w, h, 0.20, func(_z: float) -> float: return h * 0.45 + 0.12, FrostKit.snow_cap(0.15, 0.07, 1.0 + s), false, last, th)
			FrostKit.rail(_b, FrostKit.wale(), s, z0, z1, length, w, h, 0.14, func(_z: float) -> float: return h - 0.05, FrostKit.rect(0.30, 0.24), true, last, th)
			FrostKit.rail(_sm, _m_snow(), s, z0, z1, length, w, h, 0.22, func(_z: float) -> float: return h + 0.07, FrostKit.snow_cap(0.15, 0.09, 3.0 + s), false, last, th)
			if not gap:
				FrostKit.rail(_b, FrostKit.wale(), s, z0, z1, length, w, h, -0.10, func(z: float) -> float: return float(rail_y.call(z)) + 0.05, FrostKit.rect(0.54, 0.12), true, last, th)
				if zm > roofed or z1 > roofed:
					FrostKit.rail(_sm, _m_snow(), s, maxf(z0, roofed), z1, length, w, h, -0.10, func(z: float) -> float: return float(rail_y.call(z)) + 0.11, FrostKit.snow_cap(0.50, 0.17, 5.0 + s), false, last, th)
			else:
				for ez: float in [z0, z1]:      # trụ chặn hai đầu chỗ hở
					_b.box(FrostKit.wale(), Vector3(0.50, 1.12, 0.14), Transform3D(Basis(), Vector3(s * (_hw(ez, length, w) - 0.10), h + 0.52, ez)), 0.02)
			# băng nhũ mọc cụm dưới đai và dưới tay vịn
			var z := z0
			while z < z1 - 0.1:
				var z2 := minf(z + 3.0, z1)
				for row: Array in [[0.24, 0.0, 0.85, 2.0], [0.15, 1.0, 0.55, 7.0]]:
					if gap and float(row[1]) > 0.5:
						continue
					var ya := h - 0.17 if float(row[1]) < 0.5 else float(rail_y.call(z)) - 0.01
					var yb := h - 0.17 if float(row[1]) < 0.5 else float(rail_y.call(z2)) - 0.01
					FrostKit.fringe(_sm, Vector3(s * (_hw(z, length, w) + float(row[0])), ya, z), Vector3(s * (_hw(z2, length, w) + float(row[0])), yb, z2), float(row[2]), z + float(row[3]) + s)
				z = z2
			if torn:
				_torn_edge(length, w, h, s, z0, z1)
		await _pause()
		FrostKit.cheek(_b, s, length, w, h, th)
		var cb := BoxShape3D.new()
		var ca := Vector3(s * (_hw(end, length, w) - 0.12), 0, end)
		var cc := Vector3(s * 0.02, 0, end + 0.95)
		cb.size = Vector3(0.3, th + 0.4, ca.distance_to(cc))
		_col(cb, GeoKit.beam_xf(ca + Vector3(0, th * 0.5 - 0.2, 0), cc + Vector3(0, th * 0.5 - 0.2, 0)))
		# tuyết ùn trên boong dọc be gió
		var keep: Array = []
		for g2: Array in gaps:
			keep.append(g2)
		FrostKit.drift(_b, s, maxf(roofed + 1.0, -end + 0.4), end - 0.6, length, w, h, true, 1.5, 0.55, keep, 4.0 + s * 2.0)
	# nắp tam giác giữa vách mũi và sống mũi
	var cap := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in 6:
		var q := FrostKit.cheek_at(i / 5.0, th, length, w, h, th)
		for e: float in [-1.0, 1.0]:
			cap.append(Vector3(e * q.x, th + 0.04, q.y))
			uv.append(Vector2.ZERO)
	FrostKit.grid(_b, _m_snow(), cap, uv, uv, 6, 2)


## Mép lỗ toác: ván gãy thò ra dài ngắn, sườn gỗ trơ.
func _torn_edge(length: float, w: float, h: float, s: float, z0: float, z1: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for e: Array in [[z0, 1.0], [z1, -1.0]]:
		var ez := float(e[0])
		var dir := float(e[1])
		var y := 0.02
		while y < h - 0.4:
			var out := rng.randf_range(0.06, 0.38)
			var x := FrostKit.side_x(ez, y + 0.13, length, w, h)
			var bs := Basis(Vector3.UP, rng.randf_range(-0.14, 0.14)) * Basis(Vector3.RIGHT, rng.randf_range(-0.10, 0.10))
			_b.box(_m_hull(rng.randf() < 0.5), Vector3(0.07, 0.25, out + 0.3), Transform3D(bs, Vector3(s * (x - 0.03), y + 0.13, ez + dir * (out * 0.5 - 0.15))), 0.0)
			y += 0.27
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.45, h, 0.34)
		_col(bx, Transform3D(Basis(), Vector3(s * (_hw(ez, length, w) - 0.05), h * 0.5, ez + dir * 0.17)))
		_b.box(FrostKit.wale(), Vector3(0.34, h, 0.24), Transform3D(Basis(Vector3.RIGHT, 0.05 * dir), Vector3(s * (_hw(ez, length, w) - 0.18), h * 0.5 - 0.1, ez)), 0.03)
	for k in 6:
		var pz := rng.randf_range(z0 + 0.4, z1 - 0.4)
		_b.box(_m_hull(k % 2 == 0), Vector3(0.24, 0.05, rng.randf_range(0.7, 1.7)), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.08, 0.08)), Vector3(s * (_hw(pz, length, w) + rng.randf_range(0.6, 2.6)), 0.05, pz)), 0.0)


## Sống mũi cong vươn lên và xà mũi.
func _bow(length: float, h: float, sheer: float) -> void:
	var dark := Settlement.m_dark()
	var z := length * 0.5
	var th := h + 1.0 + sheer
	var pts := [Vector3(0, -0.5, z + 0.15), Vector3(0, h * 0.4, z + 0.55), Vector3(0, h * 0.85, z + 1.05), Vector3(0, th, z + 1.45), Vector3(0, th + 0.7, z + 1.7)]
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		_box_xf(dark, Vector3(0.34, 0.5, a.distance_to(b) + 0.15), GeoKit.beam_xf(a, b), true, 0.08)
	var bsp := Vector3(0, th + 0.1, z - 1.0)
	var tip := Vector3(0, th + length * 0.11, z + length * 0.19)
	_b.cyl(dark, bsp, tip, 0.3, 0.12, 8)
	_sm.beam(_m_snow(), bsp + Vector3(0, 0.3, 0), tip + Vector3(0, 0.14, 0), 0.16, 0.08)
	for i2 in 9:
		_icicle(bsp.lerp(tip, 0.2 + i2 * 0.09) - Vector3(0, 0.14, 0), 0.2 + float((i2 * 3) % 4) * 0.14)
	_sm.cyl(Settlement.m_rope(), tip, Vector3(0, h * 0.5, z + 0.75), 0.03, 0.03, 4, false)


## Cột buồm: thân dưới (có va chạm), chòi cột, thân trên (hoặc gãy), xà buồm, dây chằng xuống hai mạn.
## yards: [[cao trên boong, rộng, kiểu]] — kiểu 0: buồm cuốn đóng băng, 1: buồm rách thõng, 2: xà gãy một đầu.
## rail: nửa bề ngang mạn tại cột (0 = không chằng dây); snapped: mạn bị đứt dây (-1 / 1, 0 = không).
## foot: độ cao chân dây trên h (cột xuyên lầu lái thì chằng từ lan can lầu lái).
func _mast(z: float, h: float, top: float, yards: Array, rail := 0.0, r := 0.3, snapped := 0.0, broken := false, foot := 1.05) -> void:
	var dark := Settlement.m_dark()
	var rope := Settlement.m_rope()
	var plat := h + top * 0.6
	_b.cyl(dark, Vector3(0, -0.2, z), Vector3(0, plat + 0.6, z), r, r * 0.78, 10)
	_cyl_col(Vector3(0, -0.2, z), r, plat + 0.2)
	var by := h + 1.6
	while by < plat - 0.8:
		_sm.cyl(Settlement.m_iron(), Vector3(0, by, z), Vector3(0, by + 0.12, z), r * 1.02, r * 1.02, 10, false)
		by += 2.6
	_b.cyl(dark, Vector3(0, plat, z), Vector3(0, plat + 0.14, z), r * 3.2, r * 3.2, 10)
	_b.cyl(_m_snow(), Vector3(0, plat + 0.14, z), Vector3(0, plat + 0.24, z), r * 2.9, r * 2.4, 10)
	for k0 in 7:
		var a0 := TAU * k0 / 7.0
		_icicle(Vector3(cos(a0) * r * 3.0, plat, z + sin(a0) * r * 3.0), 0.3 + float(k0 % 3) * 0.2)
	var peak := h + top
	if broken:
		# gãy ngang: đầu cột tưa, khúc trên gục xuống còn mắc dây
		var stub := plat + top * 0.14
		_b.cyl(dark, Vector3(0, plat, z), Vector3(0.05, stub, z), r * 0.7, r * 0.55, 8)
		for j in 4:
			_sm.cyl(dark, Vector3(cos(j * 1.7) * r * 0.3, stub - 0.1, z + sin(j * 1.7) * r * 0.3), Vector3(cos(j * 1.7) * r * 0.5, stub + 0.5 + j * 0.12, z + sin(j * 1.7) * r * 0.5), 0.07, 0.0, 4, false)
		var e1 := Vector3(0.2, stub - 0.4, z + 0.3)
		var e2 := Vector3(2.6, plat - top * 0.18, z + 1.4)
		_b.cyl(dark, e1, e2, r * 0.55, r * 0.32, 8)
		_sm.beam(_m_snow(), e1 + Vector3(0, r * 0.55, 0), e2 + Vector3(0, r * 0.35, 0), r * 0.7, 0.08)
		_sm.cyl(rope, Vector3(0, stub, z), e2, 0.03, 0.03, 4, false)
		peak = stub
	else:
		_b.cyl(dark, Vector3(0, plat, z), Vector3(0, peak, z), r * 0.62, r * 0.28, 8)
		_b.cyl(_m_snow(), Vector3(0, peak, z), Vector3(0, peak + 0.14, z), r * 0.45, r * 0.1, 8)
	for yd: Array in yards:
		_yard(h + float(yd[0]), z + r + 0.06, float(yd[1]), int(yd[2]))
	if rail <= 0.0:
		return
	var head := Vector3(0, plat - 0.1, z)
	for s: float in [-1.0, 1.0]:
		var feet: Array = []
		for dz: float in [-1.7, -0.5, 0.7]:
			feet.append(Vector3(s * (rail - 0.05), h + foot, z + dz))
		if s == snapped:
			# dây đứt: thõng từ chòi cột, đầu dây đóng băng lơ lửng trên đầu người
			for k1 in 3:
				var mid := Vector3(s * (1.0 + k1 * 0.7), plat - 2.4 - k1, z - 0.8 + k1 * 0.5)
				var end := Vector3(s * (1.3 + k1 * 0.8), h + foot + 1.95 + k1 * 0.3, z - 0.6 + k1 * 0.6)
				_sm.cyl(rope, head, mid, 0.035, 0.035, 4, false)
				_sm.cyl(rope, mid, end, 0.03, 0.03, 4, false)
				_icicle(end, 0.35, 0.07)
			continue
		for ft: Vector3 in feet:
			_sm.cyl(rope, ft, head, 0.035, 0.035, 4, false)
		var n := int((plat - h - foot - 1.2) / 0.55)
		for k2 in n:
			var f := (k2 + 1.0) / (n + 2.0)
			var p0: Vector3 = (feet[0] as Vector3).lerp(head, f)
			var p1: Vector3 = (feet[2] as Vector3).lerp(head, f)
			_sm.cyl(rope, p0, p1, 0.018, 0.018, 3, false)
			if k2 % 3 == 1:
				_icicle(p0.lerp(p1, 0.3 + float(k2 % 4) * 0.12), 0.18 + float(k2 % 3) * 0.1, 0.04)


## Một xà buồm ở độ cao y.
func _yard(y: float, z: float, wid: float, kind: int) -> void:
	var dark := Settlement.m_dark()
	var hw := wid * 0.5
	var l := Vector3(-hw, y, z)
	var r := Vector3(hw, y + 0.25, z)
	if kind == 2:
		r = Vector3(hw * 0.75, y - 3.2, z + 0.9)
		_b.cyl(dark, Vector3(0, y, z), r, 0.17, 0.09, 8)
		_b.cyl(dark, Vector3(0, y, z), l, 0.2, 0.1, 8)
		r = Vector3(0, y, z)
	else:
		_b.cyl(dark, l, r, 0.2, 0.2, 8)
	_sm.beam(_m_snow(), l + Vector3(0, 0.2, 0), r + Vector3(0, 0.2, 0), 0.24, 0.12)
	var sd := int(absf(y) * 7.0 + absf(z) * 3.0)
	if kind == 1:
		FrostKit.torn_sail(_b, _sm, l, r, wid * 0.44, sd)
	else:
		FrostKit.furled(_b, _sm, Settlement.m_rope(), l, r, sd)


## Thang dây dựng đứng tại (x, z) từ y0 lên y1, mặt thang vuông góc trục `across`. Trả bản ghi thang cho người leo (LadderLine).
func _rope_ladder(x: float, z: float, y0: float, y1: float, across: Vector3) -> Dictionary:
	var rope := Settlement.m_rope()
	var base := Vector3(x, 0, z)
	for s: float in [-0.3, 0.3]:
		_b.cyl(rope, base + across * s + Vector3(0, y0, 0), base + across * s + Vector3(0, y1 + 0.25, 0), 0.035, 0.035, 5, false)
	var y := y0 + 0.3
	while y < y1:
		_b.beam(Settlement.m_old(), base + across * -0.34 + Vector3(0, y, 0), base + across * 0.34 + Vector3(0, y, 0), 0.07, 0.05)
		y += 0.32
	return {"foot": base + Vector3(0, y0, 0), "up": Vector3.UP, "first": 0.3, "gap": 0.32, "len": y1 - y0, "out": Vector3(across.z, 0, across.x),
		"rad": 0.035, "back": 0.2, "ground": y0, "top": y1, "rail_up": 0.0}


## Mảng băng vỡ: đa giác lồi mép lởm chởm, dày 1, cạnh chừng 2 (đơn vị). [mesh, các đỉnh] — va chạm lấy đúng các đỉnh này.
static var _shards := {}

static func _shard(v: int) -> Array:
	if _shards.has(v):
		return _shards[v]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7000 + v
	var n := 5 + v % 3
	var top: Array[Vector3] = []
	var bot: Array[Vector3] = []
	var tx := rng.randf_range(-0.14, 0.14)
	var tz := rng.randf_range(-0.14, 0.14)
	for i in n:
		var a := TAU * (i + rng.randf_range(-0.28, 0.28)) / n
		var r := rng.randf_range(0.72, 1.15)
		var x := cos(a) * r
		var z := sin(a) * r
		top.append(Vector3(x, 0.5 + x * tx + z * tz, z))
		bot.append(Vector3(x * 0.86, -0.5, z * 0.86))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var tri := func(p: Vector3, q: Vector3, s: Vector3) -> void:
		for c: Vector3 in [p, q, s]:
			st.set_uv(Vector2(c.x + c.y, c.z + c.y) * 0.5)
			st.add_vertex(c)
	for i2 in n:
		var j := (i2 + 1) % n
		tri.call(Vector3(0, 0.5, 0), top[i2], top[j])
		tri.call(Vector3(0, -0.5, 0), bot[j], bot[i2])
		tri.call(top[j], top[i2], bot[i2])
		tri.call(top[j], bot[i2], bot[j])
	st.generate_normals()
	st.generate_tangents()
	var pts := PackedVector3Array()
	for p2: Vector3 in top + bot:
		pts.append(p2)
	_shards[v] = [st.commit(), pts]
	return _shards[v]


## Một mảng băng: cỡ size (rộng theo X, dày theo Y, dài theo Z), đặt theo basis rot; chặn người đúng theo hình.
func _floe(pos: Vector3, size: Vector3, rot: Basis, v: int) -> void:
	var sh := _shard(v % 8)
	var half := Vector3(size.x * 0.5, size.y, size.z * 0.5)
	var bs := rot * Basis.from_scale(half)
	_b.mesh(sh[0], Transform3D(bs, pos), _m_floe())
	var cv := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for p: Vector3 in (sh[1] as PackedVector3Array):
		pts.append(rot * (p * half))
	cv.points = pts
	_col(cv, Transform3D(Basis(), pos))


## Băng ép quanh thân: mảng vỡ chồng chéo tựa vào vỏ tàu, gờ dồn cao bên bị ép, tuyết thổi ùn chân mạn.
## skips: [[mạn, z0, z1]] chừa lối; heavy: mạn bị băng ép mạnh hơn; tall: hệ số cao (mạn thấp thì dồn thấp).
func _ice_pack(length: float, w: float, skips: Array, seed_v: int, heavy := -1.0, tall := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for s: float in [-1.0, 1.0]:
		var k := (1.7 if s == heavy else 0.9) * tall
		var z := -length * 0.5 - 0.3
		var i := 0
		while z < length * 0.5 + 0.8:
			await _pause()
			var free := true
			for g: Array in skips:
				if float(g[0]) == s and z > float(g[1]) - 1.6 and z < float(g[2]) + 1.6:
					free = false
			if free:
				var zc := clampf(z, -length * 0.5, length * 0.5)
				var edge := maxf(_hw(clampf(zc - 1.0, -length * 0.5, length * 0.5), length, w), _hw(clampf(zc + 1.0, -length * 0.5, length * 0.5), length, w)) + 0.2
				# sóng dồn: chỗ cao chỗ thấp dọc mạn
				var wave := 0.75 + 0.55 * absf(sin(z * 0.23 + float(seed_v))) + rng.randf_range(-0.15, 0.2)
				# mảng chính: ngóc lên tựa vào vỏ tàu
				var len1 := rng.randf_range(2.0, 3.4)
				var th1 := rng.randf_range(0.3, 0.5) * k
				var lean := rng.randf_range(0.3, 0.75) * minf(k, 1.15)
				var r1 := Basis(Vector3.UP, rng.randf_range(-0.35, 0.35)) * Basis(Vector3.BACK, lean * s) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
				var wd1 := rng.randf_range(1.5, 2.3)
				_floe(Vector3(s * (edge + wd1 * 0.5 * cos(lean)), 0.3 * wave * k, z), Vector3(wd1, th1, len1), r1, i)
				# mạn bị ép: thêm lớp phiến bị đội lên dựa dốc vào vỏ tàu
				if s == heavy:
					var up := rng.randf_range(0.8, 1.05)
					var r0 := Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)) * Basis(Vector3.BACK, up * s) * Basis(Vector3.RIGHT, rng.randf_range(-0.18, 0.18))
					var wd0 := rng.randf_range(1.4, 2.2)
					_floe(Vector3(s * (edge + wd0 * 0.5 * cos(up)), 0.75 * wave * tall, z + rng.randf_range(0.3, 0.9)), Vector3(wd0, rng.randf_range(0.3, 0.45), rng.randf_range(1.6, 2.6)), r0, i + 2)
				# mảng đè chồng phía ngoài, xoay lung tung
				if rng.randf() < 0.8:
					var r2 := Basis(Vector3.UP, rng.randf_range(-PI, PI)) * Basis(Vector3.BACK, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))
					_floe(Vector3(s * (edge + rng.randf_range(1.2, 2.0)), 0.16 * wave * k, z + rng.randf_range(-0.7, 0.7)), Vector3(rng.randf_range(1.0, 1.9), rng.randf_range(0.22, 0.4), rng.randf_range(1.0, 1.9)), r2, i + 3)
				# phiến dựng đứng bị đội lên ở mạn bị ép
				if rng.randf() < (0.55 if s == heavy else 0.15):
					var r3 := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, s * rng.randf_range(1.0, 1.35))
					var ht := rng.randf_range(1.2, 2.3) * wave * tall
					_floe(Vector3(s * (edge + rng.randf_range(0.35, 0.8)), ht * 0.3, z + rng.randf_range(-0.5, 0.5)), Vector3(ht, rng.randf_range(0.28, 0.45), rng.randf_range(0.9, 1.7)), r3, i + 5)
				# mảnh vụn văng xa
				if rng.randf() < 0.35:
					var r4 := Basis(Vector3.UP, rng.randf_range(-PI, PI)) * Basis(Vector3.BACK, rng.randf_range(-0.35, 0.35))
					_floe(Vector3(s * (edge + rng.randf_range(2.6, 4.2)), 0.02, z + rng.randf_range(-0.8, 0.8)), Vector3(rng.randf_range(0.6, 1.2), 0.2, rng.randf_range(0.6, 1.2)), r4, i + 1)
				# đá băng vụn rải chân mạn, không cản đường
				for _q in 5:
					var g := rng.randf_range(0.10, 0.34)
					var gx := edge + 0.4 + absf(rng.randfn(0.0, 1.5))
					var gz := z + rng.randf_range(-0.9, 0.9)
					_sm.mesh(_shard(rng.randi() % 8)[0], Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.7, 0.7))) * Basis.from_scale(Vector3(g, g * 1.1, g * 0.9)), Vector3(s * gx, _gy(s * gx, gz) + g * 0.2, gz)), _m_floe())
			z += rng.randf_range(1.3, 1.8)
			i += 1
		await _pause()
		FrostKit.drift(_b, s, -length * 0.5 - 0.2, length * 0.5 - 0.2, length, w, _dim[2], false, 2.7 if s == heavy else 2.1, 0.62 if s == heavy else 0.45, skips, float(seed_v) + s)
	# mặt băng nứt toả ra từ chỗ tàu kẹt
	for k in 13:
		var cz := rng.randf_range(-0.48, 0.52) * length
		var cs := -1.0 if k % 2 == 0 else 1.0
		var hz := clampf(cz, -length * 0.5, length * 0.5)
		FrostKit.crack(_b, Vector3(cs * (_hw(hz, length, w) + 0.6), 0, cz), cs * rng.randf_range(0.9, 2.2), rng.randf_range(5.0, 15.0), seed_v * 100 + k, _gy)


## Khẩu pháo trên boong, nòng chĩa ra mạn s.
func _cannon(pos: Vector3, s: float) -> void:
	var wood := Settlement.m_dark()
	var iron := Settlement.m_iron()
	_b.box(wood, Vector3(1.0, 0.3, 0.72), Transform3D(Basis(), pos + Vector3(0, 0.34, 0)), 0.04)
	for wx: float in [-0.33, 0.33]:
		for wz: float in [-0.4, 0.4]:
			_sm.cyl(wood, pos + Vector3(wx, 0.17, wz - 0.06), pos + Vector3(wx, 0.17, wz + 0.06), 0.17, 0.17, 8)
	_b.cyl(iron, pos + Vector3(-s * 0.55, 0.66, 0), pos + Vector3(s * 0.95, 0.66, 0), 0.23, 0.14, 9)
	_sm.cyl(iron, pos + Vector3(s * 0.85, 0.66, 0), pos + Vector3(s * 0.99, 0.66, 0), 0.19, 0.19, 9)
	_sm.beam(_m_snow(), pos + Vector3(-s * 0.4, 0.9, 0), pos + Vector3(s * 0.8, 0.82, 0), 0.2, 0.07)
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 0.95, 0.9)
	_col(bs, Transform3D(Basis(), pos + Vector3(s * 0.18, 0.47, 0)))


## Cửa pháo trên mạn: khung, lỗ tối, nắp chống lên (nắp đỏ phía trong), vài nòng còn thò ra.
func _gunports(length: float, w: float, zs: Array, y: float) -> void:
	var dark := Settlement.m_dark()
	var i := 0
	for z: float in zs:
		for s: float in [-1.0, 1.0]:
			var a := Vector3(s * _hw(z - 0.5, length, w), y, z - 0.5)
			var b := Vector3(s * _hw(z + 0.5, length, w), y, z + 0.5)
			var bas := GeoKit.beam_xf(a, b).basis
			var out := bas.x * s
			var face := (a + b) * 0.5 + out * 0.2
			_b.box(_m_red(), Vector3(0.1, 0.92, 1.08), Transform3D(bas, face), 0.02)
			_b.box(_m_ink(), Vector3(0.04, 0.68, 0.84), Transform3D(bas, face + out * 0.05), 0.0)
			var open := (i + (1 if s > 0.0 else 0)) % 3 == 0
			var hinge := face + Vector3(0, 0.46, 0) + out * 0.08
			var lid := Basis(bas.z, s * (1.95 if open else 0.0))
			_b.box(_m_hull(true), Vector3(0.09, 0.86, 1.04), Transform3D(lid * bas, hinge + lid * Vector3(0, -0.43, 0)), 0.02)
			if open:
				_sm.box(_m_red(), Vector3(0.02, 0.7, 0.88), Transform3D(lid * bas, hinge + lid * Vector3(-s * 0.06, -0.43, 0)), 0.0)
				_sm.box(_m_snow(), Vector3(0.07, 0.8, 0.98), Transform3D(lid * bas, hinge + lid * Vector3(s * 0.08, -0.43, 0)), 0.02)
				for rz: float in [-0.4, 0.4]:
					_sm.cyl(Settlement.m_rope(), hinge + Vector3(0, 0.55, 0) - out * 0.06 + bas.z * rz, hinge + lid * Vector3(0, -0.8, 0) + bas.z * rz, 0.018, 0.018, 3, false)
				_b.cyl(Settlement.m_iron(), face - out * 0.1, face + out * 0.62, 0.19, 0.14, 9)
				_icicle(face + out * 0.58 - Vector3(0, 0.13, 0), 0.3)
		i += 1


## Buồm rách phủ tuyết vắt qua mạn, thõng xuống nhưng còn cao hơn đầu người.
func _draped_sail(x: float, z: float, top: float, s: float) -> void:
	FrostKit.draped(_b, s, z, 4.2, 1.9, _dim[0], _dim[1], _dim[2], top)


# ---------- Tàu Bạch Nhạn (48 m, ba cột): thang dây, lầu lái, xuống hầm lấy chìa, mở khoang thuyền trưởng ----------

const A_L := 48.0
const A_W := 6.0
const A_H := 4.4

func _b_ship_a() -> void:
	var L := A_L
	var W := A_W
	var H := A_H
	var dark := Settlement.m_dark()
	var plank := Settlement.m_wood()
	await _hull(L, W, H, [], [[1.0, 2.4, 4.0]], Vector2(-9.0, -3.6), 1.7, 6.4, -14.0)
	await _pause()
	# Ba cột: cột trước gãy ngọn, cột chính còn nguyên, cột sau (xuyên khoang thuyền trưởng) rách buồm
	_mast(13.0, H, 26.0, [[10.5, 15.0, 1], [18.5, 11.0, 2]], _hw(13.0, L, W), 0.42, 1.0, true)
	await _pause()
	_mast(1.0, H, 34.0, [[12.5, 18.0, 0], [23.0, 13.0, 1], [29.5, 8.5, 0]], W, 0.48, 0.0)
	await _pause()
	_mast(-19.0, H, 24.0, [[11.0, 12.0, 1], [17.5, 8.5, 0]], _hw(-19.0, L, W) + 0.05, 0.36, -1.0, false, 3.8)
	await _pause()
	var mt := Vector3(0, H + 34.0, 1.0)
	_sm.cyl(Settlement.m_rope(), mt, Vector3(0, H + 17.0, 13.0), 0.04, 0.04, 4, false)
	_sm.cyl(Settlement.m_rope(), Vector3(0, H + 20.4, 1.0), Vector3(0, H + 15.0, -19.0), 0.04, 0.04, 4, false)
	_sm.cyl(Settlement.m_rope(), Vector3(0, H + 15.6, 13.0), Vector3(0, H + 6.5, L * 0.5 + 6.0), 0.04, 0.04, 4, false)
	_gunports(L, W, [-17.0, -13.2, -9.4, -5.6, 7.6, 11.4, 15.2], H - 1.5)
	await _pause()
	# Thang dây mạn phải
	var lx := W + 0.42
	var rung := _rope_ladder(lx, 3.2, 0.0, H, Vector3(0, 0, 1))
	var a := Vector3(lx + 0.12, 0.0, 3.2)
	var b := Vector3(lx, H, 3.2)
	var over := Vector3(W - 0.9, H, 3.2)
	rung["lip"] = Vector3(lx - 0.15, H + 0.1, 3.2)
	_item("up", Vector3(lx + 0.6, 0.9, 3.2), {"a": a, "b": b, "over": over, "ladder": rung, "r": 1.6})
	_item("down", over + Vector3(0, 0.9, 0), {"a": a, "b": b, "over": over, "ladder": rung, "r": 1.4})
	_quarterdeck(L, W, H)
	await _pause()
	_forecastle(L, W, H)
	await _pause()
	_stern_dress(L, W, H)
	await _pause()
	# Boong chính: pháo, tời, đống tuyết, xà gãy, buồm vắt mạn
	for cz: float in [-6.2, 7.6, 11.0]:
		for s: float in [-1.0, 1.0]:
			_cannon(Vector3(s * 4.55, H, cz), s)
	_b.cyl(dark, Vector3(0, H, 7.4), Vector3(0, H + 0.95, 7.4), 0.55, 0.42, 10)
	_cyl_col(Vector3(0, H, 7.4), 0.6, 1.0)
	for k in 6:
		var an := TAU * k / 6.0
		_sm.beam(Settlement.m_old(), Vector3(0, H + 0.8, 7.4), Vector3(cos(an) * 1.25, H + 0.8, 7.4 + sin(an) * 1.25), 0.09, 0.09)
	_heap(Vector3(-4.7, H, 0.2), 1.9, 0.75, 2.6, true, 1)
	_heap(Vector3(-4.6, H, 9.3), 1.6, 0.55, 1.6, true, 2)
	_heap(Vector3(4.8, H, -1.6), 1.5, 0.6, 2.0, true, 3)
	_heap(Vector3(4.6, H, -12.0), 1.8, 0.8, 2.2, true, 4)
	_heap(Vector3(-2.6, H, 14.9), 2.4, 0.3, 1.6, false, 5)
	_heap(Vector3(3.2, H, 0.0), 2.2, 0.14, 1.8, false, 0)
	# khúc cột gãy gác ngang mạn trái
	var fa := Vector3(-2.2, H + 0.3, 4.6)
	var fb := Vector3(-9.2, H + 1.55, 8.4)
	_b.cyl(dark, fa, fb, 0.34, 0.22, 9)
	_sm.beam(_m_snow(), fa + Vector3(0, 0.33, 0), fb + Vector3(0, 0.22, 0), 0.34, 0.1)
	var fs := BoxShape3D.new()
	fs.size = Vector3(0.6, 0.6, fa.distance_to(fb))
	_col(fs, GeoKit.beam_xf(fa, fb))
	_draped_sail(_hw(-10.0, L, W), -10.0, H + 1.1, 1.0)
	await _pause()
	# Khoang thuyền trưởng dưới lầu lái
	var wood := Settlement.m_dark()
	var z1 := -14.0
	var z0 := -L * 0.5 + 0.2
	var wc := 3.6
	var zc := (z0 + z1) * 0.5
	for s2: float in [-1.0, 1.0]:
		_box(wood, Vector3(0.25, 2.6, z1 - z0), Vector3(s2 * wc, H + 1.3, zc))
		_box(wood, Vector3(wc - 0.7, 2.6, 0.25), Vector3(s2 * (0.7 + (wc - 0.7) * 0.5), H + 1.3, z1))
		for wz: float in [-16.2, -19.8]:
			_sm.box(dark, Vector3(0.06, 0.9, 1.1), Transform3D(Basis(), Vector3(s2 * (wc + 0.14), H + 1.55, wz)), 0.0)
			_sm.box(_m_ice(), Vector3(0.04, 0.7, 0.9), Transform3D(Basis(), Vector3(s2 * (wc + 0.18), H + 1.55, wz)), 0.0)
	_box(wood, Vector3(1.4, 0.4, 0.25), Vector3(0, H + 2.4, z1))
	_door(Settlement.m_old(), Vector3(1.4, 2.2, 0.14), Vector3(0, H + 1.1, z1 - 0.2), 0.0, Vector3(1.45, 0, 0))
	_item("lock", Vector3(0, H + 0.9, z1 + 0.7), {"r": 1.5})
	_note(Vector3(-2.6, H, -17.0), 1, Vector3(1.0, 0, 0))
	_fchest(Vector3(1.6, H, -22.0), 0.0, Vector3(0, 0, 1.2))
	_box(Settlement.m_wood(), Vector3(1.1, 0.5, 2.1), Vector3(-2.5, H + 0.25, -21.6))        # giường
	_box(Settlement.m_canvas(1), Vector3(1.0, 0.12, 1.5), Vector3(-2.5, H + 0.56, -21.4), 0.0, false, 0.05)
	_box(Settlement.m_old(), Vector3(1.3, 0.1, 0.8), Vector3(2.6, H + 0.8, -16.4))           # bàn hải đồ
	_box(dark, Vector3(0.12, 0.76, 0.12), Vector3(2.6, H + 0.38, -16.4))
	_b.box(_m_snow(), Vector3(0.8, 0.015, 0.55), Transform3D(Basis(Vector3.UP, 0.3), Vector3(2.6, H + 0.86, -16.4)), 0.0)
	_lamp(Vector3(0, H + 2.2, -18.0), Color(0.75, 0.86, 1.0), 1.0, 8.0)
	_cover(Vector3(0, H + 1.35, zc), Vector3(W - 0.3, 1.4, (z1 - z0) * 0.5))
	await _pause()
	# Hầm: thùng, võng, sổ kho, chìa khoá
	for p: Vector3 in [Vector3(4.7, 0, 9.0), Vector3(4.7, 0, 8.0), Vector3(4.6, 0, 6.9), Vector3(-4.9, 0, -2.0), Vector3(-4.9, 0, -3.0),
			Vector3(4.9, 0, -5.0), Vector3(4.9, 0, -12.0), Vector3(4.9, 0, -13.1), Vector3(3.3, 0, -19.4), Vector3(4.0, 0, -18.3), Vector3(4.3, 0, -17.2)]:
		_barrel(p)
	_crate(Vector3(2.6, 0, -22.0), 1.1, 0.4)
	_crate(Vector3(1.2, 0, -22.6), 0.9, -0.2)
	_crate(Vector3(2.6, 0, 17.0), 1.2, 0.3)
	_crate(Vector3(-3.0, 0, 18.0), 0.9, 0.1)
	for hz: float in [-15.0, -11.5, -8.0, 6.0, 9.5]:
		_box(_m_sail(), Vector3(1.0, 0.1, 2.2), Vector3(-4.4, 1.4, hz), 0.0, true, 0.02, true)
		for ez: float in [-1.05, 1.05]:
			_sm.cyl(Settlement.m_rope(), Vector3(-4.4, 1.42, hz + ez), Vector3(-4.4, H - 0.4, hz + ez * 1.3), 0.02, 0.02, 4, false)
	_note(Vector3(-2.8, 0, 16.0), 0, Vector3(1.0, 0, 0))
	if not fhas(_id, "key"):
		var key := Node3D.new()
		key.position = Vector3(3.3, 1.04, -19.4)
		_root.add_child(key)
		var kb := GeoKit.Batch.new()
		var gold := GeoKit.flat("frost_key", Color(1.0, 0.8, 0.3), 0.3, 0.8, 0.5)
		kb.cyl(gold, Vector3(-0.12, 0.02, 0), Vector3(0.14, 0.02, 0), 0.025, 0.025, 6)
		kb.cyl(gold, Vector3(-0.18, 0.0, 0), Vector3(-0.18, 0.04, 0), 0.08, 0.08, 8)
		kb.box(gold, Vector3(0.04, 0.03, 0.1), Transform3D(Basis(), Vector3(0.12, 0.02, 0.05)), 0.0)
		kb.flush(key, "Key", 80.0, false)
		_item("key", Vector3(2.3, 0.9, -19.6), {"node": key, "r": 1.7})
	_lamp(Vector3(0, 3.2, 10.0), Color(1.0, 0.72, 0.45), 1.5, 14.0)
	_lamp(Vector3(0, 3.2, -11.0), Color(0.65, 0.80, 1.0), 1.4, 14.0)
	_lamp(Vector3(1.0, 2.6, -19.0), Color(1.0, 0.72, 0.45), 0.7, 7.0)
	await _pause()
	await _ice_pack(L, W, [[1.0, 1.0, 5.4]], 11, -1.0)
	await _pause()
	_trail(Vector3(lx + 0.8, 0, 4.0), Vector3(17.0, 0, 17.0))
	_burnt_camp(Vector3(18.5, _gy(18.5, 18.5), 18.5))


## Lầu lái ở đuôi: sàn trên khoang thuyền trưởng, lan can, cầu thang mạn trái, bánh lái, đèn đuôi.
func _quarterdeck(length: float, w: float, h: float) -> void:
	var dark := Settlement.m_dark()
	var plank := Settlement.m_wood()
	var qz := -14.0
	var qy := h + 2.85
	var z := -length * 0.5
	while z < qz - 0.1:
		var z2 := minf(z + 2.5, qz)
		var zm := (z + z2) * 0.5
		var hw := _hw(zm, length, w) - 0.3
		_box(plank, Vector3(hw * 2.0, 0.25, z2 - z), Vector3(0, qy - 0.125, zm), 0.0, true, 0.02)
		for s: float in [-1.0, 1.0]:
			# vách hông liền từ mép mạn lên sàn lầu lái, có cửa sổ đóng băng
			var wa := Vector3(s * _hw(z, length, w), 0, z)
			var wb := Vector3(s * _hw(z2, length, w), 0, z2)
			var y0 := h + 0.95
			var y1 := qy - 0.2
			var ws := BoxShape3D.new()
			ws.size = Vector3(0.3, y1 - y0, wa.distance_to(wb) + 0.05)
			var mid := Vector3(0, (y0 + y1) * 0.5, 0)
			_col(ws, GeoKit.beam_xf(wa + mid, wb + mid))
			var yk := y0
			var kk := 0
			while yk < y1 - 0.02:
				var sh := minf(0.45, y1 - yk)
				var yy := Vector3(0, yk + sh * 0.5, 0)
				_b.box(_m_hull(kk % 2 == 0), Vector3(0.34, sh, wa.distance_to(wb) + 0.05), GeoKit.beam_xf(wa + yy, wb + yy), 0.0)
				yk += sh
				kk += 1
			var wm := (wa + wb) * 0.5 + Vector3(s * 0.19, h + 1.85, 0)
			_sm.box(dark, Vector3(0.05, 0.75, 0.9), Transform3D(GeoKit.beam_xf(wa, wb).basis, wm), 0.0)
			_sm.box(_m_ice(), Vector3(0.04, 0.55, 0.7), Transform3D(GeoKit.beam_xf(wa, wb).basis, wm + Vector3(s * 0.04, 0, 0)), 0.0)
			var ra := Vector3(s * (_hw(z, length, w) - 0.4), qy, z)
			var rb := Vector3(s * (_hw(z2, length, w) - 0.4), qy, z2)
			var cs := BoxShape3D.new()
			cs.size = Vector3(0.14, 0.95, ra.distance_to(rb))
			_col(cs, GeoKit.beam_xf(ra + Vector3(0, 0.47, 0), rb + Vector3(0, 0.47, 0)))
			_b.beam(dark, ra + Vector3(0, 0.95, 0), rb + Vector3(0, 0.95, 0), 0.18, 0.1)
			_sm.beam(_m_snow(), ra + Vector3(0, 1.05, 0), rb + Vector3(0, 1.05, 0), 0.14, 0.09)
			for j in 4:
				var q := ra.lerp(rb, (j + 0.5) / 4.0)
				_sm.cyl(dark, q, q + Vector3(0, 0.92, 0), 0.05, 0.05, 6, false)
		z = z2
	# lan can trước, chừa lối cầu thang x ∈ [-5.3, -3.9]
	var edge := w - 0.4
	for seg: Array in [[-edge, -5.3], [-3.9, edge]]:
		var x0 := float(seg[0])
		var x1 := float(seg[1])
		if x1 - x0 < 0.15:
			continue
		var cs2 := BoxShape3D.new()
		cs2.size = Vector3(x1 - x0, 0.95, 0.14)
		_col(cs2, Transform3D(Basis(), Vector3((x0 + x1) * 0.5, qy + 0.47, qz - 0.08)))
		_b.beam(dark, Vector3(x0, qy + 0.95, qz - 0.08), Vector3(x1, qy + 0.95, qz - 0.08), 0.18, 0.1)
		_sm.beam(_m_snow(), Vector3(x0, qy + 1.05, qz - 0.08), Vector3(x1, qy + 1.05, qz - 0.08), 0.14, 0.09)
		var x := x0 + 0.2
		while x < x1:
			_sm.cyl(dark, Vector3(x, qy, qz - 0.08), Vector3(x, qy + 0.92, qz - 0.08), 0.05, 0.05, 6, false)
			x += 0.6
	for i in 16:
		var ix := -w + 0.6 + i * (w * 2.0 - 1.2) / 15.0
		if ix < -5.3 or ix > -3.9:
			_icicle(Vector3(ix, qy - 0.25, qz + 0.04), 0.2 + float((i * 5) % 4) * 0.12, 0.05)
	_ramp(plank, Vector3(-4.6, h, qz + 4.6), Vector3(-4.6, qy, qz), 1.3, 0.25, false)
	for k in 8:
		var f := (k + 0.5) / 8.0
		_sm.box(dark, Vector3(1.24, 0.06, 0.16), Transform3D(Basis(), Vector3(-4.6, h + (qy - h) * f + 0.03, qz + 4.6 * (1.0 - f))), 0.01)
	_sm.beam(dark, Vector3(-3.92, h + 1.0, qz + 4.5), Vector3(-3.92, qy + 1.0, qz), 0.1, 0.1)
	_sm.cyl(dark, Vector3(-3.92, h, qz + 4.5), Vector3(-3.92, h + 1.0, qz + 4.5), 0.06, 0.06, 6, false)
	# Bánh lái trước cột sau
	var wz := -16.4
	_box(dark, Vector3(0.35, 0.9, 0.35), Vector3(0, qy + 0.45, wz))
	var hub := Vector3(0, qy + 1.15, wz + 0.26)
	for k2 in 8:
		var a0 := TAU * k2 / 8.0
		var a1 := TAU * (k2 + 1) / 8.0
		var p0 := hub + Vector3(cos(a0), sin(a0), 0) * 0.55
		var p1 := hub + Vector3(cos(a1), sin(a1), 0) * 0.55
		_sm.cyl(Settlement.m_old(), p0, p1, 0.05, 0.05, 5, false)
		_sm.cyl(Settlement.m_old(), hub, hub + Vector3(cos(a0), sin(a0), 0) * 0.72, 0.035, 0.035, 5, false)
	_heap(Vector3(3.6, qy, -21.0), 1.9, 0.6, 2.2, true, 2)
	_heap(Vector3(-3.2, qy, -22.4), 1.7, 0.45, 1.4, false, 4)
	_b.box(_m_snow(), Vector3(2.6, 0.05, 3.4), Transform3D(Basis(Vector3.UP, 0.2), Vector3(2.0, qy + 0.02, -17.0)), 0.0)


## Sân mũi nâng cao: sàn, vách, cầu thang, chuông, mỏ neo, hình đầu mũi (con nhạn trắng).
func _forecastle(length: float, w: float, h: float) -> void:
	var dark := Settlement.m_dark()
	var plank := Settlement.m_wood()
	var fz := 16.5
	var fy := h + 1.5
	var z := fz
	while z < length * 0.5 - 0.3:
		var z2 := minf(z + 2.0, length * 0.5 - 0.2)
		var zm := (z + z2) * 0.5
		var hw := _hw(zm, length, w) - 0.25
		_box(plank, Vector3(hw * 2.0, 0.25, z2 - z), Vector3(0, fy - 0.125, zm), 0.0, true, 0.02)
		for s: float in [-1.0, 1.0]:
			var ra := Vector3(s * maxf(_hw(z, length, w) - 0.35, 0.3), fy, z)
			var rb := Vector3(s * maxf(_hw(z2, length, w) - 0.35, 0.3), fy, z2)
			var cs := BoxShape3D.new()
			cs.size = Vector3(0.14, 0.95, ra.distance_to(rb))
			_col(cs, GeoKit.beam_xf(ra + Vector3(0, 0.47, 0), rb + Vector3(0, 0.47, 0)))
			_b.beam(dark, ra + Vector3(0, 0.95, 0), rb + Vector3(0, 0.95, 0), 0.18, 0.1)
			_sm.beam(_m_snow(), ra + Vector3(0, 1.05, 0), rb + Vector3(0, 1.05, 0), 0.14, 0.09)
			for j in 3:
				var q := ra.lerp(rb, (j + 0.5) / 3.0)
				_sm.cyl(dark, q, q + Vector3(0, 0.92, 0), 0.05, 0.05, 6, false)
		z = z2
	var fw := _hw(fz, length, w) - 0.25
	_box(_m_hull(true), Vector3(fw * 2.0, fy - h - 0.2, 0.22), Vector3(0, h + (fy - h - 0.2) * 0.5, fz + 0.15))
	for i in 14:
		var ix := -fw + 0.3 + i * (fw * 2.0 - 0.6) / 13.0
		if absf(ix - 2.2) > 0.75:
			_icicle(Vector3(ix, fy - 0.25, fz + 0.02), 0.15 + float((i * 3) % 4) * 0.1, 0.045)
	_ramp(plank, Vector3(2.2, h, fz - 2.3), Vector3(2.2, fy, fz), 1.3, 0.25, false)
	for k in 5:
		var f := (k + 0.5) / 5.0
		_sm.box(dark, Vector3(1.24, 0.06, 0.16), Transform3D(Basis(), Vector3(2.2, h + (fy - h) * f + 0.03, fz - 2.3 * (1.0 - f))), 0.01)
	# chuông đồng
	_box(dark, Vector3(0.12, 1.3, 0.12), Vector3(-0.55, fy + 0.65, 18.2))
	_box(dark, Vector3(0.12, 1.3, 0.12), Vector3(0.55, fy + 0.65, 18.2))
	_sm.beam(dark, Vector3(-0.66, fy + 1.34, 18.2), Vector3(0.66, fy + 1.34, 18.2), 0.14, 0.12)
	_b.cyl(_m_bronze(), Vector3(0, fy + 0.72, 18.2), Vector3(0, fy + 1.22, 18.2), 0.28, 0.12, 10)
	_icicle(Vector3(0.18, fy + 0.72, 18.2), 0.25, 0.045)
	_heap(Vector3(-1.9, fy, 19.4), 1.6, 0.55, 2.0, true, 3)
	# mỏ neo treo hai bên mũi (cao hơn đầu người)
	for s2: float in [-1.0, 1.0]:
		var ax := s2 * (_hw(19.5, length, w) + 0.45)
		var top := Vector3(ax, h + 0.9, 19.5)
		var low := Vector3(ax, h - 1.5, 19.5)
		var iron := Settlement.m_iron()
		_b.cyl(iron, top, low, 0.11, 0.11, 8)
		_b.beam(dark, top + Vector3(0, -0.25, -0.8), top + Vector3(0, -0.25, 0.8), 0.14, 0.14)
		for e: float in [-1.0, 1.0]:
			_b.cyl(iron, low, low + Vector3(0, 0.55, e * 0.75), 0.11, 0.07, 6)
			_icicle(low + Vector3(0, 0.3, e * 0.4), 0.3, 0.05)
	# con nhạn trắng dưới xà mũi
	var th := h + 1.0 + 1.7
	var base := Vector3(0, th - 0.75, length * 0.5 + 1.75)
	var white := _m_snow()
	_b.mesh(GeoKit.rock_mesh(1), Transform3D(Basis.from_scale(Vector3(0.75, 0.7, 1.25)), base), white)
	_b.cyl(white, base + Vector3(0, 0.15, 0.5), base + Vector3(0, 0.85, 1.05), 0.2, 0.11, 7)
	_b.cyl(white, base + Vector3(0, 0.85, 1.05), base + Vector3(0, 0.86, 1.4), 0.15, 0.11, 7)
	_b.cyl(GeoKit.flat("frost_beak", Color(0.75, 0.45, 0.12), 0.6), base + Vector3(0, 0.84, 1.4), base + Vector3(0, 0.74, 1.78), 0.08, 0.0, 6)
	for s3: float in [-1.0, 1.0]:
		for j2 in 3:
			_b.beam(white, base + Vector3(s3 * 0.35, 0.1 - j2 * 0.14, 0.2), base + Vector3(s3 * (0.95 - j2 * 0.14), 0.55 - j2 * 0.2, -1.0), 0.06, 0.26)


## Đuôi tàu: cửa kính phòng thuyền trưởng, gờ chạm, hai đèn lồng đóng băng.
func _stern_dress(length: float, w: float, h: float) -> void:
	var dark := Settlement.m_dark()
	var end := -length * 0.5
	var z := end - 0.72          # mặt ngoài vách kính
	var hw := _hw(end, length, w)
	var wide := hw * 2.0 + 0.4
	# mặt vát từ thân lên vách kính (cao quá đầu người đứng trên băng)
	var a := Vector3(0, h * 0.45, end - 0.18)
	var b := Vector3(0, h + 0.05, z + 0.1)
	_box_xf(_m_hull(), Vector3(wide, 0.2, a.distance_to(b)), GeoKit.beam_xf(a, b), true, 0.02)
	for s0: float in [-1.0, -0.34, 0.34, 1.0]:
		var side := Vector3(s0 * (hw + 0.1), 0, 0)
		_b.beam(dark, a + side + Vector3(0, -0.05, -0.1), b + side + Vector3(0, -0.05, -0.1), 0.24, 0.2)
	for s1: float in [-1.0, 1.0]:
		_b.box(_m_hull(true), Vector3(0.18, h * 0.3, 0.4), Transform3D(Basis(), Vector3(s1 * (hw + 0.1), h * 0.85, end - 0.34)), 0.0)
	_box(_m_hull(true), Vector3(wide, 3.6, 0.77), Vector3(0, h + 1.8, end - 0.335), 0.0, true, 0.04)
	for y: float in [h + 0.05, h + 1.7, h + 3.55]:
		_b.beam(dark, Vector3(-hw - 0.3, y, z - 0.03), Vector3(hw + 0.3, y, z - 0.03), 0.2, 0.18)
		_sm.beam(_m_snow(), Vector3(-hw - 0.3, y + 0.12, z - 0.08), Vector3(hw + 0.3, y + 0.12, z - 0.08), 0.16, 0.06)
	for i2 in 13:
		_icicle(Vector3(-hw + i2 * hw / 6.0, h - 0.05, z - 0.02), 0.2 + float((i2 * 5) % 4) * 0.14, 0.05)
	var glass := GeoKit.flat("frost_glass", Color(0.24, 0.34, 0.44), 0.08, 0.5)
	for i in 5:
		var x := -hw * 0.72 + i * hw * 0.36
		_b.box(dark, Vector3(1.0, 1.25, 0.08), Transform3D(Basis(), Vector3(x, h + 0.95, z - 0.02)), 0.02)
		_b.box(glass, Vector3(0.82, 1.05, 0.04), Transform3D(Basis(), Vector3(x, h + 0.95, z - 0.07)), 0.0)
		_sm.box(dark, Vector3(0.06, 1.05, 0.02), Transform3D(Basis(), Vector3(x, h + 0.95, z - 0.1)), 0.0)
		_sm.box(dark, Vector3(0.82, 0.06, 0.02), Transform3D(Basis(), Vector3(x, h + 0.95, z - 0.1)), 0.0)
		_icicle(Vector3(x + 0.3, h + 0.32, z - 0.08), 0.45, 0.06)
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * (hw - 0.3), h + 3.6, z + 0.2)
		_b.cyl(Settlement.m_iron(), p, p + Vector3(0, 0.5, 0), 0.06, 0.06, 6)
		_b.cyl(glass, p + Vector3(0, 0.5, 0), p + Vector3(0, 1.0, 0), 0.18, 0.26, 6)
		_b.cyl(Settlement.m_iron(), p + Vector3(0, 1.0, 0), p + Vector3(0, 1.3, 0), 0.3, 0.02, 6)


# ---------- Tàu Gấu Biển: chui qua mạn toác vào hầm, cạy ván giấu, leo thang lên boong ----------

func _b_ship_b() -> void:
	var L := 24.0
	var W := 4.4
	var H := 3.1
	await _hull(L, W, H, [[-1.0, -1.5, 3.5]], [], Vector2(-7.0, -3.4), 0.8)
	await _pause()
	_mast(-9.8, H, 17.0, [[8.0, 9.5, 1], [13.0, 6.5, 0]], _hw(-9.8, L, W), 0.3, -1.0)
	# Cột buồm trước gãy đổ xuống băng
	var fa := Vector3(5.6, 0.45, 2.0)
	var fb := Vector3(15.0, 0.35, 8.4)
	_b.cyl(Settlement.m_dark(), fa, fb, 0.34, 0.2, 9)
	_sm.beam(_m_snow(), fa + Vector3(0, 0.32, 0), fb + Vector3(0, 0.2, 0), 0.34, 0.1)
	var log_s := BoxShape3D.new()
	log_s.size = Vector3(0.6, 0.6, fa.distance_to(fb))
	_col(log_s, GeoKit.beam_xf(fa, fb))
	_b.cyl(Settlement.m_dark(), Vector3(0, H, 1.6), Vector3(0.1, H + 1.4, 1.6), 0.34, 0.3, 9)      # gốc cột gãy
	_cyl_col(Vector3(0, H, 1.6), 0.36, 1.4)
	for j in 5:
		_sm.cyl(Settlement.m_dark(), Vector3(cos(j * 1.3) * 0.18, H + 1.3, 1.6 + sin(j * 1.3) * 0.18), Vector3(cos(j * 1.3) * 0.3, H + 1.9 + j * 0.1, 1.6 + sin(j * 1.3) * 0.3), 0.09, 0.0, 4, false)
	for k0 in 2:
		var y0 := 1.0 + k0 * 0.2
		FrostKit.crumple(_b, Transform3D(Basis(Vector3.UP, 0.6 + k0 * 1.2), Vector3(9.0 + k0 * 2.4, 0.03 * y0, 4.0 + k0 * 2.2)), 3.4, 2.6, k0 + 1)
	await _pause()
	# Ván gãy quanh chỗ toác
	for i in 5:
		var q := Vector3(-W - 1.2 - float(i % 3) * 0.6, 0.08, -2.6 + i * 1.6)
		if absf(q.z - 1.0) < 1.2:
			q.x -= 1.6
		_sm.box(Settlement.m_old(), Vector3(0.3, 0.1, 1.6), Transform3D(Basis(Vector3.UP, i * 1.1), q), 0.02)
	for k1 in 4:
		var bz := -1.4 + k1 * 1.6
		_sm.cyl(Settlement.m_old(), Vector3(-W - 0.1, H - 0.4, bz), Vector3(-W - 0.5, H - 1.2 - float(k1 % 2) * 0.3, bz + 0.3), 0.08, 0.0, 4, false)
	await _pause()
	# Vách ngăn khoang mũi + tấm ván giấu
	var zb := 5.5
	var wb := _hw(zb, L, W) - 0.2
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
	for p: Vector3 in [Vector3(-3.0, 0, -9.0), Vector3(-2.2, 0, -10.4), Vector3(3.4, 0, 1.0), Vector3(3.4, 0, 2.0)]:
		_barrel(p)
	_crate(Vector3(2.2, 0, -10.6), 1.0, 0.2)
	_lamp(Vector3(0, 2.4, -6.0), Color(0.65, 0.80, 1.0), 0.9, 9.0)
	_lamp(Vector3(-2.5, 2.2, 1.0), Color(0.75, 0.86, 1.0), 0.8, 7.0)
	await _pause()
	# Vết khắc trên sàn boong gần mũi
	for k in 7:
		_sm.box(_m_ink(), Vector3(1.1 if k % 3 != 2 else 0.6, 0.01, 0.05), Transform3D(Basis(Vector3.UP, 0.06 * (k % 2)), Vector3(1.4, H + 0.03, 3.0 + k * 0.18)), 0.0)
	_item("note", Vector3(1.4, H + 0.9, 3.5), {"n": 1, "r": 1.6})
	_crate(Vector3(-2.6, H, 4.0), 0.9, 0.3)
	_barrel(Vector3(2.8, H, -1.0))
	await _pause()
	# Đồ nghề săn cá voi: nồi nấu mỡ, lao móc dựng ở mạn
	_box(Settlement.m_stone(), Vector3(1.5, 0.5, 1.5), Vector3(-2.3, H + 0.25, -1.4))
	_b.cyl(Settlement.m_iron(), Vector3(-2.3, H + 0.5, -1.4), Vector3(-2.3, H + 1.15, -1.4), 0.45, 0.66, 11)
	_b.cyl(_m_snow(), Vector3(-2.3, H + 1.1, -1.4), Vector3(-2.3, H + 1.25, -1.4), 0.55, 0.3, 11)
	_cyl_col(Vector3(-2.3, H + 0.5, -1.4), 0.66, 0.75)
	for h2 in 4:
		var hz := 6.2 + h2 * 0.5
		var hx := _hw(hz, L, W) - 0.5
		_sm.cyl(Settlement.m_old(), Vector3(hx - 0.25, H, hz), Vector3(hx + 0.12, H + 2.5, hz + 0.1), 0.035, 0.035, 5)
		_sm.cyl(Settlement.m_iron(), Vector3(hx + 0.12, H + 2.5, hz + 0.1), Vector3(hx + 0.2, H + 3.0, hz + 0.12), 0.07, 0.0, 4)
	_heap(Vector3(-2.9, H, 7.0), 1.5, 0.55, 1.8, true, 1)
	_heap(Vector3(3.2, H, -7.6), 1.4, 0.5, 1.8, true, 4)
	_heap(Vector3(-3.0, H, -5.6), 1.2, 0.35, 1.4, false, 2)
	_draped_sail(_hw(-5.0, L, W), -5.0, H + 1.1, 1.0)
	await _pause()
	await _ice_pack(L, W, [[-1.0, -2.8, 4.8]], 21, 1.0)
	await _pause()
	_trail(Vector3(-W - 0.8, 0, 1.0), Vector3(-15.0, 0, -9.0))
	_burnt_camp(Vector3(-16.5, _gy(-16.5, -10.0), -10.0))


# ---------- Thương thuyền Kim Quy: theo dốc tuyết lên boong, trèo đài quan sát, đào rương ----------

func _b_ship_c() -> void:
	var L := 34.0
	var W := 5.4
	var H := 1.9
	var dark := Settlement.m_dark()
	await _hull(L, W, H, [], [[1.0, -5.2, -2.8]], Vector2.ZERO, 1.2)
	await _pause()
	_ramp(_m_snow(), Vector3(W + 4.4, 0.0, -4.0), Vector3(W + 0.25, H, -4.0), 2.2, 0.5, false)
	for sz: float in [-1.0, 1.0]:
		_heap(Vector3(W + 2.6, 0.0, -4.0 + sz * 1.25), 1.7, 0.6, 1.5, true, 2 + int(sz))
		_heap(Vector3(W + 1.2, 0.0, -4.0 + sz * 1.3), 1.6, 1.15, 1.7, true, 4 + int(sz))
	var py := H + 7.0
	_mast(4.0, H, 22.0, [[10.2, 12.0, 0], [17.0, 8.0, 1]], _hw(4.0, L, W), 0.3, 1.0)
	await _pause()
	_mast(-6.0, H, 17.0, [[7.5, 10.0, 1], [12.6, 7.0, 2]], W, 0.3, -1.0)
	await _pause()
	await _pause()
	# Đài quan sát: sàn phía mũi của cột; mép sàn lùi 0,35 m khỏi người đang leo thang (không lún vào ván)
	_box(Settlement.m_wood(), Vector3(2.4, 0.2, 1.6), Vector3(0, py - 0.1, 6.15), 0.0, true, 0.02)
	_b.beam(dark, Vector3(1.0, py - 1.8, 4.1), Vector3(1.0, py - 0.2, 6.4), 0.16, 0.16)
	_b.beam(dark, Vector3(-1.0, py - 1.8, 4.1), Vector3(-1.0, py - 0.2, 6.4), 0.16, 0.16)
	_b.beam(dark, Vector3(-1.1, py - 1.8, 4.1), Vector3(1.1, py - 1.8, 4.1), 0.14, 0.14)
	for s: float in [-1.0, 1.0]:
		_box(dark, Vector3(0.1, 0.9, 1.6), Vector3(s * 1.15, py + 0.45, 6.15), 0.0, true, 0.02)
	_box(dark, Vector3(2.4, 0.9, 0.1), Vector3(0, py + 0.45, 6.9), 0.0, true, 0.02)
	for i in 6:
		_icicle(Vector3(-1.0 + i * 0.4, py - 0.2, 6.9), 0.25 + float(i % 3) * 0.18, 0.05)
	# Thang treo ngay mép sàn, người leo quay mặt vào sàn nên tới đỉnh là chống tay đu thẳng lên.
	var rung := _rope_ladder(0.0, 5.30, H, py, Vector3(-1, 0, 0))
	rung["lip"] = Vector3(0, py, 5.38)
	var a := Vector3(0, H, 4.96)
	var b := Vector3(0, py, 4.96)
	var over := Vector3(0, py, 5.95)
	_item("up", Vector3(0, H + 0.9, 5.4), {"a": a, "b": b, "over": over, "ladder": rung, "r": 1.6})
	_item("down", over + Vector3(0, 0.9, 0), {"a": a, "b": b, "over": over, "ladder": rung, "r": 1.2})
	_b.box(_m_snow(), Vector3(0.34, 0.04, 0.26), Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.75, py + 0.03, 6.5)), 0.0)
	_item("note", Vector3(0.65, py + 0.9, 6.4), {"n": 1, "r": 1.3})
	_note(Vector3(-3.2, H, -9.0), 0, Vector3(1.0, 0, 0))
	for p: Vector3 in [Vector3(3.6, H, 8.0), Vector3(-3.8, H, 1.0), Vector3(-3.8, H, 0.0), Vector3(2.8, H, -11.0)]:
		_barrel(p)
	_crate(Vector3(3.0, H, -9.6), 1.2, 0.2)
	_crate(Vector3(-2.0, H, 11.0), 1.0, 0.7)
	_crate(Vector3(-0.8, H, 11.6), 0.9, 0.1)
	_crate(Vector3(-1.4, H + 0.95, 11.3), 0.7, 0.4)
	await _pause()
	# Buồng đuôi đóng kín (đã sập cửa), cửa sổ đóng băng
	_box(_m_hull(true), Vector3(6.4, 2.3, 3.0), Vector3(0, H + 1.15, -14.6))
	_box(dark, Vector3(6.8, 0.2, 3.4), Vector3(0, H + 2.4, -14.6))
	_b.box(_m_snow(), Vector3(6.5, 0.3, 3.1), Transform3D(Basis(), Vector3(0, H + 2.64, -14.6)), 0.14)
	for wx: float in [-2.2, 0.0, 2.2]:
		_sm.box(dark, Vector3(1.0, 1.0 if wx != 0.0 else 1.9, 0.08), Transform3D(Basis(), Vector3(wx, H + (1.35 if wx != 0.0 else 0.95), -13.08)), 0.02)
		if wx != 0.0:
			_sm.box(_m_ice(), Vector3(0.8, 0.8, 0.04), Transform3D(Basis(), Vector3(wx, H + 1.35, -13.02)), 0.0)
	for i2 in 11:
		_icicle(Vector3(-3.0 + i2 * 0.6, H + 2.3, -12.92), 0.2 + float((i2 * 7) % 4) * 0.14, 0.05)
	_heap(Vector3(-4.2, H, -6.6), 1.5, 0.6, 2.0, true, 1)
	_heap(Vector3(4.2, H, 2.6), 1.6, 0.7, 2.2, true, 2)
	_heap(Vector3(-3.5, H, 9.6), 1.8, 0.65, 1.8, true, 3)
	_heap(Vector3(2.0, H, -12.4), 2.6, 0.4, 1.4, false, 4)
	_draped_sail(-_hw(6.0, L, W), 6.0, H + 1.1, -1.0)
	await _pause()
	await _ice_pack(L, W, [[1.0, -6.0, -2.0]], 31, -1.0, 0.65)
	await _pause()
	await _pause()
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
	# Trần đá, trên là mái dốc hai bên lợp ván phủ tuyết (kiểu nhà dài Bắc Âu)
	_box(blk, Vector3(13.4, 0.5, 12.6), Vector3(0, T + H + 0.25, -1.6))
	_nordic_roof(T + H + 0.42)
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
	_temple_dress(T, H, gz, gy)
	_cover(Vector3(0, T + (H + 0.3) * 0.5, -1.6), Vector3(6.4, (H + 0.3) * 0.5, 6.35))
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


## Trang trí đền: cột chạm, bia chữ rune quanh cửa, khiên tròn, trụ áp tường, tượng đá canh, giỏ lửa sắt, lan can bậc
## thang, giá giáo khiên, đá rune dựng, cột gỗ treo khiên, tuyết dồn chân tường.
func _temple_dress(T: float, H: float, gz: float, gy: float) -> void:
	var blk := _m_block()
	var st := _m_stone()
	var ink := _m_ink()
	var snow := _m_snow()
	var rune := GeoKit.flat("frost_rune", Color(0.30, 0.72, 1.0), 0.6, 0.0, 1.8)
	# Cột trước: đế, đai khắc, rãnh dọc, công xôn, ấn phát sáng
	for sx: float in [-1.0, 1.0]:
		var c := Vector3(sx * 4.6, T, 6.6)
		_b.cyl(blk, c, c + Vector3(0, 0.35, 0), 0.68, 0.58, 10)
		for yy: float in [0.75, 2.0, 3.25]:
			_b.cyl(blk, c + Vector3(0, yy, 0), c + Vector3(0, yy + 0.18, 0), 0.53, 0.53, 10)
			_sm.cyl(ink, c + Vector3(0, yy + 0.22, 0), c + Vector3(0, yy + 0.28, 0), 0.47, 0.47, 10, false)
		for j in 8:
			var an := TAU * j / 8.0
			_sm.box(ink, Vector3(0.05, 0.85, 0.03), Transform3D(Basis(Vector3.UP, an), c + Vector3(sin(an) * 0.44, 1.45, cos(an) * 0.44)), 0.0)
		_sm.box(rune, Vector3(0.16, 0.22, 0.04), Transform3D(Basis(), c + Vector3(0, 2.65, 0.44)), 0.0)
		_box(blk, Vector3(1.7, 0.2, 0.7), c + Vector3(0, 3.98, 0), 0.0, false)
	# Mặt trước (z = 4.2): khung cửa, đầu cửa chạm răng cưa, vòng sóng đá, hai tấm bia khắc, ô phù điêu
	for sx2: float in [-1.0, 1.0]:
		_box(blk, Vector3(0.34, 3.3, 0.24), Vector3(sx2 * 1.82, T + 1.65, 4.28))
		_box(blk, Vector3(0.8, 2.6, 0.1), Vector3(sx2 * 2.75, T + 1.75, 4.24), 0.0, false, 0.03)
		_runes(Vector3(sx2 * 2.75, T + 1.75, 4.3), 2, 5, 0.4, ink, int(sx2) + 3)
		_box(blk, Vector3(1.5, 1.7, 0.12), Vector3(sx2 * 4.55, T + 2.15, 4.24), 0.0, false, 0.03)
		for s0: float in [-1.0, 1.0]:
			_b.beam(Settlement.m_dark(), Vector3(sx2 * 4.55 - s0 * 0.62, T + 1.35, 4.34), Vector3(sx2 * 4.55 + s0 * 0.62, T + 2.98, 4.34), 0.06, 0.05)
			_b.beam(Settlement.m_iron(), Vector3(sx2 * 4.55 + s0 * 0.6, T + 2.95, 4.34), Vector3(sx2 * 4.55 + s0 * 0.74, T + 3.3, 4.34), 0.1, 0.03)
		_shield(Vector3(sx2 * 4.55, T + 2.15, 4.42), 0.0, 0.6, sx2 > 0.0)
	_box(blk, Vector3(4.6, 0.4, 0.3), Vector3(0, T + 3.42, 4.3), 0.0, false, 0.05)
	for i in 15:
		_sm.box(st, Vector3(0.14, 0.16, 0.08), Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(-1.96 + i * 0.28, T + 3.42, 4.47)), 0.0)
	_b.cyl(blk, Vector3(0, T + 4.05, 4.15), Vector3(0, T + 4.05, 4.36), 0.56, 0.56, 14)
	var prev := Vector3(0, T + 4.05, 4.39)
	for k2 in range(1, 30):
		var a3 := k2 * 0.55
		var rr := 0.016 * k2
		var cur := Vector3(cos(a3) * rr, T + 4.05 + sin(a3) * rr, 4.39)
		_sm.beam(rune, prev, cur, 0.045, 0.03)
		prev = cur
	# Trụ áp tường hai hông và sau lưng, gờ đầu tường
	for sx3: float in [-1.0, 1.0]:
		for pz: float in [-6.6, -3.4, -0.2, 3.2]:
			_box(blk, Vector3(0.34, H, 0.7), Vector3(sx3 * 6.32, T + H * 0.5, pz))
			_box(blk, Vector3(0.5, 0.3, 0.9), Vector3(sx3 * 6.34, T + 0.15, pz), 0.0, false)
			_box(blk, Vector3(0.5, 0.25, 0.9), Vector3(sx3 * 6.34, T + H - 0.55, pz), 0.0, false)
		_sm.box(rune, Vector3(0.04, 0.5, 0.3), Transform3D(Basis(), Vector3(sx3 * 6.23, T + 2.2, -1.8)), 0.0)
		_box(blk, Vector3(0.45, 0.3, 11.6), Vector3(sx3 * 6.28, T + H - 0.2, -1.7), 0.0, false)
	for px: float in [-5.8, -2.0, 2.0, 5.8]:
		_box(blk, Vector3(0.7, H, 0.34), Vector3(px, T + H * 0.5, -7.52))
	# Xà đá nối hai cột trước với nhau và với tường: khung cổng đứng trước cửa
	_box(blk, Vector3(10.6, 0.42, 0.62), Vector3(0, T + 4.29, 6.6))
	for sx4: float in [-1.0, 1.0]:
		_box(blk, Vector3(0.6, 0.4, 2.2), Vector3(sx4 * 4.6, T + 4.28, 5.2))
	_b.box(snow, Vector3(10.5, 0.16, 0.6), Transform3D(Basis(), Vector3(0, T + 4.55, 6.6)), 0.07)
	_runes(Vector3(0, T + 4.29, 6.92), 14, 1, 0.3, rune, 5)
	# Lan can đá hai bên bậc thang, trụ đầu lan can; bậc mòn lẫn tuyết
	var foot := Vector3(0, gy, gz)
	var head := Vector3(0, T, 7.8)
	for sx5: float in [-1.0, 1.0]:
		# đầu trên lan can dừng trước mép nền, đi ngang trước hiên không vướng trụ
		var a4 := foot + Vector3(sx5 * 2.45, 0.3, 0)
		var b4 := head.lerp(foot, 0.08) + Vector3(sx5 * 2.45, 0.3, 0)
		var xf := GeoKit.beam_xf(a4, b4)
		_box_xf(blk, Vector3(0.34, 0.9, a4.distance_to(b4)), xf)
		_sm.beam(snow, a4 + Vector3(0, 0.52, 0), b4 + Vector3(0, 0.52, 0), 0.28, 0.1)
		for e: Vector3 in [a4, b4]:
			_box(st, Vector3(0.55, 1.5, 0.55), e + Vector3(0, 0.25, 0))
			_b.box(snow, Vector3(0.62, 0.16, 0.62), Transform3D(Basis(), e + Vector3(0, 1.06, 0)), 0.07)
	for k3 in 10:
		var f := (k3 + 0.5) / 10.0
		var side := -1.0 if (k3 * 7) % 3 == 0 else 1.0
		var at := foot.lerp(head, f) + Vector3(side * 1.75, 0.07, 0)
		_sm.box(snow, Vector3(0.6 + float(k3 % 3) * 0.2, 0.08, 0.42), Transform3D(Basis(Vector3.UP, float(k3) * 0.4), at), 0.04)
		_sm.box(ink, Vector3(0.5 + float(k3 % 4) * 0.2, 0.012, 0.04), Transform3D(Basis(Vector3.UP, 0.25 - float(k3 % 3) * 0.25), foot.lerp(head, f) + Vector3(-side * 0.8, 0.085, 0.05)), 0.0)
	# Tượng đá canh hai bên chân bậc (mặt quay ra lối vào), giỏ lửa sắt trên trụ
	for sx6: float in [-1.0, 1.0]:
		_guardian(Vector3(sx6 * 3.8, _gy(sx6 * 3.8, 13.6), 13.6), -sx6 * 0.18, rune)
		var fy := _gy(sx6 * 3.3, 9.9)
		var fp := Vector3(sx6 * 3.3, fy, 9.9)
		_b.cyl(blk, fp - Vector3(0, 0.5, 0), fp + Vector3(0, 1.0, 0), 0.34, 0.24, 8)
		_fire_basket(fp + Vector3(0, 0.98, 0))
		_cyl_col(fp, 0.46, 1.3)
		_fire(fp + Vector3(0, 1.25, 0), 10 + int(sx6 + 1.0), true, 1.0)
	# Giá dựng giáo và khiên trước hiên
	var u := Vector3(3.05, T, 6.7)
	var oak := Settlement.m_dark()
	var iron := Settlement.m_iron()
	for s4: float in [-1.0, 1.0]:
		for z4: float in [-1.0, 1.0]:
			_b.beam(oak, u + Vector3(s4 * 0.46, 0, z4 * 0.3), u + Vector3(s4 * 0.46, 1.2, 0), 0.08, 0.08)
	_b.beam(oak, u + Vector3(-0.56, 1.14, 0), u + Vector3(0.56, 1.14, 0), 0.09, 0.09)
	_b.beam(oak, u + Vector3(-0.5, 0.4, -0.2), u + Vector3(0.5, 0.4, -0.2), 0.07, 0.07)
	for j4 in 3:
		var gx := (j4 - 1) * 0.3
		_b.beam(oak, u + Vector3(gx, 0.02, -0.34), u + Vector3(gx * 1.1, 2.15, 0.05), 0.045, 0.045)
		_b.cyl(iron, u + Vector3(gx * 1.1, 2.12, 0.045), u + Vector3(gx * 1.12, 2.5, 0.115), 0.06, 0.0, 4)
	for s5: float in [-1.0, 1.0]:
		_shield(u + Vector3(s5 * 0.27, 0.72, 0.3), 0.0, 0.3, s5 > 0.0)
	_sm.beam(snow, u + Vector3(-0.5, 1.22, 0), u + Vector3(0.5, 1.22, 0), 0.1, 0.06)
	_cyl_col(u, 0.6, 1.1)
	# Đá rune dựng cạnh cột, chữ khắc phát sáng
	for sx7: float in [-1.0, 1.0]:
		var lp := Vector3(sx7 * 5.55, T, 7.35)
		var tilt := Basis(Vector3.BACK, sx7 * -0.05)
		_b.box(st, Vector3(0.56, 1.3, 0.26), Transform3D(tilt, lp + Vector3(0, 0.6, 0)), 0.08)
		_b.cyl(st, lp + Vector3(sx7 * 0.06, 1.2, 0), lp + Vector3(sx7 * 0.1, 1.62, 0), 0.34, 0.05, 4)
		_runes(lp + Vector3(sx7 * 0.03, 0.72, 0.135), 2, 4, 0.26, rune, 7 + int(sx7))
		_b.box(snow, Vector3(0.7, 0.12, 0.5), Transform3D(Basis(), lp + Vector3(0, 0.03, 0)), 0.05)
		_cyl_col(lp, 0.3, 1.5)
	# Cột gỗ chạm treo khiên ở bốn góc nền dưới
	var bi := 0
	for bx: float in [-7.45, 7.45]:
		for bz: float in [8.4, -10.3]:
			var base := Vector3(bx, T - 0.6, bz)
			var face := 0.0 if bz > 0.0 else PI
			_b.cyl(oak, base, base + Vector3(0, 4.1, 0), 0.17, 0.13, 8)
			_cyl_col(base, 0.17, 4.6)
			for yy2: float in [0.5, 1.1, 3.05, 3.7]:
				_b.cyl(iron, base + Vector3(0, yy2, 0), base + Vector3(0, yy2 + 0.09, 0), 0.18, 0.175, 8, false)
			_b.box(oak, Vector3(0.52, 0.14, 0.52), Transform3D(Basis(), base + Vector3(0, 4.12, 0)), 0.03)
			_b.cyl(oak, base + Vector3(0, 4.18, 0), base + Vector3(0, 4.62, 0), 0.3, 0.03, 4)
			_b.cyl(snow, base + Vector3(0, 4.3, 0), base + Vector3(0, 4.7, 0), 0.25, 0.02, 4)
			_shield(base + Basis(Vector3.UP, face) * Vector3(0, 2.1, 0.22), face, 0.52, bi % 2 == 0)
			for j5 in 3:
				_icicle(base + Vector3((j5 - 1) * 0.2, 4.06, 0.24 if bz > 0.0 else -0.24), 0.16 + float(j5) * 0.08, 0.03)
			bi += 1
	# Tuyết dồn chân tường và góc nền (mỏng, lội qua được)
	var drifts := [Vector3(-6.45, T, -4.8), Vector3(-6.4, T, 1.6), Vector3(6.45, T, -1.8), Vector3(6.4, T, 4.6), Vector3(-6.0, T, 4.9),
		Vector3(-3.6, T, -7.75), Vector3(3.8, T, -7.75), Vector3(0.4, T, -7.8)]
	for i2 in drifts.size():
		_heap(drifts[i2], 1.0 + float(i2 % 3) * 0.3, 0.3, 2.0 + float(i2 % 2) * 0.8, false, i2)
	for k4 in 4:
		var cx2 := -7.1 if k4 % 2 == 0 else 7.1
		var cz := 7.0 if k4 < 2 else -9.6
		_heap(Vector3(cx2, T - 0.6, cz), 2.0, 0.42, 2.4, false, k4)


## Mái dốc hai bên (nóc dọc trục Z) trên trần đền: ván lợp, tuyết dày để hở chân mái, tường hồi ván đứng, ván diềm bắt
## chéo nhô qua nóc, dầm nóc. y0 = cao độ chân mái.
func _nordic_roof(y0: float) -> void:
	var plank := Settlement.m_old()
	var oak := Settlement.m_dark()
	var snow := _m_snow()
	var hw := 7.35
	var rise := 5.5
	var z0 := -8.4
	var z1 := 5.25
	var zm := (z0 + z1) * 0.5
	var L := z1 - z0
	var sl := Vector2(hw, rise).length()
	var ang := atan2(rise, hw)
	for s: float in [-1.0, 1.0]:
		var bs := Basis(Vector3.BACK, -s * ang)
		var mid := Vector3(s * hw * 0.5, y0 + rise * 0.5, zm)
		_b.box(plank, Vector3(sl + 0.1, 0.24, L), Transform3D(bs, mid + bs * Vector3(0, 0.12, 0)), 0.03)
		# Tuyết: tấm chính tới gần chân mái, mép dưới lở từng mảng dài ngắn khác nhau
		_b.box(snow, Vector3(sl * 0.76, 0.3, L - 0.3), Transform3D(bs, mid + bs * Vector3(-s * sl * 0.115, 0.36, 0)), 0.12)
		for i in 7:
			var ln := 0.7 + float((i * 5 + int(s)) % 4) * 0.32
			_b.box(snow, Vector3(ln, 0.26, L / 7.0 - 0.12), Transform3D(bs, mid + bs * Vector3(s * (sl * 0.245 + ln * 0.5), 0.35, -L * 0.5 + (i + 0.5) * L / 7.0)), 0.1)
			_icicle(Vector3(s * (hw - 0.02), y0 + 0.06, z0 + 0.8 + i * 1.95), 0.3 + float((i * 3) % 4) * 0.16, 0.06)
		# Ván diềm hai đầu hồi, bắt chéo nhau trên nóc
		var dv := Vector3(-s * hw, rise, 0).normalized()
		for z: float in [z0 - 0.06, z1 + 0.06]:
			var a := Vector3(s * hw, y0 + 0.1, z + s * 0.04)
			_b.beam(oak, a - dv * 0.3, a + dv * (sl + 1.15), 0.12, 0.44, 0.03)
	_b.box(oak, Vector3(0.36, 0.36, L + 0.5), Transform3D(Basis(), Vector3(0, y0 + rise + 0.2, zm)), 0.05)
	_b.box(snow, Vector3(0.7, 0.26, L - 0.2), Transform3D(Basis(), Vector3(0, y0 + rise + 0.46, zm)), 0.12)
	# Tường hồi: ván đứng, xà ngang, khiên lớn giữa hồi trước
	var g := TownProps.Geo.new()
	var ww := 13.2
	var wr := rise * (ww * 0.5) / hw - 0.05
	for z: float in [4.55, -7.75]:
		EuroProps.gable_end(g, ww, y0 + 0.02, wr, z)
	TownProps.put(_b, plank, g.arr(), Transform3D.IDENTITY)
	for e: Array in [[4.62, 1.0], [-7.82, -1.0]]:
		var z: float = e[0]
		_b.box(oak, Vector3(ww + 0.2, 0.3, 0.2), Transform3D(Basis(), Vector3(0, y0 + 0.2, z)), 0.03)
		_b.box(oak, Vector3(ww * 0.52, 0.24, 0.16), Transform3D(Basis(), Vector3(0, y0 + wr * 0.46, z)), 0.03)
		for x: float in [-3.2, 0.0, 3.2]:
			var hh := wr * (1.0 - absf(x) / (ww * 0.5)) - 0.1
			_b.box(oak, Vector3(0.26, hh, 0.16), Transform3D(Basis(), Vector3(x, y0 + hh * 0.5, z)), 0.03)
	_shield(Vector3(0, y0 + 2.35, 4.82), 0.0, 0.95, true)
	var cs := ConvexPolygonShape3D.new()
	cs.points = PackedVector3Array([Vector3(-hw, y0 - 0.1, z0), Vector3(hw, y0 - 0.1, z0), Vector3(0, y0 + rise + 0.4, z0),
		Vector3(-hw, y0 - 0.1, z1), Vector3(hw, y0 - 0.1, z1), Vector3(0, y0 + rise + 0.4, z1)])
	_col(cs, Transform3D.IDENTITY)


## Hàng chữ rune khắc: mỗi chữ một nét đứng và một hai nét xiên. c = giữa tấm, sz = cao một chữ, mặt quay +Z.
func _runes(c: Vector3, cols: int, rows: int, sz: float, m: Material, v := 0) -> void:
	for j in rows:
		for i in cols:
			var o := c + Vector3((i - (cols - 1) * 0.5) * sz * 0.8, ((rows - 1) * 0.5 - j) * sz * 1.18, 0)
			var k := (i * 5 + j * 7 + v * 3) % 6
			var hs := sz * 0.5
			var w := sz * 0.28
			_sm.beam(m, o - Vector3(w * 0.4, hs, 0), o + Vector3(-w * 0.4, hs, 0), 0.045, 0.02, 0.0, Vector3.BACK)
			if k != 3:
				_sm.beam(m, o + Vector3(-w * 0.4, hs * 0.9, 0), o + Vector3(w, hs * 0.35, 0), 0.04, 0.02, 0.0, Vector3.BACK)
			if k in [0, 3, 5]:
				_sm.beam(m, o + Vector3(-w * 0.4, hs * 0.1, 0), o + Vector3(w, -hs * 0.45 if k != 0 else hs * 0.35, 0), 0.04, 0.02, 0.0, Vector3.BACK)
			if k in [1, 5]:
				_sm.beam(m, o + Vector3(-w * 0.4, hs * 0.2, 0), o + Vector3(w, -hs * 0.95, 0), 0.04, 0.02, 0.0, Vector3.BACK)
			if k == 4:
				_sm.beam(m, o + Vector3(-w * 0.4, hs * 0.3, 0), o + Vector3(w, -hs * 0.2, 0), 0.04, 0.02, 0.0, Vector3.BACK)


static var _shield_geo: Array = []   # [bốn góc sơn màu, bốn góc sơn kem], bán kính 1, dùng lại cho mọi khiên


## Khiên gỗ tròn: mặt sơn hai màu chia bốn, vành và núm sắt. c = tâm mặt sau, quay +Z theo yaw.
func _shield(c: Vector3, yaw: float, r: float, red := true) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var cream := GeoKit.flat("frost_shield", Color(0.62, 0.56, 0.44), 0.85)
	var paint := GeoKit.flat("frost_shield_red", Color(0.42, 0.10, 0.08), 0.85) if red else GeoKit.flat("frost_shield_blue", Color(0.10, 0.19, 0.34), 0.85)
	if _shield_geo.is_empty():
		var g := [TownProps.Geo.new(), TownProps.Geo.new()]
		var n := Vector3(0, 0, 1)
		for i in 16:
			var a0 := TAU * i / 16.0
			var a1 := TAU * (i + 1) / 16.0
			(g[(i / 4) % 2] as TownProps.Geo).tri(Vector3(0, 0, 0.055), Vector3(cos(a0) * 0.96, sin(a0) * 0.96, 0.026), Vector3(cos(a1) * 0.96, sin(a1) * 0.96, 0.026), n, n, n)
		_shield_geo = [(g[0] as TownProps.Geo).arr(), (g[1] as TownProps.Geo).arr()]
	var iron := Settlement.m_iron()
	var rim := TownProps.lathe("frost_rim", [Vector2(0.93, 0.0), Vector2(1.03, 0.0), Vector2(1.03, 0.0), Vector2(1.03, 0.05), Vector2(1.03, 0.05), Vector2(0.93, 0.05), Vector2(0.93, 0.05), Vector2(0.93, 0.0)], 16)
	var xf := Transform3D(bs * Basis.from_scale(Vector3(r, r, 1.0)), c)
	_b.cyl(Settlement.m_dark(), c - bs.z * 0.03, c + bs.z * 0.02, r * 0.98, r * 0.98, 16)
	TownProps.put(_b, paint, _shield_geo[0], xf)
	TownProps.put(_b, cream, _shield_geo[1], xf)
	TownProps.put(_b, iron, rim, Transform3D(bs * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(r, 1.0, r)), c))
	_b.cyl(iron, c + bs.z * 0.04, c + bs.z * 0.13, r * 0.24, r * 0.12, 8)


## Giỏ lửa sắt: nan sắt loe quanh than, hai đai. p = đỉnh trụ.
func _fire_basket(p: Vector3) -> void:
	var iron := Settlement.m_iron()
	_b.cyl(iron, p, p + Vector3(0, 0.08, 0), 0.28, 0.28, 8)
	_b.cyl(_m_ink(), p + Vector3(0, 0.08, 0), p + Vector3(0, 0.26, 0), 0.25, 0.32, 8)
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		_b.beam(iron, p + d * 0.26, p + d * 0.42 + Vector3(0, 0.42, 0), 0.035, 0.05)
	_b.cyl(iron, p + Vector3(0, 0.2, 0), p + Vector3(0, 0.25, 0), 0.35, 0.365, 10, false)
	_b.cyl(iron, p + Vector3(0, 0.36, 0), p + Vector3(0, 0.41, 0), 0.41, 0.425, 10, false)


## Tượng đá canh trên bệ, mặt quay về +Z (xoay thêm yaw): đền Gió là gấu ngồi, đền kia là chiến binh chống kiếm.
func _guardian(pos: Vector3, yaw: float, rune: Material) -> void:
	var blk := _m_block()
	var st := _m_stone()
	var snow := _m_snow()
	var bs := Basis(Vector3.UP, yaw)
	var at := func(v: Vector3) -> Vector3: return pos + bs * v
	_box(blk, Vector3(1.4, 1.5, 1.9), at.call(Vector3(0, 0.25, 0)), yaw)
	_box(st, Vector3(1.6, 0.18, 2.1), at.call(Vector3(0, 1.05, 0)), yaw, false)
	var ball := func(m: Material, c: Vector3, sz: Vector3) -> void:
		var prof: Array = []
		for i in 8:
			var t := -PI * 0.5 + PI * i / 7.0
			prof.append(Vector2(maxf(cos(t), 0.0), sin(t)))
		TownProps.put(_b, m, TownProps.lathe("frost_ball", prof, 11), Transform3D(bs * Basis.from_scale(sz), at.call(c)))
	if _id == "den_gio":
		# Gấu ngồi: mông, thân, ngực, đùi, bàn chân, chân trước, đầu, mõm, tai
		ball.call(st, Vector3(0, 1.62, -0.28), Vector3(0.56, 0.56, 0.56))
		ball.call(st, Vector3(0, 2.0, -0.06), Vector3(0.5, 0.74, 0.46))
		for s: float in [-1.0, 1.0]:
			ball.call(st, Vector3(s * 0.44, 1.44, 0.14), Vector3(0.24, 0.32, 0.46))
			ball.call(st, Vector3(s * 0.46, 1.24, 0.6), Vector3(0.15, 0.13, 0.26))
			_b.cyl(st, at.call(Vector3(s * 0.36, 2.25, 0.18)), at.call(Vector3(s * 0.24, 1.6, 0.5)), 0.2, 0.15, 8)
			_b.cyl(st, at.call(Vector3(s * 0.24, 1.66, 0.48)), at.call(Vector3(s * 0.2, 1.14, 0.56)), 0.16, 0.15, 8)
			ball.call(st, Vector3(s * 0.2, 1.22, 0.66), Vector3(0.15, 0.1, 0.2))
			ball.call(st, Vector3(s * 0.25, 2.98, 0.16), Vector3(0.11, 0.13, 0.07))
			_sm.box(rune, Vector3(0.07, 0.06, 0.04), Transform3D(bs, at.call(Vector3(s * 0.13, 2.76, 0.57))), 0.0)
		ball.call(st, Vector3(0, 2.68, 0.24), Vector3(0.35, 0.34, 0.36))
		_b.cyl(st, at.call(Vector3(0, 2.62, 0.44)), at.call(Vector3(0, 2.56, 0.84)), 0.2, 0.14, 8)
		_b.box(_m_ink(), Vector3(0.14, 0.09, 0.05), Transform3D(bs, at.call(Vector3(0, 2.62, 0.84))), 0.02)
		_sm.box(_m_ink(), Vector3(0.18, 0.025, 0.05), Transform3D(bs, at.call(Vector3(0, 2.5, 0.82))), 0.0)
		ball.call(snow, Vector3(0, 2.96, 0.14), Vector3(0.24, 0.1, 0.24))
		ball.call(snow, Vector3(0, 2.44, -0.3), Vector3(0.36, 0.16, 0.24))
	else:
		# Chiến binh: áo choàng dài, giáp ngực, vai, râu tết, mũ chóp có thanh che mũi, hai tay chống kiếm, khiên bên hông
		TownProps.put(_b, st, TownProps.lathe("frost_robe", [Vector2(0.5, 0.0), Vector2(0.46, 0.12), Vector2(0.38, 0.6), Vector2(0.33, 1.0), Vector2(0.36, 1.02), Vector2(0.36, 1.1), Vector2(0.34, 1.12), Vector2(0.4, 1.5), Vector2(0.3, 1.66), Vector2(0.0, 1.7)], 12),
			Transform3D(bs * Basis.from_scale(Vector3(1.0, 1.0, 0.78)), at.call(Vector3(0, 1.12, -0.05))))
		_b.box(blk, Vector3(0.98, 1.6, 0.12), Transform3D(bs * Basis(Vector3.RIGHT, 0.06), at.call(Vector3(0, 1.95, -0.36))), 0.05)
		for s: float in [-1.0, 1.0]:
			ball.call(st, Vector3(s * 0.42, 2.66, -0.05), Vector3(0.2, 0.17, 0.2))
			_b.cyl(st, at.call(Vector3(s * 0.46, 2.62, -0.03)), at.call(Vector3(s * 0.47, 2.22, 0.16)), 0.13, 0.11, 8)
			_b.cyl(st, at.call(Vector3(s * 0.47, 2.24, 0.14)), at.call(Vector3(s * 0.07, 2.14, 0.46)), 0.11, 0.08, 8)
			ball.call(st, Vector3(s * 0.06, 2.13, 0.47), Vector3(0.1, 0.08, 0.09))
			_sm.box(rune, Vector3(0.05, 0.03, 0.03), Transform3D(bs, at.call(Vector3(s * 0.075, 2.99, 0.165))), 0.0)
			ball.call(snow, Vector3(s * 0.42, 2.8, -0.06), Vector3(0.16, 0.07, 0.16))
		ball.call(st, Vector3(0, 2.96, 0.0), Vector3(0.18, 0.22, 0.19))
		TownProps.put(_b, blk, TownProps.lathe("frost_helm", [Vector2(0.215, 0.0), Vector2(0.225, 0.05), Vector2(0.2, 0.08), Vector2(0.17, 0.2), Vector2(0.09, 0.32), Vector2(0.02, 0.42), Vector2(0.0, 0.42)], 12), Transform3D(bs, at.call(Vector3(0, 3.02, 0.0))))
		_b.box(blk, Vector3(0.05, 0.2, 0.05), Transform3D(bs, at.call(Vector3(0, 2.96, 0.2))), 0.01)
		_b.cyl(st, at.call(Vector3(0, 2.86, 0.12)), at.call(Vector3(0, 2.5, 0.27)), 0.13, 0.05, 6)
		_b.box(blk, Vector3(0.12, 0.92, 0.04), Transform3D(bs, at.call(Vector3(0, 1.6, 0.52))), 0.01)
		_b.box(blk, Vector3(0.42, 0.07, 0.08), Transform3D(bs, at.call(Vector3(0, 2.04, 0.52))), 0.02)
		_b.cyl(blk, at.call(Vector3(0, 2.05, 0.52)), at.call(Vector3(0, 2.3, 0.5)), 0.045, 0.06, 6)
		_shield(at.call(Vector3(0.52, 1.58, 0.42)), yaw + 0.3, 0.42, true)
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.0, 2.0, 1.5)
	_col(cs, Transform3D(bs, at.call(Vector3(0, 2.1, -0.1))))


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
