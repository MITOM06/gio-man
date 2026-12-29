class_name Landing
extends Node
## Đổ bộ lên bờ ở chỗ không có cầu tàu: tàu hạ hết buồm, đứng yên gần bờ thì chọn đi một mình hay dẫn anh em.
## Tàu có xuồng (Game.boats): cảnh chèo vào, xuồng đậu ở bãi, lại gần bấm F để chèo về. Tàu nhỏ không có
## xuồng: nhảy xuống bơi, anh em bơi theo.
## Người đi theo vẫn là thuỷ thủ trong Game.crew (chết thì world.on_fighter_died xoá bản ghi); chỉ tạm rời boong.
## Họ đi lại đúng vệt chân người chơi vừa đi nên không đi xuyên tường / đồ. Lệnh trên bờ: scripts/crew_orders.gd.

const NEAR_SPEED := 6.0       # tàu chạy chậm hơn chừng này (m/s) là đổ bộ được: chọn xong thì tự hạ buồm, thả neo
const REACH := 300.0          # bờ xa hơn chừng này thì chưa đổ bộ được
const FIND_US := 2000         # mỗi khung dò bãi tối đa chừng này micro giây
const RUN := 6.2
const GAP := 0.95             # khoảng cách giữa hai người nối đuôi nhau trên vệt
const ROW_T := 6.0            # cảnh chèo dài chừng này giây
const ROW_APART := 7.3        # hai xuồng chèo song song cách nhau (nhân cỡ xuồng): mái chèo vươn ~3,5 mỗi bên
const BODY := 0.3             # bán kính người khi né vật
const SPOT_R := 2.4           # đứng cách xuồng chừng này thì bấm được

var world: Node
var enabled := true           # false: bỏ cảnh chèo (kịch bản thử)
var state := ""               # "" | "row_in" | "row_out"
var party: Array = []         # Fighter đang đi theo
var swim_home: SwimHome = null   # anh em đang bơi về tàu theo lệnh
var boats: Array = []         # xuồng đậu ở bãi: {node, at, dir}
var ashore := false           # đang đổ bộ (có người hoặc xuồng ở ngoài tàu)
var orders: CrewOrders        # hô lệnh cho người đi theo
var shore_at := Vector3.ZERO  # chỗ đặt chân lúc lên bờ (tàu không xuồng thì lệnh về xuồng là về đây)
var pick := 0                 # số anh em đang chọn trong bảng đổ bộ

var _trail: Array = []        # vệt chân người chơi: Vector3
var _dist: Array = []         # quãng đường cộng dồn tới từng điểm
var _ship: Ship
var _hull_warned := false
var _side := 1.0

var _cache := {}
var _cache_at := Vector3.INF
var _find := {}               # lượt dò bãi đang chạy dở (_find_start)
var _find_frame := -1

var _menu: PanelContainer
var _menu_opt := {}
var _count_label: Label
var _go_button: Button

var _t := 0.0
var _cam: Camera3D
var _old_cam: Camera3D
var _stage: Node3D
var _ui: CanvasLayer
var _fade: ColorRect
var _rows: Array = []         # xuồng đang chèo: {node, from, to, oars, poses}
var _after := Callable()
var _sfx_mode := Node.PROCESS_MODE_INHERIT


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	orders = CrewOrders.new()
	orders.world = world
	orders.land = self
	add_child(orders)
	var feet := FootFall.new()       # tiếng chân lính trên bờ
	feet.world = world
	feet.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(feet)


func _exit_tree() -> void:
	if state != "":
		get_tree().paused = false
		Sfx.process_mode = _sfx_mode


# ---------- Điều kiện và tìm bãi ----------

## {} hoặc {island, shore (mép nước), land (chỗ đặt chân), dir (hướng vào bờ), name}.
func option() -> Dictionary:
	var s: Ship = world.player_ship
	if not is_instance_valid(s) or s.sinking or s.boarded or ashore or state != "" or world.hunting() \
			or not (world.get("_boarding") as Dictionary).is_empty():
		return {}
	if absf(s.speed) > NEAR_SPEED:
		return {}
	# Dò cả vòng quanh tàu mất 15–19 ms ở đảo lớn: rải vài khung, trong lúc dò dùng kết quả cũ (nếu còn gần chỗ cũ).
	var p := s.global_position
	if _cache_at == Vector3.INF:
		_cache_at = p
		_cache = _find_beach(s)
		_find = {}
	elif _find.is_empty() and p.distance_to(_cache_at) > 2.0:
		_find = _find_start(s)
	if not _find.is_empty() and Engine.get_process_frames() != _find_frame:
		_find_frame = Engine.get_process_frames()
		if _find_run(_find, FIND_US):
			_cache_at = _find["p"]
			_cache = _find["best"]
			_find = {}
	return _cache if p.distance_to(_cache_at) < 12.0 else {}


func _find_beach(s: Ship) -> Dictionary:
	var f := _find_start(s)
	_find_run(f, 1 << 40)
	return f["best"]


func _find_start(s: Ship) -> Dictionary:
	var p := s.global_position
	var out := {"p": p, "from": s.half_beam + 6.0, "rays": [], "i": 0, "t": s.half_beam + 6.0, "best": {}, "best_t": REACH}
	var tries: Array = []      # [hướng, đảo]
	for isl: Island in world.islands:
		# Ở cảng đã cập cầu tàu thì đi cầu; chỗ khác của đảo cảng vẫn đổ bộ được.
		if isl.has_port and p.distance_to(isl.mooring.origin) < 90.0:
			return out
		if isl.near(p, REACH):
			var d := isl.position - p
			d.y = 0.0
			tries.append([d.normalized(), isl])
	var ml: Mainland = world.mainland
	if ml.sdist(p.x, p.z) > -REACH:
		var ind := ml.inland_at(p.x, p.z)
		tries.append([Vector3(ind.x, 0.0, ind.y).normalized(), ml.proxy])
	for tr_: Array in tries:
		for deg: float in [0.0, 22.0, -22.0, 45.0, -45.0, 70.0, -70.0]:
			(out["rays"] as Array).append([(tr_[0] as Vector3).rotated(Vector3.UP, deg_to_rad(deg)), tr_[1]])
	return out


