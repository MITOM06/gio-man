class_name Hunt
extends Node3D
## Săn cá lớn bằng xuồng và lao.
## Tàu đủ lớn để chở xuồng (Game.carries_boat) tới bãi săn, đi chậm, [F]: cảnh ngắn người phóng lao đứng mũi xuồng rồi
## máy quay lùi ra thấy con mồi (mỗi chuyến đúng một con, bãi săn không có cá bơi sẵn).
## Trên xuồng: rê chuột nhìn quanh (người phóng xoay theo mọi hướng), giữ chuột trái gồng lao, thả để phóng vào giữa màn hình;
## W A S D chèo, không bấm thì hai người chèo tự giữ cự ly. Lao trúng thì cắm lại trên thân cá, rút cây khác phóng tiếp.
## Xuồng chịu BOAT_HP cú đánh, hư dần; cú cuối là cảnh cả nhóm nhảy xuống nước (hunt_scenes.gd) rồi bơi về tàu (hunt_swim.gd).
## Hạ được cá: thưởng ngay, cảnh kéo cá lên mạn, rồi chọn săn con to hơn hoặc thôi.

const ZONES := [
	{"id": "hz_dong", "name": "Bãi săn Mỏm Đông", "pos": Vector3(3700, 0, 1000), "r": 240.0, "kinds": ["white", "ray"]},
	{"id": "hz_bac", "name": "Bãi săn Gió Lạnh", "pos": Vector3(2600, 0, -3200), "r": 240.0, "kinds": ["sperm", "orca", "white"]},
	{"id": "hz_tay", "name": "Bãi săn Khói Xa", "pos": Vector3(-2200, 0, 3500), "r": 240.0, "kinds": ["humpback", "ray", "orca"]},
	{"id": "hz_nam", "name": "Bãi săn Răng Trắng", "pos": Vector3(-1500, 0, -3700), "r": 240.0, "kinds": ["white", "white", "humpback"]},
]
const BOAT_HP := 8
const THROW_SPEED := 34.0         # vận tốc lao khi gồng đủ lực
const THROW_SPEED_MIN := 25.0     # thả ngay: vẫn tới nơi, đâm nông hơn
const CHARGE_T := 0.8             # giữ chừng này là đầy lực
const TIRE_T := 5.0               # giữ quá chừng này thì tay run, lực tụt bớt
const INTRO_T := 4.8              # cảnh mở đầu
const FADE_T := 0.6               # tối dần khi về tàu
const THROW_CD := 1.1             # vung xong, với lấy cây lao khác trên giá, đưa lên vai
const GRAB_T := 0.72              # lúc tay chạm cây lao trên giá
const RACK_T := 4.0               # ô giá trống chừng này giây thì có cây khác
const AIM_NEAR := 4.0
const AIM_FAR := 45.0             # xa nhất ném tới được
const ASSIST := 0.075             # rad: ngắm lệch khỏi thân cá chừng này vẫn được đỡ về phía cá
const ROW_SPEED := 4.3
const ROW_TURN := 1.5             # rad/s, xoay được cả khi đứng yên
const AUTO_AFTER := 0.8           # không bấm W A S D chừng này giây thì người chèo tự giữ cự ly
const GRAV := 9.8
const DEAD_T := 5.0               # cá chết: chừng này giây nhìn nó nổi lên rồi mới sang cảnh kéo cá
## Hạ cá được chừng này vàng mỗi điểm máu của nó. I2: 2,5 -> 1,2. AH11: -> 0,5 (da, dầu, răng cũng bớt chừng ấy) vì giờ
## hạ một con nhanh hơn hẳn và săn liền nhiều con: vàng mỗi giờ của việc săn giữ như trước (EconModel).
const GOLD_PER_HP := 0.5
## Điểm trên xuồng (kể cả tầm với của mái chèo) không được lọt vào vỏ tàu.
const BOAT_PTS := [Vector3(0, 0.2, -3.7), Vector3(0, 0.2, 3.9), Vector3(-0.9, 0.2, -2.0), Vector3(0.9, 0.2, -2.0), Vector3(-0.9, 0.2, 2.2), Vector3(0.9, 0.2, 2.2),
	Vector3(-3.1, 0.2, 0.07), Vector3(3.1, 0.2, 0.07), Vector3(-3.1, 0.2, 1.57), Vector3(3.1, 0.2, 1.57)]

var world: Node
var active := false
var state := "idle"          # idle | intro | hunting | returning | finale | haul | choice
var zone: Dictionary = {}
var fish: Array = []         # BigFish của chuyến này (đúng một con còn sống)
var quarry: BigFish
var boat: Node3D
var boat_hp := BOAT_HP
var kills := 0
var level := 0               # nấc con mồi: 0 = con đầu, mỗi lần chọn săn con to hơn thêm một
var auto := false            # người chèo đang tự giữ cự ly
var scenes: HuntScenes
var _sea: SeaPatch.OpenSea
var swim: HuntSwim

var _cam: Camera3D
var _cam_yaw := 0.0
var _cam_pitch := 0.12
var _aiming := false
var _throw_t := 0.0
var _speed := 0.0
var _yaw := 0.0
var _yaw_v := 0.0
var _shove := Vector3.ZERO
var _rock := 0.0
var _idle_t := 0.0
var _hunter: Human
var _rowers: Array = []
var _men: Array = []              # hai người chèo: [{id thuỷ thủ thật (-1 = không có), outfit}]
var _fly: Array = []              # lao đang bay: [{node, vel, t, q}]
var _rack: Array = []             # [{node, t}]: cây lao trên giá, t > 0 = ô trống, còn chừng này giây
var _intro_t := 0.0
var _return_t := 0.0
var _charge_t := -1.0             # < 0: không gồng
var _throw_q := 1.0               # lực của cú phóng gần nhất 0..1
var _throw_anim := -1.0           # >= 0: đang vung tay / rút cây khác
var _wound := 0.0                 # lực lúc thả (dáng vung bắt đầu từ đây)
var _raise := 1.0                 # 0 = cây lao còn nằm trên giá, 1 = đã trong tay
var _slot := 0
var _kick_t := 0.0
var _duck := 0.0
var _pose: HunterPose
var _fade := 0.0
var _ui: CanvasLayer
var _bars: Control
var _black: ColorRect
var _ring: Control
var _aim_now: Dictionary = {}
var _done_t := -1.0
var _oars: Array = []             # [{node, side ±1 (+X / -X), rower}]
var _poses: Array = []            # RowPose của từng người chèo
var _stroke := [0.0, 0.0]         # pha chèo mạn -X, mạn +X
var _power := [0.0, 0.0]          # biên độ chèo mỗi mạn (0 = gác chèo)
var _held: MeshInstance3D         # cây lao trong tay người phóng
var _hull: MeshInstance3D
var _bilge: MeshInstance3D
var _holes := {}                  # ô vỏ đã vỡ (Whaleboat.hole_key)
var _hole_side := 0.0             # lệch về mạn nào (nghiêng theo)
var _from: Dictionary = {}        # trạng thái trước khi săn
var _prompt_t := 0.0
var _warned_once := false


