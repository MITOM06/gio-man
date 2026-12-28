class_name HuntScenes
extends Node3D
## Các cảnh cắt của chuyến săn cá (hunt.gd gọi):
## - finale: cú đập cuối. Ngẫu nhiên "rush" (cá lao tới từ xa) hoặc "breach" (cá từ dưới nước vọt lên); hô "Nhảy!", ba người
##   nhảy khỏi xuồng trước khi cá đập, xuồng vỡ tan, rồi trả điều khiển cho người chơi bơi về (hunt_swim.gd).
## - haul: tàu mình quay hai cần gỗ ra ngoài mạn, thuỷ thủ kéo dây từng nhịp đưa cá lên, lao còn cắm trên thân.
## - choice: bảng "Săn con to hơn" / "Thôi, đi tiếp".

## Cú cuối diễn ra cách tàu trong khoảng này: xa quá thì bơi mãi không tới, gần quá thì chưa kịp bơi đã tới thang
## (dời chỗ sau màn tối, giữa biển nên không thấy).
const SWIM_NEAR := 34.0
const SWIM_FAR := 46.0
const HAUL_T := 7.0
const MAN_OFF := 0.27          # người kéo đứng lệch dây chừng này (dây đi trước bụng, không xuyên người)
const MAN_TURN := 0.95         # rad: người xoay chéo khỏi hướng dây về phía dây
const PULL := 1.3              # một nhịp kéo dây
const LIFT_T := 5.7            # tới đây cá đã lên hết tầm; con vừa boong thì chuyển cảnh hạ xuống boong
const DECK_T := 9.0            # con vừa boong: nằm yên trên boong rồi mới mở bảng
## Độ võng khi treo (BigFish.droop): cá mập mềm nhất, cá voi to chỉ nhấc nửa thân khỏi nước nên võng ít.
const SAG := {"white": 0.80, "ray": 1.2, "orca": 0.65, "sperm": 0.16, "humpback": 0.18}

var h: Hunt
var reward: Array = [0, []]
var kind := ""                 # "rush" | "breach"
var force := ""                # kịch bản thử: ép loại cảnh
var wreck: HuntWreck

var _t := 0.0
var _f: BigFish
var _b := Vector3.ZERO         # chỗ xuồng
var _fwd := Vector3.FORWARD
var _a := Vector3.RIGHT        # hướng cá đi tới
var _t_imp := 3.0
var _t_end := 5.0
var _jump: Array = []          # [{n, from, to, at, yaw, st, dir}]
var _broken := false
var _shouted := false
var _caption: Label
var _v := Vector3.ZERO
var _pitch := 0.0
var _rig: Node3D
var _ropes: Array = []         # [{n, a, b}] a, b: Callable trả điểm toàn cục
var _pullers: Array = []       # [{n, pose, dir}]
var _haul: Dictionary = {}
var _menu: PanelContainer
var _picked := ""


func clear() -> void:
	_close_menu()
	if _caption != null:
		_caption.visible = false
	if is_instance_valid(_rig):
		_rig.queue_free()
	_rig = null
	var bed: Dictionary = _haul.get("bed", {})
	if bed.has("obs") and is_instance_valid(_haul.get("ship")):
		for o: Dictionary in bed.obs:
			(_haul.ship as Ship).obstacles.erase(o)
	_haul = {}
	_ropes = []
	_pullers = []
	for j: Dictionary in _jump:
		if is_instance_valid(j.n) and (j.n as Node).get_parent() == h.world:
			(j.n as Node).queue_free()
	_jump = []
	_f = null


# ---------- Cú đập cuối ----------

func start_finale(f: BigFish) -> void:
	h.state = "finale"
	_t = 0.0
	_f = f
	_broken = false
	_shouted = false
	kind = force if force != "" else ("rush" if randf() < 0.5 else "breach")
	h._charge_t = -1.0
	h._throw_anim = -1.0
	h._raise = 1.0
	h._drop_lances()
	h._shove = Vector3.ZERO
	h._speed = 0.0
	h._bars.visible = true
	h._fade = 1.0
	h._black.color.a = 1.0
	h._cam.current = true
	(h.world.get("hud") as CanvasLayer).visible = false
	h.world.get("hud").call("set_prompt", "")
	_b = h.boat.global_position
	var s: Ship = h.world.get("player_ship")
	if is_instance_valid(s):
		var d := _b - s.global_position
		d.y = 0.0
		if d.length() > SWIM_FAR or d.length() < SWIM_NEAR and d.length() > 1.0:
			var q := s.global_position + d.normalized() * clampf(d.length(), SWIM_NEAR, SWIM_FAR)
			if float(h.world.call("terrain_height", q)) < -6.0:
				_b = q
	_fwd = Vector3(-sin(h._yaw), 0, -cos(h._yaw))
	var right := Vector3(cos(h._yaw), 0, -sin(h._yaw))
	var side := signf((f.global_position - h.boat.global_position).dot(right))
	if side == 0.0:
		side = 1.0
	# Cá không lao tới từ phía tàu mình.
	if is_instance_valid(s) and right.dot((s.global_position - _b).normalized()) * side > 0.3:
		side = -side
	_a = -right * side
	h._float_boat(_b, 0.0)
	f.state = "puppet"
	f._roll = 0.0
	f._bank = 0.0
	f._shadow.alpha = 0.0
	(f._wake.mesh as ImmediateMesh).clear_surfaces()
	f._trail = []
	f._label.visible = false
	_v = Vector3.ZERO
	_t_imp = 3.0 if kind == "rush" else 2.6
	_t_end = _t_imp + (2.1 if kind == "rush" else 2.8)
	var t0 := _t_imp - 1.3
	# Người chèo sau nhảy trước, rồi tới người phóng, người chèo trước nhảy cuối.
	_jump = [
		{"n": h._rowers[1], "at": t0, "to": _b - _fwd * 4.5 + _a * 2.5},
		{"n": h._hunter, "at": t0 + 0.12, "to": _b + _fwd * 6.2 + _a * 1.0},
		{"n": h._rowers[0], "at": t0 + 0.24, "to": _b - _fwd * 3.1 + _a * 3.4},
	]
	for j: Dictionary in _jump:
		j["st"] = "sit"
		var to: Vector3 = j.to
		var from := _b + (h.boat.global_transform.basis * (j.n as Node3D).position)
		j["dir"] = Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	_place_fish(0.0)
	do_finale(0.0)


