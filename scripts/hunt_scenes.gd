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
const PULL := 1.5              # một nhịp kéo dây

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
	var clear := maxf(r + 0.4, 0.17 * len + 0.25) if not vertical and _f.kind != "ray" else (r + 0.45 if _f.kind != "ray" else 0.11 * len + 0.5)
	var fx := side * (hb + clear)
	var water := s.visual.to_local(Vector3(s.global_position.x, 0.0, s.global_position.z)).y
	var top := lerpf(water + r, rail + r * 0.4, 0.92 if len < 8.5 else 0.55)
	_haul = {"ship": s, "side": side, "z": z, "x": fx, "y0": water - r * 0.35, "y1": top, "dz": dz, "shift": shift, "deck": deck, "rail": rail, "up": 0.0}
	var m := Whaleboat.mats()
	var b := GeoKit.Batch.new()
	var tip_y := maxf(top + r + 2.2, rail + 2.6)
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
	var b := GeoKit.Batch.new()
	var prev := Vector3.ZERO
	for i in 21:
		var q := _ring_pt(u, TAU * i / 20.0)
		if i > 0:
			b.cyl(m.rope, prev, q, 0.03, 0.03, 6)
		prev = q
	var mi := MeshInstance3D.new()
	mi.name = "Dai"
	mi.mesh = b.commit()
	_f.add_child(mi)


## Điểm trên đai ở góc a (0 = +X, PI/2 = sống lưng), hệ thân cá (mét).
func _ring_pt(u: float, a: float) -> Vector3:
	var len := _f.length
	if _f.kind == "ray":
		return Vector3(cos(a) * 0.40, sin(a) * 0.10, u) * len
	var c := SeaBeast.section(str(BigFish.KINDS[_f.kind]["mesh"]), u)
	return Vector3(cos(a) * c.z, (c.x + c.y) * 0.5 + sin(a) * (c.x - c.y) * 0.5, u) * len + Vector3(cos(a), sin(a), 0) * 0.03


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
	h._black.color.a = h._fade
	_pose_haul(delta)
	if _t >= HAUL_T:
		_open_menu()


func _pose_haul(delta: float) -> void:
	var s := _haul.get("ship") as Ship
	if not is_instance_valid(s) or not is_instance_valid(_f) or not is_instance_valid(_rig):
		return
	var side: float = _haul.side
	var up := _lifted(maxf(0.0, _t - 0.4))
	_haul.up = up
	var xf := s.visual.global_transform
	# Nằm dọc mạn, đầu về mũi tàu, lưng (có lao cắm) quay ra ngoài.
	var by := Vector3(side, 0.0, 0.0)
	var bz := Vector3(0, 0, -1)
	var local := Transform3D(Basis(by.cross(bz), by, bz), Vector3(float(_haul.x), lerpf(float(_haul.y0), float(_haul.y1), up), float(_haul.z) + float(_haul.shift)))
	var swing := sin(_t * 1.1) * 0.035 * smoothstep(0.1, 0.6, up)
	local.basis = Basis(Vector3(0, 0, 1), swing * side) * local.basis
	var g := xf * local
	if up < 0.02:
		g.origin.y = lerpf(Waves.height(g.origin.x, g.origin.z) - _f.body_radius() * 0.35, g.origin.y, up / 0.02)
	_f.global_transform = g
	if fmod(_t, 0.22) < delta and up > 0.05 and up < 1.0:
		# Nước và máu nhỏ xuống từ thân cá.
		var at := g.origin + g.basis.z * randf_range(-0.35, 0.35) * _f.length - Vector3(0, _f.body_radius(), 0)
		FX.burst(h.world, at, Color(0.55, 0.12, 0.10, 0.8) if randf() < 0.4 else Color(0.9, 0.96, 1.0, 0.7), 5, Vector3.DOWN, 12.0, 0.2, 0.8, 0.8, 0.1, 0.8, Vector3(0, -9, 0))
	if is_instance_valid(_f._pool):
		_f._pool.put(g.origin)
	if fmod(maxf(0.0, _t - 0.4), PULL) < delta and _t > 0.4 and up < 0.98:
		Sfx.play("climb", g.origin, -5.0)
		Sfx.play("creak2", g.origin, -8.0)
	for r: Dictionary in _ropes:
		var a: Vector3 = (r.a as Callable).call()
		var b: Vector3 = (r.b as Callable).call()
		var d := b - a
		var l := maxf(d.length(), 0.01)
		var y := d / l
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		(r.n as Node3D).global_transform = Transform3D(Basis(x, y * l, x.cross(y)), (a + b) * 0.5)
	for e: Dictionary in _pullers:
		_pull_pose(e, up >= 1.0)
	_haul_cam(s, side)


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
		_t = HAUL_T
		_pose_haul(0.0)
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