## Dò tiếp cho tới khi hết `budget_us`; true = xong cả vòng, kết quả ở f["best"].
func _find_run(f: Dictionary, budget_us: int) -> bool:
	var t0 := Time.get_ticks_usec()
	var rays: Array = f["rays"]
	var p: Vector3 = f["p"]
	while int(f["i"]) < rays.size():
		var dir: Vector3 = rays[f["i"]][0]
		var t: float = f["t"]
		var best_t: float = f["best_t"]
		while t < best_t:
			if Time.get_ticks_usec() - t0 > budget_us:
				f["t"] = t
				return false
			var q := p + dir * t
			if float(world.terrain_height(q)) > -0.35:
				var land := _landing_spot(q, dir)
				if land != Vector3.INF:
					var isl2: Island = rays[f["i"]][1]
					f["best_t"] = t
					f["best"] = {"island": isl2, "shore": Vector3(q.x, 0.0, q.z), "land": land, "dir": dir,
						"name": tr(str(isl2.def["name"]))}
				break
			t += 2.0
		f["i"] = int(f["i"]) + 1
		f["t"] = f["from"]
	return true


## Chỗ đặt chân trên bãi sau mép nước: đất thoải, không lọt vào nhà / đá / cây. INF = bờ dốc, không lên được.
func _landing_spot(shore: Vector3, dir: Vector3) -> Vector3:
	var prev := float(world.terrain_height(shore))
	var t := 0.5
	while t < 14.0:
		var q := shore + dir * t
		var h := float(world.terrain_height(q))
		if h - prev > 0.55:
			return Vector3.INF      # vách
		prev = h
		if _rock_near(q):
			return Vector3.INF
		if h > 0.45:
			var at := Vector3(q.x, h, q.z)
			return at if unblock(at).distance_to(at) < 0.05 else Vector3.INF
		t += 0.5
	return Vector3.INF


## Lòng bãi chỗ xuồng ủi vào có đá tảng chắn không (rộng cỡ nửa thân xuồng).
func _rock_near(q: Vector3) -> bool:
	for isl: Island in world.islands:
		if isl.near(q, 2.0) and isl.obstacle_push(q.x, q.z, 1.4) != Vector2.ZERO:
			return true
	return false


## Đẩy một chỗ đứng ra khỏi vật đặc trên đảo (nhà, đá, thân cây).
func unblock(at: Vector3) -> Vector3:
	var hs: Halls = world.halls
	if hs != null and hs.owns(at):
		return hs.push_out(at)
	for isl: Island in world.islands:
		if not isl.near(at, 2.0):
			continue
		var push := isl.obstacle_push(at.x, at.z, BODY)
		if push != Vector2.ZERO:
			at.x += push.x
			at.z += push.y
	var inl: Inland = world.inland
	if inl != null:
		at = inl.push_out(at)
	return at


## Đoạn đi a → b có đâm vào vật có va chạm không (tường nhà, thân xuồng...). Sàn dốc thoải không tính.
func blocked(a: Vector3, b: Vector3) -> bool:
	var d := b - a
	d.y = 0.0
	if d.length() < 0.001:
		return false
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.8, 0), b + Vector3(0, 0.8, 0) + d.normalized() * BODY, 1)
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.6


# ---------- Bảng chọn ----------

## Số người đi cùng được (không tính người chơi).
func capacity() -> int:
	var b := Game.boats(world.player_ship.spec)
	var room := 4 if int(b.count) == 0 else int(b.count) * int(b.seats) - 1
	return mini(room, _volunteers().size())


## Thuỷ thủ rời trạm được: người dự bị trước, rồi pháo thủ, người kéo buồm. Người lái ở lại giữ tàu.
func _volunteers() -> Array:
	var s: Ship = world.player_ship
	var out: Array = []
	for kind: String in ["reserve", "gun", "sail"]:
		for c_v: Variant in s.crew:
			if not is_instance_valid(c_v):
				continue
			var f := c_v as Fighter
			if f.alive and f.crew_id >= 0 and str(f.station.get("kind", "")) == kind:
				out.append(f)
	return out


func open_menu() -> void:
	var opt := option()
	if opt.is_empty() or world.hud.modal != "":
		return
	_menu_opt = opt
	if _menu != null:
		_menu.queue_free()
	var boat := int(Game.boats(world.player_ship.spec).count) > 0
	var n := capacity()
	pick = n
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", UIStyle.frame())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_menu.add_child(v)
	var title := UIStyle.title(tr("Đổ bộ lên %s") % str(opt.name), 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	if fort_in_range():
		var warn := UIStyle.label(tr("Pháo đồn bắn tới được tàu: không ai cầm lái, neo lâu dễ bị đánh chìm."), UIStyle.T_BODY, Color(0.95, 0.62, 0.3))
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		warn.custom_minimum_size.x = 440
		warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(warn)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var less := UIStyle.button("−", UIStyle.T_BODY)
	less.custom_minimum_size = Vector2(56, 46)
	less.pressed.connect(func() -> void: set_pick(pick - 1))
	row.add_child(less)
	_count_label = UIStyle.label("", UIStyle.T_BODY)
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_count_label)
	var more := UIStyle.button("+", UIStyle.T_BODY)
	more.custom_minimum_size = Vector2(56, 46)
	more.pressed.connect(func() -> void: set_pick(pick + 1))
	row.add_child(more)
	less.disabled = n <= 0
	more.disabled = n <= 0
	v.add_child(row)
	var rows: Array = [["", func() -> void: choose(pick)],
		[tr("[1] Chèo xuồng vào một mình") if boat else tr("[1] Nhảy xuống bơi vào một mình"), func() -> void: choose(0)]]
	if str((world.get("_land_opt") as Dictionary).get("type", "")) == "beach":
		rows.append([tr("[2] Chỉ thả neo"), anchor_only])
	rows.append([tr("[Esc] Thôi"), func() -> void: choose(-1)])
	for i in rows.size():
		var b := UIStyle.button(str(rows[i][0]), UIStyle.T_BODY, i == 0)
		b.custom_minimum_size = Vector2(440, 46)
		b.pressed.connect(rows[i][1])
		v.add_child(b)
		if i == 0:
			_go_button = b
	set_pick(pick)
	_ensure_ui()
	_ui.add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	world.hud.modal = "dobo"


## Số xuồng phải hạ khi đi count anh em (tính cả mình).
func boats_for(count: int) -> int:
	var b := Game.boats(world.player_ship.spec)
	if int(b.count) == 0:
		return 0
	return clampi(ceili((count + 1) / float(int(b.seats))), 1, int(b.count))


