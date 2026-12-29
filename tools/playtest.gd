extends Node
## R2: robot chơi thử DÀI theo lộ trình trên thế giới 0.31+ (khác tools/soak.gd là việc ngẫu nhiên, ngắn):
## lên bờ bằng chân, mua tàu / buôn / sửa ở xưởng, cốt truyện (nói chuyện, leo tháp do thám, đọc bia), ra khơi
## theo hải đồ (người giữ lái), đánh tàu, áp mạn, đi bộ trên đường đất lục địa giữa các thị trấn, công trình cổ
## (câu đố Vòng Đá Ba Gió), hợp đồng quán, trùm huyền thoại, săn, lặn, ngủ, giông đêm, lưu + nạp lại cả cảnh.
## Song song có "giám sát" soát bất biến mỗi giây (người xuyên đất / lơ lửng / kẹt nước, tàu trên đất / kẹt,
## tiền hàng âm, số node tăng đều, lỗi script) — bất thường in "PT BAD ...", cuối cùng "PT DONE ...".
## Chạy (không lưu):
##   GM_NOSAVE=1 GM_SCENE=playtest tools/run.sh 3000 build/work/pt.log --headless --path . --fixed-fps 30
## Thử lưu / nạp thật: bỏ GM_NOSAVE, đặt HOME=<thư mục tạm trong build/work> (không đụng save thật).
## GM_PT_LEGS=start,fight,... chỉ chạy các chặng đó (theo thứ tự trong LEGS).

const LEGS := ["start", "sail_out", "fight", "board", "scout", "act2", "to_kim_sa", "kim_sa", "road_salt", "reload",
	"to_vong_hai", "road_pottery", "tower_ruin", "to_lam_hai", "road_tea", "stone_circle", "legend", "hunt_dive", "sleep_end"]

var w: Node
var bad := {}                   # nội dung -> số lần
var notes: Array = []
var leg := ""
var t_game := 0.0               # giây thời gian game đã qua (giám sát đếm)
var allow_swim := false         # chặng đang cố ý bơi
var walk_fail := 0
var samples: Array = []         # [t, nodes, orphans, fps]
var leg_log: Array = []
var _mon := true
var _switching := false
var _air_t := 0.0
var _swim_t := 0.0
var _stuck_t := 0.0
var _land_t := 0.0
var _err: Object = null
var _encounters := 0
var _ml_ms := 0


class ErrCatcher extends Logger:
	var n := 0
	var warn := 0
	var first: Array = []
	var mx := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		mx.lock()
		if error_type == ERROR_TYPE_WARNING:
			warn += 1
		else:
			n += 1
			if first.size() < 30:
				first.append("%s:%d %s() %s %s" % [file, line, function, code, rationale])
		mx.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


# ================= Khung =================

func run(world: Node) -> void:
	w = world
	_err = ErrCatcher.new()
	OS.add_logger(_err)
	Game.toast.connect(func(t: String) -> void: print("PT toast [", leg, " t=", int(t_game), "] ", t))  # no-tr
	print("PT start ver=", ProjectSettings.get_setting("application/config/version"), " nosave=", OS.get_environment("GM_NOSAVE") != "", " user=", OS.get_user_data_dir())  # no-tr
	_monitor()
	if OS.get_environment("GM_PT_PROBE") != "":
		leg = "probe"
		await _probe(OS.get_environment("GM_PT_PROBE"))
	if OS.get_environment("GM_PT_NPCS") != "":
		leg = "npcs"
		await _npc_check()
	var only := OS.get_environment("GM_PT_LEGS")
	for l: String in LEGS:
		if only != "" and not (only.split(",") as Array).has(l):
			continue
		leg = l
		var t0 := t_game
		var ms0 := Time.get_ticks_msec()
		var bad0 := _bad_total()
		print("PT leg ", l, " begin t=", int(t_game), " gold=", Game.gold, " ship=", Game.current, " story=", Game.quests.get("story", "-"))  # no-tr
		_reset_state()
		await call("_leg_" + l)
		_release_all()
		w.test_speed = 1.0
		allow_swim = false
		var line := "%s game=%ds real=%ds bad+%d" % [l, int(t_game - t0), (Time.get_ticks_msec() - ms0) / 1000, _bad_total() - bad0]
		leg_log.append(line)
		print("PT leg ", line)  # no-tr
		if OS.get_environment("GM_DEM") != "":
			(load("res://tools/dem_node.gd") as Script).call("mark", w, l)
	_mon = false
	_report()
	OS.remove_logger(_err)
	_err = null
	Engine.remove_meta("playtest_bot")
	get_tree().quit()


## Cảnh mới (sau khi nạp lại) báo về.
func attach(world: Node) -> void:
	w = world


func _bad_total() -> int:
	var n := 0
	for k: String in bad:
		n += int(bad[k])
	return n


func flag(msg: String) -> void:
	if not bad.has(msg):
		print("PT BAD [", leg, " t=", int(t_game), "] ", msg)  # no-tr
	bad[msg] = int(bad.get(msg, 0)) + 1


func note(msg: String) -> void:
	notes.append("[%s] %s" % [leg, msg])
	print("PT note [", leg, "] ", msg)  # no-tr


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _release_all() -> void:
	for a: String in ["move_fwd", "move_back", "move_left", "move_right", "jump", "sprint", "crouch", "aim", "block", "spy"]:
		Input.action_release(a)


func _reset_state() -> void:
	if not is_instance_valid(w):
		return
	w.hud.close_modal()
	if w._dead:
		return


func _isl(id: String) -> Island:
	for isl: Island in w.islands:
		if str(isl.def["id"]) == id:
			return isl
	return null


func _ok_ship() -> bool:
	var s: Variant = w.player_ship
	return is_instance_valid(s) and not (s as Ship).sinking and not w._dead


func _close_dialogue() -> void:
	var g := 0
	while w.hud.modal == "dialogue" and g < 30:
		w.hud.advance_dialogue()
		g += 1
		await get_tree().process_frame


func _vstr(v: Vector3) -> String:
	return "(%d,%d,%d)" % [int(v.x), int(v.y), int(v.z)]


## Chờ hồi sinh nếu đang chết (tối đa 15 giây).
func _await_alive() -> void:
	var t := 0.0
	while w._dead and t < 15.0:
		await _wait(0.5)
		t += 0.5
	if w._dead:
		flag("chết hơn 15 giây không hồi sinh")


# ================= Giám sát =================

func _monitor() -> void:
	var real0 := Time.get_ticks_msec()
	var tick := 0
	while _mon:
		await get_tree().create_timer(1.0).timeout
		t_game += 1.0
		tick += 1
		if _switching or not is_instance_valid(w) or not w.is_inside_tree():
			continue
		_check()
		if tick % 10 == 0:
			var nodes := get_tree().get_node_count()
			var orph := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
			samples.append([t_game, nodes, orph, Engine.get_frames_per_second(), leg])
		if tick % 30 == 0:
			var now := Time.get_ticks_msec()
			var p: Vector3 = w.focus_position()
			print("PT mon t=", int(t_game), " leg=", leg, " nodes=", get_tree().get_node_count(), " orphans=", int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
				" fps=", Engine.get_frames_per_second(), " real_s/30=", snappedf((now - real0) / 1000.0, 0.1), " mode=", w.mode, " lvl=", w.character.level,
				" at=", _vstr(p), " gold=", Game.gold, " enemies=", w.enemies.size(), " combatants=", w.combatants.size(), " errs=", (_err as ErrCatcher).n)  # no-tr
			real0 = now


var _was_dead := false
var _last_hp := 100.0
var _last_hurt := ""
var _hurts: Array[String] = []


func _check() -> void:
	var chd: PlayerCharacter = w.character
	if chd.hp < _last_hp - 0.5:
		_hurts.append("t=%d hp %d->%d lvl=%s at %s gần nhất: %s" % [int(t_game), int(_last_hp), int(chd.hp), chd.level, _vstr(chd.global_position), _nearest_foe()])
		if _hurts.size() > 6:
			_hurts.pop_front()
		_last_hurt = " | ".join(_hurts)
	_last_hp = chd.hp
	if w._dead and not _was_dead:
		var info := "kind=%s mode=%d lvl=%s at %s last_hurt=[%s]" % [w._dead_kind, w.mode, chd.level, _vstr(chd.global_position), _last_hurt]
		print("PT died [", leg, "] ", info)  # no-tr
		if w._dead_kind != "ship" and not leg in ["fight", "board", "legend"]:
			flag("gục trên bộ ngoài trận đánh (%s): %s" % [leg, _last_hurt])
		_hurts.clear()
	_was_dead = w._dead
	if Game.gold < 0:
		flag("vàng âm: %d" % Game.gold)
	for k: Variant in Game.res:
		if int(Game.res[k]) < 0:
			flag("hàng âm: %s=%d" % [str(k), int(Game.res[k])])
	if Economy.cargo() > Economy.capacity() + 5:
		flag("kho hàng vượt sức chứa %d/%d" % [Economy.cargo(), Economy.capacity()])
	if Game.morale < 0.0 or Game.morale > 100.0:
		flag("nhuệ khí ngoài 0..100")
	var s: Variant = w.player_ship
	if is_instance_valid(s) and not (s as Ship).sinking and not w._dead:
		var sh: Ship = s
		var sp := sh.global_position
		if not sp.is_finite():
			flag("vị trí tàu không phải số")
		else:
			var th: float = w.terrain_height(sp)
			if th > 0.5:
				flag("tàu nằm trên đất (đáy %.1f m) ở %s" % [th, _vstr(sp)])
			if absf(sp.y) > 1.0:
				flag("tàu rời mặt nước y=%.1f" % sp.y)
			if sh.sail_level > 0 and not sh.anchored and absf(sh.speed) < 0.3 and w._boarding.is_empty() and not sh.boarded:
				_stuck_t += 1.0
				if _stuck_t == 25.0:
					flag("tàu căng buồm mà đứng yên 25 giây ở %s (đáy %.1f)" % [_vstr(sp), th])
			else:
				_stuck_t = 0.0
	var ch: PlayerCharacter = w.character
	if w.mode == 1 and ch.active and not w._dead and ch.ship == null:
		var p := ch.global_position
		if not p.is_finite():
			flag("vị trí người không phải số")
			return
		var gnd: float = w.terrain_height(p)
		if ch.level == "land":
			_land_t += 1.0
			_air_t = 0.0 if ch.is_on_floor() else _air_t + 1.0
			if _air_t == 6.0:
				flag("người lơ lửng / rơi hơn 6 giây (y %.1f, đất %.1f) ở %s" % [p.y, gnd, _vstr(p)])
			if p.y < gnd - 3.0:
				var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 80, 0), 1)
				if w.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
					flag("người rơi xuyên đất (y %.1f, đất %.1f) ở %s" % [p.y, gnd, _vstr(p)])
			if p.y > maxf(gnd, 0.0) + 60.0:
				flag("người bay lên trời (y %.1f, đất %.1f)" % [p.y, gnd])
		else:
			_air_t = 0.0
		if ch.level == "swim":
			_swim_t += 1.0
			if _swim_t == 90.0 and not allow_swim:
				flag("kẹt dưới nước hơn 90 giây ở %s" % _vstr(p))
			if p.y < gnd - 2.0:
				flag("lặn xuyên đáy biển (y %.1f, đáy %.1f) ở %s" % [p.y, gnd, _vstr(p)])
		else:
			_swim_t = 0.0
		if p.y < -80.0:
			flag("người rơi xuống dưới đáy thế giới ở %s" % _vstr(p))
	if w.combatants.size() > 600:
		flag("danh sách người đánh nhau phình to: %d" % w.combatants.size())
	if Engine.time_scale < 0.5 and w.hud.modal == "":
		flag("thời gian đứng mà không có bảng nào mở")


