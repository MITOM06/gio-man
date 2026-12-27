extends Node
## GM_SCENE=dongtac: động tác tay của người chơi và lính (rút / tra kiếm, lấy súng, nạp đạn, mở rương, cạy khoá, việc
## vặt, người phố thấy kiếm trần). GM_PART chọn phần: kiem, sung, linh... (trống = lần lượt mọi phần nhẹ).
## In từng mục "DONGTAC <tên> ok=..." rồi "DONGTAC OK" / "DONGTAC FAIL [...]".
## Chụp ảnh nhiều khung: chạy có cửa sổ, thêm --fixed-fps 60 và GM_FILM=<thư mục>; mỗi động tác một tấm, cột = mỗi 0,1 s.

var w: Node
var ch: PlayerCharacter
var bad: Array = []
var cams: Array[SubViewport] = []
var cell := Vector2i(250, 350)
var out := ""
var on: Node3D                # người đang quay


static func run(world: Node) -> void:
	var t: Node = (load("res://tools/dongtac_test.gd") as Script).new()
	world.add_child(t)
	await t.call("go", world)


func ok(c: bool, tag: String, info := "") -> void:
	print("DONGTAC ", tag, " ok=", c, ("  (" + info + ")") if info != "" else "")
	if not c:
		bad.append(tag)


func go(world: Node) -> void:
	w = world
	ch = w.character
	on = ch
	out = OS.get_environment("GM_FILM")
	w._general_t = 1e9
	w._spawn_t = 1e9
	var parts := OS.get_environment("GM_PART")
	if parts == "":
		parts = "kiem,sung"
	await ashore()
	for p: String in parts.split(","):
		if has_method("p_" + p):
			await call("p_" + p)
		else:
			ok(false, "khong_co_phan_" + p)
	print("DONGTAC OK" if bad.is_empty() else "DONGTAC FAIL %s" % [bad])
	w.get_tree().quit()


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Bãi trống gần cảng, quay lưng ra biển.
func ashore() -> void:
	var isl: Island = w.islands[0]
	w._do_land({"type": "port", "island": isl})
	var tc := isl.surface_point(isl.town_center.x, isl.town_center.y)
	var sea := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
	ch.place(tc + sea * 30.0 + Vector3(0, 0.3, 0), atan2(sea.x, sea.z))
	await wait(1.2)


# ---------- Quay phim ----------

## views: [[góc quanh người (độ, 0 = trước mặt, 90 = bên trái người), cao, xa, fov], ...]
func shoot_from(views: Array) -> void:
	for c in cams:
		c.queue_free()
	cams.clear()
	if out == "":
		return
	for v: Array in views:
		var sv := SubViewport.new()
		sv.size = cell
		sv.world_3d = get_viewport().world_3d
		sv.msaa_3d = Viewport.MSAA_2X
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(sv)
		var cam := Camera3D.new()
		cam.fov = v[3]
		cam.far = 900.0
		sv.add_child(cam)
		cam.set_meta("v", v)
		cams.append(sv)
	_aim()


const ALL := [[12.0, 1.05, 4.6, 27.0], [92.0, 1.05, 4.6, 27.0], [190.0, 1.05, 4.6, 27.0]]


func _human() -> Human:
	return on.get("human")


func _aim() -> void:
	var h := _human()
	if h == null:
		return
	var yaw := h.global_rotation.y
	for sv in cams:
		var cam := sv.get_child(0) as Camera3D
		var v: Array = cam.get_meta("v")
		var a := yaw + deg_to_rad(v[0])
		var c := h.global_position + Vector3(0, v[1], 0)
		cam.global_position = c + Vector3(sin(a), 0.12, cos(a)) * float(v[2])
		cam.look_at(c)
		cam.current = true