func _place_fish(delta: float) -> void:
	var lead := _f.length * 0.5 + 1.0
	if kind == "rush":
		var far := 40.0
		if _t < _t_imp:
			var s := lerpf(far, lead, _t / _t_imp)
			var c := _b - _a * s
			_f._spd = (far - lead) / _t_imp
			_pose_fish(Vector3(c.x, Waves.height(c.x, c.z) - _f.body_radius() * 0.55, c.z), 0.0)
			_v = _a * _f._spd
		else:
			var u := _t - _t_imp
			_v = _v.lerp(_a * 4.0, 1.0 - exp(-1.8 * delta))
			var c2 := _f.global_position + _v * delta
			c2.y = Waves.height(c2.x, c2.z) - _f.body_radius() * 0.55 - 5.5 * smoothstep(0.0, 1.6, u)
			_pose_fish(c2, -0.35 * smoothstep(0.0, 0.5, u) * (1.0 - smoothstep(1.2, 2.0, u)))
	else:
		var up := 1.18
		var ax := _a * cos(up) + Vector3.UP * sin(up)
		if _t < _t_imp:
			var k := _t / _t_imp
			var gap := (1.0 - k) * (1.0 - k) * 6.0 + (1.0 - k) * 9.0
			_f._spd = 7.0
			_pose_fish(_b + Vector3(0, -0.5, 0) - ax * (_f.length * 0.5 + gap), up)
			_pitch = up
			_v = _a * 2.4 + Vector3.UP * (12.0 if not _f.whale else 13.0)
		else:
			var c3 := _f.global_position
			var wet := c3.y < Waves.height(c3.x, c3.z) - 0.4
			var was_up := _v.y > 0.0
			_v.y -= 9.8 * delta
			if wet and not was_up:
				_v *= exp(-2.6 * delta)
			_pitch = move_toward(_pitch, -0.55, delta * (0.4 if _v.y > 3.0 else 1.5))
			var c4 := c3 + _v * delta
			if c3.y > 0.0 and c4.y <= 0.0:
				FX.splash(h.world, Vector3(c4.x, Waves.height(c4.x, c4.z), c4.z), 1.6)
				Sfx.play("splash", c4, 8.0)
				FX.shake(0.4, 0.4)
			_pose_fish(c4, _pitch)


func _pose_fish(at: Vector3, pitch: float) -> void:
	var z := _a * cos(pitch) + Vector3.UP * sin(pitch)
	var y := -_a * sin(pitch) + Vector3.UP * cos(pitch)
	_f.global_transform = Transform3D(Basis(y.cross(z), y, z), at)


func do_finale(delta: float) -> void:
	_t += delta
	h._fade = clampf(1.0 - _t / 0.3, 0.0, 1.0)
	if _t > _t_end - 0.3:
		h._fade = clampf((_t - _t_end + 0.3) / 0.3, 0.0, 1.0)
	h._black.color.a = h._fade
	if _t >= _t_end:
		_end_finale()
		return
	_place_fish(delta)
	if not _broken:
		var lift := 0.0
		if kind == "breach":
			lift = smoothstep(_t_imp - 0.35, _t_imp, _t)
			_f._shadow.alpha = smoothstep(0.2, 1.6, _t) * 0.9
			_f._shadow.put(_b, atan2(_a.x, _a.z))
			if fmod(_t, 0.16) < delta:
				var o := Vector3(randf_range(-1.6, 1.6), 0.05, randf_range(-1.6, 1.6))
				FX.burst(h.world, Vector3(_b.x + o.x, Waves.height(_b.x + o.x, _b.z + o.z) + 0.05, _b.z + o.z), Color(0.93, 0.98, 1.0, 0.75), 8,
					Vector3.UP, 50.0, 0.4, 1.4, 0.9, 0.3, 2.0, Vector3(0, -1.0, 0))
		elif fmod(_t, 0.12) < delta:
			var nose := _f.nose()
			FX.burst(h.world, Vector3(nose.x, Waves.height(nose.x, nose.z) + 0.1, nose.z), Color(0.95, 0.98, 1.0, 0.85), 9,
				Vector3.UP, 50.0, 2.0, 6.0, 0.7, 0.5, 1.6, Vector3(0, -9, 0))
		h._float_boat(_b + Vector3.ZERO, 0.0)
		h.boat.global_position.y += lift * 0.5
		h._row(delta, 0.0, 0.0)
		h._pose.weight = move_toward(h._pose.weight, 0.0, delta * 2.0)
		h._held.visible = false
		h._ocean_mask(true)
	if not _shouted and _t >= _t_imp - 1.75:
		_shouted = true
		_shout()
	if _caption != null and _caption.visible and _t > _t_imp - 0.2:
		_caption.visible = false
	_do_jumps(delta)
	if not _broken and _t >= _t_imp:
		_shatter()
	_finale_cam()


## Hô to "Nhảy!": tiếng hô (audio/voice/jump.wav nếu có), tiếng báo động và chữ thoại ngắn.
func _shout() -> void:
	Sfx.shout("jump", 1.0)
	Sfx.play("fish_alert", _b, 4.0, 1.15)
	if _caption == null:
		_caption = UIStyle.label("", 54, Color(1.0, 0.93, 0.78), "bold", true)
		_caption.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_caption.anchor_top = 0.80
		_caption.anchor_bottom = 0.80
		_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h._ui.add_child(_caption)
	_caption.text = tr("NHẢY!")
	_caption.visible = true


func _do_jumps(delta: float) -> void:
	for i in _jump.size():
		var j: Dictionary = _jump[i]
		var n := j.n as Human
		if not is_instance_valid(n):
			continue
		var u := _t - float(j.at)
		var dir: Vector3 = j.dir
		var face := atan2(dir.x, dir.z)
		if u < -0.45:
			continue
		if u < 0.0:
			# Bật dậy, quay về phía sắp nhảy.
			if j.st == "sit":
				j.st = "stand"
				for c in n.skeleton.get_children():
					if c is RowPose:
						(c as RowPose).weight = 0.0
				n.play(Human.A_IDLE, 0.15)
			n.global_rotation = Vector3(0, lerp_angle(n.global_rotation.y, face, 1.0 - exp(-9.0 * delta)), 0)
			if u > -0.18 and j.st == "stand":
				j.st = "crouch"
				n.play(Human.A_JUMP_START, 0.1, 1.4)
			continue
		if j.st != "air" and j.st != "swim":
			j.st = "air"
			var g := n.global_position
			n.reparent(h.world, true)
			n.global_position = g
			j["from"] = g
			n.play(Human.A_JUMP, 0.12)
		if j.st == "air":
			var k := minf(u / 0.8, 1.0)
			var a: Vector3 = j.from
			var b: Vector3 = j.to
			b.y = Waves.height(b.x, b.z) - 1.0
			n.global_position = a.lerp(b, k) + Vector3(0, sin(k * PI) * 1.35 + (1.0 - k) * k * 1.2, 0)
			n.rotation = Vector3(0.5 * smoothstep(0.45, 1.0, k), face, 0)
			if k >= 1.0:
				j.st = "swim"
				j["deep"] = 0.55
				var w := Vector3(b.x, Waves.height(b.x, b.z), b.z)
				FX.splash(h.world, w, 0.55)
				Sfx.play("splash", w, 0.0)
				n.play(Human.A_SWIM, 0.25, 1.4)
		if j.st == "swim":
			# Ngoi lên rồi bơi giạt ra xa.
			j.deep = maxf(0.0, float(j.deep) - delta * 0.8)
			var p := n.global_position + dir * 1.7 * delta
			HuntSwim.float_human(n, p, face, true, delta, float(j.deep))


func _shatter() -> void:
	_broken = true
	h._ocean_mask(false)
	wreck = HuntWreck.burst(h.world, h.boat, _a, 2.0 if kind == "breach" else 0.0)
	h.boat.visible = false
	var at := _b + Vector3(0, 0.4, 0)
	var red := Color(0.55, 0.13, 0.09)
	var sp := Splinters.pool(h.world)
	sp.spray(at, _a + Vector3.UP * 1.4, 46, red, FX.RAW_WOOD, 0.8, 0.8, 0.1)
	sp.planks(at, _a * 0.6 + Vector3.UP * 1.2, 10, red, FX.RAW_WOOD, 0.75, 0.6)
	FX.splash(h.world, Vector3(at.x, Waves.height(at.x, at.z), at.z), 1.5)
	Sfx.play("hit", at, 9.0, 0.8)
	Sfx.play("wood_break", at, 6.0)
	Sfx.play("splash_big", at, 4.0)
	Sfx.play("sink", at, -4.0)
	FX.shake(0.9, 0.7)
	FX.hit_stop(0.09)


