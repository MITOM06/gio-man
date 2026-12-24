class_name Hunt
extends Node3D
## Săn cá lớn bằng xuồng và lao móc.
## Tàu đủ lớn để chở xuồng (Game.carries_boat) tới vùng săn, đi chậm, [F]: cảnh ngắn người phóng lao đứng mũi xuồng
## rồi máy quay lùi ra thấy con mồi. Trên xuồng: W A S D chèo, chuột phải ngắm, giữ chuột trái gồng lao, thả để phóng
## (vòng ngắm càng nhỏ càng mạnh và chuẩn). Lao có dây nối về xuồng; cá bị móc kéo xuồng theo. [F] về tàu.
## Cá đánh trúng 3 lần là lật xuồng.

const ZONES := [
	{"id": "hz_dong", "name": "Bãi săn Mỏm Đông", "pos": Vector3(3700, 0, 1000), "r": 240.0, "kinds": ["white", "ray"]},
	{"id": "hz_bac", "name": "Bãi săn Gió Lạnh", "pos": Vector3(2600, 0, -3200), "r": 240.0, "kinds": ["sperm", "orca", "white"]},
	{"id": "hz_tay", "name": "Bãi săn Khói Xa", "pos": Vector3(-2200, 0, 3500), "r": 240.0, "kinds": ["humpback", "ray", "orca"]},
	{"id": "hz_nam", "name": "Bãi săn Răng Trắng", "pos": Vector3(-1500, 0, -3700), "r": 240.0, "kinds": ["white", "white", "humpback"]},
]
const BOAT_HP := 3
const ROPE := 28.0
const THROW_SPEED := 30.0         # vận tốc lao khi gồng đủ lực
const THROW_SPEED_MIN := 13.0      # thả ngay: lao yếu
const CHARGE_T := 1.1              # giữ chừng này là đầy lực
const TIRE_T := 2.2                # giữ quá chừng này thì tay run, vòng ngắm nở lại
const INTRO_T := 4.8               # cảnh mở đầu
const FADE_T := 0.6                # tối dần khi về tàu
const THROW_CD := 1.1
const BASE_DMG := 34.0
const GOLD_PER_HP := 1.2          # hạ cá được chừng này vàng mỗi điểm máu của nó (I2: 2,5 -> 1,2; da, dầu, răng vẫn đủ)

var world: Node
var active := false
var state := "idle"          # idle | intro | hunting | returning | capsized
var _return_t := 0.0
var zone: Dictionary = {}
var fish: Array = []          # BigFish đang sống / đang nổi
var boat: Node3D
var boat_hp := BOAT_HP
var hooked: BigFish = null
var kills := 0

var _zone_fish := {}          # id vùng -> Array cá
var _cool := {}               # id vùng -> thời gian chờ thả cá mới
var _cam: Camera3D
var _cam_yaw := 0.0
var _cam_pitch := 0.35
var _aiming := false
var _throw_t := 0.0
var _speed := 0.0
var _yaw := 0.0
var _rock := 0.0
var _hunter: Human
var _rowers: Array = []
var _harpoon: Dictionary = {}     # lao đang bay: {node, vel, t}
var _rope_mesh: MeshInstance3D
var _arc_mesh: MeshInstance3D
var _intro_t := 0.0
var _quarry: BigFish
var _charge_t := -1.0             # < 0: không gồng
var _throw_q := 1.0               # lực của cú phóng gần nhất 0..1
var _throw_anim := -1.0           # >= 0: đang vung tay
var _wound := 0.0                 # lực lúc thả (dáng vung bắt đầu từ đây)
var _kick_t := 0.0
var _pose: HunterPose
var _fade := 0.0
var _ui: CanvasLayer
var _bars: Control
var _black: ColorRect
var _ring: Control
var _ring_at := Vector2.ZERO
var _done_t := -1.0
var _flip_t := -1.0
var _oars: Array = []             # [{node, side ±1 (+X / -X), rower}]
var _poses: Array = []            # RowPose của từng người chèo
var _stroke := [0.0, 0.0]         # pha chèo mạn -X, mạn +X
var _power := [0.0, 0.0]          # biên độ chèo mỗi mạn (0 = gác chèo)
var _held: MeshInstance3D         # cây lao trong tay người phóng


func setup(w: Node) -> void:
	world = w
	_cam = Camera3D.new()
	_cam.far = 7000.0
	_cam.near = 0.2
	_cam.fov = 62.0
	add_child(_cam)
	_rope_mesh = _line_node(Color(0.30, 0.22, 0.12))
	_arc_mesh = _line_node(Color(1.0, 0.85, 0.3, 0.85))
	_build_ui()


## Dải đen điện ảnh, màn tối chuyển cảnh và vòng ngắm lực.
func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 20
	add_child(_ui)
	_ring = Control.new()
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	_ui.add_child(_ring)
	_bars = Control.new()
	_bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.visible = false
	_ui.add_child(_bars)
	for top: bool in [true, false]:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.anchor_right = 1.0
		r.anchor_top = 0.0 if top else 1.0 - Cutscene.BAR
		r.anchor_bottom = Cutscene.BAR if top else 1.0
		_bars.add_child(r)
	var hint := Label.new()
	hint.text = "[F / Space / Esc] bỏ qua"
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0 - Cutscene.BAR * 0.5
	hint.anchor_bottom = hint.anchor_top
	hint.offset_left = -360.0
	hint.offset_right = -24.0
	hint.offset_top = -14.0
	hint.offset_bottom = 14.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.modulate = Color(1, 1, 1, 0.6)
	_bars.add_child(hint)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_black)

