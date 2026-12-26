class_name Civilians
extends Node
## AB4 (26/12): dân thường trúng đòn của người chơi.
## - Dân thị trấn (Crowd.Citizen) và dân có tên trên đảo / đất liền (npc.gd) đánh trúng, bắn trúng được: bị thương thì
##   khựng lại rồi chạy, hết máu thì ngã chết, xác nằm theo luật LayBody (không lấn tường, đồ, xác khác).
## - Truy nã chỉ tăng khi trúng người. Chém hụt: người đứng sát giật mình né ra. Nổ súng: dân quanh đó hoảng loạn
##   bỏ chạy, la hét, lính tuần chạy tới xem; không lên sao.
## - Người giữ việc (thợ đóng tàu, chủ quán, lính gác, người trong cốt truyện) không chết: gục bất tỉnh rồi tỉnh lại,
##   nên không nhiệm vụ nào kẹt. Trẻ con không bị thương.

const HP := 45.0              # một nhát kiếm cong chưa chết, hai nhát thì chết; một phát súng là chết
const HEAL := 1.0             # người bị thương mà sống thì tự lành dần (máu / giây), vết thương mờ đi
const HURT_STARS := 0.35      # đánh / bắn trúng, chưa chết
const KILL_STARS := 0.9       # giết một người: một sao; hai người: lính tuần bắt đầu đánh
const DOWN_STARS := 0.5       # đánh gục người giữ việc
const GUARD_STARS := 0.45     # đánh lính tuần đang đi tuần
const SWING_SCARE_R := 4.0    # chém hụt: người trong tầm này giật mình
const BLOOD_PANIC_R := 28.0   # có người trúng đòn: cả khu chạy
const SHOT_PANIC_R := 45.0    # tiếng súng
const BODY_T := 45.0          # xác nằm lại chừng này giây
const KO_T := 25.0            # người giữ việc nằm bất tỉnh chừng này giây (gồm cả lúc bò dậy)
const ESSENTIAL_ROLES := ["shipwright", "tavern", "guard"]

## Dân đang nằm (chết / gục), có meta "lay": LayBody tránh khi xếp xác khác, Bodies bắt người đi vòng qua.
static var lying: Array = []

var world: Node
var stats := {"hurt": 0, "dead": 0, "down": 0, "guard": 0, "panic": 0, "scream": 0}   # kiểm thử đọc
var _shot_frame := -1
var _charged: Dictionary = {}     # người -> [khung vật lý, truy nã đã tính trong khung đó]
var _scream_ms := -100000
var _story: Dictionary = {}
var _story_ready := false


func _init(w: Node) -> void:
	world = w
	name = "Civilians"
	lying.clear()


## Người giữ việc: không chết được, chỉ gục rồi tỉnh lại (thợ đóng tàu mở xưởng, chủ quán giao hợp đồng và cốt truyện,
## lính gác nhận hối lộ, người có tên trong một bước "talk" của cốt truyện).
func is_essential(n: Node) -> bool:
	if n == null or n is Crowd.Citizen:
		return false
	if ESSENTIAL_ROLES.has(str(n.get("role"))):
		return true
	if not _story_ready:
		_story_ready = true
		var q: Node = world.get("quests")
		if q != null and q.get_script() != null:
			for st: Variant in ((q.get_script() as Script).get_script_constant_map().get("STORY", []) as Array):
				if st is Dictionary and (st as Dictionary).has("npc"):
					_story[str((st as Dictionary)["npc"])] = true
	return _story.has(str(n.get("display_name")))


# ---------- Người chơi ra đòn ----------

## Người chơi vung kiếm trên bờ, đúng lúc lưỡi chạm (character.gd gọi). Trả true nếu trúng ai.
func swing(ch: PlayerCharacter, reach: float, dmg: float) -> bool:
	var p := ch.global_position
	var face := ch.facing_dir()
	var hit_any := false
	var scared: Array = []
	for n: Node3D in _near(p, maxf(reach, SWING_SCARE_R) + 0.5):
		var to := n.global_position - p
		if absf(to.y) > Fighter.REACH_Y:
			continue
		to.y = 0.0
		var d := to.length()
		if d < reach and (d < 0.8 or face.dot(to / d) > 0.25) and _hit(n, dmg, p, "sword") != "":
			hit_any = true
		elif d < SWING_SCARE_R:
			scared.append(n)
	if hit_any:
		_alarm(p, BLOOD_PANIC_R, false)
	else:
		# Chém hụt: không ai báo lính, người đứng sát chỉ giật mình né ra.
		for n: Node3D in scared:
			if n is Crowd.Citizen:
				(n.get_parent() as Crowd).startle(n as Crowd.Citizen, p)
			elif n.has_method("civ_scare"):
				n.call("civ_scare", p, randf_range(1.2, 2.0), is_essential(n))
	return hit_any