func _finale_cam() -> void:
	var cut := _t_imp - 1.3
	var cam := h._cam
	var pos: Vector3
	var at: Vector3
	if _t < cut:
		var k := _t / cut
		if kind == "rush":
			# Từ sau lưng xuồng: xuồng ở trước mặt, cá rẽ nước lao tới từ xa.
			pos = _b + _a * (8.2 - k * 1.2) - _fwd * 3.2 + Vector3(0, 3.0, 0)
			at = _b - _a * 9.0 + Vector3(0, 0.4, 0)
			cam.fov = 44.0
		else:
			# Từ trên cao nhìn xuống: bóng cá lớn dần dưới đáy xuồng.
			pos = _b + Vector3(0, 11.0 - k * 1.5, 0) + _a * 3.5 + _fwd * 2.5
			at = _b
			cam.fov = 52.0
	else:
		var k2 := (_t - cut) / (_t_end - cut)
		if kind == "rush":
			pos = _b + _fwd * (12.0 + k2) - _a * (7.0 - k2 * 1.5) + Vector3(0, 4.6, 0)
			at = _b + Vector3(0, 0.3, 0) + _a * 1.0
			cam.fov = 50.0
		else:
			pos = _b + _fwd * (14.5 + k2 * 1.5) - _a * 8.0 + Vector3(0, 2.8, 0)
			at = _b + Vector3(0, 1.8, 0) + _a * 1.0
			cam.fov = 56.0
	pos.y = maxf(pos.y, Waves.height(pos.x, pos.z) + 1.0)
	cam.global_position = pos
	cam.look_at(at)
	FX.apply_shake(cam)


## Hết cảnh: người phóng là người chơi đang bơi, hai người chèo bơi về, cá lượn đuổi.
func _end_finale() -> void:
	if not _broken:
		_shatter()
	var men: Array = []
	var me := _b + _fwd * 7.0 + _a
	for i in _jump.size():
		var j: Dictionary = _jump[i]
		var n := j.n as Human
		if j.st == "swim":
			me = n.global_position if i == 1 else me
		else:
			# Bấm bỏ qua giữa chừng: đặt thẳng xuống chỗ sẽ rơi.
			var to: Vector3 = j.to
			for c in n.skeleton.get_children():
				if c is RowPose:
					(c as RowPose).weight = 0.0
			if n.get_parent() != h.world:
				n.reparent(h.world, true)
			n.global_position = to
			if i == 1:
				me = to
		if i != 1:
			var idx := 1 if i == 0 else 0
			men.append({"n": n, "id": int(h._men[idx].id) if idx < h._men.size() else -1})
		else:
			n.queue_free()
	_jump = []
	var f := _f
	h.fish.erase(f)
	h.quarry = null
	f._shadow.alpha = 0.0
	f.boat = null
	h._men = []
	h._cam.current = false
	h._end_hunt()
	h._fade = 1.0
	h._black.color.a = 1.0
	me.y = Waves.height(me.x, me.z) - 1.42
	h.world.call("hunt_finish_in_water", me)
	h.swim.begin(men, f, wreck)


# ---------- Kéo cá lên mạn ----------

func start_haul() -> void:
	h.state = "haul"
	_t = 0.0
	_f = h.quarry
	h._fade = 1.0
	h._black.color.a = 1.0
	h._bars.visible = true
	(h.world.get("hud") as CanvasLayer).visible = false
	h.world.get("hud").call("set_prompt", "")
	h.world.call("hunt_set_panel", "")
	h._ocean_mask(false)
	h._drop_lances()
	if h.boat != null:
		h.boat.queue_free()
		h.boat = null
	h._show_deck_boat(true)
	if not is_instance_valid(_f):
		_open_menu()
		return
	_f.state = "puppet"
	_f._spd = 0.0
	_f._amp = 0.0
	_f._label.visible = false
	_f._shadow.alpha = 0.0
	_f._bend = 0.0
	_f._lift = 0.0
	if is_instance_valid(_f._pool):
		_f._pool.size_max = _f.length * 0.6
	_build_rig()
	h._cam.current = true
	do_haul(0.0)


## Chọn chỗ dựng cần dọc mạn: hai gốc cần và chỗ đứng kéo dây đều trống, không đụng cột, súng, cửa hầm, người đang gác.
func _pick_spot(s: Ship, dz: float) -> Dictionary:
	var p: Dictionary = s.prof
	var rng := ShipLayout.deck_range(p)
	var crew: Array = []
	for c_v: Node in s.visual.find_children("*", "Node3D", true, false):
		if c_v is Human and (c_v as Node3D).is_visible_in_tree():
			crew.append(s.visual.to_local((c_v as Node3D).global_position))
	var free := func(at: Vector3, r: float) -> bool:
		if absf(at.x) > ShipLayout.deck_half_width(p, at.z) or ShipLayout.in_hole(p, at.x, at.z) or not ShipLayout.is_clear(p, s.obstacles, at):
			return false
		for c: Vector3 in crew:
			if absf(c.y - at.y) < 1.5 and Vector2(c.x - at.x, c.z - at.z).length() < r:
				return false
		return true
	var best := {}
	for side: float in [1.0, -1.0]:
		var z := ShipLayout.z_of(p, rng.x) + dz + 0.6
		while z < ShipLayout.z_of(p, rng.y) - dz - 0.6:
			var score := -absf(z) * 0.06 + (0.3 if side > 0.0 else 0.0)
			var posts: Array = []
			for sz: float in [-1.0, 1.0]:
				var zz := z + sz * dz
				var hw := ShipLayout.deck_half_width(p, zz)
				var heel := Vector3(side * hw * 0.55, 0, zz)
				heel.y = ShipLayout.floor_y(p, heel.x, zz)
				if not free.call(heel, 0.7):
					score -= 4.0
				# Dây kéo chạy ngang boong từ chân cần: dọc đường không có bánh lái, súng, người đứng.
				for q in range(2, 9):
					var on := Vector3(heel.x - side * 0.45 * q, 0, zz)
					on.y = ShipLayout.floor_y(p, on.x, zz)
					if absf(on.y - heel.y) > 0.3 or not free.call(on, 0.55):
						score -= 1.2
				var men: Array = []
				for d: float in [1.45, 2.35, 3.25]:
					var at := Vector3(heel.x - side * d, 0, zz + MAN_OFF)
					at.y = ShipLayout.floor_y(p, at.x, at.z)
					if men.size() < 2 and absf(at.y - heel.y) < 0.3 and free.call(at, 0.75):
						men.append(at)
				score += men.size() * 1.5
				posts.append({"heel": heel, "men": men})
			for m: Dictionary in s.mast_list:
				if absf(float(m.z) - z) < dz + 0.8 or absf(float(m.z) + 1.5 - z) < dz + 0.8:
					score -= 1.0        # vướng dây chằng cột
			if best.is_empty() or score > float(best.score):
				best = {"score": score, "side": side, "z": z, "posts": posts}
			z += 0.5
	return best