## Va chạm của nhân vật khung vừa rồi: thân, pháp tuyến, hình (kiểu, cỡ, toạ độ) — để tìm cái gì chặn đường.
func _cols(ch: PlayerCharacter) -> Array:
	var cols: Array = []
	for k in ch.get_slide_collision_count():
		var c := ch.get_slide_collision(k)
		var info := ""
		var body: Variant = c.get_collider()
		if body is CollisionObject3D:
			var co: CollisionObject3D = body
			var sidx := c.get_collider_shape_index()
			var brid := c.get_collider_rid()
			var srid := PhysicsServer3D.body_get_shape(brid, sidx)
			var xf: Transform3D = PhysicsServer3D.body_get_state(brid, PhysicsServer3D.BODY_STATE_TRANSFORM) * PhysicsServer3D.body_get_shape_transform(brid, sidx)
			var stype := PhysicsServer3D.shape_get_type(srid)
			info += " idx=%d type=%d data=%s at %s yaw=%d" % [sidx, stype, PhysicsServer3D.shape_get_data(srid) if stype in [PhysicsServer3D.SHAPE_BOX, PhysicsServer3D.SHAPE_CYLINDER, PhysicsServer3D.SHAPE_SPHERE] else "-", xf.origin.snapped(Vector3.ONE * 0.01), int(rad_to_deg(xf.basis.get_euler().y))]
			if body is Node3D and (body as Node).get_parent() is Island:
				var il: Island = (body as Node).get_parent()
				info += " local=%s" % (xf.origin - il.position).snapped(Vector3.ONE * 0.1) + " co=%s" % co
		cols.append("%s n=%s [%s]" % [c.get_collider(), c.get_normal().snapped(Vector3.ONE * 0.01), info])
	return cols


## Mặt đất vật lý (tia từ trên xuống) so với terrain_height, và nhân vật có đang lún trong vật đặc không.
func _ground_probe(ch: PlayerCharacter) -> String:
	var p := ch.global_position
	var ss := ch.get_world_3d().direct_space_state
	var out := "th=%.2f" % w.terrain_height(p)
	for off: Vector2 in [Vector2.ZERO, Vector2(0.3, 0), Vector2(-0.3, 0), Vector2(0, 0.3), Vector2(0, -0.3)]:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(off.x, 40, off.y), p + Vector3(off.x, -40, off.y), 1)
		q.exclude = [ch.get_rid()]
		var h := ss.intersect_ray(q)
		out += " ray%s=%s" % [off, "-" if h.is_empty() else "%.2f n=%s" % [(h.position as Vector3).y, (h.normal as Vector3).snapped(Vector3.ONE * 0.01)]]
	for c in ch.get_children():
		if c is CollisionShape3D:
			var cs: CollisionShape3D = c
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = cs.shape
			sq.transform = cs.global_transform
			sq.collision_mask = 1
			sq.exclude = [ch.get_rid()]
			out += " shape=%s at y=%.2f overlaps=%d" % [cs.shape, cs.global_position.y, ss.intersect_shape(sq, 8).size()]
			var rest := ss.get_rest_info(sq)
			if not rest.is_empty():
				out += " rest_n=%s pt=%s" % [(rest.normal as Vector3).snapped(Vector3.ONE * 0.01), (rest.point as Vector3).snapped(Vector3.ONE * 0.01)]
	var mt := ch.test_move(ch.global_transform, Vector3(0, 0.5, 0))
	out += " test_up=%s floor_snap=%.2f max_slides=%d safe=%.3f" % [mt, ch.floor_snap_length, ch.max_slides, ch.safe_margin]
	return out


func _char_state(ch: PlayerCharacter) -> String:
	return "phys=%s paused=%s mask=%d layer=%d lvl=%s ship=%s fwd=%s ax=%.2f,%.2f vel=%s alive=%s active=%s atk=%.2f act=%.2f crouch=%s roll=%s aim=%s block=%s hop=%.2f blocked=%s modal=%s cam_yaw=%.2f floor=%s" % [
		ch.is_physics_processing(), get_tree().paused, ch.collision_mask, ch.collision_layer, ch.level, ch.ship, Input.is_action_pressed("move_fwd"), Input.get_axis("move_left", "move_right"), Input.get_axis("move_back", "move_fwd"),
		ch.velocity.snapped(Vector3.ONE * 0.01), ch.alive, ch.active, ch._atk_t, ch._act_t, ch.crouching, ch.rolling, ch.aiming,
		ch.blocking, ch._hop_t, w.ui_blocked(), w.hud.modal, ch.cam_yaw, ch.is_on_floor()]


func _nearest_foe() -> String:
	var best: Node3D = null
	var bd := 1e9
	for c: Variant in w.foes_of(w.character):
		if is_instance_valid(c):
			var d := (c as Node3D).global_position.distance_to(w.character.global_position)
			if d < bd:
				bd = d
				best = c
	if best == null:
		return "-"
	return "%s(%s) %.1fm" % [best.name, str(best.get("kind")) if best.get("kind") != null else best.get_class(), bd]


func _foes_near(r: float) -> int:
	var n := 0
	for c: Variant in w.foes_of(w.character):
		if is_instance_valid(c) and (c as Node3D).global_position.distance_to(w.character.global_position) < r:
			n += 1
	return n


func _report() -> void:
	print("PT ===== KẾT QUẢ =====")  # no-tr
	for l: String in leg_log:
		print("PT leg ", l)  # no-tr
	for n: String in notes:
		print("PT note ", n)  # no-tr
	# Số node theo thời gian: hồi quy tuyến tính trên nửa sau (bỏ đoạn dựng ban đầu). Tăng đều = nghi rò rỉ.
	var pts: Array = samples.slice(samples.size() / 3)
	if pts.size() >= 6:
		var sx := 0.0
		var sy := 0.0
		var sxx := 0.0
		var sxy := 0.0
		var so := 0.0
		for sm: Array in pts:
			var x := float(sm[0])
			var y := float(sm[1])
			sx += x
			sy += y
			sxx += x * x
			sxy += x * y
		var nn := float(pts.size())
		var slope := (nn * sxy - sx * sy) / maxf(nn * sxx - sx * sx, 1e-6)
		var o0 := int(pts[0][2])
		var o1 := int(pts[pts.size() - 1][2])
		so = float(o1 - o0)
		print("PT nodes first=", samples[0][1], " min=", _min_col(1), " max=", _min_col(1, true), " last=", samples[samples.size() - 1][1],
			" slope=", snappedf(slope * 60.0, 0.1), "/phút  orphans ", o0, "->", o1)  # no-tr
		# Số node đổi theo chỗ đứng (ô lục địa, thành phố gần) nên chỉ xét khi chạy đủ dài (cả bộ chặng ~40 phút game).
		if slope * 60.0 > 40.0 and float(pts[pts.size() - 1][0]) - float(pts[0][0]) > 1500.0:
			flag("số node tăng đều %.0f/phút (nghi rò rỉ)" % (slope * 60.0))
		if so > 200.0:
			flag("node mồ côi tăng %d" % int(so))
		var fps_line := ""
		for sm2: Array in samples:
			fps_line += "%d:%s/%d " % [int(sm2[0]), str(sm2[4]).left(6), int(sm2[3])]
		print("PT fps ", fps_line)  # no-tr
	var ec: ErrCatcher = _err
	for e: String in ec.first:
		print("PT ERR ", e)  # no-tr
	for msg: String in bad:
		print("PT BAD x", bad[msg], " ", msg)  # no-tr
	print("PT DONE t=", int(t_game), "s bad_kinds=", bad.size(), " errors=", ec.n, " warnings=", ec.warn, " walk_fail=", walk_fail, " encounters=", _encounters)  # no-tr


func _min_col(i: int, mx := false) -> int:
	var best: int = samples[0][i]
	for sm: Array in samples:
		best = maxi(best, int(sm[i])) if mx else mini(best, int(sm[i]))
	return best


# ================= Đi bộ =================