func setup(w: Node) -> void:
	world = w
	_cam = Camera3D.new()
	_cam.far = 7000.0
	_cam.near = 0.2
	_cam.fov = 62.0
	add_child(_cam)
	_build_ui()
	scenes = HuntScenes.new()
	scenes.h = self
	add_child(scenes)
	swim = HuntSwim.new()
	swim.world = w
	add_child(swim)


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
	hint.name = "Skip"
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


# ---------- Vùng săn ----------

## Vùng săn mà tàu người chơi đang ở trong (hoặc {}).
func zone_at(p: Vector3, extra := 0.0) -> Dictionary:
	for z: Dictionary in ZONES:
		if Vector2(p.x - (z["pos"] as Vector3).x, p.z - (z["pos"] as Vector3).z).length() < float(z["r"]) + extra:
			return z
	return {}


func _ship_ready() -> bool:
	var s: Ship = world.get("player_ship")
	return not active and not swim.running and is_instance_valid(s) and not s.sinking and not s.boarded and absf(s.speed) <= 4.0


## Tàu đang ở bãi săn nhưng quá nhỏ để chở xuồng: trả vùng đó (để nói rõ lý do), không thì {}.
func blocked_zone() -> Dictionary:
	var s: Ship = world.get("player_ship")
	if not _ship_ready() or Game.carries_boat(s.spec):
		return {}
	return zone_at(s.global_position, 60.0)


## Có thể xuống xuồng không: tàu chở được xuồng, trong vùng săn, đi chậm, không áp mạn, không ai đang bơi về từ chuyến trước.
func can_start() -> Dictionary:
	var s: Ship = world.get("player_ship")
	if not _ship_ready() or not Game.carries_boat(s.spec):
		return {}
	return zone_at(s.global_position, 60.0)


## Đang chiếu cảnh (mở đầu, nhảy xuống nước, kéo cá): world để mọi phím cho handle_input.
func in_scene() -> bool:
	return active and state in ["intro", "finale", "haul"]


## Thuỷ thủ đang trên xuồng / đang bơi về: world không dựng thêm bản nữa trên boong.
func ids_away() -> Array:
	var out: Array = []
	for m: Dictionary in _men:
		if int(m.id) >= 0:
			out.append(int(m.id))
	return out + swim.ids()


## Vùng biển hở đi theo xuồng / người bơi: xem SeaPatch.OpenSea.
func _open_sea() -> void:
	var on := active or swim.running or is_instance_valid(scenes.wreck)
	if on and _sea == null:
		_sea = SeaPatch.OpenSea.new()
		add_child(_sea)
	elif not on and _sea != null:
		_sea.queue_free()
		_sea = null
	if _sea == null:
		return
	if boat != null:
		_sea.global_position = boat.global_position
	elif is_instance_valid(scenes.wreck):
		_sea.global_position = scenes.wreck.at


func _process(delta: float) -> void:
	if world == null:
		return
	fish = fish.filter(func(f: Variant) -> bool: return is_instance_valid(f))
	if _fade > 0.0 and state in ["idle", "hunting"]:
		_fade = maxf(0.0, _fade - delta / FADE_T)
		_black.color.a = _fade
	_ring.queue_redraw()
	_open_sea()
	if not active:
		return
	match state:
		"intro":
			_do_intro(delta)
		"hunting", "returning":
			_do_boat(delta)
			if active:
				_update_lances(delta)
				_update_cam(delta)
		"finale":
			_update_lances(delta)
			scenes.do_finale(delta)
		"haul":
			scenes.do_haul(delta)
		"choice":
			scenes.do_choice(delta)


# ---------- Cá ----------

## Các nấc con mồi ở một bãi: từng loài từ nhỏ tới lớn, rồi con lớn nhất to dần tới BigFish.TIER_MAX. [[loài, bậc]]
static func ladder(z: Dictionary) -> Array:
	var kinds: Array = []
	for k: String in z["kinds"]:
		if not kinds.has(k):
			kinds.append(k)
	kinds.sort_custom(func(a: String, b: String) -> bool: return float(BigFish.KINDS[a]["hp"]) < float(BigFish.KINDS[b]["hp"]))
	var out: Array = []
	for k2: String in kinds:
		out.append([k2, 0])
	for t in range(1, BigFish.TIER_MAX + 1):
		out.append([kinds[-1], t])
	return out


func at_ceiling() -> bool:
	return level >= ladder(zone).size() - 1


func _new_fish(kind: String, tier: int, at: Vector3) -> BigFish:
	var f := BigFish.create(kind, at, float(zone.get("r", 240.0)), randi(), tier)
	world.add_child(f)
	f.global_position = at
	f.rammed.connect(_on_rammed)
	f.died.connect(_on_fish_died)
	f.warned.connect(_on_warned)
	fish.append(f)
	quarry = f
	return f


## Kịch bản thử: thay con mồi bằng một con cho trước.
func spawn_test_fish(kind: String, at: Vector3, tier := 0) -> BigFish:
	_clear_fish()
	var f := _new_fish(kind, tier, at)
	if active:
		f.boat = boat
	return f


func _clear_fish() -> void:
	for f: Variant in fish:
		if is_instance_valid(f):
			(f as Node).queue_free()
	# Con của lượt trước còn đang lặn đi (BigFish.leave) thì dọn luôn: mỗi lượt săn chỉ có đúng một con.
	for n: Node in get_tree().get_nodes_in_group("sea_beast"):
		if n is BigFish and (n as BigFish).state == "leave":
			n.queue_free()
	fish = []
	quarry = null