func _build_rig() -> void:
	var s: Ship = h.world.get("player_ship")
	var p: Dictionary = s.prof
	var len := _f.length
	var dz := clampf(len * 0.22, 1.2, 3.4)
	# Cá voi lưng gù vây ngực dài chĩa lên khi nằm nghiêng: đai quàng sau vây để dây không vướng.
	var shift := -0.10 * len if _f.kind == "humpback" else 0.0
	var spot := _pick_spot(s, dz)
	var side: float = spot.side
	var z: float = spot.z
	_rig = Node3D.new()
	s.visual.add_child(_rig)
	var r := _f.body_radius()
	var t := ShipLayout.t_of(p, z)
	var deck := ShipBuilder.deck_y(p, t)
	var rail: float = deck + float(p.bul)
	var hb := 0.0
	for i in 8:
		for e: float in [-0.35, 0.0, 0.35]:
			var tt := clampf(ShipLayout.t_of(p, z + e * len), 0.03, 0.97)
			hb = maxf(hb, ShipBuilder.half_breadth(p, tt, lerpf(-0.8, rail, i / 7.0)))
	var vertical := bool(SeaBeast.DEFS.get(str(BigFish.KINDS[_f.kind]["mesh"]), {}).get("vertical", false))
	var clear := maxf(r + 0.4, 0.17 * len + 0.25) if not vertical and _f.kind != "ray" else (r + 0.45 if _f.kind != "ray" else 0.24 * len + 0.3)
	if _f.whale:
		clear += 0.35
	var fx := side * (hb + clear)
	var water := s.visual.to_local(Vector3(s.global_position.x, 0.0, s.global_position.z)).y
	var top := lerpf(water + r, rail + r * 0.4, 0.92 if len < 8.5 else 0.55)
	if _f.kind == "ray":
		top = rail + 0.9
	elif _f.whale:
		# Cá voi to và nặng ngang con tàu: không nhấc lên nổi. Kéo áp vào mạn, đai chỉ giữ cho lưng nhô khỏi nước để xẻ tại mạn.
		top = water + r * 0.45
	_haul = {"ship": s, "side": side, "z": z, "x": fx, "y0": water - r * 0.35, "y1": top, "dz": dz, "shift": shift, "deck": deck, "rail": rail, "up": 0.0,
		"ends": [Vector2.ZERO, Vector2.ZERO], "sway": Vector2.ZERO, "sag": Vector2.ZERO, "bed": _bed_spot(s)}
	var m := Whaleboat.mats()
	var b := GeoKit.Batch.new()
	var tip_y := maxf(top + r + 2.2, rail + 2.6)
	_haul["tip"] = tip_y
	_ropes = []
	_pullers = []
	for i2 in 2:
		var post: Dictionary = spot.posts[i2]
		var heel: Vector3 = post.heel
		var zz := heel.z
		var tip := Vector3(fx, tip_y, zz)
		# Cần gỗ: gốc tựa đế trên boong, chống xiên qua lan can; dây giữ cần kéo về mạn bên kia.
		b.cyl(m.oak, heel + Vector3(0, 0.05, 0), tip + (tip - heel).normalized() * 0.35, 0.13, 0.085, 12)
		b.box(m.trim, Vector3(0.5, 0.12, 0.5), Transform3D(Basis.IDENTITY, heel + Vector3(0, 0.06, 0)), 0.02)
		b.cyl(m.iron, tip + Vector3(0, -0.02, -0.12), tip + Vector3(0, -0.02, 0.12), 0.1, 0.1, 10)
		var back := Vector3(-side * ShipLayout.deck_half_width(p, zz) * 0.96, rail - 0.05, zz - 1.7)
		b.cyl(m.rope, tip, back, 0.018, 0.018, 5)
		var u := (zz - z - shift) / len        # vị trí đai dọc thân (đơn vị thân; đầu cá về phía mũi tàu)
		_strap(-u, m)
		var lead := heel + (tip - heel).normalized() * 1.4 + Vector3(-side * 0.12, 0, 0)     # ròng rọc chân cần
		b.cyl(m.iron, lead + Vector3(0, 0, -0.08), lead + Vector3(0, 0, 0.08), 0.09, 0.09, 10)
		var men: Array = post.men
		var line_end := Vector3(-side * 0.0, 0, 0)
		if not men.is_empty():
			line_end = (men[-1] as Vector3) + Vector3(-side * 0.62, 0.03, -MAN_OFF)
		else:
			line_end = heel + Vector3(-side * 1.2, 0.1, 0)
		_rope(func() -> Vector3: return _rig.to_global(tip + Vector3(side * 0.09, 0, 0)), _strap_top.bind(-u))
		_rope(func() -> Vector3: return _rig.to_global(tip + Vector3(-side * 0.09, 0.05, 0)), func() -> Vector3: return _rig.to_global(lead))
		var g := {"lead": lead, "end": line_end, "side": side}
		if men.is_empty():
			_rope(func() -> Vector3: return _rig.to_global(lead), func() -> Vector3: return _rig.to_global(line_end))
		else:
			# Dây căng ngang ngực từ ròng rọc chân cần tới người cuối, đuôi dây buông xuống boong.
			var last := (men[-1] as Vector3) + Vector3(-side * 0.22, 1.10, -MAN_OFF)
			_rope(func() -> Vector3: return _rig.to_global(lead), func() -> Vector3: return _rig.to_global(last))
			_rope(func() -> Vector3: return _rig.to_global(last), func() -> Vector3: return _rig.to_global(line_end))
			g["last"] = last
		for k in men.size():
			var n := Human.create(Crew.outfit("player", 900 + i2 * 7 + k * 3), 900 + i2 * 7 + k * 3)
			_rig.add_child(n)
			n.position = men[k]
			n.play(Human.A_IDLE, 0.0)
			n.anim.seek(randf())
			var pose := HunterPose.new()
			pose.weight = 1.0
			pose.left = 1.0
			pose.palm = Vector3(0, -1, 0.15)
			n.skeleton.add_child(pose)
			_pullers.append({"n": n, "pose": pose, "line": g, "lag": k * 0.06, "side": side})
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	_rig.add_child(mi)


## Đai dây quàng quanh thân cá ở vị trí u (đơn vị thân), nằm trong hệ của cá nên theo cá.
func _strap(u: float, m: Dictionary) -> void:
	var off := _strap_off(u)
	var b := GeoKit.Batch.new()
	var prev := Vector3.ZERO
	for i in 21:
		var q := _ring_pt(u, TAU * i / 20.0) - off
		if i > 0:
			b.cyl(m.rope, prev, q, 0.03, 0.03, 6)
		prev = q
	var mi := MeshInstance3D.new()
	mi.name = "Dai"
	mi.mesh = b.commit()
	mi.set_meta("u", u)
	_f.add_child(mi)


## Thân cá ở chỗ đai dời đi bao nhiêu vì võng (mét, hệ thân cá): đai và đầu dây dời theo.
func _strap_off(u: float) -> Vector3:
	if _f.kind == "ray":
		return Vector3.ZERO
	var c := Vector3(0, 0, u)
	return (_f.deform(c) - c) * _f.length