func set_pick(n: int) -> void:
	pick = clampi(n, 0, capacity())
	var used := boats_for(pick)
	_count_label.text = tr("Anh em đi cùng: %d / %d") % [pick, capacity()] + ("  ·  " + tr("%d xuồng") % used if used > 0 else "")
	_go_button.text = (tr("[Enter] Chèo xuồng vào") if used > 0 else tr("[Enter] Bơi vào"))
	_go_button.text += "  ·  " + tr("phím ← → đổi số người")


## Không đổ bộ, chỉ thả neo đứng đó (nhảy xuống bơi vào tuỳ ý).
func anchor_only() -> void:
	_close_menu()
	var opt: Dictionary = world.get("_land_opt")
	if str(opt.get("type", "")) == "beach":
		world._do_land(opt)


## Còn đồn pháo địch với tháp bắn tới được tàu mình: lên bờ là bỏ tàu neo cho nó bắn.
func fort_in_range() -> bool:
	var s: Ship = world.player_ship
	for f_v: Variant in world.forts:
		var f := f_v as Fort
		if f.is_hostile() and f.alive_towers() > 0 and f.global_position.distance_to(s.global_position) < Fort.GUN_RANGE:
			return true
	return false


func _close_menu() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null
	if world.hud.modal == "dobo":
		world.hud.modal = ""


## count < 0: thôi; 0: một mình; > 0: dẫn chừng đó người.
func choose(count: int) -> void:
	_close_menu()
	var opt := option() if count >= 0 else {}
	if opt.is_empty():
		return
	go(opt, mini(count, capacity()))


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _menu != null and key != null and key.pressed and not key.echo and world.hud.modal == "dobo":
		var code := key.physical_keycode
		if code in [KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_1, KEY_2]:
			get_viewport().set_input_as_handled()
			match code:
				KEY_LEFT: set_pick(pick - 1)
				KEY_RIGHT: set_pick(pick + 1)
				KEY_1: choose(0)
				KEY_2: anchor_only()
				_: choose(pick)
		return
	if state != "" and key != null and key.pressed and not key.echo and _t > 0.6 \
			and key.physical_keycode in [KEY_SPACE, KEY_ESCAPE, KEY_F]:
		get_viewport().set_input_as_handled()
		_finish()


# ---------- Đi và về ----------

func go(opt: Dictionary, count: int) -> void:
	var s: Ship = world.player_ship
	_ship = s
	if not s.anchored:
		Sfx.shout("anchor_down", 3.0)
	s.sail_level = 0
	s.sail_target = 0
	s.anchored = true
	s.speed = 0.0
	world.clear_course()
	world._land_island = opt.island
	_side = signf(s.to_local(opt.shore).x)
	if _side == 0.0:
		_side = 1.0
	var ids: Array = []
	var looks: Array = []
	var men := _volunteers()
	for i in mini(count, men.size()):
		var f := men[i] as Fighter
		ids.append(f.crew_id)
		looks.append(f.human.outfit)
		s.crew.erase(f)
		world.combatants.erase(f)
		f.queue_free()
	orders.reset()
	shore_at = opt.land
	ashore = true
	_hull_warned = s.hp < s.max_hp * 0.5     # hỏng sẵn từ trước thì khỏi báo
	world._discover(opt.island)
	Game.hp_frac = s.hp / s.max_hp
	Game.save_game()
	var b := Game.boats(s.spec)
	if int(b.count) == 0:
		_swim_in(opt, ids)
		return
	# Đủ xuồng cho số người đi (tính cả mình).
	var used := boats_for(ids.size())
	_show_deck_boats(used, false)
	var land := func() -> void: _arrive(opt, ids, used)
	if not enabled:
		land.call()
		return
	var dir: Vector3 = opt.dir
	_start_row("row_in", (opt.shore as Vector3) - dir * 24.0, dir, used, looks, opt, land)


## Chỗ đậu xuồng thứ i: kéo hẳn lên cát (đuôi vừa khỏi mép nước), nằm nghiêng theo dốc bãi.
## Vướng cây / đá thì dịch dọc bãi.
func _boat_at(opt: Dictionary, i: int) -> Dictionary:
	var sc: Vector3 = Game.boats(_ship.spec).scale
	var dir: Vector3 = opt.dir
	var right := dir.cross(Vector3.UP)
	var step := 2.5 * sc.x + 1.4
	var half := 4.05 * sc.z
	var at := Vector3.ZERO
	var used: Array = []
	for k in i + 1:
		for off: float in [0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0, 4.0, -4.0]:
			if used.has(off):
				continue
			var base: Vector3 = (opt.shore as Vector3) + right * off * step
			var t := -8.0
			while t < 8.0 and float(world.terrain_height(base + dir * t)) < 0.12:
				t += 0.25
			at = base + dir * (t + half)
			var clear := true
			for f: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
				var q: Vector3 = at + dir * half * f
				q.y = float(world.terrain_height(q))
				if unblock(q).distance_to(q) > 0.05:
					clear = false
			if clear:
				used.append(off)
				break
	var stern := float(world.terrain_height(at - dir * half * 0.75))
	var bow := float(world.terrain_height(at + dir * half * 0.75))
	var mid := float(world.terrain_height(at))
	at.y = maxf(mid, (stern + bow) * 0.5) + 0.36 * sc.y
	return {"at": at, "dir": dir, "scale": sc, "pitch": atan2(bow - stern, half * 1.5)}


func _boat_node(sc: Vector3) -> Node3D:
	var root := Node3D.new()
	var hull := MeshInstance3D.new()
	hull.mesh = Whaleboat.mesh(true)
	hull.scale = sc
	root.add_child(hull)
	return root


## Xuồng đậu ở bãi: có vật cản để người không đi xuyên.
func _beach_boat(opt: Dictionary, i: int) -> void:
	var spot := _boat_at(opt, i)
	var sc: Vector3 = spot.scale
	var dir: Vector3 = spot.dir
	var root := _boat_node(sc)
	world.add_child(root)
	root.global_position = spot.at
	root.rotation = Vector3(spot.pitch, atan2(-dir.x, -dir.z), 0)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.3 * sc.x, 1.1 * sc.y, 7.0 * sc.z)
	cs.shape = box
	cs.position.y = 0.3 * sc.y
	body.add_child(cs)
	root.add_child(body)
	# Hai mái chèo gác trong lòng xuồng.
	for sx: float in [-1.0, 1.0]:
		var oar := MeshInstance3D.new()
		oar.mesh = Whaleboat.oar_mesh()
		oar.scale = Vector3.ONE * sc.x
		oar.position = Vector3(sx * 0.45 * sc.x, Whaleboat.SEAT_Y * sc.y + 0.05, -0.8 * sc.z)
		root.add_child(oar)
	boats.append({"node": root, "at": spot.at, "dir": dir, "half": 4.05 * sc.z})


