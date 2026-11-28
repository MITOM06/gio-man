extends Node3D
## Thế giới game: dựng biển, đảo, tàu; điều phối các chế độ (cầm lái / đi bộ trên bờ, trên boong);
## lính gác, thuỷ thủ, áp mạn.

const EnemyAI := preload("res://scripts/enemy_ai.gd")
const MAX_ENEMIES := 9
const CREW_BY_TIER := [2, 3, 4, 5, 7, 9]
const BOARD_CREW_BY_TIER := [3, 4, 5, 6, 8, 10]

## Các đảo. x, z, r tính bằng mét; port_angle = hướng cảng nhìn ra biển (độ, 0 = +X, 90 = +Z).
const ISLANDS := [
	{"id": "binh_minh", "name": "Đảo Bình Minh", "x": -150.0, "z": 350.0, "r": 300.0, "h": 42.0, "seed": 11,
		"port": "Cảng Bình Minh", "port_angle": -67.0, "chests": 0,
		"rumor": "Đảo Đầu Lâu ở phía bắc có rương chôn trong trại hải tặc. Đi thẳng hướng Bắc là tới."},
	{"id": "san_ho", "name": "Đảo San Hô", "x": 1500.0, "z": -900.0, "r": 260.0, "h": 58.0, "seed": 23,
		"port": "Bến San Hô", "port_angle": 149.0, "chests": 1,
		"rumor": "Đảo Núi Lửa phía đông giấu nhiều vàng nhất, nhưng lính canh đông và có súng."},
	{"id": "ca_voi", "name": "Đảo Cá Voi", "x": -1700.0, "z": -1200.0, "r": 340.0, "h": 78.0, "seed": 37,
		"port": "Vịnh Cá Voi", "port_angle": 35.0, "chests": 1,
		"rumor": "Leo lên tháp quan sát trước khi vào trại: từ trên cao thấy hết lính gác và rương."},
	{"id": "rua", "name": "Đảo Rùa", "x": 950.0, "z": 1500.0, "r": 180.0, "h": 30.0, "seed": 41, "chests": 2},
	{"id": "suong_mu", "name": "Đảo Sương Mù", "x": -1350.0, "z": 1550.0, "r": 230.0, "h": 55.0, "seed": 53, "chests": 2},
	{"id": "dau_lau", "name": "Đảo Đầu Lâu", "x": 250.0, "z": -1900.0, "r": 170.0, "h": 36.0, "seed": 67, "chests": 2, "chest_mult": 1.3},
	{"id": "nui_lua", "name": "Đảo Núi Lửa", "x": 2350.0, "z": 700.0, "r": 210.0, "h": 72.0, "seed": 79, "chests": 3, "chest_mult": 1.8},
	{"id": "cat_trang", "name": "Bãi Cát Trắng", "x": -2450.0, "z": 250.0, "r": 150.0, "h": 22.0, "seed": 83, "chests": 2},
]

## Điểm lặn giữa biển: xác tàu đắm, rương, cá, cá mập. depth = độ sâu đáy (mét).
const DIVE_SITES := [
	{"id": "wreck_hai_au", "name": "Xác tàu Hải Âu", "x": 600.0, "z": -500.0, "depth": 16.0, "seed": 101, "chests": 1, "sharks": 0, "radius": 70.0},
	{"id": "wreck_trang_khuyet", "name": "Rạn Trăng Khuyết", "x": -900.0, "z": -350.0, "depth": 18.0, "seed": 102, "chests": 2, "sharks": 1, "radius": 70.0},
	{"id": "wreck_kim_long", "name": "Xác tàu Kim Long", "x": 1200.0, "z": 300.0, "depth": 20.0, "seed": 103, "chests": 2, "sharks": 1, "radius": 70.0},
	{"id": "wreck_bao_to", "name": "Xác tàu Bão Tố", "x": 1900.0, "z": 1700.0, "depth": 22.0, "seed": 104, "chests": 2, "sharks": 2, "radius": 70.0},
	{"id": "wreck_ca_map", "name": "Vực Cá Mập", "x": -500.0, "z": 2300.0, "depth": 24.0, "seed": 105, "chests": 3, "sharks": 3, "radius": 70.0},
]

enum Mode { SAIL, FOOT }

var mode := Mode.SAIL
var islands: Array = []
var enemies: Array = []
var loot: Array = []
var combatants: Array = []      # mọi Fighter + nhân vật người chơi
var player_ship: Ship
var character: PlayerCharacter
var hud: HUD
var ocean: Ocean
var ship_cam: Camera3D

var cam_yaw := 0.0
var cam_pitch := 0.32
var cam_dist := 60.0
var _prev_heading := 0.0
var _land_opt: Dictionary = {}
var _foot_opt: Dictionary = {}
var _board_opt: Ship = null
var _land_island: Island = null
var _board_point := Vector3.ZERO
var _rowboat: Node3D = null
var _island_fighters: Array = []
var _boarding: Dictionary = {}
var _dead := false
var _dead_t := 0.0
var _dead_kind := ""
var _edge_warn := 0.0
var _spawn_t := 3.0
var _testing := false
var _stealth_target: Fighter = null
var _coin_buf := 0
var _coin_t := 0.0
var dive_sites: Array = []      # các DiveSite
var _env: Environment
var _sun: DirectionalLight3D
var _water_k := 0.0             # 0 = camera trên mặt nước, 1 = dưới nước
var _site_hint := 0.0


func _ready() -> void:
	_testing = OS.get_environment("GM_SCENE") != ""
	get_window().title = "Gió Mặn"
	_setup_input()
	_setup_env()
	ocean = Ocean.new()
	add_child(ocean)
	var t0 := Time.get_ticks_msec()
	for d: Dictionary in ISLANDS:
		var isl := Island.new()
		add_child(isl)
		isl.setup(d.duplicate(true))
		islands.append(isl)
	print("Dựng đảo: ", Time.get_ticks_msec() - t0, " ms")

	_build_sea_life()

	character = PlayerCharacter.new()
	character.world = self
	add_child(character)
	combatants.append(character)
	for isl: Island in islands:
		for n: Node in isl.npcs:
			n.set("look_target", character)

	ship_cam = Camera3D.new()
	ship_cam.far = 7000.0
	ship_cam.near = 0.4
	ship_cam.fov = 60.0
	add_child(ship_cam)

	hud = HUD.new()
	hud.world = self
	add_child(hud)

	var start: Island = islands[clampi(Game.last_port, 0, 2)]
	_spawn_player_ship(start.mooring)
	_land_island = start
	_enter_sail()
	for i in MAX_ENEMIES - 2:
		_spawn_enemy(false)

	_music("music_sea")
	Game.say("Chào thuyền trưởng. Nhấn W để nhổ neo và kéo buồm.")
	if _testing:
		_run_scenario.call_deferred()


func _music(track: String) -> void:
	if Sfx.has_method("music"):
		Sfx.call("music", track)


# ---------- Khởi tạo ----------

func _add_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _add_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _setup_input() -> void:
	_add_key("move_fwd", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("fire_left", KEY_Q)
	_add_key("fire_right", KEY_E)
	_add_key("interact", KEY_F)
	_add_key("jump", KEY_SPACE)
	_add_key("sprint", KEY_SHIFT)
	_add_key("crouch", KEY_C)
	_add_key("block", KEY_Q)
	_add_key("leave_helm", KEY_R)
	_add_key("board", KEY_G)
	_add_key("map", KEY_M)
	_add_key("help", KEY_H)
	_add_key("pause", KEY_ESCAPE)
	_add_mouse("aim", MOUSE_BUTTON_RIGHT)


func _setup_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.16, 0.38, 0.72)
	sm.sky_horizon_color = Color(0.66, 0.80, 0.92)
	sm.ground_horizon_color = Color(0.66, 0.80, 0.92)
	sm.ground_bottom_color = Color(0.05, 0.16, 0.28)
	sm.sun_angle_max = 6.0
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.80, 0.92)
	env.fog_density = 0.00028
	env.fog_aerial_perspective = 0.5
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46.0, 38.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 380.0
	add_child(sun)
	_sun = sun


## Điểm lặn và cá ven đảo. Script của phần này có thể chưa có (đang phát triển) nên nạp động.
func _build_sea_life() -> void:
	if ResourceLoader.exists("res://scripts/dive_site.gd"):
		var site_script: Script = load("res://scripts/dive_site.gd")
		for d: Dictionary in DIVE_SITES:
			var site: Node3D = site_script.new()
			add_child(site)
			site.call("setup", d.duplicate(true))
			dive_sites.append(site)
			for sh: Node in site.get("sharks"):
				combatants.append(sh)
	if ResourceLoader.exists("res://scripts/sealife.gd"):
		var sl: Variant = load("res://scripts/sealife.gd")
		var has := false
		if sl is Script:
			for m: Dictionary in (sl as Script).get_script_method_list():
				if m["name"] == "shore_schools":
					has = true
		if has:
			for isl: Island in islands:
				var schools: Variant = sl.shore_schools(isl, 2)
				if schools is Array:
					for sc: Node in schools:
						add_child(sc)


func _nearest_site(p: Vector3, extra := 0.0) -> Node3D:
	for site: Node3D in dive_sites:
		var d: Dictionary = site.get("def")
		if Vector2(p.x - float(d["x"]), p.z - float(d["z"])).length() < float(d["radius"]) + extra:
			return site
	return null


func _island_at(p: Vector3) -> Island:
	for isl: Island in islands:
		if Vector2(p.x - isl.position.x, p.z - isl.position.z).length() < isl.radius * 1.2:
			return isl
	return null