## Dân gần nhất nằm trên tia đạn trong tầm max_t: [người, quãng] hoặc [].
func ray_pick(origin: Vector3, dir: Vector3, max_t: float) -> Array:
	var best: Node3D = null
	var best_t := max_t
	# Tia đi từ máy quay sau lưng người chơi: người đứng giữa máy quay và người chơi không tính là trúng.
	var t_min := 0.5
	var ch := world.get("character") as Node3D
	if ch != null:
		t_min = maxf(t_min, (ch.global_position + Vector3(0, 1.2, 0) - origin).dot(dir) + 0.4)
	for n: Node3D in _near(origin + dir * (max_t * 0.5), max_t * 0.5 + 2.0):
		var h := 1.05
		if n is Crowd.Citizen:
			var c := n as Crowd.Citizen
			if c.kind == "kid":
				continue      # trẻ con không bị thương: đạn không dừng ở chúng (chúng vẫn hoảng vì tiếng súng)
			h = 0.7 if c.kind == "sitter" and c.flee_t <= 0.0 and not c.back else 1.05 * c.human.scale.y
		var centre := n.global_position + Vector3(0, h, 0)
		var t := (centre - origin).dot(dir)
		if t < t_min or t > best_t:
			continue
		if (origin + dir * t).distance_to(centre) < 0.55 + t * 0.004:
			best = n
			best_t = t
	return [] if best == null else [best, best_t]


## Một viên đạn của người chơi đã bay xong (world.player_shot gọi): folk = kết quả ray_pick còn giữ được sau khi xét
## tường, hoặc []. Tiếng súng làm dân quanh chỗ bắn hoảng loạn dù không trúng ai.
func shot(from: Vector3, folk: Array, dmg: float) -> void:
	if not folk.is_empty() and is_instance_valid(folk[0]):
		var victim: Node3D = folk[0]
		if _hit(victim, dmg, from, "pistol") != "":
			_alarm(victim.global_position, BLOOD_PANIC_R, false)     # bắn từ xa: người quanh nạn nhân cũng chạy
	var f := Engine.get_physics_frames()
	if f == _shot_frame:
		return        # súng loe bắn 8 viên một phát: chỉ hoảng một lần
	_shot_frame = f
	_alarm(from, SHOT_PANIC_R, true)


func _hit(n: Node3D, dmg: float, from: Vector3, kind: String) -> String:
	var res := ""
	if n is Crowd.Citizen:
		res = (n.get_parent() as Crowd).hit(n as Crowd.Citizen, dmg, from, kind)
	elif n.has_method("civ_hit"):
		res = str(n.call("civ_hit", world, dmg, from, kind, is_essential(n)))
	match res:
		"hurt":
			_charge(n, HURT_STARS, tr("đả thương dân thường"))
		"dead":
			_charge(n, KILL_STARS, tr("giết dân thường"))
		"down":
			_charge(n, DOWN_STARS, tr("đánh gục dân thường"))
		"guard":
			_charge(n, GUARD_STARS, tr("đánh lính tuần"))
	if res != "":
		stats[res] = int(stats[res]) + 1
	return res


## Tính truy nã cho một người trúng đòn. Một phát súng loe trúng cùng một người nhiều viên chỉ tính mức nặng nhất.
func _charge(n: Node3D, amount: float, why: String) -> void:
	var f := Engine.get_physics_frames()
	var id := n.get_instance_id()
	var done := 0.0
	if _charged.has(id) and int(_charged[id][0]) == f:
		done = float(_charged[id][1])
	if _charged.size() > 64:
		_charged.clear()
	_charged[id] = [f, maxf(done, amount)]
	if amount > done:
		world.call("_add_notoriety", amount - done, why)


# ---------- Hoảng loạn ----------

## Mọi người quanh p bỏ chạy (gun: tiếng súng, chạy lâu hơn và lính tuần chạy tới xem); vài người la lên.
func _alarm(p: Vector3, r: float, gun: bool) -> void:
	stats.panic = int(stats.panic) + 1
	var started: Array = []
	for cr_v: Variant in world.get("crowds"):
		var cr := cr_v as Crowd
		if cr.visible and cr.ready_done:
			started.append_array(cr.panic(p, r, gun))
	for n: Node3D in _near(p, r):
		if not (n is Crowd.Citizen) and n.has_method("civ_scare"):
			n.call("civ_scare", p, randf_range(8.0, 12.0) if gun else randf_range(5.0, 8.0), is_essential(n))
			if str(n.get("role")) != "guard":
				started.append(n)
	_scream(started)


