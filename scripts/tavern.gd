class_name Tavern
extends Burglary
## AN4 (27/12): bên trong quán rượu ở các cảng. Halls tạo node này cạnh node nhà dân (Burglary), dùng chung cách dựng dần ruột nhà,
## cửa, đèn, câu hỏi chung (mặt sàn, tầm nhìn, đường qua cửa). Khác nhà dân: ai vào cũng được, có người suốt ngày đêm.
##   Đồ đạc: scripts/tavern_kit.gd. Khách, người bưng đồ: scripts/tavern_crowd.gd.
##   Xúc xắc: scripts/tavern_dice.gd. Đánh nhau tay không: scripts/tavern_brawl.gd.
## Lưu trong Game.tavern: xx {cảng: [ngày, đối thủ đã mất]}, danh [ngày, số trận có thưởng], say {cảng: ngày}, tin {khoá: ngày}, tau {x, z, day}.

const NEAR := 26.0
const FAR := 40.0
const DOOR_IN := 13.0
const DOOR_OUT := 19.0
const RUM := [3, 5, 8]
const DRINK := 0.3                 # một ly thêm chừng này độ say
const SOBER := 110.0               # giây để tỉnh hẳn từ mức say 1
const HEAL := 0.06
const EAR_R := 2.3
const EAR_T := 3.2
const SHIP_DAYS := 2
const SHIP_AT := 1250.0

var dice: TavernDice
var brawl: TavernBrawl
var tipsy := 0.0
var _keepers := {}                 # đảo -> chủ quán (npc.gd)
var _wipe := {}                    # chủ quán -> {pose, ca, khan}
var _pose: PaddlePose
var _prop: MeshInstance3D
var _swayed := false
var _ear := {}                     # khoá bàn -> giây đã đứng nghe
var _slow := 0.0


func setup(w: Node, mgr: Node) -> void:
	super(w, mgr)
	name = "Tavern"
	dice = TavernDice.new()
	dice.name = "Dice"
	add_child(dice)
	dice.setup(self)
	brawl = TavernBrawl.new()
	brawl.name = "Brawl"
	add_child(brawl)
	brawl.setup(self)


static func ledger() -> Dictionary:
	if Game.tavern.is_empty():
		Game.tavern = clean_save({})
	return Game.tavern


static func _num(v: Variant) -> bool:
	return v is float or v is int


static func clean_save(v: Variant) -> Dictionary:
	var d: Dictionary = v if v is Dictionary else {}
	var out := {"xx": {}, "danh": [-1, 0], "say": {}, "tin": {}, "tau": {}}
	if d.get("xx") is Dictionary:
		for k: Variant in d["xx"]:
			var q: Variant = d["xx"][k]
			if q is Array and (q as Array).size() == 2 and _num(q[0]) and _num(q[1]):
				out["xx"][str(k)] = [int(q[0]), int(q[1])]
	var f: Variant = d.get("danh")
	if f is Array and (f as Array).size() == 2 and _num(f[0]) and _num(f[1]):
		out["danh"] = [int(f[0]), int(f[1])]
	for n: String in ["say", "tin"]:
		if d.get(n) is Dictionary:
			for k: Variant in d[n]:
				if _num(d[n][k]):
					out[n][str(k)] = int(d[n][k])
	var t: Variant = d.get("tau")
	if t is Dictionary and _num((t as Dictionary).get("x")) and _num((t as Dictionary).get("z")) and _num((t as Dictionary).get("day")):
		out["tau"] = {"x": float(t["x"]), "z": float(t["z"]), "day": int(t["day"])}
	return out


# ---------- Quán ở đâu, kiểu gì ----------

## Kiểu quán của đảo: 0 cảng nghèo, 1 phố lớn, 2 lục địa.
static func style(isl: Island) -> int:
	if bool(isl.def.get("main", false)):
		return 2
	if isl.def.has("inn"):
		return int(isl.def["inn"])
	return 1 if absi(hash(str(isl.def.get("id", "")))) % 5 < 2 else 0