## Đi bộ (bấm phím thật, lái bằng hướng camera) tới target. Kẹt thì né sang bên / nhảy; quá giờ thì đặt người tới
## nơi (ghi walk_fail, không tính là lỗi game). Trả true nếu tự đi tới.
func walk_to(target: Vector3, max_t := 60.0, run := false, arrive := 2.2, label := "") -> bool:
	var ch: PlayerCharacter = w.character
	var t := 0.0
	var chk_p := ch.global_position
	var chk_t := 0.0
	var detour := 0.0
	var detour_t := 0.0
	var side := 1.0
	var stuck_n := 0
	var ok := false
	var wall_t := 0.0
	Input.action_press("move_fwd")
	if run:
		Input.action_press("sprint")
	while t < max_t:
		if w._dead or w.mode != 1 or not ch.active or w.hud.modal != "":
			if w.hud.modal != "" and w.hud.modal != "dialogue":
				w.hud.close_modal()
			elif w.hud.modal == "dialogue":
				await _close_dialogue()
			else:
				break
		var p := ch.global_position
		var d := Vector2(target.x - p.x, target.z - p.z)
		if d.length() < arrive:
			ok = true
			break
		ch.cam_yaw = atan2(-d.x, -d.y) + (detour if detour_t > 0.0 else 0.0)
		# Chạy (Shift) đâm vào tường là leo tường. Leo quá 4 giây mà chưa qua: ghi lại rồi leo xuống, đi vòng.
		wall_t = wall_t + 0.1 if ch.level == "wall" else 0.0
		if wall_t > 4.0:
			var gw: float = w.terrain_height(p)
			note("bám tường %ds ở %s (cao hơn đất %.1f m) khi đi tới %s -> leo xuống" % [int(wall_t), _vstr(p), p.y - gw, label])
			Input.action_release("move_fwd")
			Input.action_release("sprint")
			Input.action_press("move_back")
			var tb := 0.0
			while ch.level == "wall" and tb < 15.0:
				await _wait(0.2)
				tb += 0.2
			Input.action_release("move_back")
			if ch.level == "wall":
				flag("giữ S 15 giây vẫn không leo xuống được tường ở %s" % _vstr(ch.global_position))
				ch.place(Vector3(p.x, gw + 0.6, p.z) + Vector3(cos(ch.cam_yaw), 0, -sin(ch.cam_yaw)) * 2.0, ch.cam_yaw)
			wall_t = 0.0
			run = false
			detour = side * 1.4
			detour_t = 3.0
			Input.action_press("move_fwd")
		await _wait(0.1)
		t += 0.1
		detour_t -= 0.1
		chk_t += 0.1
		if chk_t >= 1.0:
			var p2 := ch.global_position
			if Vector2(p2.x - chk_p.x, p2.z - chk_p.z).length() < 0.6 and ch.level in ["land", "swim"]:
				stuck_n += 1
				if stuck_n % 25 == 0:
					print("PT stuck ", label, " n=", stuck_n, " at ", _vstr(p2), " y=", snappedf(p2.y, 0.1), " goal=", _vstr(target), " st=", _char_state(ch), " ground=", _ground_probe(ch), " cols=", _cols(ch).slice(0, 2))  # no-tr
				if stuck_n % 3 == 0:
					side = -side
				# Kẹt lâu (vd. giữa các luống nho): né rộng dần và lâu hơn.
				var k := mini(stuck_n / 6, 3)
				detour = side * [1.25, 1.6, 2.1, 2.6][k]
				detour_t = [1.6, 2.5, 3.5, 4.5][k]
				if stuck_n % 2 == 0:
					Input.action_press("jump")
					await _wait(0.15)
					Input.action_release("jump")
			chk_p = p2
			chk_t = 0.0
	Input.action_release("move_fwd")
	Input.action_release("sprint")
	if not ok and not w._dead and w.mode == 1:
		walk_fail += 1
		note("không tự đi tới %s sau %ds (còn %dm, kẹt %d lần, lvl=%s) -> đặt người tới" % [label, int(t), int(Vector2(target.x - ch.global_position.x, target.z - ch.global_position.z).length()), stuck_n, ch.level])
		ch.place(target + Vector3(0, 0.6, 0), ch.cam_yaw)
		await _wait(0.5)
	return ok


## Theo một đường đất lục địa (PackedVector2Array) từ điểm i0 tới i1. Báo quãng đi được và chỗ kẹt.
func follow_road(pts: PackedVector2Array, forward: bool, label: String) -> void:
	var ml: Mainland = w.mainland
	var n := pts.size()
	var idx: Array = range(n) if forward else range(n - 1, -1, -1)
	var ch: PlayerCharacter = w.character
	var start := ch.global_position
	var walked := 0.0
	var prev := start
	var fails0 := walk_fail
	var max_off := 0.0
	var k := 0
	var t0 := t_game
	while k < idx.size():
		# Nhắm điểm cách ~12 m phía trước trên đường cho đỡ khựng ở mỗi đốt.
		var j: int = idx[k]
		var q: Vector2 = pts[j]
		var tgt := Vector3(q.x, ml.height(q.x, q.y), q.y)
		var ok := await walk_to(tgt, 60.0 if k == 0 else 40.0, k > 0, 4.0, "%s điểm %d/%d" % [label, k, n])
		if not ok:
			note("đường %s: kẹt ở điểm %d/%d %s" % [label, k, n, _vstr(tgt)])
		var cp := ch.global_position
		walked += Vector2(cp.x - prev.x, cp.z - prev.z).length()
		prev = cp
		max_off = maxf(max_off, ml.road_at(cp.x, cp.z).x)
		if w._dead or w.mode != 1:
			note("đường %s: dừng giữa chừng (chết / rời chế độ đi bộ)" % label)
			break
		var adv := 1
		while k + adv < idx.size() - 1 and (pts[idx[k + adv]] as Vector2).distance_to(Vector2(cp.x, cp.z)) < 12.0:
			adv += 1
		k += adv
	print("PT road ", label, " points=", n, " walked=", int(walked), "m in ", int(t_game - t0), "s, walk_fail+", walk_fail - fails0, " max_off_road=", snappedf(max_off, 0.1))  # no-tr


## Đường đất nối hai nơi (id). Trả [PackedVector2Array, forward].
## Đi theo đường đất ra khỏi làng (cách tâm > 115 m), chọn đường mà điểm ra gần đích nhất.
func _exit_by_road(town: String, goal: Vector3) -> void:
	var ml: Mainland = w.mainland
	var isl := _isl(town)
	var c := Vector2(isl.position.x, isl.position.z)
	var best: Array = []
	var best_d := 1e9
	for i in ml.roads.size():
		var ends: Array = ml.road_ends[i]
		if not town in ends:
			continue
		var pts: PackedVector2Array = ml.roads[i]
		var seq: Array = []
		var idx: Array = range(pts.size()) if str(ends[0]) == town else range(pts.size() - 1, -1, -1)
		for j: int in idx:
			seq.append(pts[j])
			if pts[j].distance_to(c) > 115.0:
				break
		var last: Vector2 = seq[seq.size() - 1]
		var d := last.distance_to(Vector2(goal.x, goal.z))
		if d < best_d:
			best_d = d
			best = seq
	if best.is_empty():
		return
	var ch: PlayerCharacter = w.character
	for q: Vector2 in best:
		if q.distance_to(c) < Vector2(ch.global_position.x, ch.global_position.z).distance_to(c) - 5.0:
			continue
		await walk_to(Vector3(q.x, ml.height(q.x, q.y), q.y), 40.0, false, 4.0, "ra khỏi %s theo đường" % town)


func _road(a: String, b: String) -> Array:
	var ml: Mainland = w.mainland
	for i in ml.roads.size():
		var ends: Array = ml.road_ends[i]
		if str(ends[0]) == a and str(ends[1]) == b:
			return [ml.roads[i], true]
		if str(ends[0]) == b and str(ends[1]) == a:
			return [ml.roads[i], false]
	return []


## Điểm giữa thị trấn để đi bộ.
func _center(isl: Island) -> Vector3:
	var c: Vector2 = isl.walk_center if not isl.walk_pts.is_empty() else isl.town_center
	return isl.surface_point(c.x, c.y)


func _npc(isl: Island, role := "", display := "") -> Node3D:
	for n: Node3D in isl.npcs:
		if not is_instance_valid(n):
			continue
		if display != "" and str(n.get("display_name")) == display:
			return n
		if role != "" and str(n.get("role")) == role:
			return n
	return null


## Đi tới người rồi bấm F (thật: qua _foot_opt của world). Trả true nếu nói chuyện được.
func talk_to(n: Node3D, label: String) -> bool:
	if n == null:
		note("không có người %s" % label)
		return false
	if w.halls.inn.keeps(n):
		# Chủ quán đứng trong quán (AN4): đi tới trước cửa rồi vào tới quầy.
		var isl := n.get_parent() as Island
		var fr: Transform3D = w.halls.inn.frame_of(isl, w.halls.inn.inn_of(isl))
		await walk_to(fr * Vector3(1.0, 0, 7.5), 50.0, false, 1.0, label)
		await walk_to(fr * Vector3(1.0, 0, 2.6), 15.0, false, 0.5, label)
		await walk_to(fr * TavernKit.ORDER, 15.0, false, 0.6, label)
	else:
		await walk_to(n.global_position, 50.0, false, 1.8, label)
	# Người đi lại (dân, lái buôn): bám theo tới khi có lời nhắc nói chuyện.
	var t := 0.0
	var best_d := INF
	var stall := 0.0
	var detour := 0.0          # S4: vướng vật (đống muối, quầy) thì đi chéo sang một bên một lúc rồi nhắm lại
	var side := 1.0
	while t < 16.0:
		var fo: Dictionary = w._foot_opt
		if str(fo.get("type", "")) == "npc" and fo.get("npc") == n:
			break
		var d: Vector3 = n.global_position - w.character.global_position
		var dl := Vector2(d.x, d.z).length()
		if dl < best_d - 0.3:
			best_d = dl
			stall = 0.0
		else:
			stall += 0.2
		if stall > 1.0 and detour <= 0.0:
			detour = 1.2
			side = -side
			stall = 0.0
			best_d = dl
		w.character.cam_yaw = atan2(-d.x, -d.z) + (side * 1.3 if detour > 0.0 else 0.0)
		detour -= 0.2
		if dl > 1.4:
			Input.action_press("move_fwd")
		await _wait(0.2)
		Input.action_release("move_fwd")
		t += 0.2
	var fo2: Dictionary = w._foot_opt
	if not (str(fo2.get("type", "")) == "npc" and fo2.get("npc") == n):
		var li: Variant = w._land_island
		var dd: Vector3 = n.global_position - w.character.global_position
		print("PT talk fail ", label, " npc=", n.get("display_name"), " at ", n.global_position, " me ", w.character.global_position, " dy=", snappedf(dd.y, 0.01), " in_list=", li != null and (li as Island).npcs.has(n), " parent=", n.get_parent().name, " cols=", _cols(w.character).slice(0, 2))  # no-tr
		flag("đứng cạnh %s (cách %.1f m) mà không có lời nhắc [F] nói chuyện (foot_opt=%s, land_island=%s, lvl=%s)" % [label, n.global_position.distance_to(w.character.global_position), str(fo2.get("type", "-")), str((li as Island).def["id"]) if li != null else "null", w.character.level])
		return false
	w._interact()
	await _wait(0.3)
	return true


# ================= Tàu =================

