extends Node
## GM_SCENE=kho: kho vũ khí (AQ6). F trước giá mở bảng, đổi món thì người và giá đổi theo, lưu / nạp giữ nguyên, phím 1 / 2
## chỉ rút / cất món đang mang, mua ở cảng hỏi mang luôn hay gửi về kho, giá ở căn cứ. GM_SHIP: danh sách tàu cách nhau
## dấu phẩy. Có GM_SHOT thì chụp từng tàu, bảng kho, giá ở căn cứ.

var w: Node
var ch: PlayerCharacter
var bad := 0


static func run(world: Node) -> void:
	var t: Node = (load("res://tools/kho_test.gd") as Script).new()
	world.add_child(t)
	await t.call("go", world)


func ok(c: bool, tag: String) -> void:
	if not c:
		bad += 1
	print("KHO ", "OK   " if c else "FAIL ", tag)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func key(code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func tap(code: Key) -> void:
	key(code)
	await get_tree().process_frame
	key(code, false)
	await get_tree().process_frame


## Đứng trước giá, mặt nhìn vào giá.
func stand(s: Ship) -> void:
	var a: Dictionary = s.built.armory
	ch.enter_ship(s, a.stand, "deck" if int(a.level) == 0 else "hold", PI * 0.5)
	ch.cam_yaw = ch.yaw
	await wait(0.7)


func go(world: Node) -> void:
	w = world
	ch = w.character
	w._general_t = 1e9
	w._spawn_t = 1e9
	Game.add_gold(999999)
	w._test_ship()
	await wait(0.5)
	var ships := OS.get_environment("GM_SHIP")
	for id: String in (ships if ships != "" else "thuyen_chai,bao_tap").split(","):
		if Game.current != id:
			w.shop_buy(id)
			await wait(0.6)
		await one_ship(id)
	await keys()
	await shop()
	await home()
	print("KHO OK" if bad == 0 else "KHO FAIL %d" % bad)
	get_tree().quit()


func one_ship(id: String) -> void:
	var s: Ship = w.player_ship
	w._enter_deck(ShipLayout.helm_pos(s.prof), 0.0)
	Game.arms_owned = Weapons.MELEE_ORDER + Weapons.GUN_ORDER
	w.equip_weapon("kiem_cong")
	w.equip_weapon("sung_ngan")
	await stand(s)
	var arm: Armory = s.armory
	ok(arm != null and arm.mine, id + " co_kho")
	ok(arm.hanging().size() == Weapons.MELEE_ORDER.size() + Weapons.GUN_ORDER.size() - 2 and not arm.hanging().has("kiem_cong") and not arm.hanging().has("sung_ngan"), "%s gia_treo_dung_mon %s" % [id, arm.hanging()])
	ok(str(w._foot_opt.get("text", "")) == Loc.t("[F] Mở kho vũ khí"), "%s goi_y_F '%s'" % [id, w._foot_opt.get("text", "")])
	await w._shot(id + "_sau_lung")
	if OS.get_environment("GM_SHOT") != "":
		await rack_shot(s, id)
	await tap(KEY_F)
	await wait(0.3)
	ok(w.hud.modal == "armory", id + " F_mo_bang")
	var p: ArmoryPanel = w.hud._armory
	p.look_at_item("riu")
	await wait(0.3)
	ok(Game.melee == "kiem_cong", id + " ngam_chua_doi")
	await w._shot(id + "_bang")
	await tap(KEY_F)
	p.look_at_item("sung_truong")
	p.take()
	await wait(0.6)
	await w._shot(id + "_bang2")
	ok(Game.melee == "riu" and Game.gun == "sung_truong", id + " doi_mon")
	ok(ch.human.melee_id == "riu" and ch.human.gun_id == "sung_truong", id + " tren_nguoi_doi_theo")
	ok(arm.hanging().has("kiem_cong") and arm.hanging().has("sung_ngan") and not arm.hanging().has("riu") and not arm.hanging().has("sung_truong"), id + " gia_doi_theo")
	await tap(KEY_ESCAPE)
	await wait(0.2)
	ok(w.hud.modal == "", id + " esc_dong")
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.save_data()))
	Game.melee = "dao"
	Game.gun = "sung_loe"
	Game.apply_save(d)
	ok(Game.melee == "riu" and Game.gun == "sung_truong" and Game.arms_owned.size() == Weapons.MELEE_ORDER.size() + Weapons.GUN_ORDER.size(), id + " luu_nap")
	await w._shot(id + "_doi_xong")


func rack_shot(s: Ship, id: String) -> void:
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 60.0
	cam.near = 0.05
	var old := get_viewport().get_camera_3d()
	var a: Dictionary = s.built.armory
	w.hud.visible = false
	ch.visible = false
	cam.current = true
	for v: Array in [["gia", Vector3(-2.05, 1.35, 0.0)], ["gia_cheo", Vector3(-1.6, 1.6, -1.5)], ["phong", Vector3(-2.9, 1.75, 2.6)]]:
		cam.global_position = s.visual.to_global((a.pos as Vector3) + v[1])
		cam.look_at(s.visual.to_global((a.pos as Vector3) + Vector3(-0.1, 0.95, 0)))
		await wait(0.3)
		await w._shot(id + "_" + str(v[0]))
	old.current = true
	ch.visible = true
	w.hud.visible = true
	cam.queue_free()


