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
	var own := OS.get_environment("GM_VIEW")        # góc riêng để soi gần: "độ,cao,xa,fov;..."
	if own != "":
		views = []
		for v: String in own.split(";"):
			views.append(Array(v.split_floats(",")))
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
	if not cams.is_empty():
		h.visible = true          # camera của game áp sát tường thì tự ẩn nhân vật; quay phim vẫn phải thấy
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
	var pr := [Fighter.parry_chance, Fighter.parry_boss]
	Fighter.parry_chance = 0.0    # đây thử nhát chém có tới không, không thử đỡ đòn
	Fighter.parry_boss = 0.0
	await wait(0.2)
	ch.slash()
	ok(ch._atk_t >= 0.0, "dich_sat_rut_chem_luon")
	await film("kiem_rut_chem", 0.9)
	ok(foe.hp < 500.0, "rut_chem_trung", "máu %d" % int(foe.hp))
	Fighter.parry_chance = pr[0]
	Fighter.parry_boss = pr[1]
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
		_calm()
		await film("sung_%s_nap_tiep" % id, left1 + 3.0, Callable(), 0.2)
		ok(ch.reload_t <= 0.0 and h.armed_now() == "none", id + "_dung_lai_nap_not_roi_cat")
	w.equip_weapon("sung_ngan")


## Bắn giữa phố thì lính kéo tới; địch ở sát thì (đúng luật) chưa cúi xuống nạp, nên dọn đi trước khi xem nạp nốt.
func _calm() -> void:
	for f_v: Variant in (w.combatants as Array).duplicate():
		if is_instance_valid(f_v) and f_v is Fighter and (f_v as Fighter).team == "enemy":
			_drop(f_v)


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


# ---------- Rương, việc vặt, cạy khoá ----------

func _chest_at(p: Vector3, yaw: float) -> Node3D:
	var n := Island.chest_node()
	n.scale = Vector3.ONE * 1.1
	n.rotation.y = yaw
	w.add_child(n)
	n.global_position = p
	return n


func p_ruong() -> void:
	shoot_from([[62.0, 0.75, 4.6, 27.0], [92.0, 0.75, 4.6, 27.0], [215.0, 0.75, 4.6, 27.0]])
	var f := ch.facing_dir()
	var floor_y := ch.global_position.y
	var at := ch.global_position + f * 2.0
	# Đứng trước mặt rương.
	var n := _chest_at(Vector3(at.x, floor_y, at.z), ch.yaw + PI)
	var got := [0]
	var bump := func() -> void: got[0] += 1
	ch.deed.start("ruong", {"node": n}, bump)
	await film("ruong_mo", 4.2)
	ok(got[0] == 1 and ChestAct.angle(n) < -1.6, "mo_ruong", "nắp %.2f" % ChestAct.angle(n))
	ok(not ch.deed.on, "mo_ruong_xong_thi_thoi")
	n.queue_free()
	# Đứng sau lưng rương: phải đi vòng ra trước.
	await wait(0.3)
	at = ch.global_position + ch.facing_dir() * 1.5
	n = _chest_at(Vector3(at.x, floor_y, at.z), ch.yaw)
	ch.deed.start("ruong", {"node": n}, bump)
	var t := 0.0
	while ch.deed.on and not ch.deed.acting and t < 4.0:
		await wait(0.05)
		t += 0.05
	var side := (ch.global_position - n.global_position).normalized().dot(n.global_basis.z.normalized())
	ok(ch.deed.acting and side > 0.9, "di_vong_ra_truoc_ruong", "%.1f s" % t)
	# Bị đánh giữa chừng: bỏ dở, chưa được vàng, nắp sập lại.
	await wait(1.15)
	ok(ChestAct.angle(n) < -0.2, "nap_dang_len_theo_tay", "%.2f" % ChestAct.angle(n))
	ch.hurt(1.0, null, "sword")
	ok(not ch.deed.on and got[0] == 1, "bi_danh_thi_ngat")
	await film("ruong_bi_danh", 0.8)
	ok(ChestAct.angle(n) > -0.05, "nap_sap_lai", "%.2f" % ChestAct.angle(n))
	n.queue_free()