static func port_of(L: Dictionary) -> String:
	return str((L["isl"] as Island).def.get("id", ""))


func inn_of(isl: Island) -> Dictionary:
	return isl.get_meta("inn", {})


## Lần đầu thấy đảo có quán (ngay khi thế giới vừa dựng xong): treo biển, đưa chủ quán vào sau quầy.
func _move_in(isl: Island) -> void:
	isl.set_meta("inn_ok", true)
	var h := inn_of(isl)
	h["inn"] = style(isl)
	h["rank"] = [0, 1, 2][h["inn"]]
	var xf := Transform3D(Basis(Vector3.UP, float(h["yaw"])), (h["at"] as Vector3) + Vector3(0, HouseShell.FLOOR_Y, 0))
	var sg := MeshInstance3D.new()
	sg.mesh = TavernKit.sign_mesh(h["inn"])
	sg.transform = xf * Transform3D(Basis(), Vector3(2.0, 2.98, 4.06))
	sg.visibility_range_end = 140.0
	isl.add_child(sg)
	for n: Node3D in isl.npcs:
		if str(n.get("role")) != "tavern" or n is Crowd.Citizen:
			continue
		var at := xf * TavernKit.KEEPER
		n.position = at
		n.rotation.y = float(h["yaw"])
		n.set("_home", at)
		n.set("_goal", at)
		n.set("indoor_y", at.y)
		(n.get("_label") as Label3D).visibility_range_begin = 5.0      # tới gần đã có dòng nhắc, bảng tên khỏi che mặt
		_keepers[isl] = n
		break


func keeper(isl: Island) -> Node3D:
	var n: Variant = _keepers.get(isl)
	return n if is_instance_valid(n) else null


## Chủ quán đứng trong nhà: chỉ nói chuyện khi người chơi cũng ở trong (world bỏ qua người này trong vòng xét chung).
func keeps(n: Node) -> bool:
	return _keepers.values().has(n)


## Dựng quán ngay và trả chỗ khách đứng gọi rượu (kịch bản thử).
func front_of(isl: Island) -> Vector3:
	if not isl.has_meta("inn_ok"):
		_move_in(isl)
	var L := build_now(isl, inn_of(isl))
	return (L["xf"] as Transform3D) * TavernKit.ORDER


# ---------- Dựng dần ----------

func _process(delta: float) -> void:
	_t += delta
	_ch = world.get("character")
	if _warm == 1:
		if HouseKit.warm() and TavernKit.warm():
			_warm = 2
	elif _warm == 2:
		for id: String in _jobs.keys():
			_step_job(id)
			break
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.35
		_scan()
	here = _find_here()
	for id: String in live:
		_animate(live[id], delta)
		_door_step(live[id])
		_keeper_step(live[id], delta)
	_sway(delta)
	_listen(delta)
	_slow -= delta
	if _slow <= 0.0:
		_slow = 1.5
		_ship_step()


func _scan() -> void:
	var p: Vector3 = world.call("focus_position")
	for id: String in live.keys():
		var L: Dictionary = live[id]
		L["d"] = _gap((L["inv"] as Transform3D) * p, L["h"])
		if float(L["d"]) > FAR:
			_free(id)
	for id: String in _jobs.keys():
		if _gap((_jobs[id]["xf"] as Transform3D).affine_inverse() * p, _jobs[id]["h"]) > FAR:
			_drop_job(id)
	var foot := on_foot()
	for isl: Island in world.get("islands"):
		if not isl.has_meta("inn"):
			continue
		if not isl.has_meta("inn_ok"):
			_move_in(isl)
		if not foot or not _jobs.is_empty() or not isl.near(p, NEAR):
			continue
		var h := inn_of(isl)
		if live.has(h["id"]) or _gap(frame_of(isl, h).affine_inverse() * p, h) > NEAR:
			continue
		if _warm == 0:
			_warm = 1
		_start_job(isl, h)