## Người chơi vừa xuống nước (lội từ bờ hoặc nhảy từ tàu).
func on_enter_water() -> void:
	for site: Node3D in dive_sites:
		site.call("set_target", character)
	var site2 := _nearest_site(character.global_position, 40.0)
	if site2 != null:
		Game.say("%s: giữ C để lặn xuống, Space để ngoi lên. Coi chừng hết hơi." % str((site2.get("def") as Dictionary)["name"]))
	else:
		Game.say("Đang bơi. Giữ C để lặn, Space để ngoi lên, Shift bơi nhanh.")


## Người chơi bơi vào bờ.
func on_reach_land() -> void:
	for site: Node3D in dive_sites:
		site.call("set_target", null)
	var isl := _island_at(character.global_position)
	if isl == null:
		return
	if isl != _land_island or _island_fighters.is_empty():
		var same := isl == _land_island
		_land_island = isl
		_discover(isl)
		if not same:
			_board_point = Vector3(0, -9999, 0)   # không có xuồng ở đảo này: phải bơi về tàu
		_spawn_island_fighters(isl)
		Game.say("Bạn bơi vào %s." % str(isl.def["name"]))


## Nhảy từ mạn tàu (hoặc từ chòi quan sát) xuống biển.
func _dive_off_ship(side: float) -> void:
	var s := character.ship
	if s == null:
		return
	if s == player_ship:
		s.sail_level = 0
		s.anchored = true
	var lz := character.local.z
	var out := s.global_transform.basis.x * side
	var g := s.visual.to_global(Vector3(0, 0, lz))
	var to := g + out * (s.half_beam + 3.5)
	to.y = Waves.height(to.x, to.z)
	character.dive_to(to)


func on_mast_dive() -> void:
	var side := signf(character.local.x)
	_dive_off_ship(side if side != 0.0 else 1.0)
	Game.say("Lao xuống biển!")


# ---------- Truy vấn dùng chung ----------

func terrain_height(p: Vector3) -> float:
	var best := -30.0
	for isl: Island in islands:
		var dx := p.x - isl.position.x
		var dz := p.z - isl.position.z
		var lim := isl.radius * 1.2
		if dx * dx + dz * dz < lim * lim:
			best = maxf(best, isl.height_at(p.x, p.z))
	return best


func is_open_sea(p: Vector3, margin: float) -> bool:
	for isl: Island in islands:
		if Vector2(p.x - isl.position.x, p.z - isl.position.z).length() < isl.radius + margin:
			return false
	return true


func focus_position() -> Vector3:
	if mode == Mode.FOOT:
		return character.global_position
	if is_instance_valid(player_ship):
		return player_ship.global_position
	return Vector3.ZERO


func player_at_sea() -> bool:
	return mode == Mode.SAIL and not _dead


## Người chơi đang ở trên một con tàu (cầm lái hoặc đi trên boong)?
func player_aboard() -> bool:
	return mode == Mode.SAIL or character.ship != null


func ui_blocked() -> bool:
	return hud.modal != "" or _dead


func foes_of(c: Node) -> Array:
	var out: Array = []
	var key: int = c.call("space_key")
	var team := str(c.get("team"))
	for o: Node in combatants:
		if o == c or not is_instance_valid(o) or not bool(o.get("alive")):
			continue
		if o == character and not character.active:
			continue
		if int(o.call("space_key")) != key:
			continue
		var t := str(o.get("team"))
		if (team == "enemy") != (t == "enemy"):
			out.append(o)
	return out


func island_list(isl: Island, key: String) -> Array:
	if isl == null or not is_instance_valid(isl):
		return []
	var v: Variant = isl.get(key)
	return v if v is Array else []


func in_bush(p: Vector3) -> bool:
	for b: Dictionary in island_list(_land_island, "bushes"):
		var c: Vector3 = b["pos"]
		if Vector2(p.x - c.x, p.z - c.z).length() < float(b["radius"]):
			return true
	return false


## Đường nhìn có bị đồi che không (lấy mẫu độ cao địa hình dọc đường).
func line_clear(a: Vector3, b: Vector3) -> bool:
	for i in range(1, 7):
		var q := a.lerp(b, i / 7.0)
		if terrain_height(q) > q.y:
			return false
	return true


func alert_near(src: Node, radius: float, target: Node) -> void:
	var key: int = src.call("space_key")
	var sp: Vector3 = src.call("space_pos")
	for c: Node in combatants:
		if c == src or not (c is Fighter) or not is_instance_valid(c):
			continue
		var f := c as Fighter
		if f.alive and f.team == "enemy" and f.space_key() == key and f.position.distance_to(sp) < radius:
			f.alert(target, false)


func battle_on(s: Ship) -> bool:
	return not _boarding.is_empty() and (s == player_ship or s == _boarding.get("enemy"))


## Kiểu đấu kiếm "từng người một": cùng lúc chỉ 2 kẻ được ra đòn vào người chơi, số còn lại chờ.
var _attack_times: Array = []


func take_attack_slot(_attacker: Node, target: Node) -> bool:
	if target != character:
		return true
	var now := Time.get_ticks_msec() * 0.001
	_attack_times = _attack_times.filter(func(t: float) -> bool: return now - t < 1.4)
	if _attack_times.size() >= 2:
		return false
	_attack_times.append(now)
	return true


func on_player_hurt() -> void:
	hud.flash_damage()


func on_fighter_died(f: Fighter, _kind: String) -> void:
	if f.team == "enemy" and f.loot > 0:
		_coin_buf += f.loot
		_coin_t = 0.6
	if not _boarding.is_empty():
		_check_boarding()


func on_player_died() -> void:
	_dead = true
	_dead_t = 0.0
	_dead_kind = "foot"
	Game.say("Bạn đã gục ngã.")
	hud.fade(1.0, 3.0)


func on_tower_top(extra: Dictionary) -> void:
	var isl := _land_island
	if isl == null:
		return
	var id := str(isl.def["id"])
	if Game.viewpoints.has(id):
		Game.say("Từ đây thấy toàn bộ %s." % str(isl.def["name"]))
		return
	Game.viewpoints.append(id)
	Game.add_gold(100)
	Sfx.play("coin")
	Game.say("%s: đã đánh dấu rương và lính gác trên bản đồ. +100 vàng." % str(extra.get("name", "Tháp quan sát")))
	Game.save_game()


func on_mast_top() -> void:
	Game.say("Chòi quan sát. Nhấn [F] để leo xuống.")


## Người chơi bắn súng: tìm kẻ địch trúng tia ngắm.
func player_shot(origin: Vector3, dir: Vector3, dmg: float) -> void:
	var best: Fighter = null
	var best_t := 140.0
	for c: Node in combatants:
		if not (c is Fighter) or not is_instance_valid(c):
			continue
		var f := c as Fighter
		if not f.alive or f.team != "enemy":
			continue
		var centre := f.global_transform * Vector3(0, 1.05, 0)
		var t := (centre - origin).dot(dir)
		if t < 0.5 or t > best_t:
			continue
		var miss := (origin + dir * t).distance_to(centre)
		if miss < 0.55 + t * 0.004:
			best = f
			best_t = t
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 140.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var hp3: Vector3 = hit["position"]
		if origin.distance_to(hp3) < best_t:
			best = null
			FX.dust(self, hp3)
	if best != null:
		best.hurt(dmg, character, "pistol")
		FX.hull_hit(self, best.global_transform * Vector3(0, 1.2, 0))
	# Tiếng súng báo động cả vùng.
	for c: Node in combatants:
		if c is Fighter and is_instance_valid(c):
			var f2 := c as Fighter
			if f2.alive and f2.team == "enemy" and f2.space_key() == character.space_key() and f2.position.distance_to(character.space_pos()) < 45.0:
				f2.alert(character, false)


## Dữ liệu cho bản đồ nhỏ khi ở trên bờ: lính gác gần và rương (nếu đã leo tháp quan sát).
func land_markers() -> Dictionary:
	var out := {"foes": [], "chests": [], "towers": []}
	if mode == Mode.FOOT and character.ship == null and character.level == "swim":
		var site := _nearest_site(character.global_position, 30.0)
		if site != null:
			for c: Dictionary in site.get("chests"):
				if is_instance_valid(c["node"]):
					(out["chests"] as Array).append((c["node"] as Node3D).global_position)
			for sh: Node in site.get("sharks"):
				if is_instance_valid(sh) and bool(sh.get("alive")):
					(out["foes"] as Array).append((sh as Node3D).global_position)
		return out
	if mode != Mode.FOOT or character.ship != null or not is_instance_valid(_land_island):
		return out
	var seen: bool = Game.viewpoints.has(str(_land_island.def["id"]))
	for f: Fighter in _island_fighters:
		if is_instance_valid(f) and f.alive and (seen or f.global_position.distance_to(character.global_position) < 35.0):
			(out["foes"] as Array).append(f.global_position)
	if seen:
		for c: Dictionary in _land_island.chests:
			if is_instance_valid(c["node"]):
				(out["chests"] as Array).append((c["node"] as Node3D).global_position)
	for tw: Dictionary in island_list(_land_island, "towers"):
		(out["towers"] as Array).append(tw["base"])
	return out


# ---------- Tàu ----------