func _line_node(c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


# ---------- Vùng săn ----------

## Vùng săn mà tàu người chơi đang ở trong (hoặc {}).
func zone_at(p: Vector3, extra := 0.0) -> Dictionary:
	for z: Dictionary in ZONES:
		if Vector2(p.x - (z["pos"] as Vector3).x, p.z - (z["pos"] as Vector3).z).length() < float(z["r"]) + extra:
			return z
	return {}


## Tàu đang ở bãi săn nhưng quá nhỏ để chở xuồng: trả vùng đó (để nói rõ lý do), không thì {}.
func blocked_zone() -> Dictionary:
	var s: Ship = world.get("player_ship")
	if active or not is_instance_valid(s) or s.sinking or s.boarded or absf(s.speed) > 4.0 or Game.carries_boat(s.spec):
		return {}
	return zone_at(s.global_position, 60.0)


## Có thể xuống xuồng không: tàu chở được xuồng, trong vùng săn, đi chậm, không áp mạn.
func can_start() -> Dictionary:
	var s: Ship = world.get("player_ship")
	if active or not is_instance_valid(s) or s.sinking or s.boarded or absf(s.speed) > 4.0 or not Game.carries_boat(s.spec):
		return {}
	return zone_at(s.global_position, 60.0)


func _process(delta: float) -> void:
	if world == null:
		return
	_spawn_fish(delta)
	if _fade > 0.0 and state != "returning" and state != "intro":
		_fade = maxf(0.0, _fade - delta / FADE_T)
		_black.color.a = _fade
	_ring.queue_redraw()
	if not active:
		return
	match state:
		"intro":
			_do_intro(delta)
			return
		"hunting", "returning":
			_do_boat(delta)
		"capsized":
			_do_capsize(delta)
	_update_harpoon(delta)
	_draw_rope()
	_update_cam(delta)


# ---------- Cá ----------

func _spawn_fish(delta: float) -> void:
	var s: Ship = world.get("player_ship")
	if not is_instance_valid(s):
		return
	for z: Dictionary in ZONES:
		var id := str(z["id"])
		var list: Array = (_zone_fish.get(id, []) as Array).filter(func(f: Variant) -> bool: return is_instance_valid(f))
		_zone_fish[id] = list
		var zp: Vector3 = z["pos"]
		var near := Vector2(s.global_position.x - zp.x, s.global_position.z - zp.z).length() < 1100.0
		if not near:
			if not active or zone.get("id", "") != id:
				for f: Variant in list:
					(f as Node).queue_free()
				_zone_fish[id] = []
			continue
		_cool[id] = maxf(0.0, float(_cool.get(id, 0.0)) - delta)
		var alive_n := list.filter(func(f: Variant) -> bool: return (f as BigFish).alive).size()
		if alive_n < 2 and float(_cool[id]) <= 0.0:
			var kinds: Array = z["kinds"]
			var k: String = kinds[list.size() % kinds.size()]
			var f2 := BigFish.create(k, zp, float(z["r"]), randi())
			world.add_child(f2)
			f2.rammed.connect(_on_rammed)
			f2.died.connect(_on_fish_died)
			list.append(f2)
			fish.append(f2)
			_cool[id] = 40.0
	fish = fish.filter(func(f: Variant) -> bool: return is_instance_valid(f))


func spawn_test_fish(kind: String, at: Vector3) -> BigFish:
	var f := BigFish.create(kind, at, 40.0, randi())
	world.add_child(f)
	f.global_position = at
	f.rammed.connect(_on_rammed)
	f.died.connect(_on_fish_died)
	fish.append(f)
	if active:
		f.boat = boat
	return f


func _on_fish_died(f: BigFish) -> void:
	if f == hooked:
		hooked = null
	kills += 1
	var got: Array = []
	var lt := f.loot()
	for k: String in lt:
		var n := Economy.add_res(k, int(lt[k]))
		if n > 0:
			got.append("%d %s" % [n, tr(Economy.res_name(k)).to_lower()])
	var gold := int(f.max_hp * GOLD_PER_HP)
	Game.add_gold(gold)
	Sfx.play("coin")
	if got.is_empty():
		Game.say(tr("Hạ được %s: +%s vàng (kho đầy, không lấy được hàng).") % [tr(f.display_name), HUD.fmt(gold)])
	else:
		Game.say(tr("Hạ được %s: +%s vàng, %s.") % [tr(f.display_name), HUD.fmt(gold), ", ".join(got)])
	Game.save_game()
	if active and state == "hunting":
		_done_t = 4.0


func _on_rammed(f: BigFish) -> void:
	if not active or state != "hunting":
		return
	boat_hp -= 1
	_rock = 0.6
	Sfx.play("hit", boat.global_position, 6.0)
	FX.splash(world, boat.global_position)
	FX.hull_hit(world, boat.global_position + Vector3(0, 0.5, 0))
	if boat_hp <= 0:
		capsize()
	else:
		var msg := tr("%s quật đuôi trúng xuồng! Xuồng còn chịu được %d lần.") if f.last_attack == "slap" else tr("%s húc vào xuồng! Xuồng còn chịu được %d lần.")
		Game.say(msg % [tr(f.display_name), boat_hp])


# ---------- Bắt đầu / kết thúc ----------

func start(z: Dictionary) -> void:
	var s: Ship = world.get("player_ship")
	if not Game.carries_boat(s.spec):
		Game.say("Tàu nhỏ quá, không chở được xuồng săn.")
		return
	zone = z
	active = true
	state = "intro"
	_intro_t = 0.0
	boat_hp = BOAT_HP
	kills = 0
	hooked = null
	_done_t = -1.0
	_charge_t = -1.0
	_throw_anim = -1.0
	s.sail_level = 0
	s.speed = 0.0
	s.anchored = true
	# Xuồng đã ở dưới nước cạnh tàu (chuyển cảnh, không diễn đoạn hạ xuồng), mũi quay ra biển.
	_show_deck_boat(false)
	_build_boat()
	var d := s.right()
	var p := s.global_position + d * (s.half_beam + 16.0)
	if float(world.call("terrain_height", p)) > -1.5:
		d = -d
		p = s.global_position + d * (s.half_beam + 16.0)
	p.y = Waves.height(p.x, p.z) - 0.04
	_yaw = atan2(-d.x, -d.z)
	_speed = 0.0
	boat.global_position = p
	boat.rotation = Vector3(0, _yaw, 0)
	_place_quarry(p, d)
	_fade = 1.0
	_black.color.a = 1.0
	_bars.visible = true
	_cam.current = true
	_cam.fov = 48.0
	(world.get("hud") as CanvasLayer).visible = false
	world.get("hud").call("set_prompt", "")
	_do_intro(0.0)


## Xuồng săn lấy từ giá giữa boong (chiếc đầu): đang đi săn thì giá trống.
func _show_deck_boat(on: bool) -> void:
	var s: Ship = world.get("player_ship")
	if not is_instance_valid(s):
		return
	var sb := s.visual.get_node_or_null("DeckBoat0") as Node3D
	if sb != null:
		sb.visible = on


## Con mồi của cảnh mở đầu: một con trong bãi (chưa có thì thả), đặt trước mũi xuồng, bơi ngang qua.
func _place_quarry(p: Vector3, d: Vector3) -> void:
	_quarry = null
	var id := str(zone["id"])
	var list: Array = _zone_fish.get(id, [])
	for f: Variant in list:
		if is_instance_valid(f) and (f as BigFish).alive:
			_quarry = f
			break
	if _quarry == null:
		_quarry = BigFish.create(str((zone["kinds"] as Array)[0]), zone["pos"], float(zone["r"]), randi())
		world.add_child(_quarry)
		_quarry.rammed.connect(_on_rammed)
		_quarry.died.connect(_on_fish_died)
		list.append(_quarry)
		fish.append(_quarry)
		_zone_fish[id] = list
	var side := Vector3(-d.z, 0, d.x)
	var at := p + d * (11.0 + _quarry.length) - side * (3.0 + _quarry.length * 0.3)
	_quarry.global_position = Vector3(at.x, Waves.height(at.x, at.z) + float(BigFish.KINDS[_quarry.kind]["depth"]), at.z)
	_quarry._dir = side
	_quarry.global_transform.basis = Basis.looking_at(side, Vector3.UP, true)
	_quarry.state = "roam"
	_quarry._spout_t = 2.8
	_quarry.boat = null


## Xuồng nổi theo sóng: cao trung bình mũi / giữa / lái, chúi ngửa theo dốc sóng, nghiêng theo hai mạn.
func _float_boat(p: Vector3, roll: float) -> void:
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw)) * 2.9
	var r := Vector3(cos(_yaw), 0, -sin(_yaw)) * 1.2
	var hb := Waves.height(p.x + f.x, p.z + f.z)
	var hs := Waves.height(p.x - f.x, p.z - f.z)
	p.y = (hb + hs + Waves.height(p.x, p.z) * 2.0) * 0.25 - 0.02
	boat.global_position = p
	var hx := Waves.height(p.x + r.x, p.z + r.z) - Waves.height(p.x - r.x, p.z - r.z)
	# Giông: xuồng nhỏ chồm và lắc mạnh hơn dốc sóng.
	var rough: float = 1.0 + 0.4 * Waves.storm
	boat.rotation = Vector3(atan2(hb - hs, 5.8) * rough, _yaw, atan2(hx, 2.4) * 0.8 * rough + roll)