func _open_room(J: Dictionary, L: Dictionary, f: int) -> void:
	var h: Dictionary = L["h"]
	var r := TavernKit.Rm.new()
	r.root = Node3D.new()
	r.root.position.y = f * HouseShell.STOREY
	(L["root"] as Node3D).add_child(r.root)
	r.body = StaticBody3D.new()
	r.body.collision_layer = 1
	r.body.collision_mask = 0
	r.root.add_child(r.body)
	r.begin(h, f)
	(L["rooms"] as Array).append(r)
	J["steps"] = TavernKit.steps(r) + [_flush.bind(L, r)] + (J["steps"] as Array)


func _state_of(_L: Dictionary, k: String) -> String:
	return "mo" if k == "truoc" else "chot"


func _stock(L: Dictionary) -> void:
	L["loose"] = []
	dice.furnish(L)
	for r: TavernKit.Rm in L["rooms"]:
		for q: Dictionary in r.loose:
			q["f"] = r.fl
			(L["loose"] as Array).append(q)


func _free(id: String) -> void:
	var L: Dictionary = live[id]
	dice.closing(L)
	brawl.closing(L)
	var n := keeper(L["isl"])
	if n != null:
		n.set("indoor", null)
		_drop_wipe(n)
	super(id)


## Mặt sàn: gác chỉ có ở nửa sau.
func _level(L: Dictionary, l: Vector3) -> float:
	var y := super(L, l)
	if y == HouseShell.STOREY and l.z > TavernKit.LZ:
		return 0.0
	return y


func _door_step(L: Dictionary) -> void:
	var e := entry(L, "truoc")
	if e.is_empty():
		return
	var d := float(L["d"])
	if d < DOOR_IN or here == L:
		set_entry(L, e, true)
	elif d > DOOR_OUT:
		set_entry(L, e, false)


# ---------- Đèn ----------

func _lights(L: Dictionary) -> void:
	super(L)
	# Gian trước cao hai tầng: một đầu dò phản chiếu cho cả nhà.
	var pr: ReflectionProbe = L["probes"][0]
	pr.position.y = TavernKit.TOP * 0.5
	pr.size.y = TavernKit.TOP + 0.12
	pr.intensity = 0.5
	((L["probes"] as Array).pop_back() as Node).queue_free()
	# Lửa hạt của nhà dân nhìn gần thì thành đốm trắng: lò quán to và ngay cạnh bàn, dùng lưỡi lửa riêng.
	for n: Variant in L["flames"].duplicate():
		if n is GPUParticles3D:
			(L["flames"] as Array).erase(n)
			(n as Node).queue_free()
	for r: HouseKit.Rm in L["rooms"]:
		if r.pts.has("lua"):
			(L["flames"] as Array).append_array(TavernKit.fire(r.root, r.pts["lua"], Vector3(-1, 0, 0)))
	for q: Array in L["lamps"]:
		q[4] = q[2] == "chum"
		if q[2] == "chum":
			(q[0] as OmniLight3D).omni_attenuation = 0.95


func awake(_L: Dictionary) -> bool:
	return true


func _day_light(L: Dictionary) -> void:
	super(L)
	# Gian trước cao hai tầng, cửa sổ bốn phía: ban ngày sáng hơn nhà dân.
	for pr: ReflectionProbe in L["probes"]:
		pr.ambient_color_energy *= lerpf(1.0, 1.45, 1.0 - float(L["dark"]))
	# Quán thắp nến từ chiều tới sáng; ban ngày chỉ lò sưởi và vài ngọn trên quầy.
	for n: Node3D in L["flames"]:
		n.visible = true


func _animate(L: Dictionary, delta: float) -> void:
	super(L, delta)
	var q := int(Settings.quality)
	var dark := float(L.get("dark", 1.0))
	for a: Array in L["lamps"]:
		var lt: OmniLight3D = a[0]
		var lua: bool = a[2] == "lua"
		lt.visible = float(L["d"]) < 24.0
		var ph := float(a[3])
		var fl := 1.0 + (0.13 if lua else 0.045) * sin(_t * 7.7 + ph) + (0.08 if lua else 0.035) * sin(_t * 13.1 + ph * 1.9)
		lt.light_energy = float(a[1]) * fl * (lerpf(0.75, 1.15, dark) if lua else lerpf(0.30, 1.15, dark))
		lt.shadow_enabled = here == L and (bool(a[4]) and q >= 1 or lua and q >= 2)