func _spawn_player_ship(xf: Transform3D) -> void:
	if is_instance_valid(player_ship):
		if character.ship == player_ship:
			character.set_active(false)
		for c: Fighter in player_ship.crew:
			combatants.erase(c)
		player_ship.queue_free()
	var s := Ship.new()
	add_child(s)
	var spec := Game.current_spec()
	s.setup(spec, "player")
	s.global_transform = xf
	s.hp = maxf(1.0, s.max_hp * Game.hp_frac)
	s.anchored = true
	s.display_name = str(spec["name"])
	s.sunk.connect(_on_player_sunk)
	player_ship = s
	cam_dist = clampf(float(spec["length"]) * 2.4, 42.0, 125.0)
	cam_yaw = s.rotation.y
	_prev_heading = s.rotation.y
	_spawn_crew(s, CREW_BY_TIER[Game.tier(Game.current)], "crew")


func _deck_spot(s: Ship, rng: RandomNumberGenerator) -> Vector3:
	for attempt in 20:
		var t := rng.randf_range(0.22, 0.68)
		var z := ShipLayout.z_of(s.prof, t)
		var hw := ShipLayout.deck_half_width(s.prof, z) * 0.75
		var x := rng.randf_range(-hw, hw)
		var ok := absf(x) > 0.6
		for m: Dictionary in s.mast_list:
			if Vector2(x, z - float(m.z)).length() < 1.2:
				ok = false
		if ok:
			return Vector3(x, ShipLayout.floor_y(s.prof, x, z), z)
	return ShipLayout.gangway(s.prof, 1.0)


func _spawn_crew(s: Ship, count: int, team: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(s.spec["id"]) + team) + s.crew.size() * 7919
	var first := 0 if s.crew.is_empty() else 1
	for j in count:
		var i := j + first
		var pos := _deck_spot(s, rng)
		var outfit := "sailor"
		if team == "enemy":
			outfit = "pirate" if s.faction == "pirate" else "sailor"
			if i == 0:
				outfit = "pirate_captain" if s.faction == "pirate" else "merchant"
		var f := Fighter.spawn(self, s.visual, pos, team, outfit, s)
		f.display_name = "Thuỷ thủ" if team == "crew" else ("Hải tặc" if s.faction == "pirate" else "Thuỷ thủ tàu buôn")
		if team == "crew":
			f.hp = 110.0
			f.max_hp = 110.0
			f.damage = 20.0
			f.loot = 0
			if i == 0:
				f.job = "helm"
				f.position = ShipLayout.helm_pos(s.prof) + Vector3(0, 0, 0.1)
				f.home = f.position
				f.rotation.y = PI
			elif i % 3 == 2:
				f.job = "sit"
		else:
			var weak := s.faction != "pirate"
			f.hp = 55.0 if weak else 85.0
			f.damage = 9.0 if weak else 14.0
			f.has_pistol = rng.randf() < 0.3
			f.loot = rng.randi_range(20, 45)
			if i == 0:
				f.hp *= 1.7
				f.loot = 150
				f.display_name = "Thuyền trưởng địch"
			f.max_hp = f.hp
		s.crew.append(f)


func _spawn_enemy(near_player: bool) -> void:
	var pt := Game.tier(Game.current)
	var t := clampi(pt + ([-1, -1, 0, 0, 0, 1][randi() % 6] as int), 0, Game.SHIPS.size() - 1)
	var base: Dictionary = Game.SHIPS[t]
	var pirate := randf() < 0.6
	var s: Dictionary = base.duplicate()
	s["hp"] = float(base["hp"]) * (0.8 if pirate else 0.65)
	s["reload"] = float(base["reload"]) * (1.35 if pirate else 1.8)
	s["speed"] = float(base["speed"]) * (0.9 if pirate else 0.8)
	var origin := focus_position()
	var pos := Vector3.ZERO
	var found := false
	for attempt in 40:
		var a := randf() * TAU
		var p: Vector3
		if near_player:
			p = origin + Vector3(cos(a), 0, sin(a)) * randf_range(750.0, 1500.0)
		else:
			p = Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * (Game.WORLD_RADIUS - 400.0)
			if p.distance_to(origin) < 600.0:
				continue
		if p.length() > Game.WORLD_RADIUS - 300.0 or not is_open_sea(p, 220.0):
			continue
		pos = p
		found = true
		break
	if not found:
		return
	var e := Ship.new()
	add_child(e)
	e.setup(s, "pirate" if pirate else "merchant")
	e.global_position = pos
	e.rotation.y = randf() * TAU
	e.display_name = ("Hải tặc" if pirate else "Tàu buôn") + "  ·  " + str(base["name"])
	e.loot_gold = int((150.0 + float(base["price"]) * 0.055) * (1.0 if pirate else 1.7))
	e.sail_level = 1
	e.speed = e.max_speed() * 0.5
	e.set_meta("tier", t)
	var ai := Node.new()
	ai.set_script(EnemyAI)
	ai.set("world", self)
	e.add_child(ai)
	e.sunk.connect(_on_enemy_sunk)
	enemies.append(e)
	_spawn_crew(e, 2 + t / 2, "enemy")


func _on_enemy_sunk(ship: Ship, killer: Node) -> void:
	enemies.erase(ship)
	for c0: Fighter in ship.crew:
		combatants.erase(c0)
	if not _boarding.is_empty() and _boarding.get("enemy") == ship:
		_end_boarding(false)
	if killer != player_ship:
		return
	Game.sunk_count += 1
	Game.say("Đã đánh chìm %s. Vớt hàng trôi trên mặt nước." % ship.display_name)
	var share := int(ship.loot_gold / 3.0)
	for i in 3:
		var n := Island.kit("crate" if i != 1 else "barrel")
		n.scale = Vector3.ONE * 1.7
		add_child(n)
		var a := randf() * TAU
		n.global_position = ship.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(4.0, 12.0)
		loot.append({"node": n, "gold": share, "ttl": 180.0, "spin": randf_range(-0.4, 0.4)})


func _on_player_sunk(_ship: Ship, _killer: Node) -> void:
	if not _boarding.is_empty():
		_end_boarding(false)
	if mode == Mode.FOOT and character.ship != null:
		character.set_active(false)
		mode = Mode.SAIL
		ship_cam.current = true
	_dead = true
	_dead_t = 0.0
	_dead_kind = "ship"
	Game.say("Tàu của bạn đã chìm.")
	hud.fade(1.0, 4.0)


func _respawn() -> void:
	var lost := int(Game.gold * (0.2 if _dead_kind == "ship" else 0.1))
	Game.add_gold(-lost)
	_clear_island_fighters()
	if not _boarding.is_empty():
		_end_boarding(false)
	character.set_active(false)
	character.revive()
	if _dead_kind == "ship" or not is_instance_valid(player_ship) or player_ship.sinking:
		Game.hp_frac = 1.0
		var port: Island = islands[clampi(Game.last_port, 0, 2)]
		_spawn_player_ship(port.mooring)
		_land_island = port
		Game.say("Bạn dạt về %s. Mất %s vàng để trục vớt và sửa tàu." % [str(port.def["port"]), HUD.fmt(lost)])
	else:
		Game.say("Thuỷ thủ kéo bạn về tàu. Mất %s vàng." % HUD.fmt(lost))
	_dead = false
	_enter_sail()
	_music("music_sea")
	Game.save_game()
	hud.fade(0.0, 1.5)


# ---------- Chuyển chế độ ----------

func _enter_sail() -> void:
	mode = Mode.SAIL
	character.set_active(false)
	ship_cam.current = true
	if is_instance_valid(_rowboat):
		_rowboat.queue_free()
		_rowboat = null
	if is_instance_valid(player_ship):
		cam_yaw = player_ship.rotation.y
		_prev_heading = player_ship.rotation.y
		cam_pitch = 0.32


## Rời bánh lái, đi lại trên boong tàu mình.
func _enter_deck(at: Vector3, look_yaw := 0.0) -> void:
	mode = Mode.FOOT
	player_ship.rudder = 0.0
	character.set_active(true)
	character.enter_ship(player_ship, at, "deck", look_yaw)


func _do_land(opt: Dictionary) -> void:
	var isl: Island = opt["island"]
	_land_island = isl
	player_ship.sail_level = 0
	player_ship.speed = 0.0
	player_ship.anchored = true
	var spawn: Vector3
	var yaw: float
	if opt["type"] == "port":
		player_ship.global_transform = isl.mooring
		_board_point = isl.pier_end
		var inward := -Vector3(isl.port_dir.x, 0, isl.port_dir.y)
		spawn = isl.pier_end + inward * 3.0 + Vector3(0, 0.3, 0)
		yaw = atan2(-inward.x, -inward.z)
		Game.last_port = islands.find(isl)
		Game.say("Đã cập bến %s." % str(isl.def["port"]))
		_music("music_town")
	else:
		var pt: Vector3 = opt["point"]
		var dir: Vector3 = opt["dir"]
		_board_point = pt
		if is_instance_valid(_rowboat):
			_rowboat.queue_free()
		_rowboat = Island.kit("boat-row-small")
		_rowboat.scale = Vector3.ONE * 1.8
		add_child(_rowboat)
		_rowboat.global_position = pt + Vector3(0, 0.1, 0)
		_rowboat.rotation.y = atan2(dir.x, dir.z) + PI * 0.5
		var q := pt + dir * 4.5
		spawn = Vector3(q.x, terrain_height(q) + 0.4, q.z)
		yaw = atan2(-dir.x, -dir.z)
		Game.say("Thả neo. Bạn chèo xuồng vào %s." % str(isl.def["name"]))
	_discover(isl)
	mode = Mode.FOOT
	character.set_active(true)
	character.place(spawn, yaw)
	_spawn_island_fighters(isl)
	Game.hp_frac = player_ship.hp / player_ship.max_hp
	Game.save_game()