## Tiếng la: chưa có tiếng thu riêng, dùng lại tiếng kêu sẵn có nâng cao độ (nữ cao hơn nam).
func _scream(who: Array) -> void:
	var now := Time.get_ticks_msec()
	if who.is_empty() or now - _scream_ms < 1200:
		return
	_scream_ms = now
	who.shuffle()
	for i in mini(3, who.size()):
		var n: Node3D = who[i]
		get_tree().create_timer(0.08 + 0.3 * i + randf() * 0.2, false).timeout.connect(func() -> void:
			if is_instance_valid(n):
				stats.scream = int(stats.scream) + 1
				Sfx.play("hurt", n.global_position, -3.0, voice_pitch(n) * randf_range(1.2, 1.35)))


static func voice_pitch(n: Node) -> float:
	var h := n.get("human") as Human
	return 1.3 if h != null and h.female() else 1.0


## Dân còn đứng (chưa chết, chưa gục) quanh p.
func _near(p: Vector3, r: float) -> Array:
	var out: Array = []
	for cr_v: Variant in world.get("crowds"):
		var cr := cr_v as Crowd
		if not cr.visible or not cr.ready_done:
			continue
		for c_v: Variant in cr.people:
			if is_instance_valid(c_v) and (c_v as Node3D).visible and (c_v as Node3D).global_position.distance_to(p) < r:
				out.append(c_v)
	for isl: Island in world.get("islands"):
		if isl.position.distance_to(p) > isl.bound * 1.1 + r:
			continue
		for n: Node3D in isl.npcs:
			# Lính tuần / dân nói chuyện được của Crowd đã tính ở trên.
			if not (n is Crowd.Citizen) and n.visible and n.global_position.distance_to(p) < r:
				out.append(n)
	for key: String in ["waysides", "inland"]:
		var ws: Variant = world.get(key)
		if ws == null:
			continue
		for n: Node3D in (ws as Node).call("live_people"):
			if is_instance_valid(n) and n.visible and bool(n.call("civ_up")) and n.global_position.distance_to(p) < r:
				out.append(n)
	return out


# ---------- Chỗ nằm ----------

## Chỗ và hướng cho dân ngã trên đất: luật LayBody (tường, dốc, xác khác) cộng thêm khối của đảo (sạp, cột đèn,
## thùng), bàn ghế quán của Crowd, không thò ra khỏi mép cầu tàu / bậc kè, không nằm xuống nước.
static func lay(w: Node, who: Node3D, isl: Island, crowd: Crowd, pos: Vector3, yaw: float, pose: Array) -> Dictionary:
	return LayBody.find(w, who, null, pos, yaw, pose, func(at: Vector3, face: float) -> float:
		return _lay_extra(isl, crowd, at, face, pose))


## Đám đông thị trấn của đảo (để biết bàn ghế quán, cầu tàu), không có thì null.
static func crowd_of(w: Node, isl: Island) -> Crowd:
	for cr_v: Variant in w.get("crowds"):
		if (cr_v as Crowd).isl == isl and (cr_v as Crowd).ready_done:
			return cr_v
	return null


static func _lay_extra(isl: Island, crowd: Crowd, at: Vector3, yaw: float, pose: Array) -> float:
	var b := Basis(Vector3.UP, yaw)
	var sum := 0.0
	for q: Array in pose:
		var p: Vector3 = at + b * (q[0] as Vector3)
		var r: float = q[1]
		var gy := at.y
		if isl != null:
			sum += isl.obstacle_push(p.x, p.z, r).length()
			gy = isl.position.y + isl.height_local(p.x - isl.position.x, p.z - isl.position.z)
		if crowd != null:
			gy = crowd.ground_y(p.x, p.z)
			for s: Array in crowd.solids:
				var c: Vector3 = s[0]
				sum += maxf(0.0, float(s[1]) + r - Vector2(p.x - c.x, p.z - c.z).length())
		# Chỗ đặt đầu / tay / chân phải có mặt đỡ ngang tầm người nằm, và không phải mặt nước.
		if gy < at.y - 0.3 or gy < 0.3:
			sum += 0.3
	return sum