# ---------- Khách ----------

## Số khách tầng trệt và trên gác theo giờ: [băng dài, đi lại được, gác].
func _guests() -> Array:
	var h := _hour()
	var n := [2, 3, 0]
	if h >= 17.5 and h < 23.5:
		n = [5, 5, 3]
	elif h >= 11.0 and h < 17.5:
		n = [3, 3, 1]
	elif h >= 5.0 and h < 11.0:
		n = [1, 2, 0]
	if int(Settings.quality) == 0:
		n = [mini(n[0], 3), mini(n[1], 3), mini(n[2], 1)]
	return n


const APRON := {"shirt": Color(0.86, 0.83, 0.76), "vest": Color(0.30, 0.20, 0.16), "sash": Color(0.80, 0.77, 0.68), "trousers": Color(0.34, 0.26, 0.22), "boots": Color(0.16, 0.11, 0.08), "tall_boots": false, "sleeves": true, "hat": "none"}
const DOCKER := {"shirt": Color(0.62, 0.56, 0.45), "vest": null, "sash": Color(0.30, 0.20, 0.15), "trousers": Color(0.26, 0.25, 0.26), "boots": Color(0.17, 0.12, 0.08), "tall_boots": false, "sleeves": true, "hat": "none"}
const MATE := {"shirt": Color(0.72, 0.70, 0.64), "vest": Color(0.17, 0.20, 0.26), "sash": Color(0.36, 0.14, 0.12), "trousers": Color(0.24, 0.22, 0.21), "boots": Color(0.12, 0.09, 0.07), "tall_boots": true, "sleeves": true, "hat": "tricorn", "hat_color": Color(0.11, 0.10, 0.10)}
const FOES := ["Gã thuỷ thủ chột mắt", "Lão thợ săn cá voi", "Tay lái buôn rượu", "Gã pháo thủ giải ngũ", "Lão thuyền trưởng cạn tàu"]


func _household(L: Dictionary) -> Array:
	var n := _guests()
	var look := int(L["h"]["inn"])
	var port := port_of(L)
	var sd := absi(hash(port + "khach%d" % int(Game.day_count)))
	var wear: Array = [[DOCKER, "sailor", DOCKER, "pirate", Halls.FOLK, "sailor"], ["sailor", Halls.FOLK, MATE, Halls.TRADER, DOCKER, "pirate"], [Halls.TRADER, Halls.COAT, MATE, Halls.FOLK, "sailor", Halls.TRADER]][look]
	var out: Array = []
	var row := func(job: String, jobs: Array, f: int) -> Dictionary:
		var k := out.size() + 1
		var fit: Variant = wear[(sd / 7 + k * 5) % wear.size()]
		var fem := 1 if (sd + k * 7) % 9 < 2 and fit is Dictionary and fit != MATE else 0
		return {"f": f, "row": {"job": job, "jobs": jobs, "fit": fit, "seed": (sd / 3 + k * 17) % 60, "fem": fem}}
	var foe: Dictionary = row.call("xuc_xac", ["xuc_xac"], 0)
	foe["row"].merge({"title": FOES[absi(hash(port)) % FOES.size()], "fem": 0, "fit": [MATE, "pirate", DOCKER][sd % 3]}, true)
	out.append(foe)
	out.append({"f": 0, "row": {"job": "bung", "jobs": ["bung"], "fit": APRON, "seed": absi(hash(port + "co")) % 60, "fem": 1}})
	for i in int(n[0]):
		out.append(row.call("bang", ["bang"], 0))
	for i in int(n[1]):
		var q: Dictionary = row.call("dung" if i % 2 == 0 else "ngoi", ["ngoi", "dung"], 0)
		if i == 0:
			q["row"]["say"] = brawl.due(L)
			q["row"]["fem"] = 0
			q["row"]["jobs"] = ["dung"]
		out.append(q)
	for i in int(n[2]):
		out.append(row.call("ngoi" if i < 2 else "dung", ["ngoi", "dung"], 1))
	return out