func _on_fish_died(f: BigFish) -> void:
	if f.has_meta("paid"):
		return
	f.set_meta("paid", true)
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
	scenes.reward = [gold, got]
	if got.is_empty():
		Game.say(tr("Hạ được %s: +%s vàng (kho đầy, không lấy được hàng).") % [tr(f.display_name), HUD.fmt(gold)])
	else:
		Game.say(tr("Hạ được %s: +%s vàng, %s.") % [tr(f.display_name), HUD.fmt(gold), ", ".join(got)])
	Game.save_game()
	if active and state == "hunting":
		_done_t = DEAD_T
		_charge_t = -1.0


## Cá sắp đánh: tiếng báo, lần đầu trong chuyến nói rõ cách né.
func _on_warned(f: BigFish) -> void:
	if not active or state != "hunting":
		return
	Sfx.play("fish_alert", f.global_position, 2.0)
	if not _warned_once:
		_warned_once = true
		Game.say("Nó sắp đánh xuồng: chèo tránh ra, hoặc phóng trúng liền mấy cú mạnh để nó bỏ cuộc.")


func _on_rammed(f: BigFish) -> void:
	if not active or state != "hunting":
		return
	var force := int(BigFish.KINDS[f.kind].get("ram", 1)) if f.last_attack == "ram" else 1
	boat_hp = maxi(0, boat_hp - force)
	_rock = 0.8 * force
	var at := f.nose() if f.last_attack == "ram" else f.tail_tip()
	var loc := boat.to_local(at)
	var side := 1.0 if loc.x > 0.0 else -1.0
	var away := boat.global_position - f.global_position
	away.y = 0.0
	_shove = away.normalized() * (2.4 if f.last_attack == "ram" else 1.0)
	Sfx.play("hit", boat.global_position, 6.0)
	FX.splash(world, Vector3(at.x, Waves.height(at.x, at.z), at.z))
	FX.shake(0.6, 0.45)
	FX.hit_stop(0.08)
	if boat_hp <= 0:
		scenes.start_finale(f)
		return
	for i in force:
		_break_plank(side, clampf(loc.z + i * 0.9, -2.4, 2.6))
	if boat_hp <= 2:
		Game.say(tr("Xuồng sắp vỡ, còn chịu được %d lần!") % boat_hp)


## Vỡ thêm một mảng ván: lỗ trên mạn, mảnh văng, nước vào đáy xuồng, xuồng đằm và nghiêng dần.
func _break_plank(side: float, z: float) -> void:
	z = Whaleboat.add_hole(_holes, side, z, randi())
	_hull.mesh = Whaleboat.shell(_holes)
	_hole_side = clampf(_hole_side + side, -3.0, 3.0)
	var at := boat.global_transform * Whaleboat.hull_pt(z, 0.85, side)
	var out := boat.global_transform.basis.x * side
	var red := Color(0.55, 0.13, 0.09)
	var sp := Splinters.pool(world)
	sp.spray(at, out + Vector3.UP * 0.6, 12, red, FX.RAW_WOOD, 0.45, 0.5, 0.1)
	sp.planks(at, out + Vector3.UP * 0.4, 2, red, FX.RAW_WOOD, 0.4, 0.4)
	_wet()


func _wet() -> void:
	var n := BOAT_HP - boat_hp
	_bilge.visible = n > 0
	if n > 0:
		_bilge.mesh = Whaleboat.bilge(Whaleboat.FLOOR_Y - 0.01 + 0.022 * n)


# ---------- Bắt đầu / kết thúc ----------

func start(z: Dictionary) -> void:
	var s: Ship = world.get("player_ship")
	if active or swim.running:
		return
	if not Game.carries_boat(s.spec):
		Game.say("Tàu nhỏ quá, không chở được xuồng săn.")
		return
	zone = z
	active = true
	kills = 0
	_warned_once = false
	# Con đầu: thường là con nhỏ nhất bãi, đôi khi là con kế.
	level = 1 if randf() < 0.35 and ladder(z).size() > BigFish.TIER_MAX + 1 else 0
	var ch := world.get("character") as PlayerCharacter
	_from = {"foot": ch.active and ch.ship == s, "local": ch.local, "yaw": ch.cam_yaw, "level": ch.level, "sail": s.sail_level, "anchored": s.anchored}
	s.sail_level = 0
	s.speed = 0.0
	s.anchored = true
	_take_rowers()
	_show_deck_boat(false)
	world.call("hunt_leave_ship")
	_set_off()


## Xuống nước cạnh tàu với chiếc xuồng lành (đầu chuyến, hoặc khi chọn săn con to hơn), mũi quay ra biển, con mồi ở trước mặt.
func _set_off() -> void:
	var s: Ship = world.get("player_ship")
	state = "intro"
	_intro_t = 0.0
	boat_hp = BOAT_HP
	_holes = {}
	_hole_side = 0.0
	_done_t = -1.0
	_charge_t = -1.0
	_throw_anim = -1.0
	_throw_t = 0.0
	_raise = 1.0
	_duck = 0.0
	_shove = Vector3.ZERO
	_yaw_v = 0.0
	_idle_t = 0.0
	_rock = 0.0
	_speed = 0.0
	_drop_lances()
	_clear_fish()
	if is_instance_valid(scenes.wreck):
		scenes.wreck.queue_free()      # xác xuồng của chuyến trước
	_build_boat()
	var d := s.right()
	var p := s.global_position + d * (s.half_beam + 16.0)
	if float(world.call("terrain_height", p)) > -1.5:
		d = -d
		p = s.global_position + d * (s.half_beam + 16.0)
	p.y = Waves.height(p.x, p.z) - 0.04
	_yaw = atan2(-d.x, -d.z)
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


## Hai người chèo là thuỷ thủ thật trên tàu (rời trạm được); không đủ người thì mượn dáng chung.
func _take_rowers() -> void:
	var s: Ship = world.get("player_ship")
	_men = []
	var vols: Array = world.get("landing").call("_volunteers")
	for i in 2:
		if i < vols.size():
			var f := vols[i] as Fighter
			_men.append({"id": f.crew_id, "outfit": f.human.outfit})
			s.crew.erase(f)
			(world.get("combatants") as Array).erase(f)
			f.queue_free()
		else:
			_men.append({"id": -1, "outfit": "sailor"})


## Trả hai người chèo về tàu (đi từ cửa mạn về trạm).
func _return_rowers() -> void:
	_men = []
	var s: Ship = world.get("player_ship")
	if is_instance_valid(s) and not s.sinking:
		world.call("on_crew_hired")