## Từ bánh lái tới đất liền: cập cảng (đứng gần cầu tàu) rồi xuống cầu tàu bằng thang mạn / nhảy.
func dock_and_go_ashore(isl: Island) -> bool:
	if not _ok_ship():
		await _await_alive()
	w._enter_sail()
	var s: Ship = w.player_ship
	# Vừa tới: buồm hạ, tàu còn trớn. Chờ chậm lại như người chơi.
	var tw := 0.0
	while absf(s.speed) > 4.5 and tw < 20.0 and _ok_ship():
		await _wait(0.5)
		tw += 0.5
	if s.global_position.distance_to(isl.mooring.origin) > 90.0 or absf(s.speed) > 5.0:
		note("tới %s chưa sát cảng (cách %dm, tốc %.1f) -> kéo tàu vào" % [isl.def["id"], int(s.global_position.distance_to(isl.mooring.origin)), s.speed])
		s.speed = 0.0
		s.global_transform = w.mooring_for(isl, s)
	await _wait(0.3)
	w._land_opt = w._compute_land_option()
	if str(w._land_opt.get("type", "")) != "port":
		flag("sát cảng %s mà không có lựa chọn cập bến (land_opt=%s)" % [isl.def["id"], str(w._land_opt.get("type", "-"))])
		w._land_opt = {"type": "port", "island": isl}
	w._interact()
	await _wait(0.6)
	return await step_off_ship(isl)


func step_off_ship(isl: Island) -> bool:
	var ch: PlayerCharacter = w.character
	if ch.ship == null:
		return true
	# Thang mạn: ra mạn, bấm F leo xuống.
	if not w._gangway.is_empty():
		var top: Vector3 = w._gangway.top
		ch.local = top - Vector3(signf(top.x) * 0.6, 0, 0)
		ch.position = ch.local
		await _wait(0.3)
		if str(w._foot_opt.get("type", "")) == "gang_down":
			w._interact()
			var t := 0.0
			while ch.ship != null and t < 15.0:
				Input.action_press("move_back")
				await _wait(0.2)
				t += 0.2
			Input.action_release("move_back")
		else:
			note("đứng đầu thang mạn mà không có [F] leo xuống (foot_opt=%s)" % str(w._foot_opt.get("type", "-")))
	if ch.ship != null:
		var side: float = signf(w.player_ship.to_local(isl.pier_end).x)
		await w._test_vault(side if side != 0.0 else 1.0)
		await _wait(1.5)
	if ch.ship != null or ch.level == "swim":
		note("không xuống được cầu tàu %s (ship=%s lvl=%s) -> đặt lên cầu tàu" % [isl.def["id"], ch.ship != null, ch.level])
		var out := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
		ch.place(isl.pier_end - out * 6.0 + Vector3(0, 1.0, 0), 0.0)
		await _wait(0.5)
		return false
	return true


## Từ trên bờ về lại bánh lái: đi ra đầu cầu tàu, leo thang / nhảy lên; không được thì gọi xuồng đón (menu, tốn vàng).
func back_to_ship(isl: Island) -> void:
	if w.mode == 0:
		return
	var ch: PlayerCharacter = w.character
	if isl != null and isl.has_port and is_instance_valid(w.player_ship) and w.player_ship.global_position.distance_to(isl.mooring.origin) < 40.0:
		var out := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
		var dest := isl.pier_end - out * 1.5
		if not w._gangway.is_empty():
			# Thang mạn đã thả: tới chân thang (không phải lúc nào cũng ngay giữa đầu cầu tàu).
			dest = w.player_ship.visual.to_global(w._gangway.foot) - out * 0.6
		await walk_to(dest, 60.0, false, 1.0, "đầu cầu tàu %s" % isl.def["id"])
		await _wait(0.3)
		var fo: String = str(w._foot_opt.get("type", ""))
		if fo == "gang_up":
			w._interact()
			var t := 0.0
			while ch.level == "climb" and t < 15.0:
				Input.action_press("move_fwd")
				await _wait(0.2)
				t += 0.2
			Input.action_release("move_fwd")
		else:
			# Nhảy về tàu: chạy về phía tàu + Space.
			var d: Vector3 = w.player_ship.global_position - ch.global_position
			ch.cam_yaw = atan2(-d.x, -d.z)
			Input.action_press("move_fwd")
			await _wait(0.2)
			Input.action_press("jump")
			await _wait(0.15)
			Input.action_release("jump")
			await _wait(1.5)
			Input.action_release("move_fwd")
		if ch.ship == w.player_ship:
			ch.local = ShipLayout.helm_pos(w.player_ship.prof) + Vector3(-0.7, 0, 0.2)
			ch.position = ch.local
			await _wait(0.4)
			if str(w._foot_opt.get("type", "")) == "helm":
				w._interact()
				await _wait(0.3)
				return
			note("về tới boong (fo lúc lên=%s) nhưng đứng cạnh bánh lái không có [F] cầm lái (foot_opt=%s, lvl=%s, local=%s, helm=%s, boarding=%s)" % [fo, str(w._foot_opt.get("type", "-")), ch.level, ch.local.snapped(Vector3.ONE * 0.01), ShipLayout.helm_pos(w.player_ship.prof), not w._boarding.is_empty()])
			w._enter_sail()
			return
		note("không tự về được tàu từ cầu tàu %s (fo=%s ship=%s lvl=%s) -> gọi xuồng đón" % [isl.def["id"], fo, ch.ship != null, ch.level])
	w.rescue_to_ship()
	await _wait(0.5)


## Đặt hải đồ tới at, giao cho người giữ lái, tua nhanh, chờ tới nơi. Gặp tàu địch thì dẹp (ghi lại) rồi đặt lại.
func sail_course(at: Vector3, label: String, speed := 3.0, max_t := 900.0, on_tick := Callable()) -> bool:
	if not _ok_ship():
		await _await_alive()
	w._enter_sail()
	var s: Ship = w.player_ship
	w.map_set_course(at, 20.0)
	if w.course_goal == null:
		flag("không có đường biển tới %s từ %s" % [label, _vstr(s.global_position)])
		return false
	var goal: Vector3 = w.course_goal
	if OS.get_environment("GM_PT_DEBUG") != "":
		var li: Island = w._land_island
		print("PT dbg course from ", s.global_position, " yaw=", rad_to_deg(s.rotation.y), " half_len=", s.half_len, " half_beam=", s.half_beam, " depart=", w._depart, " path=", w.course_path.slice(0, 3), " pier_end=", li.pier_end if li != null else null, " moor=", li.mooring.origin if li != null else null, " port_dir=", li.port_dir if li != null else null)  # no-tr
	w._enter_deck(ShipLayout.helm_pos(s.prof) + Vector3(0.9, 0, 0.3), 0.0)
	w.test_speed = speed
	var t := 0.0
	var from := s.global_position
	var resets := 0
	var best := 1e9
	var best_t := 0.0
	while t < max_t:
		await _wait(1.0)
		t += 1.0
		if not _ok_ship():
			note("tàu chìm / chết trên đường tới %s" % label)
			w.test_speed = 1.0
			await _await_alive()
			return false
		if on_tick.is_valid():
			await on_tick.call(t)
		var dist := Vector2(s.global_position.x - goal.x, s.global_position.z - goal.z).length()
		if dist < best - 5.0:
			best = dist
			best_t = t
		if t - best_t > 90.0:
			flag("tàu không tiến về %s suốt 90 giây (cách %dm) ở %s" % [label, int(dist), _vstr(s.global_position)])
			break
		# Tàu địch chặn đường: hải trình tự huỷ khi có địch < 300 m. Robot dẹp chúng (trận đánh thật đã thử ở chặng fight).
		var cleared := false
		for e_v: Variant in w.enemies.duplicate():
			if is_instance_valid(e_v) and not (e_v as Ship).sinking and (e_v as Ship).global_position.distance_to(s.global_position) < 450.0:
				_encounters += 1
				cleared = true
				if w.bosses.values().has(e_v):
					# Trùm: cho rời đi như khi người chơi bỏ xa (không tính là hạ).
					w.enemies.erase(e_v)
					w.bosses.erase(w.bosses.find_key(e_v))
					(e_v as Ship).queue_free()
				else:
					(e_v as Ship).take_damage(999999.0, (e_v as Ship).global_position, null)
		if w.course_goal == null:
			if dist < 60.0:
				break
			resets += 1
			if resets > 12:
				flag("hải trình tới %s cứ tự huỷ (%d lần)" % [label, resets])
				break
			if cleared:
				await _wait(4.0)
			if w.mode != 1 or w.character.ship != s:
				w._enter_sail()
			w.map_set_course(at, 20.0)
			if w.course_goal == null:
				note("đặt lại hải trình tới %s không được (cách %dm)" % [label, int(dist)])
				break
			goal = w.course_goal
			if w.mode == 0:
				w._enter_deck(ShipLayout.helm_pos(s.prof) + Vector3(0.9, 0, 0.3), 0.0)
	w.test_speed = 1.0
	var miss := Vector2(s.global_position.x - goal.x, s.global_position.z - goal.z).length()
	print("PT course ", label, " dist=", int(from.distance_to(goal)), " time=", int(t), "s miss=", int(miss), " resets=", resets, " hp=", int(s.hp), "/", int(s.max_hp))  # no-tr
	w._enter_sail()
	await _wait(0.5)
	return miss < 90.0


## Từ biển chạy chậm vào phía target (đất) tới khi có lời nhắc thả neo bãi biển (như người chơi lái vào bờ).
func approach_land(target: Vector3, label: String) -> Dictionary:
	w._enter_sail()
	var s: Ship = w.player_ship
	var t := 0.0
	while t < 150.0 and _ok_ship():
		w._land_opt = w._compute_land_option()
		if not w._land_opt.is_empty() and absf(s.speed) < 5.0:
			break
		# Đang cầm lái: bẻ lái bằng phím A / D như người chơi (_update_sail ghi đè bánh lái mỗi khung).
		var rel := s.to_local(target)
		var ang := atan2(rel.x, -rel.z)
		Input.action_release("move_left")
		Input.action_release("move_right")
		if absf(ang) > 0.08:
			Input.action_press("move_right" if ang > 0.0 else "move_left")
		s.anchored = false
		var shallow: bool = w.terrain_height(s.global_position + s.forward() * (s.half_len + 25.0)) > -float(s.spec["draft"]) - 1.5
		s.sail_target = 0 if (shallow or not w._land_opt.is_empty()) else 1
		await _wait(0.5)
		t += 0.5
	Input.action_release("move_left")
	Input.action_release("move_right")
	if not _ok_ship():
		note("tàu chìm khi lái vào bờ %s" % label)
		await _await_alive()
		return {}
	s.sail_target = 0
	var t2 := 0.0
	while _ok_ship() and absf(s.speed) > 4.5 and t2 < 30.0:
		await _wait(0.5)
		t2 += 0.5
	if not _ok_ship():
		await _await_alive()
		return {}
	w._land_opt = w._compute_land_option()
	if w._land_opt.is_empty():
		flag("lái vào bờ %s (cách đích %dm, đáy %.1f) mà không có lời nhắc thả neo" % [label, int(Vector2(target.x - s.global_position.x, target.z - s.global_position.z).length()), w.terrain_height(s.global_position)])
	return w._land_opt