## Cảnh mở đầu: cận cảnh người phóng lao ở mũi xuồng ngoái trái, ngoái phải, rồi máy lùi cao ra thấy con mồi.
func _do_intro(delta: float) -> void:
	_intro_t += delta
	var t := _intro_t
	_float_boat(boat.global_position, sin(t * 1.7) * 0.015)
	_ocean_mask(true)
	_fade = maxf(0.0, 1.0 - t / 0.55)
	_black.color.a = _fade
	_hunter.rotation.y = PI
	_hunter.play(Human.A_IDLE)
	_row(delta, 0.0, 0.0)
	_pose.look = 0.85 * (smoothstep(0.5, 1.1, t) - smoothstep(1.35, 2.0, t)) - 0.85 * (smoothstep(1.35, 2.0, t) - smoothstep(2.45, 3.0, t))
	_hunter_pose(delta)
	_hold_harpoon()

	var fwd := -boat.global_transform.basis.z
	var right := boat.global_transform.basis.x
	var head := _hunter.global_position + Vector3(0, 1.5, 0)
	# Máy đứng bên tay không cầm lao để cán lao không che mặt.
	var near := head + fwd * (2.9 - t * 0.22) - right * (1.7 - t * 0.16) + Vector3(0, 0.05, 0)
	var near_look := head + Vector3(0, -0.22, 0)
	if is_instance_valid(_quarry):
		_quarry._depth = -0.4          # lưng và vây nhô lên cho cảnh mở đầu thấy rõ con mồi
	var q := _quarry.global_position if is_instance_valid(_quarry) else head + fwd * 30.0
	var wide := _hunter.global_position - fwd * 14.0 - right * 6.0 + Vector3(0, 11.0, 0)
	var k := smoothstep(2.5, 4.5, t)
	var pos := near.lerp(wide, k) - right * sin(PI * k) * 3.0
	_cam.fov = lerpf(46.0, 40.0, k)
	_cam.global_position = pos
	_cam.look_at(near_look.lerp(head.lerp(q, 0.55), smoothstep(2.6, 4.2, t)))
	if t >= INTRO_T:
		_end_intro()