func p_viec() -> void:
	shoot_from([[20.0, 0.9, 4.6, 27.0], [100.0, 0.9, 4.6, 27.0]])
	var only := OS.get_environment("GM_GUN")
	for row: Array in [["nhat", 0.05, "tui_tien"], ["nhat", 0.85, "tui_tien"], ["cua", 1.0, ""], ["den", 1.0, ""], ["keo", 1.1, ""], ["xoay", 1.1, ""], ["go", 1.45, ""], ["doc", 1.4, ""], ["tien", 1.1, ""], ["lam", 0.2, ""], ["dao", 0.05, ""], ["uong", 1.0, ""]]:
		if only != "" and row[0] != only:
			continue
		var got := [0]
		var mark := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.025
		sp.height = 0.05
		mark.mesh = sp
		mark.material_override = GeoKit.flat("dt_mark", Color(1, 0.1, 0.1), 0.5)
		w.add_child(mark)
		var at := ch.global_position + ch.facing_dir() * 0.8 + Vector3(0, float(row[1]), 0)
		mark.global_position = at
		var opt := {"at": at}
		if row[2] != "":
			opt["prop"] = row[2]
		ch.deed.start(row[0], opt, func() -> void: got[0] += 1)
		await film("viec_%s_%d" % [row[0], int(float(row[1]) * 100.0)], 3.4 if row[0] == "dao" else (2.6 if row[0] in ["lam", "uong"] else 1.9))
		ok(got[0] == 1 and not ch.deed.on, "viec_" + str(row[0]))
		mark.queue_free()
		await wait(0.25)


func p_hoi() -> void:
	shoot_from([[-25.0, 0.95, 4.2, 27.0], [35.0, 0.95, 4.2, 27.0]])
	Game.kit["bang"] = 3
	Game.kit["thuoc"] = 0
	ch.hp = ch.max_hp * 0.8
	var why := ch.use_heal()
	await film("hoi_bang", 2.0)
	ok(why == "" and Game.kit["bang"] == 2, "bang_bo", why)
	Game.kit["bang"] = 0
	Game.kit["thuoc"] = 2
	ch.hp = ch.max_hp * 0.3
	ch.use_heal()
	await film("hoi_thuoc", 3.4, Callable(), 0.2)
	ok(Game.kit["thuoc"] == 1, "uong_thuoc")


func p_khoa() -> void:
	shoot_from([[70.0, 0.80, 3.4, 27.0], [92.0, 0.75, 4.2, 27.0], [208.0, 1.15, 3.0, 27.0]])
	# Một cánh cửa giả.
	var f := ch.facing_dir()
	var door := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 2.0, 0.06)
	door.mesh = bm
	door.material_override = GeoKit.flat("dt_door", Color(0.32, 0.22, 0.14), 0.9)
	w.add_child(door)
	door.rotation.y = ch.yaw
	door.global_position = ch.global_position + f * 1.6 + Vector3(0, 1.0, 0)
	var lock := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.03
	cm.height = 0.012
	lock.mesh = cm
	lock.material_override = GeoKit.flat("dt_lock", Color(0.7, 0.55, 0.25), 0.4, 0.8)
	w.add_child(lock)
	var at := door.global_position + Vector3(0, -0.02, 0) - f * 0.036 + f.cross(Vector3.UP) * 0.38
	lock.global_position = at
	lock.global_basis = Basis(Quaternion(Vector3.UP, -f))
	var r := {"done": 0, "stop": 0}
	ch.deed.pick_lock(at, -f, 3.0, func() -> void: r.done += 1, func() -> void: r.stop += 1)
	await wait(2.2)
	var p0 := ch.deed.progress
	await film("khoa_cay", 4.6, Callable(), 0.2)
	ok(p0 > 0.05 and p0 < 1.0, "tien_do_tang", "%.2f" % p0)
	ok(r.done == 1 and r.stop == 0 and not ch.deed.on, "cay_xong")
	await wait(0.4)
	ch.deed.pick_lock(at, -f, 3.0, func() -> void: r.done += 1, func() -> void: r.stop += 1)
	await wait(2.0)
	ch.deed.stop()
	ok(r.done == 1 and r.stop == 1 and not ch.deed.on, "bo_do_duoc")
	await wait(0.4)
	door.queue_free()
	lock.queue_free()


# ---------- Đấu kiếm, chỗ đeo, phố ----------