# ================= Các chặng =================

func _leg_start() -> void:
	var ports: Array = w.islands.filter(func(i: Island) -> bool: return i.has_port)
	var names: Array = []
	for p: Island in ports:
		names.append(str(p.def["id"]))
	print("PT ports ", names, " roads=", (w.mainland.road_ends as Array))  # no-tr
	Game.add_gold(60000)
	var home: Island = w._land_island
	await dock_and_go_ashore(home)
	await _wait(1.0)
	# Xưởng tàu: nói chuyện -> bảng xưởng -> mua Bão Táp, sang chợ mua bán.
	var wright := _npc(home, "shipwright")
	if await talk_to(wright, "thợ đóng tàu"):
		await _close_dialogue()
		if w.hud.modal != "shop":
			flag("nói chuyện thợ đóng tàu xong không mở xưởng (modal=%s)" % w.hud.modal)
		else:
			await _press_button(w.hud._shop, tr("Mua  ·  %s vàng") % HUD.fmt(int(Game.spec("bao_tap")["price"])), "mua Bão Táp")
			await _wait(1.0)
			if Game.current != "bao_tap":
				flag("bấm mua Bão Táp mà tàu chưa đổi (đang %s)" % Game.current)
			await _market_round()
	w.hud.close_modal()
	Crew.hire(999, w.player_ship.crew_max)
	w.on_crew_hired()
	# Cốt truyện bước 1: chủ quán Bình Minh.
	var tav := _npc(home, "tavern")
	if str(home.def["id"]) == "binh_minh" and int(Game.quests.get("story", 0)) == 0:
		if await talk_to(tav, "chủ quán Bình Minh"):
			await _close_dialogue()
		var st: Variant = w.quests.call("_find_story")
		if st == null or int((st as Dictionary).get("step", -1)) != 1:
			flag("nói chuyện chủ quán Bình Minh không sang bước 2 cốt truyện (%s)" % str(st))
	await back_to_ship(home)


## Ở bảng xưởng: sang chợ, mua 5 / bán 5 vài món, mua một nâng cấp, sửa tàu.
func _market_round() -> void:
	if w.hud.modal != "shop":
		return
	await _press_button(w.hud._shop, tr("Chợ · nâng cấp · trang bị"), "vào chợ")
	await _wait(0.3)
	if w.hud.modal != "port":
		flag("bấm chợ mà không mở bảng cảng (modal=%s)" % w.hud.modal)
		return
	var g0 := Game.gold
	var c0 := Economy.cargo()
	var buy_pre := tr("Mua 5 · %d").split("%")[0]
	var sell_pre := tr("Bán 5 · %d").split("%")[0]
	var bought := 0
	for i in 3:
		var b: Button = _find_button(w.hud._port, buy_pre, i)
		if b != null and not b.disabled:
			b.pressed.emit()
			bought += 1
			await get_tree().process_frame
	await _wait(0.2)
	if bought > 0 and (Economy.cargo() != c0 + 5 * bought or Game.gold >= g0):
		flag("mua hàng ở chợ sai: hàng %d->%d, vàng %d->%d (bấm %d lần)" % [c0, Economy.cargo(), g0, Game.gold, bought])
	var b2: Button = _find_button(w.hud._port, sell_pre, 0)
	if b2 != null and not b2.disabled:
		var g1 := Game.gold
		b2.pressed.emit()
		await get_tree().process_frame
		if Game.gold <= g1:
			flag("bán hàng ở chợ không được tiền")
	print("PT market cargo ", c0, "->", Economy.cargo(), " gold ", g0, "->", Game.gold)  # no-tr
	var port: Node = w.hud._port
	# Tab Đạn pháo (AB1): coi như đã bắn bớt 30 viên, bấm "Mua đầy" thì kho đạn tròn đầy lại và mất vàng.
	Ammo.spend("round", 30)
	port.set("_tab", "ammo")
	port.call("refresh")
	await get_tree().process_frame
	var g2 := Game.gold
	var fill := _find_button(port, tr("Mua đầy · %d").split("%")[0], 0)
	if fill == null:
		flag("tab Đạn pháo không có nút Mua đầy")
	elif not fill.disabled:
		fill.pressed.emit()
		await get_tree().process_frame
		if Ammo.count("round") != Ammo.cap("round") or Game.gold >= g2:
			flag("mua đầy đạn tròn sai: kho %d/%d, vàng %d->%d" % [Ammo.count("round"), Ammo.cap("round"), g2, Game.gold])
	print("PT ammo round ", Ammo.count("round"), "/", Ammo.cap("round"), " gold ", g2, "->", Game.gold)  # no-tr
	# Tab nâng cấp tàu: bấm nút nâng cấp đầu tiên còn bấm được.
	port.set("_tab", "ship")
	port.call("refresh")
	await get_tree().process_frame
	var up := _find_button(port, "", 0, true)
	if up != null:
		up.pressed.emit()
		w.refresh_player_ship()
	w.hud.close_modal()


func _find_button(root: Node, prefix: String, nth := 0, any_enabled := false) -> Button:
	var found: Array = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button and (n as Button).is_visible_in_tree():
			var b: Button = n
			if (any_enabled and not b.disabled and b.text.contains("·") and not b.text.begins_with(tr("Đóng"))) or (prefix != "" and b.text.begins_with(prefix)):
				found.append(b)
		for c: Node in n.get_children():
			stack.push_front(c)
	return found[nth] if nth < found.size() else null


func _press_button(root: Node, text: String, label: String) -> bool:
	var b := _find_button(root, text, 0)
	if b == null:
		note("không thấy nút %s ('%s')" % [label, text])
		return false
	if b.disabled:
		note("nút %s đang khoá ('%s')" % [label, b.text])
		return false
	b.pressed.emit()
	await get_tree().process_frame
	return true


func _leg_sail_out() -> void:
	# Ra khơi bằng hải đồ tới một điểm biển trống cách ~900 m.
	var s: Ship = w.player_ship
	var p := s.global_position
	var goal := Vector3.ZERO
	for k in 36:
		var q := p + Vector3(cos(k * 0.7), 0, sin(k * 0.7)) * 900.0
		if w.is_open_sea(q, 250.0):
			goal = q
			break
	await sail_course(goal, "biển khơi", 2.0, 300.0)


func _leg_fight() -> void:
	var s: Ship = w.player_ship
	w._enter_sail()
	w._spawn_enemy(true, "pirate")
	var e: Ship = w.enemies[w.enemies.size() - 1]
	e.global_position = s.global_position + s.right() * 160.0 + s.forward() * 40.0
	w.toggle_combat()
	var t := 0.0
	var shots := 0
	while t < 150.0 and is_instance_valid(e) and not e.sinking and _ok_ship():
		var rel := s.to_local(e.global_position)
		var side := 1 if rel.x > 0.0 else 0
		# Lái cho mạn hướng về địch: bẻ lái về phía làm địch nằm ngang.
		var ang := atan2(rel.x, -rel.z)
		var want := ang - signf(ang) * PI * 0.5
		Input.action_release("move_left")
		Input.action_release("move_right")
		if absf(want) > 0.25:
			Input.action_press("move_right" if want > 0.0 else "move_left")
		if s.sail_target < 1:
			w._sail_step(1)
		if s.can_fire(side):
			w._player_fire(side)
			shots += 1
		await _wait(1.0)
		t += 1.0
	_release_all()
	var sunk := not is_instance_valid(e) or e.sinking
	print("PT fight t=", int(t), " shots=", shots, " enemy_sunk=", sunk, " my_hp=", int(s.hp) if is_instance_valid(s) else -1)  # no-tr
	if not sunk and is_instance_valid(e):
		note("đánh 150 giây chưa chìm tàu hải tặc (máu %d/%d) -> kết liễu" % [int(e.hp), int(e.max_hp)])
		e.take_damage(999999.0, e.global_position, s)
	await _wait(3.0)
	if w.hud.modal == "plunder":
		w.plunder_choose("loot")
	if w.combat_manual:
		w.toggle_combat()
	await _await_alive()


func _leg_board() -> void:
	if not _ok_ship():
		await _await_alive()
	w._enter_sail()
	var s: Ship = w.player_ship
	w._spawn_enemy(true, "merchant")
	var e: Ship = w.enemies[w.enemies.size() - 1]
	e.global_position = s.global_position + s.right() * (s.half_beam + e.half_beam + 10.0)
	e.rotation.y = s.rotation.y
	e.hp = e.max_hp * 0.4
	await _wait(0.8)
	w._board_opt = w._find_board_target()
	if w._board_opt == null:
		flag("tàu buôn sát mạn 40% máu mà không áp mạn được")
		return
	w._start_boarding(w._board_opt)
	var ch: PlayerCharacter = w.character
	var t := 0.0
	var heal := 0
	while not w._boarding.is_empty() and t < 180.0:
		var foes: Array = w._boarding.get("foes", [])
		var best: Node3D = null
		var bd := 1e9
		for f: Variant in foes:
			if is_instance_valid(f) and (f as Fighter).alive:
				var d := (f as Fighter).global_position.distance_to(ch.global_position)
				if d < bd:
					bd = d
					best = f
		if best != null and ch.active and not w._dead:
			var dv := best.global_position - ch.global_position
			ch.cam_yaw = atan2(-dv.x, -dv.z)
			if bd > 1.8:
				Input.action_press("move_fwd")
			else:
				Input.action_release("move_fwd")
				ch.attack()
		if ch.hp < 35.0:
			ch.hp = ch.max_hp
			heal += 1
		await _wait(0.4)
		t += 0.4
	_release_all()
	print("PT board t=", int(t), " ended=", w._boarding.is_empty(), " heals=", heal, " mode=", w.mode)  # no-tr
	if not w._boarding.is_empty():
		flag("trận áp mạn kéo hơn 3 phút")
		for f2: Variant in (w._boarding.get("foes", []) as Array).duplicate():
			if is_instance_valid(f2) and (f2 as Fighter).alive:
				(f2 as Fighter).hurt(9999.0, ch, "sword")
		await _wait(5.0)
	await _wait(1.0)
	if w.hud.modal == "plunder":
		w.plunder_choose("quiet")
	await _wait(1.0)
	if is_instance_valid(s) and s.boarded:
		flag("hết áp mạn mà tàu mình còn kẹt boarded")
	if w._boarding.is_empty() and w.mode != 0 and not w._dead:
		note("hết áp mạn mà không về bánh lái (mode=%d lvl=%s)" % [w.mode, ch.level])
		w._enter_sail()