func _arrive(opt: Dictionary, ids: Array, used: int) -> void:
	for i in used:
		_beach_boat(opt, i)
	var dir: Vector3 = opt.dir
	# Đứng ngay trước mũi chiếc đầu.
	var at := _ground(unblock((boats[0].at as Vector3) + dir * (float(boats[0].half) + 1.0)))
	var ch: PlayerCharacter = world.character
	world.mode = world.Mode.FOOT
	ch.set_active(true)
	ch.place(at + Vector3(0, 0.3, 0), atan2(-dir.x, -dir.z))
	_reset_trail([at])
	var right := dir.cross(Vector3.UP)
	for k in ids.size():
		var off := right * (float(k % 4) - 1.5) * 1.1 + dir * (0.9 * float(k / 4) - 0.3)
		var q := unblock(at + off)
		q = _ground(q if float(world.terrain_height(q)) > -0.6 else at)
		_spawn_man(int(ids[k]), q, atan2(dir.x, dir.z))
	_message(ids.size())


## Tàu nhỏ: nhảy khỏi mạn phía bờ, anh em nhảy theo và bơi.
func _swim_in(opt: Dictionary, ids: Array) -> void:
	var s := _ship
	var ch: PlayerCharacter = world.character
	var z := ShipLayout.z_of(s.prof, 0.55)
	var out := s.global_transform.basis.x * _side
	var g := s.visual.to_global(Vector3(0, 0, z))
	var mine := g + out * (s.half_beam + 3.5)
	mine.y = Waves.height(mine.x, mine.z)
	world.mode = world.Mode.FOOT
	ch.set_active(true)
	var gate := ShipLayout.gangway(s.prof, _side)
	ch.enter_ship(s, gate - Vector3(_side * 0.6, 0, 0), "deck", -_side * PI * 0.5)
	ch.dive_to(mine)
	_reset_trail([mine])
	var fwd := s.forward()
	for k in ids.size():
		var q := g + out * (s.half_beam + 1.8 + 1.5 * float(k / 2)) + fwd * (1.3 if k % 2 == 0 else -1.3) * (1.0 + float(k / 2))
		q.y = Waves.height(q.x, q.z) - 1.0
		_spawn_man(int(ids[k]), q, atan2(out.x, out.z))
		FX.splash(world, Vector3(q.x, q.y + 1.0, q.z), 0.3)
	_message(ids.size())


func _message(n: int) -> void:
	if n > 0:
		Game.say(tr("%d anh em theo bạn lên bờ.") % n)
		orders.tip()


func _spawn_man(id: int, at: Vector3, yaw: float) -> void:
	var f := Fighter.spawn(world, world, at, "crew", Crew.outfit("player", id))
	f.display_name = tr("Thuỷ thủ")
	f.human.set_arms(Weapons.random_melee(id), "sung_ngan")
	f.crew_id = id
	f.hp = 110.0
	f.max_hp = 110.0
	f.damage = 20.0 * (1.0 + Mates.bonus("board"))
	f.loot = 0
	f.job = "follow"
	f.rotation.y = yaw
	party.append(f)


## Mã những người đang ở trên bờ (world không dựng trùng họ lên tàu).
func ids_ashore() -> Array:
	var out: Array = []
	for f_v: Variant in party:
		if is_instance_valid(f_v) and (f_v as Fighter).alive:
			out.append((f_v as Fighter).crew_id)
	if swim_home != null:
		out.append_array(swim_home.ids())      # đang bơi về tàu
	return out


## Anh em về tàu trước (chèo xuồng lúc khuất mắt), để lại một xuồng ở bãi.
func send_home(men: Array) -> void:
	for f: Fighter in men:
		party.erase(f)
		world.combatants.erase(f)
		f.queue_free()
	while boats.size() > 1:
		var b: Dictionary = boats.pop_back()
		if is_instance_valid(b.node):
			(b.node as Node).queue_free()
		_show_deck_boats(1, true)
	world.on_crew_hired()


## Đã ra tới chỗ nước sâu: bơi tiếp về thang mạn (SwimHome).
func _swim_off(f: Fighter) -> void:
	if swim_home == null:
		swim_home = SwimHome.new()
		swim_home.world = world
		add_child(swim_home)
	party.erase(f)
	world.combatants.erase(f)
	swim_home.take(f)


## Cất hết người và xuồng ở bãi (không đụng Game.crew).
func disband() -> void:
	orders.reset()
	for f_v: Variant in party:
		if is_instance_valid(f_v) and (f_v as Fighter).alive:
			world.combatants.erase(f_v)
			(f_v as Node).queue_free()
	party = []
	if swim_home != null:
		swim_home.clear()
	for b: Dictionary in boats:
		if is_instance_valid(b.node):
			(b.node as Node).queue_free()
	boats = []
	_trail = []
	_dist = []
	_cache_at = Vector3.INF
	if ashore:
		ashore = false
		_show_deck_boats(9, true)


## Người chơi đã về tàu (chèo, bơi, được đón...): anh em còn sống về cùng.
func recall() -> void:
	var n := ids_ashore().size()
	disband()
	world.on_crew_hired()
	if n > 0:
		Game.say(tr("%d anh em đã về tàu.") % n)


func _show_deck_boats(n: int, on: bool) -> void:
	var s: Ship = world.player_ship
	if not is_instance_valid(s):
		return
	for i in mini(n, 2):
		var b := s.visual.get_node_or_null("DeckBoat%d" % i) as Node3D
		if b != null:
			b.visible = on


## [F] ở xuồng đậu trên bãi: {dist, radius, type, text} hoặc {}.
func foot_option(p: Vector3) -> Dictionary:
	var best := INF
	for b: Dictionary in boats:
		var rel: Vector3 = p - (b.at as Vector3)
		var along := clampf(rel.dot(b.dir), -float(b.half), float(b.half))
		var off: Vector3 = rel - (b.dir as Vector3) * along
		off.y = 0.0
		best = minf(best, off.length())
	if best > SPOT_R:
		return {}
	return {"dist": best, "radius": SPOT_R, "type": "dobo_back", "text": tr("[F] Chèo xuồng về tàu")}