## Xuồng săn lấy từ giá giữa boong (chiếc đầu): đang đi săn thì giá trống.
func _show_deck_boat(on: bool) -> void:
	var s: Ship = world.get("player_ship")
	if not is_instance_valid(s):
		return
	var sb := s.visual.get_node_or_null("DeckBoat0") as Node3D
	if sb != null:
		sb.visible = on


## Con mồi của chuyến này: thả đúng một con trước mũi xuồng, bơi ngang qua.
func _place_quarry(p: Vector3, d: Vector3) -> void:
	var steps := ladder(zone)
	var k: Array = steps[clampi(level, 0, steps.size() - 1)]
	var f := _new_fish(str(k[0]), int(k[1]), p)
	var side := Vector3(-d.z, 0, d.x)
	var at := p + d * (11.0 + f.length) - side * (3.0 + f.length * 0.3)
	f.global_position = Vector3(at.x, Waves.height(at.x, at.z) + float(BigFish.KINDS[f.kind]["depth"]), at.z)
	f._dir = side
	f._side = -1.0
	f.global_transform.basis = Basis.looking_at(side, Vector3.UP, true)
	f.state = "roam"
	f.home = p + d * 20.0
	f._spout_t = 2.8
	f.boat = null


## Xuồng nổi theo sóng: cao trung bình mũi / giữa / lái, chúi ngửa theo dốc sóng, nghiêng theo hai mạn. Càng vỡ càng đằm.
func _float_boat(p: Vector3, roll: float) -> void:
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw)) * 2.9
	var r := Vector3(cos(_yaw), 0, -sin(_yaw)) * 1.2
	var hb := Waves.height(p.x + f.x, p.z + f.z)
	var hs := Waves.height(p.x - f.x, p.z - f.z)
	var hurt_k := (BOAT_HP - boat_hp) / float(BOAT_HP)
	p.y = (hb + hs + Waves.height(p.x, p.z) * 2.0) * 0.25 - 0.02 - 0.12 * hurt_k
	boat.global_position = p
	var hx := Waves.height(p.x + r.x, p.z + r.z) - Waves.height(p.x - r.x, p.z - r.z)
	# Giông: xuồng nhỏ chồm và lắc mạnh hơn dốc sóng.
	var rough: float = 1.0 + 0.4 * Waves.storm
	boat.rotation = Vector3(atan2(hb - hs, 5.8) * rough, _yaw, atan2(hx, 2.4) * 0.8 * rough + roll - _hole_side * 0.022)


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
	if is_instance_valid(quarry):
		quarry._depth = -0.4          # lưng và vây nhô lên cho cảnh mở đầu thấy rõ con mồi
		quarry._air_t = maxf(quarry._air_t, 9.0)
	var q := quarry.global_position if is_instance_valid(quarry) else head + fwd * 30.0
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
	var to := (quarry.global_position - boat.global_position) if is_instance_valid(quarry) else -boat.global_transform.basis.z
	_cam_yaw = atan2(-to.x, -to.z)
	_cam_pitch = 0.13
	_cam.fov = 62.0
	_update_cam(100.0)
	if is_instance_valid(quarry):
		quarry.boat = boat
		quarry.state = "stalk"
	_prompt_t = 9.0


## Xuồng săn: thân gỗ, người phóng lao đứng ở sạp mũi (-Z), hai người ngồi chèo quay mặt về lái, ba cây lao trên giá.
func _build_boat() -> void:
	if boat != null:
		boat.queue_free()
	boat = Node3D.new()
	world.add_child(boat)
	_hull = MeshInstance3D.new()
	_hull.mesh = Whaleboat.shell()
	boat.add_child(_hull)
	var fit := MeshInstance3D.new()
	fit.mesh = Whaleboat.fittings()
	boat.add_child(fit)
	_bilge = MeshInstance3D.new()
	_bilge.visible = false
	_bilge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boat.add_child(_bilge)
	_hunter = Human.create(Wardrobe.look())
	_hunter.position = Vector3(0, Whaleboat.BOW_Y, -2.55)
	_hunter.rotation.y = PI
	boat.add_child(_hunter)
	_rowers = []
	_poses = []
	_oars = []
	for i in 2:
		var z: float = Whaleboat.ROW_Z[i]
		var r := Human.create(_men[i].outfit if i < _men.size() else "sailor", 70 + i)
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
	_rack = []
	for j in 3:
		var l := MeshInstance3D.new()
		l.mesh = Whaleboat.harpoon_mesh()
		l.transform = Whaleboat.rack_slot(j)
		boat.add_child(l)
		_rack.append({"node": l, "t": 0.0})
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
				Sfx.play("oar", boat.global_position, -5.0)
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
		pose.lean = float(lean[i2]) + 0.62 * _duck     # lao bay qua đầu thì cúi rạp xuống


## Cây lao trong tay: dựng đứng lúc nghỉ, vác ngang vai chĩa theo hướng ném lúc gồng; vừa rút thì đi từ giá lên tay.
func _hold_harpoon() -> void:
	if not is_instance_valid(_held):
		return
	_held.visible = _throw_anim < 0.0 or _throw_anim >= GRAB_T
	if not _held.visible:
		_pose.axis_r = (_hunter.global_transform.basis.inverse() * (boat.global_transform.basis * -Whaleboat.rack_slot(_slot).basis.z)).normalized()
		return
	var at := _hunter.global_transform * _pose.grip_r
	var ready := _charge_t >= 0.0 or _aiming
	var d := _throw_vel(charge()).normalized() if ready else (boat.global_transform.basis * Vector3(0.02, 1.0, -0.12)).normalized()
	if _raise < 1.0:
		var rd := (boat.global_transform.basis * -Whaleboat.rack_slot(_slot).basis.z).normalized()
		d = rd.slerp(d, smoothstep(0.15, 1.0, _raise)).normalized()
	# Mũi lao là -Z của mesh.
	var basis := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT)
	_held.global_transform = Transform3D(basis, at + d * lerpf(0.0, 0.12 if ready else 0.05, _raise))
	_pose.axis_r = (_hunter.global_transform.basis.inverse() * d).normalized()


## Lực đang gồng 0..1 (quá lâu thì mỏi, tụt bớt).
func charge() -> float:
	if _charge_t < 0.0:
		return 0.0
	return clampf(_charge_t / CHARGE_T, 0.0, 1.0) - clampf((_charge_t - TIRE_T) / 2.0, 0.0, 1.0) * 0.3