## Bấm F thả neo. Gặp bảng "Đổ bộ" (chở quân lên bờ) thì chọn đi một mình như trước: neo lại, ra boong rồi tự bơi vào.
func _leave_alone(opt: Dictionary) -> void:
	w._interact()
	if w.mode == 0:
		w._land_opt = opt
		w.landing.anchor_only()


## Bước 2 cốt truyện: leo tháp quan sát trên Đảo Rùa (lên bằng bãi biển, bơi vào bờ).
func _leg_scout() -> void:
	var rua := _isl("rua")
	var towers: Array = w.island_list(rua, "towers")
	if towers.is_empty():
		flag("Đảo Rùa không có tháp quan sát")
		return
	var tw: Dictionary = towers[0]
	var base: Vector3 = tw.base
	var dir := Vector3(base.x - rua.position.x, 0, base.z - rua.position.z).normalized()
	var sea := base
	for k in 40:
		sea = base + dir * (40.0 + k * 15.0)
		if w.is_open_sea(sea, 20.0) or w.terrain_height(sea) < -8.0:
			break
	await sail_course(sea, "Đảo Rùa", 3.0, 600.0)
	if not _ok_ship():
		return
	var s: Ship = w.player_ship
	var opt: Dictionary = await approach_land(base, "Đảo Rùa")
	if str(opt.get("type", "")) != "beach":
		return
	_leave_alone(opt)
	await _wait(0.6)
	# Nhảy xuống biển, bơi vào bờ, đi tới chân tháp.
	allow_swim = true
	var ch: PlayerCharacter = w.character
	var side := signf(s.to_local(opt.point).x)
	await w._test_vault(side if side != 0.0 else 1.0)
	await _wait(2.0)
	await walk_to(base, 180.0, false, 2.6, "chân tháp Đảo Rùa")
	allow_swim = false
	await _wait(0.4)
	if str(w._foot_opt.get("type", "")) != "tower_up":
		note("đứng chân tháp mà không có [F] leo (foot_opt=%s)" % str(w._foot_opt.get("type", "-")))
		ch.place(base + Vector3(0, 0.5, 0), 0.0)
		await _wait(0.5)
	var v0 := Game.viewpoints.size()
	if str(w._foot_opt.get("type", "")) == "tower_up":
		w._interact()
		var t := 0.0
		while ch.level == "climb" and t < 40.0:
			Input.action_press("move_fwd")
			await _wait(0.25)
			t += 0.25
		Input.action_release("move_fwd")
		print("PT tower climbed t=", t, " lvl=", ch.level, " viewpoints ", v0, "->", Game.viewpoints.size())  # no-tr
	var st: Variant = w.quests.call("_find_story")
	if Game.viewpoints.size() == v0:
		flag("leo tháp Đảo Rùa không ghi điểm quan sát")
	elif st == null or int((st as Dictionary).get("step", -1)) != 2:
		flag("leo tháp Đảo Rùa không sang bước 3 cốt truyện (%s)" % str(st))
	# Xuống tháp, về tàu bằng xuồng (menu).
	await _wait(0.5)
	if str(w._foot_opt.get("type", "")) == "tower_down":
		w._interact()
		var t2 := 0.0
		while ch.level == "climb" and t2 < 40.0:
			Input.action_press("move_back")
			await _wait(0.25)
			t2 += 0.25
		Input.action_release("move_back")
		if ch.level != "land":
			flag("leo xuống tháp không về mặt đất (lvl=%s)" % ch.level)
	await _wait(1.0)
	w.rescue_to_ship()
	await _wait(0.5)


## Nhảy cóc sang hồi 2 (bước 3–6 hồi 1 đã có kịch bản quest / story2 thử): nạp lại node nhiệm vụ như mở save.
func _leg_act2() -> void:
	var act: Array = []
	for q: Dictionary in Game.quests.get("active", []):
		if not bool(q.get("story", false)):
			act.append(q)
	Game.quests = {"active": act, "story": 6, "done": int(Game.quests.get("done", 0)) + 4, "seq": int(Game.quests.get("seq", 0)), "board": Game.quests.get("board", [])}
	_reload_quests()
	var st: Variant = w.quests.call("_find_story")
	if st == null or int((st as Dictionary).get("step", -1)) != 6:
		flag("mở hồi 2 không ra bước 7 (%s)" % str(st))


func _reload_quests() -> void:
	var txt := JSON.stringify(Game.quests)
	var old: Node = w.quests
	w.remove_child(old)
	old.free()
	Game.quests = JSON.parse_string(txt)
	var q: Node = (load("res://scripts/quests.gd") as Script).new()
	q.set("world", w)
	w.quests = q
	w.add_child(q)


func _leg_to_kim_sa() -> void:
	var ks := _isl("kim_sa")
	# Giữa đường: giông bão ban đêm một lúc rồi tạnh.
	var storm := func(t: float) -> void:
		if t == 60.0:
			w.weather.call("set_state", "storm", false)
			w.daynight.call("set_hour", 22.5)
			print("PT storm on at ", _vstr(w.player_ship.global_position))  # no-tr
		elif t == 200.0:
			w.weather.call("set_state", "clear", false)
			w.daynight.call("set_hour", 8.0)
	var ok := await sail_course(ks.pier_end, "Cảng Kim Sa", 3.0, 1200.0, storm)
	if not ok:
		note("không tới được cảng Kim Sa bằng hải trình")
	w.weather.call("set_state", "clear", true)


func _leg_kim_sa() -> void:
	var ks := _isl("kim_sa")
	await dock_and_go_ashore(ks)
	await _wait(1.5)
	await walk_to(_center(ks), 90.0, false, 6.0, "giữa phố Kim Sa")
	var tav := _npc(ks, "tavern")
	# Bước 7: nói chuyện chủ quán.
	if await talk_to(tav, "chủ quán Kim Sa"):
		await _close_dialogue()
	var st: Variant = w.quests.call("_find_story")
	if st == null or int((st as Dictionary).get("step", -1)) != 7:
		flag("nói chuyện chủ quán Kim Sa không sang bước 8 (%s)" % str(st))
	# Hợp đồng: nói lần nữa -> bảng hợp đồng -> nhận 2 cái.
	if await talk_to(tav, "chủ quán Kim Sa (hợp đồng)"):
		if w.hud.modal != "contracts":
			flag("nói chuyện chủ quán lần hai không mở bảng hợp đồng (modal=%s)" % w.hud.modal)
		else:
			for i in 2:
				var board: Array = w.quests.data["board"]
				if not board.is_empty():
					w.quests.accept(board[0])
					await get_tree().process_frame
			w.hud.close_modal()
	var n_c := 0
	for q: Dictionary in w.quests.data["active"]:
		if not bool(q.get("story", false)):
			n_c += 1
			var tg: Dictionary = w.quests.target_of(q)
			if tg.is_empty() or not (tg.get("pos") as Vector3).is_finite():
				flag("hợp đồng %s không có đích hợp lệ" % str(q.get("kind")))
	print("PT contracts active=", n_c, " board=", (w.quests.data["board"] as Array).size())  # no-tr
	if n_c < 2:
		flag("nhận hợp đồng ở Kim Sa không được (%d)" % n_c)
	# Xưởng tàu Kim Sa: sửa tàu.
	var wright := _npc(ks, "shipwright")
	if await talk_to(wright, "thợ đóng thuyền Kim Sa"):
		await _close_dialogue()
		if w.hud.modal == "shop":
			w.player_ship.take_damage(w.player_ship.max_hp * 0.3, w.player_ship.global_position + Vector3(0, 20, 0), null)
			w.hud.refresh_shop()
			var hp0: float = w.player_ship.hp
			var g0 := Game.gold
			w.hud._repair_btn.pressed.emit()
			await get_tree().process_frame
			if w.player_ship.hp <= hp0 or Game.gold >= g0:
				flag("sửa tàu ở xưởng Kim Sa không được (máu %d->%d, vàng %d->%d)" % [int(hp0), int(w.player_ship.hp), g0, Game.gold])
			await _market_round()
		else:
			note("thợ đóng thuyền Kim Sa không mở xưởng (modal=%s)" % w.hud.modal)
	w.hud.close_modal()


## Đi bộ đường đất Kim Sa -> Ruộng Muối, nói chuyện ở làng, rồi gọi xuồng về tàu.
func _leg_road_salt() -> void:
	await _road_walk("kim_sa", "ruong_muoi")


func _road_walk(a: String, b: String) -> void:
	var r := _road(a, b)
	if r.is_empty():
		flag("không có đường đất %s - %s" % [a, b])
		return
	if w.mode != 1 or w.character.ship != null:
		note("chưa ở trên bờ %s để đi đường đất" % a)
		return
	var pts: PackedVector2Array = r[0]
	w.test_speed = 2.0
	await follow_road(pts, bool(r[1]), "%s→%s" % [a, b])
	var dst := _isl(b)
	await walk_to(_center(dst), 120.0, false, 8.0, "giữa %s" % b)
	w.test_speed = 1.0
	if not Game.discovered.has(b):
		flag("đi bộ tới %s mà hải đồ không ghi nhận" % b)
	# Nói chuyện một người trong làng.
	var n: Node3D = null
	for nn: Node3D in dst.npcs:
		if is_instance_valid(nn) and str(nn.get("role")) != "guard":
			n = nn
			break
	if n != null and await talk_to(n, "dân %s" % b):
		await _close_dialogue()
	await _wait(1.0)