func _do_board() -> void:
	_clear_island_fighters()
	_enter_sail()
	_music("music_sea")
	Game.say("Đã về tàu. Nhấn W để nhổ neo, R để rời bánh lái.")
	Game.save_game()


func _discover(isl: Island) -> void:
	var id := str(isl.def["id"])
	if Game.discovered.has(id):
		return
	Game.discovered.append(id)
	Game.say("Hải đồ: đã ghi nhận %s." % str(isl.def["name"]))


# ---------- Lính gác trên đảo ----------

func _spawn_island_fighters(isl: Island) -> void:
	_clear_island_fighters()
	if isl.has_port:
		return
	var camps := island_list(isl, "camps").duplicate()
	if camps.is_empty():
		# Đảo chưa có dữ liệu trại: dựng tạm lính gác quanh từng rương.
		for c: Dictionary in isl.chests:
			var cn: Node3D = c["node"]
			if not is_instance_valid(cn):
				continue
			var pts: Array = []
			for i in 3:
				var a := TAU * i / 3.0 + randf()
				var q := cn.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(4.0, 8.0)
				pts.append(Vector3(q.x, terrain_height(q), q.z))
			camps.append({"pos": cn.global_position, "radius": 10.0, "guards": pts, "name": "Trại hải tặc"})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(isl.def["id"]))
	for camp: Dictionary in camps:
		var pts2: Array = camp["guards"]
		for i in pts2.size():
			var gp: Vector3 = pts2[i]
			var f := Fighter.spawn(self, self, Vector3(gp.x, terrain_height(gp), gp.z), "enemy", "pirate_captain" if i == 0 else "pirate")
			f.display_name = "Thủ lĩnh trại" if i == 0 else "Hải tặc"
			f.hp = 140.0 if i == 0 else 80.0
			f.max_hp = f.hp
			f.loot = 140 if i == 0 else rng.randi_range(25, 55)
			f.has_pistol = i == 0 or rng.randf() < 0.3
			if i > 0 and i % 2 == 1 and pts2.size() > 2:
				f.job = "patrol"
				var other: Vector3 = pts2[(i + 1 + rng.randi() % (pts2.size() - 1)) % pts2.size()]
				f.points = [f.position, Vector3(other.x, terrain_height(other), other.z)]
			_island_fighters.append(f)


func _clear_island_fighters() -> void:
	for f: Fighter in _island_fighters:
		if is_instance_valid(f):
			combatants.erase(f)
			f.queue_free()
	_island_fighters = []


# ---------- Áp mạn ----------

func _find_board_target() -> Ship:
	var s := player_ship
	for e: Ship in enemies:
		if not is_instance_valid(e) or e.sinking or e.boarded:
			continue
		if e.hp > e.max_hp * 0.5:
			continue
		if e.global_position.distance_to(s.global_position) < s.half_len + e.half_len + 22.0:
			return e
	return null


func _start_boarding(e: Ship) -> void:
	var s := player_ship
	var side := 1.0 if (e.global_position - s.global_position).dot(s.right()) > 0.0 else -1.0
	s.boarded = true
	s.speed = 0.0
	s.sail_level = 0
	e.boarded = true
	e.speed = 0.0
	e.sail_level = 0
	e.rotation.y = s.rotation.y
	e.global_position = s.global_position + s.right() * side * (s.half_beam + e.half_beam + 0.9)
	_boarding = {"enemy": e, "side": side, "t": 0.0, "crossed": false, "done": false, "foes": []}
	var tier: int = e.get_meta("tier", 0)
	var alive_now := 0
	for c0: Fighter in e.crew:
		if is_instance_valid(c0) and c0.alive:
			alive_now += 1
	_spawn_crew(e, maxi(0, BOARD_CREW_BY_TIER[tier] - alive_now), "enemy")
	_boarding["foes"] = e.crew.duplicate()
	for c: Fighter in e.crew:
		c.alert(character, false)
	var g := ShipLayout.gangway(s.prof, side)
	_enter_deck(g - Vector3(side * 0.8, 0, 0), -side * PI * 0.5)
	character.armed = true
	Sfx.play("board")
	_music("music_combat")
	Game.say("Áp mạn! Ra mép mạn nhấn [F] để nhảy sang tàu địch.")


func _check_boarding() -> void:
	if _boarding.is_empty() or bool(_boarding["done"]):
		return
	var e: Ship = _boarding["enemy"]
	for c: Fighter in _boarding["foes"]:
		if is_instance_valid(c) and c.alive:
			return
	_boarding["done"] = true
	_boarding["t"] = -2.5
	var reward := int(e.loot_gold * 2.5)
	Game.add_gold(reward)
	Game.sunk_count += 1
	player_ship.hp = minf(player_ship.max_hp, player_ship.hp + player_ship.max_hp * 0.25)
	Sfx.play("coin")
	Game.say("Chiếm tàu thành công: +%s vàng, vá được một phần thân tàu." % HUD.fmt(reward))


func _end_boarding(victory: bool) -> void:
	if _boarding.is_empty():
		return
	var e: Ship = _boarding["enemy"]
	var foes: Array = _boarding["foes"]
	_boarding = {}
	for c: Fighter in foes:
		if is_instance_valid(c):
			combatants.erase(c)
			c.queue_free()
	if is_instance_valid(player_ship):
		player_ship.boarded = false
		# Thuỷ thủ đã nhảy sang tàu địch: dựng lại đội trên tàu mình.
		for c: Fighter in player_ship.crew:
			if is_instance_valid(c):
				combatants.erase(c)
				c.queue_free()
		player_ship.crew = []
		if not player_ship.sinking:
			_spawn_crew(player_ship, CREW_BY_TIER[Game.tier(Game.current)], "crew")
	if is_instance_valid(e):
		e.crew = []
		e.boarded = false
		if victory and not e.sinking:
			e.loot_gold = 0
			e.take_damage(99999.0, e.global_position, null)
	_music("music_sea")


func _update_boarding(delta: float) -> void:
	if _boarding.is_empty():
		return
	var e: Ship = _boarding["enemy"]
	if not is_instance_valid(e) or not is_instance_valid(player_ship):
		_end_boarding(false)
		return
	# Giữ hai tàu áp sát nhau.
	var s := player_ship
	var side: float = _boarding["side"]
	e.rotation.y = s.rotation.y
	e.global_position = s.global_position + s.right() * side * (s.half_beam + e.half_beam + 0.9)
	_boarding["t"] = float(_boarding["t"]) + delta
	if bool(_boarding["done"]):
		if float(_boarding["t"]) >= 0.0:
			_enter_sail()
			_end_boarding(true)
		return
	if not bool(_boarding["crossed"]) and float(_boarding["t"]) > 2.5:
		_boarding["crossed"] = true
		var n := 0
		for c: Fighter in s.crew:
			if not is_instance_valid(c) or not c.alive or c.job == "helm":
				continue
			var gz := clampf(c.position.z, ShipLayout.z_of(e.prof, 0.25), ShipLayout.z_of(e.prof, 0.68))
			var dest := ShipLayout.move_on_deck(e.prof, e.mast_list, Vector3(ShipLayout.deck_half_width(e.prof, gz) * -side * 0.7, 0, gz), Vector2.ZERO)
			c.hop_to(e, dest)
			n += 1


# ---------- Vòng lặp ----------

func _process(delta: float) -> void:
	Engine.time_scale = 0.0 if hud.modal == "pause" else 1.0
	if not _testing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if hud.modal != "" else Input.MOUSE_MODE_CAPTURED
	Sfx.listener = focus_position()
	combatants = combatants.filter(func(c: Variant) -> bool: return is_instance_valid(c))

	if _dead:
		_dead_t += delta
		hud.set_prompt("")
		if _dead_t > (6.0 if _dead_kind == "ship" else 4.0):
			_respawn()
	elif mode == Mode.SAIL:
		_update_sail(delta)
	else:
		_update_foot()

	_update_boarding(delta)
	_update_loot(delta)
	_update_enemies(delta)
	_update_camera()
	if _coin_buf > 0:
		_coin_t -= delta
		if _coin_t <= 0.0:
			Game.add_gold(_coin_buf)
			Game.say("Nhặt được %s vàng." % HUD.fmt(_coin_buf))
			_coin_buf = 0
	var cam := get_viewport().get_camera_3d()
	if cam:
		var ships: Array = [player_ship]
		ships.append_array(enemies)
		ocean.follow(cam.global_position, ships, mode == Mode.FOOT and character.level == "hold")
	_update_underwater(delta, cam)
	_update_sites(delta)
	hud.update_sea(player_ship, mode == Mode.SAIL)
	hud.update_foot(character, mode == Mode.FOOT)


## Camera chìm dưới mặt nước thì đổi sương, ánh sáng sang tông xanh tối dần theo độ sâu.
func _update_underwater(delta: float, cam: Camera3D) -> void:
	if cam == null:
		return
	var cp := cam.global_position
	var below := Waves.height(cp.x, cp.z) - cp.y
	_water_k = move_toward(_water_k, 1.0 if below > 0.05 else 0.0, delta * 6.0)
	var k := _water_k
	var deep := clampf(below / 26.0, 0.0, 1.0)
	_env.fog_density = lerpf(0.00028, lerpf(0.028, 0.05, deep), k)
	_env.fog_light_color = Color(0.66, 0.80, 0.92).lerp(Color(0.05, 0.30, 0.38).lerp(Color(0.01, 0.10, 0.17), deep), k)
	_env.fog_aerial_perspective = lerpf(0.5, 0.0, k)
	_env.fog_sky_affect = 1.0
	_env.ambient_light_energy = lerpf(0.9, lerpf(0.75, 0.4, deep), k)
	_sun.light_energy = lerpf(1.25, lerpf(0.8, 0.3, deep), k)
	_sun.light_color = Color(1.0, 0.96, 0.88).lerp(Color(0.55, 0.85, 0.95), k)
	hud.set_water_tint(k, deep)