## Quay secs giây, mỗi step giây một khung; each(t) gọi ở mỗi khung chụp.
func film(label: String, secs: float, each := Callable(), step := 0.1) -> void:
	if out == "":
		var t := 0.0
		while t < secs:
			if each.is_valid():
				each.call(t)
			await wait(step)
			t += step
		return
	var rows: Array = []
	var n := int(round(secs / step)) + 1
	for i in n:
		if each.is_valid():
			each.call(i * step)
		_aim()
		await RenderingServer.frame_post_draw
		var col: Array = []
		for sv in cams:
			col.append(sv.get_texture().get_image())
		rows.append(col)
		for j in maxi(1, int(round(step * 60.0))):
			await get_tree().process_frame
			_aim()
	const PER := 12
	for part in int(ceil(n / float(PER))):
		var m := mini(PER, n - part * PER)
		var img := Image.create(cell.x * m, cell.y * cams.size(), false, Image.FORMAT_RGB8)
		for i in m:
			for j in cams.size():
				var c: Image = rows[part * PER + i][j]
				c.convert(Image.FORMAT_RGB8)
				img.blit_rect(c, Rect2i(Vector2i.ZERO, cell), Vector2i(i * cell.x, j * cell.y))
		var f := "%s/%s%s.jpg" % [out, label, "" if n <= PER else "_%d" % (part + 1)]
		img.save_jpg(f, 0.86)
		print("DONGTAC ANH ", f)


func press(act: String, on_ := true) -> void:
	if on_:
		Input.action_press(act)
	else:
		Input.action_release(act)


# ---------- Kiếm ----------

func p_kiem() -> void:
	shoot_from(ALL)
	var h := ch.human
	ok(h.armed_now() == "none" and h.arms().gear != null, "luc_thuong_tay_khong")
	# Phím R.
	ch.toggle_blade()
	var t0 := Time.get_ticks_msec()
	var took := [0.0]
	await film("kiem_rut", 0.8, func(t: float) -> void:
		if took[0] == 0.0 and h.armed_now() == "sword" and not h.swapping():
			took[0] = maxf(t, 0.01))
	ok(h.armed_now() == "sword" and took[0] > 0.0 and took[0] <= 0.65, "phim_R_rut_kiem", "%.2f s" % took[0])
	await film("kiem_chem", 1.7, func(t: float) -> void:
		if ch._atk_t < 0.0 and t < 1.5:
			ch.stamina = 1.0
			ch.slash())
	await wait(CALM_WAIT)
	ok(h.armed_now() == "sword", "tu_tay_rut_thi_khong_tu_tra")
	ch.toggle_blade()
	await film("kiem_tra", 1.0)
	ok(h.armed_now() == "none" and not h.swapping(), "phim_R_tra_kiem")
	# Bấm chuột: rút trước, bấm tiếp thì chém liền.
	var st := ch.stamina
	ch.slash()
	ok(ch._atk_t < 0.0 and h.weapon == "sword", "bam_lan_dau_chi_rut")
	await wait(0.12)
	ch.slash()
	await film("kiem_rut_roi_chem", 1.2)
	ok(ch.stamina < st, "bam_tiep_chem_lien")
	# Địch áp sát: rút chém một nhịp.
	ch.armed = false
	await wait(1.2)
	var fwd := ch.facing_dir()
	var foe := Fighter.spawn(w, w, ch.global_position + fwd * 1.7, "enemy", "pirate")
	foe.hp = 500.0
	foe.max_hp = 500.0
	foe.state = "combat"
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	await wait(0.2)
	ch.slash()
	ok(ch._atk_t >= 0.0, "dich_sat_rut_chem_luon")
	await film("kiem_rut_chem", 0.9)
	ok(foe.hp < 500.0, "rut_chem_trung", "máu %d" % int(foe.hp))
	w.combatants.erase(foe)
	foe.queue_free()
	await wait(PlayerCharacter.CALM_T + 1.4)
	ok(h.armed_now() == "none", "yen_thi_tu_tra")
	print("t ", Time.get_ticks_msec() - t0)  # no-tr


const CALM_WAIT := 9.0


# ---------- Súng ----------