## [F] trên boong tàu mình: cạnh xuồng (tàu không xuồng: ở hai cửa mạn) khi đủ điều kiện đổ bộ.
func deck_option(lp: Vector3) -> Dictionary:
	if option().is_empty():
		return {}
	var s: Ship = world.player_ship
	var best := INF
	var spots: Array = ShipBuilder.BOAT_SPOTS.get(str(s.spec.get("id", "")), [])
	var b := Game.boats(s.spec)
	if int(b.count) > 0:
		var sc: Vector3 = b.scale
		for at: Vector2 in spots:
			var dx := maxf(0.0, absf(lp.x - at.x) - 1.22 * sc.x)
			var dz := maxf(0.0, absf(lp.z - at.y) - 4.0 * sc.z)
			best = minf(best, Vector2(dx, dz).length())
	else:
		for side: float in [-1.0, 1.0]:
			best = minf(best, lp.distance_to(ShipLayout.gangway(s.prof, side)))
	if best > 1.1:
		return {}
	return {"dist": best + 0.4, "radius": 1.5, "type": "dobo", "text": tr("[F] Đổ bộ lên bờ")}


func row_back() -> void:
	if state != "" or boats.is_empty():
		return
	var s: Ship = world.player_ship
	var home := func() -> void:
		var side := signf(s.to_local(boats[0].at).x) if not boats.is_empty() else 1.0
		if side == 0.0:
			side = 1.0
		world._enter_deck(ShipLayout.gangway(s.prof, side) - Vector3(side * 0.8, 0, 0), -side * PI * 0.5)
		recall()
		Game.save_game()
	if not enabled:
		home.call()
		return
	var b: Dictionary = boats[0]
	var to := s.global_position - (b.at as Vector3)
	to.y = 0.0
	var dir := to.normalized()
	var looks: Array = []
	for f_v: Variant in party:
		if is_instance_valid(f_v) and (f_v as Fighter).alive:
			looks.append((f_v as Fighter).human.outfit)
			(f_v as Node3D).visible = false
	var used := boats.size()
	for bb: Dictionary in boats:
		(bb.node as Node3D).visible = false
	# Xuồng đã đẩy xuống nước, cách mép bãi một đoạn.
	var off_beach := (b.at as Vector3) - (b.dir as Vector3) * (float(b.half) * 2.0 + 3.0)
	_start_row("row_out", off_beach, dir, used, looks, {}, home)


# ---------- Theo chân ----------

func _reset_trail(points: Array) -> void:
	_trail = []
	_dist = []
	for q: Vector3 in points:
		_push_trail(q)


func _push_trail(q: Vector3) -> void:
	_dist.append(0.0 if _trail.is_empty() else float(_dist[-1]) + q.distance_to(_trail[-1]))
	_trail.append(q)


func _ground(p: Vector3) -> Vector3:
	p.y = float(world.terrain_height(p))
	return p


func _point_at(s: float) -> Vector3:
	var lo := 0
	var hi := _dist.size() - 1
	while lo < hi:
		var mid := (lo + hi) / 2
		if float(_dist[mid]) < s:
			lo = mid + 1
		else:
			hi = mid
	if lo == 0:
		return _trail[0]
	var k := inverse_lerp(float(_dist[lo - 1]), float(_dist[lo]), s)
	return (_trail[lo - 1] as Vector3).lerp(_trail[lo], clampf(k, 0.0, 1.0))


func _process(delta: float) -> void:
	if state != "":
		_row_step(delta)
		return
	if _menu != null and (world.hud.modal != "dobo" or option().is_empty()):
		_close_menu()
	if not ashore or get_tree().paused:
		return
	var s: Ship = world.player_ship
	if not _hull_warned and is_instance_valid(s) and not s.sinking and s.hp < s.max_hp * 0.5:
		_hull_warned = true
		Game.say(tr("Tàu neo ngoài kia đang bị đánh, thân còn dưới một nửa! Về tàu mau."))
	var ch: PlayerCharacter = world.character
	# Về tàu bằng đường nào cũng tính (chèo, bơi rồi trèo mạn, được đón, chết được kéo về).
	if world.mode == world.Mode.SAIL or (ch.active and ch.ship == world.player_ship and ch.level != "dive"):
		recall()
		return
	if not ch.active or ch.ship != null or ch.level == "dive" or _trail.is_empty():
		return
	var p := ch.global_position
	var step: float = p.distance_to(_trail[-1])
	if step > 30.0:
		# Đi nhanh / dịch chuyển: anh em tới theo ngay sau lưng.
		_reset_trail([p])
		for f_v: Variant in (party if orders.order in ["follow", "guard"] else []):
			if is_instance_valid(f_v):
				(f_v as Fighter).position = _ground(unblock(p + Vector3(1.0, 0, 0.6)))
				(f_v as Fighter).remove_meta("trail_s")
	elif step > 0.45 and (ch.level == "swim" or ch.is_on_floor() or not ch.climb.is_empty()):
		# Không ghi điểm lúc đang nhảy trên không, kẻo người đi sau đứng lơ lửng.
		_push_trail(p)


## Mối đe doạ đáng rút kiếm (tuỳ lệnh đang có).
func threat(f: Fighter) -> Node:
	return orders.threat(f)


## Bước a → b; vướng vật (mạn xuồng, góc nhà) thì men sang một bên.
func _around(a: Vector3, b: Vector3) -> Vector3:
	# Đang trên cầu thang / mặt tường đồn: lưới vật cản chỉ tính mặt đất, đừng đẩy người xuống.
	if b.y > float(world.terrain_height(b)) + 0.35:
		return b
	for deg: float in [0.0, 45.0, -45.0, 90.0, -90.0]:
		var q := unblock(a + (b - a).rotated(Vector3.UP, deg_to_rad(deg)))
		if not blocked(a, q):
			return q
	return a