func _update_sites(delta: float) -> void:
	var p := focus_position()
	for site: Node3D in dive_sites:
		var d: Dictionary = site.get("def")
		var dist := Vector2(p.x - float(d["x"]), p.z - float(d["z"])).length()
		if dist < 320.0 and not Game.wrecks.has(str(d["id"])) and player_aboard():
			Game.wrecks.append(str(d["id"]))
			Sfx.play("ui")
			Game.say("Hoa tiêu thấy bóng dưới nước: %s. Đã ghi vào hải đồ." % str(d["name"]))
			Game.save_game()
	if mode == Mode.SAIL:
		_site_hint -= delta
		var site2 := _nearest_site(p, 10.0)
		if site2 != null and absf(player_ship.speed) < 4.0 and _site_hint <= 0.0:
			_site_hint = 25.0
			Game.say("Điểm lặn ngay bên dưới. Nhấn R rời bánh lái, ra sát lan can rồi nhấn F để nhảy xuống.")


func _update_sail(delta: float) -> void:
	var s := player_ship
	if not is_instance_valid(s) or s.sinking:
		return
	if ui_blocked():
		s.rudder = 0.0
		return
	s.rudder = Input.get_axis("move_left", "move_right")
	if Input.is_action_just_pressed("move_fwd"):
		s.anchored = false
		s.sail_level = mini(2, s.sail_level + 1)
	if Input.is_action_just_pressed("move_back"):
		s.sail_level = maxi(0, s.sail_level - 1)
	if Input.is_action_just_pressed("fire_left"):
		_player_fire(0)
	if Input.is_action_just_pressed("fire_right"):
		_player_fire(1)

	# Ra khỏi hải đồ thì dòng chảy đẩy tàu quay lại.
	var p := s.global_position
	if p.length() > Game.WORLD_RADIUS:
		var ang := s.forward().signed_angle_to((-p).normalized(), Vector3.UP)
		s.rotation.y += clampf(ang, -1.0, 1.0) * 0.7 * delta
		_edge_warn -= delta
		if _edge_warn <= 0.0:
			_edge_warn = 8.0
			Game.say("Hải đồ kết thúc ở đây. Dòng chảy đang đẩy tàu quay lại.")

	for isl: Island in islands:
		if Vector2(p.x - isl.position.x, p.z - isl.position.z).length() < isl.radius + 260.0:
			_discover(isl)

	_land_opt = _compute_land_option()
	_board_opt = _find_board_target()
	var lines: Array = []
	if _board_opt != null:
		lines.append("[G] Áp mạn %s" % _board_opt.display_name)
	if _land_opt.is_empty():
		if s.anchored:
			lines.append("[W] Nhổ neo, kéo buồm")
	elif _land_opt["type"] == "port":
		lines.append("[F] Cập bến %s" % str((_land_opt["island"] as Island).def["port"]))
	else:
		lines.append("[F] Thả neo, chèo xuồng vào %s" % str((_land_opt["island"] as Island).def["name"]))
	hud.set_prompt("\n".join(lines))


func _compute_land_option() -> Dictionary:
	var s := player_ship
	if absf(s.speed) > 5.0:
		return {}
	var p := s.global_position
	for isl: Island in islands:
		var d := Vector2(p.x - isl.position.x, p.z - isl.position.z).length()
		if d > isl.radius * 1.25 + 70.0:
			continue
		if isl.has_port and p.distance_to(isl.mooring.origin) < 90.0:
			return {"type": "port", "island": isl}
		var dir := isl.position - p
		dir.y = 0.0
		dir = dir.normalized()
		var t := 6.0
		while t < 115.0:
			var q := p + dir * t
			var h := isl.height_at(q.x, q.z)
			if h > 0.7:
				return {"type": "beach", "island": isl, "point": Vector3(q.x, h, q.z), "dir": dir}
			t += 3.0
	return {}


## Tìm kẻ địch có thể hạ gục lén: chưa vào trận, ở sát và mình đứng phía sau (hoặc nó chưa nghi ngờ).
func _find_stealth_target() -> Fighter:
	var best: Fighter = null
	var bd := 2.3
	for c: Node in foes_of(character):
		if not (c is Fighter):
			continue
		var f := c as Fighter
		if f.state == "combat":
			continue
		var to := character.space_pos() - f.position
		to.y = 0.0
		var d := to.length()
		if d > bd:
			continue
		var behind := f.facing_dir().dot(to.normalized()) < 0.25
		if behind or f.meter < 0.5:
			bd = d
			best = f
	return best


func _add_opt(best: Array, d: float, radius: float, opt: Dictionary) -> void:
	if d < radius and d < float(best[0]):
		best[0] = d
		best[1] = opt


func _update_foot() -> void:
	_foot_opt = {}
	_stealth_target = null
	var ch := character
	if not ch.alive:
		hud.set_prompt("")
		return
	var best: Array = [99.0, {}]
	if ch.ship == null and ch.level == "land":
		var p := ch.global_position
		_stealth_target = _find_stealth_target()
		_add_opt(best, p.distance_to(_board_point), 5.0, {"type": "board", "text": "[F] Trở về tàu"})
		if is_instance_valid(_land_island):
			for n: Node3D in _land_island.npcs:
				_add_opt(best, p.distance_to(n.global_position), 3.2, {"type": "npc", "npc": n, "text": "[F] Nói chuyện với %s" % str(n.get("display_name"))})
			for c: Dictionary in _land_island.chests:
				var cn: Node3D = c["node"]
				if is_instance_valid(cn):
					_add_opt(best, p.distance_to(cn.global_position), 3.6, {"type": "chest", "chest": c, "text": "[F] Mở rương"})
			for tw: Dictionary in island_list(_land_island, "towers"):
				_add_opt(best, p.distance_to(tw["base"]), 2.6, {"type": "tower_up", "tower": tw, "text": "[F] Leo lên %s" % str(tw.get("name", "tháp quan sát"))})
				_add_opt(best, p.distance_to(tw["top"]), 2.4, {"type": "tower_down", "tower": tw, "text": "[F] Leo xuống"})
	elif ch.ship == null and ch.level == "swim":
		var p2 := ch.global_position
		if is_instance_valid(player_ship) and not player_ship.sinking:
			var rel := player_ship.to_local(p2)
			if absf(rel.z) < player_ship.half_len and absf(rel.x) < player_ship.half_beam + 3.0 and p2.y > -3.0:
				_add_opt(best, 0.5, 1.0, {"type": "climb_aboard", "side": signf(rel.x), "text": "[F] Leo lên tàu"})
		var site := _nearest_site(p2, 20.0)
		if site != null:
			for c: Dictionary in site.get("chests"):
				var cn2: Node3D = c["node"]
				if is_instance_valid(cn2):
					_add_opt(best, (p2 + Vector3(0, 1.0, 0)).distance_to(cn2.global_position), 3.6, {"type": "sea_chest", "chest": c, "site": site, "text": "[F] Mở rương"})
			var pearls: Array = site.get("pearls")
			for pr2: Dictionary in pearls.duplicate():
				var pn: Node3D = pr2["node"]
				if is_instance_valid(pn) and (p2 + Vector3(0, 1.0, 0)).distance_to(pn.global_position) < 1.9:
					Game.add_gold(int(pr2["gold"]))
					Game.say("Nhặt được ngọc trai: +%d vàng." % int(pr2["gold"]))
					Sfx.play("coin")
					pn.queue_free()
					pearls.erase(pr2)
	elif ch.ship != null and ch.level != "climb":
		var s := ch.ship
		var lp := ch.local
		var pr := s.prof
		_stealth_target = _find_stealth_target()
		if ch.level == "deck":
			if s == player_ship:
				if _boarding.is_empty():
					_add_opt(best, lp.distance_to(ShipLayout.helm_pos(pr)), 2.2, {"type": "helm", "text": "[F] Cầm lái"})
				_add_opt(best, lp.distance_to(ShipLayout.hatch_pos(pr)), 2.2, {"type": "hatch", "text": "[F] Xuống khoang"})
				for m: Dictionary in s.mast_list:
					for sd: float in [-1.0, 1.0]:
						_add_opt(best, lp.distance_to(ShipLayout.shroud_foot(pr, m, sd)), 1.7, {"type": "shroud", "mast": m, "side": sd, "text": "[F] Leo dây lên chòi quan sát"})
			if not _boarding.is_empty():
				var e: Ship = _boarding["enemy"]
				var side: float = _boarding["side"]
				var my_side := side if s == player_ship else -side
				var other := e if s == player_ship else player_ship
				var edge := ShipLayout.deck_half_width(pr, lp.z) * my_side
				_add_opt(best, absf(lp.x - edge), 1.6, {"type": "hop", "to": other, "side": -my_side, "text": "[F] Nhảy sang %s" % ("tàu địch" if other != player_ship else "tàu mình")})
			elif s == player_ship:
				if not _compute_land_option().is_empty():
					for sd2: float in [-1.0, 1.0]:
						_add_opt(best, lp.distance_to(ShipLayout.gangway(pr, sd2)), 2.2, {"type": "ashore", "text": "[F] Lên bờ"})
				# Ra sát lan can thì nhảy xuống biển được (khi tàu đi chậm).
				var hw2 := ShipLayout.deck_half_width(pr, lp.z)
				if absf(s.speed) < 4.0 and hw2 - absf(lp.x) < 0.7:
					_add_opt(best, 1.2, 1.5, {"type": "dive_off", "side": signf(lp.x), "text": "[F] Nhảy xuống biển"})
		elif ch.level == "hold":
			_add_opt(best, lp.distance_to(ShipLayout.hold_entry(pr)), 2.2, {"type": "hatch_up", "text": "[F] Lên boong"})
		elif ch.level == "top":
			best = [0.0, {"type": "top_down", "text": "[F] Leo xuống"}]
	_foot_opt = best[1]
	if ui_blocked():
		hud.set_prompt("")
	elif _stealth_target != null:
		hud.set_prompt("[F] hoặc chuột trái: Hạ gục")
	elif ch.level == "climb":
		hud.set_prompt("W / S: leo lên / xuống")
	elif ch.level == "top":
		hud.set_prompt("[F] Leo xuống  ·  [Space] Lao xuống biển")
	elif _foot_opt.is_empty():
		hud.set_prompt("")
	else:
		hud.set_prompt(str(_foot_opt["text"]))