## Điểm trên đai ở góc a (0 = +X, PI/2 = sống lưng), hệ thân cá (mét).
func _ring_pt(u: float, a: float) -> Vector3:
	var len := _f.length
	if _f.kind == "ray":
		# Cá đuối: dây luồn qua lỗ khoét sát mép trước hai cánh, treo dựng đứng.
		return Vector3(-u * float(_haul.side), sin(a) * 0.045, 0.165 + cos(a) * 0.045) * len
	var c := SeaBeast.section(str(BigFish.KINDS[_f.kind]["mesh"]), u)
	return Vector3(cos(a) * c.z, (c.x + c.y) * 0.5 + sin(a) * (c.x - c.y) * 0.5, u) * len + Vector3(cos(a), sin(a), 0) * 0.03 + _strap_off(u)


## Đỉnh đai (điểm cao nhất theo phương đứng) để buộc dây kéo.
func _strap_top(u: float) -> Vector3:
	var best := _f.global_position
	for i in 24:
		var q := _f.global_transform * _ring_pt(u, TAU * i / 24.0)
		if i == 0 or q.y > best.y:
			best = q
	return best


func _rope(a: Callable, b: Callable) -> void:
	var n := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.02
	c.bottom_radius = 0.02
	c.height = 1.0
	c.radial_segments = 6
	c.rings = 0
	n.mesh = c
	n.material_override = Whaleboat.mats().rope
	n.top_level = true
	_rig.add_child(n)
	_ropes.append({"n": n, "a": a, "b": b})


## Độ cao đã kéo được 0..1 sau t giây: lên theo từng nhịp kéo, giữa hai nhịp thì khựng lại đổi tay.
static func _lifted(t: float) -> float:
	var n := floorf(t / PULL)
	var k := smoothstep(0.0, 0.62, fmod(t, PULL) / PULL)
	return clampf((n + k) / 4.0, 0.0, 1.0)


func do_haul(delta: float) -> void:
	_t += delta
	h._fade = clampf(1.0 - _t / 0.5, 0.0, 1.0)
	if not (_haul.get("bed", {}) as Dictionary).is_empty():
		h._fade = maxf(h._fade, smoothstep(LIFT_T, LIFT_T + 0.3, _t) * (1.0 - smoothstep(LIFT_T + 0.35, LIFT_T + 0.7, _t)))
	h._black.color.a = h._fade
	_pose_haul(delta)
	if _t >= _haul_end():
		_open_menu()


func _haul_end() -> float:
	return HAUL_T if (_haul.get("bed", {}) as Dictionary).is_empty() else DECK_T


## Lò xo có cản cho một số: v.x giá trị, v.y vận tốc.
static func _spring(v: Vector2, goal: float, k: float, c: float, delta: float) -> Vector2:
	var n := ceili(delta / 0.017)
	for i in n:
		var dt := delta / n
		v.y += ((goal - v.x) * k - v.y * c) * dt
		v.x += v.y * dt
	return v


## Chỗ trống giữa boong đủ cho con cá nằm dọc tàu: {at, len}. Rỗng = cá quá to so với boong, để treo ngoài mạn mà xẻ.
func _bed_spot(s: Ship) -> Dictionary:
	if _f.kind == "ray" or _f.whale or _f.length > 9.5:
		return {}
	var p: Dictionary = s.prof
	var half := _f.length * 0.5 + 0.15
	var wide := 0.17 * _f.length
	var rng := ShipLayout.deck_range(p)
	var best := {}
	var z := ShipLayout.z_of(p, rng.x) + half
	while z <= ShipLayout.z_of(p, rng.y) - half:
		for kx in range(-6, 7):
			var x := kx * 0.4
			var y0 := ShipLayout.floor_y(p, x, z)
			var fits := true
			for iz in range(-6, 7):
				for ix in range(-2, 3):
					var q := Vector3(x + ix * 0.5 * wide, 0, z + iz / 6.0 * half)
					q.y = ShipLayout.floor_y(p, q.x, q.z)
					if absf(q.y - y0) > 0.22 or absf(q.x) > ShipLayout.deck_half_width(p, q.z) - 0.2 or ShipLayout.in_hole(p, q.x, q.z) or not ShipLayout.is_clear(p, s.obstacles, q):
						fits = false
						break
				if not fits:
					break
			var score := -absf(x) - absf(z) * 0.1
			if fits and (best.is_empty() or score > float(best.score)):
				best = {"score": score, "at": Vector3(x, y0, z), "wide": wide}
		z += 0.4
	return best