func p_danh() -> void:
	shoot_from([[30.0, 1.0, 5.2, 27.0], [88.0, 1.0, 5.2, 27.0], [205.0, 1.0, 5.2, 27.0]])
	ch.max_hp = 1e6
	ch.hp = 1e6
	var f := _foe(ch.global_position + ch.facing_dir() * 1.7, "pirate")
	f.has_pistol = false
	f.hp = 1e5
	f.max_hp = 1e5
	f.alert(ch, false)
	ch.toggle_blade()
	await wait(0.7)
	Fighter.parry_chance = 0.0
	f._atk_cd = 9.0
	var y0 := [9.0]
	var hp0 := f.hp
	await film("danh_combo", 2.3, func(_t: float) -> void:
		f._atk_cd = 9.0
		y0[0] = minf(y0[0], ch.human.act._hips_now.y)
		ch.stamina = 1.0
		if ch._atk_t < 0.0:
			ch.attack())
	ok(f.hp < hp0 - 60.0, "chem_trung", "máu -%d" % int(hp0 - f.hp))
	ok(y0[0] < -0.02, "don_trong_tam", "hông %.3f m" % y0[0])
	ok(ch.human.act.look.distance_to(f.global_position + Vector3(0, 1.5, 0)) < 1.0, "mat_nhin_doi_thu")
	await wait(0.8)
	ok(ch.human.act._hips_now.length() < 0.01 and ch.human.act._lean_now.length() < 0.02, "het_don_thi_ve_dang")
	# Đỡ đòn của địch.
	press("block")
	f._atk_cd = 0.0
	await film("danh_do", 2.3, func(_t: float) -> void: f._atk_cd = minf(f._atk_cd, 0.05))
	press("block", false)
	ok(ch.hp > 1e6 - 40.0, "do_duoc", "mất %d" % int(1e6 - ch.hp))
	Fighter.parry_chance = 0.25
	_drop(f)


func p_deo() -> void:
	ok(ArmsRig.clean_wear(null) == {"kiem": "hong", "sung": "nguc"} and ArmsRig.clean_wear({"kiem": 3, "sung": "that_lung", "x": 1}) == {"kiem": "hong", "sung": "that_lung"}, "loc_cho_deo_trong_file_luu")
	shoot_from([[14.0, 1.1, 4.4, 27.0], [92.0, 1.1, 4.4, 27.0], [195.0, 1.1, 4.4, 27.0]])
	var h := ch.human
	for row: Array in [["kiem_dai", "lung", "that_lung"], ["riu", "lung", "that_lung"], ["kiem_dai", "hong", "nguc"]]:
		w.set_wear("kiem", row[1])
		w.set_wear("sung", row[2])
		h.set_arms(row[0], "sung_ngan")
		Game.melee = row[0]
		ok(h.rig.slot == row[1], "deo_%s_%s" % [row[0], row[1]])
		await wait(0.3)
		if ch.armed:
			ch.toggle_blade()
			await wait(1.2)
		ch.toggle_blade()
		await film("deo_%s_%s_rut" % [row[0], row[1]], 0.8)
		ok(h.armed_now() == "sword", "rut_%s_%s" % [row[0], row[1]])
		ch.toggle_blade()
		await film("deo_%s_%s_tra" % [row[0], row[1]], 1.1)
		ok(h.armed_now() == "none", "tra_%s_%s" % [row[0], row[1]])
	w.set_wear("sung", "that_lung")
	await wait(0.2)
	press("aim")
	await film("deo_sung_that_lung", 0.9)
	press("aim", false)
	await wait(0.8)
	# Lưu rồi nạp lại (không ghi file): chỗ đeo còn nguyên; save cũ chưa có trường này thì về mặc định.
	w.set_wear("kiem", "lung")
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.save_data()))
	w.set_wear("kiem", "hong")
	Game.apply_save(d)
	ok(Game.wear == {"kiem": "lung", "sung": "that_lung"}, "luu_nap_cho_deo")
	d.erase("wear")
	Game.apply_save(d)
	ok(Game.wear == ArmsRig.clean_wear(null), "save_cu_ve_mac_dinh")