func _end_intro() -> void:
	if state != "intro":
		return
	state = "hunting"
	_fade = 0.0
	_black.color.a = 0.0
	_bars.visible = false
	_pose.look = 0.0
	(world.get("hud") as CanvasLayer).visible = true
	var to := (_quarry.global_position - boat.global_position) if is_instance_valid(_quarry) else -boat.global_transform.basis.z
	_cam_yaw = atan2(-to.x, -to.z)
	_cam_pitch = 0.3
	_cam.fov = 62.0
	_update_cam(100.0)
	for f: Variant in fish:
		if is_instance_valid(f):
			(f as BigFish).boat = boat
	Game.say(tr("%s: giữ chuột trái gồng lao, thả để phóng.") % tr(str(zone["name"])))


## Xuồng săn: thân gỗ, người phóng lao đứng ở sạp mũi (-Z), hai người ngồi chèo quay mặt về lái.
func _build_boat() -> void:
	boat = Node3D.new()
	world.add_child(boat)
	var hull := MeshInstance3D.new()
	hull.mesh = Whaleboat.mesh()
	boat.add_child(hull)
	_hunter = Human.create("player")
	_hunter.position = Vector3(0, Whaleboat.BOW_Y, -2.55)
	_hunter.rotation.y = PI
	boat.add_child(_hunter)
	_rowers = []
	_poses = []
	_oars = []
	for i in 2:
		var z: float = Whaleboat.ROW_Z[i]
		var r := Human.create("sailor", 70 + i)
		r.position = Vector3(0, Whaleboat.FLOOR_Y, z + 0.34)
		boat.add_child(r)
		r.play(Human.A_SIT, 0.0)
		r.anim.seek(randf() * 1.5)
		var pose := RowPose.new()
		pose.weight = 1.0
		r.skeleton.add_child(pose)
		_rowers.append(r)
		_poses.append(pose)
		for sx: float in [-1.0, 1.0]:
			var o := MeshInstance3D.new()
			o.mesh = Whaleboat.oar_mesh()
			var zr := z + Whaleboat.LOCK_DZ
			o.position = Vector3(sx * (Whaleboat.half(zr) - 0.02), Whaleboat.sheer(zr) + 0.12, zr)
			boat.add_child(o)
			_oars.append({"node": o, "side": sx, "rower": i})
	_held = MeshInstance3D.new()
	_held.mesh = Whaleboat.harpoon_mesh()
	_held.top_level = true
	_held.visible = false
	boat.add_child(_held)
	_pose = HunterPose.new()
	_pose.weight = 1.0
	_hunter.skeleton.add_child(_pose)
	_stroke = [PI * 0.5 * 3.0, PI * 0.5 * 3.0]
	_power = [0.0, 0.0]


## Chèo theo lệnh: mỗi mạn một nhịp (rẽ thì một bên chèo tới, bên kia chèo lui). fwd, turn trong -1..1.
func _row(delta: float, fwd: float, turn: float) -> void:
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var v := clampf(fwd - turn * sx, -1.1, 1.1)
		var moving := absf(v) > 0.05
		var before := sin(float(_stroke[i]))
		if moving:
			_stroke[i] = fposmod(float(_stroke[i]) + delta * 3.3 * v, TAU)
		_power[i] = move_toward(float(_power[i]), 1.0 if moving else 0.0, delta * 2.5)
		# Lưỡi chèo vừa ăn nước: toé bọt.
		if moving and before <= 0.0 and sin(float(_stroke[i])) > 0.0:
			for o: Dictionary in _oars:
				if float(o["side"]) != sx:
					continue
				var tip := (o["node"] as Node3D).global_transform * Vector3(0, 0, Whaleboat.OAR_OUT - 0.2)
				tip.y = Waves.height(tip.x, tip.z) + 0.05
				FX.burst(world, tip, Color(0.95, 0.98, 1.0, 0.75), 7, Vector3.UP, 45.0, 0.8, 2.2, 0.5, 0.16, 1.6, Vector3(0, -8, 0))
			if i == 0:
				Sfx.play("splash", boat.global_position, -16.0)
	var lean := [0.0, 0.0]
	var grips := [[Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO]]
	for o2: Dictionary in _oars:
		var sx2: float = o2["side"]
		var k := 0 if sx2 < 0.0 else 1
		var ph: float = _stroke[k]
		var w: float = _power[k]
		# Lượt kéo (sin > 0): lưỡi ngập nước đi về lái; lượt trả chèo: nhấc lên đưa về mũi.
		var sweep := -0.46 * cos(ph) * w
		var dip := 0.11 + (0.15 * clampf(sin(ph) * 2.0, -0.2, 1.0)) * w
		var u := Vector3(sx2 * cos(sweep) * cos(dip), -sin(dip), sin(sweep) * cos(dip))
		var node: Node3D = o2["node"]
		node.transform.basis = Basis.looking_at(u, Vector3.UP, true)
		var grip := boat.global_transform * (node.position - u * (Whaleboat.OAR_IN - 0.02))
		var ri: int = o2["rower"]
		# Người chèo quay mặt về lái: tay trái ở mạn +X.
		grips[ri][0 if sx2 > 0.0 else 1] = grip
		lean[ri] = float(lean[ri]) + (0.12 - sin(sweep) * 0.75 * w) * 0.5
	for i2 in _poses.size():
		var pose: RowPose = _poses[i2]
		pose.hand_l = grips[i2][0]
		pose.hand_r = grips[i2][1]
		pose.lean = lean[i2]