func charge_start() -> void:
	if state != "hunting" or _throw_t > 0.0 or _charge_t >= 0.0 or _done_t > 0.0:
		return
	_charge_t = 0.0
	Sfx.play("creak1", boat.global_position, -8.0)


func charge_release() -> void:
	if _charge_t < 0.0:
		return
	var q := charge()
	var v := _throw_vel(q)
	_charge_t = -1.0
	if state != "hunting":
		return
	# Gồng non thì lao hơi lạng.
	var spread := lerpf(0.016, 0.003, q)
	v = v.rotated(Vector3.UP, randf_range(-spread, spread))
	_launch(v, q)


func _speed_for(q: float) -> float:
	return lerpf(THROW_SPEED_MIN, THROW_SPEED, clampf(q, 0.0, 1.0))


## Dáng người phóng: nghỉ, vác lao ngắm, gồng (ngả sau, vặn vai, kéo tay ra sau), vung (chúi cả người theo lao),
## rồi cúi với cây lao khác trên giá đưa lên.
func _hunter_pose(delta: float) -> void:
	var grip_r := Vector3(-0.44, 1.14, 0.24)
	var grip_l := Vector3(0.22, 1.25, 0.45)
	var left := 0.0
	var lean := 0.0
	var twist := 0.0
	var rate := 12.0
	var q := charge()
	if _throw_anim >= 0.0:
		var was := _throw_anim
		_throw_anim += delta
		var a := _throw_anim
		left = 1.0
		if a < 0.14:
			grip_r = Vector3(-0.16, 1.50, 0.62)
			grip_l = Vector3(0.40, 1.05, -0.05)
			lean = 0.35 + 0.3 * _wound
			twist = 0.3 + 0.3 * _wound
			rate = 34.0
		elif a < 0.36:
			grip_r = Vector3(0.04, 0.88, 0.46)
			grip_l = Vector3(0.38, 1.00, -0.15)
			lean = 0.40 + 0.35 * _wound
			twist = 0.45
			rate = 9.0
		elif a < GRAB_T:
			grip_r = _hunter.to_local(boat.global_transform * _rack_grip())
			left = 0.0
			lean = 0.42
			rate = 13.0
		else:
			if was < GRAB_T:
				_take_from_rack()
			_raise = clampf((a - GRAB_T) / (THROW_CD - GRAB_T), 0.0, 1.0)
			left = 0.0
			rate = 11.0
		if a > THROW_CD:
			_throw_anim = -1.0
			_raise = 1.0
	elif _charge_t >= 0.0:
		var tired := clampf((_charge_t - TIRE_T) / 1.0, 0.0, 1.0)
		var shake := Vector3(sin(_charge_t * 47.0), sin(_charge_t * 39.0 + 1.0), sin(_charge_t * 53.0 + 2.0)) * (0.006 * q + 0.02 * tired)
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


## Chỗ nắm trên cây lao còn nằm ở giá (hệ xuồng).
func _rack_grip() -> Vector3:
	var xf := Whaleboat.rack_slot(_slot)
	return xf.origin - xf.basis.z * 0.55


func _pick_slot() -> void:
	# Cây ngoài cùng còn trên giá.
	for j in [2, 1, 0]:
		if float(_rack[j].t) <= 0.0:
			_slot = j
			return
	_slot = 0


func _take_from_rack() -> void:
	if _slot < _rack.size():
		_rack[_slot].t = RACK_T
		(_rack[_slot].node as Node3D).visible = false
	Sfx.play("creak2", boat.global_position, -14.0)


func _do_rack(delta: float) -> void:
	for j in _rack.size():
		var e: Dictionary = _rack[j]
		if float(e.t) <= 0.0:
			continue
		e.t = maxf(0.0, float(e.t) - delta)
		var n: Node3D = e.node
		var k := 1.0 - clampf(float(e.t) / 0.45, 0.0, 1.0)
		n.visible = k > 0.0
		n.transform = Whaleboat.rack_slot(j).translated(Vector3(-0.22, -0.42, 0.0) * (1.0 - smoothstep(0.0, 1.0, k)))


## Chấm ngắm giữa màn hình, vòng lực khi gồng, mũi tên chỉ cá khi nó ở ngoài khung hình (đỏ = sắp đánh).
func _draw_ring() -> void:
	if state != "hunting" or not is_instance_valid(_cam) or world.call("ui_blocked"):
		return
	var c := _ring.size * 0.5
	var on_fish := _aim_now.get("fish") != null
	var col := Color(1.0, 0.80, 0.34, 0.95) if on_fish else Color(1, 1, 1, 0.75)
	if _done_t <= 0.0:
		_ring.draw_circle(c, 3.6, Color(0, 0, 0, 0.4))
		_ring.draw_circle(c, 2.4, col)
		if _charge_t >= 0.0:
			var q := charge()
			var r := lerpf(46.0, 15.0, q)
			_ring.draw_arc(c, r, 0.0, TAU, 48, Color(0, 0, 0, 0.4), 5.0, true)
			_ring.draw_arc(c, r, 0.0, TAU, 48, col, 2.5, true)
	if not is_instance_valid(quarry) or not quarry.alive:
		return
	var at := quarry.global_position + Vector3(0, 1.0, 0)
	var rel := _cam.global_transform.affine_inverse() * at
	var behind := rel.z > -0.5
	var pt := _cam.unproject_position(at) if not behind else c
	var inner := Rect2(Vector2.ZERO, _ring.size).grow(-60.0)
	if not behind and inner.has_point(pt):
		return
	var dir := (pt - c) if not behind else Vector2(rel.x, maxf(absf(rel.x), 1.0) * 0.6)
	dir = dir.normalized()
	var half := inner.size * 0.5
	var tip := c + dir * minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var hot := quarry.attacking()
	var ac := Color(1.0, 0.30, 0.20, 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.018)) if hot else Color(1.0, 0.86, 0.55, 0.8)
	var sz := 26.0 if hot else 17.0
	var side := Vector2(-dir.y, dir.x)
	_ring.draw_colored_polygon(PackedVector2Array([tip, tip - dir * sz * 1.5 + side * sz, tip - dir * sz * 1.05, tip - dir * sz * 1.5 - side * sz]), ac)


func return_to_ship() -> void:
	if state != "hunting":
		return
	if _done_t > 0.0:
		_done_t = 0.01        # cá đã chết: sang luôn cảnh kéo cá
		return
	state = "returning"
	_return_t = 0.0
	_charge_t = -1.0