func _interact() -> void:
	if _dead:
		return
	if mode == Mode.SAIL:
		if not _land_opt.is_empty():
			_do_land(_land_opt)
		return
	if _stealth_target != null and is_instance_valid(_stealth_target):
		character.stealth_kill(_stealth_target)
		return
	if _foot_opt.is_empty():
		return
	var ch := character
	match str(_foot_opt["type"]):
		"board":
			_do_board()
		"npc":
			var n: Node = _foot_opt["npc"]
			var role := str(n.get("role"))
			var cb := Callable()
			if role == "shipwright":
				cb = func() -> void: hud.open_shop(str(_land_island.def["port"]))
			hud.show_dialogue(str(n.get("display_name")), n.get("lines"), cb)
		"chest":
			var c: Dictionary = _foot_opt["chest"]
			var g: int = c["gold"]
			Game.add_gold(g)
			Game.chests_opened.append(c["id"])
			(c["node"] as Node3D).queue_free()
			_land_island.chests.erase(c)
			Sfx.play("chest_open")
			Sfx.play("coin")
			Game.say("Rương kho báu: +%s vàng." % HUD.fmt(g))
			Game.save_game()
		"tower_up":
			var tw: Dictionary = _foot_opt["tower"]
			ch.start_climb(tw["base"], tw["top"], "tower", false, tw)
		"tower_down":
			var tw2: Dictionary = _foot_opt["tower"]
			ch.start_climb(tw2["base"], tw2["top"], "tower", true, tw2)
		"helm":
			_enter_sail()
		"hatch":
			ch.level = "hold"
			ch.local = ShipLayout.hold_entry(ch.ship.prof)
			ch.position = ch.local
			ch.crouching = false
			Sfx.play("climb")
		"hatch_up":
			ch.level = "deck"
			var hp4 := ShipLayout.hatch_pos(ch.ship.prof)
			ch.local = ShipLayout.move_on_deck(ch.ship.prof, ch.ship.mast_list, hp4 + Vector3(ShipLayout.hatch_size(ch.ship.prof).x * 0.5 + 0.7, 0, 0), Vector2.ZERO)
			ch.position = ch.local
			Sfx.play("climb")
		"shroud":
			var m: Dictionary = _foot_opt["mast"]
			var path := ShipLayout.shroud_path(ch.ship.prof, m, float(_foot_opt["side"]))
			ch.start_climb(path[0], path[1], "mast", false, m)
		"top_down":
			var m2: Dictionary = ch.climb.get("extra", {})
			var sd := signf((ch.climb["b"] as Vector3).x)
			var path2 := ShipLayout.shroud_path(ch.ship.prof, m2, sd if sd != 0.0 else 1.0)
			ch.start_climb(path2[0], path2[1], "mast", true, m2)
		"hop":
			var other: Ship = _foot_opt["to"]
			var sd3: float = _foot_opt["side"]
			var gz := clampf(ch.local.z, ShipLayout.z_of(other.prof, 0.25), ShipLayout.z_of(other.prof, 0.68))
			var dest := ShipLayout.move_on_deck(other.prof, other.mast_list, Vector3(ShipLayout.deck_half_width(other.prof, gz) * sd3 * 0.8, 0, gz), Vector2.ZERO)
			ch.hop_to_ship(other, dest)
			Sfx.play("jump_land")
		"ashore":
			var opt := _compute_land_option()
			if not opt.is_empty():
				_do_land(opt)
		"dive_off":
			_dive_off_ship(float(_foot_opt["side"]))
		"climb_aboard":
			var sd4: float = _foot_opt["side"]
			for site3: Node3D in dive_sites:
				site3.call("set_target", null)
			_clear_island_fighters()
			character.enter_ship(player_ship, ShipLayout.gangway(player_ship.prof, sd4 if sd4 != 0.0 else 1.0) - Vector3(sd4 * 0.6, 0, 0), "deck", sd4 * PI * 0.5)
			Sfx.play("climb")
			Game.say("Đã lên tàu. Ra bánh lái nhấn F để cầm lái.")
		"sea_chest":
			var c3: Dictionary = _foot_opt["chest"]
			var g3: int = c3["gold"]
			Game.add_gold(g3)
			Game.chests_opened.append(c3["id"])
			(c3["node"] as Node3D).queue_free()
			((_foot_opt["site"] as Node).get("chests") as Array).erase(c3)
			Sfx.play("chest_open")
			Sfx.play("coin")
			Game.say("Rương dưới đáy biển: +%s vàng." % HUD.fmt(g3))
			Game.save_game()


func _update_loot(delta: float) -> void:
	var keep: Array = []
	for l: Dictionary in loot:
		var n: Node3D = l["node"]
		l["ttl"] = float(l["ttl"]) - delta
		var p := n.global_position
		n.global_position.y = Waves.height(p.x, p.z) - 0.35
		n.rotation.y += float(l["spin"]) * delta
		var got := false
		if is_instance_valid(player_ship) and not player_ship.sinking and player_aboard():
			if p.distance_to(player_ship.global_position) < player_ship.half_len + 9.0:
				got = true
				Game.add_gold(int(l["gold"]))
				Sfx.play("coin")
				Game.say("Vớt được hàng: +%s vàng." % HUD.fmt(int(l["gold"])))
				Game.save_game()
		if got or float(l["ttl"]) <= 0.0:
			n.queue_free()
		else:
			keep.append(l)
	loot = keep


func _update_enemies(delta: float) -> void:
	var origin := focus_position()
	var keep: Array = []
	for e: Ship in enemies:
		if not is_instance_valid(e):
			continue
		if e.global_position.distance_to(origin) > 2700.0 and not e.sinking and not e.boarded:
			e.queue_free()
			continue
		keep.append(e)
	enemies = keep
	_spawn_t -= delta
	if _spawn_t <= 0.0 and enemies.size() < MAX_ENEMIES:
		_spawn_t = 6.0
		_spawn_enemy(true)


func _update_camera() -> void:
	if mode != Mode.SAIL or not is_instance_valid(player_ship):
		return
	var s := player_ship
	cam_yaw += wrapf(s.rotation.y - _prev_heading, -PI, PI)
	_prev_heading = s.rotation.y
	var target := s.global_position + Vector3(0, float(s.spec["freeboard"]) + 5.0, 0)
	var off := Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)) * cam_dist
	var pos := target + off
	pos.y = maxf(pos.y, Waves.height(pos.x, pos.z) + 1.5)
	ship_cam.global_position = pos
	ship_cam.look_at(target)


# ---------- Bắn pháo ----------

func _find_target(side: int) -> Variant:
	var s := player_ship
	var sd := s.right() * (-1.0 if side == 0 else 1.0)
	var best: Ship = null
	var best_d := 320.0
	for e: Ship in enemies:
		if not is_instance_valid(e) or e.sinking:
			continue
		var to := e.global_position - s.global_position
		to.y = 0.0
		var d := to.length()
		if d > best_d or d < 1.0:
			continue
		if (to / d).dot(sd) < 0.70:
			continue
		best = e
		best_d = d
	if best == null:
		return null
	return best.global_position + best.velocity * (best_d / Game.BALL_SPEED)


func _player_fire(side: int) -> void:
	var s := player_ship
	if not is_instance_valid(s) or not s.can_fire(side) or s.boarded:
		return
	s.fire(side, _find_target(side), 1.0)


func _camera_side() -> int:
	var look := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	return 1 if look.dot(player_ship.right()) > 0.0 else 0


# ---------- Cửa hàng ----------

func shop_buy(id: String) -> void:
	var was_owned: bool = Game.owned.has(id)
	var err := Game.buy_or_switch(id)
	if err != "":
		Game.say(err)
		return
	Sfx.play("coin")
	var xf := _land_island.mooring if is_instance_valid(_land_island) and _land_island.has_port else player_ship.global_transform
	_spawn_player_ship(xf)
	var nm := str(Game.current_spec()["name"])
	Game.say(("Đã chuyển sang %s." if was_owned else "Chúc mừng! %s giờ là của bạn.") % nm)
	hud.refresh_shop()