func p_sung() -> void:
	shoot_from(ALL)
	var h := ch.human
	Game.arms_owned = Weapons.MELEE_ORDER + Weapons.GUN_ORDER
	var only := OS.get_environment("GM_GUN")
	for id: String in Weapons.GUN_ORDER:
		if only != "" and id != only:
			continue
		w.equip_weapon(id)
		ch.reload_t = 0.0
		ch.armed = false
		await wait(1.0)
		press("aim")
		await film("sung_%s_ngam" % id, 0.7)
		ok(h.armed_now() == "pistol", id + "_ngam_lay_sung")
		ch.trigger()
		ok(ch.reload_t > 0.0, id + "_ban")
		var full := ch.reload_full
		var t := [0.0]
		var done := [0.0]
		await film("sung_%s_nap" % id, full + 0.3, func(tt: float) -> void:
			t[0] = tt
			if ch.reload_t <= 0.0 and done[0] == 0.0:
				done[0] = tt, 0.2)
		ok(done[0] > 0.0 and absf(done[0] - full) < 0.45, id + "_nap_dung_gio", "%.1f / %.1f s" % [done[0], full])
		# Bị ngắt giữa chừng rồi làm tiếp.
		ch.trigger()
		await wait(full * 0.55)
		press("aim", false)
		var left0 := ch.reload_t
		ch.cam_yaw = ch.yaw + PI
		press("move_fwd")
		press("sprint")
		await film("sung_%s_ngat" % id, 0.9)
		var left1 := ch.reload_t
		press("sprint", false)
		press("move_fwd", false)
		ok(left1 > 0.0 and left0 - left1 < 0.3, id + "_chay_thi_ngung_nap", "%.2f -> %.2f" % [left0, left1])
		await film("sung_%s_nap_tiep" % id, left1 + 3.0, Callable(), 0.2)
		ok(ch.reload_t <= 0.0 and h.armed_now() == "none", id + "_dung_lai_nap_not_roi_cat")
	w.equip_weapon("sung_ngan")


# ---------- Lính ----------

func _foe(at: Vector3, who: String, gun := "") -> Fighter:
	var f := Fighter.spawn(w, w, at, "enemy", who)
	f.hp = 400.0
	f.max_hp = 400.0
	f.damage = 0.0
	if gun != "":
		f.has_pistol = true
		f.human.set_arms("kiem_cong", gun)
	f.rotation.y = ch.yaw + PI
	return f


func _drop(f: Fighter) -> void:
	on = ch
	w.combatants.erase(f)
	f.queue_free()


func p_linh() -> void:
	shoot_from([[14.0, 1.05, 4.6, 27.0], [88.0, 1.05, 4.6, 27.0], [200.0, 1.05, 4.6, 27.0]])
	ch.max_hp = 1e6
	ch.hp = 1e6
	var f := _foe(ch.global_position + ch.facing_dir() * 4.0, "guard")
	f.has_pistol = false
	on = f
	await wait(0.6)
	ok(f.human.armed_now() == "none", "linh_yen_kiem_trong_vo")
	f.alert(ch, false)
	await film("linh_bao_dong", 1.1)
	ok(f.human.armed_now() == "sword", "linh_bao_dong_rut_kiem")
	await film("linh_danh", 2.2)
	f.state = "idle"
	f._target = null
	f.meter = 0.0
	f.human.set_weapon("none")
	f.process_mode = Node.PROCESS_MODE_DISABLED
	f.human.process_mode = Node.PROCESS_MODE_ALWAYS
	f.human.play(Human.A_IDLE)
	await film("linh_yen_tra_kiem", 1.1)
	ok(f.human.armed_now() == "none", "linh_yen_tra_kiem")
	f.process_mode = Node.PROCESS_MODE_INHERIT
	f.human.process_mode = Node.PROCESS_MODE_INHERIT
	f.alert(ch, false)
	await wait(0.9)
	f.hurt(9999.0, ch, "sword")
	await film("linh_chet_roi_kiem", 1.6)
	ok(f.human.armed_now() == "none" and f.human.arms().gone_melee, "linh_chet_roi_kiem")
	_drop(f)
	for gun: String in ["sung_ngan", "sung_truong"]:
		var g := _foe(ch.global_position + ch.facing_dir() * 14.0, "guard", gun)
		on = g
		await wait(0.4)
		g.alert(ch, false)
		g._shoot_cd = 0.0
		await film("linh_%s_ban" % gun, 1.9)
		ok(not g._loaded, gun + "_linh_ban")
		var t := [0.0]
		await film("linh_%s_nap" % gun, float(Weapons.GUNS[gun].reload) + 0.8, func(tt: float) -> void:
			if g._loaded and t[0] == 0.0:
				t[0] = tt, 0.2)
		ok(g._loaded, gun + "_linh_nap", "%.1f s" % t[0])
		_drop(g)