## Gọi từ Fighter._idle khi job = "follow".
func follow(f: Fighter, delta: float) -> void:
	var foe := threat(f)
	if foe != null:
		f.state = "combat"
		f._target = foe
		f.human.set_weapon("pistol" if f.has_meta("volley") else "sword")
		# Được lệnh xông vào thì địch đang đứng yên cũng phải biết mà đánh lại.
		if orders.order == "attack" and f.global_position.distance_to((foe as Node3D).global_position) < 9.0:
			(foe as Fighter).alert(f)
		return
	f.human.set_weapon("none")
	if _trail.is_empty():
		f.human.play(Human.A_IDLE)
		return
	var ch: PlayerCharacter = world.character
	var i := maxi(0, party.find(f))
	var pos := f.position
	var goal := pos
	var speed := 0.0
	var direct := false      # đi thẳng (né vật), không phải men theo vệt chân
	match orders.order:
		"follow" when orders.rest_spot(f, i) != Vector3.INF:
			# Thuyền trưởng đứng lại: dạt sang hai bên, không đứng chắn giữa máy quay và thuyền trưởng.
			f.remove_meta("trail_s")
			goal = orders.rest_spot(f, i)
			speed = _pace(pos, goal, 1.6)
			direct = true
		"follow":
			var m := _on_trail(f, float(_dist[-1]) - 1.3 - GAP * i, delta, false)
			goal = m.goal
			speed = m.speed
			direct = not f.has_meta("trail_s")
		"guard":
			var spot := orders.guard_spot(i, party.size())
			if pos.distance_to(ch.global_position) > 14.0 or not orders.clear_path(pos, spot):
				var m2 := _on_trail(f, float(_dist[-1]) - 1.0 - 0.15 * i, delta, false)
				goal = m2.goal
				speed = m2.speed
				direct = not f.has_meta("trail_s")
			else:
				f.remove_meta("trail_s")
				goal = spot
				speed = _pace(pos, spot, 4.0)
				direct = true
		"boat" when boats.is_empty():
			# Tàu không xuồng: xuống nước bơi về phía tàu.
			goal = (world.player_ship.global_position as Vector3) * Vector3(1, 0, 1)
			speed = RUN if float(world.terrain_height(pos)) > -0.4 else 2.4
			direct = true
		"boat":
			var home := orders.boat_spot(i)
			if orders.clear_path(pos, home):
				f.remove_meta("trail_s")
				goal = home
				speed = _pace(pos, home, RUN)
				direct = true
			else:
				# Lui đúng đường đã đi vào.
				var m3 := _on_trail(f, _trail_near(home) + 0.7 * i, delta, true)
				goal = m3.goal
				speed = m3.speed
				direct = not f.has_meta("trail_s")
				if f.has_meta("trail_s") and speed == 0.0:
					goal = home
					speed = _pace(pos, home, 2.0)
					direct = true
		"hold", "spread", "scatter", "attack":
			goal = f.get_meta("flee", pos) if orders.order == "scatter" else (orders.attack_spot(i) if orders.order == "attack" else f.get_meta("post", pos))
			speed = _pace(pos, goal, RUN)
			direct = true
		"ambush":
			goal = f.get_meta("nest", pos)
			speed = _pace(pos, goal, CrewOrders.CREEP)
			direct = true
			if speed == 0.0 and not f.has_meta("hid"):
				f.set_meta("hid", true)
	var others: Array = [ch.global_position]
	for o_v: Variant in party:
		if o_v != f and is_instance_valid(o_v) and (o_v as Fighter).alive:
			others.append((o_v as Fighter).position)
	var next := pos
	if speed > 0.0:
		next = pos.move_toward(Vector3(goal.x, pos.y, goal.z) if direct else goal, speed * delta)
		if direct:
			# Vướng nhà, rào, đá dài mà mãi không tới gần thêm: Fighter dò đường vòng (LandSearch).
			var way := f._via(goal)
			next = pos.move_toward(Vector3(way.x, pos.y, way.z), speed * delta)
			next = _around(pos, _pass_by(pos, next, goal, others))
			if next == pos:
				speed = 0.0
				if orders.order == "ambush":
					f.set_meta("hid", true)
	# Nhường thuyền trưởng và nhau, không đứng chồng.
	var push := Vector2.ZERO
	for q: Vector3 in others:
		var d := Vector2(next.x - q.x, next.z - q.z)
		var l := d.length()
		if l < 0.7 and absf(next.y - q.y) < 1.2:
			push += (d / l if l > 0.01 else Vector2.from_angle(float(i))) * (0.7 - l)
	if push != Vector2.ZERO:
		var side := unblock(next + Vector3(push.x, 0, push.y).limit_length(2.0 * delta))
		if not blocked(next, side):
			next = side
			speed = maxf(speed, 0.6)
	if next != pos:
		next = unblock(next)     # đi thẳng tới điểm trên vệt có thể cắt góc qua đá / tường
	var th := float(world.terrain_height(next))
	var wave := Waves.height(next.x, next.z)
	var swim := th < wave - 1.15 and goal.y < wave + 0.3
	if swim:
		next.y = wave - (0.95 if speed > 0.0 else 1.42)
	else:
		# Trên cầu, bậc, mái thì theo độ cao của vệt chân; còn lại bám đất.
		next.y = goal.y if not direct and goal.y > th + 0.35 and speed > 0.0 else (pos.y if pos.y > th + 0.35 and speed == 0.0 else th)
	if swim and orders.order == "boat" and boats.is_empty():
		_swim_off(f)
		return
	var move := next - pos
	f.position = next
	if Vector2(move.x, move.z).length() > 0.004:
		f.rotation.y = lerp_angle(f.rotation.y, atan2(move.x, move.z), 1.0 - exp(-10.0 * delta))
	elif speed == 0.0 and f.has_meta("look"):
		var lk: Vector3 = f.get_meta("look")
		f.rotation.y = lerp_angle(f.rotation.y, atan2(lk.x, lk.z), 1.0 - exp(-6.0 * delta))
	elif speed == 0.0 and orders.order in ["guard", "attack"]:
		# Đứng canh: quay mặt ra ngoài.
		var out := next - (ch.global_position if orders.order == "guard" else orders.point)
		if Vector2(out.x, out.z).length() > 0.4:
			f.rotation.y = lerp_angle(f.rotation.y, atan2(out.x, out.z), 1.0 - exp(-6.0 * delta))
	var low: bool = orders.order == "ambush" or orders.order == "scatter" and speed == 0.0 or ch.crouching and orders.order in ["follow", "guard"] and speed < 3.2
	if swim:
		f.human.play(Human.A_SWIM if speed > 0.0 else Human.A_CLIMB, 0.25)
	elif speed > 0.0:
		f.human.gait(Human.A_CROUCH_WALK if low else (Human.A_JOG if speed > 3.0 else Human.A_WALK), speed)
	else:
		f.human.play(Human.A_CROUCH_IDLE if low else Human.A_IDLE, 0.25)