## Bỏ chuyến săn ngay (tàu chìm, được đón về, hồi sinh): dẹp xuồng, trả điều khiển cho tàu.
func abort() -> void:
	if not active:
		return
	_cam.current = false
	_end_hunt()
	_return_rowers()
	_fade = 0.0
	_black.color.a = 0.0


## Mặt biển không vẽ trong lòng xuồng.
func _ocean_mask(on: bool) -> void:
	var o: Variant = world.get("ocean")
	if o == null:
		return
	var v := Vector4.ZERO
	if on and boat != null:
		v = Vector4(boat.global_position.x, boat.global_position.z, boat.rotation.y, 1.0)
	(o as Ocean).set_boat_mask(v)


## Dọn mọi thứ của chuyến săn (xuồng, cá, lao, cảnh). Người chèo do nơi gọi trả về tàu hoặc giao cho hunt_swim.
func _end_hunt() -> void:
	_ocean_mask(false)
	_show_deck_boat(true)
	_charge_t = -1.0
	_throw_anim = -1.0
	_bars.visible = false
	(world.get("hud") as CanvasLayer).visible = true
	if boat != null:
		boat.queue_free()
		boat = null
	_rowers = []
	_oars = []
	_poses = []
	_rack = []
	scenes.clear()
	_drop_lances()
	active = false
	state = "idle"
	for f: Variant in fish:
		if is_instance_valid(f):
			if (f as BigFish).alive:
				(f as BigFish).leave()
			else:
				(f as Node).queue_free()
	fish = []
	quarry = null
	world.call("hunt_set_panel", "")
	world.get("hud").call("set_prompt", "")


## Thôi săn: về tàu đúng chỗ, đúng trạng thái trước khi đi (cầm lái hay đang đứng trên boong, buồm, neo).
func go_home() -> void:
	var s: Ship = world.get("player_ship")
	var n := kills
	_end_hunt()
	_return_rowers()
	_fade = 1.0
	_black.color.a = 1.0
	world.call("hunt_finish_aboard", _from)
	if is_instance_valid(s):
		Sfx.play("climb", s.global_position, -4.0)
	Game.say("Đã về tàu." if n == 0 else "Đã về tàu, hàng săn đã chất vào kho.")


## Chọn săn con to hơn: lên nấc kế (tới trần thì giữ nấc cuối), xuồng thay ván lành lặn.
func hunt_bigger() -> void:
	level = mini(level + 1, ladder(zone).size() - 1)
	scenes.clear()
	_set_off()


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
		# Chuyển cảnh: tối dần rồi đã đứng trên tàu.
		_return_t += delta
		_fade = clampf(_return_t / FADE_T, 0.0, 1.0)
		_black.color.a = _fade
		if _return_t >= FADE_T:
			go_home()
			return
	if blocked:
		_charge_t = -1.0
	elif _charge_t >= 0.0:
		_charge_t += delta
	_throw_t = maxf(0.0, _throw_t - delta)
	_prompt_t = maxf(0.0, _prompt_t - delta)
	_idle_t = 0.0 if absf(ix) + absf(iy) > 0.05 else _idle_t + delta
	auto = _idle_t > AUTO_AFTER and state == "hunting" and not blocked
	if auto:
		var a := _auto_row()
		ix = a.x
		iy = a.y
	var top := ROW_SPEED if iy > 0.0 else ROW_SPEED * 0.7
	_speed = move_toward(_speed, iy * top, (4.2 if absf(iy) > 0.05 and signf(iy) == signf(_speed + iy * 0.01) else 3.2) * delta)
	_yaw_v = move_toward(_yaw_v, ix * ROW_TURN, 5.0 * delta)
	_yaw -= _yaw_v * delta
	_shove = _shove.lerp(Vector3.ZERO, 1.0 - exp(-1.6 * delta))
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var p := boat.global_position + (fwd * _speed + _shove) * delta
	p = _off_hulls(p)
	# Tránh chạy vào đất.
	if float(world.call("terrain_height", p + fwd * signf(_speed) * 3.6)) > -1.0 or float(world.call("terrain_height", p)) > -1.0:
		p = boat.global_position
		_speed = 0.0
		_shove = Vector3.ZERO
	_rock = maxf(0.0, _rock - delta)
	_float_boat(p, sin(Time.get_ticks_msec() * 0.011) * 0.22 * _rock / 0.8)
	_duck = maxf(0.0, _duck - delta / 0.5) if _duck > 0.0 and _throw_anim > 0.3 else _duck
	# Dừng tay chèo thì vẫn trôi theo trớn, chèo gác ngang.
	_row(delta, iy, ix)
	_ocean_mask(true)
	_do_rack(delta)
	_aim_now = _aim()
	# Chân đứng trên sạp mũi, cả người xoay theo hướng nhìn; rút lao thì quay về phía giá.
	_hunter.play(Human.A_IDLE)
	var face := wrapf(_cam_yaw - _yaw + PI, -PI, PI)
	if _throw_anim >= 0.36 and _throw_anim < GRAB_T + 0.05:
		var g := _rack_grip() - _hunter.position
		face = atan2(g.x, g.z) + 0.55
	_hunter.rotation.y = lerp_angle(_hunter.rotation.y, face, 1.0 - exp(-11.0 * delta))
	_hunter_pose(delta)
	_hold_harpoon()
	if _done_t > 0.0:
		_done_t -= delta
		if _done_t <= 0.0 and state == "hunting":
			scenes.start_haul()
			return
	_panel()


## Người chèo tự giữ cự ly: xa quá thì chèo tới, gần quá thì lùi, cá ở sau lưng thì xoay dần. Cá đánh thì để người chơi lo.
func _auto_row() -> Vector2:
	if not is_instance_valid(quarry) or not quarry.alive or quarry.attacking() or quarry.state in ["runup", "recoil"]:
		return Vector2.ZERO
	var to := quarry.global_position - boat.global_position
	to.y = 0.0
	var d := to.length()
	var ideal := clampf(9.0 + quarry.length * 0.45, 11.5, 17.0)
	var rel := wrapf(atan2(-to.x, -to.z) - _yaw, -PI, PI)      # dương = cá ở bên trái mũi
	if d > ideal + 4.0:
		return Vector2(clampf(-rel * 1.2, -0.6, 0.6), 0.65 if absf(rel) < 1.0 else 0.15)
	if d < ideal - 4.5:
		return Vector2(0.0, -0.5 if absf(rel) < PI * 0.5 else 0.5)
	return Vector2(-signf(rel) * 0.4 if absf(rel) > 1.9 else 0.0, 0.0)