## Ngồi mà vẫn đeo kiếm: vỏ ngả nằm ra sau, không đâm xuống ghế / đất.
func p_ngoi() -> void:
	shoot_from([[60.0, 0.8, 4.0, 27.0], [100.0, 0.8, 4.0, 27.0], [200.0, 0.8, 4.0, 27.0]])
	var h := ch.human
	ch.set_physics_process(false)
	for id: String in ["kiem_cong", "kiem_dai"]:
		h.set_arms(id, "sung_ngan")
		h.play(Human.A_SIT, 0.3)
		await film("ngoi_%s" % id, 1.1)
		ok(h.rig.seated > 0.95, "vo_nga_%s" % id)
		h.play(Human.A_IDLE, 0.2)
		await wait(0.6)
		ok(h.rig.seated < 0.05, "vo_dung_%s" % id)
	ch.set_physics_process(true)


## Đang cầm kiếm trần mà xuống nước: tự tra vào vỏ rồi mới bơi.
func p_boi() -> void:
	shoot_from([[60.0, 1.0, 4.6, 30.0], [150.0, 1.0, 4.6, 30.0]])
	if ch.human.armed_now() != "sword":
		ch.toggle_blade()
		await wait(1.0)
	ok(ch.human.armed_now() == "sword", "cam_kiem_truoc_khi_xuong_nuoc")
	var isl: Island = w.islands[0]
	var sea := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
	var at := isl.global_position + sea * (isl.extent(isl.port_dir) + 40.0)
	ch.enter_water(Vector3(at.x, 0.0, at.z), 0.0)
	await film("boi_tra_kiem", 1.1)
	ok(ch.level == "swim" and ch.human.armed_now() == "none" and not ch.armed, "boi_tay_khong")


func p_pho() -> void:
	shoot_from([[20.0, 1.0, 7.0, 34.0], [90.0, 1.0, 7.0, 34.0]])
	var cr: Crowd = null
	for c_v: Crowd in w.crowds:
		if c_v.isl == w.islands[0]:
			cr = c_v
	await wait(0.6)
	var who: Crowd.Citizen = null
	var gd: Crowd.Citizen = null
	for c: Crowd.Citizen in cr.people:
		if c.kind == "walker" and who == null and cr._on_pier(c.global_position.x, c.global_position.z) == false:
			who = c
		if c.kind == "guard" and gd == null:
			gd = c
	Game.notoriety = 0.0
	var spot := func(c: Crowd.Citizen, d: float) -> void:
		var dir := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
		var p := c.global_position + dir * d
		ch.place(Vector3(p.x, cr.ground_y(p.x, p.z) + 0.1, p.z), atan2(-dir.x, -dir.z))
	spot.call(who, 2.4)
	await wait(0.4)
	ok(who.wary <= 0.0, "tay_khong_thi_dan_khong_so")
	ch.toggle_blade()
	on = who
	var d0 := who.global_position.distance_to(ch.global_position)
	await film("pho_dan_lui", 2.3, Callable(), 0.2)
	var d1 := who.global_position.distance_to(ch.global_position)
	ok(who.wary > 0.0 and d1 > minf(d0 + 0.5, 3.6), "dan_lui_ra", "%.1f → %.1f m" % [d0, d1])
	spot.call(gd, 6.0)
	BladeFear._warn_ms = -99999
	on = gd
	await film("pho_linh_nhac", 4.4, Callable(), 0.4)
	ok(BladeFear._warn_ms > 0 and is_instance_valid(gd), "linh_nhac_cat_kiem")
	ch.toggle_blade()
	await wait(1.5)
	ok(gd.wary <= 0.0 and Game.notoriety == 0.0 and cr.guards_fighting.is_empty(), "cat_kiem_thi_thoi_khong_truy_na")
	on = ch


# ---------- Vật thật trong game (đi qua phím F) ----------

## Lòng bàn tay phải (toàn cục).
func _palm_r() -> Vector3:
	var a := ch.human.act       # đọc thẳng xương ngoài lượt tính dáng thì chỉ thấy animation gốc, chưa có IK
	if a == null or not a._solved:
		return Vector3.INF
	return ch.human.skeleton.global_transform * (a._chest * a._hand_r) * Vector3(-HumanAct.PALM, HumanAct.WRIST, 0)