func _pose_haul(delta: float) -> void:
	var s := _haul.get("ship") as Ship
	if not is_instance_valid(s) or not is_instance_valid(_f) or not is_instance_valid(_rig):
		return
	var side: float = _haul.side
	delta = minf(delta, 0.1)
	if not (_haul.bed as Dictionary).is_empty() and _t >= LIFT_T + 0.32:
		_pose_bed(delta, s)
		return
	# Hai đầu dây không lên cùng lúc: tốp kéo dây đầu giật trước, tốp dây đuôi theo sau; cá nặng nên nảy và lắc theo mỗi nhịp.
	var want := maxf(0.0, _t - 0.4)
	var ends: Array = _haul.ends
	for i in 2:
		ends[i] = _spring(ends[i], _lifted(maxf(0.0, want - i * 0.28)), 42.0, 7.5, delta)
	var ua := (ends[0] as Vector2).x
	var ub := (ends[1] as Vector2).x
	var up := (ua + ub) * 0.5
	var vy := ((ends[0] as Vector2).y + (ends[1] as Vector2).y) * 0.5 * (float(_haul.y1) - float(_haul.y0))
	_haul.up = up
	var air := smoothstep(0.12, 0.6, up) * (0.2 if _f.whale else 1.0)      # cá voi vẫn nằm trong nước: hầu như không lắc
	var rope := maxf(1.0, float(_haul.tip) - lerpf(float(_haul.y0), float(_haul.y1), up))
	# Con lắc: dây kéo giật thì lắc, tàu nghiêng thì lệch theo phương thẳng đứng.
	var lean := atan2(s.visual.global_basis.x.y, 1.0)
	_haul.sway = _spring(_haul.sway, (-lean + 0.035 * sin(_t * 0.9) + vy * 0.05 * side) * air, 9.8 / rope, 0.55, delta)
	var sway := (_haul.sway as Vector2).x
	var soft: float = SAG[_f.kind]
	_haul.sag = _spring(_haul.sag, soft * lerpf(0.25, 1.0, air) * (1.0 + clampf(vy * 0.35, -0.4, 0.5)), 30.0, 3.6, delta)
	var xf := s.visual.global_transform
	var mid := Vector3(float(_haul.x), lerpf(float(_haul.y0), float(_haul.y1), up), float(_haul.z) + float(_haul.shift))
	var g: Transform3D
	var len := _f.length
	if _f.whale:
		mid.x += side * 2.4 * (1.0 - smoothstep(0.0, 0.8, up))
	if _f.kind == "ray":
		# Cá đuối: mép trước bị kéo lên trước, thân đang nằm ngang dốc dần tới khi treo thẳng, lưng quay ra ngoài.
		var stand := smoothstep(0.0, 0.42, up) * PI * 0.5
		var fz := Vector3(-side * cos(stand), sin(stand), 0)
		var fx := Vector3(0, 0, side)
		var bas := Basis(Vector3(0, 0, 1), sway) * Basis(fx, fz.cross(fx), fz)
		var skew := (ua - ub) * (float(_haul.y1) - float(_haul.y0)) / (2.0 * float(_haul.dz))
		bas = Basis(Vector3(1, 0, 0), atan(skew) * 0.6) * bas
		var tip := Vector3(mid.x, float(_haul.tip), mid.z)
		var hold := tip + Basis(Vector3(0, 0, 1), sway) * (mid - tip)
		g = xf * Transform3D(bas, hold - bas.z * 0.165 * len)
	else:
		# Nằm dọc mạn, đầu về mũi tàu, lưng (có lao cắm) quay ra ngoài.
		var slope := atan((ua - ub) * (float(_haul.y1) - float(_haul.y0)) / (2.0 * float(_haul.dz)))
		var bz := Vector3(0, sin(slope), -cos(slope))
		# Lưng gù thì quay bụng ra: hai vây ngực dài đổ ra phía biển, không húc vào mạn.
		var by := Vector3(-side if _f.kind == "humpback" else side, 0.0, 0.0)
		if _f.kind == "humpback":
			var f := 1.5 * smoothstep(0.0, 0.35, up)
			_f.fold = Vector2(0.0, f) if side > 0.0 else Vector2(f, 0.0)
		var bas2 := Basis(Vector3(0, 0, 1), sway * 1.25) * Basis(by.cross(bz), by, bz)
		var tip2 := Vector3(mid.x, float(_haul.tip), mid.z)
		g = xf * Transform3D(bas2, tip2 + Basis(Vector3(0, 0, 1), sway) * (mid - tip2))
	if up < 0.03:
		var sea := Waves.height(g.origin.x, g.origin.z) - (_f.body_radius() * 0.35 if _f.kind != "ray" else 0.15)
		g.origin.y = lerpf(sea, g.origin.y, smoothstep(0.0, 0.03, up))
	_f.global_transform = g
	# Đầu, đuôi, vây trễ lại phía sau khi thân lắc.
	var trail := xf.basis.x * -(_haul.sway as Vector2).y * 0.9
	var held := Vector2(0.0, 9.0) if _f.kind == "ray" else Vector2(-float(_haul.shift) / len, float(_haul.dz) / len * 0.55)
	_f.set_limp(Vector3.DOWN + trail, maxf(0.0, (_haul.sag as Vector2).x), held, 0.09 * air)
	_f._push_shape()
	_f._pose_sticks()
	if up > 0.05 and fmod(_t, 0.16) < delta:
		# Nước chảy thành dòng từ chỗ thấp nhất: đuôi, đầu, chót vây; kéo xong thì nhỏ giọt thưa dần.
		var dry := clampf(1.0 - maxf(0.0, _t - LIFT_T) / 14.0, 0.12, 1.0)
		if randf() < dry:
			_drip(g, len, up < 0.98)
	if is_instance_valid(_f._pool):
		_f._pool.put(g.origin)
	if fmod(maxf(0.0, _t - 0.4), PULL) < delta and _t > 0.4 and up < 0.98:
		Sfx.play("climb", g.origin, -5.0)
		Sfx.play("creak2", g.origin, -8.0)
	_draw_ropes()
	for e: Dictionary in _pullers:
		_pull_pose(e, _lifted(want) >= 1.0)
	_haul_cam(s, side)


## Giọt nước lẫn máu rời khỏi mặt dưới của xác.
func _drip(g: Transform3D, len: float, wet: bool) -> void:
	var z := [-0.42, 0.40, -0.2, 0.1].pick_random() as float
	var lp := Vector3(0, 0, z)
	if _f.kind == "ray":
		lp = Vector3([-0.5, 0.5, 0.0].pick_random() as float, 0, -0.05 if randf() < 0.6 else -0.2)
	var at := g * (_f.deform(lp) * len) + Vector3(0, -0.02 * len, 0)
	FX.burst(h.world, at, Color(0.50, 0.10, 0.09, 0.8) if randf() < 0.35 else Color(0.9, 0.96, 1.0, 0.7), 7 if wet else 2, Vector3.DOWN, 8.0, 0.1, 0.5, 0.9, 0.07, 0.6, Vector3(0, -9.8, 0))


# ---------- Hạ xuống boong ----------

func _pose_bed(delta: float, s: Ship) -> void:
	var bed: Dictionary = _haul.bed
	var len := _f.length
	var at: Vector3 = bed.at
	var side: float = _haul.side
	var xf := s.visual.global_transform
	var fat := 0.078 if _f.kind == "white" else 0.092        # nửa bề dày thân khi nằm nghiêng (đơn vị thân)
	if not bed.has("y"):
		_deck_rig(s)
		bed["y"] = Vector2(at.y + 2.0 + fat * len, 0.0)
		bed["hit"] = false
		_haul.sway = Vector2(0.09, 0.0)
	var t := _t - LIFT_T - 0.32
	var rest := at.y + fat * len
	var goal := lerpf(at.y + 2.0 + fat * len, rest - 0.02, smoothstep(0.1, 2.0, t))
	bed["y"] = _spring(bed["y"], goal, 60.0, 11.0, delta)
	var y := maxf((bed["y"] as Vector2).x, rest - 0.05)
	var low := 1.0 - clampf((y - rest) / (0.10 * len), 0.0, 1.0)         # đã chạm boong tới đâu
	if low > 0.6 and not bool(bed["hit"]):
		bed["hit"] = true
		Sfx.play("jump_land", xf * at, -2.0)
		Sfx.play("splash", xf * at, -12.0)
		_haul.sag = Vector2((_haul.sag as Vector2).x, -2.2)
		FX.burst(h.world, xf * (at + Vector3(0, 0.08, 0)), Color(0.9, 0.95, 1.0, 0.7), 26, Vector3.UP, 80.0, 0.6, 2.2, 0.5, 0.09, 1.0, Vector3(0, -9.8, 0))
	_haul.sway = _spring(_haul.sway, 0.0, 3.0, 0.5 + 6.0 * low, delta)
	var sway := (_haul.sway as Vector2).x
	# Đang treo thì võng nhiều; chạm boong thì phần treo được sàn đỡ, đầu đuôi xoãi ra theo mặt boong.
	_haul.sag = _spring(_haul.sag, lerpf(float(SAG[_f.kind]), 0.85, low), 34.0, 4.2, delta)
	var roll := lerpf(PI * 0.5, 1.22, low)
	var z1 := at.z + len * 0.3
	var z0 := at.z - len * 0.3
	var p: Dictionary = s.prof
	var slope := atan2(ShipLayout.floor_y(p, at.x, z0) - ShipLayout.floor_y(p, at.x, z1), len * 0.6)
	var bz := Vector3(0, sin(slope), -cos(slope))
	var by := Vector3(side * sin(roll), cos(roll), 0)
	var bas := Basis(Vector3(0, 0, 1), sway * 0.7) * Basis(by.cross(bz).normalized(), by, bz).orthonormalized()
	_f.global_transform = xf * Transform3D(bas, Vector3(at.x + sin(sway) * 3.0, y, at.z))
	var n := (xf.basis * Vector3(0, cos(slope), sin(slope))).normalized()
	_f.set_bed(n, xf * (at + Vector3(0, 0.012, 0)))
	var trail := xf.basis.x * -(_haul.sway as Vector2).y * 0.9
	_f.set_limp(Vector3.DOWN + trail, maxf(0.0, (_haul.sag as Vector2).x), Vector2(0.0, 0.12), 0.10)
	_f._push_shape()
	_f._pose_sticks()
	if fmod(_t, 0.2) < delta and randf() < clampf(1.2 - t * 0.12, 0.0, 1.0) and low < 0.9:
		_drip(_f.global_transform, len, t < 1.5)
	bed["slack"] = low
	_draw_ropes()
	for e: Dictionary in _pullers:
		_guide_pose(e)
	_bed_cam(s)