## Lưu, xoá trạng thái, nạp file, dựng lại cả cảnh như mở game (Tiếp tục) rồi so.
func _leg_reload() -> void:
	if OS.get_environment("GM_NOSAVE") != "":
		note("GM_NOSAVE: bỏ qua lưu / nạp")
		return
	await back_to_ship(w._land_island)
	if not _ok_ship():
		await _await_alive()
	w._enter_sail()
	var snap := {"gold": Game.gold, "current": Game.current, "crew": Game.crew.size(), "story": int(Game.quests.get("story", 0)),
		"active": (Game.quests.get("active", []) as Array).size(), "ruins": JSON.stringify(Game.ruins), "disc": Game.discovered.size(),
		"res": JSON.stringify(Game.res), "port": Game.last_port, "upg": JSON.stringify(Game.upgrades), "day": Game.day_count}
	# quit_to_menu lưu và đổi sang menu; kịch bản thử thì menu tự chuyển vào main.tscn. Mô phỏng tắt / mở lại game:
	# ngay khi cảnh cũ rời cây (trước khi cảnh mới dựng) thì xoá trạng thái và nạp file.
	var old := w
	old.tree_exited.connect(func() -> void:
		Game.reset()
		Game.load_game(), CONNECT_ONE_SHOT)
	_switching = true
	w.quit_to_menu.call_deferred()
	var t := 0.0
	while (w == old or not is_instance_valid(w) or not w.is_inside_tree()) and t < 60.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	await _wait(2.0)
	_switching = false
	if w == old:
		flag("nạp lại cảnh không xong sau 60 giây")
		return
	var now := {"gold": Game.gold, "current": Game.current, "crew": Game.crew.size(), "story": int(Game.quests.get("story", 0)),
		"active": (Game.quests.get("active", []) as Array).size(), "ruins": JSON.stringify(Game.ruins), "disc": Game.discovered.size(),
		"res": JSON.stringify(Game.res), "port": Game.last_port, "upg": JSON.stringify(Game.upgrades), "day": Game.day_count}
	for k: String in snap:
		if str(snap[k]) != str(now[k]):
			flag("lưu / nạp lệch %s: %s -> %s" % [k, str(snap[k]), str(now[k])])
	var alive := 0
	for c: Variant in w.player_ship.crew:
		if is_instance_valid(c) and (c as Fighter).alive:
			alive += 1
	print("PT reload ok ship=", w.player_ship.spec["id"], " crew_visible=", alive, "/", Game.crew.size(), " at ", _vstr(w.player_ship.global_position), " port=", w._land_island.def["id"])  # no-tr
	if str(w.player_ship.spec["id"]) != Game.current:
		flag("nạp lại ra tàu %s, save ghi %s" % [w.player_ship.spec["id"], Game.current])


func _leg_to_vong_hai() -> void:
	var vh := _isl("vong_hai")
	if not Game.discovered.has("vong_hai"):
		note("Vọng Hải chưa ghé: ghi như đã ghé để thử đi nhanh")
		Game.discovered.append("vong_hai")
	if not _ok_ship():
		await _await_alive()
	w._enter_sail()
	for e_v: Variant in w.enemies.duplicate():
		if is_instance_valid(e_v) and (e_v as Ship).global_position.distance_to(w.player_ship.global_position) < 650.0 and not w.bosses.values().has(e_v):
			(e_v as Ship).queue_free()
	await _wait(0.5)
	var h0: float = w.daynight.get("hour")
	await w.fast_travel_to(vh)
	await _wait(1.0)
	if w.player_ship.global_position.distance_to(vh.mooring.origin) > 60.0:
		flag("đi nhanh tới Vọng Hải không tới nơi (cách %dm)" % int(w.player_ship.global_position.distance_to(vh.mooring.origin)))
	print("PT fast travel hour ", snappedf(h0, 0.1), "->", snappedf(float(w.daynight.get("hour")), 0.1))  # no-tr
	await dock_and_go_ashore(vh)
	await _wait(1.5)
	# Bước 8: người giữ gác chuông.
	var keeper := _npc(vh, "", "Người giữ gác chuông")
	if keeper == null:
		flag("Vọng Hải không có người giữ gác chuông")
	elif await talk_to(keeper, "người giữ gác chuông"):
		await _close_dialogue()
	var st: Variant = w.quests.call("_find_story")
	if st == null or int((st as Dictionary).get("step", -1)) != 8:
		flag("nói chuyện người giữ gác chuông không sang bước 9 (%s)" % str(st))


func _leg_road_pottery() -> void:
	await _road_walk("vong_hai", "lo_gom")
	w.rescue_to_ship()
	await _wait(0.5)


## Bước 9: đọc bia Tháp Mỏm Đá (lục địa). Đi đêm, có giông: thả neo bãi biển, bơi vào bờ, leo dốc tới tháp.
func _leg_tower_ruin() -> void:
	var sp: Dictionary = Ruins.spots.get("thap_mom_da", {})
	if sp.is_empty():
		flag("không có chỗ của Tháp Mỏm Đá")
		return
	var pos: Vector3 = sp["pos"]
	var yaw := float(sp["yaw"])
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var sea := pos
	for k in 200:
		sea = pos + fwd * (60.0 + k * 10.0)
		if w.is_open_sea(sea, 30.0):
			break
	w.daynight.call("set_hour", 21.0)
	w.weather.call("set_state", "rain", true)
	await sail_course(sea, "biển trước Tháp Mỏm Đá", 3.0, 900.0)
	if not _ok_ship():
		return
	var s: Ship = w.player_ship
	var opt: Dictionary = await approach_land(pos, "Tháp Mỏm Đá")
	if opt.is_empty():
		return
	w._land_opt = opt
	_leave_alone(opt)
	await _wait(0.6)
	allow_swim = true
	var side := signf(s.to_local(opt.point).x)
	await w._test_vault(side if side != 0.0 else 1.0)
	await _wait(2.0)
	await walk_to(pos + fwd * 6.0, 240.0, false, 4.0, "chân Tháp Mỏm Đá")
	allow_swim = false
	await _ruin_use("thap_mom_da", "stele")
	await _close_dialogue()
	await _ruin_use("thap_mom_da", "chest")
	var st: Variant = w.quests.call("_find_story")
	if not Ruins.has_flag("thap_mom_da", "stele"):
		flag("tới Tháp Mỏm Đá mà không đọc được bia")
	elif st == null or int((st as Dictionary).get("step", -1)) != 9:
		flag("đọc bia Tháp Mỏm Đá không sang bước 10 (%s)" % str(st))
	if not Ruins.has_flag("thap_mom_da", "seen"):
		flag("tới tận Tháp Mỏm Đá mà chưa ghi 'đã phát hiện'")
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 9.0)
	w.rescue_to_ship()
	await _wait(0.5)


## Đi tới vật (bia / rương / bát lửa...) của công trình cổ và bấm F qua lời nhắc thật.
func _ruin_use(id: String, t: String, i := 0) -> bool:
	var rz: Ruins = w.ruins
	var tw := 0.0
	while not rz.is_live(id) and tw < 6.0:
		await _wait(0.25)
		tw += 0.25
	var idx := rz.item_index(id, t, i)
	if idx < 0:
		note("%s không có vật %s/%d (live=%s)" % [id, t, i, rz.is_live(id)])
		return false
	var at := rz.item_pos(id, idx)
	await walk_to(at, 40.0, false, 1.0, "%s %s %d" % [id, t, i])
	await _wait(0.4)
	var fo: Dictionary = w._foot_opt
	if str(fo.get("type", "")) != "ruin" or int(fo.get("idx", -1)) != idx:
		# Đứng đúng chỗ đứng của vật (đi bộ có thể dừng lệch mép).
		var q := at
		q.y = at.y - 0.9 + 0.15
		w.character.place(q, 0.0)
		await _wait(0.5)
		fo = w._foot_opt
		if str(fo.get("type", "")) != "ruin" or int(fo.get("idx", -1)) != idx:
			flag("đứng ở %s của %s mà không có lời nhắc [F] (foot_opt=%s)" % [t, id, str(fo.get("type", "-"))])
			return false
		note("đi bộ tới %s của %s dừng lệch, đặt người đúng chỗ" % [t, id])
	w._interact()
	await _wait(0.4)
	return true


func _leg_to_lam_hai() -> void:
	var lh := _isl("lam_hai")
	await sail_course(lh.pier_end, "Cảng Lam Hải", 3.0, 900.0)
	await dock_and_go_ashore(lh)
	await _wait(1.0)


func _leg_road_tea() -> void:
	await _road_walk("lam_hai", "doi_che")


## Vòng Đá Ba Gió (câu đố thắp lửa theo đường mặt trời), từ Làng Đồi Nho đi bộ băng đồng tới.
func _leg_stone_circle() -> void:
	var sp: Dictionary = Ruins.spots.get("vong_da_ba_gio", {})
	if sp.is_empty():
		flag("không có chỗ của Vòng Đá Ba Gió")
		return
	var pos: Vector3 = sp["pos"]
	if w.mode != 1 or w.character.ship != null:
		w.rescue_to_ship()
		note("không ở trên bờ: đặt người ở Đồi Nho")
		var dc := _isl("doi_che")
		w.mode = 1
		w.character.set_active(true)
		w.character.place(_center(dc) + Vector3(0, 1, 0), 0.0)
		await _wait(1.0)
	var d0: float = Vector2(pos.x - w.character.global_position.x, pos.z - w.character.global_position.z).length()
	print("PT circle from ", _vstr(w.character.global_position), " to ", _vstr(pos), " dist=", int(d0))  # no-tr
	w.test_speed = 2.0
	# Làng Đồi Nho có vườn nho từng vòng bao quanh: ra khỏi làng theo đường đất như người chơi.
	if OS.get_environment("GM_PT_STRAIGHT") == "":  # gỡ lỗi: đi thẳng qua vườn nho
		await _exit_by_road("doi_che", pos)
	await walk_to(pos, 400.0, true, 10.0, "Vòng Đá Ba Gió")
	w.test_speed = 1.0
	if w._dead or w.mode != 1:
		# Gục trên đường (thú dữ...): đợi tỉnh lại trên tàu rồi lên bờ đi lại một lần.
		note("gục trên đường tới Vòng Đá Ba Gió: %s" % _last_hurt)
		await _await_alive()
		w.mode = 1
		w.character.set_active(true)
		w.character.place(pos + Vector3(6, 2, 6), 0.0)
		await _wait(1.0)
		await walk_to(pos, 60.0, false, 4.0, "Vòng Đá Ba Gió (lần 2)")
	await _ruin_use("vong_da_ba_gio", "stele")
	await _close_dialogue()
	# Sai thứ tự trước (tây trước) rồi đúng: đông, nam, tây.
	await _ruin_use("vong_da_ba_gio", "fire", 2)
	await _wait(1.2)
	for fi: int in Ruins.FIRE_ORDER:
		await _ruin_use("vong_da_ba_gio", "fire", fi)
		await _wait(0.3)
	await _wait(3.0)
	if not Ruins.has_flag("vong_da_ba_gio", "solved"):
		flag("thắp ba bát lửa đúng thứ tự mà Vòng Đá Ba Gió chưa giải")
	await _ruin_use("vong_da_ba_gio", "chest")
	if not Ruins.has_flag("vong_da_ba_gio", "chest"):
		flag("không mở được rương Vòng Đá Ba Gió")
	w.rescue_to_ship()
	await _wait(0.5)