func shop_repair() -> void:
	var s := player_ship
	var cost := int(ceil((s.max_hp - s.hp) * 1.5))
	if cost <= 0 or Game.gold < cost:
		return
	Game.add_gold(-cost)
	s.repair_full()
	Game.hp_frac = 1.0
	Game.save_game()
	Sfx.play("coin")
	Game.say("Tàu đã được sửa xong.")
	hud.refresh_shop()


func quit_game() -> void:
	if is_instance_valid(player_ship):
		Game.hp_frac = clampf(player_ship.hp / player_ship.max_hp, 0.05, 1.0)
	Game.save_game()
	Engine.time_scale = 1.0
	get_tree().quit()


# ---------- Phím, chuột ----------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and hud.modal == "" and not _dead:
		var mm := event as InputEventMouseMotion
		if mode == Mode.FOOT:
			character.look(mm.relative.x, mm.relative.y)
		else:
			cam_yaw -= mm.relative.x * 0.004
			cam_pitch = clampf(cam_pitch + mm.relative.y * 0.003, 0.04, 1.25)
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if hud.modal == "dialogue" and mb.button_index == MOUSE_BUTTON_LEFT:
			hud.advance_dialogue()
		elif hud.modal == "" and not _dead:
			if mode == Mode.SAIL:
				if mb.button_index == MOUSE_BUTTON_LEFT:
					_player_fire(_camera_side())
				elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
					cam_dist = maxf(18.0, cam_dist * 0.9)
				elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					cam_dist = minf(280.0, cam_dist * 1.1)
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				_foot_attack()
		return
	if event.is_action_pressed("pause"):
		if hud.modal != "":
			hud.close_modal()
		else:
			hud.open_pause()
	elif event.is_action_pressed("interact") or (event.is_action_pressed("jump") and hud.modal == "dialogue"):
		if hud.modal == "dialogue":
			hud.advance_dialogue()
		elif hud.modal == "":
			_interact()
	elif event.is_action_pressed("map"):
		hud.toggle_map()
	elif event.is_action_pressed("help") and hud.modal == "":
		hud.toggle_help()
	elif hud.modal == "" and not _dead and mode == Mode.SAIL:
		if event.is_action_pressed("leave_helm") and is_instance_valid(player_ship) and not player_ship.sinking:
			_enter_deck(ShipLayout.helm_pos(player_ship.prof) + Vector3(0.9, 0, 0.3), 0.0)
			Game.say("Bạn rời bánh lái. Tàu giữ nguyên buồm và đi thẳng.")
		elif event.is_action_pressed("board") and _board_opt != null:
			_start_boarding(_board_opt)


func _foot_attack() -> void:
	var ch := character
	if ch.aiming:
		ch.shoot()
	elif _stealth_target != null and is_instance_valid(_stealth_target):
		ch.stealth_kill(_stealth_target)
	else:
		ch.attack()


# ---------- Kịch bản kiểm thử (chỉ chạy khi đặt biến môi trường GM_SCENE) ----------

func _shot(suffix := "") -> void:
	var path := OS.get_environment("GM_SHOT")
	if path == "":
		return
	if suffix != "":
		path = path.replace(".png", "_" + suffix + ".png")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _test_ship() -> void:
	var id := OS.get_environment("GM_SHIP")
	if id != "":
		Game.add_gold(99999)
		shop_buy(id)


func _test_land_wild() -> Island:
	var isl: Island = islands[5]
	player_ship.global_position = isl.position + Vector3(isl.radius + 40.0, 0, 0)
	player_ship.anchored = false
	await _wait(0.5)
	_land_opt = _compute_land_option()
	if not _land_opt.is_empty():
		_do_land(_land_opt)
	await _wait(0.5)
	return isl