## Đổi sang cảnh trên boong: thôi cần và tốp kéo dây ngoài mạn, thay bằng ròng rọc treo dưới dây cột buồm và hai người dằn dây.
func _deck_rig(s: Ship) -> void:
	for r: Dictionary in _ropes:
		(r.n as Node).queue_free()
	_ropes = []
	_pullers = []
	_rig.queue_free()
	_rig = Node3D.new()
	s.visual.add_child(_rig)
	var at: Vector3 = _haul.bed.at
	var p: Dictionary = s.prof
	var m: Dictionary = {}
	for k: Dictionary in s.mast_list:
		if m.is_empty() or absf(float(k.z) - at.z) < absf(float(m.z) - at.z):
			m = k
	var head := Vector3(0, float(m.get("top_y", at.y + 9.0)) - 0.4, float(m.get("z", at.z)))
	var block := Vector3(at.x * 0.6, minf(at.y + 6.5, head.y - 1.0), at.z)
	var b := GeoKit.Batch.new()
	var mat := Whaleboat.mats()
	b.cyl(mat.oak, block + Vector3(0, -0.14, 0), block + Vector3(0, 0.14, 0), 0.10, 0.10, 10)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	_rig.add_child(mi)
	_rope(func() -> Vector3: return _rig.to_global(block), func() -> Vector3: return _rig.to_global(head))
	var dz: float = _haul.dz
	for sz: float in [-1.0, 1.0]:
		var u := sz * dz / _f.length
		_rope(func() -> Vector3: return _rig.to_global(block), _strap_top.bind(u))
		# Người đứng hai bên, ngoài tầm vây, tay giữ dây dằn cho cá khỏi văng.
		for sx: float in [sz, -sz]:
			var q := Vector3(at.x + sx * (float(_haul.bed.wide) + 1.0), 0, at.z - sz * dz)
			q.y = ShipLayout.floor_y(p, q.x, q.z)
			if absf(q.y - at.y) > 0.3 or absf(q.x) > ShipLayout.deck_half_width(p, q.z) - 0.35 or ShipLayout.in_hole(p, q.x, q.z) or not ShipLayout.is_clear(p, s.obstacles, q):
				continue
			var sd := 950 + int(sz * 3.0)
			var man := Human.create(Crew.outfit("player", sd), sd)
			_rig.add_child(man)
			man.position = q
			man.rotation.y = atan2(at.x - q.x, (at.z - sz * dz) - q.z)
			man.play(Human.A_IDLE, 0.0)
			man.anim.seek(randf())
			var pose := HunterPose.new()
			pose.weight = 1.0
			pose.left = 1.0
			pose.palm = Vector3(0, -1, 0.15)
			man.skeleton.add_child(pose)
			_pullers.append({"n": man, "pose": pose, "u": u})
			var near := func() -> Vector3: return man.global_transform * Vector3(-0.12, 0.98, 0.20)
			_rope(_strap_side.bind(u, man), near)
			break
	_clear_deck(s)


## Dọn chỗ cho cá nằm (lúc màn hình đang tối): thuỷ thủ đang đứng trong khoảng ấy lùi ra ngoài, và từ đây ai đi qua cũng vòng.
func _clear_deck(s: Ship) -> void:
	var at: Vector3 = _haul.bed.at
	var wide := float(_haul.bed.wide) + 0.35
	var half := _f.length * 0.5 + 0.3
	var p: Dictionary = s.prof
	var ob := {"x": at.x, "z": at.z, "half": half - wide * 0.5, "r": wide * 0.75}
	var obs: Array = [ob]
	var taken: Array = []
	for d: Dictionary in _pullers:
		var m: Vector3 = (d.n as Node3D).position
		taken.append(m)
		obs.append({"x": m.x, "z": m.z, "half": 0.0, "r": 0.4})
	s.obstacles.append_array(obs)
	_haul.bed["obs"] = obs
	var crew: Array = []
	for c_v: Node in s.visual.find_children("*", "Fighter", true, false):
		var c := c_v as Node3D
		if c == null or c.get_parent() != s.visual or absf(c.position.y - at.y) > 1.2:
			continue
		var inside := absf(c.position.x - at.x) <= wide and absf(c.position.z - at.z) <= half
		if inside or taken.any(func(t: Vector3) -> bool: return Vector2(t.x - c.position.x, t.z - c.position.z).length() < 0.8):
			crew.append(c)
		else:
			taken.append(c.position)
	for c: Node3D in crew:
		for k in 48:
			var sx := (1.0 if c.position.x >= at.x else -1.0) * (1.0 if k % 2 == 0 else -1.0)
			var q := Vector3(at.x + sx * (wide + 0.5 + 0.25 * (k / 8)), 0, c.position.z + (k % 8 - 3.5) * 0.6)
			q.y = ShipLayout.floor_y(p, q.x, q.z)
			if absf(q.y - at.y) < 0.4 and absf(q.x) < ShipLayout.deck_half_width(p, q.z) - 0.3 and not ShipLayout.in_hole(p, q.x, q.z) and ShipLayout.is_clear(p, s.obstacles, q) \
					and not taken.any(func(t: Vector3) -> bool: return Vector2(t.x - q.x, t.z - q.z).length() < 0.8):
				c.position = q
				taken.append(q)
				break


## Chỗ dây dằn buộc vào đai: phía người đứng.
func _strap_side(u: float, man: Human) -> Vector3:
	var best := Vector3.ZERO
	var near := INF
	for i in 24:
		var q := _f.global_transform * _ring_pt(u, TAU * i / 24.0)
		var d := q.distance_to(man.global_position + Vector3(0, 0.9, 0))
		if d < near:
			near = d
			best = q
	return best


func _guide_pose(e: Dictionary) -> void:
	var n := e.n as Human
	var pose: HunterPose = e.pose
	var inv := n.global_transform.affine_inverse()
	var far := inv * _strap_side(float(e.u), n)
	var near := Vector3(-0.12, 0.98, 0.20)
	var ax := (far - near).normalized()
	pose.grip_r = near + ax * 0.06
	pose.grip_l = near + ax * 0.30
	pose.axis_r = ax
	pose.axis_l = ax
	pose.lean = -0.06