## Cây lao trong tay: dựng đứng lúc nghỉ, vác ngang vai chĩa theo hướng ném lúc ngắm / gồng.
func _hold_harpoon() -> void:
	if not is_instance_valid(_held):
		return
	_held.visible = state != "capsized" and _harpoon.is_empty() and _throw_t <= 0.3 and _throw_anim < 0.0
	if not _held.visible:
		return
	var at := _hunter.global_transform * _pose.grip_r
	var ready := _aiming or _charge_t >= 0.0
	var d := _throw_dir() if ready else (boat.global_transform.basis * Vector3(0.02, 1.0, -0.12)).normalized()
	# Mũi lao là -Z của mesh.
	var basis := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT)
	_held.global_transform = Transform3D(basis, at + d * (0.12 if ready else 0.05))
	_pose.axis_r = (_hunter.global_transform.basis.inverse() * d).normalized()


## Lực đang gồng 0..1 (quá lâu thì mỏi, tụt bớt).
func charge() -> float:
	if _charge_t < 0.0:
		return 0.0
	return clampf(_charge_t / CHARGE_T, 0.0, 1.0) - clampf((_charge_t - TIRE_T) / 1.5, 0.0, 1.0) * 0.4


func charge_start() -> void:
	if state != "hunting" or _throw_t > 0.0 or not _harpoon.is_empty() or _charge_t >= 0.0:
		return
	_charge_t = 0.0
	Sfx.play("creak1", boat.global_position, -8.0)


func charge_release() -> void:
	if _charge_t < 0.0:
		return
	var q := charge()
	_charge_t = -1.0
	if state != "hunting":
		return
	# Gồng non thì lao lạng.
	var spread := lerpf(0.10, 0.004, q)
	var d := _throw_dir()
	d = d.rotated(Vector3.UP, randf_range(-spread, spread))
	d = d.rotated(d.cross(Vector3.UP).normalized(), randf_range(-spread, spread) * 0.6)
	throw_dir(d, q)


func _speed_for(q: float) -> float:
	return lerpf(THROW_SPEED_MIN, THROW_SPEED, clampf(q, 0.0, 1.0))


## Dáng người phóng: nghỉ, vác lao ngắm, gồng (ngả sau, vặn vai, kéo tay ra sau), vung (chúi cả người theo lao).
func _hunter_pose(delta: float) -> void:
	var grip_r := Vector3(-0.44, 1.14, 0.24)
	var grip_l := Vector3(0.22, 1.25, 0.45)
	var left := 0.0
	var lean := 0.0
	var twist := 0.0
	var rate := 12.0
	var q := charge()
	if _throw_anim >= 0.0:
		_throw_anim += delta
		var a := _throw_anim
		left = 1.0
		if a < 0.14:
			grip_r = Vector3(-0.16, 1.50, 0.62)
			grip_l = Vector3(0.40, 1.05, -0.05)
			lean = 0.35 + 0.3 * _wound
			twist = 0.3 + 0.3 * _wound
			rate = 34.0
		else:
			grip_r = Vector3(0.04, 0.88, 0.46)
			grip_l = Vector3(0.38, 1.00, -0.15)
			lean = 0.40 + 0.35 * _wound
			twist = 0.45
			rate = 9.0
		if a > 0.75:
			_throw_anim = -1.0
	elif _charge_t >= 0.0:
		var tired := clampf((_charge_t - TIRE_T) / 1.0, 0.0, 1.0)
		var shake := Vector3(sin(_charge_t * 47.0), sin(_charge_t * 39.0 + 1.0), sin(_charge_t * 53.0 + 2.0)) * (0.006 * q + 0.028 * tired)
		grip_r = Vector3(-0.36, 1.60, 0.05).lerp(Vector3(-0.44, 1.66, -0.44), q) + shake
		grip_l = Vector3(0.20, 1.30, 0.45).lerp(Vector3(0.14, 1.48, 0.60), q) + shake * 0.5
		left = 1.0
		lean = -0.26 * q
		twist = -0.15 - 0.6 * q
	elif _aiming:
		grip_r = Vector3(-0.36, 1.60, 0.05)
		left = 1.0
		twist = -0.15
	var k := 1.0 - exp(-rate * delta) if delta > 0.0 else 1.0
	_pose.grip_r = _pose.grip_r.lerp(grip_r, k)
	_pose.grip_l = _pose.grip_l.lerp(grip_l, k)
	_pose.left = lerpf(_pose.left, left, k)
	_pose.lean = lerpf(_pose.lean, lean, k)
	_pose.twist = lerpf(_pose.twist, twist, k)


## Vòng ngắm ở chỗ lao sẽ rơi: co dần theo lực, đầy lực thì sáng trắng, mỏi tay thì nở lại.
func _draw_ring() -> void:
	if state != "hunting" or _charge_t < 0.0:
		return
	var q := charge()
	var r := lerpf(84.0, 13.0, q)
	var full := q >= 0.97
	var col := Color(1, 1, 1, 0.95) if full else Color(1.0, 0.78, 0.25, 0.9)
	if _charge_t > TIRE_T:
		col = Color(1.0, 0.45, 0.3, 0.9)
	_ring.draw_arc(_ring_at, r, 0.0, TAU, 48, Color(0, 0, 0, 0.45), 6.0, true)
	_ring.draw_arc(_ring_at, r, 0.0, TAU, 48, col, 3.0, true)
	_ring.draw_arc(_ring_at, 13.0, 0.0, TAU, 32, Color(1, 1, 1, 0.3), 1.0, true)
	_ring.draw_circle(_ring_at, 2.5, col)


func return_to_ship() -> void:
	if state != "hunting":
		return
	state = "returning"
	_return_t = 0.0
	_charge_t = -1.0
	hooked = null
	_drop_harpoon()