func _press_f(want: String, tag: String, label: String, secs: float, step := 0.2, each := Callable()) -> bool:
	w._update_foot()
	var got := str(w._foot_opt.get("type", "không"))
	ok(got == want, tag + "_nut_F", got)  # no-tr
	if got != want:
		return false
	w._interact()
	ok(ch.deed.on, tag + "_co_dien")
	await film(label, secs, each, step)
	return true


func p_that() -> void:
	shoot_from([[60.0, 0.8, 4.8, 30.0], [150.0, 0.8, 4.8, 30.0]])
	# Rương trên đảo.
	var isl: Island = null
	for i: Island in w.islands:
		if isl == null and not i.chests.is_empty() and not i.deferred:
			isl = i
	var c: Dictionary = isl.chests[0]
	var n: Node3D = c["node"]
	w._land_island = isl
	var p := n.global_position + n.global_basis.z.normalized() * 1.6 + n.global_basis.x.normalized() * 0.5
	ch.place(isl.surface_point(p.x - isl.global_position.x, p.z - isl.global_position.z) + Vector3(0, 0.2, 0), 0.0)
	await wait(0.6)
	w._land_island = isl
	var g0 := Game.gold
	if await _press_f("chest", "ruong_dao", "that_ruong_dao", 4.6):
		ok(Game.gold > g0 and is_instance_valid(n) and ChestAct.angle(n) < -1.6 and Game.chests_opened.has(c["id"]), "ruong_dao_xong", "+%d" % (Game.gold - g0))
		w._update_foot()
		ok(str(w._foot_opt.get("type", "")) != "chest", "ruong_da_mo_thi_het_nut_F")
	# Rương dưới đáy biển.
	for site: Node in w.dive_sites:
		var chs: Array = site.get("chests")
		if chs.is_empty():
			continue
		var cn: Node3D = chs[0]["node"]
		var side := cn.global_basis.z.normalized()
		var at := cn.global_position + side * 1.7 + Vector3(0, 0.4, 0)
		ch.enter_water(Vector3(at.x, -1.0, at.z), 0.0)
		press("crouch")
		await wait(0.4)
		ch.global_position = at
		await wait(0.5)
		g0 = Game.gold
		ok(ch.level == "swim" and ch.underwater, "dang_lan")
		if await _press_f("sea_chest", "ruong_bien", "that_ruong_bien", 4.6):
			ok(Game.gold > g0 and ChestAct.angle(cn) < -1.6, "ruong_bien_xong", "+%d" % (Game.gold - g0))
			ok(ch.level == "swim" and not ch.deed.on, "lan_tiep_duoc")
		press("crouch", false)
		break
	await p_cua()


func p_cua() -> void:
	shoot_from([[140.0, 1.1, 2.6, 40.0], [215.0, 1.1, 2.6, 40.0]])
	# Cửa khoang thuyền trưởng (thuyền nhỏ không có khoang).
	Game.current = "long_vuong"
	w.refresh_player_ship()
	await wait(1.0)
	var s: Ship = w.player_ship
	var cb := ShipLayout.cabin(s.prof)
	if cb.is_empty():
		print("DONGTAC thuyền này không có khoang, bỏ qua cửa")  # no-tr
		return
	var zq := float(cb.z0) - 1.1
	w._enter_deck(Vector3(0.3, ShipLayout.floor_y(s.prof, 0.3, zq), zq), 0.0)
	await wait(0.8)
	var was := s.door_wanted("cabin")
	var near := [9.0]
	var touch := func(_t: float) -> void:
		if s.doors["cabin"].open < 0.05:      # tàu dập dềnh: hỏi lại chỗ tay nắm từng khung
			near[0] = minf(near[0], _palm_r().distance_to(s.door_grip("cabin", ch.global_position).pt))
	if await _press_f("door", "cua_khoang", "that_cua", 2.4, 0.1, touch):
		ok(near[0] < 0.12, "tay_cham_tay_nam", "%.3f m" % near[0])
		ok(s.door_wanted("cabin") != was, "cua_mo")