func _people(J: Dictionary, L: Dictionary) -> void:
	J["crowd"] = []
	var by := {0: [], 1: []}
	for q: Dictionary in L.get("roster", _household(L)):
		(by[int(q["f"])] as Array).append(q["row"])
	for f: int in by:
		if (by[f] as Array).is_empty() and f > 0:
			continue
		var cr := TavernCrowd.new()
		cr.name = "TavernCrowd%d" % f
		add_child(cr)
		var xf := (L["xf"] as Transform3D) * Transform3D(Basis(), Vector3(0, f * HouseShell.STOREY, 0))
		cr.home = L
		cr.fl = f
		cr.begin(world, self, {"id": "%s/%d" % [L["id"], f], "home": L["id"], "isl": L["isl"], "xf": xf, "inv": xf.affine_inverse()}, L["rooms"][f], (L["rooms"][f] as HouseKit.Rm).grid, by[f])
		(J["crowd"] as Array).append(cr)
		if f == 0:
			var n := keeper(L["isl"])
			if n != null:
				n.set("indoor", cr)


func crowd(L: Dictionary, f := 0) -> TavernCrowd:
	for cr: TavernCrowd in L.get("crowds", []):
		if cr.fl == f:
			return cr
	return null


# ---------- Chủ quán ----------

## Rảnh tay thì lau ca. Người chơi tới sát quầy thì npc.gd lo phần quay lại, nói chuyện.
func _keeper_step(L: Dictionary, delta: float) -> void:
	var n := keeper(L["isl"])
	if n == null or float(L["d"]) > 20.0:
		return
	if not _wipe.has(n):
		var ps := PaddlePose.new()
		ps.weight = 0.0
		var hm: Human = n.get("human")
		hm.skeleton.add_child(ps)
		var mug := _hand_prop(hm, "ca_thiec")
		_wipe[n] = {"pose": ps, "ca": mug}
	var q: Dictionary = _wipe[n]
	var hm2: Human = n.get("human")
	var p: PaddlePose = q["pose"]
	var busy_ := bool(n.get("_back")) or float(n.get("_down_t")) > 0.0 or float(n.get("_cower_t")) > 0.0 or float(n.get("_hit_t")) > 0.0
	var close := _ch != null and _ch.global_position.distance_to(n.global_position) < 3.1
	p.weight = move_toward(p.weight, 0.0 if busy_ or close else 1.0, delta * 2.5)
	p.active = p.weight > 0.0
	(q["ca"] as Node3D).visible = p.weight > 0.5
	var g := hm2.global_transform
	var a := _t * 5.2
	var at := Vector3(0.06, 1.12, 0.30)
	var bs := Basis(Vector3.BACK, 0.5) * Basis(Vector3.RIGHT, 0.35)
	p.hand_l = g * (at + bs * Vector3(0.05, 0.05, 0.0))
	p.axis_l = g.basis * Vector3(0.2, 0.9, 0.2)
	p.fing_l = g.basis * Vector3(-0.8, 0.0, 0.55)
	p.hand_r = g * (at + bs * Vector3(-0.052 + 0.012 * cos(a), 0.07 + 0.03 * sin(a), 0.01))
	p.axis_r = g.basis * Vector3(-0.2, 0.7, 0.5)
	p.fing_r = g.basis * Vector3(0.75, 0.15, 0.6)
	p.lean = 0.10
	p.look = 0.35 * sin(_t * 0.31)
	(q["ca"] as Node3D).transform = Transform3D(bs, at)


func _drop_wipe(n: Node3D) -> void:
	if _wipe.has(n):
		for k: String in ["pose", "ca"]:
			if is_instance_valid(_wipe[n][k]):
				(_wipe[n][k] as Node).queue_free()
		_wipe.erase(n)