func _bed_cam(s: Ship) -> void:
	var at: Vector3 = _haul.bed.at
	var side: float = _haul.side
	var k := clampf((_t - LIFT_T) / 6.0, 0.0, 1.0)
	var len := _f.length
	# Đứng phía mũi nhìn chéo về đuôi, bên nào thoáng (không vướng xuồng, súng, cột) thì đứng bên ấy.
	if not (_haul.bed as Dictionary).has("eye"):
		var pick := Vector3(1.5, 0, -len * 0.80)
		for v: Vector2 in [Vector2(-side, 0.80), Vector2(side, 0.80), Vector2(-side, 0.68), Vector2(side, 0.68)]:
			var q := at + Vector3(v.x * 1.7, 0, -len * v.y)
			q.y = ShipLayout.floor_y(s.prof, q.x, q.z)
			if ShipLayout.is_clear(s.prof, s.obstacles, q) and absf(q.y - at.y) < 1.0:
				pick = q - at
				break
		_haul.bed["eye"] = pick
	var pos := at + (_haul.bed.eye as Vector3) + Vector3(0, 2.35 - 0.3 * k, 0.6 * k)
	h._cam.fov = 52.0
	h._cam.global_position = s.visual.global_transform * pos
	h._cam.look_at(s.visual.global_transform * (at + Vector3(0, 0.75 - 0.3 * k, 0.2)))


func _draw_ropes() -> void:
	for c: Node in _f.get_children():
		if c.has_meta("u"):
			(c as Node3D).position = _strap_off(float(c.get_meta("u")))
	for r: Dictionary in _ropes:
		var a: Vector3 = (r.a as Callable).call()
		var b: Vector3 = (r.b as Callable).call()
		var d := b - a
		var l := maxf(d.length(), 0.01)
		var y := d / l
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		(r.n as Node3D).global_transform = Transform3D(Basis(x, y * l, x.cross(y)), (a + b) * 0.5)


## Một người kéo dây: đứng xoay nghiêng bên dây, hai tay nắm dây trước bụng, kéo về và ngả cả người ra sau, rồi lần lượt
## vươn tay nắm tiếp.
func _pull_pose(e: Dictionary, hold: bool) -> void:
	var pose: HunterPose = e.pose
	var n := e.n as Human
	var g: Dictionary = e.line
	var side: float = e.side
	var c := fmod(maxf(0.0, _t - 0.4 - float(e.lag)), PULL) / PULL
	var pull := smoothstep(0.0, 0.58, c) * (1.0 - smoothstep(0.66, 0.98, c))
	var pr := smoothstep(0.0, 0.58, c) * (1.0 - smoothstep(0.62, 0.80, c))
	var pl := smoothstep(0.0, 0.58, c) * (1.0 - smoothstep(0.80, 0.98, c))
	if hold:
		pull = 0.75
		pr = 0.75
		pl = 0.75
	# Mặt xoay chéo về phía dây; ngả quanh gót chân, ngược hướng kéo.
	n.basis = Basis(Vector3(0, 0, 1), side * lerpf(0.02, 0.20, pull)) * Basis(Vector3.UP, side * (PI * 0.5 + MAN_TURN))
	var lead := g.lead as Vector3
	var last := g.last as Vector3
	var inv := n.transform.affine_inverse()
	# Điểm trên dây cách chỗ đứng s mét về phía chân cần.
	var at := func(d: float) -> Vector3:
		return inv * last.lerp(lead, clampf((n.position.x + side * d - last.x) / (lead.x - last.x), 0.0, 1.0))
	var far: Vector3 = at.call(lerpf(0.36, 0.17, pr))
	var near: Vector3 = at.call(lerpf(0.13, -0.05, pl))
	var ax := (inv.basis * (lead - last)).normalized()
	# Dây ở bên trái người (kéo mạn phải) thì tay phải nắm trước, bên kia thì ngược lại.
	pose.grip_r = far if side > 0.0 else near
	pose.grip_l = near if side > 0.0 else far
	pose.axis_r = ax
	pose.axis_l = ax
	pose.lean = lerpf(0.22, 0.06, pull)
	pose.twist = 0.0


func _haul_cam(s: Ship, side: float) -> void:
	var len := _f.length
	var k := clampf(_t / HAUL_T, 0.0, 1.0)
	var c := Vector3(float(_haul.x), 0.0, float(_haul.z))
	var pos := s.visual.global_transform * (c + Vector3(side * (len * 0.62 + 7.5 - k * 1.2), float(_haul.rail) + 2.6 + k * 0.6, -len * 0.42 - 4.0 + k * 2.0))
	# Nhìn theo con cá từ mặt nước lên tới mạn.
	var up := smoothstep(0.0, 1.0, float(_haul.up))
	var at := s.visual.global_transform * (c + Vector3(-side * 1.2, lerpf(lerpf(float(_haul.y0), float(_haul.rail), 0.45), lerpf(float(_haul.y1), float(_haul.rail), 0.5) + 0.4, up), 0.3))
	pos.y = maxf(pos.y, Waves.height(pos.x, pos.z) + 1.2)
	h._cam.fov = 50.0
	h._cam.global_position = pos
	h._cam.look_at(at)


func skip() -> void:
	if h.state == "finale":
		if _t > 0.4:
			_end_finale()
	elif h.state == "haul" and _t > 0.4:
		# Bỏ qua: tính gộp phần còn lại cho dây, độ võng đứng yên rồi mới mở bảng.
		while _t < _haul_end():
			_t += 0.05
			_pose_haul(0.05)
		_open_menu()


# ---------- Bảng chọn ----------

func _open_menu() -> void:
	h.state = "choice"
	h._fade = 0.0
	h._black.color.a = 0.0
	h._bars.visible = false
	_picked = ""
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", UIStyle.frame())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_menu.add_child(v)
	var name_s := tr(_f.display_name) if is_instance_valid(_f) else ""
	var title := UIStyle.title(tr("Hạ được %s") % name_s, 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var got := "+%s %s" % [HUD.fmt(int(reward[0])), tr("vàng")]
	if not (reward[1] as Array).is_empty():
		got += "  ·  " + "  ·  ".join(reward[1])
	var line := UIStyle.label(got, UIStyle.T_BODY)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(line)
	var more := tr("[1] Săn thêm một con cỡ này") if h.at_ceiling() else tr("[1] Săn con to hơn")
	for row: Array in [[more, "more"], [tr("[2] Thôi, đi tiếp"), "stop"]]:
		var b := UIStyle.button(str(row[0]), UIStyle.T_BODY, row[1] == "more")
		b.custom_minimum_size = Vector2(440, 48)
		b.pressed.connect(choose.bind(str(row[1])))
		v.add_child(b)
	h._ui.add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	_menu.offset_top -= 60.0
	_menu.offset_bottom -= 60.0
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	h.world.get("hud").set("modal", "san")


func _close_menu() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null
	var hud: Variant = h.world.get("hud")
	if hud != null and str(hud.get("modal")) == "san":
		hud.call("close_modal")


func choose(what: String) -> void:
	if h.state != "choice" or _picked != "":
		return
	_picked = what
	_close_menu()


func do_choice(delta: float) -> void:
	_t += delta
	_pose_haul(delta)
	# Đóng bảng bằng Esc = thôi, đi tiếp (thưởng đã nhận lúc cá chết).
	if _picked == "" and str(h.world.get("hud").get("modal")) != "san":
		_picked = "stop"
		_close_menu()
	if _picked == "":
		return
	h._fade = minf(1.0, h._fade + delta / 0.4)
	h._black.color.a = h._fade
	if h._fade >= 1.0:
		if _picked == "more":
			h.hunt_bigger()
		else:
			h.go_home()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _menu == null or key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_1, KEY_ENTER:
			choose("more")
		KEY_2:
			choose("stop")
		_:
			return
	get_viewport().set_input_as_handled()