## Cửa hai cánh của nhà lớn (toà thị chính, nhà thờ...): từ ngoài nắm vòng sắt đẩy vào, từ trong nắm vòng kéo ra.
func p_cuanha() -> void:
	shoot_from([[140.0, 1.1, 2.8, 40.0], [215.0, 1.1, 2.8, 40.0]])
	var e: Dictionary = (w.halls as Halls).places[0]
	var d: Dictionary = e["doors"][0]
	var xf: Transform3D = e["xf"]
	for side: float in [1.0, -1.0]:
		var at := xf * Vector3(float(d["x"]) + 0.25, 0.3, float(d["zi"]) + side * 1.7)
		var to := xf.basis.z * -side
		ch.place(at, atan2(to.x, to.z))
		await wait(1.2)
		var near := [9.0]
		var touch := func(_t: float) -> void:
			if float(d["a"]) < 0.03:
				var l: Vector3 = (e["inv"] as Transform3D) * ch.global_position
				near[0] = minf(near[0], _palm_r().distance_to((w.halls as Halls)._grip(e, d, l, false).pt))
		var tag := "nha_ngoai" if side > 0.0 else "nha_trong"
		if await _press_f("act", tag, "that_" + tag, 2.4, 0.1, touch):
			ok(near[0] < 0.12, tag + "_tay_cham_vong", "%.3f m" % near[0])
			ok(float(d["want"]) > 0.5, tag + "_mo")
		await wait(1.0)
		(w.halls as Halls).set_door(e, false)
		ch.place(xf * Vector3(float(d["x"]), 0.3, float(d["zi"]) + side * 4.0), 0.0)
		await wait(2.0)


## Giá của lớp động tác giữa trận áp mạn đông nhất: đo mỗi khung mô phỏng (chạy --headless --fixed-fps 60), xen kẽ
## bật / tắt lớp động tác trong cùng một trận nên máy bận hay rảnh cũng so được.
func p_tai() -> void:
	Game.current = "long_vuong"
	w.refresh_player_ship()
	w._enter_sail()
	for e_v: Variant in (w.enemies as Array).duplicate():
		(e_v as Node).queue_free()
	w.enemies.clear()
	var sh: Ship = w.player_ship
	sh.global_position = Vector3(600, 0, -1200)
	sh.rotation.y = 0.0
	sh.anchored = false
	var foe: Ship = w.spawn_boss("suong_ma")
	foe.global_position = sh.global_position + Vector3(sh.half_beam + foe.half_beam + 6.0, 0, 0)
	foe.rotation.y = 0.0
	foe.hp = foe.max_hp * 0.3
	await wait(1.0)
	w._board_opt = w._find_board_target()
	if w._board_opt == null:
		ok(false, "ap_man")
		return
	w._start_boarding(w._board_opt)
	await wait(4.0)
	var near0 := HumanAct.NEAR
	var sway0 := Human.SWAY_R
	var sum := {true: 0.0, false: 0.0}
	var worst := {true: 0.0, false: 0.0}
	for r in 10:
		var with := r % 2 == 0
		HumanAct.NEAR = near0 if with else 0.0
		Human.SWAY_R = sway0 if with else 0.0
		if not with:
			for f_v: Variant in w.combatants:
				if is_instance_valid(f_v) and f_v is Fighter and (f_v as Fighter).human.act != null:
					var h := (f_v as Fighter).human
					h.swap_now()
					h.drop_act()
					h.acts().sway(false)
		await wait(0.6)
		var busy := 0
		var awake := 0
		var all: Array[float] = []
		for i in 60:
			var t0 := Time.get_ticks_usec()
			await get_tree().process_frame
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			sum[with] += ms
			all.append(ms)
			worst[with] = maxf(worst[with], ms)
		all.sort()
		for f_v: Variant in w.combatants:
			if is_instance_valid(f_v) and f_v is Fighter and (f_v as Fighter).human.act != null:
				busy += int((f_v as Fighter).human.act.busy())
				awake += int((f_v as Fighter).human.act.pose.active)
		print("DONGTAC tai luot=", r, " dong_tac=", with, " nguoi=", w.combatants.size(), " dien=", busy, " thuc=", awake, " ms/khung giua=%.2f" % all[30])  # no-tr
	HumanAct.NEAR = near0
	Human.SWAY_R = sway0
	print("DONGTAC tai ms/khung bat=%.2f tat=%.2f  lau nhat bat=%.1f tat=%.1f" % [sum[true] / 300.0, sum[false] / 300.0, worst[true], worst[false]])  # no-tr