## Xuồng và mái chèo không lọt vào vỏ tàu.
func _off_hulls(p: Vector3) -> Vector3:
	var b := Basis(Vector3.UP, _yaw)
	for s_v: Variant in world.call("nearby_ships", p, 9.0):
		var s := s_v as Ship
		if s == null or s.visual == null:
			continue
		var inv := s.visual.global_transform.affine_inverse()
		var pts: Array = []
		for q: Vector3 in BOAT_PTS:
			pts.append(inv * (p + b * q))
		var mv := ShipLayout.hull_push_body(s.prof, pts, 0.35, false, 1000.0)
		if mv != Vector3.ZERO:
			var g := s.visual.global_transform.basis * mv
			p += Vector3(g.x, 0, g.z)
			_speed *= 0.9
	return p


# ---------- Lao ----------

func _drop_lances() -> void:
	for l: Dictionary in _fly:
		if is_instance_valid(l.node):
			(l.node as Node).queue_free()
	_fly = []


func look(dx: float, dy: float) -> void:
	var ls: Vector2 = Settings.look_scale()
	_cam_yaw -= dx * 0.004 * ls.x
	_cam_pitch = clampf(_cam_pitch + dy * 0.003 * ls.y, -0.12, 1.2)


func _hand() -> Vector3:
	return boat.global_transform * Vector3(0, Whaleboat.BOW_Y + 1.65, -2.55)


## Chỗ đang ngắm (giữa màn hình): thân cá nếu tia nhìn đi sát nó (đỡ ngắm nhẹ), không thì điểm trên mặt nước.
## {p, fish (BigFish hoặc null), u (vị trí dọc thân, -0,5 đuôi .. 0,5 mõm)}
func _aim() -> Dictionary:
	var o := _cam.global_position
	var d := -_cam.global_transform.basis.z
	if is_instance_valid(quarry) and quarry.reachable() and quarry.global_position.distance_to(boat.global_position) < AIM_FAR + 6.0:
		var ax := quarry.global_transform.basis.z.normalized()
		var wide := quarry.global_transform.basis.x.normalized() if quarry.kind == "ray" else Vector3.ZERO
		var r := quarry.body_radius()
		var best := 1e9
		var bu := 0.0
		var bw := 0.0
		for w: float in ([-0.3, 0.0, 0.3] if quarry.kind == "ray" else [0.0]):
			for k in 9:
				var u := lerpf(-0.30, 0.42, k / 8.0) if quarry.kind != "ray" else lerpf(-0.2, 0.3, k / 8.0)
				var pt := quarry.global_position + (ax * u + wide * w) * quarry.length
				var t := (pt - o).dot(d)
				if t < 1.0:
					continue
				var ang := atan((pt - (o + d * t)).length() / t) - atan(minf(r, 1.2) / t)
				if ang < best - 0.0005:
					best = ang
					bu = u
					bw = w
		if best < ASSIST:
			return {"p": quarry.global_position + (ax * bu + wide * bw) * quarry.length, "fish": quarry, "u": bu, "w": bw}
	var h := _hand()
	var far := AIM_FAR
	if d.y < -0.01:
		var t2 := (Waves.height(o.x, o.z) - o.y) / d.y
		var q := o + d * t2
		t2 = (Waves.height(q.x, q.z) - o.y) / d.y
		far = Vector2(o.x + d.x * t2 - h.x, o.z + d.z * t2 - h.z).length()
	var out := o + d * 60.0
	var flat := Vector3(out.x - h.x, 0, out.z - h.z).normalized()
	var a := h + flat * clampf(far, AIM_NEAR, AIM_FAR)
	a.y = Waves.height(a.x, a.z)
	return {"p": a, "fish": null}


## Vận tốc phóng tới chỗ đang ngắm với lực q (đón đầu cá đang bơi).
func _throw_vel(q: float) -> Vector3:
	var a := _aim()
	var p: Vector3 = a.p
	var f := a.fish as BigFish
	if f != null:
		for i in 2:
			var tof := Vector2(p.x - _hand().x, p.z - _hand().z).length() / (_speed_for(q) * 0.97)
			p = (a.p as Vector3) + f.velocity * tof + Vector3(0, f.body_radius() * 0.4, 0)
	return _solve(p, q)


## Vận tốc để lao rơi đúng điểm target: góc thấp với lực q; vướng đầu người chèo hoặc đuôi xuồng thì ném vồng hơn.
func _solve(target: Vector3, q: float) -> Vector3:
	var h := _hand()
	var flat := Vector3(target.x - h.x, 0, target.z - h.z)
	var x := maxf(flat.length(), 0.6)
	var y := target.y - h.y
	var dir := flat / x
	var v := _speed_for(q)
	var disc := pow(v, 4.0) - GRAV * (GRAV * x * x + 2.0 * y * v * v)
	var th := atan2(v * v - sqrt(maxf(disc, 0.0)), GRAV * x) if disc > 0.0 else PI * 0.25
	for i in 30:
		if _over_heads(dir, th, v):
			break
		th += 0.03
		var den := 2.0 * pow(cos(th), 2.0) * (x * tan(th) - y)
		if den > 0.01:
			v = sqrt(GRAV * x * x / den)
	return dir * cos(th) * v + Vector3.UP * sin(th) * v


func _over_heads(dir: Vector3, th: float, v: float) -> bool:
	var b := boat.global_transform.basis.inverse() * dir
	if b.z < 0.4:
		return true
	for e: Array in [[Whaleboat.ROW_Z[0] + 0.34, 1.36, 0.7], [Whaleboat.ROW_Z[1] + 0.34, 1.36, 0.7], [3.9, 1.2, 0.9]]:
		var dist := (float(e[0]) + 2.55) / b.z
		if absf(b.x * dist) > float(e[2]):
			continue
		var y := Whaleboat.BOW_Y + 1.65 + tan(th) * dist - GRAV * dist * dist / (2.0 * pow(v * cos(th), 2.0))
		if y < float(e[1]):
			return false
	return true


## Hướng ném để lao đi qua điểm `point` (kịch bản thử).
func aim_at(point: Vector3) -> Vector3:
	return _solve(point, 1.0).normalized()