func capsize() -> void:
	state = "capsized"
	_flip_t = 0.0
	_charge_t = -1.0
	_throw_anim = -1.0
	_pose.weight = 0.0
	_ocean_mask(false)
	_held.visible = false
	for p: Variant in _poses:
		(p as RowPose).weight = 0.0
	hooked = null
	_drop_harpoon()
	Sfx.play("sink", boat.global_position, -2.0)
	Game.say("Xuồng bị lật! Bơi về tàu.")


## Bỏ chuyến săn ngay (tàu chìm, được đón về, hồi sinh): dẹp xuồng, trả điều khiển cho tàu.
func abort() -> void:
	if not active:
		return
	if boat != null:
		boat.queue_free()
		boat = null
	_rowers = []
	_cam.current = false
	_end_hunt()
	_fade = 0.0
	_black.color.a = 0.0
	world.get("hud").call("set_prompt", "")


## Mặt biển không vẽ trong lòng xuồng.
func _ocean_mask(on: bool) -> void:
	var o: Variant = world.get("ocean")
	if o == null:
		return
	var v := Vector4.ZERO
	if on and boat != null:
		v = Vector4(boat.global_position.x, boat.global_position.z, boat.rotation.y, 1.0)
	(o as Ocean).set_boat_mask(v)


func _end_hunt() -> void:
	_ocean_mask(false)
	_show_deck_boat(true)
	_charge_t = -1.0
	_throw_anim = -1.0
	_bars.visible = false
	(world.get("hud") as CanvasLayer).visible = true
	_oars = []
	_poses = []
	active = false
	state = "idle"
	hooked = null
	_drop_harpoon()
	(_rope_mesh.mesh as ImmediateMesh).clear_surfaces()
	(_arc_mesh.mesh as ImmediateMesh).clear_surfaces()
	for f: Variant in fish:
		if is_instance_valid(f):
			(f as BigFish).boat = null
			(f as BigFish).hooked = false
	world.call("hunt_set_panel", "")


# ---------- Điều khiển xuồng ----------

func _do_boat(delta: float) -> void:
	var blocked: bool = world.call("ui_blocked")
	var iy := 0.0
	var ix := 0.0
	if state == "hunting" and not blocked:
		iy = Input.get_axis("move_back", "move_fwd")
		ix = Input.get_axis("move_left", "move_right")
		_aiming = Input.is_action_pressed("aim")
	else:
		_aiming = false
	if state == "returning":
		# Chuyển cảnh: tối dần rồi đã đứng trên boong.
		_return_t += delta
		_fade = clampf(_return_t / FADE_T, 0.0, 1.0)
		_black.color.a = _fade
		if _return_t >= FADE_T:
			_finish_aboard()
			return
	if blocked:
		_charge_t = -1.0
	elif _charge_t >= 0.0:
		_charge_t += delta
	_throw_t = maxf(0.0, _throw_t - delta)
	_speed = move_toward(_speed, iy * 3.4, 2.0 * delta)
	_yaw -= ix * 0.9 * delta * (0.4 + absf(_speed) / 3.4)
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var p := boat.global_position + fwd * _speed * delta
	# Dây căng: cá kéo xuồng.
	if hooked != null and is_instance_valid(hooked) and hooked.alive:
		var to_f := hooked.global_position - p
		to_f.y = 0.0
		var d := to_f.length()
		if d > ROPE:
			var pull := float(BigFish.KINDS[hooked.kind]["pull"])
			p += to_f.normalized() * minf(d - ROPE, pull * delta * 3.0)
			_yaw = lerp_angle(_yaw, atan2(-to_f.x, -to_f.z), 1.0 - exp(-0.8 * delta))
			if randf() < delta * 2.0:
				Sfx.play("climb", p, -6.0)
		if d > ROPE * 2.2:
			hooked.hooked = false
			hooked = null
			Game.say("Dây đứt, cá đã thoát.")
	# Tránh chạy vào thân tàu / đất.
	if float(world.call("terrain_height", p)) > -1.0:
		p = boat.global_position
		_speed = 0.0
	_rock = maxf(0.0, _rock - delta)
	var r := sin(Time.get_ticks_msec() * 0.03) * 0.25 * _rock / 0.6
	_float_boat(p, r)
	# Dừng tay chèo thì vẫn trôi theo trớn, chèo gác ngang.
	_row(delta, iy, ix)
	_ocean_mask(true)
	# Chân đứng yên trên sạp mũi, thân trên theo HunterPose; lúc ngắm / gồng / vung thì quay người theo hướng nhìn.
	_hunter.play(Human.A_IDLE)
	var face := PI
	if _aiming or _charge_t >= 0.0 or _throw_anim >= 0.0:
		face = wrapf(_cam_yaw - _yaw + PI, -PI, PI)
	_hunter.rotation.y = lerp_angle(_hunter.rotation.y, face, 1.0 - exp(-12.0 * delta))
	_hunter_pose(delta)
	_hold_harpoon()
	_draw_arc()
	if _done_t > 0.0:
		_done_t -= delta
		if _done_t <= 0.0 and state == "hunting":
			return_to_ship()
	_panel()


func _finish_aboard() -> void:
	var s: Ship = world.get("player_ship")
	boat.queue_free()
	boat = null
	_end_hunt()
	world.call("hunt_finish_aboard")
	Game.say("Đã về tàu." if kills == 0 else "Đã về tàu, hàng săn đã chất vào kho.")
	if is_instance_valid(s):
		Sfx.play("climb", s.global_position, -4.0)