func _run_scenario() -> void:
	var scene := OS.get_environment("GM_SCENE")
	print("SCENARIO ", scene)
	hud.set_help(scene == "help")
	match scene:
		"sail":
			_test_ship()
			player_ship.anchored = false
			player_ship.sail_level = 2
			player_ship.rotation.y += 1.2
			await _wait(7.0)
			print("FPS ", Engine.get_frames_per_second())
			await _shot()
		"battle":
			player_ship.global_position = Vector3(600, 0, -300)
			player_ship.rotation.y = 0.0
			player_ship.anchored = false
			player_ship.sail_level = 1
			_spawn_enemy(true)
			var e: Ship = enemies[enemies.size() - 1]
			e.global_position = player_ship.global_position + Vector3(95, 0, -20)
			e.rotation.y = 0.0
			_prev_heading = 0.0
			cam_yaw = -1.0
			cam_pitch = 0.22
			cam_dist = 75.0
			await _wait(1.5)
			_player_fire(1)
			await _wait(0.75)
			await _shot("a")
		"port":
			await _wait(0.5)
			_do_land({"type": "port", "island": islands[0]})
			await _wait(1.0)
			await _shot("pier")
			var isl: Island = islands[0]
			var npc: Node3D = isl.npcs[0]
			character.place(npc.global_position + Vector3(2.2, 0.3, 1.2), 0.9)
			await _wait(1.2)
			await _shot("npc")
			var tc := isl.surface_point(isl.town_center.x, isl.town_center.y)
			character.place(tc + Vector3(0, 0.4, 0), atan2(isl.port_dir.x, isl.port_dir.y))
			await _wait(1.2)
			await _shot("town")
		"shop":
			await _wait(0.5)
			_do_land({"type": "port", "island": islands[0]})
			await _wait(0.5)
			Game.add_gold(60000)
			hud.open_shop("Cảng Bình Minh")
			await _wait(0.6)
			await _shot("a")
			hud.close_modal()
		"map":
			await _wait(1.0)
			hud.toggle_map()
			await _wait(0.5)
			await _shot()
		"help":
			await _wait(1.0)
			await _shot()
		"deck":
			# Đi trên boong, leo cột buồm, xuống khoang.
			_test_ship()
			await _wait(0.5)
			var pr := player_ship.prof
			_enter_deck(ShipLayout.helm_pos(pr) + Vector3(0.9, 0, 0.3), 0.0)
			await _wait(1.0)
			await _shot("helm")
			character.enter_ship(player_ship, ShipLayout.gangway(pr, 1.0) - Vector3(1.0, 0, 0), "deck", 0.6)
			await _wait(0.8)
			await _shot("mid")
			var m: Dictionary = player_ship.mast_list[0]
			var path := ShipLayout.shroud_path(pr, m, 1.0)
			character.start_climb(path[0], path[1], "mast", false, m)
			character.climb["u"] = 0.5
			character.cam_yaw = -1.2
			await _wait(0.6)
			await _shot("climb")
			character.climb["u"] = 0.999
			Input.action_press("move_fwd")
			await _wait(0.4)
			Input.action_release("move_fwd")
			character.cam_pitch = -0.5
			await _wait(0.6)
			print("LEVEL ", character.level)
			await _shot("top")
			character.enter_ship(player_ship, ShipLayout.hold_entry(pr), "hold", PI)
			await _wait(0.8)
			await _shot("hold_aft")
			character.cam_yaw = 0.0
			await _wait(0.5)
			await _shot("hold_fwd")
		"camp":
			var isl2: Island = await _test_land_wild()
			print("CAMPS ", island_list(isl2, "camps").size(), " TOWERS ", island_list(isl2, "towers").size(), " BUSHES ", island_list(isl2, "bushes").size(), " FIGHTERS ", _island_fighters.size())
			await _shot("beach")
			if not _island_fighters.is_empty():
				var f: Fighter = _island_fighters[0]
				var fd := f.facing_dir()
				var q := f.position - fd * 6.0
				character.place(Vector3(q.x, terrain_height(q) + 0.3, q.z), atan2(-fd.x, -fd.z))
				character.crouching = true
				await _wait(1.0)
				await _shot("sneak")
				q = f.position - f.facing_dir() * 1.4
				character.place(Vector3(q.x, terrain_height(q) + 0.3, q.z), atan2(-fd.x, -fd.z))
				await _wait(0.3)
				_update_foot()
				print("STEALTH TARGET ", _stealth_target != null)
				_interact()
				await _wait(0.5)
				await _shot("kill")
				await _wait(1.5)
				print("F0 ALIVE ", f.alive, " GOLD ", Game.gold)
				character.crouching = false
				for g: Fighter in _island_fighters:
					if g.alive:
						g.alert(character)
				await _wait(2.5)
				character.attack()
				await _wait(0.25)
				await _shot("fight")
				await _wait(4.0)
				print("PLAYER HP ", character.hp)
			var tws := island_list(isl2, "towers")
			if not tws.is_empty():
				var tw: Dictionary = tws[0]
				_dead = false
				hud.fade(0.0, 0.0)
				character.revive()
				_clear_island_fighters()
				character.place((tw["base"] as Vector3) + Vector3(0, 0.3, 0), 0.0)
				await _wait(0.5)
				await _shot("tower")
				character.start_climb(tw["base"], tw["top"], "tower", false, tw)
				character.climb["u"] = 0.999
				Input.action_press("move_fwd")
				await _wait(0.4)
				Input.action_release("move_fwd")
				await _wait(1.0)
				print("TOWER LEVEL ", character.level, " Y ", character.global_position.y, " VIEW ", Game.viewpoints)
				await _shot("tower_top")
		"board":
			_test_ship()
			player_ship.global_position = Vector3(600, 0, -300)
			player_ship.rotation.y = 0.0
			player_ship.anchored = false
			_spawn_enemy(true)
			var e2: Ship = enemies[enemies.size() - 1]
			e2.global_position = player_ship.global_position + Vector3(40, 0, 0)
			e2.hp = e2.max_hp * 0.3
			await _wait(0.5)
			_board_opt = _find_board_target()
			print("BOARD TARGET ", _board_opt != null)
			if _board_opt != null:
				_start_boarding(_board_opt)
				await _wait(1.0)
				await _shot("start")
				await _wait(2.5)
				character.local.x = ShipLayout.deck_half_width(player_ship.prof, character.local.z) * float(_boarding["side"])
				_update_foot()
				print("FOOT OPT ", _foot_opt.get("type", "none"))
				_stealth_target = null
				_interact()
				await _wait(1.2)
				print("ON ENEMY SHIP ", character.ship == e2)
				await _shot("fight")
				for i in 40:
					if _boarding.is_empty():
						break
					for c: Fighter in e2.crew:
						if is_instance_valid(c) and c.alive and i > 6:
							c.hurt(60.0, character, "sword")
							break
					await _wait(0.4)
				print("BOARDING DONE ", _boarding.is_empty(), " GOLD ", Game.gold, " SAIL ", mode == Mode.SAIL, " HP ", character.hp)
				await _wait(1.0)
				await _shot("end")
		"dive":
			_test_ship()
			var sd: Dictionary = DIVE_SITES[int(OS.get_environment("GM_SITE")) if OS.get_environment("GM_SITE") != "" else 1]
			player_ship.global_position = Vector3(float(sd["x"]) + 12.0, 0, float(sd["z"]))
			player_ship.rotation.y = 0.0
			await _wait(0.6)
			_enter_deck(ShipLayout.gangway(player_ship.prof, 1.0), -PI * 0.5)
			await _wait(0.5)
			_update_foot()
			print("DECK OPT ", _foot_opt.get("type", "none"), " SITES ", dive_sites.size())
			_dive_off_ship(1.0)
			await _wait(0.4)
			await _shot("jump")
			await _wait(2.0)
			print("LEVEL ", character.level, " Y ", snappedf(character.global_position.y, 0.1))
			await _shot("surface")
			Input.action_press("crouch")
			await _wait(3.5)
			Input.action_release("crouch")
			print("UNDERWATER ", character.underwater, " Y ", snappedf(character.global_position.y, 0.1), " BREATH ", snappedf(character.breath, 0.01))
			character.cam_pitch = -0.1
			await _wait(0.5)
			await _shot("under")
			var site4 := _nearest_site(character.global_position, 40.0)
			if site4 != null:
				var chs: Array = site4.get("chests")
				print("SITE chests=", chs.size(), " pearls=", (site4.get("pearls") as Array).size(), " sharks=", (site4.get("sharks") as Array).size(), " floor=", site4.call("floor_y", float(sd["x"]), float(sd["z"])))
				if not chs.is_empty():
					var cn4: Node3D = chs[0]["node"]
					character.global_position = cn4.global_position + Vector3(1.6, 0.4, 1.3)
					character.cam_yaw = atan2(2.5, 2.0)
					await _wait(1.0)
					await _shot("wreck")
					_update_foot()
					print("SWIM OPT ", _foot_opt.get("type", "none"))
					_interact()
					print("GOLD ", Game.gold)
			Input.action_press("jump")
			await _wait(9.0)
			Input.action_release("jump")
			print("SURFACED ", not character.underwater, " BREATH ", snappedf(character.breath, 0.01))
			character.global_position = player_ship.global_position + player_ship.right() * (player_ship.half_beam + 1.5) + Vector3(0, -1.2, 0)
			await _wait(0.5)
			_update_foot()
			print("SWIM OPT ", _foot_opt.get("type", "none"))
			_interact()
			await _wait(0.5)
			print("BACK ON DECK ", character.ship == player_ship, " ", character.level)
		"auto":
			# Chạy lướt qua mọi luồng chính để bắt lỗi script.
			player_ship.anchored = false
			player_ship.sail_level = 2
			await _wait(3.0)
			_player_fire(0)
			_player_fire(1)
			await _wait(1.5)
			var pr2 := player_ship.prof
			_enter_deck(ShipLayout.helm_pos(pr2) + Vector3(0.9, 0, 0.3), 0.0)
			await _wait(0.5)
			Input.action_press("move_fwd")
			await _wait(1.0)
			Input.action_release("move_fwd")
			var m2: Dictionary = player_ship.mast_list[0]
			character.enter_ship(player_ship, ShipLayout.shroud_foot(pr2, m2, 1.0), "deck", 0.0)
			await _wait(0.2)
			_update_foot()
			print("DECK OPT ", _foot_opt.get("type", "none"))
			_interact()
			Input.action_press("move_fwd")
			await _wait(12.0)
			Input.action_release("move_fwd")
			print("AFTER CLIMB ", character.level)
			_update_foot()
			_interact()
			Input.action_press("move_back")
			await _wait(12.0)
			Input.action_release("move_back")
			print("AFTER DESCENT ", character.level)
			character.enter_ship(player_ship, ShipLayout.hatch_pos(pr2) + Vector3(1.2, 0, 0), "deck", 0.0)
			await _wait(0.2)
			_update_foot()
			_interact()
			await _wait(0.5)
			print("HOLD ", character.level)
			_update_foot()
			_interact()
			await _wait(0.3)
			character.enter_ship(player_ship, ShipLayout.helm_pos(pr2), "deck", 0.0)
			_update_foot()
			_interact()
			print("BACK AT HELM ", mode == Mode.SAIL)
			# Nhảy xuống biển, lặn, leo lên lại.
			_enter_deck(ShipLayout.gangway(pr2, 1.0), -PI * 0.5)
			_dive_off_ship(1.0)
			await _wait(2.5)
			Input.action_press("crouch")
			await _wait(1.5)
			Input.action_release("crouch")
			print("SWIM ", character.level, " under=", character.underwater)
			Input.action_press("jump")
			await _wait(3.0)
			Input.action_release("jump")
			character.global_position = player_ship.global_position + player_ship.right() * (player_ship.half_beam + 1.5) + Vector3(0, -1.2, 0)
			await _wait(0.3)
			_update_foot()
			_interact()
			print("ABOARD ", character.ship == player_ship, " SITES ", dive_sites.size())
			character.enter_ship(player_ship, ShipLayout.helm_pos(pr2), "deck", 0.0)
			_update_foot()
			_interact()
			_do_land({"type": "port", "island": islands[0]})
			await _wait(0.6)
			var n2: Node3D = islands[0].npcs[0]
			character.place(n2.global_position + Vector3(1.5, 0.3, 0.5), 0.0)
			await _wait(0.4)
			_update_foot()
			print("FOOT OPT ", _foot_opt.get("type", "none"))
			_interact()
			hud.advance_dialogue()
			hud.advance_dialogue()
			print("MODAL ", hud.modal)
			Game.add_gold(90000)
			for s: Dictionary in Game.SHIPS:
				shop_buy(str(s["id"]))
				await _wait(0.3)
			hud.close_modal()
			character.attack()
			await _wait(1.0)
			_do_board()
			var isl3: Island = await _test_land_wild()
			# Hạ gục lén: một lính quay lưng, mình cúi sát phía sau.
			var solo := Fighter.spawn(self, self, character.global_position + Vector3(0, 0, 0), "enemy", "pirate")
			solo.rotation.y = 0.0
			character.place(solo.position - solo.facing_dir() * 1.4 + Vector3(0, 0.3, 0), 0.0)
			character.crouching = true
			var saved := _island_fighters
			_island_fighters = []
			for g0: Fighter in saved:
				combatants.erase(g0)
			await _wait(0.4)
			_update_foot()
			print("STEALTH TARGET ", _stealth_target == solo)
			_interact()
			await _wait(1.0)
			print("STEALTH KILL ", not solo.alive)
			character.crouching = false
			for g0: Fighter in saved:
				combatants.append(g0)
			_island_fighters = saved
			print("WILD fighters=", _island_fighters.size(), " camps=", island_list(isl3, "camps").size())
			for g2: Fighter in _island_fighters:
				g2.alert(character)
			await _wait(3.0)
			character.attack()
			await _wait(1.0)
			Input.action_press("aim")
			await _wait(0.5)
			character.shoot()
			await _wait(0.5)
			Input.action_release("aim")
			for g3: Fighter in _island_fighters:
				g3.hurt(999.0, character, "sword")
			await _wait(1.0)
			_dead = false
			character.revive()
			_do_board()
			player_ship.global_position = Vector3(600, 0, -300)
			_spawn_enemy(true)
			var e3: Ship = enemies[enemies.size() - 1]
			e3.global_position = player_ship.global_position + Vector3(40, 0, 0)
			e3.hp = e3.max_hp * 0.3
			await _wait(0.4)
			_board_opt = _find_board_target()
			if _board_opt != null:
				_start_boarding(_board_opt)
				await _wait(4.0)
				for c2: Variant in (_boarding["foes"] as Array).duplicate():
					if is_instance_valid(c2) and (c2 as Fighter).alive:
						(c2 as Fighter).hurt(999.0, character, "sword")
				await _wait(4.0)
			print("BOARDING CLEARED ", _boarding.is_empty(), " MODE SAIL ", mode == Mode.SAIL)
			player_ship.take_damage(99999.0, player_ship.global_position, null)
			await _wait(8.0)
			print("RESPAWNED dead=", _dead, " hp=", player_ship.hp)
			print("AUTO OK enemies=", enemies.size())
	get_tree().quit()