## Phóng tới điểm point với lực q (kịch bản thử).
func throw_at(point: Vector3, q := 1.0) -> void:
	_launch(_solve(point, q), q)


## Phóng theo hướng `dir` với lực q (0..1).
func throw_dir(dir: Vector3, q := 1.0) -> void:
	_launch(dir.normalized() * _speed_for(q), q)


func _launch(vel: Vector3, q: float) -> void:
	_throw_t = THROW_CD
	_throw_q = clampf(q, 0.0, 1.0)
	_wound = _throw_q
	_throw_anim = 0.0
	_raise = 0.0
	_kick_t = 1.0
	_pick_slot()
	var dir := vel.normalized()
	var n := MeshInstance3D.new()
	n.mesh = Whaleboat.harpoon_mesh()
	world.add_child(n)
	n.global_position = _hand()
	n.look_at(n.global_position + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	_fly.append({"node": n, "vel": vel, "t": 0.0, "q": _throw_q})
	if (boat.global_transform.basis.inverse() * dir).z > 0.55:
		_duck = 1.0
	Sfx.play("harpoon_throw", n.global_position, -3.0 + 5.0 * _throw_q)
	if _throw_q > 0.5:
		Sfx.play("jump_land", boat.global_position, -6.0 + 6.0 * _throw_q)     # chân dậm ván
		FX.shake(0.16 * _throw_q, 0.18)
		FX.kick(0.02 * _throw_q)


func _update_lances(delta: float) -> void:
	for l: Dictionary in _fly.duplicate():
		if not is_instance_valid(l.node):
			_fly.erase(l)
			continue
		var steps := maxi(1, ceili(delta * 60.0))
		for i in steps:
			if _step_lance(l, delta / steps):
				_fly.erase(l)
				break


## Một bước bay của cây lao. Trả true khi xong (cắm vào cá hoặc chìm mất).
func _step_lance(l: Dictionary, dt: float) -> bool:
	var n: Node3D = l.node
	l.t = float(l.t) + dt
	var vel: Vector3 = l.vel
	var p := n.global_position
	var under := p.y < Waves.height(p.x, p.z)
	vel.y -= GRAV * dt
	if under:
		vel *= exp(-2.4 * dt)
	var np := p + vel * dt
	l.vel = vel
	var dir := vel.normalized()
	if vel.length() > 0.1:
		n.look_at_from_position(np, np + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	if not under and np.y < Waves.height(np.x, np.z):
		FX.plunk(world, Vector3(np.x, Waves.height(np.x, np.z), np.z))
		Sfx.play("splash_small", np, 0.0)
	var tip := np + dir * BigFish.TIP
	if vel.length() > 5.0:
		for f: Variant in fish:
			if not is_instance_valid(f) or not (f as BigFish).alive:
				continue
			var bf := f as BigFish
			var rel := bf.global_transform.affine_inverse() * tip
			var ok := false
			if bf.kind == "ray":
				ok = Vector2(rel.x / 0.95, rel.z).length() < bf.length * 0.5 + 0.5 and absf(rel.y) < 0.9
			else:
				var along := clampf(rel.z, -bf.length * 0.42, bf.length * 0.5)
				ok = (rel - Vector3(0, 0, along)).length() < bf.hit_radius()
			if ok:
				_hit(bf, n, tip, dir, float(l.q))
				return true
	if float(l.t) > 4.0 or np.y < Waves.height(np.x, np.z) - 5.0:
		n.queue_free()
		return true
	return false


func _hit(bf: BigFish, n: Node3D, tip: Vector3, dir: Vector3, q: float) -> void:
	var at := bf.stick(n, tip, dir)
	# Cú trúng nặng tay: khựng hình, rung máy, máu và nước bắn lên.
	Sfx.play("harpoon_hit", at, 1.0 + 5.0 * q)
	FX.blood(world, Vector3(at.x, maxf(at.y, Waves.height(at.x, at.z) + 0.1), at.z), -dir)
	if q > 0.6:
		Sfx.play("jump_land", at, 6.0 * q)
		FX.hit_stop(0.03 + 0.05 * q)
		FX.shake(0.3 * q, 0.25)
	bf.hurt(bf.strike_damage(q, Economy.level("gear", "lao")))


# ---------- Camera, HUD ----------

func _cam_target() -> Vector3:
	return boat.global_position + Vector3(0, 2.3, 0) + Vector3(cos(_cam_yaw), 0, -sin(_cam_yaw)) * 1.1


func _update_cam(delta: float) -> void:
	if boat == null:
		return
	var target := _cam_target()
	_kick_t = maxf(0.0, _kick_t - delta / 0.4)
	var dist := 8.6 - 2.0 * charge()
	# Gồng thì máy siết lại, phóng thì giật lùi rồi mở góc.
	dist += sin(_kick_t * PI) * 0.9 * _throw_q
	_cam.fov = lerpf(_cam.fov, 62.0 - charge() * 7.0 - (8.0 if _aiming else 0.0), 1.0 - exp(-9.0 * delta))
	var off := Vector3(sin(_cam_yaw) * cos(_cam_pitch), sin(_cam_pitch), cos(_cam_yaw) * cos(_cam_pitch)) * dist
	var pos := target + off
	_cam.global_position = pos
	_cam.look_at(target)
	# Sóng dâng quá máy thì nâng máy lên (hướng nhìn giữ nguyên nên chấm ngắm không nhảy).
	_cam.global_position.y = maxf(pos.y, Waves.height(pos.x, pos.z) + 0.7)
	FX.apply_shake(_cam)


func _panel() -> void:
	world.call("hunt_set_panel", tr("Xuồng  %s%s") % ["█".repeat(boat_hp), "░".repeat(BOAT_HP - boat_hp)])
	var prompt := ""
	if _done_t <= 0.0 and _prompt_t > 0.0 and state == "hunting":
		prompt = tr("Giữ chuột trái: gồng lao, thả: phóng  ·  W A S D: chèo  ·  [F] về tàu")
	world.get("hud").call("set_prompt", prompt)


## Nhận phím / chuột khi đang đi săn. Trả true nếu đã xử lý.
func handle_input(event: InputEvent) -> bool:
	if not active or state == "choice":
		return false
	if in_scene():
		if event.is_action_pressed("interact") or event.is_action_pressed("jump") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
			if state != "intro":
				scenes.skip()
			elif _intro_t > 0.4:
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