func _do_capsize(delta: float) -> void:
	_flip_t += delta
	var k := clampf(_flip_t / 0.8, 0.0, 1.0)
	boat.rotation.z = lerpf(0.0, PI, k)
	var p := boat.global_position
	boat.global_position.y = Waves.height(p.x, p.z) - 0.2 - k * 0.4
	if k >= 1.0 and active:
		for rw: Variant in _rowers:
			(rw as Node).queue_free()
		_rowers = []
		_hunter.queue_free()
		var at := p + Vector3(1.5, 0, 0)
		at.y = Waves.height(at.x, at.z) - 1.0
		var wreck := boat
		boat = null
		_end_hunt()
		world.call("hunt_finish_in_water", at)
		get_tree().create_timer(25.0).timeout.connect(func() -> void:
			if is_instance_valid(wreck):
				wreck.queue_free())


# ---------- Lao móc ----------

func _drop_harpoon() -> void:
	var n: Variant = _harpoon.get("node")
	if is_instance_valid(n):
		(n as Node).queue_free()
	_harpoon = {}

func look(dx: float, dy: float) -> void:
	var ls: Vector2 = Settings.look_scale()
	_cam_yaw -= dx * 0.004 * ls.x
	_cam_pitch = clampf(_cam_pitch + dy * 0.003 * ls.y, -0.15, 1.2)


func _throw_dir() -> Vector3:
	var flat := Vector3(-sin(_cam_yaw), 0, -cos(_cam_yaw))
	# Camera càng cao thì ném càng gần (góc thấp); thấp thì ném vòng cao, xa hơn.
	var elev := lerpf(0.42, 0.05, clampf(inverse_lerp(-0.15, 1.0, _cam_pitch), 0.0, 1.0))
	return (flat * cos(elev) + Vector3.UP * sin(elev)).normalized()


func _hand() -> Vector3:
	return boat.global_transform * Vector3(0, Whaleboat.BOW_Y + 1.65, -2.55)


## Hướng ném để lao đi qua điểm `point` (thử các góc nâng, mô phỏng đường bay, chọn góc sát nhất).
func aim_at(point: Vector3) -> Vector3:
	var h := _hand()
	var flat := Vector3(point.x - h.x, 0, point.z - h.z).normalized()
	var best := flat
	var bd := 1e9
	for i in 60:
		var e := lerpf(-0.5, 0.9, i / 59.0)
		var d := flat * cos(e) + Vector3.UP * sin(e)
		var p := h
		var v := d * THROW_SPEED
		for k in 80:
			p += v * 0.02
			v.y -= 9.8 * 0.02
			var dd := p.distance_to(point)
			if dd < bd:
				bd = dd
				best = d
	return best