func _hand_prop(hm: Human, id: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = TavernKit.item(id)
	mi.visibility_range_end = 26.0
	mi.layers = 1 | HouseKit.LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	hm.add_child(mi)
	return mi


# ---------- Phím F, phím G ----------

func foot_options(p: Vector3) -> Array:
	var out: Array = []
	if here.is_empty() or busy() or brawl.on:
		return out
	var L := here
	if floor_of(L, p) != 0:
		return out
	var n := keeper(L["isl"])
	if n != null and n.visible and float(n.get("_down_t")) <= 0.0:
		var d := p.distance_to(n.global_position)
		if d < 3.2:
			var text := tr("[F] Nói chuyện với %s") % tr(str(n.get("display_name")))
			if _can_order(p):
				text += "  ·  " + tr("[G] Gọi một ly rum (%d vàng)") % rum_price(L)
			out.append([d - 1.2, 3.2, {"type": "npc", "npc": n, "text": text}])
	out.append_array(dice.options(L, p))
	out.append_array(brawl.options(L, p))
	return out


func wall_options(_p: Vector3) -> Array:
	return []


func rum_price(L: Dictionary) -> int:
	return RUM[int(L["h"]["inn"])]


func _can_order(p: Vector3) -> bool:
	return not here.is_empty() and p.distance_to((here["xf"] as Transform3D) * TavernKit.ORDER) < 1.35


func busy() -> bool:
	return super() or dice.on()


func _input(event: InputEvent) -> void:
	if world == null or _ch == null or not is_instance_valid(_ch):
		return
	if dice.on():
		if dice.key(event):
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("weapon_melee") and not here.is_empty() and on_foot() and not _ch.armed and _act.is_empty() and str(world.get("hud").get("modal")) == "":
		_ch.armed = true       # trong quán chuột trái là đấm: phím đổi vũ khí rút kiếm ra trước, bấm nữa mới đổi món
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("plant") and not here.is_empty() and str(world.get("hud").get("modal")) == "" and on_foot() and _act.is_empty() and not brawl.on and _can_order(_ch.global_position):
		get_viewport().set_input_as_handled()
		order(here)


# ---------- Uống rượu ----------

func order(L: Dictionary) -> bool:
	var n := keeper(L["isl"])
	if n == null or float(n.get("_down_t")) > 0.0 or not _act.is_empty():
		return false
	var cost := rum_price(L)
	if Game.gold < cost:
		Game.say(tr("Không đủ vàng: một ly %d vàng.") % cost)
		return false
	Game.add_gold(-cost)
	Sfx.play("coin", _ch.global_position, -8.0)
	_pose = PaddlePose.new()
	_pose.weight = 0.0
	_ch.human.skeleton.add_child(_pose)
	_prop = _hand_prop(_ch.human, "ca_bia")
	_prop.layers = 1 | HouseKit.LAYER
	var bar := (L["xf"] as Transform3D) * Vector3(TavernKit.ORDER.x, 0, TavernKit.BAR.get_center().y)
	_begin(L, "uong", 5.0, "", bar, _drank, {"slide": (L["xf"] as Transform3D) * TavernKit.ORDER, "tick": _drink_tick})
	log_.append(["goi", cost])
	return true


## Ca đặt sẵn trên quầy; cầm lên, ngửa cổ uống, đặt xuống.
func _drink_tick(_a: Dictionary, t: float, _d: float) -> void:
	var s := _ch.human.scale.y
	var up := smoothstep(1.3, 2.0, t) * (1.0 - smoothstep(3.7, 4.3, t))
	var tip := smoothstep(1.9, 2.4, t) * (1.0 - smoothstep(3.3, 3.8, t))
	_prop.visible = t > 0.35
	TavernCrowd.mug_pose(_ch.human, _pose, _prop, Vector3(-0.14, TavernKit.BAR_H / s + 0.001, 0.42), up, tip)
	_pose.use_l = false
	_pose.lean = lerpf(0.10, -0.07, up)
	_pose.weight = smoothstep(0.5, 1.0, t) * (1.0 - smoothstep(4.4, 4.9, t))


func _stop_act() -> void:
	super()
	for n: Node in [_pose, _prop]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_pose = null
	_prop = null


func _drank() -> void:
	tipsy = minf(1.0, tipsy + DRINK)
	_ch.hp = minf(_ch.max_hp, _ch.hp + _ch.max_hp * HEAL)
	log_.append(["uong", tipsy])
	if tipsy > 0.75:
		Game.say("Sàn nhà bắt đầu nghiêng như boong tàu. Uống nữa là ngã.")


## Say: máy quay nghiêng qua lại, hướng nhìn trôi nhẹ. Vẫn lái được, chừng hai phút là tỉnh.
func _sway(delta: float) -> void:
	if _ch == null or not is_instance_valid(_ch):
		return
	if tipsy <= 0.0:
		if _swayed:
			_swayed = false
			_ch.pivot.rotation.z = 0.0
		return
	tipsy = maxf(0.0, tipsy - delta / SOBER)
	_swayed = true
	var k := smoothstep(0.12, 1.0, tipsy)
	_ch.pivot.rotation.z = k * (0.050 * sin(_t * 0.9) + 0.022 * sin(_t * 1.73 + 1.0))
	if not dice.on() and str(world.get("hud").get("modal")) == "":
		_ch.cam_yaw += delta * k * 0.13 * sin(_t * 0.67 + 0.6 * sin(_t * 0.29))


# ---------- Nghe lỏm ----------

const TALKS := {2: Vector3(-2.2, 0, 1.6), 3: Vector3(2.3, 0, 1.0), 5: Vector3(2.7, 0, -0.7), 6: Vector3(1.42, 3.0, -1.95)}


## Đứng sát bàn đang có từ hai người chừng ba giây thì nghe được chuyện của họ. Mỗi bàn một chuyện mỗi ngày.
func _listen(delta: float) -> void:
	if here.is_empty() or busy() or brawl.on or str(world.get("hud").get("modal")) != "":
		return
	var L := here
	var l := (L["inv"] as Transform3D) * _ch.global_position
	for tb: int in TALKS:
		var c: Vector3 = TALKS[tb]
		var near := absf(l.y - c.y) < 1.0 and (Vector2(l.x - clampf(l.x, -2.9, -2.1), l.z - clampf(l.z, 0.9, 3.1)).length() < EAR_R - 0.6 if tb == 2 else Vector2(l.x - c.x, l.z - c.z).length() < EAR_R)
		if not near or _told(L, tb) or _sat(L, tb) < 2:
			_ear.erase(tb)
			continue
		_ear[tb] = float(_ear.get(tb, 0.0)) + delta * (0.0 if _ch.velocity.length() > 3.0 else 1.0)
		if float(_ear[tb]) >= EAR_T:
			_ear.erase(tb)
			overhear(L, tb)
		return


func _told(L: Dictionary, tb: int) -> bool:
	return int((ledger()["tin"] as Dictionary).get("%s:%d" % [port_of(L), tb], -1)) == int(Game.day_count)


func _sat(L: Dictionary, tb: int) -> int:
	var n := 0
	for cr: TavernCrowd in L["crowds"]:
		for c_v: Variant in cr.people:
			var c := c_v as HallCrowd.Clerk
			if is_instance_valid(c) and c.state == "lam" and int(c.st.get("tb", 0)) == tb:
				n += 1
	return n


## Nghe một tin có thật ở bàn tb. Trả loại tin.
func overhear(L: Dictionary, tb: int) -> String:
	var kinds := ["tau", "chai", "gia", "troi"]
	var s := absi(hash("%s:%d:%d" % [port_of(L), tb, int(Game.day_count)]))
	var tin: Dictionary = ledger()["tin"]
	for i in kinds.size():
		var k: String = kinds[(s + i) % kinds.size()]
		var text := rumor(L, k, s)
		if text == "":
			continue
		tin["%s:%d" % [port_of(L), tb]] = int(Game.day_count)
		for old: String in tin.keys():
			if int(tin[old]) < int(Game.day_count):
				tin.erase(old)
		Game.say(tr("Nghe lỏm: \"%s\"") % text)
		log_.append(["tin", k, text])
		Game.save_game()
		return k
	return ""


## Một câu chuyện loại k, "" nếu lúc này không có tin loại đó. Tin nào cũng nối vào hệ thống đang chạy.
func rumor(L: Dictionary, k: String, s: int) -> String:
	var isl: Island = L["isl"]
	match k:
		"gia":
			var best: Array = (halls as Halls).price_best()
			if best.is_empty():
				return ""
			var r: Dictionary = best[s % mini(3, best.size())]
			return tr("%s ở %s đang rẻ, %d vàng một phần. Chở sang %s bán được %d.") % [Economy.res_name(r["id"]), tr(str((r["at"] as Island).def["port"])), r["buy"], tr(str((r["to"] as Island).def["port"])), r["sell"]]
		"troi":
			var f: Array = (world.get("weather") as Node).call("forecast")
			if f.is_empty():
				return ""
			var when := tr("chắc nội hôm nay") if float(f[1]) < 400.0 else tr("chừng mai mốt")
			return tr({"storm": "Đầu gối tôi nhức từ sáng, %s là có bão. Neo cho kỹ.", "rain": "Mây thấp quá, %s là mưa.", "fog": "Biển lặng mà ẩm thế này, %s sương mù kéo về, khó thấy đá ngầm.", "clear": "Trời %s quang, ra khơi được."}.get(str(f[0]), "Trời %s quang, ra khơi được.")) % when
		"chai":
			var b: Node = world.get("bottles")
			return "" if b == null else str(b.call("overheard"))
		"tau":
			var t: Dictionary = ledger()["tau"]
			if not t.is_empty() and int(Game.day_count) - int(t["day"]) <= SHIP_DAYS:
				return ""
			var c := isl.global_position
			for i in 12:
				var a := float(s % 628) / 100.0 + i * 0.52
				var p := c + Vector3(cos(a), 0, sin(a)) * (SHIP_AT + isl_reach(isl))
				if _open_sea(p):
					ledger()["tau"] = {"x": p.x, "z": p.z, "day": int(Game.day_count)}
					return tr("Có tàu buôn chở nặng đang chờ gió phía %s đảo này, cách đây chừng %d m, hộ tống chẳng bao nhiêu.") % [Treasure.direction(p.x - c.x, p.z - c.z), int(roundf((SHIP_AT + isl_reach(isl)) / 100.0)) * 100]
	return ""


static func isl_reach(isl: Island) -> float:
	return float(isl.get("bound")) if isl.get("bound") != null else 200.0


func _open_sea(p: Vector3) -> bool:
	for isl: Island in world.get("islands"):
		if Vector2(isl.global_position.x - p.x, isl.global_position.z - p.z).length() < isl_reach(isl) + 260.0:
			return false
	return absf(p.x) < 14000.0 and absf(p.z) < 14000.0


## Tin tàu hàng: người chơi lái tàu tới gần chỗ được kể trong hai ngày thì con tàu có thật ở đó.
func _ship_step() -> void:
	var t: Dictionary = ledger()["tau"]
	if t.is_empty() or int(world.get("mode")) != 0:
		return
	if int(Game.day_count) - int(t["day"]) > SHIP_DAYS:
		ledger()["tau"] = {}
		return
	var p := Vector3(float(t["x"]), 0, float(t["z"]))
	var d := (world.call("focus_position") as Vector3).distance_to(p)
	if d > 1100.0:
		return
	if bool(world.call("_spawn_soon", false, "merchant", p, "", 3)):
		ledger()["tau"] = {}
		log_.append(["tau"])
		Game.say("Cột buồm phía trước: đúng con tàu hàng người ta kể trong quán.")


# ---------- Tắt phần trộm nhà của lớp cha ----------

func _witness(_dt: float) -> void:
	pass


func _step_marks() -> void:
	pass


func noise(_p: Vector3, _r: float, _wake := 1.0) -> void:
	pass