## Có người đứng ngay trên lối đi: lách sang bên trống, không húc thẳng vào rồi kẹt ở đó. Chỗ mình tới đã có người đứng thì
## dừng cạnh họ (trả lại pos).
func _pass_by(pos: Vector3, next: Vector3, goal: Vector3, others: Array) -> Vector3:
	var mv := Vector2(next.x - pos.x, next.z - pos.z)
	var left := Vector2(goal.x - pos.x, goal.z - pos.z).length()
	if mv.length() < 0.0001:
		return next
	var dir := mv.normalized()
	for q: Vector3 in others:
		var rel := Vector2(q.x - pos.x, q.z - pos.z)
		var ahead := rel.dot(dir)
		var lat := dir.cross(rel)
		if ahead <= 0.0 or ahead > minf(1.25, left + 0.4) or absf(lat) > 0.62 or absf(q.y - pos.y) > 1.2:
			continue
		if left < 1.3 and Vector2(q.x - goal.x, q.z - goal.z).length() < 0.6:
			return pos
		mv = mv.rotated(-1.15 if lat >= 0.0 else 1.15)
		return Vector3(pos.x + mv.x, next.y, pos.z + mv.y)
	return next


## Tốc độ đi tới một chỗ: tới nơi thì đứng, gần thì chậm lại.
func _pace(pos: Vector3, goal: Vector3, top: float) -> float:
	var d := Vector2(goal.x - pos.x, goal.z - pos.z).length()
	return 0.0 if d < 0.35 else clampf(d * 2.0, 1.2, top)


## Quãng đường trên vệt chân ở chỗ gần p nhất.
func _trail_near(p: Vector3) -> float:
	var near := 0
	for k in _trail.size():
		if p.distance_squared_to(_trail[k]) < p.distance_squared_to(_trail[near]):
			near = k
	return float(_dist[near])


## Đi theo vệt chân tới quãng `want`; back = được đi lùi về đầu vệt. Trả {goal, speed}.
func _on_trail(f: Fighter, want: float, delta: float, back: bool) -> Dictionary:
	var pos := f.position
	var goal := pos
	var speed := 0.0
	want = clampf(want, 0.0, float(_dist[-1])) if back else want
	if not f.has_meta("trail_s"):
		# Mới lên bờ, hay vừa đánh xong: đi thẳng về chỗ gần nhất trên vệt (né vật).
		var near := 0
		for k in _trail.size():
			if pos.distance_squared_to(_trail[k]) < pos.distance_squared_to(_trail[near]):
				near = k
		goal = _trail[near]
		if Vector2(goal.x - pos.x, goal.z - pos.z).length() < 0.5:
			f.set_meta("trail_s", _dist[near])
		elif back or float(_dist[-1]) - 1.3 > float(_dist[near]) or pos.distance_to(world.character.global_position) > 2.5:
			speed = RUN * 0.7
	if f.has_meta("trail_s"):
		var at: float = f.get_meta("trail_s")
		if want > at + 0.05 or (back and want < at - 0.05):
			speed = clampf(absf(want - at) * 2.5, 1.2, RUN)
			at = move_toward(at, want, speed * delta)
			f.set_meta("trail_s", at)
			goal = _point_at(maxf(at, 0.0))
	return {"goal": goal, "speed": speed}


# ---------- Cảnh chèo ----------

func _ensure_ui() -> void:
	if _ui != null:
		return
	_ui = CanvasLayer.new()
	_ui.layer = 20
	add_child(_ui)


func _start_row(kind: String, from: Vector3, dir: Vector3, used: int, looks: Array, opt: Dictionary, after: Callable) -> void:
	state = kind
	_t = 0.0
	_after = after
	for a: StringName in InputMap.get_actions():
		Input.action_release(a)
	Engine.time_scale = world.test_speed
	_sfx_mode = Sfx.process_mode
	Sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_old_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 55.0
	_cam.far = 20000.0
	add_child(_cam)
	_stage = Node3D.new()
	add_child(_stage)
	_ensure_ui()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade)
	world.hud.visible = false
	var sc: Vector3 = Game.boats(_ship.spec).scale
	var seats := int(Game.boats(_ship.spec).seats)
	var right := dir.cross(Vector3.UP)
	var people: Array = [Wardrobe.look()]
	people.append_array(looks)
	_rows = []
	var run := 18.0
	var taken := 0
	for b in used:
		var start := from + right * (b * ROW_APART * sc.x)
		var end := start + dir * run
		if kind == "row_in":
			# Cảnh dừng lúc xuồng vừa chạm bãi; sau đó anh em kéo lên cát (chỗ đậu thật).
			end = (opt.shore as Vector3) - dir * (4.05 * sc.z - 0.9) + right * (b * ROW_APART * sc.x)
			start = end - dir * run
		var aboard := mini(seats, ceili((people.size() - taken) / float(used - b)))
		_rows.append(_crewed_boat(sc, people.slice(taken, taken + aboard), b == 0, start, end, dir))
		taken += aboard
	_row_step(0.0)
	_cam.current = true