## Phím 1 / 2 rút, cất đúng món đang mang.
func keys() -> void:
	var s: Ship = w.player_ship
	w._enter_deck(ShipLayout.helm_pos(s.prof) + Vector3(1.2, 0, -1.5), 0.0)
	await wait(0.4)
	w.hud.set_help(true)
	await w._shot("huong_dan")
	w.hud.set_help(false)
	for g: String in ["sung_ngan", "sung_truong"]:
		w.equip_weapon("kiem_cong")
		w.equip_weapon(g)
		ch.reload_t = 0.0
		await wait(1.0)
		var seq: Array = []
		for k: Key in [KEY_1, KEY_1, KEY_2, KEY_1, KEY_2, KEY_2]:
			await tap(k)
			await wait(1.9)
			seq.append(ch.human.armed_now())
			if seq.size() == 3:
				await side_shot("cam_" + g)
		ok(seq == ["sword", "none", "pistol", "sword", "pistol", "none"], "phim_1_2 %s %s" % [g, seq])
		ok(Game.melee == "kiem_cong" and Game.gun == g, "phim_khong_doi_loai " + g)
		await tap(KEY_2)
		await wait(1.6)
		ch.reload_t = 0.0
		w._foot_attack()
		await wait(0.5)
		ok(ch.reload_t > 0.0, "cam_sung_chuot_trai_ban " + g)
		ch.reload_t = 0.0
		await wait(1.0)
		await tap(KEY_2)
		await wait(1.6)


func side_shot(tag: String) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 45.0
	var old := get_viewport().get_camera_3d()
	var f := Vector3(sin(ch.yaw), 0, cos(ch.yaw)).rotated(Vector3.UP, ch.ship.global_rotation.y if ch.ship != null else 0.0)
	cam.global_position = ch.global_position + f * 1.9 + f.cross(Vector3.UP) * 1.9 + Vector3(0, 1.5, 0)
	cam.look_at(ch.global_position + Vector3(0, 1.0, 0))
	cam.current = true
	await wait(0.2)
	await w._shot(tag)
	old.current = true
	cam.queue_free()


func shop() -> void:
	var p: PortPanel = w.hud._port
	Game.arms_owned = ["kiem_cong", "dao", "sung_ngan"]
	w.equip_weapon("kiem_cong")
	w.equip_weapon("sung_ngan")
	p.open(0, "Cảng Bình Minh", "arms")  # no-tr
	w.hud.modal = "port"
	await wait(0.2)
	p.arms_buy("riu")
	await wait(0.2)
	ok(Game.arms_owned.has("riu") and Game.melee == "kiem_cong", "mua_chua_mang")
	(p._body.get_parent() as ScrollContainer).scroll_vertical = 700
	await wait(0.2)
	await w._shot("cang_hoi")
	p.arms_new(false)
	ok(Game.melee == "kiem_cong" and p._fresh == "", "gui_ve_kho")
	p.arms_buy("kiem_dai")
	p.arms_new(true)
	ok(Game.melee == "kiem_dai", "mang_luon")
	w.hud.close_modal()


func home() -> void:
	var isl: Island = w.home_island()
	w._do_land({"type": "beach", "island": isl, "point": isl.position + Vector3(isl.home_out.x, 0, isl.home_out.y) * (isl.extent(isl.home_out) - 20.0)})
	var out := Vector3(isl.home_out.x, 0, isl.home_out.y)
	ch.place(isl.home_rack + Vector3(0, 0.4, 0), atan2(-out.x, -out.z))
	ch.cam_yaw = ch.yaw
	await wait(1.2)
	ok(str(w._foot_opt.get("text", "")) == Loc.t("[F] Mở kho vũ khí"), "can_cu_goi_y '%s'" % w._foot_opt.get("text", ""))
	ok(ch.global_position.distance_to(isl.home_rack) < 1.0, "can_cu_dung_duoc")
	await w._shot("can_cu")
	if OS.get_environment("GM_SHOT") != "":
		var cam := Camera3D.new()
		w.add_child(cam)
		var old := get_viewport().get_camera_3d()
		cam.current = true
		cam.global_position = isl.home_rack + out * 2.6 + Vector3(out.z, 0.9, -out.x) * 1.6
		cam.look_at(isl.home_rack - out * 0.6 + Vector3(0, 0.9, 0))
		await wait(0.4)
		await w._shot("can_cu_gan")
		old.current = true
		cam.queue_free()
	await tap(KEY_F)
	await wait(0.3)
	ok(w.hud.modal == "armory", "can_cu_F_mo")
	w.hud.close_modal()