## Phóng theo hướng `dir` với lực q (0..1).
func throw_dir(dir: Vector3, q := 1.0) -> void:
	_throw_t = THROW_CD
	_throw_q = clampf(q, 0.0, 1.0)
	_wound = _throw_q
	_throw_anim = 0.0
	_kick_t = 1.0
	var n := MeshInstance3D.new()
	n.mesh = Whaleboat.harpoon_mesh()
	world.add_child(n)
	n.global_position = _hand()
	_harpoon = {"node": n, "vel": dir * _speed_for(_throw_q), "t": 0.0, "stuck": null, "q": _throw_q}
	n.look_at(n.global_position + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	Sfx.play("sword_swing", n.global_position, -2.0 + 8.0 * _throw_q)
	if _throw_q > 0.5:
		Sfx.play("jump_land", boat.global_position, -6.0 + 6.0 * _throw_q)     # chân dậm ván
		FX.shake(0.22 * _throw_q, 0.18)
		FX.kick(0.035 * _throw_q)


func _update_harpoon(delta: float) -> void:
	if _harpoon.is_empty():
		return
	var n: Node3D = _harpoon["node"]
	if not is_instance_valid(n):
		_harpoon = {}
		return
	_harpoon["t"] = float(_harpoon["t"]) + delta
	var stuck: Variant = _harpoon["stuck"]
	if stuck != null:
		# Lao cắm vào cá: đi theo cá; cá chết hoặc dây buông thì rút về.
		if is_instance_valid(stuck) and (stuck as BigFish).alive and hooked == stuck:
			n.global_position = (stuck as BigFish).global_position + Vector3(0, 0.6, 0)
			return
		n.queue_free()
		_harpoon = {}
		return
	var vel: Vector3 = _harpoon["vel"]
	var p := n.global_position
	var under := p.y < Waves.height(p.x, p.z)
	vel.y -= 9.8 * delta
	if under:
		vel *= exp(-3.0 * delta)
	var np := p + vel * delta
	_harpoon["vel"] = vel
	if vel.length() > 0.1:
		n.look_at(np + vel.normalized(), Vector3.UP)
	n.global_position = np
	if not under and np.y < Waves.height(np.x, np.z):
		FX.splash(world, Vector3(np.x, Waves.height(np.x, np.z), np.z))
		Sfx.play("splash", np, -4.0)
	# Trúng cá: khoảng cách từ đoạn bay tới trục thân cá.
	for f: Variant in fish:
		if not is_instance_valid(f) or not (f as BigFish).alive:
			continue
		var bf := f as BigFish
		var ax := bf.global_transform.basis.z.normalized()
		var c := bf.global_position
		var rel := np - c
		var along := clampf(rel.dot(ax), -bf.length * 0.5, bf.length * 0.5)
		var rad := bf.hit_radius()
		if (rel - ax * along).length() < rad:
			_hit(bf, n)
			return
	if float(_harpoon["t"]) > 3.0 or np.y < Waves.height(np.x, np.z) - 5.0:
		n.queue_free()
		_harpoon = {}


func _hit(bf: BigFish, n: Node3D) -> void:
	var q: float = _harpoon.get("q", 1.0)
	var dmg := BASE_DMG * (1.0 + 0.35 * Economy.level("gear", "lao")) * lerpf(0.45, 1.15, q)
	if hooked == bf:
		dmg *= 1.3   # móc rồi thì đâm sâu hơn
	hooked = bf
	bf.hooked = true
	bf.boat = boat
	_harpoon["stuck"] = bf
	# Cú trúng nặng tay: khựng hình, rung máy, cột nước.
	Sfx.play("hit", n.global_position, 2.0 + 8.0 * q)
	if q > 0.6:
		Sfx.play("jump_land", n.global_position, 8.0 * q)
		FX.hit_stop(0.04 + 0.07 * q)
		FX.shake(0.45 * q, 0.3)
		FX.splash(world, Vector3(n.global_position.x, Waves.height(n.global_position.x, n.global_position.z), n.global_position.z), 0.7 * q)
	bf.hurt(dmg)
	if bf.alive:
		Game.say(tr("Trúng %s! Dây đang căng.") % tr(bf.display_name))


# ---------- Vẽ dây, đường ngắm, camera, HUD ----------

func _draw_rope() -> void:
	var im := _rope_mesh.mesh as ImmediateMesh
	im.clear_surfaces()
	if boat == null or _harpoon.is_empty():
		return
	var n: Node3D = _harpoon["node"]
	if not is_instance_valid(n):
		return
	var a := boat.global_transform * Vector3(0, Whaleboat.sheer(Whaleboat.HL) + 0.1, -Whaleboat.HL - 0.03)
	var b := n.global_position
	var sag := 0.0 if _harpoon["stuck"] != null and a.distance_to(b) > ROPE * 0.95 else minf(2.5, a.distance_to(b) * 0.08)
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 21:
		var t := i / 20.0
		im.surface_add_vertex(a.lerp(b, t) - Vector3(0, sin(t * PI) * sag, 0))
	im.surface_end()


func _draw_arc() -> void:
	var im := _arc_mesh.mesh as ImmediateMesh
	im.clear_surfaces()
	if not _aiming and _charge_t < 0.0:
		return
	# Đường ngắm theo đúng lực đang gồng; chưa gồng thì vẽ mờ đường của cú đủ lực.
	var q := charge() if _charge_t >= 0.0 else 1.0
	(_arc_mesh.material_override as StandardMaterial3D).albedo_color.a = 0.85 if _charge_t >= 0.0 else 0.35
	var p := _hand()
	var v := _throw_dir() * _speed_for(q)
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 60:
		im.surface_add_vertex(p)
		p += v * 0.04
		v.y -= 9.8 * 0.04
		if p.y < Waves.height(p.x, p.z):
			im.surface_add_vertex(p)
			break
	im.surface_end()
	var vp := get_viewport().get_visible_rect().size
	_ring_at = vp * 0.5 if _cam.is_position_behind(p) else _cam.unproject_position(p).clamp(vp * 0.08, vp * 0.92)


func _update_cam(delta: float) -> void:
	if boat == null:
		return
	var target := boat.global_position + Vector3(0, 2.2, 0)
	var charging := _charge_t >= 0.0
	_kick_t = maxf(0.0, _kick_t - delta / 0.4)
	var dist := 6.2 if _aiming or charging else 9.2
	# Gồng thì máy siết lại, phóng thì giật lùi rồi mở góc.
	dist += sin(_kick_t * PI) * 1.4 * _throw_q
	_cam.fov = lerpf(_cam.fov, 62.0 - charge() * 9.0, 1.0 - exp(-9.0 * delta)) + sin(_kick_t * PI) * 2.2 * _throw_q
	var off := Vector3(sin(_cam_yaw) * cos(_cam_pitch), sin(_cam_pitch), cos(_cam_yaw) * cos(_cam_pitch)) * dist
	if _aiming or charging:
		var right := Vector3(cos(_cam_yaw), 0, -sin(_cam_yaw))
		target += right * 1.2
	var pos := target + off
	pos.y = maxf(pos.y, Waves.height(pos.x, pos.z) + 0.8)
	_cam.global_position = _cam.global_position.lerp(pos, 1.0 - exp(-10.0 * delta)) if state == "hunting" else pos
	_cam.look_at(target)


func _panel() -> void:
	var lines: Array = []
	lines.append(tr("%s  ·  xuồng còn %d/%d") % [tr(str(zone.get("name", ""))), boat_hp, BOAT_HP])
	if hooked != null and is_instance_valid(hooked):
		var n := int(round(hooked.hp / hooked.max_hp * 10.0))
		lines.append(tr("Đang móc: %s  %s%s") % [tr(hooked.display_name), "█".repeat(n), "░".repeat(10 - n)])
	lines.append(tr("Lao: %s") % (tr("đang gồng") if _charge_t >= 0.0 else tr("sẵn sàng") if _throw_t <= 0.0 and _harpoon.is_empty() else tr("đang thu dây")))
	world.call("hunt_set_panel", "\n".join(lines))
	var prompt := tr("W A S D: chèo  ·  chuột phải: ngắm  ·  giữ chuột trái: gồng, thả: phóng  ·  [F] về tàu")
	if state == "returning":
		prompt = ""
	world.get("hud").call("set_prompt", prompt)


## Nhận phím / chuột khi đang trên xuồng. Trả true nếu đã xử lý.
func handle_input(event: InputEvent) -> bool:
	if not active or state == "capsized":
		return false
	if state == "intro":
		if _intro_t > 0.4 and (event.is_action_pressed("interact") or event.is_action_pressed("jump")
				or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
			_end_intro()
		return true
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		look(mm.relative.x, mm.relative.y)
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if (event as InputEventMouseButton).pressed:
			charge_start()
		else:
			charge_release()
		return true
	if event.is_action_pressed("interact"):
		return_to_ship()
		return true
	return false