## Một chiếc xuồng đầy người: hai người chèo ở hai ván giữa, còn lại ngồi ván mũi và ván lái (người chơi ngồi
## mũi). Đi một mình thì người chơi tự chèo.
func _crewed_boat(sc: Vector3, people: Array, lead: bool, from: Vector3, to: Vector3, dir: Vector3) -> Dictionary:
	var root := _boat_node(sc)
	_stage.add_child(root)
	root.rotation.y = atan2(-dir.x, -dir.z)
	var sit_y := Whaleboat.SEAT_Y * sc.y - 0.46
	var alone := lead and people.size() == 1
	var rowers_n := 1 if alone else mini(2, people.size() - (1 if lead else 0))
	var sitting := people.size() - rowers_n
	# Ván mũi ngồi trước hai người, rồi ván lái hai người, người thứ năm chen vào ván mũi.
	var front := mini(sitting, 2) + (1 if sitting > 4 else 0)
	var seats: Array = []
	for row: Array in [[-1.7, front], [2.45, sitting - front]]:
		var n: int = row[1]
		for k in n:
			var fx := 0.0 if n == 1 else lerpf(-1.0, 1.0, k / float(n - 1)) * (0.42 if n == 2 else 0.62)
			seats.append(Vector2(fx, row[0]))
	var poses: Array = []
	var feet: Array = []
	var oars: Array = []
	var passenger := 0
	var rowers := 0
	for k in people.size():
		var h := Human.create(people[k], k)
		root.add_child(h)
		var legs := RowPose.new()
		legs.weight = 1.0
		feet.append([legs, h])
		var row := (alone or not (lead and k == 0)) and rowers < 2
		if row:
			var z: float = Whaleboat.ROW_Z[rowers]
			h.position = Vector3(0, sit_y, z * sc.z + 0.3)
			h.skeleton.add_child(legs)
			poses.append(legs)
			var zr := z + Whaleboat.LOCK_DZ
			for sx: float in [-1.0, 1.0]:
				var o := MeshInstance3D.new()
				o.mesh = Whaleboat.oar_mesh()
				o.scale = Vector3.ONE * sc.x
				o.position = Vector3(sx * (Whaleboat.half(zr) - 0.02) * sc.x, (Whaleboat.sheer(zr) + 0.12) * sc.y, zr * sc.z)
				root.add_child(o)
				oars.append({"node": o, "side": sx, "rower": rowers})
			rowers += 1
		else:
			var at: Vector2 = seats[mini(passenger, seats.size() - 1)]
			# Quay mặt về mũi, nhìn vào bờ: mông ở sau gốc người 0,3 m nên gốc đặt trước ván chừng đó.
			h.position = Vector3(at.x * Whaleboat.inner_half(at.y, Whaleboat.SEAT_Y) * sc.x, sit_y, at.y * sc.z - 0.3)
			h.rotation.y = PI
			passenger += 1
			legs.arms = false
			h.skeleton.add_child(legs)
		h.play(Human.A_SIT, 0.0)
		h.anim.seek(fmod(k * 0.37, 1.5))
	return {"node": root, "from": from, "to": to, "oars": oars, "poses": poses, "feet": feet, "sole": Whaleboat.FLOOR_Y * sc.y - sit_y, "scale": sc}


func _row_step(delta: float) -> void:
	_t += minf(delta, 0.1)
	Waves.time += delta
	var k := clampf(_t / ROW_T, 0.0, 1.0)
	var ease_k := 1.0 - pow(1.0 - k, 1.6) if state == "row_in" else pow(k, 1.4)
	for r: Dictionary in _rows:
		var node: Node3D = r.node
		var sc: Vector3 = r.scale
		var at: Vector3 = (r.from as Vector3).lerp(r.to, ease_k)
		at.y = maxf(Waves.height(at.x, at.z) + 0.10, float(world.terrain_height(at)) + 0.34 * sc.y)
		node.global_position = at
		var phase := _t * 3.3
		var moving := 1.0 if k < 0.93 else 0.0
		var sweep := -0.46 * cos(phase) * moving
		var dip := 0.11 + 0.15 * clampf(sin(phase) * 2.0, -0.2, 1.0) * moving
		var grips := [[Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO]]
		for o: Dictionary in r.oars:
			var sx: float = o.side
			var u := Vector3(sx * cos(sweep) * cos(dip), -sin(dip), sin(sweep) * cos(dip))
			var oar: Node3D = o.node
			oar.basis = Basis.looking_at(u, Vector3.UP, true).scaled_local(Vector3.ONE * sc.x)
			# Người chèo quay mặt về lái: tay trái ở mạn +X.
			grips[int(o.rower)][0 if sx > 0.0 else 1] = node.global_transform * (oar.position - u * (Whaleboat.OAR_IN - 0.02) * sc.x)
		for pair: Array in r.feet:
			(pair[0] as RowPose).sole = (pair[1] as Node3D).global_transform * Vector3(0, float(r.sole), 0)
		for i in (r.poses as Array).size():
			var pose: RowPose = r.poses[i]
			pose.hand_l = grips[i][0]
			pose.hand_r = grips[i][1]
			pose.lean = 0.12 - sin(sweep) * 0.75 * moving
		if int(phase / TAU) != int((phase - delta * 3.3) / TAU) and moving > 0.0:
			Sfx.play("oar", at, -5.0)
	var lead: Node3D = _rows[0].node
	var fwd := -lead.global_basis.z
	var right := lead.global_basis.x
	var cam := lead.global_position - fwd * (7.5 - 1.5 * k) + right * (4.2 - 1.2 * k) + Vector3(0, 2.9, 0)
	var aim := lead.global_position
	if _rows.size() > 1:
		# Hai xuồng: nhắm giữa hai chiếc, lùi và nâng lên cho cả hai lọt khung.
		aim = aim.lerp((_rows[1].node as Node3D).global_position, 0.5)
		cam = aim - fwd * (13.0 - 2.0 * k) + right * (3.0 - k) + Vector3(0, 5.2, 0)
	_cam.global_position = cam
	_cam.look_at(aim + fwd * 3.0 + Vector3(0, 0.7, 0))
	world.ocean.follow(cam, [_ship])
	var ocean: Ocean = world.ocean
	var masks: Array = [Vector4.ZERO, Vector4.ZERO]
	for i in mini(_rows.size(), 2):
		var n: Node3D = _rows[i].node
		masks[i] = Vector4(n.global_position.x, n.global_position.z, n.rotation.y, 1.0)
	ocean.set_boat_mask(masks[0], Vector2(_rows[0].scale.x, _rows[0].scale.z) * 0.9, masks[1])   # hẹp hơn thân: không lộ đáy cát quanh mạn
	_fade.color.a = maxf(1.0 - _t / 0.5, clampf((_t - ROW_T + 0.45) / 0.45, 0.0, 1.0))
	if _t >= ROW_T:
		_finish()


func _finish() -> void:
	state = ""
	(world.ocean as Ocean).set_boat_mask(Vector4.ZERO)
	_rows = []
	if _stage != null:
		_stage.queue_free()
		_stage = null
	if _fade != null:
		_fade.queue_free()
		_fade = null
	if is_instance_valid(_old_cam):
		_old_cam.current = true
	_cam.queue_free()
	_cam = null
	get_tree().paused = false
	Sfx.process_mode = _sfx_mode
	world.hud.visible = true
	var cb := _after
	_after = Callable()
	if cb.is_valid():
		cb.call()