func _leg_legend() -> void:
	if not _ok_ship():
		await _await_alive()
	w._enter_sail()
	var s: Ship = w.player_ship
	# Ra biển trống trước đã.
	if not w.is_open_sea(s.global_position, 300.0):
		var p := s.global_position
		for k in 36:
			var q := p + Vector3(cos(k * 0.7), 0, sin(k * 0.7)) * 1200.0
			if w.is_open_sea(q, 350.0):
				await sail_course(q, "biển trống cho trùm", 3.0, 400.0)
				break
	w._enter_sail()
	var b: Ship = w.spawn_boss("lua_do")
	b.global_position = s.global_position + s.right() * 260.0
	b.sunk.connect(func(sh: Ship, k: Node) -> void: print("PT boss sunk killer=", k, " is_self=", k == sh, " is_me=", k == w.player_ship))  # no-tr
	if OS.get_environment("GM_PT_SELFHIT") != "":
		# Gỡ lỗi: người chơi bắn còn 5% rồi trùm tự trúng thùng thuốc nổ của mình -> vẫn phải tính cho người chơi.
		b.take_damage(b.max_hp * 0.95, b.global_position, s)
		b.take_damage(b.max_hp * 0.1, b.global_position, b)
	w.toggle_combat()
	var t := 0.0
	while t < 60.0 and is_instance_valid(b) and not b.sinking and _ok_ship():
		var side := 1 if s.to_local(b.global_position).x > 0.0 else 0
		if s.can_fire(side):
			w._player_fire(side)
		if s.hp < s.max_hp * 0.3:
			s.repair_full()
		await _wait(1.0)
		t += 1.0
	print("PT legend loop t=", int(t), " boss_valid=", is_instance_valid(b), " sinking=", is_instance_valid(b) and b.sinking, " last_attacker=", (b.last_attacker if is_instance_valid(b) else null), " me=", s)  # no-tr
	if is_instance_valid(b) and not b.sinking:
		b.take_damage(999999.0, b.global_position, s)
	await _wait(6.0)
	if not Legends.beaten("lua_do"):
		flag("đánh chìm Hỏa Long Đỏ mà không ghi đã hạ")
	if w.hud.modal == "plunder":
		w.plunder_choose("loot")
	if w.combat_manual:
		w.toggle_combat()
	await _await_alive()
	# Đánh trùm xong tàu nát: người chơi sẽ ghé cảng sửa (đường sửa ở cảng đã thử ở chặng kim_sa).
	if _ok_ship():
		w.player_ship.repair_full()


func _leg_hunt_dive() -> void:
	if not _ok_ship():
		await _await_alive()
	w._enter_sail()
	var s: Ship = w.player_ship
	# Săn: tới bãi săn gần nhất theo hải trình, F hạ xuồng, ném lao, chèo về.
	var best: Dictionary = Hunt.ZONES[0]
	for z: Dictionary in Hunt.ZONES:
		if (z.pos as Vector3).distance_to(s.global_position) < (best.pos as Vector3).distance_to(s.global_position):
			best = z
	await sail_course(best.pos, str(best.name), 3.0, 700.0)
	await _await_alive()
	w._enter_sail()
	s = w.player_ship
	s.sail_target = 0
	var t := 0.0
	while absf(s.speed) > 2.0 and t < 40.0:
		await _wait(0.5)
		t += 0.5
	var can: Dictionary = w.hunt.can_start()
	if can.is_empty():
		flag("ở bãi săn %s, tàu chậm (%.1f) mà không hạ xuồng được" % [best.name, s.speed])
	else:
		w._interact()
		await _wait(1.0)
		for i in 12:
			if not w.hunting():
				break
			Input.action_press(["move_fwd", "move_left", "move_right"][i % 3])
			await _wait(1.0)
			_release_all()
			w.hunt.charge_start()
			w.hunt.charge_release()
		if w.hunting():
			w.hunt.return_to_ship()
		var t2 := 0.0
		while w.hunting() and t2 < 60.0:
			await _wait(1.0)
			t2 += 1.0
			if w.hunting():
				w.hunt.scenes.skip()
				w.hunt.scenes.choose("stop")
				w.hunt.return_to_ship()
		if w.hunting():
			flag("xuồng săn không về được tàu sau 60 giây")
	await _await_alive()
	# Lặn: điểm lặn gần nhất.
	w._enter_sail()
	s = w.player_ship
	var ds: Dictionary = w.DIVE_SITES[0]
	for d: Dictionary in w.DIVE_SITES:
		if Vector2(float(d.x) - s.global_position.x, float(d.z) - s.global_position.z).length() < Vector2(float(ds.x) - s.global_position.x, float(ds.z) - s.global_position.z).length():
			ds = d
	await sail_course(Vector3(float(ds.x), 0, float(ds.z)) + Vector3(30, 0, 0), str(ds.name), 3.0, 700.0)
	await _await_alive()
	w._enter_sail()
	s = w.player_ship
	s.sail_target = 0
	s.speed = 0.0
	s.anchored = true
	w._enter_deck(ShipLayout.gangway(s.prof, 1.0) - Vector3(0.8, 0, 0), -PI * 0.5)
	allow_swim = true
	await w._test_vault(1.0)
	await _wait(1.5)
	var ch: PlayerCharacter = w.character
	var deep := 0.0
	Input.action_press("crouch")
	Input.action_press("move_fwd")
	for i in 16:
		await _wait(0.5)
		deep = minf(deep, ch.global_position.y)
	_release_all()
	print("PT dive lvl=", ch.level, " deepest=", snappedf(deep, 0.1), " breath=", snappedf(ch.breath, 0.01))  # no-tr
	Input.action_press("jump")
	await _wait(4.0)
	Input.action_release("jump")
	await _wait(0.5)
	w.rescue_to_ship()
	allow_swim = false
	await _wait(0.5)


func _leg_sleep_end() -> void:
	if not _ok_ship():
		await _await_alive()
	w._enter_sail()
	var s: Ship = w.player_ship
	# Ngủ trên tàu (giường thuyền trưởng = _sleep), giờ nhảy 8 tiếng, máu đầy.
	var h0: float = float(w.daynight.get("hour"))
	w.character.hp = 20.0
	Game.sleep_ready = 0.0
	await w._sleep()
	await _wait(2.5)
	var h1: float = float(w.daynight.get("hour"))
	if absf(wrapf(h1 - h0 - 8.0, -12.0, 12.0)) > 0.6:
		flag("ngủ mà giờ không nhảy 8 tiếng (%.1f -> %.1f)" % [h0, h1])
	if w.character.hp < w.character.max_hp - 0.5:
		flag("ngủ dậy chưa đầy máu")
	print("PT end ship=", Game.current, " gold=", Game.gold, " story=", Game.quests.get("story"), " ruins=", Game.ruins.keys(), " legends=", Game.legends, " at ", _vstr(s.global_position))  # no-tr


## Gỡ lỗi: GM_PT_PROBE="x,z,tx,tz": đặt người ở (x, z), giữ W đi về (tx, tz) 20 giây, nửa giây nhảy một lần
## (GM_PT_PROBE_SPRINT=1: giữ Shift thay vì nhảy), in trạng thái mỗi 2 giây và báo khi nhân vật kẹt cứng.
## Gỡ lỗi: GM_PT_NPCS=1: dân đi dạo 10 phút game, đếm ai lún vào nhà / tường (hình chiếu chướng ngại của đảo).
func _npc_check() -> void:
	var list: Array = []
	for isl: Island in w.islands:
		for n: Node3D in isl.npcs:
			if is_instance_valid(n) and str(n.get("role")) == "villager":
				list.append([isl, n])
	w.test_speed = 8.0
	for k in 5:
		await _wait(120.0)
		var bad_n := 0
		var worst := ""
		for e: Array in list:
			var isl: Island = e[0]
			var n: Node3D = e[1]
			var g := n.global_position
			var dep := isl.obstacle_depth(g.x, g.z, 0.3)
			if dep > 0.25:
				bad_n += 1
				worst = "%s ở %s lún %.2f m (nhà %s)" % [n.get("display_name"), _vstr(g), dep, isl.def["id"]]
		print("PT npcs t=", int(t_game), " dân=", list.size(), " lún vào vật=", bad_n, " vd ", worst)  # no-tr
	w.test_speed = 1.0


func _probe(spec: String) -> void:
	var v := spec.split(",")
	var at := Vector3(float(v[0]), 0, float(v[1]))
	var to := Vector3(float(v[2]), 0, float(v[3]))
	w._enter_sail()
	w.mainland.prepare(at)
	at.y = w.terrain_height(at) + 1.0
	w.mode = 1
	w.character.set_active(true)
	var ch: PlayerCharacter = w.character
	ch.place(at, 0.0)
	await _wait(1.0)
	Input.action_press("move_fwd")
	var sprint := OS.get_environment("GM_PT_PROBE_SPRINT") != ""
	if sprint:
		Input.action_press("sprint")
	var frozen := 0
	var jumps := 0
	for i in 600:
		var d := to - ch.global_position
		ch.cam_yaw = atan2(-d.x, -d.z) + (0.6 if (i / 60) % 2 == 1 else 0.0)
		if i % 30 == 0 and not sprint:
			Input.action_press("jump")
			jumps += 1
		elif i % 30 == 3:
			Input.action_release("jump")
		var pa := ch.global_position
		await get_tree().physics_frame
		var moved := ch.global_position.distance_to(pa)
		if moved < 0.0005 and ch.velocity.length() > 0.5:
			frozen += 1
			if frozen == 20:
				print("PT FROZEN at ", ch.global_position, " vel=", ch.velocity, " floor=", ch.is_on_floor(), " wall=", ch.is_on_wall(), " ", _ground_probe(ch), " cols=", _cols(ch))  # no-tr
		else:
			frozen = 0
		if i % 60 == 0:
			print("PT probe i=", i, " ", _vstr(ch.global_position), " y=", snappedf(ch.global_position.y, 0.01), " vel=", ch.velocity.snapped(Vector3.ONE * 0.01), " floor=", ch.is_on_floor(), " lvl=", ch.level, " frozen=", frozen)  # no-tr
	Input.action_release("move_fwd")
